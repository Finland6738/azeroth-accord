# SPEC-17: Economia di gilda

Specifica della milestone M13 ([roadmap](../roadmap/M13-economy.md)): gli **ordini di crafting** con i loro stati, nati dalle richieste di M3 e da "who can craft" ([SPEC-06](SPEC-06-professions-recipes.md)); la **domanda di materiali** della gilda; la **lista dei desideri** di ogni giocatore; la **lista della spesa** personale, con i conteggi *posseduti/necessari* che l'assistente delle professioni di M17 riusa; la **bacheca compro/vendo** (WTS/WTB) con la doppia conferma manuale; gli **obiettivi di gilda** letti dai registri della banca ([SPEC-08](SPEC-08-guild-bank.md)); e le **aste di gilda** da pari a pari, senza un host (M13.10, dopo M14, risposta del proprietario del 2026-11-28). Ogni sezione dice il passo che la realizza (M13.2–M13.10; M13.11 è la prova e il rilascio `v0.13.0`). Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q40–Q49), con una proposta che il codice applica finché il proprietario non risponde. La decisione di architettura è [ADR 0028](../adr/0028-guild-economy-never-moves-gold-or-items-each-side-writes-its-own-record.md).

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`); un **giorno** è il giorno UTC scritto `AAAAMMGG`, come in [SPEC-12](SPEC-12-officer-tools.md). Le lunghezze sono in **byte** UTF-8 (una lettera accentata italiana conta 2). Un **oggetto** è il suo `itemID`; le varianti (incanti, suffissi) non contano in M13.

## 1. Principi

Valgono le regole di integrazione del proprietario ([SPEC-14 §1](SPEC-14-calendar-raids-season.md#1-principi), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)) e quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| ECO-01 | **L'addon non sposta mai oro né oggetti** | nessuna chiamata che scambia, spedisce, compra, vende, deposita o preleva (`InitiateTrade`, `AcceptTrade`, `SendMail`, `TakeInboxItem`, `PlaceAuctionBid`, `C_CraftingOrders.PlaceNewOrder`, `DepositGuildBankMoney`…), in nessun modulo di M13; un ordine, un affare o un obiettivo **registra** ciò che i giocatori fanno a mano nel gioco. Il test di ogni passo sostituisce quelle funzioni nel client finto con versioni che falliscono il test se chiamate, come REC-01 |
| ECO-02 | **Ognuno scrive solo la propria parte** | un ordine e un affare coinvolgono due giocatori: ognuno scrive un **record suo** (il compratore il suo, l'artigiano il suo), e lo stato che si vede si ricava dai due; nessun record ha due autori, quindi nessuno cambia la parte dell'altro e due scritture insieme non si contendono la stessa `rev` (§3.2, §7.2) |
| ECO-03 | **Chiuso solo da entrambi** | un ordine è *consegnato* e un affare è *concluso* solo quando **tutti e due** lo hanno confermato a mano; una conferma da una parte sola resta aperta, e lo dice |
| ECO-04 | **Prezzi come testo** | il prezzo di un ordine o di un annuncio è un testo scritto dal giocatore (`"5g"`, `"materiali + mancia"`), mai un numero che l'addon riscuote; nessun conto, nessun saldo, nessuna commissione |
| ECO-05 | **Quello che si possiede resta sul computer** | i conteggi di borse, banca, alt e posta (§5) stanno solo in questo computer e non viaggiano mai; la lista della spesa è privata finché il giocatore non preme *Ask the guild* o *Ask the bank*, e anche allora esce solo ciò che **manca** |
| ECO-06 | **Prezzi propri, nessun altro addon** | i prezzi d'asta sono di Accord: letti dalla casa d'aste del gioco (la scansione completa che il giocatore avvia, e i risultati che già sfoglia), tenuti solo su questo computer per reame e fazione, mai mandati (§5.7); nessun altro addon è letto o richiesto ([SPEC-19 COM-09](SPEC-19-community.md), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md) punto 4) |
| ECO-07 | **Il traffico condiviso non sale** | M13 aggiunge quattro insiemi piccoli, scritti da clic (§10); il limite di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) resta quello di oggi |

## 2. Moduli, interruttore, dati locali

### 2.1 L'interruttore `econ`

Tutto M13 è dietro un interruttore nuovo, **`econ`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **acceso** da M13.11 (spento nei passi M13.2–M13.9). Spento: non si vede nulla di M13 (né la vista *Market*, né la pagina *Shopping list*, né le righe del Centro azioni, né le righe di *What I share*), i comandi `/accord market` e `/accord shopping` rispondono come comandi sconosciuti, gli insiemi `orders`, `wish`, `board` e `goals` non si scrivono, non si accettano e non si mandano (`feature = "econ"` nella definizione di `Net/Store.lua`), il riepilogo `ec` non si manda (§10.2), l'inventario non si legge e la casa d'aste non si legge (nessun prezzo, nessuna scansione). Il pulsante *Request craft* resta quello di M3 (un sussurro precompilato).

`econ` **non** accende altri interruttori (nessuna voce in `Features.IMPLIES`): le righe del Centro azioni e gli avvisi vogliono anche `actions`; tutto il resto usa insiemi senza interruttore (`recipes`, `recipecat`, `bank`, `bankreq`). Come gli altri interruttori, i moduli chiedono `Features.On("econ")` quando agiscono, mai una volta sola al caricamento. I test lo accendono e lo spengono (`Tests/test_features.lua` e i test di ogni passo, §12).

### 2.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/Orders.lua` | l'insieme `orders`, gli stati ricavati, la migrazione dei promemoria di M3, il fornitore `orders` del Centro azioni, gli avvisi (§3) | M13.2 |
| `UI/Market.lua` | la vista *Market* e le sue modalità (`View.AddMode`), usata da tutti i passi | M13.2 |
| `UI/Orders.lua` | la modalità *Orders* della vista *Market*, la finestra *New order*, la sezione *Market* della scheda del membro | M13.2 |
| `Data/Reagents.lua` | i materiali di una ricetta letti dal gioco, la loro cache, la scomposizione degli intermedi (§5.2, §5.3); riusato da M17 | M13.3 |
| `Data/Demand.lua` | la domanda di materiali, calcolata (§4.1) | M13.3 |
| `Data/Wishlist.lua`, `UI/Wishlist.lua` | l'insieme `wish` e la modalità *Wishlist* (§4.2) | M13.3 |
| `Data/Inventory.lua` | i conteggi posseduti: borse, banca, alt, posta, banca di gilda (§5.4, §5.5); **il modulo che M17 riusa** | M13.4 |
| `Data/Prices.lua` | i prezzi d'asta propri di Accord, dalla casa d'aste del gioco (§5.7); riusato da M17 | M13.4 (prezzi propri dal 2026-11-28) |
| `Data/Shopping.lua`, `UI/Shopping.lua` | la lista della spesa e la pagina *Shopping list* della vista *Professions* (§5) | M13.4 |
| `Data/Board.lua`, `UI/Board.lua` | l'insieme `board` e la modalità *Board* (§6) | M13.5 |
| `Data/Goals.lua`, `UI/Goals.lua` | l'insieme `goals`, l'avanzamento dai registri, la pagina *Goals* di Economia (§7) | M13.9 |

