# SPEC-25: Guild discovery

Specification of milestone M20 ([roadmap](../roadmap/M20-guild-discovery.md)): a player **without a guild** discovers a guild from a player who belongs to it. They right-click that player and, if their guild uses Accord, a side panel shows the guild's **public profile**, which the GM and the officers choose in Accord. The player keeps the list of the guilds they have discovered. **Applications** follow in M22 ([roadmap](../roadmap/M22-guild-applications.md)) and have their part in this specification, in §15 (written in M22.1). The **realm guild catalogue**, which guilds choose, follows in M24 ([roadmap](../roadmap/M24-realm-guild-catalogue.md)), in §16 (written in M24.1).

**The owner's decisions of 2026-11-30:**

1. **The privacy rule stays.** "No data leaves the guild" ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md), [SPEC-00 §3](SPEC-00-vision-scope.md#3-what-stays-out-always)) holds for everything Accord has today. M20 adds **new public information cards**, taken from Guild Finder; only what they contain is public. Roster, notes, bank, likes and every other data set stay private. The narrow exception is in [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md).
2. **Only on request.** No public channel and no shared catalogue of all the guilds: the profile is requested with a right-click on a player and travels by addon whisper between the two clients. Guild Finder's catalogue on the hidden channel is not ported (§12.2); OneForAll's public channel was refused by the server and then turned off when many people used it. **From M24** (issue #530, [ADR 0044](../adr/0044-realm-guild-catalogue-by-proximity-no-channel.md)): a guild **may choose** to be asked for automatically when a player without a guild meets one of its members (§16); always by whisper, always without a channel.
3. **Two tabs for those without a guild:** *Discover*, the guild of the player asked about; *Discovered guilds*, the guilds asked about before, kept on this computer.
4. **No direct whisper from the profile.** Someone looking for a guild cannot whisper members from the profile. Contact goes through the M22 application, and the officers answer.
5. **Take everything that is needed from Guild Finder's sources**, redo the graphics in Accord's style and leave the old repository as history.
6. **Easy to use above all.** Every new view has an accessibility review: contrast, font size, keyboard, tooltips, small screens, clear empty states (§11).

Guild Finder (`azeroth-guild-finder`) belongs to the same owner and has the same licence (GPL-3.0): its modules are ported as adapted copies, with the origin written at the top of the file ([ADR 0018](../adr/0018-reuse-azeroth-guild-finder-foundations.md)). The inventory of what is ported and what is not is in §12. M20 is released as `v0.20.0` ([ADR 0020](../adr/0020-one-version-per-milestone.md)).

**Switch.** All of M20 sits behind the `discovery` switch of `AzerothAccord/Core/Features.lua`, **turned on from M20.6**. Off (as in the tests and as up to `v0.19.1`): no menu entry, no answer to `GPROF`, no new page, and the `gprofile` record is neither written nor synchronised.

**Exit criterion** (M20.6, in the game): a character without a guild right-clicks a member of a guild that uses Accord. A side panel opens with the profile that the officers chose, and nothing else of the guild. The guild then appears in *Discovered guilds*. Right-clicking a player whose guild does not have Accord shows what the game gives and says that no Accord answer arrived from the guild.

Code names, fields and interface texts in English (with the Italian translation in `itIT.lua`, [ADR 0015](../adr/0015-interface-and-documentation-languages.md)). The choices still open are in [SPEC-10](SPEC-10-risks-open-questions.md) (Q141–Q180, and Q127 for the Personal destination without a guild; the M22 applications Q224–Q229; the M24 catalogue Q270–Q278), each with a proposal that applies while waiting for the answer.

## 1. Principles

| # | Rule | What it means here |
|---|---|---|
| DIS-01 | **Only the public cards leave** | An answer carries only the profile parts that the officers turned on (§3), built from a closed list of fields. No other data set, no member name, no note, no roster data (§6.5). |
| DIS-02 | **Only on request** | The profile leaves only as an answer to a `GPROF` that arrived by whisper; never on a public channel, never without a question, never to several people at once. From M24 the question can start on its own, from a unit, for the guilds that chose the catalogue (§16.4, CAT-01). |
| DIS-03 | **Only by whisper** | Request and answer are addon whispers between two clients. No new channel, no forwarding to third parties; even the M24 catalogue (§16) goes only by whisper. |
| DIS-04 | **Off until the officers publish** | A guild has no profile until an officer publishes it; every part has its own switch (§3.2). Without a profile the answer is `none`. |
| DIS-05 | **The GM and the officers write** | The `gprofile` record is accepted only from an officer according to the roster of whoever receives it (NET-12), like the handbook (§4). |
| DIS-06 | **No whisper to members** | The panel never offers *Whisper* or the members' names; contact is the M22 application (decision 4). |
| DIS-07 | **Limits on both sides** | Whoever asks and whoever answers have limits per sender and per recipient (§6.3); an unrequested answer is discarded. |
| DIS-08 | **What is discovered stays here** | *Discovered guilds* stays on this computer and is never sent (§9.3). |
| DIS-09 | **Honest when it does not know** | Without an answer the panel shows what the game gives and says that no answer arrived, not that the guild does not use Accord (§7). |
| DIS-10 | **Accessible** | Every new view follows §11 and the accessibility review is in the PR of its step. |

## 2. Modules and steps

| File | Content | Step |
|---|---|---|
| `Data/GuildProfile.lua` | the `gprofile` data set: fields, limits, validation (from Guild Finder's `Data/Listing.lua`), parts turned on, the checklist, the filtered answer, the fingerprint (done in M20.2) | M20.2 |
| `Data/ProfileEnums.lua`, `Core/Normalize.lua` | the closed lists (from `Data/Enums.lua`, the same numbers, Accord's `GPROF_*` labels) and the UTF-8 lengths with the sort keys (from `Core/Normalize.lua`, without its hash: Accord has `Core/Hash.lua`) (done in M20.2) | M20.2 |
| `Data/GuildStats.lua` | the 7-day statistics from Accord's roster and accounts (from `Data/Stats.lua`, without the tokens, §3.4) (done in M20.2) | M20.2 |
| `Data/Emblems.lua`, `Data/TabardParts.lua` | the crest: rules, catalogue of the tabard pieces, layers (ported in M20.2; the `emblem_*` textures that the layers name arrive with the drawing in M20.3) | M20.2 |
| `UI/ProfileEditor.lua`, `UI/ProfileEditorModel.lua` | the pages of the public profile in the Officers destination, the checklist and the live preview (from `UI/Editor*.lua`) (done in M20.3) | M20.3 |
| `UI/Emblem.lua`, `UI/EmblemDesigner.lua` | the drawn crest and its editor, in Accord's style; the `Media/emblem_*` textures (done in M20.3) | M20.3 |
| `Net/Discovery.lua` | the `GPROF` message: request, answer, limits, waiting; the reading of what the game gives (§7) (done in M20.4) | M20.4 |
| `UI/DiscoveryMenu.lua` | the *Discover guild* entry in the unit menus and the fallbacks (§8) (done in M20.4; the button of the *Discover* tab in M20.5) | M20.4 |
| `Data/Discovered.lua` | the list of the discovered guilds in the personal file (§9.3) (done in M20.5) | M20.5 |
| `Data/Applications.lua`, `Data/AppInbox.lua`, `Net/AppDelivery.lua` | the applications: rules and copies of the applicant, the officers' copies and the blocked ones (`gapp`, `gblock`), the `GAPPLY` message (§15, done in M22.1) | M22.1 |
| `Data/GuildLogo.lua`, `tools/logo_code.py` | the custom logo (#401): the strict decoder of the code, the rectangles to draw, the `glogo` data set; the reference encoder (the web converter is on the author's site) (§3.8, §5.1, §6.7, [ADR 0041](../adr/0041-custom-guild-logo-web-converter-own-set-on-demand.md)) | #401 |
| `UI/Discover.lua`, `UI/DiscoveredGuilds.lua`, `UI/DiscoverModel.lua`, `UI/GuildPage.lua`, `UI/GuildPageModel.lua` | the home without a guild: the guild page (from `UI/GuildPage*.lua`; in M20.5 one column, from M20.7 Guild Finder's page in Accord's colours), the list with the filters (from `UI/FilterModel.lua`), the pure model and the members' *Public profile* page (done in M20.5) | M20.5 |

## 3. The public profile

### 3.1 Parts and fields

The profile is **one record** per guild, divided into **parts**. The fields come from Guild Finder's announcement (summary and detail merged into a single record) with the same short names, so the validation is ported almost intact. The **guild name** and the **faction** are not in the record: they come from the game, on the answering client, and the asking client's panel compares them with what the game gives when it has a unit (§6.4).

| Part | Fields | Limits (from Guild Finder) | Default |
|---|---|---|---|
| **Identity** | `sub` subtitle; `emb` crest (§3.5); `bg` page banner (M20.7, §9.2) | `sub` ≤ 60 characters; `bg` integer 1–255 (none = the default) | on (it is the minimum of a profile) |
| **About** | `desc` description; `lang` languages (mask, check boxes, #395); `lang1` the lowest ticked language, written only for clients up to 0.23 (Q246) | `desc` ≤ 500 characters, ≤ 12 lines; 29 languages of the closed list (Guild Finder's nine and twenty from #406, Q247) | on |
| **Activity** | `pace` commitment (Casual, Softcore, Hardcore); `tags` 1–3 activities in order; `days` days (7 bits); `t0`, `t1` time window in UTC minutes (`t0 == t1` = all day) | closed lists of `Data/Enums.lua` | on |
| **Recruitment** | `rec` state (0 closed, 1 open, 2 only some classes or roles); `want` classes and roles wanted `{ [classID] = mask }` (0 = every class); `newb` open to new players | `want` ≤ 30 entries; possible class-role combinations (Q151) | on |
| **Requirements** | `minL` minimum level; `minI` minimum average item level (0 = none); `note` | `minL` 1–maximum level; `minI` 0–999; `note` ≤ 120 characters | on |
| **Contact** | `disc` the Discord invite code only | `^[A-Za-z0-9-]{2,32}$`; the `https://discord.gg/` prefix is in Accord's code, never in the data (rules of Guild Finder's ADR 0023) | **off** |
| **Members** | the 7-day statistics (§3.4), computed by whoever answers | numbers only | **off** (Q146) |
| **Raids** | the raid progress (§3.6), computed by whoever answers from the guild's Feats of Strength | numbers only | on (Q247) |
| **Numbers** | the activity numbers (§3.7), summed by whoever answers from the `gstats` data set | numbers only | on (Q247) |

Service fields: `pub` (mask of the parts turned on, §3.2), `on` (profile published or not), `first` (first publication: *Listed since*; it stays for ever, even after a withdrawal and a new publication, Q156), `upd` (last change of the **content**: publishing, withdrawing or turning on a part does not change it, Q156), `v` (format version, 1). The `apps` field (open applications) is **reserved for M22**: this version already knows it (a boolean), so an M20 client accepts M22 records, but it never puts it in the answer. Every other unknown field makes the record invalid, as in the other data sets.

The **activities** are Guild Finder's thirteen with the same numbers; *Housing* (13) stays valid in a profile but the editor does not offer it until the M20.6 checklist confirms that it exists on Forever (Q157).

**The `bg` banner** (M20.7, Q148 decided by the owner on 2026-12-02): the index of one of the images of `Data/Banners.lua` at the top of the guild page (§9.2). The validation keeps every integer from 1 to 255, like Guild Finder's `LIM.BG`, so a future version can add images; an index that this version does not know, or no index, draws the **default** (no image, the page surface). A client up to 0.21 does not know the field and rejects a record that carries it (Q230).

**Language**: the texts (`sub`, `desc`, `note`) stay as the officers write them, in a single language and without translation; the entries of the closed lists (languages, activities, commitment, roles, classes) travel as numbers and are shown in the interface language of whoever looks (Q149).

**Not ported** are the fields `cont` (characters to contact: decision 4 and DIS-06), `own` (owner of the announcement, useless with Accord's trust), `test` (catalogue test announcements) and `srev`/`st` in the record (the statistics are computed at answer time, §3.4).

### 3.2 The part switches

- A **general** *Public profile* switch (`on`), off until an officer publishes (DIS-04, Q142). Off: the answer is `none` even if the record has the fields.
- A switch **per part** (`pub`), with the defaults of the table. *Identity* cannot be turned off: a profile that is on always shows at least the name and the subtitle or the crest.
- A part that is off **never enters the answer**: the answer is built by copying only the fields of the parts that are on from a closed list (`GuildProfile.Public(record)`), never by removing fields from a copy of the record. A new field added to the record in the future does not leave until it is in the list (DIS-01). The M20.2 test proves it with a record that has every field and every part off.
- Turning the profile off does not delete the fields: the editor keeps them for the next publication.

### 3.3 Size and validation

- **Validation** like Guild Finder (`Listing.Sanitize*`, SPEC-03 §6 of that project): only the known fields, types checked, numbers brought back within the limits, texts without control characters (except `\n` in `desc`), `|` always doubled (no colour, link or texture), lengths in UTF-8 characters, idempotent. It applies when saving, when receiving in the guild and when receiving the answer outside the guild.
- **Size**: the `gprofile` record at most **2560 B** estimated with `Config.EstimateSize` (Q158: with every field at its maximum and a description of 500 accented characters M20.2 measured **2147 B**, above the 2048 B written in M20.1); beyond that, saving answers `size` and whoever receives rejects the record. The `data` answer (§6.1), with the statistics, stays under **2.5 KB** before compression (measured in M20.2: about **2.4 KB** in the worst case, with `g`, `f` and the message type): 10–12 pieces of 255 bytes in the worst case, 4–6 normally (Deflate above 120 bytes).

### 3.4 The 7-day statistics (Members part)

From Guild Finder's `Data/Stats.lua`, but **without the anonymous `GTOK` tokens**: Accord already knows which characters belong to the same account from the mutual list of the `accounts` record ([ADR 0006](../adr/0006-account-token-and-always-shared-character-list.md)).

| Field | Meaning | Source |
|---|---|---|
| `m` | total members | `GetNumGuildMembers()` |
| `a7` | active characters: online now or logged out less than 7 days ago | the roster (`GetGuildRosterLastOnline`) |
| `u7lo`, `u7hi` | unique active players, as a range | Accord's accounts among the active characters: every account counts once; active characters without Accord count from 1 (low) to each one (high) |
| `max` | active characters at the maximum level | the roster and the client's maximum level |
| `cls` | distribution of the classes among the active `{ [classID] = n }` | the roster |

- They are computed **on the answering client**, from its roster, at most once an hour (the copy stays in memory), and travel only in the answer: the `gprofile` record does not carry them and does not change every day (Q146).
- Numbers only: never a name, a GUID, a login time or an account. With fewer than **5 active characters** the part does not leave (in a small guild the numbers would say who plays): the asker's panel does not show the section, and only the officers' preview says so (*Fewer than 5 members active in the last 7 days: the statistics are not sent*, Q160).

### 3.0 Languages and recruitment state in the editor (#395, #406)

- **Languages**: check boxes, as many as wanted, **no main language**; the order is the game's language first, then the others by name in the language of whoever looks, *Other* last. There are 29 languages: Guild Finder's nine (indices 1-9, *Other* is the 9th) and twenty new ones after (Swedish, Danish, Norwegian, Finnish, Dutch, Ukrainian, Turkish, Czech, Slovak, Romanian, Greek, Filipino, Bulgarian, Serbian, Croatian, Malay, Indonesian, Japanese, Slovenian, Vietnamese; Tagalog and Filipino are one entry, owner's decision). The page shows the languages as tags with the name; the preview with the abbreviations (`SV`, `FIL`…). The language drop-down menus (filter of *Discovered guilds*, application form) follow the same order and can be searched by typing (#406). An unknown index or bit (from a newer client) is removed by whoever reads: the other languages and the rest of the profile remain.
- **State**: the editor offers only **Recruiting** and **Not recruiting**, with the icons. The badge that the others see has three colours (owner, 2026-12-02): **green** open (`rec = 1`, "Any class" with all the roles or every class with all its roles), **yellow** open only to some classes or roles (`rec = 2`, derived from the grid), **red** closed (`rec = 0`); every badge has the icon (`check_circle`, `filter_alt`, `close`) and the word, never the colour alone. *Not recruiting* hides the grid.
- **Looking for**: the columns are **Tank, Healer, DPS** with the role icons (DPS turns on the melee and ranged bits that the class can play); next to every class the icons of the specialisations that those roles mean, the same as in the Builds. The record does not change: the specialisations are only shown (Q246).

### 3.5 The crest

Guild Finder's engine (`Data/Emblems.lua`, `Data/TabardParts.lua`, `UI/Emblem.lua`, SPEC-08 §2 of that project): the crest is made with the **game's tabard pieces** (background, border, emblem, each with its colour), indicated by **catalogue index**, never copied into the addon.

- `emb = { t = 1 (from the tabard) or 2 (drawn), e, b, g = indices 0–1023, ec, bc, gc = colours 0–0xFFFFFF }`, under 48 bytes.
- **From the tabard** (preferred): `C_GuildInfo.GetGuildTabardInfo("player")` (in the dump, with the optional unit) at the moment of the change; nothing changes by itself when the tabard changes, the editor proposes it.
- **Drawn**: the crest editor (`UI/EmblemDesigner.lua`), redone in Accord's style: background, border (style and colour), emblem (pages of 16 pieces and colour), *Random*, *Reset*; *Done* passes the crest to the draft, *Cancel* and `Esc` change nothing. A new profile starts with the tabard's crest if the game provides it (Q163).
- **Fallbacks**: a piece that the viewer's client does not load becomes the border drawn by the addon or the guild's initial; an invalid crest becomes the default crest. Guild Finder's border and symbol textures (`Media/emblem_*`, ours, GPL-3.0) are ported. In the lists, in the editor and in the preview the shield sits in the container of [ui-style §9.3](ui-style.md#93-shapes) with the theme's colours (Q163); on the **guild page** (§9.2, M20.7) the large crest (150) has Guild Finder's metal frame and gloss (`emblem_frame`, `emblem_gloss`), as the owner approved on 2026-12-02.
- **The custom logo** (#401, §3.8), when the guild has a valid one and the viewer has not turned logos off, is drawn in place of the tabard pieces in the same shield; otherwise the crest above is seen.

### 3.6 Raid progress (Raids part)

Issue #399 (owner, 2026-12-02: all the raids, the date of the first kill of every boss, never hide the numbers). **No new data**: the first kill of a raid boss is already in the guild's **Feats of Strength** (SPEC-19 §4, `L:boss:<encounter>`: a member with Accord who was in the group, with at least half of the group in the guild, writes it once with the day and the names of the members present).

- Whoever answers (§6.2) reads their copy of the Feats (`RaidProgress:Current`, in memory for an hour) and keeps the bosses of the base game's raid table (`Data/RaidProgress.lua`: Molten Core, Onyxia, Blackwing Lair, Zul'Gurub, Ruins and Temple of Ahn'Qiraj, Naxxramas, with the `ENCOUNTER_END` ids [to verify on Forever]) with **at least two guild members** in the entry, not hidden by an officer (Q248).
- The answer carries `rp` = triples of numbers `{ encounter, day, members }` (day = days since 2024-01-01 UTC): **never a name**, neither the members nor whoever wrote the entry. Whoever receives keeps at most 100 triples of integers, each once, no day after tomorrow.
- The **Raid progress** card of the page: one row per raid, the most recent content at the top, the client's raid name (`GroupActivities:Name`), `x/y` bosses, a thin bar, `check_circle` when complete; in the tooltip every boss with the day of the first kill and how many members there were, or *not yet*; below, *Latest first kill* and where the numbers come from. The boss names are the English ones of the table.
- Without the Feats turned on (Community) the part has no data and the card is not there.

### 3.7 The activity numbers (Numbers part)

Issue #400 (owner, 2026-12-02: totals and last week, never hide the numbers, say how many members they come from). Every character with Accord counts **what they do themselves** (`Data/GuildActivity.lua`, Q249):

| Counter | What it counts | Maximum per day |
|---|---|---|
| `dn` | a visit to a dungeon with at least one boss killed | 30 |
| `bg` | a battleground won by the character's faction | 50 |
| `pk` | honourable kills outside the battlegrounds | 500 |
| `qt` | quests turned in | 300 |
| `gr` | a group with at least one player outside the guild, once per group | 60 |

- The character keeps the counts in **a record of their own** of the new **`gstats`** data set (id = their GUID, written only by them; `s` first day counted, `d` day of the newest bucket, `t` the five totals, `w` seven days × five, integers joined by commas; ≤ 384 B), synchronised **only inside the guild** with a summary of its own (`gt`, `gtb` in the `BHELLO`, prefix `)`, 4 blocks, `sparse`). It is written at most every **half hour**, never in combat or during a boss, and at logout; a record not written for 60 days goes away.
- Whoever answers sums the records of the roster's characters (`GuildActivity:Current`, in memory for an hour): `gs = { w = 5 sums of the last 7 days, t = 5 totals, n = accounts that counted, s = first day }`. Whoever receives keeps only integers within the limits.
- The **Activity numbers** card: five tiles with the icon, the 7-day number large and the total small; below, *From N members with Accord, counting since <day>*.

### 3.8 The custom logo (#401)

Owner's decision of 2026-12-02 (it replaces the logo catalogue of the first version of the issue; NEBULA's image was only an example): the GM and the officers put **an image of their own** in the crest's shield. An addon does not read files and does not decode images, so the image becomes a **text code** outside the game ([ADR 0041](../adr/0041-custom-guild-logo-web-converter-own-set-on-demand.md)).

**The web converter**: since 2026-12-02 it is the *Create guild emblem* tool (*Crea emblema gilda*) of the author's site (`https://finland6738.github.io/en/tools/wow-guild-logo/`, repository `Finland6738.github.io`, specification `docs/specs/wow-guild-logo.md` of that repository, interface in the site's nine languages); the English wiki links it, **never the addon**. The old address `https://finland6738.github.io/azeroth-accord/emblem/` (the `site/` folder of this repository, published by the `Pages` workflow) now redirects there. No CDN, no personal data, no network request made by the tool: the image stays in the browser. The GM drags an image (PNG, JPG, WebP, at most 4096 pixels per side), chooses **Whole image** (contained), **Fill the shield** (covered) or **Centered** (whole in a smaller box in the middle of the shield), whether the transparent areas become **black or white**, the **detail** (grid width, 16–192 cells, the maximum by default) and how many colours (2–255, the maximum by default), sees the preview in the shield as Accord draws it (guild page at the real size and enlarged, and lists) and copies the code.

**The algorithm** (the same in the site's `src/scripts/guild-logo.ts` and in `tools/logo_code.py`, the reference; the site's `npm run logo:check` redoes the test images of `Tests/fixtures/logo_codes.lua` and must give the same cells):

| Step | Rule |
|---|---|
| Grid | **scalable** (owner, 2026-12-02: "the maximum possible"): **W × height(W) square cells** over the shield box of `Media/emblem_field.tga` (x 21–107, y 8–124 of 128), W from **16 to 192**, height(W) = ⌊W · 116 / 86 + 0.5⌋ (at most **192 × 259**). The shape of the shield is the `ROWS` table: for each of the 116 pixel rows of the box, the pixels cut per side (measured on the texture); the cell (x, y) is inside when the centre of its column, (x + 0.5) · 86 / W, lies within the pixel row of its centre; outside, the cells are **empty** (index 0) |
| Sampling | the image is fitted to the box (covered, contained, or *Centered*: contained in a box at 72 % of the shield, raised by 5 % of its height); each cell is the average of 4 × 4 points, each the nearest pixel over the chosen background (black or white) |
| Colours | **median cut** down to the chosen number (at most **255**); each cell takes the nearest colour; the palette keeps only the colours used, in the order in which they appear (read left to right, from the top) |
| Drawing | Accord draws **one texture of one colour per rectangle** (the runs of one colour in a row, merged with the same run in the rows below), **never more cells than the shield's physical pixels**: the grid is resampled to the shield's width in pixels (each cell takes the cell under its centre) and, if more than **3000** textures are needed, narrower again by 15 % at a time. The code therefore has no texture limit: the drawing has |
| Payload | version (**2**), W (16–192), n (1–255), n × (r, g, b), then pairs (index, length 1–255) over the W × height(W) cells in reading order, then the **Adler-32** of everything (4 bytes, big-endian) |
| Code | `ACL2:` + Base64 of the **zlib** (RFC 1950) of the payload; at most **15000 characters** (an Accord message carries 16384 bytes, `Codec.MAX_DECODED`: the logo travels alone, §5.1, §6.7); spaces and line breaks are ignored. A longer code the converter redoes with fewer colours (× 3/4, down to 16), then with a narrower grid (W − 16) and the colours asked for, until it fits, and says so |

Measures (the tests, `Tests/test_guild_logo.lua`): the test star at 64 × 86 is **925 characters** and 538 rectangles; a photo at 96 × 129 with 64 colours **3657 characters** and 1648 rectangles; a photo at **192 × 259 with 255 colours** **10957 characters** and 4236 rectangles, which Accord draws with about 2800 textures on the guild page (150 points) and with a grid of 18 × 24 in the list rows (28 points). NEBULA's logo cropped to 96 × 130 with 64 colours is about 2500 characters and 1165 rectangles.

**In Accord** (`Data/GuildLogo.lua`): the validation is strict and rejects everything else with a reason: prefix, Base64 alphabet and length, zlib, payload size, Adler-32 (`checksum`), version, width 16–192, palette 1–255, indices within the palette, runs that cover exactly the cells of the grid, no filled cell outside the shield (`outside`). The code is **only pixel colours**: no file, no displayed text, nothing that runs. `GuildLogo.Placed(logo, size, scale)` gives the rectangles in interface units **snapped to the physical pixels** (`scale`: pixels per unit, from `Theme.PixelSize`), identical on every client with the same screen (edges shared between neighbouring rectangles); `UI/Emblem.lua` draws them with `SetColorTexture` from a **pool** of the frame (a new drawing creates no textures), over the shield field tinted with the colour most used on the logo's edge, and under the gloss and the metal frame on the guild page. An invalid code, or no code, draws the crest of §3.5.

**In the editor** (*Identity* page, under the crest): *Custom logo* with a 64 preview, a box to paste the code in, *Save logo*, *Remove logo* (on the second click), the status line (valid with size in pixels and colours, or the reason for the rejection) and the line *To make a code, use the logo converter on the author's site: see the Guild Discovery page of the wiki* (no link in the addon). The logo is **not in the draft**: *Save logo* writes its record at once (§5.1); the large preview on the right shows the saved logo, that is, what whoever is outside receives.

**The viewer** (Q258): the per-player setting **Show custom guild logos** (*Settings → Appearance*, `account.settings.logos`, **on**). Off, every guild shows the normal crest, the client does not ask for logos from those outside the guild (§6.7) and the editor says so. The *Normal* colour mode does not change: the logo has its own colours, like the crest.

## 4. Who writes it

- **The GM and the officers** (`Store`: NET-12 authority like `guildcfg` and the handbook pages; a record by another author is rejected with `authority`). A rank of writers is not chosen as in the handbook: the profile is the guild's public face (Q141). At most **20 revisions per author per hour**, like the guild builds: whoever writes knows it before saving (`rate`), whoever receives rejects the others (Q155). The checklist control applies also in the data: *Publish* of an incomplete profile answers `incomplete`, and a published profile is not saved incomplete (`GuildProfile.Missing`).
- **Where**: a *Public profile* section in the Officers destination, with the pages of Guild Finder's editor (*Identity*, *About*, *Activity*, *Recruitment*, *Requirements*, *Contact*) and a *Publish* page with the part switches (§3.2) and the **checklist** (subtitle, description of at least 30 characters, main language, commitment, 1 to 3 activities, "Looking for" or recruitment closed, valid Discord code if there is one). *Publish* is active only with every mandatory item in place; when editing it becomes *Save changes*, active only if something changed.
- **The draft** stays on the officer's computer (`AzerothAccordCharDB.gprofileDraft`, per guild, Q161) and is not sent; only *Publish* and *Save changes* write the record, with content, parts and publication in **one revision** (`GuildProfile:Commit`, Q162). The part switches are in the draft; *Take back* (on the second click) withdraws the profile and keeps the fields. A save by another officer in the meantime is reported by name: *Save over theirs* keeps the draft, *Discard changes* shows their version.
- **The live preview** shows **exactly** what a player outside the guild would see: it is the panel of §9.2 drawn from the filtered answer (`GuildProfile.Public`), not from the record. The M20.3 criterion is that the preview and the answer of a test client coincide field by field.
- A member sees the published profile read-only (with the text *This is what players outside the guild see*), even when off (*Not published*): the Officers destination is only for officers, so this view arrives in M20.5 with the *Discover* panel (Q159).
- **Done in M20.3**: the *Public profile* page of the Officers destination (`UI/ProfileEditor.lua`, the model `UI/ProfileEditorModel.lua` ported from Guild Finder's `UI/EditorModel.lua`): a side menu with the seven pages (*Identity*, *About*, *Activity*, *Recruitment*, *Requirements*, *Contact*, *Publish*) and the number of what is missing in each, the form, and on the right the preview (on a narrow page behind the *Preview* button). The preview is `GuildProfile.Answer` of the record that *Publish* would write: the tests compare it field by field with the answer that a test client receives after the trip through CBOR and the receiver's validation (`Tests/test_profile_editor.lua`). In demo mode the page shows an invented profile and writes nothing.

## 5. The `gprofile` data set in the guild

- **One record** per guild, id `profile`, author = the officer who saved it last; the highest `rev` wins like every data set.
- It is synchronised **only inside the guild**, like the other data sets, with an **entry type with its own author** in `Sync.OWN` (proposal: `kind = "gprofile"`, field `gp`, `gpb` in the `BHELLO`, prefix `]`, 1 block, `sparse = true` like the pinned addons: a guild that publishes nothing pays nothing). Never in `c`, `ec`, `bt` or another summary; never `"extra"`.
- Every member with Accord thus has the copy needed to answer (§6.2). A client that does not know the data set (up to `v0.19`) ignores it.

### 5.1 The `glogo` data set (#401)

- **One record** per guild, id `logo`: `{ v = 2, c = code }`, or `{ v = 2 }` when an officer removes the logo. Only the officers write and pass it (NET-12, `authorAny`, like `gprofile`), at most **10 revisions per author per hour**; whoever receives rejects an unknown field, a code that does not pass the validation of §3.8 or is not already cleaned, and a record over **15360 B** (`Config.EstimateSize`).
- **Never inside `gprofile`**: the code (up to 15000 characters) alone exceeds the 2560 B of the profile record (Q158), and a client up to 0.23 would reject the record with a field it does not know (Q230). An **entry type of its own** in `Sync.OWN`: `kind = "glogo"`, field `lo`, `lob` in the `BHELLO`, prefix `{`, 1 block, `sparse` (a guild without a logo pays nothing); never `"extra"`. The record travels **alone** in its `REC` above 1024 B, like `BULK`: a single message for the logo (at most about 11 KB encoded, 44 pieces), separate from the rest of the synchronisation.
- Measure: saving the star logo (925 characters) sent **1111 B** in 5 messages on the guild channel in a test with three clients; the largest logo of the tests (10957 characters) is a `logo` answer of **11056 B**, 44 pieces.

## 6. The `GPROF` request

### 6.1 The message

A new type of [SPEC-02 §2](SPEC-02-network-protocol.md#2-format), `WHISPER` only:

| `k` | From → to | Fields |
|---|---|---|
| `ask` | the seeker → the player asked | `h` = fingerprint of the profile already held for that guild (optional), `n` = name of the guild that the game gave for the unit (optional) |
| `data` | the player asked → the seeker | `g` = guild name (from the game), `f` = faction, `p` = the filtered profile (§3.2), `st` = statistics if the part is on, `rp` = raid progress (§3.6) and `gs` = activity numbers (§3.7) if their parts are on, `h` = fingerprint of `p`, `at` = `upd` |
| `same` | the player asked → the seeker | `h`, `st`, `rp`, `gs` (the held profile is still the same: the panel updates the age, the statistics, the raids and the numbers) |
| `none` | the player asked → the seeker | `g` (the guild uses Accord but has no published profile) |

The request carries nothing about the asker: the sender's name is given by the server.

### 6.2 Who answers

- **The player asked, and only them**, if they have Accord with `discovery` on, are in a guild, are not in demo mode and have finished the first synchronisation exchange (otherwise they would answer `none` for a record they do not have yet). No forwarding to another member: the seeker does not know other names, and a forward would bring their name inside the guild (Q144).
- They answer with `data`, `same` or `none`; with the record but without `on` they answer `none`.
- The answer leaves from `Transport`'s queue with `NORMAL` priority; an answer that has not left within **20 s** is discarded (the asker has stopped waiting). In combat and in boss silence it waits like every whisper.

### 6.3 Limits

| Side | Rule |
|---|---|
| Whoever asks | the same player at most once every **10 minutes** (before that the held copy is shown, with its age); at most **6 requests every 10 minutes** in all, where a request with no answer at all from the name asked stops counting after **2 minutes** (#472, review M-13; an answer, even a discarded one, keeps it counted for the 10 minutes, and the same player is still waited out for 10 minutes); it waits for the answer **15 s**; it accepts an answer only from the name it asked and only within **30 s** of the request; an unrequested answer is discarded. |
| Whoever answers | to the same sender at most **one answer every 10 minutes** (the other requests are silently ignored); at most **20 `data` answers an hour** and **40 answers in all an hour**, then silently ignores until the next hour; `Transport`'s quarantine of the senders that flood ([SPEC-11 §6.3](SPEC-11-data-trust.md)) applies also to whoever is not in the guild. |

Silence tells an abuser nothing; whoever asks honestly sees the held copy or the case of §7. The debug (`/accord debug`, Discovery) counts requests, answers and rejections by reason, never the names (Q145).

### 6.4 Transport and trust outside the guild

Today every message carries the guild key and waits until the guild is known, and a sender who is not in the roster is discarded ([SPEC-02 §5–§6](SPEC-02-network-protocol.md#6-trust-and-integrity)). For `GPROF` only:

- **Outgoing**, the request of someone without a guild leaves **without a guild key** (it does not wait for a guild and is discarded if the character joins a guild while waiting); the answer carries the key of the answerer's guild like every message.
- **The recipient's spelling** is the one the menu gives (`Name-Surname` from the chat link, the name and realm of the unit) or the one written in `/accord guild`; for the answer, the sender that the game gave. Never a truncated name. The filter of the "not found" lines and the wait of [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-whisper-recipients) apply as for the other whispers.
- **Incoming**, `GPROF` is the **only type** accepted from a sender outside the roster (from M22.1 also `GAPPLY`, the applications: §15.3, [ADR 0038](../adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md)): `ask` from anyone (with the limits of §6.3), `data`/`same`/`none` only as an answer to one's own request. Every other type from outside the roster is discarded as today.
- **What cannot be proved**: the seeker has no roster, so cannot check that the profile was written by an officer; they see what the asked player's client says. When they have a unit, the guild name of the answer is compared with `GetGuildInfo(unit)` and an answer from another guild is discarded; from the chat (no unit) the panel writes *Guild name as given by this player's Accord* until a unit confirms it (Q150).
- No request between different factions: a whisper does not cross them; the menu entry does not appear for a player of the other faction (Q152).

### 6.6 Done in M20.4

`Net/Discovery.lua` (`ns.Discovery`), behind the `discovery` switch (off):

- **Whoever asks**: `Discovery:Ask({ unit = … } | { name, server } | name)` checks the switch, demo mode, the guild (Q143), the player themselves, the unit's faction (Q152) and the limits of §6.3, then sends `ask` with `n` (the guild that the game gives for the unit) and `h` (the fingerprint of the held copy of that guild) with `Transport` and the `guildless` option: the message does not carry the guild key, does not wait for a guild and is discarded if the character joins a guild while waiting. After 15 s without an answer the request becomes *no answer* (§7). An answer counts only from the name asked (same spelling, "Name Surname" and "Name-Surname" are one, the player's realm on one side only) and within 30 s; then it is made safe again: `GuildProfile.Sanitize` and the closed list of public fields (`Discovery.CleanProfile`: never `on`, `pub`, `apps`, the author or an unknown field), `GuildStats.ForAnswer` for the statistics, the fingerprint recomputed, the guild name as plain text (at most 48 characters), the faction equal to one's own. With a unit the guild name must be the game's, otherwise the answer is discarded (Q150); without a unit the copy stays *unconfirmed* and the chat line says so. `same` is valid only for the fingerprint sent.
- **Whoever answers**: only with `discovery` on, in a guild, outside demo, and with the record already here or when the signed lists that are here name none (`Sync:Lacks`, Q169; until M39.1 it was 30 s after their own first `HELLO` of the session, `Sync:Settled`); from then on they answer `data` (with `g`, `f`, `p`, `st`, `h`, `at` of `GuildProfile.Answer`), `same` (same fingerprint) or `none`. The statistics are computed only when the Members part is on. The answer leaves with `NORMAL` priority and a lifetime of 20 s; the limits of §6.3 are counted per sender (the spelling, in memory) and per hour.
- **What arrives from outside the roster**: `GPROF` is the only type that a module accepts from a sender who is not in the roster (the other modules check the roster as before); `Transport`'s quarantine for those who flood the decoder applies to all senders.
- **Never saved**: `Transport:SaveQueue` does not keep `GPROF` messages; the limits and requests stay in memory; the received copies stay in memory (at most 100) until M20.5 puts them in `AzerothAccordPersonalDB.discovered` (Q168).
- **What is seen in M20.4** (with the switch on, that is only in the tests until M20.6): chat lines for *Asking…*, the profile received, `none`, no answer with what the game gives and the limits; the panel arrives in M20.5 from the `DISCOVERY_UPDATED` Bus event (Q167).
- `/accord debug`, *Discovery* section: requests, rejections, answers and discards by reason, inspections and held copies; never a name or a guild.

### 6.7 The logo on request (#401)

The logo does not enter the `data` answer, which stays the one of §6.1 (up to 3.3 KB, Q247). It travels separately, only when needed:

| `k` | From → to | Fields |
|---|---|---|
| `data`, `same` | the player asked → the seeker | in addition `lg` = the logo's fingerprint (8 hexadecimals, `Hash.Fast` of the code), only if the profile is published and the guild has a valid logo |
| `lask` | the seeker → the player asked | `h` = the `lg` fingerprint received; it leaves only if the seeker shows logos (§3.8) and does not already hold that logo |
| `logo` | the player asked → the seeker | `h`, `c` = the code |

- **Whoever answers** sends `logo` only to a sender to whom they answered `data` or `same` **in the last minute**, only for the fingerprint of the logo they have now, at most **once every 10 minutes per sender** and **20 an hour** in all, then silence (as Q145); the answer has a lifetime of 30 s. Without a published profile they send nothing.
- **The seeker** accepts `logo` only from the name asked, only for the fingerprint asked, within 30 s of the question; they redo the validation of §3.8 and recompute the fingerprint, then keep the code with the guild's copy (`lc`, `lh` in *Discovered guilds*, in the personal file; when the file is read only the light checks are done, the drawing decodes everything). An answer without `lg` means that the guild no longer has a logo: the copy loses it. With the same fingerprint the held logo stays and is not asked for again.
- **Bytes**: the star logo is **1012 B** encoded (4 pieces of 255 B); a complete request by someone outside, profile and logo, moved **1511 B** in 9 whispers in the three-client test (`Tests/test_guild_logo.lua`). The worst case, a code of 4000 characters, is about 16 pieces, always once per sender every 10 minutes.
- **Old clients** (Q257): up to 0.23 the seeker reads a closed list and ignores `lg`; whoever answers discards `lask` as an unknown type (`kind`), silently. The logo changes neither the `gprofile` record nor its fingerprint, so the answers of a member with an old version stay the same.

### 6.5 What is never sent

- no name, GUID, rank, note, zone, level or login time of a member, not even of the answerer (the seeker already knows their name);
- no record of another data set (extended roster, accounts, contacts, professions, likes, co-play, bank, events, handbook, quests, groups, builds…);
- no part of the profile that is off and no field outside the closed list of `GuildProfile.Public`;
- nothing about the asker enters a guild record: the request is not saved and is forgotten after the limits of §6.3 (in memory). How an application enters the guild is in §15 (M22.1).

## 7. Without Accord: what the game gives

When no answer arrives within 15 s, the panel shows what the game knows about the player asked:

- **the guild name** with `GetGuildInfo(unit)` (in the dump), at once, when there is a unit;
- **the members** (and the achievement points, if greater than zero) with `C_PaperDollInfo.GetInspectGuildInfo(unit)` (in the dump it is in the `PaperDollInfo` system, not a global function: `achievementPoints`, `numMembers`, `guildName`, `realmName`; the global `GetInspectGuildInfo` of the older clients stays as a fallback), which asks for an **inspection**: only if `CanInspect(unit)`, outside combat, with the game's inspect window closed and at most one every 10 s (Q153); `NotifyInspect(unit)`, then `INSPECT_READY` with the unit's GUID within 5 s, then `ClearInspectPlayer()` only if Accord started the inspection [verify on Forever that `GetInspectGuildInfo` answers for a player of another guild];
- **the guild's crest** with `C_GuildInfo.GetGuildTabardInfo(unit)`, if the game gives it for a unit other than `player` [verify];
- the sentence: *No answer from this player's Accord. They may not use Accord, or may be busy: ask again later or ask another member.* The panel does not claim that the guild does not use Accord (DIS-09): another member might (Q144).

From the chat, without a unit, the game does not give the guild by name: the panel says so (*Target this player to see their guild*). Accord does not use `/who` (`C_FriendList.SendWho`) to look for it.

**Done in M20.4** (Q166): the guild name and the inspection are read **at the time of the request**, while the unit still points to the player asked (after 15 s the target may have changed), and are shown only if the answer does not arrive. The inspection follows Q153: `CanInspect`, outside combat, with `InspectFrame` closed, one every 10 s; `INSPECT_READY` is valid only with the GUID of the unit asked and only if the unit still points to that GUID; without `INSPECT_READY` within 5 s the inspection is closed; `ClearInspectPlayer` only for the inspection started by Accord. The crest without Accord is left for the M20.5 panel (`Compat.Guild.TabardInfo(unit)`).

## 8. The menu entry

- **Where**: *Discover guild* in the right-click menus on a player: in the world and on the target, in the party and in the raid, on the name in the chat. The hook is **`Menu.ModifyMenu`** with the tags of the unit menus (proposal: `MENU_UNIT_PLAYER`, `MENU_UNIT_TARGET`, `MENU_UNIT_PARTY`, `MENU_UNIT_RAID_PLAYER`, `MENU_UNIT_FRIEND`, `MENU_UNIT_ENEMY_PLAYER` for one's own faction) and the context data (`unit`, `name`, `server`).
- **[verify on Forever]**: the dump does not have the `Menu` table (no `Menu.ModifyMenu`, no `MENU_UNIT_*` tag); it does have `UnitPopup_OpenMenu` and `DisplayUnitPopupTooltip`, which in the modern client belong to the menu system where `Menu` lives, loaded by a Blizzard addon after the dump was exported. M20.4 checks `Menu and Menu.ModifyMenu` at startup and after `ADDON_LOADED` of `Blizzard_Menu`; the tag names are read in the game ([SPEC-10 R47](SPEC-10-risks-open-questions.md)).
- **When it appears**: only if the character **has no guild** (Q143), the target is another player of one's own faction and `discovery` is on. The entry calls only one Accord function: no protected button, no change to the game's menus (no `UIDropDownMenu_AddButton` or replacements of `UnitPopup_*`, which risk taint).
- **Fallbacks**, always present even when the menu works:
  1. `/accord guild <name>` (or `/accord guild` with a player as the target) asks that player for the profile;
  2. in the *Discover* tab, with a player as the target, the button **Discover <name>'s guild**, updated on `PLAYER_TARGET_CHANGED`.
- **Done in M20.4** (`UI/DiscoveryMenu.lua`): the hook on `MENU_UNIT_PLAYER`, `MENU_UNIT_TARGET`, `MENU_UNIT_PARTY`, `MENU_UNIT_RAID_PLAYER`, `MENU_UNIT_FRIEND` and `MENU_UNIT_ENEMY_PLAYER` at startup, or at `ADDON_LOADED` of `Blizzard_Menu` if `Menu` is not there yet; without `Menu.ModifyMenu` it touches no menu and `/accord debug` says so. The entry adds a divider and a button that calls only `Discovery:Ask`. With a unit only another player is valid (`UnitIsPlayer`, never the player themselves or a creature) of one's own faction; the name is the full one of `UnitFullName` (name and surname or realm joined by the hyphen); from the chat the name comes from `chatTarget` or from `name` and `server` of the context. A unit for which the game gives no guild shows the entry all the same (Q165). Fallback 1 is `/accord guild` (with the switch off the command does not exist); fallback 2 arrives with the tab in M20.5.
- **Done in M20.5** (`UI/Discover.lua`): fallback 2, the *Discover <name>'s guild* button above the panel, updated on `PLAYER_TARGET_CHANGED`, visible with a player of one's own faction as the target; its tooltip says why it cannot ask; a player asked less than 10 minutes ago shows the held copy (Q174).

## 9. The home without a guild

### 9.1 Navigation

Without a guild, Accord today does not open the panel (`Shell:OpenView` prints *You are not in a guild*). From M20.5, with `discovery` on, `/accord`, the minimap button and the addon compartment open the **standalone window** with a reduced bar (Q127, Q154):

| Destination | Pages | Notes |
|---|---|---|
| **Guilds** (*Gilde*) | *Discover*, *Discovered guilds*, *My applications* (M22.2, §15.8) | icon chosen in M20.5 among those of the atlas with the filled variant; since #529 the owner's **Guild Finder illustration** (§9.4) |
| **Personal** | the four pages of [SPEC-23](SPEC-23-personal.md) | the data is already only on this computer (Q127) |
| Settings | look, language, colour vision, *What I share* | the guild settings are not there |

The notification centre and the summary at login stay the guild's (the history is per guild, Q132): without a guild there are no notices. Joining a guild brings back the usual bar at the next `GUILD_CHANGED`; leaving one brings this one.

**Done in M20.5** (`UI/Shell.lua`, Q173, Q175): `Shell.Guildless()` is true without a guild with `discovery` on; then only the views with `guildless = true` are shown (*Discover*, *Discovered guilds*, the four pages of Personal, the Settings) and the bar is *Guilds* (icon `groups`), *Personal*, *Settings*. The status line says *No guild: discover one*; the main character is not asked for; leaving a guild with the window open shows this home instead of closing the window. The Settings keep the look card, *What I share* and *Info*.

### 9.2 The Discover tab

**From M20.7** (owner, 2026-12-02: "I would adapt only the colours, leave the button shape as it is"; "the logos as in the image are fine"): the page is the **port of Guild Finder's guild page** (`UI/GuildPage.lua`, `UI/GuildPageModel.lua`, from its `UI/GuildPage*.lua` and from the `02-guild-page.html` mockup), with the same layout and only Accord's colours. The functions stay those decided for Accord, listed below.

- **Left page** (`surface-1`): the large crest with the metal frame (§3.5), the name, the subtitle, the tags (languages, faction, commitment), the *Apply* space (the button and its line from M22.2, §15.8), *Contact* with the Discord field (only if the part is on), *Listed since · Updated* and the age of the answer.
- **Right page** (`bg`): the **banner** (§3.1 `bg`; the six images of Guild Finder's mockup generator, drawn by `tools/make_banners.py` with their colours, never recoloured; the default is the `surface-3` surface without an image) fading into the page colour. The **Looking for** card sits over the banner by 58 points, `raised` with an `accent` ring. Below there are two columns: About and Activity on the left, Members and Requirements on the right (a single column when the page is narrow). The two pages scroll with the wheel.
- **Colours** (tokens of the active theme, never hexadecimals): parchment → surfaces; the red of the main button → the `accent` with the `on-accent` text; the *tonal* beige → `secondary-container`; the golden card → `raised` with the `accent` ring; the tags → `neon`, `ok`, `accent` tints; the days that are on → `accent`. The *Normal* colour mode does not change.
- **Buttons**: Guild Finder's glossy pills (`UI/Widgets/Gloss.lua`, its `pill*` textures): same shape, gloss and border, colours from the tokens.
- **Not ported**: the contact rows with *Whisper* (DIS-06, decision 4) and the *How applying works* box.

The content of every section stays that of M20.5:

1. crest (96 px), name, subtitle, faction, languages, commitment; *Listed since* and *Updated*; the age of the answer ("asked 3 minutes ago");
2. **Looking for**: the recruitment badge (green, yellow, red, with the icon and the word, §3.0), the classes with the icons of the specialisations wanted circled with the role colour (*Any class* with the role icons), the Tank / Healer / DPS legend, and "They are looking for your class: Mage · DPS" when class and role match;
3. **About** and **Activity** (days and time window **in the viewer's time zone**, UTC in small; *All day*). From #397 the activities are **badges coloured by type** (PvE, PvP, economy, social life) with the glossary icon, without the numbers 1-2-3: the first is the most important and is a little larger (Q245); the commitment has a tint per level; the days that are on are a soft tint with the letter, those that are off only the border;
4. **Requirements** with ✓ or ✗ for the linked character (level, item level from [SPEC-23 §6.1](SPEC-23-personal.md#61-the-il-field-of-the-accounts-record), note); a missing datum shows neither ✓ nor ✗;
5. **Members** (if on): active in 7 days, unique players as a range with the explanation in the tooltip, at the maximum level, and from #397 a **histogram** of the active characters by class (one bar per class of the faction in the class colour with a slight gradient, the class icon below, the count and the share in the tooltip; Q245);
5b. **Raid progress** and **Activity numbers** (if on, §3.6 and §3.7), at full width below the columns;
6. **Contact** (if on): the Discord link in a read-only field that selects everything on click (*Press Ctrl+C to copy*); no name, no *Whisper* (DIS-06);
7. the *Apply* button in the space below the tags of the left page (M22.2, §15.8).

States: no request yet (*Right-click a player and choose Discover guild*, with the fallbacks of §8); waiting (*Asking <name>…*, with the time); `none` (*<Guild> uses Accord but has not published a profile*); no answer (§7); limit of §6.3 (the held copy and *You can ask again in 6 min*).

**Done in M20.5** (`UI/Discover.lua`, `UI/DiscoverModel.lua`; Q174, Q178, Q180; the `UI/ProfilePanel.lua` panel was replaced in M20.7 by the page above): the panel was a single scrolling column, drawn from `ProfileEditorModel.Card` of the answer and from `DiscoverModel.Lines` (the lines of the officers' preview plus those of the viewer: *Received …*, *They are looking for your class: Mage · Ranged DPS*, ✓ or ✗ with the word and the character's value, *Guild name as given by this player's Accord* when the game has not confirmed the name). The Discord link sits in a read-only field that is selected for Ctrl+C. A new request opens the page; a click on a row of *Discovered guilds* opens it on the held copy, with *Latest request* to go back. The same column, without the viewer's controls, is the **Public profile** page of the Guild destination for members (Q159, Q180): *This is what players outside the guild see*, or *Not published*.

### 9.4 The on-screen icon (#529)

Owner, 2026-12-03 (issue #529): a round, movable and clickable icon, ported from Guild Finder's officer notification (`UI/Notify*.lua`) in Accord's colours and with Accord's widgets (`UI/FloatIcon.lua`, the windowless model `UI/FloatIconModel.lua`). It has two faces and a client shows at most one:

| Who | Face | Number on the badge | Left click | Right click |
|---|---|---|---|---|
| **without a guild**, `discovery` on | Guild Finder's illustration (a tower with three banners on dark teal, supplied by the owner, `Media/guild_finder_128`, cropped to a circle) | the answers to applications not yet seen (`ApplyModel.Unseen`, §15.8) | opens *Guilds > Discover* | a short list of the player's applications (unseen answers first, then the newest; at most 5), *Open my applications*, *Open Accord* |
| **GM and officers**, `applications` on | the guild's crest in miniature (§15.9) | the applications waiting for an answer | opens or closes Accord's window | the quick list (§15.9) |

A member has no face: their client never shows the icon.

- **Moving it**: *Shift-drag* (a plain drag does not move it, as in Guild Finder); the position is saved **per character** (`char.ui.floatPos`, at the centre right until it is moved) and the icon stays inside the screen.
- **In combat** it is hidden (`PLAYER_REGEN_DISABLED`) and comes back at the end (`PLAYER_REGEN_ENABLED`); the list closes with it.
- **Tooltip**: the title (*Guild applications* or *Guild Finder*), the number (*Applications waiting for an answer: 2*, *New answers to your applications: 1*, or that there is nothing), the three actions (left click, right click, *Shift-drag: move the icon*).
- **The bell (#846)**: every player in a guild who is not an officer with applications on gets a third face, the bell (icon `notifications`, `ui-icons.md`): the badge counts the notices not seen yet (`Notify:Unread`, the number of the Notices page; no new traffic), the icon is there only while one waits (`idle` otherwise), left or right click opens *Action Center > Notices*, the tooltip lists the counts by module (`FloatIconModel.Notices`). An officer or a guild-less player keeps their face and sees the same count on a small bell chip at its lower right and in the tooltip. The count is never on the minimap button. `FloatIconModel.Face()` is the face (`Mode()` stays the two faces with a list). Same switch, same place, same combat rule.
- **Settings** (*Notices* card, per account): *Notification icon on screen* (`account.settings.floatIcon`, on) for whoever has a face (every player in a guild, or without a guild); *Only when something is pending* (`account.settings.floatPending`, on) only for officers: the officers' icon is there only while an application is waiting, the one without a guild is always there because it is the door to Guild Finder. The sound of a new application is the *Sound* output of the *Applications* module of the same card (`account.settings.notify.apps.sound`, off): no duplicate switch.
- **The bar**: the illustration is also the icon of the *Guilds* destination of the reduced bar (§9.1), in place of the `groups` glyph ([ui-icons §5](ui-icons.md)); it is never tinted (80 % opaque when the destination is not chosen).
- **The minimap tooltip** (`Shell.FillTooltip`) has a line for the unseen answers of someone without a guild (*New answers to your applications: N*) and one for the officers' applications waiting (§15.9).
- **To verify in the game**: the look of the texture and of the circle at small sizes, Shift-drag, the position after `/reload` and with another resolution, the icon that disappears and comes back with combat.

### 9.3 The Discovered guilds tab

- **One row per discovered guild**: crest, name, faction, commitment, activities, recruitment, requirements met or not, discovered (date), updated (age). Sortable columns ([ui-style §9.9](ui-style.md#99-always-sortable-tables-owner-2026-11-27)); a click opens the held profile in *Discover*; *Remove* removes the row (the second click confirms).
- **Filters** from Guild Finder's model (`UI/FilterModel.lua`): *Recruiting only*, *Looking for my class*, role, *Requirements met*, *New player friendly*, language, commitment, activity, days, time window; all off by default (the list is short and made by the viewer); *Reset*.
- **Where it lives**: in the personal file `AzerothAccordPersonalDB` (`discovered`), for the whole account and per realm and faction, because it belongs to no guild and *Delete guild data* must not remove it; at most **100 guilds** (the oldest leaves); a guild not updated for 30 days has its age in the warning colour. It does not enter the personal backup or an export and is never sent (DIS-08, Q147).
- Only the filtered answer, its fingerprint and the dates are kept; **not** the name of the player asked.
- **Done in M20.5** (`Data/Discovered.lua`, `UI/DiscoveredGuilds.lua`; Q176, Q177): `AzerothAccordPersonalDB.discovered[id]` with the id of `Discovery.GuildId` (realm, faction, name) = `{ g, f, r, p, h, at, st, got, found, confirmed }`; every entry read from the file is made safe again; `Net/Discovery.lua` keeps the answers there (in place of M20.4's in-memory copy, Q168). The list shows the guilds of the character's realm; the filters are chips (*Recruiting only*, *Looking for my class*, *Requirements met*, *New player friendly*) and menus (role, language, commitment, activity, day, *from*, *to*), with *Reset filters* and the number of guilds shown; the column order is remembered.

## 10. Traffic

- **In the guild**: a `gprofile` record (≤ 2.5 KB, Q158) on `GUILD` at every publication or change, then like every data set; the `gp` summary costs 11 bytes per author only in the guilds that publish (`sparse`). The budget of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) does not change. **M20.2 measure** (`Tests/test_guild_profile.lua`): a save and a publication of a complete profile go in a single send, **408 B in 2 messages** on `GUILD`; the `BHELLO` of 1000 authors with `gpb` 669 B (limit 720 B, Q117).
- **Outside the guild**: a request is about 40 B; a `data` answer 1–2.5 KB (4–12 pieces), `same` and `none` about 30 B. In the worst case a much-asked player sends 20 `data` answers an hour: about 50 KB/hour, 0.8 KB/min, under the limit of the most loaded client (2 KB/min) and only for them; whoever asks has at most 6 requests counted (§6.3): 6 every 10 minutes if they answer, at most 6 every 2 minutes, all from a click of theirs, if none answers.
- No periodic message: without requests M20 adds no traffic outside the guild.

## 11. Accessibility of the new views

Every new page (profile editor, *Discover*, *Discovered guilds*) has in its step's PR a review with these rules (the profile editor: M20.3 review at the end of the paragraph):

- **Contrast** of [ui-style §4.2](ui-style.md#42-contrast) in all three themes; text over crests and images only with its container.
- **Never colour alone** ([ui-style §10.3](ui-style.md#103-never-colour-alone)): ✓ and ✗ of the requirements with the icon and the word, the recruitment state with the text, the class bar with the number in the tooltip; in the red-green and blue-yellow modes the marks of §10.
- **Font size**: never below the smallest scale of [ui-style §9.4](ui-style.md#94-typography); the panel reads at the game's interface scales between 0.64 and 1.15.
- **Keyboard**: `Esc` closes, `Enter` in the search box and in the editor fields confirms, `Tab` moves to the next editor field; every action also has a command (`/accord guild`).
- **Tooltips** on every icon (classes, roles, activities, languages written as `EN`, `IT`…), on the commitment (the explanation) and on the estimated statistics.
- **Small screens**: the panel and the list work at 1024 × 768 with the smallest window; long text wraps and the column scrolls.
- **Clear empty states**: every empty view says why and what the next step is (§9.2, §9.3).

**M20.3 review (the profile editor and the crest)**, outside the game:

- *Contrast*: only the theme tokens (text `text-1`/`text-2`/`text-3`, states `ok`/`warn`/`err`, containers `surface-1`/`surface-2`); the only colours outside the theme are those of the crest, which is profile data, and no text sits on it (the initial has an outline). In the *Normal* colour-vision mode nothing changes: the marks of the red-green and blue-yellow modes come from `Theme`.
- *Never colour alone*: every item of the checklist has the icon and the word (*done*, *to do*, *to fix*, *optional*); every page of the menu has the number of what is missing; the roles have the name above the column and the box has a tooltip (class · role · wanted or not, Q164); the crest colour boxes say the colour in the tooltip.
- *Font size*: no text below `Small` (11 points); long texts wrap.
- *Keyboard*: `Tab` moves to the next field of the page (from the last it returns to the first), `Shift+Tab` to the previous ([ui-style §9.19](ui-style.md)), `Enter` confirms the field, `Esc` leaves the field and closes the crest editor without changing anything.
- *Tooltips*: the main button says why it cannot be pressed; the part switches say what they contain; the preview lines with an extra meaning (languages, commitment, unique players) have their own.
- *Small screens*: below 700 points of width the preview goes behind the *Preview* button; below 700 the steps are a field at the top of the card, in place of the menu (since #755; before, below 620, an icon-only menu); the form and the preview scroll.
- *Empty states*: a new profile says *Not published yet*, every missing item has *Go to …*, a missing crest says that the initial will be seen; the tabard that the game has not yet sent or that is not there is said.
- To be tried in the game (M20.6): the interface scales 0.64 and 1.15, the three themes, 1024 × 768.

**M20.5 review (*Discover*, *Discovered guilds*, members' *Public profile*)**, outside the game:

- *Contrast*: only the theme tokens (`text-1`/`text-2`/`text-3` on the `surface-1` container, `ok`/`warn`/`err` for the states); no text on a crest. In the *Normal* colour-vision mode nothing changes: the mark icons are the usual ones and the marks of the red-green and blue-yellow modes come from `Theme`.
- *Never colour alone*: every requirement has the icon (✓ `check`, ✗ `close`) and the word (*met*, *not met*), also in the *Requirements* column; the recruitment state is written; the class wanted has the icon and the sentence; an old age (over 30 days) also has the tooltip that says so; the unconfirmed name has the warning icon and the sentence.
- *Font size*: no text below `Small`; the long lines of the panel wrap and the column scrolls with the wheel.
- *Keyboard*: `Esc` closes the window; the Discord field takes the focus, selects the link for Ctrl+C and `Esc` leaves it; every action also has a command (`/accord guild`, `/accord`).
- *Tooltips*: the target button (what it does, and why it cannot ask), every chip and every filter menu, *Remove* (the second click confirms), every row of the list (faction, commitment, the old age, the click that opens the profile), the panel lines with an extra meaning (languages, commitment, unique players, unconfirmed name), the Discord field.
- *Small screens*: the panel is a single scrolling column; the filters wrap onto several rows; the table scrolls and shortens the flexible columns (the cut text can be read in the row's tooltip).
- *Empty states*: *Discover* without requests says how to ask and the fallbacks; while waiting the seconds; *none*, no answer and the limit say why and what to do; an empty *Discovered guilds* says how to discover a guild; with filters that hide everything, *No guild matches the filters* and *Reset filters*; the members' page says *Not published* and who can publish it.
- To be tried in the game (M20.6): the interface scales 0.64 and 1.15, the three themes, 1024 × 768, the focus of the Discord field.

**M24.5 review (*Find a guild*, the *Guild catalogue* row of *What I share*)**, outside the game:

- *Contrast*: only the theme tokens; the segment is the kit's (the chosen segment has the `control-active` background and the tick), *Catalogue* is in `text-2`, the count line in `text-3`. No text on the crests.
- *Never colour alone*: *Catalogue* has the `campaign` icon **and** the word, and the row's tooltip explains it; the chosen segment has the tick; the new guilds are a sentence with the number.
- *Font size*: no text below `Small`; the sentences of the empty states wrap.
- *Keyboard*: `Esc` closes the window, `Page Up` and `Page Down` scroll the table with the pointer over it; the segment, the filters and *Remove* are used with the pointer, like the other bars of the addon; every guild can also be asked for with `/accord guild Name`.
- *Tooltips*: the title of the *Source* column says what the empty cell means; *Remove* says that the guild does not come back by itself and that the right click brings it back; the row of a catalogue guild says why it is there; *Load full profile* says what it does and, when off, why (the tooltip appears even when off).
- *Load full profile*: icon **and** words; the outcome is a text line with the icon (`schedule`, `warning`), never the colour alone.
- *Small screens*: the segment has its own row above the filters, which wrap; with a narrow window the fixed columns shrink and the cut text can be read in the tooltip. The *Source* column is added to the others: **to be tried in the game** at 720 points and at the scales 0.64 and 1.15.
- *Empty states*: no guild; no *Discovered* guild; none from the catalogue; none that passes the filters (with *Reset filters*). Each says why and the next step.

## 12. Guild Finder inventory

### 12.1 What is ported

| Guild Finder module | What is taken | Where it goes in Accord | Step |
|---|---|---|---|
| `Data/Listing.lua` | announcement model and validation (`CleanText`, fields, limits, Discord) | `Data/GuildProfile.lua`, a single record instead of summary and detail | M20.2 |
| `Data/Enums.lua` | languages, activities, commitment, roles, class-role combinations | `Data/GuildProfile.lua` (or a `Data/ProfileEnums.lua`) | M20.2 |
| `Core/Normalize.lua` | `Utf8Len`, `Utf8Sub`, the normalisation for sorting and searching, where Accord does not already have it | Accord's `Core/` | M20.2 |
| `Data/Stats.lua` | computation of the active, of the maximum level and of the classes; the range of unique players | `Data/GuildStats.lua`, with Accord's accounts in place of the `GTOK` | M20.2 |
| `Data/Emblems.lua`, `Data/TabardParts.lua` | rules, layers and catalogue of the crest | the same names in `Data/` | M20.2 |
| `UI/EditorModel.lua`, `UI/EditorSteps.lua`, `UI/Editor.lua` | the editor steps, the checklist, the draft, the preview | `UI/ProfileEditor.lua` and its model, in the Officers destination | M20.3 |
| `UI/Emblem.lua`, `UI/EmblemDesigner.lua`, `Media/emblem_*` | the drawn crest and its editor; our borders and symbols | Accord's `UI/` and `Media/`, in Accord's style | M20.3 |
| `UI/GuildPageModel.lua`, `UI/GuildPage.lua` | the guild page: "Looking for", requirements for the viewer, days and hours in their time zone, members | `UI/Discover.lua` and its model, without contacts or *Whisper* | M20.5 |
| `UI/FilterModel.lua`, `UI/FilterPanel.lua`, `UI/BrowseModel.lua` (`Requirements`, `WantsClass`, `ToLocal`) | the filters and the comparisons | `UI/DiscoveredGuilds.lua` and its model | M20.5 |
| `Locale/enUS.lua` | the texts of the ported parts | Accord's `Locale/enUS.lua` and `itIT.lua` | M20.2–M20.5 |
| `tools/probe` (`Checks_Tabard.lua`) | the way of reading the tabard pieces in the game | the M20.6 checklist | M20.6 |
| `Data/Applications.lua`, `Data/Inbox.lua`, `Data/Decisions.lua`, `Net/Delivery.lua`, `Net/InboxSync.lua`, `UI/Apply*.lua`, `UI/Applications*.lua`, `UI/MyApplication.lua` | applications, delayed delivery, officers' copies, closing cases | M22 | M22 |
| `UI/Notify.lua`, `UI/NotifyModel.lua` | the officers' movable icon with the badge and the quick list (Invite, Decline, *Open all applications*) | `UI/FloatIcon.lua`, `UI/FloatIconModel.lua`, with the guildless face added (§9.4) | #529 |

### 12.2 What is not ported

| Module | Why |
|---|---|
| `Net/Channel.lua` | the public hidden channel: against decision 2 and ADR 0035 (M24 has no channel either, §16.10) |
| `Data/Catalog.lua`, `Net/Sync.lua` | the catalogue of all the guilds and its synchronisation on the channel: no shared catalogue (decision 2; the M24 catalogue is by proximity, §16) |
| `Data/Seed.lua` | fake announcements for the catalogue; Accord's demo invents its own discovered guilds (§13) |
| `Net/Ping.lua` | the channel check |
| `Data/OwnListing.lua` | the guild copy only from the GM and the `ANN`/`GLIST` publication: in its place the `gprofile` data set and Accord's synchronisation |
| `UI/Browse.lua` | the catalogue list; only the model of the rows and of the filters stays (§12.1) |
| the client's illustrations as backgrounds (Guild Finder's `Data/Assets.lua`) | they must be tried one by one in the game; from M20.7 the banners are our own images of `Data/Banners.lua` (Q148) |
| `Core/*` (Compat, Config, Bus, Init, Diagnostics, Role), `Net/Codec.lua`, `Net/Transport.lua`, `UI/Widgets/*`, `UI/Skin.lua`, `UI/Nav.lua`, `UI/Main.lua`, `UI/Settings*.lua`, `UI/Entry.lua`, `UI/MyGuild*.lua`, `UI/Gallery.lua`, `UI/DiagnosticsBox.lua` | Accord has them since M1 (ADR 0018) or has replaced them with its own bar, its notices and the Material 3 style |
| the parchment | the surfaces of Accord's theme (M20.7: the guild page is Guild Finder's, with Accord's colours) |
| the `GTOK` tokens and the *Share anonymous alt count* option | Accord's accounts replace them (§3.4) and ADR 0031 wants no new player switches |

## 13. Demo and tests

- **Demo mode** ([SPEC-11 §3](SPEC-11-data-trust.md)): the home without a guild shows three invented discovered guilds (one that recruits the character's class, one closed, one without statistics) and no request leaves; the officers' *Public profile* section shows an invented profile. **M20.5 (Q179)**: the demo is an invented guild, so the home without a guild has no demo and the three invented guilds are not made; the members' *Public profile* page shows the invented profile in the demo.
- **Offline tests**: the filter of the parts (every part that is off absent, every unknown field absent), the limits of the two sides, the unrequested answer discarded, the sender outside the roster accepted only for `GPROF`, the preview equal to the answer, the computation of the statistics without names.

## 14. To verify in the game

| What | Why | Step |
|---|---|---|
| `Menu.ModifyMenu` and the `MENU_UNIT_*` tags, and the `unit`, `name`, `server`, `chatTarget` fields of the context | the dump does not have the `Menu` table (§8, R47); M20.4 follows the modern client's API and tests it only outside the game | M20.4, M20.6 |
| `C_PaperDollInfo.GetInspectGuildInfo` for a player of another guild, and the inspection without the game's window | in the dump, never tried (§7); M20.4 tests it only outside the game | M20.4, M20.6 |
| `C_GuildInfo.GetGuildTabardInfo(unit)` for a unit other than `player` | the argument is in the dump, the behaviour is not (§7) | M20.4 |
| an addon whisper to a player outside the guild, with their spelling from the chat and from the unit (`UnitFullName` of another player on Forever) | Q77, §6.4; M20.4 tests it only with the simulator | M20.4, M20.6 |
| `GetGuildTabardInfo("player")` and the tabard pieces (the field names of `GuildTabardInfo`, which the dump does not have, the emblem sheet, the colours) | Guild Finder's catalogue was provisional (§3.5); M20.3 reads the tabard with `Compat.Guild.TabardInfo` and leaves `TabardParts.PROVISIONAL` (Q163) | M20.3, M20.6 |
| the custom logo: whether 3000 textures (the drawing limit) slow down the guild page and the list of discovered guilds, the grid snapped to the physical pixels, the seams between neighbouring rectangles at every interface scale, `C_EncodingUtil.DecompressString` with `Enum.CompressionMethod.Zlib` on the converter's code | in the dump, but tried only with Python's zlib in the tests (§3.8) | #401 |
| the logo whisper (`lask`, `logo`) between a player without a guild and a member, up to about 45 pieces | tried only with the simulator (§6.7) | #401 |

## 15. Applications (M22)

Specification of M22 ([roadmap](../roadmap/M22-guild-applications.md)), written in M22.1: a player **without a guild** sends an **application** with a message to a guild they have discovered (§6–§9); the GM and the officers see it in a table (M22.3) and from there whisper, invite or answer. The exception to the rule "no data leaves the guild" and the new message accepted from outside the roster are in [ADR 0038](../adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md). The owner's decisions (2026-11-30 and 2026-12-01) are in the roadmap file: one application per guild, withdrawable with a week's wait, never again after a refusal or an expiry, the officers' block that does not expire, the blocked player who knows only that they *were not accepted* and who still receives the public profile.

**Switch.** All of M22 sits behind the `applications` switch of `Core/Features.lua`, which **requires** `discovery` (`Features.REQUIRES`) and is **off until M22.4**. Off: no application leaves, no member keeps or passes it, no officer writes it or answers, and the `gapp` and `gblock` data sets are neither written nor synchronised.

### 15.1 Rules

| # | Rule | Where it is checked |
|---|---|---|
| APP-01 | Only a character **without a guild** applies. | the applicant (`Applications:CanApply`) |
| APP-02 | **One application per player per guild** (decision 5): an open one rejects the second. The player is the character and, when known, the **account**: on the applicant's side the copies belong to the whole account (`AzerothAccordPersonalDB`), on the officers' side the **account token per guild** `ac` also counts (Q227). | both sides: `CanApply` (`applied`), `AppInbox:Receive` (`refused`, `dup`) |
| APP-03 | After a **withdrawal**, a new application to that guild only **7 days** later; the form says from which day. | both sides (`wait` with the day) |
| APP-04 | After a **refusal** or an **expiry**, **never again** to that guild (decision 7). These do not count: a refusal because the guild turned the profile off (`y = closed`), an application that never reached an officer (`y = undelivered`: still *sent* at expiry, even if a member held it) and a withdrawal because the player joined another guild (`y = joined`, without the week's wait) (Q260). | both sides (`never`) |
| APP-05 | The **message is mandatory**: plain text, at most **300 characters** and **6 lines** (Q224), with the rules of the profile texts (`GuildProfile.CleanText`: no colours, links or textures, every `\|` doubled). | both sides (`Applications.CleanFields`) |
| APP-06 | At most **5 open applications** at once, to different guilds (Q226). | the applicant (`busy`) |
| APP-07 | An open application **expires 30 days** after sending (Q224); the expiry is computed from the sending time on every client, without writes or messages. | `Applications.Effective` |
| APP-08 | A player **blocked** by the officers (by name and, when known, by token) receives *not accepted*; their application **never reaches the table**. The block **is not a refusal**: after *Unblock* APP-02–APP-04 apply again (decisions 6, 8, 10). | the officers (`AppInbox:Receive`, `AppInbox:Block`) |
| APP-09 | The block stops **only** applications: the answers to `GPROF` (§6) never look at it (decision 9). | `Net/Discovery.lua` does not read `gblock` |
| APP-10 | Outside the guild only the **status** of the player's own application leaves, sent to them; no guild data. The name of the officer who answers is the sender of their whisper, as when they will whisper from the table (Q225); no other name. | `Net/AppDelivery.lua` (§15.3) |
| APP-11 | **Only the GM and the officers** write and keep the copies (data sets of the officer tools, OFF-01–OFF-09). | `Store` (`officerTool`, `restricted`, `authority`) |
| APP-12 | **Limits** on both sides (§15.3); a status answer is accepted only for an id of this account, from whoever was whispered or from an officer. | `Net/AppDelivery.lua` |

### 15.2 The application

Fields (the same short names on both sides and in the message):

| Field | Meaning | Limits |
|---|---|---|
| (sender) | the character who applies: the name that the server gives the message, never a field | — |
| `c`, `lv` | class and level | `c` 1–255, `lv` 1–maximum level |
| `ro` | roles (mask of [§3.1](#31-parts-and-fields): tank, healer, melee, ranged) | only those of the class; optional |
| `m` | the message | mandatory, APP-05 |
| `il` | average item level | 1–999, optional |
| `lg` | language (the list of §3.1) | optional |
| `dy`, `t0`, `t1` | days and time window of play, like the profile (UTC minutes) | optional |
| `at` | sending (server time) | not in the future beyond 300 s |
| `ac` | account token for this guild (APP-02) | 8 hexadecimal digits |

- **The states**: `sent` (on the applicant's side), `received` (in the officers' table), then a final one that no longer changes: `accepted`, `declined`, `withdrawn`, `expired` (computed, APP-07), `notaccepted` (block), `refused` (refused at once by the guild with the reason `dup`, `wait`, `never` or `closed`). The reason `y` also says `joined` (joined the guild) and `closed` (profile off).
- **The applicant's copies** live in `AzerothAccordPersonalDB.applications` = `{ secret, list = { [id] = record } }`, for the whole account, never in a backup, an export or a message: the record additionally has the guild id (`Discovery.GuildId`), the name and faction of the guild, the character, the names of the members asked (`via`, at most 3, Q225) and of the officers who answered (`ct`, at most 3), `q` (a member holds it for an officer), `wd` (withdrawal to deliver) and `unseen` (the notice not yet seen). A closed record stays 30 days; a refusal and an expiry stay **for ever without the message** (APP-04); at most 100 records.
- **The token** `ac` is a hash of the account's secret (16 hexadecimal digits made once, never sent) and of the guild id: a guild sees that two applications come from the same account, two guilds cannot compare their tokens (Q227).

### 15.3 Delivery (`GAPPLY`)

A new type of [SPEC-02 §2](SPEC-02-network-protocol.md#2-format), `WHISPER` only, carried by Guild Finder's `Net/Delivery.lua`:

| `k` | From → to | Fields |
|---|---|---|
| `a` | the applicant → a member of the guild | `id` (8 hexadecimal digits), `g` (guild name), the fields of §15.2 |
| `p` | the applicant → a member | `id`, `g`: the news of an application received |
| `w` | the applicant → a member | `id`, `g`: the withdrawal |
| `r` | a member → an online officer (inside the guild, `officerOnly`) | `id`, `who` (the sender given by the server), `x` (`a`, `p` or `w`), `a` (the fields) |
| `rk` | the officer → the member | `id`, `x`: it took it |
| `s` | an officer or a member → the applicant | `id`, `s` (status), `y` (reason), `u` (until when, for `wait`), `o = 1` from an officer, `q = 1` from a member who holds it |

- **Who it goes to.** The seeker does not know the officers (no catalogue, no name in the profile: DIS-01, DIS-06). The application goes **to the discovered member** (the players asked with `GPROF` in this session, `Discovery:AskedFor`, or the one indicated by M22.2), then, after the first answer, to the **officers who answered**. The member's client, if it is an officer, handles it at once; otherwise it passes it to an **online officer** of its roster (`r`) and waits for `rk` for 10 s, then the next one; with nobody it **holds** it (`GuildKey:Data().appRelay`, at most 20, for 30 days; when full the oldest leaves: the applicant's client asks for it again after 3 hours, review APP-05) and answers `s = sent, q = 1`. It passes them to the **first officer it hears** (any message from an officer, at most once every 10 s) or finds online every 5 minutes, even after the online officer has not answered in 10 s (review APP-06). An application or a withdrawal held by a member is asked for again after 3 hours, not at once (review APP-04). The officer answers the applicant **directly** (`o = 1`) and becomes their contact (Q225).
- **A new contact** (review M-12, #454). A `sent` application whose members do not come back online does not stay without an exit: when the applicant **rediscovers the same guild** from another member (a `data` or `none` answer to `GPROF` with that guild name), that member becomes the **first contact** of every open application of the account to that guild (`via`, at most 3, the newest first: `Applications:AddContact`); the next delivery tries them first. In *My applications* **Send again** (*Send again through this member*, icon `refresh`) on a `sent` application, when in this session a member of that guild was reached (`Discovery:AskedFor`, the most recent), **sends it again at once** through them (`Applications:SendAgain`, event `APPLICATION_RESEND`: the work forgets the wait for the in-flight target, the 3 hours of a held application and that member's delay). It is **the same application**: the same id, the same `at` (the same 30-day expiry), the same token; it is not a new record, it does not count for APP-02 or APP-06, and the withdrawal, the 7 days, the "never again" and the blocks do not change. At most once a minute per application (`soon`). No new message: an officer who already has it answers its status (`AppInbox:Receive` by id), a member of any version holds or passes it as before (the held item is keyed by the id), so no duplicates in the officers' table. A `received` application is already with an officer: no button.
- **The applicant** (the jobs of `Applications:Outbox`): `a` for a `sent` application, `p` for a `received` one at most once an hour, `w` for an unconfirmed withdrawal. One target at a time, 30 s wait for the answer; a silent target waits 60 s, then double at every silence up to **2 hours** ("delivered again hours later"); an application held by a member asks again after 3 hours. At most 6 whispers a minute. The messages leave **without a guild key** (`Transport` `guildless`, like `GPROF`) and the filter of the "not found" lines and the wait for an unreachable name of [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-whisper-recipients) apply. `Transport:SaveQueue` never keeps a `GAPPLY`: at login the jobs restart from the records.
- **Whoever receives** `a`/`p`/`w` (anyone, even outside the roster: ADR 0038): only with `applications` on, in a guild, outside demo, for the **name of their own guild**, from someone not in the roster; at most **6 messages per sender every 10 minutes** and **60 an hour** in all, then silence; `Transport`'s quarantine applies as always. An officer takes `r` only from a member of their roster and answers the same status for the same application at most once every 5 s.
- **The applicant accepts** `s` only for an id of theirs, from a target they whispered or from an officer (`o`): only the guild knows the id.
- **Profile off.** A member or an officer whose copy of the profile says "not published" (or `apps = false`) answers `refused`, `closed`; a client **without** a copy of the profile does not refuse (Q228).

### 15.4 The officers' copies and the blocked

Two officer-tool data sets in `Data/AppInbox.lua` (from Guild Finder's `Data/Inbox.lua` and `Data/Decisions.lua`):

- **`gapp`**: one record per application, id = the application's id, `{ who, ac, c, lv, ro, il, lg, dy, t0, t1, m, at, st, su, y }` with `st` in `received`, `accepted`, `declined`, `withdrawn`, `notaccepted`; an application open beyond the 30 days counts as expired without a write. A closed record **is not reopened** and does not change state (`transition` "locked"): the first decision wins on every client. It keeps the refusals **for ever** (except `closed`); the open or expired applications up to 60 days after the expiry (Q260: the applicant's copy still says "never again"); the others 60 days after the last change. An application with a date already expired or in the future is rejected (`time`). At most **200 open** per guild (beyond: `refused`, `closed`).
- **`gblock`**: id = `b:<name>` (lowercase, the space as a hyphen, without the player's realm), `{ who, ac }`; the author and the time of the record say **who blocked and when**. *Unblock* replaces it with `{ del = true }`. No expiry.
- **Blocking** (`AppInbox:Block`, GM and officers only) closes as `notaccepted` (internal reason `blocked`) every open application of that character or of that token and notifies the applicant; another officer who receives the block or an application of a blocked player does the same with the copies they have (`CloseBlocked`), after a random wait of 20-90 seconds, so that the copies already closed by whoever blocked arrive first and the applicant does not receive a whisper from every officer (review APP-07). The applicant receives only `notaccepted`, **never** the reason (decision 8): their copy becomes `notaccepted` with the notice not seen (`unseen`) and a chat line *Your application to <guild> was not accepted.*; M22.2 shows it in Accord's menu.
- **The decisions** (`AppInbox:Decide`, `declined` or `accepted`) and the withdrawal (`AppInbox:Withdraw`) write the record; a decision taken by an officer leaves at once towards the applicant (if online), otherwise at their next request for news.

### 15.5 Life cycle and closing cases

```
sent ──(an officer records it)──> received ──> accepted | declined
  │                                   │
  ├──> withdrawn (the applicant)  <───┤
  ├──> expired (30 days, computed) <──┤
  ├──> notaccepted (block)        <───┘
  └──> refused (dup | wait | never | closed)
```

- **The applicant joins the guild** → `accepted`, `joined`: on their side at `GUILD_CHANGED` towards the application's guild; on the officers' side when the roster shows it (`AppInbox:Sweep`). Their open applications to the **other** guilds become `withdrawn`, `joined` (Q260): no wait and no "never again"; the withdrawal leaves the first time they are without a guild again, before a new application to that guild.
- **The final answers** (refusal, acceptance, not accepted, `refused` for `dup`, `wait`, `never`) are valid only from whoever answers as an officer (`o`); a member can only answer `sent`, `received` or `refused`, `closed` (Q260).
- **The profile is turned off** → the open applications become `declined`, `closed`, written by the client of the officer who turned it off; they do not count for APP-04.
- **The withdrawal** → `withdrawn` at once for the applicant (with the withdrawal to deliver `wd`); the officers' copy follows at delivery. If meanwhile the officers had already decided (refusal, acceptance, block), their decision wins.

### 15.6 Synchronisation and traffic

- **Among the officers** (from Guild Finder's `Net/InboxSync.lua`, redone with Accord's synchronisation): `gapp` and `gblock` are officer tools with a **summary of their own**, `ap`, in the `ap` field of `OHELLO` (only with the switch on), never in `m` or `sc`: they travel on `OFFICER` or by whisper to an officer, only after the officer channel is proven (OFF-07–OFF-09), grouped by a hash of the id (8 groups) and the `gblock` group. An officer who arrives receives them from the designated one after the comparison of `ap`. A member never receives them; a degraded officer deletes them (Q209).
- **M22.1 measure** (`Tests/test_applications.lua`): a `gapp` record with 300 accented characters and all the fields weighs **810 B** estimated (limit 1536 B). In the simulator (two officers, a member, an applicant; an hour with an application, the news, a withdrawal) the applicant sends **288 B in 4 messages** and the most loaded client 24 B/min, all the guild's traffic included: well under the 2 KB/min limit.
- No periodic message outside the guild without an open application.

### 15.7 Done in M22.1 and to verify

- **Done** (switch off): `Data/Applications.lua` (rules, the applicant's copies, `Apply`, `Withdraw`, `CanApply`, the token, the `joined` case), `Data/AppInbox.lua` (the `gapp` and `gblock` data sets, `Receive`, `Decide`, `Withdraw`, `Block`, `Unblock`, `Sweep`, `CloseBlocked`), `Net/AppDelivery.lua` (the `GAPPLY` message, the applicant's jobs, the member who holds and passes, the answers), the `app` class of `Net/Sync.lua`, `/accord debug` (*Applications* section: only counts, never a name or an id), the chat lines in English and Italian. Tests: `Tests/test_applications.lua`.
- **To verify in the game** (M22.4 list): an addon whisper between someone without a guild and a member, and an officer's direct answer; the `OFFICER` channel for `gapp` and `gblock`; the sender's name with and without realm or surname (the block by name, Q229); the member who holds an application and passes it to the first officer who comes in.

### 15.8 The applicant's side (M22.2)

**Ask now and confirmation** (#481, review M-23, 2026-12-03). When *Apply* is off only because no member has been asked in the session, below it there is *Ask now*: it asks the targeted player with the same request as §6 (same limits, no new traffic; the members' names are not saved, Q147, so the player chooses), unless the game gives them in another guild; it shows the wait, then *Apply* on or a short sentence, and the page stays on the guild. *Cancel* and Esc with a message written ask for confirmation first (*Keep writing* or *Discard*); Esc on the confirmation keeps the message.

- **Apply** is in the *Discover* page, in the space that the M20.7 guild page keeps below the tags (`page.applySlot` of `UI/GuildPage.lua`): the main glossy pill and a line below (`UI/ApplyForm.lua`; the page hooks it with a call, `ApplyForm.Hook`, and tells it the guild before every drawing; the space takes the height of the area). The button is on when `Applications:CanApply` allows it **and** in this session a member of that guild was asked (Q225: the application goes through them); otherwise it is off and the line says why, with the same words in the tooltip: *You applied on <day>: <status>* (the button says *Applied*), *You withdrew your application: you can apply again on <day>* for the 7 days after a withdrawal, *You cannot apply to this guild again* after a refusal or an expiry, the cap of 5 open applications, the demo, read-only data, *Discover this guild again from one of its members to apply*. After a *not accepted* the button stays on (a block is not a refusal, APP-08) and the line says *Your last application to this guild was not accepted*. Without `applications` on or in a guild it is not seen.
- **The form** is a window in two steps. (1) The message (mandatory, 300 characters and 6 lines, with the counter), the roles of the character's class as chips (a class with a single role has already chosen it) and a language from a menu (*Not said* by default), both optional; the line of details that the character adds by itself (name, class, level, item level: never written by hand, Q224); the note *You can apply to a guild only once…* with the week after a withdrawal and the "never again" after a refusal or an expiry. *Next* rejects an empty message with *Write a message: it is required.* (2) The confirmation: who it goes to, what leaves (the details and the cleaned message), the same note; *Back* returns to the form with the text, *Send application* calls `Applications:Apply`. A refusal returns to the form with the reason; Esc or *Cancel* send nothing. The days and time windows of play are not asked for (Q233).
- **My applications** is the third page of *Guilds* (`UI/MyApplications.lua`, icon `assignment`): one row per application of the account (guild, character, day sent, status with the icon and the word, what comes next: *Expires on … · days left: N* (§15.8, #507), *You can apply again on …*, *You cannot apply to this guild again*), the newest on top, sortable columns. **Send again** on a `sent` application sends it again, without confirmation, through the last member of that guild reached in this session (§15.3, review M-12); the tooltip says who and that the expiry does not change. **Withdraw** on an open application asks for confirmation: *Your application to <guild> will be withdrawn. You can apply to this guild again only from <day>.* The message is in the row's tooltip.
- **The expiry and who holds it** (review I-12, #507). Only things shown: no rule and no message changes. An open application shows the **days left** (a day begun counts; `Applications.Left`); in the **last 7 days** (`Applications.WARN`) the row has the `warning` icon and the `warn` colour, and the tooltip says what the expiry means: `received` → never again (APP-04); `sent` → counts as not delivered, one can apply again. A `sent` that a member says it holds (`q`) reads **Held by a member since <date>**: `qs` is the moment when the applicant's client first learned it (the member answers as soon as it holds it; the protocol carries no dates), it stays even after *Send again* and does not move. Without `qs` (even a record held from before #507) the word stays *On its way*: nothing is guessed. No datum says whether an officer has read the application, so it is not said. The dates are from `Core/Dates.lua`.
- **The notices** (`unseen` of M22.1, Q229): a reply not yet seen puts the number on the page and on the *Guilds* destination of the bar (Accord's "menu": the notification centre belongs to the guild, Q132) and the word *New* in the row; opening the page marks them seen. The blocked player reads only **Not accepted** (cross icon, error colour), never the reason, and the chat line of M22.1.
- **Accessibility review** (decision 4): (1) **keyboard**: the game has no tab order for our frames; the message takes the focus on a click on the field, Esc leaves it and closes the window, the buttons are the usual ones; (2) **never colour alone**: every status has the icon and the word, every reason for a button that is off is written below the button, not only in the tooltip; (3) **contrast**: only the theme tokens (`text-1/2/3`, `ok`, `warn`, `err`, `accent-text`), already tried in the three themes and changed by the colour modes; the Normal mode does not change; (4) **font size**: the texts wrap and the window holds the 300 characters at the 1.15 scale; (5) **small screens**: the flexible columns shrink, *Withdraw* stays in its column; (6) **empty states**: *No applications yet. Open a guild on Discover and press Apply.*; no guild shown: the Apply area is not there.
- **To verify in the game** (M22.4 list): the multi-line field with the focus and Esc, the chips and the language menu in the window, the window at the scales 0.64 and 1.15, the withdrawal date and the number on the bar.

### 15.9 The officers' table (M22.3)

- **Where**: the *Applications* page of the **Officers** destination (`UI/AppDesk.lua`, with the windowless model `UI/AppDeskModel.lua`), only with the `applications` switch and only for the GM and the officers (`AppDesk.CanSee`). A member does not see it and their client rejects the `gapp` and `gblock` data sets (APP-11).
- **The rows**: one per application: player (with the *Blocked* mark if blocked), class, level, roles, message (one line in the cell, whole in the tooltip with the language and the item level if present), date and status (icon and word, never colour alone: *Waiting for an answer*, *Accepted*, *Declined*, *Withdrawn*, *Expired*, *Blocked*). The columns sort (by date by default, the newest on top); the panel's search reads the name and the message. **Filters** by status as chips with the number: *Open*, *Accepted*, *Declined*, *Withdrawn, expired*, *All*, *Archived*, and the *Blocked players* list.
- **The guild's blacklist** (M33.3, [SPEC-31 GBL-20](SPEC-31-shared-blacklist.md#5-moderation-q317-q323); switch `guildblacklist`, off until M33.4): an applicant whose whole name is on it has the icon `block` after the name and up to three notes in the row's tooltip. It changes nothing else: who is on it can apply, and *Blocked players* stays another list.
- **The buttons** (icons with the tooltip that says the word, `docs/specs/ui-icons.md`): **Whisper player** (`chat`), **Invite to guild** (`group_add`), **Reply** (`forum`), **Decline application** (`close`), **Archive** / **Unarchive** (`inventory_2`), **Block player** (`block`). Every button acts **only on the officer's click** (ADR 0023: Accord never acts by itself on the roster): the model calls them with `click = true` from the button and without it answers `click` and does nothing.
  - *Whisper player* opens the chat on a whisper to the player (`Reach.Whisper`, then `Compat.Chat.OpenWhisper`): the officer writes and sends, the addon never whispers.
  - *Invite to guild* uses the game's invitation (`Reach.GuildInvite`, then `Compat.Guild.Invite`: `C_GuildInfo.Invite`, then `GuildInvite`, a protected function that leaves only from a click [verify in the game]) if the rank can invite (`CanGuildInvite`). If the game refuses the call (`Compat.Protected`, issue #455) the table does not say *invited*: a chat line says that nothing left and to retry with a click or with `/ginvite`. It decides nothing: the application closes as *accepted* when the player appears in the roster (`AppInbox:Sweep`).
  - *Reply* opens a window with the ready text (English and Italian, `{guild}` becomes the guild's name): the officer changes it, and *Whisper* puts it in the chat as a whisper to send; the changed text stays for the account (`account.settings.appReply`, at most 200 characters, *Default text* goes back to the default). Q236.
  - *Decline application* asks for confirmation (*never again*, APP-04) and then writes `declined`; the first decision wins (SPEC §15.4).
  - *Archive* removes from the table an application that is no longer open, **only on this computer** (`GuildKey:Data().appArchive`, Q234); *Unarchive* brings it back. The record does not change.
  - *Block player* asks for confirmation: the player's applications no longer reach the guild, the open ones close, they are told only that they were not accepted and still see the public profile (decisions 6, 8, 9); the other officers receive the block. The **Blocked players** list says who blocked whom and when (author and time of the `gblock` record) and every row has **Unblock** (decision 10). Only the GM and the officers write Block and Unblock (APP-11).
- **The notice** (Q235): a notification-centre notice, module `apps`, type `new`, level *normal*, with the toast on by default (`account.settings.notify.apps`) and a *A player applies to my guild* switch; the text says player, class and level and the click opens the page. Every officer client sends it **once per application** when the `gapp` record arrives (to the officer who receives it and, through `OFFICER`, to the others online); the key is the id, so the same application does not make two. The notification centre keeps its limits (groups after login, does not show in combat).
- **Accessibility review** (decision 4): (1) **keyboard**: the game has no tab order for our frames; the reply window takes the focus on a click on the field, Esc closes it, the buttons are the usual ones; (2) **never colour alone**: every status has icon and word, a blocked player has the word *Blocked*, every icon button has the tooltip with its word and its effect, and an error is said in chat with the word (`APPDESK_WHY_*`); (3) **contrast**: only the theme tokens (`text-1/2/3`, `ok`, `err`), changed by the colour modes; the Normal mode does not change; (4) **font size**: the texts wrap and the whole message is in the tooltip; (5) **small screens**: the flexible columns shrink, the six buttons have a fixed column of 188 points; (6) **empty states** written for every filter (*No application waits for an answer.*, *You blocked nobody.*); (7) **actions that cannot be undone** (Decline, Block) ask first and say what follows.
- **The officers' icon and the quick list** (#529, §9.4): the guild's crest in miniature (`Emblem.Create` with the metal frame and the gloss of the guild page, shrunk to 34 points on a `surface-2` disc of 44): the crest of the **published** profile, or the custom logo when it is saved and the viewer shows logos (§3.8); without a published crest the neutral shield with the initial. The badge counts the open applications (`AppDesk.OpenCount`). Left click: opens or closes Accord; right click: the **quick list** with the last 5 open applications (the newest on top: player, *class, level · date*), each with **Invite to guild** (`group_add`, the same `AppDesk:Invite` of the table, so `Reach.GuildInvite`; a refusal is said in chat with the words of `AppDeskView.WhyText`) and **Decline application** (`close`, the same confirmation window of the table, `AppDeskView:AskDecline`: nothing is declined before the confirmation); below *and N more*, **Open all applications** (Officers > Applications) and **Open Accord**. Esc closes it. All only on the officer's click (ADR 0023).
- **The Action Center** (#529): the `apps` provider (`AppDesk.ActionRows`, GM and officers only, `applications` switch) has **one row** while there are open applications, *Guild applications waiting for an answer: N*, urgency *to do*, with the time of the oldest; the click opens the *Applications* page. It resolves nothing: the row goes away when there are no more. The minimap tooltip has the line *Applications waiting for an answer: N*.
- **To verify in the game** (M22.4 list): `C_GuildInfo.Invite` from a click (whether the function is protected and whether the name with realm or with Forever's surname works), the reply text field with the focus and Esc, the six buttons at the scales 0.64 and 1.15, the toast with the officer online and with the one who comes in later.

### 15.10 The switch turned on (M22.4)

- The `applications` switch of `Core/Features.lua` is **on** since `v0.22.0` and always requires `discovery`. A member who does not use the feature sees nothing new: the `gapp` and `gblock` data sets belong to the officers only (APP-11) and the simulator's traffic (`Tests/test_sync_sim.lua`) does not change.
- **Once** (issue #375, Q237): the save schema goes to 6 and the migration sets `account.settings.railLabels` to false for everyone, without exceptions.
- **To verify in the game**: the list [docs/checklists/M22.md](../checklists/M22.md), with the whispers between someone without a guild and a member, the `OFFICER` channel, the game's invitation.

## 16. The realm guild catalogue (M24)

Specification of M24 ([roadmap](../roadmap/M24-realm-guild-catalogue.md)), written in M24.1 (issue #530) and **redone the same day with the owner's answers** (2026-12-04, Q270–Q278). The owner decided to do it **before `v1.0.0`**. The guilds that **choose** it enter the list of players without a guild on their own **by proximity**: when a player without a guild with Accord **meets** a member of that guild (target, mouseover, group), their client asks that member for the public profile on its own, from client to client, with the `GPROF` of §6. No channel, no announcement, no periodic message. The decision is in [ADR 0044](../adr/0044-realm-guild-catalogue-by-proximity-no-channel.md), which replaces [ADR 0043](../adr/0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md) (the hidden channel of the first version of this section).

**The owner's decisions of 2026-12-04** (answers to Q270–Q277):

1. **Before `v1.0.0`**, as M24.
2. **The officers choose it**: one switch, off by default, saved in a new `gcat` data set (Q270).
3. **Nobody announces** (Q271) and **no channel** (Q272, Q276 are no longer needed).
4. **By proximity, from client to client** (Q273): someone without a guild meets a member with Accord of a guild that is **not in their list** and asks for it; if the guild is already in the list, they update it **at most once a day**, then that guild sleeps for 24 hours. **Meeting** means that the game gives a unit: target, mouseover, group or raid (not the nameplates).
5. **No limit** on the number of guilds and no expiry; **only the faction** (Q273).
6. One applies only from the **whole profile** (Q274): here every copy is already whole.
7. *Discovered guilds* becomes **Find a guild**, with the *All · Discovered · Catalogue* filter (Q275).
8. **The details** (Q278, same day): at least 5 s between two automatic requests, one at a time, outside the limits of the right click; an automatic answer is kept only with `c = 1`; the logo only when the page is opened (later changed: Q279, the *Load full profile* button); no toast for a new guild; a guild that was removed does not come back by itself.

**Switch.** All of M24 sits behind the `catalog` switch of `Core/Features.lua`, which **requires** `discovery` (`Features.REQUIRES`) and stayed **off until M24.7** (it is now on, §16.18). Off: no automatic request leaves, none is accepted, the `gcat` data set is neither written nor synchronised, and *Discovered guilds* is the one of §9.3.

**Exit criterion** (M24.7, in the game): an officer turns on *List in the realm catalogue*. A character without a guild of the same faction moves the mouse over a member with Accord of that guild, without a right click: within a few seconds the guild is in *Find a guild* under *Catalogue*, confirmed. The same character moving the mouse over another member of the same guild in the following 24 hours sends nothing. A guild that has not turned the switch on never enters by itself.

### 16.1 Principles

| # | Rule | What it means here |
|---|---|---|
| CAT-01 | **Only whoever chooses** | A member answers an automatic request only if their guild has turned the switch on (§16.2) and has the profile published (DIS-04). The right-click *Discover guild* (§8) stays for every guild, as before. |
| CAT-02 | **Only the public profile** | The answer is the same `data` of §6.1: only the parts that are on, from a closed list (DIS-01). Never a member name. |
| CAT-03 | **No channel, no announcement** | Everything goes by whisper between two clients, like §6 (DIS-02, DIS-03); without meetings nothing leaves. |
| CAT-04 | **Only with a unit** | An automatic request leaves only from a unit that the game gives (target, mouseover, group, raid), so the guild name is always confirmed by the game (§6.4): no *unconfirmed* copy. |
| CAT-05 | **Once a day per guild** | A guild already in the list is updated at most once every 24 hours; a guild asked without an answer sleeps 24 hours too (§16.4). |
| CAT-06 | **No limit, only the faction** | The list has no maximum number and no expiry; only the guilds of one's own faction enter (Q273). |
| CAT-07 | **What is found stays here** | Like DIS-08: in the personal file, never sent, never in the backup. |

### 16.2 The officers' switch

- **Where**: in the *Publish* page of the public profile (§4), below the part switches: **List in the realm catalogue** (*Mostra nel catalogo del reame*), **off** by default; it can be turned on only with the profile published. The tooltip says what it means: *Players without a guild who meet one of your members with Accord (target, mouse over, group) receive your public profile on their own, without asking.*
- **Where it is saved** (Q270, decided): a new **`gcat`** data set, one record `catalog` = `{ on = true | false, since = day }` (`since`: the first turning on, for *Listed since* if needed), written and passed only by the GM and the officers (NET-12, `authorAny`, like `gprofile`), at most **10 revisions per author per hour**, ≤ 128 B. An **entry type of its own** in `Sync.OWN` (`kind = "gcat"`, field `gc`, `gcb` in the `BHELLO`, prefix `}`, 1 block, `sparse`: a guild that does not turn it on pays nothing); never `"extra"`.
- **Why not a field of `gprofile`**: a client up to 0.23 rejects a `gprofile` record with a field it does not know (Q230) and would lose the whole profile; a new record in `guildcfg` it would reject with `owner` and would count the rejections for the quarantine (`Sync.REFUSED_LIMIT`). A data set that the old client does not know is ignored (§5).
- **Turning it off** is enough: the members stop answering automatic requests as soon as they receive the record. The copies already held by those without a guild stay until they remove them (CAT-06); at the next update the `none` answer or the silence does not delete them.

### 16.3 What travels

The **same answer** as the right click: `data`, `same` or `none` of §6.1, with the parts that are on and the statistics, raids and numbers if their parts are on. There is no separate summary (Q277 is no longer needed): whoever finds a guild has the whole page at once, and *Apply* works as from *Discover* (Q274).

- **The automatic request** is a `GPROF` `ask` with one more field: `a = 1` (automatic).
- **The answer to an automatic request** carries `c = 1` (the guild is in the catalogue); an updated client sends it only with `gcat.on` (§16.5).
- **Old clients**: a member with Accord up to 0.23 does not know `a` and answers as to a right click, even if their guild has not chosen the catalogue. To respect the officers' choice, **whoever asks keeps an automatic answer only if it carries `c = 1`**; the others are discarded and the guild sleeps 24 hours (Q278, decided). It costs a discarded answer until the members update.
- **The logo** (§6.7) is not asked for by itself, so passing through a city does not download 11 KB logos. A guild that arrived by itself (`cat`) **does not show the logo in the list**, and the logo is asked for only when the viewer presses **Load full profile** on its page, never when it is opened (Q279, decided by the owner on 2026-12-04; it replaces point 3 of Q278, *when the page is opened*: at that time there was no one to ask, §16.16).

### 16.4 When an automatic request leaves

On the client of **someone without a guild**, with `discovery` and `catalog` on, outside demo mode (`Net/Discovery.lua`, `Discovery:Auto(unit)`):

1. **The events**: `PLAYER_TARGET_CHANGED` (`target`), `UPDATE_MOUSEOVER_UNIT` (`mouseover`), `GROUP_ROSTER_UPDATE` (every `party1..4` and `raid1..40`). Never the nameplates (decision 4).
2. **The unit is valid** if it is another player (`UnitIsPlayer`, never oneself), of **one's own faction** (`UnitFactionGroup`), and the game gives a guild (`GetGuildInfo(unit)`).
3. **The guild**: with the id of `Discovery.GuildId` (realm, faction, guild name):
   - **not in the list** → it is asked for;
   - **in the list**, updated more than **24 hours** ago and not asked for in the last 24 hours → it is asked for **once** (`h` = the held fingerprint: the answer is `same` if it has not changed);
   - otherwise nothing: the guild **sleeps** until 24 hours after the last automatic request, with or without an answer (CAT-05).
4. **One request at a time**: while an automatic request is waiting (15 s, §6.3), no other leaves; between two automatic requests at least **5 s** (Q278, decided: in a capital the mouseover touches dozens of guilds a minute, and so there are at most 12 whispers a minute of about 40 B). A guild skipped for this reason is asked for at the next meeting; a meeting that **still lasts** (target, mouseover, group member) counts: when an automatic request ends (answer or 15 s), the client looks again at those units, without keeping a queue of names.
5. **Without an answer** within 15 s: no message to the player (it was automatic); the guild sleeps 24 hours. The automatic request does **not** count in the limits of the manual requests (`ASK_LIMIT`, `ASK_EVERY` of §6.3): the right click always works.
6. **Never** in combat, during boss silence, inside an instance with the pause on (Q265), or with the character in a guild; nor while the client is blocking messages, with the send-queue rule (`Transport.Blocked`: lockdown, an active restriction, or a refused send in the last 60 s; the "limited messages" warning alone, which WoW Forever keeps always on, does not block) (the request would expire in the queue and the guild would sleep without having been asked) and in the first **30 s after login** (`IsInGuild` can arrive late, as in [SPEC-02 §5](SPEC-02-network-protocol.md)).

The **sleep** of every guild (`asked` = the time of the last automatic request) is kept in the personal file, so it also holds after a `/reload` or another login; it is kept **per guild**, never the name of the player asked.

### 16.5 Who answers

- The **player asked**, with the rules of §6.2, answers an `ask` with `a = 1` **only** if their guild has `gcat.on` and the profile published; otherwise **silently** (a guild that has not chosen does not even say that it uses Accord). To an `ask` without `a` they answer as today.
- **Their limits do not change** (§6.3): one answer per sender every 10 minutes, 20 `data` and 40 answers an hour; the automatic requests count with the others. They protect whoever answers, not whoever searches, so they stay even with "no limit" (decision 5): an answer skipped because of the limit only makes that guild sleep 24 hours for the asker.

### 16.6 Find a guild

- *Discovered guilds* (§9.3) becomes **Find a guild** (*Trova una gilda*, Q275): a single list, one row per guild, with a segmented control **All · Discovered · Catalogue** (default *All*) and the same filters. *Discovered* are the guilds asked for with the right click; *Catalogue* those that arrived by themselves (§16.3, `c = 1`). A guild also asked for by hand stays *Catalogue* as long as its guild is in the catalogue.
- **The rows** like §9.3, with the `campaign` icon and the word *Catalogue* for the guilds that arrived by themselves; never the name of the player asked. A guild that arrived by itself shows the crest, not the logo (Q279).
- **Load full profile** (Q279), on the page of a guild that arrived by itself whose answer named a logo that is not held (with logos on), is **the only way** to the logo of a catalogue guild: neither the right click nor an answer brings it. On click, if a member answered less than 60 s ago only the logo is asked for (§6.7); otherwise a **manual** request of §6 leaves, with its limits, to the targeted player if they belong to that guild, or to a member who answered in this session, and the logo follows. The member's name is only in memory. If nobody can be asked, the button is off and the tooltip says to right-click a member (*Discover guild*).
- **No limit** (CAT-06): `Discovered.MAX` (100) no longer applies; the table scrolls and sorts as today. A guild not updated for 30 days still has its age in the warning colour (§9.3); *Remove* removes it, and a removed guild **does not come back by itself** (`hidden`, in the personal file) until the viewer asks for it with the right click.
- **The right click after an automatic answer** (Q280, decided by the owner, 2026-12-04): for 10 minutes the member does not answer again, so the panel shows the copy that has just arrived, not *No answer* (§16.16).
- **Notice**: a new guild that arrived by itself does not make a toast (it would be noise in a city); the page's status line says *N new guilds since you last looked* (Q278, decided).
- **Empty states**: *No guild yet. Guilds that list themselves appear here when you meet one of their members (target, mouse over or group); right-click a player and choose Discover guild for any other guild.*
- **Accessibility**: the rules of §11; *Catalogue* has the icon, the word and the tooltip, never colour alone.

### 16.7 Trust and spam

- **Always confirmed**: the request leaves only from a unit, so the guild name of the answer is compared with `GetGuildInfo(unit)` as in §6.4, and an answer from another guild is discarded. What §6.4 already says remains: the seeker cannot prove that the profile was written by an officer.
- **Fake guilds**: impossible without a game unit in that guild; a modified client can only lie about the profile of its own guild, as today (ADR 0035).
- **Spam**: whoever asks sends at most one automatic request every 5 s and one per guild per day; whoever answers has the limits of §6.3 and `Transport`'s quarantine for those who flood.

### 16.8 Privacy

- **Someone without a guild** lets the member they meet know, once a day per guild, that they have Accord and no guild: the answerer's client does not show it and does not save it (it counts only in `/accord debug`), as for the right click (§6.5). *What I share* (the *Guild catalogue* row, only without a guild) says so. No player switch (ADR 0031).
- **The guild in the catalogue** sends its public profile to whoever meets it without their asking with a click: it is what the officers choose (CAT-01), and the switch's tooltip says so.
- **No member name** leaves, no channel shows who plays, nothing is sent to third parties.

### 16.9 Traffic

- **Someone without a guild**: at most one automatic request every 5 s (about 60 B) and one per guild per day; a `data` answer for a new guild, `same` (about 50 B) for one already held and unchanged. A `data` answer is about 650 B for a rich profile without statistics, and reaches 3.3 KB with the descriptions at their maximum and the numbers of a large guild (§6.7, Q247). In a capital with 200 guilds of the faction, the first day at most 200 answers (from about 130 to 650 KB in all, spread over the minutes in which they are met), then only the changed ones.
- **Whoever answers**: the limits of §6.3, so at most 20 `data` an hour (about 50–65 KB/hour in the worst case), as today (§10).
- **The guild**: only the `gcat` record (≤ 128 B) at every change; the budget of [SPEC-09 §7](SPEC-09-quality-release.md#7-shared-traffic-budget-m10) does not change.
- No periodic message: without meetings M24 adds no traffic.

**M24.4 measure** (`Tests/test_catalog_auto.lua`, simulator): a character without a guild and 200 members of 200 guilds, all in the catalogue, met one every 6 s (1230 s). Bytes on the wire, with the prefix; profile with all the parts on and a description of about 330 characters, without statistics (guilds of one member).

| | The seeker sends | The seeker receives (all the answers) | Each member sends |
|---|---|---|---|
| First day (`data`) | 200 whispers, 12 000 B (60 B per guild) | 129 592 B (about 6.3 KB/min) | 3 whispers, 647–651 B |
| The next day (`same`) | 200 whispers, 14 400 B (72 B per guild, with `h`) | 9 600 B | 1 whisper, 48 B |

### 16.10 Guild Finder: what is taken

Nothing of the channel (`Net/Channel.lua`), of the catalogue (`Data/Catalog.lua`) or of its synchronisation (`Net/Sync.lua`): they stay out as in §12.2. The list and the filters already come from Guild Finder (§12.1). The name of the *Find a guild* page is Guild Finder's.

### 16.11 What changes in the code

| File | What | Step |
|---|---|---|
| `Core/Features.lua` | the `catalog` switch, `REQUIRES = { "discovery" }`, off until M24.7 | M24.2 |
| `Data/GuildCatalog.lua` (new) | the `gcat` data set (record, authority, limits); `GuildCatalog:Listed()` for whoever answers | M24.2 |
| `Net/Store.lua`, `Net/Sync.lua` | the definition of `gcat` and its entry type in `Sync.OWN` | M24.2 |
| `Data/Discovered.lua` | without `MAX`; the fields `cat` (arrived by itself), `asked` (sleep), `hidden` (removed) | M24.2 |
| `Net/Discovery.lua` | `Discovery:Auto(unit)` with the rules of §16.4 (events, sleep, one at a time, 5 s); `a` in the `ask` and `c` in the answer; whoever answers follows §16.5 | M24.3, M24.4 |
| `UI/DiscoveredGuilds.lua` and its model, `UI/Discover.lua` | *Find a guild*: the segment, *Catalogue*, the new-guilds line, *Remove* that hides, the empty states; *Load full profile* for the logo | M24.5 |
| `UI/ProfileEditor.lua`, `UI/ProfileEditorModel.lua` | the switch of §16.2 in the *Publish* page | M24.6 |
| *What I share*, `Locale/*.lua`, `docs/specs/ui-icons.md` | the *Guild catalogue* row; the new texts in the nine languages; `campaign` for *Catalogue* | M24.5, M24.6 |
| `/accord debug`, *Discovery* section | automatic requests sent, skipped (sleep, one at a time, combat), answers, silences; never a name or a guild | M24.3, M24.4 |

**SavedVariables**: in `AzerothAccordPersonalDB.discovered[id]` the new fields `cat`, `asked`, `hidden` (the old entries stay valid); in the guild's file the `gcat` data set. No new player setting; the save schema does not change.

### 16.12 To verify in the game

| What | Why | Step |
|---|---|---|
| `UPDATE_MOUSEOVER_UNIT` and `GetGuildInfo("mouseover")` for a player of another guild, and the name with Forever's surname in `UnitFullName` | §16.4; tried only with the fake client | M24.3, M24.7 |
| Many short addon whispers to different players in a capital (one every 5 s) without "not found" lines or server limits | §16.4, [SPEC-02 §1.1](SPEC-02-network-protocol.md#11-whisper-recipients) | M24.7 |
| The answer of a member with version 0.23 to an automatic request (discarded because it has no `c`) | §16.3, Q278 | M24.7 |

### 16.13 Done in M24.2

The `catalog` switch (off, requires `discovery`), the `gcat` data set and the new fields of the list. There is nothing to see yet nor a new request.

- **`gcat`** (`Data/GuildCatalog.lua`, `ns.GuildCatalog`): record `catalog` = `{ on, since }`, `since` as the realm day `YYYYMMDD` (mandatory with `on = true`, kept when turning off), closed list of fields, at most 128 B estimated (120 B with a long GUID) and 10 revisions of an author per hour, counted also by whoever receives. `GuildCatalog:Set(on)` writes (GM and officers only; it turns on only with the published profile; turning off what was never on writes nothing): the M24.6 switch will use it. `GuildCatalog:Listed()` is true with the switch on **and** the profile published: whoever answers will use it (M24.4). Bus `GCATALOG_CHANGED`.
- **Synchronisation**: entry type `gcat` in `Sync.OWN` (key `"}" .. GUID`); a `HELLO` without the record does not carry `gc`. The `BHELLO` of 1000 authors with every summary stays under the 720 B limit (**717 B** measured): the next extra field does not fit without raising the limit.
- **Clients that do not know the data set** (up to `0.23`): the `REC` is ignored without counting towards the quarantine (proved in the simulator by removing the data set from a client).
- **The list** (`Data/Discovered.lua`): the entries additionally have `cat` and `asked`. A **note** without a profile, `{ g, f, r, asked, hidden }`, remembers a guild asked without an answer (it goes away when the 24-hour sleep is over) or removed (`hidden`, which stays and does not carry the profile); `Get`, `Find`, `List` and `Count` never give it. `Discovered:Asked(name, faction)` writes the sleep, `Discovered:Note` reads it. `Put` keeps `found`, `asked` and `cat`, and does not bring back into the list a `hidden` guild with an entry that arrived by itself (`cat`).
- **The limit of 100** still applies with `catalog` off (CAT-06 starts with the switch).
- **Remains**: *Remove* that hides instead of deleting (M24.5); tried only in the tests, not in the real client.

### 16.14 Done in M24.3

The automatic requests of §16.4, with the `catalog` switch still off. The answers are counted and **not kept**: who answers and what is kept is M24.4.

- **`Discovery:Auto(unit)`** (`Net/Discovery.lua`): valid only for `target`, `mouseover`, `party1..4` and `raid1..40` (a nameplate is refused). It returns the request, or `false` and the reason. The events are registered only with `catalog` on. Nothing in chat, no inspect, and the request is not that of the *Discover* panel.
- **The request**: `ask` with `a = 1`, `n` and, for a held copy, `h`; `guildless`, expiry 15 s. `asked` is written with `Discovered:Asked` when the message enters the queue.
- **Apart from the manual requests**: they do not enter `ASK_LIMIT` or `ASK_EVERY`. In addition a player asked by hand in the last 10 minutes is skipped (`recent`), as is a guild with a manual request waiting. A `hidden` guild is never asked for by itself.
- **One at a time**: the next leaves at least 5 s later, and never before 15 s if the previous one is without an answer; then the client looks again at the units still present. Twenty guilds in a raid leave one by one; twenty passed under the mouse in a second make one leave, the others at the next meeting.
- **`/accord debug`**, *Discovery* section, with `catalog` on: asked, without an answer, answers by type and skips by reason (`sleep`, `wait`, `combat`, `boss`, `instance`, `held`, `login`, `recent`, `hidden`, `send`). Never a name or a guild.
- **Remains** (M24.4): keeping the answers only with `c = 1`, marking them `cat`, checking the unit's guild, and giving `AskedFor` (the applications) also the members asked for by themselves. Tried only in the tests, **not in the real client** [verify].

### 16.15 Done in M24.4

Who answers and what is kept, with the `catalog` switch still off.

- **Who answers** (`Net/Discovery.lua`): to an `ask` with `a` they answer only with `GuildCatalog:Listed()` (officers' switch and published profile), with `data` or `same` and `c = 1`; never `none`. Otherwise silence, and **the sender is not marked**: a right click right afterwards receives an answer. The limits of §6.3 are those of before and count automatic and manual requests together. With `catalog` off no automatic request has an answer.
- **What is kept**: only an answer with `c = 1`, of the guild and the faction that the game gave for the unit; the copy has `cat` and is confirmed; `same` is valid only for the fingerprint sent. The rest is discarded (`unlisted`, `guild`, `faction`, `shape`, `same`) and the guild sleeps 24 hours. Nothing in chat, no toast, **no logo asked for** (a held logo with the same fingerprint stays).
- **A right click that overtakes the automatic request**: the member sends only one answer every 10 minutes, the one to the automatic request; the manual request takes it, the panel shows it and the guild is marked `cat` (§16.6). The unit's guild and the fingerprint sent by the automatic request apply, even for a right click from the chat.
- **Applications**: `Discovery:AskedFor` also gives the members whose automatic answer was kept (in memory, for the session), so *Apply* also works from the catalogue.
- `/accord debug`: the *automatic* line also counts, for whoever answers, the automatic requests received and answered.
- **Left to M24.5** and decided there by the owner (§16.16): *(1)* the logo "when the page is opened", which had no one to be asked of (a member sends `logo` only within 60 s of their answer, §6.7, and the seeker does not keep their name, Q147); *(2)* the right click within 10 minutes of an automatic answer, which received no answer.
- Tried in the tests and in the simulator (also with a member who ignores `a`, as up to `0.23`), **not in the real client** [verify].

### 16.16 Done in M24.5

The *Find a guild* of §16.6, with the `catalog` switch still off (off, the page is that of §9.3 and *Remove* deletes as before).

- **The page** (`UI/DiscoveredGuilds.lua`, `UI/DiscoverModel.lua`): the name *Find a guild*; the *All · Discovered · Catalogue* segment (for the session) above the filters, which apply to all the rows and which *Reset filters* clears without touching the segment; the *Source* column with `campaign` and *Catalogue* for the `cat` guilds (empty for the others); the line *N new guilds since you last looked* (the `cat` guilds found after the last look: the time of opening and closing the page in `discoveredSeen` of the personal file); the empty states.
- ***Remove*** (`Data/Discovered.lua`): leaves the `hidden` note (§16.13). The guild is not asked for and does not re-enter by itself, not even with a logo that arrived late. The right click on one of its members brings it back, even on one asked or heard less than 10 minutes before (the copy held in memory comes back, without sending anything).
- **The logo** (owner, 2026-12-04, Q279): no logo in the list for the `cat` rows and no request when a page is opened. The entry keeps `lg`, the logo fingerprint named by the last answer; *Load full profile* (`Discovery:LoadTarget`, `LoadFull`; icon `download`) appears only when `lg` is not the held logo. Who is asked, in order: the member who answered **less than 60 s ago** naming that logo (only the `lask` leaves, which is not a profile request and does not count in the limits); the **target** of that guild; the members who answered in this session (`AskedFor`, the most recent first), skipping whoever answered by themselves less than 10 minutes ago. The request counts in the manual limits, carries `n` and the held fingerprint, and for a member asked by name only an answer from the page's guild is valid. It is **silent in chat** (the player did not choose the member): the page stays on the guild and writes *on its way* or *no answer*. After a `/reload` there are no members in memory: the button is off until a member is targeted. **The right click does not bring the logo of a catalogue guild** (owner, 2026-12-04: *only with the button*), not even when it overtakes the automatic request; for every other guild it brings it as always.
- **A request opens the *Discover* page only once**: the inspection that arrives afterwards no longer brings the page back to the last request (it also happened with *Ask now*, #481).
- **The right click after an automatic answer** (owner, 2026-12-04, Q280; `Net/Discovery.lua`): for 10 minutes from the answer (the time in which the member does not answer, §6.3) nothing leaves; the panel shows that answer as if it were the right click's, opens the page and writes it in chat. It also applies to the target's *Discover* button, to `/accord guild Name` and to the applications' *Ask now*, and does not count in the request limits. A member up to `0.23` answers without `c` (§16.3): the answer does not enter by itself, but on the right click it is shown and the guild enters **by hand**. For a guild that entered by hand, within 60 s of the answer the right click also asks for the logo (§6.7). The memory is the session's: after a `/reload` the right click within the 10 minutes still says *No answer*, with the copy below.
- ***What I share*** (§16.8): without a guild the *Guild catalogue* row and an introduction of its own.
- **Remains**: the `cat` mark is not removed when a guild leaves the catalogue (a right-click answer does not carry `c`), even though §16.6 says *as long as its guild is in the catalogue*. Tried in the tests, **not in the real client** [verify].

### 16.17 Done in M24.6

The officers' switch of §16.2, with the `catalog` switch still off (off, the *Publish* page does not show it).

- **Where** (`UI/ProfileEditor.lua`): below the part switches, *List in the realm catalogue*, with the tooltip of §16.2 (also when off) and a line below the name (*Publish the profile first* until the profile is published).
- **It saves at once** (`Editor:SetCatalog`, `GuildCatalog:Set`): it is not part of the draft or of *Publish* / *Save changes*. It is used only with the profile published; beyond 10 revisions in an hour it says so and the switch stays as it was.
- **Profile withdrawn**: the switch is disabled and shows the choice, which stays; nobody answers (`GuildCatalog:Listed()`). Publishing again, the guild returns to the catalogue.
- In demo mode it is off and disabled. `UI/ProfileEditorModel.lua` has not changed. No new icon.
- Tried in the tests and in the simulator, **not in the real client** [verify].

### 16.18 Done in M24.7

The `catalog` switch is **on**; the steps §16.13–§16.17 that say it is off describe the state of that time. The in-game checklist is [docs/checklists/M24.md](../checklists/M24.md), with the checks of §16.12. The owner tags `v0.24.0` after the checklist. Tried in the tests, **not in the real client** [verify].
