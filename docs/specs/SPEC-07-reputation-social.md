# SPEC-07: Reputazione e indice sociale

## 1. Scopo

Due segnali diversi: i **like** dicono quanto un giocatore è apprezzato dagli altri; l'**indice sociale** misura in automatico se un giocatore gioca con tanti compagni diversi oppure sempre con lo stesso gruppetto, e la **mappa dei gruppi** mostra se la gilda si divide.

## 2. Like

Decisioni D1 e D2, [ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md).

| ID | Requisito |
|---|---|
| LIKE-01 | Un account dà **al massimo un like** a ciascun altro account. Il pulsante Like compare su ogni personaggio del destinatario; dopo il voto sparisce da tutti. |
| LIKE-02 | Mai a se stessi né ai personaggi del proprio account. |
| LIKE-03 | **Irrevocabile**: non esiste "togli like". |
| LIKE-04 | **Anonimo**: l'interfaccia mostra solo il totale dell'account destinatario, su tutti i suoi personaggi. Nessuna vista dice chi ha votato. |
| LIKE-05 | Il voto viaggia in whisper a un **ufficiale online** (il notaio), mai su `GUILD`. Se nessun ufficiale è online il voto aspetta in coda e la tab mostra "pending". |
| LIKE-06 | Il notaio verifica (mittente in gilda, account noto, non se stesso, non già votato), calcola lo pseudonimo `HMAC-SHA256(salt, tokenDelVotante)` e pubblica la voce `{pseudonym, target, day}` su `GUILD`. |
| LIKE-07 | Il `salt` lo crea il primo ufficiale o il GM con l'addon, viaggia solo su `OFFICER` e resta solo nei client degli ufficiali. Se l'ultimo ufficiale con il salt lascia la gilda, un nuovo salt riparte da zero solo per i voti nuovi: le voci vecchie restano valide. |
| LIKE-08 | Classifica: vista Reputation con l'elenco degli account ordinabile per like; visibile a tutti. |
| LIKE-09 | Chi non ha l'addon può ricevere like (sul personaggio, che si unisce al suo account quando installa l'addon) ma non darne. |

Limiti noti, scritti nella wiki: il notaio vede chi ha votato nel momento in cui riceve il voto; un ufficiale con un addon modificato potrebbe inventare voti (come nel gioco, gli ufficiali sono fidati); un addon modificato che copia il token di un altro membro blocca i voti di entrambi (`conflict`) finché uno dei due non smette.

Da M14 ([SPEC-18](SPEC-18-board-polls-kudos.md)) lo stesso notaio conta anche i **voti dei sondaggi** (un voto per account, con uno pseudonimo per sondaggio, §5) e inoltra i **kudos**, il motivo facoltativo di un like nuovo, al destinatario (§6); il like resta questo.

### 2.1 Il segreto e il notaio (`Data/Notary.lua`, M4.1)

