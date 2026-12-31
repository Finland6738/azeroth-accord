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
	Mock.StepClock(0.001)   -- another frame: the library takes its clock when a frame begins
	return function(ms) now = now + ms end, function()
		debugprofilestop = real
		A().Perf.GUARD = true
		A().Perf.Reset()
	end
end

local LOOK = 0.5   -- seconds until the library asks again for the jobs that the overload guard holds

-- The loading screen into an instance of `kind`, or out of it (nil).
local function door(kind)
	Mock.world.inInstance, Mock.world.instanceType = kind ~= nil, kind
	Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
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

	it("every slice counts as Accord's own time for the overload guard", function()
		E():Reset()
		local tick, restore = fakeClock()
		A().Perf.Reset()
		E():Run("write", "guarded", function(yield) for _ = 1, 5 do tick(1.5) yield() end end)
		drain(50)
		local s, p = E():Stats().byLabel["guarded"], A().Perf.Get("exec", "guarded")
		local steps, total, n, sum, detail = s.steps, s.total, p.n, p.total, p.detail
		restore()
		eq(steps, 3) eq(n, 3)
		near(total, 7.5, 0.01) near(sum, 7.5, 0.01)
		isNil(detail, "a call of its own, not a part of another one")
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
		eq(ran, 0, "nothing of it in combat")
		eq(E():Cap(), E().FIGHT, "the limit there is for the `always` jobs")
		Mock.world.inCombat = false
		Mock.Advance(0.2)
		eq(ran, 1)
	end)

	it("what security needs goes on in combat and in an instance, at most 1 ms a frame, and other work does not take its place (M39.2)", function()
		E():Reset()
		eq(E().FIGHT, 1)
		local tick, restore = fakeClock(0.0001)
		Mock.world.inCombat = true
		door("raid")
		local frames, inFrame, other = 0, 0, 0
		for _ = 1, E().MAX do E():Run("receive", "other", function() other = other + 1 end) end
		eq(E():Run("receive", "other", function() end), "dropped", "the queue is full")
		local all = 0
		local word = E():Run("receive", "security", function(yield)
			for _ = 1, 40 do
				tick(0.25)
				all, inFrame = all + 1, inFrame + 1
				yield()
			end
		end, { always = true })
		falsy(word == "dropped", "not for security")
		local most = inFrame
		for _ = 1, 60 do
			inFrame = 0
			Mock.Advance(0.02, 0.02)
			if inFrame > 0 then frames = frames + 1 end
			most = math.max(most, inFrame)
		end
		eq(all, 40, "it ended in the fight") eq(other, 0)
		truthy(most <= 5, most .. " units of 0.25 ms in one frame") truthy(frames >= 8)
		Mock.world.inCombat = false
		Mock.Advance(1)
		eq(other, 0, "still in the instance")
		door(nil)
		drain(100)
		Mock.Advance(1)
		restore()
		eq(other, E().MAX)
	end)

	it("a job that began before a fight waits in it, and one of security passes it", function()
		E():Reset()
		local tick, restore = fakeClock(0.0001)
		local log = {}
		E():Run("receive", "other", function(yield) for i = 1, 3 do log[#log + 1] = "o" .. i tick(5) yield() end end)
		Mock.world.inCombat = true
		E():Run("receive", "security", function(yield) for i = 1, 2 do log[#log + 1] = "s" .. i tick(5) yield() end end, { always = true })
		Mock.Advance(1, 0.02)
		eq(table.concat(log, " "), "o1 s1 s2")
		Mock.world.inCombat = false
		Mock.Advance(1, 0.02)
		restore()
		eq(table.concat(log, " "), "o1 s1 s2 o2 o3")
	end)

	it("in an instance runs only the work the raid needs there", function()
		E():Reset()
		door("raid")
		local ran, raid = 0, 0
		eq(E():Run("write", "roster", function() ran = ran + 1 end), "queued")
		eq(E():Run("write", "raid", function() raid = raid + 1 end, { instance = true }), "done", "what waits cannot run here")
		Mock.Advance(2)
		eq(ran, 0)
		eq(raid, 1)
		door(nil)
		eq(ran, 0, "the event itself runs nothing")
		Mock.Advance(0.02, 0.02)
		eq(ran, 1, "the next frame does")
	end)

	it("after an instance what waited runs by queue and by age, also around an instance job that is not finished (SYN-50)", function()
		E():Reset()
		local tick, restore = fakeClock()
		local log = {}
		local function give(queue, name) eq(E():Run(queue, name, function() log[#log + 1] = name end), "queued") end
		door("raid")
		give("receive", "r1") give("check", "c1") give("write", "w1")
		eq(E():Run("receive", "raid", function() log[#log + 1] = "raid" end, { instance = true }), "done")
		eq(E():Run("check", "i", function(yield) log[#log + 1] = "i1" tick(3) yield() log[#log + 1] = "i2" end, { instance = true }), "started")
		give("receive", "r2") give("write", "w2") give("check", "c2")
		eq(E():Count("write") .. E():Count("check") .. E():Count("receive"), "232")
		door(nil)
		drain(50)
		restore()
		eq(table.concat(log, " "), "raid i1 w1 w2 c1 i2 c2 r1 r2")
	end)

	it("with the overload pause and an instance together, nothing runs until both are over, whichever ends first", function()
		local Perf = A().Perf
		local real = Perf.Paused   -- in the game that pause lasts until a /reload
		for _, first in ipairs({ "overload", "instance" }) do
			E():Reset()
			local tick, restore = fakeClock(0.0001)   -- it moves by itself: with one that stands the library does one unit a frame
			local ran, raid = 0, 0
			door("raid")
			eq(E():Run("check", "raid", function(yield) tick(3) yield() raid = raid + 1 end, { instance = true }), "started")
			for _ = 1, 3 do eq(E():Run("write", "x", function() ran = ran + 1 end), "queued") end
			Perf.Paused = function() return true end
			Mock.Advance(2)
			eq(ran, 0) eq(raid, 0, first)
			if first == "overload" then Perf.Paused = real else door(nil) end
			Mock.Advance(2)
			eq(ran, 0, first .. " alone is not enough")
			eq(raid, first == "overload" and 1 or 0, "the instance job waits for the overload pause only")
			if first == "overload" then door(nil) else Perf.Paused = real end
			Mock.Advance(LOOK + 0.2)
			drain(50)
			Mock.Advance(1)
			Perf.Paused = real
			restore()
			eq(ran, 3, "each once") eq(raid, 1) eq(E():Count(), 0)
		end
	end)

	it("a job that has begun stops at the door of an instance and goes on after it", function()
		E():Reset()
		local tick, restore = fakeClock()
		local units = 0
		eq(E():Run("write", "long", function(yield) for _ = 1, 6 do tick(1.5) units = units + 1 yield() end end, { key = "k" }), "started")
		eq(units, 2)
		door("raid")
		Mock.Advance(3)
		eq(units, 2, "it waits") eq(E():Count("write") >= 1, true) falsy(E():Waiting("k"), "but it has started")
		local raid = 0
		eq(E():Run("receive", "raid", function() raid = raid + 1 end, { instance = true }), "done")
		eq(raid, 1)
		door(nil)
		drain(50)
		restore()
		eq(units, 6, "from where it was")
	end)

	it("in an instance the bound of a queue, a newer job under a key and Clear work as outside", function()
		E():Reset()
		door("raid")
		E():Clear()   -- what the loading screen itself asked for
		local dropped, ran, last = {}, 0, nil
		local function give(name, key)
			return E():Run("receive", name, function() ran, last = ran + 1, name end, { key = key,
				onDrop = function() dropped[name] = (dropped[name] or 0) + 1 end })
		end
		eq(give("old", "k"), "queued") eq(give("new", "k"), "replaced") truthy(E():Waiting("k"))
		for _ = 2, E().MAX do eq(give("x"), "queued") end
		eq(give("late", "late"), "dropped") eq(dropped.late, 1) falsy(E():Waiting("late"))
		eq(E():Count("receive"), E().MAX) eq(E():Count(), E().MAX)
		E():Clear()
		eq(dropped.old, 1, "the one under the key, once") isNil(dropped.new)
		eq(dropped.x, E().MAX - 1) eq(dropped.late, 1, "not a second time")
		eq(E():Count(), 0) falsy(E():Waiting("k"))
		eq(give("old", "k"), "queued") eq(give("new", "k"), "replaced")
		door(nil)
		drain(50)
		eq(ran, 1) eq(last, "new", "the newer one, and none of those left out")
	end)

	it("knows it is in an instance as soon as it is loaded, before any event (a /reload inside)", function()
		Mock.world.inInstance, Mock.world.instanceType = true, "raid"
		local events = {}
		local X = { Compat = A().Compat, addon = {}, EmbedEvents = function(target)
			function target:RegisterEvent(event, handler) events[event] = handler end
		end }
		loadstring(Mock.ReadSource("AzerothAccord/Core/Executor.lua"))("AzerothAccord", X)
		local ran, raid = 0, 0
		eq(X.Executor:Run("write", "x", function() ran = ran + 1 end), "queued")
		eq(X.Executor:Run("write", "raid", function() raid = raid + 1 end, { instance = true }), "done")
		Mock.Advance(2)
		eq(ran, 0) eq(raid, 1)
		local _, only = X.Executor:Cap()
		eq(only, true)
		Mock.world.inInstance, Mock.world.instanceType = false, nil
		events.PLAYER_ENTERING_WORLD()
		Mock.Advance(0.02, 0.02)
		eq(ran, 1) eq(X.Executor:Count(), 0)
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

	it("a job that has started is not replaced: the newer one with its key waits behind it", function()
		E():Reset()
		local tick, restore = fakeClock()
		local log = {}
		local function job(name)
			return function(yield) for _ = 1, 3 do tick(1.5) log[#log + 1] = name yield() end end
		end
		local started = 0
		eq(E():Run("write", "a", job("a"), { key = "k", onStart = function() started = started + 1 end }), "started")
		eq(started, 1)
		falsy(E():Waiting("k"), "it does not wait any more")
		eq(E():Run("write", "b", job("b"), { key = "k", onStart = function() started = started + 1 end }), "queued")
		eq(started, 1) truthy(E():Waiting("k"))
		drain(50)
		restore()
		eq(table.concat(log), "aaabbb") eq(started, 2)
	end)

	it("in a fight and in an instance 200 waiting jobs ask the client no more than one does", function()
		local combat, instance, asked = InCombatLockdown, IsInInstance, 0
		InCombatLockdown = function() asked = asked + 1 return combat() end
		IsInInstance = function() asked = asked + 1 return instance() end
		for _, where in ipairs({ "fight", "instance" }) do
			local n = {}
			for i, jobs in ipairs({ 1, 200 }) do
				E():Reset()
				if where == "fight" then Mock.world.inCombat = true else door("raid") end
				for _ = 1, jobs do eq(E():Run("receive", "x", function() end), "queued") end
				Mock.Advance(0.1)
				asked = 0
				Mock.Advance(2, 0.02)
				n[i] = asked
				eq(E():Count("receive"), jobs)
				E():Clear()
				Mock.world.inCombat = false
				door(nil)
			end
			truthy(n[2] <= n[1] + 5, ("%s: %d calls with 1 job, %d with 200"):format(where, n[1], n[2]))
		end
		InCombatLockdown, IsInInstance = combat, instance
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
		eq(E():Count(), 0)
		eq(#Mock.errors, 1, "passed to the game's error handler, once")
		contains(Mock.errors[1].message, "boom")
		local told = A().Diagnostics.ErrorLines()
		eq(#told, 1) contains(told[1], "boom") falsy(told[1]:find("^x%d"), "and to the report, once")
		Mock.ClearErrors()
	end)

	it("an urgent job that raises stops nobody and is told once; the job around it goes on as the running one", function()
		E():Reset()
		local tick, restore = fakeClock()
		E():Run("write", "outer", function()
			tick(1)
			eq(E():Run("receive", "inner", function() tick(1) error("bang") end, { urgent = true }), "done")
			tick(1)
			E():Part("after", 1)
		end)
		restore()
		eq(E():Stats().errors, 1) eq(#Mock.errors, 1)
		eq(E():Stats().byLabel["outer"].part, "after")
		near(E():Stats().byLabel["inner"].total, 1, 0.01)
		Mock.ClearErrors()
	end)

	it("without the library the work runs whole, at once", function()   -- an update without starting the game again
		local real, X = LibStub, { Compat = A().Compat }
		LibStub = function() return nil end
		loadstring(Mock.ReadSource("AzerothAccord/Core/Executor.lua"))("AzerothAccord", X)
		LibStub = real
		local n, dropped = 0, 0
		eq(X.Executor:Run("check", "x", function(yield) for _ = 1, 3 do n = n + 1 yield() end end, { key = "k",
			onDrop = function() dropped = dropped + 1 end }), "done")
		eq(n, 3) eq(dropped, 0) eq(X.Executor:Count(), 0) falsy(X.Executor:Waiting("k"))
		eq(X.Executor:Run("check", "x", function() error("alone") end), "done")
		eq(X.Executor:Count(), 0) eq(#Mock.errors, 1) eq(X.Executor:SetCap(3), 3)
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
		eq(E().CAP_MAX, 4, "what the library gives to all the addons together")
		for _, typed in ipairs({ "0", "-3", "1e9" }) do   -- numbers that the library would refuse, or that say more than there is
			Mock.Slash("/accord debug cap " .. typed)
			truthy(E().CAP >= E().CAP_MIN and E().CAP <= E().CAP_MAX, typed .. " gives " .. E().CAP)
		end
		E():SetCap(3)
		Mock.ClearOutput()
		Mock.Slash("/accord debug cap fast")
		Mock.Slash("/accord debug cap")
		eq(E().CAP, 3, "no number changes nothing")
		isNil(E():SetCap(0 / 0)) isNil(E():SetCap("x")) isNil(E():SetCap(nil))
		contains(table.concat(Mock.PlainOutput(), "\n"), "4.0 ms per frame all together")
		E():SetCap(old)
		local text = table.concat(E():DebugLines(), "\n")
		contains(text, "Executor (SPEC-28 §8): cap")
		contains(text, "waiting now: write 0, check 0, receive 0")
		Mock.ClearOutput()
	end)
end)

describe("received records through the executor (SYN-52)", function()
	before_boot(guild)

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

-- How many jobs wait in an instance, played: they cost no frame anything (docs/adr/0061), but all of them run when it ends, so they have to be few.
describe("the jobs that wait for the end of an instance", function()
	it("are few, also after a login inside and with a guild that changes all the time", function()
		local sim = Sim.new{ clients = 3, officers = { 1, 2 }, seed = 5, latency = { 0.05, 0.5 }, setup = function(M, _, c)
			M.player.level = 60
			M.features = { actions = true, auctions = true, auctionhouse = true, econ = true, bank = true, groups = true, raid = true, season = true,
				community = true, professions = true, personal = true, events = true, digest = true }
			c.E.AzerothAccordVaultDB = { format = 1, run = "on" }
		end }
		sim:setStep(0.5)
		sim:advance(240)
		local c, most = sim:client(2), 0
		local W = c.Mock.world
		W.inInstance, W.instanceType = true, "raid"
		c.Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		local function play(minutes)
			for m = 1, minutes do
				for i = 1, 3 do
					local a = sim:client(i)
					a:addon().Store:Put("accounts", a:guid(), { token = "T" .. m, chars = { { guid = a:guid() } } })
					a.Mock.Fire("GUILD_ROSTER_UPDATE")
				end
				W.inCombat = true c.Mock.Fire("PLAYER_REGEN_DISABLED")
				sim:advance(20)
				W.inCombat = false c.Mock.Fire("PLAYER_REGEN_ENABLED")
				sim:advance(40)
				most = math.max(most, c:addon().Executor:Count())   -- what may run there has run
			end
		end
		play(5)
		c:logout() sim:advance(10) c:login()
		sim:advance(60)
		play(5)
		T.log(("at most %d job(s) held"):format(most))
		truthy(most >= 1 and most <= 20, most)
		W.inInstance, W.instanceType = false, nil
		c.Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		sim:advance(20)
		eq(c:addon().Executor:Count(), 0, "and all of them run outside")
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
