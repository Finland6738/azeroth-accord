-- Other players a unit token can show, the inspect, and the game's menu system (the guild discovery, M20.4).
-- Imitates: UnitIsPlayer, and UnitGUID / UnitName / UnitFullName / UnitExists / UnitFactionGroup / UnitIsUnit /
-- GetGuildInfo for the units a test sets (they win over the other mocks for those tokens only); CanInspect, NotifyInspect
-- (INSPECT_READY with the unit's GUID a moment later), ClearInspectPlayer, C_PaperDollInfo.GetInspectGuildInfo, the
-- frame InspectFrame; and Menu.ModifyMenu, the menu system of Blizzard_Menu.
-- Dump: UnitIsPlayer, UnitFactionGroup, GetGuildInfo, UnitIsUnit, CanInspect, NotifyInspect, ClearInspectPlayer are
-- api.json globals; GetInspectGuildInfo is in the PaperDollInfo system (C_PaperDollInfo); INSPECT_READY(inspecteeGUID) is
-- an event. The dump has NO `Menu` table (SPEC-25 §8, R47): the mock follows the retail Menu API (ModifyMenu(tag,
-- fn(owner, rootDescription, contextData)), rootDescription:CreateButton(text, fn) and :CreateDivider()).
--
--   Mock.players.Set(unit, { name, second, guid, faction, guild, members, points, canInspect, silent })   nil: it goes
--       second = the realm or (Forever) the surname, as the second result of UnitFullName; silent = no INSPECT_READY
--   Mock.players.inspectWindow = true      the game's inspect window is open
--   Mock.players.notified, .cleared        NotifyInspect and ClearInspectPlayer calls
--   Mock.menu.Remove()                     no Menu table (call it in a setup, before the addon loads)
--   Mock.menu.Load()                       the Menu table appears and ADDON_LOADED("Blizzard_Menu") fires
--   Mock.menu.Open(tag, contextData)       runs what the addons added to that menu: { buttons = { {text, fn} }, dividers }
local Mock = ...

local players = { units = {}, notified = 0, cleared = 0, inspected = {} }
Mock.players = players
function players.Set(unit, p) players.units[unit] = p end

local function of(unit) return type(unit) == "string" and players.units[unit] or nil end

local baseGUID, baseName, baseFull, baseExists, baseFaction, baseIsUnit, baseGuildInfo =
	UnitGUID, UnitName, UnitFullName, UnitExists, UnitFactionGroup, UnitIsUnit, GetGuildInfo

function UnitGUID(unit) local p = of(unit) if p then return p.guid end return baseGUID(unit) end
function UnitName(unit) local p = of(unit) if p then return p.name, nil end return baseName(unit) end
function UnitFullName(unit) local p = of(unit) if p then return p.name, p.second end return baseFull(unit) end
function UnitExists(unit) if of(unit) then return true end return baseExists(unit) end
function UnitFactionGroup(unit) local p = of(unit) if p then return p.faction, p.faction end return baseFaction(unit) end
function UnitIsUnit(a, b)
	local pa, pb = of(a), of(b)
	if pa or pb then return pa ~= nil and pa == pb end
	return baseIsUnit(a, b)
end
function UnitIsPlayer(unit)
	if of(unit) then return true end
	if Mock.world.creatures and Mock.world.creatures[unit] then return false end
	return UnitExists(unit) and true or false
end
function GetGuildInfo(unit)
	local p = of(unit)
	if p then
		if not p.guild then return nil end
		return p.guild, "Member", 4, nil
	end
	return baseGuildInfo(unit)
end

function CanInspect(unit)
	local p = of(unit)
	return p ~= nil and p.canInspect ~= false
end

function NotifyInspect(unit)
	local p = of(unit)
	players.notified = players.notified + 1
	if not p or p.silent then return end
	local guid = p.guid
	C_Timer.After(0.3, function()
		players.inspected[guid] = true
		Mock.Fire("INSPECT_READY", guid)
	end)
end

function ClearInspectPlayer()
	players.cleared = players.cleared + 1
	players.inspected = {}
end

C_PaperDollInfo = C_PaperDollInfo or {}
function C_PaperDollInfo.GetInspectGuildInfo(unit)
	local p = of(unit)
	if not (p and p.guild and players.inspected[p.guid]) then return 0, 0, "", "" end
	return p.points or 0, p.members or 0, p.guild, p.second or ""
end

InspectFrame = { IsShown = function() return players.inspectWindow == true end }

-- The menu system.
local menu = { hooks = {} }
Mock.menu = menu

local function newMenu()
	return { ModifyMenu = function(tag, fn)
		menu.hooks[tag] = menu.hooks[tag] or {}
		table.insert(menu.hooks[tag], fn)
	end }
end
Menu = newMenu()

function menu.Remove() Menu = nil end
function menu.Load()
	Menu = newMenu()
	Mock.Fire("ADDON_LOADED", "Blizzard_Menu")
end
function menu.Hooked(tag) return #(menu.hooks[tag] or {}) end

function menu.Open(tag, ctx)
	local root = { buttons = {}, dividers = 0 }
	function root:CreateButton(text, fn) self.buttons[#self.buttons + 1] = { text = text, fn = fn } return {} end
	function root:CreateDivider() self.dividers = self.dividers + 1 return {} end
	for _, fn in ipairs(menu.hooks[tag] or {}) do fn(nil, root, ctx) end
	return root
end
