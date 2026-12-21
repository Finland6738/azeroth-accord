-- Sync: how the clients of a guild converge on the same records (SPEC-02 §4). Lua 5.1.
--
-- The trust rules (Net/Store.lua) decide WHO may pass a record on: its author's account (first hand) or an officer
-- (relay). So the sync works per author:
--
--   Summary   for every author a client holds records of: key (a 32-bit hash of the author GUID), digest (24 bits of a
--             hash of the author's records: set, id, rev, time) and the newest record time. 11 bytes per author.
--   HELLO     (GUILD) the summary, 10-30 s after login and then every 15-20 minutes (at most one per 5 minutes, NET-04).
--   push      a client that sees a HELLO and is AHEAD of the sender for an author it may deliver sends those records to
--             the sender by WHISPER after a random 0.5-3 s: its own account's authors always; an officer also the
--             authors whose account has nobody online, but only the one officer designated for that sender (the
--             smallest hash of officer GUID and sender GUID among the officers heard recently), so officers never
--             answer twice.
--             What goes (M25.1, SPEC-28 §1.1): to a sender whose newest time for the author is older, only the records
--             newer than it; to one that lacks the author, every record; to one with the same newest time and another
--             digest, every record this client has not pushed to it yet. The two newest times of a push that went are remembered per
--             sender and group, with the versions of the records in it: the same pair is never pushed again in the
--             session, nor, for the same newest time, the same version of a record. So a record the other will not take
--             (a refusal does not come back) costs one push, not one at every HELLO. The OHELLO and DIGEST pushes follow
--             the same rules.
--   REQ       (WHISPER) a client that sees a HELLO from someone AHEAD of it, who may deliver that author (same account
--             or officer), asks for that author after a random 1-5 s, unless the records arrived meanwhile. "As new but
--             different" is asked only of the author's own account, and once per newest time.
--   REC       records of one set. Answers to REQ go on GUILD with a queue key per author and set, so the same request
--             from many clients goes out once and everyone who missed it catches up; local changes go on GUILD after a
--             5-second batch; pushes go by WHISPER.
--   OHELLO    (OFFICER) the same summary for the records that only officers hold (the bank tabs an officer read:
--             Store.IsRestricted). Those records never travel on GUILD and never count in a GUILD summary, so a member's
--             summary and an officer's agree on everything a member may hold. A local change of such a record goes out as
--             REC on OFFICER; an officer who is ahead of an OHELLO sender pushes the missing ones by WHISPER (only the
--             officer designated for that sender, or the author's own account), exactly as for a HELLO.
--             The officer tools' records (SPEC-12, the `timeline` set: Store.IsOfficerTool) are a third class, summarised by
--             GROUP (the month of a day) in the field `m` of OHELLO, not by author: they go on OFFICER or by WHISPER to an
--             officer (Transport `officerOnly`), and only once this client has seen the officer channel work (S5, OFF-07):
--             until then they stay on this computer and reach the others through the comparison of `m` later (OFF-09).
--             The guild security's records (M21, SPEC-26 §6: `secwatch`, `seclabel`, Store summary "sc") are a fourth class
--             with the same rules, summarised by group in the field `sc` of OHELLO (only while the sets are switched on), never
--             in `m`: an OHELLO without `sc` never receives them.
--             The officers' copies of the guild applications (M22, SPEC-25 §15: `gapp`, `gblock`, Store summary "ap") are a
--             fifth class with the same rules, summarised by group in the field `ap` of OHELLO (only while the switch
--             `applications` is on), never in `m` nor `sc`: an OHELLO without `ap` never receives them.
--   BHELLO    (GUILD, SPEC-11 §6.4) a client that holds more than BLOCK_OVER authors sends, instead of the HELLO, the
--             summary in BLOCKS blocks of 3 bytes (an author is in block BlockOf(key), a Fibonacci hash of its key; a
--             block's digest is the sum modulo 2^24 of a hash of key, digest and time of each of its authors), when every
--             officer heard recently runs a version that knows it (`av` from 0.7.0). Who receives it compares its own
--             blocks; when some differ, only the officer designated for the sender answers (with every author of those
--             blocks) and a character of the sender's own account (with its account's authors only, `o` set).
--   DIGEST    (WHISPER) that answer: d = { [block] = the per-author summary of the block }, key DIGEST|<sender>, at most
--             one every 2 s (Transport.RATE). The BHELLO sender then works author by author as with a HELLO: it asks with
--             REQ for what the other is ahead in, and pushes what it is ahead in when it may deliver it (its own account,
--             or it is an officer). A DIGEST nobody asked for (no BHELLO sent in the last BHELLO_ANSWER seconds) is ignored.
--   askSync:RequestSet(set, author): a view needs one author's records of ONE set now (a member's recipes), so it
--             sends a REQ for just that set by WHISPER to a peer that may deliver (the author's own account if online, else
--             up to two officers heard recently); the answer is a WHISPER REC with only those records, not a GUILD one.
--             Asked at most once per ASK_COOLDOWN seconds per author and set.
--
-- Short-lived sets (Store.IsVolatile: the group finder's listings, SPEC-13 GRP-03) are never summarised, so never pushed or
-- asked for: a local change goes out on GUILD after the batch like any other, and a client that comes later asks for them
-- with GASK (Data/Groups.lua).
--
-- Extra summaries (Store.IsExtraSummary: the addon census, SPEC-13 §8.2): those records are summarised and exchanged like
-- the others, but apart: an entry of their own per author (the key of "+" .. GUID), in `c` of HELLO, in `cb` of BHELLO
-- (EXTRA_BLOCKS blocks) and in `c` of DIGEST. `s`, `b` and `d` are exactly what a client without those sets computes, so
-- an older client sees no difference; nothing of them is pushed to, asked of or compared with a client that did not send
-- those fields.
--
-- The handbook's summary (Store.SummaryKind "handbook": the guild handbook, SPEC-15 §3.6, ADR 0025): a third kind of
-- entries per author (the key of "#" .. GUID), in `hb` of HELLO (only when not empty), in `hbb` of BHELLO (HB_BLOCKS
-- blocks) and in `hb` of DIGEST. Its records are NEVER pushed by WHISPER: a client that is behind asks, after a random
-- HB_REQ_DELAY, with a REQ { s = "handbook", g = 1 } to a peer that may deliver them (the author's account or an officer),
-- and the answer goes on GUILD with the queue key of the author, so every client waiting for the same pages takes them
-- from one sending; who answered ignores the same author's request for HB_SERVED seconds, and a client that saw the
-- pages arrive meanwhile does not ask. Sync:RequestSet("handbook", author) still asks one peer, answered by WHISPER.
-- The catalogue's summary (Store.SummaryKind "catalogue": the guild recipe catalogue, SPEC-06 §1.5): a fourth kind,
-- exchanged exactly like the extra summary (pushed, asked for) but apart from it: an entry per author (the key of "%" ..
-- GUID), in `rc` of HELLO (sent even empty, so a peer that knows the set is told apart from one that does not), in `rcb`
-- of BHELLO (RC_BLOCKS blocks) and in `rc` of DIGEST. It cannot share the census's `c`: a v0.9-v0.11 client computes `c`
-- for the census alone, and a `c` with the catalogue in it would never agree with its own. Nothing of it is pushed to,
-- asked of or compared with a client that did not send those fields.
-- The summary of the sets of M13 (Store.SummaryKind "econ": the craft orders, SPEC-17 §10.2): a fifth kind, exchanged
-- exactly like the catalogue's, apart from it: an entry per author (the key of "$" .. GUID), in `ec` of HELLO (sent even
-- empty), in `ecb` of BHELLO (EC_BLOCKS blocks) and in `ec` of DIGEST, only while the switch `econ` is on.
-- The mentors' summary (Store.SummaryKind "mentor": the mentor offers, SPEC-16 §7): a sixth kind, exchanged exactly like
-- the catalogue's, apart from it: an entry per author (the key of "&" .. GUID), in `mn` of HELLO (sent even empty), in
-- `mnb` of BHELLO (MN_BLOCKS blocks) and in `mn` of DIGEST, only while the switch `recruit` is on.
-- The summary of the sets of M14 (Store.SummaryKind "bulletin": the board of announcements, SPEC-18 §9.2): a seventh
-- kind, exchanged exactly like that of M13: an entry per author (the key of "~" .. GUID) in `bt` of HELLO (sent even
-- empty), in `btb` of BHELLO (BT_BLOCKS blocks) and in `bt` of DIGEST, only while the switch `bulletin` is on. Until v0.12.0 the
-- offers were in the census's `c`, which a v0.9-v0.11 client computes for the census alone: the two never agreed.
-- The auctions' summary (Store.SummaryKind "auction": the guild auctions, SPEC-17 §9.6): an eighth kind, exchanged exactly
-- like that of M14: an entry per author (the key of "^" .. GUID) in `au` of HELLO (sent even empty), in `aub` of BHELLO
-- (AU_BLOCKS blocks) and in `au` of DIGEST, only while the switch `auctions` is on. The set came after v0.14.0, so it
-- never joins `ec`: a v0.14 client computes `ec` without it.
-- The summaries asked for (Sync.OWN entries with `asked`, the gear sets, stat priorities and guides of the Builds
-- destination, SPEC-24 §7.6, ADR 0034): exchanged like the other summaries of Sync.OWN, but their records are delivered
-- like the handbook's pages: never pushed by WHISPER; a client that is behind asks with a REQ { s = <set>, g = 1 } after
-- HB_REQ_DELAY and not before HB_REQ_AFTER from the start, and the answer goes once on GUILD for every client waiting
-- for the same author (HB_SERVED). A local change still goes out on GUILD after the batch like any other.
-- The guides of that set (M18.12, SPEC-24 §7.7) are in no summary: a client asks for them when the Guides page opens
-- (Sync:RequestGuides: REQ { s = "buildkit", gc = the class shown, gd = its guides held } by WHISPER to an officer online)
-- and the officer answers by WHISPER with what the asker lacks of that class; a guide saved still goes once on GUILD.
-- A REC of a set with `aloneOver` carries one record alone when it is bigger than that (a long page); `bulk` sets go as
-- BULK. A client without the set ignores the fields: its summaries do not change.
--
-- Sync v2, the exchange (SPEC-28 §6, §7, SYN-30…SYN-32, SYN-40…SYN-42; M25.5, second part). The messages keep their
-- names on the wire: the "2" of HELLO2, REQ2 and REC2 is the version in their header (`2|HELLO|`, Net/Codec.lua), which no
-- client of protocol 1 reads. What changed:
--   * no push nobody asked for (SYN-32): a client that hears a HELLO (or a DIGEST) and is ahead of its sender sends it
--     nothing; only the presence reply to a first HELLO of a session carries, in `d`, the summary entries of the groups
--     this client is ahead in (a few bytes each, no data), so a newcomer knows at once whom to ask;
--   * no designated officer: what a client is behind on is asked of ONE provider among the peers heard holding the newest
--     version (`state.holders`, from HELLO, DIGEST and the presence replies): the author's own account first (it sends first
--     hand); else, when this client holds a vouched row as new for that author (Net/Vouch.lua: KeyTime), any member, chosen
--     by a hash of this client, the group and the peer, so different askers spread over different peers (SYN-41); without
--     such a row an officer is preferred, whose records need no row. Any member answers what it holds (`REQ` of every set
--     still on GUILD, once per author within ANSWER_SERVED: one sending reaches everybody who waits, NET-04);
--   * NACK (NACK2): a request for a group the provider no longer holds at the version asked (`w`, the newest time the asker
--     expects) is answered by WHISPER with the keys it cannot serve; the asker tries the next provider, at most
--     REQ_TRIES times per group in REQ_TRIES_RESET seconds;
--   * the officers' summary OHELLO and its records stay as they were (SYN-14, officers only), and so does the sending back
--     of NET-01 (an author's own records whose revisions fell behind).
-- Received records always go through Store:Receive, so a client that is not allowed to pass something on is simply
-- refused by the others. Sync v2 (SPEC-28 §4, SYN-12; M25.5): a member who is not an officer may carry another author's
-- records; they are not refused but wait in the holding area of Net/Vouch.lua until a vouched manifest row matches them.
-- A set request (RequestSet) may then go to a member when no voucher is online but this client holds a valid row for it
-- (SYN-15), and a member answers it with what it holds. MANIFEST messages (rows, questions) go to Net/Vouch.lua through
-- the same pause, combat and executor rules as the summaries. Every timer is cancelled on a change of guild. Bus: SYNC_HELLO(sent), SYNC_RECEIVED(set, n).
--
-- Limits per sender against a bad or broken client (SPEC-11 §6.1, §6.3; the counters start again at a change of guild):
-- a REC with more than MAX_REC records is dropped whole; one HELLO or BHELLO per HELLO_EVERY seconds is handled, the
-- others are ignored (`flood`); REQ of every set at most REQ_ALL_RATE; more than REFUSED_LIMIT refused records (not the
-- ones simply not newer) put the sender in quarantine (Transport:Quarantine). The first HELLO after login waits
-- HELLO_DELAY[1] + random(0, HELLO_DELAY[2] + authors / 10) seconds, so a thousand logins after a restart spread out.
--
-- The pause (SPEC-02 §4.8, SPEC-28 SYN-20; M25.3), always on, in two forms.
-- Away (Sync:Paused): in a dungeon, raid, battleground, arena or scenario (Compat.InInstance), on a flight path
-- (Compat.OnTaxi) or in a vehicle (Compat.InVehicle), the sync starts no work of its own. Transport drops the received
-- HELLO, BHELLO, OHELLO, DIGEST and REQ before decoding them, and the ones still waiting to be sent (PAUSED_TYPES); no
-- HELLO, push or request goes out (their timers do nothing). A REC is decoded (its set is in the body) and stored only
-- when it came by WHISPER (the answer to something the player asked for by hand: RequestSet, RequestGuides, a group
-- listing) or its set is an instance set (Sync.InInstanceSet: the short-lived sets and INSTANCE_SETS, what the raid needs
-- inside the raid). Local changes are saved as usual; those of the instance sets go out after the batch, the others wait
-- in `dirty`. When it ends, after a random RESUME_DELAY (a raid of 40 leaving together does not send at once), the
-- waiting changes go out and a normal HELLO starts the catch-up. Boats and zeppelins are not here: the client has no
-- function that says the player is on one (SPEC-28 §5).
-- Combat (Sync:Holding): nothing is dropped, everything waits. The sync's timers wait, the messages already queued stay
-- in the send queue (Sync.HoldsMessage, Transport.HoldFilter; not what the player asked for by hand), the received ones
-- wait in the executor (Core/Executor.lua). It goes on after a random COMBAT_RESUME from the end of the fight, so the
-- clients of a raid do not all send in the same second.
-- Not paused: the other modules' messages (likes, kudos, polls, rallies' RASK, the group finder's GASK and GAPP, the
-- item level's GEAR, ...), which a player sends by hand; the boss silence of Transport (SPEC-14 §10) stays as it is.
local ADDON_NAME, ns = ...
ns = ns or {}
local Sync = {}
ns.Sync, ns.modules = Sync, ns.modules or {}
ns.modules.Sync = Sync

local type, pairs, ipairs, tostring, tonumber, next, select = type, pairs, ipairs, tostring, tonumber, next, select
local floor, random, min, max = math.floor, math.random, math.min, math.max
local byte, char, sort, concat = string.byte, string.char, table.sort, table.concat

Sync.AUTO = true                    -- the offline tests switch the automatic start off (Tests/lib/harness.lua)
Sync.HELLO_DELAY = { 10, 20 }       -- seconds after login: [1] + random(0, [2] + authors / 10) (SPEC-11 §6.4)
Sync.HELLO_PERIOD = { 900, 1200 }   -- seconds between two HELLOs while online
Sync.PUSH_DELAY = { 0.5, 3 }
Sync.REQ_DELAY = { 1, 5 }
Sync.BATCH = 5                      -- seconds a local change waits, so several changes go out together
Sync.HI_DELAY = { 2, 30 }         -- seconds before the answer to a first HELLO (the presence reply)
Sync.BACKLOG = 40                   -- whispers waiting before a repeated one takes the place of the same one (#580)
Sync.COMBAT_RETRY = 5               -- seconds a timer that ran out in combat waits more (#580)
Sync.COMBAT_RESUME = { 3, 15 }      -- seconds after a fight before the sync sends again (SPEC-02 §4.8)
Sync.RIDE_CHECK = 10                -- seconds between two looks while a flight or a vehicle pauses the sync
Sync.CONTROL_CHECK = 1              -- the client may say "on a flight" a moment after its event
-- The record stream (2026-12-04): many records are never turned into messages at once. A list of more than
-- STREAM_OVER records is built STREAM_STEP messages at a time, every STREAM_EVERY seconds, and only while fewer than
-- STREAM_ROOM messages wait in the send queue: the queue is never overrun and no frame builds a whole archive.
Sync.STREAM_OVER = 30               -- records sent in one go; a longer list goes through the stream
Sync.STREAM_STEP = 4                -- REC messages built per step, all streams together
Sync.STREAM_EVERY = 1               -- seconds between two steps
Sync.STREAM_ROOM = 40               -- messages waiting in the send queue above which a step builds nothing
Sync.STREAMS_MAX = 12               -- streams waiting at most; one more is left out (the next HELLO compares again)
-- Traffic of one client (2026-12-06, the owner's report as Guild Master: 1648 whispers and 3459 REC in 4 h 21 min, 130
-- pushes for 181 HELLO heard, the queue at 200 and 547 messages dropped):
Sync.ANSWER_SERVED = 60             -- seconds an author's records answered on GUILD are not answered again (everybody
                                    -- online received them)
Sync.DEFER_MAX = 300                -- messages waiting in the executor (in a fight, or a burst); one more is left out
Sync.HI_EVERY = 300               -- at most one presence reply to a sender in this many seconds
Sync.HI_SET = "hi"                -- a REC of this unknown set with no record: only "I am here", for every release
Sync.PRESENCE = 1500                -- a peer counts as online this long after its last message
Sync.REC_BYTES = 2500               -- estimated size of the records in one REC (the codec limit is far above)
Sync.ENTRY = 11                     -- bytes per author in a summary
Sync.ASK_COOLDOWN = 300             -- seconds before the same set of the same author is asked for again
Sync.ASK_OFFICERS = 2               -- officers asked when the author's account is not online
Sync.GUIDES_COOLDOWN = 300          -- seconds before this client asks for the guides again (SPEC-24 §7.7, M18.12)
Sync.GUIDES_RATE = { 3, 300 }       -- guide requests answered per sender per 300 seconds
Sync.GUIDES_HAVE = 120              -- guides a request may list as held
Sync.GUIDES_WAIT = 10               -- seconds before the next officer is asked when the one asked sent nothing
Sync.GUIDES_TRIES = 5               -- officers asked one after the other at most
Sync.ASK_RATE = { 20, 60 }          -- answers to set requests: at most 20 per sender per 60 seconds
Sync.REQ_ALL_RATE = { 10, 60 }      -- requests of every set ("*") handled per sender per 60 seconds
Sync.HELLO_EVERY = 60               -- seconds: one HELLO or BHELLO per sender is handled in this time
Sync.MAX_REC = 100                  -- records in one REC; a bigger one is dropped whole
Sync.REFUSED_LIMIT = { 50, 600 }    -- refused records per sender in this many seconds before its quarantine
Sync.BLOCK_OVER = 200               -- more authors than this: BHELLO instead of HELLO
Sync.BLOCKS = 96                    -- blocks of a BHELLO, 3 bytes each: the message stays under 512 B (SPEC-11 §6.5)
Sync.BLOCK_SINCE = { 0, 7, 0 }      -- the first version that knows BHELLO
Sync.BASE_SINCE = { 0, 10, 0 }      -- the first version whose summary per author holds the sets of M10 (NET-05)
Sync.SEND_BACK_EVERY = 60           -- seconds: at most one sending back of its own records to a sender (NET-01)
Sync.DIGEST_MAX = 1400              -- entries in one DIGEST (11 bytes each: the message stays under Codec.MAX_DECODED)
Sync.BHELLO_ANSWER = 600            -- seconds after a BHELLO in which a DIGEST is expected
Sync.EXTRA_BLOCKS = 12              -- blocks of the extra summary in a BHELLO (`cb`): the message stays under 512 B
Sync.HB_BLOCKS = 1                  -- blocks of the handbook's summary in a BHELLO (`hbb`): writers are few, and with 12 the
                                    -- BHELLO of a large guild grew past 512 B (Tests/test_handbook.lua)
Sync.RC_BLOCKS = 1                  -- blocks of the catalogue's summary in a BHELLO (`rcb`): one record per profession, so
                                    -- a few authors at most
Sync.EC_BLOCKS = 1                  -- blocks of the summary of M13 in a BHELLO (`ecb`): the message stays under 512 B
Sync.MN_BLOCKS = 1                  -- blocks of the mentors' summary in a BHELLO (`mnb`): the message stays under 512 B
Sync.BT_BLOCKS = 1                  -- blocks of the summary of M14 in a BHELLO (`btb`): few authors. With it the message
                                    -- of a large guild stays under 640 B, still three pieces (SPEC-18 §9.2, Q62)
Sync.AU_BLOCKS = 1                  -- blocks of the auctions' summary in a BHELLO (`aub`): few sellers and bidders at a time
Sync.HB_REQ_DELAY = { 5, 20 }       -- seconds before a client that is behind asks for handbook pages (SPEC-15 §3.6)
Sync.HB_REQ_AFTER = 600             -- seconds after login before the first handbook request: after the maps' first exchange
                                    -- (SPEC-15 §3.7, measured in Tests/test_handbook.lua)
Sync.HB_SERVED = 60                 -- seconds an answer of one author's pages is not repeated
Sync.RESUME_DELAY = { 5, 60 }       -- seconds after leaving an instance before the waiting changes and the HELLO (SPEC-02 §4.8)
-- the types Transport drops before decoding while the sync pauses (SPEC-02 §4.8): the summaries and the requests
Sync.PAUSED_TYPES = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, REQ = true, MANIFEST = true, NACK = true }
-- the types of the sync that stay in the send queue in combat (SPEC-02 §4.8): all of them, RECs too
Sync.COMBAT_TYPES = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, REQ = true, REC = true, MANIFEST = true,
	UPGRADE = true, NACK = true }
-- the sets that keep travelling inside an instance, with the short-lived ones (Store.IsVolatile): the raid's events and
-- sign-ups, its season roster and the guild settings of the loot (M10, M11), and the guild's firsts (M15.3): a boss kill is
-- written by one or two of the raid after a random wait only when the others hear it (LEG-03); paused, all 40 wrote their
-- own and, merged after the raid, one author's entries went over LEG-04's 5 an hour (M25.8)
Sync.INSTANCE_SETS = { raidev = true, season = true, guildcfg = true, legacy = true, events = true }
Sync.REQ_TRIES = 3                  -- providers tried for one group (NACK, SYN-42) ...
Sync.REQ_TRIES_RESET = 600          -- ... in this many seconds
Sync.REQ_BYTES = 3072               -- estimated bytes of one REQ at most: a round's request is split in parts (#670)
Sync.REQ_PER_PROVIDER = 8           -- REQ to one provider per minute at most (it handles REQ_ALL_RATE from a sender)
Sync.REQ_SPLIT_WAIT = 30            -- seconds before the parts that did not go are asked for in a new round (#670)
Sync.REQ_AGAIN = 600                -- seconds before the same pair of versions is asked for again (an answer may be lost)
Sync.REQ_SILENCE = 15               -- seconds without a word from the provider (no record, no NACK) before the next one (SYN-42)
Sync.REQ_BACKOFF = { 300, 600, 900 }   -- waits after REQ_TRIES providers failed: they grow, the last one repeats (SYN-42)
Sync.SERVE_MAX = 2                  -- requests served at the same time (SYN-43, M25.6: the start value, to be measured)
Sync.SERVE_WAIT = 8                 -- seconds a request waits for a free place before it is answered NACK (< REQ_SILENCE)
Sync.SERVE_WAIT_MAX = 3             -- requests that may wait; a request that needs more takes the place of the one that needs least
Sync.SERVE_HOLD_MAX = 20            -- seconds a place stays taken by a short answer at most (about its messages at GAP.GUILD)
Sync.HOLDERS_MAX = 12               -- peers remembered per group as holding it
Sync.BUSY_QUEUE = 10                -- messages waiting in the send queue from which this client is busy (SYN-43): it does not
                                    -- offer itself to a newcomer and says NACK to requests, so the next provider serves
Sync.OFFICER_REPLIERS = 2           -- officers chosen by hash who answer a newcomer for the groups of others too (sync v2)
Sync.HI_REPLIERS = 1                -- peers chosen by hash who answer a newcomer for the groups of others (sync v2)
-- Sync levels (SPEC-28 §5, SYN-21, SYN-22; M25.7). The level "always" is synced in the background after login: the sets
-- of ALWAYS (the client presence is the HELLO itself; the gatherings, `rally`, are short-lived and go out live; the
-- applications, `gapp`, are an officers' set of OHELLO, which the levels do not touch). Every other set is synced only
-- once a page that shows it opened in this session (Sync:Want, called by UI/Shell.lua). `guildcfg` and `community` are
-- in "always" too: they are the guild's switches, which every module reads, not the data of a page. The craft orders,
-- the auctions, the board and the goals raise notices for a player (a new order, outbid, an answer, a goal reached): in
-- "always" too (#668, SPEC-28 §12 point 3), so what happened while the player was offline tells them to open the page.
-- LEVELS is false only in the offline tests that do not ask for it (Tests/lib/harness.lua): there every set is wanted.
Sync.LEVELS = true
Sync.ALWAYS = { accounts = true, bankreq = true, raidev = true, news = true, motd = true, guildcfg = true, community = true,
	orders = true, auction = true, board = true, goals = true, bnotes = true, events = true }
Sync.PENDING_MAX = 500              -- records changed before the summary is read whole again (in slices, #669)
Sync.REBUILD_TRIES = 3              -- reads in slices of the summary tried in one job before giving up (#669)
Sync.LOAD_MAX = 60                  -- seconds a request keeps its page "loading" at most (no answer, no NACK)
Sync.KINDS_EVERY = 60               -- seconds before the map of group keys is built again for a key it does not know

if ns.Codec then
	ns.Codec:RegisterType("BHELLO", { b = "string" })
	ns.Codec:RegisterType("NACK", { a = "table" })   -- NACK2 (SPEC-28 §6): the keys a provider cannot serve
end

local function compat() return ns.Compat end
local function store() return ns.Store end
local function hash() return ns.Hash end
local function now() return compat().Now() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function between(r) return r[1] + (r[2] - r[1]) * random() end

local state
local function resetState()
	if state then
		for _, t in pairs(state.timers or {}) do if t.Cancel then t:Cancel() end end
	end
	state = {
		present = {},          -- sender name -> { guid, at, officer }
		push = {},             -- target name -> { authors = { [guid] = true }, timer }
		req = {},              -- target name -> { keys = { [key] = true }, theirs = summary, timer }
		hbreq = {},            -- "<set>|<target name>" -> the same, for the handbook and the summaries asked for (REQ
		                       -- s = "handbook" or the set of an `asked` summary, g = 1)
		served = {},           -- handbook author key -> when this client last answered for it on GUILD
		startedAt = nil,       -- when the HELLO cycle started (HB_REQ_AFTER)
		dirty = {},            -- set -> { [id] = true }: local changes waiting for the batch
		officerSent = {},      -- set of an officer tool -> when its records last went out on OFFICER (publishEvery)
		asked = {},            -- "<set>|<author>" -> when this client asked for it (RequestSet)
		answering = {},        -- sender name -> { start, count }: the rate of the set requests answered
		rates = {},            -- "<what>|<lower-case sender>" -> { start, count }: the limits per sender (SPEC-11 §6.3)
		heard = {},            -- lower-case sender -> when its last HELLO or BHELLO was handled
		waiting = {},          -- lower-case sender -> { msg, sender, handler }: its latest HELLO or BHELLO, held to the minute's end
		joined = false,        -- true after the first HELLO of this session went out (it carries `j`)
		joinedAt = nil,        -- when it went out (Sync:Settled, the answer to a GPROF of M20.4)
		greeted = {},          -- lower-case sender -> when its presence reply was scheduled
		versions = {},         -- sender name -> the `av` of its last HELLO or BHELLO
		bulletin = {},         -- sender name -> true: its last HELLO or BHELLO carried the summary of M14 (`bt`, `btb`)
		delayed = {},          -- set -> { [id] = true }: local changes of a set with `publishDelay`, held back
		delayTimers = {},      -- set -> the timer that hands them to the batch
		digested = {},         -- lower-case sender -> true: its DIGEST to the current BHELLO was handled
		sentBack = {},         -- lower-case sender -> when its own records were last sent back to it (NET-01)
		bhelloAt = nil,        -- when this client last sent a BHELLO
		paused = false,        -- the sync pauses: instance, flight, vehicle (SPEC-02 §4.8); pausedAt: since when
		pausedAt = nil,
		pauseReason = nil,     -- "instance", "flight" or "vehicle" while paused
		rideWatch = false,     -- a look at the flight or the vehicle is already scheduled
		calmAt = nil,          -- after a fight: the sync sends again from this time (COMBAT_RESUME)
		batchTimer = nil, helloTimer = nil, timers = {},
		streams = {}, streamTimer = nil, streamAt = 0,   -- record lists being sent a few messages at a time
		pushed = {},           -- lower-case peer -> { [scope .. group key] = "<mine t>|<theirs t>", ["<set>|<id>"] =
		                       -- "<rev>:<time>" }: the pushes that went and the versions of the records in them
		askedEqual = {},       -- "*" -> { [group key] = { t, theirs, at } }: asked as new but different, at that newest
		                       -- time, the author's digest being `theirs`
		answered = {},         -- group key -> when its records were last answered on GUILD (ANSWER_SERVED)
		holders = {},          -- group key -> { [lower-case peer] = { name, e = summary entry, at } }: who holds what (SYN-40)
		wanted = {},           -- group key -> true: to ask for at the next round of requests
		tries = {},            -- group key -> { n, at }: providers tried (NACK, SYN-42)
		reqSent = {},          -- lower-case provider -> { at, n }: the REQ sent to it this minute (#670)
		reqDone = {},          -- group key -> { sig = "<newest t>|<d>|<held t>|<d>", at }: that pair was asked for already
		heardFor = {},         -- group key -> when records of that group last arrived (an answer came, or the GUILD's)
		heardFrom = {},        -- lower-case sender -> when a REC of it last arrived (the provider is alive: SYN-42)
		serving = {},          -- lower-case asker -> { untilT }: the requests being served (SYN-43); a record stream of its
		                       -- answer ("A|<asker>") keeps the place until it ends
		serveWait = {},        -- requests waiting for a place: { msg, sender, lk, need, at } (SYN-44: the one that needs most first)
		serveTimer = nil,
		open = {},             -- set -> when a page that shows it first opened in this session (sync levels, SYN-22)
		later = {},            -- "<set>|<sender>" -> { theirs, keys }: handbook or builds kit behind, kept for when its page opens
		pendingKey = {},       -- group key -> when it was last asked for (a page waits for it: Sync:Loading)
		keyKinds = nil, keyKindsAt = nil, keyKindsN = nil,   -- group key -> summary kind, from the roster (kindOfKey)
		reqTimer = nil,
		held = 0,              -- messages waiting in the executor (Core/Executor.lua; in combat, #580)
		groups = nil,          -- [restricted] = author -> group, kept up to date record by record (Sync:Groups)
		owner = {},            -- "<set>|<id>" -> { author, restricted }: where each record sits in `groups`
		pending = {}, pendingCount = 0, rebuild = true,   -- records changed since, or a full rebuild is due
		version = 0, blocks = nil,
		epoch = 0,             -- counts the invalidations: a summary read in slices is dropped only when one comes (#669)
		readers = {},          -- the summaries being read in slices -> the records changed meanwhile (#669)
		stats = { hellosSent = 0, hellosHeard = 0, pushes = 0, requests = 0, answers = 0, recSent = 0, recReceived = 0,
			accepted = 0, refused = 0, asks = 0, asksAnswered = 0, asksLimited = 0,
			bhellosSent = 0, bhellosHeard = 0, digestsSent = 0, digestsHeard = 0, flood = 0, oversized = 0, quarantined = 0,
			hbRequests = 0, hbAnswers = 0, sentBack = 0, hbServedSkipped = 0, bkRequests = 0, bkAnswers = 0,
			bkGuideRequests = 0, bkGuideAsks = 0, bkGuideAnswers = 0,
			pauses = 0, pausedRec = 0, pausedSkipped = 0, pausedHello = 0, resumes = 0, combatResumes = 0,
			deferred = 0, deferredPeak = 0, deferredDropped = 0, postponed = 0,
			streamsStarted = 0, streamsDone = 0, streamsSame = 0, streamsDropped = 0, streamsPeak = 0, streamSteps = 0,
				streamMessages = 0, pushRepeats = 0, pushRepeatSets = {}, reqRepeats = 0, answersServed = 0,
			reqToOwn = 0, reqToMembers = 0, reqToOfficers = 0, nacksSent = 0, nacksHeard = 0, hints = 0, tooManyTries = 0,
			hiSent = 0, hiSkipped = 0, answersWhole = 0, answersNewer = 0, recAnswers = 0, noVoucher = 0, olderAsked = 0, futureClaims = 0,
			rebuildsDropped = 0, reqSplit = 0, reqSplitLater = 0, reqNotSent = 0,
			silences = 0, backoffs = 0, reqServed = 0, serveQueued = 0, serveWaited = 0, serveFull = 0, serveEvicted = 0,
			levelSkipped = 0, levelPartial = 0, nothingNewSent = 0, nothingNewHeard = 0, pagesOpened = 0 },
	}
	Sync.state = state
	if ns.Transport and ns.Transport.PauseTypes then ns.Transport:PauseTypes(nil) end
end
resetState()

---------------------------------------------------------------------------------------------------------------------
-- Summary
---------------------------------------------------------------------------------------------------------------------
local keyCache = {}
function Sync.KeyOf(guid)
	local k = keyCache[guid]
	if not k then
		k = hash().Fast(guid)
		keyCache[guid] = k
	end
	return k
end

-- The hashes already computed, by text (an author whose records did not change gives the same text again: the full
-- read before each HELLO costs no hashing for it). Emptied when it grows past FAST_MEMO entries.
local fastMemo, fastMemoSize, FAST_MEMO = {}, 0, 6000
local function fast(text)
	local h = fastMemo[text]
	if not h then
		h = hash().Fast(text)
		if fastMemoSize >= FAST_MEMO then fastMemo, fastMemoSize = {}, 0 end
		fastMemo[text], fastMemoSize = h, fastMemoSize + 1
	end
	return h
end

-- The key, digest, newest time, block hash (h) and record list of a group from its records (byId).
local function finishGroup(author, g)
	local parts, records, t = {}, {}, 0
	for _, e in pairs(g.byId) do
		local set, rec, id = e[1], e[2], e[3]
		records[#records + 1] = e
		parts[#parts + 1] = set .. "|" .. tostring(id) .. "|" .. tostring(rec.rev) .. "|" .. tostring(rec.time)
		if (rec.time or 0) > t then t = rec.time end
	end
	if #parts > 1 then
		sort(parts)
		sort(records, function(a, b) return a[4] < b[4] end)   -- a stable order: the same records give the same messages
	end
	g.records, g.t = records, t
	g.key = Sync.KeyOf(author)
	g.d = fast(concat(parts, "\n")) % 16777216
	g.h = fast(g.key .. "|" .. g.d .. "|" .. max(0, min(floor(t), 4294967295)))
end

local function ownerKey(set, id) return set .. "|" .. tostring(id) end

-- The name of an author's group of the extra summary.
function Sync.ExtraName(guid) return "+" .. tostring(guid) end
-- The name of an author's group of the handbook's summary.
function Sync.HandbookName(guid) return "#" .. tostring(guid) end
-- The name of an author's group of the catalogue's summary.
function Sync.CatalogueName(guid) return "%" .. tostring(guid) end

-- The name of an author's group of the summary of M13.
function Sync.EconName(guid) return "$" .. tostring(guid) end
-- The name of an author's group of the mentors' summary.
function Sync.MentorName(guid) return "&" .. tostring(guid) end
-- The name of an author's group of the summary of M14.
function Sync.BulletinName(guid) return "~" .. tostring(guid) end
-- The name of an author's group of the auctions' summary.
function Sync.AuctionName(guid) return "^" .. tostring(guid) end

-- The summaries of M15 (SPEC-19 §10.2) and of M16 (SPEC-20 §11.2), one kind per set so that a feature switched off leaves the others as they were.
-- Each is exchanged like that of M13: `field` in HELLO (sent even empty) and DIGEST, `bfield` in BHELLO (`blocks`
-- blocks), only while the client is in a set of the kind. A client without the set ignores the fields.
Sync.OWN = {
	{ kind = "community", field = "cm", bfield = "cmb", prefix = "=", blocks = 1 },   -- the guild's switches
	{ kind = "legacy", field = "lg", bfield = "lgb", prefix = "!", blocks = 1 },      -- the guild's firsts (M15.3)
	{ kind = "bingo", field = "bg", bfield = "bgb", prefix = "*", blocks = 1 },       -- cards and bounties (M15.4)
	{ kind = "quiz", field = "qz", bfield = "qzb", prefix = "?", blocks = 1 },        -- quiz results (M15.5)
	{ kind = "santa", field = "ss", bfield = "ssb", prefix = "@", blocks = 1 },       -- the Secret Santa (M15.5)
	{ kind = "builds", field = "bd", bfield = "bdb", prefix = "<", blocks = 1 },      -- the guild builds (M15.6)
	-- the quest logs (M16.2, SPEC-20 §11.2): one author per character with Accord, and records that change often, so
	-- four blocks (a change in a large guild asks for the DIGEST of a quarter of the authors, not of all of them); six
	-- made the BHELLO of 1000 authors 645 B, over its 640 B, four keep it at 639 B (SPEC-20 §11.2, Q82)
	{ kind = "quests", field = "qs", bfield = "qsb", prefix = ">", blocks = 4 },
	-- the pinned addons (SPEC-13 §8.8): one record, so one author and one block. `sparse`: a HELLO of a client that holds
	-- no record carries no `pn`, so a guild that pins nothing pays nothing; who lacks the record asks for it when it hears
	-- the HELLO of who holds it. A BHELLO always carries `pnb`: only it brings the DIGEST of what is missing.
	{ kind = "pins", field = "pn", bfield = "pnb", prefix = "/", blocks = 1, sparse = true },
	-- the gear sets, stat priorities and guides of the Builds destination (M18.10, SPEC-24 §12.2): few authors (the
	-- officers), so one block. `asked`: its records are never pushed, a client that is behind asks for them with
	-- REQ { s = "buildkit", g = 1 } and the answer goes once on GUILD, like the handbook's (SPEC-24 §7.6)
	{ kind = "buildkit", field = "bk", bfield = "bkb", prefix = "[", blocks = 1, asked = true, set = "buildkit" },
	-- the guild's public profile (M20.2, SPEC-25 §5): one record, so one author and one block. `sparse` as the pinned
	-- addons: a guild that publishes nothing pays nothing in its HELLO
	{ kind = "gprofile", field = "gp", bfield = "gpb", prefix = "]", blocks = 1, sparse = true },
	-- the activity numbers of the public profile (#400, SPEC-25 §3.7): one record per character with Accord, written at
	-- most every half hour, so four blocks like the quest logs. `sparse`: a client that holds none pays nothing in HELLO
	{ kind = "gstats", field = "gt", bfield = "gtb", prefix = ")", blocks = 4, sparse = true },
	-- the guild's custom logo (#401, SPEC-25 §5.1): one record, so one author and one block; `sparse` as the profile: a
	-- guild without a logo pays nothing in its HELLO. A client up to 0.23 does not know the fields and ignores them.
	{ kind = "glogo", field = "lo", bfield = "lob", prefix = "{", blocks = 1, sparse = true },
	-- the officers' choice of the realm guild catalogue (M24.2, SPEC-25 §16.2): one record, so one author and one block;
	-- `sparse`: a guild that never switches it on pays nothing in its HELLO. A client up to 0.23 ignores the fields.
	{ kind = "gcat", field = "gc", bfield = "gcb", prefix = "}", blocks = 1, sparse = true },
	-- the cooldowns of the crafters who chose to share them (#522, SPEC-17 §3.9): few authors, so one block; `sparse`: a guild
	-- where nobody shares pays nothing in its HELLO. A client up to 0.30 does not know the fields and ignores them.
	{ kind = "cdown", field = "cd", bfield = "cdb", prefix = "(", blocks = 1, sparse = true },
}
local ownByKind, ownByField, askedBySet = {}, {}, {}
for _, k in ipairs(Sync.OWN) do
	ownByKind[k.kind], ownByField[k.field] = k, k
	if k.asked then askedBySet[k.set] = k end
end

-- The name of an author's group of a summary of M15.
function Sync.OwnName(kind, guid) return ownByKind[kind].prefix .. tostring(guid) end

-- The name of the group an author's records of `set` are summarised in.
function Sync.GroupName(set, guid)
	local kind = store().SummaryKind(set)
	if ownByKind[kind] then return Sync.OwnName(kind, guid) end
	if kind == "extra" then return Sync.ExtraName(guid) end
	if kind == "handbook" then return Sync.HandbookName(guid) end
	if kind == "catalogue" then return Sync.CatalogueName(guid) end
	if kind == "econ" then return Sync.EconName(guid) end
	if kind == "mentor" then return Sync.MentorName(guid) end
	if kind == "bulletin" then return Sync.BulletinName(guid) end
	if kind == "auction" then return Sync.AuctionName(guid) end
	return guid
end

-- true when this client has a set of the summary `kind` ("extra" | "handbook" | "catalogue" | "econ" | "mentor" |
-- "bulletin") switched on: only then it sends and reads those fields.
local function speaks(kind)
	local S = store()
	for set in pairs(S.SETS) do
		if S.SummaryKind(set) == kind and S.IsActive(set) then return true end
	end
	return false
end
local function speaksExtra() return speaks("extra") end
local function speaksHandbook() return speaks("handbook") end
local function speaksCatalogue() return speaks("catalogue") end
local function speaksEcon() return speaks("econ") end
local function speaksMentor() return speaks("mentor") end
local function speaksBulletin() return speaks("bulletin") end
local function speaksAuction() return speaks("auction") end

-- The value of `g.extra` for a summary kind: true (the census), "hb" (the handbook), "rc" (the recipe catalogue), "ec"
-- (the sets of M13), "mn" (the mentor offers), "bt" (the sets of M14), "au" (the auctions), nil (the summary per author).
local HB, RC, EC, MN, BT, AU = "hb", "rc", "ec", "mn", "bt", "au"
local function sameKind(g, extra) return (g.extra or false) == (extra or false) end

---------------------------------------------------------------------------------------------------------------------
-- Sync levels (SPEC-28 §5, SYN-21, SYN-22; M25.7)
---------------------------------------------------------------------------------------------------------------------
-- A group holds the records of one summary kind of one author: "base" (the summary per author), "extra", "handbook",
-- "catalogue", "econ", "mentor", "bulletin", "auction" or a kind of Sync.OWN. The key alone does not say which (a hash),
-- so the kinds of the keys are read from the roster: for every member, the key of each kind's group name.
local PREFIXES = { { "", "base" }, { "+", "extra" }, { "#", "handbook" }, { "%", "catalogue" }, { "$", "econ" },
	{ "&", "mentor" }, { "~", "bulletin" }, { "^", "auction" } }
for _, k in ipairs(Sync.OWN) do PREFIXES[#PREFIXES + 1] = { k.prefix, k.kind } end
local KIND_OF_EXTRA = { [true] = "extra", hb = "handbook", rc = "catalogue", ec = "econ", mn = "mentor", bt = "bulletin",
	au = "auction" }

-- The summary kind of one of this client's groups.
local function kindOfGroup(g)
	if g.extra == nil then return "base" end
	if KIND_OF_EXTRA[g.extra] then return KIND_OF_EXTRA[g.extra] end
	local own = ownByField[g.extra]
	return own and own.kind or nil
end

-- The summary kind of group `key` (`mine`: this client's group of that key, when it holds one), or nil for an author
-- who is not in the roster (who left the guild: an archive nobody asks for any more).
local function kindOfKey(key, mine)
	if mine then return kindOfGroup(mine) end
	local map = state.keyKinds
	local kind = map and map[key]
	if kind then return kind end
	local S, t = store(), now()
	local guids = S.RosterGUIDs and S:RosterGUIDs() or {}
	local n = 0
	for _ in pairs(guids) do n = n + 1 end
	-- built again when the roster grew, or a key is unknown and the last build is old enough
	if map and n == state.keyKindsN and state.keyKindsAt and t - state.keyKindsAt < Sync.KINDS_EVERY then return nil end
	map = {}
	for guid in pairs(guids) do
		for _, p in ipairs(PREFIXES) do map[Sync.KeyOf(p[1] .. guid)] = p[2] end
	end
	state.keyKinds, state.keyKindsAt, state.keyKindsN = map, t, n
	return map[key]
end

-- The sets of each summary kind that enter a summary (not the short-lived ones nor the officer tools), in order.
local kindSetsCache
local function kindSets(kind)
	if not kindSetsCache then
		kindSetsCache = {}
		local S = store()
		for _, set in ipairs(S.SET_ORDER) do
			if S.SETS[set] and not S.IsVolatile(set) and not S.IsOfficerTool(set) then
				local k = S.SummaryKind(set) or "base"
				kindSetsCache[k] = kindSetsCache[k] or {}
				local list = kindSetsCache[k]
				list[#list + 1] = set
			end
		end
	end
	return kindSetsCache[kind] or {}
end

-- true when this client syncs `set` now: its level is "always", or a page that shows it opened (or the levels are off).
function Sync.Wanted(set)
	if not Sync.LEVELS then return true end
	return Sync.ALWAYS[set] == true or (state.open[set] ~= nil)
end

-- true when a set of summary kind `kind` takes its records' time from another record (`stamp`: the ballots carry their
-- poll's time), so its groups get new records without a newer time.
local stampedCache
local function stampedKind(kind)
	if not stampedCache then
		stampedCache = {}
		local S = store()
		for _, set in ipairs(S.SET_ORDER) do
			local def = S.SETS[set]
			if def and def.stamp then stampedCache[S.SummaryKind(set) or "base"] = true end
		end
	end
	return stampedCache[kind] == true
end

-- The sets of `kind` this client syncs now (active ones), and how many active sets the kind has.
local function wantedOf(kind)
	local S, want, total = store(), {}, 0
	for _, set in ipairs(kindSets(kind)) do
		if S.IsActive(set) then
			total = total + 1
			if Sync.Wanted(set) then want[#want + 1] = set end
		end
	end
	return want, total
end

-- The newest time of this client's records of each set in `sets` in group `g` (-1 for a set it holds none of).
local function heldPerSet(g, sets)
	local out = {}
	for _, set in ipairs(sets) do out[set] = -1 end
	for _, e in ipairs(g and g.records or {}) do
		local t = out[e[1]]
		if t and (e[2].time or 0) > t then out[e[1]] = e[2].time or 0 end
	end
	return out
end

-- The groups of `groups` that are authors of the older sets (what decides between HELLO and BHELLO).
local function authorCount(groups)
	local n = 0
	for _, g in pairs(groups) do
		if not g.extra then n = n + 1 end
	end
	return n
end

-- The four classes of groups: false (what a member may hold, per author), true (the officers' bank tabs, per author),
-- "officer" (the officer tools, per group name) and "sec" (the guild security of M21, per group name, in `sc` of OHELLO:
-- a set a released client does not know never enters a summary it already compares, SPEC-26 SEC-21).
-- "app" (the officers' copies of the guild applications of M22, per group name, in `ap` of OHELLO, SPEC-25 §15.6).
local CLASSES = { false, true, "officer", "sec", "app" }
local OWN_CLASS = { sc = "sec", ap = "app" }   -- an officer tool's summary kind -> its class (and the OHELLO field)

-- The class of a record and the key of its group in that class.
local function classOf(set, rec)
	local S = store()
	if S.IsOfficerTool(set) then
		local def = S.SETS[set]
		local ok, name = pcall(def.group or function() return set end, rec)
		return OWN_CLASS[def.summary] or "officer", ok and name or set
	end
	return S.IsRestricted(set, rec), rec.author
end

-- Puts record `id` of `set` (as the store holds it now) in its group; returns the key of the group (the author, or the
-- group name of an officer tool) and its class, or nil.
local function place(groups, set, id, rec, owner)
	local author = type(rec) == "table" and rec.author
	if type(author) ~= "string" or not store().IsActive(set) or store().IsVolatile(set) then return nil end   -- GRP-03
	-- NET-02 (review 2026-12-02): a record retention drops is in no summary and never sent, also before this client
	-- pruned it (a client that pruned would refuse it, and the two summaries would never agree)
	local def = store().SETS[set]
	if def.expires then
		local ok, gone = pcall(def.expires, rec, compat().ServerTime())
		if ok and gone then return nil end
	end
	-- the guides of the Builds kit are in no summary: they are asked for when a player opens the Guides page
	-- (Sync:RequestGuides, SPEC-24 §7.7), so the waves of the first exchange carry the gear sets and priorities only
	if set == "buildkit" and ns.BuildKit and ns.BuildKit.Parse(id) == "guide" then return nil end
	local class, key = classOf(set, rec)
	local kind = class == false and store().SummaryKind(set)
	local extra = nil
	if kind == "extra" then extra, key = true, Sync.ExtraName(author)
	elseif kind == "handbook" then extra, key = HB, Sync.HandbookName(author)
	elseif kind == "catalogue" then extra, key = RC, Sync.CatalogueName(author)
	elseif kind == "econ" then extra, key = EC, Sync.EconName(author)
	elseif kind == "mentor" then extra, key = MN, Sync.MentorName(author)
	elseif kind == "bulletin" then extra, key = BT, Sync.BulletinName(author)
	elseif kind == "auction" then extra, key = AU, Sync.AuctionName(author)
	elseif ownByKind[kind] then extra, key = ownByKind[kind].field, Sync.OwnName(kind, author) end
	local into = groups[class]
	local g = into[key]
	if not g then g = { byId = {}, author = author, extra = extra } into[key] = g end
	local k = ownerKey(set, id)
	g.byId[k] = { set, rec, id, k }
	local owners = owner or state.owner
	owners[k] = { key, class }
	return key, class
end

-- Moves the records of `changes` ("<set>|<id>" -> { set, id }) to their groups as the store holds them now, in `groups`
-- whose records sit where `owner` says, and finishes the groups they left or entered.
local function applyChanges(groups, owner, changes)
	local touched = { [false] = {}, [true] = {}, officer = {}, sec = {}, app = {} }
	local S = store()
	for k, e in pairs(changes) do
		local was = owner[k]
		if was then
			local g = groups[was[2]][was[1]]
			if g then g.byId[k] = nil end
			touched[was[2]][was[1]] = true
			owner[k] = nil
		end
		local key, class = place(groups, e[1], e[2], S:Get(e[1], e[2]), owner)
		if key then touched[class][key] = true end
	end
	for _, r in ipairs(CLASSES) do
		local into = groups[r]
		for key in pairs(touched[r]) do
			local g = into[key]
			if g and next(g.byId) then finishGroup(key, g) else into[key] = nil end
		end
	end
end

-- Every group again from the whole store: at the first use, before every HELLO sent, after a change of many records.
-- `yield` (a job of the executor, M25.2): the ids of a set are taken first, then the records placed and the groups
-- finished one at a time with yield() between them. The records that change meanwhile are noted (state.readers) and
-- moved to their groups at the end, so an ordinary change does not undo the work (#669): the result is dropped only
-- after an invalidation (state.epoch: a set changed whole, a prune, a guild change) or when more than PENDING_MAX
-- records changed meanwhile. Returns true when it replaced the groups.
local function rebuildGroups(yield)
	local S = store()
	local groups = { [false] = {}, [true] = {}, officer = {}, sec = {}, app = {} }
	local owner = {}
	local st, epoch = state, state.epoch
	local changed
	if yield then
		changed = { keys = {}, n = 0 }
		state.readers[changed] = true
	end
	local function moved()
		yield()
		return st ~= state or state.epoch ~= epoch or changed.n > Sync.PENDING_MAX
	end
	local function drop()
		st.readers[changed] = nil
		return false
	end
	for _, set in ipairs(S.SET_ORDER) do
		local records = S:Records(set)
		if yield then
			local ids = {}
			for id in pairs(records) do ids[#ids + 1] = id end
			for _, id in ipairs(ids) do
				if moved() then return drop() end
				local rec = records[id]
				if rec ~= nil then place(groups, set, id, rec, owner) end
			end
		else
			for id, rec in pairs(records) do place(groups, set, id, rec, owner) end
		end
	end
	for _, r in ipairs(CLASSES) do
		for author, g in pairs(groups[r]) do
			if yield and moved() then return drop() end
			finishGroup(author, g)
		end
	end
	if changed then
		state.readers[changed] = nil
		if changed.n > 0 then applyChanges(groups, owner, changed.keys) end
	end
	state.groups, state.owner, state.rebuild = groups, owner, false
	state.pending, state.pendingCount = {}, 0
	state.fresh = state.version   -- what a HELLO sent now may use as it is
	return true
end

-- The groups read again from the whole store in slices, in a job of the executor (see rebuildGroups): tried again at
-- most REBUILD_TRIES times when an invalidation came meanwhile. Returns true when the groups are current.
local function pacedRebuild(yield)
	local st = state
	for _ = 1, Sync.REBUILD_TRIES do
		if rebuildGroups(yield) then return true end
		if st ~= state then return false end
	end
	state.stats.rebuildsDropped = state.stats.rebuildsDropped + 1
	return false
end

function Sync:RebuildGroups(yield)
	return rebuildGroups(yield)
end

-- Only the groups of the records that changed (their old author and their new one) are computed again.
local function updateGroups()
	applyChanges(state.groups, state.owner, state.pending)
	state.pending, state.pendingCount = {}, 0
end

-- A whole read is due (state.rebuild): it is done in slices by a job of the executor at once, so that the next reader
-- (a request round, an answer, a page that opens) usually finds the groups current instead of reading the whole store
-- in one frame (#669).
local function scheduleRebuild()
	local E = ns.Executor
	if not (E and E.Run) or not state.groups then return end
	local st = state
	E:Run("check", "sync summary", function(yield)
		if st ~= state or not state.rebuild then return end
		pacedRebuild(yield)
	end, { key = "sync.rebuild" })
end

-- The summary must be exact again: the next Groups() reads the whole store (a backup import, the demo, cleared data).
function Sync:Invalidate()
	state.rebuild = true
	state.version = state.version + 1
	state.epoch = state.epoch + 1
	if ns.Manifest then ns.Manifest:Invalidate() end   -- the manifest of sync v2 (M25.4) checks every record again too
	scheduleRebuild()
end

-- author GUID -> { key, d, t, h, records = { { set, rec, id }, ... } } over every data set of the current guild. The
-- records for officers only (Store.IsRestricted) are left out, unless `restricted` is true: then only those are
-- grouped; `"officer"` gives the officer tools' records by group name (SPEC-12 §1.5). Kept up to date record by record from STORE_CHANGED, so a guild of a thousand authors does not compute them
-- all again for each record that arrives (SPEC-11 §6.5); read whole again before each HELLO sent.
function Sync:Groups(class)
	if state.rebuild or not state.groups then rebuildGroups()
	elseif state.pendingCount > 0 then updateGroups() end
	if class == "officer" then return state.groups.officer end
	if class == "sec" then return state.groups.sec end
	if class == "app" then return state.groups.app end
	return state.groups[class == true]
end

local function be(n, bytes)
	local out = {}
	for i = bytes, 1, -1 do
		out[i] = char(n % 256)
		n = floor(n / 256)
	end
	return concat(out)
end

local function readBE(s, at, bytes)
	local n = 0
	for i = at, at + bytes - 1 do n = n * 256 + byte(s, i) end
	return n
end

-- The summary as a byte string: entries sorted by key, each key (4 bytes), digest (3), newest time (4). `extra` true
-- takes the groups of the extra summary instead of the others, "hb" those of the handbook, "rc" those of the catalogue,
-- "ec" those of M13, "mn" those of the mentors, "bt" those of M14, "au" those of the auctions.
function Sync:EncodeSummary(groups, extra)
	local entries = {}
	for _, g in pairs(groups or self:Groups()) do
		if sameKind(g, extra) then entries[#entries + 1] = g end
	end
	sort(entries, function(a, b) return a.key < b.key end)
	local out = {}
	for i, g in ipairs(entries) do
		out[i] = be(g.key, 4) .. be(g.d, 3) .. be(max(0, min(floor(g.t), 4294967295)), 4)
	end
	return concat(out)
end

-- key -> { d, t } from a summary string, or nil when it is malformed.
function Sync.DecodeSummary(s)
	if type(s) ~= "string" or #s % Sync.ENTRY ~= 0 or #s > Sync.ENTRY * 2000 then return nil end
	local out = {}
	for at = 1, #s, Sync.ENTRY do
		out[readBE(s, at, 4)] = { d = readBE(s, at + 4, 3), t = readBE(s, at + 7, 4) }
	end
	return out
end

-- The block of an author key: its place in BLOCKS equal parts of key x 2654435761 mod 2^32 (Fibonacci hashing). Not of
-- the key itself: Hash.Fast gives nearly the same high bits to GUIDs that differ only in their last digits, as the
-- characters of one realm do, and they would all fall in a few blocks. Exact in Lua's doubles (16-bit halves).
local FIB = 2654435761
function Sync.BlockOf(key)
	local lo, hi = key % 65536, floor(key / 65536)
	local mixed = (lo * FIB + (hi * FIB % 65536) * 65536) % 4294967296
	return floor(mixed / 4294967296 * Sync.BLOCKS)
end

local function blockCount(extra)
	if extra == HB then return Sync.HB_BLOCKS end
	if extra == RC then return Sync.RC_BLOCKS end
	if extra == EC then return Sync.EC_BLOCKS end
	if extra == MN then return Sync.MN_BLOCKS end
	if extra == BT then return Sync.BT_BLOCKS end
	if extra == AU then return Sync.AU_BLOCKS end
	if ownByField[extra] then return ownByField[extra].blocks end
	return extra and Sync.EXTRA_BLOCKS or Sync.BLOCKS
end

-- The cache slot of the block sums of a summary kind.
local function blockSlot(extra)
	if extra == HB then return "hbBlocks" end
	if extra == RC then return "rcBlocks" end
	if extra == EC then return "ecBlocks" end
	if extra == MN then return "mnBlocks" end
	if extra == BT then return "btBlocks" end
	if extra == AU then return "auBlocks" end
	if ownByField[extra] then return extra .. "Blocks" end
	return extra and "extraBlocks" or "blocks"
end

-- The block of a key among `n`: BLOCKS of them, or EXTRA_BLOCKS made of neighbouring ones.
local function partOf(key, n) return floor(Sync.BlockOf(key) * n / Sync.BLOCKS) end

-- The digest of each block of `groups` (block -> 24-bit number, 0 for an empty block), cached until the store changes
-- when `groups` is the current summary. `extra` true: the blocks of the extra summary.
function Sync:BlockSums(groups, extra)
	local current, slot = groups == nil, blockSlot(extra)
	groups = groups or self:Groups()
	if current and state[slot] and state[slot].version == state.version then return state[slot].sums end
	local sums, H, n = {}, hash(), blockCount(extra)
	for b = 0, n - 1 do sums[b] = 0 end
	for _, g in pairs(groups) do
		if sameKind(g, extra) then
			local b = partOf(g.key, n)
			local h = g.h or H.Fast(g.key .. "|" .. g.d .. "|" .. max(0, min(floor(g.t), 4294967295)))
			sums[b] = (sums[b] + h) % 16777216
		end
	end
	if current then state[slot] = { version = state.version, sums = sums } end
	return sums
end

-- The blocks of a BHELLO as a byte string: BLOCKS digests of 3 bytes (EXTRA_BLOCKS for the extra summary), block 0
-- first (cached with the sums for the current summary).
function Sync:EncodeBlocks(groups, extra)
	local sums, out = self:BlockSums(groups, extra), {}
	local current = groups == nil and state[blockSlot(extra)]
	if current and current.text then return current.text end
	for b = 0, blockCount(extra) - 1 do out[b + 1] = be(sums[b], 3) end
	local text = concat(out)
	if current then current.text = text end
	return text
end

-- block -> digest from a BHELLO's `b` (or `cb`, with `extra`), or nil when it is malformed.
function Sync.DecodeBlocks(s, extra)
	local n = blockCount(extra)
	if type(s) ~= "string" or #s ~= n * 3 then return nil end
	local out = {}
	for b = 0, n - 1 do
		local x, y, z = byte(s, b * 3 + 1, b * 3 + 3)
		out[b] = (x * 256 + y) * 256 + z
	end
	return out
end

-- true when an addon version (`av` of a HELLO) is `since` or later, or a source checkout (its version field is not
-- filled in: it runs the newest code); false for a version that cannot be read.
function Sync.VersionAtLeast(av, since)
	if type(av) ~= "string" then return false end
	if av == "@project-version@" then return true end
	local a, b, c = av:match("(%d+)%.(%d+)%.?(%d*)")
	if not a then return false end
	local v = { tonumber(a), tonumber(b), tonumber(c) or 0 }
	for i = 1, 3 do
		if v[i] ~= since[i] then return v[i] > since[i] end
	end
	return true
end

-- true when an addon version knows BHELLO: from BLOCK_SINCE on.
function Sync.KnowsBlocks(av) return Sync.VersionAtLeast(av, Sync.BLOCK_SINCE) end

-- NET-05 (review 2026-12-02): true when a client that announced `av` computes the summary per author without the sets
-- of M10 (`season`, `raidev`, `avail`: v0.8 and v0.9). Its `s` (and `b`, `d`) never agrees with this client's for an
-- author with such a record, so it is not compared at all: nothing is pushed to it or asked of it from that summary.
-- Those clients still ask for what they lack, and every local change still reaches them on GUILD. A version that cannot
-- be read (none sent) counts as current.
function Sync.LegacyBase(av)
	return type(av) == "string" and av ~= "@project-version@" and av:match("%d+%.%d+") ~= nil
		and not Sync.VersionAtLeast(av, Sync.BASE_SINCE)
end

---------------------------------------------------------------------------------------------------------------------
-- Limits per sender (SPEC-11 §6.3)
---------------------------------------------------------------------------------------------------------------------
local function lowerName(sender) return type(sender) == "string" and sender:lower() or "?" end

-- Counts one event `what` of `sender`; true while it stays within { count, seconds }.
local function within(what, sender, rate, n)
	local key, t = what .. "|" .. lowerName(sender), now()
	local w = state.rates[key]
	if not w or t - w.start >= rate[2] then
		w = { start = t, count = 0 }
		state.rates[key] = w
	end
	w.count = w.count + (n or 1)
	return w.count <= rate[1]
end

-- `n` records of `sender` were refused: over REFUSED_LIMIT the sender goes in quarantine.
local function refusedBy(sender, n)
	if n <= 0 then return end
	if not within("refused", sender, Sync.REFUSED_LIMIT, n) and ns.Transport and ns.Transport.Quarantine then
		if not ns.Transport:IsQuarantined(sender) then state.stats.quarantined = state.stats.quarantined + 1 end
		ns.Transport:Quarantine(sender)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Peers
---------------------------------------------------------------------------------------------------------------------
local function myGUID() return compat().Player.GUID() end

local function touch(sender)
	local member = store():Member(sender)
	if not member or type(member.guid) ~= "string" then return nil end
	-- one entry per character: a character heard under another spelling (inside an instance a sender may carry a realm)
	-- keeps only the latest one, or it would get every whisper twice (SPEC-02 §1.1)
	for name, p in pairs(state.present) do
		if name ~= sender and p.guid == member.guid then state.present[name] = nil end
	end
	state.present[sender] = { guid = member.guid, at = now(), officer = member.officer == true }
	return member
end

-- The peers with the addon that are online: heard within PRESENCE seconds and not offline in the roster (the roster
-- tells at once when somebody logs out; the last message alone would keep them "present" for minutes).
local function presentPeers()
	local t, out, S = now(), {}, store()
	for name, p in pairs(state.present) do
		local member = S:Member(name)
		if t - p.at > Sync.PRESENCE or (member and member.online == false) then
			state.present[name] = nil
		else
			out[name] = p
		end
	end
	return out
end

-- The GUIDs whose account has somebody online right now (this character and the peers heard recently).
local function onlineAccounts()
	local S, set = store(), {}
	local function mark(guid)
		set[guid] = true
		local rec = S:Get("accounts", guid)
		if rec and type(rec.chars) == "table" then
			for _, c in ipairs(rec.chars) do
				local g = type(c) == "table" and c.guid or c
				if type(g) == "string" and S:SameAccount(guid, g) then set[g] = true end
			end
		end
	end
	local me = myGUID()
	if me then mark(me) end
	for _, p in pairs(presentPeers()) do mark(p.guid) end
	return set
end

local function iAmOfficer() return ns.Role and ns.Role:IsOfficer() or false end

-- true when this client has seen an addon message arrive on OFFICER in this session (S5, SPEC-12 §1.4): the only time the
-- officer tools' records may leave this computer.
local function proven() return ns.Officer ~= nil and ns.Officer.ChannelProven() end

-- true when this client is the officer designated to relay to `targetGUID` (NET-04: one answer, not one per officer).
local function designated(targetGUID)
	if not iAmOfficer() then return false end
	local me = myGUID()
	local H = hash()
	local best, bestGUID = H.Fast(me .. targetGUID), me
	for _, p in pairs(presentPeers()) do
		if p.officer and p.guid ~= targetGUID then
			local v = H.Fast(p.guid .. targetGUID)
			if v < best or (v == best and p.guid < bestGUID) then best, bestGUID = v, p.guid end
		end
	end
	return bestGUID == me
end

-- A rank for the choices by hash (who answers, who serves): Hash.Fast of the text, then mixed with Fibonacci hashing as in
-- Sync.BlockOf. GUIDs of one realm differ only in their last digits, and Hash.Fast alone ordered them almost the same for
-- every asker, so one client was chosen by nearly everybody (measured in the 50 clients of Tests/test_sync_sim.lua).
function Sync.Rank(text)
	local key = hash().Fast(text)
	local lo, hi = key % 65536, floor(key / 65536)
	return (lo * 2654435761 + (hi * 2654435761 % 65536) * 65536) % 4294967296
end

-- true when this client is the peer designated to answer a BHELLO of `targetGUID` with a DIGEST (sync v2: any member, not
-- only officers; the smallest hash of peer GUID and sender GUID among the peers heard recently, this client included).
-- The second value: whether that peer is an officer.
local function designatedPeer(targetGUID)
	local me = myGUID()
	if not me then return false, false end
	local best, bestGUID, bestOfficer = Sync.Rank(me .. "|" .. targetGUID), me, iAmOfficer()
	for _, p in pairs(presentPeers()) do
		if p.guid ~= targetGUID then
			local v = Sync.Rank(p.guid .. "|" .. targetGUID)
			if v < best or (v == best and p.guid < bestGUID) then best, bestGUID, bestOfficer = v, p.guid, p.officer == true end
		end
	end
	return bestGUID == me, bestOfficer
end

-- The keys of every group a character's own account holds first hand (one per summary kind), cached.
local ownKeysCache = {}
local function ownKeysOf(guid)
	local keys = ownKeysCache[guid]
	if keys then return keys end
	keys = {}
	for _, name in ipairs({ guid, Sync.ExtraName(guid), Sync.HandbookName(guid), Sync.CatalogueName(guid), Sync.EconName(guid),
		Sync.MentorName(guid), Sync.BulletinName(guid), Sync.AuctionName(guid) }) do
		keys[Sync.KeyOf(name)] = true
	end
	for _, k in ipairs(Sync.OWN) do keys[Sync.KeyOf(Sync.OwnName(k.kind, guid))] = true end
	ownKeysCache[guid] = keys
	return keys
end

-- true when `mine` (a group or nil) is ahead of `theirs` (a summary entry or nil).
local function ahead(mine, theirs)
	if not mine then return false end
	if not theirs then return true end
	if mine.t ~= theirs.t then return mine.t > theirs.t end
	return mine.d ~= theirs.d
end

-- true when `theirs` (a summary entry) may hold something `mine` (a group or nil) lacks: newer, or as new but different.
-- Two records of one author written in the same second travel apart (one REC per set): when one is lost, the times are
-- equal and only the digest tells.
local function newer(theirs, mine)
	if not mine then return true end
	if theirs.t ~= mine.t then return theirs.t > mine.t end
	return theirs.d ~= mine.d
end

---------------------------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------------------------
local function send(dist, msg, opts)
	if not ns.Transport then return nil end
	return ns.Transport:Send(dist, msg, opts)
end

-- REC messages for a list of { set, rec } entries, split by set and by size. `pause`, when given, is called after each
-- message: the stream yields there.
local function buildRecords(entries, dist, target, keyPrefix, pause)
	local bySet = {}
	for _, e in ipairs(entries) do
		local list = bySet[e[1]]
		if not list then list = {} bySet[e[1]] = list end
		list[#list + 1] = e[2]
	end
	local Config = ns.Config
	local count = 0
	for _, set in ipairs(store().SET_ORDER) do
		local list = bySet[set]
		if list then
			sort(list, function(a, b) return tostring(a.id) < tostring(b.id) end)
			local batch, size, part = {}, 0, 0
			local def = store().SETS[set] or {}
			local function flush()
				if #batch == 0 then return end
				part = part + 1
				local key = keyPrefix and (keyPrefix .. "|" .. set .. "|" .. part) or nil
				local same = not key and dist == "WHISPER" and ns.Transport ~= nil
					and ns.Transport:Pending("WHISPER") >= Sync.BACKLOG
				if same then   -- #580: the same records to the same character wait once, in the place of the first
					local ids = {}
					for i, rec in ipairs(batch) do ids[i] = tostring(rec.id) end
					key = "W|" .. lowerName(target) .. "|" .. set .. "|" .. hash().Fast(table.concat(ids, ","))
				end
				send(dist, { t = "REC", s = set, r = batch }, {
					target = target, key = key, keepPlace = same or nil,
					officerOnly = store().IsOfficerTool(set) or nil,   -- never on GUILD, only to an officer (OFF-05)
					prio = def.bulk and "BULK" or nil,
				})
				count = count + 1
				state.stats.recSent = state.stats.recSent + 1
				batch, size = {}, 0
				if pause then pause() end
			end
			for _, rec in ipairs(list) do
				local bytes = Config and Config.EstimateSize(rec) or 200
				local alone = def.aloneOver ~= nil and bytes > def.aloneOver   -- a long page travels alone (SPEC-15 §3.6)
				if size > 0 and (alone or size + bytes > Sync.REC_BYTES or #batch >= Sync.MAX_REC) then flush() end
				batch[#batch + 1] = rec
				size = size + bytes
				if alone then flush() end
			end
			flush()
		end
	end
	return count
end

local after   -- below

-- true while the send queue has room for what a stream builds.
local function streamRoom()
	return not ns.Transport or ns.Transport:Pending() < Sync.STREAM_ROOM
end

-- One step of the streams: STREAM_STEP messages at most, taken from the streams in turn, then the next step in
-- STREAM_EVERY seconds while any stream has records left. In combat the timer waits (after); in an instance the
-- streams are dropped, the HELLO after it compares again (SPEC-02 §4.8).
local function streamStep()
	state.streamTimer = nil
	local streams = state.streams
	if state.paused then
		state.stats.streamsDropped = state.stats.streamsDropped + #streams
		for _, job in ipairs(streams) do   -- a push left halfway may go again: forget what was remembered of that peer
			local peer = job.key and job.key:match("^[PO]|(.+)$")
			if peer then state.pushed[peer] = nil end
		end
		state.streams = {}
		return
	end
	local Perf = ns.Perf
	local started = Perf and Perf.Start("sync", "stream step")
	local budget = { left = Sync.STREAM_STEP }
	local turns = #streams
	while turns > 0 and budget.left > 0 and #streams > 0 and streamRoom() do
		turns = turns - 1
		state.streamAt = state.streamAt % #streams + 1
		local job = streams[state.streamAt]
		job.budget = budget
		local ok, err = coroutine.resume(job.co)
		if not ok or coroutine.status(job.co) == "dead" then
			table.remove(streams, state.streamAt)
			state.streamAt = state.streamAt - 1
			state.stats.streamsDone = state.stats.streamsDone + 1
			if not ok and geterrorhandler then geterrorhandler()(err) end
		end
	end
	state.stats.streamSteps = state.stats.streamSteps + 1
	if started then Perf.Stop("sync", "stream step", started) end
	if #streams > 0 then state.streamTimer = after(Sync.STREAM_EVERY, streamStep) end
end

-- Sends `entries` ({ set, rec } each) as REC messages. A short list goes at once; a long one becomes a stream. `streamKey`
-- names what the stream is for ("P|<target>": a push): while one with the same key runs, another is not started.
-- Returns the number of messages built now, or 1 for a stream that was started (0 when it was left out).
local function sendRecords(entries, dist, target, keyPrefix, streamKey)
	if #entries <= Sync.STREAM_OVER then return buildRecords(entries, dist, target, keyPrefix) end
	streamKey = streamKey or keyPrefix   -- an answer asked for again while it is still being sent is one answer
	local streams = state.streams
	if streamKey then
		for _, job in ipairs(streams) do
			if job.key == streamKey then
				state.stats.streamsSame = state.stats.streamsSame + 1
				return 0
			end
		end
	end
	if #streams >= Sync.STREAMS_MAX then
		state.stats.streamsDropped = state.stats.streamsDropped + 1
		return 0
	end
	local job = { key = streamKey, records = #entries }
	job.co = coroutine.create(function()
		buildRecords(entries, dist, target, keyPrefix, function()
			state.stats.streamMessages = state.stats.streamMessages + 1
			job.budget.left = job.budget.left - 1
			if job.budget.left <= 0 or not streamRoom() then coroutine.yield() end
		end)
	end)
	streams[#streams + 1] = job
	state.stats.streamsStarted = state.stats.streamsStarted + 1
	if #streams > state.stats.streamsPeak then state.stats.streamsPeak = #streams end
	if not state.streamTimer then state.streamTimer = after(0, streamStep) end
	return 1
end

-- Several lists, each with its own queue key, as one answer: at once when they are short together, else one stream.
-- `parts` = { { entries, keyPrefix }, ... }. Returns the number of messages built now, or 1 for a stream started.
local function sendParts(parts, dist, target, streamKey)
	local total = 0
	for _, p in ipairs(parts) do total = total + #p[1] end
	if total == 0 then return 0 end
	if total <= Sync.STREAM_OVER then
		local n = 0
		for _, p in ipairs(parts) do n = n + buildRecords(p[1], dist, target, p[2]) end
		return n
	end
	local streams = state.streams
	for _, job in ipairs(streams) do
		if job.key == streamKey then
			state.stats.streamsSame = state.stats.streamsSame + 1
			return 0
		end
	end
	if #streams >= Sync.STREAMS_MAX then
		state.stats.streamsDropped = state.stats.streamsDropped + 1
		return 0
	end
	local job = { key = streamKey, records = total }
	job.co = coroutine.create(function()
		local function pause()
			state.stats.streamMessages = state.stats.streamMessages + 1
			job.budget.left = job.budget.left - 1
			if job.budget.left <= 0 or not streamRoom() then coroutine.yield() end
		end
		for _, p in ipairs(parts) do buildRecords(p[1], dist, target, p[2], pause) end
	end)
	streams[#streams + 1] = job
	state.stats.streamsStarted = state.stats.streamsStarted + 1
	if #streams > state.stats.streamsPeak then state.stats.streamsPeak = #streams end
	if not state.streamTimer then state.streamTimer = after(0, streamStep) end
	return 1
end

---------------------------------------------------------------------------------------------------------------------
-- What a push carries (M25.1, SPEC-28 §1.1)
---------------------------------------------------------------------------------------------------------------------
-- A push is { [group name] = item }, item = { since, equal, at, sig }: the records newer than `since` (WHOLE: every
-- record), remembered under `at` with the two newest times `sig` once it went. A summary keeps one digest per author, the
-- Store accepts record by record by rules the summary does not know, and a refusal does not come back: so what was
-- pushed for a pair of newest times is not pushed again for the same pair, however long ago. Only a newer record on
-- either side starts a push again. `equal` (the same newest time, another digest: somewhere older one of the two has
-- something else) takes every record whose version did not go to that peer yet: one that went and left the digest
-- different was refused, or the difference is on the other side.
local WHOLE = -1

local function versionOf(rec) return tostring(rec.rev) .. ":" .. tostring(rec.time) end

local function goes(e, item, memory)
	if item.equal then return memory[e[4]] ~= versionOf(e[2]) end
	return item.since == WHOLE or (e[2].time or 0) > item.since
end

local function memoryOf(sender)
	local key = lowerName(sender)
	local m = state.pushed[key]
	if not m then m = {} state.pushed[key] = m end
	return m
end

local function recordsOf(authors, class, sender)
	local groups, entries, memory = Sync:Groups(class), {}, memoryOf(sender)
	for name, item in pairs(authors) do
		local g = groups[name]
		if g then
			for _, e in ipairs(g.records) do
				if goes(e, item, memory) then entries[#entries + 1] = e end
			end
		end
	end
	return entries
end

-- Adds the group `g` (`name` in its class) to the push `into` for `sender`, whose summary says `theirs` of it. `scope`
-- keeps apart the classes of records, which share the keys of their authors. A sender with an older newest time gets
-- the records newer than it; one without the author gets them all; one with the same newest time and another digest gets
-- those it was not pushed yet.
local function offer(into, sender, scope, name, g, theirs)
	local item = { since = (theirs and theirs.t < g.t) and theirs.t or WHOLE, equal = theirs ~= nil and theirs.t >= g.t,
		at = scope .. g.key, sig = g.t .. "|" .. (theirs and theirs.t or "-") }
	local memory = memoryOf(sender)
	local fresh = memory[item.at] ~= item.sig
	if fresh and item.equal then
		fresh = false
		for _, e in ipairs(g.records) do
			if goes(e, item, memory) then fresh = true break end
		end
	end
	if fresh then
		into[name] = item
		return
	end
	local s = state.stats
	s.pushRepeats = s.pushRepeats + 1
	local seen = {}
	for _, e in ipairs(g.records) do
		if not seen[e[1]] and (item.since == WHOLE or (e[2].time or 0) > item.since) then
			seen[e[1]] = true
			s.pushRepeatSets[e[1]] = (s.pushRepeatSets[e[1]] or 0) + 1
		end
	end
end

-- The groups of `from` added to those waiting in `into`: the older `since` of the two wins.
local function merge(into, from)
	for name, item in pairs(from) do
		local old = into[name]
		if not old then
			into[name] = item
		else
			old.since = min(old.since, item.since)
			old.equal = old.equal and item.equal
			if item.at then old.at, old.sig = item.at, item.sig end
		end
	end
end

-- The push of `entries` to `sender` went: the versions of its records and its pairs of newest times are remembered
-- (`...`: one or more tables of items).
local function remember(sender, entries, ...)
	local memory = memoryOf(sender)
	for _, e in ipairs(entries) do memory[e[4]] = versionOf(e[2]) end
	for i = 1, select("#", ...) do
		for _, item in pairs((select(i, ...))) do
			if item.at then memory[item.at] = item.sig end
		end
	end
end

local function fighting() return compat().InCombat() end
-- in a fight, or in the random pause after it (SPEC-02 §4.8)
local function holding() return fighting() or (state.calmAt ~= nil and now() < state.calmAt) end

-- A cancellable one-shot timer, remembered so a change of guild cancels it. One that runs out in combat waits
-- COMBAT_RETRY seconds more, again and again until the fight is over (#580), and then to the end of the random pause
-- after it: HELLO, pushes, requests, the local batch.
after = function(seconds, fn)
	local handle = {}
	local owner = state
	local function arm(wait)
		handle.timer = compat().NewTimer(wait, function()
			if holding() then
				owner.stats.postponed = owner.stats.postponed + 1
				arm(fighting() and Sync.COMBAT_RETRY or state.calmAt - now() + 0.05)
				return
			end
			owner.timers[handle] = nil
			fn()
		end)
		return handle.timer ~= nil
	end
	function handle:Cancel()
		if self.timer and self.timer.Cancel then self.timer:Cancel() end
		owner.timers[self] = nil
	end
	if not arm(seconds) then return nil end
	owner.timers[handle] = handle
	return handle
end

local function count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- true when this client may send a BHELLO: every officer heard recently (and still online) whose HELLO told its version
-- runs one that knows it (SPEC-11 §6.4). An officer heard only through other messages so far (a REC it answered
-- before its own first HELLO, as after a restart of the server) does not count until its HELLO says its version: an
-- older client sends `av` too, so it is recognised at its first HELLO. Without any officer heard it may.
function Sync:BlocksAllowed()
	for name, p in pairs(presentPeers()) do
		local av = state.versions[name]
		if p.officer and av ~= nil and not Sync.KnowsBlocks(av) then return false end
	end
	return true
end

-- Sends a HELLO with the current summary, or a BHELLO with its blocks when this client holds more than BLOCK_OVER
-- authors and every officer heard knows it (the transport keeps either to one per five minutes). `click` (the page's
-- refresh button, #569): counted apart, one per HELLO_EVERY seconds, which is what a receiver handles anyway.
function Sync:SendHello(click)
	local rate = click and "HELLO_CLICK" or nil
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false end
	if state.paused then   -- in an instance: the HELLO comes after leaving it (SPEC-02 §4.8)
		state.stats.pausedHello = state.stats.pausedHello + 1
		return false
	end
	local version = ns.addon and C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
	local av = type(version) == "string" and version:sub(1, 20) or nil
	-- the summary sent is read from the whole store (a change without its event cannot linger), unless a read in slices
	-- has done it since the last HELLO (the scheduled HELLO, M25.2): the records changed after it are in state.pending,
	-- which Groups() applies exactly (#669). Reading it again is not an invalidation: the manifest is not checked again
	if state.fresh == nil or state.rebuild then
		state.rebuild = true
		state.version = state.version + 1   -- the block sums cached for the old read go too
		state.epoch = state.epoch + 1
	end
	state.fresh = nil
	local groups = self:Groups()
	local authors, extra, hb, rc = authorCount(groups), speaksExtra(), speaksHandbook(), speaksCatalogue()
	local ec, mn, bt, au = speaksEcon(), speaksMentor(), speaksBulletin(), speaksAuction()
	local ok
	local inp = ns.InputDevice and ns.InputDevice.Read() or nil   -- controller, or mouse and keyboard (SPEC-05 §1.1)
	local j = (not state.joined) and 1 or nil   -- the first of the session: those who hear it say they are here
	local rs = ns.Rares and ns.Rares.Flag() or nil   -- this client takes rare sightings (SPEC-19 §3.3)
	if authors > Sync.BLOCK_OVER and self:BlocksAllowed() then
		local msg = { t = "BHELLO", b = self:EncodeBlocks(groups), cb = extra and self:EncodeBlocks(groups, true) or nil,
			hbb = hb and self:EncodeBlocks(groups, HB) or nil, rcb = rc and self:EncodeBlocks(groups, RC) or nil,
			ecb = ec and self:EncodeBlocks(groups, EC) or nil, mnb = mn and self:EncodeBlocks(groups, MN) or nil,
			btb = bt and self:EncodeBlocks(groups, BT) or nil, aub = au and self:EncodeBlocks(groups, AU) or nil,
			n = authors, av = av, j = j, rs = rs, inp = inp }
		for _, k in ipairs(Sync.OWN) do
			if speaks(k.kind) then msg[k.bfield] = self:EncodeBlocks(groups, k.field) end
		end
		ok = send("GUILD", msg, { key = "HELLO", rate = rate })
		if ok then
			state.stats.bhellosSent = state.stats.bhellosSent + 1
			state.bhelloAt, state.digested = now(), {}
		end
	else
		local pages = hb and self:EncodeSummary(groups, HB) or ""
		local msg = { t = "HELLO", d = {}, s = self:EncodeSummary(groups),
			c = extra and self:EncodeSummary(groups, true) or nil, hb = pages ~= "" and pages or nil,
			rc = rc and self:EncodeSummary(groups, RC) or nil, ec = ec and self:EncodeSummary(groups, EC) or nil,
			mn = mn and self:EncodeSummary(groups, MN) or nil, bt = bt and self:EncodeSummary(groups, BT) or nil,
			au = au and self:EncodeSummary(groups, AU) or nil, av = av, j = j, rs = rs, inp = inp }
		for _, k in ipairs(Sync.OWN) do
			if speaks(k.kind) then
				local s = self:EncodeSummary(groups, k.field)
				if not (k.sparse and s == "") then msg[k.field] = s end
			end
		end
		ok = send("GUILD", msg, { key = "HELLO", rate = rate })
	end
	if ok then
		if not state.joined then state.joinedAt = now() end
		state.joined = true
		state.stats.hellosSent = state.stats.hellosSent + 1
		emit("SYNC_HELLO", true)
	end
	-- the officers also tell each other what they hold of the restricted records (OFFICER, never GUILD)
	-- the officer tools' records have a summary of their own, `m` (by group; it carries no data, so it goes even before
	-- the channel is proven, OFF-08)
	-- the guild security's records (M21) have a summary of their own, `sc`, only while this client has the sets switched on
	if iAmOfficer() then
		send("OFFICER", { t = "OHELLO", s = self:EncodeSummary(self:Groups(true)), m = self:EncodeSummary(self:Groups("officer")),
			sc = speaks("sc") and self:EncodeSummary(self:Groups("sec")) or nil,
			ap = speaks("ap") and self:EncodeSummary(self:Groups("app")) or nil }, { key = "OHELLO" })
	end
	return ok and true or false
end

-- The refresh button (#569): what this client asked for lately may be asked for again at once. The answerers keep their
-- own limits (ASK_RATE, GUIDES_RATE).
function Sync:ForgetWaits()
	state.asked, state.guidesAsked, state.askedEqual = {}, {}, {}
	-- the pairs of versions asked for already (M25.5) and the providers that failed or the waits after them (M25.6): the
	-- refresh button asks again at once (M25.8)
	for _, tr in pairs(state.tries) do if tr.timer then tr.timer:Cancel() end end
	state.reqDone, state.tries = {}, {}
end

-- /accord sync reset (SPEC-28 SYN-64): every memory of what was pushed, asked or answered and the summary go; the store,
-- the settings and the send queue stay as they are. The next HELLO compares from scratch.
function Sync:ResetMemory()
	Sync:ForgetWaits()
	state.pushed, state.answered, state.served, state.sentBack, state.greeted = {}, {}, {}, {}, {}
	state.holders, state.wanted, state.tries, state.reqDone, state.heardFor = {}, {}, {}, {}, {}
	state.heardFrom = {}
	Sync:Invalidate()
end

local function scheduleHello(range)
	if state.helloTimer then state.helloTimer:Cancel() end
	state.helloTimer = after(between(range), function()
		state.helloTimer = nil
		if state.paused then   -- the resume after the instance schedules the next one (Sync:UpdatePause)
			state.stats.pausedHello = state.stats.pausedHello + 1
			return
		end
		scheduleHello(Sync.HELLO_PERIOD)
		-- the summary is read in slices first (the executor, M25.2), then the HELLO goes
		if not ns.Executor then return Sync:SendHello() end
		local st = state
		ns.Executor:Run("check", "sync HELLO sent", function(yield)
			if st ~= state or state.paused then return end
			pacedRebuild(yield)
			if st == state and not state.paused then Sync:SendHello() end
		end, { key = "sync.hello" })
	end)
end

-- Starts the HELLO cycle (at login, or when the character joins a guild).
function Sync:Start()
	if not self.AUTO then return false end
	if ns.Engine and ns.Engine.Live and ns.Engine.Live.Mode() == "on" then return false end   -- the new engine does it (M30.1)
	if ns.Demo and ns.Demo:IsActive() then return false end   -- demo mode sends nothing: no timer (SPEC-11 §3.1)
	state.startedAt = now()
	scheduleHello(Sync.FirstHelloDelay())
	Sync:UpdatePause()
	return true
end

-- The range of the wait before the first HELLO after login: the more authors a guild has, the more the logins after a
-- server restart spread out (SPEC-11 §6.4: 1000 authors, 10 to 130 seconds).
function Sync.FirstHelloDelay(authors)
	authors = authors or authorCount(Sync:Groups())
	return { Sync.HELLO_DELAY[1], Sync.HELLO_DELAY[1] + Sync.HELLO_DELAY[2] + authors / 10 }
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------------------------
-- Pushes the groups of `authors` (items, above) to `sender` by WHISPER after PUSH_DELAY (one batch per sender).
local function schedulePush(sender, authors)
	if not next(authors) then return end
	local entry = state.push[sender]
	if not entry then
		entry = { authors = {} }
		state.push[sender] = entry
		entry.timer = after(between(Sync.PUSH_DELAY), function()
			state.push[sender] = nil
			if state.paused then state.stats.pausedSkipped = state.stats.pausedSkipped + 1 return end   -- SPEC-02 §4.8
			local records = recordsOf(entry.authors, nil, sender)
			local n = sendRecords(records, "WHISPER", sender, nil, "P|" .. lowerName(sender))
			if n > 0 then
				state.stats.pushes = state.stats.pushes + 1
				remember(sender, records, entry.authors)
			end
		end)
	end
	merge(entry.authors, authors)
end

-- The requests "as new but different" that went out are remembered with that newest time (`byKey`: this client's
-- groups, `list`: the keys asked for, `theirs`: the entries asked for). Sync v2: whoever was asked, since the provider of
-- a group is chosen among its holders and is not the sender of the HELLO any more.
local function rememberAsked(_, list, byKey, theirs)
	local key = "*"
	local memory = state.askedEqual[key]
	if not memory then memory = {} state.askedEqual[key] = memory end
	for _, k in ipairs(list) do
		local mine, other = byKey[k], theirs[k]
		if mine and other and other.t == mine.t then memory[k] = { t = mine.t, theirs = other.d, at = now() } end
	end
end

-- `sender` holds the groups of `theirs` (key -> summary entry) at those versions: remembered as a holder (SYN-40).
local function noteHolders(sender, theirs, keys)
	local lk, t = lowerName(sender), now()
	-- a time further ahead than any record the Store takes is no version anybody can deliver (#667)
	local latest = compat().ServerTime() + store().MAX_FUTURE
	for key in pairs(keys or theirs) do
		local e = theirs[key]
		if e and e.t > latest then
			state.stats.futureClaims = state.stats.futureClaims + 1
			e = nil
		end
		if e then
			local h = state.holders[key]
			if not h then h = {} state.holders[key] = h end
			if not h[lk] then
				local n, oldest, oldestKey = 0, nil, nil
				for k, x in pairs(h) do
					n = n + 1
					if not oldest or x.at < oldest then oldest, oldestKey = x.at, k end
				end
				if n >= Sync.HOLDERS_MAX and oldestKey then h[oldestKey] = nil end
			end
			h[lk] = { name = sender, e = e, at = t }
		end
	end
end

-- The provider for group `key`, whose newest known version is `best` (a summary entry), this client holding `mine` (a
-- group or nil): one of the peers present that hold a version newer than `mine`. The author's own account first; then, when
-- this client holds a vouched row as new for the group (Net/Vouch.lua), any of them by a hash of this client, the group and
-- the peer (SYN-41); without one an officer, whose records need no row (SYN-15). `best` is tried first; when nobody who
-- may serve it holds it and the author's own account is present with an older version (a member claims a version newer
-- than the author holds of its own records: a modified client or a version nobody can serve, #667), that version is
-- asked of the author's account, unless `bestOnly` (that pair was asked for an older version already). Not of an
-- officer or a member: in an honest guild their older copies are only behind, and asking them would spend traffic for
-- nothing (with the sync levels, on every group that differs only in sets not synced). Never another version at the time
-- of `best`: it differs on an older record, and holding it would leave this client "as new but different", which only
-- the author's own summary asks for again (behindOn). Returns name, kind ("own" | "member" | "officer") and the version
-- asked for, or nil.
local function chooseProvider(key, best, mine, noMembers, bestOnly)
	local S, me = store(), myGUID() or ""
	local present = presentPeers()
	local h = state.holders[key] or {}
	local tries = state.tries[key]
	-- a provider that said NACK or stayed silent is skipped for the round (REQ_TRIES_RESET), not for good (M25.8)
	if tries and not tries.timer and now() - tries.at > Sync.REQ_TRIES_RESET then tries = nil end
	local versions, byVersion = {}, {}
	for lk, x in pairs(h) do
		local p = present[x.name]
		if not p then h[lk] = nil
		elseif newer(x.e, mine) and ((x.e.t == best.t and x.e.d == best.d) or (not bestOnly and x.e.t < best.t))
			and not (tries and tries.nacked and tries.nacked[lk]) then
			local vk = x.e.t .. "|" .. x.e.d
			local v = byVersion[vk]
			if not v then
				v = { e = x.e, cands = {}, best = x.e.t == best.t and x.e.d == best.d }
				byVersion[vk] = v
				versions[#versions + 1] = v
			end
			v.cands[#v.cands + 1] = { name = x.name, guid = p.guid, officer = p.officer == true }
		end
	end
	if #versions == 0 then return nil end
	-- `best` first, then the others newest first (at the same time the one most holders have)
	sort(versions, function(a, b)
		if a.best ~= b.best then return a.best end
		if a.e.t ~= b.e.t then return a.e.t > b.e.t end
		if #a.cands ~= #b.cands then return #a.cands > #b.cands end
		return a.e.d < b.e.d
	end)
	local keyTime = ns.Vouch ~= nil and ns.Vouch.KeyTime ~= nil and (ns.Vouch:KeyTime(key) or -1) or -1
	for _, v in ipairs(versions) do
		local cands = v.cands
		for _, c in ipairs(cands) do
			if ownKeysOf(c.guid)[key] or (mine and S:SameAccount(c.guid, mine.author)) then
				if not v.best then state.stats.olderAsked = state.stats.olderAsked + 1 end
				return c.name, "own", v.e
			end
		end
		local pool = cands
		if not v.best then
			-- an older version only from the author's account (above): an officer's or a member's older copy is no reason
			-- to ask, the newest comes when the author or an officer holding it is heard (SYN-15)
			pool = {}
		elseif keyTime < v.e.t or noMembers then
			-- without a vouched row a member's copy could not be checked (SYN-15): an officer who holds that version, or
			-- nobody for now (the group is asked again when the author or such an officer is heard)
			pool = {}
			for _, c in ipairs(cands) do if c.officer then pool[#pool + 1] = c end end
		end
		if #pool > 0 then
			local pick, pickHash
			for _, c in ipairs(pool) do
				local r = Sync.Rank(me .. "|" .. key .. "|" .. c.guid)
				if not pickHash or r < pickHash or (r == pickHash and c.name < pick.name) then pick, pickHash = c, r end
			end
			if not v.best then state.stats.olderAsked = state.stats.olderAsked + 1 end
			return pick.name, pick.officer and "officer" or "member", v.e
		end
	end
	state.stats.noVoucher = state.stats.noVoucher + 1
	return nil
end

-- The fingerprints of this client's manifest rows of `author`: row set -> fingerprint, or nil (no manifest yet).
local function rowsOfAuthor(author)
	local M = ns.Manifest
	if not (M and M.AUTO and M:IsReady()) or type(author) ~= "string" then return nil end
	local out, any = {}, false
	for rowSet, row in pairs(M:AuthorRows(author)) do   -- by the author's index: never every row (#671)
		out[rowSet] = row.f
		any = true
	end
	return any and out or nil
end

-- The newest version of group `key` among its holders: the newest time; at the same time (the holders differ on an older
-- record, often one somebody refused) the version the author's own account holds, else the one most holders have.
local function bestVersion(key)
	local h = state.holders[key]
	if not h then return nil end
	local present, top = presentPeers(), nil
	for _, x in pairs(h) do
		if not top or x.e.t > top then top = x.e.t end
	end
	local counts, own, best, bestN = {}, nil, nil, -1
	for _, x in pairs(h) do
		if x.e.t == top then
			local p = present[x.name]
			if p and ownKeysOf(p.guid)[key] then own = x.e end
			local c = (counts[x.e.d] or 0) + 1
			counts[x.e.d] = c
			if c > bestN or (c == bestN and x.e.d < best.d) then best, bestN = x.e, c end
		end
	end
	return own or best
end

local armRequests   -- below
local aheadInAlways   -- below

-- A provider failed for group `key` (NACK, or silence): the next one is tried, at most REQ_TRIES per round; then the group
-- waits REQ_BACKOFF[round] seconds (growing) before a new round with every holder open again (SYN-42). Records of the
-- group arriving from anybody end it all (onRec).
local function failProvider(key, lk)
	local t = now()
	local tr = state.tries[key]
	if not tr then
		tr = { n = 0, at = t, nacked = {}, rounds = 0 }
		state.tries[key] = tr
	elseif not tr.timer and t - tr.at > Sync.REQ_TRIES_RESET then
		tr.n, tr.at, tr.nacked = 0, t, {}
	end
	state.reqDone[key] = nil   -- not served: the same pair may be asked of the next provider
	if tr.timer then return end   -- waiting for the next round
	tr.n = tr.n + 1
	tr.nacked[lk] = true
	if tr.n < Sync.REQ_TRIES then
		state.wanted[key] = true
		return
	end
	state.stats.tooManyTries = state.stats.tooManyTries + 1
	tr.rounds = tr.rounds + 1
	local wait = Sync.REQ_BACKOFF[min(tr.rounds, #Sync.REQ_BACKOFF)]
	tr.timer = after(wait, function()
		tr.timer = nil
		tr.n, tr.at, tr.nacked = 0, now(), {}
		state.stats.backoffs = state.stats.backoffs + 1
		state.wanted[key] = true
		armRequests()
	end)
end

-- REQ_SILENCE seconds after a request: a group asked of `name` that is still outstanding, with no record of it heard and
-- nothing at all heard from `name`, goes to the next provider as if `name` had said NACK (SYN-42).
local function armSilence(name, keys)
	local lk, sentAt = lowerName(name), now()
	for _, key in ipairs(keys) do
		local d = state.reqDone[key]
		if d then d.to, d.sentAt = lk, sentAt end
	end
	after(Sync.REQ_SILENCE, function()
		if state.paused then return end
		if (state.heardFrom[lk] or -1) >= sentAt then return end   -- it is alive and sending
		local failed
		for _, key in ipairs(keys) do
			local d = state.reqDone[key]
			if d and d.to == lk and d.sentAt == sentAt and (state.heardFor[key] or -1) < sentAt then
				state.stats.silences = state.stats.silences + 1
				failProvider(key, lk)
				failed = true
			end
		end
		if failed then armRequests() end
	end)
end

local reqChunks, reqMessage, reqAllowance, noteReqSent

-- The requests of one round to one provider, split under REQ_BYTES (#670): the keys in order, each part with the
-- fingerprints of the groups held as new but different (`f`) and the sets of the groups wanted in part (`ls`), as the
-- REQ of fireRequests carries them. The size is an estimate of the CBOR bytes (Net/Codec.lua refuses more than
-- MAX_DECODED): a key costs its three times, a row of `lh` one time per set of `ls`, a fingerprint its set and 32 hex.
-- A group whose fingerprints alone exceed the budget goes without them: the provider sends the whole group.
reqChunks = function(p, byKey)
	local chunks, cur = {}, nil
	local budget = Sync.REQ_BYTES
	local function estimate(c, n, nl, u, ub, fb)
		return 16 + n * 18 + nl * (2 + 6 * u) + (c and (c.n - c.nl) or 0) + ub + fb
	end
	for _, k in ipairs(p.keys) do
		local sets = p.levels and p.levels[k]
		local mine = byKey[k]
		local rows, fcost = nil, 0
		if not sets and mine and not (mine.t < p.theirs[k].t) then
			rows = rowsOfAuthor(mine.author)
			if rows then
				fcost = 8
				for set in pairs(rows) do fcost = fcost + #set + 36 end
				if fcost > budget / 2 then rows, fcost = nil, 0 end
			end
		end
		local addU, addUB = 0, 0
		if cur and sets then
			for _, set in ipairs(sets) do
				if not cur.union[set] then addU, addUB = addU + 1, addUB + #set + 2 end
			end
		end
		if cur and estimate(cur, cur.n + 1, cur.nl + (sets and 1 or 0), cur.u + addU, cur.ub + addUB, cur.fb + fcost) > budget then
			cur = nil
		end
		if not cur then
			cur = { keys = {}, rows = {}, union = {}, n = 0, nl = 0, u = 0, ub = 0, fb = 0 }
			chunks[#chunks + 1] = cur
		end
		cur.keys[#cur.keys + 1] = k
		cur.n = cur.n + 1
		cur.rows[k] = rows
		cur.fb = cur.fb + fcost
		if sets then
			cur.nl = cur.nl + 1
			for _, set in ipairs(sets) do
				if not cur.union[set] then
					cur.union[set] = true
					cur.u, cur.ub = cur.u + 1, cur.ub + #set + 2
				end
			end
		end
	end
	return chunks
end

-- The REQ of one part (reqChunks) to the provider of `p`.
-- `w`: the newest time expected of each group (a provider holding it older says NACK); `h`: the newest time this
-- client holds of it, so only the newer records come (M25.1), or -1 for the whole group (none held, or the same
-- newest time with another digest: the difference is older)
-- `f` (REQ2's fingerprints, SPEC-28 §6): for a group held as new but different, the fingerprints of this client's
-- manifest rows of that author, so the provider sends only the sets whose rows differ
-- sync levels (M25.7): for the groups of which this client syncs only some sets, `ls` lists those sets once (all such
-- groups of the request together) and `lh[i]` the newest time it holds of each of them in group i, in the order of
-- `ls` (-1: none held, or a set of another kind); `lh[i]` = -2 for a whole group. The provider sends only the newer
-- records of those sets, or says there is nothing newer (NACK `n`)
reqMessage = function(p, chunk, byKey)
	local s = state.stats
	local w, have, fps, held, union = {}, {}, nil, nil, nil
	for i, k in ipairs(chunk.keys) do
		w[i] = p.theirs[k].t
		local mine = byKey[k]
		local sets = p.levels and p.levels[k]
		have[i] = (mine and mine.t < p.theirs[k].t) and mine.t or -1
		if sets then
			have[i] = -1
			held, union = held or {}, union or {}
			held[i] = heldPerSet(mine, sets)
			for _, set in ipairs(sets) do union[set] = true end
			s.levelPartial = s.levelPartial + 1
		elseif chunk.rows[k] then
			fps = fps or {}
			fps[#fps + 1] = { k = k, f = chunk.rows[k] }
		end
	end
	local ls, lh
	if held then
		ls, lh = {}, {}
		for set in pairs(union) do ls[#ls + 1] = set end
		sort(ls)
		for i = 1, #chunk.keys do
			if held[i] then
				local row = {}
				for j, set in ipairs(ls) do row[j] = held[i][set] or -1 end
				lh[i] = row
			else
				lh[i] = -2
			end
		end
	end
	return { t = "REQ", s = "*", a = chunk.keys, w = w, h = have, f = fps, ls = ls, lh = lh }
end

-- How many REQ this client may still send to `name` in the current minute: fewer than the REQ_ALL_RATE its provider
-- handles from one sender, so a request split in parts is not refused as a flood (#670).
reqAllowance = function(name)
	local r = state.reqSent[lowerName(name)]
	if not r or now() - r.at >= Sync.REQ_ALL_RATE[2] then return Sync.REQ_PER_PROVIDER end
	return max(0, Sync.REQ_PER_PROVIDER - r.n)
end

noteReqSent = function(name)
	local lk, t = lowerName(name), now()
	local r = state.reqSent[lk]
	if not r or t - r.at >= Sync.REQ_ALL_RATE[2] then
		r = { at = t, n = 0 }
		state.reqSent[lk] = r
	end
	r.n = r.n + 1
end

-- One round of requests: every group wanted that some holder has newer goes to its provider, one REQ per provider, with
-- `w` the newest time expected of each group (a provider that holds it older answers NACK).
local function fireRequests()
	state.reqTimer = nil
	if state.paused then   -- SPEC-02 §4.8: what was wanted is asked after the instance, at the next HELLO heard
		state.stats.pausedSkipped = state.stats.pausedSkipped + 1
		state.wanted = {}
		return
	end
	local byKey = {}
	for _, g in pairs(Sync:Groups()) do byKey[g.key] = g end
	local per, order = {}, {}
	for key in pairs(state.wanted) do
		local mine = byKey[key]
		-- sync levels (SYN-22): a group of a kind none of whose sets this client syncs now is not asked for (its holders are
		-- kept: Sync:Want asks when its page opens); one of a kind it syncs only some sets of asks for those sets (`l`)
		local levels, skip = nil, false
		if Sync.LEVELS then
			local kind = kindOfKey(key, mine)
			local want, total = {}, 0
			if kind then want, total = wantedOf(kind) end
			if #want == 0 then skip = true
			elseif #want < total then levels = want end
		end
		if skip then state.stats.levelSkipped = state.stats.levelSkipped + 1 else
		local best = bestVersion(key)
		-- M25.1's rule, in v2: the same pair of versions (the newest known, the one held) is asked for once; when an answer
		-- came and this client is still behind by the same pair, what came was not taken (a Store rule) and asking again
		-- would bring the same. Only a newer version on either side asks again, or REQ_AGAIN later (an answer lost).
		-- A member's copy that could not be checked (no vouched row) does not count: the author's account or an officer
		-- is asked for the same pair then.
		-- a request for some sets only leaves this client behind on the group: that pair is done until the newest version
		-- or the sets wanted change, whatever this client holds then
		local sig = best and (best.t .. "|" .. best.d .. "|" .. (levels and ("L|" .. concat(levels, ","))
			or (mine and (mine.t .. "|" .. mine.d) or "-")))
		local done = state.reqDone[key]
		if done and (done.sig ~= sig or (now() - done.at >= Sync.REQ_AGAIN and (state.heardFor[key] or -1) < done.at)) then
			done = nil   -- another pair, or nothing of the group came in REQ_AGAIN: the answer was lost
		end
		-- a pair asked of somebody for an older version only (#667, `older`) is asked again for `best` itself, of the
		-- author's account or an officer as soon as one holds it, never for the same older version
		local name, kind, chosen
		if best and newer(best, mine) and not (done and (done.own or done.officer)) then
			name, kind, chosen = chooseProvider(key, best, mine, done ~= nil and done.member ~= nil, done ~= nil and done.older ~= nil)
		end
		if best and newer(best, mine) and not name and done then
			state.stats.reqRepeats = state.stats.reqRepeats + 1
		elseif name then
			-- what the pair was before, to undo it when the request does not go (#670)
			local flag = (chosen and (chosen.t ~= best.t or chosen.d ~= best.d)) and "older" or kind
			local undo = { done = done, had = done and done[flag] }
			done = done or { sig = sig, at = now() }
			done[flag] = true
			state.reqDone[key] = done
			if name then
				local p = per[name]
				if not p then
					p = { keys = {}, theirs = {}, kind = kind, undo = {} }
					per[name] = p
					order[#order + 1] = name
				end
				p.keys[#p.keys + 1] = key
				p.theirs[key] = chosen or best
				p.undo[key] = { undo.done, flag, undo.had }
				if levels then
					p.levels = p.levels or {}
					p.levels[key] = levels
				end
				if kind == "own" then p.kind = "own" end
			end
		end
		end
	end
	state.wanted = {}
	sort(order)
	local s, sent, later = state.stats, false, false
	-- a group that did not go (#670): asked for again in a later round, as if this one had not taken it
	local function putBack(p, keys)
		for _, k in ipairs(keys) do
			local u = p.undo[k]
			if u[1] then u[1][u[2]] = u[3] else state.reqDone[k] = nil end
			state.wanted[k] = true
		end
		later = true
	end
	for _, name in ipairs(order) do
		local p = per[name]
		sort(p.keys)
		local chunks = reqChunks(p, byKey)
		local allowed = reqAllowance(name)
		for c, chunk in ipairs(chunks) do
			if c > allowed then
				state.stats.reqSplitLater = state.stats.reqSplitLater + 1
				putBack(p, chunk.keys)
			elseif send("WHISPER", reqMessage(p, chunk, byKey), { target = name }) then
				noteReqSent(name)
				rememberAsked(name, chunk.keys, byKey, p.theirs)
				armSilence(name, chunk.keys)
				local at = now()
				for _, k in ipairs(chunk.keys) do state.pendingKey[k] = at end
				sent = true
				s.requests = s.requests + 1
				if #chunks > 1 then s.reqSplit = s.reqSplit + 1 end
				if p.kind == "own" then s.reqToOwn = s.reqToOwn + 1
				elseif p.kind == "officer" then s.reqToOfficers = s.reqToOfficers + 1
				else s.reqToMembers = s.reqToMembers + 1 end
			else
				state.stats.reqNotSent = state.stats.reqNotSent + 1
				putBack(p, chunk.keys)
			end
		end
	end
	if later and not state.splitTimer then   -- after the window of the providers' REQ_ALL_RATE (#670)
		state.splitTimer = after(Sync.REQ_SPLIT_WAIT, function()
			state.splitTimer = nil
			armRequests()
		end)
	end
	if sent then emit("SYNC_LOADING") end   -- a page that waits says so (SYN-21, UI/Shell.lua)
end

armRequests = function()
	if state.reqTimer or not next(state.wanted) then return end
	state.reqTimer = after(between(Sync.REQ_DELAY), fireRequests)
end

-- `sender` holds the author keys in `wanted` newer than this client (`theirs`: its summary, or the part a DIGEST or a
-- presence reply gave): they are asked for after REQ_DELAY, of the provider chosen then among every holder heard (SYN-40,
-- SYN-41), unless they arrived meanwhile.
local function scheduleReq(sender, theirs, wanted)
	if not next(wanted) then return end
	noteHolders(sender, theirs, wanted)
	for key in pairs(wanted) do state.wanted[key] = true end
	armRequests()
end

-- NACK2 (SPEC-28 §6, SYN-42): `sender` cannot serve the keys of msg.a: the next provider is tried, at most REQ_TRIES per
-- group in REQ_TRIES_RESET seconds.
local function onNack(msg, sender)
	local lk = lowerName(sender)
	-- `n` (sync levels, M25.7): the groups asked for some sets only, of which the provider holds nothing newer than this
	-- client: answered, as if their records had come (no next provider, no silence, the page stops waiting)
	if type(msg.n) == "table" then
		local t = now()
		state.stats.nothingNewHeard = state.stats.nothingNewHeard + 1
		for i, key in ipairs(msg.n) do
			if i > 500 then break end
			if type(key) == "number" then
				state.heardFor[key] = t
				local tr = state.tries[key]
				if tr then
					if tr.timer then tr.timer:Cancel() end
					state.tries[key] = nil
				end
			end
		end
		state.heardFrom[lk] = t
		emit("SYNC_LOADING")
	end
	if type(msg.a) ~= "table" or not msg.a[1] then return end
	state.stats.nacksHeard = state.stats.nacksHeard + 1
	for i, key in ipairs(msg.a) do
		if i > 500 then break end
		if type(key) == "number" then
			local h = state.holders[key]
			if h and not msg.b then h[lk] = nil end
			-- a late NACK of a provider already given up for silence says nothing about the one asked now
			local d = state.reqDone[key]
			if not (d and d.to and d.to ~= lk) then failProvider(key, lk) end
		end
	end
	armRequests()
end

-- The handbook's pages are asked for, never pushed (SPEC-15 §3.6): REQ { s = "handbook", g = 1 } by WHISPER to `sender`
-- after HB_REQ_DELAY (and not before HB_REQ_AFTER from the start), for the keys still behind then; the answer goes on GUILD.
-- The summaries of Sync.OWN with `asked` (the Builds destination's set, SPEC-24 §7.6) the same, with s = their set:
-- `set` is "handbook" or that set, `tag` the `extra` of its groups.
local function scheduleGuildReq(set, tag, sender, theirs, wanted)
	if not next(wanted) then return end
	local at = set .. "|" .. sender
	-- sync levels (SYN-22): the handbook and the builds kit are asked for only once their page opened; until then what
	-- `sender` holds newer is kept (Sync:Want asks for it then)
	if not Sync.Wanted(set) then
		local later = state.later[at]
		if not later then later = { tag = tag, keys = {}, theirs = {} } state.later[at] = later end
		for key in pairs(wanted) do
			later.keys[key] = true
			later.theirs[key] = theirs[key]
		end
		state.stats.levelSkipped = state.stats.levelSkipped + 1
		return
	end
	local entry = state.hbreq[at]
	if not entry then
		entry = { keys = {}, theirs = {} }
		state.hbreq[at] = entry
		local wait = between(Sync.HB_REQ_DELAY)
		-- a page opened asks now; without the levels, not before HB_REQ_AFTER from the start
		if state.startedAt and Sync.HB_REQ_AFTER > 0 and not (Sync.LEVELS and state.open[set]) then
			wait = max(wait, Sync.HB_REQ_AFTER - (now() - state.startedAt))
		end
		entry.timer = after(wait, function()
			state.hbreq[at] = nil
			if state.paused then state.stats.pausedSkipped = state.stats.pausedSkipped + 1 return end   -- SPEC-02 §4.8
			if not store().IsActive(set) then return end
			local byKey = {}
			for _, g in pairs(Sync:Groups()) do if g.extra == tag then byKey[g.key] = g end end
			local list = {}
			for key in pairs(entry.keys) do
				local mine, other = byKey[key], entry.theirs[key]
				if other and newer(other, mine) then list[#list + 1] = key end
			end
			if #list == 0 then return end
			sort(list)
			if send("WHISPER", { t = "REQ", s = set, g = 1, a = list }, { target = sender }) then
				rememberAsked(sender, list, byKey, entry.theirs)
				local t = now()
				for _, key in ipairs(list) do state.pendingKey[key] = t end
				emit("SYNC_LOADING")
			end
			if set == "handbook" then state.stats.hbRequests = state.stats.hbRequests + 1
			else state.stats.bkRequests = state.stats.bkRequests + 1 end
		end)
	end
	for key in pairs(wanted) do
		entry.keys[key] = true
		entry.theirs[key] = theirs[key]
	end
end
local function scheduleHandbookReq(sender, theirs, wanted) scheduleGuildReq("handbook", HB, sender, theirs, wanted) end

-- The keys of `theirs` (key -> { d, t }) that this client is behind on and `member` may deliver (the same author, its
-- account, or `member` is an officer), compared with `groups` (this client's summary, or the part a DIGEST covers).
-- "As new but different" is not asked of `sender` again for the same newest time (M25.1: what it sent was not taken).
local function behindOn(theirs, member, groups, sender)
	local S, target = store(), member.guid
	local myKeys = {}
	for author, g in pairs(groups) do myKeys[g.key] = author end
	local senderOfficer = member.officer == true
	-- the sender's own groups in the summaries of M15 and M16 (Sync.OWN): without them a non-officer author who comes back
	-- was never asked for those records, which waited for the newcomer's next HELLO (up to HELLO_PERIOD)
	local ownKeys = {}
	for _, k in ipairs(Sync.OWN) do ownKeys[Sync.KeyOf(Sync.OwnName(k.kind, target))] = true end
	local wanted, asked = {}, state.askedEqual["*"]
	for key, entryTheirs in pairs(theirs) do
		local name = myKeys[key]
		local mine = name and groups[name]
		-- as new but different counts only from the author's own account, which cannot be the one that lacks a record
		-- (anybody else may be: asking it would spend traffic for nothing)
		if newer(entryTheirs, mine) and (mine == nil or entryTheirs.t > mine.t or S:SameAccount(target, mine.author)) then
			-- sync v2 (SPEC-28 SYN-12): any member may deliver; the provider is chosen among the holders (chooseProvider)
			local canDeliver = true
			-- this includes the client's own records: after a lost or older saved file it gets its versions back,
			-- so its next write does not start again from rev 1
			if canDeliver then
				-- once per newest time; again after REQ_AGAIN only when nothing of that group arrived since (the answer was
				-- lost: sync v2 asks one provider). Records that came and left it different were refused: not again.
				-- For a kind whose records take another record's time (`stamp`: the ballots carry their poll's time), once
				-- per digest of the author too: its group gets new records at the same newest time, and the time alone never
				-- asked again for one that was lost on GUILD (CI 2026-12-10, test_polls)
				local a = asked and asked[key]
				if mine and entryTheirs.t == mine.t and type(a) == "table" and a.t == mine.t
					and (a.theirs == entryTheirs.d or not stampedKind(kindOfGroup(mine)))
					and (now() - a.at < Sync.REQ_AGAIN or (state.heardFor[key] or -1) >= a.at) then
					state.stats.reqRepeats = state.stats.reqRepeats + 1
				else
					wanted[key] = true
				end
			end
		end
	end
	return wanted
end

-- Remembers the version a sender announced and asks the server for a fresh roster now and then (it answers later,
-- throttled): the roster says who is online.
local function heardHello(msg, sender, member)
	-- every sender's version: BlocksAllowed reads the officers', a DIGEST is read by its sender's (NET-05)
	if type(msg.av) == "string" then state.versions[sender] = msg.av:sub(1, 20) end
	-- a client that sends the summary of M14 knows its sets and its messages (the notary of the polls, SPEC-18 §5.2)
	state.bulletin[sender] = (msg.bt ~= nil or msg.btb ~= nil) or nil
	local t = now()
	if not state.rosterAsked or t - state.rosterAsked > 60 then
		state.rosterAsked = t
		compat().Guild.RequestRoster()
	end
end

-- The presence reply (2026-11-28): somebody who has just logged in or reloaded knows nobody until a message reaches
-- them, and a client with nothing to push or ask stays silent. So the first HELLO of a session is answered with one tiny
-- whisper after a random pause. Not by a client whose own first HELLO is still to come: that one tells them anyway.
-- Sync v2 (SYN-32): instead of pushing, the reply carries in `d` the summary entries (11 bytes each, no data) of the
-- groups this client is ahead of the newcomer in (`ahead`, a list of groups), and then goes after PUSH_DELAY: the newcomer
-- asks for them at once, of the provider it chooses among all who said so.
local function encodeEntries(list)
	sort(list, function(a, b) return a.key < b.key end)
	local out = {}
	for i, g in ipairs(list) do
		if i > Sync.DIGEST_MAX then break end
		out[i] = be(g.key, 4) .. be(g.d, 3) .. be(max(0, min(floor(g.t), 4294967295)), 4)
	end
	return concat(out)
end

-- true when this client is among the HI_REPLIERS peers (itself included) with the smallest hash of the newcomer's GUID
-- and theirs: the few who answer a newcomer for the groups of others (SYN-41: spread without coordination).
local function busy()
	return ns.Transport ~= nil and ns.Transport:Pending() >= Sync.BUSY_QUEUE
end

local function amongRepliers(targetGUID)
	if busy() then return false end
	local me = myGUID()
	if not me or type(targetGUID) ~= "string" then return true end
	local H = hash()
	local mine, before = Sync.Rank(targetGUID .. "|" .. me), 0
	for _, p in pairs(presentPeers()) do
		if p.guid ~= targetGUID and p.guid ~= me then
			local v = Sync.Rank(targetGUID .. "|" .. p.guid)
			if v < mine or (v == mine and p.guid < me) then
				before = before + 1
				if before >= Sync.HI_REPLIERS then return false end
			end
		end
	end
	return true
end

-- true when this client is an officer and among the OFFICER_REPLIERS officers heard recently with the smallest rank for
-- the newcomer: they answer for the groups of others too, so a newcomer without vouched rows learns officers that hold
-- them (a member's copy could not be checked, SYN-15), and its requests are shared between them.
local function officerReplier(targetGUID)
	if busy() then return false end
	local me = myGUID()
	if not (me and iAmOfficer() and type(targetGUID) == "string") then return false end
	local mine, before = Sync.Rank(targetGUID .. "|" .. me), 0
	for _, p in pairs(presentPeers()) do
		if p.officer and p.guid ~= targetGUID and p.guid ~= me then
			local v = Sync.Rank(targetGUID .. "|" .. p.guid)
			if v < mine or (v == mine and p.guid < me) then
				before = before + 1
				if before >= Sync.OFFICER_REPLIERS then return false end
			end
		end
	end
	return true
end

-- Sync levels (M25.7): the presence reply only speeds up the level "always" (a page's sets are asked for when it opens,
-- of the holders heard in the HELLOs), so it lists a group only when this client holds records of that level newer than
-- the newcomer's newest record of the group. Without the levels every group ahead.
aheadInAlways = function(g, theirs)
	if not Sync.LEVELS then return true end
	local since = theirs and theirs.t or -1
	for _, e in ipairs(g.records or {}) do
		if Sync.ALWAYS[e[1]] and (e[2].time or 0) > since then return true end
	end
	return false
end

local function greet(msg, sender, ahead, member)
	if msg.j ~= 1 or not state.joined then return end
	local key, t = lowerName(sender), now()
	local last = state.greeted[key]
	local recent = last ~= nil and t - last < Sync.HI_EVERY
	-- sync v2: the groups of this client's own account always (it serves them first hand); those of others only from the
	-- HI_REPLIERS chosen by hash; a client with nothing to say and not chosen stays silent, unless the newcomer must hear
	-- that it takes rare sightings (SPEC-19 §3.3)
	local chosen = amongRepliers(member and member.guid) or officerReplier(member and member.guid)
	local me, S = myGUID(), store()
	local list = {}
	for _, g in ipairs(ahead or {}) do
		if chosen or (me and S:SameAccount(me, g.author)) then list[#list + 1] = g end
	end
	local rs = ns.Rares and ns.Rares.Flag() or nil
	-- the bare presence reply at most once per HI_EVERY; one with groups ahead whenever there are some (the first HELLO of
	-- a session is handled at most once a minute per sender anyway)
	if #list == 0 and (recent or (not chosen and not rs)) then
		state.stats.hiSkipped = state.stats.hiSkipped + 1
		return
	end
	state.greeted[key] = t
	local d = #list > 0 and encodeEntries(list) or nil
	after(between(d and Sync.PUSH_DELAY or Sync.HI_DELAY), function()
		if state.paused then return end
		if send("WHISPER", { t = "REC", s = Sync.HI_SET, r = {}, rs = ns.Rares and ns.Rares.Flag() or nil, d = d,
			inp = ns.InputDevice and ns.InputDevice.Read() or nil },
			{ target = sender, key = "HI|" .. key }) then
			state.stats.hiSent = state.stats.hiSent + 1
		end
	end)
end

-- true when a HELLO or BHELLO of `sender` may be handled now: one per HELLO_EVERY seconds (SPEC-11 §6.3). One that comes
-- sooner is counted (`flood`) but not lost: only the latest is kept and handled when the time is up, because an honest
-- client that logs in again (a /reload) sends its next HELLO within the minute.
local function helloAllowed(msg, sender, handler)
	local key, t = lowerName(sender), now()
	local last = state.heard[key]
	if last and t - last < Sync.HELLO_EVERY then
		state.stats.flood = state.stats.flood + 1
		local wait = state.waiting[key]
		if wait then
			wait.msg, wait.sender, wait.handler = msg, sender, handler
		else
			wait = { msg = msg, sender = sender, handler = handler }
			state.waiting[key] = wait
			after(Sync.HELLO_EVERY - (t - last) + 0.05, function()
				if state.waiting[key] ~= wait then return end
				state.waiting[key] = nil
				if state.paused then return end   -- the HELLO after the instance asks for it again (SPEC-02 §4.8)
				wait.handler(wait.msg, wait.sender)
			end)
		end
		return false
	end
	state.heard[key] = t
	return true
end

local function onHello(msg, sender)
	local theirs = Sync.DecodeSummary(msg.s)
	if not theirs then return end
	-- NET-05: the summary per author of a v0.8 or v0.9 client is not compared (Sync.LegacyBase)
	local legacy = Sync.LegacyBase(msg.av)
	if legacy then theirs = {} end
	-- the extra summary, from a client that sends it (and when this one speaks it)
	local more = speaksExtra() and Sync.DecodeSummary(msg.c) or nil
	for key, entry in pairs(more or {}) do theirs[key] = entry end
	-- the catalogue's summary, likewise apart
	local recipes = speaksCatalogue() and Sync.DecodeSummary(msg.rc) or nil
	for key, entry in pairs(recipes or {}) do theirs[key] = entry end
	-- the summary of M13, likewise apart
	local economy = speaksEcon() and Sync.DecodeSummary(msg.ec) or nil
	for key, entry in pairs(economy or {}) do theirs[key] = entry end
	-- the mentors' summary, likewise apart
	local mentors = speaksMentor() and Sync.DecodeSummary(msg.mn) or nil
	for key, entry in pairs(mentors or {}) do theirs[key] = entry end
	-- the summary of M14, likewise apart
	local bulletin = speaksBulletin() and Sync.DecodeSummary(msg.bt) or nil
	for key, entry in pairs(bulletin or {}) do theirs[key] = entry end
	-- the auctions' summary, likewise apart
	local auctions = speaksAuction() and Sync.DecodeSummary(msg.au) or nil
	for key, entry in pairs(auctions or {}) do theirs[key] = entry end
	-- the summaries of M15, each apart; those asked for (`asked`) only to see what this client is behind on
	local own, askedFor = {}, {}
	for _, k in ipairs(Sync.OWN) do
		local decoded = speaks(k.kind) and Sync.DecodeSummary(msg[k.field]) or nil
		if k.asked then askedFor[k] = decoded
		else
			own[k.field] = decoded
			for key, entry in pairs(decoded or {}) do theirs[key] = entry end
		end
	end
	-- the handbook's summary: only to see what this client is behind on (nothing of it is pushed)
	local pages = speaksHandbook() and Sync.DecodeSummary(msg.hb) or nil
	local member = touch(sender)
	if not member then return end
	if not helloAllowed(msg, sender, onHello) then return end
	state.stats.hellosHeard = state.stats.hellosHeard + 1
	heardHello(msg, sender, member)
	local groups = Sync:Groups()

	-- SYN-32: nothing is pushed. The groups this client is ahead in go, as summary entries only, in the presence reply to
	-- a first HELLO of a session; the others learn it from this client's own HELLO
	local aheadOf = {}
	if msg.j == 1 then
		for _, g in pairs(groups) do
			if ((g.extra == nil and not legacy) or (g.extra == true and more ~= nil) or (g.extra == RC and recipes ~= nil)
				or (g.extra == EC and economy ~= nil) or (g.extra == MN and mentors ~= nil)
				or (g.extra == BT and bulletin ~= nil) or (g.extra == AU and auctions ~= nil)
				or own[g.extra] ~= nil) and ahead(g, theirs[g.key]) and aheadInAlways(g, theirs[g.key]) then
				aheadOf[#aheadOf + 1] = g
			end
		end
	end
	greet(msg, sender, aheadOf, member)
	noteHolders(sender, theirs)

	-- ask for what the sender has newer and may deliver
	scheduleReq(sender, theirs, behindOn(theirs, member, groups, sender))
	if pages then scheduleHandbookReq(sender, pages, behindOn(pages, member, groups, sender)) end
	for k, part in pairs(askedFor) do
		-- the builds kit is answered by officers (and its authors, officers too): asked of one only (onGuildReq)
		if member.officer then scheduleGuildReq(k.set, k.field, sender, part, behindOn(part, member, groups, sender)) end
	end
end

-- A BHELLO (SPEC-11 §6.4): when blocks differ, the designated officer answers with every author of those blocks, a
-- character of the sender's own account with its account's authors only. Everybody else stays silent.
local function onBlockHello(msg, sender)
	if type(msg.b) ~= "string" or #msg.b ~= Sync.BLOCKS * 3 then return end
	local member = touch(sender)
	if not member then return end
	if not helloAllowed(msg, sender, onBlockHello) then return end
	state.stats.bhellosHeard = state.stats.bhellosHeard + 1
	heardHello(msg, sender, member)
	greet(msg, sender, nil, member)
	local extra = speaksExtra() and type(msg.cb) == "string" and #msg.cb == Sync.EXTRA_BLOCKS * 3
	local hb = speaksHandbook() and type(msg.hbb) == "string" and #msg.hbb == Sync.HB_BLOCKS * 3
	local rc = speaksCatalogue() and type(msg.rcb) == "string" and #msg.rcb == Sync.RC_BLOCKS * 3
	local ec = speaksEcon() and type(msg.ecb) == "string" and #msg.ecb == Sync.EC_BLOCKS * 3
	local mn = speaksMentor() and type(msg.mnb) == "string" and #msg.mnb == Sync.MN_BLOCKS * 3
	local bt = speaksBulletin() and type(msg.btb) == "string" and #msg.btb == Sync.BT_BLOCKS * 3
	local au = speaksAuction() and type(msg.aub) == "string" and #msg.aub == Sync.AU_BLOCKS * 3
	local speaking, same = {}, true
	for _, k in ipairs(Sync.OWN) do
		local text = msg[k.bfield]
		if speaks(k.kind) and type(text) == "string" and #text == k.blocks * 3 then
			speaking[#speaking + 1] = k
			if text ~= Sync:EncodeBlocks(nil, k.field) then same = false end
		end
	end
	local legacy = Sync.LegacyBase(msg.av)   -- NET-05: its blocks per author are not compared
	if same and (legacy or msg.b == Sync:EncodeBlocks()) and (not extra or msg.cb == Sync:EncodeBlocks(nil, true))
		and (not hb or msg.hbb == Sync:EncodeBlocks(nil, HB)) and (not rc or msg.rcb == Sync:EncodeBlocks(nil, RC))
		and (not ec or msg.ecb == Sync:EncodeBlocks(nil, EC)) and (not mn or msg.mnb == Sync:EncodeBlocks(nil, MN))
		and (not bt or msg.btb == Sync:EncodeBlocks(nil, BT)) and (not au or msg.aub == Sync:EncodeBlocks(nil, AU)) then
		return   -- the usual case: in step, nothing to compare (SPEC-11 §6.5: <= 1 ms)
	end
	local target, S, me = member.guid, store(), myGUID()
	local any = false
	local function differing(text, isExtra)
		local theirs, mine, out = Sync.DecodeBlocks(text, isExtra), Sync:BlockSums(nil, isExtra), {}
		for b = 0, blockCount(isExtra) - 1 do
			if theirs[b] ~= mine[b] then out[b], any = true, true end
		end
		return out
	end
	local differ = legacy and {} or differing(msg.b)
	local differExtra = extra and differing(msg.cb, true) or {}
	local differHb = hb and differing(msg.hbb, HB) or {}
	local differRc = rc and differing(msg.rcb, RC) or {}
	local differEc = ec and differing(msg.ecb, EC) or {}
	local differMn = mn and differing(msg.mnb, MN) or {}
	local differBt = bt and differing(msg.btb, BT) or {}
	local differAu = au and differing(msg.aub, AU) or {}
	local differOwn = {}
	for _, k in ipairs(speaking) do differOwn[k.field] = differing(msg[k.bfield], k.field) end
	if not any then return end
	local all, peerOfficer = designatedPeer(target)   -- sync v2: any member, not only officers
	-- a newcomer without vouched rows cannot take a member's copy of an absent author's group (SYN-15): when the peer chosen
	-- is a member, the officer designated for the sender (NET-04) answers too, so it learns an officer who holds those groups
	if not all and not peerOfficer and designated(target) then all = true end
	local own = not all and me ~= nil and me ~= target and S:SameAccount(me, target)
	if not (all or own) then return end
	local byOwn = {}
	for field, blocks in pairs(differOwn) do
		byOwn[field] = {}
		for b in pairs(blocks) do byOwn[field][b] = {} end
	end
	local byBlock, byExtra, byHb, byRc, byEc, byMn, byBt, byAu = {}, {}, {}, {}, {}, {}, {}, {}
	for b in pairs(differ) do byBlock[b] = {} end
	for b in pairs(differExtra) do byExtra[b] = {} end
	for b in pairs(differHb) do byHb[b] = {} end
	for b in pairs(differRc) do byRc[b] = {} end
	for b in pairs(differEc) do byEc[b] = {} end
	for b in pairs(differMn) do byMn[b] = {} end
	for b in pairs(differBt) do byBt[b] = {} end
	for b in pairs(differAu) do byAu[b] = {} end
	for _, g in pairs(Sync:Groups()) do
		local list
		if g.extra == HB then list = byHb[partOf(g.key, Sync.HB_BLOCKS)]
		elseif g.extra == RC then list = byRc[partOf(g.key, Sync.RC_BLOCKS)]
		elseif g.extra == EC then list = byEc[partOf(g.key, Sync.EC_BLOCKS)]
		elseif g.extra == MN then list = byMn[partOf(g.key, Sync.MN_BLOCKS)]
		elseif g.extra == BT then list = byBt[partOf(g.key, Sync.BT_BLOCKS)]
		elseif g.extra == AU then list = byAu[partOf(g.key, Sync.AU_BLOCKS)]
		elseif ownByField[g.extra] then
			list = byOwn[g.extra] and byOwn[g.extra][partOf(g.key, ownByField[g.extra].blocks)]
		elseif g.extra then list = byExtra[partOf(g.key, Sync.EXTRA_BLOCKS)]
		else list = byBlock[Sync.BlockOf(g.key)] end
		if list and (all or S:SameAccount(me, g.author)) then list[#list + 1] = g end
	end
	local entries = 0
	local function digest(lists, isExtra)
		local blocks, out = {}, {}
		for b in pairs(lists) do blocks[#blocks + 1] = b end
		sort(blocks)
		for _, b in ipairs(blocks) do
			local list = lists[b]
			if entries + #list > Sync.DIGEST_MAX then break end   -- the rest waits for the next BHELLO
			entries = entries + #list
			out[b] = Sync:EncodeSummary(list, isExtra)
		end
		return out
	end
	local d = digest(byBlock)
	local c = extra and digest(byExtra, true) or nil
	local h = hb and digest(byHb, HB) or nil
	local r = rc and digest(byRc, RC) or nil
	local e = ec and digest(byEc, EC) or nil
	local m = mn and digest(byMn, MN) or nil
	local u = bt and digest(byBt, BT) or nil
	local x = au and digest(byAu, AU) or nil
	local answer = { t = "DIGEST", d = d, c = c, hb = h, rc = r, ec = e, mn = m, bt = u, au = x, o = own and 1 or nil }
	local anyOwn = false
	for _, k in ipairs(speaking) do
		answer[k.field] = digest(byOwn[k.field], k.field)
		if next(answer[k.field]) then anyOwn = true end
	end
	if not anyOwn and not next(d) and not (c and next(c)) and not (h and next(h)) and not (r and next(r))
		and not (e and next(e)) and not (m and next(m)) and not (u and next(u)) and not (x and next(x)) then return end
	if send("WHISPER", answer, { target = sender, key = "DIGEST|" .. sender }) then
		state.stats.digestsSent = state.stats.digestsSent + 1
	end
end

-- The answer to this client's BHELLO: author by author, as with a HELLO, for the blocks it lists.
local function onDigest(msg, sender)
	if type(msg.d) ~= "table" then return end
	if not state.bhelloAt or now() - state.bhelloAt > Sync.BHELLO_ANSWER then return end   -- nobody asked
	local key = lowerName(sender)
	if state.digested[key] then return end   -- one answer per sender and BHELLO
	local member = touch(sender)
	if not member then return end
	local theirs, blocks, extraBlocks, hbBlocks, rcBlocks, ecBlocks, entries = {}, {}, {}, {}, {}, {}, 0
	local mnBlocks, btBlocks, auBlocks = {}, {}, {}
	local theirsHb = {}
	local function read(list, into, n, target)
		target = target or theirs
		for k, s in pairs(list) do
			local b = tonumber(k)
			if not (b and b == floor(b) and b >= 0 and b < n) then return false end
			local part = Sync.DecodeSummary(s)
			if not part then return false end
			into[b] = true
			for authorKey, e in pairs(part) do
				if partOf(authorKey, n) == b then
					target[authorKey] = e
					entries = entries + 1
				end
			end
			if entries > 2000 then return false end
		end
		return true
	end
	-- NET-05: the blocks per author of a v0.8 or v0.9 client are not compared (its version came with its HELLO)
	local legacy = Sync.LegacyBase(state.versions[sender])
	if not legacy and not read(msg.d, blocks, Sync.BLOCKS) then return end
	if speaksExtra() and type(msg.c) == "table" and not read(msg.c, extraBlocks, Sync.EXTRA_BLOCKS) then return end
	if speaksHandbook() and type(msg.hb) == "table" and not read(msg.hb, hbBlocks, Sync.HB_BLOCKS, theirsHb) then return end
	if speaksCatalogue() and type(msg.rc) == "table" and not read(msg.rc, rcBlocks, Sync.RC_BLOCKS) then return end
	if speaksEcon() and type(msg.ec) == "table" and not read(msg.ec, ecBlocks, Sync.EC_BLOCKS) then return end
	if speaksMentor() and type(msg.mn) == "table" and not read(msg.mn, mnBlocks, Sync.MN_BLOCKS) then return end
	if speaksBulletin() and type(msg.bt) == "table" and not read(msg.bt, btBlocks, Sync.BT_BLOCKS) then return end
	if speaksAuction() and type(msg.au) == "table" and not read(msg.au, auBlocks, Sync.AU_BLOCKS) then return end
	local ownBlocks, anyOwn, theirsAsked = {}, false, {}
	for _, k in ipairs(Sync.OWN) do
		if speaks(k.kind) and type(msg[k.field]) == "table" then
			ownBlocks[k.field] = {}
			if k.asked then theirsAsked[k.field] = {} end
			if not read(msg[k.field], ownBlocks[k.field], k.blocks, theirsAsked[k.field]) then return end
			if next(ownBlocks[k.field]) then anyOwn = true end
		end
	end
	if not (anyOwn or next(blocks) or next(extraBlocks) or next(hbBlocks) or next(rcBlocks) or next(ecBlocks)
		or next(mnBlocks) or next(btBlocks) or next(auBlocks)) then
		return
	end
	state.digested[key] = true
	state.stats.digestsHeard = state.stats.digestsHeard + 1
	local S, me = store(), myGUID()
	local ownOnly = msg.o ~= nil
	local groups, part, partHb, partAsked = Sync:Groups(), {}, {}, {}
	for name, g in pairs(groups) do
		local listed
		if g.extra == HB then listed = hbBlocks[partOf(g.key, Sync.HB_BLOCKS)]
		elseif g.extra == RC then listed = rcBlocks[partOf(g.key, Sync.RC_BLOCKS)]
		elseif g.extra == EC then listed = ecBlocks[partOf(g.key, Sync.EC_BLOCKS)]
		elseif g.extra == MN then listed = mnBlocks[partOf(g.key, Sync.MN_BLOCKS)]
		elseif g.extra == BT then listed = btBlocks[partOf(g.key, Sync.BT_BLOCKS)]
		elseif g.extra == AU then listed = auBlocks[partOf(g.key, Sync.AU_BLOCKS)]
		elseif ownByField[g.extra] then
			listed = ownBlocks[g.extra] and ownBlocks[g.extra][partOf(g.key, ownByField[g.extra].blocks)]
		elseif g.extra then listed = extraBlocks[partOf(g.key, Sync.EXTRA_BLOCKS)]
		else listed = blocks[Sync.BlockOf(g.key)] end
		if listed and (not ownOnly or (me and S:SameAccount(me, g.author))) then
			if g.extra == HB then partHb[name] = g
			elseif theirsAsked[g.extra] then
				partAsked[g.extra] = partAsked[g.extra] or {}
				partAsked[g.extra][name] = g
			else part[name] = g end
		end
	end
	-- SYN-32: nothing is pushed; what this client is behind on is asked for
	noteHolders(sender, theirs)
	scheduleReq(sender, theirs, behindOn(theirs, member, part, sender))
	-- the handbook: asked for, never pushed; a block this client has and the other lacks shows only in its own BHELLO
	if next(hbBlocks) then scheduleHandbookReq(sender, theirsHb, behindOn(theirsHb, member, partHb, sender)) end
	for field, theirsPart in pairs(theirsAsked) do
		if next(ownBlocks[field]) then
			local k = ownByField[field]
			if member.officer then   -- the builds kit: of an officer only (onGuildReq)
				scheduleGuildReq(k.set, field, sender, theirsPart, behindOn(theirsPart, member, partAsked[field] or {}, sender))
			end
		end
	end
end

-- An officer's OHELLO: the restricted records (bank tabs read by an officer) are pushed to an officer who lacks them. Only
-- officers speak and listen here; a member never holds such a record.
local function onOfficerHello(msg, sender)
	if not iAmOfficer() then return end
	local theirs = Sync.DecodeSummary(msg.s)
	if not theirs then return end
	local member = touch(sender)
	if not (member and member.officer) then return end
	local target, S, me = member.guid, store(), myGUID()
	local groups = Sync:Groups(true)
	local pushAuthors, isDesignated = {}, nil
	for author, g in pairs(groups) do
		if ahead(g, theirs[g.key]) then
			if me and S:SameAccount(me, author) and author ~= target and not S:SameAccount(author, target) then
				offer(pushAuthors, sender, "r", author, g, theirs[g.key])
			else
				if isDesignated == nil then isDesignated = designated(target) end
				if isDesignated and author ~= target then offer(pushAuthors, sender, "r", author, g, theirs[g.key]) end
			end
		end
	end
	-- the officer tools' records (`m`): by group, only the officer designated for the sender, and only when this client has
	-- seen the officer channel work (an OFFICER message just arrived, so it has; the check keeps the rule in one place)
	local pushGroups = {}
	local mine = Sync.DecodeSummary(msg.m)
	if mine and proven() then
		for name, g in pairs(Sync:Groups("officer")) do
			if ahead(g, mine[g.key]) then
				if isDesignated == nil then isDesignated = designated(target) end
				if isDesignated then offer(pushGroups, sender, "m", name, g, mine[g.key]) end
			end
		end
	end
	-- the guild security's records (`sc`, SPEC-26 §6.2): the same, by group; an OHELLO without `sc` (a client without M21,
	-- or with the switch off) never receives them
	local pushSec = {}
	local theirsSc = msg.sc ~= nil and speaks("sc") and Sync.DecodeSummary(msg.sc)
	if theirsSc and proven() then
		for name, g in pairs(Sync:Groups("sec")) do
			if ahead(g, theirsSc[g.key]) then
				if isDesignated == nil then isDesignated = designated(target) end
				if isDesignated then offer(pushSec, sender, "s", name, g, theirsSc[g.key]) end
			end
		end
	end
	-- the officers' copies of the applications (`ap`, SPEC-25 §15.6): the same again, by group
	local pushApp = {}
	local theirsAp = msg.ap ~= nil and speaks("ap") and Sync.DecodeSummary(msg.ap)
	if theirsAp and proven() then
		for name, g in pairs(Sync:Groups("app")) do
			if ahead(g, theirsAp[g.key]) then
				if isDesignated == nil then isDesignated = designated(target) end
				if isDesignated then offer(pushApp, sender, "a", name, g, theirsAp[g.key]) end
			end
		end
	end
	if not next(pushAuthors) and not next(pushGroups) and not next(pushSec) and not next(pushApp) then return end
	local key = "O|" .. sender
	local entry = state.push[key]
	if not entry then
		entry = { authors = {}, groups = {}, sec = {}, app = {} }
		state.push[key] = entry
		entry.timer = after(between(Sync.PUSH_DELAY), function()
			state.push[key] = nil
			local records, tools = recordsOf(entry.authors, true, sender), proven()
			if tools then
				for _, e in ipairs(recordsOf(entry.groups, "officer", sender)) do records[#records + 1] = e end
				for _, e in ipairs(recordsOf(entry.sec, "sec", sender)) do records[#records + 1] = e end
				for _, e in ipairs(recordsOf(entry.app, "app", sender)) do records[#records + 1] = e end
			end
			local n = sendRecords(records, "WHISPER", sender, nil, "O|" .. lowerName(sender))
			if n > 0 then
				state.stats.pushes = state.stats.pushes + 1
				if tools then remember(sender, records, entry.authors, entry.groups, entry.sec, entry.app)
				else remember(sender, records, entry.authors) end
			end
		end)
	end
	merge(entry.authors, pushAuthors)
	merge(entry.groups, pushGroups)
	merge(entry.sec, pushSec)
	merge(entry.app, pushApp)
end

-- true while `sender` has not used up its share of set requests (ASK_RATE).
local function withinAskRate(sender)
	local t = now()
	local w = state.answering[sender]
	if not w or t - w.start >= Sync.ASK_RATE[2] then
		w = { start = t, count = 0 }
		state.answering[sender] = w
	end
	w.count = w.count + 1
	return w.count <= Sync.ASK_RATE[1]
end

-- A request for handbook pages (SPEC-15 §3.6), or for the records of a summary asked for (SPEC-24 §7.6): answered on
-- GUILD, once per author within HB_SERVED seconds, by the author's account or an officer.
local function onGuildReq(msg, sender, set, tag)
	local S, me = store(), myGUID()
	if not S.IsActive(set) then return end
	if not within(set == "handbook" and "hbreq" or "bkreq", sender, Sync.REQ_ALL_RATE) then
		state.stats.flood = state.stats.flood + 1
		return
	end
	local byKey = {}
	for _, g in pairs(Sync:Groups()) do if g.extra == tag then byKey[g.key] = g end end
	local officer, t, count = iAmOfficer(), now(), 0
	for i, key in ipairs(msg.a) do
		if i > 50 then break end
		local g = type(key) == "number" and byKey[key]
		-- sync v2: the handbook's pages from any member who holds them (the receivers check carried records, SYN-12); the
		-- builds kit (officers' records) from the author's account or an officer as before: its manifest rows hold the
		-- guides too, which no summary and no answer carry, so a member's copy could never match a row
		if g and (set == "handbook" or officer or (me and S:SameAccount(me, g.author))) then
			local last = state.served[key]
			if last and t - last < Sync.HB_SERVED then
				state.stats.hbServedSkipped = state.stats.hbServedSkipped + 1
			else
				state.served[key] = t
				count = count + sendRecords(g.records, "GUILD", nil, "REC|" .. key)
			end
		end
	end
	if count > 0 then
		if set == "handbook" then state.stats.hbAnswers = state.stats.hbAnswers + 1
		else state.stats.bkAnswers = state.stats.bkAnswers + 1 end
	end
end

-- A request for the guides of one class of the Builds kit (SPEC-24 §7.7): `gc` the class, `gd` the guides of it the asker
-- holds as "<n>:<rev>"; an officer answers by WHISPER with the guides of that class it holds that the asker lacks or
-- holds older, and the removals of the guides the asker listed.
local function onGuideReq(msg, sender)
	local S, BK = store(), ns.BuildKit
	if not (BK and S.IsActive("buildkit") and iAmOfficer()) then return end
	if type(msg.gd) ~= "table" or not (ns.Specs and ns.Specs.Known(msg.gc)) then return end
	if not within("bkguide", sender, Sync.GUIDES_RATE) then
		state.stats.flood = state.stats.flood + 1
		return
	end
	local have = {}
	for i, v in ipairs(msg.gd) do
		if i > Sync.GUIDES_HAVE then break end
		if type(v) == "string" then
			local n, rev = v:match("^(%d+):(%d+)$")
			if n then have["G:" .. n] = tonumber(rev) end
		end
	end
	local entries = {}
	for id, rec in pairs(S:Records("buildkit")) do
		-- the class asked for; a removal goes only to who holds the guide
		local wanted = rec.del and have[id] ~= nil or (not rec.del and rec.cls == msg.gc)
		if wanted and BK.Parse(id) == "guide" and BK.Owner(rec) and not (have[id] and have[id] >= (rec.rev or 0)) then
			entries[#entries + 1] = { "buildkit", rec }
		end
	end
	state.stats.bkGuideAsks = state.stats.bkGuideAsks + 1
	if #entries > 0 then
		sendRecords(entries, "WHISPER", sender, "GUIDES|" .. lowerName(sender))
		state.stats.bkGuideAnswers = state.stats.bkGuideAnswers + 1
	end
end

-- Requests served at the same time (SPEC-28 SYN-43, SYN-44, M25.6). A place is taken by an answer from its start until its
-- record stream ends, or, for a short answer, for as long as its messages need on GUILD (SERVE_HOLD_MAX at most). A
-- request that finds every place (SERVE_MAX) taken waits up to SERVE_WAIT seconds, at most SERVE_WAIT_MAX of them, and the
-- one that needs MOST (the most records to send, not the rank of the asker) is served first when a place frees; the
-- others are answered NACK and their askers try the next provider.
local onReq   -- below

local function servingNow()
	local t, n, streams = now(), 0, {}
	for _, job in ipairs(state.streams) do if job.key then streams[job.key] = true end end
	for lk, slot in pairs(state.serving) do
		if t < slot.untilT or streams["A|" .. lk] then n = n + 1 else state.serving[lk] = nil end
	end
	return n
end

function Sync:Serving() return servingNow() end

local function nackKeys(msg, sender)
	local keys = {}
	for i, key in ipairs(msg.a) do
		if i > 500 then break end
		if type(key) == "number" then keys[#keys + 1] = key end
	end
	if #keys > 0 and send("WHISPER", { t = "NACK", a = keys, b = 1 }, { target = sender, key = "NACK|" .. lowerName(sender) }) then
		state.stats.nacksSent = state.stats.nacksSent + 1
	end
end

local function drainWaiting()
	state.serveTimer = nil
	local list, t = state.serveWait, now()
	for i = #list, 1, -1 do
		local w = list[i]
		if t - w.at >= Sync.SERVE_WAIT then
			table.remove(list, i)
			state.stats.serveFull = state.stats.serveFull + 1
			nackKeys(w.msg, w.sender)
		end
	end
	while #list > 0 and servingNow() < Sync.SERVE_MAX do
		local top, at = list[1], 1
		for i, w in ipairs(list) do
			if w.need > top.need or (w.need == top.need and w.at < top.at) then top, at = w, i end
		end
		table.remove(list, at)
		if presentPeers()[top.sender] then
			state.stats.serveWaited = state.stats.serveWaited + 1
			onReq(top.msg, top.sender, true)
		end
	end
	if #list > 0 then state.serveTimer = after(1, drainWaiting) end
end

-- The request waits for a place: false when it does not (the list is full of requests that need more).
local function holdForPlace(msg, sender, need)
	local lk, list = lowerName(sender), state.serveWait
	for i, w in ipairs(list) do
		if w.lk == lk then table.remove(list, i) break end   -- the newest request of an asker replaces its older one
	end
	if #list >= Sync.SERVE_WAIT_MAX then
		local low, at
		for i, w in ipairs(list) do
			if not low or w.need < low.need or (w.need == low.need and w.at > low.at) then low, at = w, i end
		end
		if need <= low.need then return false end
		table.remove(list, at)
		state.stats.serveEvicted = state.stats.serveEvicted + 1
		nackKeys(low.msg, low.sender)
	end
	list[#list + 1] = { msg = msg, sender = sender, lk = lk, need = need, at = now() }
	state.stats.serveQueued = state.stats.serveQueued + 1
	if not state.serveTimer then state.serveTimer = after(1, drainWaiting) end
	return true
end

-- `fromQueue`: a request that waited for a place, answered now (its rate was counted and its NACKs sent when it came).
onReq = function(msg, sender, fromQueue)
	if msg.s == "buildkit" and msg.gd ~= nil then
		if touch(sender) then onGuideReq(msg, sender) end
		return
	end
	if type(msg.a) ~= "table" then return end
	local member = touch(sender)
	if not member then return end
	if msg.s == "handbook" and msg.g ~= nil then return onGuildReq(msg, sender, "handbook", HB) end
	local asked = msg.g ~= nil and askedBySet[msg.s]
	if asked then return onGuildReq(msg, sender, asked.set, asked.field) end
	local S, me = store(), myGUID()
	local single = msg.s ~= "*" and S.SETS[msg.s] and msg.s or nil
	if single and not withinAskRate(sender) then
		state.stats.asksLimited = state.stats.asksLimited + 1
		return
	end
	if not single and not fromQueue and not within("reqall", sender, Sync.REQ_ALL_RATE) then   -- SPEC-11 §6.3
		state.stats.flood = state.stats.flood + 1
		return
	end
	local groups = Sync:Groups()
	local byKey = {}
	for author, g in pairs(groups) do byKey[g.key] = author end
	local count = 0
	local parts, t, nack = {}, now(), {}
	local need, covered, fullNack = 0, false, false   -- the records to send (SYN-44), and: the request asked for nothing this client must send
	-- SYN-43: a client whose send queue is full says NACK ("busy"): the asker goes to the next provider
	local isBusy = not single and busy()
	if isBusy then state.stats.busyNacks = (state.stats.busyNacks or 0) + 1 end
	local askerRows   -- key -> { [row set] = fingerprint } (REQ2's `f`)
	if not single and type(msg.f) == "table" and ns.Manifest and ns.Manifest.AUTO and ns.Manifest:IsReady() then
		askerRows = {}
		for i, x in ipairs(msg.f) do
			if i > 50 then break end
			if type(x) == "table" and type(x.k) == "number" and type(x.f) == "table" then askerRows[x.k] = x.f end
		end
	end
	-- `ls`, `lh` (sync levels, M25.7): for group i with a list lh[i], only the sets of `ls`, each newer than its time there
	local askerSets, levelSets
	if not single and type(msg.ls) == "table" and type(msg.lh) == "table" then
		levelSets = {}
		for i, set in ipairs(msg.ls) do
			if i > 60 then break end
			levelSets[i] = type(set) == "string" and S.SETS[set] and set or false
		end
	end
	if levelSets then
		askerSets = {}
		for i, key in ipairs(msg.a) do
			if i > 500 then break end
			local row = msg.lh[i]
			if type(key) == "number" and type(row) == "table" then
				local sets, low = {}, nil
				for j, set in ipairs(levelSets) do
					local t = tonumber(row[j]) or -1
					if set then
						sets[set] = t
						if not low or t < low then low = t end
					end
				end
				if low then askerSets[key] = { sets = sets, low = low } end
			end
		end
	end
	local none = {}   -- groups asked for some sets only, with nothing newer to send (NACK `n`)
	for i, key in ipairs(msg.a) do
		if i > (single and 20 or 500) then break end
		local author = type(key) == "number" and byKey[key]
		-- sync v2 (SPEC-28 SYN-12, SYN-42): any member answers what it holds, and says NACK for a group it does not hold
		-- at the version asked (`w`, the newest time the asker expects)
		local wantT = not single and type(msg.w) == "table" and tonumber(msg.w[i]) or nil
		if type(key) == "number" and not single and (isBusy or not author or (wantT and groups[author].t < wantT)) then
			nack[#nack + 1] = key
			author = nil
		end
		if author then
			-- `h` (sync v2): the newest time the asker holds of the group; only the newer records go. `f`: for a whole
			-- group, the asker's row fingerprints: the sets whose rows are the same as this client's do not go
			local since = not single and type(msg.h) == "table" and tonumber(msg.h[i]) or -1
			local part = askerSets and askerSets[key]
			if part then since = part.low end
			local theirRows = since < 0 and not part and askerRows and askerRows[key] or nil
			local M = ns.Manifest
			local entries = {}
			for _, e in ipairs(groups[author].records) do
				local from = part and part.sets[e[1]]
				if part and from == nil then
					-- a set the asker does not sync now: left out
				elseif (not single or e[1] == single) and ((from or since) < 0 or (e[2].time or 0) > (from or since)) then
					local same = false
					if theirRows and M then
						local rowSet = M.RowSet(e[1], e[2])
						local mineRow = rowSet and M:Row(groups[author].author, rowSet)
						same = mineRow ~= nil and theirRows[rowSet] == mineRow.f
					end
					if not same then entries[#entries + 1] = e end
				end
			end
			if single then
				-- a request for one set came from a view that needs it now: the answer goes to that client only
				if #entries > 0 then count = count + sendRecords(entries, "WHISPER", sender) end
			else
				-- an answer on GUILD reaches everybody online: the same author is not answered again for a while, and
				-- the authors of one request go out as one stream, never all at once (the queue overflowed)
				-- not again within ANSWER_SERVED when the last answer on GUILD held at least these records (its `h` was
				-- the same or older)
				local last = state.answered[key]
				-- an answer for some sets (`l`) serves a later request for some sets when it held each of them from as
				-- early or earlier; a whole answer serves any
				local served = type(last) == "table" and t - last.at < Sync.ANSWER_SERVED
				if served and part then
					for set, from in pairs(part.sets) do
						local had = last.part and last.part[set] or (not last.filtered and last.since) or nil
						if had == nil or had > from then served = false break end
					end
				elseif served then
					served = last.since <= since and not last.filtered
				end
				if served then
					state.stats.answersServed = state.stats.answersServed + 1
					covered = true   -- not "nothing newer": the asker may have lost that answer, its silence moves it on
				elseif #entries > 0 then
					parts[#parts + 1] = { entries, "REC|" .. key .. "|" .. since .. (part and "|L" or ""), key = key, since = since,
						filtered = (theirRows ~= nil or part ~= nil) or nil, part = part and part.sets or nil }
					need = need + #entries
				else
					covered = true
					if part then none[#none + 1] = key end
				end
			end
		end
	end
	local lk = lowerName(sender)
	if fromQueue and not isBusy then nack = {} end   -- the groups this client does not hold were answered NACK when the request came
	if #parts > 0 and not single and not state.serving[lk] and servingNow() >= Sync.SERVE_MAX then
		-- SYN-43, SYN-44: every place is taken. The request waits for one (the first time), or its groups are answered NACK
		if fromQueue or not holdForPlace(msg, sender, need) then
			state.stats.serveFull = state.stats.serveFull + 1
			fullNack = true
			for _, p in ipairs(parts) do nack[#nack + 1] = p.key end
		end
		parts = {}
	end
	if #parts > 0 then
		for _, p in ipairs(parts) do
			state.answered[p.key] = { at = t, since = p.since, filtered = p.filtered, part = p.part }
			if p.since < 0 then state.stats.answersWhole = state.stats.answersWhole + 1
			else state.stats.answersNewer = state.stats.answersNewer + 1 end
		end
		local n = sendParts(parts, "GUILD", nil, "A|" .. lk)
		count = count + n
		state.stats.recAnswers = state.stats.recAnswers + n
		if n > 0 then
			local gap = ns.Transport and ns.Transport.GAP and ns.Transport.GAP.GUILD or 1
			state.serving[lk] = { untilT = t + min(Sync.SERVE_HOLD_MAX, max(1, n * gap)) }
		end
	end
	if not single and (#parts > 0 or covered) then state.stats.reqServed = state.stats.reqServed + 1 end
	-- `b`: busy, not "I do not hold it": the asker keeps this client as a holder for later
	if (#nack > 0 or #none > 0) and send("WHISPER", { t = "NACK", a = nack, b = (#nack > 0 and (isBusy or fullNack)) and 1 or nil,
		n = #none > 0 and none or nil }, { target = sender, key = "NACK|" .. lk }) then
		if #nack > 0 then state.stats.nacksSent = state.stats.nacksSent + 1 end
		if #none > 0 then state.stats.nothingNewSent = state.stats.nothingNewSent + 1 end
	end
	if count > 0 then
		if single then state.stats.asksAnswered = state.stats.asksAnswered + 1
		else state.stats.answers = state.stats.answers + 1 end
	end
end

-- NET-01 (review 2026-12-02): `sender` passed on its own account's records of `set` that lose by rev while they were
-- written later (Store:Receive's `behind`): its client counts revisions from lower than the guild, after losing its
-- saved data or on a second computer, and the summaries order by time, so it would never ask. The records this client
-- holds of those authors go back to it by WHISPER, from the officer designated for it (or from the author's own
-- account): it keeps its own newer content and moves its revisions past them (Store:Rebase), and its next REC wins
-- everywhere. Not the handbook or the summaries asked for (never pushed) nor the officer tools; at most one per
-- SEND_BACK_EVERY seconds per sender.
local function sendBack(sender, set, behind)
	local S, me = store(), myGUID()
	if S.IsOfficerTool(set) or S.SummaryKind(set) == "handbook" or askedBySet[set] then return end
	local member = S:Member(sender)
	if not member or type(member.guid) ~= "string" then return end
	local key, t = lowerName(sender), now()
	local last = state.sentBack[key]
	if last and t - last < Sync.SEND_BACK_EVERY then return end
	local authors, designatedFor = {}, nil
	for author in pairs(behind) do
		local mayDeliver = me ~= nil and S:SameAccount(me, author)
		if not mayDeliver and iAmOfficer() then
			if designatedFor == nil then designatedFor = designated(member.guid) end
			mayDeliver = designatedFor
		end
		if mayDeliver then authors[Sync.GroupName(set, author)] = { since = WHOLE } end
	end
	if not next(authors) then return end
	state.sentBack[key] = t
	state.stats.sentBack = state.stats.sentBack + 1
	schedulePush(sender, authors)
end

-- `yield` (a job of the executor): the records are written one at a time, with a pause between them when the frame is
-- full (SPEC-28 SYN-52); a change of guild meanwhile stops the rest.
local function onRec(msg, sender, dist, yield)
	-- in an instance only the answers to this player's own requests (WHISPER) and the instance sets are stored (SPEC-02 §4.8)
	if state.paused and dist ~= "WHISPER" and not Sync.InInstanceSet(msg.s) then
		state.stats.pausedRec = state.stats.pausedRec + 1
		return
	end
	local member = touch(sender)
	local S = store()
	-- the presence reply with the groups its sender is ahead in (sync v2, SYN-32): asked for, of their providers
	if msg.s == Sync.HI_SET then
		local theirs = type(msg.d) == "string" and member and Sync.DecodeSummary(msg.d)
		if theirs and next(theirs) then
			state.stats.hints = state.stats.hints + 1
			scheduleReq(sender, theirs, behindOn(theirs, member, Sync:Groups(), sender))
		end
		return
	end
	-- an unknown set, or the set of a feature that is switched off, is ignored without counting against the sender
	if not S.IsActive(msg.s) then return end
	if type(msg.r) ~= "table" or count(msg.r) > Sync.MAX_REC then   -- dropped whole (SPEC-11 §6.1, `count`)
		state.stats.oversized = state.stats.oversized + 1
		state.stats.refused = state.stats.refused + 1
		refusedBy(sender, 1)
		return
	end
	if dist == "GUILD" and S.IsOfficerTool(msg.s) then   -- never travels there (OFF-04): dropped, not counted against the sender
		state.stats.officerGuild = (state.stats.officerGuild or 0) + 1
		return
	end
	-- the officer asked for the guides answered: nobody else is asked (Sync:RequestGuides)
	local chain = state.guideChain
	if chain and msg.s == "buildkit" and dist == "WHISPER" and chain.target == lowerName(sender) then state.guideChain = nil end
	local pace
	if yield then
		local st = state
		pace = function() yield() return st == state end
	end
	-- SYN-12: a member's carried records wait for a vouched row (Net/Vouch.lua). The voucher is asked for the row only by a
	-- client that asked for them (a whisper answer, or its own request to that provider): one overheard on GUILD waits for a
	-- row it gets anyway, so a member's answer does not make every listener ask the officers
	local carry = ns.Vouch and function(set, rec)
		local asked = dist == "WHISPER"
		if not asked then
			local d = state.reqDone[Sync.KeyOf(Sync.GroupName(set, rec.author))]
			asked = d ~= nil and d.member == true and now() - d.at < Sync.REQ_AGAIN
		end
		ns.Vouch:Hold(set, rec, sender, asked)
	end or nil
	local accepted, refused, behind = S:Receive(msg.s, msg.r, sender, dist, pace, carry)
	-- what came for which group (accepted or not): a request for it was answered (fireRequests, behindOn)
	local t = now()
	for i, rec in ipairs(msg.r) do
		if i > Sync.MAX_REC then break end
		if type(rec) == "table" and type(rec.author) == "string" then
			local key = Sync.KeyOf(Sync.GroupName(msg.s, rec.author))
			state.heardFor[key] = t
			local tr = state.tries[key]   -- the group came, from anybody: no more providers to try, no waiting (SYN-42)
			if tr then
				if tr.timer then tr.timer:Cancel() end
				state.tries[key] = nil
			end
		end
	end
	state.heardFrom[lowerName(sender)] = t
	state.stats.recReceived = state.stats.recReceived + 1
	state.stats.accepted = state.stats.accepted + accepted
	state.stats.refused = state.stats.refused + refused
	refusedBy(sender, refused)
	if behind then sendBack(sender, msg.s, behind) end
	if accepted > 0 then
		state.lastReceived = compat().ServerTime()
		emit("SYNC_RECEIVED", msg.s, accepted)
	end
end

local function handle(msg, sender, dist, yield)
	if msg.t == "HELLO" and dist == "GUILD" then onHello(msg, sender)
	elseif msg.t == "BHELLO" and dist == "GUILD" then onBlockHello(msg, sender)
	elseif msg.t == "REQ" and dist == "WHISPER" then onReq(msg, sender)
	elseif msg.t == "REC" then onRec(msg, sender, dist, yield)
	elseif msg.t == "OHELLO" and dist == "OFFICER" then onOfficerHello(msg, sender)
	elseif msg.t == "DIGEST" and dist == "WHISPER" then onDigest(msg, sender)
	elseif msg.t == "NACK" and dist == "WHISPER" then
		touch(sender)
		onNack(msg, sender)
	elseif msg.t == "MANIFEST" and (dist == "WHISPER" or dist == "GUILD") then
		touch(sender)
		if ns.Vouch then ns.Vouch:OnManifest(msg, sender, dist) end
	end
end

-- The executor (Core/Executor.lua, SPEC-28 §8, M25.2): comparing summaries ("check"), answering requests ("receive") and
-- storing records ("write", record by record, the listeners of each record's STORE_CHANGED one by one) go through it,
-- under its cap per frame: nothing while the player fights (#580), the rest after, a little in each frame. The REC of a
-- short-lived set (a group listing) and the presence reply are handled at once. In an instance (SPEC-02 §4.8) only what
-- may be stored there is kept, as `instance` work. Of the summaries only the latest of a sender waits. Past DEFER_MAX
-- messages waiting a new one is left out: the records stay with their author and come with a later HELLO.
local SUMMARIES = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true }
local QUEUE_OF = { HELLO = "check", BHELLO = "check", OHELLO = "check", DIGEST = "check", REQ = "receive", REC = "write",
	MANIFEST = "check" }

local function deferrable(msg)
	if SUMMARIES[msg.t] or msg.t == "REQ" or msg.t == "MANIFEST" then return true end
	return msg.t == "REC" and (msg.s ~= Sync.HI_SET or msg.d ~= nil) and not store().IsVolatile(msg.s)
end

-- The messages of the sync that wait in the executor now.
function Sync:Held() return state.held end

function Sync:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" then return end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return end
	if state.paused and Sync.PAUSED_TYPES[msg.t] then return end   -- Transport drops them before decoding (SPEC-02 §4.8)
	local E = ns.Executor
	if not (E and deferrable(msg)) then return handle(msg, sender, dist) end
	-- in an instance a REC that would not be stored there is not kept waiting (onRec counts it)
	if state.paused and msg.t == "REC" and dist ~= "WHISPER" and not Sync.InInstanceSet(msg.s) then
		return handle(msg, sender, dist)
	end
	local st = state
	local key = SUMMARIES[msg.t] and ("sync|" .. msg.t .. "|" .. lowerName(sender)) or nil
	if st.held >= Sync.DEFER_MAX and not (key and E:Waiting(key)) then
		st.stats.deferredDropped = st.stats.deferredDropped + 1
		return
	end
	local queued = false
	local function job(yield)
		if st ~= state then return end   -- another guild meanwhile: what it held is not this guild's
		-- a summary or a request held from before an instance is not handled inside it (SPEC-02 §4.8)
		if state.paused and Sync.PAUSED_TYPES[msg.t] then return end
		if ns.Transport and ns.Transport:IsQuarantined(sender) then return end
		-- a summary is compared with the groups: when they must be read whole again, that is done in slices first
		if SUMMARIES[msg.t] and (state.rebuild or not state.groups) then pacedRebuild(yield) end
		if st ~= state then return end
		handle(msg, sender, dist, yield)
	end
	local result = E:Run(QUEUE_OF[msg.t] or "receive", "sync " .. msg.t, job, {
		key = key, instance = state.paused or nil,
		onStart = function() if queued then st.held = st.held - 1 queued = false end end,
		onDrop = function() if queued then st.held = st.held - 1 queued = false end end,
	})
	if result == "queued" then
		queued = true
		st.held = st.held + 1
		st.stats.deferred = st.stats.deferred + 1
		if st.held > st.stats.deferredPeak then st.stats.deferredPeak = st.held end
	elseif result == "dropped" then
		st.stats.deferredDropped = st.stats.deferredDropped + 1
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Local changes
---------------------------------------------------------------------------------------------------------------------
local flushLocal
flushLocal = function()
	state.batchTimer = nil
	local S, entries, held = store(), {}, {}
	for set, ids in pairs(state.dirty) do
		-- in an instance only the instance sets go; the others wait for the resume (SPEC-02 §4.8)
		if state.paused and not Sync.InInstanceSet(set) then held[set] = ids else for id in pairs(ids) do
			local rec = S:Get(set, id)
			-- a set where another member's record replaces this client's own while it waited (`ownOnly`, the legacy's "first
			-- stays first"): that one is its author's to send, and everybody would refuse it from here
			if rec and not (S.SETS[set].ownOnly and rec.author ~= myGUID()) then entries[#entries + 1] = { set, rec } end
		end end
	end
	state.dirty = held
	-- the records for officers only never go on GUILD: they go on OFFICER (and nowhere when nobody can hear them)
	local open, closed, tools, wait = {}, {}, {}, nil
	for _, e in ipairs(entries) do
		if S.IsOfficerTool(e[1]) then
			-- OFF-07: before the channel is proven the record stays here (it reaches the others with the summary `m`, OFF-09);
			-- a set that grows at every event goes out at most every `publishEvery` seconds (TL: 10 minutes)
			if proven() and iAmOfficer() then
				local every, last = S.SETS[e[1]].publishEvery, state.officerSent[e[1]]
				local t = now()
				if every and last and t - last < every then
					local ids = state.dirty[e[1]]
					if not ids then ids = {} state.dirty[e[1]] = ids end
					ids[e[2].id] = true
					wait = max(wait or 0, every - (t - last))
				else
					tools[#tools + 1] = e
				end
			end
		elseif S.IsRestricted(e[1], e[2]) then closed[#closed + 1] = e else open[#open + 1] = e end
	end
	if #open > 0 then sendRecords(open, "GUILD") end
	if #closed > 0 and iAmOfficer() then sendRecords(closed, "OFFICER") end
	if #tools > 0 then
		for _, e in ipairs(tools) do state.officerSent[e[1]] = now() end
		sendRecords(tools, "OFFICER")
	end
	if wait and not state.toolTimer then   -- its own timer: the other sets' changes keep their 5-second batch
		state.toolTimer = after(wait + 0.05, function()
			state.toolTimer = nil
			flushLocal()
		end)
	end
end

function Sync:OnStoreChanged(set, id, origin)
	state.version = state.version + 1
	if id == nil or not store().SETS[set] then   -- a whole set at once: read all again
		state.rebuild = true
		state.epoch = state.epoch + 1
		scheduleRebuild()
	else
		local k = ownerKey(set, id)
		for changed in pairs(state.readers) do   -- a read in slices under way moves it at its end (#669)
			if not changed.keys[k] then
				changed.keys[k] = { set, id }
				changed.n = changed.n + 1
			end
		end
		if not state.rebuild then   -- else a whole read is due: it takes this change too
			if state.pendingCount >= Sync.PENDING_MAX then   -- many at once: read all again, in slices
				state.rebuild = true
				scheduleRebuild()
			elseif not state.pending[k] then
				state.pending[k] = { set, id }
				state.pendingCount = state.pendingCount + 1
			end
		end
	end
	if origin ~= "local" then return end
	-- a set with `publishDelay` (the ballots of the polls, SPEC-18 §5.2): its local changes are collected and handed to the
	-- batch after a random pause, so a record on GUILD does not follow at once the whisper that caused it
	local delay = store().SETS[set] and store().SETS[set].publishDelay
	if delay then
		local held = state.delayed[set]
		if not held then held = {} state.delayed[set] = held end
		held[id] = true
		if not state.delayTimers[set] then
			state.delayTimers[set] = after(between(delay), function()
				state.delayTimers[set] = nil
				local list = state.delayed[set] or {}
				state.delayed[set] = nil
				local ids = state.dirty[set]
				if not ids then ids = {} state.dirty[set] = ids end
				for k in pairs(list) do ids[k] = true end
				if not state.batchTimer then state.batchTimer = after(Sync.BATCH, flushLocal) end
			end)
		end
		return
	end
	local ids = state.dirty[set]
	if not ids then ids = {} state.dirty[set] = ids end
	ids[id] = true
	if state.paused and not Sync.InInstanceSet(set) then return end   -- it goes after the instance (SPEC-02 §4.8)
	if not state.batchTimer then state.batchTimer = after(Sync.BATCH, flushLocal) end
end

function Sync:OnGuildChanged(key)
	resetState()
	if key then Sync:Start() end
	Sync:UpdatePause()
end

---------------------------------------------------------------------------------------------------------------------
-- The pause (SPEC-02 §4.8): instances, flights, vehicles, combat
---------------------------------------------------------------------------------------------------------------------
-- true for a set that keeps travelling inside an instance: a short-lived one or one of INSTANCE_SETS.
function Sync.InInstanceSet(set)
	if type(set) ~= "string" then return false end
	return Sync.INSTANCE_SETS[set] == true or (store() ~= nil and store().IsVolatile(set) and true or false)
end

-- Why the sync should pause now: "instance", "flight" or "vehicle"; nil when it should not (or outside a guild).
function Sync.PauseReason()
	if not (ns.GuildKey and ns.GuildKey:Current()) then return nil end
	local C = compat()
	if (C.InInstance()) then return "instance" end
	if C.OnTaxi() then return "flight" end
	if C.InVehicle() then return "vehicle" end
	return nil
end

function Sync:Paused() return state.paused == true end

-- true in a fight and in the random pause after it: the sync sends nothing then.
function Sync:Holding() return holding() end

-- Transport.HoldFilter: whether a queued message waits because of a fight. What the player asked for by hand goes.
function Sync.HoldsMessage(item)
	return Sync.COMBAT_TYPES[item.t] == true and not item.byHand and holding()
end

-- PLAYER_REGEN_DISABLED / ENABLED. The end of a fight draws the random pause before the sync goes on.
function Sync:OnCombat(started)
	if started then
		state.calmAt = nil
	else
		state.calmAt = now() + between(Sync.COMBAT_RESUME)
		state.stats.combatResumes = state.stats.combatResumes + 1
	end
end

-- After the pause: the changes that waited go out and a HELLO starts the catch-up, after a random RESUME_DELAY.
local function resume()
	if state.helloTimer then state.helloTimer:Cancel() end
	state.helloTimer = after(between(Sync.RESUME_DELAY), function()
		state.helloTimer = nil
		if state.paused then return end   -- paused again meanwhile: the next resume schedules it
		if next(state.dirty) and not state.batchTimer then flushLocal() end
		if Sync.AUTO and not (ns.Demo and ns.Demo:IsActive()) then
			Sync:SendHello()
			scheduleHello(Sync.HELLO_PERIOD)
		end
	end)
end

-- While a flight or a vehicle pauses the sync, look again from time to time: a lost event must not leave it paused.
local function watchRide()
	if state.rideWatch or not state.paused or state.pauseReason == "instance" then return end
	local owner = state
	owner.rideWatch = compat().After(Sync.RIDE_CHECK, function()
		owner.rideWatch = false
		if owner == state then Sync:UpdatePause() end
	end) and true or false
end

-- Reads the instance, the flight and the vehicle again (a loading screen, a new zone, control lost or gained). Returns
-- whether paused.
function Sync:UpdatePause()
	local reason = Sync.PauseReason()
	local want = reason ~= nil
	state.pauseReason = reason
	if want == state.paused then
		watchRide()
		return want
	end
	state.paused = want
	if want then
		state.pausedAt = now()
		state.stats.pauses = state.stats.pauses + 1
		if ns.Transport and ns.Transport.PauseTypes then ns.Transport:PauseTypes(Sync.PAUSED_TYPES) end
	else
		state.pausedAt = nil
		state.stats.resumes = state.stats.resumes + 1
		if ns.Transport and ns.Transport.PauseTypes then ns.Transport:PauseTypes(nil) end
		resume()
	end
	watchRide()
	emit("SYNC_PAUSED", want)
	return want
end

-- Asks for one author's records of one set because a view needs them (the recipes of a member). Returns "sent" and the
-- name asked, "own" (the author is this player's own account: nothing to ask), "recent" (asked within ASK_COOLDOWN),
-- "nobody" (no peer that may deliver them is online and known: nothing is sent and nothing is remembered, so the next
-- call tries again), "blocked" (the transport refused), "guild" or "invalid".
function Sync:RequestSet(set, author)
	if not (ns.GuildKey and ns.GuildKey:Current()) then return "guild" end
	local S = store()
	if not S.SETS[set] or type(author) ~= "string" or author == "" then return "invalid" end
	local me = myGUID()
	if me and (author == me or S:SameAccount(me, author)) then return "own" end
	local key = set .. "|" .. author
	local t = now()
	local last = state.asked[key]
	if last and t - last < Sync.ASK_COOLDOWN then return "recent" end
	local own, officers, members = {}, {}, {}
	for name, p in pairs(presentPeers()) do
		local rank = hash().Fast((p.guid or "") .. (me or ""))
		if p.guid == author or S:SameAccount(p.guid, author) then own[#own + 1] = name
		elseif p.officer then officers[#officers + 1] = { name = name, rank = rank }
		else members[#members + 1] = { name = name, rank = rank } end
	end
	local function byRank(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end
	local targets = {}
	if #own > 0 then
		sort(own)
		targets[1] = own[1]
	elseif ns.Vouch and ns.Manifest and ns.Manifest.Covers(set) and ns.Vouch:Valid(author, set) then
		-- sync v2 (SYN-12, SYN-41): a vouched row is known, so any member may carry the records: by hash, officers too
		for _, o in ipairs(officers) do members[#members + 1] = o end
		sort(members, byRank)
		for i = 1, min(Sync.ASK_OFFICERS, #members) do targets[i] = members[i].name end
	elseif #officers > 0 then
		sort(officers, byRank)
		for i = 1, min(Sync.ASK_OFFICERS, #officers) do targets[i] = officers[i].name end
	end
	if #targets == 0 then return "nobody" end
	local sentTo
	for _, name in ipairs(targets) do
		if send("WHISPER", { t = "REQ", s = set, a = { Sync.KeyOf(Sync.GroupName(set, author)) } },
			{ target = name, key = "ASK|" .. key .. "|" .. name, byHand = true }) then
			sentTo = sentTo or name
		end
	end
	if not sentTo then return "blocked" end
	state.asked[key] = t
	state.stats.asks = state.stats.asks + 1
	return "sent", sentTo
end

-- Asks for the guides of class `cls` because the Guides page shows it (SPEC-24 §7.7): REQ { s = "buildkit", gc = cls,
-- gd } by WHISPER to an officer online, listing the guides of the class held; the answer comes by WHISPER to this client only. One
-- officer at a time, the next after GUIDES_WAIT seconds without an answer (at most GUIDES_TRIES). Returns "sent" and the
-- name asked first, "recent" (the class within GUIDES_COOLDOWN, unless `force`), "nobody" (no other
-- officer online), "off", "guild" or "blocked".
-- A page that shows `sets` opened (UI/Shell.lua; SPEC-28 SYN-21, SYN-22): from now on, for the rest of the session, this
-- client syncs them. The groups of their kinds that a holder heard holds newer are asked for at once (after REQ_DELAY),
-- and the handbook's or the builds kit's that were kept for this. Returns true when a set was not synced before.
function Sync:Want(sets)
	if type(sets) ~= "table" or not Sync.LEVELS then return false end
	local S, t, kinds, added = store(), now(), {}, false
	for _, set in ipairs(sets) do
		if S.SETS[set] and not Sync.Wanted(set) then
			state.open[set] = t
			kinds[S.SummaryKind(set) or "base"] = true
			added = true
		end
	end
	if not added then return false end
	state.stats.pagesOpened = state.stats.pagesOpened + 1
	if state.paused then return true end   -- asked at the HELLO after the instance (SPEC-02 §4.8)
	local byKey = {}
	for _, g in pairs(Sync:Groups()) do byKey[g.key] = g end
	for key in pairs(state.holders) do
		local mine = byKey[key]
		local kind = kindOfKey(key, mine)
		if kind and kinds[kind] then
			local best = bestVersion(key)
			if best and newer(best, mine) then state.wanted[key] = true end
		end
	end
	local later = {}
	for at in pairs(state.later) do later[#later + 1] = at end
	sort(later)
	for _, at in ipairs(later) do
		local set, sender = at:match("^([^|]+)|(.+)$")
		local l = state.later[at]
		if set and Sync.Wanted(set) then
			state.later[at] = nil
			scheduleGuildReq(set, l.tag, sender, l.theirs, l.keys)
		end
	end
	armRequests()
	emit("SYNC_LOADING")
	return true
end

-- true while a page that shows `sets` waits for their records (SYN-21): a group of their kinds is to be asked for, or was
-- asked for less than LOAD_MAX seconds ago and nothing of it came since (no record, no "nothing newer"). Not in the
-- pause, nor without the levels.
function Sync:Loading(sets)
	if type(sets) ~= "table" or not Sync.LEVELS or state.paused then return false end
	local S, t, kinds = store(), now(), {}
	for _, set in ipairs(sets) do
		if S.SETS[set] and S.IsActive(set) and not S.IsVolatile(set) and not S.IsOfficerTool(set) and Sync.Wanted(set) then
			kinds[S.SummaryKind(set) or "base"] = true
		end
	end
	if not next(kinds) then return false end
	for at in pairs(state.hbreq) do
		local set = at:match("^([^|]+)|")
		if set and kinds[S.SummaryKind(set) or "base"] then return true end
	end
	for key in pairs(state.wanted) do
		if kinds[kindOfKey(key) or ""] then return true end
	end
	local loading = false
	for key, at in pairs(state.pendingKey) do
		if t - at >= Sync.LOAD_MAX or (state.heardFor[key] or -1) >= at then
			state.pendingKey[key] = nil
		elseif not loading then
			local tr = state.tries[key]
			if not (tr and tr.timer) and kinds[kindOfKey(key) or ""] then loading = true end
		end
	end
	return loading
end

-- The sets a page opened in this session (sync levels), in order: /accord debug and the tests.
function Sync:OpenSets()
	local list = {}
	for set in pairs(state.open) do list[#list + 1] = set end
	sort(list)
	return list
end

function Sync:RequestGuides(cls, force)
	if not (ns.GuildKey and ns.GuildKey:Current()) then return "guild" end
	local S, BK = store(), ns.BuildKit
	if not (BK and S.IsActive("buildkit")) then return "off" end
	if not (ns.Specs and ns.Specs.Known(cls)) then return "invalid" end
	local t = now()
	state.guidesAsked = state.guidesAsked or {}
	local last = state.guidesAsked[cls]
	if not force and last and t - last < Sync.GUIDES_COOLDOWN then return "recent" end
	local me = myGUID()
	local officers = {}
	for name, p in pairs(presentPeers()) do
		-- in a random order: a request made again may reach an officer that holds more
		if p.officer and p.guid ~= me then officers[#officers + 1] = { name = name, rank = random() } end
	end
	if #officers == 0 then return "nobody" end
	sort(officers, function(a, b) return a.rank < b.rank end)
	-- the guides of the class held, removals included: the officer sends only what is missing or older
	local held = {}
	for id, rec in pairs(S:Records("buildkit")) do
		local n = BK.Parse(id) == "guide" and id:match("^G:(%d+)$")
		if n and (rec.del or rec.cls == cls) and #held < Sync.GUIDES_HAVE then
			held[#held + 1] = n .. ":" .. tostring(rec.rev or 0)
		end
	end
	sort(held)
	-- one officer at a time: the next one only when the one asked sent nothing within GUIDES_WAIT (it may not hold the
	-- guides, or have nothing newer), so a reader is never answered twice
	local chain = { officers = officers, at = 0 }
	state.guideChain = chain
	local function ask()
		if state.guideChain ~= chain then return nil end
		chain.at = chain.at + 1
		local o = chain.officers[chain.at]
		if not o or chain.at > Sync.GUIDES_TRIES then
			state.guideChain = nil
			return nil
		end
		chain.target = lowerName(o.name)
		local ok = send("WHISPER", { t = "REQ", s = "buildkit", gd = held, gc = cls },
			{ target = o.name, key = "GUIDES|" .. cls .. "|" .. o.name, byHand = true })
		after(Sync.GUIDES_WAIT, ask)
		return ok and o.name or nil
	end
	local sentTo = ask()
	if not sentTo then return "blocked" end
	state.guidesAsked[cls] = t
	state.stats.bkGuideRequests = state.stats.bkGuideRequests + 1
	return "sent", sentTo
end

-- The guildmates with the addon heard recently and still online in the roster: name -> { guid, officer, bulletin }
-- (`bulletin`: its last HELLO carried the summary of M14). A copy, for the modules that pick one of them (the notary of
-- the likes and of the polls, Data/Notary.lua).
function Sync:Peers()
	local out = {}
	for name, p in pairs(presentPeers()) do
		out[name] = { guid = p.guid, officer = p.officer, bulletin = state.bulletin[name] == true }
	end
	return out
end

-- A member's own records of an officer tool (the declared absence, SPEC-12 §3.4) by WHISPER to up to ASK_OFFICERS
-- officers heard recently and online, chosen by hash like RequestSet; they pass them on among themselves. The transport
-- sends them only to an officer of the roster (OFF-05). Returns the number of officers it was queued for.
function Sync:SendToOfficers(set, records)
	if not (ns.GuildKey and ns.GuildKey:Current()) or not store().IsOfficerTool(set) or #records == 0 then return 0 end
	if ns.Demo and ns.Demo:IsActive() then return 0 end
	local me = myGUID()
	if not me then return 0 end
	local officers = {}
	for name, p in pairs(presentPeers()) do
		if p.officer and p.guid ~= me then officers[#officers + 1] = { name = name, rank = hash().Fast((p.guid or "") .. me) } end
	end
	sort(officers, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end)
	local entries = {}
	for i, rec in ipairs(records) do entries[i] = { set, rec } end
	local n = min(Sync.ASK_OFFICERS, #officers)
	for i = 1, n do sendRecords(entries, "WHISPER", officers[i].name, "OWN|" .. officers[i].name) end
	return n
end

-- true once the first exchange of this session is over: the first HELLO went out SETTLE seconds ago, so the records the
-- others pushed back have arrived (SPEC-25 §6.2: before that a GPROF would be answered `none` for a record not here yet).
Sync.SETTLE = 30
function Sync:Settled()
	return state.joined == true and state.joinedAt ~= nil and now() - state.joinedAt >= Sync.SETTLE
end

-- For the top bar of the panel: how many guildmates with the addon are online, when records last arrived.
function Sync:Status()
	local n = 0
	for _ in pairs(presentPeers()) do n = n + 1 end
	return { peers = n, lastReceived = state.lastReceived, paused = state.paused or nil }
end

---------------------------------------------------------------------------------------------------------------------
-- /accord debug
---------------------------------------------------------------------------------------------------------------------
function Sync:DebugLines()
	local s = state.stats
	local peers, officers = 0, 0
	for _, p in pairs(presentPeers()) do
		peers = peers + 1
		if p.officer then officers = officers + 1 end
	end
	local authors = 0
	if ns.GuildKey and ns.GuildKey:Current() then authors = authorCount(self:Groups()) end
	return {
		("Sync: %s, %d author(s) known, %d peer(s) with the addon heard recently (%d officer(s))"):format(
			self.AUTO and "automatic" or "manual", authors, peers, officers),
		("  HELLO sent %d, heard %d; pushes %d, requests %d, answers %d; REC sent %d, received %d (accepted %d, refused %d)"):format(
			s.hellosSent, s.hellosHeard, s.pushes, s.requests, s.answers, s.recSent, s.recReceived, s.accepted, s.refused),
		("  set requests: asked %d, answered %d, over the rate limit %d"):format(s.asks, s.asksAnswered, s.asksLimited),
		("  block summaries: BHELLO sent %d, heard %d; DIGEST sent %d, heard %d"):format(s.bhellosSent, s.bhellosHeard,
			s.digestsSent, s.digestsHeard),
		("  limits: ignored for flooding %d, oversized REC %d, senders put in quarantine %d"):format(s.flood, s.oversized,
			s.quarantined),
		("  combat and bursts: %d message(s) waited in the executor (%d waiting now, peak %d, left out %d), timers postponed %d"):format(
			s.deferred, state.held, s.deferredPeak, s.deferredDropped, s.postponed),
		("  pushes not repeated to the same peer (nothing newer on either side since the last one): %d%s; authors not answered again on GUILD within %d s: %d"):format(
			s.pushRepeats, (function()
				local list = {}
				for set, n in pairs(s.pushRepeatSets) do list[#list + 1] = set .. " " .. n end
				sort(list)
				return #list > 0 and (" (sets in them: " .. concat(list, ", ") .. ")") or ""
			end)(), Sync.ANSWER_SERVED, s.answersServed),
		("  requests for \"as new but different\" not repeated: %d"):format(s.reqRepeats),
		("  sync v2: requests to the author's account %d, to members %d, to officers %d; presence replies sent %d, not sent %d, heard with groups ahead %d; NACK sent %d, heard %d, groups given up after %d providers %d"):format(
			s.reqToOwn, s.reqToMembers, s.reqToOfficers, s.hiSent, s.hiSkipped, s.hints, s.nacksSent, s.nacksHeard, Sync.REQ_TRIES, s.tooManyTries),
		("  sync v2 limits (M25.6): requests served %d (at most %d at a time, %d now), waited for a place %d, answered NACK when full %d, evicted from the wait by a bigger need %d; providers silent for %d s: %d, waits after %d providers failed: %d"):format(
			s.reqServed, Sync.SERVE_MAX, servingNow(), s.serveWaited, s.serveFull, s.serveEvicted, Sync.REQ_SILENCE, s.silences, Sync.REQ_TRIES, s.backoffs),
		("  record streams: %d started, %d done, %d running now (peak %d); %d step(s), %d message(s) built; not started: %d same one running, %d left out"):format(
			s.streamsStarted, s.streamsDone, #state.streams, s.streamsPeak, s.streamSteps, s.streamMessages, s.streamsSame, s.streamsDropped),
		("  own records sent back to an author whose revisions were behind: %d"):format(s.sentBack),
		("  handbook: requests %d, answers on GUILD %d, repeated requests skipped %d"):format(s.hbRequests, s.hbAnswers,
			s.hbServedSkipped),
		("  builds kit: requests %d, answers on GUILD %d; guides asked %d, requests heard %d, answered by WHISPER %d"):format(
			s.bkRequests, s.bkAnswers, s.bkGuideRequests, s.bkGuideAsks, s.bkGuideAnswers),
		("  pause: %s; paused %d, resumed %d; REC left out %d, HELLO not sent %d, pushes and requests not sent %d"):format(
			state.paused and ("PAUSED (%s) for %d s, local changes waiting in %d set(s)"):format(tostring(state.pauseReason),
				now() - (state.pausedAt or now()), count(state.dirty))
				or "not paused", s.pauses, s.resumes, s.pausedRec, s.pausedHello, s.pausedSkipped),
		("  combat: %s; pauses after a fight %d"):format(holding() and "holding" or "not holding", s.combatResumes),
		("  levels (M25.7): %s; sets opened by a page: %s; groups not asked for (level) %d, asked for some sets %d; \"nothing newer\" sent %d, heard %d"):format(
			Sync.LEVELS and "on" or "off", (function()
				local list = Sync:OpenSets()
				return #list > 0 and concat(list, ", ") or "none"
			end)(), s.levelSkipped, s.levelPartial, s.nothingNewSent, s.nothingNewHeard),
	}
end

-- The HELLO reads the whole store: its time is an entry of /accord debug (Core/Perf.lua).
do
	local sendHello = Sync.SendHello
	function Sync:SendHello(...)
		local Perf = ns.Perf
		local started = Perf and Perf.Start("sync", "HELLO sent")
		local result = sendHello(self, ...)
		if started then Perf.Stop("sync", "HELLO sent", started) end
		return result
	end
end

if ns.addon then
	ns.addon.Sync = Sync
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Sync", function() return Sync:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist) Sync:OnMessage(msg, sender, dist) end)
		ns.Bus:On("STORE_CHANGED", function(set, id, origin) Sync:OnStoreChanged(set, id, origin) end)
		ns.Bus:On("GUILD_CHANGED", function(key) Sync:OnGuildChanged(key) end)
		-- many records changed at once, or the store was swapped: the summary is read whole again
		ns.Bus:On("DEMO_CHANGED", function() Sync:Invalidate() end)
		ns.Bus:On("BACKUP_IMPORTED", function() Sync:Invalidate() end)
		ns.Bus:On("SETTINGS_CHANGED", function(key)
			if key == "clear" then Sync:Invalidate() end
		end)
	end
	-- the pause (SPEC-02 §4.8): an instance is entered and left through a loading screen, a flight takes the control
	-- of the character away and gives it back, a vehicle says so; a fight starts and ends
	ns.EmbedEvents(Sync)
	local function update() Sync:UpdatePause() end
	local function updateTwice()
		Sync:UpdatePause()
		compat().After(Sync.CONTROL_CHECK, update)
	end
	local function vehicle(_, unit) if unit == "player" then updateTwice() end end
	Sync:RegisterEvent("PLAYER_ENTERING_WORLD", update)
	Sync:RegisterEvent("ZONE_CHANGED_NEW_AREA", update)
	Sync:RegisterEvent("PLAYER_CONTROL_LOST", updateTwice)
	Sync:RegisterEvent("PLAYER_CONTROL_GAINED", updateTwice)
	Sync:RegisterEvent("UNIT_ENTERED_VEHICLE", vehicle)
	Sync:RegisterEvent("UNIT_EXITED_VEHICLE", vehicle)
	Sync:RegisterEvent("PLAYER_REGEN_DISABLED", function() Sync:OnCombat(true) end)
	Sync:RegisterEvent("PLAYER_REGEN_ENABLED", function() Sync:OnCombat(false) end)
	if ns.Transport then ns.Transport.HoldFilter = Sync.HoldsMessage end
	if ns.OnEnable then
		ns.OnEnable(function() if ns.GuildKey and ns.GuildKey:Current() then Sync:Start() end end)
	end
end
