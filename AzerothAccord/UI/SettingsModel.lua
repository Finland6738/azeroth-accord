-- SettingsModel, the part that needs the interface (the options themselves are Data/SettingsModel.lua, M36.1): who sees
-- the two options of the floating icon, the Roster columns, the place of the on-screen notices among the defaults, and
-- the /accord debug section (registered here to keep its place in the report). Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = ns.SettingsModel

local ipairs = ipairs

local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

-- the floating icon (issue #529): the officers' (applications) and the guild-less player's (Guild Finder)
Model.OPTION.floatIcon.visible = function() return ns.FloatIconModel ~= nil and ns.FloatIconModel.Face() ~= nil end
Model.OPTION.floatPending.visible = function() return ns.FloatIconModel ~= nil and ns.FloatIconModel.Mode() == "officer" end

---------------------------------------------------------------------------------------------------------------------
-- Roster columns (UI/RosterModel.lua, saved per character)
---------------------------------------------------------------------------------------------------------------------
-- { { id, label, on, always }, ... } for the columns that exist now.
function Model.ColumnChoices()
	local RM = ns.RosterModel
	local view = ns.RosterView
	if not (RM and view and view.Model) then return {} end
	local model = view:Model()
	local out = {}
	for _, c in ipairs(RM.COLUMNS) do
		if RM.ColumnOn(c) then
			out[#out + 1] = { id = c.id, label = c.label, on = model:HasColumn(c.id), always = c.always == true }
		end
	end
	return out
end

function Model.ToggleColumn(id)
	local view = ns.RosterView
	if not (view and view.Model) then return false end
	local model = view:Model()
	local def = ns.RosterModel and ns.RosterModel.COLUMN[id]
	if not def or def.always then return false end
	model:ToggleColumn(id)
	model:Save()
	if view.Changed then view:Changed(true) end
	emit("SETTINGS_CHANGED", "columns")
	return true
end

function Model.ResetColumns()
	local view = ns.RosterView
	if not (view and view.Model) then return false end
	local model = view:Model()
	model:SetColumns(model:DefaultColumns())
	model:Save()
	if view.Changed then view:Changed(true) end
	emit("SETTINGS_CHANGED", "columns")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- What the interface adds to "Restore defaults" (Data/SettingsModel.lua)
---------------------------------------------------------------------------------------------------------------------
Model.NOTICE_ENTRIES[#Model.NOTICE_ENTRIES + 1] = { changed = function() return ns.Toast ~= nil and ns.Toast:Moved() end,
	restore = function() return ns.Toast:ResetPosition() end }

local function columnsChanged()
	local model = ns.RosterView:Model()
	local default = {}
	for _, id in ipairs(model:DefaultColumns()) do default[id] = true end
	for _, c in ipairs(ns.RosterModel.COLUMNS) do
		if ns.RosterModel.ColumnOn(c) and model:HasColumn(c.id) ~= (default[c.id] == true) then return true end
	end
	return false
end

function Model.ENTRIES.columns()
	if not (ns.RosterModel and ns.RosterView and ns.RosterView.Model) then return {} end
	return { { changed = columnsChanged, restore = function() return Model.ResetColumns() end } }
end

if ns.addon and ns.addon.AddDebugSection then
	ns.addon:AddDebugSection("Settings", function() return Model.DebugLines() end)
end
