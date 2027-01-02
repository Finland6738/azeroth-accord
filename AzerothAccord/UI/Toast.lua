-- Toast: the on-screen boxes of the notices (SPEC-13 §3.4, M9.3; docs/specs/ui-style.md §9.12). Lua 5.1.
-- Boxes of the addon in a stack at the bottom left of the screen, above the chat: a dark surface with an orange 2 point
-- ring and a glow that pulses when the box arrives (still with "Animations: off"), the icon of the module in an orange
-- circle, the module's name, the text, a close button, View and the button of a kind with an action, and, for a module
-- that offers it (Notify:CanMute), the button that switches the kind off. At most VISIBLE are
-- on screen, the newest farthest from the anchor; at most QUEUE wait; the ones beyond are summed up in one "N more
-- notices" box, which opens the Notices page. Each stays as long as the player chose (4, 6 or 10 s, or until closed; SECONDS by
-- default) and its time stops while the mouse is on it. A click
-- opens its view (and marks it read), a right click or the cross closes it.
-- A kind with a `box` (Data/Notify.lua; the shared blacklist, SPEC-31 §7) gets a wider box with up to ROWS notes under the text, each with
-- its author and day, and a line at the foot. What it says is asked when it is drawn; it stays until it is closed, and while there is no
-- room it waits before the others and is never summed up.
-- Dragging a box moves the stack; the place is saved per account (account.settings.toastPos) and the stack grows towards
-- the middle of the screen. The game's own alert frames and warning systems are never used (no taint). The frames are
-- unprotected and are made when the first notice comes out. The boxes follow the interface size (#457); the stack's
-- anchor stays in the screen's units, so a saved place means the same spot at any size.
--   Toast:Push(entry)      shows an entry of Data/Notify.lua, or queues it
--   Toast:Open([box])      opens what a box is about (without one, the oldest on screen)
--   Toast:Act([box])       runs the button of the box (a kind with an action) and closes it
--   Toast:Muted(entry, key) the kind of `entry` was switched off: its box and those waiting go, and a short box says
--                          the text of `key`
--   Toast:Close([box, acted]) closes the box and shows what waits (without `acted`, the kind's dismiss runs); while notices are held (SPEC-13 §4) the ones waiting
--                          stay until Toast:Resume()
--   Toast:Resume()         shows the waiting ones there is room for
--   Toast:Reset()          drops everything
--   Toast:ShowSample()     an example box, to see the place and to drag it (Settings)
--   Toast:Moved()          whether the player moved the stack
--   Toast:ResetPosition()  back to the bottom left
local ADDON_NAME, ns = ...
ns = ns or {}
local Toast = {}
ns.Toast, ns.modules = Toast, ns.modules or {}
ns.modules.Toast = Toast

local type, ipairs, pcall, remove, max, min = type, ipairs, pcall, table.remove, math.max, math.min

Toast.SECONDS = 6          -- the default; the player's choice is account.settings.toastSeconds (#491)
Toast.SAMPLE_SECONDS = 20
Toast.VISIBLE = 3
Toast.QUEUE = 3
Toast.WIDTH = 360
Toast.BOX_WIDTH = 420      -- of a kind with a `box` (GBL-22)
Toast.ROWS = 3             -- the notes such a box shows
Toast.MIN_HEIGHT = 72
Toast.PAD = 12
Toast.GAP = 12             -- between two boxes
Toast.BADGE = 40           -- the circle of the icon
Toast.LEFT = 32            -- the default place: from the left and the bottom edge of the screen...
Toast.BOTTOM = 300         -- ...above the chat of the default layout
Toast.CHAT_GAP = 40        -- over a taller chat: room for its tabs
Toast.PULSE_SECONDS = 2.4
Toast.GLOW = 0.45          -- the glow's opacity once the pulse is over

-- The icon of each module of the notices (names of the atlas, UI/Assets.lua).
Toast.ICONS = {
	addons = "extension", auctions = "gavel", bank = "account_balance", bingo = "grid_view", board = "storefront", builds = "account_tree",
	buildkit = "build", personal = "person", apps = "assignment",
	digest = "history", gear = "apparel", goals = "flag", groups = "group_eye", handbook = "menu_book", kudos = "volunteer_activism", legacy = "crown",
	events = "calendar_month", likes = "favorite", mentors = "school", news = "campaign", officer = "shield_person", orders = "handyman", polls = "ballot",
	gblacklist = "block", quiz = "quiz", rally = "location_on", rares = "visibility", santa = "redeem", trials = "hourglass_top", update = "download", words = "forum", prepull = "checklist",
}
Toast.FALLBACK_ICON = "notifications"

Toast.shown = {}           -- the boxes on screen, in order of arrival
Toast.boxes = {}           -- every box made
Toast.queue = {}
Toast.over = 0
Toast.current = nil        -- the entry of the oldest box on screen (or { more = n }, { sample = true })

local L, Widgets, Theme, Assets, Motion = ns.L, ns.Widgets, ns.Theme, ns.Assets, ns.Motion

---------------------------------------------------------------------------------------------------------------------
-- The place of the stack
---------------------------------------------------------------------------------------------------------------------
local PATH = "account.settings.toastPos"

local function saved()
	local pos = Toast.unsaved or (ns.Config and ns.Config.db and ns.Config:Get(PATH))
	if pos and ns.Config.IsPos(pos) then return pos end
	return nil
end

function Toast:Moved() return saved() ~= nil end

-- The height of the default place: BOTTOM, or higher when the chat in the bottom left corner is taller than that.
function Toast.DefaultBottom()
	local ok, top = pcall(function()
		local chat = _G.ChatFrame1
		if not (chat and chat:IsShown()) then return nil end
		local k = chat:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local half = UIParent:GetHeight() / 2
		if chat:GetLeft() * k >= Toast.LEFT + Toast.WIDTH * Theme.UIScale() or chat:GetBottom() * k >= half then return nil end
		return min(chat:GetTop() * k + Toast.CHAT_GAP, half)
	end)
	if ok and type(top) == "number" then return max(Toast.BOTTOM, top) end
	return Toast.BOTTOM
end

local function place()
	local a = Toast.anchor
	if not a then return end
	local pos = saved()
	a:ClearAllPoints()
	if pos then
		a:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
	else
		a:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", Toast.LEFT, Toast.DefaultBottom())
	end
end

-- A stack placed in the upper half of the screen grows downwards, so it stays on it.
function Toast:GrowsDown()
	local pos = saved()
	if not pos then return false end
	if pos.point:find("TOP", 1, true) then return true end
	if pos.point:find("BOTTOM", 1, true) then return false end
	return pos.y > 0
end

-- A stack that would leave the screen (large boxes, a low screen) is moved back by what sticks out; not saved.
-- `height` is the stack's, in the boxes' units.
local function keepOnScreen(a, height, down)
	place()
	local screen = UIParent:GetHeight()
	local tall = height * Theme.UIScale()
	local top, bottom = a:GetTop(), a:GetBottom()
	if not (screen and top and bottom and tall > 0) then return end
	local move
	if down then
		move = max(0, min(tall - top, screen - top))
	else
		move = -max(0, min(bottom + tall - screen, bottom))
	end
	if move == 0 then return end
	local point, rel, relPoint, x, y = a:GetPoint(1)
	a:ClearAllPoints()
	a:SetPoint(point, rel, relPoint, x, y + move)
end

local function sizeAnchor()
	local k = Theme.UIScale()
	Toast.anchor:SetSize(Toast.WIDTH * k, Toast.MIN_HEIGHT * k)
end

-- The stack hangs on an invisible frame of the size of one box: it is what moves.
local function anchor()
	if Toast.anchor then return Toast.anchor end
	local a = CreateFrame("Frame", nil, UIParent)
	a:SetMovable(true)
	a:SetClampedToScreen(true)
	Toast.anchor = a
	sizeAnchor()
	place()
	return a
end

local function mouseOver(box) return box.IsMouseOver ~= nil and box:IsMouseOver() and true or false end

-- Puts the boxes one after the other from the anchor. While the mouse is on one, the boxes already placed do not move
-- from under it; a new one goes after them.
local function layout()
	local a = Toast.anchor
	if not a then return end
	local still = Toast.dragging == true
	for _, box in ipairs(Toast.shown) do still = still or mouseOver(box) end
	local down = Toast:GrowsDown()
	local y = 0
	-- a wider box of a stack at the right edge grows to the left
	local left, screen = a:GetLeft(), UIParent:GetWidth()
	local right = left and screen and left + Toast.BOX_WIDTH * Theme.UIScale() > screen
	for _, box in ipairs(Toast.shown) do
		if still and box.offset then
			y = max(y, box.offset + box:GetHeight() + Toast.GAP)
		else
			box.offset = y
			box:ClearAllPoints()
			local side = (right and box.notes ~= nil and box:GetWidth() > Toast.WIDTH) and "RIGHT" or "LEFT"
			if down then
				box:SetPoint("TOP" .. side, a, "TOP" .. side, 0, -y)
			else
				box:SetPoint("BOTTOM" .. side, a, "BOTTOM" .. side, 0, y)
			end
			y = y + box:GetHeight() + Toast.GAP
		end
	end
	if not still and y > 0 then keepOnScreen(a, y - Toast.GAP, down) end
end

local function startDrag()
	Toast.dragging = true
	Toast.anchor:StartMoving()
end

local function stopDrag()
	if not Toast.dragging then return end
	Toast.dragging = false
	local a = Toast.anchor
	a:StopMovingOrSizing()
	local point, _, relPoint, x, y = a:GetPoint(1)
	if point then
		local pos = { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 }
		local ok = ns.Config and ns.Config:Set(PATH, pos)
		Toast.unsaved = not ok and pos or nil   -- read-only saved data: the place holds until the next /reload
	end
	for _, box in ipairs(Toast.shown) do box.offset = nil end
	place()
	layout()
	if ns.Bus then ns.Bus:Emit("SETTINGS_CHANGED", "toast") end
end

function Toast:ResetPosition()
	Toast.unsaved = nil
	local ok = ns.Config and ns.Config:Set(PATH, nil)
	for _, box in ipairs(Toast.shown) do box.offset = nil end
	place()
	layout()
	if ns.Bus then ns.Bus:Emit("SETTINGS_CHANGED", "toast") end
	return ok and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- One box
---------------------------------------------------------------------------------------------------------------------
local function stopPulse(box)
	if box.pulsing then
		box.pulsing = false
		box.pulse.Stop()
	end
	box.glow:SetAlpha(Toast.GLOW)
end

-- A box arrives: it fades in and its glow pulses for a while. With "Animations: off" it is simply there.
local function arrive(box)
	Motion.FadeIn(box, Motion.SLOW)
	stopPulse(box)
	if Motion.On() then
		box.pulse = box.pulse or Motion.Pulse(box.glow, 0.15, 1, 0.6)
		box.pulsing, box.age = true, 0
		box.pulse.Start()
	end
end

local function onUpdate(box, elapsed)
	if box.pulsing then
		box.age = box.age + elapsed
		if box.age >= Toast.PULSE_SECONDS then stopPulse(box) end
	end
	if Toast.dragging or mouseOver(box) then
		box.hovered = true
		return
	end
	if box.hovered then   -- the mouse left: the stack closes the gaps it kept
		box.hovered = false
		layout()
	end
	box.remaining = box.remaining - elapsed
	if box.remaining <= 0.001 then Toast:Close(box) end
end

local function build()
	local n = #Toast.boxes + 1
	local f = CreateFrame("Button", n == 1 and "AzerothAccordToast" or ("AzerothAccordToast" .. n), UIParent)
	f:SetFrameStrata("DIALOG")
	f:SetSize(Toast.WIDTH, Toast.MIN_HEIGHT)
	-- the glow behind everything; its opacity is the pulse's, so the theme only gives it the colour
	f.glow = Theme.Glow(f, "glow_s", "toast-accent", { alpha = Toast.GLOW })
	Theme.Ink(f.glow, "toast-accent")
	f.glow:SetDrawLayer("BACKGROUND", -8)
	f.glow:SetPoint("TOPLEFT", f, "TOPLEFT", -22, 22)
	f.glow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 22, -22)
	f.parts = Theme.Panel(f, { radius = "large", fill = "toast-surface", border = false, shadow = true })
	f.parts.ring = Theme.Slice(f, "rr_ring2_16", "toast-accent", "BORDER")
	f.parts.ring:SetAllPoints(f)
	f.over = Widgets.TrackState(f, Widgets.StateLayer(f, "toast-text", { shape = "large" }))

	local left = Toast.PAD + Toast.BADGE + Toast.PAD
	f.badge = f:CreateTexture(nil, "ARTWORK")
	f.badge:SetTexture(Assets.textures.circle.path)
	Theme.Tint(f.badge, "toast-accent")
	f.badge:SetSize(Toast.BADGE, Toast.BADGE)
	f.badge:SetPoint("TOPLEFT", f, "TOPLEFT", Toast.PAD, -Toast.PAD)
	f.icon = Widgets.Icon(f, nil, 24, "toast-on-accent", "OVERLAY")
	f.icon:SetPoint("CENTER", f.badge, "CENTER", 0, 0)

	f.title = Widgets.Text(f, "label-medium", "toast-accent", "LEFT")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", left, -Toast.PAD)
	f.title:SetWidth(Toast.WIDTH - left - 40)
	f.title:SetWordWrap(false)
	f.text = Widgets.Text(f, "body-large", "toast-text", "LEFT")
	f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.text:SetWidth(Toast.WIDTH - left - Toast.PAD)
	f.text:SetWordWrap(true)

	f.close = Widgets.IconButton(f, { icon = "cross", dense = true, ink = "toast-text", tooltip = L["WINDOW_CLOSE"],
		onClick = function() Toast:Close(f) end })
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
	f.mute = Widgets.IconButton(f, { icon = "notifications_off", dense = true, ink = "toast-text", tooltip = L["NOTICE_MUTE"],
		onClick = function() if f.item then ns.Notify:Mute(f.item) end end })
	f.mute:SetPoint("RIGHT", f.close, "LEFT", 0, 0)
	f.mute:Hide()

	-- the button of a notice that has an action (the rare sightings' Share), and View for what has a page
	f.action = Widgets.Button(f, { text = "", style = "notice", height = Widgets.HEIGHT.small,
		onClick = function() Toast:Act(f) end })
	f.action:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
	f.action:Hide()
	f.view = Widgets.Button(f, { text = L["NOTICE_TOAST_VIEW"], style = "noticeText", height = Widgets.HEIGHT.small,
		onClick = function() Toast:Open(f) Toast:Close(f) end })
	f.view:Hide()

	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:SetScript("OnClick", function(self, button)
		if button ~= "RightButton" then Toast:Open(self) end
		Toast:Close(self)
	end)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", startDrag)
	f:SetScript("OnDragStop", stopDrag)
	f:SetScript("OnUpdate", onUpdate)
	f:Hide()
	Theme.ScalePopup(f)
	Toast.boxes[n] = f
	return f
end

local function freeBox()
	for _, box in ipairs(Toast.boxes) do
		if not box.item then return box end
	end
	return build()
end

-- The icon of a box; without the atlas (or the name) the circle stays empty.
local function setIcon(box, name)
	local l, r, t, b = Assets.IconCoords(name)
	if not l then l, r, t, b = Assets.IconCoords(Toast.FALLBACK_ICON) end
	box.icon:SetTexture(Assets.textures.icons.path)
	local loaded = box.icon:GetTexture() ~= nil   -- SetTexture answers true for a file that is not there (G11)
	if l and loaded then box.icon:SetTexCoord(l, r, t, b) end
	box.iconName = l and loaded and (Assets.IconCoords(name) and name or Toast.FALLBACK_ICON) or nil
	box.icon:SetShown(box.iconName ~= nil)
end

-- The notes of a kind with a `box`, under the text: the author and the day, then the note. Returns their height.
local function paintNotes(f, content)
	if not content and not f.notes then return 0 end
	if not f.notes then
		f.notes = {}
		for i = 1, Toast.ROWS do
			local n = { head = Widgets.Text(f, "Small", "toast-text", "LEFT"), day = Widgets.Text(f, "Small", "toast-text", "RIGHT"),
				text = Widgets.Text(f, "Body", "toast-text", "LEFT") }
			n.head:SetWordWrap(false)
			n.day:SetWordWrap(false)
			n.head:SetAlpha(0.78)
			n.day:SetAlpha(0.78)
			n.text:SetWordWrap(true)
			f.notes[i] = n
		end
		f.foot = Widgets.Text(f, "Small", "toast-text", "LEFT")
		f.foot:SetWordWrap(true)
		f.foot:SetAlpha(0.78)
	end
	local width, height, above = f:GetWidth() - (Toast.PAD * 2 + Toast.BADGE) - Toast.PAD, 0, f.text
	for i, n in ipairs(f.notes) do
		local note = content and content.notes[i]
		n.head:SetShown(note ~= nil)
		n.day:SetShown(note ~= nil)
		n.text:SetShown(note ~= nil)
		if note then
			n.head:SetText(note.head)
			n.day:SetText(note.day)
			n.text:SetText(note.text)
			n.head:SetWidth(width - 90)
			n.day:SetWidth(84)
			n.text:SetWidth(width)
			n.head:ClearAllPoints()
			n.day:ClearAllPoints()
			n.text:ClearAllPoints()
			n.head:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -10)
			n.day:SetPoint("TOPRIGHT", above, "BOTTOMLEFT", width, -10)
			n.text:SetPoint("TOPLEFT", n.head, "BOTTOMLEFT", 0, -4)
			height = height + 14 + (n.head:GetStringHeight() or 0) + (n.text:GetStringHeight() or 0)
			above = n.text
		end
	end
	local foot = {}
	if content and content.more > 0 then foot[1] = L["GBL_MORE"]:format(content.more) end
	if content and content.nobody then foot[#foot + 1] = L["GBL_NOBODY"] end
	f.foot:SetShown(#foot > 0)
	if #foot > 0 then
		f.foot:SetText(table.concat(foot, " · "))
		f.foot:SetWidth(width)
		f.foot:ClearAllPoints()
		f.foot:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -10)
		height = height + 10 + (f.foot:GetStringHeight() or 0)
	end
	return height
end

-- How long a box stays: the player's choice, math.huge for "until closed".
local function duration()
	local M = ns.SettingsModel
	local s = M and M.GetToastSeconds() or Toast.SECONDS
	return s == 0 and math.huge or s
end

-- Shows a box and returns it; nil when a kind with a `box` has nothing to say any more (nobody of the list is in the group).
local function show(item)
	local special, content = ns.Notify:BoxOf(item), nil
	if special then
		local ok, what = pcall(special.content, item)
		content = ok and what or nil
		if not content then return nil end
	end
	anchor()
	if #Toast.shown == 0 then place() end   -- the chat may have been resized since the last time
	local f = freeBox()
	f.item, f.offset, f.hovered = item, nil, false
	f:SetWidth(content and Toast.BOX_WIDTH or Toast.WIDTH)
	f.text:SetWidth(f:GetWidth() - (Toast.PAD * 2 + Toast.BADGE) - Toast.PAD)
	local def = item.module and ns.Notify:Module(item.module)
	f.title:SetText(def and L[def.label] or L["ADDON_TITLE"])
	if content then
		f.text:SetText(content.title)
	elseif item.sample then
		f.text:SetText(L["NOTICE_TOAST_SAMPLE"])
	elseif item.hint then
		f.text:SetText(L[item.hint])
	elseif item.more then
		f.text:SetText(L["NOTICE_TOAST_MORE"]:format(item.more))
	else
		f.text:SetText((ns.Notify.Text(item):gsub("[\r\n]+", " ")))
	end
	setIcon(f, Toast.ICONS[item.module] or Toast.FALLBACK_ICON)

	local plain = not (item.more or item.sample or item.hint)
	local mutable = plain and ns.Notify:CanMute(item)
	f.mute:SetShown(mutable)
	f.title:SetWidth(f:GetWidth() - (Toast.PAD * 2 + Toast.BADGE) - (mutable and 72 or 40))
	local action = plain and ns.Notify:Action(item) or nil
	local opens = item.more ~= nil or (plain and (item.view ~= nil or (def ~= nil and def.open ~= nil)))
	f.action:SetShown(action ~= nil)
	if action then f.action:SetLabel(L[action.label]) end
	f.view:SetShown(opens)
	local k = plain and def and def.byKind[item.kind]
	f.view:SetLabel(L[k and k.viewLabel and k.viewLabel() or "NOTICE_TOAST_VIEW"])
	f.view:ClearAllPoints()
	if action then
		f.view:SetPoint("RIGHT", f.action, "LEFT", -4, 0)
	else
		f.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
	end
	local words = (f.title:GetStringHeight() or 0) + 4 + (f.text:GetStringHeight() or 0) + paintNotes(f, content)
	local buttons = (action or opens) and (Widgets.HEIGHT.small + 4) or 0
	local bottom = buttons > 0 and 8 or Toast.PAD
	f:SetHeight(max(Toast.MIN_HEIGHT, Toast.PAD + words + buttons + bottom))

	f.remaining = content and math.huge or action and action.seconds or (item.sample and Toast.SAMPLE_SECONDS) or duration()
	Toast.shown[#Toast.shown + 1] = f
	Toast.current, Toast.frame = Toast.shown[1].item, Toast.shown[1]
	f:Show()
	layout()
	arrive(f)
	if special then pcall(special.told, content) end
	return f
end

-- Shows what waits while there is room and nothing holds the notices.
local function fill()
	while #Toast.shown < Toast.VISIBLE and (#Toast.queue > 0 or Toast.over > 0) and not ns.Notify:Holding() do
		local nextOne
		for i, item in ipairs(Toast.queue) do   -- a larger box may have to wait longer than the others (Notify:HoldingFor)
			if not (ns.Notify:BoxOf(item) and ns.Notify:HoldingFor(item)) then nextOne = remove(Toast.queue, i) break end
		end
		if not nextOne then
			if Toast.over == 0 then break end
			nextOne, Toast.over = { more = Toast.over }, 0
		end
		show(nextOne)
	end
end

local function drop(box)
	stopPulse(box)
	box.item, box.offset, box.hovered = nil, nil, false
	box:Hide()
	-- a box hidden under the mouse may get no OnLeave: the next one starts with no state layer
	box.hot, box.pressed = false, false
	Widgets.SetState(box.over, nil)
	for _, button in ipairs({ box.close, box.mute, box.action, box.view }) do
		button.hot, button.pressed = false, false
		Widgets.SetState(button.over, nil)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The calls
---------------------------------------------------------------------------------------------------------------------
function Toast:Push(entry)
	if type(entry) ~= "table" then return false end
	if #self.shown < Toast.VISIBLE and #self.queue == 0 and self.over == 0 then
		return show(entry) ~= nil
	elseif ns.Notify:BoxOf(entry) then
		table.insert(self.queue, 1, entry)
	elseif #self.queue < Toast.QUEUE then
		self.queue[#self.queue + 1] = entry
	else
		self.over = self.over + 1
	end
	return true
end

function Toast:ShowSample()
	for _, box in ipairs(self.shown) do
		if box.item.sample then
			box.remaining = Toast.SAMPLE_SECONDS
			arrive(box)
			return box
		end
	end
	return show({ sample = true })
end

-- What a click on a box opens.
function Toast:Open(box)
	local item = box and box.item or (not box and self.current)
	if not item or item.sample or item.hint then return false end
	if not item.more then return ns.Notify:Open(item) end
	if ns.ActionsView and ns.Shell and ns.Shell:OpenView("actions") then return ns.ActionsView:ShowPage("notices") end
	return false
end

-- The button of a box.
function Toast:Act(box)
	box = box or self.shown[1]
	local item = box and box.item
	if not item or item.more or item.sample or item.hint then return false end
	local ok = ns.Notify:RunAction(item)
	self:Close(box, true)
	return ok
end

function Toast:Resume() fill() end

function Toast:Muted(entry, key)
	local function same(item) return item.module == entry.module and item.kind == entry.kind end
	for i = #self.queue, 1, -1 do
		if same(self.queue[i]) then remove(self.queue, i) end
	end
	for i = #self.shown, 1, -1 do
		local box = self.shown[i]
		if same(box.item) then
			remove(self.shown, i)
			drop(box)
		end
	end
	-- the answer to the click comes first, also while the notices are held
	local hint = { hint = key, module = entry.module }
	if #self.shown < Toast.VISIBLE then show(hint) else table.insert(self.queue, 1, hint) end
	self.current = self.shown[1] and self.shown[1].item or nil
	self.frame = self.shown[1] or self.frame
	fill()
	layout()
end

function Toast:Close(box, acted)
	box = box or self.shown[1]
	for i, other in ipairs(self.shown) do
		if other == box then
			-- closed without its button: a kind whose action has `dismiss` hears it (M19.6)
			local item = box.item
			if not acted and item and not (item.more or item.sample or item.hint) and ns.Notify.Dismiss then ns.Notify:Dismiss(item) end
			remove(self.shown, i)
			drop(box)
			break
		end
	end
	self.current = self.shown[1] and self.shown[1].item or nil
	self.frame = self.shown[1] or self.frame
	fill()
	layout()
end

function Toast:Reset()
	stopDrag()
	for i = #self.shown, 1, -1 do drop(remove(self.shown, i)) end
	self.queue, self.over, self.current = {}, 0, nil
end

if Theme then
	Theme.WhenScaled(function()
		if not Toast.anchor then return end
		sizeAnchor()
		for _, box in ipairs(Toast.shown) do box.offset = nil end
		place()
		layout()
	end)
end

if ns.addon then ns.addon.Toast = Toast end

if ns.Bus then   -- what Data/Notify.lua does with the boxes on screen
	ns.Bus:On("NOTICE_OUT", function(entry) if ns.Toast then ns.Toast:Push(entry) end end)
	ns.Bus:On("NOTICES_FREE", function() if ns.Toast then ns.Toast:Resume() end end)
	ns.Bus:On("NOTICES_DROPPED", function() if ns.Toast then ns.Toast:Reset() end end)
	ns.Bus:On("NOTICE_MUTED", function(entry, key) if ns.Toast then ns.Toast:Muted(entry, key) end end)
end
