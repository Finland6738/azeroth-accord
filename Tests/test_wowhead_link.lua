-- Importing a Wowhead talent-calculator link (M18.9; SPEC-24 §6; SPEC-10 Q113, R45): the link is only text an officer
-- pastes, read by the reading of SPEC-24 §6.1 into an Accord code (ACB1); a damaged link, a link of an unknown class, a
-- link with more talents than the game's tree, a rank over the maximum or more than 51 points say why; the link is
-- never kept, in the record, the saved data or the editor (the criterion).
--
-- The fixtures: the owner's example link (druid, 2026-11-30), read with the digits as SPEC-24 §6.1 reads them. The ranks
-- the site shows for it are not confirmed yet (SPEC-10 Q113): when the owner gives them, and a second class's link, they
-- go in LINKS below. The trees are invented for the mock client (not the game's), large enough for the digits.
local function A() return AzerothAccord end
local function WL() return AzerothAccord.WowheadLink end
local function C() return AzerothAccord.TalentCode end
local function must(v, note) truthy(v, note) return v end

local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local floor = math.floor

local OFF = "Player-1-000000FF"

-- Invented trees: { row, col, max, req }, in the order of rows then columns (the positions).
local function grid(n, cols, maxRank)
	local out = {}
	for i = 1, n do out[i] = { floor((i - 1) / cols) + 1, (i - 1) % cols + 1, maxRank, 0 } end
	return out
end
local DRUID = { grid(16, 4, 5), grid(10, 4, 5), grid(6, 4, 5) }
local WARRIOR = { grid(18, 4, 5), grid(17, 4, 5), grid(17, 4, 5) }

-- The example links and the ranks they read to, tree by tree (position -> rank).
local LINKS = {
	{ -- the owner's example (SPEC-24 §6): 36 + 0 + 15 = 51 points
		text = "https://www.wowhead.com/forever/talent-calc/druid/vgakgd5532220115001351--550311_t0/0BACDEhFjKpRsQ2BDeAf",
		cls = "DRUID", points = "36/0/15", skipped = true,
		trees = {
			{ 5, 5, 3, 2, 2, 2, 0, 1, 1, 5, 0, 0, 1, 3, 5, 1 },
			{},
			{ 5, 5, 0, 3, 1, 1 },
		},
	},
	{ -- a second class written by hand in the same shape (not the owner's: Q113 waits for one)
		text = "  www.wowhead.com/forever/talent-calc/warrior/30205-05032005  ",
		cls = "WARRIOR", points = "10/15/0", skipped = false,
		trees = { { 3, 0, 2, 0, 5 }, { 0, 5, 0, 3, 2, 0, 0, 5 }, {} },
	},
}

local function setup(myRank)
	return function(M)
		M.features = { community = true, buildkit = true }
		M.traits.Set("WARRIOR", WARRIOR)
		M.traits.Set("DRUID", DRUID)
		M.guild.Set{ name = "Accord", myRank = myRank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
		} }
	end
end

local function ranksOf(list)
	local out = {}
	for pos, rank in ipairs(list) do if rank > 0 then out[pos] = rank end end
	return out
end

describe("reading a link (SPEC-24 §6.1)", function()
	before_boot(setup())

	it("reads the example links to the ranks of the fixtures, for two classes (the criterion)", function()
		for _, ex in ipairs(LINKS) do
			local link = must(WL().Read(ex.text), ex.cls)
			eq(link.cls, ex.cls)
			eq(link.skipped, ex.skipped, ex.cls)
			for t = 1, 3 do deepEq(link.trees[t], ranksOf(ex.trees[t]), ex.cls .. " tree " .. t) end
			local result = must(WL().Import(ex.text), ex.cls)
			eq(result.cls, ex.cls)
			local build = must(C().Decode(result.code))
			eq(build.cls, ex.cls)
			eq(C().Points(build), ex.points)
			for t = 1, 3 do deepEq(build.trees[t], ranksOf(ex.trees[t]), ex.cls .. " code tree " .. t) end
			eq(build.print, A().TalentShape.Of(ex.cls).print)
			eq(result.read.fits, "ok")
		end
	end)

	it("does not care about the domain, the case or spaces, and needs no address at all", function()
		local a = must(WL().Read("talent-calc/druid/55-0-5"))
		deepEq(a.trees[1], { [1] = 5, [2] = 5 })
		deepEq(a.trees[2], {})
		deepEq(a.trees[3], { [1] = 5 })
		falsy(a.skipped)
		local b = must(WL().Read("HTTPS://EXAMPLE.ORG/classic/Talent-Calc/Druid/55 - 0 - 5"))
		deepEq(b.trees, a.trees)
		local c = must(WL().Read("talent-calc/druid/"))
		eq(c.trees[1][1], nil, "an empty build")
		local d = must(WL().Read("talent-calc/druid/55?x=1#y"))
		truthy(d.skipped, "a query is not read")
	end)

	it("says why a link cannot be read", function()
		local cases = {
			{ "", "link" }, { "hello", "link" }, { "https://www.wowhead.com/forever/item=19019", "link" },
			{ "talent-calc/deathknight/5", "link" }, { "talent-calc/druid/5a5", "link" },
			{ "talent-calc/druid/1-2-3-4", "link" }, { "talent-calc", "link" }, { string.rep("a", 600), "link" },
			{ "talent-calc/druid/" .. string.rep("1", 17), "talents" },
			{ "talent-calc/druid/0-0-0000001", "talents" },
			{ "talent-calc/druid/6", "rank" },
			{ "talent-calc/druid/5555555555555555-5555555555", "points" },
			{ "talent-calc/rogue/5", "shape" },
		}
		for _, case in ipairs(cases) do
			local result, why = WL().Import(case[1])
			isNil(result, case[1])
			eq(why, case[2], case[1])
		end
		isNil(WL().Read(nil))
		isNil(WL().Read(42))
	end)
end)

describe("the link in the editor (SPEC-24 §5.2, §6.2)", function()
	before_boot(setup(1))

	local function editor()
		truthy(A().Shell:OpenView("talents"))
		Mock.Advance(2)
		return must(A().TalentEditor:OpenNew(), "the editor opens")
	end

	it("imports into the trees, says what was not read, empties the field and never keeps the link", function()
		local d = editor()
		eq(d.cls, "WARRIOR")
		local ex = LINKS[1]
		d.link:SetText(ex.text)
		local code = must(A().TalentEditor:Import())
		eq(d.link:GetText(), "", "the field is emptied")
		eq(d.cls, "DRUID", "a new build takes the class of the link")
		eq(d.code:GetText(), code)
		eq(d.specId, "BALANCE", "the spec of the tree with the most points")
		contains(d.linkNote:GetText(), "36/0/15")
		contains(d.linkNote:GetText(), W()["BK_IMPORT_SKIPPED"])
		eq(d.tree.cells[1][1].rank, 5)
		eq(d.tree.cells[3][4].rank, 3)
		eq(d.points.spent, 51)
		eq(d.points.remaining, 0)
		d.titleBox:SetText("Moonkin raid")
		local rec = must(A().TalentEditor:Save())
		eq(rec.cls, "DRUID")
		eq(rec.code, code)
		-- nothing holds the link: the record, the saved variables, the editor's fields
		local function scan(v, seen, path)
			seen = seen or {}
			if type(v) == "string" then
				falsy(v:lower():find("talent%-calc"), "the link is kept at " .. path)
				falsy(v:find("vgakgd", 1, true), "the link is kept at " .. path)
			elseif type(v) == "table" and not seen[v] then
				seen[v] = true
				for k, x in pairs(v) do
					if type(k) == "string" or type(k) == "number" then scan(x, seen, path .. "." .. tostring(k)) end
				end
			end
		end
		scan(rec, nil, "record")
		scan(_G.AzerothAccordDB, nil, "AzerothAccordDB")
		scan(_G.AzerothAccordCharDB, nil, "AzerothAccordCharDB")
		scan(_G.AzerothAccordPersonalDB, nil, "AzerothAccordPersonalDB")
		for _, k in ipairs({ "titleBox", "code", "link" }) do scan(d[k]:GetText(), nil, k) end
		eq(#Mock.traits.forbidden, 0)
		eq(#Mock.errors, 0)
	end)

	it("says why a damaged link is refused, and a link of another class in Edit", function()
		local d = editor()
		d.link:SetText("talent-calc/druid/9")
		isNil(A().TalentEditor:Import())
		eq(d.link:GetText(), "")
		contains(d.linkNote:GetText(), W()["BK_IMPORT_ERR_RANK"])
		d.link:SetText("www.example.org/talents")
		isNil(A().TalentEditor:Import())
		contains(d.linkNote:GetText(), W()["BK_IMPORT_ERR_LINK"])
		d.link:SetText("talent-calc/druid/" .. string.rep("5", 16) .. "-55")
		isNil(A().TalentEditor:Import())
		contains(d.linkNote:GetText(), W()["BK_IMPORT_ERR_POINTS"]:format(51))
		-- a warrior build being edited does not take a druid link
		d.titleBox:SetText("Arms")
		A().TalentEditor:SetContext("level")
		A().TalentEditor:SetLevel(10)
		A().TalentEditor:Click(1, 1, "add")   -- every point spent: Save is on
		local rec = must(A().TalentEditor:Save())
		local e = must(A().TalentEditor:OpenEdit(rec.id))
		e.link:SetText(LINKS[1].text)
		local code, why = A().TalentEditor:Import()
		isNil(code)
		eq(why, "mismatch")
		eq(e.cls, "WARRIOR")
		eq(#Mock.errors, 0)
	end)
end)
