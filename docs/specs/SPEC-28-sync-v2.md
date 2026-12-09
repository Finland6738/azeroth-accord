# SPEC-28: Sincronizzazione v2 (trasporto distribuito, impronte garantite, lavoro a rate)

**Stato: approvata dal proprietario il 2026-12-07 (decisioni al §12); milestone [M25](../roadmap/M25-sync-v2.md).** Nulla di questa specifica è nel codice, tranne ciò che il §3 elenca come già fatto. Sostituisce le parti di [SPEC-02 §4–§6](SPEC-02-network-protocol.md) che cambia, passo per passo: [ADR 0046](../adr/0046-sync-v2-any-member-transports-vouched-fingerprints.md).

## 1. Perché

Il proprietario, Guild Master di una gilda di circa 70 membri con 10–14 client Accord online, ha segnalato scatti che peggiorano con la durata della sessione e blocchi di alcuni secondi. Quattro rapporti `/accord debug` della stessa sessione sulla `v0.24.1` (fino a 5 h 39 min) dicono:

| Misura | Valore |
|---|---|
| Messaggi inviati dal suo client | 3635, 2,2 MB (circa 6,5 KB/min; l'obiettivo è circa 0,6) |
| di cui whisper | 2024 |
| Spinte (`push`) per `HELLO` sentiti | 130 per 181 (rapporto a 4 h 21 min) |
| Coda di invio | picco 200, 547 messaggi scartati per traboccamento |
| Chiamate oltre 50 ms / oltre 16 ms | 29 / 787 |
| Ricostruzioni del roster | 512, 10,1 s in tutto, peggiore 69 ms |
| Messaggio ricevuto, il peggiore | 67 ms |
| Memoria dell'addon | 45, 56, 66, poi 52 MB |

Due cause di fondo:

1. **Un solo client lavora per tutti.** Un record di un autore che non è online può essere consegnato solo da un ufficiale ([NET-11](SPEC-02-network-protocol.md)), e tra gli ufficiali online solo da quello designato. Con uno o due ufficiali collegati è quasi sempre il Guild Master.
2. **Il lavoro si fa tutto insieme.** Un messaggio ricevuto, una risposta, una ricostruzione si eseguono per intero nel fotogramma in cui arrivano.

Una terza causa, trovata con la sessione misurata del passo M25.0 (§1.1):

3. **Una differenza non si chiude mai.** Il riassunto confronta un'impronta per autore che mescola tutti i suoi set; il Store decide record per record con regole che il riassunto non conosce; un rifiuto non torna al mittente. Un client che non prende anche un solo record di un autore resta diverso per sempre e riceve di nuovo **tutto il gruppo** di quell'autore a ogni giro.

### 1.1 La sessione misurata (passo M25.0, 2026-12-07)

Il proprietario, Guild Master (71 membri, `v0.24.1+dev`), ha giocato dalle 11:18 alle 18:22 con la diagnostica su disco (#630): 96 campioni, uno ogni 5 minuti, nella tabella `AzerothAccordDiagDB` del file `<WoW folder>/WTF/Account/<account>/SavedVariables/AzerothAccord.lua`, e due rapporti completi (2498 s, salvato alle 14:59, e 6011 s, salvato alle 18:22). Cinque accessi o `/reload`, 6 h 43 min in tutto. Il rapporto di 224 s e i campioni dalle 01:11 alle 01:51 vengono da un accesso di prova della notte prima: non sono contati, salvo la nota su `Digest.lua:88` più sotto. Il file è di un solo client: ciò che hanno rifiutato gli altri non si vede.

**Traffico** (somma dei cinque accessi; l'ultima colonna è la sessione del §1, 5 h 39 min):

| Misura | 2026-12-07 | all'ora | §1, all'ora |
|---|---|---|---|
| Messaggi inviati | 3155 (1,75 MB, 4,4 KB/min) | 470 | 643 (−27%) |
| di cui whisper | 1711 | 255 | 358 (−29%) |
| `REC` inviati | 3026 | 451 | 795 (−43%; 3459 in 4 h 21 min) |
| `HELLO` sentiti; spinte fatte; spinte uguali lasciate fuori (#628) | 188; 125; 49 | | |
| Coda di invio | picco 40 nei campioni, 49 e 50 nei rapporti | | picco 200 |
| Scartati per traboccamento | 0 | | 547 in tutto |

L'accesso più pesante è l'ultimo (16:42–18:22): 1063 messaggi, 607 whisper, 1011 `REC`, 68 `HELLO` sentiti, 34 spinte; fra le 17:52 e le 18:17 (26 `HELLO` in 25 minuti) 619 messaggi, di cui 458 whisper.

**La terza causa nei dati.**

- 174 decisioni di spinta per 188 `HELLO` sentiti (93%): 125 spinte fatte e 49 lasciate fuori perché uguali alle due precedenti (stesso autore, stessi due riassunti). Una spinta lasciata fuori vuol dire che il destinatario, dopo due spinte, aveva ancora lo stesso riassunto di quell'autore: non aveva preso quello che gli era stato mandato.
- I due rapporti nominano i set delle spinte lasciate fuori (3 e 2): ogni volta `accounts, avail, bank, bankreq, contacts, coplay, recipes`. Fra i 54 autori del Store questo insieme è di **un solo gruppo**, quello di un ufficiale che ha deciso delle richieste alla banca: l'unico con `bankreq` (4 record, due dei quali aperti da altri membri e passati a lui con la sua decisione). I 14 gruppi con gli stessi set meno `bankreq` non compaiono in nessuna delle due liste (per le altre 44 spinte lasciate fuori i set non sono noti: quegli accessi non hanno un rapporto). Il gruppo che resta indietro è quindi quello che contiene `bankreq`; quale record il destinatario rifiuti, e quale destinatario sia, il file del Guild Master non lo dice (i rifiuti per set, `Store.stats.bySet`, sono in memoria ma il rapporto non li stampa).
- Lo stesso succede dal lato del Guild Master: dei record che ha ricevuto erano nuovi solo il 14% (233 su 1653, rapporto di 6011 s) e il 19% (36 su 189, rapporto di 2498 s); l'82% e il 78% li aveva già (`unchanged`: uguali o più vecchi); il resto rifiutato (`owner` 30, `wait` 36; `owner` 4, `wait` 1). Nel rapporto di 6011 s ha dato 19 risposte su GUILD e ne ha lasciate cadere 96 per un autore appena mandato (`ANSWER_SERVED`): chi aveva appena ricevuto quell'autore chiedeva ancora.

**Il meccanismo nel codice** (`Net/Sync.lua`, `Net/Store.lua`):

1. Il riassunto ha **un'impronta di 24 bit per autore** su tutti i suoi record di undici set (`finishGroup`: set, id, `rev`, ora), e un client è "avanti" anche quando l'ora più recente è la stessa e l'impronta è diversa (`ahead`, `newer`). Non dice quale record manca né chi ha la versione giusta.
2. Il Store decide **record per record** con regole che il riassunto non conosce (`Store:Accept`): prima la `rev` e poi l'ora (`Store.Compare`); per `bankreq` prima lo stato (`BankRequests.Compare`), e così per `legacy`; `transition`, `immutable`, `admit`; regole del proprietario che dipendono dai dati e dalla versione di chi riceve (il `wait` del catalogo ricette finché manca la lista dell'autore, la regola dei quattro occhi di `bankreq`, `SameAccount` di `recipes` e `contacts`); `IsDropped` (un personaggio uscito da tempo), che `place` non applica al riassunto di chi spinge.
3. **Un rifiuto non torna indietro**: "same", "older" ed "expired" sono `QUIET`, non si contano e nessuno risponde. Al prossimo `HELLO` di chi riceve, chi spinge lo vede ancora diverso.
4. La spinta e la risposta a una richiesta mandano **tutto il gruppo dell'autore**, tutti i set e tutti i record (`recordsOf`, `onReq`), non ciò che manca. La memoria di #628 (`PUSH_AGAIN`) ferma solo la stessa coppia di impronte dopo due tentativi, per 6 ore: ogni cambiamento di un qualsiasi record di quell'autore, da una parte o dall'altra, la fa ripartire.

`bankreq` mostra il caso in piccolo: ogni decisione di un ufficiale riscrive la richiesta con lui come autore, così il record passa dal gruppo di chi l'ha aperta a quello di chi l'ha approvata e poi a quello di chi l'ha rifiutata; il riassunto ordina per autore e ora, il Store per stato e `rev`. Basta che chi riceve tenga una versione diversa di uno solo di quei record, o lo rifiuti, perché le due impronte non coincidano più e il gruppo intero torni a ogni giro. Un gruppo mediano è di 8 record (circa 2,5 KB), il più grande di 35 (circa 10 KB): ogni spinta inutile ne manda tutto.

**Chiamate lente** (cinque accessi): 185 oltre 16 ms (27,6 all'ora, −80% rispetto ai 139 all'ora del §1) e 26 oltre 50 ms (3,9 all'ora, −24% rispetto a 5,1).

- La voce che blocca di più è **la diagnostica stessa**: il campione ogni 5 minuti (`timer DiagLog.lua:152`) legge la memoria di Accord con `Compat.Addon.MemoryKB`, cioè `UpdateAddOnMemoryUsage`, che percorre tutti gli addon installati (il commento in `Core/Compat.lua` dice di non chiamarla mai in un ciclo). Peggiore fra 36 e 66 ms in ogni accesso; 8 dei 10 blocchi oltre 50 ms e 12 degli 81 oltre 16 ms nel rapporto di 6011 s, 3 dei 3 oltre 50 ms in quello di 2498 s. Va tolto prima di ripetere la misura del §11, o la misura conta i propri blocchi.
- Gli altri oltre 16 ms del rapporto di 6011 s: la ricostruzione del roster (62 chiamate, 19 oltre 16 ms, peggiore 32,6 ms) con `ROSTER_UPDATED` (14) e `timer Roster.lua:425` (9), il Centro azioni (`Actions.lua:253` e `:314`, 5), lo smaltimento dei messaggi tenuti in combattimento (`Sync.lua:1943`, 2), un messaggio ricevuto (1, peggiore 17,4 ms contro 67 ms del §1). All'accesso: `SKILL_LINES_CHANGED` (fino a 61 ms), `GUILD_CHANGED` (fino a 59 ms) e il riassunto all'accesso.

**Memoria e raccolta.** La cifra del gioco per Accord oscilla fra 24 e 41 MB, a dente di sega, in tutti gli accessi, e la memoria Lua di tutta l'interfaccia fra 190 e 370 MB senza salire: è spazzatura che si raccoglie, non dati tenuti (il salvataggio è di 1,4 MB). Solo alla fine dell'ultimo accesso Accord sale a 51–57 MB, insieme all'ondata di traffico delle 17:52–18:17. Le voci che allocano di più (rapporto di 6011 s): `timer Security.lua:614` 61 MB in 225 chiamate, il messaggio ricevuto 52 MB in 1714 (circa 30 KB l'uno), `timer Timeline.lua:622` 34 MB, `timer Roster.lua:425` 26 MB, `timer Digest.lua:88` 23 MB, il Centro azioni 21 MB, `GUILD_ROSTER_UPDATE` 21 MB, `timer Progress.lua:223` 19,5 MB: circa 260 MB in 100 minuti, 43 KB al secondo.

**`timer Digest.lua:88`** (il riassunto all'accesso, `Data/Digest.lua`) è confermato per chiamata e smentito come crescita: 3,4–3,8 MB per chiamata (21,6 MB in 6 nel rapporto di prova, 28,0 MB in 8, 23,1 MB in 6), peggiore fra 54 e 65 ms; ma gira solo nei primi 150 secondi dopo un accesso vero (`RUN_DELAY`, `RUN_MAX`, `CATCH_UP`; dopo un `/reload` no) e manca del tutto negli accessi che erano `/reload`. Non cresce con la durata della sessione. Per M25.1 non conta, perché non è sincronizzazione; per M25.2 è una voce da passare all'esecutore a rate, insieme al campione della diagnostica e alla ricostruzione del roster.

**Raccomandazione per M25.1**, la correzione più piccola nel protocollo v1 (nessun messaggio nuovo, nessun campo nuovo):

1. **Spingere per ora, non per gruppo.** Quando il riassunto di chi riceve ha per un autore un'ora più vecchia, si spingono solo i record con un'ora più recente della sua (`theirs.t`), non tutto il gruppo. Un buco più vecchio lascia "stessa ora, impronta diversa" e passa al punto 2.
2. **Stessa ora, impronta diversa: il gruppo intero una volta sola.** È il caso di chi tiene lo stesso record più recente e differisce su uno più vecchio, quasi sempre un rifiuto e non un messaggio perso. La memoria delle spinte (#628) si lega alle due ore più recenti (`mine.t`, `theirs.t`), non alle impronte, e non scade dopo 6 ore: una spinta riparte solo quando una delle due parti ha un record più recente, cioè quando c'è qualcosa di nuovo da mandare. Lo stesso per le richieste di "stessa ora, impronta diversa" all'account dell'autore (`behindOn`).
3. **Contare per set.** `/accord debug` stampa i rifiuti per set (`Store.stats.bySet`, già raccolti) e, per i record ricevuti, quanti erano già tenuti, per set: la sessione dopo M25.1 dice quale record resta indietro senza indovinare.

Effetto atteso: un gruppo che non converge costa una spinta per coppia di ore, non una a ogni giro; una spinta normale manda i pochi record nuovi, non il gruppo. Da misurare nel simulatore con più semi (M25.1) e poi nella sessione del §11, dopo aver tolto il blocco del campione della diagnostica.

**Stato (M25.1, 2026-12-07): fatto**, con i tre punti qui sopra e il campione della diagnostica senza `UpdateAddOnMemoryUsage`. Precisazioni rispetto alla raccomandazione:

- "il gruppo intero una volta sola" è per record: la coppia di ore cambia a ogni nuovo record dell'autore, e nel simulatore il gruppo intero rimandato a ogni cambio era più di un terzo di ciò che restava; con "stessa ora, impronta diversa" vanno solo le versioni di record non ancora spinte a quel pari nella sessione;
- le due regole valgono anche per le spinte dopo un `DIGEST` e un `OHELLO` (che non avevano alcuna memoria); il rimando di NET-01 manda sempre il gruppo intero;
- una spinta si ricorda solo quando parte davvero, e un flusso interrotto da un'istanza si dimentica;
- nel simulatore, su 5 semi (`Tests/test_sync_repeats.lua`: 10 client per 2 ore, ognuno rifiuta qualche record degli altri): i record spinti per whisper scendono da 10.654 a 4122 (−61%), quelli già mandati a quel client da 8974 a 2040 (−77%) e, di questi, quelli rimandati dallo stesso mittente nella stessa sessione da 6724 a 1; i whisper da 5444 a 2863 (−47%, da 713 a 331 KB, −54%) e il traffico su `GUILD` da 441 a 357 KB; tutto ciò che un client accetta arriva come prima. Ciò che ancora si ripete viene da un altro ufficiale o da una nuova sessione, che non sanno che cosa era già stato spinto;
- **resta aperto**, per la sessione misurata: se il record rifiutato è il **più recente** di un autore, chi riceve resta "indietro per ora" e lo richiede con `REQ` a ogni `HELLO` di chi può consegnarlo (la risposta va su `GUILD` con il gruppo intero, frenata solo da `ANSWER_SERVED`). I contatori per set di `/accord debug` dicono se succede.

## 2. Principi

- **SYN-01** Chi trasporta un dato non è chi ne garantisce l'autenticità. Qualsiasi membro può trasportare; solo l'autore o un ufficiale può garantire.
- **SYN-02** Nessun client è un passaggio obbligato per i dati. Il Guild Master è un pari come gli altri.
- **SYN-03** Nessun lavoro di Accord occupa un fotogramma oltre il suo tetto, qualunque sia la quantità di dati.
- **SYN-04** Si sincronizza ciò che serve quando serve: poco sempre, il resto alla pagina che lo chiede, nulla dove il giocatore non deve essere disturbato.
- **SYN-05** Ogni scelta si misura: la stessa sessione, prima e dopo, con gli stessi contatori (§11).
- **SYN-06** Nessuna crittografia a chiave pubblica nella prima versione (§10).

## 3. Già fatto (dicembre 2026)

| PR | Che cosa |
|---|---|
| #623 | Invio a flusso dei record (4 messaggi al secondo, mai oltre 40 in coda); sezione Performance di `/accord debug`; protezione dal sovraccarico |
| #624 | Timer che su WoW Forever non si potevano annullare: la causa del gioco a 2 fps dopo l'accesso |
| #626 | Intervalli minimi per roster, Centro azioni e riepilogo all'accesso |
| #628, #629 | Spinta non ripetuta se non ha cambiato nulla; risposte a una richiesta in un solo flusso; roster ricostruito più di rado e con meno letture; una lettura condivisa del roster del gioco; listener lenti elencati per nome |
| #630 | Diagnostica su disco: campione dei contatori ogni 5 minuti, rapporto completo, memoria allocata per voce, raccolta della spazzatura misurata |
| M25.1 | Causa 3 del §1: spinte solo dei record più nuovi, mai ripetute per la stessa coppia di ore; rifiuti e record invariati per set in `/accord debug`; campione della diagnostica senza la memoria dell'addon (§1.1) |
| M25.2 | Esecutore con tetto per fotogramma (§8): ricezione, scrittura nello Store, riassunto di Sync, roster, Centro azioni, riepilogo all'accesso e ridisegno della pagina Banca a rate (sopra #640) |
| M25.4 | Manifest con impronte a 128 bit (SYN-10), calcolato a fette e tenuto in una tabella a parte (§4, "Stato (M25.4)") |
| M25.6 | Fornitore: silenzio di 15 s, tre tentativi poi attese crescenti, al più 2 richieste servite insieme, precedenza a chi ha più bisogno (§7, "Stato (M25.6)") |
| M25.5, seconda parte | Nessuna spinta non richiesta, nessun ufficiale designato: un fornitore per richiesta tra chi tiene la versione più nuova, `NACK`, solo ciò che manca (`h`, `f`); righe garantite salvate (§6, §7, "Stato (M25.5, seconda parte)") |
| Dopo M25.8 | `BHELLO`: se il client scelto per il `DIGEST` è un membro, risponde anche l'ufficiale designato, così chi non ha righe garantite trova un fornitore per i gruppi di un autore assente (§7) |
| M25.5, prima parte | Prefisso nuovo e versione 2, prefisso v1 letto solo nell'intestazione, segnale `UPGRADE`, copia al primo avvio, `/accord sync reset`; `MANIFEST`, righe garantite e area di attesa: un membro può trasportare (§4, §6, §9, "Stato (M25.5, prima parte)") |

Questi interventi riducono i sintomi. Non tolgono la causa 1 del §1.

## 4. Modello di fiducia: impronte garantite

Oggi il gioco autentica il **mittente** di ogni messaggio addon, e da lì viene tutta la fiducia: un record si accetta dall'autore (o da un suo alt, [NET-10](SPEC-02-network-protocol.md)) oppure da un ufficiale (NET-11). La v2 tiene la stessa fonte di fiducia e la sposta dal record alla sua impronta.

- **SYN-10 Manifest.** Per ogni autore e insieme un client tiene una riga: `autore, insieme, numero di record, tempo più recente, impronta`. L'impronta è SHA-256 dei record di quell'autore in quell'insieme (id, `rev`, tempo e contenuto in forma canonica), troncata a **128 bit**. I 24 bit di oggi bastano a notare una differenza, non a resistere a chi falsifica apposta.
- **SYN-11 Chi garantisce.** Una riga di manifest è **garantita** quando arriva, con il mittente autenticato dal gioco, da: l'autore; un personaggio dello stesso account dell'autore (elenco reciproco, NET-10); un ufficiale secondo il roster di chi riceve. Sono le stesse tre figure di oggi.
- **SYN-12 Chi trasporta.** I record di un autore si accettano da **qualsiasi membro** se, insieme a quelli già tenuti, danno un'impronta uguale a una riga garantita. Altrimenti si scartano senza scriverli e il mittente è contato tra i rifiuti ([SPEC-11 §6.3](SPEC-11-data-trust.md)).
- **SYN-13 Nessun privilegio nuovo.** Trasportare non dà il diritto di scrivere: le regole del proprietario di ogni insieme (chi può scrivere che cosa) restano quelle di [SPEC-02 §6](SPEC-02-network-protocol.md).
- **SYN-14 Ciò che non cambia.** Gli insiemi riservati agli ufficiali (NET-12, BANK-02, strumenti degli ufficiali, sicurezza, candidature) viaggiano solo tra ufficiali come oggi. Gli insiemi `firstHandOnly` non si ritrasmettono. Il co-play resta dell'osservatore (NET-13). Il canale degli ufficiali è stato misurato in M25.9 e resta così (SYN-70…SYN-72, §6).
- **SYN-15 Limite dichiarato.** Per accettare i dati di un autore assente serve che un ufficiale, o un alt dell'autore, sia online a garantire la riga. Manda pochi byte, non i dati. È il compromesso rispetto alle firme (§10).

Le quattro regole seguenti (proprietario, 2026-12-07, §12 punto 7) dicono **esattamente chi garantisce e come la garanzia arriva a chi riceve**, così che un client che inoltra non acquisti mai autorità. Precisano SYN-11 e SYN-12.

- **SYN-16 Chi garantisce e come arriva la garanzia.**
  - *Chi.* Solo: (a) l'**autore**; (b) un **personaggio dello stesso account** dell'autore, con l'elenco reciproco di NET-10; (c) un **ufficiale secondo il roster di chi riceve nel momento in cui usa la riga**. Una riga garantita da chi non è più ufficiale quando viene usata **decade**: non conta più, e i dati già scritti con essa restano dov'erano (si erano accettati mentre valeva).
  - *Come.* Una riga è garantita **solo se il mittente del messaggio, autenticato dal gioco, è il garante stesso**. Una riga inoltrata da chiunque altro non è mai garantita: è solo un **suggerimento** su dove chiedere i dati (SYN-40). **Trasportare non dà mai il potere di garantire.** Chi riceve registra con la riga chi l'ha garantita e in che veste (autore, alt, ufficiale), e il momento.
- **SYN-17 Niente passi indietro.** Per ogni autore e insieme chi riceve tiene la riga garantita **più recente** (prima il tempo più recente, poi il numero di record). Una riga garantita più vecchia non ne sostituisce una più nuova. Per poter far decadere la riga di un ufficiale (SYN-16) senza perdere quella dell'autore, si tengono al massimo **due righe** per autore e insieme: la più recente garantita dall'autore o da un suo alt e la più recente garantita da un ufficiale; vale la più recente delle due, e se quella dell'ufficiale decade resta l'altra.
- **SYN-18 Conflitti.** Se l'autore (o un suo alt) e un ufficiale garantiscono righe **diverse per lo stesso istante**, **vale quella dell'autore**. Quando due righe garantite non si accordano e nessuna è dell'autore (per esempio due ufficiali), chi riceve **non accetta record per quella riga** e chiede all'**account dell'autore**, se è online (`REQ2` all'autore o a un suo alt); i record già tenuti non si toccano.
- **SYN-19 Area di attesa.** I record trasportati da altri restano in un'**area di attesa separata, mai nello Store**, finché l'impronta calcolata su **tutti i record di quell'autore in quell'insieme** (quelli già tenuti più quelli in attesa, come sarebbero dopo la scrittura) non è uguale a una riga garantita valida. Se non lo è **entro 10 minuti** (valore proposto, da misurare in M25.5) dal primo record in attesa per quell'autore e insieme, i record in attesa si **scartano** e il **rifiuto si conta** ([SPEC-11 §6.3](SPEC-11-data-trust.md)): motivo `fingerprint` se l'impronta non coincide, `timeout` se nessuna riga garantita è arrivata; come `expired` e `roster` oggi, `timeout` non porta in quarantena chi trasportava, perché non è colpa sua (la tabella di SPEC-11 §6.3 si aggiorna in M25.5). L'area vive **solo in memoria** (un `/reload` la svuota) e ha un tetto di dimensione dentro il budget per mittente di §6.3. Nulla si scrive nello Store prima dell'ultimo controllo (SYN-31).

**Perché contano solo le righe garantite.** 128 bit impediscono collisioni praticabili, ma **non impediscono a un membro di inventare un contenuto e la sua impronta**: l'impronta di un contenuto falso è un'impronta valida come un'altra. Ciò che dà fiducia non è l'impronta, è **chi** l'ha garantita e **come** è arrivata (SYN-16): per questo una riga non garantita non è mai un'autorizzazione.

**Vincolo di costo (misura M25.S, §10).** SHA-256 in Lua costa circa **4,8 ms per KB** nel client reale. L'impronta non si ricalcola quindi mai su un insieme intero in un solo frame: si tiene **in modo incrementale per autore e insieme** (si ricalcola solo l'autore e l'insieme che sono cambiati), con il lavoro dato all'esecutore a fette sotto il tetto per frame (SYN-51/52). Da valutare in M25.4: una forma canonica più economica, oppure l'hash di ogni record in cache e poi combinato (per esempio sommando o concatenando gli hash dei record in ordine) invece di rifare l'hash dei contenuti.

Da verificare nella progettazione di dettaglio: gli insiemi con regole proprie (`immutable`, `admit`, `compare`, record che aspettano un altro record) hanno un'impronta che dipende da ciò che ogni client tiene. Per questi l'impronta va definita insieme alla regola, oppure restano con il modello di oggi. **Deciso in M25.4** (sotto).

**Stato (M25.4, 2026-12-08): fatto nel codice, non ancora usato in rete** (`Net/Manifest.lua`).

- **Impronta a due livelli.** Ogni record ha una *foglia*: SHA-256 di `AzAccord/leaf/1`, l'insieme e la **forma canonica** del record intero (quindi anche id, `author`, `rev` e tempo), troncata a 128 bit. La riga di un autore in un insieme è SHA-256 di `AzAccord/row/1`, l'insieme, l'autore, il numero di record e le foglie in ordine, troncata a 128 bit; la riga tiene anche il numero di record e il tempo più recente. Una modifica rifà solo la foglia del record cambiato e la sua riga: è l'hash dei record in cache e poi combinato che questo paragrafo proponeva. La concatenazione ordinata, e non una somma degli hash, perché una somma modulare a 128 bit si può falsificare con l'attacco del compleanno generalizzato (Wagner) su molti record.
- **Forma canonica.** Stringhe con la loro lunghezza; numeri con una sola scrittura (interi senza esponente, gli altri con 17 cifre); tabelle con le chiavi ordinate per tipo e poi **per byte**. Mai il confronto di stringhe di Lua 5.1 (`strcoll`), che dipende dalla lingua del client: un client coreano e uno inglese devono dare la stessa impronta. Lo stesso ordine per byte vale per le foglie di una riga. Un record arrivato attraverso il CBOR della rete dà la stessa foglia di quello dell'autore.
- **Quali insiemi** (la decisione sul paragrafo sopra):
  - *dentro*: gli insiemi che la sincronizzazione condivide con i membri e attivi su questo client;
  - *fuori, modello di oggi*: gli **strumenti degli ufficiali** (`officerTool`: viaggiano solo tra ufficiali, SYN-14, e ogni mittente è già un garante, quindi il manifest non aggiunge nulla; restano i riassunti `OHELLO` per gruppo); gli insiemi **di breve vita** (`volatile`: solo di prima mano, mai trasportati); un insieme con **`admit`** (oggi solo `secwatch`, che è anche uno strumento degli ufficiali: tiene solo alcune copie e ciò che tiene dipende da chi riceve, quindi un'impronta comune non esiste);
  - i record **riservati agli ufficiali** di un insieme condiviso (oggi le schede della banca lette da un ufficiale, `Store.IsRestricted`) hanno una riga a parte, nome dell'insieme più `!` (`bank!`): un membro e un ufficiale concordano su tutto ciò che entrambi possono tenere;
  - **`immutable`** (`likes`), **`compare`** (`bankreq`, `legacy`) e **`stamp`** (`ballots`) sono coperti così come sono: per ogni id ogni client tiene lo stesso record (un ordine totale), e la riga di un autore elenca i record la cui versione tenuta è sua. In M25.5 il controllo di SYN-19 confronta la riga garantita con la riga **come sarebbe dopo la scrittura**, cioè applicando le regole dell'insieme (`compare`, `transition`) ai record in attesa;
  - i record **che aspettano un altro record** (`wait`: un ordine, una risposta, un voto prima del loro record padre) non sono nello Store, quindi non sono nel manifest finché non vengono scritti. In M25.5 l'area di attesa di SYN-19 li tiene fino al record padre, con lo stesso tempo limite, e le richieste chiedono prima il padre;
  - un record che la **conservazione** toglie (`expires`, una cancellazione più vecchia di 60 giorni) è fuori, con la stessa regola di `Store:Prune`, così un client che ha già potato e uno che non l'ha ancora fatto concordano.
- **Dove.** Una tabella salvata a parte, `AzerothAccordSyncDB`, per gilda (le foglie con `rev` e tempo del loro record, e le righe), mai nello Store: un accesso non rifà l'hash di tutto lo Store, e un ritorno alla v1 trova lo Store com'era (SYN-61). Le gilde che l'account non conosce più si tolgono; la gilda della modalità demo resta solo in memoria. `Manifest:Invalidate` ricontrolla ogni record (le foglie ancora giuste si tengono), `Manifest:Recompute` dimentica tutto e ricalcola dai record: è la base del comando di recupero di SYN-64 (M25.5).
- **Aggiornamento.** Da `STORE_CHANGED` record per record; dopo una potatura, i membri usciti, un backup importato, la modalità demo o dati cancellati (`Sync:Invalidate`) ogni record si ricontrolla. Un record riscritto mentre se ne calcola l'hash si rifà.
- **A fette** (SYN-51, SYN-52). Tutto il lavoro è un lavoro dell'esecutore nella coda `check` (chiave `manifest`): un'unità è un record, un blocco di 64 byte di SHA-256 (`Hash.SHA256(msg, yield)` chiama `yield` dopo ogni blocco) o una riga. Un lavoro fa al più 10 ms di lavoro proprio e poi rimette il resto in fondo alla coda, così il primo calcolo di un archivio grande non tiene ferme le altre verifiche. La forma canonica di un record resta un'unità sola: il suo costo nel client reale non è misurato.
- **Costo.** Con il costo del client reale (M25.S: 0,3 ms per blocco, circa 4,8 ms per KB, simulato con un orologio finto: il `bit` dei test è aritmetica Lua, circa dieci volte più lento) 33 record per 126 KB di testo canonico sono circa 0,6 s di SHA-256 in circa 290 fotogrammi, nessun passo oltre il tetto di 2 ms di più di un blocco (il peggiore 2,1 ms). Un archivio di 1 MB costerebbe circa 5 s di lavoro, cioè circa 2.500 fotogrammi (circa 40 s a 60 fps), **solo la prima volta**: dopo si rifà solo ciò che cambia. Nel simulatore 4 client che tengono gli stessi record hanno lo stesso manifest, anche dopo un'uscita e un rientro (nessuna foglia rifatta) e dopo una nuova revisione (`Tests/test_manifest.lua`). **Non verificato nel client reale.**

**Stato (M25.5, prima parte, 2026-12-08): fatto nel codice** (`Net/Vouch.lua`, `Net/Store.lua`).

- **Garanzia** (SYN-11, SYN-16). Il messaggio `MANIFEST` porta righe `{ a, s, n, t, f }`; una riga è garantita solo se il mittente autenticato è l'autore, un suo alt (elenco reciproco) o un ufficiale del roster di chi riceve. Ogni altra riga è un **suggerimento** (al più 4 per autore e insieme, con chi l'ha mandata), mai un'autorizzazione. Una riga dell'insieme riservato agli ufficiali (`bank!`) non si usa: quei record non si trasportano.
- **Niente passi indietro e conflitti** (SYN-17, SYN-18). Per autore e insieme al più la riga più recente dell'account dell'autore e quella più recente di un ufficiale (prima l'ora, poi il numero di record); vale la più recente, e a parità d'ora quella dell'autore. La riga di un ufficiale decade quando, al momento dell'uso, nessuno di chi l'ha garantita è più ufficiale; due ufficiali che danno righe diverse per la stessa ora bloccano la riga finché l'account dell'autore non garantisce (gli si chiede quando è online) o arriva una riga più recente di un ufficiale. **Le righe garantite vivono in memoria**, come l'area di attesa: dopo un `/reload` servono di nuovo i garanti online (SYN-15).
- **Area di attesa** (SYN-12, SYN-19). Un record di un altro autore da un membro che non è ufficiale (`Store:Check` → `carry`, solo per gli insiemi con righe, non `firstHandOnly`, non riservati) aspetta in memoria, per autore e insieme. Con una riga valida, un lavoro dell'esecutore (coda `check`, a fette per blocco di SHA-256) calcola la riga **come dopo la scrittura**: i record tenuti dell'autore in quella riga più quelli in attesa che le regole dell'insieme farebbero vincere (`compare`, `transition`, `immutable`), con le foglie che il manifest ha già quando può. Se numero e impronta coincidono, i record si scrivono con `Store:Receive` con il **garante al posto del mittente** (`ctx.voucher`): ogni regola del proprietario vale ancora (SYN-13). Due copie della stessa versione con contenuti diversi: tiene l'ultima arrivata, così una copia giusta che arriva dopo si controlla ancora. Dopo **10 minuti** dal primo record di quell'autore e insieme si scarta e si conta: `fingerprint` se una riga valida c'era e non coincideva (conta per la quarantena di chi trasportava), `timeout` altrimenti (non conta). In attesa al più 500 record per mittente e 2000 in tutto. Senza una riga valida si chiede la riga (`MANIFEST` con `q`) all'account dell'autore se è online, altrimenti a un ufficiale, al più una volta al minuto per autore e insieme; risponde solo chi garantisce, dal proprio manifest.
- **Annuncio** (SYN-30). Dopo una scrittura locale dei propri record il client annuncia su `GUILD` le righe del proprio manifest per quegli insiemi (3–10 s dopo, quando il manifest è pronto).
- **Chi trasporta oggi.** Lo scambio è ancora quello del protocollo 1 (seconda parte di M25.5): un membro risponde a una richiesta di un insieme (`RequestSet`) con ciò che tiene, e `RequestSet` chiede a un membro quando nessun garante è online ma una riga garantita è nota. Nel simulatore (`Tests/test_sync_v2.lua`, 3 semi) un nuovo arrivato che ha perso i record di un autore li riceve da un membro, dopo che l'autore e l'ufficiale sono usciti, e li accetta con la riga che l'autore aveva annunciato.
- **Cento record trasportati** (SYN-52): con un costo per lettura dell'orologio, il controllo e la scrittura si dividono su molti fotogrammi, nessun passo del controllo oltre il tetto più un'unità.
- **Non verificato nel client reale.**

## 5. Tre livelli di sincronizzazione

| Livello | Insiemi | Quando |
|---|---|---|
| **Sempre** | presenza dei client, `accounts`, ciò che genera un avviso che deve arrivare (richieste alla banca, candidature, eventi di raid, raduni, annunci) | in background, entro 15–30 minuti dall'accesso |
| **A richiesta** | ricette, banca, missioni, manuale, build, sondaggi, statistiche e tutto il resto | quando il giocatore apre la pagina che li mostra, e solo quell'insieme |
| **Mai adesso** | tutto tranne i messaggi urgenti | in istanza, in volo, in un veicolo, in combattimento (navi e zeppelin no: il client non li segnala); riprende dopo, con un ritardo casuale |

- **SYN-20** La pausa in istanza è sempre attiva, senza interruttore (proprietario, 2026-12-04). Estesa a volo e trasporti **se il client li segnala in modo affidabile**: da verificare sul dump e nel gioco.
- **SYN-21** Una pagina che aspetta i suoi dati lo dice (stato di caricamento, [SPEC-09](SPEC-09-quality-release.md)) e mostra quelli che ha.
- **SYN-22** Un nuovo arrivato non riceve più l'archivio intero: riceve il livello "sempre" e poi ciò che apre.

Quali insiemi stanno in quale livello è una decisione del proprietario (§12).

**Stato di SYN-21 e SYN-22 (M25.7, 2026-12-09): fatto nel codice, da provare nel gioco** (`Net/Sync.lua`, `UI/Shell.lua`).

- **Il livello "sempre"** (`Sync.ALWAYS`): `accounts`, `bankreq`, `raidev`, `news`, `motd`, più `guildcfg` e `community`. Questi ultimi due sono una scelta di questo passo: sono gli interruttori della gilda che ogni modulo legge, non i dati di una pagina (**da confermare dal proprietario**). La presenza è il `HELLO` stesso; i raduni (`rally`) sono di breve vita ed escono subito; le candidature (`gapp`) sono un insieme degli ufficiali su `OHELLO`, che i livelli non toccano.
- **A richiesta.** Ogni altro insieme si sincronizza solo dopo che una pagina che lo mostra si è aperta nella sessione (`Sync:Want`, chiamato dallo Shell con la tabella `Shell.PAGE_SETS`), poi resta aggiornato fino alla fine della sessione. Il tipo di un gruppo (base, extra, manuale, ...) si ricava dal roster: per ogni membro la chiave di ogni tipo. I gruppi di autori fuori dal roster non si chiedono più.
- **Il formato.** Per i gruppi di cui si vuole solo una parte degli insiemi, `REQ` porta `ls` (gli insiemi, una volta) e `lh[i]` (per il gruppo i, l'ora più recente tenuta di ciascuno, nell'ordine di `ls`; −1 nessuno; −2 = gruppo intero). Chi risponde manda solo i record più nuovi di quegli insiemi, o `NACK` con `n` ("niente di più nuovo"), che vale come risposta: niente fornitore seguente, niente silenzio, nessuna ripetizione finché non si sente una versione più nuova. Una risposta per alcuni insiemi serve per un minuto una richiesta per gli stessi insiemi, come già quelle intere. La risposta di presenza a un nuovo arrivato elenca solo i gruppi in cui chi risponde ha record del livello "sempre" più nuovi. Manuale e kit delle build si chiedono solo dopo l'apertura della loro pagina, senza l'attesa `HB_REQ_AFTER`.
- **Lo stato di caricamento** (SYN-21). Mentre un gruppo dei tipi della pagina è da chiedere, o è stato chiesto da meno di 60 s e nulla ne è arrivato, la pagina mostra ciò che ha, la riga di stato dice "caricamento della pagina dalla gilda" e il pulsante di aggiornamento mostra la clessidra (resta cliccabile). Due testi nuovi nelle nove lingue.
- **Nel simulatore** (`Tests/test_sync_levels.lua`): un nuovo arrivato riceve gli `accounts` degli altri e nessun loro `contacts` finché il roster non si apre, poi i `contacts` entro un minuto; un fornitore senza nulla di nuovo lo dice e nessuno conta come silenzioso. Nei 50 client di `Tests/test_sync_sim.lua` (seme 42, lo stesso churn di M25.6) con i livelli: **l'ufficiale più carico 1072 B/min invece di 1874** (il punto aperto di M25.6), media 334 B/min invece di 397, stato stabile 79 B/min; il livello "sempre" di tutti converge dopo l'accesso di massa in 956 s (un record aspetta un ufficiale o il suo autore: nessuna riga garantita), 8,8 KB per accesso (limite di questa variante 10 KB: la finestra dura fino a quel record). Bozze precedenti del passo, su altri semi: 1152–1173 B/min.
- **Il punto aperto di M25.6.** Trovato in parte: con i livelli una risposta parziale segnata "filtrata" non serviva più gli altri (ogni nuovo arrivato riceveva la sua) e la risposta di presenza elencava tutti i gruppi diversi per i soli `contacts`, in più parti per whisper; corretti entrambi. Resta un'ipotesi non verificata per il carico degli ufficiali senza livelli: chi sente su `GUILD` la risposta di un membro tiene i record in attesa senza una riga garantita, resta indietro e chiede a un ufficiale (`chooseProvider` senza riga sceglie solo ufficiali).
- **Non verificato nel client reale.**

**Stato di SYN-20 (M25.3, 2026-12-08): fatto nel codice, da provare nel gioco.** Le regole sono in [SPEC-02 §4, punto 8](SPEC-02-network-protocol.md#4-synchronisation). La pausa in istanza non ha più l'interruttore. In combattimento nulla si scarta: Sync non manda nulla e riprende 3–15 s (a caso) dopo la fine. All'uscita da un'istanza, da un volo o da un veicolo riprende dopo 5–60 s.

Controllo del dump del client (`../WoW-Addons/docs/api.json`, versione 1.60.1, build 70170):

| Caso | Cosa dice il client | Esito |
|---|---|---|
| Volo (taxi) | `UnitOnTaxi("player")` (booleano, mai nil); eventi `PLAYER_CONTROL_LOST` e `PLAYER_CONTROL_GAINED` | **in pausa** |
| Veicolo | `UnitInVehicle("player")`; eventi `UNIT_ENTERED_VEHICLE` e `UNIT_EXITED_VEHICLE` | **in pausa** (nei contenuti di oggi di veicoli forse non ce ne sono) |
| Nave, zeppelin | nessuna funzione e nessun evento dice che il giocatore è su un trasporto | **fuori** |

Dedurre una nave dalla posizione che cambia a velocità zero non è affidabile e non si fa. Il dump dice solo che le funzioni esistono: che rispondano giusto nel gioco lo deve provare il proprietario.

## 6. Protocollo v2

Nessuna compatibilità con la v1 e nessun ritorno alla v1 quando un client v2 ne incontra uno v1 (proprietario, 2026-12-04: prima della `v1.0.0` si può rompere). **L'aggiornamento non si affida a un avviso**: la versione è esplicita, i messaggi incompatibili si rifiutano prima di leggerli, i dati locali non si toccano, c'è una fase di migrazione e una via di recupero per chi aggiorna tardi (SYN-33, SYN-34 e SYN-60…SYN-64 al §9).

| Messaggio | Canale | Contenuto |
|---|---|---|
| `HELLO2` | GUILD | versione, impronta dell'intero manifest del livello "sempre", capacità. Pochi byte: se è uguale a quella di chi ascolta non succede altro |
| `MANIFEST` | WHISPER, a richiesta | le righe del manifest per un livello o un insieme; solo quelle che chi chiede non ha già (per blocchi, come oggi il `BHELLO`) |
| `REQ2` | WHISPER | `autore, insieme, impronta attesa`: un insieme di un autore, non tutto l'autore |
| `REC2` | WHISPER | i record chiesti; chi riceve verifica l'impronta prima di scrivere (SYN-12) |
| `NACK2` | WHISPER | "non li ho più" o "sono occupato": chi chiede passa al fornitore seguente |
| `OFFICER…` | OFFICER | gli strumenti degli ufficiali, come oggi |
| `UPGRADE` | GUILD, sul **prefisso della v1** | solo intestazione, nessun dato: fa comparire a un client v1 l'avviso di protocollo più nuovo (SYN-34) |

- **SYN-30** Un cambiamento locale si annuncia con la sola riga di manifest su GUILD (pochi byte); i record li chiede chi ne ha bisogno. I messaggi urgenti (`ALERT`) restano immediati.
- **SYN-31** La sequenza di chi riceve: forma e dimensioni, mittente, impronta, revisioni, regole dell'insieme, scrittura, aggiornamento del proprio manifest. Nulla entra nello Store prima dell'ultimo controllo.
- **SYN-32** Una spinta non richiesta non esiste più: si annuncia e si aspetta la richiesta. È ciò che toglie i whisper del §1.
- **SYN-33 Versione esplicita, prefisso nuovo.** La v2 usa un **prefisso addon nuovo**, diverso da `AzAccord` (oggi `Codec.PREFIX`, 8 caratteri; il testo di ogni messaggio comincia con `<versione>|<tipo>|`), registrato con `C_ChatInfo.RegisterAddonMessagePrefix`: un client v1 non lo ascolta nemmeno. Il dump (`../WoW-Addons/docs/api.json`) descrive la funzione (argomento `cstring`, risultato `RegisterAddonMessagePrefixResult`) ma **non dà il limite di lunghezza**: il limite noto del client è di 16 byte, quindi il prefisso (per esempio `AzAccord2`, 9 byte) ne usa al massimo 16 e M25.5 controlla nel gioco il risultato della registrazione e che il limite di 255 byte per messaggio conti il prefisso (oggi `Transport.maxWire` lo sottrae già, per prudenza). Ogni messaggio v2 porta anche la **versione del protocollo** nell'intestazione in chiaro (`2|…`): chi riceve legge **solo** l'intestazione e scarta **prima di qualsiasi decodifica in dati o scrittura** un messaggio con versione diversa da quella che parla, con tipo sconosciuto o con forma sbagliata, e lo conta (motivo `version`, `type`, `shape`).
- **SYN-34 Segnale ai client v1.** Poiché un client v1 non sente il prefisso nuovo, non vedrebbe mai l'avviso "esiste un protocollo più nuovo" (`PROTOCOL_NEWER`, `UPDATE_NOTE_PROTOCOL`: oggi scatta quando sul prefisso `AzAccord` arriva un messaggio con versione maggiore di 1 e **c'è già nel codice**, `Net/Codec.lua` e `Net/Transport.lua`). Un client v2 manda quindi, **sul prefisso della v1**, in GUILD, un messaggio `2|UPGRADE|` di sola intestazione (nessun dato, un client v1 lo rifiuta come "newer" prima di decodificarlo) all'accesso e poi ogni 30 minuti al massimo. È un'informazione, **non un passaggio da cui dipende la sicurezza**: non cambia ciò che un client v1 accetta (nulla, SYN-60).

**Stato (M25.5, prima parte, 2026-12-08).** Fatti: il prefisso `AzAccord2` (9 byte) con `2|` in ogni messaggio; lo scarto dopo la sola intestazione con i motivi `version`, `newer`, `type`, `shape`; il prefisso `AzAccord` letto solo nell'intestazione (SYN-60, SYN-62), il segnale `2|UPGRADE|` (SYN-34: dopo l'accesso, poi solo dopo aver sentito un client v1, al più ogni 30 minuti; mai salvato nella coda di fine sessione); il messaggio `MANIFEST`. Restano alla **seconda parte**: `HELLO2`, `REQ2`, `REC2`, `NACK2` al posto di `HELLO`, `BHELLO`, `DIGEST`, `REQ` e `REC` per gli insiemi condivisi, la fine delle spinte non richieste e dell'ufficiale designato (SYN-32), e la misura del traffico del §11 nel simulatore. **Da controllare nel gioco:** che `C_ChatInfo.RegisterAddonMessagePrefix("AzAccord2")` riesca (il dump non dà il limite di lunghezza; il prefisso è di 9 byte) e che un client v1 mostri l'avviso al segnale.

**Stato (M25.5, seconda parte, 2026-12-08): fatto nel codice** (`Net/Sync.lua`).

- **I nomi.** I messaggi tengono i nomi di oggi: il "2" di `HELLO2`, `REQ2`, `REC2` e `NACK2` è la versione nell'intestazione (`2|HELLO|`, `2|NACK|`), che un client v1 non legge mai (SYN-60). Così i 34 file di test che li leggono restano validi.
- **Nessuna spinta** (SYN-32). Chi sente un `HELLO` (o un `DIGEST`) ed è più avanti non manda nulla. Solo la risposta di presenza al **primo** `HELLO` di una sessione porta in `d` le voci di riepilogo (11 byte l'una, nessun dato) dei gruppi in cui si è più avanti: i gruppi del proprio account sempre, quelli degli altri solo dal client e dai due ufficiali scelti con un hash del nuovo arrivato (`HI_REPLIERS` = 1, `OFFICER_REPLIERS` = 2: così chi non ha righe garantite conosce subito ufficiali che tengono quei gruppi, e le sue richieste si dividono fra loro; l'hash di `Hash.Fast` si mescola come in `Sync.BlockOf`, `Sync.Rank`: da solo ordinava quasi uguale i GUID di un reame e un client veniva scelto da quasi tutti); chi non ha nulla e non è scelto tace (salvo chi prende gli avvistamenti dei rari, SPEC-19 §3.3). Restano come prima: gli `OHELLO` tra ufficiali (SYN-14) e il rimando delle proprie versioni di NET-01.
- **Un fornitore** (SYN-40, SYN-41). Chi sente un `HELLO`, un `DIGEST` o una risposta di presenza ricorda chi tiene quale versione di ogni gruppo (`holders`, al più 12 per gruppo). Ciò che gli manca lo chiede dopo 1–5 s, per ogni gruppo **a uno solo** tra i presenti che tengono la versione più nuova: l'account dell'autore prima; poi, se tiene una riga garantita almeno così recente per quell'autore (`Vouch:KeyTime`), un qualsiasi membro scelto con un hash di sé, del gruppo e del membro; senza una riga, un ufficiale che tenga quella versione (i suoi record non chiedono righe), altrimenti **nessuno per ora**: la copia di un membro non si potrebbe controllare (il limite di SYN-15), e il gruppo si chiede di nuovo quando si sente l'autore o un tale ufficiale. Il `DIGEST` di un `BHELLO` lo manda un client scelto per hash tra tutti; quando quello scelto è un membro, risponde anche l'ufficiale designato per chi lo ha mandato (NET-04): senza righe garantite il nuovo arrivato non potrebbe prendere la copia di un membro di un autore assente, e senza quel `DIGEST` non conoscerebbe nessun ufficiale che la tiene (correzione dopo M25.8, `Tests/test_addons_census.lua`). Una richiesta di un insieme (`RequestSet`) va all'account dell'autore, poi, con una riga garantita, a chiunque per hash, altrimenti agli ufficiali.
- **Solo ciò che manca.** `REQ` porta `w` (l'ora più recente attesa), `h` (l'ora più recente tenuta; −1 = il gruppo intero) e, per "stessa ora, impronta diversa", `f` = le impronte delle righe del proprio manifest per quell'autore: chi risponde manda solo i record più nuovi di `h` e, per un gruppo intero, solo gli insiemi la cui riga differisce. La risposta va su `GUILD` (una sola per tutti quelli che aspettano, NET-04) e non si ripete entro 60 s se l'ultima conteneva già quei record. La stessa coppia di versioni (la più nuova nota, quella tenuta) si chiede una volta sola, e di nuovo dopo 10 minuti (`REQ_AGAIN`) solo se nel frattempo non è arrivato nessun record di quel gruppo (una risposta persa; se i record sono arrivati e il gruppo resta diverso, li ha rifiutati chi chiede, e non si chiede più); lo stesso per "stessa ora, impronta diversa": un record che chi chiede rifiuta non torna a ogni `HELLO` (la causa 3 del §1, nella v2).
- **`NACK`** (SYN-42). Chi non tiene più il gruppo alla versione `w` risponde `NACK` con le chiavi; chi chiedeva prova il fornitore seguente, al più 3 per gruppo in 10 minuti, poi aspetta il prossimo riepilogo. Già qui un `NACK` "occupato" (SYN-43, nella forma più semplice): chi ha 10 o più messaggi in coda d'invio (`BUSY_QUEUE`) risponde `NACK` e non si propone ai nuovi arrivati, così serve il fornitore seguente (il kit delle build, tenuto da un solo ufficiale, lo faceva passare sopra il tetto di 3072 B/min di SPEC-10 Q115). Il silenzio di 15 s, il limite di N richieste alla volta e la precedenza a chi ha più bisogno sono di M25.6 (§7, "Stato (M25.6)").
- **Righe garantite salvate** (decisione di questo passo, su SYN-15 e SYN-64). Le righe garantite si tengono in `AzerothAccordSyncDB` con il manifest (al più 4000 per gilda, le più vecchie se ne vanno), con chi le ha garantite, in che veste e quando (ora del server). SYN-16 si controlla **all'uso**: la riga di un ufficiale conta solo finché uno dei suoi garanti è ufficiale nel roster di adesso, quindi salvarle non ridà autorità; servono a controllare un record trasportato quando nessun garante è online, come chiede SYN-15, e alla scelta del fornitore. `/accord sync reset` le dimentica (SYN-64). Suggerimenti e area di attesa restano in memoria.
- **Un record garantito che aspetta** un altro record (`wait`) si riprova come mandato dal suo garante (`ctx.voucher`, con il suo nome), mai da chi lo ha trasportato.
- **Nel simulatore** (`Tests/test_sync_repeats.lua`, 5 semi, 10 client con 3 ufficiali, 2 ore di scritture, uscite e rientri, poi 40 minuti tutti online; il client 1 è il Guild Master): rispetto allo stesso test con lo scambio della prima parte, il Guild Master manda **96 whisper invece di 556 (−83%)** e **110 `REC` invece di 637 (−83%)**; tutti i client insieme 1101 whisper invece di 2890 e 356 KB su `GUILD` invece di 415; nessun record mancante su nessun seme. Per seme i whisper scendono dell'80–85% e i `REC` del 66–90% (un seme su cinque a −66%): l'obiettivo vale sulla somma dei semi, come il §11 misura una serata intera. Le richieste vanno per il 97% all'account dell'autore (in quella prova gli autori sono quasi sempre online), il resto a ufficiali (2%) e membri (1%). Nei 50 client di SPEC-09 §2 (uscite, rientri e lockdown ogni 30 s, 1% di perdite) il churn costa 392 B/min per client in media (budget 500) e 1,6 KB/min al più (tetto 2 KB); dopo l'accesso di massa tutti si allineano in 655 s, 4,0 KB per accesso. Le righe proprie si annunciano non prima di 5 minuti dall'accesso e al più ogni 10 minuti (raccolte insieme), così l'accesso non pesa di più (SPEC-02 §4: un accesso tardivo con una lista di 400 ricette costa 6,1 KB a tutta la gilda). A parità d'ora con digest diversi vale la versione dell'account dell'autore, o la più diffusa; le righe si chiedono solo da chi ha chiesto i record a un membro, raccolte in un messaggio per garante ogni secondo; una copia che non coincide non fa chiedere altro (aspetta il suo tempo, poi il gruppo va all'autore o a un ufficiale). **Non verificato nel client reale**: la misura che conta è la sessione del §11 (M25.8).

### Il canale degli ufficiali (M25.9, 2026-12-09): misurato, lasciato com'è

M25.5–M25.7 hanno portato la sincronizzazione dei membri al modello v2; il canale degli ufficiali è rimasto quello di SYN-14: ogni `OHELLO` porta i riepiloghi per gruppo `s` (le schede della banca riservate, `bank!`), `m` (`timeline`, `absence`, `onotes`, `trials`, `ocfg`), `sc` (`secwatch`, `seclabel`) e `ap` (`gapp`, `gblock`), e l'ufficiale designato per chi lo manda gli spinge per WHISPER i record dei gruppi in cui è più avanti, anche a "stessa ora, impronta diversa". È la causa 3 del §1 rimasta su questo canale. Prima di costruire righe di manifest, `OMANIFEST` e richieste fra ufficiali, M25.9 ha misurato quanto pesa.

**Misura** (simulatore, `Sim:watchChannels`: i byte di ogni client per classe di canale, `GUILD`, `OFFICER`, i whisper con record degli ufficiali o del loro scambio, gli altri whisper).

| Prova | Ufficiale più carico | Canale degli ufficiali (`OFFICER` + whisper degli ufficiali) |
|---|---|---|
| `Tests/test_sync_sim.lua`, 50 client con i livelli, seme 42, 45 minuti di ricambio | 1072 B/min (invariato) | **4 B/min (0,3%)**: solo gli `OHELLO`; GUILD 759, altri whisper 309. Senza i livelli: 1874 B/min, canale 4 B/min (0,2%) |
| `Tests/test_sync_repeats.lua`, nuovo caso: 10 client di cui 4 ufficiali che scrivono note e assenze e osservano la gilda (sicurezza accesa), uscite e rientri per 2 ore, poi 40 minuti tutti online; 5 semi | 74–90 B/min | **37–52 B/min** (`OFFICER` 18–25, whisper 14–30); in media per ufficiale 27 su 62 B/min |

Nei 5 semi gli ufficiali hanno ricevuto per WHISPER 139 record degli ufficiali, 48 dei quali già tenuti a quella versione o più nuova: lo spreco della causa 3 è di circa 10 record per ufficiale in 2 ore e 40 minuti, perché la memoria delle spinte di M25.1 (§1.1) vale anche qui. Togliendo **tutti** i whisper degli ufficiali (il massimo che il modello v2 potrebbe togliere: gli `OHELLO` e i `REC` su `OFFICER` dei cambiamenti locali restano) l'ufficiale più carico risparmierebbe al più 30 B/min, meno del 3% dei suoi 1072.

- **SYN-70 Il canale degli ufficiali resta su SYN-14.** Riepiloghi `OHELLO` per gruppo, spinte dell'ufficiale designato con la memoria di M25.1, record solo fra ufficiali (su `OFFICER` una volta provato, altrimenti per whisper). Il modello v2 (righe, richieste con `h`/`f`, nessuna spinta, un fornitore fra gli ufficiali online) costerebbe un secondo scambio da tenere e provare per un guadagno sotto il rumore di un seme. La questione si riapre se una misura mostra il canale degli ufficiali sopra **100 B/min** per un ufficiale (il caso nuovo di `Tests/test_sync_repeats.lua` lo controlla) o sopra il 10% del traffico dell'ufficiale più carico nella sessione misurata del §11.
- **SYN-71 `secwatch` resta sul modello di oggi.** Con `admit` (SEC-24) ogni ufficiale tiene copie diverse, quindi un'impronta comune non esiste; le impronte "già viste" (chi riceve ricorda le foglie giudicate, tenute o no, e le esclude dalle richieste) servirebbero solo dentro lo scambio di SYN-70, che non si fa. Le settimane in corso escono al più una volta l'ora (§6.2 di SPEC-26) e la prova del canale le comprende.
- **SYN-72 Fuori di proposito.** Gli insiemi di breve vita di prima mano (`groups`, `rally`): GRP-02 vieta di ritrasmetterli, sono piccoli e scadono. I record che aspettano un altro record (`wait`: ordini, bacheca, aste, votazioni, tombola, Babbo Natale segreto, stagione, catalogo delle ricette): una volta scritti sono già nel manifest, e le richieste chiedono già prima il record padre (§4).

## 7. Scelta del fornitore

- **SYN-40** Chi ha bisogno di `autore / insieme / impronta` sa dai manifest sentiti quali client li tengono. Ne sceglie uno, non tutti.
- **SYN-41** Ordine di preferenza: l'autore o un suo alt se online; poi un client scelto con un hash di (chi chiede, impronta), così richieste diverse si distribuiscono su client diversi senza coordinarsi.
- **SYN-42** Un `NACK2` o 15 secondi di silenzio: il fornitore seguente. Tre tentativi, poi un'attesa crescente. Si smette appena i record arrivano da chiunque.
- **SYN-43** Un client serve al massimo N richieste alla volta e risponde `NACK2` alle altre. N è da misurare; il punto di partenza è 2.
- **SYN-44** La precedenza va a chi ha più bisogno, non al grado. I dati del §1 dicono che gli ufficiali sono quelli che **inviano** di più, non quelli più indietro.

**Stato (M25.6, 2026-12-09): fatto nel codice** (`Net/Sync.lua`). La scelta dell'autore o di un alt, poi dell'hash, e il `NACK` erano già della seconda parte di M25.5; qui si aggiunge il resto.

- **Silenzio** (SYN-42). Dopo ogni richiesta parte un controllo a `REQ_SILENCE` = 15 s: un gruppo ancora in attesa, di cui non è arrivato nessun record e da cui il fornitore non ha mandato **nessun** `REC` (un fornitore che sta mandando altro è vivo), passa al fornitore seguente come per un `NACK`. Un `NACK` tardivo di un fornitore già lasciato per silenzio non conta contro quello chiesto ora.
- **Tre tentativi, poi attese crescenti** (SYN-42). Al terzo fornitore fallito il gruppo aspetta `REQ_BACKOFF` = 300, 600, 900 s (l'ultima si ripete) e poi ricomincia un giro con tutti i fornitori di nuovo aperti. Prima aspettava il riepilogo seguente. Appena arriva un record del gruppo, da chiunque, i tentativi e l'attesa finiscono.
- **Limite di servizio** (SYN-43). Un client serve al più `SERVE_MAX` = 2 richieste alla volta. Un posto è preso dall'inizio della risposta fino alla fine del suo flusso di record, o, per una risposta breve, per il tempo dei suoi messaggi su `GUILD` (al più 20 s). Le richieste di un solo insieme (una pagina che serve subito) non ne sono toccate, né chi ha già un posto. Chi trova i posti presi aspetta fino a `SERVE_WAIT` = 8 s (meno dei 15 s di silenzio), al più 3 in attesa; passato il tempo, o se ne arriva uno che ha bisogno di più, riceve `NACK` e il suo cliente passa al fornitore seguente.
- **Precedenza** (SYN-44). Quando un posto si libera va a chi ha **più bisogno**: il numero di record da mandare (la richiesta dice cosa ha con `h` e `f`), e a parità il più vecchio. Il grado di chi chiede non entra: un ufficiale che chiede poco aspetta dopo un membro che chiede molto. Il valore di N (2) è il punto di partenza; si misura con `/accord debug` (riga "sync v2 limits") e con la sessione di M25.8.
- **Nel simulatore** (`Tests/test_sync_providers.lua`: 8 client in linea con i dati e 4 nuovi arrivati dopo 14 minuti, due semi): con tutti gli autori in linea il più carico serve 4–5 richieste contro una media di 2,6–3,6; con quattro autori fuori, 5 e 4 contro 2,8 e 3,5; nessuno oltre il doppio della media, e i nuovi arrivati non mancano nulla. - **Costo noto per gli ufficiali: da dichiarare.** Nei 50 client di SPEC-09 §2 (seme 42, uscite, rientri e lockdown per 45 minuti) il client **più carico** della prova, un ufficiale, passa da **1554 B/min su `main` a 1874 B/min con questo passo (+20%)**, sotto il tetto di 2 KB; la media resta 397 B/min per client (budget 500) contro 392. Nel §11 (5 semi di `Tests/test_sync_repeats.lua`) il Guild Master manda 87 whisper invece di 96 e **118 `REC` invece di 110 (+7%)**.
- **Cosa si sa e cosa no della causa.** Si sa: con la prima scelta delle attese (30, 60, 120, 300, 600 s) il client più carico arrivava a 2152–2834 B/min, oltre il tetto (in un caso 645 `REC` mandati su `GUILD` contro i 350 di `main`, 58 risposte contro 38), anche con il limite di servizio disattivato o il timer di silenzio spento: non sono loro. Con le attese di 300, 600 e 900 s l'effetto scende a 1874 B/min. Nella prova con 645 `REC` i contatori nuovi dell'ufficiale (silenzi, posti pieni, `NACK`) erano tutti a zero: a chiedergli di più erano altri client, in parte per i 50 silenzi su 382 richieste (13%) che fanno passare la richiesta a un altro fornitore, che risponde di nuovo su `GUILD`. **Non si sa la causa precisa**: il numero cambia molto da una prova all'altra (basta un cambiamento qualsiasi per spostare chi è il più carico), quindi 1874 è una misura, non una garanzia. **Punto aperto per M25.7**: trovare perché le richieste dopo un silenzio o un `NACK` si concentrano sugli ufficiali, e misurare su più semi (il test dei 50 client ne ha uno solo). Il traffico degli ufficiali va guardato anche nella sessione misurata di M25.8.
- **Non verificato nel client reale.**

## 8. Lavoro a rate

- **SYN-50** Tre code separate: messaggi ricevuti, verifica delle impronte, scrittura nello Store e avviso ai moduli.
- **SYN-51** Un solo esecutore per tutte, con un tetto di tempo per fotogramma: 2 ms fuori dal combattimento come punto di partenza, 0 in combattimento e in istanza. Il valore si regola con la diagnostica.
- **SYN-52** Ogni unità di lavoro deve stare sotto il tetto da sola: un `REC2` di cento record si scrive a gruppi, e gli eventi `STORE_CHANGED` si emettono a gruppi. Controllare il tetto dopo un lavoro da 30 ms non serve.
- **SYN-53** La ricostruzione del roster, il riepilogo e il Centro azioni passano dallo stesso esecutore.
- **SYN-54** La protezione dal sovraccarico (#623) resta come ultima difesa.

**Stato (M25.2, 2026-12-08): fatto nel codice, da misurare nel gioco** (`Core/Executor.lua`).

- **Le tre code** (SYN-50): `write` (i record scritti nello Store e gli avvisi ai moduli: la ricostruzione del roster, il Centro azioni, il riepilogo all'accesso, la pagina Banca ridisegnata dopo un cambiamento dei dati), `check` (il confronto dei riassunti `HELLO`, `BHELLO`, `OHELLO`, `DIGEST` e la lettura del riassunto prima di un `HELLO` mandato; le impronte del manifest di M25.4, §4), `receive` (le richieste `REQ`). Si svuotano in quest'ordine, ognuna nell'ordine di arrivo.
- **Il tetto** (SYN-51): 2 ms di lavoro per fotogramma fuori dal combattimento, 0 in combattimento; in istanza, mentre la sincronizzazione vi è in pausa (SPEC-02 §4.8, sempre attiva da M25.3; in volo e in un veicolo il tetto resta quello normale), girano solo i lavori che il raid vi serve (i `REC` che vi si scrivono), con il tetto normale. Un lavoro gira subito, nel fotogramma in cui arriva, finché nulla aspetta e il fotogramma ha ancora posto; altrimenti aspetta i fotogrammi dopo. Mentre nulla di ciò che aspetta può girare (in combattimento, in istanza, Accord in pausa) l'esecutore non controlla a ogni fotogramma ma ogni 0,5 s; anche il riepilogo all'accesso e il Centro azioni aspettano quindi la fine del combattimento. `/accord debug cap <ms>` cambia il tetto per la sessione (da 0,5 a 16 ms) e la sezione *Executor* di `/accord debug` dice lavori, attese, picchi delle code e il passo peggiore.
- **Le unità** (SYN-52): un lavoro è una coroutine che chiama `yield()` fra le sue unità, e `yield()` rimanda il resto al fotogramma dopo solo quando il tetto è raggiunto. Le unità: un record ricevuto, un ascoltatore di `STORE_CHANGED`, `ROSTER_UPDATED` e `ACTIONS_CHANGED` (`Bus:EmitPaced`), una riga del roster, un fornitore del Centro azioni, un record e un gruppo del riassunto di Sync, un oggetto o una voce del registro della pagina Banca. `yield()` non si chiama mai dentro un `pcall` del lavoro (Lua 5.1 non lo permette): una funzione che può fermarsi riceve `yield` come argomento, gli altri chiamanti non lo passano. Un cambiamento di gilda ferma ciò che resta; il riassunto di Sync letto a rate si tiene solo se nulla è cambiato nel frattempo.
- **Roster** (SYN-53): una generazione conta i cambiamenti; uno arrivato durante la ricostruzione lascia la lista vecchia (`IsStale`) e non si perde, e la ricostruzione di un lettore finita prima vince su una più lenta.
- **Limiti** (SYN-54): 300 lavori per coda; i messaggi di Sync in attesa fino a `DEFER_MAX` (300), di ogni riassunto solo l'ultimo del mittente, il resto lasciato fuori e contato. L'esecutore non fa nulla mentre la protezione #623 ha messo Accord in pausa.
- **La pagina Banca** (sessione dopo M25.1, `UI/Bank.lua:512`: peggiore 113 ms, circa 9 MB): il percorso pesante era la fusione dei registri della banca (`BankLog:Entries`), rifatta per intero, a coppie, a ogni chiamata della pagina, dei suggerimenti della posta per ogni richiesta, degli obiettivi e del riepilogo; la correzione #640 la fa in un passaggio e la tiene finché i record dei registri cambiano. Sopra di essa, qui: il ridisegno dopo un cambiamento dei dati è un lavoro dell'esecutore, con le righe della modalità (*Requests*, registro) lette a rate prima; le righe del registro fanno i loro testi alla prima lettura (un oggetto che la pagina non mostra non si chiede più al gioco); la pagina *Requests* non ordina due volte. Nei test offline (registri di 10 membri, 9 schede, 4869 voci), con le due modifiche, il ridisegno del registro scende da 1,3–1,5 s e 28 MB a 25–100 ms e 3,4 MB. L'ordinamento della tabella resta un'unità sola: con migliaia di voci supera ancora il tetto.
- **Nel simulatore** (`Tests/test_executor.lua`): con un costo fisso per unità (un orologio finto), un `REC` di 100 record si scrive in 19 fotogrammi, al massimo 6 record per fotogramma; sull'orologio reale (3 semi, un Guild Master che accede con 7 compagni che hanno scritto i loro record) 389 passi, 17 oltre il tetto di 2 ms, nessuno oltre 16 ms, il peggiore 14 ms. L'orologio della macchina di prova è un orologio da parete: con la macchina al 100% (il gioco e altre prove in corso) un giro aveva dato 9 passi su 432 oltre 16 ms, non ripetuti dopo. La misura che conta resta la sessione del §11.
- **Fuori da questo passo:** la decodifica di un messaggio in `Transport` resta nel fotogramma in cui arriva; il `HELLO` chiesto a mano (pulsante di aggiornamento), gli eventi all'accesso (`SKILL_LINES_CHANGED`, `GUILD_CHANGED`) e i timer di `Security.lua`, `Timeline.lua` e `Progress.lua` (§1.1) non passano ancora dall'esecutore; la memoria allocata per voce non cambia. #618 è affrontata (il lavoro di Accord in un fotogramma ha un tetto) e resta aperta fino alla sessione misurata.

## 9. Migrazione

- I dati salvati restano come sono: nessun record va riscritto o rifirmato. Al primo avvio con la v2 ogni client calcola il proprio manifest dai record che tiene.
- Lo Store resta `insieme → id → record`. Si aggiunge il manifest, ricalcolabile in ogni momento, **in una tabella a parte** (come `AzerothAccordDiagDB`; da M25.4 `AzerothAccordSyncDB`, §4): un ritorno alla v1 trova lo Store com'era.
- La v2 esce come una versione sola, da installare in tutta la gilda: finché convivono v1 e v2 i due gruppi non si scambiano dati. Va scritto nelle note di rilascio.

L'avviso nelle note di rilascio **non basta** (proprietario, 2026-12-07, §12 punto 7). Le regole seguenti rendono l'aggiornamento sicuro anche per chi non lo legge:

- **SYN-60 Versione esplicita e messaggi incompatibili rifiutati.** Prefisso nuovo, versione in ogni messaggio, scarto prima di ogni decodifica o scrittura: SYN-33. Un client v1 e uno v2 non si scambiano nulla; un client v2 non risponde mai a un messaggio v1 e non ne scrive il contenuto.
- **SYN-61 Nessun danno ai dati locali.**
  - Lo Store non si riscrive (sopra) e l'area di attesa e il manifest sono fuori dallo Store.
  - Al **primo avvio con la v2**, prima di cambiare qualsiasi cosa, il client fa **una copia di sicurezza automatica** con il backup personale di M7.5 ([SPEC-11 §4](SPEC-11-data-trust.md), `Data/Backup.lua`, `Backup:Export()`): il testo si tiene nelle variabili salvate dell'account in un solo posto (sostituito solo da un altro primo avvio di una versione maggiore) e **non si manda mai**. Il backup di M7.5 contiene solo i dati **propri** del giocatore (non i record degli altri, che la sincronizzazione riporta): è il limite della copia, ed è sufficiente perché ciò che il giocatore non può riavere altrove è proprio questo. Se il testo supera il limite di dimensione delle variabili salvate, il client lo dice e rimanda al backup manuale (la scheda Backup delle Impostazioni, SPEC-11 §4.3); non blocca l'avvio.
  - Il manifest si può **ricalcolare in ogni momento** dai record (SYN-63).
- **SYN-62 Fase di migrazione.** Un client v2 riconosce chi parla ancora la v1 **sentendo il prefisso della v1** (di cui, dopo l'aggiornamento, legge solo il mittente e l'intestazione in chiaro, mai il contenuto, SYN-60): ne tiene l'elenco in memoria, con l'ultimo momento in cui li ha sentiti, e **non manda nulla a quei client**. Gli **ufficiali** vedono un avviso "N membri usano ancora la versione vecchia" **con i nomi**, finché ce ne sono (un avviso come gli altri degli ufficiali, senza nuovi interruttori, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md); testi nelle nove lingue, M25.8). I client v1 vedono già l'avviso "esiste un protocollo più nuovo" (SYN-34, `UPDATE_NOTE_PROTOCOL`), perché un client v2 manda loro il segnale di sola intestazione sul prefisso della v1.
- **SYN-63 Chi aggiorna tardi.** Un client che aggiorna giorni dopo **tiene tutti i suoi dati**, calcola il proprio manifest dal proprio Store e si allinea come ogni altro (livello "sempre" al primo `HELLO2`, il resto a richiesta, §5): nessun passaggio speciale. Le modifiche fatte mentre era ancora alla v1 (i suoi record, cambiati con la v1) si annunciano con le righe del suo manifest come ogni cambiamento locale (SYN-30); i record degli altri che teneva e che nel frattempo sono cambiati si sostituiscono con quelli garantiti, con le regole di revisione di sempre.
- **SYN-64 Recupero.** Un comando (nome proposto: `/accord sync reset`) **azzera solo lo stato di sincronizzazione**, cioè manifest, righe garantite, area di attesa e stato dei fornitori (contatori di attesa, elenco dei client v1), e **lo ricalcola** dai record con l'esecutore a fette (SYN-51). **Non cancella nessun dato**: né lo Store, né le impostazioni, né la coda in uscita, né i dati personali. Dice cosa ha fatto e quanti insiemi ha ricalcolato. Serve a chi ha un manifest fuori sincrono e a chi vuole ripartire senza reinstallare.

**Stato (M25.5, prima parte, 2026-12-08): fatto nel codice** (`Net/Upgrade.lua`).

- **SYN-61.** Al primo avvio con il protocollo 2, prima che la sincronizzazione cambi qualcosa (il modulo parte all'accesso prima del manifest e di Sync), `Backup:Export` si tiene in `AzerothAccordDB.syncBackup` = `{ proto, at, addon, text, length }`, una sola copia, rifatta solo al primo avvio di un protocollo più alto; mai mandata, mai stampata (contiene il token dell'account). Se non si può fare (testo troppo grande, errore) si tiene il motivo e una riga in chat rimanda alla scheda Backup; un account senza dati propri (senza token) non ha nulla da copiare. Lo Store non si tocca.
- **SYN-62.** L'elenco dei client v1 è `Transport:V1Peers()` (nomi e ultima volta, in memoria). **M25.8 (2026-12-09):** agli ufficiali una riga del Centro azioni "N membri usano ancora la versione vecchia di Accord" con i nomi (sei, poi "e altri N") finché ce ne sono, e un avviso del modulo *Ufficiali* circa un minuto dopo i primi sentiti, aggiornato (non ripetuto) quando se ne sentono altri (`Upgrade:OldClients`, `Upgrade:ActionRows`, `Upgrade:OldNotice`); ai membri nulla; nessun interruttore nuovo. Da verificare nel gioco ([checklist M25](../checklists/M25.md)).
- **SYN-64.** `/accord sync reset` (`/accord sync` da solo spiega): `Manifest:Recompute` (a fette), righe garantite, suggerimenti e area di attesa, elenco dei client v1, memoria di Sync (richieste, spinte, risposte, riassunto); dice quanti insiemi ricalcola e quanti record in attesa ha scartato. Mai lo Store, le impostazioni, la coda in uscita, i dati personali. In istanza o in combattimento il ricalcolo aspetta come ogni lavoro dell'esecutore.
- **Prova:** `Tests/test_sync_v2.lua` (copia al primo avvio e una sola volta; il caso in cui non si può fare; azzeramento; segnale; messaggi del protocollo 1 mai decodificati); `Tests/test_transport.lua` e `Tests/test_codec.lua`. **Non verificato nel client reale.**

## 10. Firme digitali: fuori dalla prima versione

Firmare i record con una chiave per account (Ed25519) toglierebbe anche il limite SYN-15. Non entra nella prima versione perché:

- il client non espone, per quanto risulta dal dump, una firma nativa; una verifica in Lua 5.1 puro costa, **misurata fuori dal gioco**, circa 12 ms a macchina libera (la stima iniziale era di decine o centinaia), e questo client interrompe gli script troppo lunghi;
- le chiavi starebbero nelle SavedVariables, che non si sincronizzano tra due computer dello stesso giocatore e si possono perdere: servirebbero esportazione, rotazione, revoca e recupero;
- i dati di chi ha lasciato la gilda non verrebbero mai rifirmati.

**Prova di un giorno** (decisione al §12, punto 2: si fa, in parallelo): misurare una verifica Ed25519 in Lua nel client reale. Sotto i 5 ms per verifica, con un manifest firmato per autore e non un record alla volta, le firme si possono aggiungere sopra lo stesso trasporto. Altrimenti la questione è chiusa.

**Stato della prova** (2026-12-07). Strumento pronto: `tools/bench/AccordBench/` (addon di sviluppo a parte, mai nel pacchetto; `README.md` nella cartella dice come si installa e si lancia). Misurato fuori dal gioco, con il Lua 5.1 del banco di prova: **circa 12-13 ms per verifica** di un manifest di 200 byte a macchina libera, 20 ms e più con il PC occupato; la sola curva circa 9 ms, il resto è l'hash (SHA-512 di 264 byte: circa 1 ms con le chiamate a `bit` al costo di una chiamata nativa, 4 ms con la versione a tabelle usata se manca `bit`); SHA-256 di 2 KB circa 4 ms (stessa stima). Il dump non ha nessuna funzione nativa di hash, HMAC o firma: `C_EncodingUtil` ha solo Base64, esadecimale, CBOR, JSON e compressione, quindi anche l'impronta SYN-10 resta SHA-256 in Lua (come `Core/Hash.lua`). **Misura nel client reale** (WoW Forever, client 1.60.1, PC libero, 2026-12-07, strumento lanciato dal proprietario con `/accordbench`: 5 serie da 50, una da 200, una verifica singola senza fette): verifica Ed25519 di un manifest firmato di 200 byte, **mediana 15,15-15,36 ms**, media 15,23-15,44, minimo 14,83, massimo 17,45; la verifica singola in un colpo solo 16,32 ms (il client non l'ha interrotta). Dove va il tempo (media, ms): decodifica 0,73, hash 2,3-2,4, tabella A 0,7, curva 10,8, codifica 0,7. Prima verifica con la tabella del punto base: 15,3-16,6 ms. Nessuna risposta sbagliata; la libreria `bit` c'è; il codice generato per il campo è vero. SHA-256 di 2048 byte: mediana 9,76-9,88 ms (minimo 9,55, massimo 10,32), cioè **circa 4,8 ms per KB**; SHA-512 di 264 byte: mediana 2,14-2,21 ms. Esito dello strumento: **OLTRE il limite di 5 ms, circa 3,0-3,1 volte.**

**Conclusione.** Per la decisione del proprietario del 2026-12-07 (§12, punto 2: sotto i 5 ms, altrimenti la questione è chiusa) **le firme digitali sono chiuse per M25**; restano le impronte garantite (SYN-15).


## 11. Come si misura il successo

Stessa sessione del §1 (Guild Master, sera di gioco, 4–6 ore), con la diagnostica su disco:

| Misura | Oggi | Obiettivo |
|---|---|---|
| Whisper inviati dal Guild Master | 2024 | −70% almeno |
| `REC` inviati dal Guild Master | 3459 (a 4 h 21 min) | −70% almeno |
| Messaggi scartati per traboccamento | 547 | 0 |
| Picco della coda | 200 | 60 al massimo |
| Chiamate oltre 50 ms | 29 | 5 al massimo |
| Chiamate oltre 16 ms | 787 | −80% almeno |
| Record accettati senza impronta garantita | — | 0 |
| Quota delle richieste servite da membri non ufficiali | 0% | oltre la metà |

Gli obiettivi sono proposte, non risultati. In più: tempo perché un nuovo arrivato abbia il livello "sempre", numero medio di fornitori provati per richiesta, tempo massimo di verifica di un'impronta.

La colonna "Oggi" è la sessione del §1, prima di #628. La sessione misurata del §1.1 (dopo #628–#630, 6 h 43 min) dà già 0 scartati, picco della coda 50 e −80% di chiamate oltre 16 ms all'ora; all'ora i whisper sono scesi del 29% e i `REC` del 43%. Le misure si confrontano all'ora, perché le sessioni non durano uguale. Prima di ripetere la sessione va tolto il blocco del campione della diagnostica (§1.1), o le chiamate oltre 50 ms contano la misura stessa.

## 12. Decisioni del proprietario (2026-12-07)

Il proprietario ha approvato la specifica e ha scelto in tutto le opzioni consigliate.

1. **Fiducia.** Impronte garantite (SYN-10…SYN-15), non firme per account. Il limite SYN-15 è accettato.
2. **Prova delle firme** (**risolta**, 2026-12-07: nel client reale circa 15 ms per verifica, oltre i 5 ms; firme chiuse, vedi §10). La misura di un giorno del §10 **si fa, in parallelo** al resto ([M25.S](../roadmap/M25-sync-v2.md)). Se la verifica di un manifest firmato per autore costa meno di 5 ms nel client reale, le firme si potranno aggiungere più avanti sopra lo stesso trasporto; altrimenti la questione è chiusa.
3. **Livelli.** In "sempre" il minimo: la presenza dei client, `accounts` e ciò che genera un avviso che deve arrivare (richieste alla banca, candidature, eventi di raid, raduni, annunci). Tutto il resto è a richiesta.
4. **Impronta.** 128 bit (16 byte per riga).
5. **Pausa.** In istanza e in combattimento sempre attiva. In volo e sui trasporti solo se il client li segnala in modo affidabile, da verificare sul dump (`../WoW-Addons/docs/api.json`) e nel gioco; altrimenti restano fuori.
6. **Rilascio.** La v2 esce come `v0.25.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)), con l'avviso che tutta la gilda deve aggiornare insieme. La `v1.0.0` passa a **dopo M25**: la rottura del protocollo deve venire prima della v1.
7. **Precisazioni dopo la revisione della specifica** (proprietario, 2026-12-07, regole proposte e approvate). (a) *Chi garantisce e come:* solo l'autore, un suo alt o un ufficiale secondo il roster di chi riceve al momento dell'uso, e una riga è garantita solo se il mittente autenticato del messaggio è il garante; una riga inoltrata è solo un suggerimento; niente passi indietro; l'autore vince sull'ufficiale; area di attesa fuori dallo Store (SYN-16…SYN-19). (b) *Aggiornamento:* l'avviso da solo non basta; versione esplicita con prefisso nuovo e messaggi incompatibili scartati prima di ogni decodifica, nessun danno ai dati locali con copia di sicurezza automatica al primo avvio, fase di migrazione con l'elenco dei client v1 agli ufficiali, recupero per chi aggiorna tardi e comando che azzera solo lo stato di sincronizzazione (SYN-33, SYN-34, SYN-60…SYN-64).

## 13. Piano a passi

Ogni passo (M25.0…M25.9 nella [milestone](../roadmap/M25-sync-v2.md)) è una PR con i suoi test; nessun passo comincia prima che il precedente sia sul ramo principale e misurato.

| Passo | Contenuto | Fatto quando |
|---|---|---|
| 0 | Diagnostica su disco (#630, **fatta**) e una sessione misurata del proprietario (**ancora da fare**) | si sa quali insiemi restano indietro tra i client, e perché |
| 1 | Correzione della causa del passo 0 nel protocollo di oggi | le spinte non ripetute scendono verso zero in una sessione |
| 2 | Esecutore con tetto per fotogramma (§8), applicato a ricezione, scrittura, roster, riepilogo, Centro azioni | nessuna chiamata oltre 16 ms in quelle voci nel simulatore e in una sessione |
| 3 | Pausa in istanza sempre attiva; volo e trasporti se verificati (SYN-20) | test; verificato nel gioco |
| 4 | Manifest con impronta a 128 bit, calcolato e tenuto aggiornato, ancora senza usarlo in rete | uguale tra due client allineati nel simulatore |
| 5 | `HELLO2`, `MANIFEST`, `REQ2`, `REC2`, `NACK2`, prefisso nuovo e segnale ai client v1, regole SYN-10…SYN-19, copia di sicurezza al primo avvio e comando di recupero (SYN-33, SYN-34, SYN-60, SYN-61, SYN-64); rimozione delle spinte | i test del §14; il simulatore converge con il traffico del §11 |
| 6 | Scelta del fornitore e limiti di servizio (§7) | nel simulatore nessun client serve più del doppio della media |
| 7 | Livelli "sempre" e "a richiesta" (§5), con lo stato di caricamento delle pagine | un nuovo arrivato nel simulatore riceve solo il livello "sempre" |
| 8 | Rilascio: note, wiki, avviso di aggiornamento coordinato, avviso agli ufficiali sui client ancora alla v1 (SYN-62) | la sessione del §11 rifatta dal proprietario |
| 9 | Canale degli ufficiali sulla v2 (aggiunto il 2026-12-09): prima la misura per canale; costruire solo se la quota non è trascurabile | **misurato: trascurabile, lasciato su SYN-14** (SYN-70…SYN-72, §6) |

## 14. Test obbligatori

| Scenario | Risultato |
|---|---|
| L'autore manda i propri record | accettati |
| Un membro inoltra record che danno l'impronta garantita | accettati |
| Un membro inoltra record modificati | scartati, nulla scritto, rifiuto contato |
| Un membro annuncia una riga di manifest per un altro autore | ignorata: non è garantita |
| Un ufficiale garantisce, un membro trasporta | accettati |
| Nessun garante online | i record non si accettano; si accettano quando un garante arriva |
| Record di un'altra gilda | scartati |
| Revisione più vecchia di quella tenuta | scartata come oggi |
| Insieme riservato agli ufficiali da un membro | scartato |
| Insieme `firstHandOnly` inoltrato | scartato |
| Client v1 verso client v2 | nulla accettato, avviso di protocollo |
| Una riga di manifest inoltrata da un membro che non è il garante (SYN-16) | ignorata come garanzia: serve solo da suggerimento su dove chiedere |
| Un ufficiale garantisce una riga, poi viene degradato nel roster di chi riceve | la riga decade: i record in attesa per quella riga non si accettano; quelli già scritti restano |
| Arriva una riga garantita più vecchia di quella tenuta (SYN-17) | ignorata: non sostituisce la più recente |
| L'autore e un ufficiale garantiscono righe diverse per lo stesso istante (SYN-18) | vale quella dell'autore |
| Due ufficiali garantiscono righe diverse e l'autore è assente | nessun record accettato per quella riga; si chiede all'account dell'autore quando è online |
| Record in attesa che non danno l'impronta entro il tempo limite (SYN-19) | scartati, nulla nello Store, rifiuto contato (`fingerprint` o `timeout`) |
| Un membro inventa un contenuto e ne manda anche l'impronta | non accettato: nessuna riga garantita lo copre |
| Un messaggio sul prefisso della v1 arriva a un client v2 | mai decodificato in dati né scritto (SYN-60); se è v1 il mittente entra nell'elenco della migrazione |
| Un messaggio v2 con versione diversa, tipo sconosciuto o forma sbagliata | scartato leggendo solo l'intestazione, contato |
| Un client v2 manda il segnale `UPGRADE` sul prefisso della v1 (SYN-34) | un client v1 mostra l'avviso di protocollo più nuovo, una volta per sessione |
| Un ufficiale con client v2 sente un client v1 | lo vede nell'elenco "N membri usano ancora la versione vecchia" con il nome; nulla gli viene mandato |
| Primo avvio con la v2 (SYN-61) | una copia di sicurezza fatta prima di cambiare nulla; lo Store invariato; manifest calcolato |
| Un client torna alla v1 dopo la v2 | trova lo Store com'era |
| Un client aggiorna giorni dopo (SYN-63) | tiene i suoi dati, annuncia le modifiche fatte alla v1 con il manifest e si allinea |
| Comando di recupero (SYN-64) | manifest, righe garantite, area di attesa e stato dei fornitori azzerati e ricalcolati; Store, impostazioni, coda e dati personali invariati |
| Messaggi troncati, troppo grandi, duplicati | scartati senza errori; limiti per mittente di SPEC-11 §6.3 |
| Cento record in un `REC2` | nessuna unità di lavoro oltre il tetto (SYN-52) |
| Più semi del simulatore | i limiti di traffico tengono su tutti, non su uno solo |

## 15. Fuori da questa specifica

- Cambiare chi può scrivere che cosa.
- Cambiare i canali del gioco usati (GUILD, OFFICER, WHISPER).
- Le firme digitali, salvo l'esito della prova del §10.
