-- The role icons of a member from the talents (M40.1; ADR 0063, SPEC-05 §1.2): every line of the owner's rules, the talents
-- recognised in the shipped table, the two sets, the field `ri` of the own `accounts` record, and, on simulated clients,
-- what another member sees. The client is the mock's: nothing of this was tried in the game.
local function A() return AzerothAccord end
local function RI() return AzerothAccord.RoleIcons end

local ME = "Player-1-0000A001"

-- The shipped talent table, read apart from the addon (a setup runs before it is loaded).
local TABLE
local function shipped()
	if TABLE then return TABLE end
	local fake = {}
	assert(loadstring(Mock.ReadAddonFile("Data/TalentTrees.lua"), "TalentTrees"))("AzerothAccord", fake)
	TABLE = fake.TalentTrees.CLASSES
	return TABLE
end
-- The index of the talent at a place of the shipped table, and its highest rank.
local function at(cls, tree, row, col)
	for i, t in ipairs(shipped()[cls][tree]) do if t[1] == row and t[2] == col then return i, t[3] end end
end

-- The places of the exceptions, written here a second time on purpose: { tree, row, column, highest rank, icon }, as the
-- source names them (talentsforever.com, 2026-12-25). When a new Data/TalentTrees.lua fails this, look the talent up by its
-- name in the new source and change both lists.
local PLACES = {
	DRUID = { thickHide = { 2, 2, 4, 3, "inv_misc_pelt_bear_03" }, naturalReaction = { 2, 6, 4, 5, "ability_bullrush" } },
	PALADIN = { healingLight = { 1, 2, 1, 3, "spell_holy_holybolt" }, illumination = { 1, 3, 2, 5, "spell_holy_greaterheal" }, holyShock = { 1, 5, 2, 1, "spell_holy_searinglight" } },
	PRIEST = { powerInLight = { 1, 1, 1, 5, "spell_holy_searinglight" }, renewedHope = { 1, 5, 3, 5, "spell_holy_holyprotection" }, searingLight = { 2, 4, 3, 2, "spell_holy_searinglightpriest" } },
	SHAMAN = { anticipation = { 2, 3, 4, 3, "spell_nature_mirrorimage" }, toughness = { 2, 4, 1, 5, "spell_holy_devotion" }, spiritWeapons = { 2, 5, 1, 1, "ability_parry" } },
}

-- The ranks of a set: the talents named get one rank, then the tree `tree` gets the rest in its talents that no rule names.
local function ranks(cls, tree, taken, points)
	local out, named, sum = { {}, {}, {} }, {}, 0
	for key, p in pairs(PLACES[cls] or {}) do named[p[1] * 100 + at(cls, p[1], p[2], p[3])] = key end
	for _, key in ipairs(taken or {}) do
		local p = PLACES[cls][key]
		out[p[1]][at(cls, p[1], p[2], p[3])] = 1
	end
	for i, t in ipairs(shipped()[cls][tree]) do
		if not named[tree * 100 + i] and sum < (points or 20) then
			out[tree][i] = math.min(t[3], (points or 20) - sum)
			sum = sum + out[tree][i]
		end
	end
	return out
end

-- Gives the player a class with the shipped trees and these ranks.
local function trees(M, cls, first, opts)
	local list = {}
	for t = 1, 3 do
		list[t] = {}
		for i, row in ipairs(shipped()[cls][t]) do list[t][i] = { row[1], row[2], row[3], row[4], first[t][i] } end
	end
	if opts and opts.change then opts.change(list) end
	M.player.classFile = cls
	M.traits.Clear()
	M.traits.Set(cls, list, opts)
end

local function setup(cls, first, opts)
	return function(M)
		M.talentTable = not (opts and opts.noTable)
		M.player.name, M.player.level, M.player.guid = "Aria", 60, ME
		M.guild.Set{ name = "Accord", myRank = 3, members = { { name = "Aria", rank = 3, guid = ME, level = 60, class = cls, online = true } } }
		trees(M, cls, first(), opts)
		if opts and opts.second then M.traits.Second(opts.second(), opts) end
	end
