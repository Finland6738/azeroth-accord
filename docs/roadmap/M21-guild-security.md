# M21 — Guild security: an alt and spy detector for officers

**Goal:** the GM and officers get a **passive behavioural analysis** of the guild's characters. It helps them tell a casual player with little time from an alt or a spy of a rival guild. They see objective facts and a risk indicator, and use them to clean the roster by hand. Accord **observes and suggests, never acts** ([ADR 0023](../adr/0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md)): no kick, no rank change, nothing automatic.

The owner asked for it on 2026-12-01, with a written proposal, and answered the design questions the same day (below). They want it **right after M20**, so it ships as `v0.21.0`. The milestones after it were renumbered the same day: the guild applications became [M22](M22-guild-applications.md) (`v0.22.0`) and the languages [M23](M23-languages.md) (`v0.23.0`); `v1.0.0` comes after M23.

**Switched off until complete.** Everything of M21 ships behind a new switch `security` in `AzerothAccord/Core/Features.lua`, which the last step turns on.

**Exit criterion:** in game, an officer opens the Security page and sees, for every guild character, a 0–100 score with its light and the facts behind it. A character that logs in many times a week for two minutes, gains no level and never leaves the capital is red. A member who raids, groups with the guild and chats is green. An alt declared by a member running Accord shows that link. A character an officer marked *Verificato* or *Lecito* no longer raises the signal. A member's own client stores none of this data, and the member can read in Accord and in the wiki what the officers see.

## Owner's decisions (2026-12-01)

1. **Purpose.** A passive behavioural analysis of the guild's characters, to tell a casual low-activity player from an alt or a spy of a rival guild. It gives objective data plus a risk indicator, to help clean the roster. It **observes and suggests, never acts** (ADR 0023).
2. **Officers only.** The analysis is shown in two places:
   - a **Security** page in the Officers destination (its final name, *Security* or *Audit*, is settled in M21.1);
   - a **column** in the roster's officer view.
3. **Score and light.** Each character has a **0–100 score**, shown with a **green / yellow / red** light, and a neutral signal (the wording and the case without enough data are settled in M21.1).
4. **The facts in a tooltip.** For example: "14 logins in the last 10 days · average session 2m 30s · 0 levels gained · always in Orgrimmar". The tooltip also gives:
   - the hours online;
   - the levels gained per online hour;
   - the minutes grouped with members;
   - the number of guild chat messages;
   - the times online during a guild raid without being in the raid;
   - the member the character alternates with.
