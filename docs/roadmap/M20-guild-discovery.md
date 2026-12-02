# M20 — Guild discovery for players without a guild

**Goal:** a player without a guild can **discover** a guild from a player who belongs to it. They right-click that player, and if the player's guild uses Accord, a side panel shows the guild's **public profile**. The GM and officers choose, in Accord, what the profile shows. The player keeps a list of the guilds they discovered.

The owner asked for it on 2026-11-30 and answered the design questions the same day (below). It reuses the owner's earlier addon **Azeroth Guild Finder** (`../azeroth-guild-finder`, GPL-3.0, same owner, [ADR 0018](../adr/0018-reuse-azeroth-guild-finder-foundations.md)): its listing, editor, emblems, statistics and guild page are taken over and restyled in Accord's look ([ui-style §9](../specs/ui-style.md#9-le-regole-di-material-3-adr-0027)). The old repository stays as history. M20 comes after M19, so it ships as `v0.20.0`. **Order (owner, 2026-12-01):** M20.1–M20.5 are done in code with the switch off; the [Personal extra](M19-personal-extra.md) (M19.8–M19.15) and its release `v0.19.1` come next, and M20.6 follows `v0.19.1`. `v0.19.1` therefore carries the M20.1–M20.5 code with the switch `discovery` off. Guild security follows in [M21](M21-guild-security.md), and the applications in [M22](M22-guild-applications.md) (renumbered 2026-12-01).

**Switched off until complete.** Everything of M20 ships behind a new switch `discovery` in `AzerothAccord/Core/Features.lua`, which the last step turns on.

**Exit criterion:** in game, a character without a guild right-clicks a member of a guild that uses Accord. A side panel opens with the profile the officers chose, and nothing else of the guild is shown. The guild is then listed under *Discovered guilds*. Right-clicking a player whose guild has no Accord shows what the game gives and says that the guild does not use Accord.

## Owner's decisions (2026-11-30)

1. **The privacy rule stays.** "No data leaves the guild" ([ADR 0001](../adr/0001-client-only-addon-guild-only-data.md), [SPEC-00 §3](../specs/SPEC-00-vision-scope.md)) remains valid for everything Accord has today. M20 adds **new tabs of public information**, ported from Guild Finder; only what those tabs hold is public. Roster, notes, bank, likes and every other set stay private. A new ADR records this narrow exception.
2. **Only on request.** No public channel and no shared catalog of every guild: the profile is asked for by right-clicking a player and travels by addon whisper between the two clients. Guild Finder's hidden-channel catalog (`Net/Channel.lua`, `Data/Catalog.lua`, `Net/Sync.lua`) is **not** ported; OneForAll's public channel was refused by the server and then switched off once many players joined.
3. **Two tabs for the player without a guild:**
   - **Discover**, the guild of the player they asked about;
   - **Discovered guilds**, the guilds they asked about before, kept on their computer.
4. **No direct whisper from the profile.** The player looking for a guild cannot whisper the guild's members from the profile. Contact goes through the application of M22 (M21 before the renumbering of 2026-12-01), and the officers answer.
5. **Take everything useful from Guild Finder's sources**, rewrite the graphics in Accord's style, and leave the old repository as history.
6. **User friendly first.** Each new view gets an accessibility review: contrast, font size, keyboard, tooltips, small screens, clear empty states.

## M20.1 — Specification
- Branch: `step/m20-1-spec`
- Scope:
  - write a new SPEC-25 ("Scoperta delle gilde"), in Italian (first planned as SPEC-23, a number that went to Personal; SPEC-24 is Builds), covering:
    - the public profile: its fields, each one switched on or off by the officers, and its size;
    - who writes it (GM and officers, as the handbook);
    - the request (`GPROF`) and its answer by whisper, with rate limits per sender and per target;
    - what is shown when the target has no Accord (the game's guild name and `GetInspectGuildInfo` counts);
    - the right-click entry: `Menu.ModifyMenu` on the unit menus, [verify] on Forever because the dump has no `Menu` table, with fallbacks (`/accord guild <name>`, a button while a player is targeted);
    - the guild-less home and its two tabs;
    - what is never sent (roster, notes, names of members);
    - the traffic;
    - the accessibility rules of the new views;
  - write an ADR for the public-profile exception: only the public tabs leave the guild, only on request, only by whisper;
  - an inventory of the Guild Finder modules to port:
    - listing model and validation;
    - the editor steps;
    - emblems and tabard parts;
    - 7-day statistics;
    - the guild page;
    - filters reused for *Discovered guilds*;
  - and those not to port (channel, catalog, catalog sync, seed);
  - new SPEC-10 questions for what is still open, each with a proposed answer.
- Done when:
  - [x] SPEC-25 and the ADR are linked from their indexes; `tools/check_docs.py` passes. Done in M20.1: [SPEC-25](../specs/SPEC-25-guild-discovery.md), [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md), SPEC-10 R47–R49 and Q141–Q154 (each applied as proposed), Q127 answered as proposed (Personal opens without a guild).

## M20.2 — Public profile data
- Branch: `step/m20-2-profile-data`
- Spec: SPEC-25
- Scope:
  - the `gprofile` set, written by the GM and officers (authority as the handbook) and synced **inside the guild** with a summary kind of its own (never `"extra"`);
  - the fields ported from Guild Finder's listing: description, language, commitment, activities, schedule, classes and roles wanted, requirements, Discord, emblem;
  - a public on/off for each part, and the 7-day statistics as an option;
  - validation as Guild Finder's (no formatting codes, size limits).
- Done when:
  - [x] A member cannot write the profile; a switched-off part is never in the public answer. Done in M20.2: `Data/GuildProfile.lua` (the set `gprofile`, its summary `gp`, Guild Finder's validation, the parts and the closed list of `GuildProfile.Public`), `Data/GuildStats.lua`, `Data/ProfileEnums.lua`, `Data/Emblems.lua`, `Data/TabardParts.lua`, `Core/Normalize.lua`, all behind the switch `discovery` (off); `Tests/test_guild_profile.lua`; SPEC-10 Q155–Q158 applied as proposed.

## M20.3 — Profile editor for officers
- Branch: `step/m20-3-profile-editor`
- Spec: SPEC-25; ui-style §9
- Scope:
  - in Accord's Officers destination, the public-profile pages ported from Guild Finder's editor and restyled;
  - the emblem from the tabard, or designed;
  - a **live preview** of exactly what a player outside the guild will see;
  - an accessibility review of the pages.
- Done when:
  - [x] The preview matches the answer a test outsider receives, field by field. Done in M20.3: the page *Public profile* of the Officers destination (`UI/ProfileEditor.lua`, `UI/ProfileEditorModel.lua`), the emblem from the tabard or designed (`UI/Emblem.lua`, `UI/EmblemDesigner.lua`, `Media/emblem_*`), one revision per publication (`GuildProfile:Commit`), the draft on this computer, the accessibility review in SPEC-25 §11; `Tests/test_profile_editor.lua` compares the preview with the answer after CBOR and the receiver's validation; SPEC-10 Q159–Q164 applied as proposed.

## M20.4 — The discovery request
- Branch: `step/m20-4-request`
- Spec: SPEC-25
- Scope:
  - the right-click entry *Discover guild* on player menus (game world, chat, target), with the fallbacks of SPEC-25;
  - the `GPROF` whisper request and its answer from any online member running Accord, with rate limits;
  - a target without Accord: the game's guild information and "this guild does not use Accord";
  - no member names or private data in any answer.
- Done when:
  - [x] An outsider receives only the public parts; a flood of requests is refused; a target without Accord shows the game's information. Done in M20.4: `Net/Discovery.lua` (the request `GPROF`, its answer from the player asked, the limits of both sides, the answer made safe again, the game's information with the inspect), `UI/DiscoveryMenu.lua` (*Discover guild* through `Menu.ModifyMenu`, hooked again when `Blizzard_Menu` loads, and `/accord guild`), the guildless request in `Net/Transport.lua`, `Sync:Settled`, `Compat.Unit` and `Compat.Menu`, all behind the switch `discovery` (off); `Tests/test_discovery.lua` with a mock of the other players, the inspect and the menus (`Tests/mock/89_players.lua`) and a three-client simulation; SPEC-10 Q165–Q169 applied as proposed.

## M20.5 — Guild-less home: Discover and Discovered guilds
- Branch: `step/m20-5-guildless-home`
- Spec: SPEC-25; ui-style §9
- Scope:
  - Accord without a guild: a home with the two tabs **Discover** (the side panel of the last request, ported from Guild Finder's guild page, with requirements checked against the character) and **Discovered guilds** (a sortable list kept on this computer, with filters from Guild Finder's filter model);
  - no whisper buttons to guild members;
  - for the members of a guild, the same panel in read only on the guild's own profile (*This is what players outside the guild see*, *Not published*; SPEC-10 Q159);
  - an accessibility review.
- Done when:
  - [x] A discovered guild stays listed after a reload; the panel never offers to whisper a member. Done in M20.5: the guild-less home with its reduced rail (`UI/Shell.lua`: *Guilds*, *Personal*, *Settings*; the usual rail back on joining a guild), *Discover* (`UI/Discover.lua`, `UI/ProfilePanel.lua`, `UI/DiscoverModel.lua`: the profile with the requirements checked against the character and *They are looking for your class*, the target button, no whisper and no member's name), *Discovered guilds* (`UI/DiscoveredGuilds.lua`, `Data/Discovered.lua`: the persistent list in `AzerothAccordPersonalDB.discovered`, at most 100, Guild Finder's filters, sortable columns, *Remove* at the second click), the members' read-only *Public profile*, the accessibility review in SPEC-25 §11, all behind the switch `discovery` (off); `Tests/test_guildless_home.lua`; SPEC-10 Q173–Q180 applied as proposed.

## M20.6 — In-game check and `v0.20.0`
- Branch: `step/m20-6-release`
- When: after the Personal extra and `v0.19.1` (owner, 2026-12-01).
- Scope:
  - `docs/checklists/M20.md`, and the switch `discovery` turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [x] The checklist exists. Done in M20.6: [docs/checklists/M20.md](../checklists/M20.md) (the officers' editor and preview, the right-click entry, the `GPROF` request and answer and the fallback without Accord, the guild-less home, the members' page, nothing sent), with the questions marked **[verify]** (`Menu.ModifyMenu`, `GetInspectGuildInfo`, the tabard API, Housing Q157); the switch `discovery` is on.
  - [ ] The in-game checks pass and the owner tags `v0.20.0`. The release is prepared (changelog `0.20.0`, 2026-12-01); the in-game check is the owner's.

## M20.7 — The guild page ported from Guild Finder
- Branch: `step/m20-7-guild-page-port`
- When: after M22.1 and before M22.2, which puts the Apply button on this page (owner, 2026-12-02).
- Owner's decision (2026-12-02): the public guild page is a **port of Azeroth Guild Finder's guild page**, and only its graphics change. The colours become Accord's; the button shapes, the banners, the emblem and the logos stay as they are. No parchment. The functions stay those decided for Accord: no Whisper to members, no member's name, the Discord link only in a field to copy from.
- Scope:
  - the page (`UI/GuildPage.lua`, `UI/GuildPageModel.lua`) has Guild Finder's two pages. The left page holds the emblem with Guild Finder's metal frame, the name, the subtitle, the tags, the Apply slot (empty until M22.2), Contact, and *Listed since · Updated*. The right page has the banner with the *Looking for* card over it, then About, Activity, Members and Requirements;
  - Guild Finder's glossy pill buttons (`UI/Widgets/Gloss.lua`), drawn in Accord's theme tokens;
  - the six banners of Guild Finder's mockup art, drawn by `tools/make_banners.py` in their own colours. The default shows no picture, only the page's surface;
  - the profile field `bg` comes back (Q148). The officers' editor gets the banner gallery, with a Default tile, and its preview shows the banner;
  - the members' read-only *Public profile* page uses the same page.
- Done when:
  - [x] The Discover page and the members' *Public profile* draw Guild Finder's page in Accord's colours from the answer, with the chosen banner. Done in M20.7: `Tests/test_guild_page.lua` (the model builds every section from the answer, the `bg` validation with an unknown index drawn as the default, the record within 2560 B, no Whisper control, the gallery writing `bg`); SPEC-25 §3.1 and §9.2 updated; Q148 decided by the owner.
