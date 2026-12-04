# SPEC-14: Calendario, raid e roster della season

Specifica della milestone M10 ([roadmap](../roadmap/M10-calendar-raids.md)): il **roster della season** (ogni raider dichiara una volta per season che cosa gioca), gli **eventi e le iscrizioni sul calendario del gioco**, l'**importazione degli eventi di Raid-Helper** da Discord, la **panchina e la composizione**, la **mappa della disponibilità** e i **raduni PvP e nel mondo**. Tutto funziona **insieme** agli addon di raid e di loot che la gilda usa già, mai contro di loro ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)). Ogni sezione dice il passo che la realizza. Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q20–Q25): il proprietario le ha accettate come proposte (2026-11-25).

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`); le date degli eventi sono quelle del calendario del gioco (ora del reame).

## 1. Principi

Le regole di integrazione del proprietario (2026-11-24, [M10](../roadmap/M10-calendar-raids.md#integration-rules-owner-2026-11-24)) valgono per ogni passo:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| RAID-01 | **Una sola fonte per dato** | il roster della season, la formazione e la panchina (`raid`) appartengono ad Accord **oppure** a FDCP, secondo il record `sources` di `guildcfg` scelto dagli ufficiali (§3); mai un'ipotesi di ogni client |
| RAID-02 | **Il calendario del gioco è il terreno comune** | eventi e risposte si leggono e si scrivono nel calendario del gioco (§5); un evento solo dell'addon esiste solo senza calendario e lo dice |
| RAID-03 | **Integrazioni in sola lettura** | Accord legge un altro addon solo dalla sua API pubblica con versione (livello 1); non scrive mai i suoi dati né legge le sue SavedVariables; livello 2 mai |
| RAID-04 | **Nessun motore del loot** | nessun punteggio, priorità o assegnazione degli oggetti (SPEC-10 Q6) |
| RAID-05 | **Nessuna presenza** | Accord non registra né manda chi era a un raid; la mappa della disponibilità (§8) conta solo la presenza online |
| RAID-06 | **Solo addon di loot e di roster del raid** | nessun altro gestore di gilda è riconosciuto o letto |
| RAID-07 | **Discord solo incollando** | nessuna connessione a Discord o a un bot: l'evento di Raid-Helper entra come testo incollato da un ufficiale e torna come testo da incollare (§6) |
| RAID-08 | **Traffico condiviso** | Accord e gli altri addon mandano sugli stessi canali con gli stessi limiti del server ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)); silenzio durante i boss (§10) |

## 2. Moduli, interruttore, dati locali

### 2.1 Interruttore

Da M10.3 M10 ha un interruttore suo, `season`, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), separato da `raid` perché M10 si possa rilasciare come `v0.10.0` prima che M11 sia completa. `season` copre M10.2 (riconoscimento degli addon, scelta della fonte del roster della season, insieme `guildcfg`), M10.3 (insieme `season`, vista *Season*, `/accord season`) e i passi successivi; è **acceso** dal passo M10.10 (2026-11-26), che ha completato M10 nel codice. `raid` resta per le funzioni di M11 lette da FDCP (vista *Raid*, `/accord raid`, la fonte `loot`, *Loot (FDCP)* nella scheda del membro) ed è spento finché M11 non è completa; `raid` acceso accende anche `season` (`Features.IMPLIES`), perché M11 si appoggia a M10. Con `season` acceso e `raid` spento la vista *Season* mostra anche la scelta della fonte `raid`, il pool di FDCP (le righe di M11.7) e la sezione *Raid and loot addons in the guild*; `SetSource("loot", …)` risponde `false, "off"`; FDCP registra le sue callback solo se la fonte `raid` è FDCP. Spento `season` vuol dire, oltre a quanto già scritto in ADR 0022 punto 10: nessuna vista *Season*, *Events* o *Availability*, nessun comando nuovo, gli insiemi `guildcfg`, `season`, `raidev`, `avail` e `rally` non si accettano né si mandano (`feature = "season"` nella definizione di `Net/Store.lua`), nessuna chiamata a `C_Calendar`, nessun raduno: come in `v0.9.0`. Come per gli altri interruttori, i moduli chiedono `Features.On("season")` quando agiscono, i test lo accendono o lo spengono, e `Tests/test_features.lua` e `Tests/test_season.lua` controllano che spento non si veda e non si mandi nulla.

### 2.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/Specs.lua` | la tabella delle classi e delle specializzazioni del gioco base, con il ruolo predefinito (§4.3) | M10.3 |
| `Data/Season.lua` | season e dichiarazioni, il fornitore `OWN` di `Integrations` (§4) | M10.3 |
| `UI/Season.lua` | la vista *Season*: la propria dichiarazione, l'elenco, i conteggi per gli ufficiali, l'esportazione (§4.6) | M10.3, M10.4 |
| `Data/Calendar.lua` | lettura degli eventi di gilda e delle risposte, la propria risposta, gli eventi solo dell'addon (§5) | M10.5 |
| `Data/RaidHelperText.lua` | il lettore del testo incollato, JSON e CSV (§6.1) | M10.6 |
| `Data/RaidHelper.lua` | abbinamento, record `H:`, confronto, copia nel calendario, riga nel Centro azioni (§6) | M10.6 |
| `UI/RaidHelperBox.lua` | la casella in cui l'ufficiale incolla, controlla e importa (§6) | M10.6 |
| `Data/Composition.lua` | composizione obiettivo, conteggi del roster della season (§4.5, §7.1); formazione e panchina (§7.2) | M10.4, M10.7 |
| `UI/Events.lua` | la vista *Events*: elenco, dettaglio, iscrizione, importazione, composizione | M10.5–M10.7 |
| `Data/Availability.lua`, `UI/Availability.lua` | la mappa della disponibilità (§8) | M10.8 |
| `Data/Rallies.lua`, `UI/Rallies.lua` | i raduni (§9): una pagina della vista *Events*, un avviso e il Centro azioni | M10.9 |

