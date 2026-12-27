-- Polls: the officers' polls, the vote through the notary of the likes and the totals (M14.4; SPEC-18 §5, POLL-01..POLL-06;
-- SPEC-10 Q59, Q60; ADR 0029). Lua 5.1.
--
-- Two ordinary sets of the guild (GUILD, with the summary kind `bt`, SPEC-18 §9.2):
--   polls     Q:<n>        { q, o = { choices }, closes, results = end | live, created, state = open | cancelled },
--                          written and passed on only by officers (NET-12, `authorAny`). After the first write only
--                          `closes` moves (later, before the old closing, at most MAX_DAYS after `created`) and `state`
--                          goes open -> cancelled ("locked"). Closed is never written: a poll is closed after `closes`.
--   ballots   B:<n>:<a>    { poll, o, p, t }, written by the notary (an officer holding the salt of the likes,
--                          Data/Notary.lua), with the time of its poll (never when the vote was given):
--                            a = 16 hex digits of HMAC-SHA256(salt, "poll:<id>:acct:" .. the account key)
--                            p = 32 hex digits of HMAC-SHA256(salt, "poll:<id>:tok:" .. the voter's account token)
--                            t = 16 hex digits of HMAC-SHA256(salt, "poll:<id>:char:" .. the voting character's GUID)
--                          The pseudonyms hold the poll id: two ballots of one account in two polls are not linked, nor
--                          with the likes. Rev 1 only; one that arrives before its poll waits (POLL-04). Two notaries
--                          that record main and alt at the same moment write the same id: every client keeps the one of
--                          the author with the higher GUID (Store.Compare, same rev and time), the only replacement.
-- The vote follows the path of a like (SPEC-07 §2.2) with a message of its own, BALLOT, so a v0.13 notary never takes it
-- for a like: Polls:Vote queues it on this computer (GuildKey:Data().bulletin.pending, every character of the account);
-- every TICK seconds the queue goes by WHISPER (k = "v") to the notary of Notary:Choose, among the officers whose HELLO
-- carries the summary of M14 only; the notary checks it (POLL-03), answers (k = "r") and publishes the ballot on GUILD
-- with the others after a random pause (the store's `publishDelay`). A vote is never changed or withdrawn.
-- What is shown (POLL-06): the number of voters always; the totals per choice after `closes` with results = "end", at once
-- but only from LIVE_MIN ballots with "live". Nobody sees who voted or what: the voter's own choice is kept only here.
--
--   Polls.ValidPoll(rec), Polls.ValidBallot(rec, store), Polls.Transition(held, rec), Polls.Expired(rec, t)
--   Polls:List(opts)    opts = { closed, search, t }: rows (see `row`); Polls:Get(id), Polls:OpenCount(), Polls:ToVote()
--   Polls:Create({ q, options, hours?, results? }), Polls:Extend(id, hours), Polls:Cancel(id)
--   Polls:Vote(id, option)  true, or false and why; Polls:Notarize(voterGUID, id, option) the notary's check
-- Local data, never sent (GuildKey:Data().bulletin): voted = { [id] = { o?, at } }, pending = { [id] = { o, n, at } },
-- dropped = { [id] = reason }, heard (the last time another officer with M14 was heard).
-- Switch: Core/Features.lua "bulletin" (store defs `feature = "bulletin"`). Bus: POLLS_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Polls = {}
ns.Polls, ns.modules = Polls, ns.modules or {}
ns.modules.Polls = Polls

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, random, max = math.floor, math.random, math.max
local sort, concat = table.sort, table.concat
local DAY, HOUR = 86400, 3600

Polls.SET, Polls.BALLOTS = "polls", "ballots"
Polls.WRITERS = "officers"        -- who opens polls (SPEC-10 Q59), the one place
Polls.AUTO = true                 -- the offline tests switch the delivery ticker off (Tests/lib/harness.lua)
Polls.Q_MAX = 120                 -- bytes of the question
Polls.OPTION_MAX = 40             -- bytes of a choice
Polls.MIN_OPTIONS, Polls.MAX_OPTIONS = 2, 6
Polls.DAYS = 3                    -- the closing by default
Polls.MIN_HOURS = 1
Polls.MAX_DAYS = 14
Polls.MAX_OPEN = 5                -- open polls of the guild
Polls.LIVE_MIN = 5                -- live totals only from this many ballots (POLL-06)
Polls.KEEP_DAYS = 30              -- a poll and its ballots after the closing (or the cancellation)
Polls.POLL_BYTES, Polls.BALLOT_BYTES = 768, 256
Polls.A_HEX, Polls.P_HEX, Polls.T_HEX = 16, 32, 16
Polls.TICK = 15                   -- seconds between two delivery passes while votes wait
Polls.WAIT_RECEIPT = 45           -- the same waits as the likes (Data/Likes.lua)
Polls.RETRY_SILENT = 300
Polls.RETRY_SOON = 60
Polls.SAME_NOTARY = 2             -- a notary that did not answer is asked this many times before the next one: the vote
                                  -- may have arrived and the receipt been lost, and another notary would not see that
                                  -- ballot before its publication (the pause) to call it a dup
Polls.BALLOT_TTL = 40             -- a BALLOT that could not leave in time is dropped (the queue stays)
Polls.RATE = { 20, 60 }           -- a notary answers at most 20 votes per sender per minute
Polls.WAIT = 600                  -- seconds a ballot that came before its poll is kept aside (POLL-04)
Polls.WAIT_MAX = 200
Polls.NOTARY_DAYS = 7             -- "only you can count them" when no other officer with M14 was heard in this time
Polls.DELAY = 1                   -- seconds the changes are collected before the notices go out
Polls.RESULTS = { ok = true, dup = true, closed = true, option = true, conflict = true, unknown = true, nosalt = true,
	rate = true }

local POLL_FIELDS = { id = true, author = true, rev = true, time = true, q = true, o = true, closes = true, results = true,
	created = true, state = true }
local BALLOT_FIELDS = { id = true, author = true, rev = true, time = true, poll = true, o = true, p = true, t = true }
local STATES = { open = true, cancelled = true }
local SHOWS = { ["end"] = true, live = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function hex(s, n) return type(s) == "string" and #s == n and s:find("^[0-9a-f]+$") ~= nil end
local function isGUID(v) return type(v) == "string" and #v <= 40 and v:find("^Player%-%d+%-%x+$") ~= nil end

function Polls.Enabled() return ns.Features ~= nil and ns.Features.On("bulletin") end

function Polls.CanWrite()
	if not (Polls.Enabled() and inGuild()) then return false end
	if Polls.WRITERS == "officers" then return officer() end
	return false
end

local state
local function resetState()
	if state and state.ticker then state.ticker:Cancel() end
	state = {
		inflight = {},    -- poll id -> { name, at, nonce }
		tried = {},       -- poll id -> { [officer name] = time until which it is skipped }
		answered = {},    -- sender name -> { start, count } (the notary's rate)
		ticker = nil,
		stats = { votes = 0, sent = 0, receipts = 0, results = {}, heard = 0, notarized = 0, refused = 0, ignored = 0,
			dropped = 0 },
	}
	Polls.state = state
end
resetState()
Polls.waiting = {}                -- { { rec, sender, dist, at } }: ballots that came before their poll

---------------------------------------------------------------------------------------------------------------------
-- Texts and ids
---------------------------------------------------------------------------------------------------------------------
-- A question or a choice: one line, no control characters and no "|" (SPEC-15 §4.4), trimmed.
function Polls.Clean(value)
	if type(value) ~= "string" then return "" end
	value = value:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return value
end

local function validLine(v, limit)
	return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]")
end

-- The number of a poll id ("Q:<n>"), or nil.
function Polls.Number(id)
	local n = type(id) == "string" and #id <= 14 and id:match("^Q:([1-9]%d*)$")
	return n and tonumber(n) or nil
end

function Polls.PollId(n) return "Q:" .. tostring(n) end

-- The poll number and the account pseudonym of a ballot id ("B:<n>:<a>"), or nil.
function Polls.ParseBallot(id)
	if type(id) ~= "string" or #id > 40 then return nil end
	local n, a = id:match("^B:([1-9]%d*):([0-9a-f]+)$")
	if not n or #n > 11 or #a ~= Polls.A_HEX then return nil end
	return tonumber(n), a
end

function Polls.BallotId(pollId, a) return "B:" .. tostring(Polls.Number(pollId)) .. ":" .. a end

-- The three pseudonyms of a ballot (SPEC-18 §5.3), under one salt (raw bytes).
local function pseudo(salt, pollId, what, value, n)
	local h = ns.Hash.HMACHex(salt, "poll:" .. pollId .. ":" .. what .. ":" .. value)
	return h and h:sub(1, n) or nil
end
function Polls.AccountPseudonym(salt, pollId, key) return pseudo(salt, pollId, "acct", key, Polls.A_HEX) end
function Polls.TokenPseudonym(salt, pollId, token) return pseudo(salt, pollId, "tok", token, Polls.P_HEX) end
function Polls.CharPseudonym(salt, pollId, guid) return pseudo(salt, pollId, "char", guid, Polls.T_HEX) end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (POLL-01, POLL-02, POLL-04)
---------------------------------------------------------------------------------------------------------------------
local function onlyFields(rec, fields)
	for k in pairs(rec) do if not fields[k] then return false end end
	return true
end

local function validOptions(list)
	if type(list) ~= "table" then return false end
	local n, seen = 0, {}
	for k in pairs(list) do
		if type(k) ~= "number" then return false end
		n = n + 1
	end
	if n < Polls.MIN_OPTIONS or n > Polls.MAX_OPTIONS then return false end
	for i = 1, n do
		local v = list[i]
		if not validLine(v, Polls.OPTION_MAX) or seen[v] then return false end
		seen[v] = true
	end
	return true
end

ns.Store.Define("polls", {   -- the officers' polls (M14.4, SPEC-18 §5.1): "Q:<n>", one per poll
	feature = "bulletin",
	maxBytes = 768,
	authority = function() return true end,    -- written and passed on only by officers (NET-12, POLL-01)
	authorAny = true,                          -- a poll stays valid after its officer was demoted
	owner = function(rec) return Polls.ValidPoll(rec) end,
	transition = function(held, rec) return Polls.Transition(held, rec) end,   -- "locked"
	expires = function(rec, t) return Polls.Expired(rec, t) end,   -- 30 days after
})

function Polls.ValidPoll(rec)
	if type(rec) ~= "table" or not onlyFields(rec, POLL_FIELDS) then return false end
	local n = Polls.Number(rec.id)
	if not n or rec.created ~= n or rec.del ~= nil then return false end
	if not (validLine(rec.q, Polls.Q_MAX) and validOptions(rec.o) and STATES[rec.state] and SHOWS[rec.results]) then
		return false
	end
	local created, closes = rec.created, rec.closes
	if not (int(created, 1, 4102444800) and int(closes, created + Polls.MIN_HOURS * HOUR, created + Polls.MAX_DAYS * DAY)) then
		return false
	end
	-- two polls opened in the same second take the next free one: `created` may be a few seconds ahead of the write
	if type(rec.time) ~= "number" or rec.time < created - 60 then return false end
	return ns.Config.EstimateSize(rec) <= Polls.POLL_BYTES
end

local function sameOptions(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

function Polls.Transition(held, rec)
	if type(held) ~= "table" or store().Compare(rec, held) <= 0 then return true end   -- the store keeps the one it holds
	if held.rev == 1 and rec.rev == 1 then return true end   -- two polls made in the same second: the newer one wins
	if rec.q ~= held.q or rec.results ~= held.results or rec.created ~= held.created then return false, "locked" end
	if type(rec.o) ~= "table" or type(held.o) ~= "table" or not sameOptions(rec.o, held.o) then return false, "locked" end
	if held.state == "cancelled" and rec.state ~= "cancelled" then return false, "locked" end
	if rec.rev > held.rev then
		if type(rec.closes) ~= "number" or type(held.closes) ~= "number" or rec.closes < held.closes then return false, "locked" end
		-- the closing moves only while the poll is open: the write is older than the closing it moves
		if rec.closes ~= held.closes and rec.time >= held.closes then return false, "locked" end
	end
	return true
end

-- The poll of a ballot that `s` holds, or nil.
local function pollOf(rec, s)
	local poll = type(rec) == "table" and type(rec.poll) == "string" and (s or store()):Get(Polls.SET, rec.poll) or nil
	if poll and not poll.del and Polls.ValidPoll(poll) then return poll end
	return nil
end

ns.Store.Define("ballots", {   -- the ballots of the polls (M14.4, SPEC-18 §5.3): "B:<n>:<a>", written by the notary
	feature = "bulletin",                      -- with a pseudonym per poll, never a name or a GUID
	maxBytes = 256,
	authority = function() return true end,    -- written and passed on only by officers (NET-12, POLL-02)
	authorAny = true,                          -- a ballot stays valid after its notary was demoted
	owner = function(rec, s) return Polls.ValidBallot(rec, s) end,
	transition = function(held, rec) return Polls.BallotTransition(held, rec) end,   -- "immutable"
	wait = function(rec, ctx) Polls.Wait(rec, ctx) end,   -- POLL-04
	quietWait = true,                          -- a ballot before its poll is an honest client's
	stamp = function(rec, s) return Polls.Stamp(rec, s) or nil end,   -- the poll's time
	publishDelay = { 60, 300 },                -- the notary publishes them collected, after a random pause
	expires = function(rec, t) return Polls.Expired(rec, t) end,   -- with the poll
})

function Polls.ValidBallot(rec, s)
	if type(rec) ~= "table" or rec.rev ~= 1 or rec.del ~= nil or not onlyFields(rec, BALLOT_FIELDS) then return false end
	local n, a = Polls.ParseBallot(rec.id)
	if not n or rec.poll ~= Polls.PollId(n) then return false end
	if not (hex(a, Polls.A_HEX) and hex(rec.p, Polls.P_HEX) and hex(rec.t, Polls.T_HEX)) then return false end
	if not int(rec.o, 1, Polls.MAX_OPTIONS) then return false end
	if ns.Config.EstimateSize(rec) > Polls.BALLOT_BYTES then return false end
	local poll = pollOf(rec, s)
	if not poll then return false, "wait" end
	if rec.o > #poll.o or rec.time ~= poll.created then return false end
	return true
end

-- POLL-02: a ballot held is never replaced, except by the same one of a notary with a higher GUID (Store.Compare).
function Polls.BallotTransition(held, rec)
	if type(held) ~= "table" or held.author ~= rec.author then return true end
	if held.o ~= rec.o or held.p ~= rec.p or held.t ~= rec.t or held.time ~= rec.time then return false, "immutable" end
	return true
end

-- The time a ballot is written with: the creation of its poll (SPEC-18 §5.3).
function Polls.Stamp(rec, s)
	local poll = pollOf(rec, s)
	return poll and poll.created or nil
end

-- The end of a poll: its closing, or the last write of a cancelled one.
local function endOf(poll)
	if poll.state == "cancelled" then return math.min(poll.time or poll.closes, poll.closes) end
	return poll.closes
end

function Polls.Expired(rec, t)
	if type(rec) ~= "table" then return true end
	local limit = t - Polls.KEEP_DAYS * DAY
	if Polls.Number(rec.id) then
		return type(rec.closes) ~= "number" or endOf(rec) < limit
	end
	local poll = pollOf(rec)
	if not poll then return true end   -- a ballot is taken only after its poll: alone, its poll went
	return endOf(poll) < limit
end

-- POLL-04: a ballot before its poll is kept aside WAIT seconds, WAIT_MAX at most.
function Polls.Wait(rec, ctx)
	local list = Polls.waiting
	for i = #list, 1, -1 do
		if list[i].rec.id == rec.id and list[i].rec.author == rec.author then table.remove(list, i) end
	end
	list[#list + 1] = { rec = store().Copy(rec), sender = ctx and ctx.sender, dist = ctx and ctx.dist, at = compat().Now() }
	while #list > Polls.WAIT_MAX do table.remove(list, 1) end
end

-- The ballots that waited for the poll `pollId` are tried again. Returns how many were taken.
function Polls.Retry(pollId)
	local list, keep, taken = Polls.waiting, {}, 0
	local t = compat().Now()
	local again = {}
	for _, w in ipairs(list) do
		if t - w.at > Polls.WAIT then
			-- too old: dropped
		elseif w.rec.poll == pollId then
			again[#again + 1] = w
		else
			keep[#keep + 1] = w
		end
	end
	Polls.waiting = keep
	for _, w in ipairs(again) do
		if store():Accept(Polls.BALLOTS, w.rec, { sender = w.sender, dist = w.dist }) == true then taken = taken + 1 end
	end
	return taken
end

---------------------------------------------------------------------------------------------------------------------
-- Local data (never sent)
---------------------------------------------------------------------------------------------------------------------
function Polls.Book()
	local data = Polls.Enabled() and inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.bulletin) ~= "table" then data.bulletin = {} end
	local b = data.bulletin
	if type(b.voted) ~= "table" then b.voted = {} end
	if type(b.pending) ~= "table" then b.pending = {} end
	if type(b.dropped) ~= "table" then b.dropped = {} end
	return b
end

---------------------------------------------------------------------------------------------------------------------
-- Totals (POLL-05) and the rows the views show (POLL-06)
---------------------------------------------------------------------------------------------------------------------
-- The number of voters and the ballots per choice of the poll `id`: n, { [o] = count }.
function Polls:Totals(id, yield)
	local poll = store() and store():Get(Polls.SET, id)
	local counts, n = {}, 0
	if not (poll and Polls.ValidPoll(poll)) then return 0, counts end
	for i = 1, #poll.o do counts[i] = 0 end
	local ballots = {}   -- taken in one go: a read in slices (`yield`, #686) must not walk the live table
	for _, rec in pairs(store():Records(Polls.BALLOTS)) do
		if type(rec) == "table" and rec.poll == id then ballots[#ballots + 1] = rec end
	end
	for _, rec in ipairs(ballots) do
		if yield then yield() end
		if int(rec.o, 1, #poll.o) and Polls.ValidBallot(rec) then
			counts[rec.o] = counts[rec.o] + 1
			n = n + 1
		end
	end
	return n, counts
end

local function authorName(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e.short or e.name end
	return "?"
end

local function row(poll, t, book, yield)
	if poll.del or not Polls.ValidPoll(poll) then return nil end
	local status = poll.state == "cancelled" and "cancelled" or (t >= poll.closes and "closed" or "open")
	local voters, counts = Polls:Totals(poll.id, yield)
	local shown, why = false, nil
	if status == "closed" then
		shown = true
	elseif status == "open" then
		if poll.results ~= "live" then why = "end"
		elseif voters < Polls.LIVE_MIN then why = "few"
		else shown = true end
	end
	local v = book and book.voted[poll.id]
	local p = book and book.pending[poll.id]
	local you
	if v then you = "voted"
	elseif p then you = "pending"
	elseif status == "open" then you = "none" end
	local leading
	if shown then
		local best = 0
		for i, c in ipairs(counts) do if c > best then best, leading = c, i elseif c == best then leading = nil end end
	end
	local canWrite = Polls.CanWrite()
	return {
		id = poll.id, rec = poll, q = poll.q, options = poll.o, created = poll.created, closes = poll.closes,
		results = poll.results, status = status, voters = voters, counts = shown and counts or nil, shown = shown, why = why,
		leading = leading, you = you, mine = v and v.o or (p and p.o) or nil, other = v ~= nil and v.o == nil,
		dropped = book and book.dropped[poll.id] or nil, author = poll.author, name = authorName(poll.author),
		canVote = status == "open" and not v and not p and not demo(),
		canExtend = canWrite and status == "open" and poll.closes < poll.created + Polls.MAX_DAYS * DAY,
		canCancel = canWrite and status == "open",
	}
end

local function rows(t, yield)
	local out = {}
	if not (Polls.Enabled() and inGuild()) then return out end
	t = t or now()
	local book = Polls.Book()
	local polls = {}
	for _, rec in pairs(store():Records(Polls.SET)) do polls[#polls + 1] = rec end
	for _, rec in ipairs(polls) do
		if yield then yield() end
		local r = type(rec) == "table" and not Polls.Expired(rec, t) and row(rec, t, book, yield)
		if r then out[#out + 1] = r end
	end
	return out
end

-- The open polls (soonest closing first), or with `closed` those closed or cancelled in the last KEEP_DAYS (newest first).
function Polls:List(opts)
	opts = opts or {}
	local needle = type(opts.search) == "string" and opts.search ~= "" and Fold(opts.search) or nil
	local out = {}
	for _, r in ipairs(rows(opts.t)) do
		if (r.status == "open") ~= (opts.closed == true) then
			local hit = not needle or Fold(r.q):find(needle, 1, true)
			if not hit then
				for _, o in ipairs(r.options) do if Fold(o):find(needle, 1, true) then hit = true break end end
			end
			if hit then out[#out + 1] = r end
		end
	end
	sort(out, function(a, b)
		if opts.closed then
			if a.closes ~= b.closes then return a.closes > b.closes end
		elseif a.closes ~= b.closes then
			return a.closes < b.closes
		end
		return a.id < b.id
	end)
	return out
end

function Polls:Get(id)
	if not (Polls.Enabled() and inGuild() and id) then return nil end
	local rec = store():Get(Polls.SET, id)
	if not rec or Polls.Expired(rec, now()) then return nil end
	return row(rec, now(), Polls.Book())
end

function Polls:OpenCount()
	local n = 0
	for _, r in ipairs(rows()) do if r.status == "open" then n = n + 1 end end
	return n
end

-- The open polls this account has not voted (the badge of the page, the rows of the Action Center).
function Polls:ToVote()
	local n = 0
	for _, r in ipairs(rows()) do if r.status == "open" and r.you == "none" then n = n + 1 end end
	return n
end

-- true when an officer with M14, other than this character, was heard in the last NOTARY_DAYS (SPEC-18 §5.6).
function Polls:OtherNotaryHeard()
	local b = Polls.Book()
	return b ~= nil and type(b.heard) == "number" and now() - b.heard <= Polls.NOTARY_DAYS * DAY
end

---------------------------------------------------------------------------------------------------------------------
-- Officers: open, extend, cancel (POLL-01)
---------------------------------------------------------------------------------------------------------------------
local function ready()
	if not Polls.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if not Polls.CanWrite() then return false, "authority" end
	return true
end

-- A new poll. spec = { q, options = { ... }, hours (closing, default DAYS days), results = "end" | "live" }. Returns the
-- record, or nil and why: "off", "guild", "authority", "question", "options", "option", "same", "hours", "results",
-- "limit" (MAX_OPEN open), or a reason of Store:Put.
function Polls:Create(spec)
	local ok, why = ready()
	if not ok then return nil, why end
	spec = type(spec) == "table" and spec or {}
	local q = Polls.Clean(spec.q)
	if q == "" or #q > Polls.Q_MAX then return nil, "question" end
	local options, seen = {}, {}
	for _, v in ipairs(type(spec.options) == "table" and spec.options or {}) do
		local o = Polls.Clean(v)
		if o ~= "" then
			if #o > Polls.OPTION_MAX then return nil, "option" end
			if seen[o:lower()] then return nil, "same" end
			seen[o:lower()] = true
			options[#options + 1] = o
		end
	end
	if #options < Polls.MIN_OPTIONS or #options > Polls.MAX_OPTIONS then return nil, "options" end
	local hours = spec.hours == nil and Polls.DAYS * 24 or tonumber(spec.hours)
	if not int(hours, Polls.MIN_HOURS, Polls.MAX_DAYS * 24) then return nil, "hours" end
	local results = spec.results == nil and "end" or spec.results
	if not SHOWS[results] then return nil, "results" end
	if self:OpenCount() >= Polls.MAX_OPEN then return nil, "limit" end
	local t = floor(now())
	while store():Get(Polls.SET, Polls.PollId(t)) do t = t + 1 end
	return store():Put(Polls.SET, Polls.PollId(t), { q = q, o = options, closes = t + hours * HOUR, results = results,
		created = t, state = "open" })
end

local function editable(id)
	local ok, why = ready()
	if not ok then return nil, why end
	local r = Polls:Get(id)
	if not r then return nil, "missing" end
	if r.status ~= "open" then return nil, "state" end
	return r
end

local function rewrite(id, change)
	local fields = store().Copy(store():Get(Polls.SET, id))
	fields.id, fields.author, fields.rev, fields.time = nil, nil, nil, nil
	for k, v in pairs(change) do fields[k] = v end
	return store():Put(Polls.SET, id, fields)
end

-- Moves the closing `hours` later, at most MAX_DAYS after the creation. Why also: "missing", "state", "hours".
function Polls:Extend(id, hours)
	local r, why = editable(id)
	if not r then return nil, why end
	hours = tonumber(hours)
	if not int(hours, 1, Polls.MAX_DAYS * 24) then return nil, "hours" end
	local closes = r.closes + hours * HOUR
	if closes > r.created + Polls.MAX_DAYS * DAY then return nil, "hours" end
	return rewrite(id, { closes = closes })
end

function Polls:Cancel(id)
	local r, why = editable(id)
	if not r then return nil, why end
	return rewrite(id, { state = "cancelled" })
end

---------------------------------------------------------------------------------------------------------------------
-- The notary (POLL-03), through the code of the likes
---------------------------------------------------------------------------------------------------------------------
-- Checks and records the vote of `voter` (GUID) for the choice `option` of the poll `id`. Returns the result code and the
-- ballot (for "ok"). Only an officer holding a salt notarizes.
function Polls:Notarize(voter, id, option)
	local N, Lk, S = ns.Notary, ns.Likes, store()
	if not (N and N:CanNotarize() and Lk) then return "nosalt" end
	if not isGUID(voter) or not (S:MemberByGUID(voter) or voter == me()) then return "unknown" end
	local token = S:TokenOf(voter)
	if not token then return "unknown" end
	local poll = S:Get(Polls.SET, id)
	if not (poll and not poll.del and Polls.ValidPoll(poll)) then return "unknown" end
	-- the closing is the notary's to judge, with its own clock (POLL-03)
	if poll.state ~= "open" or now() >= poll.closes then return "closed" end
	if not int(option, 1, #poll.o) then return "option" end
	local chars = Lk:AccountChars(voter)
	if Lk:TokenConflict(token, chars) then return "conflict" end
	local key = ns.Accounts and ns.Accounts:AccountKey(voter) or voter
	-- every pseudonym the voter could have had, under every salt of the ring: the account, each token, each character
	local accts, toks, tags = {}, {}, {}
	local tokens = Lk.TokensOf(chars)
	for _, s in ipairs(N:Salts()) do
		accts[Polls.AccountPseudonym(s.raw, id, key)] = true
		for _, g in ipairs(chars) do accts[Polls.AccountPseudonym(s.raw, id, g)] = true end
		for _, tok in ipairs(tokens) do toks[Polls.TokenPseudonym(s.raw, id, tok)] = true end
		for _, g in ipairs(chars) do tags[Polls.CharPseudonym(s.raw, id, g)] = true end
	end
	for bid, rec in pairs(S:Records(Polls.BALLOTS)) do
		if type(rec) == "table" and rec.poll == id then
			local _, a = Polls.ParseBallot(bid)
			if (a and accts[a]) or toks[rec.p] or tags[rec.t] then return "dup" end
		end
	end
	local salt = N:Current()
	local a = Polls.AccountPseudonym(salt, id, key)
	local rec, why = S:Put(Polls.BALLOTS, Polls.BallotId(id, a), { poll = id, o = option,
		p = Polls.TokenPseudonym(salt, id, token), t = Polls.CharPseudonym(salt, id, voter) })
	if not rec then return why == "owner" and "dup" or "nosalt" end
	state.stats.notarized = state.stats.notarized + 1
	return "ok", rec
end

local function withinRate(sender)
	local t = now()
	local w = state.answered[sender]
	if not w or t - w.start >= Polls.RATE[2] then
		w = { start = t, count = 0 }
		state.answered[sender] = w
	end
	w.count = w.count + 1
	return w.count <= Polls.RATE[1]
end

local function onVote(msg, sender)
	state.stats.heard = state.stats.heard + 1
	if not officer() then state.stats.ignored = state.stats.ignored + 1 return end
	local member = store():Member(sender)
	if not (member and isGUID(member.guid)) then state.stats.ignored = state.stats.ignored + 1 return end
	local result
	if not withinRate(sender) then result = "rate"
	else result = Polls:Notarize(member.guid, msg.p, tonumber(msg.o)) end
	if result ~= "ok" then state.stats.refused = state.stats.refused + 1 end
	if ns.Transport then
		ns.Transport:Send("WHISPER", { t = "BALLOT", k = "r", p = msg.p, n = type(msg.n) == "string" and msg.n:sub(1, 16) or nil,
			r = result }, { target = sender, ttl = Polls.BALLOT_TTL })
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The voter: queue, delivery, receipts (SPEC-18 §5.2)
---------------------------------------------------------------------------------------------------------------------
local function nonce() return ("%08x"):format(floor(random() * 4294967295)) end

local function startTicker()
	if state.ticker or not Polls.AUTO then return end
	state.ticker = compat().NewTicker(Polls.TICK, function() Polls:Flush() end)
end

-- Gives this account's vote for the choice `option` (1..) of the poll `id`. Returns true (queued, and sent when a notary
-- is online), or false and why: "off", "guild", "demo", "missing", "closed", "option", "voted", "pending".
function Polls:Vote(id, option)
	if not Polls.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	local r = self:Get(id)
	if not r then return false, "missing" end
	if r.status ~= "open" then return false, "closed" end
	if r.you == "voted" then return false, "voted" end
	if r.you == "pending" then return false, "pending" end
	if not int(option, 1, #r.options) then return false, "option" end
	local book = Polls.Book()
	book.pending[id] = { o = option, n = nonce(), at = now() }
	book.dropped[id] = nil
	state.stats.votes = state.stats.votes + 1
	emit("POLLS_CHANGED", id)
	self:Flush()
	startTicker()
	return true
end

local function settle(id, result)
	local book = Polls.Book()
	if not book then return end
	local p = book.pending[id]
	if result == "ok" or result == "dup" then
		-- "dup": another character of the account voted from another computer; its choice is not known here
		book.voted[id] = { o = result == "ok" and p and p.o or nil, at = now() }
		book.pending[id] = nil
	elseif result == "closed" or result == "option" or result == "conflict" then
		book.pending[id] = nil
		book.dropped[id] = result
	end
	if not book.pending[id] then state.inflight[id], state.tried[id] = nil, nil end
	local r = state.stats.results
	r[result] = (r[result] or 0) + 1
	emit("POLLS_CHANGED", id)
end

-- Only the officers whose client speaks M14 count a vote (a v0.13 notary would refuse the BALLOT as unknown).
local function speaksBulletin(peer) return peer.bulletin == true end

-- Delivers the waiting votes: each to one notary, the next officer when one did not answer in time. A vote still queued
-- when its poll closed is dropped. Returns the number of votes handed to a notary (or notarized here).
function Polls:Flush()
	local book = Polls.Book()
	if not book or not next(book.pending) then
		if state.ticker then state.ticker:Cancel() state.ticker = nil end
		return 0
	end
	local mine, t, n = me(), now(), 0
	local ids = {}
	for id in pairs(book.pending) do ids[#ids + 1] = id end
	sort(ids)
	for _, id in ipairs(ids) do
		local q = book.pending[id]
		local poll = store():Get(Polls.SET, id)
		if poll and Polls.ValidPoll(poll) and (poll.state ~= "open" or t >= poll.closes) then
			state.stats.dropped = state.stats.dropped + 1
			settle(id, "closed")
		else
			local fly = state.inflight[id]
			local again
			if fly and t - fly.at >= Polls.WAIT_RECEIPT then
				if fly.tries < Polls.SAME_NOTARY then
					again = fly   -- the same notary once more first
				else
					state.tried[id] = state.tried[id] or {}
					state.tried[id][fly.name] = t + Polls.RETRY_SILENT
				end
				state.inflight[id], fly = nil, nil
			end
			if not fly and not demo() then
				local exclude = {}
				for name, untilT in pairs(state.tried[id] or {}) do
					if t < untilT then exclude[name] = true end
				end
				local notary = ns.Notary and ns.Notary:Choose(mine, exclude, speaksBulletin)
				local peer = again and ns.Sync and ns.Sync:Peers()[again.name]
				if notary ~= "self" and peer and peer.officer and peer.bulletin then notary = again.name end
				if notary == "self" then
					n = n + 1
					settle(id, (self:Notarize(mine, id, q.o)))
				elseif notary then
					local item = ns.Transport and ns.Transport:Send("WHISPER", { t = "BALLOT", k = "v", p = id, o = q.o, n = q.n },
						{ target = notary, ttl = Polls.BALLOT_TTL, key = "BALLOT|" .. id })
					if item then
						state.inflight[id] = { name = notary, at = t, nonce = q.n,
							tries = again and again.name == notary and again.tries + 1 or 1 }
						state.stats.sent = state.stats.sent + 1
						n = n + 1
					end
				end
			end
		end
	end
	return n
end

local function onReceipt(msg, sender)
	local member = store():Member(sender)
	if not (member and member.officer) then state.stats.ignored = state.stats.ignored + 1 return end
	local id, result = msg.p, msg.r
	local book = Polls.Book()
	local q = book and type(id) == "string" and book.pending[id]
	if not (q and Polls.RESULTS[result] and msg.n == q.n) then state.stats.ignored = state.stats.ignored + 1 return end
	state.stats.receipts = state.stats.receipts + 1
	if result == "ok" or result == "dup" or result == "closed" or result == "option" or result == "conflict" then
		settle(id, result)
	else
		state.tried[id] = state.tried[id] or {}
		state.tried[id][sender] = now() + Polls.RETRY_SOON
		state.inflight[id] = nil
		local r = state.stats.results
		r[result] = (r[result] or 0) + 1
	end
end

function Polls:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" or msg.t ~= "BALLOT" or dist ~= "WHISPER" then return end
	if not (Polls.Enabled() and inGuild()) or type(msg.p) ~= "string" then state.stats.ignored = state.stats.ignored + 1 return end
	if msg.k == "v" then onVote(msg, sender)
	elseif msg.k == "r" then onReceipt(msg, sender)
	else state.stats.ignored = state.stats.ignored + 1 end
end

-- An officer with M14 other than this character spoke (its HELLO carries `bt`): it can count votes too (SPEC-18 §5.6).
function Polls:Heard(msg, sender)
	if not (Polls.Enabled() and inGuild()) then return end
	if not (msg.bt ~= nil or msg.btb ~= nil) then return end
	if ns.Transport and ns.Transport.IsSelf and ns.Transport.IsSelf(sender) then return end
	local member = store():Member(sender)
	if not (member and member.officer and member.guid ~= me()) then return end
	local b = Polls.Book()
	if b then b.heard = now() end
end

---------------------------------------------------------------------------------------------------------------------
-- The Action Center and the notices (SPEC-18 §5.5)
---------------------------------------------------------------------------------------------------------------------
local function L() return ns.L end

-- "in 2 days", "in 5 hours", "in 12 minutes", "in a minute": how long until `seconds` from now.
function Polls.LeftText(seconds)
	seconds = max(0, tonumber(seconds) or 0)
	if seconds >= 2 * DAY then return L()["POLL_IN_DAYS"]:format(floor(seconds / DAY)) end
	if seconds >= 2 * HOUR then return L()["POLL_IN_HOURS"]:format(floor(seconds / HOUR)) end
	if seconds >= 120 then return L()["POLL_IN_MINUTES"]:format(floor(seconds / 60)) end
	return L()["POLL_IN_MINUTE"]
end

function Polls:ActionRows(yield)
	local out = {}
	for _, r in ipairs(rows(nil, yield)) do
		if r.status == "open" and r.you == "none" then
			out[#out + 1] = { key = r.id, urgency = 1, time = r.created, title = L()["POLL_ACT_VOTE"]:format(r.q),
				detail = L()["POLL_ACT_CLOSES"]:format(Polls.LeftText(r.closes - now())),
				quick = ns.Pages.Ask("quick.poll", r.id),
				open = function() ns.Pages.Ask("polls", r.id) end }
		end
	end
	return out
end

local function centre()
	local N = ns.Notify
	return N and N.Enabled() and N or nil
end

-- Tells about new polls and about the results of the polls this account voted, once each. The first time, everything
-- already there counts as told. Returns how many.
function Polls:Notices()
	if not (Polls.Enabled() and inGuild()) then return 0 end
	local b = Polls.Book()
	if not b then return 0 end
	local N = centre()
	local told
	if N then told = N:Seen("polls")
	else
		if type(b.pollsTold) ~= "table" then b.pollsTold = {} end
		told = b.pollsTold
	end
	if not told then return 0 end
	local list = rows()
	sort(list, function(x, y) return x.created < y.created end)
	local first = not told.init
	told.init = true
	local posted = 0
	local function tell(key, kind, text, args)
		if told[key] then return end
		told[key] = true
		if first then return end
		posted = posted + 1
		if N then
			N:Post("polls", kind, { key = key, text = text, args = args, view = "polls" })
		elseif ns.addon then
			local esc = ns.Contacts and ns.Contacts.Escape or tostring
			ns.addon:Print(L()[text]:format(esc(args[1])))
		end
	end
	local mine = me()
	for _, r in ipairs(list) do
		if r.status == "open" and not (mine and store():SameAccount(mine, r.author)) then
			tell("new:" .. r.id, "new", "POLL_NOTE_NEW", { r.q })
		end
		if r.status == "closed" and b.voted[r.id] then
			tell("results:" .. r.id, "results", "POLL_NOTE_RESULTS", { r.q })
		end
	end
	return posted
end

if ns.Notify then
	ns.Notify:Register("polls", { label = "ACT_PROVIDER_POLLS", order = 26, feature = "bulletin",
		check = function() Polls:Notices() end,
		open = function() ns.Pages.Ask("polls") end,
		kinds = {
			{ id = "new", level = "normal", off = "SET_NOTICE_POLLS_NEW", group = "POLL_NOTICE_NEW_MANY" },
			{ id = "results", level = "normal", off = "SET_NOTICE_POLLS_RESULTS", group = "POLL_NOTICE_RESULTS_MANY" },
		} })
end

if ns.Actions then
	ns.Actions:Register("polls", { label = "ACT_PROVIDER_POLLS", order = 26, feature = "bulletin",
		events = { "POLLS_CHANGED" }, items = function(_, yield) return Polls:ActionRows(yield) end })
end

---------------------------------------------------------------------------------------------------------------------
-- Debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- Counts only (SPEC-09 §6): never names, GUIDs, choices or pseudonyms.
function Polls:DebugLines()
	local s = state.stats
	local polls, ballots = store():Count(Polls.SET), store():Count(Polls.BALLOTS)
	local book = Polls.Book()
	local queued = 0
	for _ in pairs(book and book.pending or {}) do queued = queued + 1 end
	local notaries = 0
	for _, p in pairs(ns.Sync and ns.Sync:Peers() or {}) do if p.officer and p.bulletin then notaries = notaries + 1 end end
	local function reasons(set)
		local out = {}
		for why, n in pairs(store().stats.bySet[set] or {}) do out[#out + 1] = why .. " " .. n end
		sort(out)
		return #out > 0 and concat(out, ", ") or "none"
	end
	local results = {}
	for r, n in pairs(s.results) do results[#results + 1] = r .. " " .. n end
	sort(results)
	return {
		("Polls: %d poll(s), %d ballot(s), %d waiting for their poll; refused: polls %s; ballots %s"):format(polls, ballots,
			#Polls.waiting, reasons(Polls.SET), reasons(Polls.BALLOTS)),
		("  votes: %d given, %d queued, %d sent, %d receipt(s) (%s), %d dropped at closing; notaries with M14 heard %d"):format(
			s.votes, queued, s.sent, s.receipts, #results > 0 and concat(results, ", ") or "none", s.dropped, notaries),
		("  as notary: heard %d, recorded %d, refused %d; ignored %d"):format(s.heard, s.notarized, s.refused, s.ignored),
	}
end

local pending, epoch = false, 0

function Polls:Changed()
	if pending or not Polls.Enabled() then return end
	pending = true
	local mine = epoch
	local function fire()
		if mine ~= epoch then return end
		pending = false
		Polls:Notices()
	end
	if not (compat() and compat().After(Polls.DELAY, fire)) then fire() end
end

function Polls:Start()
	if not Polls.AUTO then return false end
	local b = Polls.Book()
	if b and next(b.pending) then startTicker() end
	return true
end

function Polls:Reset()
	pending, epoch = false, epoch + 1
	Polls.waiting = {}
	resetState()
end

if ns.Codec then ns.Codec:RegisterType("BALLOT", { k = "string", p = "string" }) end

if ns.addon then
	ns.addon.Polls = Polls
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) ~= "table" then return end
			if msg.t == "BALLOT" then Polls:OnMessage(msg, sender, dist)
			elseif msg.t == "HELLO" or msg.t == "BHELLO" then Polls:Heard(msg, sender) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if not Polls.Enabled() then return end
			if set == Polls.SET then
				if id then Polls.Retry(id) end
				emit("POLLS_CHANGED", id)
				Polls:Changed()
			elseif set == Polls.BALLOTS then
				emit("POLLS_CHANGED", nil)
				Polls:Changed()
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Polls:Reset()
			if key then Polls:Start() Polls:Changed() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not Polls.Enabled() then return end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Polls", function() return Polls:DebugLines() end) end
			Polls:Start()
			Polls:Changed()
		end)
	end
end
