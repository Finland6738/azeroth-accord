# Icone: un nome, un'icona

> Regola del proprietario (2026-12-01): **la stessa parola ha la stessa icona in tutto l'addon.** Questo file è il
> riferimento di tutte le icone dell'atlante, con il loro significato e ogni posto del codice che le sceglie. Completa
> [ui-style §9.10](ui-style.md#910-icone-material-symbols-proprietario-2026-11-27) (da dove vengono le icone, misure,
> pieno e vuoto) e [§9.11](ui-style.md#911-navigazione-due-livelli-proprietario-2026-11-27) (le destinazioni).
> `Tests/test_icon_rules.lua` legge questo file e fallisce quando il codice e il file non dicono la stessa cosa.

## 1. La regola

- **Un nome, un'icona.** Un nome è la chiave di una tabella di icone (`rares`, `kudos`, `raid`…) o il testo inglese di un
  pulsante (*Remove*, *Add*…). Se lo stesso nome compare in due posti, ha la stessa icona. Le sole eccezioni sono quelle
  di §4, ognuna con il suo motivo.
- **Un'icona, un significato.** Prima di usare un'icona per una cosa nuova si guarda §3: se l'icona dice già un'altra
  cosa, se ne sceglie un'altra; se la cosa ha già un'icona, si usa quella.
- Le icone di un pulsante vengono dalla tabella `Assets.ACTIONS` (chiave del testo → icona); quelle di pagine, avvisi,
  card e filtri dalle tabelle elencate in §2. Un'icona scelta fuori da queste tabelle (un `icon = "…"` in una vista) segue
  lo stesso significato di §3.
- Si aggiunge o si cambia un'icona **nello stesso PR** in tre posti: l'atlante (`tools/make_icons.py` e le liste di
  `UI/Assets.lua`), la tabella del codice e la riga di §3 (più §4 se nasce un'eccezione voluta).

## 2. Le tabelle del codice

| Prefisso | Tabella | Cosa sceglie |
|---|---|---|
| `nav` | `Shell.DESTINATIONS` | le destinazioni della barra |
| `page` | `Shell.PAGE_ICONS` | le schede delle pagine (`vista` o `vista:pagina`) |
| `notice` | `Toast.ICONS`, `Toast.FALLBACK_ICON` (`notice.other`) | gli avvisi dei moduli |
| `card` | `MemberCard.SECTION_ICONS` | le sezioni della scheda del membro |
| `home` | `ActionsView.MODULE_ICONS` | i moduli del Centro azioni |
| `urgency` | `ActionsView.URGENCY_ICON` | l'urgenza di un'azione (2 media, 3 alta) |
| `tone` | `Widgets.TONE_ICONS` | l'esito di una riga di stato |
| `cue` | `Theme.CUE_ICONS` | i segni delle modalità colore (non nella modalità Normale) |
| `community` | `CommunitySettings.ICONS` | le card della pagina Community delle Impostazioni |
| `groupkind`, `groupstyle`, `group` | `GroupsModel.KIND_ICON`, `STYLE_ICON`, `FITS_ICON` | tipo e stile di un gruppo, "adatto a me" |
| `legacy` | `LegacyView.ICONS` | i tipi di voce dei Primati |
| `profile` | `ProfileEditorModel.ICONS` | le parti del profilo pubblico |
| `recruit` | `ProfileEditorModel.STATUS_ICONS` | il badge del reclutamento: aperto, solo alcune classi, chiuso (#395) |
| `activity` | `GuildPageModel.ACTIVITY_ICONS` | le attività della gilda sulla sua pagina pubblica (#397) |
| `progress` | `ProgressView.MODE_ICON` | le modalità dei Progressi |
| `partners` | `PartnersView.MODE_ICON` | le modalità di *Played with* (M19.9) |
| `overtime` | `OverTimeView.MODE_ICON` | le modalità di *Over time* (M19.11) |
| `diary` | `DiaryView.KIND_ICON` | i tipi di voce del *Diary* (M19.13) |
| `todo` | `TodoView.MODE_ICON` | le modalità di *To-do* (M19.14) |
| `reminder` | `TodoView.KIND_ICON` | i tipi di promemoria (M19.14) |
| `timeline` | `OfficersView.TIMELINE_ICONS` | i tipi di evento della Timeline degli ufficiali (#376) |
| `buildctx` | `BuildsShell.CONTEXT_ICONS` | i contenuti delle Build (Raid, PvP, Questing, Dungeons) |
| `quests` | `QuestsView.ICONS` | i segni delle quest |
| `questchip` | `QuestsView.CHIP_ICONS` | i filtri della pagina Quest (issue #383) |
| `rares` | `RaresView.ICONS` | i tipi di avvistamento |
| `role` | `Assets.roleIcons` | i tre ruoli |
| `bankmode` | `BankView.modes` | il menu laterale della Banca |
| `repmode` | `ReputationView.modes` | il menu laterale della Reputazione |
| `action` | `Assets.ACTIONS` | i pulsanti, per chiave del testo |

## 3. Le icone dell'atlante

Una riga per icona di `Media/symbols.tga`, con il nome di Material Symbols (o `dragon`, disegno nostro). L'ultima
colonna elenca ogni posto delle tabelle di §2 che la sceglie; `—` vuol dire che la usano solo le viste o i widget
direttamente, o che è nell'atlante senza uso.

| Icona | Significato | Dove (tabelle di §2) |
|---|---|---|
| `account_balance` | Economia e banca della gilda | `action.SHOP_ASK_BANK`, `nav.economy`, `notice.bank`, `page.bank` |
| `account_tree` | Build di talenti della gilda (alberi salvati) | `action.BUILDS_USE_MINE`, `community.builds`, `notice.builds`, `page.builds` |
| `add` | Nuovo, aggiungi (un elemento nuovo in una lista) | `action.BANKREQ_NEW`, `action.BINGO_NEW`, `action.BL_NEW`, `action.BRD_NEW`, `action.GOAL_NEW`, `action.HANDBOOK_NEW`, `action.LEGACY_NEW`, `action.NEWS_NEW`, `action.POLL_ADD_OPTION`, `action.POLL_NEW`, `action.SANTA_NEW`, `action.TODO_NEW`, `action.TRI_START`, `action.WISH_ADD` |
| `add_circle` | Aggiungi, variante in cerchio (nell'atlante, oggi senza uso) | — |
| `add_shopping_cart` | Aggiungi alla lista della spesa | `action.LVL_ADD_ROUTE`, `action.LVL_ADD_STEP`, `action.SHOP_ADD`, `action.SHOP_ADD_TO_LIST` |
| `analytics` | Statistiche (delle build, di *Played with*); i numeri dell'attività del profilo pubblico (#400) | `page.stats`, `partners.stats`, `profile.numbers` |
| `apparel` | Equipaggiamento | `card.gear`, `notice.gear`, `page.gear` |
| `arrow_back` | Indietro | `action.APP_BACK`, `action.CARD_BACK`, `action.DISC_BACK_LATEST`, `action.HANDBOOK_BACK`, `action.OPS_BACK`, `action.RV_BACK` |
| `arrow_downward` | Freccia giù: ordine decrescente, scendi | — |
| `arrow_upward` | Freccia su: ordine crescente, sali | — |
| `assignment` | Richiesta assegnata, compito; le quest del diario nei Progressi; la candidatura a una gilda: *Apply* e *My applications* (M22.2); un avviso di nuova candidatura (M22.3) | `action.APP_APPLY`, `action.BANKREQ_ASK`, `bankmode.requests`, `notice.apps`, `page.applications`, `page.officers:applications`, `progress.quests` |
| `back_hand` | Rango della banca: mano tesa (BANK-28) | — |
| `backup` | Copia di sicurezza (Backup) | — |
| `ballot` | Sondaggi | `action.ACT_OPEN_POLL`, `notice.polls`, `page.polls` |
| `block` | La lista nera privata di Personal (M19.10): la pagina, la voce del menu e della scheda, il segno su una richiesta; blocca un candidato che manda candidature in massa (M22.3) | `action.APPDESK_BLOCK`, `action.BL_ADD`, `card.blacklist`, `page.blacklist` |
| `bug_report` | Segnala un problema (Feedback) | — |
| `language` | Lingua dell'interfaccia: il pulsante a globo della barra del titolo accanto a Segnala un problema (M23.6b) | — |
| `build` | Destinazione Build e kit delle build | `nav.build`, `notice.buildkit`, `page.build` |
| `calendar_add_on` | Crea un evento | `action.EVENTS_CREATE` |
| `calendar_month` | Calendario, eventi, date | `action.LINEUP_WRITE`, `action.RH_PUSH`, `activity.events`, `home.events`, `page.events`, `profile.activity` |
| `campaign` | Annunci, chiedere a tutta la gilda, pubblicare; in *Find a guild* una gilda arrivata dal catalogo del reame, con la parola *Catalogue* (M24.5) | `action.RECRUIT_BUTTON`, `action.SHOP_ASK_GUILD`, `find.catalog`, `notice.news`, `page.news`, `profile.publish` |
| `cancel` | Annulla una richiesta (della banca); ritira una candidatura, e lo stato *Withdrawn* (M22.2) | `action.APP_WITHDRAW`, `action.BANKREQ_CANCEL` |
| `celebration` | Community; il gioco di ruolo tra le attività della gilda (#397) | `activity.roleplay`, `nav.community`, `page.settings:community` |
| `chat` | Sussurra, scrivi a qualcuno; sussurra al candidato dalla tabella degli ufficiali (M22.3) | `action.APPDESK_REPLY_SEND`, `action.APPDESK_WHISPER`, `action.NEW_WHISPER` |
| `check` | Fatto, approva, conferma una scelta; spunta; la luce *Cleared* di Security, verificato o lecito (M21.5); manda la candidatura confermata (M22.2) | `action.APP_SEND`, `action.AUC_DO_CONFIRM`, `action.BANKREQ_APPROVE`, `action.OPS_MARK_DONE`, `action.ORD_DO_RECEIVED`, `action.SANTA_MARK`, `action.SEASON_SAVE`, `action.TRI_PASSED`, `cue.ok` |
| `check_circle` | Esito riuscito (messaggi di stato); il reclutamento aperto (badge verde, #395) | `recruit.recruiting`, `tone.ok` |
| `checklist` | Lista di cose da fare, requisiti, benvenuto; il *To-do* di Personal (M19.14) | `home.welcome`, `page.actions:inbox`, `page.todo`, `profile.requirements`, `todo.tasks` |
| `chevron_right` | Apri, espandi (chiuso); avanti in un elenco | — |
| `close` | Chiudi, rifiuta, esci; croce dell'errore nella modalità colore; rifiuta una candidatura (M22.3); il reclutamento chiuso (badge rosso, #395) | `action.APPDESK_DECLINE`, `action.BANKREQ_REJECT`, `action.DEMO_EXIT`, `action.TRI_FAILED`, `cue.err`, `recruit.closed` |
| `close_fullscreen` | Rimetti nella finestra (contrario di Stacca) | `action.POP_IN` |
| `construction` | Professioni, ovunque | `activity.professions`, `card.professions`, `diary.profmax`, `groupkind.prof`, `legacy.prof`, `nav.professions` |
| `contacts` | Contatti del membro | `card.contacts` |
| `content_copy` | Copia | — |
| `crown` | Primati (Legacy), raro élite | `community.legacy`, `legacy.ach`, `notice.legacy`, `page.legacy`, `rares.rareelite` |
| `dangerous` | La luce *Meschino* di Security: ottagono con la croce (M21.5) | — |
| `database` | Dati salvati (Impostazioni) | — |
| `delete` | Elimina un contenuto (annunci, build, pagine, quiz…) | `action.BUILDS_REMOVE`, `action.DISC_REMOVE`, `action.GPED_LOGO_REMOVE`, `action.HANDBOOK_DELETE`, `action.KUDOS_DELETE`, `action.KUDOS_DELETE_ALL`, `action.MYCH_DELETE`, `action.NEWS_REMOVE`, `action.ONT_DELETE`, `action.QUIZ_DELETE`, `action.SEC_CLEAR_LABEL`, `action.TODO_REMOVE` |
| `delete_sweep` | Svuota tutti gli avvisi | `action.NOTICE_CLEAR` |
| `diamond` | Gemma; un oggetto epico nel *Diary* di Personal (M19.13); il collezionismo tra le attività della gilda (#397) | `activity.collecting`, `diary.epic` |
| `done_all` | Segna tutto come letto, consegnata | `action.BANKREQ_FULFILL`, `action.HANDBOOK_MARK_ALL`, `action.NEWS_MARK_ALL`, `action.NOTICE_MARK_ALL`, `action.ORD_DO_HANDED` |
| `download` | Aggiornamento disponibile; *Load full profile*: scarica il profilo intero di una gilda del catalogo, con il logo (M24.5) | `action.DISC_LOAD_FULL`, `notice.update` |
| `dragon` | Raid, ovunque (disegno nostro) | `activity.raids`, `buildctx.raid`, `diary.boss`, `groupkind.raid`, `legacy.boss`, `nav.raid`, `page.raid`, `profile.raids` |
| `eco` | Rango della banca: germoglio (BANK-28) | — |
| `edit` | Modifica | `action.BL_EDIT`, `action.BUILDS_EDIT`, `action.GOAL_EDIT`, `action.HANDBOOK_EDIT`, `action.LEGACY_EDIT`, `action.LOOT_CHANGE`, `action.MEN_EDIT`, `action.NEWS_EDIT`, `action.RALLY_CHANGE`, `action.SANTA_EDIT`, `action.TODO_EDIT`, `action.TRI_NOTE_WRITE` |
| `edit_note` | Nota pubblica cambiata nella Timeline (#376) | `timeline.note` |
| `emoji_events` | Season, competitivo | `groupstyle.c`, `page.season` |
| `error` | Errore, urgenza alta | `tone.err`, `urgency.3` |
| `event_available` | Iscriviti, ci sarò | `action.EVENTS_SIGN_UP`, `action.RALLY_COMING` |
| `event_busy` | Non ci sarò, assenza; un personaggio che non entra da un pezzo | `action.EVENTS_DECLINE`, `action.RALLY_NOT_COMING`, `card.absence`, `reminder.idle` |
| `expand_more` | Aperto, comprimi (espanso) | — |
| `explore` | Quest della gilda; il contenuto Questing delle Build | `activity.questing`, `buildctx.level`, `page.quests` |
| `extension` | Addon della gilda | `notice.addons`, `page.addons` |
| `favorite` | Like, cuore, reputazione | `action.KUDOS_LIKE`, `card.likes`, `notice.likes`, `page.reputation`, `repmode.likes` |
| `fiber_manual_record` | Punto, indicatore di stato; la luce verde di Security, attività consueta: cerchio pieno (M21.5) | — |
| `file_export` | Esporta | `action.EXPORT_BUTTON`, `action.SET_BACKUP_EXPORT` |
| `filter_alt` | Filtri; il reclutamento aperto solo ad alcune classi o ruoli (badge giallo, #395) | `questchip.hideGray`, `recruit.selected` |
| `flag` | Obiettivi, traguardi; tipo di gruppo "altro" | `action.GOAL_CREATE`, `groupkind.other`, `notice.goals`, `page.goals` |
| `format_size` | Dimensione dell'interfaccia | — |
| `forum` | Social, contatti, messaggi; la risposta pronta al candidato (M22.3) | `action.APPDESK_REPLY`, `activity.social`, `card.social`, `profile.contact`, `repmode.social` |
| `gavel` | Aste | `action.AUC_DO_SELL`, `action.AUC_START_BUTTON`, `notice.auctions` |
| `grid_view` | Bingo | `bankmode.tabs`, `community.bingo`, `notice.bingo`, `page.bingo` |
| `group` | Destinazione Gruppi, un gruppo, persone | `action.HANDBOOK_WRITERS`, `action.NEWS_WRITERS`, `card.account`, `nav.groups`, `page.groups:mine`, `quests.group` |
| `group_add` | Pubblica un gruppo, recluta; invita il candidato nella gilda (M22.3); entrato nella gilda nella Timeline (#376) | `action.APPDESK_INVITE`, `page.groups:form`, `profile.recruitment`, `timeline.joined` |
| `group_eye` | Cercagruppi, trova un gruppo | `action.QUESTS_FIND_GROUP`, `notice.groups`, `page.groups:list` |
| `group_remove` | Chiudi un gruppo, gruppo uscito; uscito dalla gilda nella Timeline (#376) | `timeline.left` |
| `groups` | Gilda; senza gilda, la destinazione Guilds (le gilde scoperte, Q173): da #529 la barra vi disegna l'illustrazione di Guild Finder (§5) e il glifo resta solo come posto del badge | `nav.guild`, `nav.guilds` |
| `handyman` | Ordini di creazione, chiedi di creare (*Request craft*, #442), posso aiutare | `action.BRD_HELP`, `action.CR_REQUEST`, `action.ORD_MAKE`, `action.ORD_PLACE`, `home.craft`, `notice.orders`, `page.orders` |
| `heart_broken` | Like tolto | — |
| `help` | Aiuto, forse | `action.EVENTS_TENTATIVE` |
| `history` | Storico, revisioni, riepilogo; il *Diary* dei personaggi (M19.13) | `action.HANDBOOK_REVISIONS`, `notice.digest`, `page.diary`, `page.motd` |
| `home` | Home; l'housing tra le attività della gilda (#397) | `activity.housing`, `nav.home` |
| `hourglass_top` | Prove (trial), in attesa, in caricamento (il cercagruppi che chiede alla gilda, #556) | `card.trial`, `notice.trials`, `page.officers:trials` |
| `how_to_vote` | Vota | `action.POLL_VOTE` |
| `hub` | Mappa dei gruppi; il grafo e la pagina *Played with* | `page.partners`, `partners.graph`, `repmode.groups` |
| `inbox` | Posta in arrivo della banca; la posta in scadenza nei promemoria | `action.BANKREQ_GO_INBOX`, `bankmode.inbox`, `reminder.mail` |
| `info` | Informazioni, dettagli | `card.details`, `groupkind.help`, `page.settings:info`, `profile.about` |
| `inventory_2` | Archivio, anche le chiuse o le fatte; ricerca negli oggetti; archivia una candidatura chiusa (M22.3) | `action.APPDESK_ARCHIVE`, `action.APPDESK_UNARCHIVE`, `action.BANKREQ_SHOW_CLOSED`, `action.ORD_SHOW_CLOSED`, `action.TODO_SHOW_DONE`, `page.search` |
| `kid_star` | Badge dei like | — |
| `link` | Collegamento | — |
| `list` | Elenco, roster, gilde scoperte | `page.discovered`, `page.roster`, `partners.guildmates` |
| `list_alt` | Catalogo delle ricette | `page.professions` |
| `local_cafe` | Gruppo rilassato | `groupstyle.r` |
| `location_on` | Raduni, luogo | `action.RALLY_CALL`, `notice.rally`, `page.rallies`, `questchip.byZone` |
| `lock` | Bloccato; un'incursione salvata nei promemoria (M19.14); il tracker delle professioni con il posto bloccato (#419) | `reminder.lockout` |
| `lock_open` | Sbloccato: il tracker delle professioni si può spostare (#419) | — |
| `manage_search` | Scansiona i prezzi | `action.SHOP_SCAN` |
| `medical_services` | Ruolo guaritore (sempre pieno; vuoto solo per un posto libero nelle modalità di visione dei colori, ui-style §9.10) | `role.healer` |
| `menu_book` | Manuale, catalogo, pagine da leggere | `action.CAT_BUTTON`, `action.RAID_LOOT_PAGE`, `action.RV_CAT_ALL`, `card.onotes`, `groupkind.quest`, `home.recipes`, `notice.handbook`, `page.handbook` |
| `military_tech` | Reputazioni dei Progressi e Osannato nel *Diary*; badge | `diary.exalted`, `progress.reps` |
| `money_bag` | Rango della banca: sacco di monete (BANK-28) | — |
| `notifications` | Avvisi; i promemoria del *To-do* (M19.14) | `action.SET_TOAST_SAMPLE`, `notice.other`, `page.actions:notices`, `todo.reminders` |
| `notifications_off` | Silenzia gli avvisi | — |
| `open_in_new` | Apri altrove, Stacca | `action.EVENTS_OPEN_GAME`, `action.FDCP_OPEN`, `action.OPS_OPEN_GUILD`, `action.POP_OUT`, `action.TRK_OPEN` |
| `paid` | Monete, valute, punti FDCP | `bankmode.money`, `card.fdcp`, `overtime.gold`, `progress.currencies` |
| `palette` | Colori, tema | — |
| `park` | Alberi dei talenti | `page.talents` |
| `pending_actions` | Coda delle azioni degli ufficiali | `page.officers:queue` |
| `person` | Personale, io, solo le mie | `action.BANKREQ_ONLY_MINE`, `nav.personal`, `notice.personal`, `page.characters`, `questchip.mine` |
| `person_add` | Aggiungi un amico o un contatto | — |
| `person_cancel` | Rifiuta una richiesta di gruppo | — |
| `person_check` | Invita, accetta, adatto a me | `action.GRP_ACCEPT`, `action.ORD_DO_ACCEPT`, `group.fits`, `questchip.suited` |
| `person_off` | Togli o nascondi una persona (mentori, schieramento, personaggi), inattivi; toglie il blocco a un candidato (M22.3) | `action.APPDESK_UNBLOCK`, `action.BL_REMOVE`, `action.LINEUP_REMOVE`, `action.MEN_REMOVE`, `action.MYCH_HIDE`, `page.officers:inactive` |
| `person_search` | Cerca una persona: suggerisci, scopri la gilda di un giocatore (Discover) | `action.APP_ASK_NOW`, `action.DISC_ASK_TARGET`, `page.discover`, `repmode.new` |
| `push_pin` | Fissa in cima | — |
| `quiz` | Quiz | `community.quiz`, `notice.quiz`, `page.quiz` |
| `radio_button_unchecked` | La luce grigia di Security, dati insufficienti: cerchio vuoto (M21.5) | — |
| `receipt_long` | Registro della banca | `bankmode.log` |
| `redeem` | Secret Santa, regali | `community.santa`, `notice.santa`, `page.santa` |
| `refresh` | Aggiorna, ripristina, giornaliera; manda di nuovo una candidatura tramite un altro membro (review M-12) | `action.APP_SEND_AGAIN`, `action.COLUMNS_RESET`, `action.DISC_F_RESET`, `action.GRP_UPDATE`, `action.PAGE_REFRESH`, `action.ROSTER_CLEAR`, `action.SET_RESTORE`, `action.SET_TOAST_RESET`, `action.TIERS_RESET`, `quests.daily` |
| `remove` | Meno (nell'atlante, oggi senza uso nelle tabelle) | — |
| `remove_shopping_cart` | Togli dalla lista della spesa | `action.SHOP_REMOVE` |
| `report` | La luce rossa di Security, attività insolita: ottagono (M21.5) | — |
| `save` | Salva | `action.ABS_SAVE`, `action.BINGO_SAVE_CARD`, `action.BL_SAVE`, `action.BUILDS_SAVE`, `action.GPED_LOGO_SAVE`, `action.HANDBOOK_SAVE`, `action.LEGACY_SAVE`, `action.MEN_SAVE`, `action.QUIZ_SAVE`, `action.SANTA_SAVE`, `action.SEASON_SAVE_NOTE`, `action.SEC_SAVE_LABEL`, `action.SET_SAVE`, `action.TODO_SAVE` |
| `savings` | Rango della banca: salvadanaio (BANK-28) | — |
| `schedule` | Orari, tempi, disponibilità | `page.availability`, `page.timers`, `overtime.played` |
| `school` | Mentori, guide, imparare | `action.MEN_OFFER`, `card.mentors`, `groupstyle.l`, `notice.mentors`, `page.guides`, `page.mentors` |
| `search` | Cerca; cerca in tutte le professioni (#452); la ricerca globale, *Search all* nella barra del titolo e in fondo alla riga delle schede (#486) | `action.CAT_SEARCH_ALL`, `action.GSK_BUTTON` |
| `security` | Sicurezza della gilda: la pagina Security degli ufficiali e la sua sezione nella scheda del membro (M21.5) | `card.security`, `page.officers:security` |
| `select_all` | Seleziona tutto | `action.BACKUP_SELECT`, `action.DIAG_SELECT` |
| `send_money` | Donazioni alla banca (proprietario, 2026-12-01) | `bankmode.donations` |
| `sensors` | Filtro: in linea | `action.CR_ONLINE_ONLY`, `action.FILTER_ONLINE`, `questchip.online` |
| `settings` | Impostazioni | `nav.settings` |
| `share` | Condividi | `action.BINGO_ASK_YES`, `action.RARES_SHARE`, `action.RARES_SHARE_TARGET`, `page.settings:share` |
| `shield` | Ruolo tank (sempre pieno, come `medical_services`); identità del profilo | `profile.identity`, `role.tank` |
| `shield_person` | Ufficiali, ovunque | `legacy.officer`, `nav.officers`, `notice.officer` |
| `show_chart` | Andamenti nel tempo: la pagina *Over time* di Personal (M19.11) | `page.overtime` |
| `shopping_bag` | Farm nei tipi di gruppo; le borse quasi piene nei promemoria | `groupkind.farm`, `reminder.bags` |
| `shopping_cart` | Lista della spesa | `action.SHOP_TITLE`, `page.shopping` |
| `shopping_cart_off` | Svuota la lista della spesa | `action.SHOP_CLEAR` |
| `skull` | Dungeon, boss del mondo | `activity.dungeons`, `buildctx.dungeon`, `groupkind.dungeon`, `rares.worldboss` |
| `south_east` | Maniglia di ridimensionamento | — |
| `star` | Élite, ovunque; preferito, principale | `action.SET_MAIN_CHOOSE`, `groupkind.elite`, `legacy.max`, `questchip.group`, `quests.elite`, `rares.elite` |
| `storefront` | Mercato, bacheca; il commercio tra le attività della gilda (#397) | `activity.trading`, `card.market`, `notice.board`, `page.market` |
| `switch_account` | Filtro: per account | `action.FILTER_GROUPED` |
| `swap_vert` | Cambio di rango nella Timeline (#376) | `timeline.rank` |
| `swords` | Ruolo danni (sempre pieno, come `medical_services`); PvP | `activity.battlegrounds`, `activity.worldpvp`, `buildctx.pvp`, `groupkind.pvp`, `role.damage` |
| `timeline` | Registro roster (Timeline) | `card.timeline`, `page.officers:timeline` |
| `trending_up` | Livellamento, progressi; un livello raggiunto nel *Diary* e nella Timeline (#376) | `activity.leveling`, `diary.levelup`, `page.levelling`, `page.progress`, `timeline.levelup` |
| `tune` | Opzioni, regolazioni; la riga di configurazione della gilda nel Centro azioni (#451) | `action.INA_TIERS`, `action.LVL_OPTIONS`, `home.setup`, `page.settings:settings` |
| `upload` | Carica (nell'atlante, oggi senza uso) | — |
| `upload_file` | Importa | `action.BK_IMPORT`, `action.RH_BOX_IMPORT`, `action.RH_IMPORT_BUTTON`, `action.SET_BACKUP_IMPORT` |
| `view_column` | Colonne | — |
| `visibility` | Mostra, anteprima; avvistamenti dei rari, ovunque | `action.HANDBOOK_PREVIEW`, `action.MYCH_SHOW`, `action.MYCH_SHOW_HIDDEN`, `action.OPS_REVIEW`, `community.rares`, `notice.rares`, `page.rares`, `rares.rare` |
| `volunteer_activism` | Kudos, ovunque (il cuore `favorite` resta ai like; le Donazioni della banca hanno `send_money`) | `notice.kudos`, `page.kudos` |
| `warning` | Attenzione, urgenza media; la luce gialla di Security, da guardare: triangolo (M21.5); una candidatura aperta negli ultimi 7 giorni (#507) | `cue.warn`, `tone.warn`, `urgency.2` |
| `workspace_premium` | Profilo pubblico della gilda (editor degli ufficiali, vista dei membri) | `page.officers:profile`, `page.profile` |

## 4. Eccezioni

Un nome di questa lista ha più di un'icona. Il test fallisce per ogni altro nome con due icone, e per un nome di questa
lista che ne ha di nuovo una sola.

### 4.1 Volute

- `groups`: la destinazione Gruppi è `group`, gli avvisi del cercagruppi `group_eye` (proprietario, 2026-11-30, §9.10), la
  mappa dei gruppi nel menu della Reputazione `hub`.
- `inbox`: la lista delle cose da fare in Home è `checklist`, la posta in arrivo della Banca `inbox`.
- `ok`: la riga di stato riuscita ha `check_circle`, il segno della modalità colore `check`. Una riga di tooltip `ok`,
  `warn` o `err` ha l'icona della riga di stato (`check_circle`, `warning`, `error`; #391); la casella di un filtro acceso
  ha la spunta `check` (#390).
- `err`: la riga di stato e l'urgenza alta hanno `error`, il segno della modalità colore la croce `close`.
- `professions`: la destinazione e la sezione del membro sono `construction`, la pagina del catalogo delle ricette
  `list_alt`.
- `settings`: la destinazione è `settings`, la sua pagina di regolazioni `tune`.
- `quests`: le quest della gilda sono `explore`, le quest del diario nei Progressi `assignment`.
- `add`: *Add* nella lista della spesa ha il carrello (`add_shopping_cart`, proprietario, 2026-11-30), altrove `add`.
- `update`: l'avviso di una versione nuova è `download`, *Update* di un gruppo `refresh`.
- `other`: l'avviso senza modulo è `notifications`, il tipo di gruppo "altro" `flag`.
- `remove`: *Remove* ha tre icone per tre cose (proprietario, 2026-12-01): `delete` per un contenuto, `person_off` per
  una persona, `remove_shopping_cart` nella lista della spesa.

### 4.2 Da decidere (proprietario)

Nessuno. Le scelte del 2026-12-01 (proprietario): `raid` → `dragon`, `elite` → `star`, `rares` → `visibility` (il
tipo di avvistamento "raro" compreso; `skull` resta a dungeon e boss del mondo), `officer` → `shield_person`, `prof` →
`construction`, `kudos` → `volunteer_activism`, *Remove* come in §4.1. Un nome nuovo con due icone senza motivo va qui
finché il proprietario non sceglie.

## 5. Il logo

Il **logo** di Azeroth Accord (`Media/logo_64`, `logo_256`) non è un'icona dell'atlante: dice «Azeroth Accord» e nient'altro, e nessun'altra cosa lo usa. È l'icona del **pulsante della minimappa** e dell'**oggetto broker** (#451), dello scomparto degli addon (`## IconTexture` del TOC), della scheda Accord della finestra della gilda, della barra del titolo e della pagina Info. Il pulsante della minimappa è quello di LibDBIcon, con il bordo del gioco: nessun file nuovo.

L'**icona di Guild Finder** (`Media/guild_finder_128`, `guild_finder_64`; issue #529) non è un'icona dell'atlante né il logo: è l'illustrazione fornita dal proprietario (una torre con tre stendardi su verde acqua scuro, sorgente `assets/guild-finder-icon.webp`, fuori dal pacchetto), ritagliata a cerchio con il bordo morbido da `tools/make_media.py` perché si legga alle piccole misure. Dice «Guild Finder: trova una gilda» e si usa solo per chi **non ha gilda**: è l'icona della destinazione **Guilds** della barra ridotta (al posto del glifo `groups`, che resta nella tabella sopra per la gilda e come posto del badge) e la faccia dell'**icona sullo schermo** senza gilda ([SPEC-25 §9.4](SPEC-25-guild-discovery.md#94-licona-sullo-schermo-529)). È un'immagine con i suoi colori: non si tinge mai, in nessun tema e in nessun modo per i colori. La faccia degli ufficiali della stessa icona sullo schermo è lo **stemma della gilda** in miniatura (dati della gilda, non un'icona).