end

local function read()
	local sets = A().TalentShape.Sets()
	return sets and RI().Code(Mock.player.classFile, sets), sets
end

---------------------------------------------------------------------------------------------------------------------
-- class, tree, the talents taken, the icon: every line of the owner's table (2026-12-31).
local LINES = {
	{ "DRUID", 1, {}, "caster" }, { "DRUID", 3, {}, "healer" },
	{ "DRUID", 2, {}, "melee" }, { "DRUID", 2, { "naturalReaction" }, "melee" }, { "DRUID", 2, { "thickHide" }, "melee" },
	{ "DRUID", 2, { "naturalReaction", "thickHide" }, "tank" }, { "DRUID", 1, { "naturalReaction", "thickHide" }, "caster" },
	{ "HUNTER", 1, {}, "ranged" }, { "HUNTER", 2, {}, "ranged" }, { "HUNTER", 3, {}, "melee" },
	{ "MAGE", 1, {}, "caster" }, { "MAGE", 2, {}, "caster" }, { "MAGE", 3, {}, "caster" },
	{ "WARLOCK", 1, {}, "caster" }, { "WARLOCK", 2, {}, "caster" }, { "WARLOCK", 3, {}, "caster" },
	{ "ROGUE", 1, {}, "melee" }, { "ROGUE", 2, {}, "melee" }, { "ROGUE", 3, {}, "melee" },
	{ "PALADIN", 1, {}, "healer" }, { "PALADIN", 1, { "holyShock" }, "melee" },
	{ "PALADIN", 1, { "holyShock", "healingLight" }, "healer" }, { "PALADIN", 1, { "holyShock", "illumination" }, "healer" },
	{ "PALADIN", 1, { "holyShock", "healingLight", "illumination" }, "healer" },
	{ "PALADIN", 2, {}, "tank" }, { "PALADIN", 3, {}, "melee" },
	{ "PRIEST", 2, {}, "healer" }, { "PRIEST", 3, {}, "caster" },
	{ "PRIEST", 1, {}, "healer" }, { "PRIEST", 1, { "powerInLight" }, "healer" }, { "PRIEST", 1, { "searingLight" }, "healer" },
	{ "PRIEST", 1, { "powerInLight", "searingLight" }, "caster" },
	{ "PRIEST", 1, { "powerInLight", "searingLight", "renewedHope" }, "healer" }, { "PRIEST", 1, { "renewedHope" }, "healer" },
	{ "PRIEST", 2, { "powerInLight", "searingLight" }, "healer" },
	{ "SHAMAN", 1, {}, "caster" }, { "SHAMAN", 3, {}, "healer" }, { "SHAMAN", 2, {}, "melee" },
	{ "SHAMAN", 2, { "anticipation", "toughness" }, "melee" }, { "SHAMAN", 2, { "toughness", "spiritWeapons" }, "melee" },
	{ "SHAMAN", 2, { "anticipation", "spiritWeapons" }, "melee" },
	{ "SHAMAN", 2, { "anticipation", "toughness", "spiritWeapons" }, "tank" },
	{ "WARRIOR", 1, {}, "melee" }, { "WARRIOR", 2, {}, "melee" }, { "WARRIOR", 3, {}, "tank" },
}
local function name(line) return ("%s tree %d + %s"):format(line[1], line[2], table.concat(line[3], ", ")) end

