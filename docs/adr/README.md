# Project decisions (ADRs)

The architecture and method decisions of Azeroth Accord, one per file, in the [MADR](https://adr.github.io/madr/) format in English: **context**, **decision**, **alternatives considered**, **consequences**.

They record *why* the project is built a certain way. A decision that changes is not rewritten: a new ADR supersedes it, and the old one moves to the "superseded" status. The detailed design is in the [specification](../specs/README.md).

[By theme](#by-theme) · [Index](#index) · [Writing a new ADR](#writing-a-new-adr)

## By theme

Each decision once, under its main theme. In italics: superseded.

| Theme | What it covers | Decisions |
|---|---|---|
| **Scope and platform** | What the addon is, for which game, and where its data may go | [0001](0001-client-only-addon-guild-only-data.md), [0002](0002-wow-forever-target-and-api-dump.md), [0003](0003-accord-tab-in-the-guild-window.md) |
| **Protocol and sync** | How members' addons talk, and why a record can be trusted | [0004](0004-guild-addon-channels-and-versioned-protocol.md), [0005](0005-trust-first-hand-records-and-officer-relays.md), *[0046](0046-sync-v2-any-member-transports-vouched-fingerprints.md)*, [0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md), [0062](0062-pages-on-request-officers-keep-everything-security-never-stops.md) |
| **Data, identity and storage** | Accounts, where a value comes from, saved files | [0006](0006-account-token-and-always-shared-character-list.md), [0010](0010-native-data-first-shared-data-as-fallback.md), [0011](0011-embedded-ace3-savedvariables-and-schema-versions.md), [0063](0063-role-icon-from-the-talents.md), [0064](0064-one-reader-for-the-names-without-realms.md), [0065](0065-names-in-the-saved-files.md) |
| **Reputation and social** | Likes, the social index, group play | [0007](0007-likes-one-per-account-irreversible-anonymous.md), [0008](0008-social-breadth-index-from-co-play.md), [0056](0056-reputation-data-of-a-gone-account-is-deleted.md), [0059](0059-time-together-counts-what-a-second-account-confirms.md) |
| **Bank and economy** | The guild bank, orders, the board, auctions, cooldowns | [0009](0009-guild-bank-snapshots-and-officer-approved-requests.md), [0028](0028-guild-economy-never-moves-gold-or-items-each-side-writes-its-own-record.md), [0052](0052-profession-cooldowns-shared-only-when-the-crafter-chooses.md), [0055](0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md), [0060](0060-a-bank-deposit-counts-when-two-accounts-or-an-officer-saw-it.md) |
| **Officer tools and security** | What officers see, and why nothing acts by itself | [0023](0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md), [0026](0026-recruitment-copied-by-hand-trials-among-officers-mentors-opt-in.md), [0037](0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md), [0053](0053-guild-security-score-v2-heavy-session-signals-red-needs-two-families.md) |
| **Guild life** | Handbook, announcements, community, groups, events, other addons | [0022](0022-integrations-with-raid-and-loot-addons.md), [0024](0024-guild-group-finder-short-lived-listings-private-game-listing.md), [0025](0025-guild-handbook-pages-shared-on-guild-revisions-local.md), [0029](0029-board-motd-history-polls-through-the-notary-kudos-kept-by-the-target.md), [0030](0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md), [0033](0033-pinned-addons-one-officer-record-requests-by-hand.md), [0049](0049-guild-events-in-accord-attendance-and-warnings-by-officers.md) |
| **Personal and builds** | The player's own characters, the blacklist, guild builds | [0032](0032-personal-section-own-file-never-sent-except-item-level.md), [0034](0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md), [0036](0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md), [0051](0051-blacklist-notes-shared-with-the-guild-one-by-one.md) |
| **Outside the guild** | Public page, catalogue, applications, guild logo | [0035](0035-public-guild-profile-only-on-request-only-by-whisper.md), [0038](0038-guild-applications-through-a-discovered-member-to-the-officers.md), [0041](0041-custom-guild-logo-web-converter-own-set-on-demand.md), *[0043](0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md)*, [0044](0044-realm-guild-catalogue-by-proximity-no-channel.md) |
| **Interface** | Look, controls, player choices, design previews | [0019](0019-design-previews-original-art-invented-data.md), [0021](0021-interface-follows-the-ecosystem-style-of-fdcp.md), [0027](0027-material-3-rules-adapted-to-accord.md), [0031](0031-no-player-switches-for-features-and-sharing.md), [0040](0040-check-style-filters-and-one-tooltip-form.md), [0042](0042-flat-form-controls-and-teal-active-colour.md), [0066](0066-pages-by-rank-hide-only-written-by-the-guild-master.md) |
| **Languages and fonts** | Interface languages, documentation language, fonts | [0015](0015-interface-and-documentation-languages.md), [0039](0039-nine-interface-languages-client-language-or-account-setting.md), [0045](0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md), [0047](0047-documentation-in-english-only.md), [0050](0050-one-font-family-for-every-alphabet.md), [0054](0054-twenty-five-interface-languages-all-tables-complete.md) |
| **Method, tests and releases** | Git, checks, wiki, versions, licence, shared code | [0012](0012-git-flow-and-automated-shipping.md), [0013](0013-github-wiki-generated-from-docs-wiki.md), [0014](0014-automatic-rules-ci-docs-rule-wiki-sync.md), [0016](0016-offline-tests-with-lupa-and-a-mock-client.md), [0017](0017-license-gpl-3.md), [0018](0018-reuse-azeroth-guild-finder-foundations.md), [0020](0020-one-version-per-milestone.md), [0057](0057-shared-code-comes-from-azeroth-lib-and-the-kit.md), [0061](0061-comm-then-jobs-of-azeroth-lib.md), [0067](0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md) |

## Index

| No. | Decision | Status |
|---|---|---|
| [0001](0001-client-only-addon-guild-only-data.md) | A client-only addon; data stays inside the guild | accepted (narrow exception in M20.1: the public guild profile, ADR 0035) |
| [0002](0002-wow-forever-target-and-api-dump.md) | Target WoW Forever (Interface 16001) and use the API dump as a reference | accepted |
| [0003](0003-accord-tab-in-the-guild-window.md) | An Accord tab in Blizzard's guild window, with a standalone window as fallback | accepted (to verify in M0) |
| [0004](0004-guild-addon-channels-and-versioned-protocol.md) | Guild and officer addon channels, a versioned protocol | accepted |
| [0005](0005-trust-first-hand-records-and-officer-relays.md) | Trust: first-hand records, relays only from officers | accepted |
| [0006](0006-account-token-and-always-shared-character-list.md) | Account identity: an account token and an always-shared character list | accepted (updated in M7.1: the guild of each listed character is shared) |
| [0007](0007-likes-one-per-account-irreversible-anonymous.md) | Likes: one per account to account, irreversible, anonymous totals | accepted |
| [0008](0008-social-breadth-index-from-co-play.md) | The social breadth index, computed from minutes played together | accepted (point 2 amended by 0059) |
| [0009](0009-guild-bank-snapshots-and-officer-approved-requests.md) | Guild bank: shared snapshots and requests approved by officers | accepted (to verify in M0; what donations count amended by 0060; what an officer reads amended 2027-01-01) |
| [0010](0010-native-data-first-shared-data-as-fallback.md) | Native game data first, data shared by the addon as fallback | accepted |
| [0011](0011-embedded-ace3-savedvariables-and-schema-versions.md) | Embedded Ace3, SavedVariables and schema versions | accepted |
| [0012](0012-git-flow-and-automated-shipping.md) | Git flow and automated shipping of milestone steps | accepted |
| [0013](0013-github-wiki-generated-from-docs-wiki.md) | The GitHub wiki: a user manual generated from `docs/wiki/` | accepted |
| [0014](0014-automatic-rules-ci-docs-rule-wiki-sync.md) | Automatic rules: CI, a docs rule and the wiki sync | accepted |
| [0015](0015-interface-and-documentation-languages.md) | Interface in English and Italian; documentation languages (the manual in English only since 2026-12-01) | accepted |
| [0016](0016-offline-tests-with-lupa-and-a-mock-client.md) | Offline tests with lupa and a mock client | accepted |
| [0017](0017-license-gpl-3.md) | Licence: GNU GPL v3.0 | accepted |
| [0018](0018-reuse-azeroth-guild-finder-foundations.md) | Reuse the foundations of Azeroth Guild Finder | accepted (points 2 and 3 amended by 0057) |
| [0019](0019-design-previews-original-art-invented-data.md) | Design previews: original art, invented data, drawn from the addon's texts | accepted (updated in M6.8, M6.16 and on 2026-12-27) |
| [0020](0020-one-version-per-milestone.md) | One version per milestone; `v1.0.0` after the last milestone | accepted |
| [0021](0021-interface-follows-the-ecosystem-style-of-fdcp.md) | The interface follows the ecosystem style of FDCP | accepted (point 2 amended by 0057) |
| [0022](0022-integrations-with-raid-and-loot-addons.md) | Integrations with raid and loot addons: one source per datum, read-only, the game calendar shared | accepted, partly superseded by 0049 since M32.7b (points 5, 6, 15 and the calendar parts of 11, 13, 14; updated in M10.1: the game calendar, the season roster, Raid-Helper; on 2026-11-28: only the loot addons the officers choose) |
| [0023](0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md) | Officer tools observe and suggest; officer data stays among officers | accepted |
| [0024](0024-guild-group-finder-short-lived-listings-private-game-listing.md) | Guild group finder: short-lived listings outside the sync summary; the game's finder only private and on the leader's click | accepted |
| [0025](0025-guild-handbook-pages-shared-on-guild-revisions-local.md) | Guild handbook: pages written by chosen ranks, shared once on GUILD, past revisions kept locally | accepted |
| [0026](0026-recruitment-copied-by-hand-trials-among-officers-mentors-opt-in.md) | Recruitment copied by hand, trials among officers, onboarding local, mentors opt in | accepted |
| [0027](0027-material-3-rules-adapted-to-accord.md) | Material 3 rules adapted to Accord: M3 gives the structure, FDCP keeps the look | accepted |
| [0028](0028-guild-economy-never-moves-gold-or-items-each-side-writes-its-own-record.md) | Guild economy: Accord never moves gold or items, each side writes its own record, owned counts stay local | accepted (updated on 2026-11-28: Accord's own auction prices) |
| [0029](0029-board-motd-history-polls-through-the-notary-kudos-kept-by-the-target.md) | Board and MOTD history shared on GUILD, polls counted through the likes notary, kudos kept only by the target | accepted |
| [0030](0030-community-opt-in-sets-with-own-summaries-builds-as-shared-codes.md) | Community features opt in, one summary kind per set; guild builds with Accord's own code, trees from the client or CC BY data, never applied | accepted (player switches of the community features removed on 2026-11-30, ADR 0031; the builds page moves to the Builds destination and the view loadout is allowed to draw, ADR 0034) |
| [0031](0031-no-player-switches-for-features-and-sharing.md) | No player switches for features and sharing; what is sent by choice stays a choice | accepted |
| [0032](0032-personal-section-own-file-never-sent-except-item-level.md) | Personal section: the account's characters in their own file, never sent except the item level | accepted |
| [0033](0033-pinned-addons-one-officer-record-requests-by-hand.md) | Pinned guild addons: one record written by officers, a summary of its own, requests and whispers only on an officer's click | accepted |
| [0034](0034-builds-destination-talent-builds-stay-kit-in-one-new-set.md) | Builds destination: talent builds stay in their set, gear, stats and guides in one new set delivered like the handbook | accepted |
| [0035](0035-public-guild-profile-only-on-request-only-by-whisper.md) | Public guild profile: only the public tabs leave the guild, only on request, only by whisper | accepted (amended by 0038 and, point 3, by 0044: the opt-in realm catalogue by proximity) |
| [0036](0036-personal-extra-blacklist-and-histories-stay-on-this-computer.md) | Personal extra: the blacklist and the personal histories stay on this computer; the blacklist observes and tells, never acts (amended 2026-12-03: to-dos and blacklist in the personal backup; point 1 replaced for the blacklist by 0051 since M33.4) | accepted |
| [0037](0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md) | Guild security: only officers' clients observe members' behaviour, as compact aggregates, never the chat text, never acting; members are told | accepted |
| [0038](0038-guild-applications-through-a-discovered-member-to-the-officers.md) | Guild applications: delivered through a discovered member to the officers, kept only by officers; only the applicant's own state leaves the guild | accepted |
| [0039](0039-nine-interface-languages-client-language-or-account-setting.md) | Nine interface languages: the client's language or an account setting, English as fallback, the game's fonts for other scripts (extends 0015; amended by 0045 and 0054) | accepted |
| [0040](0040-check-style-filters-and-one-tooltip-form.md) | Check-style filters with a colour of their own, and one tooltip form (amends 0027) | accepted |
| [0041](0041-custom-guild-logo-web-converter-own-set-on-demand.md) | Custom guild logo: a web converter on the project's Pages, a code of pixel colours, its own set and an on-demand transfer (extends 0035; amended 2026-12-02: the converter is on the author's site) | accepted |
| [0042](0042-flat-form-controls-and-teal-active-colour.md) | Flat form controls and a teal active colour that is no class colour (amends 0027, 0040) | accepted |
| [0043](0043-opt-in-realm-guild-catalogue-on-a-hidden-channel.md) | An opt-in realm guild catalogue: officers announce a summary on a hidden channel per realm and faction (amends 0035) | superseded by 0044 |
| [0044](0044-realm-guild-catalogue-by-proximity-no-channel.md) | The realm guild catalogue grows by proximity: a guildless player's client asks on its own when it meets a member of a guild that opted in, once a day per guild, no channel (supersedes 0043, amends 0035) | accepted (design, M24) |
| [0045](0045-bundled-noto-fonts-for-cyrillic-hangul-and-han.md) | Bundled Noto fonts for Russian, Korean and Chinese (amends 0039) | accepted |
| [0046](0046-sync-v2-any-member-transports-vouched-fingerprints.md) | Sync v2: any member transports, only the author, an alt or an officer vouches for a fingerprint (amends SPEC-02 NET-11; `v0.25.0`, `v1.0.0` after M25) | superseded by 0048 |
| [0047](0047-documentation-in-english-only.md) | Repository documentation in English only: README.it.md removed (amends 0015) | accepted |
| [0048](0048-new-sync-engine-immutable-versions-lists-signed-by-each-writer.md) | A new sync engine: versions that never change, lists signed by each writer, any member carries (replaces 0046 at the change-over of M31, reverses SPEC-28 §10) | accepted (built M26–M31; on in every copy from `v1.0.0`, M31.4) |
| [0049](0049-guild-events-in-accord-attendance-and-warnings-by-officers.md) | Guild events live in Accord and not in the game calendar, officers record the attendance and give warnings, everybody sees only a number (replaces points 5, 6 and 15 of 0022 at its release) | accepted (design, M32) |
| [0050](0050-one-font-family-for-every-alphabet.md) | One font family for every alphabet: names typed by players readable under any language and client (amends 0045; to verify in the game) | accepted |
| [0051](0051-blacklist-notes-shared-with-the-guild-one-by-one.md) | Blacklist notes shared with the guild, one by one and with the author's name; what is written already stays private; officers take a note off; no guildmates (replaces point 1 of 0036 for the blacklist, at its release) | accepted (design, M33) |
| [0052](0052-profession-cooldowns-shared-only-when-the-crafter-chooses.md) | Profession cooldowns shared with the guild only when the crafter chooses: a new set, off until chosen, taken back at once (amends 0032 decision 4, #522) | accepted |
| [0053](0053-guild-security-score-v2-heavy-session-signals-red-needs-two-families.md) | Guild security score v2: nine signals in five families with weights that sum to 100, red only with two independent families, N/A distinct from 0, capped deductions (amends 0037, #829) | accepted (design, M21.7–M21.11) |
| [0054](0054-twenty-five-interface-languages-all-tables-complete.md) | Twenty-five interface languages: every table complete and every change in all 25 (from the end of M34), `zhTW` with its own table, native names, plural rules for pl cs uk ro, one font plan per script (amends 0039) | accepted (design, M34) |
| [0055](0055-auction-house-data-shared-with-the-guild-reverses-eco-06.md) | Auction house data shared with the guild: reverses ECO-06 and Q76 for the new page only; a signed claim in the engine, a board of 2,500 items on a lane when a member asks, the whole list on each computer; Accord never buys, bids or posts, scans only on a click, one scan per 15 minutes (amends 0028, #880) | accepted (built in M35, switched off) |
| [0056](0056-reputation-data-of-a-gone-account-is-deleted.md) | The reputation data of a gone account is deleted at once; likes it gave stay; a return starts from zero (amends 0007) | accepted |
| [0057](0057-shared-code-comes-from-azeroth-lib-and-the-kit.md) | Shared code comes from azeroth-lib and the kit, embedded in the package (amends 0018 and 0021) | accepted (first module adopted: *Comm*, M38.2; then *Jobs*, M38.5; the plan is 0061; the kit: 0067) |
| [0058](0058-code-layers-rules-of-a-set-in-its-module-pages-opened-by-name.md) | Layers of the code: a module names only its own layer or a lower one, the rules of a data set live in its module, pages are opened by name | accepted (built in M36) |
| [0059](0059-time-together-counts-what-a-second-account-confirms.md) | Time together counts what a second account confirms; the rest only when nobody could contradict it (amends 0008) | accepted (built in M37.2) |
| [0060](0060-a-bank-deposit-counts-when-two-accounts-or-an-officer-saw-it.md) | A bank deposit counts when two accounts saw it, or an officer (amends 0009) | accepted (built in M37.3) |
| [0061](0061-comm-then-jobs-of-azeroth-lib.md) | Accord takes Comm, then Jobs, of azeroth-lib; Bus, Timers, Safe, Store and Report stay out, and Client but for the names in the files (0065), with the reasons and the measures (applies 0057) | accepted for *Comm* (M38.2) and for *Jobs* (M38.5, library `v0.6.0`, with the additions of Q455 and Q457); not tried in the game; all the code first, one session in the game, no release before it |
| [0062](0062-pages-on-request-officers-keep-everything-security-never-stops.md) | A client asks only for the pages that are opened, the officers' clients keep everything, and security never stops (amends the pause of SPEC-28 §12 for security) | accepted (built in M39.1 and M39.2, six test files pass, the others not run); not tried in the game |
| [0063](0063-role-icon-from-the-talents.md) | The role icon of a member comes from the talents, and each client says its own; the public note is not read for it | accepted (built in M40.1; not tried in the game) |
| [0064](0064-one-reader-for-the-names-without-realms.md) | One reader for the names of players on a client without realms: any form is read as `Name Surname`, the keys in signed ids stay as they were | accepted (built in M41.1; not tried in the game) |
| [0065](0065-names-in-the-saved-files.md) | One form for the names in the files of this computer, `Name-Surname-Forever`, with the rule of the shared library; converted once, with a copy for 30 days; what is sent does not change (amends 0061 for *Client*, completes 0064) | accepted (built in M41.2; not tried in the game) |
| [0066](0066-pages-by-rank-hide-only-written-by-the-guild-master.md) | Pages by rank: a guild choice that only hides pages and keeps no secret, stored as the hidden pages, written by the Guild Master, in a data set of its own | accepted (Q465 to Q472); not built, M42 waits for the owner's yes |
| [0067](0067-the-kit-enters-fetched-not-loaded-and-not-shipped.md) | The kit enters in two rounds: first fetched, not loaded and not shipped; one fetcher (applies 0057, amends 0011) | accepted (the owner's yes of 2027-01-01); M43.1 done, the refactor is a plan the owner opens |

## Writing a new ADR

1. **When.** Write one when a choice is hard to reverse, when it crosses modules, when it touches privacy, the data that
   travels or the saved files, or when somebody will ask *why* in six months. A detail of one feature belongs in its
   [specification](../specs/README.md).
2. **File.** Take the next free number and a short name: `NNNN-what-was-decided.md`. A number is never used twice.
3. **Content.** Status and date, then **Context**, **Decision**, **Alternatives considered** (with the reason each one was
   left out) and **Consequences**, the unpleasant ones included. Say what is a fact, what was measured and what is assumed.
4. **Who decides.** Licence, names, scope and anything that deletes people's data belong to the project's owner: write the
   options in an issue and wait for the answer.
5. **Changing a decision.** Do not rewrite the old one. Write a new ADR that says what it replaces or amends, and update the
   status of the old one here and in its file.
6. **In the same pull request**, add the row to the [Index](#index) and the number to [By theme](#by-theme), and update the
   specifications that change. `tools/check_docs.py` fails when a decision is missing from the index.