- **Chi tiene il salt**: solo ufficiali e GM. Un client tiene i salt (`GuildKey:Data().salts`, per gilda) solo finché il suo personaggio è ufficiale, li cancella se viene retrocesso, e non risponde né accetta un salt da chi non è ufficiale nel **proprio** roster. Una retrocessione avvenuta mentre era offline (revisione DAT-07): 60 secondi dopo l'accesso (o un cambio di gilda) un client che è membro sia per il ruolo del gioco sia per il grado della propria riga del roster cancella i salt rimasti su disco. Il salt corrente non ruota ([SPEC-10](SPEC-10-risks-open-questions.md) Q262). Un salt = 32 byte casuali, scritti in Base64.
- **Casualità**: il client non ha una fonte casuale sicura (nessuna API nel dump di Forever). `Hash.RandomBytes` fa l'hash SHA-256 di un serbatoio di entropia con molte letture fresche (l'orologio del profiler in un ciclo che varia, gli orologi del frame e del server, la memoria di Lua, gli indirizzi di tabelle nuove) e con gli orari di arrivo dei messaggi dell'addon raccolti nella sessione (`Hash.Stir`); il serbatoio si rinnova a ogni estrazione. Non è un generatore crittografico, ma il salt non si indovina dall'ora in cui è nato.
- **L'hash nel client**: SHA-256 e HMAC-SHA-256 sono in Lua puro (`Core/Hash.lua`). La libreria `bit` di WoW Forever è la vecchia BitLib (`band`, `bor`, `bxor`, `bnot`, `lshift`, `rshift`, `arshift`, `mod`) **senza** `ror`, `rol` e `tobit` (visto nel gioco, 2026-11-30): fino alla `v0.16.0` l'hash chiedeva `bit.ror` e su Forever non andava, quindi nemmeno pseudonimi, like e kudos tramite il notaio, voti dei sondaggi e Secret Santa. Ora usa solo `band` e `bxor` a due argomenti; rotazioni, scorrimenti e somme sono aritmetica esatta modulo 2^32, e ogni risultato di `bit` si riporta in 0 .. 2^32−1 (una BitLib può darli con segno). I test girano con il `bit` di Forever, con risultati senza segno e con segno. La sezione *Hash* di `/accord debug` dice se l'hash funziona su questo client (SHA-256 di "abc" contro il valore noto) e quali funzioni di `bit` ci sono (R40).
- **Scambio**: messaggi `SALT` su `OFFICER`. 15–30 s dopo l'accesso (o la promozione) un ufficiale chiede (`k = "q"` con le impronte dei salt che ha: 12 cifre esadecimali di un hash, mai il salt); chi ha salt che mancano a chi chiede li manda (`k = "s"`) dopo 0,5–3 s, a meno che un altro ufficiale li abbia già mandati su `OFFICER`. Chi sente impronte che non ha chiede a sua volta (al massimo una volta al minuto). I messaggi `SALT` hanno 60 s di vita: non si salvano per l'accesso dopo.
- **Ripiego per S5** **[verificare]**: finché il client non ha visto un messaggio addon su `OFFICER` (capacità `officerAddonChannel` diversa da `available`), ogni messaggio `SALT` parte **anche** in whisper a ogni ufficiale con l'addon sentito di recente (`Sync:Peers`), e una domanda arrivata in whisper ha la risposta in whisper.
- **Creazione**: un ufficiale che 45 s dopo aver chiesto non ha ancora un salt lo crea e lo manda. Se due ufficiali lo creano insieme, si tengono **tutti** (un anello di al massimo 8, i più vecchi) e tutti usano lo stesso salt **corrente**: il più vecchio per data di creazione, poi per impronta. Il notaio controlla il doppio voto con **ogni** salt dell'anello (M4.2), quindi due salt non permettono due voti.
- **LIKE-07**: se esce l'ultimo ufficiale che ha i salt, il primo ufficiale che chiede senza risposta ne crea uno nuovo; le voci vecchie restano valide, ma il controllo del doppio voto per i voti dati con il salt perso non c'è più (limite scritto nella wiki).
- **Scelta del notaio**: il client stesso se è un ufficiale con un salt; altrimenti gli ufficiali con l'addon sentiti di recente, in ordine di un hash di GUID dell'ufficiale e GUID del votante (sempre lo stesso per un votante, distribuito tra gli ufficiali), saltando quelli già provati per quel voto (`Notary:Choose`). Nessuno disponibile: il voto resta in coda (LIKE-05).

### 2.2 Voti e libro (`Data/Likes.lua`, M4.2)

