# SPEC-19: Comunità

Specifica della milestone M15 ([roadmap](../roadmap/M15-community.md)): le funzioni **facoltative** della comunità. Sono gli **avvistamenti dei rari** (solo il nome della zona e l'ora, mai coordinate), la **storia della gilda** (una voce per traguardo, dagli eventi del gioco e dagli ufficiali), il **bingo** settimanale e le **taglie** (solo riconoscimento, nessuna posta in gioco), i **quiz** con le risposte in whisper, il **Secret Santa** (solo chi regala sa a chi; l'estrazione non si ripete) e le **build di gilda** (build dei talenti per classe, spec e contesto, scritte dagli ufficiali, copiate come un codice di Accord; proprietario, 2026-11-28). Ogni sezione dice il passo che la realizza (M15.2–M15.7; M15.8 è la prova e il rilascio `v0.15.0`). Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q66–Q75), con una proposta che il codice applica finché il proprietario non risponde. La decisione di architettura è [ADR 0030](../adr/0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md).

**Criterio di uscita** (M15.8, nel gioco): un avvistamento di un raro arriva solo ai membri che lo hanno scelto; una scheda del bingo settimanale si spunta da sola dagli eventi del gioco; un membro copia la build da raid di un ufficiale per la sua classe, e il codice riletto da Accord dà gli stessi talenti.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore dei record sono ore del server in secondi (`Compat.ServerTime()`); un **giorno** è il giorno UTC scritto `AAAAMMGG`, come in [SPEC-12](SPEC-12-officer-tools.md); una **settimana** comincia il lunedì alle 00:00 UTC e si scrive `AAAAWww` (la settimana ISO, `2026W48`). Le lunghezze sono in **byte** UTF-8. Ogni testo scritto da un giocatore passa dalla pulizia di [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md) (niente `|` né caratteri di controllo); gli a capo valgono solo dove lo dice la sezione.

## 1. Principi

