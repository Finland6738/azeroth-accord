-- GoldHistory: the gold of this account's characters over the days (M19.11; SPEC-23 §2.8; SPEC-10 Q187, Q198). Lua 5.1.
-- Accord's own code: Altoholic, DataStore and TSM were inspiration only, nothing of them is copied or read.
--
-- AzerothAccordPersonalDB.gold = { [GUID] = { [YYYYMMDD] = copper } }
--   One value per character and realm day (Compat.ServerDay, as the co-play records): written every time the registry's
--   part `money` is (Data/MyCharacters.lua calls :Record), the last of the day wins. Kept KEEP_DAYS (366) days, today
--   included: older days go at login. A character with no value left in the window but one before it keeps that newest
--   one on the first day of the window (Q198), so a day without a login always keeps the last value. At login the
--   characters of the registry that have a gold read and no history yet get the day of that read (Q198).
-- AzerothAccordPersonalDB.goldMail: the same shape for the gold waiting in the mailbox (#453), written at every mailbox
-- read (Data/Inventory.lua) from the first time a character has some; same 366 days.
-- Never sent, never in a record, a summary, the backup or an export (SPEC-23 PER-01); the demo reads and writes nothing
-- (its page shows invented characters, PER-08). Deleting a character (Characters:Delete) drops its history.
--
--   GoldHistory:Record(guid, copper, day)   today's value (true when written)
--   GoldHistory:RecordMail(guid, copper, day)   today's gold in mail (0 only for a character that had some)
--   GoldHistory:Days(guid), :MailDays(guid)   { [day] = copper }, never nil
--   GoldHistory:Tidy()                      at login: broken entries, the seed from the registry, the old days
--   GoldHistory:Rows(opts)                  the characters with their history: { guid, name, classFile, isSelf, hidden,
--                                           days, mail, now, week, month } (mail: the days of the gold in mail, today's as it is now; now: the last known value; week, month: how much
--                                           it changed in 7 and 30 days, nil when nothing was known then). opts.hidden
--                                           lists the hidden ones too; the demo's invented rows
--   GoldHistory.ValueAt(days, day)          the last known value at or before `day`, nil before the first read
--   GoldHistory.Chart(rows, mode, today)    mode "week" | "month": { x = { day, ... }, start = { day, ... } (the first
--                                           day of each point's week or month), total = { [i] = copper }
--                                           (the gold in mail included), mail = { [i] = copper } | nil,
--                                           lines = { { guid, row, values } } (at most LINES, the richest first),
--                                           others = { n, values } | nil }
--   GoldHistory.PeriodStart(day, mode), .PeriodEnd(day, mode)   Monday..Sunday, or the calendar month
-- Switch: Core/Features.lua "personal" (off: nothing is read, written or shown).
local ADDON_NAME, ns = ...
ns = ns or {}
local Gold = {}
ns.GoldHistory, ns.modules = Gold, ns.modules or {}
ns.modules.GoldHistory = Gold

local type, pairs, ipairs, floor, min, sort = type, pairs, ipairs, math.floor, math.min, table.sort

Gold.KEEP_DAYS = 366
Gold.LINES = 10             -- characters with a line of their own; the others share one line (Q187)
Gold.LOGIN_DELAY = 2        -- seconds after MyCharacters' own login read
Gold.MONDAY = 19700105      -- a Monday: the weeks count from it
Gold.WEEK_DAYS, Gold.MONTH_DAYS = 7, 30   -- the two changes of the table
Gold.EVENTS = { "PLAYER_ENTERING_WORLD" }

local state
local function resetState()
	state = { epoch = ((state and state.epoch) or 0) + 1, records = 0, seeded = 0, pruned = 0, dropped = 0 }
	Gold.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function today() return compat().ServerDay() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function addDays(day, n) return ns.Social.AddDays(day, n) end

local function isDay(v)
	if type(v) ~= "number" or v ~= floor(v) or v < 19700101 or v > 99991231 then return false end
	local m, d = floor(v / 100) % 100, v % 100
	return m >= 1 and m <= 12 and d >= 1 and d <= 31
end

local function isCopper(v) return type(v) == "number" and v == v and v >= 0 end

function Gold.Enabled() return Chars() ~= nil and Chars().Enabled() end

-- The table of every character, or nil (switch off, demo, a read-only file, nothing loaded).
local function root(write, key)
	key = key or "gold"
	if not Gold.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config:IsReadOnly("personal") then return nil end
	if type(personal[key]) ~= "table" then
		if not write then return nil end
		personal[key] = {}
	end
	return personal[key]
end

local function emit() if ns.Bus then ns.Bus:Emit("GOLD_HISTORY_CHANGED") end end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function record(key, guid, copper, day)
	local r = root(true, key)
	if not r or type(guid) ~= "string" or not isCopper(copper) then return false end
	day = day or today()
	if not isDay(day) then return false end
	local days = r[guid]
	if type(days) ~= "table" then
		if key == "goldMail" and copper == 0 then return false end   -- nothing to remember yet
		days = {}
		r[guid] = days
	end
	copper = floor(min(copper, ns.MyCharacters and ns.MyCharacters.MONEY_MAX or copper))
	if days[day] == copper then return true end
	days[day] = copper
	state.records = state.records + 1
	emit()
	return true
end

function Gold:Record(guid, copper, day) return record("gold", guid, copper, day) end
function Gold:RecordMail(guid, copper, day) return record("goldMail", guid, copper, day) end

function Gold:Forget(guid)
	local found = false
	for _, key in ipairs({ "gold", "goldMail" }) do
		local r = root(true, key)
		if r and r[guid] ~= nil then
			r[guid] = nil
			found = true
		end
	end
	if found then emit() end
	return found
end

function Gold:Days(guid)
	local r = root(false)
	local days = r and r[guid]
	return type(days) == "table" and days or {}
end

function Gold:MailDays(guid)
	local r = root(false, "goldMail")
	local days = r and r[guid]
	return type(days) == "table" and days or {}
end

-- The days older than the window go; the newest of them stays on the window's first day when that day has no value, so
-- the line keeps the last value. Returns how many days went.
function Gold.Prune(days, day)
	local first = addDays(day, -(Gold.KEEP_DAYS - 1))
	local old, newest = {}, nil
	for d in pairs(days) do
		if d < first then
			old[#old + 1] = d
			if not newest or d > newest then newest = d end
		end
	end
	if not newest then return 0 end
	if days[first] == nil then days[first] = days[newest] end
	for _, d in ipairs(old) do days[d] = nil end
	return #old
end

-- The realm's day of a server time, near enough for a read of the past: the UTC date, never after today.
local function dayOf(at, day)
	local d = tonumber(date("!%Y%m%d", at))
	if not d or d > day then return day end
	return d
end

local function dropBroken(r, tomorrow)
	for guid, days in pairs(r) do
		if type(guid) ~= "string" or type(days) ~= "table" then
			r[guid] = nil
			state.dropped = state.dropped + 1
		else
			local bad = {}
			for d, copper in pairs(days) do
				if not isDay(d) or d > tomorrow or not isCopper(copper) then bad[#bad + 1] = d end
			end
			for _, d in ipairs(bad) do days[d] = nil end
			state.dropped = state.dropped + #bad
		end
	end
end

local function pruneAll(r, day)
	for guid, days in pairs(r) do
		state.pruned = state.pruned + Gold.Prune(days, day)
		if next(days) == nil then r[guid] = nil end
	end
end

function Gold:Tidy()
	local r = root(true)
	if not r then return false end
	local day = today()
	local tomorrow = addDays(day, 1)
	local mail = root(false, "goldMail")
	dropBroken(r, tomorrow)
	if mail then dropBroken(mail, tomorrow) end
	-- the characters read before the history existed
	for _, c in ipairs(Chars():List({ hidden = true })) do
		local money, at = Chars():Part(c.guid, "money")
		if money and isCopper(money.copper) and type(at) == "number" and (r[c.guid] == nil or next(r[c.guid]) == nil) then
			if self:Record(c.guid, money.copper, dayOf(at, day)) then state.seeded = state.seeded + 1 end
		end
	end
	pruneAll(r, day)
	if mail then pruneAll(mail, day) end
	emit()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Pure: days, periods and the chart
---------------------------------------------------------------------------------------------------------------------
function Gold.ValueAt(days, day)
	local best, value = nil, nil
	for d, copper in pairs(days or {}) do
		if d <= day and (not best or d > best) then best, value = d, copper end
	end
	return value
end

local function firstDay(days)
	local first
	for d in pairs(days or {}) do if not first or d < first then first = d end end
	return first
end

function Gold.PeriodStart(day, mode)
	if mode == "month" then return floor(day / 100) * 100 + 1 end
	return addDays(day, -(ns.Social.DaysBetween(Gold.MONDAY, day) % 7))
end

function Gold.PeriodEnd(day, mode)
	local start = Gold.PeriodStart(day, mode)
	if mode ~= "month" then return addDays(start, 6) end
	-- 31 days after the first of a month is always in the next one
	return addDays(Gold.PeriodStart(addDays(start, 31), "month"), -1)
end

-- The days of the chart's points: each line's first read (so a short history still draws a line, Q198), the end of every
-- week or month since the earliest of them, and today.
local function points(rows, mode, day)
	local set, first = {}, nil
	local floorDay = addDays(day, -(Gold.KEEP_DAYS - 1))
	for _, r in ipairs(rows) do
		local f = firstDay(r.days)
		if f and f <= day then
			if f < floorDay then f = floorDay end
			set[f] = true
			if not first or f < first then first = f end
		end
	end
	if not first then return {} end
	local e = Gold.PeriodEnd(first, mode)
	while e < day do
		set[e] = true
		e = Gold.PeriodEnd(addDays(e, 1), mode)
	end
	set[day] = true
	local out = {}
	for d in pairs(set) do out[#out + 1] = d end
	sort(out)
	return out
end

function Gold.Chart(rows, mode, day)
	day = day or today()
	local x = points(rows, mode, day)
	local out = { x = x, start = {}, total = {}, lines = {} }
	-- the richest on that day first
	local order, held = {}, {}
	for _, r in ipairs(rows) do
		local value = Gold.ValueAt(r.days, day)
		if value then order[#order + 1], held[r] = r, value end
	end
	sort(order, function(a, b)
		if held[a] ~= held[b] then return held[a] > held[b] end
		return a.guid < b.guid
	end)
	local others = nil
	if #order > Gold.LINES then
		others = { n = #order - Gold.LINES, values = {} }
		out.others = others
	end
	for i, d in ipairs(x) do out.start[i] = Gold.PeriodStart(d, mode) end
	local mail, anyMail = {}, false
	for k, r in ipairs(order) do
		local values = {}
		for i, d in ipairs(x) do
			local v = Gold.ValueAt(r.days, d)
			if v then
				values[i] = v
				out.total[i] = (out.total[i] or 0) + v
				if k > Gold.LINES then others.values[i] = (others.values[i] or 0) + v end
				local m = Gold.ValueAt(r.mail, d) or 0
				mail[i] = (mail[i] or 0) + m
				if m > 0 then anyMail = true end
				out.total[i] = out.total[i] + m
			end
		end
		if k <= Gold.LINES then out.lines[#out.lines + 1] = { guid = r.guid, row = r, values = values } end
	end
	if anyMail then out.mail = mail end   -- its own part of the total (#453)
	out.all = order
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
local function fill(row, day)
	row.now = Gold.ValueAt(row.days, day)
	local function change(n)
		local before = Gold.ValueAt(row.days, addDays(day, -n))
		if row.now and before then return row.now - before end
		return nil
	end
	row.week, row.month = change(Gold.WEEK_DAYS), change(Gold.MONTH_DAYS)
	return row
end

-- Invented histories for the demo (PER-08), on the demo characters of "My characters": weekly steps over four months.
local function demoRows(day)
	local out = {}
	local steps = { { 4235075, 190000 }, { 128940, 6500 }, { 2210500, 80000 }, { 15000000, 420000 } }
	for i, c in ipairs(ns.MyCharacters and ns.MyCharacters:Rows() or {}) do
		local s = steps[(i - 1) % #steps + 1]
		local days = {}
		for w = 0, 16 do
			local wobble = (w + i) % 3 == 0 and s[2] or 0
			days[addDays(day, -7 * w - (i - 1))] = math.max(0, c.money - w * s[2] + wobble)
		end
		out[#out + 1] = fill({ guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf, demo = true,
			days = days }, day)
	end
	return out
end

function Gold:Rows(opts)
	local day = today()
	if demo() then return demoRows(day) end
	if not Gold.Enabled() then return {} end
	local out = {}
	for _, c in ipairs(Chars():List(opts)) do
		local days = self:Days(c.guid)
		if next(days) ~= nil then
			local mail = {}
			for d, copper in pairs(self:MailDays(c.guid)) do mail[d] = copper end
			-- today as it is now: a message may have expired since the last mailbox read
			if next(mail) ~= nil and ns.Inventory then mail[day] = (ns.Inventory:MailMoney(c.guid)) end
			out[#out + 1] = fill({ guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf,
				hidden = c.hidden, days = days, mail = mail }, day)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
function Gold:OnEvent(event)
	if event ~= "PLAYER_ENTERING_WORLD" or not Gold.Enabled() then return end
	local C, epoch = compat(), state.epoch
	local My = ns.MyCharacters
	local delay = (Chars().LOGIN_DELAY or 3) + (My and My.LOGIN_DELAY or 1) + Gold.LOGIN_DELAY
	local function run() if epoch == state.epoch then Gold:Tidy() end end
	if not (C and C.After and C.After(delay, run)) then run() end
end

function Gold:Reset() resetState() end

-- Counts only (SPEC-09 §6): never names, GUIDs or amounts.
function Gold:DebugLines()
	local chars, days = 0, 0
	for _, d in pairs(root(false) or {}) do
		if type(d) == "table" then
			chars = chars + 1
			for _ in pairs(d) do days = days + 1 end
		end
	end
	return { ("Gold history: %d character(s), %d day(s) kept; %d value(s) written, %d seeded, %d old day(s) removed, %d broken"):format(
		chars, days, state.records, state.seeded, state.pruned, state.dropped) }
end

if ns.addon then
	ns.addon.GoldHistory = Gold
	LibStub("AceEvent-3.0"):Embed(Gold)
	for _, event in ipairs(Gold.EVENTS) do
		pcall(Gold.RegisterEvent, Gold, event, function(ev) Gold:OnEvent(ev) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Gold.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Gold history", function() return Gold:DebugLines() end)
			end
		end)
	end
end
