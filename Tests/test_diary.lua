-- The character diary (M19.13; SPEC-23 §2.10; SPEC-10 Q189, Q200). Its done-when: a level and an epic item read by two
-- different modules show in one diary, in order. Also: the baseline invents no past; the first raid boss kill, with the
-- lockouts as the fallback; a profession at its maximum and Exalted; the cap; the page, its filters and the age of each
-- entry; a hidden or deleted character; nothing is sent; the demo; the switch.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function D() return AzerothAccord.Diary end
local function V() return AzerothAccord.DiaryView end
local function saved() return AzerothAccord.Config.db.personal.diary end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local CLOTH, THUNDERFURY, BLADE, CROWN = 2589, 19019, 17076, 16921
local ARGENT, STORMWIND = 529, 72

local function items(M)
	M.items.info = {
		[CLOTH] = { name = "Linen Cloth", quality = 1 },
		[THUNDERFURY] = { name = "Thunderfury", quality = 5 },
		[BLADE] = { name = "Bonereaver's Edge", quality = 4 },
		[CROWN] = { name = "Halo of Transcendence", quality = 4 },
	}
	M.items.cached = { [CLOTH] = true, [CROWN] = true }
end

local function setup(features, extra)
	return function(M)
		M.features = features or { personal = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.player.name, M.player.level = "Aria", 58
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 58, class = "PALADIN", online = true },
		} }
		items(M)
		M.containers.Set(0, { { CLOTH, 5 } })
		if extra then extra(M) end
	end
end

local function login() Mock.Advance(40) end   -- every login read: the registry, bags, worn, profs, reps, lockouts

