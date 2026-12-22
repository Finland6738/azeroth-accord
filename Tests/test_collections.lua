-- The account's collections: mounts, pets and toys (issue #526, review I-31; SPEC-23 §2.13; SPEC-10 Q356-Q360). Its
-- done-when: the three kinds are read from the journals with their counts and shown on a page of Personal, read-only,
-- only in the personal file and never sent. Also: the old companion calls as the fallback; a client with none of the
-- functions reads nothing and shows nothing; a reading that finds nothing keeps the old list; an equal reading renews only
-- the time; the events (one timer for a burst); never in combat; the page, its chips, search and foot; the demo; the switch.
local function A() return AzerothAccord end
local function D() return AzerothAccord.Collections end
local function V() return AzerothAccord.CollectionsView end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end
local function saved() return AzerothAccord.Config.db.personal.collections end

local ME = "Player-1-0000A001"

local function def()
	return {
		mounts = {
			{ id = 1, name = "Chestnut Mare", icon = 101 },
			{ id = 2, name = "Grey Ram", icon = 102 },
			{ id = 3, name = "Black Wolf", icon = 103, collected = false },
			{ id = 4, name = "Horde Raptor", icon = 104, collected = false, hidden = true },
			{ id = 5, name = "Alliance Kodo Swap", icon = 105, hidden = true },
		},
		pets = {
			{ species = 11, name = "Cat", icon = 201 },
			{ species = 12, name = "Parrot", icon = 202 },
			{ species = 11, name = "Cat", icon = 201 },   -- two of one species
		},
		toys = {
			{ id = 21, name = "Whistle", icon = 301 },
			{ id = 22, name = "Kite", icon = 302, owned = false },
			{ id = 23, name = "Ball", icon = 303 },
		},
	}
end

local function setup(features, make)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		} }
		local d = make and make() or def()
		if next(d) ~= nil then M.collections.Set(d) end
	end
end

local function login() Mock.Advance(40) end   -- the reading comes 25 s after the login

local function ids(list)
	local out = {}
	for i, e in ipairs(list) do out[i] = e.id end
	return out
end

