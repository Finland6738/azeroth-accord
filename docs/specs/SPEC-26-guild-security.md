# SPEC-26: Sicurezza della gilda

Specifica della milestone M21 ([roadmap](../roadmap/M21-guild-security.md)): il GM e gli ufficiali ricevono un'**analisi passiva del comportamento** dei personaggi della gilda. Serve a distinguere un giocatore con poco tempo da un alt o da una spia di una gilda rivale. Gli ufficiali vedono **fatti oggettivi** e un **indicatore di rischio**, e con questi puliscono il roster **a mano**. Accord **osserva e suggerisce, non agisce mai** ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md), [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md)).

**Le decisioni del proprietario del 2026-12-01** sono nella [roadmap](../roadmap/M21-guild-security.md#owners-decisions-2026-12-01) e qui non si cambiano:

- solo per gli ufficiali, in una pagina della destinazione *Officers* e in una colonna della vista ufficiali del roster;
- un punteggio da 0 a 100 con una luce verde, gialla o rossa, un segnale neutro e i fatti in un tooltip;
- i **sette segnali**: sessioni, livelli fermi per ora online, zone, tempo in gruppo e account, numero dei messaggi in chat di gilda (**mai il testo**), alternanza con un membro, presenza durante un raid di gilda fuori dal gruppo; i prelievi dalla banca no;
- conservazione **per sempre**, ma solo come **indice compatto**, mai ogni evento grezzo;
- osservano e salvano **solo i client degli ufficiali**;
- quattro **etichette manuali**: *Sospetto*, *Verificato*, *Lecito*, *Meschino*;
- **trasparenza**: i membri sanno che cosa vedono gli ufficiali;
- **nessun filtro di fiducia**: Accord non nasconde i suoi dati ai gradi nuovi o non verificati;
- prima di tutto facile da usare, con una revisione di accessibilità per ogni vista nuova.

**Interruttore.** Tutto M21 sta dietro l'interruttore nuovo `security` di `AzerothAccord/Core/Features.lua`, **acceso** da M21.6 (fino a M21.5 era spento). Spento: il modulo non parte, nulla si osserva né si salva, gli insiemi `secwatch` e `seclabel` non si scrivono né si sincronizzano, la pagina e la colonna non ci sono. M21 esce come `v0.21.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)).

**Criterio di uscita** (M21.6, nel gioco): un ufficiale apre la pagina *Security* e vede, per ogni personaggio della gilda, un punteggio 0–100 con la sua luce e i fatti che lo spiegano. Un personaggio che entra molte volte alla settimana per due minuti, non sale di livello e non lascia mai la capitale è rosso. Un membro che fa raid, gioca in gruppo con la gilda e scrive in chat è verde. Un alt dichiarato da un membro con Accord mostra il collegamento. Un personaggio segnato *Verificato* o *Lecito* da un ufficiale non dà più il segnale. Il client di un membro non salva nulla di questi dati, e il membro può leggere in Accord e nel wiki che cosa vedono gli ufficiali.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore sono ore del server in secondi (`Compat.ServerTime()`). Le scelte ancora aperte sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q203–Q220, rischi R52–R55), ciascuna con una proposta che si applica in attesa della risposta.

## 1. Principi e limiti

- **SEC-01 Osserva e suggerisce.** Il punteggio e le etichette non fanno nulla da soli: nessuna espulsione, nessun cambio di grado o di nota, nessun messaggio al personaggio, nessuna voce aggiunta da sé alla coda delle azioni di [SPEC-12 §4](SPEC-12-officer-tools.md#4-revisione-guidata-e-coda-delle-azioni-manuali-m84). OPS-01 vale anche qui e il suo test statico copre i file nuovi.
- **SEC-02 Solo i client degli ufficiali osservano.** Il modulo parte solo quando l'interruttore è acceso e il personaggio connesso è ufficiale (`Role:IsOfficer()`, [SPEC-12 §1.1](SPEC-12-officer-tools.md#11-ruoli)), fuori dalla demo. Il client di un membro non registra eventi, non tiene sessioni, non conta messaggi e rifiuta i record degli insiemi di M21 (OFF-01). Un test controlla che un client di membro, dopo una settimana simulata di accessi, zone e chat, non abbia nulla di M21 nelle SavedVariables.
- **SEC-03 Mai il testo della chat.** Di `CHAT_MSG_GUILD` si legge solo il mittente (GUID, altrimenti nome). Il testo non si legge, non si confronta, non si salva e non si manda. Un test cerca nelle SavedVariables simulate il testo dei messaggi mandati.
- **SEC-04 Solo aggregati.** Si salvano solo contatori per personaggio e settimana (§4), mai un elenco di accessi con l'ora, mai la posizione, mai i nomi delle zone visitate (solo i minuti per classe di zona e l'indice della zona nota più frequente, §3.5).
- **SEC-05 Un indizio, non una prova.** Il punteggio dice *quanto è insolita l'attività osservata*, non *chi è una spia*. I testi non usano mai *spy*, *spia*, *traitor*, *cheater* o simili; la parola più forte è *Unusual activity* / *Attività insolita* (§5.3). Ogni tooltip finisce con `A hint, not proof: check before acting.` / `Un indizio, non una prova: controlla prima di agire.`
- **SEC-06 Copertura onesta.** Accord vede solo ciò che succede mentre almeno un ufficiale con Accord è online (§3.4). Con troppo poco osservato il punteggio non c'è (luce grigia, §5.3), e la copertura si mostra sempre accanto ai fatti.
- **SEC-07 Nessun filtro di fiducia** (decisione 10). M21 non cambia ciò che un grado nuovo o in prova riceve dagli altri insiemi.
- **SEC-08 Trasparenza** (decisione 9). Il pannello "Cosa condivido" e il wiki dicono a ogni membro che cosa osservano gli ufficiali (§9). Il punteggio, i fatti e le etichette restano solo degli ufficiali.

## 2. Moduli e passi

| File | Contenuto | Passo |
|---|---|---|
| `Data/SecurityZones.lua` | le classi delle zone costruite all'avvio dai nomi del client (§3.5) | M21.2 |
| `Data/Security.lua` | osservazione: sessioni, zone, livelli, conteggio della chat, copertura, aggregati settimanali, piega nei totali di sempre (§3, §4) | M21.2 |
| `Data/SecurityCross.lua` | tempo in gruppo dall'indice sociale, collegamento all'account, alternanza, tempo di raid (§3.8) | M21.3 |
| `Data/SecurityScore.lua` | punteggio, luci, caso neutro, testo dei fatti; etichette; insiemi e unione delle copie (§5, §6, §7) | M21.4 |
| `UI/Security.lua` | pagina *Security*, colonna del roster, sezione della scheda del membro, tooltip (§8) | M21.5 |

Il modulo si avvia al primo `ROLE_CHANGED` verso ufficiale o all'accesso di un ufficiale, e si ferma al passaggio a membro. Gli eventi si registrano solo mentre gira: il client di un membro non registra nemmeno `CHAT_MSG_GUILD` per M21.

## 3. Osservazione

### 3.1 Chi osserva e quando

- Osserva ogni client di un **ufficiale** (o del GM) connesso, con l'interruttore acceso, fuori dalla demo: un **osservatore**. Più ufficiali online osservano le stesse cose: le loro copie si uniscono (§6.3).
- Si osservano **tutti** i personaggi del roster, compresi gli ufficiali e il GM (Q215). Un personaggio dello stesso account dell'osservatore si osserva come gli altri.
- L'osservatore legge il roster da sé, senza dipendere da una vista aperta (come la cronologia, TL-01): chiede `C_GuildInfo.GuildRoster()` ogni **60 s** (`Security.POLL`, sempre entro il limite di 15 s di ROS-03) e legge a ogni `GUILD_ROSTER_UPDATE`, con 2 s di attesa e al più una lettura ogni 20 s. Una lettura incompleta (TL-01) non cambia nulla. Il costo della lettura di 1000 righe con 300 in linea è circa 5 ms nelle prove di M21.2 (da verificare nel gioco): l'intervallo resta 60 s, e l'osservazione non si ferma in combattimento (Q217).

