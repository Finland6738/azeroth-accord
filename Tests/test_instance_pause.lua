-- The pause of the guild sync (SPEC-02 §4.8, SPEC-28 SYN-20; M25.3), always on. In an instance, on a flight and in a
-- vehicle: no sync traffic, the received summaries dropped before decoding, the catch-up afterwards, spread over
-- RESUME_DELAY, the exceptions (the raid's sets, the answers to the player's own requests, the other modules'
-- messages). In combat: nothing is dropped, everything waits, and goes on a random COMBAT_RESUME after the fight.

-- Every client writes its own account record through its Store (as in test_sync_sim.lua).
local function write(c, extra)
	local S = c:addon().Store
	local guid = c:guid()
	truthy(S:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = extra }))
end

local function has(c, author, n)
	local rec = c:addon().Store:Get("accounts", author:guid())
	return rec ~= nil and rec.n == n
end

-- The loading screen of an instance (Mock.world.inInstance, read by IsInInstance) and of the way out.
local function enter(c, kind)
	c.Mock.world.inInstance, c.Mock.world.instanceType = true, kind or "party"
	c.Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
end
local function leave(c)
	c.Mock.world.inInstance, c.Mock.world.instanceType = false, nil
	c.Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
end

-- The message types a client handed to the chat since its `from`-th message (the first piece of a multipart counts).
local function typesSince(c, from)
	local out, sent = {}, c.Mock.chat.sent
	for i = (from or 0) + 1, #sent do
		local m = sent[i].message
		local first = m:byte(1)
		if first ~= 2 and first ~= 3 then
			local t = ((first == 1 or first == 4) and m:sub(2) or m):match("^%d+|(%u[%u%d]*)|")
			if t then out[t] = (out[t] or 0) + 1 end
		end
	end
	return out
end

-- The beacons that a client on the new engine handed to the chat since its `from`-th message: what a HELLO is today.
local function greeted(c, from)
	if not Mock.engine then return (typesSince(c, from).HELLO or 0) + (typesSince(c, from).BHELLO or 0) end
	local n, sent = 0, c.Mock.chat.sent
	for i = from + 1, #sent do if sent[i].prefix == "AzAccord3" and sent[i].message:sub(2, 2) == "B" then n = n + 1 end end
	return n
end

-- The types a client's codec decoded from now on.
local function spyDecode(c)
	local Codec, seen = c:addon().Codec, {}
	local decode = Codec.Decode
	Codec.Decode = function(self, text)
		local t = type(text) == "string" and text:match("^%d+|(%u[%u%d]*)|")
		if t then seen[t] = (seen[t] or 0) + 1 end
		return decode(self, text)
	end
	return seen
end

local SYNC = { "HELLO", "BHELLO", "OHELLO", "DIGEST", "REQ", "REC" }

