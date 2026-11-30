-- LegacyView: the "Legacy" page of the Community destination and its windows (M15.3; SPEC-19 §4.5; ui-style §9.11).
-- Lua 5.1.
-- A timeline, so cards and not a table: newest or oldest first ("Sort by", ui-style §9.9), with the filter chips All,
-- Raids, Levels, Professions, Achievements and Officers. A card has the icon of its kind, the title, the day, the names
-- (in their class colour; a name that is not in the roster is dim; "and N more" past NAMES_SHOWN) and an officer's text.
-- An officer has New entry (the one filled button), Edit on an officer's card and Hide on every card (a window with
-- Confirm and an optional reason); hidden cards stay, dim, for officers only. Under the list: since when the history
-- goes, or that it is full. Shown only while the feature is on for this player.
--   View.DateText(row), View.NamesText(row), View.ErrorText(why)
--   View:SetFilter(id), View:OpenNew(), View:OpenEdit(id), View:Save(), View:OpenHide(id), View:ConfirmHide(), View:Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.LegacyView, ns.modules = View, ns.modules or {}
ns.modules.LegacyView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, floor, max, min = ipairs, tostring, math.floor, math.max, math.min
local concat = table.concat

View.TOOLBAR_HEIGHT = 40
View.CHIPS_HEIGHT = 32
View.FOOT_HEIGHT = 32
View.GAP = 8                 -- between two cards
View.PAD = 12                -- inside a card
View.WIDTH = 560             -- a card before the page has a width
View.WHEEL_STEP = 40
View.NAMES_SHOWN = 8
View.DIALOG_WIDTH, View.DIALOG_HEIGHT = 480, 560
View.REFRESH_DELAY = 0.4
-- the icon of each kind (Material Symbols already in the atlas)
View.ICONS = { boss = "swords", max = "star", prof = "construction", ach = "crown", officer = "flag" }

View.search = ""
View.filter = "all"
View.editing = nil           -- the id the window edits (nil: a new one)
View.hiding = nil            -- the id the Hide window is about

local function G() return ns.Legacy end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	fs:SetText(text or "")
	Theme.Text(fs, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.DateText(row) return ns.Orders.DayText(row.day) end

local function coloured(text, r, g, b)
	return ("|cff%02x%02x%02x%s|r"):format(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), text)
end