### 3.2 Le fonti

| Segnale | Fonte | API | Nel dump (`api.json`, build 70170) |
|---|---|---|---|
| Sessioni | il roster: in linea sì o no a ogni lettura | `GetGuildRosterInfo` (campo `online`), ripiego `C_Club.GetMemberInfo` (`presence`) | sì (globale `GetGuildRosterInfo`; `ClubMemberInfo.presence`, `ClubMemberPresence` Online = 1, Offline = 3) |
| Sessioni, all'istante | le righe di sistema "è entrato", "è uscito" | `CHAT_MSG_SYSTEM` (`text`, `playerName`, `guid`) con i modelli `ERR_FRIEND_ONLINE_SS`, `ERR_FRIEND_OFFLINE_S` | l'evento sì; **le stringhe globali no: [verificare]** che esistano su Forever e che il server mandi le righe per i membri della gilda |
| Sessioni, all'istante | il cambio di presenza di un membro del club della gilda | `CLUB_MEMBER_PRESENCE_UPDATED` (`clubId`, `memberId`, `presence`), `C_Club.GetGuildClubId` | sì; **[verificare]** che arrivi per il club della gilda su Forever |
| Livelli | il roster: livello a ogni lettura | `GetGuildRosterInfo` (campo `level`); livello massimo da `GetMaxPlayerLevel` | sì |
| Zone | il roster: la zona dei personaggi in linea | `GetGuildRosterInfo` (campo `zone`), `ClubMemberInfo.zone` | sì; **[verificare]** che cosa dice per un personaggio in un'istanza (il nome dell'istanza o la zona fuori) |
| Classi delle zone | i nomi del client | `C_Map.GetMapInfo(uiMapID).name`, `GetRealZoneText(mapID)`, `GetInstanceInfo` | sì; **[verificare]** gli `uiMapID` delle capitali e delle zone iniziali su Forever (§3.5) e i nomi di `C_Map.GetMapChildrenInfo` (il suo enum `UIMapType` non è nel dump) |
| Chat di gilda | il mittente di ogni messaggio | `CHAT_MSG_GUILD` (`playerName`, `guid`; il `text` non si legge) | sì |
| Tempo in gruppo | l'indice sociale ([SPEC-07 §3](SPEC-07-reputation-social.md#3-indice-sociale)) | i record `coplay` già nell'archivio | — (dati di Accord) |
| Account | gli account di Accord ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)) e le note `main:`/`alt:` (ACC-05) | `Accounts:GroupOf`, `Accounts:AccountKey` | — (dati di Accord) |
| Alternanza | gli inizi e le fini delle sessioni qui sopra | — | — |
| Raid di gilda | il gruppo di raid dell'osservatore; il calendario del gioco e gli eventi di Accord (M10, [SPEC-14 §5](SPEC-14-calendar-raids-season.md#5-eventi-e-iscrizioni-sul-calendario-del-gioco-m105)) | `IsInRaid`, `GetNumGroupMembers`, `GetRaidRosterInfo`, `UnitIsInMyGuild`; `C_Calendar.GetNumDayEvents`, `GetDayEvent` (`calendarType`, `eventType`) | sì (globali `IsInRaid`, `GetRaidRosterInfo`, `UnitIsInMyGuild`; `CalendarDayEvent` ha `calendarType` ed `eventType`) |

`GetGuildRosterLastOnline` (nel dump, [verificare] la precisione, R11) non serve alle sessioni: dà ore, non minuti. Le funzioni si chiamano da `Compat`, come sempre.

### 3.3 Le sessioni

Una **sessione** è un periodo in linea di un personaggio. Esiste come sessione **aperta** solo mentre il personaggio è in linea (§4.1); quando si chiude diventa solo contatori della settimana.

- **SEC-10 Inizio.** L'ora della riga di sistema "è entrato" o del cambio di presenza a *Online*, se arriva; altrimenti la prima lettura che lo vede in linea, meno metà dell'intervallo tra quella lettura e la precedente.
- **SEC-11 Fine.** L'ora della riga "è uscito" o del cambio a *Offline*; altrimenti la prima lettura che lo vede fuori linea, meno metà dell'intervallo.
- **SEC-12 Sessioni tagliate.** Una sessione è **tagliata** (`cut`) quando l'osservatore non ne ha visto un capo: il personaggio era già in linea alla prima lettura dell'osservatore, l'osservatore esce mentre il personaggio è in linea, oppure tra le due letture intorno al capo sono passati più di **180 s** (per esempio uno schermo di caricamento lungo) senza una riga di sistema. Una sessione tagliata conta come sessione e i suoi minuti contano, ma la sua durata **non entra** nell'istogramma delle durate: una sessione vista per 2 minuti di cui non si conosce l'inizio non è una "sessione breve". Così il segnale delle sessioni brevi può solo sottostimare, mai inventare.
- **SEC-13 Istogramma** delle durate delle sessioni complete, cinque contenitori: sotto 2 minuti, 2–5, 5–30, 30–120, 120 e oltre. *Breve* = sotto 5 minuti (i primi due), *lunga* = 30 minuti e oltre.
- **Una riga di sistema** vale solo per un nome che è nel roster: la stessa riga arriva per un amico fuori dalla gilda, che si ignora. Il modello si costruisce all'avvio dalla stringa globale del client (i `%s` diventano un'acquisizione, il resto si protegge), mai da un testo inglese scritto nel codice; senza la stringa globale questa fonte si spegne e restano il roster e la presenza del club.
- **Senza righe di sistema né presenza del club**, una sessione più breve dell'intervallo di lettura (60 s) può non essere vista: il segnale delle sessioni brevi conta meno sessioni di quelle vere (mai di più), e la pagina lo dice (`Short logins may be missed: the game does not announce them.` / `Gli accessi brevi possono sfuggire: il gioco non li annuncia.`).
- **Un `/reload` o un cambio di personaggio** dell'osservatore non chiude le sessioni aperte se la lettura successiva arriva entro 180 s (§4.1).

### 3.4 La copertura

La **copertura** di un osservatore è il numero di minuti in cui il suo modulo ha osservato davvero: con una lettura completa del roster negli ultimi 180 s. Si conta per settimana (`cov` del record, §4.2).

