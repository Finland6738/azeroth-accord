# SPEC-11: Data trust

**Since M31.5 (2026-12-22):** §6.2 to §6.5 (fake authors, repeated revisions, floods of summaries, the block summary, the 1000 logins) describe M25's sync, which is gone from the code; the new engine has its own limits and tests ([SPEC-29 §5.3, §6.4, §12](SPEC-29-sync-engine.md#53-limits)). The limits of the transport in §6.1 to §6.3 (sizes, malformed messages, the quarantine of a sender that floods) still hold for every message of `Net/Transport.lua`, and the rest of this specification is unchanged.

Specification of milestone M7 ([roadmap](../roadmap/M7-data-trust.md)): every value says where it comes from and how old it is, alts outside the guild show their guild, and the demo mode, the personal backup, the "what I share" panel and the limits against malicious clients and very large guilds arrive. Each section names the step that delivers it; steps M7.2–M7.7 have no design choices to make beyond these.

Code names, fields and interface texts are in English (with the Italian translation in the language file `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)).

## 1. Provenance labels (M7.2)

### 1.1 Sources

Every value shown carries a **source** and, when the source knows it, the time at which the value was observed (`observedAt`, server time in seconds). The four sources are the ones `Data/Roster.lua` already gives to professions ([SPEC-05 §1](SPEC-05-roster-alts-contacts.md#1-members-table)), plus the notes:

| Source | Meaning | `observedAt` | Examples |
|---|---|---|---|
| `native` | read now from a game API ([ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md)) | none: the value is current | roster, professions and Discord of the club, native recipes (there `observedAt` = the time of the server's answer) |
| `shared` | from a record of another player received through synchronisation | `time` of the record (the time at which the author's client wrote that version) | shared professions and recipes, contacts, list of alts, bank snapshot, likes |
| `own` | read from the player's character, on this computer | `time` of the own record, or the time of the reading | the player's own professions and recipes, own alts |
| `note` | inferred from a member's public note (ACC-05) | none | "declared in the note" |

Rules:

- The **native value always wins** (ADR 0010): the label is the one of the source that gave the value shown, not of all those that know it.
- A `shared` value also keeps the **author** of the record (`author`, GUID). The sender that relayed it (an officer, NET-11) is not saved and not shown.
- A `shared` record is rewritten only when it changes (no new `rev` for an identical record, [SPEC-05 §3](SPEC-05-roster-alts-contacts.md#3-characters-of-the-same-account)): its age is therefore "how long the value has not changed", not "how long nobody has checked it". The texts say so ("updated 40 d ago").

### 1.2 The age

`age = max(0, ServerTime() - observedAt)`: a `time` up to one hour in the future is allowed by the shape rules ([SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)) and counts as age zero. The text reuses the `AGO_*` keys that already exist and the same scale as `RosterModel.LastOnlineText`, moved into a single function, `Dates.Age(seconds)` (`Core/Dates.lua`, [ui-style §9.18](ui-style.md#918-dates-and-times-issue-489-review-u-10-2026-12-03)), which `Provenance.AgeText`, `Shell.Ago` and the guild profile use:

| Age | Text (English / Italian) |
|---|---|
| less than 60 s | `just now` / `adesso` |
| less than 1 h | `%d min ago` |
| less than 24 h | `%d h ago` |
| less than 60 days | `%d d ago` |
| less than 730 days | `%d mo ago` (months of 30 days) |
| beyond | `%d y ago` |

### 1.3 The widget

A single widget for all views: `Widgets.Provenance(parent)` with `SetSource(info)`, where `info = { source, observedAt, author, set }` (the last two only for `shared`). It is a small text (`text-3`, `small` size of [`ui-style.md`](ui-style.md)) next to the value, with no colours written in the file:

| Source | Label | Tooltip (first line) |
|---|---|---|
| `native` | `game` / `gioco` | `From the game, read now.` |
| `shared` | the age (`3 d ago`); without a date `guildmate` / `da un membro` | `Shared by <author>, updated <age>.` |
| `own` | `your data` / `dati tuoi` | `Read from your own character, <age>.` |
| `note` | `public note` / `nota pubblica` | `Declared in <member>'s public note. Accord cannot check it.` |

**Member card** (owner, 2026-11-30): a row with source `native` **does not show the `game` label**, which is the normal case; the provenance is in the row's tooltip. The other labels stay. The other views do not change.

The **author's name** in the tooltip is, in order: the name in the roster (`Store:MemberByGUID`), the name the author gives to themself in their own `accounts` record, otherwise `a former guild member` / `un ex membro della gilda`. Never the GUID. The name goes through the same cleaning as contacts (the `|` character doubled, [SPEC-05 §4](SPEC-05-roster-alts-contacts.md#4-contacts)).

Where it appears (M7.2 criterion): profession cells in the Roster table (only in the cell's tooltip, so as not to widen the column), member card (every profession, every contact, every alt, the addon version), header of the recipe list, total of likes (source `shared`, age of the most recent entry of the book that concerns the account) and the bank snapshot (per tab, next to the name of whoever read it).

### 1.4 Dimming of old shared values

A `shared` value older than the threshold of its type is shown **dimmed** (value and label in `text-3`) and the tooltip adds a second line: `Not updated for <N> days: it may be out of date.` `native`, `own` and `note` values are never dimmed.

| Data | Threshold | Why |
|---|---|---|
| snapshot of a bank tab, money | **7 days** | the bank changes every day; a request made on a week-old stock is often wrong. Whoever opens the bank rewrites the snapshot, so an active guild almost never sees the dimming |
| shared professions and recipes | **60 days** | a recipe list changes little: it is rewritten only when the member opens the profession and something has changed (PRO-06). Two months is more than a levelling phase and less than the co-play retention (90 days): beyond that, the member probably no longer uses that profession |
| other guild of an alt (§2) | **30 days** from `seen` | the guild is the one of the alt's last login: after a month it may have changed without anyone knowing |
| addon version (`addonVersion`) | **30 days** | one release per milestone ([ADR 0020](../adr/0020-one-version-per-milestone.md)): a version older than a month is probably outdated |
| BattleTag, Discord | **180 days** | they rarely change and the author's client rereads them at every login: such an old value comes from a member who has not logged in for months |
| bank logs, likes, co-play | **none** | they are history (entries that do not change) or sums, not snapshots of a state |

The thresholds live in a single table, `Provenance.DIM_DAYS = { bank = 7, recipes = 60, altGuild = 30, addonVersion = 30, contacts = 180 }`, so a change touches one line. Tests (`Tests/test_provenance.lua`): age text at the edges of the scale, one hour in the future, every source in the widget, every threshold one second before and one second after, the author's name in the three cases, Italian.

## 2. The guild of alts outside the guild (M7.3)

Owner's decision of 2026-11-20 ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md), note of M7.1): the guild of every listed character is shared, together with the day of its last login with the addon. Like the list, it is always shared (D3) and has no switches.

### 2.1 Local data

`AzerothAccordDB.chars[<realm>][<GUID>]` already has `guild` (the guild key `<realm>/<guild>`) and `seen`. M7.3 changes the reading at every login of the character (`Accounts:RegisterSelf`):

| Situation at login | local `guild` | new field `guildAt` |
|---|---|---|
| in a guild and the name is known (`GuildKey:Current()`) | the guild key | time of the reading |
| `Compat.Guild.InGuild()` says `false` | `""` (no guild) | time of the reading |
| in a guild but the name has not arrived yet | unchanged | unchanged |

Today a character that left a guild keeps the old key (`nil` is passed and the value stays): for this reason an entry **without `guildAt`** (written before M7.3) shares no guild until that character logs in once with M7.3.

### 2.2 Fields of the `accounts` record

Every entry of `chars` ([SPEC-03 §1](SPEC-03-data-model.md#1-accounts-and-characters-accounts)) can have two new fields, **only for characters outside the guild of the record** (`inGuild = false`):

| Field | Value | Absent |
|---|---|---|
| `guild` | the guild name (the part after `/` of the key, at most 24 characters as in the game; longer is cut) or `""` = no guild | guild unknown (old entry, or earlier client) |
| `seen` | the day of the last login with the addon, as server time rounded to the start of the UTC day (`seen - seen % 86400`) | unknown |

- Characters in the roster (`inGuild = true`) do not carry them: their guild is this one and their last login is told by the game (`GetGuildRosterLastOnline`, native).
- `seen` is rounded to the day so as not to share the exact time of an alt's logins, and because "seen 3 days ago" is enough: this way a record changes at most once a day per alt.
- A change of `guild` or `seen` is a change of the record: the comparison that avoids useless `rev`s (`sameChars`) takes them into account.

### 2.3 Size

The record must stay within the limit of the set that **earlier clients also have** (`Store.SETS.accounts.maxBytes` = 4096 B estimated with `Config.EstimateSize`): an old client rejects a bigger record (`size`), so the limit is not raised. The `chars` list stays within `Accounts.MAX_BYTES` = 3600 B (the rest of the record uses about 210).

Estimate per entry (GUID of 20 characters, name of 12, realm of 10): today about 151 B; outside the guild with the guild (up to 24 characters) and `seen` up to 206 B; in the roster it stays 151 B. A list of 23 characters in the roster fits the limit, a typical one (8 in the roster and 10 outside) uses about 3.3 KB.

If the list does not fit, the order says who stays:

1. the character itself (always, it is the owner's rule);
2. the characters in the guild roster, by level and then name (they are needed for the **mutual list**: removing one would break the account);
3. the characters outside the guild, by most recent `seen`, then level and name.

Whole entries are removed from the end until the list fits (as today); the maximum of 40 entries stays. Test: an account of 40 characters with long names and guilds produces a record ≤ 4096 B that a client of the previous version (today's `Store`) accepts.

### 2.4 Reading and interface

- A character outside the guild listed by several records of the same account takes `guild` and `seen` from the entry with the **highest `seen`** (the alt that played most recently knows the newest thing). On a tie, the record with the most recent `time`.
- Texts (member card, alt rows in the grouped Roster, in place of `not in guild`):

| Data | English text | Italian text |
|---|---|---|
| `guild` = name | `Other guild: <name> · seen <age>` | `Altra gilda: <nome> · visto <età>` |
| `guild` = `""` | `No guild · seen <age>` | `Nessuna gilda · visto <età>` |
| `guild` absent | `Not in guild` (as today) | `Non in gilda` |
| `seen` absent | the same row without `· seen <age>` | |

  `<age>` with the scale of §1.2, in days (`today` / `oggi` for the current day). The row has the `shared` label with the author of the chosen record, and is dimmed after 30 days (§1.4).
- Characters known **only from a public note** (ACC-05, `hint = true`) show no guild, only `declared in the note`.
- The guild name is someone else's text: it goes through the contact cleaning (no control characters, `|` doubled) and is never a link.
- The guild change of an alt is seen after that alt has logged in (it updates `AzerothAccordDB.chars`) **and** a character of the account that is in this guild has published its own record again (at its login, or immediately if it is itself in the guild). The wiki explains it: the information is as old as the alt's last login, and the alt's guild sees nothing of the Accord data of this guild.
- **Earlier clients**: they ignore `guild` and `seen` (`Accounts.Rebuild` reads only the fields it knows) and keep showing `not in guild`.

## 3. Demo mode (M7.4)

`/accord demo` fills every view with an **invented guild**. It is for trying the addon without a guild, for showing it, for tests and for images.

### 3.1 Behaviour

- `/accord demo` enters; `/accord demo` again (or `/accord demo off`, or the strip's button) exits. You can enter even without a guild and without a network. A `/reload` or leaving the game ends the demo: it never stays on.
- A **strip** at the top of the panel (standalone window and tab of the Guild window), above the tabs, in the theme's `warning` colour: `Demo: invented guild. Nothing is sent or saved.` / `Demo: gilda inventata. Non si invia né si salva nulla.` and the button `Exit demo` / `Esci dalla demo`. The title bar and the sync status row say `Demo` instead of the number of guildmates.
- **Nothing is sent**: `Transport:Send` refuses every message with the reason `demo` and the queue stays as it was (waiting messages leave after the exit); incoming messages are discarded (counted as `demo` in `/accord debug`). Sync stops the timers as at a guild change. What is lost in the meantime is repaired by synchronisation after the exit (the first `HELLO` leaves 10–30 s later, as at login).
- **Nothing is saved**: on entry `Config.db.account` and `Config.db.char` point to deep **copies** of the saved tables; the global variables `AzerothAccordDB` and `AzerothAccordCharDB` (the ones the game writes) are not touched. Everything done in the demo (a like, a bank request, a main, the theme) goes into the copies, which are thrown away at the exit. `GuildKey:Data()` for the demo guild gives an in-memory table that never enters `guilds`.
- The player's data are not seen: the player's character too is invented (§3.2).
- At the exit the real tables come back, the real guild (event `GUILD_CHANGED` with the real key: the views redraw as at a guild change) and synchronisation restarts.

### 3.2 The layer above Compat

Views read the game only through `Compat`. M7.4 adds `Compat:SetOverlay(overlay)` / `Compat:ClearOverlay()`: while an overlay is active, the functions of `Compat.Player` (GUID, name, realm, class, level) and `Compat.Guild` (roster, `InGuild`, `GuildName`, `GuildRealm`, `PlayerRank`, `RankIsOfficer`, `RequestRoster` which does nothing) answer from the overlay and do not call the game. The optional native sources (professions and Discord of the club, native recipes of the guild, bank, BattleTag) answer "not available", so the views use the demo's shared data as when the server does not give them. Capabilities (`Compat:Feature`) do not change during the demo. Only `Core/Demo.lua` uses the overlay.

### 3.3 The invented guild

`Data/Demo.lua` builds the data with a deterministic generator (fixed seed: two entries give the same data) and **without client calls**, so it also loads outside the game. Minimum content, so that every view has something:

| Data | Content |
|---|---|
| guild | name `Demo Guild`, realm `Demo`; 5 ranks (Guild Master, Officer, Veteran, Member, Initiate), the first two officers |
| roster | 60 members with **invented** names from a fixed list in the file (no real player name, [ADR 0019](../adr/0019-design-previews-original-art-invented-data.md)), all classes, levels from 10 to the maximum, zones, 15 online, last logins up to 90 days; two names with a space (first and last name, §6.6) |
| the player | a member of the demo, an officer, with three characters: so the officer views are seen too |
| accounts | 20 accounts with the addon, 1–4 characters each; among the alts one in another guild (`Wandering Stars`, seen 3 days ago), one without a guild, one seen 45 days ago (dimmed), and a member with `alt: <name>` in the note |
| contacts | BattleTags in the form `Name#1234` and invented Discord names |
| recipes | 3 professions with lists of real game spellIDs (the names are given by the client), one with `observedAt` 70 days ago (dimmed) |
| co-play | 30 days of observations among the members with the addon, with at least two small groups visible in the map |
| likes | 40 entries of the book |
| bank | 3 tabs (one officers-only) with real itemIDs, money, 30-day logs, 6 requests in every state |
| guild settings | default `guildcfg` (raid `accord`, loot `none`) |

The demo records respect the shape rules and the owner rules of `Store` (tests pass them through `Store:Check`). The preview tools of [ADR 0019](../adr/0019-design-previews-original-art-invented-data.md) (`tools/make_mockups.py`) can load `Data/Demo.lua` with Lupa and take names and values from there instead of having their own; M7.4 does not require it.

Tests (`Tests/test_demo.lua`): every view, the card, the Settings page and `/accord debug` open in the demo without a guild, without a network and without errors; after actions that would write (like, request, main, theme, Discord name) the exit leaves `AzerothAccordDB` and `AzerothAccordCharDB` identical to before (serialisation comparison) and the `Transport` send counter unchanged; a message received during the demo enters neither of the two stores.

## 4. Personal backup (M7.5)

A text to copy that carries the player's **own** data to another computer.

### 4.1 Format

```
AZACCORD1:<checksum>:<body>
```

- `AZACCORD` is the fixed header, `1` the **format version** (an integer; it grows when the content changes in a way an old addon would not understand).
- `<body>` = Base64 (the same as `Codec`, alphabet `A–Z a–z 0–9 + /`, with `=`) of a format byte followed by the CBOR of the content, compressed with Deflate when it shortens (byte `1`) or not (byte `0`): the same encoding as network messages ([SPEC-02 §2](SPEC-02-network-protocol.md#2-format)), with the same libraries.
- `<checksum>` = the first **8 lowercase hexadecimal digits** of the SHA-256 (`Hash`) of the `<body>` text. It is not a protection against forgers (anyone can recompute it): it serves to recognise a text cut or changed in the copy.
- The text is on a single line; at import, spaces and line breaks are removed before reading it. Maximum length **256 KB** (262,144 characters) both on output and on input.

### 4.2 Content

The CBOR is a table `{ v = 1, made = <server time>, addon = <version>, account = {...}, guilds = {...} }`:

| Part | What | From where |
|---|---|---|
| `account.token` | the account token | `AzerothAccordDB.token` |
| `account.chars` | the characters of the account, by realm, with the local fields (`name`, `classID`, `level`, `guild`, `guildAt`, `seen`, `added`, `answered`) | `AzerothAccordDB.chars` |
| `account.mains` | the main chosen for each realm | `AzerothAccordDB.mains` |
| `account.settings` | the account settings (appearance, notifications, Discord name) | `AzerothAccordDB.settings` |
| `guilds[<key>]` | for each known guild: the **own records** of the sets `accounts`, `contacts` and `recipes`, that is those whose `id` (or `char` for recipes) is a character of the account | `GuildKey:Data(key).store` |
| `guilds[<key>].kudos` | (M14.5) the **kudos received**, `{ e, r, s, day, at }`, which no other computer has ([SPEC-18 §8](SPEC-18-board-polls-kudos.md)); a backup that contains them is of format **2** (`v = 2`), without them it stays format 1 | `GuildKey:Data(key).bulletin.kudos` |
| `guilds[<key>].community` | (M15.5) `{ decks, santa }`: the account's **quiz decks** and **Secret Santa keys**, which no other computer has ([SPEC-19 §2.6](SPEC-19-community.md#26-local-data)); never the organiser's secret nor the received keys. A backup that contains them is of format **3** (`v = 3`); an import adds what is missing and does not change what is there | `GuildKey:Data(key).community.quiz.decks`, `.santa.keys` |
| `personal.todo` | (#523) the **to-dos** of Personal ([SPEC-23 §2.11](SPEC-23-personal.md)): `{ t, c?, due?, done?, at }`, at most 200; not the marks of what the reminders have already said, and not the ones ticked off more than 30 days ago | `AzerothAccordPersonalDB.todo.list` |
| `personal.blacklist` | (#523) the **blacklist** ([SPEC-23 §2.7](SPEC-23-personal.md#27-the-blacklist-page-m1910)): `{ name, realm, why, guid?, by?, at, upd }`, at most 500; not `seen`. These are **data about other people**: never sent, only in the text the player copies | `AzerothAccordPersonalDB.blacklist.list` |

`personal` sits next to `account` and `guilds` and **does not raise the format** (`v` stays what it was): an older addon does not look at the content keys it does not know, so it imports the rest and leaves out these two parts. A backup without `personal` imports as always. The text (256 KB) and content (1 MB) limits are the same as before: with both lists full the text fits.

The following **never** go in (the blacklist is not a record of others: it is what the player wrote): records of other players (even if the author is an officer who relayed mine), co-play (these are observations that name others), bank snapshots and logs (they are guild data), bank requests (they carry officers' decisions; they come back through synchronisation), the like book and the queue and list of likes given on this computer (they name others; after the restore a second vote for the same account is rejected by the notary as already given, `dup`, because the restored token gives the same pseudonym), the like salt, the guild settings, the per-character settings (`AzerothAccordCharDB`: the window position belongs to the computer), the outgoing queue. Test: in an export from a full guild no GUID and no name that is not of a character of the account appears.

The export says, above the box: `Keep this text private: it holds your account token. Someone who publishes your token blocks your likes until they stop.` (the known risk of [SPEC-07 §2](SPEC-07-reputation-social.md), `conflict`).

**Data about other people** (#523, owner's decision of 2026-12-03, Q264): when the blacklist is not empty, under the same notice there appears, **before exporting** (in the Settings card) and above the text (in the box): `It also holds data about other people: your blacklist (players: %d), with your reasons. Do not share it.`

### 4.3 Interface

A **Backup** card in the Settings page with two buttons: **Export** opens a read-only multi-line box with the text already selected (Ctrl+C); **Import** opens an empty box in which to paste (Ctrl+V) and the **Check** button. `/accord backup` also opens the card. In the demo and with read-only data (newer schema, [ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)) import is not available and the card says why; export in the demo is not available.

### 4.4 Validation

In this order; at the first error the text is rejected **entirely**, nothing changes, and the box says the reason:

| # | Check | Message (English) |
|---|---|---|
| 1 | empty, over 256 KB, or without `AZACCORD<n>:<8 hex>:` | `This is not an Azeroth Accord backup.` |
| 2 | version greater than the one the addon knows | `This backup was made by a newer version of Azeroth Accord. Update the addon and try again.` |
| 3 | different checksum | `The backup is damaged or incomplete: copy the whole text again.` |
| 4 | Base64, Deflate or CBOR unreadable, over 1 MB decompressed, `v` different from the header | same message as 3 |
| 5 | shape: token as the `Config` rule (24 Base64 characters), valid realms and GUIDs (`Player-…`), names of 1–48 characters, settings according to `Config.rules` (an unknown or wrong value is an error, not a restore of the default), every record with the shape and owner rule of `Store` and its character in the backup's list; the `personal` parts (#523): every to-do and every blacklist entry with the shape and limits of its module (text and reason 1–120 bytes, reason required, at most 200 and 500 entries); an unknown key or field of `personal` is ignored | `This backup contains data Accord cannot use (<part>). Nothing was changed.` |
| 6 | **of another account**: the token is different from this computer's **and** this computer knows at least one character, besides the connected one, that the backup does not list | `This backup belongs to another account. Nothing was changed.` |

A new computer (only the connected character, newly created token) accepts the backup of its own account; if the connected character is not in the backup, the preview says so and adds it.

### 4.5 Preview and application

A valid text first shows a **preview** of the differences, then **Import** / **Cancel**:

- token: `kept` or `replaced` (with the note that likes continue with the backup's pseudonym);
- characters: those added (name and realm), those already present; for a present character the entry with the most recent `seen` wins;
- main per realm: the backup's, if different, with the old and the new name;
- settings: every different key, `old → new`;
- own records: per guild, how many are restored (the backup has a higher `rev`, or the computer does not have them) and how many stay (the computer has a newer one: `Store.Compare`). A record is never restored with an older version.

- to-dos and blacklist (#523): how many are added, how many are already here, how many do not fit.

**How they merge** (#523): the rule of the decks and kudos, **what is here stays, what is missing is added**; nothing local is changed or removed. A blacklist entry is the same person by GUID when both have it, and then only by GUID, otherwise by name and realm case-insensitively (never a *maybe*): the local reason stays. A to-do is the same when they coincide, in order, on write time, character and text; text, character and date; write time and character (text changed afterwards): every local entry answers to a single backup entry. An entry removed after the export comes back with the import. When the list is full (200 or 500) what does not fit is **not imported**, and the preview and the result say so. With the personal file not writable (newer schema) the rest is imported and the preview says that these two parts are not. A to-do of a character that has not yet logged in on this computer shows the name from the account's list.

The import writes into `AzerothAccordDB` and, for the `personal` parts, into `AzerothAccordPersonalDB` (never into the network queue), then recomputes the accounts (`ACCOUNTS_UPDATED`), redraws the theme and republishes its own `accounts` record and the contacts if they changed: the `rev` restarts from the restored one. The result is said in one line (`Backup imported: 3 characters, 2 settings, 5 records.`). Implementation note (M7.5): the module is `Data/Backup.lua`, the box `UI/BackupBox.lua`. Of the settings only the keys present in the backup are applied (a key the backup does not have, like a removed Discord name, stays as it is on this computer). A character present in both places takes the backup's entry only if its `seen` is more recent. Tests (`Tests/test_backup.lua`): round trip on an empty client gives the same data; every rejection of the table with its message; a text with one character changed; a backup of another account; a preview with older `rev`s; no data of others in the export; Italian.

**On the new sync engine** (M30.5, [SPEC-29 §10.3](SPEC-29-sync-engine.md#103-keys)): the own records of the present guild are read from the engine and written back as new versions of this computer. A record comes back only when the engine holds nothing for it that is as late as the text's, a deletion included, so an old text brings back no deleted record. The private key is never in the text. The same text, the same checks and the same preview.

## 5. "What I share" panel (M7.6)

A sub-page of Settings (`SettingsView.AddPage("share", ...)`, selector *Settings · What I share · Info*), title `What I share` / `Cosa condivido`. Since 2026-12-02 (#417) the page no longer has the tab of the account's characters (`accounts`) nor those of guild security (`secobs`, `security`): the account record is sent anyway. For every data set that **this character** publishes: who receives it, when it leaves, the current content. The page **has no switches** (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)). The content comes from the records the client keeps with `author` = this character, that is the same ones it has sent or that wait in the queue (every local write leaves as `REC`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)); for each the `rev` and the age (`updated 2 h ago`) are shown. A model without frames, `ShareModel.Describe()`, gives the rows; the test compares the model with `Store` (`Tests/test_settings.lua`).

| Set | To whom | Content shown | Player's choice |
|---|---|---|---|
| Contacts (`contacts`) | the whole guild | BattleTag, Discord name | no, always shared (D3) |
| Recipes (`recipes`) | the whole guild | per profession: name, rank, number of recipes | no: they are the feature itself (Q12) |
| Group play (`coplay`) | the whole guild | the last 7 days: per day how many pairs and how many minutes; the row says the pairs name the companions (by GUID) | no (until 2026-11-30 there was a switch, Q12) |
| Bank snapshots (`bank`) | the whole guild; the tabs only officers see, only to officers | the tabs read (name, number of items), the money, the logs, with the age | no: they are written only by opening the bank |
| Bank requests (`bankreq`) | the whole guild | own open and closed requests (number, the last 5, with the tip) | no |
| Likes | only to the notary, in whisper | how many likes this account has given (kept only on this computer); the guild sees only anonymous totals | no |
| Synchronisation summary (`HELLO`) | the whole guild | the addon version, a fingerprint of which records one has (never the content), and whether one plays with a controller or with mouse and keyboard ([SPEC-05 §1.1](SPEC-05-roster-alts-contacts.md#11-the-dot-of-the-addon-column)) | no |
| Officers only: like-book entries written as notary, guild settings (`guildcfg`), the like salt | officers (the book entries, which are pseudonymous, to the whole guild) | counts and the choice of sources | no |

- The rows for the characters of the account's **other** characters are not shown as published by this one: a row says `Your other characters publish their own records when they log in.`
- When more sets arrive they are added with `ShareModel.Add(id, def)`, like the sections of the card; `def.always` marks the *always shared* row. *Done in M9.9*: the `addons` row (*Loaded addons*, fourth, only with the `census` feature switch on: `def.feature`) with how many addons and the first 5 and the note on the names (Q17) ([SPEC-13 §8](SPEC-13-action-center-notices.md#8-addon-census-m99)).
- **No switch** (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md), which supersedes the answer to Q12 and those to Q11, Q23 and Q85 for the switch part): group play, the addon list, the availability map and the quest diary are always shared, like D3 (alts, BattleTag, Discord) and the features themselves. The keys `account.settings.shareCoplay`, `shareAddons`, `shareAvailability` and `shareQuests` saved by an earlier version stay in the file and are ignored (`Config.RETIRED`; a backup that contains them is accepted without them); a record withdrawn (`del`) by an earlier version is republished at the next check. What remain player choices, made elsewhere: rare sightings and bingo sharing ([SPEC-19 §2.2](SPEC-19-community.md#22-the-guild-and-player-switches)) and the mentor offer ([SPEC-16 §6](SPEC-16-recruitment-trials-mentors.md)).

## 6. Limits against malicious clients and large guilds (M7.7)

What already exists: the shape of messages (`Codec`: 16 KB decompressed at most, unknown types and versions ignored), the shape and trust of records (`Store`: id, author, `rev`, time, size per set, first hand, officers, owner rules), the send limits (`Transport`: queue of 200, intervals per distribution) and of custom requests (20 per minute per sender). M7.7 adds the limits below and tests them.

### 6.1 Sizes

| Limit | Value | Where |
|---|---|---|
| text of a message before decoding | `Codec.MAX_TEXT` (about 21.9 KB) | exists |
| CBOR after decompression | 16 KB (`Codec.MAX_DECODED`) | exists |
| records in a `REC` | **at most 100**; beyond, the whole message is discarded (`count`) and counts as one rejected record (§6.3); the sender splits at 100 | `Sync` (M7.7) |
| authors asked in a `REQ` | 500 (`*`) or 20 (one set) | exists |
| entries in a summary | 2000 | exists |
| a record | `maxBytes` of its set | exists |
| depth of a decoded table | **8 levels** (the message is level 1); deeper is discarded (`depth`) | `Codec` (M7.7) |

Deflate cannot be stopped halfway: the real limit against a "bomb" is the incoming text (about 16 KB compressed) plus the per-sender budget of §6.3.

### 6.2 Malformed messages, fake authors, repeated revisions

| Case | Expected response |
|---|---|
| text not Base64, truncated, unknown format byte, broken CBOR, required field missing or of the wrong type | discarded by `Codec` with the reason, no Lua error |
| record of another author from a non-officer member (fake author) | `relay` (NET-10/11) |
| an `accounts` that lists someone else's character | accepted as the sender's record, but merges nothing (mutual list) |
| record with `author` that does not have the shape of a GUID, non-integer `rev`, `time` more than one hour in the future | `author`, `rev`, `future` |
| repeated revision (same `rev` and same content) or older | `same` / `older`: nothing changes, it is not an error |
| same `rev` of the author with different content | the most recent `time` wins, then the author; only the author's account or an officer can send it (trust) |
| `rev` = `Store.MAX_REV` from a client that wants to "lock" an id | `rev`: beyond the limit of `Store.RevCap` (the seconds from 2025-01-01 to the record's `time`, at least 1,000,000; NET-07 fix of the 2026-12-02 review). The highest `rev` allowed is replaced again one second later: no id stays frozen |
| a Lua error in a handler | caught by the `Bus` (xpcall), logged for `/accord debug` and passed to the game's error handler (`geterrorhandler`) with the stack, once per text and per session (at most 50 different texts); the next message is processed. The game's handler is **not** wrapped (`seterrorhandler`, #571): a wrapper runs for every error of the whole interface and the game charges the execution time to Accord; *Last errors* therefore lists only the errors that Accord catches itself (`Diagnostics.Capture`) |

None of these cases blocks the outgoing queue: receiving and sending are independent.

### 6.3 Floods

Per-sender counters (name given by the server), reset at every guild change:

| Limit per sender | Value | Beyond |
|---|---|---|
| `HELLO` / `BHELLO` processed | 1 every 60 s (an honest client sends 1 every 5 minutes, but after a `/reload` or a new login it sends another within the minute) | counted `flood`; only the last is kept, processed when the minute expires (M7.7: discarding it made whoever re-enters at once wait 15–20 minutes), the others are ignored |
| `REQ` of all sets (`*`) | 10 per minute | ignored |
| `REQ` of one set | 20 per minute | exists |
| decoded text | **256 KB per minute** (an honest client, throttled by ChatThrottleLib to about 800 B/s, sends less than 50 KB of text, which decompressed stay under 200 KB) | the sender is **quarantined** |
| rejected records (not `same`/`older`, nor `expired` or `roster`: a record the sender has not yet pruned or a roster the receiver has not yet read are not its fault, NET-02 and NET-06 fixes of the 2026-12-02 review; nor `carry`, `timeout` or `fingerprint`, M25.5: a carried record that is waiting, for which no guaranteed row has arrived, or that does not give the guaranteed row, which the recipient's own stale copy can cause as well, #666) | 50 in 10 minutes | the sender is **quarantined** |
| carried records waiting (M25.5, [SPEC-28](SPEC-28-sync-v2.md) SYN-19) | 500 per sender, 2000 in total; 10 minutes from the first record of that author and set | beyond the cap they are not kept (`full`); on expiry they are discarded: `fingerprint` if a guaranteed row arrived and does not match, `timeout` if none arrived; neither counts against whoever carried them (#666: a mismatch does not prove a forgery) |

**Quarantine**: for 10 minutes every message from that sender is discarded before decoding; `/accord debug` shows how many senders are in it (never the names, [SPEC-09 §6](SPEC-09-quality-release.md#6-diagnostics-and-reports-m64)). At the end synchronisation repairs what was lost. An officer in quarantine stays an officer: the quarantine touches only messages.

### 6.4 Block summary for large guilds

The per-author summary grows by 11 B per author ([SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)): with 1000 authors a `HELLO` would be 11 KB (45 pieces) and 1000 logins together would send 11 MB on the channel. For this reason:

- **Threshold**: a client that holds more than **200 authors** (non-reserved) sends `BHELLO` instead of `HELLO`. Below the threshold nothing changes.
- **`BHELLO`** (new type on `GUILD`, registered with `Codec:RegisterType("BHELLO", { b = "string" })`): `b` = **96 blocks** of 3 bytes (288 B), `n` = number of authors, `av` = version. An author is in block `floor(m / 2^32 × 96)`, where `m` = (key × 2654435761) mod 2^32 (Fibonacci hash, computed exactly in 16-bit halves: `Sync.BlockOf`); the digest of a block is the sum modulo 2^24 of `Hash.Fast` of key, digest and time of each of its authors (0 for an empty block). An earlier client ignores the type (NET-01).
  - *Changed in M7.7* (§6.5 allows it): the specification said 128 blocks taken from the 7 high bits of the key. Two measurements of the simulator disproved it: (1) `Hash.Fast` gives almost the same high bits to GUIDs that differ only in the last digits, like the characters of one realm, so authors ended up in few blocks (a `BHELLO` of 1000 authors compressed to 69 B: almost all blocks empty); (2) with 128 truly distributed blocks the `BHELLO` weighs 565 B, over the 512 B limit of §6.5. With 96 blocks and the Fibonacci hash it weighs about 440 B (2 pieces) and each block holds about 10 of the 1000 authors.
- **Response**: whoever receives a `BHELLO` computes its own blocks. If one or more differ, only these answer: (a) the **designated officer** for the sender (today's rule, point 2 of SPEC-02 §4) with the authors of those blocks, and (b) a character of the same account as the sender that is online, with only the authors of its own account (and the field `o`, so the sender compares only those). The response is a `DIGEST` (the reserved type) in `WHISPER`: `d = { [block] = per-author summary of that block }` (an empty block is the empty string), priority `NORMAL`, queue key `DIGEST|<sender>`. The responder puts at most **1400 entries** (11 B each: the message stays under the 16 KB of `Codec.MAX_DECODED`; blocks that do not fit wait for the next `BHELLO`); the receiver accepts at most 2000. A `DIGEST` without an own `BHELLO` in the last 10 minutes, or the second one from the same sender for the same `BHELLO`, is ignored (nobody can get records sent without having asked for them).
- **After the `DIGEST`**: the sender compares author by author, as with a `HELLO` today: it asks with `REQ` for what the other is ahead in, and if it can deliver (own account, or is an officer) it sends in whisper what it is ahead in, including the authors the other does not have.
- **Compatibility**: a client uses `BHELLO` only if every officer heard in the last 25 minutes has sent a version (`av`) that knows it (from `v0.7.0`); otherwise it sends the per-author `HELLO` as today. A new client also always answers the per-author `HELLO`s.
  - *Clarified in M7.7*: only an officer of whom a `HELLO` or `BHELLO` (and therefore `av`) has already been heard counts. An officer heard so far only for other messages (a `REC` with which it answered before its first greeting, as after a server restart) does not count yet: otherwise, in the 1000-logins test, almost every member went back to the per-author `HELLO` (11 KB, read by everyone). An earlier client sends `av` in its `HELLO`, so it is recognised at its first greeting (at most 20 minutes in which an old officer does not answer a `BHELLO`).
- **Distributed logins**: the first `HELLO` or `BHELLO` after login leaves after `10 + random(0, 20 + authors / 10)` seconds (1000 authors: from 10 to 130 s), no longer 10–30 s; the period stays 15–20 minutes. An officer sends at most one `DIGEST` every 2 s (the others wait in the queue with their key, so two `BHELLO`s from the same sender give a single answer).

### 6.5 The 1000-logins test

The simulator (`Tests/sim/sim.lua`) adds a scenario: **1000 members**, all with the addon (the worst case), 10 officers, all aligned before a server restart, then all log in within 60 seconds; in the first 10 minutes 50 authors write something; 1% of messages lost, latency 0.05–0.5 s; the first 30 minutes are measured. Limits (the traffic budget of SPEC-02 §4, plus those of the burst):

| Measure | Limit | Measured (M7.7), Windows | Measured (M7.7), CI Linux |
|---|---|---|---|
| a `BHELLO` on the wire | ≤ 512 B (3 pieces) | 437 B, 2 pieces | 437 B, 2 pieces |
| average send per client over the 30 minutes | ≤ 400 B/min | 32 B/min | 32 B/min |
| busiest client (an officer) | ≤ 3 KB/min | 965 B/min | 981 B/min |
| `Transport` queue of every client | never over 100 messages; no `BULK` discarded | at most 22; nothing discarded or expired | at most 14; nothing discarded or expired |
| convergence after the last write | ≤ 30 minutes (1800 s; 25 minutes until 2026-12-10) | 730 s (about 12 minutes) | **1480 s** (about 25 minutes) |
| simulator CPU time for a received `BHELLO` (own blocks cached) | ≤ 1 ms offline | 0.008 ms | 0.005 ms |

In the measured runs: 2000 `BHELLO`s and 132 `DIGEST`s (Windows), 2175 and 152 (Linux) in 30 minutes; about 4 and a half minutes on Windows and a minute and a half on Linux, 3–5 GB of memory offline. The two platforms take different random paths with the same seed (the sizes of compressed pieces change the timings).

**From M14.2 the `BHELLO` limit is 640 B** (still 3 pieces, which carry about 730; [SPEC-10 Q62](SPEC-10-risks-open-questions.md), applied pending the answer): with all the per-type summaries, including `mnb` of the mentors and `btb` of M14, a `BHELLO` of 1000 authors measures 537 B ([SPEC-18 §9.2](SPEC-18-board-polls-kudos.md#92-the-bt-digest), `Tests/test_news.lua`). No existing summary changes shape.

**With pinned addons the limit is 660 B** ([ADR 0033](../adr/0033-pinned-addons-one-officer-record-requests-by-hand.md), 2026-11-30; still 3 pieces): the `pnb` summary brings the `BHELLO` of 1000 authors with all summaries to about 650 B.

**With the Build destination summary the limit is 720 B** ([ADR 0034](../adr/0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md), [SPEC-10 Q117](SPEC-10-risks-open-questions.md), applied pending the answer; still 3 pieces): with `bkb` the `BHELLO` of 1000 authors with all summaries measures **661 B**, 649 B without (M18.10, `Tests/test_buildkit.lua`). With `gpb` of the public profile (M20.2, `Tests/test_guild_profile.lua`) **669 B**, within the 720 B; `gpb` is there only with the `discovery` switch on. With `cdb` of the crafter's cooldowns (#522, [SPEC-17 §3.9](SPEC-17-guild-economy.md#39-the-crafters-cooldowns-issue-522-review-i-27-adr-0052)) the same worst case measures **729 B**: the limit goes to **735 B** (still the three pieces of 255 B, 765; [SPEC-10 Q327](SPEC-10-risks-open-questions.md), decided by the owner on 2026-12-20). The next summary does not fit without raising it again.

**Tight margin on convergence**: on Linux the last write is repaired 20 s before the limit. It is the case foreseen by [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation): a lost message (1%) waits for the next `BHELLO` of whoever has it (15–20 minutes), and with blocks the repair goes through the designated officer, so sometimes two partial periods are needed. The test has not changed; if a future step makes it fail on this point, the choice between raising the limit (with a note in [SPEC-10](SPEC-10-risks-open-questions.md)) and shortening the repair belongs to the owner ([SPEC-10 R9](SPEC-10-risks-open-questions.md)).

**Limit raised to 30 minutes (owner, 2026-12-10).** With sync v2 (M25) and the review fixes #666–#673 the Linux CI measured **1510 s**, 10 s over the 25 minutes, with nothing else out of budget (42 B/min on average, 1085 B/min at most, queue at most 59). The owner chose to raise the limit rather than shorten the repair: 30 minutes is two full periods of the summary that repairs a lost message, the case described above.

If the scenario does not fit the limits, M7.7 changes the parameters of this section (threshold, blocks, delays) and writes it here; a limit is raised only with a note in [SPEC-10](SPEC-10-risks-open-questions.md).

**How it runs (M7.7).** The scenario is in `Tests/test_hardening.lua` ("the 1000 logins"). A thousand copies of the addon in a single process do not fit in a normal test, for this reason:

- the simulator's clients are **lean** (option `lean` of `Sim.new`): they load the libraries, `Core`, `GuildKey` and the network layer, that is everything that sends messages in this scenario; the views and the other data modules are not there;
- the aligned records are the same tables in every store (each has its own index), the mock's roster rows are shared, and the mock's pure decoding functions (Base64, Deflate, CBOR) memoise the result for the same text, which reaches a thousand clients; the roster does not change during the burst, so the server's answer to a roster request (`GUILD_ROSTER_UPDATE`) does not exist;
- a member that is neither an officer nor of the same account as the sender does nothing with a `BHELLO` (§6.4: it does not answer), and in this guild every character is its own account: the simulator does not deliver to them the `BHELLO`s of the other members (option `skip`, counted separately), while those of the officers reach everyone (they read the version from them); what it costs a member to read one is the "CPU time" measure below;
- even so several GB and a few minutes are needed: the scenario runs with `Tests/run_tests.py --long` (or `AZACCORD_LONG=1`), by hand only (the *Long tests* workflow was removed on 2026-12-26, [ADR 0014](../adr/0014-automatic-rules-ci-docs-rule-wiki-sync.md)), not in the suite of every step.

The measurements lead to two changes of the addon, besides the parameters of §6.4: the per-author summary is kept up to date record by record (before, every received record made the hash of all authors be recomputed: with 1000 authors and a thousand clients it was the largest cost, and in the game a useless job for every record), and a `BHELLO` equal to the own blocks is recognised by comparing a string.

### 6.6 Names with a space

On Forever a character can have a full name with a space (`Name Surname`); the sender arrives as `Name Surname` or `Name Surname-Realm`. Rules that M7.7 tests in every data set:

- The name is separated from the realm only at the **last** hyphen that follows (`^(.-)%-([^%-]+)$`); a name without a hyphen belongs to the player's realm. It applies in `Store:Member`, `Transport.IsSelf`, `Roster` and in whisper targets: a single function, `Compat.SplitName`.
- **The forms without realms** (M41.1, [ADR 0064](../adr/0064-one-reader-for-the-names-without-realms.md)). `Name Surname`, `Name-Surname`, `Name Surname-Forever` and `Name-Surname-Forever` are one character. `Compat.ShownName` reads them all as `Name Surname`, only when there surely are no realms (`Player.NoRealms`: none given in the session, and the player is in the world); a first name alone is never completed. It serves the names of FDCP, `Roster:ByName`, `Store:Member`, `Security:GuidOfName`, `Reach.Resolve`, the raid list, the raid groups and the attendance, and every text on the screen. A member is found by the whole name, never by the first name of somebody with another surname.
- **The keys** in signed ids (`Applications.FormKey`, `Blacklist.NameKey`) use `Compat.WithoutForever`, which only takes `-Forever` away: every form understood before M41 gives the same key as before.
- **The files of this computer** (M41.2, [ADR 0065](../adr/0065-names-in-the-saved-files.md)). Without realms a name that is one text is saved as `Name-Surname-Forever`: `Compat.SavedName(name, exact)`, with the rule of `AzerothLib-Client-1.0`. A name that the library is not sure of, or that would not read back, is saved as it is; `exact` asks for the very same text back, for a name that may be published later. **The reader** of a saved name is `Compat.WithoutForever`, for both forms; `Compat.SameName(saved, name)` compares one with a name of the roster without asking the client. The tables are ten: `ahouse.scans[…].who`; per guild `digest.roster`, `bankreqNames`, `officer.queue[].name`, `officer.snap.m[].n`; `partners[…].p[].n` of the Personal file; `groups.apps`, `groups.roles`, `groups.declined` (the name is the key) and `groups.mine[].leader` of the character.
- **With the realm beside the name** (Q464) the name has the same form: `chars[realm][GUID].name` of the account; `chars[GUID].name`, `inventory[realm][GUID].name` and `blacklist.list[id].name` of the Personal file. `Compat.PairSaved(name, realm, before)` writes and `Compat.PairName(name, realm)` reads, by the realm in the file and not by the client. A name whose saved form is over 48 bytes stays as it is. `Accounts:OwnChars`, `Characters:List` and `Get`, `Inventory:Characters` and `Blacklist.NameOf` give the plain name; nobody else reads these fields. The copy is `nameBefore = { at, name }` in the entry.
- **The conversion** (`Data/SavedNames.lua`): 10 s after the login, when the client surely has no realms, a job of the Executor (never in a fight or an instance) changes what is still in the old form, in every guild of the files. Each name changes together with its copy, so a stop loses nothing. The copy is `namesBefore = { at, <table> = { [key] = old } }` in the table that owns the data; it goes after 30 days. Two forms of one player become one entry (ADR 0065, point 7). A file that is done has nothing to change; the schema number stays.
- **Never in that form:** what is sent, signed, hashed or part of an id, the commands for the chat, the keys above.
- **The realm** `Forever` (`Player.NO_REALM`) stands for none: `Compat.ShownRealm` gives an empty text for the screen and the exports. The preview of a backup writes the character's class in its place.
- **Whispers and invites** of the player (the co-play buttons, the request for a recipe): a name with a space is a valid name (`Compat.PlainName`: no `|`, control characters, spaces at the ends or double). The whisper does not go through `/w Name Surname text`, which the game would read as a whisper to `Name`, but through `ChatFrame_SendTellWithMessage` (or `ChatFrame_SendTell` without text), which take the whole name; without these functions nothing opens.
- **Addon whispers**: Accord sends every whisper to the spelling that the game gave last in the sender of that character, then to the roster name and its link form (`Name-Surname`), never to the name alone; `/accord debug` counts the rejected spellings by format, never by name ([SPEC-02 §1.1](SPEC-02-network-protocol.md#11-whisper-recipients)).
- **Public notes** (ACC-05): after `main:` or `alt:` the prefix of **3, then 2, then 1 word** (separators `, ; | /` and end of note) that matches a roster name is tried, case-insensitively: `alt: Name Surname, tank` finds `Name Surname`.
- **Diagnostics**: `Diag.Redact` replaces the whole name and then each of its words of at least 3 characters.
- **Interface**: long names are cut with ellipses in the columns, never wrapped; the tooltip has the whole name.
- **Data**: names with a space round-trip in `accounts`, in the bank logs (`type,name,…`), in requests, in the backup (§4), in the demo (§3.3) and in co-play suggestions.
- **[to verify]** in the game the format of the `CHAT_MSG_ADDON` sender for a name with a space, an addon whisper to such a name, `ChatFrame_SendTellWithMessage` and `C_PartyInfo.InviteUnit` with a name with a space.

Tests (`Tests/test_hardening.lua` and the simulator scenario): every case of §6.2 and §6.3 is rejected without errors and without stopping the queue; the burst respects §6.5; names with a space round-trip.

## 7. What remains to verify in the client

- `GetGuildInfo("player")` of an alt in another guild at login, and the spelling of guild names with spaces and accents (M7.3).
- That the demo's `Config.db` copies never reach the saved file after a `/logout` done in the demo (M7.4).
- Copy and paste of a 256 KB text in a game box, and the time it takes (M7.5).
- The sender format with names with a space, the whisper and the invite to such a name, and the real speed of ChatThrottleLib on Forever for the limits of §6.3 (M7.7).
