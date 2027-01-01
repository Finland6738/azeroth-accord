# Azeroth Accord

![Azeroth Accord: guild life on WoW Forever, in one window (design preview)](docs/curseforge/00-header.jpg)

<sub>*Design preview, not a screenshot: drawn by the project's own tools from the addon's layout and texts, with invented
players and original art.*</sub>

[![Release](https://img.shields.io/github/v/release/Finland6738/azeroth-accord?sort=semver)](https://github.com/Finland6738/azeroth-accord/releases/latest)
[![Licence: GPL-3.0](https://img.shields.io/badge/licence-GPL--3.0-blue)](LICENSE)
[![WoW Forever, Interface 16001](https://img.shields.io/badge/WoW%20Forever-Interface%2016001-8a5cf6)](docs/adr/0002-wow-forever-target-and-api-dump.md)
[![6,203 offline tests](https://img.shields.io/badge/offline%20tests-6%2C203-2ea44f)](#testing)
[![25 interface languages](https://img.shields.io/badge/interface-25%20languages-8a5cf6)](docs/wiki/Languages.md)

**Know who can help. Plan together. Keep it in the guild.**

Azeroth Accord is a guild addon for **World of Warcraft: Forever**. It adds an *Accord* tab to the guild window, with an
extended roster, the recipes every member can craft, the guild bank readable from anywhere, events with sign-ups and
line-ups, and the builds the officers recommend. The game gives an addon only part of this, so members' addons share the
rest with each other. Shared values are labelled with their source and, when it is known, their age, and the data carried
between members is signed by the player who wrote it. There is no server, no internet access and no telemetry; apart from a public guild
page that officers can choose to show, what the addon shares stays in your guild.

[User manual](https://github.com/Finland6738/azeroth-accord/wiki) · [Installation](#installation) ·
[Architecture](#architecture-at-a-glance) · [Specification](docs/specs/README.md) · [Decisions](docs/adr/README.md) ·
[Roadmap](ROADMAP.md) · [Changelog](CHANGELOG.md)

> [!IMPORTANT]
> The latest release is **`v1.0.4`**. It is tested offline, and **no in-game checklist has been completed yet**: expect
> problems and please [report them](https://github.com/Finland6738/azeroth-accord/issues). What is proven and what is not
> is in [Status](#status).

## Contents

- [A tour of the interface](#a-tour-of-the-interface) · [Features](#features)
- [Installation](#installation) · [Quick start](#quick-start) · [User manual](#user-manual)
- [Status](#status)
- [Engineering](#engineering): [architecture](#architecture-at-a-glance), [where a value comes from](#where-a-value-comes-from),
  [who wrote it](#who-wrote-it-who-carries-it-who-may-write-it), [the game's API](#one-door-to-the-game),
  [privacy](#private-by-design), [testing](#testing), [budgets](#performance-budgets), [method](#how-the-work-is-run)
- [Development](#development) · [Contributing](#contributing) · [Licence](#licence) · [Credits](#credits)

## A tour of the interface

![Eleven pages of Azeroth Accord one after the other: roster, member card, recipes, guild bank, events, builds, bonds, characters and themes (design preview)](docs/curseforge/09-tour.gif)

*Design previews, not screenshots: drawn from the interface of `v1.0.1` with invented characters and items
([ADR 0019](docs/adr/0019-design-previews-original-art-invented-data.md)). [See the whole gallery](docs/specs/mockups/previews/README.md).*

## Features

<table>
<tr>
<td width="50%" valign="top">

![The guild roster with roles, ranks, professions and who runs Accord right now (design preview)](docs/curseforge/01-overview.jpg)

**Guild roster.** Every member with level, zone, rank, both professions and role, sortable, filterable and grouped by
player. A dot says whose Accord is running and up to date. Members without the addon show only what the game tells.
[More](docs/wiki/Guild-Roster.md)

</td>
<td width="50%" valign="top">

![A member card with professions, the other characters of the same account, contacts and likes (design preview)](docs/curseforge/02-member-card.jpg)

**Member card.** A player's professions, contacts and other characters on one card, with a label for the source and the
age of each value. An alt appears after it has logged in once with the addon; the list of alts cannot be hidden.
[More](docs/wiki/Guild-Roster.md)

</td>
</tr>
<tr>
<td width="50%" valign="top">

![The guild's recipes of one profession and who can craft each of them (design preview)](docs/curseforge/03-recipes.jpg)

**Who can craft it?** Every recipe of a profession, with the characters who know it, online ones first, and a craft order
from the same row. A crafter opens each profession window once so that the addon can read the recipes.
[More](docs/wiki/Professions-and-Recipes.md)

</td>
<td width="50%" valign="top">

![The contents of the guild bank with a request button on each item (design preview)](docs/curseforge/04-guild-bank.jpg)

**Guild bank from anywhere.** What each tab held at the last visit of any member with the addon, the merged log, the
donations, and requests that officers approve. Accord never moves an item or gold: the hand-over happens in the game.
[More](docs/wiki/Guild-Bank.md)

</td>
</tr>
<tr>
<td width="50%" valign="top">

![A guild event with its sign-ups by role and the line-up (design preview)](docs/curseforge/05-guild-events.jpg)

**Events.** Official events and members' runs: sign up with a character and a role, see your place or the reserve, and
let the organiser set the line-up. Events live in Accord, not in the game's calendar, so only members with the addon see
them. [More](docs/wiki/Events.md)

</td>
<td width="50%" valign="top">

![A talent build drawn as three talent trees, chosen by class and content (design preview)](docs/curseforge/06-builds.jpg)

**Guild builds.** Talent trees, gear, stat priorities and guides that officers write for each class and for raids, PvP
and questing, with the items you already own marked. Accord never changes your talents or equips an item.
[More](docs/wiki/Guild-Builds.md)

</td>
</tr>
<tr>
<td width="50%" valign="top">

![A map of which guild members play together (design preview)](docs/curseforge/07-bonds.jpg)

**Who plays with whom.** Anonymous likes, and an index of how many different guildmates a player really groups with. It
measures breadth, not skill. Members see their own index only; other people's, and this map, are for officers.
[More](docs/wiki/Likes-and-Social-Index.md)

</td>
<td width="50%" valign="top">

![All the characters of one account with gold, bags and professions (design preview)](docs/curseforge/08-characters.jpg)

**All your characters.** Gold, bags, bank, mail, cooldowns and lockouts of the whole account, with one search over
everything you own. It stays on your computer, except your average item level and the cooldowns you choose to share.
[More](docs/wiki/Personal.md)

</td>
</tr>
</table>

Also: an [Action Center](docs/wiki/Action-Center.md) with everything that waits for you, [announcements](docs/wiki/Announcements.md)
and [polls](docs/wiki/Polls.md), a [group finder](docs/wiki/Groups.md) for the guild only, a [handbook](docs/wiki/Guild-Handbook.md),
[guild quests](docs/wiki/Quests.md), a [shared blacklist](docs/wiki/Guild-Blacklist.md)
with the author's name on every note, [public guild pages](docs/wiki/Guild-Discovery.md) with
[applications](docs/wiki/Guild-Applications.md) for players without a guild, and the officers'
[security page](docs/wiki/Guild-Security.md), which observes and suggests but never acts.

## Installation

You need **World of Warcraft: Forever** (client `1.60.1`). Everything a member shares appears only for guildmates who also
use the addon.

1. Download the zip of the [latest release](https://github.com/Finland6738/azeroth-accord/releases/latest).
2. Extract the `AzerothAccord` folder into `<WoW folder>/_forever_/Interface/AddOns/`.
3. Start the game, check that the addon is enabled under *AddOns*, then open the guild window and its **Accord** tab, or
   type `/accord`.

Coming from `v0.30.0` or older? `v1.0.0` changed how members' addons talk to each other: the whole guild updates together
and its shared data start from zero. Read [Installation](docs/wiki/Installation.md) and
[Bringing the old data over](docs/wiki/Bringing-Over.md) first.

## Quick start

| Command | What it does |
|---|---|
| `/accord` | Opens the panel (`/acc` works too) |
| `/accord demo` | Fills every page with an invented guild: nothing is sent or saved |
| `/accord roster` | The members, their professions and their alts |
| `/accord professions` | The guild's recipes and who can craft them |
| `/accord bank` | The guild bank, its log and the requests |
| `/accord events` | The guild's events and your sign-ups |
| `/accord inbox` | The Action Center: what waits for you |
| `/accord builds` | The talent trees and the officers' builds |
| `/accord settings` | Language, theme, notices and *What I share* |
| `/accord debug` | A report to paste in an issue, without names |
| `/accord help` | Every command |

[All the commands](docs/wiki/Commands.md).

## User manual

The manual is the [wiki](https://github.com/Finland6738/azeroth-accord/wiki), published from [`docs/wiki/`](docs/wiki/Home.md).

- **Start here:** [Interface tour](https://github.com/Finland6738/azeroth-accord/wiki/Interface-Tour) ·
  [Commands](https://github.com/Finland6738/azeroth-accord/wiki/Commands) ·
  [Settings](https://github.com/Finland6738/azeroth-accord/wiki/Settings) ·
  [Languages](https://github.com/Finland6738/azeroth-accord/wiki/Languages) ·
  [FAQ](https://github.com/Finland6738/azeroth-accord/wiki/FAQ)
- **What to know first:** [Privacy](https://github.com/Finland6738/azeroth-accord/wiki/Privacy) ·
  [Limits](https://github.com/Finland6738/azeroth-accord/wiki/Limits) ·
  [Troubleshooting](https://github.com/Finland6738/azeroth-accord/wiki/Troubleshooting)
- **For the guild:** [Events](https://github.com/Finland6738/azeroth-accord/wiki/Events) ·
  [Groups](https://github.com/Finland6738/azeroth-accord/wiki/Groups) ·
  [Guild bank](https://github.com/Finland6738/azeroth-accord/wiki/Guild-Bank) ·
  [Professions](https://github.com/Finland6738/azeroth-accord/wiki/Professions-and-Recipes) ·
  [Handbook](https://github.com/Finland6738/azeroth-accord/wiki/Guild-Handbook)
- **For officers:** [Your key](https://github.com/Finland6738/azeroth-accord/wiki/Your-Key) ·
  [Applications](https://github.com/Finland6738/azeroth-accord/wiki/Guild-Applications) ·
  [Guild security](https://github.com/Finland6738/azeroth-accord/wiki/Guild-Security) ·
  [Two versions in one guild](https://github.com/Finland6738/azeroth-accord/wiki/Two-Versions)

## Status

**Latest release:** [`v1.0.4`](https://github.com/Finland6738/azeroth-accord/releases/tag/v1.0.4), 2026-12-28, the fourth fix
release of [`v1.0.0`](https://github.com/Finland6738/azeroth-accord/releases/tag/v1.0.0) (2026-12-26).

> [!WARNING]
> `v1.0.0` to `v1.0.4` were published **before** their checks in the game. Earlier versions ran in the author's own client,
> which is how some real defects were found and fixed, but none of the [in-game checklists](docs/checklists) has been
> completed. Offline tests imitate the game; they do not prove how the real client behaves.

| Item | Offline tests | Real game |
|---|---|---|
| Pages, commands and saved data | Yes, on a mock client | Not checked page by page |
| Sync engine (new in `v1.0.0`) | Yes, with up to 50 simulated clients | No completed check |
| Cost of a signature check | Yes | Measured in the client: 15.2 ms, done in small steps |
| Traffic between members | Simulated, five seeds for each case | Not measured for this engine |
| Guild events and shared blacklist (new in `v1.0.0`) | Yes | Not tried |
| Guild of 1,000 members | Yes, one crowded guild | Not tried |
| 25 languages | Complete tables, layout measured | The 16 newest are first translations, not read by native speakers |
| Auction house page | Yes | Switched off, planned for `v1.1.0` ([#880](https://github.com/Finland6738/azeroth-accord/issues/880)) |

**What that means in practice**

- Back up your `SavedVariables` folder before you update, and expect defects in pages that depend on what the game answers.
- The guild must be on `v1.0.0` or newer together: older versions exchange nothing with it.
- Nothing irreversible is done for you: Accord does not move gold or items, change talents, or remove a member by itself.
  A like, on the other hand, cannot be taken back, by design.
- Some limits are missed and written down: see [Performance budgets](#performance-budgets). The open questions and the
  known risks are in [SPEC-10](docs/specs/SPEC-10-risks-open-questions.md).

## Engineering

The constraint that shapes everything: **an addon has no server and cannot reach the internet**. It can only send short
messages to other players, not at all in some places, and it shares one thread with the game's picture. So a guild's data
has to live on its members' computers, travel through people who may be modified clients, survive long absences, and cost
almost nothing per frame.

### Architecture at a glance

```mermaid
flowchart LR
    Engine["Engine<br/>versions, keys, rights"]
    Store["Net/Store<br/>rules of each data set"]
    Data["Data<br/>feature modules"]
    Exec["Core/Executor<br/>work in small slices"]
    Game["WoW Forever client"]
    Bus["Core/Bus<br/>internal events"]
    Compat["Core/Compat<br/>guarded API calls"]
    Wire["Engine/Wire<br/>addon messages"]
    UI["UI<br/>pages and their models"]
    Vault[("Saved files")]
    Gate["Engine/Gate<br/>checks what arrives"]
    Mates["Guildmates' addons"]

    Data --> Bus --> UI
    Exec -.-> Engine
    Exec -.-> Data
    Engine --> Wire <--> Mates
    Game --> Compat --> Data
    Data <--> Store <--> Engine
    Vault <--> Engine
    Wire --> Gate --> Engine
```

- **Layers.** Modules talk through an internal event bus, and each page keeps its model apart from its drawing, so the
  models are tested without a screen ([SPEC-01](docs/specs/SPEC-01-platform-architecture.md)).
- **Size.** 358 Lua files and about 165,000 lines, data tables included, plus 25 language tables of 6,211 texts. The sync engine has a size limit
  of its own, 12,000 lines with everything it needs, and is at 11,997
  ([SPEC-29 §7.2](docs/specs/SPEC-29-sync-engine.md#72-simpler-measured)).
- **Feature switches.** Code that lands before its milestone is complete stays behind a switch in
  [`Core/Features.lua`](AzerothAccord/Core/Features.lua): while it is off, the client writes and shows
  nothing of the feature, but it may pass on the records of others ([SPEC-29 §6.5](docs/specs/SPEC-29-sync-engine.md#65-the-facade-todays-calls-m301)).
- **Saved data.** Guild data, the signed versions, diagnostics and the account's own characters are separate files with
  schema versions ([ADR 0011](docs/adr/0011-embedded-ace3-savedvariables-and-schema-versions.md)). The file of your own
  characters is never sent.
- **Libraries.** Ace3, LibDataBroker, LibDBIcon and, for the long messages and the background work, *Comm* and *Jobs* of
  [`azeroth-lib`](https://github.com/Finland6738/azeroth-lib), pinned to a version and never committed
  ([third-party notices](docs/third-party.md)).

### Where a value comes from

A guild addon mixes facts from the game with things other people's computers said. Accord keeps the two apart: the game's
own data always wins ([ADR 0010](docs/adr/0010-native-data-first-shared-data-as-fallback.md)), and a small label tells the
source of what is shown, for example on the member card ([SPEC-11 §1](docs/specs/SPEC-11-data-trust.md#1-provenance-labels-m72)).

| Label | Meaning | Example |
|---|---|---|
| `game` | Read from the game now | A member's level or rank |
| `3 d ago` | Shared by another player's addon; last changed three days ago | A guildmate's recipes |
| `guildmate` | Shared by another player's addon, with no date | A shared value without a time |
| `your data` | Read from your own character | Your own professions |
| `public note` | Declared in the member's public note; Accord cannot check it | *main: Brynn* |

### Who wrote it, who carries it, who may write it

The sync engine ([ADR 0048](docs/adr/0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md),
[SPEC-29](docs/specs/SPEC-29-sync-engine.md)) answers these as three separate questions:

- **Who wrote it?** A version of a record never changes, and each computer signs the lists of its own valid versions
  with Ed25519. One signature covers a whole list, not one record, because a check costs 15 ms in the game.
- **Who carries it?** Anybody. A guildmate can pass on the data of somebody who is offline without gaining any authority.
- **Who may write it?** The guild's roster of now decides. A change by a former officer needs a present officer to confirm it.

Everything that arrives goes through [one gate](AzerothAccord/Engine/Gate.lua), which checks shape, need, signature, key,
list and right, in that order, before anything is stored. A signature proves which key wrote a record, not that its content
is true.

### One door to the game

Calls to the game's API go through [`Core/Compat.lua`](AzerothAccord/Core/Compat.lua), which turns a missing, failing or
hidden answer into "unknown" instead of an error. [`test_compat.lua`](Tests/test_compat.lua) and
[`test_states.lua`](Tests/test_states.lua) take APIs away and check that one feature stops and the addon does not.

It is a rule of review, not yet a test: no check searches for calls outside that file, and a few exist, such as sending
addon messages and the compression used by the engine.

### Private by design

- **Guild only.** Messages use the guild channel, the officer channel and whispers between addons
  ([ADR 0001](docs/adr/0001-client-only-addon-guild-only-data.md)).
- **Narrow exceptions, all written down.** A guild's public page, whose parts the officers choose
  ([ADR 0035](docs/adr/0035-public-guild-profile-only-on-request-only-by-whisper.md)), an optional guild catalogue
  ([ADR 0044](docs/adr/0044-realm-guild-catalogue-by-proximity-no-channel.md)), and an application that a player without a
  guild sends ([ADR 0038](docs/adr/0038-guild-applications-through-a-discovered-member-to-the-officers.md)).
- **You can read what you share.** *Settings → What I share* lists it. Some things, such as the list of your characters in
  the guild, are always shared: the addon says so instead of offering a switch
  ([ADR 0031](docs/adr/0031-no-player-switches-for-features-and-sharing.md)).
- **Reports without names.** [`test_report.lua`](Tests/test_report.lua) fills a guild with names and checks that none reaches
  the `/accord debug` report.
- **Observe and suggest, never act.** The officers' tools show facts and leave every decision to a person
  ([ADR 0023](docs/adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md)).

### Testing

There are **6,203 tests in 275 files**. They run the real addon code under Lua 5.1, outside the game, on a
[mock client](Tests/mock) that imitates the game's API ([ADR 0016](docs/adr/0016-offline-tests-with-lupa-and-a-mock-client.md)).

- **Last full run:** 5,969 tests, none failed, on 2026-12-26, on the code of `v1.0.0`. Since then only the test files that a
  change touches are run, by hand, and each pull request says which ones. No GitHub workflow runs the tests
  ([ADR 0014](docs/adr/0014-automatic-rules-ci-docs-rule-wiki-sync.md)).
- **A guild in one process.** The [network simulator](Tests/sim/sim.lua) runs up to 20 complete copies of the addon on one
  clock, with delay, lost messages, logouts and logins. The sync engine alone is measured with
  [50 clients](Tests/test_engine_traffic.lua).
- **Random histories.** [`test_engine_validity.lua`](Tests/test_engine_validity.lua) invents 300 histories per run, with
  crashes, copied computers, old backups and demotions, and checks that no data is lost and nothing deleted comes back. Each
  rule is also switched off, to prove that the test would notice.
- **Published examples.** The signatures are checked against RFC 8032 and a second implementation
  ([`test_ed25519.lua`](Tests/test_ed25519.lua)).
- **Checks that stop a change.** A pull request that touches the addon without its changelog and documentation fails the
  *Docs rule*; `check_docs.py` refuses broken links, unlisted decisions and personal data; the release workflow refuses a
  package with the wrong contents.

### Performance budgets

Every number is measured offline, on a mock client or in the simulator. None is a promise about the real game.

| What | Budget | Measured when set |
|---|---|---|
| Background work in a frame, out of combat | 2 ms | Enforced by [`Executor`](AzerothAccord/Core/Executor.lua) |
| Background work in a frame, in combat | 0 ms | Enforced by the same |
| Sent by each client while people come and go, average | 500 B/min | 235 to 460, by scenario; one run of 15 reached 513 |
| Sent by each client at rest, average | 100 B/min | 1.5 |
| A change reaches everybody, 1% of messages lost | 99% in 3 min | 99% in 95 s |
| One login while the whole guild logs in | 10 KB | 2.9 KB |
| Saved guild file, 1,000 members, 400 with the addon | 8 MB | 3.6 MB |
| `/reload` with that file | 4 s | 0.85 s |
| Building the roster of 1,000 members | 1.5 s | 0.12 s |

Two goals are **missed**, and their limits were not raised to hide it: the engine uses 1.5 times the memory of the one it
replaced, and a newcomer waits 280 s instead of 120 s for the first pages. A third limit was raised: the first exchange of
the officers' gear sets sent 666 B/min against 620, and since 2026-12-29 the limit is 670, by the owner's decision
([SPEC-10 Q115](docs/specs/SPEC-10-risks-open-questions.md)). Sources: [SPEC-29 §9.5](docs/specs/SPEC-29-sync-engine.md#95-traffic),
[its report](docs/specs/SPEC-29-m30-report.md#9-after-m317-2026-12-20) and
[SPEC-09 §5](docs/specs/SPEC-09-quality-release.md#5-polish-and-performance-m63).

### How the work is run

- **Specification first.** [33 specifications](docs/specs/README.md) with numbered requirements come before the code.
- **Decisions are recorded.** [57 decision records](docs/adr/README.md) keep the context, the alternatives and the
  consequences. A decision that changes is superseded, not rewritten.
- **Small steps.** [36 milestones](ROADMAP.md) are split into steps of one branch and one pull request each, more than 750
  so far. The pull request template asks what was *not* verified.
- **Releases from a tag.** A tag checks the package, builds it and publishes it ([Releasing](docs/RELEASING.md)); 30 releases
  since November 2026.
- **Documentation as code.** The manual, the changelog and the specification change in the same pull request as the code.
  The images are drawn by scripts, and a check fails when one of this page's is missing.

## Development

You need Python 3.11 or later and Git. The game is not needed for the tests.

```bash
python -m pip install lupa==2.8                          # Lua 5.1 for the tests, once
python -I -X utf8 tools/kit.py fetch                     # the pinned libraries and azeroth-kit, into AzerothAccord/Libs
python -X utf8 Tests/run_tests.py test_roster            # the tests whose name contains the text; none = all, slow
python -I -X utf8 tools/check_docs.py                    # links, decision index, personal data, line endings
python -I -X utf8 tools/check_addon.py                   # file list, media, icons and texts of the addon
python -I -X utf8 tools/check_package.py --list          # what a release would contain
python -I -X utf8 tools/install_addon.py                 # copy the addon into the game (set tools/local.ini first)
python -X utf8 tools/make_mockups.py                     # draw the design previews again (needs Chrome or Edge)
```

## Contributing

Bug reports, results of the in-game checks and corrections of a translation are the most useful help. Read
[CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md); report problems in the
[issues](https://github.com/Finland6738/azeroth-accord/issues) and ideas in the
[discussions](https://github.com/Finland6738/azeroth-accord/discussions). Never paste other players' names or messages.

## Licence

[GNU GPL v3.0](LICENSE). The fonts, icons and libraries keep their own licences, listed in
[third-party notices](docs/third-party.md); the logos of Azeroth Accord and NEBULA are not covered by the GPL grant.

Azeroth Accord is a fan-made addon, not made by and not affiliated with Blizzard Entertainment. World of Warcraft is a
trademark of Blizzard Entertainment, Inc.

## Credits

- **Created and designed by Finland.**
- **Made with the Italian guild [NEBULA](https://nebula-community.github.io/giochi/wow-forever/).** Its logo is used with the
  guild's permission.
- **Fonts:** Outfit, JetBrains Mono, Orbitron and the Noto Sans families, under the SIL Open Font License 1.1.
  **Icons:** Google's [Material Symbols](https://github.com/google/material-design-icons) Rounded, under the Apache License 2.0.
- If the addon is useful to your guild, you can support it on [Ko-fi](https://ko-fi.com/finland6738).
