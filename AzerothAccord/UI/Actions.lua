-- Actions: the "Action Center" tab and its Inbox page (SPEC-13 §2.4, M9.2). Lua 5.1.
--
-- On top the chips of the providers (All, then one per provider present), under them the table: the mark of the urgency
-- (err now, accent to do, text-3 reminder), what, the detail, who and since when. A click on a row opens the view that
-- resolves it; a row may carry one quick action of its page (issue #490, UI/ActionsQuick.lua), and Done shows only on a
-- local reminder. Above the chips, the card of the login digest (M9.5, SPEC-13 §5.3,
-- Data/Digest.lua) when there is one, and over it the Welcome card of a new member (UI/Onboarding.lua, M12.4). The page Notices (M9.3, SPEC-13 §3.3) lists the history of
-- Data/Notify.lua, the newest first: All or Unread, Mark all read, Clear (two clicks); a click on a notice marks it read
-- and opens its view, and the page's name carries the number of unread ones. Further pages register with View.AddPage.
-- The tab is there only while the switch `actions` is on.
--   View.NoticeRows(filter)     the entries of the page, "all" or "unread"
--   View.NoticeText(e, column)  the text of a cell
--   View.Rows(filter)           the rows of the list, of one provider or of all ("all")
--   View.Chips()                the filter chips: { { id, text } }
--   View.Text(row, column, t)   the text of a cell (plain, tested offline)
--   View.TipLines(row)          the lines of a row's tooltip
--   View:Quick(row)             a press of the row's quick action: "armed", true or false
--   View:Disarm()               takes back the question of a quick action that waits for Confirm
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ActionsView, ns.modules = View, ns.modules or {}
ns.modules.ActionsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring = type, ipairs, tostring

View.PAGER_HEIGHT = 44
View.FILTER_HEIGHT = 44
View.MARK_SIZE = 16          -- the icons of a row: its urgency and its module
View.ACTION_WIDTH = 120      -- the column of the quick action or of Done; a longer label leaves its icon alone
-- The urgency of a row as a shape and a colour (usability pass, 2026-11-30: a dot said it with the colour alone).
View.URGENCY_ICON = { [2] = "warning", [3] = "error" }
-- The modules of the Action Center that the notices have no picture for (UI/Toast.lua has the rest).
View.MODULE_ICONS = { welcome = "checklist", setup = "tune", events = "calendar_month", craft = "handyman", recipes = "menu_book" }

-- The icon of a module of the Action Center or of the notices.
function View.ModuleIcon(id)
	local toast = ns.Toast
	return View.MODULE_ICONS[id] or (toast and (toast.ICONS[id] or toast.FALLBACK_ICON)) or "notifications"
end
View.DIGEST_HEAD = 44          -- the card of the login digest: its title line, each line under it, the gap to the chips
View.DIGEST_LINE = 32
View.DIGEST_GAP = 12
View.URGENCY_TOKEN = { [1] = "text-3", [2] = "accent", [3] = "err" }

View.pages = {}            -- { id, label, order, build(frame, view), refresh(frame, view) }
View.pageId = "inbox"
View.filter = "all"
View.noticeFilter = "all"
View.CONFIRM_SECONDS = 8

local function now() return ns.Compat.ServerTime() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text):gsub("|", "||")) end

