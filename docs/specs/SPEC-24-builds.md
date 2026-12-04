# SPEC-24: Build

Specifica dell'**extra di M18** ([roadmap](../roadmap/M18-builds.md), passi M18.7–M18.14, prima di M19.2): la destinazione **Build** della barra, dove gli ufficiali pubblicano per ogni classe, spec e contenuto (**Raid**, **PvP**, **Questing**) la **build dei talenti** disegnata come la finestra del gioco, il **set di equipaggiamento** consigliato, la **priorità delle statistiche** e le **guide** scritte in Accord. I membri le leggono, copiano il codice dei talenti e vedono quali oggetti consigliati hanno già. Ogni sezione dice il passo che la realizza; M18.14 è la prova nel gioco e il rilascio, da chiedere al proprietario (proposta `v0.18.1`, [ADR 0020](../adr/0020-one-version-per-milestone.md)). Le scelte che spettano al proprietario sono in [SPEC-10](SPEC-10-risks-open-questions.md) (Q111–Q121, Q123), con una proposta che il codice applica finché il proprietario non risponde. La decisione di architettura è [ADR 0034](../adr/0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md).

Nasce dalle build di gilda di M15.6–M15.7 ([SPEC-19 §8](SPEC-19-community.md#8-le-build-di-gilda-m156m157)): l'insieme `builds`, il codice di Accord `ACB1`, la forma degli alberi dal client e la regola che Accord non applica i talenti **restano quelli di SPEC-19**; questa specifica dice che cosa si aggiunge e che cosa cambia.

**Criterio di uscita** (M18.14, nel gioco):
- un membro apre **Build → Talent trees** sulla sua classe e *Raid* e vede la build degli ufficiali disegnata come la finestra del gioco, con lo sfondo dell'albero, i gradi e le frecce dal client, e i quattro conteggi dei punti;
- un ufficiale importa un link di Wowhead e compaiono gli stessi talenti;
- in **Equipment** il membro vede gli oggetti consigliati con i tooltip del gioco e un segno su quelli che ha;
- **Stats** e **Guides** mostrano ciò che hanno scritto gli ufficiali;
- un client `v0.18.0` nella stessa gilda continua a ricevere le build dei talenti e nient'altro.

Nomi di codice, campi e testi dell'interfaccia in inglese (con la traduzione italiana in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Le ore sono ore del server in secondi (`Compat.ServerTime()`); le lunghezze sono in **byte** UTF-8; ogni testo scritto da un giocatore passa dalla pulizia di [SPEC-15 §4.4](SPEC-15-guild-handbook-loot.md#44-pulizia).

## 1. Principi

Valgono le regole di fiducia di [ADR 0005](../adr/0005-trust-first-hand-records-and-officer-relays.md), i principi della comunità ([SPEC-19 §1](SPEC-19-community.md#1-principi), COM-05, COM-06, COM-09) e quanto resta fuori sempre ([SPEC-00 §3](SPEC-00-vision-scope.md#3-cosa-resta-fuori-sempre)). In più:

| # | Regola | Che cosa vuol dire qui |
|---|---|---|
| BKT-01 | **Accord non cambia talenti né equipaggiamento** | nessun clic, record o messaggio porta a una chiamata che sceglie, compra, salva, carica o importa talenti ([SPEC-19 §8.6](SPEC-19-community.md#86-accord-non-applica-i-talenti), con la sola eccezione di §3.2), né a una che indossa, scambia o sposta un oggetto (`EquipItemByName`, `EquipItem`, `C_Item.EquipItemByName`, `PickupInventoryItem`, `PickupItem`, `PickupContainerItem`, `C_Container.PickupContainerItem`, `C_Container.UseContainerItem`, `UseItemByName`, `AutoEquipCursorItem`, `C_EquipmentSet.UseEquipmentSet`, `C_EquipmentSet.CreateEquipmentSet`, `C_EquipmentSet.SaveEquipmentSet`); il test le sostituisce nel client finto con funzioni che lo fanno fallire |
| BKT-02 | **Nulla del gioco si distribuisce** | nomi, icone, testi e tooltip dei talenti, lo sfondo degli alberi, le icone delle classi, i nomi, le qualità, le icone e i tooltip degli oggetti, i nomi delle statistiche e degli spazi si leggono **dal client** mentre si gioca (§3), quindi seguono la lingua del client (M23); nessuno entra nel codice, nei record o nell'atlante |
| BKT-03 | **Solo ID nei record** | un set porta numeri di oggetto, mai nomi o link; una priorità porta chiavi fisse (§9.1), mai nomi; nessun record porta un indirizzo |
| BKT-04 | **Nessun sito** | nessun testo delle viste nomina o collega un sito, salvo la pagina dei feedback; il link di Wowhead (§6) si legge solo per farne un codice `ACB1` e **non si salva, non si mostra, non si apre**; le guide non hanno collegamenti (§10.1) |
| BKT-05 | **Scrivono gli ufficiali** | build, set, priorità e guide li scrivono il Guild Master e gli ufficiali, con l'autorità del manuale e delle build di M15 (BLD-01); i membri leggono, copiano e confrontano |
| BKT-06 | **Niente copiato** | nessuna guida, lista, priorità o build presa da siti o da altri addon (COM-09: solo ispirazione, mai letti né usati); gli ufficiali scrivono le loro |
| BKT-07 | **Ciò che si possiede resta sul computer** | "you have it" si calcola dall'inventario di M13.4 ([SPEC-17 §5.4](SPEC-17-guild-economy.md)) e da ciò che il personaggio indossa, solo su questo computer: non entra in nessun record, riepilogo o messaggio |
| BKT-08 | **Il traffico condiviso non sale** | un solo insieme nuovo, piccolo e scritto a mano, consegnato come il manuale (§7.6); il limite di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) resta quello di oggi |

## 2. La destinazione, l'interruttore, i file

### 2.1 L'interruttore `buildkit`

Tutto ciò che questa specifica aggiunge è dietro un interruttore nuovo, **`buildkit`**, in [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **spento** nei passi M18.8–M18.13 e **acceso** da M18.14. M18.7 lo scrive qui e non cambia codice; lo aggiunge M18.8, con la riga del commento in testa al file. `buildkit` richiede `community` (`Features.REQUIRES`): le build dei talenti restano nell'insieme `builds` di M15, che vive dietro `community`.

- **Spento**: la destinazione **Build** non si vede e la pagina *Builds* di M15 resta in Community **esattamente come oggi** (stessi filtri, stessa tabella, stessa scheda laterale); `/accord builds` apre quella pagina; l'insieme `buildkit` (§7) non si scrive, non si accetta e non si manda (`feature = "buildkit"` nella definizione di `Net/Store.lua`) e il suo riepilogo non parte (§12.2).
- **Acceso**: la pagina delle build **esce da Community** e la destinazione Build compare nella barra; `/accord builds` apre *Talent trees*; gli id di `Config.VIEWS` di prima (`builds`, `community:builds`) restano validi e aprono la pagina nuova.

*Realizzazione (M18.14)*: `buildkit = true` in `Core/Features.lua`. I test della pagina di M15 (`Tests/test_builds.lua`, la parte di Community di `Tests/test_ui_m3.lua`, la regola R29 di `Tests/test_talent_shape.lua`) e i client `v0.18` finti dei test fra client (`released` in `Tests/test_buildkit.lua`, `Tests/test_stats.lua`, `Tests/test_guides.lua`) tengono l'interruttore spento di proposito; `Tests/test_ui_shell.lua` e `Tests/test_locales.lua` vedono la destinazione nella barra di un membro, dopo Community.

L'interruttore della gilda di M15 (`builds` nel record `G` dell'insieme `community`, [SPEC-19 §2.2](SPEC-19-community.md#22-gli-interruttori-della-gilda-e-del-giocatore)) vale per **tutta** la destinazione: spento dalla gilda, la destinazione non si vede e il client esce sia da `builds` sia da `buildkit`. Un client `v0.18` legge lo stesso nome e non conosce `buildkit`: per lui spegne solo `builds`, come oggi.

### 2.2 La destinazione e le sue cinque pagine

La **decima** destinazione della mappa di [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), aggiunta dal proprietario (2026-11-30, decisione 1), **dopo Community e prima di Personale** (SPEC-10 Q111). Le pagine sono schede della riga in alto, con le icone di Material Symbols scelte dal proprietario:

| Pagina (`Config.VIEWS`) | Icona | Contenuto | Passo |
|---|---|---|---|
| **Builds** (`build`) | `build` | per la classe e il contenuto scelti, una card per spec con la build, il set, le prime statistiche e le guide (§11) | M18.13 |
| **Talent trees** (`talents`) | `park` | i tre alberi della build, disegnati come la finestra del gioco (§5) | M18.8, M18.9 |
| **Equipment** (`gear`) | `apparel` | il set consigliato, posto per posto, con "you have it" (§8) | M18.10 |
| **Stats** (`stats`) | `analytics` | la priorità delle statistiche (§9) | M18.11 |
| **Guides** (`guides`) | `school` | le guide scritte dagli ufficiali (§10) | M18.12 |

La destinazione ha l'icona **`build`** (proprietario). `build`, `park`, `apparel` e `analytics` non sono ancora nell'atlante (`school` sì): M18.8 le aggiunge con `tools/make_icons.py` (un'icona nuova vuole il **riavvio del gioco**, non basta `/reload`). Le pagine che non hanno ancora il loro passo mostrano uno stato vuoto che dice che cosa arriva ("Gear sets arrive in a later version."). La prima apertura va su *Talent trees* finché *Builds* (§11) non c'è, poi su *Builds*.

### 2.3 La lista delle classi e i chip

Uguali in tutte e cinque le pagine, così cambiare pagina non cambia la scelta:

- **La lista delle classi** a sinistra: `Widgets.SideMenu` ([ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27), come il menu delle professioni), largo 188, una riga per classe nell'ordine di `Specs.ORDER`, con l'**icona della classe dal client** (§3.1) e il nome nel colore della classe; a destra il numero di build della classe. Dal 2026-12-01 (proprietario) tutte le classi hanno l'icona a colori e il nome nel colore della classe, anche senza build, e **la classe scelta apre sotto di sé le sue spec** (righe rientrate con l'icona della spec, `BuildsShell.MenuItems`; dal #372 sono **righe figlie compatte**: alte 28, icona di 16 e nome più piccolo, così non sembrano altre classi; dal #443 il fondo di scelta è sulla **classe aperta**, la spec scelta ha il testo nel verde acqua `control-active` e le righe delle spec hanno un velo di `control-active` al passaggio del mouse ([SPEC-10 Q263](SPEC-10-risks-open-questions.md)); la lista ricostruita dopo un clic non lascia l'evidenziazione sulla riga che si è spostata); nelle *Guides* la prima è *All specs*. La pagina Builds (panoramica) mostra solo le classi. Nel **pannello stretto** della finestra Gilda e sotto i 700 punti diventa un **menu** (`Widgets.Select` con l'icona della classe), come deciso con Q111.
- **I chip del contenuto**, nella barra degli strumenti: *Raid*, *PvP*, *Questing* e *Dungeons* solo finché esiste almeno una build `dungeon` della classe scelta (§4.1, Q112). *Questing* è il contesto `level` di M15, con l'etichetta nuova `BK_CTX_QUESTING` ("Questing", anche in italiano); il valore del record non cambia. *Realizzazione (M18.8)*: `BUILDS_CTX_LEVEL` resta "Levelling", perché con l'interruttore spento la pagina di M15 deve restare **uguale** (§2.1); la pagina di M15 sparisce con l'interruttore acceso, e con lei la parola vecchia.
- **I chip delle spec**: dal 2026-12-01 solo nel pannello stretto, dove il menu delle classi non c'è; altrimenti le spec stanno nel menu. Le spec sono quelle di `Specs.BuildOf`: i tre alberi più le **spec proprie delle build** (`Specs.BUILD_EXTRA`, proprietario 2026-12-01): *Guardian* per il druido (albero Feral, tank, icona `Ability_Racial_BearForm`), *Smiter* per il prete (albero Holy, icona `Spell_Holy_HolySmite`), *Shockadin* per il paladino (albero Holy, icona `Spell_Holy_SearingLight`); il Feral prende l'icona `Ability_Druid_CatForm`. Valgono solo nelle build (talenti, equipaggiamento, statistiche, guide): roster di stagione e gruppi restano sui tre alberi. Un client fino alla `v0.19.x` rifiuta (`owner`) un record con queste spec. Icone **[verificare]** nel gioco.
- **I chip del contenuto** hanno l'icona prima del nome (2026-12-01): Raid `dragon`, PvP `swords`, Questing `explore`, Dungeons `skull`.
- **All'apertura**: la classe del personaggio, *Raid*, e la spec del personaggio (l'albero con più punti, `TalentShape.Mine`) **se ha qualcosa** in quel contenuto, altrimenti la prima spec che ne ha (come M15.7). Finché il giocatore non sceglie, il predefinito segue i dati che arrivano. La scelta resta per la sessione (non si salva).

### 2.4 File nuovi e cambiati

| File | Contenuto | Passo |
|---|---|---|
| `UI/BuildsShell.lua` | la destinazione, le cinque schede, la lista delle classi, i chip e la scelta comune; le pagine che aspettano il loro passo | M18.8 |
| `UI/TalentTree.lua` (cambiato) | l'albero disegnato come la finestra del gioco (lo stile `game`; lo stile di M15 resta per la pagina di M15): sfondo, caselle, gradi, frecce; in sola lettura e in modifica | M18.8, M18.9 |
| `UI/TalentsPage.lua` | la pagina *Talent trees*: la card, il menu delle build, *Copy code*, *Open a code*, la barra dei punti (M18.8 la separa da `UI/Builds.lua`, che resta la pagina di M15 con il suo editor) | M18.8, M18.9 |
| `UI/Builds.lua` (cambiato) | la pagina di M15, nascosta con l'interruttore acceso; il suo editor finché M18.9 non dà alla pagina nuova il suo | M18.8, M18.9 |
| `Data/TalentShape.lua` (cambiato) | la forma delle altre classi attraverso la configurazione di visione (§3.2) | M18.8 |
| `Data/WowheadLink.lua` | la lettura di un link del calcolatore (§6) | M18.9 |
| `UI/TalentEditor.lua` | l'editor degli ufficiali sugli alberi (§5.2), con *Import from Wowhead* | M18.9 |
| `Data/TalentCode.lua` (cambiato) | le regole del gioco per i clic dell'editor (`CanAdd`, `CanRemove`, `Add`, `Remove`) | M18.9 |
| `Data/BuildKit.lua` | l'insieme `buildkit`: set, priorità, guide (§7) | M18.10–M18.12 |
| `UI/Gear.lua`, `UI/Stats.lua`, `UI/Guides.lua` | le pagine *Equipment*, *Stats*, *Guides* e i loro editor | M18.10–M18.12 |
| `UI/BuildsOverview.lua` | la pagina *Builds* (§11) | M18.13 |
| `Tests/mock/88_traits.lua` (cambiato) | la configurazione di visione finta (§3.2); le funzioni di BKT-01 fanno fallire il test | M18.8, M18.10 |

### 2.5 Eventi del Bus e dati locali

`BUILDKIT_CHANGED(id)` per ogni record dell'insieme nuovo (oltre a `BUILDS_CHANGED(id)` di M15), `BUILDS_PICK_CHANGED()` quando cambiano la classe, il contenuto o la spec scelti. Si aggiungono all'intestazione di `Core/Bus.lua`.

Nessuna migrazione di schema. Locali, solo su questo computer: il libro degli avvisi di M18.13 (*Realizzazione*: è quello del centro avvisi, `GuildKey:Data().notify.seen.buildkit = { [id] = revisione annunciata }`, come per ogni altro modulo; non serve un `GuildKey:Data().buildkit` a parte) e, in M18.10, la parte **indossata** dell'inventario (§8.3). *Cancella i dati della gilda* (M6.1) toglie `buildkit`. Il **backup personale** (M7.5) non prende nulla di nuovo: i record tornano dalla sincronizzazione.

## 3. Che cosa si legge dal client

*Realizzazione (M18.8)*: le API usate per gli alberi, le icone e la configurazione di visione sono state controllate nel dump: `C_ClassTalents.InitializeViewLoadout(specID, level)`, `C_ClassTalents.GetTraitTreeForSpec`, `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetTreeNodes`, `C_Traits.GetNodeInfo`, `C_Traits.GetTreeInfo` (`uiTextureKit`), `C_SpecializationInfo.GetSpecializationInfo(…, classID)` (`icon`, `background`), `C_Texture.GetAtlasInfo`, `C_CreatureInfo.GetClassInfo`, `C_Spell.GetSpellTexture`, `InCombatLockdown` ci sono; **non** ci sono (restano **[verificare]**): `Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID`, la finestra dei talenti del gioco (Accord guarda `PlayerSpellsFrame`, `ClassTalentFrame` e `PlayerTalentFrame`; nel dump c'è `PlayerSpellsFrame_LoadUI`), `CLASS_ICON_TCOORDS`, l'atlante `classicon-<classe>` e i nomi dei file dello sfondo (`Interface\TalentFrame\<background>-TopLeft` e le altre tre parti, se il `background` non è un atlante).

Tutto in sola lettura. Le API sono nel dump di WoW Forever (`1.60.1`, build 70170; da consultare, mai copiare, [ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)); quelle segnate **[verificare]** non vi compaiono o non sono state provate su Forever, e M18.14 le controlla.

### 3.1 Per pagina

| Pagina | Che cosa | Da dove |
|---|---|---|
| Tutte | l'icona e il nome di una classe | `C_CreatureInfo.GetClassInfo(classID)` (nome e `classFile`); l'icona dall'atlante del gioco `classicon-<classe>` **[verificare]**, altrimenti dalla texture delle classi della creazione del personaggio con le coordinate del gioco **[verificare]**; senza nessuna delle due, il badge della classe di Accord |
| Tutte | l'icona e il nome di una spec | `C_SpecializationInfo.GetSpecializationInfo(indice, false, false, nil, nil, nil, classID)` (`name`, `icon`); `GetSpecializationInfoForClassID` come ripiego; il nome di Accord (`SPEC_*`) se il client non risponde |
| *Talent trees* | la forma degli alberi, i gradi massimi, i prerequisiti | `Data/TalentShape.lua` di M15.6 ([SPEC-19 §8.4](SPEC-19-community.md#84-la-forma-degli-alberi-dal-client-altrimenti-da-una-fonte-aperta)); per le altre classi anche la configurazione di visione (§3.2) |
| *Talent trees* | lo **sfondo** di ogni albero | il `background` di `C_SpecializationInfo.GetSpecializationInfo(…, classID)` (un nome di texture), altrimenti il `uiTextureKit` dell'albero (`C_Traits.GetTreeInfo`) come atlante **[verificare]**; senza, la superficie del tema con il nome della spec in filigrana |
| *Talent trees* | l'icona, il nome e il tooltip di un talento | l'incantesimo della voce del nodo (`C_Traits.GetEntryInfo`, `C_Traits.GetDefinitionInfo`), `C_Spell.GetSpellTexture`, `C_Spell.GetSpellInfo`, `GameTooltip:SetSpellByID` con sotto "In this build: rank 3/5" (come M15.7) |
| *Talent trees* | le frecce dei prerequisiti | la posizione dagli archi del nodo (`visibleEdges`); il disegno con la texture delle frecce del gioco se il client la dà **[verificare]**, altrimenti con le linee di Accord |
| *Talent trees* | il livello e i punti del personaggio, per *Use my talents* | `UnitLevel("player")`, `C_Traits` della configurazione attiva (come M15.7) |
| *Equipment* | nome, qualità, icona, tooltip di un oggetto | `C_Item.GetItemInfo(id)`, `C_Item.GetItemIconByID(id)`; finché il client non ha l'oggetto, `C_Item.RequestLoadItemDataByID(id)` e l'evento `ITEM_DATA_LOAD_RESULT`, con una casella neutra e "Loading…" al posto del nome; il tooltip `GameTooltip:SetItemByID(id)` |
| *Equipment* | il nome di uno spazio | le stringhe globali del gioco (`HEADSLOT`, `NECKSLOT`, `SHOULDERSLOT`, `BACKSLOT`, `CHESTSLOT`, `WRISTSLOT`, `HANDSSLOT`, `WAISTSLOT`, `LEGSSLOT`, `FEETSLOT`, `FINGER0SLOT`, `FINGER1SLOT`, `TRINKET0SLOT`, `TRINKET1SLOT`, `MAINHANDSLOT`, `SECONDARYHANDSLOT`, `RANGEDSLOT`) **[verificare]**, il testo di Accord se una manca |
| *Equipment* | ciò che si indossa | `GetInventoryItemID("player", spazio)` all'accesso e a `PLAYER_EQUIPMENT_CHANGED` (§8.3) |
| *Stats* | il nome di una statistica | le stringhe globali del gioco della tabella di §9.1 **[verificare]**, il testo di Accord se una manca |

Nessun valore letto dal client entra in un record (BKT-02, BKT-03).

### 3.2 Gli alberi delle altre classi: la configurazione di visione

In M15 tutte le funzioni di `C_ClassTalents` che preparano una configurazione erano vietate ([SPEC-19 §8.6](SPEC-19-community.md#86-accord-non-applica-i-talenti)), e la forma delle altre classi veniva da `C_Traits.GetNodeInfo` con la configurazione del personaggio, che può non rispondere per un'altra classe (R29; la domanda 5 della prova di M15.8 è ancora senza risposta).

**Decisione (SPEC-10 Q116, proposta applicata): `C_ClassTalents.InitializeViewLoadout(specID, level)` è permessa, solo per disegnare.** Prepara la configurazione di **visione** del gioco, il modo in cui la finestra dei talenti mostra l'albero di un'altra classe (per esempio ispezionando un giocatore): non tocca i talenti del personaggio né le sue configurazioni salvate. Le regole:

1. Si chiama **solo** da `Data/TalentShape.lua`, solo per una classe **diversa** da quella del personaggio, solo quando la forma di quella classe non si legge già con la configurazione del personaggio, **fuori dal combattimento** e **mai** mentre la finestra dei talenti del gioco è aperta (così Accord non cambia ciò che il giocatore sta guardando); al più **una volta per classe per sessione**, con il `specID` della prima spec della classe (`TalentShape.SPEC_IDS`) e il livello 60.
2. Poi i nodi si leggono con `C_Traits.GetNodeInfo(configID, nodeID)` sulla configurazione di visione (`Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID` **[verificare]**: non è nel dump). Se non risponde, la classe passa alla tabella di [SPEC-19 §8.4](SPEC-19-community.md#84-la-forma-degli-alberi-dal-client-altrimenti-da-una-fonte-aperta) (non distribuita) o si mostra senza albero, come oggi.
3. **Restano vietate** tutte le altre funzioni di SPEC-19 §8.6, compresa `C_ClassTalents.ViewLoadout` (riempie la configurazione di visione con dei gradi: Accord disegna i gradi da sé, dal codice `ACB1`). Il client finto di `Tests/mock/88_traits.lua` registra le chiamate a `InitializeViewLoadout` e il test controlla le regole 1–3; le altre fanno fallire il test (il criterio di M18.8).
*Realizzazione (M18.8)*: `TalentShape.FromView` in `Data/TalentShape.lua`; senza la costante della configurazione di visione la chiamata non si fa; in combattimento o con la finestra dei talenti aperta non si fa e si riprova alla visita dopo; la forma letta così ha `source = "view"` e resta per la sessione; `/accord debug` conta le chiamate, le classi lette e i motivi per cui non si è chiamata. `Tests/test_builds_destination.lua` controlla le regole 1–3.

4. M18.14 controlla nel gioco che, dopo aver aperto gli alberi di tutte le classi, i talenti del personaggio, le sue configurazioni e la finestra dei talenti del gioco siano **come prima** (R46). Se non lo sono, la chiamata torna vietata e le altre classi tornano alla regola di M15.

## 4. Le build dei talenti: che cosa cambia da M15

Le build restano **record dell'insieme `builds`** di [SPEC-19 §8.1](SPEC-19-community.md#81-linsieme-builds), con gli stessi campi, lo stesso `maxBytes` (768), le stesse regole BLD-01…BLD-05 e lo stesso codice `ACB1` (§8.3 di SPEC-19). Così un client `v0.15`–`v0.18` continua a riceverle e a mostrarle nella sua pagina di Community (§12).

### 4.1 I contesti

| Contesto (`ctx`) | Chip | Nuove build | Note |
|---|---|---|---|
| `raid` | *Raid* | sì | |
| `pvp` | *PvP* | sì | |
| `level` | *Questing* | sì | il contesto di livellamento di M15, rinominato nell'interfaccia |
| `dungeon` | *Dungeons* | **no** | decisione 2 del proprietario: le build già scritte restano (il `ctx` non cambia, BLD-03, e un client `v0.18` rifiuterebbe un valore nuovo), si leggono sotto il chip *Dungeons*, che compare solo finché la classe scelta ne ha almeno una; un ufficiale le può modificare (titolo, nota, codice) o togliere, non crearne (Q112) |

L'editor (M18.9) offre solo *Raid*, *PvP* e *Questing*. `Builds:Save` rifiuta una build **nuova** con `dungeon` (`ctx`); chi riceve la accetta ancora (un client `v0.18` può scriverla), così lo stato converge. *Realizzazione (M18.9)*: il rifiuto vale solo con l'interruttore `buildkit` acceso, così con l'interruttore spento la pagina di M15 resta com'è (§2.1); il motivo è `context`.

### 4.2 Il livello di una build di Questing

Il livello **non si salva**: un campo nuovo nel record `builds` farebbe rifiutare il record a ogni client `v0.15`–`v0.18` (`Builds.ValidRecord` rifiuta i campi che non conosce). La pagina mostra come **livello** quello che serve, **punti spesi + 9** (come M15), e nell'editor l'ufficiale sceglie un livello da 10 a 60 solo per vedere *Available* mentre clicca (Q121). Raid e PvP sono sempre al livello 60, con 51 punti.

### 4.3 I limiti

Restano quelli di M15: al massimo **5** build per classe, spec e contesto e **100** per la gilda (`Builds.PER_SLOT`, `Builds.MAX`); 20 revisioni all'ora per autore (BLD-04). Con più build per la stessa spec e lo stesso contenuto, la pagina mostra un **menu delle build** (il titolo e l'autore), la più recente per prima.

## 5. La pagina *Talent trees* (M18.8, M18.9)

### 5.1 In sola lettura (M18.8)

Accanto alla lista delle classi, una card con:

- **In alto**: il titolo della build, la spec e l'autore con l'ora dell'ultima modifica; il menu delle build (§4.3) se ce n'è più di una; a destra *Copy code* (il pulsante pieno della pagina, il riquadro di copia di M15.7) e *Open a code* (pulsante di testo).
- **I tre alberi affiancati**, come la finestra del gioco: per ogni albero il nome della spec e i punti spesi nell'albero in testa, lo **sfondo** del client (§3.1) attenuato perché le caselle si leggano, e la griglia della forma (righe e colonne di SPEC-19 §8.4). Ogni talento è una casella quadrata con l'**icona del client** e in basso a destra il **grado `n/m`**: i talenti della build con il bordo e il grado in `accent`, al massimo in `ok`; gli altri attenuati (icona grigia, grado `0/m` in `text-3`). Le **frecce** dei prerequisiti vanno dal talento richiesto a quello che lo richiede, accese se la build ha entrambi. Il tooltip è quello del gioco con "In this build: rank n/m".
- **La barra dei punti**, sotto gli alberi, quattro numeri in mono come nel calcolatore: **Level** (60, o punti + 9 per *Questing*), **Available** (livello − 9), **Spent** (la somma dei gradi), **Remaining** (*Available* − *Spent*). Sotto, la nota della build e "Accord never changes your talents: you pick them in the game." (`BUILDS_NEVER_APPLIED`).
- **Senza albero** (il client non dà la forma, codice di altri alberi R28, codice che non ci sta): la card lo dice con il testo di M15 e mostra comunque nota e codice.
- **Senza build** per la scelta: lo stato vuoto di M15 ("No build for this choice…") e, per gli ufficiali, *New build*.
- **Spazio**: le caselle sono di 40 punti con 10 tra l'una e l'altra; se la card è più stretta, le caselle scendono fino a 28; nel pannello stretto della finestra Gilda, se tre alberi non stanno nemmeno così, la card mostra un albero alla volta con tre chip (le spec) sopra, e il suggerimento di *Pop out*.
- **Alberi del client** (#392): quando il client dà un solo albero per classe, lo si taglia in tre con la coppia di salti di `posX` che lascia tre alberi di **al più 4 colonne** (`TalentShape.Cuts`; una colonna vuota dentro un albero non lo spezza più), o in terzi uguali; una forma con un albero di meno di 3 talenti o più largo di 4 colonne si rifiuta e **non resta nella cache** della sessione, così una lettura dopo può dare gli alberi interi. I tre pannelli hanno **la stessa larghezza** (le colonne dell'albero più largo, `TalentTree.GameColumns`), quindi i nomi non si tagliano.
- *Realizzazione (M18.8)*: gli ufficiali hanno anche *New build* ed *Edit*, che aprono la finestra di M15.7 sulla scelta della pagina finché M18.9 non porta l'editor negli alberi. Lo sfondo del client è attenuato al 35 %; le frecce sono una linea e una punta (`arrow_down`, `chevron`, `arrow_left` dell'atlante), accese in `accent` se la build ha entrambi i talenti; il grado al massimo è in `ok`. Un albero alla volta anche fuori dalla finestra Gilda quando la card è più stretta di tre alberi a 28 punti.

### 5.2 L'editor (M18.9)

Per gli ufficiali, *New* (tonale) e *Edit* aprono gli stessi alberi in **modifica**, con titolo, nota, contenuto (*Raid*, *PvP*, *Questing*; fisso in *Edit*, BLD-03), spec e, per *Questing*, il livello (§4.2):

- **clic** aggiunge un grado, **clic destro** ne toglie uno; con *Shift* il clic va al massimo e il clic destro a zero;
- le **regole del gioco** si applicano mentre si clicca: 5 punti per riga nello stesso albero prima della riga dopo, il talento richiesto al grado massimo, al più *Available* punti; un clic che le romperebbe non fa nulla e la barra dice perché per due secondi; togliere un grado che un altro talento richiede non si può (come nel gioco);
- *Use my talents* e l'incolla di un codice `ACB1` restano, con gli avvisi di M15 e *Save anyway* quando il codice incollato rompe le regole;
- **Import from Wowhead** (§6);
- *Save*, *Cancel* con **Confirm** se ci sono modifiche, *Save over it* se un altro ufficiale ha salvato nel frattempo, nessuna apertura in combattimento (come M15.7). *Remove* con **Confirm**.
- **Come la finestra dei talenti del gioco** (proprietario, 2026-12-02, su uno screenshot del gioco): i tre pannelli si dividono **tutta la larghezza**, un terzo ciascuno, con le caselle al centro; sopra ogni pannello l'**icona della spec** con i punti dell'albero in un piccolo badge sull'angolo e il **nome** (anche nella pagina in sola lettura dei membri); in alto a destra dell'editor il contatore **Unspent talents** / *Talenti non spesi* (i punti di *Available* meno quelli spesi: 51 al 60, livello − 9 per *Questing*), che scende a ogni clic, in `ok` a zero e in `err` sotto zero. La barra dei quattro conteggi resta solo nella pagina dei membri.
- **Save solo con tutti i punti spesi** (proprietario, 2026-12-02): *Save* è spento finché restano punti (o, per *Questing*, ce ne sono troppi per il livello) e la riga di stato dice quanti (`BK_SAVE_UNSPENT`, `BK_SAVE_OVER`); vale anche per un codice incollato, *Use my talents* e l'import di Wowhead. Senza alberi dal client (solo codice e nota) non si conta e *Save* resta come prima. I membri vedono le build in sola lettura; GM e ufficiali ne creano quante vogliono per classe, spec e contenuto.
- **Altezza** (#392): le caselle scendono fino a 28 punti anche per stare nell'**altezza** visibile della pagina dell'editor (`TalentEditor.VIEW`, 494 punti: un albero di 11 righe a 40 punti ne è alto 590); quel che resta sotto (nota, codice) si raggiunge con la rotella o con la **barra di scorrimento** a destra (`Widgets.ScrollBar`).

Nessun pulsante applica, salva o carica talenti nel gioco (BKT-01).

*Realizzazione (M18.9)*: l'editor è una finestra (`UI/TalentEditor.lua`, `AzerothAccordTalentEditor`, 980 × 720) sopra la pagina, con la classe scelta nella lista a sinistra; gli alberi sono quelli della pagina (`TalentTree.New(…, { game = true, onCell })`): in modifica ogni casella ha uno strato di stato e il tooltip del gioco aggiunge "Click: add a rank. Right-click: remove one. With Shift: all of them."; in sola lettura le caselle non hanno clic. Sopra gli alberi titolo, contenuto, spec e, per *Questing*, il livello; sotto la barra dei quattro conteggi, la riga del perché (due secondi), gli avvisi di un codice incollato, la nota, il campo del codice (segue i clic) con *Use my talents* e, accanto, *Import from Wowhead*. Le regole sono in `Data/TalentCode.lua` (`CanAdd`, `CanRemove`, `Add`, `Remove`); togliere un grado si rifiuta anche quando un talento più in basso perderebbe i punti della sua riga (come nel gioco). Il livello di una build di *Questing* in *Edit* parte da punti + 9. Una build nuova prende la classe di un codice o di un link incollato; in *Edit* un codice o un link di un'altra classe si rifiuta. Dopo *Save* la pagina mostra la build salvata. La finestra di M15.7 resta solo per la pagina di M15 (interruttore spento).

## 6. Importare un link del calcolatore di Wowhead (M18.9)

Decisione 4 del proprietario: un ufficiale incolla un link del calcolatore dei talenti di Wowhead per WoW Forever e Accord ne fa una build. Esempio dato dal proprietario: `https://www.wowhead.com/forever/talent-calc/druid/vgakgd5532220115001351--550311_t0/0BACDEhFjKpRsQ2BDeAf`.

### 6.1 Che cosa se ne legge

Il formato **non è documentato** (R45): la lettura qui sotto è un'ipotesi da confermare in M18.9 con i link d'esempio di cui il proprietario controlla la build sul sito. Si legge solo il testo che l'ufficiale incolla; Accord non contatta il sito (non potrebbe) e non usa nessun dato del sito.

1. **Forma**: il testo, tolti gli spazi, deve contenere `talent-calc/<classe>/<build>`; il dominio e la parte prima di `talent-calc` non contano (Q113). `<classe>` è il nome inglese della classe in minuscolo (`warrior`, `paladin`, `hunter`, `rogue`, `priest`, `shaman`, `mage`, `warlock`, `druid`) e dà il token. Un'altra classe o nessuna: "This is not a talent calculator link".
2. **I gradi**: da `<build>` si toglie ciò che segue il primo `_` (nell'esempio `_t0`) e ciò che segue il primo `/` (nell'esempio `0BACDEhFjKpRsQ2BDeAf`, forse l'ordine dei punti); poi le lettere in testa (nell'esempio `vgakgd`). Resta `<albero 1>-<albero 2>-<albero 3>` (nell'esempio `5532220115001351`, vuoto, `550311`: 36 + 0 + 15 = 51 punti): una cifra per talento, nell'**ordine di riga e poi di colonna** dell'albero (lo stesso di [SPEC-19 §8.3](SPEC-19-community.md#83-il-codice-di-accord)), gli zeri in fondo omessi, gli alberi nell'ordine del gioco (`Data/Specs.lua`).
3. **Le parti ignorate** (le lettere in testa, `_…`, `/…`) non si usano: la finestra dice "Some parts of the link were not read: the order of the points and the settings of the site." quando ci sono.
4. **Controllo con la forma del client**: ogni cifra va sul talento della stessa posizione della forma di `TalentShape.Of(classe)`; un albero con più cifre dei suoi talenti, un grado oltre il massimo, più di 51 punti o una classe senza forma rifiutano il link con il motivo ("The link has more talents than the game's tree", "A rank is above the talent's maximum", "More than 51 points", "Your game does not give the talent trees of this class"). Le regole del gioco (righe, prerequisiti) si mostrano come avvisi, come per un codice incollato.
5. **Risultato**: un codice `ACB1` nel campo del codice dell'editor e l'albero che si aggiorna; la spec segue l'albero con più punti finché l'ufficiale non la sceglie. L'ufficiale salva come per ogni build.

### 6.2 Il link non resta

Il link **non si salva** (né nel record, né nei dati locali, né nella cronologia dell'editor), **non si mostra** dopo la lettura (il campo si svuota) e **non si apre** (BKT-04). Non entra in `/accord debug` né nei rapporti. La build salvata non dipende più dal sito: un cambio del formato rompe solo l'importazione, mai le build già scritte (R45).

### 6.3 Le prove

M18.9 chiede al proprietario almeno **due link di due classi** con i gradi che il sito mostra (talento per talento), e ne fa le fixture di `Tests/test_wowhead_link.lua`: il link importa ai gradi del sito (il criterio di M18.9); un link rovinato, di un'altra classe o di un altro gioco del sito (per esempio senza `forever`, se la forma non ci sta) dice perché. Se gli esempi mostrano che l'ordine delle cifre non è quello di riga e colonna, M18.9 corregge §6.1 con l'ordine vero e lo scrive qui. Il **codice di esportazione del gioco** non fa parte di questa milestone (SPEC-10 Q114).

*Stato (M18.9)*: la lettura di §6.1 è in `Data/WowheadLink.lua` (`Read`, `Import`) ed è ancora **l'ipotesi**: l'unico link d'esempio del proprietario (il druido qui sopra) si legge a 36/0/15 (`5532220115001351`, nulla, `550311`), ma i gradi che il sito mostra per quel link non sono ancora stati confermati e manca il link di una seconda classe. Le fixture di `Tests/test_wowhead_link.lua` hanno il link del druido e un link di guerriero scritto a mano nella stessa forma; quando il proprietario dà i gradi del sito e un secondo link, si aggiungono lì (tabella `LINKS`) e, se l'ordine non torna, si corregge §6.1 (SPEC-10 Q113). Un testo di più di 512 byte non è un link. Una query (`?…`) o un frammento (`#…`) contano come parti non lette. I messaggi sono quelli di §6.1, più "More than 51 points" con il numero.

## 7. L'insieme `buildkit` (M18.10–M18.12)

### 7.1 Un insieme, tre tipi di record

Set, priorità e guide stanno in **un solo insieme nuovo**, `buildkit`, con il suo riepilogo (§12.2): uno e non tre, perché ogni riepilogo nuovo aggiunge un campo al `BHELLO`, che è già vicino al limite (§12.2, Q117). Le build dei talenti **non** ci entrano: restano in `builds` (§4).

| Tipo | Id | Uno per | Nasce in |
|---|---|---|---|
| Set di equipaggiamento | `S:<CLASSE>:<SPEC>:<ctx>` | classe, spec e contenuto | M18.10 |
| Priorità delle statistiche | `P:<CLASSE>:<SPEC>:<ctx>` | classe, spec e contenuto | M18.11 |
| Guida | `G:<n>` (`n` l'ora della creazione in secondi, come `T:<n>` delle build) | — | M18.12 |

L'id di un set e di una priorità è **fisso** per classe, spec e contenuto: due ufficiali che scrivono insieme il set della stessa spec scrivono lo stesso record, e vince `Store.Compare` (§7.5), invece di lasciare due set. `<ctx>` è `raid`, `pvp` o `level` (mai `dungeon`, §4.1).

`id`, `author`, `rev` e `time` sono quelli di ogni record ([SPEC-02 §3](SPEC-02-network-protocol.md#3-insiemi-di-dati)): `rev` è la revisione del record, come per le pagine del manuale. Un record con campi che il tipo non ha si rifiuta (`owner`).

### 7.2 Il set di equipaggiamento

| Campo | Valori | Note |
|---|---|---|
| `title` | 0–40 byte | "Molten Core, first weeks" |
| `note` | 0–300 byte, al massimo 6 righe | |
| `g` | elenco di al massimo **17** testi `<spazio>:<oggetto>[,<alt>[,<alt>]][:<nota>]` | `<spazio>` è il numero dello spazio del gioco (1 testa, 2 collo, 3 spalle, 5 petto, 6 vita, 7 gambe, 8 piedi, 9 polsi, 10 mani, 11–12 dita, 13–14 monili, 15 schiena, 16 mano principale, 17 mano secondaria, 18 a distanza; mai 4 camicia né 19 tabard), ognuno al più una volta; `<oggetto>` e le fino a **due alternative** sono numeri di oggetto da 1 a 9 999 999; `<nota>` 0–32 byte ("Ragnaros", "Crafted: Blacksmithing"), senza a capo |
| `del` | `true` | tolto: nessun altro campo (§7.5) |

Uno spazio senza oggetto non è nell'elenco. Un oggetto due volte nello stesso spazio si rifiuta; lo stesso oggetto in due spazi (due anelli uguali) è permesso: il gioco lo dirà a chi lo indossa. Accord non controlla che l'oggetto vada in quello spazio (il client potrebbe non averlo ancora): l'editor lo controlla con `C_Item.GetItemInfoInstant` (il suo `itemEquipLoc`) quando c'è e avvisa ("This item does not go in this slot").

**Stima** (`Config.EstimateSize`): 17 spazi pieni con due alternative e la nota piena circa **1,9 KB** con titolo e nota al massimo; un set tipico (17 spazi, poche alternative, note brevi) circa 1 KB. Limite del tipo **2048 B**, misurato in M18.10.

*Realizzazione (M18.10)*: `Data/BuildKit.lua`. **Misure** (`Tests/test_buildkit.lua`): il set più pieno (17 spazi, due alternative ciascuno, note di 32 byte, titolo e nota al massimo) è **1704 B**, un set tipico (17 spazi, un'alternativa ogni quattro, una nota ogni tre) **589 B**; il limite di 2048 B resta. Le righe di `g` si scrivono nell'ordine della finestra del personaggio (§8.1), così due ufficiali che scrivono lo stesso set scrivono lo stesso testo. Un numero con zeri davanti, un segno o una nota vuota dopo `:` si rifiutano. Gli id `P:` e `G:` si rifiutano (`owner`) finché M18.11 e M18.12 non li aggiungono: l'interruttore è spento ovunque fino a M18.14, quindi nessun client ne scrive. L'editor controlla lo spazio con `C_Item.GetItemInfoInstant` (`Compat.Item.EquipLoc`, nel dump) e avvisa senza rifiutare.

### 7.3 La priorità delle statistiche

| Campo | Valori | Note |
|---|---|---|
| `note` | 0–200 byte, al massimo 4 righe | |
| `s` | elenco di **1–12** testi `<chiave>[<rel>][:<nota>]`, nell'ordine | `<chiave>` dalla tabella di §9.1, ognuna al più una volta; `<rel>` è la relazione con la statistica **dopo**: `>` (più importante), `>=` (un po' più importante) o `=` (uguale); manca solo sull'ultima; `<nota>` 0–20 byte ("up to 9%", "cap 315") |
| `del` | `true` | tolta |

Stima con 12 righe e note piene circa **900 B**; limite del tipo **1024 B**, misurato in M18.11.

*Realizzazione (M18.11)*: `Data/BuildKit.lua` (`SavePrio`, `RemovePrio`, `Prio`, `ValidPrio`). **Misure** (`Tests/test_stats.lua`): la priorità più piena (12 statistiche con note di 20 byte, la nota di 200 byte su 4 righe) è **794 B**, una tipica (5 statistiche, una nota) **237 B**; il limite di 1024 B resta. Chi riceve accetta una chiave che non conosce se è fatta di 1–12 maiuscole o cifre e comincia con una lettera (`MASTERY`): la mostra com'è; chi scrive usa solo le 24 chiavi di §9.1 (`stat`). La relazione si scrive `>`, `>=` o `=`; ogni riga tranne l'ultima ne ha una, l'ultima no (`SavePrio` toglie quella dell'ultima riga); una chiave due volte, una nota vuota dopo `:` o una relazione diversa si rifiutano (`owner`). Una priorità tolta resta un record `del` come un set (BKT-12). I motivi dell'editor sono quelli dei set più `stat`, `twice`, `relation`, `statnote` e `many`.

### 7.4 La guida

| Campo | Valori | Note |
|---|---|---|
| `cls` | il token della classe | fisso dopo la creazione (`locked`) |
| `spec` | la chiave di una spec della classe, o `ALL` | |
| `ctx` | `raid` \| `pvp` \| `level` \| `all` | `all` per una guida di classe che vale per ogni contenuto |
| `title` | 1–40 byte | |
| `body` | 0–**3000** byte | il formato del manuale ([SPEC-15 §4](SPEC-15-guild-handbook-loot.md#4-il-formato-del-testo-m113)): intestazioni `#` e `##`, paragrafi, elenchi; **senza collegamenti** (§10.1) |
| `order` | intero 1–99 | la posizione nell'elenco della classe; a parità, il titolo |
| `created` | ora | fisso |
| `del` | `true` | tolta |

Stima con il corpo pieno circa **3,3 KB**. `maxBytes` dell'insieme è quindi **4096** (il tipo più grande); `BuildKit.Owner` controlla il limite di ogni tipo.

*Realizzazione (M18.12)*: `Data/BuildKit.lua` (`SaveGuide`, `RemoveGuide`, `Guide`, `Guides`, `CheckGuide`, `ValidGuide`, `HasAddress`). **Misure** (`Tests/test_guides.lua`): la guida più piena (titolo di 40 byte, corpo di 3000 byte) è **3244 B**, dentro i 4096 B dell'insieme (`BuildKit.GUIDE_BYTES`). L'id è `G:<n>` con `n` l'ora della creazione; due guide nello stesso secondo prendono il numero dopo (come le build di M15), `created` resta l'ora vera. Titolo e corpo passano `HandbookText.Clean` al salvataggio (un link di un oggetto incollato diventa `[nome]`); chi riceve vuole un titolo e un corpo già puliti (`Handbook.IsClean` e uguali a `Clean`), senza indirizzi (§10.1), `order` intero 1–99, `created` non dopo `time`; un record tolto non ha altri campi. `spec` è `ALL` per tutte le spec, `ctx` è `all` per tutti i contenuti.

### 7.5 Limiti, autorità e conflitti (BKT-09…BKT-14)

| Limite | Valore | Costante |
|---|---|---|
| Set | uno per classe, spec e contenuto: al più **81** (9 × 3 × 3) | dall'id |
| Priorità | una per classe, spec e contenuto: al più **81** | dall'id |
| Guide vive | al più **40** per la gilda e **8** per classe | `BuildKit.GUIDES_MAX`, `BuildKit.GUIDES_PER_CLASS` |
| Tutti i corpi delle guide | **48 000** byte | `BuildKit.GUIDES_TOTAL` |
| Revisioni per autore | **30** all'ora, come il manuale | `BuildKit.WRITES_PER_HOUR` |

- **BKT-09 Scrivono gli ufficiali.** Il Guild Master e gli ufficiali (`BuildKit.WRITERS = "officers"`, come `Builds.WRITERS`), con NET-12 e `authorAny`: ogni ufficiale modifica qualsiasi record, che resta valido se l'autore perde il grado. Un membro non scrive: `authority`, anche contro un client falsificato (il criterio di M18.12, "a member cannot write one").
- **BKT-10 Forma.** Gli id, i campi e i limiti di §7.2–§7.4; la classe tra i token noti e la spec tra le sue (o `ALL`); i testi passano la pulizia di SPEC-15 §4.4; una guida con un indirizzo si rifiuta (§10.1); altrimenti `owner`.
- **BKT-11 Passaggi.** `cls`, `ctx` e `created` di una guida non cambiano (`locked`); una spec si può cambiare (da una spec a `ALL`). Set e priorità hanno classe, spec e contenuto nell'id.
- **BKT-12 Togliere.** `del = true` si accetta come ogni revisione. Un set o una priorità tolti restano per sempre come record piccolo (circa 60 B; al più 162), così non tornano da un client offline; si riscrivono con una `rev` più alta, cioè solo di proposito. Una guida tolta resta **30 giorni**, poi si dimentica (come una build tolta).
- **BKT-13 Conflitti.** Vince `Store.Compare` (la `rev` più alta, poi il `time`, poi l'autore). L'editor ricorda la `rev` da cui è partito: se al salvataggio il record è cambiato, dice "Changed by <nome> while you were editing" e chiede *Save over it* (come le build di M15 e il manuale, [SPEC-15 §3.5](SPEC-15-guild-handbook-loot.md#35-revisioni-e-conflitti)). Le revisioni passate non viaggiano e non si tengono.
- **BKT-14 Oltre i limiti.** `BuildKit:Save` rifiuta prima (`limit`, `size`, `rate`) e l'editor lo dice. Chi riceve una guida oltre `GUIDES_MAX`, `GUIDES_PER_CLASS` o `GUIDES_TOTAL` la tiene (lo stato deve convergere) ma la pagina mostra le prime per `order` e lo dice agli ufficiali, come il manuale (§3.2 di SPEC-15).

*Realizzazione (M18.12)*: BKT-11 è `BuildKit.Transition` (la `transition` dell'insieme in `Net/Store.lua`): per una guida, classe, contenuto e `created` fissi (`locked`), e una guida tolta non si riapre nemmeno con una `rev` più alta (`locked`; una revisione più vecchia resta solo `older`). BKT-12 è `BuildKit.Expired` (la `expires` dell'insieme): una guida tolta si dimentica dopo 30 giorni (`GUIDE_KEEP_REMOVED`) e una rimozione più vecchia non si prende (`expired`); set e priorità tolti restano (`keepDeleted`). BKT-14: le guide vive si ordinano per `order`, titolo e id, e si contano in quest'ordine; quella che supera 40 nella gilda, 8 nella sua classe o i 48 000 byte di tutti i corpi resta nel client (lo stato converge, nessun rifiuto) ma non si mostra; gli ufficiali leggono sotto l'elenco quante sono ("%d guides are over the guild's limits and are not shown"). `SaveGuide` rifiuta prima con `limit` (40 o 8) o `total`.

### 7.6 Consegna: come il manuale

Il caso peggiore dell'insieme è grande: 81 set da 2 KB, 81 priorità da 1 KB e 48 KB di guide sono circa **290 KB** di record (circa 150 KB sul filo, compressi), contro i 68 KB delle 100 build misurati in M15.6. Mandati in whisper a ogni client nuovo, come le build, supererebbero i tetti del primo scambio di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10). Quindi `buildkit` si consegna **dall'inizio come il manuale** ([SPEC-15 §3.6](SPEC-15-guild-handbook-loot.md#36-sincronizzazione)):

- **mai in whisper a ciascuno**: chi è indietro chiede con un `REQ` con `s = "buildkit"`, la chiave dell'autore e `g = 1`, dopo 5–20 s casuali e non prima di **10 minuti** dall'accesso (`HB_REQ_AFTER`); la risposta va su `GUILD`, una volta per tutti quelli che aspettano lo stesso autore; chi risponde ignora per 60 s un'altra richiesta dello stesso autore;
- un `REC` porta un record se supera 1 KB, altrimenti più record fino a 2,5 KB, compresso, in `BULK`;
- le pagine chiedono su misura (`Sync:RequestSet("buildkit", autore)`, risposta in whisper solo a chi chiede) un record che il riepilogo dice esistere ma che il client non ha ancora, quando il giocatore lo apre.

M18.10 misura il primo scambio nel simulatore (§12.3); se i numeri dicessero che il whisper basta, si resta comunque su `GUILD` (meno traffico per la gilda).

*Realizzazione (M18.10)*: in `Net/Sync.lua` il riepilogo è una voce di `Sync.OWN` con `asked = true` (`bk`, `bkb`, `[`): si scambia come gli altri di `Sync.OWN` ma i suoi record non si spingono mai; chi è indietro chiede con `REQ { s = "buildkit", g = 1 }` dopo `HB_REQ_DELAY` e non prima di `HB_REQ_AFTER` dall'avvio, e chi può consegnare (l'account dell'autore o un ufficiale) risponde su `GUILD` una volta al minuto per autore (`HB_SERVED`), con il codice del manuale reso generale. Una modifica locale parte su `GUILD` dopo il lotto, come ogni altra. `/accord debug` conta le richieste e le risposte (*builds kit*). La richiesta su misura di una pagina (`Sync:RequestSet`) non serve ancora: la pagina mostra ciò che il riepilogo ha portato.

### 7.7 Le guide: su richiesta, quando si apre la pagina (M18.12, SPEC-10 Q123)

Misurate in M18.12, le guide consegnate come il resto (§7.6) portano l'uso tipico (27 set, 27 priorità, 15 guide di circa 1,8 KB) **oltre i tetti** del primo scambio di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10): 77 B/min di messaggi del kit per client, media 627 B/min (tetto 600), client più carico 4245 B/min (tetto 2560); con 5 minuti tra due risposte dello stesso autore ancora 603 e 3478. Le guide sono circa 27 dei 49 KB che ogni ondata di arrivi riceve. Quindi, in attesa della risposta del proprietario (SPEC-10 Q123):

- le guide **non stanno in nessun riepilogo** (`place` di `Net/Sync.lua` le salta): il `bk` riassume solo set e priorità, che restano nelle ondate su `GUILD` di §7.6;
- quando il giocatore apre *Guides*, o vi sceglie un'altra classe, il client chiede **le guide di quella classe** (`Sync:RequestGuides(cls)`) con `REQ { s = "buildkit", gc = classe, gd }` in **WHISPER** a **un** ufficiale online scelto a caso (mai sé stesso); `gd` elenca le guide della classe che tiene come `"<n>:<rev>"` (al più 120); l'ufficiale risponde in WHISPER, **solo a chi chiede**, con le guide della classe che il richiedente non ha o ha più vecchie, e le rimozioni di quelle che ha elencato; se in 10 secondi non arriva nulla (l'ufficiale non le ha, o non ha niente di nuovo) si chiede al successivo, al più cinque; un ufficiale risponde al più a 3 richieste per mittente ogni 5 minuti; il client non richiede la stessa classe prima di 5 minuti (`GUIDES_COOLDOWN`), salvo di proposito. Chiedere una classe sola, e non tutte, è ciò che tiene il costo basso: una guida costa circa 1 KB sul filo per ogni lettore (misure in §12.3);
- mentre la risposta arriva la pagina mostra la copia già tenuta e, sotto l'elenco, "Asking an officer for the latest guides…" (al più 10 secondi); senza ufficiali online, "No officer is online: these are the guides received before.";
- una guida salvata parte comunque **una volta su `GUILD`** dopo il lotto, come ogni modifica locale: chi è online la riceve subito;
- la conseguenza: un giocatore che non apre mai *Guides* non le riceve; chi la apre vede le guide di una classe dopo pochi secondi la prima volta; un ufficiale riceve le guide degli altri ufficiali quando è online al salvataggio o quando apre la pagina, quindi l'ufficiale chiesto può averne solo una parte (il tentativo successivo, a caso, può trovarne un altro).

L'alternativa che il proprietario può scegliere è tenere le guide nelle ondate di §7.6 e **alzare i tetti** del primo scambio di questo insieme, come in Q122.

## 8. La pagina *Equipment* (M18.10)

### 8.1 Che cosa mostra

Accanto alla lista delle classi, una card con il titolo e la nota del set, l'autore e l'ora, e gli spazi in **due colonne come la finestra del personaggio**: a sinistra testa, collo, spalle, schiena, petto, polsi; a destra mani, vita, gambe, piedi, due dita, due monili; sotto, mano principale, mano secondaria, a distanza. Ogni spazio è una riga alta 44:

- l'**icona** del client (36 punti, con il bordo nel colore della qualità), il **nome** nel colore della qualità, sotto il nome dello spazio (§3.1) e la nota dell'ufficiale in `text-2`;
- le **alternative** come due icone piccole (24) a destra, con il loro tooltip;
- il segno **"you have it"** (§8.3): `check_circle` pieno in `ok` sull'icona, e nel tooltip dove ("Equipped", "In your bags", "In your bank", "In your mail", "On <personaggio>"); un'alternativa posseduta ha il segno piccolo;
- il **tooltip del gioco** (`GameTooltip:SetItemByID`) passando sulla riga; *Shift+clic* mette il link dell'oggetto nella chat aperta (il link lo fa il gioco dall'ID: Accord non lo salva).

Uno spazio vuoto mostra la casella del gioco vuota e "—". In alto, **"You have 9 of 17"** (gli spazi con l'oggetto principale o un'alternativa posseduti). Senza set per la scelta: "No gear set for this choice yet." e, per gli ufficiali, *New gear set*.

*Realizzazione (M18.10)*: `UI/Gear.lua` (`ns.GearView`). "You have 9 of 17" conta sugli spazi **scritti** nel set ("Ne hai 2 su 4" per un set di quattro spazi). Il bordo della casella è nel colore della qualità del gioco (`ITEM_QUALITY_COLORS`, che non cambia con il tema); finché il client non ha l'oggetto il bordo è `border-subtle` e il nome "Loading…" in `text-3`, e `GET_ITEM_INFO_RECEIVED` ridisegna la pagina. La nota dell'ufficiale sta accanto al nome dello spazio ("Collo · Onyxia"). Il segno "you have it" è `check_circle` in `ok` (l'atlante non ha `check_circle` pieno); un oggetto che ha solo un altro personaggio dell'account ha `switch_account` in `text-3`, così i due si distinguono per la forma e non solo per il colore. Le piccole icone delle alternative (24 punti) rispondono su 32 punti, l'area minima di §9.5 di ui-style. Sotto una card larga 520 punti gli spazi vanno in una colonna. La pagina non ha un pulsante pieno: gli ufficiali hanno *Edit* (contornato) o *New gear set* (tonale); l'azione principale è *Save* dell'editor. Sotto gli spazi: "Shift+click an item to put its link in the chat. Accord never equips an item: you change your gear in the game.".

### 8.2 L'editor (ufficiali)

*New gear set* / *Edit* apre lo stesso schema in modifica: in ogni spazio un campo dove l'ufficiale mette un oggetto con **Shift+clic sul suo link** (borse, chat, bottino, finestra del personaggio: il gancio di `HandleModifiedItemClick` / `ChatEdit_InsertLink` **[verificare]**, attivo solo mentre un campo dell'editor ha il fuoco; si tiene solo il numero letto da `item:(%d+)`) oppure scrivendo il **numero**; due campi per le alternative e la nota di 32 byte. *Clear* svuota uno spazio. Titolo, nota, *Save*, *Cancel*, *Remove*, i conflitti di BKT-13. Classe, spec e contenuto sono quelli scelti nella pagina.

*Realizzazione (M18.10)*: una finestra (`AzerothAccordGearEditor`, 820 × 720, `ns.GearEditor`) con titolo e nota in alto e una riga di 40 punti per spazio, nell'ordine della pagina: il nome dello spazio, il segno di avviso, l'oggetto, due alternative, la nota e *Clear* (pulsante icona). Il gancio è `hooksecurefunc("ChatEdit_InsertLink", …)`, messo alla prima apertura; un link incollato in un campo diventa il suo numero quando il campo perde il fuoco. Un'alternativa senza oggetto o un campo che non è un numero dice "A field does not hold an item number…". *Save over it* salva sopra la revisione arrivata nel frattempo; *Cancel* e *Remove* chiedono *Confirm*; nessuna apertura in combattimento; con il ruolo perso la finestra si chiude.

### 8.3 "You have it": solo su questo computer

Si calcola con `Inventory:Count(item, { alts = true, mail = true })` di M13.4 (borse, banca, posta del personaggio, la banca dell'account e gli alt dello stesso reame e fazione) più la **parte indossata** (Q120):

- M18.10 aggiunge all'inventario di ogni personaggio `worn = { [spazio] = oggetto }` e `wornAt`, letti con `GetInventoryItemID` all'accesso e a `PLAYER_EQUIPMENT_CHANGED` (dopo 2 s, raccolti), solo ID; locale come il resto dell'inventario (in M19.3 si sposta con esso nel file personale, [SPEC-23 §3.1](SPEC-23-personal.md#31-il-file-azerothaccordpersonaldb));
- il personaggio connesso conta come **"you have it"**; un altro personaggio dell'account come **"On <nome>"** (nel tooltip, il segno attenuato), perché un oggetto legato non passa da un personaggio all'altro;
- l'età della lettura (borse, banca, posta) è nel tooltip quando supera un giorno, come in M19.

Nulla di questo entra in un record, in un riepilogo o in un messaggio (BKT-07); `/accord debug` dice solo quanti oggetti dei set sono stati controllati.

*Realizzazione (M18.10)*: `Data/Inventory.lua` legge `worn` con `Compat.Container.Worn()` (`GetInventoryItemID("player", 1–19)`) all'accesso e `Inventory.WORN_DELAY` (2 s) dopo il primo `PLAYER_EQUIPMENT_CHANGED`, mai in combattimento (aspetta `PLAYER_REGEN_ENABLED`); dipende, come il resto dell'inventario, dall'interruttore `econ`. `Inventory:Count` dà `worn` (il personaggio connesso) e `wornBy` (gli altri personaggi), **mai** dentro `owned`: un oggetto indossato non è un materiale della lista della spesa. `BuildKit:Have(item)` dà dove lo ha il personaggio connesso (indossato, borse, banca, posta, banca dell'account), l'età della lettura oltre un giorno e i nomi degli altri personaggi che lo hanno (il nome senza reame, nel tooltip "Ce l'ha un altro personaggio: …").

## 9. La pagina *Stats* (M18.11)

### 9.1 Le chiavi delle statistiche

Un elenco **fisso** di chiavi (Q119), con il nome dal client (le stringhe globali dei tooltip degli oggetti e della finestra del personaggio **[verificare]**, il testo di Accord se manca):

| Chiave | Statistica | Chiave | Statistica |
|---|---|---|---|
| `STR` | Forza | `SP` | Potere degli incantesimi (danno) |
| `AGI` | Agilità | `HEAL` | Potere di guarigione |
| `STA` | Tempra | `SCRIT` | Critico degli incantesimi |
| `INT` | Intelletto | `SHIT` | Colpire degli incantesimi |
| `SPI` | Spirito | `MP5` | Mana ogni 5 secondi |
| `AP` | Potere d'attacco | `ARMOR` | Armatura |
| `RAP` | Potere d'attacco a distanza | `DEF` | Difesa |
| `CRIT` | Critico | `DODGE` | Schivata |
| `HIT` | Colpire | `PARRY` | Parata |
| `HASTE` | Celerità | `BLOCK` | Blocco |
| `WSKILL` | Abilità con l'arma | `BLOCKV` | Valore di blocco |
| `DPS` | Danno al secondo dell'arma | `RES` | Resistenze |

Una chiave che il client che riceve non conosce (aggiunta in una versione dopo) si mostra con la chiave stessa, non rifiuta il record: l'elenco può crescere senza rompere i client vecchi.

*Realizzazione (M18.11)*: `BuildKit.STAT_GLOBALS` dà per ogni chiave le stringhe globali del gioco da provare in ordine (per esempio `SPELL_STAT1_NAME`, poi `ITEM_MOD_STRENGTH_SHORT` per `STR`); vale la prima che il client ha, purché sia un nome semplice (al più 40 byte, senza `%` né `|`: una stringa di formato del gioco come "%d Armor" non è un nome). **[verificare]**: nessuna di queste stringhe è nel dump, che elenca solo funzioni; M18.14 controlla i nomi nel gioco. Se il client non ne ha nessuna vale la parola di Accord (`BK_STAT_<chiave>`, in `enUS.lua` e `itIT.lua`).

### 9.2 La pagina

Una card con la nota e la priorità come **una riga per statistica**: il numero d'ordine, il nome, la nota in `text-2`, e tra una riga e l'altra la relazione in grande (`>`, `≥`, `=`); le statistiche uguali (`=`) stanno sulla stessa fascia. Gli ufficiali hanno *Edit*: le righe con *Move up*, *Move down*, *Remove*, il menu della relazione e la nota; *Add stat* da un menu delle chiavi non ancora usate; *Save*, i conflitti di BKT-13. Senza priorità: "No stat priority for this choice yet.".

*Realizzazione (M18.11)*: `UI/Stats.lua` (`ns.StatsView`, `ns.StatsEditor`). La card ha il titolo "Stat priority" e sotto spec, contenuto, autore e giorno; righe alte 40 con il rango in `accent`, il nome (in `text-2` se la chiave è sconosciuta) e la nota. Le statistiche legate da `=` hanno la stessa fascia (`surface-2`) e lo **stesso rango**; dentro la fascia, tra due righe, "=" con "as important as the next"; tra due fasce il simbolo grande (`>` o `≥` in `accent`) con le parole ("more important than the next", "a little more important than the next"): la relazione non si dice mai solo con il simbolo o con il colore. Nessun pulsante pieno nella pagina: *Edit* (contornato) o *New stat priority* (tonale). L'editor è una finestra (`AzerothAccordStatsEditor`, 680 × 720): la nota (200 byte), poi una riga per statistica con il rango, il nome, il menu della relazione (niente sull'ultima riga), la nota di 20 byte e i pulsanti icona *Move up*, *Move down*, *Remove* (con il tooltip; spostare scambia statistica e nota, le relazioni restano al loro posto); sotto, *Add stat* finché le righe sono meno di 12 (la riga prima di una nuova prende `>`). *Save* è l'unico pulsante pieno; *Save over it*, *Cancel* e *Remove* chiedono *Confirm*; nessuna apertura in combattimento; con il ruolo perso la finestra si chiude.

## 10. La pagina *Guides* (M18.12)

### 10.1 Il testo, senza collegamenti

Il formato del manuale ([SPEC-15 §4](SPEC-15-guild-handbook-loot.md#4-il-formato-del-testo-m113)): `#` e `##`, paragrafi, elenchi puntati e numerati, la pulizia di §4.4 (nessun `|`, nessun codice del gioco: un link di un oggetto incollato diventa il suo nome tra parentesi quadre). **Senza collegamenti** (decisione 3):

- `[[…]]` resta testo (nessuna pagina si apre da una guida);
- un **indirizzo web** non si salva: il testo che contiene `://`, `www.` o una parola della forma `nome.dominio/…` o `nome.com`, `.net`, `.org`, `.gg`, `.io`, `.eu` (Q118) fa dire all'editor "Guides cannot contain web addresses" e *Save* resta spento finché c'è; chi riceve rifiuta la guida (`owner`, BKT-10). Il criterio di M18.12 è "a link pasted in the text is refused".

### 10.2 La pagina

A sinistra, accanto alla lista delle classi, l'**elenco delle guide** della classe, filtrato dai chip (la spec scelta più quelle per *All specs*; il contenuto scelto più quelle per tutti), ordinato per `order` e titolo, con la spec e il contenuto sotto il titolo. A destra il **lettore** del manuale (`SimpleHTML` per blocco, [SPEC-15 §4.2](SPEC-15-guild-handbook-loot.md#42-come-si-mostra)) con il titolo, l'autore e l'ora. Gli ufficiali hanno *New guide*, *Edit* e *Remove*: l'editor del manuale (titolo, spec, contenuto, ordine, il corpo con il contatore dei byte, *Preview*), i conflitti di BKT-13. Senza guide: "No guides for this class yet.".

*Realizzazione (M18.12)*: `UI/Guides.lua` (`ns.GuidesView`, `ns.GuideEditor`). **Indirizzi** (Q118, `BuildKit.HasAddress`, senza maiuscole): `://`, `www.`, una parola seguita da `.`, una lettera e `/` (`nome.dominio/…`), o una parola che finisce in `.com`, `.net`, `.org`, `.gg`, `.io`, `.eu`; "e.g.", "3.5", "1.5/2", "[[loot]]" restano testo. Il **chip** *All specs* (`BuildsShell.Chrome(f, { allSpecs = true })`, solo nelle *Guides*) è una scelta a parte (`pick.all`): le altre pagine continuano a mostrare la spec scelta. L'**elenco** è una card larga 240 punti (al più il 40% della pagina) con righe alte 48 (titolo; sotto spec e contenuto in `text-2`); la guida scelta ha il fondo `secondary-container` e il titolo nel suo colore, e il lettore ne ripete il titolo. Sotto i 560 punti l'elenco va sopra il lettore, alto 168. Il **lettore** fa un `SimpleHTML` per blocco con il testo dello scrittore sfuggito (`GuidesView.BlockHTML`): niente si clicca, `[[…]]` resta com'è. Gli ufficiali hanno *New guide* (tonale) sopra l'elenco, *Edit* e *Remove* (contornati; *Remove* chiede *Confirm*) accanto al titolo; nessun pulsante pieno nella pagina. L'**editor** è una finestra (`AzerothAccordGuideEditor`, 720 × 740): titolo, spec (o *All specs*), contenuto (o *All content*; spento per una guida salvata, BKT-11), ordine 1–99, la riga del formato ("# heading, ## smaller heading, - list, 1. numbered list. No web addresses."), il corpo senza limite di lettere (un testo incollato più lungo si vede intero e non si salva, come il manuale), i conteggi "1,234 / 3,000 bytes" e "All guides: … / 48,000 bytes" (in `err` oltre il limite), *Preview* (tonale), *Remove*, *Cancel* e *Save* (l'unico pieno). *Save* è spento finché c'è un motivo, e il motivo è scritto sotto il testo (per un indirizzo: "Guides cannot contain web addresses."): non lo dice solo il pulsante spento. *Save over it*, *Cancel* e *Remove* chiedono *Confirm*; nessuna apertura in combattimento; con il ruolo perso la finestra si chiude.

## 11. La pagina *Builds* (M18.13)

Per la classe e il contenuto scelti, **una card per spec** (tre, affiancate; una sotto l'altra nel pannello stretto): l'icona e il nome della spec, la **build** (titolo e punti `21/30/0`; più build: la più recente e "+2"), il **set** ("You have 9 of 17", o "No gear set"), le **prime tre statistiche** con le relazioni, e i titoli delle **guide**. Ogni parte apre la sua pagina con la stessa scelta (il criterio di M18.13). La spec del personaggio è la prima.

Il resto di M18.13: l'avviso `builds.new` di M15 si allarga a un set, una priorità o una guida nuovi o cambiati per la classe del giocatore, scritti da un altro negli ultimi 7 giorni (uno per record, "New gear set for Fury: Molten Core"); *What I share* (§13); la demo e `/accord debug` (§13); la pagina del manuale **Guild-Builds** e la sua gemella italiana riscritte per la destinazione, con le anteprime.

*Realizzazione (M18.13)*: `UI/BuildsOverview.lua` (`ns.OverviewView`), vista `build`, la prima della destinazione (`start = "build"` nella barra; `/accord builds` e gli id vecchi aprono ancora *Talent trees*). Sopra le card solo i chip del contenuto: ogni spec ha la sua card, quindi niente chip delle spec. Le card stanno affiancate finché ciascuna è larga almeno 232 punti, altrimenti una sotto l'altra in uno scorrimento. Ogni card: l'icona della spec dal client (l'icona `build` di Accord se il client non la dà), il nome e, per la spec del personaggio, *Your spec*; poi quattro righe di 48 punti (pulsanti con lo strato di hover e pressione, l'icona e il nome della pagina scritti, la freccia `chevron_right`, il tooltip "Open <pagina> for this spec."): *Talent trees* "21/30/0 · titolo" (i punti prima, così restano visibili quando il titolo si taglia) e "+n"; *Equipment* "You have 9 of 17" (`BuildKit:HaveCount`); *Stats* le prime tre con il simbolo della relazione e "+n"; *Guides* i primi due titoli che questo client ha (arrivano su richiesta, §7.7) e "+n". Una parte vuota lo dice a parole in `text-3` ("No build", "No gear set", "No stat priority", "No guides yet"). Un clic fa `BuildsShell:SetAll(classe, contenuto, spec)` e apre la pagina. **Avvisi**: invece di allargare il modulo `builds` di M15 (che resta uguale, per le build nuove), un modulo a sé, `buildkit` (*Builds pages*), con un solo tipo `changed` e il predefinito `account.settings.notify.buildkit = { chat = true, toast = true }`: un set, una priorità o una guida della classe del personaggio, e una build dei talenti di quella classe **cambiata** (revisione > 1, `edited > created`), scritti da un altro negli ultimi 7 giorni; il libro tiene la revisione annunciata, quindi una revisione nuova è di nuovo un avviso. Le guide contano solo quando il client le ha (arrivano su `GUILD` al salvataggio o su richiesta). Si leggono dallo Store dopo `BUILDKIT_CHANGED`/`BUILDS_CHANGED` (un secondo di raccolta), in `Data/BuildKit.lua`: arrivano con la finestra chiusa. Il clic su un avviso sceglie classe, contenuto e spec del record e apre la sua pagina (la guida o la build scelta). Mai nella demo.

### 11.1 La ricerca (#421)

Le cinque pagine hanno la casella di ricerca della barra (decisione del proprietario, 2026-12-02): una sola ricerca, che resta quando si cambia pagina. Trova per classe, spec, contenuto, autore, titolo, talento (incantesimo), oggetto dell'equipaggiamento, statistica e titolo di guida; ogni parola scritta deve esserci. L'indice (`BuildsShell.Index`) è per classe, spec e contenuto, fatto una volta e rifatto solo quando cambiano le build (`BUILDS_CHANGED`, `BUILDKIT_CHANGED`, `GUILD_CHANGED`), non a ogni tasto; i nomi che il client non ha ancora caricato si richiedono dopo 5 secondi. Il menu delle classi elenca solo quelle con un risultato (con il numero), le righe delle spec solo quelle che corrispondono, le schede della pagina *Builds* dicono **perché** ("Talento: X", "Oggetto: Y", "Autore: A"), una riga sopra la pagina dice quando non c'è nulla.

## 12. Compatibilità e traffico

### 12.1 Con M15 e con i client `v0.18`

| Che cosa | Un client `v0.15`–`v0.18` | Un client con `buildkit` |
|---|---|---|
| Le build dei talenti (`builds`, `bd`) | le riceve, le mostra nella sua pagina di Community, le scrive | le stesse, nella pagina *Talent trees*; non ne crea con `dungeon` |
| Una build `dungeon` scritta da un client vecchio | — | la accetta e la mostra sotto *Dungeons* |
| L'insieme `buildkit` e il riepilogo `bk` | non li conosce: ignora i campi `bk`/`bkb` e i `REC` di `buildkit` (insieme sconosciuto), senza contarli contro l'autore; i suoi riepiloghi restano **uguali** a quelli di un client nuovo | li sincronizza (§7.6) |
| L'interruttore della gilda `builds` | spegne le build | spegne tutta la destinazione (§2.1) |

Il criterio di uscita lo controlla: un `v0.18.0` finto nel simulatore riceve le build e nient'altro, e i suoi riepiloghi non cambiano (M18.10).

### 12.2 Il riepilogo `bk`

Un insieme che un client già rilasciato non conosce non entra mai in un tipo di riepilogo esistente ([SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione), COM-07), quindi `buildkit` ha il **suo**:

| Insieme | `summary` in `Net/Store.lua` | Campo in `HELLO` e `DIGEST` | Campo in `BHELLO` | Chiave dell'autore (proposta) | Nasce in |
|---|---|---|---|---|---|
| `buildkit` | `"buildkit"` | `bk` | `bkb` (1 blocco) | `"[" .. GUID` | M18.10 |

Come gli altri di `Sync.OWN`: il campo si manda **anche vuoto** se il client è nell'insieme (interruttore acceso e `builds` acceso dalla gilda), mai altrimenti. Gli autori sono pochi (gli ufficiali), quindi **un blocco**. Il carattere `[` è tra quelli non usati (oggi `+ # % $ & ~ ^ = ! * ? @ < > /` sono presi); M18.10 lo conferma.

**Il `BHELLO`.** Con tutti i riepiloghi il `BHELLO` di 1000 autori misurava **637 B** sul limite di **640 B** (M16.2, [SPEC-20 §11.2](SPEC-20-guild-quests.md#112-il-riepilogo-qs)); con gli addon fissati (`pnb`, [ADR 0033](../adr/0033-pinned-addons-one-officer-record-requests-by-hand.md)) il limite è salito a **660 B** e il `BHELLO` misura circa **650 B** ([SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi)); `bkb` aggiunge da 7 a 12 B, e si supera. Q75 (i blocchi vuoti non mandati) non abbassa il caso peggiore. Proposta (Q117, applicata): il limite passa a **720 B**, sempre tre pezzi di AceComm (3 × 255 B), come Q75 e Q82 avevano già previsto; nessun riepilogo esistente cambia forma. M18.10 misura e scrive il numero qui e in [SPEC-11 §6.5](SPEC-11-data-trust.md#65-la-prova-dei-1000-accessi).

*Misura (M18.10)*: il `BHELLO` di 1000 autori con tutti i riepiloghi, `rs` e 10 autori in ogni riepilogo di `Sync.OWN` misura **661 B** con `bkb` e **649 B** senza: 12 B in più, 1 B oltre i 660 B di prima, dentro i **720 B**. I test che misuravano il `BHELLO` con tutti i riepiloghi di `Sync.OWN` (`test_community`, `test_legacy`, `test_bingo`, `test_quiz`, `test_questlog`) controllano ora i 720 B; il carattere `[` era libero.

### 12.3 Stima e misure

Per la gilda di 50 client di [SPEC-02 §4](SPEC-02-network-protocol.md#4-sincronizzazione):

| Parte | Dove viaggia | Stima |
|---|---|---|
| Classe, contenuto e spec scelti, "you have it", la parte indossata, il link di Wowhead | da nessuna parte | 0 |
| `builds` | come in M15 | invariato |
| `buildkit`, gilda allineata | `GUILD`, un `REC` per salvataggio | una decina di salvataggi alla settimana da 0,3 a 3 KB: meno di **1 B/min** per client |
| `buildkit`, primo scambio | `GUILD`, una risposta per ondata di richieste (§7.6) | un uso tipico (27 set, 27 priorità, 15 guide) circa 80 KB di record, circa 50 KB sul filo, **una volta per tutta la gilda** più una copia per ondata di arrivi; nei 45 minuti dello scenario di SPEC-02 §4 circa **20 B/min** per client in media; il caso peggiore circa 150 KB sul filo, circa **60 B/min** |
| Riepilogo `bk` | `HELLO`, `DIGEST`, `BHELLO` | 11 B per ufficiale con record nel `HELLO`; circa 7 B nel `BHELLO` |

**Misure di M18.10–M18.12** (`Tests/test_buildkit.lua`, lo scenario di M10.8 del simulatore: 50 client, 45 minuti, accessi e uscite): un ufficiale scrive l'uso tipico e poi il caso peggiore mentre metà gilda è offline; si misurano la media per client, il client più carico (l'ufficiale che risponde) e il `BHELLO` di 1000 autori. Limiti: quelli di [SPEC-09 §7](SPEC-09-quality-release.md#7-budget-di-traffico-condiviso-m10) (450 B/min di media a gilda in movimento, 2 KB/min il più carico; per il primo scambio i tetti accettati con SPEC-10 Q26 e Q39). Il test controlla anche che un client senza `buildkit` (o un `v0.18.0` finto) non riceva né mandi nulla dell'insieme oltre ai `REC` su `GUILD`, che ignora. I numeri misurati sostituiscono le stime qui.

*Misure di M18.10* (`Tests/test_buildkit.lua`, lo scenario di SPEC-15 §3.7: 50 client, 45 minuti, metà gilda mai entrata, le mappe della disponibilità; i set scritti da un ufficiale nei giorni prima, quindi arrivano solo su richiesta; gli ingressi e le uscite con un generatore proprio, perché quello del simulatore estrae anche la latenza e un messaggio in più cambierebbe chi entra ed esce): senza il kit la media è **549 B/min** e il client più carico **2046 B/min**. Con l'**uso tipico** (27 set, uno per spec in *Raid*, circa 590 B ciascuno) i messaggi del kit sono **9,8 B/min** per client (35 `REC`, 8 `REQ`), la media **558 B/min** e il client più carico **2279 B/min**: dentro la stima e il tetto di 2560 B/min (la media senza il kit è già a 549 dei 550 accettati con Q26). Il **caso peggiore** (81 set pieni di un solo ufficiale, circa 1,7 KB ciascuno) **non ci sta**: **130 B/min** di messaggi del kit (588 `REC` per 13 `REQ`: ogni ondata di arrivi riceve tutto), media **687 B/min**, client più carico (l'ufficiale che risponde) **4732 B/min**. Le priorità e le guide (M18.11, M18.12) si misurano nei loro passi. La scelta sul caso peggiore è del proprietario (SPEC-10 Q115).

*Misure di M18.11* (lo stesso scenario, con una priorità per ogni set): l'**uso tipico** (27 set e 27 priorità di 6 statistiche) manda **18,8 B/min** per client di messaggi del kit (70 `REC`, 12 `REQ`), dentro la stima di circa 20 B/min; la media è **579 B/min** (549 senza il kit) e il client più carico **2134 B/min**: la media sale più dei byte del kit (i riepiloghi che cambiano portano più giri di `HELLO` e `DIGEST`) ma resta nei tetti del primo scambio (600 B/min di media con SPEC-10 Q39, 2560 B/min per il più carico), che il test ora controlla al posto di "senza il kit + 20". Il **caso peggiore** (81 set pieni e 81 priorità piene di un solo ufficiale) resta **oltre i tetti**: **91 B/min** di messaggi del kit (411 `REC`, 8 `REQ`), media **639 B/min**, client più carico **4384 B/min**; meno di M18.10 perché in questa corsa le ondate di arrivi sono state meno (8 `REQ` contro 13): il numero dipende da quante ondate ci sono, non dalla dimensione dei record. In attesa della risposta del proprietario si applica la proposta di Q115 (i limiti di §7.5 restano, il caso peggiore è solo misurato).

*Misure di M18.12* (lo stesso scenario, con 15 guide di circa 1,8 KB di testo che non si ripete, scritte prima; una guida salvata parte su `GUILD`, quindi gli ufficiali online in quel momento la tengono, mentre set e priorità restano solo del loro autore come in M18.10 e M18.11; un giocatore su cinque apre *Guides* 5 minuti dopo l'accesso, una volta, sulla sua classe). **Con le guide nelle ondate di §7.6** l'uso tipico supera i tetti: 77 B/min di messaggi del kit, media 627 B/min, client più carico 4245 B/min (con 5 minuti tra due risposte dello stesso autore 49, 603 e 3478). **Con le guide su richiesta (§7.7)**: 28,1 B/min di messaggi del kit, di cui **18,6** delle ondate di set e priorità e **9,5** delle guide chieste (20 `REC` in whisper), media **594 B/min** (560 senza il kit), client più carico **2544 B/min**: nei tetti del primo scambio (600 e 2560). Un lettore costa circa 1 KB sul filo per guida della sua classe; chiedere tutte le classi invece di una costava 90–105 B/min. Alla fine dei 45 minuti 4 lettori online su 6 tengono le guide della loro classe: gli altri hanno chiesto quando nessun ufficiale che le teneva era online, e la pagina lo dice. Il **caso peggiore** (81 set, 81 priorità, 40 guide con 48 000 byte di testo) resta **oltre i tetti**: 164,6 B/min di messaggi del kit (14,8 delle guide), media 693 B/min, client più carico 5381 B/min (SPEC-10 Q115, misurato e non cambiato). La guida più piena è 3244 B (limite 4096).

*Tetti dell'uso tipico dal 2026-12-04* (scelta del proprietario, SPEC-10 Q115): **620 B/min di media** e **3072 B/min per il client più carico** nel primo scambio, al posto di 600 e 2560. Dopo #474 la coda di invio dorme invece di girare ogni 0,2 s: con il seme del test (42) una risposta parte un passo del simulatore (0,5 s) più tardi, latenze e perdite estratte dopo cambiano e la corsa misura **602 B/min** di media e **2718** per il più carico (591 e 2545 prima). Non è traffico in più: con il seme 7 il traffico è identico prima e dopo, e sui semi 42 e 1–6 la media è **585 B/min** (da 567 a 602; 586 prima) e il client più carico **2669 B/min** in media (da 2347 a 2900; 2588 prima). Un solo seme oscilla di circa 15 B/min sulla media: prima di dare la colpa a una modifica si confrontano più semi. Il caso peggiore resta solo misurato; nella corsa completa del 2026-12-04 (seme 42): 184,5 B/min di messaggi del kit (il test si ferma oltre i 200), media 742 B/min, client più carico 7824 B/min (M18.12: 164,6, 693 e 5381).

### 12.4 Che cosa non si manda mai

Il link di Wowhead; i nomi, le icone, i tooltip, gli sfondi e i link del gioco (solo ID e chiavi); ciò che un giocatore possiede o indossa; i talenti del giocatore (salvo il codice che un ufficiale salva di proposito con *Use my talents*); la classe, il contenuto e la spec che un giocatore guarda; le revisioni passate. Nessun messaggio nuovo: solo l'insieme `buildkit` e il suo riepilogo.

## 13. *What I share*, aspetto, diagnostica, demo

- **What I share** ([SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76)), per gli ufficiali: **Gear sets, stat priorities and guides** / *Set, priorità e guide* (`buildkit`), *the whole guild*, "What you write in the Builds pages: item numbers, stat keys and texts. Never what you own." La riga **Builds** di M15 resta.
- **Aspetto**: [ui-style §9](ui-style.md#9-le-regole-di-material-3-adr-0027). Le cinque pagine sono schede della riga della destinazione, senza un terzo livello: classe nel menu laterale, contenuto e spec in chip. Al più **un pulsante pieno** per pagina (*Copy code*, *Save*). Le icone: `build`, `park`, `apparel`, `analytics`, `school` (§2.2) e `check_circle` (già nell'atlante); le icone degli alberi, delle classi, delle spec e degli oggetti vengono dal client, non dall'atlante. `Tests/test_ui_m3.lua` apre le pagine nuove nei tre temi.
- **`/accord debug`**: per `buildkit` il numero di record per tipo e i rifiuti per motivo; le chiamate a `InitializeViewLoadout` della sessione e le classi lette così; gli oggetti in attesa del client. Mai nomi, testi, ID di oggetti posseduti né link (SPEC-09 §6). *Realizzazione (M18.13)*: la riga *Builds kit* conta anche gli avvisi della sessione.
- **Demo** (M7.4, `Data/Demo.lua`, solo con `buildkit` acceso): per la classe del personaggio e per un'altra, una build per spec in *Raid*, un set, una priorità e due guide; una build `dungeon` per mostrare il chip. Oggetti e testi inventati; nella demo nulla si manda e "you have it" segna due spazi per finta. *Realizzazione (M18.13)*: `Data/Demo.lua` (`buildkit`, `buildkitBuilds`, `buildkitHave`), messi al loro posto da `Core/Demo.lua` solo con `buildkit` acceso: per la classe del personaggio una build da raid per spec (le due di M15.7 più una), un set, una priorità e una guida per spec e una per *All specs*; per un'altra classe le tre build da raid e il resto per la prima spec; la build `dungeon` di M15.7 mostra il chip. Gli oggetti sono **numeri di oggetti del gioco**, come quelli della banca della demo, perché il client ne dia nomi e tooltip invece di "Loading…" per sempre; la scelta, i titoli e i testi sono inventati. *You have it* della demo viene da `buildkitHave` (due oggetti), senza leggere l'inventario.

## 14. Anteprime

Quattro anteprime di progetto (le ultime due di M18.13), generate da `tools/make_mockups.py` con arte originale e dati inventati ([ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)); nel gruppo *Builds* di [mockups/previews](mockups/previews/README.md):

- **`builds-talent-trees`**: la finestra di Accord su *Build → Talent trees*, la lista delle classi con il druido scelto, i chip *Raid* e *Balance*, i tre alberi con sfondi, gradi e frecce disegnati da noi (nel gioco vengono dal client) e la barra Level / Available / Spent / Remaining;
- **`builds-overview`** (M18.13): *Build → Builds* per un guerriero in *Raid*, tre card con *Fury* prima, le quattro righe e un tooltip;
- **`builds-guides`** (M18.13): *Build → Guides* con l'elenco, il chip *Fury* e il lettore;
- **`builds-equipment`**: *Build → Equipment* per un guerriero *Fury* in *Raid*, i diciassette spazi in due colonne con oggetti inventati, i segni "you have it" e "You have 9 of 17", e un tooltip.

I testi che le pagine non hanno ancora (le schede nuove, la barra dei punti, gli spazi) sono quelli proposti qui, scritti nell'anteprima finché M18.8–M18.10 non aggiungono le loro chiavi di traduzione; il resto viene dalle tabelle di `Locale/enUS.lua`.

## 15. Test per passo

| Passo | File | Casi |
|---|---|---|
| M18.8 | `Tests/test_builds_destination.lua` (nuovo), `Tests/test_talent_shape.lua`, `Tests/test_ui_m3.lua`, `Tests/test_features.lua` | un membro vede la build da raid della sua classe con i quattro conteggi e ne copia il codice (criterio); la configurazione di visione solo per un'altra classe, fuori dal combattimento, una volta, mai con la finestra dei talenti aperta, e nessun'altra chiamata di SPEC-19 §8.6 (criterio: le funzioni finte fanno fallire il test); il chip *Dungeons* solo con una build `dungeon`; la scelta comune alle cinque pagine; con l'interruttore spento la pagina di M15 è uguale (criterio) |
| M18.9 | `Tests/test_talent_editor.lua` (nuovo, al posto di `Tests/test_builds.lua`), `Tests/test_wowhead_link.lua` (nuovo), `Tests/test_ui_m3.lua` | le regole del gioco nell'editor (righe, prerequisiti, togliere un grado richiesto); il livello di *Questing* non salvato; i link d'esempio del proprietario ai gradi del sito per almeno due classi (criterio); un link rovinato, di un'altra classe o di un altro gioco dice perché; il link non resta in nessun dato; un membro non ha i pulsanti di modifica (criterio) |
| M18.10 | `Tests/test_buildkit.lua`, `Tests/test_inventory.lua` | forma e limiti del set; un membro non scrive (anche falsificato); i conflitti; "you have it" dall'inventario finto e dalla parte indossata, mai mandato; nessuna chiamata di BKT-01; un `v0.18` finto non riceve nulla di `buildkit` e i suoi riepiloghi non cambiano (criterio); il primo scambio e il `BHELLO` di 1000 autori (§12.3) |
| M18.11 | `Tests/test_buildkit.lua` | forma della priorità (chiavi, relazioni, note); una chiave sconosciuta mostrata e non rifiutata; ordine e relazioni uguali su un altro client (criterio) |
| M18.12 | `Tests/test_guides.lua` (nuovo), `Tests/test_buildkit.lua`, `Tests/test_ui_m3.lua` | forma della guida; un indirizzo rifiutato nell'editor e alla ricezione (criterio); i limiti per classe, per gilda e del totale; i 30 giorni di una guida tolta; un membro non scrive (criterio) |
| M18.13 | `Tests/test_builds_overview.lua` (nuovo, al posto delle parti di `Tests/test_buildkit.lua` e `Tests/test_demo.lua`), `Tests/test_builds_destination.lua`, `Tests/test_ui_m3.lua` | la card di una spec apre le sue quattro pagine (criterio); l'avviso per la classe del giocatore; la demo riempie ogni pagina (criterio); *What I share*; `/accord debug` |

## 16. Cosa resta da verificare nel client

Nella prova di M18.14 ([`docs/checklists/M18-builds.md`](../checklists/M18-builds.md), scritta in M18.14, non ancora fatta):

- gli alberi della propria classe e delle altre (con la configurazione di visione, R29), il loro sfondo, le icone, i tooltip e le frecce; che i talenti, le configurazioni e la finestra dei talenti del gioco siano come prima (R46);
- i quattro conteggi; l'editor e le sue regole; l'importazione di un link di Wowhead;
- le icone delle classi e delle spec dal client; i tooltip degli oggetti, il caricamento di un oggetto che il client non ha, *Shift+clic* su un link dentro l'editor, "you have it" con un oggetto indossato, nelle borse, in banca, in posta e su un alt;
- i nomi delle statistiche e degli spazi nella lingua del client;
- le guide, e un indirizzo rifiutato;
- un client `v0.18.0` nella gilda;
- che nessun talento e nessun oggetto cambi mai;
- le pagine nel pannello stretto della finestra Gilda e nei tre temi.

## 17. Domande e rischi

In [SPEC-10](SPEC-10-risks-open-questions.md), ognuna con una proposta già applicata in attesa della risposta: **Q111** (posto e icone della destinazione), **Q112** (le build dei dungeon), **Q113** (che cosa si legge da un link di Wowhead), **Q114** (il codice del gioco, non in questa milestone), **Q115** (limiti e dimensioni dell'insieme nuovo, confermati in §7), **Q116** (la configurazione di visione, §3.2), **Q117** (il limite del `BHELLO` a 720 B), **Q118** (che cosa è un indirizzo in una guida), **Q119** (le chiavi delle statistiche), **Q120** ("you have it" e la parte indossata), **Q121** (il livello di una build di *Questing* non salvato), **Q123** (le guide su richiesta, §7.7). Rischi: **R28** e **R29** di M15, **R45** (il formato del link di Wowhead), **R46** (la configurazione di visione).
