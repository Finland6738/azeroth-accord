# SPEC-15: Guild handbook and loot

Specification of milestone M11 ([roadmap](../roadmap/M11-loot-handbook.md)): the **guild handbook**, text pages that the guild's writers (the officers, unless chosen otherwise) write in the game and that every member with the addon reads even offline; the **default pages** (information, rules, FAQ, raid, roster and loot management); the **loot page**, which says which system the guild uses and with which addon, shows who has loaded it and, with FDCP, the summary of its rules. Loot is **described, not computed** (SPEC-10 Q6). Each section names the step that delivers it (M11.2–M11.6; M11.7 is already done, M11.8 is the trial and the `v0.11.0` release). The choices that belong to the owner are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q27–Q33), with a proposal that the code applies until the owner answers. The architecture decision is [ADR 0025](../adr/0025-guild-handbook-pages-shared-on-guild-revisions-local.md).

Code names, fields and interface texts are in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). Record times are server times in seconds (`Compat.ServerTime()`). Lengths are in UTF-8 **bytes** (an Italian accented letter counts 2).

## 1. Principles

The owner's integration rules (2026-11-24, [M10](../roadmap/M10-calendar-raids.md#integration-rules-owner-2026-11-24), RAID-01…RAID-08 of [SPEC-14 §1](SPEC-14-calendar-raids-season.md#1-principles)) apply here too. In addition:

| # | Rule | What it means here |
|---|---|---|
| HB-01 | **Loot is described, not computed** | no score, priority, auction or assignment; the loot page is the writers' text plus two choices (system and addon) and what the chosen addon publishes (§8) |
| HB-02 | **Whoever the guild chooses writes** | only the ranks chosen by the officers, officers and Guild Master always (§3.3); a page from a non-writer is rejected |
| HB-03 | **No guild text in the addon** | the default page templates have only titles and headings (§7); the FDCP suggestion is a text in the interface language, not guild data (§8.5) |
| HB-04 | **It can be read offline** | every page received stays on the client and is read with nobody online (§5) |
| HB-05 | **Traffic is shared** | the texts travel on `GUILD` once for all those waiting for them, never by whisper to each one (§3.6); past revisions do not travel (§3.5); the budget of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) does not rise (§3.7) |
| HB-06 | **Nothing that executes or takes outside** | the text contains no game codes (`|`), is not executed, and a web address is only text to copy (§4, §8.4) |

## 2. Modules, switch, local data

### 2.1 The `raid` switch

All of M11 sits behind the **`raid`** switch of [`Core/Features.lua`](../../AzerothAccord/Core/Features.lua), **turned on** by M11.8 (2026-11-26); `raid` on also turns on `season` (`Features.IMPLIES`). In M11 `raid` covers:

- what it already covers since M11.7: the *Raid* view, `/accord raid`, the choice of the `loot` source, *Loot (FDCP)* in the member card, the FDCP rules summary, the FDCP callbacks for the `loot` source;
- the `handbook` set (M11.2): with `raid` off it is not written, not accepted and not sent (`feature = "raid"` in the `Net/Store.lua` definition), and its separate digest (§3.6) does not enter the `HELLO`s;
- the `handbook` and `loot` records of `guildcfg` (§3.3, §8.1): with `raid` off they are rejected (`owner`) as today, while `sources` and `target` stay accepted (they belong to `season`);
- the *Handbook* view (M11.3, M11.4), `/accord handbook`, the default page templates (M11.5) and the loot page (M11.6), with their notice and the Action Center row (§3.5).

M11.8 turned `raid` on, with M11 complete in the code, for `v0.11.0`; the in-game trial ([checklist](../checklists/M11.md)) is still to be done. The tests turn it on and off, and `Tests/test_features.lua` and `Tests/test_handbook.lua` check that with it off nothing is visible and nothing is sent. Like the other switches, the modules ask `Features.On("raid")` when they act.

### 2.2 New files

| File | Content | Step |
|---|---|---|
| `Data/Handbook.lua` | the `handbook` set, the writers, local revisions, conflicts, the "read" mark; limits before saving, order, the draft | M11.2, M11.4 |
| `Data/HandbookText.lua` | the text reader (§4): blocks, links, search, cleaning | M11.3 |
| `UI/Handbook.lua` | the *Handbook* view: list, reader, search | M11.3 |
| `UI/HandbookEditor.lua` | what a writer sees in addition: editor, preview, revisions, deleted pages, *New page*, *Writers*, arrows | M11.4 |
| `Data/HandbookDefaults.lua` | the default page templates and their one-time seeding (§7) | M11.5 |
| `Data/Loot.lua` | the `loot` record of `guildcfg`, who has the chosen addon, the download address (§8) | M11.6 |
| `UI/LootPage.lua` | the fixed part of the loot page in the reader (§8) | M11.6 |

`Config.VIEWS` adds `handbook` (after `raid`). Command: `/accord handbook [page]` (with the switch off it answers like an unknown command).

### 2.3 Bus events

