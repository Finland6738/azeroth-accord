# 0037. Guild security: only officers' clients observe members' behaviour, as compact aggregates, never the chat text, never acting

- Status: Accepted
- Date: 2026-12-01 ([M21.1](../roadmap/M21-guild-security.md), [SPEC-26](../specs/SPEC-26-guild-security.md); owner's decisions of 2026-12-01)

## Context

On 2026-12-01 the owner asked for an **alt and spy detector** for officers: a passive analysis of the guild's characters that helps tell a casual player with little time from an alt or a spy of a rival guild. Officers would see objective facts and a 0–100 score with a green, yellow or red light, and use them to clean the roster by hand. The owner chose seven signals:

- sessions;
- levels gained per online hour;
- zones;
- group time and a link to an Accord account;
- the number of guild chat messages;
- alternation with a member;
- being online during a guild raid without being in it.

The owner also chose four manual labels (*Sospetto*, *Verificato*, *Lecito*, *Meschino*), storage kept forever but compact, transparency towards members, and no trust gate.

This is the first Accord feature that **watches members' behaviour over time** and turns it into a judgement-like number. Earlier officer tools ([ADR 0023](0023-officer-tools-observe-and-suggest-officer-data-stays-among-officers.md)) observe roster changes: joins, ranks, levels, notes. Three risks are new:

- **Wrong conclusions.** A bank alt, a player who only reads chat, or someone who plays when no officer is online can look like a spy.
- **Surveillance.** A log of every login and every chat line about every member would be a lot of personal data on officers' disks, and members would not know about it.
- **Coverage.** Accord sees only what happens while an officer with Accord is online.

## Decision

1. **Observe and suggest, never act.** The score and the labels trigger nothing:
   - no kick, no rank or note change, no message to the character;
   - no entry added on its own to the officers' manual queue;
   - ADR 0023 point 1 and its static test cover the new files.
2. **Only officers' clients observe.** The module starts only on an officer's character (`Role:IsOfficer()`), with the switch `security` on and outside the demo. A member's client registers nothing for it, stores nothing of it, and refuses its records.
3. **Only aggregates are kept.** For each character and week, an observer keeps counters:
   - sessions, with a five-bucket histogram of their lengths;
   - minutes online, and minutes by zone class (capital, starting zone, open world, instance);
   - the index of the most frequent known zone;
   - the guild chat count;
   - the levels at the start and at the end of the week;
   - raid minutes inside and outside the raid group;
   - up to three alternation partners.

   An open session lives only while the character is online. Eight weeks stay as weekly rows. Older weeks fold into lifetime totals with a decayed long-term score. These are kept forever, within a budget of 1 KB per character per copy. Accord never keeps:
   - a list of login times;
   - positions or visited zone names (only the class minutes and that one index);
   - raw events.
4. **Never the chat text.** Of `CHAT_MSG_GUILD` only the sender is read. The text is never read, compared, stored or sent, and a test checks it.
5. **Officer-only sets with a summary kind of their own.** There are two new restricted sets:
   - `secwatch`: the weekly rows of each observer and the lifetime buckets;
   - `seclabel`: the labels.

   Both follow the rules of ADR 0023: only on `OFFICER` once that channel is proven, otherwise local, with no whisper fallback. A demoted officer's client deletes them. They are summarised in a new `OHELLO` field `sc` and never in an existing summary kind. Copies of several officers are never added together: per character and week, the copy with the most observed minutes wins, and at most three copies per week are kept.
6. **A hint, not proof, and honest about coverage.**
   - **Wording.** The lights say *Usual activity*, *Worth a look*, *Unusual activity*, or *Not enough data* (grey, with no number). No computed text ever says *spy* or *suspect*.
   - **Light.** A light is never shown by colour alone.
   - **Coverage.** The officers' coverage is always shown next to the facts.
   - **Too little data.** With too few observed sessions or too little officer time, there is no score.
7. **Labels are the officers' own judgement.**
   - *Suspected*: watch this character; the score is unchanged.
   - *Verified* and *Legitimate*: remove the character from the signal.
   - *Malicious*: confirmed hostile; the light stays red, shown to every officer, and a reason is required.

   Each label keeps who set it and when. Labels never leave the officers and are never exported.
8. **Members are told.** The privacy panel and the wiki tell every member what officers observe: sessions, zone class, level, the number of guild chat messages (never the text), group time, declared alts. They also say that the score stays with the officers. The score is never shown to members.
9. **No trust gate.** Nothing else in Accord changes for new or unverified ranks.

## Alternatives considered

- **Record every login and logout with its time, and every zone name.** It would be more precise, and alternation could be checked afterwards. But it is the surveillance log the owner did not want ("non salvare sempre qualsiasi informazione al 100%"), and it grows without limit.
- **Read or analyse the chat text** (languages, mentions of other guilds). It is too intrusive. The owner chose the count only.
- **Let every member's client observe**, for full coverage. Every member would then hold data about every other member, which is against ADR 0023. Members did not ask to be observers.
- **Act on red** (a kick suggestion in the queue, an alert, hiding data from red characters). The owner chose observe and suggest, and no trust gate. A false positive must never cost a member anything without an officer's decision.
- **Sum the copies of several officers**, or keep per-day copies. Summing double-counts shared observation. Per-day copies cost about seven times the bytes. The most-observed copy per character and week is simple and deterministic. Its limit (two halves of a week observed by different officers) is visible through the coverage.
- **The game's weekly reset as the week.** It depends on the region and on a client function. A UTC ISO week is the same for every officer, so copies merge by the same key. M21.2 may still choose the reset.
- **Guild bank withdrawals as a signal.** The owner declined them.

## Consequences

- Positive:
  - officers get a cheap, explainable hint, with the facts behind every number;
  - members' clients carry nothing new;
  - the data kept are bounded per character and do not grow with time, only with new characters;
  - members can read exactly what is observed.
- Negative:
  - **False positives** are expected. Bank alts and quiet players look like spies until they are linked to an account, alternate visibly, or are labelled *Legitimate* ([SPEC-10 R52](../specs/SPEC-10-risks-open-questions.md#1-rischi)).
  - **Coverage bias.** Characters who play when no officer is online get grey lights or fewer facts (R54).
  - **Missed short sessions.** Without the game's online and offline lines, sessions shorter than the roster interval can be missed. These lines are not in the API dump and are to be verified on Forever (R53). The signal then underestimates, never overestimates.
  - **Alternation coincidences** in large guilds are possible (R55). Pairs seen online together are dropped, and a suggestion needs repeats on several days.
  - Officers' saved variables grow by up to about 2.2 KB per active character (three copies of eight weeks), and officer traffic by an estimated 60–80 B/min, measured in M21.4.
