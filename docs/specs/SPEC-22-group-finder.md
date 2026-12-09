# SPEC-22: Cercagruppi di gilda

Specifica della milestone M18 ([roadmap](../roadmap/M18-group-finder.md)): il cercagruppi della gilda di M9 ([SPEC-13 §6](SPEC-13-action-center-notices.md#6-guild-group-finder-m96m97)) diventa **semplice come il *Looking For Group* del gioco**, solo per i membri della gilda. Una scheda sola, **divisa in due**: a sinistra i gruppi attivi, a destra *Create group*; quando il gruppo del giocatore è pubblicato, la parte di creazione si riduce a un riepilogo compatto e lo spazio che libera mostra le **richieste di unirsi**.

**Le decisioni del proprietario del 2026-11-30** ("semplice come quello del gioco", PR #249 e #251) **sostituiscono** il disegno per ruolo del 2026-11-27: non ci sono più l'intervallo di livello per ruolo, le classi consigliate e il modulo in tre passi. Un desiderio come "druido feral" va nella nota del capo.

**Criterio di uscita** (M18.6, nel gioco):

- un capo crea un gruppo da 5 per una spedizione come guaritore;
- si cercano allora un tank e tre danni, senza che il capo li scelga;
- un membro del livello giusto vede il gruppo, chiede di unirsi come tank con un messaggio, e il capo riceve un avviso;
- il capo accetta; l'invito parte dal clic del capo, e il membro riceve un avviso;
- la richiesta di un altro membro è rifiutata con un messaggio, che il membro legge nel suo avviso;
- un giocatore fuori dalla fascia di livello dell'attività vede la richiesta spenta;
- un gruppo *Flex* prende qualunque ruolo;
- un membro con un Accord più vecchio vede il gruppo come un annuncio semplice.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). M18.1 scrive solo questa specifica: **nessun codice cambia**. **M18.2** scrive i dati (`Data/Groups.lua`, `Data/GroupActivities.lua`, `Compat.Group.Roles` e `Compat.Group.Leads`), dietro l'interruttore spento; dove il codice ha insegnato qualcosa, la sezione lo dice (*In M18.2*).

## 1. Principi

Valgono le regole di M9 così come sono: GRP-01…GRP-07 ([SPEC-13 §6.1](SPEC-13-action-center-notices.md#61-principles), §6.5, §6.6) e LFG-01…LFG-07 ([SPEC-13 §7.2](SPEC-13-action-center-notices.md#72-rules)). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| GFD-01 | **Semplice come il gioco** | per creare bastano l'attività e il proprio ruolo: la dimensione e i ruoli cercati vengono da soli (§3.2, §3.3). Nessun livello per ruolo, nessuna classe consigliata, nessuna specializzazione |
| GFD-02 | **Solo il capo scrive e risponde** | l'annuncio è sempre scritto dal personaggio che guida il gruppo del gioco (`author`, GRP-02); le risposte alle richieste partono solo dal suo client. Chi non guida il gruppo non crea (§5) |
| GFD-03 | **L'invito solo dal clic** | *Accept* invita nel gestore del clic del capo, come GRP-07: Accord non accetta da solo, non invita da solo e non converte mai il gruppo in incursione |
| GFD-04 | **Un client più vecchio non resta fuori** | ogni annuncio di M18 resta un annuncio **valido** per un client di M9: campi nuovi solo facoltativi, nessun valore nuovo nei campi che M9 controlla (`kind`, `status`, `why`, le chiavi di `need`), un record entro il limite di 384 B che M9 applica (§3.6); un client di M9 lo mostra come un annuncio semplice (§3.7) |
| GFD-05 | **Il client del capo controlla di nuovo** | una richiesta si controlla anche sul client del capo: la fascia di livello dal roster del gioco, un posto libero per il ruolo, l'attesa dopo un rifiuto (§4.3); un pulsante spento sul client del candidato non basta |
| GFD-06 | **Mai attraverso altri addon** | come [SPEC-21](SPEC-21-professions-assistant.md) PRF-03: Accord non legge altri addon né i loro messaggi |
| GFD-07 | **Lo stesso traffico** | nessun insieme nuovo e nessun riepilogo nuovo: l'insieme `groups` resta volatile (GRP-03), `GASK` resta com'è; i campi nuovi costano pochi byte (§10) |

## 2. Moduli, interruttore, dati locali

### 2.1 L'interruttore `groupfinder`

Tutto M18 è dietro un interruttore nuovo, **`groupfinder`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), che **vuole** `groups` (`Features.REQUIRES`, come `auctions` vuole `econ`). È stato **spento** nei passi M18.2–M18.5 ed è **acceso da M18.6**, quando la vista di M9 ha lasciato il posto a quella nuova. M18.1 lo scrive qui; lo aggiunge M18.2. I test di M9 (`Tests/test_groups.lua`, `Tests/test_groups_view.lua`) lo spengono da sé: controllano il cercagruppi di M9, che è quello di un client prima di M18.

- **Spento**: il cercagruppi è quello di M9 in tutto. `Groups:Post` scrive record di M9; i campi nuovi (`lr`, `fx`, `ps`), e i campi nuovi di `GAPP` (`m`, `w`, `a`) non partono.
- **Sempre**, anche spento: un client di M18 **legge** i campi nuovi di un annuncio e di un `GAPP` (non costa nulla e lascia provare un client con l'interruttore acceso in mezzo agli altri).

### 2.2 File

| File | Che cosa cambia |
|---|---|
| `Data/Groups.lua` | dimensione automatica, modelli dei ruoli, Flex, `lr`, `ps`, i controlli della richiesta sul client del capo, i messaggi delle risposte, l'attesa dopo un rifiuto (M18.2); gli avvisi (M18.5) |
| `Data/GroupActivities.lua` | le categorie della vista (*Dungeon*, *Raid*, *Quest*, *PvP*, *Other*) e la dimensione di ogni istanza, come oggi |
| `Core/Compat.lua` | `Compat.Group.Roles()`: il ruolo di ogni membro del gruppo del gioco (`UnitGroupRolesAssigned`, nel dump) e il suo capo (`UnitIsGroupLeader`) |
| `UI/Groups.lua`, `UI/GroupsFinder.lua`, `UI/GroupsModel.lua` | la scheda divisa in due (M18.3 in `GroupsFinder.lua`, che sostituisce le tre pagine di M9 solo con l'interruttore acceso; M18.4 in `UI/GroupsCreate.lua`, con il suo modello `UI/GroupsCreateModel.lua`); il modello resta quello che si prova senza cornici |
| `Locales/enUS.lua`, `Locales/itIT.lua` | i testi nuovi |

### 2.3 Dati locali

| Chiave | Che cosa |
|---|---|
| `char.groups.declined[id][nome] = ora` | il capo: chi ha rifiutato per un proprio annuncio, per l'attesa di §4.4; si cancella con l'annuncio |
| `char.groups.roles[nome] = { r, at, joined }` | il capo: il ruolo con cui un candidato accettato è entrato, per i modelli (§3.3) finché resta nel gruppo. *In M18.2*: chi è accettato ma non è ancora nel gruppo del gioco tiene il suo posto per `Groups.INVITE_WAIT` (**300 s**), poi il posto torna libero; chi è entrato (`joined`) e poi esce si dimentica |
| `char.groups.shifts[id] = { t, h, d }` | il capo: i posti spostati tra i ruoli (§3.3), come differenza dal modello; si cancella con l'annuncio o con un cambio di dimensione |
| `account.settings.groupFilter.roles` | i ruoli scelti nella riga in alto (§7.2), come oggi (nessun passo di schema). *In M18.3*: la chiave facoltativa `chosen` dice che il giocatore li ha scelti (anche «nessuno»); finché manca e la lista è vuota valgono i predefiniti di §7.2, che non si salvano |

Nessuno di questi va nel backup né viaggia, come `char.groups.apps` e `char.groups.mine` di M9.

## 3. L'annuncio

### 3.1 I campi

Il record resta quello di [SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-the-groups-set) (id `<GUID del capo>:<n>`, `author` = il capo, `kind`, `act`, `min`, `max`, `size`, `need`, `have`, `note`, `meet`, `created`, `ends`, `status`, `why`), con **tre campi facoltativi nuovi** dalle chiavi corte (il limite di §3.6 conta ogni byte):

| Campo | Tipo | Regola |
|---|---|---|
| `lr` | stringa | il ruolo del capo: `t`, `h` o `d`. Scritto da ogni annuncio di M18; manca in un annuncio di M9 |
| `fx` | booleano | `true` per un gruppo **Flex** (§3.4); manca per una dimensione fissa |
| `ps` | stringa | lo stile di gioco, facoltativo: `r` (*Relaxed*), `l` (*Learning*), `c` (*Competitive*); manca se il capo non lo sceglie ([SPEC-10](SPEC-10-risks-open-questions.md) Q99) |
| `la` | stringa | dall'issue #382: gli **altri ruoli del capo**, 1 o 2 lettere tra `t`, `h`, `d`, nessuna due volte e mai `lr` ("hd"); manca se il capo ne sceglie uno solo. Il capo conta in `lr` e passa a uno di `la` quando gli altri membri tengono già tutti i posti di `lr` e uno di `la` ne ha uno libero (`Groups.PlaceLeader`, [SPEC-10](SPEC-10-risks-open-questions.md) Q250). Un client più vecchio lo ignora |

- **La regola del proprietario** (`Groups.ValidRecord`) accetta i tre campi solo con questi valori; un record di M9 senza di loro resta valido. Un client di M9 non li controlla e li tiene come sono (§3.7).
- **Il capo** è sempre l'autore di un annuncio (GFD-02): nessun campo lo dice. (Il campo `spec.leads` di M18 non c'è più dal 2026-11-30, §5.)
- **`meet`** (il punto d'incontro di M9) non è nel modulo nuovo: il punto d'incontro va nella nota, come nel gioco. Un annuncio di M9 che lo ha lo mostra nel tooltip della riga.
- **`ends`**: il modulo nuovo non chiede la durata. Un annuncio dura il massimo che M9 accetta, **4 ore** da `created`, e si chiude prima con *Delist*, quando è pieno o quando il capo esce (§6.3 di SPEC-13).

### 3.2 La dimensione automatica

La dimensione è una tra **5, 10, 20, 40** e **Flex**:

| Attività | Dimensione proposta | Che cosa può scegliere il capo |
|---|---|---|
| spedizione (`dungeon`) | quella della tabella di `Data/GroupActivities.lua`: 5 (10 per la Blackrock Spire, che la tabella di M9 ha a 10 per la parte alta) | la stessa, oppure Flex fino a quella dimensione |
| incursione (`raid`) | quella della tabella, che il gioco corregge alla prima lettura (`maxNumPlayers` di `C_LFGList`, SPEC-13 §6.4): 10, 20 o 40 | la stessa, oppure Flex fino a quella dimensione |
| missione, PvP e ogni altra attività | 5 | 5, 10, 20, 40 o Flex (2–40) |

- Come in M9, un'istanza non accetta una dimensione più grande della sua (`Groups:Post`, motivo `size`).
- **Una dimensione di M9 fuori da 5/10/20/40** (per esempio 3 o 15, che un client di M9 può ancora pubblicare) si mostra come Flex, con il conteggio (§3.7).

### 3.3 I modelli dei ruoli

Ogni dimensione fissa ha il suo **modello** (proposta della roadmap, [SPEC-10](SPEC-10-risks-open-questions.md) Q101):

| Dimensione | Tank | Guaritori | Danno |
|---|---|---|---|
| 5 | 1 | 1 | 3 |
| 10 | 2 | 2 | 6 |
| 20 | 2 | 4 | 14 |
| 40 | 4 | 8 | 28 |

**Il calcolo di `need`** (in `Groups:Post` e a ogni cambio del gruppo del gioco), uguale su ogni client che lo rifà:

1. **chi c'è già**: il capo con il suo ruolo (`lr`), più ogni membro del gruppo del gioco con il ruolo assegnato dal gioco (`UnitGroupRolesAssigned`); per chi non ne ha (`NONE`), il ruolo con cui è entrato da una richiesta di Accord (`char.groups.roles`); altrimenti l'unico ruolo della sua classe (`Groups.CLASS_ROLES`, per esempio *Hunter* = danno); altrimenti danno;
2. per ogni ruolo `need[r] = max(0, modello[r] − presenti[r])`;
3. i posti liberi sono `size − have`. Se la somma di `need` li supera (un ruolo ha più presenti del modello), si toglie dal danno, poi dai guaritori, poi dai tank, finché la somma è uguale ai posti liberi. La somma non è mai minore: ogni posto libero ha un ruolo.

Esempio: spedizione da 5, capo guaritore da solo → `need = { t = 1, d = 3 }` (le chiavi a zero non si scrivono, §3.6). Con un tank e un altro tank già nel gruppo: presenti t 2, h 1; posti liberi 2 → `need = { d = 2 }`.

- **Spostare un posto**: il capo può spostare un posto da un ruolo a un altro (in *Edit*, §7.7), sempre con la somma uguale ai posti liberi. Lo spostamento resta finché il capo non cambia di nuovo la dimensione; un cambio del gruppo del gioco riparte dal modello **più gli spostamenti** del capo.
- **Accettare** abbassa di uno `need` del ruolo accettato e alza `have`, come in M9 (SPEC-13 §6.6); quando un membro lascia il gruppo del gioco, il calcolo si rifà.
- *In M18.2*: il calcolo si rifà a ogni `GROUP_ROSTER_UPDATE` e `PARTY_LEADER_CHANGED` e a ogni passo della pulizia (60 s), e si scrive solo se `have` o `need` cambiano, con l'attesa di M9 (`REWRITE_GAP`). Il capo sposta i posti con `Groups:Update(id, { need = … })`: la somma deve essere uguale ai posti liberi, e si salva come spostamento dal modello (`char.groups.shifts`), così un cambio del gruppo la tiene.
- **Raid da 20 e 40**: lo stesso calcolo; la vista raggruppa i posti per ruolo con i numeri (§7.7).

### 3.4 Flex

Un gruppo **Flex** ha `fx = true` e una dimensione scelta dal capo da 2 a 40 (per un'istanza, fino alla sua): **nessuna regola dei ruoli**. Qualunque ruolo può chiedere; il capo cambia il numero quando vuole (*Edit*).

- **Per un client di M9**, che legge solo `size`, `need` e `have`, `need` resta valido e utile: i posti liberi `size − have` si dividono tra i ruoli, `t = floor(liberi / 3)`, `h = floor((liberi + 1) / 3)`, `d = il resto` (1 libero: un danno; 2: un guaritore e un danno; 7: 2, 2 e 3). Così la somma è uguale ai posti liberi, l'annuncio si mostra aperto finché c'è posto, e un client di M9 può chiedere con ogni ruolo che ha un posto (il danno sempre, il guaritore da 2 liberi, il tank da 3).
- **Un client di M18** con `fx = true` non legge i ruoli di `need`: mostra solo il conteggio (*4/10, any role*) e accetta qualunque ruolo finché `have < size`. Dopo ogni accettazione il client del capo riscrive la divisione.

### 3.5 La fascia di livello

Un gruppo ha la **fascia dell'attività**: per un'istanza `min` e `max` della tabella (`max` mai oltre il livello massimo del gioco); per le altre attività da 1 al livello massimo. Un annuncio nuovo parte con quella fascia. Il capo la può **restringere** (alzare `min`, abbassare `max`).

**Dall'issue #549** (proprietario, 2026-12-03) in una **spedizione** il capo può anche **alzare `max` fino a 60** (`Groups.DUNGEON_TOP`, mai oltre il livello massimo del gioco; `Groups.Limits`); `min` non scende sotto quello della tabella. **Le incursioni restano com'erano**: quelle del gioco finiscono già a 60 e si fanno al livello massimo, quindi per loro non c'è né allargamento né avviso (decisione di questo passo). La regola vale quando si scrive o si cambia il proprio annuncio (`Groups:Post`, `Groups:Update`); chi riceve controlla solo che i livelli stiano tra 1 e il massimo del gioco (`ValidRecord`, com'è da M9), quindi **anche un client più vecchio accetta** un annuncio con `max` oltre la fascia: lo mostra con quei livelli, senza avviso, e non può scriverne uno simile.

**L'avviso «niente esperienza»** (solo spedizioni; non blocca mai nulla):

- **la regola** (`Groups.NoXP`): un personaggio non prende esperienza quando anche le creature più alte della spedizione, prese uguali al `max` della sua fascia, per lui sono grigie. `Groups.GrayLevel(livello)` dà il livello di creatura più alto che è grigio: per il **livello del giocatore** lo dice il gioco (`UnitQuestTrivialLevelRange("player")`: grigia sotto `livello − intervallo`); per gli altri livelli, che il gioco non permette di chiedere, la regola del gioco da 1 a 60 (1–5 nessuna; 6–39 `livello − 5 − floor(livello/10)`; 40–59 `livello − 1 − floor(livello/5)`; 60 `livello − 9`). **[verificare]** su Forever ([SPEC-10](SPEC-10-risks-open-questions.md) Q266). Esempi: Miniere della Morte (23) dal livello 31, Monastero Scarlatto (45) dal 57, Abissi di Roccianera (60) mai;
- **dove** (`Model.NoXPText`): sotto le caselle dei livelli (nella forma compatta sopra *Create*, se lì non c'è già un altro messaggio) e nel tooltip delle caselle, quando il `max` scelto ci arriva o il livello del capo è già oltre; nel tooltip di una riga; nella casella di *Request to join* a chi non ne prende; per il capo nel tooltip della richiesta di chi non ne prende. A chi è oltre il testo parla di lui, agli altri dice da quale livello.

- Fuori dalla fascia la richiesta è **spenta** (§7.5) e il client del capo la rifiuta (§4.3).
- *Fits my level* (acceso di predefinito, come oggi; è l'inverso di *Show all level ranges* del gioco) nasconde i gruppi fuori dalla fascia; spento, si vedono con la richiesta spenta.

### 3.6 Il limite della dimensione del record

Ogni client controlla un record di `groups` con `Config.EstimateSize` contro `maxBytes = 384` ([SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-the-groups-set)), sia quando lo scrive sia quando lo riceve (`Store`, motivo `size`). Un client di M9 **rifiuta** un record più grande: non lo vede affatto.

**Che cosa costa un annuncio** (calcolato con le regole di `EstimateSize`: un testo vale la sua lunghezza + 2, un numero 8, ogni campo 4 in più della chiave e del valore; un GUID di 20 caratteri):

| Annuncio aperto | Senza nota | Spazio per la nota (384 meno il resto, meno 12 della chiave) |
|---|---|---|
| spedizione di M9 (`need` con le tre chiavi) | 324 B | 48 caratteri |
| spedizione di M18 (`lr`, `ps`, le chiavi a zero di `need` tolte) | 331 B | 41 caratteri |
| spedizione Flex di M18 (`fx` in più) | 344 B | 28 caratteri |
| attività scritta di 40 caratteri, M18 | 363 B | 9 caratteri |

**Una scoperta di M18.1** ([SPEC-10](SPEC-10-risks-open-questions.md) R41): il modulo di M9 promette una nota di 80 caratteri e un punto d'incontro di 40, ma già in M9 un annuncio con una nota lunga supera i 384 B e `Groups:Post` risponde `size`. Il calcolo è dal codice; nel client non è stato provato.

Regole di M18 (proposta, [SPEC-10](SPEC-10-risks-open-questions.md) Q102):

- **Il limite resta 384 B** in `v0.18.0` e `v1.0.0`, così ogni annuncio arriva anche a un client di M9 (GFD-04).
- **La nota ha il posto che resta**: `Groups.NoteRoom(spec)` misura il record con `EstimateSize` e dà i caratteri che restano (al massimo `MAX_NOTE` = 80). Il contatore della nota (§7.6) mostra quel numero e il modulo non scrive oltre; `Groups:Post` taglia la nota al posto che resta invece di rispondere `size`.
- **I byte si risparmiano** dove M9 lo permette: le chiavi a zero di `need` non si scrivono (M9 legge `need[r] or 0`), `ps` e `fx` solo quando servono, nessun `meet`.
- *In M18.2*: un annuncio aperto può riscriversi con una chiave di `need` in più (un Flex che si svuota, un posto spostato), e la chiusura aggiunge `why` (*replaced* costa 19 B). Per questo `NoteRoom` misura il record **con tutte e tre le chiavi** di `need`, e la chiusura e *full* scrivono `need` vuoto (con l'interruttore acceso; un client di M9 non legge `need` di un annuncio chiuso o pieno). Così nessuna riscrittura supera i 384 B. Il posto della nota è allora un po' più piccolo della tabella sopra: con un GUID di 20 caratteri circa **38** caratteri per una spedizione, 27 con lo stile, 25 per un Flex.
- Alzare il limite (per esempio a 512 B) taglierebbe fuori dai gruppi con la nota lunga chi ha ancora M9: è una scelta del proprietario per dopo `v1.0.0`, quando nessuno nella gilda usa più un Accord prima di M18.

### 3.7 Un client di M9 e un annuncio di M18, e viceversa

| Chi legge | Che cosa vede |
|---|---|
| **M9 legge M18** | un annuncio valido: tipo, attività, livelli, `size`, `need`, `have`, nota. Ignora `lr`, `fx` e `ps`. Un gruppo fisso si vede con i ruoli cercati veri; un Flex con la divisione di §3.4. Il client di M9 chiede con il suo modulo di M9 (ruolo con `need` > 0, commento), e il capo di M18 lo tratta come ogni richiesta (§4.3) |
| **M18 legge M9** | un annuncio senza `lr`: i posti occupati si mostrano senza ruolo (icona neutra, *Role unknown* nel tooltip), i ruoli cercati da `need`; una `size` fuori da 5/10/20/40 si mostra come Flex con il conteggio; `meet` nel tooltip. Le richieste vanno al capo di M9 come in M9: le sue risposte non hanno messaggio |

La versione del protocollo resta 1: i campi nuovi sono campi in più, che `Codec` lascia passare (controlla solo i campi richiesti) e che un client vecchio non legge.

### 3.8 Cambiare l'annuncio

- ***Edit***: riapre la parte di creazione già compilata (§7.6). La dimensione, i posti per ruolo, la fascia, la nota e lo stile si cambiano sullo **stesso annuncio** (`Groups:Update`, che in M18 prende anche `size`, `fx`, `lr` e `ps`), con le richieste in attesa che restano.
- **Cambiare l'attività** pubblica un annuncio nuovo: quello vecchio si chiude (`replaced`, come in M9) e le richieste in attesa ricevono `full`. Il pulsante lo dice prima: *2 requests waiting will be closed.*
- ***Delist***: chiude l'annuncio (`closed`/`leader`), come *Close* di M9, e toglie l'annuncio privato del gioco nello stesso clic (LFG-05).
- **Il capo cambia**: quando il gioco passa la guida a un altro (`PARTY_LEADER_CHANGED`, nel dump), il client del vecchio capo chiude il proprio annuncio (`closed`/`leader`: nessun valore nuovo di `why`, GFD-04) e gli dice perché (§8). Il nuovo capo, se ha Accord, può pubblicarne uno suo da *Create group* ([SPEC-10](SPEC-10-risks-open-questions.md) Q100).

## 4. Richiesta e risposta

### 4.1 Il messaggio `GAPP`

Il messaggio di M9 ([SPEC-13 §6.5](SPEC-13-action-center-notices.md#65-applications-the-gapp-message)), solo in `WHISPER`, priorità `ALERT`, con **tre campi facoltativi nuovi**:

| `k` | Da → a | Campi |
|---|---|---|
| `apply` | candidato → capo | `r` = ruolo (`t`, `h`, `d`), `c` = messaggio facoltativo (0–60 caratteri), `l` = livello, come M9; nuovo `a = 1`: "questo client legge il messaggio della risposta"; dall'issue #382 `rs` = **tutti i ruoli** della richiesta nel loro ordine ("th"), solo quando sono più di uno: `r` resta il primo |
| `cancel` | candidato → capo | — |
| `accept` | capo → candidato | nuovo `m` = messaggio facoltativo (0–60 caratteri); dall'issue #382 `r` = il ruolo con cui il capo prende una richiesta di più ruoli (solo a chi ha mandato `a = 1` e `rs`) |
| `decline` | capo → candidato | nuovo `m` = messaggio facoltativo (0–60 caratteri); nuovo `w` = perché, quando il rifiuto è del client e non del capo: `level` (fuori dalla fascia), `wait` (rifiutato da meno di 10 minuti), `role` (un ruolo che la classe non fa) |
| `full` | capo → candidato | come M9 (l'annuncio si è riempito o chiuso); nuovo `w = "role"`: il gruppo è aperto ma non ha più posto per quel ruolo |

- **Testi** (`c` e `m`): le regole di M9, la stessa `Groups.CleanText`: niente caratteri di controllo, niente `|` (le sequenze di escape del gioco), uno spazio tra le parole, niente spazi agli estremi, al massimo **60 byte** senza tagliare un carattere. Un `m` che non rispetta le regole si pulisce e, vuoto, si ignora.
- **Un `w` sconosciuto** si legge come un rifiuto senza motivo.
- **Lunghezza**: con un id di 23 caratteri, `apply` e `decline` con un messaggio pieno stanno sotto i 200 B codificati di M9 (SPEC-13 §6.8).

### 4.2 Che cosa fa un client più vecchio

- **Un candidato di M9** riceve `accept` o `decline` con `m`: `Codec` accetta i campi in più, e il client di M9 legge solo `g` e `k`. La risposta arriva, **il messaggio no**. Per questo il candidato di M18 manda `a = 1`: senza `a`, la casella del messaggio del capo resta spenta con il testo *This player's Accord is older: the answer reaches them without a message.*
- **Un capo di M9** riceve una richiesta di M18 con `a`: lo ignora e risponde come in M9, senza messaggio. Il candidato di M18 mostra la risposta senza messaggio.
- **`w`** non arriva mai a un client di M9 come motivo da leggere: per lui è un `decline` o un `full` come gli altri.
- **Più ruoli** (issue #382, [SPEC-10](SPEC-10-risks-open-questions.md) Q251): un capo più vecchio legge solo `r`, il primo ruolo della richiesta, e la tratta come oggi; un candidato più vecchio manda un ruolo solo, che il capo nuovo legge come una richiesta di un ruolo. Il capo nuovo accetta una richiesta di più ruoli se **uno** di loro va (la classe lo fa e ha un posto libero): rifiuta con `w = "role"` solo se la classe non ne fa nessuno, risponde `full` con `w = "role"` solo se nessuno ha posto. Con l'interruttore spento parte solo il primo ruolo.

### 4.3 I controlli del capo (GFD-05)

Il client del capo accetta una richiesta solo se valgono tutte le regole di M9 (GRP-06: mittente nel roster e di un altro account, annuncio proprio e aperto, 10 `GAPP` al minuto per mittente, 40 richieste in attesa per annuncio) **e in più**:

1. **la fascia**: il livello del mittente nel roster del gioco (il dato del gioco vince sul campo `l` del messaggio, che resta di riserva quando il roster non lo ha) è tra `min` e `max`; altrimenti `decline` con `w = "level"`, senza avviso per il capo;
2. **il ruolo**: è uno di quelli che la classe del mittente (dal roster) può fare (`Groups.CLASS_ROLES`); altrimenti `decline` con `w = "role"`, senza avviso;
3. **un posto libero**: per una dimensione fissa `need[r] > 0`; per Flex `have < size`; altrimenti `full` con `w = "role"` (fissa) o `full` (Flex);
4. **l'attesa**: il mittente non è stato rifiutato per questo annuncio negli ultimi 10 minuti (§4.4); altrimenti `decline` con `w = "wait"`, senza avviso.

Le risposte automatiche di 1, 2 e 4 non contano tra le richieste in attesa e non hanno mai un messaggio del capo.

*In M18.2* (`Groups:CheckRequest`): prima di tutto l'annuncio dev'essere aperto (altrimenti `full`, come M9); un livello o una classe che né il roster né il messaggio dicono non bloccano la richiesta; una richiesta già in attesa che cambia a un ruolo che non va più si toglie, con la risposta automatica. Il capo scrive il messaggio solo a chi ha mandato `a = 1` (`Groups:CanMessage`); senza, `m` non parte.

### 4.4 L'attesa dopo un rifiuto

`Groups.DECLINE_WAIT` di M9 (**600 s**) resta: dopo un `decline` il candidato non chiede di nuovo allo **stesso annuncio** per 10 minuti (il pulsante resta spento con il tempo che manca), contati da quando ha ricevuto la risposta. In M18 lo conta **anche il capo** (`char.groups.declined`, §2.3), dal suo clic su *Decline*: una richiesta dentro l'attesa riceve `decline` con `w = "wait"`. Un annuncio nuovo dello stesso capo è un altro annuncio: l'attesa non vale.

### 4.5 Accettare e rifiutare

- ***Accept*** (con il messaggio facoltativo): i controlli e l'invito di GRP-07 nello stesso gestore del clic (`Compat.Group.CanInvite`, posto nel gruppo del gioco, *Convert your party to a raid first.* per un gruppo da 5 con `size` > 5, poi `Compat.Group.Invite`); se il gioco rifiuta l'invito (`ADDON_ACTION_BLOCKED` / `_FORBIDDEN`, `Compat.Protected`, [SPEC-01 §5.1](SPEC-01-platform-architecture.md#51-azioni-protette-e-la-porta-di-whisper-e-invite-review-m-02-m-03-issue-455)) `Groups:Accept` risponde `blocked`: nessun `GAPP accept` parte, la richiesta resta e una riga in chat dice perché e cosa fare (issue #455); altrimenti `GAPP accept` con `m`; il calcolo di §3.3; `char.groups.roles[nome]` = il ruolo accettato.
- ***Decline*** (con il messaggio facoltativo): `GAPP decline` con `m`; `char.groups.declined[id][nome]` = adesso.
- Il messaggio si scrive in una casella sotto la richiesta, che si apre con il pulsante (*Accept…* e *Decline…* aprono la casella, *Send* risponde; un clic diretto con Maiusc risponde senza messaggio). L'invito parte **solo** dal clic su *Send* o dal clic con Maiusc: sempre un clic del capo.

*In M18.4*: nella casella di *Accept* il tasto Invio **non** invita (dice *Click Send to invite.*); in quella di *Decline* Invio manda, come *Send*. Esc chiude le due. La casella è una alla volta, il testo resta mentre arrivano altre richieste.

## 5. Chi crea senza guidare

**Non si può** (proprietario, 2026-11-30): il giocatore che è in un gruppo del gioco e non lo guida vede il modulo con ***Create*** spento e il motivo scritto sopra (*Only the group leader can list it.*). Da solo, il giocatore guida sempre.

Fino alla `v0.18.0` (M18) chi non guidava mandava al capo con Accord una **proposta** (messaggio `GPRO`, avviso `groups.proposal`, fascia *Review* / *Dismiss*, interruttore *I lead* nel modulo; decisione 4.3 e [SPEC-10](SPEC-10-risks-open-questions.md) Q100). Tutto questo è stato tolto: nessuno manda più `GPRO` e il tipo non è registrato, quindi un client nuovo ignora il `GPRO` di un client vecchio, come ogni tipo sconosciuto; chi lo ha mandato dalla `v0.18.0` resta in attesa finché la ritira o scade dopo un'ora. `char.groups.proposal` rimasto nei dati salvati non si legge.

## 6. Le regole di fiducia, in breve

| Che cosa | Chi | Dove si controlla |
|---|---|---|
| scrivere, cambiare, chiudere l'annuncio | solo il capo, di prima mano (GRP-02, GFD-02) | la regola del proprietario e `firstHandOnly` di `Store`, su ogni client |
| rispondere a una richiesta | solo il personaggio `author` (GRP-05) | il client del candidato accetta una risposta solo da lui e solo per una richiesta che ha mandato |
| la fascia e il posto | il candidato prima di mandare, il capo quando riceve (GFD-05) | §4.3 |
| l'invito | il clic del capo (GRP-07, GFD-03) | `Groups:Accept` solo dal gestore del clic |
| i testi di un altro (nota, messaggi) | chiunque | `Groups.CleanText` prima di mostrarli; nessun `|` arriva mai allo schermo |

## 7. La vista

Una scheda sola, *Groups* nella destinazione **Gruppi** ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), riga 4): con l'interruttore acceso le tre pagine di M9 (*Groups*, *Post a group*, *My group*) diventano **una pagina divisa in due**. Lo stile segue le regole di Material 3 di [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027): chip dei filtri, interruttori a icona per i ruoli, un elenco denso con le icone dei ruoli e la metà destra come pannello laterale fisso.

### 7.1 La pagina divisa

- **A sinistra (circa 60%)**: la riga dei ruoli, i filtri e l'elenco dei gruppi attivi (§7.2–§7.4).
- **A destra (circa 40%)**, un pannello laterale fisso con il suo sfondo (`surface-container`):
  - senza un gruppo pubblicato: ***Create group*** (§7.6);
  - con il proprio gruppo pubblicato: il **riepilogo** compatto in alto e le **richieste** sotto (§7.7).
- **Finestra stretta** (sotto la larghezza in cui la metà destra scende sotto i 280 px): la metà destra diventa una seconda scheda della pagina (*Find* / *My group*), con il numero delle richieste in attesa sul nome, come le schede di M9.

*In M18.3*: la metà destra c'è ma è vuota (la riempie M18.4). Ha il 40% della pagina, mai così tanto da lasciare all'elenco meno di 480 punti; quando le resterebbero meno di 280 (pagina sotto i 772 punti) non si disegna e l'elenco prende tutta la larghezza. La seconda scheda *Find* / *My group* arriva con M18.4, quando ha qualcosa da mostrare. `ShowMine`, `Compose` (pagina Missioni) e le pagine `form` e `mine` portano alla pagina unica; l'attività scritta da `Compose` resta in attesa del modulo di M18.4.

*In M18.4*: la metà destra è piena, e in una finestra stretta una riga di due chip, *Find* e *My group* (con il numero delle richieste), sceglie quale metà si vede. La pagina vuota senza gruppi offre *Create group*.

### 7.2 I ruoli in alto

Tre interruttori a icona, **Tank**, **Healer** e **Damage** (`role_tank`, `role_healer`, `role_damage`, pieni da accesi), ognuno con il suo tooltip, come la riga dei ruoli del *Looking For Group* del gioco. Una riga sola fa due cose (decisione 7 del proprietario):

- **filtra** l'elenco: con almeno un ruolo acceso si vedono i gruppi con un posto libero per uno dei ruoli accesi (Flex: ogni ruolo);
- **imposta il ruolo della richiesta** (§7.5).

I tre ci sono per ogni classe (proprietario, 2026-11-29); un ruolo che la classe non fa resta acceso per filtrare ma non si offre nella richiesta ([SPEC-10](SPEC-10-risks-open-questions.md) Q103). Il predefinito, alla prima apertura: i ruoli salvati nel Group Finder del gioco (`C_LFGListRoles.GetSavedRoles`), altrimenti quelli della classe. Si salvano in `account.settings.groupFilter.roles`.

Dall'issue #382 i tre interruttori sono **tondi, nei colori dei ruoli del gioco** (blu tank, verde guaritore, rosso danni, `Assets.ROLE_COLORS`, [SPEC-10](SPEC-10-risks-open-questions.md) Q252): spenti il colore è attenuato, accesi è pieno con l'icona bianca; l'icona del ruolo resta il segno che non dipende dal colore (modalità colore comprese, la modalità Normale non cambia).

### 7.3 I filtri

Come deciso il 2026-11-29: i chip ***All***, ***Dungeon***, ***Raid***, ***Quest*** e ***PvP***; ***Fits my level*** con l'icona `person_check`; la riga dei ruoli di §7.2.

**Dall'issue #382** (proprietario, 2026-12-02): niente più *All* né il menu *All activities*. I tipi sono **filtri a spunta con la loro icona** (*Dungeon* `skull`, *Raid* `dragon`, *Quest* `menu_book`, *PvP* `swords`, come `groupkind` di [ui-icons](ui-icons.md)), se ne spuntano più di uno insieme e **nessuna spunta mostra tutto**; *Fits my level* è un filtro dello stesso tipo. Il controllo è il chip condiviso (`Widgets.Chip`), che l'issue #390 rende una spunta senza fondo né bordo in tutto l'addon. L'attività scelta della sessione resta nel modello (la usa *Show all*), senza un menu che la mostri. I tipi di dettaglio (*Elite*, *Farming*, *Professions*, *Help*, *Other*) si vedono con *All*; nel modulo stanno sotto *Other*. La ricerca nel testo e l'attività scelta valgono per la sessione, come in M9.

### 7.4 L'elenco

Una riga densa per gruppo attivo, il più recente in alto:

- l'**attività** (icona del tipo e nome) e la sua **fascia** (*13–18*);
- il **capo** nel colore della sua classe, con il nome scritto (mai solo il colore);
- la **dimensione** e i **posti per ruolo**: un'icona piena per posto, bianca se libero e nel colore del ruolo se occupato (issue #557), raggruppate per ruolo; per un 20 o un 40 un'icona per ruolo con il numero (*Healer 3/8*); per Flex il conteggio (*4/10*) con *Any role*;
- lo **stile** (*Relaxed*, *Learning*, *Competitive*), se c'è, come un piccolo chip;
- l'**età** (*12 min*);
- ***Request to join***, oppure lo stato della propria richiesta: *Requested as tank, waiting* con *Withdraw*, *Accepted: watch for the invitation*, *Declined* con il tempo dell'attesa.

Il tooltip della riga ha la nota, il punto d'incontro di un annuncio di M9 e i membri già presenti con classe e livello quando il capo li ha nel gruppo. I chiusi restano grigi 10 minuti, come in M9, **tranne quelli tolti dall'elenco** (`closed`/`leader`: *Delist*, o la guida del gruppo passata a un altro): escono subito da ogni elenco, dal capo e dagli altri client appena la chiusura arriva (issue #548, proprietario 2026-12-03). Il record resta 10 minuti, così la chiusura si propaga; chi aveva una richiesta in attesa riceve l'avviso `groups.answer` (§8).

*In M18.3*: la riga è una riga di `Widgets.DataTable` alta 44, su due righe di testo: sopra l'attività con la fascia, sotto il capo, lo stile, l'età e lo stato. Le colonne ordinabili sono l'attività, i posti (per posti liberi) e l'età; l'età ha la sua colonna quando la tabella è larga almeno 580 punti, altrimenti sta sotto, dopo il capo. Con i ruoli accesi restano solo gli annunci aperti con un posto per uno di loro, **più** il proprio e quelli a cui si è chiesto di unirsi (così la risposta resta visibile; *Fits my level* non li toglie). Dall'issue #557 un posto libero è l'icona del ruolo piena e **bianca**, uno occupato è piena nel colore del ruolo, su un fondo scuro; solo nelle modalità di visione dei colori il posto libero è anche vuoto ([ui-style §9.10](ui-style.md#910-icone-material-symbols-proprietario-2026-11-27)). I posti occupati per ruolo sono il modello meno i ruoli cercati, aggiustati perché sommino a `have`. Un annuncio di M9 da 20 o 40, o di una dimensione senza modello, mostra i numeri dei ruoli cercati. L'annuncio non porta l'elenco dei membri: il tooltip li mostra solo quando il proprio client è in quel gruppo del gioco; il capo vi ha classe e livello.

### 7.5 *Request to join*

Il clic apre, sotto la riga, una piccola casella:

- il **ruolo**, già scelto: il primo ruolo acceso in alto che il gruppo ha libero e la classe fa; si cambia tra i ruoli liberi che la classe fa (Flex: tutti quelli della classe);
- il **messaggio** facoltativo (0–60 caratteri, con il contatore);
- ***Send***; Esc chiude.

Il pulsante è **spento**, con il motivo nel tooltip, quando: il livello è fuori dalla fascia (*Your level is outside 13–18.*); non c'è posto per nessun ruolo che la classe fa (*No free slot for your roles.*); è il gruppo del proprio account; il capo è offline; l'attesa dopo un rifiuto non è finita (*You can ask again in 6 min.*); ci sono già 3 richieste in attesa (M9).

*In M18.3*: la casella è una card che galleggia sotto la riga (sopra, vicino al fondo), con anche *Cancel*; il fuoco va sul messaggio, così Invio manda ed Esc chiude. Se la riga esce dallo schermo o non accetta più richieste, la casella si chiude (e dice perché).

**Dall'issue #382**: la richiesta può offrire **più ruoli** (*I can tank or heal*). Nella casella i ruoli offerti sono interruttori nei colori dei ruoli che si accendono e spengono uno per uno (l'ultimo acceso resta); già accesi quelli accesi in alto che il gruppo ha liberi, altrimenti la preferenza di sempre. Il messaggio porta `rs` (§4.1); la riga dice *Requested as Tank / Healer, waiting* e, dopo l'accettazione, *Accepted as Healer*.

### 7.6 *Create group*

Su una schermata sola, dall'alto (com'è dal 2026-11-30, richieste del proprietario):

1. **l'attività**: un **menu con le icone** per la categoria (*Dungeon*, *Raid*, *Quest*, *PvP*, *Other*), poi l'istanza con la sua fascia (le istanze adatte al livello del giocatore in cima, come in M9); per le altre categorie un testo di 1–40 caratteri (per *Other* anche il menu, con le icone, del tipo di dettaglio);
2. **il proprio ruolo**: **tre pulsanti tondi** (*Tank*, *Healer*, *Damage*) nei colori dei ruoli del gioco; dall'issue #382 **se ne accende più di uno** quando la classe li fa (l'ultimo acceso resta; il capo conta nel primo, gli altri vanno in `la`, §3.1); quelli che la classe non fa sono **spenti** e il tooltip lo dice in rosso (*Your class cannot take this role.*); i nomi di quelli scelti sono scritti accanto;
3. **la dimensione**, già scelta (§3.2), in **pulsanti tondi**, con i ruoli che cercherà (*Looking for 1 tank, 3 damage*); si cambia tra quelle permesse;
4. la **fascia**, già quella dell'attività, che si può restringere; per una spedizione il massimo si può alzare fino a 60, con l'avviso «niente esperienza» (§3.5, issue #549);
5. lo **stile**, facoltativo: *Relaxed* (`local_cafe`), *Learning* (`school`), *Competitive* (`emoji_events`), nessuno acceso, un secondo clic lo toglie; dove i tre chip con icona e nome non stanno in una riga diventano pulsanti tondi con il nome di quello scelto accanto;
6. la **nota** facoltativa, con il contatore del posto che resta (§3.6);
7. *Also list privately in the game's Group Finder* (M9.8, con il tooltip di LFG-06), solo per spedizioni e incursioni con un'attività del gioco e solo per chi guida;
8. ***Create*** (§5).

**Il modulo sta sempre sullo schermo**: nessuno scorrimento e nessun pulsante *More below*. Prende la prima forma che entra nella metà destra: con il titolo e i nomi dei blocchi; senza il titolo; **compatta**, anche alla finestra minima (720×460): senza i nomi (restano nei tooltip e nel testo della casella della nota), ruolo e fascia sulla stessa riga, i ruoli cercati accanto alla dimensione (in figure con il numero dove le parole non stanno), stile in pulsanti tondi, il Group Finder del gioco come pulsante tondo (`group_eye`) accanto a *Create*, e in una metà larga almeno 440 punti categoria e attività sulla stessa riga. La risposta di un clic prende il posto della riga sopra il pulsante.

Con *Edit* (§3.8) la stessa schermata torna compilata, con ***Save*** e ***Cancel***, e in più i posti per ruolo: tre contatori in una riga, con la somma uguale ai posti liberi (*1 slot left to place*).

**Dall'issue #382**: la categoria e l'attività stanno **sulla stessa riga** appena la metà è larga almeno 300 punti (la categoria prende circa un terzo, tra 112 e 170 punti, l'attività il resto) e si allargano con il pannello, senza più la larghezza fissa di 256; il menu delle istanze **si filtra scrivendo** (un campo in cima al menu prende la tastiera quando si apre, Invio prende la prima scelta, Esc chiude: `Widgets.Select` con `filter`). Dalla pagina Quest (issue #383) *Find a group for this quest* apre il modulo con il tipo *Quest*, la quest come attività, la fascia ideale della quest (dentro quella dell'attività) e il ruolo del personaggio: resta da premere *Create*.

*In M18.4* (superato il 2026-11-30, sotto): un solo ruolo, tra quelli della classe. *I lead* è un interruttore sempre bloccato, che dice che cosa succede (acceso da soli o da capo, spento altrimenti): non c'è nulla da scegliere. Quando la finestra è bassa il modulo **non** usa una cornice a scorrimento (taglierebbe i menu): la rotella o il pulsante *More below* / *Back to top* lo spostano un blocco alla volta, e il pulsante *Create* resta fermo in basso con il motivo scritto sopra quando è spento. Cambiare l'attività in *Edit* trasforma *Save* in *Replace my group*, con l'avviso e il numero delle richieste che si chiudono. La proposta di §5 è una fascia sopra la metà destra (*Review*, *Dismiss*; per chi l'ha mandata *Withdraw*, poi *OK* dopo il rifiuto). *Compose* della pagina Missioni compila il modulo anche sopra un gruppo pubblicato, con *Cancel* per tornare.

### 7.7 Il proprio gruppo e le richieste

Quando il gruppo del giocatore è pubblicato, la parte di creazione si riduce a **un blocco** in alto:

- l'attività e la fascia, la dimensione;
- i **posti per ruolo**, colorati se occupati e bianchi se liberi, come nell'elenco (§7.4; classe e livello dei membri nel tooltip); per un 20 o un 40 raggruppati per ruolo con i numeri; per Flex il conteggio;
- ***Edit*** e ***Delist***, più il pulsante dell'annuncio privato del gioco (M9.8).

Sotto, lo spazio che resta è delle **richieste**, la più recente in alto. Ognuna mostra il nome nel colore della classe, l'icona e il nome del ruolo, il livello, la classe, il messaggio e l'età, con ***Accept*** e ***Decline*** (§4.5). Dall'issue #382 una richiesta di più ruoli li mostra tutti (*Tank / Healer*) e la casella di *Accept* chiede con quale prenderla, tra quelli che hanno ancora un posto (già scelto il primo della richiesta che ne ha uno); il ruolo scelto va al candidato con `accept` (§4.1). Il numero delle richieste in attesa sta anche sul nome della destinazione, come in M9, e nel Centro azioni (fornitore `groups`, una riga per richiesta).

*In M18.4*: la richiesta è una card con nome, ruolo con icona, livello e classe, il messaggio su al massimo due righe (intero nel tooltip), l'età e i due pulsanti; la rotella scorre l'elenco, e quando non ci stanno tutte un conteggio (*1-2 of 5*) dice dove si è. Sotto i 360 punti di altezza il riepilogo è **compatto** (senza le icone dei posti e senza la nota, che va nel tooltip) e, se la casella di risposta non ci sta, prende il suo posto finché è aperta. Il posto di chi è accettato si vede subito, anche mentre la riscrittura dell'annuncio aspetta i 10 secondi di M9 (`Groups:Pending`). Il tooltip del riepilogo elenca il capo, i membri del gruppo del gioco e chi è invitato e non è ancora entrato, con classe, livello e ruolo. Un gruppo pieno resta in vista (icona `group` piena, *Create another*) finché il capo non ne crea un altro o l'annuncio esce dall'elenco.

### 7.8 Le pagine vuote

Con l'icona, una riga di testo e, dove c'è, l'azione (lo schema delle pagine vuote del giro di usabilità):

| Dove | Testo | Azione |
|---|---|---|
| elenco senza gruppi | *No guild groups right now.* | *Create group* (porta il fuoco a destra) |
| elenco senza gruppi per i filtri | *No groups match your filters.* | *Show all* (spegne i filtri, non *Fits my level*) |
| elenco con *Fits my level* e gruppi solo di altri livelli | *No groups for your level. Switch off Fits my level to see all.* | — |
| richieste del proprio gruppo | *No requests yet. Members who ask to join will appear here.* | — |
| prima della risposta di `GASK` | *Asking the guild for open groups…* (al massimo 5 s) | — |

**Caricamento (#556)**: nei secondi della domanda, e solo se la pagina non ha nessun annuncio, l'elenco mostra la clessidra (`hourglass_top`, che pulsa; ferma con le animazioni spente) e il modulo *Create group* non compare ancora; nella finestra stretta la metà *My group* mostra lo stesso segno. Il proprio gruppo e un modulo chiesto da un'altra pagina non aspettano. Il modulo aspetta solo all'apertura della pagina, mai dopo che è comparso. Nessun ridisegno successivo chiude un menu aperto o cambia ciò che il giocatore sta scegliendo.

*In M18.3*: l'azione *Create group* della pagina vuota arriva con M18.4, che mette il modulo a destra. *Show all* svuota anche l'attività scelta e la ricerca.

### 7.9 Accessibilità (revisione di M18.1)

- **Mai solo il colore**: il capo e i candidati hanno il nome scritto oltre al colore della classe; un posto occupato e uno libero si distinguono per colore (bianco o colore del ruolo) e, nelle modalità di visione dei colori, anche per la **forma** (icona piena o vuota); i numeri sono anche scritti (*2/5*); lo stato della richiesta è una frase.
- **Mai solo l'icona**: ogni icona dei ruoli, del tipo e dello stile ha il tooltip; nelle richieste il ruolo ha icona **e** nome; i pulsanti hanno il testo.
- **Contrasto**: i colori vengono dai token del tema di [ui-style §9.1](ui-style.md#91-ruoli-di-colore), con i controlli di `Tests/test_theme.lua`; il testo grigio dei chiusi resta sopra il contrasto minimo del tema.
- **Bersagli**: gli interruttori dei ruoli e i pulsanti di una riga hanno almeno l'altezza piccola dei pulsanti di Accord (`Widgets.HEIGHT.small`), con lo spazio tra l'uno e l'altro, anche nell'elenco denso.
- **Tastiera**: nelle caselle del messaggio Invio manda, Esc chiude, Tab passa al campo dopo; il fuoco torna alla riga dopo l'invio.
- **Testo**: le righe seguono la dimensione del testo scelta in Settings; i nomi lunghi si tagliano con i puntini e si leggono interi nel tooltip.
- **Avvisi**: un avviso resta nella cronologia dopo il toast, il toast si ferma sotto il mouse ([ui-style §9.12](ui-style.md#912-avvisi-sullo-schermo-proprietario-2026-11-29)), e il messaggio di un avviso si legge intero nella cronologia.
- **Movimento**: nessuna animazione oltre a quelle del tema.

**Revisione di M18.3** (sull'elenco, nei test; non nel gioco):

- **contrasto**: i testi usano `text-1` e `text-2` (grigi `text-3` solo nei chiusi) e `on-secondary-container` sulla riga scelta, dove il pulsante tonale ha un anello per staccarsi dallo sfondo; i token sono quelli che `Tests/test_theme.lua` controlla nei tre temi;
- **bersagli**: chip, pulsanti di riga e della casella alti 32, righe da 44 (12 punti tra due pulsanti);
- **tooltip**: la riga (posti a parole, stile, nota, messaggio del capo), i tre ruoli, *Fits my level*, e il motivo su un *Request to join* spento, che risponde al mouse anche da spento;
- **tastiera**: Invio ed Esc nella casella; chiusa la vista, il fuoco si lascia;
- **pagine vuote**: le quattro di §7.8;
- **finestre piccole**: alla larghezza minima (circa 608 punti di pagina) l'elenco ha tutta la pagina, i filtri vanno a capo e la casella, che galleggia, può coprirli.

**Revisione di M18.4** (sulla metà destra, dal codice e nei test; non nel gioco):

- **contrasto**: testi in `text-1` e `text-2` su `surface-1`, `surface-2` e `surface-3`, avvisi in `warn`: token dei temi controllati da `Tests/test_theme.lua`; `text-3` solo nell'icona della pagina vuota;
- **bersagli**: chip, pulsanti, icone più e meno e interruttori alti almeno 32; un solo pulsante pieno (*Create* o *Save*): il *Send* di *Request to join* è diventato tonale;
- **mai solo il colore o l'icona**: i ruoli hanno icona e nome, i posti i numeri, i pulsanti a sola icona un tooltip;
- **motivi**: un *Create* spento dice sempre perché, in parole, sopra il pulsante;
- **tastiera**: Invio ed Esc nelle caselle (Invio non invita), il fuoco sul messaggio all'apertura. **Non** c'è un ordine di Tab tra i campi del modulo né l'uso senza mouse di chip e pulsanti, come nel resto di Accord;
- **finestre piccole**: alla larghezza minima del pannello (256 punti utili) le righe vanno a capo; sotto la soglia della metà destra le due metà sono le schede *Find* e *My group* con il numero delle richieste. Che i testi italiani più lunghi ci stiano **[verificare]** nel gioco.

### 7.10 Le icone (proprietario, 2026-11-30)

Il proprietario ha scelto queste icone il 2026-11-30, tutte di **Material Symbols Rounded**, come ogni icona di Accord ([ui-style §9.10](ui-style.md#910-icone-material-symbols-proprietario-2026-11-27)). Sono già tutte nell'atlante: `group_eye`, `group_remove` e `person_cancel` sono arrivate con il giro di usabilità, le altre c'erano già (`tools/make_icons.py`, vuote e piene).

| Dove | Icona | Note |
|---|---|---|
| il cercagruppi (*LFG*): i suoi avvisi e i suoi toast | `group_eye` | dal 2026-11-30 la destinazione Gruppi sulla barra laterale ha `group`, per non ripetere l'icona del cercagruppi ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), riga 4) |
| *Create group* (§7.6): il titolo della metà destra e il pulsante *Create* | `group_add` | |
| una riga dell'elenco con un gruppo pubblicato e aperto (§7.4), e il riepilogo del proprio gruppo (§7.7) | `group` **vuota** | |
| un gruppo **pieno** (`full`), nell'elenco e nel riepilogo | `group` **piena** | |
| *Delist* (§3.8), cioè togliere il proprio gruppo dall'elenco | `group_remove` | |
| *Accept*, che **invita** (§4.5) | `person_check` | |
| *Decline* (§4.5) | `person_cancel` | |

- **Mai solo l'icona** (§7.9): ogni pulsante ha il testo accanto all'icona, e una riga piena dice anche *Full* a parole. La differenza tra un gruppo aperto e uno pieno non è affidata solo al riempimento dell'icona.
- **Due punti da confermare** ([SPEC-10](SPEC-10-risks-open-questions.md) Q104):
  - le due voci `group` (un gruppo pubblicato e un gruppo pieno) hanno lo stesso nome nella lista del proprietario: qui si leggono come vuota = pubblicato e piena = pieno;
  - `person_check` è anche l'icona del chip *Fits my level* (§7.3, decisione del 2026-11-29). Proposta: si tengono tutte e due, perché il chip e il pulsante *Accept* stanno in parti diverse della scheda e hanno ognuno il suo testo.
- `person_add` (aggiungere un amico dai contatti Battle.net o Discord) non è del cercagruppi: appartiene ai contatti di [SPEC-05](SPEC-05-roster-alts-contacts.md).

## 8. Gli avvisi

I tipi del modulo `groups` di `Notify` ([SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-modules-kinds-and-switches), §6.10), con i toast di [SPEC-13 §3.7](SPEC-13-action-center-notices.md#37-toasts-turned-on-for-those-who-already-play-schema-5) e di [ui-style §9.12](ui-style.md#912-avvisi-sullo-schermo-proprietario-2026-11-29):

| Tipo | A chi | Quando | Testo (inglese) | Predefinito |
|---|---|---|---|---|
| `groups.applicant` | il capo | una richiesta nuova, o che cambia ruolo | *Bob wants to join as healer: "can stay two hours"* (senza messaggio, senza la seconda parte); il pulsante del toast è *Open*, che apre la metà destra | acceso (`alert`) |
| `groups.answer` | il candidato | la risposta del capo | *Ann accepted you: "meet at the gate"*, con *Watch for the invitation.*; *Ann declined: "we need more damage"*; con `w`, il motivo (*Your level is outside the group's range.*); se l'annuncio viene tolto dall'elenco con la richiesta in attesa, *Ann's group was taken off the list.* (anche con `groupfinder` spento) | acceso (`alert`) |
| `groups.match` (*New group for you*) | chiunque | un gruppo **nuovo** che va bene per il livello e ha un posto per uno dei ruoli accesi in alto (tra quelli della classe); **mai** per un cambio | *New group for you: The Deadmines (Ann)* | acceso (dalla migrazione 5) |
| `groups.leader` | il vecchio capo | il gioco ha passato la guida a un altro (§3.8) | *You no longer lead the group: your listing is closed.* | acceso (`normal`) |
| `groups.game` | il capo | come M9.8 | come M9.8 | acceso |

- **Il messaggio** di un altro giocatore si mostra tra virgolette, pulito con `Groups.CleanText`, intero nella cronologia e, se serve, tagliato con i puntini nel toast.
- ***New group for you*** guarda un annuncio una volta sola, quando lo vede aperto (come M9: la prima volta solo la fotografia, al massimo uno ogni 5 minuti, trattenuto nelle ore di quiete e in combattimento). Se i ruoli in alto sono tutti spenti, valgono i ruoli della classe.
- **Zittire**: ogni avviso si zittisce **dall'avviso stesso** e da **Settings**:
  - il toast e la riga della cronologia hanno un pulsante a icona (campanello barrato, con il tooltip *Stop these notices*) che spegne quel tipo (`settings.notify.groups.off.<tipo> = true`) e lo dice con un toast breve: *Group notices of this kind are off. Settings can turn them on again.*;
  - in Settings, la sezione degli avvisi ha un interruttore per ogni tipo della tabella, come oggi.
  Un tipo spento resta nella cronologia come *muted* (NTF-01); `groups.match` spento non conta nel riepilogo all'accesso (`optIn`, come oggi).

*In M18.5* (tutto dietro `groupfinder`; da spento gli avvisi sono quelli di M9):

- **Testi**: `applicant` senza messaggio resta la frase di M9. `answer` senza messaggio e senza `w` pure; il motivo è *Ann's group: your level is outside the group's range.* (e simili per `role` e `wait`). Anche un `full` con `w = "role"` avvisa il candidato (*Ann's group: no free slot for your role any more.*); un `full` senza `w` (annuncio pieno o chiuso) no, salvo l'annuncio tolto dall'elenco (§8, sopra). Ogni risposta è un avviso suo (la chiave ha l'ora).
- ***New group for you*** legge i posti come l'elenco (Flex: ogni ruolo). I chip dei tipi salvati e il limite di uno ogni 5 minuti valgono come in M9. Se i ruoli accesi sono solo ruoli che la classe non fa (scelti dal giocatore), non avvisa. Un *Edit* che cambia l'attività pubblica un annuncio nuovo (§3.8), che quindi può avvisare.
- **Zittire**: il pulsante c'è per ogni tipo del modulo `groups`, sul toast e nella colonna *muted* della riga di *Notices* (icona `notifications_off`, nuova nell'atlante: serve riavviare il gioco). Gli avvisi dello stesso tipo ancora in attesa, anche trattenuti o raggruppati dopo l'accesso, diventano *muted* e i loro riquadri spariscono. In Settings l'interruttore di `leader` si vede solo con `groupfinder` acceso.
- **Finestra chiusa**: gli avvisi nascono in `Data/Groups.lua` e non dipendono dalla vista; *Open* e il clic aprono la finestra sulla metà destra.
- Dopo l'accesso vale la finestra di NTF-05 ([SPEC-13 §3.5](SPEC-13-action-center-notices.md#35-flood-protection)): nei primi minuti anche una richiesta esce raggruppata alla fine della finestra.

## 9. Che cosa permette il gioco su Forever

| Che cosa | Dump di Forever 1.60.1 | Uso in M18 |
|---|---|---|
| invitare | `C_PartyInfo.InviteUnit`, `C_PartyInfo.CanInvite`, `UnitIsGroupLeader` (nel dump; il vecchio `InviteUnit` globale no) | solo dal clic del capo (GRP-07); se funziona da un addon e dentro un'istanza durante il lockdown della chat **[verificare]** (checklist di M9.10, di nuovo in M18.6) |
| convertire in incursione | `ConvertToRaid` | **mai** chiamato: il testo *Convert your party to a raid first.* |
| i ruoli del gruppo | `UnitGroupRolesAssigned` (nel dump) | i presenti di §3.3; se nel gioco di Forever un gruppo fatto a mano ha ruoli assegnati, o solo `NONE` **[verificare]** (R42) |
| il cambio di capo | `PARTY_LEADER_CHANGED`, `GROUP_ROSTER_UPDATE` (nel dump) | §3.8 e il calcolo di §3.3 |
| il livello e la classe del candidato | `GetGuildRosterInfo` (nel dump), il roster di Accord | §4.3 |
| da dove non si prende esperienza (issue #549) | `UnitQuestTrivialLevelRange` (nel dump), solo per un'unità presente: per il proprio livello | §3.5; per gli altri livelli la regola del gioco 1–60, **[verificare]** (Q266) |
| l'annuncio privato del gioco | `C_LFGList.CreateListing` con `isPrivateGroup` (M9.8) | come M9.8, LFG-01…LFG-07 invariate: dal clic su *Create* o sul pulsante del riepilogo; per incursioni da 10, 20 e 40 l'attività del gioco con lo stesso `mapID` |
| lo stile di gioco | `LfgListingCreateData.playstyle` e `generalPlaystyle` (tipi `LFGEntryPlaystyle`, `LFGEntryGeneralPlaystyle`, i valori non sono nel dump) | **non** si manda al gioco: LFG-01 vuole un annuncio del gioco senza nient'altro che `isPrivateGroup`. Lo stile è solo un campo di Accord (`ps`) |

Le richieste che arrivano dal Group Finder del gioco si gestiscono nella finestra del gioco, come in M9.8: Accord vede solo `have`.

## 10. Traffico

Nel budget di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10): **il limite della media non sale per M18.**

- **Annunci**: ogni scrittura costa al più ~35 B in più (`lr`, `fx`, `ps`) e qualche byte in meno (le chiavi a zero di `need`, nessun `meet`). Il ritmo resta quello di M9 (una riscrittura ogni 10 s al massimo, unite); il calcolo di §3.3 dopo un cambio del gruppo del gioco passa per la stessa attesa.
- **`GAPP`**: le risposte con un messaggio pieno costano ~62 B in più; le risposte automatiche di §4.3 sono una per richiesta sbagliata, con i limiti di M9 (10 al minuto per mittente).
- **`GASK`**: invariato; con i record più grandi di ~10% la risposta con 49 annunci aperti passa da 12,6 KB a circa 14 KB per tutta la gilda, sotto il limite di 16 KB di SPEC-13 §6.8.
- **Stima**: nel simulatore di M9.6 (`Tests/test_groups.lua`, 50 client) gli annunci costano 62 B/min di media durante accessi e uscite e 4 B/min a regime; M18 aggiunge meno del 10%, cioè meno di 7 B/min. **M18.2 lo misura** con lo stesso simulatore e scrive qui il numero; se non sta nel limite, prima si riduce (meno riscritture), poi si chiede al proprietario.
- **Misura di M18.2** (lo stesso simulatore, 50 client, 50 annunci aperti, la stessa sequenza casuale; tutto il traffico del cercagruppi, richieste e `GASK` compresi): nei 45 minuti di accessi, uscite, riscritture e richieste la media passa da **134 a 146 B/min** per client (+12 B/min, +9%), il client più carico da 206 a 286 B/min; a regime resta **35 B/min** di media e 62 per il più carico; una risposta a `GASK` con 49 annunci passa da 12,6 a **13,3 KB** per tutta la gilda. Tutto sotto i limiti del test (400 e 2048 B/min nel movimento, 100 e 200 a regime, 16 KB per `GASK`): **il limite non sale**. I +12 B/min superano la stima di 7 perché gli annunci della misura hanno note più lunghe (il posto che resta) e più risposte automatiche; restano sotto il 10%.

## 11. Test per passo

| Passo | Test |
|---|---|
| M18.2 | `Tests/test_groups.lua`: dimensione da istanza e da scelta; i modelli e il calcolo di §3.3 (capo solo, gruppo con un ruolo in più, membri senza ruolo); Flex e la sua divisione per M9; `ValidRecord` con `lr`, `fx`, `ps` (e valori sbagliati); il limite di §3.6 e `NoteRoom`; `GAPP` con `m`, `w`, `a` e un client di M9 simulato che li ignora; i controlli di §4.3 e l'attesa del capo; chi non guida non pubblica; l'interruttore spento scrive record di M9; il simulatore del traffico |
| M18.3 | `Tests/test_groups_view.lua`: la pagina divisa, la riga dei ruoli che filtra e imposta il ruolo, i chip, *Fits my level*, la riga di un gruppo fisso, di un 40 e di un Flex, *Request to join* spento con il motivo |
| M18.4 | *Create group* per una spedizione, un'incursione da 40 e un Flex; *Create* spento in un gruppo non guidato; il modulo intero alle misure minime; il riepilogo e le richieste; *Accept* che invita solo nel clic (mock dell'hardware); *Decline* con il messaggio; un candidato senza `a` |
| M18.5 | `Tests/test_groups_view.lua`: nessun avviso per un cambio; zittire dal toast e da *Notices*; il messaggio nel testo dell'avviso; `groups.leader`; la finestra chiusa; l'interruttore spento |

## 12. Che cosa resta da verificare nel client

- L'invito da un addon e dentro un'istanza (GRP-07), come in M9.10.
- `UnitGroupRolesAssigned` in un gruppo fatto a mano su Forever (R42).
- `PARTY_LEADER_CHANGED` quando il capo passa la guida o esce.
- Il limite di §3.6 con un GUID vero di Forever (la sua lunghezza cambia il posto della nota).
- L'annuncio privato del gioco per incursioni da 10, 20 e 40.
- Un membro con `v0.17.0` vede un annuncio fisso e un Flex di M18 e chiede di unirsi (criterio di uscita).

## 13. Domande aperte

In [SPEC-10](SPEC-10-risks-open-questions.md), con la risposta proposta, applicata così finché il proprietario non risponde:

- **Q99** lo stile di gioco: un chip facoltativo dell'annuncio;
- **Q100** chi crea senza guidare (chiusa dal proprietario il 2026-11-30: non si può, §5) e il capo che cambia;
- **Q101** i modelli dei ruoli esatti;
- **Q102** il limite della dimensione e il posto della nota;
- **Q103** i dettagli della vista (ruoli che la classe non fa, durata, *Edit* che cambia l'attività);
- **Q104** le icone: `group` vuota e piena, `person_check` in due posti.

Rischi nuovi: **R41** (il limite di 384 B taglia già la nota di M9) e **R42** (i ruoli del gruppo del gioco su Forever).