La vista **Raid** di M11.7 (`UI/Raid.lua`) resta il posto della scelta delle fonti e della lettura di FDCP; *Season* ed *Events* la affiancano. `Config.VIEWS` aggiunge `season`, `events`, `availability`. Comandi: `/accord season`, `/accord events`, `/accord availability` (con l'interruttore spento rispondono come un comando sconosciuto).

### 2.3 Eventi del Bus

`SEASON_CHANGED()` (season aperta o chiusa, dichiarazione arrivata o scritta, fonte cambiata), `CALENDAR_CHANGED()` (eventi o risposte del calendario riletti), `EVENT_CHANGED(key)` (un evento: risposte, ruoli, importazione, composizione), `AVAILABILITY_CHANGED()`, `RALLY_CHANGED(id)`. Si aggiungono all'intestazione di `Core/Bus.lua`.

### 2.4 Impostazioni

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, con il loro predefinito, al primo uso.

| Chiave | Tipo e predefinito | Sezione |
|---|---|---|
| `GuildKey:Data().raidHelper` | `{ manual = { [nome normalizzato] = GUID }, imports = { [id] = { unmatched = { nomi }, at } } }`, solo sul computer dell'ufficiale (SPEC-10 Q22) | §6.4 |
| `AzerothAccordDB.avail` | `{ weeks = { [settimana] = { [ora della settimana] = minuti } } }` per account, 8 settimane | §8.1 |

## 3. La fonte e i fornitori (M10.2, M10.3)

### 3.1 La fonte

La fonte è il record `sources` di `guildcfg` ([SPEC-03 §8](SPEC-03-data-model.md#8-impostazioni-della-gilda-guildcfg)), già fatto in M10.2: `raid` = `accord` | `fdcp`, `loot` = `none` | `fdcp`, scritto solo dagli ufficiali, uguale per tutti. M10 non cambia i suoi valori. Che cosa dipende dalla fonte `raid`:

| Dato | Con `accord` | Con `fdcp` |
|---|---|---|
| Season e dichiarazioni (MS1, MS2, OS, nota) | insieme `season` di Accord (§4) | `GetSeason()` e `GetPool()` di FDCP (livello 1) o il pulsante *Open FDCP* (livello 0); Accord non chiede e non accetta dichiarazioni proprie |
| Formazione e panchina di una serata | record `C:` di `raidev` (§7) | `GetNight()` di FDCP, in sola lettura; sul client di un membro FDCP non dà la serata (§3.3) |
| Composizione obiettivo | record `target` di `guildcfg` (§7.1) | idem: è un'impostazione di Accord, serve solo a confrontare |

Non dipendono dalla fonte: **eventi e risposte** (sempre il calendario del gioco, §5), l'**importazione di Raid-Helper** (§6, che scrive nel calendario), la **mappa della disponibilità** (§8) e i **raduni** (§9). FDCP non ha nessuno di questi dati in proprio: legge le risposte dal calendario come Accord.

**Cambio di fonte.** Passare da `accord` a `fdcp` nasconde le dichiarazioni e le composizioni di Accord ma non le cancella: tornando ad `accord` ricompaiono, con la season che era aperta. Durante una season il cambio è possibile (decide l'ufficiale), e la vista *Raid* lo dice con un avviso: "Season declarations kept in Accord stay hidden while FDCP is the source".

### 3.2 L'interfaccia dei fornitori

`Integrations:Provider("raid")` dà `Integrations.OWN` (riempito da `Data/Season.lua` in M10.3) o `ns.FDCP`. I due **non** hanno la stessa interfaccia: in comune hanno solo `Season()` ed `Entry(name)` (RAID-03); `nil` vuol dire "non su questo client", mai "vuoto":

| Funzione | `OWN` | `ns.FDCP` |
|---|---|---|
| `Season()` | `{ id, name, state = "OPEN" \| "CLOSED", start }` | `{ id, name, state, updated, asOf }` |
| `Entry(name)` | `{ name, guid?, class, role, ms1, ms2?, os?, note?, unsure? }` per quel nome, nella season aperta | la voce del pool convertita con `Composition.FromPool` (un alt dà quella del suo main, anche inattivo) |
| `id`, `Level()` | `"accord"`; `1`, o `nil` con le season spente | non ci sono (il livello lo dà `Integrations:Detect("fdcp")`) |
| `Entries()`, `Lineup(eventKey)`, `CanDeclare()`, `Gaps()` | le voci della season corrente, la composizione, se si può dichiarare, `{}` | non ci sono: `Pool()` e `Night()` fanno la parte di `Entries` e `Lineup` |

Con FDCP come fonte `UI/Season.lua`, `UI/Events.lua` e gli altri lettori chiamano direttamente le funzioni di `ns.FDCP`. Le lacune dei dati di FDCP si dicono in una riga ("FDCP shows MS2 and OS to officers only"), mai come una colonna vuota.

### 3.3 FDCP come fonte

Con `raid = fdcp` e FDCP al livello 1 (`API_VERSION == 1`): la season è quella di `GetSeason()`, il roster è `GetPool()` (mains con `ms1`, `ms2`, `os`, `role`, `status`, `alts`, `avail`; sul client di un membro solo mains attivi, senza `ms2`, `os`, `avail`), la serata è `GetNight()` (solo sul client di un ufficiale). Al livello 0 Accord mostra solo il pulsante *Open FDCP* e il nome della season se c'è. Accord non apre, chiude né cambia una season di FDCP. Ogni campo delle tabelle di FDCP si legge in modo protetto (assente, di tipo sbagliato o illeggibile vale come mancante) e ogni testo perde il carattere `|` (#476). Che cosa servirebbe di più a FDCP è nella [richiesta all'API di FDCP](../integrations/FDCP-API-requests.md) (SPEC-10 Q10).

### 3.4 Chi ha gli addon in gilda (M10.2)

La vista *Raid* ha in fondo la sezione **Raid and loot addons in the guild**: per ogni addon di `Integrations.KNOWN` (solo loot e roster del raid, regola 6) il riconoscimento su questo client (stato, versione, livello, nome della cartella confermato o no) e, dal censimento degli addon di M9.9 attraverso `Integrations:Holders(id)`, quanti membri che condividono l'elenco lo hanno caricato, su quanti, con le versioni. **Chi** lo ha, per nome, segue le regole di `Census:Who` ([SPEC-13 §8.4](SPEC-13-action-center-notices.md), SPEC-10 Q11 e Q17): gli ufficiali e il Guild Master vedono tutti, gli altri solo la propria voce. Con il censimento spento, nessuno che condivide ancora, o il giocatore che non condivide, una riga lo dice invece di una tabella vuota. La sezione non scrive niente e non manda niente; è dietro l'interruttore `raid` come il resto della vista.

## 4. Il roster della season (M10.3, M10.4)

Il modello del proprietario (2026-11-19): il roster della season **non è un'iscrizione e non è un registro delle presenze**. Dice che cosa gioca ogni raider per tutta la season: **MS1** obbligatoria (specializzazione principale con il suo ruolo), **MS2** facoltativa (una seconda accettata per tutta la season, se il raid ne ha bisogno), **OS** facoltativa (una che il giocatore vorrebbe giocare, che il raid non chiederà), **una nota libera** (per esempio la disponibilità); "not sure yet" è una risposta valida. La dichiarazione vale per la season, perché il loot segue la specializzazione dichiarata. Dichiarare è facoltativo.

### 4.1 L'insieme `season`

Un insieme sincronizzato su `GUILD` come gli altri, con due tipi di record:

| Record | Id | Campi | Chi scrive |
|---|---|---|---|
| Season | `S:<n>` (`n` intero da 1, crescente) | `kind = "season"`, `n`, `name` (1–32 caratteri), `start` (giorno, `AAAAMMGG`), `opened` (ora dell'apertura), `closed` (ora, facoltativo; una season chiusa non si riapre) | solo ufficiali e Guild Master (NET-12, `authorAny`: resta valida se l'ufficiale perde il grado) |
| Dichiarazione | `E:<n>:<GUID>` (`GUID` = il personaggio dichiarato) | `kind = "entry"`, `n`, `class` (`classFile`), `ms1 = { spec, role }`, `ms2 = { spec, role }` (facoltativa), `os = { spec, role }` (facoltativa), `note` (0–80 caratteri), `unsure` (booleano), `first` (ora della prima scrittura), `conv` (`true` dopo il passaggio da `unsure`) | solo l'account del personaggio (§4.2) |

Dimensione massima di un record 512 byte. Nessun altro tipo di record si accetta (`owner`).

**La season corrente** è il record `S:<n>` con `n` più alto e senza `closed`. **Aprire una season** (un ufficiale, M10.3) scrive `S:<n+1>` e chiude la precedente (`closed` = adesso) nella stessa operazione; due ufficiali che aprono insieme scrivono lo stesso id e vince la versione più recente (§3 di SPEC-02). Una season appena aperta è **vuota**: nessuna dichiarazione si copia dalla precedente. Le season chiuse restano **leggibili** (si scelgono in un menu della vista) con le loro dichiarazioni.

**Conservazione**: si tengono la season corrente e le 3 precedenti (con le loro dichiarazioni); una season più vecchia si cancella 30 giorni dopo l'apertura (`opened`) della season 4 posti dopo. È la risposta di SPEC-10 Q20, decisa dal proprietario come proposto (2026-11-25).

### 4.2 Regole di fiducia (SEA-01…SEA-06)

- **SEA-01 Solo la propria voce.** Una dichiarazione `E:<n>:<GUID>` si accetta solo se il suo autore è `GUID` o un personaggio dello **stesso account** con l'elenco reciproco (NET-10, [SPEC-02 §6](SPEC-02-network-protocol.md#6-fiducia-e-integrità)); con la ritrasmissione di un ufficiale (NET-11) se l'autore non è online, ma il contenuto deve comunque essere dell'autore (la `rev` e il `time` non cambiano). Una voce falsa, cioè scritta da chi non è dell'account del personaggio, si rifiuta con il motivo `owner`, e una voce di un ufficiale per un altro membro pure: **nessuno scrive la voce di un altro**, ufficiali compresi (roadmap M10.3).
- **SEA-02 Bloccata per la season.** Dopo la prima scrittura, `ms1`, `ms2`, `os`, `class` non cambiano più finché la season `n` resta la corrente: una versione con `rev` più alta che li cambia si rifiuta (`locked`), come il contenuto delle richieste in banca ([SPEC-03 §7](SPEC-03-data-model.md#7-richieste-in-banca-bankreq)). Eccezioni, decise dal proprietario come proposte in SPEC-10 Q20 (2026-11-25): la voce si può correggere liberamente per **30 minuti** dopo `first` (errori di battitura; il controllo usa il `time` della versione nuova meno `first`, entrambi dell'autore, quindi è solo una regola dell'interfaccia contro gli errori, non contro un client malevolo che mente sull'ora, che resta nel limite di un'ora nel futuro di SPEC-02 §6); una voce `unsure = true` può diventare **una volta** una dichiarazione vera (allora `first` riparte); la **nota** si può cambiare sempre. `first` non cambia mai dopo, salvo il passaggio da `unsure`.
- **SEA-03 Season esistente e aperta.** Una dichiarazione per una season che non esiste ancora su questo client si tiene in attesa (motivo `wait`, al massimo 200 voci, fino a 10 minuti, poi si scarta; arriverà di nuovo con la sincronizzazione); per una season chiusa si accetta solo se il suo `first` è precedente a `closed` e il suo `time` non supera `closed` di più dell'ora di tolleranza di SPEC-02 §6 (una voce scritta prima della chiusura che arriva tardi); altrimenti `closed`. Una season chiusa non si riapre (`locked`). La classe deve essere quella del roster, quando il roster la conosce (`class`).
- **SEA-04 Contenuto valido.** `class` del personaggio come la dà il roster; `spec` dalla tabella di `Data/Specs.lua` per quella classe; `role` uno di `tank`, `healer`, `melee`, `ranged`, ammesso per quella specializzazione (§4.3); `ms2` e `os` diverse da `ms1`; `note` senza caratteri di controllo né `|`; `unsure = true` vuol dire nessuna specializzazione obbligatoria. Altrimenti `owner`.
- **SEA-05 Una voce per account.** Un account può dichiarare un solo personaggio per season: `Season:Declare` rifiuta (`account`) la voce di un secondo personaggio dell'account; se arrivano voci di due personaggi dello stesso account, la vista mostra quella con il `first` più vecchio (a parità, il GUID minore) e dice quante ne nasconde, senza rifiutarle (così tutti i client mostrano la stessa, qualunque sia l'ordine di arrivo).
- **SEA-06 Con FDCP come fonte** nessuna voce si scrive (`Season:Declare` e `Season:SetNote` rispondono `nil, "source"`); le voci ricevute si accettano e si tengono (servono se si torna ad `accord`) ma non si mostrano.

Ogni regola viene da una costante di `Data/Season.lua` (`Season.LOCK`, `Season.KEEP`, `Season.DROP_AFTER`, `Season.WAIT`, `Season.NOTE_MAX`, `Season.NAME_MAX`) e chi apre e chiude una season da `Raid.WRITERS = "officers"` (SPEC-10 Q21). Il motivo di rifiuto (`owner`, `class`, `wait`, `closed`, `locked`) arriva al contatore di `/accord debug` attraverso `Net/Store.lua`, che da M10.3 passa il motivo della regola `owner` e della transizione di un insieme invece di uno generico.

### 4.3 Specializzazioni e ruoli

`Data/Specs.lua` elenca per ogni classe del gioco base i tre rami di talento con il nome in inglese (`Arms`, `Fury`, `Protection`…) e i ruoli ammessi, il primo predefinito: per esempio `Druid` `Feral` = `tank` o `melee`, `Shaman` `Enhancement` = `melee` (o `tank`, se la gilda lo vuole), `Priest` `Shadow` = `ranged`. Il ruolo si sceglie sempre nella dichiarazione, perché nel gioco base un ramo non decide il ruolo. La classe viene dal roster, non si sceglie. Le classi assenti su Forever (per esempio quelle di espansioni successive) non compaiono; una classe nuova del client che la tabella non conosce si può dichiarare solo con `unsure`. I nomi dei rami si confermano nel client in M10.10.

### 4.4 La propria dichiarazione

Nella vista *Season*, con una season aperta e `raid = accord`: classe (dal roster), MS1 con il ruolo, MS2, OS, nota, oppure *Not sure yet*. Sotto, il testo: "Your declaration holds for the whole season: loot follows the declared spec." Prima del salvataggio un secondo clic sul pulsante (*Confirm*) conferma e una riga ripete il blocco. Dopo i 30 minuti di correzione la voce si mostra bloccata, con la data; la nota si salva con *Save note*. Senza una season aperta la vista dice che gli ufficiali non ne hanno aperta una; un ufficiale vede in alto il nome della nuova season, *Open season* (comincia oggi) e *Close season*. La propria dichiarazione compare anche in *What I share* ([SPEC-11 §5](SPEC-11-data-trust.md)). (M10.3)

### 4.5 Conteggi per gli ufficiali (M10.4)

Dalla fonte scelta, per la season corrente:

- per ruolo (tank, healer, melee, ranged) i raider con quel ruolo in **MS1**; accanto, quanti ne **aggiungerebbe MS2** (raider con MS2 in quel ruolo e MS1 in un altro);
- le **mancanze** rispetto alla composizione obiettivo (§7.1): per ogni ruolo `obiettivo − MS1`, e quante ne coprirebbe MS2;
- i membri **senza dichiarazione** (con l'addon o no) in un elenco a parte, mai contati come mancanza; i *Not sure yet* a parte anche loro.

Tutti i membri vedono l'elenco delle dichiarazioni (nome, classe, MS1, MS2, OS, nota). I conteggi e le mancanze li vedono tutti: sono numeri del roster, non dati riservati.

**Realizzazione (M10.4,** `Data/Composition.lua`, `UI/Season.lua`**).** I conteggi ci sono solo per la season corrente (una vecchia mostra le dichiarazioni). Le due fonti si riducono alle stesse righe (`FromAccord`, `FromPool`). Con FDCP: il ruolo di MS1 è quello di FDCP (`TANK`, `HEALER`; un `DAMAGER` è mischia o distanza secondo la specializzazione, `Specs.GAME`, con gli id del client **[verificare]**), MS2 e OS hanno il ruolo della loro specializzazione; i main `INACTIVE` non si contano né si esportano (la vista dice quanti sono), così il client di un ufficiale e quello di un membro (che non li riceve) contano gli stessi; chi non ha un ruolo riconoscibile è elencato a parte; sul client di un membro (`SNAPSHOT`) la copertura di MS2 non si mostra. **Senza dichiarazione** è un account della gilda (gruppo di [SPEC-05](SPEC-05-roster-alts-contacts.md)) di cui nessun personaggio ha una voce, o con FDCP nessuno è un main o un alt di un main contato: si elenca una volta, con il nome del main, senza filtri di livello.

### 4.6 Esportazione

Un testo pronto per Discord (con le parti di [SPEC-12 §6](SPEC-12-officer-tools.md#6-esportazioni-m86): blocchi sotto il limite di un messaggio), e un CSV con colonne `name`, `realm`, `class`, `role`, `ms1`, `ms2`, `os`, `unsure`, `note`, `declared_date`, nella casella di copia (`UI/ExportBox.lua`). Come le esportazioni di M8, sopra la casella c'è l'avviso che il testo esce dal gioco.

**Realizzazione (M10.4,** `Data/Export.lua`, tipo `season`**).** Esportano ufficiali e Guild Master, come le altre esportazioni (EXP-01 vale anche qui): le righe della season mostrata, senza chi non ha dichiarato. Nel CSV `role` è il ruolo di MS1, `ms1` il nome inglese del ramo, `ms2` e `os` il ramo con il ruolo tra parentesi (`Fury (melee)`); con FDCP `note` e `declared_date` sono vuote. Il testo per Discord ha le colonne nome, classe, MS1, MS2, OS, nota nella lingua dell'interfaccia.

## 5. Eventi e iscrizioni sul calendario del gioco (M10.5)

### 5.1 Che cosa dice il dump

Verificato il 2026-11-25 sul dump di Forever `1.60.1` (build 70170, `../WoW-Addons/docs/api.json`, solo consultato). `C_Calendar` c'è, completo:

| Uso | Funzioni ed eventi |
|---|---|
| Caricare | `C_Calendar.OpenCalendar()`; evento `CALENDAR_UPDATE_EVENT_LIST` |
| Eventi di gilda | `GetNumGuildEvents()`, `GetGuildEventInfo(i)` → `CalendarGuildEventInfo` (`eventID`, `year`, `month`, `monthDay`, `hour`, `minute`, `eventType`, `title`, `calendarType`, `inviteStatus`, `clubID`); `CALENDAR_UPDATE_GUILD_EVENTS` |
| Un giorno | `GetMonthInfo(offset)`, `GetNumDayEvents(offset, day)`, `GetDayEvent(offset, day, i)` → `CalendarDayEvent` (anche `inviteType`, `modStatus`, `isLocked`); `GetEventIndexInfo(eventID, monthOffset, monthDay)` |
| Aprire un evento | `OpenEvent(offset, day, i)` → `success`; `GetEventInfo()` → `CalendarEventInfo` (`title`, `description`, `creator`, `eventType`, `time`, `isLocked`, `inviteStatus`, `inviteType`, `calendarType`); `CloseEvent()`; eventi `CALENDAR_OPEN_EVENT`, `CALENDAR_CLOSE_EVENT`, `CALENDAR_UPDATE_EVENT` |
| Risposte | `GetNumInvites()`, `EventGetInvite(i)` → `CalendarEventInviteInfo` (`name`, `classFilename`, `inviteStatus`, `modStatus`, `inviteIsMine`, `type`, `guid`); `CALENDAR_UPDATE_INVITE_LIST(hasCompleteList)` |
| Rispondere | `EventSignUp()` (evento di iscrizione), `EventAvailable()` (accetta un invito), `EventTentative()`, `EventDecline()`; `EventGetStatusOptions(i)` |
| Creare e cambiare (ufficiali, §6.5) | `CanAddEvent()`, `CreateGuildSignUpEvent()`, `EventSetTitle`, `EventSetDescription`, `EventSetDate(month, day, year)`, `EventSetTime(hour, minute)`, `EventSetType`, `AddEvent()`, `EventCanEdit()`, `UpdateEvent()`, `CanSendInvite()`, `EventInvite(name)`, `EventSetInviteStatus(i, status)`, `EventRemoveInviteByGuid(guid)`, `CanEditGuildEvent()` (globale) |
| Stato e errori | `IsActionPending()`, `CALENDAR_ACTION_PENDING(pending)`, `CALENDAR_UPDATE_ERROR(errorReason)`, `…_WITH_COUNT`, `…_WITH_PLAYER_NAME` |

I valori di `Enum.CalendarStatus` **non sono nel dump** (solo il nome del tipo). Si usano quelli del client moderno, gli stessi che legge FDCP: 0 invitato, 1 disponibile, 2 rifiutato, 3 confermato, 4 fuori, 5 riserva, 6 iscritto, 7 non iscritto, 8 forse **[verificare]**. Accord li riduce a tre risposte come FDCP: **sì** = 1, 3, 6; **forse** = 5, 8; **no** = 2, 4; 0 e 7 = nessuna risposta. Anche `CalendarEventType` (raid = 0) è un valore del client moderno **[verificare]**.

*Fatto in M10.5:* i valori stanno in **una sola costante**, `Compat.CALENDAR_STATUS` in `Core/Compat.lua` (con la riduzione `Compat.CALENDAR_ANSWER` e `Compat.CALENDAR_EVENT_RAID`); se il client ha `Enum.CalendarStatus` valgono i suoi (`Compat.Calendar.Status()`). Tutte le chiamate a `C_Calendar` passano da `Compat.Calendar`; nei test c'è un `C_Calendar` finto (`Tests/mock/62_calendar.lua`).

### 5.2 Leggere

- Al primo `PLAYER_ENTERING_WORLD` con l'interruttore acceso, `OpenCalendar()` (una volta: lo fa anche FDCP e l'interfaccia del gioco); a ogni `CALENDAR_UPDATE_EVENT_LIST` e `CALENDAR_UPDATE_GUILD_EVENTS` si rilegge l'elenco degli **eventi di gilda dei prossimi 14 giorni** e dei 7 passati, chiunque li abbia creati, con `GetGuildEventInfo`.
- Le **risposte** di un evento si leggono aprendolo (`OpenEvent` → `GetNumInvites` → `EventGetInvite` → `CloseEvent`) solo quando la vista *Events* mostra quell'evento o un ufficiale lo confronta (§6.3), mai per tutti gli eventi in sottofondo.
- **L'evento aperto è uno solo per il client**, condiviso con la finestra del calendario del gioco e con gli altri addon. Accord non apre un evento mentre la finestra del calendario è visibile (`CalendarFrame:IsShown()`) o `IsActionPending()` è vero, e richiude sempre l'evento che ha aperto; se la finestra del gioco si apre a metà, Accord smette e riprova dopo.
- Niente si legge in combattimento o durante un boss (§10).
- Un evento si identifica con la chiave `c<eventID>`; il titolo e le risposte non si salvano né si mandano: si rileggono dal calendario.
- *Fatto in M10.5 (`Data/Calendar.lua`):* l'ora di un evento è quella del calendario (ora del reame) letta come UTC (`Calendar.Stamp`); le finestre di 7 e 14 giorni e la scadenza di 2 giorni hanno margini di giorni, quindi la differenza di fuso con l'ora del server non conta. I confronti con margini di ore (un evento dell'addon che comincia al più 1 ora fa, l'evento predefinito della vista *Events* fino a 3 ore dopo l'inizio) usano l'ora del reame, `Calendar.RealmNow()` (`Compat.RealmTime`, altrimenti l'ora del server) (RAID-05 della revisione del 2026-12-02). **La risposta** parte nel clic solo se il client ha già caricato l'evento aperto (`GetEventInfo` non nil); altrimenti Accord la tiene e la manda all'arrivo di `CALENDAR_OPEN_EVENT`, scegliendo la chiamata dall'evento caricato (o dalla riga del calendario); se il client la rifiuta fuori dal clic si apre il calendario del gioco come sempre (RAID-01, [verificare] in gioco, checklist M10 §5). Se la finestra del gioco apre un evento mentre Accord ne tiene uno aperto (`CALENDAR_OPEN_EVENT` con la finestra visibile), Accord lo lascia e lo dice.

### 5.3 Rispondere da Accord

Dalla vista *Events*, un clic del giocatore su **Sign up**, **Tentative** o **Decline**: Accord apre l'evento, chiama `EventSignUp()` (evento di iscrizione di gilda, `calendarType` `GUILD_EVENT`, a cui il giocatore non ha ancora risposto) oppure `EventAvailable()` (invito, o un evento a cui ha già risposto) **[verificare]**, `EventTentative()` o `EventDecline()`, aspetta che lo stato proprio nell'evento sia la risposta data (`CALENDAR_UPDATE_INVITE_LIST` o `CALENDAR_UPDATE_EVENT`; il client li manda anche all'apertura, prima della risposta del server) o `CALENDAR_UPDATE_ERROR`, al massimo 10 s (`Calendar.ANSWER_WAIT`), richiude e mostra l'esito. Così **la stessa risposta** è nel calendario del gioco, in FDCP e negli altri client. Una risposta data nella finestra del gioco compare in Accord alla rilettura. Le chiamate partono solo da un clic **[verificare]**: se il client le rifiuta da un addon (azione protetta: `ADDON_ACTION_BLOCKED` su una funzione di `C_Calendar`, o la chiamata non parte), Accord richiude l'evento, apre la finestra del calendario del gioco (`ToggleCalendar`) e lo dice.

**Il ruolo** non ha un posto nel calendario del gioco (nessuna funzione scrive la nota di un invito). Accord lo tiene in un record suo (`R:`, §5.5), preselezionato da MS1 o, se MS1 è già coperta e un ruolo manca, da MS2; il giocatore lo cambia. Un membro senza dichiarazione può iscriversi lo stesso (ruolo dalla classe).

*Fatto in M10.5:* "coperta" vuol dire che gli altri iscritti (sì o forse) con quel ruolo sono già quanti ne chiede la composizione obiettivo (§7.1), e il ruolo di MS2 non lo è; senza obiettivo vale MS1. Con FDCP come fonte la dichiarazione è quella del pool di FDCP (`Entry` del fornitore: `FDCP.Entry(name)` converte la voce del pool nella forma della Season con `Composition.FromPool`, anche per un main inattivo; RAID-03). Il ruolo dalla classe è il primo ruolo del primo ramo di `Data/Specs.lua`. Il ruolo scelto prima per quell'evento resta preselezionato.

### 5.4 Il ripiego solo nell'addon

**Solo** quando il client non ha un calendario usabile (capacità `calendar` di Compat: `C_Calendar` assente, oppure nessun `CALENDAR_UPDATE_EVENT_LIST` entro 60 s da `OpenCalendar`), un ufficiale può creare un evento nell'addon, e i membri rispondono nell'addon. Questi eventi sono sempre segnati **"Not in the game calendar"**, anche sui client che il calendario ce l'hanno. Con FDCP come fonte (`loot = fdcp`, o da M10.5 anche `raid = fdcp`), l'evento mostra in più: "FDCP reads sign-ups from the game calendar only: answers here do not count for FDCP". *Fatto in M10.5:* finché il client aspetta ancora la lista (stato `unknown`) nessuno crea eventi propri; un evento dell'addon inizia da un'ora fa a 60 giorni avanti e ha una dimensione da 5 a 40. Quando il calendario torna usabile, Accord non crea più eventi propri e suggerisce all'ufficiale di creare l'evento nel gioco (§6.5 lo fa per un'importazione).

### 5.5 L'insieme `raidev`

Gli eventi del calendario non si copiano: `raidev` tiene solo ciò che il calendario non può tenere.

| Record | Id | Campi | Chi scrive | Scadenza |
|---|---|---|---|---|
| Ruolo per un evento | `R:<chiave>:<GUID>` | `role`, `spec` (`ms1` \| `ms2` \| `class`), `at` (l'inizio dell'evento, da M10.5) | l'account del personaggio | 2 giorni dopo l'evento |
| Evento solo dell'addon (§5.4) | `F:<GUID>:<n>` | `title` (1–48), `start` (ora del server), `size` (5–40), `note` (0–120) | solo ufficiali | 2 giorni dopo l'inizio |
| Risposta a un evento solo dell'addon | `A:<chiave>:<GUID>` | `answer` = `yes` \| `maybe` \| `no`, `role`, `at` (l'inizio dell'evento, da M10.5) | l'account del personaggio | come l'evento |
| Importazione di Raid-Helper (§6) | `H:<id dell'evento Discord>` (`H:t<start>` senza id) | `title`, `start`, `at` (ora dell'importazione), `s` = `{ { g = GUID, st, role?, class?, spec? } }` (al massimo 80; `st` = `signed`, `late`, `bench`, `tentative`, `absence`) | solo ufficiali | 2 giorni dopo `start` |
| Composizione (§7) | `C:<chiave>` | `at` (l'inizio dell'evento), `raid = { GUID }`, `bench = { GUID }` (al massimo 40 + 40, nessun personaggio due volte), `as?` = `{ [GUID] = ruolo }` (chi gioca la MS2 in quel ruolo) | solo ufficiali | 2 giorni dopo l'evento |

La chiave di un evento è `c<eventID>` (calendario) o `f<GUID>:<n>` (solo addon). Fiducia: `R:` e `A:` come SEA-01 (prima mano o ritrasmissione di un ufficiale, mai la voce di un altro); `F:`, `H:` e `C:` NET-12 con `authorAny`. Dimensione massima di un record 512 byte; di un `H:` 12 KB stimati (80 iscritti; circa 2 KB sul filo, compresso), deciso in M10.6; di un `C:` 6 KB stimati (`Composition.LINEUP_BYTES`, M10.7). Nessuno di questi record dice chi c'era a un raid (RAID-05): una composizione è un piano, non una presenza, e scade con l'evento.

*Fatto in M10.5:* l'insieme `raidev` (`Net/Store.lua`, dietro `season`) accetta `R:`, `F:` e `A:`; *in M10.6* anche `H:` (il limite dell'insieme sale a 12 KB, gli altri record restano a 512 byte: `Calendar.MAX_BYTES`); *in M10.7* anche `C:`. I ruoli e le risposte propri sono in *What I share*, come le importazioni e le composizioni scritte da un ufficiale.

### 5.6 Chi non ha risposto e chi è assente (#499, revisione I-04)

Nella vista *Events*, sotto le risposte dell'evento scelto, **solo gli ufficiali** (`Raid.CanWrite`, e per le assenze `Officer.CanSee("absences")`, [SPEC-12 §1](SPEC-12-officer-tools.md)) vedono due elenchi. Si calcolano quando si disegna la vista: nessun record nuovo, nessun messaggio, nessuna scrittura nel calendario del gioco, nessuna chiamata nuova a `C_Calendar` (gli inviti sono quelli già letti per l'evento scelto, §5.2).

- **Senza risposta** (`Composition:Unanswered`). **Attesi**: i membri del roster della season della fonte della gilda (le voci della season corrente di Accord, anche "non so ancora"; con FDCP i main non inattivi del pool, con i loro alt). Senza season (o con una season vuota): i membri della gilda **invitati nel calendario del gioco** senza risposta (stato *invitato* o *non iscritto*). **Hanno risposto**: chi ha una risposta qualunque nel calendario (sì, forse o no), nell'addon per un evento solo dell'addon, o un'iscrizione di Raid-Helper abbinata, qualunque stato (anche *absence*); la propria risposta si legge anche dall'elenco degli eventi. I personaggi di uno stesso giocatore (`Accounts:GroupOf`) contano una volta e si mostrano col nome del main in gilda; chi non ha più nessun personaggio in gilda non compare. Per un evento del calendario l'elenco compare solo dopo la lettura delle risposte. Un nome di Raid-Helper non abbinato non può contare: chi si è iscritto solo lì resta nell'elenco finché l'ufficiale non abbina il nome (§6.3). Un evento solo su Discord si calcola allo stesso modo, sulle iscrizioni importate.
- **Assenti quel giorno** (`Absence:Covering`): gli account della gilda (tutti, non solo la season) il cui record `absence` più recente copre il giorno dell'evento, cioè `from` ≤ giorno ≤ `until`, col giorno di rientro. Il giorno è la data del reame dell'inizio dell'evento. Un'assenza non ha motivo né testo (INA-05). Chi è assente e non ha risposto compare in entrambi gli elenchi.

Il modello della vista di un membro non contiene nessuno dei due elenchi.

## 6. Gli eventi di Raid-Helper da Discord (M10.6)

La gilda del proprietario raccoglie le iscrizioni ai raid con il bot Raid-Helper in un canale forum di Discord (2026-11-24). Accord non contatta mai Discord né Raid-Helper (RAID-07, [ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)): un ufficiale copia l'esportazione dell'evento e la incolla in una casella di Accord.

### 6.1 I formati

**JSON.** Dalla documentazione pubblica dell'API di Raid-Helper (letta il 2026-11-25): l'indirizzo `https://raid-helper.xyz/api/v4/events/<id>` dà i dati completi di un evento **senza autorizzazione**, quindi un ufficiale lo apre nel browser e copia il testo. Campi dell'evento: `id`, `serverId`, `leaderId`, `leaderName`, `channelId`, `channelName`, `title`, `description`, `startTime`, `endTime`, `closingTime` (ore Unix), `date`, `time` (testo), `classes`, `roles`, `signUps`, `lastUpdated`. I campi di **ogni iscrizione** non sono descritti nella pagina pubblica; da esportazioni note sono `name` (il nome mostrato sul server Discord), `userId`, `className`, `specName`, `roleName`, `status`, `entryTime`, `position`, e gli stati speciali sono classi finte: `className` = `Tentative`, `Late`, `Bench`, `Absence` **[verificare]** con un'esportazione vera all'inizio di M10.6. Si accetta anche la forma precedente (`/api/v2/events/<id>`) se ha gli stessi campi.

**CSV.** Il sito di Raid-Helper esporta un evento anche in CSV; le colonne si riconoscono **dall'intestazione** (maiuscole e spazi ignorati): servono un nome (`name`, `discord name`, `user`) e almeno uno tra classe, ruolo o stato; le colonne sconosciute si ignorano **[verificare]** con un'esportazione vera.

**Regole del lettore** (`Data/RaidHelper.lua`): un lettore JSON e CSV scritto per Accord, che **non esegue mai nulla** del testo (nessun `loadstring`); testo al massimo 200 KB, profondità JSON al massimo 8, al massimo 200 iscrizioni, ogni testo tagliato a 64 caratteri e ripulito (nessun carattere di controllo, `|` raddoppiato); campi sconosciuti ignorati. Un testo che non capisce si rifiuta con un messaggio chiaro ("This is not a Raid-Helper event export: …") e nulla si salva.

| Stato di Raid-Helper | Risposta in Accord |
|---|---|
| iscritto con una classe vera (`primary`) | **sì** |
| `Late` | **sì**, segnato *late* |
| `Bench` | **sì**, segnato *bench* (un'indicazione: la panchina la decide la composizione, §7) |
| `Tentative` | **forse** |
| `Absence` | **no** |

*Fatto in M10.6 (`Data/RaidHelperText.lua`), senza un'esportazione vera (resta **[verificare]**, §13):* il JSON deve avere `title` e `signUps`; `startTime` (secondi, o millisecondi) può mancare e allora l'ufficiale scrive data e ora; `id` si usa solo se sono cifre. Lo stato viene da `className` (`Late`, `Bench`, `Tentative`, `Absence`), altrimenti da `status`; `status` = `queued` vale **panchina**, un'iscrizione `secondary` conta dopo le `primary` (documentati da terzi, non da Raid-Helper). La classe viene da `className`; per una riga senza classe vera (`Tank`, `Tentative`…) la specializzazione (con le cifre finali tolte, `Protection1`) dà le classi possibili e decide il personaggio abbinato. Il ruolo viene da `roleName`, poi dal nome (`Guardian`, `Tank`), poi dalla specializzazione. Il CSV: la **prima riga** è l'intestazione; separatore `,`, `;` o tabulazione; virgolette RFC 4180; titolo e data li scrive l'ufficiale. Un `||` (la casella del gioco può raddoppiare `|`) torna `|` prima di leggere.

### 6.2 Chi importa

Solo ufficiali e Guild Master (SPEC-10 Q21, `Raid.WRITERS = "officers"`, un solo punto). L'importazione è legata a un giorno e un'ora (da `startTime`); un'importazione nuova dello stesso evento Discord (`id`) sostituisce la precedente. *Fatto in M10.6:* `startTime` diventa l'ora del reame con la differenza di adesso tra `C_DateAndTime.GetCurrentCalendarTime` **[verificare]** e l'ora del server, al quarto d'ora; un cambio dell'ora legale tra oggi e l'evento non si vede, e l'ufficiale può scrivere data e ora nella casella. Si rifiuta una data più vecchia di 2 giorni o oltre 366 giorni. Senza id (CSV) il record è `H:t<start>`, o quello di un'importazione alla stessa data e ora.

### 6.3 Abbinamento per nome Discord

Ogni iscrizione si abbina a un **account** della gilda, nell'ordine:

1. un abbinamento a mano già fatto da questo ufficiale per quel nome (§6.4);
2. il nome Discord dei contatti di M2.5 (il nome scritto dal giocatore o il campo `discordInfo` del gioco, [SPEC-05](SPEC-05-roster-alts-contacts.md)), confrontato senza maiuscole, spazi esterni, `@` iniziale e discriminatore `#0000`;
3. il nome di un personaggio della gilda uguale al nome Discord (molti usano il nome del main come soprannome).

Raid-Helper mostra il **soprannome sul server**, che può essere diverso dal nome utente scritto in Accord: per questo il punto 1 conta più degli altri. Un nome che abbina più account non si abbina (va a mano). Gli account si raggruppano con gli alt ([SPEC-05](SPEC-05-roster-alts-contacts.md)): l'iscrizione va al personaggio dell'account con la classe dell'iscrizione, poi a quello della dichiarazione della season, poi al main. I nomi che non abbinano nessuno vanno in un elenco che l'ufficiale abbina a mano.

### 6.4 Che cosa resta e dove

- Il record `H:` (sincronizzato su `GUILD`) contiene **solo i membri abbinati** (GUID, stato, ruolo, classe, specializzazione) e l'ora dell'importazione. Ogni membro vede il proprio stato su Discord.
- I **nomi non abbinati** e gli **abbinamenti a mano** restano sul computer dell'ufficiale che importa (`GuildKey:Data().raidHelper`), mai mandati: i primi si cancellano quando l'evento è passato da 2 giorni, i secondi restano per gli eventi seguenti finché il nome non abbina più un membro della gilda (SPEC-10 Q22). Così Accord non tiene dati di persone fuori dalla gilda oltre a quei nomi, e solo per la durata dell'evento.

Gli ufficiali vedono, accanto all'importazione: la composizione per ruolo accanto al roster della season; **chi è iscritto su Discord ma non nel calendario del gioco**; **chi è iscritto nel calendario ma non su Discord**.

*Fatto in M10.6 (`Data/RaidHelper.lua`):* "iscritto" nel confronto è sì o forse; chi ha risposto in modo diverso è in un elenco a parte. Un account conta **una volta** per evento (la prima iscrizione `primary`). Al massimo 80 membri abbinati per record; gli altri si contano nell'anteprima. Oltre ai nomi, nient'altro delle persone non abbinate si salva: l'esportazione letta resta **solo in memoria** fino al ricaricamento, così un abbinamento a mano si applica subito; dopo, si salva l'abbinamento e l'ufficiale incolla di nuovo. Il record `H:` si mostra con l'evento del calendario alla stessa data e ora (prima quello con lo stesso titolo), altrimenti da solo, segnato *From Discord*.

### 6.5 Nel calendario del gioco

Con **una conferma** dell'ufficiale ("Create the event in the game calendar and invite N members?"), Accord:

1. se l'evento del giorno non c'è, lo crea: `CreateGuildSignUpEvent()`, `EventSetTitle`, `EventSetDescription` (il testo "Imported from Raid-Helper"), `EventSetDate`, `EventSetTime`, `EventSetType` (raid), `AddEvent()`; se c'è (stesso giorno e ora, creato dall'ufficiale o modificabile, `EventCanEdit()`), lo usa;
2. per i membri abbinati che non hanno risposto nel calendario: `EventInvite(nome)` se l'evento è a invito, e `EventSetInviteStatus(i, stato)` (**sì** → confermato 3, **forse** → forse 8, **no** → rifiutato 2) **solo** dove il client lo permette a quell'ufficiale (`CanEditGuildEvent()`, `EventCanEdit()`, `EventGetStatusOptions(i)` che contiene lo stato) **[verificare]**;
3. **non cambia mai una risposta che il membro ha già dato nel calendario**: la risposta del gioco vince e la differenza si mostra (SPEC-10 Q25);
4. una chiamata alla volta, aspettando `CALENDAR_ACTION_PENDING(false)` o un errore, al massimo 40 inviti per conferma; un errore ferma la serie e la vista dice chi è rimasto fuori.

Se il client non permette di scrivere lo stato degli altri, Accord crea l'evento e manda gli inviti, e i membri abbinati trovano nel **Centro azioni** una riga "Answer in the game calendar: <evento>" (fornitore `events`, M9.2), che apre la vista sull'evento. FDCP collega a una serata il **primo evento raid del giorno**, quelli di gilda prima: se il giorno ha già un altro evento raid, la conferma lo dice ("FDCP links the first raid event of the day").

*Fatto in M10.6:* la conferma è un secondo clic (**Confirm**) sotto la frase che dice che cosa succederà. Un evento esistente alla stessa data e ora si usa solo se `EventCanEdit()`; se non si può modificare, Accord si ferma e non ne crea un secondo. Il titolo nel calendario è tagliato a 31 caratteri **[verificare]**, la descrizione è nella lingua dell'ufficiale. Si scrive solo su un invito con stato **invitato** o **non iscritto**: qualunque altro stato (anche sconosciuto) è una risposta e non si tocca. Il limite di 40 conta i **membri** scritti (invito, stato o entrambi). Ogni chiamata aspetta il suo effetto nell'elenco degli inviti e `IsActionPending()` falso, al massimo 10 s; un errore del calendario, una chiamata rifiutata dal client (`ADDON_ACTION_BLOCKED`), il silenzio del server, la finestra del gioco, il combattimento o un boss fermano la serie. La riga del Centro azioni compare per ogni evento importato in cui il proprio account è abbinato, l'evento è nel calendario e la propria risposta manca, anche quando l'ufficiale non ha ancora scritto niente.

### 6.6 Ritorno a Discord

La composizione decisa nel gioco (§7) si esporta come testo da incollare su Discord, con l'esportazione di §4.6.

*Fatto in M10.6:* il tipo `event` di `Data/Export.lua`, solo ufficiali: un evento del calendario o importato, una riga per account con `name`, `realm`, `class`, `role`, `game_answer`, `discord` (CSV e testo per Discord, con il titolo e la data dell'evento). *In M10.7* la colonna `lineup` (`raid` | `bench` | vuota; in Discord *Line-up*): prima il raid, poi la panchina, poi gli altri; chi è nella composizione compare anche senza una risposta, con il personaggio e il ruolo della composizione; si esporta anche un evento solo dell'addon che ha una composizione.

## 7. Panchina e composizione (M10.7)

### 7.1 Composizione obiettivo

Un secondo record di `guildcfg`, id `target`: `size` (10, 20, 25 o 40), `tank`, `healer`, `melee`, `ranged` (interi, somma ≤ `size`). Lo scrivono solo gli ufficiali (come `sources`), vale per tutta la gilda; senza record nessuna mancanza si calcola. `Integrations.ValidRecord` accetta `sources` **o** `target`, ciascuno con i suoi campi. Fatto in M10.4 (`Composition:SetTarget`, un campo vuoto vale 0; i posti oltre la somma dei ruoli restano senza ruolo; nessun comando per togliere l'obiettivo, si cambia).

### 7.2 Con Accord come fonte

Per un evento, un ufficiale mette gli iscritti (**sì** e **forse** del calendario, più gli abbinati di un'importazione) nel **raid** o in **panchina**. Accanto, la composizione per ruolo (dai ruoli del record `R:`, altrimenti MS1) contro l'obiettivo; quando un ruolo manca, la vista propone chi ha **MS2** in quel ruolo. Solo gli ufficiali cambiano la composizione (record `C:`, NET-12); ogni membro vede dove è stato messo. Facoltativo, con una conferma come §6.5: scrivere nel calendario **confermato** (3) per il raid e **riserva** (5) per la panchina, così FDCP vede la stessa formazione (FDCP conta la riserva come "forse").

*Fatto in M10.7 (`Data/Composition.lua`, `UI/Events.lua`):*

- **Chi si può mettere**: un account per volta, tra chi ha risposto sì o forse nel calendario (o in un evento solo dell'addon) e gli abbinati di un'importazione che su Discord non sono assenti; il **"no" dato nel gioco vince** su Discord. Chi è già nella composizione si può spostare o togliere anche se poi ha cambiato risposta, ed è segnato *no longer signed up*. Mettere un altro personaggio dello stesso account sostituisce il primo. Un evento solo su Discord non ha composizione: prima si porta nel calendario (§6.5), perché la chiave è quella del calendario o dell'addon.
- **Ruolo**: la MS2 con cui è stato messo (`as`), altrimenti il record `R:` (o `A:`), altrimenti la MS1 della season, altrimenti il ruolo di Discord; senza nessuno conta tra i "senza ruolo". La MS2 viene solo dalla dichiarazione di Accord: la vista propone, tra panchina, non assegnati e raid, chi ha MS2 in un ruolo di cui il raid è sotto l'obiettivo, e l'ufficiale lo mette **come MS2**.
- **Chi vede**: tutti vedono, scegliendo l'evento, il proprio posto, il raid e la panchina con i ruoli e i conteggi contro l'obiettivo; non assegnati, proposte e pulsanti li vedono gli ufficiali e il Guild Master (`Raid.WRITERS`). Due ufficiali che cambiano insieme: vince la versione più recente del record.
- **Nel calendario** (*Write to calendar*, secondo clic **Confirm**; se la composizione cambia tra i due clic si conferma di nuovo): solo in un evento di gilda del calendario, con la stessa scrittura di §6.5 (`RaidHelper:Write`): al massimo 40 membri per conferma, una chiamata alla volta, **mai sopra una risposta già data** (SPEC-10 Q25), anche se data con un altro personaggio dell'account (regola che da M10.7 vale anche per §6.5). Quindi lo stato confermato o riserva arriva **solo a chi nel gioco non ha ancora risposto** (per esempio chi si è iscritto su Discord); chi si è iscritto nel gioco resta "iscritto", e per FDCP la sua risposta è quella che ha dato.

### 7.3 Con FDCP come fonte

La formazione e la panchina della serata sono di FDCP (`GetNight()`, sola lettura, già fatto in M11.7); Accord non offre una panchina sua e non accetta record `C:` scritti in quel periodo (`source`). Sul client di un membro FDCP non dà la serata: la vista lo dice e rimanda a FDCP.

*Fatto in M10.7:* nella vista *Events* una riga dice che la composizione è di FDCP e, dove FDCP dà la serata aperta, ne mostra raid e panchina (non è legata all'evento scelto: la vista dice istanza e data). "In quel periodo" vuol dire un `C:` con `time` pari o successivo a quello del record `sources` che sceglie FDCP; quelli precedenti si accettano e restano, nascosti, e tornano visibili con la fonte `accord` (§3.1).

### 7.4 Riempire la formazione in un clic (#500, revisione I-05)

*Fill line-up* nella vista *Events*, per chi può cambiare la composizione (§7.2), con un secondo clic **Confirm** sotto la frase che dice quanti vanno nel raid, quanti in panchina e quanti restano da mettere a mano; se il piano cambia tra i due clic si conferma di nuovo (`Composition:FillPlan`, `Composition:Fill`).

- **Chi**: gli iscritti non assegnati (§7.2) che hanno detto **sì**: la risposta del calendario o dell'evento dell'addon, e solo senza quella lo stato di Raid-Helper (anche *late* e *bench*, §6.1). I **forse** restano da mettere a mano. Chi è già nella composizione non si sposta e non si toglie, anche se non è più iscritto; nessuno è messo come MS2.
- **Ordine**: quello della vista (tank, healer, melee, ranged, senza ruolo; poi il nome).
- **Dove**: prima ogni ruolo nel raid fino all'obiettivo, contando chi è già assegnato; poi chi resta prende i posti del raid che non sono di nessun ruolo (dimensione − assegnati − posti ancora aperti per i ruoli); poi la panchina. La dimensione è quella dell'obiettivo, altrimenti dell'evento dell'addon, al massimo 40 (`LINEUP_MAX`); senza obiettivo si riempie solo per dimensione. I posti di un ruolo che gli iscritti non coprono **restano aperti**. Chi non ha un ruolo noto non va in panchina finché il raid ha ancora posti: lo decide l'ufficiale.
- **Quando no**: finché le risposte di un evento del calendario non sono lette (`answers`); senza nessuno da mettere non si scrive niente (`nothing`).
- **Una scrittura**: `Composition:PlaceMany` applica tutti i posti con le stesse regole di `Place` (che ora la usa) e scrive, quindi manda alla gilda, il record `C:` **una volta sola**; un posto rifiutato rifiuta tutto. Due ufficiali insieme: vince l'ultima scrittura, come prima. Il calendario del gioco non si tocca: resta *Write to calendar*.

## 8. Mappa della disponibilità (M10.8)

Fatta in M10.8: `Data/Availability.lua`, `UI/Availability.lua`, `Tests/test_availability.lua`.

### 8.1 Che cosa si misura

**Solo la presenza online** del proprio account: ogni client conta i minuti in cui un personaggio dell'account è connesso, per ora della settimana (168 caselle, la prima è lunedì 00:00, ora del reame: `Compat.RealmTime()`, altrimenti l'ora del server letta come UTC), nelle ultime **8 settimane** (`AzerothAccordDB.avail = { since, weeks }`, per account e non per gilda; si tengono la settimana corrente e le 8 precedenti, e i valori rovinati o di un orologio andato avanti si scartano). Nient'altro: non dove si trova il giocatore, non che cosa fa, non se era a un raid (RAID-05). I personaggi di altre gilde contano, perché dicono quando la persona gioca. Il conteggio non entra nei backup. Con l'interruttore `season` spento non si conta niente.

Una settimana **conta** per una casella quando l'account vi è stato online almeno **10 minuti** (`Availability.MIN_MINUTES`). Le settimane misurate di una casella sono le ultime 8 a partire dalla prima registrata (`since`); l'ora della settimana corrente entra nel conto solo quando è passata, o se l'account c'è già stato.

### 8.2 L'insieme `avail`

Un record per personaggio che scrive (`id` = il suo GUID), con `p` = le 168 caselle ridotte a 4 livelli (0: mai; 1: meno di una settimana su quattro; 2: fino a metà; 3: più della metà), in 42 byte (due bit per casella, la prima nei bit bassi del primo byte), e `w` = il numero di settimane misurate (1–8), oppure `{ del = true }`; nessun altro campo (un record con altro si rifiuta, `owner`). Massimo 256 byte. Il primo controllo parte 2–4 minuti dopo il primo `HELLO` della sessione, poi uno ogni ora. Si pubblica solo se `p` è diverso dall'ultimo record dell'account (di qualsiasi suo personaggio), e **al più una volta a settimana** (al più una volta al giorno finché la settimana misurata è una sola): ogni record cambiato fa richiedere ai client i dati del suo autore, e questo è ciò che tiene basso il traffico (§11). Un record uguale si riscrive dopo 14 giorni, prima che scada. Conservazione 30 giorni. La vista unisce per account (il record più recente dei suoi personaggi in gilda). Prima mano o ritrasmissione di un ufficiale; un record di un altro account si rifiuta (`owner`).

### 8.3 Chi condivide e chi vede

Dal 2026-11-30 la condivisione è **sempre attiva, senza interruttore** (proprietario, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); prima: Q23, accesa di default con *Share when I usually play*). Un valore salvato si ignora; un record vuoto (`del`) di una versione precedente si accetta, e sul proprio il controllo successivo pubblica di nuovo. Tutti vedono la mappa della gilda come **conteggi per casella** ("12 members usually online": gli account dal livello 2 in su, `Availability.USUAL`, su quelli che condividono); il dettaglio per membro (chi c'è in una casella, per livello) lo vedono gli ufficiali e il Guild Master, e ognuno il proprio (`Availability.NAMES_VISIBLE_TO = "officers"`, un solo punto). È una regola dell'interfaccia: i record arrivano a tutta la gilda. Con FDCP come fonte, gli ufficiali vedono in più, per il giorno della casella scelta, chi lo ha dichiarato in FDCP (`avail` del pool), etichettato come dichiarazione, non come misura, e mai sommato ai conteggi.

**Colori della mappa della gilda** (proprietario, 2026-11-30; sostituisce le quattro tonalità dell'accento): il colore di una casella è la quota fra i membri di solito online (il numero scritto) e i **giocatori della gilda con almeno un personaggio nei primi cinque gradi** (Guild Master e i quattro sotto, `Availability.TOP_RANKS`; la stessa definizione dei badge dei like), al massimo 100%: **verde** fino al 25%, **giallo** oltre 25 e fino al 50%, **arancione** oltre 50 e fino al 75%, **rosso** oltre il 75%; il numero è scuro sul colore. Contano solo i membri che condividono, quindi finché pochi hanno Accord le quote restano basse. Accanto al selettore c'è la legenda dei quattro colori, con la definizione nel tooltip; il tooltip di una casella dice la quota. La mappa *Le mie* non cambia.

## 9. Raduni PvP e nel mondo (M10.9)

Una chiamata veloce: "PvP at the crossroads in 15 minutes", con le risposte **coming** / **not coming**.

- **L'insieme `rally`**, **volatile** e **solo di prima mano** come `groups` ([SPEC-13 §6.2](SPEC-13-action-center-notices.md#62-linsieme-groups)): fuori dai riepiloghi della sincronizzazione, mai ritrasmesso da un ufficiale, 384 byte per record. Due tipi di record:
  - raduno, id `<GUID>:<n>` del chiamante: `kind` = `pvp` | `world`, `text` (il punto d'incontro **in parole**, 1–60 byte, senza `|` né caratteri di controllo), `created` (ora della chiamata, al massimo 5 minuti avanti rispetto a chi riceve), `start` (`created` + da 0 a 2 ore), `ends` (`start` + da 15 minuti a 2 ore; non `until`, parola riservata di Lua), `closed` = `true` dopo la chiusura;
  - risposta, id `<id del raduno>:<GUID>` del personaggio che risponde: `answer` = `yes` | `no`, `ends` (la fine del raduno al momento della risposta, per la conservazione quando il raduno non c'è), al massimo 20 revisioni.
- Un record **non accetta nessun altro campo**: coordinate e mappe sono rifiutate (`owner`). Accord non legge mai la posizione del giocatore (nessuna chiamata a `C_Map.GetPlayerMapPosition` o simili): il punto d'incontro è solo il testo che il chiamante scrive.
- **Scade da solo**: ogni client lo considera finito a `ends` e lo cancella 10 minuti dopo (10 minuti dopo la chiusura se chiuso prima), con le sue risposte, senza bisogno di un messaggio. Se il chiamante lo allunga, le risposte restano con lui. Un raduno non si chiude al logout.
- Chi può: ogni membro con l'addon (SPEC-10 Q24); un raduno aperto per personaggio (chiamarne un altro chiude il precedente), al massimo 4 all'ora; solo il chiamante lo cambia (al massimo una modifica ogni 10 secondi; l'inizio resta entro 2 ore da `created`) o lo chiude; nessuna moderazione degli ufficiali. Nessuno risponde al proprio raduno. I limiti valgono anche **in chi riceve**: conta solo il raduno aperto più nuovo di un chiamante, e il quinto in un'ora si ignora.
- **Chi arriva dopo** chiede con il messaggio **`RASK`** (`GUILD`, `NORMAL`, `h` = impronte di 4 byte di raduni e risposte già noti, `a` = `true` per avere anche le risposte). Ogni client risponde in whisper con un `REC` con ciò che è suo e non è in `h`: il proprio raduno aperto e, solo con `a`, le proprie risposte ai raduni aperti. Due domande, ognuna al più una ogni 10 minuti (una gestita ogni 5 minuti per mittente): 30–60 s dopo il primo `HELLO` di un accesso, se l'avviso è acceso, **senza** risposte (rispondono solo i chiamanti); quando si apre la pagina *Rallies*, **con** le risposte. Il pulsante *Aggiorna* della pagina (issue #569) manda subito un `RASK` con le risposte e `u = true` (`Transport.RATE.RASK_CLICK = { 1, 10 }`; chi riceve ne gestisce uno ogni 8 secondi per mittente, `Rallies.CLICK_HANDLE`). È un messaggio suo e non il `GASK` di M9.6 con `k = "rally"` come previsto: un client `v0.9.0` non conosce `k` e risponderebbe con i suoi annunci di gruppo. Il raduno di chi è offline non arriva (solo prima mano).
- Un avviso (modulo `rally`, tipo `called`, livello `alert`, di [SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-moduli-tipi-e-interruttori), di default solo come riga in chat), una volta per raduno e mai al proprio account, e una riga nel Centro azioni (urgenza 2) finché è aperto; entrambi dietro anche l'interruttore `actions`. Si rispettano il silenzio di §10 e le ore di quiete.
- La vista: la pagina **Rallies** della vista *Events* (`UI/Rallies.lua`): modulo della chiamata, elenco, *Coming* / *Not coming*, chi ha risposto. I propri raduni e risposte sono in *What I share*.
- **La pagina rifatta (issue #384, [SPEC-10](SPEC-10-risks-open-questions.md) Q254)**, nella destinazione *Gruppi*: in cima una frase dice a che cosa serve un raduno e chi lo vede (*Any member can call one*). Due card, affiancate da 860 punti in su e una sotto l'altra sotto (il pannello della finestra Gilda): ***Call a rally*** con i campi etichettati nel testo normale (non solo il segnaposto) **Type** (PvP o World, con una riga che dice che cosa vuol dire quello scelto), **Meeting point**, **Starts** (*Now*, *In 15 min*, *In 30 min*, *In 1 h*, *In 2 h*) e **Duration** (*15 min*, *30 min*, *1 h*, *2 h*: le ore intere senza "00"), una **riga di anteprima** (*PvP rally at the crossroads. Starts: In 15 min. Lasts: 30 min.*) e *Call a rally* **spento finché manca il punto d'incontro**, con il motivo nel tooltip e nell'anteprima; Invio nel campo chiama. ***Rallies now*** con il menu dei raduni, *Coming* / *Not coming* e chi ha risposto; senza raduni uno **stato vuoto** con l'icona `location_on`, *No rally right now.* e *Be the first: call a rally with the form.* Ogni controllo ha un tooltip; lo stato scelto dei pulsanti segmentati ha il riempimento e la spunta (non solo il colore). Non provato nel client vero.

## 10. Silenzio durante i boss

Come FDCP, Accord **non manda nulla** durante un incontro con un boss: da `ENCOUNTER_START` a `ENCOUNTER_END` (entrambi nel dump), o finché `C_InstanceEncounter.IsEncounterInProgress()` (o la globale `IsEncounterInProgress`) è vero, la coda di `Transport` trattiene i messaggi `NORMAL` e `BULK`; restano solo le risposte `ALERT` brevi già previste (NET-05). Le chiamate a `C_Calendar` e la lettura delle risposte aspettano la fine del combattimento. La regola vale per tutto il traffico di Accord, non solo per M10; si aggiunge in M10.5 alla capacità `Encounter` già presente in `Compat.RESTRICTION_KINDS`.

*Fatto in M10.5:* `Transport.BossSilence()` (da `ENCOUNTER_START` a `ENCOUNTER_END`, `Compat.EncounterInProgress()`) trattiene in coda tutto tranne `ALERT`, e la coda riparte a `ENCOUNTER_END`. Come il resto di M10 è dietro l'interruttore `season`, acceso da M10.10.

*Correzione NET-04 della revisione del 2026-12-02:* il segno di `ENCOUNTER_START` vinceva sempre sulla risposta del client e si spegneva solo con `ENCOUNTER_END`: chi esce dall'istanza durante lo scontro non lo riceve, e il traffico restava fermo per il resto della sessione. Ora il segno porta l'ora d'inizio; passati 5 secondi decide la risposta del client (`C_InstanceEncounter.IsEncounterInProgress` o la globale, un "no" spegne il segno), senza quelle API il segno si spegne da solo dopo 30 minuti (`Compat.ENCOUNTER_MAX`), e una schermata di caricamento (`PLAYER_ENTERING_WORLD`) lo spegne sempre. `/accord debug` dice quando il silenzio è attivo.

## 11. Traffico

Stima per una gilda di 50 client (lo scenario di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)): dichiarazioni una volta per season (circa 200 byte ciascuna); ruoli per evento circa 60 byte a iscritto; un'importazione al massimo 2 KB per evento; disponibilità circa 125 byte sul filo per record, al più uno a settimana per account; raduni come gli annunci di gruppo. Un'importazione `H:` sul filo è compressa (i 12 KB di §5.5 sono la stima in memoria). In media meno di **20 B/min** per client oltre al traffico di oggi, da misurare nel simulatore in M10.3 (season), M10.5 (eventi) e M10.8 (disponibilità). Il budget condiviso è in [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10).

**Misurato in M10.8** (`Tests/test_availability.lua`, 50 client, i 45 minuti di accessi, uscite, scritture e lockdown dello scenario di SPEC-02 §4, con `season` acceso; media per client in B/min, tra parentesi senza la mappa):

| Scenario | Media | Client più carico |
|---|---|---|
| gilda allineata, in cui un account su sette ha una mappa nuova (i cambi di un giorno intero, in 45 minuti) | 324 (249) | 1811 (843) |
| **primo scambio**: metà gilda mai entrata e nessuno ha la mappa di nessuno | **530** (370) | **2353** (1034) |

La stima dei 20 B/min non regge: ogni mappa nuova o cambiata fa richiedere tutto il gruppo del suo autore (account, contatti, addon e mappa). La riduzione fatta è la pubblicazione al più settimanale (§8.2). Nel primo scambio la media supera il limite di 450 B/min e il client più carico i 2 KB/min: il proprietario lo ha **accettato** (2026-11-26, [SPEC-10](SPEC-10-risks-open-questions.md) Q26, rischio R17): nel primo scambio la media può arrivare a circa 550 B/min e il client più carico al picco misurato; a gilda allineata restano i limiti di 450 B/min e 2 KB/min.

**Misurato in M10.9** (`Tests/test_rallies.lua`, 50 client, rete con 1% di perdite): in 45 minuti con 9 raduni (uno ogni 5 minuti, più di quanto ci si aspetti in una serata), 146 risposte, accessi e uscite, la media per client passa da **46 a 71 B/min** (+25) e il client più carico da 89 a 197 B/min; il confronto è con una gilda senza altre scritture, non con lo scenario di SPEC-02 §4. In una finestra di 60 s: 48 risposte costano circa 5,4 KB inviati in tutta la gilda (circa 115 byte l'una), l'apertura della pagina con quelle 48 risposte altrettanto, mentre la domanda dopo un accesso (rispondono solo i chiamanti) non si distingue dal traffico di una gilda ferma. Nello scenario di M10.8, con la sequenza casuale di accessi separata da quella della rete (seed 42), la domanda dopo l'accesso senza raduni non cambia le medie in modo misurabile (367 contro 367 e 554 contro 548 B/min); il simulatore la manda solo con l'opzione `rallies`, così i numeri di M10.8 restano quelli sopra. Il budget di SPEC-09 §7 e la condivisione della disponibilità non cambiano; i raduni si sommano al primo scambio di R17.

## 11.1 Ricerca nella vista Raid (#421)

La casella di ricerca della barra filtra le righe della vista *Raid* (nomi, classi, ruoli e spec del roster, formazione e panchina, addon e chi li ha): un titolo o un addon che corrisponde tiene tutto ciò che ha sotto; senza risultati una riga lo dice. La vista *Season* non ha ricerca.

## 12. Test per passo

| Passo | File | Casi |
|---|---|---|
| M10.3 | `Tests/test_season.lua` | aprire una season (solo ufficiali) chiude la precedente; una nuova season è vuota e la vecchia resta leggibile; una voce non cambia dopo i 30 minuti (`locked`), la nota sì, `unsure` diventa dichiarazione una volta; una voce falsa di un altro account o di un ufficiale per un altro membro si rifiuta (`owner`); contenuto non valido; due personaggi dello stesso account (SEA-05); con FDCP come fonte nessuna voce si scrive; conservazione delle 4 season; interruttore spento |
| M10.4 | `Tests/test_season_view.lua` | conteggi per ruolo da MS1, copertura di MS2, mancanze contro l'obiettivo; chi non ha dichiarato è a parte; stessi conteggi dalla fonte FDCP (client finto di FDCP); esportazione CSV e Discord |
| M10.5 | `Tests/test_calendar.lua` | client finto di `C_Calendar`: eventi di gilda letti chiunque li abbia creati; la risposta da Accord è la stessa nel calendario; una risposta data nel gioco compare; nessuna apertura con la finestra del calendario visibile o un'azione in corso; ripiego solo senza calendario e segnato; un membro senza dichiarazione si iscrive; silenzio durante un boss |
| M10.6 | `Tests/test_raid_helper.lua` | campioni JSON e CSV con nomi inventati; ogni stato; campi sconosciuti ignorati; testo rotto, troppo lungo o troppo profondo rifiutato; abbinamento per nome Discord tra alt; abbinamento a mano ricordato; nomi non abbinati mai mandati; chiamate al calendario con e senza permesso, una risposta già data non cambiata |
| M10.7 | `Tests/test_composition.lua` | solo ufficiali scrivono la composizione; ogni membro vede dove è; proposta di MS2; con FDCP come fonte nessuna composizione si scrive |
| #499 | `Tests/test_composition.lua` | senza risposta: roster della season meno le risposte, inviti del calendario con e senza season, alt contati una volta, Raid-Helper ed eventi dell'addon; assenze che coprono il giorno; un membro non vede nessuno dei due elenchi |
| M10.8 | `Tests/test_availability.lua` | solo minuti online; 8 settimane; livelli; interruttore spento ritira; nessun dato di presenza ai raid in nessun record |
| M10.9 | `Tests/test_rallies.lua` | scadenza da soli, anche tra client; nessuna coordinata nei messaggi e nessuna lettura della posizione; limiti per personaggio e in chi riceve; volatile e solo prima mano; `RASK` dopo l'accesso e dalla pagina; avviso, Centro azioni, vista; silenzio durante un boss; traffico; interruttore spento |

## 13. Cosa resta da verificare nel client

Nella prova di M10.10 (`docs/checklists/M10.md`), con una gilda che ha FDCP e una senza:

- i valori di `Enum.CalendarStatus` e `CalendarEventType`, che il dump non ha;
- se `EventSignUp`, `EventAvailable`, `EventTentative`, `EventDecline` funzionano chiamati da un addon (dal clic) o sono protetti, e quale dei due serve per "sì" su un evento di iscrizione di gilda già risposto (M10.5 usa `EventAvailable`);
- che il client mandi `CALENDAR_UPDATE_EVENT_LIST` dopo `OpenCalendar` entro 60 s (altrimenti Accord passa agli eventi solo dell'addon);
- se un ufficiale può creare un evento di iscrizione di gilda e scrivere lo stato di un altro membro (`EventSetInviteStatus`) su Forever;
- se gli eventi di gilda si caricano senza aprire la finestra del calendario;
- il formato attuale dell'esportazione JSON e CSV di Raid-Helper (campi di un'iscrizione, stati speciali, intestazione del CSV);
- se `EventInvite` funziona su un evento di iscrizione di gilda, se `AddEvent` e le scritture funzionano fuori da un clic, la lunghezza massima di un titolo, e `C_DateAndTime.GetCurrentCalendarTime`;
- se un testo incollato di molti KB entra intero nella casella del gioco e se la casella raddoppia `|`;
- i nomi dei rami di talento di ogni classe su Forever;
- che FDCP veda come iscrizione la risposta data da Accord, e la formazione confermata o in riserva;
- la riga dell'ufficiale per la composizione nella vista *Events* (larghezza, menu dei giocatori).
