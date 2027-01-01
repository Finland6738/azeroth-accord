# SPEC-13: Action Center and notices

Specification of milestone M9 ([roadmap](../roadmap/M9-action-center.md)): one place for what waits for the player (the **Action Center**), a history of notices with **quiet hours**, and a **summary at login**; a **guild-only group finder** with applications and invitations; and the table of **guild addons**. Each section names the step that builds it; steps M9.2–M9.9 have no design choices to make beyond these. The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q17–Q19): the owner accepted them as proposed (2026-11-25).

Code names, fields and interface texts are in English (with the Italian translation in the language file `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). The times of records are server times in seconds (`Compat.ServerTime()`); the **quiet hours** are local times of the player's computer (`date("*t")`), because the player thinks in their own time zone.

## 1. Modules, switches, local data

### 1.1 Switches

A release does not ship half-finished features (owner's decision, 2026-11-25, [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua)). M9 adds three switches, **off** from the step that adds the code until step M9.10, which turned them **on** before `v0.9.0` (the table says what happens while they are off):

| Switch | Steps | Off means |
|---|---|---|
| `actions` | M9.2–M9.5 | no *Action Center* view, no new notices (the bank notices of M5 stay as they are today, §3.2), no summary, no quiet hours |
| `groups` | M9.6–M9.8 | no *Groups* view; the `groups` set is neither accepted nor sent (`Store.SETS.groups.feature = "groups"`); `GAPP` and `GASK` are ignored |
| `census` | M9.9 | no *Guild addons* view; the `addons` set is neither accepted nor sent; no row in *What I share* |

As with `raid`, modules ask `Features.On(name)` when they act, never once at load time; tests turn the switch on; `Tests/test_features.lua` checks that nothing is shown or sent while it is off.

### 1.2 New files

| File | Content | Step |
|---|---|---|
| `Data/Actions.lua` | the Action Center: provider registry, sorted list (§2) | M9.2 |
| `Data/Notify.lua` | notices: levels, history, outputs, quiet hours, flood protection (§3, §4) | M9.3, M9.4 |
| `Data/Digest.lua` | summary at login (§5) | M9.5 |
| `Data/GroupActivities.lua` | the table of dungeons and raids (§6.4) | M9.6 |
| `Data/Groups.lua` | listings, applications, invitations, `GASK` (§6) | M9.6 |
| `Data/GameFinder.lua` | the private listing in the game's Group Finder (§7) | M9.8 |
| `Data/Census.lua` | addon census (§8) | M9.9 |
| `UI/Actions.lua`, `UI/Toast.lua` | the *Action Center* view (*Inbox* and *Notices* pages), the toast | M9.2, M9.3 |
| `UI/GroupsModel.lua`, `UI/Groups.lua` | the *Groups* view: the logic without frames, and the frames | M9.7 |
| `UI/GuildAddons.lua` | the *Guild addons* view | M9.9 |

`Config.VIEWS` adds `actions`, `groups`, `addons`. Commands: `/accord inbox`, `/accord groups`, `/accord addons` (they open the view; with the switch off they answer like an unknown command).

### 1.3 Bus events

`ACTIONS_CHANGED()` (the Action Center list has changed), `NOTICE_POSTED(entry)` and `NOTICES_CHANGED()` (history), `GROUPS_CHANGED(id)` (a listing), `APPLICANTS_CHANGED(id)` (the applications to a listing, on the leader's or the applicant's client), `CENSUS_CHANGED()`. They are added to the header of `Core/Bus.lua`.

### 1.4 Settings (schema 4; 5 is in §3.7)

`Config.SCHEMA_VERSION` goes to 4; the account migration adds, only where missing:

| Key | Type and default | Section |
|---|---|---|
| `account.settings.notify` | table `{ [module] = { chat, toast, sound, off = { [kind] = true } } }`, defaults in §3.2 | §3.2 |
| `account.settings.quiet` | `{ on = false, from = 23, to = 8, instances = true }`, whole hours 0–23, `from ≠ to` | §4 |
| `account.settings.groupFilter` | `{ kinds = {}, fits = true, roles = {} }` (the saved filters of the Groups view) | §6.10 |

`account.settings.notifyOfficer` and `notifyDecision` (M5) **stay** with the same name and the same default: they are the two switches of the bank kinds (§3.2). The character migration creates `char.groups = { next = 0, apps = {}, mine = {} }` (§6.5; `game`, the id of the guild listing also placed in the game's Group Finder, is added with M9.8, §7.3, without a migration; with M9.8 also `account.gameFinder = { build, state }`; `guild` with the first guild: another guild empties `apps` and `mine`).

## 2. Action Center (M9.2)

A view with the things that **wait for the player**. It saves nothing of its own: every row comes, every time, from a **provider** that reads its own module's data. Something resolved in its own view disappears because the provider no longer returns it.

### 2.1 The provider

`Actions:Register(id, def)`; `id` is a short name (`bank`, `craft`, `officer`, `groups`, …), `def`:

| Field | Meaning |
|---|---|
| `label` | key of the provider's text (filter chip, tooltip) |
| `order` | order among providers at equal urgency and time |
| `events` | Bus events after which to re-read (for example `STORE_CHANGED`, `OPS_CHANGED`, `ROLE_CHANGED`) |
| `sets` | optional, for a provider that listens to `STORE_CHANGED`: only the records of these sets count (`{ bankreq = true }`) |
| `feature` | optional: the name of a `Features` switch; when off, the provider does not exist |
| `visible()` | optional: `false` = the provider does not exist for this character (for example officers only) |
| `items(now, yield)` | returns the list of rows; `yield` only when the list is read in slices (ACT-03) |

A **row**: `{ key, urgency, time, title, detail, who, open, dismiss, quick }`:

- `key` (string, at most 64 characters) unique within the provider; `urgency` 3, 2 or 1 (§2.2); `time` = the server time since which the thing has been waiting (opening of the request, arrival of the application);
- `title` (at most 80 characters) and `detail` (optional, 120) already in the interface language; `who` optional, the name to show (truncated with an ellipsis, SPEC-11 §6.6); `mark` optional (string or number), which changes when the thing itself changes (§5.4);
- `open()` opens the view that resolves the row (always present); `dismiss()` only for **local reminders** (§2.3, `craft`), which the player closes by hand;
- `quick` optional: the row's **quick action** (§2.5, issue #490).

Rules:

- **ACT-01** `items` only reads: it writes no records, sends no messages, prints nothing. An error is caught with `pcall`: the provider is skipped in that refresh and the error goes to `/accord debug` (like the Bus).
- **ACT-02** At most **50 rows per provider**: beyond that, the first 50 according to §2.2 plus an `and N more` row that opens the same view. At most 200 rows in total.
- **ACT-03, interval** (2026-12-06): in a burst of events the list is recalculated at most every `Actions.MIN_GAP` (30 s since 2026-12-06, 10 before); the first event after a pause stays at 0.5 s and the player's clicks recalculate immediately. The owner's report had 87 recalculations in 280 seconds. In the same way the summary at login (§5) during recovery is re-read at most every `Digest.REFRESH_MIN` (20 s); the last read, at 150 s, does not change. Offline tests keep both values at 0. The summary snapshot, renewed every 5 minutes, re-reads the bank logs only if a `bank` record has changed (2026-12-06).
- **ACT-03** The list is recalculated after an event in `events` (collected for 0.5 s), on a role or guild change, when the view is opened and every 60 s (urgencies that depend on the time). It emits `ACTIONS_CHANGED` only if the list has changed (fingerprint of keys, urgencies and titles).
- **ACT-03, in slices** (#686, 2026-12-12): the reads of the timers are a job of the executor ([SPEC-28 §8](SPEC-28-sync-v2.md) SYN-53). `items(now, yield)` gets `yield` then and may call it between two units of work (a record, a row); `bank`, `orders`, `auctions`, `polls`, `officer` (the absences) and `apps` do. A provider never walks a live table of the Store across a `yield`: it takes the list of the records first. **Never a mix of old and new:** every event of a provider counts as a change of its data; what was read of it before is dropped and read again, and the new list replaces the old one only at a moment when nothing has changed since each provider was read. After 3 tries (`Actions.PASSES`: records that arrive without a pause) what is still behind is read whole. A change of role or guild drops the read. The groups of the accounts are brought up to date before the providers, in slices too (`Accounts:Update`). A read set by an event is skipped when the list was read meanwhile and nothing has changed since. `/accord debug` names the part that took most of the longest step (*Executor*: `worst step 12.0 ms (auctions 9.5 ms)`) and the three providers with the slowest read (*Actions*), whatever else the report lists.
- **ACT-04** The Action Center resolves nothing by itself: the click opens the module's view, where the player acts. The only exceptions are `dismiss()` of local reminders and the **quick action** (§2.5), which calls the function of the module's page: the Action Center has no way of its own to do anything.

### 2.2 Urgency and order

| Urgency | Name | When |
|---|---|---|
| 3 | *Now* (itIT: *Adesso*) | someone is waiting now and is online (an applicant to the player's own group), or the thing expires within 24 hours |
| 2 | *To do* (itIT: *Da fare*) | it is the player's turn (a bank request to decide or hand over, manual actions in the queue) |
| 1 | *Reminder* (itIT: *Promemoria*) | the player is waiting for others, or it is only something to remember |

Order: urgency descending, then `time` ascending (whoever has waited longest first), then the provider's `order`, then `key`. The view's **number** (the tab badge, `Shell.BadgeText`, and the Compartment tooltip line `Action Center: N to do`) counts the rows of urgency 2 and 3.

### 2.3 The providers of M9.2

| Provider | Who | Rows | Urgency | Opens | Disappears when |
|---|---|---|---|---|---|
| `bank` (`Data/BankInbox.lua`) | officers and GM | every **open** request (`Bank request: <item> x<n>`, `who` = requester, `time` = opening) and every **approved** request not yet handed over (`Deliver: …`) | 2 | the bank inbox (*Inbox*) on that request | it is decided, handed over, cancelled or expires |
| `bank` | the requester (every member) | the member's **own** open or approved requests (`Waiting for an officer` / `Approved`) | 1 | the bank Inbox on their own requests | it is closed |
| `craft` (`Data/Recipes.lua`) | whoever asked | every crafting request made with *Request craft* (`CRAFT_REQUESTED`) in the last 7 days: `You asked <name> to craft <recipe>` | 1 | that member's recipe list | the player closes it (*Done*, `dismiss`) or after 7 days |
| `setup` (`Data/FirstRun.lua`, #451) | officers and GM | one row: `Set up Accord for your guild`, with the next setup page ([SPEC-04 §8.2](SPEC-04-ui-guild-tab-shell.md#82-the-officers-row-in-the-action-center)) | 2 | that page | no step is left, the guild has a profile and a source, or *Done* |
| `recipes` (`Data/RecipeScan.lua`, 2026-11-28) | every member | every own primary profession without a `recipes` record for this character: `Open your <profession> window once` ([SPEC-06 §1.3](SPEC-06-professions-recipes.md#13-scanning-ones-own-recipes-datarecipescanlua)) | 1 | the game's profession window, if the client allows it | the window has been read, or the player closes it (*Done*) |
| `officer` (`Data/OfficerOps.lua`) | officers and GM (`Officer.CanSee("inactivity")`) | the **open** manual actions of their own queue, **one row per kind** with the count (`3 promotions to do in the game`) | 2 | the *Queue* page | the queue of that kind is empty |
| `officer` (`Data/Absence.lua`) | officers and GM | every declared absence whose return is today or in the last 3 days: `<name> is back (away until <date>)` | 1 | the *Inactive* page | 3 days after the return |
| `officer` | the member themselves | their **own** absence ending within 3 days: `Your absence ends on <date>` | 1 | the *Absence* card of Settings | after the return |
| `schedule` (`Data/GuildEventNotices.lua`, M32.7a, `schedule` switch) | every member | every official event of the next 7 days, not cancelled, that none of the account's sign-ups answers and one of its characters may join (*Answer: <title>*; the old provider `events` is not there while the events of Accord are on) | 3 within a day, 2 within three, else 1 | its card on the page Schedule (`ScheduleView:Notice`) | it is answered, cancelled, started or out of the 7 days |

- M3's crafting requests are only a whisper written by the player ([SPEC-06 §2.3](SPEC-06-professions-recipes.md#23-craft-request-m36-pro-05)): nobody saves them and the crafter is not notified by the addon. The `craft` provider keeps **only a local reminder for the asker**: `GuildKey:Data().craftAsks`, at most 20 (the oldest drop out), `{ guid, recipeId, at }`, never sent, never in the backup. M13.2 replaces it with orders and migrates the open reminders ([M13](../roadmap/M13-economy.md)). Decided by the owner as proposed ([SPEC-10 Q19](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner), 2026-11-25).
- Providers of later steps: `groups` (M9.7, §6.10: the applicants waiting on one's own listing, urgency 3); then sign-ups (M10), trials of new members (M12), polls (M14). Each registers with `Actions:Register` in its own module, without touching `Data/Actions.lua`.
- **How it is built (M9.2).** `Data/Actions.lua` knows no module. `bank` is registered by `Data/BankInbox.lua`, `craft` by `Data/Recipes.lua`; `officer` is **one single** provider registered by `Data/OfficerOps.lua`, which merges the queue's rows with those of `Absence:ActionRows` (absences are also useful to the member, so it has no `visible()`: it filters the rows), with the label *Officers and absences* (itIT: *Ufficiali e assenze*). An officer who has an own bank request has the two rows of the table (decide and reminder). The `and N more` row opens the view of the first row left out. A `craft` reminder is renewed if the same recipe is requested again from the same member, and is not saved while the switch is off. Clicking a bank row takes the list to the request and highlights it.
- **Demo** ([SPEC-11 §3](SPEC-11-data-trust.md#3-demo-mode-m74)): the providers read the data of the invented guild; the demo adds two crafting requests and one applicant.

### 2.4 The view

View `actions` (*Action Center*, itIT: *Centro azioni*, order 5, before Roster), with two pages in the selector (like Officers): **Inbox** (this section) and **Notices** (§3.3). The Inbox page: at the top the summary card (§5.3), then the provider chips (*All* plus one per provider present), then the table: urgency mark (theme colour: `danger` for 3, `accent` for 2, `text-3` for 1), title, detail, who, age (`Provenance.AgeText`). Clicking a row = `open()`; the *Done* button appears only on rows with `dismiss`, and in its place the quick-action button on rows that have one (§2.5). Empty text: `Nothing waits for you.` (itIT: `Non c'è niente in attesa.`)

### 2.5 Quick actions (issue #490, review U-11)

A row can have **one** button that does from the row something its page already does. Clicking the row opens the view, as before. The code is all in `UI/ActionsQuick.lua`; providers put in `quick` what its builders return (`nil` = no quick action).

| Row | Button | Calls | Confirmation | Absent when |
|---|---|---|---|---|
| `groups`: request to one's own listing | *Accept* | `GroupsModel.Answer(name, true)` (without a message; `GroupsModel.Accept` with the finder off) | *Confirm* with the finder on (it is the page's *Send*, which invites); with the finder off no, like the page | the requester asks for several roles with a slot (the page makes you choose) or none, is on the private blacklist (the page shows the mark and the reason), the listing is not the open one |
| `bank`, officers: open request | *Approve* | `BankRequestsView.Click(d, "approved")` | no, like the page | not an officer; four-eyes rule (BANK-30, #513) |
| `bank`, officers: approved request | *Fulfilled* | `BankRequestsView.Click(d, "fulfilled")` | *Confirm*, like the page | same |
| `polls`: poll not voted | *Open poll* | `PollsView:Open(id)` | no | the vote is not a quick action: it needs a choice and cannot be changed |
| `orders`: new order, handover to do or to confirm | *Accept*, *Handed over*, *Received* | `OrdersView:Press(id, action)` | *Confirm*, like the page | the next step is another one; the order is closed (it stays *Done*) |
| `auctions`: auction ended with a winner; auction won | *Sold to …*, *Deal done* | `AuctionView:Press(id, action, guid)` | *Confirm*, like the page | no bids (*Not sold* stays in the page); waiting for the winner |

- The other rows (`events` and `rally`: there is a response to choose; `officer`, `trials`, `apps`, `welcome`, `handbook`: to be done in the page) stay without a quick action. `craft`, `recipes`, `setup` and closed orders already have *Done*.
- **ACT-05** Permissions are checked again at the click, by the page's function (`Req:Decide`, `Orders:Act`, `Auction:Act`, `Groups:Accept`): an old row lets nothing through. A refusal is stated in chat.
- **ACT-06** After an action the list is re-read immediately: the row changes or disappears. For `Widgets.CONFIRM_GUARD` (0.4 s) another click does not count: the rows under the mouse have moved. A button's label change (`confirm`) has the same guard too.
- **ACT-07** A pending question (*Confirm*) is withdrawn by opening a row, changing filter or page of the Action Center, or hiding the view: the module's page does not show it. The tooltip of the armed button asks the question.
- The button column is 120 wide; a longer label leaves only the icon ([ui-icons](ui-icons.md)), with the name in the tooltip; *Confirm* is always written out.

## 3. Notices (M9.3)

### 3.1 Levels

| Level | Meaning | Default outputs |
|---|---|---|
| `alert` | someone is waiting for the player **now** | chat line and toast |
| `normal` | something concerning the player has changed | chat line |
| `quiet` | good to know | history and summary only, never an output |

A module publishes with `Notify:Post(module, kind, n)`, `n = { key, level, text, args, view, page, still }`:

- `text` = the **key** of the text (not the text), `args` = at most 4 strings or numbers: the history is shown in today's language even if it has changed;
- `view`, `page` = where the click leads; `key` = identity of the notice (§3.5); `still()` optional: `false` if the thing is gone (a withdrawn application), so a held notice does not go out (§4).

### 3.2 Modules, kinds and switches

| Module.kind | Level | To whom | Default outputs | Kind switch |
|---|---|---|---|---|
| `bank.officer` | `normal` | officers: an unseen request arrives | chat, toast | `account.settings.notifyOfficer` (M5) |
| `bank.decision` | `normal` | requester: their own request approved, rejected or handed over | chat, toast | `account.settings.notifyDecision` (M5) |
| `groups.applicant` (M9.7) | `alert` | leader: a new application | chat, toast | `notify.groups.off.applicant` |
| `groups.answer` (M9.7) | `alert` | applicant: accepted or declined | chat, toast | `notify.groups.off.answer` |
| `groups.match` (M9.7) | `normal` | anyone: a new listing that suits them (§6.10) | chat, toast | `notify.groups.off.match` |
| `groups.game` (M9.8) | `alert` | leader: the listing in the game must be removed (§7.2) | chat, toast | none |
| `groups.leader` (M18.5, `groupfinder` switch) | `normal` | the listing closed because they no longer lead ([SPEC-22 §8](SPEC-22-group-finder.md#8-the-notices)); `groups.proposal` was removed on 2026-11-30 | chat, toast | `notify.groups.off.leader` |
| `addons.pin` (`census` switch, §8.8) | `alert` | an officer asks to install a pinned addon | chat, toast | `notify.addons.off.pin` |
| `rally.called` (M10.9, `season` switch) | `alert` | everyone except the caller: a new rally ([SPEC-14 §9](SPEC-14-calendar-raids-season.md#9-pvp-and-world-rallies-m109)) | chat | `notify.rally.off.called` |
| `orders.new`, `.state`, `.delivered` (M13.2) | `normal` | crafting orders ([SPEC-17 §3.7](SPEC-17-guild-economy.md#37-action-center-and-notices)) | chat, toast | `notify.orders.off.<kind>` |
| `board.want`, `.confirm`, `.expired` | `normal` | the buy/sell board ([SPEC-17 §6.4](SPEC-17-guild-economy.md#64-the-board-notices)) | chat, toast | `notify.board.off.<kind>` |
| `auctions.bid`, `.outbid`, `.won`, `.ended` (M13.10) | `normal` | auctions ([SPEC-17 §9.5](SPEC-17-guild-economy.md#95-the-page-and-the-notices)) | chat, toast | `notify.auctions.off.<kind>` |
| `update.new` | `normal` | anyone: a newer version of Accord (§3.8) | chat, toast | `notify.update.off.new` |
| `prepull.check` (#516, `personal` switch, §12) | `normal` | the player alone, at a ready check in a guild raid | chat | none: the module's own outputs |
| `update.whatsnew` (#451) | `normal` | no notice is posted since issue #753: the kind stays for its switch, which governs the news window that opens once after an update ([SPEC-04 §11.5](SPEC-04-ui-guild-tab-shell.md#115-the-setting-q310)) | none | `notify.update.off.whatsnew` |
| `mentors.removed` (M12.5, `recruit` switch) | `alert` | the one who had volunteered: an officer removed them from the mentors ([SPEC-16 MEN-05](SPEC-16-recruitment-trials-mentors.md#61-the-mentor-set)) | chat, toast | `notify.mentors.off.removed` |
| `gblacklist.group` (M33.3, `guildblacklist` switch, off until M33.4) | `alert` | anyone: a player of the guild's blacklist or of the own one is in the group: the larger box of [SPEC-31 §7](SPEC-31-shared-blacklist.md#7-the-box-q321) | chat, toast | `notify.gblacklist.off.group` |
| `gblacklist.taken` (M33.3) | `alert` | the author: an officer took the note off, with the reason | chat, toast | `notify.gblacklist.off.taken` |
| `gblacklist.joined` (M33.3) | `alert` | officers: a listed player is in the guild now | chat, toast | `notify.gblacklist.off.joined` |
| `events.new` (M32.7a, `schedule` switch, on since M32.7b) | `normal` | anyone: a new official event; a member run only if a character fits its level and rank ([SPEC-30 §9.5](SPEC-30-guild-events.md#95-notices)) | chat, toast | `notify.events.off.new` |
| `events.changed` (M32.7a) | `alert` | who signed up: the time changed, or the event was cancelled, with its reason | chat, toast | `notify.events.off.changed` |
| `events.place` (M32.7a) | `normal` | you have a place now; your place in the line-up changed | chat, toast | `notify.events.off.place` |
| `events.soon` (M32.7a) | `alert` | who has a place: 30 minutes before the start | chat, toast | `notify.events.off.soon` |
| `events.warned` (M32.9) | `alert` | the warned player: a warning of theirs arrived by whisper, or was taken back; never its words ([SPEC-30 §7.2](SPEC-30-guild-events.md#72-warnings)) | chat, toast | `notify.events.off.warned` |
| `officer.back` | `quiet` | officers: an absence ended | — | — |
| `likes.received` | `quiet` | whoever receives a like (only the number) | — | — |
| `digest` | `normal` | the summary (§5) | chat | `notify.digest.chat` |

- Each module has three outputs, `chat`, `toast`, `sound`, in the table `account.settings.notify[module]`. Defaults: the chat line on for everyone; the **toast** on for `bank`, `groups`, `orders`, `board`, `auctions`, `update` (owner's request, 2026-11-28) and `mentors`, off for `digest`, `rally`, `news`, `goals`, `polls`, `kudos`, `handbook` and `trials`; sound off everywhere. Every module with a notice that can go out **must** have its table in the `Config` defaults (a test checks it): before this version `goals`, `auctions`, `polls`, `kudos`, `handbook` and `trials` did not have one, and their notices always stayed `muted`. The same happened to `mentors` until the fix after #451.
- **NTF-01** A kind that is **off** produces no output but **still** enters the history, marked `muted` (criterion of M9.3).
- **NTF-02** M5's two options work as today: `notifyOfficer` and `notifyDecision` stay the keys, with the same default (on) and the same text; the chat line has the same words as M5. Settings' *Notices* card shows, per module, the three outputs and below them the kind switches. `BankInbox` stops printing by itself and calls `Notify:Post`; with the `actions` switch off, it prints as today.
- The `quiet` level has no outputs to choose.

Since M15.2 a module can declare its **session** notices (`session` = seconds): the history removes them at logout, at login and after that time, so they do not remain in the saved variables (rare sightings, [SPEC-19 §3.4](SPEC-19-community.md#34-trust-rules-rare-01rare-04)). A kind can declare an **action** (`action`: name, duration, `valid`, `run`): the frame shows its button as long as it is valid and stays for the stated duration.

Since M15.3 the `legacy` module (`community` switch) has the kind `new` (level `normal`, one notice per new entry of the guild's history, written no more than 7 days ago, [SPEC-19 §4.5](SPEC-19-community.md#45-the-legacy-page)).

Since M15.5 the `quiz` module (`community` switch) has the kind `start` (a game begins) and the `santa` module the kinds `open` (a new event) and `drawn` (one's own pair opens; the name is read in the page), all of level `normal` ([SPEC-19 §6.4](SPEC-19-community.md#64-the-quiz-page), [§7.7](SPEC-19-community.md#77-the-secret-santa-page)).

Since M15.4 the `bingo` module (`community` switch) has the kinds `done` (a teammate gets bingo or completes the card, once per person and week), `bounty` (a new bounty) and `award` (to whoever is named winner), all of level `normal` ([SPEC-19 §5.5](SPEC-19-community.md#55-the-bingo-page)).

### 3.3 History

- In `GuildKey:Data().notify = { list = { … }, n = 0, seen = { … } }` (of the account, per guild). An entry: `{ n, module, kind, level, text, args, view, page, key, time, char, read, muted, count }`; `char` = GUID of the character it is addressed to (nil = to the whole account): the page shows the entries of the logged-in character and those of the whole account.
- **NTF-03** At most **200 entries** and **30 days**: beyond that, the oldest drop out.
- Read and unread: an entry is read when the player clicks it (opens `view`/`page`) or with *Mark all read*. The number of unread entries is the badge of the *Notices* page. No entry is marked read by itself.
- The *Notices* page: the entries, the most recent on top, with the module, the text, the age, the *muted* mark; the *All* / *Unread* chips; *Mark all read*; *Clear* (empties the history, with confirmation).
- M5's `bank.seen` (the states already announced) moves to `notify.seen.bank` with the migration, losing nothing: no already announced request comes back as new.

### 3.4 Outputs

- **Chat**: a line in the default chat frame, preceded by `Accord:` in the addon colour. Notices arriving within 3 s go out together: at most **3 lines** plus `and N more — /accord inbox` (the `NOTICE_WAIT` and `MAX_LINES` constants of `BankInbox` move to `Notify`).
- **Toast**: addon frames (`UI/Toast.lua`, look in [ui-style §9.12](ui-style.md#912-on-screen-notices-owner-2026-11-29); owner, 2026-11-29, before they were at the top centre and one at a time): **bottom left** above the chat, or where the player has dragged them (`account.settings.toastPos`, *Reset position* in Settings); at most **3** stacked without overlapping, 6 s each (4, 6, 10 s or until closed, by choice: `account.settings.toastSeconds`, 0 = until closed, #491; a notice with an action keeps its time), with the time paused under the mouse; the module's icon, its name, the text, *View*, the kind's button with an action and the cross; a click opens the view, a right click or the cross closes it; at most 3 in the queue, beyond that they are summarised in `N more notices`. The release after quiet always gives a single toast (QUI-03). **Never** the game's frames or alert systems (`AlertFrame`, `RaidNotice_AddMessage`): no taint.
- **Muting from the notice** (M18.5): a module that offers it (`mute = { on, done }`, today `groups` with `groupfinder` on) has on the toast and on the *Notices* row a button (`notifications_off`, *Stop these notices*) that turns the kind off; a kind can give another text to the button that opens (`viewLabel`).
- **Sound**: `Compat.Sound.Play(kind)` with a single game sound per level (`PlaySound` with a `SOUNDKIT` id, in `Compat` **[to verify]** which ids exist on Forever), at most one every 10 s.

### 3.5 Flood protection

- **NTF-04 First time**: the first time `Notify` runs in a guild (no `notify.seen`), everything that is there is taken as seen: no notices. The same after *Clear guild data*.
- **NTF-05 Recovery after login**: from login until **120 s after the first `HELLO` sent** (at most 300 s from login) notices that come from received records do not go out one by one: they enter the history **grouped** by module and kind (`count`, text `5 new bank requests`) and the summary (§5) counts them. So a long absence, when synchronisation brings everything at once, gives one line, not a hundred.
- **NTF-06 Burst**: more than 20 notices of the same module and kind in 60 s become one grouped entry.
- **NTF-07 Same key**: a notice with the `key` of an unread entry updates that entry (time and text), does not create a new one and does not go out again.
- **NTF-08 Per session**: at most 30 outputs (chat or toast); beyond that, only history and a line `More notices in /accord inbox`.

### 3.6 How it is built (M9.3)

- `Data/Notify.lua` knows no module: each registers with `Notify:Register(module, { label, order, kinds, open, check })`; every kind has `level`, the group text `group` and the switch (`option`, a `SettingsModel` option, or `off`, the label of the switch `notify.<module>.off.<kind>`). Registered: `bank` (`Data/BankInbox.lua`), `officer` (`Data/Absence.lua`, kind `back`), `likes` (`Data/Likes.lua`, kind `received`); `officer` and `likes`, `quiet` only, have no outputs in the card. `check` (every 60 s and at login) catches what no event announces.
- The key of `bank.decision` contains the state (`<id>:<state>`): approved and then handed over are two notices, as in M5; the reason for a rejection is a text of its own (`BANKNOTE_REJECTED_NOTE`), with the same words.
- **NTF-05**: the window opens only at a login (`isInitialLogin`), not after a `/reload`. In the window every kind has one entry (the `muted` ones aside) that **goes out once at the end of the window**: with a single notice with its own words, with more than one with the group text; an entry read in the meantime does not go out.
- `officer.back` and `likes.received` follow NTF-04: the first time they only remember. New likes update the same unread entry (the number adds up).
- *Clear guild data* empties the history and keeps `notify.seen`; the new `account.settings` keys of M9.4–M9.9 are added in the same migration step 4 (no release has schema 4 yet).
- `NOTICE_WAIT` and `MAX_LINES` belong to `Notify`; `BankInbox` takes them back for the path with the switch off. The line and the sound go through `Compat.ChatLine` and `Compat.Sound.Play`, which uses the name of a `SOUNDKIT` constant (`TELL_MESSAGE`; for `alert` first `RAID_WARNING`) **[to verify]**.
- The output choices do not enter the personal backup (SPEC-11 §4), which carries only simple settings.

### 3.7 Toasts turned on for those who already play (schema 5)

Account migration 5 turns on, once, what was off before: the `toast` output of `bank` and `orders` and the `groups.match` kind (`notify.groups.off.match` is removed). The `board`, `auctions` and `update` modules are new in the settings and take the defaults. A saved value does not distinguish a default from a choice; the two cases where it does are preserved: a module with **all** outputs off (muted on purpose) and `groups.toast` off (it was on by default). Chat lines, sounds, the other kinds that are off, `notifyOfficer` and `notifyDecision` are not touched. Whoever had turned on and then off again a `bank` or `orders` toast, or `groups.match`, finds them on once and turns them off again in Settings. Quiet, combat, instances and the flood limits (§3.5, §4) stay the same.

### 3.8 A newer version (`Data/Updates.lua`)

An addon has no access to the internet: the newer version is learned from the guild.

- **Source**: the `addonVersion` of the `accounts` records. A version higher than one's own counts when **two accounts** of the guild, other than one's own, run it (or a higher one) (account = the record's token; only characters present in the roster). The highest version that two accounts reach is announced.
- **Release numbers only** `X.Y.Z` or `vX.Y.Z` (each part 0–9999). A checkout of the repository (`@project-version@`), a build between two releases and any other text are ignored; whoever runs one of these receives nothing.
- **Newer protocol**: a message of a protocol version this one cannot read, arrived on `GUILD` or `OFFICER` (`PROTOCOL_NEWER(dist)`, never from a whisper), gives the notice without a number, once per own version. If in the same check the notice with the number goes out, that one is enough.
- **Every login while not updated** (issue #878): at each login, while `Updates:Newer()` still names a release (or a newer protocol was heard) and the switch `update.new` is on, the stored notice of that key (`version:<X.Y.Z>` / `protocol`) is put back to unread by `Notify:Reopen`: no second entry, no toast (once per key per session). It stops when the own release is no lower than the newest known.
- **Once per version per account**: `account.versionTold` (the last one announced) and `account.protocolTold` (the own version at the time of the protocol notice).
- **Text**: "Azeroth Accord vX.Y.Z is available: update it from CurseForge". Only the site's name, **no link or address**. The click opens *Settings → About*.
- The same module has the kind `whatsnew`, which only holds the switch of the news window after an own update ([SPEC-04 §8.3](SPEC-04-ui-guild-tab-shell.md#83-the-news-after-an-update), §11): until issue #753 it posted a notice, now the window is opened by the same check (`Updates:WhatsNew`) when the player is quiet, through `Notify:WhenFree`.
- Module `update`, kind `new`, switch *Notify me of new versions* (on); the check is the `check` of `Notify` (at start and every 60 s). In demo there is no check.

## 4. Quiet hours (M9.4)

- **Setting** `account.settings.quiet = { on, from, to, instances }`: whole local hours; `from = 23, to = 8` means from 23:00 to 7:59; `from ≠ to` (equal values are rejected: the `Config` rule restores the default). In Settings' *Notices* card: *Quiet hours* (off by default), *From*, *To*, *Also in dungeons, raids and battlegrounds* (on).
- **QUI-01 Holding**: a notice goes out (chat, toast, sound) only if **none** of these holds; otherwise it is **held**:
  - quiet hours are on and the local time is in `[from, to)`;
  - the player is in combat (`Compat.InCombat()`, and between `PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`): always, even without quiet hours;
  - `instances` is on and the player is in an instance (`Compat.InInstance()` with type `party`, `raid`, `pvp`, `arena` or `scenario`).
- **QUI-02** A held notice enters the history **immediately** (unread); the Action Center does not change (it is a list, not an output).
- **QUI-03 Release**: when no condition holds any more (3 s after `PLAYER_REGEN_ENABLED`, 5 s after leaving the instance, at the every-minute check for the end of quiet hours), the held notices go out **once, in order of arrival**, as a single burst (§3.4: 3 lines and `and N more`), with a single toast (the last `alert`) and at most one sound. A notice with `still()` false or held for more than 12 hours does not go out (it stays in the history).
- The summary (§5) also waits.
- **Exception: a kind with `inInstance`** (the pre-pull check of [§12](#12-the-pre-pull-check-516)): an instance does not hold it, because it is wanted exactly there; a fight and the quiet hours still hold it, and it does not come out once the thing it is about is over (`still`). `Notify:Holding(inInstance)` and `Notify:HoldingFor(entry)`; no other kind has it.
- **Exception: a kind with a `box`** (the shared blacklist, [SPEC-31 §7](SPEC-31-shared-blacklist.md#7-the-box-q321), M33.3): always held by an instance, whatever `instances` says, and for the whole 3 or 5 seconds after a fight or a loading screen; the window of the login does not gather it (NTF-05); at a release it comes beside the one toast, not in its place; it stays until it is closed. What it says is asked when it is drawn (`content`), and `told` runs once it is on screen.

### 4.1 How it is built (M9.4)

- All in `Data/Notify.lua`: `Notify:Holding()` says why it is holding (`combat`, `instance`, `hours` or nothing, also in `/accord debug`). Held notices stay in the output queue, in order of arrival, marked with the time at which they were held (the 12 hours count from there). A new notice that arrives after every condition has ended, before the release, goes out together with the held ones, after them.
- `instances` applies **even with quiet hours off** (QUI-01); `on` governs only the hours. The local time is `Compat.LocalHour()` (`date("*t")`).
- The release starts after `PLAYER_REGEN_ENABLED` (3 s), after `PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA` (5 s), at the every-minute check and immediately when a quiet-hours setting is changed.
- The release toast is the last `alert`; if among the released there is no `alert`, the last one that has the toast. Toasts queued behind those on screen stop while a condition holds and resume at the release; those already visible stay until they expire.
- The queue belongs to the session: after a `/reload`, a logout or a guild change the held notices remain only in the history (unread).
- In the card, *From* and *To* are two lists of the 24 hours, and each does not offer the other's hour; a saved value with `from = to` puts the whole `quiet` table back to the default.

## 5. Summary at login (M9.5)

### 5.1 When

- **DIG-01** Only at the session's **first login** (`PLAYER_ENTERING_WORLD` with `isInitialLogin`), never after a `/reload`, never in demo; 10 s after the first complete read of the roster (at most 60 s after login); held like a notice (§4).
- "Since the last session" = since `GuildKey:Data().digest.at`, the server time of the last time the account was in game in this guild: it is updated every 5 minutes and at `PLAYER_LOGOUT`.
- **First time** (no `digest.at`): the snapshot (§5.2) is taken and nothing is shown.

### 5.2 Rows

In order, each **only if non-zero**:

| Row | Source | Opens |
|---|---|---|
| `2 new members: Anna, Bob` | today's roster against the snapshot `digest.roster` (`{ [GUID] = name }`, at most 1000) | Roster |
| `1 member left: Carl` | same | Roster |
| `3 things wait for you` | the rows of urgency 2 and 3 of the Action Center | Action Center |
| `You received 2 likes` | the entries of the like ledger addressed to a character of the account with `time` > `digest.at`: **only the number, never who** (LIKE-04) | Reputation |
| `Bank: +120 g, 14 movements` | bank snapshots newer than `digest.at` that the player can see (SPEC-08): difference in money and number of new log entries | Bank |
| `5 unread notices` | unread history entries with `time` > `digest.at` | Notices |
| `3 things wait in Personal` (#506) | the cooldowns ready, the mail about to expire and the reminders due of the account's characters ([SPEC-23 §2.12](SPEC-23-personal.md)): **the number only**, and **only when another row is there** (it never makes a summary by itself) | To-do |

- At most 3 names per row, then `and N more`. If more than 90 days are missing or more than 50 people joined or left, only the numbers.
- The roster snapshot is updated after the summary and at every complete read of the roster (not after a partial read).

### 5.3 Where

- **DIG-02** A single line in chat (if the `chat` output of the `digest` module is on): `Accord: since your last session: 2 new members, 3 things wait for you, 2 likes. /accord inbox`, numbers only.
- At the top of the *Inbox* page the *Since your last session* card with the rows of §5.2, each clickable to its view, until the next login (or until the player closes it). No clickable link in chat (it would need a hook on the game's chat).
- **DIG-03** Nothing has changed: no line in chat, no card, no sound (criterion of M9.5).

### 5.4 How it is built (M9.5)

- All in `Data/Digest.lua`; the card is in `UI/Actions.lua`, at the top of the *Inbox* page. `GuildKey:Data().digest = { at, roster, cut, pending, money, moves, card }`: of the account per guild, never sent, never in the backup; *Clear guild data* removes it (the next login is a first time).
- Until a login's summary has gone out, neither `at` nor the snapshot is renewed: a logout right after login loses nothing. A `/reload` before the summary skips it. If the guild is not known by the end of the recovery, there is no summary for that login.
- **Recovery**: what happened while the player was away arrives with synchronisation, after the first `HELLO`. Up to **150 s after login** the rows are re-read when something arrives (collected for 2 s) and the card updates; then it stays as it is. The chat line (DIG-02) goes out **once**: at the summary, or at the end of the recovery if there was nothing before. What arrives after 150 s, or with a time earlier than `digest.at` (a like written before the last session and received only now), does not appear.
- **Things that wait** (DIG-03): by themselves they are not a change. The row counts all those of urgency 2 and 3, but the summary goes out for them only if at least one is **new or different** from the last session (`digest.pending`, by provider and key, with the row's optional `mark`: the state of a bank request, the number of an officer queue). If something else has changed, the row is there anyway.
- **Members**: comparison by GUID at the first complete read of the roster; names without realm, in alphabetical order. "More than 50" applies to the sum of joined and left, and then both rows have only the number. Beyond 1000 members no roster rows.
- **Likes**: `Likes:ReceivedSince(at)` returns **only a number** (the new pseudonyms on the account's characters that no older entry has); nothing else of the ledgers passes to the summary or the card.
- **Bank**: money is compared with `digest.money` when the snapshot is newer than `at`. Movements are the entries of the visible logs not present in `digest.moves` (the last 48 hours at the time of saving, because the game rounds the log hours by up to a day), merged with `BankLog.Merge`.
- **Output**: the chat line does not go through the notice history or the NTF-05 window; it waits with `Notify:WhenFree` (same conditions as QUI-01, same 12 hours, after the held notices) and uses the time at which it goes out: if the card was closed in the meantime it does not go out. The `digest` module registers in `Notify` with the `chat` output only (`outputs = { "chat" }`), so Settings' card shows only that.

## 6. Guild group finder (M9.6–M9.7)

Like the game's default groups panel, but **for the guild only**: a leader publishes a listing, members apply with a role, the leader accepts and invites.

**M18** ([SPEC-22](SPEC-22-group-finder.md)) makes this group finder as simple as the game's *Looking For Group*, behind the `groupfinder` switch: the view of §6.10 gives way to a card split in two, and the listing and `GAPP` have extra optional fields that an M9 client ignores. The rules of this section remain valid.

### 6.1 Principles

- **GRP-01 Guild only**: listings travel only on `GUILD` or in `WHISPER` to a member in the roster; a listing is accepted only from a sender in the roster (`Store`, reason `sender`). Nobody outside the guild sees them.
- **GRP-02 Only the leader writes**: the listing is accepted **only first-hand** (the sender is the leader or a character of their account, NET-10); an officer **cannot** relay it (new definition field `firstHandOnly = true`: NET-11 does not apply, reason `relay`).
- **GRP-03 Short life, outside the digest**: the set is **volatile** (new field `volatile = true`): it does not enter the `HELLO`, `BHELLO` and `OHELLO` digests, is not pushed and does not answer `REQ`, goes neither in the backup nor in exports. It is written on `GUILD` like every local change (`REC`, 5 s collection) and whoever arrives later asks for it with `GASK` (§6.7). This way listings that last a few hours do not change the digests and do not trigger repairs ([ADR 0024](../adr/0024-guild-group-finder-short-lived-listings-private-game-listing.md)).
- **GRP-04 Closes by itself**: every client decides on its own, with the same data, whether a listing is open (§6.3): full, expired and abandoned ones close on every client even without a message.

### 6.2 The `groups` set

One record per listing, `id = "<leader's GUID>:<n>"` (`n` an increasing integer of the character, `char.groups.next`), `author` = the leader. Fields:

| Field | Type | Rule |
|---|---|---|
| `kind` | string | `dungeon`, `raid`, `quest`, `elite`, `pvp`, `farm`, `prof`, `help`, `other` (texts: *Dungeon*, *Raid*, *Quest*, *Elite*, *PvP*, *Farming*, *Professions*, *Help*, *Other*) |
| `act` | number or string | `dungeon`/`raid`: the instance's `mapID` (integer 1–1 000 000, §6.4); other kinds: text of 1–40 characters (quest, zone, battleground, profession…); `help`: **only the zone name** |
| `min`, `max` | integers | levels 1–the game's maximum level (`GetMaxPlayerLevel`, **[to verify]**), `min ≤ max` |
| `size` | integer | 2–40; the leader's form offers for `dungeon`/`raid` the one in the table (§6.4) and does not accept a larger one (Blackrock Spire has 10 for the upper part, 5 are enough for the lower) |
| `need` | table `{ t, h, d }` | tanks, healers, damage still sought: integers ≥ 0, sum ≤ `size − have` |
| `have` | integer | how many are already in the group, leader included: 1–`size` |
| `note` | string | 0–80 characters |
| `meet` | string | 0–40 characters: the meeting point **in words**, never a position |
| `created` | server time | when the leader published it; `created ≤ time` |
| `ends` | server time | end of the listing: from `created` + 30 minutes to `created` + 4 hours (default 2 hours). The name `until` of the first draft is a reserved word in Lua; the duration is measured from `created` because `time` changes at every rewrite |
| `status` | string | `open`, `full`, `closed` |
| `why` | string | for `closed`: `leader` (closed by the leader), `logout` (the leader had logged out), `replaced` (the leader opened another one) |

- **Texts**: no `|` (the game's escape sequences), no control characters, no spaces at the ends; otherwise the owner rule rejects the record (`owner`). The same function cleans the form's fields before writing.
- **Owner rule** (`Groups.ValidRecord`): the id begins with the `author`'s GUID; each field as above; `rev ≤ 100`.
- **Definition in `Store.SETS`**: `groups = { feature = "groups", volatile = true, firstHandOnly = true, maxBytes = 384, owner = Groups.ValidRecord, expires = … }`, at the end of `Store.SET_ORDER`.
- **Retention** (`expires`): a record is removed 10 minutes after `ends`, or 10 minutes after `time` if `status ≠ open`; a record that arrives already past that is rejected (`expired`, as today). Cleanup runs at login and every 60 s while the view is open.

### 6.3 Open or closed: every client's rule

A listing is shown **open** only if all of these hold:

1. `status == "open"`;
2. `ends` > server time;
3. the leader is **online** in the last roster read (offline = *abandoned*);
4. `need.t + need.h + need.d > 0` and `have < size`;
5. it is the leader's **most recent** open listing (a leader has only one open listing: an older one is shown closed, `replaced`).

Otherwise it is shown closed with the reason (*Full*, *Expired*, *Leader offline*, *Closed*) for 10 minutes, then disappears. The leader's client also writes the state, so whoever arrives later reads it:

- `full` when `need` reaches zero or the game's group reaches `size` (`Compat.Group.Size()`);
- `closed`/`logout` at the next **first login**, for their own listings still open and not expired (not after a `/reload`: a leader's `/reload` does not close the group);
- `closed`/`replaced` on the old one when they open a new one; `closed`/`leader` from the *Close* button.

### 6.4 The activity table

`Data/GroupActivities.lua`: `{ mapID, kind = "dungeon" | "raid", size, min, max, name }` (`name` in English, as a fallback).

- **Content**: the dungeons and raids of the base game (levels 1–60), plus those the client reports in game: at start, if `C_LFGList.GetAvailableCategories`, `GetAvailableActivities` and `GetActivityInfoTable` exist (they are in the dump), every activity of the dungeon and raid categories adds or corrects the row of its `mapID` (`maxNumPlayers` → `size`, `minLevel`, `maxLevelSuggestion`). Which instances Forever really has is confirmed in the M9 trial **[to verify]**.
- **Name shown**: `GetRealZoneText(mapID)` (in the dump) in the client's language; if it does not answer, `name`; if the instance is not in the table, `Instance <mapID>`.
- **On the wire** only the `mapID` goes: a client with a different table still accepts the listing (the `mapID` is an integer in its range) and shows it with the game's name. The leader's form offers only the instances of the table; `size` of an unknown `mapID` is the one written by the leader (2–40).

### 6.5 Applications: the `GAPP` message

A new type, only in `WHISPER` (`Codec:RegisterType("GAPP", { g = "string", k = "string" })`, priority `ALERT`): `g` = id of the listing, `k` = what.

| `k` | From → to | Other fields |
|---|---|---|
| `apply` | applicant → leader | `r` = role (`t`, `h`, `d`), `c` = optional comment (0–60 characters, same rules as texts), `l` = level |
| `cancel` | applicant → leader | — |
| `accept`, `decline` | leader → applicant | — |
| `full` | leader → applicant | the listing filled up or closed while the application was waiting |

With M18's group finder ([SPEC-22 §4.1](SPEC-22-group-finder.md#41-the-gapp-message)) a request can offer **several roles** (issue #382): `r` stays the first one, the one this section reads and that is preselected, and `rs` carries them all; *Accept* carries the role chosen by the leader. The rules of this section apply to the first role; an M9 client does not see the others.

Rules of the **applicant** (the *Apply* button checks them before sending):

- **GRP-05** It sends only to the **leader**: the name of the character with the `author` GUID in the roster, who must be online; never on `GUILD`. Nobody else knows who applied.
- It does not apply to a listing of its own account; its own level is between `min` and `max`; the chosen role has `need` > 0; one application per listing (a new one replaces the old one), at most 3 pending in total; after a `decline` it waits 10 minutes for the same listing.
- It accepts an answer only from the `author` character of the listing (GUID from the roster) and only for a listing it applied to.

Rules of the **leader** (`Groups:OnApply`):

- **GRP-06** It accepts a `GAPP` only if: the sender is in the roster and not of its own account; the listing is its own and open (§6.3); `k` and `r` are valid. At most **10 `GAPP` per minute per sender** (the others are ignored) and **40 pending applications per listing** (beyond that, it answers `full`).
- Pending applications are in `char.groups.apps[id] = { [name] = { r, c, l, at, guid } }` (`name` in the form of the files, [SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space); saved, so a `/reload` does not lose them) and are deleted when the listing closes; those of the applicant are in `char.groups.mine`. **Never** in `Store`, never synchronised.
- When the leader closes the listing (button or `full`), it sends `full` to every pending applicant. An expired or abandoned listing sends nothing: every applicant sees it closed on its own (§6.3) and removes its own application.

### 6.6 Accepting and inviting

**GRP-07** The leader clicks *Accept* on an applicant. In the same click handler:

1. checks: the leader is alone or is leader of the game's group (`UnitIsGroupLeader("player")`, or `C_PartyInfo.CanInvite()`); the group is not full (`Compat.Group.Size() < size`); if the group has 5 people and `size` > 5, no invitation and the text `Convert your party to a raid first.` (Accord never calls `ConvertToRaid`);
2. `Compat.Group.Invite(name)`: `C_PartyInfo.InviteUnit` (in the dump; the old global `InviteUnit` is **not** in Forever's dump, `Compat` keeps the fallback), with names containing a space as in [SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space);
3. `need[r]` goes down by one, `have` goes up by one, the listing is rewritten; `GAPP accept` is sent; if `need` reaches zero, `status = "full"` and `GAPP full` to the others.

*Decline* sends `GAPP decline` and removes the application. Accord does **not** accept applications by itself, does **not** invite without the leader's click and does **not** answer the game's invitation on the applicant's behalf. Inside an instance the `GAPP` messages wait in the queue like every message (NET-05); whether `InviteUnit` works from an addon on Forever and during the chat lockdown in instances is verified in the client (**[to verify]**, "Real client" criterion of M9.6).

### 6.7 Whoever arrives later: the `GASK` message

Listings published while a client was offline are not in the digests (GRP-03). A client asks for them with `GASK` (new type on `GUILD`, `Codec:RegisterType("GASK", {})`, priority `NORMAL`):

- **when**: when the Groups view is opened if in this session it has not sent a `GASK` in the last 10 minutes; or 60–90 s after the first `HELLO` of a first login, if `groups.match` is on (§6.10, on by default since migration 5: so normally every login sends a `GASK`);
- **field `h`**: string of 4-byte fingerprints (`Hash.Fast(id .. ":" .. rev)`) of the open listings it already has, at most 60 (240 B);
- **answer**: every client with an open listing of its **own** whose fingerprint is not in `h` sends it to the requester as `REC` (`s = "groups"`) in `WHISPER`, after a random 0.5–3 s, queue key `GROUPS|<requester>`. Only the leader (or their account) answers: it is first-hand.
- **limits**: at most one `GASK` is sent every 10 minutes (`Transport.RATE.GASK = { 1, 600 }`); whoever receives handles one every 5 minutes per sender and answers each requester at most once a minute.
- **the page's *Refresh* button** (issue #569, [SPEC-04](SPEC-04-ui-guild-tab-shell.md)): sends a `GASK` immediately with `u = true`, without waiting for the 10 minutes (counted separately, `Transport.RATE.GASK_CLICK = { 1, 10 }`); whoever receives it handles it and answers at most every 8 seconds per sender (`Groups.CLICK_HANDLE`). An older client ignores `u` and keeps its limits.

No listing starts by itself at login: whoever enters receives only the answer to their own `GASK`, that is the listings open at that moment (with 49 open listings, about 12.6 KB for the whole guild, the worst case; the simulator of §6.8 passes with the notice on).

### 6.8 Limits

| Limit | Value |
|---|---|
| one listing (estimate of `Config.EstimateSize`) | `maxBytes` 384 |
| texts | `act` 40, `note` 80, `meet` 40, application comment 60 characters |
| open listings | one per character (§6.3, point 5) |
| revisions | `rev ≤ 100`; the leader's client rewrites `have`/`need` at most once every 10 s (changes are merged) |
| duration | from 30 minutes to 4 hours; removed 10 minutes after the end |
| `GAPP` | ≤ 200 B encoded; 10 per minute per sender; 40 pending per listing; 3 pending per applicant |
| `GASK` | one every 10 minutes sent; one every 5 minutes per sender handled; `h` at most 60 fingerprints |

- The per-sender limits of [SPEC-11 §6.3](SPEC-11-data-trust.md#63-floods) apply as they are: a rejected `groups` record counts among the rejected (quarantine after 50 in 10 minutes); the decoded text counts toward the 256 KB per minute.
- **Simulator** (`Tests/test_groups.lua`, on top of `Tests/sim`): 50 clients, 5 officers, **50 open listings** (one per client), each rewritten 3 times, 20 applications per minute across the guild, a `GASK` from every client at the first opening of the view, 45 minutes of logins and logouts as in [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation). **The limits of SPEC-02 §4 must hold without changing them** (average ≤ 400 B/min, busiest client ≤ 2 KB/min, cost of a login ≤ 8 KB, aligned ≤ 100 and 200 B/min) and in addition: cost of a `GASK` with 50 open listings ≤ 16 KB for the whole guild; `Transport` queue never above 100. If they do not fit within the limits, M9.6 changes the values of this section and writes it here; a limit of SPEC-02 is raised only with a note in SPEC-10.

### 6.9 How it is built (M9.6)

- `Data/Groups.lua` and `Data/GroupActivities.lua` (after `Data/Digest.lua` in the TOC); nothing visible until M9.7. With the `groups` switch off the module registers no events, has no timers, sends nothing and ignores `GAPP` and `GASK`; the set takes no records (`Store.IsActive`). The protocol version stays 1: a `v0.8.0` client discards `GAPP` and `GASK` as unknown types (NET-01) and a `REC` of a set it does not know.
- **Store and Sync**: `Store.IsVolatile(set)`; `Sync` does not put volatile records in the digest groups, so they do not enter `HELLO`, `BHELLO`, `OHELLO`, `REQ` and pushes; `Store:Check` with `firstHandOnly` rejects another author's record even from an officer (reason `relay`). Backup and exports already have a closed list of sets, without `groups`.
- **Activity table**: 19 dungeons and 7 raids of the base game; `C_LFGList` adds or corrects them at the first read (categories with `isRaid` or with "raid"/"dungeon" in the name, **[to verify]**). `Groups:Post` accepts for `dungeon`/`raid` only a `mapID` from the table and of its kind.
- **Maximum level**: `Compat.Player.MaxLevel()` (`GetMaxPlayerLevel`, 60 if it does not answer). **Invitation**: `Compat.Group.CanInvite()` (alone, or `UnitIsGroupLeader("player")`, or `C_PartyInfo.CanInvite()`, all in the dump) and `Compat.Group.Invite`.
- **Leader's writes**: `Post` first closes their own open listing (`replaced`); the id is the larger of `char.groups.next` and the own ids already known, plus one. `Update` and `Accept` rewrite at most every 10 s (changes in between are merged); `Close` and `full` write immediately. Revision 100 is kept for closing: `Update` stops at 99. At the first `PLAYER_ENTERING_WORLD` of a login (not after a `/reload`) the own open listings are closed with `logout`, as soon as the guild is known, without `GAPP full` (applicants see the leader offline on their own).
- **Applications**: the leader answers `full` also to an application for an own listing that is no longer open or for a role it no longer seeks (before counting it); ten `GAPP` per minute per sender count `apply` and `cancel` together. The applicant stops waiting (`closed`) as soon as the listing is no longer open on their client, even if a newer listing by the same leader replaces it; the answers are forgotten an hour after the listing has gone.
- **Cleanup** (`Groups:Tick`, every 60 s, and at start): removes expired records, forgets the applications of listings no longer open, and announces `GROUPS_CHANGED(id)` when a listing's state changes without messages (expired, leader offline).
- **`GASK`**: `Groups:Ask()` (the view will call it on opening); after the first `HELLO` of a login it starts by itself only if the `groups.match` notice is on (`settings.notify.groups.off.match = false`). The fingerprint is `Hash.Fast(id .. ":" .. rev)` over 4 bytes.
- **Simulator** (`Tests/test_groups.lua`, 50 clients, 5 officers, 1% loss): a `GASK` with 49 open listings costs 12.6 KB to the whole guild (measured without loss); 45 minutes with rewrites, 20 applications per minute, a `GASK` from each and logins and logouts: average 62 B/min, busiest client 124 B/min; steady state 4 B/min on average, 7 for the busiest; `Transport` queue at most 2. The limits of §6.8 stay as they are.

### 6.10 The Groups view (M9.7)

View `groups` (*Groups*, itIT: *Gruppi*, order 40), in the style of the default groups panel, with [`ui-style.md`](ui-style.md):

- **List**: kind (icon), activity, levels, roles sought (icons with the number), `have/size`, leader, age, time left. Filters (owner, 2026-11-29): the chips *All*, *Dungeon*, *Raid*, *Quest* and *PvP* (`Groups.FILTER_KINDS`); below, activity (`Widgets.Select`), the *Fits my level* chip with the `person_check` icon and the three role chips *Tank*, *Healer* and *Damage* with the icons `role_tank`, `role_healer` and `role_damage`, for every class, even more than one together, each with its own tooltip; text search. Listings of kinds without a chip (*Elite*, *Farming*, *Professions*, *Help*, *Other*: the form and older clients still make them) are seen only with *All*. In a narrow window the second row wraps. Default order: the most recent. The filters are saved in `account.settings.groupFilter`. Closed ones stay grey for 10 minutes.
- **Form** *Post a group*: kind, activity (for dungeons and raids a `Widgets.Select` of the table, the instances suited to the player's level on top; otherwise text; for *Help* the current zone, `GetRealZoneText()`, already filled in), levels (default those of the activity), size, roles sought, note, meeting point, duration (30 min, 1, 2, 4 hours; default 2). *Post*, *Update*, *Close*. Posting a second one asks to close the first.
- **Applicants** (leader only): name, class, level, role, comment, age; *Accept*, *Decline*. `groups` provider of the Action Center: one row of urgency 3 per pending applicant (`Bob wants to join as healer`), which opens this list.
- **Applying**: *Apply* with the **preselected** role: the first role sought among those saved in the game's Group Finder (`C_LFGListRoles.GetSavedRoles()`, in the dump); otherwise the role in the group (`UnitGroupRolesAssigned("player")`); otherwise the first the class can do (table `Groups.CLASS_ROLES`). With M10 the season declaration comes first. Next to the listing the state: `Applied as healer, waiting`, `Accepted: watch for the invitation`, `Declined`.
- **`groups.match` notice** (on by default since migration 5, §3.7): a new listing whose kind is in the saved filters, that suits the level and seeks a role the player can do; at most one every 5 minutes; held like every notice (§4).
- The manual page *Groups* in English only (the Italian page was removed with the docs becoming English only); the demo shows 6 listings and 2 applicants.
- **How it is built (M9.7).** Three pages in the selector: *Groups* (the list; below, the chosen listing with *Apply* or *Withdraw*), *Post a group* (the form) and *My group* (the applicants, with their number on the page's name and on the tab). `UI/GroupsModel.lua` does everything that can be tested without frames. The roles per class are `Groups.CLASS_ROLES`; the season declaration is `Groups.SeasonRole()`, which today does not answer and which M10 replaces. `C_LFGListRoles.GetSavedRoles` is read with the fields `tank`, `healer`, `dps` (the dump does not describe them, **[to verify]**).
- **Filters**: kind, level and roles are saved; the activity and the search apply to the session. A saved filter that contains a kind without a chip becomes *All*: `Groups:MigrateFilter()` rewrites it once when the saved data is loaded, and `Groups:Filter()` reads it that way anyway (no schema step: the shape does not change). No role chosen = no limit in the list; for the notice the chosen roles among those of the class count, and if there is none all the class's roles apply. The notice always requires the level to fit, even with *Fits my level* off.
- **Notices**: `groups.applicant` goes out for a new application or one that changes role. `groups.match` looks at a listing only once, when it sees it open (`notify.seen.groups`, the first time only the snapshot); turned off by the player, it enters the history as *muted* (NTF-01), with the same limit of one every 5 minutes; those *muted* entries do not count among the unread notices of the summary at login (§5), because the player does not want them (kind field `optIn`). The `groups` module of `Notify` has `feature = "groups"`: with the switch off it has no rows in Settings.
- **Actions**: the `groups` provider's row has order 5 (the first among rows of equal urgency and time). *Post* with a listing already open asks for a second click within 8 seconds. The demo puts listings and applications in place only with the switch on.

## 7. The game's Group Finder, in private (M9.8)

### 7.1 What the dump says

In the Forever 1.60.1 dump (`../WoW-Addons/docs/api.json`, consulted, not copied) there is `C_LFGList`:

- `CreateListing(createData)`, with `LfgListingCreateData` = `activityIDs`, `questID`, `isAutoAccept`, `isCrossFactionListing`, **`isPrivateGroup`**, `newPlayerFriendly`, `playstyle`, `generalPlaystyle`, `requiredDungeonScore`, `requiredItemLevel`, `requiredPvpRating`; `UpdateListing(createData)`; `RemoveListing` (among the client's globals, not in the documentation);
- `GetActiveEntryInfo()` → `LfgEntryData` with **`privateGroup`**; `HasActiveEntryInfo`, `IsPremadeGroupFinderEnabled`, `GetPremadeGroupFinderStyle`, `GetAvailableCategories`, `GetAvailableActivities`, `GetActivityInfoTable` (`fullName`, `mapID`, `minLevel`, `maxNumPlayers`, `categoryID`…);
- events `LFG_LIST_ACTIVE_ENTRY_UPDATE`, `LFG_LIST_ENTRY_CREATION_FAILED`, `LFG_LIST_ENTRY_EXPIRED_TIMEOUT`, `LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS`; `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN` (`isTainted`, `function`).

What it does **not** say: the creation data has no name or comment (the title comes from the activity, the comment from the game's box, the Classic-style "LFGListing" interface: `LFGListingComment_*`); the dump **does not mark** protected functions. Accord therefore treats `CreateListing`, `UpdateListing` and `RemoveListing` as **protected**: they need a player click and no combat.

### 7.2 Rules

- **LFG-01 Never public**: Accord creates a listing in the game only with `isPrivateGroup = true`, never changes it with `UpdateListing` and writes no text (neither name nor comment). After `LFG_LIST_ACTIVE_ENTRY_UPDATE`, if `GetActiveEntryInfo().privateGroup` is not `true` (the server ignored the field), the capability becomes `missing` for that client version (`account.gameFinder = { build, state }`, saved: it is no longer offered) and the `groups.game` notice `The game listed the group publicly. Remove it?` goes out with the *Remove* button (one click: `RemoveListing`).
- **LFG-02 Only from the leader's click**: `CreateListing` and `RemoveListing` are called **only** in the `OnClick` handler of an Accord button pressed by the leader (*Also list privately in the game's Group Finder*, *Close*, *Remove*), never from a timer, an event, a message or a command; never in combat (button disabled); only if the player is alone or leader of the group.
- **LFG-03 No taint**: Accord does not touch the game's Group Finder frames (`LFGListingFrame`, `PVEFrame`…), does not call the game interface's `LFGListing*` functions and does not hook. If `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN` names Accord, the capability becomes `restricted` for the session, the button disappears and `/accord debug` says so.
- **LFG-04 Capability** `gameFinderPrivate` (new in `Compat.FEATURES`): `available` when `C_LFGList.CreateListing`, `RemoveListing`, `GetActiveEntryInfo` and `GetActivityInfoTable` are functions and `IsPremadeGroupFinderEnabled()` is true; for a listing it is offered only if it is `dungeon` or `raid` and there is a game activity with the same `mapID` (§6.4). Other kinds do not have the button.
- **LFG-05 Closes with the guild listing**: the client remembers the listing created by Accord (`char.groups.game` = id of the guild listing). The leader's *Close* calls `RemoveListing` in the same click. When the guild listing closes by itself (full, expired) and the game's one is still there (`HasActiveEntryInfo`), the `groups.game` notice goes out with *Remove* (one click). The game removes by itself the full listing (`LFG_LIST_ENTRY_EXPIRED_TOO_MANY_PLAYERS`) and the expired one (`…_TIMEOUT`); when the leader logs out **[to verify]**.
- **LFG-06 Who sees it**: a private group is seen by the leader's **friends and guild members** **[to verify]**: also friends outside the guild. The box's tooltip says so: `Your friends outside the guild can see it too.` (itIT: `Lo vedono anche i tuoi amici fuori dalla gilda.`) It is the leader's choice, with their click.
- **LFG-07 Without the capability** nothing is offered and no text appears: the group finder of M9.6–M9.7 remains the only one. M9.8 writes the outcome of the trial here and in the M9 checklist.
- Applicants who come from the game's Group Finder are handled in the game's window; Accord sees only the size of the group (`have`).

### 7.3 Outcome and how it is built (M9.8)

- **Outcome of the dump (2026-11-25)**: the capability **exists**. The Forever 1.60.1 dump (build 70170) has in `C_LFGList` `CreateListing` and `UpdateListing` (with `LfgListingCreateData.isPrivateGroup`), `RemoveListing` (among the globals), `GetActiveEntryInfo` (with `LfgEntryData.privateGroup`), `HasActiveEntryInfo`, `IsPremadeGroupFinderEnabled`; the events of §7.1 and `ADDON_ACTION_BLOCKED`/`_FORBIDDEN` (`RestrictedActions` system). The dump does **not** say whether these functions are protected nor whether the server respects the field: the game's Classic-style interface (`LFGListing*`) has no "private" box. M9.8 therefore builds the feature with the rules of §7.2 and the trial in the client stays in the checklist of M9.10 (§10).
- **Files**: `Data/GameFinder.lua` (after `Data/Groups.lua` in the TOC); in `Core/Compat.lua` the group `Compat.LFG` (`Has`, `Enabled`, `ActivityFor(mapID)`, `CreatePrivate(activityID)`, `Remove`, `HasEntry`, `EntryPrivate`) and the capability `gameFinderPrivate` in `Compat.FEATURES`, with the five `lfg.*` APIs in the `/accord debug` probe. `Has` requires `CreateListing`, `RemoveListing`, `GetActiveEntryInfo`, `HasActiveEntryInfo` and `GetActivityInfoTable` to be functions; otherwise the capability is `missing` and nothing is offered.
- **Creation** (`Compat.LFG.CreatePrivate`): `{ activityIDs = { id }, isPrivateGroup = true, isAutoAccept = false, isCrossFactionListing = false, newPlayerFriendly = false }` and nothing else; `UpdateListing` is never called. The activity is the client's first one with the same `mapID` (categories of `GetAvailableCategories`, activities of `GetAvailableActivities`).
- **Only from the click**: the calls that write are in `GameFinder:List`, `:Remove` and `:CloseWith`, called only from `Model.GameList`, `GameRemove`, `Close`, `Submit`, `Update` and `Accept` of `UI/GroupsModel.lua`, that is from the view's `OnClick` handlers. The button is in *My group*, next to *Close group*: *Also list in the game's finder* (with the tooltip of LFG-06) or *Remove from the game's finder* when there is a listing made by Accord; disabled in combat.
- **After creation**: the client waits for `LFG_LIST_ACTIVE_ENTRY_UPDATE`; if `privateGroup` is not `true` (even when the field is **missing**) the listing counts as public: `account.gameFinder = { build, state = "missing" }`, capability `missing`, notice `groups.game` *The game listed your group publicly. Remove it?*. `LFG_LIST_ENTRY_CREATION_FAILED` and a listing removed by the game (expired, full) make it forget `char.groups.game`.
- **`groups.game` notice** (level `alert`, new kind of the `groups` module, switch *My group in the game's Group Finder*): public, or *Your group is closed but still in the game's Group Finder. Remove it?* when the guild listing closes without a click (full after a join, expired, logout). Notices have no buttons: clicking the notice opens *My group*, where *Remove* is the button. One per listing per session.
- **Blocked** (LFG-03): `ADDON_ACTION_BLOCKED`/`_FORBIDDEN` with Accord's name and a `LFGList`/`Listing` function (or without a function) make the capability `restricted` until the next load.
- **Switch**: with `groups` off the module registers no events, offers nothing and `List`/`Remove` answer `off`.
- **Test**: `Tests/test_game_finder.lua` with the mock `Tests/mock/68_lfglist.lua`, where `CreateListing` and `RemoveListing` work only inside a click (the mock's `Widget:Click` is a hardware event) and otherwise send `ADDON_ACTION_BLOCKED`.

## 8. Addon census (M9.9)

### 8.1 What is shared

- **CEN-01** The **loaded** addons of this character: for `i` from 1 to `C_AddOns.GetNumAddOns()`, `name` (the folder), `title` and `security` from `C_AddOns.GetAddOnInfo(i)`, loaded if the second value of `C_AddOns.IsAddOnLoaded(i)` (`loaded`) is true, version from `C_AddOns.GetAddOnMetadata(name, "Version")`. All in the dump; reads only.
- **Left out**: Blizzard's addons (`security == "SECURE"` or a folder starting with `Blizzard_`); addons installed but not loaded (disabled, load-on-demand not yet loaded, with errors). Accord itself **is** included (the versions in use are needed).
- **Cleanup**: folder ≤ 64 characters; version ≤ 40 characters, otherwise none (the rule of `Compat.Addon.State`); title without colour codes (`|c…`, `|r`), icons (`|T…|t`) and other `|` sequences, at most 48 characters, and it is not sent if it equals the folder.
- **CEN-02 A single read**: `Compat.Addon.Loaded()` (new) gives the list sorted by folder, with the same calls and the same rules as `Compat.Addon.State` of M10.2.

**Relation to M10.2.** `Data/Integrations.lua` today recognises only the known raid and loot addons (`Integrations.KNOWN`) **on the player's client**, with `Compat.Addon.State(folder)` and, for FDCP, the API level; its header already says that who among **the other** members has them comes from the census and that it keeps no field of its own. M9.9 therefore **reuses** that read (the same path of `Compat.Addon`, the same key: the **folder name**, the same version limit) and **replaces nothing**: `Integrations:Detect` stays the source for the own client and for the level; the census adds the view of the others. M9.9 adds `Integrations:Holders(id)`, which reads the census with the folder from `KNOWN` and gives the accounts that have that addon loaded with the version; while `Features.raid` is off nobody calls it.

### 8.2 The `addons` set

One record per character, `id` = its GUID, `author` = a character of the same account (like `contacts`); a **normal** set: in the digests, relayed by officers (NET-11), saved. In the digests it sits **apart** from the older sets (§8.7), so a client that does not know it compares the same digests as before.

| Field | Content |
|---|---|
| `l` | list of `{ folder, version, title }` (version and title may be missing), sorted by folder |
| `more` | how many addons were left out for the limit |
| `del` | `true` for a withdrawal written by a version that still had the switch (§8.3): no `l` |

- **Limits**: at most **120 entries**; `maxBytes` 6144 (estimate); beyond that, the first ones in folder order are kept and `more` says how many are missing. On the wire the `REC` is compressed (SPEC-02 §2).
- **Owner rule** (`Census.ValidRecord`): `id` is a character of the author's account (`SameAccount`); each entry respects §8.1; no control characters or `|`; with `del` no `l`.
- **When it goes out**: at first login, 60–120 s after the first `HELLO`, **only if the list differs** from the own record; when it changes during the session (an `ADDON_LOADED` of a load-on-demand addon: new check after 60 s, at most once every 10 minutes); and with the same content if the own record is more than 30 days old, so that retention does not remove an active member.
- **Retention**: 60 days from `time` (`expires`); whoever left the guild is not counted (§8.5) and their record expires.

### 8.3 The switch

- **No switch** (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): the list is always shared. Before there was `account.settings.shareAddons` (on by default, Q11); a saved value is ignored.
- **CEN-03** This client writes no withdrawals. A record with `del = true` from a previous version is accepted (it removes it from the counts); on the own records the next check publishes the list again.
- *What I share* ([SPEC-11 §5](SPEC-11-data-trust.md#5-what-i-share-panel-m76)) adds the row with `ShareModel.Add("addons", …)`: *Loaded addons* · the whole guild · at login and when they change · how many addons and the first 5 · *always shared*.

### 8.4 Who sees what (SPEC-10 Q11)

| Data | All members | Officers and GM |
|---|---|---|
| how many accounts use an addon, the share, the versions | yes | yes |
| **who** uses an addon | no | yes |
| their own list (their own account marked in every row) | yes | yes |

The choice is the one **decided by the owner** (2026-11-24, [SPEC-10 Q11](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner)) and lives in one place only, `Census.NAMES_VISIBLE_TO = "officers"`. It is a rule **of the interface**: the records reach the whole guild; keeping them really private would need the officer channel (S5, not proven). Decided by the owner as proposed ([SPEC-10 Q17](SPEC-10-risks-open-questions.md#2-open-questions-for-the-owner), 2026-11-25); the manual and *What I share* say so.

### 8.5 Counts

- **Unit = account** (alts grouped with the reciprocal list of `accounts`; a character without an `accounts` record is an account on its own). An account **uses** an addon if the non-deleted record of at least one of its characters **in the guild** lists it.
- **Denominator**: the guild's accounts with at least one non-deleted census record. The view always says so: `Out of 34 members who run Accord and share their list.` (itIT: `Su 34 membri che usano Accord e condividono l'elenco.`) Whoever does not have Accord is not known.
- **Versions**: the different versions, each with the number of accounts.
- `CENSUS_CHANGED` after a new record, a roster change or a guild change (calculation collected for 1 s).

### 8.6 The view

View `addons` (*Guild addons*, itIT: *Addon della gilda*, order 70): a table with name (the title, or the folder; the folder in the tooltip), users, share (%), versions (the most used and `+N`); search; sorting by every column (default: users, descending); the denominator sentence above the table. An officer clicks a row and sees who: the accounts (main's name and characters) with the version. The own row is marked. Manual page in English only.

### 8.7 How it is built (M9.9)

- **Files**: `Data/Census.lua` (after `Data/GameFinder.lua` in the TOC), `UI/GuildAddons.lua`; in `Core/Compat.lua` `Compat.Addon.Loaded()` (`C_AddOns.GetNumAddOns`, `GetAddOnInfo(i)`, `IsAddOnLoaded(i)`, `GetAddOnMetadata`; `nil` if the client does not have the calls: then nothing is published) and the two capabilities `addons.GetNumAddOns`, `addons.GetAddOnInfo` of `/accord debug`. In `Net/Store.lua` the `addons` set with `feature = "census"` and `summary = "extra"`.
- **Entries**: `{ folder, version, title }` as a positional table; `""` = without version when there is a title. `|` sequences are removed from version and title; the size limit applies to the estimate of `Config.EstimateSize` (about 70–100 B per entry: with long titles the 6144 B arrive before the 120 entries).
- **Separate synchronisation in the digests** (`Net/Sync.lua`): `v0.8.0` does not know the set; if its records entered the author's digest, an old client and a new one would never find themselves aligned and would resend records at every `HELLO`. Therefore every author with a census has **one more entry**, with the key `"+" .. GUID`: in `c` of the `HELLO` (same format as `s`), in `cb` of the `BHELLO` (**12 blocks** of 3 bytes, each 8 neighbouring blocks of the 96; the message stays under 512 B) and in `c` of the `DIGEST`. `s`, `b` and `d` are identical to before. Towards whoever did not send those fields nothing of the census is pushed, requested or compared; with the switch off the fields are not sent and those received are ignored. The `BHELLO` threshold counts only the authors of the other sets. A `REC` of an unknown **or off** set is ignored without counting against the sender. A set added later does not enter this digest (a client that knows only the census would compute a different `c` forever): the recipe catalogue has its own, `rc`/`rcb`, and the mentors' offers theirs, `mn`/`mnb` (in `v0.12.0` they were still here, by mistake) ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)).
- **When**: `SYNC_HELLO` (the first of the session or of the new guild) arms a check after 60–120 s; `ADDON_LOADED` and a record of the own account arrived from the guild ask for another after 60 s, at most one every 10 minutes; *Clear guild data* too. In demo mode nothing is published; the demo has its own invented lists (`DemoData.Build().addons`).
- **Reading**: `Census:Summary()` (counts, never names), `Census:Who(folder)` (applies `NAMES_VISIBLE_TO`; the own entry is always there, even if not shared: `shared = false`, not counted), `Census:Count(folder)`, `Integrations:Holders(id)`. Expired records are not counted even before being removed. `CENSUS_CHANGED` collects for 1 s.
- **View**: the denominator sentence, the table (column *Versions* sorted by number of versions, then by the most used) and below the chosen row who uses the addon (for a member only the own entry).
- **Test**: `Tests/test_addons_census.lua`, with the `C_AddOns` mock by index. In the simulator: the lists reach everyone and whoever enters later (from the authors and, for those offline, from the designated officer), also with the blocks; a client without the census receives nothing more, asks for nothing and rejects nothing; **50 clients with 60–110 addons each** (records of about 5–6 KB estimated) stay within the budget of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation). The measured numbers are in SPEC-02 §4.
- **Cost to keep in mind**: the first time whoever enters receives everyone's list (about 1–2 KB compressed per character), from the online authors and from the designated officer; then only changed lists travel.

### 8.8 Pinned addons (owner, 2026-11-30, [ADR 0033](../adr/0033-pinned-addons-one-officer-record-requests-by-hand.md))

Officers mark the addons that **everyone should have**.

- **Data**: the `addonpins` set (`feature = "census"`), a single record `pins`: `{ l = { { folder, title? }, … } }`, in folder order, **at most 20**, 3072 bytes (if the titles do not fit, only the folders stay). Only officers and Guild Master write and relay it (NET-12, `authorAny`); an empty list removes everything; the highest `rev` wins (of two changes at the same moment one is lost). Separate digest `pins` (`pn`/`pnb`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)); an earlier client ignores the set and the fields.
- **PIN-01** Only an addon **already in the list** is pinned, with the star of its row (full = pinned). No name written by hand.
- **PIN-02** Pinned ones sit **on top** with any ordering; a pinned one that nobody shares still has its row (0 members). A pinned row that the account does not have (neither loaded on this character nor in its own record) says *You don't have it*. The sentence above the table counts the pinned ones. No automatic notice.
- **PIN-03** Under a pinned addon an officer has two tabs, *Has it* and *Missing*: the missing ones are `Census:Without` (only those who share a list), online ones first, with the character they are online with or how long since they were seen. For a member the view stays that of §8.6.
- **PIN-04** *Notify* (and *Notify all online*) sends `APIN { f = folder }` in `WHISPER` to the online character: **once every 24 hours** per account and addon. Whoever receives it shows the `addons.pin` notice (*Boss asks you to install Details!*, level `alert`, can be muted) only if the sender is an officer in the own roster, the addon is pinned, it is not loaded and no other has arrived for that addon in the last 24 hours. The message carries no texts. An earlier client does not know `APIN` and ignores it.
- **PIN-05** *Whisper* opens the chat box with the sentence already written (*Our guild asks everyone to have the addon X. Could you install it?*): **the officer sends it**.
- **Local**: `GuildKey:Data().addonPins = { sent, got }` (when it was asked and received), never sent.
- **Files**: `Data/AddonPins.lua`, `UI/GuildAddons.lua`. **Test**: `Tests/test_addon_pins.lua`. **[to verify]** in the client: `Compat.Chat.OpenWhisper` with a name containing a space.

## 9. Tests per step

| Step | Test | What it proves |
|---|---|---|
| M9.2 | `Tests/test_actions.lua` | three providers in one list, order of §2.2, a row disappears when the thing is resolved in its own view, the limit of ACT-02, a failing provider does not stop the others |
| M9.3 | `Tests/test_notify.lua`, `Tests/test_toast.lua` (place, dragging, stack, pause, icons, look) | M5's options work as before; a kind that is off does not go out but enters the history; 200 entries and 30 days; NTF-04–NTF-08 |
| M9.4 | `Tests/test_quiet.lua` | held in combat, in an instance and in quiet hours (also past midnight), go out once and in order |
| M9.5 | `Tests/test_digest.lua` | empty and silent if nothing has changed; never the name of who gave a like; nothing after a `/reload`; the first time only the snapshot |
| M9.6 | `Tests/test_groups.lua`, `Tests/test_features.lua` | a listing from outside the guild or with a false author is rejected (even from an officer); applications reach only the leader; full, expired and abandoned close on every client; `GASK`; the simulator with 50 open listings within the limits of §6.8; with the switch off nothing is accepted or sent |
| M9.8 | `Tests/test_game_finder.lua` (`C_LFGList` mock) | without the capability nothing; with the capability creation only from the click, always private, closed with the guild listing; a listing that became public turns the capability off |
| M9.9 | `Tests/test_addons_census.lua` | counts over many authors; whoever turns it off disappears from the counts; a changed list replaces the old one; a list that is too long is cut; old ones expire; no Blizzard addons; `Integrations:Holders` |

## 10. What remains to verify in the client

- The `SOUNDKIT` ids for the notice sounds (§3.4).
- `C_PartyInfo.InviteUnit` from an addon, with names containing a space and inside an instance during the chat lockdown (§6.6).
- `GetMaxPlayerLevel`, `GetRealZoneText(mapID)` and which dungeons and raids Forever has (§6.4); `C_LFGListRoles.GetSavedRoles` (§6.10).
- Whether private listings exist on Forever, who sees them, whether `CreateListing`/`RemoveListing` require a hardware event and whether the game removes the listing when the leader logs out (§7).
- `C_AddOns.GetAddOnInfo` by index and the value of `security` of Blizzard's addons on Forever (§8.1); how large the real lists are against the limit of 120 entries and 6 KB, and how titles and versions are written (§8.7).
- For the pre-pull check (§12): the values of `GetInventoryItemDurability`, whether auras are secret before a pull inside a raid, and the spell ids of the flasks and food of Forever.

## 11. Words in guild chat (#510)

`Data/ChatWords.lua`, module `words` of the notification centre (kind `word`; level *normal*; a chat line and a toast by default like the others, a sound only if the player chooses it in the card *Notices*). The aim: a crafter hears *enchanter* or *summon* and an officer hears their name without watching the chat.

- **Off until chosen.** The setting `account.settings.chatWords = { words = {…}, name = false }`: the words the player adds and the switch *My character's name*. With no word and the name off the handler returns at once and reads nothing. There is no other switch (ADR 0031): the module's outputs (*Notices* card) are the player's.
- **Where.** The card *Words in guild chat* of **Settings**: the switch for the name, a field and the *Add* button, then one row per word with an icon that removes it (tooltip *Remove this word*).
- **What is a match.** The event `CHAT_MSG_GUILD` (an event handler: it returns nothing to the game, so no line is changed, held or hidden). The message loses its links and colours, both sides go through `Normalize.Fold` (case ignored also for accents, Greek and Cyrillic) and the word must be a **whole word**: the characters around it are not letters or digits of a script that uses spaces (ASCII, Latin, Greek, Cyrillic). A Han or Hangul word has no spaces around it and is found inside a sentence. At most **one notice per message**, and **never for the player's own messages** (the character, the characters of the account, the name the client gives).
- **Limits.** At most **10 words** of **2 to 24 characters**, no `|`, `[` or `]`, no duplicate (case ignored); the messages are looked at up to 512 bytes. A **pause of 120 s** between two notices of the same word (in memory; the notice also uses its own key, `w:<word>`, so an unread one is updated and not repeated). A message or sender that the client hides (a secret value) or gives as something else than text is not read.
- **Combat and instances.** The notice goes through `Notify:Post`, so the rules of [§4](#4-quiet-hours-m94) apply: nothing comes out during a fight or in an instance (the player's own setting) and what waited comes out after, once.
- **Local only.** The notice carries the **word** that matched and the **sender's name** (already on the player's chat), never the message: no text of a message is saved or sent. The notices of this module are **never kept** in the saved variables (`session`: they leave the history at logout and after a day). `Net/` and `Engine/` are untouched. `/accord debug` shows counts only (words, messages looked at, notices told).
- `Tests/test_chat_words.lua`.

## 12. The pre-pull check (#516)

`Data/PrePull.lua`, module `prepull` of the notification centre (kind `check`, level *normal*; a chat line by default, a toast and a sound if the player chooses them in the card *Notices*). The aim: at a ready check of a guild raid the player sees, for themself alone, the two or three things people forget: a worn item about to break, a flask or food about to end.

- **Local only.** Nothing is sent and nothing is said to the group or the guild: no chat message, no ping, no record. Only the **player's own** durability and the player's own helpful auras are read (the unit `player`); nothing about another player is read or shown. The group is looked at only to know whether this is a guild raid (below). The notice is never kept in the saved variables (`session`, one hour). `Net/` and `Engine/` are untouched.
- **When.** The event `READY_CHECK`, and only when the switch `personal` is on, the notification centre is on, and this is a **guild raid**. Outside one the module returns at once: no reading, no line.
- **A guild raid** is defined by the rule the guild security already has ([SPEC-26 §3.8](SPEC-26-guild-security.md), Q214, now one function, `SecurityCross.IsGuildRaid`): the player is in a **raid group** of at least **10** people ([`RAID_MIN`](../../AzerothAccord/Data/PrePull.lua): a smaller raid group is none) with at least **10 guild members** in it, or **at least half of the group**. The guild members are counted by the same reading as the co-play records (`CoPlay:GuildMembersInGroup`, `UnitIsInMyGuild`, the player included). A member whose identity the client hides counts as unknown, so the count can only come out too low: silence, never a wrong line.
- **What it says**, only when there is something to look at, in one line joined with `;`:
  - **Durability**: the lowest of the worn items (`GetInventoryItemDurability`, slots 1–19, a slot without durability is skipped). *Lowest durability 24%* below **25 %**; *an item is broken* at 0. At 25 % or more: nothing.
  - **A known flask or food** that ends within **10 minutes**: *flask ends in 6 min*, *food ends in 2 min*.
  - When the line is said and the auras could not be read: *flask and food: not readable now*.
  - When nothing is said, **nothing** is said: no "all good" line, no entry in the history.
- **Flask and food, without the language.** The dump (`../WoW-Addons/docs/api.json`) has the calls to read the player's auras (`C_UnitAuras.GetAuraDataByIndex(unit, index, filter)`, `C_Secrets.ShouldAurasBeSecret`) and an `AuraData` with the spell id, the duration and the end, but **no field, filter or call that says that an aura is a flask or is food** (`C_Spell.IsConsumableSpell` and `C_Item.IsConsumableItem` are about spells and items that are consumed, not about the aura left behind). The name of the aura changes with the language, so the only language-free key is the **spell id**, and a list of ids is only as complete as what is known of the client. So Accord shows a flask or food **only when its id is in the list and it ends soon**, and **never says that one is missing**: an unlisted flask would be reported as missing every time. `PrePull.FLASKS` holds the four flasks of the original game (Titans, Distilled Wisdom, Supreme Power, Chromatic Resistance) **[verify on Forever]**; `PrePull.FOODS` is **empty** until the ids are read in the game (the checklist says how). Question Q332.
- **Auras that are secret.** `C_Secrets.ShouldAurasBeSecret` true, a call refused, a missing `C_UnitAuras`, or a field that is a secret value: the auras count as **not readable** (`Compat.Auras.Player`), which is never *missing*. A hidden aura among readable ones does not hide the others.
- **Combat and instances** ([§4](#4-quiet-hours-m94)). The notice goes through `Notify:Post`. Unlike the others it is **not held by an instance** (`inInstance = true` on its kind: the ready check of a raid happens inside it); it **is held by a fight** and by the player's quiet hours, and a line held until after the ready check is over (`READY_CHECK_FINISHED`) does not come out (it stays in the history until logout). The other notices stay held in the instance as before. A toast that waits behind others while an instance holds is shown at the release, like any toast.
- **Switch.** No new switch of the player (ADR 0031): the module has its own outputs in the card *Notices* (chat on, toast off, sound off by default), like every module; with all of them off the line is only in the history. The release switch `personal` of `Core/Features.lua` is the module's feature, as for the rest of Personal.
- **How it is built.** `Compat.Gear.Lowest()` and `Compat.Auras.Player()` read the game behind `Core/Compat.lua` (guarded, `pcall`, a secret value is never looked inside); `PrePull:Parts()` decides what the line says; `PrePull:OnReadyCheck()` posts. The pieces of the line are translated when the notice is made (it is never kept, so it never has to be read in another language). `/accord debug` shows counts only (ready checks, in a guild raid, told, silent, auras not readable), never a value of the character.
- `Tests/test_prepull.lua` (with `Tests/mock/96_prepull.lua`), and the cases of the exception in the same file.
