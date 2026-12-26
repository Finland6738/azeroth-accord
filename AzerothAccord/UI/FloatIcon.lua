-- FloatIcon: the floating notification icon on screen (issue #529; SPEC-25 §9.4 and §15.9). Lua 5.1.
-- Ported from Azeroth Guild Finder (UI/Notify.lua), same owner, GPL-3.0 (ADR 0018), in Accord's colours and widgets. One
-- movable round icon, two faces (UI/FloatIconModel.lua decides which, and everything else that can be tested):
--   * the officers': the guild emblem in miniature with the gloss and metal frame of the guild page, scaled down; the badge
--     counts the applications waiting; left click opens or closes Accord; right click the quick list;
--   * the guild-less player's: the Guild Finder artwork (Media/guild_finder_128); the badge counts the answers not seen
--     yet; left click opens Guilds > Discover; right click the short list of the player's applications.
-- The icon and its list follow the interface size (#457); the saved place is in the screen's units, so a new size does
-- not move it.
-- Shift-drag moves it; the place is saved per character (char.ui.floatPos). It is hidden in combat. The tooltip says the
-- actions and the count. Invite goes through Data/Reach.lua (AppDesk:Invite, issue #455) and Decline asks first, with the
-- dialog of the Applications page (AppDeskView:AskDecline): nothing acts without the officer's click (ADR 0023).
-- Issue #846: every other player in a guild gets a third face, the bell (icon `notifications`): the badge counts the notices
-- not seen yet (the unread of the Notices page), the icon is there only while one waits, a click opens Action Center >
-- Notices. The officers' and the guild-less face keep their own and show the same count on a small bell chip.
-- Settings -> Notices: "Notification icon on screen" (account.settings.floatIcon) and, for the officers, "Only when
-- something is pending" (account.settings.floatPending). The sound of a new application is the module's own output
-- (account.settings.notify.apps.sound, Data/Notify.lua).
local ADDON_NAME, ns = ...
ns = ns or {}
local Float = {}
ns.FloatIcon, ns.modules = Float, ns.modules or {}
ns.modules.FloatIcon = Float

local L, Widgets, Theme, Assets = ns.L, ns.Widgets, ns.Theme, ns.Assets
local ipairs, pcall = ipairs, pcall

Float.NAME = "AzerothAccordFloatIcon"
Float.LIST_NAME = "AzerothAccordFloatList"
Float.EMBLEM = 34          -- the emblem inside the 44 point disc
Float.LIST_W = 340
Float.ROW_H = 40
Float.PAD = 12
Float.TOP = 40             -- the title row of the list

local function Model() return ns.FloatIconModel end
local function C() return ns.Compat end
local function setting(key)
	local v = ns.Config and ns.Config.db and ns.Config:Get("account.settings." .. key)
	if v == nil then return true end
	return v == true
end

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
-- The face: "officer", "guildless" or "bell" (issue #846); Model.Mode() is only the first two.
function Float:Mode() return Model().Face() end
function Float:Count() return Model().Count(self:Mode()) end

function Float:ShouldShow()
	local mode = self:Mode()
	return Model().Visible(mode, { enabled = setting("floatIcon"), onlyPending = setting("floatPending"),
		count = Model().Count(mode), combat = self.combat == true or C().InCombat() })
end

---------------------------------------------------------------------------------------------------------------------
-- The icon
---------------------------------------------------------------------------------------------------------------------
local function onDragStart(self)
	if not (IsShiftKeyDown and IsShiftKeyDown()) then return end   -- Shift-drag moves it: a plain drag never does
	Float:CloseList()
	Float.dragging = true
	self:StartMoving()
end

local function onDragStop(self)
	self:StopMovingOrSizing()
	if Float.dragging then Float:SavePosition() end
	Float.dragging = false
end

function Float:Create()
	if self.frame then return self.frame end
	local size = Model().SIZE
	local f = CreateFrame("Button", Float.NAME, UIParent)
	f:SetSize(size, size)
	f:SetFrameStrata("MEDIUM")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:Hide()
	-- the disc under both faces: the theme's surface with its outline, so the emblem reads in the three themes
	f.disc = f:CreateTexture(nil, "BACKGROUND")
	f.disc:SetTexture(Assets.textures.circle.path)
	f.disc:SetAllPoints(f)
	Theme.Tint(f.disc, "surface-2")
	f.art = f:CreateTexture(nil, "ARTWORK")
	f.art:SetTexture(Assets.logos.guild_finder_128.path)
	f.art:SetAllPoints(f)
	f.art:Hide()
	-- the bell face (issue #846): the `notifications` icon of the atlas on the disc
	f.bell = Widgets.Icon(f, "notifications", 26, "text-1", "ARTWORK")
	f.bell:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.bell:Hide()
	-- the officers' and the guild-less face carry the notices not seen yet on a small bell chip at the lower right
	f.chip = CreateFrame("Frame", nil, f)
	f.chip:SetSize(18, 18)
	f.chip:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
	f.chip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 5, -4)
	f.chip.disc = f.chip:CreateTexture(nil, "BACKGROUND")
	f.chip.disc:SetTexture(Assets.textures.circle.path)
	f.chip.disc:SetAllPoints(f.chip)
	Theme.Tint(f.chip.disc, "surface-3")
	f.chip.bell = Widgets.Icon(f.chip, "notifications", 12, "warn", "ARTWORK")
	f.chip.bell:SetPoint("CENTER", f.chip, "CENTER", 0, 0)
	f.chip.badge = Widgets.Badge(f.chip, "")
	f.chip.badge:SetFrameLevel((f:GetFrameLevel() or 1) + 6)
	f.chip.badge:SetPoint("BOTTOMLEFT", f.chip, "BOTTOMRIGHT", -6, -3)
	f.chip.badge:Hide()
	f.chip:Hide()
	f.emblem = ns.Emblem.Create(f, Float.EMBLEM, { framed = true })
	f.emblem:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.emblem:Hide()
	f.over = f:CreateTexture(nil, "OVERLAY")
	f.over:SetTexture(Assets.textures.circle.path)
	f.over:SetAllPoints(f)
	Theme.Tint(f.over, "text-1", 0.12)
	f.over:Hide()
	f.badge = Widgets.Badge(f, "")
	f.badge:SetFrameLevel((f:GetFrameLevel() or 1) + 5)
	f.badge:SetPoint("TOPRIGHT", f, "TOPRIGHT", 6, 4)
	f.badge:Hide()
	f:SetScript("OnDragStart", onDragStart)
	f:SetScript("OnDragStop", onDragStop)
	f:SetScript("OnClick", function(_, button) Float:Click(button) end)
	f:HookScript("OnEnter", function(self) self.over:Show() end)
	f:HookScript("OnLeave", function(self) self.over:Hide() end)
	if Widgets.Tooltip then
		Widgets.Tooltip.Attach(f, function() return Model().Tooltip(Float:Mode(), Float:Count()) end, "BOTTOM")
	end
	self.frame = f
	Theme.ScalePopup(f)
	self:ApplyPosition()
	return f
end

function Float:ApplyPosition()
	local f = self.frame
	if not f then return end
	local point, relPoint, x, y = Model().FromSaved(ns.Config and ns.Config.db and ns.Config:Get(Model().POS_PATH))
	local k = f:GetScale() or 1
	f:ClearAllPoints()
	f:SetPoint(point, UIParent, relPoint, x / k, y / k)
end

function Float:SavePosition()
	local f = self.frame
	if not (f and ns.Config) then return nil end
	local point, _, relPoint, x, y = f:GetPoint(1)
	if not point then return nil end
	local k = f:GetScale() or 1
	local pos = { point = point, relPoint = relPoint or point, x = (x or 0) * k, y = (y or 0) * k }
	ns.Config:Set(Model().POS_PATH, pos)
	return pos
end

function Float:ResetPosition()
	if ns.Config then ns.Config:Set(Model().POS_PATH, nil) end
	self:ApplyPosition()
end

-- Draws the face of `mode` and the badge.
function Float:Paint(mode, count)
	local f = self.frame
	local officer, bell = mode == "officer", mode == "bell"
	f.art:SetShown(mode == "guildless")
	f.emblem:SetShown(officer)
	f.bell:SetShown(bell)
	if officer then f.emblem:SetEmblem(Model().Emblem()) end
	local notices = bell and 0 or Model().Notices()
	f.chip:SetShown(notices > 0)
	if notices > 0 then f.chip.badge:SetBadge(Model().Badge(notices)); f.chip.badge:Show() end
	local text = Model().Badge(count)
	f.badge:SetShown(text ~= "")
	if text ~= "" then f.badge:SetBadge(text) end
	self.mode, self.count = mode, count
end

function Float:Refresh()
	local show = self:ShouldShow()
	if show then
		local f = self:Create()
		self:Paint(self:Mode(), self:Count())
		f:Show()
		if self.list and self.list:IsShown() then self:RefreshList() end
	else
		self:CloseList()
		if self.frame then self.frame:Hide() end
		self.mode, self.count = nil, 0
	end
	return show
end

function Float:IsShown() return self.frame ~= nil and self.frame:IsShown() end

---------------------------------------------------------------------------------------------------------------------
-- Clicks
---------------------------------------------------------------------------------------------------------------------
function Float:Click(button)
	local action = Model().Click(self:Mode(), button)
	if action == "toggle" then
		self:CloseList()
		if ns.addon then ns.addon:Toggle() end
	elseif action == "notices" then
		self:CloseList()
		if ns.Shell then ns.Shell:OpenView("actions:notices") end
	elseif action == "discover" then
		self:CloseList()
		if ns.Shell then ns.Shell:OpenView("discover") end
	elseif action == "list" then
		self:ToggleList()
	end
	return action
end

function Float:OpenAll()
	self:CloseList()
	if self:Mode() == "officer" then
		if ns.OfficersView then return ns.OfficersView:OpenPage("applications") end
		return ns.Shell ~= nil and ns.Shell:OpenView("officers")
	end
	return ns.Shell ~= nil and ns.Shell:OpenView("applications")
end

function Float:OpenAccord()
	self:CloseList()
	if self:Mode() == "guildless" then return ns.Shell ~= nil and ns.Shell:OpenView("discover") end
	if ns.Shell and ns.Shell:IsShown() then return true end
	return ns.addon ~= nil and ns.addon:Toggle()
end

-- Invite: the game's guild invite through Reach, on the officer's click (AppDesk:Invite); a refusal says why.
function Float:Invite(id)
	local ok, why = ns.AppDesk:Invite(id, true)
	if not ok and why and ns.addon then
		ns.addon:Print(ns.AppDeskView and ns.AppDeskView.WhyText(why) or tostring(why))
	end
	return ok, why
end

-- Decline asks first: the dialog of the Applications page (the player can never apply again, APP-04).
function Float:AskDecline(id)
	if not ns.AppDeskView then return false end
	return ns.AppDeskView:AskDecline(id)
end

---------------------------------------------------------------------------------------------------------------------
-- The quick list
---------------------------------------------------------------------------------------------------------------------
local function newRow(list, i)
	local r = CreateFrame("Button", nil, list)
	r:SetHeight(Float.ROW_H)
	r:SetPoint("TOPLEFT", list, "TOPLEFT", Float.PAD, -(Float.TOP + (i - 1) * Float.ROW_H))
	r:SetPoint("TOPRIGHT", list, "TOPRIGHT", -Float.PAD, -(Float.TOP + (i - 1) * Float.ROW_H))
	r.name = Widgets.Text(r, "Body", "text-1", "LEFT")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -4)
	r.name:SetWidth(Float.LIST_W - 2 * Float.PAD - 72)
	r.name:SetWordWrap(false)
	r.line = Widgets.Text(r, "Small", "text-2", "LEFT")
	r.line:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.line:SetWidth(Float.LIST_W - 2 * Float.PAD - 72)
	r.line:SetWordWrap(false)
	r.decline = Widgets.IconButton(r, { icon = Assets.ActionIcon("APPDESK_DECLINE"), dense = true,
		tooltip = { L["APPDESK_DECLINE"], { text = L["APPDESK_DECLINE_TIP"], token = "text-2" } },
		onClick = function() Float:AskDecline(r.id) end })
	r.decline:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.invite = Widgets.IconButton(r, { icon = Assets.ActionIcon("APPDESK_INVITE"), dense = true,
		tooltip = { L["APPDESK_INVITE"], { text = L["APPDESK_INVITE_TIP"], token = "text-2" } },
		onClick = function() Float:Invite(r.id) end })
	r.invite:SetPoint("RIGHT", r.decline, "LEFT", -4, 0)
	r:SetScript("OnClick", function() if Float.listMode == "guildless" then Float:OpenAll() end end)
	r:Hide()
	return r
end

function Float:CreateList()
	if self.list then return self.list end
	local list = CreateFrame("Frame", Float.LIST_NAME, UIParent)
	list:SetSize(Float.LIST_W, 120)
	list:SetFrameStrata("DIALOG")
	list:EnableMouse(true)
	list:Hide()
	list.parts = Theme.Panel(list, { radius = "large", fill = "surface-2", shadow = true })
	list.title = Widgets.Text(list, "title-medium", "text-1", "LEFT")
	list.title:SetPoint("TOPLEFT", list, "TOPLEFT", Float.PAD, -Float.PAD)
	list.close = Widgets.IconButton(list, { icon = "cross", dense = true, tooltip = L["WINDOW_CLOSE"],
		onClick = function() Float:CloseList() end })
	list.close:SetPoint("TOPRIGHT", list, "TOPRIGHT", -4, -4)
	list.rows = {}
	for i = 1, Model().QUICK_MAX do list.rows[i] = newRow(list, i) end
	list.empty = Widgets.Text(list, "Body", "text-2", "LEFT")
	list.empty:SetWordWrap(true)
	list.more = Widgets.Text(list, "Small", "text-3", "LEFT")
	list.all = Widgets.Button(list, { text = L["FLOAT_OPEN_ALL"], style = "tonal", dense = true, width = 190,
		onClick = function() Float:OpenAll() end })
	list.accord = Widgets.Button(list, { text = L["FLOAT_OPEN_ACCORD"], style = "text", dense = true, width = 120,
		onClick = function() Float:OpenAccord() end })
	if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = Float.LIST_NAME end   -- Escape closes it
	Theme.ScalePopup(list)
	self.list = list
	return list
end

-- The rows of the list now, from the model.
function Float:ListView()
	local mode = self:Mode()
	if mode == "officer" then return mode, Model().Quick() end
	return mode, Model().Answers()
end

function Float:RefreshList()
	local list = self.list
	if not list then return end
	local mode, view = self:ListView()
	self.listMode, self.view = mode, view
	local officer = mode == "officer"
	list.title:SetText(L[officer and "FLOAT_LIST_APPS" or "FLOAT_LIST_ANSWERS"])
	for i, r in ipairs(list.rows) do
		local row = view.rows[i]
		r.id = row and row.id or nil
		if row then
			if officer then
				r.name:SetText(row.who)
				Theme.Text(r.name, "text-1")
				r.line:SetText(row.line)
				r.invite:SetEnabled(row.canInvite)
			else
				r.name:SetText(row.unseen and (row.guild .. "  ·  " .. L["APP_NEW"]) or row.guild)
				Theme.Text(r.name, row.unseen and "accent-text" or "text-1")
				r.line:SetText(row.status)
			end
			r.invite:SetShown(officer)
			r.decline:SetShown(officer)
			r:Show()
		else
			r:Hide()
		end
	end
	local y = Float.TOP + #view.rows * Float.ROW_H
	list.empty:ClearAllPoints()
	list.empty:SetShown(#view.rows == 0)
	if #view.rows == 0 then
		list.empty:SetPoint("TOPLEFT", list, "TOPLEFT", Float.PAD, -Float.TOP)
		list.empty:SetPoint("RIGHT", list, "RIGHT", -Float.PAD, 0)
		list.empty:SetText(L[officer and "FLOAT_LIST_EMPTY_APPS" or "FLOAT_LIST_EMPTY_ANSWERS"])
		y = Float.TOP + 28
	end
	list.more:ClearAllPoints()
	list.more:SetShown(view.more > 0)
	if view.more > 0 then
		list.more:SetPoint("TOPLEFT", list, "TOPLEFT", Float.PAD, -(y + 2))
		list.more:SetText(L["FLOAT_MORE"]:format(view.more))
		y = y + 18
	end
	list.all:SetLabel(L[officer and "FLOAT_OPEN_ALL" or "FLOAT_OPEN_MINE"])
	list.all:ClearAllPoints()
	list.all:SetPoint("TOPLEFT", list, "TOPLEFT", Float.PAD, -(y + 8))
	list.accord:ClearAllPoints()
	list.accord:SetPoint("LEFT", list.all, "RIGHT", 8, 0)
	list:SetHeight(y + 8 + (Widgets.HEIGHT and Widgets.HEIGHT.dense or 32) + Float.PAD)
end

-- Below the icon in the upper half of the screen, above it in the lower half.
function Float:PlaceList()
	local f, list = self.frame, self.list
	if not (f and list) then return end
	local _, cy = f:GetCenter()
	local upper = (cy or 0) * (f:GetScale() or 1) > (UIParent:GetHeight() or 0) / 2   -- GetCenter is in f's units
	list:ClearAllPoints()
	if upper then list:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -8) else list:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 8) end
end

function Float:ShowList()
	if not self:IsShown() then return false end
	local list = self:CreateList()
	self:RefreshList()
	self:PlaceList()
	list:Show()
	return true
end

function Float:CloseList()
	if self.list then self.list:Hide() end
end

function Float:ToggleList()
	if self.list and self.list:IsShown() then self:CloseList() return false end
	return self:ShowList()
end

---------------------------------------------------------------------------------------------------------------------
-- Combat: hidden while the player fights, back after
---------------------------------------------------------------------------------------------------------------------
function Float:OnCombat(fighting)
	self.combat = fighting and true or false
	return self:Refresh()
end

function Float:DebugLines()
	local mode = self:Mode()
	local _, why = self:ShouldShow()
	return { ("FloatIcon: mode %s, count %d, %s"):format(tostring(mode), self:Count(),
		self:IsShown() and "shown" or ("hidden (" .. tostring(why) .. ")")) }
end

if ns.addon then
	ns.addon.FloatIcon = Float
	ns.EmbedEvents(Float)
	local function on(event, fn) pcall(Float.RegisterEvent, Float, event, fn) end
	on("PLAYER_REGEN_DISABLED", function() Float:OnCombat(true) end)
	on("PLAYER_REGEN_ENABLED", function() Float:OnCombat(false) end)
	Theme.WhenScaled(function() Float:ApplyPosition() end)
	if ns.Bus then
		local function refresh() Float:Refresh() end
		for _, event in ipairs({ "APPINBOX_CHANGED", "APPINBOX_DECIDED", "APPLICATION_CHANGED", "GUILD_CHANGED", "ROLE_CHANGED",
			"FEATURE_CHANGED", "DEMO_CHANGED", "GLOGO_CHANGED", "NOTICES_CHANGED" }) do
			ns.Bus:On(event, refresh)
		end
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == "gapp" or set == "gblock" or set == "gprofile" or set == "glogo" then Float:Refresh() end
		end)
		ns.Bus:On("SETTINGS_CHANGED", function(key)
			if key == "floatIcon" or key == "floatPending" or key == "logos" then Float:Refresh() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			ns.addon:AddDebugSection("FloatIcon", function() return Float:DebugLines() end)
			Float:Refresh()
		end)
	end
end
