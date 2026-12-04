# Stile dell'interfaccia: la famiglia di FDCP

> Specifica del passo **M6.8**. Vale per M6.9 (media e font), M6.10 (tema), M6.11 (widget), M6.12 (finestra e schede),
> M6.13 e M6.14 (viste), M6.15 (Info e crediti), M6.16 (anteprime). Decisione in
> [ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md).
>
> **Dal 2026-11-27** la struttura (ruoli di colore, stati, forme, tipografia, misure dei componenti) segue le regole di
> **Material 3** di [§9](#9-le-regole-di-material-3-adr-0027) ([ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)):
> dove §3 dice altro su misure e stati, vale §9.

## 0. Base e come si legge

La **base** è `docs/specs/ui-style.md` di Finland Dragon Credit Points (FDCP), nel repository fratello
`../finland-dragon-credit-points`: lo stesso proprietario, GPL-3.0, lo stile del sito della community NEBULA. Questo
documento **non lo ripete**: scrive solo le **differenze**. Dove qui non si dice nulla, vale FDCP così com'è: token
(§2), componenti e come si costruiscono in gioco (§3), font e licenze (§4), verdetti di fattibilità (§5), forme,
ombre, movimento e spaziatura (§2.2), texture e prestazioni (§7).

FDCP si **legge soltanto**: non si modifica mai e non diventa una libreria condivisa. I suoi file si **copiano e si
adattano** ai nomi di Accord ([ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md)). Regole che
restano quelle di sempre: nessuna arte di Blizzard nel repository, nessun testo scritto nel codice (ogni stringa è
una chiave di locale, `enUS` e `itIT`), nessun colore scritto fuori da `UI/Theme.lua`.

## 1. Nomi e prefissi

| Cosa | FDCP | Azeroth Accord |
|---|---|---|
| Cartella dell'addon e percorso dei media | `FinlandDragonCreditPoints/Media/` | `AzerothAccord/Media/` (`Interface\AddOns\AzerothAccord\Media\`) |
| Tabella globale dei dati salvati | `FDCPDB` | `AzerothAccordDB` (account) e `AzerothAccordCharDB` (personaggio), come in [SPEC-03](SPEC-03-data-model.md) |
| Oggetti font (`CreateFont`) | `FDCPFont<Id>` | `AzerothAccordFont<Id>` (`Display`, `Title`, `Body`, `Medium`, `SemiBold`, `Mono`, `MonoMedium`, `Eyebrow`, `Header`…, gli stessi `<Id>` di FDCP) |
| Spazio dei nomi del codice | `FDCP.Theme`, `FDCP.Assets`… | `ns.Theme`, `ns.Assets`, `ns.Motion` e, per i widget, `ns.Widgets` (fino a M6.14 si chiamava `ns.Kit`; `ns.addon.Theme`… per i test, come in FDCP) |
| Nomi dei frame globali | `FDCP…` | `AzerothAccord…` |
| Chiavi di locale | quelle di FDCP | quelle di Accord (`Locale/enUS.lua`, `itIT.lua`); i testi nuovi di questa famiglia (temi, Aspetto, Info, crediti) hanno chiavi proprie e un test controlla che nulla arrivi a schermo senza chiave (M6.14) |
| Slash command | `/fdcp` | `/accord`, `/acc` (invariati, [SPEC-04 §4](SPEC-04-ui-guild-tab-shell.md)) |

I file media hanno gli stessi nomi di FDCP (`rr_fill_8`, `shadow`, `glow_s`, `logo_256`…; per le icone, da M13.6, l'atlante
`symbols` di §9.10) più i loghi NEBULA
(§5). `UI/Assets.lua` resta la tabella unica di texture e font; `tools/check_addon.py` controlla che ogni file di
`Media/` sia in tabella e in `docs/third-party.md` (M6.9).

## 2. Dove si salvano le impostazioni dell'aspetto

FDCP le salva per personaggio; **Accord le salva per account**, perché tema e font sono gusti della persona, non del
personaggio, e le impostazioni personali di Accord (notifiche, Discord) stanno già lì
([SPEC-04 §6](SPEC-04-ui-guild-tab-shell.md#6-impostazioni-m61)).

| Chiave | Valori | Predefinito |
|---|---|---|
| `account.settings.theme` | `nebula`, `aurora`, `accord` | `nebula` |
| `account.settings.effects` | booleano: bagliori e testo neon | `true` |
| `account.settings.animations` | booleano: tutto il movimento di `Motion` | `true` |
| `account.settings.font` | `addon` (Orbitron, Outfit, JetBrains Mono) o `game` (font del gioco) | `addon` |
| `account.settings.vision` | `normal`, `rg` (rosso-verde), `by` (blu-giallo): la visione dei colori, §10 | `normal` |

- Le chiavi entrano in `Config.SCHEMA` con tipo ed enumerazione (un valore sbagliato torna al predefinito), e in
  `Config` nasce una **migrazione di schema da 1 a 2** (M6.10): aggiunge i quattro valori agli account esistenti senza
  toccare altro ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)). Un account con schema
  più nuovo resta in sola lettura, come oggi.
- Le legge `Theme` (`Theme.Load`, `Theme.EffectsOn`, `Theme.AnimationsOn`) all'accesso. Il cambio si vede **subito**,
  senza `/reload`, tranne il font: un file di font nuovo si legge solo al riavvio del client, e il manuale lo dice.
- Si cambiano dalla scheda **Aspetto** di Settings (M6.14). Una modifica emette `SETTINGS_CHANGED` come le altre.
- La posizione e la dimensione della finestra restano per personaggio (`char.ui`), come ora.

**Stato (M6.10).** Fatto: le quattro chiavi sono in `Config` (regole con enumerazione, predefiniti, migrazione 1 → 2 idempotente per l'account; il passo 2 del personaggio non cambia nulla e porta solo la versione a 2). `Config:Set` emette `CONFIG_CHANGED(percorso)` sul Bus e `UI/Theme.lua` lo ascolta: tema, effetti e font si vedono subito (il font, come detto sopra, si rilegge davvero solo al riavvio); `Theme.Apply` emette `THEME_CHANGED(idTema)`. `Theme.Set(id)` salva e applica un tema; `Theme.EffectsOn()` e `Theme.AnimationsOn()` leggono gli interruttori (rispondono «sì» finché i dati non sono caricati). Gli `<Id>` dei font sono quelli di FDCP: `Display`, `DisplaySmall`, `H1`, `H2`, `Body`, `BodyMedium`, `Small`, `Eyebrow`, `Th`, `Tab`, `Button`, `Mono`, `MonoMedium`, `MonoSmall` (oggetti `AzerothAccordFont<Id>`). La scheda Aspetto che li cambia e il relativo `SETTINGS_CHANGED` sono arrivati con M6.14 (vedi lo stato di M6.14 in §3).

## 3. Le viste come schede

Le cinque viste diventano le **schede** orizzontali di FDCP §6 (sostituiscono la navigazione a sinistra di
[SPEC-04 §2](SPEC-04-ui-guild-tab-shell.md#2-il-pannello)):

| Scheda | Vista | Note |
|---|---|---|
| **Roster** | Roster, scheda membro | selettore a pillole per raggruppato / tabella dove serve |
| **Professions** | professioni, ricette, "who can craft" | |
| **Reputation** | like, indice sociale, mappa dei gruppi | |
| **Bank** | i sette modi della banca | |
| **Settings** | Impostazioni | **selettore a pillole** a due segmenti: *Settings* e *Info* (crediti, [M6.15](../roadmap/M6-release.md)); l'Aspetto è una card della prima |

**Da M13.7** le viste non sono più schede in alto: sono le pagine delle destinazioni della barra di navigazione a sinistra
([§9.11](#911-navigazione-due-livelli-proprietario-2026-11-27)), e la riga in alto ha le schede delle pagine di una sola
destinazione.

Restano vere le regole attuali: una vista non ancora pronta non compare, la scheda scelta per ultima si ricorda per
personaggio (`char.ui.lastView`), una vista che solleva un errore mostra il suo testo di errore e non toglie le altre,
i badge (richieste della banca) stanno sul titolo della scheda.

**Lo stesso pannello in due contenitori** ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)):

| | Finestra autonoma | Dentro la finestra Gilda |
|---|---|---|
| Cornice | finestra propria come FDCP §6: **barra del titolo di 52 pt** (logo, "AZEROTH ACCORD" in Orbitron, stato della sincronizzazione, Finestra gilda, feedback, chiudi), raggio 12, ombra, mobile, Esc | la finestra Gilda **vestita del tema** finché la linguetta Accord è aperta (M6.18, sotto): cornice tematica con raggio 12 e ombra, il nome della gilda al posto del titolo, la croce del tema, le linguette come tessere; il pannello riempie l'area dei contenuti di `CommunitiesFrame` |
| Schede | barra delle schede da 48 pt sotto il titolo, con l'indicatore da 3 pt (§9.6) | la stessa barra delle schede, in cima al pannello |
| Ricerca della pagina | a destra della barra delle schede | uguale |
| Ricerca globale ([SPEC-04 §9](SPEC-04-ui-guild-tab-shell.md#9-ricerca-globale-486-revisione-u-03), #486) | pulsante con la lente nella barra del titolo | icona in fondo alla riga delle schede |
| Dimensione | 1380 × 720 predefinita dal 2026-11-27 (era 920 × 600, troppo stretta per il Roster nel gioco), mai più larga né più alta dello schermo e sempre tutta dentro (2026-11-29: si sposta di quanto si sposta il puntatore, si ferma sul bordo e torna subito indietro; posizione salvata dal centro); minimo 720 × 460, ridimensionabile (confermata in M6.12; era 640 × 400 in SPEC-04 §3) | quella dell'area di Blizzard, senza ridimensionare |
| Ricordo | posizione e dimensione per personaggio | nessuno |

**La finestra Gilda nel tema (M6.18, `UI/GuildSkin.lua`).** Il proprietario ha chiesto che tutto ciò che il giocatore vede
sia nel nuovo aspetto, anche il nome, la cornice e le linguette a lato: finché il pannello Accord è aperto, la finestra
`CommunitiesFrame` è vestita del tema. L'addon **non sostituisce né chiama funzioni di Blizzard** (nessuna
`SetDisplayMode`, nessun `hooksecurefunc` in più: ADR 0003, GT-04): rende **trasparenti** (`SetAlpha(0)`, il valore vecchio è
ricordato e rimesso) le parti grafiche della cornice di Blizzard e disegna dietro e sopra frame propri.

- *Cornice.* Si azzerano l'alfa delle texture della finestra, di `NineSlice`, `TitleContainer`, `PortraitContainer` e, nell'`Inset`,
  di `NineSlice` e `Bg`; dietro si disegna un frame dell'addon (`Theme.Panel`: riempimento `bg`, anello `border`, raggio 12,
  ombra e luce alta), con il logo da 24 pt e il **nome della gilda** in `H1` `text-1` e una linea `border-subtle` sotto
  (44 pt di titolo).
- *Croce.* Il pulsante di chiusura di Blizzard resta quello che chiude (le sue texture diventano trasparenti); sopra di esso un
  frame senza mouse porta la croce dell'icona `cross` (`text-2`, `text-1` al passaggio).
- *Linguette a lato.* Le quattro di Blizzard (finché la linguetta Accord è aperta) e la nostra (sempre) hanno una **tessera** da
  44 pt (`surface-2`, anello `border`; scelta: `secondary-container` senza anello né bagliore, M12.8): delle linguette di Blizzard si
  rendono trasparenti tutte le texture tranne l'icona, che resta (è ciò che la linguetta fa). La nostra è un pulsante semplice
  con il logo tondo, senza il modello di linguetta di Blizzard, e porta il segno con il conteggio delle richieste.
- *Quando.* La veste si mette quando si apre il pannello Accord e si toglie (alfa ripristinato, frame nascosti) quando si
  sceglie una linguetta di Blizzard, si chiude la finestra o si cambia comunità: i contenuti di Blizzard (chat, roster, vantaggi)
  restano sulla loro grafica. Il tema cambiato si vede subito.
- *Prudenza.* Ogni parte è cercata per nome sotto `pcall`: una finestra con un'altra struttura fa perdere una parte
  dell'aspetto, mai un errore; `/accord debug` (sezione "Guild window skin") dice quante parti ha trovato. **Non verificato nel
  client**: i nomi delle parti (§7).

L'area dentro la finestra Gilda è stretta: le tabelle usano le
colonne scelte dal giocatore e il pulsante **Pop out** apre la stessa vista nella finestra autonoma, più larga.

Densità: come FDCP (righe di 36-40 pt, testo 13 pt). Una gilda di 1000 membri resta sulle righe riciclate da un pool
(DataTable, M6.11): nessuna regione creata durante un aggiornamento.

**Stato (M6.11).** Fatto: i widget di FDCP §3 sono in `UI/Widgets/` (`Core.lua`: Button, Card, Badge, Tabs, Segmented,
Chip, TitleBar, Dialog, EditBox, ChoiceList; `Controls.lua`: Switch, Slider, Select, Snackbar, Skeleton, ClassMark;
`DataTable.lua`, `ThinBar.lua`, `Tooltip.lua`). Scelte, tutte da provare in gioco:

- **Nome.** Il vecchio aspetto (`UI/Widgets/Base.lua`, usato da tutte le viste) teneva `ns.Widgets` fino a M6.14, e i
  nomi coincidevano (`Button`…): i widget nuovi stavano in **`ns.Kit`**. M6.14 ha tolto `Base.lua` e rinominato `Kit` in
  `Widgets` (vedi lo stato di M6.14); qui sotto i nomi `Kit.` sono quelli di allora.
- **DataTable senza ScrollBox.** Come in FDCP la tabella è un pool proprio di righe, con la **rotellina**, che si
  comporta allo stesso modo su ogni client: non serve né `ScrollBox`/`DataProvider` né il ripiego `FauxScrollFrame` (la
  riga «ScrollBox + DataProvider» del verdetto di §5 si legge così). L'intestazione sta fuori dalla lista, la colonna
  ordinata ha freccia e `accent-text`, un indicatore sottile a destra mostra dove si è in una lista lunga (non si trascina).
  Un ordinamento calcola la chiave di ogni riga una volta sola; un aggiornamento o uno scorrimento riempie al massimo il
  pool (40 righe, che cresce fino a 100 solo se la finestra si fa più alta) e non crea regioni. Le colonne fisse e
  flessibili restano; le colonne **fisse a sinistra e a destra come liste sincronizzate** non sono state fatte (nessuna
  vista di Accord ne ha bisogno: i pannelli sono stretti e le colonne le sceglie il giocatore).
- **Schede.** *Superato da [§9.6](#96-componenti) con M12.7: niente riquadri, tinta né badge `accent`.* Dal 2026-11-27 (proprietario) le schede delle viste sono **riquadri arrotondati** (`surface-2`, anello
  `border-subtle`) con l'**icona** della vista (dall'atlante delle icone, [§9.10](#910-icone-material-symbols-proprietario-2026-11-27), `Shell.VIEW_ICONS`) prima del nome;
  i riquadri sono tutti uguali e quella attiva si distingue solo come nelle schede di Material Design 3: la
  **sottolineatura `accent` da 2 pt** in fondo al suo riquadro (scorre da una scheda all'altra) e nome e icona in
  `accent-text` invece di `text-2` / `text-3` (prima `text-1`: il proprietario non la distingueva, "non è arancione"), con
  il riquadro velato d'`accent` al 18 %; niente bagliore né anello colorato (`Widgets.Tabs(..., { boxed = true })`). Le
  pagine della Banca stanno in una card `surface-1` con anello `border-subtle`, a 14 pt dal bordo, e l'elenco degli
  oggetti ha un'intestazione come la DataTable. Senza `boxed` resta la barra con l'indicatore da 2 pt, che **scorre** da una
  scheda all'altra in 200 ms (`Translation`, poi si posa) e si dissolve solo alla prima comparsa; una scheda può avere un **badge con il conteggio** (le richieste in attesa della
  Banca: `Tabs:SetBadge(id, testo|nil, tono)`; il testo lo passa il chiamante).
- **Tooltip.** *Le due forme di oggi sono in [§9.6](#96-componenti) (M12.7).* Un solo frame proprio dell'addon (`AzerothAccordTooltip`, strato `TOOLTIP`, creato al primo uso): dal
  2026-11-27 un riquadro scuro, fondo `surface-1` con anello `border`, il titolo in `accent-text` e le righe in `text-1`
  (prima era invertito: fondo `text-1`, testo `bg`); i conteggi di una o due cifre sono pallini tondi; larghezza fino a 280 pt, il mouse lo attraversa. `Tooltip.Attach(frame, testo|righe|funzione)`;
  il `GameTooltip` del gioco solo per gli oggetti (`Tooltip.Item`, `AttachItem`) e mai riskinnato.
- **Testi e colori.** Un widget non contiene frasi: ogni testo lo passa il chiamante già tradotto; ogni colore è un
  token del tema, tranne il bianco dello strato di passaggio del mouse (`-- theme-ok`). `tools/check_addon.py` fallisce
  su un testo o un colore scritti dentro i cinque file.
- **Segno di classe.** Il quadratino con bagliore resta nascosto finché `PaintClassMark` non gli dà il colore del
  gioco (che `Theme.Apply` non tocca); `ClearClassMark` lo nasconde di nuovo per le righe riciclate.

**Stato (M6.12).** Fatto: `UI/Window.lua` e `UI/Shell.lua` usano il kit e il tema; le proposte di M6.8 sono confermate
(920 × 600, minimo 720 × 460; ricerca a destra delle schede; nessuna barra del titolo nella finestra Gilda). Scelte:

- **Stato della sincronizzazione.** Nella finestra autonoma è il sottotitolo mono della barra del titolo; nella finestra
  Gilda, che non ha barra del titolo, è una riga sottile (24 pt, `MonoSmall`, `text-3`) in fondo al pannello.
- **Finestra gilda** (proprietario, 2026-11-30; prima *Pop in*, visibile solo con la finestra Gilda aperta). Pulsante di
  testo a sinistra del feedback, visibile a **ogni personaggio in gilda**: un clic apre la finestra Gilda del gioco, se è
  chiusa (mai in combattimento: una riga in chat lo dice), e chiude la finestra autonoma; con *Apri Accord nella finestra
  della gilda* acceso il pannello torna lì. L'addon non apre la finestra senza un clic (ADR 0003, aggiornamento
  2026-11-30). Anche un clic sulla linguetta chiude la finestra autonoma: il pannello non resta mai in due posti, né la
  finestra aperta e vuota. Non provato nel client vero.
- **Feedback** (proprietario, 2026-11-30). Un pulsante icona denso con `bug_report` e il tooltip *Send feedback*: nella
  finestra autonoma a sinistra della chiusura (*Finestra gilda* alla sua sinistra); nella finestra Gilda, che non ha barra del
  titolo, in fondo alla riga delle schede, a destra di Pop out. Non sta sulla barra di navigazione, che ha solo
  destinazioni (§9.11). Apre un dialog largo 480 (`UI/Feedback.lua`): perché i feedback contano, il grazie, GitHub
  Issues (canale principale e più rapido) e i commenti di CurseForge, ognuno in una casella da copiare
  (`CopyBox.Link`, la stessa della pagina Info), il suggerimento Ctrl+C, `/accord debug`; Esc e *Chiudi* lo chiudono.
  I due indirizzi sono chiesti dal proprietario; non provato nel client vero.
- **Ricerca.** Un `EditBox` del kit (segnaposto *Search*), 200 pt nella finestra e 150 pt nella finestra Gilda; visibile
  solo mentre la vista aperta ha `search = true` (Settings non ce l'ha). Pop out (secondario) le sta a destra, solo nella
  finestra Gilda.
- **Schede.** `Kit.Tabs` prende le schede quando nasce: una vista che si registra dopo fa nascere una barra nuova. Il
  conteggio della Banca è un badge `accent` (`99+` oltre 99), non più "(n)" nel nome. Un clic sulla scheda di una vista
  fallita la ricostruisce.
- **Cornici.** Finestra: `Theme.Panel` raggio 12, riempimento `bg`, bordo `border`, ombra, linea di luce in alto.
  Finestra Gilda: una texture quadrata `bg` (gli angoli dell'area di Blizzard restano coperti), nessun bordo. La maniglia
  di ridimensionamento è l'icona `dashed` (`south_east`, [§9.10](#910-icone-material-symbols-proprietario-2026-11-27); `text-3`, `accent-text` sotto il mouse), nessuna
  texture di Blizzard.
- **Linguetta.** Icona invariata (SPEC-10 Q2); il badge delle richieste è il badge del kit (`err` / `on-error`, M12.8).
- Le viste (corpo del pannello) restano col vecchio aspetto fino a M6.13-M6.14 (M6.13 ha fatto Roster, scheda e Professions): ognuna riceve un frame semplice che
  riempie il corpo, con 16 pt di margine.

**Stato (M6.13).** Fatto: Roster, scheda membro e Professions usano il kit (`UI/Roster.lua`, `UI/MemberCard.lua`,
`UI/CopyBox.lua`, `UI/Professions.lua`; nessuno usa più `ns.Widgets` né `ns.Skin`). Il kit è cresciuto di due cose
(restano compatibili con i test di M6.11):

- **`DataTable` con ordinamento del chiamante e colonne variabili.** `opts.onSort(id)`: il clic su un'intestazione
  chiama il chiamante, `SetData` conserva l'ordine ricevuto e il punto di scorrimento, `SetSortMark(id, discendente)`
  disegna la freccia (il Roster ordina nel proprio modello, che raggruppa per account). `SetColumns(colonne)`: un altro
  insieme di colonne riusando intestazioni e celle (il selettore delle colonne del Roster). `SetData(lista, true)`
  conserva il punto di scorrimento anche in una tabella che ordina da sola (Professions). Il testo vuoto va a capo.
- **`Kit.Menu`** (`Controls.lua`): un elenco a comparsa di voci con la spunta (`checked`, `keepOpen`, `header`), senza
  `UIDropDownMenu`; sostituisce `W.ShowMenu` nelle viste di M6.13 (e in Settings da M6.14).

I filtri a scelta singola sono `Kit.Select` (la prima voce è "tutti"), quelli sì/no `Kit.Chip`. Scelte: la riga del Roster è alta 28 pt (era 18) e la tabella mostra meno righe, ma si legge; la barra degli strumenti
va a capo se non c'è posto (pannello stretto, scheda aperta); la scheda scorre con la rotellina e con la barra di
§9.9 (le sezioni sono in un frame che taglia). **Non provato nel client:** l'aspetto reale (9-slice, bagliori, quadratino di classe), il taglio dei
figli (`SetClipsChildren`) nella scheda, la rotellina sulla scheda e sulle liste, il popup del `Kit.Menu` e dei `Kit.Select`
sopra la finestra Gilda, la larghezza della barra con le schede in italiano, il tooltip dell'addon sulle righe.

**Stato (M6.14).** Fatto: tutte le viste usano il kit e il tema; `UI/Skin.lua` e `UI/Widgets/Base.lua` non esistono più
e il kit si chiama **`ns.Widgets`** (`AzerothAccord.Widgets` nei test; nei file la variabile locale è `Widgets`).

- **Reputation** (like, indice sociale, mappa dei gruppi, compagni suggeriti) e **Bank** (le sette modalità): le
  modalità sono una fila di **chip** (`Widgets.ChipRow`, nuovo: uno selezionato, `:SetItems`, `:Select`, `.buttons`),
  e così le schede della banca, il periodo e l'ordine delle donazioni e il tipo di richiesta. Gli elenchi restano pool di
  righe propri (righe da 28-30 pt, `Widgets.RowHover`, l'ultima riga tagliata da `SetClipsChildren`); i like hanno
  l'intestazione della `DataTable` (Th, `text-3`, la colonna ordinata in `accent-text`). La mappa dei gruppi è una card;
  i colori dei gruppi sono token (`Theme.SERIES`: `accent`, `neon`, `ok`, `warn`, `accent-2`, `grad-4`, `err`,
  `text-3`). Le caselle della banca sono quadrati arrotondati `surface-2` con il bordo `accent` al passaggio del mouse;
  il grafico del denaro è una card con barre `accent`; il modulo delle richieste è una card con tre `Widgets.EditBox` e
  i due filtri sono chip. Il tooltip di una richiesta è quello dell'addon; quello degli oggetti resta quello del gioco.
- **Settings**: card che prendono l'altezza di ciò che mostrano (`stackCard`), in colonne (§9.13), con la nuova card **Aspetto**
  per prima: tema (un `Widgets.Segmented` Nebula / Aurora / Accord), effetti neon e animazioni (`Widgets.Switch`), font
  (Segmented: font di Accord / font del gioco). Ogni modifica passa da `SettingsModel.SetLook(chiave, valore)`:
  `Config:Set` (che emette `CONFIG_CHANGED`, così `Theme` ridipinge subito) e poi `SETTINGS_CHANGED(chiave)`. Le notifiche
  sono interruttori, le colonne del Roster chip; il menu del main è `Widgets.Menu`. `SettingsView.AddPage(id, def)`
  prepara le sotto-pagine (il selettore a pillole compare dalla seconda pagina: M6.15 aggiunge *Info*).
- **Diagnostica**: la finestra di `/accord debug` è un `Widgets.Dialog` come la `CopyBox`.
- **Scheda nella finestra Gilda**: l'icona è il logo dell'addon (SPEC-10 Q2) e il tooltip quello dell'addon.
- **Colori**: `tools/check_addon.py` ha `check_ui_colours` (come FDCP): nessun colore esadecimale, codice `|c`, numero dato
  a un `Set…Color`/`SetColorTexture`/`SetGradient`/`CreateColor` o riga di tooltip colorata con numeri fuori da
  `UI/Theme.lua`; `-- theme-ok` esenta una riga. I colori del tooltip del gioco (bianco, grigio, oro) vengono da
  `Theme.GameColor`; il colore di classe da `Widgets.PaintName` (`Theme.ClassText`), quello di qualità da `Theme.TextRGB`. Sui temi chiari
  `Theme.TextRGB` scrive la tinta leggibile di `Theme.Readable` (2026-11-30): il colore del gioco scurito, a parità di
  tonalità, fino a 4,5:1 sulla superficie più scura di una riga (`secondary-container`); il bianco di un oggetto comune
  diventa `text-1` (sul bianco era 1,0:1, il verde 1,3:1). Sui temi scuri il colore del gioco resta com'è. Allo stesso
  modo, ma a 3:1 e senza passare a `text-1`, si scuriscono il quadratino di classe (`Widgets.PaintClassMark`) e l'icona
  del ruolo del Roster e della scheda (sostituisce il fattore 0,7). Le icone dentro un testo passano da
  `Assets.SurfaceIconText` (colore del testo), mai bianche.
- **Testi**: `Tests/test_ui_texts.lua` controlla che nessun file di `UI/` dia a un widget una parola propria e che un
  client italiano mostri, in ogni vista, modalità, scheda e finestra, solo pezzi di stringhe italiane e i dati della
  gilda (nomi, oggetti, gradi, zone, classi del gioco, nomi degli insiemi di dati salvati).

**Non provato nel client:** l'aspetto reale di tutte queste viste (9-slice, chip, interruttori, card che si adattano
all'altezza del testo: in gioco `GetStringHeight` dipende dal font), lo scorrimento e il taglio degli elenchi, il
cambio di tema, effetti, animazioni e font dalla card Aspetto senza `/reload`, la pagina nella finestra Impostazioni del
gioco (sfondo `bg` dentro la cornice di Blizzard), il logo come icona della scheda della finestra Gilda.

## 4. I tre temi

- **Nebula** (predefinito, scuro) e **Aurora** (chiaro): **i token di FDCP §2.1, invariati**. Le due famiglie devono
  sembrare una sola, quindi nessun valore cambia.
- **Accord** (scuro): terzo tema, dalla palette del logo dell'addon (`assets/logo-source.webp`: fondo verde-petrolio
  scuro con nebbia verde, cornice e stendardo oro, bagliori menta), come il tema "Drago" di FDCP nasce dal suo logo.
  **Prende il posto di "Drago"**: Accord non ha un tema Drago. I **nomi dei token sono quelli di FDCP** (la tabella dei
  token è la stessa, cambia solo una colonna di valori).

### 4.1 Token del tema Accord

| Token | Accord | Uso (come in FDCP §2.1) |
|---|---|---|
| `bg` | `#04171A` | fondo della finestra |
| `surface-1` | `#0A2327` | card, barra del titolo, schede |
| `surface-2` | `#102E31` | intestazioni di tabella, campi, riga al passaggio del mouse |
| `surface-3` | `#16393B` | chip, pastiglia del totale, pulsante secondario |
| `raised` | `#1D4546` | segmento selezionato, toast |
| `border-subtle` | `rgba(232,243,236,.08)` | divisori di riga, bordo card |
| `border` | `rgba(232,243,236,.14)` | bordo finestra, campi |
| `border-strong` | `rgba(232,243,236,.26)` | card aperta o al passaggio del mouse |
| `text-1` / `text-2` / `text-3` | `#E8F3EC` / `#BFD6CB` / `#8FB0A3` | testo principale, secondario, attenuato |
| `on-accent` | `#261C00` | testo sul pulsante principale |
| `accent` | `#D9B54E` | l'oro dello stendardo: selezione, indicatore della scheda, pulsante principale |
| `accent-hover` | `#E8CB72` | passaggio del mouse sull'accento |
| `accent-text` | `#D9B54E` | numeri, sopratitoli, colonna ordinata |
| `accent-2` | `#4FBF8E` | secondo colore del gradiente del pulsante (verde menta) |
| `neon` / `neon-core` | `#7DE8B5` / `#3FB07F` | un solo elemento neon per vista: il bagliore menta del logo |
| `ok` / `warn` / `err` | `#5CCB8D` / `#F2B33D` / `#FF877C` | stati, annullamenti |
| `highlight` | `rgba(255,255,255,.06)` | riga di luce di 1 px in cima alla card |
| `scrim` | `rgba(1,10,12,.72)` | velo dei dialog |
| `grad-1` … `grad-4` | `#D9B54E → #9FE3A8 → #4FBF8E → #1F7A64` | barre sottili, timer (oro → menta → verde) |

I valori sono stati scelti guardando il logo (l'oro `#C9B562` e il fondo `#031D1E` sono i colori dominanti dell'immagine):
l'oro è più chiaro e saturo del colore medio dello stendardo per reggere il testo, il fondo è più scuro di quello del
logo per dare ai gradini di superficie lo spazio che hanno in Nebula. Il tema è scuro: effetti neon, bagliori `ADD` e
testo neon del titolo come in Nebula; i colori di classe restano quelli del gioco.

### 4.2 Contrasto

Calcolato con la formula WCAG 2.x (luminanza relativa, `(L1+0,05)/(L2+0,05)`), con le stesse regole di
`Tests/test_theme.lua` di FDCP, che il test di Accord (M6.10) ripete per i tre temi. Il valore è il **peggiore** fra
le superfici indicate:

| Regola | Minimo | Peggiore caso (Accord) |
|---|---|---|
| `text-1` e `text-2` su ogni superficie (`bg`, `surface-1/2/3`, `raised`) | 4,5:1 | `text-2` su `raised`: **6,88** (`text-1`: 9,27) |
| `text-3` su `bg`, `surface-1`, `surface-2` | 3:1 | **6,11** |
| `accent-text` su `bg`, `surface-1`, `surface-2` | 4,5:1 | **7,32** |
| `on-accent` su `accent` | 4,5:1 | **8,55** |
| `ok`, `warn`, `err` su `surface-1` | 4,5:1 | `err`: **7,02** (`ok` 8,09, `warn` 8,80) |
| `ok`, `warn`, `err` su `surface-3` e `raised` | 4,5:1 | `err`: **4,52** (`ok` 5,21, `warn` 5,67) |
| testi `ok`, `warn`, `err` su `bg`, `surface-1/2/3` e `raised`, nei tre temi e in ogni modalità di §10 (#495) | 4,5:1 | **≥ 4,5** |
| badge `err` (tono al 16 % sotto il suo testo) su `bg`, `surface-1`, `surface-2`, idem (#495) | 4,5:1 | **≥ 4,5** |
| badge `ok` e `warn` (tono al 16 % su una base piena `surface-1`), nei tre temi e in ogni modalità (#495) | 4,5:1 | **≥ 4,5** |
| testi `ok`, `warn`, `err`, `text-3` su una riga scelta: scritti in `on-secondary-container` (`Theme.OnSelection`, #495) | 4,5:1 | **8,24** |
| `accent` su `bg` (elementi non testuali) | 3:1 | **9,34** |

Tutte le regole sono rispettate con margine; nessun valore va corretto. I valori sono ricalcolati dal test
reale di M6.10 (`Tests/test_theme.lua`: tabella di questa pagina e `UI/Theme.lua` dicono la stessa cosa, e i peggiori casi sono quelli della tabella).

## 5. Logo e crediti

| Elemento | Dove |
|---|---|
| Logo dell'addon (`assets/logo-source.webp`) | barra del titolo, voce nell'AddOn Compartment e icona della finestra; texture `logo_256` e `logo_64` generate da `tools/make_media.py` (M6.9). Proposta al proprietario per l'icona della linguetta nella finestra Gilda: [SPEC-10 Q2](SPEC-10-risks-open-questions.md), il logo al posto dello stendardo del client |
| Illustrazione di Guild Finder (`assets/guild-finder-icon.webp`, del proprietario, #529) | la destinazione *Guilds* senza gilda e l'icona sullo schermo senza gilda; texture `guild_finder_128` e `guild_finder_64` ritagliate a cerchio da `tools/make_media.py`; mai tinte ([ui-icons §5](ui-icons.md), [SPEC-25 §9.4](SPEC-25-guild-discovery.md)) |
| Loghi NEBULA (`assets/nebula-logo-dark.png`, `assets/nebula-logo-light.png`) | solo nei crediti (Info, M6.15): quello scuro nei temi scuri (Nebula, Accord), quello chiaro in Aurora; usati con il permesso della gilda |
| Crediti | "Created and designed by Finland", "Made with the Italian guild NEBULA", link alla pagina di NEBULA, Ko-fi, repository e segnalazioni (caselle di sola lettura da copiare), licenza GPL-3.0, `docs/third-party.md`, avviso di fan-made non affiliato a Blizzard |

Nessuna arte di Blizzard nel repository. Il nome pubblico è solo "Finland": nessun nome reale, e-mail o percorso
personale in nessun file ([CLAUDE.md](../../CLAUDE.md), privacy).

## 6. Quale sezione di FDCP usa ogni passo

| Passo | Sezioni di FDCP `ui-style.md` | Sezioni di questo documento |
|---|---|---|
| **M6.9** media, font, licenze | §4 (font e licenze), §7 (texture e prestazioni), §3 "Icone" | §1, §5 |
| **M6.10** tema, asset, movimento | §2 (token, forme, movimento, tipografia), §7, §9 (Glow, TextGlow, Px, Motion) | §1, §2, §4 |
| **M6.11** widget | §3 (tutta la tabella dei componenti), §5 (verdetti) | §1 |
| **M6.12** finestra, barra del titolo, schede | §6 (finestra e schede), §3 "Finestra", "Barra del titolo", "Schede" | §3 |
| **M6.13** viste 1: Roster, scheda membro, Professions | §3 (Tabella, Card, Badge, Chip, Nome di classe), §6 | §3 |
| **M6.14** viste 2: Reputation, Bank, Settings, rimozione del vecchio aspetto | §3 (Switch, campi, slider, Dialog, Tooltip), §9 ("Colori solo nel tema") | §2, §3 |
| **M6.15** Info e crediti | §3 (Card, pillole), `UI/Windows/About.lua` | §5 |
| **M6.16** anteprime e controllo del rilascio | §8 (anteprime) | §4, §5, §8 |

## 7. Cosa non è verificato nel client

Questa specifica è solo documentazione: **nulla è stato provato nel client vero**. Come in FDCP §7, da provare in
gioco ancora prima di fidarsi dei dettagli: caricamento di TGA e font su Forever (M6.9); qualità del 9-slice a scala
frazionaria e `Px()` a più scale dell'interfaccia; fusione `ADD` dei bagliori; propagazione del colore degli oggetti
font; menu senza `UIDropDownMenu` (il template `ScrollBox` e il ripiego `FauxScrollFrame` non servono più: DataTable è un pool
proprio, §3). In più, per Accord:

- la **veste della finestra Gilda** (M6.18): i nomi delle parti di `CommunitiesFrame` che si rendono trasparenti (`NineSlice`, `TitleContainer`, `PortraitContainer`, `CloseButton`, le texture proprie), se Blizzard le rimostra da sé, l'aspetto delle tessere delle linguette e che nessun taint compaia;
- il pannello a tinte di tema **dentro** `CommunitiesFrame` (sfondo, ordine degli strati sopra `Inset`, clic, ridimensionamento della finestra Gilda) senza taint e senza nuovi errori in combattimento;
- l'aspetto del tema **Accord** su schermo (i colori sono scelti da un'immagine, non da una prova);
- la dimensione della finestra autonoma, la ricerca accanto alle schede e lo spazio delle cinque schede (anche in italiano) con ricerca e Pop out nell'area stretta della finestra Gilda (scelte in M6.12);
- il logo come icona del Compartment e della linguetta;
- la leggibilità di Orbitron e degli accenti italiani nel titolo.

Le anteprime ([ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)) sono ridisegnate nel nuovo
aspetto (M6.16, §8) e restano disegni, non screenshot.

## 8. Anteprime e confronto con FDCP (M6.16)

Le anteprime di progetto ([`mockups/`](mockups/README.md), [ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)) sono
disegnate nel nuovo aspetto, con gli strumenti di FDCP adattati (`tools/make_mockups.py`, `mockup_lib.py`, `mockup_scenes*.py`,
`mockup_spec.py`; sola lettura, ADR 0021):

- **Foglio di stile.** `mockups/html/accord.css` è **generato** da `tools/mockup_lib.py` (`--spec`): i token dei tre temi (gli stessi di
  `UI/Theme.lua`, §4) come variabili CSS (`:root` è Nebula, `[data-theme="aurora"]` e `[data-theme="accord"]` gli altri) e, per ogni
  componente del kit, la regola che lo disegna con quei token (§9): pulsanti (pieno, tonale, contornato, di testo), chip filtro e badge, segmentati,
  lista a discesa, campi, interruttore, badge, card, tabella (intestazione in maiuscolo su barra arrotondata, colonna ordinata nel colore
  d'accento, righe da 32 punti, riga scelta in `secondary-container`), quadrato di classe, slot della banca. Il nome di classe è nel colore della classe
  nei temi scuri e nel colore del testo in Aurora, come nell'addon. I font sono quelli dell'addon (`Media/Fonts/`, SIL OFL 1.1): nessun
  font del gioco e nessuna risorsa dalla rete.
- **Che cosa si disegna.** Il layout reale: schede lungo il bordo alto (con il conteggio sulla Banca), ricerca e Pop out a destra, riga
  di stato in fondo nella finestra Gilda, barra del titolo con logo, nome in Orbitron e stato nella finestra autonoma (920 × 600), la
  pagina Impostazioni e la pagina Info come colonna di card larga 520 con il selettore segmentato in alto. Tutti i testi sono letti dai
  file di lingua (inglese, e italiano per le anteprime in italiano). La finestra Gilda è disegnata come l'addon la veste (§3, M6.18): cornice tematica, nome della gilda, croce e linguette come tessere, con icone a linee generiche al posto di quelle del gioco (nessuna arte di Blizzard).
- **Quali anteprime.** Le 24 di M6.6 ridisegnate in Nebula (la scheda Accord, Roster in tabella e raggruppato, scheda membro, ricette e
  *chi può creare*, like, indice sociale, mappa dei gruppi, *qualcuno di nuovo*, i sette modi della Banca, Impostazioni in due parti con la
  scheda Aspetto, la scatola di diagnostica, la finestra autonoma, tre in italiano) più: la pagina **Info** in Nebula (logo NEBULA scuro) e
  in Aurora (logo chiaro), una in italiano; il Roster e le richieste della Banca in **Aurora**; la scheda membro e gli oggetti della Banca
  in **Accord**. Le quattro pagine annotate (`mockups/img/`) mostrano la scheda Accord, la scheda membro, le richieste e il sistema di
  design (i tre temi e il kit).
- **Confronto.** `mockups/compare/accord-vs-fdcp.webp` (`tools/make_compare.py`) mette le anteprime di Accord accanto a quelle di FDCP
  per lo stesso tipo di schermata (tabella, card e interruttori, pagina Info, tema chiaro, tema del logo, token): serve a vedere a colpo
  d'occhio se i due addon sono ancora una famiglia. È un'immagine committata; si rifà a mano quando cambiano le anteprime di uno dei due.
- **Controllo.** `tools/check_docs.py` costruisce ogni scena dai file di lingua (un testo rimosso o rinominato rompe l'anteprima che lo
  usa) e fallisce se manca un'anteprima, se il foglio di stile o una pagina annotata non sono aggiornati, se esiste un'immagine che nessuna
  scena produce o se manca il foglio di confronto. Nel wiki e nei README non resta alcuna nota "aspetto precedente".

Restano disegni nel browser, **non screenshot**: ogni immagine lo dice nella striscia in basso. Quando il proprietario avrà gli
screenshot veri, sostituiscono le anteprime vista per vista (ADR 0019, regola 6), e il controllo del rilascio
([`release.md`](../checklists/release.md), passo 7) confronta lo schermo con l'anteprima e con FDCP.

## 9. Le regole di Material 3 (ADR 0027)

Dal 2026-11-27 la **struttura** dell'interfaccia segue Material Design 3 ([m3.material.io](https://m3.material.io)),
adattato a un addon usato con il mouse dentro il gioco ([ADR 0027](../adr/0027-material-3-rules-adapted-to-accord.md)).
L'**aspetto** resta quello di FDCP (§0–§4: i tre temi, i loro valori, i font). Dove questa sezione e le precedenti dicono
cose diverse su misure, stati, forme o componenti, vale **questa**. Le misure di M3 sono in dp; qui sono in **punti** del
gioco. I valori di M3 citati sono stati letti sul sito il 2026-11-27 (ruoli di colore, stati, forme, tipografia, schede,
pulsanti, chip, liste, dialog, menu, tooltip, badge, side sheet, pulsanti segmentati).

### 9.1 Ruoli di colore

Ogni parte di un widget usa un **ruolo**, mai un token scelto a occhio. Le coppie si usano solo come M3 le prevede: un
colore *on-…* va sul suo contenitore, e la coppia rispetta 3:1 per gli elementi e 4,5:1 per il testo (§4.2).

| Ruolo M3 | Token di Accord | Uso |
|---|---|---|
| surface | `bg` | fondo della finestra e del corpo delle viste |
| surface container lowest / low | `bg` / `surface-1` | card piene, barra del titolo, side sheet |
| surface container | `surface-2` | intestazioni di tabella, menu, campi |
| surface container high | `surface-3` | contenitori annidati, tooltip ricchi |
| surface container highest | `raised` | card piene in evidenza, binario dell'interruttore spento |
| on surface | `text-1` | testo e icone principali |
| on surface variant | `text-2` | testo secondario, etichette inattive delle schede, icone |
| *(aggiunto da Accord)* | `text-3` | metadati e testo attenuato (ore, conteggi), mai per testo che si deve leggere per agire |
| outline | `outline` (2026-11-30) | bordo dei campi, dei menu, dei chip, dei pulsanti contornati e segmentati e dell'interruttore spento: 3:1 sulle superfici (WCAG 1.4.11); al passaggio dei campi `text-2` |
| outline variant | `border` (divisori: `border-subtle`) | divisori, card contornate, finestra |
| primary / on primary | `accent` / `on-accent` | pulsante pieno, indicatore della scheda |
| *(aggiunto da Accord)* controllo attivo | **`control-active`** (#437) | casella spuntata, chip e segmento scelti, interruttore acceso, cursore, Select aperto e voce scelta, focus e testo selezionato dei campi |
| primary come testo | `accent-text` | etichetta della scheda attiva, colonna ordinata, pulsanti di testo, link |
| secondary container / on secondary container | **nuovi**: `secondary-container` / `on-secondary-container` | pulsante tonale, riga selezionata di una lista o di una tabella |
| tertiary | `accent-2` | accenti di complemento (gradiente del titolo con gli effetti) |
| error / on error | `err` / **nuovo** `on-error` | errori, badge da azione (richieste della banca) |
| inverse surface / inverse on surface | **nuovi**: `inverse-surface` / `inverse-on-surface` | tooltip semplici, snackbar |
| scrim | `scrim` | velo dei dialog |

I token nuovi hanno un valore per tema (Nebula, Aurora, Accord), scelto nel passo M12.6 e controllato da
`Tests/test_theme.lua` con le regole di §4.2: `on-secondary-container` su `secondary-container` e `inverse-on-surface`
su `inverse-surface` almeno 4,5:1, `secondary-container` distinguibile da `surface-1` (almeno 1,3:1, è un riempimento,
non un bordo). `ok` e `warn` restano ruoli di Accord per gli stati, come oggi.

I valori scelti in M12.6 (`UI/Theme.lua`), con il contrasto calcolato da `Tests/test_theme.lua`:

| Token | Nebula | Aurora | Accord |
|---|---|---|---|
| `secondary-container` | `#3B2A52` (prugna spenta) | `#C8DAF0` (azzurro chiaro) | `#3D4426` (oro oliva scuro, l'oro dello stendardo spento) |
| `on-secondary-container` | `#EBDDF8` | `#0A2A4F` | `#F1E7BE` |
| `inverse-surface` | `#E9E2F0` | `#24303D` | `#DDEBE3` |
| `inverse-on-surface` | `#251B30` | `#EEF3F7` | `#10292A` |
| `on-error` | `#3D0509` | `#FFFFFF` | `#3D0702` |
| `control-active` (controllo attivo, #437, 2026-12-02) | `#2EC4A6` (verde acqua, scelto dal proprietario) | `#00695F` (verde acqua scuro) | `#3DD9BA` (verde acqua chiaro) |

| Regola | Minimo | Nebula | Aurora | Accord |
|---|---|---|---|---|
| `on-secondary-container` su `secondary-container` | 4,5:1 | 9,90 | 10,12 | **8,24** |
| `inverse-on-surface` su `inverse-surface` | 4,5:1 | 12,99 | **12,01** | 12,43 |
| `on-error` su `err` | 4,5:1 | **5,92** | 6,73 | 6,72 |
| `secondary-container` su `surface-1` | 1,3:1 | 1,51 | **1,42** | 1,60 |
| `inverse-surface` su `bg` (il tooltip si stacca dalla finestra) | 3:1 | 15,83 | **12,58** | 14,94 |

In grassetto il caso peggiore, che il test controlla. Sui temi scuri `inverse-surface` è chiaro e `on-error` è un
inchiostro scuro (come in M3 scuro); su Aurora il contrario.

**Il controllo attivo** (`control-active`, #437, proprietario, 2026-12-02; sostituisce `filter-on` di #390): ogni
**controllo di un modulo** in uso ha un verde acqua del tema che **non è il colore di nessuna classe** (nell'addon nomi e
righe sono dipinti nei colori di classe, quindi un controllo azzurro o arancione sembrava «del mago» o «del druido»):
casella spuntata, chip e segmento scelti, interruttore acceso, cursore, Select aperto e la sua voce scelta, anello del
focus e testo selezionato di campi e aree di testo, spunta delle cose da fare, tessera scelta nell'editor dello stemma e
del banner. **`accent` resta com'è** per schede, pulsanti pieni e menu. Regole, controllate da `Tests/test_theme.lua` in
ogni tema e modo di visione:

- almeno 4,5:1 su `bg`, `surface-1…3` e `raised`; quello che sta sopra (spunta, etichetta, maniglia) è `surface-1`,
  almeno 4,5:1 sul colore;
- almeno **15** di distanza (CIEDE2000) da ogni colore di classe (Guerriero, Paladino, Cacciatore, Ladro, Sacerdote,
  Sciamano, Mago, Stregone, Druido), anche nella versione scurita del tema chiaro;
- la voce scelta di un menu è un velo di `control-active` al 24 % (il testo resta `text-1`, o del colore di classe), con
  la spunta in `control-active`; il testo selezionato di un campo è lo stesso colore al 40 %.

Non è un token dei modi di visione: in Normale e nei modi `rg` e `by` resta lo stesso, e lo stato non è mai detto dal
solo colore (la spunta, la maniglia spostata).

**I colori dei livelli delle missioni** (M16.4, [SPEC-20 §7](SPEC-20-guild-quests.md#7-livello-ideale-e-colori-m164)): cinque
token in più, uguali nel significato nei tre temi, con almeno 4,5:1 su `bg`, `surface-1…3`, `raised` e
`secondary-container` (`Tests/test_theme.lua`). Il colore non è mai l'unico segno: la cella dice il livello e il tooltip la
fascia a parole.

| Token | Nebula | Aurora | Accord |
|---|---|---|---|
| `quest-gray` | `#A59BB4` | `#4F5D6B` | `#9DB8AD` |
| `quest-green` | `#4FD08F` | `#146440` | `#62D694` |
| `quest-yellow` | `#F7E34F` | `#665800` | `#F7E34F` |
| `quest-orange` | `#FF9A3D` | `#973B00` | `#FF9A3D` |
| `quest-red` | `#FF737A` | `#B01F26` | `#FF9189` |

### 9.2 Stati

Uno **strato di stato** sta tra il contenitore e il contenuto, ha il **colore del contenuto** (il ruolo *on-…*, oppure
il colore dell'etichetta o dell'icona se non c'è contenitore) e un'opacità fissa:

| Stato | Opacità |
|---|---|
| passaggio del mouse | 8 % |
| focus (tastiera, campo attivo) | 10 % |
| pressione | 10 % |
| trascinamento | 16 % |
| disattivato | contenuto al 38 %, contenitore al 12 % di `text-1`, nessuno strato |

Un solo strato per volta. Sostituisce gli strati **bianchi** all'8 % e al 12 % di M6.11 (`Widgets.HOVER`,
`Widgets.PRESSED`): sul tema chiaro Aurora il bianco non si vedeva. La pressione resta anche come lieve rimpicciolimento
(`Motion.Press`) se le animazioni sono accese.

Nel codice (M12.6): le opacità sono `Theme.STATE`; il kit ha un aiuto condiviso, `Widgets.StateLayer(frame, token, opts)`
(una texture fra contenitore e contenuto, del colore del contenuto, con la forma del componente), `Widgets.SetState(layer,
stato)` e `Widgets.TrackState(frame, layer)` (passaggio e pressione agganciati). Lo usano il pulsante (colore
dell'etichetta, sfumato in 120 ms), il chip, i segmenti, le schede, il pulsante di chiusura della barra del titolo, le
righe di `Widgets.RowHover`, della tabella e del menu (strato di `text-1`). `Widgets.HOVER` e `Widgets.PRESSED` restano
come nomi, con i valori 0,08 e 0,10. Il disattivato del pulsante, del chip e dei segmenti segue la riga della tabella
(prima era tutto il widget al 45 % o al 55 %).

### 9.3 Forme

La scala di M3: **0, 4, 8, 12, 16, 28, piena**. Ai media si aggiungono le fette mancanti (`rr_fill_4`, `rr_ring_4`,
`rr_fill_16`, `rr_ring_16`, `rr_fill_28`, `rr_ring_28`); la "piena" è la pillola che c'è già.

| Raggio | Componenti |
|---|---|
| 0 | tabelle (righe), divisori, barre |
| 0 (contorno piatto, #436) | caselle, chip di scelta, campi e aree di testo, Select e il suo menu |
| 4 | tooltip semplici, snackbar, riga selezionata |
| 8 | intestazione delle tabelle, piccoli contenitori |
| 12 | card, finestra di Accord, tessere delle linguette nella finestra Gilda, tooltip ricchi |
| 16 | side sheet (la scheda del membro) |
| 28 | dialog |
| piena | pulsanti, pulsanti segmentati, badge, interruttori, indicatore della scheda (in alto) |

Nel codice (M12.6): `Theme.SHAPES` dà i nomi di M3 (`none` 0, `extra-small` 4, `small` 8, `medium` 12, `large` 16,
`extra-large` 28, `full`) e `Theme.ShapeSlice(forma, "fill" | "ring")` la fetta dei media (`large` → `rr_fill_16`,
`full` → `pill`, senza anello); `Theme.Panel` accetta anche il nome della forma. Da M12.7 card e dialog sono a 12 e 28;
i raggi 18 e 20 (`rr_fill_20`, `rr_ring_20`) disegnano la forma piena dei controlli alti 36 e 40 (`Widgets.FullRadius`:
la `pill` è esatta solo a 32 e non ha l'anello).

**Contorni piatti** (#436, 2026-12-02): un controllo di un modulo è un rettangolo **piatto**, senza anelli morbidi:
riempimento quadrato pieno (`Theme.Flat`) e quattro lati pieni (`Theme.Outline`), ciascuno un numero intero di **pixel
fisici** alla scala effettiva (almeno uno), senza l'aggancio del motore. Un anello a 9 sezioni di 1 punto cadeva fra due
pixel alle scale frazionarie: un lato netto, un altro mezzo sparito. I contorni si rimisurano quando compaiono, cambiano
misura o cambiano la scala dell'interfaccia, la risoluzione o la grandezza della finestra (`Theme.RefreshOutlines`).
Restano ad anello solo le forme curve (pulsanti e segmentati a pillola, chip tondi) e i contenitori decorativi con raggio
8 o più.

### 9.4 Tipografia

I ruoli di M3, con i font di FDCP e, per testo e etichette, **un punto sotto** M3: è la misura del testo del gioco.

| Ruolo M3 (misura M3) | Font di Accord | Misura in Accord | Uso |
|---|---|---|---|
| Headline small (24) | `Display` (Orbitron) | 22 | il titolo "AZEROTH ACCORD" |
| Title large (22) | `H1` | 18 | titolo dei dialog e della scheda del membro |
| Title medium (16, medio) | `H1` | 16 | titoli delle card |
| Title small (14, medio) | `Tab`, `H2` | 14 | etichette delle schede, titoli delle sezioni |
| Body large (16) | `Body` | 14 | testo lungo (manuale) |
| Body medium (14) | `Body`, `BodyMedium` | 13 | testo e celle delle tabelle |
| Body small (12) | `Small` | 11 | testo di aiuto, sottotitoli, tooltip |
| Label large (14, medio) | `Button` | 13 | pulsanti, chip |
| Label medium (12, medio) | `Eyebrow` | 11 | sopratitoli, intestazioni delle colonne |
| Label small (11, medio) | `Th`, `MonoSmall` | 10 | badge, piccole etichette |

Nel codice (M12.6): `Theme.TYPE_ROLES` lega ogni ruolo (`"title-large"`, `"body-medium"`…) a un oggetto font;
`Theme.Font`, `Theme.NewText` e `Widgets.Text` accettano il nome del ruolo come un id. Si aggiungono `TitleLarge`
(SemiBold 18) e `BodyLarge` (14); `MonoSmall` passa da 11 a 10 come dice la tabella. Gli id esistenti restano.

Gli stili "enfatizzati" di M3 (più pesanti) servono solo per la scelta attiva: la scheda attiva, la riga selezionata,
l'azione principale.

### 9.5 Spaziatura, densità ed elevazione

- **Griglia di 4 punti**: margini e spazi sono multipli di 4 (4, 8, 12, 16, 24). Margine della vista 16, spazio tra
  card 12, padding delle card 16.
- **Densità**: M3 toglie 4 punti per ogni gradino di densità. Accord usa il **gradino −2** per le tabelle, le barre degli
  strumenti e i menu: controlli da 32 a 36 punti, righe di tabella da 32 a 36 (la riga di lista di M3 è di 56: troppo per
  una gilda di 60 membri). L'area minima di clic è **32 punti**: i 48 di M3 sono per il dito.
- **Elevazione tonale**: i livelli si fanno con i contenitori di superficie (§9.1), non con le ombre. L'**ombra** resta
  solo per ciò che galleggia: la finestra di Accord, la scheda del membro, i menu, i dialog e i tooltip ricchi.

### 9.6 Componenti

| Componente | Misure (punti) | Colori e forma | Quando si usa |
|---|---|---|---|
| **Schede** (primarie) | alte 48; indicatore di 3 sotto l'etichetta, arrotondato in alto (3, 3, 0, 0), largo almeno 24 e rientrato di 2 per lato; divisore di 1 sotto la barra | etichetta attiva `accent-text`, inattive `text-2`; indicatore `accent`; divisore `border`; strato di stato sulla scheda; **nessun bagliore, nessun riempimento** | le pagine di una destinazione (la riga in alto, §9.11) |
| **Pulsante pieno** | alto 40 (36 nelle barre degli strumenti), padding 24 (16 con icona), etichetta Label large | `accent` / `on-accent`, forma piena; con gli effetti accesi il bagliore dell'accento | **una sola** azione principale per vista o dialog |
| **Pulsante tonale** | come il pieno | `secondary-container` / `on-secondary-container` | azioni secondarie importanti (Esporta, Colonne) |
| **Pulsante contornato** | come il pieno, bordo di 1 | bordo `border`, etichetta `text-2` | azioni alternative, "Annulla" |
| **Pulsante di testo** | alto 40, padding 12 | etichetta `accent-text`, nessun contenitore | azioni minori nelle card e nei dialog |
| **Pulsante icona** | 40 (32 denso), icona 20 | icona `text-2`, strato di stato rotondo | chiudi, mostra di più, cuore dei like |
| **Filtro** (a casella, #390, 2026-12-02) | alto 32; casella quadrata 18 a 8 dal bordo, icona 18 a 6 dalla casella, etichetta a 8, 12 dopo | **nessun riempimento, nessun bordo**; spento: casella con contorno piatto di 2 in `text-3` (più marcato di `outline`; al passaggio `text-2`), etichetta `text-2`; acceso: casella piena `control-active` con la spunta in `surface-1`, etichetta e icona (piena) `control-active`; al passaggio uno strato di stato dietro tutto il filtro. La larghezza **non cambia** con lo stato | i filtri sì/no delle viste (Online, Solo main, Mostra anche i chiusi…) |
| **Chip di scelta** | alto 32, padding 16 (8 con icona), icona 18, spazio 8 | rettangolo piatto (#436; i tondi restano cerchi). Spento: contorno di 1 `outline`, etichetta `text-2`; scelto: `control-active`, nessun bordo, **spunta** a sinistra, etichetta `surface-1`. Con un'icona propria: l'icona resta a sinistra nei due stati, senza spunta; **piena** quando è scelto (nel cercagruppi piena anche da spento, §9.10) | una scelta fra più voci (`Widgets.ChipRow`: modi, periodi) e le vere etichette (`style = "chip"`); i chip tondi |
| **Pulsanti segmentati** | alti 40 (32 densi), bordo 1, padding minimo 12, spazio 8 | segmento scelto `control-active` con spunta, testo `surface-1`; forma piena (una sola sagoma, #440) | scelte esclusive da 2 a 5 voci (tema, font, modi di una vista) |
| **Menu** (Select, #387) | largo da 112 a 280 (almeno quanto il campo), voce alta 32 su una riga, padding 12 | **piatto** (#436): `surface-3`, contorno di 1 in `outline`, nessuna ombra, nessun raggio, 4 sotto il campo; voce scelta velata di `control-active` (24 %) con la spunta a destra in `control-active` | i menu a tendina (Tutte le classi…) |
| **Campo di testo** | alto 40 (denso), rettangolo piatto | contorno di 1 `outline` (al passaggio `text-2`), al focus 2 punti `control-active`, testo selezionato in `control-active` al 40 %; etichetta Body | ricerca, Discord, editor |
| **Card** | padding 16, raggio 12 | piena `surface-1`, contornata `bg` + bordo `border`; ombra solo se galleggia | gruppi di contenuto |
| **Tabella** (DataTable) | righe da 32 a 36, intestazione 32 | intestazione `surface-2` raggio 8, testo Label medium `text-3`; riga al passaggio: strato 8 % di `text-1`; riga scelta `secondary-container`, con i testi di stato e `text-3` in `on-secondary-container` (#495) | elenchi lunghi (roster, banca, registri) |
| **Side sheet** (scheda del membro) | largo fino a 400 (oggi 340), padding 24 (16 denso), intestazione 72 | `surface-1`, raggio 16, ombra | il dettaglio di un elemento accanto alla lista |
| **Dialog** | largo da 280 a 560, padding 24, spazio 8 tra i pulsanti | `surface-3`, raggio 28, `scrim` dietro; titolo Title large | conferme, scelte che bloccano |
| **Tooltip** (una forma sola, #391, 2026-12-02) | padding 12, largo fino a 280, alto almeno 32; 6 sotto il titolo, 4 tra le righe | `surface-3`, anello di 1 in `border`, ombra, raggio 8; titolo Body medio `text-1`, righe `text-1`, righe secondarie `text-2`; una riga di un tipo (`ok`, `warn`, `err`) ha l'icona del tipo (14) nel suo colore e il testo in `text-1` | ogni tooltip dell'addon, da una riga o da molte |
| **Badge** | piccolo: punto di 6; grande: alto 16, largo fino a 34, padding 4 | `err` / `on-error`, forma piena | cose da fare (richieste della banca, conteggi) |
| **Interruttore** | binario 40 × 20 in un'area di clic 40 × 32; maniglia 12 spenta, 14 accesa (proprietario, 2026-11-30) | acceso: binario `control-active`, maniglia `surface-1`; spento: binario `raised`, bordo 2 `outline`; il binario è la texture `pill` intera, **mai a 9 sezioni** | impostazioni sì/no |
| **Barra di avanzamento** (ThinBar) | binario 4 | `accent` su `surface-3` | caricamenti, timer |
| **Snackbar** | raggio 4 | `inverse-surface` / `inverse-on-surface` | conferme brevi |
| **Avviso sullo schermo** (toast) | largo 360, alto almeno 72, raggio 16 | `toast-surface` con anello di 2 in `toast-accent` (§9.12) | gli avvisi del centro notifiche |
| **Divisore** | 1 | `border-subtle` | separare righe e sezioni |

**Stato (M12.7).** Il kit (`UI/Widgets/`) e la scheda del membro seguono la tabella; `Tests/test_widgets.lua` controlla
misure, ruoli e stati di ogni componente. Dove una regola è stata adattata, e perché:

- **Stili dei pulsanti.** I nomi di M6.11 (`primary`, `secondary`, `ghost`, `neon`) non ci sono più (M12.8): le viste
  chiedono `filled`, `tonal` (il predefinito), `outlined` o `text`. Il gradiente non c'è più (i pulsanti sono piatti,
  ADR 0027).
- **Pulsanti segmentati densi di norma** (32, 40 con `dense = false`): in Accord stanno solo in barre, selettori di
  pagina e moduli (§9.5). Ogni segmento tiene sempre il posto della spunta, così la scelta non sposta nulla.
- **Una sola sagoma a pillola** (#440, 2026-12-03): contorno, riempimento del segmento scelto e strato di stato chiudono
  le estremità della fila con lo **stesso semicerchio** (`circle`; per il contorno `circle_ring_32` e `circle_ring_40`,
  anello di 1 punto, uniti sopra e sotto da due linee), **mai a 9 sezioni**: il client disegnava il contorno con angoli
  più squadrati della scelta.
- **Campo dei menu a tendina** alto 32 (la tabella dice solo il menu): sta nelle barre degli strumenti. Stati (#387,
  2026-12-02): al passaggio il bordo `text-2` e uno strato di stato di `text-1` (8 %, premuto 10 %), aperto 2 punti di
  `control-active` e la freccia in su, disattivato al 38 %. Il suo menu è largo quanto il campo, anche oltre 280, come fa M3 per
  un menu legato a un campo; più largo, fino a 280, per una voce lunga. Il menu è figlio dello schermo sullo strato
  `FULLSCREEN_DIALOG`, sopra tutto (anche sui controlli di un dialog); con il menu aperto Su e Giù muovono una riga,
  Invio la sceglie ed **Esc chiude solo il menu**, non la finestra (fuori dal combattimento; gli altri tasti vanno al
  gioco). Una voce sta su una riga: tagliata, si legge intera nel tooltip. Il filtro mentre si scrive è #382.
- **Menu a tendina con la barra** (proprietario, 2026-11-30; `Widgets.Select`): il menu mostra al massimo **5 voci**
  (`Widgets.MENU_ROWS`). Con più voci ha a destra una **barra di scorrimento** sempre visibile (binario
  `border-subtle`, cursore `text-3` come in §9.9, larga 6, risponde su 16): si trascina, un clic sul binario porta lì, la rotella
  muove di una riga. Il menu si apre sulla voce scelta e non perde il posto se le voci cambiano mentre è aperto. Una
  voce che è una **classe** è scritta nel colore della classe, anche nel campo chiuso (nel tema chiaro in `text-1`, come
  i nomi). Usata nel filtro *Classe* del roster e nel dialogo delle build.
- **Altezze nelle viste** (M12.8): tre misure, `Widgets.HEIGHT`: 40 nei dialog e nelle pagine, 36 (`dense`) nelle
  barre degli strumenti e nelle righe dei moduli (pulsanti e campi), 32 per un pulsante dentro la riga di un elenco.
  Chip, menu a tendina e segmentati restano a 32.
- **Badge.** Il badge `err` è per le cose da fare (4 punti per lato, al più 34). Le etichette di stato (Online, Main,
  versione, conteggi che informano soltanto) sono lo stesso widget nella tinta dello stato al 16 % (le tinte `ok` e `warn`
  su una base piena `surface-1`, così il contrasto non dipende dalla superficie sotto, #495), con 8 punti per lato
  e senza larghezza massima: un badge rosso direbbe di agire.
- **Dialog**: il minimo di 280 vale sempre; il massimo di 560 vale per conferme e scelte, non per le finestre con un
  testo lungo o una tabella (diagnostica, esportazione, copia di sicurezza, reclutamento, revisione), che sarebbero
  illeggibili.
- **Tooltip** (#391, 2026-12-02; sostituisce le due forme di M12.7 e il titolo in `accent-text` del 2026-11-27): una
  forma sola, scura e in rilievo in ogni tema (anche Aurora), così un suggerimento da una riga e uno da cinque hanno la
  stessa forma e nessuno abbaglia. Il titolo è in `text-1` di peso medio, mai arancione (l'arancione dice "azione"); una
  riga secondaria è `text-2`, mai `text-3`; i token d'accento si leggono come testo. Il significato non è mai solo nel
  colore: una riga `ok`, `warn` o `err` ha l'icona del tipo (`check_circle`, `warning`, `error`, §9.10). I testi interi
  delle celle tagliate di una tabella sono tutti uguali, senza titolo. Il `GameTooltip` del gioco serve solo per oggetti e
  incantesimi, sempre attraverso `Tooltip.Item` e `Tooltip.Spell`, con le righe dell'addon nei colori del gioco
  (`Theme.GameColor`); nessuna vista lo chiama da sé (`Tests/test_widgets.lua`), tranne il pulsante del menu degli addon
  (`Core/Init.lua`), che quell'API richiede. Ritardo di comparsa ed Esc sul tooltip: non fatti (il tooltip si mostra
  subito e sparisce quando il mouse esce).
- **Card**: resta la riga di luce in cima dei temi scuri (è aspetto FDCP, §0); la card piena non ha più il bordo.
- **Snackbar**: nessun segno colorato del tono (sui colori inversi non reggerebbe il contrasto). Il toast delle
  notifiche (`UI/Toast.lua`) ha seguito queste regole da M12.8 al 2026-11-29; ora ha le sue (§9.12).
- **Filtri** (#390, proprietario, 2026-12-02; sostituisce il chip filtro di M12.7): `Widgets.Chip` è di norma un
  filtro **a casella**, senza riempimento e senza bordo; la casella c'è sempre, così un clic non sposta la fila (prima il
  chip scelto si allargava della spunta e la fila si ridisponeva). `style = "chip"` tiene il chip di M3 per le scelte fra
  più voci (`Widgets.ChipRow`) e le vere etichette; il chip scelto si allarga della spunta e chi li dispone per
  larghezza li ridispone (`onResize`). I chip tondi (solo icona) restano chip.
- **Chip nel colore di un ruolo** (issue #382, `Widgets.Chip` con `hue = { r, g, b }`): sempre pieno in quel colore del gioco, attenuato da spento (28 %), pieno da acceso con l'icona bianca, quasi trasparente da disabilitato; nessun bordo. Solo per i ruoli (`Assets.ROLE_COLORS`, i colori dei pulsanti dei ruoli del gioco); l'icona resta il segno che non dipende dal colore.
- **Menu che si filtra scrivendo** (issue #382, `Widgets.Select` con `filter`): un campo di ricerca in cima al menu prende la tastiera quando si apre; scrivere tiene le voci che contengono il testo (maiuscole e minuscole uguali, senza colori né icone), Invio prende la prima, Esc chiude. Per le liste lunghe (le istanze di *Create group*).

**Stato (M12.8).** Le viste usano il kit secondo la tabella; `Tests/test_ui_m3.lua` apre ogni vista, pagina e i
dialog principali della gilda inventata e controlla **al più un pulsante pieno** e le altezze. Le scelte:

- **Il pulsante pieno** è l'azione che conclude il lavoro della vista (Salva la dichiarazione, Mi iscrivo, Chiama il
  raduno, Candidati, Pubblica, Invia la richiesta, Rivedi). Dove un pulsante si ripete su ogni riga (Accetta, Invita,
  Approva) è tonale; la pagina Impostazioni non ha un'azione principale e non ha pulsanti pieni. In un dialog il pieno
  è a destra, "Annulla" e le alternative sono contornati, "Chiudi" accanto a un'azione è di testo.
- **Riga scelta** in `secondary-container`: la tabella (`isSelected`) in Roster, Gruppi e Addon della gilda, e
  `Widgets.Selection` nelle liste disegnate dalle viste (manuale e revisioni, richiesta aperta dal Centro azioni,
  persona scelta nello schieramento). La barretta e la tinta d'accento di M6.14 non ci sono più.
- **Righe**: 32 nelle tabelle e nelle liste; 36 quando contengono un pulsante (il pulsante è alto 32); 44 nelle righe
  a due righe di testo. Gli elenchi di solo testo (Season, Eventi, Raduni, Disponibilità, Raid) non sono tabelle e
  restano a 20 punti; le celle della mappa di disponibilità (26 × 20) sono un grafico.
- **Campi a più righe** (`Widgets.TextArea`): lo stesso aspetto del campo di testo. **Chip** disposti a capo con
  `Widgets.Flow` dove la larghezza non è fissa (colonne del roster, temi dei mentori, tipi dei gruppi).
- **Toast** (`UI/Toast.lua`): le regole della snackbar (superate il 2026-11-29 da §9.12). **Finestra Gilda**: la tessera della linguetta scelta è
  `secondary-container`, senza bagliore; il suo contatore è il badge del kit.
- **Dialog**: il titolo è `:SetTitle` (title large); i pulsanti stanno a 24 punti dai bordi.

Nulla di questo è provato nel client vero.

**Revisione 2026-12-02 (UI-01, UI-03, UI-05, UI-11, UI-12), nei widget condivisi:**

- **Un Esc, uno strato.** L'Esc del gioco nasconde in un colpo tutti i frame visibili di `UISpecialFrames`. Un dialog con
  nome, il menu (`Widgets.Menu`) e il pannello laterale della richiesta di banca, mentre sono aperti, tolgono dall'elenco
  gli altri frame di Accord visibili (`Widgets.HoldEscape`) e li rimettono un frame dopo essersi chiusi: il primo Esc
  chiude solo lo strato in cima, il secondo quello sotto, l'ultimo la finestra. Il dialog all'apertura si porta in primo
  piano (`Raise`) e il velo ferma anche la rotella.
- **Conferma con il secondo clic.** Un pulsante "premi, poi Confirm" sullo stesso posto si crea con `confirm = true`: un
  clic che arriva entro `Widgets.CONFIRM_GUARD` (0,4 s) dal cambio della sua etichetta non vale, così un doppio clic
  non conferma (voto e annullamento di un sondaggio, cancellazione dei kudos, *Clear* degli avvisi, Save/Cancel/Remove
  dell'editor dei talenti, *Take back* e *Remove logo* del profilo pubblico).
- **Una sola regola per le azioni distruttive** (revisione U-07, #488): ciò che cancella, rimuove, annulla o azzera e non
  si rifà con un clic chiede il secondo clic (*Confirm*, `CONFIRM_BUTTON`, con `Widgets.Confirmed`, stessa guardia di
  0,4 s): *Cancel* e *Fulfilled* delle richieste di banca, *Remove label*, *Clear absence* (ufficiali), *Delete the note*,
  *Cancel entry*, *Close season*, *Reset to defaults* delle soglie di inattività, *Discard changes* del profilo pubblico e
  *Reset* del testo di risposta alle candidature. Da un menu del clic destro la voce vale come primo clic: *Confirm*
  appare sul pulsante della riga o nel dialog. Ciò che si rifà subito (togliere una riga dalla lista della spesa o dai
  desideri, chiudere un gruppo o un raduno, la propria assenza, le colonne) resta a un clic.
- **Limiti in byte.** `Widgets.EditBox` con `maxBytes` ferma il testo al limite in byte dei dati, a un carattere intero
  ([SPEC-27 LANG-63](SPEC-27-languages.md)).
- **Larghezze.** Una larghezza data a un pulsante è un minimo: un'etichetta più lunga (una traduzione) lo allarga, con o
  senza icona. Il titolo di una colonna sta nella colonna (meno lo spazio della freccia), su una riga, tagliato con i
  puntini e intero nel tooltip; è in maiuscolo con `Normalize.Upper` (accenti e cirillico compresi).
- **Ordinamento.** Una cella il cui testo si legge come un numero si ordina come numero solo se è finito: "nan" e "inf"
  (un giocatore che si chiama Nan) restano testi, e un valore NaN conta come vuoto.

### 9.9 Tabelle sempre ordinabili (proprietario, 2026-11-27)

**La corsia di scorrimento** (#388, #386, 2026-12-02): ogni tabella tiene a destra una corsia di 12 punti
(`Widgets.TABLE_LANE`) dove sta la barra di scorrimento; righe e colonne finiscono prima, così un pulsante (anche le
icone di riga di #442), un numero o un testo dell'ultima colonna non vanno mai sotto la barra. La corsia c'è anche
quando l'elenco non scorre (le colonne non si spostano quando comincia a scorrere); solo le tabelle senza barra
(`noScrollbar`, dentro una pagina che scorre) non la tengono.

**La barra di scorrimento** (#460, revisione A-01, 2026-12-03; sostituisce l'indicatore di 4 punti che non si poteva
trascinare). È la stessa barra di elenchi di scelta, menu laterali e scheda del membro (`Widgets.ScrollBar`; nella
scheda scorre a punti, sta nel margine destro e il clic sul binario sfoglia a pagine, senza Pag Su e Pag Giù):

| Aspetto | Regola |
|---|---|
| Quando c'è | solo se le righe sono più di quelle visibili; altrimenti è nascosta |
| Misure | binario e cursore larghi 6 (`Widgets.SCROLL_WIDTH`) al centro della corsia; **risponde su tutti i 12 punti** della corsia e non oltre, quindi mai sui pulsanti delle righe |
| Cursore | alto quanto la parte visibile dell'elenco, almeno 24; la posizione dice dove si è |
| Trascinare | il cursore si tiene dove è stato preso e porta alla riga corrispondente |
| Clic sul binario | **una pagina** (le righe visibili) verso il puntatore, una per clic. Nei menu a tendina e laterali resta il salto di §9.6 |
| Rotella | tre righe, come prima, anche sopra la barra |
| Pag Su / Pag Giù | una pagina, con il puntatore sopra la tabella (sotto) |
| Colori (`Widgets.SCROLL_TOKENS`) | binario `border-subtle`, cursore `text-3`; al passaggio `text-2`, mentre è tenuto `text-1`. Valgono per **tutte** le barre dell'addon (prima il cursore era `outline`, sotto 3:1 sul binario) |
| Dimensione dell'interfaccia | trascinamento e clic leggono il puntatore nelle unità della barra (§9.15), quindi valgono a ogni scala |

Contrasto del cursore sul binario (il binario composto sulla superficie sotto; WCAG 1.4.11, minimo 3:1), il caso
peggiore tra `bg`, `surface-1`, `surface-2`, `surface-3` e `raised`; la modalità di visione dei colori (§10) non cambia
questi token:

| Tema | `text-3` (a riposo) | `text-2` (passaggio) | `text-1` (tenuto) |
|---|---|---|---|
| Nebula | 4,14 | 6,66 | 11,04 |
| Aurora | 4,33 | 6,09 | 12,37 |
| Accord | 3,60 | 5,54 | 7,46 |

**Tasti.** Le tabelle non hanno un fuoco della tastiera (nel kit ce l'hanno solo i campi di testo), quindi Pag Su e
Pag Giù valgono **con il puntatore sopra la tabella**. La tastiera è presa solo allora, solo mentre la barra si vede
(`t.keys` è suo figlio) e **mai in combattimento**: il gioco protegge `SetPropagateKeyboardInput` in combattimento, e
senza di lui il frame tratterrebbe tutti i tasti. Gli altri tasti (Esc compreso) vanno al gioco; con un campo di testo
attivo i tasti vanno al campo. La prova del puntatore è geometrica (`IsMouseOver`): un riquadro disegnato sopra la
tabella non la ferma. Non provato nel client vero.

**Larghezza minima di una colonna** (#389, 2026-12-02): una colonna flessibile con `minWidth` prende quella larghezza
prima che le altre si dividano il resto; su una colonna di nomi sostituisce la misura dei 30 caratteri. La colonna
*Oggetto* delle richieste della banca è almeno 160 e prende la parte più grande dello spazio libero (2,4 contro 1,4 del
richiedente e 1,0 dei dettagli).

**Colonna dei nomi** (proprietario, 2026-12-01): una colonna con i nomi dei giocatori è larga almeno quanto un'icona, due spazi e 30 caratteri del font Body (`Widgets.NameWidth()`). `Widgets.DataTable` la riconosce dall'id (`Widgets.PERSON_IDS`: `name`, `who`, `author`, `by`, `from`…) o da `person = true`; `person = false` la esclude. Una colonna fissa di nomi non si restringe sotto quella misura; una flessibile la prende prima che le altre si dividano il resto.

- **Ogni elenco a colonne** è una `Widgets.DataTable` con l'**intestazione**. Il clic su una colonna ordina **crescente**, un secondo clic **decrescente**, e la colonna ordinata ha la freccia e il colore `accent-text`. Nessun elenco a colonne fatto a mano.
- Una colonna che non ha senso ordinare (un pulsante, un'icona d'azione) non ha clic, e la sua intestazione resta vuota o porta il nome senza freccia.
- **Gli elenchi a card senza colonne** (pagine del manuale, annunci della bacheca) hanno un menu **"Ordina per"** con lo stesso comportamento: la voce scelta e poi crescente o decrescente.
- L'ordinamento scelto si ricorda per vista e personaggio, come nel Roster.

**Realizzazione (M13.8).**

- **Tabella** (`Widgets.DataTable`): un clic ordina crescente, il secondo decrescente; le righe senza valore (vuoto) vanno
  **in fondo nei due versi**; a parità resta l'ordine dato dalla vista. Con `memory` la scelta è salvata in
  `char.ui.tableSort[<tabella>]`; il Roster continua con `char.ui.sort`. `sort` è l'ordine iniziale con la sua freccia;
  senza, vale l'ordine dei dati, senza freccia. `level` tiene le righe annidate sotto la propria (i creatori sotto la
  ricetta, gli account sotto la fascia nella revisione).
- **Senza clic**: le colonne dei pulsanti, delle icone senza titolo e il posto in classifica (`#` di Like e Donazioni,
  che segue l'ordine scelto).
- **Menu "Ordina per"** (`Widgets.SortMenu`): le pagine del manuale (ordine del manuale, titolo, ultima modifica; le
  frecce per spostare una pagina ci sono solo nell'ordine del manuale) e i mentori suggeriti (suggeriti, nome, entrata).
- **Pagine miste** (`Widgets.Sheet`): Season, Eventi, Raid, Raduni, l'indice Sociale e la Mappa dei gruppi sono pagine
  di righe di testo in cui ogni elenco a colonne è una tabella alta quanto le righe che mostra; la rotella scorre la
  pagina intera. La pagina del loot ha la tabella dei costi.
- **Non sono tabelle**: i paragrafi di nomi separati da virgole (risposte, formazione, chi manca, disponibilità), le
  schede, il riepilogo all'accesso, la lista di benvenuto e le impostazioni (moduli, non elenchi). La griglia della
  disponibilità è un grafico.
- La lista delle richieste in banca (*Inbox*, per tutti dal 2026-12-01) non ha chip di ordinamento e sta su una riga per
  richiesta.

Non provato nel client vero.

### 9.10 Icone: Material Symbols (proprietario, 2026-11-27)

- **Tutte le icone dell'interfaccia propria di Accord** vengono da **Material Symbols Rounded** di Google (licenza **Apache 2.0**, compatibile con GPL-3, citata in `docs/third-party.md` e nei crediti). Sono **vuote** (outlined) di norma, **piene** (filled) per lo stato attivo: la vista scelta, l'interruttore acceso, il filtro scelto. **Due eccezioni, sempre piene** (proprietario, 2026-11-29): le icone delle pagine della destinazione **Gruppi** (il tipo di un gruppo, i segni di una missione, i ruoli) e le **tre icone dei ruoli** in tutto l'addon.
- **Un solo insieme di icone dei ruoli** (proprietario, 2026-11-29): `shield` (tank), `medical_services` (guaritore) e `swords` (danni), quelle del roster, piene. Ogni posto che mostra un ruolo usa queste; nessun'altra immagine, lettera, texture o atlante del gioco sta per un ruolo. **Posti del cercagruppi** (issue #557, [SPEC-22 §7.4](SPEC-22-group-finder.md#74-lelenco); prende il posto della regola di M18.3, «il posto libero è l'icona vuota»): le icone sono **sempre piene**, **bianche** se il posto è libero e **nel colore del ruolo** (`Assets.RoleColor`, quello dei pulsanti Tank, Healer e Damage) se è occupato. Perché il bianco e i colori si vedano nel tema chiaro e sulla riga scelta, ogni icona di posto ha dietro un **fondo scuro** (`bg` nei temi scuri, `text-1` in quello chiaro); una riga chiusa le attenua al 45%. **Solo nelle modalità di visione dei colori** rosso-verde e blu-giallo il posto libero è anche l'icona **vuota** (`Assets.SetSlotIcon`), l'unico caso di un ruolo vuoto, così libero e occupato differiscono per la forma e non solo per il colore. Un annuncio di M9, senza ruoli, resta con la persona nel colore del testo.
- Le icone si costruiscono con uno strumento in `tools/` in **un solo atlante** che contiene solo le icone usate, con i nomi di Material Symbols (`groups`, `inventory_2`, `menu_book`…). Il foglio di icone disegnato da Accord (`Media/icons.tga`) va via.
- Misure: 20 punti nei pulsanti e nelle schede, 24 nella barra di navigazione, 18 nei chip; colore del ruolo del contenuto (§9.1).
- **Un'eccezione a Material Symbols: il drago** (proprietario, 2026-11-30). I raid hanno `dragon`, la testa di un drago di profilo **disegnata da noi** (Material Symbols non ne ha), con la licenza GPL-3 del resto dell'addon: poligoni sulla griglia di 24 unità in `OWN_GLYPHS` di `tools/make_icons.py`, supercampionati come gli altri glifi; piena è la sagoma con l'occhio vuoto, vuota è un tratto di 1,6 unità lungo il bordo interno con l'occhio pieno. Sta per i raid: la destinazione *Raid*, la scheda *Raid e loot* e i boss uccisi della *Legacy*. Le spade restano il ruolo danni (e il tipo PvP di un gruppo).
- **Restano le icone del gioco** dove dicono una cosa del gioco: classi, oggetti, ricette, istanze.
- Un'icona sola, senza testo, ha **sempre un tooltip** con il suo nome.

**Realizzazione (M13.6).**

- **Fonte**: il font variabile `MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf` del repository ufficiale
  `google/material-design-icons`, commit `10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7` (2026-10-23). `tools/make_icons.py`
  lo scarica in `tools/.cache/` (non versionata), ne controlla lo SHA-256 e disegna i glifi con peso 400, grado 0,
  dimensione ottica 24. Il font non si distribuisce.
- **Atlante**: `Media/symbols.tga`, 1024 × 1024 (da M18.8; prima 1024 × 512, e prima ancora 512 × 512), celle di 48 px,
  21 per riga (21 righe, 441 posti): 131 glifi vuoti (dal 2026-11-29 anche quelli degli avvisi, §9.12; dal 2026-11-30 quelli di
  pulsanti, schede, filtri, stati, card, del cercagruppi, l'insetto `bug_report` del feedback e la campana barrata `notifications_off` degli avvisi e i badge dei like, [SPEC-07](SPEC-07-reputation-social.md), e dal menu laterale della Banca `inbox`, `assignment` e `receipt_long`, e `cancel` dei pulsanti delle richieste, e `hub` del menu della Reputazione), poi 79 pieni (le nove
  destinazioni di §9.11, le icone delle schede, il cuore, il punto, i tre ruoli, le icone delle pagine di Gruppi, quelle del menu della Banca, `forum` e `hub` di quello della Reputazione e `heart_broken`, perché tutti i badge dei like sono pieni). Il testo di Apache 2.0 è in
  `Media/symbols-LICENSE.txt`. Con le icone dei ranghi della banca (`eco`, `back_hand`, `savings`, `money_bag`,
  [BANK-28](SPEC-08-guild-bank.md)) l'atlante di 1024 × 512 era **pieno** (210 di 210); M18.8 lo porta a 1024 × 1024 per le icone della destinazione Build (`build`, `park`, `apparel`, `analytics`, vuote e piene, [SPEC-24 §2.2](SPEC-24-builds.md#22-la-destinazione-e-le-sue-cinque-pagine)): 135 vuote e 83 piene, 218 di 441. Il file è di 4 MB (TGA non compresso); un'icona nuova vuole il riavvio del gioco.
- **Ricerca, filtri e Stacca** (2026-11-30): la casella di ricerca ha la lente `search` a sinistra e, quando c'è
  testo, la croce che la svuota (`opts.search` di `Widgets.EditBox`); i filtri a chip hanno la loro icona (`sensors`
  in linea, `switch_account` per account, `person` solo le mie, `inventory_2` anche le chiuse, `handyman` posso
  aiutare), piena quando il chip è acceso, senza spunta; *Stacca* è solo icona (`open_in_new`) con il tooltip.
- **Pagine vuote** (2026-11-30): una tabella vuota mostra al centro l'icona del modulo (32, `text-3`), la frase e, dove
  c'è un passo ovvio, un pulsante tonale (`emptyIcon` ed `emptyAction` di `Widgets.DataTable`: *Pubblica un gruppo*
  nel cercagruppi, *Ricette della gilda* negli Ordini). Una tabella più bassa di 120 mostra solo la frase. Dal #459 (revisione
  U-05) ogni tabella con una frase ha l'icona, e il pulsante c'è dove la frase nomina un'azione (*Tutte le ricette* nel
  catalogo, *Nuova richiesta* nell'Inbox della banca, *Azzera i filtri* nel Roster). Dove le righe arrivano dai compagni di
  gilda (ricette, gruppi, dichiarazioni di season) la frase aggiunge che contano solo quelli con Accord e quanti sono online
  ora (`Widgets.CountedOnly`, U-04).
- **Titoli delle card** (2026-11-30): ogni card delle Impostazioni (anche della pagina Comunità) e ogni sezione della
  scheda del membro ha la sua icona in `accent-text` prima del titolo (`Card.SECTION_ICONS`).
- **Messaggi di esito** (2026-11-30): una riga di stato che dice fatto, attenzione o errore comincia con la sua icona
  (`check_circle`, `warning`, `error`) nel colore del tono, così non lo dice il solo colore (`Widgets.Say`; nei test
  `said(testo)` rilegge le parole senza l'icona).
- **Dimensione dell'interfaccia** (2026-11-30): *Impostazioni → Aspetto*, un menu da 80 % a 130 % (a passi di 10) che
  scala la finestra di Accord intera (`Window.Scale`, `account.settings.windowScale`); resta sullo schermo e il pannello
  nella finestra della gilda non cambia. È un menu e non un cursore perché il cursore si muoverebbe sotto il puntatore.
  Dal 2026-12-03 (#457) scala anche dialoghi, menu, tooltip, avvisi e icone fluttuanti: [§9.15](#915-accessibilità-la-dimensione-dellinterfaccia-issue-457-revisione-a-02-2026-12-03).
- **Bersagli** (2026-11-30): il segno di un gruppo nel Roster per account è un'icona (`chevron_right`, aperto
  `expand_more`) in un'area di 32 × 32 (era il carattere "+"/"−" largo 18); la maniglia di ridimensionamento risponde su
  24 × 24 con il segno di 14; le scelte di un sondaggio sono alte 32 (erano 22) e il dettaglio cresce con loro.
- **Parole dell'interfaccia in italiano** (proprietario, 2026-11-30): *inserzione* nel Mercato e *annuncio* in Home;
  *Primati* (Legacy), *Registro roster* (Timeline degli ufficiali), *Storico MOTD*; *Community*, *Rimuovi*, *Healer*,
  *Raid*, *Segna tutto come letto*.
- **Contrasto** (proprietario, 2026-11-30; cambia i valori ereditati da FDCP, §4): il token nuovo `outline` per il
  bordo dei controlli (Nebula `#6D637D`, Aurora `#748493`, Accord `#65867F`: almeno 3:1 su `bg` e `surface-1…3`;
  prima 1,3–1,5:1), e in Aurora `ok` `#176A46` e `warn` `#835300` (le etichette di stato erano a 3,8:1 e 4,0:1, ora
  almeno 4,5:1). `Tests/test_theme.lua` li controlla.
- **Strumenti ufficiali negli Eventi** (2026-11-30): le righe degli ufficiali (nuovo evento, Raid-Helper, nomi da
  abbinare, schieramento) stanno sotto il pulsante *Strumenti ufficiali* (`shield_person`), che le apre e le chiude
  (`expand_more` / `chevron_right`); aperte di norma, la scelta è del personaggio (`char.ui.eventsTools`).
- **Aiuto sulle pagine** (2026-11-30; **dal 2026-12-02**, #381, in fondo a destra della riga delle pagine, sempre nello
  stesso posto con o senza la casella di ricerca, che sta alla sua sinistra; nella finestra Gilda a sinistra di Stacca,
  lingua e Feedback): il pulsante `help` dice a
  parole a cosa serve la pagina, sotto il mouse e al clic (`Shell.PAGE_HELP`; una pagina nuova aggiunge la sua frase,
  e un test lo controlla).
- **Icone dei pulsanti** (2026-11-30): la stessa azione ha la stessa icona ovunque, dalla tabella `Assets.ACTIONS` di
  `UI/Assets.lua` (chiave del testo → icona; `Assets.ActionIcon`): nuovo `add`, modifica `edit`, elimina `delete`,
  salva `save`, indietro `arrow_back`, esporta `file_export`, importa `upload_file`, sussurra `chat`, condividi
  `share`, apri il gioco o un altro addon e *Stacca* `open_in_new`, e così via. Annulla, Chiudi, Avanti e Conferma non
  ne hanno; la lista della spesa ha le icone del carrello (proprietario, 2026-11-30): aggiungere `add_shopping_cart`
  (anche *Aggiungi alla lista* in una riga delle ricette), togliere `remove_shopping_cart`, svuotare
  `shopping_cart_off`; un pulsante in una riga stretta di un elenco resta di solo testo, **tranne** quelli delle richieste
  alla banca (proprietario, 2026-11-30): *Approva* `check`, *Rifiuta* `close`, *Consegnata* `done_all`, *Annulla*
  `cancel`, in un pulsante compatto (icona 16); quando le etichette non stanno nella colonna restano le sole icone, con
  il nome nel tooltip. Un pulsante a larghezza fissa, con o senza
  icona, si allarga se il contenuto non ci sta (UI-11).
- **Icone dei gruppi** (proprietario, 2026-11-30): `group` la destinazione Gruppi sulla barra (proprietario, 2026-11-30: `group_eye` era uguale a quella del cercagruppi), `group_eye` il cercagruppi (avvisi e *Trova un gruppo*), `group_add` pubblica un
  gruppo, `group` un gruppo in elenco (vuota) e un gruppo **pieno** (piena), `group_remove` chiudere un gruppo e un
  gruppo uscito dall'elenco, `person_check` invitare o accettare in gruppo, `person_cancel` rifiutare una richiesta,
  `person_add` aggiungere un amico (e i contatti BattleTag e Discord nella scheda del membro).
- **Nomi**: `UI/Assets.lua` ripete le liste dello strumento (`tools/check_addon.py` le confronta). `IconCoords(nome,
  filled)` accetta i nomi di Accord (`cross`, `bell`, `hammer` → `construction`…) e quelli di Material Symbols; un'icona
  senza variante piena risponde con quella vuota. I nove nomi della mappa di §9.11 **sono confermati**: esistono tutti.
- **Ruoli**: `role_tank` (`shield`), `role_damage` (`swords`), `role_healer` (`medical_services`: `healing`, i cerotti
  incrociati, a 14–16 px si confonde con le spade), **sempre pieni** (`IconCoords` risponde con la cella piena anche se
  chiesta vuota; il nome `heal` porta allo stesso glifo e `health_and_safety` è uscito dall'atlante). Il **roster** (M13.8, proprietario, 2026-11-27) li usa
  al posto del quadratino prima del nome: icona piena (proprietario, 2026-11-28) da 14 nel colore della classe (più scuro nel tema chiaro). Il ruolo
  è la **prima parola di ruolo** della nota pubblica, parola intera, maiuscole o minuscole: `tank` → tank; `heal`,
  `healer`, `healing`, `cura`, `curatore`, `guaritore` → guaritore; `dps`, `dd`, `melee`, `ranged`, `caster`, `damage` →
  danni. Senza, vale il ruolo di MS1 della dichiarazione del personaggio per la season corrente (solo con Accord come
  fonte, [Q55](SPEC-10-risks-open-questions.md)); senza nessuno dei due resta il quadratino. La riga del roster e la
  scheda del membro dicono il ruolo e da dove viene; la stessa icona (16) sta accanto al nome nella scheda (2026-11-28).
- **Dove si vedono i ruoli** (2026-11-29). Le funzioni sono in `UI/Assets.lua` (`RoleIcon`, `RoleText`, `RoleLabel`):
  accettano i nomi dei dati (`tank`, `healer`, `damage`, `melee`, `ranged`; `t`/`h`/`d` del cercagruppi; `TANK`/`HEALER`/
  `DAMAGER` di FDCP) e `melee`/`ranged` hanno le spade. **Roster** (riga, scheda e tooltip): nel **colore della classe**.
  Altrove l'icona sta prima della parola, nel colore del testo (`text-1`): cercagruppi (ruoli cercati, candidati, scelta
  del ruolo, campi del modulo), Season (conteggi, dichiarazioni, menu), Eventi (nomi con ruolo, conteggi, schieramento,
  menu), Raid (colonna Ruolo), *Cosa condivido*. Le tabelle ordinano per la parola. Restano solo parole i testi che escono
  dall'interfaccia (chat, esportazioni, testo di reclutamento), gli avvisi e le etichette dell'obiettivo di composizione
  della Season (non c'è posto per l'icona). Mentori, Prove, Disponibilità e Missioni non mostrano ruoli.
- **Un'icona che l'atlante non ha** lascia la texture vuota (`Assets.SetIcon`), senza errori; `tools/check_addon.py`
  fallisce se il codice nomina un'altra immagine di un ruolo.
- **Gruppi**: piene sono le icone **dentro** le sue pagine; le sue schede seguono la regola delle altre (§9.11: piena
  solo la pagina aperta). La barra di navigazione resta com'è (piena solo la destinazione attiva).
- **Stato attivo**: la scheda della vista scelta ha l'icona piena. Interruttori e chip non hanno un'icona propria oltre
  alla spunta, che è uguale nelle due varianti. Fanno eccezione i chip con un'icona (`opts.icon` di `Widgets.Chip`:
  *Fits my level* e i tre ruoli del cercagruppi, proprietario, 2026-11-29), che la mostrano al posto della spunta e non
  cambiano larghezza: piena quando il chip è acceso, ma quelli del cercagruppi, che sta in Gruppi, l'hanno piena anche da
  spenti (`opts.filled` per *Fits my level*; le icone dei ruoli lo sono sempre).
- **Misure**: 20 punti in schede e pulsanti (anche il cuore dei like e la croce sulla finestra della gilda), 18 nei chip
  e nei menu, 14 le icone dentro un testo, 12 la freccia dell'ordinamento.

Non provato nel client vero.

### 9.11 Navigazione: due livelli (proprietario, 2026-11-27)

- **Livello 1, le viste**: una **barra di navigazione verticale** a sinistra (la *navigation rail* di M3), icone di 24 su elementi alti 56 **con il nome sotto l'icona** (proprietario, 2026-11-30); con le sole icone gli elementi sono alti **46** (`Shell.RAIL_ITEM_ICONS`, #393, 2026-12-02: il cerchio di 40 e 6 di spazio, come il menu laterale stretto). **Dal 2026-12-01** (proprietario) di default **solo le icone**: la barra è larga 64, lo sfondo sotto il mouse è un **cerchio** di 40 e il nome è nel tooltip a destra, sulla superficie del tema, nel colore dell'icona (`accent-text` se attiva, altrimenti `text-2`); *Impostazioni → Aspetto → Nomi nella barra laterale* (spento di default) rimette i nomi sotto le icone e la larghezza di 80. La destinazione attiva ha l'icona piena nel colore `accent-text` (quello della scheda attiva) e **nessuno sfondo**; uno sfondo compare solo sotto il mouse, su qualsiasi voce, e sparisce quando il mouse esce (proprietario, 2026-11-27: sostituisce l'indicatore a pillola di M3). Le voci hanno i badge di M3. La barra contiene tutte le viste, quindi non c'è più "Altro".
- **Livello 2, le pagine di una vista**: **una sola** riga di schede in cima al contenuto, uguale in tutte le viste (schede primarie di §9.6), con il **nome della vista** a sinistra della riga, così si sa sempre dove si è. Una vista con una sola pagina mostra solo il nome. Ogni scheda ha la sua **icona** (proprietario, 2026-11-30; `Shell.PAGE_ICONS`, le stesse degli avvisi dove il modulo ne ha una), piena sulla pagina aperta; quando la riga non basta si toglie prima lo spazio tra le schede, poi **le icone**, e solo allora le ultime schede vanno dietro *Altro*.
- **Nessun terzo livello di navigazione.** Le sotto-categorie diventano **filtri** (chip nella barra degli strumenti) o un **menu** "Categoria". Il selettore segmentato serve solo per **scelte**, non per navigare. **Eccezioni** (proprietario, 2026-11-30): la **Banca** di gilda e la **Reputazione** hanno le loro modalità, e le **Ricette** della gilda e il **Livellamento** le professioni, in un **menu laterale** a sinistra della pagina (sotto).
- Vale nella finestra di Accord e nel pannello dentro la finestra della gilda.

**La mappa delle destinazioni** (proprietario, 2026-11-27). Le 15 viste di oggi e quelle delle milestone future stanno in **8 icone** più le Impostazioni; i nomi delle icone sono quelli di Material Symbols (tranne `dragon`) e si confermano nel passo delle icone (M13.6). Il proprietario ha aggiunto la **nona**, *Personale*, il 2026-11-28 (M19, [SPEC-23 §2](SPEC-23-personal.md#2-la-destinazione-e-le-sue-pagine)), e la **decima**, *Build*, il 2026-11-30 (M18 extra, [SPEC-24 §2](SPEC-24-builds.md#2-la-destinazione-linterruttore-i-file)):

| # | Destinazione (icona) | Pagine |
|---|---|---|
| 1 | **Home** (`home`) | Centro azioni; lista di benvenuto (M12.4); bacheca degli annunci e storico del MOTD (M14) |
| 2 | **Gilda** (`groups`) | Roster; Reputazione (like, indice sociale, mappa dei gruppi); Mentori; Addon della gilda |
| 3 | **Raid** (`dragon`, nostro disegno, §9.10; proprietario, 2026-11-30, prima `swords`) | Season; Eventi; Raid e loot (FDCP); Disponibilità |
| 4 | **Gruppi** (`group`, proprietario, 2026-11-30; prima `group_eye`, e prima ancora `group_add`) | Cercagruppi (M18 sostituisce quello di M9); Quest (M16, [SPEC-20 §2.3](SPEC-20-guild-quests.md#23-la-vista)); Raduni |
| 5 | **Professioni** (`construction`) | Ricette e "chi crea"; Ordini; Lista della spesa; Livellamento (M17, [SPEC-21 §2.3](SPEC-21-professions-assistant.md#23-la-vista)) |
| 6 | **Economia** (`account_balance`) | Banca (le sue modalità in un menu laterale dal 2026-11-30, prima in un menu "Mostra"; non in schede); Mercato (compro/vendo, desideri, domanda); Obiettivi di gilda |
| 7 | **Community** (`celebration`) | Manuale; Sondaggi e kudos (M14); build di gilda, storia della gilda, bingo, quiz, Secret Santa, avvistamenti (M15, [SPEC-19 §2.4](SPEC-19-community.md#24-le-viste)) |
| 8 | **Build** (`build`, proprietario, 2026-11-30; posto proposto, [SPEC-10](SPEC-10-risks-open-questions.md) Q111), dietro l'interruttore `buildkit` | *Builds* `build`; *Talent trees* `park`; *Equipment* `apparel`; *Stats* `analytics`; *Guides* `school` (icone del proprietario): per classe (menu laterale delle classi con le icone del client; un menu nel pannello stretto), contenuto (*Raid*, *PvP*, *Questing*) e spec (chip). La pagina delle build di M15 lascia Community |
| 9 | **Personale** (`person`, proprietario, 2026-11-28; icona e posto proposti, [SPEC-10](SPEC-10-risks-open-questions.md) Q105) | I miei personaggi (M19.2); Cerca (M19.3); Tempi (M19.4); Progressi (M19.5): tutti i personaggi dell'account WoW, solo su questo computer |
| 10 | **Ufficiali** (`shield_person`), solo per chi può | Strumenti degli ufficiali; Reclutamento e prove; coda delle azioni manuali |
| in fondo | **Impostazioni** (`settings`) | Impostazioni; Cosa condivido; Info e crediti |

Un membro vede 9 icone più le Impostazioni (gli interruttori `buildkit` e `personal` sono accesi da M18.14 e M19.7; *Build* sta tra Community e Personale). Una milestone nuova aggiunge **pagine** a una destinazione, non icone: una destinazione nuova si aggiunge solo con il consenso del proprietario.

**Realizzazione (M13.7).** `UI/Shell.lua`: `Shell.DESTINATIONS` (le nove della mappa, nell'ordine; *Personale* si aggiunge in M19.2 con la sua prima pagina, dietro l'interruttore `personal`) e `Shell.VIEW_DEST` (la
destinazione di ogni vista; una vista può dire la sua con `dest`). Le viste si registrano come prima (`Shell:RegisterView`);
una vista con pagine proprie le dà alla shell (`pages`, `showPage`, `page`, `pageBadge`) e ogni pagina è una scheda della riga.

- **Barra**: larga 80, elementi alti 56, icona di 24 al centro (l'icona attiva è piena, in `accent-text`: arancione in
  Nebula, blu in Aurora, oro in Accord, almeno 4,5:1 sul fondo della barra; le altre vuote in `text-2`); **nessun
  indicatore** dietro la voce attiva; l'unico sfondo è lo strato di stato sotto il mouse (§9.2), una pillola 56 × 32 nel
  colore dell'icona, anche sulla voce appena cliccata. Un cambio di colore dello strato ne conserva l'opacità
  (`Theme.Ink`: nel gioco `SetVertexColor` e `SetAlpha` sono lo stesso valore; prima restava una pillola chiara);
  tooltip semplice a destra con il nome; badge `err` in alto a destra dell'icona con la **somma** dei conteggi delle viste
  della destinazione. Una destinazione senza viste visibili non ha l'icona (Ufficiali per un membro; Economia resta per la
  Banca). Impostazioni sta in fondo. Un clic apre la pagina della destinazione vista per ultima, altrimenti la prima.
- **Ordine delle destinazioni** (proprietario, 2026-12-01; `Shell.DESTINATIONS`): Home, Personale, Gilda, Gruppi, Professioni,
  Economia, Build, Raid, Community, Ufficiali; Impostazioni in fondo.
- **Divisore** (proprietario, 2026-11-30): sopra Impostazioni una linea da 1 punto (§9.6) separa le destinazioni di gilda.
  È in `border` (`border-subtle`, a 8%, è troppo tenue per una linea così corta), rientrata di 16 dai bordi della barra,
  in una fascia di 9. **Barra bassa** (finestra al minimo, finestra della gilda): gli elementi si abbassano in parti
  uguali perché non si sovrappongano; sotto 56 icona e nome stanno più vicini, e sotto 42 restano le sole icone, con il
  nome nel tooltip.
- **Riga**: il nome della destinazione in Title large, poi le schede primarie di §9.6 (con la loro icona dal 2026-11-30),
  la ricerca e *Stacca* a destra. Le pagine con un conteggio hanno il badge sulla loro scheda (Il mio gruppo, Coda,
  Centro azioni, Avvisi: il conteggio non è più nel nome). *Adattamento*: se la riga non ha spazio per tutte le schede
  (il pannello stretto della finestra Gilda), le ultime vanno ancora dietro **Altro** (la regola toglie "Altro" dalla barra,
  dove ci sono tutte le icone; senza "Altro" una scheda della riga sarebbe irraggiungibile).
- **Le pagine della mappa** come sono oggi: Home = Centro azioni, Avvisi; Gilda = Roster, Reputazione, Mentori, Addon della
  gilda; Raid = Season, Eventi, Raid, Disponibilità; Gruppi = Cercagruppi, Pubblica un gruppo, Il mio gruppo, Raduni;
  Professioni = Ricette, Ordini, Lista della spesa; Economia = Banca, Mercato, Obiettivi (M13.9); Community = Manuale; Ufficiali = Inattivi,
  Coda, Cronologia, Prove; Impostazioni = Generali, Cosa condivido, Info. *Adattamenti*: le tre pagine della vista Gruppi di
  M9 sono tre schede (la mappa dice "Cercagruppi": M18 lo sostituisce); i Raduni lasciano la vista Eventi, i Mentori la
  Reputazione, gli Ordini il Mercato e la Lista della spesa la vista Professioni: ora sono viste a sé. Gli Avvisi restano
  una pagina di Home (la mappa non li nomina; stanno con il Centro azioni da M9.3). La pagina *Impostazioni* si chiama
  **Generali**, per non ripetere il nome della destinazione.
- **Nessun terzo livello**: i modi del Mercato (e fino al 2026-11-30 quelli di Banca e Reputazione) sono un menu **Mostra** (`Widgets.ModeMenu`, una
  `Widgets.Select` con la sua etichetta, con le stesse chiamate di `Widgets.ChipRow`). Restano chip i filtri veri (le
  schede della banca del gioco, Per me / I miei / Tutti degli Ordini, i temi dei Mentori, le tre liste delle Prove). Restano
  segmentati le scelte (Gilda / Le mie della Disponibilità, la fonte della Season, le durate). La finestra delle
  impostazioni del gioco, che non ha la riga della shell, tiene il suo selettore di pagine.
- **Menu laterale della Banca** (proprietario, 2026-11-30, su un mockup con dati inventati; `Widgets.SideMenu`, con le
  stesse chiamate di `Widgets.ModeMenu`): al posto del menu *Mostra*, a sinistra della pagina un pannello `surface-1` di
  raggio 12, largo **188** e alto quanto la pagina, con le modalità in righe alte **40**, a 6 l'una dall'altra, icona 20
  e nome: *Schede* `grid_view`, *Oggetti* `inventory_2`, *In arrivo* `inbox` (solo ufficiali), *Richieste*
  `assignment`, *Registro* `receipt_long`, *Donazioni* `send_money` (proprietario, 2026-12-01; prima `volunteer_activism`, che è dei kudos), *Denaro* `paid`. La modalità aperta ha una
  pillola `secondary-container` e l'icona piena; quante cose aspettano è un badge `err` sulla sua riga (*In arrivo*). La
  card della modalità sta accanto, a 12. Nel **pannello dentro la finestra della gilda** e in una pagina **più stretta
  di 700** il menu è largo **56** e mostra solo le icone, con il nome nel tooltip e il badge sull'angolo dell'icona. In
  una pagina bassa si stringono prima gli spazi e poi le righe: le sette modalità stanno nella finestra minima
  (720 × 460). Nella card stretta il modulo delle richieste accorcia le sue caselle. Il Mercato tiene il menu *Mostra*
  finché il proprietario non chiede altro.
- **Menu delle professioni** (proprietario, 2026-11-30, su un mockup con dati inventati): nelle **Ricette** della gilda
  lo stesso `Widgets.SideMenu` prende il posto del menu a tendina della professione. Largo **224**, ogni riga ha
  l'**icona del gioco** (§9.10; 22 punti, senza la sua cornice), il nome e a destra il numero di ricette del catalogo; le
  professioni di cui non è condiviso nulla sono **spente** (icona grigia, testo `text-3`), in fondo, sotto una linea. Nel
  pannello della finestra della gilda e sotto i 700 il menu mostra solo le icone, con nome e numero nel tooltip, e anche
  *Shopping list* è solo icona. In una pagina bassa si stringono prima gli spazi, poi le righe fino a **32**, poi il menu
  **scorre** (rotella e barra trascinabile, quella di `Widgets.ChoiceList`; largo **64** quando è stretto) e la
  professione scelta viene portata in vista (`opts.scroll`). Una voce `compact` è una **riga figlia** (#372, le spec di
  una classe nelle Build): alta **28**, immagine di **16**, nome `label-medium`, rientrata sotto la riga madre. Quando
  `SetItems` ricostruisce la lista, nessuna riga tiene lo stato di passaggio del mouse della riga che si è spostata: solo
  la voce attiva ha la pillola. **Menu delle classi delle Build** (proprietario, issue #443, cambia #372): la voce attiva è
  la **classe aperta**, che ha la pillola; la **spec scelta** non ha fondo e ha nome in `control-active` (voce `picked`,
  con `keep`: il clic non sposta la pillola); al passaggio del mouse una riga delle spec ha un **velo di
  `control-active`** al 16 % (24 % premuta; voce `tint`, `Widgets.SIDE_TINT`; SPEC-10 Q263). Gli altri menu laterali
  non cambiano. Accanto, a 12, una card `surface-1` con titolo e fonte in
  alto a sinistra, *Shopping list* in alto a destra, il filtro con il conteggio e la tabella.
- **Menu laterale della Reputazione** (proprietario, 2026-11-30): lo stesso widget e le stesse misure, con *Like*
  `favorite`, *Sociale* `forum`, *Gruppi* `hub` (solo ufficiali) e *Qualcuno di nuovo* `person_search`. Nel pannello
  stretto la tabella dei Like lascia fuori anche la colonna *Ultimo accesso*.
- **Menu laterale del Livellamento** (proprietario, 2026-11-30, su un mockup; Professioni → Livellamento): lo stesso widget, largo 240, con l'immagine della professione del gioco, il nome e il livello (`47/75`); sotto una riga, spente ma cliccabili, le professioni non imparate. Accanto, in una card `surface-1` come nelle Ricette, il contenuto. Sotto 700 pt di pagina e nella finestra Gilda il menu è di sole icone. Una card più stretta di 600 pt toglie colonne e accorcia le parole; se è più bassa di 500 pt (o stretta) i chip vanno dietro il pulsante *Options* (un menu di spunte), l'intestazione è una riga, riepilogo e avvisi una riga con il tooltip, le righe delle tabelle sono alte 28 (`DataTable:SetMetrics`) e i due pulsanti stanno in fondo, alti 32. Non provato nel client vero.
- **Una sola pagina**: la riga mostra solo il nome della destinazione (Community, Economia con la sola Banca).
- **Ultima pagina**: `char.ui.lastView` è un id di vista o `vista:pagina` (`officers:queue`, `settings:info`); gli id di
  prima di M13.7 restano validi (`events` apre Raid → Eventi). `/accord <vista>` funziona come prima.

Non provato nel client vero.

### 9.12 Avvisi sullo schermo (proprietario, 2026-11-29)

Il riquadro chiaro in alto al centro (la snackbar di M12.8) non si notava: il proprietario lo vuole **in basso a sinistra**,
in tono con l'addon ma **luminoso**, con il bordo arancione e le icone, "perché deve essere notato". È la sola eccezione
alla regola di §9.6 sulla snackbar, che resta per le conferme dentro la finestra.

- **Colori.** Quattro token, uno per tema, perché su Aurora (chiaro) l'accento è blu e `warn` è un marrone da fondo
  chiaro: il riquadro è **scuro in tutti e tre i temi** e l'arancione è vivo ovunque. `Tests/test_theme.lua` controlla
  4,5:1 per le tre coppie.

| Token | Nebula | Aurora | Accord | Uso |
|---|---|---|---|---|
| `toast-surface` | `#251735` | `#182636` | `#12373A` | fondo |
| `toast-text` | `#F8F2FC` | `#F2F7FB` | `#F1FAF4` | testo, croce |
| `toast-accent` | `#FC8C46` | `#FF9A3D` | `#FF9A3D` | anello, bagliore, cerchio dell'icona, nome del modulo, *View* |
| `toast-on-accent` | `#1A0710` | `#1F0E00` | `#231000` | icona nel cerchio, testo del pulsante pieno |

| Regola | Minimo | Nebula | Aurora | Accord |
|---|---|---|---|---|
| `toast-text` su `toast-surface` | 4,5:1 | 15,25 | 14,22 | **12,07** |
| `toast-accent` su `toast-surface` | 4,5:1 | 7,17 | 7,26 | **6,09** |
| `toast-on-accent` su `toast-accent` | 4,5:1 | **8,30** | 8,87 | 8,68 |

- **Forma.** Largo 360, alto almeno 72, raggio 16, anello di 2 (`rr_ring2_16`), ombra, bagliore (`glow_s`) di 22 punti
  intorno. A sinistra un cerchio di 40 in `toast-accent` con l'**icona del modulo** (24); in alto il nome del modulo (Label
  medium, `toast-accent`) e la **croce** (con accanto, dove il modulo lo offre, la campana barrata che spegne quel tipo di avviso, M18.5); sotto il testo (Body large); in basso a destra **View** (testo) e, per un tipo
  con un'azione, il suo pulsante pieno (alto 32). Lo strato di stato di §9.2 sul riquadro.
- **Icone** (Material Symbols, §9.10): gruppi `group_eye` (dal 2026-11-30), banca `account_balance`, ordini `handyman`, aste `gavel`, bacheca
  `storefront`, annunci `campaign`, sondaggi `ballot`, like `favorite`, kudos `volunteer_activism` (2026-12-01), mentori `school`, obiettivi `flag`, manuale `menu_book`,
  prove `hourglass_top` (`group_add` è "pubblica un gruppo"), ufficiali `shield_person`, raduni `location_on` (il drago è Raid, le spade sono il ruolo danni), rari `visibility` (2026-12-01), storia della gilda `crown`, bingo
  `grid_view`, quiz `quiz`, Secret Santa `redeem`, build `account_tree`, riepilogo `history`, versione nuova `download`;
  il riquadro di somma, di prova e un modulo senza icona `notifications`. Se l'atlante non si carica il cerchio resta vuoto. Ogni icona segue [ui-icons.md](ui-icons.md).
- **Arrivo.** Dissolvenza (320 ms) e bagliore che **pulsa** per 2,4 s, poi fermo a 0,45. Con *Animazioni: spente* il
  riquadro compare e basta; con *Effetti neon: spenti* niente bagliore né ombra, resta l'anello.
- **Posto.** In basso a sinistra, a 32 dal bordo e **300** dal fondo, sopra la chat predefinita; se la chat in
  quell'angolo è più alta, 40 sopra il suo bordo (al massimo metà schermo). Si **trascina** un riquadro: si sposta la
  pila, il posto è dell'account (`account.settings.toastPos`). Nella metà alta dello schermo la pila cresce verso il basso.
  In Settings, carta *Notices*: **Mostra un avviso di prova** (resta 20 s) e **Ripristina la posizione**.
- **Pila.** Al massimo **3** insieme, a 12 l'uno dall'altro, il più nuovo più lontano dall'angolo; 3 in attesa, oltre si
  sommano. 6 s ciascuno, o 4, 10 s o fino alla chiusura a scelta (#491; l'azione ha la sua durata); il tempo **si ferma sotto il mouse** e, finché il mouse è su un
  riquadro, quelli sullo schermo non si spostano.

Non provato nel client vero.

### 9.13 Pagine delle Impostazioni a tutta larghezza (proprietario, 2026-11-30)

Con una colonna larga 520 la finestra restava vuota per più di metà. Le quattro pagine (**Generali**, **Cosa condivido**,
**Community**, **Info**) mettono le card in **colonne che riempiono la larghezza** (`View.Grid` in `UI/Settings.lua`):

| Larghezza della pagina | Colonne |
|---|---|
| da 1292 punti | 3 |
| da 856 a 1291 | 2 |
| meno (pannello nella finestra della gilda, finestra Impostazioni del gioco) | 1, larga quanto la pagina |

- Nessuna colonna è più stretta di 420 se sono due o più; tra le card 16 punti in entrambe le direzioni. **Info** ha
  quattro card e si ferma a 2 colonne.
- Le card restano nell'ordine di prima e ognuna va nella **colonna più corta** (a parità, quella più a sinistra). La
  disposizione si rifà quando la pagina cambia misura.
- Il contenuto segue la card: testi, righe, chip, campi dei link. Un'etichetta con un controllo segmentato che non ci
  stanno affiancati vanno **una sopra l'altro**; i pulsanti di *Assenza* e degli avvisi di prova vanno a capo.
- In *Cosa condivido* il testo introduttivo occupa tutta la larghezza, sopra le colonne.

Non provato nel client vero.

### 9.14 Il grafo dei gruppi (proprietario, 2026-11-30)

La mappa dei gruppi (Reputazione → *Gruppi*, [SPEC-07 §3.3](SPEC-07-reputation-social.md#33-mappa-dei-gruppi)) è un grafo
**come la vista grafo di Obsidian**: tela grafite, linee grigie sottili tutte uguali, punti nei colori dei gruppi di
Obsidian, il viola sul punto sotto il puntatore. Ha token propri, in tutti e tre i temi (i due scuri uguali):

| Token | Nebula, Accord | Aurora | Uso |
|---|---|---|---|
| `graph-bg` | `#1E1E1E` | `#FAFAFA` | la tela |
| `graph-line` | bianco al 13 % | nero al 16 % | le linee (al 27 % di sé sotto un passaggio del mouse altrove) |
| `graph-text` | `#A0A0A0` | `#5C5C5C` | i nomi, il suggerimento in basso |
| `graph-text-hi` | `#EDEDED` | `#111111` | il nome sotto il puntatore, i pulsanti − / + |
| `graph-accent` | `#9B7BF7` | `#7A55E8` | il punto sotto il puntatore e le sue linee |
| `graph-1` … `graph-9` | rosso, oro, lime, verde, acqua, azzurro, indaco, viola, rosa | gli stessi più scuri | i gruppi (`Theme.GRAPH`), anche il numero nella tabella |

- **Contrasto** (provato da `test_theme`): punti e viola almeno 3:1 sulla tela (WCAG 1.4.11), nomi almeno 4,5:1.
- **Accessibilità**: il colore non è l'unico segno del gruppo (il tooltip e la tabella dicono il numero); la tabella
  sotto il grafo ha gli stessi dati in forma ordinabile; i pulsanti di zoom hanno un tooltip; l'area di un punto è
  almeno 12 punti anche quando il punto è più piccolo.
- **Costo**: la disposizione si calcola solo quando cambiano i dati; uno zoom riposiziona i punti una volta, un
  trascinamento sposta un solo riquadro, un passaggio del mouse ricolora una volta; nessun calcolo in `OnUpdate`.

Non provato nel client vero.

### 9.15 Accessibilità: la dimensione dell'interfaccia (issue #457, revisione A-02, 2026-12-03)

*Impostazioni → Aspetto → Dimensione dell'interfaccia* (80–130 %, `account.settings.windowScale`) vale per **tutto ciò
che Accord disegna sullo schermo**, non solo per la finestra. Il valore ha un solo punto di lettura
(`Theme.UIScale`, e `Window.Scale` lo ripete).

| Elemento | Come prende la scala |
|---|---|
| La finestra di Accord | `Window:ApplyScale` |
| Dialoghi sullo schermo (`Widgets.Dialog` senza genitore o su `UIParent`) | `Theme.ScalePopup`; il velo copre comunque tutto lo schermo |
| Menu a discesa (`Widgets.Select`), menu (`Widgets.Menu`), tooltip di Accord | `Theme.ScalePopup` |
| Avvisi sullo schermo (§9.12), icone fluttuanti e la loro lista | `Theme.ScalePopup` |
| Elementi **dentro** un altro riquadro (dialogo sulla finestra, scheda laterale, snackbar) | ereditano la scala del riquadro, senza applicarla due volte |
| Il pannello nella finestra della gilda e la pagina nelle Impostazioni del gioco | restano alla misura del gioco |
| `GameTooltip` (oggetti, magie, pulsante della minimappa) | **mai**: è un solo riquadro per il gioco e per tutti gli addon, una scala resterebbe sui loro tooltip, e le righe di Accord non si possono ingrandire da sole |

- **Un cambio della misura aggiorna subito** anche ciò che è aperto (`Theme.Rescale`), come un cambio di scala o di
  risoluzione del gioco.
- **Carattere minimo**: come disegnato, nessun testo scende sotto **9 punti** (`Theme.MIN_FONT`). Un oggetto font ha
  la misura `max(misura del ruolo, 9 / scala)`, a quarti di punto (`Theme.FontSize`): all'80 % i testi da 10 e 11
  punti diventano 11,25; dal 90 % in su valgono le misure di §9.4. Gli oggetti font sono comuni a tutta l'interfaccia:
  sotto il 90 % quei testi crescono anche nel pannello della finestra della gilda.
- **Sullo schermo**: finestra, toast, tooltip e menu restano bloccati dentro lo schermo (`SetClampedToScreen`). Un
  dialogo la cui scheda non ci starebbe alla misura scelta si disegna più piccolo, mai sotto il **90 %**
  (`Theme.FIT_MIN`) né sotto la misura scelta, se è minore. La pila dei toast che uscirebbe dallo schermo si sposta
  dentro di quanto sporge, senza salvare il posto.
- **Posti salvati** (finestra, toast, icona fluttuante) in unità dello schermo: cambiare misura non li sposta.
- **Tooltip accanto a un nome** (ancora a un punto): lo scostamento, misurato nelle unità del proprietario, si converte
  in quelle del tooltip, anche per `GameTooltip`.
- **Non scalato**: il riquadro *Mestiere* a schermo (`UI/ProfTracker.lua`).

Non provato nel client vero.

### 9.16 Accessibilità: scorrere le tabelle (issue #460, revisione A-01, 2026-12-03)

Una tabella non si scorre solo con la rotella: la barra si trascina, il binario sfoglia a pagine, Pag Su e Pag Giù
fanno lo stesso dalla tastiera. Il cursore, unico segno che ci sono altre righe quando non si usa la rotella, sta sopra
3:1 in ogni tema. Misure, colori, contrasto e limiti dei tasti: §9.9, «La barra di scorrimento».

### 9.17 I clic sulle righe delle tabelle (issue #487, revisione U-06, 2026-12-03)

Una regola sola in tutte le tabelle, applicata da `Widgets.DataTable` (opzioni `member` e `menu`, anche nelle tabelle
di `Widgets.Sheet`):

| Riga | Clic sinistro | Clic destro |
|---|---|---|
| un membro, o ne nomina uno (Roster, Inattivi, Sicurezza, Timeline, richieste e registri di banca, reputazione, mentori, nuovi, «con chi ho giocato», desideri, rari, tabelle di raid e stagione, artigiani sotto una ricetta, personaggi sotto una missione, capogruppo nell'elenco della ricerca di gruppi, candidati di un gruppo, addon di gilda) | la **scheda del membro** (che sta sulla pagina Roster: la vista cambia) | il menu: azioni della riga, `Open member card`, `Whisper`, `Invite` |
| un'altra cosa con un proprio significato (ordine, asta, annuncio, sondaggio, quiz, bingo, kudos, prova, coda manuale, build, revisione del manuale, radunata, voce della lista nera, voce dell'Action Center) | resta quello di prima (apre o sceglie la riga) | se nomina membri, il menu con le loro schede (`Member card: Nome` quando sono più di uno) |

- `Whisper` e `Invite` solo per un altro membro della gilda. Chi non ha una scheda (uscito dalla gilda) non apre nulla e
  non ha voci di menu.
- Il tooltip di una riga di membro termina con `Left click: member card. Right click: menu.`
- Eccezione: la **revisione** degli ufficiali (finestra modale, la scheda resterebbe sotto il velo): i due clic su un
  personaggio aprono il suo menu, senza scheda.
- I pulsanti dentro una riga fanno la loro azione; quelli sulle celle di professione e sicurezza del Roster passano il
  clic destro alla riga.

### 9.18 Date e ore (issue #489, revisione U-10, 2026-12-03)

Un solo formattatore, `Core/Dates.lua`, per ogni data e ora mostrata. Cambia solo la visualizzazione: ciò che si salva,
si invia e si esporta resta com'era.

**Orologio: quello del reame**, il riferimento comune della gilda (lo stesso del calendario di gioco).

| Dato | Com'è salvato | Come si mostra |
|---|---|---|
| un istante (`GetServerTime`, secondi UTC): sondaggi, storico del MOTD, manuale, diario, banca, timeline, radunate… | secondi | ora del reame = istante + scarto (`Dates.Offset`: calendario del reame meno ora del server, al quarto d'ora) |
| l'inizio di un evento (`Calendar.Stamp`: ora del reame letta come UTC) | secondi | così com'è |
| un giorno `YYYYMMDD`, o un istante che vale un giorno UTC intero (progresso di raid) | giorno | il giorno, senza conversione |

- Un client senza orologio del reame (`C_DateAndTime.GetCurrentCalendarTime`) mostra l'ora del computer e non dice
  nulla sull'orologio.
- Limite noto: lo scarto è quello di adesso; un'ora che sta oltre un passaggio da o per l'ora legale risulta spostata di
  un'ora.

**Assoluto o relativo**: assoluto (data, o data e ora) per un momento da pianificare o da citare (eventi, chiusure, voci
di storico, «aggiornato il»); relativo (`2 h ago`, scala di [SPEC-11 §1.2](SPEC-11-data-trust.md#12-letà), `Dates.Age`)
per dire quanto è vecchio un dato o una richiesta.

**Formato**: il giorno nell'ordine della lingua (chiave `DATE_FORMAT` con `{y}`, `{m}`, `{d}`):
`2026-12-03` (enUS, koKR, zhCN), `03/12/2026` (itIT, frFR, esES, ptBR), `03.12.2026` (deDE, ruRU); l'ora sempre a 24 ore
`HH:MM`. I campi da scrivere e le esportazioni restano `YYYY-MM-DD [HH:MM]` (`Dates.IsoDay`, `Dates.IsoStamp`).

**Dire che è l'ora del reame**:

- dove si vede un'ora del giorno, un tooltip dice `Realm time`, oppure `Realm time — your time: %s` quando l'ora del
  computer è diversa (con la data se è un altro giorno); nelle tabelle il titolo della colonna dice `Realm time` e la
  riga dà la propria ora;
- dove un tooltip non c'è (toast, righe del centro azioni e del pannello privacy, qualche riga di testo) si aggiunge
  `(realm time)` solo quando le due ore sono diverse;
- una data senza ora non ha tooltip.

### 9.19 Accessibilità: la tastiera in dialog e moduli (issue #494, revisione A-03, 2026-12-03)

Un meccanismo solo, in `UI/Widgets/Core.lua`: un dialog o un modulo dichiara **l'ordine di Tab** (i campi di testo) e il
**pulsante predefinito** con `Widgets.FormKeys(campi, pulsante)`; `Widgets.DefaultButton(campo, pulsante)` ne dà un
altro a un campo solo. Layout e testi non cambiano.

| Tasto | Cosa fa |
|---|---|
| Tab | il campo seguente; dall'ultimo torna al primo |
| Maiusc+Tab | il campo precedente; dal primo va all'ultimo |
| Invio, campo di una riga | clic sul pulsante predefinito, se è visibile e acceso; altrimenti nulla (il campo tiene la tastiera) |
| Invio, testo di più righe | una riga nuova, come sempre |
| Esc | invariato (lascia il campo o chiude, con la conferma della candidatura di #481) |

- Tab salta i campi nascosti o spenti e porta in vista il campo scorso fuori da un riquadro che scorre.
- Il pulsante predefinito è quello principale (*Salva*, *Pubblica*, *Invia*…) e può essere quello del momento (il
  manuale: *Save* o *Keep mine*). Un pulsante «premi, poi Confirm» conserva la conferma: Invio vale come un clic.
- Negli editor di build, talenti, equipaggiamento, priorità e guide Invio su un campo di una riga salva.
- **Solo Tab**, senza pulsante predefinito: la creazione di un gruppo (si fa con un clic, SPEC-22 §4.5), l'editor del
  profilo di gilda (Invio conferma il campo, SPEC-25 §11) e le finestre di soli campi da copiare.
- **Eccezioni**: in Raid-Helper Invio preme *Check*, l'importazione resta un clic; nella richiesta di banca, con la lista
  degli oggetti aperta, Invio la chiude e non invia; l'indirizzo da importare nell'editor dei talenti preme *Import*.
- Menu (§9.6) e ricerca restano con i propri tasti.

Non provato nel client vero.

### 9.7 Cosa non si prende da M3

- I **colori dinamici** e la palette di base di M3: valgono i tre temi di §4.
- **Roboto**: restano i font di FDCP (M3 permette un carattere del marchio).
- Le aree di clic da 48 e le righe di lista da 56: Accord è denso (§9.5).
- Le animazioni "a molla" di M3 Expressive: restano le dissolvenze brevi di `Motion` (100–250 ms), spente con le animazioni.
- Il pulsante "elevato" e il FAB: Accord non li usa.

### 9.8 Come si applica

1. **M12.6, base**: i token nuovi in `UI/Theme.lua` per i tre temi (con i test di contrasto); gli strati di stato con
   il colore del contenuto; le fette di forma 4, 16 e 28 (`tools/make_media.py`); i ruoli tipografici di §9.4.
2. **M12.7, componenti**: `UI/Widgets/` secondo §9.6 (schede, pulsanti con i quattro tipi, chip filtro, segmentati,
   menu, campi, card, tabella, side sheet, dialog, tooltip, badge, interruttore, snackbar); i test dei widget.
3. **M12.8, viste** (fatto): ogni vista usa il componente giusto (un solo pulsante pieno, i filtri come chip, la riga
   scelta in `secondary-container`), le anteprime di §8 e il wiki rifatti.

Le regole §9.9–§9.11 (tabelle, icone, navigazione) si applicano nei passi M13.6–M13.8 della [roadmap di M13](../roadmap/M13-economy.md).

Da questo momento ogni modifica grafica, anche una correzione, segue questa sezione. Una regola che il gioco non permette
si annota qui, con il motivo.

## 10. Visione dei colori (proprietario, 2026-12-01)

Un'impostazione a parte dal tema, **Impostazioni → Aspetto → Visione dei colori**, salvata per account
(`account.settings.vision`, §2) e applicata subito, senza `/reload`: `Theme.ApplyVision` ridipinge ogni regione
registrata (`Theme.Apply`) ed emette `VISION_CHANGED(modalità)` perché le viste ridisegnino i segni nei loro testi.

| Modalità | Per chi | Successo | Attenzione | Errore | Neutro |
|---|---|---|---|---|---|
| **Normale** (`normal`, predefinita) | tutti | il tema com'è | il tema com'è | il tema com'è | il tema com'è |
| **Rosso-verde** (`rg`) | deuteranopia, protanopia | blu | ambra-giallo | vermiglione | grigio |
| **Blu-giallo** (`by`) | tritanopia | verde acqua | rosa | rosso | grigio |

### 10.1 Cosa cambia

- **Solo i token che portano un significato** (`Theme.VISION_TOKENS`): `ok`, `warn`, `err`, i livelli delle missioni
  `quest-gray…quest-red`, la difficoltà delle ricette `prof-gray…prof-orange` (gli stessi valori dei primi quattro
  livelli, come nei temi) e i nove colori delle comunità del grafo `graph-1…graph-9`. Sfondi, testi, accento, bordi e
  avvisi restano quelli del tema. Le sostituzioni stanno in `Theme.vision[tema][modalità]`; `Theme.Color(token, tema,
  modalità)` le legge prima del tema.
- **Normale è il tema esatto**: nessun colore e **nessun segno** in più (proprietario, 2026-12-01). I test lo
  verificano token per token.
- **I colori delle classi** vengono dal gioco e non cambiano; accanto c'è già il nome o l'icona della classe.

### 10.2 Come sono stati scelti

Le scale (livelli, ricette) e i nove colori del grafo sono ricavati dalle tinte del proprietario con una ricerca su
una griglia OKLCH: per ogni tema e modalità i colori devono rispettare il contrasto WCAG (testo 4,5:1 sulle superfici,
compresa la riga scelta `secondary-container`; i punti del grafo 3:1 su `graph-bg`; `on-error` 4,5:1 su `err`; sul
tema chiaro anche il badge al 16 %) e restare il più lontani possibile fra loro (CIEDE2000) sia con la vista normale sia
con la deficienza simulata (matrici di Machado, Oliveira e Fernandes 2009, gravità 1, in RGB lineare).

| Gruppo | Distanza minima richiesta | Valori ottenuti |
|---|---|---|
| Stati (ok, attenzione, errore) | 10 | 10,9–36,6 |
| Livelli delle missioni e ricette | 7 | 7,8–22,3 |
| Comunità del grafo | 10 | 10,8–23,6 |

Il caso più stretto è Aurora in rosso-verde: sul fondo chiaro il contrasto 4,5:1 lega i passi della scala a una banda
stretta di chiarezza, e i toni sono più spenti (l'errore è un mattone, il livello rosso quasi marrone). Per questo le
scale hanno sempre il loro secondo segno (§10.3).

`tools/check_colour_vision.py` rilegge `Theme.vision` e rifà la simulazione (lo chiama `tools/check_docs.py`, quindi
la CI); `Tests/test_theme.lua` controlla il contrasto in ogni tema × modalità.

### 10.3 Mai solo il colore

In una modalità per il daltonismo (`Theme.VisionOn()`) ogni colore che porta un significato ha un secondo segno;
`Theme.Cue(token)` lo dà come testo («» in Normale), `Theme.WithCue(token, testo)` lo mette davanti al testo:

- **stati**: un'icona di forma diversa nel colore dello stato: spunta (`ok`), triangolo (`warn`), croce (`err`);
- **livello delle missioni**: da una a cinque tacche (banale → molto difficile), piene nel colore del livello, vuote
  in `outline`;
- **difficoltà delle ricette**: da zero a tre tacche (nessun punto → sicuro).

Revisione delle viste (2026-12-01): dove lo stato si leggeva **solo** dal colore.

| Vista | Prima | Ora, in una modalità per il daltonismo |
|---|---|---|
| Missioni, colonna Livello | il colore del livello | le tacche davanti al livello |
| Missioni, scheda di chi ha la missione | il colore del livello | le tacche davanti al livello |
| Professioni, catalogo delle ricette | il colore del nome | le tacche davanti al nome |

Non cambiano, perché hanno già un testo o una forma: lo stato in linea del roster (la parola), la raccolta e il
livellamento (la colonna con il nome del colore), le barre di avanzamento (la lunghezza), le spunte dell'accoglienza e
dell'equipaggiamento (la forma), i messaggi di attenzione ed errore (il testo), il badge di conteggio (il numero), la
mappa dei gruppi (le comunità sono raggruppate nello spazio e il suggerimento dice il numero della comunità).

**Non verificato nel client**: le tacche e le icone sono texture dentro il testo (`|T…|t`) con la tinta; la loro
dimensione e il loro allineamento si guardano in gioco.
