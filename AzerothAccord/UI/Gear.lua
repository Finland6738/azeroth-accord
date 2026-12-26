-- GearView and GearEditor: the Equipment page of the Builds destination and the officers' editor of a gear set (M18.10;
-- SPEC-24 §8; ui-style §9). Lua 5.1.
--
-- Beside the class list and under the chips of UI/BuildsShell.lua, one card:
--   * at the top the set's title, its spec, content, author and day; "You have 9 of 17" (the slots whose item or an
--     alternative the connected character has); officers "Edit" (outlined) and, without a set, "New gear set" (tonal).
--     The page has no filled button: the editor's Save is its main action;
--   * the note, then the slots in two columns like the character window (head, neck, shoulders, back, chest, wrists at
--     the left; hands, waist, legs, feet, two rings, two trinkets at the right) and the weapons under them. A row is 44
--     high: the client's icon (36, its ring in the item's quality colour), the name in the quality colour ("Loading…"
--     until the client has the item: asked once, GET_ITEM_INFO_RECEIVED redraws), the slot's name and the officer's note,
--     and at the right the alternatives as two small icons with their tooltips. "You have it": check_circle in `ok` on
--     the icon (the atlas has no filled check_circle); held only by another character of the account: switch_account in
--     `text-3` and "Another character has it: <name>" in the tooltip. The tooltip is the game's (Widgets.Tooltip.Item) with where the item is. Shift+click puts the game's
--     link of the item in the open chat (ChatEdit_InsertLink; the link is made by the game from the ID, never kept).
--     A slot with no item: an empty box and "—".
-- Accord never equips, moves or uses an item (BKT-01): no click here does more than show or link.
-- Accessibility (ui-style §9): nothing is told by colour alone: the quality is also the item's name and the game's
-- tooltip, "you have it" is check_circle in `ok` (another character's is switch_account in text-3: another shape) and a
-- line of the tooltip,
-- and the count is written at the top; quality names are made readable on the light theme (Theme.TextRGB); rows are
-- 44 high and the small icons of the alternatives answer on 32 points.
--
-- The editor (officers, SPEC-24 §8.2): a window over the page with the title, the note, and a row per slot: the item
-- (a number, a pasted link, or Shift+click on an item's link in the bags, the chat or the loot while the field has the
-- focus: the hook of ChatEdit_InsertLink [verify] keeps only the number), two alternatives, the short note (32 bytes) and
-- Clear. An item the client says goes elsewhere is warned about ("This item does not go in this slot"). Save (the one
-- filled button), Cancel (Confirm over changes), Save over it when another officer saved meanwhile, Remove (Confirm);
-- never in combat. Class, spec and content are the page's.
--   GearView.Rows() -> { { slot, entry, have } }, GearView:Refresh(), GearView:OpenNew(), GearView:OpenEdit()
--   GearEditor:Open(), :Set(slot, field, text), :Take(link), :Clear(slot), :Save(), :Cancel(), :Remove(); .dialog
local ADDON_NAME, ns = ...
ns = ns or {}
local View, Ed = {}, {}
ns.GearView, ns.GearEditor, ns.modules = View, Ed, ns.modules or {}
ns.modules.GearView, ns.modules.GearEditor = View, Ed

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, type, tostring, tonumber, floor, max, min = ipairs, pairs, type, tostring, tonumber, math.floor,
	math.max, math.min
local concat = table.concat

View.PAD = 16
View.ROW = 44
View.ICON = 36
View.ALT = 24
View.COL_GAP = 24
View.ONE_COLUMN = 520         -- a card narrower than this shows the slots in one column
View.WHEEL_STEP = 40

local function BK() return ns.BuildKit end
local function BS() return ns.BuildsShell end
local function C() return ns.Compat end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end

---------------------------------------------------------------------------------------------------------------------
-- Items: what the client knows of one (never kept)
---------------------------------------------------------------------------------------------------------------------
local asked = {}

-- { name, link, quality, icon } of an item, or { icon } while the client loads it (asked once a session).
function View.Item(itemID)
	local info = C().Item.Info(itemID)
	if info then return info end
	if not asked[itemID] then
		asked[itemID] = true
		C().Item.Request(itemID)
	end
	return { icon = C().Item.Icon(itemID) }
end

local function qualityRGB(quality)
	local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
	if c then return c.r, c.g, c.b end
	return nil
end

local WHERE = { equipped = "BK_HAVE_EQUIPPED", bags = "BK_HAVE_BAGS", bank = "BK_HAVE_BANK", mail = "BK_HAVE_MAIL",
	account = "BK_HAVE_ACCOUNT" }

-- The lines under the game's tooltip: where the item is, on this computer only (BKT-07).
function View.HaveLines(have)
	local out = {}
	if have.mine then
		out[#out + 1] = L[WHERE[have.mine]]
		if have.age then out[#out + 1] = L["BK_HAVE_AGE"]:format(have.age) end
	end
	if #have.on > 0 then out[#out + 1] = L["BK_HAVE_ON"]:format(concat(have.on, ", ")) end
	return out
end

-- The game's tooltip of the item with where it is, through the one wrapper (#391: no literal colour of its own).
local function tooltip(owner, itemID, extra)
	if itemID then Widgets.Tooltip.Item(owner, itemID, "ANCHOR_RIGHT", extra) end
end

-- Shift+click: the game's link of the item into the open chat.
local function linkToChat(itemID)
	local info = C().Item.Info(itemID)
	if info and info.link and type(ChatEdit_InsertLink) == "function" then
		ChatEdit_InsertLink(info.link)
		return true
	end
	return false
end
View.LinkToChat = linkToChat

---------------------------------------------------------------------------------------------------------------------
-- What the page shows
---------------------------------------------------------------------------------------------------------------------
function View.Gear()
	local p = BS():Pick()
	return BK():Gear(p.cls, p.spec, p.ctx)
end

-- The rows of the gear set chosen, in the order of the character window: { slot, entry (or nil), have, alts }.
function View.Rows()
	local gear = View.Gear()
	local out = {}
	for _, slot in ipairs(BK().SLOTS) do
		local e = gear and gear.slots[slot] or nil
		local row = { slot = slot, entry = e }
		if e then
			row.have = BK():Have(e.item)
			row.alts = {}
			for i, a in ipairs(e.alts) do row.alts[i] = { item = a, have = BK():Have(a) } end
		end
		out[#out + 1] = row
	end
	return out, gear
end

function View:OpenNew() return Ed:Open() end
function View:OpenEdit() return Ed:Open() end

---------------------------------------------------------------------------------------------------------------------
-- A row of a slot
---------------------------------------------------------------------------------------------------------------------
local function haveMark(parent, size)
	local m = Widgets.Icon(parent, "check_circle", size, "ok", "OVERLAY")
	m:Hide()
	return m
end

local function paintMark(mark, have)
	if have and have.mine then
		ns.Assets.SetIcon(mark, "check_circle")
		Theme.Tint(mark, "ok")
		mark.kind = "mine"
		mark:Show()
	elseif have and #have.on > 0 then
		-- another character of the account: another shape, not only another colour
		ns.Assets.SetIcon(mark, "switch_account")
		Theme.Tint(mark, "text-3")
		mark.kind = "other"
		mark:Show()
	else
		mark.kind = nil
		mark:Hide()
	end
end

local function newAlt(row)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(View.ALT, View.ALT)
	b:SetHitRectInsets(-4, -4, -4, -4)   -- a click area of 32, the least of ui-style §9.5
	b.ring = Theme.Outline(b, "border-subtle")
	b.ring:SetAllPoints(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
	b.mark = haveMark(b, 12)
	b.mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
	b:SetScript("OnEnter", function(self)
		if self.data then tooltip(self, self.data.item, View.HaveLines(self.data.have)) end
	end)
	b:SetScript("OnLeave", function() Widgets.Tooltip.HideItem() end)
	b:SetScript("OnClick", function(self)
		if self.data and IsShiftKeyDown and IsShiftKeyDown() then linkToChat(self.data.item) end
	end)
	return b
end

local function newRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(View.ROW)
	Widgets.TrackState(row, Widgets.StateLayer(row, "text-1", { shape = "small" }))
	row.box = CreateFrame("Frame", nil, row)
	row.box:SetSize(View.ICON, View.ICON)
	row.box:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.box.bg = Theme.Flat(row.box, "surface-2")
	row.box.bg:SetAllPoints(row.box)
	row.ring = Theme.Outline(row.box, "border-subtle")
	row.ring:SetAllPoints(row.box)
	-- the ring in the item's quality colour: the game's colour, not a theme's (it stays on every theme)
	row.qring = Theme.Outline(row.box, nil, { points = 2 })
	row.qring:SetAllPoints(row.box)
	row.qring:Hide()
	row.icon = row.box:CreateTexture(nil, "ARTWORK")
	row.icon:SetPoint("TOPLEFT", row.box, "TOPLEFT", 2, -2)
	row.icon:SetPoint("BOTTOMRIGHT", row.box, "BOTTOMRIGHT", -2, 2)
	row.mark = haveMark(row.box, 16)
	row.mark:SetPoint("BOTTOMRIGHT", row.box, "BOTTOMRIGHT", 4, -4)
	row.name = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.name:SetWordWrap(false)
	row.name:SetPoint("TOPLEFT", row.box, "TOPRIGHT", 8, -2)
	row.sub = Widgets.Text(row, "body-small", "text-2", "LEFT")
	row.sub:SetWordWrap(false)
	row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
	row.alts = { newAlt(row), newAlt(row) }
	row.alts[2]:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.alts[1]:SetPoint("RIGHT", row.alts[2], "LEFT", -4, 0)
	row:SetScript("OnEnter", function(self)
		local d = self.data
		if d and d.entry then tooltip(self, d.entry.item, View.HaveLines(d.have)) end
	end)
	row:SetScript("OnLeave", function() Widgets.Tooltip.HideItem() end)
	row:SetScript("OnClick", function(self)
		local d = self.data
		if d and d.entry and IsShiftKeyDown and IsShiftKeyDown() then linkToChat(d.entry.item) end
	end)
	return row
end

local function fillRow(row, d, width)
	row.data = d
	row:SetWidth(width)
	local e = d.entry
	local altRoom = (e and #e.alts or 0) * (View.ALT + 4)
	local textRoom = max(60, width - View.ICON - 16 - altRoom - 8)
	row.name:SetWidth(textRoom)
	row.sub:SetWidth(textRoom)
	local slotName = BK().SlotName(d.slot)
	if not e then
		row.icon:Hide()
		row.qring:Hide()
		row.ring:Show()
		row.name:SetText("—")
		Theme.Text(row.name, "text-3")
		row.sub:SetText(slotName)
		row.mark:Hide()
		for _, a in ipairs(row.alts) do a:Hide() end
		row:EnableMouse(false)
		return
	end
	row:EnableMouse(true)
	local info = View.Item(e.item)
	row.icon:SetTexture(info.icon or 134400)
	row.icon:Show()
	local r, g, b = qualityRGB(info.quality)
	if info.name then
		row.name:SetText(info.name)
		if r then Theme.TextRGB(row.name, r, g, b) else Theme.Text(row.name, "text-1") end
	else
		row.name:SetText(L["BK_ITEM_LOADING"])
		Theme.Text(row.name, "text-3")
	end
	row.qring:SetShown(r ~= nil)
	row.ring:SetShown(r == nil)
	if r then row.qring:SetVertexColor(r, g, b, 1) end
	row.sub:SetText(e.note ~= "" and (slotName .. " · " .. escape(e.note)) or slotName)
	paintMark(row.mark, d.have)
	for i, a in ipairs(row.alts) do
		local alt = d.alts and d.alts[i]
		a.data = alt
		a:SetShown(alt ~= nil)
		if alt then
			local ai = View.Item(alt.item)
			a.icon:SetTexture(ai.icon or 134400)
			paintMark(a.mark, alt.have)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function View.build(f)
	View.frame = f
	f.chrome = BS().Chrome(f)
	local card = Widgets.Card(f, {})
	f.card = card
	f.title = Widgets.Text(card, "title-medium", "text-1", "LEFT")
	f.title:SetWordWrap(false)
	f.subtitle = Widgets.Text(card, "body-small", "text-2", "LEFT")
	f.subtitle:SetWordWrap(false)
	f.haveIcon = Widgets.Icon(card, "check_circle", 18, "ok", "ARTWORK")
	f.have = Widgets.Text(card, "label-large", "text-1", "LEFT")
	f.edit = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_EDIT"), text = L["BUILDS_EDIT"], style = "outlined",
		dense = true, onClick = function() View:OpenEdit() end })
	f.new = Widgets.Button(card, { text = L["BK_GEAR_NEW"], style = "tonal", dense = true, icon = "plus",
		onClick = function() View:OpenNew() end })
	f.scroll = CreateFrame("ScrollFrame", nil, card)
	f.page = CreateFrame("Frame", nil, f.scroll)
	f.page:SetSize(400, 1)
	f.scroll:SetScrollChild(f.page)
	f.scroll:EnableMouseWheel(true)
	f.scroll.height = 0
	f.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	f.note = Widgets.Text(f.page, "Body", "text-1", "LEFT")
	f.note:SetWordWrap(true)
	f.note:SetJustifyV("TOP")
	f.rows = {}
	for i = 1, #BK().SLOTS do f.rows[i] = newRow(f.page) end
	f.hint = Widgets.Text(f.page, "body-small", "text-3", "LEFT")
	f.hint:SetWordWrap(true)
	f.hint:SetText(L["BK_GEAR_HINT"])
	f.emptyIcon = Widgets.Icon(card, "apparel", 32, "text-3", "ARTWORK")
	f.empty = Widgets.Text(card, "Body", "text-2", "CENTER")
	f.empty:SetWordWrap(true)
	f.refresh = function() View.refresh(f) end
	f:SetScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

function View:Refresh()
	local f = self.frame
	if f and f:IsVisible() then View.refresh(f) end
end

-- Lays the rows out: two columns (left, right, then the weapons under both), or one when the card is narrow.
local function layRows(f, rows, width, top)
	local bySlot = {}
	for i, d in ipairs(rows) do bySlot[d.slot] = f.rows[i] fillRow(f.rows[i], d, 1) end
	local oneCol = width < View.ONE_COLUMN
	local colW = oneCol and width or floor((width - View.COL_GAP) / 2)
	local function place(slot, col, y)
		local row = bySlot[slot]
		fillRow(row, row.data, colW)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f.page, "TOPLEFT", col * (colW + View.COL_GAP), -y)
		row:Show()
	end
	local y = top
	if oneCol then
		for _, slot in ipairs(BK().SLOTS) do
			place(slot, 0, y)
			y = y + View.ROW
		end
		return y
	end
	for i, slot in ipairs(BK().LEFT) do place(slot, 0, top + (i - 1) * View.ROW) end
	for i, slot in ipairs(BK().RIGHT) do place(slot, 1, top + (i - 1) * View.ROW) end
	y = top + max(#BK().LEFT, #BK().RIGHT) * View.ROW + 12
	for i, slot in ipairs(BK().WEAPONS) do
		place(slot, (i - 1) % 2, y + floor((i - 1) / 2) * View.ROW)
	end
	return y + floor((#BK().WEAPONS + 1) / 2) * View.ROW
end

function View.refresh(f)
	if not BS().On() then return end
	local x, y, width, height = f.chrome:Layout()
	local p = BS():Pick()
	local rows, gear = View.Rows()
	View.rows, View.gear = rows, gear
	local card, pad = f.card, View.PAD
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	card:SetSize(width, height)
	local inner = width - 2 * pad
	local writer = officer() and BK().Enabled()
	local empty = gear == nil

	f.edit:SetShown(writer and not empty)
	f.new:SetShown(writer and empty)
	local right = -pad
	for _, b in ipairs({ f.edit, f.new }) do
		if b:IsShown() and not empty then
			b:ClearAllPoints()
			b:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, -pad)
			right = right - (b:GetWidth() or 0) - 8
		end
	end
	local titleRoom = max(80, inner + right + pad - 8)
	for _, fs in ipairs({ f.title, f.subtitle }) do fs:SetShown(not empty) fs:SetWidth(titleRoom) end
	f.title:ClearAllPoints()
	f.title:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -pad)
	f.subtitle:ClearAllPoints()
	f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.have:SetShown(not empty)
	f.haveIcon:SetShown(not empty)
	f.scroll:SetShown(not empty)
	f.emptyIcon:SetShown(empty)
	f.empty:SetShown(empty)
	if empty then
		for _, row in ipairs(f.rows) do row:Hide() end
		f.emptyIcon:ClearAllPoints()
		f.emptyIcon:SetPoint("TOP", card, "TOP", 0, -pad - 40)
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
		f.empty:SetWidth(max(200, inner - 32))
		f.empty:SetText(L["BK_GEAR_EMPTY"])
		f.new:ClearAllPoints()
		f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
		View.drawn = (View.drawn or 0) + 1
		return
	end
	local rec = gear.rec
	f.title:SetText(rec.title ~= "" and escape(rec.title) or L["BK_GEAR_UNTITLED"])
	f.subtitle:SetText(L["BK_SUBTITLE"]:format(ns.Specs.Name(p.spec), BS().ContextName(p.ctx), nameOf(rec.author),
		ns.Dates.Day(rec.time)))
	local n, total = BK():HaveCount(gear)
	View.haveCount, View.total = n, total
	f.haveIcon:ClearAllPoints()
	f.haveIcon:SetPoint("TOPLEFT", f.subtitle, "BOTTOMLEFT", 0, -8)
	f.have:ClearAllPoints()
	f.have:SetPoint("LEFT", f.haveIcon, "RIGHT", 6, 0)
	f.have:SetText(L["BK_HAVE_COUNT"]:format(n, total))
	Theme.Tint(f.haveIcon, n > 0 and "ok" or "text-3")
	local top = pad + 72
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -top)
	f.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, pad)
	local yy = 0
	f.note:SetShown(rec.note ~= "")
	if rec.note ~= "" then
		f.note:ClearAllPoints()
		f.note:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, 0)
		f.note:SetWidth(inner)
		f.note:SetText(escape(rec.note))
		yy = max(16, f.note:GetStringHeight() or 0) + 12
	end
	yy = layRows(f, rows, inner, yy) + 12
	f.hint:ClearAllPoints()
	f.hint:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -yy)
	f.hint:SetWidth(inner)
	yy = yy + 32
	f.scroll.height = yy
	f.page:SetSize(inner, max(1, yy))
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
	View.drawn = (View.drawn or 0) + 1