Valgono le regole di fiducia di [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md), quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)) e le regole dell'economia sull'oro e sugli oggetti ([SPEC-17](SPEC-17-guild-economy.md), ECO-01). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| COM-01 | **La gilda sceglie** | ogni funzione ha un interruttore della **gilda** (scelto dagli ufficiali). Il **giocatore** sceglie solo ciò che manda per scelta: gli avvistamenti dei rari (entrare e mandare senza chiedere) e la condivisione del bingo; al Secret Santa si partecipa solo con *Join* (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md), §2.2) |
| COM-02 | **Nessuna posizione oltre la zona** | un avvistamento porta il nome della zona e l'ora, mai coordinate, sottozona, id della mappa o direzione; nessuna funzione di M15 manda la posizione di un giocatore |
| COM-03 | **Nessuna posta in gioco** | il bingo, le taglie e i quiz danno solo **riconoscimento** (un nome in un elenco); nessun record ha un campo per oro, oggetti o premi; Accord non sposta mai oro né oggetti (ECO-01: il test sostituisce le chiamate che li spostano con funzioni che fanno fallire il test se chiamate) |
| COM-04 | **Il segreto resta di chi lo deve avere** | la risposta di un quiz va solo a chi lo conduce; nel Secret Santa solo chi regala sa a chi regala, e l'estrazione si fa una volta (§7) |
| COM-05 | **Accord non tocca i talenti** | una build si mostra e se ne copia il codice; Accord non sceglie, non compra, non salva e non carica mai un talento (§8.6) |
| COM-06 | **Nessun sito collegato** | come in M17: il codice di una build si copia, l'indirizzo di un sito non si mostra mai nelle viste; l'indirizzo della fonte dei dati sta solo nei crediti (§8.4) |
| COM-07 | **Ogni insieme ha il suo riepilogo** | ogni insieme nuovo ha un **tipo di riepilogo suo** (§10.2), così un client che non lo conosce, o che lo ha spento, confronta gli stessi riepiloghi degli altri; mai il `summary = "extra"` del censimento |
| COM-08 | **Il traffico condiviso non sale** | M15 aggiunge insiemi piccoli scritti da clic o da eventi rari e qualche whisper (§10); il limite di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) resta quello di oggi |
| COM-09 | **Nessun altro addon** | Accord non dà per scontato nessun altro addon, salvo gli addon del loot che gli ufficiali scelgono ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)); per gli altri prende solo spunto e scrive codice suo: non li chiama, non legge né manda i loro messaggi, non prende il loro codice, i loro dati né i loro formati (OneForAll è solo un'ispirazione) e non chiede mai di installarne uno (proprietario, 2026-11-28; SPEC-10 Q76). Nessuna funzione di M15 usa un altro addon |

## 2. Moduli, interruttori, dati locali

### 2.1 L'interruttore `community`

Tutto M15 è dietro un interruttore nuovo, **`community`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **acceso** da M15.8 (spento nei passi M15.2–M15.7). Il nome è quello della destinazione **Community** (ui-style §9.11), ma l'interruttore copre solo le funzioni di M15: il manuale (M11), i sondaggi e i kudos (M14) restano dietro i loro interruttori. M15.1 lo scrive qui e non cambia codice; lo aggiunge M15.2, con la riga del commento in testa a `Core/Features.lua`.

Spento: non si vede nulla di M15 (né le pagine di §2.4, né le righe del Centro azioni, degli avvisi e di *What I share*); i comandi `/accord rares`, `/accord legacy`, `/accord bingo`, `/accord quiz`, `/accord santa` e `/accord builds` rispondono come comandi sconosciuti; gli insiemi `community`, `legacy`, `bingo`, `quiz`, `santa` e `builds` non si scrivono, non si accettano e non si mandano (`feature = "community"` nella definizione di `Net/Store.lua`); i loro riepiloghi non si mandano (§10.2); i messaggi `RARE`, `QUIZ` e `SANTA` non si mandano e quelli che arrivano si ignorano.

`community` **non** accende altri interruttori (nessuna voce in `Features.IMPLIES` né in `Features.REQUIRES`): le righe del Centro azioni e gli avvisi vogliono anche `actions`. I moduli chiedono `Features.On("community")` quando agiscono, mai una volta sola al caricamento; per ogni funzione chiedono poi `Community.On(feature)` (§2.2). I test lo accendono e lo spengono (`Tests/test_features.lua` e i test di ogni passo, §12).

### 2.2 Gli interruttori della gilda e del giocatore

**Della gilda.** Gli ufficiali e il Guild Master accendono e spengono ogni funzione per tutta la gilda con il record **`G`** dell'insieme `community` (NET-12, `authorAny`: resta valido se l'autore perde il grado). La scelta sta in un insieme nuovo e **non** in `guildcfg`: un client `v0.14` rifiuta un record di `guildcfg` con un id che non conosce (motivo `owner`, [SPEC-03 §8](SPEC-03-data-model.md#8-impostazioni-della-gilda-guildcfg)) e lo conterebbe contro l'ufficiale (come in [SPEC-18 §3.2](SPEC-18-board-polls-kudos.md#32-chi-scrive)).

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Interruttori della gilda | `G` | `off` = elenco delle funzioni spente, tra `rares`, `legacy`, `bingo`, `quiz`, `santa`, `builds` (assente o vuoto: tutte accese) | ufficiali e Guild Master | 256 |

Un nome che il client non conosce si ignora (un client più vecchio non rifiuta il record per una funzione nuova). Senza record tutte le funzioni sono accese (SPEC-10 Q66). La scelta è in fondo alla pagina *Community settings* delle Impostazioni, solo per gli ufficiali.

**Del giocatore.** Dal 2026-11-30 (proprietario, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)) nessuna funzione ha un interruttore del giocatore: restano le sue scelte su ciò che manda, nelle Impostazioni (*Community*), per account (`GuildKey:Data().community.me`):

| Scelta | Predefinito | Senza vuol dire |
|---|---|---|
| `rares` | **spenta** (si sceglie di entrare: *Share and receive rare sightings*) | non si manda e non si riceve nessun avvistamento; il `HELLO` non porta `rs` (§3.3) |
| `raresAuto` | **spenta** | Accord chiede prima di mandare |
| `bingoShare` | **spenta** finché il giocatore non risponde alla domanda che la pagina *Bingo* fa la prima volta | la scheda si spunta solo sul computer |

`legacy`, `bingo`, `quiz`, `santa` e `builds` sono sempre accese per il membro finché la gilda le tiene accese; un `false` salvato da una versione precedente si ignora (resta nel file). Al Secret Santa si partecipa solo con *Join* (§7.3).

**Uscire da un insieme.** Una funzione spenta dalla gilda (o, per gli avvistamenti, non scelta dal giocatore) **esce dalla sincronizzazione** del suo insieme: il client non manda il campo del suo riepilogo (§10.2), ignora i `REC` di quell'insieme senza contarli e non scrive. I record che ha restano fino alla loro scadenza e tornano a confrontarsi quando la funzione si riaccende. È per questo che ogni insieme ha un riepilogo suo (COM-07): con un riepilogo comune, un client che spegne il bingo calcolerebbe un riepilogo diverso da tutti gli altri e i pari gli rimanderebbero i record a ogni `HELLO`. L'insieme `community` non esce mai finché `community` è acceso: porta gli interruttori della gilda. Unica eccezione: un client che conduce un quiz resta nel suo insieme finché la partita non è finita.

`Community.On(feature)` è l'unico punto che decide (codice, gilda e, per gli avvistamenti, giocatore), per l'interfaccia, per la scrittura e per la sincronizzazione.

### 2.3 File nuovi

| File | Contenuto | Passo |
|---|---|---|
| `Data/Community.lua` | l'insieme `community` (record `G`), `Community.On`, gli interruttori del giocatore | M15.2 |
| `UI/CommunitySettings.lua` | la pagina *Community* delle Impostazioni: gli interruttori del giocatore delle funzioni già fatte e, per gli ufficiali, quelli della gilda | M15.2 |
| `Data/Rares.lua` | il riconoscimento di un raro, il messaggio `RARE`, gli avvistamenti ricevuti (§3) | M15.2 |
| `UI/Rares.lua` | la pagina *Sightings* | M15.2 |
| `Data/Legacy.lua` | l'insieme `legacy`, le voci automatiche e degli ufficiali (§4) | M15.3 |
| `UI/Legacy.lua` | la pagina *Legacy* e la finestra *New entry* | M15.3 |
| `Data/Bingo.lua`, `Data/BingoGoals.lua` | l'insieme `bingo` (schede, avanzamento, taglie), gli obiettivi e gli eventi che li spuntano (§5) | M15.4 |
| `UI/Bingo.lua` | la pagina *Bingo* (scheda e taglie) | M15.4 |
| `Data/Quiz.lua` | l'insieme `quiz`, il messaggio `QUIZ`, i mazzi di domande locali (§6) | M15.5 |
| `Data/Santa.lua` | l'insieme `santa`, il messaggio `SANTA`, l'estrazione (§7) | M15.5 |
| `UI/Quiz.lua`, `UI/Santa.lua` | le pagine *Quiz* e *Secret Santa* | M15.5 |
| `Data/TalentShape.lua` | la forma degli alberi: dal client, altrimenti dalla tabella (§8.4) | M15.6 |
| `Data/TalentTrees.lua` | la tabella della forma degli alberi che il client non dà, generata (§8.4), con `Data/TalentTrees-LICENSE.txt`; **non distribuita** in M15.6 (§8.4) | M15.6 |
| `Data/TalentCode.lua` | lettura e scrittura del codice di Accord (§8.3) | M15.6 |
| `Data/Builds.lua` | l'insieme `builds` (§8.1) | M15.6 |
| `UI/Builds.lua`, `UI/TalentTree.lua` | la pagina *Builds*, la finestra *New build*, l'albero disegnato in sola lettura (§8.7) | M15.7 |
| `tools/make_talent_trees.py` | genera `Data/TalentTrees.lua` da una copia locale di una fonte aperta (§8.4) | M15.6 |
| `Tests/mock/88_traits.lua` | `C_Traits` e `C_ClassTalents` finti, in sola lettura; le funzioni di §8.6 fanno fallire il test | M15.6 |

### 2.4 Le viste

Registrate come le altre (`Shell:RegisterView`), nella destinazione **Community** della mappa di [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), che la prevede già per M15. Nessuna icona nuova nella barra.

| Vista (`Config.VIEWS`) | Pagina | Comando | Si vede |
|---|---|---|---|
| `builds` | *Builds* / *Build*, dopo il Manuale | `/accord builds` | con `builds` acceso e `buildkit` spento (con `buildkit` acceso va nella destinazione Build, [SPEC-24 §2](SPEC-24-builds.md#2-la-destinazione-linterruttore-i-file)) |
| `legacy` | *Legacy* / *Storia*, dopo *Kudos* | `/accord legacy` | con `legacy` acceso |
| `bingo` | *Bingo*, dopo *Legacy* | `/accord bingo` | con `bingo` acceso |
| `quiz` | *Quiz*, dopo *Bingo* | `/accord quiz` | con `quiz` acceso |
| `santa` | *Secret Santa*, dopo *Quiz* | `/accord santa` | con `santa` acceso e un evento aperto, o per gli ufficiali |
| `rares` | *Sightings* / *Avvistamenti*, in fondo | `/accord rares` | con `rares` acceso per il giocatore |

Community arriva a nove pagine: quelle che non stanno nel pannello stretto della finestra Gilda vanno dietro *Altro*, come oggi; le pagine delle funzioni spente non si vedono (SPEC-10 Q74).

### 2.5 Eventi del Bus

`COMMUNITY_CHANGED()` (interruttori della gilda o del giocatore), `RARE_SEEN(id)`, `LEGACY_CHANGED(id)`, `BINGO_CHANGED(week)`, `BOUNTY_CHANGED(id)`, `QUIZ_QUESTION(runId, i)`, `QUIZ_CHANGED(runId)`, `SANTA_CHANGED(eventId)`, `BUILDS_CHANGED(id)`. Si aggiungono all'intestazione di `Core/Bus.lua`.

### 2.6 Dati locali

Nessuna migrazione di schema: le chiavi nuove si aggiungono dove mancano, al primo uso.

| Chiave | Contenuto | Sezione |
|---|---|---|
| `GuildKey:Data().community` | `{ me, rares, bingo, quiz, santa, notified }`: gli interruttori del giocatore; gli avvistamenti ricevuti (solo in memoria, §3.4: qui solo le ultime ore di chi li ha mandati, per il ritmo); l'avanzamento delle schede per personaggio (`bingo[week][GUID]`, 5 settimane) e `bingoAsked` (la domanda sulla condivisione ha avuto risposta; l'interruttore è `me.bingoShare`); i mazzi di domande di chi conduce (`quiz.decks`; le risposte in corso solo in memoria, §6.3); il Secret Santa (`santa`, §7.4): `keys` (la chiave di chi si iscrive), `sent` (se l'organizzatore l'ha ricevuta), `secret` e `got` (il segreto e le chiavi ricevute, solo sul computer dell'organizzatore e solo fino all'estrazione), `marked` (*Mark as sent*), `told` (gli avvisi già dati); il libro degli avvisi | §3–§7 |

`GuildKey:Data()` è comune ai personaggi dell'account sullo stesso computer. *Cancella i dati della gilda* (M6.1) toglie `community`. Il **backup personale** (M7.5, [SPEC-11 §4.2](SPEC-11-data-trust.md#42-contenuto)) prende solo i **mazzi dei quiz** (che nessun altro computer ha) e la **chiave del Secret Santa** di un evento non chiuso (senza, chi regala perde il destinatario quando cambia computer), in `guilds[chiave].community = { decks, santa }`; il resto torna dalla sincronizzazione o si rifà. **Mai** il segreto dell'organizzatore né le chiavi che ha ricevuto: un organizzatore che cambia computer prima dell'estrazione non può estrarre (§7.4) e annulla l'evento.

## 3. Gli avvistamenti dei rari (M15.2)

### 3.1 Che cosa è un avvistamento

Un personaggio vede un **raro** (`UnitClassification` = `rare`, `rareelite` o `worldboss`) come bersaglio o con la sua barra del nome (`PLAYER_TARGET_CHANGED`, `NAME_PLATE_UNIT_ADDED`), **fuori da istanze e campi di battaglia** (`IsInInstance`). Un **élite** normale (`elite`) si condivide solo a mano: `/accord rares share` con il bersaglio, o *Share my target* nella pagina (gli élite sono troppi per farlo da soli, SPEC-10 Q67). **[verificare]** in M15.8: che `UnitClassification` e `UnitGUID` di un PNG non siano valori segreti su Forever (`issecretvalue`, R30).

L'avvistamento contiene **solo**:

| Campo | Valori | Note |
|---|---|---|
| `u` | numero | l'id del PNG, dal suo GUID (`Creature-0-…-<id>-…`); serve a unire due avvistamenti dello stesso raro; `0` se il client nasconde il GUID (R30): allora si uniscono per nome e zona |
| `n` | 1–40 byte | il nome del PNG come lo dà il gioco |
| `c` | `rare` \| `rareelite` \| `worldboss` \| `elite` | |
| `z` | 1–40 byte | il nome della **zona**, `GetRealZoneText()`; mai `GetSubZoneText`, coordinate, id della mappa o direzione (COM-02) |
| `s` | `alive` \| `dead` | se era già morto (`UnitIsDead`) |
| `at` | ora | quando è stato visto |

Il criterio di M15.2 ("no position beyond the zone name is ever sent") lo prova `Tests/test_rares.lua` guardando ogni messaggio del simulatore: nessun campo oltre questi, nessun numero che non sia `u` o `at`, mai la sottozona; e le chiamate che dicono dove si è fanno fallire il test se usate.

### 3.2 Chiedere prima di condividere

Di predefinito Accord **chiede**: quando riconosce un raro, un avviso del modulo `rares` (livello `normal`, chiave `<u>|<zona>@<ora>`, così un raro rivisto dopo 15 minuti è un avviso nuovo) dice "Rare: <nome> in <zona>" con il pulsante *Share* (valido 2 minuti) sul riquadro, che resta 20 secondi; lo stesso pulsante sta sulla pagina, e `/accord rares share` fa lo stesso. Un raro visto morto mentre aspetta parte come `dead`. Se intanto lo manda un altro, non si chiede più. Nelle Impostazioni *Share rares without asking* (spento) lo manda subito. Lo stesso raro (stesso `u` e stessa zona) non si chiede né si manda più di una volta ogni 15 minuti, nemmeno se lo ha mandato un altro (§3.4).

### 3.3 A chi va: solo a chi lo ha scelto

Un avvistamento **non va mai su `GUILD`**: un messaggio su `GUILD` arriva a ogni client della gilda, anche a chi non ha scelto, e un addon modificato lo leggerebbe. Va in **`WHISPER`** (messaggio `RARE`) ai membri online che lo hanno scelto:

1. Chi ha `rares` acceso lo dice nel proprio `HELLO` o `BHELLO` e nella risposta di presenza a chi è appena entrato ([SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione)) con il campo **`rs = 1`** (un client `v0.14` lo ignora); un messaggio di quelli senza il campo toglie il pari. Chi sceglie di entrare a metà sessione è conosciuto dagli altri al suo `HELLO` successivo (al più 20 minuti). Il mittente tiene in memoria i pari sentiti con `rs` nelle ultime 2 ore e ancora online nel roster.
2. Il mittente manda il `RARE` ai più recenti fino a `Rares.FANOUT` = **25** destinatari (SPEC-10 Q67); in una gilda con più membri che hanno scelto, gli altri non lo ricevono da lui. Un destinatario che riceve un avvistamento **non lo rimanda**: un rimando porterebbe il messaggio a chi il mittente non ha scelto.
3. Il `RARE` vive 60 s, priorità `BULK`, non si salva per l'accesso dopo. Rispetta il silenzio durante i boss ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silenzio-durante-i-boss)).

### 3.4 Regole di fiducia (RARE-01…RARE-04)

- **RARE-01 Solo tra chi ha scelto.** Un `RARE` si accetta solo con `rares` acceso per il giocatore e per la gilda, da un mittente del proprio roster. Con `rares` spento il messaggio si scarta senza mostrarlo né salvarlo (e si conta in `/accord debug`).
- **RARE-02 Forma.** Solo i campi di §3.1, nei loro limiti; `at` non più di 10 minuti prima dell'ora di chi riceve e non dopo di più di 60 s; altrimenti si scarta.
- **RARE-03 Ritmo.** Al massimo un avvistamento ogni 2 minuti e 6 all'ora per mittente (in uscita il client non li supera, e le ore degli invii restano salvate così un `/reload` non azzera il conto; in entrata gli altri si scartano, con 60 s di tolleranza perché un `RARE` può aspettare in coda quanto la sua vita).
- **RARE-04 Uniti.** Due avvistamenti con lo stesso `u` e la stessa `z` nei 15 minuti sono **una riga**, con il primo che lo ha visto e "also seen by Bob"; un `dead` dopo un `alive` cambia lo stato della riga.

Gli avvistamenti ricevuti stanno **solo in memoria** per 2 ore (non nelle variabili salvate, non nel backup, mai ritrasmessi, e un `RARE` in coda non va nella coda salvata): un raro di ieri non serve a nessuno, e un elenco salvato direbbe dove era un giocatore. Anche i loro avvisi non si salvano: il modulo `rares` li dichiara della sessione (`session`, [SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-moduli-tipi-e-interruttori)), e la cronologia li toglie al logout e dopo 2 ore. Un giocatore che spegne la funzione li perde subito.

### 3.5 La pagina *Sightings*

Una `Widgets.DataTable` ordinabile ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27); di predefinito per ora, decrescente): *Rare* (il nome, con l'icona della classificazione), *Zone*, *Seen* ("4 min ago"), *By* (nel colore di classe), *State* (*Alive*, *Dead* in `text-3`). Sopra, *Share my target* (tonale) e l'interruttore *Share and receive rare sightings*. Un avviso `rares.seen` (livello `normal`, rispetta le ore di quiete) per ogni riga nuova, spegnibile (`notify.rares.off.seen`). Spento per il giocatore: la pagina non si vede, e le Impostazioni dicono che cosa si manda e a chi. Nessun fornitore del Centro azioni.

## 4. La storia della gilda (M15.3)

### 4.1 L'insieme `legacy`

Una cronologia dei **primati** e dei **traguardi** della gilda. Un record per traguardo:

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Voce automatica | `L:<tipo>:<chiave>` (§4.2) | `t` (testo del gioco: il nome del boss, della professione o del traguardo, per `max` il nome del personaggio, 1–60 byte), `who` (da 1 a 40 nomi di personaggi della gilda presenti, al massimo 48 byte l'uno; uno solo per `max` e `prof`), `at` (quando è successo), `lvl` (il livello o il punteggio raggiunto: obbligatorio per `max` e `prof`) | un membro della gilda che c'era (§4.3) | 3072 |
| Voce degli ufficiali | `O:<n>` | `title` (1–60 byte), `text` (0–400 byte, al massimo 6 righe), `day` (il giorno del fatto, anche nel passato), `who` (facoltativo, fino a 10 nomi) | ufficiali e Guild Master | 1536 |
| Voce nascosta | `X:<id>` | `why` (0–80 byte, lo vedono solo gli ufficiali) | ufficiali e Guild Master | 256 |

`n` delle voci degli ufficiali è l'ora della creazione in secondi (come `G:<n>` degli obiettivi, [SPEC-17 §7.1](SPEC-17-guild-economy.md#71-linsieme-goals)). Le grandezze sono confermate in M15.3 con i campi al massimo (`Tests/test_legacy.lua`): le stime di `Config.EstimateSize` con 40 nomi chiedono 3072 byte per una voce automatica e 1536 per una degli ufficiali (sul filo, compresse, molto meno).

### 4.2 Che cosa si registra da solo

| Tipo | Chiave | Quando | Chi lo vede accadere |
|---|---|---|---|
| `boss` | l'id dell'incontro | la **prima uccisione** di un boss di **raid** o di un boss del mondo (`ENCOUNTER_END` con `success = 1`, o `BOSS_KILL`) in un **gruppo di gilda**: almeno metà dei membri del gruppo nella gilda (SPEC-10 Q68) | i membri della gilda nel gruppo |
| `max` | la chiave dell'account (`Accounts:AccountKey`) | il primo personaggio di un account che arriva al livello massimo (`PLAYER_LEVEL_UP`) | il client di quel personaggio |
| `prof` | l'id della professione | il **primo** della gilda ad arrivare al massimo di una professione, **300** **[verificare]**: il suo client lo vede passare da meno di 300 a 300 mentre gioca (`SKILL_LINES_CHANGED`); una professione già al massimo alla prima lettura non si registra | il client di quel personaggio |
| `ach` | l'id del traguardo | un traguardo del gioco annunciato nella chat della gilda (`CHAT_MSG_GUILD_ACHIEVEMENT`), la prima volta per la gilda; l'arrivo dell'annuncio dice che il gioco li ha. Dal collegamento nella riga si leggono solo l'id e il nome (la riga non si tiene); chi non è nel roster non conta **[verificare]** in M15.8 | ogni client online della gilda |

L'id viene dal contenuto: due client che vedono lo stesso traguardo scrivono **lo stesso id**, e il deposito ne tiene **uno** (il criterio di M15.3, "the same achievement seen by many clients is one entry"). Una storia comincia il giorno in cui la gilda accende `legacy`: le uccisioni di prima le scrive un ufficiale (`O:`), e la pagina lo dice ("Recorded since …").

### 4.3 Chi scrive e quando

Come il MOTD ([SPEC-18 §4.3](SPEC-18-board-polls-kudos.md#43-chi-registra-e-quando)): dopo l'evento ogni client che lo ha visto aspetta un tempo casuale tra 5 e 60 s (il personaggio del traguardo `max` o `prof` scrive subito, di prima mano) e scrive solo se nel frattempo non è arrivata una voce con lo stesso id. Il tempo è **distribuito verso la fine** (`Legacy.Wait`: `5 + 55 · max(0, 1 + ln u / ln n)`, con `u` casuale e `n` = 40 per un boss, 200 per un traguardo): pochi client estraggono un tempo breve e la loro voce, che parte con il gruppo di 5 s di `Net/Sync.lua`, ferma gli altri. Con un tempo uniforme scrivevano in 6–7 per boss. Durante un incontro non si scrive nulla (silenzio durante i boss): l'attesa parte da `ENCOUNTER_END`. Un client non scrive un `boss` che ha già, né un `prof` o un `ach` che la gilda ha già.

### 4.4 Regole di fiducia (LEG-01…LEG-05)

- **LEG-01 Il primo resta primo.** Due voci con lo stesso id e `rev` 1: ogni client tiene quella con l'**`at` più vecchio**, poi quella dell'autore con il GUID maggiore (uguale su ogni client). È l'unica eccezione a `Store.Compare` in questo insieme (come la regola dei due notai di [SPEC-18 §5.3](SPEC-18-board-polls-kudos.md#53-linsieme-ballots)), e serve a "primo" della gilda. Una voce automatica si scrive una volta (`rev` 1) e non cambia (`locked`).
- **LEG-02 Di prima mano.** Una voce `max` o `prof` la scrive il personaggio stesso: è l'autore del record, `who[1]` è il suo nome, e si accetta solo dal suo account (NET-10) o ritrasmessa da un ufficiale (NET-11). La chiave `max` è l'autore o un personaggio del suo stesso account; chi non conosce ancora quell'account la lascia **in attesa** (non si conta contro chi la manda) e la riprende a uno scambio successivo. Una voce `boss` o `ach` da qualsiasi membro che il roster di chi riceve ha (chi la scrive mette sé stesso in `who` se c'era). Forma: i nomi in `who` sono personaggi del roster di chi scrive (chi riceve mostra attenuati quelli che non conosce); `at` non dopo il `time` del record e non più di 24 ore prima; altrimenti `owner`.
- **LEG-03 Voci degli ufficiali.** `O:` e `X:` solo da ufficiali e Guild Master (NET-12, `authorAny`); un `O:` si modifica (testo, giorno, nomi), un `X:` nasconde qualsiasi voce, anche non ancora arrivata. Una voce falsa (un addon modificato può scrivere un primato mai avvenuto, come un MOTD falso) la nasconde un ufficiale; nascosta, non torna (lo stesso id lo trova già nascosto). Le nascoste restano visibili, attenuate, solo agli ufficiali.
- **LEG-04 Ritmo.** Al massimo 5 voci automatiche all'ora e 20 al giorno per autore (`rate`): un raid ne scrive una per boss, con l'attesa una sola nella gilda.
- **LEG-05 Limite.** La storia non scade: al massimo `Legacy.MAX` = **500** voci (SPEC-10 Q68). Arrivati a 500 il client non scrive più voci, né automatiche né degli ufficiali, e la pagina lo dice agli ufficiali; le voci nascoste contano, quindi nasconderne non libera posto. Il limite è di chi scrive: chi riceve non rifiuta per il conto, che altrimenti sarebbe diverso da un client all'altro. Una voce propria sostituita da una più vecchia prima di partire non si manda (`ownOnly`: dagli altri sarebbe un rimando rifiutato).

### 4.5 La pagina *Legacy*

Un elenco a **card** in ordine di tempo (una cronologia, non una tabella: ogni voce ha un testo), con il menu **Sort by** (`Widgets.SortMenu`: *Newest*, *Oldest*) e le chip-filtro *All*, *Raids*, *Levels*, *Professions*, *Achievements*, *Officers*. Ogni card: l'icona del tipo, il titolo ("First kill: Ragnaros"), la data, i nomi (nel colore di classe; "and 23 more" oltre 8). Gli ufficiali hanno *New entry* (pulsante pieno della pagina: titolo, testo, giorno, nomi) e su ogni card *Edit* (solo `O:`) e *Hide* (con **Confirm**). Le icone sono già nell'atlante (`swords`, `star`, `construction`, `crown`, `flag`; la pagina vuota `history`). Le chip vanno a capo nella finestra stretta. Un **avviso** `legacy.new` (livello `normal`, una volta per voce, solo per `boss`, `prof`, `ach` e le voci degli ufficiali, scritte da non più di 7 giorni): "Guild first: Ragnaros", per una voce degli ufficiali "Guild legacy: <titolo>".

## 5. Il bingo e le taglie (M15.4)

### 5.1 La scheda della settimana

Una **scheda** di 3 × 3 obiettivi per settimana, **uguale per tutta la gilda**: le 9 caselle si scelgono dal mazzo di `Data/BingoGoals.lua` con un mescolamento che dipende solo dalla chiave della gilda e dalla settimana (`Hash.Fast(GuildKey .. ":" .. settimana)`), così ogni client la calcola da solo e **nessun record** la porta. Gli ufficiali possono sceglierla a mano per una settimana con un record `K:<settimana>` (§5.3). Un **bingo** è una riga, una colonna o una diagonale completa; la **scheda piena** sono tutte e nove.

Ogni obiettivo del mazzo ha un id, un testo, un numero da raggiungere e l'**evento del gioco** che lo spunta, ascoltato solo sul client del personaggio (il criterio di M15.4: la scheda "ticks itself from game events"):

| Esempi di obiettivo | Evento |
|---|---|
| Complete 10 quests | `QUEST_TURNED_IN` |
| Defeat a dungeon boss / a raid boss | `ENCOUNTER_END` con `success = 1`, gruppo da 5 / di raid |
| Defeat a dungeon boss with two guildmates | come sopra, con almeno due membri della gilda nel gruppo |
| Finish a battleground | `PVP_MATCH_COMPLETE` o `UPDATE_BATTLEFIELD_STATUS` **[verificare]** |
| Gain a level / gain reputation | `PLAYER_LEVEL_UP` / `CHAT_MSG_COMBAT_FACTION_CHANGE` con una delle frasi del client per una reputazione che **sale** (`FACTION_STANDING_INCREASED…`) **[verificare]** |
| Craft 5 items | `UNIT_SPELLCAST_SUCCEEDED` del giocatore con una delle sue ricette (M3) **[verificare]** |
| Deposit to the guild bank | le voci `deposit` del personaggio nel registro della banca di M5, della settimana (contate quando il registro arriva) |
| Give a like / join a guild group | il like accettato dal notaio (M4) / la propria richiesta a un gruppo di gilda accettata, una volta per gruppo (M9) |

Il mazzo ha almeno **16** obiettivi; un obiettivo che il personaggio non può fare (*Gain a level* al livello massimo) ha un sostituto fisso nel mazzo, così la scheda resta la stessa per tutti. Un obiettivo il cui evento la prova di M15.8 non trova esce dal mazzo. L'avanzamento si conta **per personaggio** (`community.bingo[week][GUID]`, SPEC-10 Q69): un alt ha la sua scheda. Si conta per **tipo di evento**, non per casella: se gli ufficiali scelgono la scheda a settimana cominciata, ciò che è già stato fatto resta contato. Il mazzo di M15.4 ha 21 obiettivi di 11 tipi e due sostituti che non si pescano mai (*dung3*, *quest15*); la scheda calcolata mette **un obiettivo per tipo**. Un obiettivo fatto resta tale anche se poi il personaggio non potrebbe più farlo. La scheda calcolata usa un mescolamento (Park-Miller) con il seme `Hash.Fast(chiave .. ":" .. settimana)`. Un `K:` con un obiettivo che il client non conosce (mazzo più nuovo) si accetta e quel client usa la scheda calcolata.

### 5.2 Il riconoscimento

Chi ha *Share my bingo with the guild* acceso pubblica un record `P:` **solo quando fa un bingo o completa la scheda**, mai a ogni casella. La pagina mostra, per la settimana, chi ha fatto bingo e chi ha la scheda piena, e un **avviso** `bingo.done` (una volta per persona e settimana, spegnibile) lo dice alla gilda. È tutto il premio (COM-03).

### 5.3 L'insieme `bingo`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Scheda scelta | `K:<settimana>` | `g` = 9 id di obiettivi del mazzo, tutti diversi | ufficiali e Guild Master | 384 |
| Risultato | `P:<settimana>:<GUID>` | `m` (9 bit: le caselle fatte), `l` (numero di bingo), `full` (ora della scheda piena, se c'è), `at` | l'account del personaggio | 192 |
| Taglia | `Y:<n>` | `title` (1–60 byte), `text` (0–300 byte, 4 righe), `until` (giorno, da 1 a 30 giorni dopo `created`), `max` (da 1 a 10 vincitori), `created`, `state` = `open` \| `closed` \| `cancelled` | ufficiali e Guild Master | 768 |
| Richiesta | `C:<n della taglia>:<GUID>` | `note` (0–80 byte), `at`, `state` = `open` \| `withdrawn` | l'account del personaggio | 320 |
| Premio | `A:<n della taglia>:<GUID>` | `at` | ufficiali e Guild Master | 192 |
| Nascosto | `X:<id>` | nessuno | ufficiali e Guild Master | 192 |

Una **taglia** è un compito scritto da un ufficiale ("Kill Azuregos with the guild", "Bring 20 Runecloth to the bank") con una scadenza. Un membro la reclama con un record suo (*I did it*, con una nota); un ufficiale sceglie i vincitori (*Award*) tra le richieste, al massimo `max`. Il **nome del vincitore** in elenco è tutto il premio: **nessun campo** per oro, oggetti o premi, e il testo dice "Rewards are recognition only" (il criterio di M15.4, "no gold or item is ever staked or moved by the addon"). Il test sostituisce le chiamate di ECO-01 (`SendMail`, `SetSendMailMoney`, `InitiateTrade`, `SetTradeMoney`, `AcceptTrade`, `PickupPlayerMoney`, `DepositGuildBankMoney`, `WithdrawGuildBankMoney`, `PlaceAuctionBid` e le altre di SPEC-17) con funzioni che fanno fallire il test se chiamate.

### 5.4 Regole di fiducia (BNG-01…BNG-05)

- **BNG-01 Il risultato è di chi gioca.** `P:` e `C:` si accettano solo dall'account del personaggio dell'id (NET-10) o ritrasmessi da un ufficiale (NET-11). La scheda non si può provare offline: un addon modificato può dire di aver fatto bingo; lo nasconde un ufficiale (`X:`). Nessuna posta in gioco, quindi nessun danno oltre un nome in elenco.
- **BNG-02 Forma.** `m` coerente con `l` e `full` per la scheda della settimana di chi riceve (chi riceve conta le righe dal suo `m`; una `l` diversa si corregge in vista, non si rifiuta: la scheda scelta può essere arrivata dopo); un `P:` vale se il suo `time` cade nella sua settimana o in quella dopo, altrimenti `owner` (si legge dal record solo, così una copia che arriva tardi è uguale per tutti e non fa ripetere gli scambi). Taglia: limiti di §5.3, `until` non passato alla prima scrittura.
- **BNG-03 Ufficiali.** `K:`, `Y:`, `A:` e `X:` solo da ufficiali e Guild Master (NET-12, `authorAny`); un `A:` vale solo con la richiesta `C:` dello stesso personaggio (se non c'è ancora aspetta 10 minuti, `wait`; se è stata ritirata prima del premio si rifiuta, `claim`) ed entro `max`, che controlla chi scrive; i premi oltre `max` (due ufficiali insieme) si mostrano tutti, e la pagina lo dice agli ufficiali. Un `K:` si scrive al più fino al mercoledì della sua settimana (e al massimo quattro settimane prima); dopo, le caselle già fatte restano.
- **BNG-04 Passaggi.** Una taglia: `open` → `closed` o `cancelled`, mai indietro; dopo `until` è chiusa da sola. Una richiesta: `open` → `withdrawn`.
- **BNG-05 Ritmo e limiti.** Al massimo `Bingo.MAX_BOUNTIES` = **5** taglie aperte per la gilda, 3 richieste aperte per personaggio, 10 revisioni all'ora per autore (`rate`).

**Conservazione**: `K:` e `P:` 5 settimane dal lunedì della loro settimana; una taglia 30 giorni dopo la chiusura (la sua modifica, o la fine dell'ultimo giorno); richieste e premi 61 giorni dalla creazione della taglia (30 + 31), dal solo id, così ogni client li toglie nello stesso momento. Un `X:` segue il record che nasconde. I limiti di 5 taglie aperte e 3 richieste li controlla chi scrive; il ritmo di 10 revisioni all'ora anche chi riceve.

### 5.5 La pagina *Bingo*

Le chip-filtro *Card* e *Bounties*. **Card**: la griglia 3 × 3 (ogni casella una card piccola con il testo dell'obiettivo e "7 / 10"; fatta in `secondary-container` con il segno `check`), sotto i bingo della settimana ("Alice — 2 bingos, Bob — full card"), il conto alla rovescia della settimana e l'interruttore *Share my bingo with the guild*. Gli ufficiali hanno *Choose this week's card* (tonale). **Bounties**: una `Widgets.DataTable` ordinabile (*Bounty*, *Until*, *Claims*, *Winners*); sulla riga scelta il dettaglio con *I did it* (pulsante pieno; con nota) o *Withdraw*, e per gli ufficiali *New bounty*, *Award*, *Close* e *Cancel* (con **Confirm**). Un avviso `bingo.bounty` per una taglia nuova e `bingo.award` a chi vince.

## 6. I quiz (M15.5)

### 6.1 Come si gioca

Un **ufficiale** (`Quiz.HOSTS = "officers"`, SPEC-10 Q70) conduce un quiz dal vivo:

1. **I mazzi** stanno solo sul suo computer (`community.quiz.decks`: al massimo 10 mazzi da 30 domande; ogni domanda 1–150 byte, da 1 a 5 risposte accettate di 1–60 byte, un tempo di 20–120 s, 45 di predefinito). Non si sincronizzano: le risposte non lasciano mai il computer di chi conduce prima del tempo.
2. **La domanda.** *Start quiz* e poi *Next question* mandano su `GUILD` il messaggio **`QUIZ`** `k = "q"`: `z` = id della partita (`<GUID di chi conduce>:<n>`), `i` = numero della domanda, `q` = il testo, `s` = secondi (non `t`, che in ogni messaggio è il tipo), `at`. Ogni client con `quiz` acceso mostra la domanda (un dialog non modale con il campo della risposta e il tempo che scende) e un avviso.
3. **La risposta** va in **`WHISPER`** a chi conduce: `QUIZ` `k = "a"` (`z`, `i`, `a` = il testo, 1–60 byte). **Una** risposta per domanda e per account: la seconda (anche da un alt) si ignora. Chi conduce risponde `k = "r"` (`z`, `i`, `r` = `ok` \| `late` \| `dup`): "Answer received", **senza** dire se è giusta.
4. **La fine della domanda.** Allo scadere del tempo (più 3 s per il ritardo dei messaggi) chi conduce manda su `GUILD` `k = "e"`: `z`, `i`, `a` = la risposta giusta (la prima accettata), `w` = quanti hanno risposto giusto, `f` = il nome del primo che ha risposto giusto.
5. **I risultati.** *End quiz* scrive il record `R:` dell'insieme `quiz` (§6.2): così chi arriva dopo vede la classifica. Un quiz a cui non ha risposto nessuno non scrive nulla.

**Giusta** è una risposta uguale a una di quelle accettate dopo la stessa pulizia: minuscole anche oltre l'ASCII (lettere accentate, greco e cirillico: `Normalize.Lower`, review ECO-03), spazi in testa e in fondo tolti, spazi multipli ridotti a uno, tolti `.,;:!?'"`. Un punto per risposta giusta; a pari punti vince chi ha risposto prima in tutto (la somma dei ritardi misurati da chi conduce). Le risposte sbagliate le vede solo chi conduce (nel suo pannello, per correggere una risposta accettata a mano: *Accept this answer* durante la domanda).

### 6.2 L'insieme `quiz`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Risultato | `R:<GUID di chi conduce>:<n>` | `title` (1–60 byte), `q` (numero di domande), `p` (numero di account che hanno risposto almeno una volta), `top` = fino a 10 nomi e `pts` = i loro punti, nello stesso ordine (due elenchi piatti invece di 10 tabelle `{ name, pts }`: un record più semplice da controllare), `at` | l'ufficiale che ha condotto | 768 |

Un risultato si scrive una volta (`rev` 1: un `rev` 2 è `owner`, un altro `rev` 1 è `locked`); si conserva 90 giorni dall'inizio della partita (`n`, dal solo id), al massimo 6 risultati all'ora per chi conduce (`rate`). Nessun record porta le domande o le risposte dei giocatori. Chi conduce resta nell'insieme `quiz` finché la partita è in corso (§2.2).

### 6.3 Regole di fiducia (QUIZ-01…QUIZ-05)

- **QUIZ-01 Conduce un ufficiale.** Un `QUIZ` `q` o `e` si accetta solo da un ufficiale del proprio roster; da un membro si ignora (e si conta in `/accord debug`). Un `R:` solo da un ufficiale (NET-12), con l'id che comincia con il suo GUID.
- **QUIZ-02 Risposte solo in whisper.** `k = "a"` si accetta solo in `WHISPER`, da un membro del roster di chi conduce, durante il tempo della domanda; la risposta non viaggia mai su `GUILD` (il test guarda ogni messaggio del simulatore). Chi conduce non la salva oltre la fine della partita.
- **QUIZ-03 Una per account.** Chi conduce conta una risposta per domanda per account (`Likes:AccountChars`); un personaggio di cui non conosce l'account conta da solo.
- **QUIZ-04 Una partita per volta.** Un ufficiale conduce una partita per volta; una domanda di una partita nuova chiude quella vecchia sul client che la riceve.
- **QUIZ-05 Ritmo.** Al massimo una domanda ogni 20 s per chi conduce e 30 domande per partita; al massimo 3 messaggi `a` per domanda per mittente (gli altri si ignorano).

### 6.4 La pagina *Quiz*

Per tutti: la partita in corso (la domanda, il tempo, il campo della risposta e *Answer*, il pulsante pieno), poi i risultati recenti in una `Widgets.DataTable` (*Quiz*, *Date*, *Players*, *Winner*); la riga scelta apre la classifica. Una riga dice "Your answer goes only to <ufficiale>; your name can appear in the results". Per gli ufficiali: *Decks* (una chip per mazzo e *New deck*; il mazzo si scrive **come testo**, che è anche il formato per passarlo a un altro ufficiale: la prima riga `QUIZ1|<nome>`, poi una riga per domanda `<domanda>|<secondi>|<risposta>[|<risposta>…]`; i testi non contengono mai `|`, quindi si divide senza dubbi. *Save*, *Delete* con **Confirm**, e *Start quiz*, il pulsante pieno della finestra); durante la partita *Next question* (il pulsante pieno), un campo con *Accept this answer*, *End question* e *End quiz*, e il conto di chi ha risposto e delle risposte sbagliate più date. Un avviso `quiz.start` quando comincia una partita (modulo `quiz`, livello `normal`). La pagina non ha un'icona nuova (§9).

## 7. Il Secret Santa (M15.5)

### 7.1 Il problema

Ogni partecipante deve sapere **a chi** fa un regalo, e **nessun altro** deve saperlo: né il destinatario, né gli altri partecipanti; e nessuno deve poter rifare l'estrazione per vedere un altro nome (il criterio di M15.5). Senza un tavolo dove pescare i biglietti, qualcuno deve fare l'estrazione: è il client dell'**organizzatore**, che la fa **una volta**, la pubblica cifrata per ognuno e la dimentica. È lo stesso limite del notaio dei like (SPEC-07, limiti noti): il computer che fa l'estrazione la conosce per un momento (§7.6, SPEC-10 Q71).

### 7.2 L'insieme `santa`

| Record | Id | Campi | Chi scrive | `maxBytes` |
|---|---|---|---|---|
| Evento | `S:<GUID dell'organizzatore>:<n>` | `title` (1–60 byte), `note` (0–300 byte, 4 righe: budget suggerito come testo, regole), `join` (giorno di chiusura delle iscrizioni, da 1 a 30 giorni dopo `created`), `gift` (giorno entro cui regalare, dopo `join`, fino a 30 giorni), `created` (= `n`), `state` = `open` \| `cancelled`, `cs` = l'**impegno** dell'organizzatore (32 cifre esadecimali, §7.4) | un ufficiale o il Guild Master | 768 |
| Iscrizione | `J:<n dell'evento>:<GUID>` | `wish` (0–120 byte: che cosa piace), `at`, `state` = `in` \| `out` | l'account del personaggio | 384 |
| Estrazione | `D:<n dell'evento>` | `k` (numero delle coppie), `at` | l'organizzatore | 192 |
| Coppia | `P:<n dell'evento>:<g>` | `c` (48 cifre esadecimali: il destinatario cifrato) | l'organizzatore | 192 |

### 7.3 Iscriversi

*Join* scrive il record `J:` e genera sul computer del partecipante una **chiave** `x` di 32 byte casuali (come il token dell'account, SPEC-07), tenuta in `community.santa.keys[eventId]` (e nel backup personale finché l'evento non è chiuso). La chiave va all'organizzatore in **`WHISPER`**, messaggio **`SANTA`** `k = "key"` (`e` = id dell'evento, `g` = il GUID dell'iscrizione, `x` = la chiave in 64 cifre esadecimali: la funzione Base64 è del client e i test non ce l'hanno); l'organizzatore risponde `k = "ok"` (`e`, `g`). Una chiave che arriva prima della sua iscrizione resta in memoria fino a 10 minuti e si prende quando l'iscrizione arriva. Se l'organizzatore non è online la chiave aspetta in coda (riprova ogni 15 minuti fino alla chiusura delle iscrizioni; la riga dice *Waiting for <organizzatore>*). **Un'iscrizione per account**: un alt dello stesso account non ha *Join*, e l'organizzatore ne tiene una sola. *Leave* prima dell'estrazione scrive `state = "out"`.

### 7.4 L'estrazione

Dopo `join`, l'organizzatore preme *Draw* (con **Confirm**: "The draw is done once and cannot be repeated"). Rispetto alla prima stesura (che mescolava con `math.random`) l'estrazione è **fissata in anticipo da un impegno** e diventa una funzione pura (SANTA-07, M15.5): con `math.random` un organizzatore che non pubblica il risultato potrebbe premere di nuovo e ottenere coppie diverse, e il compito di M15.5 chiede che nessuno, organizzatore compreso, possa ripetere l'estrazione per pescare un nome.

1. **L'impegno.** *New event* crea sul computer dell'organizzatore un **segreto** `s` di 32 byte casuali (`Hash.RandomBytes`, come il sale dei like) in `community.santa.secret[eventId]`, e l'evento porta `cs` = le prime 32 cifre di `SHA-256(s)`. `cs` non cambia mai (`locked`): `s` è fissato **prima** che qualcuno si iscriva, e solo il computer che ha `s` con quell'impronta può estrarre (un altro computer, o un segreto rifatto, ricevono `secret`).
2. **I partecipanti.** Dopo la fine del giorno `join` le iscrizioni e le chiavi non si accettano più: l'insieme dei partecipanti è fissato. L'organizzatore prende le iscrizioni `in` di cui ha la chiave, la prima per account (SANTA-04), da 3 a 60; le altre restano fuori e la conferma le dice per nome.
3. **Il giro.** `seme = HMAC-SHA256(s, "santa:" .. eventId .. ":draw|" .. elenco)`, dove l'elenco sono i `GUID:chiave` dei partecipanti in ordine di GUID; poi un mescolamento di Fisher-Yates in cui ogni scelta viene da `HMAC-SHA256(seme, tentativo .. ":" .. i)` (48 bit, modulo), e ognuno regala al **successivo nel giro**: un ciclo unico, come Sattolo, quindi nessuno regala a sé stesso. Se due personaggi dello stesso account (di account noti) cadono uno dopo l'altro si passa al tentativo successivo (al più 100, poi `accounts`). Gli stessi `s` e chiavi danno **sempre** le stesse coppie, su ogni computer e a ogni ora: premere di nuovo *Draw* non cambierebbe nulla.
4. **Le coppie.** Per ogni partecipante `g` = le prime 16 cifre esadecimali di `HMAC-SHA256(x, "santa:" .. eventId .. ":g")` e `c` = il GUID del destinatario, riempito con byte zero fino a 24 byte, in XOR con i primi 24 byte di `HMAC-SHA256(x, "santa:" .. eventId .. ":c")`, in esadecimale. Un partecipante con un GUID di più di 24 byte non può iscriversi (`guid`).
5. **Una volta.** Il client scrive `D:` e tutti i `P:` (che vanno su `GUILD` con la sincronizzazione) e **cancella** subito `s` e le chiavi ricevute (`secret`, `got`): da quel momento l'addon non può più ricalcolare le coppie. Non è però una garanzia verso l'organizzatore: dall'iscrizione fino a *Draw* il segreto e le chiavi stanno in chiaro nelle sue SavedVariables, e chi le legge o ne tiene una copia può sapere le coppie (§7.6). `D:` e ogni `P:` si scrivono una volta (`rev` 1) e ogni client rifiuta un altro `D:` o un `P:` diverso con lo stesso id (`locked`), anche dall'organizzatore; un `P:` oltre i `k` di `D:` è `owner`; la pagina non ha *Draw again*.

**Chi regala** ricalcola `g` con la sua chiave, trova il proprio `P:`, toglie la maschera e legge il GUID del destinatario: solo lui ha la chiave. Gli altri vedono coppie anonime che non sanno aprire, e nemmeno quale `P:` è di chi; dai record (`S:`, `J:`, `D:`, `P:`) senza le chiavi non si ricava nessuna coppia, e una chiave non apre la coppia di un altro (`Tests/test_santa.lua` lo prova per ogni coppia, e nel simulatore con tutto ciò che ogni client riceve). La pagina mostra al partecipante "You give a present to **Bob**" con il desiderio di Bob (`wish`). Il regalo si fa a mano, per posta o di persona: Accord non manda nulla (COM-03).

### 7.5 Regole di fiducia (SANTA-01…SANTA-06)

- **SANTA-01 Organizza un ufficiale.** `S:` solo da un ufficiale o dal Guild Master (NET-12) con l'id che comincia con il suo GUID: lo modifica e lo annulla solo il personaggio che lo ha aperto (come un annuncio, [SPEC-18 §3.3](SPEC-18-board-polls-kudos.md#33-regole-di-fiducia-news-01news-05)). Un evento il cui organizzatore lascia la gilda, o non torna prima di `gift`, scade da solo (§7.5, SANTA-06; R31).
- **SANTA-02 L'estrazione si fa una volta.** `D:` e `P:` si accettano solo dall'autore dell'evento, solo dopo `join`, solo con `rev` 1, e **non si sostituiscono mai**: un secondo `D:` o un `P:` diverso con lo stesso id si rifiuta (`locked`, con la regola `transition` di `Net/Store.lua`), anche dall'organizzatore, e un `rev` 2 è `owner`. I `P:` di un evento sono al più `k` di `D:` e con `g` tutti diversi; un `P:` che arriva prima del suo `D:` aspetta (`wait`, 10 minuti). L'interfaccia non ha *Draw again*; un evento estratto non torna `open`. È il criterio di M15.5 ("the draw cannot be repeated to fish for a name").
- **SANTA-03 Le chiavi solo all'organizzatore.** `SANTA` `key` si accetta solo in `WHISPER`, dall'account di un'iscrizione `in` di quell'evento, e solo dal client dell'organizzatore; non viaggia mai su `GUILD` né in un record.
- **SANTA-04 Un'iscrizione per account.** L'organizzatore tiene la prima iscrizione di ogni account (`Accounts:AccountKey`); le altre restano fuori dall'estrazione e la pagina lo dice al loro autore.
- **SANTA-05 Annullare dopo l'estrazione.** L'organizzatore può annullare un evento estratto (`state = "cancelled"`, che non torna `open`): le coppie restano chiuse. Per i **30 giorni** dopo, lo stesso organizzatore non apre un evento nuovo (SPEC-10 Q71): annullare e rifare sarebbe un'estrazione ripetuta. Lo controlla chi scrive (*New event* risponde `cooldown`); l'evento annullato resta almeno 30 giorni dopo l'annullamento, così il controllo lo trova.
- **SANTA-06 Limiti.** Da 3 a `Santa.MAX` = **60** partecipanti; un evento aperto per gilda (lo controlla chi scrive: `busy`); al massimo 10 revisioni all'ora per autore, le coppie di un'estrazione a parte (`rate`). L'evento si cancella 14 giorni dopo `gift`; `J:`, `D:` e `P:` dal solo id, 75 giorni dopo `n` (30 + 30 + 1 + 14, il più tardi possibile per un evento), così ogni client li toglie nello stesso momento; le chiavi locali 14 giorni dopo `gift`.
- **SANTA-07 L'estrazione è fissata.** Il giro è una funzione pura del segreto impegnato in `cs` e delle chiavi dei partecipanti (§7.4); solo il computer con il segreto di quell'impronta estrae, e dopo l'estrazione lo cancella con le chiavi ricevute. `math.random` non entra nell'estrazione.

### 7.6 Limiti noti

Il computer dell'organizzatore riceve le chiavi e calcola la permutazione: un organizzatore con un addon modificato può sapere tutte le coppie (come un notaio può sapere chi dà un like), e potrebbe anche non usare il segreto impegnato: l'impegno ferma la ripetizione con l'addon vero, non un addon falsificato, perché nessuno fuori dal suo computer può controllare `s` senza vedere le coppie. Anche senza modificare l'addon: per tutta la finestra d'iscrizione `secret` e le chiavi di tutti gli iscritti (`got`) sono nelle SavedVariables dell'organizzatore, e dato che l'estrazione è una funzione pura di quei dati, chi apre il file con un editor di testo (o ne tiene una copia) può calcolare o aprire le coppie, anche dopo che l'addon le ha cancellate. Senza crittografia asimmetrica questo limite resta. L'organizzatore sa quindi tutto, se vuole; Accord nell'interfaccia gli mostra solo il numero delle coppie. Chi regala può dire a chiunque a chi regala: è una scelta sua. Un partecipante che lascia la gilda dopo l'estrazione lascia il suo destinatario senza regalo: la pagina dice all'organizzatore quanti iscritti sono usciti, non chi resta senza.

### 7.7 La pagina *Secret Santa*

L'evento aperto: titolo, note, le date, il numero degli iscritti, *Join* (pulsante pieno, con il campo *What do you like?*) o *Leave*; dopo l'estrazione "You give a present to Bob" e il suo desiderio, con *Mark as sent* (solo sul computer). Per gli ufficiali: *New event* (finestra: titolo, note, chiusura delle iscrizioni, giorno del regalo; *Edit* cambia solo titolo e note), e per l'organizzatore gli iscritti con lo stato della chiave (*key received*, *waiting*; un secondo personaggio dello stesso account *left out*), *Draw* e *Cancel event* (con **Confirm**: il primo clic arma, il secondo esegue, come in M15.4); dopo l'estrazione l'organizzatore vede solo il numero delle coppie. Avvisi `santa.open` (un evento nuovo) e `santa.drawn` (a chi partecipa, quando la sua coppia si apre: il nome si legge nella pagina, non nell'avviso), modulo `santa`, livello `normal`. La pagina vuota usa l'icona `celebration`, già nell'atlante (§9).

## 8. Le build di gilda (M15.6–M15.7)

**Da M18 extra** ([SPEC-24](SPEC-24-builds.md), M18.7): con l'interruttore `buildkit` acceso la pagina delle build **esce da Community** e va nella destinazione **Build**, con gli alberi disegnati come la finestra del gioco, i set, le priorità delle statistiche e le guide. Restano di questa sezione l'insieme `builds` (§8.1), le regole BLD-01…BLD-05 (§8.2), il codice `ACB1` (§8.3), la forma degli alberi (§8.4) e i nomi dal client (§8.5); cambiano i contesti (niente build nuove per i dungeon, *Levelling* diventa *Questing*, SPEC-24 §4.1), la lista delle chiamate vietate (§8.6: `InitializeViewLoadout` permessa solo per disegnare) e la pagina (§8.7, sostituita da SPEC-24 §5). Con `buildkit` spento tutto resta com'è qui.

Decisioni del proprietario (2026-11-28, [roadmap](../roadmap/M15-community.md)): build per contesto, classe e spec, scritte dagli ufficiali come le pagine del manuale; Accord non applica mai i talenti e non collega nessun sito. **OneForAll è solo un'ispirazione** (proprietario, 2026-11-28): Accord fa la sua versione dell'idea e non prende codice, dati né formati da OneForAll; non passa da un altro addon e non chiede mai di installarne uno (COM-09). Il codice di una build è **di Accord** (§8.3), senza nessuno scopo di compatibilità con altri addon o siti. La forma degli alberi viene **dal client**, dove l'API lo permette, e altrimenti da una fonte aperta con una licenza che si può citare, generata da uno strumento di Accord (§8.4).

### 8.1 L'insieme `builds`

| Campo | Valori | Note |
|---|---|---|
| id | `T:<n>` | `n` è l'ora della creazione in secondi (come `G:<n>`); due ufficiali nello stesso secondo danno lo stesso id e ne resta uno; sullo stesso client la seconda build prende il numero dopo (`created` resta l'ora) |
| `cls` | il token della classe (`WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID`) | |
| `spec` | la chiave dell'albero di `Data/Specs.lua` (`ARMS`, `FERAL`…) | la spec della build: di solito l'albero con più punti, ma la sceglie chi scrive |
| `ctx` | `raid` \| `dungeon` \| `level` \| `pvp` | i contesti del proprietario (raid, dungeon, livellamento, campi di battaglia), SPEC-10 Q72 |
| `title` | 1–40 byte | "Deep Fury, Molten Core" |
| `note` | 0–300 byte, al massimo 6 righe | |
| `code` | il codice di Accord, fino a 160 byte (§8.3) | porta anche l'impronta della forma degli alberi |
| `created`, `edited` | ora | |
| `state` | `open` \| `removed` | una build tolta resta 30 giorni (nascosta), così un client offline non la riporta in vita |

`maxBytes = 768`: **misura di M15.6** (`Tests/test_builds.lua`), con tutti i campi al massimo un record è di **684 B**. Al massimo **5** build per classe, spec e contesto e **100** per la gilda (`Builds:Save` rifiuta oltre, `limit`).

### 8.2 Chi scrive e regole di fiducia (BLD-01…BLD-05)

- **BLD-01 Scrivono gli ufficiali.** Il Guild Master e gli ufficiali (`Builds.WRITERS = "officers"`, un solo punto, SPEC-10 Q72) creano, modificano e tolgono le build, **come le pagine del manuale** ([SPEC-15 §3](SPEC-15-guild-handbook-loot.md)): ogni ufficiale modifica qualsiasi build (NET-12, `authorAny`); due modifiche della stessa `rev` seguono `Store.Compare`, e un ufficiale che salva sopra una revisione arrivata nel frattempo lo sa ("Changed by Carol while you were editing", come i conflitti del manuale). Un membro non scrive una build: `authority` (il criterio di M15.6, "a member cannot write a build", anche contro un client falsificato).
- **BLD-02 Forma.** Campi e limiti di §8.1; `cls` tra i token noti e `spec` tra i suoi alberi; il `code` è un codice di Accord ben fatto (§8.3: il prefisso, la classe uguale a `cls`, il controllo giusto) e, se la sua impronta è quella degli alberi che il client che riceve conosce, sta negli alberi (posizioni esistenti, gradi entro il massimo, al massimo 51 punti); altrimenti `owner`. Un codice con un'**impronta diversa** (alberi di un'altra versione del gioco) si accetta e la build si mostra con "Made for other talent trees", senza l'albero (R28).
- **BLD-03 Passaggi.** `created`, `cls` e `ctx` non cambiano (`locked`): una build di un'altra classe è una build nuova. `open` → `removed`, mai indietro.
- **BLD-04 Ritmo.** Al massimo 20 revisioni all'ora per autore (`rate`), contate dall'ora del record: una revisione più vecchia di un'ora passa sempre. `Builds:Save` rifiuta già la ventunesima dell'ora (`rate`), così l'ufficiale lo sa prima che i pari la rifiutino.
- **BLD-05 Accord non applica.** Nessun record, messaggio o clic porta a una chiamata che cambia i talenti (§8.6).

### 8.3 Il codice di Accord

Un codice di testo, corto, che si copia in chat o su Discord e che **solo Accord** legge e scrive (SPEC-10 Q72). Lo definisce questa sezione; la lettura e la scrittura sono in `Data/TalentCode.lua`.

- **L'ordine dei talenti.** Una classe ha tre alberi, nell'ordine del gioco (quello di `Data/Specs.lua`: Arms, Fury, Protection…). In ogni albero i talenti si numerano da 1 in ordine di **riga**, poi di **colonna** (la riga 1 in alto, la colonna 1 a sinistra), dalla forma degli alberi (§8.4).
- **L'impronta della forma.** 4 cifre esadecimali di `Hash.Fast` sulla forma della classe (per ogni talento in ordine: albero, riga, colonna, grado massimo, posizione del prerequisito). Righe e colonne si contano dalla prima che l'albero usa (M15.6), così due fonti che mettono l'albero in un altro punto dello schermo danno la stessa impronta. Due client con gli stessi alberi danno la stessa impronta, da qualsiasi fonte li abbiano presi; un aggiornamento che cambia un albero la cambia.
- **Un albero** è l'elenco dei soli talenti scelti, in ordine: per ognuno la **posizione** in una cifra in base 36 (`1`–`9`, poi `a`–`z`: un albero ha meno di 36 talenti) e il **grado** in una cifra (da 1 al massimo). Un albero senza punti è `_`.
- **Il codice** è `ACB1.<CLASSE>.<impronta>.<albero 1>.<albero 2>.<albero 3>.<controllo>`, dove `<CLASSE>` è il token della classe e `<controllo>` sono 2 cifre esadecimali di `Hash.Fast` su tutto ciò che viene prima (un carattere sbagliato nel copiare si vede). Per esempio, con valori inventati: `ACB1.WARRIOR.3f9a.1342.25._.c4` (nel primo albero il talento 1 al grado 3 e il 4 al grado 2, nel secondo il 2 al grado 5). Le posizioni crescono in ogni albero; la somma dei gradi è al massimo **51** (i punti del livello 60); una build da livellamento ne ha meno, e la pagina dice il livello che serve (punti + 9). `ACB1` è la versione del formato: un formato nuovo avrà un prefisso nuovo, e Accord continuerà a leggere il vecchio.

Accord legge **solo** il proprio codice (un ufficiale lo incolla in *New build*; chiunque lo apre con *Open a code*, §8.7); un testo che non comincia con `ACB1.` o con il controllo sbagliato si rifiuta con "This is not an Accord build code" o "The code is damaged". Il codice si copia con il campo di testo selezionato e *Ctrl+C* (come l'esportazione di M8.6): un addon non scrive negli appunti. **Andata e ritorno**: un codice scritto da Accord e riletto da Accord dà gli stessi talenti e lo stesso testo, byte per byte (il criterio di M15.6), per ogni classe. Nell'editor le regole del gioco che il codice non dice (5 punti per riga nello stesso albero prima della riga dopo, il talento richiesto al grado massimo) si controllano con la forma e si mostrano come avvisi; una build che le rompe si salva solo con *Save anyway*.

### 8.4 La forma degli alberi: dal client, altrimenti da una fonte aperta

Per leggere e disegnare un codice serve la **forma** degli alberi di ogni classe: righe, colonne, gradi massimi, prerequisiti. `Data/TalentShape.lua` la dà con una funzione sola, `TalentShape.Of(classFile)`, e la prende da due fonti, in quest'ordine:

1. **Dal client**, dove l'API lo permette. Le API sono nel dump di WoW Forever (`1.60.1`, build 70170; da consultare, mai copiare, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)), tutte in sola lettura:
   - per la **classe del personaggio**: `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetConfigInfo` (gli alberi della configurazione), `C_Traits.GetTreeNodes`, `C_Traits.GetNodeInfo` (posizione, gradi, archi verso i nodi richiesti), `C_Traits.GetEntryInfo` e `C_Traits.GetDefinitionInfo` (l'incantesimo);
   - per le **altre classi**: `C_ClassTalents.GetTraitTreeForSpec` dà l'albero di una spec e `C_Traits.GetTreeNodes` i suoi nodi, ma `C_Traits.GetNodeInfo` vuole una configurazione: **[verificare]** in M15.6 se risponde per i nodi di un'altra classe con la configurazione del personaggio (R29);
   - righe e colonne vengono dalla posizione dei nodi, arrotondata alla griglia; i tre alberi dal sotto-albero del nodo o, se manca, dalla posizione orizzontale. È una regola di Accord, provata in `Tests/test_talent_shape.lua` con istantanee che Accord stesso legge dal client (`/accord debug talents`, M15.6).
   - **Posizioni rotte** (#445): Forever dà ad alcuni nodi una coordinata dieci volte troppo grande o fuori griglia di poche unità. `TalentShape.Clean` le ripara prima di dividere gli alberi e di fare la griglia (un valore oltre 4 volte la mediana è diviso per 10 solo se così cade su un posto usato da altri nodi; valori vicini entro un decimo del passo usuale diventano il più usato). `/accord debug talents` mostra le posizioni come il client le dà, anche con `none split` (albero 0).
   - **Fatto in M15.6** (`Data/TalentShape.lua`): i tre alberi vengono, in quest'ordine, (a) da un albero per spec con `C_ClassTalents.GetTraitTreeForSpec` degli id di gioco delle spec (`TalentShape.SPEC_IDS`, quelli di `Specs.GAME`; per il druido Feral) quando sono tre alberi diversi; (b) per la classe del personaggio, dai tre alberi della configurazione, nel loro ordine **[verificare]**; (c) da un albero solo, diviso per sotto-albero quando ce ne sono tre, altrimenti nei due spazi orizzontali più larghi; gli alberi da sinistra. La griglia ha **un passo per tutta la classe** (la distanza più piccola tra due righe o due colonne di uno qualsiasi dei tre alberi), così una colonna che un albero non usa non sposta le altre. Di un nodo si prendono `posX`, `posY`, `maxRanks`, `visibleEdges` (il nodo di arrivo richiede quello di partenza; con più archi, il primo per id), `subTreeID` e l'incantesimo della prima voce. Un nodo con `ID` 0 o senza gradi non c'è: se `C_Traits.GetNodeInfo` non risponde per un'altra classe, quella classe passa alla tabella (R29). `/accord debug talents` mostra nel riquadro del rapporto i nodi così come il client li dà (solo numeri: albero, id, posizione, gradi, sotto-albero, archi, incantesimo) e l'impronta, da incollare in una segnalazione; `TalentShape.ParseSnapshot` li rilegge nei test.
2. **Altrimenti, dalla tabella** `Data/TalentTrees.lua`, generata da uno strumento di Accord, `tools/make_talent_trees.py`, da una **fonte aperta** con una licenza che si può citare. Il controllo della licenza (M15.1, 2026-11-28):

| Fonte | Licenza | Esito |
|---|---|---|
| I dati di **talentsforever.com** (`data.json`, generato il 2026-11-27 dalla build 1.60.1.70755) | **CC BY 4.0**, dichiarata nella pagina principale, nella pagina *About* e nel campo `license` del file (`"CC-BY-4.0"`), con l'attribuzione chiesta nel campo `attribution`. La pagina *About* dice anche che testi, icone e immagini del gioco sono di Blizzard e **non** sono coperti | **vale**: CC BY 4.0 è compatibile con la GPL-3 (la FSF la elenca tra le licenze compatibili); serve l'attribuzione con l'indirizzo |

   Lo strumento legge una copia locale di `data.json` e scrive **solo la forma**: per classe e albero, in ordine di riga e colonna, `{ riga, colonna, grado massimo, posizione del prerequisito o 0, id dell'incantesimo se il file lo dà }`, più la data e la build della fonte. **Nessun nome, testo o icona** del gioco entra nel file: non sono coperti dalla licenza dei dati, e il client li ha (§8.5). La tabella serve solo per le classi che il client non dà; per la classe del personaggio, quando le due fonti ci sono, devono dare la stessa impronta (M15.8 lo controlla per ogni classe giocata; una differenza vuol dire dati vecchi: vince il client e lo strumento si rilancia, R28).

   **Fatto in M15.6** (`tools/make_talent_trees.py`): lo strumento **non scarica nulla**: legge la copia indicata con `--source`, rifiuta un file il cui campo `license` non è `CC-BY-4.0`, mette gli alberi nell'ordine di `Data/Specs.lua` (dal nome dell'albero) e i talenti per riga e colonna, e trasforma il prerequisito (che il file dà con il **nome** del talento) nella sua posizione; i nomi si leggono solo per questo e non entrano nella tabella. Il file non ha id degli incantesimi (la struttura letta il 2026-11-29: classi per nome inglese, tre alberi con `name`, talenti con `row` e `col` da 1, `max`, `req`), quindi la tabella non ne ha: per un'altra classe le icone e i tooltip vengono da `C_Traits` quando risponde, altrimenti la casella mostra solo il grado (§8.5). Scrive anche `Data/TalentTrees-LICENSE.txt` e aggiunge la riga del TOC; `--check` dice se la tabella è quella della fonte. **La tabella non è distribuita in M15.6**: nessuna copia dei dati è stata usata, e la forma viene solo dal client. Se serve per le classi che il client non dà (M15.8 lo controlla, R29), il proprietario salva una copia di `data.json` e si lancia lo strumento in un passo apposito.

**Crediti** (SPEC-10 Q73): con la tabella, la pagina *About* ([SPEC-04 §7](SPEC-04-ui-guild-tab-shell.md#7-informazioni-m615)) aggiunge "Talent tree data from talentsforever.com, CC BY 4.0" (da sola quando `Data/TalentTrees.lua` è caricata, `About.TalentData`; anche in `/accord about chat`), e `Data/TalentTrees-LICENSE.txt` ha l'attribuzione, l'indirizzo dei dati, il collegamento alla licenza e che cosa è cambiato (solo la forma, nessun testo). L'indirizzo compare **solo** nei crediti e nel file della licenza, mai nella pagina delle build (COM-06): la CC BY lo chiede "per quanto ragionevole", e i crediti sono il suo posto. Se il client desse la forma di tutte le classi, la tabella e il suo credito non servirebbero più, e M15.6 non la distribuisce.

Se per una classe non c'è nessuna delle due fonti, le sue build si mostrano con il codice e la nota, senza l'albero.

### 8.5 Nomi, icone e descrizioni dal client

Il client dà **nomi, icone e descrizioni** dei talenti dall'id dell'incantesimo, che per la classe del personaggio viene da `C_Traits` (§8.4): `C_Spell.GetSpellTexture` per l'icona, `C_Spell.GetSpellInfo` per il nome (negli avvisi delle regole di gioco) e il tooltip del gioco con `GameTooltip:SetSpellByID`, con sotto il grado della build ("In this build: rank 3/5"). **Cambiato in M15.7**: `C_Traits.GetTraitDescription` non serve, il tooltip del gioco basta per tutte le classi. Senza incantesimo o senza icona la casella ha un'icona neutra (`account_tree`) e il tooltip dice solo il grado. **[verificare]** in M15.8 che il tooltip di un talento mostri il grado giusto e che `C_Spell` risponda anche per gli incantesimi dei talenti di un'altra classe (R29).

### 8.6 Accord non applica i talenti

Nessun modulo di M15 chiama una funzione che sceglie, compra, rimborsa, salva, carica, importa o prepara talenti: `C_Traits.PurchaseRank`, `C_Traits.TryPurchaseAllRanks`, `C_Traits.TryPurchaseToNode`, `C_Traits.PurchaseAllRanks`, `C_Traits.CascadeRepurchaseRanks`, `C_Traits.RefundRank`, `C_Traits.SetSelection`, `C_Traits.CommitConfig`, `C_ClassTalents.CommitConfig`, `C_ClassTalents.LoadConfig`, `C_ClassTalents.ImportLoadout`, `C_ClassTalents.SaveConfig`, `C_ClassTalents.RequestNewConfig`, `C_ClassTalents.DeleteConfig`, `C_ClassTalents.SwitchToLoadoutByIndex`, `C_ClassTalents.SwitchToLoadoutByName`, `C_ClassTalents.InitializeViewLoadout`, `C_ClassTalents.ViewLoadout`, `LearnTalent`, `LearnTalents`. Le ultime due di `C_ClassTalents` preparano una configurazione nel client: non servono a disegnare, e Accord non le chiama. **Cambiato in M18.7** ([SPEC-24 §3.2](SPEC-24-builds.md#32-gli-alberi-delle-altre-classi-la-configurazione-di-visione), SPEC-10 Q116): con `buildkit` acceso `C_ClassTalents.InitializeViewLoadout` è **permessa solo per disegnare** gli alberi di un'altra classe (solo per un'altra classe, fuori dal combattimento, una volta per classe per sessione, mai con la finestra dei talenti del gioco aperta); `C_ClassTalents.ViewLoadout` e tutte le altre restano vietate. Il test le sostituisce tutte nel client finto con funzioni che fanno fallire il test se chiamate (il criterio di M15.7, "Accord never changes a talent"). Il giocatore sceglie i talenti nel gioco, guardando l'albero di Accord.

### 8.7 La pagina *Builds*

Realizzata in M15.7 (`UI/Builds.lua`, `UI/TalentTree.lua`). Con `buildkit` acceso (M18 extra) la sostituisce la pagina *Talent trees* della destinazione Build ([SPEC-24 §5](SPEC-24-builds.md#5-la-pagina-talent-trees-m188-m189)); spento, resta questa.

- **Chip-filtro** in alto ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27)), tre righe che vanno a capo nel pannello stretto: il contesto (*Raid*, *Dungeon*, *Levelling*, *PvP*), le nove classi e le spec della classe con *All specs*. All'apertura sono scelti **la classe del personaggio** e il contesto *Raid* (il criterio di M15.7, "a member sees the raid builds for their class first"), e la **spec del personaggio** (l'albero con più punti, letto con `TalentShape.Mine`) **solo se ha build nel contesto scelto**, altrimenti *All specs*: così un membro non trova un elenco vuoto perché le build sono di un'altra spec. Finché il giocatore non sceglie una classe o una spec, il predefinito segue i dati che arrivano; scelta una classe, la spec torna *All specs*.
- **Una riga per build** in una `Widgets.DataTable` ordinabile ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27)): *Build* (il titolo), *Note* (la nota su una riga, tagliata con i puntini, intera nel tooltip), *Spec*, *Points* (`21/30/0`, in mono, ordinata per il totale), *Level* (solo con il contesto *Levelling*), *Updated*, *By*. All'inizio l'ordine è per *Updated*, la più recente in alto.
- **La scheda laterale** ([ui-style §9.6](ui-style.md#96-componenti), `Widgets.SideSheet`, 400 punti): la riga scelta la apre **accanto** all'elenco; sotto gli 880 punti di larghezza copre la pagina, e la croce torna all'elenco (**cambiato in M15.7**: prima il dettaglio stava sotto l'elenco, dove l'albero non ci stava). Ha il titolo, la spec, il contesto e l'autore, la nota, i punti e il livello, l'**albero disegnato in sola lettura** (tre colonne di caselle con le icone del client, il grado `3/5` in ogni casella, le linee dei prerequisiti, i talenti scelti in `accent`, gli altri attenuati; il tooltip è quello del gioco) e *Copy code* (il pulsante pieno della pagina: apre il riquadro di copia con il codice di Accord selezionato e "Ctrl+C to copy; guildmates open it with Open a code"). Nessun pulsante applica, salva o carica talenti, e nessun testo nomina o collega un sito o un altro addon (COM-05, COM-06, COM-09).
- **Senza albero** la scheda lo dice con parole semplici e mostra comunque nota e codice: il gioco non dà gli alberi della classe, il codice è di altri alberi (R28), o non ci sta.
- **Per tutti**: *Open a code* (pulsante di testo) incolla un codice di Accord e ne mostra l'albero, senza salvarlo; un codice di un'altra forma o rovinato dice perché.
- **Ufficiali**: *New build* (tonale nella barra degli strumenti; la finestra ha classe, spec, contesto, titolo, nota, il campo del codice, l'albero che si aggiorna mentre si incolla, gli avvisi delle regole di gioco e *Save*, il pulsante pieno, che con degli avvisi diventa *Save anyway* e chiede un secondo clic); in una build nuova la classe segue il codice incollato e la spec l'albero con più punti, finché l'ufficiale non la sceglie. Sulla build scelta *Edit* (classe e contesto fermi, BLD-03) e *Remove* (con **Confirm**). Come nel manuale, *Cancel* con delle modifiche chiede **Confirm**, e se un altro ufficiale ha salvato nel frattempo la finestra lo dice e chiede *Save over it*; la finestra non si apre in combattimento. *Use my talents* riempie il codice con i talenti del personaggio, letti con `C_Traits` (sola lettura).
- Senza build: lo stato vuoto ("No builds for this class yet.", o "No build for this choice…" se la classe ne ha in altri contesti o spec) e, per gli ufficiali, *New build* sotto il testo. Un avviso `builds.new` (modulo `builds`, livello `normal`, spegnibile) per una build nuova della propria classe scritta da un altro negli ultimi 7 giorni.
- La pagina, a ogni apertura, chiede di nuovo la forma degli alberi (al login il client può non averli ancora pronti).

## 9. *What I share*, aspetto, diagnostica, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), con `ShareModel.Add` e `def.feature = "community"`:
  - **Rare sightings** / *Avvistamenti dei rari*: *members who chose to receive them*; "The rare's name, the zone name and the time. Never where you are in the zone.";
  - **Guild legacy** / *Storia della gilda* (`legacy`): *the whole guild*; "Guild firsts you were part of, with your name.";
  - **Bingo** (`bingo`): *the whole guild*, solo con la condivisione accesa; "Only when you complete a line or the card.";
  - **Quiz answers** / *Risposte ai quiz*: *the officer who runs the quiz*;
  - **Secret Santa** (`santa`): *the whole guild* per l'iscrizione e il desiderio; *the organizer* per la chiave;
  - per gli ufficiali, **Builds** / *Build* (`builds`), **Bounties** / *Taglie*, **Quiz results**: *the whole guild*.
- **Aspetto**: tutto secondo [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027) (Material 3, [ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)). Le pagine sono schede della riga di Community, senza un terzo livello: *Card* / *Bounties* del bingo e i filtri delle build e della storia sono chip-filtro. Ogni elenco a colonne è una `Widgets.DataTable` ordinabile; la storia è a card con *Sort by*. Al più **un pulsante pieno** per pagina o dialog (*Answer*, *Join*, *I did it*, *Copy code*, *New entry*, *Save*); le conferme sono dialog. Le icone sono di Material Symbols (§9.10), da confermare nel passo di ogni pagina e da aggiungere all'atlante con `tools/make_icons.py` (un'icona nuova vuole il riavvio del gioco): `visibility` (avvistamenti), (la storia usa icone già nell'atlante, §4.5), `grid_view` (bingo), `quiz`, `redeem` (Secret Santa), `account_tree` (build, aggiunta all'atlante in M15.7). M15.4 e M15.5 non hanno aggiunto icone: le pagine usano quelle già nell'atlante (`celebration` per il Secret Santa vuoto), così non serve riavviare il gioco. L'albero dei talenti usa le icone del client, non l'atlante. `Tests/test_ui_m3.lua` apre le pagine nuove.
- **`/accord debug`**: per ogni insieme il numero di record e i rifiuti per motivo; gli avvistamenti mandati, ricevuti, scartati (RARE-01) e i destinatari possibili; le voci della storia scritte ed evitate perché già arrivate; per i quiz le risposte ricevute e scartate; per il Secret Santa le chiavi in coda. Mai nomi, GUID, testi, risposte, chiavi o zone (SPEC-09 §6).
- **Demo** (M7.4, `Data/Demo.lua`, solo con `community` acceso): M15.2 quattro avvistamenti (uno morto); M15.3 dieci voci della storia (una nascosta per un ufficiale); M15.4 una scheda con un bingo, tre taglie (una con un vincitore); M15.5 due risultati di quiz e un evento del Secret Santa estratto; M15.6–M15.7 sei build (due da raid della classe del personaggio, quattro di altre classi e contesti). Nella demo nulla si manda.
- **Backup** (M7.5): i mazzi dei quiz e le chiavi del Secret Santa degli eventi non chiusi (§2.6), in `guilds[chiave].community`, con la loro regola di forma nella validazione di SPEC-11 §4.4; un import aggiunge ciò che manca e non cambia ciò che c'è. Un backup con questi campi resta del formato **2** (quello di M14.5) se un addon `v0.14` ignora un campo che non conosce; M15.5 lo controlla, e se il backup venisse rifiutato come "unusable" il formato diventa **3** (rifiutato come "newer", come in M14.5). **Controllato in M15.5**: la validazione della `v0.14` rifiuta in `guilds` ogni chiave che non conosce ("unusable", parte `records`), quindi un backup con `community` è del formato **3**, e un addon `v0.14` lo rifiuta come "newer"; senza `community` resta 2 (con i kudos) o 1.

## 10. Traffico

### 10.1 Stima

Per la gilda di 50 client di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Parte | Dove viaggia | Stima |
|---|---|---|
| Interruttori del giocatore, mazzi, avanzamento della scheda, avvistamenti ricevuti | da nessuna parte | 0 |
| `community` | `GUILD`, riepilogo `cm` | un record, scritto di rado: trascurabile |
| `RARE` | `WHISPER` a chi ha scelto | circa 130 B sul filo per destinatario, fino a 25: 3,3 KB per avvistamento dal mittente; al massimo 6 all'ora per mittente (circa **330 B/min** per un mittente attivo, sotto il limite del client più carico); per la gilda, con una decina di avvistamenti all'ora, meno di **15 B/min** per client |
| `legacy` | `GUILD`, riepilogo `lg` | una voce da 200 a 900 B, una per traguardo (al più 2–3 se le attese si incrociano); qualche voce alla settimana: trascurabile |
| `bingo` | `GUILD`, riepilogo `bg` | un risultato circa 150 B, solo per un bingo o la scheda piena; una taglia circa 500 B: meno di **2 B/min** |
| `QUIZ` | `GUILD` (domanda e fine), `WHISPER` (risposte e ricevute) | una domanda circa 250 B a tutti; 30 risposte da circa 100 B verso chi conduce e 30 ricevute da circa 60 B: chi conduce manda circa **1,2 KB/min** durante un quiz di 15 minuti, gli altri circa 20 B/min; un risultato circa 500 B |
| `santa`, `SANTA` | `GUILD` (riepilogo `ss`), `WHISPER` (chiavi) | un'iscrizione circa 250 B; una chiave circa 120 B; l'estrazione di 60 coppie circa 9 KB, una volta per evento (poche volte all'anno) |
| `builds` | `GUILD`, riepilogo `bd` | una build da 300 a 900 B; da 20 a 100 build scritte nei giorni: a gilda allineata trascurabile; un client nuovo le riceve una volta (da 7 a 60 KB) |
| Riepiloghi `cm`, `lg`, `bg`, `qz`, `ss`, `bd` | `HELLO`, `BHELLO`, `DIGEST` | 11 byte per autore che ha record di quell'insieme, più il nome del campo; solo da chi è nell'insieme (§2.2) |

**Misura di M15.2** (`Tests/test_rares.lua`, 50 client, 30 che hanno scelto, un avvistamento ogni 2 minuti per 45 minuti): un `RARE` è **91 B** sul filo; gli avvistamenti costano in media **20 B/min** per client e 46 B/min al mittente più attivo, con tutto il traffico a 57 B/min in media e 101 al massimo.

**Il primo scambio.** Il giorno in cui si accende `community` nessun record di M15 esiste: nascono dai clic e dagli eventi, sparsi nei giorni dopo. M15 **non si somma** ai primi scambi di M10–M14 e il limite **non sale** (COM-08): a gilda allineata la media al massimo **450 B/min** e il client più carico **2 KB/min**; per il primo scambio restano i tetti accettati con SPEC-10 Q26 e Q39 ([SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10)). Le build e la storia sono gli insiemi più grandi da ricevere per un client nuovo: se la misura di M15.6 supera quei tetti, si consegnano come il manuale ([SPEC-15](SPEC-15-guild-handbook-loot.md), una risposta su `GUILD` per tutti quelli che aspettano lo stesso autore, `g = 1`) invece che in whisper a ognuno.

### 10.2 I riepiloghi

Gli insiemi di M15 non esistono per nessun client già rilasciato (fino alla `v0.14.0`, e nemmeno nelle aste di M13.10 che usciranno con la `v0.15.0`): per la regola di SPEC-02 §4 ("un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente") hanno un tipo di riepilogo **loro**. E poiché ogni funzione si spegne da sola per la gilda (e gli avvistamenti anche per il giocatore, §2.2), **ogni insieme ha il suo** (COM-07):

| Insieme | `summary` in `Net/Store.lua` | Campo in `HELLO` e `DIGEST` | Campo in `BHELLO` (1 blocco) | Chiave dell'autore (proposta) | Nasce in |
|---|---|---|---|---|---|
| `community` | `"community"` | `cm` | `cmb` | `"=" .. GUID` | M15.2 |
| `legacy` | `"legacy"` | `lg` | `lgb` | `"!" .. GUID` | M15.3 |
| `bingo` | `"bingo"` | `bg` | `bgb` | `"*" .. GUID` | M15.4 |
| `quiz` | `"quiz"` | `qz` | `qzb` | `"?" .. GUID` | M15.5 |
| `santa` | `"santa"` | `ss` | `ssb` | `"@" .. GUID` | M15.5 |
| `builds` | `"builds"` | `bd` | `bdb` | `"<" .. GUID` | M15.6 |

I caratteri delle chiavi si confermano al passo tra quelli non usati (oggi `+ # % $ & ~ ^`). **Mai** il `summary = "extra"` del censimento, né `econ`, `bulletin` o `auction`. Ogni campo si manda **solo** se il client è nell'insieme (`Community.On`, §2.2), **anche vuoto**, così chi lo conosce si distingue da chi no; invio, richiesta e ritrasmissione sono quelli di SPEC-02 §4.2 e §4.3, come per `bt`. Il `HELLO` porta anche `rs = 1` (§3.3), che non è un riepilogo. I messaggi `RARE` e `QUIZ` (domande) non sono insiemi e non hanno riepilogo: chi arriva dopo non li riceve.

**Misura di M15.6** (`Tests/test_builds.lua`, `Tests/test_community.lua`): un ufficiale scrive 100 build mentre gli altri sono offline; più di un'ora dopo 8 client nuovi entrano e le hanno tutte in **105 s**, con **68 KB** in tutto (66 KB in `WHISPER`, 1,7 KB su `GUILD`); nella finestra di 45 minuti di §10.3 sono **151 B/min** in media per client e **1,4 KB/min** per il più carico, sotto i tetti del primo scambio di SPEC-10 Q39, quindi le build non servono consegnate come il manuale. Un client senza `community` non riceve nulla e ha i riepiloghi di prima. Un `BHELLO` di 1000 autori con tutti i riepiloghi, `bdb` compreso, è di **617 B** (limite 640).

**Misura di M15.5** (`Tests/test_quiz.lua`, `Tests/test_santa.lua`): un quiz di 15 domande con 10 giocatori nel simulatore (12 client): **150 risposte, tutte in `WHISPER` a chi conduce**, nessuna su `GUILD`; tutto il traffico in media **162 B/min** per client e **924 B/min** per chi conduce. Un Secret Santa con 5 partecipanti, uno che non si iscrive e un client senza `community`: le 4 chiavi tutte in `WHISPER` all'organizzatore e in nessun altro messaggio; ogni partecipante apre una sola coppia, la sua. Un `BHELLO` di 1000 autori con tutti i riepiloghi, `qzb` e `ssb` compresi, è di **605 B** (limite 640). La misura con 40 giocatori e 60 partecipanti di §10.3 resta per M15.8.

**Misura di M15.4** (`Tests/test_bingo.lua`, 50 client, 5 taglie, 20 risultati, 30 richieste e un premio): tutto il traffico è in media **80 B/min** per client e 90 B/min per il più carico; un `BHELLO` di 1000 autori con `bgb` è di **585 B**.

**Misura di M15.3** (`Tests/test_legacy.lua`): 42 client, un raid di 40 con 8 boss: **22 `REC` sul filo per 8 voci** (2,8 per boss, 5,2 KB in tutto), una sola voce per boss su ogni client; un `BHELLO` di 1000 autori con `lgb` è di **573 B**.

**Il `BHELLO`.** In M14.2 un `BHELLO` di 1000 autori con tutti i riepiloghi misurava **537 B**, e il limite è salito a **640 B** (SPEC-10 Q62, [SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi)); M13.10 ha aggiunto `aub`. I sei campi nuovi aggiungono circa 7 byte ciascuno. M15.2 rifà la misura con tutti i riepiloghi (`Tests/test_community.lua`) e ogni passo che aggiunge un campo la ripete: in M15.2, con `cmb` e `rs`, **561 B**, quindi Q75 per ora non serve. Se supera 640 B, si applica la proposta di SPEC-10 Q75: i campi dei blocchi degli insiemi con pochi autori (`cmb`, `qzb`, `ssb`) si mandano solo quando non sono vuoti, come `hb` del manuale; nessun riepilogo esistente cambia forma.

### 10.3 Misure

Ogni passo che scrive un insieme o un messaggio lo misura nel simulatore (`Tests/test_sync_sim.lua`, lo scenario di M10.8: 50 client, 45 minuti, accessi e uscite), con un carico più alto del reale: M15.2 un avvistamento ogni 2 minuti con 30 client che hanno scelto; M15.3 un raid di 40 con 8 boss (la misura dice anche quante voci si scrivono per boss: l'obiettivo è una); M15.4 20 risultati e 5 taglie con 30 richieste; M15.5 un quiz di 15 domande con 40 giocatori e un Secret Santa di 60; M15.6 100 build ricevute da un client nuovo. Il test fa rispettare i limiti di sopra e controlla che un client senza `community` (o una `v0.14.0` finta), o con una funzione spenta, non riceva né mandi nulla di quell'insieme oltre ai `REC` su `GUILD`, che ignora, e che i suoi riepiloghi di prima restino uguali a quelli di un client nuovo.

## 11. Che cosa resta fuori

- **Nessuna posizione** dei giocatori, nessuna mappa della gilda (nel backlog, e contro "posizioni esatte" di SPEC-00 §3), nessun avvistamento con coordinate.
- **Nessun premio** in oro o oggetti, nessuna scommessa, nessun gioco d'azzardo (Guild Games con poste restano fuori; senza poste sono nel backlog).
- **Nessun quiz** a tempo con classifiche tra gilde, nessuna risposta in chat letta dai membri senza l'addon (SPEC-10 Q70).
- **Nessun Secret Santa** con estrazioni tra gilde o con il regalo spedito da Accord.
- **Nessuna build applicata**, nessun pianificatore dei talenti completo, nessun collegamento ai siti, nessuna compatibilità con i codici di altri addon o siti, nessun talento di un'altra versione del gioco.

## 12. Test per passo

| Passo | File | Casi |
|---|---|---|
| M15.2 | `Tests/test_community.lua`, `Tests/test_rares.lua` | il record `G` solo da un ufficiale, una funzione sconosciuta ignorata; una funzione spenta per la gilda o per il giocatore esce dal suo insieme (il campo del riepilogo non parte, i `REC` si ignorano) e rientra; un avvistamento arriva solo a chi ha scelto (criterio di uscita: i messaggi del simulatore), mai su `GUILD`, mai rimandato; nessun campo oltre la zona e l'ora (criterio: ogni messaggio guardato); dentro un'istanza nulla parte; *Share* e l'invio senza chiedere; ritmo, unione dello stesso raro, `dead` dopo `alive`; niente salvato; il `BHELLO` di 1000 autori con tutti i riepiloghi (§10.2); un client `v0.14` finto vede i suoi riepiloghi uguali e non riceve nulla; traffico; interruttore spento |
| M15.3 | `Tests/test_legacy.lua` | lo stesso traguardo visto da molti client è una voce (criterio), anche con le scritture incrociate; il primo resta primo (LEG-01) su ogni client; il gruppo di gilda sotto la metà non scrive; `max` e `prof` solo di prima mano; voce degli ufficiali, modifica, nascosta e non riscritta; nulla durante un incontro; ritmo; il limite di 500; traffico (quante voci per boss); interruttore spento |
| M15.4 | `Tests/test_bingo.lua` | la stessa scheda su ogni client della gilda senza record; la scheda si spunta da sola dagli eventi finti (criterio di uscita); la scheda scelta dagli ufficiali; il risultato solo con un bingo o la scheda piena, solo con la condivisione accesa; taglie, richieste e premi entro `max`; nessuna chiamata che sposta oro o oggetti (criterio: le funzioni di ECO-01 fanno fallire il test); conservazione; traffico; interruttore spento |
| M15.5 | `Tests/test_quiz.lua`, `Tests/test_santa.lua` | quiz: solo un ufficiale conduce; la risposta solo in whisper a chi conduce (mai su `GUILD`); una per account; giusta dopo la pulizia; la classifica uguale su ogni client; *Accept this answer*. Santa: un'iscrizione per account; la chiave solo all'organizzatore; ciclo unico, nessuno a sé stesso né al proprio alt; solo chi regala apre la sua coppia, gli altri e il destinatario no (criterio); un secondo `D:` o `P:` rifiutato, anche dall'organizzatore, e nessun *Draw again* (criterio); le chiavi cancellate dopo l'estrazione; annullare e i 30 giorni; traffico; interruttore spento |
| M15.6 | `Tests/test_builds.lua`, `Tests/test_talent_code.lua`, `Tests/test_talent_shape.lua` | un membro non scrive una build, anche contro un client falsificato (criterio); un codice scritto da Accord e riletto dà gli stessi talenti e lo stesso testo byte per byte (criterio), per ogni classe; un codice con il controllo sbagliato, un altro prefisso, posizioni fuori dagli alberi o non crescenti, oltre 51 punti; un'impronta diversa; la forma dal client finto e dalla tabella danno la stessa impronta; i limiti per classe, spec e contesto; due ufficiali che modificano la stessa build; traffico del primo scambio; interruttore spento |
| M15.7 | `Tests/test_builds.lua`, `Tests/test_ui_m3.lua` | un membro vede per prime le build da raid della sua classe e ne copia una (criterio); nessuna chiamata di §8.6 (criterio: le funzioni finte fanno fallire il test); nessun testo con un indirizzo o il nome di un altro addon nella pagina; *Open a code*; l'albero di un'altra classe senza icone; *Use my talents* in sola lettura; la pagina nei tre temi |

## 13. Cosa resta da verificare nel client

Nella prova di M15.8 (`docs/checklists/M15.md`):

- il criterio di uscita: un avvistamento arriva a un membro che ha scelto e non a uno che non ha scelto; una scheda del bingo si spunta da sola con una missione e un boss; un membro copia la build da raid di un ufficiale e un altro la apre con *Open a code* su un altro computer, con gli stessi talenti; la forma degli alberi dal client per la propria classe e per un'altra (R29), uguale alla tabella;
- `UnitClassification`, `UnitGUID` di un PNG e le barre dei nomi su Forever (valori segreti, R30); il nome della zona con `GetRealZoneText`;
- `ENCOUNTER_END` e `BOSS_KILL` in un raid e per un boss del mondo, il riconoscimento del gruppo di gilda (`UnitIsInMyGuild`), `PLAYER_LEVEL_UP` e `GetMaxPlayerLevel`, il massimo di 300 delle professioni, i traguardi del gioco (`CHAT_MSG_GUILD_ACHIEVEMENT`, il suo collegamento) se Forever li ha, gli eventi del mazzo del bingo;
- il quiz con due computer e un `/reload` in mezzo; il Secret Santa con tre account, una chiave arrivata con l'organizzatore offline;
- `C_Traits` e `C_Spell` per i talenti della propria classe e di un'altra (R29); che nessun talento cambi aprendo la pagina e copiando un codice; `/accord debug talents` per ogni classe giocata (come il client mette gli alberi: per spec, nella configurazione o in un albero solo; l'ordine dei tre alberi; se risponde per un'altra classe), con l'istantanea in `Tests/test_talent_shape.lua`;
- la riga di Community con le pagine nuove nel pannello stretto della finestra Gilda (*Altro*);
- l'aspetto delle pagine e delle finestre nei tre temi.