**Una vista nuova**, *Market* (`market` in `Config.VIEWS`, dopo `bank`; `/accord market`), con le modalità *Wishlist*, *Demand* e *Board* (`View.AddMode`, in quest'ordine, ognuna aggiunta dal suo passo). Dalla navigazione di M13.7 ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)) gli **Ordini** sono una pagina di *Professioni* e gli **obiettivi** (M13.9) una pagina di *Economia* (`goals` in `Config.VIEWS`, dopo *Mercato*; `/accord goals`). La lista della spesa è una pagina della vista *Professions* (`/accord shopping`), accanto al catalogo, perché parte dalle ricette e perché M17 vi aggiunge la pagina *Levelling*.

### 2.3 Eventi del Bus

`ORDERS_CHANGED(id)` (un ordine o la parte dell'artigiano arrivati o scritti; `id` nil = più ordini), `WISHLIST_CHANGED(guid)`, `DEMAND_CHANGED()` (la domanda ricalcolata), `INVENTORY_CHANGED(guid)` (i conteggi di un personaggio dell'account: borse, banca o posta), `REAGENTS_CHANGED(recipeID)` (i materiali di una ricetta letti dal gioco), `PRICES_CHANGED()` (prezzi propri scritti: una scansione letta o risultati sfogliati), `PRICES_SCAN()` (la casa d'aste aperta o chiusa, una scansione iniziata, rifiutata o finita), `SHOPPING_CHANGED()`, `BOARD_CHANGED(id)`, `GOALS_CHANGED(id)`. Si aggiungono all'intestazione di `Core/Bus.lua`. `INVENTORY_CHANGED`, `REAGENTS_CHANGED` e `PRICES_CHANGED` sono l'interfaccia che M17 ascolta.

### 2.4 Dati locali

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, al primo uso.

| Chiave | Contenuto | Sezione |
|---|---|---|
| `AzerothAccordPersonalDB.inventory` (in `AzerothAccordDB.inventory` fino a M19.3, [SPEC-23 §3.1](SPEC-23-personal.md#31-il-file-azerothaccordpersonaldb)) | `[reame][GUID] = { name, faction, bags, bank, mail, bagsAt, bankAt, mailAt, mailPartial }`: per ogni personaggio dell'account i conteggi `{ [itemID] = n }` di borse e banca dell'ultima lettura e la sua ora; `mail` è l'elenco `{ { i = itemID, n, x = ora in cui il messaggio scade } }`, `mailMoney` l'oro dei messaggi `{ { c = rame, x } }` (#453, [SPEC-23 §2.8](SPEC-23-personal.md)) (così un messaggio scaduto tra due visite smette di contare); la chiave `"*"` tiene `{ bank, bankAt }` della banca dell'account, se il client ne ha una, contata una volta sola (M13.4) | §5.4 |
| `AzerothAccordDB.reagents` | `[recipeID] = { out, made, r = { { itemID, n } … }, at, build }`: i materiali di una ricetta come li ha dati il gioco | §5.2 |
| `AzerothAccordDB.shopping` | `{ list = { { recipe, n, line } … }, breakdown, alts, mail, missingOnly, skill, at }`: la lista della spesa dell'account (`n` = quante volte creare la ricetta, `line` = la professione da cui è stata aggiunta; `alts` e `mail` contano finché non sono `false`) | §5.1 |
| `GuildKey:Data().econ` | `{ next, seen, migrated, hidden, boardNext, boardWarned, reached, goalSeen }`: il contatore degli id, i libri degli avvisi, i promemoria di M3 già offerti come ordini, gli autori della bacheca nascosti da questo giocatore, il contatore degli annunci, l'avviso della bacheca già letto, gli obiettivi che questo client ha visto raggiunti e, senza il Centro azioni, quelli già annunciati | §3, §6, §7 |

`inventory`, `reagents` e `shopping` sono **per account** (tutti i personaggi del computer li vedono) e **fuori da ogni gilda**: un alt in un'altra gilda conta lo stesso (§5.4). Niente di questo si manda (ECO-05) e niente entra nel backup personale (M7.5): l'inventario si rilegge, i materiali si richiedono al gioco, la lista si rifà. *Cancella i dati della gilda* (M6.1) toglie `econ`, non l'inventario.

## 3. Gli ordini di crafting (M13.2)

Un **ordine** dice: *il compratore B chiede all'artigiano C di creare `n` volte la ricetta R*. Nasce da *Request craft* (SPEC-06 §2.3), che con `econ` acceso apre la finestra *New order* invece del solo sussurro.

### 3.1 L'insieme `orders`

Un insieme sincronizzato su `GUILD`, con due tipi di record, uno per parte (ECO-02):

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Ordine | `O:<GUID compratore>:<n>` | `crafter` (GUID), `recipe` (spellID), `item` (itemID creato, se noto), `count` (1–`Orders.MAX_COUNT` = 200), `mats` = `buyer` \| `crafter` \| `mixed` (chi porta i materiali), `price` (0–24 byte, testo, ECO-04), `note` (0–80 byte), `by` (giorno, facoltativo: entro quando), `created`, `state` = `open` \| `received` \| `cancelled`, `closed` (ora, con uno stato diverso da `open`) | l'account del compratore | 512 |
| Parte dell'artigiano | `A:<GUID compratore>:<n>` (lo stesso numero dell'ordine) | `crafter` (GUID), `state` = `accepted` \| `declined` \| `working` \| `ready` \| `handed`, `note` (0–80 byte), `at` (ora dell'ultimo passaggio) | l'account dell'artigiano dell'ordine | 384 |

Le grandezze sono quelle stimate da `Config.EstimateSize`, che conta anche i nomi dei campi: con nota e prezzo al massimo un ordine arriva a circa 420 e una parte a circa 280, quindi i limiti sono 512 e 384 (M13.2; sul filo restano le stime del §10.1). `maxBytes` dell'insieme è 512, la parte è tenuta a 384 da `Orders.ValidRecord`. `item` per ora non si scrive: l'oggetto creato lo darà lo schema della ricetta (M13.3).

Il numero `n` cresce per compratore (`GuildKey:Data().econ.next`, mai sotto il numero più alto che il client tiene); un ordine non si riusa. `note` e `price` passano dalla pulizia di SPEC-15 §4.4 (niente `|`, a capo né caratteri di controllo).

### 3.2 Gli stati che si vedono

Lo stato dell'ordine non si scrive: ogni client lo **ricava** dai due record, nello stesso modo (`Orders.State(o, a)`):

| Stato | Quando | Chi può agire |
|---|---|---|
| *requested* | ordine `open`, nessuna parte dell'artigiano (o una parte di un altro personaggio) | l'artigiano accetta o rifiuta; il compratore annulla |
| *accepted* | ordine `open`, parte `accepted` | l'artigiano passa a *in progress* o *ready*, o rinuncia (`declined`); il compratore annulla |
| *in progress* | ordine `open`, parte `working` | come sopra |
| *ready* | ordine `open`, parte `ready` | i due si incontrano nel gioco; ognuno segna la consegna |
| *delivered* | ordine `received` **e** parte `handed` (ECO-03) | nessuno: è chiuso |
| *cancelled* | ordine `cancelled`, oppure parte `declined`, oppure scaduto (§3.4) | nessuno: è chiuso |

Con una consegna confermata da una parte sola la riga resta *ready* e dice chi manca: nella colonna *Confirm delivery* o *Waiting: <nome>*, nella barra e nel tooltip "Delivered on Bob's side, waiting for you to confirm" o "Delivered on Alice's side, waiting for Bob to confirm". È il criterio di M13.2 ("both mark it delivered"). Il compratore può segnare `received` anche da *accepted* o *in progress* (l'artigiano ha consegnato senza passare da *ready*); l'artigiano può segnare `handed` dagli stessi stati. Il compratore può annullare finché il suo record è `open`, anche un ordine *ready* (un ordine pronto e mai consegnato non deve restare bloccato); dopo `received` non ha più passi, e l'artigiano può solo segnare `handed`.

### 3.3 Regole di fiducia (ORD-01…ORD-06)

- **ORD-01 Solo il compratore e l'artigiano.** Un record `O:` si accetta solo se l'autore è il GUID del suo id o un personaggio dello stesso account con l'elenco reciproco (NET-10), o se lo ritrasmette un ufficiale (NET-11) con il contenuto dell'autore. Un record `A:` si accetta solo se l'autore è il `crafter` dell'ordine o un personaggio del suo account, con le stesse regole. Nessuno, ufficiali compresi, scrive la parte di un altro (`owner`). È il criterio di M13.2.
- **ORD-02 Forma.** Campi e limiti di §3.1; `crafter` diverso dal compratore e dal suo account; `recipe` e `item` interi positivi; `by` tra il giorno della creazione e 60 giorni dopo; `created` non dopo il `time` del record e `closed` tra i due; nessun campo oltre quelli di §3.1. Altrimenti `owner`.
- La colonna dei materiali si intitola *Mats from* con i valori *Buyer*, *Crafter* e *Both* (il valore salvato resta `mixed`); il tooltip dell'intestazione la spiega (#458).
- **ORD-03 Il contenuto non cambia.** Dopo la prima scrittura `crafter`, `recipe`, `item`, `count`, `mats`, `price` e `created` restano quelli; una revisione dell'ordine cambia solo `state`, `note` e `closed`. Anche `crafter` della parte deve essere quello dell'ordine. Altrimenti `locked`, come TRI-04.
- **ORD-04 Passaggi.** L'ordine: `open` → `received` o `cancelled`, mai indietro. La parte: `accepted` → `working` → `ready` → `handed`, con `declined` da `accepted`, `working` o `ready` (e come prima scrittura), mai da `handed`; uno stato può saltare in avanti (`accepted` → `ready`), non tornare indietro. Una revisione che torna indietro si rifiuta (`locked`); una più vecchia di quella tenuta la scarta il deposito come `older`.
- **ORD-05 La parte aspetta il suo ordine.** Una parte `A:` che arriva prima del suo `O:` non si può controllare (non si sa chi è l'artigiano): aspetta (motivo `wait`, al massimo 10 minuti e 200 record: un invio manda le parti prima degli ordini, `A:` prima di `O:`) e si accetta quando l'ordine arriva. `wait` si conta in `/accord debug` ma **non** contro il mittente (`quietWait`): è di un client onesto e non porta alla quarantena (SPEC-11 §6.3).
- **ORD-06 Ritmo e limiti.** Al massimo `Orders.MAX_OPEN` = 10 ordini aperti per compratore (contando il suo account); al massimo 30 revisioni all'ora per autore si accettano da chi riceve (`rate`); `Orders:Create` rifiuta oltre i limiti (`limit`). L'artigiano non ha un limite di ordini ricevuti: rifiuta quelli che non vuole.

Il motivo di rifiuto (`owner`, `locked`, `wait`, `rate`) arriva al contatore di `/accord debug` attraverso `Net/Store.lua`. Un client `v0.12` non conosce l'insieme e lo ignora (SPEC-02 §6), senza contarlo come rifiutato.

### 3.4 Durata e conservazione

- Un ordine ancora *requested* dopo `Orders.REQUEST_DAYS` = 14 giorni, o con `by` passato da 7 giorni senza consegna, si mostra *cancelled* ("expired"): lo decide ogni client dalla data, senza scrivere nulla.
- Un ordine **senza** `by`, accettato o confermato da una parte sola, senza un passaggio da `Orders.STALE_DAYS` = 60 giorni si mostra *cancelled* ("expired"), così nessun ordine resta aperto per sempre (SPEC-10 Q50).
- Un ordine chiuso (consegnato, annullato o scaduto) e la sua parte si cancellano **30 giorni** dopo la chiusura (la più recente tra `closed` e `at`; per uno scaduto, il momento della scadenza), come le richieste chiuse della banca dopo 60 (SPEC-02 §6). La scadenza si giudica su ciò che il deposito tiene (la potatura giudica tutti i record prima di toglierne) o sulla parte in attesa; un ordine chiuso dal compratore di cui non si ha la parte scade 30 giorni dopo `closed`, così una consegna già cancellata non torna come confermata da una parte sola.
- Un compratore o un artigiano che esce dalla gilda: i suoi ordini aperti si mostrano *cancelled* ("left the guild") dopo una lettura del roster non vuota; i record restano fino alla scadenza.

### 3.5 Nascita di un ordine

- **Dal pulsante *Request craft*** (catalogo, "who can craft" e l'elenco di un membro), con `econ` acceso su ogni artigiano che non è del proprio account, online o no: la finestra *New order* (`UI/Orders.lua`) mostra la ricetta con l'icona, l'artigiano (scelto; un menu degli altri che la sanno creare, online prima, da `Crafters:Who`), *How many*, *Materials* (*I bring them* / *You use yours* / *Some of each*, segmentati), *Price*, *Note*, *Needed by* (facoltativo, `AAAA-MM-GG`: il campo `by`) e, da M13.3–M13.4, i materiali della ricetta con il proprio *posseduti/necessari* (§5) quando sono noti. Il pulsante pieno è *Place order*. **Dalla scheda del membro** (#479, *Request craft* sotto una professione) la stessa finestra si apre con quel membro scelto e, al posto del nome della ricetta, un menu con filtro delle ricette note per quella professione (`View:OpenFor`, elenco di `Recipes:Lookup`, per nome); scelta la ricetta, il menu dell'artigiano elenca anche gli altri che la sanno creare. Senza ricetta *Place order* dice di sceglierla; se non è noto nessun elenco non si apre la finestra, l'elenco si chiede (`Recipes:Ensure`) e una riga in chat lo dice. Sotto, spento di predefinito, *Also whisper <nome>* apre la casella della chat con il sussurro di M3 (l'addon non lo manda, SPEC-06 §2.3).
- **Anche offline**: un ordine si può fare a un artigiano non online (arriva con la sincronizzazione); la finestra lo dice ("Bob is offline: he will see the order when he logs in").
- **Un artigiano per ordine** (SPEC-10 Q41): un ordine "a chiunque sappia crearla" vorrebbe una gara tra artigiani su chi lo prende, cioè due scrittori dello stesso dato.
- L'artigiano si può cambiare nella finestra; senza online l'interruttore del sussurro è disattivato.
- `Orders:Create` emette ancora `CRAFT_REQUESTED(guid, recipeId)`; il fornitore `craft` di M9 (SPEC-13 §2.3) con `econ` acceso non registra più promemoria nuovi: li sostituiscono le righe degli ordini.

### 3.6 I promemoria di M3 (la migrazione)

I promemoria locali di *Request craft* (`GuildKey:Data().craftAsks`, `{ guid, recipeId, at }`, al massimo 20, SPEC-13 §2.3) erano sussurri: l'artigiano non sa di averli in Accord. La migrazione **non li pubblica da sola** (SPEC-10 Q42): alla prima apertura della modalità *Orders* con `econ` acceso, ogni promemoria ancora aperto e più giovane di 7 giorni diventa una riga *From your earlier requests* con *Make it an order* (apre *New order* già compilata con la ricetta e l'artigiano, quantità 1) e *Dismiss*. Un promemoria offerto non torna (`econ.migrated[<guid>:<recipeId>:<at>]`); quelli non toccati scadono come prima dopo 7 giorni. Un promemoria si segna offerto quando il giocatore preme *Dismiss* o quando l'ordine nato da lì è scritto (chiudere la finestra lo lascia), e si toglie anche da `craftAsks`, quindi anche dal Centro azioni; la modalità ne mostra tre per volta e dice quanti restano. È il criterio di M13.2 ("old M3 requests are migrated"): nessuna richiesta di prima si perde, nessuna diventa pubblica senza un clic.

### 3.7 Centro azioni e avvisi

- **Il fornitore `orders`** ([SPEC-13 §2.1](SPEC-13-action-center-notices.md#21-il-fornitore)), registrato da `Data/Orders.lua` con `feature = "econ"`: all'artigiano ogni ordine *requested* ("Alice ordered 2 × Flask of the Titans", urgenza 2); al compratore ogni ordine *ready* ("Bob has your Flask of the Titans ready", urgenza 2); a entrambi una consegna confermata solo dall'altro ("Confirm the delivery of …", urgenza 2); al compratore un ordine rifiutato o scaduto, una volta (urgenza 1, sparisce con *Done*, ricordato in `econ.done`). Ogni riga apre la modalità *Orders* su quell'ordine.
- **Gli avvisi** del modulo `orders` (livello `normal`, chat e toast, interruttori dei tipi `notify.orders.off.<tipo>`): `new` (all'artigiano), `state` (al compratore, quando la parte cambia), `delivered` (a entrambi, alla chiusura). Una volta per ordine e stato (chiave `<id>:<stato>` nel libro di `Notify:Seen("orders")`); la prima volta tutto ciò che c'è già conta come visto, come per la banca (SPEC-08 §10).
- Con `actions` spento le righe non ci sono e gli avvisi escono in chat come quelli della banca prima di M9.

### 3.8 La modalità *Orders*

Una tabella con tre chip in cima: *For me* (l'artigiano sono io o un mio alt), *Mine* (il compratore sono io), *Everyone* (tutti, SPEC-10 Q40; la vista parte da qui). Colonne: oggetto (icona, nome, `n ×`), compratore, artigiano, stato (con il token di §11), materiali, prezzo, età. Il chip *Show closed ones too* aggiunge i chiusi degli ultimi 30 giorni; la casella di ricerca filtra per oggetto e nomi. I passi dipendono da chi guarda e dallo stato: per l'artigiano *Accept*, *Decline*, *Working on it*, *Ready*, *Handed over*; per il compratore *Cancel order*, *Received*. Cinque pulsanti non stanno in una riga: la riga ha il **passo successivo** (mai *Decline* o *Cancel*), e la riga scelta (un clic) ha sotto la tabella una **barra** con tutti i passi, un campo per la nota che parte con il passo (quella dell'artigiano resta se non se ne scrive una nuova) e *Whisper*, che apre la casella della chat verso l'altro. Ogni passo vuole un secondo clic **Confirm**, come le prove (SPEC-16 §4.5). Il tooltip della riga ha la nota di entrambi, i passaggi con le loro ore e, da M13.3–M13.4, i materiali con il *posseduti/necessari* di chi guarda. In cima, quando ci sono, le richieste di M3 (§3.6).

## 4. Domanda di materiali e lista dei desideri (M13.3)

### 4.1 La domanda

La **domanda** è la somma, per oggetto, dei materiali che servono alla gilda; si **calcola** su ogni client dai dati che ha e non viaggia (`Demand:Compute`, ricalcolata 1 s dopo `ORDERS_CHANGED`, `GOALS_CHANGED`, `REAGENTS_CHANGED`):

- **dagli ordini aperti** (*requested*, *accepted*, *in progress*): i materiali della ricetta (§5.2) per `count`, con la scomposizione spenta (un ordine chiede quella ricetta, non i suoi intermedi);
- **dagli obiettivi aperti** di oggetti (§7): quanto manca al traguardo.

La modalità *Demand* della vista *Market* mostra una riga per oggetto: icona e nome, quanti ne servono, da quanti ordini e obiettivi (il tooltip li elenca), quanti ne ha la banca di gilda secondo la foto che il giocatore vede (SPEC-08 §6, con l'età) e, se il giocatore ne ha, i suoi (§5.4). Un ordine di cui il client non conosce ancora i materiali si conta a parte ("Materials unknown for 2 orders": li si legge aprendo la professione, §5.2). La domanda **cambia quando un ordine si chiude** (criterio di M13.3): è un calcolo, non uno stato da tenere in ordine.

Un ordine *ready* non entra nella domanda (non gli serve più nulla). Gli obiettivi arrivano con M13.9 attraverso `Goals:Demand(t)` → `{ id, item, missing, title }`, che `Data/Demand.lua` chiama se c'è. La colonna dei posseduti di chi guarda (*Yours*) c'è da M13.4, con l'inventario. `DEMAND_CHANGED` esce 1 s dopo un cambiamento di ordini, obiettivi, materiali, roster o foto della banca; la vista ricalcola ogni volta che si disegna.

### 4.2 L'insieme `wish`

Un record **per personaggio** con i suoi desideri:

| Campo | Valori | Note |
|---|---|---|
| id | `W:<GUID>` | il personaggio che desidera |
| `e` | da 0 a `Wishlist.MAX` = 30 voci `{ i = itemID, n = quantità 1–999, u = giorno di scadenza, s = "sl" se viene dalla lista della spesa }` | la lista; vuota = nessun desiderio |
| `note` | 0–80 byte | una riga per tutta la lista |

`maxBytes = 2560`: la stima di `Config.EstimateSize`, che conta anche i nomi dei campi, per 30 voci e la nota arriva a circa 2 400 (M13.3; sul filo il record è molto più piccolo, §10.3). Lo scrive solo l'account del personaggio (NET-10, o un ufficiale che lo ritrasmette; WSH-01, `owner`); un oggetto due volte, una quantità fuori dai limiti, una scadenza oltre 30 giorni dal `time` del record o già passata alla scrittura si rifiutano (WSH-02, `owner`); al massimo 20 revisioni all'ora per autore (WSH-03, `rate`).

- **Scadenza** (criterio di M13.3): ogni voce ha la sua, `Wishlist.DAYS` = 14 giorni di predefinito, da 1 a 30. Una voce scaduta **sparisce da sola** su ogni client dalla data, senza scrivere; il client dell'autore la toglie dal record alla prossima scrittura. Un record senza voci vive scade 30 giorni dopo il suo `time`.
- **L'ingresso della lista della spesa** (M13.4, *Ask the guild*): `Wishlist:Plan(wants)` dice che cosa si scriverebbe (`entries`, `asked`, `left`) senza scrivere, per la conferma; `Wishlist:Ask(wants)` scrive. Quando 30 voci non bastano, le voci scritte a mano restano, quelle vecchie della lista della spesa cedono il posto e i mancanti più numerosi entrano per primi (SPEC-10 Q51).
- **Chi vede**: tutta la gilda (SPEC-10 Q43): chi desidera vuole che gli altri lo sappiano.
- **La modalità *Wishlist***: in cima la propria lista (aggiungere un oggetto da un link incollato, dal nome di un oggetto della cache del client o dalla lista della spesa; la quantità; i giorni; *Remove*); sotto, i desideri della gilda per oggetto, con chi li desidera (online prima), quanti ne vuole, la scadenza, e *I have some* che apre un sussurro precompilato ("Hi! I have Linen Cloth for your wishlist.", l'addon non lo manda). Da M13.4 il giocatore vede accanto a ogni oggetto quanti ne ha lui (colonna *Yours*, §5.4), così sa se può aiutare; dalla lista della spesa si aggiunge con *Ask the guild* (§5.8). Il nome di un oggetto si riconosce solo se il client lo conosce già.
- Desiderare non è chiedere un prezzo: per comprare e vendere c'è la bacheca (§6).

## 5. La lista della spesa (M13.4)

Le decisioni del proprietario del 2026-11-27 ([M13.4](../roadmap/M13-economy.md#m134--shopping-list)): il giocatore sceglie ricette e quantità da tutta la professione; Accord somma i materiali letti dal gioco; un interruttore scompone gli intermedi; ogni materiale mostra *posseduti/necessari*; i prezzi d'asta (da un addon di prezzi esterno nella prima versione; propri di Accord dal 2026-11-28, §5.7); *Ask the guild* e *Ask the bank*.

### 5.1 La lista

- **Si sceglie dal catalogo** (SPEC-06 §2.4): ogni riga del catalogo della gilda ha *Add to list* (M13.4; solo icona dal #442, il nome è nel tooltip; ogni clic aggiunge una volta; l'intestazione del catalogo ha il pulsante *Shopping list*) (anche le ricette che nessuno sa creare e quelle che il giocatore non conosce: è una lista per comprare, non per creare); la pagina *Shopping list* ha lo stesso menu delle professioni, un menu delle sue ricette filtrato dalla casella di ricerca del pannello (che filtra anche le righe dei materiali), *How many* e *Add*. Una ricetta già in lista aumenta la quantità.
- **Ogni voce**: la ricetta, *How many* (1–999; per le ricette che danno più pezzi per volta si sceglie quante volte crearla, e la riga dice quanti pezzi ne escono), *Remove*. Al massimo `Shopping.MAX_RECIPES` = 50 ricette, anche di professioni diverse; *Clear list* con conferma.
- **Una lista per account** (`AzerothAccordDB.shopping`): la vede ogni personaggio del computer, perché si compra con uno e si crea con un altro.
- **Privata** (ECO-05): non è un record e non viaggia, finché il giocatore non preme *Ask the guild* o *Ask the bank* (§5.8), e anche allora esce solo ciò che manca.

### 5.2 I materiali, dal gioco

I materiali di una ricetta si leggono con `C_TradeSkillUI.GetRecipeSchematic(recipeSpellID, isRecraft, recipeLevel)` (nel dump di Forever `1.60.1`: argomenti `recipeSpellID`, `isRecraft` = `false`, `recipeLevel` facoltativo; restituisce `CraftingRecipeSchematic`, una struttura **di cui il dump non elenca i campi**, **[verificare]**). Si leggono i campi del client moderno, attraverso `Compat.TradeSkill.Schematic`, che tollera nomi mancanti:

- `reagentSlotSchematics`: per ogni casella `reagents` (le alternative, `{ itemID }`), `quantityRequired`, `reagentType` (si tengono solo i **materiali di base**: `Enum.CraftingReagentType.Basic`, o `required` vero quando il tipo manca; i facoltativi e i *finishing* no);
- `outputItemID` e `quantityMin` / `quantityMax`: l'oggetto creato e quanti per volta (`made` = `quantityMin`, almeno 1).

Una casella con più alternative conta la **prima** e mostra le altre nel tooltip ("or Heavy Leather"); la scelta della qualità dei materiali (`supportsQualities`) non c'è su Forever per le ricette viste (SPEC-06 §1.5) e non si gestisce.

- **In M13.3** (`Data/Reagents.lua`) ci sono la lettura, la cache, la coda e `item` degli ordini nuovi (`outputItemID`, bloccato dopo la prima scrittura); la riga di un ordine elenca i materiali nel tooltip. La scomposizione (§5.3) e i *posseduti/necessari* sono di M13.4; da M13.4 il tooltip della riga di un ordine e quello della ricetta nella finestra *New order* dicono per ogni materiale `posseduti/necessari`. Ogni casella si tiene come `{ itemID, quantità, alternative… }`.
- **Cache** (`AzerothAccordDB.reagents`): la risposta si tiene per account, con la build del client (`build`); una build nuova la fa rileggere alla prima occasione. Non è un dato personale ma neanche un record: **non viaggia** (SPEC-10 Q45).
- **Quando si legge**: alla scansione della propria professione (`RecipeScan`, SPEC-06 §1.3) per le ricette di quella professione, al massimo 50 ogni secondo; e quando una vista chiede una ricetta che non ha (`Reagents:Ensure(recipeID)`). Se il gioco risponde solo con la finestra della professione aperta (**[verificare]** in M13.11), una ricetta di una professione che il giocatore non ha resta "Materials unknown: open <professione> once with any character of this computer" finché un personaggio dell'account non apre quella professione; nessun altro ripiego in M13.4.
- **Mai inventati**: una ricetta senza risposta del gioco non ha materiali, non zero materiali.

### 5.3 Gli intermedi

Un **intermedio** è un materiale che una ricetta del catalogo crea (un *Bolt of Silk Cloth* da *Silk Cloth*). L'indice `Reagents:MakerOf(itemID)` va dall'oggetto creato (`out` della cache) alla ricetta, nella stessa professione prima, poi nelle altre; con più ricette per lo stesso oggetto vince quella con meno materiali diversi, poi l'id più basso (stesso indice, stessa scelta su ogni client).

- **L'interruttore *Break down intermediate materials*** (`shopping.breakdown`, spento di predefinito) sostituisce ogni intermedio con i materiali della sua ricetta, per `⌈mancanti / made⌉` volte, fino a 4 livelli, senza giri (un oggetto già visto nel ramo resta com'è).
- **Prima ciò che si ha**: si scompone solo la parte **mancante** dell'intermedio (SPEC-10 Q44): con 3 *Bolt of Silk Cloth* già posseduti su 5 necessari, si cercano i materiali di 2. La riga dell'intermedio resta visibile, attenuata, con "3 owned, 2 broken down".
- Con l'interruttore spento ogni intermedio è un materiale come gli altri. Cambiare l'interruttore cambia i totali (criterio di M13.4); si ricorda per account.
- **Come si calcola** (M13.4, `Shopping:Compute`): livello per livello, con i materiali sommati per oggetto; ogni oggetto ha una sua riserva di posseduti, consumata dal primo livello che lo chiede, così lo stesso pezzo non si conta due volte; un intermedio si scompone solo se nessuno dei materiali della sua ricetta è già sul suo ramo (lui stesso o un antenato). L'indice `Reagents:Makers()` si costruisce una volta per calcolo dalla cache dei materiali e dai cataloghi della gilda (per la professione di ogni ricetta); la professione preferita è quella della prima ricetta della lista che la dice.

### 5.4 Posseduti: l'inventario dell'account (`Data/Inventory.lua`)

Il modulo che M17 riusa. Per ogni personaggio dell'account su questo computer tiene l'ultima lettura (`inventory[reame][GUID]`, da M19.3 nel file personale `AzerothAccordPersonalDB`, SPEC-23 §3.1), e risponde a `Inventory:Count(itemID, opts)` con le parti separate.

| Parte | Come si legge | Quando |
|---|---|---|
| **Borse** (`bags`) | le borse `Enum.BagIndex` da `Backpack` (0) a `Bag_4` (4) e `ReagentBag` (5) se c'è: `C_Container.GetContainerNumSlots`, `GetContainerItemInfo(borsa, casella)` → `itemID`, `stackCount` | all'accesso, dopo `BAG_UPDATE_DELAYED` (raccolti per 0,5 s) e a `PLAYER_LOGOUT` |
| **Banca** (`bank`) | con la banca aperta (`BANKFRAME_OPENED`, `PLAYERBANKSLOTS_CHANGED`, `BAG_UPDATE_DELAYED` mentre è aperta, questi due raccolti per 0,5 s): `Characterbanktab` (-2) e le borse della banca (`CharacterBankTab_1`… o le borse 6–12 del client classico, quelle che `GetContainerNumSlots` dice non vuote) **[verificare]**; la banca dell'account (`Accountbanktab`, -3) solo se il client la dà, contata **una volta** per tutti i personaggi | all'apertura e ai cambiamenti mentre è aperta; tra due visite resta l'ultima lettura |
| **Posta** (`mail`) | con la cassetta aperta (`MAIL_SHOW`, `MAIL_INBOX_UPDATE`): per ogni messaggio di `GetInboxNumItems()` gli allegati di `GetInboxItem(messaggio, allegato)` (globale: nome, `itemID`, icona, quantità…; **firma non nel dump**, **[verificare]**), saltando i messaggi in contrassegno (`GetInboxHeaderInfo`: `CODAmount` > 0) e quelli che scadono prima della prossima lettura probabile | all'apertura della cassetta; tra due visite resta l'ultima lettura, meno i messaggi già scaduti (`daysLeft`); con gli allegati si tiene anche il denaro del messaggio (#453) |
| **Alt** | le stesse parti degli **altri** personaggi dell'account, dalla loro ultima lettura | sempre, dalla cache |
| **Banca di gilda** | **a parte**, mai sommata ai posseduti: la foto della banca che il giocatore vede (`Req:BankItems()`, SPEC-08 §9, con l'età) | sempre, dalla cache della banca |

- **Posseduti = borse + banca + posta del personaggio + borse, banca e posta degli alt che contano**; la banca di gilda è una colonna sua. Contano gli alt **dello stesso reame e della stessa fazione** (quelli a cui si può spedire); gli altri si vedono nel tooltip ma non si sommano (SPEC-10 Q44).
- **Ogni parte con la sua età**: il tooltip di un materiale dice "Bags 12, Bank 40 (2 days ago), Mail 5 (1 h ago), Alts: Bob 20 (bank, 5 days ago)". Una parte mai letta (un alt che non ha mai aperto la banca con Accord) dice "never read" e conta 0.
- **Posta affidabile solo quanto il gioco**: se il gioco dice più messaggi di quanti ne mostra (`GetInboxNumItems` restituisce mostrati e totali), la lettura è parziale (`mailPartial`) e la parte lo dice ("more mail than the game shows"). Gli oggetti spediti a un alt non si contano finché l'alt non apre la cassetta: la riga lo ricorda ("items sent by mail count when the receiver opens the mailbox"). Se in M13.11 la posta non si legge in modo affidabile, la parte si spegne (`Inventory.READ_MAIL = false`, un solo punto) e i posseduti restano borse, banca e alt.
- **Solo su questo computer** (ECO-05): l'inventario non è un record, non viaggia, non entra nel backup e non si vede in nessun riepilogo; un personaggio giocato da un altro computer conta solo dall'ultima volta che è entrato da qui.
- **Interfaccia per M17**: `Inventory:Count(itemID, { alts = true, mail = true, guildBank = false })` → `{ owned, bags, bank, mail, account, alts = { [GUID] = n }, others = { [GUID] = n }, guildBank, guildBankAt, ages = { bags, bank, mail } }` (`account` la banca dell'account, `others` gli alt di un altro reame o fazione: si mostrano, non si sommano); `Inventory:CountMany(itemIDs, opts)`; `Inventory:Characters()`; l'evento `INVENTORY_CHANGED`. Nessuna vista legge la tabella direttamente (`Inventory.Root` per i moduli che la percorrono).
- **Gli indici delle borse** (M13.4, `Compat.Container`): borse 0–5; la banca dalle schede `CharacterBankTab_1`…`_9` (6–14) e, se nessuna ha caselle, dal contenitore unico `Characterbanktab` (-2), così non si conta due volte; la banca dell'account allo stesso modo da `AccountBankTab_1`…`_9` (15–23) o `Accountbanktab` (-3). La banca si apre con `BANKFRAME_OPENED` o con `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` di tipo *Banker* o *AccountBanker*, la cassetta con `MAIL_SHOW` o il tipo *MailInfo* (**[verificare]** su Forever, come la banca di gilda, SPEC-08). Con la demo attiva nulla si legge.

### 5.5 Mentre si gioca

La lista **si aggiorna mentre il giocatore raccoglie e compra** (decisione del proprietario): `BAG_UPDATE_DELAYED` rilegge le borse (0,5 s), `INVENTORY_CHANGED` ricalcola i totali (0,2 s) e la pagina aperta ridisegna le righe senza tornare in cima. Un materiale appena completato lampeggia una volta (`Motion`, spento con le animazioni). Nessuna lettura durante il combattimento oltre a quella del gioco: con `InCombatLockdown()` la rilettura aspetta la fine.

### 5.6 La pagina *Shopping list*

- In alto le ricette scelte, ognuna con quantità e *Remove*; sotto, l'interruttore *Break down intermediate materials*, i chip *Missing only* e *Count alts* (acceso) e *Count mail* (acceso).
- **Una riga per materiale**: icona e nome (colore della qualità), una **barra** *posseduti/necessari* (`Widgets.ThinBar`, `accent` su `surface-3`, `ok` quando è piena), il testo `12 / 40` in mono, *Missing 28* (in `err` finché manca), la colonna *Guild bank* (`Bank 15`, attenuata con l'età di M7.2) e il prezzo d'asta proprio di Accord (§5.7), attenuato quando è vecchio. Ordine: prima i mancanti, poi per nome.
- **In fondo**: quanti materiali mancano, e con i prezzi il costo stimato dei mancanti ("≈ 54g 20s at auction prices, oldest seen 3 h ago"); senza nessun prezzo una riga: *Scan the auction house to see prices*.
- I pulsanti *Scan auction house* (tonale, attivo solo con la casa d'aste aperta, §5.7), *Ask the bank* (tonale) e *Ask the guild* (tonale); la pagina non ha un pulsante pieno (non conclude nulla, ui-style §9.6).

### 5.7 I prezzi propri di Accord

La prima versione (M13.4, `v0.13`) leggeva i prezzi dall'API pubblica di un addon di prezzi esterno. Il 2026-11-28 il proprietario ha deciso che Accord **non passa mai da altri addon** ([SPEC-19 COM-09](SPEC-19-community.md), [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md) punto 4) e ha chiesto di tenere i prezzi con una versione **propria** di Accord (SPEC-10 Q76): nessun addon di prezzi è letto o richiesto, e Accord non ne copia codice né dati. Tutte le chiamate sono `C_AuctionHouse` del dump di Forever (sistema *AuctionHouse*), dietro `Compat.AuctionHouse` in `Core/Compat.lua`.

- **La scansione completa**: il giocatore preme **Scan auction house** con la casa d'aste aperta, mai Accord da solo (aprire la casa d'aste non chiede nulla). Il pulsante è in fondo alla *Shopping list*; sulla finestra della casa d'aste (`AuctionHouseFrame`, **[verificare]** il nome su Forever) fa lo stesso una **linguetta laterale** quadrata con l'icona `manage_search` e il tooltip, **fuori** dal bordo destro, come le schede laterali della finestra della gilda (#555: il pulsante dentro la finestra copriva Filtro e Cerca). La linguetta usa il frame `CommunitiesFrameTabTemplate`; se `Blizzard_Communities` non è ancora caricato, la stessa grafica del gioco per percorso (**[verificare]**). Entrambi sono spenti con la casa d'aste chiusa, durante una scansione e per i 15 minuti dopo. Accord chiama `C_AuctionHouse.ReplicateItems()`; all'evento `REPLICATE_ITEM_LIST_UPDATE` legge `GetNumReplicateItems()` righe con `GetReplicateItemInfo(i)` (indice da 0: il dump lo tipizza `number`, non `luaIndex`), 500 righe per frame, e per ogni oggetto tiene il **prezzo d'acquisto immediato più basso per unità** (`buyoutPrice / count`; le aste solo con offerta, `buyoutPrice` 0, non contano). I prezzi si scrivono solo quando l'ultima riga è letta: se la casa d'aste si chiude prima, non si tiene nulla.
- **Il limite**: il server permette **una scansione completa ogni 15 minuti per tutti gli addon insieme**, solo con la casa d'aste aperta. Accord ne chiede al più una ogni 15 minuti (`Prices.SCAN_EVERY` = 900 s, l'ora dell'ultima richiesta salvata per l'account, anche dopo un `/reload`); il pulsante dice quanti minuti mancano. Un altro addon può aver usato la scansione: se la lista non arriva entro `Prices.TIMEOUT` (60 s, **[verificare]**: il rifiuto è creduto silenzioso) la scansione è *rifiutata* e la pagina lo dice in una riga.
- **Il ripiego**: i risultati che il giocatore già guarda. `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED` → `GetBrowseResults()`, il `minPrice` di ogni riga (per unità, **[verificare]** per gli oggetti che non sono *commodity*); `COMMODITY_SEARCH_RESULTS_UPDATED(itemID)` → il `unitPrice` più basso di `GetCommoditySearchResultInfo`. Un prezzo visto così sostituisce quello più vecchio dello stesso oggetto, anche dopo una scansione riuscita.
- **Dove stanno**: `Config.db.account.prices.by["<reame>|<fazione>"] = { p = { [oggetto] = rame per unità }, t = { [oggetto] = ora del server in cui è stato visto }, scan, rows }`, **solo su questo computer**, per reame e fazione (ognuna ha la sua casa d'aste); i prezzi più vecchi di 30 giorni si tolgono al login. Non entrano in nessun record, nella lista dei desideri, negli annunci della bacheca (dove il prezzo è il testo del giocatore, ECO-04), nel backup o in un riepilogo: **nessun traffico**. *What I share* ha la riga *Auction prices* / *Prezzi d'asta*: *only on this computer*. *Delete guild data* non li tocca (non sono di una gilda).
- **Nessuna mossa** (ECO-01): Accord non compra, non offre, non mette all'asta e non annulla; le funzioni che lo fanno (`PlaceBid`, `PostItem`, `PostCommodity`, `StartCommoditiesPurchase`, `CancelAuction`…) non sono mai nominate nel codice.
- **L'età**: ogni prezzo ha l'ora in cui è stato visto. La colonna lo attenua dopo 7 giorni (`Prices.STALE`); il suggerimento del materiale dice *Auction price: 1s 50c each (seen 3 h ago)*, il costo in fondo l'età del prezzo più vecchio usato. L'interfaccia pubblica di `Data/Prices.lua` resta quella di M13.4 (`Level`, `Available`, `Get(item)` → rame, giorni, più l'ora vista come terzo valore), così la lista della spesa e M17 non cambiano.
- **Senza prezzi**: la colonna è vuota e il fondo dice *Scan the auction house to see prices*; il resto della pagina funziona uguale.

### 5.8 *Ask the guild* e *Ask the bank*

- **Ask the guild**: scrive i **mancanti** nella propria lista dei desideri (§4.2), con `s = "sl"`, la scadenza predefinita e le quantità mancanti; una voce già nella lista per lo stesso oggetto prende la quantità più grande. Oltre 30 voci: si tengono i 30 mancanti più numerosi e la finestra di conferma dice quanti restano fuori. Prima di scrivere, una conferma elenca ciò che diventa visibile alla gilda ("The guild will see: Linen Cloth × 28, Coarse Thread × 6"). Con la scomposizione accesa si chiedono i materiali di base, altrimenti gli intermedi. Quando un materiale non manca più la sua voce resta finché non scade o il giocatore la toglie (SPEC-10 Q52).
- **Ask the bank**: un elenco dei mancanti **che la banca di gilda mostra** (foto visibili al grado, `Req:BankItems()`), ognuno con *Request* che apre il pannello delle richieste della banca (SPEC-08 §9, *Withdraw*) **già compilato**: l'oggetto, la quantità = il minimo tra il mancante e il disponibile, il motivo `Shopping list: <prime ricette>` (al massimo 120 byte). Il giocatore invia una richiesta per volta (SPEC-10 Q46): restano i limiti di BANK-20 (5 aperte per personaggio) e BANK-25 (non oltre il disponibile). Un materiale che la banca non mostra non compare; un mancante già chiesto con una richiesta aperta dice "Already requested". È il criterio di M13.4: la richiesta tiene solo ciò che manca.

## 6. La bacheca compro/vendo (M13.5)

### 6.1 L'insieme `board`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Annuncio | `P:<GUID>:<n>` | `kind` = `wts` \| `wtb`, `item` (itemID), `count` (1–9999), `price` (0–24 byte, testo, ECO-04), `note` (0–80 byte), `until` (ora di scadenza), `state` = `open` \| `withdrawn` \| `done`, `with` (GUID dell'altra parte, con `done`) | l'account dell'autore | 448 |
| Risposta | `D:<GUID autore annuncio>:<n>:<GUID>` | `state` = `want` \| `withdrawn` \| `done`, `note` (0–80 byte) | l'account del personaggio nell'id | 320 |

- **Durata** (SPEC-10 Q47): `Board.DAYS` = 3 giorni di predefinito, da 1 a 7 (`until` non oltre 7 giorni dal `time` della prima scrittura); al massimo `Board.MAX_OPEN` = 10 annunci aperti per account e 20 revisioni all'ora per autore (`rate`). Un annuncio scaduto **sparisce da solo** su ogni client dalla data (criterio di M13.5); i record si cancellano 7 giorni dopo `until` (o dopo la chiusura dell'affare), le risposte con il loro annuncio; un annuncio `done` di cui non si conosce la risposta si cancella 7 giorni dopo quella conferma, così un affare già cancellato non torna come confermato da una parte sola.
- **Fiducia** (BRD-01…BRD-03): ognuno scrive solo i propri record (NET-10, NET-11 per la ritrasmissione; `owner`); il contenuto di un annuncio (`kind`, `item`, `count`, `price`, `until`) non cambia dopo la prima scrittura e un annuncio ritirato resta ritirato (BRD-02, `locked`): per un altro prezzo o un'altra durata si ritira e se ne scrive uno nuovo; una risposta che arriva prima del suo annuncio aspetta (BRD-03, `wait`, come ORD-05, non contata contro il mittente; al massimo 10 minuti e 200 record). Non ci si risponde da soli né da un alt. Le dimensioni (448 e 320 byte, la stima di `Config.EstimateSize`, che conta anche i nomi dei campi) sono quelle di un record con GUID, prezzo e nota al massimo (M13.5; i 320 e 192 byte scritti prima non bastavano).
- **Un record che conferma dopo la scadenza non conta**: la conferma vale se il `time` del record non è dopo `until`.

### 6.2 L'affare con la doppia conferma

1. **Interesse**: chi vede un annuncio preme *Deal* e scrive la sua risposta `want` (e, se vuole, *Whisper*). L'autore vede "Carol wants this" nella riga.
2. **Lo scambio è nel gioco**: i due si incontrano e scambiano (commercio, posta, asta): l'addon non fa nulla (ECO-01).
3. **Due conferme**: l'autore preme *Deal done with Carol* (l'annuncio passa a `done` con `with` = Carol); Carol preme *Deal done* (la sua risposta passa a `done`). L'affare è **concluso** solo con **entrambe** (ECO-03); con una sola la riga dice "Confirmed by Alice, waiting for Carol" e l'annuncio **resta aperto** per tutti gli altri (criterio di M13.5). Ogni conferma è un secondo clic **Confirm**.
4. **Ripensamenti**: finché l'altra parte non ha confermato, ognuno ritira la propria conferma o il proprio interesse (`withdrawn`); dopo le due conferme l'affare è chiuso e nessuno lo riapre: il client non offre più passi, e chi riceve e ha tutte e due le conferme rifiuta (`locked`) una revisione che ne toglie una scritta oltre `Board.LOCK_GRACE` = 10 minuti dalla chiusura. Entro quei 10 minuti le due scritture si sono incrociate (il ritiro è partito prima che arrivasse la conferma dell'altro) e il ritiro vale su ogni client (SPEC-10 Q53). Un annuncio con una conferma dell'autore verso una persona che non conferma entro la scadenza scade come gli altri.

Un annuncio concluso mostra "Deal closed between Alice and Carol" per 7 giorni. Nessuna valutazione dei giocatori, nessuna storia degli affari oltre questi 7 giorni (SPEC-10 Q47).

### 6.3 La modalità *Board*

Due colonne di chip, *Selling* e *Buying* (o *All*), la ricerca per nome dell'oggetto, il chip *Only what I can help with* (gli annunci WTB di oggetti che il giocatore possiede, §5.4, e i WTS di oggetti nella sua lista della spesa o tra i suoi desideri). Riga: tipo (etichetta), oggetto, quantità, prezzo (il testo dell'autore, in mono), autore (online prima), scadenza, risposte. *New post* (tonale) apre la finestra; il pulsante pieno è *Post* lì dentro. Un clic su una riga la sceglie: la barra sotto la tabella ha i passi di chi guarda (*Deal*, *Deal done*, *Take back*, *Not interested*; per l'autore la scelta di **con chi**, *Deal done with <nome>*, *Take back*, *Withdraw post*), la nota, *Whisper* e *Hide posts*; ogni passo chiede un secondo clic. **Nessuna moderazione degli ufficiali** (come i gruppi e i raduni, SPEC-10 Q18 e Q24): l'autore ritira il suo annuncio; ognuno può **nascondere** gli annunci di un autore sul proprio computer (*Hide posts from <nome>*, `econ.hidden`, si annulla da *Settings*, card dei dati: *Show hidden board authors again*). Una riga avverte una volta: "Accord does not trade. Prices are what the author wrote; check the trade window." (resta finché il giocatore non preme *Got it*, `econ.boardWarned`).

### 6.4 Gli avvisi della bacheca

Modulo `board` (livello `normal`, chat e toast, interruttori `notify.board.off.<tipo>`; solo con il Centro azioni acceso):

| Tipo | A chi | Quando | Chiave |
|---|---|---|---|
| `want` | all'autore (l'account) | qualcuno risponde *Deal* a un proprio annuncio aperto | `<id annuncio>:want:<GUID>` |
| `confirm` | all'altra parte | l'altro conferma lo scambio: all'autore la conferma di chi ha risposto, a chi ha risposto la conferma dell'autore verso di lui | `<id annuncio>:confirm:<GUID di chi conferma>` |
| `expired` | all'autore | l'annuncio arriva alla scadenza senza chiudersi né essere ritirato | `<id annuncio>:expired` |

Una volta sola ciascuno (libro `Notify:Seen("board")`, anche dopo un `/reload`); la prima volta tutto ciò che c'è già conta come visto (NTF-04). Se la conferma arriva prima dell'interesse, esce solo la conferma. Nulla per le proprie azioni né per gli autori nascosti su questo computer. Senza il roster letto si aspetta il controllo successivo (i nomi). La scadenza la coglie il controllo di ogni minuto. Il clic apre l'annuncio nella bacheca.

## 7. Gli obiettivi di gilda (M13.9)

### 7.1 L'insieme `goals`

Un record per obiettivo, scritto dagli **ufficiali e dal Guild Master** (`Goals.WRITERS = "officers"`, un solo punto, SPEC-10 Q48), come le season (NET-12 con `authorAny`: resta valido se l'autore perde il grado):

| Campo | Valori | Note |
|---|---|---|
| id | `G:<n>` | `n` è l'ora della creazione in secondi, scelta da chi crea (due ufficiali non creano lo stesso id nello stesso secondo; se succede vince il più recente, `Store.Compare`) |
| `kind` | `items` \| `gold` | |
| `item` | itemID | solo con `items` |
| `target` | 1–100 000 pezzi, o oro in rame (da 1 a 1 000 000 oro, monete intere) | il traguardo |
| `start`, `ends` | giorni | `ends` da `start` + 1 a `start` + 180 |
| `title` | 1–40 byte | "Flasks for Naxxramas" |
| `note` | 0–120 byte | |
| `state` | `open` \| `cancelled` | un ufficiale annulla; *raggiunto* e *finito* non si scrivono (§7.2) |

`maxBytes = 448` (le stime di `Config.EstimateSize` contano anche i nomi dei campi: un record con titolo e nota al massimo arriva a circa 400; M13.9, in origine 384); al massimo `Goals.MAX_OPEN` = 5 obiettivi aperti per gilda (`Goals:Create` rifiuta oltre, `limit`). `start` è il giorno della creazione. Forma sbagliata: `owner`; un mittente che non è ufficiale: `authority`. Dopo la creazione cambiano solo `title`, `note`, `ends` (solo più avanti) e `state` (`locked` per il resto); un obiettivo annullato resta annullato. Due scritture della stessa `rev` seguono `Store.Compare`, così tutti i client tengono la stessa (anche due obiettivi creati nello stesso secondo). Si modificano e si annullano solo gli obiettivi aperti.

**Conservazione**: un record si cancella 90 giorni dopo la fine del giorno `ends`, o 90 giorni dopo l'annullamento. Conta solo il record, mai il momento in cui un client l'ha visto raggiunto: così tutti lo cancellano insieme e nessuno lo rimanda a chi l'ha tolto. La pagina mostra tra i chiusi quelli chiusi da non più di 90 giorni.

### 7.2 L'avanzamento, dai registri della banca

L'avanzamento **non si scrive**: ogni client lo calcola dai registri della banca che ha (SPEC-08 §8, `BankLog`, l'unione deterministica dei record di tutti gli autori), nelle righe di `Goals:List` e `Goals:Get`:

- **oggetti**: la somma delle voci `deposit` di quell'oggetto, su tutte le schede, con l'ora della voce nel giorno `start` o dopo e non oltre la fine del giorno `ends`;
- **oro**: la somma dei depositi di denaro (registro del denaro, scheda 0) nello stesso intervallo; prelievi e riparazioni **non** si sottraggono (SPEC-10 Q48): un obiettivo conta quanto la gilda ha dato, non il saldo.
- **Chiuso** quando l'avanzamento raggiunge `target` (*reached*, con il giorno della voce che lo ha raggiunto) o dopo il giorno `ends` (*ended*): lo decide ogni client dagli stessi dati, senza scrivere nulla nell'insieme (criterio di M13.9). Un registro letto dopo può ancora cambiare un obiettivo *ended* in *reached* se la voce cade dentro l'intervallo.
- **Memoria locale** (SPEC-10 Q56): i registri sono corti (`BankLog` tiene le 150 voci più recenti per record), quindi le voci che hanno raggiunto un obiettivo possono uscirne. Un client ricorda in `GuildKey:Data().econ.reached` (mai inviato) di averlo visto raggiunto: resta *reached* e mostra almeno il traguardo. Un client che non l'ha mai visto raggiunto può mostrare meno.
- **Chi ha contribuito**: per account, come le donazioni (BANK-11), visibile come la loro classifica (`BankLog.DONATIONS_VISIBLE_TO`, SPEC-10 Q5).
- **Stessi dati, stesso numero**: due client con gli stessi registri danno lo stesso avanzamento (il criterio "progress matches the logs"). Un membro che non vede una scheda non ne vede il registro (SPEC-08 §8): il suo avanzamento può essere **più basso** di quello di un ufficiale, e la riga lo dice ("Counted from the logs you can see: 3 of 5 tabs"; le schede della banca sono quelle che il gioco dichiara o la più alta di cui il client ha un record). Le ore del registro sono arrotondate (BANK-10): una voce vicina a `start` o a `ends` può cadere dalla parte sbagliata di un blocco; il tooltip dice "about".
- **Registro fermo**: la cattura avviene solo quando un membro con Accord apre la banca, e un registro invariato non si ripubblica. Una riga dice l'età del registro più recente che conta per l'obiettivo ("Newest bank log: 3 d ago"); con più di 7 giorni, o senza registri, la barra è attenuata.

### 7.3 La pagina *Goals*

Una **pagina della destinazione Economia** ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)), non una modalità di *Market*. Le chip *Open* e *Closed* (i chiusi degli ultimi 90 giorni); una `Widgets.DataTable` ordinabile (§9.9; al posto delle card, M13.9) con titolo, oggetto o oro, `340 / 500` con la percentuale e la sua `Widgets.ThinBar`, e i giorni che mancano o come si è chiuso. La riga scelta apre in basso i primi tre contributori, l'età del registro, le schede contate e la nota. Per gli ufficiali *New goal* (il pulsante pieno), *Edit* e *Cancel goal* con **Confirm**. La ricerca filtra titolo e oggetto. Un obiettivo di oggetti entra nella domanda (§4.1) per quanto manca. Un **avviso** `goals.reached` (livello `normal`, una volta per obiettivo, chiave `<id>`, solo se raggiunto negli ultimi 7 giorni) a tutti quando un obiettivo è raggiunto; senza il Centro azioni, una riga in chat. Il fornitore `goals` del Centro azioni non c'è (un obiettivo non chiede un'azione al singolo).

## 8. Domanda, desideri e bacheca: che cosa si vede accanto

- La **scheda del membro** (SPEC-05) aggiunge, con `econ` acceso, una sezione *Market*: i suoi ordini aperti come compratore e come artigiano (M13.2; un clic apre l'ordine), i suoi desideri (M13.3), i suoi annunci aperti (M13.5).
- Il **catalogo delle ricette** (SPEC-06 §2.4) dice per ogni ricetta quanti ordini aperti ha ("2 open orders", M13.2) e offre *Add to shopping list* (M13.4).
- La vista *Bank* non cambia: gli obiettivi stanno nella pagina *Goals* di Economia e leggono i suoi registri.

## 9. Le aste di gilda, da pari a pari (M13.10, dopo M14)

**Risposta del proprietario (2026-11-28, SPEC-10 Q49):** le aste si fanno, **senza un host**: ogni client calcola lo stesso vincitore dalle stesse offerte. Il passo nel codice viene **dopo M14** (dopo la `v0.14.0`, prima di M15). Il disegno di prima, con un ufficiale come host, non si fa.

**Fatto in M13.10** (`Data/Auction.lua`, `UI/Auctions.lua`, `Tests/test_auctions.lua`), con i numeri di SPEC-10 Q64 e la regola dei ritardi di Q78; entra nella `v0.15.0`.

### 9.1 Che cosa

- Un'**asta** è un annuncio della bacheca (§6) con un prezzo di partenza, un rilancio minimo e un'ora di fine. La mette **chi possiede l'oggetto** (un membro, o un ufficiale per un oggetto che ha preso dalla banca).
- Le **offerte** sono record sincronizzati come gli altri dati della gilda, ognuno con l'**ora del server** (`GetServerTime`, la stessa per tutti i client).
- Pagamento e consegna restano **a mano** (ECO-01): l'asta dice chi ha vinto e a quanto, e il venditore conferma lo scambio come un affare della bacheca (§6.2). L'addon non sposta mai oro né oggetti.
- Nessun host: il venditore **non deve essere online** durante l'asta, e nessun ufficiale ha l'ultima parola.
- **Niente GDKP** (SPEC-10 Q30): solo oggetti del venditore, mai loot di raid venduto per oro. Il modulo prende l'oggetto dalle borse del venditore (l'inventario di §5.4) e lo ricorda in una riga; un oggetto legato non si può mettere.

### 9.2 L'insieme `auction`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Asta | `A:<GUID>:<n>` | `item` (itemID), `count` (1–200), `start` (oro intero, 1–999999), `step` (rilancio minimo in oro, 1–99999), `ends` (ora del server), `note` (0–80 byte), `state` = `open` \| `withdrawn` \| `sold` \| `unsold`, `with` (GUID del vincitore, con `sold`), `price` (oro, con `sold`) | l'account del venditore | 416 |
| Offerta | `B:<GUID venditore>:<n>:<GUID>` | `amount` (oro intero), `at` (ora del server al clic), `state` = `bid` \| `done` | l'account del personaggio nell'id | 224 |

- Un'**offerta per offerente** e per asta: rilanciare è una revisione dello stesso record, con `amount` più alto e un `at` nuovo; un'offerta non si abbassa né si ritira (AUC-03).
- **Durata** da 1 ora a 3 giorni, **24 ore** di predefinito (`Auction.HOURS`); al massimo **3 aste aperte** per account e 20 revisioni all'ora per autore (`rate`). I record si cancellano 7 giorni dopo `ends` (o dopo la chiusura), le offerte con la loro asta.
- Il contenuto di un'asta (`item`, `count`, `start`, `step`, `ends`) non cambia dopo la prima scrittura (`locked`). Il venditore la **ritira** solo finché il suo client non ha visto offerte.
- **Forma** (M13.10): `ends` non oltre 72 ore (più `Auction.SKEW`) dal `time` del record; `withdrawn` solo con un `time` prima di `ends`, `sold` e `unsold` solo dopo; `with` e `price` solo con `sold`. Un'offerta ha `at` non oltre `time` + 30 s. Le dimensioni (416 e 224 byte) sono quelle di un record con GUID lunghi e tutti i campi al massimo: la stima di `Config.EstimateSize` dà 389 byte a un'asta così, oltre i 384 scritti prima (M13.10).
- **Ripensamenti del venditore**: finché l'affare non è concluso passa da *Sold to* a *Not sold* e indietro, anche al prossimo offerente (§9.3 punto 7); un'asta venduta o non venduta non torna aperta né ritirata (`locked`).
- **Dati locali** (`GuildKey:Data().econ.auc`, mai inviati): l'offerente a cui questo venditore ha venduto per ultimo (`tried`, §9.3 punto 7), l'ora d'arrivo delle offerte sentite di prima mano (`arrived`; una revisione con lo stesso `at` e lo stesso importo, cioè *Deal done* o *Take back* del vincitore, tiene l'arrivo di prima: review ECO-02), il vincitore fermato (`frozen`), gli avvisi dati senza il Centro azioni (`told`).

### 9.3 La regola, uguale su ogni client

1. **Offerte valide**: `amount` almeno `start`; `at` non dopo `ends`; non del venditore né di un suo alt.
2. **Vincitore**: l'offerta valida con l'`amount` più alto; a pari importo la più **vecchia** (`at` minore); a pari ora il **GUID** minore. Nessun caso resta aperto.
3. **Rilancio minimo**: il client di chi offre non manda un'offerta sotto la migliore che vede più `step`. Chi riceve **non** la scarta per il rilancio: la regola del punto 2 basta a dare a tutti lo stesso vincitore, anche quando due offerte si incrociano.
4. **Anti-retrodatazione**: un'offerta che arriva con `at` più di **30 s** nel passato rispetto all'ora del server di chi la riceve conta con l'ora di **arrivo** (`Auction.SKEW`); una con `at` più di 30 s nel futuro si rifiuta (`future`); una che arriva dopo `ends` con un'ora d'arrivo dopo `ends` non conta. Così non si vince dando un'ora finta. La regola vale per le offerte sentite **di prima mano su `GUILD`** (la trasmissione dal vivo dell'account dell'offerente); una che arriva in whisper (la sincronizzazione dopo un accesso) o da un ufficiale tiene il suo `at`: un client che era via non distingue una copia in ritardo da un'offerta in ritardo (SPEC-10 Q78).
5. **Assestamento**: per **5 minuti** dopo `ends` l'asta è *closing* (`Auction.SETTLE`) e accetta le offerte valide ancora in viaggio. Dopo, ogni client che **in questa sessione** ha avuto l'asta ancora aperta (un segno in memoria, azzerato a ogni accesso e `/reload`: ha sentito tutto l'assestamento, il recupero dell'accesso compreso) **ferma** il vincitore che ha calcolato e non lo cambia più (`econ.auc.frozen`); un client che era fuori alla fine (di solito il venditore, che non deve essere online) o che la riceve dopo calcola dalle offerte che ha dopo il recupero, mai da quelle che aveva all'uscita (review ECO-01), finché il record del venditore non lo allinea.
6. **La parola del venditore**: il venditore, quando apre l'asta chiusa, vede il vincitore e preme *Sold to <nome>* (`sold`, `with`, `price`) oppure *Not sold* (`unsold`). Da quel record in poi ogni client mostra il vincitore **del venditore**: se un client, per un messaggio perso, aveva calcolato altro, si allinea. Il vincitore conferma con *Deal done* (la sua offerta passa a `done`). L'affare è **concluso** solo con le due conferme, come in §6.2 (ripensamenti entro `Board.LOCK_GRACE`, SPEC-10 Q53).
7. **Il prossimo offerente** (issue #469, revisione M-09, SPEC-10 Q268): dopo *Not sold* il venditore ha, oltre a *Sold to <vincitore>*, un secondo *Sold to <nome>* per il **prossimo**: la prima offerta valida, nell'ordine del punto 2, **sotto** quella del vincitore, o sotto quella a cui ha venduto per ultimo se è più in basso (`econ.auc.tried`, solo sul computer del venditore), mai di un personaggio dello stesso account del vincitore o di quello. Il prezzo è l'offerta di quel membro. Così dopo un altro *Not sold* si passa a quello dopo; rivendere al vincitore fa ripartire l'ordine. Un'offerta non si ritira (AUC-03): *Take back* toglie solo la conferma. Il record è un **normale** `sold` con `with` e `price`: nessuno stato né campo nuovo, quindi un client più vecchio lo mostra come una vendita qualunque e il prossimo offerente vi riceve *You won* e può premere *Deal done*. Un venditore su un altro computer non ha `tried` e riparte da sotto il vincitore.

Senza nessuna asta-lampo: niente proroga negli ultimi minuti, niente offerte automatiche, niente depositi, niente penali.

### 9.4 Regole di fiducia (AUC-01…AUC-05)

- **AUC-01**: ognuno scrive solo i propri record (NET-10, NET-11 per la ritrasmissione; `owner`).
- **AUC-02**: il contenuto di un'asta è bloccato; un'asta ritirata o chiusa non si riapre (`locked`).
- **AUC-03**: un'offerta solo sale; una revisione con `amount` più basso o con `at` più vecchio si rifiuta (`locked`).
- **AUC-04**: un'offerta che arriva prima della sua asta aspetta (`wait`, come BRD-03: al massimo 10 minuti e 200 record, non contata contro il mittente).
- **AUC-05**: le ore (`at`, `ends`) si controllano con l'ora del server di chi riceve (§9.3 punto 4), mai con l'ora del computer.
- **AUC-06** (#469): un record `sold` si prende solo se chi riceve ha l'offerta di `with` per quell'asta, con `amount` almeno `price` (un rilancio che il venditore non ha visto la rende solo più alta) e `at` non dopo `ends`; `price` non è sotto `start` (`owner`). Finché l'offerta non c'è il record **aspetta** (`wait`, come AUC-04, non contato contro il mittente) e si riprova quando arriva. Un client che non ha ancora l'asta prende insieme l'offerta in attesa e il record. I client rilasciati prima non fanno questo controllo.

### 9.5 La pagina e gli avvisi

- Le aste sono un chip *Auctions* della bacheca (§6.3): riga con oggetto, quantità, offerta migliore e offerente, offerte, tempo che resta (*closing* nei 5 minuti), venditore. *New auction* apre il modulo; *Bid* chiede l'importo (precompilato con la migliore più `step`) e un secondo clic **Confirm**. Sotto la domanda di conferma una riga dice quanto ha il personaggio ("You have 12g 50s on this character", `GetMoney`), nel colore di avviso se l'offerta è più alta: **non blocca** (un'offerta è una promessa), non si invia, e manca se il client non dice l'oro (issue #468).
- **Il modulo** (M13.10): l'oggetto si sceglie da un elenco degli oggetti **non legati** delle borse 0–5 (`ContainerItemInfo.isBound` del dump; un client che non lo dice conta lo slot come libero [verify]); quantità fino a quella nelle borse, ore (1–72, 24), partenza e rilancio minimo in oro intero, nota. *Start auction* è il pulsante pieno. Errori: `bound`, `bags`, `start`, `step`, `hours`, `limit` (3 in corso).
- **La barra** dell'asta scelta: l'importo e *Bid* per chi offre; *Withdraw auction* (solo senza offerte), *Sold to <nome>* e *Not sold* per il venditore (dopo *Not sold* anche *Sold to <prossimo>*, con nome e prezzo nella domanda di conferma); *Deal done* e *Take back* per il vincitore; *Whisper*. Ogni passo chiede **Confirm**. La scheda del membro mostra le sue aste in corso nella sezione *Market*.
- Avvisi (SPEC-13), una volta ciascuno: al **venditore** per una **nuova offerta** sulla sua asta, a chi è stato **superato**, al **vincitore** alla fine dell'assestamento, al **venditore** quando l'asta è chiusa e attende *Sold*. Una riga nel Centro azioni per il venditore e il vincitore finché l'affare non è concluso.
- Gli avvisi sono del modulo `auctions` (chat e toast; tipi `bid`, `outbid` una volta per revisione della propria offerta, `won`, `ended`), che *Settings* spegne uno per uno; senza il Centro azioni sono righe in chat. `bid` ha **una voce per asta finché non è letta** (chiave `<id>:bid`, NTF-07): le offerte successive aggiornano la voce con la migliore, senza uscire di nuovo; dopo la lettura una nuova offerta migliore ne apre un'altra. Il Centro azioni ha il fornitore `auctions` (`sell:` e `wait:` per il venditore, `won:` per il vincitore). Ogni 60 s un controllo dell'ora (`Auction.TICK`) fa scattare la fine e l'assestamento anche senza messaggi nuovi.
- Una riga avverte una volta: "Accord does not trade. Bids are promises; pay and hand over in the game."

### 9.6 Interruttore, riepilogo, traffico

- Un interruttore suo, `auctions`, spento finché il passo non è finito e i suoi test passano; acceso alla fine di M13.10, entra nella `v0.15.0`. Vale solo con `econ` acceso (`Features.REQUIRES`): le aste sono parte della bacheca.
- L'insieme `auction` non esiste per nessun client già rilasciato: per SPEC-02 §4 ha un **tipo di riepilogo suo** (`au` nel `HELLO` e nel `DIGEST`, `aub` nel `BHELLO`), mai `ec` né `"extra"`. Si manda solo con `auctions` acceso. Un client più vecchio non riceve, non chiede e non rifiuta nulla (test con un client `v0.14`). Nel riepilogo la chiave di un autore è `"^" .. GUID`; il `BHELLO` ha 1 blocco (`Sync.AU_BLOCKS`).
- **Traffico**: un'asta circa 220 B sul filo, un'offerta circa 130 B. Un'asta vivace di 20 offerte in un giorno sono meno di 3 KB per la gilda; qualche asta alla settimana: meno di **1 B/min** per client. Il simulatore misura un'asta con 30 offerenti negli ultimi 5 minuti contro il budget di SPEC-09 §7.

### 9.7 Test (M13.10)

`Tests/test_auctions.lua`: lo stesso vincitore su tre client che ricevono le offerte in ordini diversi (criterio); pari importo e pari ora; un'offerta retrodatata conta con l'ora d'arrivo; una futura si rifiuta; una dopo la fine scartata, una in viaggio durante l'assestamento accettata; il record *Sold* del venditore allinea un client che aveva perso un'offerta; le due conferme; un'offerta solo sale; il venditore e i suoi alt non offrono; ritiro solo senza offerte; proprietario, forma, ritmo, offerta prima dell'asta; un client `v0.14` senza l'insieme; interruttore spento; traffico.

Per il prossimo offerente (#469): l'ordine, a pari importo e ora, gli alt del vincitore, un *Take back*; solo il venditore; vendite false o senza offerta rifiutate; il record prima della sua offerta, anche su un client nuovo; un record con i soli campi di prima; gli avvisi e *Deal done*; tra client, anche uno che era via.

## 10. Traffico

### 10.1 Stima

Per la gilda di 50 client di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Parte | Dove viaggia | Stima |
|---|---|---|
| Lista della spesa, inventario, materiali, prezzi, domanda, avanzamento degli obiettivi | da nessuna parte | 0 |
| `orders` | `GUILD`, riepilogo `ec` | un ordine circa 200 B sul filo, la parte circa 120 B; ogni ordine 3–5 revisioni in tutto; qualche ordine al giorno per gilda: meno di **2 B/min** per client |
| `wish` | `GUILD`, riepilogo `ec` | un record da 100 a 900 B; scritto da un clic (o da *Ask the guild*): meno di **1 B/min** |
| `board` | `GUILD`, riepilogo `ec` | un annuncio circa 180 B, una risposta circa 100 B; qualche annuncio al giorno: meno di **2 B/min** |
| `goals` | `GUILD`, riepilogo `ec` | qualche record al mese: trascurabile |
| Riepilogo `ec` | `HELLO`, `BHELLO`, `DIGEST` | 11 byte per autore che ha record di M13, solo da chi ha `econ` acceso |

**Il primo scambio.** Il giorno in cui si accende `econ` nessun record di M13 esiste: nascono dai clic, sparsi nei giorni dopo. M13 **non si somma** ai primi scambi di M10–M12 e il limite **non sale** (ECO-07): a gilda allineata la media al massimo **450 B/min** e il client più carico **2 KB/min**; per il primo scambio restano i tetti accettati con SPEC-10 Q26 e Q39 ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)).

### 10.2 Il riepilogo `ec`

Gli insiemi `orders`, `wish`, `board` e `goals` non esistono per nessun client già rilasciato (fino alla `v0.12.0`): per la regola di SPEC-02 §4 ("un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente") hanno un **tipo di riepilogo loro**, uno solo per i quattro (chiave di `"$" .. GUID`), in `ec` del `HELLO` e del `DIGEST` e in `ecb` del `BHELLO` (1 blocco), come il catalogo delle ricette (`rc`). Si manda solo con `econ` acceso (anche vuoto, così chi conosce gli insiemi si distingue da chi no); invio, richiesta e ritrasmissione sono quelli di §4.2 e §4.3. I quattro insiemi nascono insieme in `v0.13.0` e si accendono insieme: un insieme che arriva dopo (le aste di M13.10) ha un riepilogo suo (`au`, §9.6).

### 10.3 Misure

Ogni passo che scrive un insieme lo misura nel simulatore (`Tests/test_sync_sim.lua`, lo scenario di M10.8: 50 client, 45 minuti, accessi e uscite), con un carico più alto del reale: M13.2 un ordine nuovo ogni 5 minuti per tutta la gilda con tutti i passaggi; M13.3 un desiderio cambiato ogni 3 minuti; M13.5 un annuncio ogni 3 minuti e una risposta ogni 5. Il test fa rispettare i limiti di sopra e controlla che un client senza `econ` non riceva né mandi nulla di M13 oltre ai `REC` su `GUILD`, che ignora.

**M13.2, misurato** (`Tests/test_orders.lua`, 9 ordini con tutti i 45 passaggi, nota e prezzo al massimo): in media **328 B/min** per client (283 senza ordini), il client più carico **1573 B/min** (859): dentro i limiti. Un `BHELLO` con tutti i riepiloghi, per 1000 autori, è di **509 B** su 512: un riepilogo in più (le aste di M13.10) vorrebbe prima spazio.

**M13.3, misurato** (`Tests/test_wishlist.lua`, 15 liste da 30 voci con quantità al massimo scritte durante lo scenario): in media **267 B/min** per client (253 senza desideri), il client più carico **1197 B/min** (868): dentro i limiti.

**M13.10, misurato** (`Tests/test_auctions.lua`, un'asta con 30 offerte nei suoi ultimi 5 minuti e un'asta nuova ogni 6 minuti, un client su dieci con `auctions` spento): in media **334 B/min** per client (310 senza le aste), il client più carico **1658 B/min** (851): dentro i limiti. Un `BHELLO` di 1000 autori con tutti i riepiloghi, `aub` compreso, è di **545 B** su 640.

**M13.5, misurato** (`Tests/test_board.lua`, 15 annunci con prezzo e nota al massimo e 6 risposte durante lo scenario): in media **304 B/min** per client (248 senza la bacheca), il client più carico **1122 B/min** (726): dentro i limiti.

## 11. *What I share*, aspetto, diagnostica, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), con `ShareModel.Add` e `def.feature = "econ"`:
  - **Craft orders** / *Ordini di crafting* (`orders`): a chi *the whole guild*; il contenuto: i propri ordini e le proprie parti di artigiano, con stato, prezzo e nota; nessun interruttore (gli ordini si fanno con un clic);
  - **Wishlist** / *Lista dei desideri* (`wish`): *the whole guild*; le voci con quantità e scadenza;
  - **Buy and sell posts** / *Annunci compro/vendo* (`board`): *the whole guild*; gli annunci e le risposte;
  - **Bags, bank and mail counts** / *Conteggi di borse, banca e posta*: *only on this computer*; la nota dice: "Your alts' counts stay on this computer. Ask the guild and Ask the bank send only the missing materials.";
  - **Shopping list** / *Lista della spesa*: *only on this computer*;
  - **Auction prices** / *Prezzi d'asta* (`prices`): *only on this computer*; la nota dice: "The prices Accord reads at the auction house (your scan, what you browse) stay on this computer, per realm and faction." (§5.7);
  - **Auctions and bids** / *Aste e offerte* (`auction`, M13.10, con l'interruttore `auctions`): *the whole guild*; le aste e le offerte;
  - per gli ufficiali, **Guild goals** / *Obiettivi di gilda* (`goals`): *the whole guild*.
- **Aspetto**: tutto secondo [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). Le modalità della vista *Market* sono una fila di chip; i filtri sono chip; ogni tabella è una `Widgets.DataTable` con la riga scelta in `secondary-container`; al più **un pulsante pieno** per vista o dialog (*Place order*, *Post*, *New goal*); i pulsanti ripetuti sulle righe sono tonali (32 punti); le barre *posseduti/necessari* e degli obiettivi sono `Widgets.ThinBar`; lo stato di un ordine ha il suo token (`accent-text` *requested*, `text-2` *accepted* e *in progress*, `ok` *ready* e *delivered*, `text-3` *cancelled*), quello di un annuncio pure (`accent-text` aperto, `ok` concluso, `text-3` ritirato o scaduto); le etichette *WTS* e *WTB* sono badge informativi (16 % della tinta, non `err`); le conferme (*Confirm*, *Ask the guild*) sono dialog. `Tests/test_ui_m3.lua` apre le pagine nuove.
- **`/accord debug`**: per `orders`, `wish`, `board` e `goals` il numero di record e i rifiuti per motivo; per l'inventario quante parti e personaggi sono letti, se la posta è parziale; per i materiali quante ricette sono in cache e quante il gioco non ha dato, e i nomi dei campi dello schema visti (come i campi di `GetRecipeInfo`, SPEC-06 §1.5); per i prezzi quanti ce ne sono per questo reame e fazione, quanti insiemi, l'età dell'ultima scansione, le scansioni chieste e rifiutate e i prezzi visti sfogliando. Mai nomi, GUID, oggetti o testi (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, solo con `econ` acceso): M13.2 cinque ordini in stati diversi (uno con la consegna confermata da una parte sola); M13.3 tre liste dei desideri; M13.4 una lista della spesa di tre ricette con un intermedio, un inventario inventato di due personaggi e una banca di gilda, senza prezzi (nella demo non si legge né si scrive nessun prezzo vero); M13.5 sei annunci e un affare a metà; M13.9 due obiettivi, uno raggiunto. Nella demo nulla si manda e l'inventario vero non si tocca.
- **Backup** (M7.5): nessuna parte di M13; ordini, desideri, annunci e obiettivi tornano dalla sincronizzazione (li tengono gli altri client).

## 12. Test per passo

| Passo | File | Casi |
|---|---|---|
| M13.2 | `Tests/test_orders.lua` | solo il compratore scrive l'ordine e solo l'artigiano la sua parte, anche contro un client falsificato e un ufficiale (ORD-01); contenuto bloccato e passaggi solo in avanti (`locked`); la parte che arriva prima dell'ordine aspetta (`wait`); gli stati ricavati, uguali su ogni client; *delivered* solo con le due conferme, una sola resta *ready* (criterio); scadenza di un *requested* e di un ordine con `by`; chi esce dalla gilda; i promemoria di M3 offerti come ordini, mai pubblicati da soli, una volta (criterio); limiti e ritmo; righe del Centro azioni e avvisi una volta; nessuna funzione che sposta oggetti o oro chiamata (ECO-01); traffico (§10.3); interruttore spento |
| M13.3 | `Tests/test_demand.lua`, `Tests/test_wishlist.lua` | i materiali dal gioco finto (campi mancanti, cache, build nuova, lettura alla scansione); la domanda somma ordini aperti e obiettivi e cambia quando un ordine si chiude (criterio); materiali sconosciuti contati a parte; una voce dei desideri scade da sola (criterio); forma, proprietario, ritmo; *I have some* non manda nulla; traffico; interruttore spento |
| M13.4 | `Tests/test_inventory.lua`, `Tests/test_shopping.lua` (con i casi dei materiali e di `MakerOf`; la lettura del gioco finto con campi mancanti, la cache e la build nuova restano in `Tests/test_demand.lua` di M13.3), il client finto `Tests/mock/82_containers.lua` | posseduti giusti per le borse, la banca e un alt (criterio), con la posta e senza, con un alt di un altro reame che non conta; banca di gilda solo nella sua colonna; posta parziale e in contrassegno; lettura dopo `BAG_UPDATE_DELAYED`; materiali dal gioco finto con i campi del client moderno e con campi mancanti; cache e build nuova; la scomposizione cambia i totali (criterio), solo la parte mancante, 4 livelli, nessun giro; *Ask the guild* scrive solo i mancanti; *Ask the bank* compila solo ciò che manca e la banca mostra (criterio); prezzi propri con una casa d'aste finta (`Tests/mock/83_auctionhouse.lua`): la scansione avviata dal giocatore e mai da sola, il prezzo più basso per unità, una scansione ogni 15 minuti anche dopo un `/reload`, il ripiego su ciò che si sfoglia e sulle *commodity*, la casa d'aste chiusa a metà, mai una funzione che compra, offre, mette all'asta o annulla; inventario mai in un record o in un messaggio; interruttore spento |
| M13.5 | `Tests/test_board.lua` | un affare confermato da una parte sola resta aperto (criterio); concluso con le due conferme e non si riapre; ritiro prima della seconda conferma, anche incrociato con la conferma dell'altro; gli annunci scadono da soli (criterio); proprietario, forma, ritmo, risposta prima dell'annuncio; contenuto bloccato; un client di prima di M13 non riceve né chiede né rifiuta nulla; non ci si risponde da soli; nascondere un autore; traffico; interruttore spento |
| M13.10 | `Tests/test_auctions.lua` | i casi di §9.7: lo stesso vincitore in tre ordini e tra client del simulatore (criterio); pari importo e pari ora; l'offerta retrodatata conta all'arrivo, quella inoltrata da un ufficiale tiene `at` (Q78); futura rifiutata; dopo la fine scartata, in viaggio nell'assestamento accettata; il vincitore fermato e il record *Sold* che allinea; le due conferme e `LOCK_GRACE`; solo sale; venditore e alt; ritiro solo senza offerte; proprietario, forma, dimensioni, ritmo, attesa; oggetti legati e borse; avvisi una volta e Centro azioni; il chip e il modulo; `au` e `aub`, un `BHELLO` con tutti i riepiloghi; un client `v0.14`; interruttore spento (anche con `econ` spento); traffico |
| M13.9 | `Tests/test_goals.lua` | l'avanzamento è la somma dei depositi dei registri nell'intervallo (criterio), uguale per due client con gli stessi registri; prelievi non sottratti; chiuso quando raggiunto o alla fine (criterio); un membro che vede meno schede; solo ufficiali scrivono (`authority`); al massimo 5 aperti; l'avviso una volta; interruttore spento |

## 13. Cosa resta da verificare nel client

Nella prova di M13.11 (`docs/checklists/M13.md`):

- il criterio di uscita: un membro ordina un crafting, l'artigiano lo accetta e tutti e due lo segnano consegnato; un obiettivo di gilda mostra l'avanzamento dai registri della banca;
- `C_TradeSkillUI.GetRecipeSchematic` su Forever: se risponde, con quali campi (`reagentSlotSchematics`, `quantityRequired`, `reagentType`, `outputItemID`, `quantityMin`), per le ricette non imparate, con la finestra della professione chiusa, e per una professione che il personaggio non ha (SPEC-10 R21, Q45);
- le borse e la banca: gli indici delle borse della banca su Forever (`Characterbanktab`, le borse 6–12 o `CharacterBankTab_1`…), la banca dell'account (`Accountbanktab`) se esiste, e che `PLAYER_LOGOUT` lasci il tempo di salvare le borse;
- la posta: la firma di `GetInboxItem` globale, il contrassegno in `GetInboxHeaderInfo`, il limite dei messaggi mostrati e `MAIL_INBOX_UPDATE` dopo che si toglie un oggetto (SPEC-10 R22);
- la scansione dei prezzi su Forever: che `C_AuctionHouse.ReplicateItems` risponda con `REPLICATE_ITEM_LIST_UPDATE`, l'indice da 0 di `GetReplicateItemInfo`, che un rifiuto (entro 15 minuti da un'altra scansione) sia silenzioso, il nome della finestra `AuctionHouseFrame`, e il `minPrice` per unità dei risultati sfogliati (R24);
- la doppia conferma di un affare e di un ordine tra due computer, con un `/reload` in mezzo;
- i registri della banca per un obiettivo: un deposito fatto da un membro compare nell'avanzamento dopo la visita di chi ha Accord, e le ore arrotondate ai bordi dell'intervallo (R23);
- che nessuna finestra del gioco (commercio, posta, asta, ordini di crafting del gioco) si apra o cambi per M13;
- l'aspetto della vista *Market*, della pagina *Shopping list* e delle loro finestre nei tre temi.
- le aste (M13.10, nella prova della `v0.15.0`): `ContainerItemInfo.isBound` su Forever (un oggetto legato non compare nel modulo), un'asta tra tre computer con offerte nell'ultimo minuto e un `/reload` durante l'assestamento, il *Sold* del venditore e il *Deal done* del vincitore, gli avvisi, e il chip *Auctions* con la sua barra nei tre temi (che i chip della bacheca stiano in una riga).
- la vendita al prossimo offerente (#469): dopo *Not sold* i due *Sold to* nella barra (che stiano in una riga), la domanda con nome e prezzo, e l'avviso *You won* e *Deal done* del prossimo, anche con la versione di prima.

Il sistema degli ordini di crafting del gioco (`C_CraftingOrders`, nel dump) **non si usa**: piazzare un ordine lì muove oro e materiali (ECO-01), e non si sa se su Forever è attivo (`ShouldShowCraftingOrderTab`); gli ordini di Accord sono solo della gilda.
