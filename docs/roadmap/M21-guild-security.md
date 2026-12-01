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
   4. **Group time and account.** The minutes grouped with guild members (the existing social index, [SPEC-07 §3](../specs/SPEC-07-reputation-social.md#3-indice-sociale)) and a link to a known Accord account: an alt declared by a member running Accord. These are the **strongest signals that lower** the score.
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
    - the **observation**: who observes (the officers' clients, the roles of [SPEC-12 §1.1](../specs/SPEC-12-officer-tools.md#11-ruoli)), the sources of each signal (roster, `CHAT_MSG_SYSTEM`, `CHAT_MSG_GUILD`, the social index, the accounts, the calendar and the raid group), and what is missed while no officer is online (the **coverage**);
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
  - the **officer-only set** with its own summary kind: on `OFFICER` once the channel is proven, otherwise local only (ADR 0023, [SPEC-12 §1.4](../specs/SPEC-12-officer-tools.md#14-il-canale-degli-ufficiali-non-ancora-provato-s5)); the merge rule of SPEC-26;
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
  - **Transparency**: the privacy panel and the wiki ([Privacy and data](../wiki/Privacy-and-Data.md)) tell members that the officers see their sessions, zones, levels and the number of their guild chat messages, never the text, and that the score stays with the officers; a wiki page for the officers on the Security page;
  - `docs/checklists/M21.md`, and the switch `security` turned on;
  - both READMEs up to date.
- Open questions to settle here:
  - whether the member sees the transparency notice once (for example in the login digest) or only in the privacy panel.
- Done when:
  - [x] The checklist exists ([docs/checklists/M21.md](../checklists/M21.md)); the privacy panel (the rows *What officers observe* for everybody and *Guild security* for officers) and the wiki ([Privacy and data](../wiki/Privacy-and-Data.md), [Guild security](../wiki/Guild-Security.md)) say what the officers see. The switch `security` is on. The member's notice is in the panel and the wiki only (SPEC-10 Q223, proposed).
  - [ ] The in-game checks pass and the owner tags `v0.21.0`.
  - *Released (2026-12-01):* `v0.21.0` is tagged before the in-game checks, under the owner's standing approval for milestone tags (ADR 0020 update of 2026-11-25). The test files the switch touches and the traffic simulator passed (M21.6); the full suite and CI were not run (ADR 0012 point 9).
