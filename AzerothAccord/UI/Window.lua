-- Window: the standalone Accord window (SPEC-04 §3, docs/specs/ui-style.md §3, ADR 0003 point 3). Lua 5.1.
-- The same panel as the guild tab, in a window of the addon's own (no Blizzard window template): a Theme panel of radius
-- 12 with its shadow, the 52-point title bar of the kit (logo, "AZEROTH ACCORD", the sync state under it, Search all,
-- Pop in while the guild window can take the panel back, close) and the panel under it. Opened by /accord, the AddOn Compartment,
-- the key binding or "Pop out"; movable by its title bar, resizable from the grip in the corner (1600 x 720 at first and
-- 796 x 460 at least with the pages in the menu at the side, 1380 and 720 wide with the tabs: issue #755), always entirely on the screen and never larger than it (fix 2026-11-29; /accord resetwindow).
-- It remembers its position and size per character (AzerothAccordCharDB.ui), closes with Esc and
-- is the fallback when the guild window cannot host the tab (GT-05). Every colour is a theme token: Theme.Apply repaints it.
local ADDON_NAME, ns = ...
ns = ns or {}
local Window = {}
ns.Window, ns.modules = Window, ns.modules or {}
ns.modules.Window = Window

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, tonumber, min, max, ipairs, pcall = type, tonumber, math.min, math.max, ipairs, pcall

Window.NAME = "AzerothAccordWindow"
-- 1380 × 720 since 2026-11-27 (920 × 600 was too narrow for the Roster in game); never wider than the screen
Window.WIDTH, Window.HEIGHT = 1380, 720   -- 1380 since 2026-11-27 (owner: 100 more)
-- what the menu of pages at the side takes (issue #755, Q302): open, by default; as icons, at the least width. So a page has
-- the room that it has with the tabs at the top
Window.MENU_WIDTH, Window.MENU_MIN_WIDTH = 220, 76
Window.SIZE_VERSION = 3       -- a size saved before the new default (no `v`) is not reused once
Window.MIN_WIDTH, Window.MIN_HEIGHT = 720, 460
Window.MAX_WIDTH, Window.MAX_HEIGHT = 1600, 1000
Window.TITLE_BAR = 52
Window.FIND_LABEL_WIDTH = 920   -- a narrower title bar shows the global search as its icon alone

local function config() return ns.Config end

-- The sizes of the interface the player can choose, in percent (Settings -> Appearance; usability pass, 2026-11-30):
-- the whole Accord window is drawn that much larger or smaller, text and icons with it, and so are the dialogs, menus,
-- tooltips, notices and floating icons (Theme.ScalePopup, #457). The panel inside the guild window keeps the guild
-- window's scale.
Window.SCALES = { 80, 90, 100, 110, 120, 130 }

function Window.Scale() return Theme.UIScale() end

-- Where the window is (fix of 2026-11-29: in game it "stuck" to the screen edges). Every place is the window's centre,
-- as offsets from the centre of UIParent in UIParent's units ({ point = "CENTER", relPoint = "CENTER", x, y, v }), and
-- the window is always entirely on the screen and never larger than it. A place saved before POS_VERSION (the anchor the
-- client chose while moving, at the UI scale of that day) is converted once.
Window.POS_VERSION = 1
Window.DEFAULT_ROOM_W, Window.DEFAULT_ROOM_H = 40, 80   -- the default size leaves this much of the screen around it

-- The screen in UIParent's units (it changes with the UI scale and the resolution), or nil while the client has none.
function Window.Screen()
	local ui = UIParent
	local sw, sh = ui and ui:GetWidth(), ui and ui:GetHeight()
	if type(sw) == "number" and type(sh) == "number" and sw > 0 and sh > 0 then return sw, sh end
	return nil
end

local function atSide() return ns.Shell ~= nil and ns.Shell.MenuAtSide() end

-- The least and the default width, for where the pages are now.
function Window.MinWidth() return Window.MIN_WIDTH + (atSide() and Window.MENU_MIN_WIDTH or 0) end
function Window.DefaultWidth() return Window.WIDTH + (atSide() and Window.MENU_WIDTH or 0) end

-- A saved size inside the bounds (a size saved before M6.12 may be below today's minimum).
function Window.ClampSize(w, h)
	w = min(Window.MAX_WIDTH, max(Window.MinWidth(), tonumber(w) or Window.DefaultWidth()))
	h = min(Window.MAX_HEIGHT, max(Window.MIN_HEIGHT, tonumber(h) or Window.HEIGHT))
	return w, h
end

-- A size that fits the screen: inside the bounds and never larger than the screen (the screen wins over the minimum).
function Window.FitSize(w, h, sw, sh)
	w, h = Window.ClampSize(w, h)
	if sw then w = min(w, sw) end
	if sh then h = min(h, sh) end
	return w, h
end

-- The default size, with some of the screen left around it.
function Window.DefaultSize(sw, sh)
	local w, h = Window.DefaultWidth(), Window.HEIGHT
	if sw then w = max(Window.MinWidth(), min(w, sw - Window.DEFAULT_ROOM_W)) end
	if sh then h = max(Window.MIN_HEIGHT, min(h, sh - Window.DEFAULT_ROOM_H)) end
	return Window.FitSize(w, h, sw, sh)
end

-- The centre (offsets from the screen's centre) nearest to (x, y) that keeps a w x h window entirely on the screen.
function Window.ClampCenter(x, y, w, h, sw, sh)
	x, y = tonumber(x) or 0, tonumber(y) or 0
	if sw then
		local room = max(0, (sw - w) / 2)
		x = max(-room, min(room, x))
	end
	if sh then
		local room = max(0, (sh - h) / 2)
		y = max(-room, min(room, y))
	end
	return x, y
end

local function along(point, w, h)   -- a point of a w x h rectangle, from its centre
	point = type(point) == "string" and point or "CENTER"
	local x = point:find("LEFT") and -w / 2 or point:find("RIGHT") and w / 2 or 0
	local y = point:find("BOTTOM") and -h / 2 or point:find("TOP") and h / 2 or 0
	return x, y
end

-- The centre of a w x h window anchored by `point` to `relPoint` of the screen at (x, y), from the screen's centre.
function Window.CenterOf(point, relPoint, x, y, w, h, sw, sh)
	local rx, ry = along(relPoint or point, sw, sh)
	local px, py = along(point, w, h)
	return rx + (tonumber(x) or 0) - px, ry + (tonumber(y) or 0) - py
end

-- The window's units are UIParent's unless it has a scale of its own.
local function ratio(f)
	local fs = f.GetEffectiveScale and f:GetEffectiveScale()
	local us = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
	if type(fs) == "number" and type(us) == "number" and fs > 0 and us > 0 then return fs / us end
	return 1
end

local function sizeOf(f)
	local k = ratio(f)
	return (f:GetWidth() or 0) * k, (f:GetHeight() or 0) * k
end

-- Where the window's centre is now, from the screen's centre, in UIParent's units; nil when the client cannot tell.
local function centerNow(f, sw, sh)
	local w, h = sizeOf(f)
	local point, rel, relPoint, x, y = f:GetPoint(1)
	if f:GetNumPoints() == 1 and type(point) == "string" and (rel == nil or rel == UIParent) and type(x) == "number"
		and type(y) == "number" then
		local k = ratio(f)
		return Window.CenterOf(point, relPoint, x * k, y * k, w, h, sw, sh)
	end
	local cx, cy = f:GetCenter()
	if type(cx) ~= "number" or type(cy) ~= "number" then return nil end
	local k = ratio(f)
	return cx * k - sw / 2, cy * k - sh / 2
end

local function setCenter(f, x, y)
	local k = ratio(f)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", x / k, y / k)
end

local function storePos(x, y)
	if config() then
		config():Set("char.ui.windowPos", { point = "CENTER", relPoint = "CENTER", x = x, y = y, v = Window.POS_VERSION })
	end
end

local function storeSize(w, h)
	if config() then config():Set("char.ui.windowSize", { w = w, h = h, v = Window.SIZE_VERSION }) end
end

-- Inside the screen again: the size that fits, the nearest centre that keeps it all visible, anchored by its centre.
local function fit(f)
	local sw, sh = Window.Screen()
	if not sw then return end
	local w, h = sizeOf(f)
	local fw, fh = Window.FitSize(w, h, sw, sh)
	local x, y = centerNow(f, sw, sh)
	if fw ~= w or fh ~= h then
		local k = ratio(f)
		f:SetSize(fw / k, fh / k)
	end
	x, y = Window.ClampCenter(x or 0, y or 0, fw, fh, sw, sh)
	setCenter(f, x, y)
	return x, y, fw, fh
end

local function savePosition(f)
	local x, y = fit(f)
	if x then storePos(x, y) end
end

local function saveSize(f)
	local w, h = sizeOf(f)
	if w > 0 and h > 0 then storeSize(w, h) end
end

-- The size the player gave the window, or nil.
local function savedSize()
	local size = config() and config():Get("char.ui.windowSize")
	if size and size.v ~= Window.SIZE_VERSION then return nil end   -- saved with the old, smaller default
	return size
end

local function setBounds(f)
	if f.SetResizeBounds then f:SetResizeBounds(Window.MinWidth(), Window.MIN_HEIGHT, Window.MAX_WIDTH, Window.MAX_HEIGHT) end
end

local function place(f)
	if f.SetScale then f:SetScale(Window.Scale()) end
	ns.Theme.RefreshOutlines()   -- built at scale 1: measure again (#436)
	local pos = config() and config():Get("char.ui.windowPos")
	local size = savedSize()
	local sw, sh = Window.Screen()
	local w, h
	if size then w, h = Window.FitSize(size.w, size.h, sw, sh) else w, h = Window.DefaultSize(sw, sh) end
	local k = ratio(f)
	f:SetSize(w / k, h / k)
	local x, y = 0, 0
	if pos and pos.v == Window.POS_VERSION and pos.point == "CENTER" then
		x, y = pos.x, pos.y
	elseif pos and sw then   -- saved before POS_VERSION: the same spot, from the centre (migrated once, below)
		x, y = Window.CenterOf(pos.point, pos.relPoint, pos.x, pos.y, w, h, sw, sh)
	end
	x, y = Window.ClampCenter(x, y, w, h, sw, sh)
	setCenter(f, x, y)
	if pos and sw and (pos.v ~= Window.POS_VERSION or pos.point ~= "CENTER" or pos.x ~= x or pos.y ~= y) then storePos(x, y) end
	if size and (size.w ~= w or size.h ~= h) then storeSize(w, h) end
end

-- Moving (fix of 2026-11-29). Not the client's StartMoving: that keeps the spot where the pointer grabbed the window, so
-- a window pushed against an edge stayed there until the pointer came all the way back ("it sticks"), and with a window
-- almost as large as the screen every drag reached an edge. Here the window moves by what the pointer moves, held
-- inside the screen: pushed against an edge it stops, and it follows the pointer back at once. Nothing jumps on release.
local function cursor()
	if type(GetCursorPosition) ~= "function" then return nil end
	local x, y = GetCursorPosition()
	local s = UIParent and UIParent:GetEffectiveScale() or 1
	if type(x) ~= "number" or type(y) ~= "number" or not s or s <= 0 then return nil end
	return x / s, y / s
end

local function follow(f)
	local d = f.drag
	local cx, cy = cursor()
	local sw, sh = Window.Screen()
	if not (d and cx and sw) then return end
	local w, h = sizeOf(f)
	local x, y = Window.ClampCenter(d.x + (cx - d.cx), d.y + (cy - d.cy), w, h, sw, sh)
	d.x, d.y, d.cx, d.cy = x, y, cx, cy
	setCenter(f, x, y)
end

function Window.BeginMove(f)
	if f.drag then return end
	local sw, sh = Window.Screen()
	local cx, cy = cursor()
	local x, y = fit(f)
	if not (sw and cx and x) then return end
	f.drag = { x = x, y = y, cx = cx, cy = cy }
	f.mover:SetScript("OnUpdate", function() follow(f) end)
end

function Window.EndMove(f)
	if not f.drag then return end
	follow(f)
	f.drag = nil
	f.mover:SetScript("OnUpdate", nil)
	savePosition(f)
	Window:NotifyMoved()
end

-- Who stands beside the window (the member card, the quest holders: UI/MemberCard.lua) hears when it moved or resized.
Window.movedListeners = Window.movedListeners or {}
function Window.WhenMoved(fn) Window.movedListeners[#Window.movedListeners + 1] = fn end
function Window:NotifyMoved()
	for _, fn in ipairs(self.movedListeners) do
		local ok, err = pcall(fn)
		if not ok then
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
		end
	end
end

local function buildTitleBar(f)
	local bar = Widgets.TitleBar(f, { title = L["WINDOW_TITLE"], subtitle = "", closeLabel = L["WINDOW_CLOSE"],
		onClose = function() Window:Close() end })
	bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	-- the window moves by its title bar (and by any free spot of the panel)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() Window.BeginMove(f) end)
	bar:SetScript("OnDragStop", function() Window.EndMove(f) end)
	-- Send feedback (the bug icon), left of the close button
	bar.feedback = ns.Feedback.Button(bar)
	bar.feedback:SetPoint("RIGHT", bar.close, "LEFT", -4, 0)
	-- the language menu (the globe), left of the bug (M23.6b)
	bar.language = ns.Feedback.LanguageButton(bar)
	bar.language:SetPoint("RIGHT", bar.feedback, "LEFT", -4, 0)
	-- search the whole addon (#486), left of the globe: the label while there is room, else the magnifier alone
	bar.find = ns.GlobalSearchView.Button(bar)
	bar.find:SetPoint("RIGHT", bar.language, "LEFT", -8, 0)
	bar:HookScript("OnSizeChanged", function(self)
		local width = self:GetWidth() or 0
		if width > 0 then self.find:SetIconOnly(width < Window.FIND_LABEL_WIDTH) end
	end)
	-- Guild window, left of the search button, for a character in a guild (Window:UpdatePopIn)
	bar.popIn = Widgets.Button(bar, { icon = ns.Assets.ActionIcon("POP_IN"), text = L["POP_IN"], style = "text", dense = true, onClick = function() ns.Shell:PopIn() end })
	bar.popIn:SetPoint("RIGHT", bar.find, "LEFT", -4, 0)
	bar.popIn:Hide()
	if Widgets.Tooltip then Widgets.Tooltip.Attach(bar.popIn, { L["POP_IN"], L["POP_IN_TIP"] }, "BOTTOM") end
	f.titleBar = bar
end

-- The resize grip in the bottom-right corner: the kit's "dashed" icon tinted text-3, the accent under the mouse.
local function buildGrip(f)
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(24, 24)   -- the area that answers the pointer; the mark in its corner stays 14
	grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	grip:SetFrameLevel((f:GetFrameLevel() or 1) + 30)   -- over the views in the body
	grip.icon = grip:CreateTexture(nil, "OVERLAY")
	grip.icon:SetTexture(ns.Assets.textures.icons.path)
	grip.icon:SetTexCoord(ns.Assets.IconCoords("dashed"))
	grip.icon:SetSize(14, 14)
	grip.icon:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -2, 2)
	Theme.Tint(grip.icon, "text-3", 0.6)
	grip:SetScript("OnEnter", function(self) Theme.Tint(self.icon, "accent-text") end)
	grip:SetScript("OnLeave", function(self) Theme.Tint(self.icon, "text-3", 0.6) end)
	if Widgets.Tooltip then Widgets.Tooltip.Attach(grip, L["WINDOW_RESIZE"], "TOP") end
	-- the corner can go as far as the screen's edges: the top left corner stays where it is
	grip:SetScript("OnMouseDown", function()
		if f.drag then Window.EndMove(f) end
		local sw = Window.Screen()
		local left, top = f:GetLeft(), f:GetTop()
		if sw and f.SetResizeBounds and type(left) == "number" and type(top) == "number" then
			local k = ratio(f)
			f:SetResizeBounds(Window.MinWidth(), Window.MIN_HEIGHT, max(Window.MinWidth(), min(Window.MAX_WIDTH, sw / k - left)),
				max(Window.MIN_HEIGHT, min(Window.MAX_HEIGHT, top)))
		end
		f.sizing = true
		f:StartSizing("BOTTOMRIGHT")
	end)
	grip:SetScript("OnMouseUp", function()
		if not f.sizing then return end
		f.sizing = nil
		f:StopMovingOrSizing()
		savePosition(f)   -- fits it into the screen first
		saveSize(f)
		Window:NotifyMoved()
	end)
	f.grip = grip
end

local function build()
	local f = CreateFrame("Frame", Window.NAME, UIParent)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	-- the client must not keep a place of its own for the window (layout-local.txt): the addon saves it (fix 2026-11-29)
	if f.SetDontSavePosition then f:SetDontSavePosition(true) end
	if f.SetUserPlaced then f:SetUserPlaced(false) end
	f:SetResizable(true)
	setBounds(f)
	f:EnableMouse(true)   -- clicks on the window do not fall through to the world
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) Window.BeginMove(self) end)
	f:SetScript("OnDragStop", function(self) Window.EndMove(self) end)
	f.mover = CreateFrame("Frame", nil, f)   -- its OnUpdate moves the window while a drag lasts
	f.parts = Theme.Panel(f, { radius = 12, fill = "bg", border = "border", shadow = true, highlight = true })
	buildTitleBar(f)

	-- the area under the title bar where the panel goes
	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Window.TITLE_BAR)
	f.body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	buildGrip(f)

	Window.host = {
		frame = f.body, mode = "window", name = "window",
		onLeave = function() Window:Close() end,                       -- the guild tab took the panel
		onStatus = function(text) f.titleBar.subtitle:SetText(text) end, -- the sync state under the title
	}
	f:SetScript("OnShow", function() fit(f) ns.Shell:Attach(Window.host) Window:UpdatePopIn() end)
	f:SetScript("OnHide", function()
		-- hidden while it moves or resizes (Esc, a combat close): it stops there
		if f.drag then Window.EndMove(f) end
		if f.sizing then f.sizing = nil f:StopMovingOrSizing() savePosition(f) saveSize(f) end
		ns.Shell:Detach(Window.host)
	end)
	-- a new UI scale or resolution changes the screen: back inside it
	f:RegisterEvent("UI_SCALE_CHANGED")
	f:RegisterEvent("DISPLAY_SIZE_CHANGED")
	f:SetScript("OnEvent", function() if f:IsShown() then fit(f) Window:NotifyMoved() end end)
	Widgets.CloseOnEscape(Window.NAME)
	f:Hide()
	place(f)
	return f
end

function Window:Frame()
	if not self.frame then self.frame = build() end
	return self.frame
end

function Window:Open()
	local f = self:Frame()
	if not f:IsShown() then f:Show() end
	if f.Raise then f:Raise() end
	return f
end

function Window:Close()
	if self.frame and self.frame:IsShown() then self.frame:Hide() end
end

function Window:Toggle()
	if self.frame and self.frame:IsShown() then self:Close() return false end
	self:Open()
	return true
end

function Window:IsShown() return self.frame ~= nil and self.frame:IsShown() end

-- The "Guild window" button shows for every character in a guild (Shell:CanPopIn).
function Window:UpdatePopIn()
	local f = self.frame
	if not f then return end
	f.titleBar.popIn:SetShown(ns.Shell ~= nil and ns.Shell:CanPopIn())
end

-- A new size of the interface: the window grows or shrinks with its content, stays on the screen and keeps that size.
function Window:ApplyScale()
	local f = self.frame
	if not (f and f.SetScale) then return end
	local sw, sh = Window.Screen()
	local x, y = centerNow(f, sw or 0, sh or 0)
	f:SetScale(Window.Scale())
	ns.Theme.RefreshOutlines()   -- the flat outlines are whole pixels of the new scale (#436)
	if x then setCenter(f, x, y) end
	if fit(f) then
		savePosition(f)
		saveSize(f)
	end
	self:NotifyMoved()
end

-- The player moved the pages to the side or to the top (Settings, issue #755): the least width changes, and so does the default
-- one, which a window never resized takes at once around its centre. A size the player chose stays, unless it is too narrow now.
function Window:ApplyPageMenu()
	local f = self.frame
	if not f then return end
	setBounds(f)
	local size = savedSize()
	if not size then
		local sw, sh = Window.Screen()
		local x, y = centerNow(f, sw or 0, sh or 0)
		local w, h = Window.DefaultSize(sw, sh)
		local k = ratio(f)
		f:SetSize(w / k, h / k)
		if x then setCenter(f, x, y) end
	end
	local _, _, w, h = fit(f)
	if size and w and (size.w ~= w or size.h ~= h) then storeSize(w, h) end
	self:NotifyMoved()
end

-- Back to the default size in the middle of the screen (and forget the saved place): /accord resetwindow.
function Window:ResetPosition()
	if config() then
		config():Set("char.ui.windowPos", nil)
		config():Set("char.ui.windowSize", nil)
	end
	if self.frame then
		if self.frame.drag then
			self.frame.drag = nil
			self.frame.mover:SetScript("OnUpdate", nil)
		end
		place(self.frame)
		self:NotifyMoved()
	end
end

-- Opens it where the guild window was, top left corner at (left, top) in UIParent's units, inside the screen; this
-- place is not saved (the player did not choose it). UI/GuildTab.lua.
function Window:PlaceTopLeft(left, top)
	local f = self:Frame()
	local sw, sh = Window.Screen()
	if not sw or type(left) ~= "number" or type(top) ~= "number" then return end
	local w, h = sizeOf(f)
	local x, y = Window.CenterOf("TOPLEFT", "BOTTOMLEFT", left, top, w, h, sw, sh)
	x, y = Window.ClampCenter(x, y, w, h, sw, sh)
	setCenter(f, x, y)
end

if ns.addon then
	ns.addon.Window = Window
	if ns.Bus then
		ns.Bus:On("SETTINGS_CHANGED", function(key)
			if key == "windowScale" then Window:ApplyScale() elseif key == "pageMenu" then Window:ApplyPageMenu() end
		end)
	end
end