local function names(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.name end
	return out
end

local function calls(name) return Mock.collections.calls[name] or 0 end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of #526", function()
	before_boot(setup())

	it("reads the mounts, the pets and the toys of the account with their counts", function()
		eq(calls("GetMountIDs"), 0, "nothing is read before the delay")
		login()
		local s = D():Summary()
		eq(s[1].kind, "mounts"); eq(s[1].collected, 3); eq(s[1].total, 4, "the hidden mount that is not collected is not counted")
		eq(s[2].kind, "pets"); eq(s[2].collected, 2, "two of a species count one"); isNil(s[2].total)
		eq(s[3].kind, "toys"); eq(s[3].collected, 2, "only the toys the player has"); eq(s[3].total, 3)
		deepEq(ids(D():Get("mounts").list), { 1, 2, 5 })
		eq(D():Get("mounts").src, "journal")
		deepEq(names(D():Rows("pets")), { "Cat", "Parrot" })
		deepEq(names(D():Rows("toys")), { "Ball", "Whistle" })
		eq(#Mock.errors, 0)
	end)

	it("shows them on a page of Personal, read-only, with the page's own words", function()
		login()
		truthy(V():Open())
		Mock.Advance(1)
		eq(A().Shell.content.dest, "personal")
		local f = V().frame
		truthy(f:IsVisible())
		deepEq(names(V():Rows()), { "Alliance Kodo Swap", "Chestnut Mare", "Grey Ram" }, "sorted by name")
		eq(V().SummaryText(D():Summary()[1]), "3 of 4 mounts collected")
		V():SetKind("pets")
		eq(V().SummaryText(D():Summary()[2]), "2 pets collected", "no total for the pets")
		V():SetKind("toys")
		eq(V().SummaryText(D():Summary()[3]), "2 of 3 toys collected")
		contains(V().NameText(V():Rows()[1]), "|T303:16:16:0:0|t Ball")
		eq(#Mock.collections.forbidden, 0, "no filter set, nothing summoned")
		eq(#Mock.errors, 0)
	end)

	it("filters by name with the search of the bar", function()
		login()
		truthy(V():Open("mounts"))
		V():SetSearch("ram")
		deepEq(names(V():Rows()), { "Grey Ram" })
		V():SetSearch("nothing like this")
		deepEq(V():Rows(), {})
		V():SetSearch("")
		eq(#V():Rows(), 3)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("only on this computer", function()
	before_boot(setup())

	it("keeps the lists in the personal file only and sends nothing (traffic)", function()
		Mock.chat.ClearSent()
		login()
		truthy(V():Open())
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		eq(saved().by, ME)
		eq(saved().mounts.src, "journal")
		eq(saved().mounts.n, 4)
		eq(#saved().mounts.list, 3)
		eq(saved().toys.n, 3)
		local mine = saved().mounts.list[1]
		eq(mine.id, 1); eq(mine.n, "Chestnut Mare"); eq(mine.i, 101)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("Chestnut", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("Chestnut", 1, true))
		local text = table.concat(D():DebugLines(), "\n")
		contains(text, "Collections:")
		falsy(text:find("Chestnut", 1, true), "counts only in /accord debug")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the old companion calls", function()
	before_boot(setup(nil, function()
		return { companions = {
			MOUNT = { { creature = 900, name = "Brown Horse", spell = 458, icon = 401 }, { creature = 901, name = "Wolf", spell = 459, icon = 402 } },
			CRITTER = { { creature = 910, name = "Rat", spell = 10706, icon = 403 } },
		} }
	end))

	it("are the fallback of mounts and pets when the journals are missing, with no total", function()
		login()
		local s = D():Summary()
		eq(s[1].collected, 2); isNil(s[1].total); eq(s[1].src, "companion")
		eq(s[2].collected, 1); eq(s[2].src, "companion")
		eq(s[3].collected, 0); falsy(s[3].saved, "the toys have no old call")
		deepEq(names(D():Rows("mounts")), { "Brown Horse", "Wolf" })
		eq(D():Get("mounts").list[1].id, 458, "the spell of the old call is the id")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a client without the functions", function()
	before_boot(setup(nil, function() return {} end))

	it("reads nothing, saves nothing, shows no page and raises no error", function()
		login()
		falsy(D().Available())
		isNil(saved())
		deepEq(D():Rows("mounts"), {})
		falsy(V():Open())
		for _, p in ipairs(A().Shell:PageList("personal")) do truthy(p.key ~= "collections", "the page is not in the menu") end
		eq(D():Summary()[1].readable, false)
		contains(table.concat(D():DebugLines(), "\n"), "mounts=no")
		eq(#Mock.errors, 0)
	end)
end)

describe("a client with one journal only", function()
	before_boot(setup(nil, function() return { toys = def().toys } end))

	it("shows the page with the kinds it has, and says so for the others", function()
		login()
		truthy(D().Available())
		truthy(V():Open("toys"))
		Mock.Advance(1)
		local s = D():Summary()
		eq(s[1].readable, false); eq(s[3].readable, true); eq(s[3].collected, 2)
		V():SetKind("mounts")
		eq(V().frame.empty:GetText(), L()["COLL_NONE_MOUNTS"])
		isNil(saved().mounts)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("what a reading may change", function()
	before_boot(setup())

	it("keeps the old list when the journal answers with nothing (not filled yet)", function()
		login()
		eq(#D():Get("mounts").list, 3)
		Mock.collections.def.mounts = {}
		Mock.collections.def.pets = {}
		Mock.Fire("NEW_MOUNT_ADDED", 9)
		Mock.Advance(10)
		eq(#D():Get("mounts").list, 3, "an empty journal is no answer")
		eq(#D():Get("pets").list, 2)
		eq(#Mock.errors, 0)
	end)

	it("renews only the time for an equal reading, and says nothing on the bus", function()
		login()
		local at = saved().mounts.at
		local told = 0
		A().Bus:On("COLLECTIONS_CHANGED", function() told = told + 1 end)
		Mock.Advance(100)
		Mock.Fire("NEW_TOY_ADDED", 99)
		Mock.Advance(10)
		truthy(saved().mounts.at > at, "the time is renewed")
		eq(told, 0, "nothing changed")
		table.insert(Mock.collections.def.mounts, { id = 6, name = "White Tiger", icon = 106 })
		Mock.Fire("NEW_MOUNT_ADDED", 6)
		Mock.Advance(10)
		eq(told, 1)
		eq(#D():Get("mounts").list, 4)
		eq(D():Summary()[1].total, 5)
	end)

	it("reads again once for a burst of events", function()
		login()
		local before = calls("GetMountIDs")
		for i = 1, 5 do Mock.Fire("NEW_PET_ADDED", "BattlePet-0-" .. i) end
		Mock.Fire("COMPANION_LEARNED")
		Mock.Advance(10)
		eq(calls("GetMountIDs"), before + 1)
	end)

	it("never reads in combat, and reads when it ends", function()
		Mock.world.inCombat = true
		Mock.Advance(60)
		eq(calls("GetMountIDs"), 0)
		isNil(saved())
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(1)
		eq(calls("GetMountIDs"), 1)
		eq(#D():Get("mounts").list, 3)
	end)

	it("reads when the page opens, but not twice within a minute", function()
		login()
		local before = calls("GetMountIDs")
		truthy(V():Open())
		eq(calls("GetMountIDs"), before, "read less than a minute ago")
		Mock.Advance(70)
		truthy(A().Shell:OpenView("characters"))
		truthy(V():Open())
		Mock.Advance(1)
		eq(calls("GetMountIDs"), before + 1)
		eq(#Mock.errors, 0)
	end)

	it("leaves out broken saved entries and cuts a long name", function()
		login()
		saved().toys.list[#saved().toys.list + 1] = "junk"
		saved().toys.list[#saved().toys.list + 1] = { n = "no id" }
		eq(#D():Get("toys").list, 2)
		Mock.collections.def.toys[1].name = ("x"):rep(120)
		Mock.collections.def.toys[1].owned = true
		Mock.Advance(100)
		Mock.Fire("NEW_TOY_ADDED", 21)
		Mock.Advance(10)
		for _, e in ipairs(saved().toys.list) do truthy(type(e) == "table" and #(e.n or "") <= D().NAME_MAX) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the toy box's filter", function()
	before_boot(setup(nil, function() local d = def(); d.toyFilter = true; return d end))

	it("is only said in the foot of the page, never changed", function()
		login()
		eq(D():Summary()[3].filtered, true)
		local s = D():Summary()[3]
		contains(V().FootText(s, "Aria"), L()["COLL_FILTER"])
		contains(V().FootText(D():Summary()[1], "Aria"), "by Aria")
		falsy(V().FootText(D():Summary()[1], nil):find("by", 1, true))
		eq(#Mock.collections.forbidden, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page is in the menu when the client has the journals", function()
	before_boot(setup())

	it("is listed before and after the first reading", function()
		local function listed()
			for _, p in ipairs(A().Shell:PageList("personal")) do if p.key == "collections" then return true end end
			return false
		end
		truthy(listed(), "the journals answer from the start")
		login()
		truthy(listed())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("in the demo", function()
	before_boot(setup(nil, function() return {} end))

	it("shows invented entries, reads and writes nothing", function()
		login()
		truthy(A().Demo:Enter())
		truthy(D().Available())
		truthy(V():Open())
		Mock.Advance(1)
		truthy(#V():Rows() > 0)
		falsy(D():Read())
		truthy(A().Demo:Exit())
		isNil(saved())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off", function()
	before_boot(setup({ personal = false }))

	it("reads, writes and shows nothing", function()
		login()
		eq(calls("GetMountIDs"), 0)
		isNil(A().Config.db.personal.collections)
		falsy(D().Available())
		deepEq(D():Rows("mounts"), {})
		eq(#Mock.errors, 0)
	end)
end)
