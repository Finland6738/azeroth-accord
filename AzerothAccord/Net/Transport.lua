-- Transport: the queue between the codec and the wire (SPEC-02 §1, §5, ADR 0004). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Net/Transport.lua), same owner, GPL-3.0 (ADR 0018): the queue, priorities, keys,
-- lockdown hold and throttle retries come from there. Accord has no public channel, so the
-- channel gap, byte budget and listen-only mode are left out; new here are the per-distribution gap, the guild stamp
-- of every message, the queue saved at logout and restored at login, and the own-echo check of OFFICER.
--
--   Transport:Send(dist, msg, opts)   dist = GUILD | OFFICER | WHISPER, msg = { t = "REC", ... fields ... },
--                                     opts = { target, prio = ALERT|NORMAL|BULK, key, ttl, rateGroup, rate, onSent, onFail,
--                                              guildless }
--   Receive: Comm (prefix Codec.PREFIX) -> Transport:OnReceive -> Codec:Decode -> Bus NET_MESSAGE(msg, sender, dist).
--
-- Transport is the adapter over AzerothLib-Comm-1.0 (ADR 0061): the library cuts a text into the pieces of the wire, sends
-- them through ChatThrottleLib and puts together the ones that arrive. No other file of the addon names it.
--
-- Rules (all numbers are fields of Transport and are read on every use):
--   * one message per GAP[dist] seconds on each distribution; ChatThrottleLib paces the bytes below that;
--   * RATE[type] = { count, seconds }: at most that many messages of the type (HELLO: one per five minutes, NET-04);
--     messages sent with the same opts.rateGroup count once; opts.rate names another entry of RATE to count in (the
--     refresh button's HELLO_CLICK, GASK_CLICK, RASK_CLICK, #569);
--   * NET-05: nothing is handed to the client during a chat lockdown or an addon restriction: the messages wait, the
--     latest one per `key` wins, BULK ones older than BULK_TTL are dropped; a lockdown refusal of the client is a wait;
--   * SPEC-14 §10: during a boss encounter only ALERT messages go, the others wait (switch "season", M10.5);
--   * a throttle result retries after RETRY_DELAY seconds, at most MAX_RETRIES times;
--   * every message carries the guild key it was written for: it waits while the guild is not known yet and is dropped
--     if the character is in another guild by then (a message of one guild never reaches another); a message sent with
--     opts.guildless (the GPROF request of a character without a guild, SPEC-25 §6.4) carries none, does not wait for
--     a guild and is dropped if the character joins one while it waits; a message with a guild key is also dropped once
--     the character has been without a guild for GUILDLESS_GRACE seconds (#474);
--   * #474: the TICK timer runs only while something may leave within SLEEP_MIN seconds. Otherwise one timer sleeps
--     until the next deadline (retry, rate, lane, expiry), or GATE_RECHECK seconds while a gate with no sure end is closed (lockdown,
--     restriction, boss silence, demo mode, unknown guild); a new message, a send's answer and the events that reopen
--     a gate start the TICK timer again;
--   * at logout the waiting messages are saved in AzerothAccordCharDB.outbox and queued again at the next login
--     (without their callbacks), so nothing is lost while the game is closed (SPEC-02 §5);
--   * receiving (SPEC-11 §6.3): a sender that makes this client decode more than FLOOD[1] bytes in FLOOD[2] seconds is in
--     quarantine for QUARANTINE seconds: every message of it is dropped before decoding. Net/Sync.lua puts a sender in
--     quarantine too (too many refused records). The counters start again at every change of guild. Receiving never
--     touches the send queue;
--   * the pause in instances (SPEC-02 §4.8): while Net/Sync.lua pauses the sync it names the message types to leave out
--     (Transport:PauseTypes): a received message of those types is dropped before decoding, its type read from the
--     plain-text header (reason "paused"), and the ones of those types still waiting to be sent are dropped.
--
--   * protocol 2 (SPEC-28 §6, §9, SYN-33, SYN-34, SYN-60, SYN-62; M25.5): every message goes on the new prefix
--     (Codec.PREFIX). The prefix of protocol 1 (Codec.V1_PREFIX) is still registered, but of what arrives there only the
--     plain-text header is read, never the body: a sender whose header says protocol 1 joins the list of the clients that
--     still speak it (Transport:V1Peers, in memory, with when it was last heard), and nothing is ever whispered to it (the
--     message is dropped as it leaves, reason "v1"). Any message of that sender on the new prefix takes it off the list.
--     Transport:SendSignal puts the header-only UPGRADE signal on the old prefix (Net/Upgrade.lua); it is never saved.
--
-- Bus events: NET_MESSAGE(msg, sender, dist), PROTOCOL_NEWER(dist) once per session (GUILD or OFFICER), TRANSPORT_READ_ONLY(active),
-- PROTOCOL_V1_HEARD(sender) the first time a client of protocol 1 is heard in the session (Net/Upgrade.lua).
-- Sender names go to the Bus and nowhere else: never printed, never stored here.
local ADDON_NAME, ns = ...
ns = ns or {}
local Transport = {}
ns.Transport, ns.modules = Transport, ns.modules or {}
ns.modules.Transport = Transport

local type, pairs, ipairs, pcall, tostring, tonumber = type, pairs, ipairs, pcall, tostring, tonumber
local match = string.match
local tinsert, tremove, sort = table.insert, table.remove, table.sort

---------------------------------------------------------------------------------------------------------------------
-- Constants
---------------------------------------------------------------------------------------------------------------------
Transport.REFUSED_HOLD = 60   -- seconds the queue holds after the client refused a send as restricted

Transport.GAP = { GUILD = 1.0, OFFICER = 1.0, WHISPER = 0.25 }   -- seconds between two messages of a distribution
Transport.BULK_TTL = 600          -- a BULK message waiting longer than this is dropped
Transport.MAX_RETRIES = 3
Transport.RETRY_DELAY = 5         -- seconds after a throttle result
Transport.TICK = 0.2              -- pass interval of the queue while something may leave soon
Transport.SLEEP_MIN = 2           -- a wait this long stops the ticker (#474); the gaps between two sends keep it
Transport.GATE_RECHECK = 0.4      -- seconds between two looks at a gate whose end no event is sure to announce
Transport.GUILDLESS_GRACE = 30    -- without a guild this long (IsInGuild may lag at a login) its messages are dropped
Transport.QUEUE_MAX = 200         -- pending messages (all distributions together)
Transport.LOCKDOWN_RECHECK = 1    -- seconds to wait after the client refused a message with "lockdown"
Transport.SAVED_MAX_AGE = 86400   -- a saved message older than this (server time) is not sent again
-- type -> { count, seconds }; DIGEST: at most one every 2 s, the others wait in the queue with their key (SPEC-11 §6.4)
-- GASK (the group finder's question of who comes later, SPEC-13 §6.7): at most one every 10 minutes
Transport.RATE = { HELLO = { 1, 300 }, BHELLO = { 1, 300 }, OHELLO = { 1, 300 }, DIGEST = { 1, 2 }, GASK = { 1, 600 },
	RASK = { 2, 600 },   -- RASK: the rallies' question, with the answers or without (SPEC-14 §9)
	-- what the page's refresh button sends (#569), counted apart from the automatic ones: opts.rate names the entry
	HELLO_CLICK = { 1, 60 }, GASK_CLICK = { 1, 10 }, RASK_CLICK = { 1, 10 },
	-- the rows of this client's own records announced on GUILD (Net/Vouch.lua, SPEC-28 SYN-30): the latest waits with its key
	MANIFEST_OWN = { 1, 600 } }
Transport.FLOOD = { 262144, 60 }  -- decoded bytes a sender may make this client decode per window of seconds
-- NET-03 (review 2026-12-02): a message in several pieces waits while another one in several pieces is still leaving on
-- the same lane (a distribution, or one whisper target), at most LANE_HOLD seconds. A receiver puts together one message
-- per prefix, distribution and sender: two crossed would both be lost. The library keeps them apart too, for as long as it
-- takes; here a message waits because the checks of the guild and of the officers are made again as it leaves.
Transport.LANE_HOLD = 60
Transport.QUARANTINE = 600        -- seconds every message of a flooding sender is dropped before decoding

Transport.DISTS = { GUILD = true, OFFICER = true, WHISPER = true }
local RANK = { ALERT = 1, NORMAL = 2, BULK = 3 }

-- Default priority per message type; types the table does not list go NORMAL.
Transport.PRIORITY = {
	REQ = "ALERT", VOTE = "ALERT", SALT = "ALERT", LEDGER = "ALERT", GAPP = "ALERT", BALLOT = "ALERT", KUDOS = "ALERT",
	HELLO = "NORMAL", GASK = "NORMAL", RASK = "NORMAL", BHELLO = "NORMAL", OHELLO = "NORMAL", REC = "NORMAL", DIGEST = "NORMAL",
}

-- Retail codes; the client's own Enum.SendAddonMessageResult wins when it exists (M0 S5 reads the real values).
local CODES = {
	Success = 0, InvalidPrefix = 1, InvalidMessage = 2, AddonMessageThrottle = 3, InvalidChatType = 4, NotInGroup = 5,
	TargetRequiresGuild = 6, InvalidChannel = 7, ChannelThrottle = 8, GeneralError = 9, AddOnMessageLockdown = 11,
	TargetOffline = 12,
}
local function codes()
	local enum = ns.Compat and ns.Compat.Resolve("Enum.SendAddonMessageResult")
	if type(enum) ~= "table" then return CODES end
	local merged = {}
	for name, code in pairs(CODES) do merged[name] = type(enum[name]) == "number" and enum[name] or code end
	return merged
end

local function codeName(code)
	for name, value in pairs(codes()) do
		if value == code then return name end
	end
	return tostring(code)
end

-- The client limit is 255 bytes of text; until M0 measures whether the prefix counts, the chunks stay below 255 minus
-- the prefix: a few bytes lost per chunk, no risk of InvalidMessage.
Transport.WIRE_LIMIT = 255
local function maxWire(prefix) return Transport.WIRE_LIMIT - #(prefix or Transport.PREFIX or "") end

-- true when Frame splits `text` in more than one piece.
function Transport.Multipart(text, prefix)
	if type(text) ~= "string" then return false end
	local len = #text
	if match(text, "^[\001-\009]") then len = len + 1 end
	return len > maxWire(prefix)
end

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
local function newStats()
	return {
		sent = 0, sentBytes = 0, failed = 0, throttled = 0, retried = 0, coalesced = 0, restored = 0, converted = 0, saved = 0,
		dropped = 0, droppedBy = {}, demoRefused = 0,     -- send side: reason -> count; refused in demo mode (M7.4)
		received = 0, rxDropped = 0, rxReasons = {}, rxNewer = 0, echoes = 0, quarantined = 0,
		v1Received = 0, v1Other = 0, signals = 0,          -- the prefix of protocol 1: heard, not protocol 1, signals sent
		encodeFailed = 0, callbackErrors = 0, queuePeak = 0,
		combatReceived = 0, combatMs = 0, combatMaxMs = 0,   -- #580: what receiving cost during fights
		sentBy = { GUILD = 0, OFFICER = 0, WHISPER = 0 }, bytesBy = { GUILD = 0, OFFICER = 0, WHISPER = 0 },
	}
end

local state
local function resetState()
	state = {
		queue = {}, seq = 0, keys = {},            -- pending items sorted by (rank, seq); key -> item
		inflight = 0, ticker = nil,
		sleep = nil,                                 -- the one-shot timer of the wait while the ticker is stopped (#474)
		guildlessSince = nil,                        -- when the client was first seen without a guild
		lanes = {},                                  -- lane -> { item, at }: the message in pieces leaving on it (NET-03)
		lastAt = {}, typeLog = {}, holdUntil = {},
		held = nil, readOnly = false,                -- why nothing is handed to the client right now
		refusedAt = nil, flagged = false,            -- the last send the client refused as restricted; the client's flag
		newerNotified = false,
		flood = {}, quarantine = {},                 -- lower-case sender -> { start, bytes } / time the quarantine ends
		pausedTypes = nil,                           -- type -> true: dropped before decoding while the sync pauses (SPEC-02 §4.8)
		v1 = {},                                     -- peer id -> { name, at }: clients heard on the prefix of protocol 1 (SYN-62)
		stats = newStats(),
	}
	Transport.state = state
end
resetState()

local function compat() return ns.Compat end
local function now() return compat().Now() end
local function serverNow() return compat().ServerTime() end
local function guildKey() return ns.GuildKey and ns.GuildKey:Current() or nil end
local function unsure() return ns.Role ~= nil and ns.Role.Unsure ~= nil and ns.Role:Unsure() end   -- #683

local function callUser(fn, ...)
	if type(fn) ~= "function" then return end
	local ok, err = pcall(fn, ...)
	if not ok then
		state.stats.callbackErrors = state.stats.callbackErrors + 1
		if ns.Diagnostics then ns.Diagnostics.Capture(err) end
		local handler = geterrorhandler and geterrorhandler()
		if handler then handler(err) end
	end
end

local function emit(event, ...)
	if ns.Bus then ns.Bus:Emit(event, ...) end
end

---------------------------------------------------------------------------------------------------------------------
-- The wire: AzerothLib-Comm
---------------------------------------------------------------------------------------------------------------------
local function comm() return LibStub and LibStub("AzerothLib-Comm-1.0", true) end

-- The pieces of `text` as they leave (chunk size: see maxWire; `prefix` when not Transport.PREFIX); nil without the library.
function Transport.Frame(text, prefix)
	local Comm = comm()
	return Comm and Comm.Frame(text, maxWire(prefix))
end

-- Default wire: wire(prio, text, dist, target, done, prefix). `done(result)` is called once, when the last piece has left:
-- the result code of the client (0 = accepted), the first refusal of a message in pieces, or a string when the message did
-- not reach the client ("nolib", "error: ...", "stalled").
-- `prefix` is nil for every message but the signal on the prefix of protocol 1 (Transport:SendSignal).
-- The test suite and the network simulator replace this function.
function Transport.wire(prio, text, dist, target, done, prefix)
	local Comm = comm()
	if not Comm or not Transport.registered then return done("nolib") end
	local ok, err = pcall(Comm.Send, Comm, prefix or Transport.PREFIX, text, dist, target, prio, done)
	if not ok then done("error: " .. tostring(err):sub(1, 80)) end   -- a prefix that is not registered
end

---------------------------------------------------------------------------------------------------------------------
-- Queue helpers
---------------------------------------------------------------------------------------------------------------------
local function before(a, b)
	if a.rank ~= b.rank then return a.rank < b.rank end
	return a.seq < b.seq
end

local function insertSorted(item)
	local queue = state.queue
	local at = #queue + 1
	for i = 1, #queue do
		if before(item, queue[i]) then at = i break end
	end
	tinsert(queue, at, item)
	if item.key then state.keys[item.key] = item end
end

local function removeFromQueue(item)
	local queue = state.queue
	for i = 1, #queue do
		if queue[i] == item then
			tremove(queue, i)
			if item.key and state.keys[item.key] == item then state.keys[item.key] = nil end
			return true
		end
	end
	return false
end

-- The ticker is known by a number too: a pass of a ticker that is not the current one does nothing, so a ticker the
-- client would not cancel can never run the queue (fix of 2026-12-05: hundreds of tickers ran it at once).
local function stopTicker()
	state.tickerId = (state.tickerId or 0) + 1
	if state.ticker then
		if state.ticker ~= true then state.ticker:Cancel() end
		state.ticker = nil
	end
end

local function stopSleep()
	if state.sleep then state.sleep:Cancel() state.sleep = nil end
end

local pass   -- forward

local function ensureTicker()
	if state.ticker or #state.queue == 0 then return end
	stopSleep()
	state.tickerId = (state.tickerId or 0) + 1
	local id, owner = state.tickerId, state
	-- `true` when the client gave no handle: there is still one ticker, never a second one
	state.ticker = compat().NewTicker(Transport.TICK, function()
		if state == owner and state.tickerId == id then pass() end
	end) or true
end

-- A message that leaves the transport without having been sent (or after a final refusal).
local function settle(item, reason)
	local s = state.stats
	if reason == "replaced" then
		s.coalesced = s.coalesced + 1
	elseif reason ~= "cancelled" then
		s.dropped = s.dropped + 1
		s.droppedBy[reason] = (s.droppedBy[reason] or 0) + 1
	end
	callUser(item.onFail, reason)
end

local function drop(item, reason)
	removeFromQueue(item)
	settle(item, reason)
end

local function prune(log, t, window)
	local keep = 1
	for i = 1, #log do
		local e = log[i]
		if not e.dead and t - e.time < window then log[keep] = e keep = keep + 1 end
	end
	for i = #log, keep, -1 do log[i] = nil end
end

-- The live entry of `group` in a rate log, if any.
local function groupEntry(log, group)
	if not group then return nil end
	for _, e in ipairs(log) do
		if e.group == group then return e end
	end
	return nil
end

local function rateFits(item, t)
	local rate = Transport.RATE[item.rate]
	if not rate then return true end
	local log = state.typeLog[item.rate]
	if not log then return true end
	prune(log, t, rate[2])
	if groupEntry(log, item.rateGroup) then return true end   -- the group already paid for its slot
	return #log < rate[1]
end

local function setGate(held, readOnly)
	state.held = held
	if state.readOnly ~= readOnly then
		state.readOnly = readOnly
		emit("TRANSPORT_READ_ONLY", readOnly)
	end
end

function Transport:IsReadOnly() return state.readOnly end

-- SPEC-14 §10 (M10.5): during a boss encounter (ENCOUNTER_START to ENCOUNTER_END, or while the client says one is in
-- progress) NORMAL and BULK messages wait in the queue; only ALERT ones go. Behind the switch "season" (on since M10.10).
function Transport.BossSilence()
	if not (ns.Features and ns.Features.On("season")) then return false end
	return compat().EncounterInProgress() and true or false
end
function Transport:Held() return state.held end

---------------------------------------------------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------------------------------------------------

-- Adds a ready item (from Send or from the saved outbox) to the queue, applying the key and the size bound.
local function enqueue(item)
	item.multi = Transport.Multipart(item.payload, item.prefix) or nil
	local old = item.key and state.keys[item.key]
	if old then
		if item.keepPlace then item.seq = old.seq end   -- #580: sent again and again, it still gets its turn
		drop(old, "replaced")   -- only the latest message per key is kept
	end
	local queue = state.queue
	if #queue >= Transport.QUEUE_MAX then
		-- the queue is sorted by priority then age: drop the oldest message of the lowest priority present
		local victim = queue[#queue]
		for i = #queue, 1, -1 do
			if queue[i].rank ~= victim.rank then break end
			victim = queue[i]
		end
		if victim.rank >= item.rank then
			drop(victim, "overflow")
		else
			settle(item, "overflow")
			return nil, "full"
		end
	end
	insertSorted(item)
	if #queue > state.stats.queuePeak then state.stats.queuePeak = #queue end
	ensureTicker()
	return item
end

-- true when a message of the officer tools (opts.officerOnly, SPEC-12 OFF-05) may go to `dist` / `target` now: never on
-- GUILD, on OFFICER always, by WHISPER only to a character that is an officer in this client's roster.
local function officerAllowed(dist, target)
	if dist == "OFFICER" then return true end
	if dist ~= "WHISPER" then return false end
	local member = ns.Store and ns.Store:Member(target)
	return member ~= nil and member.officer == true
end

---------------------------------------------------------------------------------------------------------------------
-- Whisper targets and reachability (SPEC-02 §1.1, fix of 2026-11-28)
---------------------------------------------------------------------------------------------------------------------
-- The game answers an addon WHISPER it cannot deliver with a yellow system line ("No player named '%s' is currently
-- playing."). On WoW Forever a character has several spellings: the roster's "Name Surname", the "Name-Surname" of the
-- addon message senders and of player links, and inside an instance a sender may carry a realm. A spelling heard once
-- may stop working (after a loading screen, a logout), so the name is chosen as the message leaves the queue, never
-- when it was queued, by Transport.WhisperTarget:
--   1. the sender string the game itself gave in the latest addon message of that character;
--   2. the name the caller gave (usually the sender of the message being answered);
--   3. the roster's name, then its link form (Compat.LinkName);
-- a spelling the game refused (a "not found" line within MISS_WINDOW seconds of the whisper) is skipped for
-- BAD_FORM_TTL seconds; with none left the character is unreachable for UNREACHABLE seconds, twice that after the
-- next such wait and so on up to BAD_FORM_TTL, and for UNREACHABLE seconds after the client's TargetOffline. Any message heard from the character ends this. The roster's online flag is not used: it
-- lags behind a login, and a whisper dropped for it would leave a guildmate who just arrived without its answer.
-- A first name alone is never tried: other players of the realm may have it, and they would get the guild's data.
Transport.MISS_WINDOW = 15        -- seconds after an Accord whisper in which a "not found" line is Accord's
Transport.UNREACHABLE = 120       -- seconds a character with no working spelling gets no whisper (doubled each time)
Transport.BAD_FORM_TTL = 1800     -- seconds a refused spelling is not tried again
Transport.LOADING_HOLD = 5        -- seconds whispers wait after a loading screen (PLAYER_ENTERING_WORLD in a session)
-- The game's lines for a whisper it could not deliver: the client's global strings, else the English text.
Transport.NOT_FOUND_GLOBALS = { "ERR_CHAT_PLAYER_NOT_FOUND_S", "ERR_CHAT_PLAYER_AMBIGUOUS_S" }
Transport.NOT_FOUND_DEFAULTS = { "No player named '%s' is currently playing.", "%s: Player name is ambiguous." }
Transport.TEMPLATES_MAX = 3       -- unknown lines naming an Accord target kept (redacted) for /accord debug

local function peers()
	if not state.peers then
		state.peers = { heard = {}, bad = {}, unreachable = {}, rounds = {}, recent = {}, recentCount = 0, typed = {},
			stats = { misses = 0, missBy = {}, hidden = 0, notOurs = 0, unmatched = 0, templates = {},
				unreachable = 0, holds = 0, retargeted = 0, targetOffline = 0 } }
	end
	return state.peers
end

local function formKey(name) return (name:lower():gsub(" ", "-")) end   -- "Name Surname" and "Name-Surname" are one

-- The roster entry a name or sender string stands for, or nil. On a client without realms "Name-X" may be the link
-- form of "Name X" (Store:Member knows it) or "Name" with a realm the game added (inside an instance).
local function rosterEntry(name)
	local S = ns.Store
	if not (S and S.Member) then return nil end
	local entry = S:Member(name)
	if entry or compat().Player.Realm() then return entry end
	local base, realm = compat().SplitName(name)
	if realm and base and base ~= name then
		entry = S:Member(base)
		if entry then return entry end
		-- "Name-Realm" for the roster's "Name Surname": only when one member of the guild has that first name. The
		-- whisper then goes to the roster's spellings of that member, never to the first name alone.
		local firstName = base:match("^[^%s%-]+")
		if firstName and S.MemberByFirstName then return S:MemberByFirstName(firstName) end
	end
	return nil
end

-- The identity of a character for the reachability tables: its GUID when the roster knows it, else the spelling.
function Transport.PeerId(name)
	local entry = rosterEntry(name)
	if entry and type(entry.guid) == "string" then return entry.guid, entry end
	return formKey(name), entry
end

-- The format of a spelling, for /accord debug (never the name itself, SPEC-11 §6.6): "plain", "surname (space)",
-- "surname (hyphen)", "realm" or "surname and realm".
function Transport.NameFormat(name)
	if type(name) ~= "string" or compat().IsSecret(name) then return "?" end
	local space, hyphen = name:find(" ", 1, true) ~= nil, name:find("-", 1, true) ~= nil
	if not hyphen then return space and "surname (space)" or "plain" end
	if space then return "surname and realm" end
	if compat().Player.Realm() then return "realm" end
	local S = ns.Store
	local entry = S and S.Member and S:Member((name:gsub("%-", " ")))
	if entry and type(entry.name) == "string" and formKey(entry.name) == formKey(name) then return "surname (hyphen)" end
	return "realm"
end

local function candidates(name, id, entry)
	local list, seen = {}, {}
	local function add(form)
		if form and compat().PlainName(form) and not seen[form:lower()] then
			seen[form:lower()] = true
			list[#list + 1] = form
		end
	end
	local heard = peers().heard[id]
	if heard then add(heard.form) end
	add(name)
	if entry and type(entry.name) == "string" then
		add(entry.name)
		add(compat().LinkName(entry.name))
	end
	return list
end

-- The spelling to hand to the client for a whisper to `name` now and the character's identity, or nil plus "unreachable" /
-- "target".
function Transport.WhisperTarget(name)
	if type(name) ~= "string" or name == "" or compat().IsSecret(name) then return nil, "target" end
	local P, t = peers(), now()
	local id, entry = Transport.PeerId(name)
	local u = P.unreachable[id]
	if u then
		if u > t then return nil, "unreachable" end
		-- NET-08 (review 2026-12-02): the wait is over, but a refused spelling stays refused for its own BAD_FORM_TTL:
		-- only a spelling not refused yet, or whose refusal ran out, is tried
		P.unreachable[id] = nil
	end
	local bad = P.bad[id]
	for _, form in ipairs(candidates(name, id, entry)) do
		local untilAt = bad and bad[form:lower()]
		if not untilAt or untilAt <= t then return form, id end
	end
	-- no spelling left: each wait in a row is twice the one before, up to BAD_FORM_TTL (Heard starts again from UNREACHABLE)
	local rounds = P.rounds[id] or 0
	P.rounds[id] = rounds + 1
	P.unreachable[id] = t + math.min(Transport.UNREACHABLE * 2 ^ rounds, Transport.BAD_FORM_TTL)
	return nil, "unreachable"
end

-- true while whispers to `name` are held back (no working spelling, or the TargetOffline wait).
function Transport:IsUnreachable(name)
	if type(name) ~= "string" or name == "" then return false end
	local u = peers().unreachable[(Transport.PeerId(name))]
	return u ~= nil and u > now()
end

-- A message from `sender` arrived: its spelling works, the character is reachable again.
function Transport.Heard(sender)
	if type(sender) ~= "string" or sender == "" or compat().IsSecret(sender) then return end
	local P = peers()
	local id = Transport.PeerId(sender)
	P.heard[id] = { form = sender, at = now() }
	P.unreachable[id] = nil
	if P.rounds then P.rounds[id] = nil end
	if P.bad[id] then P.bad[id][sender:lower()] = nil end
end

local function pruneRecent(t)
	local P = peers()
	if P.recentCount < 64 then return end
	local n = 0
	for key, r in pairs(P.recent) do
		if t - r.at > Transport.MISS_WINDOW then P.recent[key] = nil else n = n + 1 end
	end
	P.recentCount = n
end

-- Remembers that Accord whispered `form` (for the system-message filter).
local function noteWhisper(form, id, t)
	local P = peers()
	local key = formKey(form)
	if not P.recent[key] then P.recentCount = P.recentCount + 1 end
	P.recent[key] = { id = id, form = form, at = t }
	pruneRecent(t)
end

-- For the new engine (Engine/Live.lua), which sends on its own prefixes: the spelling for a whisper to `name` now, noted as above; nil: not now.
function Transport.Whispering(name)
	local form, id = Transport.WhisperTarget(name)
	if form then noteWhisper(form, id, now()) end
	return form
end

-- The recent Accord whisper the game's line names, or nil: Accord whispered it within MISS_WINDOW seconds and the
-- player did not type a whisper to it in that time (then the line is the player's own and stays).
local function recentFor(name)
	if type(name) ~= "string" or name == "" then return nil end
	local P, t, key = peers(), now(), formKey(name)
	local r = P.recent[key]
	if not r or t - r.at > Transport.MISS_WINDOW then return nil end
	local typed = P.typed[key]
	if typed and t - typed <= Transport.MISS_WINDOW then return nil end
	return r
end

-- Marks the spelling of a recent whisper as refused; counts the miss by format.
local function miss(r, shownAs)
	local P, t = peers(), now()
	P.bad[r.id] = P.bad[r.id] or {}
	P.bad[r.id][r.form:lower()] = t + Transport.BAD_FORM_TTL
	local s = P.stats
	s.misses = s.misses + 1
	local label = Transport.NameFormat(r.form)
	local shown = shownAs and Transport.NameFormat(shownAs) or label
	if shown ~= label then label = label .. ", shown as " .. shown end
	s.missBy[label] = (s.missBy[label] or 0) + 1
end

local function toPattern(text)
	local p = text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	p = p:gsub("%%%%s", "(.+)", 1)
	return "^" .. p .. "$"
end

local function missPatterns()
	local out = {}
	for i, global in ipairs(Transport.NOT_FOUND_GLOBALS) do
		local text = compat().Resolve(global)
		if type(text) ~= "string" or compat().IsSecret(text) or not text:find("%s", 1, true) then
			text = Transport.NOT_FOUND_DEFAULTS[i]
		end
		if text then out[#out + 1] = toPattern(text) end
	end
	return out
end

-- The name in a "not found" line of the game, or nil when `text` is not one (or the client hides it).
function Transport.MissedName(text)
	if type(text) ~= "string" or compat().IsSecret(text) then return nil end
	for _, pattern in ipairs(missPatterns()) do
		local name = text:match(pattern)
		if name then return name end
	end
	return nil
end

-- ChatFrame_AddMessageEventFilter on CHAT_MSG_SYSTEM: true (hide) only for a "not found" line about a name Accord
-- itself whispered within MISS_WINDOW seconds. It runs once per chat window: it decides, CHAT_MSG_SYSTEM counts.
function Transport.SystemFilter(_, _, text)
	local name = Transport.MissedName(text)
	if name and recentFor(name) then return true end
	return false
end

-- CHAT_MSG_SYSTEM: a "not found" line about an Accord whisper marks its spelling as refused.
function Transport:OnSystemMessage(text)
	if type(text) ~= "string" or compat().IsSecret(text) then return end
	local P = peers()
	local s = P.stats
	local name = Transport.MissedName(text)
	if name then
		local r = recentFor(name)
		if r then
			s.hidden = s.hidden + 1
			miss(r, name)
		else
			s.notOurs = s.notOurs + 1
		end
		return
	end
	-- a line that names a recent Accord target in a wording Accord does not know: counted, kept without names
	local low, t = text:lower(), now()
	for _, r in pairs(P.recent) do
		if t - r.at <= Transport.MISS_WINDOW and (low:find(r.form:lower(), 1, true) or low:find(formKey(r.form), 1, true)) then
			s.unmatched = s.unmatched + 1
			if #s.templates < Transport.TEMPLATES_MAX then
				local form = r.form:gsub("%p", "%%%0")
				local masked = text:gsub(form, "<name>")
				if ns.Diagnostics and ns.Diagnostics.Redact then masked = ns.Diagnostics.Redact(masked) end
				masked = masked:gsub("|", "||"):sub(1, 100)
				local known = false
				for _, m in ipairs(s.templates) do if m == masked then known = true end end
				if not known then s.templates[#s.templates + 1] = masked end
			end
			return
		end
	end
end

-- The player typed a whisper (SendChatMessage): the game's errors about that name stay visible.
function Transport.NoteTypedWhisper(chatType, target)
	if type(chatType) ~= "string" or chatType:upper() ~= "WHISPER" then return end
	if type(target) ~= "string" or compat().IsSecret(target) or target == "" then return end   -- secret first (API-02)
	peers().typed[formKey(target)] = now()
end

-- After a loading screen whispers wait `seconds` (the other client may still be on its own).
function Transport:HoldWhispers(seconds)
	local untilAt = now() + (tonumber(seconds) or Transport.LOADING_HOLD)
	if (state.holdUntil.WHISPER or 0) < untilAt then state.holdUntil.WHISPER = untilAt end
	peers().stats.holds = peers().stats.holds + 1
	ensureTicker()
end

-- The reachability tables start again (a change of guild).
function Transport:ResetPeers()
	local old = state.peers
	state.peers = nil
	if old then peers().stats = old.stats end
end

-- What today's sync says: not sent while the new engine answers for the modules (Engine/Live.lua, M30.1). The messages between two
-- players (votes, applications, the quiz) go on here, with the rules of this file (the saved queue, the spelling of a name): SPEC-29 §9.3.
Transport.OLD_SYNC = { REC = true, REQ = true, NACK = true, HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, MANIFEST = true }

-- Queues `msg` ({ t = type, ...fields }). Returns the pending item (a handle for Cancel), or nil plus a reason:
-- "dist", "shape", "target", "prio", "encode: ...", "size", "full", "officerOnly" (opts.officerOnly and the destination is
-- not for officers).
function Transport:Send(dist, msg, opts)
	-- demo mode (SPEC-11 §3.1): nothing is sent, nothing is queued; the messages already waiting stay as they are
	if ns.Demo and ns.Demo:IsActive() then
		state.stats.demoRefused = state.stats.demoRefused + 1
		return nil, "demo"
	end
	opts = type(opts) == "table" and opts or {}
	if not Transport.DISTS[dist] then return nil, "dist" end
	if type(msg) ~= "table" then return nil, "shape" end
	if Transport.OLD_SYNC[msg.t] and ns.Engine and ns.Engine.Live and ns.Engine.Live.Mode() == "on" then
		if dist == "WHISPER" and ns.Engine.Live.Answer(msg, type(opts) == "table" and opts.target) then return {} end
		return nil, "engine"
	end
	if dist == "WHISPER" and (type(opts.target) ~= "string" or opts.target == "") then return nil, "target" end
	if opts.officerOnly == true and not officerAllowed(dist, opts.target) then
		state.stats.dropped = state.stats.dropped + 1
		state.stats.droppedBy.officerOnly = (state.stats.droppedBy.officerOnly or 0) + 1
		return nil, "officerOnly"
	end
	local prio = opts.prio or Transport.PRIORITY[msg.t] or "NORMAL"
	if not RANK[prio] then return nil, "prio" end
	local Codec = ns.Codec
	if not Codec then return nil, "encode: nocodec" end
	local payload, err = Codec:Encode(msg.t, msg)
	if not payload then
		state.stats.encodeFailed = state.stats.encodeFailed + 1
		return nil, "encode: " .. tostring(err)
	end
	if #payload > Codec.MAX_TEXT then return nil, "size" end

	state.seq = state.seq + 1
	return enqueue({
		seq = state.seq, dist = dist, target = dist == "WHISPER" and opts.target or nil, t = msg.t, payload = payload,
		size = #payload, prio = prio, rank = RANK[prio], key = type(opts.key) == "string" and opts.key or nil,
		bornAt = now(), bornServer = serverNow(), ttl = tonumber(opts.ttl) or (prio == "BULK" and Transport.BULK_TTL or nil),
		rateGroup = (type(opts.rateGroup) == "string" or type(opts.rateGroup) == "number") and opts.rateGroup or nil,
		rate = Transport.RATE[opts.rate] and opts.rate or msg.t,
		attempts = 0, notBefore = 0, onSent = opts.onSent, onFail = opts.onFail,
		guild = opts.guildless ~= true and guildKey() or nil, guildless = opts.guildless == true or nil,
		officerOnly = opts.officerOnly == true or nil, keepPlace = opts.keepPlace == true or nil,
		byHand = opts.byHand == true or nil,   -- the player asked for it: it does not wait for the end of a fight
	})
end

-- true while a message of this type waits here: what the new engine says to everybody goes after it (Engine/Live.lua).
function Transport:Waits(t)
	for _, item in ipairs(state.queue) do if item.t == t then return true end end
	return false
end

-- Queues `text` as it is (no encoding) on the addon prefix `prefix`: the header-only UPGRADE signal on the prefix of
-- protocol 1 (SPEC-28 SYN-34, Net/Upgrade.lua). Never saved at logout. Returns the pending item, or nil plus a reason.
function Transport:SendSignal(dist, text, prefix, opts)
	if ns.Demo and ns.Demo:IsActive() then
		state.stats.demoRefused = state.stats.demoRefused + 1
		return nil, "demo"
	end
	opts = type(opts) == "table" and opts or {}
	if dist ~= "GUILD" and dist ~= "OFFICER" then return nil, "dist" end
	if type(text) ~= "string" or text == "" or #text > Transport.WIRE_LIMIT then return nil, "shape" end
	if type(prefix) ~= "string" or prefix == "" then return nil, "prefix" end
	local t = ns.Codec and select(2, ns.Codec.Header(text)) or nil
	t = type(t) == "string" and #t <= 16 and t or "SIGNAL"
	state.seq = state.seq + 1
	return enqueue({
		seq = state.seq, dist = dist, t = t, payload = text, size = #text, prefix = prefix, signal = true,
		prio = "BULK", rank = RANK.BULK, key = type(opts.key) == "string" and opts.key or nil,
		bornAt = now(), bornServer = serverNow(), ttl = Transport.BULK_TTL, rate = t, attempts = 0, notBefore = 0,
		guild = guildKey(), onSent = opts.onSent, onFail = opts.onFail,
	})
end

-- Withdraws a message that is still waiting. Returns true when it was.
function Transport:Cancel(item)
	if type(item) ~= "table" or not removeFromQueue(item) then return false end
	settle(item, "cancelled")
	return true
end

-- The pause in instances (SPEC-02 §4.8, Net/Sync.lua): `types` (type -> true) are dropped before decoding when they
-- arrive, and the messages of those types still waiting to be sent are dropped now (reason "paused"); nil ends it.
-- Returns how many waiting messages were dropped.
function Transport:PauseTypes(types)
	state.pausedTypes = type(types) == "table" and next(types) ~= nil and types or nil
	if not state.pausedTypes then
		ensureTicker()
		return 0
	end
	local doomed = {}
	for _, item in ipairs(state.queue) do
		if state.pausedTypes[item.t] then doomed[#doomed + 1] = item end
	end
	for _, item in ipairs(doomed) do drop(item, "paused") end
	return #doomed
end

function Transport:Pending(dist)
	if not dist then return #state.queue end
	local n = 0
	for _, item in ipairs(state.queue) do if item.dist == dist then n = n + 1 end end
	return n
end

local function expire(t)
	local doomed
	for _, item in ipairs(state.queue) do
		if item.ttl and t - item.bornAt >= item.ttl then
			doomed = doomed or {}
			doomed[#doomed + 1] = item
		end
	end
	for _, item in ipairs(doomed or {}) do drop(item, "expired") end
end

-- Messages written for another guild are dropped; nil when the current guild is not known yet (they wait). A guildless
-- message is dropped once the character is in a guild.
local function guildCheck(current)
	local doomed
	for _, item in ipairs(state.queue) do
		if (item.guild and current and item.guild ~= current) or (item.guildless and current) then
			doomed = doomed or {}
			doomed[#doomed + 1] = item
		end
	end
	for _, item in ipairs(doomed or {}) do drop(item, "guild") end
end

-- #474: a character without a guild can never send a message written for one: they are dropped after GUILDLESS_GRACE.
local function guildlessCheck(t)
	if compat().Guild.InGuild() then
		state.guildlessSince = nil
		return
	end
	state.guildlessSince = state.guildlessSince or t
	if t - state.guildlessSince < Transport.GUILDLESS_GRACE then return end
	local doomed = {}
	for _, item in ipairs(state.queue) do
		if item.guild then doomed[#doomed + 1] = item end
	end
	for _, item in ipairs(doomed) do drop(item, "guild") end
end

-- The lane of a message (NET-03): its distribution, or its whisper target.
local function laneOf(item)
	if item.dist == "WHISPER" then return "WHISPER|" .. tostring(item.target):lower() end
	return item.dist
end

-- true while another message in pieces is still leaving on the lane of `item`.
local function laneBusy(item, t)
	local key = laneOf(item)
	local lane = state.lanes[key]
	if not lane or lane.item == item then return false end
	if t - lane.at >= Transport.LANE_HOLD then   -- its answer never came: the lane is free again
		state.lanes[key] = nil
		return false
	end
	return true
end

local function freeLane(item)
	local key = laneOf(item)
	local lane = state.lanes[key]
	if lane and lane.item == item then state.lanes[key] = nil end
end

-- true for a message another module keeps in the queue for now: Transport.HoldFilter, the sync's pause in combat
-- (SPEC-02 §4.8, Net/Sync.lua).
local function heldBack(item)
	return Transport.HoldFilter ~= nil and Transport.HoldFilter(item) == true
end

-- The first message that may go now, in priority order; nil when none may. During a boss encounter only ALERT goes.
-- A message in pieces waits while another one is leaving on its lane (NET-03).
local function pick(t, current, boss)
	for _, item in ipairs(state.queue) do
		local gap = Transport.GAP[item.dist] or 1
		local last = state.lastAt[item.dist]
		local ok = item.notBefore <= t and (state.holdUntil[item.dist] or 0) <= t
			and (not boss or item.prio == "ALERT")
			and not heldBack(item)
			and (last == nil or t - last >= gap - 1e-9)
			and (item.guild == nil or item.guild == current)
		if ok and item.multi and laneBusy(item, t) then ok = false end
		if ok and not rateFits(item, t) then ok = false end
		if ok then return item end
	end
	return nil
end

-- When the queue needs its next pass (#474): the earliest time a waiting message may leave, expire or be dropped.
-- `closed`: nothing may be handed to the client now. The second value is true when no message has a time of its own to
-- leave (the gate is closed, or every one waits for something else): then even a short wait is slept through.
local function nextDeadline(t, current, boss, closed)
	local best, idle = closed and t + Transport.GATE_RECHECK or nil, true
	local function consider(at) if not best or at < best then best = at end end
	for _, item in ipairs(state.queue) do
		if item.ttl then consider(item.bornAt + item.ttl) end
		if item.guild and state.guildlessSince then consider(state.guildlessSince + Transport.GUILDLESS_GRACE) end
		if not closed then
			if (item.guild and item.guild ~= current) or (boss and item.prio ~= "ALERT") or heldBack(item) then
				consider(t + Transport.GATE_RECHECK)
			else
				local last = state.lastAt[item.dist]
				local at = math.max(item.notBefore, state.holdUntil[item.dist] or 0,
					last and last + (Transport.GAP[item.dist] or 1) or 0)
				if item.multi and laneBusy(item, t) then at = math.max(at, state.lanes[laneOf(item)].at + Transport.LANE_HOLD) end
				if not rateFits(item, t) then
					local first = state.typeLog[item.rate][1]
					if first then at = math.max(at, first.time + Transport.RATE[item.rate][2]) end
				end
				consider(at)
				idle = false
			end
		end
	end
	return best or t, idle
end

-- After a pass: no ticker for an empty queue; a long wait is slept through with one timer; else the ticker runs.
local function schedule(current, boss, closed)
	stopSleep()
	if #state.queue == 0 then return stopTicker() end
	local t = now()
	local at, idle = nextDeadline(t, current, boss, closed)
	local wait = at - t
	if wait >= Transport.SLEEP_MIN or (idle and wait > Transport.TICK) then
		local timer = compat().NewTimer(wait, function()
			state.sleep = nil
			pass()
		end)
		if timer then
			stopTicker()
			state.sleep = timer
			return
		end
	end
	ensureTicker()
end

local function giveBack(item)
	if item.typeEntry then item.typeEntry.dead = true item.typeEntry = nil end
end

local function onResult(item, result)
	state.inflight = state.inflight - 1
	ensureTicker()   -- an answer may free a lane or a rate slot: look again
	if item.multi then freeLane(item) end
	local t, s, c = now(), state.stats, codes()
	if result == c.AddOnMessageLockdown then state.refusedAt = t end   -- the client really refused: hold (see pass)
	if result == c.Success then
		if item.signal then s.signals = s.signals + 1 end
		s.sent, s.sentBytes = s.sent + 1, s.sentBytes + item.size
		s.sentBy[item.dist] = s.sentBy[item.dist] + 1
		s.bytesBy[item.dist] = s.bytesBy[item.dist] + item.size
		callUser(item.onSent)
		return
	end

	giveBack(item)
	if result == c.TargetOffline and item.dist == "WHISPER" and item.peerId then
		local P = peers()
		P.unreachable[item.peerId] = t + Transport.UNREACHABLE
		P.stats.targetOffline = P.stats.targetOffline + 1
	end
	local requeueAt
	if result == c.ChannelThrottle or result == c.AddonMessageThrottle then
		s.throttled = s.throttled + 1
		if item.attempts - 1 < Transport.MAX_RETRIES then
			requeueAt = t + Transport.RETRY_DELAY
			s.retried = s.retried + 1
		end
	elseif result == c.AddOnMessageLockdown then
		item.attempts = item.attempts - 1   -- the client refused before trying: not a try
		requeueAt = t + Transport.LOCKDOWN_RECHECK
	end

	if requeueAt then
		item.notBefore = requeueAt
		state.holdUntil[item.dist] = requeueAt
		insertSorted(item)
		ensureTicker()
		return
	end
	s.failed = s.failed + 1
	settle(item, type(result) == "number" and codeName(result) or tostring(result))
end

local function dispatch(item, t)
	removeFromQueue(item)
	item.attempts = item.attempts + 1
	state.lastAt[item.dist] = t
	if Transport.RATE[item.rate] then
		local log = state.typeLog[item.rate]
		if not log then log = {} state.typeLog[item.rate] = log end
		if not groupEntry(log, item.rateGroup) then
			item.typeEntry = { time = t, group = item.rateGroup }
			log[#log + 1] = item.typeEntry
		end
	end
	state.inflight = state.inflight + 1
	if item.multi then state.lanes[laneOf(item)] = { item = item, at = t } end
	if item.dist == "WHISPER" and item.wireTarget then noteWhisper(item.wireTarget, item.peerId, t) end
	local answered = false
	Transport.wire(item.prio, item.payload, item.dist, item.wireTarget or item.target, function(result)
		if answered then return end
		answered = true
		onResult(item, result)
	end, item.prefix)
end

-- The client's gate at `t`: why it holds ("lockdown" or a restriction kind, or nil), read only, and its restricted flag.
-- WoW Forever answers true to AreOutgoingAddonChatMessagesRestricted outside any instance while a send to GUILD still
-- succeeds (owner's test, 2026-11-27: SendAddonMessage returned 0). The flag alone does not hold: Accord sends, and
-- holds for REFUSED_HOLD seconds only after the client refused a send (AddOnMessageLockdown) while the flag is up.
local function gate(t)
	local Chat = compat().Chat
	local held = (Chat.InChatLockdown() and "lockdown") or Chat.RestrictionAny() or nil
	local flagged = Chat.OutgoingAddonRestricted()
	local readOnly = flagged and state.refusedAt ~= nil and t - state.refusedAt < Transport.REFUSED_HOLD
	return held, readOnly, flagged
end

-- true while a message queued now would wait for the client. Read now, not from the last pass (an idle queue makes none).
function Transport.Blocked()
	local held, readOnly = gate(now())
	return (held or readOnly) and true or false
end

-- One pass of the queue: expiry, the guild check, the client gate (lockdown, restrictions), then what may go.
pass = function()
	if ns.Demo and ns.Demo:IsActive() then   -- the queue waits for the exit from demo mode (SPEC-11 §3.1)
		return schedule(nil, false, true)
	end
	local t = now()
	expire(t)
	local current = guildKey()
	if current and unsure() then current = nil end   -- #683: the guild's messages wait until the client gives the guild again
	guildCheck(current)
	guildlessCheck(t)
	local held, readOnly, flagged = gate(t)
	state.flagged = flagged
	setGate(held, readOnly)
	local boss = Transport.BossSilence()
	state.boss = boss
	if not held and not readOnly then
		for _ = 1, Transport.QUEUE_MAX do
			local item = pick(t, current, boss)
			if not item then break end
			local target, why   -- for a whisper: the spelling and the identity, or nil and the reason
			if item.dist == "WHISPER" then target, why = Transport.WhisperTarget(item.target) end
			if item.officerOnly and not officerAllowed(item.dist, item.target) then
				drop(item, "officerOnly")   -- checked again as it leaves: the target may have been demoted while it waited
			elseif item.dist == "WHISPER" and Transport:IsV1Peer(item.target) then
				drop(item, "v1")   -- a client of protocol 1 never gets anything (SPEC-28 SYN-60, SYN-62)
			elseif item.dist == "WHISPER" and not target then
				local s = peers().stats
				if why == "unreachable" then s.unreachable = s.unreachable + 1 end
				drop(item, why or "target")   -- the game would answer "not found": nothing is handed to it
			else
				if target then
					if target ~= item.target then peers().stats.retargeted = peers().stats.retargeted + 1 end
					item.wireTarget, item.peerId = target, why
				end
				dispatch(item, t)
				t = now()
			end
		end
	end
	schedule(current, boss, (held or readOnly) and true or false)
end
Transport.Pass = function() pass() end   -- the ticker does this; tests and the simulator may call it directly

function Transport:Reset()
	stopTicker()
	stopSleep()
	resetState()
end

---------------------------------------------------------------------------------------------------------------------
-- The saved queue (SPEC-02 §5)
---------------------------------------------------------------------------------------------------------------------
local function outbox()
	local char = ns.Demo and ns.Demo:Real("char") or (ns.Config and ns.Config.db.char)   -- in demo mode: the saved table, not the copy
	if type(char) ~= "table" then return nil end
	if type(char.outbox) ~= "table" then char.outbox = {} end
	return char.outbox
end

-- PLAYER_LOGOUT: the waiting messages go to AzerothAccordCharDB.outbox (plain fields only: no callbacks).
function Transport:SaveQueue()
	local box = outbox()
	if not box then return 0 end
	for i = #box, 1, -1 do box[i] = nil end
	local t, server = now(), serverNow()
	for _, item in ipairs(state.queue) do
		local ttlLeft = item.ttl and (item.ttl - (t - item.bornAt)) or nil
		-- the officer tools' messages are never kept in the saved variables: the next session's sync repairs (OFF-05); nor
		-- a note of a kudos (SPEC-18 BUL-03: only its target keeps it; the sender's queue tries again) or a rare sighting
		-- (SPEC-19 §3.4: never saved), nor a GPROF request or answer (SPEC-25 §6.5: forgotten after its wait), nor a
		-- GAPPLY message (SPEC-25 §15.3: the applications and the members holding them send again from their own data), nor a WARN (SPEC-30 EVT-54), nor a WIRE (the check of /accord debug wire)
		if not item.officerOnly and not item.signal and item.t ~= "KUDOS" and item.t ~= "RARE" and item.t ~= "GPROF" and item.t ~= "GAPPLY" and item.t ~= "WARN" and item.t ~= "WIRE"
			and (ttlLeft == nil or ttlLeft > 0) then
			box[#box + 1] = { dist = item.dist, target = item.target, t = item.t, payload = item.payload, prio = item.prio,
				key = item.key, guild = item.guild, saved = server, born = item.bornServer, ttl = ttlLeft and math.floor(ttlLeft) or nil }
		end
	end
	state.stats.saved = #box
	return #box
end

-- The messages of the sync that are made again from the store after a login: one saved by an older protocol is not sent.
Transport.REBUILT = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, REQ = true, NACK = true, MANIFEST = true }

-- The payload a saved entry goes out with, or nil when it must not go (#673): the first login after a protocol change
-- finds in the outbox the messages of the old version, which every client of this one drops after the header.
--   * one of this version: as it is;
--   * the sync's own questions and summaries (REBUILT): not sent, they are made again;
--   * REC: only the player's own changes, as Sync queues them (no key, on GUILD or OFFICER); an answer or a push is not
--     sent, whoever still wants those records asks (SPEC-28 SYN-32);
--   * any other message of a version with the same body (Codec.SAME_BODY): the same body under the new header;
--   * else nothing.
local function savedPayload(e)
	local Codec = ns.Codec
	local version, t = Codec.Header(e.payload)
	if not version or version == Codec.PROTO then return e.payload end
	if Transport.REBUILT[t] then return nil end
	if t == "REC" and (e.dist == "WHISPER" or e.key ~= nil) then return nil end
	return Codec.Reheader(e.payload)
end

-- Login: the saved messages go back in the queue, then the outbox is emptied. A message older than SAVED_MAX_AGE, one
-- whose time to live ran out while the game was closed, or one of an older protocol that cannot go (savedPayload), is
-- dropped.
function Transport:RestoreQueue()
	local box = outbox()
	if not box or #box == 0 then return 0 end
	local server, t, restored = serverNow(), now(), 0
	for _, e in ipairs(box) do
		local valid = type(e) == "table" and Transport.DISTS[e.dist] and type(e.payload) == "string" and RANK[e.prio]
			and type(e.saved) == "number" and (e.dist ~= "WHISPER" or type(e.target) == "string")
		if valid then
			local away = server - e.saved
			local tooOld = server - (tonumber(e.born) or e.saved) > Transport.SAVED_MAX_AGE
			local ttl = tonumber(e.ttl)
			local payload
			if not tooOld and (ttl == nil or ttl - away > 0) then
				payload = savedPayload(e)
				if not payload then
					state.stats.dropped = state.stats.dropped + 1
					state.stats.droppedBy.version = (state.stats.droppedBy.version or 0) + 1
				end
			end
			if payload then
				if payload ~= e.payload then state.stats.converted = state.stats.converted + 1 end
				state.seq = state.seq + 1
				if enqueue({ seq = state.seq, dist = e.dist, target = e.target, t = e.t, rate = e.t, payload = payload, size = #payload,
					prio = e.prio, rank = RANK[e.prio], key = type(e.key) == "string" and e.key or nil, bornAt = t,
					bornServer = tonumber(e.born) or e.saved, ttl = ttl and (ttl - away) or nil, attempts = 0, notBefore = 0,
					guild = type(e.guild) == "string" and e.guild or nil, restored = true }) then
					restored = restored + 1
				end
			end
		end
	end
	for i = #box, 1, -1 do box[i] = nil end
	state.stats.restored = state.stats.restored + restored
	return restored
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------------------------

-- true when `sender` ("Name" or "Name-Realm", as the client gives it) is this character.
function Transport.IsSelf(sender)
	if type(sender) ~= "string" or compat().IsSecret(sender) then return false end   -- a secret name is nobody's yet
	local C = compat()
	-- WoW Forever: no realm, and the surname may come as "Name Surname" or "Name-Surname"
	local low = sender:lower()
	local full = C.Player.FullName and C.Player.FullName()
	local surname = C.Player.Surname and C.Player.Surname()
	if full and (low == full:lower() or (surname and low == (C.Player.Name() .. "-" .. surname):lower())) then return true end
	local name, realm = C.SplitName(sender)   -- "Name Surname-Realm": the realm after the last hyphen (SPEC-11 §6.6)
	if not name or name ~= C.Player.Name() then return false end
	return realm == nil or realm == C.Player.Realm()
end

local function senderKey(sender) return type(sender) == "string" and sender:lower() or "?" end

-- Puts `sender` in quarantine for QUARANTINE seconds (SPEC-11 §6.3): its messages are dropped before decoding. The
-- name stays in this table only, never in /accord debug.
function Transport:Quarantine(sender)
	local key = senderKey(sender)
	if not ((state.quarantine[key] or 0) > now()) then state.stats.quarantined = state.stats.quarantined + 1 end
	state.quarantine[key] = now() + Transport.QUARANTINE
	state.flood[key] = nil
end

function Transport:IsQuarantined(sender)
	local key = senderKey(sender)
	local untilAt = state.quarantine[key]
	if untilAt and untilAt <= now() then state.quarantine[key], untilAt = nil, nil end
	return untilAt ~= nil
end

-- How many senders are in quarantine now.
function Transport:QuarantineCount()
	local n, t = 0, now()
	for key, untilAt in pairs(state.quarantine) do
		if untilAt > t then n = n + 1 else state.quarantine[key] = nil end
	end
	return n
end

-- The counters per sender start again (a change of guild).
function Transport:ResetFlood()
	state.flood, state.quarantine = {}, {}
end

-- Adds `bytes` decoded for `sender`; true when the sender went over FLOOD and is now in quarantine.
local function countDecoded(sender, bytes)
	local key, t = senderKey(sender), now()
	local w = state.flood[key]
	if not w or t - w.start >= Transport.FLOOD[2] then
		w = { start = t, bytes = 0 }
		state.flood[key] = w
	end
	w.bytes = w.bytes + (tonumber(bytes) or 0)
	if w.bytes > Transport.FLOOD[1] then
		Transport:Quarantine(sender)
		return true
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- The prefix of protocol 1 (SPEC-28 SYN-60, SYN-62)
---------------------------------------------------------------------------------------------------------------------
-- A whole text that arrived on the prefix of protocol 1. Only its plain-text header is read (Codec.Header), never the
-- body: a header of protocol 1 puts the sender on the list of the clients that still speak it. Nothing goes to the Bus
-- but PROTOCOL_V1_HEARD, the first time a sender is heard in the session. Returns true when the sender was a v1 client.
function Transport:OnV1Receive(text, dist, sender)
	if not Transport.DISTS[dist] or type(sender) ~= "string" or sender == "" or compat().IsSecret(sender) then return false end
	if Transport.IsSelf(sender) then return false end   -- the echo of this client's own signal
	if ns.Demo and ns.Demo:IsActive() then return false end
	local version = ns.Codec and ns.Codec.Header(text)
	local s = state.stats
	if version ~= (ns.Codec and ns.Codec.V1_PROTO or 1) then
		s.v1Other = s.v1Other + 1   -- another v2 client's signal, or something that is not Accord's
		return false
	end
	s.v1Received = s.v1Received + 1
	local id = Transport.PeerId(sender)
	local known = state.v1[id] ~= nil
	state.v1[id] = { name = sender, at = now() }
	if not known then emit("PROTOCOL_V1_HEARD", sender) end
	return true
end

-- true when `name` is a client heard on the prefix of protocol 1 and not since on the new one.
function Transport:IsV1Peer(name)
	if type(name) ~= "string" or name == "" or not next(state.v1) then return false end
	return state.v1[(Transport.PeerId(name))] ~= nil
end

-- The clients of protocol 1 heard in this session: a list of { name, at } (names only for the officers' list of M25.8,
-- never printed by /accord debug).
function Transport:V1Peers()
	local out = {}
	for _, p in pairs(state.v1) do out[#out + 1] = { name = p.name, at = p.at } end
	sort(out, function(a, b) return a.at > b.at end)
	return out
end

-- Forgets the list (a change of guild, /accord sync reset). Returns how many were on it.
function Transport:ResetV1Peers()
	local n = 0
	for _ in pairs(state.v1) do n = n + 1 end
	state.v1 = {}
	return n
end

-- Called by the library with a whole (reassembled) text; counts what it costs during a fight (#580).
function Transport:OnReceive(text, dist, sender)
	local C = compat()
	local started = C.InCombat() and C.Millis()
	local Perf = ns.Perf
	if Perf and Perf.Paused() then return false, "overload" end   -- the overload guard (Core/Perf.lua)
	local measured = Perf and Perf.Start("net", "message received")
	local ok, reason = self:Receive(text, dist, sender)
	if measured then Perf.Stop("net", "message received", measured) end
	if started then
		local s, ms = state.stats, C.Millis() - started
		s.combatReceived, s.combatMs = s.combatReceived + 1, s.combatMs + ms
		if ms > s.combatMaxMs then s.combatMaxMs = ms end
	end
	return ok, reason
end

-- A whole (reassembled) text. Returns true when a message went to the Bus.
function Transport:Receive(text, dist, sender)
	local s = state.stats
	s.received = s.received + 1
	if ns.Demo and ns.Demo:IsActive() then   -- demo mode: what arrives is dropped, counted as "demo"
		s.rxDropped = s.rxDropped + 1
		s.rxReasons.demo = (s.rxReasons.demo or 0) + 1
		return false, "demo"
	end
	-- /accord debug wire (M38.3, Net/WireCheck.lua): a message to oneself, never decoded here nor handed to the Bus; the
	-- same one from another character is ignored
	if Transport.DISTS[dist] and ns.Codec and select(2, ns.Codec.Header(text)) == "WIRE" then
		if dist == "WHISPER" and Transport.IsSelf(sender) then
			s.echoes = s.echoes + 1
			if Transport.SelfCheck then Transport.SelfCheck(text) end
			return false, "self"
		end
		s.rxDropped = s.rxDropped + 1
		s.rxReasons.wire = (s.rxReasons.wire or 0) + 1
		return false, "wire"
	end
	if Transport.DISTS[dist] and Transport.IsSelf(sender) then
		-- the client echoes GUILD and OFFICER messages to the sender: an OFFICER echo proves the channel carries
		-- addon messages (M0 S5); the echo itself is not a message from someone else
		s.echoes = s.echoes + 1
		if dist == "OFFICER" and compat().Feature and compat():Feature("officerAddonChannel") ~= "available" then
			compat():SetFeature("officerAddonChannel", "available", "own OFFICER message came back")
		end
		return false, "self"
	end
	if Transport:IsQuarantined(sender) then   -- dropped before decoding (SPEC-11 §6.3)
		s.rxDropped = s.rxDropped + 1
		s.rxReasons.quarantine = (s.rxReasons.quarantine or 0) + 1
		return false, "quarantine"
	end
	local Codec = ns.Codec
	if state.pausedTypes and Codec then   -- the sync pauses in an instance: only the plain-text header is read (SPEC-02 §4.8)
		local _, t = Codec.Header(text)
		if t and state.pausedTypes[t] then
			s.rxDropped = s.rxDropped + 1
			s.rxReasons.paused = (s.rxReasons.paused or 0) + 1
			return false, "paused"
		end
	end
	local msg, reason, size
	if not Transport.DISTS[dist] then
		msg, reason = nil, "dist"
	elseif not Codec then
		msg, reason = nil, "nocodec"
	else
		msg, reason, size = Codec:Decode(text)
		if countDecoded(sender, size or (type(text) == "string" and #text or 0)) then
			msg, reason = nil, "flood"
		end
	end
	if not msg then
		if reason == "newer" then
			s.rxNewer = s.rxNewer + 1
			if Codec:ConsumeNewer() and not state.newerNotified and dist ~= "WHISPER" then
				state.newerNotified = true
				emit("PROTOCOL_NEWER", dist)
			end
		else
			s.rxDropped = s.rxDropped + 1
			s.rxReasons[reason] = (s.rxReasons[reason] or 0) + 1
		end
		return false, reason
	end
	if dist == "OFFICER" and compat():Feature("officerAddonChannel") ~= "available" then
		compat():SetFeature("officerAddonChannel", "available", "an OFFICER message arrived")
	end
	Transport.Heard(sender)   -- the spelling the game gave works: whispers to this character go to it
	if next(state.v1) then state.v1[(Transport.PeerId(sender))] = nil end   -- it speaks protocol 2 now (SYN-62)
	emit("NET_MESSAGE", msg, sender, dist)
	return true
end

-- Registers the two prefixes with the library (once). Returns false when it is not there or refuses the prefix.
-- An error raised while a message is handled, or in the `done` of one, goes to Diagnostics here and to the game's handler
-- by the library, once each.
function Transport:Register()
	if Transport.registered then return true end
	local Comm = comm()
	if not Comm then return false end
	local Codec = ns.Codec
	local function register(prefix, receive)
		return Comm:Register(prefix, receive, { maxBytes = Codec and Codec.MAX_TEXT, wireLimit = maxWire(prefix),
			onError = ns.Diagnostics and ns.Diagnostics.Capture })
	end
	if not register(Transport.PREFIX, function(text, dist, sender) Transport:OnReceive(text, dist, sender) end) then return false end
	-- the prefix of protocol 1: header only (SPEC-28 SYN-60, SYN-62)
	local v1 = Codec and Codec.V1_PREFIX
	if v1 and v1 ~= Transport.PREFIX then
		register(v1, function(text, dist, sender) Transport:OnV1Receive(text, dist, sender) end)
	end
	Transport.registered = true
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Statistics and /accord debug
---------------------------------------------------------------------------------------------------------------------
local function copyCounts(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end

-- queued, sent, dropped, throttled (and the rest) as a plain table.
function Transport:Stats()
	local s = state.stats
	local by = { GUILD = 0, OFFICER = 0, WHISPER = 0 }
	for _, item in ipairs(state.queue) do by[item.dist] = by[item.dist] + 1 end
	return {
		queued = #state.queue, queuedBy = by, inflight = state.inflight,
		sent = s.sent, sentBytes = s.sentBytes, sentBy = copyCounts(s.sentBy), bytesBy = copyCounts(s.bytesBy),
		failed = s.failed, throttled = s.throttled, retried = s.retried, coalesced = s.coalesced, restored = s.restored,
		converted = s.converted,
		saved = s.saved, dropped = s.dropped, droppedBy = copyCounts(s.droppedBy), demoRefused = s.demoRefused,
		received = s.received, rxDropped = s.rxDropped, rxReasons = copyCounts(s.rxReasons), rxNewer = s.rxNewer,
		quarantined = s.quarantined, quarantinedNow = Transport:QuarantineCount(),
		queuePeak = s.queuePeak, combatReceived = s.combatReceived, combatMs = s.combatMs, combatMaxMs = s.combatMaxMs,
		echoes = s.echoes, encodeFailed = s.encodeFailed, callbackErrors = s.callbackErrors,
		v1Received = s.v1Received, v1Other = s.v1Other, signals = s.signals, v1Now = #Transport:V1Peers(),
		readOnly = state.readOnly, held = state.held, flagged = state.flagged, whisper = Transport:WhisperStats(),
	}
end

-- The reachability counters (no names): misses by format, lines hidden, whispers not handed to the client.
function Transport:WhisperStats()
	local P = peers()
	local s, t, unreachableNow = P.stats, now(), 0
	for _, untilAt in pairs(P.unreachable) do if untilAt > t then unreachableNow = unreachableNow + 1 end end
	return {
		misses = s.misses, missBy = copyCounts(s.missBy), hidden = s.hidden, notOurs = s.notOurs, unmatched = s.unmatched,
		templates = { unpack(s.templates) }, unreachable = s.unreachable, unreachableNow = unreachableNow,
		holds = s.holds, retargeted = s.retargeted, targetOffline = s.targetOffline,
	}
end

local function countsText(t)
	local parts = {}
	for k, v in pairs(t) do parts[#parts + 1] = k .. " " .. v end
	sort(parts)
	return #parts > 0 and (" (" .. table.concat(parts, ", ") .. ")") or ""
end

-- The counters of the library for the two prefixes (M38.3): numbers only. A message over the largest one is counted here
-- ("oversize"), no longer under "rejected (size)".
local function commLines()
	local Comm = comm()
	if not Comm then return { "  comm: the library is not there" } end
	local out = {}
	for _, prefix in ipairs({ Transport.PREFIX, ns.Codec and ns.Codec.V1_PREFIX }) do
		local c = Comm:Stats(prefix)
		if c then
			out[#out + 1] = ("  comm %s: sent %d, refused %d, waited %d, replaced %d, cancelled %d, waiting now %d"):format(
				prefix, c.sent, c.refused, c.waited, c.replaced, c.cancelled, c.waiting)
			out[#out + 1] = ("  comm %s: received %d, expired %d, oversize %d, crossed %d, evicted %d, orphans %d, half now %d"):format(
				prefix, c.received, c.expired, c.oversize, c.crossed, c.evicted, c.orphans, c.streams)
		else
			out[#out + 1] = "  comm " .. prefix .. ": not registered"
		end
	end
	return out
end

function Transport:DebugLines()
	local st = self:Stats()
	local mode = "normal"
	if st.readOnly then mode = mode .. ", read-only"
	elseif st.flagged then mode = mode .. ", the client says restricted but sends go through" end
	if st.held then mode = mode .. ", held (" .. tostring(st.held) .. ")" end
	if state.boss then mode = mode .. ", boss encounter (only ALERT messages go)" end   -- NET-04
	if state.pausedTypes then mode = mode .. ", sync paused (its messages dropped before decoding)" end
	local lines = {
		("Transport: %s, prefix %s, registered %s"):format(mode, tostring(Transport.PREFIX), Transport.registered and "yes" or "no"),
		("  protocol %s on prefix %s; the prefix of protocol 1: %d message(s) of %d client(s) of protocol 1 heard (only the header read), %d other, %d signal(s) sent"):format(
			tostring(ns.Codec and ns.Codec.PROTO), tostring(Transport.PREFIX), st.v1Received, st.v1Now, st.v1Other, st.signals),
		("  queued %d (guild %d, officer %d, whisper %d), in flight %d, restored at login %d (%d of an older protocol, under this one's header)"):format(st.queued,
			st.queuedBy.GUILD, st.queuedBy.OFFICER, st.queuedBy.WHISPER, st.inflight, st.restored, st.converted),
		("  sent %d (%d bytes; guild %d, officer %d, whisper %d), failed %d, throttled %d, retried %d, replaced by key %d, dropped %d%s"):format(
			st.sent, st.sentBytes, st.sentBy.GUILD, st.sentBy.OFFICER, st.sentBy.WHISPER, st.failed, st.throttled, st.retried,
			st.coalesced, st.dropped, countsText(st.droppedBy)),
		("  received %d, own echoes %d, rejected %d%s, newer protocol %d"):format(st.received, st.echoes, st.rxDropped,
			countsText(st.rxReasons), st.rxNewer),
		("  queue peak %d; received in combat %d, %.1f ms in all, worst %.1f ms"):format(st.queuePeak, st.combatReceived,
			st.combatMs, st.combatMaxMs),
		("  senders in quarantine: %d now, %d this session"):format(st.quarantinedNow, st.quarantined),
		("  whispers the game could not deliver %d%s, their lines hidden %d, other such lines shown %d"):format(
			st.whisper.misses, countsText(st.whisper.missBy), st.whisper.hidden, st.whisper.notOurs),
		("  whispers not sent: unreachable %d (%d characters now), client said offline %d; sent to another spelling %d, waits after a loading screen %d"):format(
			st.whisper.unreachable, st.whisper.unreachableNow, st.whisper.targetOffline,
			st.whisper.retargeted, st.whisper.holds),
	}
	if st.whisper.unmatched > 0 then   -- the wording only, names redacted: an unknown "could not be contacted" line
		lines[#lines + 1] = ("  unknown lines about an Accord target: %d%s"):format(st.whisper.unmatched,
			#st.whisper.templates > 0 and (" (" .. table.concat(st.whisper.templates, " / ") .. ")") or "")
	end
	if st.demoRefused > 0 then lines[#lines + 1] = ("  refused in demo mode: %d"):format(st.demoRefused) end
	for _, line in ipairs(commLines()) do lines[#lines + 1] = line end
	return lines
end

Transport.PREFIX = ns.Codec and ns.Codec.PREFIX or "AzAccord"
Transport:Register()

if ns.addon then
	ns.addon.Transport = Transport
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Transport", function() return Transport:DebugLines() end) end
	-- each module embeds AceEvent itself: one handler per event and object, so modules never replace each other's
	ns.EmbedEvents(Transport)
	Transport:RegisterEvent("PLAYER_LOGOUT", function() Transport:SaveQueue() end)
	-- the time it started: Compat.EncounterInProgress trusts the client's answer once the start is a few seconds old, and
	-- the flag ends by itself after Compat.ENCOUNTER_MAX (NET-04)
	Transport:RegisterEvent("ENCOUNTER_START", function() if ns.Compat then ns.Compat.encounter = ns.Compat.Now() end end)
	Transport:RegisterEvent("ENCOUNTER_END", function()
		if ns.Compat then ns.Compat.encounter = nil end
		if #state.queue > 0 then pass() end
	end)
	-- #474: a restriction ended (or began): look at the queue now. pcall: a client may not know the event
	pcall(Transport.RegisterEvent, Transport, "ADDON_RESTRICTION_STATE_CHANGED", function() ensureTicker() end)
	-- the game's "not found" lines about Accord's own whispers (SPEC-02 §1.1): counted here once, hidden by the filter in
	-- every chat window; a loading screen in the session (not the login, not a /reload) holds the whispers a moment
	Transport:RegisterEvent("CHAT_MSG_SYSTEM", function(_, text) Transport:OnSystemMessage(text) end)
	Transport:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isLogin, isReload)
		-- NET-04: a loading screen ends a boss encounter for this client (it left the instance, or the event was lost)
		if ns.Compat then ns.Compat.encounter = nil end
		if not isLogin and not isReload then Transport:HoldWhispers(Transport.LOADING_HOLD) end
	end)
	if type(ChatFrame_AddMessageEventFilter) == "function" then
		pcall(ChatFrame_AddMessageEventFilter, "CHAT_MSG_SYSTEM", Transport.SystemFilter)
	end
	-- the player's own whispers keep their errors: hooksecurefunc (ADR 0003) only records the name and the time
	if type(hooksecurefunc) == "function" then
		local function typed(_, chatType, _, target) Transport.NoteTypedWhisper(chatType, target) end
		if type(SendChatMessage) == "function" then pcall(hooksecurefunc, "SendChatMessage", typed) end
		if type(C_ChatInfo) == "table" and type(C_ChatInfo.SendChatMessage) == "function" then
			pcall(hooksecurefunc, C_ChatInfo, "SendChatMessage", typed)
		end
	end
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function()
		Transport:ResetFlood()
		Transport:ResetPeers()
		Transport:ResetV1Peers()
		ensureTicker()   -- the guild is known, or gone (#474)
	end) end
	if ns.OnEnable then ns.OnEnable(function() Transport:RestoreQueue() end) end
end
