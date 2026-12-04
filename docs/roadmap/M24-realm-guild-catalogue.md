# M24 — Realm guild catalogue

**Goal:** guilds that **choose** it are listed for every player without a guild who has Accord, on the same realm and faction, like Guild Finder's *Find a Guild*. The guild's officers announce a **summary** of its public profile on a **hidden channel**. Guildless players browse the summaries on the same page as their discovered guilds, with the same filters. A listing is shown as **not confirmed** until the game shows that its announcer is in that guild.

The owner opened the question in issue #530 (2026-12-03) and decided on 2026-12-04 to build it **before `v1.0.0`**. It amends [ADR 0035](../adr/0035-public-guild-profile-only-on-request-only-by-whisper.md), which had left the catalogue out on purpose: the amendment is [ADR 0043](../adr/0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md), and the design is [SPEC-25 §16](../specs/SPEC-25-guild-discovery.md#16-il-catalogo-delle-gilde-del-reame-m24) (Italian). M24 ships as `v0.24.0`, and then the owner tags `v1.0.0`.

**Switched off until complete.** It ships behind a new switch `catalog` in `AzerothAccord/Core/Features.lua`. That switch needs `discovery`, and the last step turns it on.

**Exit criterion:**
- In game, an officer turns on *List in the realm catalogue*.
- A character without a guild on the same realm and faction, who never met a member of that guild, sees it in *Find a guild* within an hour, marked *Not confirmed*.
- When that character targets the officer who announced it, the mark goes away.
- When the officer turns the switch off, the guild leaves the list at the viewer's next login.

## Owner's decisions (2026-12-04)

1. **Before v1.0.0.** M24 comes after M23, and `v1.0.0` after M24.
2. **The officers choose.** A guild is listed only by an officer switch, off by default.
3. **The rules of the project hold:**
   - no external links in the addon;
   - never through other addons;
   - no new player switch for sharing ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md)); an officer switch that is off by default is allowed;
   - no personal data in the repository.

The other choices are proposals, applied as written until the owner answers (SPEC-10 Q270–Q277).

