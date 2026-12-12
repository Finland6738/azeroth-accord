-- DiagLog: the diagnostics that stay on disk (2026-12-07, after the stutter reports of v0.24.1). Lua 5.1.
--
-- An addon cannot write a file. What it can leave on disk is a SavedVariables table, which the game writes at /reload
-- and at logout. The report of /accord debug is capped (Diag.MAX_CHARS) and says nothing about how the numbers moved
-- during the session. So, in a table of its own (AzerothAccordDiagDB, never mixed with the guild's data):
--
--   * a SAMPLE every EVERY seconds: the Lua memory of the whole interface, the counters of the performance meter (with the entries that used most
--     time and those that allocated most memory), the send queue and what was sent and dropped by channel, the regions
--     of the theme, the roster rebuilds. A ring of SAMPLES entries (a day at one every five minutes).
--   * /accord debug save: the FULL report (no cut) plus a sample. The last REPORTS are kept.
--     The game's figure for Accord alone is NOT in the periodic sample (M25.1): reading it (UpdateAddOnMemoryUsage walks
--     every addon installed) froze the game for 36-66 ms every five minutes. It is read at save, gc and logout only.
--   * /accord debug gc: one full garbage collection, measured before and after. Memory that comes back was garbage
--     (allocation churn); memory that stays is kept by something (a leak, or data).
--
-- Privacy: numbers and the labels of the meter (file names and line numbers of Accord, names of events) only; the full
-- report is the same text as /accord debug, which holds no player, guild, BattleTag or Discord name (SPEC-11 §6.6).
-- After a /reload the owner reads the table in <WoW folder>/WTF/Account/<account>/SavedVariables/AzerothAccord.lua.
local ADDON_NAME, ns = ...
ns = ns or {}
local Log = {}
ns.DiagLog, ns.modules = Log, ns.modules or {}
ns.modules.DiagLog = Log

local type, ipairs, pairs, tostring, floor = type, ipairs, pairs, tostring, math.floor

Log.VARIABLE = "AzerothAccordDiagDB"
Log.SCHEMA = 1
Log.EVERY = 300          -- seconds between two samples
Log.SAMPLES = 288        -- samples kept (the oldest goes first)
Log.REPORTS = 3          -- full reports kept
Log.REPORT_MAX = 400000  -- characters of one saved report (a report is 30000 to 40000: the three take about 100 KB of the file)
Log.TOP = 8              -- entries of the meter in a sample, by time and by memory
Log.AUTO = true          -- the offline tests switch the ticker off (Tests/lib/harness.lua)

local state = { ticker = nil, startedAt = nil, taken = 0, saved = 0, collected = 0 }

local function compat() return ns.Compat end

-- The saved table, made and repaired here: it is nobody else's.
function Log.DB()
	local db = _G[Log.VARIABLE]
	if type(db) ~= "table" then
		db = {}
		_G[Log.VARIABLE] = db
	end
	db.schemaVersion = Log.SCHEMA
	if type(db.samples) ~= "table" then db.samples = {} end
	if type(db.reports) ~= "table" then db.reports = {} end
	return db
end

local function round(n, places)
	if type(n) ~= "number" then return nil end
	local m = 10 ^ (places or 0)
	return floor(n * m + 0.5) / m
end

local function trim(list, max)
	while #list > max do table.remove(list, 1) end
end

