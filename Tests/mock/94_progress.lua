-- Mock client, part 20: the character's reputations and currencies (Accord, M19.5; SPEC-23 §4).
--
-- Imitates, read only (all in the API dump): C_Reputation.GetNumFactions, GetFactionDataByIndex (the FactionData fields
-- Accord reads) and C_CurrencyInfo.GetCurrencyListSize, GetCurrencyListInfo (CurrencyInfo); the events UPDATE_FACTION
-- and CURRENCY_DISPLAY_UPDATE. A header the player collapsed hides the rows under it, as the game's panels do. Every call
-- that changes them (expand or collapse a header, watch a faction, at war, inactive, backpack, unused) fails the test
-- when called; the names called are in Mock.progress.forbidden.
--
-- Configure (kept across Mock.Reload, set again after a Mock.Relog):
--   Mock.progress.factions = { { header = "Classic", collapsed = bool } or
--       { id, name, standing = 1..8, value = reputation, lo, hi, atWar, headerWithRep = true, child = true } }
--   Mock.progress.currencies = { { header = "Miscellaneous", collapsed = bool } or { id, name, quantity, max, accountWide } }
--   Mock.progress.missing = true: no C_Reputation and no C_CurrencyInfo list
local Mock, H = ...
local W = Mock.world

W.progress = W.progress or { factions = {}, currencies = {}, forbidden = {} }
local pg = W.progress
Mock.progress = pg

-- The rows the game lists: a collapsed header hides what follows it until the next header.
local function shown(rows)
	local out, hide = {}, false
	for _, r in ipairs(rows or {}) do
		if r.header then
			out[#out + 1] = r
			hide = r.collapsed == true
		elseif not hide then
			out[#out + 1] = r
		end
	end
	return out
end

local function forbid(name)
	return function()
		pg.forbidden[#pg.forbidden + 1] = name
		error("Accord must never call " .. name)
	end
end

C_Reputation = C_Reputation or {}
function C_Reputation.GetNumFactions()
	if pg.missing then error("missing") end
	return #shown(pg.factions)
end
function C_Reputation.GetFactionDataByIndex(i)
	local r = shown(pg.factions)[i]
	if not r then return nil end
	if r.header then
		return { factionID = 0, name = r.header, isHeader = true, isCollapsed = r.collapsed == true, reaction = 0,
			currentStanding = 0, currentReactionThreshold = 0, nextReactionThreshold = 0, isChild = false,
			isHeaderWithRep = false, atWarWith = false }
	end
	return { factionID = r.id, name = r.name, description = "", reaction = r.standing or 4, currentStanding = r.value or 0,
		currentReactionThreshold = r.lo or 0, nextReactionThreshold = r.hi or 3000, atWarWith = r.atWar == true,
		canToggleAtWar = true, isChild = r.child == true, isHeader = r.headerWithRep == true,
		isHeaderWithRep = r.headerWithRep == true, isCollapsed = false, isWatched = false, hasBonusRepGain = false,
		canSetInactive = true, isAccountWide = false }
end
for _, name in ipairs({ "ExpandFactionHeader", "CollapseFactionHeader", "ExpandAllFactionHeaders",
	"CollapseAllFactionHeaders", "SetWatchedFactionByIndex", "SetWatchedFactionByID", "ToggleFactionAtWar",
	"SetFactionActive", "SetSelectedFaction" }) do
	C_Reputation[name] = forbid("C_Reputation." .. name)
end

C_CurrencyInfo = C_CurrencyInfo or {}
function C_CurrencyInfo.GetCurrencyListSize()
	if pg.missing then error("missing") end
	return #shown(pg.currencies)
end
function C_CurrencyInfo.GetCurrencyListInfo(i)
	local r = shown(pg.currencies)[i]
	if not r then return nil end
	if r.header then
		return { name = r.header, isHeader = true, isHeaderExpanded = r.collapsed ~= true, currencyListDepth = 0,
			quantity = 0, maxQuantity = 0 }
	end
	return { name = r.name, description = "", currencyID = r.id, isHeader = false, isHeaderExpanded = false,
		currencyListDepth = 1, isTypeUnused = false, isShowInBackpack = false, quantity = r.quantity or 0,
		trackedQuantity = 0, iconFileID = 0, maxQuantity = r.max or 0, canEarnPerWeek = false, quantityEarnedThisWeek = 0,
		isTradeable = false, quality = 1, maxWeeklyQuantity = 0, totalEarned = 0, discovered = true,
		useTotalEarnedForMaxQty = false, isAccountWide = r.accountWide == true, isAccountTransferable = false,
		transferPercentage = 0, rechargingCycleDurationMS = 0, rechargingAmountPerCycle = 0 }
end
for _, name in ipairs({ "ExpandCurrencyList", "SetCurrencyBackpack", "SetCurrencyBackpackByID", "SetCurrencyUnused",
	"SetCurrencyFilter", "PickupCurrency", "RequestCurrencyFromAccountCharacter" }) do
	C_CurrencyInfo[name] = forbid("C_CurrencyInfo." .. name)
end
