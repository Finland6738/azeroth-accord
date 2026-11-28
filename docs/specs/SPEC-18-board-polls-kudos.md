# SPEC-18: Bacheca, sondaggi e riconoscimenti

Specifica della milestone M14 ([roadmap](../roadmap/M14-board-polls.md)): la **bacheca degli annunci** che gli scrittori scelti dalla gilda pubblicano, fissano in cima e fanno scadere; lo **storico del messaggio della gilda** (MOTD), condiviso, così chi era offline vede anche i messaggi vecchi; i **sondaggi** degli ufficiali con una chiusura, **un voto per account** attraverso il notaio dei like ([SPEC-07 §2](SPEC-07-reputation-social.md#2-like)) e solo i totali in vista; i **kudos**, un breve motivo facoltativo che accompagna un like, viaggia in whisper fino al destinatario e resta solo da lui. Ogni sezione dice il passo che la realizza (M14.2–M14.5; M14.6 è la prova e il rilascio `v0.14.0`). Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q57–Q62), con una proposta che il codice applica finché il proprietario non risponde. La decisione di architettura è [ADR 0029](../adr/0029-board-motd-history-polls-through-the-notary-kudos-kept-by-the-target.md).

**Criterio di uscita** (M14.6, nel gioco): un ufficiale apre un sondaggio; due personaggi dello stesso account possono votare una volta sola; ogni client mostra gli stessi totali.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`); un **giorno** è il giorno UTC scritto `AAAAMMGG`, come in [SPEC-12](SPEC-12-officer-tools.md). Le lunghezze sono in **byte** UTF-8 (una lettera accentata italiana conta 2). Ogni testo scritto da un giocatore passa dalla pulizia di [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (niente `|` né caratteri di controllo); gli a capo valgono solo dove lo dice la sezione.

## 1. Principi

Valgono le regole di fiducia di [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md) e quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| BUL-01 | **Il gioco resta la fonte del MOTD** | Accord **legge** il messaggio della gilda e ne tiene lo storico; non lo cambia mai (`GuildSetMOTD` non si chiama in nessun modulo di M14: il test lo sostituisce nel client finto con una funzione che fa fallire il test se chiamata) |
| BUL-02 | **Un voto per account, chi ha votato non si vede** | il voto di un sondaggio passa dal notaio dei like come un like: viaggia in whisper a un ufficiale, mai su `GUILD`; nel record pubblicato c'è uno **pseudonimo per sondaggio**, mai un nome o un GUID; l'interfaccia mostra solo i totali (§5) |
| BUL-03 | **Il motivo di un kudos è del destinatario** | il testo viaggia solo in whisper, mai su `GUILD` né in un record; lo tiene solo il computer di chi lo riceve; il nome di chi lo manda non si mostra se non lo firma (§6) |
| BUL-04 | **Ognuno scrive il proprio record** | un annuncio lo scrive solo l'account del suo autore; gli ufficiali non cambiano il testo di un altro, lo **tolgono** con un record loro (§3.3); le schede dei sondaggi le scrive il notaio (NET-12), come il libro dei like |
| BUL-05 | **Nessun dato inventato** | lo storico del MOTD contiene solo testi che un client ha letto dal gioco; quando un client non sa l'ora esatta di un cambio lo dice ("between … and …"), non la indovina |
| BUL-06 | **Il traffico condiviso non sale** | M14 aggiunge quattro insiemi piccoli scritti da clic (o da un cambio del MOTD) e due messaggi in whisper (§9); il limite di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) resta quello di oggi |

## 2. Moduli, interruttore, dati locali

### 2.1 L'interruttore `bulletin`

Tutto M14 è dietro un interruttore nuovo, **`bulletin`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **spento** nei passi M14.2–M14.5 e acceso da M14.6. Spento: non si vede nulla di M14 (né le pagine *Announcements* e *MOTD history* di Home, né *Polls* e *Kudos* di Community, né il campo del motivo nella conferma del like, né le righe del Centro azioni e di *What I share*); i comandi `/accord news`, `/accord motd`, `/accord polls` e `/accord kudos` rispondono come comandi sconosciuti; gli insiemi `news`, `motd`, `polls` e `ballots` non si scrivono, non si accettano e non si mandano (`feature = "bulletin"` nella definizione di `Net/Store.lua`); il riepilogo `bt` non si manda (§9.2); i messaggi `BALLOT` e `KUDOS` non si mandano e quelli che arrivano si ignorano; il MOTD non si registra. Il like resta quello di M4.

`bulletin` **non** accende altri interruttori (nessuna voce in `Features.IMPLIES`): le righe del Centro azioni e gli avvisi vogliono anche `actions`. Come gli altri interruttori, i moduli chiedono `Features.On("bulletin")` quando agiscono, mai una volta sola al caricamento. I test lo accendono e lo spengono (`Tests/test_features.lua` e i test di ogni passo, §11).

### 2.2 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/News.lua` | l'insieme `news` (annunci, scrittori, rimozioni), lo stato *letto*, gli avvisi (§3) | M14.2 |
| `UI/News.lua` | la pagina *Announcements* di Home e la finestra *New announcement* | M14.2 |
| `Data/MotdHistory.lua` | la lettura del MOTD, l'insieme `motd`, chi registra e quando (§4) | M14.3 |
| `UI/MotdHistory.lua` | la pagina *MOTD history* di Home | M14.3 |
| `Data/Polls.lua` | gli insiemi `polls` e `ballots`, il voto (`BALLOT`), la parte del notaio, i totali, il fornitore del Centro azioni (§5) | M14.4 |
| `UI/Polls.lua` | la pagina *Polls* di Community e la finestra *New poll* | M14.4 |
| `Data/Kudos.lua` | il motivo del like, il messaggio `KUDOS`, i kudos ricevuti (§6) | M14.5 |
| `UI/Kudos.lua` | la pagina *Kudos* di Community; il campo del motivo nella conferma del like (`UI/Reputation.lua`, `UI/MemberCard.lua`) | M14.5 |

`Data/Board.lua` e `UI/Board.lua` sono già la bacheca compro/vendo di M13 ([SPEC-17 §6](SPEC-17-guild-economy.md#6-la-bacheca-comprovendo-m135)): per non confonderle, la bacheca di M14 si chiama **Announcements** nell'interfaccia e `news` nel codice.

**Le viste** (registrate come le altre, `Shell:RegisterView`, con la destinazione della mappa di [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)):

| Vista (`Config.VIEWS`) | Destinazione | Pagina | Comando |
|---|---|---|---|
| `news` | **Home** | *Announcements* / *Annunci*, dopo il Centro azioni e gli Avvisi | `/accord news` |
| `motd` | **Home** | *MOTD history* / *Storico del MOTD*, dopo *Announcements* | `/accord motd` |
| `polls` | **Community** | *Polls* / *Sondaggi*, dopo il Manuale | `/accord polls` |
| `kudos` | **Community** | *Kudos*, dopo *Polls* | `/accord kudos` |

Nessuna icona nuova nella barra: M14 aggiunge **pagine** a due destinazioni che ci sono già (ui-style §9.11: "una milestone nuova aggiunge pagine a una destinazione, non icone"). Con quattro pagine la riga di Home e quella di Community possono non stare nel pannello stretto della finestra Gilda: le ultime vanno dietro *Altro* come oggi.

### 2.3 Eventi del Bus

`NEWS_CHANGED(id)`, `MOTD_CHANGED(text)` (il gioco ha un MOTD diverso da quello letto prima), `MOTD_HISTORY_CHANGED()`, `POLLS_CHANGED(id)` (un sondaggio o una scheda arrivati o scritti; `id` nil = più sondaggi), `KUDOS_RECEIVED(entryId)`. Si aggiungono all'intestazione di `Core/Bus.lua`.

### 2.4 Dati locali

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, al primo uso.

| Chiave | Contenuto | Sezione |
|---|---|---|
| `GuildKey:Data().bulletin` | `{ next, read, notified, motdSeen, motdAt, voted, pending, kudosOut, kudos }`: il contatore degli id degli annunci; gli annunci letti (`read[id] = rev`); il libro degli avvisi; l'ultimo MOTD che questo account ha letto dal gioco e quando (`motdSeen`, `motdAt`, per dire "between … and …"); i sondaggi votati da questo account con la scelta (`voted[pollId] = { o, at }`); i voti in coda per il notaio (`pending`); i motivi in coda (`kudosOut`); i kudos ricevuti (`kudos`) | §3–§6 |

`GuildKey:Data()` è comune a tutti i personaggi dell'account sullo stesso computer (come `likes`, SPEC-07 §2.2): un voto dato da un personaggio nasconde il pulsante a tutti gli altri. La scelta di un voto e i kudos ricevuti esistono **solo qui** (BUL-02, BUL-03). *Cancella i dati della gilda* (M6.1) toglie `bulletin`. I kudos ricevuti entrano nel backup personale (M7.5, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-contenuto)) perché nessun altro computer li ha; il resto di `bulletin` no (lo stato *letto* e la coda si rifanno, gli insiemi tornano dalla sincronizzazione).

## 3. La bacheca degli annunci (M14.2)

### 3.1 L'insieme `news`

Un insieme sincronizzato su `GUILD`, con tre tipi di record:

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Annuncio | `N:<GUID autore>:<n>` | `title` (1–60 byte), `body` (0–600 byte, al massimo 12 righe: gli a capo valgono), `pin` (`true` o assente: fissato in cima), `until` (giorno di scadenza), `created`, `edited` (ora dell'ultima modifica del testo, se c'è), `state` = `open` \| `withdrawn` | l'account dell'autore, se è uno **scrittore** (§3.2) | 1024 |
| Scrittori | `W` | `r` = da 0 a 10 gradi `{ i = indice del grado, n = nome del grado }` | ufficiali e Guild Master | 768 |
| Rimozione | `X:<id dell'annuncio>` | `why` (0–80 byte, facoltativo: lo vede solo l'autore e gli ufficiali) | ufficiali e Guild Master | 256 |

Le grandezze sono stime di `Config.EstimateSize`, che conta anche i nomi dei campi, confermate in M14.2 con i campi al massimo (`Tests/test_news.lua`; il record `W` con 9 gradi dai nomi di 32 byte supera i 512 stimati in M14.1: 768). Il numero `n` cresce per autore (`bulletin.next`, mai sotto il più alto tenuto). `until` è da 1 a `News.MAX_DAYS` = 60 giorni dopo il giorno di `created`, `News.DAYS` = 14 di predefinito: ogni annuncio scade (il criterio di M14.2).

### 3.2 Chi scrive

Gli **scrittori** sono il Guild Master, gli ufficiali (lo stesso `officer` del roster che usa NET-12) e i **gradi scelti** dalla gilda nel record `W`, con la stessa forma e le stesse regole degli scrittori del manuale ([SPEC-15 §3.3](SPEC-15-guild-handbook-loot.md)): un grado vale solo se nel roster di chi riceve l'indice `i` ha ancora il nome `n`. Senza record valgono gli ufficiali e il Guild Master: il predefinito è **una sola costante**, `News.WRITERS = "officers"` (SPEC-10 Q57). `News.IsWriter(member)` è l'unico punto che decide, per l'interfaccia e per le regole di fiducia. La scelta dei gradi è in fondo alla pagina, solo per gli ufficiali (*Who can post*).

La scelta sta **nell'insieme `news`**, non in `guildcfg`: un client `v0.13` rifiuta un record di `guildcfg` con un id che non conosce (motivo `owner`, [SPEC-03 §8](SPEC-03-data-model.md#8-impostazioni-della-gilda-guildcfg)) e lo conterebbe contro l'ufficiale che lo manda; un insieme sconosciuto invece lo ignora senza contarlo (SPEC-02 §6).

### 3.3 Regole di fiducia (NEWS-01…NEWS-05)

- **NEWS-01 Solo scrittori.** Un annuncio si accetta se l'autore è uno scrittore secondo il roster di chi riceve e arriva di prima mano (il suo account, NET-10), o se lo ritrasmette un ufficiale (NET-11) con il contenuto dell'autore. L'id deve cominciare con il GUID dell'autore (`owner`): un annuncio lo modifica e lo ritira solo il personaggio che l'ha scritto (SPEC-10 Q63). L'autore può aver perso il grado dopo (`authorAny`): l'annuncio resta valido fino alla scadenza, ma una sua revisione nuova arriva da un non scrittore e si rifiuta (`authority`). È il criterio di M14.2 ("only writers chosen by the guild can post").
- **NEWS-02 Forma.** Campi e limiti di §3.1; `until` tra il giorno di `created` e 60 giorni dopo, non già passato alla prima scrittura; `created` non dopo il `time` del record; nessun campo oltre quelli di §3.1. Altrimenti `owner`.
- **NEWS-03 Passaggi.** L'autore cambia `title`, `body`, `pin` e `until` (sempre entro 60 giorni da `created`); `created` non cambia (`locked`). `open` → `withdrawn`, mai indietro (`locked`): per ripubblicare se ne scrive uno nuovo.
- **NEWS-04 Rimozione.** Un record `X:` si accetta solo da un ufficiale o dal Guild Master (NET-12, `authorAny`), con l'id di un annuncio (anche non ancora arrivato: vale quando arriva). Un annuncio con il suo `X:` non si mostra a nessuno, tranne all'autore e agli ufficiali, che vedono "Removed by an officer" e il motivo. Nessuno cambia il testo di un altro (BUL-04). `W` e `X:` di un non ufficiale: `authority`.
- **NEWS-05 Ritmo e limiti.** Al massimo `News.MAX_OPEN` = 10 annunci aperti per autore (con il suo account) e 20 revisioni all'ora per autore (`rate`); `News:Post` rifiuta oltre (`limit`). In vista al massimo 30 annunci, i più recenti; al massimo **3 fissati** in cima (i più recenti tra quelli con `pin`; gli altri si mostrano come gli annunci normali, e l'autore lo sa nella finestra).

### 3.4 Scadenza e conservazione

- Un annuncio **sparisce da solo** il giorno dopo `until`, su ogni client, dalla data e senza scrivere nulla (il criterio di M14.2, "expired posts disappear").
- Il record di un annuncio si cancella **7 giorni dopo la fine del giorno `until`**, anche se è ritirato o rimosso: fino ad allora resta (nascosto), così un client che era offline non lo riporta in vita. Un `X:` si cancella 70 giorni dopo il suo `time`, più a lungo di qualsiasi annuncio che può nominare (anche di uno non ancora arrivato). `W` non scade.
- Un autore che esce dalla gilda: i suoi annunci restano fino alla scadenza, con il nome attenuato.

### 3.5 Nuovi, letti, avvisi

- **Nuovo** è un annuncio aperto che questo account non ha letto, o letto in una `rev` più vecchia ("Updated"). Si segna letto quando la sua card resta in vista per 2 secondi o con *Mark all as read*. La prima volta che `bulletin` si accende, gli annunci creati da più di 7 giorni contano come letti.
- Il badge della scheda *Announcements* conta i nuovi; la barra somma i badge delle pagine di Home (ui-style §9.11).
- **Avviso** `news.new` (livello `normal`, una volta per annuncio, chiave `<id>`; interruttore del tipo `notify.news.off.new`): "New announcement from Alice: <titolo>". Una modifica non lo ripete. Con `actions` spento esce una riga in chat. Il fornitore del Centro azioni non c'è (un annuncio non chiede un'azione).

### 3.6 La pagina *Announcements*

Un elenco a **card** (non una tabella: ogni annuncio ha un testo lungo), quindi con il menu **Sort by** di [ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27) (`Widgets.SortMenu`: *Newest*, *Expires soon*, *Author*; crescente o decrescente; i fissati restano in cima in ogni ordine). Ogni card: il titolo (Title medium), l'icona `push_pin` se fissato, un badge *New* o *Updated*, l'autore nel colore di classe, la data e "Expires in 5 days", il testo. La ricerca del pannello filtra titolo, testo e autore.

- **Scrittori**: *New announcement* (il pulsante pieno della pagina) apre la finestra con *Title*, *Text*, *Pin to the top*, *Expires after* (segmentato 3, 7, 14, 30 giorni, o *Other* con un numero di giorni fino a 60) e *Post* (pieno). Sulla propria card *Edit* e *Withdraw* (pulsanti di testo; *Withdraw* chiede **Confirm**).
- **Ufficiali**: su ogni card *Remove* (pulsante di testo, con un motivo facoltativo e **Confirm**); in fondo *Who can post* (i gradi, come *Writers* del manuale).
- Senza annunci: uno stato vuoto ("No announcements yet." e, per gli scrittori, il pulsante).

## 4. Lo storico del MOTD (M14.3)

### 4.1 Lettura dal gioco

Il messaggio della gilda si legge con `C_GuildInfo.GetMOTD()` (nel dump di Forever: restituisce `motd`, una stringa), altrimenti con `GetGuildRosterMOTD()` (globale, nel dump senza firma), attraverso `Compat.Guild.Motd()`. Il cambio arriva con l'evento `GUILD_MOTD` (nel dump, con `motdText`). Chi lo ha cambiato il gioco **non lo dice**: il dump non ha un'API che lo dia, e il registro degli eventi della gilda ([SPEC-16 §5.1](SPEC-16-recruitment-trials-mentors.md#51-chi-è-nuovo), R19) non elenca i MOTD. Lo storico dice quindi **quando** un client ha visto ogni messaggio, non chi lo ha scritto. **[verificare]** in M14.6: se `GUILD_MOTD` arriva anche all'accesso (molti client lo mandano per mostrare il messaggio in chat) e a tutti i membri online insieme.

- **Cambio visto dal vivo**: un `GUILD_MOTD` più di 60 s dopo l'accesso con un testo diverso da `bulletin.motdSeen`. L'ora del cambio è quella dell'evento.
- **Cambio scoperto all'accesso**: 120 s dopo il primo scambio dei riepiloghi (così lo storico degli altri è già arrivato) il client legge il MOTD; se è diverso da `motdSeen`, il cambio è avvenuto tra `motdAt` (l'ultima volta che questo account ha visto il testo vecchio) e adesso.
- Un `GUILD_MOTD` nei primi 60 s si confronta solo dopo: finché il controllo dell'accesso non è fatto, `motdSeen` e `motdAt` restano quelli della sessione di prima (altrimenti il cambio avvenuto mentre l'account era via si perderebbe). Alla fine del primo minuto un client senza eventi legge il messaggio (senza scrivere nulla), così un cambio successivo ha un termine di confronto.
- Dopo il controllo dell'accesso ogni lettura aggiorna `motdSeen` e `motdAt`, anche all'uscita (`PLAYER_LOGOUT`, se il testo è quello già visto). Un testo vuoto è un MOTD **tolto** e si registra come tale ("(cleared)"); un client che legge un testo vuoto senza aver mai visto nulla non registra niente.

### 4.2 L'insieme `motd`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Voce | `M:<8 cifre esadecimali di Hash.Fast(testo)>:<giorno di at>` | `text` (0–255 byte, il testo come lo dà il gioco dopo la pulizia: via i codici di colore e dei collegamenti, di cui resta l'etichetta, poi i caratteri di controllo e i `\|`, una riga sola, tagliata a 255 byte), `at` (ora in cui il client lo ha visto per primo), `after` (facoltativo: ora prima della quale il testo era ancora quello vecchio, per un cambio scoperto all'accesso) | **ogni membro** con l'addon che ha visto il cambio (§4.3) | 512 |
| Voce nascosta | `X:<id della voce>` | nessuno | ufficiali e Guild Master | 192 |

L'id viene dal contenuto (come le voci dei like): due client che vedono lo stesso cambio lo stesso giorno scrivono **lo stesso id**, e il deposito ne tiene **uno** (`Store.Compare`: a parità di `rev` il `time` più recente, poi il GUID dell'autore maggiore; uguale su ogni client). È il criterio di M14.3 ("two clients that saw the same change keep one entry").

### 4.3 Chi registra e quando

Un cambio lo vedono tutti i membri online insieme: perché la gilda non scriva cinquanta voci uguali, ognuno aspetta e scrive solo se nessun altro lo ha già fatto.

1. **Dal vivo**: un ufficiale aspetta 2–10 s casuali, un membro 20–90 s; se intanto arriva una voce con lo stesso id, non scrive nulla. Due scritture che si incrociano danno lo stesso id (§4.2).
2. **All'accesso**: il client scrive solo se il testo è diverso da `motdSeen` e nessuna voce che tiene ha lo stesso testo con `at` negli ultimi 30 giorni; la voce ha `at` = l'ora della lettura e `after` = `motdAt`, dopo la stessa attesa del punto 1. Chi era online quando è cambiato ha già scritto la voce esatta, che arriva con la sincronizzazione prima della lettura. Un computer senza `motdSeen` (membro nuovo, computer nuovo) non scrive se la voce più recente che tiene ha già quel testo.
3. **Prima volta**: un client che non tiene nessuna voce registra il MOTD di quel momento, senza `after` se non ha visto un testo diverso prima; lo storico parte da lì (Accord non sa nulla dei messaggi di prima, e la pagina lo dice con "History since …").
4. Un client che ha già 3 voci sue per quel giorno (MOTD-03) non ne scrive altre: gli altri le rifiuterebbero, e le scrive un altro client che aspetta di più.

Un testo uguale scritto in due giorni diversi (lo stesso messaggio rimesso, o un cambio a cavallo della mezzanotte UTC visto da un client dopo) dà due voci: la pagina mostra **una riga sola** per due voci consecutive con lo stesso testo, con la prima ora, e il tooltip dice tutte e due. La regola è dell'interfaccia: i dati restano gli stessi su ogni client.

### 4.4 Regole di fiducia (MOTD-01…MOTD-04)

- **MOTD-01 Ogni membro.** Una voce si scrive una volta (`rev` 1) e il suo testo non cambia (`locked`). Una voce si accetta di prima mano da qualsiasi membro (NET-10) o ritrasmessa da un ufficiale (NET-11); l'id deve essere quello che il testo e il giorno di `at` danno (`owner`). Chi la scrive è l'**autore** del record: la pagina lo dice nel tooltip ("Recorded by Carol"), non come chi ha cambiato il messaggio.
- **MOTD-02 Forma.** `at` non dopo il `time` del record e non più di 24 ore prima; `after` prima di `at`; nessun altro campo (`owner`). Un testo che contiene `|` dopo la pulizia non c'è: la pulizia lo toglie prima di calcolare l'id, su ogni client nello stesso modo.
- **MOTD-03 Ritmo.** Al massimo 3 voci al giorno e 10 all'ora per autore (`rate`): un client onesto ne scrive una per cambio.
- **MOTD-04 Voci false.** Un membro con un addon modificato può scrivere un testo che il gioco non ha mai mostrato. Non lo si può escludere offline (il gioco non dà lo storico); per questo (SPEC-10 Q58): la riga del MOTD di adesso è segnata *Current* quando il testo è quello che il gioco mostra; una voce che anche questo client ha visto ha *Seen here too* nel tooltip; un ufficiale **nasconde** una voce falsa con un record `X:` (NET-12, `authorAny`), che vale su ogni client e impedisce che la stessa voce torni (un client che riscrive lo stesso id lo vede già nascosto). Le voci nascoste restano visibili, attenuate, solo agli ufficiali.

### 4.5 Conservazione

Una voce si cancella **180 giorni** dopo `at`; la pagina mostra le 100 voci più recenti (SPEC-10 Q58). Un `X:` si cancella con la sua voce (il giorno è nell'id; *Show again* è lo stesso record con `del`, che resta fino ad allora). Nulla del MOTD entra nel backup.

### 4.6 La pagina *MOTD history*

Una `Widgets.DataTable` ordinabile ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27); di predefinito per data, decrescente): *Date* ("2026-11-12 21:04", o "between 2026-11-10 and 2026-11-12" con `after`), *Message* (il testo su una riga, intero nel tooltip), *Status* (*Current* in `accent-text` per il messaggio di adesso). Il tooltip della riga: chi lo ha registrato, *Seen here too*, le voci unite. La ricerca filtra il testo. Gli ufficiali, sulla riga scelta, *Hide entry* (con **Confirm**) o *Show again*. Una riga in fondo dice da quando parte lo storico ("History since 2026-11-28") e che Accord non sa chi ha scritto un messaggio.

Nessun avviso: il gioco mostra già il MOTD nuovo in chat.

## 5. I sondaggi (M14.4)

### 5.1 L'insieme `polls`

Un record per sondaggio, scritto dagli **ufficiali e dal Guild Master** (`Polls.WRITERS = "officers"`, un solo punto, SPEC-10 Q59), come gli obiettivi di gilda (NET-12 con `authorAny`: resta valido se l'autore perde il grado):

| Campo | Valori | Note |
|---|---|---|
| id | `Q:<n>` | `n` è l'ora della creazione in secondi (come `G:<n>` degli obiettivi, [SPEC-17 §7.1](SPEC-17-guild-economy.md#71-linsieme-goals)) |
| `q` | 1–120 byte | la domanda |
| `o` | da 2 a `Polls.MAX_OPTIONS` = 6 scelte, ognuna 1–40 byte, tutte diverse | l'ordine è quello scritto |
| `closes` | ora | da 1 ora a `Polls.MAX_DAYS` = 14 giorni dopo la creazione; 3 giorni di predefinito |
| `results` | `end` \| `live` | quando si vedono i totali per scelta (§5.4); `end` di predefinito |
| `created` | ora | |
| `state` | `open` \| `cancelled` | *chiuso* non si scrive: lo è dopo `closes` |

`maxBytes = 768` (confermato in M14.4: un sondaggio con 6 scelte di 40 byte e la domanda di 120 sta sotto). Due sondaggi aperti nello stesso secondo da questo client prendono il secondo libero dopo (`created` può precedere di qualche secondo la scrittura); due ufficiali che li aprono nello stesso secondo danno lo stesso id e ne resta uno, come per gli obiettivi. Al massimo `Polls.MAX_OPEN` = 5 sondaggi aperti per gilda (`Polls:Create` rifiuta oltre, `limit`). Forma sbagliata: `owner`; un mittente che non è ufficiale: `authority`. Dopo la creazione cambiano solo `closes` (solo più avanti, fino a 14 giorni dalla creazione, e solo prima della chiusura) e `state` (`open` → `cancelled`, mai indietro); `q`, `o`, `results` e `created` restano quelli (`locked`): una domanda sbagliata si annulla e se ne scrive una nuova. Due scritture della stessa `rev` seguono `Store.Compare`.

**Conservazione**: un sondaggio e le sue schede si cancellano **30 giorni** dopo `closes` (o dopo l'annullamento); la pagina mostra tra i chiusi quelli di quei 30 giorni.

### 5.2 Il voto, attraverso il notaio

Il voto segue il percorso del like ([SPEC-07 §2.2](SPEC-07-reputation-social.md#22-voti-e-libro-datalikeslua-m42)), con un messaggio suo, **`BALLOT`**, perché un notaio `v0.13` non lo scambi per un like:

1. **Coda del votante.** `Polls:Vote(pollId, option)` mette il voto nella coda di questo computer (`bulletin.pending`, comune ai personaggi dell'account) e nasconde *Vote* su tutti i personaggi dell'account. Ogni 15 s i voti in coda vanno in `WHISPER` (`BALLOT`, `k = "v"`, `p` = id del sondaggio, `o` = la scelta, `n` = numero casuale del voto) al notaio scelto da `Notary:Choose`, **tra i soli ufficiali che parlano M14** (il loro `HELLO` porta il campo `bt`, §9.2). Nessuno disponibile: il voto aspetta (*pending*). Un `BALLOT` vive 40 s e non si salva per l'accesso dopo (la coda sì). Un voto ancora in coda alla chiusura si toglie, e la riga lo dice ("The poll closed before an officer could count your vote").
2. **Controlli del notaio** (POLL-03): mittente nel roster; account noto (il suo record `accounts` con il token); sondaggio noto (altrimenti `unknown`, si riprova), aperto e non annullato secondo l'ora del notaio (`closed`); scelta tra quelle del sondaggio (`option`); nessuna scheda dello stesso account per quel sondaggio (`dup`, sotto); nessun personaggio fuori dall'account del votante che pubblichi lo stesso token (`conflict`, come i like); al massimo 20 voti al minuto per mittente (`rate`). Un ufficiale con un salt fa da notaio ai propri voti, senza messaggi. Il codice è quello dei like: `Notary:Choose` (con un filtro: solo i pari il cui `HELLO` porta `bt`, `Sync:Peers()` → `bulletin`), `Likes:AccountChars`, `Likes.TokensOf` e `Likes:TokenConflict`.
3. **Ricevuta.** Il notaio risponde in `WHISPER` con `BALLOT` `k = "r"` (`p`, `n`, `r` = esito). `ok` e `dup` segnano il sondaggio come votato da questo account (`bulletin.voted`); `closed`, `option` e `conflict` tolgono il voto dalla coda e lo dicono; `unknown`, `nosalt` e `rate` riprovano più tardi (le stesse attese dei like). Una ricevuta conta solo se viene da un ufficiale del proprio roster e porta il numero del voto. Con `dup` la scelta non è nota qui (ha votato un altro personaggio dell'account da un altro computer): la riga dice "Your account already voted, from another computer". **Senza ricevuta** entro 45 s il voto torna **una volta allo stesso notaio** (`Polls.SAME_NOTARY = 2`) prima di passare al successivo: il voto può essere arrivato e la ricevuta essersi persa, e un altro notaio non vedrebbe quella scheda prima della pubblicazione (punto 4) per dire `dup` (lo ha trovato la misura di §9.3).
4. **Pubblicazione.** Il notaio mette la scheda nel suo `Store` e la manda su `GUILD` come `REC` dell'insieme `ballots`, **raccolta con le altre e con un ritardo casuale di 60–300 s** (`publishDelay = { 60, 300 }` nella definizione di `Net/Store.lua`, che `Net/Sync.lua` rispetta per le scritture locali; il `time` lo mette `stamp`, §5.3; non subito: chi guarda i messaggi su `GUILD` non lega una scheda a chi è appena entrato nel gioco).

Il voto **non si cambia e non si ritira** (SPEC-10 Q59), come un like: il libro delle schede è solo aggiunte.

### 5.3 L'insieme `ballots`

| Campo | Valori | Note |
|---|---|---|
| id | `B:<n del sondaggio>:<a>` | `a` = le prime 16 cifre esadecimali di `HMAC-SHA256(salt, "poll:" .. pollId .. ":acct:" .. chiave dell'account)`; la chiave dell'account è il GUID più piccolo tra i personaggi dell'account provati dall'elenco reciproco (`Accounts:AccountKey`) |
| `poll` | id del sondaggio | |
| `o` | 1–6 | la scelta |
| `p` | 32 cifre esadecimali | `HMAC-SHA256(salt, "poll:" .. pollId .. ":tok:" .. token del votante)` |
| `t` | 16 cifre esadecimali | `HMAC-SHA256(salt, "poll:" .. pollId .. ":char:" .. GUID del personaggio che vota)` |

Il `time` del record è il `created` del sondaggio, non l'ora del voto (così nemmeno il record dice quando si è votato). `maxBytes = 256`. Autore = il notaio. Il salt è quello corrente dell'anello (SPEC-07 §2.1).

- **Pseudonimi per sondaggio.** `a`, `p` e `t` contengono l'id del sondaggio: le schede di uno stesso account in due sondaggi diversi non si legano tra loro, né con le voci dei like.
- **Doppio voto** (il criterio di M14.4, "a second vote from an alt is refused"). Il notaio confronta, con **ogni** salt dell'anello, la `a` dell'account, la `p` di ogni token dei personaggi del votante e la `t` di ognuno dei suoi personaggi con le schede di quel sondaggio che tiene: una che coincide è `dup`. Così un alt, un altro computer (un token nuovo) o un account a cui si è unito un personaggio dopo non votano due volte.
- **Due notai insieme.** Un main e un alt che votano nello stesso momento verso due notai diversi danno **lo stesso id** (la chiave dell'account è la stessa): ogni client tiene la scheda dell'autore con il GUID **maggiore** (stessa `rev` 1, stesso `time`), anche se l'altra è arrivata prima. È l'unica sostituzione ammessa nel libro, ed è diversa dai like (dove la prima voce non si sostituisce mai): serve perché i totali siano uguali su ogni client.

### 5.4 Regole di fiducia (POLL-01…POLL-06)

- **POLL-01 Sondaggi solo da ufficiali.** Come §5.1 (`authority`, `owner`, `locked`).
- **POLL-02 Schede solo da ufficiali.** Lo `Store` accetta una scheda solo da un ufficiale (NET-12; l'autore può non esserlo più, `authorAny`), solo con `rev` 1, con l'id che comincia con il numero del suo `poll` e `a` di 16 cifre, `p` di 32 e `t` di 16 cifre esadecimali (`owner`); a parte la regola dei due notai (§5.3), non sostituisce mai una scheda che ha (`immutable`).
- **POLL-03 Controlli del notaio**: quelli di §5.2. La chiusura la controlla **il notaio**, con la sua ora: chi riceve una scheda non la giudica dall'ora d'arrivo (un client offline la riceve giorni dopo e deve contare come gli altri).
- **POLL-04 Una scheda che arriva prima del suo sondaggio** aspetta (`wait`, al massimo 10 minuti e 200 record, non contata contro il mittente, come ORD-05). Una scheda con una scelta oltre quelle del sondaggio: `owner`. Le schede di un sondaggio annullato restano fino alla cancellazione ma non si contano.
- **POLL-05 I totali.** Per ogni scelta, il numero delle schede del sondaggio con quella `o`. Stessi record, stessi numeri: con il deposito che converge, **ogni client mostra gli stessi totali** (il criterio di uscita). Una scheda conta anche se il votante ha lasciato la gilda dopo (non si sa chi è).
- **POLL-06 Chi vede che cosa** (SPEC-10 Q59 e Q60): il **numero dei votanti** si vede sempre; i totali per scelta con `results = "end"` solo dopo `closes` (per tutti, ufficiali compresi); con `live` subito, ma solo da **5 schede** in su (con meno, un totale che cambia dice troppo su chi ha appena votato). **Nessuna vista** dice chi ha votato né che cosa: il votante vede la propria scelta, tenuta solo sul suo computer ("You voted: Saturday").

**Limiti noti** (scritti nella wiki, come per i like; SPEC-10 Q60): il notaio vede chi vota e che cosa nel momento in cui riceve il voto; un ufficiale che ha il salt, con un addon modificato, può ricalcolare la `a` di ogni account (le chiavi degli account sono GUID pubblici) e quindi sapere chi ha votato che cosa; un ufficiale con un addon modificato può inventare schede. Un membro senza il salt non lega nessuna scheda a nessuno. Due ufficiali con un salt corrente diverso nello stesso momento (l'anello non ancora allineato dopo un accesso) possono contare due volte un account che vota con due personaggi da due notai nello stesso istante, o un votante la cui ricevuta si è persa due volte e che passa a un secondo notaio: raro, e scritto qui. L'anello resta disallineato finché uno dei due ufficiali non rientra (il notaio chiede i salt dopo l'accesso, SPEC-07 §2.1).

### 5.5 Centro azioni e avvisi

- **Il fornitore `polls`** ([SPEC-13 §2.1](SPEC-13-action-center-notices.md#21-il-fornitore)), registrato da `Data/Polls.lua` con `feature = "bulletin"`: ogni sondaggio aperto che questo account non ha votato ("Vote: <domanda>", urgenza 1, con la chiusura); la riga apre la pagina *Polls* sul sondaggio e sparisce con il voto o alla chiusura.
- **Gli avvisi** del modulo `polls` (livello `normal`, interruttori `notify.polls.off.<tipo>`): `new` (un sondaggio nuovo, una volta), `results` (i totali di un sondaggio votato da questo account si vedono, una volta, alla chiusura). La prima volta tutto ciò che c'è già conta come visto.
- Il badge della scheda *Polls* conta i sondaggi aperti non votati.

### 5.6 La pagina *Polls*

Le chip *Open* e *Closed* (filtri, ui-style §9.11). Una `Widgets.DataTable` ordinabile: *Question*, *Closes* (o *Closed*, con la data), *Votes* (il numero dei votanti), *You* (*Voted*, *Pending*, *Not voted*; vuoto per i chiusi non votati). La riga scelta apre sotto la tabella il **dettaglio**:

- **Aperto, non votato**: le scelte come pulsanti radio e *Vote* (il pulsante pieno della pagina; chiede **Confirm**: "A vote cannot be changed"); il testo dice che il voto passa da un ufficiale e che nessuno vede chi ha votato che cosa.
- **Votato, o totali visibili**: per ogni scelta il testo, una `Widgets.ThinBar` (`accent` su `surface-3`; la scelta più votata in `ok` a sondaggio chiuso), il numero e la percentuale in mono; la propria scelta ha il segno *Your vote*. Totali non ancora visibili: "Results when the poll closes (in 2 days)" o "Results from 5 votes".
- **Ufficiali**: *New poll* (pulsante tonale nella barra degli strumenti; nella finestra il pulsante pieno è *Create poll*: domanda, da 2 a 6 scelte con *Add option*, *Closes after* segmentato 1, 3, 7 giorni o una data fino a 14, *Show results* segmentato *When it closes* / *Live*); sul sondaggio scelto *Extend* e *Cancel poll* (con **Confirm**). Se negli ultimi 7 giorni nessun altro ufficiale con M14 è stato sentito, la finestra lo dice: "Votes are counted by an officer with this version: until another one is online, only you can count them" (R27).

## 6. I kudos: un motivo con il like (M14.5)

### 6.1 Che cosa sono

Un **kudos** è un testo facoltativo di al massimo `Kudos.MAX` = 120 byte (una riga, senza a capo) che accompagna un **like nuovo**: "Thanks for the Onyxia run!". Lo riceve solo il destinatario; il like resta quello di SPEC-07 (anonimo, irrevocabile, un per account). Il destinatario lo vede **senza il nome** di chi lo manda, a meno che chi lo manda non scelga *Sign it with my name* (spento di predefinito). Il motivo **non viaggia mai su `GUILD`** né in un record (BUL-03; il criterio di M14.5).

Un motivo va solo con un like dato da M14 in poi (SPEC-10 Q61): un like già dato non ha più un pulsante, e un motivo senza like aprirebbe un canale di messaggi anonimi.

### 6.2 Il percorso, attraverso il notaio

Il motivo non va dal votante al destinatario **direttamente**: un whisper porta il nome del mittente, dato dal server, e un addon modificato del destinatario lo leggerebbe. Passa dal **notaio**, che il nome lo vede già quando riceve il like (SPEC-07, limiti noti), e arriva al destinatario con il nome del notaio come mittente.

1. **Con il like.** Con `bulletin` acceso la conferma del like (il secondo clic di SPEC-07 §2.3) diventa un **dialog** (ui-style §9: le conferme sono dialog), aperto dal pulsante *Like* della pagina Reputazione e della scheda del membro: "A like cannot be taken back", il campo *Add a reason (only <nome> will read it)*, l'interruttore *Sign it with my name* (spento) e *Like*, il pulsante pieno. Il motivo resta nella coda di questo computer (`bulletin.kudosOut[GUID del destinatario] = { r, s, n, at, e, next }`) con un numero casuale; la coda si scrive **prima** del like, perché un ufficiale con il salt registra il proprio like subito, senza messaggi (`Kudos:Give`). Un `Kudos.Clean` toglie `|`, i caratteri di controllo e gli spazi in più; oltre 120 byte il dialog lo dice e non dà il like.
2. **Dopo la ricevuta.** Quando il like ha la ricevuta `ok` (la voce del libro, `e`: `LIKE_RESULT` porta ora l'id della voce come terzo argomento), il client manda in `WHISPER` a un notaio che parla M14 `KUDOS` `k = "send"`: `e` = l'id della voce del like, `r` = il motivo, `s` = `true` se firmato, `n` = un numero casuale. Con `dup` (like già dato) il motivo si toglie e la conferma lo diceva già (il pulsante c'è solo se il like non è dato).
3. **Il notaio controlla** (KUD-02): la voce `e` è nel suo libro; con un salt dell'anello lo pseudonimo della voce è quello di un token del mittente, o il `tag` quello di un suo personaggio (il like è del mittente); il destinatario della voce ha un personaggio online con Accord che parla M14 (sentito di recente); al massimo 10 kudos all'ora per mittente (`rate`). Poi manda al personaggio online del destinatario `KUDOS` `k = "give"`: `e`, `r`, `n` (un numero suo), `l` (la voce del libro, così il destinatario la ha subito e la controlla come ogni record) e, solo se firmato, `s` = il nome del personaggio che ha votato (quello del roster, non scritto dal mittente: un `s` che non sia `true` è `bad`). Il notaio **non tiene nulla**: per 30 s, in memoria, solo i due numeri e i due nomi per girare la risposta; mai il motivo. Senza salt, o senza la voce `e` (non ancora arrivata), risponde `unknown`, e il mittente riprova dopo 60 s.
4. **Il destinatario** risponde `KUDOS` `k = "ack"` al notaio (`n`, `r` = `ok` \| `bad`), che risponde al mittente `KUDOS` `k = "r"` (`n`, `r` = `ok` \| `offline` \| `bad` \| `rate` \| `unknown`). `ok` e `bad` tolgono il motivo dalla coda (`bad` lo dice in chat); `offline` (nessun personaggio del destinatario online, o il destinatario non ha risposto entro 30 s) e `rate` riprovano dopo 15 minuti, con un notaio qualsiasi, per al massimo **14 giorni** dal like; poi il motivo si toglie e il client lo dice una volta ("Your note to Bob could not be delivered").

Un `KUDOS` vive 40 s e **non si salva** per l'accesso dopo, nemmeno se è ancora in coda all'uscita dal gioco (`Transport:SaveQueue` lo salta: il motivo non entra nelle variabili salvate del mittente né del notaio; la coda `kudosOut` del mittente sì, e riprova). Senza ufficiali che parlano M14 il motivo aspetta come un voto. Senza risposta del notaio entro 45 s quel notaio si salta per 5 minuti e il motivo riprova dopo 60 s.

### 6.3 Regole di fiducia (KUD-01…KUD-04)

- **KUD-01 Solo dal notaio.** Il destinatario accetta un `give` solo da un ufficiale del proprio roster; un membro che manda un `give` direttamente si ignora (e si conta in `/accord debug`).
- **KUD-02 Solo di chi ha dato il like.** Il notaio inoltra solo il motivo del votante della voce `e` (§6.2 punto 3); un membro non attacca un motivo al like di un altro.
- **KUD-03 Uno per like.** Il destinatario tiene **un** motivo per voce del libro: un `give` con un `e` che ha già si ignora; la voce `e` deve esistere nel suo `likes` (se non è ancora arrivata il motivo aspetta 10 minuti, poi si scarta) e avere come destinatario un personaggio del suo account. Così un client modificato non manda dieci motivi con un like.
- **KUD-04 Forma.** `r` da 1 a 120 byte dopo la pulizia, una riga; `s` solo un nome di personaggio del roster. Altrimenti `bad`.

**Limiti noti**: il notaio vede il motivo e chi lo manda mentre lo inoltra; un ufficiale con un addon modificato può tenerlo o inventarne uno (come può inventare un like). Il destinatario, con un addon modificato, legge il nome del notaio, non quello del votante.

### 6.4 I kudos ricevuti

`bulletin.kudos[e] = { r, s, day, at }`: al massimo 100 (i più vecchi escono), solo su questo computer, mai in un record né in un messaggio. Si cancellano uno per uno (*Delete*) o tutti. Un **avviso** `kudos.got` (livello `normal`, una volta per voce) dice "Someone left you a note with a like: <testo>" (o "Alice left you …" se firmato).

### 6.5 La pagina *Kudos*

Una `Widgets.DataTable` ordinabile dei kudos ricevuti: *Date*, *Note*, *From* (*Anonymous* in `text-3`, o il nome firmato nel colore di classe). Sopra, una riga: "Notes that came with your likes. Only you can see them; they are kept on this computer." Sulla riga scelta *Delete* (con **Confirm**). Senza kudos: lo stato vuoto con la spiegazione di come si danno (dal pulsante *Like* della scheda di un membro o della pagina Reputazione).

## 7. Accanto

- La **scheda del membro** (SPEC-05) non cambia, salvo il campo del motivo nella conferma del like (M14.5). Nessuna sezione dice i kudos di un altro né i suoi voti.
- La **pagina Reputazione** (like) ha lo stesso campo del motivo nella conferma.
- Il **Centro azioni** ha le righe dei sondaggi (§5.5); gli annunci hanno un avviso, non una riga.

## 8. *What I share*, aspetto, diagnostica, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), con `ShareModel.Add` e `def.feature = "bulletin"`:
  - **MOTD history** / *Storico del MOTD* (`motd`): *the whole guild*; "The guild messages this computer saw, with when it saw them.";
  - **Poll votes** / *Voti dei sondaggi* (`ballots`): *one officer (the notary)*; "Your choice goes to one officer, who publishes it without your name. Only you see what you voted.";
  - **Notes with likes** / *Motivi dei like*: *the person you like, through one officer*; "Signed only if you choose.";
  - **Notes you received** / *Kudos ricevuti*: *only on this computer*;
  - per gli scrittori, **Announcements** / *Annunci* (`news`): *the whole guild*; per gli ufficiali, **Polls** / *Sondaggi* (`polls`): *the whole guild*.
- **Aspetto**: tutto secondo [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). Le pagine sono schede della riga di Home e di Community (§9.11), senza un terzo livello: *Open* / *Closed* dei sondaggi sono chip-filtro; le scelte (*Expires after*, *Closes after*, *Show results*) sono selettori segmentati. Ogni elenco a colonne è una `Widgets.DataTable` ordinabile con la riga scelta in `secondary-container` (§9.9); gli annunci sono card con il menu *Sort by*. Al più **un pulsante pieno** per pagina o dialog (*New announcement*, *Post*, *Vote*, *Create poll*); le azioni ripetute sulle card e sulle righe sono pulsanti di testo o tonali; i badge *New* e *Updated* sono informativi (16 % della tinta `accent`), *Current* è testo `accent-text`; le barre dei totali sono `Widgets.ThinBar`; le conferme sono dialog. Le icone sono di Material Symbols (§9.10): `push_pin` per un annuncio fissato; i simboli degli stati vuoti (`campaign`, `history`, `how_to_vote`; per *Kudos* il cuore `heart` del like, già nell'atlante, al posto di `volunteer_activism`) si confermano nel passo di ogni pagina e si aggiungono all'atlante con `tools/make_icons.py` (un'icona nuova vuole il riavvio del gioco, non solo `/reload`). `Tests/test_ui_m3.lua` apre le pagine nuove.
- **`/accord debug`**: per `news`, `motd`, `polls` e `ballots` il numero di record e i rifiuti per motivo; per il MOTD l'ultima lettura (ora, non il testo) e quante voci questo client ha scritto e quante ne ha evitate perché già arrivate; per i voti e i kudos quanti in coda, quanti notai che parlano M14 sono sentiti, gli esiti delle ricevute per tipo; i `give` ignorati (KUD-01). Mai nomi, GUID, testi, scelte o pseudonimi (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, solo con `bulletin` acceso): M14.2 quattro annunci (uno fissato, uno nuovo, uno che scade domani); M14.3 cinque voci del MOTD (una "between", una nascosta per un ufficiale); M14.4 tre sondaggi (uno aperto e non votato, uno aperto con i totali dal vivo, uno chiuso con i risultati); M14.5 tre kudos ricevuti (uno firmato). Nella demo nulla si manda e nessun voto va a un notaio.
- **Backup** (M7.5): solo i kudos ricevuti (§2.4), in `guilds[chiave].kudos` (un elenco di `{ e, r, s, day, at }`), con la loro regola di forma nella validazione di SPEC-11 §4.4. Un backup **con** kudos è del formato **2** (un addon più vecchio lo rifiuta con "newer" invece di dire "unusable"); senza kudos resta del formato 1, che le versioni di prima leggono. Un import aggiunge i kudos che mancano e non cambia quelli che ci sono.

## 9. Traffico

### 9.1 Stima

Per la gilda di 50 client di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Parte | Dove viaggia | Stima |
|---|---|---|
| Stato *letto*, scelta del proprio voto, kudos ricevuti, code | da nessuna parte | 0 |
| `news` | `GUILD`, riepilogo `bt` | un annuncio da 150 a 700 B sul filo; qualche annuncio alla settimana con le modifiche: meno di **1 B/min** per client |
| `motd` | `GUILD`, riepilogo `bt` | una voce circa 150–350 B, una per cambio (al più 2–3 se le attese si incrociano); qualche cambio alla settimana: trascurabile |
| `polls` | `GUILD`, riepilogo `bt` | un sondaggio circa 400 B; qualche sondaggio al mese: trascurabile |
| `ballots` | `GUILD`, riepilogo `bt` | una scheda circa 140 B sul filo, raccolte dal notaio in un `REC`; 40 votanti = circa 6 KB in tutto per sondaggio, sparsi nei giorni: meno di **1 B/min** |
| `BALLOT`, `KUDOS` | `WHISPER` | un voto e la ricevuta circa 80 B; un kudos 4 messaggi da circa 100–200 B; una volta per voto o per like |
| Riepilogo `bt` | `HELLO`, `BHELLO`, `DIGEST` | 11 byte per autore che ha record di M14 (gli scrittori, chi ha registrato un MOTD, i notai), solo da chi ha `bulletin` acceso |

**Il primo scambio.** Il giorno in cui si accende `bulletin` nessun record di M14 esiste, salvo la prima voce del MOTD (§4.3, punto 3): nascono dai clic, sparsi nei giorni dopo. M14 **non si somma** ai primi scambi di M10–M13 e il limite **non sale** (BUL-06): a gilda allineata la media al massimo **450 B/min** e il client più carico **2 KB/min**; per il primo scambio restano i tetti accettati con SPEC-10 Q26 e Q39 ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)).

### 9.2 Il riepilogo `bt`

Gli insiemi `news`, `motd`, `polls` e `ballots` non esistono per nessun client già rilasciato (fino alla `v0.13.0`): per la regola di SPEC-02 §4 ("un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente") hanno un **tipo di riepilogo loro**, uno solo per i quattro (`summary = "bulletin"` nelle definizioni di `Net/Store.lua`; chiave di `"~" .. GUID`, `Sync.BulletinName`), in `bt` del `HELLO` e del `DIGEST` e in `btb` del `BHELLO` (1 blocco, `Sync.BT_BLOCKS = 1`). **Mai** il `summary = "extra"` del censimento, né `econ`: un client `v0.13.0` calcola `c` con il solo censimento ed `ec` con i soli insiemi di M13, e un riepilogo con dentro gli insiemi di M14 non sarebbe mai uguale al suo (gli errori corretti con i riepiloghi del catalogo e dei mentori, SPEC-02 §4). Si manda solo con `bulletin` acceso (anche vuoto, così chi conosce gli insiemi si distingue da chi no, ed è il segno che un ufficiale può fare da notaio ai sondaggi, §5.2); invio, richiesta e ritrasmissione sono quelli di §4.2 e §4.3 di SPEC-02, come per `ec`. I quattro insiemi nascono insieme in `v0.14.0` e si accendono insieme: il tipo nasce con M14.2 (il primo insieme) e gli altri vi entrano ai loro passi.

**Il `BHELLO` è pieno.** In M13.2 un `BHELLO` di 1000 autori con i riepiloghi di allora misurava **509 B** sul limite di **512 B** di [SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi), e quel test non contava ancora `mnb` dei mentori. `btb` aggiunge 3 byte e il suo nome. M14.2 rifà la misura con **tutti** i riepiloghi (`b`, `cb`, `hbb`, `rcb`, `ecb`, `mnb`, `btb`, `Tests/test_news.lua`). Se supera 512 B, si applica la proposta di SPEC-10 Q62: il limite passa a **640 B**, sempre **3 pezzi** di AceComm (un `BHELLO` di 3 pezzi ne porta circa 730), con la nota in SPEC-11 §6.5 e il rischio R25; nessun riepilogo esistente cambia forma, perché un client `v0.13` deve continuare a confrontarli.

**Misura di M14.2** (`Tests/test_news.lua`, 1000 autori, tutti i riepiloghi con `mnb` e `btb`): **537 B**, oltre 512. Vale quindi Q62: il limite del `BHELLO` è **640 B**, sempre 3 pezzi.

### 9.3 Misure

Ogni passo che scrive un insieme lo misura nel simulatore (`Tests/test_sync_sim.lua`, lo scenario di M10.8: 50 client, 45 minuti, accessi e uscite), con un carico più alto del reale: M14.2 un annuncio nuovo o modificato ogni 5 minuti con il testo al massimo; M14.3 un cambio del MOTD ogni 10 minuti visto da tutti i client online (la misura dice anche quante voci si scrivono per cambio: l'obiettivo è una); M14.4 due sondaggi e 40 voti attraverso i notai. Il test fa rispettare i limiti di sopra e controlla che un client senza `bulletin` (o una `v0.13.0` finta) non riceva né mandi nulla di M14 oltre ai `REC` su `GUILD`, che ignora, e che i suoi riepiloghi `c`, `ec` e `mn` restino uguali a quelli di un client nuovo.

**Misura di M14.4** (`Tests/test_polls.lua`, 44 client con 2 ufficiali, perdita dell'1 %, due sondaggi e 40 voti, uno ogni 15 s, attraverso i notai, 25 minuti): media **157 B/min** per client, il più carico (un notaio) **1716 B/min**; ogni client conta 20 e 20 votanti con gli stessi totali.

**Misura di M14.3** (`Tests/test_motd_history.lua`, 50 client, 45 minuti, un cambio ogni 10 minuti con il testo di circa 240 byte): **una voce per cambio** (5 cambi, 5 voci; a volte due client scrivono prima di ricevere la voce dell'altro, con lo stesso id, e se ne tiene una); media 230 B/min per client (205 senza i cambi), il più carico 821 B/min.

## 10. Che cosa resta fuori

- **Nessun MOTD scritto da Accord** (BUL-01) e nessuna pubblicazione di un annuncio nella chat della gilda: chi vuole lo copia a mano.
- **Nessun sondaggio a più scelte, pesato o con voto modificabile** in M14 (SPEC-10 Q59); nessun sondaggio dei membri.
- **Nessuna risposta ai kudos** e nessun elenco dei kudos dati: un messaggio anonimo con risposta sarebbe una chat anonima.
- **Nessun commento sotto gli annunci** (la chat della gilda c'è già).

## 11. Test per passo

| Passo | File | Casi |
|---|---|---|
| M14.2 | `Tests/test_news.lua` | solo gli scrittori pubblicano, anche contro un client falsificato, un grado scelto e uno rinominato (criterio); un annuncio scaduto sparisce da solo su ogni client (criterio); un ritirato non torna; la rimozione di un ufficiale, anche prima dell'annuncio; i fissati al massimo 3; nuovo, letto, aggiornato; l'avviso una volta; forma, ritmo, limiti; il riepilogo `bt` nasce, un client `v0.13` finto vede `c` ed `ec` uguali a prima e non riceve nulla; il `BHELLO` di 1000 autori con tutti i riepiloghi (§9.2); traffico; interruttore spento |
| M14.3 | `Tests/test_motd_history.lua` | due client che vedono lo stesso cambio tengono una voce (criterio), anche con le scritture incrociate; chi arriva dopo vede le voci vecchie; il cambio scoperto all'accesso con "between"; un MOTD tolto; un testo con `|`; voci consecutive uguali in una riga; una voce falsa nascosta da un ufficiale e non riscritta; ritmo; `GuildSetMOTD` mai chiamata (BUL-01); conservazione e massimo; traffico (quante voci per cambio); interruttore spento |
| M14.4 | `Tests/test_polls.lua` | un ufficiale apre un sondaggio, un membro no (`authority`); un secondo voto di un alt si rifiuta (`dup`, criterio), anche con un token nuovo e da un personaggio unito dopo; main e alt insieme verso due notai: una scheda sola su ogni client; i totali uguali su ogni client, anche per uno che arriva giorni dopo (criterio); nessuna vista né record con il nome o il GUID del votante (criterio); `results` `end` e `live` con la soglia di 5; un voto dopo la chiusura (`closed`); un notaio `v0.13` non riceve mai un `BALLOT`; la coda senza ufficiali e la chiusura con il voto in coda; scheda prima del sondaggio (`wait`); contenuto bloccato; il fornitore del Centro azioni e gli avvisi; traffico; interruttore spento |
| M14.5 | `Tests/test_kudos.lua` | il motivo non viaggia mai su `GUILD` né in un record (criterio: si guardano tutti i messaggi del simulatore); arriva dal notaio senza il nome, con il nome solo se firmato (criterio); un `give` mandato da un membro si ignora; un motivo per un like di un altro si rifiuta; uno per like; destinatario offline, nuovo tentativo e i 14 giorni; con `dup` nessun motivo parte; i kudos ricevuti solo su questo computer e nel backup; interruttore spento |

## 12. Cosa resta da verificare nel client

Nella prova di M14.6 (`docs/checklists/M14.md`):

- il criterio di uscita: un ufficiale apre un sondaggio; un main e il suo alt provano a votare e il secondo voto si rifiuta; due altri client mostrano gli stessi totali dopo la chiusura;
- il MOTD: `C_GuildInfo.GetMOTD` e `GetGuildRosterMOTD` su Forever, se `GUILD_MOTD` arriva all'accesso e a tutti i membri online, quanto è lungo al massimo un MOTD del gioco, se il testo porta codici di colore o collegamenti (SPEC-10 R26);
- che uno stesso cambio visto da due client dia una voce sola, e un cambio fatto mentre un client era offline compaia con "between" al suo accesso;
- i voti e i kudos in whisper tra due computer con un `/reload` in mezzo, con il notaio su un terzo; un kudos firmato e uno no; il destinatario offline e il nuovo tentativo;
- la riga di Home e di Community con quattro pagine nel pannello stretto della finestra Gilda (*Altro*);
- l'aspetto delle quattro pagine e delle loro finestre nei tre temi.