- Ciò che succede mentre **nessun ufficiale** è online non si vede: accessi, zone, livelli, chat. Un giocatore che entra solo di notte, quando gli ufficiali dormono, ha poche sessioni osservate e una luce grigia, non verde e non rossa.
- **SEC-14 Copertura della gilda** in una settimana = la massima tra le copie di quella settimana (§6.3); nella finestra del punteggio (§5) è la somma delle settimane. La pagina la dice sempre: `Observed 31 h of the last 4 weeks (5%)` / `Osservate 31 h delle ultime 4 settimane (5%)`.
- La copertura **non** dice per quanto tempo il personaggio è stato osservato: per questo il caso neutro guarda anche le sessioni e i minuti osservati del personaggio (§5.3).
- Il bias è dichiarato ([SPEC-10 R54](SPEC-10-risks-open-questions.md#1-rischi)): chi gioca negli stessi orari degli ufficiali ha più fatti, chi no ne ha meno.

### 3.5 Le classi delle zone

Quattro classi, costruite all'avvio dai **nomi che dà il client** (così funziona in ogni lingua e non serve una tabella esterna di nomi):

| Classe | Codice | Come si riconosce |
|---|---|---|
| Capitale | `c` | il nome di una delle sei capitali: `C_Map.GetMapInfo(id).name` per gli `uiMapID` di `SecurityZones.CAPITALS` (Stormwind City 1453, Ironforge 1455, Darnassus 1457, Orgrimmar 1454, Thunder Bluff 1456, Undercity 1458) |
| Zona iniziale | `n` | il nome di una delle sei zone di partenza: `SecurityZones.STARTING` (Dun Morogh 1426, Elwynn Forest 1429, Teldrassil 1438, Durotar 1411, Mulgore 1412, Tirisfal Glades 1420) |
| Istanza | `i` | il nome di un'istanza: `GetRealZoneText(mapID)` per ogni riga di `GroupActivities.BASE` (le spedizioni e le incursioni, M9.6, già nel codice), più il nome di `GetInstanceInfo` quando l'osservatore stesso è in un'istanza e i nomi delle istanze salvate (`GetSavedInstanceInfo`, M19) |
| Mondo aperto | `w` | ogni altro nome, e un nome vuoto |

- Gli `uiMapID` sono una lista **nostra** di dodici numeri, non una tabella copiata, e sono **[verificare]** su Forever (M21.6): un id che non risponde si salta e la pagina lo conta in `/accord debug`. Un ripiego: se `C_Map.GetMapInfo` non risponde, `GetRealZoneText` con gli id delle mappe delle stesse città (Q212).
- Il confronto è sul testo intero del nome, dopo aver tolto gli spazi agli estremi. Un nome del roster mai visto si classifica al primo incontro e si ricorda per la sessione.
- **Le istanze contano come gioco vero** (decisione 5.3). Se il roster dice la zona fuori dall'istanza invece del suo nome ([verificare]), quei minuti finiscono nel mondo aperto: il segnale delle zone sottostima, mai sovrastima.
- **Zona nota più frequente**: per ogni personaggio e settimana si tiene l'indice (1–12) della capitale o zona iniziale con più minuti, `0` se nessuna; il tooltip la nomina con il nome del client (`always in Orgrimmar`). Nessun altro nome di zona si salva (SEC-04).
- **Campionamento**: a ogni lettura completa (ogni 60 s, Q217), per ogni personaggio in linea, i minuti trascorsi dalla lettura precedente o dall'inizio della sessione (al più 3) vanno alla classe della sua zona; i minuti tra l'ultima lettura e la fine della sessione vanno all'ultima classe letta.
- **Zona nota più frequente**, calcolo: un voto di maggioranza sui minuti (`zt` con il peso `zq`, Q218), esatto quando una zona ha più della metà dei minuti in capitale e in zona iniziale.

### 3.6 Le fasce dei livelli

Il segnale dei **livelli fermi** si misura **per ora in linea**, non per giorno di calendario: un personaggio che non entra mai non è fermo, è inattivo, e lo conta già M8 ([SPEC-12 §3](SPEC-12-officer-tools.md#3-inattività-per-account-m83)). Le ore per livello sono una **nostra stima** del passo di un giocatore normale; nessuna tabella dell'esperienza è copiata.

| Fascia | Ore in linea per livello attese (`h`) |
|---|---|
| 1–9 | 0,25 |
| 10–19 | 0,6 |
| 20–29 | 1,2 |
| 30–39 | 2 |
| 40–49 | 3 |
| 50 – massimo − 1 | 4,5 |
| livello massimo (`GetMaxPlayerLevel`, ripiego 60) | segnale spento; il suo peso va alle zone (§5.1) |

Livelli attesi nella finestra `E = H / h` (`H` = ore in linea osservate, `h` della fascia del livello all'inizio della finestra); livelli guadagnati `G` = livello alla fine meno livello all'inizio. Il segnale è `max(0, 1 − G / E)` solo con `E ≥ 1` (abbastanza ore per aspettarsi almeno un livello), altrimenti 0. Le fasce si tarano in M21.4 con i profili di prova (§5.5) e restano in un punto solo (`Security.BANDS`, M21.2, con `Security.Stagnation` e `Security.LevelsPerHour`; Q211).

### 3.7 La chat di gilda

- **SEC-15** A ogni `CHAT_MSG_GUILD` il contatore della settimana del mittente cresce di uno. Il mittente è il `guid` del messaggio; senza GUID, il nome intero cercato nel roster; se non si trova, il messaggio non si conta. Il gestore dell'evento non legge il primo argomento (`text`), e il test lo prova (SEC-03).
- L'osservatore conta solo ciò che riceve mentre è in linea: la chat ha la stessa copertura delle sessioni (§3.4). I messaggi dell'osservatore stesso si contano come gli altri.
- Si contano anche i messaggi scritti da un personaggio di un membro con Accord: non c'è nessuna differenza tra chi usa l'addon e chi no.

### 3.8 I segnali incrociati (M21.3)

- **Tempo in gruppo.** I minuti in gruppo con membri di **altri account**, dalla finestra dell'indice sociale (record `coplay`, il massimo tra gli osservatori, NET-13). Si **leggono** quando si calcola il punteggio e non si registrano una seconda volta (decisione 5.4). Alla piega di una settimana (§4.4) i minuti di quella settimana entrano nei totali di sempre, finché i record `coplay` ci sono (90 giorni). Il tempo in gruppo c'è solo per i membri con Accord e i loro compagni di gruppo: un membro senza Accord che gioca solo con altri senza Accord ha 0 minuti, e il peso di questo segnale va solo verso il basso (§5.1), quindi non lo penalizza. M21.3 lo conta **per personaggio** (le coppie del personaggio con personaggi di un altro account, non tutto l'account: un alt della banca non prende i minuti del suo main), con i giorni del regno della finestra presi come giorni UTC (`SecurityCross:GroupWindow`, `GroupWeek`; Q219).
- **Account.** Il personaggio è nello stesso account **provato** (elenco reciproco, ADR 0006) di un altro personaggio della gilda: è un alt dichiarato da un membro con Accord. Un'unione solo da nota pubblica `main:`/`alt:` (ACC-05) conta meno, perché nessuno la verifica (§5.1). Un account provato i cui altri personaggi sono tutti fuori dalla gilda non dà collegamento (`SecurityCross:AccountLink`, Q219).
- **Alternanza** (decisione 5.6). Una **alternanza** è: un personaggio A esce e un personaggio B entra entro **120 s** (o il contrario). Ogni osservatore tiene, per personaggio, al più **3 compagni candidati** con il numero di alternanze e i giorni in cui sono avvenute. Un candidato si **scarta** quando i due personaggi si vedono **in linea insieme** in una lettura (non possono essere lo stesso account di gioco), o quando sono già nello stesso account provato. Un candidato diventa un **suggerimento** con almeno **3 alternanze in almeno 2 giorni diversi** nella finestra del punteggio. Il suggerimento **abbassa** il punteggio e dice agli ufficiali `Probably an alt of <Name>` / `Probabilmente un alt di <Nome>`. M21.3 ha confermato i numeri (Q213) e fissato il resto (Q219): contano solo un inizio e una fine **visti** (mai un capo tagliato, SEC-12); un inizio può stare fino a 30 s prima dell'altra fine (sono stime a metà dell'intervallo); un'alternanza si scrive per **tutti e due** i personaggi; con 3 candidati pieni lascia il posto, nell'ordine, un candidato senza alternanze nella finestra, uno visto insieme, uno con una sola alternanza nella finestra, altrimenti la nuova alternanza si perde (`dropped`). I candidati stanno **per personaggio, non per settimana** (§4.2).
- **Tempo di raid** (decisione 5.7). Un **raid di gilda** è il tempo in cui l'osservatore è in un gruppo di raid con almeno **10 membri della gilda** (o almeno metà del gruppo, se il gruppo è più piccolo). In quel tempo, a ogni lettura, ogni personaggio della gilda in linea va a `ri` (minuti dentro il raid) se è nel gruppo, a `ro` (minuti in linea fuori dal raid) se no. Un evento del calendario del gioco della gilda (`calendarType` `GUILD_EVENT` con `eventType` raid) o un evento di Accord (`raidev`) in corso **senza** un osservatore nel raid non dà nulla: nessuno vede il gruppo (copertura, Q214). Un evento del calendario **non** allarga la definizione (Q219): con un osservatore nel raid basta il gruppo, senza nessuno nel raid non si sa nulla, e un membro senza ruolo di ufficiale non riferisce nulla (SEC-02). Il gruppo si legge dai nomi del roster del raid (`GetRaidRosterInfo`) e dalla lettura del gruppo di [SPEC-07 §3.1](SPEC-07-reputation-social.md#3-indice-sociale) (`CoPlay:GuildMembersInGroup`); se un posto del raid non si legge (un valore segreto, S7), in quella lettura nessun minuto va a `ro`: il segnale sottostima, non inventa un'assenza.

## 4. L'indice compatto

### 4.1 La sessione aperta

Una sessione aperta esiste solo mentre il personaggio è in linea: `{ g = GUID, b = inizio, cut = vero se l'inizio non è stato visto, z = minuti per classe finora, l0 = livello all'inizio }`, in memoria. Per non perdere le sessioni con un `/reload`, l'elenco delle aperte si salva anche in `GuildKey:Data().officer.secOpen` con l'ora dell'ultima lettura: all'avvio, se quell'ora è di meno di 180 s fa, le sessioni continuano; altrimenti si chiudono come tagliate a quell'ora. Alla chiusura la sessione diventa contatori della sua settimana (§4.2) e sparisce.

### 4.2 Gli aggregati settimanali

Per ogni settimana l'osservatore tiene un **record suo** (insieme `secwatch`, §6.1) con un aggregato per ogni personaggio che ha visto in linea in quella settimana. I personaggi mai visti in linea non hanno riga.

| Campo | Contenuto |
|---|---|
| `c` | sessioni tagliate |
| `h1`–`h5` | sessioni complete per durata: sotto 2 min, 2–5, 5–30, 30–120, 120 e oltre |
| `m` | minuti in linea osservati |
| `zc`, `zn`, `zw`, `zi` | minuti in capitale, in zona iniziale, nel mondo aperto, in istanza |
| `zt` | indice della capitale o zona iniziale con più minuti (`0` nessuna) |
| `g` | messaggi in chat di gilda |
| `l0`, `l1` | livello alla prima e all'ultima lettura della settimana |
| `ro`, `ri` | minuti in linea durante un raid di gilda fuori dal gruppo e dentro |
| `zq` | il peso del voto di `zt` (minuti, Q218) |

Una riga si scrive come una stringa di numeri in base 36 separati da virgole, nell'ordine della tabella (`Security.FIELDS`; uno zero è vuoto e gli zeri in fondo si omettono: circa 35 byte), con il GUID come chiave. I **compagni di alternanza** non stanno nella riga settimanale ma in un campo **per personaggio** (`sec.alt[GUID]`, M21.3, Q219): fino a 3 candidati `chiave,n,t,g1.g2…` separati da `;`, con la chiave = il GUID senza `Player-`, `n` = alternanze di sempre, `t` = 1 se visti insieme, e i numeri dei giorni (base 36, giorni dal 1970-01-01 UTC) delle ultime **6** alternanze. Così il loro peso non cresce con le settimane, e `n` è anche il dato di sempre di §4.4. I totali di sempre (§4.4) sono una riga dello stesso tipo nell'ordine di `Security.LIFE`. Fino a M21.4 le righe stanno solo nei dati dell'ufficiale (`officer.sec`, Q218). Una sessione che passa la mezzanotte della fine della settimana si divide tra le due settimane (i minuti), e conta come sessione nella settimana del suo inizio.

### 4.3 La settimana

Una settimana va dal **lunedì alle 00:00 UTC** alla domenica alle 23:59 UTC e si scrive `AAAASS` (settimana ISO). È la stessa per ogni ufficiale, in ogni fuso orario, e non dipende da una funzione del client: così le copie di più ufficiali si uniscono per la stessa chiave. Il reset settimanale del gioco (`C_DateAndTime.GetSecondsUntilWeeklyReset`, nel dump) cambia con la regione e il server; M21.2 ha tenuto la settimana ISO in UTC (Q217): il reset del gioco cambia con la regione.

### 4.4 La piega nei totali di sempre e il decadimento

- **Finestra viva**: la settimana in corso e le **7** precedenti restano come aggregati settimanali (8 settimane). Il punteggio usa le ultime **4** (§5).
- **Piega**: quando una settimana esce dalle 8, un osservatore la **piega** nei **totali di sempre** dei suoi personaggi: le copie della settimana si uniscono (§6.3) e i numeri si sommano al record del personaggio nell'insieme `secwatch` (`life:<n>`, §6.1). Poi la settimana si cancella (scadenza di `Store:Prune` 9 settimane dopo la sua fine, uguale su ogni client, così i riepiloghi convergono).
- **Totali di sempre** per personaggio: settimane osservate, prima e ultima settimana, sessioni (tagliate e complete), sessioni brevi e lunghe, minuti in linea, minuti per classe di zona, messaggi in chat, livello più alto visto, `ro`, `ri`, minuti in gruppo con membri (`gm`, sommati una volta alla piega da `SecurityCross:Fold`), il compagno di alternanza con più alternanze e il suo numero (il candidato con `n` più alto in `sec.alt`, §4.2), e il **punteggio di lungo periodo**.
- **Decadimento**: il punteggio di lungo periodo è una media che decade con una **mezza vita di 8 settimane**: a ogni settimana piegata `L ← 0,917 · L + 0,083 · S_w`, dove `S_w` è il punteggio (§5.2) della sola settimana piegata. Si mostra nel tooltip (`Long-term: 23`) e non decide la luce: la luce è delle ultime 4 settimane. Una settimana senza osservazioni del personaggio non si piega e non fa decadere nulla. M21.4 (Q220): `S_w` è la formula di §5.2 sulla sola riga della settimana, con i minuti in gruppo di quella settimana, l'account e l'alternanza alla fine della settimana; una settimana con meno di 3 sessioni o 30 minuti del personaggio non ha `S_w` e non fa decadere nulla.
- I totali di sempre restano **per sempre** (decisione 6), anche per un personaggio uscito dalla gilda (§6.5).

### 4.5 Il budget di byte

- **SEC-16 Budget per personaggio**: al più **1024 B** per una copia di tutto ciò che si tiene di un personaggio: le 8 righe settimanali, la riga dei totali di sempre e l'etichetta, misurati con `Config.EstimateSize`. Stima: una riga settimanale circa 60 B (75 con un compagno), la riga di sempre circa 80 B, un'etichetta con motivo al più 200 B: circa 760 B nel caso pieno. Il test di M21.2 simula un anno di settimane e controlla che un personaggio stia sotto il budget (le settimane oltre le 8 sono piegate). **Misura di M21.2**: dopo un anno di settimane simulate (due giorni a settimana con cinque accessi di ogni durata, zone di ogni classe, chat) un personaggio pesa **574 B**; il caso peggiore (ogni campo grande come una settimana intera di minuti) è circa 90 B per riga e **838 B** con 8 settimane e i totali di sempre, senza etichetta. **Misura di M21.3**: i candidati di alternanza pesano circa 50 B con un compagno (circa 625 B per il personaggio dell'anno simulato) e al più **150 B** con 3 compagni pieni: il caso peggiore senza etichetta diventa **988 B**, sotto il budget. Con un'etichetta piena (*Malicious* con 120 B di motivo) il caso peggiore impossibile (ogni campo pieno insieme) lo supera; M21.4 misura l'etichetta con i record (Q219).
- **Copie**: per ogni settimana chiusa si tengono al più **3 copie** di osservatori diversi (§6.3), quindi un personaggio pesa al più circa 2,2 KB in tutto; la settimana in corso tiene la copia di ogni osservatore (Q220).
- **Misura di M21.4** (`Tests/test_security_score.lua`): un'etichetta *Malicious* con 120 B di motivo pesa **242 B** come record; un personaggio con 4 settimane e quell'etichetta pesa **439 B**; il caso peggiore impossibile (ogni campo pieno insieme) arriva a **1230 B** con l'etichetta (988 B senza): il budget di 1024 B vale per il caso plausibile, e si accetta (Q220).
- **Una gilda**: 300 personaggi attivi a settimana, 3 copie, 8 settimane: circa 450 KB di aggregati, più circa 25 KB di totali di sempre per 300 personaggi (che crescono solo con i personaggi nuovi, non con il tempo). Solo i client degli ufficiali li tengono. La misura va in [SPEC-10 R6](SPEC-10-risks-open-questions.md#1-rischi) con M21.4.
- **Una parte** di record `secwatch` sta sotto gli 8192 B stimati come gli altri insiemi degli ufficiali: un record settimanale ha al più **8 parti** (circa 1000 personaggi attivi; con le righe più piene di M21.4 ne stanno 947); oltre, i personaggi con meno minuti si lasciano fuori e si contano (`dropped`, `/accord debug`). Un record `life:<n>` oltre gli 8192 B lascia fuori i personaggi visti da più tempo (il `lw` più vecchio), contati anche loro (Q220).

## 5. Il punteggio

### 5.1 I segnali e i pesi

Si calcola sulla **finestra** delle ultime 4 settimane (la corrente e le 3 prima), con le righe unite di §6.3. Ogni segnale che **alza** vale da 0 a 1 e si moltiplica per il suo peso; la somma dei pesi che alzano è 100. I segnali che **abbassano** sottraggono punti.

| Segnale | Direzione | Peso | Valore |
|---|---|---|---|
| Sessioni brevi | alza | 35 | con almeno 3 sessioni complete: `(brevi / complete) · min(1, brevi / 6) · f`, `f` = 1 senza sessioni lunghe, 0,5 con una, 0 con due o più |
| Livelli fermi per ora in linea | alza | 15 (0 al livello massimo) | §3.6 |
| Zone ferme | alza | 25 (40 al livello massimo) | con almeno 30 minuti osservati: quota dei minuti in capitale e in zona iniziale; i minuti in zona iniziale contano solo se nella finestra il personaggio non ha guadagnato livelli |
| Silenzio in chat di gilda | alza | 15 | con almeno 3 sessioni (complete o tagliate): `max(0, 1 − messaggi / sessioni)` |
| In linea durante un raid di gilda, fuori dal gruppo | alza | 10 | con almeno 30 minuti `ro`: `min(1, ro / 90)`, per 0,25 se ha anche minuti `ri` |
| Tempo in gruppo con membri di altri account | abbassa | fino a 40 | 1 punto ogni 15 minuti nella finestra |
| Alt dichiarato di un membro con Accord | abbassa | 60 (25 se unito solo da una nota) | §3.8 |
| Alternanza con un membro (suggerimento) | abbassa | 30 | §3.8 |
| Minuti dentro un raid di gilda | abbassa | fino a 20 | 1 punto ogni 30 minuti `ri` |

### 5.2 La formula

`S = clamp(round(Σ peso · valore dei segnali che alzano − Σ punti dei segnali che abbassano), 0, 100)`.

Esempi (da provare in M21.4 come profili, §5.5):

- 14 accessi di 2 minuti e mezzo in 4 settimane, nessun livello, sempre in capitale, nessun messaggio, livello 30: sessioni 35, zone 25, chat 15; i livelli fermi valgono 0, perché 0,6 ore in linea non bastano ad aspettarsi un livello a quella fascia (`E` = 0,3 < 1): **75, rosso**. Lo stesso al livello 1 (`E` = 2,3): 90. Al livello massimo: `35 + 40 + 15` = 90.
- Un raider al livello massimo: nessuna sessione breve, il 15% del tempo in capitale (6), scrive in chat (0), 10 ore in gruppo (−40), 6 ore nei raid (−12): **0, verde**.
- Un giocatore casual al livello 25: 12 sessioni di 40–90 minuti, 3 livelli in 12 ore (`E = 10`, 0,7 · 15 = 10,5), il 20% in capitale (5), silenzioso (15): **31, verde**.
- Un personaggio della banca di un membro con Accord: come il primo esempio, 90 − 60 = **30, verde**. Lo stesso personaggio senza Accord ma con 4 alternanze in 3 giorni con il suo membro: 90 − 30 = **60, giallo**, con `Probably an alt of <Nome>`. Senza nessuno dei due: **rosso**, ed è un falso positivo che l'etichetta *Lecito* chiude ([SPEC-10 R52](SPEC-10-risks-open-questions.md#1-rischi)).

Pesi e soglie stanno in un punto solo (`SecurityScore.WEIGHTS`, `SecurityScore.LIGHTS`) e si tarano in M21.4 (Q205). **M21.4** li ha provati con i profili di §5.5 sulle righe unite di 4 settimane (`Tests/test_security_score.lua`) e li tiene **senza modifiche** (Q220): alt spia **74, rosso** (35 + 24,3 zone + 15 chat; la copertura di prova è 20 h, e con 8 h è grigio), raider **0, verde**, casual **31, verde**, personaggio della banca con Accord **30, verde** (90 − 60), alt non dichiarato **60, giallo** con `Probably an alt of <Nome>` (90 − 30), lo stesso senza collegamento e senza alternanza **90, rosso** (il falso positivo di R52 che chiude un'etichetta).

### 5.3 Le luci e il caso neutro

| Luce | Punteggio | Parola (EN / IT) | Forma |
|---|---|---|---|
| verde | 0–39 | `Usual activity` / `Attività consueta` | cerchio pieno |
| giallo | 40–64 | `Worth a look` / `Da guardare` | triangolo |
| rosso | 65–100 | `Unusual activity` / `Attività insolita` | ottagono |
| grigio | nessuno | `Not enough data` / `Dati insufficienti` | cerchio vuoto |

- **SEC-17 Caso neutro.** La luce è grigia, **senza numero**, quando nella finestra: il personaggio ha meno di **3 sessioni** osservate (complete o tagliate) **o** meno di **30 minuti** osservati, **oppure** la copertura della gilda è sotto le **10 ore**. Il tooltip dice perché (`Seen online 1 time in the last 4 weeks.` / `Officers observed 6 h in the last 4 weeks.`) e il punteggio di lungo periodo, se c'è.
- Un personaggio **mai visto in linea** nella finestra ha la luce grigia con `Not seen online` / `Non visto online`: l'inattività è di M8, e la pagina rimanda alla pagina *Inactive*.
- **La parola accompagna sempre la luce**, e la forma cambia con la luce (decisione 11): la luce non si legge mai dal solo colore, anche nei modi per i colori ([ui-style](ui-style.md)). Le icone scelte in M21.5 ([ui-icons](ui-icons.md), Q222): `fiber_manual_record` (verde), `warning` (giallo), `report` (rosso), `radio_button_unchecked` (grigio), `check` (*Cleared*), `dangerous` (*Malicious*); la pagina e la scheda hanno `security`.
- **Nessuna parola** dice *spy*, *spia*, *suspect* o *sospetto*: *Suspected* è solo un'etichetta messa da un ufficiale (§7), mai un risultato del calcolo.

### 5.4 I fatti

Il tooltip (e la sezione della scheda del membro) dice i fatti della finestra, sempre con la copertura. Le righe senza dati si omettono.

```
Unusual activity · 75/100
Last 4 weeks, observed by officers for 31 h (5%):
14 logins · average 2m 30s · 11 under 5 minutes · 0 over 30 minutes
Online 0.6 h · level 30 → 30 · 0 levels per online hour
Zones: 96% in a capital, always in Orgrimmar · 0% in instances
Grouped with members: 0 min
Guild chat: 0 messages
Online during a guild raid, not in it: 75 min
Probably an alt of <Name> (4 alternations on 3 days)
Account: no known link
Long-term: 64 · first seen in week 2026-49
Label: Suspected · by <officer>, 2026-12-10
A hint, not proof: check before acting.
```

I fatti di decisione 4 ci sono tutti: accessi, durata media, livelli guadagnati e per ora in linea, zone, ore in linea, minuti in gruppo, messaggi in chat, tempo in linea durante un raid fuori dal gruppo, il membro con cui alterna. Il testo è nella lingua dell'interfaccia; i numeri con `Locale` come altrove.

### 5.5 Profili di prova

M21.4 prova il calcolo con cinque profili inventati di 4 settimane, in `Tests/test_security_score.lua`: un **casual** (verde), un **raider** (verde), un **personaggio della banca** con l'account di Accord (verde), un **alt spia** (rosso), un **alt non dichiarato** di un membro che alterna con lui (giallo, con il compagno). Più due casi limite: un personaggio con 2 sessioni (grigio) e uno *Lecito* (nessun segnale).

## 6. Insiemi solo per ufficiali e sincronizzazione

### 6.1 Gli insiemi

M21 aggiunge due insiemi a `Store.SETS` (in coda a `Store.SET_ORDER`), entrambi **riservati** con `officerTool = true`, con le regole di [SPEC-12 §1.2](SPEC-12-officer-tools.md#12-insiemi-solo-per-ufficiali) (OFF-01…OFF-03), del trasporto (OFF-04, OFF-05) e del canale non provato (OFF-07…OFF-09).

| Insieme | Id | Contenuto | Autore ammesso | `maxBytes` | Conservazione |
|---|---|---|---|---|---|
| `secwatch` | `w:<GUID osservatore>:<AAAASS>:<p>` (`p` = 1–8) | gli aggregati di una settimana visti da un osservatore (§4.2), con `cov` | l'osservatore stesso, ufficiale | 8192 | 9 settimane dopo la fine della settimana |
| `secwatch` | `life:<n>`, `n` = `Hash.Fast(GUID) % 16` | i totali di sempre dei personaggi del gruppo `n` (§4.4), con `upto` = l'ultima settimana piegata | un ufficiale | 8192 | nessuna: per sempre |

La forma dei record (M21.4, `Data/SecurityScore.lua`): una parte della settimana è `{ o = osservatore, wk = AAAASS, p, cov = minuti, r = { [GUID] = riga }, a = { [GUID] = candidati di alternanza } }`, con `a` solo nella settimana in corso (i candidati sono per personaggio, §4.2); un record di sempre è `{ n, upto, r = { [GUID] = riga di sempre } }`. L'autore di una parte deve essere il suo osservatore (`o`); un'etichetta è `{ l, r = motivo }`. Fino a M21.4 la piega andava in `officer.sec.life`; ora va nei record `life:<n>` e `officer.sec.life` resta solo come ripiego senza gli insiemi (la funzione non è mai stata accesa in una versione pubblicata: nessuna migrazione).
| `seclabel` | `<GUID personaggio>` | l'etichetta (§7) | un ufficiale | 512 | un'etichetta tolta (`l = ""`) scade dopo 60 giorni; le altre per sempre |

- **SEC-20** Un record `life:<n>` ha `rev` = `upto` come numero (`AAAASS`): vince sempre la piega più recente; due ufficiali che piegano la stessa settimana danno la stessa `rev` e vince il `time` più recente (regola di sempre). Chi piega legge prima il record che ha e piega solo le settimane dopo `upto`.
- **SEC-21** Gli insiemi di M21 non entrano nel riepilogo `HELLO`/`BHELLO`, né in `s` né in `m` di `OHELLO`: un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente ([SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)). Hanno un **riepilogo proprio** (§6.2), mai `"extra"` né un altro tipo esistente.
- **SEC-22** Il client di un membro li rifiuta da chiunque (OFF-01); un ufficiale li accetta solo da un mittente ufficiale nel proprio roster (OFF-02, `authorAny`); viaggiano solo su `OFFICER` o in whisper a un ufficiale (OFF-04, OFF-05) e restano su questo computer finché il canale non è provato (OFF-07). Un client senza M21 li ignora.

### 6.2 Il riepilogo `sc`

Un campo nuovo **`sc`** di `OHELLO`, per **gruppo** come `m` ([SPEC-12 §1.5](SPEC-12-officer-tools.md#15-sincronizzazione-tra-ufficiali)):

| Gruppo | Contenuto | Gruppi al massimo |
|---|---|---|
| `secwatch:<AAAASS>` | i record settimanali di quella settimana | 9 |
| `seclife:<n>` | il record `life:<n>` | 16 |
| `seclabel:<n>`, `n` = `Hash.Fast(GUID) % 8` | le etichette | 8 |

Ogni gruppo è una voce di 11 byte come quelle di `m`: al massimo 33 voci, circa 360 B. La risposta in whisper dell'ufficiale designato, i pezzi di 2,5 KB e la coda `O|<mittente>` sono quelli di SPEC-12 §1.5. Un `OHELLO` senza `sc` (un client senza M21) non riceve mai record di questi insiemi.

- **Pubblicazione**: un osservatore con il canale provato manda il record della settimana in corso al più **una volta ogni 60 minuti** e all'uscita, solo se è cambiato (il record cresce a ogni lettura e si rimanda intero, come la cronologia); una settimana chiusa una volta; una piega e un'etichetta dopo i 5 s di sempre. M21.4: il record si scrive dopo ogni lettura completa del roster, ma la settimana in corso al più una volta ogni 60 minuti e solo nelle parti cambiate; una settimana chiusa quando è diversa da ciò che è già scritto; all'uscita (`PLAYER_LOGOUT`) la settimana in corso si scrive comunque e arriva agli altri con il riepilogo successivo. Prima che il canale sia provato i record restano su questo computer (OFF-07) e partono con il confronto di `sc` (OFF-09).

### 6.3 L'unione delle osservazioni di più ufficiali

Più ufficiali online insieme osservano le stesse sessioni: le loro copie **non si sommano**.

- **SEC-23 Per personaggio e settimana vince una copia**: quella con più minuti osservati del personaggio (`m`); a parità la copia con più copertura (`cov`); poi quella con il più piccolo hash del GUID dell'osservatore. Tutti i campi del personaggio (sessioni, zone, chat, livelli, raid, compagni) vengono da quella copia, così restano coerenti tra loro. Stessi record, stesso risultato su ogni client.
- **Copertura della gilda** in una settimana: la `cov` più alta tra le copie (SEC-14).
- **SEC-24 Al più 3 copie per settimana**: un client tiene i 3 record settimanali con la `cov` più alta (a parità il più piccolo hash dell'osservatore) e scarta gli altri, anche alla ricezione. La regola è uguale su ogni client, quindi i riepiloghi convergono. Una copia con poca copertura conta poco comunque. **M21.4** (Q220): la regola vale per le settimane **chiuse**; la settimana in corso tiene la copia di ogni osservatore, perché la sua `cov` cresce su ogni client in momenti diversi e la regola faceva scartare a turno le copie degli altri a ogni scrittura (misura: 579 B/min per ufficiale e circa 700 copie scartate in 6 ore, contro 56 B/min senza). L'unione conta comunque al più 3 copie di ogni settimana. Una copia non tenuta alla ricezione non è un errore del mittente.
- **I compagni di alternanza** (M21.4, Q220): ogni osservatore manda i suoi nel campo `a` della settimana in corso; per personaggio e compagno vince la copia con più alternanze nella finestra, e un compagno visto *in linea insieme* da un osservatore qualsiasi si scarta (prova che non è lo stesso account di gioco).
- **Il limite dell'unione**: due ufficiali che hanno osservato due metà diverse della stessa settimana non danno una settimana intera; vince la metà più lunga. Giorni separati per copia costerebbero sette volte i byte; la copertura mostrata lo rende visibile (R54, Q208).

### 6.4 Un ufficiale retrocesso

Come OFF-10 ([SPEC-12 §1.6](SPEC-12-officer-tools.md#16-un-ufficiale-retrocesso)): quando nessun personaggio dell'account nella gilda è più ufficiale, il client cancella i record di `secwatch` e `seclabel`, le sessioni aperte (`secOpen`) e i dati in memoria, e smette di osservare. Non tiene nulla, nemmeno i totali di sempre: il file di salvataggio si potrebbe leggere fuori dal gioco. Se viene promosso di nuovo, le 8 settimane, i totali di sempre e le etichette gli tornano dagli altri ufficiali con la sincronizzazione (Q209).

### 6.5 Un personaggio che esce, rientra o cambia nome

- **Esce**: niente più settimane nuove; le sue righe settimanali scadono come le altre e la piega le porta nei totali di sempre; i totali e l'etichetta restano **per sempre** (decisione 6, come le note estese degli ex membri). La pagina lo mostra solo con il filtro `Former members` / `Ex membri`, con `left on <data>` dalla cronologia (`gone`, SPEC-12 §2.1).
- **Rientra** con lo stesso GUID: la storia continua (totali, etichetta, lungo periodo) e il tooltip dice `Back in the guild since <data>`. Un'etichetta *Meschino* di prima si vede subito.
- **Cambia nome** (stesso GUID): nulla cambia, la pagina mostra il nome attuale. Un personaggio ricreato ha un GUID nuovo e riparte da zero (Q210).

## 7. Le etichette

| Etichetta (IT) | Nome nell'interfaccia (EN) | Significato | Effetto |
|---|---|---|---|
| Sospetto | `Suspected` | un ufficiale vuole che gli altri lo tengano d'occhio | il punteggio resta quello calcolato; la riga ha l'etichetta e il filtro `Suspected` la trova; nessun'altra conseguenza |
| Verificato | `Verified` | un ufficiale ha controllato chi è (per esempio un alt noto di un membro, un amico fidato) | **esclude dal segnale**: la luce diventa `Cleared` / `Verificato` (forma: spunta, colore neutro), il punteggio si mostra attenuato solo nel tooltip |
| Lecito | `Legitimate` | l'attività è insolita ma ha una spiegazione (un personaggio della banca, un giocatore con poco tempo) | **esclude dal segnale**, come *Verificato*, con la parola `Cleared` |
| Meschino | `Malicious` | **confermato ostile**: un ufficiale ha controllato e il personaggio agisce contro la gilda (per esempio passa informazioni a una gilda rivale, truffa i membri) | la luce **resta rossa** qualunque sia il punteggio, con la parola `Malicious` / `Meschino` al posto di quella della luce; l'etichetta si vede a **ogni ufficiale** nella pagina, nella colonna e nella scheda del membro, anche dopo un'uscita e un rientro; **nessuna** azione automatica (SEC-01) |

- **SEC-25** Solo un ufficiale mette, cambia o toglie un'etichetta, dalla pagina e dalla scheda del membro (M21.5). Un'etichetta tiene **chi** l'ha messa (l'autore del record) e **quando** (`time`); si mostra sempre così (`by <ufficiale>, <data>`; un autore non più nel roster è `a former officer`). Vince la scrittura più recente (`rev`), come le note estese.
- **Motivo**: facoltativo, al più 120 byte (testo pulito come le note estese, ONT-02), **obbligatorio per *Meschino***: un'accusa grave deve dire perché. Il motivo si vede agli ufficiali nel tooltip.
- **Togliere** un'etichetta scrive `l = ""` (una revisione nuova, così arriva a tutti), che scade dopo 60 giorni.
- Un'etichetta vale per il **personaggio**, non per l'account: un alt non la eredita. La scheda del membro mostra però le etichette degli altri personaggi dell'account.
- Un'etichetta non entra nelle esportazioni (EXP-01 vale anche per M21: né punteggi, né fatti, né etichette).

## 8. Le viste (M21.5)

### 8.1 La pagina *Security*

Nome: **Security** / **Sicurezza** (non *Audit*: dice a che cosa serve, Q203). Una pagina della destinazione *Officers*, dopo *Timeline*, visibile solo a un ufficiale (e nella demo).

- In alto: la copertura delle ultime 4 settimane, lo stato del canale degli ufficiali (`Officer channel: working` / `not proven yet`, come SPEC-12 §1.4) e la frase `A hint, not proof: check before acting.`
- **Tabella** ordinabile, una riga per personaggio della gilda: personaggio (colore della classe), main o account (`Accounts:MainOf`), luce con parola e punteggio, accessi e durata media nella finestra, livelli per ora in linea, quota in capitale e zona iniziale, messaggi in chat, copertura del personaggio (minuti osservati), etichetta. Ordine predefinito: punteggio decrescente, i grigi in fondo, gli esclusi (*Verified*, *Legitimate*) dopo i grigi.
- **Filtri**: luce (`All`, `Unusual`, `Worth a look`, `Usual`, `Not enough data`), etichetta (`Any`, `No label`, ognuna delle quattro), `Show cleared` (spento), `Former members` (spento).
- Un clic su una riga apre la scheda del membro; un menu con `Set label…`, `Clear label`, `Open member card`.
- **Stato vuoto**: prima di abbastanza copertura la pagina dice `Accord is still observing. Scores appear after about 10 hours of officer time online.` / `Accord sta ancora osservando. I punteggi compaiono dopo circa 10 ore di ufficiali online.`; con il modulo spento (un membro, la demo senza dati) non c'è.

### 8.2 La colonna del roster

Nella vista ufficiali del roster una colonna **Security** / **Sicurezza**, stretta: l'icona della luce e il punteggio (o l'icona sola per grigio, *Cleared*, *Malicious*), ordinabile, con il tooltip dei fatti (§5.4). Si vede solo a un ufficiale, come le altre colonne degli ufficiali.

### 8.3 La scheda del membro

Una sezione **Security** solo per gli ufficiali: i fatti di §5.4 per il personaggio, sotto le righe brevi degli altri personaggi dell'account, e i comandi dell'etichetta.

### 8.4 Accessibilità

Ogni vista nuova ha la sua revisione (decisione 11), con le regole di [ui-style](ui-style.md) e di SPEC-25 §11: la luce sempre con la forma, il numero e la parola, mai il solo colore; contrasto dei testi e delle icone nei tre temi e nei modi per i colori; la misura dei caratteri scelta dal giocatore; tutto ciò che è nel tooltip anche nella scheda del membro (che si apre con la tastiera); schermi piccoli: le colonne meno importanti (zone, chat) si nascondono prima del nome e della luce; stati vuoti chiari.

## 9. Trasparenza

Il pannello "Cosa condivido" (M7.6) lo dice (il wiki non ha più la pagina Privacy and data, tolta il 2026-12-02) a **ogni membro**, in M21.6:

> **What officers observe.** When an officer with Accord is online, their Accord notes when your characters come online and go offline, the kind of zone they are in, their level, and how many messages they write in guild chat, **never the text**. It also uses your group time with guildmates and your declared alts. From these, officers get a hint about unusual activity, which stays with them and is never shown to members. Accord never kicks anyone or changes ranks: officers decide by hand.

> **Che cosa osservano gli ufficiali.** Quando un ufficiale con Accord è online, il suo Accord registra quando i tuoi personaggi entrano ed escono, il tipo di zona in cui sono, il loro livello e quanti messaggi scrivono nella chat di gilda, **mai il testo**. Usa anche il tempo in gruppo con i compagni di gilda e i tuoi alt dichiarati. Da questo gli ufficiali ricevono un indizio sull'attività insolita, che resta a loro e non si mostra mai ai membri. Accord non espelle nessuno e non cambia i gradi: decidono gli ufficiali, a mano.

- Nel pannello la voce è **per tutti**, anche per chi non è ufficiale, perché parla dei suoi dati (a chi: `officers`; contenuto: la frase qui sopra; nessun interruttore: il membro non salva nulla, quindi non ha nulla da spegnere).
- Per un ufficiale il pannello aggiunge `Security` (gli aggregati osservati da questo personaggio, per settimana; le etichette scritte), a chi: `officers, on the officer channel`, e finché il canale non è provato `only on this computer`.
- **Deciso in M21.6 (Q223, proposta in attesa della risposta)**: il membro vede l'avviso **solo nel pannello e nel wiki** (più il testo del rilascio), mai nel riepilogo all'accesso né una volta sola: non c'è nulla da salvare per ricordarlo (SEC-02) e Q215 non vuole righe di sicurezza nel riepilogo. Le voci del pannello sono `secobs` (*What officers observe*, per tutti, con l'interruttore `security` acceso, nessun record) e `security` (*Guild security*, solo ufficiali, le etichette scritte da questo personaggio).

## 10. Traffico e spazio

- **Spazio** (§4.5): budget di 1024 B per personaggio per copia, al più 3 copie per settimana, totali di sempre che crescono solo con i personaggi nuovi. Una sessione aperta vive solo mentre il personaggio è in linea, in `secOpen` (che sopravvive a un `/reload`).
- **Traffico** (misurato in M21.4 in `Tests/test_sync_sim.lua`, scenario di SPEC-12 §1.5 con 5 ufficiali): **budget** di **100 B/min in media per ufficiale** per gli insiemi di M21, oltre ai 150 B/min degli strumenti di M8; il client più carico resta entro i 2 KB/min di SPEC-02 §4; nessun record di M21 su `GUILD` o in whisper a un membro (il simulatore lo controlla su ogni messaggio); un membro non riceve nulla. Stima: un record settimanale di 150 personaggi attivi è circa 10 KB prima della compressione del codec, mandato al più una volta all'ora: circa 170 B/min prima della compressione, intorno a 60–80 B/min dopo. Se la misura supera il budget, la settimana in corso si manda ogni 2 ore. **Misura di M21.4**: 5 ufficiali che osservano gli stessi 150 personaggi per 6 ore, con la settimana che cresce ogni 10 minuti e 5 etichette, mandano **56 B/min in media per ufficiale** per M21 (i `REC` di `secwatch` e `seclabel` più il campo `sc`, contato prima della compressione); il client più carico manda 106 B/min in tutto; nessun record di M21 su `GUILD` o al membro, che non tiene nulla; ogni ufficiale tiene le stesse copie e le 5 etichette. La settimana in corso resta a una volta all'ora.
- **Un ufficiale nuovo** riceve le 8 settimane (al più 3 copie l'una), i 16 record di sempre e le etichette, a pezzi, con il limite di trasferimento di SPEC-12 §1.5 se serve.

## 11. Demo, diagnostica, prove

- **Demo** (M7.4): la gilda inventata riceve 8 settimane di aggregati inventati da due ufficiali inventati, i cinque profili di §5.5, una etichetta per tipo e un personaggio uscito. Nella demo nulla si osserva né si invia.
- **`/accord debug`**, sezione `Security`: modulo acceso o no e perché, stato del canale, fonti delle sessioni attive (roster, righe di sistema, presenza del club), id delle zone che non rispondono, sessioni aperte, record per insieme, copie scartate (SEC-24), personaggi lasciati fuori (`dropped`), dimensione stimata. Mai nomi, GUID, zone o testi (SPEC-09 §6).
- **Prove** (offline): `Tests/test_security.lua` (sessioni da roster simulato con e senza righe di sistema, sessioni tagliate, istogramma, zone dai nomi simulati del client, livelli, conteggio della chat senza il testo, settimana UTC, piega, budget dopo un anno, un membro non salva nulla), `Tests/test_security_cross.lua` (tempo in gruppo letto, account, alternanza vera e coincidenza, raid), `Tests/test_security_score.lua` (profili, luci, caso neutro, etichette, unione delle copie), lo scenario in `Tests/test_sync_sim.lua`, e il test statico di OPS-01 sui file nuovi.

## 12. Che cosa dice il dump e che cosa resta da verificare

Il dump (`../WoW-Addons/docs/api.json`, Forever 1.60.1, build 70170) ha: gli eventi `CHAT_MSG_SYSTEM`, `CHAT_MSG_GUILD` (con `guid`), `GUILD_ROSTER_UPDATE`, `CLUB_MEMBER_PRESENCE_UPDATED`, `CALENDAR_UPDATE_EVENT_LIST`, `GROUP_ROSTER_UPDATE`; le funzioni `C_GuildInfo.GuildRoster`, `C_Club.GetGuildClubId`, `C_Club.GetMemberInfo` (con `presence` e `zone`), `C_Map.GetMapInfo`, `C_Map.GetMapChildrenInfo`, `C_DateAndTime.GetSecondsUntilWeeklyReset`, `GetMaxPlayerLevel`, `GetRealZoneText`, `C_Calendar.GetNumDayEvents`, `C_Calendar.GetDayEvent`, e tra le globali `GetGuildRosterInfo`, `GetGuildRosterLastOnline`, `GetRaidRosterInfo`, `IsInRaid`, `GetNumGroupMembers`, `UnitIsInMyGuild`. Restano **[verificare]** nel gioco (lista dei controlli di M21.6):

- le righe di sistema dei membri che entrano ed escono: le stringhe globali `ERR_FRIEND_ONLINE_SS` e `ERR_FRIEND_OFFLINE_S` non sono nel dump, e il server di Forever potrebbe non mandarle per la gilda;
- `CLUB_MEMBER_PRESENCE_UPDATED` per il club della gilda;
- che cosa dice la zona del roster per un personaggio in un'istanza;
- gli `uiMapID` delle capitali e delle zone iniziali e i nomi che `C_Map.GetMapInfo` e `C_Map.GetMapChildrenInfo` danno su Forever (l'enum `UIMapType` non è nel dump);
- il costo della lettura del roster ogni 60 s in una gilda grande (M21.2);
- `OFFICER` per i messaggi addon (S5): senza, ogni ufficiale vede solo ciò che ha osservato lui (R3).