end

---------------------------------------------------------------------------------------------------------------------
-- The editor (officers)
---------------------------------------------------------------------------------------------------------------------
Ed.WIDTH, Ed.HEIGHT = 820, 720
Ed.PAD = 24
Ed.TOP = 196              -- the title, the note
Ed.FOOT = 96
Ed.ROW = 40
Ed.FIELDS = { "item", "alt1", "alt2", "note" }

local ERRORS = { off = "BUILDS_ERR_OFF", guild = "BK_ERR_GUILD", demo = "BK_ERR_DEMO", authority = "BK_ERR_AUTHORITY",
	rate = "BK_ERR_RATE", class = "BK_ERR_CHOICE", spec = "BK_ERR_CHOICE", context = "BK_ERR_CHOICE",
	title = "BK_ERR_TITLE", note = "BK_ERR_NOTE", lines = "BK_ERR_NOTE", slot = "BK_ERR_ITEM", item = "BK_ERR_ITEM",
	twice = "BK_ERR_TWICE", slotnote = "BK_ERR_SLOTNOTE", empty = "BK_ERR_EMPTY", size = "BK_ERR_SIZE",
	missing = "BK_ERR_MISSING" }
function Ed.ErrorText(why) return L[ERRORS[why] or "BK_ERR_ITEM"] end

