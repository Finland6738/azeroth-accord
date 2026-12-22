-- Combat and dungeons (issue #580): what Accord puts off while the player fights, and that nothing is lost by it.
local function A() return AzerothAccord end

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = "Player-1-0000A001", rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = "Player-1-0000B002", rank = 3, online = true, class = "MAGE", level = 60 },
	} }
end

local function change()
	Mock.guild.members[2].level = 59
	Mock.Fire("GUILD_ROSTER_UPDATE")
end

describe("combat and instances (#580)", function()
	before_boot(guild)

	it("never rebuilds the roster in combat, and rebuilds it after", function()
		local R = A().Roster
		Mock.Advance(60)
		R:Watch()
		R:Members()
		local builds = R.state.builds
		Mock.world.inCombat = true
		change()
		Mock.Advance(10)
		eq(R:ByGUID("Player-1-0000B002").level, 60, "the list built before the fight")
		eq(#R:Members(), 3)
		eq(R.state.builds, builds, "no rebuild")
		eq(R:IsComplete(), false, "nothing is removed on a stale list")
		truthy(R.state.stale > 0)
		Mock.world.inCombat = false
		Mock.Advance(R.REBUILD_DELAY + 1)
		eq(R.state.builds, builds + 1)
		eq(R:ByGUID("Player-1-0000B002").level, 59)
		R:Unwatch()
	end)

	it("builds a first list even in combat", function()
		A().Roster:Reset()
		Mock.world.inCombat = true
		eq(#A().Roster:Members(), 3)
		Mock.world.inCombat = false
	end)

	it("shows the costs in /accord debug", function()
		local text = table.concat(A().Roster:DebugLines(), "\n")
		A().Roster:Members()
		text = table.concat(A().Roster:DebugLines(), "\n") .. table.concat(A().Sync:DebugLines(), "\n")
			.. table.concat(A().Transport:DebugLines(), "\n")
		contains(text, "rebuild cost")
		contains(text, "combat: ")
		contains(text, "queue peak")
	end)
end)

describe("the send queue under a backlog (#580)", function()
	it("lets a repeated keyed message keep the place of the first", function()
		local Tr = A().Transport
		Tr:Reset()
		Mock.world.inCombat = false
		local first = Tr:Send("WHISPER", { t = "REQ", s = "*", a = { 1 } }, { target = "Bob", key = "k", keepPlace = true })
		local other = Tr:Send("WHISPER", { t = "REQ", s = "*", a = { 2 } }, { target = "Bob" })
		local again = Tr:Send("WHISPER", { t = "REQ", s = "*", a = { 1 } }, { target = "Bob", key = "k", keepPlace = true })
		eq(Tr:Pending("WHISPER"), 2)
		eq(Tr.state.queue[1], again)
		eq(Tr.state.queue[2], other)
		eq(again.seq, first.seq)
		Tr:Reset()
	end)
end)
