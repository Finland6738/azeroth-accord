-- Bank log, donations and money modes of the Bank view (SPEC-08 BANK-10..BANK-12, SPEC-04 §2). Lua 5.1.
--
-- Log        the merged log (Data/BankLog.lua): when, which tab, who, what; newest first. The panel search filters by name or
--            item name.
-- Donations  the deposits of money and items per account (BANK-11) over 30 days, 365 days or all the entries held, sorted by
--            gold or by items. Visible to every member (SPEC-10 Q5 proposal: BankLog.DONATIONS_VISIBLE_TO). What waits for
--            a second witness (SPEC-33 §6) is written under the amounts; the players whose deposits all wait come last, with
--            no place.
-- Money      the guild's money over the last 30 or 90 days as bars (BANK-12), from the money records that reached this client.
--
-- Rows are plain functions (LogRows, DonationRows, tested offline); the frames only draw them.
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Mode = {}
ns.BankLogView, ns.modules = Mode, ns.modules or {}
ns.modules.BankLogView = Mode

local View = ns.BankView
if not View then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min
local concat = table.concat

Mode.window = "d30"
Mode.sort = "gold"
Mode.days = 30

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function now() return ns.Compat and ns.Compat.ServerTime() or 0 end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
-- The text of a kind of entry ("deposit" -> "Deposit"); a kind the addon does not know is shown as the game gave it.
function Mode.KindText(kind)
	local key = "BANKLOG_KIND_" .. tostring(kind):upper()
	return L[key] ~= key and L[key] or tostring(kind)
end

-- The texts of a row of the log are made when they are first read (M25.2): a table draws the rows it shows, and a merged
-- log of a guild where many read the bank holds thousands of entries (the owner's Bank page took up to 113 ms and 9 MB
-- a redraw). Nor is an item the page does not show asked of the client.
local function detailOf(row)
	local Log = ns.BankLog
	if Log and row.tab == Log.MONEY_TAB then return View.MoneyText(row.count) end
	local info = View.ItemInfo(row.itemID)
	return (info.name or L["BANK_ITEM_LOADING"]:format(row.itemID)) .. (row.count > 1 and (" x" .. row.count) or "")
end
local LAZY = {
	when = function(row) return ns.Shell and ns.Shell.Ago(max(0, now() - row.t)) or "" end,
	text = function(row) return Mode.KindText(row.kind) end,
	detail = detailOf,
	seen = function(row) return ns.BankLog.SeenBy(row) end,   -- #521: how many guildmates' clients saw it, and which
}
local lazyRow = { __index = function(row, key)
	local make = LAZY[key]
	if not make then return nil end
	local v = make(row)
	rawset(row, key, v)
	return v
end }

