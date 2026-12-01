-- Played: the time played by this account's characters over the weeks (M19.12; SPEC-23 §2.9; SPEC-10 Q188, Q199).
-- Lua 5.1. Accord's own code: nothing of other addons is copied or read.
--
-- AzerothAccordPersonalDB.played = { [GUID] = { t, at, est, b, d = { [YYYYMMDD] = seconds } } }
--   t the total in seconds, at the server time of that value, est true for the estimate of a logout (t + now - at),
--   b the baseline the first week is counted from (the first total ever read; after old days go, the newest of them),
--   d the total at the end of each realm day with a login, kept as the gold (366 days).
--
-- Reading (Q188): one RequestTimePlayed per login, LOGIN_DELAY seconds after PLAYER_ENTERING_WORLD, never in combat
-- (it waits for PLAYER_REGEN_ENABLED). Just before, TIME_PLAYED_MSG is taken from the chat windows, so nothing prints;
-- it goes back on the frame after the answer, or after MUTE_LIMIT seconds without one. Without a timer nothing is
-- asked: the chat could not be given back. A /played of the player prints as usual and is read too.
-- Never sent, never in a record, a summary, the backup or an export (SPEC-23 PER-01); the demo reads and writes nothing.
--
--   Played:Record(guid, seconds, estimate)  a value of now (true when written)
--   Played:Request()                        asks the game once (true when asked)
--   Played:Restore()                        gives the chat windows their event back
--   Played:Tidy()                           at login: broken entries and the old days
--   Played:Rows(opts)                       { guid, name, classFile, isSelf, hidden, days, base, t, at, est, week, avg }
--   Played.WeekValue(row, day)              the seconds played in the week of `day`, nil before the first read
--   Played.Chart(rows, today)               weeks: { x = { last day shown }, start = { Monday }, total, lines, others, all }
--   Played.Total(rows)                      the account's time of all time
-- Switch: Core/Features.lua "personal" (off: nothing is asked, read, written or shown).
local ADDON_NAME, ns = ...
ns = ns or {}
local Played = {}
ns.Played, ns.modules = Played, ns.modules or {}
ns.modules.Played = Played

local type, pairs, ipairs, floor, sort = type, pairs, ipairs, math.floor, table.sort

Played.LOGIN_DELAY = 20       -- seconds after the login (Q188)
Played.MUTE_LIMIT = 10        -- seconds the chat windows wait for the answer at most (Q188)
Played.MAX = 3000000000       -- seconds: more is not a time played
Played.AVERAGE_WEEKS = 4
Played.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT", "TIME_PLAYED_MSG" }

local state
local function resetState()
	if state and state.restore then state.restore() end
	state = { epoch = ((state and state.epoch) or 0) + 1, asks = 0, answers = 0, restores = 0, estimates = 0 }
	Played.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function Gold() return ns.GoldHistory end
local function now() return compat().ServerTime() end
local function today() return compat().ServerDay() end
local function addDays(day, n) return ns.Social.AddDays(day, n) end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function isSeconds(v) return type(v) == "number" and v == v and v >= 0 and v <= Played.MAX end

function Played.Enabled() return Chars() ~= nil and Chars().Enabled() end

-- The table of every character, or nil (switch off, demo, a read-only file, nothing loaded).
local function root(write)
	if not Played.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config:IsReadOnly("personal") then return nil end
	if type(personal.played) ~= "table" then
		if not write then return nil end
		personal.played = {}
	end
	return personal.played
end

local function emit() if ns.Bus then ns.Bus:Emit("PLAYED_CHANGED") end end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
function Played:Record(guid, seconds, estimate)
	local r = root(true)
	if not r or type(guid) ~= "string" or not isSeconds(seconds) then return false end
	seconds = floor(seconds)
	local e = r[guid]
	if type(e) ~= "table" then e = {} r[guid] = e end
	if type(e.d) ~= "table" then e.d = {} end
	e.t, e.at, e.est = seconds, now(), estimate and true or nil
	e.b = (isSeconds(e.b) and e.b < seconds) and e.b or seconds
	-- a total never goes down: an estimate that was too high is corrected
	for d, v in pairs(e.d) do if v > seconds then e.d[d] = seconds end end
	e.d[today()] = seconds
	emit()
	return true
end

