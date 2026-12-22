-- Invite the line-up and Set the raid groups of a guild event (M32.12a; SPEC-30 §5, §14): the two buttons of the foot of the line-up, only for who
-- makes it and only on a client that has the calls; one click is one pass over the game's group, nothing is written to the guild; who is invited (online,
-- not in the group, not the player), a party that becomes a raid, the first four when alone and the others on the next click; the raid groups by
-- SetRaidSubgroup and, when a group is full, by SwapRaidSubgroup with whoever is in the way; the leader or an assistant; combat; a call that the client
-- refuses is never counted as done. Every name here is invented.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function P() return AzerothAccord.ScheduleLineup end
local function LM() return AzerothAccord.ScheduleLineupModel end
local function EI() return AzerothAccord.EventsInvite end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ANN, DAN, FAY, GUS, HAL, IVY = "Player-1-00000A0A", "Player-1-00000D0D", "Player-1-00000F0F", "Player-1-00000606", "Player-1-00000707", "Player-1-00000808"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me", [ANN] = "Ann", [DAN] = "Dan", [FAY] = "Fay", [GUS] = "Gus", [HAL] = "Hal", [IVY] = "Ivy" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 60, class = "WARRIOR", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 60, class = "PRIEST", online = true },
			{ name = "Fay", rank = 3, guid = FAY, level = 60, class = "HUNTER", online = false },
			{ name = "Gus", rank = 3, guid = GUS, level = 60, class = "WARRIOR", online = true },
			{ name = "Hal", rank = 3, guid = HAL, level = 60, class = "PALADIN", online = true },
			{ name = "Ivy", rank = 3, guid = IVY, level = 60, class = "DRUID", online = true },
		} }
	end
end

local function evening(days) return (math.floor(A().Calendar.RealmNow() / DAY) + days) * DAY + 20 * HOUR + 1800 end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
local function come(days)
	count = count + 1
	local key = ("o%d:%s:%d"):format(math.floor(evening(days) / DAY), OFF, count)
	accept({ id = "E:" .. key, author = OFF, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(days) })
	return key
end
local function size(w, h) local f = V().frame f:SetWidth(w) f:SetHeight(h or 600) Mock.RunScript(f, "OnSizeChanged") end
local function settle() Mock.Advance(2) end
local function open(key, w)
	truthy(V():Open(key))
	size(w or 1100)
	settle()
	truthy(P():Open(key))
	settle()
	return P().frame
end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function said() return P().frame.say:GetText() or "" end
local function lineup(key, groups)   -- { { char, ... } for group 1, ... }
	for g, list in ipairs(groups) do
		for _, c in ipairs(list) do truthy(LM().Move(key, c, g)) end
	end
	V():Draw()
end
local function puts(fn)
	local put, n = S().Put, 0
	S().Put = function(...) n = n + 1 return put(...) end
	fn()
	S().Put = put
	return n
end
local function member(name, guid, sub, more)
	local m = { name = name, guid = guid, inGuild = guid ~= nil, class = "WARRIOR", level = 60, subgroup = sub }
	for k, v in pairs(more or {}) do m[k] = v end
	return m
end
local function subgroup(name)
	for _, m in ipairs(Mock.group.members) do if m.name == name then return m.subgroup end end
end
local function block(path)   -- a protected call that the client refuses: it does nothing and says so
	local fire = Mock.Fire
	if path == "invite" then C_PartyInfo.InviteUnit = function() fire("ADDON_ACTION_BLOCKED", "AzerothAccord", "InviteUnit()") end
	else
		_G.SetRaidSubgroup = function() fire("ADDON_ACTION_BLOCKED", "AzerothAccord", "SetRaidSubgroup()") end
		_G.SwapRaidSubgroup = function() fire("ADDON_ACTION_BLOCKED", "AzerothAccord", "SwapRaidSubgroup()") end
	end
end

