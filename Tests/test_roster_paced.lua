-- The roster is rebuilt in slices also when a reader finds it stale (#685): in the owner's report of 2026-12-10 the
-- readers had rebuilt it in their own frame 64 times, up to 31.8 ms. The harness lets a reader rebuild at once for the
-- other tests; here the switch has the value of the game.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Roster end

local MEMBERS = 73
local function guidOf(i) return ("Player-1-%08X"):format(0xB000 + i) end

local function guild()
	local members = {}
	for i = 1, MEMBERS - 1 do
		members[i] = { name = "Member" .. i, guid = guidOf(i), rank = 3, level = 60, online = i < 17, class = "MAGE" }
	end
	Mock.guild.Set{ name = "Accord", myRank = 0, members = members }
end

-- A list just built, older than the gap after a rebuild, with the reads of the game.
local function built()
	Mock.Advance(60)
	R():Members()
	R().PACED_READS, R().READ_MIN, R().WATCHED_MIN, R().CLUB_EVERY, R().SHARED_KEEP = true, 120, 5, 300, true
	Mock.Advance(200)
	if R():IsStale() then R():Members() Mock.Advance(200) end
	eq(R():IsStale(), false)
end

local function change(i, field, value)
	Mock.guild.members[i][field] = value
	Mock.Fire("GUILD_ROSTER_UPDATE")
end

-- A clock that moves `cost` ms at every read of it.
local function fakeClock(cost)
	local real, t = debugprofilestop, 0
	debugprofilestop = function() t = t + cost return t end
	return function() debugprofilestop = real end
end

describe("a reader of a stale roster (#685)", function()
	before_boot(guild)

	it("gets the list as it is at once, and the rebuild follows in slices under the cap", function()
		built()
		local E = A().Executor
		E:Reset()
		local builds, list = R().state.builds, R().state.list
		local updates = 0
		A().Bus:On("ROSTER_UPDATED", function() updates = updates + 1 end)
		change(1, "level", 59)
		for _ = 1, 10 do
			eq(R():Members(), list, "the list as it was")
			eq(R():ByGUID(guidOf(1)).level, 60)
			eq(R():Count(), MEMBERS)
		end
		eq(R().state.builds, builds, "nothing is rebuilt in the reader's frame"); eq(updates, 0)
		eq(R():IsComplete(), false, "nobody is removed because of it")
		local restore = fakeClock(0.05)
		Mock.Advance(2)
		restore()
		eq(R().state.builds, builds + 1, "one rebuild for all the readers, soon after"); eq(updates, 1)
		eq(R():ByGUID(guidOf(1)).level, 59); eq(R():IsComplete(), true)
		local s = E:Stats().byLabel["roster rebuild"]
		truthy(s.steps > 2, "in slices: " .. s.steps)
		truthy(s.worst <= E.CAP + 1, "worst step " .. s.worst .. " ms")
		T.log(("  %d steps, the worst %.2f ms of %.2f ms in all"):format(s.steps, s.worst, s.total))
	end)

	it("does not wait for the rebuild of the background, and starts only one", function()
		built()
		R().BackgroundTick = function() end   -- no fresh answer of the server meanwhile
		local builds = R().state.builds
		change(1, "level", 58)
		R():Members()
		Mock.Advance(1)
		R():Members()
		eq(R().state.builds, builds + 1, "not after the 120 s of the background")
		Mock.Advance(300)
		eq(R().state.builds, builds + 1, "the timer of the background found nothing to do")
	end)

	it("keeps the gap after a rebuild", function()
		built()
		change(1, "level", 57)
		R():Members()
		Mock.Advance(1)
		local builds = R().state.builds
		change(1, "level", 56)
		for _ = 1, 5 do R():Members() Mock.Advance(1) end
		eq(R().state.builds, builds)
		Mock.Advance(R().READ_MIN)
		eq(R().state.builds, builds + 1)
		eq(R():ByGUID(guidOf(1)).level, 56)
	end)

	it("rebuilds in an instance too, never in a fight", function()
		built()
		local builds = R().state.builds
		Mock.world.inInstance, Mock.world.instanceType = true, "party"
		Mock.world.inCombat = true
		change(1, "level", 55)
		R():Members()
		Mock.Advance(10)
		eq(R().state.builds, builds)
		Mock.world.inCombat = false
		R():Members()
		Mock.Advance(2)
		eq(R().state.builds, builds + 1)
		Mock.world.inInstance, Mock.world.instanceType = false, nil
	end)

	it("does not take rows read before the change for the new ones", function()
		built()
		local G = A().Compat.Guild
		G.KEEP = 5
		G.Roster()   -- another module read the roster a moment before the event
		Mock.Advance(1)
		change(1, "rank", 6)
		eq(R():Member(guidOf(1)).rankIndex, 6)
		R():Members()
		Mock.Advance(1)
		eq(R():IsStale(), false); eq(R():ByGUID(guidOf(1)).rankIndex, 6)
	end)

	it("builds the first list at once", function()
		R().PACED_READS = true
		R():Reset()
		eq(#R():Members(), MEMBERS)
	end)

	it("neither reads nor rebuilds while the guild is in doubt (#683)", function()
		built()
		A().Role.LOSS_READS = { 3, 10 }
		local builds, inGuild = R().state.builds, IsInGuild
		local name, count = GetGuildInfo, GetNumGuildMembers
		IsInGuild, GetGuildInfo, GetNumGuildMembers = function() return false end, function() end, function() return 0, 0, 0 end
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
		truthy(A().Role:Unsure())
		eq(#R():Members(), MEMBERS); notNil(R():Member(guidOf(1)), "the list answers")
		Mock.Advance(2)
		eq(R().state.builds, builds); eq(#R():Members(), MEMBERS)
		IsInGuild, GetGuildInfo, GetNumGuildMembers = inGuild, name, count
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
		R():Members()
		Mock.Advance(2)
		eq(R().state.builds, builds + 1); eq(#R():Members(), MEMBERS)
	end)
end)

describe("what decides on a member or a rank asks the game, not the stale list (#685)", function()
	before_boot(guild)

	it("Roster:Member gives who joined, who left and the rank now, with one read per change", function()
		built()
		local before = R():ByGUID(guidOf(2))
		eq(R():Member(guidOf(2)), before, "an up-to-date list answers by itself")
		local calls, real = 0, GetGuildRosterInfo
		GetGuildRosterInfo = function(...) calls = calls + 1 return real(...) end
		Mock.guild.members[3] = { name = "Newcomer", guid = guidOf(900), rank = 4, level = 1, online = true, class = "MAGE" }
		change(1, "rank", 5)
		local builds = R().state.builds
		calls = 0   -- what other modules read at the event does not count
		eq(R():Member(guidOf(1)).rankIndex, 5); eq(R():ByGUID(guidOf(1)).rankIndex, 3, "the list itself is not touched")
		isNil(R():Member(guidOf(3))); notNil(R():ByGUID(guidOf(3)))
		local new = R():Member(guidOf(900))
		eq(new.short, "Newcomer"); eq(new.rankIndex, 4); eq(new.online, true); eq(#new.professions, 0)
		eq(R():Member(guidOf(2)), before, "nothing changed for this one")
		eq(calls, MEMBERS, "one read for all of them"); eq(R().state.builds, builds)
		GetGuildRosterInfo = real
	end)

	it("a roster the game gives in part does not make anybody a stranger", function()
		built()
		local real = GetNumGuildMembers
		Mock.guild.members[4].name = nil   -- a row with no readable name
		Mock.Fire("GUILD_ROSTER_UPDATE")
		notNil(R():Member(guidOf(4)), "fewer rows than the game counts: the list answers")
		GetNumGuildMembers = function() return 0, 0, 0 end
		Mock.Fire("GUILD_ROSTER_UPDATE")
		notNil(R():Member(guidOf(5)), "no rows: the list answers")
		GetNumGuildMembers = real
	end)

	it("the writes: the officers' queue, a trial, an order, a like, the four eyes", function()
		A().Features.econ = true
		built()
		Mock.guild.members[3] = { name = "Newcomer", guid = guidOf(900), rank = 4, level = 1, online = true, class = "MAGE" }
		change(1, "rank", 5)
		local Ops = A().OfficerOps
		eq(Ops:Resolve({ per = {}, action = "remove" }, guidOf(1)).fromRank, 5, "the rank as it is now")
		eq(select(2, Ops:Resolve({ per = {}, action = "remove" }, guidOf(3))), "gone")
		local _, why = A().Trials:Start(guidOf(3), 14)
		eq(why, "unknown", "who left gets no trial")
		truthy(A().Trials:Start(guidOf(900), 14), "who just joined does")
		eq(A().Orders:CanOrder(guidOf(3)), false); eq(A().Orders:CanOrder(guidOf(900)), true)
		eq(A().Likes:StateOf(guidOf(3)), "nobody"); eq(A().Likes:StateOf(guidOf(900)), "can")
		eq(R().state.byGUID[guidOf(900)], nil, "while the list is still the old one")
	end)
end)
