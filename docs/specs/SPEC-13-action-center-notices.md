# SPEC-13: Centro azioni e avvisi

Specifica della milestone M9 ([roadmap](../roadmap/M9-action-center.md)): un solo posto per ciò che aspetta il giocatore (**Centro azioni**), una cronologia degli avvisi con le **ore di quiete** e un **riepilogo all'accesso**; un **cercagruppi solo per la gilda** con candidature e inviti; la tabella degli **addon della gilda**. Ogni sezione dice il passo che la realizza; i passi M9.2–M9.9 non hanno scelte di progetto da fare oltre a queste. Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q17–Q19): il proprietario le ha accettate come proposte (2026-11-25).

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana nel file di lingua `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`); le **ore di quiete** sono ore locali del computer del giocatore (`date("*t")`), perché il giocatore pensa nel proprio fuso.

## 1. Moduli, interruttori, dati locali

### 1.1 Interruttori

Una release non porta funzioni a metà (decisione del proprietario, 2026-11-25, [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua)). M9 aggiunge tre interruttori, **spenti** dal passo che aggiunge il codice fino al passo M9.10, che li ha **accesi** prima di `v0.9.0` (la tabella dice che cosa succede da spenti):

| Interruttore | Passi | Spento vuol dire |
|---|---|---|
| `actions` | M9.2–M9.5 | nessuna vista *Action Center*, nessun avviso nuovo (gli avvisi della banca di M5 restano come oggi, §3.2), nessun riepilogo, nessuna ora di quiete |
| `groups` | M9.6–M9.8 | nessuna vista *Groups*; l'insieme `groups` non si accetta né si manda (`Store.SETS.groups.feature = "groups"`); `GAPP` e `GASK` si ignorano |
| `census` | M9.9 | nessuna vista *Guild addons*; l'insieme `addons` non si accetta né si manda; nessuna riga in *What I share* |

Come per `raid`, i moduli chiedono `Features.On(nome)` quando agiscono, mai una volta al caricamento; i test accendono l'interruttore; `Tests/test_features.lua` controlla che spento non si veda e non si mandi nulla.

### 1.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/Actions.lua` | il Centro azioni: registro dei fornitori, elenco ordinato (§2) | M9.2 |
| `Data/Notify.lua` | avvisi: livelli, cronologia, uscite, ore di quiete, contro le inondazioni (§3, §4) | M9.3, M9.4 |
| `Data/Digest.lua` | riepilogo all'accesso (§5) | M9.5 |
| `Data/GroupActivities.lua` | la tabella delle spedizioni e delle incursioni (§6.4) | M9.6 |
| `Data/Groups.lua` | annunci, candidature, inviti, `GASK` (§6) | M9.6 |
| `Data/GameFinder.lua` | l'annuncio privato nel Group Finder del gioco (§7) | M9.8 |
| `Data/Census.lua` | censimento degli addon (§8) | M9.9 |
| `UI/Actions.lua`, `UI/Toast.lua` | la vista *Action Center* (pagine *Inbox* e *Notices*), il toast | M9.2, M9.3 |
| `UI/GroupsModel.lua`, `UI/Groups.lua` | la vista *Groups*: la logica senza cornici e le cornici | M9.7 |
| `UI/GuildAddons.lua` | la vista *Guild addons* | M9.9 |

