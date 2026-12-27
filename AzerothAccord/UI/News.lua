-- NewsView: the "Announcements" page of the Home destination and its windows (M14.2; SPEC-18 §3.6; ui-style §9.11).
-- Lua 5.1.
-- The announcements are cards, newest first or in the order of the "Sort by" menu (ui-style §9.9), the pinned ones
-- always on top. A card has the pin, the title, a badge New or Updated, the author, the date, when it ends and the text.
-- A writer has New announcement (the one filled button) and, on an own card, Edit and Withdraw (the second click,
-- Confirm, writes it). An officer has Remove on every card (a window with an optional reason) and, under the list, Who
-- can post. An announcement that stays in view READ_AFTER seconds is read; its badge stays until the page is left.
-- Only with the switch "bulletin".
--   View.MetaText(row), View.EndsText(row), View.CountText(body)   plain texts
--   View:Withdraw(id)     first click "armed", second true, or false and a reason
--   View:OpenNew(), View:OpenEdit(id), View:Place()                      the window
--   View:OpenRemove(id), View:ConfirmRemove(), View:ShowWriters(anchor)
--   View:Watch(), View:ReadTick()                                        what is in view becomes read
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.NewsView, ns.modules = View, ns.modules or {}
ns.modules.NewsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, tostring, tonumber, floor, max, min = ipairs, pairs, tostring, tonumber, math.floor, math.max, math.min
local concat = table.concat

View.TOOLBAR_HEIGHT = 40
View.FOOT_HEIGHT = 40        -- "Who can post", officers only
View.GAP = 8                 -- between two cards
View.PAD = 12                -- inside a card
View.WIDTH = 560             -- the text of a card before the page has a width
View.WHEEL_STEP = 40
View.DIALOG_WIDTH, View.DIALOG_HEIGHT = 480, 520
View.WRITERS_WIDTH = 260
View.DAY_CHOICES = { 3, 7, 14, 30 }
View.READ_AFTER = 2          -- seconds in view
View.REFRESH_DELAY = 0.4

View.search = ""
View.armed = nil             -- the id whose Withdraw was clicked once
View.editing = nil           -- the id the window edits (nil: a new one)
View.removing = nil          -- the id the Remove window is about
View.kept = {}               -- id -> "new" | "updated": the badges kept while the page is open
View.seen = {}               -- id -> since when an unread announcement is in view

local function N() return ns.News end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function clock() return ns.Compat.Now() end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local function dateText(t) return ns.Dates.Day(t) end