- **Coda del votante**: `Likes:Give(guid)` mette il voto in una coda tenuta su questo computer per la gilda (`GuildKey:Data().likes`, comune a tutti i personaggi dell'account, con l'elenco degli account già votati). Ogni 15 s i voti in coda vanno in `WHISPER` (`VOTE`, `g` = GUID del destinatario, `n` = numero casuale) al notaio scelto da `Notary:Choose`. Nessun ufficiale online: il voto aspetta (`pending`). Un `VOTE` vive 40 s e non si salva per l'accesso dopo (la coda sì).
- **Ricevuta**: il notaio risponde in `WHISPER` con `LEDGER` (`g`, `n`, `r` = esito, `e` = la voce nuova). `ok` e `dup` (già votato) segnano l'account come votato e il pulsante sparisce da tutti i suoi personaggi; `self`, `target` e `conflict` tolgono il voto dalla coda; `nosalt`, `unknown` e `rate` riprovano più tardi (lo stesso ufficiale dopo 60 s; uno che non risponde entro 45 s dopo 5 minuti, intanto si prova il successivo). Una ricevuta conta solo se viene da un ufficiale del proprio roster e porta il numero del voto.
- **Controlli del notaio** (LIKE-06): mittente nel roster, account noto (il suo record `accounts` con il token), destinatario membro della gilda e non dell'account del votante (`self`), nessun personaggio fuori dall'account del votante che pubblichi lo stesso token (`conflict`: il token è pubblico e si potrebbe copiare, e una copia avrebbe lo stesso pseudonimo), al massimo 20 voti al minuto per mittente (`rate`). Un ufficiale con un salt fa da notaio ai propri voti, senza messaggi.
- **Voce**: `{ pseudonym, tag, target, day }`, autore = il notaio. `pseudonym` = le prime 32 cifre esadecimali (128 bit, troncamento ammesso da RFC 2104) di `HMAC-SHA256(salt, token del votante)`; `tag` = le prime 16 di `HMAC-SHA256(salt, "char:" .. GUID del personaggio che vota)`; `day` = giorno del reame. Id = `<prime 16 cifre dello pseudonimo>:<GUID del destinatario>`. La voce va nello `Store` del notaio e la sincronizzazione la manda su `GUILD` come `REC` dell'insieme `likes`, con le stesse regole di ogni record.
- **Doppio voto**: il notaio confronta, con **ogni** salt dell'anello, gli pseudonimi di ogni token dei personaggi del votante e i tag di ogni suo personaggio con le voci che hanno come destinatario un personaggio dell'account del destinatario. Così è `dup` anche un voto ridato dopo un token nuovo (un altro computer), da un alt, a un alt, o con il salt di un altro ufficiale.
- **Solo aggiunte** (LIKE-03): lo `Store` accetta una voce di `likes` solo da un ufficiale (NET-12), solo con `rev` 1, solo con l'id ricavato dal contenuto, e non sostituisce mai una voce che ha (`immutable`). L'autore non deve essere ancora ufficiale: una voce resta valida se il notaio è uscito o è stato retrocesso (LIKE-07).
- **Totale** (LIKE-04): il numero di `pseudonym` **distinti** fra le voci il cui destinatario è un personaggio dell'account; i personaggi uniti solo da una nota pubblica (`main:` / `alt:`) non contano. Quando due personaggi si uniscono più tardi (elenco reciproco, o lo stesso BattleTag: [SPEC-05 §3](SPEC-05-roster-alts-contacts.md), correzione del 2026-11-30) i loro like si sommano senza contare due volte lo stesso votante.
- **Uno per giocatore anche con il BattleTag** (correzione del 2026-11-30): l'account del votante e quello del destinatario sono quelli uniti anche per BattleTag. Il notaio rifiuta come `dup` un secondo like a un altro personaggio con lo stesso BattleTag e un like dato da un altro personaggio con lo stesso BattleTag (anche con un altro token: due account di gioco), e come `self` un like fra i due; il pulsante sparisce da tutti i personaggi. I like già dati a due personaggi ora uniti contano una volta per votante (pseudonimi distinti). Limite: due like già registrati prima della correzione da due account di gioco dello stesso giocatore (due token, quindi due pseudonimi) restano due, perché senza il salt nessun membro può sapere che sono dello stesso votante; i nuovi sono rifiutati.

### 2.3 Interfaccia dei like (`UI/Reputation.lua`, M4.3)

