-- Bank view (SPEC-08 BANK-04, SPEC-04 §2). Lua 5.1.
--
-- The view shows the guild bank as the guild's addons last saw it (Data/Bank.lua: the newest snapshot of each tab that this
-- character's rank may see). It has modes, which are rows of the menu of pages under "Bank" (View.Sections, Shell:DrawMenu,
-- issue #755) or, with the pages at the top, of a menu of its own at the left of the page
-- (Widgets.SideMenu, owner, 2026-11-30; icons only in the guild window and in a narrow page); a mode is { label, icon, order,
-- available() -> bool, badge() -> number, build(frame), refresh(frame) } and later steps add theirs with View.AddMode
-- (logs, donations, requests).
--
-- Tabs    a chip per tab (only the tabs this rank may see), the guild money, how old the tab is and who read it ("seen
--         2 h ago by Bob"), and the tab as the game draws it: 14 columns of 7 slots, an icon and a count, the item tooltip
--         on hover.
-- Requests one row per item over every visible tab: its total, the tabs and counts it is in and a [Request] button that
--         opens the side panel with that item (UI/BankRequestForm.lua); [New request] opens it empty (gold, or an item the
--         bank does not hold). The panel's search box filters by item name, item id or tab name. The name of an item the
--         client has not loaded yet is asked for and the row is filled in when it arrives (GET_ITEM_INFO_RECEIVED). The
--         list of the requests is the Inbox mode (UI/BankRequests.lua).
-- Every list of the modes is a Widgets.DataTable in the mode frame's `table` (docs/specs/ui-style.md §9.9, M13.8).
--
-- View.ItemRows, View.SlotGrid and the text helpers are plain functions (tested offline); the frames only draw them.
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.BankView, ns.modules = View, ns.modules or {}
ns.modules.BankView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min
local concat, sort = table.concat, table.sort

View.ROW_HEIGHT = 36
View.MENU_GAP = 12             -- between the menu of the modes and the card
View.NARROW_WIDTH = 700        -- a page narrower than this shows the menu as icons only
View.REFRESH_DELAY = 0.4
View.COLUMNS, View.ROWS, View.CELL = 14, 7, 34
View.MAX_REQUESTS_PER_REFRESH = 20     -- item names asked for in one redraw

View.CARD_PAD = 14             -- the space between the mode's card and what it holds
View.modes = {}                -- id -> { id, label, order, available, build, refresh, frame }
View.mode = "tabs"
View.tab = nil                 -- the tab shown in the Tabs mode
View.search = ""
View.ICON = 20
View.ASK_WIDTH = 128           -- the column of the [Request] button of an item's row
View.REQUESTS_TOP = 48         -- the explanation and [New request] above the items
View.ALIASES = { items = "requests" }   -- the Items mode became the Requests page (owner, 2026-12-01)

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function now() return ns.Compat and ns.Compat.ServerTime() or 0 end

---------------------------------------------------------------------------------------------------------------------
-- Text helpers
---------------------------------------------------------------------------------------------------------------------
-- 123456 copper -> "12g 34s 56c" (the silver and copper left out when zero, "0c" for nothing).
function View.MoneyText(copper)
	if type(copper) ~= "number" or copper ~= copper then return "?" end
	copper = max(0, floor(copper))
	local g, s, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = L["BANK_GOLD"]:format(g) end
	if s > 0 then parts[#parts + 1] = L["BANK_SILVER"]:format(s) end
	if c > 0 or #parts == 0 then parts[#parts + 1] = L["BANK_COPPER"]:format(c) end
	return concat(parts, " ")
end

-- "seen 2 h ago by Bob" (BANK-03); without a name, without "by".
function View.SeenText(t)
	if type(t) ~= "table" or not t.time then return "" end
	local ago = ns.Shell and ns.Shell.Ago(max(0, now() - t.time)) or "?"
	if t.authorName then return L["BANK_SEEN_BY"]:format(ago, t.authorName) end
	return L["BANK_SEEN"]:format(ago)
end

-- The hyperlink of an item for the tooltip: "item:<id>:<enchant>:<gem1..4>:<suffix>" from the compact variant.
function View.Hyperlink(itemID, variant)
	if type(itemID) ~= "number" then return nil end
	if type(variant) ~= "string" or variant == "" then return "item:" .. itemID end
	return "item:" .. itemID .. ":" .. variant:gsub("_", ":")
end

-- The item as the client knows it now: { name, quality, icon, link }; asks the client for it when it is not loaded.
-- `name` is nil until the item is known.
local asked = {}
function View.ItemInfo(itemID)
	local C = ns.Compat
	if not (C and C.Item) then return {} end
	local info = C.Item.Info(itemID)
	if info then return info end
	if not asked[itemID] then
		asked[itemID] = true
		C.Item.Request(itemID)
	end
	return { icon = C.Item.Icon(itemID) }
end

-- An item name in the colour of its quality (the game's colour, Theme.TextRGB: darker on the light theme, where a common
-- item is text-1), text-1 when the quality is unknown.
function View.PaintQuality(fs, quality)
	local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
	if c then Theme.TextRGB(fs, c.r, c.g, c.b) else Theme.Text(fs, "text-1") end
end

---------------------------------------------------------------------------------------------------------------------
-- Plain functions over the snapshots
---------------------------------------------------------------------------------------------------------------------
-- A snapshot's items as 98 slots: slots[n] = { itemID, count, variant } or nil.
function View.SlotGrid(tab)
	local slots = {}
	if type(tab) == "table" then
		for _, it in ipairs(tab.items or {}) do slots[it.slot] = it end
	end
	return slots
end

-- One row per item over the visible tabs, with its total and where it is:
--   { itemID, name (nil while not loaded), quality, icon, total, tabs = { { tab, name, count }, ... } }
-- opts.search keeps the rows whose item name, item id or tab name contains the text; opts.sort = "name" | "total";
-- opts.unsorted leaves them in the order of the tabs (a table that sorts them itself). `yield` (a job of the executor,
-- M25.2): called between two items.
function View.ItemRows(opts, yield)
	opts = opts or {}
	local Bank = ns.Bank
	if not Bank then return {} end
	local byID, list = {}, {}
	for _, tab in ipairs(Bank:Tabs()) do
		for _, it in ipairs(tab.items) do
			if yield then yield() end
			local row = byID[it.itemID]
			if not row then
				local info = View.ItemInfo(it.itemID)
				row = { itemID = it.itemID, name = info.name, quality = info.quality, icon = info.icon, total = 0, tabs = {}, tabIndex = {} }
				byID[it.itemID] = row
				list[#list + 1] = row
			end
			row.total = row.total + it.count
			local at = row.tabIndex[tab.tab]
			if not at then
				at = { tab = tab.tab, name = tab.name, count = 0 }
				row.tabIndex[tab.tab] = at
				row.tabs[#row.tabs + 1] = at
			end
			at.count = at.count + it.count
		end
	end
	local query = Fold(opts.search)
	local out = {}
	for _, row in ipairs(list) do
		sort(row.tabs, function(a, b) return a.tab < b.tab end)
		local keep = query == "" or Fold(row.name):find(query, 1, true) ~= nil or tostring(row.itemID) == query
		if not keep then
			for _, t in ipairs(row.tabs) do
				if Fold(t.name):find(query, 1, true) then keep = true break end
			end
		end
		if keep then out[#out + 1] = row end
	end
	if opts.unsorted then return out end
	local byTotal = opts.sort == "total"
	sort(out, function(a, b)
		if byTotal and a.total ~= b.total then return a.total > b.total end
		if (a.name == nil) ~= (b.name == nil) then return b.name == nil end   -- names not loaded yet go last
		local c = ns.Normalize.Collate(a.name, b.name)
		if c ~= 0 then return c < 0 end
		return a.itemID < b.itemID
	end)
	return out
end

-- "Tab 1 x20, Tab 2 x3" for the items' rows.
function View.TabsText(row)
	local parts = {}
	for _, t in ipairs(row.tabs) do parts[#parts + 1] = L["BANK_TAB_COUNT"]:format(t.name or L["BANK_TAB_N"]:format(t.tab), t.count) end
	return concat(parts, ", ")
end

---------------------------------------------------------------------------------------------------------------------
-- Modes
---------------------------------------------------------------------------------------------------------------------
function View.AddMode(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	def.id = id
	def.order = def.order or 100
	View.modes[id] = def
	if View.frame then View:Redraw() end
	return true
end

function View:ModeList()
	local list = {}
	for _, m in pairs(self.modes) do
		if m.available == nil or m.available() then list[#list + 1] = m end
	end
	sort(list, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.id < b.id end)
	return list
end

-- Every list starts from its top again (a new mode, a new search).
function View:ResetScroll()
	for _, m in pairs(self.modes) do
		if m.frame and m.frame.table then m.frame.table.offset = 0 end
	end
end

-- The table of the mode shown, or nil.
function View:Table()
	local m = self.modes[self.mode]
	return m and m.frame and m.frame.table or nil
end

function View:SetMode(id)
	id = self.ALIASES[id] or id
	local m = self.modes[id]
	if not m or (m.available and not m.available()) then return false end
	self.mode = id
	self:ResetScroll()
	if self.frame then self:Redraw() end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Tabs mode
---------------------------------------------------------------------------------------------------------------------
local tabs = {}

-- A click on a filled slot opens the request panel with that item and the stack's count, never more than a request may
-- ask for (issue #479). The panel's own checks and refusals apply when the player presses Send.
function View.AskSlot(d)
	local panel, Req = ns.BankRequestForm, ns.BankRequests
	if not (d and panel and Req) then return false end
	local count = max(1, min(d.count or 1, Req:MaxCount("withdraw", d.itemID)))
	return panel:Open({ item = d.itemID, name = View.ItemInfo(d.itemID).name, count = count })
end

local function newSlot(grid, i)
	local col, row = floor((i - 1) / View.ROWS), (i - 1) % View.ROWS
	local b = CreateFrame("Button", nil, grid)
	b:SetSize(View.CELL - 2, View.CELL - 2)
	b:SetPoint("TOPLEFT", grid, "TOPLEFT", col * View.CELL, -row * View.CELL)
	b.bg = Theme.Slice(b, "rr_fill_8", "surface-2", "BACKGROUND")
	b.bg:SetAllPoints(b)
	b.ring = Theme.Slice(b, "rr_ring_8", "border-subtle", "BORDER")
	b.ring:SetAllPoints(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
	b.count = Widgets.Text(b, "MonoSmall", "text-1", "RIGHT", "OVERLAY")
	b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
	-- the game's tooltip of the item, through the one wrapper (#391)
	b:SetScript("OnEnter", function(self)
		local d = self.data
		if d then
			Widgets.Tooltip.Item(self, View.Hyperlink(d.itemID, d.variant) or d.itemID, "ANCHOR_RIGHT",
				{ { text = L["BANK_SLOT_ASK_TIP"], token = "accent-text" } })
		end
	end)
	b:SetScript("OnLeave", function() Widgets.Tooltip.HideItem() end)
	b:SetScript("OnClick", function(self) View.AskSlot(self.data) end)
	-- the hover of a slot: a state layer over the icon (hooked after the scripts above)
	b.over = Widgets.TrackState(b, Widgets.StateLayer(b, "text-1", { shape = "small", layer = "OVERLAY", fade = false }))
	grid.slots[i] = b
	return b
end

function tabs.build(f)
	-- the tabs of the bank: an underline bar would compete with the panel's own tabs, so they are chips
	f.bar = Widgets.ChipRow(f, function(id) View.tab = id; View:Redraw() end)
	f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.info = Widgets.Text(f, "MonoSmall", "text-3", "LEFT")
	f.info:SetPoint("TOPLEFT", f.bar, "BOTTOMLEFT", 0, -8)
	f.prov = Widgets.Provenance(f)   -- who read the tab and how old the picture is (M7.2)
	f.prov:SetPoint("TOPRIGHT", f.bar, "BOTTOMRIGHT", 0, -8)
	f.info:SetPoint("RIGHT", f.prov, "LEFT", -8, 0)
	f.grid = CreateFrame("Frame", nil, f)
	f.grid:SetSize(View.COLUMNS * View.CELL, View.ROWS * View.CELL)
	f.grid:SetPoint("TOPLEFT", f.info, "BOTTOMLEFT", 0, -10)
	f.grid.slots = {}
	for i = 1, View.COLUMNS * View.ROWS do newSlot(f.grid, i) end
	f.message = Widgets.Text(f, "Body", "text-3", "CENTER")
	f.message:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.message:SetWidth(420)
	f.message:SetWordWrap(true)   -- a long text (a translation, LANG-60) goes to the next line
end

-- The tab shown: the chosen one when it is still visible, else the first.
local function chosen(list)
	for _, t in ipairs(list) do if t.tab == View.tab then return t end end
	return list[1]
end

function tabs.refresh(f)
	local Bank = ns.Bank
	local list = Bank and Bank:Tabs() or {}
	if #list == 0 then
		f.bar:Hide(); f.info:Hide(); f.grid:Hide()
		f.message:SetText(L["BANK_EMPTY"])
		f.message:Show()
		return 0
	end
	f.message:Hide(); f.bar:Show(); f.info:Show(); f.grid:Show()
	local current = chosen(list)
	View.tab = current.tab
	local chips = {}
	for i, t in ipairs(list) do chips[i] = { id = t.tab, text = t.name or L["BANK_TAB_N"]:format(t.tab) } end
	f.bar:SetItems(chips, current.tab)
	local money = Bank:Money()
	local line = {}
	if money then line[#line + 1] = L["BANK_MONEY"]:format(View.MoneyText(money.money), View.SeenText(money)) end
	line[#line + 1] = L["BANK_TAB_SEEN"]:format(View.SeenText(current), current.n)
	f.info:SetText(concat(line, "   "))
	f.prov:SetSource({ source = "shared", observedAt = current.time, author = current.author, set = "bank" })
	f.grid:SetAlpha(f.prov:IsDim() and 0.55 or 1)   -- a tab not refreshed for 7 days: the picture is dimmed (SPEC-11 §1.4)
	local slots = View.SlotGrid(current)
	for i = 1, View.COLUMNS * View.ROWS do
		local b, d = f.grid.slots[i], slots[i]
		b.data = d
		if d then
			local info = View.ItemInfo(d.itemID)
			b.icon:SetTexture(info.icon or 134400)
			b.icon:Show()
			b.count:SetText(d.count > 1 and tostring(d.count) or "")
		else
			b.icon:Hide()
			b.count:SetText("")
		end
	end
	return #current.items
end

View.AddMode("tabs", { label = L["BANK_MODE_TABS"], icon = "grid_view", order = 10, build = tabs.build, refresh = tabs.refresh })

---------------------------------------------------------------------------------------------------------------------
-- Requests mode: the items of the bank, each with its [Request] button
---------------------------------------------------------------------------------------------------------------------
local requests = {}

local function form() return ns.BankRequestForm end

local function itemColumns(f)
	return {
		{ id = "item", title = L["BANK_COL_ITEM"], flex = 2, value = function(d) return d.name or "~" end,   -- not loaded: last
			render = function(cell, d, row)
				cell:SetText(d.name or L["BANK_ITEM_LOADING"]:format(d.itemID))
				View.PaintQuality(cell, d.quality)
				local pos = f.table and f.table.pos and f.table.pos[1]
				if pos then
					cell:ClearAllPoints()
					cell:SetWidth(max(pos.w - View.ICON - 16, 1))
					cell:SetPoint("LEFT", row, "LEFT", pos.x + View.ICON + 8, 0)
				end
			end },
		{ id = "total", title = L["BANK_COL_TOTAL"], width = 64, align = "RIGHT", mono = true,
			value = function(d) return d.total end, text = function(d) return tostring(d.total) end,
			token = function() return "accent-text" end },
		{ id = "where", title = L["BANK_COL_WHERE"], flex = 3, text = View.TabsText, token = function() return "text-3" end },
		{ id = "ask", title = "", width = View.ASK_WIDTH, sortable = false, text = function() return "" end },
	}
end

-- The button at the end of an item's row: its icon and its label, the icon alone when the column is too narrow.
local function addAsk(row)
	row.ask = Widgets.Button(row, { text = L["BANKREQ_ASK"], icon = ns.Assets.ActionIcon("BANKREQ_ASK"), style = "tonal",
		compact = true, height = Widgets.HEIGHT.small, onClick = function(self)
			local d = self:GetParent().data
			if d and form() then form():Open({ item = d.itemID, name = d.name }) end
		end })
	row.ask:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	Widgets.Tooltip.Attach(row.ask, function(self)
		local d = self:GetParent().data
		return d and L["BANKREQ_ASK_TIP"]:format(d.name or L["BANK_ITEM_LOADING"]:format(d.itemID)) or nil
	end, "TOP")
end

function requests.build(f)
	f.new = Widgets.Button(f, { text = L["BANKREQ_NEW"], icon = "plus", style = "tonal", dense = true,
		onClick = function() if form() then form():Open() end end })
	f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.explain = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.explain:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -2)
	f.explain:SetPoint("RIGHT", f.new, "LEFT", -12, 0)
	f.explain:SetText(L["BANK_ITEMS_EXPLAIN"])
	f.table = Widgets.DataTable(f, itemColumns(f), { rowHeight = View.ROW_HEIGHT, pool = 14, maxPool = 60,
		memory = "bank.items", sort = { id = "item" }, emptyIcon = "account_balance",
		isSelected = function(d) return form() ~= nil and form():SelectedItem() == d.itemID end,
		rowSetup = function(row)
			addAsk(row)
			row.icon = row:CreateTexture(nil, "ARTWORK")
			row.icon:SetSize(View.ICON, View.ICON)
			row:HookScript("OnEnter", function(self)
				local d = self.data
				if d then Widgets.Tooltip.Item(self, View.Hyperlink(d.itemID) or d.itemID, "ANCHOR_RIGHT") end
			end)
			row:HookScript("OnLeave", function() Widgets.Tooltip.HideItem() end)
		end,
		rowUpdate = function(row, d)
			local pos = f.table.pos and f.table.pos[1]
			row.icon:ClearAllPoints()
			row.icon:SetPoint("LEFT", row, "LEFT", pos and pos.x or 8, 0)
			if d.icon then row.icon:SetTexture(d.icon) row.icon:Show() else row.icon:Hide() end
			local at = f.table.pos and f.table.pos[4]
			local room = at and at.w > 0 and at.w or View.ASK_WIDTH
			row.ask:SetIconOnly(row.ask:LabelledWidth() + 4 > room)
			row.ask:ClearAllPoints()
			row.ask:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.REQUESTS_TOP)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
end

-- The rows in slices before a redraw that follows a change of the data (View:Changed, through the executor).
function requests.prepare(f, yield)
	return { search = View.search, rows = View.ItemRows({ search = View.search, unsorted = f.table.sortId ~= nil }, yield) }
end

function requests.refresh(f, prepared)
	-- the table sorts the rows itself when it has a sort: ItemRows does not sort them twice (M25.2)
	local p = prepared
	local rows = p and p.search == View.search and p.rows or View.ItemRows({ search = View.search, unsorted = f.table.sortId ~= nil })
	f.table:SetEmptyText(View.search ~= "" and L["BANK_NO_MATCH"] or L["BANK_EMPTY"])
	f.table:SetData(rows, true)
	View.rowsShown = f.table:GetData()
	return #rows
end

View.AddMode("requests", { label = L["BANK_MODE_REQUESTS"], icon = "assignment", order = 20, build = requests.build,
	refresh = requests.refresh, prepare = requests.prepare, search = true })

---------------------------------------------------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------------------------------------------------
function View:Build(f)
	self.frame = f
	local menu = Widgets.SideMenu(f, function(id) View:SetMode(id) end)
	menu:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	menu:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.menu = menu
	-- every mode sits in one card of its own colour beside the menu, with room around it (owner, 2026-11-27: the page
	-- read as one mass of text); the modes fill the card's inside, View.CARD_PAD from its edge
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", menu, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	f.body = CreateFrame("Frame", nil, f.card)
	f.body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
	f.body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
	f:SetScript("OnShow", function() View:Redraw() end)
	f:SetScript("OnSizeChanged", function()
		local panel = ns.BankRequestForm
		if panel then panel:Place() end
		View:Layout()
		if panel then panel:Refresh() end
	end)
	self:Redraw()
end

-- The menu shows icons only in the panel inside the guild window and in a narrow page; the card leaves room at its right
-- for the request panel when that stands inside the page.
function View:Layout()
	local f = self.frame
	if not f then return end
	ns.Shell.OwnMenu(f, f.menu, f.card, View.MENU_GAP, View.NARROW_WIDTH)
	local inset = ns.BankRequestForm and ns.BankRequestForm:Inset() or 0
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, 0)
end

-- The modes as rows of a menu, and the open one.
function View:Sections()
	local items = {}
	for i, m in ipairs(self:ModeList()) do items[i] = { id = m.id, text = m.label, icon = m.icon, badge = m.badge and m.badge() or nil } end
	return items, self.ALIASES[self.mode] or self.mode
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local list = self:ModeList()
	self.mode = self.ALIASES[self.mode] or self.mode
	local current = self.modes[self.mode]
	if not current or (current.available and not current.available()) then
		current = list[1]
		self.mode = current and current.id or "tabs"
	end
	local panel = ns.BankRequestForm
	if panel then
		if self.mode ~= "requests" then panel:Hide() else panel:Place() end
	end
	self:Layout()
	if not f.viewsAtSide then f.menu:SetItems(self:Sections()) end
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
		local prepared = current.prepared   -- what a paced redraw read in slices for this mode (redrawJob, M25.2)
		current.prepared = nil
		if current.refresh then current.refresh(current.frame, prepared) end
	end
	if panel then panel:Refresh() end
	ns.Shell:SectionsChanged("bank")
	self.drawn = (self.drawn or 0) + 1
end

function View:Scroll(delta)
	local t = self:Table()
	if not t then return false end
	local before = t.offset
	t:SetOffset(before + delta)
	return t.offset ~= before
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self:ResetScroll()
	if text ~= "" and self.mode == "tabs" and self.modes.requests then self.mode = "requests" end   -- a search looks at the list
	self:Redraw()
end

-- The data changed: one redraw after the burst, only while the view is visible. It is a job of the executor (M25.2,
-- SPEC-28 SYN-53): never in combat, one waiting at a time, the slow part of a mode (`prepare(frame, yield)`: the rows of
-- the Requests page) in slices first.
local function redrawJob(yield)
	if not (View.frame and View.frame:IsVisible()) then return end
	local mode = View.mode
	local m = View.modes[mode]
	local prepared = m and m.prepare and m.frame and m.prepare(m.frame, yield) or nil
	if not (View.frame and View.frame:IsVisible()) then return end
	if m and View.mode == mode then m.prepared = prepared end
	View:Redraw()
end

function View:Changed()
	if self.refreshTimer or not (self.frame and self.frame:IsVisible()) then return end
	self.refreshTimer = true
	local scheduled = ns.Compat and ns.Compat.After(View.REFRESH_DELAY, function()
		View.refreshTimer = nil
		if not (View.frame and View.frame:IsVisible()) then return end
		if ns.Executor then ns.Executor:Run("write", "bank page", redrawJob, { key = "bank.page" })
		else View:Redraw() end
	end)
	if not scheduled then self.refreshTimer = nil self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("bank", {
		label = L["VIEW_BANK"], order = 40, search = true,
		badge = function() return ns.BankInbox and ns.BankInbox.PendingCount() or 0 end,
		build = function(f) View:Build(f) end,
		onSearch = function(text) View:SetSearch(text) end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end,
	})
end

if ns.addon then
	ns.addon.BankView = View
	ns.EmbedEvents(View)
	pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", function() View:Changed() end)
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("STORE_CHANGED", function(set) if set == "bank" then changed() end end)
		ns.Bus:On("BANK_CAPTURED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.search, View.tab, asked = "", nil, {}
			View:ResetScroll()
			if View.frame then View:Redraw() end
		end)
	end
end
