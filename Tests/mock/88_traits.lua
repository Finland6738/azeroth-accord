-- Mock client, part 17: the talent trees (Accord, M15.6; SPEC-19 §8.4, §8.6).
--
-- Imitates, read only (all in the API dump): C_ClassTalents.GetActiveConfigID, C_ClassTalents.GetTraitTreeForSpec,
-- C_Traits.GetConfigInfo, C_Traits.GetTreeNodes, C_Traits.GetNodeInfo, C_Traits.GetEntryInfo, C_Traits.GetDefinitionInfo.
-- Every function that buys, refunds, saves, loads, imports or previews talents (SPEC-19 §8.6) fails the test when called;
-- the names called are in Mock.traits.forbidden.
-- No trees by default: the client gives nothing, as a client without the API.
--
-- Configure (kept across Mock.Reload):
--   Mock.traits.Set(classFile, trees, opts)   gives the trees of a class: trees = { tree 1, 2, 3 }, each a list of
--       { row, col, max, req (index in the list or 0), rank? }. opts.layout = "spec" (one client tree per spec, the
--       default), "sub" (one tree, the nodes in three sub-trees), "gaps" (one tree, the trees apart on the screen),
--       "config" (three trees in the config, no tree per spec); opts.scale (pixels per cell, default 600);
--       opts.other = true: the client answers GetNodeInfo for this class even when it is not the player's (R29).
--   Mock.traits.Clear()
local Mock, H = ...
local W = Mock.world

W.traits = W.traits or { classes = {}, nodes = {}, trees = {}, specTree = {}, forbidden = {} }
local tr = W.traits
Mock.traits = tr

local CONFIG = 7
local SPEC_IDS = {   -- the game's ids of Data/Specs.lua's trees
	WARRIOR = { 71, 72, 73 }, PALADIN = { 65, 66, 70 }, HUNTER = { 253, 254, 255 }, ROGUE = { 259, 260, 261 },
	PRIEST = { 256, 257, 258 }, SHAMAN = { 262, 263, 264 }, MAGE = { 62, 63, 64 }, WARLOCK = { 265, 266, 267 },
	DRUID = { 102, 103, 105 },
}
local CLASS_BASE = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }

function tr.Clear()
	tr.classes, tr.nodes, tr.trees, tr.specTree, tr.configTrees = {}, {}, {}, {}, nil
end

