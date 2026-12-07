# M24 — Realm guild catalogue

**Goal:** guilds that **choose** it enter the guild list of players without a guild **by proximity**. When a guildless player with Accord meets a member with Accord of such a guild (target, mouseover, party or raid), their client asks the member for the guild's public profile on its own, peer to peer. It uses the same whisper request as *Discover guild*. There is no channel and no announcement. The guilds found this way show on *Find a guild* (until now *Discovered guilds*), with the same filters.

The owner opened the question in issue #530 (2026-12-03) and decided on 2026-12-04 to build it **before `v1.0.0`**. The first design used a hidden channel ([ADR 0043](../adr/0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md)). The owner's answers the same day replaced it with proximity: [ADR 0044](../adr/0044-realm-guild-catalogue-by-proximity-no-channel.md), [SPEC-25 §16](../specs/SPEC-25-guild-discovery.md#16-il-catalogo-delle-gilde-del-reame-m24) (Italian). M24 ships as `v0.24.0`, and then the owner tags `v1.0.0`.

**Switched off until complete.** It ships behind a new switch `catalog` in `AzerothAccord/Core/Features.lua`. That switch needs `discovery`, and the last step turns it on.

**Exit criterion:**
- In game, an officer turns on *List in the realm catalogue*.
- A character without a guild, of the same faction, moves the mouse over a member of that guild who has Accord, without a right-click. Within a few seconds the guild is in *Find a guild* under *Catalogue*.
- The same character moving the mouse over another member of that guild within the next 24 hours sends nothing.
- A guild that did not turn the switch on never enters on its own.

## Owner's decisions (2026-12-04)

1. **Before v1.0.0.** M24 comes after M23, and `v1.0.0` after M24.
2. **The officers choose.** A guild is listed only by an officer switch, off by default, saved in a new set `gcat` (Q270).
3. **Nobody announces and there is no channel** (Q271; Q272, Q276 and Q277 no longer apply).
4. **By proximity, peer to peer** (Q273):
   - a guildless player who meets a guild member with Accord asks for the guild if it is not in their list;
   - a guild already in the list is updated at most once a day, then sleeps for 24 hours;
   - "meeting" is target, mouseover, party or raid, never nameplates.
5. **No limit** on the number of guilds and no expiry, only the faction (Q273).
6. **Apply only from the full profile** (Q274). Every copy found by proximity is already full.
7. **The page is *Find a guild*,** with *All · Discovered · Catalogue* (Q275).
8. **The rules of the project hold:**
   - no external links in the addon;
   - never through other addons;
   - no new player switch for sharing ([ADR 0031](../adr/0031-no-player-switches-for-features-and-sharing.md));
   - no personal data in the repository.

9. **The details** (Q278, the same day):
   - at least 5 s between two automatic requests, one at a time, outside the right-click limits;
   - an automatic answer is kept only with `c = 1`;
   - the logo only when the page opens (replaced in M24.5 by Q279: only when the player presses **Load full profile**);
   - no toast for a new guild, only *N new guilds since you last looked* on the page;
   - a removed guild does not come back on its own.

