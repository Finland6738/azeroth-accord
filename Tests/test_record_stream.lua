-- The performance meter and the overload guard (the lag reports of 2026-12-04, #580, #618): /accord debug says where the
-- time went. (The record stream of M25 went with it in M31.5.)
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end

local RECORDS = 4000
local function guid(i) return ("Player-1-%08X"):format(0x20000 + i) end

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = "Player-1-0000A001", rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = "Player-1-0000B002", rank = 3, online = true, class = "MAGE", level = 60 },
		{ name = "Cat", guid = "Player-1-0000C003", rank = 3, online = true, class = "MAGE", level = 60 },
	} }
end

-- The records of many authors who are not online: an officer relays them to whoever lacks them.
local function populate(n)
	local t = GetServerTime()
	local contacts = S():Records("contacts")
	for i = 1, n do
		contacts[guid(i)] = { id = guid(i), author = guid(i), rev = 1, time = t, account = ("T%023d="):format(i),
			battleTag = "Player" .. i .. "#" .. (1000 + i), discord = ("d"):rep(150) .. i }
	end
	A().Sync:Invalidate()
end

describe("the performance meter", function()
	before_boot(guild)

	it("times the listeners of a Bus event and lists the slow ones", function()
		local Perf, Bus = A().Perf, AzerothAccord.Bus
		Mock.Advance(60)
		Perf.Reset()
		local real, now = debugprofilestop, 0
		debugprofilestop = function() return now end
		Bus:On("PERF_TEST", function() now = now + 20 end)
		Bus:Emit("PERF_TEST")
		Bus:On("PERF_TEST", function() now = now + 60 end)
		Bus:Emit("PERF_TEST")
		local e = Perf.Get("bus", "PERF_TEST")
		eq(e.n, 2)
		eq(e.total, 100)
		eq(e.worst, 80)
		eq(e.slow, 1)
		eq(e.verySlow, 1)
		local text = table.concat(Perf.DebugLines(), "\n")
		debugprofilestop = real
		truthy(text:find("bus PERF_TEST: 2 call(s), 100.0 ms in all, worst 80.0 ms", 1, true), text)
		truthy(text:find("over 50 ms (a visible freeze): 1", 1, true), text)
	end)

	it("times the timers, the received messages and the roster rebuild", function()
		local Perf = A().Perf
		Perf.Reset()
		A().Compat.After(1, function() end)
		Mock.Advance(2)
		truthy(table.concat(Perf.DebugLines(), "\n"):find("\n  timer [^\n]-: %d+ call"), "a timer is listed under the line that set it")
		A().Roster:MarkDirty()
		A().Roster:Members()
		truthy(Perf.Get("roster", "rebuild").n >= 1)
		A().Transport:OnReceive("not a message", "GUILD", "Bob")
		eq(Perf.Get("net", "message received").n, 1)
	end)

	it("measures nothing on a client without the clock", function()
		local Perf = A().Perf
		local real = debugprofilestop
		debugprofilestop = nil
		eq(Perf.Start("bus", "X"), nil)
		eq(Perf.Stop("bus", "X", nil), 0)
		truthy(Perf.DebugLines()[1]:find("nothing measured", 1, true))
		debugprofilestop = real
	end)
end)

describe("the overload guard", function()
	before_boot(guild)

	-- a clock the test moves by hand
	local function fakeClock()
		local real, now = debugprofilestop, 1000
		debugprofilestop = function() return now end
		return function(ms) now = now + ms end, function() debugprofilestop = real end
	end

	it("pauses Accord after two windows in a row over the budget, and says what was running", function()
		local Perf, Bus = A().Perf, AzerothAccord.Bus
		Mock.Advance(60)
		Perf.Reset()
		Mock.ClearOutput()
		local tick, restore = fakeClock()
		local ran = 0
		Bus:On("GUARD_TEST", function() ran = ran + 1 tick(900) end)
		for _ = 1, 3 do Bus:Emit("GUARD_TEST") end   -- 2700 ms in the first window: over, but only once
		eq(Perf.Paused(), false)
		tick(Perf.WINDOW * 1000)
		for _ = 1, 3 do Bus:Emit("GUARD_TEST") end   -- the second window in a row
		eq(Perf.Paused(), true)
		eq(ran, 6)
		eq(Bus:Emit("GUARD_TEST"), 0, "the Bus is silent")
		eq(ran, 6)
		local timer = false
		A().Compat.After(1, function() timer = true end)
		local ok, why = A().Transport:OnReceive("x", "GUILD", "Bob")
		restore()
		Mock.Advance(2)
		eq(timer, false, "timers do nothing")
		eq(ok, false)
		eq(why, "overload")
		truthy(table.concat(Mock.PlainOutput(), " "):find("paused itself", 1, true), "one chat line")
		local text = table.concat(Perf.DebugLines(), "\n")
		truthy(text:find("PAUSED ITSELF", 1, true), text)
		truthy(text:find("last: bus GUARD_TEST", 1, true), text)
	end)

	it("does not pause for one busy window", function()
		local Perf, Bus = A().Perf, AzerothAccord.Bus
		Mock.Advance(60)
		Perf.Reset()
		local tick, restore = fakeClock()
		Bus:On("GUARD_TEST", function() tick(900) end)
		for _ = 1, 4 do Bus:Emit("GUARD_TEST") end
		tick(Perf.WINDOW * 3000)   -- a quiet stretch
		for _ = 1, 4 do Bus:Emit("GUARD_TEST") end
		restore()
		eq(Perf.Paused(), false)
	end)

	it("counts a script that never finished under its own name, and pauses after several", function()
		local Perf = A().Perf
		Mock.Advance(60)
		Perf.Reset()
		local tick, restore = fakeClock()
		for _ = 1, Perf.UNFINISHED_MAX do
			Perf.Start("timer", "Loop.lua:1")   -- the game stops it: no Stop
			tick(Perf.UNFINISHED + 100)
		end
		eq(Perf.Paused(), false)
		Perf.Start("bus", "NEXT")
		restore()
		eq(Perf.Get("timer", "Loop.lua:1").unfinished, Perf.UNFINISHED_MAX)
		eq(Perf.Paused(), true)
		truthy(table.concat(Perf.DebugLines(), "\n"):find("timer Loop.lua:1: 0 call(s), 0.0 ms in all, worst 0.0 ms, 0 over 16 ms, 0 over 50 ms, 5 unfinished", 1, true))
	end)

	it("still saves the data at logout while paused", function()
		local Perf, Transport = A().Perf, A().Transport
		Mock.Advance(60)
		Perf.Reset()
		local tick, restore = fakeClock()
		for _ = 1, Perf.UNFINISHED_MAX do Perf.Start("timer", "Loop.lua:1") tick(Perf.UNFINISHED + 100) end
		Perf.Start("bus", "NEXT")
		restore()
		eq(Perf.Paused(), true)
		local ran = false
		local saveQueue = Transport.SaveQueue
		Transport.SaveQueue = function(...) ran = true return saveQueue(...) end
		Mock.Fire("PLAYER_LOGOUT")   -- Transport saves its queue at logout: it must still run
		Transport.SaveQueue = saveQueue
		eq(ran, true)
	end)

	it("never pauses with the guard off", function()
		local Perf = A().Perf
		Perf.Reset()
		Perf.GUARD = false
		local tick, restore = fakeClock()
		for _ = 1, Perf.UNFINISHED_MAX + 2 do Perf.Start("timer", "Loop.lua:1") tick(Perf.UNFINISHED + 100) end
		restore()
		Perf.GUARD = true
		eq(Perf.Paused(), false)
	end)
end)
