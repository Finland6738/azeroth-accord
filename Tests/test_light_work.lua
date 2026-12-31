-- The overload guard and the officers' observation (M39.2; ADR 0062, SPEC-26 §3.10; Core/Perf.lua, Data/Security.lua): when Accord pauses itself
-- the observation goes on alone, unless it is part of the trouble; what it would write for the other officers waits for the /reload.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function P() return AzerothAccord.Perf end

local ME, BOB = "Player-1-0000A001", "Player-1-0000B002"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = ME, rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = BOB, rank = 3, online = true, class = "MAGE", level = 60 } } }
end

-- A clock the test moves by hand.
local function fakeClock()
	local real, now = debugprofilestop, 1000
	debugprofilestop = function() return now end
	P().Reset()
	return function(ms) now = now + ms end, function() debugprofilestop = real P().Reset() Mock.ClearOutput() end
end
-- Accord uses too much of the game's time, by what `slow` does.
local function overload(tick, slow)
	for _ = 1, 3 do slow(900) end
	tick(P().WINDOW * 1000)
	for _ = 1, 3 do slow(900) end
	truthy(P().Paused())
end
local function byBus(tick)
	local function slow(ms) tick(ms) end
	return function(ms)
		local fn = function() slow(ms) end
		A().Bus:On("LIGHT_TEST", fn)
		A().Bus:Emit("LIGHT_TEST")
		A().Bus:Off("LIGHT_TEST", fn)
	end
end
local function chat() Mock.Fire("CHAT_MSG_GUILD", "hello", "Bob-TestRealm", "", "", "Bob", "", 0, 0, "", 0, 1, BOB) end
local function begin()
	A().Role:Refresh()
	A().Features.security = true
	Sec():Stop()
	Sec().AUTO = true
	truthy(Sec():Start())
	Mock.Advance(30)
	eq(Sec():Read(), "read")
end

describe("the overload guard and the observation", function()
	before_boot(guild)

	it("the observation goes on alone, without what it writes for the others", function()
		begin()
		local tick, restore = fakeClock()
		overload(tick, byBus(tick))
		truthy(P().LightGoesOn())
		local stats, scored = Sec().state.stats, 0
		local after = A().SecurityScore.AfterRead
		A().SecurityScore.AfterRead = function() scored = scored + 1 end
		local n, reads = stats.chat + stats.chatUnknown, stats.reads
		chat()
		Mock.Advance(180)
		A().SecurityScore.AfterRead = after
		eq(stats.chat + stats.chatUnknown, n + 1, "a message in the guild chat counts")
		truthy(stats.reads > reads, "the roster is read by the two timers")
		eq(scored, 0, "nothing is written for the other officers")
		truthy(table.concat(P().DebugLines(), "\n"):find("observation goes on", 1, true))
		restore()
	end)

	it("stops too when the guard named it", function()
		begin()
		local tick, restore = fakeClock()
		local real = Sec().OnGuildChat
		Sec().OnGuildChat = function() tick(900) end
		overload(tick, chat)
		falsy(P().LightGoesOn())
		local ran = 0
		Sec().OnGuildChat = function() ran = ran + 1 end
		chat()
		eq(ran, 0)
		truthy(table.concat(P().DebugLines(), "\n"):find("it was the last", 1, true))
		Sec().OnGuildChat = real
		restore()
	end)

	it("stops when it is too slow after the pause, or does not finish", function()
		begin()
		local tick, restore = fakeClock()
		local real, ran = Sec().OnGuildChat, 0
		overload(tick, byBus(tick))
		Sec().OnGuildChat = function() ran = ran + 1 tick(P().VERY_SLOW - 1) end
		for _ = 1, 10 do chat() end
		eq(ran, 10, "not very slow")
		Sec().OnGuildChat = function() ran = ran + 1 tick(P().VERY_SLOW + 1) end
		for _ = 1, 10 do chat() end
		eq(ran, 10 + P().LIGHT_MAX)
		falsy(P().LightGoesOn())
		Sec().OnGuildChat = real
		restore()
	end)

	it("who is no officer any more, or in another guild, observes nothing, although no event says so", function()
		begin()
		local tick, restore = fakeClock()
		overload(tick, byBus(tick))
		Mock.guild.SetMyRank(3)
		Mock.Advance(120)
		falsy(Sec():IsRunning())
		restore()
		Mock.guild.SetMyRank(1)
	end)
end)
