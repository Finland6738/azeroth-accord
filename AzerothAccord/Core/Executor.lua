-- Executor: Accord's background work in slices, under a time cap per frame (SPEC-28 §8, SYN-03, SYN-50…SYN-54; M25.2).
-- Lua 5.1. Since M38.5 it is the facade over AzerothLib-Jobs-1.0 (ADR 0061): the library keeps the waiting jobs, cuts them
-- into slices and shares the time of a frame among all the addons that use it. No other file of the addon names it.
--
-- Until M25.2 a received message, a rebuild of the roster or a read of the Action Center ran whole in the frame where it
-- arrived: the owner's measured evenings (SPEC-28 §1, §1.1) show calls of 30-110 ms, and the game charges a frame that is
-- already spent to whatever runs next (#618: the chat box parsing a slash command). Now that work goes through here:
--
--   Executor:Run(queue, label, function(yield) ... yield() ... end, opts)
--
-- Three queues (SYN-50), which are three priorities of the library: "write" (records written into the Store, and the modules
-- told: the rebuild of the roster, the Action Center, the login summary, a page redrawn after its data changed) goes first
-- (what was started is finished before new work starts), then "check" (comparisons, readings), then "receive" (received
-- messages), in arrival order inside each.
--
-- The cap (SYN-51): CAP ms of Accord's job time per frame, under the limit that all the addons share (CAP_MAX); in combat only
-- the `always` jobs, FIGHT ms, and in an instance also the `instance` jobs (SPEC-02 §4.8). `/accord debug cap <ms>` changes it for the session, and
-- /accord debug says how the queues did. A job runs at once, in the frame it was given, while nothing that may run waits and
-- the frame still has room (so a single small message costs no frame of delay); else it waits for the next frames.
--
-- A unit of work fits the cap on its own (SYN-52): a job calls `yield()` between its units (a record, a listener of a Bus
-- event, a row of the roster, a provider of the Action Center). yield() returns at once while the frame has room, and puts the
-- job off to the next frame when it has none. The checks are cheap (one clock read). yield() is only ever called by the job's
-- own code, never from inside a pcall of it (Lua 5.1 cannot yield across one): a function that may yield takes `yield` as an
-- argument, and every other caller passes nothing.
--
-- opts:
--   key       one waiting job per key: a newer one replaces the function of the one that waits (the latest summary of a
--             sender, one rebuild of the roster); a job already started is not replaced, the new one waits behind it
--   urgent    run now and whole, whatever the cap (what was handled at once before: the presence reply, short-lived sets)
--   instance  work the raid needs inside an instance (SPEC-02 §4.8): it runs there too, under the normal cap
--   always    work that security needs (M39.2, ADR 0062): in an instance and in combat too, there with the library's smaller limit
--   onStart   called when the job starts (it no longer waits); onDrop when it is left out (a full queue)
-- Run returns "done" (ran whole now), "started" (ran in part now, the rest waits), "queued", "replaced", "dropped" or
-- "paused" (the overload guard of Core/Perf.lua has paused Accord: nothing runs; SYN-54, #623).
local ADDON_NAME, ns = ...
ns = ns or {}
local Executor = {}
ns.Executor, ns.modules = Executor, ns.modules or {}
ns.modules.Executor = Executor

local type, pairs, ipairs, pcall, min, max, sort = type, pairs, ipairs, pcall, math.min, math.max, table.sort

Executor.CAP = 2               -- ms of job time per frame out of combat (SYN-51: the starting point)
Executor.CAP_MIN, Executor.CAP_MAX = 0.5, 4   -- what /accord debug cap accepts: 4 is the library's limit for all the addons together
Executor.FIGHT = 1             -- the library's limit in combat, for the `always` jobs of all the addons together
Executor.MAX = 300             -- jobs waiting in one queue; a new one past it is left out and counted. For an `always` job twice as many: a fight fills it
Executor.TOP = 12              -- labels listed in /accord debug

local PRIORITY = { write = 3, check = 2, receive = 1 }

-- A job: { queue, label, fn, key, onStart, onDrop, at, priority, group, started, parts, measured }. For the library it is the key,
-- which no other job has, and the options. `group` is OUTSIDE, or nil for an `instance` or `always` job, `combat` true for an `always` one.
local OUTSIDE = "outside"      -- the group that is paused in an instance: its jobs cost no frame anything while they wait
local jobs                     -- the library's object; nil without the library
local live = {}                -- the jobs that have not ended, as a set
local count = { write = 0, check = 0, receive = 0 }   -- how many of them, by queue
local byKey = {}               -- key -> the job that waits under it
local current                  -- the job whose slice runs now
local inside = false           -- in an instance; an event changes it
local stats

local function newStats()
	return { jobs = 0, inline = 0, queued = 0, replaced = 0, dropped = 0, urgent = 0, steps = 0, errors = 0,
		worst = 0, overCap = 0, slow = 0, waitWorst = 0, peak = { write = 0, check = 0, receive = 0 }, byLabel = {} }
end
stats = newStats()

local function compat() return ns.Compat end
local function clock()
	local f = debugprofilestop
	return type(f) == "function" and f() or 0
end
local function now()
	local C = compat()
	return C and C.Now() or 0
end

local function paused() return ns.Perf ~= nil and ns.Perf.Paused() end

local function labelStats(label)
	local s = stats.byLabel[label]
	if not s then s = { jobs = 0, steps = 0, total = 0, worst = 0 } stats.byLabel[label] = s end
	return s
end

local function enter(job)
	live[job] = true
	count[job.queue] = count[job.queue] + 1
end

local function leave(job)
	if not live[job] then return end
	live[job] = nil
	count[job.queue] = count[job.queue] - 1
end

---------------------------------------------------------------------------------------------------------------------
-- What the library calls
---------------------------------------------------------------------------------------------------------------------
-- hold: nothing works once the overload guard has paused Accord. What waits for the end of an instance is in a paused group.
local function hold() return paused() end

local function beginSlice(job)
	current, job.parts = job, nil
	job.measured = ns.Perf and ns.Perf.Start("exec", job.label)
end

-- onMeasure: a slice of `job` took `ms`.
local function endSlice(ms, job)
	current = nil
	local Perf = ns.Perf
	if job.measured then Perf.Stop("exec", job.label, job.measured) end
	stats.steps = stats.steps + 1
	if ms > stats.worst then stats.worst = ms end
	if ms > Executor.CAP then stats.overCap = stats.overCap + 1 end
	if ms > (Perf and Perf.SLOW or 16) then stats.slow = stats.slow + 1 end
	local ls = labelStats(job.label)
	ls.steps, ls.total = ls.steps + 1, ls.total + ms
	if ms > ls.worst then
		ls.worst, ls.part, ls.partMs = ms, nil, nil
		for name, took in pairs(job.parts or {}) do
			if not ls.partMs or took > ls.partMs then ls.part, ls.partMs = name, took end
		end
	end
end

local function tellReport(err)
	stats.errors = stats.errors + 1
	if ns.Diagnostics and ns.Diagnostics.Capture then pcall(ns.Diagnostics.Capture, err) end
end

-- onError: the library tells the game's error handler. A mistake with `yield` comes here too and does not end the job.
local function onError(err, job)
	tellReport(err)
	if not jobs:Waiting(job) then leave(job) end
end

-- What runs for a job: its own function, between the accounts of its beginning and of its end.
local function bodyOf(job)
	return function(yield)
		job.started = true
		stats.waitWorst = max(stats.waitWorst, now() - job.at)
		if job.key and byKey[job.key] == job then byKey[job.key] = nil end
		if job.onStart then pcall(job.onStart) end
		beginSlice(job)
		job.fn(function()
			yield()
			if current ~= job then beginSlice(job) end   -- it gave way, and this is another slice
		end)
		stats.jobs = stats.jobs + 1
		local ls = labelStats(job.label)
		ls.jobs = ls.jobs + 1
		leave(job)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What the addon calls
---------------------------------------------------------------------------------------------------------------------
local function noYield() end

-- Whole and now: what is urgent, and everything where the library is missing (its file came with an update, and the game was not
-- started again). It may run inside another job, whose slice goes on after it.
local function runWhole(job)
	local outer, at = current, clock()
	local ok, err = pcall(bodyOf(job), noYield)
	endSlice(clock() - at, job)
	current = outer
	leave(job)
	if not ok then
		tellReport(err)
		if type(geterrorhandler) == "function" then pcall(function() geterrorhandler()(err) end) end
	end
	return "done"
end

function Executor:Run(queue, label, fn, opts)
	if type(fn) ~= "function" then return "dropped" end
	if not PRIORITY[queue] then queue = "write" end
	opts = opts or {}
	if paused() then return "paused" end
	local job = { queue = queue, label = type(label) == "string" and label or "?", fn = fn, key = opts.key,
		onStart = opts.onStart, onDrop = opts.onDrop, at = now(), priority = PRIORITY[queue],
		group = not (opts.instance or opts.always) and OUTSIDE or nil, combat = opts.always and true or nil }
	if opts.urgent then   -- what was handled at once before M25.2
		stats.urgent = stats.urgent + 1
		job.key = nil
		return runWhole(job)
	end
	local old = job.key and byKey[job.key]
	if old then
		old.fn, old.label = job.fn, job.label
		stats.replaced = stats.replaced + 1
		return "replaced"
	end
	if job.key then byKey[job.key] = job end
	enter(job)
	if not (jobs and jobs:Run(bodyOf(job), job, job)) then return runWhole(job) end
	if job.started then stats.inline = stats.inline + 1 end
	if not live[job] then return "done" end
	if not job.started and count[queue] > Executor.MAX * (job.combat and 2 or 1) then
		jobs:Cancel(job)
		leave(job)
		if job.key then byKey[job.key] = nil end
		stats.dropped = stats.dropped + 1
		if job.onDrop then pcall(job.onDrop) end
		return "dropped"
	end
	if count[queue] > stats.peak[queue] then stats.peak[queue] = count[queue] end
	if job.started then return "started" end
	stats.queued = stats.queued + 1
	return "queued"
end

-- The running job says whose work `ms` of this slice was (a provider of the Action Center): the part that took most of
-- the job's longest step is named in /accord debug (#686). A fixed word or an id, never a name of a player.
function Executor:Part(name, ms)
	local job = current
	if not job or type(name) ~= "string" or type(ms) ~= "number" then return end
	job.parts = job.parts or {}
	job.parts[name] = (job.parts[name] or 0) + ms
end

-- True while a job waits under `key` (not started yet).
function Executor:Waiting(key) return byKey[key] ~= nil end

-- The jobs of `queue` not finished yet (all queues when nil).
function Executor:Count(queue)
	if queue then return count[queue] or 0 end
	return count.write + count.check + count.receive
end

-- The cap now, in ms (in combat for the `always` jobs, the others wait), and whether only the `instance` and `always` jobs may run.
function Executor:Cap()
	local C = compat()
	if C and C.InCombat() then return Executor.FIGHT, inside end
	return Executor.CAP, inside
end

-- /accord debug cap <ms>: the cap out of combat for this session, held between CAP_MIN and CAP_MAX. Returns the value set, or nil
-- for a bad one.
function Executor:SetCap(ms)
	ms = tonumber(ms)
	if not ms or ms ~= ms then return nil end
	ms = max(Executor.CAP_MIN, min(Executor.CAP_MAX, ms))
	Executor.CAP = ms
	if jobs then jobs:SetMaxMs(ms) end
	return ms
end

-- Leaves out every waiting job (onDrop is called for each one not started).
function Executor:Clear()
	local left = live
	live, byKey, count = {}, {}, { write = 0, check = 0, receive = 0 }
	for job in pairs(left) do
		if jobs then jobs:Cancel(job) end
		if not job.started and job.onDrop then pcall(job.onDrop) end
	end
end

function Executor:Reset()
	self:Clear()
	stats = newStats()
end

function Executor:Stats() return stats end

-- Counts and labels only: never a name.
function Executor:DebugLines()
	local lines = {
		("Executor (SPEC-28 §8): cap %.1f ms per frame now (out of combat %.1f; in combat %.1f and only for security, in an instance only for the instance work and security), under the %.1f ms of all the addons that use the shared library; /accord debug cap <ms> changes it"):format(
			(self:Cap()), Executor.CAP, Executor.FIGHT, Executor.CAP_MAX),
		("  jobs done %d (%d at once, %d waited, %d replaced by a newer one, %d left out, %d urgent), %d step(s), %d error(s)"):format(
			stats.jobs, stats.inline, stats.queued, stats.replaced, stats.dropped, stats.urgent, stats.steps, stats.errors),
		("  waiting now: write %d, check %d, receive %d; peak %d, %d, %d; longest wait %.1f s"):format(count.write, count.check,
			count.receive, stats.peak.write, stats.peak.check, stats.peak.receive, stats.waitWorst),
		("  worst step %.1f ms; steps over the cap %d; over %d ms %d"):format(stats.worst, stats.overCap,
			ns.Perf and ns.Perf.SLOW or 16, stats.slow),
	}
	local list = {}
	for label, s in pairs(stats.byLabel) do list[#list + 1] = { label = label, s = s } end
	sort(list, function(a, b)
		if a.s.total ~= b.s.total then return a.s.total > b.s.total end
		return a.label < b.label
	end)
	for i, e in ipairs(list) do
		-- past TOP only a job that names its parts: the Action Center is always there
		if i <= Executor.TOP or e.s.part then
			lines[#lines + 1] = ("  %s: %d job(s), %d step(s), %.1f ms in all, worst step %.1f ms%s"):format(e.label, e.s.jobs,
				e.s.steps, e.s.total, e.s.worst, e.s.part and (" (%s %.1f ms)"):format(e.s.part, e.s.partMs) or "")
		end
	end
	return lines
end

do
	local lib = LibStub and LibStub("AzerothLib-Jobs-1.0", true)
	jobs = lib and lib:New(ADDON_NAME, { maxMs = Executor.CAP, hold = hold, onError = onError, onMeasure = endSlice })
end

if ns.addon then
	ns.addon.Executor = Executor
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Executor", function() return Executor:DebugLines() end) end
	-- an instance is entered and left through a loading screen (as in Net/Sync.lua)
	ns.EmbedEvents(Executor)
	local function look()
		inside = compat().InInstance()
		if jobs then jobs:SetPaused(OUTSIDE, inside) end
	end
	Executor:RegisterEvent("PLAYER_ENTERING_WORLD", look)
	Executor:RegisterEvent("ZONE_CHANGED_NEW_AREA", look)
	look()   -- a /reload inside one
end
