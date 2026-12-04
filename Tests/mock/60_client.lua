-- Adapted from Azeroth Guild Finder (Tests/mock/60_client.lua), same owner, GPL-3.0 (ADR 0018).
-- Mock client, part 7: the player, the client build and the addon manager.
--
-- Imitates: Ambiguate, UnitName, UnitFullName, UnitGUID, UnitLevel, UnitClass, UnitRace, UnitFactionGroup, UnitIsUnit, GetRealmName,
-- GetNormalizedRealmName, GetLocale, GetBuildInfo, WOW_PROJECT_ID / WOW_PROJECT_CAMELOT, IsLoggedIn, GetAddOnMetadata,
-- C_AddOns.GetAddOnMetadata / IsAddOnLoaded / DoesAddOnExist / GetAddOnEnableState / GetNumAddOns / GetAddOnInfo,
-- GetMaxPlayerLevel, UnitQuestTrivialLevelRange, GetAverageItemLevel, GetMoney, GetXPExhaustion, UnitXPMax, IsResting.
-- Dump files: ../WoW-Addons/docs/api/ (Player-Character, AddOns-Scripting); api.json "meta" gives the build
-- (1.60.1, interface 16001). The numeric value of WOW_PROJECT_CAMELOT is not in the dump: use the constant, never a
-- number. GetMaxPlayerLevel and GetAverageItemLevel are "to verify" in the spec.
--
-- Configure with Mock.player (kept across Mock.Reload): name, realm (display name, may contain spaces), faction
-- ("Horde" or "Alliance"), level, classFile ("WARRIOR"), locale, maxLevel, loggedIn, money, restXP, xpMax, resting.
local Mock, H = ...
local W = Mock.world

W.player = W.player or {
	name = "Testchar", realm = "Test Realm", faction = "Horde", level = 60, classFile = "WARRIOR", classId = 1,
	race = "Orc", raceFile = "Orc", raceId = 2,
	locale = "enUS", maxLevel = 60, loggedIn = false, guid = "Player-1-0000A001",
}
local player = W.player
Mock.player = player

WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC = 1, 2
WOW_PROJECT_CAMELOT = 99
WOW_PROJECT_ID = WOW_PROJECT_CAMELOT

local CLASS_NAMES = {
	WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}

local function isPlayer(unit) return unit == "player" or unit == nil end

function GetLocale() return player.locale end
function GetRealmName() return player.realm end
function GetNormalizedRealmName() return (player.realm:gsub("[%s%-']", "")) end
function GetBuildInfo() return "1.60.1", "70170", "Oct  1 2026", 16001, "1.60.1", "Release" end
-- The memory the game attributes to an addon (KB): Mock.player.addonMemory, 2048.25 by default; nil makes the call
-- return nothing, like a client that does not have the figure.
function UpdateAddOnMemoryUsage() end
function GetAddOnMemoryUsage(name) return player.addonMemory ~= false and (player.addonMemory or 2048.25) or nil end
function GetCurrentRegion() return 3 end   -- EU
function GetCurrentRegionName() return "EU" end

-- Ambiguate(fullName, context): "none" and "mail" drop the realm of the player's own realm, "short" drops every
-- realm, "all" keeps the name as it is.
function Ambiguate(fullName, context)
	local name, realm = fullName:match("^([^%-]+)%-(.+)$")
	if not name then return fullName end
	if context == "all" then return fullName end
	if context == "short" or realm == GetNormalizedRealmName() then return name end
	return fullName
end

function UnitName(unit)
	if isPlayer(unit) then return player.name, nil end
end
function UnitFullName(unit)
	if isPlayer(unit) then return player.name, GetNormalizedRealmName() end
end
function UnitGUID(unit) if isPlayer(unit) then return player.guid end end
function UnitLevel(unit) if isPlayer(unit) then return player.level end end
function UnitIsUnit(a, b) return isPlayer(a) and isPlayer(b) and a == b end
function UnitExists(unit) return isPlayer(unit) end
function UnitClass(unit)
	if isPlayer(unit) then return CLASS_NAMES[player.classFile] or player.classFile, player.classFile, player.classId end
end
function UnitRace(unit)
	if isPlayer(unit) then return player.race, player.raceFile, player.raceId end
