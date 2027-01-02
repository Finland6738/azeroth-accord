# SPEC-01: Platform and architecture

## 1. Client

- WoW Forever `1.60.1`, `## Interface: 16001`, engine 12.0: Guild window `CommunitiesFrame`, `C_Club`, `C_EncodingUtil`, addon restrictions and chat lockdown ([ADR 0002](../adr/0002-wow-forever-target-and-api-dump.md)).
- API reference: the `WoW-Addons` dump (`../WoW-Addons/docs/api.json`), consulted and never copied.
- Lua 5.1, embedded Ace3 libraries ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)) and, for the long messages and the background work, *Comm* and *Jobs* of `azeroth-lib` ([ADR 0061](../adr/0061-comm-then-jobs-of-azeroth-lib.md)).
- `azeroth-kit` `v1.2.0` is pinned in `.pkgmeta` (it entered at `v1.0.0` with M43.1), but the game **does not load it** and it is not in the package ([ADR 0067](../adr/0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md)); `tools/check_package.py` checks both.

## 2. Architecture

Addon only, data only inside the guild ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md)). Every client:

1. reads from the game what it can (roster, `C_Club`, professions, group, bank when it is open);
2. publishes to the guild its own first-hand data (characters, contacts, recipes, group-play observations, bank snapshots);
3. receives and merges the data of the others according to the trust rules ([SPEC-02 §6](SPEC-02-network-protocol.md#6-trust-and-integrity));
4. computes the derived views locally (like totals, social index, groups).

## 3. Modules

| Folder | Module | Responsibility |
|---|---|---|
| `Core/` | `Init` | AceAddon object, Forever check, commands |
| | `Compat` | the gateway to the game's APIs: `pcall`, capabilities, secret values ([ADR 0018](../adr/0018-reuse-azeroth-guild-finder-foundations.md)); what goes past it is in §3.2 |
| | `Dates` | the texts of every date, time and time left |
| | `Config` | AceDB, schemas and migrations |
| | `Bus` | internal events between modules |
| | `Pages` | the names by which `Data/` and `Net/` ask the interface for a page or a button (§3.1) |
| | `Role` | member, officer, GM |
| | `Hash` | SHA-256 and HMAC in pure Lua for the like pseudonyms: the client's `bit` library (the old BitLib: no `ror`, `rol`, `tobit` on Forever) is used only for `band` and `bxor`, rotations and shifts are arithmetic; the *Hash* section of `/accord debug` runs the "abc" test ([R40](SPEC-10-risks-open-questions.md)) |
| | `Diagnostics` | `/accord debug` |
| `Data/` | `GuildKey` | `<realm>/<guild>` key of the data |
| | `Roster` | merge of `GetGuildRosterInfo` and `C_Club.GetMemberInfo` |
| | `Accounts` | account token, characters, main, merge of the alts |
| | `Contacts` | BattleTag, Discord |
| | `Reach` | the single gateway of *Whisper* and *Invite* for all the views: spelling of the name, offline, combat, group, refusal by the game (issue #455, §5.1) |
| | `Professions`, `Recipes` | native/shared adapters ([ADR 0010](../adr/0010-native-data-first-shared-data-as-fallback.md)) |
| | `CoPlay` | log of the minutes played in a group |
| | `Likes` | ledger of the likes, notary |
| | `Social` | social index, groups, suggestions |
| | `Bank`, `BankRequests` | snapshots, logs, donations, requests, and their texts (money, item, request) |
| | `Provenance` | where a shown value comes from and how old it is, as text ([SPEC-11 §1](SPEC-11-data-trust.md)); the label is `UI/Widgets/Provenance.lua` |
| | `SettingsModel`, `AttendanceModel` | the options and their values; the five states of an attendance. The files of the same names in `UI/` add what needs the interface |
| `Net/` | `Codec` | CBOR, compression, Base64 through Compat |
| | `Transport` | queue, throttle, lockdown, `GUILD`/`OFFICER`/`WHISPER`; the adapter over `AzerothLib-Comm-1.0`, the one file that names the library |
| | `Store` | store of versioned records per data set |
| | `Sync` | summaries (digests) and requests for the differences |
| `UI/` | `GuildTab` | tab in the `CommunitiesFrame` ([ADR 0003](../adr/0003-accord-tab-in-the-guild-window.md)) |
| | `Shell` | panel, navigation, standalone window |
| | `*Model` / views | model separated from the view for every screen, so the models can be tested offline |

The modules talk to each other only through `Bus` and the public interfaces.

### 3.1 Layers ([ADR 0058](../adr/0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md))

From the bottom: `Core`, then `Engine` and `Net`, then `Data`, then `UI`. A module names only modules of its own layer or of one below; what goes up goes as an event on the Bus, or through something the upper layer registered. A text, a format or a pure model without frames that `Data/` needs is in `Data/` or `Core/`, not in `UI/`. Outside the rule: `Core/Init.lua`, `Core/Demo.lua`, `Core/Diagnostics.lua` and `Core/DiagLog.lua`, which put the parts together or describe them; and the few names of `Net` and `Data` by which `Engine/Live.lua` and `Engine/Calls.lua` join the engine to the addon.

A page is opened by name: a file of `UI/` says with `Pages.Register(name, fn)` how it opens, and `Data/` asks with `Pages.Ask(name, ...)`, which gives back the function's answer, or nothing when nobody registered the name (also how the quick actions and the pages of the global search are asked for).
A data set is defined by the module that owns it, with one call of `Store.Define(set, rules)` made while its file is loaded; `Store.SETS` is the table of them all, which the engine and the modules read once the addon runs, never while files are loading. [Annex A of SPEC-29](SPEC-29-data-sets.md) says which module defines each set, and `tools/check_data_sets.py` compares it with the code.
A view is told by an event of the Bus (`Core/Bus.lua` lists them): the notices, the count of the bank requests and the friend list; these are delivered also while Accord is paused, as the direct calls were.

No automatic check in this repository yet; the kit ([ADR 0057](../adr/0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)) is fetched but not in use. The rule is not true everywhere yet, and no step is planned for these: `Core/Config.lua` and `Core/Role.lua` name `Data/`, `Core/Dates.lua` shows a tooltip with `UI/Widgets`, `Core/Locales.lua` asks `UI/Assets.lua` for the fonts, and `Net/AppDelivery.lua`, `Net/Discovery.lua`, `Net/Store.lua` (the guild, the roster and who left), `Net/Sync.lua`, `Net/Transport.lua` and `Net/Upgrade.lua` name modules of `Data/`.

### 3.2 Calls to the game

`Compat` is the gateway for what the addon reads from the game and does in it. The version of the addon is read by `Compat.AddonVersion()` alone; each caller chooses what to show without one. These `C_` calls go past `Compat`, and stay:

| File | Call | Why |
|---|---|---|
| `Engine/Live.lua` | `C_ChatInfo.SendAddonMessage`, `RegisterAddonMessagePrefix` | the sync sends its own packets and needs the code the client answers, as it is |
| `Engine/Wire.lua` | `C_EncodingUtil.CompressString`, `DecompressString` | the compression of the sync's packets; under `pcall`, the size of what comes out is checked |
| `Net/Transport.lua` | `hooksecurefunc` on `C_ChatInfo.SendChatMessage` | notes to whom the player whispers, so that the errors of their own whispers are not hidden; a hook, not a call |
| `Data/AuctionHouse/Lane.lua` | `C_ChatInfo.SendAddonMessage`, `RegisterAddonMessagePrefix` | the auction data travel on their own prefix and budget and need the client's code |
| `Core/Measure.lua` | the same two | the client's answer is what is measured: nothing in between |
| `UI/Widgets/Controls.lua` | `C_Timer.After` | the time of the snackbar; the kit replaces the widget |
| `UI/GuildTab.lua` | `C_AddOns.IsAddOnLoaded("Blizzard_Communities")` | whether the guild window is there already when the tab hooks into it |

The plain functions of the client are used directly too: the frame API by the files that draw, and in places `GetTime`, `GetServerTime`, `GetLocale`, `GetBuildInfo`, `GetFramerate`, `GetCursorPosition`, `InCombatLockdown`, `IsShiftKeyDown`, `ReloadUI`, `UnitName`, `UnitClass`, `Ambiguate` and `hooksecurefunc`, among others.

## 4. SavedVariables

| Variable | Scope | Content |
|---|---|---|
| `AzerothAccordDB` | account | `schemaVersion`, `token` (account token, 16 random bytes in Base64, created once), `chars[<realm>][<GUID>]` (characters per realm: name, class, level, guild, `guildAt` (when the last login read the guild, M7.3), `added`, `seen`, `answered`), `mains[<realm>]` (the chosen main), `guilds[<key>]` (data per guild: enriched roster, received records, ledger of the likes, co-play, bank, requests), `settings` (`discord`, `notifyOfficer`, `notifyDecision`: [SPEC-04 §6](SPEC-04-ui-guild-tab-shell.md#6-settings-m61); `theme`, `effects`, `animations`, `font`: the personal look, [ui-style §2](ui-style.md#2-where-the-appearance-settings-are-saved); `notify` and `quiet`, schema 4: [SPEC-13 §1.4](SPEC-13-action-center-notices.md#14-settings-schema-4-5-is-in-37); schema 5: [toasts on](SPEC-13-action-center-notices.md#37-toasts-turned-on-for-those-who-already-play-schema-5)), `toastPos` (where the player dragged the on-screen notices, [ui-style §9.12](ui-style.md#912-on-screen-notices-owner-2026-11-29); absent = bottom left), `versionTold` and `protocolTold` (the new versions already announced) |
| `AzerothAccordCharDB` | character | `schemaVersion`, `ui`: last view, columns, sorting, position and size of the window |
| `AzerothAccordPersonalDB` | account | from M19.1 (scope `personal`): `schemaVersion`, `chars[<GUID>]` (the registry of the characters of the Personal section with the modules' parts), `hidden` (hidden guilds and realms), `seeded`; never sent, outside the backup ([SPEC-23 §3](SPEC-23-personal.md#3-the-character-registry-m191), [ADR 0032](../adr/0032-personal-section-own-file-never-sent-except-item-level.md)) |

Since M41.2 a saved name that is one text has the form `Name-Surname-Forever` on a client without realms, also where the realm is beside it; `namesBefore` or, in an entry, `nameBefore` holds the old names for 30 days ([SPEC-11 §6.6](SPEC-11-data-trust.md#66-names-with-a-space)).

The guild key is `<realm>/<guild name>`, with the guild's realm (on connected realms) without spaces, hyphens or apostrophes; a guild's data is reached only with `GuildKey:Data()`, so two guilds never mix and the data of a guild that was left stays intact. A guild that changes its name has another key: with today's sync its data stay under the old one and are not shown any more; the new engine keeps the guild's number beside them (`club`) and moves them to the new name ([SPEC-29 §10.2](SPEC-29-sync-engine.md#102-the-guild), M31.8). Every variable has a `schemaVersion` (3 since M7.6; 2 since M6.10 added the four look settings to the account, 3 added `shareCoplay`, a switch removed on 2026-11-30: [ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)): migrations run at `ADDON_LOADED`, invalid values go back to the default (and `/accord debug` says so), a version newer than the addon's opens the data read-only ([ADR 0011](../adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)).

**A key lost for a moment** (#683). The client may answer "no guild", or a guild without a name, and give the same guild again a moment later. `Core/Role.lua` took the first answer for a leave and the second for a join: two `GUILD_CHANGED`, the sync at zero, and all its listeners in one frame. Now:

- A known key that reads empty is a **doubt**: role and key stay, nothing is emitted, and the client is read again at every guild event, after 3 s and after 10 s more (`Role.LOSS_READS`). A loading screen starts the two waits again. If the key comes back, nothing happened. If every read agrees (a leave, a kick, a disband), `ROLE_CHANGED` and `GUILD_CHANGED(nil, old)` go out as before, about 13 s after the event.
- The same guild name without the guild's own realm (connected realms, the name read from the club) is a doubt too. A **different guild** counts at once, also during a doubt; so do a new login (nothing is known before its first read) and the entry to and exit from demo mode.
- While the doubt lasts (`Role:Unsure()`) the character may be in another guild already, so nothing crosses over: the guild's messages wait in the queue and are dropped if the guild changes; the roster list and the members' index keep what they had and nobody is judged to have left (`Roster:IsComplete` is false); the officers' observers, the message of the day, the guild log and the vault are not read. What the player's own client writes about itself stays in the old guild's table, as before the event.
- `GUILD_CHANGED` with the same key twice comes only from `GuildKey:Clear`, on purpose.
- `/accord debug`, section Role: how many times the known key read empty and which answer was missing, the last time, how many were ignored and the longest, how many confirmed, and the real changes.

Growth limits (MUST): co-play kept 90 days; bank logs 365 days; recipes only as numeric IDs. `/accord debug` shows the estimated sizes of the three variables and of the current guild's data, per table.

## 5. Compat and capabilities

At login `Compat:Probe()` fills two tables:

- **APIs**: for every game function used, `available`, `missing`, `restricted` (secret value or active restriction) or `error`;
- **features** (capabilities): `guildTab`, `clubProfessions`, `clubDiscord`, `guildRecipesNative`, `ownRecipes`, `officerAddonChannel`, `groupGUIDs`, `battleTag`, `bankLogs`, `bankTabs`, `gameFinderPrivate` (M9.8, [SPEC-13 §7](SPEC-13-action-center-notices.md#7-the-games-group-finder-in-private-m98); can also be `restricted`), each `available`, `missing` or `unknown` (the API exists but no data has yet shown whether the server fills it). The modules refine them when they find out (`Compat:SetFeature`, `FEATURE_CHANGED` event on the Bus): the tab when it hooks, the roster when the members arrive, the transport when an `OFFICER` message comes back, the bank when it is opened.

Every feature adapts to the capability; the APIs marked **[verify]** degrade without errors (missing, in error or with secret values: proven in the offline tests for each one). `/accord debug` shows both tables, never names of players, guilds, BattleTags or Discord.

### 5.1 Protected actions and the Whisper and Invite gateway (review M-02, M-03; issue #455)

- **`Compat.Protected(path or function, ...)`**: a protected function that the client refuses to an addon does not raise errors; the client sends `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN` (in the dump, `C_RestrictedActions`, payload `isTainted`, `function`) and the call does nothing. Compat has **the only handler** of the two events (a frame of its own): `Compat.Protected` runs the call as `Compat.Call` and answers `restricted` if a refusal for Accord arrived during the call; `Compat.OnBlocked(listener)` lets the modules hear a refusal that arrives later (the professions tracker within 3 s, the game finder, the calendar); `Compat.LastBlocked()` and the *Blocked actions* line of `/accord debug` count the refusals (only the function name). These go through here: `Compat.Guild.Invite`, `Compat.Group.Invite`, `C_LFGList.CreateListing` and `RemoveListing`, `C_TradeSkillUI.CraftRecipe`, the replies, the creation and the invitations of the calendar. A refused action is never counted as done: no "invited", no `GAPP accept`.
- **`Data/Reach.lua`** (`ns.Reach`): `Whisper(who, text)`, `Invite(who)`, `GuildInvite(who)`; `who` is a GUID (the roster entry at the moment of the click) or a name (a candidate outside the guild, used as it is: the bare given name might belong to another member). For a member the spelling is that of `Transport.WhisperTarget` (the last spelling heard from the game, then the roster name and its form with the hyphen; a refused spelling is skipped: the whisper fix of 2026-11-28, SPEC-02 §1.1), otherwise the roster name. They answer `ok, reason, line` (reason nil if ok): `unknown`, `self`, `chat`, `offline`, `combat`, `grouped`, `leader`, `rank`, `blocked`, `client`; the line says the reason in chat and, for `blocked`, what to do (retry with a click outside combat, or the game's menu, or `/ginvite`). They are used by the member card, whoever has the quest, orders, suggestions, board, mentors, wish list, auctions and the applications table (SPEC-25 §15.9).
- **[verify in the game]** which of these calls Forever really protects and whether the refusal arrives during the call (synchronous) or after: `C_GuildInfo.Invite`, `C_PartyInfo.InviteUnit`, `C_LFGList.CreateListing`, `C_TradeSkillUI.CraftRecipe`, `C_Calendar.AddEvent`, `EventInvite`, `EventSetInviteStatus`.