-- One sample, as a plain table of numbers and meter labels. `note`: why it was taken ("tick", "report", "gc", "logout").
function Log.Build(note)
	local C = compat()
	local s = { note = note, t = C and C.ServerTime() or nil }
	if C then
		local now = C.Now()
		state.startedAt = state.startedAt or now
		s.up = round(now - state.startedAt)
	end
	s.luaKB = round(collectgarbage("count"))                       -- the whole interface's Lua memory
	if note ~= "tick" and C and C.Addon then
		s.addonKB = round(C.Addon.MemoryKB())   -- the game's figure for Accord: never on the periodic sample (see above)
	end
	local Perf = ns.Perf
	if Perf and Perf.Totals then
		local totals = Perf.Totals()
		s.slow, s.verySlow, s.unfinished, s.entries, s.paused = totals.slow, totals.verySlow, totals.unfinished, totals.entries,
			Perf.Paused() or nil
		s.byTime, s.byMemory = {}, {}
		for i, e in ipairs(Perf.Top(Log.TOP, "total")) do
			s.byTime[i] = { label = e.label, n = e.n, ms = round(e.total, 1), worst = round(e.worst, 1), kb = round(e.alloc or 0) }
		end
		for i, e in ipairs(Perf.Top(Log.TOP, "alloc")) do
			s.byMemory[i] = { label = e.label, n = e.n, kb = round(e.alloc or 0), ms = round(e.total, 1) }
		end
	end
	local T = ns.Transport
	if T and T.Stats then
		local st = T:Stats()
		s.queued, s.sent, s.sentBytes, s.received, s.dropped = st.queued, st.sent, st.sentBytes, st.received, st.dropped
		s.sentGuild, s.sentOfficer, s.sentWhisper = st.sentBy.GUILD, st.sentBy.OFFICER, st.sentBy.WHISPER
		s.overflow = st.droppedBy and st.droppedBy.overflow or 0
	end
	local Sync = ns.Sync
	if Sync and Sync.state and Sync.state.stats then
		local x = Sync.state.stats
		s.pushes, s.pushRepeats, s.answers, s.recSent, s.recReceived, s.hellosHeard = x.pushes, x.pushRepeats, x.answers, x.recSent,
			x.recReceived, x.hellosHeard
		s.streams = Sync.state.streams and #Sync.state.streams or nil
	end
	if ns.Theme and ns.Theme.Count then s.regions = ns.Theme.Count() end
	local R = ns.Roster
	if R and R.state then s.rosterBuilds, s.rosterMembers = R.state.builds, #R.state.list end
	return s
end

-- Takes a sample and keeps it. Returns it.
function Log.Sample(note)
	local db = Log.DB()
	local ok, s = pcall(Log.Build, note or "tick")
	if not ok then s = { note = "error", error = tostring(s):sub(1, 120) } end
	db.samples[#db.samples + 1] = s
	trim(db.samples, Log.SAMPLES)
	state.taken = state.taken + 1
	return s
end

-- /accord debug save: the whole report, uncut, and a sample. Returns the number of characters kept.
function Log.SaveReport()
	local Diag = ns.Diagnostics
	if not (Diag and Diag.Format and Diag.Collect) then return 0 end
	local ok, text = pcall(function() return Diag.Format(Diag.Collect()) end)
	if not ok or type(text) ~= "string" then return 0 end
	if #text > Log.REPORT_MAX then text = text:sub(1, Log.REPORT_MAX) end
	local db = Log.DB()
	local C = compat()
	db.reports[#db.reports + 1] = { t = C and C.ServerTime() or nil, chars = #text, text = text }
	trim(db.reports, Log.REPORTS)
	state.saved = state.saved + 1
	Log.Sample("report")
	return #text
end

-- /accord debug gc: one full collection. Returns { luaBefore, luaAfter, addonBefore, addonAfter } in KB (the addon's
-- figures nil when the client does not give them). The collection itself can take a moment: it is asked for by hand.
function Log.Collect()
	local C = compat()
	local addon = C and C.Addon
	local result = { luaBefore = collectgarbage("count"), addonBefore = addon and addon.MemoryKB() or nil }
	collectgarbage("collect")
	collectgarbage("collect")
	result.luaAfter, result.addonAfter = collectgarbage("count"), addon and addon.MemoryKB() or nil
	state.collected = state.collected + 1
	local s = Log.Sample("gc")
	s.gcLuaBeforeKB, s.gcAddonBeforeKB = round(result.luaBefore), round(result.addonBefore)
	return result
end

function Log.Start()
	if state.ticker or not Log.AUTO then return false end
	local C = compat()
	if not (C and C.NewTicker) then return false end
	state.startedAt = state.startedAt or C.Now()
	state.ticker = C.NewTicker(Log.EVERY, function() Log.Sample("tick") end)
	return state.ticker ~= nil
end

function Log.DebugLines()
	local db = Log.DB()
	return { ("Diagnostics on disk (%s): %d sample(s) kept of %d at most, one every %d s (%d this session); %d full report(s) kept (%d saved this session); collections by hand %d")
		:format(Log.VARIABLE, #db.samples, Log.SAMPLES, Log.EVERY, state.taken, #db.reports, state.saved, state.collected),
		"  /accord debug save writes the whole report there; /accord debug gc collects the garbage and measures; the file is written at /reload and logout" }
end

if ns.addon then
	ns.addon.DiagLog = Log
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Diagnostics on disk", function() return Log.DebugLines() end) end
	if ns.OnEnable then ns.OnEnable(function() Log.Start() end) end
	if ns.EmbedEvents then
		ns.EmbedEvents(Log)
		Log:RegisterEvent("PLAYER_LOGOUT", function() Log.Sample("logout") end)   -- the last figures of the session
	end
end