`Config.VIEWS` aggiunge `actions`, `groups`, `addons`. Comandi: `/accord inbox`, `/accord groups`, `/accord addons` (aprono la vista; con l'interruttore spento rispondono come un comando sconosciuto).

### 1.3 Eventi del Bus

`ACTIONS_CHANGED()` (l'elenco del Centro azioni è cambiato), `NOTICE_POSTED(entry)` e `NOTICES_CHANGED()` (cronologia), `GROUPS_CHANGED(id)` (un annuncio), `APPLICANTS_CHANGED(id)` (le candidature di un annuncio, sul client del capo o del candidato), `CENSUS_CHANGED()`. Si aggiungono all'intestazione di `Core/Bus.lua`.

### 1.4 Impostazioni (schema 4; la 5 è in §3.7)

`Config.SCHEMA_VERSION` passa a 4; la migrazione dell'account aggiunge, solo dove mancano:

| Chiave | Tipo e predefinito | Sezione |
|---|---|---|
| `account.settings.notify` | tabella `{ [modulo] = { chat, toast, sound, off = { [tipo] = true } } }`, predefiniti di §3.2 | §3.2 |
| `account.settings.quiet` | `{ on = false, from = 23, to = 8, instances = true }`, ore intere 0–23, `from ≠ to` | §4 |
| `account.settings.groupFilter` | `{ kinds = {}, fits = true, roles = {} }` (i filtri salvati della vista Groups) | §6.10 |

`account.settings.notifyOfficer` e `notifyDecision` (M5) **restano** con lo stesso nome e lo stesso predefinito: sono i due interruttori dei tipi della banca (§3.2). La migrazione del personaggio crea `char.groups = { next = 0, apps = {}, mine = {} }` (§6.5; `game`, l'id dell'annuncio della gilda messo anche nel Group Finder del gioco, si aggiunge con M9.8, §7.3, senza migrazione; con M9.8 anche `account.gameFinder = { build, state }`; `guild` con la prima gilda: un'altra gilda svuota `apps` e `mine`).

## 2. Centro azioni (M9.2)

Una vista con le cose che **aspettano il giocatore**. Non salva nulla di suo: ogni riga viene, ogni volta, da un **fornitore** che legge i dati del proprio modulo. Una cosa risolta nella sua vista sparisce perché il fornitore non la restituisce più.

### 2.1 Il fornitore

`Actions:Register(id, def)`; `id` è un nome breve (`bank`, `craft`, `officer`, `groups`, …), `def`:

| Campo | Significato |
|---|---|
| `label` | chiave del testo del fornitore (chip del filtro, tooltip) |
| `order` | ordine tra fornitori a parità di urgenza e ora |
| `events` | eventi del Bus dopo cui rileggere (per esempio `STORE_CHANGED`, `OPS_CHANGED`, `ROLE_CHANGED`) |
| `feature` | facoltativo: il nome di un interruttore di `Features`; spento, il fornitore non c'è |
| `visible()` | facoltativo: `false` = il fornitore non c'è per questo personaggio (per esempio i soli ufficiali) |
| `items(now)` | restituisce l'elenco delle righe |

Una **riga**: `{ key, urgency, time, title, detail, who, open, dismiss, quick }`:

- `key` (stringa, al massimo 64 caratteri) unica nel fornitore; `urgency` 3, 2 o 1 (§2.2); `time` = l'ora del server da cui la cosa aspetta (apertura della richiesta, arrivo della candidatura);
- `title` (al massimo 80 caratteri) e `detail` (facoltativo, 120) già nella lingua dell'interfaccia; `who` facoltativo, il nome da mostrare (tagliato con i puntini, SPEC-11 §6.6); `mark` facoltativo (stringa o numero), che cambia quando cambia la cosa stessa (§5.4);
- `open()` apre la vista che risolve la riga (sempre presente); `dismiss()` solo per i **promemoria locali** (§2.3, `craft`), che il giocatore chiude a mano;
- `quick` facoltativo: l'**azione rapida** della riga (§2.5, issue #490).

Regole:

- **ACT-01** `items` legge e basta: non scrive record, non manda messaggi, non stampa. Un errore si prende con `pcall`: il fornitore si salta in quell'aggiornamento e l'errore va in `/accord debug` (come il Bus).
- **ACT-02** Al massimo **50 righe per fornitore**: oltre, le prime 50 secondo §2.2 più una riga `and N more` che apre la stessa vista. Al massimo 200 righe in tutto.
- **ACT-03, intervallo** (2026-12-06): in una raffica di eventi l'elenco si ricalcola al massimo ogni `Actions.MIN_GAP` (30 s dal 2026-12-06, prima 10); il primo evento dopo una pausa resta a 0,5 s e i clic del giocatore ricalcolano subito. Nel rapporto del proprietario c'erano 87 ricalcoli in 280 secondi. Allo stesso modo il riepilogo all'accesso (§5) durante il recupero si rilegge al massimo ogni `Digest.REFRESH_MIN` (20 s); l'ultima lettura, a 150 s, non cambia. I test offline tengono i due valori a 0. La fotografia del riepilogo, rinnovata ogni 5 minuti, rilegge i registri della banca solo se un record `bank` è cambiato (2026-12-06).
- **ACT-03** L'elenco si ricalcola dopo un evento di `events` (raccolti per 0,5 s), al cambio di ruolo o di gilda, all'apertura della vista e ogni 60 s (le urgenze che dipendono dall'ora). Emette `ACTIONS_CHANGED` solo se l'elenco è cambiato (impronta di chiavi, urgenze e titoli).
- **ACT-04** Il Centro azioni non risolve nulla da sé: il clic apre la vista del modulo, dove il giocatore agisce. Fanno eccezione solo `dismiss()` dei promemoria locali e l'**azione rapida** (§2.5), che chiama la funzione della pagina del modulo: il Centro azioni non ha una sua strada per fare nulla.

### 2.2 Urgenza e ordine

| Urgenza | Nome | Quando |
|---|---|---|
| 3 | *Now* / *Adesso* | qualcuno aspetta ora ed è online (un candidato al proprio gruppo), o la cosa scade entro 24 ore |
| 2 | *To do* / *Da fare* | tocca al giocatore (una richiesta in banca da decidere o consegnare, azioni manuali in coda) |
| 1 | *Reminder* / *Promemoria* | il giocatore aspetta gli altri, o è solo da ricordare |

Ordine: urgenza decrescente, poi `time` crescente (chi aspetta da più tempo prima), poi `order` del fornitore, poi `key`. Il **numero** della vista (il distintivo della scheda, `Shell.BadgeText`, e la riga del tooltip del Compartment `Action Center: N to do`) conta le righe di urgenza 2 e 3.

### 2.3 I fornitori di M9.2

| Fornitore | Chi | Righe | Urgenza | Apre | Sparisce quando |
|---|---|---|---|---|---|
| `bank` (`Data/BankInbox.lua`) | ufficiali e GM | ogni richiesta **aperta** (`Bank request: <oggetto> x<n>`, `who` = richiedente, `time` = apertura) e ogni richiesta **approvata** non ancora consegnata (`Deliver: …`) | 2 | la casella della banca (*Inbox*) su quella richiesta | è decisa, consegnata, annullata o scade |
| `bank` | il richiedente (ogni membro) | le **proprie** richieste aperte o approvate (`Waiting for an officer` / `Approved`) | 1 | l'Inbox della banca sulle proprie richieste | è chiusa |
| `craft` (`Data/Recipes.lua`) | chi ha chiesto | ogni richiesta di crafting fatta con *Request craft* (`CRAFT_REQUESTED`) negli ultimi 7 giorni: `You asked <nome> to craft <ricetta>` | 1 | l'elenco delle ricette di quel membro | il giocatore la chiude (*Done*, `dismiss`) o dopo 7 giorni |
| `setup` (`Data/FirstRun.lua`, #451) | ufficiali e GM | una riga: `Set up Accord for your guild`, con la prossima pagina di configurazione ([SPEC-04 §8.2](SPEC-04-ui-guild-tab-shell.md#82-la-riga-degli-ufficiali-nel-centro-azioni)) | 2 | quella pagina | non resta nessun passo, la gilda ha profilo e fonte, o *Done* |
| `recipes` (`Data/RecipeScan.lua`, 2026-11-28) | ogni membro | ogni propria professione primaria senza un record `recipes` di questo personaggio: `Open your <professione> window once` ([SPEC-06 §1.3](SPEC-06-professions-recipes.md#13-la-scansione-delle-proprie-ricette-datarecipescanlua)) | 1 | la finestra della professione del gioco, se il client lo consente | la finestra è stata letta, o il giocatore la chiude (*Done*) |
| `officer` (`Data/OfficerOps.lua`) | ufficiali e GM (`Officer.CanSee("inactivity")`) | le azioni manuali **aperte** della propria coda, **una riga per tipo** con il numero (`3 promotions to do in the game`) | 2 | la pagina *Queue* | la coda di quel tipo è vuota |
| `officer` (`Data/Absence.lua`) | ufficiali e GM | ogni assenza dichiarata il cui rientro è oggi o negli ultimi 3 giorni: `<nome> is back (away until <data>)` | 1 | la pagina *Inactive* | 3 giorni dopo il rientro |
| `officer` | il membro stesso | la **propria** assenza che finisce entro 3 giorni: `Your absence ends on <data>` | 1 | la scheda *Absence* di Settings | dopo il rientro |

- Le richieste di crafting di M3 sono solo un sussurro scritto dal giocatore ([SPEC-06 §2.3](SPEC-06-professions-recipes.md#23-richiesta-di-creazione-m36-pro-05)): nessuno le salva e l'artigiano non è avvisato dall'addon. Il fornitore `craft` tiene **solo un promemoria locale di chi chiede**: `GuildKey:Data().craftAsks`, al massimo 20 (le più vecchie escono), `{ guid, recipeId, at }`, mai inviato, mai nel backup. M13.2 lo sostituisce con gli ordini e migra i promemoria aperti ([M13](../roadmap/M13-economy.md)). Decisa dal proprietario come proposto ([SPEC-10 Q19](SPEC-10-risks-open-questions.md#2-domande-aperte-per-il-proprietario), 2026-11-25).
- Fornitori dei passi successivi: `groups` (M9.7, §6.10: i candidati in attesa al proprio annuncio, urgenza 3); poi le iscrizioni (M10), le prove dei nuovi membri (M12), i sondaggi (M14). Ognuno si registra con `Actions:Register` nel proprio modulo, senza toccare `Data/Actions.lua`.
- **Come è fatto (M9.2).** `Data/Actions.lua` non conosce nessun modulo. `bank` è registrato da `Data/BankInbox.lua`, `craft` da `Data/Recipes.lua`; `officer` è **un solo** fornitore registrato da `Data/OfficerOps.lua`, che unisce le righe della coda a quelle di `Absence:ActionRows` (le assenze servono anche al membro, quindi non ha `visible()`: filtra le righe), con l'etichetta *Officers and absences* / *Ufficiali e assenze*. Un ufficiale che ha una propria richiesta in banca ha le due righe della tabella (decidere e promemoria). La riga `and N more` apre la vista della prima riga rimasta fuori. Un promemoria `craft` si rinnova se si richiede la stessa ricetta allo stesso membro, e non si salva con l'interruttore spento. Il clic su una riga della banca porta la lista fino alla richiesta e la evidenzia.
- **Demo** ([SPEC-11 §3](SPEC-11-data-trust.md#3-modalità-demo-m74)): i fornitori leggono i dati della gilda inventata; la demo aggiunge due richieste di crafting e un candidato.

### 2.4 La vista

Vista `actions` (*Action Center* / *Centro azioni*, ordine 5, prima di Roster), con due pagine nel selettore (come Officers): **Inbox** (questa sezione) e **Notices** (§3.3). La pagina Inbox: in cima la scheda del riepilogo (§5.3), poi i chip dei fornitori (*All* più uno per fornitore presente), poi la tabella: segno dell'urgenza (colore del tema: `danger` per 3, `accent` per 2, `text-3` per 1), titolo, dettaglio, chi, età (`Provenance.AgeText`). Clic su una riga = `open()`; il pulsante *Done* compare solo sulle righe con `dismiss`, e al suo posto il pulsante dell'azione rapida sulle righe che ne hanno una (§2.5). Testo vuoto: `Nothing waits for you.` / `Non c'è niente in attesa.`

### 2.5 Le azioni rapide (issue #490, review U-11)

Una riga può avere **un** pulsante che fa dalla riga una cosa che la sua pagina già fa. Il clic sulla riga apre la vista, come prima. Il codice è tutto in `UI/ActionsQuick.lua`; i fornitori mettono in `quick` ciò che i suoi costruttori restituiscono (`nil` = nessuna azione rapida).

| Riga | Pulsante | Chiama | Conferma | Non c'è quando |
|---|---|---|---|---|
| `groups`: richiesta al proprio annuncio | *Accept* | `GroupsModel.Answer(nome, true)` (senza messaggio; `GroupsModel.Accept` con il finder spento) | *Confirm* con il finder acceso (è il *Send* della pagina, che invita); con il finder spento no, come la pagina | il richiedente chiede più ruoli con posto (la pagina fa scegliere) o nessuno, è nella lista nera privata (la pagina mostra il segno e il motivo), l'annuncio non è quello aperto |
| `bank`, ufficiali: richiesta aperta | *Approve* | `BankRequestsView.Click(d, "approved")` | no, come la pagina | non è ufficiale; regola dei quattro occhi (BANK-30, #513) |
| `bank`, ufficiali: richiesta approvata | *Fulfilled* | `BankRequestsView.Click(d, "fulfilled")` | *Confirm*, come la pagina | idem |
| `polls`: sondaggio non votato | *Open poll* | `PollsView:Open(id)` | no | il voto non è un'azione rapida: serve una scelta e non si cambia |
| `orders`: nuovo ordine, consegna da fare o da confermare | *Accept*, *Handed over*, *Received* | `OrdersView:Press(id, azione)` | *Confirm*, come la pagina | il passo successivo è un altro; l'ordine è chiuso (resta *Done*) |
| `auctions`: asta finita con un vincitore; asta vinta | *Sold to …*, *Deal done* | `AuctionView:Press(id, azione, guid)` | *Confirm*, come la pagina | nessuna offerta (*Not sold* resta nella pagina); si aspetta il vincitore |

- Le altre righe (`events` e `rally`: c'è una risposta da scegliere; `officer`, `trials`, `apps`, `welcome`, `handbook`: da fare nella pagina) restano senza azione rapida. `craft`, `recipes`, `setup` e gli ordini chiusi hanno già *Done*.
- **ACT-05** I permessi si controllano di nuovo al clic, dalla funzione della pagina (`Req:Decide`, `Orders:Act`, `Auction:Act`, `Groups:Accept`): una riga vecchia non fa passare nulla. Un rifiuto si dice in chat.
- **ACT-06** Dopo un'azione l'elenco si rilegge subito: la riga cambia o sparisce. Per `Widgets.CONFIRM_GUARD` (0,4 s) un altro clic non vale: le righe sotto il mouse si sono spostate. Anche il cambio d'etichetta di un pulsante (`confirm`) ha la stessa guardia.
- **ACT-07** Una domanda in attesa (*Confirm*) si ritira aprendo una riga, cambiando filtro o pagina del Centro azioni, o nascondendo la vista: la pagina del modulo non la mostra. Il tooltip del pulsante armato fa la domanda.
- La colonna del pulsante è larga 120; un'etichetta più lunga lascia la sola icona ([ui-icons](ui-icons.md)), con il nome nel tooltip; *Confirm* si scrive sempre.

## 3. Avvisi (M9.3)

### 3.1 Livelli

| Livello | Significato | Uscite predefinite |
|---|---|---|
| `alert` | qualcuno aspetta il giocatore **adesso** | riga in chat e toast |
| `normal` | è cambiato qualcosa che lo riguarda | riga in chat |
| `quiet` | buono a sapersi | solo cronologia e riepilogo, mai un'uscita |

Un modulo pubblica con `Notify:Post(module, kind, n)`, `n = { key, level, text, args, view, page, still }`:

- `text` = **chiave** del testo (non il testo), `args` = al massimo 4 stringhe o numeri: la cronologia si mostra nella lingua di oggi anche se è cambiata;
- `view`, `page` = dove porta il clic; `key` = identità dell'avviso (§3.5); `still()` facoltativo: `false` se la cosa non c'è più (una candidatura ritirata), così un avviso trattenuto non esce (§4).

### 3.2 Moduli, tipi e interruttori

| Modulo.tipo | Livello | A chi | Uscite predefinite | Interruttore del tipo |
|---|---|---|---|---|
| `bank.officer` | `normal` | ufficiali: arriva una richiesta non vista | chat, toast | `account.settings.notifyOfficer` (M5) |
| `bank.decision` | `normal` | richiedente: la propria richiesta approvata, rifiutata o consegnata | chat, toast | `account.settings.notifyDecision` (M5) |
| `groups.applicant` (M9.7) | `alert` | capo: una candidatura nuova | chat, toast | `notify.groups.off.applicant` |
| `groups.answer` (M9.7) | `alert` | candidato: accettato o rifiutato | chat, toast | `notify.groups.off.answer` |
| `groups.match` (M9.7) | `normal` | chiunque: un annuncio nuovo che va bene per lui (§6.10) | chat, toast | `notify.groups.off.match` |
| `groups.game` (M9.8) | `alert` | capo: c'è da togliere l'annuncio nel gioco (§7.2) | chat, toast | nessuno |
| `groups.leader` (M18.5, interruttore `groupfinder`) | `normal` | l'annuncio chiuso perché non guida più ([SPEC-22 §8](SPEC-22-group-finder.md#8-gli-avvisi)); `groups.proposal` è tolto dal 2026-11-30 | chat, toast | `notify.groups.off.leader` |
| `addons.pin` (interruttore `census`, §8.8) | `alert` | un ufficiale chiede di installare un addon fissato | chat, toast | `notify.addons.off.pin` |
| `rally.called` (M10.9, interruttore `season`) | `alert` | tutti tranne chi chiama: un raduno nuovo ([SPEC-14 §9](SPEC-14-calendar-raids-season.md#9-raduni-pvp-e-nel-mondo-m109)) | chat | `notify.rally.off.called` |
| `orders.new`, `.state`, `.delivered` (M13.2) | `normal` | gli ordini di crafting ([SPEC-17 §3.7](SPEC-17-guild-economy.md#37-centro-azioni-e-avvisi)) | chat, toast | `notify.orders.off.<tipo>` |
| `board.want`, `.confirm`, `.expired` | `normal` | la bacheca compro/vendo ([SPEC-17 §6.4](SPEC-17-guild-economy.md#64-gli-avvisi-della-bacheca)) | chat, toast | `notify.board.off.<tipo>` |
| `auctions.bid`, `.outbid`, `.won`, `.ended` (M13.10) | `normal` | le aste ([SPEC-17 §9.5](SPEC-17-guild-economy.md#95-la-pagina-e-gli-avvisi)) | chat, toast | `notify.auctions.off.<tipo>` |
| `update.new` | `normal` | chiunque: una versione più nuova di Accord (§3.8) | chat, toast | `notify.update.off.new` |
| `update.whatsnew` (#451) | `normal` | chiunque, dopo un aggiornamento: le novità ([SPEC-04 §8.3](SPEC-04-ui-guild-tab-shell.md#83-le-novità-dopo-un-aggiornamento)) | chat, toast | `notify.update.off.whatsnew` |
| `mentors.removed` (M12.5, interruttore `recruit`) | `alert` | chi si era offerto: un ufficiale lo ha tolto dai mentori ([SPEC-16 MEN-05](SPEC-16-recruitment-trials-mentors.md#61-linsieme-mentor)) | chat, toast | `notify.mentors.off.removed` |
| `officer.back` | `quiet` | ufficiali: un'assenza finita | — | — |
| `likes.received` | `quiet` | chi riceve un like (solo il numero) | — | — |
| `digest` | `normal` | il riepilogo (§5) | chat | `notify.digest.chat` |

- Ogni modulo ha tre uscite, `chat`, `toast`, `sound`, nella tabella `account.settings.notify[modulo]`. Predefiniti: la riga in chat accesa per tutti; il **toast** acceso per `bank`, `groups`, `orders`, `board`, `auctions`, `update` (richiesta del proprietario, 2026-11-28) e `mentors`, spento per `digest`, `rally`, `news`, `goals`, `polls`, `kudos`, `handbook` e `trials`; il suono spento ovunque. Ogni modulo con un avviso che può uscire **deve** avere la sua tabella nei predefiniti di `Config` (un test lo controlla): prima di questa versione `goals`, `auctions`, `polls`, `kudos`, `handbook` e `trials` non l'avevano, e i loro avvisi restavano sempre `muted`. Lo stesso è successo a `mentors` fino alla correzione dopo #451.
- **NTF-01** Un tipo **spento** non produce nessuna uscita ma entra **comunque** nella cronologia, segnato `muted` (criterio di M9.3).
- **NTF-02** Le due opzioni di M5 funzionano come oggi: `notifyOfficer` e `notifyDecision` restano le chiavi, con lo stesso predefinito (acceso) e lo stesso testo; la riga in chat ha le stesse parole di M5. La carta *Notices* di Settings mostra, per modulo, le tre uscite e sotto gli interruttori dei tipi. `BankInbox` smette di stampare da sé e chiama `Notify:Post`; con l'interruttore `actions` spento, stampa come oggi.
- Il tipo `quiet` non ha uscite da scegliere.

Da M15.2 un modulo può dichiarare i suoi avvisi **della sessione** (`session` = secondi): la cronologia li toglie al logout, al login e dopo quel tempo, così non restano nelle variabili salvate (gli avvistamenti dei rari, [SPEC-19 §3.4](SPEC-19-community.md#34-regole-di-fiducia-rare-01rare-04)). Un tipo può dichiarare un'**azione** (`action`: nome, durata, `valid`, `run`): il riquadro mostra il suo pulsante finché vale e resta per la durata detta.

Da M15.3 il modulo `legacy` (interruttore `community`) ha il tipo `new` (livello `normal`, un avviso per voce nuova della storia della gilda, scritta da non più di 7 giorni, [SPEC-19 §4.5](SPEC-19-community.md#45-la-pagina-legacy)).

Da M15.5 il modulo `quiz` (interruttore `community`) ha il tipo `start` (comincia una partita) e il modulo `santa` i tipi `open` (un evento nuovo) e `drawn` (la propria coppia si apre; il nome si legge nella pagina), tutti di livello `normal` ([SPEC-19 §6.4](SPEC-19-community.md#64-la-pagina-quiz), [§7.7](SPEC-19-community.md#77-la-pagina-secret-santa)).

Da M15.4 il modulo `bingo` (interruttore `community`) ha i tipi `done` (un compagno fa bingo o completa la scheda, una volta per persona e settimana), `bounty` (una taglia nuova) e `award` (a chi è nominato vincitore), tutti di livello `normal` ([SPEC-19 §5.5](SPEC-19-community.md#55-la-pagina-bingo)).

### 3.3 Cronologia

- In `GuildKey:Data().notify = { list = { … }, n = 0, seen = { … } }` (dell'account, per gilda). Una voce: `{ n, module, kind, level, text, args, view, page, key, time, char, read, muted, count }`; `char` = GUID del personaggio a cui è rivolta (nil = a tutto l'account): la pagina mostra le voci del personaggio connesso e quelle di tutto l'account.
- **NTF-03** Al massimo **200 voci** e **30 giorni**: oltre, le più vecchie escono.
- Lette e non lette: una voce è letta quando il giocatore ci clicca (apre `view`/`page`) o con *Mark all read*. Il numero delle non lette è il distintivo della pagina *Notices*. Nessuna voce si marca letta da sola.
- La pagina *Notices*: le voci, la più recente in cima, con il modulo, il testo, l'età, il segno *muted*; i chip *All* / *Unread*; *Mark all read*; *Clear* (svuota la cronologia, con conferma).
- `bank.seen` di M5 (gli stati già annunciati) passa in `notify.seen.bank` con la migrazione, senza perdere nulla: nessuna richiesta già annunciata torna come nuova.

### 3.4 Uscite

- **Chat**: una riga nel riquadro di chat predefinito, preceduta da `Accord:` nel colore dell'addon. Gli avvisi che arrivano entro 3 s escono insieme: al massimo **3 righe** più `and N more — /accord inbox` (le costanti `NOTICE_WAIT` e `MAX_LINES` di `BankInbox` passano a `Notify`).
- **Toast**: riquadri dell'addon (`UI/Toast.lua`, aspetto in [ui-style §9.12](ui-style.md#912-avvisi-sullo-schermo-proprietario-2026-11-29); proprietario, 2026-11-29, prima erano in alto al centro e uno alla volta): **in basso a sinistra** sopra la chat, o dove il giocatore li ha trascinati (`account.settings.toastPos`, *Reset position* in Settings); al massimo **3** in pila senza sovrapporsi, 6 s ciascuno (a scelta 4, 6, 10 s o finché non si chiudono: `account.settings.toastSeconds`, 0 = fino alla chiusura, #491; un avviso con un'azione tiene il suo tempo), con il tempo fermo sotto il mouse; l'icona del modulo, il suo nome, il testo, *View*, il pulsante del tipo con un'azione e la croce; il clic apre la vista, il clic destro o la croce lo chiudono; in coda al massimo 3, oltre si riassumono in `N more notices`. Il rilascio dopo la quiete dà sempre un solo toast (QUI-03). **Mai** le cornici o i sistemi di avviso del gioco (`AlertFrame`, `RaidNotice_AddMessage`): niente taint.
- **Zittire dall'avviso** (M18.5): un modulo che lo offre (`mute = { on, done }`, oggi `groups` con `groupfinder` acceso) ha sul toast e sulla riga di *Notices* un pulsante (`notifications_off`, *Stop these notices*) che spegne il tipo; un tipo può dare un altro testo al pulsante che apre (`viewLabel`).
- **Suono**: `Compat.Sound.Play(kind)` con un solo suono del gioco per livello (`PlaySound` con un id di `SOUNDKIT`, in `Compat` **[verificare]** quali id esistono su Forever), al massimo uno ogni 10 s.

### 3.5 Contro le inondazioni

- **NTF-04 Prima volta**: la prima volta che `Notify` gira in una gilda (nessun `notify.seen`), tutto ciò che c'è è preso come visto: nessun avviso. Lo stesso dopo *Clear guild data*.
- **NTF-05 Recupero dopo l'accesso**: dall'accesso fino a **120 s dopo il primo `HELLO` mandato** (al massimo 300 s dall'accesso) gli avvisi che vengono da record ricevuti non escono uno per uno: entrano nella cronologia **raggruppati** per modulo e tipo (`count`, testo `5 new bank requests`) e il riepilogo (§5) li conta. Così un'assenza lunga, quando la sincronizzazione porta tutto in una volta, dà una riga, non cento.
- **NTF-06 Raffica**: più di 20 avvisi dello stesso modulo e tipo in 60 s diventano una voce raggruppata.
- **NTF-07 Stessa chiave**: un avviso con la `key` di una voce non letta aggiorna quella voce (ora e testo), non ne crea una nuova e non esce di nuovo.
- **NTF-08 Per sessione**: al massimo 30 uscite (chat o toast); oltre, solo cronologia e una riga `More notices in /accord inbox`.

### 3.6 Come è fatto (M9.3)

- `Data/Notify.lua` non conosce nessun modulo: ognuno si registra con `Notify:Register(modulo, { label, order, kinds, open, check })`; ogni tipo ha `level`, il testo di gruppo `group` e l'interruttore (`option`, un'opzione di `SettingsModel`, o `off`, l'etichetta dell'interruttore `notify.<modulo>.off.<tipo>`). Registrati: `bank` (`Data/BankInbox.lua`), `officer` (`Data/Absence.lua`, tipo `back`), `likes` (`Data/Likes.lua`, tipo `received`); `officer` e `likes`, solo `quiet`, non hanno uscite nella carta. `check` (ogni 60 s e all'accesso) coglie ciò che nessun evento annuncia.
- La chiave di `bank.decision` contiene lo stato (`<id>:<stato>`): approvata e poi consegnata sono due avvisi, come in M5; il motivo di un rifiuto è un testo suo (`BANKNOTE_REJECTED_NOTE`), con le stesse parole.
- **NTF-05**: la finestra si apre solo a un accesso (`isInitialLogin`), non dopo un `/reload`. Nella finestra ogni tipo ha una voce (quelle `muted` a parte) che **esce una volta alla fine della finestra**: con un solo avviso con le sue parole, con più d'uno con il testo di gruppo; una voce letta nel frattempo non esce.
- `officer.back` e `likes.received` seguono NTF-04: la prima volta si ricorda soltanto. I like nuovi aggiornano la stessa voce non letta (il numero si somma).
- *Clear guild data* svuota la cronologia e tiene `notify.seen`; le chiavi nuove di `account.settings` di M9.4–M9.9 si aggiungono allo stesso passo di migrazione 4 (nessuna release ha ancora lo schema 4).
- `NOTICE_WAIT` e `MAX_LINES` sono di `Notify`; `BankInbox` le riprende per il percorso con l'interruttore spento. La riga e il suono passano da `Compat.ChatLine` e `Compat.Sound.Play`, che usa il nome di una costante di `SOUNDKIT` (`TELL_MESSAGE`; per `alert` prima `RAID_WARNING`) **[verificare]**.
- Le scelte delle uscite non entrano nel backup personale (SPEC-11 §4), che porta solo le impostazioni semplici.

### 3.7 I toast accesi per chi già gioca (schema 5)

La migrazione 5 dell'account accende una volta sola ciò che prima era spento: l'uscita `toast` di `bank` e `orders` e il tipo `groups.match` (`notify.groups.off.match` si toglie). I moduli `board`, `auctions` e `update` sono nuovi nelle impostazioni e prendono i predefiniti. Un valore salvato non distingue un predefinito da una scelta; si conservano i due casi in cui si distingue: un modulo con **tutte** le uscite spente (zittito apposta) e `groups.toast` spento (era acceso di predefinito). Le righe in chat, i suoni, gli altri tipi spenti, `notifyOfficer` e `notifyDecision` non si toccano. Chi aveva acceso e poi rispento un toast di `bank` o `orders`, o `groups.match`, li ritrova accesi una volta e li rispegne in Settings. Quiete, combattimento, istanze e limiti contro le inondazioni (§3.5, §4) restano uguali.

### 3.8 Una versione più nuova (`Data/Updates.lua`)

Un addon non ha accesso a internet: la versione più nuova si impara dalla gilda.

- **Fonte**: l'`addonVersion` dei record `accounts`. Conta una versione più alta della propria quando la eseguono (essa o una superiore) **due account** della gilda, diversi dal proprio (account = token del record; solo personaggi presenti nel roster). Si annuncia la versione più alta che due account raggiungono.
- **Solo numeri di rilascio** `X.Y.Z` o `vX.Y.Z` (ogni parte 0–9999). Un checkout del repository (`@project-version@`), una build tra due rilasci e ogni altro testo si ignorano; chi esegue una di queste non riceve nulla.
- **Protocollo più nuovo**: un messaggio di una versione di protocollo che questa non sa leggere, arrivato su `GUILD` o `OFFICER` (`PROTOCOL_NEWER(dist)`, mai da un sussurro), dà l'avviso senza numero, una volta per versione propria. Se nello stesso controllo esce l'avviso con il numero, basta quello.
- **Una volta per versione per account**: `account.versionTold` (l'ultima annunciata) e `account.protocolTold` (la versione propria al momento dell'avviso di protocollo).
- **Testo**: "Azeroth Accord vX.Y.Z is available: update it from CurseForge". Solo il nome del sito, **nessun link né indirizzo**. Il clic apre *Settings → About*.
- Lo stesso modulo ha il tipo `whatsnew`, le novità dopo un aggiornamento proprio ([SPEC-04 §8.3](SPEC-04-ui-guild-tab-shell.md#83-le-novità-dopo-un-aggiornamento)).
- Modulo `update`, tipo `new`, interruttore *Notify me of new versions* (acceso); il controllo è il `check` di `Notify` (all'avvio e ogni 60 s). In demo non si controlla.

## 4. Ore di quiete (M9.4)

- **Impostazione** `account.settings.quiet = { on, from, to, instances }`: ore intere locali; `from = 23, to = 8` vuol dire dalle 23:00 alle 7:59; `from ≠ to` (uguali si rifiutano: la regola di `Config` rimette il predefinito). Nella carta *Notices* di Settings: *Quiet hours* (spento di predefinito), *From*, *To*, *Also in dungeons, raids and battlegrounds* (acceso).
- **QUI-01 Trattenere**: un avviso esce (chat, toast, suono) solo se **nessuna** di queste vale; altrimenti è **trattenuto**:
  - le ore di quiete sono accese e l'ora locale è in `[from, to)`;
  - il giocatore è in combattimento (`Compat.InCombat()`, e tra `PLAYER_REGEN_DISABLED` e `PLAYER_REGEN_ENABLED`): sempre, anche senza ore di quiete;
  - `instances` è acceso e il giocatore è in un'istanza (`Compat.InInstance()` con tipo `party`, `raid`, `pvp`, `arena` o `scenario`).
- **QUI-02** Un avviso trattenuto entra **subito** nella cronologia (non letto); il Centro azioni non cambia (è un elenco, non un'uscita).
- **QUI-03 Rilascio**: quando nessuna condizione vale più (3 s dopo `PLAYER_REGEN_ENABLED`, 5 s dopo l'uscita dall'istanza, al controllo di ogni minuto per la fine delle ore di quiete), gli avvisi trattenuti escono **una volta sola, nell'ordine di arrivo**, come una sola raffica (§3.4: 3 righe e `and N more`), con un solo toast (l'ultimo `alert`) e al massimo un suono. Un avviso con `still()` falso o trattenuto da più di 12 ore non esce (resta nella cronologia).
- Anche il riepilogo (§5) aspetta.

### 4.1 Come è fatto (M9.4)

- Tutto in `Data/Notify.lua`: `Notify:Holding()` dice perché si trattiene (`combat`, `instance`, `hours` o niente, anche in `/accord debug`). Gli avvisi trattenuti restano nella coda delle uscite, nell'ordine di arrivo, segnati con l'ora in cui sono stati trattenuti (le 12 ore contano da lì). Un avviso nuovo che arriva dopo la fine di ogni condizione, prima del rilascio, esce insieme ai trattenuti, in coda a loro.
- `instances` vale **anche con le ore di quiete spente** (QUI-01); `on` governa solo le ore. L'ora locale è `Compat.LocalHour()` (`date("*t")`).
- Il rilascio parte dopo `PLAYER_REGEN_ENABLED` (3 s), dopo `PLAYER_ENTERING_WORLD` e `ZONE_CHANGED_NEW_AREA` (5 s), al controllo di ogni minuto e subito quando si cambia un'impostazione delle ore di quiete.
- Il toast del rilascio è l'ultimo `alert`; se tra i rilasciati non c'è un `alert`, l'ultimo che ha il toast. I toast in coda dietro quelli sullo schermo si fermano finché una condizione vale e riprendono al rilascio; quelli già visibili restano fino alla loro scadenza.
- La coda è della sessione: dopo un `/reload`, un logout o un cambio di gilda gli avvisi trattenuti restano solo nella cronologia (non letti).
- Nella carta, *From* e *To* sono due elenchi delle 24 ore, e ognuno non offre l'ora dell'altro; un valore salvato con `from = to` rimette tutta la tabella `quiet` al predefinito.

## 5. Riepilogo all'accesso (M9.5)

### 5.1 Quando

- **DIG-01** Solo al **primo accesso** della sessione (`PLAYER_ENTERING_WORLD` con `isInitialLogin`), mai dopo un `/reload`, mai in demo; 10 s dopo la prima lettura completa del roster (al massimo 60 s dopo l'accesso); trattenuto come un avviso (§4).
- "Dall'ultima sessione" = da `GuildKey:Data().digest.at`, l'ora del server dell'ultima volta che l'account era in gioco in questa gilda: si aggiorna ogni 5 minuti e a `PLAYER_LOGOUT`.
- **Prima volta** (nessun `digest.at`): si prende la fotografia (§5.2) e non si mostra nulla.

### 5.2 Righe

Nell'ordine, ognuna **solo se diversa da zero**:

| Riga | Fonte | Apre |
|---|---|---|
| `2 new members: Anna, Bob` | il roster di oggi contro la fotografia `digest.roster` (`{ [GUID] = nome }`, al massimo 1000) | Roster |
| `1 member left: Carl` | idem | Roster |
| `3 things wait for you` | le righe di urgenza 2 e 3 del Centro azioni | Action Center |
| `You received 2 likes` | le voci del libro dei like con destinatario un personaggio dell'account e `time` > `digest.at`: **solo il numero, mai chi** (LIKE-04) | Reputation |
| `Bank: +120 g, 14 movements` | foto della banca più recenti di `digest.at` che il giocatore può vedere (SPEC-08): differenza del denaro e numero di voci nuove dei registri | Bank |
| `5 unread notices` | voci non lette della cronologia con `time` > `digest.at` | Notices |

- Al massimo 3 nomi per riga, poi `and N more`. Se mancano più di 90 giorni o più di 50 persone sono entrate o uscite, solo i numeri.
- La fotografia del roster si aggiorna dopo il riepilogo e a ogni lettura completa del roster (non dopo una lettura parziale).

### 5.3 Dove

- **DIG-02** Una sola riga in chat (se l'uscita `chat` del modulo `digest` è accesa): `Accord: since your last session: 2 new members, 3 things wait for you, 2 likes. /accord inbox`, solo i numeri.
- In cima alla pagina *Inbox* la scheda *Since your last session* con le righe di §5.2, ognuna cliccabile verso la sua vista, fino al prossimo accesso (o finché il giocatore la chiude). Nessun collegamento cliccabile nella chat (eviterebbe un hook sulla chat del gioco).
- **DIG-03** Niente è cambiato: nessuna riga in chat, nessuna scheda, nessun suono (criterio di M9.5).

### 5.4 Come è fatto (M9.5)

- Tutto in `Data/Digest.lua`; la scheda è in `UI/Actions.lua`, in cima alla pagina *Inbox*. `GuildKey:Data().digest = { at, roster, cut, pending, money, moves, card }`: dell'account per gilda, mai inviato, mai nel backup; *Clear guild data* lo toglie (l'accesso dopo è una prima volta).
- Finché il riepilogo di un accesso non è uscito, né `at` né la fotografia si rinnovano: un logout subito dopo l'accesso non perde nulla. Un `/reload` prima del riepilogo lo salta. Se la gilda non è nota entro la fine del recupero, per quell'accesso non c'è riepilogo.
- **Recupero**: ciò che è successo mentre il giocatore era via arriva con la sincronizzazione, dopo il primo `HELLO`. Fino a **150 s dall'accesso** le righe si rileggono quando arriva qualcosa (raccolti per 2 s) e la scheda si aggiorna; poi resta com'è. La riga in chat (DIG-02) esce **una volta**: al riepilogo, o alla fine del recupero se prima non c'era nulla. Ciò che arriva oltre i 150 s, o con un'ora precedente a `digest.at` (un like scritto prima dell'ultima sessione e ricevuto solo ora), non compare.
- **Cose che aspettano** (DIG-03): da sole non sono un cambiamento. La riga conta tutte quelle di urgenza 2 e 3, ma il riepilogo esce per esse solo se almeno una è **nuova o diversa** dall'ultima sessione (`digest.pending`, per fornitore e chiave, con il `mark` facoltativo della riga: lo stato di una richiesta in banca, il numero di una coda degli ufficiali). Se qualcos'altro è cambiato, la riga c'è comunque.
- **Membri**: confronto per GUID alla prima lettura completa del roster; i nomi senza reame, in ordine alfabetico. «Più di 50» vale per la somma di entrati e usciti, e allora tutte e due le righe hanno solo il numero. Oltre 1000 membri niente righe del roster.
- **Like**: `Likes:ReceivedSince(at)` restituisce **solo un numero** (gli pseudonimi nuovi sui personaggi dell'account che nessuna voce più vecchia ha); niente altro dei libri passa al riepilogo o alla scheda.
- **Banca**: il denaro è confrontato con `digest.money` quando la foto è più recente di `at`. I movimenti sono le voci dei registri visibili non presenti in `digest.moves` (le ultime 48 ore al momento del salvataggio, perché il gioco arrotonda le ore dei registri anche di un giorno), unite con `BankLog.Merge`.
- **Uscita**: la riga in chat non passa dalla cronologia degli avvisi né dalla finestra di NTF-05; aspetta con `Notify:WhenFree` (stesse condizioni di QUI-01, stesse 12 ore, dopo gli avvisi trattenuti) e usa l'ora in cui esce: se la scheda è stata chiusa nel frattempo non esce. Il modulo `digest` si registra in `Notify` con la sola uscita `chat` (`outputs = { "chat" }`), quindi la carta di Settings mostra solo quella.

## 6. Cercagruppi della gilda (M9.6–M9.7)

Come il pannello dei gruppi predefiniti del gioco, ma **solo per la gilda**: un capo pubblica un annuncio, i membri si candidano con un ruolo, il capo accetta e invita.

**M18** ([SPEC-22](SPEC-22-group-finder.md)) rende questo cercagruppi semplice come il *Looking For Group* del gioco, dietro l'interruttore `groupfinder`: la vista di §6.10 lascia il posto a una scheda divisa in due, e l'annuncio e `GAPP` hanno campi facoltativi in più che un client di M9 ignora. Le regole di questa sezione restano valide.

### 6.1 Principi

- **GRP-01 Solo la gilda**: gli annunci viaggiano solo su `GUILD` o in `WHISPER` a un membro nel roster; un annuncio si accetta solo da un mittente nel roster (`Store`, motivo `sender`). Nessuno fuori dalla gilda li vede.
- **GRP-02 Solo il capo scrive**: l'annuncio si accetta **solo di prima mano** (il mittente è il capo o un personaggio del suo account, NET-10); un ufficiale **non** può ritrasmetterlo (nuovo campo di definizione `firstHandOnly = true`: NET-11 non vale, motivo `relay`).
- **GRP-03 Breve vita, fuori dal riepilogo**: l'insieme è **volatile** (nuovo campo `volatile = true`): non entra nei riepiloghi `HELLO`, `BHELLO` e `OHELLO`, non si spinge e non risponde a `REQ`, non va nel backup né nelle esportazioni. Si scrive su `GUILD` come ogni modifica locale (`REC`, raccolta di 5 s) e chi arriva dopo lo chiede con `GASK` (§6.7). Così annunci che durano poche ore non cambiano i riepiloghi e non scatenano riparazioni ([ADR 0024](../adr/0024-guild-group-finder-short-lived-listings-private-game-listing.md)).
- **GRP-04 Si chiude da solo**: ogni client decide da sé, con gli stessi dati, se un annuncio è aperto (§6.3): pieno, scaduto e abbandonato si chiudono su ogni client anche senza un messaggio.

### 6.2 L'insieme `groups`

Un record per annuncio, `id = "<GUID del capo>:<n>"` (`n` intero crescente del personaggio, `char.groups.next`), `author` = il capo. Campi:

| Campo | Tipo | Regola |
|---|---|---|
| `kind` | stringa | `dungeon`, `raid`, `quest`, `elite`, `pvp`, `farm`, `prof`, `help`, `other` (testi: *Dungeon*, *Raid*, *Quest*, *Elite*, *PvP*, *Farming*, *Professions*, *Help*, *Other*) |
| `act` | numero o stringa | `dungeon`/`raid`: il `mapID` dell'istanza (intero 1–1 000 000, §6.4); gli altri tipi: testo di 1–40 caratteri (missione, zona, campo di battaglia, professione…); `help`: **solo il nome della zona** |
| `min`, `max` | interi | livelli 1–livello massimo del gioco (`GetMaxPlayerLevel`, **[verificare]**), `min ≤ max` |
| `size` | intero | 2–40; il modulo del capo offre per `dungeon`/`raid` quella della tabella (§6.4) e non ne accetta una più grande (la Blackrock Spire ha 10 per la parte alta, 5 bastano per la bassa) |
| `need` | tabella `{ t, h, d }` | tank, guaritori, danno ancora cercati: interi ≥ 0, somma ≤ `size − have` |
| `have` | intero | quanti sono già nel gruppo, capo compreso: 1–`size` |
| `note` | stringa | 0–80 caratteri |
| `meet` | stringa | 0–40 caratteri: il punto d'incontro **in parole**, mai una posizione |
| `created` | ora del server | quando il capo l'ha pubblicato; `created ≤ time` |
| `ends` | ora del server | fine dell'annuncio: da `created` + 30 minuti a `created` + 4 ore (predefinito 2 ore). Il nome `until` della prima stesura è una parola riservata di Lua; la durata si misura da `created` perché `time` cambia a ogni riscrittura |
| `status` | stringa | `open`, `full`, `closed` |
| `why` | stringa | per `closed`: `leader` (chiuso dal capo), `logout` (il capo era uscito), `replaced` (il capo ne ha aperto un altro) |

- **Testi**: niente `|` (sequenze di escape del gioco), niente caratteri di controllo, niente spazi agli estremi; altrimenti la regola del proprietario rifiuta il record (`owner`). La stessa funzione pulisce i campi del modulo prima di scrivere.
- **Regola del proprietario** (`Groups.ValidRecord`): l'id comincia con il GUID dell'`author`; ogni campo come sopra; `rev ≤ 100`.
- **Definizione in `Store.SETS`**: `groups = { feature = "groups", volatile = true, firstHandOnly = true, maxBytes = 384, owner = Groups.ValidRecord, expires = … }`, in coda a `Store.SET_ORDER`.
- **Conservazione** (`expires`): un record si toglie 10 minuti dopo `ends`, o 10 minuti dopo `time` se `status ≠ open`; un record che arriva già oltre si rifiuta (`expired`, come oggi). La pulizia gira all'accesso e ogni 60 s mentre la vista è aperta.

### 6.3 Aperto o chiuso: la regola di ogni client

Un annuncio si mostra **aperto** solo se valgono tutte:

1. `status == "open"`;
2. `ends` > ora del server;
3. il capo è **online** nell'ultima lettura del roster (offline = *abbandonato*);
4. `need.t + need.h + need.d > 0` e `have < size`;
5. è l'annuncio aperto **più recente** del suo capo (un capo ha un solo annuncio aperto: uno più vecchio si mostra chiuso, `replaced`).

Altrimenti si mostra chiuso con il motivo (*Full*, *Expired*, *Leader offline*, *Closed*) per 10 minuti, poi sparisce. Il client del capo scrive anche lo stato, così chi arriva dopo lo legge:

- `full` quando `need` arriva a zero o il gruppo del gioco arriva a `size` (`Compat.Group.Size()`);
- `closed`/`logout` al **primo accesso** successivo, per i propri annunci ancora aperti e non scaduti (non dopo un `/reload`: un `/reload` del capo non chiude il gruppo);
- `closed`/`replaced` sul vecchio quando ne apre uno nuovo; `closed`/`leader` dal pulsante *Close*.

### 6.4 La tabella delle attività

`Data/GroupActivities.lua`: `{ mapID, kind = "dungeon" | "raid", size, min, max, name }` (`name` in inglese, di riserva).

- **Contenuto**: le spedizioni e le incursioni del gioco base (livelli 1–60), più quelle che il client riporta in gioco: all'avvio, se `C_LFGList.GetAvailableCategories`, `GetAvailableActivities` e `GetActivityInfoTable` esistono (sono nel dump), ogni attività delle categorie spedizioni e incursioni aggiunge o corregge la riga del suo `mapID` (`maxNumPlayers` → `size`, `minLevel`, `maxLevelSuggestion`). Quali istanze ha davvero Forever si conferma nella prova di M9 **[verificare]**.
- **Nome mostrato**: `GetRealZoneText(mapID)` (nel dump) nella lingua del client; se non risponde, `name`; se l'istanza non è nella tabella, `Instance <mapID>`.
- **Sul filo** va solo il `mapID`: un client con una tabella diversa accetta comunque l'annuncio (il `mapID` è un intero nel suo intervallo) e lo mostra con il nome del gioco. Il modulo del capo offre solo le istanze della tabella; `size` di un `mapID` sconosciuto è quella scritta dal capo (2–40).

### 6.5 Candidature: il messaggio `GAPP`

Un tipo nuovo, solo in `WHISPER` (`Codec:RegisterType("GAPP", { g = "string", k = "string" })`, priorità `ALERT`): `g` = id dell'annuncio, `k` = che cosa.

| `k` | Da → a | Altri campi |
|---|---|---|
| `apply` | candidato → capo | `r` = ruolo (`t`, `h`, `d`), `c` = commento facoltativo (0–60 caratteri, stesse regole dei testi), `l` = livello |
| `cancel` | candidato → capo | — |
| `accept`, `decline` | capo → candidato | — |
| `full` | capo → candidato | l'annuncio si è riempito o chiuso mentre la candidatura aspettava |

Con il cercagruppi di M18 ([SPEC-22 §4.1](SPEC-22-group-finder.md#41-il-messaggio-gapp)) una richiesta può offrire **più ruoli** (issue #382): `r` resta il primo, quello che questa sezione legge e che preseleziona, e `rs` li porta tutti; *Accept* porta il ruolo scelto dal capo. Le regole di questa sezione valgono per il primo ruolo; un client di M9 non vede gli altri.

Regole del **candidato** (il pulsante *Apply* le controlla prima di mandare):

- **GRP-05** Manda solo al **capo**: il nome del personaggio con il GUID `author` nel roster, che deve essere online; mai su `GUILD`. Nessun altro sa chi si è candidato.
- Non si candida a un annuncio del proprio account; il proprio livello è tra `min` e `max`; il ruolo scelto ha `need` > 0; una candidatura per annuncio (una nuova sostituisce la vecchia), al massimo 3 in attesa in tutto; dopo un `decline` aspetta 10 minuti per lo stesso annuncio.
- Accetta una risposta solo dal personaggio `author` dell'annuncio (GUID dal roster) e solo per un annuncio a cui si è candidato.

Regole del **capo** (`Groups:OnApply`):

- **GRP-06** Accetta un `GAPP` solo se: il mittente è nel roster e non è del proprio account; l'annuncio è suo e aperto (§6.3); `k` e `r` sono validi. Al massimo **10 `GAPP` al minuto per mittente** (gli altri si ignorano) e **40 candidature in attesa per annuncio** (oltre, risponde `full`).
- Le candidature in attesa stanno in `char.groups.apps[id] = { [nome] = { r, c, l, at, guid } }` (salvate, così un `/reload` non le perde) e si cancellano quando l'annuncio si chiude; quelle del candidato in `char.groups.mine`. **Mai** in `Store`, mai sincronizzate.
- Quando il capo chiude l'annuncio (pulsante o `full`), manda `full` a ogni candidato in attesa. Un annuncio scaduto o abbandonato non manda nulla: ogni candidato lo vede chiuso da sé (§6.3) e toglie la propria candidatura.

### 6.6 Accettare e invitare

**GRP-07** Il capo clicca *Accept* su un candidato. Nello stesso gestore del clic:

1. controlli: il capo è solo o è capo del gruppo del gioco (`UnitIsGroupLeader("player")`, o `C_PartyInfo.CanInvite()`); il gruppo non è pieno (`Compat.Group.Size() < size`); se il gruppo ha 5 persone e `size` > 5, nessun invito e il testo `Convert your party to a raid first.` (Accord non chiama mai `ConvertToRaid`);
2. `Compat.Group.Invite(nome)`: `C_PartyInfo.InviteUnit` (nel dump; il vecchio `InviteUnit` globale **non** c'è nel dump di Forever, `Compat` tiene il ripiego), con i nomi con lo spazio di [SPEC-11 §6.6](SPEC-11-data-trust.md#66-nomi-con-lo-spazio);
3. `need[r]` scende di uno, `have` sale di uno, l'annuncio si riscrive; parte `GAPP accept`; se `need` arriva a zero, `status = "full"` e `GAPP full` agli altri.

*Decline* manda `GAPP decline` e toglie la candidatura. Accord **non** accetta candidature da solo, **non** invita senza il clic del capo e **non** risponde per il candidato all'invito del gioco. Dentro un'istanza i `GAPP` aspettano nella coda come ogni messaggio (NET-05); se `InviteUnit` funzioni da un addon su Forever e durante il lockdown della chat nelle istanze si verifica nel client (**[verificare]**, criterio "Real client" di M9.6).

### 6.7 Chi arriva dopo: il messaggio `GASK`

Gli annunci pubblicati mentre un client era offline non sono nei riepiloghi (GRP-03). Un client li chiede con `GASK` (tipo nuovo su `GUILD`, `Codec:RegisterType("GASK", {})`, priorità `NORMAL`):

- **quando**: all'apertura della vista Groups se in questa sessione non ha mandato un `GASK` negli ultimi 10 minuti; oppure 60–90 s dopo il primo `HELLO` di un primo accesso, se `groups.match` è acceso (§6.10, acceso di predefinito dalla migrazione 5: quindi di norma ogni accesso manda un `GASK`);
- **campo `h`**: stringa di impronte da 4 byte (`Hash.Fast(id .. ":" .. rev)`) degli annunci aperti che ha già, al massimo 60 (240 B);
- **risposta**: ogni client con un **proprio** annuncio aperto la cui impronta non è in `h` lo manda al richiedente come `REC` (`s = "groups"`) in `WHISPER`, dopo 0,5–3 s casuali, chiave di coda `GROUPS|<richiedente>`. Solo il capo (o il suo account) risponde: è di prima mano.
- **limiti**: si manda al massimo un `GASK` ogni 10 minuti (`Transport.RATE.GASK = { 1, 600 }`); chi riceve ne gestisce uno ogni 5 minuti per mittente e risponde a ogni richiedente al massimo una volta al minuto.
- **il pulsante *Aggiorna*** della pagina (issue #569, [SPEC-04](SPEC-04-ui-guild-tab-shell.md)): manda subito un `GASK` con `u = true`, senza aspettare i 10 minuti (contati a parte, `Transport.RATE.GASK_CLICK = { 1, 10 }`); chi riceve lo gestisce e risponde al massimo ogni 8 secondi per mittente (`Groups.CLICK_HANDLE`). Un client più vecchio ignora `u` e tiene i suoi limiti.

Nessun annuncio parte da sé all'accesso: chi entra riceve solo la risposta al proprio `GASK`, cioè gli annunci aperti in quel momento (con 49 annunci aperti, circa 12,6 KB per tutta la gilda, il caso peggiore; il simulatore di §6.8 passa con l'avviso acceso).

### 6.8 Limiti

| Limite | Valore |
|---|---|
| un annuncio (stima di `Config.EstimateSize`) | `maxBytes` 384 |
| testi | `act` 40, `note` 80, `meet` 40, commento della candidatura 60 caratteri |
| annunci aperti | uno per personaggio (§6.3, punto 5) |
| revisioni | `rev ≤ 100`; il client del capo riscrive `have`/`need` al massimo una volta ogni 10 s (le modifiche si uniscono) |
| durata | da 30 minuti a 4 ore; tolto 10 minuti dopo la fine |
| `GAPP` | ≤ 200 B codificato; 10 al minuto per mittente; 40 in attesa per annuncio; 3 in attesa per candidato |
| `GASK` | uno ogni 10 minuti mandato; uno ogni 5 minuti per mittente gestito; `h` al massimo 60 impronte |

- I limiti per mittente di [SPEC-11 §6.3](SPEC-11-data-trust.md#63-inondazioni) valgono così come sono: un record `groups` rifiutato conta tra i rifiutati (quarantena dopo 50 in 10 minuti); il testo decodificato conta nei 256 KB al minuto.
- **Simulatore** (`Tests/test_groups.lua`, sopra `Tests/sim`): 50 client, 5 ufficiali, **50 annunci aperti** (uno per client), ognuno riscritto 3 volte, 20 candidature al minuto in tutta la gilda, un `GASK` di ogni client alla prima apertura della vista, 45 minuti di accessi e uscite come in [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione). Devono valere **i limiti di SPEC-02 §4 senza cambiarli** (media ≤ 400 B/min, client più carico ≤ 2 KB/min, costo di un accesso ≤ 8 KB, allineati ≤ 100 e 200 B/min) e in più: costo di un `GASK` con 50 annunci aperti ≤ 16 KB per tutta la gilda; coda di `Transport` mai oltre 100. Se non stanno nei limiti, M9.6 cambia i valori di questa sezione e lo scrive qui; un limite di SPEC-02 si alza solo con una nota in SPEC-10.

### 6.9 Come è fatto (M9.6)

- `Data/Groups.lua` e `Data/GroupActivities.lua` (dopo `Data/Digest.lua` nel TOC); niente di visibile fino a M9.7. Con l'interruttore `groups` spento il modulo non registra eventi, non ha timer, non manda nulla e ignora `GAPP` e `GASK`; l'insieme non prende record (`Store.IsActive`). La versione del protocollo resta 1: un client `v0.8.0` scarta `GAPP` e `GASK` come tipi sconosciuti (NET-01) e un `REC` di un insieme che non conosce.
- **Store e Sync**: `Store.IsVolatile(set)`; `Sync` non mette i record volatili nei gruppi del riepilogo, quindi non entrano in `HELLO`, `BHELLO`, `OHELLO`, `REQ` e spinte; `Store:Check` con `firstHandOnly` rifiuta il record di un altro autore anche da un ufficiale (motivo `relay`). Backup ed esportazioni hanno già un elenco chiuso di insiemi, senza `groups`.
- **Tabella delle attività**: 19 spedizioni e 7 incursioni del gioco base; `C_LFGList` le aggiunge o le corregge alla prima lettura (categorie con `isRaid` o con "raid"/"dungeon" nel nome, **[verificare]**). `Groups:Post` accetta per `dungeon`/`raid` solo un `mapID` della tabella e del suo tipo.
- **Livello massimo**: `Compat.Player.MaxLevel()` (`GetMaxPlayerLevel`, 60 se non risponde). **Invito**: `Compat.Group.CanInvite()` (solo, oppure `UnitIsGroupLeader("player")`, oppure `C_PartyInfo.CanInvite()`, tutti nel dump) e `Compat.Group.Invite`.
- **Scritture del capo**: `Post` chiude prima il proprio annuncio aperto (`replaced`); l'id è il più grande tra `char.groups.next` e gli id propri già noti, più uno. `Update` e `Accept` riscrivono al massimo ogni 10 s (le modifiche in mezzo si uniscono); `Close` e `full` scrivono subito. La revisione 100 resta per chiudere: `Update` si ferma a 99. Al primo `PLAYER_ENTERING_WORLD` di un accesso (non dopo un `/reload`) gli annunci propri aperti si chiudono con `logout`, appena la gilda è nota, senza `GAPP full` (i candidati vedono il capo offline da soli).
- **Candidature**: il capo risponde `full` anche a una candidatura per un proprio annuncio non più aperto o per un ruolo che non cerca più (prima di contarla); dieci `GAPP` al minuto per mittente contano `apply` e `cancel` insieme. Il candidato smette di aspettare (`closed`) appena l'annuncio non è più aperto sul suo client, anche se un annuncio più nuovo dello stesso capo lo sostituisce; le risposte vengono dimenticate un'ora dopo che l'annuncio è sparito.
- **Pulizia** (`Groups:Tick`, ogni 60 s, e all'avvio): toglie i record scaduti, dimentica le candidature di annunci non più aperti, e annuncia `GROUPS_CHANGED(id)` quando lo stato di un annuncio cambia senza messaggi (scaduto, capo offline).
- **`GASK`**: `Groups:Ask()` (la vista lo chiamerà all'apertura); dopo il primo `HELLO` di un accesso parte da sé solo se l'avviso `groups.match` è acceso (`settings.notify.groups.off.match = false`). L'impronta è `Hash.Fast(id .. ":" .. rev)` su 4 byte.
- **Simulatore** (`Tests/test_groups.lua`, 50 client, 5 ufficiali, perdita 1%): un `GASK` con 49 annunci aperti costa 12,6 KB a tutta la gilda (misurato senza perdita); 45 minuti con riscritture, 20 candidature al minuto, un `GASK` di ognuno e accessi e uscite: media 62 B/min, client più carico 124 B/min; regime 4 B/min di media, 7 il più carico; coda di `Transport` al massimo 2. I limiti di §6.8 restano come sono.

### 6.10 La vista Groups (M9.7)

Vista `groups` (*Groups* / *Gruppi*, ordine 40), nello stile del pannello dei gruppi predefiniti, con [`ui-style.md`](ui-style.md):

- **Elenco**: tipo (icona), attività, livelli, ruoli cercati (icone con il numero), `have/size`, capo, età, tempo rimasto. Filtri (proprietario, 2026-11-29): i chip *All*, *Dungeon*, *Raid*, *Quest* e *PvP* (`Groups.FILTER_KINDS`); sotto, attività (`Widgets.Select`), il chip *Fits my level* con l'icona `person_check` e i tre chip dei ruoli *Tank*, *Healer* e *Damage* con le icone `role_tank`, `role_healer` e `role_damage`, per ogni classe, anche più d'uno insieme, ognuno con il suo tooltip; ricerca nel testo. Gli annunci dei tipi senza chip (*Elite*, *Farming*, *Professions*, *Help*, *Other*: il modulo e i client più vecchi li fanno ancora) si vedono solo con *All*. In una finestra stretta la seconda riga va a capo. Ordine predefinito: il più recente. I filtri si salvano in `account.settings.groupFilter`. I chiusi restano grigi 10 minuti.
- **Modulo** *Post a group*: tipo, attività (per spedizioni e incursioni un `Widgets.Select` della tabella, le istanze adatte al livello del giocatore in cima; altrimenti testo; per *Help* la zona attuale, `GetRealZoneText()`, già scritta), livelli (predefiniti quelli dell'attività), dimensione, ruoli cercati, nota, punto d'incontro, durata (30 min, 1, 2, 4 ore; predefinito 2). *Post*, *Update*, *Close*. Pubblicarne un secondo chiede di chiudere il primo.
- **Candidati** (solo il capo): nome, classe, livello, ruolo, commento, età; *Accept*, *Decline*. Fornitore `groups` del Centro azioni: una riga di urgenza 3 per candidato in attesa (`Bob wants to join as healer`), che apre questo elenco.
- **Candidarsi**: *Apply* con il ruolo **preselezionato**: il primo ruolo cercato tra quelli salvati nel Group Finder del gioco (`C_LFGListRoles.GetSavedRoles()`, nel dump); altrimenti il ruolo nel gruppo (`UnitGroupRolesAssigned("player")`); altrimenti il primo che la classe può fare (tabella `Groups.CLASS_ROLES`). Con M10 la dichiarazione della stagione viene prima. Accanto all'annuncio lo stato: `Applied as healer, waiting`, `Accepted: watch for the invitation`, `Declined`.
- **Avviso `groups.match`** (acceso di predefinito dalla migrazione 5, §3.7): un annuncio nuovo il cui tipo è nei filtri salvati, che va bene per il livello e cerca un ruolo che il giocatore può fare; al massimo uno ogni 5 minuti; trattenuto come ogni avviso (§4).
- La pagina del manuale *Groups* in inglese e italiano; la demo mostra 6 annunci e 2 candidati.
- **Come è fatto (M9.7).** Tre pagine nel selettore: *Groups* (l'elenco; sotto, l'annuncio scelto con *Apply* o *Withdraw*), *Post a group* (il modulo) e *My group* (i candidati, con il loro numero sul nome della pagina e sulla scheda). `UI/GroupsModel.lua` fa tutto ciò che si prova senza cornici. I ruoli per classe sono `Groups.CLASS_ROLES`; la dichiarazione della stagione è `Groups.SeasonRole()`, che oggi non risponde e che M10 sostituisce. `C_LFGListRoles.GetSavedRoles` si legge con i campi `tank`, `healer`, `dps` (il dump non li descrive, **[verificare]**).
- **Filtri**: si salvano tipo, livello e ruoli; l'attività e la ricerca valgono per la sessione. Un filtro salvato che contiene un tipo senza chip diventa *All*: `Groups:MigrateFilter()` lo riscrive una volta al caricamento dei dati salvati, e `Groups:Filter()` lo legge comunque così (nessun passo di schema: la forma non cambia). Nessun ruolo scelto = nessun limite nell'elenco; per l'avviso contano i ruoli scelti tra quelli della classe, e se non ce n'è nessuno valgono tutti i ruoli della classe. L'avviso chiede sempre che il livello vada bene, anche con *Fits my level* spento.
- **Avvisi**: `groups.applicant` esce per una candidatura nuova o che cambia ruolo. `groups.match` guarda un annuncio una volta sola, quando lo vede aperto (`notify.seen.groups`, la prima volta solo la fotografia); spento dal giocatore, entra nella cronologia come *muted* (NTF-01), con lo stesso limite di uno ogni 5 minuti; quelle voci *muted* non contano tra gli avvisi non letti del riepilogo all'accesso (§5), perché il giocatore non le vuole (campo del tipo `optIn`). Il modulo `groups` di `Notify` ha `feature = "groups"`: con l'interruttore spento non ha righe in Settings.
- **Azioni**: la riga del fornitore `groups` ha ordine 5 (la prima tra le righe di pari urgenza e ora). *Post* con un annuncio già aperto chiede un secondo clic entro 8 secondi. La demo mette annunci e candidature al loro posto solo con l'interruttore acceso.

## 7. Il Group Finder del gioco, in privato (M9.8)

### 7.1 Che cosa dice il dump

Nel dump di Forever 1.60.1 (`../WoW-Addons/docs/api.json`, consultato, non copiato) c'è `C_LFGList`:

- `CreateListing(createData)`, con `LfgListingCreateData` = `activityIDs`, `questID`, `isAutoAccept`, `isCrossFactionListing`, **`isPrivateGroup`**, `newPlayerFriendly`, `playstyle`, `generalPlaystyle`, `requiredDungeonScore`, `requiredItemLevel`, `requiredPvpRating`; `UpdateListing(createData)`; `RemoveListing` (tra i globali del client, non nella documentazione);
- `GetActiveEntryInfo()` → `LfgEntryData` con **`privateGroup`**; `HasActiveEntryInfo`, `IsPremadeGroupFinderEnabled`, `GetPremadeGroupFinderStyle`, `GetAvailableCategories`, `GetAvailableActivities`, `GetActivityInfoTable` (`fullName`, `mapID`, `minLevel`, `maxNumPlayers`, `categoryID`…);
- eventi `LFG_LIST_ACTIVE_ENTRY_UPDATE`, `LFG_LIST_ENTRY_CREATION_FAILED`, `LFG_LIST_ENTRY_EXPIRED_TIMEOUT`, `LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS`; `ADDON_ACTION_BLOCKED` e `ADDON_ACTION_FORBIDDEN` (`isTainted`, `function`).

Che cosa **non** dice: i dati di creazione non hanno nome né commento (il titolo viene dall'attività, il commento dalla casella del gioco, l'interfaccia "LFGListing" in stile Classic: `LFGListingComment_*`); il dump **non segna** le funzioni protette. Accord tratta quindi `CreateListing`, `UpdateListing` e `RemoveListing` come **protette**: servono un clic del giocatore e niente combattimento.

### 7.2 Regole

- **LFG-01 Mai pubblico**: Accord crea un annuncio nel gioco solo con `isPrivateGroup = true`, non lo cambia mai con `UpdateListing` e non scrive testo (né nome né commento). Dopo `LFG_LIST_ACTIVE_ENTRY_UPDATE`, se `GetActiveEntryInfo().privateGroup` non è `true` (il server ha ignorato il campo), la capacità diventa `missing` per quella versione del client (`account.gameFinder = { build, state }`, salvato: non si offre più) e parte l'avviso `groups.game` `The game listed the group publicly. Remove it?` con il pulsante *Remove* (un clic: `RemoveListing`).
- **LFG-02 Solo dal clic del capo**: `CreateListing` e `RemoveListing` si chiamano **solo** nel gestore `OnClick` di un pulsante di Accord premuto dal capo (*Also list privately in the game's Group Finder*, *Close*, *Remove*), mai da un timer, un evento, un messaggio o un comando; mai in combattimento (pulsante spento); solo se il giocatore è solo o capo del gruppo.
- **LFG-03 Niente taint**: Accord non tocca le cornici del Group Finder del gioco (`LFGListingFrame`, `PVEFrame`…), non chiama le funzioni `LFGListing*` dell'interfaccia del gioco e non fa hook. Se `ADDON_ACTION_BLOCKED` o `ADDON_ACTION_FORBIDDEN` nomina Accord, la capacità diventa `restricted` per la sessione, il pulsante sparisce e `/accord debug` lo dice.
- **LFG-04 Capacità** `gameFinderPrivate` (nuova in `Compat.FEATURES`): `available` quando `C_LFGList.CreateListing`, `RemoveListing`, `GetActiveEntryInfo` e `GetActivityInfoTable` sono funzioni e `IsPremadeGroupFinderEnabled()` è vero; per un annuncio si offre solo se è `dungeon` o `raid` e c'è un'attività del gioco con lo stesso `mapID` (§6.4). Gli altri tipi non hanno il pulsante.
- **LFG-05 Si chiude con l'annuncio della gilda**: il client ricorda l'annuncio creato da Accord (`char.groups.game` = id dell'annuncio della gilda). *Close* del capo chiama `RemoveListing` nello stesso clic. Quando l'annuncio della gilda si chiude da solo (pieno, scaduto) e quello del gioco c'è ancora (`HasActiveEntryInfo`), parte l'avviso `groups.game` con *Remove* (un clic). Il gioco toglie da sé l'annuncio pieno (`LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS`) e scaduto (`…_TIMEOUT`); all'uscita del capo **[verificare]**.
- **LFG-06 Chi lo vede**: un gruppo privato si vede dagli **amici e dai membri della gilda** del capo **[verificare]**: anche amici fuori dalla gilda. Il tooltip della casella lo dice: `Your friends outside the guild can see it too.` / `Lo vedono anche i tuoi amici fuori dalla gilda.` È una scelta del capo, con il suo clic.
- **LFG-07 Senza la capacità** non si offre nulla e non compare nessun testo: il cercagruppi di M9.6–M9.7 resta l'unico. M9.8 scrive l'esito della prova qui e nella checklist di M9.
- I candidati che arrivano dal Group Finder del gioco si gestiscono nella finestra del gioco; Accord vede solo la dimensione del gruppo (`have`).

### 7.3 Esito e come è fatto (M9.8)

- **Esito del dump (2026-11-25)**: la capacità **c'è**. Il dump di Forever 1.60.1 (build 70170) ha in `C_LFGList` `CreateListing` e `UpdateListing` (con `LfgListingCreateData.isPrivateGroup`), `RemoveListing` (tra i globali), `GetActiveEntryInfo` (con `LfgEntryData.privateGroup`), `HasActiveEntryInfo`, `IsPremadeGroupFinderEnabled`; gli eventi di §7.1 e `ADDON_ACTION_BLOCKED`/`_FORBIDDEN` (sistema `RestrictedActions`). Il dump **non** dice se queste funzioni sono protette né se il server rispetta il campo: l'interfaccia del gioco in stile Classic (`LFGListing*`) non ha una casella "privato". M9.8 quindi realizza la funzione con le regole di §7.2 e la prova nel client resta nella checklist di M9.10 (§10).
- **File**: `Data/GameFinder.lua` (dopo `Data/Groups.lua` nel TOC); in `Core/Compat.lua` il gruppo `Compat.LFG` (`Has`, `Enabled`, `ActivityFor(mapID)`, `CreatePrivate(activityID)`, `Remove`, `HasEntry`, `EntryPrivate`) e la capacità `gameFinderPrivate` in `Compat.FEATURES`, con le cinque API `lfg.*` nella prova di `/accord debug`. `Has` chiede che `CreateListing`, `RemoveListing`, `GetActiveEntryInfo`, `HasActiveEntryInfo` e `GetActivityInfoTable` siano funzioni; altrimenti la capacità è `missing` e non si offre nulla.
- **Creazione** (`Compat.LFG.CreatePrivate`): `{ activityIDs = { id }, isPrivateGroup = true, isAutoAccept = false, isCrossFactionListing = false, newPlayerFriendly = false }` e nient'altro; `UpdateListing` non si chiama mai. L'attività è la prima del client con lo stesso `mapID` (categorie di `GetAvailableCategories`, attività di `GetAvailableActivities`).
- **Solo dal clic**: le chiamate che scrivono sono in `GameFinder:List`, `:Remove` e `:CloseWith`, chiamate solo da `Model.GameList`, `GameRemove`, `Close`, `Submit`, `Update` e `Accept` di `UI/GroupsModel.lua`, cioè dai gestori `OnClick` della vista. Il pulsante sta in *My group*, accanto a *Close group*: *Also list in the game's finder* (con il tooltip di LFG-06) oppure *Remove from the game's finder* quando c'è un annuncio fatto da Accord; spento in combattimento.
- **Dopo la creazione**: il client aspetta `LFG_LIST_ACTIVE_ENTRY_UPDATE`; se `privateGroup` non è `true` (anche quando il campo **manca**) l'annuncio conta come pubblico: `account.gameFinder = { build, state = "missing" }`, capacità `missing`, avviso `groups.game` *The game listed your group publicly. Remove it?*. `LFG_LIST_ENTRY_CREATION_FAILED` e un annuncio tolto dal gioco (scaduto, pieno) fanno dimenticare `char.groups.game`.
- **Avviso `groups.game`** (livello `alert`, nuovo tipo del modulo `groups`, interruttore *My group in the game's Group Finder*): pubblico, oppure *Your group is closed but still in the game's Group Finder. Remove it?* quando l'annuncio della gilda si chiude senza un clic (pieno dopo un'unione, scaduto, uscita). Gli avvisi non hanno pulsanti: il clic sull'avviso apre *My group*, dove *Remove* è il pulsante. Uno per annuncio per sessione.
- **Bloccato** (LFG-03): `ADDON_ACTION_BLOCKED`/`_FORBIDDEN` con il nome di Accord e una funzione `LFGList`/`Listing` (o senza funzione) rendono la capacità `restricted` fino al prossimo caricamento.
- **Interruttore**: con `groups` spento il modulo non registra eventi, non offre nulla e `List`/`Remove` rispondono `off`.
- **Test**: `Tests/test_game_finder.lua` con il mock `Tests/mock/68_lfglist.lua`, dove `CreateListing` e `RemoveListing` funzionano solo dentro un clic (`Widget:Click` del mock è un evento dell'hardware) e altrimenti mandano `ADDON_ACTION_BLOCKED`.

## 8. Censimento degli addon (M9.9)

### 8.1 Che cosa si condivide

- **CEN-01** Gli addon **caricati** di questo personaggio: per `i` da 1 a `C_AddOns.GetNumAddOns()`, `name` (la cartella), `title` e `security` da `C_AddOns.GetAddOnInfo(i)`, caricato se il secondo valore di `C_AddOns.IsAddOnLoaded(i)` (`loaded`) è vero, versione da `C_AddOns.GetAddOnMetadata(name, "Version")`. Tutte nel dump; solo letture.
- **Fuori**: gli addon di Blizzard (`security == "SECURE"` o cartella che comincia con `Blizzard_`); gli addon installati ma non caricati (spenti, a richiesta non ancora caricati, con errori). Accord stesso **c'è** (le versioni in uso servono).
- **Pulizia**: cartella ≤ 64 caratteri; versione ≤ 40 caratteri, altrimenti nessuna (la regola di `Compat.Addon.State`); titolo senza codici di colore (`|c…`, `|r`), icone (`|T…|t`) e altre sequenze `|`, al massimo 48 caratteri, e non si manda se è uguale alla cartella.
- **CEN-02 Una sola lettura**: `Compat.Addon.Loaded()` (nuova) dà l'elenco ordinato per cartella, con le stesse chiamate e le stesse regole di `Compat.Addon.State` di M10.2.

**Rapporto con M10.2.** `Data/Integrations.lua` riconosce oggi solo gli addon noti di raid e loot (`Integrations.KNOWN`) **sul client del giocatore**, con `Compat.Addon.State(cartella)` e, per FDCP, il livello dell'API; la sua intestazione già dice che chi tra **gli altri** membri li ha viene dal censimento e che non tiene un campo proprio. M9.9 quindi **riusa** quella lettura (la stessa via di `Compat.Addon`, la stessa chiave: il **nome della cartella**, lo stesso limite della versione) e **non sostituisce nulla**: `Integrations:Detect` resta la fonte per il proprio client e per il livello; il censimento aggiunge la vista sugli altri. M9.9 aggiunge `Integrations:Holders(id)`, che legge il censimento con la cartella di `KNOWN` e dà gli account che hanno quell'addon caricato con la versione; finché `Features.raid` è spento nessuno la chiama.

### 8.2 L'insieme `addons`

Un record per personaggio, `id` = il suo GUID, `author` = un personaggio dello stesso account (come `contacts`); un insieme **normale**: nei riepiloghi, ritrasmesso dagli ufficiali (NET-11), salvato. Nei riepiloghi sta **a parte** dagli insiemi più vecchi (§8.7), così un client che non lo conosce confronta gli stessi riepiloghi di prima.

| Campo | Contenuto |
|---|---|
| `l` | elenco di `{ cartella, versione, titolo }` (versione e titolo possono mancare), ordinato per cartella |
| `more` | quanti addon sono rimasti fuori per il limite |
| `del` | `true` per un ritiro scritto da una versione che aveva ancora l'interruttore (§8.3): nessun `l` |

- **Limiti**: al massimo **120 voci**; `maxBytes` 6144 (stima); oltre, si tengono le prime in ordine di cartella e `more` dice quante mancano. Sul filo il `REC` è compresso (SPEC-02 §2).
- **Regola del proprietario** (`Census.ValidRecord`): `id` è un personaggio dell'account dell'autore (`SameAccount`); ogni voce rispetta §8.1; nessun carattere di controllo o `|`; con `del` nessun `l`.
- **Quando parte**: al primo accesso, 60–120 s dopo il primo `HELLO`, **solo se l'elenco è diverso** dal proprio record; quando cambia durante la sessione (un `ADDON_LOADED` di un addon a richiesta: nuovo controllo dopo 60 s, al massimo una volta ogni 10 minuti); e con lo stesso contenuto se il proprio record ha più di 30 giorni, così la conservazione non toglie un membro attivo.
- **Conservazione**: 60 giorni da `time` (`expires`); chi è uscito dalla gilda non si conta (§8.5) e il suo record scade.

### 8.3 L'interruttore

- **Nessun interruttore** (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): l'elenco è sempre condiviso. Prima c'era `account.settings.shareAddons` (acceso di predefinito, Q11); un valore salvato si ignora.
- **CEN-03** Questo client non scrive ritiri. Un record con `del = true` di una versione precedente si accetta (lo toglie dai conteggi); sui propri record il controllo successivo pubblica di nuovo l'elenco.
- *What I share* ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)) aggiunge la riga con `ShareModel.Add("addons", …)`: *Loaded addons* · tutta la gilda · all'accesso e quando cambiano · quanti addon e i primi 5 · *sempre condiviso*.

### 8.4 Chi vede che cosa (SPEC-10 Q11)

| Dato | Tutti i membri | Ufficiali e GM |
|---|---|---|
| quanti account usano un addon, la quota, le versioni | sì | sì |
| **chi** usa un addon | no | sì |
| il proprio elenco (il proprio account segnato in ogni riga) | sì | sì |

La scelta è quella **decisa dal proprietario** (2026-11-24, [SPEC-10 Q11](SPEC-10-risks-open-questions.md#2-domande-aperte-per-il-proprietario)) e sta in un punto solo, `Census.NAMES_VISIBLE_TO = "officers"`. È una regola **dell'interfaccia**: i record arrivano a tutta la gilda; tenerli davvero riservati chiederebbe il canale degli ufficiali (S5, non provato). Decisa dal proprietario come proposto ([SPEC-10 Q17](SPEC-10-risks-open-questions.md#2-domande-aperte-per-il-proprietario), 2026-11-25); il manuale e *What I share* lo dicono.

### 8.5 Conteggi

- **Unità = account** (alt raggruppati con l'elenco reciproco di `accounts`; un personaggio senza record `accounts` è un account da solo). Un account **usa** un addon se il record non cancellato di almeno uno dei suoi personaggi **nella gilda** lo elenca.
- **Denominatore**: gli account della gilda con almeno un record del censimento non cancellato. La vista lo dice sempre: `Out of 34 members who run Accord and share their list.` / `Su 34 membri che usano Accord e condividono l'elenco.` Chi non ha Accord non si conosce.
- **Versioni**: le versioni diverse, ognuna con il numero di account.
- `CENSUS_CHANGED` dopo un record nuovo, un cambio del roster o di gilda (calcolo raccolto per 1 s).

### 8.6 La vista

Vista `addons` (*Guild addons* / *Addon della gilda*, ordine 70): una tabella con nome (il titolo, o la cartella; la cartella nel tooltip), utenti, quota (%), versioni (la più usata e `+N`); ricerca; ordine per ogni colonna (predefinito: utenti, decrescente); la frase del denominatore sopra la tabella. Un ufficiale clicca una riga e vede chi: gli account (nome del main e personaggi) con la versione. La propria riga è segnata. Pagina del manuale in inglese e italiano.

### 8.7 Come è fatto (M9.9)

- **File**: `Data/Census.lua` (dopo `Data/GameFinder.lua` nel TOC), `UI/GuildAddons.lua`; in `Core/Compat.lua` `Compat.Addon.Loaded()` (`C_AddOns.GetNumAddOns`, `GetAddOnInfo(i)`, `IsAddOnLoaded(i)`, `GetAddOnMetadata`; `nil` se il client non ha le chiamate: allora non si pubblica nulla) e le due capacità `addons.GetNumAddOns`, `addons.GetAddOnInfo` di `/accord debug`. In `Net/Store.lua` l'insieme `addons` con `feature = "census"` e `summary = "extra"`.
- **Voci**: `{ cartella, versione, titolo }` come tabella a posizioni; `""` = senza versione quando c'è il titolo. Da versione e titolo si tolgono le sequenze `|`; il limite di dimensione si applica sulla stima di `Config.EstimateSize` (circa 70–100 B per voce: con titoli lunghi i 6144 B arrivano prima delle 120 voci).
- **Sincronizzazione separata nei riepiloghi** (`Net/Sync.lua`): la `v0.8.0` non conosce l'insieme; se i suoi record entrassero nel digest dell'autore, un client vecchio e uno nuovo non si troverebbero mai allineati e si rimanderebbero record a ogni `HELLO`. Perciò ogni autore con un censimento ha una **voce in più**, con la chiave di `"+" .. GUID`: in `c` del `HELLO` (stesso formato di `s`), in `cb` del `BHELLO` (**12 blocchi** da 3 byte, ognuno 8 blocchi vicini dei 96; il messaggio resta sotto 512 B) e in `c` del `DIGEST`. `s`, `b` e `d` sono identici a quelli di prima. Verso chi non ha mandato quei campi non si spinge, non si chiede e non si confronta nulla del censimento; con l'interruttore spento i campi non si mandano e quelli ricevuti si ignorano. La soglia del `BHELLO` conta solo gli autori degli altri insiemi. Un `REC` di un insieme sconosciuto **o spento** si ignora senza contare contro il mittente. Un insieme aggiunto dopo non entra in questo riepilogo (un client che conosce solo il censimento calcolerebbe un `c` diverso per sempre): il catalogo delle ricette ha il suo, `rc`/`rcb`, e le offerte dei mentori il loro, `mn`/`mnb` (nella `v0.12.0` stavano ancora qui, per errore) ([SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)).
- **Quando**: `SYNC_HELLO` (il primo della sessione o della nuova gilda) arma un controllo dopo 60–120 s; `ADDON_LOADED` e un record del proprio account arrivato dalla gilda ne chiedono un altro dopo 60 s, al massimo uno ogni 10 minuti; *Clear guild data* anche. In modalità demo non si pubblica; la demo ha i suoi elenchi inventati (`DemoData.Build().addons`).
- **Lettura**: `Census:Summary()` (conteggi, mai nomi), `Census:Who(cartella)` (applica `NAMES_VISIBLE_TO`; la propria voce c'è sempre, anche se non condivisa: `shared = false`, non contata), `Census:Count(cartella)`, `Integrations:Holders(id)`. I record scaduti non si contano anche prima di essere tolti. `CENSUS_CHANGED` raccoglie per 1 s.
- **Vista**: la frase del denominatore, la tabella (colonna *Versions* ordinata per numero di versioni, poi per la più usata) e sotto la riga scelta chi usa l'addon (per un membro solo la propria voce).
- **Test**: `Tests/test_addons_census.lua`, con il mock di `C_AddOns` per indice. Nel simulatore: gli elenchi arrivano a tutti e a chi entra dopo (dagli autori e, per chi è offline, dall'ufficiale designato), anche con i blocchi; un client senza il censimento non riceve nulla di più, non chiede nulla e non rifiuta nulla; **50 client con 60–110 addon ciascuno** (record di circa 5–6 KB stimati) restano nel budget di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione). I numeri misurati sono in SPEC-02 §4.
- **Costo da tenere presente**: la prima volta chi entra riceve l'elenco di tutti (circa 1–2 KB compressi per personaggio), dagli autori online e dall'ufficiale designato; poi viaggiano solo gli elenchi cambiati.

### 8.8 Gli addon fissati (proprietario, 2026-11-30, [ADR 0033](../adr/0033-pinned-addons-one-officer-record-requests-by-hand.md))

Gli ufficiali segnano gli addon che **tutti dovrebbero avere**.

- **Dati**: l'insieme `addonpins` (`feature = "census"`), un solo record `pins`: `{ l = { { cartella, titolo? }, … } }`, in ordine di cartella, **al massimo 20**, 3072 byte (se i titoli non entrano restano le sole cartelle). Lo scrivono e lo ritrasmettono solo ufficiali e Guild Master (NET-12, `authorAny`); un elenco vuoto toglie tutto; vince la `rev` più alta (di due modifiche nello stesso momento una si perde). Riepilogo a parte `pins` (`pn`/`pnb`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)); un client di prima ignora insieme e campi.
- **PIN-01** Si fissa solo un addon **già nell'elenco**, con la stella della sua riga (piena = fissato). Nessun nome scritto a mano.
- **PIN-02** I fissati stanno **in cima** con qualunque ordine; un fissato che nessuno condivide ha comunque la sua riga (0 membri). Una riga fissata che l'account non ha (né caricata su questo personaggio né nel proprio record) dice *You don't have it*. La frase sopra la tabella conta i fissati. Nessun avviso automatico.
- **PIN-03** Sotto un addon fissato un ufficiale ha due schede, *Has it* e *Missing*: i mancanti sono `Census:Without` (solo chi condivide un elenco), prima gli online, con il personaggio con cui sono online o da quanto non si vedono. Per un membro la vista resta quella di §8.6.
- **PIN-04** *Notify* (e *Notify all online*) manda `APIN { f = cartella }` in `WHISPER` al personaggio online: **una volta ogni 24 ore** per account e addon. Chi riceve mostra l'avviso `addons.pin` (*Boss asks you to install Details!*, livello `alert`, si può zittire) solo se il mittente è un ufficiale del proprio roster, l'addon è fissato, non è caricato e non ne è arrivato un altro per quell'addon nelle ultime 24 ore. Il messaggio non porta testi. Un client di prima non conosce `APIN` e lo ignora.
- **PIN-05** *Whisper* apre la casella di chat con la frase già scritta (*Our guild asks everyone to have the addon X. Could you install it?*): **la invia l'ufficiale**.
- **Locale**: `GuildKey:Data().addonPins = { sent, got }` (quando si è chiesto e ricevuto), mai inviato.
- **File**: `Data/AddonPins.lua`, `UI/GuildAddons.lua`. **Test**: `Tests/test_addon_pins.lua`. **[verificare]** nel client: `Compat.Chat.OpenWhisper` con un nome con lo spazio.

## 9. Test per passo

| Passo | Test | Che cosa prova |
|---|---|---|
| M9.2 | `Tests/test_actions.lua` | tre fornitori in un elenco, ordine di §2.2, una riga sparisce quando la cosa è risolta nella sua vista, il limite di ACT-02, un fornitore che fallisce non ferma gli altri |
| M9.3 | `Tests/test_notify.lua`, `Tests/test_toast.lua` (posto, trascinamento, pila, pausa, icone, aspetto) | le opzioni di M5 funzionano come prima; un tipo spento non esce ma entra nella cronologia; 200 voci e 30 giorni; NTF-04–NTF-08 |
| M9.4 | `Tests/test_quiet.lua` | trattenuti in combattimento, in istanza e nelle ore di quiete (anche oltre la mezzanotte), escono una volta sola e in ordine |
| M9.5 | `Tests/test_digest.lua` | vuoto e muto se nulla è cambiato; mai il nome di chi ha dato un like; niente dopo un `/reload`; la prima volta solo la fotografia |
| M9.6 | `Tests/test_groups.lua`, `Tests/test_features.lua` | un annuncio da fuori gilda o con un autore falso si rifiuta (anche da un ufficiale); le candidature arrivano solo al capo; pieno, scaduto e abbandonato si chiudono su ogni client; `GASK`; il simulatore con 50 annunci aperti nei limiti di §6.8; con l'interruttore spento niente si accetta né si manda |
| M9.8 | `Tests/test_game_finder.lua` (mock di `C_LFGList`) | senza capacità nulla; con la capacità la creazione solo dal clic, sempre privata, chiusa con l'annuncio della gilda; un annuncio diventato pubblico spegne la capacità |
| M9.9 | `Tests/test_addons_census.lua` | conteggi su molti autori; chi spegne sparisce dai conteggi; un elenco cambiato sostituisce il vecchio; un elenco troppo lungo si taglia; i vecchi scadono; niente addon di Blizzard; `Integrations:Holders` |

## 10. Cosa resta da verificare nel client

- Gli id di `SOUNDKIT` per i suoni degli avvisi (§3.4).
- `C_PartyInfo.InviteUnit` da un addon, con nomi con lo spazio e dentro un'istanza durante il lockdown della chat (§6.6).
- `GetMaxPlayerLevel`, `GetRealZoneText(mapID)` e quali spedizioni e incursioni ha Forever (§6.4); `C_LFGListRoles.GetSavedRoles` (§6.10).
- Se gli annunci privati esistono su Forever, chi li vede, se `CreateListing`/`RemoveListing` chiedono un evento dell'hardware e se il gioco toglie l'annuncio quando il capo esce (§7).
- `C_AddOns.GetAddOnInfo` per indice e il valore di `security` degli addon di Blizzard su Forever (§8.1); quanto sono grandi gli elenchi veri rispetto al limite di 120 voci e 6 KB, e come sono scritti titoli e versioni (§8.7).
