-- OverTimeView: "Over time", a page of the Personal destination (M19.11; SPEC-23 §2.8; SPEC-10 Q181, Q187, Q198;
-- ui-style §9.9, §9.11, §9.14). Lua 5.1. Modes in a side menu, as Progress and Played with:
--   Gold   the account's gold by week or by month (two chips): a line of the total and one per character (the
--          Gold.LINES richest; the others share "Others"; "In mail" its own line, part of the total, #453), with the tooltip of each week or month: the total and every
--          character, with the change from the one before. Under the chart, a sortable table: character, gold today,
--          the change in 7 and 30 days. Hidden characters do not count unless "Show hidden" is on.
--   Time played (M19.12; SPEC-23 §2.9)  hours per week: a line of the account's total and one per character, the
--          account's total of all time above the chart, and a table: character, total played ("~" an estimate), this
--          week, the average of the last 4 weeks.
-- Everything here stays on this computer (SPEC-23 PER-01).
--   View.AxisText(copper), .DeltaText(copper|nil), .DateText(day), .PeriodTitle(day, mode), .Label(day, mode)
--   View.ChartData(chart, mode), .TipLines(chart, i, mode)
--   View.Duration(seconds|nil), .PlayedData(chart), .PlayedTip(chart, i)
--   View:SetMode(id), :SetPeriod(id), :ShowHidden(on), :Rows(), :Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.OverTimeView, ns.modules = View, ns.modules or {}
ns.modules.OverTimeView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, floor, max, abs, lower = type, ipairs, tostring, math.floor, math.max, math.abs, string.lower

View.ROW_HEIGHT = 32
View.BAR_HEIGHT = 40
View.FOOT_HEIGHT = 24
View.MODES = { "gold", "played" }
View.MODE_LABEL = { gold = "GOLDT_MODE_GOLD", played = "PLAYED_MODE" }
View.MODE_ICON = { gold = "paid", played = "schedule" }
View.PERIODS = { "week", "month" }
View.PERIOD_LABEL = { week = "GOLDT_WEEK", month = "GOLDT_MONTH" }
View.MENU_GAP = 12
View.CARD_PAD = 14
View.NARROW_WIDTH = 700
View.CHART_SHARE, View.CHART_MIN, View.GAP = 0.58, 170, 10
View.TIP_CHARS = 15         -- characters named in a point's tooltip
-- the characters' lines, the richest first; the total is the bright, thick one and "Others" the grey one
View.PALETTE = { "graph-6", "graph-2", "graph-4", "graph-1", "graph-8", "graph-5", "graph-9", "graph-3", "graph-7",
	"graph-accent" }
View.TOTAL_TOKEN, View.OTHERS_TOKEN, View.MAIL_TOKEN = "graph-text-hi", "graph-text", "warn"

View.mode = "gold"
View.period = "week"
View.showHidden = false

local function G() return ns.GoldHistory end
local function P() return ns.Played end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function money(copper) return ns.BankView and ns.BankView.MoneyText(copper) or tostring(copper) end
local function today() return ns.Compat.ServerDay() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- The y axis, in gold: "0 g", "250 g", "12k g", "1.5M g".
function View.AxisText(copper)
	local gold = (copper or 0) / 10000
	local suffix = ""
	if gold >= 1000000 then gold, suffix = gold / 1000000, "M"
	elseif gold >= 1000 then gold, suffix = gold / 1000, "k" end
	local text = ("%.2f"):format(gold):gsub("0+$", ""):gsub("%.$", "")
	return L["GOLDT_AXIS"]:format(text .. suffix)
end

-- A change of gold: "+12g 3s", "-40s", "0", "-" when nothing was known before.
function View.DeltaText(copper)
	if type(copper) ~= "number" then return "-" end
	if copper == 0 then return "0" end
	return (copper > 0 and "+" or "-") .. money(abs(copper))
end

local function monthName(m)
	local i = 0
	for name in L["GOLDT_MONTHS"]:gmatch("%S+") do
		i = i + 1
		if i == m then return name end
	end
	return tostring(m)
end

-- "24 Nov"
function View.DateText(day)
	return L["GOLDT_DATE"]:format(day % 100, monthName(floor(day / 100) % 100))
end

-- The label of a point under the axis.
function View.Label(day, mode)
	if mode == "month" then return monthName(floor(day / 100) % 100) end
	return View.DateText(day)
end

-- The first line of a point's tooltip: its week or month, and the day whose values it shows.
function View.PeriodTitle(day, mode)
	local start = G().PeriodStart(day, mode)
	local period
	if mode == "month" then
		period = ("%s %d"):format(monthName(floor(start / 100) % 100), floor(start / 10000))
	else
		period = L["GOLDT_WEEK_OF"]:format(View.DateText(start))
	end
	return L["GOLDT_TIP_TITLE"]:format(period, View.DateText(day))