- **Scheda del membro**: una sezione *Likes* con il totale dell'account ("uguale su tutti i personaggi") e, se si può votare, il pulsante **Like** nella riga in alto della scheda; il primo clic chiede conferma (il pulsante dice *Confirm* e sotto compare "un like non si può ritirare"), il secondo entro 8 s dà il like. Poi la riga dice "in attesa di un ufficiale" (LIKE-05) o "hai dato il like": in entrambi i casi il pulsante non c'è, qualunque personaggio dell'account abbia votato e qualunque personaggio del destinatario si guardi (la memoria è nei dati salvati dell'account su questo computer; da un altro computer il pulsante può ricomparire e la ricevuta `dup` lo toglie); sui propri personaggi non c'è nessuna azione (LIKE-02).
- **Roster**: nessuna colonna dei like (tolta dal proprietario il 2026-11-30); il suggerimento della riga dice se il like è dato o in attesa.
- **Vista Reputation** (LIKE-08), per tutti: una riga per account con almeno un personaggio nella gilda (il main se è nella gilda, altrimenti il personaggio di livello più alto). Colonne (proprietario, 2026-11-30): un **cuore** senza sfondo (vuoto: like non dato, un clic lo dà, con conferma; pieno: dato; orologio: in attesa; nessuno sul proprio account), il **badge** e il **nome** nel colore della classe (con *+n* per gli altri personaggi e *(tu)* sul proprio account), il **BattleTag** e il nome **Discord** condivisi dall'account ([SPEC-05 §4](SPEC-05-roster-alts-contacts.md#4-contatti); vuoti se non condivisi, i propri letti dal gioco e dalle impostazioni), ultimo accesso dell'account (non nella pagina stretta), totale dei like. Livello e grado non ci sono più (proprietario, 2026-11-30). Si ordina dalle intestazioni; la casella di ricerca del pannello filtra per qualunque personaggio dell'account; un clic sulla riga apre la scheda del membro nel Roster. Nessuna riga dice chi ha votato (LIKE-04).
- **Badge dei like** (proprietario, 2026-11-30): la quota = like ricevuti / **giocatori della gilda con almeno un personaggio nei primi cinque gradi** (Guild Master e i quattro sotto: indice di grado 0–4), al massimo 100%. Cambia solo l'**icona**: tutti i badge sono **pieni** e nel **colore della classe** del giocatore, come il nome (proprietario, 2026-11-30; sostituisce il colore per livello dello stesso giorno):

  | Quota | Icona |
  |---|---|
  | nessun like | `heart_broken` |
  | fino al 10% | `kid_star` |
  | oltre 10 e fino al 25% | `military_tech` |
  | oltre 25 e fino al 50% | `workspace_premium` |
  | oltre 50 e fino al 75% | `emoji_events` |
  | oltre il 75% | `crown` |

  Il tooltip del badge dice la quota e il numero dei giocatori. Nel tema chiaro il colore si scurisce come quello delle icone dei ruoli (`RosterView.PaintRoleIcon`). La colonna dei personaggi e quella del posto non ci sono più.
- Un rifiuto del notaio (`self`, `target`, `conflict`) si dice in chat. La vista ha **modalità** in un **menu laterale** a sinistra della pagina, come la Banca (`Widgets.SideMenu`, proprietario, 2026-11-30; [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)): *Like* `favorite`, *Sociale* `forum`, *Gruppi* `hub` (solo ufficiali), *Qualcuno di nuovo* `person_search`; la modalità aperta sta in una card accanto. Nel pannello dentro la finestra della gilda e in una pagina più stretta di 700 il menu mostra solo le icone. Una modalità riservata agli ufficiali non ha la riga per gli altri.
- **Aspetto (M6.14, [`ui-style.md`](ui-style.md) §3).** Le modalità sono una fila di chip (`Widgets.ChipRow`), nascosta quando ce n'è una sola. I like: righe da 28 pt con il posto (mono), il quadratino e il nome nel colore di classe, il totale in `accent-text` e il pulsante **Like** secondario (il tooltip è quello dell'addon); l'intestazione ha lo stile della `DataTable` con la colonna ordinata in `accent-text`. L'indice sociale sta in una card (titoli H2, righe attenuate `text-3`, le righe di un giocatore si illuminano al passaggio del mouse). La mappa dei gruppi è una card; ogni gruppo ha un colore del tema (`Theme.SERIES`), i punti sono cerchi. *Someone new*: righe da 30 pt con il quadratino di classe, *Whisper* secondario e *Invite* primario. Nessun colore scritto nei file.

## 3. Indice sociale

[ADR 0008](../adr/0008-social-breadth-index-from-co-play.md).

### 3.1 Registrazione (da M2, D6)

