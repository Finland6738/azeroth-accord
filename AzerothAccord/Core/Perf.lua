-- Perf: where Accord's time goes, and the overload guard (the lag reports of 2026-12-04, #580, #618). Lua 5.1.
--
-- The client's own profiler is not known to work on WoW Forever, and a report has to say more than "the addon is
-- slow". So the doors Accord's work comes through are timed with debugprofilestop (two calls per entry, nothing else):
-- every Bus event, every timer (by the line that set it), every game event a module listens to, every received addon
-- message, and the heavy steps that name themselves (the roster rebuild, the HELLO, a step of a record stream).
--
--   local started = Perf.Start("bus", "STORE_CHANGED")   nil when the client has no debugprofilestop, or Accord is paused
--   ... the work ...
--   Perf.Stop("bus", "STORE_CHANGED", started)
--
-- Times are INCLUSIVE: a timer that emits a Bus event counts in the timer and in that event. Per entry: calls, the time
-- in all, the worst single call, how many calls took more than SLOW ms (a frame at 60 fps) and VERY_SLOW ms (a frame at
-- 20 fps: what a player sees as a freeze), and how many DID NOT FINISH. No name of a player or a guild is ever a label.
--
-- Unfinished: the game stops a script that runs too long ("Script from AzerothAccord has exceeded its execution time
-- limit") and its warning shows no stack. A script that Start saw and Stop never did, found UNFINISHED ms later at the
-- next Start, is counted under its own label: that names what the game stopped (or what took that long).
--
-- The overload guard: Accord must never make the game unplayable. When its own outermost scripts use more than BUDGET
-- ms in each of two WINDOW-second windows in a row, or UNFINISHED_MAX of them do not finish within UNFINISHED_WINDOW
-- seconds, Accord PAUSES ITSELF until the next /reload: its timers, its game events (but PLAYER_LOGOUT, so the data
-- are saved), its Bus events and the addon messages it receives do nothing more. One chat line says so. The window,
-- the commands and /accord debug still work, and the report says what used the time.
--
-- LIGHT work goes on after that (M39.2, ADR 0062, SPEC-26 §3.10): what an officer's client observes for the guild security, which
-- nobody can make up for later. It has labels of its own, and stops too when it is part of the trouble: when the guard named
-- one of its scripts, or when LIGHT_MAX of its scripts were very slow, or did not finish, after the pause.
local ADDON_NAME, ns = ...
ns = ns or {}
local Perf = {}
ns.Perf, ns.modules = Perf, ns.modules or {}
ns.modules.Perf = Perf

local pairs, ipairs, type, sort, tostring = pairs, ipairs, type, table.sort, tostring

Perf.SLOW = 16               -- ms: one frame at 60 fps
Perf.VERY_SLOW = 50          -- ms: one frame at 20 fps
Perf.TOP_ALLOC = 8           -- entries listed by the memory they allocated
Perf.TOP = 16                -- entries listed in /accord debug, the most expensive first
Perf.UNFINISHED = 500        -- ms after its start a script that never stopped counts as unfinished
Perf.WINDOW = 5              -- seconds of one window of the guard
Perf.BUDGET = 2500           -- ms of Accord's own time in one window: two windows in a row over it pause Accord
Perf.UNFINISHED_MAX = 5      -- unfinished scripts within UNFINISHED_WINDOW seconds that pause Accord
Perf.UNFINISHED_WINDOW = 30
Perf.LIGHT = "light"         -- the `always` of Perf.Wrap for the work that goes on while Accord is paused
Perf.LIGHT_MAX = 3           -- very slow or unfinished light scripts after the pause that end this too
Perf.LISTENER = 1            -- ms from which one listener of a Bus event is listed by itself (Core/Bus.lua)
Perf.GUARD = true            -- false: measure only, never pause (the tests of other modules that fake the clock)
Perf.ALWAYS = { PLAYER_LOGOUT = true }   -- game events handled even while paused: the saved data

local stats = {}             -- kind -> name -> { n, total, worst, slow, verySlow, unfinished }
local since                  -- debugprofilestop() at the first measure
local activeKind, activeName, activeAt          -- the outermost script running now (or the one that never stopped)
local activeMem                                 -- collectgarbage("count") when it started: what it allocated
local windowAt, windowMs, windowsOver = nil, 0, 0
local unfinishedAt, unfinishedCount = nil, 0
local paused                 -- nil, or { why, at (ms since the first measure), label, light = very slow light scripts since }
local lightLabels = {}       -- "kind name" -> true

local function entry(kind, name)
	local byName = stats[kind]
	if not byName then byName = {} stats[kind] = byName end
	local s = byName[name]
	if not s then s = { n = 0, total = 0, worst = 0, slow = 0, verySlow = 0, unfinished = 0 } byName[name] = s end
	return s
end

local function pause(why, label, t)
	if paused or not Perf.GUARD then return end
	paused = { why = why, label = label, at = since and (t - since) / 1000 or 0,
		light = lightLabels[label] and Perf.LIGHT_MAX or 0 }
	local L = ns.L
	local text = L and L["PERF_PAUSED"] or "Azeroth Accord paused itself: it was using too much of the game's time. Type /accord debug and send the report; /reload starts it again."
	if ns.Compat and ns.Compat.ChatLine then pcall(ns.Compat.ChatLine, "|cffffd100Azeroth Accord|r: " .. text) end
end

function Perf.Paused() return paused ~= nil end

-- Does the light work go on although Accord is paused?
function Perf.LightGoesOn() return paused ~= nil and paused.light < Perf.LIGHT_MAX end

-- One light script while Accord is paused. It counts as very slow before it runs, and no more once it was not: so a script that
-- the game stopped, or that failed, counts too.
local function runLight(fn, ...)
	if not Perf.LightGoesOn() then return end
	local clock = debugprofilestop
	if type(clock) ~= "function" then return end   -- nothing can be measured: then it stops with the rest
	local pausedNow, at = paused, clock()
	pausedNow.light = pausedNow.light + 1
	fn(...)
	if clock() - at <= Perf.VERY_SLOW then pausedNow.light = pausedNow.light - 1 end
end

-- The clock is looked up on every call: the tests replace it, and a client without it measures nothing.
function Perf.Start(kind, name)
	if paused then return nil end
	local clock = debugprofilestop
	if type(clock) ~= "function" then return nil end
	local t = clock()
	if not since then since = t end
	if activeAt and t - activeAt > Perf.UNFINISHED then
		-- the outermost script before this one never reached its Stop: the game stopped it, or it took this long
		local s = entry(activeKind, activeName)
		s.unfinished = s.unfinished + 1
		local label = activeKind .. " " .. activeName
		activeAt = nil
		if not unfinishedAt or t - unfinishedAt > Perf.UNFINISHED_WINDOW * 1000 then unfinishedAt, unfinishedCount = t, 0 end
		unfinishedCount = unfinishedCount + 1
		if unfinishedCount >= Perf.UNFINISHED_MAX then
			pause("unfinished", label, t)
			if paused then return nil end
		end
	end
	if not activeAt then
		activeKind, activeName, activeAt = kind, name, t
		activeMem = collectgarbage("count")
	end
	return t
end

function Perf.Stop(kind, name, started)
	if not started then return 0 end
	local t = debugprofilestop()
	local ms = t - started
	local s = entry(kind, name)
	s.n, s.total = s.n + 1, s.total + ms
	if ms > s.worst then s.worst = ms end
	if ms > Perf.VERY_SLOW then s.verySlow = s.verySlow + 1
	elseif ms > Perf.SLOW then s.slow = s.slow + 1 end
	if activeAt == started and activeKind == kind and activeName == name then   -- the outermost one: Accord's own time
		activeAt = nil
		-- the memory it allocated (KB), with all it called: the growth of the interface's Lua memory while it ran. A
		-- collection that ran meanwhile makes it negative: then nothing is counted. This is where the garbage comes from.
		local grown = activeMem and (collectgarbage("count") - activeMem) or 0
		if grown > 0 then s.alloc = (s.alloc or 0) + grown end
		if not windowAt or t - windowAt > Perf.WINDOW * 1000 then
			if windowAt and t - windowAt <= Perf.WINDOW * 2000 and windowMs > Perf.BUDGET then windowsOver = windowsOver + 1
			else windowsOver = 0 end
			windowAt, windowMs = t, 0
		end
		windowMs = windowMs + ms
		if windowMs > Perf.BUDGET and windowsOver >= 1 then pause("budget", kind .. " " .. name, t) end
	end
	return ms
end

-- Adds one measured call that was timed elsewhere (a listener of a Bus event, a provider of the Action Center).
function Perf.Note(kind, name, ms)
	local s = entry(kind, name)
	s.detail = true   -- a part of a call that is measured as a whole too: not counted twice in the totals
	s.n, s.total = s.n + 1, s.total + ms
	if ms > s.worst then s.worst = ms end
	if ms > Perf.VERY_SLOW then s.verySlow = s.verySlow + 1
	elseif ms > Perf.SLOW then s.slow = s.slow + 1 end
end

-- `fn` as a function that is timed under kind / name each time it runs, and does nothing while Accord is paused
-- (`always`: it runs even then, untimed; Perf.LIGHT: it runs as long as the light work goes on).
function Perf.Wrap(kind, name, fn, always)
	if type(fn) ~= "function" then return fn end
	if always == Perf.LIGHT then lightLabels[kind .. " " .. name] = true end
	return function(...)
		if paused then
			if always == Perf.LIGHT then runLight(fn, ...) elseif always then fn(...) end
			return
		end
		local started = Perf.Start(kind, name)
		if paused then return end   -- this very Start paused Accord
		fn(...)
		Perf.Stop(kind, name, started)
	end
end

-- "Sync.lua:931" for the line that called the function calling this (the label of a timer); "?" without debugstack.
function Perf.Caller(level)
	if type(debugstack) ~= "function" then return "?" end
	local text = debugstack(level or 2, 1, 0)   -- level 1 is this function
	if type(text) ~= "string" then return "?" end
	local file, line = text:match("([%w_]+%.lua)[^:]*:(%d+)")
	return file and (file .. ":" .. line) or "?"
end

-- AceEvent on `target`, with every handler it registers timed as "event <NAME>" and silent while Accord is paused. `light`: its
-- handlers are light work, timed as "event <NAME> (light)", or the guard could not tell them from the others of the same event.
function ns.EmbedEvents(target, light)
	LibStub("AceEvent-3.0"):Embed(target)
	local register = target.RegisterEvent
	target.RegisterEvent = function(self, event, handler, ...)
		if type(handler) == "function" then
			handler = Perf.Wrap("event", tostring(event) .. (light and " (light)" or ""), handler, Perf.ALWAYS[event] or light and Perf.LIGHT)
		end
		return register(self, event, handler, ...)
	end
	return target
end

-- The n entries with the most time ("total") or the most memory allocated ("alloc"): { label, n, total, worst, alloc }.
function Perf.Top(n, by)
	by = by == "alloc" and "alloc" or "total"
	local list = {}
	for kind, byName in pairs(stats) do
		for name, s in pairs(byName) do
			if (s[by] or 0) > 0 then
				list[#list + 1] = { label = kind .. " " .. name, n = s.n, total = s.total, worst = s.worst, alloc = s.alloc or 0 }
			end
		end
	end
	sort(list, function(a, b)
		if a[by] ~= b[by] then return a[by] > b[by] end
		return a.label < b.label
	end)
	for i = #list, (n or Perf.TOP) + 1, -1 do list[i] = nil end
	return list
end

-- The counts of the whole session: { entries, slow, verySlow, unfinished, seconds }.
function Perf.Totals()
	local out = { entries = 0, slow = 0, verySlow = 0, unfinished = 0, seconds = 0 }
	for _, byName in pairs(stats) do
		for _, s in pairs(byName) do
			out.entries = out.entries + 1
			if not s.detail then out.slow, out.verySlow = out.slow + s.slow, out.verySlow + s.verySlow end
			out.unfinished = out.unfinished + s.unfinished
		end
	end
	if since and type(debugprofilestop) == "function" then out.seconds = (debugprofilestop() - since) / 1000 end
	return out
end

-- One entry, or nil: { n, total, worst, slow, verySlow, unfinished } (the tests and other modules' debug lines).
function Perf.Get(kind, name)
	return stats[kind] and stats[kind][name] or nil
end

function Perf.Reset()
	stats, since = {}, nil
	activeKind, activeName, activeAt, activeMem = nil, nil, nil, nil
	windowAt, windowMs, windowsOver = nil, 0, 0
	unfinishedAt, unfinishedCount = nil, 0
	paused = nil
end

function Perf.DebugLines()
	if type(debugprofilestop) ~= "function" then return { "Performance: the client has no debugprofilestop, nothing measured" } end
	local list = {}
	local slow, verySlow, unfinished = 0, 0, 0
	for kind, byName in pairs(stats) do
		for name, s in pairs(byName) do
			list[#list + 1] = { label = kind .. " " .. name, s = s }
			if not s.detail then slow, verySlow = slow + s.slow, verySlow + s.verySlow end
			unfinished = unfinished + s.unfinished
		end
	end
	sort(list, function(a, b)
		if a.s.unfinished ~= b.s.unfinished then return a.s.unfinished > b.s.unfinished end
		if a.s.total ~= b.s.total then return a.s.total > b.s.total end
		return a.label < b.label
	end)
	local seconds = since and (debugprofilestop() - since) / 1000 or 0
	local lines = {
		("Performance: %d entr(ies) measured over %d s; times include what each one calls"):format(#list, seconds),
		paused and ("  PAUSED ITSELF after %d s (%s, last: %s): timers, events and messages do nothing until /reload; the officers' observation %s"):format(
			paused.at, paused.why == "budget" and ("more than %d ms in %d s, twice in a row"):format(Perf.BUDGET, Perf.WINDOW)
				or ("%d scripts did not finish within %d s"):format(Perf.UNFINISHED_MAX, Perf.UNFINISHED_WINDOW), paused.label,
			Perf.LightGoesOn() and "goes on" or lightLabels[paused.label] and "stopped too: it was the last" or "stopped too: it was too slow")
			or "  overload guard: not paused",
		("  calls over %d ms: %d; over %d ms (a visible freeze): %d; did not finish (stopped by the game, or over %d ms): %d"):format(
			Perf.SLOW, slow, Perf.VERY_SLOW, verySlow, Perf.UNFINISHED, unfinished),
	}
	for i = 1, math.min(#list, Perf.TOP) do
		local e = list[i]
		lines[#lines + 1] = ("  %s: %d call(s), %.1f ms in all, worst %.1f ms, %d over %d ms, %d over %d ms, %d unfinished"):format(
			e.label, e.s.n, e.s.total, e.s.worst, e.s.slow, Perf.SLOW, e.s.verySlow, Perf.VERY_SLOW, e.s.unfinished)
	end
	-- where the garbage comes from: the outermost calls by the memory they allocated
	local hungry = Perf.Top(Perf.TOP_ALLOC, "alloc")
	if #hungry > 0 then
		lines[#lines + 1] = "  memory allocated while each ran (with what it called; a collection in between is not counted):"
		for _, e in ipairs(hungry) do
			lines[#lines + 1] = ("    %s: %.0f KB in %d call(s)"):format(e.label, e.alloc, e.n)
		end
	end
	return lines
end

if ns.addon then
	ns.addon.Perf = Perf
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Performance", function() return Perf.DebugLines() end) end
end
