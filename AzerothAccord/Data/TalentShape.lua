-- TalentShape: the shape of a class's three talent trees (rows, columns, highest ranks, prerequisites), read from the
-- client where the API allows it, else from the generated table Data/TalentTrees.lua (M15.6; SPEC-19 §8.4, SPEC-10 Q73,
-- R28, R29; ADR 0030). Lua 5.1.
--
-- A shape is { cls, print, source = "client" | "table", trees = { [1..3] = { [position] = talent } } } where a talent is
-- { row, col, max, req = the position of its prerequisite in the same tree or 0, spell = its spell id or nil, node = the
-- client's node id or nil }. Positions count from 1 by row, then column; rows and columns count from the first one the
-- tree uses (1), so two sources that place a tree differently on the screen still agree. The print is 4 hex digits of
-- Hash.Fast over every talent in order (tree, row, column, highest rank, prerequisite): two clients with the same trees
-- give the same print, whichever source they had.
--
-- The client (all read only, all in the Forever API dump, ADR 0002):
--   C_ClassTalents.GetActiveConfigID, C_ClassTalents.GetTraitTreeForSpec, C_Traits.GetConfigInfo, C_Traits.GetTreeNodes,
--   C_Traits.GetNodeInfo (posX, posY, maxRanks, visibleEdges, subTreeID, entryIDs, activeRank), C_Traits.GetEntryInfo,
--   C_Traits.GetDefinitionInfo (spellID).
-- The three trees: one tree per spec (GetTraitTreeForSpec of the game's spec ids, Data/Specs.lua) when they differ; else
-- the nodes of the one tree, split by their sub-tree when there are three, else by the two widest gaps of posX. Rows and
-- columns are the node positions rounded to the grid (the smallest step between two values). [verify] in M15.8 on Forever:
-- the trees of the character's class, and whether C_Traits.GetNodeInfo answers for another class's nodes with the
-- character's config (R29). Nothing here buys, refunds, saves, loads or previews a talent (SPEC-19 §8.6).
-- The view configuration (M18.8, SPEC-24 §3.2, SPEC-10 Q116, R46; only with the switch `buildkit` on): when the
-- character's config does not give another class's trees, C_ClassTalents.InitializeViewLoadout(specID, 60) prepares
-- the game's view config (the one the talent window shows another class with; it does not touch the character's
-- talents or saved configs) and the nodes are read on it (Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID [verify]: not in
-- the dump). Only here, only for another class, out of combat, never while the game's talent window is shown, at most
-- once per class per session. C_ClassTalents.ViewLoadout and every other call of SPEC-19 §8.6 stay forbidden.
--
--   TalentShape.Of(classFile)          the shape (the client wins over the table), or nil: no source for the class
--   TalentShape.FromClient(classFile)  the shape read from the client, or nil and why
--   TalentShape.FromTable(classFile)   the shape of the table, or nil
--   TalentShape.FromView(classFile)    the shape read on the game's view config (M18.8), or nil and why
--   TalentShape.Art(classFile, tree)   the client's picture of a tree: { file = name } (the spec's `background`) or
--                                      { kit = name } (the tree's uiTextureKit), or nil (M18.8)
--   TalentShape.FromNodes(classFile, groups)   the shape of nodes already read: groups = { { node, ... } x1..3 }
--   TalentShape.Print(shape)           the 4 hex digits
--   TalentShape.Mine()                 the character's own ranks { { [position] = rank } x3 } and the shape, or nil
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
		tree[i] = { row = t.row - minRow + 1, col = t.col - minCol + 1, max = t.max, spell = t.spell, node = t.node,
			ref = t.ref, reqRef = t.reqRef }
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
			-- { row, col, max, req = index in this list or 0, spell? }
			list[i] = { row = row[1], col = row[2], max = row[3], ref = i, reqRef = (row[4] or 0) > 0 and row[4] or nil,
				spell = row[5] }
		end
		lists[t] = list
	end
	return build(classFile, lists, "table")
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

-- The shape of nodes already read: groups = { { { id, x, y, max, edges = { target ids }, spell? }, ... } x3 }.
function TalentShape.FromNodes(classFile, groups, source)
	if type(groups) ~= "table" or #groups ~= TalentShape.TREES then return nil end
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
	return build(classFile, lists, source or "client")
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
				sub = info.subTreeID, spell = spellOf(config, info), rank = info.activeRank or info.currentRank }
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

