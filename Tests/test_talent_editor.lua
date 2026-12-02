-- The officers' talent editor on the Talent trees page (M18.9; SPEC-24 §4.1, §4.2, §5.2): a click adds a rank, a right
-- click removes one, Shift all of them; the game's rules apply while clicking (5 points per row of the same tree, the
-- required talent at its highest rank, at most Available points, no rank off a talent another one needs) and a refused
-- click says why; the level of a Questing build gives Available and is never saved; no new Dungeons build; pasting a
-- code and "Use my talents" stay, with "Save anyway"; a member has no edit buttons and cannot open the editor (the
-- criterion). Nothing calls a talent function of SPEC-19 §8.6.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Builds end
local function C() return AzerothAccord.TalentCode end
local function E() return AzerothAccord.TalentEditor end
local function V() return AzerothAccord.TalentsView end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local function must(v, note) truthy(v, note) return v end

local OFF = "Player-1-000000FF"

-- Invented trees for the mock client (not the game's): { row, col, max, req }.
--   tree 1: 1 (1,1) 5/5, 2 (1,2) 5/5, 3 (2,1) 3, 4 (2,3) 2, 5 (3,2) 1 needs 2, 6 (4,2) 5 needs 5
local TREES = {
	{ { 1, 1, 5, 0 }, { 1, 2, 5, 0 }, { 2, 1, 3, 0 }, { 2, 3, 2, 0 }, { 3, 2, 1, 2 }, { 4, 2, 5, 5 } },
	{ { 1, 2, 5, 0 }, { 1, 3, 5, 0 }, { 2, 2, 5, 0 }, { 3, 1, 2, 0 }, { 3, 3, 1, 2 }, { 5, 2, 1, 0 } },
	{ { 1, 1, 2, 0 }, { 1, 2, 5, 0 }, { 2, 2, 3, 2 }, { 3, 4, 5, 0 } },
}

local function setup(myRank, ranked)
	return function(M)
		M.features = { community = true, buildkit = true }
		local trees = TREES
		if ranked then
			trees = {}
			for t, list in ipairs(TREES) do
				trees[t] = {}
				for i, row in ipairs(list) do trees[t][i] = { row[1], row[2], row[3], row[4], (t == 2 and i == 1) and 5 or 0 } end
			end
		end
		M.traits.Set("WARRIOR", trees)
		M.guild.Set{ name = "Accord", myRank = myRank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
		} }
	end
end