-- The date it was written, and of the last change of the text.
function View.MetaText(row)
	local parts = { dateText(row.created) }
	if row.edited then parts[#parts + 1] = L["NEWS_EDITED"]:format(dateText(row.edited)) end
	return concat(parts, " · ")
end

function View.EndsText(row)
	if row.daysLeft <= 0 then return L["NEWS_ENDS_TODAY"] end
	if row.daysLeft == 1 then return L["NEWS_ENDS_TOMORROW"] end
	return L["NEWS_ENDS_DAYS"]:format(row.daysLeft)
end

function View.CountText(body)
	local text = N().CleanBody(body)
	local count = 1
	for _ in text:gmatch("\n") do count = count + 1 end
	return L["NEWS_COUNT"]:format(#text, N().BODY_MAX, count, N().LINES_MAX)
end

local ERRORS = { authority = "NEWS_ERR_AUTHORITY", guild = "NOT_IN_GUILD", title = "NEWS_ERR_TITLE", body = "NEWS_ERR_BODY",
	lines = "NEWS_ERR_LINES", days = "NEWS_ERR_DAYS", limit = "NEWS_ERR_LIMIT", rate = "NEWS_ERR_RATE",
	why = "NEWS_ERR_WHY", missing = "NEWS_ERR_MISSING", rank = "NEWS_ERR_RANK" }

function View.ErrorText(why)
	local M = N()
	local limits = { title = M.TITLE_MAX, body = M.BODY_MAX, lines = M.LINES_MAX, days = M.MAX_DAYS, limit = M.MAX_OPEN,
		why = M.WHY_MAX }
	local text = L[ERRORS[why] or "NEWS_ERR_OTHER"]
	if limits[why] then return text:format(limits[why]) end
	return text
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

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	if self.frame then self.frame.scroll:SetVerticalScroll(0) end
	self:Redraw()
end

-- Withdraw: the first click asks (the button says Confirm), the second one writes it.
function View:Withdraw(id)
	if self.armed ~= id then
		self.armed, self.error = id, nil
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local rec, why = N():Withdraw(id)
	self.error = not rec and View.ErrorText(why) or nil
	self:Redraw()
	if not rec then return false, why end
	return true
end

function View:Open()
	if not (N() and N().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("news") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- Read: what stays in view
---------------------------------------------------------------------------------------------------------------------
-- The ids of the unread cards inside the part of the list on screen.
local function inView(f)
	local out = {}
	if not (f and f:IsVisible()) then return out end
	local scroll = f.scroll
	local top, height = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
	for _, card in ipairs(f.cards) do
		if card:IsShown() and card.id and card.unread then
			-- at least half of the card, or the card fills the view
			local seen = height > 0 and (min(top + height, card.y + card.h) - max(top, card.y)) or card.h
			if seen >= min(card.h / 2, height > 0 and height / 2 or card.h) then out[card.id] = true end
		end
	end
	return out
end

local function arm()
	if View.reading or not next(View.seen) then return end
	View.reading = true
	if not ns.Compat.After(View.READ_AFTER, function() View:ReadTick() end) then View.reading = false end
end

function View:Watch()
	local visible = inView(self.frame)
	for id in pairs(self.seen) do
		if not visible[id] then self.seen[id] = nil end
	end
	for id in pairs(visible) do
		if not self.seen[id] then self.seen[id] = clock() end
	end
	arm()
end

function View:ReadTick()
	self.reading = false
	local visible, t = inView(self.frame), clock()
	local due = {}
	for id, since in pairs(self.seen) do
		if not visible[id] then self.seen[id] = nil
		elseif t - since >= View.READ_AFTER - 0.05 then due[#due + 1] = id end
	end
	for _, id in ipairs(due) do
		self.seen[id] = nil
		N():MarkRead(id)
	end
	arm()
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function newCard(f, i)
	local c = f.cards[i]
	if c then return c end
	c = Widgets.Card(f.scroll.page, { fill = "surface-1" })
	local P = View.PAD
	c.pin = c:CreateTexture(nil, "ARTWORK")
	c.pin:SetSize(16, 16)
	c.pin:SetTexture(ns.Assets.textures.icons.path)
	c.pin:SetTexCoord(ns.Assets.IconCoords("push_pin"))
	c.pin:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P)
	Theme.Tint(c.pin, "accent-text")
	c.title = Widgets.Text(c, "H1", "text-1", "LEFT")
	c.title:SetWordWrap(false)
	c.badge = Widgets.Badge(c, "", "accent")
	c.name = Widgets.Text(c, "Small", "text-2", "LEFT")
	c.name:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 22)
	c.meta = Widgets.Text(c, "Small", "text-3", "LEFT")
	c.meta:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
	c.meta:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	c.meta:SetWordWrap(false)
	c.body = Widgets.Text(c, "Body", "text-1", "LEFT")
	c.body:SetPoint("TOPLEFT", c, "TOPLEFT", P, -P - 44)
	c.body:SetJustifyV("TOP")
	c.body:SetWordWrap(true)
	c.note = Widgets.Text(c, "Small", "warn", "LEFT")
	c.note:SetWordWrap(true)
	local function button(key, onClick)
		return Widgets.Button(c, { icon = ns.Assets.ActionIcon(key), text = L[key], style = "text", dense = true, onClick = onClick })
	end
	c.edit = button("NEWS_EDIT", function() View:OpenEdit(c.id) end)
	c.withdraw = button("NEWS_WITHDRAW", function() View:Withdraw(c.id) end)
	c.remove = button("NEWS_REMOVE", function() View:OpenRemove(c.id) end)
	f.cards[i] = c
	return c
end

-- Fills a card with `row` for a page `width` points wide; returns its height.
local function fillCard(c, row, width)
	local P = View.PAD
	c.id, c.row = row.id, row
	c.unread = row.state ~= nil
	if row.state then View.kept[row.id] = row.state end
	local mark = View.kept[row.id]
	c.pin:SetShown(row.pinned)
	c.title:ClearAllPoints()
	c.title:SetPoint("TOPLEFT", c, "TOPLEFT", row.pinned and P + 22 or P, -P)
	say(c.title, escape(row.title), row.removed and "text-3" or "text-1")
	c.badge:SetShown(mark ~= nil)
	if mark then
		c.badge:SetBadge(L[mark == "new" and "NEWS_BADGE_NEW" or "NEWS_BADGE_UPDATED"], "accent")
		c.badge:ClearAllPoints()
		c.badge:SetPoint("TOPRIGHT", c, "TOPRIGHT", -P, -P)
		c.title:SetPoint("RIGHT", c.badge, "LEFT", -8, 0)
	else
		c.title:SetPoint("RIGHT", c, "RIGHT", -P, 0)
	end
	c.name:SetText(escape(row.name))
	if row.gone or not row.classFile then Theme.Text(c.name, row.gone and "text-3" or "text-2")
	else Widgets.PaintName(c.name, row.classFile) end
	say(c.meta, View.MetaText(row) .. " · " .. View.EndsText(row))
	local inner = max(120, width - 2 * P)
	c.body:SetWidth(inner)
	say(c.body, escape(row.body), row.removed and "text-3" or "text-1")
	local _, breaks = row.body:gsub("\n", "")
	local bodyH = row.body == "" and 0 or max(c.body:GetStringHeight() or 0, 15 * (breaks + 1))
	local y = P + 44 + bodyH
	c.note:SetShown(row.removed)
	if row.removed then
		c.note:ClearAllPoints()
		c.note:SetPoint("TOPLEFT", c, "TOPLEFT", P, -y - 6)
		c.note:SetWidth(inner)
		c.note:SetText(row.why and L["NEWS_REMOVED_WHY"]:format(escape(row.why)) or L["NEWS_REMOVED"])
		y = y + 6 + max(14, c.note:GetStringHeight() or 0)
	end
	c.edit:SetShown(row.canEdit)
	c.withdraw:SetShown(row.canWithdraw)
	c.withdraw:SetLabel(L[View.armed == row.id and "NEWS_CONFIRM" or "NEWS_WITHDRAW"])
	c.remove:SetShown(row.canRemove)
	local last
	for _, b in ipairs({ c.remove, c.withdraw, c.edit }) do
		if b:IsShown() then
			b:ClearAllPoints()
			if last then b:SetPoint("RIGHT", last, "LEFT", -4, 0)
			else b:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -4, 4) end
			last = b
		end
	end
	return floor(y + (last and Widgets.HEIGHT.dense + 8 or P) + 0.5)
end

local function drawCards(f, list)
	local width = f.scroll:GetWidth() or 0
	if width < 200 then width = View.WIDTH end
	f.scroll.page:SetWidth(width)
	local y = 0
	for i, row in ipairs(list) do
		local c = newCard(f, i)
		local h = fillCard(c, row, width)
		c.y, c.h = y, h
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", f.scroll.page, "TOPLEFT", 0, -y)
		c:SetSize(width, h)
		c:Show()
		y = y + h + View.GAP
	end
	for i = #list + 1, #f.cards do
		f.cards[i]:Hide()
		f.cards[i].id = nil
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
	function scroll:ScrollTo(y)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, y)))
		View:Watch()
	end
	scroll:SetScript("OnMouseWheel", function(self, delta)
		self:ScrollTo((self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)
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

-- The officers' choice of the ranks that write besides them.
local function toggleRank(index)
	local set = {}
	for _, r in ipairs(N():ChosenRanks()) do
		if N():RankStillValid(r) then set[r.i] = true end
	end
	set[index] = not set[index] or nil
	local list = {}
	for i = 1, 9 do if set[i] then list[#list + 1] = i end end
	local rec, why = N():SetWriters(list)
	if not rec and ns.addon then ns.addon:Print(View.ErrorText(why)) end
end

function View:ShowWriters(anchor)
	if not (N() and N().Enabled() and ns.Role and ns.Role:IsOfficer()) then return false end
	local chosen = {}
	for _, r in ipairs(N():ChosenRanks()) do
		if N():RankStillValid(r) then chosen[r.i] = true end
	end
	local items = { { text = L["NEWS_WRITERS_HEADER"], header = true } }
	for _, rank in ipairs(ns.Compat.Guild.Ranks()) do
		local i = rank.index
		if i >= 1 and i <= 9 then
			if ns.Compat.Guild.RankIsOfficer(i) then
				items[#items + 1] = { text = L["NEWS_WRITERS_OFFICER"]:format(rank.name), header = true }
			else
				items[#items + 1] = { text = rank.name, checked = chosen[i] == true, keepOpen = true, rank = i,
					onClick = function() toggleRank(i) end }
			end
		end
	end
	Widgets.Menu.Show(anchor, items, View.WRITERS_WIDTH)
	return items
end

function View.build(f)
	View.frame = f
	f.cards = {}
	f.sort = Widgets.SortMenu(f, { label = L["SORT_BY"], memory = "home.news", items = {
		{ id = "newest", text = L["NEWS_SORT_NEWEST"] }, { id = "expires", text = L["NEWS_SORT_EXPIRES"] },
		{ id = "author", text = L["NEWS_SORT_AUTHOR"] } },
		onChange = function()
			f.scroll:SetVerticalScroll(0)
			View:Redraw()
		end })
	f.sort:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.new = Widgets.Button(f, { icon = ns.Assets.ActionIcon("NEWS_NEW"), text = L["NEWS_NEW"], style = "filled", dense = true, onClick = function() View:OpenNew() end })
	f.markAll = Widgets.Button(f, { icon = ns.Assets.ActionIcon("NEWS_MARK_ALL"), text = L["NEWS_MARK_ALL"], style = "outlined", dense = true, onClick = function()
		View.kept = {}
		N():MarkAllRead()
		View:Redraw()
	end })
	f.scroll = scroller(f)
	f.status = Widgets.Text(f, "Small", "err", "LEFT")
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 12)
	f.writers = Widgets.Button(f, { icon = ns.Assets.ActionIcon("NEWS_WRITERS"), text = L["NEWS_WRITERS"], style = "text", dense = true,
		onClick = function() View:ShowWriters(f.writers) end })
	f.writers:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 4)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("campaign"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - 32)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f:SetScript("OnSizeChanged", function() View:Changed() end)
end

function View.refresh(f)
	local M = N()
	local list = M:List({ search = View.search, sort = (f.sort:Get()), desc = select(2, f.sort:Get()) })
	View.rows = list
	local writer, officer = M.CanWrite(), ns.Role ~= nil and ns.Role:IsOfficer()
	local armed = false
	for _, row in ipairs(list) do if row.id == View.armed and row.canWithdraw then armed = true end end
	if not armed then View.armed = nil end
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, (officer or View.error) and View.FOOT_HEIGHT or 0)
	drawCards(f, list)
	local empty = #list == 0
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then
		f.empty:SetText(L[View.search ~= "" and "NEWS_NO_MATCH" or (writer and "NEWS_EMPTY_WRITER" or "NEWS_EMPTY")])
	end
	-- the one filled button: at the top right, or under the empty state
	f.new:SetShown(writer)
	f.new:ClearAllPoints()
	local middle = empty and View.search == ""
	if middle then f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
	else f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) end
	local unread = false
	for _, row in ipairs(list) do if row.state then unread = true end end
	f.markAll:SetShown(unread)
	f.markAll:ClearAllPoints()
	if writer and not middle then f.markAll:SetPoint("RIGHT", f.new, "LEFT", -8, 0)
	else f.markAll:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) end
	f.writers:SetShown(officer == true)
	say(f.status, View.error or "", "err")
	View.drawn = (View.drawn or 0) + 1
	View:Watch()
