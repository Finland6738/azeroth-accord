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
--   Mock.traits.Second(ranks, opts)   gives the character a second set of talents (M40.1): ranks = { { [index] = rank } x3 };
--       opts.config = false: the client gives no config for it; opts.active = 2: it is the active one. The set that is not
--       active says its ranks in ranksPurchased only. The functions are GetActiveSpecGroup and GetCombatConfigIDForSpecGroup
--       of C_SpecializationInfo and the global GetNumSpecGroups, as in the dump.
--   Mock.traits.Learn(classFile, tree, index, rank)   changes a rank of the first set, without an event
--   Mock.traits.Switch(group)         the other set becomes the active one, with the game's event
--   Mock.traits.Clear()
-- The game's view configuration (M18.8; SPEC-24 §3.2): C_ClassTalents.InitializeViewLoadout(specID, level) records the
-- call in Mock.traits.viewCalls ({ spec, level, combat, frameOpen }) and makes GetNodeInfo answer on the view config
-- (Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID) for the class of that spec, also when the class is not the player's; the
-- player's own config and ranks are never touched. Mock.traits.noView = true: the client has no view constant.
-- Mock.traits.frameOpen = true: the game's talent window (PlayerSpellsFrame) is shown.
-- C_SpecializationInfo.GetSpecializationInfo(index, ..., classID) gives an invented spec id, name, icon and background;
-- C_Traits.GetTreeInfo an invented uiTextureKit. Mock.traits.noArt = true: neither gives a picture.
local Mock, H = ...
local W = Mock.world

W.traits = W.traits or { classes = {}, nodes = {}, trees = {}, specTree = {}, forbidden = {}, viewCalls = {} }
local tr = W.traits
Mock.traits = tr

local CONFIG, SECOND, VIEW = 7, 8, -3
local SPEC_IDS = {   -- the game's ids of Data/Specs.lua's trees
	WARRIOR = { 71, 72, 73 }, PALADIN = { 65, 66, 70 }, HUNTER = { 253, 254, 255 }, ROGUE = { 259, 260, 261 },
	PRIEST = { 256, 257, 258 }, SHAMAN = { 262, 263, 264 }, MAGE = { 62, 63, 64 }, WARLOCK = { 265, 266, 267 },
	DRUID = { 102, 103, 105 },
}
local CLASS_BASE = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }

function tr.Clear()
	tr.classes, tr.nodes, tr.trees, tr.specTree, tr.configTrees = {}, {}, {}, {}, nil
	tr.second, tr.active = nil, nil
	tr.viewCalls, tr.viewClass, tr.noView, tr.frameOpen, tr.noArt = {}, nil, nil, nil, nil
end

local CLASS_OF_SPEC = {}
for cls, ids in pairs(SPEC_IDS) do for _, id in ipairs(ids) do CLASS_OF_SPEC[id] = cls end end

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
local function activeConfig() return tr.active == 2 and SECOND or CONFIG end

function tr.Second(ranks, opts)
	opts = opts or {}
	tr.second, tr.active = { config = opts.config ~= false }, opts.active
	local base = CLASS_BASE[playerClass()] * 1000
	for t = 1, 3 do for i, rank in pairs(ranks[t] or {}) do tr.nodes[base + t * 100 + i].rank2 = rank end end
end
function tr.Learn(classFile, t, i, rank) tr.nodes[CLASS_BASE[classFile] * 1000 + t * 100 + i].rank = rank end
function tr.Switch(group)
	local before = tr.active or 1
	tr.active = group
	Mock.Fire("ACTIVE_TALENT_GROUP_CHANGED", group, before)
end

C_ClassTalents = C_ClassTalents or {}
C_Traits = C_Traits or {}

function C_ClassTalents.GetActiveConfigID()
	if not tr.classes[playerClass()] then return nil end
	return activeConfig()
end

function C_ClassTalents.GetTraitTreeForSpec(specID) return tr.specTree[specID] end

