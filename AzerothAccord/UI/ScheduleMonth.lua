-- ScheduleMonth: the month of the guild events, the second view of the page Schedule (M32.12a; SPEC-30 §9.2). Lua 5.1.
-- UI/Schedule.lua draws it in place of the table, only while the switch `schedule` is on (off until M32.7b).
--
-- The same events as the list, in the days of a month: weeks of Monday to Sunday, one cell for each day, in the realm's calendar (an event's start is
-- already the realm's wall clock, so its day is its start divided by a day). A cell has the day, and under it the events of that day in the order of
-- their start, each one line: the mark of the answer (or of the kind), the time and the title. What does not fit is *+n*; a narrow page shows the
-- number of the events and nothing else. A click on an event opens its card; on a day with several, or on the number, a menu of them. The filters of
-- the page (all, official, runs, only mine, the search) count; *Upcoming* and *Past* do not: a month shows both. Events are kept ten days after
-- their end (GuildEvents.KEEP), so an old month is empty. Nothing is sent by looking at it, and nothing runs while the page is closed.
--   Month.Civil(n) -> year, month, day     Month.Days(year, month, day) -> n      (n: days since 1970-01-01, the day numbers of GuildEvents)
--   Month.Grid(year, month) -> { year, month, first, weeks, cells = { { n, year, month, day, inMonth, weekday } } }   Monday first
--   Month.ByDay(rows, grid) -> day number -> rows of that day by start       Month.Title(year, month)       Month.Chip(row) -> text
--   Month:Step(+1 | -1), :Home() (this month), :Set(year, month), :Draw(page, rows)   .year, .month   (the month shown; nil = the realm's today)
local ADDON_NAME, ns = ...
ns = ns or {}
local Month = {}
ns.ScheduleMonth, ns.modules = Month, ns.modules or {}
ns.modules.ScheduleMonth = Month

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, type, tostring, floor, max, min, ceil, sort = ipairs, type, tostring, math.floor, math.max, math.min, math.ceil, table.sort
local V = ns.ScheduleView

Month.HEAD = 40           -- the title, the two arrows and Today
Month.WEEKDAYS = 22       -- the names of the days
Month.CHIP = 16           -- one event in a cell
Month.GAP = 4
Month.NUMBER = 16         -- the day's number at the top of a cell
Month.NARROW = 92         -- a cell narrower than this shows the count and no names
Month.MAX_CHIPS = 6
Month.DAY = { "AVAIL_SHORT_MON", "AVAIL_SHORT_TUE", "AVAIL_SHORT_WED", "AVAIL_SHORT_THU", "AVAIL_SHORT_FRI", "AVAIL_SHORT_SAT", "AVAIL_SHORT_SUN" }
local DAY = 86400

---------------------------------------------------------------------------------------------------------------------
-- Days (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- Days since 1970-01-01 of a civil date (proleptic Gregorian).
function Month.Days(y, m, d)
	if m <= 2 then y = y - 1 end
	local era = floor(y / 400)
	local yoe = y - era * 400
	local doy = floor((153 * ((m + 9) % 12) + 2) / 5) + d - 1
	return era * 146097 + yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy - 719468
end

-- The civil date of a day number.
function Month.Civil(n)
	n = n + 719468
	local era = floor(n / 146097)
	local doe = n - era * 146097
	local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
	local mp = floor((5 * doy + 2) / 153)
	local d = doy - floor((153 * mp + 2) / 5) + 1
	local m = mp < 10 and mp + 3 or mp - 9
	return yoe + era * 400 + (m <= 2 and 1 or 0), m, d
end

local function after(y, m, by)
	m = m + by
	return y + floor((m - 1) / 12), (m - 1) % 12 + 1
end
Month.After = after

-- The weeks that show the month, Monday first: 5 or 6, the days before the first and after the last are the neighbours'.
function Month.Grid(y, m)
	local first = Month.Days(y, m, 1)
	local over = (ns.GuildEvents.Weekday(first) + 6) % 7   -- Monday 0 ... Sunday 6
	local ny, nm = after(y, m, 1)
	local count = Month.Days(ny, nm, 1) - first
	local weeks = ceil((over + count) / 7)
	local grid = { year = y, month = m, first = first, weeks = weeks, cells = {} }
	for i = 1, weeks * 7 do
		local n = first - over + i - 1
		local cy, cm, cd = Month.Civil(n)
		grid.cells[i] = { n = n, year = cy, month = cm, day = cd, inMonth = cy == y and cm == m, weekday = (i - 1) % 7 + 1 }
	end
	return grid
end

-- The rows of each day of the grid, by their start. A row is one of View.All()'s.
function Month.ByDay(rows, grid)
	local out, from, to = {}, grid.cells[1].n, grid.cells[#grid.cells].n
	for _, r in ipairs(rows or {}) do
		local n = floor(r.start / DAY)
		if n >= from and n <= to then
			out[n] = out[n] or {}
			out[n][#out[n] + 1] = r
		end
	end
	for _, list in pairs(out) do
		sort(list, function(a, b) if a.start ~= b.start then return a.start < b.start end return tostring(a.key) < tostring(b.key) end)
	end
	return out
end

local function monthName(m)
	local i = 0
	for name in L["GOLDT_MONTHS"]:gmatch("%S+") do
		i = i + 1
		if i == m then return name end
	end
	return tostring(m)
end

function Month.Title(y, m) return ("%s %d"):format(monthName(m), y) end

-- "20:30 Title": the realm's clock of the start.
function Month.Clock(start) return ("%02d:%02d"):format(floor(start % DAY / 3600), floor(start % 3600 / 60)) end
function Month.Chip(r) return Month.Clock(r.start) .. " " .. V.Escape(r.title) end

-- The day number of today, in the realm's calendar.
function Month.Today() return ns.GuildEvents.Today() end

-- Which month is shown now: the one chosen, else today's.
function Month.Shown()
	if Month.year then return Month.year, Month.month end
	local y, m = Month.Civil(Month.Today())
	return y, m
end

-- The mark and the colour of an event's line: the player's answer when there is one, else the kind; what is over or cancelled is dim.
function Month.Look(r)
	if r.state == "cancelled" or r.over then return r.answer and r.answer.icon or V.ICONS[r.official and "official" or "run"], "text-3" end
	if r.answer then return r.answer.icon, r.answer.token end
	return V.ICONS[r.official and "official" or "run"], r.official and "accent-text" or "text-2"
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function Month:Set(y, m)
	self.year, self.month = y, m
	V:Draw()
end
function Month:Step(by)
	local y, m = Month.Shown()
	self:Set(after(y, m, by < 0 and -1 or 1))
end
function Month:Home()
	self.year, self.month = nil, nil
	V:Draw()
end

-- The events of a day, in a menu: one click opens its card.
function Month:Menu(anchor, list)
	if #list == 0 then return false end
	local items = {}
	for _, r in ipairs(list) do
		items[#items + 1] = { text = Month.Chip(r), onClick = function() V:ShowEvent(r.key) end }
	end
	Widgets.Menu.Show(anchor, items, 280)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function chip(cell)
	local b = CreateFrame("Button", nil, cell)
	b:SetHeight(Month.CHIP)
	b.back = Theme.Flat(b, "surface-3", "BACKGROUND")
	b.back:SetAllPoints(b)
	Widgets.RowHover(b)
	b.icon = Widgets.Icon(b, "event_available", 12, "text-2", "ARTWORK")
	b.icon:SetPoint("LEFT", b, "LEFT", 4, 0)
	b.text = Widgets.Text(b, "Small", "text-1", "LEFT")
	b.text:SetPoint("LEFT", b, "LEFT", 20, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
	b.text:SetWordWrap(false)
	Widgets.Tooltip.Attach(b, function(self) return self.row and V.Tip(self.row) or nil end, "BOTTOM")
	b:SetScript("OnClick", function(self)
		if self.more then Month:Menu(self, self.more) elseif self.row then V:ShowEvent(self.row.key) end
	end)
	return b
end

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.prev = Widgets.IconButton(f, { icon = ns.Assets.ActionIcon("EVM_PREV"), dense = true, onClick = function() Month:Step(-1) end,
		tooltip = function() return { L["EVM_PREV"] } end })
	f.next = Widgets.IconButton(f, { icon = ns.Assets.ActionIcon("EVM_NEXT"), dense = true, onClick = function() Month:Step(1) end,
		tooltip = function() return { L["EVM_NEXT"] } end })
	f.today = Widgets.Button(f, { text = L["EVM_TODAY"], style = "tonal", dense = true, onClick = function() Month:Home() end })
	f.title = Widgets.Text(f, "H2", "text-1", "LEFT")
	f.days = {}
	for i, key in ipairs(Month.DAY) do
		f.days[i] = Widgets.Text(f, "Small", i >= 6 and "text-3" or "text-2", "CENTER")
		f.days[i]:SetText(L[key])
	end
	f.cells = {}
	for i = 1, 42 do
		local c = CreateFrame("Button", nil, f)
		c.back = Theme.Flat(c, "surface-2", "BACKGROUND")
		c.back:SetAllPoints(c)
		Widgets.RowHover(c)
		c.number = Widgets.Text(c, "Small", "text-2", "LEFT")
		c.number:SetPoint("TOPLEFT", c, "TOPLEFT", 6, -4)
		c.count = Widgets.Text(c, "Mono", "text-1", "RIGHT")
		c.count:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -6, 4)
		c.chips = {}
		c:SetScript("OnClick", function(self)
			local list = self.list
			if not list or #list == 0 then return end
			if #list == 1 then V:ShowEvent(list[1].key) else Month:Menu(self, list) end
		end)
		f.cells[i] = c
	end
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
-- The month in `page` (the frame of the page Schedule: page.main is its card), under the row of the filters; `rows` are the events that pass them.
-- Anchors itself to the card as the table does and works out its cells from the size it has.
function Month:Draw(page, rows, below, width)
	local f = self.frame
	if not f then
		f = build(page.main)
		self.frame = f
		f:SetScript("OnSizeChanged", function() if f:IsShown() and Month.page then Month:Layout() end end)
	end
	self.page = page
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", page.main, "TOPLEFT", V.PAD, -(V.PAD + below + 10))
	f:SetPoint("BOTTOMRIGHT", page.main, "BOTTOMRIGHT", -V.PAD, 34)
	f:Show()
	f.fallback = max(300, (width or 1000) - 2 * V.PAD)
	self.rows = rows
	return self:Layout()
end

-- Counts the events of the month's days (those that are in the month itself), for the foot.
function Month.Count(rows, grid)
	local by, n = Month.ByDay(rows, grid), 0
	for _, cell in ipairs(grid.cells) do
		if cell.inMonth and by[cell.n] then n = n + #by[cell.n] end
	end
	return n
end

function Month:Layout()
	local f = self.frame
	if not (f and self.rows) then return 0 end
	local y, m = Month.Shown()
	local grid = Month.Grid(y, m)
	self.grid, self.by = grid, Month.ByDay(self.rows, grid)
	local width = f:GetWidth() or 0
	if width < 100 then width = f.fallback or 900 end
	local height = f:GetHeight() or 0
	if height < 150 then height = 420 end
	local narrow = V.Narrow(width + 2 * V.PAD)
	f.title:SetText(Month.Title(y, m))
	f.prev:ClearAllPoints()
	f.prev:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.next:ClearAllPoints()
	f.next:SetPoint("LEFT", f.prev, "RIGHT", 4, 0)
	f.title:ClearAllPoints()
	f.title:SetPoint("LEFT", f.next, "RIGHT", 12, 0)
	f.today:ClearAllPoints()
	f.today:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.title:SetPoint("RIGHT", f.today, "LEFT", -8, 0)
	local gap = Month.GAP
	local cell = floor((width - 6 * gap) / 7)
	for i, label in ipairs(f.days) do
		label:ClearAllPoints()
		label:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (cell + gap), -Month.HEAD)
		label:SetWidth(cell)
	end
	local top = Month.HEAD + Month.WEEKDAYS
	local tall = max(Month.NUMBER + Month.CHIP, floor((height - top - (grid.weeks - 1) * gap) / grid.weeks))
	local today = Month.Today()
	local names = cell >= Month.NARROW and not narrow
	local room = names and min(Month.MAX_CHIPS, floor((tall - Month.NUMBER) / (Month.CHIP + 2))) or 0
	for i, c in ipairs(f.cells) do
		local g = grid.cells[i]
		c:SetShown(g ~= nil)
		if g then
			local col, row = (i - 1) % 7, floor((i - 1) / 7)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", f, "TOPLEFT", col * (cell + gap), -(top + row * (tall + gap)))
			c:SetSize(cell, tall)
			local list = self.by[g.n] or {}
			c.list, c.cellDay = list, g
			c.back:SetAlpha(g.inMonth and 1 or 0.45)
			Theme.Text(c.number, g.n == today and "accent-text" or g.inMonth and "text-1" or "text-3")
			c.number:SetText(tostring(g.day))
			c.count:SetShown(#list > 0 and not names)
			c.count:SetText(tostring(#list))
			-- the events
			local shown = names and (#list > room and max(room - 1, 0) or #list) or 0
			for k = 1, max(#c.chips, shown + (names and #list > shown and 1 or 0)) do
				local b = c.chips[k]
				local more = names and #list > shown and k == shown + 1
				if k <= shown or more then
					b = b or chip(c)
					c.chips[k] = b
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", c, "TOPLEFT", 3, -(Month.NUMBER + (k - 1) * (Month.CHIP + 2)))
					b:SetPoint("RIGHT", c, "RIGHT", -3, 0)
					b:Show()
					if more then
						b.row, b.more = nil, list
						b.icon:Hide()
						Theme.Text(b.text, "text-2")
						b.text:SetText(L["EVM_MORE"]:format(#list - shown))
					else
						local r = list[k]
						local icon, token = Month.Look(r)
						b.row, b.more = r, nil
						b.icon:Show()
						ns.Assets.SetIcon(b.icon, icon, true)
						Theme.Tint(b.icon, token)
						Theme.Text(b.text, token == "text-3" and "text-3" or "text-1")
						b.text:SetText(Month.Chip(r))
					end
				elseif b then b:Hide() end
			end
		end
	end
	return height
end

function Month:Hide()
	if self.frame then self.frame:Hide() end
	self.page = nil
end

if ns.addon then ns.addon.ScheduleMonth = Month end
