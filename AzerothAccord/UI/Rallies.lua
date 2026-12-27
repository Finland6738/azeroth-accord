-- Rallies page of the Events view: call a PvP or world rally and answer one (M10.9; SPEC-14 §9). Lua 5.1.
--
-- Issue #384 (the layout of an accessible page): at the top one sentence says what a rally is for and who sees it. Then
-- two cards, side by side in a wide page and one under the other in a narrow one. *Call a rally*: Type (PvP or World,
-- with a line saying what the chosen one means), Meeting point, Starts, Duration, each with a visible label in the body
-- text, a preview line of what will be called, and Call a rally (off with its reason under the mouse until the meeting
-- point is written) and, while the character has an open one, Change and Close. *Rallies now*: the picker of the rallies
-- held, Coming and Not coming, and for the chosen one the meeting point, the times and who answered; with none, an empty
-- state with its icon and what to do. Every control has a tooltip. UI/Events.lua builds the page in its own pager.
-- Nothing here reads the player's position.
-- View.Model(id) reads everything now; View.Lines(model) is a plain function of it (tested offline); the frames only draw.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.RalliesView, ns.modules = View, ns.modules or {}
ns.modules.RalliesView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring = type, ipairs, tostring
local floor, max, min, ceil, concat = math.floor, math.max, math.min, math.ceil, table.concat

View.ROW_HEIGHT = 20
View.WHEEL_STEP = 3
View.TICK = 30
View.NAMES_PER_LINE = 8
View.AHEADS = { 0, 900, 1800, 3600, 7200 }
View.DURATIONS = { 900, 1800, 3600, 7200 }
View.SIDE_BY_SIDE = 860    -- a page at least this wide has the two cards side by side
View.FORM_WIDTH = 440      -- the card Call a rally there
View.GAP = 12
View.INTRO = 40            -- the two lines of the sentence at the top
View.LABEL = 20            -- a field's label

local function R() return ns.Rallies end
local function on() return R() ~= nil and R().Enabled() end
local function name(guid) return ns.Groups.ShortName(guid) end

function View.KindText(kind) return L["RALLY_KIND_" .. tostring(kind):upper()] end

