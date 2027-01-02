-- The Builds destination and the talent trees (M18.8; SPEC-24 §2, §3.2, §5.1; ADR 0034): with the switch `buildkit` off
-- the M15 page is unchanged (the criterion); on, the destination has five pages that share the class, the content and
-- the spec; a member sees the raid build of their class drawn like the game's window with the four counts and copies
-- its code (the criterion); the Dungeons chip shows only with a dungeon build; the old ids open the new page; another
-- class's trees come from the game's view configuration only out of combat, never with the game's talent window shown,
-- once per class per session, and no other call of SPEC-19 §8.6 is made (the criterion).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function B() return AzerothAccord.Builds end
local function C() return AzerothAccord.TalentCode end
local function BS() return AzerothAccord.BuildsShell end
-- the id of the menu row written as the chosen one (#443)
local function pickedRow(menu)
	for i = 1, menu.count do if menu.buttons[i].picked then return menu.buttons[i].id end end
end
local function V() return AzerothAccord.TalentsView end
local function Sh() return AzerothAccord.Shell end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local function must(v, note) truthy(v, note) return v end

local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"
local NAME = { [OFF] = "Officer", [BOB] = "Bob" }

-- Invented trees for the mock client (not the game's): { row, col, max, req }.
local TREES = {
	{ { 1, 1, 5, 0 }, { 1, 2, 5, 0 }, { 2, 1, 3, 0 }, { 2, 3, 2, 0 }, { 3, 2, 1, 2 }, { 4, 2, 5, 5 } },
	{ { 1, 2, 5, 0 }, { 1, 3, 5, 0 }, { 2, 2, 5, 0 }, { 3, 1, 2, 0 }, { 3, 3, 1, 2 }, { 5, 2, 1, 0 } },
	{ { 1, 1, 2, 0 }, { 1, 2, 5, 0 }, { 2, 2, 3, 2 }, { 3, 4, 5, 0 } },
}

local function setup(myRank, features, mage)
	return function(M)
		M.features = features or { community = true, buildkit = true }
		M.traits.Set("WARRIOR", TREES)
		if mage then M.traits.Set("MAGE", TREES) end   -- the client answers the mage's nodes only on the view config
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function printOf(cls) return A().TalentShape.Of(cls or "WARRIOR").print end

-- A code of the mock's trees: 5/5 in the first two talents of Arms, 3 in the first of Fury (13 points).
local function code(trees, print, cls)
	return must(C().Encode(cls or "WARRIOR", print or printOf(), trees or { { [1] = 5, [2] = 5 }, { [1] = 3 }, {} }))
end

local function record(n, fields)
	local t = now()
	local r = { id = "T:" .. n, author = OFF, rev = 1, time = t, cls = "WARRIOR", spec = "ARMS", ctx = "raid",
		title = "Arms", note = "", code = code(), created = t - 1000, edited = t - 1000 + n % 100, state = "open" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function taken(rec)
	local ok, why = S():Accept("builds", rec, { sender = NAME[rec.author], dist = "GUILD" })
	eq(why, nil)
	eq(ok, true)
end

local function noTalentCalls() eq(#Mock.traits.forbidden, 0, table.concat(Mock.traits.forbidden, ", ")) end

local function openPage(id)
	truthy(Sh():OpenView(id), id .. " opens")
	Mock.Advance(2)
	return Sh().views[Sh().selected].frame
end

local function keys(list)
	local out = {}
	for i, p in ipairs(list) do out[i] = p.key end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch buildkit off (the criterion: the M15 page is unchanged)", function()
	before_boot(setup(3, { community = true, buildkit = false }))

	it("keeps the Builds page in Community and shows no destination", function()
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		eq(A().Features.buildkit, false)
		falsy(A().Features.On("buildkit"))
		Mock.Slash("/accord builds")
		Mock.Advance(2)
		eq(Sh().selected, "builds")
		eq(Sh().DestOf(Sh().views.builds), "community")
		truthy(Sh().Visible(Sh().views.builds))
		for _, page in ipairs(BS().PAGES) do falsy(Sh().Visible(Sh().views[page.id]), page.id) end
		for _, d in ipairs(Sh():DestList()) do truthy(d.id ~= "build", "no Builds destination") end
		eq(A().BuildsView.rows[1].title, "Raid Arms")
		eq(Sh():Resolve("builds"), "builds")
		eq(#Mock.traits.viewCalls, 0)
		noTalentCalls()
		eq(#Mock.errors, 0)
	end)

	it("never prepares the view configuration for another class", function()
		Mock.traits.Set("MAGE", TREES)
		A().TalentShape:Reset()
		local mage = must(C().Encode("MAGE", "0000", { { [1] = 1 }, {}, {} }))
		eq(must(B().Read(mage)).fits, "none")
		eq(#Mock.traits.viewCalls, 0)
		noTalentCalls()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the destination, a member (the criterion of M18.8)", function()
	before_boot(setup(3))

	it("needs community, and opens on Talent trees from /accord builds and the old ids", function()
		truthy(A().Features.On("buildkit"))
		eq(A().Features.REQUIRES.buildkit[1], "community")
		Mock.Slash("/accord builds")
		Mock.Advance(2)
		eq(Sh().selected, "talents")
		eq(Sh().content.dest, "build")
		falsy(Sh().Visible(Sh().views.builds), "the page left Community")
		deepEq(keys(Sh():PageList("build")), { "build", "talents", "gear", "stats", "guides" })
		eq(Sh():Resolve("builds"), "talents")
		eq(Sh():Resolve("community:builds"), "talents")
		A().Config:Set("char.ui.lastView", "builds")
		eq(Sh():DefaultKey(), "talents")
		-- the rail: after Economy, before Raid (owner, 2026-12-01); a first click opens the Builds overview (M18.13)
		local order = {}
		for _, d in ipairs(Sh():DestList()) do order[#order + 1] = d.id end
		local at = {}
		for i, id in ipairs(order) do at[id] = i end
		eq(at.build, at.economy + 1)
		Sh().destLast.build = nil
		truthy(Sh():SelectDest("build"))
		eq(Sh().selected, "build")
		eq(Sh().PAGE_ICONS.talents, "park")
		eq(Sh().PAGE_ICONS.gear, "apparel")
		eq(Sh().PAGE_ICONS.stats, "analytics")
		eq(Sh().PAGE_ICONS.guides, "school")
		eq(Sh().PAGE_ICONS.build, "build")
		eq(Sh().Destination("build").icon, "build")
		truthy(A().Assets.IconCoords("park", true), "the icons are in the atlas")
		eq(#Mock.errors, 0)
	end)

	it("with the pages at the side the classes are rows of the menu of pages, and the specs are chips (#879)", function()
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		local f = openPage("talents")
		local Shell = A().Shell
		falsy(f.chrome.menu:IsShown(), "no second menu beside the menu of pages")
		falsy(f.chrome.select:IsShown())
		truthy(f.chrome.spec:IsShown(), "the specs are the chips of the page")
		local list, active = Shell.SectionsOf(Shell.views.talents)
		eq(#list, #A().Specs.ORDER, "one row for each class")
		eq(active, BS():Pick().cls)
		Shell.views.talents.showSection("MAGE")
		eq(BS():Pick().cls, "MAGE")
		eq(select(2, Shell.SectionsOf(Shell.views.talents)), "MAGE")
		eq(#Mock.errors, 0)
	end)

	it("sees the raid build of their class drawn like the game's, with the four counts, and copies its code", function()
		local t = now()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the classes are in their menu (#879)
		taken(record(t, { title = "Raid Arms" }))
		taken(record(t + 1, { title = "Raid Fury", spec = "FURY", code = code({ {}, { [1] = 5, [2] = 5 }, {} }) }))
		local shape = A().TalentShape.Of("WARRIOR")
		Mock.spells.known[shape.trees[1][1].spell] = { name = "Invented Strike", icon = 4242 }
		local f = openPage("talents")
		local p = BS():Pick()
		eq(p.cls, "WARRIOR")
		eq(p.ctx, "raid")
		eq(p.spec, "ARMS", "the first spec that has a build")
		eq(f.chrome.menu.active, "WARRIOR", "the open class has the pill (#443)")
		eq(pickedRow(f.chrome.menu), "spec:ARMS", "the class opens its specs in the menu")
		eq(f.chrome.context.active, "raid")
		falsy(f.chrome.spec:IsShown(), "no spec chips beside the menu")
		eq(f.title:GetText(), "Raid Arms")
		falsy(f.menu:IsShown(), "one build: no menu")
		-- the four counts: level 60, 51 available, 13 spent, 38 remaining
		eq(f.counts[1].value:GetText(), "60")
		eq(f.counts[2].value:GetText(), "51")
		eq(f.counts[3].value:GetText(), "13")
		eq(f.counts[4].value:GetText(), "38")
		eq(f.counts[1].label:GetText(), W()["BK_LEVEL"])
		-- the trees, game style: three panels with the client's art, the ranks, the arrows, the game's tooltip
		local tree = f.tree
		truthy(tree:IsShown())
		eq(tree.trees, 3)
		truthy(tree.cellSize >= 28 and tree.cellSize <= 40, "cells of 28 to 40")
		eq(tree.panels[1].artKind, "file")
		eq(tree.panels[1].pieces[1]:GetTexture(), "Interface\\TalentFrame\\MockArt71-TopLeft")
		local cell = tree.cells[1][1]
		eq(cell.rank, 5)
		eq(cell.label:GetText(), "5/5")
		truthy(cell.maxed)
		eq(cell.icon:GetTexture(), 4242)
		local dim = tree.cells[1][3]
		eq(dim.label:GetText(), "0/3")
		falsy(dim.chosen)
		truthy(tree.lineCount >= 3 and tree.headCount >= 3, "the prerequisite arrows")
		cell:GetScript("OnEnter")(cell)
		eq(Mock.Look(GameTooltip).spell, shape.trees[1][1].spell)
		truthy(GameTooltip:IsShown())
		cell:GetScript("OnLeave")(cell)
		isNil(cell:HasScript("OnClick") and cell:GetScript("OnClick") or nil)   -- a frame that cannot be clicked has no such script
		-- a member: Copy code and Open a code, nothing to write
		falsy(f.edit:IsShown())
		falsy(f.new:IsShown())
		f.copy:Click()
		truthy(A().CopyBox:IsShown())
		eq(A().CopyBox:GetText(), code())
		A().CopyBox:Hide()
		truthy(f.openCode:IsShown())
		noTalentCalls()
		eq(#Mock.traits.viewCalls, 0, "the own class needs no view configuration")
		eq(#Mock.errors, 0)
	end)

	it("starts on their own spec while it has a build, and the choice is shared by the five pages", function()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the classes are in their menu (#879)
		Mock.traits.Clear()
		local ranked = {}
		for t, list in ipairs(TREES) do
			ranked[t] = {}
			for i, row in ipairs(list) do ranked[t][i] = { row[1], row[2], row[3], row[4], (t == 2 and i <= 2) and 3 or 0 } end
		end
		Mock.traits.Set("WARRIOR", ranked)
		A().TalentShape:Reset()
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		taken(record(t + 1, { title = "Raid Fury", spec = "FURY", code = code({ {}, { [1] = 5 }, {} }) }))
		local f = openPage("talents")
		eq(BS():Pick().spec, "FURY", "the character's tree with the most points")
		eq(f.title:GetText(), "Raid Fury")
		truthy(BS():SetClass("MAGE"))
		Mock.Advance(1)
		eq(f.chrome.menu.active, "MAGE")
		truthy(tostring(pickedRow(f.chrome.menu)):find("^spec:"), "the class's spec is chosen in the menu")
		for _, b in ipairs(f.chrome.menu.buttons) do
			eq(b.pill:IsShown() == true, b.id == "MAGE", "no highlight stays on the class left: " .. tostring(b.id))
		end
		truthy(f.empty:IsShown())
		eq(f.empty:GetText(), W()["BUILDS_EMPTY"])
		-- the other pages show the same choice and say what is coming
		local gear = openPage("gear")
		truthy(tostring(pickedRow(gear.chrome.menu)):find("^spec:"))
		eq(gear.empty:GetText(), W()["BK_GEAR_EMPTY"])
		local overview = openPage("build")
		eq(overview.chrome.menu.active, "MAGE")
		eq(#overview.cards, 3, "one card per spec")
		for _, id in ipairs({ "stats", "guides" }) do
			local page = openPage(id)
			truthy(tostring(pickedRow(page.chrome.menu)):find("^spec:"), id)
			truthy(page.empty:IsShown(), id)
		end
		-- the class list: the client's name colour, the count, the classes without builds dim
		local rows = {}
		for _, b in ipairs(gear.chrome.menu.buttons) do rows[b.id] = b end
		eq(rows.WARRIOR.note:GetText(), "2")
		falsy(rows.ROGUE.dim, "every class in its colour, with or without builds")
		truthy(rows.ROGUE.rgb or not RAID_CLASS_COLORS)
		eq(#Mock.errors, 0)
	end)

	it("shows the Dungeons chip only while the class has a dungeon build, and Questing at the points + 9", function()
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		local f = openPage("talents")
		local ids = {}
		for i, c in ipairs(f.chrome.context.buttons) do if c:IsShown() then ids[i] = c.id end end
		deepEq(ids, { "raid", "pvp", "level" })
		eq(f.chrome.context.buttons[3].label:GetText(), W()["BK_CTX_QUESTING"])
		taken(record(t + 1, { title = "Old dungeon", ctx = "dungeon" }))
		taken(record(t + 2, { title = "Levelling Arms", ctx = "level", code = code({ { [1] = 5, [2] = 5 }, {}, {} }) }))
		Mock.Advance(2)
		deepEq(BS().Contexts("WARRIOR"), { "raid", "pvp", "level", "dungeon" })
		deepEq(BS().Contexts("MAGE"), { "raid", "pvp", "level" })
		truthy(BS():SetContext("dungeon"))
		Mock.Advance(1)
		eq(f.title:GetText(), "Old dungeon")
		truthy(BS():SetContext("level"))
		Mock.Advance(1)
		eq(f.title:GetText(), "Levelling Arms")
		eq(f.counts[1].value:GetText(), "19")     -- 10 points + 9
		eq(f.counts[2].value:GetText(), "10")
		eq(f.counts[4].value:GetText(), "0")
		falsy(BS():SetContext("nowhere"))
		eq(#Mock.errors, 0)
	end)

	it("chooses among several builds of a spec with a menu, the latest first", function()
		local t = now()
		taken(record(t, { title = "Older" }))
		taken(record(t + 5, { title = "Newer" }))
		local f = openPage("talents")
		truthy(f.menu:IsShown())
		eq(f.title:GetText(), "Newer")
		V():Choose("T:" .. t)
		eq(f.title:GetText(), "Older")
		eq(#Mock.errors, 0)
	end)

	it("says plainly when a tree cannot be drawn, and still copies the code", function()
		local t = now()
		taken(record(t, { title = "Old trees", code = code(nil, "0000") }))
		local f = openPage("talents")
		falsy(f.tree:IsShown())
		contains(f.info:GetText(), W()["BUILDS_OTHER_TREES"])
		f.copy:Click()
		truthy(A().CopyBox:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("shows one tree at a time when three do not fit even at the smallest cells", function()
		local TT = A().TalentTree
		eq(TT.GameCell({ 4, 4, 4 }, TT.GameWidth({ 4, 4, 4 })), 40)
		isNil(TT.GameCell({ 4, 4, 4 }, 300))
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		local f = openPage("talents")
		f.tree:SetOnly(2)
		local read = B().Read(code())
		f.tree:Set(read, 200)
		eq(f.tree.trees, 1)
		truthy(f.tree.panels[2]:IsShown())
		falsy(f.tree.panels[1]:IsShown())
		f.tree:SetOnly(nil)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the trees of another class (SPEC-24 §3.2, the criterion: no forbidden call)", function()
	before_boot(setup(3, nil, true))

	local function mageBuild()
		local t = now()
		A().TalentShape:Reset()
		return t
	end

	it("come from the view configuration once, for another class only, at level 60", function()
		mageBuild()
		local shape = must(A().TalentShape.Of("MAGE"), "the mage's trees")
		eq(shape.source, "view")
		eq(#Mock.traits.viewCalls, 1)
		eq(Mock.traits.viewCalls[1].spec, 62)
		eq(Mock.traits.viewCalls[1].level, 60)
		falsy(Mock.traits.viewCalls[1].combat)
		falsy(Mock.traits.viewCalls[1].frameOpen)
		A().TalentShape:Reset()                    -- a new visit of the page
		must(A().TalentShape.Of("MAGE"))
		eq(#Mock.traits.viewCalls, 1, "once per class per session")
		must(A().TalentShape.Of("WARRIOR"))
		eq(#Mock.traits.viewCalls, 1, "never for the character's own class")
		-- the character's own trees and ranks are untouched
		local mine = must(A().TalentShape.Mine())
		eq(#mine, 3)
		noTalentCalls()
		contains(table.concat(A().TalentShape:DebugLines(), "\n"), "view configuration: calls 1, classes read 1")
	end)

	it("are not prepared in combat, nor while the game's talent window is shown; later they are", function()
		mageBuild()
		Mock.world.inCombat = true
		isNil(A().TalentShape.Of("MAGE"))
		eq(#Mock.traits.viewCalls, 0)
		Mock.world.inCombat = false
		Mock.traits.frameOpen = true
		A().TalentShape:Reset()
		isNil(A().TalentShape.Of("MAGE"))
		eq(#Mock.traits.viewCalls, 0)
		Mock.traits.frameOpen = false
		A().TalentShape:Reset()
		must(A().TalentShape.Of("MAGE"))
		eq(#Mock.traits.viewCalls, 1)
		contains(table.concat(A().TalentShape:DebugLines(), "\n"), "combat 1")
		noTalentCalls()
	end)

	it("are not prepared without the client's view config id", function()
		mageBuild()
		Mock.traits.noView = true
		isNil(A().TalentShape.Of("MAGE"))
		eq(#Mock.traits.viewCalls, 0)
		Mock.traits.noView = nil
		noTalentCalls()
	end)

	it("draw a mage build on the page, and nothing calls a forbidden function", function()
		mageBuild()
		local mage = must(C().Encode("MAGE", must(A().TalentShape.Of("MAGE")).print, { { [1] = 5 }, {}, { [2] = 2 } }))
		local t = now()
		taken(record(t, { title = "Mage raid", cls = "MAGE", spec = "ARCANE", code = mage }))
		local f = openPage("talents")
		truthy(BS():SetClass("MAGE"))
		Mock.Advance(1)
		eq(f.title:GetText(), "Mage raid")
		truthy(f.tree:IsShown())
		eq(f.tree.panels[1].pieces[1]:GetTexture(), "Interface\\TalentFrame\\MockArt62-TopLeft")
		eq(#Mock.traits.viewCalls, 1)
		noTalentCalls()
		eq(#Mock.errors, 0)
	end)

	it("only Data/TalentShape.lua names the view configuration, and nothing names another talent call", function()
		for _, path in ipairs({ "AzerothAccord/UI/BuildsShell.lua", "AzerothAccord/UI/TalentsPage.lua",
			"AzerothAccord/UI/TalentTree.lua", "AzerothAccord/UI/Builds.lua", "AzerothAccord/Data/Builds.lua" }) do
			local source = must(Mock.ReadSource(path), path):gsub("%-%-[^\n]*", "")
			falsy(source:find("ViewLoadout", 1, true), path)
		end
		local source = must(Mock.ReadSource("AzerothAccord/Data/TalentShape.lua")):gsub("%-%-[^\n]*", "")
		truthy(source:find("InitializeViewLoadout", 1, true))
		falsy(source:gsub("InitializeViewLoadout", ""):find("ViewLoadout", 1, true), "ViewLoadout stays forbidden")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the destination, an officer", function()
	before_boot(setup(1))

	it("has New build and Edit, which open the window of M15.7 on the page's choice", function()
		local t = now()
		taken(record(t, { title = "Raid Arms" }))
		local f = openPage("talents")
		truthy(f.new:IsShown())
		truthy(f.edit:IsShown())
		local d = must(V():OpenNew())
		eq(d.cls, "WARRIOR")
		eq(d.ctx, "raid")
		d:Close()
		local e = must(V():OpenEdit())
		eq(e.titleBox:GetText(), "Raid Arms")
		e:Close()
		eq(#Mock.errors, 0)
	end)
end)

describe("the class menu and the builds' own specs (owner, 2026-12-01)", function()
	before_boot(function(M) M.features = { buildkit = true } M.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Me", guid = "Player-1-0000A001", rank = 1, level = 60, class = "WARRIOR", online = true } } } end)

	it("opens the chosen class's specs under it, with Guardian, Smiter and Shockadin, and Raid has its icon", function()
		local S = AzerothAccord.Specs
		local function keys(cls)
			local out = {}
			for _, row in ipairs(S.BuildOf(cls)) do out[#out + 1] = row.spec end
			return out
		end
		deepEq(keys("DRUID"), { "BALANCE", "FERAL", "RESTORATION", "GUARDIAN" })
		deepEq(keys("PRIEST"), { "DISCIPLINE", "HOLY", "SHADOW", "SMITER" })
		deepEq(keys("PALADIN"), { "HOLY", "PROTECTION", "RETRIBUTION", "SHOCKADIN" })
		eq(#S.Of("DRUID"), 3, "the raid roster and the groups keep the three trees")
		eq(S.BuildTree("DRUID", "GUARDIAN"), 2)
		local BS = AzerothAccord.BuildsShell
		truthy(BS:SetClass("DRUID"))
		truthy(BS:SetSpec("GUARDIAN"))
		local items, active = BS.MenuItems(true)
		eq(active, "DRUID", "the open class is the selected row (#443)")
		local ids = {}
		for _, it in ipairs(items) do ids[#ids + 1] = it.id end
		local at
		for i, id in ipairs(ids) do if id == "DRUID" then at = i end end
		deepEq({ ids[at + 1], ids[at + 2], ids[at + 3], ids[at + 4] },
			{ "spec:BALANCE", "spec:FERAL", "spec:RESTORATION", "spec:GUARDIAN" })
		truthy(items[at + 4].texture:find("Ability_Racial_BearForm", 1, true))
		truthy(items[at + 1].compact, "a spec is a compact child row (#372)")
		falsy(items[at].compact, "a class is a full row")
		truthy(items[at + 4].picked, "the chosen spec"); falsy(items[at + 1].picked)
		truthy(items[at + 1].tint, "the hover wash"); truthy(items[at + 1].keep)
		falsy(items[at].picked or items[at].tint or items[at].keep, "a class row is as before")
		eq(BS.CONTEXT_ICONS.raid, "dragon")
		BS.MenuSelect("PRIEST")
		eq(BS:Pick().cls, "PRIEST")
		BS.MenuSelect("spec:SMITER")
		eq(BS:Pick().spec, "SMITER")
		items, active = BS.MenuItems(true)
		eq(active, "PRIEST")
		for _, it in ipairs(items) do eq(it.picked == true, it.id == "spec:SMITER", it.id) end
		eq(#Mock.errors, 0)
	end)
end)
