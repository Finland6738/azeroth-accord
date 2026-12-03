-- Minimap: the minimap button and the data broker object of Accord (issue #451, review I-01; SPEC-04 §7). Lua 5.1.
-- One LibDataBroker launcher, "AzerothAccord", with the addon's logo (docs/specs/ui-icons.md §5), and LibDBIcon's button
-- of it on the minimap. A left click opens or closes the Accord window; the tooltip is the one of the AddOn Compartment
-- (Shell.FillTooltip: sync state, requests, things to do). A broker display of another addon shows the same object.
-- Settings -> Appearance -> "Minimap button" (account.settings.minimapButton) hides the button;
-- account.settings.minimap is LibDBIcon's own table: where the button was dragged to (minimapPos) and `hide`, written
-- here from the setting.
--   MinimapButton:Install()  makes the button (at login)    MinimapButton:Apply()  shows or hides it
local ADDON_NAME, ns = ...
ns = ns or {}
local MinimapButton = {}
ns.MinimapButton, ns.modules = MinimapButton, ns.modules or {}
ns.modules.MinimapButton = MinimapButton

local type = type

MinimapButton.NAME = ADDON_NAME

local broker = LibStub("LibDataBroker-1.1", true)
local icon = LibStub("LibDBIcon-1.0", true)

local function onClick(_, button)
	if button == "LeftButton" and ns.addon then ns.addon:Toggle() end
end

local function onTooltipShow(tooltip)
	tooltip:AddLine(ns.L["ADDON_TITLE"])
	if ns.Shell then ns.Shell.FillTooltip(tooltip) end
end

if broker and ns.Assets then
	MinimapButton.object = broker:NewDataObject(MinimapButton.NAME, { type = "launcher", label = ns.L["ADDON_TITLE"],
		icon = ns.Assets.logos.logo_64.path, OnClick = onClick, OnTooltipShow = onTooltipShow })
end

local function settings()
	local C = ns.Config
	local db = C and C.db and C.db.account and C:Get("account.settings.minimap")
	if type(db) ~= "table" then return nil end
	db.hide = C:Get("account.settings.minimapButton") == false
	return db
end

function MinimapButton:Install()
	if not (icon and self.object) or icon:IsRegistered(self.NAME) then return false end
	local db = settings()
	if not db then return false end
	icon:Register(self.NAME, self.object, db)
	return true
end

function MinimapButton:Apply()
	local db = settings()
	if not (db and icon and icon:IsRegistered(self.NAME)) then return false end
	icon:Refresh(self.NAME, db)
	return true
end

if ns.addon then
	ns.addon.MinimapButton = MinimapButton
	if ns.Bus then
		ns.Bus:On("CONFIG_CHANGED", function(path)
			if path == "account.settings.minimapButton" then MinimapButton:Apply() end
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() MinimapButton:Install() end) end
end