function Played:Forget(guid)
	local r = root(true)
	if not r or r[guid] == nil then return false end
	r[guid] = nil
	emit()
	return true
end

function Played:Get(guid)
	local r = root(false)
	local e = r and r[guid]
	return type(e) == "table" and e or nil
end

function Played:Tidy()
	local r = root(true)
	if not r then return false end
	local day = today()
	local tomorrow = addDays(day, 1)
	for guid, e in pairs(r) do
		if type(guid) ~= "string" or type(e) ~= "table" or type(e.d) ~= "table" or not isSeconds(e.t) then
			r[guid] = nil
		else
			local bad = {}
			for d, v in pairs(e.d) do
				if type(d) ~= "number" or d ~= floor(d) or d < 19700101 or d > tomorrow or not isSeconds(v) then bad[#bad + 1] = d end
			end
			for _, d in ipairs(bad) do e.d[d] = nil end
			local first = addDays(day, -(Gold().KEEP_DAYS - 1))
			local newest
			for d in pairs(e.d) do if d < first and (not newest or d > newest) then newest = d end end
			if newest then e.b = e.d[newest] end
			Gold().Prune(e.d, day)
			if not isSeconds(e.b) or e.b > e.t then e.b = e.t end
			if type(e.at) ~= "number" or e.at > now() then e.at = now() end
		end
	end
	emit()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Asking the game
---------------------------------------------------------------------------------------------------------------------
function Played:Restore()
	local restore = state.restore
	if not restore then return false end
	state.restore = nil
	state.restores = state.restores + 1
	restore()
	return true
end

function Played:Request()
	if not root(true) or state.asked then return false end
	local C = compat()
	if C.InCombat() then
		state.waiting = true
		return false
	end
	state.waiting, state.asked = nil, true
	local epoch = state.epoch
	-- the way back is set before anything is taken away; each request has its own
	local restore
	local scheduled = C.After(Played.MUTE_LIMIT, function()
		if epoch == state.epoch and state.restore ~= nil and state.restore == restore then Played:Restore() end
	end)
	if not scheduled then return false end
	restore = C.Played.Mute()
	state.restore = restore
	if not C.Played.Request() then
		self:Restore()
		return false
	end
	state.asks = state.asks + 1
	return true
end

function Played:OnAnswer(total)
	state.answers = state.answers + 1
	-- on the next frame: the chat windows must not get the event that is being handed out now
	if state.restore then
		local epoch = state.epoch
		if not compat().After(0, function() if epoch == state.epoch then Played:Restore() end end) then self:Restore() end
	end
	if not root(true) then return false end
	local guid = compat().Player.GUID()
	if not guid or (not Chars():Get(guid) and not Chars():RecordSelf()) then return false end
	if not self:Record(guid, total) then return false end
	state.fresh = guid
	return true
end

-- At logout: the total read in this session plus the time since, marked as an estimate (the next login corrects it).
function Played:OnLogout()
	self:Restore()
	local guid = state.fresh
	local e = guid and self:Get(guid)
	if not e or not isSeconds(e.t) or type(e.at) ~= "number" then return false end
	if not self:Record(guid, e.t + math.max(0, now() - e.at), true) then return false end
	state.estimates = state.estimates + 1
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Pure: the weeks
---------------------------------------------------------------------------------------------------------------------
local function monday(day) return Gold().PeriodStart(day, "week") end

local function firstDay(days)
	local first
	for d in pairs(days or {}) do if not first or d < first then first = d end end
	return first
end

-- The last total of the week less the last one before it; before any, the baseline. A week without a login is 0.
function Played.WeekValue(row, day)
	local start = monday(day)
	local value = Gold().ValueAt(row.days, addDays(start, 6))
	if not value then return nil end
	local before = Gold().ValueAt(row.days, addDays(start, -1)) or row.base or value
	return math.max(0, value - before)
end

function Played.Total(rows)
	local sum = 0
	for _, r in ipairs(rows) do sum = sum + (r.t or 0) end
	return sum
end

-- One point per week from the first read (at most the weeks of the days kept) to this one.
function Played.Chart(rows, day)
	day = day or today()
	local out = { x = {}, start = {}, total = {}, lines = {}, all = {} }
	local first
	for _, r in ipairs(rows) do
		local f = firstDay(r.days)
		if f and f <= day then
			out.all[#out.all + 1] = r
			if not first or f < first then first = f end
		end
	end
	if not first then return out end
	local floorDay = addDays(day, -(Gold().KEEP_DAYS - 1))
	local start = monday(first < floorDay and floorDay or first)
	while start <= day do
		local last = addDays(start, 6)
		out.start[#out.start + 1] = start
		out.x[#out.x + 1] = last < day and last or day
		start = addDays(start, 7)
	end
	-- the most played first
	sort(out.all, function(a, b)
		if a.t ~= b.t then return a.t > b.t end
		return a.guid < b.guid
	end)
	local limit = Gold().LINES
	if #out.all > limit then out.others = { n = #out.all - limit, values = {} } end
	for k, r in ipairs(out.all) do
		local values = {}
		for i, d in ipairs(out.x) do
			local v = Played.WeekValue(r, d)
			if v then
				values[i] = v
				out.total[i] = (out.total[i] or 0) + v
				if k > limit then out.others.values[i] = (out.others.values[i] or 0) + v end
			end
		end
		if k <= limit then out.lines[#out.lines + 1] = { guid = r.guid, row = r, values = values } end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
-- This week, and the average of the last 4 weeks (this one included) since the first read.
local function fill(row, day)
	row.week = Played.WeekValue(row, day)
	local sum, n = 0, 0
	for w = 0, Played.AVERAGE_WEEKS - 1 do
		local v = Played.WeekValue(row, addDays(day, -7 * w))
		if v then sum, n = sum + v, n + 1 end
	end
	row.avg = n > 0 and floor(sum / n) or nil
	return row
end

-- Invented histories for the demo (PER-08), on the demo characters of "My characters".
local function demoRows(day)
	local out = {}
	for i, c in ipairs(ns.MyCharacters and ns.MyCharacters:Rows() or {}) do
		local total = (5 - (i - 1) % 4) * 190000
		local days, t = {}, total
		for w = 0, 16 do
			days[addDays(day, -7 * w)] = t
			t = math.max(0, t - 3600 * (2 + (w * i) % 9))
		end
		out[#out + 1] = fill({ guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf, demo = true,
			days = days, base = t, t = total, est = not c.isSelf or nil }, day)
	end
	return out
end

function Played:Rows(opts)
	local day = today()
	if demo() then return demoRows(day) end
	if not Played.Enabled() then return {} end
	local out = {}
	for _, c in ipairs(Chars():List(opts)) do
		local e = self:Get(c.guid)
		if e and isSeconds(e.t) and type(e.d) == "table" and next(e.d) ~= nil then
			out[#out + 1] = fill({ guid = c.guid, name = c.name, classFile = c.classFile, isSelf = c.isSelf,
				hidden = c.hidden, days = e.d, base = e.b, t = e.t, at = e.at, est = e.est }, day)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
function Played:OnEvent(event, total)
	if not Played.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		if state.scheduled then return end   -- once per login: the event comes back with every loading screen
		state.scheduled = true
		local epoch = state.epoch
		compat().After(Played.LOGIN_DELAY, function()
			if epoch ~= state.epoch then return end
			Played:Tidy()
			Played:Request()
		end)
	elseif event == "PLAYER_REGEN_ENABLED" then
		if state.waiting then self:Request() end
	elseif event == "TIME_PLAYED_MSG" then
		self:OnAnswer(total)
	elseif event == "PLAYER_LOGOUT" then
		self:OnLogout()
	end
end

function Played:Reset() resetState() end

-- Counts only (SPEC-09 §6): never names, GUIDs or times.
function Played:DebugLines()
	local chars, days = 0, 0
	for _, e in pairs(root(false) or {}) do
		if type(e) == "table" then
			chars = chars + 1
			for _ in pairs(e.d or {}) do days = days + 1 end
		end
	end
	return { ("Time played: %d character(s), %d day(s) kept; %d request(s), %d answer(s), chat given back %d time(s), %d estimate(s)"):format(
		chars, days, state.asks, state.answers, state.restores, state.estimates) }
end

if ns.addon then
	ns.addon.Played = Played
	LibStub("AceEvent-3.0"):Embed(Played)
	for _, event in ipairs(Played.EVENTS) do
		pcall(Played.RegisterEvent, Played, event, function(ev, total) Played:OnEvent(ev, total) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Played.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Time played", function() return Played:DebugLines() end)
			end
		end)
	end
end