## M24.1 — Specification
- Branch: `step/m24-1-catalogue-spec`, then `step/m24-1-proximity` (the owner's answers)
- Scope:
  - SPEC-25 §16, covering:
    - the officer switch;
    - when an automatic request leaves;
    - who answers;
    - *Find a guild*;
    - trust, privacy and traffic;
    - the code and SavedVariables changes.
  - ADR 0043, then ADR 0044, which supersedes it and amends ADR 0035;
  - the `GPROF` flags in SPEC-02;
  - SPEC-10 Q270–Q278 and R59–R60;
  - this file, and the rows in `ROADMAP.md` and the roadmap index.
- Done when:
  - [x] The spec, the ADRs and this file are linked from their indexes; `tools/check_docs.py` passes.

## M24.2 — The set `gcat` and the list without a cap
- Branch: `step/m24-2-data`
- Depends on: M24.1
- Spec: SPEC-25 §16.2, §16.6, §16.11
- Scope:
  - the switch `catalog` in `Core/Features.lua` (`REQUIRES = { "discovery" }`, off);
  - `Data/GuildCatalog.lua`: the set `gcat` (record `catalog`, authority NET-12, `authorAny`, 10 revisions an hour, ≤ 128 B), its own kind in `Sync.OWN` (`gc`, `gcb`, `sparse`), and `GuildCatalog:Listed()`;
  - `Data/Discovered.lua`:
    - no `MAX`;
    - the new fields `cat`, `asked` and `hidden`;
    - old entries stay valid.
- Done when:
  - [x] `gcat` is accepted only from an officer of the receiver's roster; a client that does not know the set ignores it (simulator).
  - [x] 1,000 discovered guilds are kept and read back safely; an entry without the new fields is still valid.
- Done as: the cap of 100 leaves only while `catalog` is on, so a release before M24.7 behaves as M20 (SPEC-25 §16.13). *Remove* hiding a guild stays in M24.5.
- Tests: `Tests/test_guild_catalog.lua`, `Tests/test_discovery.lua`.
- Docs: CHANGELOG.

## M24.3 — Automatic requests from units
- Branch: `step/m24-3-proximity`
- Depends on: M24.2
- Spec: SPEC-25 §16.4
- Scope: `Discovery:Auto(unit)` in `Net/Discovery.lua`:
  - the events `PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT` and `GROUP_ROSTER_UPDATE`;
  - the unit checks: another player, the same faction, a guild given by the game;
  - the guild not in the list, or older than 24 hours and not asked in 24 hours;
  - one request at a time, at least 5 s apart;
  - the 24-hour sleep kept in the personal file;
  - never in combat, during boss silence, inside an instance with the pause on, or in a guild;
  - `a = 1` in the `ask`; automatic requests outside the manual limits;
  - the *Discovery* section of `/accord debug` (counts only).
- Done when:
  - [x] Mouseover of two members of one guild sends one request; a third one within 24 hours sends none.
  - [x] A guild with no answer sleeps 24 hours; the sleep survives a reload.
  - [x] Twenty guilds met within a second leave one by one, at least 5 s apart, and a manual right-click still works meanwhile.
  - [x] No request goes to the other faction, to a nameplate, or from a character in a guild.
- Done as (SPEC-25 §16.14): no name is queued. When a request ends, the units still there (target, mouseover, group) are looked at again, so a raid's guilds leave one by one; a guild no longer shown is asked at its next meeting. Also never in the first 30 s after login or while the client blocks messages.
- Tests: `Tests/test_discovery.lua` (or a new `Tests/test_catalog_auto.lua`).
- Real client: `UPDATE_MOUSEOVER_UNIT` and `GetGuildInfo("mouseover")` for other guilds (left to M24.7).

## M24.4 — Who answers
- Branch: `step/m24-4-answer`
- Depends on: M24.3
- Spec: SPEC-25 §16.3, §16.5, §16.7
- Scope:
  - the answerer replies to an `ask` with `a = 1` only with `gcat` on and a published profile, with `c = 1`, and stays silent otherwise; its limits of §6.3 do not change;
  - the asker keeps an automatic answer only with `c = 1` (Q278), marks it `cat`, and checks the guild name against the unit;
  - the logo is not asked automatically.
- Done when:
  - [x] A guild without `gcat` never enters the list on its own, also when the member runs an older Accord that ignores `a` (simulated).
  - [x] An answer of another guild than the unit's is dropped.
  - [x] A simulator with 200 guilds in a capital measures the asker's and the answerers' bytes against SPEC-25 §16.9; the numbers are written in the spec.
- Done as (SPEC-25 §16.15): a kept automatic answer also gives *Apply* its contact; a right-click that overtakes an automatic request takes its answer. Left to M24.5: how the logo is asked when the page opens (no member's name is kept, and a member sends it only within 60 s of its answer), and the *No answer* a right-click gets within 10 minutes of an automatic answer.
- Tests: `Tests/test_discovery.lua`, `Tests/test_catalog_auto.lua`.
- Docs: CHANGELOG, SPEC-25 §16.9 and §16.15.

## M24.5 — Find a guild
- Branch: `step/m24-5-browse`
- Depends on: M24.4
- Spec: SPEC-25 §16.6, §16.8, §11
- Scope:
  - *Discovered guilds* becomes **Find a guild**: the segment *All · Discovered · Catalogue*, the label *Catalogue* with `campaign`, and the line *N new guilds since you last looked*;
  - *Remove* hides a guild until the player asks for it by right-click;
  - no logo in the list for a guild that arrived on its own, and **Load full profile** on its page to load it (owner, 2026-12-04, Q279; nothing is asked when a page opens);
  - a right-click within 10 minutes of an automatic answer shows what just arrived (owner, 2026-12-04, Q280);
  - the empty states;
  - the row *Guild catalogue* in *What I share* (only without a guild);
  - the new texts in the nine locale tables;
  - the icon use added in `docs/specs/ui-icons.md`.
- Done when:
  - [x] Every filter works on both kinds of rows; the segment shows the right rows.
  - [x] A removed guild does not come back on its own; a right-click brings it back.
  - [x] The accessibility review of §11 is in the PR.
- Done as (SPEC-25 §16.16): all behind `catalog`; the page opening asks nobody; *Load full profile* shows only when the last answer named a logo not held.
- Tests: `Tests/test_find_guild.lua`, `Tests/test_locales.lua`, `Tests/test_icon_rules.lua`.
- Docs: the wiki page *Guild Discovery*, CHANGELOG.

## M24.6 — The officers' switch
- Branch: `step/m24-6-officer-switch`
- Depends on: M24.5
- Spec: SPEC-25 §16.2
- Scope:
  - *List in the realm catalogue* on the *Publish* page of the public profile editor: off by default, enabled only with the profile published, and a tooltip that says what it means;
  - writing `gcat`;
  - the new texts in the nine locale tables.
- Done when:
  - [x] Switching on makes every member's client answer automatic requests once it has the record.
  - [x] Switching off, or taking the profile back, makes them stay silent again.
- Done as (SPEC-25 §16.17): the switch is saved at once, apart from the draft; a taken-back profile keeps the choice, shown on a disabled switch.
- Tests: `Tests/test_profile_editor.lua`, `Tests/test_guild_catalog.lua`.
- Docs: the wiki page *Guild Discovery* (the officers' part), CHANGELOG.

## M24.7 — In-game check and `v0.24.0`
- Branch: `step/m24-7-release`
- Scope:
  - `docs/checklists/M24.md`, from SPEC-25 §16.12 and the exit criterion;
  - the switch `catalog` turned on;
  - the wiki and both READMEs up to date.
- Done when:
  - [x] The checklist exists: [docs/checklists/M24.md](../checklists/M24.md), with the switch `catalog` on and the wiki and READMEs up to date.
  - [x] `v0.24.0` is published as a **pre-release** on 2026-12-06, before the in-game checks, with the fixes for the 2 fps freeze (owner, 2026-12-04). It is not folded into `v1.0.0`.
  - [ ] The in-game checks of M24 and of [docs/checklists/release.md](../checklists/release.md) pass. **Claude cannot run them: they stay open.**
  - [ ] ~~Then the full release check runs and `v1.0.0` is tagged.~~ Moved after M25 (owner, 2026-12-07): the sync v2 protocol break must come before v1, see [M25](M25-sync-v2.md).
- Before `v1.0.0`: the full test run found an arrow in the *What is new* line of the officers' switch, replaced (the game's fonts do not have it).