-- The merged log as rows: { when (text), tab, tabName, name, kind, text, detail, t, itemID, count, by (the guildmates
-- whose records have the entry, #521) }. opts.search filters
-- by name, item name or kind text. `yield` (a job of the executor, M25.2): called between two entries.
function Mode.LogRows(opts, yield)
	opts = opts or {}
	local Log, Bank = ns.BankLog, ns.Bank
	if not (Log and Bank) then return {} end
	local tabNames = {}
	for _, t in ipairs(Bank:Tabs()) do tabNames[t.tab] = t.name end
	local query = Fold(opts.search)
	local out = {}
	for _, e in ipairs(Log:Entries()) do
		if yield then yield() end
		local row = setmetatable({ t = e.t, tab = e.tab, name = e.name, kind = e.kind, itemID = e.itemID, count = e.count, by = e.by,
			tabName = e.tab == Log.MONEY_TAB and L["BANKLOG_MONEY"] or (tabNames[e.tab] or L["BANK_TAB_N"]:format(e.tab)) }, lazyRow)
		if query == "" or Fold(e.name):find(query, 1, true) or Fold(row.detail):find(query, 1, true)
			or Fold(row.text):find(query, 1, true) then
			out[#out + 1] = row
		end
	end
	return out
end

-- Whether an officer's sight is enough on this screen (SPEC-33 §6, SPEC-10 Q450): the money log reaches everybody, an
-- item log that an officer read goes to officers only, so a member is not told that an officer is enough for items.
local function officerShown(items)
	return not items or (ns.Role ~= nil and ns.Role:IsOfficer())
end

-- The tooltip of a row (#521): how many guildmates saw the entry and which ones, at most SEEN_NAMES; and, for one only, that
-- this is normal, and for a deposit that waits (SPEC-33 §6) what makes it count. Nothing that accuses: it counts the
-- clients whose log this client holds.
Mode.SEEN_NAMES = 8
function Mode.SeenTip(row)
	local seen = row.seen
	if not seen or seen.n == 0 then return nil end
	local tip = { L["BANKLOG_SEEN_N"]:format(seen.n) }
	for i = 1, min(#seen.names, Mode.SEEN_NAMES) do tip[#tip + 1] = { text = seen.names[i], token = "text-2" } end
	local rest = max(0, #seen.names - Mode.SEEN_NAMES) + seen.more
	if rest > 0 then tip[#tip + 1] = { text = L["BANKLOG_SEEN_MORE"]:format(rest), token = "text-2" } end
	if seen.n == 1 then
		tip[#tip + 1] = { text = L["BANKLOG_SEEN_ONE_NOTE"], token = "text-3" }
		if row.kind == "deposit" and row.count > 0 and not ns.BankLog:DepositCounter()(row) then
			local key = officerShown(row.tab ~= ns.BankLog.MONEY_TAB) and "BANKLOG_SEEN_ONE_WAITS" or "BANKLOG_SEEN_ONE_WAITS_MEMBER"
			tip[#tip + 1] = { text = L[key], token = "text-2" }
		end
	end
	return tip
end

-- The ranked players, then those whose deposits all wait (SPEC-33 §6): the second have no place.
function Mode.DonationRows()
	local Log = ns.BankLog
	if not (Log and Log.DonationsVisible()) then return {} end
	local rows, waiting = Log:Donations({ window = Mode.window, sort = Mode.sort })
	for _, d in ipairs(waiting) do rows[#rows + 1] = d end
	return rows
end

-- A player with something that counts (the others wait, all of it).
local function counted(d) return d.deposits > 0 end

-- The tooltip of a donor with something that waits, or nil.
function Mode.WaitingTip(d)
	if d.waitingDeposits == 0 then return nil end
	local key = officerShown(d.waitingItems > 0) and "BANKLOG_WAITING_TIP" or "BANKLOG_WAITING_TIP_MEMBER"
	return { d.name, { text = L[key], token = "text-2" } }
end

---------------------------------------------------------------------------------------------------------------------
-- A list mode: a Widgets.DataTable (docs/specs/ui-style.md §9.9, M13.8)
---------------------------------------------------------------------------------------------------------------------
-- def = { columns (of the table), rows() -> list, empty() -> text, sort = { id, desc } (the first order), memory,
--   toolbar(frame) -> the table's top, beforeRefresh(frame, rows), prepare(sorted), onSorted(id, desc), rowTip(data),
--   rowSetup(row), rowUpdate(row, data, table) }
local function listMode(def)
	local mode = { def = def }   -- reachable from ns: the column titles read at load are rewritten for the language (SPEC-27 Q244)
	Mode.lists = Mode.lists or {}
	Mode.lists[#Mode.lists + 1] = def

	function mode.build(f)
		local top = 4
		if def.toolbar then top = def.toolbar(f) end
		f.table = Widgets.DataTable(f, def.columns, { rowHeight = View.ROW_HEIGHT, pool = 14, maxPool = 60,
			sort = def.sort, memory = def.memory, prepare = def.prepare, rowTip = def.rowTip, onSorted = def.onSorted, emptyIcon = def.icon,
			rowSetup = def.rowSetup,
			rowUpdate = def.rowUpdate and function(row, d) def.rowUpdate(row, d, f.table) end,
			member = function(d) return d.name end })   -- the three lists name who (review U-06)
		f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
		f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	end

	-- the rows in slices before a redraw that follows a change of the data (View:Changed, through the executor)
	function mode.prepare(f, yield)
		return { search = View.search, rows = def.rows(yield) }
	end

	function mode.refresh(f, prepared)
		local rows = prepared and prepared.search == View.search and prepared.rows or def.rows()
		if def.beforeRefresh then def.beforeRefresh(f, rows) end
		f.table:SetEmptyText(def.empty())
		f.table:SetData(rows, true)
		View.rowsShown = f.table:GetData()
		return #rows
	end
	return mode
end

local function field(key) return function(d) return d[key] end end
local function muted() return "text-3" end

---------------------------------------------------------------------------------------------------------------------
-- Log
---------------------------------------------------------------------------------------------------------------------
local logMode = listMode({
	columns = {
		{ id = "when", title = L["BANKLOG_COL_WHEN"], width = 96, mono = true, text = field("when"), token = muted,
			value = field("t") },
		{ id = "tab", title = L["BANKLOG_COL_TAB"], width = 110, text = field("tabName"), token = muted },
		{ id = "name", title = L["BANKLOG_COL_WHO"], width = 150, text = field("name") },
		{ id = "kind", title = L["BANKLOG_COL_WHAT"], width = 110, text = field("text"),
			token = function(d) return d.kind == "withdraw" and "err" or (d.kind == "deposit" and "ok" or "text-3") end },
		{ id = "detail", title = L["BANKLOG_COL_DETAIL"], flex = 1, text = field("detail"),
			token = function() return "text-2" end },
		-- who saw the entry (#521, review I-26): the union of the logs is trusted, so the player sees how many guildmates'
		-- clients had it. One is normal for a fresh entry: the number stands out only by its tone, never by a word
		{ id = "seen", title = L["BANKLOG_COL_SEEN"], tip = L["BANKLOG_SEEN_TIP"], headIcon = "visibility", width = 56,
			align = "RIGHT", mono = true, value = function(d) return d.seen.n end, text = function(d) return tostring(d.seen.n) end,
			token = function(d) return d.seen.n > 1 and "text-3" or "text-1" end },
	},
	-- the tooltip of a row says who saw the entry
	rowTip = function(d) return Mode.SeenTip(d) end,
	sort = { id = "when", desc = true }, memory = "bank.log", icon = "receipt_long",
	rows = function(yield) return Mode.LogRows({ search = View.search }, yield) end,
	empty = function() return View.search ~= "" and L["BANK_NO_MATCH"] or L["BANKLOG_EMPTY"] end,
})
View.AddMode("log", { label = L["BANK_MODE_LOG"], icon = "receipt_long", order = 30, build = logMode.build, refresh = logMode.refresh,
	prepare = logMode.prepare, search = true })

---------------------------------------------------------------------------------------------------------------------
-- Donations
---------------------------------------------------------------------------------------------------------------------
-- A row of chips for one choice of the mode (the period, the order): f.picks[key] = { buttons, get, labels, bar }.
local function pickRow(f, key, labels, get, set, anchor, dx)
	f.picks = f.picks or {}
	local bar = Widgets.ChipRow(f, function(id) set(id); View:Redraw() end)
	if anchor then bar:SetPoint("LEFT", anchor, "RIGHT", dx or 24, 0) else bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0) end
	local items = {}
	for i, item in ipairs(labels) do items[i] = { id = item[1], text = item[2] } end
	bar:SetItems(items, get())
	bar:SetWidth(bar.width)
	for i, b in ipairs(bar.buttons) do b.value = labels[i][1] end
	f.picks[key] = { buttons = bar.buttons, get = get, labels = labels, bar = bar }
	return bar
end

local function refreshPicks(f)
	for _, pick in pairs(f.picks or {}) do pick.bar:Select(pick.get()) end
end

-- The amounts that count, with under each what waits (SPEC-33 §6): the cell goes up, as the goals' progress does.
local DONATION_TOP, NOTE_ROOM, WAIT_LIFT, WAIT_DROP = 40, 32, 6, -8
local WAITING = {
	gold = { field = "waitingGold", text = function(n) return L["BANKLOG_WAITING_GOLD"]:format(View.MoneyText(n)) end },
	items = { field = "waitingItems", text = function(n) return L["BANKLOG_WAITING_ITEMS"]:format(n) end },
}

local function setupWaiting(row)
	row.waiting = {}
	for id in pairs(WAITING) do
		local fs = Widgets.Text(row, "Small", "text-2", "RIGHT")
		if fs.SetWordWrap then fs:SetWordWrap(false) end
		fs:Hide()
		row.waiting[id] = fs
	end
end

local function drawWaiting(row, d, t)
	for i, c in ipairs(t.columns) do
		local waits, at = WAITING[c.id], t.pos and t.pos[i]
		if waits and at then
			local n, cell, fs = d[waits.field], row.cells[i], row.waiting[c.id]
			cell:ClearAllPoints()
			cell:SetPoint("LEFT", row, "LEFT", at.x, n > 0 and WAIT_LIFT or 0)
			fs:SetShown(n > 0)
			if n > 0 then
				fs:SetText(waits.text(n))
				fs:ClearAllPoints()
				fs:SetWidth(max(at.w - 8, 1))
				fs:SetPoint("LEFT", row, "LEFT", at.x, WAIT_DROP)
			end
		end
	end
end

local donationMode = listMode({
	toolbar = function(f)
		-- the period is a choice of what to count, so it stays as chips; the order is the headers' (2026-11-27)
		pickRow(f, "window", { { "d30", L["BANKLOG_D30"] }, { "d365", L["BANKLOG_D365"] }, { "all", L["BANKLOG_ALL"] } },
			function() return Mode.window end, function(v) Mode.window = v View:ResetScroll() end)
		-- said over the list when the period has deposits and none counts yet
		f.note = Widgets.Text(f, "Small", "text-2", "LEFT")
		f.note:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -DONATION_TOP)
		f.note:SetPoint("RIGHT", f, "RIGHT", -4, 0)
		f.note:SetWordWrap(true)
		f.note:Hide()
		return DONATION_TOP
	end,
	beforeRefresh = function(f, rows)
		refreshPicks(f)
		local alone = #rows > 0
		for _, d in ipairs(rows) do if counted(d) then alone = false break end end
		f.note:SetText(alone and L["BANKLOG_ONLY_WAITING"] or "")
		f.note:SetShown(alone)
		f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(DONATION_TOP + (alone and NOTE_ROOM or 0)))
	end,
	rowSetup = setupWaiting,
	rowUpdate = drawWaiting,
	rowTip = function(d) return Mode.WaitingTip(d) end,
	-- the players whose deposits all wait have no key to sort by: they stay last in every order
	columns = {
		-- the place in the order shown: it follows the sort, so it has none of its own
		{ id = "place", title = "#", width = 40, align = "RIGHT", mono = true, sortable = false, token = muted,
			text = function(d) return tostring(d.place or "") end },
		{ id = "name", title = L["BANKLOG_COL_WHO"], flex = 1, text = field("name"),
			value = function(d) return counted(d) and d.name or nil end,
			render = function(cell, d) cell:SetText(d.name) Widgets.PaintName(cell, d.classFile) end },
		{ id = "gold", title = L["BANKLOG_COL_GOLD"], width = 140, align = "RIGHT", mono = true,
			value = function(d) return counted(d) and d.gold or nil end,
			text = function(d) return d.gold > 0 and View.MoneyText(d.gold) or "-" end,
			token = function() return "accent-text" end },
		{ id = "items", title = L["BANKLOG_COL_ITEMS"], width = 110, align = "RIGHT", mono = true,
			value = function(d) return counted(d) and d.items or nil end,
			text = function(d) return d.items > 0 and L["BANKLOG_ITEMS_N"]:format(d.items) or "-" end },
		{ id = "deposits", title = L["BANKLOG_COL_DEPOSITS"], width = 130, align = "RIGHT",
			value = function(d) return counted(d) and d.deposits or nil end,
			text = function(d) return counted(d) and L["BANKLOG_DEPOSITS"]:format(d.deposits) or "-" end, token = muted },
	},
	sort = { id = "gold", desc = true }, memory = "bank.donations", icon = "send_money",
	prepare = function(rows) for i, d in ipairs(rows) do d.place = counted(d) and i or nil end end,
	onSorted = function(id)
		if id == "gold" or id == "items" then Mode.sort = id end
		View:Redraw()
	end,
	rows = Mode.DonationRows,
	empty = function() return L["BANKLOG_NO_DONATIONS"] end,
})
View.AddMode("donations", {
	label = L["BANK_MODE_DONATIONS"], icon = "send_money", order = 40, build = donationMode.build, refresh = donationMode.refresh,
	available = function() return ns.BankLog ~= nil and ns.BankLog.DonationsVisible() end,
})

---------------------------------------------------------------------------------------------------------------------
-- Money over time
---------------------------------------------------------------------------------------------------------------------
Mode.BARS = 30

-- The money log as rows: { t, when, name, kind, text, amount }. The chart of the guild's money sits over the table.
function Mode.MoneyRows()
	local Log = ns.BankLog
	if not Log then return {} end
	local out = {}
	for _, e in ipairs(Log:Entries({ tab = Log.MONEY_TAB })) do
		out[#out + 1] = { t = e.t, when = ns.Shell and ns.Shell.Ago(max(0, now() - e.t)) or "", name = e.name, kind = e.kind,
			text = Mode.KindText(e.kind), amount = e.count }
	end
	return out
end

local CHART_H = 290
local function buildChart(f)
	f.card = Widgets.Card(f, { width = Mode.BARS * 14 + 48, height = CHART_H })
	f.card:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.title = Widgets.Text(f.card, "H2", "text-1", "LEFT")
	f.title:SetPoint("TOPLEFT", f.card, "TOPLEFT", 24, -18)
	f.title:SetPoint("RIGHT", f.card, "RIGHT", -24, 0)
	f.chart = CreateFrame("Frame", nil, f.card)
	f.chart:SetSize(Mode.BARS * 14, 180)
	f.chart:SetPoint("TOPLEFT", f.card, "TOPLEFT", 24, -72)
	f.chart.base = f.chart:CreateTexture(nil, "BORDER")
	Theme.Fill(f.chart.base, "border")
	f.chart.base:SetHeight(1)
	f.chart.base:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", 0, -1)
	f.chart.base:SetPoint("BOTTOMRIGHT", f.chart, "BOTTOMRIGHT", 0, -1)
	f.chart.bars = {}
	for i = 1, Mode.BARS do
		local t = f.chart:CreateTexture(nil, "ARTWORK")
		Theme.Fill(t, "accent")
		t:SetWidth(12)
		t:SetPoint("BOTTOMLEFT", f.chart, "BOTTOMLEFT", (i - 1) * 14, 0)
		f.chart.bars[i] = t
	end
	f.low = Widgets.Text(f.card, "MonoSmall", "text-3", "LEFT")
	f.low:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -6)
	f.high = Widgets.Text(f.card, "MonoSmall", "text-3", "LEFT")
	f.high:SetPoint("BOTTOMLEFT", f.chart, "TOPLEFT", 0, 6)
	f.chartMessage = Widgets.Text(f.card, "Body", "text-3", "CENTER")
	f.chartMessage:SetPoint("CENTER", f.card, "CENTER", 0, 0)
	f.chartMessage:SetWidth(Mode.BARS * 14)
	return CHART_H + 12
end

-- The heights of the bars (0..1) for the series, plus the text of the range; nil without a single point.
function Mode.Chart(series)
	if not series or not series.max then return nil end
	local span = series.max - series.min
	local heights = {}
	for i = 1, series.n do
		local v = series.values[i]
		if v == nil then heights[i] = 0
		elseif span == 0 then heights[i] = 0.5
		else heights[i] = 0.1 + 0.9 * (v - series.min) / span end
	end
	return heights
end

local function drawChart(f)
	local series = ns.BankLog and ns.BankLog:MoneySeries(Mode.days, Mode.BARS)
	local heights = Mode.Chart(series)
	if not heights then
		f.chart:Hide(); f.low:Hide(); f.high:Hide(); f.title:Hide()
		f.chartMessage:SetText(L["BANKLOG_NO_MONEY"])
		f.chartMessage:Show()
		return
	end
	f.chartMessage:Hide(); f.chart:Show(); f.low:Show(); f.high:Show(); f.title:Show()
	f.title:SetText(L["BANKLOG_MONEY_TITLE"]:format(Mode.days))
	for i = 1, Mode.BARS do
		local bar = f.chart.bars[i]
		bar:SetHeight(max(1, floor(heights[i] * 180)))
		bar:SetShown(heights[i] > 0)
	end
	f.low:SetText(L["BANKLOG_LOW"]:format(View.MoneyText(series.min)))
	f.high:SetText(L["BANKLOG_HIGH"]:format(View.MoneyText(series.max)))
end

local moneyMode = listMode({
	toolbar = buildChart,
	beforeRefresh = drawChart,
	columns = {
		{ id = "when", title = L["BANKLOG_COL_WHEN"], width = 96, mono = true, text = field("when"), token = muted,
			value = field("t") },
		{ id = "name", title = L["BANKLOG_COL_WHO"], flex = 1, text = field("name") },
		{ id = "kind", title = L["BANKLOG_COL_WHAT"], width = 140, text = field("text"), token = function(d)
			return (d.kind == "withdraw" or d.kind == "repair") and "err" or (d.kind == "deposit" and "ok" or "text-3")
		end },
		{ id = "amount", title = L["BANKLOG_COL_AMOUNT"], width = 150, align = "RIGHT", mono = true, value = field("amount"),
			text = function(d) return View.MoneyText(d.amount) end, token = function() return "accent-text" end },
	},
	sort = { id = "when", desc = true }, memory = "bank.money", icon = "paid",
	rows = Mode.MoneyRows,
	empty = function() return L["BANKLOG_NO_MONEY"] end,
})

View.AddMode("money", { label = L["BANK_MODE_MONEY"], icon = "paid", order = 50, build = moneyMode.build, refresh = moneyMode.refresh })

if ns.addon then
	ns.addon.BankLogView = Mode
	if ns.Bus then ns.Bus:On("BANK_CAPTURED", function() View:Changed() end) end
end