## M24.1 — Specification
- Branch: `step/m24-1-catalogue-spec`
- Scope:
  - [SPEC-25 §16](../specs/SPEC-25-guild-discovery.md#16-il-catalogo-delle-gilde-del-reame-m24), covering:
    - the officer switch;
    - what is announced;
    - the channel, the message `GCAT`, rates, sizes and expiry;
    - trust, spam and confirmation;
    - privacy;
    - browsing and how it lives with *Discover guild*;
    - why Guild Finder's channel format is not reused;
    - the code and SavedVariables changes.
  - [ADR 0043](../adr/0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md), amending ADR 0035;
  - `GCAT` and the `CHANNEL` distribution in SPEC-02;
  - SPEC-10 Q270–Q277 and R59–R60;
  - this file, and the rows in `ROADMAP.md` and the roadmap index.
- Done when:
  - [x] The spec, the ADR and this file are linked from their indexes; `tools/check_docs.py` passes.

## M24.2 — The set `gcat` and the saved catalogue
- Branch: `step/m24-2-data`
- Depends on: M24.1
- Spec: SPEC-25 §16.2, §16.3, §16.6, §16.11
- Scope:
  - the switch `catalog` in `Core/Features.lua` (`REQUIRES = { "discovery" }`, off);
  - `Data/GuildCatalog.lua`:
    - the set `gcat` (record `catalog`, authority NET-12, `authorAny`, 10 revisions an hour, ≤ 128 B) and its own kind in `Sync.OWN` (`gc`, `gcb`, `sparse`);
    - `Summary` (the closed list of §16.3, only switched-on parts) and `CleanSummary`;
    - the personal catalogue `AzerothAccordPersonalDB.catalog` and `catalogHidden`, with the ages, the cap of 500 per realm and faction and the `confirmed` flag.
- Done when:
  - [ ] A summary built from a record with every field and every part off has only the Identity fields; a part switched on adds exactly its fields of §16.3.
  - [ ] The worst-case announcement is measured and is at most 512 B before compression; the measure is written in SPEC-25 §16.3.
  - [ ] `gcat` is accepted only from an officer of the receiver's roster; a client that does not know the set ignores it (simulator).
  - [ ] An entry read from the personal file is made safe again; an entry older than 30 days leaves; the cap keeps confirmed guilds first.
- Tests: `Tests/test_guild_catalog.lua`.
- Docs: SPEC-25 §16 (the measures), CHANGELOG.

## M24.3 — The channel
- Branch: `step/m24-3-channel`
- Depends on: M24.2
- Spec: SPEC-25 §16.4, §16.12
- Scope:
  - `Net/Channel.lua`, ported from Guild Finder's `Net/Channel.lua` with its origin noted at the top:
    - join, adopt, hide, move to the end and chat filters;
    - the limit of 10 channels;
    - refusals and retries;
    - listen-only mode;
    - leave when the character is no longer one who joins.
  - the `Compat` entries for the channel functions;
  - the `CHANNEL` distribution in `Net/Transport.lua`: the channel number read at each send, 1.2 s between two sends, never in the end-of-session queue, accepted only for `GCAT`;
  - the *Catalog* section of `/accord debug`.
- Done when:
  - [ ] With the mock client: a guildless character joins; an officer of a listed guild joins; a member does not join; an officer of an unlisted guild does not join.
  - [ ] With 10 channels, no join is asked, and one message is printed per session; a `/leave` is respected until the next login; five failures in a row stop the retries.
  - [ ] Any other message type on the channel is dropped; a failed send puts the client in listen-only mode.
- Tests: `Tests/test_channel.lua`.
- Real client: joining a permanent channel on Forever, hiding and moving it, the channel limit, addon messages on `CHANNEL` (left to M24.7).

## M24.4 — Announcements
- Branch: `step/m24-4-announce`
- Depends on: M24.3
- Spec: SPEC-25 §16.5, §16.6, §16.7
- Scope: `Net/CatalogNet.lua`, the message `GCAT`:
  - `ann` on the turn of 60 ± 15 minutes, with suppression between the officers of a guild;
  - `ann` after a change, and in answer to an `ask` at most once every 30 minutes per guild;
  - `del` when the switch goes off or the profile is taken back;
  - receiving, with the limits of §16.6: one guild per sender a day, 6 announcements an hour, quarantine;
  - confirmation from units (target, mouseover, group) against the announcers heard this session;
  - the traffic simulator `Tests/test_catalog_sim.lua`.
- Done when:
  - [ ] With 5 officers of one guild online, the channel carries about one announcement an hour for that guild, not five.
  - [ ] A sender that announces a second guild within 24 hours is ignored, and its unconfirmed guilds are hidden.
  - [ ] A `del` from a sender that never announced the guild is ignored.
  - [ ] Nothing of a switched-off part, and no name, is in any message.
  - [ ] The simulator, with 100 listed guilds and 50 guildless players, measures the channel's B/min and each officer's B/min against SPEC-25 §16.6; the numbers are written in the spec.
- Tests: `Tests/test_catalog_net.lua`, `Tests/test_catalog_sim.lua`.

## M24.5 — Find a guild
- Branch: `step/m24-5-browse`
- Depends on: M24.4
- Spec: SPEC-25 §16.8, §16.9, §11
- Scope:
  - *Discovered guilds* becomes **Find a guild**: discovered and listed guilds in one list, the segment *All · Discovered · Listed*, the labels *Listed* and *Not confirmed*;
  - the guild page drawn from a summary, with **Load full profile** (`GPROF` to the announcer heard this session, the name never shown);
  - *Remove* hides a listed guild for 30 days;
  - the empty states;
  - the row *Guild catalogue* in *What I share* (only without a guild);
  - the new texts in the nine locale tables;
  - the icons `campaign` and `warning` for the new uses, added in `docs/specs/ui-icons.md`.
- Done when:
  - [ ] A guild both discovered and listed has one row, with the discovered copy.
  - [ ] A listed-only guild opens with the summary; *Load full profile* puts the answer in the discovered guilds; *Apply* shows only on the full profile.
  - [ ] Every filter keeps working on rows of both kinds.
  - [ ] The accessibility review of §11 is in the PR.
- Tests: `Tests/test_discovery.lua` (or a new file for the page model), `Tests/test_locales.lua`, `Tests/test_icon_rules.lua`.
- Docs: wiki page *Guild Discovery* (Find a guild), CHANGELOG.

## M24.6 — The officers' switch
- Branch: `step/m24-6-officer-switch`
- Depends on: M24.5
- Spec: SPEC-25 §16.2
- Scope:
  - *List in the realm catalogue* on the *Publish* page of the public profile editor:
    - off by default;
    - enabled only with the profile published;
    - its tooltip says what is announced, to whom, and that the officers' characters are seen in the channel;
  - writing `gcat`, and joining or leaving the channel on every officer's client when the record changes;
  - the new texts in the nine locale tables.
- Done when:
  - [ ] Switching on makes the officer's client join and announce within 30 s.
  - [ ] Switching off sends `del`, and every officer's client leaves the channel when it receives the record.
  - [ ] Taking the profile back has the same effect as switching off.
- Tests: `Tests/test_profile_editor.lua`, `Tests/test_catalog_net.lua`.
- Docs: wiki page *Guild Discovery* (the officers' part), CHANGELOG.

## M24.7 — In-game check and `v0.24.0`
- Branch: `step/m24-7-release`
- Scope:
  - `docs/checklists/M24.md`, from SPEC-25 §16.12 and the exit criterion;
  - the switch `catalog` turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [ ] The checklist exists.
  - [ ] The in-game checks pass and the owner tags `v0.24.0`.
  - [ ] Then the full release check runs, with the full tests and CI green, and the owner tags `v1.0.0`.
