# SPEC-03: Data model

**Since M31.5 (2026-12-22):** the guild's records are the new engine's ([SPEC-29 §8](SPEC-29-sync-engine.md#8-the-data)): they are saved in `AzerothAccordVaultDB`, and there `rev` is a stamp, not a count. The sets and their fields below are unchanged; their shelves, policies and largest sizes are in [annex A of SPEC-29](SPEC-29-data-sets.md). The old guild tables in `AzerothAccordDB.guilds` and `AzerothAccordSyncDB` stay on the players' computers and are only read ([SPEC-29 §11.1](SPEC-29-sync-engine.md#111-principles)); the modules go on keeping there what is not synced. The separate summaries named below (`ec`, `bt`, `qs` and the others, SPEC-02 §4) went with M25's sync. Only the short-lived sets (`groups`, `rally`) and the demo mode still live in the tables of `Net/Store.lua`.

All records have `id`, `author` (GUID of the character that writes), `rev`, `time` ([SPEC-02 §3](SPEC-02-network-protocol.md#3-data-sets)). The data lives in `AzerothAccordDB.guilds[<realm>/<guild>]`.

## 1. Accounts and characters (`accounts`)

One record **per character**: `id` = the character's GUID, written only by it (or relayed by one of its alts already proven, or by an officer).

| Field | Type | Notes |
|---|---|---|
| `token` | random 16-byte string (Base64) | created once per account, never changed |
| `chars` | list of `{guid, name, realm, classID, level, inGuild, guild, seen}` | all the account's characters that entered with the addon on this realm (and those seen in the same guild on another one), at most 40 and within 3600 estimated B; `inGuild` says whether they are in the roster. Since M7.3, only for those with `inGuild = false`: `guild` = the name of its guild or `""` for no guild (absent = unknown) and `seen` = the day of its last login with the addon (server time rounded to the start of the UTC day); earlier clients ignore them. Order and cut when the list does not fit: [SPEC-11 §2](SPEC-11-data-trust.md#2-the-guild-of-alts-outside-the-guild-m73) |
| `main` | GUID | chosen by the player; default: highest level, then the character added first |
| `addonVersion` | string | for diagnostics |
| `profs` | list of `{id, r, m, n}` | since 2026-11-28: the character's primary professions (at most 2) with the **level** from the game's Skills panel (`C_SkillInfo`): `id` = skill line, `r` = level, `m` = maximum, `n` = name in the writer's language (at most 32 characters). Read at every publication, so it reaches the guild without opening any window; the reader discards an entry that is not a level (1-1000) and cleans the name like any text from others. Earlier clients ignore it. Counts within the 3600 estimated B together with `chars` |
| `il` | integer 1–1000 | since M19.6 ([SPEC-23 §6.1](SPEC-23-personal.md#61-the-il-field-of-the-accounts-record)): the average level of the items **worn** (`GetAverageItemLevel`, 2nd value, rounded down), read 10 s after login and after an equipment change, published at most once every 10 minutes for a change; with no player switch, behind the `personal` development switch until M19.7; the reader discards a value that is not an integer 1–1000 (`Accounts.ItemLevelOf`). Earlier clients ignore it |
| `ri` | 1 or 2 letters | since M40.1 ([SPEC-05 §1.2](SPEC-05-roster-alts-contacts.md#12-the-role-icons-m401)): the role icons that the character's talents give, one for each set of talents, one when they are equal: `t` tank, `h` healer, `m` melee, `r` ranged, `c` caster. Absent when no point is spent. A change is published at most once every 10 minutes; the reader ignores any other value (`RoleIcons.Parse`). Earlier clients ignore it |

Valid author: the character itself (`id` = `author`), which must appear in `chars`. Two characters are of the **same account** only if each one's record lists the other (reciprocal listing, [SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)): the `token` travels in the clear and could be copied, so it only serves to group, never to prove. For grouping, the `battleTag` of the `contacts` record (§2) also counts: characters with the same BattleTag are a single player ([SPEC-05 §3](SPEC-05-roster-alts-contacts.md), correction of 2026-11-30). This holds for groups and for "one per player"; who may write a character's records (owner rule, `Store:SameAccount`) remains the reciprocal listing, and the contacts and bank deliveries follow only the proven characters (`Accounts:ProofChars`, review DAT-06, [SPEC-10](SPEC-10-risks-open-questions.md) Q261).

**Fields checked on receipt** (review DAT-01, `Accounts.ValidRecord`): `token` text of at most 64 bytes, `main` a GUID or absent, at most 64 entries in `chars`; each entry is a GUID or a table with a valid `guid`, `name` of at most 48 bytes with no control characters or `|` (or absent), `level` and `classID` integers or absent (`realm`, `guild`, `seen` and `inGuild` are cleaned where they are read, as per M7.3). Earlier clients wrote the same fields, so their records pass. Whoever reads a record already held from before forces the types and doubles `|` in the name (`Accounts.SafeName`).

Retention: the record is removed 30 days after the character and its whole account have left the guild (issue #473, [SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity), [SPEC-10](SPEC-10-risks-open-questions.md) Q267); the same goes for `contacts` (§2) and `recipes` (§3).

## 2. Contacts (`contacts`)

One record per character (`id` = GUID), written by it or by one of its alts; an account's contacts are the most recent record among its characters.

| Field | Type | Notes |
|---|---|---|
| `account` | token | |
| `battleTag` | string | from `BNet_GetBattleTagSelf()` **[to verify]** S8 |
| `discord` | string | written by the player in the settings (at most 32 characters, user name only, no links); the native `discordInfo` **[to verify]** S2 is read by whoever shows the contacts, for each member, and wins over the shared value |

## 3. Recipes (`recipes`)

One record per character and profession: `id` = `<GUID>:<skillLine>` (a different `id` is rejected), written by the character or by one of its alts.

| Field | Type | Notes |
|---|---|---|
| `char` | GUID | |
| `skillLine` | number | profession ID (the roster's: the player has their profession with the same id) |
| `name` | string | profession name, to show it even without the native data |
| `rank`, `maxRank` | integers 0–1000 or absent | checked on receipt (review DAT-01, `Recipes.ValidMeta`), together with `name` (at most 64 bytes, no control characters or `|`); whoever reads a record already held cleans them (`Recipes.SafeMeta`) |
| `ids` | text | spellIDs of the known recipes, sorted, delta-encoded (7-bit varint, high bit = another byte) and then in Base64: ASCII text, safe in SavedVariables and in messages; about 1.5 bytes per recipe before the Base64 |
| `n` | number | how many recipes are in `ids` |
| `h` | number | 32-bit fingerprint of profession, rank and `ids`: it changes when the list or the rank changes (PRO-06) |

The **source** is not a field: the records of this set are always shared (from an addon); native lists are never saved ([ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md)). The reader does not trust the text: `Recipes.Decode` rejects invalid Base64, truncated numbers, null differences, out-of-range ids and more than 3000 recipes.

### 3.1 Recipe catalogue (`recipecat`, 2026-11-27)

One record per profession: `id` = the skill line as text (for example `"165"`; a different `id` is rejected), with **all** the profession's recipes read from the game window, learned or not ([SPEC-06 §1.5](SPEC-06-professions-recipes.md#15-the-guild-recipe-catalogue-datarecipecataloguelua-2026-11-27)). It can be written by whoever has that profession (their `recipes` record for that line, or the roster); an officer can relaunch it. **Its own** summary (`summary = "catalogue"`, fields `rc`/`rcb`, [SPEC-02 §4](SPEC-02-network-protocol.md#4-synchronisation)), not the census one: `v0.11.0` computes `c` with the census alone. Never expired.

| Field | Type | Notes |
|---|---|---|
| `skillLine` | number | profession ID |
| `name` | string | profession name in the author's language, only as a fallback (the view uses the client's) |
| `ids` | text | spellIDs of all the recipes, encoded as in `recipes` (at most 3000) |
| `lv` | text, optional | one varint per recipe in the order of `ids`: the required skill level, 0 if the client does not give it; in Base64; absent if no level is known |
| `n` | number | how many recipes are in `ids` |
| `h` | number | fingerprint of profession, `ids` and `lv` |

The record **only grows** (union with the one held) and is rewritten only when the union adds a recipe or a level. No recipe name is in the record. Up to 12 KB estimated; one that arrives before its author's list waits (reason `wait`).

## 4. Group play (`coplay`)

| Field | Type | Notes |
|---|---|---|
| `day` | number `YYYYMMDD` (realm calendar) | |
| `pairs` | map `"<guidA>:<guidB>" → minutes` (sorted GUIDs) | characters, not accounts: the merge into accounts is done at calculation time |
| `observer` | GUID | must appear in at least one pair ([SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)) |

Record id: `<observer GUID>:<day>:<n>`; a day with more than 100 pairs is split into pieces (n = 1, 2, ...), each with at least one pair of the observer.

**Check on receipt** (review DAT-02, `CoPlay.ValidRecord`): the id is `<author>:<day>` or `<author>:<day>:<n>` with n from 1 to 64, `day` is the id's day and is not after tomorrow, each key of `pairs` is `"<GUID>:<GUID>"` with the two GUIDs in order, each value an integer number of minutes from 1 to 1440, at most 400 pairs. The index calculation in any case skips keys that are not text and limits the minutes to 1440 (records held from before).

What counts of the minutes several observers give for a pair and day is in [SPEC-33](SPEC-33-minutes-that-count.md); the record holds one observer's own count.

## 5. Likes (`likes`)

| Element | Fields | Who writes it |
|---|---|---|
| Book entry | `{pseudonym (32 hex digits), tag (16), target (GUID), day}`; the notary is the record's author; id = `<16 digits of the pseudonym>:<target>`, `rev` always 1 ([SPEC-07 §2.2](SPEC-07-reputation-social.md#22-votes-and-book-datalikeslua-m42)) | officers only; never changed or deleted |
| Queue and votes given (local) | `GuildKey:Data().likes = { queue = { [GUID] = {at, n} }, given = { [GUID] = time } }` | only on the voter's computer, never shared |
| Guild secret | `salt` (32 bytes, in Base64), with the creation date | first officer or GM; only on `OFFICER` (whisper between officers until S5 is proven), never saved by members; in officers' clients `GuildKey:Data().salts` = `{ [fingerprint] = { k, at } }`, at most 8 ([SPEC-07 §2.1](SPEC-07-reputation-social.md#21-the-secret-and-the-notary-datanotarylua-m41)) |

An account's total = number of distinct `pseudonym`s in the entries whose `target` is one of its characters ([ADR 0007](../adr/0007-likes-one-per-account-irreversible-anonymous.md)).

## 6. Bank (`bank`)

Each record belongs to whoever wrote it (the id starts with their GUID: nobody writes someone else's snapshot). Several authors may have a snapshot of the same tab: in the view the most recent wins ([SPEC-08 §5](SPEC-08-guild-bank.md#5-capture-databanklua-m51)).

| Element | Id | Fields |
|---|---|---|
| Tab snapshot | `<GUID>:t<tab>` | `kind = "tab"`, `tab` (1-8), `name`, `icon`, `rank` (rank of whoever read it), `restricted` (officers only), `it` (items `slot.itemID.quantity[.variant]`, at most 98, comma-separated), `n`, `h` |
| Money | `<GUID>:money` | `kind = "money"`, `money` (copper) |
| Log | `<GUID>:log:<tab>` | `kind = "log"`, `tab` (0 = money, 1-8), `rank`, `restricted` (item tabs only), `e` (entries `type,name,item,quantity,time` separated by `;`, at most 150), `n`, `h` ([SPEC-08 §8](SPEC-08-guild-bank.md)) |

Retention: snapshots and money 90 days, logs 365 ([SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity)).

## 7. Bank requests (`bankreq`)

Id `<requester GUID>:<n>` (n counts that character's requests: one more than the highest number among the records held and those already used, which the client remembers in the guild data, `bankreqSeq`, so that a number does not come back after the 60-day deletion, review DAT-08); the author is the requester, or the officer who decided the last step. A decision stays valid after its officer has been demoted or has left (`authorAny`, review DAT-03): what counts is that the sender was an officer.

| Field | Type | Notes |
|---|---|---|
| `kind` | `withdraw` / `deposit` / `donation` | withdrawal, deposit (item being offered), donation (promise) |
| `requester` | GUID | who opened the request |
| `itemID`, `count` **or** `amount` | numbers | item and quantity (1-9999), or gold in copper (up to 100 000 gold); a deposit requires an item |
| `reason` | text, at most 120 characters | no control characters or `|`, also checked on receipt (review DAT-09) |
| `tip` | number, optional | since M8.7: tip promised to the bank, in copper, whole gold coins (multiple of 10000) from 1 to 10 000 gold; only on a `withdraw` of an item; absent = none ([SPEC-08 §9](SPEC-08-guild-bank.md#9-requests-databankrequestslua-uibankrequestslua-m55)) |
| `status` | `open` → `approved` / `rejected` → `fulfilled`; `cancelled` by the author | only `open` and `cancelled` by the requester (or by one of their alts, same account); `approved`, `rejected`, `fulfilled` only by officers |
| `note` | text, at most 120 characters | the reason for a rejection; like `reason`, no control characters or `|` also on receipt (DAT-09) |
| `history` | list of `{s = status, by = GUID, t = time}`, at most 8 | from the oldest; the first entry (the opening) stays |
| `created` | server time | |
| `name` | text, optional, at most 64 bytes | the requesting character's name, written at opening (or, if missing, at closing on leaving); no control characters or `|` (#505) |
| `left` | `true`, optional | only with `status = rejected`: closed because the author left the guild; the same key is in the `history` entry of the closing (#505) |

**Four eyes** (BANK-30, #513): an `approved` or `fulfilled` record whose `author` is the requester's account is ignored, unless the author is the Guild Master; rules in [SPEC-08 §9](SPEC-08-guild-bank.md#9-requests-databankrequestslua-uibankrequestslua-m55).

**Author left the guild** (BANK-29, #505): the closing is `rejected` with `left`, not a new status, so an earlier client accepts the record (it shows *Rejected*) and everyone converges; it follows the rules of the other decisions, so `fulfilled` wins. Rules in [SPEC-08 §9](SPEC-08-guild-bank.md#9-requests-databankrequestslua-uibankrequestslua-m55). Each client keeps in the guild data `bankreqNames` (`{ [GUID] = name }`, only for the requesters of the requests it has), for requests without `name`.

Allowed transitions: `open` → `approved`, `rejected`, `fulfilled`, `cancelled`; `approved` → `fulfilled`, `rejected`; closed statuses do not move. **Version to keep**: the highest status wins (`open` < `cancelled` < `approved` < `rejected` < `fulfilled`), then the `rev`, the `time` and the author: a decision written at the same moment as a cancellation wins on all clients, so they converge. The **content** (requester, kind, item, quantity, amount, tip, creation) cannot change after opening. A requester may have at most 5 open requests. Closed requests are deleted after 60 days. The whole guild sees all the requests, tip included (question Q16).

**Compatibility** (M8.7): `tip` is an extra field. An earlier client does not check or show it, accepts the record and, when one of its officers decides, copies all its fields, so the tip stays; an M8.7 client rejects a version that changes or removes it, and a record with a malformed tip. The record with all fields at the maximum stays within the 1536-byte limit.

## 8. Guild settings (`guildcfg`)

Since M10.2 ([ADR 0022](../adr/0022-integrations-with-raid-and-loot-addons.md)). Guild choices made by the officers and identical for everyone. Since M11 (behind the `raid` switch, [SPEC-15](SPEC-15-guild-handbook-loot.md)) also `handbook` (the ranks that write the handbook, §3.3) and `loot` (the guild's loot system and addon, §8.1). Two M10 records: `target` (since M10.4, the target composition `{ size, tank, healer, melee, ranged }`, [SPEC-14 §7.1](SPEC-14-calendar-raids-season.md#71-target-composition)) and `sources`: the **source** of each datum, that is, the addon that owns it for the whole guild (one source per datum).

| Field | Values | Notes |
|---|---|---|
| `raid` | `accord` / `fdcp` | season roster (MS1, MS2, OS), lineup and bench; default `accord` |
| `loot` | `none` / `fdcp` | a member's credits and queue position, summary of the loot rules; default `none` (Accord has no loot engine) |

Since M11.6 the `loot` source is chosen together with the loot addon, in the `loot` record of `guildcfg` (`system`, `systemName`, `addon`, `addonName`, `addonFolder`, `url` on CurseForge; [SPEC-15 §8.1](SPEC-15-guild-handbook-loot.md#81-the-loot-record-of-guildcfg)), which as long as it exists decides the source.

Behind the `season` switch (M10.3; before, `raid`): with `raid` off only the `raid` source can be chosen. Only officers and the Guild Master write it; it is accepted only if the sender is an officer (NET-12); the author may have lost the rank afterwards (`authorAny`). A record with an id other than `sources` and `target` or with an invalid value is rejected (`owner`). Without a record the defaults apply. No expiry: it holds until an officer changes it.

## 9. Officer tools (`timeline`, `absence`, `onotes`, `ocfg`)

Since M8. Four officer-only sets: the observed history of the roster (one record per observer and day), the declared absences (by the member or by an officer), the extended notes per character and the inactivity bands. Shape, owner rules, retention and channels are in [SPEC-12 §1.2](SPEC-12-officer-tools.md#12-officers-only-sets); the roster snapshot and the queue of manual actions stay only on the officer's computer (`AzerothAccordDB.guilds[<key>].officer`).

## 10. Group announcements (`groups`) and addon census (`addons`)

Since M9, in [SPEC-13](SPEC-13-action-center-notices.md): `groups` ([§6.2](SPEC-13-action-center-notices.md#62-the-groups-set)) is a **volatile** set, one record per announcement (`<leader GUID>:<n>`), written only by the leader, outside the sync summaries and removed 10 minutes after the end; `addons` ([§8.2](SPEC-13-action-center-notices.md#82-the-addons-set)) has one record per character with the loaded addons, at most 120, kept 60 days. `addonpins` ([§8.8](SPEC-13-action-center-notices.md#88-pinned-addons-owner-2026-11-30-adr-0033)) has a single record, `pins`, with at most 20 pinned addons, written only by officers, with no expiry. Since M18 ([SPEC-22 §3](SPEC-22-group-finder.md#3-the-listing)) a `groups` announcement has three more optional fields (`lr` the leader's role, `fx` Flex, `ps` the style), which an M9 client ignores, and stays within 384 B. The Action Center, the notices and the digest do not write shared records: their data lives in the guild's local store (`GuildKey:Data().notify`, `.digest`, `.craftAsks`).

## 11. Season, events, availability and rallies (`season`, `raidev`, `avail`, `rally`)

Since M10, in [SPEC-14](SPEC-14-calendar-raids-season.md), all behind the `season` switch (separate from `raid` in M10.3; `guildcfg` too is behind `season`): `season` ([§4.1](SPEC-14-calendar-raids-season.md#41-the-season-set), done in M10.3: 512 bytes per record, `Data/Season.lua`) has the seasons (`S:<n>`, officers only, NET-12 with `authorAny`) and the declarations (`E:<n>:<GUID>`, only the character's account, locked for the season, reason `locked`; an entry that arrives before its season waits, reason `wait`); `raidev` (**gone since M32.7b**, [SPEC-30 §12](SPEC-30-guild-events.md#12-switch-versions-what-becomes-of-the-old): out of `Net/Store.lua`, its line in `Engine/Sets.lua` kept; the guild events are the set `events`. What follows is as it was: [§5.5](SPEC-14-calendar-raids-season.md#55-the-raidev-set), done in M10.5 for `R:`, `F:` and `A:`: 512 bytes per record, `Data/Calendar.lua`; in M10.6 for `H:`, the Raid-Helper imports: up to 12 KB estimated, `Data/RaidHelper.lua`; in M10.7 for `C:`, the compositions: up to 6 KB estimated, `Data/Composition.lua`, officers only, rejected with the reason `source` if written while the source was FDCP; the addon-only events `F:` and the `H:` imports only by officers, NET-12 with `authorAny`; roles and answers only by the character's account, reason `owner`) keeps only what the game calendar does not keep (the role for an event, the addon-only events, the Raid-Helper imports, the composition), and expires 2 days after the event; `avail` ([§8.2](SPEC-14-calendar-raids-season.md#82-the-avail-set), done in M10.8: 256 bytes per record, `Data/Availability.lua`) has one record per character with the hours the account usually plays (`{ p, w }` or `{ del }`), kept 30 days; `rally` ([§9](SPEC-14-calendar-raids-season.md#9-pvp-and-world-rallies-m109), done in M10.9: 384 bytes per record, `Data/Rallies.lua`; the rallies `<GUID>:<n>` and the answers `<id>:<GUID>`, only by the author's account, deleted 10 minutes after the end) is **volatile** like `groups`; in `AzerothAccordCharDB.rally = { next, calls }` the character keeps the id counter and the times of its calls. `guildcfg` (§8) adds the `target` record, the target composition ([§7.1](SPEC-14-calendar-raids-season.md#71-target-composition)). None of these sets records who was at a raid.

## 12. Guild handbook (`handbook`)

Since M11, in [SPEC-15 §3](SPEC-15-guild-handbook-loot.md#3-the-handbook-set-m112), behind the `raid` switch: one record per page (`P:<slug>`: `title`, `body` up to 4000 bytes, `order`, `tpl`; `del` for a deleted page, kept forever) and the `seeded` record of the template seeding; only the writers chosen by rank (`guildcfg` `handbook`) write, the `rev` is the page revision; a separate summary and no whisper sending ([ADR 0025](../adr/0025-guild-handbook-pages-shared-on-guild-revisions-local.md)). Past revisions, the "read" mark and the editor draft stay on the client (`GuildKey:Data().handbook`).

## 13. Trials and mentors (`trials`, `mentor`)

Since M12, in [SPEC-16](SPEC-16-recruitment-trials-mentors.md), behind the `recruit` switch: `trials` ([§4.1](SPEC-16-recruitment-trials-mentors.md#41-the-trials-set)) is an **officer-only** set with the rules of §9 (the trials `T:<GUID>:<start>`, 256 bytes, extended or closed and never reopened, reason `locked`; the notes `N:<GUID>:<start>:<officer GUID>`, one per officer, with the limits of the extended notes), with no expiry like the other officer data; `mentor` ([§6.1](SPEC-16-recruitment-trials-mentors.md#61-the-mentor-set)) has one record per account that offers itself (`M:<GUID>`, `on` with topics and note, or `off`, 384 bytes, in the separate summary with the addon census, written only by the character's account; an `off` expires after 60 days). The recruitment text and the suggested pairs are not saved data; the welcome list and the officer's local rows stay in the guild's store (`GuildKey:Data().onboarding`, `.recruit`).

## 14. Economy (`orders`, `wish`, `board`, `goals`)

Since M13, in [SPEC-17](SPEC-17-guild-economy.md), behind the `econ` switch, with the separate summary `ec` (SPEC-02 §4): `orders` ([§3.1](SPEC-17-guild-economy.md#31-the-orders-set)) has for each order the buyer's record (`O:<GUID>:<n>`: recipe, crafter, quantity, who brings the materials, price as text, note, status `open`/`received`/`cancelled`, 512 bytes) and the crafter's (`A:<GUID>:<n>`: `accepted`/`declined`/`working`/`ready`/`handed`, 384 bytes), each written only by its account, with the status that is seen derived from the two and the closed ones deleted after 30 days; `wish` ([§4.2](SPEC-17-guild-economy.md#42-the-wish-set)) one record per character (`W:<GUID>`, up to 30 entries with their expiry, 2560 bytes; a record with no live entries is deleted after 30 days); `board` ([§6.1](SPEC-17-guild-economy.md#61-the-board-set)) the announcements (`P:<GUID>:<n>`, WTS or WTB, from 1 to 7 days, 448 bytes, content and expiry locked) and the replies (`D:<GUID>:<n>:<GUID>`, 320 bytes), each written only by its account, a deal concluded only with the two confirmations, everything deleted 7 days after expiry or closing; `goals` ([§7.1](SPEC-17-guild-economy.md#71-the-goals-set)) the goals (`G:<n>`: `items` or `gold`, item, target, start and end days, title, note, status `open`/`cancelled`, 448 bytes; officers only, NET-12 with `authorAny`; everything locked except title, note, a later end and the cancellation; deleted 90 days after the end or the cancellation), with the progress computed from the bank logs and never written (the client remembers only for itself, in `econ.reached`, those it saw reached). The account inventory (bags, bank and mail of each character), the recipe materials cache and the shopping list are not records: they stay in `AzerothAccordDB.inventory`, `.reagents` and `.shopping`, outside every guild, and never travel.

## 15. Bulletin, MOTD history and polls (`news`, `motd`, `polls`, `ballots`)

Since M14, in [SPEC-18](SPEC-18-board-polls-kudos.md), behind the `bulletin` switch, with the separate summary `bt` (SPEC-02 §4): `news` ([§3.1](SPEC-18-board-polls-kudos.md#31-the-news-set)) has the announcements (`N:<GUID>:<n>`: title, text, pinned, expiry up to 60 days, status `open`/`withdrawn`; only from the writers chosen by the guild), the `W` record of the ranks that write and the officers' removals (`X:<id>`; an announcement's record is deleted 7 days after the end of `until`, a removal after 70 days; the announcements read stay in `GuildKey:Data().bulletin`); `motd` ([§4.2](SPEC-18-board-polls-kudos.md#42-the-motd-set)) has one entry per guild message seen (`M:<text hash>:<day>`, written by any member who saw the change, with the id that comes from the content) and the entries hidden by officers, kept 180 days; `polls` ([§5.1](SPEC-18-board-polls-kudos.md#51-the-polls-set)) has the polls (`Q:<n>`, officers only: question, from 2 to 6 choices, closing, when the totals are visible); `ballots` ([§5.3](SPEC-18-board-polls-kudos.md#53-the-ballots-set)) has the ballots written by the notary (`B:<n>:<the account's per-poll pseudonym>`, with the choice, without the voter's name or GUID), append-only. The reasons for likes (kudos) are not a set: they travel in whisper and stay in the recipient's `GuildKey:Data().bulletin`.

## 16. Community (`community`, `legacy`, `bingo`, `quiz`, `santa`, `builds`)

Since M15, in [SPEC-19](SPEC-19-community.md), behind the `community` switch, each with its own summary (SPEC-02 §4): `community` ([§2.2](SPEC-19-community.md#22-the-guild-and-player-switches)) has the officers' `G` record with the features turned off for the guild; `legacy` ([§4.1](SPEC-19-community.md#41-the-legacy-set)) has the automatic entries (`L:<type>:<key>`, with the id from the content and the first one staying first), the officers' ones (`O:<n>`) and the hidden entries (`X:<id>`), with no expiry, at most 500; `bingo` ([§5.3](SPEC-19-community.md#53-the-bingo-set)) has the cards chosen by the officers (`K:<week>`; without one, the card is computed from the guild key and the week), the results (`P:<week>:<GUID>`, only a bingo or the full card), the bounties (`Y:<n>`), the requests (`C:`) and the prizes (`A:`), with no gold or items; `quiz` ([§6.2](SPEC-19-community.md#62-the-quiz-set)) has only the results (`R:<GUID>:<n>`), never questions or answers; `santa` ([§7.2](SPEC-19-community.md#72-the-santa-set)) has the events (`S:<GUID>:<n>`), the sign-ups (`J:`), the draw (`D:`, only one) and the encrypted pairs (`P:<n>:<pseudonym>`); `builds` ([§8.1](SPEC-19-community.md#81-the-builds-set)) has the officers' builds (`T:<n>`: class, spec, context, title, note, the Accord code with the fingerprint of the trees). Rare sightings are not a set: they travel in whisper and stay in memory for two hours.

## 17. Guild quests (`quests`)

Since M16, in [SPEC-20](SPEC-20-guild-quests.md), behind the `quests` switch, with its own summary `qs` (SPEC-02 §4): one record per character, **id = its GUID** ([§4.1](SPEC-20-guild-quests.md#41-the-record)), with the active quests of its log (`q` = entries `{ id, lv, g, f, z }`: id, level, suggested group, elite/daily/ready/failed marks, header index), the log headers (`zn`), the client language (`lc`), the titles missing from the sender's table (`t`), `part` if some quest is under a collapsed header, or `del` when the log empties (or written by a version that still had the switch); at most 35 entries, `maxBytes` 2048 (proposal). It is accepted first-hand (the same account, NET-10) or from an officer (NET-11), only for a character in the roster; no expiry by age as long as the character is in the guild (SPEC-10 Q85). Sharing has no switches (owner, 2026-11-30, [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)).

## 18. Professions assistant (local only)

Since M17, in [SPEC-21](SPEC-21-professions-assistant.md), behind the `professions` switch: **no guild set**. On the player's computer, per account, `account.prof` keeps the observed recipe thresholds (`obs`), the trainers seen (`trainers`), the level of the nodes and chests seen (`nodes`), Forever's skill log (`skillLog`), the build in which *Create* is blocked (`craftBlocked`) and the tracker's position (`tracker`); per character `char.levelling` the recipes learned, the options and the profession chosen on the page ([§2.5](SPEC-21-professions-assistant.md#25-local-data)). The generated tables are in `Data/ProfTables.lua`, with the licence next to it. None of this enters the backup or travels.

## 19. Personal (local only, except `il`)

Since M19, in [SPEC-23](SPEC-23-personal.md), behind the `personal` switch: **no guild set**. The register of the account's characters lives in the separate file `AzerothAccordPersonalDB` (`chars[<GUID>]` with realm, faction, class, race, level, guild or `""`, `seen`, `added`, `hidden` and the module parts, each with its `at`; `hidden.guilds`, `hidden.realms`), never sent and outside the backup ([§3](SPEC-23-personal.md#3-the-character-registry-m191)). The M13.4 inventory stays in `account.inventory` until M19.3. Only the `il` field of the `accounts` record (§1) travels and, on an accepted request, a companion's equipment in whisper (`GEAR`, [§6.2](SPEC-23-personal.md#62-a-companions-equipment-on-request)).

## 20. Guild public profile (`gprofile`)

Since M20.2, in [SPEC-25 §3–§5](SPEC-25-guild-discovery.md#3-the-public-profile), behind the `discovery` switch (off until M20.6): **one record** per guild, id `profile`, written and relayed only by GM and officers (NET-12 with `authorAny`, like `guildcfg`), at most 20 revisions by one author per hour ([SPEC-10](SPEC-10-risks-open-questions.md) Q155), at most **2560 B** estimated (Q158), with its own summary (`gp`, `gpb`). The fields are those of the Azeroth Guild Finder listing with the same short names (`sub`, `emb`, `desc`, `lang1`, `lang`, `pace`, `tags`, `days`, `t0`, `t1`, `rec`, `want`, `newb`, `minL`, `minI`, `note`, `disc`) plus the service fields `on`, `pub`, `first`, `upd`, `v` and `apps` (reserved for applications, M22). An unknown field makes the record invalid. `Data/GuildProfile.lua`; the 7-day statistics (`Data/GuildStats.lua`) are not in the record: whoever answers computes them.

## 21. Realm catalogue (`gcat` and the discovered entries)

Since M24.2, in [SPEC-25 §16](SPEC-25-guild-discovery.md#16-the-realm-guild-catalogue-m24), behind the `catalog` switch (off until M24.7): `gcat`, **one record** per guild, id `catalog` = `{ on = true | false, since = YYYYMMDD }`, written and relayed only by GM and officers (NET-12 with `authorAny`), at most 10 revisions by one author per hour and **128 B** estimated, with its own summary (`gc`, `gcb`). An unknown field makes the record invalid. `Data/GuildCatalog.lua`.

In the personal file, `AzerothAccordPersonalDB.discovered[id]` has in addition `cat` (arrived by itself) and `asked` (the time of the last automatic request); the earlier entries remain valid. A **note** without a profile, `{ g, f, r, asked, hidden }`, keeps the sleep of a guild that did not answer or a guild that was removed ([§16.13](SPEC-25-guild-discovery.md#1613-done-in-m242)). The save schema does not change.