describe("the rules", function()
	it("give the icon of every line of the owner's table", function()
		for _, line in ipairs(LINES) do
			local points, taken = { 0, 0, 0 }, {}
			points[line[2]] = 31
			for _, key in ipairs(line[3]) do taken[key] = true end
			eq(RI().Pick(line[1], points, function(key) return taken[key] == true end), line[4], name(line))
		end
	end)

	it("take the tree with the most points; the same points: the first in the game's order; no points: nothing", function()
		local function none() return false end
		eq(RI().Pick("WARRIOR", { 20, 0, 31 }, none), "tank")
		eq(RI().Pick("SHAMAN", { 0, 25, 25 }, none), "melee")
		eq(RI().Pick("PRIEST", { 17, 17, 17 }, none), "healer")
		isNil(RI().Pick("WARRIOR", { 0, 0, 0 }, none))
		isNil(RI().Pick("MONK", { 1, 0, 0 }, none))
		isNil(RI().Pick("WARRIOR", nil, none))
	end)

	it("name talents that are in the shipped table, at the place and with the ranks of the source", function()
		for cls, keys in pairs(PLACES) do
			for key, p in pairs(keys) do
				local mine = RI().TALENTS[cls][key]
				deepEq({ mine[1], mine[2], mine[3] }, { p[1], p[2], p[3] }, key)
				local index, most = at(cls, p[1], p[2], p[3])
				truthy(index, key .. ": the place is in the table")
				eq(most, p[4], key .. ", its highest rank")
				eq(shipped()[cls][p[1]][index][5], p[5], key .. ", its icon")
			end
			for key in pairs(RI().TALENTS[cls]) do truthy(keys[key], key) end
		end
	end)

	it("read a field only when it is one or two of the known letters", function()
		deepEq(RI().Parse("h"), { "healer" }) deepEq(RI().Parse("mt"), { "melee", "tank" })
		deepEq(RI().Parse("c"), { "caster" }) deepEq(RI().Parse("r"), { "ranged" })
		for _, bad in ipairs({ "", "x", "hx", "xh", "hh", "hmt", "T", 7, true, { "h" } }) do isNil(RI().Parse(bad), tostring(bad)) end
		isNil(RI().Parse(nil))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the talents of the client", function()
	before_boot(setup("DRUID", function() return ranks("DRUID", 1) end))

	it("give the icon of every line, from the trees as the client says them", function()
		for _, layout in ipairs({ "spec", "gaps" }) do
			for _, line in ipairs(LINES) do
				trees(Mock, line[1], ranks(line[1], line[2], line[3]), { layout = layout })
				deepEq(RI().Parse((read())), { line[4] }, layout .. ": " .. name(line))
			end
		end
		eq(#Mock.traits.forbidden, 0, "read only")
	end)

	it("a tree that does not match the shipped table gives the plain rule, no exception", function()
		local function extra(list) list[2][at("DRUID", 2, 6, 4)][3] = 2 end   -- another highest rank: another tree
		trees(Mock, "DRUID", ranks("DRUID", 2, { "naturalReaction", "thickHide" }), { change = extra })
		eq((read()), "m")
	end)

	it("one talent more in the game's tree is a difference too", function()
		local function extra(list) list[2][#list[2] + 1] = { 7, 4, 1, 0 } end
		isNil(at("DRUID", 2, 7, 4), "a free place")
		trees(Mock, "DRUID", ranks("DRUID", 2, { "naturalReaction", "thickHide" }), { change = extra })
		eq((read()), "m")
	end)

	it("the smiter needs both of its trees to match, the shockadin his whole tree", function()
		local function other(tree, row, col) return function(list) list[tree][at("PRIEST", tree, row, col)][3] = 4 end end
		local smiter = ranks("PRIEST", 1, { "powerInLight", "searingLight" })
		trees(Mock, "PRIEST", smiter)
		eq((read()), "c")
		for _, change in ipairs({ other(1, 1, 1), other(2, 4, 3) }) do
			trees(Mock, "PRIEST", smiter, { change = change })
			eq((read()), "h")
		end
		-- without this rule a Holy Shock found by its id would count, and Healing Light would be thought not taken
		trees(Mock, "PALADIN", ranks("PALADIN", 1, { "holyShock", "healingLight" }), { change = function(list) list[1][1][3] = 1 end })
		Mock.traits.nodes[2000 + 100 + at("PALADIN", 1, 5, 2)].spell = 1311606
		eq((read()), "h")
	end)

	it("/accord debug says which tree is not the shipped one, and the game's ids of the talents", function()
		trees(Mock, "PALADIN", ranks("PALADIN", 1, { "holyShock" }))
		Mock.traits.nodes[2000 + 100 + at("PALADIN", 1, 5, 2)].spell = 1311606
		RI():Read()
		local text = table.concat(RI():DebugLines(), "\n")
		truthy(text:find("exceptions on", 1, true), text)
		truthy(text:find("holyShock 1311606 taken (id as in the source)", 1, true), text)
		truthy(text:find("healingLight %d+"), text)
		trees(Mock, "PALADIN", ranks("PALADIN", 1, { "holyShock" }), { change = function(list) list[1][1][3] = 1 end })
		RI():Read()
		text = table.concat(RI():DebugLines(), "\n")
		truthy(text:find("DIFFERENT, %d+ same, %d+ same; exceptions OFF"), text)
	end)

	it("no points: known, and no icon; no trees: not known", function()
		trees(Mock, "MAGE", { {}, {}, {} })
		eq((read()), "")
		Mock.traits.Clear()
		isNil((read()))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
local function feral() return ranks("DRUID", 2) end
local function resto() return ranks("DRUID", 3) end

describe("two sets of talents", function()
	before_boot(setup("DRUID", feral, { second = resto }))

	it("give two icons in the game's order, whichever set is active", function()
		local code, sets = read()
		eq(code, "mh") eq(#sets, 2) eq(sets[1].active, true) eq(sets[2].active, false)
		Mock.traits.Switch(2)
		code, sets = read()
		eq(code, "mh") eq(sets[1].active, false) eq(sets[2].active, true)
	end)

	it("give one icon when both say the same, or the second is empty", function()
		Mock.traits.Second(ranks("DRUID", 2)) for i = 1, #shipped().DRUID[3] do Mock.traits.nodes[11300 + i].rank2 = 0 end
		eq((read()), "m")
		for _, n in pairs(Mock.traits.nodes) do n.rank2 = 0 end
		eq((read()), "m")
	end)

	it("the second one not readable: the icon of the active set, no error", function()
		Mock.traits.second.config = false
		eq((read()), "m")
		C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() error("no") end
		eq((read()), "m")
		C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return 99 end   -- a config with nothing in it
		eq((read()), "m")
		C_SpecializationInfo.GetCombatConfigIDForSpecGroup = function() return 7 end    -- the active one again
		eq((read()), "m")
		C_SpecializationInfo.GetActiveSpecGroup, GetNumSpecGroups = nil, nil
		eq((read()), "m")
		C_SpecializationInfo = nil
		eq((read()), "m")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the field of the own record", function()
	before_boot(setup("DRUID", feral, { second = resto }))
	local function mine() return A().Store:Get("accounts", ME) end
	local function learn(tree, rank) for i = 1, #shipped().DRUID[tree] do Mock.traits.Learn("DRUID", tree, i, rank) end end

	it("goes out with the first publication, never the talents", function()
		truthy(A().Accounts:Publish())
		eq(mine().ri, "mh")
		for key, v in pairs(mine()) do falsy(tostring(key):find("talent"), key) if key ~= "ri" then falsy(v == "mh") end end
		local again, why = A().Accounts:Publish()
		eq(again, false) eq(why, "unchanged")
	end)

	it("a change of the role alone is a new record, ten minutes after the last one at the latest", function()
		A().Accounts.AUTO = true
		Mock.Advance(12)
		truthy(A().Accounts:Publish() or mine())
		local rev = mine().rev
		learn(2, 0) learn(1, 1)
		Mock.Fire("TRAIT_CONFIG_UPDATED", 7) Mock.Fire("PLAYER_TALENT_UPDATE")
		Mock.Advance(3)
		deepEq(RI():Of(ME), { "caster", "healer" }, "the player sees the own icons at once")
		eq(mine().ri, "mh") eq(mine().rev, rev, "not yet: the last publication was under 10 minutes ago")
		Mock.Advance(A().Accounts.IL_MIN)
		eq(mine().ri, "ch") eq(mine().rev, rev + 1)
	end)

	it("a change of the active set sends nothing", function()
		A().Accounts.AUTO = true
		Mock.Advance(12)
		truthy(A().Accounts:Publish() or mine())
		local rev = mine().rev
		Mock.traits.Switch(2)
		Mock.Advance(A().Accounts.IL_MIN + 60)
		eq(mine().rev, rev)
	end)

	it("talents that cannot be read keep the value already published; no points take it away", function()
		truthy(A().Accounts:Publish())
		local list = Mock.traits.classes
		Mock.traits.classes = {}
		RI().state.code = nil
		eq(A().Accounts:BuildRecord().ri, "mh")
		Mock.traits.classes = list
		learn(2, 0)
		for _, n in pairs(Mock.traits.nodes) do n.rank2 = 0 end
		RI().state.code = nil
		isNil(A().Accounts:BuildRecord().ri)
		truthy(A().Accounts:Publish())
		isNil(mine().ri)
	end)

	it("the owner rule accepts the record, and one with a value nobody knows gives no icon", function()
		local rec = { id = ME, author = ME, token = "T", chars = { { guid = ME, name = "Aria" } } }
		for _, v in ipairs({ "h", "mh", "zz", 7 }) do rec.ri = v eq(A().Accounts.ValidRecord(rec), true, tostring(v)) end
		local bob = "Player-1-00000B0B"
		A().Store:Records("accounts")[bob] = { id = bob, author = bob, rev = 1, time = 1, token = "B", chars = { { guid = bob } }, ri = "zz" }
		isNil(RI():Of(bob))
		A().Store:Records("accounts")[bob].ri = "tr"
		deepEq(RI():Of(bob), { "tank", "ranged" })
		contains(table.concat(RI():DebugLines()), "Role icons: own")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("what another member sees (simulated clients)", function()
	-- client 1 is a druid; client 2 another member; client 3 stands for an older version, which does not know the field
	local function world(second)
		return Sim.new{ clients = 3, seed = 401, latency = 0.1, accounts = true, setup = function(M, i)
			M.talentTable = true
			if i == 1 then
				trees(M, "DRUID", feral())
				if second then M.traits.Second(resto()) end
			end
		end }
	end
	local function sees(sim, who, want, limit)
		local ri, guid = sim:client(who):addon().RoleIcons, sim:client(1):guid()
		return sim:advanceUntil(function() local got = ri:Of(guid) return got ~= nil and table.concat(got, " ") == want end, limit)
	end
	local function old(sim)
		local a = sim:client(3):addon()
		a.RoleIcons.ForRecord = function() return nil end
		return a
	end

	it("the icon, and the new one after a change of talents", function()
		local sim = world(false)
		local before = old(sim)
		truthy(sees(sim, 2, "melee", 300), "the icon arrives")
		local one = sim:client(1)
		sim:advance(60)
		for i = 1, #shipped().DRUID[2] do one.Mock.traits.Learn("DRUID", 2, i, 0) end
		for i = 1, #shipped().DRUID[1] do one.Mock.traits.Learn("DRUID", 1, i, 1) end
		one.Mock.Fire("TRAIT_CONFIG_UPDATED", 7)
		sim:advance(60)
		falsy(sees(sim, 2, "caster", 1), "not yet: ten minutes between two publications")
		truthy(sees(sim, 2, "caster", 15 * 60), "the change arrives")
		truthy(sim:advanceUntil(function() local r = before.Store:Get("accounts", one:guid()) return r and r.ri == "c" end, 120),
			"the client that does not use the field keeps the record")
		eq(before.Accounts.ValidRecord(before.Store:Get("accounts", one:guid())), true)
	end)

	it("two icons for two sets", function()
		local sim = world(true)
		truthy(sees(sim, 2, "melee healer", 300))
		local M = sim:client(2):addon().RosterModel
		local entry = { guid = sim:client(1):guid() }
		eq(M.HasRole(entry, "damage"), true) eq(M.HasRole(entry, "healer"), true) eq(M.HasRole(entry, "tank"), false)
	end)
end)