- SOC-01: ogni 60 s, se il giocatore è in un gruppo o raid (`IsInGroup`, `GetNumGroupMembers`, `UnitGUID("party1..4"/"raid1..40")`, `UnitIsInMyGuild`) con almeno un altro membro della gilda, aggiunge 1 minuto a **ogni coppia** di membri della gilda presenti nel gruppo **[verificare]** S7.
- SOC-02: si conta anche dentro istanze e raid; l'invio dei dati aspetta la fine del lockdown.
- SOC-03: i dati si pubblicano una volta all'ora e alla disconnessione, per giorno; si uniscono con il **massimo** per coppia e giorno.

Realizzazione (`Data/CoPlay.lua`, M2.6; nessuna vista, solo `/accord debug` con i conteggi):

- Un `C_Timer.NewTicker` di 60 s, avviato all'accesso. Ogni conteggio legge il gruppo (`Compat.Group.Members`), tiene i membri della gilda (`UnitIsInMyGuild`, altrimenti il roster) e aggiunge 1 minuto a **ogni coppia** tra loro, il giocatore compreso. Un membro con GUID nascosto (valore segreto) si riconosce dal nome, se leggibile, tramite il roster; se anche il nome è nascosto si **conta come illeggibile e si lascia fuori**, mai indovinato (`/accord debug` ne dà il numero). Quando almeno un conteggio riconosce i membri senza buchi la capacità `groupGUIDs` passa a `available` **[verificare]** S7.
- Il giorno è quello del calendario del reame (`C_DateAndTime.GetCurrentCalendarTime`, altrimenti la data UTC del `GetServerTime`), come numero `AAAAMMGG`. Una coppia non supera 1440 minuti al giorno.
- **Pubblicazione**: una volta all'ora, alla disconnessione (`PLAYER_LOGOUT`) e al primo conteggio del giorno dopo (per ieri). I minuti si tengono in memoria e partono solo quando cambiano; il lockdown ritarda l'invio (Transport), non il conteggio (SOC-02). Dopo un `/reload` il conteggio riparte da quanto era stato pubblicato.
- **Record a pezzi**: id = `<osservatore>:<giorno>:<n>`, al massimo 100 coppie per record (una raid di 40 ha 780 coppie: 8 pezzi, ciascuno sotto il limite di 8 KB), ogni pezzo con almeno una coppia dell'osservatore (regola NET-13). Solo i pezzi cambiati si riscrivono.
- Più osservatori dello stesso gruppo danno il **massimo** per coppia e giorno (`Store:MergeMax`), non la somma: provato con tre client del simulatore nello stesso gruppo (10 minuti, non 30). Conservazione 90 giorni (`Store:Prune`).

### 3.2 Calcolo

Per ogni account `a` nella finestra degli ultimi 30 giorni:

- `m_b` = minuti giocati con l'account `b` (somma sui giorni, alt uniti); `M = Σ m_b`
- `p_b = m_b / M`
- **compagni effettivi** `N = exp(−Σ p_b · ln p_b)`
- `A` = account attivi nella finestra (almeno 60 minuti di gioco di gruppo in gilda)
- **indice** `= min(100, round(100 · N / (A − 1)))`

| Esempio (A = 41) | N | Indice |
|---|---|---|
| 100 ore sempre con le stesse 4 persone, in parti uguali | 4 | 10 |
| 100 ore, metà con 1 amico e il resto sparso su 20 persone | ≈ 8,9 | 22 |
| 60 ore divise in modo uguale fra 30 persone | 30 | 75 |

- SOC-04: sotto 5 ore di gioco di gruppo in gilda nella finestra l'indice è "not enough data".
- SOC-05: la scheda membro mostra l'indice, `N`, il numero di compagni distinti e i 5 compagni principali con la loro quota.
- SOC-06: il calcolo si fa in locale, al massimo una volta ogni 10 minuti, a pezzi per non bloccare il client.

Realizzazione (`Data/Social.lua`, M4.4; i tre esempi qui sopra sono test numerici in `Tests/test_social.lua`):