describe("the guild sync inside an instance", function()
	it("sends nothing of the sync while in a dungeon, and keeps the change for later", function()
		local sim = Sim.new{ clients = 3, seed = 21 }
		for i = 1, 3 do write(sim:client(i), 0) end
		sim:advance(60)
		local a = sim:client(1)
		enter(a)
		truthy(a:addon().Sync:Paused())
		local from = #a.Mock.chat.sent
		write(a, 1)   -- a change inside: saved, not sent
		sim:advance(1500)   -- longer than a HELLO period
		local sent = typesSince(a, from)
		for _, t in ipairs(SYNC) do isNil(sent[t], t .. " sent in the dungeon") end
		truthy(has(a, a, 1), "the change is saved here")
		falsy(has(sim:client(2), a, 1), "and not sent")
		truthy(a:addon().Transport:Pending() < 5, "nothing of the sync waits in the queue")
		contains(table.concat(a:addon().Sync:DebugLines(), "\n"), "PAUSED")
	end)

	it("drops the received summaries before decoding them and stores no REC of other sets", function()
		local sim = Sim.new{ clients = 3, seed = 22 }
		for i = 1, 3 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		enter(a)
		local decoded = spyDecode(a)
		write(b, 2)
		sim:advance(1300)   -- every other client sent its periodic HELLO meanwhile
		isNil(decoded.HELLO, "no HELLO decoded")
		isNil(decoded.DIGEST)
		isNil(decoded.REQ)
		if not Mock.engine then truthy((a:addon().Transport:Stats().rxReasons.paused or 0) > 0, "dropped as paused") end
		falsy(has(a, b, 2), "the change of another set waits for the catch-up")
		if not Mock.engine then truthy(a:addon().Sync.state.stats.pausedRec > 0, "its REC was left out") end
		truthy(has(sim:client(3), b, 2), "outside, the others have it")
	end)

	it("catches up after leaving: the waiting change goes out and the others' arrive", function()
		local sim = Sim.new{ clients = 3, seed = 23 }
		for i = 1, 3 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		enter(a)
		write(a, 3)
		write(b, 4)
		sim:advance(600)
		falsy(has(b, a, 3))
		falsy(has(a, b, 4))
		local from = #a.Mock.chat.sent
		leave(a)
		falsy(a:addon().Sync:Paused())
		local ok, took = sim:advanceUntil(function() return has(b, a, 3) and has(a, b, 4) and has(sim:client(3), a, 3) end, 400)
		truthy(ok, "converged after leaving")
		truthy(took >= a:addon().Sync.RESUME_DELAY[1], "not at once: after the resume delay, took " .. took)
		truthy(Mock.engine or greeted(a, from) >= 1, "a HELLO went out")   -- on the engine the change itself says that it is back
	end)

	it("spreads the HELLOs of a raid that leaves together", function()
		local sim = Sim.new{ clients = 6, seed = 24 }
		sim:advance(60)
		local from = {}
		for i = 1, 6 do enter(sim:client(i), "raid") end
		sim:advance(400)   -- the HELLO rate of the transport (one per 5 minutes) is free again
		for i = 1, 6 do
			leave(sim:client(i))
			from[i] = #sim:client(i).Mock.chat.sent
		end
		local first = {}
		sim:advanceUntil(function()
			for i = 1, 6 do
				if not first[i] and (greeted(sim:client(i), from[i]) > 0 or Mock.engine and not sim:client(i):addon().Engine.Live.state.node.resting) then first[i] = sim.time end
			end
			for i = 1, 6 do if not first[i] then return false end end
			return true
		end, 120)
		local lo, hi = math.huge, -math.huge
		for i = 1, 6 do
			notNil(first[i], "client " .. i .. " sent its HELLO")
			lo, hi = math.min(lo, first[i]), math.max(hi, first[i])
		end
		truthy(hi - lo >= 5, "spread over several seconds, " .. (hi - lo))
	end)
end)

