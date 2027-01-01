-- Partners: the guildmates this account's characters played with (M19.9; SPEC-23 §2.6; SPEC-10 Q172, Q182, Q183). Lua 5.1.
-- Accord's own code: no other addon is read or copied (SPEC-19 COM-09).
--
-- What it reads   the guild's co-play records (Data/CoPlay.lua, SPEC-07 §3.1), which every client already holds: minutes
--                 per pair of characters and realm day. Per day and pair the minutes that count (CoPlay.Counted, SPEC-33,
--                 as the social index; never the sum of the observers). Only the pairs with one character of THIS account (the Personal registry,
--                 the account's own list and the logged-in character) and one of another account; a pair inside the
--                 account does not count. The other side's characters become their account (Accounts:AccountKey,
--                 ADR 0006), so a guildmate with three alts is one row. Only guildmates: strangers are never recorded.
-- Beyond 90 days  co-play records live 90 days (Q182). Before they go, a compact sum stays in the Personal file:
--                   AzerothAccordPersonalDB.partners = { [guild key] = { upto = YYYYMMDD, p = {
--                     [partner GUID] = { m = minutes, d = days, last = YYYYMMDD, n = name, c = classFile,
--                                        w = { [own GUID] = minutes } } } } }
--                 Every day older than ROLL_AFTER days and newer than `upto` is added once, then `upto` moves on: a day
--                 never counts twice, and the page adds this table to the days after `upto` still in the records. At most
--                 MAX_PARTNERS per guild (the one with the oldest last day goes). Done at login, in slices (SOC-06), at
--                 most once a day (once `upto` has reached today - ROLL_AFTER there is nothing to add).
-- Statistics      (Q183) only this account's, only from what the client already has: hours with the guild in the last 30
--                 and 90 days and the distinct partners; likes given (local) and received (the ledger's total), never who
--                 gave them; kudos received; the hours of the day the account plays (M10.8's own 168 cells); the account's
--                 social index as the player already sees it.
-- Never sent      nothing here goes into a record, a message, the backup or an export (SPEC-23 PER-01, ADR 0036).
--
--   Partners.Enabled()             the switch `personal`
--   Partners:Refresh(force)        the reading of the records, a job of the executor (SPEC-28 §8); Bus PARTNERS_UPDATED()
--                                  when it ends
--   Partners:Rows(guildKey)        -> { { key, guid, name, classFile, minutes, days, last, with, chars } } (by minutes)
--   Partners:Guilds()              -> the guild keys with data, the current one first
--   Partners.Graph(rows, max)      -> the drawing's graph for Data/GroupMap.lua's layout: the player pinned at the centre
--   Partners:Stats()               -> the statistics of Q183
-- The demo reads and writes nothing (SPEC-23 PER-08): Rows and Stats give invented data.
local ADDON_NAME, ns = ...
ns = ns or {}
local Partners = {}
ns.Partners, ns.modules = Partners, ns.modules or {}
ns.modules.Partners = Partners

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, sqrt, max, min = math.floor, math.sqrt, math.max, math.min
local sort = table.sort

Partners.AUTO = true              -- the offline tests switch the automatic start off (Tests/lib/harness.lua)
Partners.ROLL_AFTER = 30          -- days: older days are added to the Personal file once (Q182); 30, not 80, so that
                                  -- an absence up to 60 days loses no day whose record expires at 90 (PER-03)
Partners.MAX_PARTNERS = 500       -- per guild in the Personal file
Partners.GRAPH_MAX = 40           -- partners in the graph (the ones with most hours)
Partners.STEP = 40                -- days of records between two looks at the time left
Partners.START_DELAY = 100        -- seconds after login (after the social index's first computation)
Partners.MIN_INTERVAL = 600       -- at most once every 10 minutes unless asked again
Partners.ME = "me"                -- the key of the player's node in the graph

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function today() return compat().ServerDay() end
local function now() return compat().ServerTime() end
local function isDay(v) return type(v) == "number" and v >= 19700101 and v <= 99991231 and v == floor(v) end

function Partners.Enabled() return ns.Characters ~= nil and ns.Characters.Enabled() end

local state
local function resetState()
	state = { result = nil, computedAt = nil, stale = true, job = nil, runs = 0, rolled = 0, dropped = 0 }
	Partners.state = state
end
resetState()

---------------------------------------------------------------------------------------------------------------------
-- This account and the other accounts
---------------------------------------------------------------------------------------------------------------------
local function accountOf(guid)
	return ns.Accounts and ns.Accounts:AccountKey(guid) or guid
end

-- The account's own characters: { [GUID] = true } (the registry, hidden ones too; the account's own list; the
-- logged-in character).
function Partners.Own()
	local own = {}
	local me = compat() and compat().Player.GUID()
	if me then own[me] = true end
	for _, c in ipairs(ns.Characters and ns.Characters:List({ hidden = true }) or {}) do own[c.guid] = true end
	for _, c in ipairs(ns.Accounts and ns.Accounts:OwnChars() or {}) do own[c.guid] = true end
	if me then
		for _, g in ipairs(ns.Accounts and ns.Accounts:ProvedChars(me) or {}) do own[g] = true end
	end
	return own
end

---------------------------------------------------------------------------------------------------------------------
-- Pure: reading the records
---------------------------------------------------------------------------------------------------------------------
-- From the co-play records: per partner character, per day, per own character, the minutes that count (CoPlay.Counted).
-- `own`: { [GUID] = true }; `mine(guid)`: true for a character of this account that the registry does not list (an alt
-- proved by the accounts records); `yield`: called between two parts of the reading (nil: in one go); `accountOf`,
-- `usesAccord`: as CoPlay.Counted (nil: every character its own account, nobody from the census).
-- Returns { [partner] = { [day] = { [own] = minutes } } }.
function Partners.Collect(records, own, mine, yield, skip, accountOf, usesAccord)
	local step = 0
	local function tick()
		step = step + 1
		if yield and step % Partners.STEP == 0 then yield() end
	end
	-- only the pairs of this account with another
	local days = ns.CoPlay.Counted(records, accountOf or function(guid) return guid end, usesAccord, 19700101, 99991231,
		yield, skip, function(a, b) return (own[a] or own[b]) and not (own[a] and own[b]) end)
	local out = {}
	for day, d in pairs(days) do
		for pair, minutes in pairs(d) do
			local a, b = pair:match("^([^:]+):([^:]+)$")
			local mineSide, other = a, b
			if own[b] then mineSide, other = b, a end
			if not (mine and mine(other)) then
				local p = out[other]
				if not p then p = {} out[other] = p end
				local pd = p[day]
				if not pd then pd = {} p[day] = pd end
				pd[mineSide] = (pd[mineSide] or 0) + minutes
			end
		end
		tick()
	end
	return out
end

-- Adds the days `after` < day <= `upto` of a collection to the sum `p` (the Personal file's table of one guild), once.
-- `names(guid)` -> name, classFile (when known). Returns how many partner days were added.
function Partners.Fold(p, collected, after, upto, names)
	local added = 0
	for partner, byDay in pairs(collected) do
		for day, byOwn in pairs(byDay) do
			if day > (after or 0) and day <= upto then
				local e = p[partner]
				if type(e) ~= "table" then e = { m = 0, d = 0, w = {} } p[partner] = e end
				if type(e.w) ~= "table" then e.w = {} end
				local total = 0
				for o, m in pairs(byOwn) do
					total = total + m
					e.w[o] = (e.w[o] or 0) + m
				end
				e.m, e.d = (tonumber(e.m) or 0) + total, (tonumber(e.d) or 0) + 1
				if not isDay(e.last) or day > e.last then e.last = day end
				added = added + 1
			end
		end
		if p[partner] and names then
			local name, classFile = names(partner)
			if name then
				local C, e = ns.Compat, p[partner]
				if not C.SameName(e.n, name) then e.n = C.SavedName(name) end
				e.c = classFile
			end
		end
	end
	return added
end

-- Keeps at most MAX_PARTNERS entries: the one with the oldest last day goes first. Returns how many went.
function Partners.Prune(p)
	local list = {}
	for guid, e in pairs(p) do
		if type(e) ~= "table" or type(e.m) ~= "number" then p[guid] = nil else list[#list + 1] = guid end
	end
	if #list <= Partners.MAX_PARTNERS then return 0 end
	sort(list, function(x, y)
		local lx, ly = p[x].last or 0, p[y].last or 0
		if lx ~= ly then return lx < ly end
		return x < y
	end)
	local gone = #list - Partners.MAX_PARTNERS
	for i = 1, gone do p[list[i]] = nil end
	return gone
end

---------------------------------------------------------------------------------------------------------------------
-- The Personal file
---------------------------------------------------------------------------------------------------------------------
-- The table of all guilds, or nil (switch off, demo, a read-only file, nothing loaded).
local function root(write)
	if not Partners.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config.IsReadOnly and Config:IsReadOnly("personal") then return nil end
	if type(personal.partners) ~= "table" then
		if not write then return nil end
		personal.partners = {}
	end
	return personal.partners
end

local function guildTable(key, write)
	local r = root(write)
	if not (r and key) then return nil end
	local g = r[key]
	if type(g) ~= "table" then
		if not write then return nil end
		g = { p = {} }
		r[key] = g
	end
	if type(g.p) ~= "table" then g.p = {} end
	if g.upto ~= nil and not isDay(g.upto) then g.upto = nil end
	return g
end

local function rosterName(guid)
	local R = ns.Roster
	local e = R and R:ByGUID(guid)
	if e then return e.short or e.name, e.classFile end
	return nil
end

-- Adds the days older than ROLL_AFTER of the collection to the current guild's sum, once. Returns the days added.
function Partners:RollUp(collected, day)
	local key = ns.GuildKey and ns.GuildKey:Current()
	local g = key and guildTable(key, true)
	if not g then return 0 end
	local limit = ns.Social.AddDays(day or today(), -Partners.ROLL_AFTER)
	if g.upto and g.upto >= limit then return 0 end
	local added = Partners.Fold(g.p, collected or {}, g.upto, limit, rosterName)
	g.upto = limit
	local gone = Partners.Prune(g.p)
	state.rolled, state.dropped = state.rolled + added, state.dropped + gone
	return added
end

-- The sums of the days of a partner who is gone are erased with the rest (#886, Data/Departed.lua): the current guild only.
function Partners:Forget()
	local key = ns.GuildKey and ns.GuildKey:Current()
	local g = key and guildTable(key, false)
	if not (g and ns.Departed) then return 0 end
	local gone = {}
	for guid, e in pairs(g.p) do
		if ns.Departed:ErasedDay(guid, type(e) == "table" and e.last or nil) then gone[#gone + 1] = guid end
	end
	for _, guid in ipairs(gone) do g.p[guid] = nil end
	local before = type(g.namesBefore) == "table" and g.namesBefore.partners   -- the copy of Data/SavedNames.lua too
	for guid in pairs(type(before) == "table" and before or {}) do if g.p[guid] == nil then before[guid] = nil end end
	return #gone
end

---------------------------------------------------------------------------------------------------------------------
-- The reading, by the executor
---------------------------------------------------------------------------------------------------------------------
local function inputs()
	local own = Partners.Own()
	local myKey
	local me = compat().Player.GUID()
	if me then myKey = accountOf(me) end
	local function mine(guid) return myKey ~= nil and accountOf(guid) == myKey end
	local records = ns.Store and ns.Store:Records("coplay") or {}
	return records, own, mine, ns.CoPlay.AccordUsers(accountOf)
end

local function finish(collected, key)
	state.job = nil
	state.result = { collected = collected, key = key, day = today() }
	state.computedAt, state.stale = now(), false
	state.runs = state.runs + 1
	Partners:RollUp(collected)
	emit("PARTNERS_UPDATED")
end

-- True while a reading waits or runs. A job that an error ended (the executor told it) leaves its coroutine dead.
function Partners:Computing()
	local co = state.job and state.job.co
	if co and coroutine.status(co) == "dead" then state.job = nil end
	return state.job ~= nil
end

-- Reads the records again, as a job of the executor, when they changed and the last reading is older than MIN_INTERVAL
-- (or `force`). Returns "started", "running", "recent", "off" or "paused"; with no timer of the client also "done" (read
-- in this call) or "dropped" (the executor's queue is full).
function Partners:Refresh(force)
	if not Partners.Enabled() or demo() then return "off" end
	if self:Computing() then return "running" end
	local key = ns.GuildKey and ns.GuildKey:Current()
	if not key then return "recent" end
	if not force and state.result and state.result.key == key and state.result.day == today()
		and (not state.stale or now() - (state.computedAt or 0) < Partners.MIN_INTERVAL) then
		return "recent"
	end
	if ns.Perf and ns.Perf.Paused() then return "paused" end   -- no timer of Accord runs: nothing would reach the executor
	local job = {}
	state.job = job
	local function submit()
		if state.job ~= job then return end   -- a change of guild dropped it
		local how = ns.Executor:Run("check", "played with", function(yield)
			job.co = coroutine.running()
			if state.job ~= job then return end
			local records, own, mine, users = inputs()
			local collected = Partners.Collect(records, own, mine, yield, ns.Departed and ns.Departed:Skip(), accountOf, users)
			if state.job == job then finish(collected, key) end
		end, { key = "partners.reading", instance = true, onDrop = function() state.job = nil end })
		if how == "paused" or how == "dropped" then state.job = nil end
		return how
	end
	-- On the next frame, as the reading always started: never inside the caller (a page being drawn, a change of guild or
	-- an erasure still being told to the modules). With no timer the executor takes it at once, and its frames drive it.
	if compat().After(0, submit) then return "started" end
	local how = submit()
	return (how == "done" or how == "paused" or how == "dropped") and how or "started"
end

-- Reads in one go (tests, /accord debug).
function Partners:ComputeNow()
	if not Partners.Enabled() or demo() then return nil end
	local key = ns.GuildKey and ns.GuildKey:Current()
	if not key then return nil end
	local records, own, mine, users = inputs()
	state.job = nil
	finish(Partners.Collect(records, own, mine, nil, ns.Departed and ns.Departed:Skip(), accountOf, users), key)
	return state.result
end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
-- The guild keys with data: the current guild first (when there is one), then the others by name.
function Partners:Guilds()
	local out, seen = {}, {}
	local key = ns.GuildKey and ns.GuildKey:Current()
	if key and Partners.Enabled() then out[1], seen[key] = key, true end
	local others = {}
	for k, g in pairs(root(false) or {}) do
		if type(k) == "string" and not seen[k] and type(g) == "table" and type(g.p) == "table" and next(g.p) then
			others[#others + 1] = k
		end
	end
	sort(others)
	for _, k in ipairs(others) do out[#out + 1] = k end
	return out
end

local function demoRows()
	local d = today()
	local function day(n) return ns.Social.AddDays(d, -n) end
	local list = {
		{ key = "demo:1", name = "Thalindra", classFile = "PRIEST", minutes = 2650, days = 31, last = day(0), with = { Aria = 2100, Grom = 550 } },
		{ key = "demo:2", name = "Borrik", classFile = "WARRIOR", minutes = 1720, days = 22, last = day(1), with = { Aria = 1720 } },
		{ key = "demo:3", name = "Selwyn", classFile = "MAGE", minutes = 940, days = 12, last = day(6), with = { Grom = 940 } },
		{ key = "demo:4", name = "Kaelra", classFile = "DRUID", minutes = 410, days = 6, last = day(19), with = { Aria = 300, Grom = 110 } },
		{ key = "demo:5", name = "Morvane", classFile = "WARLOCK", minutes = 95, days = 2, last = day(64), with = { Aria = 95 } },
	}
	for _, r in ipairs(list) do
		r.chars = { [r.key] = r.minutes }
		r.withNames = r.with
		r.with = {}
	end
	return list
end

-- The name of an own character for the column With.
local function ownName(guid)
	local C = ns.Characters
	local e = C and C:Get(guid)
	if e and e.name then return e.name end
	local me = compat().Player.GUID()
	if guid == me then return compat().Player.FullName() end
	return nil
end

-- The rows of guild `key` (the current guild by default): one per account of partners, by minutes.
function Partners:Rows(key)
	if demo() then return demoRows() end
	if not Partners.Enabled() then return {} end
	local current = ns.GuildKey and ns.GuildKey:Current()
	key = key or current
	if not key then return {} end
	local isCurrent = key == current
	local g = guildTable(key, false)
	local upto = g and g.upto or 0
	local me = compat().Player.GUID()
	local myKey = isCurrent and me and accountOf(me) or nil
	local own = isCurrent and Partners.Own() or {}
	local rows, byKey = {}, {}
	local function rowOf(guid)
		local k = isCurrent and accountOf(guid) or guid
		if own[guid] or (myKey and k == myKey) then return nil end
		local r = byKey[k]
		if not r then
			r = { key = k, minutes = 0, days = 0, last = nil, with = {}, chars = {}, liveDays = {} }
			byKey[k] = r
			rows[#rows + 1] = r
		end
		return r
	end
	local function note(r, guid, minutes, last)
		r.minutes = r.minutes + minutes
		r.chars[guid] = (r.chars[guid] or 0) + minutes
		if last and (not r.last or last > r.last) then r.last = last end
	end
	-- the sum of the days that left the records
	for guid, e in pairs(g and g.p or {}) do
		if type(e) == "table" and type(e.m) == "number" then
			local r = rowOf(guid)
			if r then
				note(r, guid, e.m, isDay(e.last) and e.last or nil)
				r.days = r.days + (tonumber(e.d) or 0)
				for o, m in pairs(type(e.w) == "table" and e.w or {}) do
					if type(m) == "number" then r.with[o] = (r.with[o] or 0) + m end
				end
				r.savedName, r.savedClass = ns.Compat.WithoutForever(e.n), e.c
			end
		end
	end
	-- the days still in the records (after `upto`)
	local res = isCurrent and state.result and state.result.key == key and state.result.collected or nil
	for guid, byDay in pairs(res or {}) do
		local r = rowOf(guid)
		if r then
			for day, byOwn in pairs(byDay) do
				if day > upto then
					local total = 0
					for o, m in pairs(byOwn) do
						total = total + m
						r.with[o] = (r.with[o] or 0) + m
					end
					note(r, guid, total, day)
					r.liveDays[day] = true
				end
			end
		end
	end
	local A = ns.Accounts
	for _, r in ipairs(rows) do
		for _ in pairs(r.liveDays) do r.days = r.days + 1 end
		r.liveDays = nil
		-- the main of the account, else the character with most time, for the name and the member card
		local best, bestM
		for guid, m in pairs(r.chars) do
			if not bestM or m > bestM or (m == bestM and guid < best) then best, bestM = guid, m end
		end
		local main = isCurrent and A and A:MainOf(r.key) or nil
		r.guid = main and main.guid or best
		local name, classFile
		if main and main.name then name, classFile = main.name, main.classFile end
		if not name and isCurrent then name, classFile = rosterName(r.guid) end
		if not name then
			local e = g and g.p[r.guid]
			if type(e) == "table" then name, classFile = ns.Compat.WithoutForever(e.n), e.c end
		end
		r.name = name or r.savedName
		r.classFile = classFile or r.savedClass
		r.savedName, r.savedClass = nil, nil
		r.withNames = {}
		for o, m in pairs(r.with) do
			local n = ownName(o)
			if n then r.withNames[n] = (r.withNames[n] or 0) + m end
		end
	end
	sort(rows, function(a, b)
		if a.minutes ~= b.minutes then return a.minutes > b.minutes end
		return a.key < b.key
	end)
	return rows
end

-- "Aria · Grom": the own characters that played with a row, the most time first.
function Partners.WithText(r)
	local list = {}
	for name, m in pairs(r.withNames or {}) do list[#list + 1] = { name = name, m = m } end
	sort(list, function(a, b) if a.m ~= b.m then return a.m > b.m end return a.name < b.name end)
	local out = {}
	for i, e in ipairs(list) do out[i] = e.name end
	return table.concat(out, " · "), list
end

---------------------------------------------------------------------------------------------------------------------
-- The graph (Data/GroupMap.lua's layout, with the player pinned at the centre)
---------------------------------------------------------------------------------------------------------------------
-- The drawing's graph of `rows` (by minutes): node 1 is the player, then at most `limit` partners; one edge from the
-- player to each, its `distance` shorter for more time. Returns { nodes, edges, index, pinned = 1, more = n }.
function Partners.Graph(rows, limit, meName)
	limit = limit or Partners.GRAPH_MAX
	local n = min(#rows, limit)
	local top = 0
	for i = 1, n do top = max(top, rows[i].minutes) end
	if top <= 0 then top = 1 end
	local nodes = { { key = Partners.ME, name = meName, community = 0, degree = max(1, n), minutes = 0,
		r = 6 + 5 * sqrt(max(1, n)) } }
	local edges, index = {}, { [Partners.ME] = 1 }
	local GM = ns.GroupMap
	local base = GM and GM.FORCES.distance or 250
	for i = 1, n do
		local r = rows[i]
		local share = r.minutes / top
		nodes[i + 1] = { key = r.key, guid = r.guid, name = r.name, classFile = r.classFile, community = 1, degree = 1,
			minutes = r.minutes, r = 5 + 7 * sqrt(share) }
		nodes[1].minutes = nodes[1].minutes + r.minutes
		index[r.key] = i + 1
		edges[i] = { a = 1, b = i + 1, minutes = r.minutes, share = share, distance = base * (0.4 + 0.6 * (1 - sqrt(share))) }
	end
	return { nodes = nodes, edges = edges, index = index, pinned = 1, more = #rows - n }
end

---------------------------------------------------------------------------------------------------------------------
-- The statistics (Q183)
---------------------------------------------------------------------------------------------------------------------
-- { h30, h90 (minutes, counted per guildmate), partners30, partners90, likesGiven, likesReceived, kudos (nil when the
-- bulletin is off), avail (the 168 levels, nil when not measured), weeks, index, enough, minutes (social window) }.
function Partners:Stats()
	if demo() then
		local avail = {}
		for h = 0, 167 do
			local hour, wd = h % 24, floor(h / 24)
			avail[h] = (hour >= 19 and hour <= 22) and (wd >= 5 and 3 or 2) or ((hour == 18 or hour == 23) and 1 or 0)
		end
		return { m30 = 1840, m90 = 5815, partners30 = 3, partners90 = 5, likesGiven = 7, likesReceived = 12, kudos = 3,
			avail = avail, weeks = 8, index = 34, enough = true, minutes = 1840 }
	end
	local out = { m30 = 0, m90 = 0, partners30 = 0, partners90 = 0, likesGiven = 0, likesReceived = 0 }
	if not Partners.Enabled() then return out end
	local d = today()
	local from30, from90 = ns.Social.AddDays(d, -29), ns.Social.AddDays(d, -89)
	local me = compat().Player.GUID()
	local key = ns.GuildKey and ns.GuildKey:Current()
	local res = key and state.result and state.result.key == key and state.result.collected or {}
	local p30, p90 = {}, {}
	for guid, byDay in pairs(res) do
		local k = accountOf(guid)
		for day, byOwn in pairs(byDay) do
			local total = 0
			for _, m in pairs(byOwn) do total = total + m end
			if day >= from90 and day <= d then out.m90 = out.m90 + total p90[k] = true end
			if day >= from30 and day <= d then out.m30 = out.m30 + total p30[k] = true end
		end
	end
	for _ in pairs(p30) do out.partners30 = out.partners30 + 1 end
	for _ in pairs(p90) do out.partners90 = out.partners90 + 1 end
	local Likes = ns.Likes
	if Likes and key then
		out.likesGiven = Likes:GivenCount()
		out.likesReceived = me and Likes:Total(me) or 0
	end
	local K = ns.Kudos
	if K and K.Enabled() and key then out.kudos = K:Count() end
	local Av = ns.Availability
	if Av and Av.Enabled() then out.avail, out.weeks = Av:Own() end
	local S = ns.Social
	if S and me and key then
		local e = S:ForGUID(me)
		out.index = S:Index(me)
		out.enough = e and e.enough or false
		out.minutes = e and e.minutes or 0
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Start, events, /accord debug (counts only)
---------------------------------------------------------------------------------------------------------------------
function Partners:Start()
	if not self.AUTO then return false end
	compat().After(Partners.START_DELAY, function() Partners:Refresh(false) end)
	return true
end

function Partners:Reset() resetState() end

function Partners:DebugLines()
	local guilds, partners = 0, 0
	for _, g in pairs(root(false) or {}) do
		if type(g) == "table" and type(g.p) == "table" then
			guilds = guilds + 1
			for _ in pairs(g.p) do partners = partners + 1 end
		end
	end
	local live = 0
	for _ in pairs(state.result and state.result.collected or {}) do live = live + 1 end
	return { ("Partners: %d partner character(s) in the records, %d kept in the Personal file for %d guild(s); %d read(s)%s, %d day(s) added, %d dropped"):format(
		live, partners, guilds, state.runs, self:Computing() and " (running)" or "", state.rolled, state.dropped) }
end

if ns.addon then
	ns.addon.Partners = Partners
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Partners", function() return Partners:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set)   -- "addons", "contacts": who is who and who uses Accord (SPEC-33)
			if set == "coplay" or set == "accounts" or set == "contacts" or set == "addons" then state.stale = true end
		end)
		ns.Bus:On("REPUTATION_ERASED", function()   -- #886
			if state.result or state.job then
				state.job, state.stale = nil, true
				Partners:Refresh(true)
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			resetState()
			if key then Partners:Start() end
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Partners:Start() end) end
end
