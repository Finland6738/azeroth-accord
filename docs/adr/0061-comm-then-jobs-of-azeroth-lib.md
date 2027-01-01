# 0061. Accord takes Comm, then Jobs, of azeroth-lib; the other six modules stay out

- Status: Amended on 2027-01-01: *Client* is loaded for one function (below, and [ADR 0065](0065-names-in-the-saved-files.md)). Accepted for *Comm* (the owner, 2026-12-28, Q454; built in M38.2). Accepted for *Jobs* too, with two additions to the library (the owner, 2026-12-28, Q455) and a third that came from the step, the paused groups (the owner, 2026-12-29, Q457); built in M38.5 on `v0.6.0` of the library, which has the three. Not tried in the game, not in a release. The owner also decided on 2026-12-28 that all the code of [M38](../roadmap/M38-azeroth-lib.md) is written first and tried in one session in the game, with no release before it; how the releases are split, and Q456, are asked then ([SPEC-10](../specs/SPEC-10-risks-open-questions.md)). It applies [ADR 0057](0057-shared-code-comes-from-azeroth-lib-and-the-kit.md)
- Date: 2026-12-28

## Context

ADR 0057 says that shared code comes from `azeroth-lib`, embedded at a tag, when its replacement is ready and one pull request makes the change. On this day the library is at `v0.5.0`, with eight modules, checked in the game on 2026-12-27 with one client. Threatwarden, the first addon to adopt it, took *Jobs* only.

Accord is older than the library and already has most of these parts, some of them richer. So each module was weighed against the code it would replace, and may be refused.

**How it was measured.** Offline, on 2026-12-28, with `v1.0.4`, the test client and Lua 5.1, in a copy that was thrown away. For *Comm* and *Jobs* the change was really made in the copy and Accord's own tests were run on it. Work is counted in Lua instructions, because the test computer's clock says little about the game. **Nothing here was measured in the game.**

**Accord's own tests on the copies** (some of them, not all; the steps of M38 say which must pass):

- with *Comm*: `test_transport`, `test_hardening`, `test_diagnostics`, `test_likes`, `test_kudos` and `test_discovery` pass whole; `test_mock` fails in one test of 35, which calls AceComm by name;
- with *Jobs* and the first addition below: `test_engine_live`, `test_engine_instance`, `test_ah_tree` and `test_ah_popup` pass whole; `test_executor` fails in 2 tests of 14 (the frames of a fight, the second addition below, and the heading of a report) and `test_profession_slices` in 3 of 8, because it stops the clock.

## Decision