local function noTalentCalls() eq(#Mock.traits.forbidden, 0, table.concat(Mock.traits.forbidden, ", ")) end

local function page()
	truthy(A().Shell:OpenView("talents"))
	Mock.Advance(2)
	return A().Shell.views.talents.frame
end

local function ranks(d, t) return d.trees[t] end

describe("the editor, an officer (SPEC-24 §5.2)", function()
	before_boot(setup(1))

	it("opens from New build on the page's choice, with Raid, PvP and Questing and no Dungeons", function()
		local f = page()
		truthy(f.new:IsShown())
		f.new:Click()
		local d = must(E().dialog)
		truthy(d:IsShown())
		eq(d.cls, "WARRIOR")
		eq(d.ctx, "raid")
		local ids = {}
		for i, c in ipairs(d.context.choices or {}) do ids[i] = c.id end
		deepEq(ids, { "raid", "pvp", "level" })
		truthy(d.tree:IsShown(), "the trees, empty")
		eq(d.tree.trees, 3)
		eq(d.points.spent, 0)
		eq(d.points.available, 51)
		falsy(d.levelSel:IsShown(), "no level outside Questing")
		falsy(d.remove:IsShown(), "nothing to remove in New")
		eq(#Mock.errors, 0)
	end)

	it("applies the game's rules while clicking, and says why a click did nothing", function()
		page()
		local d = must(E():OpenNew())
		-- a row needs 5 points in the rows above
		eq(E():Click(1, 3, "add"), 0)
		contains(d.why:GetText(), W()["BK_WHY_ROW"]:format(5))
		-- a prerequisite at its highest rank: 5 needs 2 at 5/5
		eq(E():Click(1, 1, "add", true), 5, "Shift: all the ranks")
		eq(ranks(d, 1)[1], 5)
		eq(E():Click(1, 1, "add"), 0)
		contains(d.why:GetText(), W()["BK_WHY_MAX"])
		eq(E():Click(1, 3, "add", true), 3)
		eq(E():Click(1, 4, "add", true), 2, "row 3 opens at 10")
		eq(E():Click(1, 5, "add"), 0)
		contains(d.why:GetText(), W()["BK_WHY_REQ"])
		eq(E():Click(1, 2, "add", true), 5)
		eq(E():Click(1, 5, "add"), 1)
		-- the code follows the clicks, and the four counts
		local build = must(C().Decode(d.code:GetText()))
		deepEq(build.trees[1], { [1] = 5, [2] = 5, [3] = 3, [4] = 2, [5] = 1 })
		eq(d.points.spent, 16)
		eq(d.points.remaining, 35)
		eq(d.specId, "ARMS", "the spec follows the tree with the most points")
		-- removing: not what another talent needs, not what a row further down needs
		eq(E():Click(1, 2, "remove"), 0)
		contains(d.why:GetText(), W()["BK_WHY_NEEDED"])
		-- 15 points above row 3 (5 + 5 + 3 + 2): a rank off talent 3 leaves 14, still the 10 row 3 needs
		eq(E():Click(1, 3, "remove", true), 3)
		eq(d.points.spent, 13)
		eq(#Mock.errors, 0)
	end)

	it("keeps the rows below served when ranks come off", function()
		page()
		local d = must(E():OpenNew())
		E():Click(1, 1, "add", true)
		E():Click(1, 2, "add", true)
		E():Click(1, 5, "add")                   -- row 3: 10 points above
		eq(E():Click(1, 1, "remove"), 0)
		contains(d.why:GetText(), W()["BK_WHY_BELOW"])
		eq(ranks(d, 1)[1], 5)
		eq(E():Click(1, 5, "remove"), 1)
		eq(E():Click(1, 1, "remove", true), 5, "Shift: to zero")
		isNil(ranks(d, 1)[1])
		eq(E():Click(1, 1, "remove"), 0)
		eq(d.why:GetText() == nil or not d.why:GetText():find("%a"), true, "nothing to say for an empty talent")
		noTalentCalls()
	end)

	it("takes clicks on the cells: left adds, right removes; read only, the page's cells take none", function()
		local f = page()
		local d = must(E():OpenNew())
		local cell = d.tree.cells[1][1]
		local up = must(cell:GetScript("OnMouseUp"))
		up(cell, "LeftButton")
		eq(ranks(d, 1)[1], 1)
		up(cell, "LeftButton")
		up(cell, "RightButton")
		eq(ranks(d, 1)[1], 1)
		cell:GetScript("OnEnter")(cell)
		truthy(GameTooltip:IsShown())
		cell:GetScript("OnLeave")(cell)
		truthy(cell.state, "a state layer shows the cell the click goes to")
		d.titleBox:SetText("Arms")
		E():SetContext("level")
		E():SetLevel(10)   -- one point, spent: Save is on
		must(E():Save())
		local shown = f.tree.cells[1][1]
		isNil(shown:GetScript("OnMouseUp"), "the page is read only")
		noTalentCalls()
		eq(#Mock.errors, 0)
	end)

	it("Questing: the level gives Available, is never saved, and Edit opens at the points + 9", function()
		page()
		local d = must(E():OpenNew())
		E():SetContext("level")
		truthy(d.levelSel:IsShown())
		E():SetLevel(14)
		eq(d.points.level, 14)
		eq(d.points.available, 5)
		eq(E():Click(1, 1, "add", true), 5)
		eq(E():Click(1, 2, "add"), 0)
		contains(d.why:GetText(), W()["BK_WHY_POINTS"])
		E():SetLevel(70)
		eq(d.level, 60)
		E():SetLevel(3)
		eq(d.level, 10)
		eq(d.points.remaining, -4, "a lower level shows the points over")
		d.titleBox:SetText("Questing Arms")
		local no, over = E():Save()
		falsy(no)
		eq(over, "over", "points over the level: no Save")
		falsy(d.ok:IsEnabled())
		E():SetLevel(14)
		eq(d.points.remaining, 0)
		truthy(d.ok:IsEnabled(), "all the points spent: Save is on")
		local rec = must(E():Save())
		eq(rec.ctx, "level")
		isNil(rec.level, "the level is not a field of the record")
		local keys = {}
		for k in pairs(rec) do keys[#keys + 1] = k end
		truthy(B().ValidRecord(rec), "a v0.18 client accepts it: " .. table.concat(keys, ","))
		local e = must(E():OpenEdit(rec.id))
		eq(e.level, 14, "5 points + 9")
		falsy(e.context:IsEnabled(), "a build keeps its content")
		truthy(e.remove:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("pastes a code, warns of the rules it breaks with Save anyway, and refuses a new Dungeons build", function()
		page()
		local d = must(E():OpenNew())
		E():SetContext("level")
		E():SetLevel(10)   -- one point: the pasted code spends it all
		local shape = A().TalentShape.Of("WARRIOR")
		local broken = must(C().Encode("WARRIOR", shape.print, { { [5] = 1 }, {}, {} }))
		d.code:SetText(broken)
		eq(ranks(d, 1)[5], 1)
		truthy(d.warnings:IsShown())
		d.titleBox:SetText("Pasted")
		local ok, why = E():Save()
		falsy(ok)
		eq(why, "warnings")
		eq(d.ok:GetLabel(), W()["BUILDS_SAVE_ANYWAY"])
		must(E():Save())
		-- not a code: say so, and the trees stay empty
		d = must(E():OpenNew())
		d.code:SetText("ACB1.nonsense")
		contains(d.status:GetText(), W()["BUILDS_ERR_FORMAT"])
		eq(d.points.spent, 0)
		-- a Dungeons build cannot be made any more (Builds:Save, SPEC-24 §4.1)
		local rec, bad = B():Save(nil, { cls = "WARRIOR", spec = "ARMS", ctx = "dungeon", title = "Old", note = "",
			code = broken })
		isNil(rec)
		eq(bad, "context")
		eq(#Mock.errors, 0)
	end)

	it("counts the unspent talents at the top right, and saves only with every point spent (owner, 2026-12-02)", function()
		page()
		local d = must(E():OpenNew())
		eq(d.unspent.value:GetText(), "51")
		eq(d.unspent.label:GetText(), W()["BK_UNSPENT"])
		falsy(d.ok:IsEnabled(), "nothing spent: no Save")
		contains(d.status:GetText(), W()["BK_SAVE_UNSPENT"]:format(51))
		E():Click(1, 1, "add", true)
		eq(d.unspent.value:GetText(), "46", "the counter goes down while clicking")
		d.titleBox:SetText("Half")
		local ok, why = E():Save()
		falsy(ok)
		eq(why, "unspent")
		-- the heads as in the game: the spec's icon with the tree's points on it, and the name
		local p = d.tree.panels[1]
		truthy(p.icon:IsShown(), "the spec's icon above the tree")
		eq(p.badge.text:GetText(), "5")
		eq(p.head:GetText(), A().Specs.Name(A().Specs.Of("WARRIOR")[1].spec))
		E():Cancel(); E():Cancel()
		eq(#Mock.errors, 0)
	end)

	it("Cancel asks over changes; Remove asks, then removes", function()
		page()
		local d = must(E():OpenNew())
		E():Click(1, 1, "add")
		falsy(E():Cancel())
		eq(d.cancel:GetLabel(), W()["BUILDS_CONFIRM"])
		truthy(E():Cancel())
		falsy(d:IsShown())
		d = must(E():OpenNew())
		E():SetContext("level")
		E():SetLevel(10)
		E():Click(1, 1, "add")
		d.titleBox:SetText("To remove")
		local rec = must(E():Save())
		local e = must(E():OpenEdit(rec.id))
		local ok, why = E():Remove()
		falsy(ok)
		eq(why, "confirm")
		eq(e.remove:GetLabel(), W()["BUILDS_CONFIRM"])
		must(E():Remove())
		isNil(B():Get(rec.id))
		eq(#Mock.errors, 0)
	end)

	it("draws three panels of one width that fit the page, with a scroll bar for the rest (#392)", function()
		page().new:Click()
		local d = must(E().dialog)
		local p = d.tree.panels
		eq(p[1]:GetWidth(), p[2]:GetWidth())
		eq(p[2]:GetWidth(), p[3]:GetWidth())
		local Tree = A().TalentTree
		-- a tree of 11 rows and 4 columns (590 points at the largest cells) fits the page shown
		local size = must(Tree.GameCell({ 4, 4, 4 }, E().WIDTH - 2 * E().PAD, 11, E().VIEW))
		truthy(Tree.GameHeight(11, size) <= E().VIEW, "fits the height")
		truthy(Tree.GameHeight(11, Tree.GAME_CELL_MAX) > E().VIEW, "would not at the largest cells")
		truthy(d.bar2, "the page has a scroll bar")
		eq(d.bar2:IsShown(), (d.scroll.height or 0) > E().VIEW)
		E():Cancel()
	end)

	it("is not opened in combat", function()
		page()
		Mock.world.inCombat = true
		isNil(E():OpenNew())
		Mock.world.inCombat = false
	end)
end)

describe("Use my talents (SPEC-24 §5.2)", function()
	before_boot(setup(1, true))

	it("puts the character's talents in the trees, read only", function()
		page()
		local d = must(E():OpenNew())
		must(E():UseMine())
		eq(ranks(d, 2)[1], 5)
		eq(d.specId, "FURY")
		noTalentCalls()
		eq(#Mock.errors, 0)
	end)
end)

describe("a member (the criterion: no edit buttons)", function()
	before_boot(setup(3))

	it("has no New or Edit, and the editor does not open", function()
		local shape
		local f = page()
		falsy(f.new:IsShown())
		falsy(f.edit:IsShown())
		isNil(E():OpenNew())
		isNil(V():OpenNew())
		shape = A().TalentShape.Of("WARRIOR")
		truthy(shape)
		eq(#Mock.errors, 0)
	end)
end)