function tr.Set(classFile, trees, opts)
	opts = opts or {}
	local layout, scale = opts.layout or "spec", opts.scale or 600
	local base = (CLASS_BASE[classFile] or 20) * 1000
	tr.classes[classFile] = { other = opts.other == true }
	local ids = SPEC_IDS[classFile] or {}
	local one = base + 100
	for t, list in ipairs(trees) do
		local treeID = (layout == "spec" or layout == "config") and (base + 100 + t) or one
		tr.trees[treeID] = tr.trees[treeID] or { cls = classFile, nodes = {} }
		if layout == "spec" then tr.specTree[ids[t]] = treeID
		elseif layout == "sub" or layout == "gaps" then tr.specTree[ids[t]] = one end
		local offset = (t - 1) * (layout == "gaps" and 8 or 0) * scale
		for i, row in ipairs(list) do
			local id = base + t * 100 + i
			local node = { ID = id, posX = offset + row[2] * scale + 7, posY = row[1] * scale - 3, maxRanks = row[3],
				sub = layout == "sub" and (base + 10 + t) or nil, rank = row[5] or 0, spell = base * 10 + t * 100 + i,
				visibleEdges = {}, cls = classFile }
			tr.nodes[id] = node
			local nodes = tr.trees[treeID].nodes
			nodes[#nodes + 1] = id
		end
		for i, row in ipairs(list) do
			if (row[4] or 0) > 0 then
				local from = tr.nodes[base + t * 100 + row[4]]
				from.visibleEdges[#from.visibleEdges + 1] = { targetNode = base + t * 100 + i, type = 0, visualStyle = 1,
					isActive = true }
			end
		end
	end
	if layout == "config" then
		tr.configTrees = { base + 101, base + 102, base + 103 }
		for t = 1, 3 do tr.specTree[ids[t]] = nil end
	end
end

local function playerClass() return W.player and W.player.classFile end

C_ClassTalents = C_ClassTalents or {}
C_Traits = C_Traits or {}

function C_ClassTalents.GetActiveConfigID()
	if not tr.classes[playerClass()] then return nil end
	return CONFIG
end

function C_ClassTalents.GetTraitTreeForSpec(specID) return tr.specTree[specID] end

function C_Traits.GetConfigInfo(configID)
	if configID ~= CONFIG then return nil end
	local ids = tr.configTrees
	if not ids then
		ids = {}
		for id, tree in pairs(tr.trees) do
			if tree.cls == playerClass() then ids[#ids + 1] = id end
		end
		table.sort(ids)
		if #ids > 1 then ids = { ids[1] } end
	end
	return { ID = CONFIG, type = 1, name = "Talents", treeIDs = ids, usesSharedActionBars = false }
end

function C_Traits.GetTreeNodes(treeID)
	local tree = tr.trees[treeID]
	if not tree then return {} end
	local out = {}
	for i, id in ipairs(tree.nodes) do out[i] = id end
	return out
end

function C_Traits.GetNodeInfo(configID, nodeID)
	local n = tr.nodes[nodeID]
	local empty = { ID = 0, posX = 0, posY = 0, maxRanks = 0, entryIDs = {}, visibleEdges = {} }
	if configID ~= CONFIG or not n then return empty end
	if n.cls ~= playerClass() and not tr.classes[n.cls].other then return empty end
	local edges = {}
	for i, e in ipairs(n.visibleEdges) do edges[i] = e end
	return { ID = n.ID, posX = n.posX, posY = n.posY, maxRanks = n.maxRanks, entryIDs = { n.ID * 10 },
		visibleEdges = edges, subTreeID = n.sub, isVisible = true, activeRank = n.cls == playerClass() and n.rank or 0,
		currentRank = n.cls == playerClass() and n.rank or 0, ranksPurchased = n.cls == playerClass() and n.rank or 0 }
end

function C_Traits.GetEntryInfo(configID, entryID)
	local n = tr.nodes[math.floor(entryID / 10)]
	if not n then return nil end
	return { definitionID = entryID, type = 1, maxRanks = n.maxRanks, isAvailable = true, conditionIDs = {} }
end

function C_Traits.GetDefinitionInfo(definitionID)
	local n = tr.nodes[math.floor(definitionID / 10)]
	if not n then return nil end
	return { spellID = n.spell }
end

-- SPEC-19 §8.6: nothing of Accord ever calls these
local function forbid(space, name)
	_G[space][name] = function()
		tr.forbidden[#tr.forbidden + 1] = space .. "." .. name
		error(space .. "." .. name .. " was called", 0)
	end
end
for _, name in ipairs({ "PurchaseRank", "TryPurchaseAllRanks", "TryPurchaseToNode", "PurchaseAllRanks",
	"CascadeRepurchaseRanks", "RefundRank", "RefundAllRanks", "SetSelection", "CommitConfig", "StageConfig",
	"ResetTree", "ResetTreeByCurrency", "RollbackConfig", "TryRefundToNode" }) do
	forbid("C_Traits", name)
end
for _, name in ipairs({ "CommitConfig", "LoadConfig", "ImportLoadout", "SaveConfig", "RequestNewConfig", "DeleteConfig",
	"SwitchToLoadoutByIndex", "SwitchToLoadoutByName", "InitializeViewLoadout", "ViewLoadout", "RenameConfig",
	"SetStarterBuildActive", "SwitchToSpecializationByIndex", "SwitchToSpecializationByName" }) do
	forbid("C_ClassTalents", name)
end
for _, name in ipairs({ "LearnTalent", "LearnTalents" }) do
	_G[name] = function()
		tr.forbidden[#tr.forbidden + 1] = name
		error(name .. " was called", 0)
	end
end