`HANDBOOK_CHANGED(id)` (a page arrived, written, deleted or seeded; `id` nil = several pages), `HANDBOOK_CONFLICT(id)` (one's own edit was replaced, §3.5), `HANDBOOK_READ(id)`, `LOOT_CHANGED()` (`loot` record changed, or who has the addon). They are added to the header of `Core/Bus.lua`.

### 2.4 Local data

No schema migration: the new keys are added where missing, on first use.

| Key | Content | Section |
|---|---|---|
| `GuildKey:Data().handbook.revs` | `{ [id] = { { rev, author, time, title, body, lost? } } }`, the last `Handbook.KEEP_REVISIONS` (5) versions seen by this client for each page | §3.5 |
| `GuildKey:Data().handbook.read` | `{ [id] = rev }`: the last version read by this **account** | §5.4 |
| `GuildKey:Data().handbook.draft` | `{ id, base, title, body, at }`: the editor's unsaved draft, only one | §6 |

None of this is sent. Local revisions and drafts do not go into the backups (M7.5); the pages do, like the other sets.

## 3. The `handbook` set (M11.2)

### 3.1 The records

A set synchronised on `GUILD`, with one record type:

| Field | Values | Notes |
|---|---|---|
| id | `P:<slug>` | `slug` of 1–24 characters `a-z`, `0-9`, `-`; the default pages have fixed slugs (§7): `info`, `rules`, `faq`, `raid`, `roster`, `loot`; a new page takes the slug from the title (letters without accents, spaces to `-`), with a number if one already exists |
| `title` | 1–40 bytes | without `|`, line breaks or control characters |
| `body` | 0–`Handbook.BODY_MAX` (4000) bytes | the text in the format of §4 |
| `order` | integer 1–99 | the position in the list; at equal order, the title |
| `tpl` | `true` or absent | default page still as the template (§7): no member sees it until a writer saves it |
| `del` | `true` | deleted page: no other field; the record stays forever (about 60 bytes) so that the page does not come back (§7.2) |

`id`, `author`, `rev` and `time` are those of every record ([SPEC-02 §3](SPEC-02-network-protocol.md#3-data-sets)): `rev` is the **page revision** (`Store:Put` writes the kept `rev` plus one, whoever the author of the previous one), and the highest `rev` wins, then the `time`, then the author (`Store.Compare`). A record with other fields is rejected (`owner`). Estimated maximum size of a record 6 KB (`maxBytes = 6144`: the body plus the fields and the estimate margin).

### 3.2 Limits

| Limit | Value | Constant |
|---|---|---|
| Body of a page | 4000 bytes | `Handbook.BODY_MAX` |
| Title | 40 bytes | `Handbook.TITLE_MAX` |
| Live pages (not deleted) | 20 | `Handbook.MAX_PAGES` |
| All bodies together | 32 000 bytes | `Handbook.TOTAL_MAX` |
| Revisions kept on every client per page | 5 | `Handbook.KEEP_REVISIONS` |
| Writes of an account | at most 30 an hour | `Handbook.WRITES_PER_HOUR` |

A write that exceeds a limit does not go out (`Handbook:Save` answers `nil, "size"` or `"pages"`), and the editor says so beforehand (§6). Whoever receives a page beyond `BODY_MAX` or `TITLE_MAX` rejects it (`size`); beyond `MAX_PAGES` or `TOTAL_MAX` it keeps it (the state must converge on all clients), but the view shows only the first 20 by `order` and tells the writers ("The handbook is over its limit: N pages are hidden"). These are the values of SPEC-10 Q29.

### 3.3 Who writes

The **writers** are: the **Guild Master**, the **officers** (the rank with officer chat listening, `Compat.Guild.RankIsOfficer`, the same roster `officer` that NET-12 uses) and the **ranks chosen** by the guild. The choice is a third `guildcfg` record ([SPEC-03 §8](SPEC-03-data-model.md#8-guild-settings-guildcfg)):

| Record | Fields | Who writes |
|---|---|---|
| `handbook` | `ranks = { { i = rank index 1–9, n = rank name 1–32 bytes } }` (at most 9) | only officers and Guild Master (NET-12, `authorAny`, like `sources`) |

Without a record the officers and the Guild Master count: this is the default, in **a single constant**, `Handbook.WRITERS = "officers"` (SPEC-10 Q27). A rank counts only if, in the roster of whoever receives it, the index `i` still has the name `n`: if the guild renames or reorders the ranks, the chosen rank no longer counts until an officer chooses it again (the *Handbook* view says so to the officers). `Handbook.IsWriter(member)` is the only point that decides, and both the editor and the trust rules use it. The rank choice is at the bottom of the *Handbook* view, for officers only.

### 3.4 Trust rules (HBK-01…HBK-06)

- **HBK-01 Writers only.** A page is accepted if the author is a writer according to the roster of whoever receives it and it arrives first-hand (their account, NET-10), or if an officer relays it (NET-11). The author may have lost the rank afterwards (`authorAny`): the page stays valid, but a new revision of it arrives first-hand from a non-writer and is rejected (`authority`). A page from a non-writer is rejected with the reason `authority`, even if it claims to be a revision of a valid page.
- **HBK-02 Form.** Id, fields and limits of §3.1 and §3.2; the title and body pass the cleaning of §4.4 (a body with `|` or control characters is rejected, `owner`: the writing client cleans it first, so only a faulty client sends it).
- **HBK-03 Deletion.** `del = true` is accepted like any revision (HBK-01). After a deletion a page with the same id comes back only with a higher `rev` written by a writer, i.e. only if someone rewrites it on purpose (*Restore* of §6.3); seeding the templates never does it (§7.2).
- **HBK-04 Record order.** `Store.Compare` wins (§3.1). Two edits of the **same revision** (same `rev`, different authors) keep **the more recent** (`time`; at equal time the greater author), so all clients keep the same one; the loser stays as a local revision (§3.5) and its author is notified.
- **HBK-05 Pace.** At most `WRITES_PER_HOUR` revisions an hour per author are accepted by whoever receives them; the others are discarded (`rate`), like the limits of SPEC-11 §6.3.
- **HBK-06 No other source.** No page comes from outside the game: no text imports from other addons, no reading of others' SavedVariables (ADR 0022 point 2). A writer can paste a text into the editor, which goes through cleaning like any written text.

The rejection reason (`authority`, `owner`, `size`, `rate`) reaches the `/accord debug` counter through `Net/Store.lua`, as for `season`.

How it is built (M11.2): the set definition in `Net/Store.lua` has three rules of its own, `writer` (HBK-01, checked first-hand after the relay rule: `Handbook.IsWriter` on the roster entry of the **author**), `rate` (HBK-05: counts only revisions with a `time` within the last hour, so the old pages of a first synchronisation do not count; the counter is in memory, per session) and `replaced` (the replaced record goes to `Data/Handbook.lua` before being overwritten: local revisions and conflicts, §3.5), plus `keepDeleted` (the 60-day cleanup does not remove the `del`s of `handbook`). The `handbook` record of `guildcfg` is accepted by `Integrations.ValidRecord` only with `raid` on; for it `guildcfg` goes from 256 to 768 estimated bytes per record (9 ranks with a 32-byte name).

### 3.5 Revisions and conflicts

**Past revisions do not travel** (SPEC-10 Q28): every client, when a page it holds is replaced by a new revision, puts the old one (`rev`, author, time, title, body) in `GuildKey:Data().handbook.revs[id]` and keeps the last `KEEP_REVISIONS` (5). So history costs no traffic, and a page's history is the one that **this** client saw: whoever was offline during two edits has only the last. The editor says so ("Revisions seen on this computer"). The current revision is always first in the list.

**Edit on top of a revision that changed.** The editor remembers the `rev` it started from (`base`). On saving, if the page held now has a `rev` different from `base` (another writer saved in the meantime), the editor does not write: it shows "This page changed while you were editing (by <name>, <time>)", with the new text in preview and two choices, **Keep mine** (writes one's own version on top, `rev` = the held one + 1) or **Discard mine** (one's own stays as a local revision marked `lost`). No write replaces an already arrived revision silently.

**A real conflict.** Two writers save from the same `base` before either sees the other's edit: both write the same `rev`. All clients keep the more recent one (HBK-04). The client of the **loser's** author, when its version is replaced by one with the same `rev` from another author:

1. puts its own version among the local revisions, marked `lost`, so it is not lost;
2. sends `HANDBOOK_CONFLICT(id)`, a notice (module `handbook`, type `conflict`, level `alert` of [SPEC-13 §3.2](SPEC-13-action-center-notices.md#32-modules-kinds-and-switches)): "Your edit of <title> was replaced by <name>'s edit of the same revision. Your text is kept in the page's revisions on this computer.";
3. adds a row in the Action Center (provider `handbook`, urgency 2) that opens the page's **revisions** (§6) on one's own lost version, until the writer chooses *Restore* (a new revision) or *Dismiss*.

The same when one's own version is replaced by a **newer** revision from the same author than a version of the same `rev` that arrived later and lost here, and the text that arrives is not one's own (RAID-04 of the 2026-12-02 revision): that writer continued from their version (for example by moving the page right after saving it), not from their own. The client remembers it only in memory (`Handbook.Rival`, the set's `transition`, which never rejects); no new field travels, so earlier clients do not reject the pages.

Only the loser's author is notified; the winner and the readers are not. If the author's client was offline when the winner arrived, the comparison is made when it arrives (one's own version is still in `revs` or in the held record).

### 3.6 Synchronisation

The pages are records like the others, but three rules keep traffic low and do not disturb the clients that do not know the set (SPEC-10 R18, [ADR 0025](../adr/0025-guild-handbook-pages-shared-on-guild-revisions-local.md)):

1. **Separate digest.** The `handbook` records do not enter the per-author digest of [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation), nor that of the census, but a voice of their own per author (key of `"#" .. GUID`), sent in the `hb` field of the `HELLO`, `hbb` of the `BHELLO` (a single block of 3 bytes: the writers are few; with 12 blocks like `cb` the `BHELLO` of a 1000-author guild measured 533 B, over the 512 of [SPEC-11 §6.5](SPEC-11-data-trust.md), and so the answering `DIGEST` carries all the voices of the pages) and `hb` of the `DIGEST`. A `v0.10` client does not know the fields and ignores them: its digests do not change and it does not ask for anything forever. Cost: 11 bytes in the `HELLO` for every writer who has written pages.
2. **Never by whisper to each one.** Whoever is ahead does **not** send the pages by whisper to whoever sends a `HELLO` (point 2 of SPEC-02 §4 does not apply to `handbook`). It is whoever is behind that asks, with a `REQ` with `s = "handbook"` and the author's key (point 3), to whoever can deliver (the author's account or an officer), after 5–20 random s; the answer goes on **`GUILD`** with the queue key per author and set, so the same request from several clients goes out once and **all** those waiting for the same pages take them from the same send. Whoever answers ignores for 60 s another request for the same author and set after serving it; a client that sees on `GUILD` the pages it was about to ask for no longer asks.
3. **Long texts in parts.** A `REC` of `handbook` carries **one page** if the page exceeds 1 KB, otherwise several pages up to the 2.5 KB of SPEC-02 §4; the message is compressed (format `1` of SPEC-02 §2) and AceComm splits it into parts of at most 255 bytes, sent in `BULK` through ChatThrottleLib. A lost part loses that message: the missing page is requested at the next `HELLO` of whoever has it (at most 25 minutes). A 4000-byte page of compressed Italian text weighs about 2.7 KB on the wire, i.e. about 11 parts.

The pages' `REQ` carries `g = 1` (answer on `GUILD`); without `g` it is the tailored request of `Sync:RequestSet`, with the answer by whisper. In the `HELLO` the `hb` field is present only if the client holds pages (one voice per writer); in the `BHELLO` `hbb` is always present with the switch on (`Sync.HB_BLOCKS = 1`); the `DIGEST` answering a `BHELLO` carries in `hb` the voices of the differing blocks, and there too whoever is behind asks instead of receiving. Constants in `Net/Sync.lua`: `HB_REQ_DELAY` (5–20 s), `HB_REQ_AFTER` (600 s, §3.7), `HB_SERVED` (60 s). Local changes go out as `REC` on `GUILD`, accumulated for 5 s like the others. A page written while the boss silence is active ([SPEC-14 §10](SPEC-14-calendar-raids-season.md#10-silence-during-bosses)) waits for the end of the encounter. The pages enter the tailored requests (`Sync:RequestSet("handbook", author)`, SPEC-02 §4 point 7) when the view opens a page that the index says exists but that the client does not have yet, with the answer by whisper only to whoever asks.

### 3.7 Traffic

Estimate for the 50-client guild of SPEC-02 §4: a typical handbook of 6 pages of about 1.5 KB (9 KB of text, about 6 KB on the wire); the maximum handbook (32 KB of text) about 22 KB on the wire.

| Situation | Estimate |
|---|---|
| Aligned guild, about ten edits a week | each edit is sent once on `GUILD` (at most 2.7 KB); less than **1 B/min** per client on average |
| The day `raid` is turned on (first exchange): nobody has pages | each page goes on `GUILD` once per wave of requests (rule 2): about 6 KB for the typical handbook, 22 KB for the maximum, for the **whole guild**, plus a copy for each wave of later arrivals; in the 45 minutes of the SPEC-02 §4 scenario less than **20 B/min** per client on average with the typical handbook, less than 60 with the maximum |
| A new member | the whole handbook once: 6–22 KB on the wire, in pages, in `BULK` |
| The `HELLO` | 11 bytes more per writer |

The limit of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) **does not rise for M11**: the average stays at most 450 B/min with the guild on the move, and about 550 B/min only in the first exchange of the availability maps accepted by the owner (SPEC-10 Q26, R17); the busiest client at most 2 KB/min. M11.2 measures in the simulator (`Tests/test_handbook.lua`, with `raid` on, the M10.8 scenario with and without the maximum handbook): if the first exchange of the handbook adds to that of the maps beyond 550 B/min, first it is reduced (the first `REQ` of `handbook` goes out only 10 minutes after login, after the first exchange of the maps), then the owner is asked.

**Measured in M11.2** (`Tests/test_handbook.lua`, 50 clients, 45 minutes of logins and logouts, half the guild never entered, the availability maps at first exchange, the maximum handbook of 20 pages of 1600 bytes written by an officer at the start): without the wait the handbook left the average at 529 B/min but took the busiest client (the writer, who answers the requests) from 2353 to about 2940 B/min. With the 10-minute wait (`Sync.HB_REQ_AFTER = 600`, therefore applied) the average is **531 B/min** (530 without the handbook) and the busiest client **1842 B/min**: within the SPEC-10 Q26 limit. The simulator's text compresses better than real Italian (about 65% of §3.6): in the game the pages' bytes will be more, to be watched in the M11.8 trial.

**Since 2026-11-30** ([SPEC-10 Q122](SPEC-10-risks-open-questions.md)) the limit in this first exchange is **620 B/min** on average and **3072 B/min** for the busiest client (with the M12–M18 features the same measurement without the handbook had risen to 543) and the average with the guild on the move is at most 500.

## 4. The text format (M11.3)

A simple text, written by hand in the editor, designed to be read in the editor box as it is. `Data/HandbookText.lua` splits it into **blocks**, line by line:

| Line | Block |
|---|---|
| `# Title` | level 1 heading |
| `## Title` | level 2 heading (there are no other levels: `###` is text) |
| `- text` or `* text` | bullet list item; two spaces before the sign = second level (maximum 2) |
| `1. text` | numbered list item (the number is written as is) |
| empty line | end of paragraph |
| other | paragraph text; consecutive lines are joined |

Inside a block:

- **Links between pages**: `[[slug]]` (the text is the page title) or `[[slug|text]]` (in the saved text the separator is `¦`: the writer types `|`, which is never saved, and the cleaning of §4.4 writes it as `¦`; the reader recognises that). A link to a page that does not exist, is deleted or is still a template is shown as gray text, not clickable.
- **Section of a page**: `[[slug#title]]` opens the page and scrolls to the heading with that text (case-insensitive).
- **Link to the season page**: `[[season]]` opens the M10 *Season* view (or, with FDCP as source, shows the row of §8.6); `[[loot]]` is the loot page. No other view opens from a link.
- **Web addresses**: stay text. The reader shows them as selectable text and, when clicked, puts them in a copy box (`UI/CopyBox.lua`), like the *About* page; the game does not open the browser.

### 4.1 No game codes

The `|` character introduces colours, icons and links in the game (`|c`, `|T`, `|H`): a text with codes could pretend to be a link or an icon. The saved text **never contains `|`** nor control characters (except the line break): the editor, on saving, removes item links and icons leaving the name in square brackets (`[Thunderfury]`), removes colours and writes a leftover `|` as `¦`. Whoever receives rejects a body with `|` (HBK-02), so the reader does not need to double anything.

### 4.2 How it is shown

The reader puts **one `SimpleHTML` per block**, one under the other (`SimpleHTMLAPI` is in the Forever `1.60.1` dump, only consulted): so it knows the height of each block (`GetContentHeight`, with an estimate until the game gives it) and can scroll to a heading or a line. Each block is `<h1>`, `<h2>` or `<p>`; list items are `<p>` with `•` or the number, the second level indented. The links that can be followed are `<a href="acc:<n>">` (the number indicates the destination in the block) with `OnHyperlinkClick`; the others are gray text. The text goes through HTML escaping (`&`, `<`, `>`) before conversion: no tag written by the writer reaches the game. The fonts and colours are those of the theme ([ui-style](ui-style.md)) with `SetFontObject` for each text type. **[to verify]** in the client that SimpleHTML shows the addon's fonts, the links and the text height; if it does not work, fall back to a `FontString` per block and transparent buttons for the links, with the same text format (M11.8).

### 4.3 Search

`HandbookText.Search(query)`: at least 2 characters, case-insensitive and accent-insensitive (Italian accented vowels count as the vowel), over titles and bodies of the pages the player sees (§5.1). Results: the page, the nearest heading above the found line and the line, at most 50; a click opens the page at that line. The fixed part of the loot page (§8) is also searched: the system's and the addon's name.

### 4.4 Cleaning

Every text that comes in (written, pasted, received from a writer) goes through `HandbookText.Clean`: it removes the codes of §4.1, control characters except `\n`, trailing spaces on lines, more than two consecutive empty lines, and normalises `\r\n` to `\n`. A title also loses its line breaks. The result must fit the limits of §3.2 **after** cleaning.

## 5. The reader (M11.3)

### 5.1 Who sees what

Every member with the addon sees all the live, non-`tpl` pages, even offline, from the last synchronisation (HB-04). Writers also see the `tpl` pages (marked *Template, not yet published*) and the editor buttons. There are no officers-only pages: the handbook belongs to the guild, and the records arrive to everyone (a reserved page would be only an interface rule, as in SPEC-10 Q17); whoever wants to keep a text among officers uses the extended notes of M8.

### 5.2 The *Handbook* view

- **On the left, the list** of pages by `order`, then title: the title, the *Updated* mark (§5.4) and, for writers, *Template* or *Over the limit*. The search box is the panel's, to the right of the tabs, as in the other views ([SPEC-04 §2](SPEC-04-ui-guild-tab-shell.md#2-the-panel)); with at least 2 characters the results take the place of the list; at the bottom, for writers, *New page* and, for officers, *Writers* (§3.3). The up and down arrows next to a page (writers) change `order` by writing a revision of the page.
- **On the right, the reader**: the title, below "Updated <date> by <name>", then the text (§4.2), in a scrolling area. For writers *Edit*, *Revisions*, *Delete* (with a second click **Confirm**: "Delete this page for the whole guild?").
- **Without pages**: "No handbook pages yet." for members; for writers also *Create the default pages* (§7.1), until seeding has happened.
- **The loot page** (`P:loot`) has above the text the fixed part of §8.
- `/accord handbook <slug>` opens the view on a page; `/accord handbook` on the last read or the first.
- **Done in M11.3**: list, search, marks, *Mark all as read*, the reader with *Back*, the command.
- **Done in M11.4**: *New page* and *Writers* under the list; the arrows are on the **chosen** page, in place of its mark; *Edit*, *Revisions* and *Delete* are under the text. A new page goes after the last (`order` + 5). Moving normally writes **one** revision (of the page or of its neighbour, with an `order` that puts it in place); only if equal `order`s leave no room are the pages renumbered (`Handbook:MovePlan`). *Writers* is a menu of ranks 1–9: those of the officers can be read but not removed.
- **Done in M11.5**: *Create the default pages* in the middle of the empty view (§7). The fixed part of the loot page arrived with M11.6 (§8).

### 5.3 Navigation history

*Back* returns to the previous page opened from a link (at most 20 steps, in memory only).

### 5.4 The "updated" mark

A page is **updated** when its `rev` is higher than the account's `handbook.read[id]` and the last revision was not written by a character of the account itself. It is removed when the page stays open in the reader for 2 seconds (not with a quick pass in the list) or with *Mark all as read*. On first use (no `read`) all pages are updated: a new member sees there is something to read. The number of updated pages appears on the view's button and, if the `actions` switch is on, as an Action Center row (provider `handbook`, urgency 1: "N handbook pages updated"); no chat notice for an updated page. This is the M11 exit criterion: an officer changes the rules, a member who joins later reads them marked as updated.

## 6. The editor (M11.4)

Only for writers (`Handbook.IsWriter`), inside the *Handbook* view (`UI/HandbookEditor.lua`, M11.4). The editor takes the whole view while it is open; whoever stops being a writer loses it at once (the draft stays).

- **Title** (one line) and **text** (multi-line scrolling box, `EditBox` with `SetMultiLine`). The boxes do **not** have `SetMaxBytes` nor `SetMaxLetters`: they would silently cut a pasted text, even one that fits after cleaning (an item link is much longer than its name). The limit is seen in the count and in **Save** turned off.
- **Length against the limit**, always visible and after the cleaning of §4.4: "3 120 / 4 000 bytes", and the handbook total "21 400 / 32 000". Beyond the limit the number takes the error colour and **Save** is off, with the reason ("Too long by 120 bytes"). **Save** is also turned off by an empty title or one beyond `TITLE_MAX`, by the handbook total and by the 20 pages (`Handbook:Check`).
- **Preview**: a button toggles the box and the reader's preview (§4.2), with links to missing pages marked.
- **Save** writes the revision (§3.5 for editing on top of a changed revision; a deletion that arrived in the meantime is also shown this way). Without changes it writes nothing, except publishing a template. **Keep mine** writes on top of the revision shown: if another arrives before the click, that one is shown. **Cancel** asks for confirmation (a second click) if the text changed. The **draft** is kept in `handbook.draft` at every change (only one, per account; id `new` for a new page): if the game closes, on opening the editor on the same page there is *Restore draft*; a draft offered and not taken up stays even if an edit made in the meantime is cancelled.
- **Revisions**: the list of revisions seen by this client (§3.5): number, author, date, length, *lost* for those lost in a conflict. Choosing one shows the preview; **Restore** writes it as a **new revision** (`rev` = the held one + 1), never bringing the number back: all clients receive it like any edit.
- A deleted page does not appear in the list, but if the client has its revisions the writers find it in *Deleted pages* (at the bottom of the list), with *Restore*.
- The editor does not open in combat; saving is always one click.

## 7. The default pages (M11.5)

### 7.1 The templates

Six pages, with fixed slug, `order` and title; the body has **only headings** and, under each, an empty line (HB-03). The templates are in `Data/HandbookDefaults.lua`; titles, headings and link text are interface strings (`HANDBOOK_TPL_*` in `Locale`), therefore in the language of the writer who seeds (English or Italian). The headings are level 1 (`# `); no word from the owner's guild.

| Slug | `order` | Title (en / it) | Headings (en) |
|---|---|---|---|
| `info` | 10 | Guild info / Informazioni sulla gilda | About us; Schedule; Communication; Officers |
| `rules` | 20 | Rules / Regolamento | General; Chat; Raids and dungeons; Guild bank; Sanctions |
| `faq` | 30 | FAQ / Domande frequenti | (a single heading) Questions |
| `raid` | 40 | Raid management / Gestione dei raid | Schedule; Sign-ups; Composition and bench; Preparation; During the raid |
| `roster` | 50 | Roster management / Gestione del roster | The season roster; Ranks; Alts; Inactivity |
| `loot` | 60 | Loot management / Gestione del loot | Loot system; Rules; Questions |

The `roster` page, under *The season roster*, has a fixed template line: `[[season]]`, the link to the M10 season view that, according to the `raid` source chosen by the officers, shows Accord's roster or FDCP's (§8.6). The `loot` page, under *Loot system*, has `[[season]]` with the text "Loot follows the declared spec" / "Il loot segue la specializzazione dichiarata" (roadmap M11.6). These are the only non-empty lines of the templates: links, not guild text.

### 7.2 Only once

- **Who seeds**: a writer, with a click on *Create the default pages* in the empty view (not automatically at login: two writers who enter together do not write twice, and a guild that does not want the templates does not receive them). The click writes the six pages with `tpl = true` and the `seeded` record (§7.3).
- **Never again**: the button exists only if the client sees neither the `seeded` record nor any page (live or deleted). A deleted default page stays a `del` record forever (§3.1), with a `rev` of at least 2. A late seeding (a client that had not yet received either `seeded` or the `del`) writes the templates with `rev` 1, which lose against the `del` on every client that holds it, and the `del` also reaches it through synchronisation: the page does not come back. Two simultaneous seedings write the same ids with `rev` 1 and the more recent wins, without duplicates; a template replaced by another template **is not a conflict** (§3.5): nobody lost a text, so no notice. M11.5 tests everything in the simulator.
- **A template becomes a page** at the first save by a writer, which removes `tpl`. An unsaved template is not shown to members and does not count in the live-page limits for members (it counts for `MAX_PAGES` and `TOTAL_MAX`).

- **On the new sync engine** (switched off, M30.4) a version has no number that loses by itself: a template written without having seen the deletion stands *beside* it. So the handbook says which versions nobody wrote (`Handbook.IsBlank`: a template, and the `seeded` record), and such a version gives way to any other one, a deletion too; of two of them the newest is shown, and nobody has to choose ([SPEC-29 §8.5](SPEC-29-sync-engine.md#85-concurrent-revisions)). The computer that wrote it takes it out of its list as soon as it sees the other one, or it would come back when the mark of the deletion goes, after 400 days. And the button waits until what the others have is here (`Sync:Lacks`): a newcomer's first page takes some minutes.

### 7.3 The `seeded` record

In the `handbook` set, id `seeded`: `{ at = seeding time, by = addon version }`, written by a writer, never deleted, same rules as HBK-01. It serves whoever has not yet received the pages (per-author digest) not to propose seeding; so as not to seed before synchronisation the button waits `HandbookDefaults.SEED_WAIT` (120 s) from login (also after a `/reload`) or from entering a guild, the time in which the first `HELLO` has normally been answered; the client does not check the answer itself.

## 8. The loot page (M11.6)

The `P:loot` page is a page like the others (the writers' text, template of §7.1) with, above the text, a **fixed part** built by `UI/LootPage.lua` with the data from `guildcfg` and from addon recognition. If the `loot` page has been deleted, the fixed part stays reachable from the *Raid* view (*Loot* section), so the officers' choices are not lost.

### 8.1 The `loot` record of `guildcfg`

A fourth `guildcfg` record, written only by officers and Guild Master (NET-12, `authorAny`), behind `raid`:

| Field | Values | Notes |
|---|---|---|
| `system` | `rolls` \| `softres` \| `council` \| `dkp` \| `credits` \| `other` \| `none` | the guild's **loot system**; default `none` (not said) |
| `systemName` | 1–32 bytes | only with `system = other` |
| `addon` | an id of `Integrations.KNOWN` of type `loot` or `both` \| `other` \| `none` | the **loot addon**; default `none` |
| `addonName` | 1–32 bytes | only with `addon = other` |
| `addonFolder` | 1–64 bytes, letters, digits, `_`, `-` and `.` | only with `addon = other`: the addon's folder, for recognition (§8.3) |
| `url` | CurseForge address, 1–120 bytes | only with `addon = other` (§8.4) |

A record with other fields or values is rejected (`owner`). Without a record `none` and `none` apply; if however the `loot` source of `sources` is already `fdcp` (a choice made before M11.6) the addon counts as FDCP, because it is the same choice. With `other` the three fields are all mandatory. The system names in the interface: *Rolls (MS/OS)*, *Soft reserve*, *Loot council*, *DKP*, *Credits*, *Other*; no gold auction system (GDKP, forbidden on Forever according to the poll note, [M11](../roadmap/M11-loot-handbook.md#addons-on-wow-forever)), which the guild can write only as *Other*.

**Any CurseForge addon** (owner's answer to SPEC-10 Q30, 2026-11-26). Beyond the `KNOWN` addons, the guild can choose as loot addon any loot addon published on CurseForge, with `addon = other`: an officer writes the name (`addonName`), the folder (`addonFolder`) and the CurseForge address (`url`). For such an addon Accord does only **level 0**: the state on this client (`Integrations:Detect` on the data folder) and who has loaded it (§8.3). **Level 1**, reading its data, stays for addons with a documented public API and a provider in Accord's code, today only FDCP (integration rules of [M10](../roadmap/M10-calendar-raids.md#integration-rules-owner-2026-11-24)); an addon that publishes one is added to `KNOWN` with a step of its own.

**One source per datum.** The `loot` source of `sources` (`none` | `fdcp`, M10.2) says where Accord reads credits and rules from; the loot addon says what the guild uses. From M11.6 they are chosen **together**, in the fixed part of the loot page (the *Raid* view shows the choice and points there): choosing FDCP as addon also writes `sources.loot = fdcp`, choosing another addon or none writes `sources.loot = none`, in the same operation (two records, the same click). While there is a `loot` record, it decides the source (`Integrations:Source("loot")`): a client that receives `sources.loot = fdcp` with `loot.addon ≠ fdcp` (two officers together) shows the addon and does not read FDCP, and with `loot.addon = fdcp` it reads it. This is the SPEC-10 Q30 proposal.

### 8.2 The fixed part

From the top:

1. **Loot system**: the system name (or "Not set" for writers; for members the row is absent).
2. **Loot addon**: the name of the chosen addon, with the state on **this** client: *Loaded* (with the version), *Not loaded*, *Not installed* or *Folder not confirmed* (from the M10.2 recognition, `Integrations:Detect`); for FDCP also *Open FDCP*.
3. **Download**: the address in a read-only box to copy (§8.4), if the addon is not loaded on this client or always for writers.
4. **Who has it** (§8.3).
5. **FDCP rules** (§8.6), only with `sources.loot = fdcp`.
6. Without a chosen addon, only the suggestion of §8.5.

Officers see *Change* next to system and addon (without a chosen addon: *Choose a loot addon*, next to *Choose FDCP*): a form with a menu of the values of §8.1 and, for *Other*, the name (of the system, or of the addon with folder and address). The change is a click on *Save* (no confirmation: it can always be changed again).

**Done in M11.6** (`Data/Loot.lua`, `UI/LootPage.lua`). The fixed part scrolls together with the text. The *Raid* view hosts it (*Loot page* button) whenever the character cannot read `P:loot`: deleted, never created, or still a template for a member; otherwise the button opens the handbook page.

### 8.3 Who has the addon

From the addon census of M9.9 through `Integrations:Holders(id)` (M10.2, [SPEC-14 §3.4](SPEC-14-calendar-raids-season.md#34-who-has-the-addons-in-the-guild-m102)), for the chosen addon (from `KNOWN`; with `other` the `addonFolder` folder is searched, case-insensitively, among the census folders, and if not found the row says so):

- **everyone** sees the count: "14 of 22 members who share their list have it loaded", with the most used versions;
- **officers and Guild Master** see **who** has it, with the version, and **who does not**: the guild's accounts that share the list and have not loaded it, and separately how many do not share or do not have Accord (never counted as missing); everyone always sees their own row. This is the rule of `Census:Who` (`Census.NAMES_VISIBLE_TO`, SPEC-10 Q11, Q17), not a new one: SPEC-10 Q31.
- With the census off, nobody sharing, or the player not sharing, a row says so instead of an empty table.
- **Without a chosen addon nothing is checked**: no call to `Integrations:Holders` and no row (M11.6 criterion).

The part writes and sends nothing: it reads the census that already exists.

### 8.4 The download address

- For a `KNOWN` addon the address belongs to **the Accord addon**, not to the guild: a new `url` field of `Integrations.KNOWN` (the project's public page: CurseForge, GitHub, Wago or WoWInterface), written and checked in the code. FDCP: `https://github.com/Finland6738/finland-dragon-credit-points/releases`; Gargul, RaidCore and TLC - Loot Council: their CurseForge page (`/wow/addons/gargul`, `/raidcore`, `/tlc-loot-council`, found with a search on 2026-11-26, to be opened in M11.8). A `KNOWN` addon without `url` shows no box. The TLC folder (`TLC`) is an unconfirmed guess.
- For `other` the address is written by an officer, and is accepted only if it begins with `https://` and the site name is one of `Loot.URL_HOSTS` = `www.curseforge.com`, `curseforge.com`: **CurseForge only** (owner's answer to SPEC-10 Q32, 2026-11-26); otherwise the record is rejected (`owner`), both by the writer and by the receiver. No spaces, `|` or control characters.
- The box is **read-only** (as in *About*: it is selected on click and goes back as it was if the player types in it); the game does not open the browser. Above: "Copy this address into your browser. Install addons only from sources you trust."

### 8.5 The FDCP suggestion

With `addon = none` the fixed part **shows nothing about addons** (no state, count or box) and, **only to writers** (SPEC-10 Q33), a line in the interface language: "No loot addon chosen. Finland Dragon Credit Points (FDCP), from the same family as Accord, keeps loot credits and can be read here." / "Nessun addon del loot scelto. Finland Dragon Credit Points (FDCP), della stessa famiglia di Accord, tiene i crediti del loot e si può leggere qui.", with FDCP's address in the box of §8.4 and *Choose FDCP* for officers. It is a `Locale` key (`LOOT_SUGGEST_FDCP`), not guild data: it is not sent, not saved and does not enter the page text.

### 8.6 FDCP next to the page

Already done in M11.7 ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md), `Data/FDCP.lua`, `UI/Raid.lua`): with the `loot` source = `fdcp` and FDCP at level 1 (`API_VERSION == 1`) the *Raid* view shows the **rules summary** (`FDCP.Rules()`: preset, metric, starting credits, costs per category and number of participants or *council*, response multiplier, late entry, bench effect, penalties, assignment mode) and one's own credits and queue position, and the *Loot (FDCP)* member card.

**What moves in M11.6:**

- the **rules summary** moves from the *Raid* view to the fixed part of the loot page (point 5 of §8.2), read-only, **never copied into the page text** (it does not enter `body`, is not sent: it is re-read from FDCP at every opening); on a member's client it is the Pact's default preset, and the row says so ("FDCP shows members the preset's default rules; officers see the guild's", until FDCP gives the guild's rules, request F5);
- **one's own credits and queue position** also appear in the fixed part, under the rules;
- the *Raid* view keeps the choice of the `raid` source, the pool, the lineup and the bench, and in place of the summary a link "Loot rules are on the handbook's loot page";
- the choice of the `loot` source moves to the loot page (§8.1);
- at level 0 (FDCP present but API unknown) the fixed part shows only state, version and *Open FDCP*; FDCP absent: *Not installed* and the download box.

FDCP's callbacks stay registered only while FDCP is a source (ADR 0022 point 8); `RULES_CHANGED` and `CREDITS_CHANGED` redraw the fixed part if it is open.

## 9. FDCP: what it gives to a member's and an officer's client

From FDCP's public API (`FinlandDragonCreditPointsAPI`, `API_VERSION` 1, step M8-1 of FDCP, its ADR 0009). An officer's client reads the FDCP ledger (`GetSource() = "LEDGER"`); a member's only the snapshot of credits that an officer sent (`"SNAPSHOT"`).

| Datum | Function | Member's client | Officer's client | Where in Accord |
|---|---|---|---|---|
| State, version, source | `IsReady`, `GetVersion`, `GetSource` | yes | yes | level (M10.2), state rows |
| Season | `GetSeason` | yes | yes | *Season* view |
| Pool: main, faction, class, role, MS1, state, alt | `GetPool`, `GetMember` | only the mains who play | all | *Season* view, counts |
| MS2, OS, twin (`twin`), declared availability (`avail`) | `GetPool` | **no** (request F1) | yes | counts, availability map |
| Credits, queue position | `GetCredits`, `GetCreditList` | yes, the same | yes | member card, loot page |
| Night: lineup and bench | `GetNight` | **no** (`nil`, request F2) | yes | *Events* view, *Raid* view |
| Guild rules | `GetRules` | **no**: the Pact preset defaults (`source = "DEFAULT"`, request F5) | yes (`source = "GUILD"`) | loot page (§8.6) |
| Callbacks | `RegisterCallback` | yes | yes | redraw, only while FDCP is a source |
| Attendance and absences, roster note, ledger, audit, council | — | never | never (not exposed) | — |

Accord asks FDCP for nothing new for M11: the requests of [FDCP-API-requests](../integrations/FDCP-API-requests.md) stay those (F5 is the one the loot page needs). Accord saves and sends nothing of what it reads from FDCP (ADR 0022 point 9).

## 10. Loot and roster addons on Forever

The survey is in the milestone file ([M11, Addons on WoW Forever](../roadmap/M11-loot-handbook.md#addons-on-wow-forever)), updated in M11.1 (2026-11-26) from the public pages. In brief:

- **No loot addon** besides FDCP has a documented public API for other addons: all stay at **level 0** (ADR 0022 point 3).
- Confirmed on Forever from their page: **Gargul** (Forever file of 2026-11-24), **RaidCore** (Interface 16001, 2026-10-26), and the new **TLC - Loot Council** (2026-11-19, "built and tested" for Forever), which M11.6 adds to `Integrations.KNOWN` with the folder unconfirmed.
- **WLC**, **Forever Loot Manager**, **NostalgiaForeverLC** and **RollForMe** were not found in this survey: they stay in `KNOWN` (an addon with a wrong folder is simply not found) until the M11.8 in-game trial says otherwise.
- They do not run on Forever (no Forever version on the page): the Loot Council extension of Gargul, MeltdownLC, LootReserve; RCLootCouncil stays without a Forever file.
- The confirmed folders remain only FDCP's; the others are confirmed in the game (M11.8, as planned by M10.2).

## 11. Tests per step

| Step | File | Cases |
|---|---|---|
| M11.2 | `Tests/test_handbook.lua` | a page from a non-writer is rejected (`authority`), also as a revision; a chosen rank writes, a renamed rank does not; a former writer: the pages stay, new revisions do not; two edits of the same revision keep the more recent on all clients and the loser's author has the notice and the `lost` revision; saving over a changed revision does not replace silently; limits (body, title, pages, total, pace); local revisions (5) without traffic; separate digest ignored by a client that does not know it; requests served once on `GUILD` to several clients; traffic in the simulator (§3.7); switch off |
| M11.3 | `Tests/test_handbook_view.lua` (text and view) | blocks, lists, links (live, missing, section, `[[season]]`), HTML escaping, no `|`; search insensitive to case and accents; offline reading; the "updated" mark is removed by reading and not for one's own edits |
| M11.4 | `Tests/test_handbook_editor.lua` | a text beyond the limit is not saved (after cleaning); preview; draft; *Restore* creates a new revision; deleted page restored |
| M11.5 | `Tests/test_handbook_defaults.lua` | a new guild receives the templates once; two seedings together make no duplicates; a deleted page does not come back, not even from a client that seeds later; the templates have no text besides headings and links; members do not see the templates |
| M11.6 | `Tests/test_loot_page.lua` | system and addon written only by officers; addon and `loot` source written together; who has it (officers) and the counts (everyone); without an addon no check; the suggestion is a `Locale` key and only for writers; `other` address only from the allowed sites; FDCP rules next to the page and never in the text; FDCP absent or at level 0 |

## 12. What remains to verify in the client

In the M11.8 trial (`docs/checklists/M11.md`):

- SimpleHTML with the addon's fonts, clickable links and scrolling of a long page;
- the multi-line box with 4000 bytes, pasting a long text (no cut) and the cursor that stays visible while scrolling;
- that an item link pasted into the editor becomes `[Name]` on saving;
- a 4000-byte page that arrives whole to a member (about 11 parts) during a normal evening, and without rate-limit rejections with FDCP loaded;
- the exit criterion: an officer changes the rules, a member who joins later sees them marked as updated;
- the loot page with the guild's addon chosen and the officers who see who has loaded it; the folders of the loot addons on Forever (Gargul, RaidCore, TLC);
- the FDCP rules summary next to the page, on an officer's and a member's client.