end

local function charName(r)
	local name = escape(r.name or "?")
	if r.isSelf then name = name .. " " .. L["MYCH_YOU"] end
	if r.hidden then name = name .. " " .. L["MYCH_HIDDEN_MARK"] end
	return name
end

-- The chart of Gold.Chart as the widget draws it: the total first, then the characters, then "Others".
function View.ChartData(chart, mode)
	local labels = {}
	for i, day in ipairs(chart.x) do labels[i] = View.Label(day, mode) end
	-- the widget places the points by the days between them
	local x = {}
	for i, day in ipairs(chart.x) do x[i] = ns.Social.DaysBetween(chart.x[1], day) end
	local series = {}
	if #chart.x > 0 then
		series[1] = { id = "total", name = L["GOLDT_TOTAL"], token = View.TOTAL_TOKEN, width = 2.5, values = chart.total }
		if chart.mail then
			series[#series + 1] = { id = "mail", name = L["GOLDT_MAIL"], token = View.MAIL_TOKEN, width = 1.5, values = chart.mail }
		end
		for i, l in ipairs(chart.lines) do
			series[#series + 1] = { id = l.guid, name = escape(l.row.name or "?"),
				token = View.PALETTE[(i - 1) % #View.PALETTE + 1], width = 1.5, values = l.values }
		end
		if chart.others then
			series[#series + 1] = { id = "others", name = L["GOLDT_OTHERS"]:format(chart.others.n),
				token = View.OTHERS_TOKEN, width = 1.5, values = chart.others.values }
		end
	end
	return { x = x, labels = labels, series = series }
end

-- A point's tooltip: the total, then every character with a value then, each with the change from the week or month
-- before. The total's change adds up the characters known at both times (Q198).
function View.TipLines(chart, i, mode)
	local day = chart.x[i]
	if not day then return nil end
	local before = ns.Social.AddDays(G().PeriodStart(day, mode), -1)
	local lines, total, change = {}, 0, nil
	local mail, mailChange = 0, nil
	for _, r in ipairs(chart.all or {}) do
		local value = G().ValueAt(r.days, day)
		if value then
			local old = G().ValueAt(r.days, before)
			total = total + value
			local m = G().ValueAt(r.mail, day) or 0
			mail, total = mail + m, total + m
			if old then
				local was = G().ValueAt(r.mail, before) or 0
				change = (change or 0) + value - old + m - was
				mailChange = (mailChange or 0) + m - was
			end
			lines[#lines + 1] = { name = charName(r), value = value, change = old and value - old }
		end
	end
	local function text(name, value, delta)
		if delta == nil then return L["GOLDT_TIP_LINE"]:format(name, money(value)) end
		return L["GOLDT_TIP_CHANGE"]:format(name, money(value), View.DeltaText(delta))
	end
	local out = { View.PeriodTitle(day, mode), { text = text(L["GOLDT_TOTAL"], total, change), token = "text-1" } }
	if chart.mail and (mail > 0 or (mailChange or 0) ~= 0) then
		out[#out + 1] = { text = text(L["GOLDT_MAIL"], mail, mailChange), token = "text-2" }
	end
	for k = 1, math.min(#lines, View.TIP_CHARS) do
		out[#out + 1] = { text = text(lines[k].name, lines[k].value, lines[k].change), token = "text-2" }
	end
	if #lines > View.TIP_CHARS then
		out[#out + 1] = { text = L["GOLDT_TIP_MORE"]:format(#lines - View.TIP_CHARS), token = "text-3" }
	end
	return out
end

-- A length of time: "12 d 4 h", "5 h 20 min", "12 min", "-" when unknown.
function View.Duration(seconds)
	if type(seconds) ~= "number" then return "-" end
	local minutes = floor(max(0, seconds) / 60)
	if minutes >= 24 * 60 then return L["PLAYED_DH"]:format(floor(minutes / 1440), floor(minutes / 60) % 24) end
	if minutes >= 60 then return L["PLAYED_HM"]:format(floor(minutes / 60), minutes % 60) end
	return L["PLAYED_M"]:format(minutes)
end

local function hoursAxis(value) return L["PLAYED_AXIS"]:format(tostring(value)) end

-- The chart of Played.Chart as the widget draws it, in hours: the total first, then the characters, then "Others".
function View.PlayedData(chart)
	local labels, x = {}, {}
	for i, day in ipairs(chart.start) do
		labels[i] = View.DateText(day)
		x[i] = ns.Social.DaysBetween(chart.start[1], day)
	end
	local function hours(values)
		local out = {}
		for i, v in pairs(values) do out[i] = v / 3600 end
		return out
	end
	local series = {}
	if #x > 0 then
		series[1] = { id = "total", name = L["GOLDT_TOTAL"], token = View.TOTAL_TOKEN, width = 2.5, values = hours(chart.total) }
		for i, l in ipairs(chart.lines) do
			series[#series + 1] = { id = l.guid, name = escape(l.row.name or "?"),
				token = View.PALETTE[(i - 1) % #View.PALETTE + 1], width = 1.5, values = hours(l.values) }
		end
		if chart.others then
			series[#series + 1] = { id = "others", name = L["GOLDT_OTHERS"]:format(chart.others.n),
				token = View.OTHERS_TOKEN, width = 1.5, values = hours(chart.others.values) }
		end
	end
	return { x = x, labels = labels, series = series }
end

-- A week's tooltip: the total, then the characters known by then, the most played first.
function View.PlayedTip(chart, i)
	local start = chart.start[i]
	if not start then return nil end
	local out = { L["PLAYED_TIP_TITLE"]:format(View.DateText(start)),
		{ text = L["GOLDT_TIP_LINE"]:format(L["GOLDT_TOTAL"], View.Duration(chart.total[i] or 0)), token = "text-1" } }
	local lines = {}
	for _, r in ipairs(chart.all) do
		local v = P().WeekValue(r, chart.x[i])
		if v then lines[#lines + 1] = { name = charName(r), v = v, guid = r.guid } end
	end
	table.sort(lines, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.guid < b.guid end)
	for k = 1, math.min(#lines, View.TIP_CHARS) do
		out[#out + 1] = { text = L["GOLDT_TIP_LINE"]:format(lines[k].name, View.Duration(lines[k].v)), token = "text-2" }
	end
	if #lines > View.TIP_CHARS then
		out[#out + 1] = { text = L["GOLDT_TIP_MORE"]:format(#lines - View.TIP_CHARS), token = "text-3" }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

function View:Changed()
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

function View:SetMode(id)
	if not self.MODE_LABEL[id] or id == self.mode then return false end
	self.mode = id
	self:Redraw()
	return true
end

function View:SetPeriod(id)
	if not self.PERIOD_LABEL[id] or id == self.period then return false end
	self.period = id
	self:Redraw()
	return true
end

function View:ShowHidden(on)
	self.showHidden = on and true or false
	self:Redraw()
end

function View:Rows()
	local source = self.mode == "played" and P() or G()
	if not (source and (source.Enabled() or demo())) then return {} end
	return source:Rows({ hidden = self.showHidden })
end

function View:Open()
	if not (G() and G().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("overtime") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function col(id, title, opts)
	opts.id, opts.title = id, title
	return opts
end

local function change(id, key)
	return col(id, L[key], { width = 130, align = "RIGHT", mono = true,
		text = function(r) return View.DeltaText(r[id]) end, value = function(r) return r[id] end,
		token = function(r)
			if not r[id] or r[id] == 0 then return "text-3" end
			return "text-2"
		end })
end

local function columns()
	return {
		col("name", L["GOLDT_COL_NAME"], { flex = 1, text = charName, value = function(r) return lower(r.name or "~") end,
			render = function(cell, r)
				cell:SetText(charName(r))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("now", L["GOLDT_COL_NOW"], { width = 130, align = "RIGHT", mono = true,
			text = function(r) return r.now and money(r.now) or "-" end, value = function(r) return r.now end,
			token = function() return "text-1" end }),
		change("week", "GOLDT_COL_WEEK"),
		change("month", "GOLDT_COL_MONTH"),
	}
end

local function duration(id, key, opts)
	return col(id, L[key], { width = opts or 150, align = "RIGHT", mono = true,
		text = function(r) return View.Duration(r[id]) end, value = function(r) return r[id] end,
		token = function() return "text-2" end })
end

local function playedColumns()
	local total = duration("t", "PLAYED_COL_TOTAL")
	total.text = function(r) return (r.est and "~" or "") .. View.Duration(r.t) end
	total.token = function() return "text-1" end
	return {
		col("name", L["GOLDT_COL_NAME"], { flex = 1, text = charName, value = function(r) return lower(r.name or "~") end,
			render = function(cell, r)
				cell:SetText(charName(r))
				Widgets.PaintName(cell, r.classFile)
			end }),
		total,
		duration("week", "PLAYED_COL_WEEK"),
		duration("avg", "PLAYED_COL_AVG"),
	}
end

-- The modes as rows of the menu of pages (Shell:DrawMenu, issue #755) or of the page's own, and the open one.
function View:Sections()
	local items = {}
	for i, id in ipairs(View.MODES) do items[i] = { id = id, text = L[View.MODE_LABEL[id]], icon = View.MODE_ICON[id] } end
	return items, self.mode
end

-- The modes in a side menu, the open one in a card beside it (as Progress).
function View.build(f)
	View.frame = f
	f.modes = Widgets.SideMenu(f, function(id) View:SetMode(id) end)
	f.modes:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.modes:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.modes, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	local body = CreateFrame("Frame", nil, f.card)
	body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
	body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
	f.body = body
	f.periods = Widgets.ChipRow(body, function(id) View:SetPeriod(id) end)
	f.periods:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
	f.periods:SetWidth(240)
	f.hidden = Widgets.Chip(body, { text = L["MYCH_SHOW_HIDDEN"], icon = ns.Assets.ActionIcon("MYCH_SHOW_HIDDEN"),
		onClick = function() View:ShowHidden(not View.showHidden) end })
	f.hidden:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
	f.account = Widgets.Text(body, "Body", "text-1", "LEFT")
	f.account:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -8)
	f.account:SetPoint("RIGHT", f.hidden, "LEFT", -8, 0)
	f.account:SetWordWrap(false)
	f.chart = Widgets.LineChart(body, {
		yText = function(v) return (View.mode == "played" and hoursAxis or View.AxisText)(v) end,
		tooltip = function(i)
			if not View.chart then return nil end
			if View.mode == "played" then return View.PlayedTip(View.chart, i) end
			return View.TipLines(View.chart, i, View.period)
		end })
	f.chart:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -View.BAR_HEIGHT)
	f.chart:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -View.BAR_HEIGHT)
	f.chart:SetHeight(View.CHART_MIN)
	f.table = Widgets.DataTable(body, columns(), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 40,
		memory = "personal.overtime.gold", sort = { id = "now", desc = true } })
	f.table:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -View.GAP)
	f.table:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.playedTable = Widgets.DataTable(body, playedColumns(), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 40,
		memory = "personal.overtime.played", sort = { id = "t", desc = true } })
	f.playedTable:SetPoint("TOPLEFT", f.chart, "BOTTOMLEFT", 0, -View.GAP)
	f.playedTable:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.foot = Widgets.Text(body, "Body", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, 4)
	f.foot:SetPoint("RIGHT", body, "RIGHT", -4, 0)
	f.foot:SetWordWrap(false)
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("show_chart"))
	f.emptyIcon:SetPoint("TOP", body, "TOP", 0, -View.BAR_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f:HookScript("OnSizeChanged", function() View.Layout(f) end)
end

function View.Layout(f)
	ns.Shell.OwnMenu(f, f.modes, f.card, View.MENU_GAP, View.NARROW_WIDTH)
	local height = f.body:GetHeight() or 0
	if height > 0 then
		local room = height - View.BAR_HEIGHT - View.FOOT_HEIGHT - View.GAP
		f.chart:SetHeight(max(View.CHART_MIN, floor(room * View.CHART_SHARE)))
	end
end

function View.refresh(f)
	local periods = {}
	for i, id in ipairs(View.PERIODS) do periods[i] = { id = id, text = L[View.PERIOD_LABEL[id]] } end
	f.periods:SetItems(periods, View.period)
	f.hidden:SetSelected(View.showHidden)
	View.Layout(f)
	if not f.viewsAtSide then f.modes:SetItems(View:Sections()) end
	local played = View.mode == "played"
	local rows = View:Rows()
	View.rows = rows
	local empty = #rows == 0
	View.chart = nil
	if not empty then
		if played then View.chart = P().Chart(rows, today())
		else View.chart = G().Chart(rows, View.period, today()) end
	end
	f.periods:SetShown(not played)
	f.account:SetShown(played and not empty)
	f.chart:SetShown(not empty)
	f.table:SetShown(not empty and not played)
	f.playedTable:SetShown(not empty and played)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then
		f.empty:SetText(L[played and "PLAYED_EMPTY" or "GOLDT_EMPTY"])
		f.foot:SetText("")
	elseif played then
		f.account:SetText(L["PLAYED_ACCOUNT"]:format(View.Duration(P().Total(rows))))
		f.chart:SetData(View.PlayedData(View.chart))
		f.playedTable:SetData(rows, true)
		f.foot:SetText(L["PLAYED_NOTE"])
	else
		f.chart:SetData(View.ChartData(View.chart, View.period))
		f.table:SetData(rows, true)
		f.foot:SetText(L["GOLDT_NOTE"])
	end
	ns.Shell:SectionsChanged("overtime")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("overtime", { label = L["VIEW_OVERTIME"], order = 78.1, dest = "personal", guildless = true,
		visible = function() return G() ~= nil and G().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			View.refresh(f)
		end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end })
end

if ns.addon then
	ns.addon.OverTimeView = View
	if ns.Bus then
		ns.Bus:On("GOLD_HISTORY_CHANGED", function() View:Changed() end)
		ns.Bus:On("PLAYED_CHANGED", function() View:Changed() end)
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
	end
end