-- The names of a card: the class colour on a dark theme, dim for somebody the roster does not have.
function View.NamesText(row)
	local out = {}
	for i = 1, min(#row.who, View.NAMES_SHOWN) do
		local name = row.who[i]
		local member = ns.Roster and ns.Roster:ByName(name)
		local text = escape(name)
		if not member then
			local r, g, b = Theme.Color("text-3")
			text = coloured(text, r, g, b)
		elseif Theme.IsDark() and RAID_CLASS_COLORS and RAID_CLASS_COLORS[member.classFile or ""] then
			local c = RAID_CLASS_COLORS[member.classFile]
			text = coloured(text, c.r, c.g, c.b)
		end
		out[#out + 1] = text
	end
	local text = concat(out, ", ")
	if #row.who > View.NAMES_SHOWN then text = text .. " " .. L["LEGACY_MORE"]:format(#row.who - View.NAMES_SHOWN) end
	return text
end

local ERRORS = { off = "LEGACY_ERR_OFF", authority = "LEGACY_ERR_AUTHORITY", guild = "NOT_IN_GUILD",
	demo = "LEGACY_ERR_DEMO", title = "LEGACY_ERR_TITLE", ["text"] = "LEGACY_ERR_TEXT", lines = "LEGACY_ERR_LINES",
	day = "LEGACY_ERR_DAY", who = "LEGACY_ERR_WHO", limit = "LEGACY_ERR_LIMIT", why = "LEGACY_ERR_WHY",
	missing = "LEGACY_ERR_MISSING" }

function View.ErrorText(why)
	local M = G()
	local limits = { title = M.TITLE_MAX, text = M.TEXT_MAX, lines = M.LINES_MAX, who = M.OFFICER_WHO_MAX, limit = M.MAX,
		why = M.WHY_MAX }
	local text = L[ERRORS[why] or "LEGACY_ERR_OTHER"]
	if limits[why] then return text:format(limits[why]) end
	return text
end

function View.CountText(text)
	local body = ns.News.CleanBody(text)
	local n = 1
	for _ in body:gmatch("\n") do n = n + 1 end
	return L["LEGACY_COUNT"]:format(#body, G().TEXT_MAX, n, G().LINES_MAX)
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

-- The data changed: one redraw after the burst, only while the page is visible.
function View:Changed()
	if self.timer or not (self.frame and self.frame:IsVisible()) then return end
	self.timer = true
	local scheduled = ns.Compat.After(View.REFRESH_DELAY, function()
		View.timer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.timer = nil self:Redraw() end
end

local function toTop()
	if View.frame then View.frame.scroll:SetVerticalScroll(0) end
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	toTop()
	self:Redraw()
end

function View:SetFilter(id)
	self.filter = id
	toTop()
	self:Redraw()
end

function View:Open()
	if not (G() and G().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("legacy") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function newCard(f, i)
	local c = f.cards[i]
	if c then return c end
	c = Widgets.Card(f.scroll.page, { fill = "surface-1" })
	local P = View.PAD
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(20, 20)
	c.icon:SetTexture(ns.Assets.textures.icons.path)
	c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P)
	c.title = Widgets.Text(c, "H1", "text-1", "LEFT")
	c.title:SetPoint("TOPLEFT", c, "TOPLEFT", P + 28, -P)
	c.title:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.title:SetWordWrap(false)
	c.date = Widgets.Text(c, "Small", "text-3", "LEFT")
	c.date:SetPoint("TOPLEFT", c, "TOPLEFT", P + 28, -P - 22)
	c.names = Widgets.Text(c, "Small", "text-1", "LEFT")
	c.names:SetJustifyV("TOP")
	c.names:SetWordWrap(true)
	-- the colour codes of the names follow the theme
	Theme.Call(c.names, function() if c.row then c.names:SetText(View.NamesText(c.row)) end end)
	c.body = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.body:SetJustifyV("TOP")
	c.body:SetWordWrap(true)
	c.note = Widgets.Text(c, "Small", "warn", "LEFT")
	c.note:SetWordWrap(true)
	local function button(key, onClick)
		return Widgets.Button(c, { icon = ns.Assets.ActionIcon(key), text = L[key], style = "text", dense = true, onClick = onClick })
	end
	c.edit = button("LEGACY_EDIT", function() View:OpenEdit(c.id) end)
	c.hide = button("LEGACY_HIDE", function() View:OpenHide(c.id) end)
	f.cards[i] = c
	return c
end

-- Fills a card with `row` for a page `width` points wide; returns its height.
local function fillCard(c, row, width)
	local P = View.PAD
	c.id, c.row = row.id, row
	c.icon:SetTexCoord(ns.Assets.IconCoords(View.ICONS[row.kind]))
	Theme.Tint(c.icon, row.hidden and "text-3" or "accent-text")
	say(c.title, escape(row.title), row.hidden and "text-3" or "text-1")
	say(c.date, View.DateText(row))
	local inner = max(120, width - 2 * P - 28)
	local y = P + 40
	-- a block of wrapped text under the last one; returns nothing
	local function place(fs, text, height)
		fs:SetShown(text ~= nil)
		if not text then return end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", c, "TOPLEFT", P + 28, -y)
		fs:SetWidth(inner)
		fs:SetText(text)
		y = y + max(height, fs:GetStringHeight() or 0) + 4
	end
	place(c.names, #row.who > 0 and View.NamesText(row) or nil, 14)
	local _, breaks = row.text:gsub("\n", "")
	place(c.body, row.text ~= "" and escape(row.text) or nil, 15 * (breaks + 1))
	if row.text ~= "" then Theme.Text(c.body, row.hidden and "text-3" or "text-1") end
	local note
	if row.hidden then
		note = row.why and L["LEGACY_HIDDEN_WHY"]:format(escape(row.why)) or L["LEGACY_HIDDEN"]
	end
	place(c.note, note, 14)
	c.edit:SetShown(row.canEdit)
	c.hide:SetShown(row.canHide)
	local last
	for _, b in ipairs({ c.hide, c.edit }) do
		if b:IsShown() then
			b:ClearAllPoints()
			if last then b:SetPoint("RIGHT", last, "LEFT", -4, 0)
			else b:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -4, 4) end
			last = b
		end
	end
	return floor(y + (last and Widgets.HEIGHT.dense + 4 or P - 4) + 0.5)
end

local function drawCards(f, list)
	local width = f.scroll:GetWidth() or 0
	if width < 200 then width = View.WIDTH end
	f.scroll.page:SetWidth(width)
	local y = 0
	for i, row in ipairs(list) do
		local c = newCard(f, i)
		local h = fillCard(c, row, width)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", f.scroll.page, "TOPLEFT", 0, -y)
		c:SetSize(width, h)
		c:Show()
		y = y + h + View.GAP
	end
	for i = #list + 1, #f.cards do
		f.cards[i]:Hide()
		f.cards[i].id, f.cards[i].row = nil, nil
	end
	f.scroll:SetContentHeight(y)
end

local function scroller(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(View.WIDTH, 1)
	scroll:SetScrollChild(page)
	scroll:EnableMouseWheel(true)
	scroll.page, scroll.height = page, 0
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	function scroll:SetContentHeight(h)
		self.height = h
		self.page:SetHeight(max(1, h))
		if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
		local range = max(0, h - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, self:GetVerticalScroll() or 0))
	end
	return scroll
end

function View.build(f)
	View.frame = f
	f.cards = {}
	f.sort = Widgets.SortMenu(f, { label = L["SORT_BY"], memory = "community.legacy", items = {
		{ id = "newest", text = L["LEGACY_SORT_NEWEST"] }, { id = "oldest", text = L["LEGACY_SORT_OLDEST"] } },
		onChange = function()
			toTop()
			View:Redraw()
		end })
	f.sort:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.new = Widgets.Button(f, { icon = ns.Assets.ActionIcon("LEGACY_NEW"), text = L["LEGACY_NEW"], style = "filled", dense = true,
		onClick = function() View:OpenNew() end })
	f.filter = Widgets.ChipRow(f, function(id) View:SetFilter(id) end)
	f.filter:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.filter:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.scroll = scroller(f)
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 8)
	f.status:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.status:SetWordWrap(true)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("history"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - View.CHIPS_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f:SetScript("OnSizeChanged", function() View:Changed() end)
end

function View.refresh(f)
	local M = G()
	local chips = {}
	for _, id in ipairs(M.FILTERS) do chips[#chips + 1] = { id = id, text = L["LEGACY_FILTER_" .. id:upper()] } end
	f.filter:SetItems(chips, View.filter)
	-- the chips take a second line in a narrow window
	local width = f:GetWidth() or 0
	if width < 200 then width = View.WIDTH end
	local shown = {}
	for _, c in ipairs(f.filter.buttons) do if c:IsShown() then shown[#shown + 1] = c end end
	local chipsHeight = max(View.CHIPS_HEIGHT, Widgets.Flow(f.filter, shown, width, View.CHIPS_HEIGHT, 8))
	f.filter:SetHeight(chipsHeight)
	local list = M:List({ filter = View.filter, search = View.search, sort = (f.sort:Get()) })
	View.rows = list
	local officer = ns.Role ~= nil and ns.Role:IsOfficer()
	local full = officer and M:Full()
	local since = M:Since()
	local note = full and L["LEGACY_FULL"]:format(M.MAX)
		or (since and L["LEGACY_SINCE"]:format(ns.Orders.DayText(ns.Timeline.DayOf(since)))) or L["LEGACY_BEFORE"]
	say(f.status, View.error or note, View.error and "err" or (full and "warn" or "text-3"))
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT - chipsHeight - 8)
	f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	drawCards(f, list)
	local empty = #list == 0
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then
		local key = (View.search ~= "" or View.filter ~= "all") and "LEGACY_NO_MATCH" or "LEGACY_EMPTY"
		f.empty:SetText(L[key])
	end
	-- the one filled button: at the top right, or under the empty state
	f.new:SetShown(officer == true)
	f.new:ClearAllPoints()
	if empty and View.search == "" and View.filter == "all" then f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
	else f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("legacy", { label = L["VIEW_LEGACY"], order = 58, dest = "community", search = true,
		visible = function() return G() ~= nil and G().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function()
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
				View:Redraw()
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
				View.error = nil
			end)
			if ns.Roster then f.watching = true ns.Roster:Watch() end
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The "New entry" window (also "Edit entry")
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordLegacyDialog", { width = w, height = View.DIALOG_HEIGHT })
	local card = d.card
	d:SetTitle("")
	local function label(text, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		fs:SetText(text)
		return fs
	end
	local function box(y, width, letters)
		local e = Widgets.EditBox(card, { width = width, dense = true, maxLetters = letters,
			onEnter = function() View:Save() end })
		e:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		return e
	end
	label(L["LEGACY_FIELD_TITLE"], 60)
	d.titleBox = box(78, w - 48, G().TITLE_MAX)
	label(L["LEGACY_FIELD_TEXT"], 122)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -140)
	d.field:SetSize(w - 48, 120)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(G().TEXT_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() d:Close() end)
	edit:SetScript("OnTextChanged", function(self) say(d.count, View.CountText(self:GetText())) end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.count = Widgets.Text(card, "Small", "text-3", "RIGHT")
	d.count:SetPoint("TOPRIGHT", d.field, "BOTTOMRIGHT", 0, -4)
	label(L["LEGACY_FIELD_DAY"], 284)
	d.day = box(302, 140, 10)
	label(L["LEGACY_FIELD_WHO"]:format(G().OFFICER_WHO_MAX), 346)
	d.who = box(364, w - 48, G().OFFICER_WHO_MAX * (G().NAME_MAX + 2))
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("LEGACY_SAVE"), text = L["LEGACY_SAVE"], style = "filled", onClick = function() View:Save() end })
	d.cancel = Widgets.Button(card, { text = L["LEGACY_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	return d
end

local function open(self, rec)
	local M = G()
	if not (M and M.Enabled() and ns.Role and ns.Role:IsOfficer()) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	self.editing = rec and rec.id or nil
	d.title:SetText(L[rec and "LEGACY_EDIT_TITLE" or "LEGACY_NEW_TITLE"])
	d.titleBox:SetText(rec and rec.title or "")
	d.edit:SetText(rec and rec.text or "")
	say(d.count, View.CountText(rec and rec.text or ""))
	d.day:SetText(ns.Orders.DayText(rec and rec.day or ns.Timeline.DayOf(ns.Compat.ServerTime())))
	d.who:SetText(rec and concat(rec.who, ", ") or "")
	say(d.status, L["LEGACY_NEW_HINT"])
	d:Open()
	return d
end

function View:OpenNew() return open(self, nil) end

function View:OpenEdit(id)
	local row = G() and G():Get(id)
	if not (row and row.canEdit) then return nil end
	return open(self, row)
end

-- Writes what the window says. Returns the record, or false and a reason.
function View:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local spec = { title = d.titleBox:GetText(), text = d.edit:GetText(), day = d.day:GetText(), who = d.who:GetText() }
	local rec, why
	if self.editing then rec, why = G():Edit(self.editing, spec)
	else rec, why = G():Add(spec) end
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self.error = nil
	self:Redraw()
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- The "Hide entry" window (officers)
---------------------------------------------------------------------------------------------------------------------
local function buildHide()
	local w = 420
	local d = Widgets.Dialog(UIParent, "AzerothAccordLegacyHideDialog", { width = w, height = 240 })
	local card = d.card
	d:SetTitle(L["LEGACY_HIDE_TITLE"])
	d.hint = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56)
	d.hint:SetWidth(w - 48)
	d.hint:SetWordWrap(true)
	d.why = Widgets.EditBox(card, { width = w - 48, dense = true, maxLetters = G().WHY_MAX,
		placeholder = L["LEGACY_REASON"], onEnter = function() View:ConfirmHide() end })
	d.why:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -120)
	d.status = Widgets.Text(card, "Small", "err", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -162)
	d.ok = Widgets.Button(card, { text = L["LEGACY_CONFIRM"], style = "filled",
		onClick = function() View:ConfirmHide() end })
	d.cancel = Widgets.Button(card, { text = L["LEGACY_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	return d
end

function View:OpenHide(id)
	local row = G() and G():Get(id)
	if not (row and row.canHide) then return nil end
	if not self.hideDialog then self.hideDialog = buildHide() end
	local d = self.hideDialog
	self.hiding = id
	d.hint:SetText(L["LEGACY_HIDE_HINT"]:format(escape(row.title)))
	d.why:SetText("")
	d.status:SetText("")
	d:Open()
	return d
end

function View:ConfirmHide()
	local d = self.hideDialog
	if not (d and self.hiding) then return false, "off" end
	local rec, why = G():Hide(self.hiding, d.why:GetText())
	if not rec then
		d.status:SetText(View.ErrorText(why))
		return false, why
	end
	self.hiding = nil
	d:Close()
	self:Redraw()
	return rec
end

if ns.addon then
	ns.addon.LegacyView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("LEGACY_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.filter, View.error, View.editing, View.hiding = "", "all", nil, nil, nil
			if View.dialog then View.dialog:Close() end
			if View.hideDialog then View.hideDialog:Close() end
			changed()
		end)
	end
end
