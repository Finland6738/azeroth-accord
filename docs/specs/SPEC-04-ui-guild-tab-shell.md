# SPEC-04: Scheda Accord e struttura dell'interfaccia

## 1. La tab nella finestra Gilda

La `CommunitiesFrame` ha sulla destra le tab Chat, Roster, Guild Benefits e Guild Info. Accord aggiunge **una quinta tab** con la propria icona ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)).

| ID | Requisito |
|---|---|
| GT-01 | La tab è un pulsante dell'addon, figlio della `CommunitiesFrame`, ancorato sotto la tab di Blizzard **più in basso come la disegna la finestra**, alla **stessa distanza misurata** tra le loro (su Forever l'ordine delle chiavi non è quello a schermo: correzione del 2026-11-26), con la **cornice delle tab del gioco** (`CommunitiesFrameTabTemplate`) e il logo di Accord dentro, e un tooltip "Azeroth Accord". |
| GT-02 | Compare solo quando il club selezionato è la gilda (`C_Club.GetGuildClubId()`), e si nasconde nella modalità ridotta della finestra. |
| GT-03 | Il clic apre la **finestra di Accord** dove era la finestra della gilda (se il giocatore non l'ha già sistemata altrove) e chiude la finestra della gilda con `HideUIPanel`, come il suo pulsante di chiusura (proprietario, 2026-11-26: la finestra della gilda è troppo piccola). Con l'impostazione *Apri Accord dentro la finestra della gilda* (`account.settings.guildPanel`, spenta di predefinito) mostra invece il pannello Accord sopra tutto l'interno della finestra, lista delle comunità compresa, con il contenuto ritagliato ai suoi bordi, e segna la tab come selezionata; il clic su una tab di Blizzard nasconde il pannello (osservato con `hooksecurefunc` / `HookScript`). |
| GT-04 | L'addon non chiama `SetDisplayMode` e non sostituisce funzioni di Blizzard. |
| GT-05 | Se la `CommunitiesFrame` cambia struttura (Compat non trova le tab) la tab non compare e resta la finestra autonoma; `/accord debug` lo segnala. |
| GT-06 | In combattimento il pannello si apre e si chiude normalmente: non contiene azioni protette. |
| GT-07 | Finché il pannello è aperto la finestra Gilda è nel tema (M6.18, `UI/GuildSkin.lua`, [`ui-style.md`](ui-style.md) §3): le parti grafiche di Blizzard diventano trasparenti (alfa ripristinato quando il pannello si chiude), dietro si disegna una cornice tematica con il nome della gilda e la croce, le linguette sono tessere tematiche. Nessuna funzione di Blizzard è sostituita o chiamata (GT-04). |

Realizzazione (`UI/GuildTab.lua`, M1.8):

- La tab si crea quando `Blizzard_Communities` (caricato su richiesta) arriva, o all'accesso se è già caricato. Il modello del pulsante è quello di Blizzard (`CommunitiesFrameTabTemplate`) se il client lo ha, altrimenti un pulsante semplice con l'icona; un modello mancante non dà errori.
- L'ancoraggio è sotto l'ultima tab di Blizzard visibile nell'ordine Chat, Roster, Guild Benefits, Guild Info; si aggiorna quando una di loro si mostra o si nasconde.
- Il pannello copre `CommunitiesFrame.Inset` (o un rettangolo di riserva) qualche livello sopra la finestra e intercetta i clic. Da M6.12 è riempito col colore `bg` del tema (una texture quadrata dell'addon, così gli angoli dell'area di Blizzard restano coperti) e non ha barra del titolo; il badge della tab (richieste della banca) è un cerchio `accent` col numero in `on-accent`.
- Ganci usati, e solo questi: `HookScript("OnClick" / "OnShow" / "OnHide")` sulle quattro tab, `HookScript("OnShow" / "OnHide")` sulla finestra, `hooksecurefunc(CommunitiesFrame, "SetDisplayMode" / "SelectClub")`. I test offline verificano che nessun'altra funzione o script di Blizzard cambi e che l'addon non chiami mai `SetDisplayMode`.
- La capacità `guildTab` in `/accord debug` dice se la tab è agganciata, con quale modello, o perché no.

## 2. Il pannello

- **Barra di navigazione e pagine (da M13.7, [ui-style §9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27))**: a sinistra una barra verticale di icone, una per destinazione (dal 2026-12-01: Home, Personale, Gilda, Gruppi, Professioni, Economia, Build, Raid, Community, Ufficiali solo per chi può, Impostazioni in fondo), con il nome nel tooltip e la somma dei badge; in alto **una sola** riga con il nome della destinazione e una scheda per ogni sua pagina. Ogni vista registrata è una pagina della sua destinazione (`Shell.VIEW_DEST`); una vista con pagine proprie (Centro azioni, Gruppi, Ufficiali, Impostazioni) dà una scheda per pagina. La pagina scelta per ultima si ricorda come `vista` o `vista:pagina`. Quello che segue descrive le schede in alto di prima e resta vero per la riga delle pagine (indicatore, badge, *More*).
- **Schede** in alto (da M6.12; prima era una navigazione a sinistra): Action Center (da M9.2, ordine 5, [SPEC-13 §2.4](SPEC-13-action-center-notices.md#24-la-vista); nascosta finché l'interruttore `actions` è spento), Roster, Professions, Reputation, Bank, Raid (da M11.7; interruttore `raid` di `Core/Features.lua`, acceso da M11.8), Handbook (da M11.3, ordine 55, [SPEC-15 §5](SPEC-15-guild-handbook-loot.md#5-il-lettore-m113); stesso interruttore, con il numero delle pagine aggiornate come badge), Settings, con l'indicatore da 2 pt sotto la scheda attiva ([`ui-style.md` §3](ui-style.md#3-le-viste-come-schede)). Le schede delle milestone non ancora pronte non compaiono: ogni vista si registra (`Shell:RegisterView`) quando esiste; senza viste (M1) il pannello mostra un testo di benvenuto. La vista scelta per ultima si ricorda per personaggio. Una vista che solleva un errore alla costruzione mostra un testo di errore al suo posto e non toglie le altre; un nuovo clic sulla sua scheda riprova ([SPEC-09 §5](SPEC-09-quality-release.md#5-rifinitura-e-prestazioni-m63)). Il conteggio di una vista (le richieste della banca in attesa) è un badge sulla sua scheda, non più "(n)" nel nome. **Schede in eccesso** (M9.10: con le viste di M9 sono otto, nove per gli ufficiali): lo spazio è la larghezza della barra meno la casella di ricerca (riservata anche quando la vista aperta non cerca, così le schede non si spostano) e, nella finestra Gilda, *Pop out*. Se le schede non ci stanno si stringono (10 pt per lato invece di 16); se ancora non ci stanno, quelle senza posto vanno nel menu di un'ultima scheda **More** / **Altro**, che porta la somma dei loro conteggi; la scheda attiva resta sempre sulla barra.
- **A destra delle schede**: la ricerca (nome, professione, oggetto), visibile mentre la vista aperta sa cercare, e il testo va a quella vista; la casella è una sola, e lo Shell ricorda il testo **di ogni vista** e lo rimette al cambio di pagina (revisione 2026-12-02, UI-02: prima mostrava il testo della pagina precedente). Una vista che cambia la propria ricerca da sola usa `Shell:SetSearchText(id, testo)`; nella finestra Gilda il pulsante **Pop out** che apre la stessa vista nella finestra autonoma più larga. **Stato della sincronizzazione** (ultimo aggiornamento, membri con l'addon online): nella finestra Gilda in una riga sottile in fondo al pannello, nella finestra autonoma sotto il titolo.
- **Pulsante *Aggiorna*** (issue #569), a sinistra di **?** su ogni pagina (`Shell:RefreshPage`). Ridisegna la pagina senza ricostruirla (quello che si è scritto o scelto resta). Su una pagina della gilda chiede anche subito, senza le attese consuete: la lista dei membri, `HELLO` (`Sync:SendHello(true)`, al massimo uno al minuto: `Transport.RATE.HELLO_CLICK`), e ciò che la pagina chiede per sé (`def.onRefresh`: `GASK`, `RASK`, l'elenco di ricette aperto, i *Played with*); dimentica le attese di `RequestSet` e delle guide. Durante la richiesta mostra una clessidra ed è spento per 10 secondi (`Shell.REFRESH_EVERY`, l'unica protezione dai clic ripetuti), poi ridisegna ancora. Le pagine di Personale e Impostazioni, in demo e senza gilda si ridisegnano soltanto. Le richieste automatiche non cambiano.
- **Tabelle**: intestazioni cliccabili per ordinare, colonne scelte dal giocatore (salvate per personaggio), righe virtuali (solo quelle visibili sono disegnate) per gilde di 1000 membri.
- **Fonte e età dei dati** sempre visibili dove servono (per esempio "Bank tab 2 · seen 3 h ago by <name>").

## 3. Finestra autonoma

Stesso pannello in una finestra mobile e ridimensionabile, aperta da `/accord`, dall'AddOn Compartment, da un tasto rapido o dal pulsante Pop out. Ricorda posizione e dimensione per personaggio (1380 × 720 la prima volta dal 2026-11-27, mai più largo dello schermo, era 920 × 600; minimo 720 × 460, massimo 1600 × 1000; una dimensione salvata fuori da questi limiti si riporta dentro), si chiude con Esc. Dal 2026-11-29 (la finestra "si incollava" ai bordi nel gioco) resta sempre tutta sullo schermo e mai più grande di esso: si sposta di quanto si sposta il puntatore (non con `StartMoving` del client, che teneva il punto di presa e la lasciava ferma sul bordo finché il puntatore non tornava indietro del tutto), la maniglia si ferma ai bordi, e la posizione si salva come centro della finestra rispetto al centro di UIParent (`{ point = "CENTER", x, y, v = 1 }`), riportata dentro lo schermo all'apertura, a ogni cambio di scala o risoluzione e dopo un ridimensionamento; una posizione salvata prima si converte una volta nello stesso punto. `/accord resetwindow` la riporta alla dimensione predefinita al centro. Il contenuto è uno solo e passa da un contenitore all'altro: Pop out lo sposta dalla tab alla finestra; un clic sulla tab, o **Pop in** nella barra del titolo, lo riporta e chiude la finestra (che così non resta aperta e vuota). Pop in compare solo mentre la finestra Gilda è aperta sulla gilda: l'addon non apre mai la finestra di Blizzard. Senza gilda `/accord` dice "You are not in a guild." e non apre nulla; uscendo dalla gilda finestra e pannello si chiudono.

Da M6.12 la finestra è un frame dell'addon senza modello di Blizzard ([`ui-style.md` §3](ui-style.md#3-le-viste-come-schede)): pannello del tema con raggio 12 e ombra, barra del titolo da 52 pt (logo rotondo, "AZEROTH ACCORD" in Orbitron, stato della sincronizzazione sotto, *Finestra gilda* (prima *Pop in*; dal 2026-11-30 sempre visibile a chi è in gilda, apre la finestra Gilda del gioco al clic: [`ui-style.md`](ui-style.md#3-le-viste-come-schede)), chiudi; si trascina dalla barra), le schede sotto, la maniglia di ridimensionamento in basso a destra con un'icona dell'addon.

## 4. Comandi

| Comando | Effetto |
|---|---|
| `/accord` o `/acc` | apre o chiude la finestra autonoma |
| `/accord roster`, `professions`, `reputation`, `bank` | apre quella vista (`professions` si apre sulla ricerca "who can craft", [SPEC-06 §2.2](SPEC-06-professions-recipes.md); `reputation` sulla classifica dei like, [SPEC-07 §2.3](SPEC-07-reputation-social.md#23-interfaccia-dei-like-uireputationlua-m43)) |
| `/accord raid` | apre la vista Raid: le fonti della gilda e ciò che FDCP pubblica (M11.7, [ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)); con l'interruttore `raid` spento il comando non esiste |
| `/accord handbook [pagina]` | apre il manuale di gilda, su quella pagina o sull'ultima letta (M11.3, [SPEC-15 §5](SPEC-15-guild-handbook-loot.md#5-il-lettore-m113)); con l'interruttore `raid` spento il comando non esiste |
| `/accord settings` | apre la vista Settings ([§6](#6-impostazioni-m61)) |
| `/accord about` | apre la pagina Info delle Impostazioni ([§7](#7-informazioni-m615)); `/accord about chat` scrive i crediti in chat |
| `/accord debug` | rapporto di diagnostica in una casella già selezionata, da copiare con Ctrl+C ([SPEC-09 §6](SPEC-09-quality-release.md#6-diagnostica-e-segnalazioni-m64)) |
| `/accord <pagina>` | apre la pagina con quell'id, quello usato dallo Shell (`vista` o `vista:pagina`, per esempio `characters`, `talents`, `officers:queue`), se è visibile (#480). I comandi hanno la precedenza; l'id di una pagina non visibile è un comando sconosciuto; gli id non si traducono |
| `/accord help` | elenco dei comandi |
| `/accord help <parola>` | solo le righe dell'aiuto che contengono la parola (senza distinguere le maiuscole, testo semplice); se non ce n'è, una riga lo dice |
| un comando sconosciuto | **una** riga: l'errore e l'invito a scrivere `/accord help` |

## 5. Stile

> **Aggiornamento (M6.8, [ADR 0021](../adr/0021-interface-follows-the-ecosystem-style-of-fdcp.md)).** L'aspetto "del gioco" descritto qui sotto (`UI/Skin.lua`, modelli e font del client) viene **sostituito** dallo stile della famiglia FDCP, specificato in [`ui-style.md`](ui-style.md): temi Nebula, Aurora e Accord, viste come schede, barra del titolo nella finestra autonoma, pannello con i colori del tema dentro la finestra Gilda (che resta solo osservata). Il testo seguente descrive lo stato fino a M6.7 e si riscrive quando i passi M6.13-M6.14 sono fatti. **M6.12 fatto**: la finestra, la barra del titolo, le schede e il pannello nella finestra Gilda hanno il nuovo aspetto e §2-§3 lo descrivono. **M6.13-M6.14 fatti**: anche tutte le viste hanno il nuovo aspetto e `UI/Skin.lua` non esiste più; il testo qui sotto resta come storia dello stato fino a M6.7.

Aspetto coerente con la finestra della Gilda di Blizzard (bordi, font e colori del client), così la tab sembra nativa. Icone del client per classi, professioni e oggetti, per fileID o atlas.

**Anteprime di progetto (M6.6, ridisegnate in M6.16).** Prima che l'addon giri nel client vero, l'aspetto di ogni vista principale è mostrato in immagini disegnate dal layout e dai testi dell'addon, con la grafica originale e dati inventati ([`mockups/`](mockups/README.md)): dal M6.16 nel nuovo aspetto (Nebula, alcune in Aurora e in Accord, più la pagina Info), con il foglio di stile e i componenti di FDCP ([`ui-style.md`](ui-style.md) §8) e un foglio di confronto con le anteprime di FDCP. Non sono screenshot; ogni immagine lo dice nella striscia in basso. Sono incorporate nel wiki e nei README.

## 6. Impostazioni (M6.1)

La vista **Settings** (`/accord settings`) e un pannello **Azeroth Accord** nella finestra Impostazioni del gioco (registrato all'accesso con `Settings.RegisterCanvasLayoutCategory` e `RegisterAddOnCategory` quando il client li ha, altrimenti non c'è pannello e `/accord debug` lo dice) mostrano **la stessa pagina**, disegnata da un solo costruttore (`UI/Settings.lua`) con le opzioni e le azioni in `UI/SettingsModel.lua`. La pagina scorre con la rotella. Una modifica in una delle due si vede subito nell'altra (evento `SETTINGS_CHANGED` sul Bus). Il pannello del gioco costruisce la pagina solo quando viene mostrato; il suo pulsante *Defaults* non fa nulla, perché le opzioni di Accord si applicano mentre si cambiano.

| Scheda | Contenuto | Dove si salva |
|---|---|---|
| Aspetto (M6.14) | tema (Nebula, Aurora, Accord), effetti neon, animazioni, font (di Accord o del gioco); una modifica si vede subito e vale per tutti i personaggi dell'account ([`ui-style.md`](ui-style.md) §2) | `account.settings.theme`, `.effects`, `.animations`, `.font` |
| Contatti | BattleTag (letto dal gioco) e nome Discord digitato; sempre condivisi con la gilda, nessun interruttore (D3) | `account.settings.discord` |
| Personaggio principale | il main tra i personaggi dell'account sul reame (menu); guida il gruppo nel Roster raggruppato e nella scheda | `mains[<reame>]` ([SPEC-05 §3](SPEC-05-roster-alts-contacts.md)) |
| Notifiche | `notifyOfficer` (solo ufficiali: una riga in chat per ogni nuova richiesta alla banca) e `notifyDecision` (una riga quando una richiesta propria è approvata, rifiutata o consegnata); entrambe attive di default. Spegnerle non toglie nulla dal contatore sulla scheda né dalla vista Banca. Con l'interruttore `actions` la card ha anche le uscite per modulo (chat, riquadro, suono: [SPEC-13 §3](SPEC-13-action-center-notices.md#3-avvisi-m93)) e le ore di quiete ([SPEC-13 §4](SPEC-13-action-center-notices.md#4-ore-di-quiete-m94), `account.settings.quiet`) | `account.settings.notifyOfficer`, `account.settings.notifyDecision` |
| Colonne del Roster | le colonne che la tabella mostra e il ritorno a quelle predefinite; la colonna del nome non si spegne | `char.ui.columns` (per personaggio) |
| Dati salvati | dimensione stimata dell'account, del personaggio e della gilda corrente, e per ogni insieme di dati della gilda numero di record e dimensione (nessun nome) | — |

**Ripristina predefiniti (#491, revisione U-15).** Ogni card della pagina *Settings* che ha opzioni (Aspetto, lingua compresa; Notifiche; Colonne del Roster; Dati salvati) e, in *Community*, ogni card con interruttori del giocatore e la card di gilda degli ufficiali ha il pulsante *Restore defaults*. Rimette solo le opzioni di quella card, chiede conferma con un secondo clic (`Widgets.Confirmed`) ed è spento quando è già tutto al predefinito. Non tocca mai i dati (contatti, main, assenza, dati salvati, backup). Un socio non rimette ciò che non può cambiare: la notifica degli ufficiali e gli interruttori di gilda restano protetti. La card Notifiche rimette anche uscite, tipi, ore di quiete, durata e posizione degli avvisi a schermo (con l'interruttore `actions`). Il vecchio pulsante *Default columns* di questa pagina è diventato questo (il menu del Roster lo conserva).

**Cancellare i dati della gilda** (`GuildKey:Clear`, `SettingsModel.ClearGuildData`: il pulsante in *Settings* è stato tolto il 2026-12-02 per richiesta del proprietario, #377; la funzione e i suoi test restano, nessun comando slash per ora) toglie dalla tabella della gilda corrente tutto tranne ciò che **solo questo computer sa** e la gilda non può rimandare: le chiavi dei like dell'ufficiale (`salts`: perderne l'unica copia permetterebbe di dare di nuovo un like già dato, [ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md)), la memoria dei like dati dall'account (`likes`) e la tabella `bank` (storico del denaro osservato alla banca e avvisi già mostrati, così un reinvio non viene annunciato di nuovo). Non tocca mai il token dell'account, i personaggi, il main, le impostazioni, le impostazioni del personaggio né i dati di un'altra gilda, e si rifiuta con i dati salvati in sola lettura (schema più nuovo). Poi emette di nuovo `GUILD_CHANGED` con la stessa chiave: i moduli si azzerano e ripartono come dopo un cambio di gilda (HELLO, richiesta dei dati, roster).

**Aspetto (M6.14).** La pagina è una colonna di card (`Widgets.Card`) che prendono l'altezza di ciò che mostrano, con la card **Aspetto** in cima; le opzioni sì/no sono interruttori (`Widgets.Switch`), le colonne del Roster chip, il menu del main `Widgets.Menu`. La card Aspetto salva con `SettingsModel.SetLook(chiave, valore)`, che passa da `Config:Set` (`CONFIG_CHANGED`: `UI/Theme.lua` ridipinge subito) ed emette `SETTINGS_CHANGED(chiave)`; un rifiuto (dati in sola lettura) si dice sotto la card e il valore mostrato torna quello salvato. Nel pannello del gioco la pagina sta sul fondo `bg` del tema. `SettingsView.AddPage(id, def)` aggiunge una sotto-pagina accanto a *Settings* (un selettore a pillole compare dalla seconda: *Info*, M6.15).

### 6.1 Cosa condivido (M7.6)

La pagina **What I share** / **Cosa condivido** (`UI/SharePanel.lua`, `UI/ShareModel.lua`) è la seconda pagina del selettore, tra Settings e Info (`AddPage("share", …)`, ordine 15). Elenca, per ogni insieme di dati che questo personaggio pubblica, a chi va, quando parte e il contenuto dei record che il client ha mandato per ultimi; il contenuto e le righe sono in [SPEC-11 §5](SPEC-11-data-trust.md#5-pannello-cosa-condivido-m76). La pagina **mostra soltanto**: non ha interruttori, e nessuna pagina delle Impostazioni spegne una condivisione (proprietario, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

## 7. Informazioni (M6.15)

La pagina **Info** (`UI/About.lua`) è la seconda pagina della vista Settings, dopo la pagina delle opzioni: si sceglie con il selettore (`Widgets.Segmented`) in alto, in entrambe le istanze (vista del pannello e pannello nella finestra Impostazioni del gioco), si registra con `SettingsView.AddPage("info", …)` e si costruisce la prima volta che viene mostrata. `/accord about` apre la vista Settings su Info; `/accord about chat` scrive gli stessi crediti nella chat (fuori dalla gilda, dove la vista non si apre, scrive in chat in ogni caso).

La pagina ha cinque schede (larghezza 520, come le Impostazioni, su al massimo due colonne) e scorre con la rotella. La seconda, da #451, è *Novità* (§8.3); le altre quattro sono:

1. **L'addon**: il logo (`logo_256`, 72 punti), il nome, la versione (quella del TOC, "sviluppo" quando il TOC non è ancora impacchettato) e due righe su che cosa fa.
2. **Crediti**: "Creato e progettato da Finland" e "Realizzato con la gilda italiana NEBULA", con il logo di NEBULA (64 punti) scelto dal tema, scuro in Nebula e Accord e chiaro in Aurora, che segue `Theme.Apply` senza `/reload`; sotto, la nota "Il logo di NEBULA è usato con il permesso della gilda" e, da M13.6, la riga delle icone: Material Symbols Rounded di Google, Apache License 2.0, con la fonte (`github.com/google/material-design-icons`).
3. **Link**: quattro caselle di sola lettura da copiare (il gioco non apre pagine web): il repository, le issue, la pagina di NEBULA e Ko-fi. Un clic seleziona il testo; scrivere nella casella lo rimette com'era.
4. **Licenza e note**: GPL-3.0, il rinvio a `docs/third-party.md` e l'avviso che l'addon è creato dai fan e non è né realizzato né affiliato a Blizzard Entertainment.

Ogni parola è una chiave di localizzazione (enUS e itIT); i nomi "Finland" e "NEBULA" e i link sono costanti del file, passate come argomenti. Il TOC ha `## X-Credits` e `## X-Website`. Solo i fatti decisi dal proprietario (PR #58): nessun nome reale, nessun indirizzo e-mail. Test: `Tests/test_ui_about.lua`.

## 8. Primo avvio, novità e pulsante della minimappa (#451)

Dalla revisione del 2026-12-02 (U-01, U-02, I-01, D-01; decisione del proprietario del 2026-12-03: prima della v1.0.0). Codice: `Data/FirstRun.lua`, `Data/Updates.lua`, `UI/Minimap.lua`.

### 8.1 La riga di benvenuto

- Al **primo login con Accord** una riga in chat, 5 s dopo il login: dove trovarlo (la scheda Accord della finestra della gilda, `/accord`, il pulsante vicino alla minimappa). Vale anche senza gilda.
- **Una volta per account**, non per personaggio: chi l'ha letta con un personaggio sa dov'è l'addon con tutti.
- «Primo» vuol dire che prima di questo caricamento non c'erano dati salvati (`Config.fresh.account`). Chi usava già Accord non la riceve: gli arriva l'avviso delle novità (§8.3). `account.welcome` = `false` finché la riga è da dire, `true` dopo; se il giocatore esce prima, la riga arriva al login seguente.

### 8.2 La riga degli ufficiali nel Centro azioni

- Fornitore `setup` (*Configurazione*), una sola riga *Configura Accord per la tua gilda*, urgenza 2, solo per ufficiali e Guild Master, mai in demo.
- La riga apre la **prossima** delle tre pagine di configurazione e la nomina nel dettaglio: *Officers > Public profile* (interruttore `discovery`), *Season* (la fonte del roster di stagione, `season`), *Settings > Community* (`community`).
- Un passo è fatto quando questo account ha aperto la pagina (§8.4) o quando la gilda ha già il dato (il record del profilo pubblico; il record delle fonti).
- La riga sparisce quando non resta nessun passo, quando la gilda ha **sia** il profilo **sia** la fonte scelta (l'ha già fatto un altro ufficiale), o con *Done*: la scelta vale **per quella gilda** (`GuildKey:Data().setupDone`).

### 8.3 Le novità dopo un aggiornamento

- `account.seenVersion` è l'ultimo rilascio di cui l'account ha saputo le novità. Un'installazione nuova lo riceve subito, senza avviso. Quando il rilascio in esecuzione è più alto (o manca, per chi aggiorna da una versione di prima), esce **una volta** l'avviso `update.whatsnew` ([SPEC-13 §3](SPEC-13-action-center-notices.md)): *Azeroth Accord è stato aggiornato*. Il clic apre *Settings > Info*.
- Segue le regole di ogni avviso (finestra del login, ore di quiete, trattenuto in combattimento), ha l'interruttore *Dimmi le novità dopo un aggiornamento* e serve una gilda, come tutti gli avvisi.
- Conta anche una build installata da un checkout (`vX.Y.Z+dev`, `tools/install_addon.py`), come il rilascio `X.Y.Z`; `@project-version@` e le build tra due rilasci no.
- Le novità sono una lista corta nell'addon, `FirstRun.NEWS` (da 3 a 5 chiavi di localizzazione), mostrata nella seconda scheda di *Info*, *Novità*. Si riscrive a ogni rilascio ([RELEASING](../RELEASING.md)).

### 8.4 Il punto sulle pagine mai aperte

- Ogni scheda di pagina mai aperta ha un **punto** in alto a destra del nome (il badge piccolo, colore `accent`), che non sposta nulla; il contatore, quando c'è, prende il suo posto. Dietro *More* la voce del menu dice *(nuova)* e *More* ha il punto.
- Il punto va via alla **prima apertura** della pagina, a finestra visibile. `account.seenPages[chiave]`, per account. Una destinazione con una pagina sola non ha schede e quindi non ha punti; la barra laterale non ne ha. Non c'è nulla da impostare.

### 8.5 Il pulsante della minimappa e l'oggetto broker

- Un oggetto **LibDataBroker** di tipo `launcher`, `AzerothAccord`, con il logo (`Media/logo_64`, [ui-icons §5](ui-icons.md)), e il suo pulsante **LibDBIcon** sulla minimappa, trascinabile.
- Il **clic sinistro** apre o chiude la finestra di Accord; gli altri tasti non fanno nulla. Il tooltip è quello dello scomparto degli addon (`Shell.FillTooltip`): suggerimento, stato della sincronizzazione, richieste in attesa, cose da fare.
- *Settings > Appearance > Minimap button* (`account.settings.minimapButton`, acceso) lo nasconde. La posizione sta in `account.settings.minimap.minimapPos`.

Test: `Tests/test_first_run.lua`. Da verificare in gioco: posizione e trascinamento del pulsante, il toast delle novità al login.

## 9. Ricerca globale (#486, revisione U-03)

La finestra ha circa 48 pagine per un membro e 55 per un ufficiale e la barra mostra solo icone. La ricerca globale è **un solo posto** dove scrivere per trovare qualunque cosa.

### 9.1 Dove sta, e perché

Un **pulsante separato** con la lente (`search`), *Search all* / *Cerca ovunque*, che apre un pannello sopra la pagina. Nella finestra autonoma sta nella barra del titolo, a sinistra del globo (con l'etichetta; sotto 920 pt di larghezza la sola lente); nella finestra Gilda, che non ha barra del titolo, è l'icona in fondo alla riga delle schede, tra *Stacca* e il globo. Motivi:

- la casella di ricerca della riga delle schede **filtra la pagina aperta** e ogni vista ricorda il suo testo (UI-02): farla diventare globale toglierebbe quel filtro, oppure le darebbe due significati a seconda della pagina;
- una seconda casella nella riga delle schede toglierebbe spazio alle schede, già strette;
- la barra del titolo ospita già le azioni che valgono per tutto l'addon (lingua, segnala un problema, finestra Gilda), e la riga delle schede le stesse nella finestra Gilda;
- una voce nella barra di navigazione sarebbe una nuova destinazione, che richiede il consenso del proprietario.

### 9.2 Il pannello

Copre la riga delle schede e il corpo; la barra di navigazione resta. Contiene un titolo, la croce, un campo (che prende la tastiera), una riga di nota e una tabella dei risultati. Si chiude con Esc (il primo Esc chiude il pannello, non la finestra), con la croce, con un secondo clic sul pulsante, scegliendo una pagina dalla barra o chiudendo la finestra. Il testo si ricorda fino al cambio di gilda o alla fine della sessione.

La ricerca parte **0,2 s dopo l'ultimo tasto** (`GlobalSearchView.DEBOUNCE`), da 2 byte in su (una lettera latina è poco, un carattere cinese basta), senza distinguere maiuscole e accenti; un link di oggetto o di incantesimo incollato vale il suo nome. **Invio** apre il primo risultato.

### 9.3 I risultati

Raggruppati per tipo, in quest'ordine, **8 righe per gruppo** e poi *+N altri*. Il titolo del gruppo porta il totale. Dentro un gruppo: nome uguale, poi nome che comincia così, poi nome che contiene tutte le parole, poi il resto.

| Gruppo | Che cosa si trova | Clic |
|---|---|---|
| Pagine | il nome tradotto della scheda; poi il nome della sua destinazione; poi (da 3 byte) le parole della frase di aiuto della pagina, che fanno da **parole chiave** nelle nove lingue | apre la pagina |
| Membri e alt | il nome del personaggio, o quello del suo main (così si trovano i suoi alt), anche gli alt fuori dalla gilda | il Roster sulla sua riga, con la scheda aperta (per un alt fuori dalla gilda, la scheda di un personaggio dell'account che è in gilda). La ricerca e i filtri del Roster si tolgono solo se nascondono la riga. Il tasto destro dà scheda, sussurra, invita |
| Ricette | le ricette che qualcuno della gilda conosce (l'indice di *chi può creare*), con quanti artigiani | *Chi può creare* con quel nome |
| Banca di gilda | gli oggetti delle fotografie che il proprio rango può vedere, con la quantità | la Banca, elenco richieste, filtrato su quel nome |
| Ordini aperti | la ricetta ordinata, con chi ordina e chi crea | la pagina Ordini su quell'ordine |
| Liste dei desideri | un rigo per oggetto, con chi lo vuole o quanti | il Mercato, *Wishlist*, filtrato su quel nome |

**Chi vede cosa.** Le pagine vengono dalla stessa lista della barra di navigazione, quindi una pagina da ufficiali non compare mai a un membro. Un gruppo compare solo mentre la pagina che apre è visibile (interruttore spento, senza gilda: niente). Nulla viene chiesto né spedito.

### 9.4 Prestazioni

Ogni tipo si legge una volta e si tiene finché i suoi dati non cambiano (eventi del Bus) o il pannello non si riapre: un tasto filtra soltanto. Le ricette usano l'indice di `Data/Crafters.lua`; icone e nomi si chiedono solo per le righe mostrate. **In combattimento si cercano solo le pagine** (una nota lo dice) e il resto torna a `PLAYER_REGEN_ENABLED`. I nomi di oggetti che il client non ha ancora caricato si chiedono e la ricerca si ripete quando arrivano.

Codice: `Data/GlobalSearch.lua`, `UI/GlobalSearch.lua`. Test: `Tests/test_global_search.lua`. Da verificare in gioco: disposizione e larghezze nelle nove lingue, la barra del titolo alla larghezza minima, i tempi con una gilda grande. Scelte da confermare: [SPEC-10 Q269](SPEC-10-risks-open-questions.md).

