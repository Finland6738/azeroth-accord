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

Una terza causa **non è ancora nota**: alcuni client restano indietro di continuo e ricevono le stesse spinte a ogni giro. Va trovata con i dati del §3 prima di cambiare il protocollo, perché potrebbe essere un difetto semplice.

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

Questi interventi riducono i sintomi. Non tolgono la causa 1 del §1.

## 4. Modello di fiducia: impronte garantite

Oggi il gioco autentica il **mittente** di ogni messaggio addon, e da lì viene tutta la fiducia: un record si accetta dall'autore (o da un suo alt, [NET-10](SPEC-02-network-protocol.md)) oppure da un ufficiale (NET-11). La v2 tiene la stessa fonte di fiducia e la sposta dal record alla sua impronta.

- **SYN-10 Manifest.** Per ogni autore e insieme un client tiene una riga: `autore, insieme, numero di record, tempo più recente, impronta`. L'impronta è SHA-256 dei record di quell'autore in quell'insieme (id, `rev`, tempo e contenuto in forma canonica), troncata a **128 bit**. I 24 bit di oggi bastano a notare una differenza, non a resistere a chi falsifica apposta.
- **SYN-11 Chi garantisce.** Una riga di manifest è **garantita** quando arriva, con il mittente autenticato dal gioco, da: l'autore; un personaggio dello stesso account dell'autore (elenco reciproco, NET-10); un ufficiale secondo il roster di chi riceve. Sono le stesse tre figure di oggi.
- **SYN-12 Chi trasporta.** I record di un autore si accettano da **qualsiasi membro** se, insieme a quelli già tenuti, danno un'impronta uguale a una riga garantita. Altrimenti si scartano senza scriverli e il mittente è contato tra i rifiuti ([SPEC-11 §6.3](SPEC-11-data-trust.md)).
- **SYN-13 Nessun privilegio nuovo.** Trasportare non dà il diritto di scrivere: le regole del proprietario di ogni insieme (chi può scrivere che cosa) restano quelle di [SPEC-02 §6](SPEC-02-network-protocol.md).
- **SYN-14 Ciò che non cambia.** Gli insiemi riservati agli ufficiali (NET-12, BANK-02, strumenti degli ufficiali, sicurezza, candidature) viaggiano solo tra ufficiali come oggi. Gli insiemi `firstHandOnly` non si ritrasmettono. Il co-play resta dell'osservatore (NET-13).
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

Da verificare nella progettazione di dettaglio: gli insiemi con regole proprie (`immutable`, `admit`, `compare`, record che aspettano un altro record) hanno un'impronta che dipende da ciò che ogni client tiene. Per questi l'impronta va definita insieme alla regola, oppure restano con il modello di oggi.

## 5. Tre livelli di sincronizzazione

| Livello | Insiemi | Quando |
|---|---|---|
| **Sempre** | presenza dei client, `accounts`, ciò che genera un avviso che deve arrivare (richieste alla banca, candidature, eventi di raid, raduni, annunci) | in background, entro 15–30 minuti dall'accesso |
| **A richiesta** | ricette, banca, missioni, manuale, build, sondaggi, statistiche e tutto il resto | quando il giocatore apre la pagina che li mostra, e solo quell'insieme |
| **Mai adesso** | tutto tranne i messaggi urgenti | in istanza, in volo, su una nave o uno zeppelin, in combattimento; riprende dopo, con un ritardo casuale |

- **SYN-20** La pausa in istanza è sempre attiva, senza interruttore (proprietario, 2026-12-04). Estesa a volo e trasporti **se il client li segnala in modo affidabile**: da verificare sul dump e nel gioco.
- **SYN-21** Una pagina che aspetta i suoi dati lo dice (stato di caricamento, [SPEC-09](SPEC-09-quality-release.md)) e mostra quelli che ha.
- **SYN-22** Un nuovo arrivato non riceve più l'archivio intero: riceve il livello "sempre" e poi ciò che apre.

Quali insiemi stanno in quale livello è una decisione del proprietario (§12).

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

## 7. Scelta del fornitore

- **SYN-40** Chi ha bisogno di `autore / insieme / impronta` sa dai manifest sentiti quali client li tengono. Ne sceglie uno, non tutti.
- **SYN-41** Ordine di preferenza: l'autore o un suo alt se online; poi un client scelto con un hash di (chi chiede, impronta), così richieste diverse si distribuiscono su client diversi senza coordinarsi.
- **SYN-42** Un `NACK2` o 15 secondi di silenzio: il fornitore seguente. Tre tentativi, poi un'attesa crescente. Si smette appena i record arrivano da chiunque.
- **SYN-43** Un client serve al massimo N richieste alla volta e risponde `NACK2` alle altre. N è da misurare; il punto di partenza è 2.
- **SYN-44** La precedenza va a chi ha più bisogno, non al grado. I dati del §1 dicono che gli ufficiali sono quelli che **inviano** di più, non quelli più indietro.

## 8. Lavoro a rate

- **SYN-50** Tre code separate: messaggi ricevuti, verifica delle impronte, scrittura nello Store e avviso ai moduli.
- **SYN-51** Un solo esecutore per tutte, con un tetto di tempo per fotogramma: 2 ms fuori dal combattimento come punto di partenza, 0 in combattimento e in istanza. Il valore si regola con la diagnostica.
- **SYN-52** Ogni unità di lavoro deve stare sotto il tetto da sola: un `REC2` di cento record si scrive a gruppi, e gli eventi `STORE_CHANGED` si emettono a gruppi. Controllare il tetto dopo un lavoro da 30 ms non serve.
- **SYN-53** La ricostruzione del roster, il riepilogo e il Centro azioni passano dallo stesso esecutore.
- **SYN-54** La protezione dal sovraccarico (#623) resta come ultima difesa.

## 9. Migrazione

- I dati salvati restano come sono: nessun record va riscritto o rifirmato. Al primo avvio con la v2 ogni client calcola il proprio manifest dai record che tiene.
- Lo Store resta `insieme → id → record`. Si aggiunge il manifest, ricalcolabile in ogni momento, **in una tabella a parte** (come `AzerothAccordDiagDB`): un ritorno alla v1 trova lo Store com'era.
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

Ogni passo (M25.0…M25.8 nella [milestone](../roadmap/M25-sync-v2.md)) è una PR con i suoi test; nessun passo comincia prima che il precedente sia sul ramo principale e misurato.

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