-- The item number of what was typed, pasted or linked, nil for nothing, false for something that is not one.
function Ed.ParseItem(text)
	text = tostring(text or "")
	if text:match("^%s*$") then return nil end
	local id = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
	if id and id >= 1 and id <= BK().ITEM_MAX and id == floor(id) then return id end
	return false
end

local function snapshot(d)
	local parts = { d.titleBox:GetText() or "", d.edit:GetText() or "" }
	for _, slot in ipairs(BK().SLOTS) do
		for _, k in ipairs(Ed.FIELDS) do parts[#parts + 1] = d.rows[slot][k]:GetText() or "" end
	end
	return concat(parts, "\1")
end

local function paint(d)
	local armed = d.armed
	d.ok:SetLabel(L[armed == "changed" and "BUILDS_SAVE_OVER" or "BUILDS_SAVE"])
	d.cancel:SetLabel(L[armed == "cancel" and "BUILDS_CONFIRM" or "BUILDS_CANCEL"])
	d.remove:SetLabel(L[armed == "remove" and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	if d.message then say(d.status, d.message, d.messageToken)
	elseif d.warning then say(d.status, d.warning, "warn")
	else say(d.status, L["BK_GEAR_EDIT_HINT"], "text-3") end
end

local function disarm(d) d.armed, d.message = nil, nil end

-- The warnings of the rows: an item the client says goes in another slot (SPEC-24 §7.2).
local function check(d)
	local bad = {}
	for _, slot in ipairs(BK().SLOTS) do
		local r = d.rows[slot]
		local wrong = false
		for _, k in ipairs({ "item", "alt1", "alt2" }) do
			local id = Ed.ParseItem(r[k]:GetText())
			if id and not BK().FitsSlot(id, slot) then wrong = true end
		end
		r.warn:SetShown(wrong)
		if wrong then bad[#bad + 1] = BK().SlotName(slot) end
	end
	d.warning = #bad > 0 and L["BK_GEAR_WRONG_SLOT"]:format(concat(bad, ", ")) or nil
	return bad
end

local function changed(d)
	if d.loading then return end
	if d.armed ~= "changed" then disarm(d) end
	check(d)
	paint(d)
end

-- A field took a link (pasted or by Shift+click): only the number stays.
local function normalise(box)
	local text = box:GetText() or ""
	local id = text:match("item:(%d+)")
	if id then box:SetText(id) end
end

-- The field with the focus, for the hook of the game's link insertion.
Ed.focused = nil

local hooked = false
local function hook()
	if hooked or type(ChatEdit_InsertLink) ~= "function" or type(hooksecurefunc) ~= "function" then return end
	hooked = true
	hooksecurefunc("ChatEdit_InsertLink", function(link) Ed:Take(link) end)
end

local function itemField(parent, width, placeholder)
	local box = Widgets.EditBox(parent, { width = width, dense = true, placeholder = placeholder, maxLetters = 200,
		onChange = function()
			if Ed.dialog then changed(Ed.dialog) end
		end })
	box.edit:HookScript("OnEditFocusGained", function() Ed.focused = box end)
	box.edit:HookScript("OnEditFocusLost", function(self)
		if Ed.focused == box then Ed.focused = nil end
		normalise(box)
	end)
	return box
end

local function newEditRow(d, slot)
	local r = CreateFrame("Frame", nil, d.page)
	r:SetSize(Ed.WIDTH - 2 * Ed.PAD, Ed.ROW)
	r.slot = slot
	r.label = Widgets.Text(r, "Body", "text-2", "LEFT")
	r.label:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.label:SetWidth(120)
	r.label:SetWordWrap(false)
	r.label:SetText(BK().SlotName(slot))
	r.warn = Widgets.Icon(r, "warning", 16, "warn", "ARTWORK")
	r.warn:SetPoint("LEFT", r, "LEFT", 124, 0)
	r.warn:Hide()
	r.item = itemField(r, 140, L["BK_GEAR_ITEM_HINT"])
	r.item:SetPoint("LEFT", r, "LEFT", 144, 0)
	r.alt1 = itemField(r, 104, L["BK_GEAR_ALT_HINT"])
	r.alt1:SetPoint("LEFT", r.item, "RIGHT", 8, 0)
	r.alt2 = itemField(r, 104, L["BK_GEAR_ALT_HINT"])
	r.alt2:SetPoint("LEFT", r.alt1, "RIGHT", 8, 0)
	r.note = Widgets.EditBox(r, { width = 180, dense = true, placeholder = L["BK_GEAR_NOTE_HINT"],
		maxLetters = BK().SLOT_NOTE_MAX, onChange = function() changed(d) end })
	r.note:SetPoint("LEFT", r.alt2, "RIGHT", 8, 0)
	r.clear = Widgets.IconButton(r, { icon = "cross", dense = true, tooltip = L["BK_GEAR_CLEAR"],
		onClick = function() Ed:Clear(slot) end })
	r.clear:SetPoint("LEFT", r.note, "RIGHT", 4, 0)
	return r
end

local function build()
	local d = Widgets.Dialog(UIParent, "AzerothAccordGearEditor", { width = Ed.WIDTH, height = Ed.HEIGHT })
	local card, pad = d.card, Ed.PAD
	d:SetTitle("")
	d.choice = Widgets.Text(card, "Body", "text-2", "RIGHT")
	d.choice:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -pad - 6)
	local function label(text, x, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		fs:SetText(text)
		return fs
	end
	label(L["BUILDS_FIELD_TITLE"], pad, 64)
	d.titleBox = Widgets.EditBox(card, { width = 360, dense = true, maxLetters = BK().TITLE_MAX,
		onChange = function() changed(d) end })
	d.titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -82)
	label(L["BUILDS_FIELD_NOTE"], pad, 124)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -142)
	d.field:SetSize(Ed.WIDTH - 2 * pad, 48)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(BK().NOTE_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function() changed(d) end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	-- the heads of the columns
	local heads = Widgets.Text(card, "label-medium", "text-3", "LEFT")
	heads:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 144, -Ed.TOP - 4)
	heads:SetText(L["BK_GEAR_COLUMNS"])
	d.heads = heads
	d.scroll = CreateFrame("ScrollFrame", nil, card)
	d.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -Ed.TOP - 24)
	d.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT)
	d.page = CreateFrame("Frame", nil, d.scroll)
	d.page:SetSize(Ed.WIDTH - 2 * pad, #BK().SLOTS * Ed.ROW)
	d.scroll:SetScrollChild(d.page)
	d.scroll:EnableMouseWheel(true)
	d.scroll.height = #BK().SLOTS * Ed.ROW
	d.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	d.rows = {}
	for i, slot in ipairs(BK().SLOTS) do
		local r = newEditRow(d, slot)
		r:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -(i - 1) * Ed.ROW)
		d.rows[slot] = r
	end
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, 72)
	d.status:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_SAVE"), text = L["BUILDS_SAVE"], style = "filled",
		onClick = function() Ed:Save() end })
	d.cancel = Widgets.Button(card, { text = L["BUILDS_CANCEL"], style = "outlined", onClick = function() Ed:Cancel() end })
	d.remove = Widgets.Button(card, { text = L["BUILDS_REMOVE"], style = "outlined", onClick = function() Ed:Remove() end })
	d.remove:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, pad)
	d:SetActions({ d.cancel, d.ok })
	local order = { d.titleBox, d.edit }
	for _, slot in ipairs(BK().SLOTS) do
		local r = d.rows[slot]
		for _, box in ipairs({ r.item, r.alt1, r.alt2, r.note }) do order[#order + 1] = box end
	end
	Widgets.FormKeys(order, d.ok)
	return d
end

-- Opens the editor on the page's class, spec and content: the set held, or an empty one.
function Ed:Open()
	local M = BK()
	if not (M and M.Enabled() and officer()) then return nil end
	if C().InCombat() then
		if ns.addon then ns.addon:Print(L["BUILDS_COMBAT"]) end
		return nil
	end
	hook()
	if not self.dialog then self.dialog = build() end
	local d = self.dialog
	local p = BS():Pick()
	d.loading = true
	disarm(d)
	d.cls, d.spec, d.ctx = p.cls, p.spec, p.ctx
	local held = M:GearRecord(p.cls, p.spec, p.ctx)
	local gear = M:Gear(p.cls, p.spec, p.ctx)
	d.baseRev = held and held.rev or nil
	d.exists = gear ~= nil
	d.title:SetText(L[gear and "BK_GEAR_EDIT_TITLE" or "BK_GEAR_NEW_TITLE"])
	d.choice:SetText(concat({ BS().ClassName(p.cls), ns.Specs.Name(p.spec), BS().ContextName(p.ctx) }, " · "))
	d.remove:SetShown(gear ~= nil)
	d.titleBox:SetText(gear and gear.rec.title or "")
	d.edit:SetText(gear and gear.rec.note or "")
	for _, slot in ipairs(BK().SLOTS) do
		local r, e = d.rows[slot], gear and gear.slots[slot]
		r.item:SetText(e and tostring(e.item) or "")
		r.alt1:SetText(e and e.alts[1] and tostring(e.alts[1]) or "")
		r.alt2:SetText(e and e.alts[2] and tostring(e.alts[2]) or "")
		r.note:SetText(e and e.note or "")
	end
	d.loading = nil
	check(d)
	d.initial = snapshot(d)
	paint(d)
	d:Open()
	d.scroll:SetVerticalScroll(0)
	return d
end

-- Puts `text` in a field of a slot ("item", "alt1", "alt2", "note"), as typing would.
function Ed:Set(slot, field, text)
	local d = self.dialog
	local r = d and d.rows[slot]
	if not (r and r[field]) then return false end
	r[field]:SetText(text or "")
	if field ~= "note" then normalise(r[field]) end
	return true
end

-- A link the game inserts (Shift+click on an item in the bags, the chat, the loot) while an item field has the focus:
-- only its number is kept. Returns the number taken, or nil.
function Ed:Take(link)
	local box = self.focused
	if not (box and self.dialog and self.dialog:IsShown() and type(link) == "string") then return nil end
	local id = link:match("item:(%d+)")
	if not id then return nil end
	box:SetText(id)
	return tonumber(id)
end

function Ed:Clear(slot)
	local d = self.dialog
	local r = d and d.rows[slot]
	if not r then return false end
	for _, k in ipairs(Ed.FIELDS) do r[k]:SetText("") end
	return true
end

-- The fields as BuildKit:SaveGear takes them; nil and why when a field holds something that is not an item.
local function typed(d)
	local slots = {}
	for _, slot in ipairs(BK().SLOTS) do
		local r = d.rows[slot]
		local main = Ed.ParseItem(r.item:GetText())
		local a1, a2 = Ed.ParseItem(r.alt1:GetText()), Ed.ParseItem(r.alt2:GetText())
		if main == false or a1 == false or a2 == false then return nil, "item" end
		if main then
			local alts = {}
			if a1 then alts[#alts + 1] = a1 end
			if a2 then alts[#alts + 1] = a2 end
			slots[slot] = { item = main, alts = alts, note = r.note:GetText() or "" }
		elseif a1 or a2 then
			return nil, "item"
		end
	end
	return { title = d.titleBox:GetText() or "", note = d.edit:GetText() or "", slots = slots }
end

function Ed:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local f, bad = typed(d)
	local rec, why, author
	if f then
		local base = d.baseRev
		if d.armed == "changed" then base = false end   -- Save over it: the officer keeps theirs (BKT-13)
		rec, why, author = BK():SaveGear(d.cls, d.spec, d.ctx, f, base)
	else
		why = bad
	end
	if not rec then
		if why == "changed" then
			d.armed, d.message, d.messageToken = "changed", L["BUILDS_CHANGED_BY"]:format(nameOf(author)), "warn"
		else
			d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		end
		paint(d)
		return false, why
	end
	d:Close()
	BS():SetAll(d.cls, d.ctx, d.spec)
	return rec
end

function Ed:Cancel()
	local d = self.dialog
	if not d then return true end
	if d.armed ~= "cancel" and snapshot(d) ~= d.initial then
		d.armed, d.message, d.messageToken = "cancel", L["BUILDS_CANCEL_ASK"], "warn"
		paint(d)
		return false
	end
	disarm(d)
	d:Close()
	return true
end

function Ed:Remove()
	local d = self.dialog
	if not (d and d.exists) then return false, "missing" end
	if d.armed ~= "remove" then
		d.armed, d.message, d.messageToken = "remove", L["BK_GEAR_REMOVE_ASK"], "warn"
		paint(d)
		return false, "confirm"
	end
	local rec, why = BK():RemoveGear(d.cls, d.spec, d.ctx, d.baseRev)
	if not rec then
		d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		paint(d)
		return false, why
	end
	d:Close()
	if View.frame then View:Refresh() end
	return rec
end

if ns.Shell then
	ns.Shell:RegisterView("gear", { label = L["VIEW_BK_GEAR"], order = 57.3, dest = "build", search = true,
		onSearch = function(text) BS().OnSearch(text) end,
		sections = function() local b = BS() if b then return b.Sections() end end,
		showSection = function(id) local b = BS() if b then return b:SetClass(id) end end,
		visible = function() return BS() ~= nil and BS().On() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View.refresh(f) end)
			View.refresh(f)
		end })
end

if ns.addon then
	ns.addon.GearView, ns.addon.GearEditor = View, Ed
	ns.EmbedEvents(View)
	pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", function() View:Refresh() end)
	if ns.Bus then
		local function redraw() View:Refresh() end
		ns.Bus:On("BUILDKIT_CHANGED", redraw)
		ns.Bus:On("BUILDS_PICK_CHANGED", redraw)
		ns.Bus:On("INVENTORY_CHANGED", redraw)
		ns.Bus:On("ROLE_CHANGED", function()
			if Ed.dialog and not officer() then Ed.dialog:Close() end
			redraw()
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			if Ed.dialog then Ed.dialog:Close() end
			redraw()
		end)
	end
end
