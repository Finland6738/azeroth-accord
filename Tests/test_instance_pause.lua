-- The pause of the guild sync inside instances (SPEC-02 §4.8, owner 2026-12-04, #580 #571): no sync traffic in a dungeon,
-- the received summaries dropped before decoding, the catch-up after leaving, spread over RESUME_DELAY, the exceptions
-- (the raid's sets, the answers to the player's own requests, the other modules' messages) and the setting switched off.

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

-- The loading screen of an instance (Mock.world.inInstance, read by IsInInstance) and of the way out. The setting is
-- off by default (owner, 2026-12-04, SPEC-10 Q265): `enter` switches it on, unless `keep` leaves it as it is.
local function enter(c, kind, keep)
	if not keep then truthy(c:addon().SettingsModel.Set("syncPause", true)) end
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
		truthy((a:addon().Transport:Stats().rxReasons.paused or 0) > 0, "dropped as paused")
		falsy(has(a, b, 2), "the change of another set waits for the catch-up")
		truthy(a:addon().Sync.state.stats.pausedRec > 0, "its REC was left out")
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
		truthy((typesSince(a, from).HELLO or 0) + (typesSince(a, from).BHELLO or 0) >= 1, "a HELLO went out")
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
				if not first[i] and (typesSince(sim:client(i), from[i]).HELLO or 0) > 0 then first[i] = sim.time end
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
		sim:advance(20)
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

describe("the setting", function()
	it("switched off, the sync runs inside an instance as before", function()
		local sim = Sim.new{ clients = 2, seed = 28 }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		truthy(a:addon().SettingsModel.Set("syncPause", false))
		enter(a, nil, true)
		falsy(a:addon().Sync:Paused())
		write(a, 7)
		sim:advance(10)
		truthy(has(b, a, 7), "the change went out after the batch")
		eq(a:addon().Transport:Stats().rxReasons.paused, nil)
	end)

	it("is off by default; switched on, it pauses, and switching it off inside resumes at once", function()
		local sim = Sim.new{ clients = 2, seed = 29 }
		for i = 1, 2 do write(sim:client(i), 0) end
		sim:advance(60)
		local a, b = sim:client(1), sim:client(2)
		eq(a:addon().SettingsModel.Get("syncPause"), false)
		enter(a, nil, true)
		falsy(a:addon().Sync:Paused(), "off by default: no pause")
		truthy(a:addon().SettingsModel.Set("syncPause", true))
		truthy(a:addon().Sync:Paused())
		write(a, 8)
		sim:advance(30)
		falsy(has(b, a, 8))
		truthy(a:addon().SettingsModel.Set("syncPause", false))
		falsy(a:addon().Sync:Paused())
		truthy(sim:advanceUntil(function() return has(b, a, 8) end, 120), "the waiting change went out")
	end)

	it("the status line says the sync is paused", function()
		T.boot(function() Mock.guild.Set{ name = "Accord", myRank = 3 } end)
		notNil(AzerothAccord.GuildKey:Current(), "in a guild")
		falsy(AzerothAccord.Shell.StatusText():find("paused", 1, true))
		truthy(AzerothAccord.SettingsModel.Set("syncPause", true))
		Mock.world.inInstance = true
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		truthy(AzerothAccord.Sync:Paused())
		contains(AzerothAccord.Shell.StatusText(), LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")["STATUS_PAUSED"])
		Mock.world.inInstance = false
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		falsy(AzerothAccord.Sync:Paused())
	end)
end)
