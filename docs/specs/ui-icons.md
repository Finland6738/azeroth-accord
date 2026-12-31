# Icons: one name, one icon

> Owner's rule (2026-12-01): **the same word has the same icon everywhere in the addon.** This file is the reference for
> every icon of the atlas, with its meaning and every place in the code that picks it. It completes
> [ui-style §9.10](ui-style.md#910-icons-material-symbols-owner-2026-11-27) (where the icons come from, sizes,
> filled and outlined) and [§9.11](ui-style.md#911-navigation-two-levels-owner-2026-11-27) (the destinations).
> `Tests/test_icon_rules.lua` reads this file and fails when the code and the file do not say the same thing.

## 1. The rule

- **One name, one icon.** A name is the key of an icon table (`rares`, `kudos`, `raid`…) or the English text of a
  button (*Remove*, *Add*…). If the same name appears in two places, it has the same icon. The only exceptions are
  those in §4, each with its reason.
- **One icon, one meaning.** Before using an icon for something new, look at §3: if the icon already says something
  else, pick another one; if the thing already has an icon, use that one.
- A button's icons come from the `Assets.ACTIONS` table (text key → icon); those of pages, notices, cards and filters
  come from the tables listed in §2. An icon picked outside these tables (an `icon = "…"` in a view) follows the same
  meaning as §3.
- An icon is added or changed **in the same PR** in three places: the atlas (`tools/make_icons.py` and the lists in
  `UI/Assets.lua`), the code table, and the row in §3 (plus §4 if a wanted exception arises).

## 2. The code tables

| Prefix | Table | What it picks |
|---|---|---|
| `nav` | `Shell.DESTINATIONS` | the destinations of the rail |
| `page` | `Shell.PAGE_ICONS` | the pages, in the menu at the side and on the tabs (`view` or `view:page`) |
| `notice` | `Toast.ICONS`, `Toast.FALLBACK_ICON` (`notice.other`) | the notices of the modules |
| `card` | `MemberCard.SECTION_ICONS` | the sections of the member card |
| `home` | `ActionsView.MODULE_ICONS` | the modules of the Action Centre |
| `urgency` | `ActionsView.URGENCY_ICON` | the urgency of an action (2 medium, 3 high) |
| `tone` | `Widgets.TONE_ICONS` | the outcome of a status row |
| `cue` | `Theme.CUE_ICONS` | the marks of the colour modes (not in Normal mode) |
| `community` | `CommunitySettings.ICONS` | the cards of the Settings Community page |
| `groupkind`, `groupstyle`, `group` | `GroupsModel.KIND_ICON`, `STYLE_ICON`, `FITS_ICON` | kind and style of a group, "fits me" |
| `legacy` | `LegacyView.ICONS` | the entry types of the Legacy records |
| `profile` | `ProfileEditorModel.ICONS` | the parts of the public profile |
| `recruit` | `ProfileEditorModel.STATUS_ICONS` | the recruitment badge: open, only some classes, closed (#395) |
| `activity` | `GuildPageModel.ACTIVITY_ICONS` | the guild's activities on its public page (#397) |
| `progress` | `ProgressView.MODE_ICON` | the modes of Progress |
| `partners` | `PartnersView.MODE_ICON` | the modes of *Played with* (M19.9) |
| `overtime` | `OverTimeView.MODE_ICON` | the modes of *Over time* (M19.11) |
| `diary` | `DiaryView.KIND_ICON` | the entry types of the *Diary* (M19.13) |
| `todo` | `TodoView.MODE_ICON` | the modes of *To-do* (M19.14) |
| `reminder` | `TodoView.KIND_ICON` | the reminder types (M19.14) |
| `timeline` | `OfficersView.TIMELINE_ICONS` | the event types of the officers' Timeline (#376) |
| `buildctx` | `BuildsShell.CONTEXT_ICONS` | the contents of the Builds (Raid, PvP, Questing, Dungeons) |
| `quests` | `QuestsView.ICONS` | the marks of the quests |
| `questchip` | `QuestsView.CHIP_ICONS` | the filters of the Quest page (issue #383) |
| `rares` | `RaresView.ICONS` | the sighting types |
| `role` | `Assets.roleIcons` | the three roles, chosen by hand |
| `talentrole` | `Assets.talentIcons` | the five roles by a member's talents: the Roster and the member card (M40.1) |
| `bankmode` | `BankView.modes` | the side menu of the Bank |
| `repmode` | `ReputationView.modes` | the side menu of Reputation |
| `marketmode` | `MarketView.modes` | the views of the Market in the menu of pages (#755) |
| `event` | `ScheduleView.ICONS` | the answers to a guild event, official or a member's run (M32.4) |
| `attendance` | `AttendanceModel.ICONS` | the five states of a player in the attendance of an official event (M32.8) |
| `state` | `RecordState.ICONS` | what the new sync engine knows of a record (M30.4) |
| `action` | `Assets.ACTIONS` | the buttons, by text key |

## 3. The atlas icons

One row per icon of `Media/symbols.tga`, with the Material Symbols name (or `dragon` and `bow`, our own drawings). The last
column lists every place of the §2 tables that picks it; `—` means that only the views or widgets use it directly, or
that it is in the atlas without use.

| Icon | Meaning | Where (tables of §2) |
|---|---|---|
| `account_balance` | Guild economy and bank | `action.SHOP_ASK_BANK`, `nav.economy`, `notice.bank`, `page.bank` |
| `account_tree` | The guild's talent builds (saved trees) | `action.BUILDS_USE_MINE`, `community.builds`, `notice.builds`, `page.builds` |
| `add` | New, add (a new item in a list) | `action.BANKREQ_NEW`, `action.BINGO_NEW`, `action.BL_NEW`, `action.BRD_NEW`, `action.CW_ADD`, `action.GOAL_NEW`, `action.HANDBOOK_NEW`, `action.KEY_MAKE_NOW`, `action.KEY_NEW`, `action.LEGACY_NEW`, `action.NEWS_NEW`, `action.POLL_ADD_OPTION`, `action.POLL_NEW`, `action.SANTA_NEW`, `action.TODO_NEW`, `action.TRI_START`, `action.WISH_ADD` |
| `add_circle` | Add, circled variant (in the atlas, unused today) | — |
| `add_shopping_cart` | Add to the shopping list | `action.LVL_ADD_ROUTE`, `action.LVL_ADD_STEP`, `action.SHOP_ADD`, `action.SHOP_ADD_TO_LIST` |
| `analytics` | Statistics (of the builds, of *Played with*, of what the guild asks for in the Market's *Demand*, #755); the activity numbers of the public profile (#400) | `marketmode.demand`, `page.stats`, `partners.stats`, `profile.numbers` |
| `apparel` | Equipment | `card.gear`, `notice.gear`, `page.gear` |
| `arrow_back` | Back | `action.APP_BACK`, `action.CARD_BACK`, `action.DISC_BACK_LATEST`, `action.EVL_BACK`, `action.EVT_BACK`, `action.HANDBOOK_BACK`, `action.OPS_BACK`, `action.RV_BACK` |
| `arrow_downward` | Down arrow: descending order, go down | — |
| `arrow_upward` | Up arrow: ascending order, go up | — |
| `assignment` | Assigned request, task; the diary quests in Progress; the application to a guild: *Apply* and *My applications* (M22.2); a new-application notice (M22.3) | `action.APP_APPLY`, `action.BANKREQ_ASK`, `bankmode.requests`, `notice.apps`, `page.applications`, `page.officers:applications`, `progress.quests` |
| `back_hand` | Bank rank: open hand (BANK-28) | — |
| `backup` | Backup copy (Backup) | — |
| `ballot` | Polls | `action.ACT_OPEN_POLL`, `notice.polls`, `page.polls` |
| `block` | Personal's private blacklist (M19.10): the page, the menu and card entry, the mark on a request; the Guild's *Guild blacklist* page (M33.2), its box and notices, the mark on an application (M33.3); blocks a candidate who sends applications in bulk (M22.3) | `action.APPDESK_BLOCK`, `action.BL_ADD`, `card.blacklist`, `notice.gblacklist`, `page.blacklist`, `page.gblacklist` |
| `bookmark` | A template of the guild events: a saved form, everything but the day (M32.10) | `action.EVT_AS_TEMPLATE`, `action.RPT_NEW_TEMPLATE` |
| `bow` | Ranged damage by the talents, in the Roster and on the member card (our own drawing, always filled; M40.1) | `talentrole.ranged` |
| `bug_report` | Report a problem (Feedback) | — |
| `language` | Interface language: the globe button of the title bar next to Report a problem (M23.6b) | — |
| `build` | Builds destination and build kits | `nav.build`, `notice.buildkit`, `page.build` |
| `calendar_add_on` | Create an event; make the event from a Raid-Helper paste (M32.11) | `action.EVENTS_CREATE`, `action.RHE_MAKE` |
| `calendar_month` | Calendar, events, dates; the Events destination of the rail (id `groups`, owner, 2026-12-19); the page *Schedule* (M32.4); the notices of the guild events (M32.7a). The old page Events and its *Write to calendar* left with M32.7b | `activity.events`, `home.events`, `nav.groups`, `notice.events`, `page.schedule`, `profile.activity` |
| `campaign` | Announcements, asking the whole guild, publishing; in *Find a guild* a guild that came from the realm catalogue, with the word *Catalogue* (M24.5); the button of the Info page that shows the news of the releases again (#753) (*Publish* a guild event, M32.5) | `action.EVTF_PUBLISH`, `action.RECRUIT_BUTTON`, `action.RN_SHOW`, `action.SHOP_ASK_GUILD`, `find.catalog`, `notice.news`, `page.news`, `profile.publish` |
| `cancel` | Cancel a request (of the bank); withdraw an application, and the *Withdrawn* state (M22.2); take a key back (M30.4); take a note back from the guild's blacklist (M33.2) (cancel a guild event, with a reason, M32.5) (end a repeat of the guild events: its evenings with sign-ups are cancelled, M32.10) | `action.APP_WITHDRAW`, `action.BANKREQ_CANCEL`, `action.EVT_CANCEL_EVENT`, `action.GBL_TAKE_BACK`, `action.KEY_TAKE_BACK`, `action.RPT_END` |
| `celebration` | Community; roleplay among the guild's activities (#397) | `activity.roleplay`, `nav.community`, `page.settings:community` |
| `chat` | Whisper, write to someone; whisper the candidate from the officers' table (M22.3) | `action.APPDESK_REPLY_SEND`, `action.APPDESK_WHISPER`, `action.NEW_WHISPER` |
| `check` | Done, approve, confirm a choice; tick; Security's *Cleared* light, verified or lawful (M21.5); sends the confirmed application (M22.2); *Keep this one* and *Accept the change* in *To review* (M30.4); *Present* in the attendance of a guild event, and the button that confirms it (M32.8) | `action.APP_SEND`, `action.AUC_DO_CONFIRM`, `action.BANKREQ_APPROVE`, `action.EVA_CONFIRM`, `action.KEY_USE`, `action.OPS_MARK_DONE`, `action.ORD_DO_RECEIVED`, `action.REV_ACCEPT`, `action.REV_KEEP`, `action.SANTA_MARK`, `action.SEASON_SAVE`, `action.TRI_PASSED`, `attendance.present`, `cue.ok` |
| `check_circle` | Successful outcome (status messages); open recruitment (green badge, #395) | `recruit.recruiting`, `tone.ok` |
| `checklist` | To-do list, requirements, welcome; Personal's *To-do* (M19.14); the player's own check before a pull (#516) | `home.welcome`, `notice.prepull`, `page.actions:inbox`, `page.todo`, `profile.requirements`, `todo.tasks` |
| `chevron_left` | Back in a list: the month before in the month of the guild events (M32.12a) | `action.EVM_PREV` |
| `chevron_right` | Open, expand (closed); forward in a list; the month after in the month of the guild events (M32.12a); the button that opens the menu of pages, and, mirrored, closes it (#755); the button at the top of the rail that shows the names beside the icons, and, mirrored, hides them (#845) | `action.EVM_NEXT` |
| `close` | Close, decline, leave; the error cross in the colour mode; decline an application (M22.3); closed recruitment (red badge, #395); *Leave it out* in *To review* (M30.4); *Did not come* in the attendance of a guild event (M32.8) | `action.APPDESK_DECLINE`, `action.BANKREQ_REJECT`, `action.DEMO_EXIT`, `action.REV_REFUSE`, `action.TRI_FAILED`, `attendance.missing`, `cue.err`, `recruit.closed` |
| `close_fullscreen` | Put back in the window (opposite of Detach) | `action.POP_IN` |
| `construction` | Professions, everywhere | `activity.professions`, `card.professions`, `diary.profmax`, `groupkind.prof`, `legacy.prof`, `nav.professions` |
| `contacts` | The member's contacts | `card.contacts` |
| `content_copy` | Copy (an event is duplicated for another week, M32.5) | `action.EVT_DUPLICATE`, `action.KEY_ADDRESS` |
| `crown` | Legacy records, rare elite | `community.legacy`, `legacy.ach`, `notice.legacy`, `page.legacy`, `rares.rareelite` |
| `dangerous` | Security's *Mean* light: octagon with a cross (M21.5) | — |
| `database` | Saved data (Settings); a record that is only on this computer (M30.4) | `state.here` |
| `delete` | Delete a content item (announcements, builds, pages, quizzes…); an officer takes a note off the guild's blacklist, and *Taken off* (M33.3) (a guild event without sign-ups, M32.5) (a template of the guild events, M32.10) (the auction house scans, M35.9) | `action.BUILDS_REMOVE`, `action.CW_REMOVE`, `action.DISC_REMOVE`, `action.EVT_DELETE`, `action.GBL_TAKE_OFF`, `action.GPED_LOGO_REMOVE`, `action.HANDBOOK_DELETE`, `action.KUDOS_DELETE`, `action.KUDOS_DELETE_ALL`, `action.MYCH_DELETE`, `action.NEWS_REMOVE`, `action.ONT_DELETE`, `action.QUIZ_DELETE`, `action.RPT_DELETE`, `action.SEC_CLEAR_LABEL`, `action.SET_AH_DELETE`, `action.TODO_REMOVE` |
| `delete_sweep` | Clear all notices; empty the line-up of a guild event (M32.6) | `action.EVL_CLEAR`, `action.NOTICE_CLEAR` |
| `difference` | Two versions of one record, and the officers' page *To review* that chooses between them (new sync engine, M30.4) | `page.officers:toreview`, `state.conflict` |
| `diamond` | Gem; an epic item in Personal's *Diary* (M19.13); collecting among the guild's activities (#397); the account's collections in Personal (#526) | `activity.collecting`, `diary.epic`, `page.collections` |
| `done_all` | Mark everything as read, handed over | `action.BANKREQ_FULFILL`, `action.HANDBOOK_MARK_ALL`, `action.NEWS_MARK_ALL`, `action.NOTICE_MARK_ALL`, `action.ORD_DO_HANDED` |
| `download` | Update available; *Load full profile*: downloads the whole profile of a catalogue guild, with the logo (M24.5); *Get it*: the newer scan of an auction house from the guild (M35.6) | `action.AHP_GET`, `action.DISC_LOAD_FULL`, `notice.update` |
| `dragon` | Raid, everywhere (our own drawing) | `activity.raids`, `buildctx.raid`, `diary.boss`, `groupkind.raid`, `legacy.boss`, `nav.raid`, `page.raid`, `profile.raids`, `progress.raids` |
| `eco` | Bank rank: sprout (BANK-28) | — |
| `edit` | Edit (a guild event; a new day or start moves it, M32.5) (a template or a repeat of the guild events, M32.10) | `action.BL_EDIT`, `action.BUILDS_EDIT`, `action.EVT_EDIT`, `action.GOAL_EDIT`, `action.HANDBOOK_EDIT`, `action.LEGACY_EDIT`, `action.LOOT_CHANGE`, `action.MEN_EDIT`, `action.NEWS_EDIT`, `action.RALLY_CHANGE`, `action.RPT_EDIT`, `action.SANTA_EDIT`, `action.TODO_EDIT`, `action.TRI_NOTE_WRITE` |
| `edit_note` | Public note changed in the Timeline (#376) | `timeline.note` |
| `emoji_events` | Season, competitive | `groupstyle.c`, `page.season` |
| `error` | Error, high urgency | `tone.err`, `urgency.3` |
| `event_available` | Sign up, I'll be there; *Coming* to a guild event (M32.4) | `action.RALLY_COMING`, `event.coming` |
| `event_busy` | I won't be there, absence; a character that has not logged in for a while; *Not coming* and *Withdrawn* on a guild event (M32.4); *Excused* in the attendance (M32.8) | `action.RALLY_NOT_COMING`, `attendance.excused`, `card.absence`, `event.absent`, `reminder.idle` |
| `event_repeat` | A repeat of the guild events: the page *Templates and repeats*, a new repeat, going on (M32.10) | `action.RPT_GO_ON`, `action.RPT_NEW_REPEAT`, `page.repeats` |
| `expand_more` | Open, collapse (expanded); an open category of the menu of pages (#755) | — |
| `explore` | Guild quests; the Questing content of the Builds | `activity.questing`, `buildctx.level`, `page.quests` |
| `extension` | The guild's addons; the header of the Roster's *Addon* column, in place of the word | `notice.addons`, `page.addons` |
| `fact_check` | The attendance of the guild events, for officers: its page, and the button on the card of an official event (M32.8) | `action.OFF_PAGE_ATTENDANCE`, `page.officers:attendance` |
| `favorite` | Like, heart, reputation | `action.KUDOS_LIKE`, `card.likes`, `notice.likes`, `page.reputation`, `repmode.likes` |
| `fiber_manual_record` | Dot, status indicator; Security's green light, usual activity: filled circle (M21.5); the Roster's Addon dot, green, yellow, red or white ([SPEC-05 §1.1](SPEC-05-roster-alts-contacts.md)) | — |
| `file_export` | Export | `action.EXPORT_BUTTON`, `action.SET_BACKUP_EXPORT` |
| `filter_alt` | Filters (the Filter menu of the auction house page, M35.7); recruitment open only to some classes or roles (yellow badge, #395) | `action.AHP_FILTER`, `questchip.hideGray`, `recruit.selected` |
| `flag` | Goals, milestones; the "other" group type | `action.GOAL_CREATE`, `groupkind.other`, `notice.goals`, `page.goals` |
| `format_size` | Interface size | — |
| `forum` | Social, contacts, messages; the ready-made reply to the candidate (M22.3); *From Discord*, said on Discord and not answered in Accord yet (M32.11) | `action.APPDESK_REPLY`, `activity.social`, `card.social`, `event.discord`, `notice.words`, `profile.contact`, `repmode.social` |
| `gavel` | Auctions: the guild's own and the game's auction house | `action.AUC_DO_SELL`, `action.AUC_START_BUTTON`, `notice.auctions`, `page.auctionhouse` |
| `grid_view` | Bingo | `bankmode.tabs`, `community.bingo`, `notice.bingo`, `page.bingo` |
| `group` | A group, people; a member's run (M32.4) (who creates guild events, M32.5; the line-up of a guild event, M32.6) | `action.EVL_TITLE`, `action.EVT_RANKS`, `action.HANDBOOK_WRITERS`, `action.NEWS_WRITERS`, `card.account`, `event.run`, `page.groups:mine`, `quests.group` |
| `group_add` | Publish a group, recruit; invite the candidate to the guild (M22.3); joined the guild in the Timeline (#376) (*Make the group* of a member run, M32.5) | `action.APPDESK_INVITE`, `action.EVT_MAKE_GROUP`, `page.groups:form`, `profile.recruitment`, `timeline.joined` |
| `group_eye` | Group finder, find a group | `action.QUESTS_FIND_GROUP`, `notice.groups`, `page.groups:list` |
| `group_remove` | Close a group, a group that has left; left the guild in the Timeline (#376) | `timeline.left` |
| `groups` | Guild; without a guild, the Guilds destination (the discovered guilds, Q173): since #529 the rail draws the Guild Finder illustration there (§5) and the glyph stays only as the place of the badge; a player of the guild's blacklist who is *In the guild now* (officers, M33.3) | `nav.guild`, `nav.guilds` |
| `handyman` | Craft orders, ask for a craft (*Request craft*, #442), I can help | `action.BRD_HELP`, `action.CR_REQUEST`, `action.ORD_MAKE`, `action.ORD_PLACE`, `home.craft`, `notice.orders`, `page.orders` |
| `heart_broken` | Like removed | — |
| `help` | Help, maybe; *Tentative* on a guild event (M32.4) | `event.tentative` |
| `history` | History, revisions, summary; the characters' *Diary* (M19.13) | `action.HANDBOOK_REVISIONS`, `notice.digest`, `page.diary`, `page.motd` |
| `home` | Home; housing among the guild's activities (#397) | `activity.housing`, `nav.home` |
| `hourglass_top` | Trials, waiting, loading (the group finder that asks the guild, #556); a newer version that is still to come (M30.4); the reserve of a guild event (M32.4) | `card.trial`, `event.reserve`, `notice.trials`, `page.officers:trials`, `state.missing` |
| `how_to_vote` | Vote | `action.POLL_VOTE` |
| `hub` | Map of the groups; the graph and the *Played with* page | `page.partners`, `partners.graph`, `repmode.groups` |
| `inbox` | The Bank's inbox; mail about to expire in the reminders | `action.BANKREQ_GO_INBOX`, `bankmode.inbox`, `reminder.mail` |
| `info` | Information, details | `card.details`, `groupkind.help`, `page.settings:info`, `profile.about` |
| `inventory_2` | Archive, also the closed or done ones; search in the items; archive a closed application (M22.3) | `action.APPDESK_ARCHIVE`, `action.APPDESK_UNARCHIVE`, `action.BANKREQ_SHOW_CLOSED`, `action.ORD_SHOW_CLOSED`, `action.TODO_SHOW_DONE`, `page.search` |
| `key` | The keys of the new sync engine: the page *Key* of Settings (M30.4) and the Guild Master's page *Officers' keys* | `page.settings:key`, `page.settings:officerkeys` |
| `kid_star` | Likes badge | — |
| `link` | Link; the officers' list of account links to check (#520); match a Discord name to a member by hand (M32.11) | `action.RH_MATCH`, `page.officers:accounts` |
| `list` | List, roster, discovered guilds | `page.discovered`, `page.roster`, `partners.guildmates` |
| `list_alt` | Recipe catalogue | `page.professions` |
| `local_cafe` | Relaxed group | `groupstyle.r` |
| `location_on` | Rallies, place | `action.RALLY_CALL`, `notice.rally`, `page.rallies`, `questchip.byZone` |
| `lock` | Locked; a saved raid lockout in the reminders (M19.14); the professions tracker with its position locked (#419); **only you see it**: a blacklist entry that is not shared with the guild, and the button *Only for me* (M33.2) (close the sign-ups of a guild event by hand, M32.5) | `action.BL_ONLY_ME`, `action.EVT_CLOSE_SIGNUPS`, `blacklist.private`, `reminder.lockout` |
| `lock_open` | Unlocked: the professions tracker can be moved (#419) (open the sign-ups of a guild event again, M32.5) | `action.EVT_REOPEN` |
| `manage_search` | Scan the prices | `action.SHOP_SCAN` |
| `medical_services` | Healer role (always filled; outlined only for a free slot in the colour-vision modes, ui-style §9.10) | `role.healer`, `talentrole.healer` |
| `menu_book` | Handbook, catalogue, pages to read | `action.CAT_BUTTON`, `action.RAID_LOOT_PAGE`, `action.RV_CAT_ALL`, `card.onotes`, `groupkind.quest`, `home.recipes`, `notice.handbook`, `page.handbook` |
| `mouse` | A member who plays with mouse and keyboard, in the Roster's *Addon* column in place of the dot ([SPEC-05 §1.1](SPEC-05-roster-alts-contacts.md)) | — |
| `military_tech` | Progress reputations and Exalted in the *Diary*; badge | `diary.exalted`, `progress.reps` |
| `money_bag` | Bank rank: bag of coins (BANK-28) | — |
| `notifications` | Notices; the *To-do* reminders (M19.14); the bell face of the floating icon and its chip on the other faces (#846) | `action.SET_TOAST_SAMPLE`, `notice.other`, `page.actions:notices`, `todo.reminders` |
| `notifications_off` | Mute the notices | — |
| `open_in_new` | Open elsewhere, Detach; the piece of news that opens the page it talks about (#753) | `action.FDCP_OPEN`, `action.OPS_OPEN_GUILD`, `action.POP_OUT`, `action.REV_OPEN`, `action.RN_OPEN`, `action.TRK_OPEN` |
| `paid` | Coins, currencies, FDCP points | `bankmode.money`, `card.fdcp`, `overtime.gold`, `progress.currencies` |
| `palette` | Colours, theme | — |
| `park` | Talent trees | `page.talents` |
| `power_settings_new` | The Roster's red power symbol in the *Addon* column: Accord up to date and not running now, the same red as the filled dot of an old release ([SPEC-05 §1.1](SPEC-05-roster-alts-contacts.md), #882) | — |
| `pending_actions` | The officers' action queue | `page.officers:queue` |
| `person` | Personal, me, only mine | `action.BANKREQ_ONLY_MINE`, `action.KEY_IS_MINE`, `nav.personal`, `notice.personal`, `page.characters`, `questchip.mine` |
| `person_add` | Add a friend or a contact; a member added by hand to a line-up (M32.6) | — |
| `person_cancel` | Decline a group request | — |
| `person_check` | Invite, accept, fits me; *Invite the line-up* of a guild event (M32.12a) | `action.EVI_INVITE`, `action.GRP_ACCEPT`, `action.ORD_DO_ACCEPT`, `group.fits`, `questchip.suited` |
| `person_off` | Remove or hide a person (mentors, line-up, characters), inactive; unblocks a candidate (M22.3) | `action.APPDESK_UNBLOCK`, `action.BL_REMOVE`, `action.MEN_REMOVE`, `action.MYCH_HIDE`, `page.officers:inactive` |
| `person_search` | Search for a person: suggest, discover a player's guild (Discover) | `action.APP_ASK_NOW`, `action.DISC_ASK_TARGET`, `page.discover`, `repmode.new` |
| `push_pin` | Pin to the top | — |
| `quiz` | Quiz | `community.quiz`, `notice.quiz`, `page.quiz` |
| `radio_button_unchecked` | Security's grey light, not enough data: empty circle (M21.5) | — |
| `receipt_long` | The Bank's log | `bankmode.log` |
| `redeem` | Secret Santa, gifts | `community.santa`, `notice.santa`, `page.santa` |
| `refresh` | Refresh, restore, daily; sends an application again through another member (review M-12); *Start again* in the window of a copied file (new sync engine); back to the saved line-up (M32.6); drop the changes of an attendance (M32.8) | `action.APP_SEND_AGAIN`, `action.COLUMNS_RESET`, `action.DISC_F_RESET`, `action.EVA_RESTORE`, `action.EVL_RESTORE`, `action.FOREIGN_AGAIN`, `action.GRP_UPDATE`, `action.PAGE_REFRESH`, `action.ROSTER_CLEAR`, `action.SET_RESTORE`, `action.SET_TOAST_RESET`, `action.TIERS_RESET`, `quests.daily` |
| `remove` | Minus; the colour-mode mark of the Roster's red power symbol, Accord up to date and not running (#882), told apart from the cross of the other red | — |
| `remove_shopping_cart` | Remove from the shopping list | `action.SHOP_REMOVE` |
| `report` | Security's red light, unusual activity: octagon (M21.5) | — |
| `save` | Save | `action.ABS_SAVE`, `action.BINGO_SAVE_CARD`, `action.BL_SAVE`, `action.BUILDS_SAVE`, `action.EVL_SAVE`, `action.EVT_SAVE`, `action.GPED_LOGO_SAVE`, `action.HANDBOOK_SAVE`, `action.LEGACY_SAVE`, `action.MEN_SAVE`, `action.QUIZ_SAVE`, `action.SANTA_SAVE`, `action.SEASON_SAVE_NOTE`, `action.SEC_SAVE_LABEL`, `action.SET_SAVE`, `action.TODO_SAVE` |
| `savings` | Bank rank: piggy bank (BANK-28) | — |
| `schedule` | Times, hours, availability; *Late* on a guild event (M32.4); *Late* in the attendance (M32.8) | `attendance.late`, `event.late`, `overtime.played`, `page.availability`, `page.timers` |
| `school` | Mentors, guides, learning | `action.MEN_OFFER`, `card.mentors`, `groupstyle.l`, `notice.mentors`, `page.guides`, `page.mentors` |
| `search` | Search; search in all professions (#452) | `action.CAT_SEARCH_ALL` |
| `security` | Guild security: the officers' Security page and its section in the member card (M21.5) | `card.security`, `page.officers:security` |
| `select_all` | Select all | `action.BACKUP_SELECT`, `action.DIAG_SELECT` |
| `send_money` | Donations to the bank (owner, 2026-12-01) | `bankmode.donations` |
| `sensors` | Filter: online | `action.CR_ONLINE_ONLY`, `action.FILTER_ONLINE`, `questchip.online` |
| `settings` | Settings | `nav.settings` |
| `share` | Share; a blacklist entry that the guild reads, and *What I share* (M33.2) | `action.BINGO_ASK_YES`, `action.BL_SHARE`, `action.RARES_SHARE`, `action.RARES_SHARE_TARGET`, `blacklist.shared`, `page.settings:share` |
| `shield` | Tank role (always filled, like `medical_services`); identity of the profile | `profile.identity`, `role.tank`, `talentrole.tank` |
| `shield_person` | Officers, everywhere; what waits for an officer (M30.4); an official guild event (M32.4) | `event.official`, `legacy.officer`, `nav.officers`, `notice.officer`, `state.officer` |
| `show_chart` | Trends over time: Personal's *Over time* page (M19.11) | `page.overtime` |
| `shopping_bag` | Farming in the group types; nearly full bags in the reminders | `groupkind.farm`, `reminder.bags` |
| `shopping_cart` | Shopping list | `action.SHOP_TITLE`, `page.shopping` |
| `shopping_cart_off` | Empty the shopping list | `action.SHOP_CLEAR` |
| `skull` | Dungeons, world bosses | `activity.dungeons`, `buildctx.dungeon`, `groupkind.dungeon`, `rares.worldboss` |
| `south_east` | Resize handle | — |
| `sports_esports` | A member who plays with a controller, in the Roster's *Addon* column in place of the dot ([SPEC-05 §1.1](SPEC-05-roster-alts-contacts.md)) | — |
| `star` | Elite, everywhere; favourite, main; the Market's *Wishlist* (#755); the star of Accord's own favourites on a row of the auction house page (M35.7) | `action.AHP_FAV_ADD`, `action.AHP_FAV_REMOVE`, `action.SET_MAIN_CHOOSE`, `groupkind.elite`, `legacy.max`, `marketmode.wishlist`, `questchip.group`, `quests.elite`, `rares.elite` |
| `storefront` | Market, board; trading among the guild's activities (#397) | `activity.trading`, `card.market`, `marketmode.board`, `notice.board`, `page.market` |
| `swap_horiz` | *Stood in*: was in the raid without having a place (M32.8) | `attendance.stood` |
| `switch_account` | Filter: by account | `action.FILTER_GROUPED` |
| `swap_vert` | Rank change in the Timeline (#376) | `timeline.rank` |
| `swords` | Damage role (always filled, like `medical_services`); melee damage by the talents; PvP | `activity.battlegrounds`, `activity.worldpvp`, `buildctx.pvp`, `groupkind.pvp`, `role.damage`, `talentrole.melee` |
| `timeline` | Roster log (Timeline) | `card.timeline`, `page.officers:timeline` |
| `trending_up` | Levelling, progress; a level reached in the *Diary* and in the Timeline (#376) | `activity.leveling`, `diary.levelup`, `page.levelling`, `page.progress`, `timeline.levelup` |
| `tune` | Options, adjustments; the guild's setup row in the Action Centre (#451) | `action.INA_TIERS`, `action.LVL_OPTIONS`, `home.setup`, `page.settings:settings` |
| `upload` | Bring the old data over to the new sync engine: the officers' page *Bring over* of Settings (M31.1) | `page.settings:changeover` |
| `upload_file` | Import | `action.BK_IMPORT`, `action.RH_IMPORT_BUTTON`, `action.SET_BACKUP_IMPORT` |
| `view_column` | Columns | — |
| `view_kanban` | *Set the raid groups*: the players of the game's raid go into the groups of a line-up (M32.12a) | `action.EVI_ARRANGE` |
| `visibility` | Show, preview; rare sightings, everywhere; the header of the bank log's last column, *Seen by* (#521: how many guildmates' addons saw an entry) | `action.HANDBOOK_PREVIEW`, `action.MYCH_SHOW`, `action.MYCH_SHOW_HIDDEN`, `action.OPS_REVIEW`, `community.rares`, `notice.rares`, `page.rares`, `rares.rare` |
| `volunteer_activism` | Kudos, everywhere (the `favorite` heart stays with the likes; the Bank's Donations have `send_money`) | `notice.kudos`, `page.kudos` |
| `wand_stars` | Damage of a caster by the talents, in the Roster and on the member card (always filled; M40.1) | `talentrole.caster` |
| `warning` | Warning, medium urgency; Security's yellow light, worth a look: triangle (M21.5); an application open for the last 7 days (#507); the warnings of the guild events: their page for officers, *Give a warning*, the number on the member card and its column in the Roster (M32.9) | `action.WRN_GIVE`, `card.warnings`, `cue.warn`, `page.officers:warnings`, `tone.warn`, `urgency.2` |
| `workspace_premium` | The guild's public profile (officers' editor, members' view) | `page.officers:profile`, `page.profile` |

## 4. Exceptions

A name in this list has more than one icon. The test fails for any other name with two icons, and for a name in this
list that has only one again.

### 4.1 Wanted

- `groups`: the Events destination (id `groups`) is `calendar_month` since 2026-12-19 (it was `group`), the group finder's notices are `group_eye` (owner, 2026-11-30, §9.10), the
  map of the groups in the Reputation menu is `hub`.
- `inbox`: the to-do list in Home is `checklist`, the Bank's inbox is `inbox`.
- `ok`: the successful status row has `check_circle`, the colour-mode mark has `check`. A tooltip row `ok`, `warn` or
  `err` has the icon of the status row (`check_circle`, `warning`, `error`; #391); the box of a filter that is on has the
  tick `check` (#390).
- `err`: the status row and the high urgency have `error`, the colour-mode mark has the cross `close`.
- `professions`: the destination and the member's section are `construction`, the recipe catalogue page is
  `list_alt`.
- `settings`: the destination is `settings`, its page of adjustments is `tune`.
- `quests`: the guild quests are `explore`, the diary quests in Progress are `assignment`.
- `add`: *Add* in the shopping list has the cart (`add_shopping_cart`, owner, 2026-11-30), elsewhere `add`.
- `update`: the notice of a new version is `download`, a group's *Update* is `refresh`.
- `other`: the notice without a module is `notifications`, the "other" group type is `flag`.
- `remove`: *Remove* has three icons for three things (owner, 2026-12-01): `delete` for a content item, `person_off` for
  a person, `remove_shopping_cart` in the shopping list.

### 4.2 To decide (owner)

None. The choices of 2026-12-01 (owner): `raid` → `dragon`, `elite` → `star`, `rares` → `visibility` (the "rare"
sighting type included; `skull` stays with dungeons and world bosses), `officer` → `shield_person`, `prof` →
`construction`, `kudos` → `volunteer_activism`, *Remove* as in §4.1. A new name with two icons and no reason goes here
until the owner chooses.

## 5. The logo

The **logo** of Azeroth Accord (`Media/logo_64`, `logo_256`) is not an atlas icon: it says "Azeroth Accord" and nothing else, and nothing else uses it. It is the icon of the **minimap button** and of the **broker object** (#451), of the addon list (`## IconTexture` of the TOC), of the Accord tab of the guild window, of the title bar and of the About page. The minimap button is LibDBIcon's, with the game's border: no new file. The one other use is the **news window** (#753), which draws the same logo at 10 % behind its text from one more texture, `Media/logo_news_256` (the drawing opaque, a circle with a soft edge in the alpha channel, made by `tools/make_media.py`).

The **Guild Finder icon** (`Media/guild_finder_128`, `guild_finder_64`; issue #529) is neither an atlas icon nor the logo: it is the illustration supplied by the owner (a tower with three banners on dark teal, source `assets/guild-finder-icon.webp`, outside the package), cropped to a circle with a soft edge by `tools/make_media.py` so that it reads at small sizes. It says "Guild Finder: find a guild" and is used only for those who have **no guild**: it is the icon of the **Guilds** destination of the reduced rail (in place of the `groups` glyph, which stays in the table above for the guild and as the place of the badge) and the face of the **on-screen icon** without a guild ([SPEC-25 §9.4](SPEC-25-guild-discovery.md#94-the-on-screen-icon-529)). It is an image with its own colours: it is never tinted, in any theme and in any colour mode. The officers' face of the same on-screen icon is the **guild crest** in miniature (guild data, not an icon).