local function kinds(list)
	local out = {}
	for i, e in ipairs(list) do out[i] = e.k end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.13", function()
	before_boot(setup())

	it("shows a level and an epic item, read by two different modules, in one diary in order", function()
		login()
		eq(#D():Entries(), 0, "the first read is only the baseline")
		-- the inventory reads an epic the client has not loaded yet: it is asked for, then written
		Mock.Advance(60)
		Mock.containers.Set(0, { { CLOTH, 5 }, { THUNDERFURY, 1 } })
		Mock.containers.Changed()
		Mock.Advance(2)
		-- the registry reads a level
		Mock.Advance(60)
		Mock.player.level = 59
		Mock.Fire("PLAYER_LEVEL_UP", 59)
		Mock.Advance(1)
		local list = D():Entries({ guid = ME })
		deepEq(kinds(list), { "levelup", "epic" })
		eq(list[1].v, 59); eq(list[2].v, THUNDERFURY)
		truthy(list[1].at > list[2].at)
		-- moving the item away and back is no new entry
		Mock.containers.Set(0, { { CLOTH, 5 } })
		Mock.containers.Changed()
		Mock.Advance(2)
		Mock.containers.Set(0, { { THUNDERFURY, 1 }, { CLOTH, 5 } })
		Mock.containers.Changed()
		Mock.Advance(2)
		eq(#D():Entries(), 2)
		-- the page: one diary, newest first, with the age
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 2)
		contains(V().EntryText(V().rows[1]), "59")
		contains(V().EntryText(V().rows[2]), "Thunderfury")
		local tip = V().TipLines(V().rows[2])
		contains(tip[2].text, "ago")
		contains(V().frame.since:GetText(), "The diary starts on ")
		V():SetKind("epic")
		eq(#V().rows, 1)
		V():SetKind("all")
		V():SetSearch("level")
		eq(#V().rows, 1)
		V():SetSearch("")
		V():SetChar(ME)
		eq(#V().rows, 2)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("no invented past", function()
	before_boot(setup(nil, function(M)
		-- what the character already had before M19.13: none of it becomes an entry
		M.player.level = 60
		M.containers.Set(0, { { CLOTH, 5 }, { CROWN, 1 } })
		M.containers.worn = { [16] = BLADE }
		M.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = {} } }
		M.progress.factions = {
			{ header = "Alliance" },
			{ id = STORMWIND, name = "Stormwind", standing = 8, value = 42500, lo = 42000, hi = 43000 },
			{ id = ARGENT, name = "Argent Dawn", standing = 7, value = 30000, lo = 21000, hi = 42000 },
		}
		M.timers.saved = { { name = "Molten Core", reset = 3 * 86400, raid = true, bosses = { { "Lucifron", true } } } }
	end))

	it("takes the first read of every source as the baseline", function()
		login()
		Mock.Advance(5)   -- the worn epic the client loads
		eq(#D():Entries(), 0)
		local d = saved()[ME]
		eq(d.lv, 60)
		truthy(d.items[CROWN]); truthy(d.items[BLADE])
		truthy(d.pm[171]); truthy(d.ex[STORMWIND]); truthy(d.bosses["lucifron"])
		for _, s in ipairs({ "bags", "worn", "profs", "reps", "saved" }) do truthy(d.src[s], s) end
		-- the next login reads the same: still nothing
		Mock.Relog(3600, function()
			Mock.player.guid, Mock.player.level = ME, 60
		end)
		login()
		eq(#D():Entries(), 0)
		-- what is new after the baseline is written
		Mock.progress.factions[3].standing = 8
		Mock.Fire("UPDATE_FACTION")
		Mock.Advance(40)
		deepEq(kinds(D():Entries()), { "exalted" })
		eq(D():Entries()[1].n, "Argent Dawn")
		contains(V().EntryText(D():Entries()[1]), "Exalted with Argent Dawn")
		eq(#Mock.errors, 0)
	end)

	it("does not take an empty reading as the baseline", function()
		Mock.progress.factions = {}
		login()
		isNil(saved()[ME].src.reps)
		Mock.progress.factions = { { id = STORMWIND, name = "Stormwind", standing = 8, value = 42500, lo = 42000, hi = 43000 } }
		Mock.Fire("UPDATE_FACTION")
		Mock.Advance(40)
		truthy(saved()[ME].src.reps)
		eq(#D():Entries(), 0, "Stormwind was Exalted before")
		eq(#Mock.errors, 0)
	end)

	it("writes a profession that reaches its maximum", function()
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = {} },
			{ name = "Herbalism", skillLine = 182, rank = 299, maxRank = 300, recipes = {} } }
		login()
		Mock.tradeskill.own[2].rank = 300
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(5)
		local list = D():Entries()
		deepEq(kinds(list), { "profmax" })
		eq(list[1].v, 182)
		contains(V().EntryText(list[1]), "Herbalism at 300")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an epic already owned that the client loads only later (PER-05)", function()
	before_boot(setup(nil, function(M)
		M.containers.worn = { [16] = BLADE }
		M.items.info[BLADE] = nil   -- the client does not load it in this session
	end))

	it("stays in the baseline after a /reload, and never becomes an entry", function()
		login()
		local d = saved()[ME]
		truthy(d.src.worn)
		truthy(d.wait[BLADE], "kept as waiting")
		Mock.Reload()
		Mock.items.info[BLADE] = { name = "Bonereaver's Edge", quality = 4 }
		login()
		Mock.Advance(5)
		eq(#D():Entries(), 0, "no epic entry for an item already owned")
		d = saved()[ME]
		truthy(d.items[BLADE]); isNil(d.wait[BLADE])
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the raid bosses", function()
	before_boot(setup(nil, function(M)
		M.world.inInstance, M.world.instanceType, M.world.instanceName = true, "raid", "Molten Core"
	end))

	it("writes the first kill once, with the lockouts as the fallback", function()
		login()
		Mock.Fire("BOSS_KILL", 672, "Ragnaros")
		Mock.Advance(5)   -- the lockouts are read again: Ragnaros shows killed, no second entry
		local list = D():Entries()
		deepEq(kinds(list), { "boss" })
		eq(list[1].v, 672); eq(list[1].n, "Ragnaros"); eq(list[1].x, "Molten Core")
		contains(V().EntryText(list[1]), "First kill: Ragnaros (Molten Core)")
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * 86400, raid = true,
			bosses = { { "Ragnaros", true }, { "Majordomo Executus", true } } } }
		Mock.Fire("BOSS_KILL", 672, "Ragnaros")   -- a second kill: nothing
		Mock.Advance(5)
		deepEq(kinds(D():Entries()), { "boss", "boss" }, "Majordomo from the lockouts only")
		eq(D():Entries()[1].n, "Majordomo Executus")
		-- a dungeon boss is no raid boss
		Mock.world.instanceType = "party"
		Mock.Fire("BOSS_KILL", 1084, "Onyxia")
		Mock.Advance(5)
		eq(#D():Entries(), 2)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the cap and the characters", function()
	before_boot(setup())

	it("keeps at most 300 entries per character, the oldest go", function()
		login()
		for level = 59, 400 do D():Level(ME, level) end
		local d = saved()[ME]
		eq(#d.list, D().MAX)
		eq(d.list[1].v, 400 - D().MAX + 1)
		eq(d.list[#d.list].v, 400)
		eq(#Mock.errors, 0)
	end)

	it("leaves out a hidden character and forgets a deleted one", function()
		login()
		Mock.Relog(60, function()
			Mock.player.guid, Mock.player.name, Mock.player.level = ALT, "Grom", 20
			Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
			Mock.guild.Leave()
		end)
		login()
		Mock.player.level = 21
		Mock.Fire("PLAYER_LEVEL_UP", 21)
		Mock.Advance(1)
		Mock.Relog(60, function()
			Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 58
			Mock.player.classFile, Mock.player.classId = "PALADIN", 2
		end)
		login()
		eq(#D():Entries(), 1)
		eq(D():Entries()[1].char, "Grom")
		truthy(R():Hide(ALT, true))
		eq(#D():Entries(), 0)
		truthy(R():Hide(ALT, false))
		truthy(R():Delete(ALT))
		isNil(saved()[ALT])
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("only on this computer", function()
	before_boot(setup())

	it("sends nothing and keeps the diary in the Personal file only (traffic)", function()
		login()
		Mock.chat.ClearSent()
		Mock.player.level = 59
		Mock.Fire("PLAYER_LEVEL_UP", 59)
		Mock.containers.Set(0, { { CROWN, 1 } })
		Mock.containers.Changed()
		Mock.Advance(5)
		truthy(V():Open())
		Mock.Advance(5)
		eq(#D():Entries(), 2)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("levelup", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("levelup", 1, true))
		local text = table.concat(D():DebugLines(), "\n")
		contains(text, "Diary: 1 character(s), 2 entr(ies)")
		falsy(text:find("Aria", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("in the demo", function()
	before_boot(setup())

	it("shows invented entries and writes nothing", function()
		login()
		truthy(A().Demo:Enter())
		truthy(V():Open())
		Mock.Advance(1)
		truthy(#V().rows > 0)
		falsy(D():Level(ME, 99))
		truthy(A().Demo:Exit())
		eq(saved()[ME].lv, 58)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off", function()
	before_boot(setup({ personal = false }))

	it("reads, writes and shows nothing", function()
		login()
		Mock.Fire("PLAYER_LEVEL_UP", 59)
		Mock.Advance(1)
		isNil(A().Config.db.personal.diary)
		deepEq(D():Entries(), {})
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a narrow page (issue #755, step 4)", function()
	before_boot(setup())

	local function width(f, w)
		f:SetWidth(w)
		Mock.RunScript(f, "OnSizeChanged")
	end
	local function counting(frame)
		local n, clear = { n = 0 }, frame.ClearAllPoints
		frame.ClearAllPoints = function(self, ...) n.n = n.n + 1 return clear(self, ...) end
		return n
	end

	it("has the characters in a field in the card's first row under 700 points, and the card takes the page", function()
		login()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		truthy(A().Demo:Enter())
		truthy(V():Open())
		Mock.Advance(1)
		local f = V().frame
		width(f, 1000)
		truthy(f.chars:IsShown()); falsy(f.pick and f.pick:IsShown())
		local _, rel = f.card:GetPoint(1)
		eq(rel, f.chars, "the card is beside the menu")
		-- something typed, a kind and a character chosen
		local chars = V():Chars()
		truthy(#chars >= 2, "the demo has characters")
		V():SetChar(chars[2].guid)
		V():SetKind("levelup")
		local kind, char = V().kind, V().char
		local moved = counting(f.card)
		width(f, 650)
		falsy(f.chars:IsShown()); truthy(f.pick:IsShown())
		eq(moved.n, 1, "the card moves once, not twice")
		width(f, 650)
		width(f, 600)
		eq(moved.n, 1, "and not again while the page stays narrow")
		_, rel = f.card:GetPoint(1)
		eq(rel, f, "the card has the whole page")
		eq(f.pick:Selected(), char, "the field says whose diary it is")
		eq(V().char, char); eq(V().kind, kind, "nothing was lost")
		local _, body = f.body:GetPoint(1)
		eq(body, f.card)
		eq(select(5, f.body:GetPoint(1)), -(V().CARD_PAD + A().Widgets.PICK_ROW), "the row of the field is above the table")
		-- a choice in the field is the menu's
		f.pick:Select(V().ALL)
		eq(V().char, V().ALL); eq(f.chars.active, V().ALL)
		width(f, 1000)
		truthy(f.chars:IsShown()); falsy(f.pick and f.pick:IsShown())
		eq(moved.n, 2)
		eq(select(5, f.body:GetPoint(1)), -V().CARD_PAD)
		eq(V().kind, kind)
		eq(#Mock.errors, 0)
	end)

	it("is narrow in the guild window whatever the width", function()
		login()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		truthy(V():Open())
		local f = V().frame
		A().Shell.content.mode = "tab"
		width(f, 1000)
		falsy(f.chars:IsShown()); truthy(f.pick:IsShown())
		A().Shell.content.mode = "window"
		eq(#Mock.errors, 0)
	end)
end)