- **Finestra**: i 30 giorni del reame che finiscono oggi, oggi compreso (`Social.CutoffDay`, aritmetica delle date senza `time()`).
- **Osservatori**: per giorno e coppia di personaggi vale il **massimo** tra gli osservatori, mai la somma (NET-13).
- **Account**: i personaggi diventano account con `Accounts:AccountKey` (i personaggi **provati** dall'elenco reciproco; una nota `main:`/`alt:` non unisce nulla, come per i like); una coppia di due personaggi dello stesso account si lascia fuori; i minuti si sommano sui giorni e sui personaggi.
- **Minuti**: `M` = Σ `m_b` conta i minuti **per compagno**: un'ora con quattro compagni di gilda vale quattro ore. Le coppie non dicono quanto tempo il giocatore è stato in gruppo, solo con chi; "5 ore" (SOC-04) e "60 minuti" (per `A`) si misurano così.
- **A** = gli account con almeno 60 minuti nella finestra; l'indice c'è solo con almeno 5 ore e `A ≥ 2`.
- **A pezzi** (SOC-06): una coroutine che si ferma ogni 40 record (o giorni, o account) e riparte al frame dopo con `C_Timer.After(0)`; si ricalcola solo se i dati sono cambiati e l'ultimo calcolo ha più di 10 minuti (o se si chiede esplicitamente), la prima volta 90 s dopo l'accesso. Misura offline: 200 account e 30 giorni (circa 3000 coppie) in circa 10 ms. Il risultato tiene anche il grafo degli account (minuti per coppia di account) per la mappa dei gruppi e i compagni suggeriti.

Interfaccia (`UI/Social.lua`, M4.5):

- **Scheda del membro** (SOC-05): sezione *Social index* con l'indice su 100, i compagni effettivi su quanti giocatori attivi, i compagni diversi, il tempo con compagni di gilda (contato per compagno) e i 5 con cui ha giocato di più con la loro quota; un **tooltip** sulla riga dell'indice spiega cosa misura (e che non dice chi è un buon giocatore, R7). Sotto le 5 ore: "dati insufficienti (x h delle 5 h)"; senza gioco di gruppo: "nessun gioco di gruppo negli ultimi 30 giorni"; prima del primo calcolo: "in calcolo".
- **Roster**: nessuna colonna Social (tolta il 2026-11-27); l'indice è nella scheda del membro e nella vista Reputation, per chi lo vede.
- **Vista Reputation, modalità Social**: il proprio indice con lo stesso dettaglio; per chi vede gli altri, l'elenco di tutti per indice (dati insufficienti in fondo), una riga apre la scheda.
- **Chi vede cosa** (SOC-12, Q3 **ancora aperta**): è attuata la proposta di SPEC-10, ognuno il **proprio** indice, ufficiali e GM quello di **tutti** (e la mappa, M4.6). Il punto da cambiare quando il proprietario decide è uno solo: `Social.OTHERS_VISIBLE_TO` in `Data/Social.lua` (`"officers"` o `"everyone"`). Il calcolo resta locale e uguale per tutti: la regola decide solo cosa si mostra.

### 3.3 Mappa dei gruppi

- SOC-10: grafo degli account (peso = minuti insieme); comunità con *label propagation* pesata; **modularità** `Q` come indice di mescolanza della gilda ("bassa: tutti giocano con tutti", "alta: gruppetti").
- SOC-11: vista con l'elenco delle comunità (membri, minuti interni contro minuti verso l'esterno) e un grafo dei giocatori come la vista grafo di Obsidian (proprietario, 2026-11-30; prima un disegno a cerchi).
- SOC-12: visibile a tutti per l'indice personale; la mappa completa è per ufficiali e GM (domanda Q3 in [SPEC-10](SPEC-10-risks-open-questions.md)).

Realizzazione (`Data/GroupMap.lua`, `UI/GroupMap.lua`, M4.6):

