-- Mock client, part 9c: what gathering, Lockpicking and the zone names read (M17.6; SPEC-21 §4.5, §4.6, §8).
--
-- Imitates (all in the API dump): C_TooltipInfo.GetWorldCursor and GetItemByID (lines with leftText: the fields of
-- TooltipData are not described, [verify] in game), WORLD_CURSOR_TOOLTIP_UPDATE, the loot globals GetNumLootItems,
-- GetLootSlotLink and GetLootSourceInfo, C_Map.GetAreaInfo, GetMapPosFromWorldPos, GetMapInfoAtPosition and GetMapInfo,
-- CreateVector2D. The global strings are the classic client's English ones [verify on Forever].
--
-- Configure (kept across Mock.Reload):
--   Mock.gather.Hover({ "Copper Vein", "Requires Mining (1)" })   the object under the mouse (fires the event); nil: none
--   Mock.gather.items = { [itemID] = { "Name", "Locked", "Requires Lockpicking (75)" } }   item tooltips
--   Mock.gather.itemReads                                          the ids whose tooltip was read, in order
--   Mock.gather.Loot({ { item, "GameObject" | "Creature" }, ... })  opens a loot window (fires LOOT_OPENED)
--   Mock.gather.areas = { [areaID] = "Name" }
--   Mock.gather.zone = function(continent, x, y) -> name | nil     the zone at a world point
local Mock = ...
local W = Mock.world

W.gather = W.gather or { items = {}, areas = {}, itemReads = {}, loot = {} }
local g = W.gather
Mock.gather = g

ITEM_MIN_SKILL = "Requires %s (%d)"
ERR_USE_LOCKED_WITH_SPELL_KNOWN_SI = "Requires %s %d"
LOCKED_WITH_SPELL = "Requires %s"

local function data(lines)
	if not lines then return nil end
	local out = { lines = {} }
	for i, text in ipairs(lines) do out.lines[i] = { leftText = text } end
	return out
end

C_TooltipInfo = C_TooltipInfo or {}
function C_TooltipInfo.GetWorldCursor() return data(g.hover) end
function C_TooltipInfo.GetItemByID(id)
	g.itemReads[#g.itemReads + 1] = id
	return data(g.items[id])
end

function g.Hover(lines)
	g.hover = lines
	Mock.Fire("WORLD_CURSOR_TOOLTIP_UPDATE", 0)
end

function GetNumLootItems() return #g.loot end
function GetLootSlotLink(slot)
	local l = g.loot[slot]
	return l and ("|cffffffff|Hitem:%d::::::::60:::::|h[x]|h|r"):format(l[1]) or nil
end
function GetLootSourceInfo(slot)
	local l = g.loot[slot]
	if not l then return nil end
	return ("%s-0-1465-0-2105-1731-000043F59F"):format(l[2] or "GameObject"), l[3] or 1
end
function g.Loot(list)
	g.loot = list
	Mock.Fire("LOOT_OPENED", false, false)
end

function CreateVector2D(x, y)
	return { x = x, y = y, GetXY = function(self) return self.x, self.y end }
end

C_Map = C_Map or {}
function C_Map.GetAreaInfo(area) return g.areas[area] end
-- The world point travels as the "map position": the zone is told by GetMapInfoAtPosition.
function C_Map.GetMapPosFromWorldPos(continent, pos) return 1000 + continent, CreateVector2D(pos.x, pos.y) end
function C_Map.GetMapInfoAtPosition(uiMap, x, y)
	local name = g.zone and g.zone(uiMap - 1000, x, y)
	if not name then return nil end
	return { mapID = uiMap + 1, name = name, mapType = 3, parentMapID = uiMap }
end
function C_Map.GetMapInfo(uiMap) return { mapID = uiMap, name = "Continent", mapType = 2, parentMapID = 0 } end
