-- AttendanceView: "Attendance", a page of the officers (M32.8; SPEC-30 §7.1, §9.1, §9.6; EVT-16, EVT-44 to EVT-47, EVT-53). Lua 5.1. The page is there only while
-- the switch `schedule` is on, on the new sync engine, for officers of the game: a rank that was chosen for the events does not see it.
--
-- Evening: one official event (those over and not confirmed first), one row for each player with what they had said, their place, whether they were found in
-- the raid, and the five states as five icons with a tooltip, never buttons with words (EVT-53). Beside the table the same icons with their names and the count,
-- so it is also the legend. *Read my raid* looks at the raid group once and says what it found before it changes anything. Nothing is saved before *Confirm
-- the attendance*, which is one record on the officers' channel; it can be changed later.
-- Players: one row for each player over the 180 days that are kept: numbers, no score and no ranking, sorted by name until a header is clicked.
--
-- The keyboard: the field *Name and number*: the beginning of a name and 1 to 5 (0: none), then Enter; Tab for the next name, Shift+Enter confirms. What
-- Enter would do, with the meaning of the state, is written beside it and the row is marked. All that the page says is UI/AttendanceModel.lua's.
--   View:Open(key?) (the card of an event, the Action Center)   :SetMode("evening" | "players"), :Choose(key), :Read(), :Confirm(), :Restore(), :Export()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.AttendanceView, ns.modules = View, ns.modules or {}
ns.modules.AttendanceView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, max, floor = ipairs, math.max, math.floor
local AM, V, Card = ns.AttendanceModel, ns.ScheduleView, ns.ScheduleCard

View.PAGE = "attendance"
View.SIDE = 214           -- the card beside the table
View.BUTTON = 32          -- one state of a row
View.FOOT = 48
View.FULL = 840           -- under it, and in the guild window: no card beside, and the answers as icons
View.mode = "evening"
View.key = nil            -- the evening that was chosen; nil: the first one
View.query, View.nth = "", 0
View.said = nil           -- { text, token }: what the last step did

local escape = V.Escape
local function EL() return ns.GuildEventLog end
local function shown() return View.holder ~= nil and View.holder:IsVisible() and EL().CanSee() end
local function redraw() if shown() then ns.OfficersView:Redraw() end end
local function say(text, token) View.said = text and { text = text, token = token or "text-2" } or nil end

---------------------------------------------------------------------------------------------------------------------
-- What the officer does
---------------------------------------------------------------------------------------------------------------------
function View:Open(key)
	if not EL().CanSee() then return false end
	self.mode, self.key, self.said = "evening", key or self.key, nil
	return ns.OfficersView:OpenPage(View.PAGE)
end

function View:SetMode(id) if self.mode ~= id then self.mode = id say(nil) redraw() end end

function View:Choose(key)
	if self.key == key then return end
	self.key, self.query, self.nth = key, "", 0
	if self.holder then self.holder.field:SetText("") end
	say(nil)
	redraw()
end

function View:Set(char, state)
	say(nil)
	local ok = self.model and AM.Set(self.model.key, char, state, self.model)
	redraw()
	return ok == true
end

-- EVT-47: one look, then the question with what was found. A no changes nothing.
function View:Read()
	local key = self.model and self.model.key
	if not key then return false end
	local read, why = AM.Read(key)
	if not read then
		say(AM.Text(why), "warn")
		redraw()
		return false, why
	end
	return ns.ScheduleDialogs:Ask({ title = L["EVA_READ_TITLE"], text = AM.ReadText(read), confirm = L["EVA_READ_USE"], keep = L["EVA_READ_NOT"], onConfirm = function()
		if not EL().CanSee() then return AM.Text("authority") end
		AM.Use(key, read.raid)
		say(nil)
		redraw()
	end })
end

function View:Confirm()
	if not self.model then return false end
	local rec, why, text = AM.Confirm(self.model.key)
	if rec then
		self.key = self.model.key   -- it is not the first of the list any more
		say(L["EVA_CONFIRMED_DONE"], "ok")
	else say(text, "warn") end
	redraw()
	return rec ~= nil, why
end

function View:Restore()
	if not self.model then return end
	AM.Restore(self.model.key)
	say(nil)
	redraw()
end

-- The field: what Enter would do is written beside it.
function View:Command() return self.model and not self.model.loading and AM.Command(self.model, self.query, self.nth) or nil end

