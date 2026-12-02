-- The shape of the talent trees (M15.6; SPEC-19 §8.4, SPEC-10 Q73, R28, R29): read from the client (the mock's C_Traits,
-- read only) in each layout the client may have, else from the generated table; the client and the table give the same
-- print; the client wins; a snapshot of /accord debug talents reads back; nothing changes a talent (§8.6).
local function A() return AzerothAccord end
local function Sh() return AzerothAccord.TalentShape end
local function must(v, note) truthy(v, note) return v end

-- The invented trees of Tests/fixtures/talent-data-sample.json, as tools/make_talent_trees.py wrote them in
-- Tests/fixtures/TalentTrees-sample.lua: { row, col, max, req }.
local FIXTURE = "TalentTrees-sample.lua"   -- in Tests/fixtures/
local WARRIOR = {
	{ { 1, 1, 5, 0, 2 }, { 1, 2, 5, 0, 5 }, { 2, 1, 3, 0 }, { 2, 3, 2, 0 }, { 3, 2, 1, 2, 1 }, { 4, 2, 5, 5 } },
	{ { 1, 2, 5, 0, 3 }, { 1, 3, 5, 0 }, { 2, 2, 5, 0 }, { 3, 1, 2, 0 }, { 3, 3, 1, 2 }, { 5, 2, 1, 0 } },
	{ { 1, 1, 2, 0 }, { 1, 2, 5, 0 }, { 2, 2, 3, 2 }, { 3, 4, 5, 0 } },
}

-- The generated sample table, loaded as the addon would load Data/TalentTrees.lua.
local function sampleTable()
	local source = must(Mock.ReadFixture(FIXTURE), FIXTURE)
	local chunk = must(loadstring(source, FIXTURE))
	local fake = {}
	chunk("AzerothAccord", fake)
	return must(fake.TalentTrees, FIXTURE)
end

local function withClient(layout, opts)
	return function(M)
		M.features = { community = true }
		local o = { layout = layout }
		for k, v in pairs(opts or {}) do o[k] = v end
		M.traits.Set("WARRIOR", WARRIOR, o)
	end
end