- **Grafo**: quello dell'indice sociale (minuti per coppia di account negli ultimi 30 giorni), calcolato una volta per risultato.
- **Comunità**: *label propagation* pesata e deterministica: ogni account parte con la propria etichetta; a turni, in ordine fisso, prende l'etichetta con più minuti tra i suoi compagni (a parità tiene la propria, altrimenti la più piccola); si ferma quando un turno non cambia nulla (al massimo 30). Stessi dati, stessi gruppi su ogni client.
- **Modularità** `Q = Σ_c [L_c/m − (d_c/2m)²]` (m = minuti di tutte le coppie, `L_c` minuti dentro `c`, `d_c` somma dei minuti degli account di `c`); lettura: sotto 0,3 "ben mescolata", da 0,3 "qualche gruppo", da 0,5 "gruppetti".
- **Grafo** (proprietario, 2026-11-30: "come la vista grafo di Obsidian"): un nodo per account (colore del suo gruppo, raggio `6 + 5·√compagni` in unità del mondo) e un collegamento per ogni coppia con **almeno 60 minuti** insieme. Disposizione a forze come quella di Obsidian (in stile d3): centratura 0,52, repulsione 10 (esatta, tutte le coppie), forza dei collegamenti 1 divisa per il grado minore, distanza 250; 300 passi con `alpha` che scende a 0,001 e attrito 0,4; poi fino a 60 giri di **collisione** che lasciano 8 unità tra i bordi di due punti. Deterministica: partenza a fillotassi, ordine fisso (gruppo, compagni, chiave), nessun numero casuale; stessa immagine a ogni apertura e su ogni client. Calcolata una volta per risultato dell'indice; corre a passi (`GroupMap.StepLayout`), al massimo 8 ms per fotogramma, così una gilda grande la distribuisce su qualche fotogramma (200 account: circa 2,6 s offline).
- **Vista** (modalità *Groups* della vista Reputation, solo per ufficiali e GM finché Q3 è aperta): il riepilogo (lettura e valore di `Q`, giocatori, gruppi, ore insieme), il grafo su una tela grafite ([ui-style §9.14](ui-style.md#914-il-grafo-dei-gruppi-proprietario-2026-11-30)) e la tabella dei gruppi con i giocatori (per minuti insieme) e i minuti dentro il gruppo contro quelli con il resto della gilda (l'alternativa accessibile del grafo). Sul grafo: la rotella avvicina verso il puntatore (da 0,5 a 8 volte la vista intera), il trascinamento sposta, − / + / *Adatta* fanno lo stesso con i pulsanti; i nomi compaiono in dissolvenza tra 1,3 e 2 volte la vista intera. Il puntatore su un punto: il punto e le sue linee in viola, i compagni restano, il resto al 15 %; un tooltip in un angolo (dalla parte opposta al punto) dice gruppo, compagni, ore e i primi 5 compagni con le ore. Un clic apre la scheda del membro. Le linee sono `Line` (`CreateLine`, `SetStartPoint`, `SetEndPoint`, `SetThickness`: nel dump, **[verificare]** nel client) agganciate ai centri dei punti, quindi zoom e trascinamento non le ricalcolano.
- Provato offline: due triangoli uniti da un ponte debole danno due gruppi e `Q = 2·(30/61 − 1/4) ≈ 0,4836`; quattro gruppetti danno "gruppetti"; 200 account in pochi millisecondi; il grafo è uguale a ogni calcolo, nessun punto ne tocca un altro, a passi si arriva alla stessa immagine; passaggio del mouse, zoom, trascinamento e clic nella vista.

### 3.4 Compagni suggeriti

- SOC-20: riquadro "Play with someone new": membri **online adesso**, di livello compatibile, con cui il giocatore ha giocato meno di 30 minuti negli ultimi 30 giorni; pulsanti Whisper e Invite (azioni del giocatore).

Realizzazione (`UI/Suggest.lua`, M4.7): modalità *Someone new* della vista Reputation, per tutti. "Livello compatibile" = al massimo 5 livelli di differenza; i minuti sono quelli del grafo dell'indice sociale (tutti i personaggi dei due giocatori; senza un calcolo ancora fatto valgono 0); una riga per giocatore (il suo personaggio online più vicino di livello), prima chi ha meno minuti insieme, poi il livello più vicino, al massimo 12. **Whisper** apre la casella della chat con `/w Nome ` (l'addon non manda nulla); **Invite** chiama `C_PartyInfo.InviteUnit` (nel dump; altrimenti `InviteUnit`, **[verificare]**) e lo dice in chat.