function View:Enter()
	if ns.Compat.ShiftDown() then return self:Confirm() end
	local c = self:Command()
	if not c then return false end
	if not c.person then
		say(c.text, "warn")
		redraw()
		return false
	end
	AM.Do(self.model.key, c)
	self.query, self.nth = "", 0
	self.holder.field:SetText("")
	say(nil)
	redraw()
	self.holder.field:SetFocus()   -- the next name follows at once
	return true
end

function View:Next()
	self.nth = self.nth + (ns.Compat.ShiftDown() and -1 or 1)
	self:Suggest(true)
end

-- Writes what Enter would do, marks the row and, when `go`, brings it into the table.
function View:Suggest(go)
	local f = self.holder
	if not f then return end
	local c = self:Command()
	local text = c and c.text or L["EVA_FIELD_HINT"]
	if c and c.count > 1 then text = text .. V.SEP .. L["EVL_MORE_NAMES"]:format(c.count - 1) end
	Widgets.Say(f.suggest, text, c and not c.person and "warn" or c and "text-1" or "text-3")
	self.marked = c and c.person and c.person.account or nil
	local t = f.table
	if go and self.marked then
		for i, r in ipairs(t.sorted or {}) do
			if r.account == self.marked and (i <= t.offset or i > t.offset + t:Capacity()) then t.offset = max(0, i - 2) end
		end
	end
	t:SetOffset(t.offset)
end

-- What the page shows now, with the search of the page.
function View:Export()
	if not (ns.Export.Allowed() and EL().CanSee()) then return nil end
	if self.mode == "players" then return ns.ExportBox:Open("attendance", AM.Table(ns.OfficersView.search)) end
	local m = self.model
	if not m or m.loading then return nil end
	local items = { subject = m.title .. ", " .. ns.Dates.IsoStamp(m.start) }
	for i, r in ipairs(self.rows or {}) do items[i] = r end
	return ns.ExportBox:Open("evening", items)
end

---------------------------------------------------------------------------------------------------------------------
-- The tables
---------------------------------------------------------------------------------------------------------------------
local function narrowOf(f) return V.Narrow(f:GetWidth()) or (f:GetWidth() or 0) > 0 and f:GetWidth() < View.FULL end

