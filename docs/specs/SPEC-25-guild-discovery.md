# SPEC-25: Scoperta delle gilde

Specifica della milestone M20 ([roadmap](../roadmap/M20-guild-discovery.md)): un giocatore **senza gilda** scopre una gilda da un giocatore che ne fa parte. Fa clic destro su quel giocatore e, se la sua gilda usa Accord, un pannello laterale mostra il **profilo pubblico** della gilda, che il GM e gli ufficiali scelgono in Accord. Il giocatore tiene l'elenco delle gilde che ha scoperto. Le **candidature** seguono in M22 ([roadmap](../roadmap/M22-guild-applications.md)) e hanno la loro parte in questa specifica, al §15 (scritto in M22.1). Il **catalogo delle gilde del reame**, che le gilde scelgono, segue in M24 ([roadmap](../roadmap/M24-realm-guild-catalogue.md)), al §16 (scritto in M24.1).

**Le decisioni del proprietario del 2026-11-30:**

1. **La regola della riservatezza resta.** "Nessun dato esce dalla gilda" ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md), [SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)) vale per tutto ciò che Accord ha oggi. M20 aggiunge **nuove schede di informazioni pubbliche**, prese da Guild Finder; è pubblico solo ciò che esse contengono. Roster, note, banca, like e ogni altro insieme restano privati. L'eccezione, stretta, è in [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md).
2. **Solo su richiesta.** Nessun canale pubblico e nessun catalogo condiviso di tutte le gilde: il profilo si chiede con il clic destro su un giocatore e viaggia in whisper di addon tra i due client. Il catalogo di Guild Finder sul canale nascosto non si porta (§12.2); il canale pubblico di OneForAll è stato rifiutato dal server e poi spento quando lo usavano in molti. **Da M24** (issue #530, [ADR 0044](../adr/0044-realm-guild-catalogue-by-proximity-no-channel.md)): una gilda **può scegliere** di essere chiesta da sola quando un giocatore senza gilda incontra un suo membro (§16); sempre in whisper, sempre senza canale.
3. **Due schede per chi non ha gilda:** *Discover*, la gilda del giocatore chiesto; *Discovered guilds*, le gilde chieste prima, tenute su questo computer.
4. **Nessun whisper diretto dal profilo.** Chi cerca una gilda non può sussurrare ai membri dal profilo. Il contatto passa dalla candidatura di M22, e rispondono gli ufficiali.
5. **Prendere tutto ciò che serve dai sorgenti di Guild Finder**, rifare la grafica nello stile di Accord e lasciare il vecchio repository come storia.
6. **Prima di tutto facile da usare.** Ogni vista nuova ha una revisione di accessibilità: contrasto, misura dei caratteri, tastiera, tooltip, schermi piccoli, stati vuoti chiari (§11).

Guild Finder (`azeroth-guild-finder`) è dello stesso proprietario e ha la stessa licenza (GPL-3.0): i suoi moduli si portano come copie adattate, con l'origine scritta in testa al file ([ADR 0018](../adr/0018-reuse-azeroth-guild-finder-foundations.md)). L'inventario di ciò che si porta e di ciò che no è al §12. M20 esce come `v0.20.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)).

**Interruttore.** Tutto M20 sta dietro l'interruttore `discovery` di `AzerothAccord/Core/Features.lua`, **acceso da M20.6**. Spento (come nei test e come fino a `v0.19.1`): nessuna voce nel menu, nessuna risposta a `GPROF`, nessuna pagina nuova, e il record `gprofile` non si scrive né si sincronizza.

**Criterio di uscita** (M20.6, nel gioco): un personaggio senza gilda fa clic destro su un membro di una gilda che usa Accord. Si apre un pannello laterale con il profilo che gli ufficiali hanno scelto, e nient'altro della gilda. La gilda compare poi in *Discovered guilds*. Il clic destro su un giocatore la cui gilda non ha Accord mostra ciò che dà il gioco e dice che dalla gilda non è arrivata nessuna risposta di Accord.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le scelte ancora aperte sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q141–Q180, e Q127 per la destinazione Personale senza gilda; le candidature di M22 Q224–Q229; il catalogo di M24 Q270–Q278), ciascuna con una proposta che si applica in attesa della risposta.

## 1. Principi

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| DIS-01 | **Solo le schede pubbliche escono** | Una risposta porta solo le parti del profilo accese dagli ufficiali (§3), costruite da un elenco chiuso di campi. Nessun altro insieme, nessun nome di membro, nessuna nota, nessun dato del roster (§6.5). |
| DIS-02 | **Solo su richiesta** | Il profilo parte solo come risposta a un `GPROF` arrivato in whisper; mai su un canale pubblico, mai senza una domanda, mai a più persone insieme. Da M24 la domanda può partire da sola, da un'unità, per le gilde che hanno scelto il catalogo (§16.4, CAT-01). |
| DIS-03 | **Solo in whisper** | Richiesta e risposta sono whisper di addon tra due client. Nessun canale nuovo, nessun inoltro a terzi; anche il catalogo di M24 (§16) passa solo in whisper. |
| DIS-04 | **Spento finché gli ufficiali non pubblicano** | Una gilda non ha profilo finché un ufficiale non lo pubblica; ogni parte ha il suo interruttore (§3.2). Senza profilo la risposta è `none`. |
| DIS-05 | **Scrivono il GM e gli ufficiali** | Il record `gprofile` si accetta solo da un ufficiale secondo il roster di chi lo riceve (NET-12), come il manuale (§4). |
| DIS-06 | **Nessun whisper ai membri** | Il pannello non offre mai *Whisper* né i nomi dei membri; il contatto è la candidatura di M22 (decisione 4). |
| DIS-07 | **Limiti a ogni lato** | Chi chiede e chi risponde hanno limiti per mittente e per destinatario (§6.3); una risposta non chiesta si scarta. |
| DIS-08 | **Ciò che si scopre resta qui** | *Discovered guilds* resta su questo computer e non si manda mai (§9.3). |
| DIS-09 | **Onesto quando non sa** | Senza risposta il pannello mostra ciò che dà il gioco e dice che non è arrivata nessuna risposta, non che la gilda non usa Accord (§7). |
| DIS-10 | **Accessibile** | Ogni vista nuova segue §11 e la revisione di accessibilità è nella PR del suo passo. |

## 2. Moduli e passi

| File | Contenuto | Passo |
|---|---|---|
| `Data/GuildProfile.lua` | l'insieme `gprofile`: campi, limiti, validazione (da `Data/Listing.lua` di Guild Finder), parti accese, l'elenco di controllo, la risposta filtrata, l'impronta (fatto in M20.2) | M20.2 |
| `Data/ProfileEnums.lua`, `Core/Normalize.lua` | gli elenchi chiusi (da `Data/Enums.lua`, gli stessi numeri, le etichette `GPROF_*` di Accord) e le lunghezze UTF-8 con le chiavi per ordinare (da `Core/Normalize.lua`, senza il suo hash: Accord ha `Core/Hash.lua`) (fatto in M20.2) | M20.2 |
| `Data/GuildStats.lua` | le statistiche dei 7 giorni dal roster e dagli account di Accord (da `Data/Stats.lua`, senza i token, §3.4) (fatto in M20.2) | M20.2 |
| `Data/Emblems.lua`, `Data/TabardParts.lua` | lo stemma: regole, catalogo dei pezzi del tabarro, strati (portati in M20.2; le texture `emblem_*` che gli strati nominano arrivano con il disegno in M20.3) | M20.2 |
| `UI/ProfileEditor.lua`, `UI/ProfileEditorModel.lua` | le pagine del profilo pubblico nella destinazione Ufficiali, l'elenco di controllo e l'anteprima dal vivo (da `UI/Editor*.lua`) (fatto in M20.3) | M20.3 |
| `UI/Emblem.lua`, `UI/EmblemDesigner.lua` | lo stemma disegnato e il suo editor, nello stile di Accord; le texture `Media/emblem_*` (fatto in M20.3) | M20.3 |
| `Net/Discovery.lua` | il messaggio `GPROF`: richiesta, risposta, limiti, attesa; la lettura di ciò che dà il gioco (§7) (fatto in M20.4) | M20.4 |
| `UI/DiscoveryMenu.lua` | la voce *Discover guild* nei menu delle unità e i ripieghi (§8) (fatto in M20.4; il pulsante della scheda *Discover* in M20.5) | M20.4 |
| `Data/Discovered.lua` | l'elenco delle gilde scoperte nel file personale (§9.3) (fatto in M20.5) | M20.5 |
| `Data/Applications.lua`, `Data/AppInbox.lua`, `Net/AppDelivery.lua` | le candidature: regole e copie di chi si candida, le copie degli ufficiali e i bloccati (`gapp`, `gblock`), il messaggio `GAPPLY` (§15, fatto in M22.1) | M22.1 |
| `Data/GuildLogo.lua`, `tools/logo_code.py` | il logo personalizzato (#401): il decodificatore rigoroso del codice, i rettangoli da disegnare, l'insieme `glogo`; il codificatore di riferimento (il convertitore web è sul sito dell'autore) (§3.8, §5.1, §6.7, [ADR 0041](../adr/0041-custom-guild-logo-web-converter-own-set-on-demand.md)) | #401 |
| `UI/Discover.lua`, `UI/DiscoveredGuilds.lua`, `UI/DiscoverModel.lua`, `UI/GuildPage.lua`, `UI/GuildPageModel.lua` | la casa senza gilda: la pagina della gilda (da `UI/GuildPage*.lua`; in M20.5 una colonna, da M20.7 la pagina di Guild Finder nei colori di Accord), l'elenco con i filtri (da `UI/FilterModel.lua`), il modello puro e la pagina *Public profile* dei membri (fatto in M20.5) | M20.5 |

## 3. Il profilo pubblico

### 3.1 Parti e campi

Il profilo è **un record** per gilda, diviso in **parti**. I campi vengono dall'annuncio di Guild Finder (riassunto e dettaglio uniti in un solo record) con gli stessi nomi brevi, così la validazione si porta quasi intatta. Il **nome della gilda** e la **fazione** non sono nel record: vengono dal gioco, sul client di chi risponde, e il pannello di chi chiede li confronta con ciò che dà il gioco quando ha un'unità (§6.4).

| Parte | Campi | Limiti (da Guild Finder) | Predefinita |
|---|---|---|---|
| **Identity** | `sub` sottotitolo; `emb` stemma (§3.5); `bg` banner della pagina (M20.7, §9.2) | `sub` ≤ 60 caratteri; `bg` intero 1–255 (nessuno = il predefinito) | accesa (è il minimo di un profilo) |
| **About** | `desc` descrizione; `lang` lingue (maschera, caselle di spunta, #395); `lang1` la lingua più bassa spuntata, scritta solo per i client fino a 0.23 (Q246) | `desc` ≤ 500 caratteri, ≤ 12 righe; 29 lingue dell'elenco chiuso (le nove di Guild Finder e venti di #406, Q247) | accesa |
| **Activity** | `pace` impegno (Casual, Softcore, Hardcore); `tags` 1–3 attività in ordine; `days` giorni (7 bit); `t0`, `t1` fascia oraria in minuti UTC (`t0 == t1` = tutto il giorno) | elenchi chiusi di `Data/Enums.lua` | accesa |
| **Recruitment** | `rec` stato (0 chiuso, 1 aperto, 2 solo alcune classi o ruoli); `want` classi e ruoli cercati `{ [classID] = maschera }` (0 = ogni classe); `newb` aperta ai nuovi giocatori | `want` ≤ 30 voci; combinazioni classe-ruolo possibili (Q151) | accesa |
| **Requirements** | `minL` livello minimo; `minI` livello medio degli oggetti minimo (0 = nessuno); `note` | `minL` 1–livello massimo; `minI` 0–999; `note` ≤ 120 caratteri | accesa |
| **Contact** | `disc` il solo codice d'invito di Discord | `^[A-Za-z0-9-]{2,32}$`; il prefisso `https://discord.gg/` sta nel codice di Accord, mai nei dati (regole dell'ADR 0023 di Guild Finder) | **spenta** |
| **Members** | le statistiche dei 7 giorni (§3.4), calcolate da chi risponde | solo numeri | **spenta** (Q146) |
| **Raids** | i progressi nei raid (§3.6), calcolati da chi risponde dai Primati della gilda | solo numeri | accesa (Q247) |
| **Numbers** | i numeri dell'attività (§3.7), sommati da chi risponde dall'insieme `gstats` | solo numeri | accesa (Q247) |

Campi di servizio: `pub` (maschera delle parti accese, §3.2), `on` (profilo pubblicato o no), `first` (prima pubblicazione: *Listed since*; resta per sempre, anche dopo un ritiro e una nuova pubblicazione, Q156), `upd` (ultima modifica del **contenuto**: pubblicare, ritirare o accendere una parte non la cambia, Q156), `v` (versione del formato, 1). Il campo `apps` (candidature aperte) è **riservato a M22**: questa versione lo conosce già (un booleano), così un client di M20 accetta i record di M22, ma non lo mette mai nella risposta. Ogni altro campo sconosciuto rende il record non valido, come negli altri insiemi.

Le **attività** sono le tredici di Guild Finder con gli stessi numeri; *Housing* (13) resta valida in un profilo ma l'editor non la offre finché la lista dei controlli di M20.6 non conferma che su Forever c'è (Q157).

**Il banner `bg`** (M20.7, Q148 deciso dal proprietario il 2026-12-02): l'indice di una delle immagini di `Data/Banners.lua` in cima alla pagina della gilda (§9.2). La validazione tiene ogni intero da 1 a 255, come il `LIM.BG` di Guild Finder, così una versione futura può aggiungere immagini; un indice che questa versione non conosce, o nessun indice, disegna il **predefinito** (nessuna immagine, la superficie della pagina). Un client fino a 0.21 non conosce il campo e rifiuta un record che lo porta (Q230).

**Lingua**: i testi (`sub`, `desc`, `note`) restano come li scrivono gli ufficiali, in una lingua sola e senza traduzione; le voci degli elenchi chiusi (lingue, attività, impegno, ruoli, classi) viaggiano come numeri e si mostrano nella lingua dell'interfaccia di chi guarda (Q149).

**Non si portano** i campi `cont` (personaggi da contattare: decisione 4 e DIS-06), `own` (proprietario dell'annuncio, inutile con la fiducia di Accord), `test` (annunci di prova del catalogo) e `srev`/`st` nel record (le statistiche si calcolano alla risposta, §3.4).

### 3.2 Gli interruttori delle parti

- Un interruttore **generale** *Public profile* (`on`), spento finché un ufficiale non pubblica (DIS-04, Q142). Spento: la risposta è `none` anche se il record ha i campi.
- Un interruttore **per parte** (`pub`), con le predefinite della tabella. *Identity* non si spegne: un profilo acceso mostra sempre almeno il nome e il sottotitolo o lo stemma.
- Una parte spenta **non entra mai nella risposta**: la risposta si costruisce copiando solo i campi delle parti accese da un elenco chiuso (`GuildProfile.Public(record)`), mai togliendo campi da una copia del record. Un campo nuovo aggiunto al record in futuro non esce finché non è nell'elenco (DIS-01). Il test di M20.2 lo prova con un record che ha ogni campo e ogni parte spenta.
- Spegnere il profilo non cancella i campi: l'editor li tiene per la prossima pubblicazione.

### 3.3 Dimensione e validazione

- **Validazione** come Guild Finder (`Listing.Sanitize*`, SPEC-03 §6 di quel progetto): solo i campi noti, tipi controllati, numeri riportati nei limiti, testi senza caratteri di controllo (tranne `\n` in `desc`), `|` sempre raddoppiato (nessun colore, link o texture), lunghezze in caratteri UTF-8, idempotente. Si applica al salvataggio, alla ricezione nella gilda e alla ricezione della risposta fuori dalla gilda.
- **Dimensione**: il record `gprofile` al più **2560 B** stimati con `Config.EstimateSize` (Q158: con ogni campo al massimo e una descrizione di 500 caratteri accentati M20.2 ha misurato **2147 B**, sopra i 2048 B scritti in M20.1); oltre, il salvataggio risponde `size` e chi riceve rifiuta il record. La risposta `data` (§6.1), con le statistiche, resta sotto **2,5 KB** prima della compressione (misurata in M20.2: circa **2,4 KB** nel caso peggiore, con `g`, `f` e il tipo del messaggio): 10–12 pezzi da 255 byte nel caso peggiore, 4–6 di norma (Deflate oltre 120 byte).

### 3.4 Le statistiche dei 7 giorni (parte Members)

Da `Data/Stats.lua` di Guild Finder, ma **senza i token anonimi** `GTOK`: Accord sa già quali personaggi sono dello stesso account dall'elenco reciproco del record `accounts` ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)).

| Campo | Significato | Fonte |
|---|---|---|
| `m` | membri totali | `GetNumGuildMembers()` |
| `a7` | personaggi attivi: online ora o usciti da meno di 7 giorni | il roster (`GetGuildRosterLastOnline`) |
| `u7lo`, `u7hi` | giocatori unici attivi, come intervallo | gli account di Accord tra i personaggi attivi: ogni account conta una volta; i personaggi attivi senza Accord contano da 1 (in basso) a ciascuno (in alto) |
| `max` | personaggi attivi al livello massimo | il roster e il livello massimo del client |
| `cls` | distribuzione delle classi tra gli attivi `{ [classID] = n }` | il roster |

- Si calcolano **sul client che risponde**, dal suo roster, al più una volta all'ora (la copia resta in memoria), e viaggiano solo nella risposta: il record `gprofile` non le porta e non cambia ogni giorno (Q146).
- Solo numeri: mai un nome, un GUID, un'ora d'accesso o un account. Con meno di **5 personaggi attivi** la parte non esce (in una gilda piccola i numeri direbbero chi gioca): il pannello di chi chiede non mostra la sezione, e solo l'anteprima degli ufficiali lo dice (*Fewer than 5 members active in the last 7 days: the statistics are not sent*, Q160).

### 3.0 Lingue e stato del reclutamento nell'editor (#395, #406)

- **Lingue**: caselle di spunta, quante se ne vuole, **nessuna lingua principale**; l'ordine è la lingua del gioco prima, poi le altre per nome nella lingua di chi guarda, *Other* in fondo. Le lingue sono 29: le nove di Guild Finder (indici 1-9, *Other* è la 9) e venti nuove dopo (svedese, danese, norvegese, finlandese, olandese, ucraino, turco, ceco, slovacco, rumeno, greco, filippino, bulgaro, serbo, croato, malese, indonesiano, giapponese, sloveno, vietnamita; Tagalog e Filipino sono una voce, decisione del proprietario). La pagina mostra le lingue come tag con il nome; l'anteprima con le sigle (`SV`, `FIL`…). I menu a tendina delle lingue (filtro di *Discovered guilds*, modulo di candidatura) seguono lo stesso ordine e si cercano scrivendo (#406). Un indice o un bit sconosciuto (di un client più nuovo) viene tolto da chi legge: restano le altre lingue e il resto del profilo.
- **Stato**: l'editor offre solo **Recruiting** e **Not recruiting**, con le icone. Il badge che vedono gli altri ha tre colori (proprietario, 2026-12-02): **verde** aperto (`rec = 1`, "Any class" con tutti i ruoli o ogni classe con tutti i suoi ruoli), **giallo** aperto solo ad alcune classi o ruoli (`rec = 2`, derivato dalla griglia), **rosso** chiuso (`rec = 0`); ogni badge ha l'icona (`check_circle`, `filter_alt`, `close`) e la parola, mai il colore da solo. *Not recruiting* nasconde la griglia.
- **Looking for**: le colonne sono **Tank, Healer, DPS** con le icone dei ruoli (DPS accende i bit mischia e distanza che la classe può giocare); accanto a ogni classe le icone delle specializzazioni che quei ruoli vogliono dire, le stesse delle Build. Il record non cambia: le specializzazioni si mostrano soltanto (Q246).

### 3.5 Lo stemma

Il motore di Guild Finder (`Data/Emblems.lua`, `Data/TabardParts.lua`, `UI/Emblem.lua`, SPEC-08 §2 di quel progetto): lo stemma è fatto con i **pezzi del tabarro del gioco** (sfondo, bordo, emblema, ognuno con il suo colore), indicati per **indice del catalogo**, mai copiati nell'addon.

- `emb = { t = 1 (dal tabarro) o 2 (disegnato), e, b, g = indici 0–1023, ec, bc, gc = colori 0–0xFFFFFF }`, meno di 48 byte.
- **Dal tabarro** (preferito): `C_GuildInfo.GetGuildTabardInfo("player")` (nel dump, con l'unità facoltativa) al momento della modifica; niente cambia da solo quando il tabarro cambia, l'editor lo propone.
- **Disegnato**: l'editor dello stemma (`UI/EmblemDesigner.lua`), rifatto nello stile di Accord: sfondo, bordo (stile e colore), emblema (pagine di 16 pezzi e colore), *Random*, *Reset*; *Done* passa lo stemma alla bozza, *Cancel* ed `Esc` non cambiano nulla. Un profilo nuovo parte con lo stemma del tabarro se il gioco lo dà (Q163).
- **Ripieghi**: un pezzo che il client di chi guarda non carica diventa il bordo disegnato dall'addon o l'iniziale della gilda; uno stemma non valido diventa lo stemma predefinito. Le texture dei bordi e dei simboli di Guild Finder (`Media/emblem_*`, nostre, GPL-3.0) si portano. Nelle liste, nell'editor e nell'anteprima lo scudo sta nel contenitore di [ui-style §9.3](ui-style.md#93-forme) con i colori del tema (Q163); sulla **pagina della gilda** (§9.2, M20.7) lo stemma grande (150) ha la cornice metallica e il lucido di Guild Finder (`emblem_frame`, `emblem_gloss`), come il proprietario l'ha approvato il 2026-12-02.
- **Il logo personalizzato** (#401, §3.8), quando la gilda ne ha uno valido e chi guarda non ha spento i loghi, si disegna al posto dei pezzi del tabarro nello stesso scudo; altrimenti si vede lo stemma di sopra.

### 3.6 I progressi nei raid (parte Raids)

Issue #399 (proprietario, 2026-12-02: tutti i raid, la data della prima uccisione di ogni boss, mai nascondere i numeri). **Nessun dato nuovo**: la prima uccisione di un boss di raid è già nei **Primati** della gilda (SPEC-19 §4, `L:boss:<encounter>`: un membro con Accord che era nel gruppo, con almeno metà del gruppo nella gilda, la scrive una volta con il giorno e i nomi dei membri presenti).

- Chi risponde (§6.2) legge la sua copia dei Primati (`RaidProgress:Current`, in memoria un'ora) e tiene i boss della tabella dei raid del gioco base (`Data/RaidProgress.lua`: Molten Core, Onyxia, Blackwing Lair, Zul'Gurub, Ruins e Temple of Ahn'Qiraj, Naxxramas, con gli id di `ENCOUNTER_END` [da verificare su Forever]) con **almeno due membri della gilda** nella voce, non nascosti da un ufficiale (Q248).
- La risposta porta `rp` = terne di numeri `{ encounter, giorno, membri }` (giorno = giorni dal 2024-01-01 UTC): **mai un nome**, né i membri né chi ha scritto la voce. Chi riceve tiene al più 100 terne di interi, ognuna una volta, nessun giorno dopo domani.
- La card **Raid progress** della pagina: una riga per raid, il contenuto più recente in alto, il nome del raid del client (`GroupActivities:Name`), `x/y` boss, una barra sottile, `check_circle` quando è completo; nel tooltip ogni boss con il giorno della prima uccisione e quanti membri c'erano, o *not yet*; sotto, *Latest first kill* e da dove vengono i numeri. I nomi dei boss sono quelli inglesi della tabella.
- Senza i Primati accesi (Community) la parte non ha dati e la card non c'è.

### 3.7 I numeri dell'attività (parte Numbers)

Issue #400 (proprietario, 2026-12-02: totali e ultima settimana, mai nascondere i numeri, dire da quanti membri vengono). Ogni personaggio con Accord conta **ciò che fa lui** (`Data/GuildActivity.lua`, Q249):

| Contatore | Che cosa conta | Massimo al giorno |
|---|---|---|
| `dn` | una visita a un dungeon con almeno un boss ucciso | 30 |
| `bg` | un campo di battaglia vinto dalla fazione del personaggio | 50 |
| `pk` | uccisioni onorevoli fuori dai campi di battaglia | 500 |
| `qt` | missioni consegnate | 300 |
| `gr` | un gruppo con almeno un giocatore fuori dalla gilda, una volta per gruppo | 60 |

- Il personaggio tiene i conti in **un record suo** dell'insieme nuovo **`gstats`** (id = il suo GUID, scritto solo da lui; `s` primo giorno contato, `d` giorno del secchio più nuovo, `t` i cinque totali, `w` sette giorni × cinque, interi uniti da virgole; ≤ 384 B), sincronizzato **solo dentro la gilda** con un riepilogo suo (`gt`, `gtb` nel `BHELLO`, prefisso `)`, 4 blocchi, `sparse`). Si scrive al più ogni **mezz'ora**, mai in combattimento o durante un boss, e all'uscita; un record non scritto da 60 giorni se ne va.
- Chi risponde somma i record dei personaggi del roster (`GuildActivity:Current`, in memoria un'ora): `gs = { w = 5 somme degli ultimi 7 giorni, t = 5 totali, n = account che hanno contato, s = primo giorno }`. Chi riceve tiene solo interi entro i limiti.
- La card **Activity numbers**: cinque riquadri con l'icona, il numero dei 7 giorni grande e il totale piccolo; sotto *From N members with Accord, counting since <giorno>*.

### 3.8 Il logo personalizzato (#401)

Decisione del proprietario del 2026-12-02 (sostituisce il catalogo di loghi della prima versione dell'issue; l'immagine di NEBULA era solo un esempio): il GM e gli ufficiali mettono **una loro immagine** nello scudo dello stemma. Un addon non legge file e non decodifica immagini, quindi l'immagine diventa un **codice di testo** fuori dal gioco ([ADR 0041](../adr/0041-custom-guild-logo-web-converter-own-set-on-demand.md)).

**Il convertitore web**: dal 2026-12-02 è il tool *Create guild emblem* (*Crea emblema gilda*) del sito dell'autore (`https://finland6738.github.io/en/tools/wow-guild-logo/`, repository `Finland6738.github.io`, specifica `docs/specs/wow-guild-logo.md` di quel repository, interfaccia nelle nove lingue del sito); lo linka la wiki inglese, **mai l'addon**. Il vecchio indirizzo `https://finland6738.github.io/azeroth-accord/emblem/` (la cartella `site/` di questo repository, pubblicata dal workflow `Pages`) ora rimanda lì. Nessun CDN, nessun dato personale, nessuna richiesta di rete fatta dal tool: l'immagine resta nel browser. Il GM trascina un'immagine (PNG, JPG, WebP, al più 4096 pixel per lato), sceglie **Whole image** (contenuta), **Fill the shield** (coperta) o **Centered** (intera in un riquadro più piccolo al centro dello scudo), se le zone trasparenti diventano **nere o bianche**, il **dettaglio** (larghezza della griglia, 16–192 celle, al massimo di base) e quanti colori (2–255, al massimo di base), vede l'anteprima nello scudo come la disegna Accord (pagina della gilda alla misura vera e ingrandita, e liste) e copia il codice.

**L'algoritmo** (lo stesso in `src/scripts/guild-logo.ts` del sito e in `tools/logo_code.py`, il riferimento; `npm run logo:check` del sito rifà le immagini di prova di `Tests/fixtures/logo_codes.lua` e deve dare le stesse celle):

| Passo | Regola |
|---|---|
| Griglia | **scalabile** (proprietario, 2026-12-02: "il massimo possibile"): **W × altezza(W) celle quadrate** sopra il riquadro dello scudo di `Media/emblem_field.tga` (x 21–107, y 8–124 su 128), W da **16 a 192**, altezza(W) = ⌊W · 116 / 86 + 0,5⌋ (al più **192 × 259**). La forma dello scudo è la tabella `ROWS`: per ognuna delle 116 righe di pixel del riquadro, i pixel tagliati per lato (misurata sulla texture); la cella (x, y) è dentro quando il centro della sua colonna, (x + 0,5) · 86 / W, sta entro la riga di pixel del suo centro; fuori, le celle sono **vuote** (indice 0) |
| Campionamento | l'immagine si adatta al riquadro (coperta, contenuta, oppure *Centered*: contenuta in un riquadro al 72 % dello scudo, alzato del 5 % della sua altezza); ogni cella è la media di 4 × 4 punti, ognuno il pixel più vicino sopra lo sfondo scelto (nero o bianco) |
| Colori | **median cut** fino al numero scelto (al più **255**); ogni cella prende il colore più vicino; la tavolozza tiene solo i colori usati, nell'ordine in cui compaiono (lettura da sinistra a destra, dall'alto) |
| Disegno | Accord disegna **una texture di un colore per rettangolo** (le corse di un colore in una riga, unite con la stessa corsa nelle righe sotto), **mai più celle dei pixel fisici dello scudo**: la griglia si ricampiona alla larghezza in pixel dello scudo (ogni cella prende la cella sotto il suo centro) e, se servono più di **3000** texture, ancora più stretta del 15 % alla volta. Il codice quindi non ha un limite di texture: lo ha il disegno |
| Carico | versione (**2**), W (16–192), n (1–255), n × (r, g, b), poi coppie (indice, lunghezza 1–255) sulle W × altezza(W) celle in ordine di lettura, poi l'**Adler-32** di tutto (4 byte, big-endian) |
| Codice | `ACL2:` + Base64 di **zlib** (RFC 1950) del carico; al più **15000 caratteri** (un messaggio di Accord ne porta 16384 byte, `Codec.MAX_DECODED`: il logo viaggia da solo, §5.1, §6.7); spazi e a capo si ignorano. Un codice più lungo il convertitore lo rifà con meno colori (× 3/4, fino a 16), poi con una griglia più stretta (W − 16) e i colori chiesti, finché ci sta, e lo dice |

Misure (i test, `Tests/test_guild_logo.lua`): la stella dei test a 64 × 86 è **925 caratteri** e 538 rettangoli; una foto a 96 × 129 con 64 colori **3657 caratteri** e 1648 rettangoli; una foto a **192 × 259 con 255 colori** **10957 caratteri** e 4236 rettangoli, che Accord disegna con circa 2800 texture sulla pagina della gilda (150 punti) e con una griglia di 18 × 24 nelle righe delle liste (28 punti). Il logo di NEBULA ritagliato a 96 × 130 con 64 colori è circa 2500 caratteri e 1165 rettangoli.

**In Accord** (`Data/GuildLogo.lua`): la validazione è rigorosa e rifiuta con un motivo ogni altra cosa: prefisso, alfabeto e lunghezza del Base64, zlib, misura del carico, Adler-32 (`checksum`), versione, larghezza 16–192, tavolozza 1–255, indici entro la tavolozza, corse che coprono esattamente le celle della griglia, nessuna cella piena fuori dallo scudo (`outside`). Il codice è **solo colori di pixel**: nessun file, nessun testo mostrato, niente che si esegua. `GuildLogo.Placed(logo, misura, scala)` dà i rettangoli in unità dell'interfaccia **agganciati ai pixel fisici** (`scala`: pixel per unità, da `Theme.PixelSize`), uguali su ogni client con lo stesso schermo (bordi condivisi tra rettangoli vicini); `UI/Emblem.lua` li disegna con `SetColorTexture` da un **pool** della cornice (un nuovo disegno non crea texture), sopra il campo dello scudo tinto del colore più usato dal bordo del logo, e sotto il lucido e la cornice metallica sulla pagina della gilda. Un codice non valido, o nessun codice, disegna lo stemma di §3.5.

**Nell'editor** (pagina *Identity*, sotto lo stemma): *Custom logo* con un'anteprima a 64, una casella dove incollare il codice, *Save logo*, *Remove logo* (al secondo clic), la riga di stato (valido con misura in pixel e colori, oppure il motivo del rifiuto) e la riga *To make a code, use the logo converter on the author's site: see the Guild Discovery page of the wiki* (nessun link nell'addon). Il logo **non è nella bozza**: *Save logo* scrive subito il suo record (§5.1); l'anteprima grande a destra mostra il logo salvato, cioè quello che riceve chi è fuori.

**Chi guarda** (Q258): l'impostazione per ogni giocatore **Show custom guild logos** (*Settings → Appearance*, `account.settings.logos`, **accesa**). Spenta, ogni gilda mostra lo stemma normale, il client non chiede i loghi a chi è fuori dalla gilda (§6.7) e l'editor lo dice. La modalità colore *Normal* non cambia: il logo ha i suoi colori, come lo stemma.

## 4. Chi lo scrive

- **Il GM e gli ufficiali** (`Store`: autorità NET-12 come `guildcfg` e le pagine del manuale; un record di un altro autore si rifiuta con `authority`). Non si sceglie un grado di scrittori come nel manuale: il profilo è la faccia pubblica della gilda (Q141). Al più **20 revisioni di un autore all'ora**, come le build di gilda: chi scrive lo sa prima di salvare (`rate`), chi riceve rifiuta le altre (Q155). Il controllo dell'elenco vale anche nei dati: *Publish* di un profilo incompleto risponde `incomplete`, e un profilo pubblicato non si salva incompleto (`GuildProfile.Missing`).
- **Dove**: una sezione *Public profile* nella destinazione Ufficiali, con le pagine dell'editor di Guild Finder (*Identity*, *About*, *Activity*, *Recruitment*, *Requirements*, *Contact*) e una pagina *Publish* con gli interruttori delle parti (§3.2) e l'**elenco di controllo** (sottotitolo, descrizione di almeno 30 caratteri, lingua principale, impegno, da 1 a 3 attività, "Looking for" o reclutamento chiuso, codice Discord valido se c'è). *Publish* è attivo solo con ogni voce obbligatoria a posto; in modifica diventa *Save changes*, attivo solo se qualcosa è cambiato.
- **La bozza** resta sul computer dell'ufficiale (`AzerothAccordCharDB.gprofileDraft`, per gilda, Q161) e non si manda; solo *Publish* e *Save changes* scrivono il record, con contenuto, parti e pubblicazione in **una revisione** (`GuildProfile:Commit`, Q162). Gli interruttori delle parti stanno nella bozza; *Take back* (al secondo clic) ritira il profilo e tiene i campi. Un salvataggio di un altro ufficiale nel frattempo si dice per nome: *Save over theirs* tiene la bozza, *Discard changes* mostra la sua versione.
- **L'anteprima dal vivo** mostra **esattamente** ciò che vedrebbe un giocatore fuori dalla gilda: è il pannello di §9.2 disegnato dalla risposta filtrata (`GuildProfile.Public`), non dal record. Il criterio di M20.3 è che anteprima e risposta di un client di prova coincidano campo per campo.
- Un membro vede il profilo pubblicato in sola lettura (con la scritta *This is what players outside the guild see*), anche spento (*Not published*): la destinazione Ufficiali è solo degli ufficiali, quindi questa vista arriva in M20.5 con il pannello di *Discover* (Q159).
- **Fatto in M20.3**: la pagina *Public profile* della destinazione Ufficiali (`UI/ProfileEditor.lua`, il modello `UI/ProfileEditorModel.lua` portato da `UI/EditorModel.lua` di Guild Finder): un menu laterale con le sette pagine (*Identity*, *About*, *Activity*, *Recruitment*, *Requirements*, *Contact*, *Publish*) e il numero di ciò che manca in ciascuna, il modulo, e a destra l'anteprima (in una pagina stretta dietro il pulsante *Preview*). L'anteprima è `GuildProfile.Answer` del record che *Publish* scriverebbe: i test la confrontano campo per campo con la risposta che riceve un client di prova dopo il viaggio in CBOR e la validazione di chi riceve (`Tests/test_profile_editor.lua`). Nella modalità demo la pagina mostra un profilo inventato e non scrive nulla.

## 5. L'insieme `gprofile` nella gilda

- **Un record** per gilda, id `profile`, autore = l'ufficiale che lo ha salvato per ultimo; vince la `rev` più alta come ogni insieme.
- Si sincronizza **solo dentro la gilda**, come gli altri insiemi, con un **tipo di voci per autore suo** in `Sync.OWN` (proposta: `kind = "gprofile"`, campo `gp`, `gpb` nel `BHELLO`, prefisso `]`, 1 blocco, `sparse = true` come gli addon fissati: una gilda che non pubblica nulla non paga nulla). Mai in `c`, `ec`, `bt` né in un altro riepilogo; mai `"extra"`.
- Ogni membro con Accord ha così la copia che serve per rispondere (§6.2). Un client che non conosce l'insieme (fino alla `v0.19`) lo ignora.

### 5.1 L'insieme `glogo` (#401)

- **Un record** per gilda, id `logo`: `{ v = 2, c = codice }`, oppure `{ v = 2 }` quando un ufficiale toglie il logo. Lo scrivono e lo passano solo gli ufficiali (NET-12, `authorAny`, come `gprofile`), al più **10 revisioni di un autore all'ora**; chi riceve rifiuta un campo sconosciuto, un codice che non supera la validazione di §3.8 o non è già ripulito, e un record oltre **15360 B** (`Config.EstimateSize`).
- **Mai dentro `gprofile`**: il codice (fino a 15000 caratteri) supera da solo i 2560 B del record del profilo (Q158), e un client fino a 0.23 rifiuterebbe il record con un campo che non conosce (Q230). Un **tipo di voci suo** in `Sync.OWN`: `kind = "glogo"`, campo `lo`, `lob` nel `BHELLO`, prefisso `{`, 1 blocco, `sparse` (una gilda senza logo non paga nulla); mai `"extra"`. Il record viaggia **da solo** nel suo `REC` oltre 1024 B, come `BULK`: un messaggio solo per il logo (al più circa 11 KB codificati, 44 pezzi), separato dal resto della sincronizzazione.
- Misura: salvare il logo della stella (925 caratteri) ha mandato **1111 B** in 5 messaggi sul canale della gilda in una prova con tre client; il logo più grande dei test (10957 caratteri) è una risposta `logo` di **11056 B**, 44 pezzi.

## 6. La richiesta `GPROF`

### 6.1 Il messaggio

Un tipo nuovo di [SPEC-02 §2](SPEC-02-network-protocol.md#2-formato), solo `WHISPER`:

| `k` | Da → a | Campi |
|---|---|---|
| `ask` | chi cerca → il giocatore chiesto | `h` = impronta del profilo già tenuto per quella gilda (facoltativa), `n` = nome della gilda che il gioco ha dato per l'unità (facoltativo) |
| `data` | il giocatore chiesto → chi cerca | `g` = nome della gilda (dal gioco), `f` = fazione, `p` = il profilo filtrato (§3.2), `st` = statistiche se la parte è accesa, `rp` = progressi nei raid (§3.6) e `gs` = numeri dell'attività (§3.7) se le loro parti sono accese, `h` = impronta di `p`, `at` = `upd` |
| `same` | il giocatore chiesto → chi cerca | `h`, `st`, `rp`, `gs` (il profilo tenuto è ancora quello: il pannello aggiorna l'età, le statistiche, i raid e i numeri) |
| `none` | il giocatore chiesto → chi cerca | `g` (la gilda usa Accord ma non ha un profilo pubblicato) |

La richiesta non porta nulla di chi chiede: il nome del mittente lo dà il server.

### 6.2 Chi risponde

- **Il giocatore chiesto, e solo lui**, se ha Accord con `discovery` acceso, è in una gilda, non è in modalità demo e ha finito il primo scambio di sincronizzazione (altrimenti risponderebbe `none` per un record che non ha ancora). Nessun inoltro a un altro membro: chi cerca non conosce altri nomi, e un inoltro porterebbe il suo nome dentro la gilda (Q144).
- Risponde con `data`, `same` o `none`; con il record ma senza `on` risponde `none`.
- La risposta parte dalla coda di `Transport` con priorità `NORMAL`; una risposta che non è partita entro **20 s** si scarta (chi chiede ha smesso di aspettare). In combattimento e nel silenzio dei boss aspetta come ogni whisper.

### 6.3 Limiti

| Lato | Regola |
|---|---|
| Chi chiede | lo stesso giocatore al più una volta ogni **10 minuti** (prima si mostra la copia tenuta, con la sua età); al più **6 richieste ogni 10 minuti** in tutto, dove una richiesta senza alcuna risposta dal nome chiesto smette di contare dopo **2 minuti** (#472, review M-13; una risposta, anche scartata, la tiene contata per i 10 minuti, e lo stesso giocatore aspetta comunque 10 minuti); aspetta la risposta **15 s**; accetta una risposta solo dal nome a cui ha chiesto e solo entro **30 s** dalla richiesta; una risposta non chiesta si scarta. |
| Chi risponde | allo stesso mittente al più **una risposta ogni 10 minuti** (le altre richieste si ignorano in silenzio); al più **20 risposte `data` all'ora** e **40 risposte in tutto all'ora**, poi ignora in silenzio fino all'ora seguente; la quarantena dei mittenti che inondano di `Transport` ([SPEC-11 §6.3](SPEC-11-data-trust.md)) vale anche per chi non è nella gilda. |

Il silenzio non dice nulla a chi abusa; chi chiede onestamente vede la copia tenuta o il caso di §7. Il debug (`/accord debug`, Discovery) conta richieste, risposte e rifiuti per motivo, mai i nomi (Q145).

### 6.4 Trasporto e fiducia fuori dalla gilda

Oggi ogni messaggio porta la chiave della gilda e aspetta finché la gilda non è nota, e un mittente che non è nel roster si scarta ([SPEC-02 §5–§6](SPEC-02-network-protocol.md#6-fiducia-e-integrità)). Per `GPROF` soltanto:

- **In uscita**, la richiesta di chi non ha gilda parte **senza chiave di gilda** (non aspetta una gilda e si scarta se il personaggio entra in una gilda mentre aspetta); la risposta porta la chiave della gilda di chi risponde come ogni messaggio.
- **La grafia del destinatario** è quella che dà il menu (`Nome-Cognome` dal link della chat, il nome e il reame dell'unità) o quella scritta in `/accord guild`; per la risposta, il mittente che il gioco ha dato. Mai un nome tagliato. Il filtro delle righe "not found" e l'attesa di [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-destinatari-dei-whisper) valgono come per gli altri whisper.
- **In entrata**, `GPROF` è l'**unico tipo** accettato da un mittente fuori dal roster (da M22.1 anche `GAPPLY`, le candidature: §15.3, [ADR 0038](../adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md)): `ask` da chiunque (con i limiti di §6.3), `data`/`same`/`none` solo come risposta a una propria richiesta. Ogni altro tipo da fuori dal roster si scarta come oggi.
- **Ciò che non si può provare**: chi cerca non ha un roster, quindi non può controllare che il profilo l'abbia scritto un ufficiale; vede ciò che dice il client del giocatore chiesto. Quando ha un'unità, il nome della gilda della risposta si confronta con `GetGuildInfo(unità)` e una risposta di un'altra gilda si scarta; dalla chat (nessuna unità) il pannello scrive *Guild name as given by this player's Accord* finché un'unità non lo conferma (Q150).
- Nessuna richiesta tra fazioni diverse: un whisper non le attraversa; la voce del menu non compare per un giocatore dell'altra fazione (Q152).

### 6.6 Fatto in M20.4

`Net/Discovery.lua` (`ns.Discovery`), dietro l'interruttore `discovery` (spento):

- **Chi chiede**: `Discovery:Ask({ unit = … } | { name, server } | nome)` controlla l'interruttore, la modalità demo, la gilda (Q143), il giocatore stesso, la fazione dell'unità (Q152) e i limiti di §6.3, poi manda `ask` con `n` (la gilda che il gioco dà per l'unità) e `h` (l'impronta della copia tenuta di quella gilda) con `Transport` e l'opzione `guildless`: il messaggio non porta la chiave della gilda, non aspetta una gilda e si scarta se il personaggio entra in una gilda mentre aspetta. Dopo 15 s senza risposta la richiesta diventa *no answer* (§7). Una risposta conta solo dal nome chiesto (stessa grafia, "Nome Cognome" e "Nome-Cognome" sono uno, il reame del giocatore da un solo lato) ed entro 30 s; poi si rifà sicura: `GuildProfile.Sanitize` e l'elenco chiuso dei campi pubblici (`Discovery.CleanProfile`: mai `on`, `pub`, `apps`, l'autore o un campo sconosciuto), `GuildStats.ForAnswer` per le statistiche, l'impronta ricalcolata, il nome della gilda come testo semplice (al più 48 caratteri), la fazione uguale alla propria. Con un'unità il nome della gilda deve essere quello del gioco, altrimenti la risposta si scarta (Q150); senza unità la copia resta *non confermata* e la riga in chat lo dice. `same` vale solo per l'impronta mandata.
- **Chi risponde**: solo con `discovery` acceso, in una gilda, fuori dalla demo, e con il record già qui oppure 30 s dopo il proprio primo `HELLO` della sessione (`Sync:Settled`, Q169); da quel momento risponde `data` (con `g`, `f`, `p`, `st`, `h`, `at` di `GuildProfile.Answer`), `same` (stessa impronta) o `none`. Le statistiche si calcolano solo quando la parte Members è accesa. La risposta parte con priorità `NORMAL` e una durata di 20 s; i limiti di §6.3 sono contati per mittente (la grafia, in memoria) e per ora.
- **Ciò che arriva da fuori dal roster**: `GPROF` è l'unico tipo che un modulo accetta da un mittente che non è nel roster (gli altri moduli controllano il roster come prima); la quarantena di `Transport` per chi inonda il decodificatore vale per tutti i mittenti.
- **Mai salvato**: `Transport:SaveQueue` non tiene i messaggi `GPROF`; i limiti e le richieste restano in memoria; le copie ricevute restano in memoria (al più 100) finché M20.5 non le mette in `AzerothAccordPersonalDB.discovered` (Q168).
- **Ciò che si vede in M20.4** (con l'interruttore acceso, cioè solo nei test fino a M20.6): righe in chat per *Asking…*, il profilo ricevuto, `none`, nessuna risposta con ciò che dà il gioco e i limiti; il pannello arriva in M20.5 dal Bus `DISCOVERY_UPDATED` (Q167).
- `/accord debug`, sezione *Discovery*: richieste, rifiuti, risposte e scarti per motivo, ispezioni e copie tenute; mai un nome o una gilda.

### 6.7 Il logo su richiesta (#401)

Il logo non entra nella risposta `data`, che resta quella di §6.1 (fino a 3,3 KB, Q247). Viaggia a parte, solo quando serve:

| `k` | Da → a | Campi |
|---|---|---|
| `data`, `same` | il giocatore chiesto → chi cerca | in più `lg` = l'impronta del logo (8 esadecimali, `Hash.Fast` del codice), solo se il profilo è pubblicato e la gilda ha un logo valido |
| `lask` | chi cerca → il giocatore chiesto | `h` = l'impronta `lg` ricevuta; parte solo se chi cerca mostra i loghi (§3.8) e non tiene già quel logo |
| `logo` | il giocatore chiesto → chi cerca | `h`, `c` = il codice |

- **Chi risponde** manda `logo` solo a un mittente a cui ha risposto `data` o `same` **nell'ultimo minuto**, solo per l'impronta del logo che ha ora, al più **una volta ogni 10 minuti per mittente** e **20 all'ora** in tutto, poi silenzio (come Q145); la risposta ha una durata di 30 s. Senza profilo pubblicato non manda nulla.
- **Chi cerca** accetta `logo` solo dal nome chiesto, solo per l'impronta chiesta, entro 30 s dalla domanda; rifà la validazione di §3.8 e ricalcola l'impronta, poi tiene il codice con la copia della gilda (`lc`, `lh` in *Discovered guilds*, al file personale; alla lettura del file si fanno solo i controlli leggeri, il disegno decodifica tutto). Una risposta senza `lg` vuol dire che la gilda non ha più un logo: la copia lo perde. Con la stessa impronta il logo tenuto resta e non si chiede di nuovo.
- **Byte**: il logo della stella è **1012 B** codificati (4 pezzi da 255 B); una richiesta completa di chi è fuori, profilo e logo, ha mosso **1511 B** in 9 whisper nella prova a tre client (`Tests/test_guild_logo.lua`). Il caso peggiore, un codice di 4000 caratteri, sono circa 16 pezzi, sempre una volta per mittente ogni 10 minuti.
- **Client vecchi** (Q257): fino a 0.23 chi cerca legge un elenco chiuso e ignora `lg`; chi risponde scarta `lask` come un tipo sconosciuto (`kind`), in silenzio. Il logo non cambia né il record `gprofile` né la sua impronta, quindi le risposte di un membro con una versione vecchia restano le stesse.

### 6.5 Che cosa non si manda mai

- nessun nome, GUID, grado, nota, zona, livello o ora d'accesso di un membro, nemmeno di chi risponde (il suo nome chi cerca lo sa già);
- nessun record di un altro insieme (roster esteso, account, contatti, professioni, like, co-play, banca, eventi, manuale, missioni, gruppi, build…);
- nessuna parte spenta del profilo e nessun campo fuori dall'elenco chiuso di `GuildProfile.Public`;
- nulla di chi chiede entra in un record della gilda: la richiesta non si salva e si dimentica dopo i limiti di §6.3 (in memoria). Come una candidatura entra nella gilda è al §15 (M22.1).

## 7. Senza Accord: ciò che dà il gioco

Quando non arriva nessuna risposta entro 15 s, il pannello mostra ciò che il gioco sa del giocatore chiesto:

- **il nome della gilda** con `GetGuildInfo(unità)` (nel dump), subito, quando c'è un'unità;
- **i membri** (e i punti delle imprese, se maggiori di zero) con `C_PaperDollInfo.GetInspectGuildInfo(unità)` (nel dump è nel sistema `PaperDollInfo`, non una funzione globale: `achievementPoints`, `numMembers`, `guildName`, `realmName`; il globale `GetInspectGuildInfo` dei client più vecchi resta come ripiego), che chiede un'**ispezione**: solo se `CanInspect(unità)`, fuori dal combattimento, con la finestra d'ispezione del gioco chiusa e al più una ogni 10 s (Q153); `NotifyInspect(unità)`, poi `INSPECT_READY` con il GUID dell'unità entro 5 s, poi `ClearInspectPlayer()` solo se l'ispezione l'ha avviata Accord [verificare su Forever che `GetInspectGuildInfo` risponda per un giocatore di un'altra gilda];
- **lo stemma della gilda** con `C_GuildInfo.GetGuildTabardInfo(unità)`, se il gioco lo dà per un'unità diversa da `player` [verificare];
- la frase: *No answer from this player's Accord. They may not use Accord, or may be busy: ask again later or ask another member.* Il pannello non afferma che la gilda non usa Accord (DIS-09): un altro membro potrebbe averlo (Q144).

Dalla chat, senza un'unità, il gioco non dà la gilda per nome: il pannello lo dice (*Target this player to see their guild*). Accord non usa `/who` (`C_FriendList.SendWho`) per cercarla.

**Fatto in M20.4** (Q166): il nome della gilda e l'ispezione si leggono **al momento della richiesta**, mentre l'unità indica ancora il giocatore chiesto (dopo 15 s il bersaglio può essere cambiato), e si mostrano solo se la risposta non arriva. L'ispezione segue Q153: `CanInspect`, fuori dal combattimento, con `InspectFrame` chiuso, una ogni 10 s; `INSPECT_READY` vale solo con il GUID dell'unità chiesta e solo se l'unità indica ancora quel GUID; senza `INSPECT_READY` entro 5 s l'ispezione si chiude; `ClearInspectPlayer` solo per l'ispezione avviata da Accord. Lo stemma senza Accord resta per il pannello di M20.5 (`Compat.Guild.TabardInfo(unità)`).

## 8. La voce del menu

- **Dove**: *Discover guild* nei menu del clic destro su un giocatore: nel mondo e sul bersaglio, nel gruppo e nell'incursione, sul nome nella chat. Il gancio è **`Menu.ModifyMenu`** con i tag dei menu delle unità (proposta: `MENU_UNIT_PLAYER`, `MENU_UNIT_TARGET`, `MENU_UNIT_PARTY`, `MENU_UNIT_RAID_PLAYER`, `MENU_UNIT_FRIEND`, `MENU_UNIT_ENEMY_PLAYER` per la fazione propria) e i dati del contesto (`unit`, `name`, `server`).
- **[verificare su Forever]**: il dump non ha la tabella `Menu` (nessun `Menu.ModifyMenu`, nessun tag `MENU_UNIT_*`); ha però `UnitPopup_OpenMenu` e `DisplayUnitPopupTooltip`, che nel client moderno appartengono al sistema di menu dove vive `Menu`, caricato da un addon di Blizzard dopo l'esportazione del dump. M20.4 controlla `Menu and Menu.ModifyMenu` all'avvio e dopo `ADDON_LOADED` di `Blizzard_Menu`; i nomi dei tag si leggono nel gioco ([SPEC-10 R47](SPEC-10-risks-open-questions.md)).
- **Quando compare**: solo se il personaggio **non ha gilda** (Q143), il bersaglio è un altro giocatore della propria fazione e `discovery` è acceso. La voce chiama solo una funzione di Accord: nessun pulsante protetto, nessun cambio ai menu del gioco (niente `UIDropDownMenu_AddButton` né sostituzioni di `UnitPopup_*`, che rischiano taint).
- **Ripieghi**, sempre presenti anche quando il menu funziona:
  1. `/accord guild <nome>` (o `/accord guild` con un giocatore come bersaglio) chiede il profilo a quel giocatore;
  2. nella scheda *Discover*, con un giocatore come bersaglio, il pulsante **Discover <nome>'s guild**, aggiornato a `PLAYER_TARGET_CHANGED`.
- **Fatto in M20.4** (`UI/DiscoveryMenu.lua`): il gancio su `MENU_UNIT_PLAYER`, `MENU_UNIT_TARGET`, `MENU_UNIT_PARTY`, `MENU_UNIT_RAID_PLAYER`, `MENU_UNIT_FRIEND` e `MENU_UNIT_ENEMY_PLAYER` all'avvio, o all'`ADDON_LOADED` di `Blizzard_Menu` se `Menu` non c'è ancora; senza `Menu.ModifyMenu` non tocca nessun menu e `/accord debug` lo dice. La voce aggiunge un divisore e un pulsante che chiama solo `Discovery:Ask`. Con un'unità vale solo un altro giocatore (`UnitIsPlayer`, mai il giocatore stesso né una creatura) della propria fazione; il nome è quello intero di `UnitFullName` (nome e cognome o reame uniti dal trattino); dalla chat il nome viene da `chatTarget` o da `name` e `server` del contesto. Un'unità per cui il gioco non dà una gilda mostra la voce lo stesso (Q165). Il ripiego 1 è `/accord guild` (con l'interruttore spento il comando non esiste); il ripiego 2 arriva con la scheda in M20.5.
- **Fatto in M20.5** (`UI/Discover.lua`): il ripiego 2, il pulsante *Discover <nome>'s guild* sopra il pannello, aggiornato a `PLAYER_TARGET_CHANGED`, visibile con un giocatore della propria fazione come bersaglio; il suo tooltip dice perché non può chiedere; un giocatore chiesto da meno di 10 minuti mostra la copia tenuta (Q174).

## 9. La casa senza gilda

### 9.1 La navigazione

Senza gilda, Accord oggi non apre il pannello (`Shell:OpenView` stampa *You are not in a guild*). Da M20.5, con `discovery` acceso, `/accord`, il pulsante della minimappa e lo scomparto degli addon aprono la **finestra autonoma** con una barra ridotta (Q127, Q154):

| Destinazione | Pagine | Note |
|---|---|---|
| **Guilds** (*Gilde*) | *Discover*, *Discovered guilds*, *My applications* (M22.2, §15.8) | icona scelta in M20.5 tra quelle dell'atlante con la variante piena; da #529 l'**illustrazione di Guild Finder** del proprietario (§9.4) |
| **Personal** | le quattro pagine di [SPEC-23](SPEC-23-personal.md) | i dati sono già solo su questo computer (Q127) |
| Impostazioni | aspetto, lingua, visione dei colori, *What I share* | le impostazioni della gilda non ci sono |

Il centro notifiche e il riepilogo all'accesso restano della gilda (la cronologia è per gilda, Q132): senza gilda non ci sono avvisi. Entrare in una gilda riporta la barra di sempre al prossimo `GUILD_CHANGED`; uscirne porta questa.

**Fatto in M20.5** (`UI/Shell.lua`, Q173, Q175): `Shell.Guildless()` è vero senza gilda con `discovery` acceso; allora si mostrano solo le viste con `guildless = true` (*Discover*, *Discovered guilds*, le quattro pagine di Personale, le Impostazioni) e la barra è *Guilds* (icona `groups`), *Personal*, *Settings*. La riga di stato dice *No guild: discover one*; non si chiede il personaggio principale; uscire da una gilda con la finestra aperta mostra questa casa invece di chiudere la finestra. Le Impostazioni tengono la card dell'aspetto, *What I share* e *Info*.

### 9.2 La scheda Discover

**Da M20.7** (proprietario, 2026-12-02: "adatterei solo i colori, forma pulsanti lascia quello che c'è"; "i loghi come da immagine vanno bene"): la pagina è il **port della pagina della gilda di Guild Finder** (`UI/GuildPage.lua`, `UI/GuildPageModel.lua`, dal suo `UI/GuildPage*.lua` e dal mockup `02-guild-page.html`), con la stessa disposizione e soltanto i colori di Accord. Le funzioni restano quelle decise per Accord, elencate sotto.

- **Pagina sinistra** (`surface-1`): lo stemma grande con la cornice metallica (§3.5), il nome, il sottotitolo, i tag (lingue, fazione, impegno), lo spazio di *Apply* (il pulsante e la sua riga da M22.2, §15.8), *Contact* con il campo Discord (solo se la parte è accesa), *Listed since · Updated* e l'età della risposta.
- **Pagina destra** (`bg`): il **banner** (§3.1 `bg`; le sei immagini del generatore dei mockup di Guild Finder, disegnate da `tools/make_banners.py` con i loro colori, mai ricolorate; il predefinito è la superficie `surface-3` senza immagine) che sfuma nel colore della pagina. La card **Looking for** sta sopra il banner per 58 punti, `raised` con un anello `accent`. Sotto stanno due colonne: About e Activity a sinistra, Members e Requirements a destra (una colonna sola quando la pagina è stretta). Le due pagine scorrono con la rotella.
- **Colori** (token del tema attivo, mai esadecimali): pergamena → superfici; il rosso del pulsante principale → l'`accent` con il testo `on-accent`; il beige *tonal* → `secondary-container`; la card dorata → `raised` con l'anello `accent`; i tag → tinte `neon`, `ok`, `accent`; i giorni accesi → `accent`. La modalità colore *Normal* non cambia.
- **Pulsanti**: le pillole lucide di Guild Finder (`UI/Widgets/Gloss.lua`, le sue texture `pill*`): stessa forma, lucido e bordo, colori dai token.
- **Non si portano**: le righe dei contatti con *Whisper* (DIS-06, decisione 4) e il riquadro *How applying works*.

Il contenuto di ogni sezione resta quello di M20.5:

1. stemma (96 px), nome, sottotitolo, fazione, lingue, impegno; *Listed since* e *Updated*; l'età della risposta ("asked 3 minutes ago");
2. **Looking for**: il badge del reclutamento (verde, giallo, rosso, con l'icona e la parola, §3.0), le classi con le icone delle specializzazioni cercate cerchiate col colore del ruolo (*Any class* con le icone dei ruoli), la legenda Tank / Healer / DPS, e "They are looking for your class: Mage · DPS" quando classe e ruolo combaciano;
3. **About** e **Activity** (giorni e fascia oraria **nel fuso di chi guarda**, UTC in piccolo; *All day*). Da #397 le attività sono **badge colorati per tipo** (PvE, PvP, economia, vita sociale) con l'icona del glossario, senza i numeri 1-2-3: la prima è la più importante ed è un po' più grande (Q245); l'impegno ha una tinta per livello; i giorni accesi sono una tinta morbida con la lettera, quelli spenti solo il bordo;
4. **Requirements** con ✓ o ✗ per il personaggio collegato (livello, livello degli oggetti da [SPEC-23 §6.1](SPEC-23-personal.md#61-il-campo-il-del-record-accounts), nota); un dato che manca non mette né ✓ né ✗;
5. **Members** (se accesa): attivi in 7 giorni, giocatori unici come intervallo con la spiegazione nel tooltip, al livello massimo, e da #397 un **istogramma** dei personaggi attivi per classe (una barra per classe della fazione nel colore della classe con un leggero gradiente, l'icona della classe sotto, il conteggio e la quota nel tooltip; Q245);
5b. **Raid progress** e **Activity numbers** (se accese, §3.6 e §3.7), a tutta larghezza sotto le colonne;
6. **Contact** (se accesa): il link Discord in un campo di sola lettura che al clic seleziona tutto (*Press Ctrl+C to copy*); nessun nome, nessun *Whisper* (DIS-06);
7. il pulsante *Apply* nello spazio sotto i tag della pagina sinistra (M22.2, §15.8).

Stati: nessuna richiesta ancora (*Right-click a player and choose Discover guild*, con i ripieghi di §8); in attesa (*Asking <nome>…*, con il tempo); `none` (*<Gilda> uses Accord but has not published a profile*); nessuna risposta (§7); limite di §6.3 (la copia tenuta e *You can ask again in 6 min*).

**Fatto in M20.5** (`UI/Discover.lua`, `UI/DiscoverModel.lua`; Q174, Q178, Q180; il pannello `UI/ProfilePanel.lua` è stato sostituito in M20.7 dalla pagina sopra): il pannello era una colonna sola che scorre, disegnata da `ProfileEditorModel.Card` della risposta e da `DiscoverModel.Lines` (le righe dell'anteprima degli ufficiali più quelle di chi guarda: *Received …*, *They are looking for your class: Mage · Ranged DPS*, ✓ o ✗ con la parola e il valore del personaggio, *Guild name as given by this player's Accord* quando il gioco non ha confermato il nome). Il link Discord sta in un campo di sola lettura che si seleziona per Ctrl+C. Una richiesta nuova apre la pagina; un clic su una riga di *Discovered guilds* la apre sulla copia tenuta, con *Latest request* per tornare. La stessa colonna, senza i controlli di chi guarda, è la pagina **Public profile** della destinazione Gilda per i membri (Q159, Q180): *This is what players outside the guild see*, oppure *Not published*.

### 9.4 L'icona sullo schermo (#529)

Proprietario, 2026-12-03 (issue #529): un'icona rotonda, mobile e cliccabile, portata dalla notifica degli ufficiali di Guild Finder (`UI/Notify*.lua`) nei colori e con i widget di Accord (`UI/FloatIcon.lua`, il modello senza finestre `UI/FloatIconModel.lua`). Ha due facce e un client ne mostra al più una:

| Chi | Faccia | Numero sul badge | Clic sinistro | Clic destro |
|---|---|---|---|---|
| **senza gilda**, `discovery` acceso | l'illustrazione di Guild Finder (una torre con tre stendardi su verde acqua scuro, fornita dal proprietario, `Media/guild_finder_128`, ritagliata a cerchio) | le risposte alle candidature non ancora viste (`ApplyModel.Unseen`, §15.8) | apre *Guilds > Discover* | un elenco breve delle candidature del giocatore (le risposte non viste prima, poi le più nuove; al più 5), *Open my applications*, *Open Accord* |
| **GM e ufficiali**, `applications` acceso | lo stemma della gilda in miniatura (§15.9) | le candidature in attesa di risposta | apre o chiude la finestra di Accord | la lista rapida (§15.9) |

Un membro non ha nessuna faccia: il suo client non mostra mai l'icona.

- **Muoverla**: *Maiusc-trascina* (un trascinamento semplice non la sposta, come in Guild Finder); il posto si salva **per personaggio** (`char.ui.floatPos`, al centro a destra finché non si sposta) e l'icona resta dentro lo schermo.
- **In combattimento** è nascosta (`PLAYER_REGEN_DISABLED`) e torna alla fine (`PLAYER_REGEN_ENABLED`); la lista si chiude con lei.
- **Tooltip**: il titolo (*Guild applications* o *Guild Finder*), il numero (*Applications waiting for an answer: 2*, *New answers to your applications: 1*, o che non c'è niente), le tre azioni (clic sinistro, clic destro, *Shift-drag: move the icon*).
- **Impostazioni** (card *Notices*, per account): *Notification icon on screen* (`account.settings.floatIcon`, acceso) per chi ha una faccia; *Only when something is pending* (`account.settings.floatPending`, acceso) solo per gli ufficiali: l'icona degli ufficiali c'è solo mentre una candidatura aspetta, quella senza gilda c'è sempre perché è la porta di Guild Finder. Il suono di una candidatura nuova è l'uscita *Sound* del modulo *Applications* della stessa card (`account.settings.notify.apps.sound`, spento): nessun interruttore doppio.
- **La barra**: l'illustrazione è anche l'icona della destinazione *Guilds* della barra ridotta (§9.1), al posto del glifo `groups` ([ui-icons §5](ui-icons.md)); non si tinge mai (opaca all'80 % quando la destinazione non è scelta).
- **Il tooltip della minimappa** (`Shell.FillTooltip`) ha una riga per le risposte non viste di chi non ha gilda (*New answers to your applications: N*) e una per le candidature in attesa degli ufficiali (§15.9).
- **Da verificare nel gioco**: l'aspetto della texture e del cerchio alle piccole misure, Maiusc-trascina, il posto dopo `/reload` e con un'altra risoluzione, l'icona che sparisce e torna col combattimento.

### 9.3 La scheda Discovered guilds

- **Una riga per gilda scoperta**: stemma, nome, fazione, impegno, attività, reclutamento, requisiti soddisfatti o no, scoperta (data), aggiornata (età). Colonne ordinabili ([ui-style §9.9](ui-style.md#99-tabelle-sempre-ordinabili-proprietario-2026-11-27)); un clic apre il profilo tenuto in *Discover*; *Remove* toglie la riga (il secondo clic conferma).
- **Filtri** dal modello di Guild Finder (`UI/FilterModel.lua`): *Recruiting only*, *Looking for my class*, ruolo, *Requirements met*, *New player friendly*, lingua, impegno, attività, giorni, fascia oraria; tutti spenti di predefinito (l'elenco è corto e fatto da chi guarda); *Reset*.
- **Dove sta**: nel file personale `AzerothAccordPersonalDB` (`discovered`), per tutto l'account e per reame e fazione, perché non appartiene a nessuna gilda e *Delete guild data* non deve toglierlo; al più **100 gilde** (la più vecchia esce); una gilda non aggiornata da 30 giorni ha l'età nel colore di avviso. Non entra nel backup personale né in un'esportazione e non si manda mai (DIS-08, Q147).
- Si tiene solo la risposta filtrata, la sua impronta e le date; **non** il nome del giocatore chiesto.
- **Fatto in M20.5** (`Data/Discovered.lua`, `UI/DiscoveredGuilds.lua`; Q176, Q177): `AzerothAccordPersonalDB.discovered[id]` con l'id di `Discovery.GuildId` (reame, fazione, nome) = `{ g, f, r, p, h, at, st, got, found, confirmed }`; ogni voce letta dal file si rifà sicura; `Net/Discovery.lua` vi tiene le risposte (al posto della copia in memoria di M20.4, Q168). L'elenco mostra le gilde del reame del personaggio; i filtri sono a chip (*Recruiting only*, *Looking for my class*, *Requirements met*, *New player friendly*) e a menu (ruolo, lingua, impegno, attività, giorno, *dalle*, *alle*), con *Reset filters* e il numero delle gilde mostrate; l'ordine delle colonne si ricorda.

## 10. Traffico

- **Nella gilda**: un record `gprofile` (≤ 2,5 KB, Q158) su `GUILD` a ogni pubblicazione o modifica, poi come ogni insieme; il riepilogo `gp` costa 11 byte per autore solo nelle gilde che pubblicano (`sparse`). Il budget di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) non cambia. **Misura di M20.2** (`Tests/test_guild_profile.lua`): un salvataggio e una pubblicazione di un profilo completo vanno in un solo invio, **408 B in 2 messaggi** su `GUILD`; il `BHELLO` di 1000 autori con `gpb` 669 B (limite 720 B, Q117).
- **Fuori dalla gilda**: una richiesta è di circa 40 B; una risposta `data` di 1–2,5 KB (4–12 pezzi), `same` e `none` di circa 30 B. Nel caso peggiore un giocatore molto chiesto manda 20 risposte `data` all'ora: circa 50 KB/ora, 0,8 KB/min, sotto il limite del client più carico (2 KB/min) e solo per lui; chi chiede ha al più 6 richieste contate (§6.3): 6 ogni 10 minuti se rispondono, al più 6 ogni 2 minuti, tutte da un suo clic, se nessuna risponde.
- Nessun messaggio periodico: senza richieste M20 non aggiunge traffico fuori dalla gilda.

## 11. Accessibilità delle viste nuove

Ogni pagina nuova (editor del profilo, *Discover*, *Discovered guilds*) ha nella PR del suo passo una revisione con queste regole (l'editor del profilo: revisione di M20.3 in fondo al paragrafo):

- **Contrasto** di [ui-style §4.2](ui-style.md#42-contrasto) in tutti e tre i temi; testo su stemmi e immagini solo con il suo contenitore.
- **Mai solo il colore** ([ui-style §10.3](ui-style.md#103-mai-solo-il-colore)): ✓ e ✗ dei requisiti con l'icona e la parola, lo stato del reclutamento con il testo, la barra delle classi con il numero nel tooltip; nei modi rosso-verde e blu-giallo i segni di §10.
- **Misura dei caratteri**: mai sotto la scala più piccola di [ui-style §9.4](ui-style.md#94-tipografia); il pannello si legge alle scale dell'interfaccia del gioco tra 0,64 e 1,15.
- **Tastiera**: `Esc` chiude, `Invio` nella casella della ricerca e nei campi dell'editor conferma, `Tab` passa al campo seguente dell'editor; ogni azione ha anche un comando (`/accord guild`).
- **Tooltip** su ogni icona (classi, ruoli, attività, lingue scritte come `EN`, `IT`…), sull'impegno (la spiegazione) e sulle statistiche stimate.
- **Schermi piccoli**: il pannello e l'elenco funzionano a 1024 × 768 con la finestra più piccola; il testo lungo va a capo e la colonna scorre.
- **Stati vuoti chiari**: ogni vista vuota dice perché e qual è il passo seguente (§9.2, §9.3).

**Revisione di M20.3 (l'editor del profilo e lo stemma)**, fuori dal gioco:

- *Contrasto*: solo i token del tema (testo `text-1`/`text-2`/`text-3`, stati `ok`/`warn`/`err`, contenitori `surface-1`/`surface-2`); i soli colori fuori dal tema sono quelli dello stemma, che sono dati del profilo, e nessun testo ci sta sopra (l'iniziale ha il contorno). Nella modalità *Normal* della visione dei colori nulla cambia: i segni dei modi rosso-verde e blu-giallo vengono da `Theme`.
- *Mai solo il colore*: ogni voce dell'elenco di controllo ha l'icona e la parola (*done*, *to do*, *to fix*, *optional*); ogni pagina del menu ha il numero di ciò che manca; i ruoli hanno il nome sopra la colonna e la casella ha un tooltip (classe · ruolo · cercato o no, Q164); le caselle dei colori dello stemma dicono il colore nel tooltip.
- *Misura dei caratteri*: nessun testo sotto `Small` (11 punti); i testi lunghi vanno a capo.
- *Tastiera*: `Tab` passa al campo seguente della pagina (dall'ultimo torna al primo), `Maiusc+Tab` al precedente ([ui-style §9.19](ui-style.md)), `Invio` conferma il campo, `Esc` lascia il campo e chiude l'editor dello stemma senza cambiare nulla.
- *Tooltip*: il pulsante principale dice perché non si può premere; gli interruttori delle parti dicono che cosa contengono; le righe dell'anteprima con un significato in più (lingue, impegno, giocatori unici) hanno il loro.
- *Schermi piccoli*: sotto i 700 punti di larghezza l'anteprima va dietro il pulsante *Preview*; sotto i 620 il menu mostra solo le icone (il nome nel tooltip); il modulo e l'anteprima scorrono.
- *Stati vuoti*: un profilo nuovo dice *Not published yet*, ogni voce mancante ha *Go to …*, lo stemma che manca dice che si vedrà l'iniziale; il tabarro che il gioco non ha ancora mandato o che non c'è si dice.
- Da provare nel gioco (M20.6): le scale dell'interfaccia 0,64 e 1,15, i tre temi, 1024 × 768.

**Revisione di M20.5 (*Discover*, *Discovered guilds*, *Public profile* dei membri)**, fuori dal gioco:

- *Contrasto*: solo i token del tema (`text-1`/`text-2`/`text-3` sul contenitore `surface-1`, `ok`/`warn`/`err` per gli stati); nessun testo su uno stemma. Nella modalità *Normal* della visione dei colori nulla cambia: le icone dei segni sono quelle di sempre e i segni dei modi rosso-verde e blu-giallo vengono da `Theme`.
- *Mai solo il colore*: ogni requisito ha l'icona (✓ `check`, ✗ `close`) e la parola (*met*, *not met*), anche nella colonna *Requirements*; lo stato del reclutamento è scritto; la classe cercata ha l'icona e la frase; un'età vecchia (oltre 30 giorni) ha anche il tooltip che lo dice; il nome non confermato ha l'icona di avviso e la frase.
- *Misura dei caratteri*: nessun testo sotto `Small`; le righe lunghe del pannello vanno a capo e la colonna scorre con la rotella.
- *Tastiera*: `Esc` chiude la finestra; il campo Discord prende il fuoco, seleziona il link per Ctrl+C e `Esc` lo lascia; ogni azione ha anche un comando (`/accord guild`, `/accord`).
- *Tooltip*: il pulsante del bersaglio (che cosa fa, e perché non può chiedere), ogni chip e ogni menu dei filtri, *Remove* (il secondo clic conferma), ogni riga della lista (fazione, impegno, l'età vecchia, il clic che apre il profilo), le righe del pannello con un significato in più (lingue, impegno, giocatori unici, nome non confermato), il campo Discord.
- *Schermi piccoli*: il pannello è una colonna sola che scorre; i filtri vanno a capo in più righe; la tabella scorre e accorcia le colonne flessibili (il testo tagliato si legge nel tooltip della riga).
- *Stati vuoti*: *Discover* senza richieste dice come chiedere e i ripieghi; in attesa i secondi; *none*, nessuna risposta e il limite dicono perché e che fare; *Discovered guilds* vuoto dice come scoprire una gilda; con i filtri che nascondono tutto, *No guild matches the filters* e *Reset filters*; la pagina dei membri dice *Not published* e chi può pubblicarlo.
- Da provare nel gioco (M20.6): le scale dell'interfaccia 0,64 e 1,15, i tre temi, 1024 × 768, il fuoco del campo Discord.

**Revisione di M24.5 (*Find a guild*, la riga *Guild catalogue* di *What I share*)**, fuori dal gioco:

- *Contrasto*: solo i token del tema; il segmento è quello del kit (il segmento scelto ha il fondo `control-active` e la spunta), *Catalogue* è in `text-2`, la riga del conteggio in `text-3`. Nessun testo sugli stemmi.
- *Mai solo il colore*: *Catalogue* ha l'icona `campaign` **e** la parola, e il tooltip della riga la spiega; il segmento scelto ha la spunta; le gilde nuove sono una frase con il numero.
- *Misura dei caratteri*: nessun testo sotto `Small`; le frasi degli stati vuoti vanno a capo.
- *Tastiera*: `Esc` chiude la finestra, `PagSu` e `PagGiù` scorrono la tabella con il puntatore sopra; il segmento, i filtri e *Remove* si usano col puntatore, come le altre barre dell'addon; ogni gilda si può chiedere anche con `/accord guild Nome`.
- *Tooltip*: il titolo della colonna *Source* dice che cosa vuol dire la cella vuota; *Remove* dice che la gilda non torna da sola e che il clic destro la riporta; la riga di una gilda del catalogo dice perché è lì; *Load full profile* dice che cosa fa e, spento, perché (il tooltip compare anche da spento).
- *Load full profile*: icona **e** parole; l'esito è una riga di testo con l'icona (`schedule`, `warning`), mai il solo colore.
- *Schermi piccoli*: il segmento ha la sua riga sopra i filtri, che vanno a capo; con la finestra stretta le colonne fisse si restringono e il testo tagliato si legge nel tooltip. La colonna *Source* si aggiunge alle altre: **da provare nel gioco** a 720 punti e alle scale 0,64 e 1,15.
- *Stati vuoti*: nessuna gilda; nessuna gilda *Discovered*; nessuna dal catalogo; nessuna che passi i filtri (con *Reset filters*). Ognuno dice perché e il passo seguente.

## 12. Inventario di Guild Finder

### 12.1 Che cosa si porta

| Modulo di Guild Finder | Che cosa si prende | Dove va in Accord | Passo |
|---|---|---|---|
| `Data/Listing.lua` | modello dell'annuncio e validazione (`CleanText`, campi, limiti, Discord) | `Data/GuildProfile.lua`, un record solo invece di riassunto e dettaglio | M20.2 |
| `Data/Enums.lua` | lingue, attività, impegno, ruoli, combinazioni classe-ruolo | `Data/GuildProfile.lua` (o un `Data/ProfileEnums.lua`) | M20.2 |
| `Core/Normalize.lua` | `Utf8Len`, `Utf8Sub`, la normalizzazione per ordinare e cercare, dove Accord non l'ha già | `Core/` di Accord | M20.2 |
| `Data/Stats.lua` | calcolo degli attivi, del livello massimo e delle classi; l'intervallo dei giocatori unici | `Data/GuildStats.lua`, con gli account di Accord al posto dei `GTOK` | M20.2 |
| `Data/Emblems.lua`, `Data/TabardParts.lua` | regole, strati e catalogo dello stemma | gli stessi nomi in `Data/` | M20.2 |
| `UI/EditorModel.lua`, `UI/EditorSteps.lua`, `UI/Editor.lua` | i passi dell'editor, l'elenco di controllo, la bozza, l'anteprima | `UI/ProfileEditor.lua` e il suo modello, nella destinazione Ufficiali | M20.3 |
| `UI/Emblem.lua`, `UI/EmblemDesigner.lua`, `Media/emblem_*` | lo stemma disegnato e il suo editor; bordi e simboli nostri | `UI/` e `Media/` di Accord, nello stile di Accord | M20.3 |
| `UI/GuildPageModel.lua`, `UI/GuildPage.lua` | la pagina della gilda: "Looking for", requisiti per chi guarda, giorni e ore nel suo fuso, membri | `UI/Discover.lua` e il suo modello, senza contatti né *Whisper* | M20.5 |
| `UI/FilterModel.lua`, `UI/FilterPanel.lua`, `UI/BrowseModel.lua` (`Requirements`, `WantsClass`, `ToLocal`) | i filtri e i confronti | `UI/DiscoveredGuilds.lua` e il suo modello | M20.5 |
| `Locale/enUS.lua` | i testi delle parti portate | `Locale/enUS.lua` e `itIT.lua` di Accord | M20.2–M20.5 |
| `tools/probe` (`Checks_Tabard.lua`) | il modo di leggere i pezzi del tabarro nel gioco | la lista dei controlli di M20.6 | M20.6 |
| `Data/Applications.lua`, `Data/Inbox.lua`, `Data/Decisions.lua`, `Net/Delivery.lua`, `Net/InboxSync.lua`, `UI/Apply*.lua`, `UI/Applications*.lua`, `UI/MyApplication.lua` | candidature, consegna ritardata, copie degli ufficiali, casi di chiusura | M22 | M22 |
| `UI/Notify.lua`, `UI/NotifyModel.lua` | l'icona mobile degli ufficiali con il badge e la lista rapida (Invite, Decline, *Open all applications*) | `UI/FloatIcon.lua`, `UI/FloatIconModel.lua`, con la faccia senza gilda in più (§9.4) | #529 |

### 12.2 Che cosa non si porta

| Modulo | Perché |
|---|---|
| `Net/Channel.lua` | il canale nascosto pubblico: contro la decisione 2 e ADR 0035 (anche M24 non ha un canale, §16.10) |
| `Data/Catalog.lua`, `Net/Sync.lua` | il catalogo di tutte le gilde e la sua sincronizzazione sul canale: nessun catalogo condiviso (decisione 2; il catalogo di M24 è per prossimità, §16) |
| `Data/Seed.lua` | annunci finti per il catalogo; la demo di Accord inventa le sue gilde scoperte (§13) |
| `Net/Ping.lua` | il controllo del canale |
| `Data/OwnListing.lua` | la copia della gilda solo dal GM e la pubblicazione `ANN`/`GLIST`: al suo posto l'insieme `gprofile` e la sincronizzazione di Accord |
| `UI/Browse.lua` | la lista del catalogo; resta solo il modello delle righe e dei filtri (§12.1) |
| le illustrazioni del client come sfondi (`Data/Assets.lua` di Guild Finder) | vanno provate una per una nel gioco; da M20.7 i banner sono le immagini nostre di `Data/Banners.lua` (Q148) |
| `Core/*` (Compat, Config, Bus, Init, Diagnostics, Role), `Net/Codec.lua`, `Net/Transport.lua`, `UI/Widgets/*`, `UI/Skin.lua`, `UI/Nav.lua`, `UI/Main.lua`, `UI/Settings*.lua`, `UI/Entry.lua`, `UI/MyGuild*.lua`, `UI/Gallery.lua`, `UI/DiagnosticsBox.lua` | Accord li ha già da M1 (ADR 0018) o li ha sostituiti con la sua barra, i suoi avvisi e lo stile di Material 3 |
| la pergamena | le superfici del tema di Accord (M20.7: la pagina della gilda è quella di Guild Finder, con i colori di Accord) |
| i token `GTOK` e l'opzione *Share anonymous alt count* | gli account di Accord li sostituiscono (§3.4) e ADR 0031 non vuole interruttori nuovi del giocatore |

## 13. Demo e prove

- **Modalità demo** ([SPEC-11 §3](SPEC-11-data-trust.md)): la casa senza gilda mostra tre gilde scoperte inventate (una che recluta la classe del personaggio, una chiusa, una senza statistiche) e nessuna richiesta parte; la sezione *Public profile* degli ufficiali mostra un profilo inventato. **M20.5 (Q179)**: la demo è una gilda inventata, quindi la casa senza gilda non ha demo e le tre gilde inventate non si fanno; la pagina *Public profile* dei membri mostra nella demo il profilo inventato.
- **Test offline**: il filtro delle parti (ogni parte spenta assente, ogni campo sconosciuto assente), i limiti dei due lati, la risposta non chiesta scartata, il mittente fuori dal roster accettato solo per `GPROF`, l'anteprima uguale alla risposta, il calcolo delle statistiche senza nomi.

## 14. Da verificare nel gioco

| Che cosa | Perché | Passo |
|---|---|---|
| `Menu.ModifyMenu` e i tag `MENU_UNIT_*`, e i campi `unit`, `name`, `server`, `chatTarget` del contesto | il dump non ha la tabella `Menu` (§8, R47); M20.4 segue l'API del client moderno e la prova solo fuori dal gioco | M20.4, M20.6 |
| `C_PaperDollInfo.GetInspectGuildInfo` per un giocatore di un'altra gilda, e l'ispezione senza la finestra del gioco | nel dump, mai provata (§7); M20.4 la prova solo fuori dal gioco | M20.4, M20.6 |
| `C_GuildInfo.GetGuildTabardInfo(unità)` per un'unità diversa da `player` | l'argomento è nel dump, il comportamento no (§7) | M20.4 |
| un whisper di addon a un giocatore fuori dalla gilda, con la sua grafia dalla chat e dall'unità (`UnitFullName` di un altro giocatore su Forever) | Q77, §6.4; M20.4 la prova solo con il simulatore | M20.4, M20.6 |
| `GetGuildTabardInfo("player")` e i pezzi del tabarro (i nomi dei campi di `GuildTabardInfo`, che il dump non ha, il foglio degli emblemi, i colori) | il catalogo di Guild Finder era provvisorio (§3.5); M20.3 legge il tabarro con `Compat.Guild.TabardInfo` e lascia `TabardParts.PROVISIONAL` (Q163) | M20.3, M20.6 |
| il logo personalizzato: se 3000 texture (il limite del disegno) non rallentano la pagina della gilda e la lista delle gilde scoperte, la griglia agganciata ai pixel fisici, le giunture tra rettangoli vicini a ogni scala dell'interfaccia, `C_EncodingUtil.DecompressString` con `Enum.CompressionMethod.Zlib` sul codice del convertitore | nel dump, ma provato solo con lo zlib di Python nei test (§3.8) | #401 |
| il whisper del logo (`lask`, `logo`) tra un giocatore senza gilda e un membro, fino a circa 45 pezzi | provato solo con il simulatore (§6.7) | #401 |

## 15. Le candidature (M22)

Specifica di M22 ([roadmap](../roadmap/M22-guild-applications.md)), scritta in M22.1: un giocatore **senza gilda** manda una **candidatura** con un messaggio a una gilda che ha scoperto (§6–§9); il GM e gli ufficiali la vedono in una tabella (M22.3) e da lì sussurrano, invitano o rispondono. L'eccezione alla regola "nessun dato esce dalla gilda" e il nuovo messaggio accettato da fuori dal roster sono in [ADR 0038](../adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md). Le decisioni del proprietario (2026-11-30 e 2026-12-01) sono nel file della roadmap: una candidatura per gilda, ritirabile con una settimana d'attesa, mai più dopo un rifiuto o una scadenza, il blocco degli ufficiali che non scade, il giocatore bloccato che sa solo di *non essere stato accettato* e che riceve ancora il profilo pubblico.

**Interruttore.** Tutto M22 sta dietro l'interruttore `applications` di `Core/Features.lua`, che **richiede** `discovery` (`Features.REQUIRES`) ed è **spento fino a M22.4**. Spento: nessuna candidatura parte, nessun membro la tiene o la passa, nessun ufficiale la scrive o risponde, e gli insiemi `gapp` e `gblock` non si scrivono né si sincronizzano.

### 15.1 Regole

| # | Regola | Dove si controlla |
|---|---|---|
| APP-01 | Si candida solo un personaggio **senza gilda**. | chi si candida (`Applications:CanApply`) |
| APP-02 | **Una candidatura per giocatore per gilda** (decisione 5): una aperta rifiuta la seconda. Il giocatore è il personaggio e, quando si sa, l'**account**: dalla parte di chi si candida le copie sono di tutto l'account (`AzerothAccordPersonalDB`), dalla parte degli ufficiali conta anche il **gettone dell'account per gilda** `ac` (Q227). | tutti e due i lati: `CanApply` (`applied`), `AppInbox:Receive` (`refused`, `dup`) |
| APP-03 | Dopo un **ritiro**, una nuova candidatura a quella gilda solo **7 giorni** dopo; il modulo dice da quale giorno. | tutti e due i lati (`wait` con il giorno) |
| APP-04 | Dopo un **rifiuto** o una **scadenza**, **mai più** a quella gilda (decisione 7). Non contano un rifiuto perché la gilda ha spento il profilo (`y = closed`), una candidatura che non è mai arrivata a un ufficiale (`y = undelivered`: ancora *sent* alla scadenza, anche se un membro la teneva) né un ritiro perché il giocatore è entrato in un'altra gilda (`y = joined`, senza la settimana d'attesa) (Q260). | tutti e due i lati (`never`) |
| APP-05 | Il **messaggio è obbligatorio**: testo semplice, al più **300 caratteri** e **6 righe** (Q224), con le regole dei testi del profilo (`GuildProfile.CleanText`: niente colori, link o texture, ogni `\|` raddoppiato). | tutti e due i lati (`Applications.CleanFields`) |
| APP-06 | Al più **5 candidature aperte** insieme, a gilde diverse (Q226). | chi si candida (`busy`) |
| APP-07 | Una candidatura aperta **scade 30 giorni** dopo l'invio (Q224); la scadenza si calcola dal tempo d'invio su ogni client, senza scritture né messaggi. | `Applications.Effective` |
| APP-08 | Un giocatore **bloccato** dagli ufficiali (per nome e, quando si sa, per gettone) riceve *not accepted*; la sua candidatura **non arriva mai alla tabella**. Il blocco **non è un rifiuto**: dopo *Unblock* valgono di nuovo APP-02–APP-04 (decisioni 6, 8, 10). | gli ufficiali (`AppInbox:Receive`, `AppInbox:Block`) |
| APP-09 | Il blocco ferma **solo** le candidature: le risposte a `GPROF` (§6) non lo guardano mai (decisione 9). | `Net/Discovery.lua` non legge `gblock` |
| APP-10 | Fuori dalla gilda esce soltanto lo **stato** di una candidatura del giocatore stesso, mandato a lui; nessun dato della gilda. Il nome dell'ufficiale che risponde è il mittente del suo whisper, come quando sussurrerà dalla tabella (Q225); nessun altro nome. | `Net/AppDelivery.lua` (§15.3) |
| APP-11 | Scrivono e tengono le copie **solo il GM e gli ufficiali** (insiemi degli strumenti degli ufficiali, OFF-01–OFF-09). | `Store` (`officerTool`, `restricted`, `authority`) |
| APP-12 | **Limiti** a ogni lato (§15.3); una risposta di stato si accetta solo per un id di questo account, da chi si è sussurrato o da un ufficiale. | `Net/AppDelivery.lua` |

### 15.2 La candidatura

Campi (gli stessi nomi brevi sui due lati e nel messaggio):

| Campo | Significato | Limiti |
|---|---|---|
| (mittente) | il personaggio che si candida: il nome che il server dà al messaggio, mai un campo | — |
| `c`, `lv` | classe e livello | `c` 1–255, `lv` 1–livello massimo |
| `ro` | ruoli (maschera di [§3.1](#31-parti-e-campi): carro, guaritore, mischia, distanza) | solo quelli della classe; facoltativo |
| `m` | il messaggio | obbligatorio, APP-05 |
| `il` | livello medio degli oggetti | 1–999, facoltativo |
| `lg` | lingua (l'elenco di §3.1) | facoltativo |
| `dy`, `t0`, `t1` | giorni e fascia oraria di gioco, come il profilo (minuti UTC) | facoltativi |
| `at` | invio (ora del server) | non nel futuro oltre 300 s |
| `ac` | gettone dell'account per questa gilda (APP-02) | 8 cifre esadecimali |

- **Gli stati**: `sent` (da chi si candida), `received` (nella tabella degli ufficiali), poi uno finale che non cambia più: `accepted`, `declined`, `withdrawn`, `expired` (calcolato, APP-07), `notaccepted` (blocco), `refused` (rifiutata subito dalla gilda con il motivo `dup`, `wait`, `never` o `closed`). Il motivo `y` dice anche `joined` (entrato nella gilda) e `closed` (profilo spento).
- **Le copie di chi si candida** stanno in `AzerothAccordPersonalDB.applications` = `{ secret, list = { [id] = record } }`, per tutto l'account, mai in un backup, un'esportazione o un messaggio: il record ha in più l'id della gilda (`Discovery.GuildId`), il nome e la fazione della gilda, il personaggio, i nomi dei membri chiesti (`via`, al più 3, Q225) e degli ufficiali che hanno risposto (`ct`, al più 3), `q` (un membro la tiene per un ufficiale), `wd` (ritiro da consegnare) e `unseen` (l'avviso non ancora visto). Un record chiuso resta 30 giorni; un rifiuto e una scadenza restano **per sempre senza il messaggio** (APP-04); al più 100 record.
- **Il gettone** `ac` è un hash del segreto dell'account (16 cifre esadecimali fatte una volta, mai mandate) e dell'id della gilda: una gilda vede che due candidature vengono dallo stesso account, due gilde non possono confrontare i loro gettoni (Q227).

### 15.3 La consegna (`GAPPLY`)

Un tipo nuovo di [SPEC-02 §2](SPEC-02-network-protocol.md#2-formato), solo `WHISPER`, portato da `Net/Delivery.lua` di Guild Finder:

| `k` | Da → a | Campi |
|---|---|---|
| `a` | chi si candida → un membro della gilda | `id` (8 cifre esadecimali), `g` (nome della gilda), i campi di §15.2 |
| `p` | chi si candida → un membro | `id`, `g`: le notizie di una candidatura ricevuta |
| `w` | chi si candida → un membro | `id`, `g`: il ritiro |
| `r` | un membro → un ufficiale online (dentro la gilda, `officerOnly`) | `id`, `who` (il mittente dato dal server), `x` (`a`, `p` o `w`), `a` (i campi) |
| `rk` | l'ufficiale → il membro | `id`, `x`: l'ha presa |
| `s` | un ufficiale o un membro → chi si candida | `id`, `s` (stato), `y` (motivo), `u` (fino a quando, per `wait`), `o = 1` da un ufficiale, `q = 1` da un membro che la tiene |

- **A chi va.** Chi cerca non conosce gli ufficiali (nessun catalogo, nessun nome nel profilo: DIS-01, DIS-06). La candidatura va **al membro scoperto** (i giocatori chiesti con `GPROF` in questa sessione, `Discovery:AskedFor`, o quello indicato da M22.2), poi, dopo la prima risposta, agli **ufficiali che hanno risposto**. Il client del membro, se è un ufficiale, la tratta subito; altrimenti la passa a un **ufficiale online** del suo roster (`r`) e aspetta `rk` 10 s, poi il prossimo; senza nessuno la **tiene** (`GuildKey:Data().appRelay`, al più 20, per 30 giorni; pieno, esce la più vecchia: il client di chi si candida la richiede dopo 3 ore, review APP-05) e risponde `s = sent, q = 1`. Le passa al **primo ufficiale che sente** (un messaggio qualsiasi di un ufficiale, al più una volta ogni 10 s) o che trova online ogni 5 minuti, anche dopo che l'ufficiale online non ha risposto in 10 s (review APP-06). Una candidatura o un ritiro tenuti da un membro si richiedono dopo 3 ore, non subito (review APP-04). L'ufficiale risponde **direttamente** a chi si candida (`o = 1`) e diventa il suo contatto (Q225).
- **Un contatto nuovo** (review M-12, #454). Una candidatura `sent` i cui membri non tornano online non resta senza uscita: quando chi si candida **riscopre la stessa gilda** da un altro membro (una risposta `data` o `none` di `GPROF` con quel nome di gilda), quel membro diventa il **primo contatto** di ogni candidatura aperta dell'account a quella gilda (`via`, al più 3, il più nuovo in testa: `Applications:AddContact`); la prossima consegna prova lui per primo. In *My applications* **Send again** (*Send again through this member*, icona `refresh`) su una candidatura `sent`, quando in questa sessione è stato raggiunto un membro di quella gilda (`Discovery:AskedFor`, il più recente), la **manda di nuovo subito** tramite lui (`Applications:SendAgain`, evento `APPLICATION_RESEND`: il lavoro dimentica l'attesa del bersaglio in volo, le 3 ore di una candidatura tenuta e il ritardo di quel membro). È **la stessa candidatura**: lo stesso id, lo stesso `at` (la stessa scadenza a 30 giorni), lo stesso gettone; non è un record nuovo, non conta per APP-02 né APP-06, e il ritiro, i 7 giorni, il "mai più" e i blocchi non cambiano. Al più una volta al minuto per candidatura (`soon`). Nessun messaggio nuovo: un ufficiale che la ha già risponde il suo stato (`AppInbox:Receive` per id), un membro di qualunque versione la tiene o la passa come prima (l'elemento tenuto ha per chiave l'id), quindi niente doppioni nella tabella degli ufficiali. Una candidatura `received` è già da un ufficiale: niente pulsante.
- **Chi si candida** (i lavori di `Applications:Outbox`): `a` per una candidatura `sent`, `p` per una `received` al più una volta all'ora, `w` per un ritiro non confermato. Un bersaglio alla volta, 30 s d'attesa della risposta; un bersaglio muto aspetta 60 s, poi il doppio a ogni silenzio fino a **2 ore** ("consegnata di nuovo ore dopo"); una candidatura tenuta da un membro richiede dopo 3 ore. Al più 6 sussurri al minuto. I messaggi partono **senza chiave di gilda** (`Transport` `guildless`, come `GPROF`) e valgono il filtro delle righe "not found" e l'attesa di un nome irraggiungibile di [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-destinatari-dei-whisper). `Transport:SaveQueue` non tiene mai un `GAPPLY`: all'accesso i lavori ripartono dai record.
- **Chi riceve** `a`/`p`/`w` (chiunque, anche fuori dal roster: ADR 0038): solo con `applications` acceso, in una gilda, fuori dalla demo, per il **nome della propria gilda**, da chi non è nel roster; al più **6 messaggi per mittente ogni 10 minuti** e **60 all'ora** in tutto, poi silenzio; la quarantena di `Transport` vale come sempre. Un ufficiale prende `r` solo da un membro del suo roster e risponde allo stesso stato per la stessa candidatura al più una volta ogni 5 s.
- **Chi si candida accetta** `s` solo per un id suo, da un bersaglio a cui ha sussurrato o da un ufficiale (`o`): l'id lo conosce solo la gilda.
- **Profilo spento.** Un membro o un ufficiale la cui copia del profilo dice "non pubblicato" (o `apps = false`) risponde `refused`, `closed`; un client **senza** copia del profilo non rifiuta (Q228).

### 15.4 Le copie degli ufficiali e i bloccati

Due insiemi degli strumenti degli ufficiali in `Data/AppInbox.lua` (da `Data/Inbox.lua` e `Data/Decisions.lua` di Guild Finder):

- **`gapp`**: un record per candidatura, id = l'id della candidatura, `{ who, ac, c, lv, ro, il, lg, dy, t0, t1, m, at, st, su, y }` con `st` in `received`, `accepted`, `declined`, `withdrawn`, `notaccepted`; una candidatura aperta oltre i 30 giorni conta come scaduta senza scrittura. Un record chiuso **non si riapre** e non cambia stato (`transition` "locked"): vince la prima decisione su ogni client. Tiene **per sempre** i rifiuti (tranne `closed`); le candidature aperte o scadute fino a 60 giorni dopo la scadenza (Q260: la copia di chi si candida dice ancora "mai più"); le altre 60 giorni dopo l'ultimo cambio. Una candidatura con una data già scaduta o futura è rifiutata (`time`). Al più **200 aperte** per gilda (oltre: `refused`, `closed`).
- **`gblock`**: id = `b:<nome>` (minuscole, lo spazio come trattino, senza il reame del giocatore), `{ who, ac }`; l'autore e l'ora del record dicono **chi ha bloccato e quando**. *Unblock* lo sostituisce con `{ del = true }`. Nessuna scadenza.
- **Bloccare** (`AppInbox:Block`, solo GM e ufficiali) chiude come `notaccepted` (motivo interno `blocked`) ogni candidatura aperta di quel personaggio o di quel gettone e avvisa chi si candida; un altro ufficiale che riceve il blocco o una candidatura di un bloccato fa lo stesso con le copie che ha (`CloseBlocked`), dopo un'attesa a caso di 20-90 secondi, così le copie già chiuse da chi ha bloccato arrivano prima e chi si candida non riceve un sussurro da ogni ufficiale (review APP-07). A chi si candida arriva solo `notaccepted`, **mai** il motivo (decisione 8): la sua copia diventa `notaccepted` con l'avviso non visto (`unseen`) e una riga in chat *Your application to <gilda> was not accepted.*; M22.2 lo mostra nel menu di Accord.
- **Le decisioni** (`AppInbox:Decide`, `declined` o `accepted`) e il ritiro (`AppInbox:Withdraw`) scrivono il record; la decisione presa da un ufficiale parte subito verso chi si candida (se è online), altrimenti alla sua prossima richiesta di notizie.

### 15.5 Ciclo di vita e casi di chiusura

```
sent ──(un ufficiale la registra)──> received ──> accepted | declined
  │                                     │
  ├──> withdrawn (chi si candida)  <────┤
  ├──> expired (30 giorni, calcolato) <─┤
  ├──> notaccepted (blocco)        <────┘
  └──> refused (dup | wait | never | closed)
```

- **Chi si candida entra nella gilda** → `accepted`, `joined`: dalla sua parte al `GUILD_CHANGED` verso la gilda della candidatura; dalla parte degli ufficiali quando il roster lo mostra (`AppInbox:Sweep`). Le sue candidature aperte alle **altre** gilde diventano `withdrawn`, `joined` (Q260): nessuna attesa e nessun "mai più"; il ritiro parte la prima volta che è di nuovo senza gilda, prima di una nuova candidatura a quella gilda.
- **Le risposte finali** (rifiuto, accettazione, non accettato, `refused` per `dup`, `wait`, `never`) valgono solo da chi risponde come ufficiale (`o`); un membro può rispondere solo `sent`, `received` o `refused`, `closed` (Q260).
- **Il profilo si spegne** → le candidature aperte diventano `declined`, `closed`, scritte dal client dell'ufficiale che l'ha spento; non contano per APP-04.
- **Il ritiro** → `withdrawn` subito per chi si candida (con il ritiro da consegnare `wd`); la copia degli ufficiali segue alla consegna. Se intanto gli ufficiali avevano già deciso (rifiuto, accettazione, blocco), vince la loro decisione.

### 15.6 Sincronizzazione e traffico

- **Tra gli ufficiali** (da `Net/InboxSync.lua` di Guild Finder, rifatto con la sincronizzazione di Accord): `gapp` e `gblock` sono strumenti degli ufficiali con un **riepilogo tutto loro**, `ap`, nel campo `ap` di `OHELLO` (solo con l'interruttore acceso), mai in `m` né in `sc`: viaggiano su `OFFICER` o in whisper a un ufficiale, solo dopo che il canale degli ufficiali è provato (OFF-07–OFF-09), raggruppati per un hash dell'id (8 gruppi) e il gruppo `gblock`. Un ufficiale che arriva li riceve dal designato dopo il confronto di `ap`. Un membro non li riceve mai; un ufficiale degradato li cancella (Q209).
- **Misura di M22.1** (`Tests/test_applications.lua`): un record `gapp` con 300 caratteri accentati e tutti i campi pesa **810 B** stimati (limite 1536 B). Nel simulatore (due ufficiali, un membro, chi si candida; un'ora con una candidatura, le notizie, un ritiro) chi si candida manda **288 B in 4 messaggi** e il client più carico 24 B/min, tutto il traffico della gilda compreso: ben sotto il limite di 2 KB/min.
- Nessun messaggio periodico fuori dalla gilda senza una candidatura aperta.

### 15.7 Fatto in M22.1 e da verificare

- **Fatto** (interruttore spento): `Data/Applications.lua` (regole, copie di chi si candida, `Apply`, `Withdraw`, `CanApply`, il gettone, il caso `joined`), `Data/AppInbox.lua` (gli insiemi `gapp` e `gblock`, `Receive`, `Decide`, `Withdraw`, `Block`, `Unblock`, `Sweep`, `CloseBlocked`), `Net/AppDelivery.lua` (il messaggio `GAPPLY`, i lavori di chi si candida, il membro che tiene e passa, le risposte), la classe `app` di `Net/Sync.lua`, `/accord debug` (sezione *Applications*: solo conteggi, mai un nome o un id), le righe in chat in inglese e in italiano. Test: `Tests/test_applications.lua`.
- **Da verificare nel gioco** (lista di M22.4): un whisper di addon tra chi non ha gilda e un membro, e la risposta diretta di un ufficiale; il canale `OFFICER` per `gapp` e `gblock`; il nome del mittente con e senza reame o cognome (il blocco per nome, Q229); il membro che tiene una candidatura e la passa al primo ufficiale che entra.

### 15.8 La parte di chi si candida (M22.2)

**Ask now e conferma** (#481, revisione M-23, 2026-12-03). Quando *Apply* è spento solo perché nessun membro è stato chiesto nella sessione, sotto c'è *Ask now*: chiede il giocatore bersagliato con la stessa richiesta di §6 (stessi limiti, nessun traffico nuovo; i nomi dei membri non si salvano, Q147, quindi lo sceglie il giocatore), salvo che il gioco lo dia in un'altra gilda; mostra l'attesa, poi *Apply* acceso o una frase breve, e la pagina resta sulla gilda. *Cancel* ed Esc con un messaggio scritto chiedono prima conferma (*Keep writing* o *Discard*); Esc sulla conferma tiene il messaggio.

- **Apply** sta nella pagina *Discover*, nello spazio che la pagina della gilda di M20.7 tiene sotto i tag (`page.applySlot` di `UI/GuildPage.lua`): la pillola lucida principale e una riga sotto (`UI/ApplyForm.lua`; la pagina lo aggancia con una chiamata, `ApplyForm.Hook`, e gli dice la gilda prima di ogni disegno; lo spazio prende l'altezza dell'area). Il pulsante è acceso quando `Applications:CanApply` lo permette **e** in questa sessione è stato chiesto un membro di quella gilda (Q225: la candidatura passa da lui); altrimenti è spento e la riga dice perché, con le stesse parole nel tooltip: *You applied on <giorno>: <stato>* (il pulsante dice *Applied*), *You withdrew your application: you can apply again on <giorno>* per i 7 giorni dopo un ritiro, *You cannot apply to this guild again* dopo un rifiuto o una scadenza, il tetto di 5 candidature aperte, la demo, i dati in sola lettura, *Discover this guild again from one of its members to apply*. Dopo un *non accettato* il pulsante resta acceso (un blocco non è un rifiuto, APP-08) e la riga dice *Your last application to this guild was not accepted*. Senza `applications` acceso o in una gilda non si vede.
- **Il modulo** è una finestra in due passi. (1) Il messaggio (obbligatorio, 300 caratteri e 6 righe, con il contatore), i ruoli della classe del personaggio come chip (una classe con un ruolo solo lo ha già scelto) e una lingua da un menu (*Not said* di predefinito), entrambi facoltativi; la riga dei dettagli che il personaggio aggiunge da sé (nome, classe, livello, livello degli oggetti: mai scritti a mano, Q224); la nota *You can apply to a guild only once…* con la settimana dopo un ritiro e il "mai più" dopo un rifiuto o una scadenza. *Next* rifiuta un messaggio vuoto con *Write a message: it is required.* (2) La conferma: a chi va, che cosa parte (i dettagli e il messaggio pulito), la stessa nota; *Back* torna al modulo con il testo, *Send application* chiama `Applications:Apply`. Un rifiuto torna al modulo con il motivo; Esc o *Cancel* non mandano nulla. I giorni e le fasce orarie di gioco non si chiedono (Q233).
- **My applications** è la terza pagina di *Guilds* (`UI/MyApplications.lua`, icona `assignment`): una riga per candidatura dell'account (gilda, personaggio, giorno d'invio, stato con l'icona e la parola, che cosa viene dopo: *Expires on … · days left: N* (§15.8, #507), *You can apply again on …*, *You cannot apply to this guild again*), la più nuova in cima, colonne ordinabili. **Send again** su una candidatura `sent` la manda di nuovo, senza conferma, tramite l'ultimo membro di quella gilda raggiunto in questa sessione (§15.3, review M-12); il tooltip dice chi e che la scadenza non cambia. **Withdraw** su una candidatura aperta chiede conferma: *Your application to <gilda> will be withdrawn. You can apply to this guild again only from <giorno>.* Il messaggio è nel tooltip della riga.
- **La scadenza e chi la tiene** (review I-12, #507). Solo cose mostrate: nessuna regola e nessun messaggio cambiano. Una candidatura aperta mostra i **giorni rimasti** (un giorno iniziato conta; `Applications.Left`); negli **ultimi 7 giorni** (`Applications.WARN`) la riga ha l'icona `warning` e il colore `warn`, e il tooltip dice che cosa comporta la scadenza: `received` → mai più (APP-04); `sent` → conta come non consegnata, si può ricandidare. Una `sent` che un membro dice di tenere (`q`) si legge **Held by a member since <data>**: `qs` è il momento in cui il client di chi si candida lo ha saputo la prima volta (il membro risponde appena la tiene; il protocollo non porta date), resta anche dopo *Send again* e non si sposta. Senza `qs` (anche un record tenuto da prima di #507) la parola resta *On its way*: nulla si indovina. Nessun dato dice se un ufficiale ha letto la candidatura, quindi non si dice. Le date sono di `Core/Dates.lua`.
- **Gli avvisi** (`unseen` di M22.1, Q229): una risposta non ancora vista mette il numero sulla pagina e sulla destinazione *Guilds* della barra (il "menu" di Accord: il centro notifiche è della gilda, Q132) e la parola *New* nella riga; aprire la pagina le segna viste. Il bloccato legge solo **Not accepted** (icona croce, colore di errore), mai il motivo, e la riga in chat di M22.1.
- **Revisione dell'accessibilità** (decisione 4): (1) **tastiera**: il gioco non ha un ordine di tabulazione per i nostri riquadri; il messaggio prende il fuoco al clic sul campo, Esc lo lascia e chiude la finestra, i pulsanti sono quelli di sempre; (2) **mai il solo colore**: ogni stato ha l'icona e la parola, ogni motivo di un pulsante spento è scritto sotto il pulsante, non solo nel tooltip; (3) **contrasto**: solo i token del tema (`text-1/2/3`, `ok`, `warn`, `err`, `accent-text`), già provati nei tre temi e cambiati dai modi per i colori; il modo Normale non cambia; (4) **misura dei caratteri**: i testi vanno a capo e la finestra tiene i 300 caratteri alla misura 1,15; (5) **schermi piccoli**: le colonne flessibili si stringono, *Withdraw* resta nella sua colonna; (6) **stati vuoti**: *No applications yet. Open a guild on Discover and press Apply.*; nessuna gilda mostrata: l'area Apply non c'è.
- **Da verificare nel gioco** (lista di M22.4): il campo a più righe con il fuoco e Esc, i chip e il menu della lingua nella finestra, la finestra alle misure 0,64 e 1,15, la data del ritiro e il numero sulla barra.

### 15.9 La tabella degli ufficiali (M22.3)

- **Dove**: la pagina *Applications* della destinazione **Officers** (`UI/AppDesk.lua`, con il modello senza finestre `UI/AppDeskModel.lua`), solo con l'interruttore `applications` e solo per il GM e gli ufficiali (`AppDesk.CanSee`). Un membro non la vede e il suo client rifiuta gli insiemi `gapp` e `gblock` (APP-11).
- **Le righe**: una per candidatura: giocatore (con il segno *Blocked* se è bloccato), classe, livello, ruoli, messaggio (una riga nella cella, intero nel tooltip con la lingua e il livello degli oggetti se ci sono), data e stato (icona e parola, mai il solo colore: *Waiting for an answer*, *Accepted*, *Declined*, *Withdrawn*, *Expired*, *Blocked*). Le colonne si ordinano (di predefinito per data, la più nuova in cima); la ricerca del pannello legge il nome e il messaggio. **Filtri** per stato come chip con il numero: *Open*, *Accepted*, *Declined*, *Withdrawn, expired*, *All*, *Archived*, e l'elenco *Blocked players*.
- **I pulsanti** (icone con il tooltip che dice la parola, `docs/specs/ui-icons.md`): **Whisper player** (`chat`), **Invite to guild** (`group_add`), **Reply** (`forum`), **Decline application** (`close`), **Archive** / **Unarchive** (`inventory_2`), **Block player** (`block`). Ogni pulsante agisce **solo al clic dell'ufficiale** (ADR 0023: Accord non agisce mai da solo sul roster): il modello li chiama con `click = true` dal pulsante e senza risponde `click` e non fa nulla.
  - *Whisper player* apre la chat su un sussurro al giocatore (`Reach.Whisper`, poi `Compat.Chat.OpenWhisper`): l'ufficiale scrive e invia, l'addon non sussurra mai.
  - *Invite to guild* usa l'invito del gioco (`Reach.GuildInvite`, poi `Compat.Guild.Invite`: `C_GuildInfo.Invite`, poi `GuildInvite`, funzione protetta che parte solo da un clic [verify nel gioco]) se il grado può invitare (`CanGuildInvite`). Se il gioco rifiuta la chiamata (`Compat.Protected`, issue #455) la tabella non dice *invitato*: una riga in chat dice che non è partito nulla e di riprovare con un clic o con `/ginvite`. Non decide nulla: la candidatura si chiude *accepted* quando il giocatore compare nel roster (`AppInbox:Sweep`).
  - *Reply* apre una finestra con il testo pronto (inglese e italiano, `{guild}` diventa il nome della gilda): l'ufficiale lo cambia, e *Whisper* lo mette nella chat come sussurro da inviare; il testo cambiato resta per l'account (`account.settings.appReply`, al più 200 caratteri, *Default text* torna al predefinito). Q236.
  - *Decline application* chiede conferma (*never again*, APP-04) e poi scrive `declined`; vince la prima decisione (SPEC §15.4).
  - *Archive* toglie dalla tabella una candidatura non più aperta, **solo su questo computer** (`GuildKey:Data().appArchive`, Q234); *Unarchive* la riporta. Il record non cambia.
  - *Block player* chiede conferma: le candidature del giocatore non arrivano più alla gilda, quelle aperte si chiudono, a lui si dice solo che non è stato accettato e vede ancora il profilo pubblico (decisioni 6, 8, 9); gli altri ufficiali ricevono il blocco. L'elenco **Blocked players** dice chi ha bloccato chi e quando (autore e ora del record `gblock`) e ogni riga ha **Unblock** (decisione 10). Block e Unblock li scrivono solo il GM e gli ufficiali (APP-11).
- **L'avviso** (Q235): un avviso del centro notifiche, modulo `apps`, tipo `new`, livello *normal*, con toast acceso di predefinito (`account.settings.notify.apps`) e un interruttore *A player applies to my guild*; il testo dice giocatore, classe e livello e il clic apre la pagina. Ogni client di ufficiale lo manda **una volta per candidatura** quando il record `gapp` arriva (all'ufficiale che la riceve e, per `OFFICER`, agli altri online); la chiave è l'id, quindi una stessa candidatura non ne fa due. Il centro notifiche tiene i suoi limiti (raggruppa dopo l'accesso, non mostra in combattimento).
- **Revisione dell'accessibilità** (decisione 4): (1) **tastiera**: il gioco non ha un ordine di tabulazione per i nostri riquadri; la finestra di risposta prende il fuoco al clic sul campo, Esc la chiude, i pulsanti sono quelli di sempre; (2) **mai il solo colore**: ogni stato ha icona e parola, un giocatore bloccato ha la parola *Blocked*, ogni pulsante a icona ha il tooltip con la sua parola e il suo effetto, e un errore si dice in chat con la parola (`APPDESK_WHY_*`); (3) **contrasto**: solo i token del tema (`text-1/2/3`, `ok`, `err`), cambiati dai modi per i colori; il modo Normale non cambia; (4) **misura dei caratteri**: i testi vanno a capo e il messaggio intero è nel tooltip; (5) **schermi piccoli**: le colonne flessibili si stringono, i sei pulsanti hanno una colonna fissa di 188 punti; (6) **stati vuoti** scritti per ogni filtro (*No application waits for an answer.*, *You blocked nobody.*); (7) **azioni che non si annullano** (Decline, Block) chiedono prima e dicono che cosa segue.
- **L'icona degli ufficiali e la lista rapida** (#529, §9.4): lo stemma della gilda in miniatura (`Emblem.Create` con la cornice metallica e la lucentezza della pagina della gilda, rimpicciolite a 34 punti su un disco `surface-2` di 44): lo stemma del profilo **pubblicato**, o il logo personalizzato quando è salvato e chi guarda mostra i loghi (§3.8); senza stemma pubblicato lo scudo neutro con l'iniziale. Il badge conta le candidature aperte (`AppDesk.OpenCount`). Clic sinistro: apre o chiude Accord; clic destro: la **lista rapida** con le ultime 5 candidature aperte (la più nuova in cima: giocatore, *classe, livello · data*), ciascuna con **Invite to guild** (`group_add`, la stessa `AppDesk:Invite` della tabella, quindi `Reach.GuildInvite`; un rifiuto si dice in chat con le parole di `AppDeskView.WhyText`) e **Decline application** (`close`, la stessa finestra di conferma della tabella, `AppDeskView:AskDecline`: niente si rifiuta prima della conferma); sotto *and N more*, **Open all applications** (Ufficiali > Applications) e **Open Accord**. Esc la chiude. Tutto solo al clic dell'ufficiale (ADR 0023).
- **Il Centro azioni** (#529): il fornitore `apps` (`AppDesk.ActionRows`, solo GM e ufficiali, interruttore `applications`) ha **una riga** mentre ci sono candidature aperte, *Guild applications waiting for an answer: N*, urgenza *to do*, con l'ora della più vecchia; il clic apre la pagina *Applications*. Non risolve niente: la riga se ne va quando non ce ne sono più. Il tooltip della minimappa ha la riga *Applications waiting for an answer: N*.
- **Da verificare nel gioco** (lista di M22.4): `C_GuildInfo.Invite` da un clic (se la funzione è protetta e se il nome con reame o con il cognome di Forever va), il campo del testo di risposta con il fuoco e Esc, i sei pulsanti alle misure 0,64 e 1,15, il toast con l'ufficiale online e quello che entra più tardi.

### 15.10 L'interruttore acceso (M22.4)

- L'interruttore `applications` di `Core/Features.lua` è **acceso** dalla `v0.22.0` e richiede sempre `discovery`. Un membro che non usa la funzione non vede niente di nuovo: gli insiemi `gapp` e `gblock` sono degli ufficiali soltanto (APP-11) e il traffico del simulatore (`Tests/test_sync_sim.lua`) non cambia.
- **Una tantum** (issue #375, Q237): lo schema di salvataggio passa a 6 e la migrazione mette `account.settings.railLabels` a falso per tutti, senza eccezioni.
- **Da verificare nel gioco**: la lista [docs/checklists/M22.md](../checklists/M22.md), con i whisper fra chi non ha gilda e un membro, il canale `OFFICER`, l'invito del gioco.

## 16. Il catalogo delle gilde del reame (M24)

Specifica di M24 ([roadmap](../roadmap/M24-realm-guild-catalogue.md)), scritta in M24.1 (issue #530) e **rifatta lo stesso giorno con le risposte del proprietario** (2026-12-04, Q270–Q278). Il proprietario ha deciso di farlo **prima della `v1.0.0`**. Le gilde che lo **scelgono** entrano da sole nell'elenco dei giocatori senza gilda **per prossimità**: quando un giocatore senza gilda con Accord **incontra** un membro di quella gilda (bersaglio, mouseover, gruppo), il suo client chiede da solo il profilo pubblico a quel membro, da client a client, con il `GPROF` di §6. Nessun canale, nessun annuncio, nessun messaggio periodico. La decisione è in [ADR 0044](../adr/0044-realm-guild-catalogue-by-proximity-no-channel.md), che sostituisce [ADR 0043](../adr/0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md) (il canale nascosto della prima versione di questa sezione).

**Le decisioni del proprietario del 2026-12-04** (risposte a Q270–Q277):

1. **Prima della `v1.0.0`**, come M24.
2. **Lo scelgono gli ufficiali**: un interruttore, spento di predefinito, salvato in un insieme nuovo `gcat` (Q270).
3. **Nessuno annuncia** (Q271) e **nessun canale** (Q272, Q276 non servono più).
4. **Per prossimità, da client a client** (Q273): chi non ha gilda incontra un membro con Accord di una gilda che **non ha in elenco** e la chiede; se la gilda è già in elenco, la aggiorna **al più una volta al giorno**, poi quella gilda dorme 24 ore. **Incontrare** vuol dire che il gioco dà un'unità: bersaglio, mouseover, gruppo o incursione (non le barre dei nomi).
5. **Nessun limite** al numero di gilde e nessuna scadenza; **solo la fazione** (Q273).
6. Ci si candida solo dal **profilo intero** (Q274): qui ogni copia è già intera.
7. *Discovered guilds* diventa **Find a guild**, con il filtro *All · Discovered · Catalogue* (Q275).
8. **I dettagli** (Q278, stesso giorno): almeno 5 s tra due richieste automatiche, una alla volta, fuori dai limiti del clic destro; una risposta automatica si tiene solo con `c = 1`; il logo solo all'apertura della pagina (poi cambiato: Q279, il pulsante *Load full profile*); nessun toast per una gilda nuova; una gilda tolta non torna da sola.

**Interruttore.** Tutto M24 sta dietro l'interruttore `catalog` di `Core/Features.lua`, che **richiede** `discovery` (`Features.REQUIRES`) ed è rimasto **spento fino a M24.7** (ora è acceso, §16.18). Spento: nessuna richiesta automatica parte, nessuna si accetta, l'insieme `gcat` non si scrive né si sincronizza, e *Discovered guilds* è quella di §9.3.

**Criterio di uscita** (M24.7, nel gioco): un ufficiale accende *List in the realm catalogue*. Un personaggio senza gilda della stessa fazione passa il mouse su un membro con Accord di quella gilda, senza clic destro: entro pochi secondi la gilda è in *Find a guild* sotto *Catalogue*, confermata. Lo stesso personaggio che passa il mouse su un altro membro della stessa gilda nelle 24 ore seguenti non manda nulla. Una gilda che non ha acceso l'interruttore non entra mai da sola.

### 16.1 Principi

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| CAT-01 | **Solo chi sceglie** | Un membro risponde a una richiesta automatica solo se la sua gilda ha acceso l'interruttore (§16.2) e ha il profilo pubblicato (DIS-04). Il clic destro *Discover guild* (§8) resta per ogni gilda, come prima. |
| CAT-02 | **Solo il profilo pubblico** | La risposta è la stessa `data` di §6.1: solo le parti accese, da un elenco chiuso (DIS-01). Mai un nome di membro. |
| CAT-03 | **Nessun canale, nessun annuncio** | Tutto passa in whisper tra due client, come §6 (DIS-02, DIS-03); senza incontri non parte nulla. |
| CAT-04 | **Solo con un'unità** | Una richiesta automatica parte solo da un'unità che il gioco dà (bersaglio, mouseover, gruppo, incursione), quindi il nome della gilda è sempre confermato dal gioco (§6.4): nessuna copia *non confermata*. |
| CAT-05 | **Una volta al giorno per gilda** | Una gilda già in elenco si aggiorna al più una volta ogni 24 ore; una gilda chiesta senza risposta dorme 24 ore anche lei (§16.4). |
| CAT-06 | **Nessun limite, solo la fazione** | L'elenco non ha un numero massimo né una scadenza; entrano solo le gilde della propria fazione (Q273). |
| CAT-07 | **Ciò che si trova resta qui** | Come DIS-08: nel file personale, mai mandato, mai nel backup. |

### 16.2 L'interruttore degli ufficiali

- **Dove**: nella pagina *Publish* del profilo pubblico (§4), sotto gli interruttori delle parti: **List in the realm catalogue** (*Mostra nel catalogo del reame*), **spento** di predefinito; si accende solo con il profilo pubblicato. Il tooltip dice che cosa vuol dire: *Players without a guild who meet one of your members with Accord (target, mouse over, group) receive your public profile on their own, without asking.*
- **Dove si salva** (Q270, deciso): un insieme nuovo **`gcat`**, un record `catalog` = `{ on = true | false, since = giorno }` (`since`: la prima accensione, per *Listed since* se servirà), scritto e passato solo dal GM e dagli ufficiali (NET-12, `authorAny`, come `gprofile`), al più **10 revisioni di un autore all'ora**, ≤ 128 B. Un **tipo di voci suo** in `Sync.OWN` (`kind = "gcat"`, campo `gc`, `gcb` nel `BHELLO`, prefisso `}`, 1 blocco, `sparse`: una gilda che non lo accende non paga nulla); mai `"extra"`.
- **Perché non un campo di `gprofile`**: un client fino a 0.23 rifiuta un record `gprofile` con un campo che non conosce (Q230) e perderebbe tutto il profilo; un record nuovo in `guildcfg` lo rifiuterebbe con `owner` e conterebbe i rifiuti per la quarantena (`Sync.REFUSED_LIMIT`). Un insieme che il client vecchio non conosce si ignora (§5).
- **Spegnerlo** basta: i membri smettono di rispondere alle richieste automatiche appena ricevono il record. Le copie già tenute da chi non ha gilda restano finché non le toglie (CAT-06); al prossimo aggiornamento la risposta `none` o il silenzio non le cancella.

### 16.3 Che cosa viaggia

La **stessa risposta** del clic destro: `data`, `same` o `none` di §6.1, con le parti accese e le statistiche, i raid e i numeri se le loro parti sono accese. Non c'è un riassunto a parte (Q277 non serve più): chi trova una gilda ha subito la pagina intera, e *Apply* funziona come da *Discover* (Q274).

- **La richiesta automatica** è un `GPROF` `ask` con un campo in più: `a = 1` (automatica).
- **La risposta a una richiesta automatica** porta `c = 1` (la gilda è in catalogo); un client aggiornato la manda solo con `gcat.on` (§16.5).
- **Client vecchi**: un membro con Accord fino a 0.23 non conosce `a` e risponde come a un clic destro, anche se la sua gilda non ha scelto il catalogo. Per tenere la scelta degli ufficiali, **chi chiede tiene una risposta automatica solo se porta `c = 1`**; le altre si scartano e la gilda dorme 24 ore (Q278, deciso). Costa una risposta scartata finché i membri non aggiornano.
- **Il logo** (§6.7) non si chiede da solo, così un passaggio in città non scarica loghi da 11 KB. Una gilda arrivata da sola (`cat`) **non mostra il logo nell'elenco**, e il logo si chiede solo quando chi guarda preme **Load full profile** sulla sua pagina, mai all'apertura (Q279, deciso dal proprietario il 2026-12-04; sostituisce il punto 3 di Q278, *all'apertura della pagina*: allora non c'era a chi chiederlo, §16.16).

### 16.4 Quando parte una richiesta automatica

Sul client di **chi non ha gilda**, con `discovery` e `catalog` accesi, fuori dalla modalità demo (`Net/Discovery.lua`, `Discovery:Auto(unità)`):

1. **Gli eventi**: `PLAYER_TARGET_CHANGED` (`target`), `UPDATE_MOUSEOVER_UNIT` (`mouseover`), `GROUP_ROSTER_UPDATE` (ogni `party1..4` e `raid1..40`). Mai le barre dei nomi (decisione 4).
2. **L'unità vale** se è un altro giocatore (`UnitIsPlayer`, mai sé stessi), della **propria fazione** (`UnitFactionGroup`), e il gioco dà una gilda (`GetGuildInfo(unità)`).
3. **La gilda**: con l'id di `Discovery.GuildId` (reame, fazione, nome della gilda):
   - **non in elenco** → si chiede;
   - **in elenco**, aggiornata più di **24 ore** fa e non chiesta nelle ultime 24 ore → si chiede **una volta** (`h` = l'impronta tenuta: la risposta è `same` se non è cambiata);
   - altrimenti nulla: la gilda **dorme** fino a 24 ore dopo l'ultima richiesta automatica, con o senza risposta (CAT-05).
4. **Una richiesta alla volta**: mentre una richiesta automatica aspetta (15 s, §6.3), nessun'altra parte; tra due richieste automatiche almeno **5 s** (Q278, deciso: in una capitale il mouseover tocca decine di gilde al minuto, e così sono al più 12 whisper al minuto di circa 40 B). Una gilda saltata per questo si chiede al prossimo incontro; un incontro che **dura ancora** (bersaglio, mouseover, membro del gruppo) conta: quando una richiesta automatica finisce (risposta o 15 s), il client riguarda quelle unità, senza tenere una coda di nomi.
5. **Senza risposta** entro 15 s: nessun messaggio a chi gioca (era automatica); la gilda dorme 24 ore. La richiesta automatica **non** conta nei limiti delle richieste a mano (`ASK_LIMIT`, `ASK_EVERY` di §6.3): il clic destro funziona sempre.
6. **Mai** in combattimento, durante il silenzio dei boss, dentro un'istanza con la pausa accesa (Q265), o con il personaggio in una gilda; nemmeno mentre il client blocca i messaggi, con la regola della coda di invio (`Transport.Blocked`: lockdown, una restrizione attiva, o un invio rifiutato negli ultimi 60 s; il solo avviso "messaggi limitati", che WoW Forever tiene sempre acceso, non blocca) (la richiesta scadrebbe in coda e la gilda dormirebbe senza essere stata chiesta) e nei primi **30 s dopo l'accesso** (`IsInGuild` può arrivare in ritardo, come in [SPEC-02 §5](SPEC-02-network-protocol.md)).

Il **sonno** di ogni gilda (`asked` = l'ora dell'ultima richiesta automatica) si tiene nel file personale, così vale anche dopo un `/reload` o un altro accesso; si tiene **per gilda**, mai il nome del giocatore chiesto.

### 16.5 Chi risponde

- Il **giocatore chiesto**, con le regole di §6.2, risponde a un `ask` con `a = 1` **solo** se la sua gilda ha `gcat.on` e il profilo pubblicato; altrimenti **in silenzio** (una gilda che non ha scelto non dice nemmeno di usare Accord). A un `ask` senza `a` risponde come oggi.
- **I suoi limiti non cambiano** (§6.3): una risposta per mittente ogni 10 minuti, 20 `data` e 40 risposte all'ora; le richieste automatiche contano con le altre. Proteggono chi risponde, non chi cerca, quindi restano anche con "nessun limite" (decisione 5): una risposta saltata per il limite fa solo dormire quella gilda 24 ore per chi chiede.

### 16.6 Find a guild

- *Discovered guilds* (§9.3) diventa **Find a guild** (*Trova una gilda*, Q275): una lista sola, una riga per gilda, con un comando a segmenti **All · Discovered · Catalogue** (predefinito *All*) e gli stessi filtri. *Discovered* sono le gilde chieste con il clic destro; *Catalogue* quelle arrivate da sole (§16.3, `c = 1`). Una gilda chiesta anche a mano resta *Catalogue* finché la sua gilda è in catalogo.
- **Le righe** come §9.3, con l'icona `campaign` e la parola *Catalogue* per le gilde arrivate da sole; mai il nome del giocatore chiesto. Una gilda arrivata da sola mostra lo stemma, non il logo (Q279).
- **Load full profile** (Q279), sulla pagina di una gilda arrivata da sola la cui risposta ha nominato un logo che non si tiene (con i loghi accesi), è **l'unica via** al logo di una gilda del catalogo: né il clic destro né una risposta lo portano. Al clic, se un membro ha risposto da meno di 60 s si chiede il solo logo (§6.7); altrimenti parte una richiesta **a mano** di §6, con i suoi limiti, al giocatore bersagliato se è di quella gilda, o a un membro che ha risposto in questa sessione, e il logo segue. Il nome del membro sta solo in memoria. Se non si può chiedere a nessuno, il pulsante è spento e il tooltip dice di fare clic destro su un membro (*Discover guild*).
- **Nessun limite** (CAT-06): `Discovered.MAX` (100) non vale più; la tabella scorre e si ordina come oggi. Una gilda non aggiornata da 30 giorni ha ancora l'età nel colore di avviso (§9.3); *Remove* la toglie, e una gilda tolta **non torna da sola** (`hidden`, nel file personale) finché chi guarda non la chiede con il clic destro.
- **Il clic destro dopo una risposta automatica** (Q280, deciso dal proprietario, 2026-12-04): per 10 minuti il membro non risponde di nuovo, quindi il pannello mostra la copia appena arrivata, non *No answer* (§16.16).
- **Avviso**: una gilda nuova arrivata da sola non fa un toast (sarebbe rumore in città); la riga di stato della pagina dice *N new guilds since you last looked* (Q278, deciso).
- **Stati vuoti**: *No guild yet. Guilds that list themselves appear here when you meet one of their members (target, mouse over or group); right-click a player and choose Discover guild for any other guild.*
- **Accessibilità**: le regole di §11; *Catalogue* ha l'icona, la parola e il tooltip, mai solo il colore.

### 16.7 Fiducia e spam

- **Confermato sempre**: la richiesta parte solo da un'unità, quindi il nome della gilda della risposta si confronta con `GetGuildInfo(unità)` come in §6.4, e una risposta di un'altra gilda si scarta. Resta ciò che §6.4 dice già: chi cerca non può provare che il profilo l'abbia scritto un ufficiale.
- **Gilde finte**: impossibili senza un'unità del gioco in quella gilda; un client modificato può solo mentire sul profilo della propria gilda, come oggi (ADR 0035).
- **Spam**: chi chiede manda al più una richiesta automatica ogni 5 s e una per gilda al giorno; chi risponde ha i limiti di §6.3 e la quarantena di `Transport` per chi inonda.

### 16.8 Riservatezza

- **Chi non ha gilda** fa sapere al membro incontrato, una volta al giorno per gilda, che ha Accord e nessuna gilda: il client di chi risponde non lo mostra e non lo salva (conta solo in `/accord debug`), come per il clic destro (§6.5). *What I share* (riga *Guild catalogue*, solo senza gilda) lo dice. Nessun interruttore del giocatore (ADR 0031).
- **La gilda in catalogo** manda il suo profilo pubblico a chi la incontra senza che lo chieda con un clic: è ciò che gli ufficiali scelgono (CAT-01), e il tooltip dell'interruttore lo dice.
- **Nessun nome** di membro esce, nessun canale mostra chi gioca, nulla si manda a terzi.

### 16.9 Traffico

- **Chi non ha gilda**: al più una richiesta automatica ogni 5 s (circa 60 B) e una per gilda al giorno; una risposta `data` per gilda nuova, `same` (circa 50 B) per una già tenuta e non cambiata. Una risposta `data` è di circa 650 B per un profilo ricco senza statistiche, e arriva a 3,3 KB con le descrizioni al massimo e i numeri di una gilda grande (§6.7, Q247). In una capitale con 200 gilde della fazione, il primo giorno al più 200 risposte (da circa 130 a 650 KB in tutto, distribuiti nei minuti in cui le incontra), poi solo quelle cambiate.
- **Chi risponde**: i limiti di §6.3, quindi al più 20 `data` all'ora (circa 50–65 KB/ora nel caso peggiore), come oggi (§10).
- **La gilda**: solo il record `gcat` (≤ 128 B) a ogni cambio; il budget di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) non cambia.
- Nessun messaggio periodico: senza incontri M24 non aggiunge traffico.

**Misura di M24.4** (`Tests/test_catalog_auto.lua`, simulatore): un personaggio senza gilda e 200 membri di 200 gilde, tutte in catalogo, incontrati uno ogni 6 s (1230 s). Byte sul filo, con il prefisso; profilo con tutte le parti accese e una descrizione di circa 330 caratteri, senza statistiche (gilde di un membro).

| | Chi cerca manda | Chi cerca riceve (tutte le risposte) | Ogni membro manda |
|---|---|---|---|
| Primo giorno (`data`) | 200 whisper, 12 000 B (60 B per gilda) | 129 592 B (circa 6,3 KB/min) | 3 whisper, 647–651 B |
| Il giorno dopo (`same`) | 200 whisper, 14 400 B (72 B per gilda, con `h`) | 9 600 B | 1 whisper, 48 B |

### 16.10 Guild Finder: che cosa si prende

Nulla del canale (`Net/Channel.lua`), del catalogo (`Data/Catalog.lua`) o della sua sincronizzazione (`Net/Sync.lua`): restano fuori come in §12.2. La lista e i filtri vengono già da Guild Finder (§12.1). Il nome della pagina *Find a guild* è quello di Guild Finder.

### 16.11 Che cosa cambia nel codice

| File | Che cosa | Passo |
|---|---|---|
| `Core/Features.lua` | l'interruttore `catalog`, `REQUIRES = { "discovery" }`, spento fino a M24.7 | M24.2 |
| `Data/GuildCatalog.lua` (nuovo) | l'insieme `gcat` (record, autorità, limiti); `GuildCatalog:Listed()` per chi risponde | M24.2 |
| `Net/Store.lua`, `Net/Sync.lua` | la definizione di `gcat` e il suo tipo di voci in `Sync.OWN` | M24.2 |
| `Data/Discovered.lua` | senza `MAX`; i campi `cat` (arrivata da sola), `asked` (sonno), `hidden` (tolta) | M24.2 |
| `Net/Discovery.lua` | `Discovery:Auto(unità)` con le regole di §16.4 (eventi, sonno, una alla volta, 5 s); `a` nell'`ask` e `c` nella risposta; chi risponde segue §16.5 | M24.3, M24.4 |
| `UI/DiscoveredGuilds.lua` e il suo modello, `UI/Discover.lua` | *Find a guild*: il segmento, *Catalogue*, la riga delle gilde nuove, *Remove* che nasconde, gli stati vuoti; *Load full profile* per il logo | M24.5 |
| `UI/ProfileEditor.lua`, `UI/ProfileEditorModel.lua` | l'interruttore di §16.2 nella pagina *Publish* | M24.6 |
| *What I share*, `Locale/*.lua`, `docs/specs/ui-icons.md` | la riga *Guild catalogue*; i testi nuovi nelle nove lingue; `campaign` per *Catalogue* | M24.5, M24.6 |
| `/accord debug`, sezione *Discovery* | richieste automatiche mandate, saltate (sonno, una alla volta, combattimento), risposte, silenzi; mai un nome o una gilda | M24.3, M24.4 |

**SavedVariables**: in `AzerothAccordPersonalDB.discovered[id]` i campi nuovi `cat`, `asked`, `hidden` (le voci vecchie restano valide); nel file della gilda l'insieme `gcat`. Nessuna impostazione nuova del giocatore; lo schema di salvataggio non cambia.

### 16.12 Da verificare nel gioco

| Che cosa | Perché | Passo |
|---|---|---|
| `UPDATE_MOUSEOVER_UNIT` e `GetGuildInfo("mouseover")` per un giocatore di un'altra gilda, e il nome con il cognome di Forever in `UnitFullName` | §16.4; provati solo con il client finto | M24.3, M24.7 |
| Molti whisper di addon brevi verso giocatori diversi in una capitale (uno ogni 5 s) senza righe "not found" né limiti del server | §16.4, [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-destinatari-dei-whisper) | M24.7 |
| La risposta di un membro con la versione 0.23 a una richiesta automatica (scartata perché senza `c`) | §16.3, Q278 | M24.7 |

### 16.13 Fatto in M24.2

L'interruttore `catalog` (spento, richiede `discovery`), l'insieme `gcat` e i campi nuovi dell'elenco. Non c'è ancora niente da vedere né una richiesta nuova.

- **`gcat`** (`Data/GuildCatalog.lua`, `ns.GuildCatalog`): record `catalog` = `{ on, since }`, `since` come giorno del reame `AAAAMMGG` (obbligatorio con `on = true`, conservato spegnendo), elenco chiuso dei campi, al più 128 B stimati (120 B con un GUID lungo) e 10 revisioni di un autore all'ora, contate anche da chi riceve. `GuildCatalog:Set(on)` scrive (solo GM e ufficiali; si accende solo con il profilo pubblicato; spegnere ciò che non è mai stato acceso non scrive nulla): lo userà l'interruttore di M24.6. `GuildCatalog:Listed()` è vero con l'interruttore acceso **e** il profilo pubblicato: lo userà chi risponde (M24.4). Bus `GCATALOG_CHANGED`.
- **Sincronizzazione**: tipo di voci `gcat` in `Sync.OWN` (chiave `"}" .. GUID`); un `HELLO` senza il record non porta `gc`. Il `BHELLO` di 1000 autori con ogni riepilogo resta sotto il limite di 720 B (**717 B** misurati): il prossimo campo in più non ci sta senza alzare il limite.
- **Client che non conoscono l'insieme** (fino alla `0.23`): il `REC` si ignora senza contare verso la quarantena (provato nel simulatore togliendo l'insieme a un client).
- **L'elenco** (`Data/Discovered.lua`): le voci hanno in più `cat` e `asked`. Una **nota** senza profilo, `{ g, f, r, asked, hidden }`, ricorda una gilda chiesta senza risposta (esce quando il sonno di 24 ore è finito) o tolta (`hidden`, che resta e non porta il profilo); `Get`, `Find`, `List` e `Count` non la danno mai. `Discovered:Asked(nome, fazione)` scrive il sonno, `Discovered:Note` lo legge. `Put` conserva `found`, `asked` e `cat`, e non riporta in elenco una gilda `hidden` con un'entrata arrivata da sola (`cat`).
- **Il limite di 100** vale ancora con `catalog` spento (CAT-06 parte con l'interruttore).
- **Resta**: *Remove* che nasconde invece di cancellare (M24.5); provato solo nei test, non nel client vero.

### 16.14 Fatto in M24.3

Le richieste automatiche di §16.4, con l'interruttore `catalog` ancora spento. Le risposte si contano e **non si tengono**: chi risponde e che cosa si tiene è M24.4.

- **`Discovery:Auto(unità)`** (`Net/Discovery.lua`): vale solo per `target`, `mouseover`, `party1..4` e `raid1..40` (una barra dei nomi è rifiutata). Restituisce la richiesta, o `false` e il motivo. Gli eventi si registrano solo con `catalog` acceso. Nulla in chat, nessun inspect, e la richiesta non è quella del pannello *Discover*.
- **La richiesta**: `ask` con `a = 1`, `n` e, per una copia tenuta, `h`; `guildless`, scadenza 15 s. `asked` si scrive con `Discovered:Asked` quando il messaggio entra in coda.
- **A parte dalle richieste a mano**: non entrano in `ASK_LIMIT` né in `ASK_EVERY`. In più si salta (`recent`) un giocatore chiesto a mano negli ultimi 10 minuti, o una gilda con una richiesta a mano in attesa. Una gilda `hidden` non si chiede mai da sola.
- **Una alla volta**: la successiva parte almeno 5 s dopo, e mai prima di 15 s se la precedente è senza risposta; poi il client riguarda le unità ancora presenti. Venti gilde in un'incursione partono una a una; venti passate sotto il mouse in un secondo ne fanno partire una, le altre al prossimo incontro.
- **`/accord debug`**, sezione *Discovery*, con `catalog` acceso: chieste, senza risposta, risposte per tipo e salti per motivo (`sleep`, `wait`, `combat`, `boss`, `instance`, `held`, `login`, `recent`, `hidden`, `send`). Mai un nome o una gilda.
- **Resta** (M24.4): tenere le risposte solo con `c = 1`, marcarle `cat`, controllare la gilda dell'unità, e dare a `AskedFor` (le candidature) anche i membri chiesti da soli. Provato solo nei test, **non nel client vero** [verify].

### 16.15 Fatto in M24.4

Chi risponde e che cosa si tiene, con l'interruttore `catalog` ancora spento.

- **Chi risponde** (`Net/Discovery.lua`): a un `ask` con `a` risponde solo con `GuildCatalog:Listed()` (interruttore degli ufficiali e profilo pubblicato), con `data` o `same` e `c = 1`; mai `none`. Altrimenti silenzio, e **non si segna il mittente**: un clic destro subito dopo riceve risposta. I limiti di §6.3 sono quelli di prima e contano insieme richieste automatiche e a mano. Con `catalog` spento nessuna richiesta automatica ha risposta.
- **Che cosa si tiene**: solo una risposta con `c = 1`, della gilda e della fazione che il gioco ha dato per l'unità; la copia ha `cat` ed è confermata; `same` vale solo per l'impronta mandata. Il resto si scarta (`unlisted`, `guild`, `faction`, `shape`, `same`) e la gilda dorme 24 ore. Nulla in chat, nessun toast, **nessun logo chiesto** (un logo tenuto con la stessa impronta resta).
- **Clic destro che sorpassa la richiesta automatica**: il membro manda una sola risposta ogni 10 minuti, quella alla richiesta automatica; la prende la richiesta a mano, il pannello la mostra e la gilda è marcata `cat` (§16.6). Valgono la gilda dell'unità e l'impronta mandata dalla richiesta automatica, anche per un clic destro dalla chat.
- **Candidature**: `Discovery:AskedFor` dà anche i membri la cui risposta automatica è stata tenuta (in memoria, per la sessione), quindi *Apply* funziona anche dal catalogo.
- `/accord debug`: la riga *automatic* conta anche, per chi risponde, le richieste automatiche ricevute e risposte.
- **Lasciato a M24.5** e deciso lì dal proprietario (§16.16): *(1)* il logo «all'apertura della pagina», che non aveva a chi essere chiesto (un membro manda `logo` solo entro 60 s dalla sua risposta, §6.7, e chi cerca non conserva il suo nome, Q147); *(2)* il clic destro entro 10 minuti da una risposta automatica, che non riceveva risposta.
- Provato nei test e nel simulatore (anche con un membro che ignora `a`, come fino alla `0.23`), **non nel client vero** [verify].

### 16.16 Fatto in M24.5

*Find a guild* di §16.6, con l'interruttore `catalog` ancora spento (spento, la pagina è quella di §9.3 e *Remove* cancella come prima).

- **La pagina** (`UI/DiscoveredGuilds.lua`, `UI/DiscoverModel.lua`): il nome *Find a guild*; il segmento *All · Discovered · Catalogue* (per la sessione) sopra i filtri, che valgono per tutte le righe e che *Reset filters* azzera senza toccare il segmento; la colonna *Source* con `campaign` e *Catalogue* per le gilde `cat` (vuota per le altre); la riga *N new guilds since you last looked* (le gilde `cat` trovate dopo l'ultimo sguardo: l'ora dell'apertura e della chiusura della pagina in `discoveredSeen` del file personale); gli stati vuoti.
- ***Remove*** (`Data/Discovered.lua`): lascia la nota `hidden` (§16.13). La gilda non si chiede e non rientra da sola, nemmeno con un logo arrivato tardi. La riporta il clic destro su un suo membro, anche su uno chiesto o sentito meno di 10 minuti prima (torna la copia tenuta in memoria, senza mandare nulla).
- **Il logo** (proprietario, 2026-12-04, Q279): nessun logo nell'elenco per le righe `cat` e nessuna richiesta all'apertura di una pagina. La voce tiene `lg`, l'impronta del logo nominata dall'ultima risposta; *Load full profile* (`Discovery:LoadTarget`, `LoadFull`; icona `download`) compare solo quando `lg` non è il logo tenuto. Chi si chiede, in ordine: il membro che ha risposto **da meno di 60 s** nominando quel logo (parte il solo `lask`, che non è una richiesta di profilo e non conta nei limiti); il **bersaglio** di quella gilda; i membri che hanno risposto in questa sessione (`AskedFor`, i più recenti prima), saltando chi ha risposto da solo da meno di 10 minuti. La richiesta conta nei limiti a mano, porta `n` e l'impronta tenuta, e per un membro chiesto per nome vale solo una risposta della gilda della pagina. È **silenziosa in chat** (il membro non l'ha scelto chi gioca): la pagina resta sulla gilda e scrive *in viaggio* o *nessuna risposta*. Dopo un `/reload` non ci sono membri in memoria: il pulsante è spento finché non si bersaglia un membro. **Il clic destro non porta il logo di una gilda del catalogo** (proprietario, 2026-12-04: *solo col pulsante*), nemmeno quando sorpassa la richiesta automatica; per ogni altra gilda lo porta come sempre.
- **Una richiesta apre la pagina *Discover* una volta sola**: l'ispezione che arriva dopo non riporta più la pagina sull'ultima richiesta (succedeva anche con *Ask now*, #481).
- **Il clic destro dopo una risposta automatica** (proprietario, 2026-12-04, Q280; `Net/Discovery.lua`): per 10 minuti dalla risposta (il tempo in cui il membro non risponde, §6.3) non parte nulla; il pannello mostra quella risposta come se fosse del clic destro, apre la pagina e la scrive in chat. Vale anche per il pulsante *Discover* del bersaglio, per `/accord guild Nome` e per *Ask now* delle candidature, e non conta nei limiti delle richieste. Un membro fino a `0.23` risponde senza `c` (§16.3): la risposta non entra da sola, ma al clic destro si mostra e la gilda entra **a mano**. Per una gilda entrata a mano, entro 60 s dalla risposta il clic destro chiede anche il logo (§6.7). La memoria è della sessione: dopo un `/reload` il clic destro entro i 10 minuti dice ancora *No answer*, con la copia sotto.
- ***What I share*** (§16.8): senza gilda la riga *Guild catalogue* e un'introduzione propria.
- **Resta**: il segno `cat` non si toglie quando una gilda esce dal catalogo (una risposta al clic destro non porta `c`), anche se §16.6 dice *finché la sua gilda è in catalogo*. Provato nei test, **non nel client vero** [verify].

### 16.17 Fatto in M24.6

L'interruttore degli ufficiali di §16.2, con l'interruttore `catalog` ancora spento (spento, la pagina *Publish* non lo mostra).

- **Dove** (`UI/ProfileEditor.lua`): sotto gli interruttori delle parti, *List in the realm catalogue*, con il tooltip di §16.2 (anche da spento) e una riga sotto il nome (*Publish the profile first* finché il profilo non è pubblicato).
- **Si salva subito** (`Editor:SetCatalog`, `GuildCatalog:Set`): non fa parte della bozza né di *Publish* / *Save changes*. Si usa solo con il profilo pubblicato; oltre 10 revisioni in un'ora lo dice e l'interruttore resta com'era.
- **Profilo ritirato**: l'interruttore è disattivato e mostra la scelta, che resta; nessuno risponde (`GuildCatalog:Listed()`). Pubblicando di nuovo, la gilda torna in catalogo.
- In modalità demo è spento e disattivato. `UI/ProfileEditorModel.lua` non è cambiato. Nessuna icona nuova.
- Provato nei test e nel simulatore, **non nel client vero** [verify].

### 16.18 Fatto in M24.7

L'interruttore `catalog` è **acceso**; i passi §16.13–§16.17 che lo dicono spento descrivono lo stato di allora. La checklist nel gioco è [docs/checklists/M24.md](../checklists/M24.md), con le verifiche di §16.12. La `v0.24.0` la tagga il proprietario dopo la checklist. Provato nei test, **non nel client vero** [verify].