end
function UnitFactionGroup(unit)
	if isPlayer(unit) then return player.faction, player.faction end   -- englishFaction, localizedFaction
end
function UnitAffectingCombat() return false end
function GetMaxPlayerLevel() return player.maxLevel end
-- The game's "green range" (issue #549): Mock.player.trivialRange, nil = the client does not say.
function UnitQuestTrivialLevelRange(unit) if isPlayer(unit) then return player.trivialRange end end
-- The item level (M19.6): Mock.player.itemLevel = the average of what the character wears (nil = 0, as at login);
-- Mock.SetItemLevel(v) changes it and fires PLAYER_AVG_ITEM_LEVEL_UPDATE.
function GetAverageItemLevel()
	local v = player.itemLevel or 0
	return v + 3, v, v
end
function Mock.SetItemLevel(v)
	player.itemLevel = v
	Mock.Fire("PLAYER_AVG_ITEM_LEVEL_UPDATE")
end
-- The Personal section (M19.2): Mock.player.money (copper), restXP (nil = none), xpMax, resting (true in an inn).
function GetMoney() return player.money or 0 end
function GetXPExhaustion() return player.restXP end
function UnitXPMax(unit) if isPlayer(unit) then return player.xpMax or 10000 end end
function IsResting() return player.resting == true end

function IsLoggedIn() return player.loggedIn end

-- Battle.net: the player's own BattleTag (Mock.player.battleTag, nil = not logged in to Battle.net) [verify S8].
-- BNet_GetBattleTagSelf is a FrameXML global of the client; BNGetInfo is in api.json.
function BNet_GetBattleTagSelf() return player.battleTag end
function BNGetInfo() return 1, player.battleTag, 1, nil, false, false, false end

-- AddOn metadata comes from the TOC the harness parsed. Other addons (M10.2): Mock.addons[folder] = { loaded = bool,
-- enabled = bool (default true), version = "1.0.2", title = "Name", security = "INSECURE" }; a folder that is not listed
-- does not exist. Kept across Mock.Reload. By index (M9.9) the addons are this one and the listed ones, by folder name.
W.addons = W.addons or {}
Mock.addons = W.addons
-- The folder of index `i`, or `i` itself when it already is a name.
local function addonName(i)
	if type(i) ~= "number" then return i end
	local names = { H.addonName }
	for name in pairs(W.addons) do names[#names + 1] = name end
	table.sort(names)
	return names[i]
end
local function getMetadata(name, field)
	name = addonName(name)
	if name == H.addonName then return H.tocFields[field] end
	local a = W.addons[name]
	if a and field == "Version" then return a.version end
end
GetAddOnMetadata = getMetadata
C_AddOns = {
	GetAddOnMetadata = getMetadata,
	-- loadedOrLoading, loaded
	IsAddOnLoaded = function(name)
		name = addonName(name)
		if name == H.addonName or name == nil then return true, true end
		local a = W.addons[name]
		local loaded = a ~= nil and a.loaded == true
		return loaded, loaded
	end,
	GetNumAddOns = function()
		local n = 1
		for _ in pairs(W.addons) do n = n + 1 end
		return n
	end,
	-- name, title, notes, loadable, reason, security
	GetAddOnInfo = function(index)
		local name = addonName(index)
		if name == H.addonName then return name, H.tocFields.Title, H.tocFields.Notes, true, nil, "INSECURE" end
		local a = W.addons[name]
		if a then return name, a.title or name, "", true, nil, a.security or "INSECURE" end
	end,
	DoesAddOnExist = function(name) return name == H.addonName or W.addons[name] ~= nil end,
	-- Enum.AddOnEnableState: 0 none, 1 some characters, 2 all
	GetAddOnEnableState = function(name)
		if name == H.addonName then return 2 end
		local a = W.addons[name]
		if not a or a.enabled == false then return 0 end
		return 2
	end,
}
function IsAddOnLoaded(name) return (C_AddOns.IsAddOnLoaded(name)) end

-- Sounds: PlaySound records the id; SOUNDKIT is the client's table of constants (the values are the retail ones).
SOUNDKIT = { TELL_MESSAGE = 3081, RAID_WARNING = 8959 }
Mock.sounds = {}
function PlaySound(id) Mock.sounds[#Mock.sounds + 1] = id return true end