function View.AddPage(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	for _, p in ipairs(View.pages) do if p.id == id then return false end end
	def.id = id
	View.pages[#View.pages + 1] = def
	table.sort(View.pages, function(a, b) return (a.order or 100) < (b.order or 100) end)
	return true
end

local function enabled() return ns.Actions ~= nil and ns.Actions.Enabled() end

---------------------------------------------------------------------------------------------------------------------
-- Rows and texts
---------------------------------------------------------------------------------------------------------------------
View.CHIP_LABEL = 14         -- a provider's name longer than this is cut on its chip; the tooltip has it whole

-- The chips of the inbox (issue #801): "All", then only the providers with something waiting now, each with its count, the
-- most first (the providers' own order among equals). The chip of the filter in use stays even when it has emptied, so
-- that the filter does not change under the player's hands.
function View.Chips(selected)
	selected = selected or View.filter
	local counts = {}
	for _, r in ipairs(ns.Actions and ns.Actions:Rows() or {}) do counts[r.provider] = (counts[r.provider] or 0) + 1 end
	local found = {}
	for i, def in ipairs(ns.Actions and ns.Actions:Providers() or {}) do
		local n = counts[def.id] or 0
		if n > 0 or def.id == selected then found[#found + 1] = { def = def, n = n, i = i } end
	end
	table.sort(found, function(a, b)
		if a.n ~= b.n then return a.n > b.n end
		return a.i < b.i
	end)
	local out = { { id = "all", text = L["ACT_ALL"] } }
	for _, f in ipairs(found) do
		local name = f.def.label and L[f.def.label] or f.def.id
		local short = ns.Actions.Cut(name, View.CHIP_LABEL)
		out[#out + 1] = { id = f.def.id, text = f.n > 0 and (short .. " " .. f.n) or short, tip = (short ~= name or f.n > 0) and name or nil }
	end
	return out
end

function View.Rows(filter)
	local out = {}
	for _, r in ipairs(ns.Actions and ns.Actions:Rows() or {}) do
		if filter == nil or filter == "all" or r.provider == filter then out[#out + 1] = r end
	end
	return out
end

function View.UrgencyText(urgency) return L["ACT_URGENCY_" .. tostring(urgency)] end

function View.Text(r, column, t)
	if column == "title" then return escape(r.title) end
	if column == "detail" then return r.detail and escape(r.detail) or "" end
	if column == "who" then return r.who and escape(r.who) or "" end
	if column == "age" then return ns.Provenance.AgeText(math.max(0, (t or now()) - r.time)) end
	return ""
end

function View.TipLines(r)
	local tip = { escape(r.title), { text = View.UrgencyText(r.urgency), token = View.URGENCY_TOKEN[r.urgency] } }
	if r.detail then tip[#tip + 1] = escape(r.detail) end
	if r.who then tip[#tip + 1] = escape(r.who) end
	if r.label then tip[#tip + 1] = { text = L[r.label], token = "text-3" } end
	return tip
end

-- The lines of the card "Since your last session" (SPEC-13 §5.3): { { line, text } }, empty when there is no card.
function View.DigestRows()
	local card = ns.Digest and ns.Digest:Card()
	local out = {}
	for i, line in ipairs(card and card.rows or {}) do out[i] = { line = line, text = ns.Digest.Text(line) } end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Quick actions (issue #490)
---------------------------------------------------------------------------------------------------------------------
local function rowId(r) return r.provider .. "\1" .. r.key end

function View:Disarm()
	local q = self.armedQuick
	self.armedQuick, self.armedRow = nil, nil
	if q and q.disarm then pcall(q.disarm) end
end

-- One press of a row's quick action. A press just after one that was done is not taken: the rows under the mouse have
-- moved, and the second click of a double click would act on the next one.
function View:Quick(row)
	if not (row and row.quick) then return false end
	local t = GetTime()
	if self.quickAt and t - self.quickAt < Widgets.CONFIRM_GUARD then return false end
	if self.armedRow and self.armedRow ~= rowId(row) then self:Disarm() end
	local result = ns.Actions:Quick(row)
	if result == "armed" then
		self.armedQuick, self.armedRow = row.quick, rowId(row)
	else
		self.armedQuick, self.armedRow, self.quickAt = nil, nil, t
	end
	self:Redraw()
	return result
end

-- The lines of the button's tooltip: its name when it shows its icon only, then what it does or what it asks.
function View.QuickTip(row, iconOnly)
	local q = row and row.quick
	if not q then return nil end
	local armed = ns.Actions:Armed(row)
	local tip = {}
	if iconOnly then tip[1] = q.label end   -- the builders give safe texts
	local line = armed and q.ask or (not armed and q.tip) or nil
	if line then tip[#tip + 1] = line end
	return #tip > 0 and tip or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Frames: the Inbox page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title, opts.sortable = id, key and L[key] or "", key ~= nil   -- a column without a title has no sort
		opts.text = opts.text or function(r) return View.Text(r, id) end
		return opts
	end
	return {
		-- the mark and the buttons (a quick action, or Done) are drawn by rowSetup and rowUpdate: their cells stay empty
		col("mark", nil, { width = 48, text = function() return "" end }),
		col("title", "ACT_COL_WHAT", { flex = 3 }),
		col("detail", "ACT_COL_DETAIL", { flex = 2, token = function() return "text-3" end }),
		col("who", "ACT_COL_WHO", { flex = 1 }),
		col("age", "ACT_COL_AGE", { width = 80, mono = true, token = function() return "text-3" end,
			value = function(r) return -r.time end }),
		col("done", nil, { width = View.ACTION_WIDTH, text = function() return "" end }),
	}
end

local function setupRow(self, row)
	row.mark = Widgets.Icon(row, "error", View.MARK_SIZE, "err")   -- the urgency, when there is one
	row.mark:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.module = Widgets.Icon(row, "notifications", View.MARK_SIZE, "text-2")
	row.module:SetPoint("LEFT", row, "LEFT", 28, 0)
	row.done = Widgets.Button(row, { text = L["ACT_DONE"], style = "tonal", height = Widgets.HEIGHT.small, width = 68, onClick = function()
		if row.data then ns.Actions:Dismiss(row.data) end
		self:Redraw()
	end })
	row.done:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.done:Hide()
	row.quick = Widgets.Button(row, { style = "tonal", compact = true, icon = "check", height = Widgets.HEIGHT.small,
		confirm = true, onClick = function()
			if row.data then self:Quick(row.data) end
		end })
	row.quick:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	row.quick:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.quick:Hide()
	Widgets.Tooltip.Attach(row.quick, function(b) return View.QuickTip(row.data, b.iconOnly) end, "LEFT")
	Widgets.Tooltip.Attach(row, function(r) return r.data and View.TipLines(r.data) or nil end, "LEFT")
end

local function updateRow(row, data)
	local urgent = View.URGENCY_ICON[data.urgency]
	row.mark:SetShown(urgent ~= nil)
	if urgent then
		ns.Assets.SetIcon(row.mark, urgent, true)
		Theme.Tint(row.mark, View.URGENCY_TOKEN[data.urgency])
	end
	ns.Assets.SetIcon(row.module, View.ModuleIcon(data.provider))
	local q = data.quick
	-- one button a row: no provider gives both
	row.done:SetShown(data.dismiss ~= nil and q == nil)
	row.quick:SetShown(q ~= nil)
	if not q then return end
	local armed = ns.Actions:Armed(data)
	if q.icon then row.quick:SetIconName(q.icon) end
	row.quick:SetIconOnly(false)
	row.quick:SetLabel(armed and L["CONFIRM_BUTTON"] or q.label)
	-- an armed button always shows its word, so the question is seen
	row.quick:SetIconOnly(not armed and q.icon ~= nil and row.quick:LabelledWidth() > View.ACTION_WIDTH - 8)
end

-- The card of the login digest: each line opens its view, Close takes the card away until the next login.
local function digestCard(f, self)
	local card = Widgets.Card(f)
	card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	card:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	card.title = Widgets.Text(card, "Eyebrow", "text-3")
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -18)
	card.title:SetText(L["DIGEST_TITLE"])
	card.close = Widgets.Button(card, { text = L["DIGEST_CLOSE"], style = "text", height = Widgets.HEIGHT.small, width = 80, onClick = function()
		ns.Digest:Close()
		self:Redraw()
	end })
	card.close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
	card.lines = {}
	card:Hide()
	return card
end

local function digestLine(card, i)
	local row = card.lines[i]
	if row then return row end
	row = CreateFrame("Button", nil, card)
	row:SetHeight(View.DIGEST_LINE)
	local y = -View.DIGEST_HEAD - (i - 1) * View.DIGEST_LINE
	row:SetPoint("TOPLEFT", card, "TOPLEFT", 8, y)
	row:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, y)
	Widgets.RowHover(row)
	row.label = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.label:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.label:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.label:SetWordWrap(false)
	row:SetScript("OnClick", function(r) if r.line then ns.Digest:Open(r.line) end end)
	card.lines[i] = row
	return row
end

-- Fills the card, `top` below the top of the page, and returns the room it takes (0 when there is none).
local function refreshDigest(f, top)
	f.digest:ClearAllPoints()
	f.digest:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.digest:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -top)
	local rows = View.DigestRows()
	for i, r in ipairs(rows) do
		local row = digestLine(f.digest, i)
		row.line = r.line
		row.label:SetText(r.text)
		row:Show()
	end
	for i = #rows + 1, #f.digest.lines do f.digest.lines[i]:Hide() end
	f.digest:SetShown(#rows > 0)
	if #rows == 0 then return 0 end
	local height = View.DIGEST_HEAD + #rows * View.DIGEST_LINE + 8
	f.digest:SetHeight(height)
	return height + View.DIGEST_GAP
end

local function placeInbox(f, top)
	f.chips:ClearAllPoints()
	f.chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.chips:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -top)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top - View.FILTER_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
end

local function buildInbox(f, self)
	f.digest = digestCard(f, self)
	f:SetScript("OnHide", function() self:Disarm() end)
	f.chips = Widgets.ChipRow(f, function(id)
		self:Disarm()
		self.filter = id
		self:Redraw()
	end)
	f.table = Widgets.DataTable(f, columns(), { emptyIcon = "check_circle", emptyText = L["ACT_EMPTY"], rowHeight = 36, memory = "actions.inbox",
		onRowClick = function(r)
			self:Disarm()   -- before the page opens, so that it does not show a question asked here
			ns.Actions:Open(r)
		end, member = function(r) return r.who end,
		rowSetup = function(row) setupRow(self, row) end, rowUpdate = updateRow })
	placeInbox(f, 0)
end

local function refreshInbox(f, self)
	-- the welcome checklist of a new member sits above the digest (M12.4, SPEC-16 §5.3)
	local top = ns.OnboardingView and ns.OnboardingView:InboxCard(f) or 0
	placeInbox(f, top + refreshDigest(f, top))
	local chips, known = View.Chips(self.filter), false
	for _, c in ipairs(chips) do if c.id == self.filter then known = true end end
	if not known then self.filter = "all" end
	f.chips:SetItems(chips, self.filter)
	self.shown = View.Rows(self.filter)
	f.table:SetData(self.shown, true)
end

View.AddPage("inbox", { label = L["ACT_PAGE_INBOX"], order = 10, build = buildInbox, refresh = refreshInbox })

---------------------------------------------------------------------------------------------------------------------
-- The Notices page (SPEC-13 §3.3)
---------------------------------------------------------------------------------------------------------------------
function View.NoticeRows(filter)
	return ns.Notify and ns.Notify:Entries(filter == "unread") or {}
end

function View.NoticeText(e, column, t)
	if column == "module" then
		local def = ns.Notify:Module(e.module)
		return def and L[def.label] or e.module
	end
	-- player text in the arguments was made safe when it was posted: only a line break could still break a row
	if column == "text" then return (ns.Notify.Text(e):gsub("[\r\n]+", " ")) end
	if column == "muted" then return e.muted and L["NOTICE_MUTED"] or "" end
	if column == "age" then return ns.Provenance.AgeText(math.max(0, (t or now()) - e.time)) end
	return ""
end

local function noticeColumns()
	local function col(id, key, opts)
		opts.id, opts.title, opts.sortable = id, key and L[key] or "", key ~= nil
		opts.text = opts.text or function(e) return View.NoticeText(e, id) end
		return opts
	end
	local function third() return "text-3" end
	return {
		col("mark", nil, { width = 28, text = function() return "" end }),
		col("module", "NOTICE_COL_MODULE", { flex = 1, token = third }),
		col("text", "NOTICE_COL_TEXT", { flex = 4, token = function(e) return e.read and "text-3" or "text-1" end }),
		col("muted", nil, { width = 60, token = third }),
		col("age", "NOTICE_COL_AGE", { width = 80, mono = true, token = third, value = function(e) return -e.time end }),
	}
end

local function noticeTip(e)
	local tip = { View.NoticeText(e, "text") }
	if e.muted then tip[#tip + 1] = { text = L["NOTICE_MUTED_TIP"], token = "text-3" } end
	return tip
end

local function disarm(f)
	f.armed = false
	f.clear:SetLabel(L["NOTICE_CLEAR"])
end

-- Clear asks twice: the second click within CONFIRM_SECONDS empties the history.
local function clearClicked(f, self)
	if not f.armed then
		f.armed = true
		f.clear:SetLabel(L["NOTICE_CLEAR_CONFIRM"])
		ns.Compat.After(View.CONFIRM_SECONDS, function() disarm(f) end)
		return
	end
	disarm(f)
	ns.Notify:Clear()
	self:Redraw()
end

local function buildNotices(f, self)
	f.chips = Widgets.ChipRow(f, function(id)
		self.noticeFilter = id
		self:Redraw()
	end)
	f.chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.chips:SetSize(240, Widgets.HEIGHT.small)
	f.clear = Widgets.Button(f, { confirm = true, icon = ns.Assets.ActionIcon("NOTICE_CLEAR"), text = L["NOTICE_CLEAR"], style = "text", dense = true, width = 180,
		onClick = function() clearClicked(f, self) end })
	f.clear:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.markAll = Widgets.Button(f, { icon = ns.Assets.ActionIcon("NOTICE_MARK_ALL"), text = L["NOTICE_MARK_ALL"], style = "tonal", dense = true, width = 180, onClick = function()
		ns.Notify:MarkAllRead()
		self:Redraw()
	end })
	f.markAll:SetPoint("RIGHT", f.clear, "LEFT", -8, 0)
	f.table = Widgets.DataTable(f, noticeColumns(), { emptyIcon = "notifications", emptyText = L["NOTICE_EMPTY"], memory = "actions.notices",
		onRowClick = function(e) ns.Notify:Open(e) self:Redraw() end,
		rowSetup = function(row)
			row.mark = Widgets.Icon(row, "notifications", View.MARK_SIZE, "text-3")   -- the module's picture
			row.mark:SetPoint("LEFT", row, "LEFT", 6, 0)
			Widgets.Tooltip.Attach(row, function(r) return r.data and noticeTip(r.data) or nil end, "LEFT")
			-- switches the kind of this notice off, where its module offers it (Notify:CanMute)
			row.mute = Widgets.IconButton(row, { icon = "notifications_off", dense = true, tooltip = L["NOTICE_MUTE"],
				onClick = function()
					if row.data and ns.Notify:Mute(row.data) then self:Redraw() end
				end })
			row.mute:Hide()
		end,
		rowUpdate = function(row, e)
			-- unread: the filled picture in the accent (the text says it too, in its colour); read: outlined and dim
			ns.Assets.SetIcon(row.mark, View.ModuleIcon(e.module), not e.read)
			Theme.Tint(row.mark, e.read and "text-3" or "accent")
			row.mark:Show()
			row.mute:ClearAllPoints()
			row.mute:SetPoint("LEFT", row.cells.muted, "LEFT", 0, 0)
			row.mute:SetShown(ns.Notify:CanMute(e))
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.FILTER_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
end

local function refreshNotices(f, self)
	f.chips:SetItems({ { id = "all", text = L["ACT_ALL"] }, { id = "unread", text = L["NOTICE_UNREAD"] } }, self.noticeFilter)
	self.shownNotices = View.NoticeRows(self.noticeFilter)
	f.table.empty:SetText(L[self.noticeFilter == "unread" and "NOTICE_EMPTY_UNREAD" or "NOTICE_EMPTY"])
	f.table:SetData(self.shownNotices, true)
	f.markAll:SetEnabled(ns.Notify:Unread() > 0)
	f.clear:SetEnabled(#View.NoticeRows("all") > 0)
end

View.AddPage("notices", { label = L["NOTICE_PAGE"], order = 20, build = buildNotices, refresh = refreshNotices })

-- The counts on the pages' tabs (the shell's row, M13.7): the things to do on the inbox, the unread notices on Notices.
function View.PageBadge(id)
	if id == "notices" then return ns.Notify and ns.Notify:Unread() or 0 end
	if id == "inbox" then return ns.Actions:Count() end
	return 0
end

-- The pages, for the shell's row of tabs.
function View.PageList()
	local list = {}
	for i, p in ipairs(View.pages) do list[i] = { id = p.id, label = p.label } end
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Frames: the view
---------------------------------------------------------------------------------------------------------------------
local function pageOf(id)
	for _, p in ipairs(View.pages) do if p.id == id then return p end end
	return nil
end

function View:ShowPage(id)
	local def = pageOf(id)
	if not def then return false end
	self.pageId = id
	local f = self.frame
	if not f then return true end
	if not f.holders[id] then
		local holder = CreateFrame("Frame", nil, f)
		holder:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		holder:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		f.holders[id] = holder
		def.build(holder, self)
	end
	for pid, holder in pairs(f.holders) do holder:SetShown(pid == id) end
	if ns.Shell then ns.Shell:PageShown("actions", id) end
	self:Redraw()
	return true
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local holder, def = f.holders[self.pageId], pageOf(self.pageId)
	if holder and def then def.refresh(holder, self) end
end

-- While the view is on screen the roster is watched (names) and the ages move on once a minute.
local function watch(f, on)
	if on and not f.ticker then
		if ns.Roster then ns.Roster:Watch() end
		f.ticker = ns.Compat.NewTicker(ns.Actions.TICK, function() View:Redraw() end) or true
	elseif not on and f.ticker then
		if ns.Roster then ns.Roster:Unwatch() end
		if type(f.ticker) == "table" then f.ticker:Cancel() end
		f.ticker = nil
	end
end

function View:Build(f)
	self.frame = f
	f.holders = {}
	f:SetScript("OnShow", function()
		watch(f, true)
		ns.Actions:Refresh()   -- ACT-03: read again when the view opens
		View:Redraw()
	end)
	f:SetScript("OnHide", function()
		View:Disarm()
		watch(f, false)
	end)
	watch(f, true)
	ns.Actions:Refresh()
	self:ShowPage(self.pageId)
end

-- The list changed: the badge, and the table when it is on screen (the events are already collected by Data/Actions.lua).
function View:Changed()
	if ns.Shell then ns.Shell:UpdateBadges() end
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("actions", { label = L["VIEW_ACTIONS"], order = 5, visible = enabled,
		badge = function() return ns.Actions:Count() end, build = function(f) View:Build(f) end,
		pages = View.PageList, page = function() return View.pageId end,
		showPage = function(id) View:ShowPage(id) end, pageBadge = View.PageBadge })
end

if ns.addon then
	ns.addon.ActionsView = View
	-- an item name that arrives late changes the title of a bank row
	ns.EmbedEvents(View)
	pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", function() if ns.Actions then ns.Actions:Changed() end end)
	if ns.Bus then
		ns.Bus:On("ACTIONS_CHANGED", function() View:Changed() end)
		ns.Bus:On("NOTICES_CHANGED", function() View:Changed() end)
		ns.Bus:On("DIGEST_CHANGED", function() View:Changed() end)
		ns.Bus:On("GUILD_CHANGED", function()
			View:Disarm()
			View.filter, View.noticeFilter = "all", "all"
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
-- A line of the login digest: its view, and in the Action Center the page of the line.
ns.Pages.Register("digest", function(view, page)
	if not (ns.Shell and ns.Shell:OpenView(view)) then return false end
	if view == "actions" and ns.ActionsView then ns.ActionsView:ShowPage(page or "inbox") end
	return true
end)
