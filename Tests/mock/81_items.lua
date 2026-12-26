-- Mock client, part 10b: item information for the bank view (Accord, M5.3).
--
-- Imitates: C_Item.GetItemInfo, C_Item.GetItemIconByID, C_Item.RequestLoadItemDataByID (dump: system Item) and the event
-- GET_ITEM_INFO_RECEIVED. The client knows an item's name only after it was requested (the cache); the icon is known
-- at once, as in the client (GetItemIconByID works for any id).
--
-- Configure (kept across Mock.Reload):
--   Mock.items.info = { [itemID] = { name = "Linen Cloth", quality = 1, icon = 132889 } }
--   Mock.items.cached = { [itemID] = true }   -- ids whose names are already loaded
--   Mock.items.requests                       -- the ids asked for with RequestLoadItemDataByID, in order
--   C_Item.GetItemQualityByID(id)              -- the quality of a loaded item, else nil (M19.13)
--   C_Item.IsItemDataCachedByID(id), C_Item.GetItemNameByID(id)   -- whether it is loaded, and its name then (M35.6)
--   C_CurrencyInfo.GetCoinTextureString(copper)   -- "<copper>c" stands for the text with the coin pictures (M35.6)
--   Mock.items.info[id].equipLoc               -- "INVTYPE_HEAD"...: C_Item.GetItemInfoInstant's itemEquipLoc (M18.10)
--   Mock.items.info[id].classID                -- the class it gives (Enum.ItemClass), 4 = armour when left out (M35.5)
--   Mock.items.info[id].subClassID             -- its sub-class, 0 when left out (M35.7)
--   Mock.items.classes[classID] = { name = , [subClassID] = }   -- GetItemClassInfo and GetItemSubClassInfo (M35.7)
--   ChatEdit_InsertLink(link)                  -- the game's: no chat box open, so it inserts nothing (false); the
--                                                 links it was given are in Mock.items.inserted
local Mock, H = ...
local W = Mock.world

W.items = W.items or { info = {}, cached = {}, requests = {} }
local items = W.items
Mock.items = items

local function link(id, info)
	return ("|cffffffff|Hitem:%d::::::::60:::::|h[%s]|h|r"):format(id, info.name)
end

C_Item = {}

-- itemName, itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture
function C_Item.GetItemInfo(id)
	if type(id) == "string" then   -- a name: only an item already loaded is found, as in the client
		local name = id:lower()
		for itemID, i in pairs(items.info) do
			if items.cached[itemID] and i.name:lower() == name then id = itemID end
		end
	end
	local info = items.info[id]
	if not info or not items.cached[id] then return nil end
	return info.name, link(id, info), info.quality or 1, 1, 1, "Miscellaneous", "Junk", 20, "", info.icon or 134400
end

-- itemID, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID: known at once, as in the client
function C_Item.GetItemInfoInstant(id)
	local info = items.info[id]
	if not info then return nil end
	return id, "Armor", "Misc", info.equipLoc or "", info.icon or 134400, info.classID or 4, info.subClassID or 0
end

-- The names of the classes and sub-classes of items, and of the qualities, as the client says them (M35.7).
items.classes = items.classes or {
	[0] = { name = "Consumable", [0] = "Explosives and Devices", [1] = "Potion", [5] = "Food & Drink" },
	[2] = { name = "Weapon", [4] = "One-Handed Maces", [7] = "One-Handed Swords", [15] = "Daggers" },
	[4] = { name = "Armor", [0] = "Miscellaneous", [1] = "Cloth", [4] = "Plate" },
	[7] = { name = "Trade Goods", [0] = "Trade Goods", [5] = "Cloth" },
}
function C_Item.GetItemClassInfo(classID)
	local c = items.classes[classID]
	return c and c.name or nil
end
function C_Item.GetItemSubClassInfo(classID, subClassID)
	local c = items.classes[classID]
	return c and c[subClassID] or nil, false
end
ITEM_QUALITY0_DESC, ITEM_QUALITY1_DESC, ITEM_QUALITY2_DESC = "Poor", "Common", "Uncommon"
ITEM_QUALITY3_DESC, ITEM_QUALITY4_DESC, ITEM_QUALITY5_DESC = "Rare", "Epic", "Legendary"
OTHER = "Other"

items.inserted = {}
function ChatEdit_InsertLink(link)
	items.inserted[#items.inserted + 1] = link
	return false
end

-- The quality of an item, only once the client has loaded it (as GetItemInfo): the diary of M19.13 asks for the rest.
function C_Item.GetItemQualityByID(id)
	local info = items.info[id]
	if not info or not items.cached[id] then return nil end
	return info.quality or 1
end

function C_Item.IsItemDataCachedByID(id)
	return items.info[id] ~= nil and items.cached[id] == true
end

function C_Item.GetItemNameByID(id)
	local info = items.info[id]
	if not info or not items.cached[id] then return nil end
	return info.name
end

C_CurrencyInfo = C_CurrencyInfo or {}
function C_CurrencyInfo.GetCoinTextureString(copper)
	return ("%.0fc"):format(copper)
end

function C_Item.GetItemIconByID(id)
	local info = items.info[id]
	return info and info.icon or 134400
end

function C_Item.RequestLoadItemDataByID(id)
	items.requests[#items.requests + 1] = id
	if items.info[id] then
		C_Timer.After(0, function()
			items.cached[id] = true
			Mock.Fire("GET_ITEM_INFO_RECEIVED", id, true)
		end)
	end
end
