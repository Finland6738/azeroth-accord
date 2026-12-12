-- Executor: Accord's background work in slices, under a time cap per frame (SPEC-28 §8, SYN-03, SYN-50…SYN-54; M25.2).
-- Lua 5.1.
--
-- Until M25.2 a received message, a rebuild of the roster or a read of the Action Center ran whole in the frame where it
-- arrived: the owner's measured evenings (SPEC-28 §1, §1.1) show calls of 30-110 ms, and the game charges a frame that is
-- already spent to whatever runs next (#618: the chat box parsing a slash command). Now that work goes through here:
--
--   Executor:Run(queue, label, function(yield) ... yield() ... end, opts)
--
-- Three queues (SYN-50): "receive" (received messages: requests), "check" (the comparison of summaries, later the
-- fingerprints of M25.4) and "write" (records written into the Store, and the modules told: the rebuild of the roster,
-- the Action Center, the login summary, a page redrawn after its data changed). One executor drains them, "write" first
-- (what was started is finished before new work starts), then "check", then "receive", in arrival order inside each.
--
-- The cap (SYN-51): CAP ms of job time per frame out of combat, 0 in combat and in an instance (where the sync pauses,
-- SPEC-02 §4.8); `/accord debug cap <ms>` changes it for the session, and /accord debug says how the queues did. A job
-- runs at once, in the frame it was given, while nothing waits and the frame still has room (so a single small message
-- costs no frame of delay; in an instance, while no instance job waits); else it waits for the next frames. Each frame, the executor resumes the first job while the
-- frame's job time is under the cap.
--
-- A unit of work fits the cap on its own (SYN-52): a job is a coroutine, and it calls `yield()` between its units (a
-- record, a listener of a Bus event, a row of the roster, a provider of the Action Center). yield() returns at once while
-- the frame has room, and puts the job off to the next frame when it has none. The checks are cheap (one clock read).
-- yield() is only ever called by the job's own code, never from inside a pcall of it (Lua 5.1 cannot yield across one):
-- a function that may yield takes `yield` as an argument, and every other caller passes nothing.
--
-- opts:
--   key       one waiting job per key: a newer one replaces the function of the one that waits (the latest summary of a
--             sender, one rebuild of the roster); a job already started is not replaced, the new one waits behind it
--   urgent    run now and whole, whatever the cap (what was handled at once before: the presence reply, short-lived sets)
--   instance  work the raid needs inside an instance (SPEC-02 §4.8): it runs there too, under the normal cap
--   onStart   called when the job starts (it no longer waits); onDrop when it is left out (a full queue)
-- Run returns "done" (ran whole now), "started" (ran in part now, the rest waits), "queued", "replaced", "dropped" or
-- "paused" (the overload guard of Core/Perf.lua has paused Accord: nothing runs; SYN-54, #623).
local ADDON_NAME, ns = ...
ns = ns or {}
local Executor = {}
ns.Executor, ns.modules = Executor, ns.modules or {}
ns.modules.Executor = Executor

local type, pairs, ipairs, tostring, min, max = type, pairs, ipairs, tostring, math.min, math.max
local create, resume, status, running, yieldCo = coroutine.create, coroutine.resume, coroutine.status, coroutine.running, coroutine.yield
local tremove, sort = table.remove, table.sort

Executor.CAP = 2               -- ms of job time per frame out of combat (SYN-51: the starting point)
Executor.CAP_COMBAT = 0        -- in combat nothing waits its turn here
Executor.CAP_INSTANCE = 0      -- in an instance only the `instance` jobs run, under CAP
Executor.CAP_MIN, Executor.CAP_MAX = 0.5, 16   -- what /accord debug cap accepts
Executor.ORDER = { "write", "check", "receive" }
Executor.MAX = 300             -- jobs waiting in one queue; a new one past it is left out and counted
Executor.TOP = 12              -- labels listed in /accord debug

local queues = { write = {}, check = {}, receive = {} }
local byKey = {}               -- key -> the job that waits under it
local current                  -- the job running now
local frameAt, spent = nil, 0  -- the frame (GetTime: the same value for the whole frame) and the job time spent in it
local sliceAt, sliceBase = 0, 0
local driver                   -- the frame whose OnUpdate drains the queues; shown only while something waits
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

-- The cap now, in ms, and whether only the `instance` jobs may run.
function Executor:Cap()
	local C = compat()
	if C and C.InCombat() then return Executor.CAP_COMBAT, false end
	if C and C.InInstance() then
		return Executor.CAP_INSTANCE > 0 and Executor.CAP_INSTANCE or Executor.CAP, true
	end
	return Executor.CAP, false
end

-- /accord debug cap <ms>: the cap out of combat for this session. Returns the value set, or nil for a bad one.
function Executor:SetCap(ms)
	ms = tonumber(ms)
	if not ms or ms ~= ms then return nil end
	ms = max(Executor.CAP_MIN, min(Executor.CAP_MAX, ms))
	Executor.CAP = ms
	return ms
end

local function newFrame()
	local t = now()
	if t ~= frameAt then frameAt, spent = t, 0 end
end

local function labelStats(label)
	local s = stats.byLabel[label]
	if not s then s = { jobs = 0, steps = 0, total = 0, worst = 0 } stats.byLabel[label] = s end
	return s
end

local function report(err)
	stats.errors = stats.errors + 1
	if ns.Diagnostics and ns.Diagnostics.Capture then pcall(ns.Diagnostics.Capture, err) end
	if type(geterrorhandler) == "function" then pcall(function() geterrorhandler()(err) end) end
end

local function waiting()
	for _, name in ipairs(Executor.ORDER) do
		if #queues[name] > 0 then return true end
	end
	return false
end

local function showDriver()
	if driver and not driver:IsShown() then driver:Show() end
end

-- The job's yield: back to the executor when the frame's job time reached the cap, else nothing.
local function yieldFor(job)
	return function()
		if running() ~= job.co or job.whole then return end
		local cap = job.cap or 0
		if sliceBase + (clock() - sliceAt) >= cap then yieldCo() end
	end
end

-- One slice of `job`: resumes it until it yields or ends. Returns true when the job is over (done or failed).
local function step(job, cap)
	if not job.co then
		job.co = create(job.fn)
		job.yield = yieldFor(job)
		job.startedAt = now()
		local waited = job.startedAt - (job.at or job.startedAt)
		if waited > stats.waitWorst then stats.waitWorst = waited end
		if job.key and byKey[job.key] == job then byKey[job.key] = nil end
		if job.onStart then pcall(job.onStart) end
	end
	job.cap, job.parts = cap, nil
	local Perf = ns.Perf
	local started = Perf and Perf.Start("exec", job.label)
	-- an urgent job may run inside another one (a listener of a record that is written): the outer slice is put back
	local outer, outerAt, outerBase = current, sliceAt, sliceBase
	sliceAt, sliceBase = clock(), spent
	current = job
	local ok, err = resume(job.co, job.yield)
	current = outer
	local ms = clock() - sliceAt
	sliceAt, sliceBase = outerAt, outerBase
	if started then Perf.Stop("exec", job.label, started) end
	if not outer then spent = spent + ms end   -- inside another job its time is counted in that one's slice
	stats.steps = stats.steps + 1
	if ms > stats.worst then stats.worst = ms end
	if ms > cap then stats.overCap = stats.overCap + 1 end
	if ms > (Perf and Perf.SLOW or 16) then stats.slow = stats.slow + 1 end
	local ls = labelStats(job.label)
	ls.steps, ls.total = ls.steps + 1, ls.total + ms
	if ms > ls.worst then
		ls.worst, ls.part, ls.partMs = ms, nil, nil
		for name, took in pairs(job.parts or {}) do
			if not ls.partMs or took > ls.partMs then ls.part, ls.partMs = name, took end
		end
	end
	if not ok then report(err) return true end
	if status(job.co) == "dead" then
		ls.jobs = ls.jobs + 1
		stats.jobs = stats.jobs + 1
		return true
	end
	return false
end

-- The running job says whose work `ms` of this slice was (a provider of the Action Center): the part that took most of
-- the job's longest step is named in /accord debug (#686). A fixed word or an id, never a name of a player.
function Executor:Part(name, ms)
	local job = current
	if not job or type(name) ~= "string" or type(ms) ~= "number" then return end
	job.parts = job.parts or {}
	job.parts[name] = (job.parts[name] or 0) + ms
end

-- The next job that may run now: the first of the first queue that has one (in an instance, of the `instance` jobs).
local function nextJob(instanceOnly)
	for _, name in ipairs(Executor.ORDER) do
		local q = queues[name]
		for i = 1, #q do
			local job = q[i]
			if not instanceOnly or job.instance then return job, q, i end
		end
	end
	return nil
end

-- While jobs wait that cannot run now (in combat, in an instance, Accord paused), the driver is hidden and looks again
-- every RECHECK seconds: a fight of ten minutes costs no check in each of its frames.
Executor.RECHECK = 0.5
local rechecking = false
local function recheckLater()
	if driver then driver:Hide() end
	if rechecking then return end
	local C = compat()
	rechecking = true
	if not (C and C.After and C.After(Executor.RECHECK, function()
		rechecking = false
		if waiting() and driver then driver:Show() end
	end)) then
		rechecking = false
		if driver then driver:Show() end   -- no timers: the frames check, as before
	end
end

-- Runs waiting jobs while the frame has room. The driver's OnUpdate calls it every frame something waits.
function Executor:Drain()
	if paused() then recheckLater() return 0 end
	local cap, instanceOnly = self:Cap()
	if cap <= 0 then recheckLater() return 0 end
	newFrame()
	local n = 0
	while spent < cap do
		local job, q, i = nextJob(instanceOnly)
		if not job then break end
		n = n + 1
		if step(job, cap) then tremove(q, i) end
	end
	if not waiting() then
		if driver then driver:Hide() end
	elseif not nextJob(instanceOnly) then
		recheckLater()
	end
	return n
end

local function enqueue(job, front)
	local q = queues[job.queue]
	if front then
		table.insert(q, 1, job)
	else
		q[#q + 1] = job
	end
	if #q > stats.peak[job.queue] then stats.peak[job.queue] = #q end
	showDriver()
end

function Executor:Run(queue, label, fn, opts)
	if type(fn) ~= "function" then return "dropped" end
	if not queues[queue] then queue = "write" end
	label = type(label) == "string" and label or "?"
	opts = opts or {}
	if paused() then return "paused" end
	if opts.urgent then   -- whole, now: what was handled at once before M25.2
		stats.urgent = stats.urgent + 1
		local job = { queue = queue, label = label, fn = fn, whole = true, onStart = opts.onStart }
		step(job, math.huge)
		return "done"
	end
	local key = opts.key
	local old = key and byKey[key]
	if old then
		old.fn, old.label = fn, label
		stats.replaced = stats.replaced + 1
		return "replaced"
	end
	local job = { queue = queue, label = label, fn = fn, key = key, instance = opts.instance == true,
		onStart = opts.onStart, onDrop = opts.onDrop, at = now() }
	-- at once while nothing waits and this frame still has room
	local cap, instanceOnly = self:Cap()
	if cap > 0 and not current and not nextJob(instanceOnly) and (job.instance or not instanceOnly) and not paused() then
		newFrame()
		if spent < cap then
			stats.inline = stats.inline + 1
			if step(job, cap) then return "done" end
			enqueue(job, true)
			return "started"
		end
	end
	if #queues[queue] >= Executor.MAX then
		stats.dropped = stats.dropped + 1
		if job.onDrop then pcall(job.onDrop) end
		return "dropped"
	end
	stats.queued = stats.queued + 1
	if key then byKey[key] = job end
	enqueue(job, false)
	return "queued"
end

-- True while the driver checks in every frame (the tests).
function Executor:DriverShown() return driver ~= nil and driver:IsShown() end

-- True while a job waits under `key` (not started yet).
function Executor:Waiting(key) return byKey[key] ~= nil end

-- The jobs of `queue` not finished yet (all queues when nil).
function Executor:Count(queue)
	if queue then return queues[queue] and #queues[queue] or 0 end
	local n = 0
	for _, name in ipairs(Executor.ORDER) do n = n + #queues[name] end
	return n
end

-- Runs everything now, whatever the cap (the tests; never in the game's frames).
function Executor:Flush()
	local guard = 0
	while waiting() and guard < 100000 do
		guard = guard + 1
		local job, q, i = nextJob(false)
		if step(job, math.huge) then tremove(q, i) end
	end
	if driver then driver:Hide() end
end

-- Leaves out every waiting job (onDrop is called for each one not started).
function Executor:Clear()
	for _, name in ipairs(Executor.ORDER) do
		local q = queues[name]
		queues[name] = {}
		for _, job in ipairs(q) do
			if not job.co and job.onDrop then pcall(job.onDrop) end
		end
	end
	byKey = {}
	if driver then driver:Hide() end
end

function Executor:Reset()
	self:Clear()
	stats = newStats()
	frameAt, spent = nil, 0
end

function Executor:Stats() return stats end

-- Counts and labels only: never a name.
function Executor:DebugLines()
	local cap = self:Cap()
	local lines = {
		("Executor (SPEC-28 §8): cap %.1f ms per frame now (out of combat %.1f, in combat %.1f, in an instance %s); /accord debug cap <ms> changes it"):format(
			cap, Executor.CAP, Executor.CAP_COMBAT, Executor.CAP_INSTANCE > 0 and ("%.1f"):format(Executor.CAP_INSTANCE) or "only the instance work"),
		("  jobs done %d (%d at once, %d waited, %d replaced by a newer one, %d left out, %d urgent), %d step(s), %d error(s)"):format(
			stats.jobs, stats.inline, stats.queued, stats.replaced, stats.dropped, stats.urgent, stats.steps, stats.errors),
		("  waiting now: write %d, check %d, receive %d; peak %d, %d, %d; longest wait %.1f s"):format(#queues.write,
			#queues.check, #queues.receive, stats.peak.write, stats.peak.check, stats.peak.receive, stats.waitWorst),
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

-- The driver: a frame of its own, shown only while something waits (an OnUpdate of a hidden frame costs nothing).
do
	local make = CreateFrame
	if type(make) == "function" then
		local ok, frame = pcall(make, "Frame")
		if ok and frame then
			driver = frame
			frame:Hide()
			frame:SetScript("OnUpdate", function() Executor:Drain() end)
		end
	end
end

if ns.addon then
	ns.addon.Executor = Executor
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Executor", function() return Executor:DebugLines() end) end
end