end

if ns.Shell then
	ns.Shell:RegisterView("news", { label = L["VIEW_NEWS"], order = 6, dest = "home", search = true,
		visible = function() return N() ~= nil and N().Enabled() end,
		badge = function() return N() and N().Enabled() and N():NewCount() or 0 end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function()
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
				View:Redraw()
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
				View.kept, View.seen, View.armed, View.error = {}, {}, nil, nil
			end)
			if ns.Roster then f.watching = true ns.Roster:Watch() end
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The "New announcement" window (also "Edit announcement")
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w = View.DIALOG_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordNewsDialog", { width = w, height = View.DIALOG_HEIGHT })
	local card = d.card
	d:SetTitle("")
	local function label(key, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -y)
		fs:SetText(L[key])
		return fs
	end
	label("NEWS_FIELD_TITLE", 60)
	d.titleBox = Widgets.EditBox(card, { width = w - 48, dense = true, maxBytes = N().TITLE_MAX })
	d.titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -78)
	label("NEWS_FIELD_BODY", 122)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -140)
	d.field:SetSize(w - 48, 150)
	local scroll = CreateFrame("ScrollFrame", nil, d.field)
	scroll:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	scroll:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(N().BODY_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetWidth(w - 68)
	edit:SetHeight(134)
	scroll:SetScrollChild(edit)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() d:Close() end)
	edit:SetScript("OnTextChanged", function(self) say(d.count, View.CountText(self:GetText())) end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.count = Widgets.Text(card, "Small", "text-3", "RIGHT")
	d.count:SetPoint("TOPRIGHT", d.field, "BOTTOMRIGHT", 0, -4)
	d.pin = Widgets.Switch(card, {})
	d.pin:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -314)
	d.pinLabel = Widgets.Text(card, "Body", "text-1", "LEFT")
	d.pinLabel:SetPoint("LEFT", d.pin, "RIGHT", 12, 0)
	d.pinLabel:SetText(L["NEWS_FIELD_PIN"])
	local pinHint = Widgets.Text(card, "Small", "text-3", "LEFT")
	pinHint:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -350)
	pinHint:SetText(L["NEWS_PIN_HINT"]:format(N().MAX_PINNED))
	label("NEWS_FIELD_ENDS", 376)
	local choices = {}
	for _, days in ipairs(View.DAY_CHOICES) do
		choices[#choices + 1] = { id = tostring(days), text = L["NEWS_DAYS_CHOICE"]:format(days) }
	end
	choices[#choices + 1] = { id = "other", text = L["NEWS_DAYS_OTHER"] }
	d.ends = Widgets.Segmented(card, choices, function(id) View:EndsChanged(id) end)
	d.ends:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -394)
	d.days = Widgets.EditBox(card, { width = 56, dense = true, maxLetters = 2 })
	d.days:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -432)
	d.daysHint = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.daysHint:SetPoint("LEFT", d.days, "RIGHT", 8, 0)
	d.daysHint:SetText(L["NEWS_DAYS_HINT"]:format(N().MAX_DAYS))
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 70)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { text = L["NEWS_POST"], style = "filled", onClick = function() View:Place() end })
	d.cancel = Widgets.Button(card, { text = L["NEWS_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.titleBox, d.edit, d.days }, d.ok)
	return d
end

-- "Other" shows the field of the days.
function View:EndsChanged(id)
	local d = self.dialog
	if not d then return end
	d.days:SetShown(id == "other")
	d.daysHint:SetShown(id == "other")
end

local function open(self, row)
	local M = N()
	if not (M and M.Enabled() and M.CanWrite()) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	self.editing = row and row.id or nil
	d.title:SetText(L[row and "NEWS_EDIT_TITLE" or "NEWS_NEW_TITLE"])
	d.titleBox:SetText(row and row.title or "")
	d.edit:SetText(row and row.body or "")
	say(d.count, View.CountText(row and row.body or ""))
	d.pin:SetOn(row and row.pin or false, true)
	-- an edit keeps the end unless another is chosen
	local choice = row and "other" or tostring(M.DAYS)
	d.ends:Select(choice)
	d.days:SetText(row and tostring(max(0, row.daysLeft)) or "")
	self:EndsChanged(choice)
	d.ok:SetLabel(L[row and "NEWS_SAVE" or "NEWS_POST"])
	say(d.status, L["NEWS_NEW_HINT"])
	d:Open()
	return d
end

function View:OpenNew() return open(self, nil) end

function View:OpenEdit(id)
	local row = N() and N():Get(id)
	if not (row and row.canEdit) then return nil end
	return open(self, row)
end

-- Writes what the window says. Returns the record, or false and a reason.
function View:Place()
	local d = self.dialog
	if not d then return false, "off" end
	local choice = d.ends:Active()
	local days = choice == "other" and (tonumber(d.days:GetText()) or -1) or tonumber(choice)
	local spec = { title = d.titleBox:GetText(), body = d.edit:GetText(), pin = d.pin:IsOn(), days = days }
	local rec, why
	if self.editing then rec, why = N():Edit(self.editing, spec)
	else rec, why = N():Post(spec) end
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
-- The "Remove" window (officers)
---------------------------------------------------------------------------------------------------------------------
local function buildRemove()
	local w = 420
	local d = Widgets.Dialog(UIParent, "AzerothAccordNewsRemoveDialog", { width = w, height = 240 })
	local card = d.card
	d:SetTitle(L["NEWS_REMOVE_TITLE"])
	d.hint = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -56)
	d.hint:SetWidth(w - 48)
	d.hint:SetWordWrap(true)
	d.why = Widgets.EditBox(card, { width = w - 48, dense = true, maxBytes = N().WHY_MAX, placeholder = L["NEWS_REASON"] })
	d.why:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -120)
	d.status = Widgets.Text(card, "Small", "err", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -162)
	d.ok = Widgets.Button(card, { text = L["NEWS_CONFIRM"], style = "filled", onClick = function() View:ConfirmRemove() end })
	d.cancel = Widgets.Button(card, { text = L["NEWS_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.why }, d.ok)
	return d
end

function View:OpenRemove(id)
	local row = N() and N():Get(id)
	if not (row and row.canRemove) then return nil end
	if not self.removeDialog then self.removeDialog = buildRemove() end
	local d = self.removeDialog
	self.removing = id
	d.hint:SetText(L["NEWS_REMOVE_HINT"]:format(escape(row.title)))
	d.why:SetText("")
	d.status:SetText("")
	d:Open()
	return d
end

function View:ConfirmRemove()
	local d = self.removeDialog
	if not (d and self.removing) then return false, "off" end
	local rec, why = N():Remove(self.removing, d.why:GetText())
	if not rec then
		d.status:SetText(View.ErrorText(why))
		return false, why
	end
	self.removing = nil
	d:Close()
	self:Redraw()
	return rec
end

if ns.addon then
	ns.addon.NewsView = View
	if ns.Bus then
		local function changed()
			View:Changed()
			if N() and N().Enabled() and ns.Shell then ns.Shell:UpdateBadges() end
		end
		ns.Bus:On("NEWS_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.armed, View.error, View.editing, View.removing = "", nil, nil, nil, nil
			View.kept, View.seen = {}, {}
			if View.dialog then View.dialog:Close() end
			if View.removeDialog then View.removeDialog:Close() end
			changed()
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("news", function() if ns.NewsView then ns.NewsView:Open() end end)
