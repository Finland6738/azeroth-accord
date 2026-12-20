-- MarketView: the "Market" view of the guild economy (M13.2; SPEC-17 §2.2). Lua 5.1.
-- The view has modes: rows of the menu of pages under "Market" (View.Sections, issue #755) or, with the pages at the top,
-- chosen in the "Show" menu of its toolbar when there are several (Widgets.ModeMenu, M13.7); a mode
-- is { label, icon, order, available() -> bool, build(frame), refresh(frame) }. The steps of M13 add theirs with View.AddMode:
-- Wishlist, Demand and Board (Orders, M13.2, is a page of the Professions destination since M13.7). Only with the switch
-- "econ" (Core/Features.lua): off, there is no tab.
--   View.AddMode(id, def), View:SetMode(id), View:Open(mode), View:SetSearch(text), View:Changed()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.MarketView, ns.modules = View, ns.modules or {}
ns.modules.MarketView = View

local L, Widgets = ns.L, ns.Widgets
local type, ipairs, pairs = type, ipairs, pairs

View.TOOLBAR_HEIGHT = 40
View.REFRESH_DELAY = 0.4

View.modes = {}          -- id -> { id, label, order, available, build, refresh, frame }
View.mode = "wishlist"
View.search = ""

local function on() return ns.Features ~= nil and ns.Features.On("econ") end

function View.AddMode(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	def.id = id
	def.order = def.order or 100
	View.modes[id] = def
	if View.frame then View:Redraw() end
	return true
end

-- The modes that are available now, in order.
function View:ModeList()
	local list = {}
	for _, m in pairs(self.modes) do
		if m.available == nil or m.available() then list[#list + 1] = m end
	end
	table.sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.id < b.id end)
	return list
end

function View:SetMode(id)
	local m = self.modes[id]
	if not m or (m.available and not m.available()) then return false end
	self.mode = id
	if self.frame then self:Redraw() end
	return true
end

-- The Market view on mode `mode` (the one shown last when nil). False while the switch is off.
function View:Open(mode)
	if not on() then return false end
	if mode and not self:SetMode(mode) then return false end
	return ns.Shell ~= nil and ns.Shell:OpenView("market") and true or false
end

function View:Build(f)
	self.frame = f
	f.bar = Widgets.ModeMenu(f, function(id) View:SetMode(id) end, { label = L["NAV_SHOW"] })
	f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.body = CreateFrame("Frame", nil, f)
	f:SetScript("OnShow", function() View:Redraw() end)
	self:Redraw()
end

-- The modes as rows of a menu, and the open one.
function View:Sections()
	local items = {}
	for i, m in ipairs(self:ModeList()) do items[i] = { id = m.id, text = m.label, icon = m.icon } end
	return items, self.mode
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local list = self:ModeList()
	local current = self.modes[self.mode]
	if not current or (current.available and not current.available()) then
		current = list[1]
		self.mode = current and current.id or "wishlist"
	end
	local bar = #list > 1 and not ns.Shell.MenuAtSide()
	if bar then f.bar:SetItems(self:Sections()) end
	f.bar:SetShown(bar)
	f.body:ClearAllPoints()
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, bar and -View.TOOLBAR_HEIGHT or 0)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	for id, m in pairs(self.modes) do
		if m.frame and id ~= self.mode then m.frame:Hide() end
	end
	if current then
		if not current.frame then
			current.frame = CreateFrame("Frame", nil, f.body)
			current.frame:SetAllPoints(f.body)
			current.build(current.frame)
		end
		current.frame:Show()
		if current.refresh then current.refresh(current.frame) end
	end
	ns.Shell:SectionsChanged("market")
	self.drawn = (self.drawn or 0) + 1
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:Redraw()
end

-- The data changed: one redraw after the burst, only while the view is visible.
function View:Changed()
	if self.refreshTimer or not (self.frame and self.frame:IsVisible()) then return end
	self.refreshTimer = true
	local scheduled = ns.Compat and ns.Compat.After(View.REFRESH_DELAY, function()
		View.refreshTimer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.refreshTimer = nil self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("market", { label = L["VIEW_MARKET"], order = 42, search = true, visible = on,
		build = function(f) View:Build(f) end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.MarketView = View
	ns.EmbedEvents(View)
	-- the names of the items asked for (the wishlist and the demand) arrive later
	pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", function() if on() then View:Changed() end end)
	if ns.Bus then
		ns.Bus:On("ROSTER_UPDATED", function() View:Changed() end)
		ns.Bus:On("RECIPE_NAMES_UPDATED", function() View:Changed() end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search = ""
			if View.frame then View:Redraw() end
		end)
	end
end
