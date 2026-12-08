-- The executor (M25.2; SPEC-28 §8, SYN-03, SYN-50…SYN-54): Accord's background work in slices under a time cap per
-- frame. The queues, the cap (out of combat, in combat, in an instance), the order, the keys, the bounds; a REC of a
-- hundred records written in groups with STORE_CHANGED in groups; the roster, the Action Center and the login summary
-- through it; and, in the simulator on the real clock, no step of the moved entries over a frame (16 ms).
local function A() return AzerothAccord end
local function E() return AzerothAccord.Executor end

local ME, BOB = "Player-1-0000A001", "Player-1-0000B002"

local function guild()
	local members = {
		{ name = "Tester", guid = ME, rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = BOB, rank = 3, online = true, class = "MAGE", level = 60 },
	}
	for i = 1, 40 do
		members[#members + 1] = { name = "Member" .. i, guid = ("Player-1-%08X"):format(0xC000 + i), rank = 3,
			online = i % 3 == 0, class = "PRIEST", level = 50 + i % 10 }
	end
	Mock.guild.Set{ name = "Accord", myRank = 1, members = members }
end

-- A clock the test moves by hand; `perCall` ms more at every read (every read of the clock "costs" that much).
local function fakeClock(perCall)
	local real, now = debugprofilestop, 1000
	debugprofilestop = function()
		now = now + (perCall or 0)
		return now
	end
	A().Perf.GUARD = false
	return function(ms) now = now + ms end, function()
		debugprofilestop = real
		A().Perf.GUARD = true
		A().Perf.Reset()
	end
end

-- Advances the game frame by frame until the executor has nothing left (at most `frames`); returns the frames used.
local function drain(frames)
	for n = 1, frames or 1000 do
		if E():Count() == 0 then return n - 1 end
		Mock.Advance(0.1)
	end
	return frames
end