function View.Tip(r)
	local out = { escape(r.name) }
	local function tip(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	tip(L["EVA_COL_SAID"] .. ": " .. r.saidText)
	if r.note then tip(escape(r.note), "text-1") end
	if r.placeText ~= "" then tip(L["EVL_TITLE"] .. ": " .. r.placeText) end
	if View.model and View.model.raid then tip(L["EVA_COL_RAID"] .. ": " .. L[r.inRaid and "REVF_YES" or "REVF_NO"]) end
	if r.with then tip(L["EVA_WITH"]:format(escape((V.Who(r.with))))) end
	if r.away then tip(L["EVENTS_AWAY_NAME"]:format(escape(r.name), ns.Dates.Ymd(r.away))) end
	if r.state then tip(L["OFF_PAGE_ATTENDANCE"] .. ": " .. L[AM.BY[r.state].word], "text-1") else tip(L["EVA_NONE"]) end
	if r.why then tip(r.why) end
	if r.check then tip(L["EVA_CHECK"], "warn") end
	return out
end

local function nameColumn()
	return { id = "name", title = L["COL_NAME"], flex = 1.4, minWidth = 120, text = function(r) return escape(r.name) end, value = function(r) return r.name end,
		render = function(cell, r)
			Widgets.PaintName(cell, r.classFile)
			local red, green, blue = Theme.Color("warn")
			cell:SetText(escape(r.name) .. (r.check and " " .. ns.Assets.IconText("warning", 14, true, red, green, blue) or ""))
		end }
end

local function columns(narrow)
	local states = { id = "state", title = L["OFF_PAGE_ATTENDANCE"], width = #AM.STATES * View.BUTTON + 8, text = function(r) return r.state and L[AM.BY[r.state].word] or "" end,
		value = function(r) for i, s in ipairs(AM.STATES) do if s.id == r.state then return i end end return nil end, render = function(cell) cell:SetText("") end }
	local said = { id = "said", title = L["EVA_COL_SAID"], width = narrow and 40 or nil, flex = not narrow and 1 or nil, tip = L["EVA_COL_SAID_TIP"], text = function(r) return r.saidText end,
		render = function(cell, r) V.Marked(cell, r.saidIcon, narrow and "" or r.saidText, r.saidToken) end }
	if narrow then return { nameColumn(), said, states } end
	return { nameColumn(), said,
		{ id = "place", title = L["EVL_TITLE"], flex = 0.8, text = function(r) return r.placeText end, token = function() return "text-2" end },
		{ id = "raid", title = L["EVA_COL_RAID"], width = 104, tip = L["EVA_COL_RAID_TIP"], value = function(r) return r.inRaid and 1 or 2 end,
			text = function(r) return not (View.model and View.model.raid) and "" or L[r.inRaid and "REVF_YES" or "REVF_NO"] end,
			render = function(cell, r)
				local read = View.model and View.model.raid
				V.Marked(cell, read and r.inRaid and "check" or nil, not read and "" or L[r.inRaid and "REVF_YES" or "REVF_NO"], r.inRaid and "ok" or "text-3")
			end },
		states }
end

-- Five icons: the chosen one is filled and in its colour, the tooltip says its name and its meaning; a click again takes it away.
local function setupRow(row)
	row.states = {}
	for i, s in ipairs(AM.STATES) do
		local b = Widgets.IconButton(row, { icon = AM.ICONS[s.icon], size = View.BUTTON - 4, onClick = function() if row.data then View:Set(row.data.char, s.id) end end,
			tooltip = function() return AM.StateTip(s.id) end })
		b.on = Theme.Slice(b, "rr_fill_12", "secondary-container", "BACKGROUND")
		b.on:SetAllPoints(b)
		b.on:Hide()
		b.state, row.states[i] = s, b
	end
end

local function updateRow(row, r)
	local t = View.holder.table
	for i, c in ipairs(t.pos and t.columns or {}) do
		if c.id == "state" and t.pos[i] then
			for n, b in ipairs(row.states) do
				b:ClearAllPoints()
				b:SetPoint("LEFT", row, "LEFT", t.pos[i].x + (n - 1) * View.BUTTON, 0)
				local on = r.state == b.state.id
				b.on:SetShown(on)
				Theme.Tint(b.icon, on and b.state.token or "text-3")
			end
		end
	end
end

local function playerColumns()
	local out = { nameColumn(), { id = "evenings", title = L["EVA_COL_EVENINGS"], width = 92, align = "RIGHT", mono = true, text = function(r) return tostring(r.evenings) end, value = function(r) return r.evenings end } }
	for _, s in ipairs(AM.STATES) do
		-- the icon stands for the word, as in the evenings; the header's tooltip and the card beside say it
		local red, green, blue = Theme.Color(s.token)
		out[#out + 1] = { id = s.id, title = ns.Assets.IconText(AM.ICONS[s.icon], 16, true, red, green, blue), tip = L[s.word], width = 46, align = "RIGHT", mono = true,
			text = function(r) return tostring(r[s.id]) end, value = function(r) return r[s.id] end }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function line(parent, font, token, wrap)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap(wrap == true)
	fs.tipsWhenCut = wrap ~= true or nil
	return fs
end

local function build(f)
	View.holder = f
	f.main = Widgets.Card(f, {})
	f.modes = Widgets.Segmented(f.main, { { id = "evening", text = L["EVA_EVENING"] }, { id = "players", text = L["EVL_PLAYERS"] } }, function(id) View:SetMode(id) end)
	f.pick = Widgets.Select(f.main, { width = 270, onSelect = function(id) if not View.painting then View:Choose(id) end end })
	f.badge = Widgets.Badge(f.main, "", "neutral")
	f.read = Widgets.Button(f.main, { text = L["EVA_READ"], style = "tonal", dense = true, onClick = function() View:Read() end })
	Widgets.Tooltip.Attach(f.read, { L["EVA_READ"], { text = L["EVA_READ_TIP"], token = "text-2" } }, "BOTTOM")
	f.field = Widgets.EditBox(f.main, { width = 200, height = 32, placeholder = L["EVA_FIELD"], maxLetters = 40, onEnter = function() View:Enter() end,
		onChange = function(value) if value ~= View.query then View.query, View.nth = value, 0 View:Suggest(true) end end })
	f.field.edit:SetScript("OnTabPressed", function() View:Next() end)
	Widgets.Tooltip.Attach(f.field, function()
		local out = { L["EVA_FIELD"] }
		for i, s in ipairs(AM.STATES) do out[#out + 1] = { text = i .. ": " .. L[s.word], token = "text-1" } end
		out[#out + 1] = { text = "0: " .. L["EVA_NONE"], token = "text-1" }
		out[#out + 1] = { text = L["EVA_FIELD_KEYS"], token = "text-2" }
		return out
	end, "BOTTOM")
	f.suggest = line(f.main, "Small", "text-3")
	f.table = Widgets.DataTable(f.main, columns(narrowOf(f)), { rowHeight = 34, pool = 12, maxPool = 40, memory = "officers.attendance", sort = { id = "name", desc = false },
		emptyIcon = "fact_check", emptyText = L["EVA_EMPTY"], rowSetup = setupRow, rowUpdate = updateRow, rowTip = View.Tip, member = function(r) return r.char end,
		isSelected = function(r) return View.marked ~= nil and r.account == View.marked end })
	f.players = Widgets.DataTable(f.main, playerColumns(), { rowHeight = 32, pool = 12, maxPool = 40, memory = "officers.attendance.players", sort = { id = "name", desc = false },
		emptyIcon = "fact_check", emptyText = L["EVA_EMPTY_PLAYERS"], member = function(r) return r.char end })
	f.say = line(f.main, "Small", "text-3", true)
	f.restore = Widgets.IconButton(f.main, { icon = ns.Assets.ActionIcon("EVA_RESTORE"), dense = true, onClick = function() View:Restore() end,
		tooltip = function() return { L["EVA_RESTORE"], { text = L["EVA_RESTORE_TIP"], token = "text-2" } } end })
	f.export = Widgets.Button(f.main, { icon = ns.Assets.ActionIcon("EXPORT_BUTTON"), text = L["EXPORT_BUTTON"], style = "outlined", dense = true, onClick = function() View:Export() end })
	f.confirm = Widgets.Button(f.main, { icon = ns.Assets.ActionIcon("EVA_CONFIRM"), text = L["EVA_CONFIRM"], style = "filled", dense = true, confirm = true, onClick = function() View:Confirm() end })
	-- the card beside: the legend with the counts, what the page does, who did not come
	local c = Card.Scroller(f)
	f.side = c
	c.title = line(c.page, "H2", "text-1")
	c.lines = Card.Pool(function()
		local h = CreateFrame("Frame", nil, c.page)
		h:SetHeight(28)
		h.icon = Widgets.Icon(h, "check", 18, "ok", "ARTWORK")
		h.icon:SetPoint("LEFT", h, "LEFT", 0, 0)
		h.n = Widgets.Text(h, "Mono", "text-1", "RIGHT")
		h.n:SetPoint("RIGHT", h, "RIGHT", 0, 0)
		h.text = line(h, "Body", "text-2")
		h.text:SetPoint("LEFT", h, "LEFT", 28, 0)
		h.text:SetPoint("RIGHT", h, "RIGHT", -34, 0)
		h:EnableMouse(true)
		Widgets.Tooltip.Attach(h, function(self) return self.state and AM.StateTip(self.state) or nil end, "BOTTOM")
		return h
	end)
	c.line1, c.line2 = Widgets.Divider(c.page), Widgets.Divider(c.page)
	c.text = line(c.page, "Small", "text-2", true)
	c.head = line(c.page, "BodyMedium", "text-1")
	c.names = line(c.page, "Body", "text-1", true)
	f:HookScript("OnSizeChanged", function() if f:IsVisible() then redraw() end end)
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
local function put(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(width) end
end
local function high(fs) return max(14, fs:GetStringHeight() or 0) end

local function drawSide(c, model, rows)
	local W = View.SIDE - 2 * V.PAD
	c.page:SetWidth(W)
	local evening = View.mode == "evening"
	local counts, missing = model and model.counts or { p = 0, l = 0, s = 0, e = 0, n = 0 }, model and model.missing or {}
	if not evening then
		counts, missing = { p = 0, l = 0, s = 0, e = 0, n = 0 }, {}
		for _, r in ipairs(rows) do for _, s in ipairs(AM.STATES) do counts[s.id] = counts[s.id] + r[s.id] end end
	end
	c.title:SetText(L[evening and "EVA_THIS" or "EVA_KEPT"])
	put(c.title, c.page, 0, 0, W)
	local y = 28
	c.lines:Start()
	for _, s in ipairs(AM.STATES) do
		local h = c.lines:Next()
		h.state = s.id
		put(h, c.page, 0, y, W)
		ns.Assets.SetIcon(h.icon, AM.ICONS[s.icon])
		Theme.Tint(h.icon, s.token)
		h.text:SetText(L[s.word])
		h.n:SetText(tostring(counts[s.id]))
		y = y + 28
	end
	c.lines:Done()
	put(c.line1, c.page, 0, y + 8, W)
	y = y + 18
	local text = L[evening and "EVA_SIDE" or "EVA_SIDE_PLAYERS"]
	if evening and model and model.event and model.event.c == "raid" and ns.Integrations:Uses("fdcp") then text = text .. "\n\n" .. L["EVA_FDCP"] end
	c.text:SetText(text)
	put(c.text, c.page, 0, y, W)
	y = y + high(c.text) + 10
	local some = #missing > 0
	c.line2:SetShown(some)
	c.head:SetShown(some)
	c.names:SetShown(some)
	if some then
		put(c.line2, c.page, 0, y, W)
		c.head:SetText(L["EVA_MISSING"])
		put(c.head, c.page, 0, y + 10, W)
		local names = {}
		for i, r in ipairs(missing) do names[i] = escape(r.name) end
		c.names:SetText(table.concat(names, "\n"))
		put(c.names, c.page, 0, y + 32, W)
		y = y + 32 + high(c.names)
	end
	c:Fit(y)
end

-- What the foot says: what was just done, a newer attendance, what is not saved, who confirmed it.
function View.Foot(model, rows)
	if View.said then return View.said.text, View.said.token end
	if View.mode == "players" then return L["EVA_FOOT_PLAYERS"]:format(#rows, EL().DAYS), "text-3" end
	if not model then return "", "text-3" end
	if model.loading then return L["EVT_LOADING"], "text-3" end
	if model.newer then return AM.Text("newer"), "warn" end
	if model.changed then return L["EVA_UNSAVED"], "warn" end
	local rec = model.rec
	if rec then
		return L["EVA_BY"]:format(escape((V.Who(rec.author))), ns.Dates.Time(rec.time)) .. (ns.RecordState and ns.RecordState.Mark(EL().SET, rec.id) or ""), "text-3"
	end
	return L["EVA_HINT"], "text-3"
end

local function refresh(f, page)
	local evening = View.mode == "evening"
	local width = f:GetWidth() or 0
	local narrow = narrowOf(f)
	if width < 100 then width = 900 end
	local side = not narrow
	f.side:SetShown(side)
	f.side:ClearAllPoints()
	f.side:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.side:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.side:SetWidth(View.SIDE)
	f.main:ClearAllPoints()
	f.main:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", side and -(View.SIDE + V.GAP) or 0, 0)
	local W = width - (side and View.SIDE + V.GAP or 0) - 2 * V.PAD

	-- which evening: the chosen one while it is there, else the first
	local evenings, model, choices, there = EL():Evenings(), nil, {}, false
	for i, x in ipairs(evenings) do
		choices[i] = { id = x.key, text = ns.Dates.Stamp(x.start) .. " " .. escape(x.title) }
		there = there or x.key == View.key
	end
	if not there then View.key = nil end
	if evening and evenings[1] then
		-- it is remembered: another event that ends meanwhile does not take the place of the one that is being corrected
		View.key = View.key or evenings[1].key
		model = AM.Model(View.key)
	end
	View.model = model
	local now = nil
	for _, x in ipairs(evenings) do if x.key == View.key then now = x end end

	View.painting = true
	f.modes:Select(View.mode)
	f.pick:SetChoices(choices)
	if model then f.pick:Select(model.key, true) end
	View.painting = nil
	local items = { f.modes }
	f.pick:SetShown(evening and model ~= nil)
	f.badge:SetShown(evening and model ~= nil)
	f.read:SetShown(evening and model ~= nil and model.event ~= nil)
	if f.pick:IsShown() then
		f.pick:SetWidth(narrow and math.min(270, W) or 270)
		items[2], items[3] = f.pick, f.badge
		if model.rec then f.badge:SetBadge(L["EVA_CONFIRMED"], "ok") elseif now and not now.over then f.badge:SetBadge(L["EVT_ST_STARTED"], "accent") else f.badge:SetBadge(L["EVA_NOT_CONFIRMED"], "warn") end
		if f.read:IsShown() then items[4] = f.read end
	end
	local top = V.PAD + Widgets.Flow(f.main, items, W, 32, 8, V.PAD, V.PAD) + 8
	if f.badge:IsShown() then   -- a badge is lower than its line
		local point, rel, relPoint, x, y = f.badge:GetPoint(1)
		if point then f.badge:SetPoint(point, rel, relPoint, x, (y or 0) - 8) end
	end
	local ready = model ~= nil and not model.loading
	f.field:SetShown(ready)
	f.suggest:SetShown(ready)
	if ready then
		local wide = narrow and floor(W * 0.5) or 220
		put(f.field, f.main, V.PAD, top, wide)
		put(f.suggest, f.main, V.PAD + wide + 12, top + 9, W - wide - 12)
		top = top + 40
	end

	-- the rows
	local rows = {}
	if evening then
		local needle = ns.Normalize.Fold(page.search or "")
		for _, r in ipairs(model and model.rows or {}) do
			if needle == "" or ns.Normalize.Fold(r.name):find(needle, 1, true) then rows[#rows + 1] = r end
		end
		if f.narrow ~= narrow then
			f.narrow = narrow
			f.table:SetColumns(columns(narrow))
		end
		f.table:SetEmptyText(L[not model and "EVA_EMPTY" or model.loading and "EVT_LOADING" or needle ~= "" and "EVT_EMPTY_FILTER" or "EVA_EMPTY_LIST"])
	else rows = AM.Table(page.search) end
	View.rows = rows
	f.table:SetShown(evening)
	f.players:SetShown(not evening)

	-- the foot
	local words, token = View.Foot(model, rows)
	Widgets.Say(f.say, words, token)
	local buttons = {}
	f.export:SetShown(ns.Export.Allowed() and #rows > 0)
	f.confirm:SetShown(ready)
	f.restore:SetShown(ready)
	if ready then
		f.confirm:SetEnabled(model.ready)
		f.restore:SetEnabled(AM.drafts[model.key] ~= nil)
	end
	for _, b in ipairs({ f.restore, f.export, f.confirm }) do if b:IsShown() then buttons[#buttons + 1] = b end end
	local room, foot = 0, View.FOOT
	for _, b in ipairs(buttons) do room = room + (b:GetWidth() or 90) + 8 end
	f.say:ClearAllPoints()
	if W - room < 220 and #buttons > 0 then   -- the words above the buttons
		f.say:SetPoint("BOTTOMLEFT", f.main, "BOTTOMLEFT", V.PAD, 52)
		f.say:SetWidth(W)
		foot = 52 + high(f.say) + 8
	else
		f.say:SetPoint("LEFT", f.main, "BOTTOMLEFT", V.PAD, 26)
		f.say:SetWidth(max(60, W - room))
	end
	local last
	for i = #buttons, 1, -1 do
		buttons[i]:ClearAllPoints()
		if last then buttons[i]:SetPoint("RIGHT", last, "LEFT", -8, 0) else buttons[i]:SetPoint("RIGHT", f.main, "BOTTOMRIGHT", -V.PAD, 26) end
		last = buttons[i]
	end

	local t = evening and f.table or f.players
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", f.main, "TOPLEFT", V.PAD, -top)
	t:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -V.PAD, foot)
	t:SetData(rows, true)
	if ready then View:Suggest() end
	if side then drawSide(f.side, model, rows) end
end

if ns.OfficersView then
	ns.OfficersView.AddPage(View.PAGE, { label = L["OFF_PAGE_ATTENDANCE"], order = 32, build = build, refresh = refresh,
		visible = function() return ns.GuildEventLog ~= nil and EL().CanSee() end })
end

if ns.addon then
	ns.addon.AttendanceView = View
	if ns.Bus then
		for _, event in ipairs({ "GUILD_EVENTS_CHANGED", "GUILD_EVENTLOG_CHANGED", "RECORD_STATE_CHANGED" }) do
			ns.Bus:On(event, function() if shown() then ns.OfficersView:Changed() end end)
		end
		ns.Bus:On("GUILD_CHANGED", function() View.key, View.model, View.rows, View.said = nil, nil, nil, nil end)
		ns.Bus:On("OFFICER_PURGED", function() View.model, View.rows, View.said = nil, nil, nil end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("attendance", function(key) if ns.AttendanceView then ns.AttendanceView:Open(key) end end)
