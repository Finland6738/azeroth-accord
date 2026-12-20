-- Progress: the reputations, the currencies and the quest log of every character of this account (M19.5; SPEC-23 §2.5,
-- §4). Lua 5.1. Accord's own code: Altoholic and DataStore were inspiration only, nothing of them is copied or read.
--
-- Three parts of Data/Characters.lua, each kept per GUID in AzerothAccordPersonalDB with its own `at` (SPEC-23 PER-03),
-- read from the game's events while the character plays, never needing Accord's window (PER-02):
--   reps        { list = { { f = faction id, n = name, h = its header, r = standing 1..8, c = reputation, lo, hi = the
--               bounds of the standing, w = at war } } }   C_Reputation.GetNumFactions / GetFactionDataByIndex
--               (Compat.Reputation), at login, on UPDATE_FACTION (after DELAY.reps, at most every EVERY.reps seconds)
--               and at logout. Headers are left out, a header with its own reputation is kept.
--   currencies  { list = { { i = currency id, n = name, h = its header, q = quantity, m = maximum, a = account-wide } } }
--               C_CurrencyInfo.GetCurrencyListSize / GetCurrencyListInfo (Compat.Currency), at login, on
--               CURRENCY_DISPLAY_UPDATE and at logout.
--   quests      { list = { { id, lv, g, f, z = zone, n = title } }, part = 1 }   the reading of the guild quests of M16
--               (QuestLog.Read: the same rows, flags and limits), on QUEST_LOG_UPDATE (after DELAY.quests, at most
--               every EVERY.quests seconds) and at logout. For a character in the guild the page takes the newer of this
--               part and its `quests` record (QuestLog:Of), which is the same reading.
-- Accord never expands or collapses a header (Q134): a faction or a currency under a header the player closed keeps its
-- last value, and a quest under one stays while IsOnQuest says so (QuestLog.Read). A read that finds nothing never
-- replaces a part that had something within LOGIN_EMPTY seconds of the login (the lists may not be loaded yet).
-- No read in combat: it waits for PLAYER_REGEN_ENABLED. Nothing here is ever sent, put in a record, the backup or an
-- export (PER-01; the `quests` records of M16 are the guild's own, unchanged); the demo reads and writes nothing (its
-- page shows invented rows, PER-08).
--
--   Progress:ReadReps(), :ReadCurrencies(), :ReadQuests()   the logged-in character (true when written)
--   Progress:Grid(kind, page)  kind "reps" | "currencies" | "raids" (the cells of the last are Timers:RaidGrid's) -> { chars = { { guid, name, classFile, isSelf, at }, ... },
--                        rows = { { id, name, header, cells = { [guid] = cell }, total, accountWide }, ... },
--                        page, pages, first, last, total }. A reps cell { r, c, lo, hi, w }; a currencies cell { q, m };
--                        a row's `total` (currencies) adds the quantities of the page's characters, an account-wide
--                        currency counted once (its highest). A page is GRID_CHARS characters (the logged-in one first,
--                        then the registry's order); `first`..`last` of `total` are on it.
--   Progress:Page(), :SetPage(n)   the page the player chose, kept in the personal file (progressPage)
--   Progress:Quests()    -> { { guid, char, classFile, isSelf, id, title, level, zone, group, elite, daily, ready, failed,
--                            at, guild = true when from the guild record }, ... }
-- Switch: Core/Features.lua "personal" (off: nothing is read, written or shown).
local ADDON_NAME, ns = ...
ns = ns or {}
local Progress = {}
ns.Progress, ns.modules = Progress, ns.modules or {}
ns.modules.Progress = Progress

local type, pairs, ipairs, tonumber, floor, min, max = type, pairs, ipairs, tonumber, math.floor, math.min, math.max

Progress.PARTS = { "reps", "currencies", "quests" }
Progress.EVENTS = { "PLAYER_ENTERING_WORLD", "UPDATE_FACTION", "CURRENCY_DISPLAY_UPDATE", "QUEST_LOG_UPDATE",
	"PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }
Progress.LOGIN_DELAY = 3         -- seconds after the registry's own login read (Characters.LOGIN_DELAY)
Progress.LOGIN_EMPTY = 60        -- seconds after login an empty read does not replace a part with something in it
Progress.DELAY = { reps = 2, currencies = 2, quests = 5 }   -- seconds a burst of events is gathered
Progress.EVERY = { reps = 30, currencies = 10, quests = 30 } -- seconds at least between two reads of a part
Progress.REPS_MAX = 150
Progress.CURRENCIES_MAX = 100
Progress.NAME_MAX = 60
Progress.GRID_CHARS = 10         -- the characters side by side on one page of a grid (Q135, #456)
Progress.QUANTITY_MAX = 2 ^ 31   -- a quantity above this is no quantity

local state
local function resetState()
	state = { epoch = ((state and state.epoch) or 0) + 1, pending = {}, timers = {}, last = {}, loginAt = nil,
		reads = { reps = 0, currencies = 0, quests = 0 }, kept = 0 }
	Progress.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function clock() return compat() and compat().Now() or 0 end
local function num(v) return type(v) == "number" and v == v and v or nil end
local function cut(s) return type(s) == "string" and s ~= "" and s:sub(1, Progress.NAME_MAX) or nil end

function Progress.Enabled() return Chars() ~= nil and Chars().Enabled() end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

-- The logged-in character's GUID once its registry entry exists (the registry writes it first when it does not).
local function mine()
	local C, R = compat(), Chars()
	if not (C and R and Progress.Enabled()) or demo() then return nil end
	local guid = C.Player.GUID()
	if not guid then return nil end
	if not R:Get(guid) and not R:RecordSelf() then return nil end
	return guid
end

local function ready(part)
	if not Progress.Enabled() or demo() then return false end
	if compat().InCombat() then
		state.pending[part] = true
		return false
	end
	return true
end

local function listOf(guid, part)
	local p = guid and Chars():Part(guid, part)
	return p and type(p.list) == "table" and p.list or nil
end

-- An empty read right after login or at logout (`leaving`) does not replace a part that had something (the client may
-- not have its lists yet, or no longer).
local function keepOld(guid, part, count, leaving)
	if count > 0 then return false end
	local old = listOf(guid, part)
	if not (old and #old > 0) then return false end
	if leaving or (state.loginAt and clock() - state.loginAt < Progress.LOGIN_EMPTY) then
		state.kept = state.kept + 1
		return true
	end
	return false
end

local function write(guid, part, data)
	if not Chars():SetPart(guid, part, data) then return false end
	state.reads[part] = state.reads[part] + 1
	state.last[part] = clock()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
-- The entries of the old list a closed header hides: the ones the new read did not see, kept as they were.
local function keepHidden(list, seen, old, key, limit)
	for _, e in ipairs(old or {}) do
		if #list >= limit then break end
		if type(e) == "table" and e[key] ~= nil and not seen[e[key]] then
			list[#list + 1] = e
			seen[e[key]] = true
		end
	end
end

function Progress:ReadReps(leaving)
	if not ready("reps") then return false end
	local guid = mine()
	local Rep = compat().Reputation
	if not (guid and Rep and Rep.Available()) then return false end
	local list, seen, header, collapsed = {}, {}, nil, false
	for i = 1, min(Rep.Count(), Progress.REPS_MAX * 2) do
		local d = Rep.Info(i)
		if type(d) == "table" then
			local id, name = num(d.factionID), cut(d.name)
			if d.isHeader and d.isCollapsed then collapsed = true end
			if d.isHeader and not d.isChild then header = name end
			if id and name and (not d.isHeader or d.isHeaderWithRep) and not seen[id] and #list < Progress.REPS_MAX then
				local r = num(d.reaction)
				local h = header
				if d.isHeader and not d.isChild then h = nil end   -- a top header with its own reputation
				list[#list + 1] = { f = id, n = name, h = h, r = r and max(1, min(8, floor(r))) or nil, c = num(d.currentStanding),
					lo = num(d.currentReactionThreshold), hi = num(d.nextReactionThreshold), w = d.atWarWith == true or nil }
				seen[id] = true
			end
		end
	end
	if collapsed then keepHidden(list, seen, listOf(guid, "reps"), "f", Progress.REPS_MAX) end
	if keepOld(guid, "reps", #list, leaving) then return false end
	return write(guid, "reps", { list = list })
end

function Progress:ReadCurrencies(leaving)
	if not ready("currencies") then return false end
	local guid = mine()
	local Cur = compat().Currency
	if not (guid and Cur and Cur.Available()) then return false end
	local list, seen, header, collapsed = {}, {}, nil, false
	for i = 1, min(Cur.Count(), Progress.CURRENCIES_MAX * 2) do
		local d = Cur.Info(i)
		if type(d) == "table" then
			if d.isHeader then
				header = cut(d.name)
				if d.isHeaderExpanded == false then collapsed = true end
			else
				local id, name, q = num(d.currencyID), cut(d.name), num(d.quantity)
				if id and name and q and q >= 0 and q < Progress.QUANTITY_MAX and not seen[id]
					and #list < Progress.CURRENCIES_MAX then
					local m = num(d.maxQuantity)
					list[#list + 1] = { i = id, n = name, h = header, q = floor(q), m = m and m > 0 and floor(m) or nil,
						a = d.isAccountWide == true or nil }
					seen[id] = true
				end
			end
		end
	end
	if collapsed then keepHidden(list, seen, listOf(guid, "currencies"), "i", Progress.CURRENCIES_MAX) end
	if keepOld(guid, "currencies", #list, leaving) then return false end
	return write(guid, "currencies", { list = list })
end

-- The quest log, by the guild quests' own reading (Data/QuestLog.lua): the same rows, flags and limits.
function Progress:ReadQuests(leaving)
	if not ready("quests") then return false end
	local guid = mine()
	local QL = ns.QuestLog
	if not (guid and QL and QL.Read) then return false end
	local old = listOf(guid, "quests")
	local prior = { q = {} }   -- QuestLog.Read keeps a quest of these under a closed header while IsOnQuest says so
	for _, e in ipairs(old or {}) do
		if type(e) == "table" then prior.q[#prior.q + 1] = { e[1], e[2], e[3], e[4] } end
	end
	-- the guild reading's own pace and counts stay as they were (its READ_EVERY throttle is about its records)
	local qs = QL.state
	local lastRead, reads = qs and qs.lastRead, qs and qs.stats and qs.stats.reads
	local reading = QL.Read(prior)
	if qs then
		qs.lastRead = lastRead
		if qs.stats then qs.stats.reads = reads end
	end
	if not reading then return false end
	local list = {}
	for _, e in ipairs(reading.list) do
		if #list >= (QL.MAX_ENTRIES or 35) then break end
		list[#list + 1] = { e[1], e[2], e[3], e[4], z = e.zone, n = e.title }
	end
	if keepOld(guid, "quests", #list, leaving) then return false end
	return write(guid, "quests", { list = list, part = reading.part and 1 or nil })
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
local function after(delay, fn)
	local C = compat()
	if not (C and C.After and C.After(delay, fn)) then fn() end
end

local READS = { reps = "ReadReps", currencies = "ReadCurrencies", quests = "ReadQuests" }

-- A read DELAY seconds after the first event of a burst, and never sooner than EVERY seconds after the last read.
local function soon(part)
	if state.timers[part] then return end
	state.timers[part] = true
	local epoch = state.epoch
	local wait = Progress.DELAY[part]
	if state.last[part] then wait = max(wait, state.last[part] + Progress.EVERY[part] - clock()) end
	after(wait, function()
		if epoch ~= state.epoch then return end
		state.timers[part] = nil
		Progress[READS[part]](Progress)
	end)
end

function Progress:OnEvent(event)
	if not Progress.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		state.loginAt = state.loginAt or clock()
		local epoch = state.epoch
		after((Chars().LOGIN_DELAY or 3) + Progress.LOGIN_DELAY, function()
			if epoch ~= state.epoch then return end
			Progress:ReadReps()
			Progress:ReadCurrencies()
			Progress:ReadQuests()
		end)
	elseif event == "UPDATE_FACTION" then
		soon("reps")
	elseif event == "CURRENCY_DISPLAY_UPDATE" then
		soon("currencies")
	elseif event == "QUEST_LOG_UPDATE" then
		if state.loginAt then soon("quests") end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local pending = state.pending
		state.pending = {}
		for part in pairs(pending) do self[READS[part]](self) end
	elseif event == "PLAYER_LOGOUT" then
		self:ReadReps(true)
		self:ReadCurrencies(true)
		self:ReadQuests(true)
	end
end

function Progress:Reset() resetState() end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
local KEY = { reps = "f", currencies = "i" }

-- Invented characters and values for the demo (PER-08).
local DEMO_CHARS = {
	{ guid = "Player-0-00DE0001", name = "Aria Dawnsong", classFile = "PALADIN", isSelf = true },
	{ guid = "Player-0-00DE0002", name = "Grom Ashfang", classFile = "WARRIOR" },
	{ guid = "Player-0-00DE0003", name = "Lys Moonwhisper", classFile = "PRIEST" },
}
local DEMO = {
	reps = {
		{ id = 72, name = "Stormwind", header = "Alliance", cells = { { r = 8, c = 42999, lo = 42000, hi = 43000 },
			{ r = 3, c = -3100, lo = -6000, hi = -3000, w = true }, { r = 6, c = 12000, lo = 9000, hi = 21000 } } },
		{ id = 76, name = "Orgrimmar", header = "Horde", cells = { nil, { r = 7, c = 30000, lo = 21000, hi = 42000 } } },
		{ id = 529, name = "Argent Dawn", header = "Classic", cells = { { r = 5, c = 4500, lo = 3000, hi = 9000 },
			{ r = 4, c = 1200, lo = 0, hi = 3000 }, { r = 7, c = 25000, lo = 21000, hi = 42000 } } },
	},
	currencies = {
		{ id = 1792, name = "Honor", header = "Player vs. Player", cells = { { q = 1250, m = 15000 }, { q = 8400, m = 15000 } } },
		{ id = 2032, name = "Trader's Tender", header = "Miscellaneous", accountWide = true,
			cells = { { q = 500 }, { q = 500 }, { q = 500 } } },
	},
}

local function demoGrid(kind, t)
	local chars, rows = {}, {}
	for i, c in ipairs(DEMO_CHARS) do
		chars[i] = { guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf, at = t - (i - 1) * 3 * 86400,
			demo = true }
	end
	for _, d in ipairs(DEMO[kind] or {}) do
		local row = { id = d.id, name = d.name, header = d.header, cells = {}, accountWide = d.accountWide, demo = true }
		for i = 1, #DEMO_CHARS do
			if d.cells[i] then row.cells[DEMO_CHARS[i].guid] = d.cells[i] end
		end
		rows[#rows + 1] = row
	end
	return { chars = chars, rows = rows, more = 0 }
end

local function totals(rows)
	for _, row in ipairs(rows) do
		local sum, top = 0, 0
		for _, cell in pairs(row.cells) do
			sum = sum + (cell.q or 0)
			top = max(top, cell.q or 0)
		end
		row.total = row.accountWide and top or sum
	end
end

local function emptyGrid()
	return { chars = {}, rows = {}, page = 1, pages = 1, first = 0, last = 0, total = 0 }
end

-- The page of the grids the player chose, remembered for the account in the personal file (#456); 1 when none.
function Progress:Page()
	local db = ns.Config and ns.Config.db and ns.Config.db.personal
	local n = db and num(db.progressPage)
	return n and n >= 1 and floor(n) or 1
end

function Progress:SetPage(n)
	n = num(n)
	if not (n and Progress.Enabled()) or demo() then return false end
	local Config = ns.Config
	local db = Config and Config.db and Config.db.personal
	if not db or Config:IsReadOnly("personal") then return false end
	db.progressPage = max(1, floor(n))
	return true
end

-- One page of a grid: the GRID_CHARS characters of `page` (the remembered one by default, kept within the pages there
-- are) in the registry's order, and the rows of those characters only: the others' lists are never walked (Q135).
function Progress:Grid(kind, page)
	if kind == "raids" then   -- the weekly raid grid is Data/Timers.lua's (#517), in the same shape
		if not (ns.Timers and Progress.Enabled()) then return emptyGrid() end
		return ns.Timers:RaidGrid(page or self:Page(), Progress.GRID_CHARS)
	end
	local key = KEY[kind]
	if not key then return emptyGrid() end
	if demo() then
		local g = demoGrid(kind, now())
		if kind == "currencies" then totals(g.rows) end
		g.page, g.pages, g.first, g.last, g.total = 1, 1, 1, #g.chars, #g.chars
		return g
	end
	local R = Chars()
	if not (R and Progress.Enabled()) then return emptyGrid() end
	local all = {}
	for _, c in ipairs(R:List()) do
		local part, at = R:Part(c.guid, kind)
		if part and type(part.list) == "table" then all[#all + 1] = { c = c, list = part.list, at = at } end
	end
	if #all == 0 then return emptyGrid() end
	local size = Progress.GRID_CHARS
	local pages = floor((#all - 1) / size) + 1
	page = max(1, min(pages, floor(num(page) or self:Page())))
	local first, last = (page - 1) * size + 1, min(page * size, #all)
	local chars, rows, byId = {}, {}, {}
	for i = first, last do
		local c = all[i].c
		chars[#chars + 1] = { guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf, at = all[i].at }
		for _, e in ipairs(all[i].list) do
			local id = type(e) == "table" and e[key]
			if id ~= nil then
				local row = byId[id]
				if not row then
					row = { id = id, name = e.n, header = e.h, cells = {} }
					byId[id] = row
					rows[#rows + 1] = row
				end
				if e.a then row.accountWide = true end
				if kind == "reps" then
					row.cells[c.guid] = { r = num(e.r), c = num(e.c), lo = num(e.lo), hi = num(e.hi), w = e.w == true }
				else
					row.cells[c.guid] = { q = num(e.q) or 0, m = num(e.m) }
				end
			end
		end
	end
	if kind == "currencies" then totals(rows) end
	return { chars = chars, rows = rows, page = page, pages = pages, first = first, last = last, total = #all }
end

local function questRow(c, e, zone, title, at, guild)
	local f = num(e[4]) or 0
	local QL = ns.QuestLog
	local function has(bit) return QL and floor(f / bit) % 2 == 1 or false end
	return { guid = c.guid, char = c.name, classFile = c.classFile, isSelf = c.isSelf, id = e[1], title = title,
		level = num(e[2]), group = num(e[3]), zone = zone, elite = has(QL and QL.ELITE or 1),
		daily = has(QL and QL.DAILY or 2), ready = has(QL and QL.READY or 4), failed = has(QL and QL.FAILED or 8),
		at = at, guild = guild or nil }
end

local DEMO_QUESTS = {
	{ 1, 5545, 45, "Burning Steppes", "A Taste of Flame" },
	{ 1, 4004, 52, "Un'Goro Crater", "The Princess Saved?", 4 },
	{ 2, 8410, 58, "Silithus", "Elemental Mastery", 2 },
}

function Progress:Quests()
	local out = {}
	if demo() then
		local t = now()
		for _, d in ipairs(DEMO_QUESTS) do
			local c = DEMO_CHARS[d[1]]
			local r = questRow(c, { d[2], d[3], 0, d[6] or 0 }, d[4], d[5], t - 3600, nil)
			r.demo = true
			out[#out + 1] = r
		end
		return out
	end
	local R = Chars()
	if not (R and Progress.Enabled()) then return out end
	local QL = ns.QuestLog
	for _, c in ipairs(R:List()) do
		local part, at = R:Part(c.guid, "quests")
		local rec = QL and QL.Enabled and QL.Enabled() and QL.Of and QL:Of(c.guid) or nil
		if rec and type(rec.time) == "number" and (not at or rec.time > at) then
			for _, e in ipairs(rec.q) do
				if type(e) == "table" and num(e[1]) then
					local z = num(e[5])
					local zone = z and z > 0 and type(rec.zn) == "table" and rec.zn[z] or nil
					local title = type(rec.t) == "table" and rec.t[e[1]] or (ns.QuestTitle and ns.QuestTitle.Client
						and ns.QuestTitle:Client(e[1])) or nil
					out[#out + 1] = questRow(c, e, zone, title, rec.time, true)
				end
			end
		elseif part and type(part.list) == "table" then
			for _, e in ipairs(part.list) do
				if type(e) == "table" and num(e[1]) then out[#out + 1] = questRow(c, e, e.z, e.n, at, nil) end
			end
		end
	end
	return out
end

-- Counts only (SPEC-09 §6): never names, GUIDs or values.
function Progress:DebugLines()
	local r = state.reads
	local waiting = 0
	for _ in pairs(state.pending) do waiting = waiting + 1 end
	return { ("Progress: reads reputations %d, currencies %d, quests %d; empty reads kept out %d; waiting for combat %d"):format(
		r.reps, r.currencies, r.quests, state.kept, waiting) }
end

if ns.Characters then
	ns.Characters:RegisterPart("reps", { reads = "login, UPDATE_FACTION, logout", shows = "M19.5 Progress" })
	ns.Characters:RegisterPart("currencies", { reads = "login, CURRENCY_DISPLAY_UPDATE, logout", shows = "M19.5 Progress" })
	ns.Characters:RegisterPart("quests", { reads = "login, QUEST_LOG_UPDATE, logout", shows = "M19.5 Progress" })
end

if ns.addon then
	ns.addon.Progress = Progress
	ns.EmbedEvents(Progress)
	for _, event in ipairs(Progress.EVENTS) do
		pcall(Progress.RegisterEvent, Progress, event, function(ev, arg) Progress:OnEvent(ev, arg) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Progress.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Progress", function() return Progress:DebugLines() end)
			end
		end)
	end
end
