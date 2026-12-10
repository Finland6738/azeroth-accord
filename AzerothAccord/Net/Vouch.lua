-- Vouch: the vouched manifest rows and the holding area of sync v2 (SPEC-28 §4, SYN-11, SYN-12, SYN-15…SYN-19; M25.5).
-- Lua 5.1.
--
-- Who vouches (SYN-11, SYN-16). A manifest row `author, set, count, newest time, fingerprint` (Net/Manifest.lua) is
-- vouched only when the game-authenticated sender of the MANIFEST message that carries it is the voucher itself: the
-- author, a character of the author's account (the mutual listing of NET-10, Store:SameAccount) or an officer of this
-- client's roster. A row from anybody else is only a hint of who holds those records; it is never an authorisation.
-- Carrying never gives the power to vouch. A row keeps who vouched it, in which role and when.
--
-- No step back (SYN-17). Per author and set at most two rows are kept: the newest one vouched by the author's account
-- and the newest one vouched by an officer (the newest time first, then the record count). An older row never replaces
-- a newer one. The valid row is the newer of the two; at the same time the author's wins (SYN-18). An officer's row
-- lapses when its voucher is no longer an officer in the roster at the moment it is used (records already written with it
-- stay where they are). Two officers' rows that differ for the same time are a conflict: no carried record is accepted
-- for that row until the author's account vouches (it is asked when it is online), or a newer officer's row comes.
--
-- The holding area (SYN-12, SYN-19). A record of another author that comes from a member who is not its voucher (a
-- carrier) is never refused for that alone (Store:Check "carry"): it waits here, in memory only, never in the Store.
-- When a valid row exists, the row of that author in that set is computed as it would be after writing the waiting
-- records (the records held now, with those the set's own rules would replace: `compare`, `transition`, `immutable`):
-- when its count and fingerprint are the row's, the waiting records are written through Store:Receive with the
-- voucher standing in for the sender (every other rule of the set still applies, SYN-13). Waiting records are dropped
-- HOLD_TTL seconds after the first of their author and set arrived, and counted (SPEC-11 §6.3): `fingerprint` when a
-- valid row came and they never gave it, `timeout` when no valid row came. Neither is counted against the carriers, nor
-- towards their quarantine (#666): a mismatch does not prove a forgery, because the row as after the write is computed
-- from this client's own copy too, which may be behind or have a hole (a set it does not sync, overheard on GUILD), a
-- partial answer (REQ `h`), a record expired here or refused here by a set rule; and the vouched row itself may be an
-- officer's or an alt's stale copy. A forged or altered record is still never written; the holding area's caps
-- (HOLD_PER_SENDER, HOLD_MAX) and the flood limits of Net/Transport.lua bound what a forger costs. Waiting records that
-- would change nothing (older or the same) go quietly. A /reload empties the area.
--
-- Messages (SPEC-28 §6): MANIFEST { r = { { a, s, n, t, f }, ... } } carries rows; MANIFEST { q = { { a, s }, ... } }
-- asks for them. Asked by WHISPER: of the author's account when it is online, else of one officer heard recently. A
-- client answers only with the rows it vouches for (its own account's, or all when it is an officer), from its manifest.
-- A local change is announced on GUILD with the rows of this client's own records (SYN-30), once the manifest has them.
--
-- Kept (M25.5, second part): the vouched rows are saved with the manifest, in AzerothAccordSyncDB (per guild, never the
-- Store), with who vouched them, in which role and when (server time), at most ROWS_KEEP entries (the oldest go). SYN-16
-- is checked when a row is USED, not when it was stored: an officer's row from a past session counts only while one of
-- its vouchers is an officer in the roster now, so keeping them gives no authority back. It lets a carried record be
-- checked against what a voucher said earlier, when no voucher is online (SYN-15), and the provider choice of Net/Sync.lua
-- reads it (Vouch:KeyTime). /accord sync reset forgets them (SYN-64). The hints and the holding area stay in memory.
--
-- Not in this module: the officer tools, the short-lived sets and `admit` sets have no rows (Manifest.Covers) and stay on
-- today's model (SYN-14); the officers' restricted records ("bank!") are never carried.
local ADDON_NAME, ns = ...
ns = ns or {}
local Vouch = {}
ns.Vouch, ns.modules = Vouch, ns.modules or {}
ns.modules.Vouch = Vouch

local type, pairs, ipairs, tostring, tonumber, next, pcall = type, pairs, ipairs, tostring, tonumber, next, pcall
local floor, random, min = math.floor, math.random, math.min
local sort = table.sort

Vouch.HOLD_TTL = 600            -- seconds records wait for their row (SYN-19: proposed 10 minutes)
Vouch.HOLD_MAX = 2000           -- records waiting at most, all carriers together
Vouch.HOLD_PER_SENDER = 500     -- records of one carrier waiting at most (inside the budget of SPEC-11 §6.3)
Vouch.ROWS_MAX = 200            -- rows read from one MANIFEST
Vouch.ASK_MAX = 50              -- rows asked for in one question
Vouch.ASK_BATCH = 1             -- seconds the questions to one voucher are collected in one message
Vouch.ASK_EVERY = 60            -- seconds before the row of one author and set is asked for again
Vouch.ANSWER_RATE = { 10, 60 }  -- questions answered per sender in so many seconds
Vouch.ANNOUNCE_DELAY = { 3, 10 } -- seconds after a local change before its rows are announced
Vouch.ANNOUNCE_WAIT = 2         -- seconds between two looks while the rows cannot be announced yet
Vouch.ANNOUNCE_TRIES = 30       -- looks that close together, then one every ANNOUNCE_RETRY; never given up (#672)
Vouch.ANNOUNCE_RETRY = 30
Vouch.ANNOUNCE_AFTER_LOGIN = 300 -- seconds after login before the first announcement: rows are not urgent, the login burst is
                                 -- not made bigger (SPEC-02 §4, the cost of a login); Transport.RATE.MANIFEST_OWN spaces the next
Vouch.HINTS_MAX = 4             -- carriers remembered as hints per author and set
Vouch.RECHECK = 2               -- seconds before a check the manifest or the store interrupted runs again
Vouch.ROWS_KEEP = 4000          -- vouched rows kept per guild in AzerothAccordSyncDB (the oldest go first)

local HEX32 = "^[0-9a-f]+$"

local function compat() return ns.Compat end
local function store() return ns.Store end
local function manifest() return ns.Manifest end
local function now() return compat().Now() end
local function serverNow() return compat().ServerTime() end
local function between(r) return r[1] + (r[2] - r[1]) * random() end
local function lowerName(name) return type(name) == "string" and name:lower() or "?" end

local function newStats()
	return { rows = 0, hints = 0, older = 0, same = 0, conflicts = 0, lapsed = 0, ignored = 0,
		held = 0, checks = 0, mismatches = 0, released = 0, accepted = 0, unchanged = 0, full = 0,
		discarded = { fingerprint = 0, timeout = 0 }, asks = 0, questions = 0, answers = 0, announced = 0,
		answerLimited = 0, carried = 0 }
end

local state
local function resetState()
	if state and state.timer and state.timer.Cancel then state.timer:Cancel() end
	if state and state.announceTimer and state.announceTimer.Cancel then state.announceTimer:Cancel() end
	local stats = state and state.stats or newStats()
	state = {
		gen = (state and state.gen or 0) + 1,
		memRows = {},     -- the rows while no saved table is bound (no guild yet): see rowsTable
		index = nil,      -- the newest row time of each Sync group (KeyTime): see keyIndex
		hints = {},       -- the same key -> { [lower-case name] = { name, t, f, at } }: rows not vouched
		hold = {},        -- the same key -> { set, rowSet, author, since, recs = { [id] = { rec, sender } }, n, mismatch }
		holdN = 0, bySender = {},
		dirty = {}, dirtyList = {}, dirtyN = 0, dirtyAt = 1, scheduled = false,
		asked = {},       -- key -> when its row was asked for
		askBatch = {},    -- voucher name -> { q }: questions collected for one message (ASK_BATCH)
		answering = {},   -- lower-case sender -> { start, count }
		announce = {},    -- row set -> a mark: this client's own rows to announce (the mark tells a newer change apart)
		announceTimer = nil, announceTries = 0,
		deferred = false, -- the marks could not go out once: they are kept across a logout (OnLogout)
		timer = nil, timerAt = nil,   -- the expiry of the holding area
		stats = stats,
	}
	Vouch.state = state
end
resetState()

local function rowKey(rowSet, author) return rowSet .. "|" .. author end

-- The table of the vouched rows: "<row set>|<author>" -> { own = row, off = row, conflict = { t } }, saved with the
-- manifest of the current guild (in memory in the demo, or before the saved variables are read).
local function rowsTable()
	local M = ns.Manifest
	local g = M and M.GuildTable and M:GuildTable()
	if type(g) ~= "table" then return state.memRows end
	if type(g.vouched) ~= "table" then g.vouched = {} end
	return g.vouched
end

local function serverNow2() return compat().ServerTime() end

-- The real set of a row set ("bank!" -> "bank").
local function realSet(rowSet)
	local suffix = manifest() and manifest().RESTRICTED or "!"
	if rowSet:sub(-#suffix) == suffix then return rowSet:sub(1, -#suffix - 1), true end
	return rowSet, false
end

-- The newest row time of each Sync group (KeyTime), kept row by row (#671: a rebuild reads up to ROWS_KEEP rows, so it
-- is made once per table of rows, in the executor when it can):
--   times   Sync group key -> the newest time
--   members Sync group key -> the keys of its rows
--   todo    the rows not read yet, from `at`
local function groupKeyOf(rk)
	local Sy, S = ns.Sync, store()
	if not (Sy and Sy.KeyOf and Sy.GroupName and type(rk) == "string") then return nil end
	local rowSet, author = rk:match("^(.-)|(.*)$")
	local set = rowSet and realSet(rowSet)
	if not (set and S.SETS[set]) then return nil end
	return Sy.KeyOf(Sy.GroupName(set, author))
end

local function rowTime(e)
	if type(e) ~= "table" then return -1 end
	return math.max(type(e.own) == "table" and e.own.t or -1, type(e.off) == "table" and e.off.t or -1)
end

local function indexRow(index, rk)
	local k = groupKeyOf(rk)
	if not k then return end
	local members = index.members[k]
	if not members then
		members = {}
		index.members[k] = members
	end
	members[rk] = true
	local t = rowTime(index.rows[rk])
	if t >= 0 and (index.times[k] == nil or t > index.times[k]) then index.times[k] = t end
end

-- A row went or lost its time (a lapse, the trim): the time of its group alone is read again.
local function retime(rows, rk)
	local index = state.index
	if not (index and index.rows == rows) then return end
	local k = groupKeyOf(rk)
	local members = k and index.members[k]
	if not members then return end
	local best
	for other in pairs(members) do
		local t = rowTime(rows[other])
		if t >= 0 and (not best or t > best) then best = t end
	end
	index.times[k] = best
end

-- Keeps at most ROWS_KEEP rows: the ones vouched longest ago go first.
local function trimRows(rows)
	local list = {}
	for key, e in pairs(rows) do
		if type(e) ~= "table" then rows[key] = nil
		else
			local at = math.max(type(e.own) == "table" and e.own.at or 0, type(e.off) == "table" and e.off.at or 0)
			list[#list + 1] = { key = key, at = at }
		end
	end
	if #list <= Vouch.ROWS_KEEP then return end
	sort(list, function(a, b) return a.at < b.at end)
	for i = 1, #list - Vouch.ROWS_KEEP do
		rows[list[i].key] = nil
		retime(rows, list[i].key)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
-- A row as it arrived, checked: { a, s, n, t, f } or nil.
local function validRow(r)
	if type(r) ~= "table" then return nil end
	local S, M = store(), manifest()
	local a, s, n, t, f = r.a, r.s, r.n, r.t, r.f
	if type(a) ~= "string" or #a > 40 or not a:find(S.GUID_PATTERN) then return nil end
	if type(s) ~= "string" or #s > 32 then return nil end
	local set, restricted = realSet(s)
	if restricted or not (M and M.Covers(set)) then return nil end   -- the officers' rows are not carried (see the head)
	if type(n) ~= "number" or n ~= floor(n) or n < 1 or n > 100000 then return nil end
	if type(t) ~= "number" or t ~= t or t < 0 or t > serverNow() + S.MAX_FUTURE then return nil end
	if type(f) ~= "string" or #f ~= 32 or not f:find(HEX32) then return nil end
	return { a = a, s = s, n = n, t = t, f = f }
end

-- "author" / "alt" / "officer" when `member` (a roster entry) vouches for rows of `author`, else nil.
local function roleOf(member, author)
	if type(member) ~= "table" or type(member.guid) ~= "string" then return nil end
	if member.guid == author then return "author" end
	if store():SameAccount(member.guid, author) then return "alt" end
	if member.officer == true then return "officer" end
	return nil
end
Vouch.RoleOf = roleOf

local function markDirty(key)
	if state.hold[key] and not state.dirty[key] then
		state.dirty[key] = true
		state.dirtyN = state.dirtyN + 1
		state.dirtyList[state.dirtyN] = key
	end
end

local schedule   -- forward

-- Takes row `r` (checked) as vouched by `member` in `role`. Returns "new", "same", "older" or "conflict".
local function vouched(r, member, role)
	local key = rowKey(r.s, r.a)
	local rows = rowsTable()
	local e = rows[key]
	if type(e) ~= "table" then
		e = {}
		rows[key] = e
		state.added = (state.added or 0) + 1
		if state.added >= 200 then
			state.added = 0
			trimRows(rows)
		end
	end
	local row = { n = r.n, t = r.t, f = r.f, by = member.guid, role = role, at = serverNow2() }
	if role ~= "officer" then
		local own = e.own
		if own then
			if own.t == row.t and own.n == row.n and own.f == row.f then own.at = row.at return "same" end
			if own.t > row.t or (own.t == row.t and own.n >= row.n) then return "older" end
		end
		e.own = row
	else
		local off = e.off
		if off then
			if off.t == row.t and off.f == row.f and off.n == row.n then
				off.co = off.co or {}
				off.co[member.guid] = true   -- a second officer says the same: it stays valid while either is an officer
				return "same"
			end
			if row.t < off.t then return "older" end
			if row.t == off.t then
				e.conflict = { t = row.t }
				return "conflict"
			end
		end
		e.off, e.conflict = row, nil
	end
	if state.index and state.index.rows == rows then indexRow(state.index, key) end
	return "new"
end

-- true while the officer who vouched `row` (or one who said the same) is an officer in the roster now.
local function stillOfficer(row)
	local S = store()
	local m = S:MemberByGUID(row.by)
	if m and m.officer == true then return true end
	for guid in pairs(row.co or {}) do
		m = S:MemberByGUID(guid)
		if m and m.officer == true then
			row.by = guid
			return true
		end
	end
	return false
end

-- The valid vouched row of `author` in `rowSet` now: { n, t, f, by, role, at }, or nil plus "none" / "conflict".
function Vouch:Valid(author, rowSet)
	if type(author) ~= "string" or type(rowSet) ~= "string" then return nil, "none" end
	local rows = rowsTable()
	local e = rows[rowKey(rowSet, author)]
	if type(e) ~= "table" then return nil, "none" end
	if (e.own ~= nil and type(e.own) ~= "table") or (e.off ~= nil and type(e.off) ~= "table") then return nil, "none" end
	if e.off and not stillOfficer(e.off) then   -- SYN-16: a row of someone no longer an officer lapses
		e.off, e.conflict = nil, nil
		retime(rows, rowKey(rowSet, author))
		state.stats.lapsed = state.stats.lapsed + 1
	end
	local own, off = e.own, e.off
	if e.conflict then
		if own and own.t >= e.conflict.t then return own end
		return nil, "conflict"
	end
	if own and off then
		if off.t > own.t then return off end
		return own   -- the same time, or the author's newer: the author's (SYN-17, SYN-18)
	end
	local row = own or off
	if row then return row end
	return nil, "none"
end

local function keyIndex()
	local rows = rowsTable()
	local index = state.index
	if index and index.rows == rows then return index end
	index = { rows = rows, times = {}, members = {}, todo = {}, at = 1 }
	for rk in pairs(rows) do index.todo[#index.todo + 1] = rk end
	state.index = index
	return index
end

local function readIndex(index, yield)
	while index.at <= #index.todo do
		local rk = index.todo[index.at]
		index.at = index.at + 1
		indexRow(index, rk)
		if yield then yield() end
	end
end

-- Reads the saved rows into the index in slices, before the first request round needs it (Net/Sync.lua).
function Vouch:Prepare()
	local Ex = ns.Executor
	local index = keyIndex()
	if not Ex or index.at > #index.todo then return end
	Ex:Run("check", "vouch index", function(yield)
		if state.index == index then readIndex(index, yield) end
	end, { key = "vouch.index" })
end

-- The newest time of a vouched row for the records of Sync group `key` (Sync.KeyOf(Sync.GroupName(set, author))), or nil:
-- the provider choice of Net/Sync.lua asks a member only for a group this client can check (SYN-15, SYN-41). Officers'
-- rows are not checked for a lapse here (only a hint of whom to ask); Vouch:Valid checks them when they are used.
function Vouch:KeyTime(key)
	local index = keyIndex()
	readIndex(index)   -- what Prepare has not read yet
	return index.times[key]
end

-- The hint rows of an author and set: a list of { name, t, f, at }, newest first (SYN-16: where to ask, nothing more).
function Vouch:Hints(author, rowSet)
	local out = {}
	for _, h in pairs(state.hints[rowKey(rowSet, author)] or {}) do out[#out + 1] = h end
	sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.at > b.at end)
	return out
end

local function hint(r, sender)
	local key = rowKey(r.s, r.a)
	local list = state.hints[key]
	if not list then list = {} state.hints[key] = list end
	local lk = lowerName(sender)
	if not list[lk] then
		local n = 0
		local oldest, oldestKey
		for k, h in pairs(list) do
			n = n + 1
			if not oldest or h.at < oldest.at then oldest, oldestKey = h, k end
		end
		if n >= Vouch.HINTS_MAX and oldestKey then list[oldestKey] = nil end
	end
	list[lk] = { name = sender, t = r.t, f = r.f, at = now() }
	state.stats.hints = state.stats.hints + 1
end

---------------------------------------------------------------------------------------------------------------------
-- Asking for rows
---------------------------------------------------------------------------------------------------------------------
local function send(dist, msg, opts)
	if not ns.Transport then return nil end
	return ns.Transport:Send(dist, msg, opts)
end

-- The peer to ask for the row of `author`: a character of its account online, else (unless `authorOnly`) one officer
-- heard recently, chosen by a hash of this client and the officer (each client asks its own). nil when nobody.
local function voucherFor(author, authorOnly)
	local Sy = ns.Sync
	if not (Sy and Sy.Peers) then return nil end
	local S, me = store(), compat().Player.GUID() or ""
	local own, officers = {}, {}
	for name, p in pairs(Sy:Peers()) do
		if p.guid == author or S:SameAccount(p.guid, author) then own[#own + 1] = name
		elseif p.officer and not authorOnly then
			officers[#officers + 1] = { name = name, rank = Sy.Rank and Sy.Rank((p.guid or "") .. "|" .. me) or ns.Hash.Fast((p.guid or "") .. me) }
		end
	end
	if #own > 0 then
		sort(own)
		return own[1]
	end
	sort(officers, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.name < b.name end)
	return officers[1] and officers[1].name or nil
end

-- Asks a voucher for the row of `author` in `rowSet`, at most once per ASK_EVERY seconds. `authorOnly`: only the
-- author's account (an officers' conflict, SYN-18). Returns the name asked, or nil.
function Vouch:Ask(author, rowSet, authorOnly)
	local key = rowKey(rowSet, author)
	local t = now()
	local last = state.asked[key]
	if last and t - last < Vouch.ASK_EVERY then return nil end
	local target = voucherFor(author, authorOnly)
	if not target then return nil end
	state.asked[key] = t
	-- the questions to one voucher within ASK_BATCH seconds go in one message (the sets of one answer come together)
	local batch = state.askBatch[target]
	if not batch then
		batch = { q = {} }
		state.askBatch[target] = batch
		local gen = state.gen
		local function flush()
			if state.gen ~= gen or state.askBatch[target] ~= batch then return end
			state.askBatch[target] = nil
			local q = {}
			for i = 1, math.min(#batch.q, Vouch.ASK_MAX) do q[i] = batch.q[i] end
			if send("WHISPER", { t = "MANIFEST", q = q }, { target = target, key = "VQ|" .. lowerName(target) }) then
				state.stats.asks = state.stats.asks + 1
			end
		end
		if not compat().NewTimer(Vouch.ASK_BATCH, flush) then flush() end
	end
	batch.q[#batch.q + 1] = { a = author, s = rowSet }
	return target
end

local function withinAnswerRate(sender)
	local key, t = lowerName(sender), now()
	local w = state.answering[key]
	if not w or t - w.start >= Vouch.ANSWER_RATE[2] then
		w = { start = t, count = 0 }
		state.answering[key] = w
	end
	w.count = w.count + 1
	return w.count <= Vouch.ANSWER_RATE[1]
end

-- The rows of this client's manifest it vouches for among `wanted` ({ { a, s }, ... }).
local function ownRows(wanted)
	local M, S = manifest(), store()
	local me = compat().Player.GUID()
	if not (M and me) then return {} end
	local officer = ns.Role and ns.Role:IsOfficer() or false
	local out = {}
	for i, q in ipairs(wanted) do
		if i > Vouch.ASK_MAX then break end
		if type(q) == "table" and type(q.a) == "string" and type(q.s) == "string" then
			local mine = q.a == me or S:SameAccount(me, q.a)
			if q.s == "*" and (mine or officer) then   -- every row of the author
				for rowSet, row in pairs(M:AuthorRows(q.a)) do
					if #out < Vouch.ROWS_MAX and not select(2, realSet(rowSet)) then
						out[#out + 1] = { a = row.a, s = row.s, n = row.n, t = row.t, f = row.f }
					end
				end
			else
				local _, restricted = realSet(q.s)
				local row = not restricted and (mine or officer) and M:Row(q.a, q.s)
				if row then
					out[#out + 1] = { a = row.a, s = row.s, n = row.n, t = row.t, f = row.f }
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The holding area
---------------------------------------------------------------------------------------------------------------------
local function dropEntry(key, reason)
	local h = state.hold[key]
	if not h then return 0 end
	state.hold[key] = nil
	state.dirty[key] = nil
	local n = 0
	for _, item in pairs(h.recs) do
		n = n + 1
		local lk = lowerName(item.sender)
		state.bySender[lk] = (state.bySender[lk] or 1) - 1
		if state.bySender[lk] <= 0 then state.bySender[lk] = nil end
	end
	state.holdN = state.holdN - n
	if reason and state.stats.discarded[reason] then
		state.stats.discarded[reason] = state.stats.discarded[reason] + n
		-- counted, never against the carriers: neither reason proves a carrier lied (#666, see the head of this file)
		local S = store()
		if S and S.CountRefused then S:CountRefused(reason, h.set, n) end
	end
	return n
end

local function armTimer()
	local first
	for _, h in pairs(state.hold) do
		if not first or h.since < first then first = h.since end
	end
	if not first then
		if state.timer and state.timer.Cancel then state.timer:Cancel() end
		state.timer, state.timerAt = nil, nil
		return
	end
	local at = first + Vouch.HOLD_TTL
	if state.timer and state.timerAt and state.timerAt <= at then return end
	if state.timer and state.timer.Cancel then state.timer:Cancel() end
	local gen = state.gen
	state.timerAt = at
	state.timer = compat().NewTimer(math.max(0.1, at - now() + 0.05), function()
		if state.gen ~= gen then return end
		state.timer, state.timerAt = nil, nil
		Vouch:Expire()
	end)
end

-- Drops what waited longer than HOLD_TTL (SYN-19). Returns how many records went.
function Vouch:Expire()
	local t, n = now(), 0
	local doomed = {}
	for key, h in pairs(state.hold) do
		if t - h.since >= Vouch.HOLD_TTL then doomed[#doomed + 1] = key end
	end
	for _, key in ipairs(doomed) do
		local h = state.hold[key]
		n = n + dropEntry(key, h.mismatch and "fingerprint" or "timeout")
	end
	armTimer()
	return n
end

-- A carried record of `set` from `sender` (Store:Accept said "carry"): it waits for a vouched row. Returns true when it
-- is held. `mayAsk`: this client asked for these records (a whisper answer, or a request of its own to that provider):
-- only then a voucher is asked for the row; records overheard on GUILD only wait for a row this client gets anyway.
function Vouch:Hold(set, rec, sender, mayAsk)
	local M, S = manifest(), store()
	local rowSet = M and M.RowSet(set, rec)
	if not rowSet then return false end
	local lk = lowerName(sender)
	local key = rowKey(rowSet, rec.author)
	-- a record not newer than the one held changes nothing: it does not even wait (an answer on GUILD reaches everybody)
	local held = S:Get(set, rec.id)
	if held then
		local def = S.SETS[set] or {}
		local cmp = def.compare and def.compare(rec, held) or S.Compare(rec, held)
		if cmp <= 0 or def.immutable then
			state.stats.unchanged = state.stats.unchanged + 1
			return true
		end
	end
	local h = state.hold[key]
	local item = h and h.recs[rec.id]
	if not item and (state.holdN >= Vouch.HOLD_MAX or (state.bySender[lk] or 0) >= Vouch.HOLD_PER_SENDER) then
		state.stats.full = state.stats.full + 1
		return false
	end
	if not h then
		h = { set = set, rowSet = rowSet, author = rec.author, since = now(), recs = {}, n = 0, ver = 0 }
		state.hold[key] = h
	end
	if mayAsk ~= false then h.mayAsk = true end
	if item then
		local def = S.SETS[set] or {}
		local cmp = def.compare and def.compare(rec, item.rec) or S.Compare(rec, item.rec)
		-- the one waiting is newer: it stays; the same version with another content (a carrier's mistake, or a
		-- forgery) gives way to the latest one, so a right copy coming later is still checked
		if cmp < 0 then return true end
		local old = lowerName(item.sender)
		state.bySender[old] = (state.bySender[old] or 1) - 1
		if state.bySender[old] <= 0 then state.bySender[old] = nil end
	else
		h.n = h.n + 1
		state.holdN = state.holdN + 1
	end
	h.recs[rec.id] = { rec = rec, sender = sender }
	h.ver = h.ver + 1
	state.bySender[lk] = (state.bySender[lk] or 0) + 1
	state.stats.held = state.stats.held + 1
	armTimer()
	-- without a valid row there is nothing to check yet: a voucher is asked, and its row marks the records when it comes
	local row, why = Vouch:Valid(rec.author, rowSet)
	if row then
		markDirty(key)
		schedule()
	elseif h.mayAsk then
		Vouch:Ask(rec.author, rowSet, why == "conflict")
	end
	return true
end

-- How many records wait now.
function Vouch:Waiting() return state.holdN end

-- The leaf of a record: the manifest's when it holds this very version, else hashed now (in slices).
local function leafOf(set, id, rec, yield)
	local M = manifest()
	local known = M.KnownLeaf and M:KnownLeaf(set, id, rec)
	if known then return known end
	return (M.Leaf(set, rec, yield))
end

-- One author and set: compared with its valid row as it would be after the write; written when they agree.
local function check(key, yield)
	local h = state.hold[key]
	if not h then return end
	local S, M = store(), manifest()
	local def = S.SETS[h.set]
	if not def or not S.IsActive(h.set) then return dropEntry(key, nil) end
	local row, why = Vouch:Valid(h.author, h.rowSet)
	if not row then
		if why == "conflict" and h.mayAsk then Vouch:Ask(h.author, h.rowSet, true) end
		return
	end
	state.stats.checks = state.stats.checks + 1
	local gen, ver = state.gen, h.ver
	-- the waiting records that would change the store (the set's own order and rules)
	local winners, nWin = {}, 0
	for id, item in pairs(h.recs) do
		local rec, held = item.rec, S:Get(h.set, id)
		local wins = true
		if held then
			if def.immutable then wins = false
			else
				local cmp = def.compare and def.compare(rec, held) or S.Compare(rec, held)
				wins = cmp > 0
				if wins and def.transition then
					local ok, allowed = pcall(def.transition, held, rec)
					wins = ok and allowed and true or false
				end
			end
		end
		if wins then winners[id] = item nWin = nWin + 1 end
	end
	if nWin == 0 then   -- nothing they hold is newer than what is here: nothing to write, nothing to count
		state.stats.unchanged = state.stats.unchanged + h.n
		return dropEntry(key, nil)
	end
	-- the row after the write: the records of this author in this row that stay, and the winners. The ids come from the
	-- manifest's row; every record of the set only while it cannot say. Either way one record is a unit (#671)
	local function moved() return state.gen ~= gen or state.hold[key] ~= h or h.ver ~= ver end
	local stay = {}
	local ids = M.Ids and M:Ids(h.set, h.rowSet, h.author)
	if not ids then
		ids = {}
		for id in pairs(S:Records(h.set)) do ids[#ids + 1] = id end
	end
	local leaves = {}
	for _, id in ipairs(ids) do
		if not winners[id] then
			local rec = S:Get(h.set, id)
			if rec and rec.author == h.author and M.RowSet(h.set, rec) == h.rowSet then
				stay[id] = { rec = rec, rev = rec.rev, time = rec.time }
			end
		end
		if yield then
			yield()
			if moved() then return markDirty(key) end
		end
	end
	for id, e in pairs(stay) do
		local leaf = leafOf(h.set, id, e.rec, yield)
		if moved() then return markDirty(key) end
		if not leaf then return end   -- no `bit` library: nothing can be checked on this client
		leaves[#leaves + 1] = leaf
	end
	for _, item in pairs(winners) do
		local leaf = M.Leaf(h.set, item.rec, yield)
		if moved() then return markDirty(key) end
		if not leaf then return end
		leaves[#leaves + 1] = leaf
	end
	-- the store changed while hashing: the next round sees it
	for id, e in pairs(stay) do
		local rec = S:Get(h.set, id)
		if not rec or rec.rev ~= e.rev or rec.time ~= e.time or rec.author ~= h.author then markDirty(key) return end
	end
	local f = #leaves == row.n and M.Combine(h.rowSet, h.author, leaves, yield) or nil
	if moved() then return markDirty(key) end
	local now2 = Vouch:Valid(h.author, h.rowSet)
	if now2 ~= row then markDirty(key) return end   -- another row meanwhile
	if f ~= row.f then
		h.mismatch = row.f
		state.stats.mismatches = state.stats.mismatches + 1
		-- no new question here: a row is asked for once per author a minute when the records arrive; a copy that still does
		-- not match waits out its time, and Net/Sync.lua asks the author's account or an officer next (whose records need
		-- no row). Asking again at every mismatch cost more than the data (the 50 clients of Tests/test_sync_sim.lua)
		return
	end
	-- SYN-12: written with the voucher standing in for the sender; every other rule of the set applies (SYN-13)
	local voucher = S:MemberByGUID(row.by)
	if not voucher then return end   -- the voucher left the roster: it waits for another row
	local list, carrier = {}, nil
	for _, item in pairs(winners) do
		list[#list + 1] = item.rec
		carrier = carrier or item.sender
	end
	sort(list, function(a, b) return tostring(a.id) < tostring(b.id) end)
	dropEntry(key, nil)
	state.stats.released = state.stats.released + 1
	local accepted = S:Receive(h.set, list, carrier, "WHISPER", yield and function() yield() return state.gen == gen end or nil,
		nil, { guid = voucher.guid, officer = voucher.officer == true, name = voucher.name })
	state.stats.accepted = state.stats.accepted + (accepted or 0)
	if (accepted or 0) > 0 then
		state.stats.carried = state.stats.carried + accepted
		if ns.Bus then ns.Bus:Emit("SYNC_RECEIVED", h.set, accepted) end
	end
end

local function nextDirty()
	while state.dirtyAt <= state.dirtyN do
		local key = state.dirtyList[state.dirtyAt]
		state.dirtyAt = state.dirtyAt + 1
		if state.dirty[key] then
			state.dirty[key] = nil
			return key
		end
	end
	state.dirtyList, state.dirtyN, state.dirtyAt = {}, 0, 1
	return nil
end

-- The job: every author and set marked, one after the other (SYN-51, SYN-52: the hashing yields per block).
local function work(yield)
	state.scheduled = false
	local gen = state.gen
	while state.gen == gen do
		local key = nextDirty()
		if not key then break end
		check(key, yield)
		if yield then yield() end
	end
end

schedule = function()
	if state.scheduled or state.dirtyN < state.dirtyAt then return end
	local Ex = ns.Executor
	if not Ex then
		state.scheduled = true
		return work(nil)
	end
	state.scheduled = true
	local result = Ex:Run("check", "vouch", work, { key = "vouch", onDrop = function() state.scheduled = false end })
	if result == "dropped" or result == "paused" then state.scheduled = false end
end

-- Runs the checks waiting now at once (the tests; nothing else needs it).
function Vouch:Flush()
	state.scheduled = false
	work(nil)
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving MANIFEST
---------------------------------------------------------------------------------------------------------------------
-- A MANIFEST from `sender`: rows (`r`) to take as vouched or as hints, or a question (`q`) to answer by WHISPER.
function Vouch:OnManifest(msg, sender, dist)
	if type(msg) ~= "table" then return end
	local S = store()
	local member = S:Member(sender)
	if not member or type(member.guid) ~= "string" then return end
	if type(msg.q) == "table" and dist == "WHISPER" then
		state.stats.questions = state.stats.questions + 1
		if not withinAnswerRate(sender) then
			state.stats.answerLimited = state.stats.answerLimited + 1
			return
		end
		local rows = ownRows(msg.q)
		if #rows > 0 and send("WHISPER", { t = "MANIFEST", r = rows }, { target = sender, key = "VA|" .. lowerName(sender) }) then
			state.stats.answers = state.stats.answers + 1
		end
		return
	end
	if type(msg.r) ~= "table" then return end
	for i, raw in ipairs(msg.r) do
		if i > Vouch.ROWS_MAX then break end
		local r = validRow(raw)
		if not r then
			state.stats.ignored = state.stats.ignored + 1
		else
			local role = roleOf(member, r.a)
			if role then
				local result = vouched(r, member, role)
				if result == "new" then
					state.stats.rows = state.stats.rows + 1
					markDirty(rowKey(r.s, r.a))
				elseif result == "same" then state.stats.same = state.stats.same + 1
				elseif result == "older" then state.stats.older = state.stats.older + 1
				elseif result == "conflict" then
					state.stats.conflicts = state.stats.conflicts + 1
					Vouch:Ask(r.a, r.s, true)   -- SYN-18: the author's account decides
				end
			else
				hint(r, sender)   -- SYN-16: forwarded by somebody who is not its voucher: only a hint
			end
		end
	end
	schedule()
end

-- Takes rows directly (the tests): `rows` a list of { a, s, n, t, f }, vouched by the roster member `name`.
function Vouch:Take(rows, name, dist)
	return Vouch:OnManifest({ r = rows }, name, dist or "WHISPER")
end

---------------------------------------------------------------------------------------------------------------------
-- Announcing this client's own rows (SYN-30)
---------------------------------------------------------------------------------------------------------------------
-- The marks that could not go out before a logout or a /reload are saved with the manifest of the guild and taken back
-- here (#672). Only those: announcing after the login every row a short session did not get to makes the logins slower to
-- converge (a row vouched lets a member be asked, whose copy may not match and waits HOLD_TTL).
local function savedTable()
	local M = ns.Manifest
	local g = M and M.GuildTable and M:GuildTable()
	return type(g) == "table" and g or nil
end

-- Returns true when something was taken.
local function takeSaved()
	local g = savedTable()
	if not (g and type(g.announce) == "table") then return false end
	local taken = false
	for rowSet in pairs(g.announce) do
		state.announce[rowSet] = state.announce[rowSet] or {}
		state.deferred, taken = true, true
	end
	g.announce = nil
	return taken
end

-- true while the transport drops MANIFEST: in an instance, on a flight, in a vehicle (SPEC-02 §4.8).
local function paused() return ns.Sync ~= nil and ns.Sync.Paused ~= nil and ns.Sync:Paused() end

local announceNow   -- below

local function armAnnounce(delay)
	if state.announceTimer then return end
	local gen = state.gen
	state.announceTimer = compat().NewTimer(delay, function() if state.gen == gen then announceNow() end end)
end

-- The rows cannot go out now (the manifest is busy, the sync pauses, the message was dropped): the marks stay and are
-- looked at again, often at first, then every ANNOUNCE_RETRY.
local function retryAnnounce()
	state.deferred = true
	state.announceTries = state.announceTries + 1
	armAnnounce(state.announceTries <= Vouch.ANNOUNCE_TRIES and Vouch.ANNOUNCE_WAIT or Vouch.ANNOUNCE_RETRY)
end

announceNow = function()
	state.announceTimer = nil
	local M = manifest()
	takeSaved()
	local announce = state.announce
	if not (M and next(announce)) then return end
	local wait = (Vouch.startedAt or 0) + Vouch.ANNOUNCE_AFTER_LOGIN - now()
	if wait > 0 then return armAnnounce(wait + 0.1) end
	local me = compat().Player.GUID()
	if not (me and M:IsReady()) or paused() then return retryAnnounce() end
	state.announceTries = 0
	local rows, included = {}, {}
	for rowSet, mark in pairs(announce) do
		local row = M:Row(me, rowSet)
		if row then
			rows[#rows + 1] = { a = row.a, s = row.s, n = row.n, t = row.t, f = row.f }
			included[rowSet] = mark
		else
			announce[rowSet] = nil
		end
	end
	if #rows == 0 then return end
	sort(rows, function(a, b) return a.s < b.s end)
	-- at most one announcement per Transport.RATE.MANIFEST_OWN; one still waiting is replaced by this one, which holds its
	-- rows too: a set is forgotten only once a message that carried it went out (and was not marked again since)
	local gen = state.gen
	if not send("GUILD", { t = "MANIFEST", r = rows }, { key = "MANIFEST|own", rate = "MANIFEST_OWN", onSent = function()
		if state.gen ~= gen then return end
		state.stats.announced = state.stats.announced + 1
		for rowSet, mark in pairs(included) do
			if announce[rowSet] == mark then announce[rowSet] = nil end
		end
		if not next(announce) then state.deferred = false end
	end, onFail = function(reason)
		if state.gen == gen and reason ~= "replaced" and reason ~= "cancelled" then retryAnnounce() end
	end }) then retryAnnounce() end
end

-- MANIFEST_READY: the rows a past session saved are announced; the index of the saved vouched rows is read.
function Vouch:OnManifestReady()
	Vouch:Prepare()
	if takeSaved() then armAnnounce(0.1) end
end

-- PLAYER_LOGOUT (a /reload too): the rows that cannot go out now are saved for the next session.
function Vouch:OnLogout()
	local M = manifest()
	takeSaved()   -- what a past session left and nothing read yet
	local g = savedTable()
	if not (g and next(state.announce)) then return end
	if not (state.deferred or paused() or not M:IsReady()) then return end
	g.announce = {}
	for rowSet in pairs(state.announce) do g.announce[rowSet] = true end
end

-- STORE_CHANGED: a local write of this client's own record is announced with its row; a record written from elsewhere
-- may complete what waits for the same author and set.
function Vouch:OnStoreChanged(set, id, origin)
	local S, M = store(), manifest()
	if not (S and M and S.SETS[set]) or id == nil then return end
	local rec = S:Get(set, id)
	if not rec then return end
	local rowSet = M.Covers(set) and M.RowSet(set, rec)
	if not rowSet then return end
	if origin == "local" and rec.author == compat().Player.GUID() and M.AUTO and not rowSet:find("!", 1, true) then
		if not (ns.Demo and ns.Demo:IsActive()) then
			state.announce[rowSet] = {}
			if not state.announceTimer then armAnnounce(between(Vouch.ANNOUNCE_DELAY)) end
		end
	end
	local key = rowKey(rowSet, rec.author)
	if state.hold[key] then
		markDirty(key)
		schedule()
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Reset, guild, debug
---------------------------------------------------------------------------------------------------------------------
-- Everything forgotten: rows, hints, the holding area, the questions asked (a change of guild, /accord sync reset).
-- Returns how many records were waiting.
function Vouch:Reset()
	local n = state.holdN
	local M = ns.Manifest
	local g = M and M.GuildTable and M:GuildTable()
	if type(g) == "table" then g.vouched = {} end   -- the saved rows too (SYN-64)
	resetState()
	return n
end

-- A change of guild: what waits and the questions go; the saved rows stay with their guild.
function Vouch:OnGuildChanged()
	resetState()
end

function Vouch:Stats() return state.stats end
function Vouch:ResetStats() state.stats = newStats() end

local function count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- Counts only, never a name.
function Vouch:DebugLines()
	local s = state.stats
	local own, off, conflicts = 0, 0, 0
	for _, e in pairs(rowsTable()) do
		if type(e) == "table" then
			if e.own then own = own + 1 end
			if e.off then off = off + 1 end
			if e.conflict then conflicts = conflicts + 1 end
		end
	end
	return {
		("Vouched rows (SPEC-28 SYN-16…SYN-18): %d by authors or alts, %d by officers, %d in conflict; taken %d, same %d, older ignored %d, conflicts %d, lapsed %d, malformed %d, hints %d"):format(
			own, off, conflicts, s.rows, s.same, s.older, s.conflicts, s.lapsed, s.ignored, s.hints),
		("  holding area (SYN-19): %d record(s) of %d author(s) and set(s) waiting; held %d, full %d; checks %d, no match yet %d; written %d time(s), %d record(s) accepted, %d already as new"):format(
			state.holdN, count(state.hold), s.held, s.full, s.checks, s.mismatches, s.released, s.accepted, s.unchanged),
		("  discarded: fingerprint %d, timeout %d; rows asked %d, questions heard %d, answered %d (over the rate %d); own rows announced %d"):format(
			s.discarded.fingerprint, s.discarded.timeout, s.asks, s.questions, s.answers, s.answerLimited, s.announced),
	}
end

Vouch.startedAt = ns.Compat and ns.Compat.Now and ns.Compat.Now() or 0   -- the load of the addon: a login or a /reload

if ns.addon then
	ns.addon.Vouch = Vouch
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Vouch", function() return Vouch:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id, origin) Vouch:OnStoreChanged(set, id, origin) end)
		ns.Bus:On("GUILD_CHANGED", function() Vouch:OnGuildChanged() end)
		ns.Bus:On("MANIFEST_READY", function() Vouch:OnManifestReady() end)
	end
	ns.EmbedEvents(Vouch)
	Vouch:RegisterEvent("PLAYER_LOGOUT", function() Vouch:OnLogout() end)
end
