-- The record stream and the performance meter (the lag reports of 2026-12-04, #580, #618): a long list of records is
-- turned into messages a few at a time and only while the send queue has room, and /accord debug says where the time went.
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

local function newcomer(name)
	A().Sync:OnMessage({ t = "HELLO", d = {}, s = "", av = "1.0.0" }, name, "GUILD")
end

describe("the record stream", function()
	before_boot(guild)

	it("never overruns the send queue and still sends every record", function()
		local Sync, Tr = A().Sync, A().Transport
		Mock.Advance(120)
		populate(RECORDS)
		local before = Tr:Stats()
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		local s = Sync.state.stats
		eq(s.streamsStarted, 1, "the push is a stream")
		-- the push timer runs 0.5 to 3 s after the HELLO: at most three steps fit before this look
		truthy(s.streamMessages <= Sync.STREAM_STEP * 4, "a few messages only after the push timer, built " .. s.streamMessages)
		local peak = 0
		for _ = 1, 600 do
			Mock.Advance(1)
			peak = math.max(peak, Tr:Pending())
			if #Sync.state.streams == 0 and Tr:Pending() == 0 then break end
		end
		Mock.Advance(5)   -- the last message leaves the throttle library
		eq(#Sync.state.streams, 0, "the stream ended")
		eq(s.streamsDone, 1)
		truthy(peak <= Sync.STREAM_ROOM + Sync.STREAM_STEP, "the queue stayed short, peak " .. peak)
		local after = Tr:Stats()
		eq((after.droppedBy.overflow or 0) - (before.droppedBy.overflow or 0), 0, "nothing thrown away")
		eq(after.sentBy.WHISPER - before.sentBy.WHISPER, s.streamMessages, "every message built was sent")
		truthy(s.streamMessages > 100, "many messages: " .. s.streamMessages)
		eq(#Mock.errors, 0)
	end)

	it("does not start the same push twice", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(RECORDS)
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		eq(#Sync.state.streams, 1)
		-- by the next HELLO a hundred authors have something newer, while the stream still runs
		local contacts = S():Records("contacts")
		for i = 1, 100 do
			local rec = contacts[guid(i)]
			rec.rev, rec.time = rec.rev + 1, rec.time + 50
		end
		Sync:Invalidate()
		Mock.Advance(Sync.HELLO_EVERY)
		eq(#Sync.state.streams, 1, "still running")
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		eq(Sync.state.stats.streamsStarted, 1)
		eq(Sync.state.stats.streamsSame, 1, "the second HELLO starts nothing")
		truthy(Sync.state.stats.pushRepeats >= RECORDS - 100, "and the unchanged authors were pushed already")
	end)

	it("forgets the pushes of a stream that an instance cut short", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(RECORDS)
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		truthy(next(Sync.state.pushed.bob) ~= nil, "remembered")
		Sync.state.paused = true
		Mock.Advance(Sync.STREAM_EVERY + 0.1)
		eq(#Sync.state.streams, 0)
		isNil(Sync.state.pushed.bob, "it did not all arrive: it may go again")
		Sync.state.paused = false
	end)

	it("shares the step among several streams", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(RECORDS)
		newcomer("Bob")
		newcomer("Cat")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		eq(#Sync.state.streams, 2)
		local built = Sync.state.stats.streamMessages
		Mock.Advance(10 * Sync.STREAM_EVERY)
		truthy(Sync.state.stats.streamMessages - built <= 11 * Sync.STREAM_STEP, "the step is one for all the streams")
	end)

	it("waits for the end of a fight", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(RECORDS)
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 2)
		Mock.world.inCombat = true
		Mock.Advance(Sync.STREAM_EVERY + 0.1)
		local built = Sync.state.stats.streamMessages
		Mock.Advance(30)
		eq(Sync.state.stats.streamMessages, built, "nothing built in combat")
		Mock.world.inCombat = false
		Mock.Advance(Sync.COMBAT_RETRY + Sync.STREAM_EVERY + 1)
		truthy(Sync.state.stats.streamMessages > built, "it goes on after the fight")
	end)

	it("sends a short list at once", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(10)
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		eq(Sync.state.stats.streamsStarted, 0)
		truthy(Sync.state.stats.pushes >= 1)
	end)

	it("is in /accord debug", function()
		local text = table.concat(A().Sync:DebugLines(), "\n")
		truthy(text:find("record streams: 0 started", 1, true), text)
	end)
end)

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

describe("the traffic of one client (2026-12-06)", function()
	before_boot(guild)

	it("does not repeat a push that changed nothing at the peer", function()
		local Sync = A().Sync
		Mock.Advance(120)
		populate(10)
		local function hello()
			Mock.Advance(Sync.HELLO_EVERY + 1)
			newcomer("Bob")   -- the same empty summary every time: what was pushed did not stay there
			Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		end
		hello()
		local first = Sync.state.stats.pushes
		truthy(first >= 1)
		for _ = 1, 6 do hello() end
		eq(Sync.state.stats.pushes, first, "once")
		truthy(Sync.state.stats.pushRepeats >= 6 * 10, "counted: " .. Sync.state.stats.pushRepeats)
		truthy(Sync.state.stats.pushRepeatSets.contacts ~= nil, "with the sets that were in them")
		truthy(table.concat(Sync:DebugLines(), "\n"):find("sets in them: contacts", 1, true))
		Mock.Advance(7 * 3600)
		hello()
		eq(Sync.state.stats.pushes, first, "nor hours later: nothing is newer on either side")
	end)

	-- Bob's summary of one author, as another client would encode it
	local function entry(key, d, t)
		local function be(n, bytes)
			local out = {}
			for i = bytes, 1, -1 do out[i] = string.char(n % 256) n = math.floor(n / 256) end
			return table.concat(out)
		end
		return be(key, 4) .. be(d, 3) .. be(t, 4)
	end

	-- Three records of one author who is offline, a minute apart; returns the ids a push built now holds.
	local function author()
		local t = GetServerTime() - 600
		local g = guid(1)
		local coplay = S():Records("coplay")
		for k = 1, 3 do
			local id = g .. ":2025120" .. k
			coplay[id] = { id = id, author = g, observer = g, rev = 1, day = 20251200 + k, time = t + 60 * k, pairs = {} }
		end
		A().Sync:Invalidate()
		return g, t
	end

	local function pushedRecords(Sync, summary)
		local sent, Tr = {}, A().Transport
		local send = Tr.Send
		Tr.Send = function(self, dist, msg, opts)
			if dist == "WHISPER" and msg.t == "REC" then for _, r in ipairs(msg.r) do sent[#sent + 1] = r.id end end
			return send(self, dist, msg, opts)
		end
		Mock.Advance(Sync.HELLO_EVERY + 1)
		Sync:OnMessage({ t = "HELLO", d = {}, s = summary, av = "1.0.0" }, "Bob", "GUILD")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		Tr.Send = send
		table.sort(sent)
		return sent
	end

	it("pushes only the records newer than the peer's newest time for that author", function()
		local Sync = A().Sync
		Mock.Advance(120)
		local g, t = author()
		local sent = pushedRecords(Sync, entry(Sync.KeyOf(g), 1, t + 60))
		deepEq(sent, { g .. ":20251202", g .. ":20251203" })
	end)

	it("pushes the whole group once when the newest times are equal and the digests differ", function()
		local Sync = A().Sync
		Mock.Advance(120)
		local g, t = author()
		eq(#pushedRecords(Sync, entry(Sync.KeyOf(g), 1, t + 180)), 3, "the whole group")
		eq(#pushedRecords(Sync, entry(Sync.KeyOf(g), 1, t + 180)), 0, "once")
		eq(#pushedRecords(Sync, entry(Sync.KeyOf(g), 2, t + 180)), 0, "the peer's digest changed, not its newest time")
		local rec = S():Records("coplay")[g .. ":20251201"]
		rec.rev = 2
		Sync:Invalidate()
		eq(#pushedRecords(Sync, entry(Sync.KeyOf(g), 2, t + 180)), 0, "nor does a change here that is not newer")
		local id = g .. ":20251204"
		S():Records("coplay")[id] = { id = id, author = g, observer = g, rev = 1, day = 20251204, time = t + 240, pairs = {} }
		Sync:Invalidate()
		deepEq(pushedRecords(Sync, entry(Sync.KeyOf(g), 2, t + 180)), { id }, "a newer record: that one only")
		-- Bob took it: the newest times are equal again and the digests still differ, so what did not go yet goes
		deepEq(pushedRecords(Sync, entry(Sync.KeyOf(g), 2, t + 240)), { g .. ":20251201" }, "only the version Bob was not sent")
		eq(#pushedRecords(Sync, entry(Sync.KeyOf(g), 3, t + 240)), 0)
		-- the author writes again: Bob takes it from GUILD, and nothing older travels again
		id = g .. ":20251205"
		S():Records("coplay")[id] = { id = id, author = g, observer = g, rev = 1, day = 20251205, time = t + 300, pairs = {} }
		Sync:Invalidate()
		deepEq(pushedRecords(Sync, entry(Sync.KeyOf(g), 4, t + 300)), { id }, "the whole group went once")
	end)

	it("asks only once for an author as new but different, per newest time", function()
		local Sync = A().Sync
		Mock.Advance(120)
		local t = GetServerTime() - 600
		local bob = "Player-1-0000B002"
		S():Records("contacts")[bob] = { id = bob, author = bob, rev = 1, time = t, battleTag = "Bob#1" }
		Sync:Invalidate()
		local function hello(d, at)
			Mock.Advance(Sync.HELLO_EVERY + 1)
			Sync:OnMessage({ t = "HELLO", d = {}, s = entry(Sync.KeyOf(bob), d, at), av = "1.0.0" }, "Bob", "GUILD")
			Mock.Advance(Sync.REQ_DELAY[2] + 0.1)
		end
		local s = Sync.state.stats
		hello(1, t)
		eq(s.requests, 1)
		hello(1, t)
		hello(2, t)
		eq(s.requests, 1, "the same newest time: what Bob sent was not taken")
		eq(s.reqRepeats, 2)
		truthy(table.concat(Sync:DebugLines(), "\n"):find("not repeated to the same peer: 2", 1, true))
		Sync:ForgetWaits()   -- the refresh button asks again
		hello(2, t)
		eq(s.requests, 2)
		hello(2, t + 60)
		eq(s.requests, 3, "Bob has something newer")
	end)

	it("pushes again as soon as either side has a newer record", function()
		local Sync, S = A().Sync, S()
		Mock.Advance(120)
		populate(10)
		for _ = 1, 4 do
			Mock.Advance(Sync.HELLO_EVERY + 1)
			newcomer("Bob")
			Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		end
		local pushes = Sync.state.stats.pushes
		local rec = S:Records("contacts")[guid(1)]
		rec.rev, rec.time = rec.rev + 1, rec.time + 50
		Sync:Invalidate()
		Mock.Advance(Sync.HELLO_EVERY + 1)
		newcomer("Bob")
		Mock.Advance(Sync.PUSH_DELAY[2] + 0.1)
		eq(Sync.state.stats.pushes, pushes + 1, "a changed author is pushed")
	end)

	it("answers a request for many authors as one stream and never overruns the queue", function()
		local Sync, Tr = A().Sync, A().Transport
		Mock.Advance(120)
		populate(400)
		local keys = {}
		for _, g in pairs(Sync:Groups()) do keys[#keys + 1] = g.key end
		table.sort(keys)
		local before = Tr:Stats()
		Sync:OnMessage({ t = "REQ", s = "*", a = keys }, "Bob", "WHISPER")
		truthy(Tr:Pending() <= Sync.STREAM_ROOM + Sync.STREAM_STEP, "nothing built at once: " .. Tr:Pending())
		eq(Sync.state.stats.streamsStarted, 1)
		Sync:OnMessage({ t = "REQ", s = "*", a = keys }, "Cat", "WHISPER")
		eq(Sync.state.stats.streamsStarted, 1, "the same authors were just answered on GUILD")
		truthy(Sync.state.stats.answersServed >= 400)
		for _ = 1, 600 do
			Mock.Advance(1)
			if #Sync.state.streams == 0 and Tr:Pending() == 0 then break end
		end
		eq((Tr:Stats().droppedBy.overflow or 0) - (before.droppedBy.overflow or 0), 0, "nothing thrown away")
		eq(#Sync.state.streams, 0)
	end)
end)