describe("what keeps working inside an instance", function()
	it("the raid's sets travel inside the raid, other sets do not", function()
		local sim = Sim.new{ clients = 2, officers = { 1 }, seed = 25,
			setup = function(Mock) Mock.features = { raid = true, season = true } end }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local officer, raider = sim:client(1), sim:client(2)
		enter(raider, "raid")
		truthy(officer:addon().Loot:Set({ system = "rolls", addon = "none" }))
		write(officer, 5)
		sim:advance(30)
		local rec = raider:addon().Store:Get("guildcfg", "loot")
		notNil(rec, "the loot choice reached the raider inside the raid")
		eq(rec.system, "rolls")
		falsy(has(raider, officer, 5), "the account record waits")
		truthy(raider:addon().Sync.InInstanceSet("raidev"))
		truthy(raider:addon().Sync.InInstanceSet("groups"), "the short-lived listings")
		falsy(raider:addon().Sync.InInstanceSet("accounts"))
	end)

	it("the raid's own changes go out from inside the raid", function()
		local sim = Sim.new{ clients = 2, officers = { 1, 2 }, seed = 26,
			setup = function(Mock) Mock.features = { raid = true, season = true } end }
		sim:advance(60)
		local inside, outside = sim:client(1), sim:client(2)
		enter(inside, "raid")
		truthy(inside:addon().Loot:Set({ system = "council", addon = "none" }))
		sim:advance(30)
		local rec = outside:addon().Store:Get("guildcfg", "loot")
		notNil(rec)
		eq(rec.system, "council")
	end)

	it("a set the player asks for by hand is answered inside", function()
		local sim = Sim.new{ clients = 2, seed = 27 }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		enter(a)
		write(b, 6)
		sim:advance(10)
		falsy(has(a, b, 6))
		eq(a:addon().Sync:RequestSet("accounts", b:guid()), "sent")
		sim:advance(Mock.engine and 100 or 20)   -- the engine asks everybody who is outside, and the answer waits a while to be one
		truthy(has(a, b, 6), "the answer by WHISPER is stored")
	end)

	it("the transport drops only the paused types, before decoding, and lets the others through", function()
		local T, Codec, Bus = AzerothAccord.Transport, AzerothAccord.Codec, AzerothAccord.Bus
		local seen = {}
		Bus:On("NET_MESSAGE", function(msg) seen[#seen + 1] = msg.t end)
		T:PauseTypes(AzerothAccord.Sync.PAUSED_TYPES)
		local decoded = 0
		local decode = Codec.Decode
		Codec.Decode = function(self, text) decoded = decoded + 1 return decode(self, text) end
		local hello = Codec:Encode("HELLO", { s = "" })
		local gask = Codec:Encode("GASK", { h = "" })
		local ok, why = T:OnReceive(hello, "GUILD", "Somebody")
		falsy(ok)
		eq(why, "paused")
		eq(decoded, 0, "the HELLO was never decoded")
		truthy(T:OnReceive(gask, "GUILD", "Somebody"), "another module's message goes on")
		eq(seen[#seen], "GASK")
		T:PauseTypes(nil)
		truthy(T:OnReceive(hello, "GUILD", "Somebody"), "after the pause the HELLO goes to the Bus again")
		Codec.Decode = decode
	end)

	it("drops the summaries already waiting to be sent when the pause starts", function()
		local T = AzerothAccord.Transport
		T:Send("GUILD", { t = "HELLO", s = "" }, { key = "HELLO" })
		T:Send("GUILD", { t = "GASK", h = "" })
		eq(T:Pending(), 2)
		eq(T:PauseTypes(AzerothAccord.Sync.PAUSED_TYPES), 1)
		eq(T:Pending(), 1, "the GASK stays")
		eq(T:Stats().droppedBy.paused, 1)
		T:PauseTypes(nil)
	end)
end)

describe("on a flight and in a vehicle", function()
	local function fly(c, on)
		c.Mock.world.onTaxi = on
		c.Mock.Fire(on and "PLAYER_CONTROL_LOST" or "PLAYER_CONTROL_GAINED")
	end

	it("pauses on a flight and catches up after the landing, not at once", function()
		local sim = Sim.new{ clients = 2, seed = 31 }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		fly(a, true)
		truthy(a:addon().Sync:Paused())
		eq(a:addon().Sync.state.pauseReason, "flight")
		write(a, 1)
		sim:advance(60)
		falsy(has(b, a, 1))
		fly(a, false)
		falsy(a:addon().Sync:Paused())
		local ok, took = sim:advanceUntil(function() return has(b, a, 1) end, 400)
		truthy(ok, "converged after landing")
		truthy(took >= a:addon().Sync.RESUME_DELAY[1], "after the resume delay, took " .. took)
	end)

	it("sees a flight the client reports a moment after its event, and a landing without one", function()
		local sim = Sim.new{ clients = 2, seed = 32 }
		sim:advance(60)
		local a = sim:client(1)
		a.Mock.Fire("PLAYER_CONTROL_LOST")   -- not on the taxi yet
		falsy(a:addon().Sync:Paused())
		a.Mock.world.onTaxi = true
		sim:advance(a:addon().Sync.CONTROL_CHECK + 1)
		truthy(a:addon().Sync:Paused())
		a.Mock.world.onTaxi = false   -- the landing's event is lost
		sim:advance(a:addon().Sync.RIDE_CHECK + 1)
		falsy(a:addon().Sync:Paused())
	end)

	it("pauses in a vehicle of the player, not of another unit", function()
		local sim = Sim.new{ clients = 2, seed = 33 }
		sim:advance(60)
		local a = sim:client(1)
		a.Mock.world.inVehicle = true
		a.Mock.Fire("UNIT_ENTERED_VEHICLE", "party1")
		falsy(a:addon().Sync:Paused())
		a.Mock.Fire("UNIT_ENTERED_VEHICLE", "player")
		truthy(a:addon().Sync:Paused())
		eq(a:addon().Sync.state.pauseReason, "vehicle")
		a.Mock.world.inVehicle = false
		a.Mock.Fire("UNIT_EXITED_VEHICLE", "player")
		falsy(a:addon().Sync:Paused())
	end)
end)

describe("in combat", function()
	local function fight(c, on)
		c.Mock.world.inCombat = on
		c.Mock.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	end

	it("sends nothing, then waits a random moment after the fight", function()
		local sim = Sim.new{ clients = 2, seed = 34 }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		local Sync = a:addon().Sync
		fight(a, true)
		local from = #a.Mock.chat.sent
		write(a, 1)
		sim:advance(120)
		for _, t in ipairs(SYNC) do isNil(typesSince(a, from)[t], t .. " sent in the fight") end
		fight(a, false)
		truthy(Sync:Holding())
		local wait = Sync.state.calmAt - a:addon().Compat.Now()
		truthy(wait >= Sync.COMBAT_RESUME[1] and wait <= Sync.COMBAT_RESUME[2], "drawn in the range: " .. wait)
		sim:advance(Sync.COMBAT_RESUME[1] - 1)
		for _, t in ipairs(SYNC) do isNil(typesSince(a, from)[t], t .. " sent too soon") end
		local ok = sim:advanceUntil(function() return has(b, a, 1) end, 120)
		truthy(ok, "the change went out afterwards")
		falsy(Sync:Holding())
	end)

	it("draws a different pause on each client of a raid", function()
		local sim = Sim.new{ clients = 6, seed = 35 }
		sim:advance(60)
		for i = 1, 6 do fight(sim:client(i), true) end
		local lo, hi = math.huge, -math.huge
		for i = 1, 6 do
			fight(sim:client(i), false)
			local at = sim:client(i):addon().Sync.state.calmAt
			lo, hi = math.min(lo, at), math.max(hi, at)
		end
		truthy(hi - lo > 1, "spread, " .. (hi - lo))
	end)

	it("keeps what is already queued, except what the player asked for by hand", function()
		local sim = Sim.new{ clients = 2, seed = 36 }
		sim:advance(60)
		local a = sim:client(1)
		local T = a:addon().Transport
		if Mock.engine then   -- its own lanes: what is queued stays and goes after the fight, also what was asked for by hand
			fight(a, true)
			local from = #a.Mock.chat.sent
			a:addon().Engine.Live.state.node.gossip.GUILD:Beacon()
			sim:advance(60)
			eq(greeted(a, from), 0, "it waits")
			fight(a, false)
			sim:advance(a:addon().Sync.COMBAT_RESUME[2] + 2)
			truthy(greeted(a, from) >= 1, "and goes after the fight, not lost")
			return
		end
		a.Mock.world.inCombat = true
		local from = #a.Mock.chat.sent
		truthy(T:Send("GUILD", { t = "HELLO", s = "" }, { key = "HELLO", rate = "HELLO_CLICK" }))
		truthy(T:Send("GUILD", { t = "REQ", s = "accounts", a = {} }, { byHand = true }))
		truthy(T:Send("GUILD", { t = "GASK", h = "" }))
		sim:advance(30)
		local sent = typesSince(a, from)
		isNil(sent.HELLO, "the summary waits")
		eq(sent.REQ, 1, "the request by hand went")
		eq(sent.GASK, 1, "another module's message went")
		a.Mock.world.inCombat = false
		sim:advance(10)
		eq(typesSince(a, from).HELLO, 1, "and it goes after the fight, not lost")
	end)
end)

describe("the pause has no switch", function()
	it("a switch saved by an older version is ignored", function()
		local sim = Sim.new{ clients = 2, seed = 29 }
		sim:advance(60)
		local a = sim:client(1)
		a:addon().Config.db.account.settings.syncPause = false
		enter(a)
		truthy(a:addon().Sync:Paused())
		isNil(a:addon().SettingsModel.Get("syncPause"))
	end)

	it("the status line says the sync is paused", function()
		T.boot(function() Mock.guild.Set{ name = "Accord", myRank = 3 } end)
		notNil(AzerothAccord.GuildKey:Current(), "in a guild")
		falsy(AzerothAccord.Shell.StatusText():find("paused", 1, true))
		Mock.world.inInstance = true
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		truthy(AzerothAccord.Sync:Paused())
		contains(AzerothAccord.Shell.StatusText(), LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")["STATUS_PAUSED"])
		Mock.world.inInstance = false
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		falsy(AzerothAccord.Sync:Paused())
	end)
end)