function C_Traits.GetConfigInfo(configID)
	if configID ~= CONFIG and configID ~= SECOND then return nil end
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
	if not n then return empty end
	if configID == VIEW and not tr.noView and tr.viewClass == n.cls then
		local edges = {}
		for i, e in ipairs(n.visibleEdges) do edges[i] = e end
		return { ID = n.ID, posX = n.posX, posY = n.posY, maxRanks = n.maxRanks, entryIDs = { n.ID * 10 },
			visibleEdges = edges, subTreeID = n.sub, isVisible = true, activeRank = 0, currentRank = 0, ranksPurchased = 0 }
	end
	if configID ~= CONFIG and not (configID == SECOND and tr.second) then return empty end
	if n.cls ~= playerClass() and not tr.classes[n.cls].other then return empty end
	local edges = {}
	for i, e in ipairs(n.visibleEdges) do edges[i] = e end
	local rank = n.cls == playerClass() and (configID == SECOND and (n.rank2 or 0) or n.rank) or 0
	local now = configID == activeConfig() and rank or 0
	return { ID = n.ID, posX = n.posX, posY = n.posY, maxRanks = n.maxRanks, entryIDs = { n.ID * 10 },
		visibleEdges = edges, subTreeID = n.sub, isVisible = true, activeRank = now, currentRank = now, ranksPurchased = rank }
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

-- The view configuration (SPEC-24 §3.2): allowed, only to draw another class's trees
function C_ClassTalents.InitializeViewLoadout(specID, level)
	tr.viewCalls[#tr.viewCalls + 1] = { spec = specID, level = level, combat = W.inCombat == true,
		frameOpen = tr.frameOpen == true }
	tr.viewClass = CLASS_OF_SPEC[specID]
end

Constants = Constants or {}
Constants.TraitConsts = Constants.TraitConsts or {}
Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID = VIEW
local constants = Constants.TraitConsts
setmetatable(constants, { __index = function(_, k)
	if k == "VIEW_TRAIT_CONFIG_ID" and not tr.noView then return VIEW end
	return nil
end })
constants.VIEW_TRAIT_CONFIG_ID = nil

-- The game's talent window, shown or not
PlayerSpellsFrame = { IsShown = function() return tr.frameOpen == true end,
	IsVisible = function() return tr.frameOpen == true end }

-- The art of a spec and of a tree (invented names: nothing of the game is in the tests)
C_SpecializationInfo = C_SpecializationInfo or {}
-- The two sets of talents (M40.1)
function C_SpecializationInfo.GetActiveSpecGroup() return tr.active or 1 end
function C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
	if group == 1 then return CONFIG end
	return group == 2 and tr.second and tr.second.config and SECOND or nil
end
function GetNumSpecGroups() return tr.second and 2 or 1 end
local CLASS_IDS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9,
	DRUID = 11 }
function C_SpecializationInfo.GetSpecializationInfo(index, isInspect, isPet, target, sex, group, classID)
	local cls
	for c, id in pairs(CLASS_IDS) do if id == classID then cls = c end end
	local ids = cls and SPEC_IDS[cls]
	local spec = ids and ids[index]
	if not spec then return nil end
	return spec, "Spec " .. index, "", 900000 + spec, "DAMAGER", 1, 0, (not tr.noArt) and ("MockArt" .. spec) or nil, 0, true
end

function C_Traits.GetTreeInfo(configID, treeID)
	if not tr.trees[treeID] then return nil end
	return { ID = treeID, gates = {}, hideSingleRankNumbers = false, rootNodeID = 0,
		uiTextureKit = (not tr.noArt) and ("mockkit-" .. treeID) or nil }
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
	"SwitchToLoadoutByIndex", "SwitchToLoadoutByName", "ViewLoadout", "RenameConfig",
	"SetStarterBuildActive", "SwitchToSpecializationByIndex", "SwitchToSpecializationByName" }) do
	forbid("C_ClassTalents", name)
end
-- SPEC-24 BKT-01: nothing of Accord ever equips, moves or uses an item (the gear sets of M18.10)
C_Item = C_Item or {}
C_Container = C_Container or {}
C_EquipmentSet = C_EquipmentSet or {}
forbid("C_Item", "EquipItemByName")
forbid("C_Container", "PickupContainerItem")
forbid("C_Container", "UseContainerItem")
for _, name in ipairs({ "UseEquipmentSet", "CreateEquipmentSet", "SaveEquipmentSet" }) do forbid("C_EquipmentSet", name) end
for _, name in ipairs({ "LearnTalent", "LearnTalents", "EquipItemByName", "EquipItem", "PickupInventoryItem", "PickupItem",
	"PickupContainerItem", "UseContainerItem", "UseItemByName", "AutoEquipCursorItem" }) do
	_G[name] = function()
		tr.forbidden[#tr.forbidden + 1] = name
		error(name .. " was called", 0)
	end
end
