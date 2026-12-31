-- TalentShape: the shape of a class's three talent trees (rows, columns, highest ranks, prerequisites), from the
-- generated table Data/TalentTrees.lua, with the client's spells where its reading matches; from the client alone for a
-- class the table does not have (M15.6; SPEC-19 §8.4, SPEC-10 Q73, R28, R29; ADR 0030; #994). Lua 5.1.
--
-- A shape is { cls, print, source = "client" | "view" | "table", trees = { [1..3] = { [position] = talent } } } where a
-- talent is { row, col, max, req = the position of its prerequisite in the same tree or 0, spell = its spell id or nil,
-- icon = the file name of its icon or nil, node = the client's node id or nil }. Positions count from 1 by row, then
-- column; rows and columns count from the first one the tree uses (1), so two sources that place a tree differently on
-- the screen still agree. The print is 4 hex digits of Hash.Fast over every talent in order (tree, row, column, highest
-- rank, prerequisite): two clients with the same trees give the same print, whichever source they had.
--
-- The client (all read only, all in the Forever API dump, ADR 0002):
--   C_ClassTalents.GetActiveConfigID, C_ClassTalents.GetTraitTreeForSpec, C_Traits.GetConfigInfo, C_Traits.GetTreeNodes,
--   C_Traits.GetNodeInfo (posX, posY, maxRanks, visibleEdges, subTreeID, entryIDs, activeRank), C_Traits.GetEntryInfo,
--   C_Traits.GetDefinitionInfo (spellID).
-- The three trees: one tree per spec (GetTraitTreeForSpec of the game's spec ids, Data/Specs.lua) when they differ; else
-- the nodes of the one tree, split by their sub-tree when there are three, else by the pair of posX gaps that leaves
-- three trees of at most 4 columns (TalentShape.Cuts, #392). Rows and columns are the node positions rounded to the
-- grid (the smallest step between two values). Before both, the positions are cleaned (TalentShape.Clean, #445): Forever
-- gives some nodes a coordinate ten times too big or a few units off the grid. A client shape with a tree of fewer than 3 talents or more than 4
-- columns is refused and not kept in the session cache, so a later read can give the whole trees. [verify] in M15.8 on Forever:
-- the trees of the character's class, and whether C_Traits.GetNodeInfo answers for another class's nodes with the
-- character's config (R29). Nothing here buys, refunds, saves, loads or previews a talent (SPEC-19 §8.6).
-- The view configuration (M18.8, SPEC-24 §3.2, SPEC-10 Q116, R46; only with the switch `buildkit` on): when the
-- character's config does not give another class's trees, C_ClassTalents.InitializeViewLoadout(specID, 60) prepares
-- the game's view config (the one the talent window shows another class with; it does not touch the character's
-- talents or saved configs) and the nodes are read on it (Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID [verify]: not in
-- the dump). Only here, only for another class, out of combat, never while the game's talent window is shown, at most
-- once per class per session. C_ClassTalents.ViewLoadout and every other call of SPEC-19 §8.6 stay forbidden.
--
--   TalentShape.Of(classFile)          the shape (the table wins, with the client's spells), or nil: no source
--   TalentShape.FromClient(classFile)  the shape read from the client, or nil and why
--   TalentShape.FromTable(classFile)   the shape of the table, or nil
--   TalentShape.FromView(classFile)    the shape read on the game's view config (M18.8), or nil and why
--   TalentShape.Art(classFile, tree)   the client's picture of a tree: { file = name } (the spec's `background`) or
--                                      { kit = name } (the tree's uiTextureKit), or nil (M18.8)
--   TalentShape.FromNodes(classFile, groups)   the shape of nodes already read: groups = { { node, ... } x1..3 }
--   TalentShape.Print(shape)           the 4 hex digits
--   TalentShape.Clean(nodes)           copies of the nodes with the broken positions repaired (#445)
--   TalentShape.Mine()                 the character's own ranks { { [position] = rank } x3 } and the shape, or nil
--   TalentShape.Sets()                 the character's sets of talents (one, or two with the second specialisation), in the
--                                      game's order: { { active, points = { n1, n2, n3 }, same = { [tree] = true when it is
--                                      the shipped one }, cells = { [TalentShape.Cell(tree, row, col)] = rank },
--                                      ids = { [cell] = spell } }, ... }, or nil (M40.1)
--   TalentShape.Snapshot(classFile)    the text of `/accord debug talents`: the client's nodes as read (no names)
--   TalentShape.ParseSnapshot(text)    the groups of nodes of such a text, for Tests/test_talent_shape.lua
--   TalentShape:Reset(), TalentShape:DebugLines(), TalentShape.SetTable(t) (tests)
-- No switch of its own; no local data (a session cache only).
local ADDON_NAME, ns = ...
ns = ns or {}
local TalentShape = {}
ns.TalentShape, ns.modules = TalentShape, ns.modules or {}
ns.modules.TalentShape = TalentShape

local type, pairs, ipairs, tostring, tonumber, floor, abs = type, pairs, ipairs, tostring, tonumber, math.floor, math.abs
local format, sort, concat = string.format, table.sort, table.concat

TalentShape.TREES = 3
TalentShape.MAX_TALENTS = 35     -- one base-36 digit of the code (Data/TalentCode.lua)
TalentShape.EPSILON = 1          -- positions closer than this are the same row or column
TalentShape.MAX_RANK = 9         -- one digit of the code
TalentShape.MAX_COLS = 4         -- a tree of the client is at most 4 columns wide (#392)
TalentShape.MIN_TALENTS = 3      -- a client tree with fewer talents was not read whole (#392)
TalentShape.OUTLIER = 4          -- a position above this many times the median may be ten times too big (#445)
TalentShape.SNAP = 0.1           -- positions closer than this part of the usual step are one row or column (#445)

local cache = {}                 -- classFile -> shape or false (no source), for the session
local stats = { client = 0, table = 0, none = 0, mismatch = 0, view = 0 }
-- The view configuration (SPEC-24 §3.2): kept for the whole session, Reset does not clear them (once per class).
local viewed = {}                -- classFile -> true: InitializeViewLoadout was called for it
local viewShapes = {}            -- classFile -> the shape read on the view config, or false
local viewStats = { calls = 0, classes = 0, refused = {} }
TalentShape.VIEW_LEVEL = 60
-- The game's talent window, by the names it may have [verify]: Accord never prepares the view while one is shown.
TalentShape.GAME_FRAMES = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame" }

---------------------------------------------------------------------------------------------------------------------
-- The print and the shape
---------------------------------------------------------------------------------------------------------------------
function TalentShape.Print(shape)
	local parts = {}
	for t = 1, TalentShape.TREES do
		for _, talent in ipairs(shape.trees[t] or {}) do
			parts[#parts + 1] = format("%d,%d,%d,%d,%d", t, talent.row, talent.col, talent.max, talent.req or 0)
		end
		parts[#parts + 1] = "|"
	end
	return format("%04x", ns.Hash.Fast(concat(parts, ";")) % 65536)
end

local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

-- Sorts one tree's talents by row and column, moves rows and columns to start at 1, and turns prerequisites given as
-- references (`reqRef`, any key of another talent of the tree) into positions. Nil when the tree is not a valid tree.
local function arrange(list)
	if type(list) ~= "table" or #list == 0 or #list > TalentShape.MAX_TALENTS then return nil end
	local minRow, minCol = nil, nil
	for _, t in ipairs(list) do
		if not (int(t.row, 0, 99) and int(t.col, 0, 99) and int(t.max, 1, TalentShape.MAX_RANK)) then return nil end
		minRow = (not minRow or t.row < minRow) and t.row or minRow
		minCol = (not minCol or t.col < minCol) and t.col or minCol
	end
	local tree = {}
	for i, t in ipairs(list) do
		tree[i] = { row = t.row - minRow + 1, col = t.col - minCol + 1, max = t.max, spell = t.spell, icon = t.icon,
			node = t.node, ref = t.ref, reqRef = t.reqRef }
	end
	sort(tree, function(a, b)
		if a.row ~= b.row then return a.row < b.row end
		return a.col < b.col
	end)
	local byRef = {}
	for pos, t in ipairs(tree) do
		local prev = tree[pos - 1]
		if prev and prev.row == t.row and prev.col == t.col then return nil end   -- two talents in one cell
		if t.ref ~= nil then byRef[t.ref] = pos end
	end
	for pos, t in ipairs(tree) do
		local req = t.reqRef ~= nil and byRef[t.reqRef] or 0
		if req == pos then req = 0 end
		t.req, t.ref, t.reqRef = req, nil, nil
	end
	return tree
end

local function build(classFile, lists, source)
	if #lists ~= TalentShape.TREES then return nil end
	local shape = { cls = classFile, source = source, trees = {} }
	for t = 1, TalentShape.TREES do
		local tree = arrange(lists[t])
		if not tree then return nil end
		shape.trees[t] = tree
	end
	shape.print = TalentShape.Print(shape)
	return shape
end

---------------------------------------------------------------------------------------------------------------------
-- From the generated table (tools/make_talent_trees.py; Data/TalentTrees.lua, when the package has it)
---------------------------------------------------------------------------------------------------------------------
function TalentShape.FromTable(classFile)
	local data = ns.TalentTrees and ns.TalentTrees.CLASSES and ns.TalentTrees.CLASSES[classFile]
	if type(data) ~= "table" then return nil end
	local lists = {}
	for t = 1, TalentShape.TREES do
		local list = {}
		for i, row in ipairs(data[t] or {}) do
			-- { row, col, max, req = index in this list or 0, the file name of the icon? }
			list[i] = { row = row[1], col = row[2], max = row[3], ref = i, reqRef = (row[4] or 0) > 0 and row[4] or nil,
				icon = type(row[5]) == "string" and row[5] or nil }
		end
		lists[t] = list
	end
	return build(classFile, lists, "table")
end

---------------------------------------------------------------------------------------------------------------------
-- Broken positions (#445)
---------------------------------------------------------------------------------------------------------------------
-- A function that repairs the values of one axis. A value far above the median counts as ten times too big only when a
-- tenth of it is a place other nodes use; values a little apart become the most used of them.
local function repairOf(values)
	local sorted = {}
	for i, v in ipairs(values) do sorted[i] = v end
	sort(sorted)
	local median = sorted[floor(#sorted / 2) + 1]
	local function far(v) return median ~= nil and median > 0 and v > TalentShape.OUTLIER * median end
	local count, places = {}, {}
	for _, v in ipairs(sorted) do
		if not far(v) then
			if not count[v] then places[#places + 1] = v end
			count[v] = (count[v] or 0) + 1
		end
	end
	local gaps = {}
	for i = 2, #places do gaps[#gaps + 1] = places[i] - places[i - 1] end
	sort(gaps)
	local near = (gaps[floor(#gaps / 2) + 1] or 0) * TalentShape.SNAP
	local snapped, first, best = {}, 1, 1
	for i = 1, #places do
		if count[places[i]] > count[places[best]] then best = i end
		if i == #places or places[i + 1] - places[first] > near then
			for j = first, i do snapped[places[j]] = places[best] end
			first, best = i + 1, i + 1
		end
	end
	return function(v)
		if not far(v) then return snapped[v] or v end
		local tenth = v / 10
		for _, place in ipairs(places) do
			if abs(place - tenth) <= near then return snapped[place] end
		end
		return v
	end
end

-- Copies of the nodes of a class (all three trees together) with x and y repaired; the nodes given are not changed. A
-- node without numeric positions is copied as it is.
function TalentShape.Clean(nodes)
	local xs, ys = {}, {}
	for _, n in ipairs(nodes) do
		if type(n.x) == "number" and type(n.y) == "number" then xs[#xs + 1], ys[#ys + 1] = n.x, n.y end
	end
	local fixX, fixY = repairOf(xs), repairOf(ys)
	local out = {}
	for i, n in ipairs(nodes) do
		local copy = {}
		for k, v in pairs(n) do copy[k] = v end
		if type(n.x) == "number" and type(n.y) == "number" then copy.x, copy.y = fixX(n.x), fixY(n.y) end
		out[i] = copy
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- From the client
---------------------------------------------------------------------------------------------------------------------
-- The smallest step between two distinct values of one list, or nil.
local function stepOf(values, step)
	local sorted = {}
	for _, v in ipairs(values) do sorted[#sorted + 1] = v end
	sort(sorted)
	for i = 2, #sorted do
		local d = sorted[i] - sorted[i - 1]
		if d > TalentShape.EPSILON and (not step or d < step) then step = d end
	end
	return step
end

-- The values of a tree rounded to the grid of the class (one step for the three trees, so a column no talent of one
-- tree uses does not move the others): value -> index from 1.
local function grid(values, step)
	local base
	for _, v in ipairs(values) do base = (not base or v < base) and v or base end
	return function(v)
		if not step then return 1 end
		return floor((v - base) / step + 0.5) + 1
	end
end

-- True when every tree of a shape read from the client looks like a tree of the game: at least MIN_TALENTS talents
-- and at most MAX_COLS columns (#392: a wrong split gave a wide tree with two blocks and a tree of one talent).
function TalentShape.Plausible(shape)
	for t = 1, TalentShape.TREES do
		local tree = shape.trees[t]
		if not tree or #tree < TalentShape.MIN_TALENTS then return false end
		for _, talent in ipairs(tree) do
			if talent.col > TalentShape.MAX_COLS then return false end
		end
	end
	return true
end

-- The shape of nodes already read: groups = { { { id, x, y, max, edges = { target ids }, spell? }, ... } x3 }.
function TalentShape.FromNodes(classFile, groups, source)
	if type(groups) ~= "table" or #groups ~= TalentShape.TREES then return nil end
	local all = {}
	for _, nodes in ipairs(groups) do
		for _, n in ipairs(nodes) do all[#all + 1] = n end
	end
	local clean, at, cleaned = TalentShape.Clean(all), 0, {}
	for t, nodes in ipairs(groups) do
		cleaned[t] = {}
		for i = 1, #nodes do
			at = at + 1
			cleaned[t][i] = clean[at]
		end
	end
	groups = cleaned
	local lists, xsOf, ysOf, stepX, stepY = {}, {}, {}, nil, nil
	for t, nodes in ipairs(groups) do
		local xs, ys = {}, {}
		for i, n in ipairs(nodes) do
			if type(n.x) ~= "number" or type(n.y) ~= "number" then return nil end
			xs[i], ys[i] = n.x, n.y
		end
		xsOf[t], ysOf[t] = xs, ys
		stepX, stepY = stepOf(xs, stepX), stepOf(ys, stepY)
	end
	for t, nodes in ipairs(groups) do
		local inTree = {}
		for _, n in ipairs(nodes) do inTree[n.id] = true end
		local col, row = grid(xsOf[t], stepX), grid(ysOf[t], stepY)
		local reqOf = {}
		for _, n in ipairs(nodes) do
			for _, target in ipairs(n.edges or {}) do
				-- an edge to a node of this tree: that one needs this one (one prerequisite: the first by node id)
				if inTree[target] and target ~= n.id and (reqOf[target] == nil or n.id < reqOf[target]) then
					reqOf[target] = n.id
				end
			end
		end
		local list = {}
		for i, n in ipairs(nodes) do
			list[i] = { row = row(n.y), col = col(n.x), max = n.max, ref = n.id, reqRef = reqOf[n.id], spell = n.spell,
				node = n.id }
		end
		lists[t] = list
	end
	local shape = build(classFile, lists, source or "client")
	if shape and not TalentShape.Plausible(shape) then return nil end
	return shape
end

local function api(name, fn)
	local t = _G[name]
	return type(t) == "table" and type(t[fn]) == "function" and t[fn] or nil
end

local function call(name, fn, ...)
	local f = api(name, fn)
	if not f then return nil end
	local ok, a = pcall(f, ...)
	if not ok then return nil end
	return a
end

local function playerClass() return ns.Compat and ns.Compat.Player.ClassFile() or nil end

local function configID() return call("C_ClassTalents", "GetActiveConfigID") end

-- The spell of a node's first entry, or nil.
local function spellOf(config, info)
	local entry = type(info.entryIDs) == "table" and info.entryIDs[1]
	if not entry then return nil end
	local e = call("C_Traits", "GetEntryInfo", config, entry)
	local def = type(e) == "table" and e.definitionID
	local d = def and call("C_Traits", "GetDefinitionInfo", def)
	return type(d) == "table" and type(d.spellID) == "number" and d.spellID ~= 0 and d.spellID or nil
end

-- The talents of one client tree: { node, ... }, or nil when the client gives none.
local function readTree(config, treeID)
	local ids = call("C_Traits", "GetTreeNodes", treeID)
	if type(ids) ~= "table" or #ids == 0 then return nil end
	local nodes = {}
	for _, id in ipairs(ids) do
		local info = call("C_Traits", "GetNodeInfo", config, id)
		if type(info) == "table" and info.ID and info.ID ~= 0 and type(info.maxRanks) == "number" and info.maxRanks > 0
			and info.isVisible ~= false then
			local edges = {}
			for _, e in ipairs(type(info.visibleEdges) == "table" and info.visibleEdges or {}) do
				if type(e) == "table" and e.targetNode then edges[#edges + 1] = e.targetNode end
			end
			nodes[#nodes + 1] = { id = info.ID, x = info.posX, y = info.posY, max = info.maxRanks, edges = edges,
				sub = info.subTreeID, spell = spellOf(config, info), rank = info.activeRank or info.currentRank,
				bought = info.ranksPurchased }
		end
	end
	if #nodes == 0 then return nil end
	return nodes
end

-- The game's spec ids of each class, in the order of Data/Specs.lua (the ids of Specs.GAME; Feral for the druid's
-- second tree). [verify] on Forever with GetTraitTreeForSpec (M15.8).
TalentShape.SPEC_IDS = {
	WARRIOR = { 71, 72, 73 }, PALADIN = { 65, 66, 70 }, HUNTER = { 253, 254, 255 }, ROGUE = { 259, 260, 261 },
	PRIEST = { 256, 257, 258 }, SHAMAN = { 262, 263, 264 }, MAGE = { 62, 63, 64 }, WARLOCK = { 265, 266, 267 },
	DRUID = { 102, 103, 105 },
}
local function specIds(classFile) return TalentShape.SPEC_IDS[classFile] or {} end
TalentShape.SpecIds = specIds

-- Where one list of nodes is cut in three trees by posX: cut1, cut2 (cut1 < cut2), or nil. The cuts are a pair of gaps
-- between columns that leaves three groups of at most MAX_COLS columns each (an empty column inside a tree is a gap as
-- wide as the space between two trees, so the two widest gaps alone may cut a tree in two, #392); of those pairs the
-- one with the widest narrower gap, then the widest sum. No such pair: the range in equal thirds, then nil when a
-- third is still wider than a tree.
function TalentShape.Cuts(nodes)
	local xs = {}
	for _, n in ipairs(nodes) do xs[#xs + 1] = n.x end
	sort(xs)
	local cols = {}           -- the distinct positions, left to right
	for _, x in ipairs(xs) do
		if #cols == 0 or x - cols[#cols] > TalentShape.EPSILON then cols[#cols + 1] = x end
	end
	if #cols < 3 then return nil end
	local step
	for i = 2, #cols do
		local d = cols[i] - cols[i - 1]
		step = (not step or d < step) and d or step
	end
	local function index(x) return floor((x - cols[1]) / step + 0.5) end
	local function fits(lo, hi) return index(cols[hi]) - index(cols[lo]) + 1 <= TalentShape.MAX_COLS end
	local best
	for i = 1, #cols - 2 do
		for j = i + 1, #cols - 1 do
			if fits(1, i) and fits(i + 1, j) and fits(j + 1, #cols) then
				local a, b = cols[i + 1] - cols[i], cols[j + 1] - cols[j]
				local low, sum = a < b and a or b, a + b
				if not best or low > best.low + TalentShape.EPSILON
					or (abs(low - best.low) <= TalentShape.EPSILON and sum > best.sum + TalentShape.EPSILON) then
					best = { low = low, sum = sum, i = i, j = j }
				end
			end
		end
	end
	if best then
		return (cols[best.i] + cols[best.i + 1]) / 2, (cols[best.j] + cols[best.j + 1]) / 2
	end
	local third = (cols[#cols] - cols[1]) / 3
	local cut1, cut2 = cols[1] + third, cols[1] + 2 * third
	local seen = { {}, {}, {} }
	for _, x in ipairs(cols) do
		local g = x < cut1 and 1 or (x < cut2 and 2 or 3)
		seen[g][#seen[g] + 1] = x
	end
	for g = 1, 3 do
		local list = seen[g]
		if #list == 0 or index(list[#list]) - index(list[1]) + 1 > TalentShape.MAX_COLS then return nil end
	end
	return cut1, cut2
end

-- One list of nodes split in three: by sub-tree when there are three, else by the gaps of posX (TalentShape.Cuts).
local function split(raw)
	local nodes, original = TalentShape.Clean(raw), {}
	for i, n in ipairs(nodes) do original[n] = raw[i] end
	local function asRead(list)
		for i, n in ipairs(list) do list[i] = original[n] end
		return list
	end
	local subs, order = {}, {}
	for _, n in ipairs(nodes) do
		local s = n.sub
		if s and s ~= 0 then
			if not subs[s] then
				subs[s] = { sum = 0, n = 0, nodes = {} }
				order[#order + 1] = s
			end
			local g = subs[s]
			g.nodes[#g.nodes + 1], g.sum, g.n = n, g.sum + n.x, g.n + 1
		end
	end
	if #order == TalentShape.TREES then
		local groups = {}
		for i, s in ipairs(order) do groups[i] = subs[s] end
		sort(groups, function(a, b) return a.sum / a.n < b.sum / b.n end)   -- the trees from the left
		return { asRead(groups[1].nodes), asRead(groups[2].nodes), asRead(groups[3].nodes) }
	end
	local cut1, cut2 = TalentShape.Cuts(nodes)
	if not cut1 then return nil end
	local groups = { {}, {}, {} }
	for _, n in ipairs(nodes) do
		local g = n.x < cut1 and 1 or (n.x < cut2 and 2 or 3)
		groups[g][#groups[g] + 1] = original[n]
	end
	return groups
end

-- The client's nodes of a class, as groups of three trees; nil and why (with "split", also the nodes as read). `view` is the id of the view config (read
-- there, M18.8), `own` that of another config of the character (its second set of talents, M40.1), else its active config.
local function clientGroups(classFile, view, own)
	if not (api("C_Traits", "GetTreeNodes") and api("C_Traits", "GetNodeInfo")) then return nil, "api" end
	if not view and not api("C_ClassTalents", "GetActiveConfigID") then return nil, "api" end
	local config = view or own or configID()
	if not config then return nil, "config" end
	local trees = {}
	for t, id in ipairs(specIds(classFile)) do trees[t] = call("C_ClassTalents", "GetTraitTreeForSpec", id) end
	local distinct = trees[1] and trees[2] and trees[3] and trees[1] ~= trees[2] and trees[2] ~= trees[3]
		and trees[1] ~= trees[3]
	if distinct then
		local groups = {}
		for t = 1, TalentShape.TREES do
			groups[t] = readTree(config, trees[t])
			if not groups[t] then return nil, "nodes" end
		end
		return groups
	end
	local one = trees[1] or trees[2] or trees[3]
	if not one and not view and classFile == playerClass() then
		local info = call("C_Traits", "GetConfigInfo", config)
		local ids = type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs or {}
		if #ids == TalentShape.TREES then      -- three trees in the config: in the config's order [verify]
			local groups = {}
			for t = 1, TalentShape.TREES do
				groups[t] = readTree(config, ids[t])
				if not groups[t] then return nil, "nodes" end
			end
			return groups
		end
		one = ids[1]
	end
	if not one then return nil, "tree" end
	local nodes = readTree(config, one)
	if not nodes then return nil, "nodes" end
	local groups = split(nodes)
	if not groups then return nil, "split", nodes end
	return groups
end

function TalentShape.FromClient(classFile)
	if not (ns.Specs and ns.Specs.Known(classFile)) then return nil, "class" end
	local groups, why = clientGroups(classFile)
	if not groups then return nil, why end
	local shape = TalentShape.FromNodes(classFile, groups, "client")
	if not shape then return nil, "shape" end
	return shape
end

---------------------------------------------------------------------------------------------------------------------
-- The game's view configuration (M18.8; SPEC-24 §3.2): the trees of another class
---------------------------------------------------------------------------------------------------------------------
local function viewConfig()
	local c = _G.Constants
	local t = type(c) == "table" and c.TraitConsts or nil
	local id = type(t) == "table" and t.VIEW_TRAIT_CONFIG_ID or nil
	return type(id) == "number" and id or nil
end

-- True while the game's talent window is shown.
function TalentShape.GameWindowShown()
	for _, name in ipairs(TalentShape.GAME_FRAMES) do
		local f = _G[name]
		if type(f) == "table" and type(f.IsShown) == "function" then
			local ok, shown = pcall(f.IsShown, f)
			if ok and shown then return true end
		end
	end
	return false
end

local function refused(why)
	viewStats.refused[why] = (viewStats.refused[why] or 0) + 1
	return nil, why
end

-- The shape of another class read on the view config. Why not: "off" (the switch), "class", "own" (the character's
-- class: its own config gives it), "once" (already prepared this session), "constant" (the client has no view config
-- id), "api", "combat", "window" (the game's talent window is shown; both tried again later), "call", or the reason of
-- the reading.
function TalentShape.FromView(classFile)
	local held = viewShapes[classFile]
	if held ~= nil then
		if held then return held end
		return nil, "once"
	end
	if not (ns.Features and ns.Features.On("buildkit")) then return nil, "off" end
	if not (ns.Specs and ns.Specs.Known(classFile)) then return nil, "class" end
	if classFile == playerClass() then return nil, "own" end
	if viewed[classFile] then return nil, "once" end
	local config = viewConfig()
	if not config then return refused("constant") end
	local init = api("C_ClassTalents", "InitializeViewLoadout")
	local spec = specIds(classFile)[1]
	if not (init and spec) then return refused("api") end
	if ns.Compat and ns.Compat.InCombat() then return refused("combat") end
	if TalentShape.GameWindowShown() then return refused("window") end
	viewed[classFile] = true
	viewStats.calls = viewStats.calls + 1
	if not pcall(init, spec, TalentShape.VIEW_LEVEL) then
		viewShapes[classFile] = false
		return refused("call")
	end
	local groups, why = clientGroups(classFile, config)
	local shape = groups and TalentShape.FromNodes(classFile, groups, "view") or nil
	viewShapes[classFile] = shape or false
	if not shape then return refused(why or "shape") end
	viewStats.classes = viewStats.classes + 1
	return shape
end

---------------------------------------------------------------------------------------------------------------------
-- The art of a tree, from the client (M18.8; SPEC-24 §3.1): never shipped, never sent
---------------------------------------------------------------------------------------------------------------------
-- The game's class ids of the base game, for GetSpecializationInfo; the client's own list wins (Compat.Classes).
TalentShape.CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8,
	WARLOCK = 9, DRUID = 11 }

local function classID(classFile)
	for _, c in ipairs(ns.Compat and ns.Compat.Classes and ns.Compat.Classes() or {}) do
		if c.file == classFile then return c.id end
	end
	return TalentShape.CLASS_IDS[classFile]
end
TalentShape.ClassID = classID

-- The client's spec info of tree `t` of a class: the spec id, name, icon and background, or nil.
function TalentShape.SpecInfo(classFile, t)
	local f = api("C_SpecializationInfo", "GetSpecializationInfo")
	local id = classID(classFile)
	if not (f and id) then return nil end
	local ok, spec, name, _, icon, _, _, _, background = pcall(f, t, false, false, nil, nil, nil, id)
	if not ok or type(spec) ~= "number" then return nil end
	return { spec = spec, name = type(name) == "string" and name ~= "" and name or nil,
		icon = (type(icon) == "number" or type(icon) == "string") and icon or nil,
		background = type(background) == "string" and background ~= "" and background or nil }
end

function TalentShape.Art(classFile, t)
	local info = TalentShape.SpecInfo(classFile, t)
	if info and info.background then return { file = info.background } end
	local tree = call("C_ClassTalents", "GetTraitTreeForSpec", specIds(classFile)[t])
	local config = classFile == playerClass() and configID() or viewConfig()
	local treeInfo = tree and config and call("C_Traits", "GetTreeInfo", config, tree)
	local kit = type(treeInfo) == "table" and treeInfo.uiTextureKit or nil
	if type(kit) == "string" and kit ~= "" then return { kit = kit } end
	return nil
end

-- Gives the talents of a table shape the client's spell and node, cell by cell: a tree only when the client has a talent
-- with the same highest rank in every cell the table uses (a client reading can have more nodes than the game's window
-- shows, #994). Returns the number of trees matched.
-- Second result: for each tree, whether the two are the same talents, none more and none less (the Hunter's client has two more).
local function enrich(shape, client)
	local matched, same = 0, {}
	for t = 1, TalentShape.TREES do
		local at, found = {}, {}
		for _, c in ipairs(client.trees[t]) do at[c.row * 100 + c.col] = c end
		for pos, talent in ipairs(shape.trees[t]) do
			local c = at[talent.row * 100 + talent.col]
			if not (c and c.max == talent.max) then break end
			found[pos] = c
		end
		if #found == #shape.trees[t] then
			matched = matched + 1
			same[t] = #client.trees[t] == #shape.trees[t]
			for pos, talent in ipairs(shape.trees[t]) do talent.spell, talent.node = found[pos].spell, found[pos].node end
		end
	end
	return matched, same
end

-- The shape of a class: the table's (the same on every client, so codes and Wowhead links agree for every member, #994),
-- with the client's spells where its reading matches; without a table for the class, the client's. Nil: no source.
-- Another class the character's config does not give is read on the view config (M18.8, switch `buildkit`).
function TalentShape.Of(classFile)
	if type(classFile) ~= "string" then return nil end
	local held = cache[classFile]
	if held ~= nil then return held or nil end
	local client, why = TalentShape.FromClient(classFile)
	-- the client was not ready, or answered with trees that are not plausible: not kept, read again for its spells
	local retry = not client and (why == "shape" or why == "split" or why == "nodes" or why == "config")
	if not client and classFile ~= playerClass() then
		client = TalentShape.FromView(classFile)
		if client then stats.view = stats.view + 1 end
	end
	local shape = TalentShape.FromTable(classFile)
	if client then stats.client = stats.client + 1 end
	if shape then
		stats.table = stats.table + 1
		if client then
			if client.print ~= shape.print then stats.mismatch = stats.mismatch + 1 end
			enrich(shape, client)
		end
	else
		shape = client
		if not shape then stats.none = stats.none + 1 end
	end
	if not retry then cache[classFile] = shape or false end
	return shape
end

-- The nodes of a config on the shape of the class: the ranks by position, the shape, and how many ranks have no place there.
local function placed(cls, groups)
	local client = TalentShape.FromNodes(cls, groups, "client")
	if not client then return nil end
	local shape = TalentShape.FromTable(cls)
	local same = {}   -- the trees that are the shipped ones, talent by talent
	if shape then same = select(2, enrich(shape, client)) else shape = client end
	local rankOf, left = {}, 0
	for _, nodes in ipairs(groups) do
		for _, n in ipairs(nodes) do
			rankOf[n.id] = n.rank
			if type(n.rank) == "number" then left = left + n.rank end
		end
	end
	local trees = {}
	for t = 1, TalentShape.TREES do
		local ranks = {}
		for pos, talent in ipairs(shape.trees[t]) do
			local r = talent.node and rankOf[talent.node]
			if type(r) == "number" and r > 0 then
				ranks[pos] = r
				left = left - r
			end
		end
		trees[t] = ranks
	end
	return trees, shape, left, same
end

-- The character's own ranks in its class's trees (read only, for "Use my talents"), and the shape; nil when the client
-- does not give them, or has a chosen talent the table's trees have no place for.
function TalentShape.Mine()
	local cls = playerClass()
	if not cls then return nil end
	local groups = clientGroups(cls)
	if not groups then return nil end
	local trees, shape, left = placed(cls, groups)
	if not trees or left ~= 0 then return nil end
	return trees, shape
end

---------------------------------------------------------------------------------------------------------------------
-- The two sets of talents of the character (M40.1, ADR 0063). Read only. [verify] on Forever: none of it was tried there.
---------------------------------------------------------------------------------------------------------------------
TalentShape.SETS = 2

-- One number for a place of the trees.
function TalentShape.Cell(tree, row, col) return tree * 10000 + row * 100 + col end

-- GetActiveSpecGroup, GetNumSpecGroups: of C_SpecializationInfo, else the global of the same name (the dump has the
-- first in the namespace and the second as a global).
local function specGroup(fn)
	local f = api("C_SpecializationInfo", fn) or _G[fn]
	if type(f) ~= "function" then return nil end
	local ok, n = pcall(f, false, false)
	return ok and type(n) == "number" and n or nil
end

-- One config of the character. The points need the trees only. `same[tree]`: the client's tree is the shipped one, talent
-- by talent; only such a tree has `ids`, the client's spell at each place.
local function readSet(cls, own)
	local groups = clientGroups(cls, nil, own)
	if not groups then return nil end
	local set = { active = own == nil, points = {}, same = {}, cells = {}, ids = {} }
	for t, nodes in ipairs(groups) do
		local sum = 0
		for _, n in ipairs(nodes) do
			-- a set that is not active may say its ranks as bought only
			if own and type(n.bought) == "number" and n.bought > (n.rank or 0) then n.rank = n.bought end
			sum = sum + (type(n.rank) == "number" and n.rank or 0)
		end
		set.points[t] = sum
	end
	local trees, shape, _, same = placed(cls, groups)
	set.same = same or set.same
	for t, ranks in ipairs(trees or {}) do
		for pos, r in pairs(ranks) do
			local talent = shape.trees[t][pos]
			set.cells[TalentShape.Cell(t, talent.row, talent.col)] = r
		end
		if set.same[t] then
			for _, talent in ipairs(shape.trees[t]) do set.ids[TalentShape.Cell(t, talent.row, talent.col)] = talent.spell end
		end
	end
	return set
end

function TalentShape.Sets()
	local cls = playerClass()
	if not cls then return nil end
	local active = readSet(cls)
	if not active then return nil end
	local current, out = specGroup("GetActiveSpecGroup"), {}
	if not current then return { active } end
	for i = 1, math.max(current, math.min(specGroup("GetNumSpecGroups") or 1, TalentShape.SETS)) do
		if i == current then
			out[#out + 1] = active
		else
			local config = call("C_SpecializationInfo", "GetCombatConfigIDForSpecGroup", i)
			local ok, other
			if type(config) == "number" and config ~= 0 and config ~= configID() then ok, other = pcall(readSet, cls, config) end
			if ok and other then out[#out + 1] = other end   -- not readable: the icon of the active set alone
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Snapshots (`/accord debug talents`): what the client gave, to check the rule above against the real game
---------------------------------------------------------------------------------------------------------------------
-- One line per node: "n <tree> <id> <posX> <posY> <maxRanks> <subTreeID> <edge,edge> <spellID>". Numbers only, the
-- positions as the client gives them (not cleaned); tree 0: the nodes could not be split in three.
local function nodeLine(t, n)
	return format("n %d %d %s %s %d %d %s %d", t, n.id, tostring(n.x), tostring(n.y), n.max, n.sub or 0,
		#n.edges > 0 and concat(n.edges, ",") or "-", n.spell or 0)
end

function TalentShape.Snapshot(classFile)
	classFile = classFile or playerClass()
	local lines = { format("talents %s", tostring(classFile)) }
	local groups, why, unsplit = clientGroups(classFile)
	if not groups then
		lines[#lines + 1] = "none " .. tostring(why)
		for _, n in ipairs(unsplit or {}) do lines[#lines + 1] = nodeLine(0, n) end
		return concat(lines, "\n")
	end
	for t, nodes in ipairs(groups) do
		for _, n in ipairs(nodes) do lines[#lines + 1] = nodeLine(t, n) end
	end
	local shape = TalentShape.FromNodes(classFile, groups, "client")
	local fromTable = TalentShape.FromTable(classFile)
	lines[#lines + 1] = format("print %s table %s", shape and shape.print or "none", fromTable and fromTable.print or "none")
	return concat(lines, "\n")
end

-- The class and the groups of nodes of a snapshot's text (groups[0]: the nodes of a snapshot that could not be split).
function TalentShape.ParseSnapshot(text)
	if type(text) ~= "string" then return nil end
	local cls = text:match("^talents (%u+)")
	local groups = { {}, {}, {} }
	for t, id, x, y, max, sub, edges, spell in text:gmatch("\nn (%d) (%d+) (%-?[%d%.]+) (%-?[%d%.]+) (%d+) (%d+) ([%d,%-]+) (%d+)") do
		local list = {}
		if edges ~= "-" then for e in edges:gmatch("%d+") do list[#list + 1] = tonumber(e) end end
		local i = tonumber(t)
		if i == 0 then groups[0] = groups[0] or {} end
		local g = groups[i]
		if not g then return nil end
		g[#g + 1] = { id = tonumber(id), x = tonumber(x), y = tonumber(y), max = tonumber(max), sub = tonumber(sub),
			edges = list, spell = tonumber(spell) ~= 0 and tonumber(spell) or nil }
	end
	return cls, groups
end

-- /accord debug talents: the snapshot in the copy box of /accord debug, or in the chat.
function TalentShape.ShowSnapshot()
	local text = TalentShape.Snapshot()
	local shown, answer = ns.Pages.Ask("copybox", text)
	if shown then return answer end
	for line in (text .. "\n"):gmatch("(.-)\n") do
		if ns.addon and ns.addon.Print then ns.addon:Print(line) end
	end
end

function TalentShape:Reset()
	cache = {}
end

-- Tests and tools only: uses `tables` (the shape of Data/TalentTrees.lua) as the table, nil for none.
function TalentShape.SetTable(tables)
	ns.TalentTrees = tables
	cache = {}
end

-- Counts and sources only (SPEC-09 §6).
function TalentShape:DebugLines()
	local own = playerClass()
	local shape = own and TalentShape.Of(own)
	local lines = { ("Talent trees: own class %s; table %s; read from the client %d, from the table %d, none %d, prints that differ %d"):format(
		shape and (shape.source .. " " .. shape.print) or "none", ns.TalentTrees and "shipped" or "not shipped",
		stats.client, stats.table, stats.none, stats.mismatch) }
	if ns.Features and ns.Features.On("buildkit") then
		local reasons = {}
		for why, n in pairs(viewStats.refused) do reasons[#reasons + 1] = why .. " " .. n end
		sort(reasons)
		lines[#lines + 1] = ("Talent trees, view configuration: calls %d, classes read %d, not prepared: %s"):format(
			viewStats.calls, viewStats.classes, #reasons > 0 and concat(reasons, ", ") or "none")
	end
	return lines
end

TalentShape.stats = function() return stats end
TalentShape.viewStats = function() return viewStats end

-- Tests only: a new session of the view configuration.
function TalentShape.ResetView()
	viewed, viewShapes, viewStats = {}, {}, { calls = 0, classes = 0, refused = {} }
end

if ns.addon then
	ns.addon.TalentShape = TalentShape
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() TalentShape:Reset() end) end
end