| Module | Loaded | Answer | Why, in one line |
|---|---|---|---|
| **Comm** | 44 KB | **Yes, first.** Accord is the pilot | Same bytes on the wire, and it repairs three defects of today |
| **Jobs** | 32 KB | **Yes, second**, after two additions to the library | One limit per frame for all the addons, and half of `Core/Executor.lua` goes |
| **Bus** | 17 KB | No, for now | About 60 lines less, and about 50 KB more for the listeners |
| **Timers** | 26 KB | No | 40 repetitions of one second ask the game for 2,400 timers a minute; today 40 in all |
| **Safe** | 16 KB | No | `Core/Compat.lua` does more; almost nothing could be removed |
| **Client** | 39 KB | No; **since 2027-01-01 only for its `SavedName`** ([amendment](#amendment-2027-01-01-client-for-the-names-in-the-files)) | It writes the guild and the player in another way: the saved data would change key |
| **Store** | 27 KB | No | `Core/Config.lua` gives the same guarantees; only about 100 of its 843 lines could go |
| **Report** | 67 KB | No | `Core/Diagnostics.lua` also hides the names of the guild's members; most of it would stay |

1. **One module at a time** in the code, each in its own pull requests. Whether the two are released apart or in one version is decided after the session in the game.
2. **What is around a module stays Accord's.** `Net/Transport.lua` keeps its queue and `Core/Executor.lua` its functions: the rest of the addon does not see the change (an Adapter over the library).
3. **The old code leaves in the same pull request.** There is no switch: two ways of sending would both have to be kept and tested. Going back is one `git revert`, and the previous release can be installed again.
4. **Library code comes in unchanged**, embedded at a tag. What Accord needs different is asked of the library.
5. The steps are in [M38](../roadmap/M38-azeroth-lib.md).

## Module by module

### Comm: yes

**What it replaces:** the cutting into pieces and `Transport.wire`, and AceComm for receiving. AceComm leaves the addon; ChatThrottleLib, from the same folder, stays. `Transport.lua` goes from 1,516 to 1,470 lines. Memory after loading: 17,141 to 17,173 KB (+32 KB). These are the numbers of the trial; as built in M38.2: 1,483 lines and +27 KB.

**What does not change:** the queue with its priorities, pauses, keys, saved messages, checks of the guild and of the officers, and spelling of the whispers. A message waits there and not in the library, because those checks are made again when it leaves. The new engine's own messages (`AzAccord3`, `AzAccord3d`) and the auction lane do not pass here.

**Different versions still understand each other.** 4,719 texts, of 0 to 3,000 bytes and with every special first byte, were cut by both: 31,304 pieces, the same bytes.

**What is repaired:**

| Defect of today | Today | With *Comm* |
|---|---|---|
| A long message that takes more than 60 seconds to leave (`LANE_HOLD`) lets the next long one start. Their pieces mix. Tried with a test client that accepts 10 messages, then one a second, and two messages of 16 and 8 KB | both lost, and both told as sent | both arrive |
| A message whose sender logs out halfway is kept for the whole session: 100 of them, of 10 KB | 1,159 KB still held | forgotten after 120 s |
| An urgent message behind 20 KB of others, same test client | leaves after 94 s | after 16 s |

The price: the 20 KB themselves take 94 s and not 73. A limit like that of the test client was seen in the game on 2026-12-27 ([azeroth-lib ADR 0012](https://github.com/Finland6738/azeroth-lib/blob/main/docs/adr/0012-no-outbox-and-few-pieces-at-a-time.md)).

These defects are **rare today**: since the change-over to the new engine the big data no longer passes here. Votes, applications, the quiz and guild logos (by whisper) do.

**Risk:** no released addon uses *Comm* yet. If it fails, those messages do not arrive; saved data and the sync are not touched.

### Jobs: yes, after two additions to the library

**What it replaces:** the queues, the coroutines and the driver of `Core/Executor.lua`: from 300 to about 160 lines of code. `Executor:Run` keeps its arguments and its answers. Memory: +26 KB.

**Why:** today Accord may use 2 ms of a frame and Threatwarden, with *Jobs*, 4 ms more, and neither knows of the other. With *Jobs* in both there is one limit. The jobs of all addons take turns by the time they used.

**What the library must add first:**

1. **A limit for one addon**, lower than the common one, that can be changed while playing (`/accord debug cap`). Without it Accord goes from 2 to 4 ms a frame.
2. **No work in the frames where no job may run.** Today *Jobs* looks at every waiting job in every frame. With 200 jobs waiting:

| Instructions in each frame | Executor of today | *Jobs*, with the first addition only |
|---|---|---|
| In a fight | 28 | 8,580 |
| In a raid instance | 186 on average, 4,740 at most | 11,730 on average, 124,570 at most |

Accord's rule is no work in a fight (SYN-51), so this is a condition and not a wish. The first addition was tried in the copy: about ten lines.

**As built (M38.5, 2026-12-29).** The library made both additions (its own ADR 0015, `MINOR` 2 of *Jobs*) and then a third, asked for by this step: **groups of jobs that an addon pauses** (its ADR 0016). All three are in `v0.6.0`, the tag that Accord embeds; of the eight modules only *Jobs* changed since `v0.5.0`. `Core/Executor.lua` is a Facade over it, 312 lines and not 385: a queue is a priority, the limit is given with `maxMs`, the jobs that must wait for the end of an instance are one group, paused by the events of the loading screen, and *hold* is left to the overload guard alone.

Instructions in each frame, average / highest, of the Executor and the library only, counted one by one:

| Case | Executor of before | With *Jobs*, those jobs in *hold* | **With *Jobs*, those jobs in a paused group** |
|---|---|---|---|
| Fight, any number of jobs waiting | 13 / 425 | 121 / 121 | **121 / 121** |
| Instance, nothing to do, 10 waiting | 29 / 956 | 267 / 2,735 | **0 / 0** |
| Instance, nothing to do, 200 waiting | 86 / 2,856 | 1,798 / 45,109 | **0 / 0** |
| Instance, a short job in each frame, none waiting | 1,093 / 1,135 | 1,447 / 1,476 | **1,518 / 1,548** |
| the same, 10 waiting | 1,172 / 2,099 | 2,524 / 4,287 | **1,518 / 1,532** |
| the same, 200 waiting | 2,179 / 4,949 | 19,276 / 54,831 | **1,518 / 1,532** |

The same with all of Accord round it, in an instance:

| Case | Executor of before | With *hold* | **With a paused group** |
|---|---|---|---|
| Nothing to do, 10 waiting | 844 / 3,220 | 1,247 / 5,360 | **740 / 740** |
| Nothing to do, 200 waiting | 925 / 6,340 | 3,785 / 75,960 | **727 / 2,390** |
| A short job in each frame, 10 waiting | 2,684 / 5,050 | 4,954 / 7,890 | **3,210 / 3,230** |
| A short job in each frame, 200 waiting | 4,379 / 9,750 | 32,746 / 92,100 | **3,222 / 7,320** |
| A long job, 10 waiting | 2,167 / 2,910 | 3,381 / 6,330 | **2,620 / 2,620** |
| A long job, 200 waiting | 2,137 / 2,870 | 17,626 / 75,770 | **2,600 / 2,600** |

**The jobs that wait in an instance cost nothing now, however many they are.** What is left above the code of before does not depend on them: a job that runs costs about 430 instructions more, and a frame of a fight about 110 more on average, with a lower highest. That is a few thousandths of a millisecond on the test computer.

They go on in the frame after the loading screen, in their order (write, check, receive, then age); with *hold* it could take half a second. In the simulator at most 7 jobs waited in an instance.

Memory: the module 46.8 KB (42.6 without the groups) and the Executor 25.0 KB instead of 30.5, so 41 KB more and not the 26 of the trial.

Two other ways were left out: a list of those jobs in Accord, a small second scheduler with its own order and events; and two objects of the library with one name, which mix the order of the queues (Q457).

**What the library does not have:** a public way to finish all the waiting jobs now. Only the tests used it (`Executor:Flush`), so it is in the test harness.

**What stays in Accord:** the names of the queues, the 300 jobs at most with `onDrop`, the urgent work, the work allowed in an instance, the statistics.

**Risk:** the new sync engine works through the Executor. An error here slows or stops the sync, so it comes second. Whether its release also waits for Threatwarden's `v1.2.0`, the pilot of *Jobs*, to have been with the players without a defect is part of Q456.

### Bus: no, for now

Accord has 749 listeners after the start, up to 149 for one event. The library keeps a small table for each: 630 listeners weigh 114 KB, and 64 today. Sending to 71 listeners costs 4,306 instructions against 5,910, but Accord measures each listener and stops when overloaded; with those two options on it is 8,578. The list of events, the pause and the labels would stay here.

*Looked at again when* a listener with no owner costs the library no more than the function itself.

### Timers: no

A repetition of the library asks the client for a new timer at each turn. Accord has 39 places that repeat something and uses the client's own repeating timer. Its handles also know the line that asked (for `/accord debug`) and stop when Accord pauses itself.

*Looked at again when* a repetition of the library uses one timer of the client.

### Safe, Client, Store, Report: no

- **Safe**: `Compat` has the same five answers and also the list of what the client offers, on which the pages depend. Two ways to call the game would live together.
- **Client**: WoW Forever has no realm name. Accord writes the guild as `Forever/<guild>` and the library as `/<guild>`: every saved file would need a conversion, for no gain. Accord also knows the guild by its club number.
- **Store**: `Config` already converts on a copy, keeps a newer file closed to writing and repairs wrong values (about 100 rules). A change of loader is a risk for every saved file.
- **Report**: Accord's report is up to 60,000 characters and hides the names of all the members, BattleTags and Discord names. The library knows only the names it is given.

*Looked at again when* one of these files must be rewritten for a reason of its own.

### Amendment, 2027-01-01: Client, for the names in the files

`v0.7.0` of the library adds the common rule for a name in a file (`Anna-Bell-Forever`), which the owner wants in every addon. Accord loads *Client* for that one function ([ADR 0065](0065-names-in-the-saved-files.md)). The library that is embedded is `v1.0.0`. *Jobs* is the same as in `v0.6.0`; *Comm* also says when the client refuses a prefix (since `v0.7.1`).

- **Cost**, measured offline: 50 KB in memory after the load, 2 to 4 ms to load, about 6 microseconds a name. Nobody listens to it, so it starts no timer.
- **What was refused stays refused.** The keys of the player and of the guild, and who the player is, come from `Core/Compat.lua` as before: no saved table changes key for the library.
- **Who wins** where the two read a name differently is written in ADR 0065.

## Alternatives considered

- **All eight modules**, so that all the addons look the same. About 268 KB loaded and more than a hundred files touched, to replace code that works, in part with something that does less.
- **None.** The three defects of the messages would be repaired here, by hand, and again in the next addon; and the limits of two addons go on adding up.
- **Jobs first**, because it already has a pilot. The library is not ready for Accord, and the sync depends on it: the part with less to lose goes first.
- **Jobs without the additions.** Twice the time in a frame, and work in every frame of a raid.
- **A switch between AceComm and Comm.** Both would register the same prefix and be tested in every step. The messages are the same, so going back needs no switch.

## Consequences

- Positive: three defects repaired; less code of our own; one limit for the long work of all the addons.
- Negative: about 60 KB more after both; five steps and a session in the game for a change that players should not notice.
- Since both are written before the session, a defect found there may be in either; commit `0600d531` holds *Comm* without *Jobs* for a release with *Comm* only.
- The newest copy embedded by any addon is the one that runs. From here on another addon's update can change how Accord sends.
- Tests of the Executor that stop the clock must let it move: *Jobs* does not trust a clock that stands still.
- `/accord debug cap` takes 4 ms at most, and no longer 16: 4 ms is what the library gives to all the addons together.
- The game's error handler hears each different error of a job once in a session, and no longer every time.
- *Bus* and *Timers* stay double, here and in the library, and are kept by hand.
- **Not checked in the game:** all of it.