-- One list of nodes split in three: by sub-tree when there are three, else by the two widest gaps of posX.
local function split(nodes)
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
		return { groups[1].nodes, groups[2].nodes, groups[3].nodes }
	end
	local xs = {}
	for _, n in ipairs(nodes) do xs[#xs + 1] = n.x end
	sort(xs)
	local gaps = {}
	for i = 2, #xs do
		if xs[i] - xs[i - 1] > TalentShape.EPSILON then gaps[#gaps + 1] = { d = xs[i] - xs[i - 1], at = (xs[i] + xs[i - 1]) / 2 } end
	end
	if #gaps < 2 then return nil end
	sort(gaps, function(a, b) return a.d > b.d end)
	local cut1, cut2 = gaps[1].at, gaps[2].at
	if cut1 > cut2 then cut1, cut2 = cut2, cut1 end
	local groups = { {}, {}, {} }
	for _, n in ipairs(nodes) do
		local g = n.x < cut1 and 1 or (n.x < cut2 and 2 or 3)
		groups[g][#groups[g] + 1] = n
	end
	return groups
end

-- The client's nodes of a class, as groups of three trees; nil and why. `view` is the id of the view config (read
-- there, M18.8), else the character's active config.
local function clientGroups(classFile, view)
	if not (api("C_Traits", "GetTreeNodes") and api("C_Traits", "GetNodeInfo")) then return nil, "api" end
	if not view and not api("C_ClassTalents", "GetActiveConfigID") then return nil, "api" end
	local config = view or configID()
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
	if not groups then return nil, "split" end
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

-- The shape of a class: the client's when it has it, else the table's (R28: the client wins). Nil: no source.
-- Another class the character's config does not give is read on the view config first (M18.8, switch `buildkit`).
function TalentShape.Of(classFile)
	if type(classFile) ~= "string" then return nil end
	local held = cache[classFile]
	if held ~= nil then return held or nil end
	local shape = TalentShape.FromClient(classFile)
	if not shape and classFile ~= playerClass() then
		shape = TalentShape.FromView(classFile)
		if shape then stats.view = stats.view + 1 end
	end
	local fromTable = TalentShape.FromTable(classFile)
	if shape then
		stats.client = stats.client + 1
		if fromTable and fromTable.print ~= shape.print then stats.mismatch = stats.mismatch + 1 end
	elseif fromTable then
		shape = fromTable
		stats.table = stats.table + 1
	else
		stats.none = stats.none + 1
	end
	cache[classFile] = shape or false
	return shape
end

-- The character's own ranks in its class's trees (read only, for "Use my talents"), and the shape; nil when the client
-- does not give them.
function TalentShape.Mine()
	local cls = playerClass()
	if not cls then return nil end
	local groups = clientGroups(cls)
	if not groups then return nil end
	local shape = TalentShape.FromNodes(cls, groups, "client")
	if not shape then return nil end
	local rankOf = {}
	for _, nodes in ipairs(groups) do
		for _, n in ipairs(nodes) do rankOf[n.id] = n.rank end
	end
	local trees = {}
	for t = 1, TalentShape.TREES do
		local ranks = {}
		for pos, talent in ipairs(shape.trees[t]) do
			local r = rankOf[talent.node]
			if type(r) == "number" and r > 0 then ranks[pos] = r end
		end
		trees[t] = ranks
	end
	return trees, shape
end

---------------------------------------------------------------------------------------------------------------------
-- Snapshots (`/accord debug talents`): what the client gave, to check the rule above against the real game
---------------------------------------------------------------------------------------------------------------------
-- One line per node: "n <tree> <id> <posX> <posY> <maxRanks> <subTreeID> <edge,edge> <spellID>". Numbers only.
function TalentShape.Snapshot(classFile)
	classFile = classFile or playerClass()
	local lines = { format("talents %s", tostring(classFile)) }
	local groups, why = clientGroups(classFile)
	if not groups then
		lines[#lines + 1] = "none " .. tostring(why)
		return concat(lines, "\n")
	end
	for t, nodes in ipairs(groups) do
		for _, n in ipairs(nodes) do
			lines[#lines + 1] = format("n %d %d %s %s %d %d %s %d", t, n.id, tostring(n.x), tostring(n.y), n.max, n.sub or 0,
				#n.edges > 0 and concat(n.edges, ",") or "-", n.spell or 0)
		end
	end
	local shape = TalentShape.FromNodes(classFile, groups, "client")
	local fromTable = TalentShape.FromTable(classFile)
	lines[#lines + 1] = format("print %s table %s", shape and shape.print or "none", fromTable and fromTable.print or "none")
	return concat(lines, "\n")
end

-- The class and the groups of nodes of a snapshot's text.
function TalentShape.ParseSnapshot(text)
	if type(text) ~= "string" then return nil end
	local cls = text:match("^talents (%u+)")
	local groups = { {}, {}, {} }
	for t, id, x, y, max, sub, edges, spell in text:gmatch("\nn (%d) (%d+) (%-?[%d%.]+) (%-?[%d%.]+) (%d+) (%d+) ([%d,%-]+) (%d+)") do
		local list = {}
		if edges ~= "-" then for e in edges:gmatch("%d+") do list[#list + 1] = tonumber(e) end end
		local g = groups[tonumber(t)]
		if not g then return nil end
		g[#g + 1] = { id = tonumber(id), x = tonumber(x), y = tonumber(y), max = tonumber(max), sub = tonumber(sub),
			edges = list, spell = tonumber(spell) ~= 0 and tonumber(spell) or nil }
	end
	return cls, groups
end

-- /accord debug talents: the snapshot in the copy box of /accord debug, or in the chat.
function TalentShape.ShowSnapshot()
	local text = TalentShape.Snapshot()
	if ns.DiagnosticsBox and ns.DiagnosticsBox.Open then return ns.DiagnosticsBox:Open(text) end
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