local function noTalentCalls() eq(#Mock.traits.forbidden, 0, table.concat(Mock.traits.forbidden, ", ")) end

---------------------------------------------------------------------------------------------------------------------
describe("the shape from the client (SPEC-19 §8.4 point 1)", function()
	before_boot(withClient("spec"))

	it("reads the character's class: rows, columns, ranks, prerequisites and spells", function()
		local shape = must(Sh().Of("WARRIOR"))
		eq(shape.source, "client")
		eq(#shape.trees[1], 6)
		eq(#shape.trees[3], 4)
		local t = shape.trees[1]
		eq(t[1].row, 1) eq(t[1].col, 1) eq(t[1].max, 5)
		eq(t[5].row, 3) eq(t[5].col, 2) eq(t[5].req, 2)
		eq(t[6].req, 5)
		eq(shape.trees[2][1].col, 2, "the columns of the class's grid, not of the tree")
		eq(shape.trees[3][4].col, 4)
		truthy(t[1].spell)
		matches(shape.print, "^%x%x%x%x$")
		noTalentCalls()
	end)

	it("gives the same print as the generated table, and the client wins", function()
		local tables = sampleTable()
		local fromClient = must(Sh().FromClient("WARRIOR"))
		Sh().SetTable(tables)
		local fromTable = must(Sh().FromTable("WARRIOR"))
		eq(fromTable.source, "table")
		eq(fromTable.print, fromClient.print, "the same trees from either source")
		eq(Sh().Of("WARRIOR").source, "client")
		eq(Sh().stats().mismatch, 0)
		Sh().SetTable(nil)
	end)

	it("reads the character's own ranks, read only (Use my talents)", function()
		local trees, shape = Sh().Mine()
		must(trees)
		eq(trees[1][1], 2)
		eq(trees[1][2], 5)
		eq(trees[1][5], 1)
		eq(trees[2][1], 3)
		eq(next(trees[3]), nil)
		local code = must(A().TalentCode.Encode("WARRIOR", shape.print, trees))
		truthy(A().TalentCode.Fits(must(A().TalentCode.Decode(code)), shape))
		noTalentCalls()
	end)

	it("writes a snapshot that reads back to the same print", function()
		local text = Sh().Snapshot("WARRIOR")
		matches(text, "^talents WARRIOR\n")
		falsy(text:find("Testchar", 1, true), "no name")
		local cls, groups = Sh().ParseSnapshot(text)
		eq(cls, "WARRIOR")
		eq(#groups[1], 6)
		eq(must(Sh().FromNodes(cls, groups)).print, Sh().Of("WARRIOR").print)
		A():OnDebugCommand("debug talents")
		noTalentCalls()
	end)

	it("gives nothing for a class the client does not answer for (R29)", function()
		local ok, why = Sh().FromClient("MAGE")
		eq(ok, nil)
		eq(why, "tree")
		eq(Sh().Of("MAGE"), nil)
	end)
end)

describe("the layouts the client may have (SPEC-19 §8.4)", function()
	local prints = {}
	for _, case in ipairs({ { "spec" }, { "sub" }, { "gaps" }, { "config" }, { "spec", { scale = 437 } } }) do
		describe(case[1] .. (case[2] and " at another scale" or ""), function()
			before_boot(withClient(case[1], case[2]))
			it("splits the three trees and gives the same print", function()
				local shape = must(Sh().FromClient("WARRIOR"))
				eq(#shape.trees[1], 6)
				eq(#shape.trees[2], 6)
				eq(#shape.trees[3], 4)
				prints[#prints + 1] = shape.print
				eq(prints[#prints], prints[1])
				noTalentCalls()
			end)
		end)
	end
end)

describe("the split of one client tree (#392)", function()
	before_boot(withClient("spec"))

	local function nodesAt(cols)
		local nodes = {}
		for i, c in ipairs(cols) do nodes[i] = { id = i, x = c * 600 + 7, y = 0 } end
		return nodes
	end

	it("does not cut inside a tree that has an empty column", function()
		-- tree 1 uses columns 0 and 3 (1 and 2 empty), tree 2 columns 5-8, tree 3 columns 10-13
		local cut1, cut2 = Sh().Cuts(nodesAt({ 0, 3, 5, 6, 7, 8, 10, 11, 12, 13 }))
		truthy(cut1 and cut2)
		truthy(cut1 > 3 * 600 + 7 and cut1 < 5 * 600 + 7, "between trees 1 and 2")
		truthy(cut2 > 8 * 600 + 7 and cut2 < 10 * 600 + 7, "between trees 2 and 3")
	end)

	it("refuses a split that leaves a tree wider than four columns", function()
		eq(Sh().Cuts(nodesAt({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17 })), nil)
	end)

	it("refuses a shape with a tree of one talent or wider than four columns, and does not keep it", function()
		local one = { { id = 1, x = 0, y = 0, max = 1 } }
		local three = { { id = 2, x = 0, y = 0, max = 1 }, { id = 3, x = 600, y = 0, max = 1 }, { id = 4, x = 0, y = 600, max = 1 } }
		local three2 = { { id = 5, x = 0, y = 0, max = 1 }, { id = 6, x = 600, y = 0, max = 1 }, { id = 7, x = 0, y = 600, max = 1 } }
		eq(Sh().FromNodes("WARRIOR", { three, three2, one }), nil, "a tree of one talent")
		local wide = { { id = 8, x = 0, y = 0, max = 1 }, { id = 9, x = 600, y = 0, max = 1 }, { id = 10, x = 3000, y = 0, max = 1 } }
		eq(Sh().FromNodes("WARRIOR", { three, three2, wide }), nil, "a tree six columns wide")
		truthy(Sh().FromNodes("WARRIOR", { three, three2,
			{ { id = 11, x = 0, y = 0, max = 1 }, { id = 12, x = 600, y = 0, max = 1 }, { id = 13, x = 1800, y = 0, max = 1 } } }))
	end)

	it("reads the client again after an implausible answer", function()
		Mock.traits.Set("WARRIOR", { WARRIOR[1], WARRIOR[2], { { 1, 1, 2, 0 } } })
		eq(Sh().Of("WARRIOR"), nil, "one talent in the third tree: refused")
		Mock.traits.trees = {}
		Mock.traits.Set("WARRIOR", WARRIOR)
		eq(must(Sh().Of("WARRIOR")).source, "client", "not kept: read again")
	end)
end)

describe("another class (R29)", function()
	before_boot(function(M)
		M.features = { community = true, buildkit = false }   -- M15's rule; the view configuration of M18.8 is tested
		                                                      -- in test_builds_destination
		M.traits.Set("WARRIOR", WARRIOR)
		M.traits.Set("MAGE", WARRIOR, { other = true })
		M.traits.Set("ROGUE", WARRIOR)
	end)

	it("is read from the client when it answers, else from the table, else not at all", function()
		eq(must(Sh().Of("MAGE")).source, "client")
		eq(Sh().Of("ROGUE"), nil, "the client does not answer and there is no table")
		local tables = sampleTable()
		tables.CLASSES.ROGUE = tables.CLASSES.WARRIOR
		Sh().SetTable(tables)
		local rogue = must(Sh().Of("ROGUE"))
		eq(rogue.source, "table")
		eq(rogue.print, Sh().Of("WARRIOR").print)
		Sh().SetTable(nil)
		noTalentCalls()
	end)

	it("keeps the client's trees when the table differs (R28)", function()
		local tables = sampleTable()
		tables.CLASSES.MAGE = { { { 1, 1, 1, 0 } }, { { 1, 1, 1, 0 } }, { { 1, 1, 1, 0 } } }
		Sh().SetTable(tables)
		eq(Sh().Of("MAGE").source, "client")
		eq(Sh().stats().mismatch, 1)
		matches(Sh():DebugLines()[1], "prints that differ 1")
		Sh().SetTable(nil)
	end)
end)

describe("without the client's talent API", function()
	before_boot(function(M) M.features = { community = true } end)

	it("has no shape, and a build shows its code and note only", function()
		local ok, why = Sh().FromClient("WARRIOR")
		eq(ok, nil)
		eq(why, "config")
		eq(Sh().Of("WARRIOR"), nil)
		local code = must(A().TalentCode.Encode("WARRIOR", "1234", { { [1] = 1 }, {}, {} }))
		eq(must(A().Builds.Read(code)).fits, "none")
		eq(Sh().Snapshot("WARRIOR"), "talents WARRIOR\nnone config")
	end)
end)

describe("nothing changes a talent (SPEC-19 §8.6, BLD-05)", function()
	it("names no function that would in the files of M15.6", function()
		for _, path in ipairs({ "AzerothAccord/Data/TalentShape.lua", "AzerothAccord/Data/TalentCode.lua",
			"AzerothAccord/Data/Builds.lua" }) do
			local source = Mock.ReadSource(path)
			notNil(source, path)
			source = source:gsub("%-%-[^\n]*", "")   -- the comments name them to say they are never called
			-- the one call SPEC-24 §3.2 allows (the view configuration, M18.8), in Data/TalentShape.lua only
			source = source:gsub("InitializeViewLoadout", "")
			for _, word in ipairs({ "Purchase", "Refund", "SetSelection", "CommitConfig", "LoadConfig", "ImportLoadout",
				"SaveConfig", "RequestNewConfig", "DeleteConfig", "SwitchTo", "ViewLoadout", "LearnTalent",
				"StageConfig", "ResetTree", "RollbackConfig" }) do
				falsy(source:find(word, 1, true), path .. ": " .. word)
			end
		end
	end)
end)