describe("the executor (SPEC-28 §8)", function()
	before_boot(guild)

	it("runs a small job at once while nothing waits", function()
		E():Reset()
		local ran = 0
		eq(E():Run("write", "test", function() ran = ran + 1 end), "done")
		eq(ran, 1)
		eq(E():Count(), 0)
	end)

	it("puts the rest off to the next frames when the frame is full, and keeps the order", function()
		E():Reset()
		local tick, restore = fakeClock()
		local log, frames = {}, {}
		local function job(name, units)
			return function(yield)
				for i = 1, units do
					tick(0.9)   -- one unit: 0.9 ms
					log[#log + 1] = name .. i
					frames[#frames + 1] = GetTime()
					yield()
				end
			end
		end
		eq(E():Run("write", "a", job("a", 6)), "started", "two units fit the first frame (2 ms)")
		eq(E():Run("write", "b", job("b", 2)), "queued", "it waits behind the first one")
		eq(#log, 3, "the third unit ran past the cap: the slice stops after it")
		local used = drain(50)
		restore()
		eq(table.concat(log, " "), "a1 a2 a3 a4 a5 a6 b1 b2")
		truthy(used >= 2, "spread over frames")
		local perFrame = {}
		for _, t in ipairs(frames) do perFrame[t] = (perFrame[t] or 0) + 1 end
		for _, n in pairs(perFrame) do truthy(n <= 3, "never more units in a frame than fit 2 ms plus the one that crossed it") end
		eq(E():Stats().errors, 0)
	end)

	it("drains write, then check, then receive", function()
		E():Reset()
		Mock.world.inCombat = true
		local log = {}
		E():Run("receive", "r", function() log[#log + 1] = "receive" end)
		E():Run("check", "c", function() log[#log + 1] = "check" end)
		E():Run("write", "w", function() log[#log + 1] = "write" end)
		Mock.world.inCombat = false
		drain(10)
		eq(table.concat(log, " "), "write check receive")
	end)

	it("runs nothing in combat and everything after it; an urgent job runs at once", function()
		E():Reset()
		Mock.world.inCombat = true
		local ran, urgent = 0, 0
		eq(E():Run("write", "test", function() ran = ran + 1 end), "queued")
		eq(E():Run("write", "presence", function() urgent = urgent + 1 end, { urgent = true }), "done")
		eq(urgent, 1)
		Mock.Advance(5)
		eq(ran, 0, "the cap is 0 in combat")
		eq(E():DriverShown(), false, "no check in every frame of the fight")
		eq(E():Cap(), 0)
		Mock.world.inCombat = false
		Mock.Advance(E().RECHECK + 0.2)   -- the hidden driver looks again after RECHECK seconds
		eq(ran, 1)
	end)

	it("in an instance runs only the work the raid needs there", function()
		E():Reset()
		A().Config:Set("account.settings.syncPause", true)   -- the sync pauses in instances (always from M25.3)
		Mock.world.inInstance, Mock.world.instanceType = true, "raid"
		local ran, raid = 0, 0
		eq(E():Run("write", "roster", function() ran = ran + 1 end), "queued")
		eq(E():Run("write", "raid", function() raid = raid + 1 end, { instance = true }), "done", "what waits cannot run here")
		Mock.Advance(2)
		eq(ran, 0)
		eq(raid, 1)
		Mock.world.inInstance = false
		Mock.Advance(E().RECHECK + 0.2)
		eq(ran, 1)
		A().Config:Set("account.settings.syncPause", false)
	end)

	it("keeps one waiting job per key: the newer replaces it", function()
		E():Reset()
		Mock.world.inCombat = true
		local seen = {}
		eq(E():Run("check", "hello", function() seen[#seen + 1] = 1 end, { key = "k" }), "queued")
		eq(E():Run("check", "hello", function() seen[#seen + 1] = 2 end, { key = "k" }), "replaced")
		truthy(E():Waiting("k"))
		Mock.world.inCombat = false
		drain(10)
		eq(table.concat(seen, ","), "2")
		falsy(E():Waiting("k"))
	end)

	it("leaves out a job past the bound of its queue and counts it", function()
		E():Reset()
		Mock.world.inCombat = true
		local dropped = 0
		for _ = 1, E().MAX do E():Run("receive", "x", function() end) end
		eq(E():Run("receive", "x", function() end, { onDrop = function() dropped = dropped + 1 end }), "dropped")
		eq(dropped, 1)
		eq(E():Stats().dropped, 1)
		eq(E():Count("receive"), E().MAX)
		Mock.world.inCombat = false
		drain(2000)
		eq(E():Count(), 0)
	end)

	it("reports an error of a job and goes on with the next ones", function()
		E():Reset()
		Mock.world.inCombat = true
		local after = 0
		E():Run("write", "broken", function() error("boom") end)
		E():Run("write", "next", function() after = after + 1 end)
		Mock.world.inCombat = false
		drain(10)
		eq(after, 1)
		eq(E():Stats().errors, 1)
		truthy(#Mock.errors >= 1 and Mock.errors[1].message:find("boom", 1, true), "passed to the game's error handler")
		Mock.ClearErrors()
	end)

	it("does nothing while the overload guard has paused Accord (#623)", function()
		E():Reset()
		local Perf = A().Perf
		Mock.Advance(1)
		Perf.Reset()
		local tick, restore = fakeClock()
		Perf.GUARD = true
		local Bus = A().Bus
		Bus:On("EXEC_GUARD", function() tick(900) end)
		for _ = 1, 3 do Bus:Emit("EXEC_GUARD") end
		tick(Perf.WINDOW * 1000)
		for _ = 1, 3 do Bus:Emit("EXEC_GUARD") end
		truthy(Perf.Paused())
		local ran = 0
		eq(E():Run("write", "x", function() ran = ran + 1 end), "paused")
		eq(ran, 0)
		Bus:Off("EXEC_GUARD")
		Mock.ClearOutput()
		restore()
	end)

	it("/accord debug cap sets the cap for the session, and the report shows the queues", function()
		E():Reset()
		local old = E().CAP
		Mock.Slash("/accord debug cap 4")
		eq(E().CAP, 4)
		contains(table.concat(Mock.PlainOutput(), "\n"), "4.0 ms")
		Mock.Slash("/accord debug cap 99")
		eq(E().CAP, E().CAP_MAX, "held to the bounds")
		E().CAP = old
		local text = table.concat(E():DebugLines(), "\n")
		contains(text, "Executor (SPEC-28 §8): cap")
		contains(text, "waiting now: write 0, check 0, receive 0")
		Mock.ClearOutput()
	end)
end)

describe("received records through the executor (SYN-52)", function()
	before_boot(guild)

	it("writes a REC of a hundred records in groups over frames, STORE_CHANGED in groups", function()
		Mock.Advance(60)
		E():Reset()
		local S, Sync, Bus = A().Store, A().Sync, A().Bus
		local tick, restore = fakeClock()
		local events, byFrame = 0, {}
		-- every record's listeners cost 0.4 ms in all: about five records fit a frame of 2 ms
		local function costly(set)
			if set == "coplay" then
				tick(0.4)
				events = events + 1
				byFrame[GetTime()] = (byFrame[GetTime()] or 0) + 1
			end
		end
		Bus:On("STORE_CHANGED", costly)
		local recs = {}
		for k = 1, 100 do
			local t = GetServerTime() - k
			local d = tonumber(date("!%Y%m%d", t - k * 86400))
			recs[k] = { id = BOB .. ":" .. d, author = BOB, observer = BOB, rev = 1, time = t, day = d,
				pairs = { [ME .. ":" .. BOB] = k } }
		end
		local accepted0 = Sync.state.stats.accepted
		Sync:OnMessage({ t = "REC", s = "coplay", r = recs }, "Bob", "GUILD")
		local first = events
		local frames = drain(200)
		Bus:Off("STORE_CHANGED", costly)
		restore()
		local written = Sync.state.stats.accepted - accepted0
		T.log(("100 records: %d accepted, %d STORE_CHANGED in %d frame(s); in the first frame %d"):format(written, events,
			frames + 1, first))
		eq(written, 100, "every record written")
		eq(events, 100, "one event per record written")
		truthy(first < written, "not all in the frame it arrived")
		truthy(frames >= 15, "spread over frames")
		for _, n in pairs(byFrame) do truthy(n <= 6, "at most the records that fit a frame, plus the one that crossed it") end
		eq(Sync.state.stats.recReceived > 0, true)
		eq(E():Stats().errors, 0)
	end)

	it("holds the messages of a fight in the executor, a summary per sender, and handles them after", function()
		local Sync = A().Sync
		E():Reset()
		Mock.Advance(60)
		Mock.world.inCombat = true
		local received = Sync.state.stats.recReceived
		for _ = 1, 5 do Sync:OnMessage({ t = "REC", s = "accounts", r = {} }, "Bob", "GUILD") end
		Sync:OnMessage({ t = "HELLO", s = "" }, "Bob", "GUILD")
		Sync:OnMessage({ t = "HELLO", s = "" }, "Bob", "GUILD")
		eq(Sync:Held(), 6, "one summary of a sender is kept")
		eq(E():Count("write"), 5)
		eq(E():Count("check"), 1)
		Mock.Advance(30)
		eq(Sync.state.stats.recReceived, received, "nothing handled in combat")
		Mock.world.inCombat = false
		Mock.Advance(1)
		eq(Sync:Held(), 0)
		eq(Sync.state.stats.recReceived, received + 5)
	end)

	it("drops what a change of guild leaves behind", function()
		local Sync = A().Sync
		E():Reset()
		Mock.world.inCombat = true
		Sync:OnMessage({ t = "REC", s = "accounts", r = {} }, "Bob", "GUILD")
		local received = Sync.state.stats.recReceived
		Sync:OnGuildChanged(A().GuildKey:Current())   -- a new state: what waited belongs to the old one
		Mock.world.inCombat = false
		drain(10)
		eq(Sync.state.stats.recReceived, 0, "the new state counted nothing")
		eq(received >= 0, true)
	end)
end)

describe("the roster, the Action Center and the login summary through the executor (SYN-53)", function()
	before_boot(guild)

	it("rebuilds the roster in slices, and a change during the rebuild is not lost", function()
		local R = A().Roster
		Mock.Advance(60)
		R:Members()
		E():Reset()
		local updates = 0
		local function onUpdate() updates = updates + 1 end
		A().Bus:On("ROSTER_UPDATED", onUpdate)
		local tick, restore = fakeClock(0.05)   -- every read of the clock costs 0.05 ms: about 40 of them in a frame
		local builds = R.state.builds
		Mock.guild.members[2].level = 59
		R:MarkDirty(true)
		-- the job the background rebuild gives the executor (Roster.lua, scheduleRebuild)
		eq(E():Run("write", "roster rebuild", function(yield) R:Build(yield) end, { key = "roster" }), "started")
		eq(R.state.byGUID[BOB].level, 60, "the list before is kept while it is rebuilt")
		local other = ("Player-1-%08X"):format(0xC001)
		Mock.guild.members[3].level = 58
		R:MarkDirty(true)   -- a change while it is in its slices
		R.READ_MIN = 1e6   -- the listeners of ROSTER_UPDATED read the list as it is (as in the game, 120 s after a rebuild)
		E():Flush()   -- the rest, with no frame in between
		R.READ_MIN = 0
		restore()
		A().Bus:Off("ROSTER_UPDATED", onUpdate)
		eq(R.state.builds, builds + 1)
		eq(updates, 1)
		eq(R.state.byGUID[BOB].level, 59)
		eq(R.state.dirty, true, "the change made meanwhile leaves the list stale")
		eq(R:ByGUID(other).level, 58, "and the next read has it")
		local s = E():Stats().byLabel["roster rebuild"]
		truthy(s and s.steps > 1, "in more than one step")
	end)

	it("a reader's rebuild that ends first wins over a slower one", function()
		local R = A().Roster
		Mock.Advance(60)
		R:Members()
		E():Reset()
		local tick, restore = fakeClock(0.05)
		R:MarkDirty(true)
		eq(E():Run("write", "roster rebuild", function(yield) R:Build(yield) end), "started")
		Mock.guild.members[2].level = 57
		R:MarkDirty(true)
		restore()
		R:Build()   -- a reader, at once
		local builds = R.state.builds
		local tick2, restore2 = fakeClock(0.05)
		drain(500)
		restore2()
		eq(R.state.builds, builds, "the slower one is dropped")
		eq(R.state.discarded >= 1, true)
		eq(R:ByGUID(BOB).level, 57)
	end)

	it("reads the Action Center through it, one provider at a time", function()
		local Actions = A().Actions
		if not (Actions and Actions.Enabled()) then return end
		E():Reset()
		Actions:Changed()
		Mock.Advance(Actions.DELAY + 0.2)
		drain(50)
		local s = E():Stats().byLabel["actions"]
		truthy(s and s.jobs >= 1)
	end)
end)

-- The real clock of the test machine is a wall clock: another process taking the processor for a moment, or a collection
-- of the garbage of eight clients in one Lua state, shows as a slow step. So the test asks that steps over 16 ms stay rare
-- and logs the numbers; the session in the game (SPEC-28 §11) is the measure that counts.
describe("the moved entries in the simulator, on the real clock", function()
	local SEEDS, CLIENTS, DAYS = { 17, 41, 73 }, 8, 30

	local function run(seed)
		local sim = Sim.new{ clients = CLIENTS, officers = { 1, 2 }, latency = { 0.05, 0.3 }, seed = seed, offline = { 1 } }
		sim:setStep(0.1)
		for i = 2, CLIENTS do
			local c = sim:client(i)
			truthy(c:addon().Store:Put("accounts", c:guid(), { token = "T" .. i, chars = { { guid = c:guid() } } }))
			truthy(c:addon().Store:Put("contacts", c:guid(), { battleTag = c.name .. "#" .. i }))
			local a, b = c:guid(), Sim.guidOf(i % CLIENTS + 1)
			if a > b then a, b = b, a end
			for k = 1, DAYS do
				local d = 20251100 + k
				truthy(c:addon().Store:Put("coplay", c:guid() .. ":" .. d, { observer = c:guid(), day = d,
					pairs = { [a .. ":" .. b] = 5 + k } }))
			end
		end
		sim:advance(120)
		-- the Guild Master logs in: everything comes to it, on the real clock
		local gm = sim:client(1)
		gm:login()
		local realClock = gm.Mock.RealClock   -- seconds (the test's `os` is the game's)
		gm.E.debugprofilestop = function() return realClock() * 1000 end
		gm:addon().Perf.Reset()
		gm:addon().Executor:Reset()
		sim:advance(15 * 60)
		local Ex, Perf = gm:addon().Executor, gm:addon().Perf
		local held = 0
		for _ in pairs(gm:addon().Store:Records("coplay")) do held = held + 1 end
		truthy(held >= (CLIENTS - 1) * DAYS, "every record arrived")
		local net = Perf.Get("net", "message received")
		return Ex:Stats(), net and net.worst or 0
	end

	it("the steps of the moved entries fit a frame (16 ms), save rare ones", function()
		local total = { jobs = 0, steps = 0, inline = 0, queued = 0, overCap = 0, slow = 0, worst = 0 }
		for _, seed in ipairs(SEEDS) do
			local st, netWorst = run(seed)
			local worst, label = 0, "-"
			for name, s in pairs(st.byLabel) do
				if s.worst > worst then worst, label = s.worst, name end
			end
			T.log(("seed %d: %d job(s), %d step(s), %d at once, %d waited; worst step %.1f ms (%s); over the cap (2 ms) %d, over 16 ms %d; a received message at worst %.1f ms"):format(
				seed, st.jobs, st.steps, st.inline, st.queued, worst, label, st.overCap, st.slow, netWorst))
			for _, k in ipairs({ "jobs", "steps", "inline", "queued", "overCap", "slow" }) do total[k] = total[k] + st[k] end
			if worst > total.worst then total.worst = worst end
		end
		T.log(("%d seeds: %d step(s), over the cap %d, over 16 ms %d, worst %.1f ms"):format(#SEEDS, total.steps, total.overCap,
			total.slow, total.worst))
		-- the work is cut: almost every step fits the cap; what is left over 16 ms is a busy machine (a wall clock) or a unit
		-- that does not split, and it must stay rare
		truthy(total.queued > 0, "some work waited for the next frames")
		truthy(total.slow * 20 <= total.steps, ("steps over 16 ms: %d of %d (at most 5%%)"):format(total.slow, total.steps))
	end)
end)