-- "now", "15 min", "1 h", "1 h 20" (issue #384: whole hours without the "00")
function View.SpanText(seconds)
	if seconds <= 0 then return L["RALLY_NOW"] end
	local m = ceil(seconds / 60)
	if m < 60 then return L["GRP_MINUTES"]:format(m) end
	if m % 60 == 0 then return L["RALLY_HOURS"]:format(m / 60) end
	return L["GRP_HOURS"]:format(floor(m / 60), m % 60)
end

-- The buttons of Starts: "Now", "In 15 min", "In 1 h".
function View.AheadText(seconds)
	if seconds <= 0 then return L["RALLY_AHEAD_NOW"] end
	return L["RALLY_AHEAD_IN"]:format(View.SpanText(seconds))
end

-- The preview line of the form (issue #384): what Call a rally will call, or why it cannot yet. values = View:Values().
function View.Preview(values)
	local text = ns.Groups.CleanText(values.text, R().MAX_TEXT)
	if text == "" then return L["RALLY_ERR_TEXT"], false end
	local ahead = values.ahead or R().AHEAD
	local duration = values.duration or R().DURATION
	return L["RALLY_PREVIEW_" .. tostring(values.kind or "pvp"):upper()]:format(text, View.AheadText(ahead):lower(),
		View.SpanText(duration)), true
end

function View.ErrorText(why)
	return rawget(L, "RALLY_ERR_" .. tostring(why):upper()) or L["RALLY_ERR_OTHER"]:format(tostring(why))
end

-- What the state of a rally says: "starts in 12 min", "on, ends in 20 min", "ended", "closed".
function View.StateText(rec, status, t)
	if status == "soon" then return L["RALLY_STATE_SOON"]:format(View.SpanText(rec.start - t)) end
	if status == "on" then return L["RALLY_STATE_ON"]:format(View.SpanText(rec.ends - t)) end
	return L["RALLY_STATE_" .. status:upper()]
end

-- Everything the page shows, for the rally `id` (nil or gone: the first one).
function View.Model(id)
	local Rm = R()
	local m = { rallies = Rm:List(), own = Rm:Own(), now = ns.Compat.ServerTime() }
	for _, e in ipairs(m.rallies) do
		if e.rec.id == id then m.chosen = e end
	end
	m.chosen = m.chosen or m.rallies[1]
	for _, e in ipairs(m.rallies) do e.coming = #Rm:Answers(e.rec.id).yes end
	if m.chosen then
		local rec = m.chosen.rec
		local answers = Rm:Answers(rec.id)
		m.coming, m.notComing = {}, {}
		for i, guid in ipairs(answers.yes) do m.coming[i] = name(guid) end
		for i, guid in ipairs(answers.no) do m.notComing[i] = name(guid) end
		m.mine = Rm:Mine(rec.id)
		m.isOwn = rec.author == ns.Compat.Player.GUID()
		m.canAnswer = not m.isOwn and (m.chosen.status == "soon" or m.chosen.status == "on")
	end
	return m
end

-- { { text, heading?, sub?, muted?, indent? } } under the picker.
function View.Lines(m)
	local out = {}
	local function add(text, kind)
		local l = { text = text }
		if kind then l[kind] = true end
		out[#out + 1] = l
	end
	local e = m.chosen
	if not e then
		add(L["RALLY_NONE"], "muted")
		return out
	end
	local rec = e.rec
	add(L["RALLY_ROW_" .. rec.kind:upper()]:format(rec.text), "heading")
	add(L["RALLY_BY"]:format(name(rec.author), ns.Rallies.Clock(rec.start), ns.Rallies.Clock(rec.ends)))
	out[#out].tip = ns.Dates.RealmTip(rec.start)
	add(View.StateText(rec, e.status, m.now), "sub")
	if m.isOwn then add(L["RALLY_YOURS"], "muted")
	elseif m.mine then add(L["RALLY_MINE_" .. m.mine:upper()], "muted") end
	local function names(head, list)
		add(head:format(#list), "sub")
		for i = 1, #list, View.NAMES_PER_LINE do
			local part = {}
			for j = i, min(#list, i + View.NAMES_PER_LINE - 1) do part[#part + 1] = list[j] end
			add(concat(part, ", "), "indent")
		end
	end
	names(L["RALLY_COMING_LIST"], m.coming)
	names(L["RALLY_NOT_COMING_LIST"], m.notComing)
	-- every rally held, as a table (ui-style §9.9): a click chooses one
	add(L["RALLY_LIST"], "sub")
	for _, other in ipairs(m.rallies) do
		local r = other.rec
		local cells = { when = ns.Rallies.Clock(r.start), kind = View.KindText(r.kind), where = r.text, by = name(r.author),
			coming = tostring(other.coming or 0), state = View.StateText(r, other.status, m.now) }
		out[#out + 1] = { table = "rallies.list", key = r.id, selected = r.id == rec.id, cells = cells, caller = r.author, keys = { when = r.start },
			text = concat({ cells.when, cells.kind, cells.where, cells.by }, " · ") }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------------------------------------------------
function View:Say(text)
	self.said = text
	if self.frame then self.frame.message:SetText(text or "") end
end

local function result(self, ok, why, done)
	self:Say(ok and done or View.ErrorText(why))
	self:Redraw()
	return ok, why
end

-- The values of the form; a start or a duration not chosen is nil (the default of a call, "unchanged" for a change).
function View:Values()
	local f = self.frame
	if not f then return {} end
	return { kind = self.kind, text = f.where:GetText(), ahead = self.ahead, duration = self.duration }
end

function View:Call(values)
	local rec, why = R():Call(values or self:Values())
	if rec then self.chosen, self.ahead, self.duration, self.loaded = rec.id, nil, nil, nil end
	return result(self, rec and true or false, why, L["RALLY_CALLED"])
end

function View:Change(values)
	local own = R():Own()
	if not own then return result(self, false, "missing") end
	local rec, why = R():Update(own.id, values or self:Values())
	if rec then self.chosen, self.ahead, self.duration = rec.id, nil, nil end
	return result(self, rec and true or false, why, L["RALLY_CHANGED_DONE"])
end

function View:Close()
	local own = R():Own()
	if not own then return result(self, false, "missing") end
	local ok, why = R():Close(own.id)
	return result(self, ok and true or false, why, L["RALLY_CLOSED_DONE"])
end

function View:Answer(answer)
	local m = View.Model(self.chosen)
	if not m.chosen then return result(self, false, "missing") end
	local ok, why = R():Answer(m.chosen.rec.id, answer)
	return result(self, ok, why, L["RALLY_MINE_" .. answer:upper()])
end

function View:Choose(id)
	self.chosen = id
	if self.frame then self.frame.list.offset = 0 end
	self:Redraw()
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
-- The table of the rallies held (ui-style §9.9).
local function tables()
	local function column(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		["rallies.list"] = { memory = "rallies.list", columns = {
			column("when", "RALLY_COL_WHEN", { width = 80, mono = true, tip = ns.Dates.ColumnTip() }), column("kind", "RALLY_COL_KIND", { width = 70 }),
			column("where", "RALLY_COL_WHERE", { flex = 2 }), column("by", "RALLY_COL_BY", { flex = 1 }),
			column("coming", "RALLY_COL_COMING", { width = 80, align = "RIGHT", mono = true }),
			column("state", "RALLY_COL_STATE", { flex = 1.4 }) },
			isSelected = function(l) return l.selected == true end,
			onRowClick = function(l) View:Choose(l.key) end, member = function(l) return l.caller end,
			rowSetup = function(row)
				ns.Dates.HoverTip(row, function(l)
					local zone = l.keys and ns.Dates.RealmTip(l.keys.when)
					return zone and { l.cells.where, l.cells.when, { text = zone, token = "text-3" } } or nil
				end)
			end },
	}
end

local function opened(f)
	if not f.ticker then
		if ns.Roster then ns.Roster:Watch() end
		f.ticker = ns.Compat.NewTicker(View.TICK, function() View:Redraw() end) or true
	end
	R():Ask(true)   -- the rallies called while this client was away, with their answers
	View:Redraw()
end

local function closed(f)
	if not f.ticker then return end
	if ns.Roster then ns.Roster:Unwatch() end
	if type(f.ticker) == "table" then f.ticker:Cancel() end
	f.ticker = nil
end

-- A label in the body text and colour (issue #384: never a faint small one).
local function label(parent, key)
	local fs = Widgets.Text(parent, "BodyMedium", "text-1", "LEFT")
	fs:SetText(L[key])
	return fs
end

local function tip(frame, lines)
	if frame.SetMotionScriptsWhileDisabled then frame:SetMotionScriptsWhileDisabled(true) end
	Widgets.Tooltip.Attach(frame, lines, "BOTTOM")
end

function View:Build(f)
	self.frame = f
	self.kind = self.kind or R().KINDS[1]
	-- what the page is for (issue #384)
	f.intro = Widgets.Text(f, "Body", "text-2", "LEFT")
	if f.intro.SetWordWrap then f.intro:SetWordWrap(true) end
	f.intro:SetText(L["RALLY_INTRO"])

	-- the card "Call a rally"
	local form = Widgets.Card(f, { fill = "surface-1" })
	f.form = form
	form.icon = Widgets.Icon(form, "location_on", 20, "text-1", "ARTWORK")
	ns.Assets.SetIcon(form.icon, "location_on", true)
	form.title = Widgets.Text(form, "H2", "text-1", "LEFT")
	form.title:SetText(L["RALLY_FORM_TITLE"])
	form.kindLabel = label(form, "RALLY_FIELD_KIND")
	f.kind = Widgets.Segmented(form, { { id = "pvp", text = View.KindText("pvp") }, { id = "world", text = View.KindText("world") } },
		function(id) View.kind = id; View:Redraw() end)
	f.kind:Select(self.kind)
	tip(f.kind, function() return { L["RALLY_FIELD_KIND"], L["RALLY_KIND_HINT_PVP"], L["RALLY_KIND_HINT_WORLD"] } end)
	form.kindHint = Widgets.Text(form, "Small", "text-2", "LEFT")
	form.whereLabel = label(form, "RALLY_FIELD_WHERE")
	f.where = Widgets.EditBox(form, { width = 360, dense = true, maxLetters = R().MAX_TEXT, placeholder = L["RALLY_WHERE_HINT"],
		onChange = function(_, user) if user and not View.painting then View:Redraw() end end,
		onEnter = function() if View:Ready() then View:Call() end end })
	tip(f.where.edit, function() return { L["RALLY_FIELD_WHERE"], L["RALLY_WHERE_TIP"] } end)
	form.aheadLabel = label(form, "RALLY_FIELD_START")
	local function spans(list, text, onSelect)
		local items = {}
		for i, s in ipairs(list) do items[i] = { id = s, text = text(s) } end
		return Widgets.Segmented(form, items, function(s) onSelect(s); View:Redraw() end)
	end
	f.ahead = spans(View.AHEADS, View.AheadText, function(s) View.ahead = s end)
	tip(f.ahead, function() return { L["RALLY_FIELD_START"], L["RALLY_START_TIP"] } end)
	form.durationLabel = label(form, "RALLY_FIELD_DURATION")
	f.duration = spans(View.DURATIONS, View.SpanText, function(s) View.duration = s end)
	tip(f.duration, function() return { L["RALLY_FIELD_DURATION"], L["RALLY_DURATION_TIP"] } end)
	form.preview = Widgets.Text(form, "Body", "text-1", "LEFT")
	if form.preview.SetWordWrap then form.preview:SetWordWrap(true) end
	f.call = Widgets.Button(form, { icon = ns.Assets.ActionIcon("RALLY_CALL"), text = L["RALLY_CALL"], style = "filled", dense = true,
		onClick = function() View:Call() end })
	-- off until the meeting point is written: the reason under the mouse
	tip(f.call, function() return View:Ready() and { L["RALLY_CALL"], L["RALLY_CALL_TIP"] } or { L["RALLY_CALL"], { text = L["RALLY_ERR_TEXT"], token = "warn" } } end)
	f.change = Widgets.Button(form, { icon = ns.Assets.ActionIcon("RALLY_CHANGE"), text = L["RALLY_CHANGE"], style = "tonal", dense = true, onClick = function() View:Change() end })
	tip(f.change, function() return { L["RALLY_CHANGE"], L["RALLY_CHANGE_TIP"] } end)
	f.close = Widgets.Button(form, { text = L["RALLY_CLOSE"], style = "outlined", dense = true, onClick = function() View:Close() end })
	tip(f.close, function() return { L["RALLY_CLOSE"], L["RALLY_CLOSE_TIP"] } end)
	f.message = Widgets.Text(form, "Body", "text-2", "LEFT")

	-- the card "Rallies now"
	local held = Widgets.Card(f, { fill = "surface-1" })
	f.held = held
	held.icon = Widgets.Icon(held, "group", 20, "text-1", "ARTWORK")
	ns.Assets.SetIcon(held.icon, "group", true)
	held.title = Widgets.Text(held, "H2", "text-1", "LEFT")
	held.title:SetText(L["RALLY_HELD_TITLE"])
	f.picker = Widgets.Select(held, { width = 360, onSelect = function(id)
		if View.painting then return end
		View:Choose(id)
	end })
	tip(f.picker, function() return { L["RALLY_PICKER_TIP"] } end)
	f.yes = Widgets.Button(held, { icon = ns.Assets.ActionIcon("RALLY_COMING"), text = L["RALLY_COMING"], style = "tonal", dense = true, onClick = function() View:Answer("yes") end })
	tip(f.yes, function() return { L["RALLY_COMING"], L["RALLY_ANSWER_TIP"] } end)
	f.no = Widgets.Button(held, { icon = ns.Assets.ActionIcon("RALLY_NOT_COMING"), text = L["RALLY_NOT_COMING"], style = "outlined", dense = true, onClick = function() View:Answer("no") end })
	tip(f.no, function() return { L["RALLY_NOT_COMING"], L["RALLY_ANSWER_TIP"] } end)
	-- the empty state: an icon, the sentence and what to do
	held.emptyIcon = Widgets.Icon(held, "location_on", 32, "text-3", "ARTWORK")
	held.empty = Widgets.Text(held, "Body", "text-2", "CENTER")
	if held.empty.SetWordWrap then held.empty:SetWordWrap(true) end
	f.list = Widgets.Sheet(held, { rowHeight = View.ROW_HEIGHT, wheelStep = View.WHEEL_STEP, defaultRows = 10,
		tables = tables(), paint = function(fs, l)
			fs:SetFontObject(Theme.Font(l.heading and "H2" or l.sub and "BodyMedium" or "Body"))
			Theme.Text(fs, l.heading and "text-1" or l.muted and "text-3" or "text-2")
		end, indent = function(l) return l.indent and 12 or 0 end })
	f:SetScript("OnShow", function() opened(f) end)
	f:SetScript("OnHide", function() closed(f) end)
	f:SetScript("OnSizeChanged", function() if View.model then View:Layout() end end)
	opened(f)   -- the shell builds the page on screen: no OnShow comes first
end

-- Whether Call a rally may be pressed now: the meeting point is written.
function View:Ready()
	local f = self.frame
	return f ~= nil and ns.Groups.CleanText(f.where:GetText(), R().MAX_TEXT) ~= ""
end

local function at(region, parent, x, y)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

-- Places the two cards for the page's width: side by side, or one under the other (issue #384, narrow guild panel).
function View:Layout()
	local f = self.frame
	if not f then return end
	local width, height = f:GetWidth() or 0, f:GetHeight() or 0
	if width < 100 then width = 900 end
	if height < 100 then height = 560 end
	f.intro:ClearAllPoints()
	f.intro:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.intro:SetWidth(width)
	local top = View.INTRO
	local wide = width >= View.SIDE_BY_SIDE
	local formWidth = wide and View.FORM_WIDTH or width
	local form, held = f.form, f.held
	local pad = Widgets.CARD_PAD
	local inner = formWidth - 2 * pad
	-- the form, from the top
	at(form.icon, form, pad, pad + 2)
	at(form.title, form, pad + 28, pad + 2)
	local y = pad + 32 + 8
	at(form.kindLabel, form, pad, y); y = y + View.LABEL
	at(f.kind, form, pad, y); y = y + 32 + 4
	at(form.kindHint, form, pad, y); form.kindHint:SetWidth(inner); y = y + 18 + 8
	at(form.whereLabel, form, pad, y); y = y + View.LABEL
	f.where:SetWidth(min(inner, 420))
	at(f.where, form, pad, y); y = y + Widgets.HEIGHT.dense + 8
	at(form.aheadLabel, form, pad, y); y = y + View.LABEL
	at(f.ahead, form, pad, y); y = y + 32 + 8
	at(form.durationLabel, form, pad, y); y = y + View.LABEL
	at(f.duration, form, pad, y); y = y + 32 + 10
	at(form.preview, form, pad, y); form.preview:SetWidth(inner); y = y + 34
	at(f.call, form, pad, y)
	f.change:ClearAllPoints(); f.change:SetPoint("LEFT", f.call, "RIGHT", 8, 0)
	f.close:ClearAllPoints(); f.close:SetPoint("LEFT", f.change, "RIGHT", 8, 0)
	y = y + Widgets.HEIGHT.dense + 6
	at(f.message, form, pad, y); f.message:SetWidth(inner); y = y + 18
	local formHeight = y + pad - 6
	form:ClearAllPoints()
	form:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	form:SetSize(formWidth, formHeight)
	-- the rallies held: beside the form, or under it
	held:ClearAllPoints()
	if wide then
		held:SetPoint("TOPLEFT", f, "TOPLEFT", formWidth + View.GAP, -top)
	else
		held:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(top + formHeight + View.GAP))
	end
	held:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	local heldWidth = wide and (width - formWidth - View.GAP) or width
	local hInner = heldWidth - 2 * pad
	at(held.icon, held, pad, pad + 2)
	at(held.title, held, pad + 28, pad + 2)
	local hy = pad + 32 + 8
	f.picker:SetWidth(max(120, min(360, hInner - 2 * 128)))
	at(f.picker, held, pad, hy)
	f.yes:ClearAllPoints(); f.yes:SetPoint("LEFT", f.picker, "RIGHT", 8, 0)
	f.no:ClearAllPoints(); f.no:SetPoint("LEFT", f.yes, "RIGHT", 8, 0)
	local listTop = f.picker:IsShown() and hy + 32 + 10 or hy
	f.list:ClearAllPoints()
	f.list:SetPoint("TOPLEFT", held, "TOPLEFT", pad, -listTop)
	f.list:SetPoint("BOTTOMRIGHT", held, "BOTTOMRIGHT", -pad, pad)
	held.emptyIcon:ClearAllPoints()
	held.emptyIcon:SetPoint("TOP", held, "TOP", 0, -(hy + 8))
	held.empty:ClearAllPoints()
	held.empty:SetPoint("TOP", held.emptyIcon, "BOTTOM", 0, -8)
	held.empty:SetWidth(max(hInner, 60))
end

-- The form follows the character's open rally the first time it shows, and again when that rally changes.
local function fill(f, own)
	local id = own and own.id or "none"
	if View.loaded == id then return end
	View.loaded = id
	if own then
		View.kind = own.kind
		f.kind:Select(own.kind)
		f.where:SetText(own.text)
	end
	View.ahead, View.duration = nil, nil
	f.ahead:Clear()
	f.duration:Clear()
	if not own then   -- a new call shows what it will be; a change leaves the times as they are unless chosen
		f.ahead:Select(R().AHEAD)
		f.duration:Select(R().DURATION)
	end
end

function View:Redraw()
	local f = self.frame
	if not (f and f.list and on()) then return end   -- f.list: the page is built
	local m = View.Model(self.chosen)
	self.model = m
	self.painting = true
	fill(f, m.own)
	local choices = {}
	for i, e in ipairs(m.rallies) do
		choices[i] = { id = e.rec.id, text = ns.Rallies.Clock(e.rec.start) .. "  " .. View.KindText(e.rec.kind) .. "  " .. e.rec.text }
	end
	f.picker:SetChoices(choices)
	f.picker:SetShown(#choices > 0)
	if m.chosen then f.picker:Select(m.chosen.rec.id, true) end
	self.painting = false
	f.yes:SetShown(m.canAnswer == true)
	f.no:SetShown(m.canAnswer == true)
	f.change:SetShown(m.own ~= nil)
	f.close:SetShown(m.own ~= nil)
	f.message:SetText(self.said or "")
	-- issue #384: the kind's meaning, the preview, Call off until the meeting point is written
	f.form.kindHint:SetText(L["RALLY_KIND_HINT_" .. tostring(self.kind or "pvp"):upper()])
	local values = self:Values()
	local preview, ready = View.Preview(values)
	f.form.preview:SetText(preview)
	Theme.Text(f.form.preview, ready and "text-1" or "warn")
	f.call:SetEnabled(ready)
	f.change:SetEnabled(ready)
	-- no rally: the empty state in place of the list
	local empty = #m.rallies == 0
	f.held.emptyIcon:SetShown(empty)
	f.held.empty:SetShown(empty)
	f.held.empty:SetText(L["RALLY_NONE"] .. "\n" .. L["RALLY_NONE_HINT"])
	f.list:SetShown(not empty)

	local lines = View.Lines(m)
	self.shown = lines
	f.list:SetLines(lines)
	self:Layout()
end

function View:Scroll(delta)
	local f = self.frame
	return f ~= nil and f.list:Scroll(delta)
end

-- Opens the Rallies page (the Events destination, id `groups`, since M13.7), with rally `id` chosen (the notice, the row of the
-- Action Center).
function View:Open(id)
	if not on() then return false end
	if id then self.chosen = id end
	if not (ns.Shell and ns.Shell:OpenView("rallies")) then return false end
	if self.frame and self.frame:IsVisible() then self:Redraw() end
	return true
end

function View:Changed()
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("rallies", { label = L["EVENTS_PAGE_RALLIES"], order = 48, dest = "groups", visible = on,
		build = function(f) View:Build(f) end, onRefresh = function() R():Ask(true, true) end,
		redraw = function() View:Redraw() end })
end

if ns.addon then
	ns.addon.RalliesView = View
	if ns.Bus then
		local function changed() if on() then View:Changed() end end
		ns.Bus:On("RALLY_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.chosen, View.said, View.loaded = nil, nil, nil
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("rally", function(id) if ns.RalliesView then ns.RalliesView:Open(id) end end)