5. **The signals,** all chosen by the owner:
   1. **Sessions.** Offline→online and online→offline, read from the roster. Many short sessions (under about 5 minutes) and no long ones raise the score. The roster refresh interval can miss a 1-minute session, so the system messages that announce a guild member coming online or going offline are used too, if Forever has them [verify]: the event `CHAT_MSG_SYSTEM` is in the API dump, but its text strings are not.
   2. **Level stagnation, measured per online hour,** not per calendar day. The threshold of hours per level depends on the level band: levels 1–20 are fast, 50 and above slow. Being stuck while never logging in is only inactivity, which M8 covers already. At the maximum level this signal is off, and the zones count instead. The bands are **our own estimate**: no XP table is copied.
   3. **Zones.** The roster's zone of each online character, sampled. A character that is always in a capital or in a starting zone raises the score. Zones are classified by the names the client itself gives (for example the `C_Map` names of known map IDs, read at runtime), so it works in every locale and needs no external table. Instances, dungeons and raids count as real play.
   4. **Group time and account.** The minutes grouped with guild members (the existing social index, [SPEC-07 §3](../specs/SPEC-07-reputation-social.md#3-social-index)) and a link to a known Accord account: an alt declared by a member running Accord. These are the **strongest signals that lower** the score.
   5. **Guild chat.** The **count** of `CHAT_MSG_GUILD` messages against the logins. **Never the text.**
   6. **Alternation with a member.** The character logs in seconds after a given member logs out, and the other way round: probably an undeclared alt of that member. This **lowers** suspicion and suggests the link to the officers.
   7. **Online during a guild raid or a calendar event without being in the raid group.**

   The owner declined the guild bank withdrawals as a signal.
6. **Storage: forever, but compact.** The data are kept for ever, as a **compact index**, never every raw event ("non salvare sempre qualsiasi informazione al 100%"). The proposal, settled in M21.1:
   - an open session lives only while the character is online;
   - each character keeps **weekly aggregates** for the last few weeks: the number of sessions, the minutes online, the short sessions (a count or a small histogram of durations), the minutes by zone class, the guild chat count, the level at the start and at the end of the week, the minutes online during a guild raid and those inside the raid, a counter per alternation partner;
   - older weeks **fold** into lifetime totals and a decayed score;
   - a **byte budget** per character, measured with the officers' traffic in `Tests/test_sync_sim.lua`.
7. **Who observes.** Only the **officers' clients** observe and store. A member's client stores nothing of this. The officers share their observations through officer-only sets (ADR 0023: only on `OFFICER` once that channel is proven, otherwise each officer keeps their own). Several officers who observe the same session need a merge rule.
8. **Manual labels,** the owner's own set: **Sospetto / Verificato / Lecito / Meschino**. *Verificato* and *Lecito* exclude the character from the signal. The English names in the interface and the exact meaning of *Meschino* (probably "confirmed malicious") are settled in M21.1.
9. **Transparency.** The wiki and Accord's privacy panel tell members that the officers see their sessions, zones, levels and the number of their guild chat messages, **never the text**. The score stays officer-only.
10. **No trust gate.** Accord does not hide its sensitive data from new or unverified ranks.
11. **User friendly first.** Each new view gets an accessibility review; the light is never told by colour alone.

## M21.1 — Specification
- Branch: `step/m21-1-spec`
- Scope:
  - write a new **SPEC-26** ("Sicurezza della gilda"), in Italian, covering:
    - the purpose and the limits: observe and suggest, nothing automatic, nothing a member's client stores, nothing of the text of the chat;
    - the **observation**: who observes (the officers' clients, the roles of [SPEC-12 §1.1](../specs/SPEC-12-officer-tools.md#11-roles)), the sources of each signal (roster, `CHAT_MSG_SYSTEM`, `CHAT_MSG_GUILD`, the social index, the accounts, the calendar and the raid group), and what is missed while no officer is online (the **coverage**);
    - the **zone classes** (capital, starting zone, open world, instance) built at runtime from the client's names;
    - the **level bands** and their hours per level, our own estimate;
    - the **compact index**: the open session, the weekly aggregates, the fold into lifetime totals, the decay, and the byte budget per character;
    - the **score**: the weight of each signal, the direction (raises or lowers), the thresholds of the three lights, the neutral case;
    - the **officer-only set**, its summary kind of its own (never `"extra"`), and the merge of several officers' observations;
    - the **labels** and their effect;
    - the **views**: the Security page, the roster column, the tooltip, their accessibility rules;
    - the **transparency** text for the privacy panel and the wiki;
    - the **traffic** and the storage;
  - write an **ADR** on the behavioural observation of members: only officers' clients observe, only aggregates are kept, never the chat text, nothing automatic, the members are told what is observed, no trust gate;
  - check in `../WoW-Addons/docs/api.json` every API the spec relies on and mark [verify] what the dump cannot prove (the online/offline system messages and their format strings, the zone names of `C_Map.GetMapInfo` and `C_Map.GetMapChildrenInfo`, the roster's zone for characters in an instance);
  - new SPEC-10 questions for what is still open, each with a proposed answer.
- Open questions to settle here:
  - the page's name, *Security* or *Audit*, and the English names of the four labels; what *Meschino* means and does (probably "confirmed malicious": the light stays red and the label is shown to every officer);
  - what the **neutral signal** is: the wording (for example *Unusual activity*, never *spy*), and a grey light while the coverage is too small for a score;
  - how many weeks stay as weekly aggregates before the fold, the decay of the lifetime score, and the byte budget per character;
  - whether `CHAT_MSG_SYSTEM` gives the online/offline lines of guild members on Forever, and how a session is closed when no officer saw the logout;
  - the merge rule when two officers observed the same week (for example: per character and week, the copy with the most observed minutes wins);
  - what an officer who loses the officer rank keeps (as SPEC-12 §1.6);
  - how a character that leaves the guild, or comes back, is handled.
- Done when:
  - [x] SPEC-26 and the ADR are linked from their indexes; `tools/check_docs.py` passes.
- Done (M21.1): [SPEC-26](../specs/SPEC-26-guild-security.md) and [ADR 0037](../adr/0037-guild-security-officers-observe-compact-aggregates-never-chat-text.md). Every open question above has a proposed answer in [SPEC-10](../specs/SPEC-10-risks-open-questions.md), applied while the owner's answer is pending: Q203 (page *Security*; labels *Suspected*, *Verified*, *Legitimate*, *Malicious*, the last one confirmed hostile, light stays red, reason required), Q204 (lights *Usual activity*, *Worth a look*, *Unusual activity*, grey *Not enough data* with no number), Q205 (weights and thresholds 0–39 / 40–64 / 65–100), Q206 (8 weeks, then lifetime totals; half-life 8 weeks; 1 KB per character; UTC ISO week), Q207 (system lines [verify], cut sessions), Q208 (per character and week the most observed copy wins, at most 3 copies), Q209 (a demoted officer keeps nothing), Q210 (leaving, returning, renaming), Q211–Q216 (level bands, zone classes, alternation, guild raid, who is observed and no notices, label details). New risks R52–R55. The proposals for M21.2–M21.4 (zone sampling, week cut, alternation window, raid definition, weights) are starting values that those steps confirm.

## M21.2 — Observation and compact aggregates
- Branch: `step/m21-2-observe`
- Spec: SPEC-26
- Scope:
  - **Sessions** from the roster's online flag and last online, and from the system online/offline messages where the client gives them (SPEC-26); a session is open only while the character is online;
  - **Zones**: the roster's zone of online characters, sampled, and classified by the zone classes of SPEC-26;
  - **Levels per online hour**, by level band; off at the maximum level; a character with no session in the window is left to M8's inactivity;
  - **Guild chat count** from `CHAT_MSG_GUILD`, counted per sender: the text is never read past the sender's name and never stored;
  - the **weekly aggregates**, the fold into lifetime totals, the coverage, and the byte budget, all in the officer's own SavedVariables;
  - nothing is observed or stored on a member's client: the module does not start without the officer role;
  - tests with a mock roster, chat and maps.
- Open questions to settle here:
  - the sampling interval of the zones and its cost;
  - whether a session the roster missed but the system message gave is counted the same way;
  - how a week is cut (the game's weekly reset or the officer's local week).
- Done when:
  - [x] A mock week of logins, zones, levels and chat gives the expected aggregates; no chat text is in the saved data; a member's client stores nothing; a character's data stay under the byte budget after a year of mock weeks.
- Done (M21.2): `Data/Security.lua` and `Data/SecurityZones.lua`, behind the switch `security` (off), tested in `Tests/test_security.lua`. The open questions are settled in [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q217 (the roster every 60 s, about 5 ms for 1000 rows in the tests; a session only the system lines saw counts like any other; the ISO week in UTC; no pause in combat) and Q218 (the aggregates stay in the officer's own data until M21.4 makes them `secwatch` records; the most frequent known zone by a majority vote). One character after a mock year: 574 B; worst case 838 B, under the 1024 B budget.

## M21.3 — Cross signals: group time, account, alternation, raid time
- Branch: `step/m21-3-cross-signals`
- Spec: SPEC-26
- Scope:
  - **Group time** from the social index (SPEC-07 §3), read, never recorded twice;
  - **Account link**: the character belongs to the account of a member running Accord (the alts of SPEC-05);
  - **Alternation**: a counter per pair of characters when one logs in within a short time after the other logs out, and the other way round; above a threshold, the partner is suggested to the officers as a probable alt;
  - **Raid time**: minutes online during a guild raid or a calendar event (M10) and minutes inside the raid group, read from the raid roster when an officer is in the raid;
  - tests for each signal, with the alternation of two characters of the same player and a coincidence of two different players.
- Open questions to settle here:
  - the alternation window (for example 2 minutes) and how many alternations make a suggestion;
  - which events count as a guild raid: Accord's events, the game calendar's guild events, a raid group made mostly of members;
  - what is known of the raid group when no officer is in it.
- Done when:
  - [x] Two mock characters of one player that alternate are suggested as linked; two players who happen to log in one after the other once are not; a character online during a mock guild raid and not in it is counted.
- Done (M21.3): `Data/SecurityCross.lua`, hooked into `Data/Security.lua`, behind the switch `security` (off), tested in `Tests/test_security_cross.lua`. The open questions are settled in [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q213 (confirmed: 120 s, 3 candidates, 3 alternations on 2 days) and Q219 (only seen starts and ends count, 30 s of skew; the candidates per character, not per week; the calendar does not widen a guild raid, nothing is known without an officer in the raid, an unreadable raid slot credits no absence; the group time per character, read from the co-play records and folded once). Worst case of one character with three full candidates: 988 B, under the 1024 B budget.

## M21.4 — Score and officer sync
- Branch: `step/m21-4-score-sync`
- Spec: SPEC-26
- Scope:
  - the **score** 0–100 from the aggregates and the cross signals, its three lights and the neutral case, with the facts that explain it (the tooltip's text, built here);
  - the **labels**: *Verificato* and *Lecito* exclude the character from the signal, and every label keeps who set it and when;
  - the **officer-only set** with its own summary kind: on `OFFICER` once the channel is proven, otherwise local only (ADR 0023, [SPEC-12 §1.4](../specs/SPEC-12-officer-tools.md#14-the-officer-channel-not-yet-proven-s5)); the merge rule of SPEC-26;
  - the **traffic** and the bytes per character measured in `Tests/test_sync_sim.lua`, within the simulator's limits.
- Open questions to settle here:
  - the weights and thresholds, checked against mock profiles (a casual player, a raider, a bank alt, a spy alt, an undeclared alt of a member);
  - how often the officers' copies are exchanged, and how much of the history travels.
- Done when:
  - [x] The mock spy alt is red, the mock casual player and the mock raider are green, the undeclared alt of a member shows its partner; a labelled *Lecito* character gives no signal; the simulator's officer traffic stays within its limits; a member's client receives none of it.
- Done (M21.4): `Data/SecurityScore.lua`, behind the switch `security` (off), tested in `Tests/test_security_score.lua` and in a new scenario of `Tests/test_sync_sim.lua`. The weights and thresholds of Q205 stay as proposed: the mock spy alt scores 74 (red), the raider 0 and the casual player 31 (green), the bank alt with Accord 30 (green), the undeclared alt 60 (yellow, with *Probably an alt of <Name>*). The sets `secwatch` and `seclabel` are officer tools with their own summary `sc` in OHELLO; per character and week the copy with the most observed minutes wins, never a sum; a demoted officer keeps nothing. Five officers sharing a week of 150 characters send 56 B/min each for M21, under the 100 B/min budget, and the member receives nothing. The open questions are settled in [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q220 (the exchange: the week in progress at most hourly and at logout, a closed week once; the limit of 3 copies only for closed weeks; the candidates of alternation in the week in progress; the shared fold; the budget with a label).

## M21.5 — The officers' page, the roster column, the labels and the tooltip
- Branch: `step/m21-5-view`
- Spec: SPEC-26; ui-style §9; [ui-icons](../specs/ui-icons.md)
- Scope:
  - the **Security page** in the Officers destination: a sortable table with the character, the account or main, the light and the score, the main facts of the last weeks, the label and the coverage; filters by light and by label;
  - the **column** in the roster's officer view, with the same light and score;
  - the **tooltip** with the facts of decision 4;
  - the **labels** set from the page and from the member card, by an officer only;
  - the icons chosen in `docs/specs/ui-icons.md` in the same branch;
  - an **accessibility review**: the light always comes with the score and a word, never by colour alone; keyboard, contrast, font size, small screens, clear empty states.
- Open questions to settle here:
  - where the label is set (the page, the member card, or both) and whether it asks for a reason;
  - what the page shows before enough weeks are observed.
- Done when:
  - [x] Only an officer sees the page and the column; the tooltip gives the facts of the mock spy alt as in decision 4; a label set by one officer reaches another officer's page.
- Done (M21.5): `UI/SecurityModel.lua` and `UI/Security.lua`, behind the switch `security` (off), tested in `Tests/test_security_view.lua`. The **Security** page of the Officers tab (a sortable table with the light, the word and the score, the main facts, the label and the coverage; filters by light and by label; the empty state before 10 hours of officer time), the **column** *Security* of the roster (an officer chooses it; the picture and the score, the facts in the tooltip), the **section** of the member card and the **label dialog**, for officers only. Four new icons in the atlas: `security` (page and card), `report` (red), `dangerous` (*Malicious*) and `radio_button_unchecked` (grey); the green is `fiber_manual_record`, the yellow `warning`, *Cleared* `check`. The accessibility review and the open questions are settled in [SPEC-10](../specs/SPEC-10-risks-open-questions.md) Q221 and Q222.

## M21.6 — Transparency, in-game check and `v0.21.0`
- Branch: `step/m21-6-release`
- Scope:
  - **Transparency**: the privacy panel and the wiki (Privacy and data (page removed 2026-12-02)) tell members that the officers see their sessions, zones, levels and the number of their guild chat messages, never the text, and that the score stays with the officers; a wiki page for the officers on the Security page;
  - `docs/checklists/M21.md`, and the switch `security` turned on;
  - both READMEs up to date.
- Open questions to settle here:
  - whether the member sees the transparency notice once (for example in the login digest) or only in the privacy panel.
- Done when:
  - [x] The checklist exists ([docs/checklists/M21.md](../checklists/M21.md)); the privacy panel (the rows *What officers observe* for everybody and *Guild security* for officers) and the wiki (Privacy and data (page removed 2026-12-02), [Guild security](../wiki/Guild-Security.md)) say what the officers see. The switch `security` is on. The member's notice is in the panel and the wiki only (SPEC-10 Q223, proposed).
  - [ ] The in-game checks pass and the owner tags `v0.21.0`.
  - *Released (2026-12-01):* `v0.21.0` is tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The test files the switch touches and the traffic simulator passed (M21.6); the full suite and CI were not run (ADR 0012 point 9).

## Follow-up: the integration score (issue #829)

Planned 2026-12-21 ([#829](https://github.com/Finland6738/azeroth-accord/issues/829), [ADR 0053](../adr/0053-guild-security-score-v2-heavy-session-signals-red-needs-two-families.md), [SPEC-26](../specs/SPEC-26-guild-security.md) §3.9, §4.2, §4.5, §5). The owner wants the monitor to catch **low-integration characters**: very short logins, check-in logins, absence from the evening prime band, low play and never grouped with heavy players. The specification is written (this step, documentation only); the code follows in the steps below, **one session each, one at a time**. Not part of `v0.21.0`: it is released with the next version the owner chooses ([ADR 0020](../adr/0020-one-version-per-milestone.md): a fix or an extra raises only the last number, or goes in the next milestone's release).

**Dependency on the sync engine ([M31](M31-engine-changeover.md)).** Format 2 changes the content of the officers' `secwatch` records (new trailing fields and a version in the header). Nothing about the engine itself changes, and the count of sync lines does not grow (the format lives in `Data/Security.lua` and `Data/SecurityScore.lua`, not in `Engine/`). As for guild events and the shared blacklist, the code may be built before the change-over **with its own switch off** (`securityv2`, officers' only, no player switch), but it **reaches the guild only through the new engine after M31.4**: the owner's word is needed before the switch is turned on, and a client of format 1 keeps working (it ignores the trailing fields, SEC-34).

**The owner answered Q340–Q349 on 2026-12-21** (issue #829); the answers are in SPEC-26 and SPEC-10. Two small readings are still open, Q350 (what *verified* and *contested* mean for a declared alt, and when the new long-term score is shown), each with a default that applies until the owner answers.

## M21.7 — Data format 2: counters, version, budget
- Branch: `step/m21-7-data-format-2`
- Spec: SPEC-26 §3.9, §4.2, §4.5
- Scope:
  - the check-in day states (SEC-30), the observed-day mask, the prime-band minutes and coverage, the regularity buckets, the realm offset and the version field (SEC-31 to SEC-34), computed from the sessions the module already sees; the single-week score `sw` at the age-out of the 4th week (§4.4); the all-time `ck` and `pm`;
  - old rows readable, new fields **unavailable, not 0**; `Security.Decode` learns a string field;
  - the switch `securityv2` in `Core/Features.lua` (off when built, on since M21.12);
  - the **hard 1024 B limit** (SEC-35): `Security.Fit` sheds the optional data in the fixed order of SPEC-26 §4.5 and the signals that lost data become N/A; measure the bytes per character with `Config.EstimateSize` over a simulated year (about 680–735 B expected) and in the worst case, and the officer traffic in `Tests/test_sync_sim.lua` (56 → about 73 B/min expected);
  - the epoch of the prime band (SEC-32) and the separate long-term score `L2` (§4.4).
- *Built (2026-12-22):* `Data/Security.lua` (the counters in the session code, `Security.Header`, `Security.Fit`, `Security.StampScores`, the fold of `ck`/`pm`/`L2`), `Data/SecurityCross.lua` (`Cross:Shed`), `Data/SecurityScore.lua` (the header in the weekly record, the version of each copy in the merge, `Score:CutReason` and the cut of the reason in `SetLabel`), the switch `securityv2` in `Core/Features.lua` (off, needs `security`). The single-week score `sw` is stamped through `Security.WeekScore2`, which M21.8 provides; until then nothing is stamped and `L2` stays empty. No new text.
- Done when:
  - [x] a simulated week gives the expected counters; a format-1 row reads without error and its new fields are `nil`; a character stays under 1024 B in the plausible case and in the worst case after `Fit`; the traffic stays under 100 B/min per officer. Tests: `Tests/test_security.lua`, `Tests/test_sync_sim.lua` (only the files touched; the full suite is deferred, ADR 0012 point 9). **Not verified in the real client**: the realm clock (`C_DateAndTime.GetCurrentCalendarTime`, as in `Compat.RealmTime`) gives the guild realm's hour on Forever, and the in-game size of a character.
- Suggested model: Sonnet, high effort.

## M21.8 — The score v2 and the facts
- Branch: `step/m21-8-score-v2`
- Spec: SPEC-26 §5
- Scope:
  - `SecurityScore.WEIGHTS` (nine signals, sum 100), `SecurityScore.FAMILIES`, the value functions of §5.1 and their N/A rules, the capped deductions (group time 10 with the per-companion and cohort rules, declared alt and alternation 5 shown apart, raid minutes 20), the red gate (SEC-26) and the alt rule (SEC-27), `Gm` and the cohort computed at score time;
  - the facts text with the `n/a` lines, the isolation line, the check-in line and the "same pattern as a player with little time" sentence; the page and the tooltip tell N/A from 0; the member card and the roster column read the same result;
  - rewrite `Tests/test_security_score.lua` with the profiles A–F and the first version's profiles at the numbers of SPEC-26 §5.5 (within 0.5 point), with a fixture that gives prime-band coverage; the test that the raising weights sum to 100 stays (the new weights satisfy it);
  - the nine locale tables for every new key (`Tests/test_locales.lua`);
  - the rule SEC-29 (3 of 5 families, 60 of 100 points computable, else the score is N/A and the light grey) and SEC-28 (a declared and verified alt is yellow at most, the raw score visible);
  - the tooltip shows the two long-term scores apart.
- Depends on: M21.7.
- *Built (2026-12-22):* `Data/SecurityScore.lua` (`WEIGHTS`, `SIGNALS`, `FAMILIES`, `V2`; `Score.Compute2`, `Score.Light2`, `Score:Cohort`, `Score.CohortMedian`, `Score:Of2`, `Score:Facts2`, `Score:WeekOnly2` = `Security.WeekScore2`), `Data/SecurityCross.lua` (the companions of a character per account), the row of the page (`UI/SecurityModel.lua`), 36 new texts in the nine tables. All behind `securityv2` (off); with it off the first version is computed unchanged (`WEIGHTS_V1`). Decisions of the build are in SPEC-26 §5.2 (*As built in M21.8*). **Not verified in the real client.**
- Done when:
  - [x] the **ten acceptance tests** of the owner's answer (below) pass (1–6, 8, 9 in `test_security_score.lua`; 7 and 10 in `test_security.lua`, M21.7, and the band case again in `test_security_score.lua`);
  - [x] each profile of §5.5 gives its score and light; no single family gives red; a total of 65 with one family is yellow; a declared alt cannot turn a red into a non-red; N/A and 0 look different on the page. Tests: `test_security_score.lua`, `test_security_view.lua`, `test_locales.lua`.
- Suggested model: Opus, high effort (the gate and the profiles are subtle).

## M21.9 — The officer setting for the prime band
- Branch: `step/m21-9-prime-band`
- Spec: SPEC-26 §3.9 (SEC-32)
- Scope: one setting in the officers' settings, the start and the end hour of the band (default 20:00–24:00), saved with the officer's data and recorded in each week's header; changing it follows the rule of Q342; the Security page says which band it uses; the nine locale tables; the realm offset **[to verify]** in the game.
- Depends on: M21.7, M21.8.
- *Built (2026-12-22):* `Data/Security.lua` (`Security.DEFAULT_BAND`, `ValidBand`, `LoadBand`, `BandAllowed`, `Security:SetBand`; saved as `officer.secBand`, loaded at `Start`, dropped from memory at `Stop`; the epoch is the existing check in `Security:Header`), the two hour fields under the table of the Security page (`UI/Security.lua`, `UI/SecurityModel.lua`: shown only to an officer with `securityv2` on), 5 new texts in the nine tables. The score already ignored weeks with another `pb` (M21.8); a test now proves it through the setting. The setting lives on the page, not in the general settings window, because only officers with `securityv2` see it. **Not verified in the real client** (the layout of the fields, the realm clock on Forever).
- Done when: [x] the band can be changed by an officer only, a member sees no trace, the signal ignores weeks recorded with another band, the band survives a restart. Tests: `test_security.lua`, `test_security_score.lua`, `test_security_view.lua`, `test_locales.lua`. **Not verified in the real client.**
- Suggested model: Sonnet, medium effort.

## M21.10 — Strings and wording review
- Branch: `step/m21-10-strings`
- Scope: check that every new text of M21.7–M21.9 exists in the **nine** languages with the same placeholders, that no text says *spy* or *suspect*, that the tooltips end with `A hint, not proof: check before acting.`, and that the wording says *Worth a look* for the check-in pattern and never implies guilt; fix what the tests do not catch (translations of the new `n/a` reasons).
- Depends on: M21.9.
- Done when: [x] `test_locales.lua` passes (not verified in the real client); the wording list in SPEC-26 §5.3 and §5.4 matches the interface. Suggested model: Sonnet, low effort.

## M21.11 — Wiki, checklist and release
- Branch: `step/m21-11-release`
- Scope: update `docs/wiki/Guild-Security.md` (English only): what is observed now (the days a login falls on, how long, the time of day in 15-minute slots, never a list of logins), the nine signals and the families, how to read yellow and red, N/A, the prime-band setting, the bank-character note; the transparency notice of SPEC-26 §9 gets the one sentence on login times of day; an addition to `docs/checklists/M21.md` for the in-game checks (the realm hour, a week of check-in counters, the prime band); README only if the status changes; the switch `securityv2` turned on **only after M31.4 and the owner's word**.
- Depends on: M21.10 and, for the switch, M31.4.
- Done when: [x] `tools/check_docs.py` passes; [x] the in-game checks of the addendum are listed and not yet run. Suggested model: Sonnet, low effort.
- *Done (2026-12-22, documentation only):* the wiki page [Guild security](../wiki/Guild-Security.md) has the section on the score of version 2; [the checklist](../checklists/M21.md) has the new section 10 with ten checks, **none run**; the README claims did not change (the switch is off), so it is untouched. **Left open and the owner's:** Q350 (the readings of *verified*, *contested* and when the new long-term score shows) keeps its defaults; the switch `securityv2` was left off then (turned on in M21.12, 2026-12-22); the in-game checks are not run; **no version bump, tag or release** was made: they are the owner's decision.

### The ten acceptance tests (owner, 2026-12-21)

They go in the steps named in brackets; each is a case of the named test file, run alone (no full suite).

1. A declared and verified bank alt with a raw score of 72: light yellow, never red (`test_security_score.lua`, M21.8).
2. A character observed for 13 days: the check-in signal is N/A, not 0 (`test_security_score.lua`, M21.8).
3. A cohort of 9 valid characters: the social signal is N/A (`test_security_score.lua`, M21.8).
4. A cohort of 10 with 69% social-index coverage: the social signal is N/A (`test_security_score.lua`, M21.8).
5. Regularity at 40%, 60% and 80%: 0, 2.5 and 5 points (`test_security_score.lua`, M21.8).
6. Three distinct companions: a deduction of at most 9; one companion: none (`test_security_score.lua`, M21.8).
7. A change of the prime band: no retroactive reclassification, the signal is N/A until the minimums are met again (`test_security.lua`, M21.7, and `test_security_score.lua`, M21.9).
8. Fewer than 3 evaluable families, or under 60% of the available weight: the overall score is N/A and the light grey (`test_security_score.lua`, M21.8).
9. Data from before the change of rule are kept, shown apart and not added to the new ones as if they were alike (`test_security_score.lua`, M21.8; the fold in `test_security.lua`, M21.7).
10. The worst-case serialisation of a character, every field full and a full label, is never above 1024 bytes after `Security.Fit`, and the shed signals read N/A (`test_security.lua`, M21.7).

## M21.12 — Switch on
- Branch: `step/m21-12-securityv2-on`
- Scope: turn the officers' switch `securityv2` on in `Core/Features.lua` (owner's decision of 2026-12-22, recorded on #829), before `v1.0.0`; the tests of the first version switch it off themselves. No `Engine/` or `Net/` line.
- Done when: [x] the switch `securityv2` is on; [x] the tests that assumed it off are adjusted; [x] docs updated; [ ] the in-game checks of [the checklist](../checklists/M21.md) §10, **open, after `v1.0.0`** (owner).
- *Done (2026-12-22):* switch on; **no version bump, tag or release-news line**. #829 stays open for the game check.