---------------------------------------------------------------------------------------------------------------------
describe("the two buttons of the foot", function()
	before_boot(setup())

	it("are there for who makes the line-up, with their words, and need seats to work on", function()
		local key = come(2)
		local f = open(key)
		truthy(f.invite:IsShown()) truthy(f.arrange:IsShown())
		falsy(f.invite:IsEnabled(), "nobody has a place yet") falsy(f.arrange:IsEnabled())
		lineup(key, { { ANN } })
		truthy(f.invite:IsEnabled()) truthy(f.arrange:IsEnabled())
		eq(A().Assets.ActionIcon("EVI_INVITE"), "person_check") eq(A().Assets.ActionIcon("EVI_ARRANGE"), "view_kanban")
	end)

	it("a client without the calls shows no button for them", function()
		local key = come(2)
		local setRaid, invite, invite2 = _G.SetRaidSubgroup, C_PartyInfo.InviteUnit, _G.InviteUnit
		_G.SetRaidSubgroup = nil
		local f = open(key)
		truthy(f.invite:IsShown()) falsy(f.arrange:IsShown())
		_G.SetRaidSubgroup, C_PartyInfo.InviteUnit, _G.InviteUnit = setRaid, nil, nil
		V():Draw()
		falsy(f.invite:IsShown()) truthy(f.arrange:IsShown())
		C_PartyInfo.InviteUnit, _G.InviteUnit = invite, invite2
		falsy(EI().Can("nothing"))
	end)
end)

describe("a member only reads the line-up", function()
	before_boot(setup{ rank = 3 })

	it("has no button for the game's group", function()
		local key = come(2)
		accept({ id = "L:" .. key, author = OFF, p = "1t1-00000A0A", of = nil })
		truthy(V():Open(key)) size(1100) settle()
		truthy(P():Open(key)) settle()
		falsy(P().frame.invite:IsShown()) falsy(P().frame.arrange:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Invite the line-up", function()
	before_boot(setup())

	it("invites who is online, group after group, and says who is offline; nothing is written", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, FAY }, { DAN, EVE } })
		Mock.group.invites = {}
		local n = puts(function() f.invite:Click() end)
		deepEq(Mock.group.invites, { "Ann", "Dan", "Eve" })
		eq(n, 0, "nothing goes to the guild")
		contains(said(), "3 invited.") contains(said(), "Offline: Fay.")
		eq(#Mock.errors, 0)
	end)

	it("alone, a party takes four: the others wait for the next click", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, DAN, EVE, BOB, HAL }, { IVY } })
		Mock.group.invites = {}
		f.invite:Click()
		deepEq(Mock.group.invites, { "Ann", "Dan", "Eve", "Bob" })
		contains(said(), "4 invited.") contains(said(), "Press again for the other 2 once they have joined.")
		eq(Mock.group.converted, 0)
		-- they joined: two in the line-up are still to come, and the group has five
		Mock.group.Set{ members = { member("Ann", ANN, 1, { inGuild = true }), member("Dan", DAN, 1, { inGuild = true }), member("Eve", EVE, 1, { inGuild = true }),
			member("Bob", BOB, 1, { inGuild = true }) } }
		Mock.group.invites = {}
		f.invite:Click()
		eq(Mock.group.converted, 1, "more than a party: a raid first")
		deepEq(Mock.group.invites, { "Hal", "Ivy" })
		contains(said(), "2 invited.") contains(said(), "The group is now a raid.") contains(said(), "4 already in your group.")
	end)

	it("who is in the group already is not asked again; with all of them in the group there is nobody to invite", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, DAN } })
		Mock.group.Set{ members = { member("Ann", ANN, 1), member("Dan", DAN, 1) } }
		Mock.group.invites = {}
		f.invite:Click()
		eq(#Mock.group.invites, 0)
		contains(said(), "Nobody to invite")
	end)

	it("only the leader of the group invites, never in combat, and a refused call is not counted", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, DAN } })
		Mock.group.Set{ members = { member("Gus", GUS, 1) } }
		Mock.group.notLeader = true
		Mock.group.invites = {}
		f.invite:Click()
		eq(#Mock.group.invites, 0) contains(said(), "Only the leader of the group can invite.")
		Mock.group.notLeader = nil
		Mock.world.inCombat = true
		f.invite:Click()
		eq(#Mock.group.invites, 0) contains(said(), "Not in combat.")
		Mock.world.inCombat = nil
		local real = C_PartyInfo.InviteUnit
		block("invite")
		f.invite:Click()
		contains(said(), "The game did not let Accord do it.")
		C_PartyInfo.InviteUnit = real
		falsy(said():find("invited.", 1, true), "a refusal is not an invitation")
	end)

	it("the model of the page: only the groups, no reserve, nobody who answered no", function()
		local key = come(2)
		open(key)
		truthy(LM().Move(key, ANN, 1)) truthy(LM().Move(key, DAN, 0)) truthy(LM().Move(key, EVE, 2))
		local people = EI().People(LM().Model(key))
		eq(#people, 2) eq(people[1].char, ANN) eq(people[1].group, 1) eq(people[2].char, EVE) eq(people[2].group, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Set the raid groups", function()
	before_boot(setup())

	it("puts who is in the raid into the groups of the line-up, and leaves the others where they are", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, DAN }, { EVE, BOB } })
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 1), member("Dan", DAN, 2), member("Eve", EVE, 1), member("Bob", BOB, 2), member("Zed", nil, 3) } }
		local n = puts(function() f.arrange:Click() end)
		eq(n, 0, "nothing goes to the guild")
		eq(subgroup("Ann"), 1) eq(subgroup("Dan"), 1) eq(subgroup("Eve"), 2) eq(subgroup("Bob"), 2) eq(subgroup("Zed"), 3)
		deepEq(Mock.group.moves, { { "set", 2, 1 }, { "set", 3, 2 } })
		contains(said(), "2 moved, 2 already right.")
		-- a second click has nothing to do
		Mock.group.moves = {}
		f.arrange:Click()
		eq(#Mock.group.moves, 0) contains(said(), "Everybody is in the right group.")
		eq(#Mock.errors, 0)
	end)

	it("a full group: the one in the way is swapped, one who is wanted there stays", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, DAN } })
		Mock.group.Set{ raid = true, members = { member("Zed1", nil, 1), member("Dan", DAN, 1), member("Zed2", nil, 1), member("Zed3", nil, 1), member("Ann", ANN, 2) } }
		-- the player is in group 1 too: five in all
		f.arrange:Click()
		eq(subgroup("Ann"), 1) eq(subgroup("Dan"), 1) eq(subgroup("Zed1"), 2, "who nobody wanted there went to the other group")
		deepEq(Mock.group.moves, { { "swap", 5, 1 } })
		contains(said(), "1 moved, 1 already right.")
	end)

	it("says who is not in the raid, and who cannot be placed", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN, EVE } })
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 2) } }
		f.arrange:Click()
		eq(subgroup("Ann"), 1)
		contains(said(), "Not in the raid: Eve.")
		-- group 1 holds five people that the line-up wants there
		local key2 = come(3)
		local f2 = open(key2)
		lineup(key2, { { ANN, DAN, EVE, BOB, HAL }, { GUS } })
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 1), member("Dan", DAN, 1), member("Eve", EVE, 1), member("Bob", BOB, 1), member("Hal", HAL, 1), member("Gus", GUS, 2) } }
		Mock.group.mySubgroup = 2
		f2.arrange:Click()
		eq(subgroup("Gus"), 2) contains(said(), "Everybody is in the right group.")
	end)

	it("only the leader or an assistant; not outside a raid; never in combat; a refusal is said", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN } })
		f.arrange:Click()
		contains(said(), "You are not in a raid group.")
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 2) } }
		Mock.group.notLeader = true
		f.arrange:Click()
		contains(said(), "Only the leader or an assistant can move players.") eq(#Mock.group.moves, 0)
		Mock.group.assistant = true
		Mock.world.inCombat = true
		f.arrange:Click()
		contains(said(), "Not in combat.") eq(#Mock.group.moves, 0)
		Mock.world.inCombat = nil
		f.arrange:Click()
		eq(subgroup("Ann"), 1, "an assistant moves players")
		Mock.group.assistant = nil
		Mock.group.notLeader = nil
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 2) } }
		local set, swap = _G.SetRaidSubgroup, _G.SwapRaidSubgroup
		block("arrange")
		f.arrange:Click()
		contains(said(), "The game did not let Accord do it.")
		falsy(said():find("moved", 1, true))
		_G.SetRaidSubgroup, _G.SwapRaidSubgroup = set, swap
	end)

	it("names with a realm and names that the game hides", function()
		local key = come(2)
		local f = open(key)
		lineup(key, { { ANN } })
		Mock.group.Set{ raid = true, members = { member("Ann", ANN, 3, { realm = "Elsewhere" }), member("Hidden", nil, 3) } }
		local real = Mock.group.members[1].name
		Mock.group.members[1].name = "Ann-Elsewhere"
		f.arrange:Click()
		eq(subgroup("Ann-Elsewhere"), 1)
		Mock.group.members[1].name = real
	end)
end)
