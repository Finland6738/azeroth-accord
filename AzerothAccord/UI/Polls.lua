-- PollsView: the "Polls" page of the Community destination and the New poll window (M14.4; SPEC-18 §5.6; SPEC-10 Q59, Q60;
-- ui-style §9.11). Lua 5.1.
-- Chips choose the open polls or those closed in the last 30 days. Every column of the table sorts (ui-style §9.9). A
-- click on a row opens its detail under the table: the choices as a radio list and Vote (the one filled button of the
-- page; the second click, Confirm, sends it: a vote cannot be changed), or the totals with a thin bar per choice once they
-- may be seen, the number of voters always. Nobody sees who voted for what: "Your vote" comes from this computer only.
-- Officers have New poll (tonal) in the toolbar and, on an open poll, Extend and Cancel poll (the second click, Confirm).
-- Only with the switch "bulletin".
--   View.ClosesText(row), View.YouText(row), View.TotalLine(row, i), View.HiddenText(row)   plain texts
--   View:Select(id), View:Choose(i), View:PressVote(), View:PressCancel(), View:Extend()
--   View:OpenNew(), View:AddOption(), View:Place()     the window
--   View:Open(id)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.PollsView, ns.modules = View, ns.modules or {}
ns.modules.PollsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, tonumber, floor, max, min, date = ipairs, tostring, tonumber, math.floor, math.max, math.min, date

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 40
View.DETAIL_HEIGHT = 236     -- the question, the totals of six choices, the buttons, the status line
View.CHOICE = 32             -- a choice to click (ui-style §9.5: at least 32); the detail grows to hold them
View.AROUND = 118            -- what lies over and under the choices: the question, the status and the buttons
View.LINE = 22               -- one choice of the totals
View.WIDTH, View.HEIGHT = 460, 560
View.REFRESH_DELAY = 0.4
View.DAY_CHOICES = { 1, 3, 7 }

View.show = "open"           -- "open" | "closed"
View.search = ""
View.selected = nil          -- the id of the selected poll
View.choice = nil            -- the choice picked in the radio list
View.armed = nil             -- "vote" | "cancel": the first click was made
View.error = nil

local function P() return ns.Polls end
local function now() return ns.Compat.ServerTime() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local function stamp(t) return ns.Dates.Time(t) end

function View.ClosesText(row)
	if row.status == "cancelled" then return L["POLL_CANCELLED"] end
	if row.status == "closed" then return L["POLL_CLOSED_ON"]:format(stamp(row.closes)) end
	return L["POLL_CLOSES_IN"]:format(P().LeftText(row.closes - now()))
end

function View.YouText(row)
	if row.you == "voted" then return L["POLL_YOU_VOTED"] end
	if row.you == "pending" then return L["POLL_YOU_PENDING"] end
	if row.you == "none" then return L["POLL_YOU_NONE"] end
	return ""
end

local function youToken(row)
	if row.you == "pending" then return "warn" end
	if row.you == "none" then return "accent-text" end
	return "text-3"
end

-- "Saturday · 7 · 35 %" for the choice `i` of a row whose totals are shown.
function View.TotalLine(row, i)
	local n = row.counts and row.counts[i] or 0
	local pct = row.voters > 0 and floor(n * 100 / row.voters + 0.5) or 0
	return L["POLL_TOTAL"]:format(n, pct)
end

-- Why the totals per choice are not there yet, or nil.
function View.HiddenText(row)
	if row.shown or row.status == "cancelled" then return nil end
	if row.why == "few" then return L["POLL_RESULTS_FROM"]:format(P().LIVE_MIN) end
	return L["POLL_RESULTS_AT_END"]:format(P().LeftText(row.closes - now()))
end

-- What the voter's own line says ("You voted: Saturday"), from this computer only.
function View.MineText(row)
	if row.you == "voted" and row.mine then return L["POLL_YOU_VOTED_FOR"]:format(escape(row.options[row.mine])) end
	if row.you == "voted" then return L["POLL_YOU_VOTED_ELSEWHERE"] end
	if row.you == "pending" then return L["POLL_PENDING_HINT"] end
	if row.dropped == "closed" then return L["POLL_DROPPED_CLOSED"] end
	if row.dropped then return L["POLL_DROPPED"] end
	return nil
end

local ERRORS = { off = "POLL_ERR_OTHER", guild = "NOT_IN_GUILD", authority = "POLL_ERR_AUTHORITY", demo = "POLL_ERR_DEMO",
	question = "POLL_ERR_QUESTION", options = "POLL_ERR_OPTIONS", option = "POLL_ERR_OPTION", same = "POLL_ERR_SAME",
	hours = "POLL_ERR_DAYS", results = "POLL_ERR_OTHER", limit = "POLL_ERR_LIMIT", missing = "POLL_ERR_MISSING",
	state = "POLL_ERR_CLOSED", closed = "POLL_ERR_CLOSED", voted = "POLL_YOU_VOTED", pending = "POLL_YOU_PENDING",
	pick = "POLL_ERR_PICK", locked = "POLL_ERR_DAYS" }

function View.ErrorText(why)
	local M = P()
	if why == "question" then return L[ERRORS[why]]:format(M.Q_MAX) end
	if why == "option" then return L[ERRORS[why]]:format(M.OPTION_MAX) end
	if why == "options" then return L[ERRORS[why]]:format(M.MIN_OPTIONS, M.MAX_OPTIONS) end
	if why == "hours" or why == "locked" then return L[ERRORS[why]]:format(M.MAX_DAYS) end
	if why == "limit" then return L[ERRORS[why]]:format(M.MAX_OPEN) end
	return L[ERRORS[why] or "POLL_ERR_OTHER"]
end

function View.TipLines(row)
	local out = { escape(row.q) }
	local function add(text, token) if text then out[#out + 1] = { text = text, token = token or "text-2" } end end
	add(View.ClosesText(row))
	add(L["POLL_VOTERS"]:format(row.voters))
	add(L["POLL_BY"]:format(escape(row.name)), "text-3")
	add(View.MineText(row), "text-3")
	if row.status == "closed" then add(ns.Dates.RealmTip(row.closes), "text-3") end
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
	self:Redraw()
end

function View:Select(id)
	if self.selected ~= id then self.selected, self.choice, self.armed, self.error = id, nil, nil, nil end
	self:Redraw()
end

function View:Choose(i)
	if self.choice ~= i then self.choice, self.armed, self.error = i, nil, nil end
	self:Redraw()
end

-- Vote: the first click asks (the button says Confirm: a vote cannot be changed), the second one queues it.
function View:PressVote()
	local id = self.selected
	if not id then return false, "missing" end
	if not self.choice then
		self.error = View.ErrorText("pick")
		self:Redraw()
		return false, "pick"
	end
	if self.armed ~= "vote" then
		self.armed, self.error = "vote", nil
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local ok, why = P():Vote(id, self.choice)
	self.error = not ok and View.ErrorText(why) or nil
	self:Redraw()
	if not ok then return false, why end
	return true
end

-- Cancel poll: the first click asks, the second one writes it.
function View:PressCancel()
	local id = self.selected
	if not id then return false, "missing" end
	if self.armed ~= "cancel" then
		self.armed, self.error = "cancel", nil
		self:Redraw()
		return "armed"
	end
	self.armed = nil
	local rec, why = P():Cancel(id)
	self.error = not rec and View.ErrorText(why) or nil
	self:Redraw()
	if not rec then return false, why end
	return true
end

-- Extend: the closing moves a day later (at most 14 days after the poll was opened).
function View:Extend()
	local id = self.selected
	if not id then return false, "missing" end
	local row = P():Get(id)
	local hours = row and min(24, floor((row.created + P().MAX_DAYS * 86400 - row.closes) / 3600)) or 0
	local rec, why = P():Extend(id, max(hours, 0))
	self.armed, self.error = nil, not rec and View.ErrorText(why) or nil
	self:Redraw()
	if not rec then return false, why end
	return true
end

function View:Open(id)
	if not (P() and P().Enabled() and ns.Shell) then return false end
	local row = id and P():Get(id)
	if row then
		self.show = row.status == "open" and "open" or "closed"
		self.selected, self.choice, self.armed, self.error, self.search = row.id, nil, nil, nil, ""
	end
	local shown = ns.Shell:OpenView("polls") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("question", "POLL_COL_QUESTION", { flex = 1, text = function(r) return escape(r.q) end, value = function(r) return r.q end,
			token = function(r) return r.status == "open" and "text-1" or "text-3" end }),
		col("closes", "POLL_COL_CLOSES", { tip = ns.Dates.ColumnTip(), width = 170, text = View.ClosesText, value = function(r) return r.closes end,
			token = function(r) return r.status == "open" and "text-2" or "text-3" end }),
		col("votes", "POLL_COL_VOTES", { width = 70, text = function(r) return tostring(r.voters) end,
			value = function(r) return r.voters end, token = function() return "text-2" end }),
		col("you", "POLL_COL_YOU", { width = 100, text = View.YouText, token = youToken,
			value = function(r) return r.you == "none" and 1 or r.you == "pending" and 2 or r.you == "voted" and 3 or 4 end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

local function buildDetail(f)
	local d = CreateFrame("Frame", nil, f)
	d:SetHeight(View.DETAIL_HEIGHT)
	d:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	d:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	d.line = Widgets.Divider(d, "BORDER")
	d.line:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
	d.line:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
	d.q = Widgets.Text(d, "Body", "text-1", "LEFT")
	d.q:SetPoint("TOPLEFT", d, "TOPLEFT", 4, -10)
	d.q:SetPoint("RIGHT", d, "RIGHT", -4, 0)
	d.q:SetWordWrap(false)
	d.info = Widgets.Text(d, "Small", "text-2", "LEFT")
	d.info:SetPoint("TOPLEFT", d.q, "BOTTOMLEFT", 0, -4)
	d.info:SetPoint("RIGHT", d, "RIGHT", -4, 0)
	d.info:SetWordWrap(false)
	-- the radio list of the choices
	d.choices = Widgets.ChoiceList(d, { rows = 6, rowHeight = View.CHOICE, width = 300, onSelect = function(i) View:Choose(i) end })
	d.choices:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -50)
	-- the totals: a label, a thin bar and the figures per choice
	d.totals = {}
	for i = 1, 6 do
		local y = -50 - (i - 1) * View.LINE
		local t = {}
		t.label = Widgets.Text(d, "Small", "text-1", "LEFT")
		t.label:SetPoint("TOPLEFT", d, "TOPLEFT", 4, y)
		t.label:SetWidth(220)
		t.label:SetWordWrap(false)
		t.bar = Widgets.ThinBar(d, { height = 6, width = 200 })
		t.bar:SetPoint("TOPLEFT", d, "TOPLEFT", 232, y - 5)
		t.figure = Widgets.Text(d, "MonoSmall", "text-2", "LEFT")
		t.figure:SetPoint("LEFT", t.bar, "RIGHT", 12, 0)
		t.mark = Widgets.Text(d, "Small", "accent-text", "LEFT")
		t.mark:SetPoint("LEFT", t.figure, "RIGHT", 12, 0)
		d.totals[i] = t
	end
	d.hidden = Widgets.Text(d, "Small", "text-3", "LEFT")
	d.hidden:SetPoint("TOPLEFT", d, "TOPLEFT", 4, -50)
	d.hidden:SetPoint("RIGHT", d, "RIGHT", -4, 0)
	d.status = Widgets.Text(d, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 4, 44)
	d.status:SetPoint("RIGHT", d, "RIGHT", -4, 0)
	d.status:SetWordWrap(true)
	d.vote = Widgets.Button(d, { confirm = true, icon = ns.Assets.ActionIcon("POLL_VOTE"), text = L["POLL_VOTE"], style = "filled", dense = true, onClick = function() View:PressVote() end })
	d.vote:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 6)
	d.extend = Widgets.Button(d, { text = L["POLL_EXTEND"], style = "tonal", dense = true, onClick = function() View:Extend() end })
	d.extend:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 6)
	d.cancel = Widgets.Button(d, { confirm = true, text = L["POLL_CANCEL"], style = "outlined", dense = true, onClick = function() View:PressCancel() end })
	d.cancel:SetPoint("LEFT", d.extend, "RIGHT", 8, 0)
	f.detail = d
end

local function drawDetail(f, row)
	local d = f.detail
	local showChoices = row ~= nil and row.canVote
	d.choices:SetShown(showChoices)
	d.vote:SetShown(showChoices)
	-- the choices of a poll that can be answered are as high as they are many: the detail makes room, the table gives it
	local choices = showChoices and (math.min(6, #row.options) * View.CHOICE + 8) or 0
	local height = math.max(View.DETAIL_HEIGHT, showChoices and (choices + View.AROUND) or 0)
	if showChoices then d.choices:SetHeight(choices) end
	d:SetHeight(height)
	if f.table then f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, height + 4) end
	for _, t in ipairs(d.totals) do t.label:Hide() t.bar:Hide() t.figure:Hide() t.mark:Hide() end
	d.hidden:Hide()
	if not row then
		say(d.q, L["POLL_PICK"], "text-3")
		say(d.info, "")
		say(d.status, View.error or "", "err")
		d.extend:Hide()
		d.cancel:Hide()
		return
	end
	say(d.q, escape(row.q), "text-1")
	local closes = View.ClosesText(row)
	if row.status == "closed" then closes = ns.Dates.Noted(closes, row.closes) end
	say(d.info, L["POLL_INFO"]:format(closes, L["POLL_VOTERS"]:format(row.voters), escape(row.name)), "text-2")
	if showChoices then
		local list = {}
		for i, o in ipairs(row.options) do list[i] = { id = i, text = escape(o) } end
		d.choices:SetChoices(list)
		if View.choice then d.choices:Select(View.choice) else d.choices:Clear() end
		d.vote:SetLabel(L[View.armed == "vote" and "POLL_CONFIRM" or "POLL_VOTE"])
	elseif row.status ~= "cancelled" then
		local hidden = View.HiddenText(row)
		for i, o in ipairs(row.options) do
			local t = d.totals[i]
			if not t then break end
			t.label:SetText(escape(o))
			Theme.Text(t.label, row.mine == i and "accent-text" or "text-1")
			t.label:Show()
			if not hidden then
				local n = row.counts and row.counts[i] or 0
				t.bar:SetFraction(row.voters > 0 and n / row.voters or 0)
				Theme.Fill(t.bar.fill, row.status == "closed" and row.leading == i and "ok" or "accent")
				t.bar:Show()
				t.figure:SetText(View.TotalLine(row, i))
				t.figure:Show()
			end
			if row.mine == i then
				t.mark:SetText(L["POLL_YOUR_VOTE"])
				if hidden then t.mark:SetPoint("LEFT", t.label, "RIGHT", 12, 0) else t.mark:SetPoint("LEFT", t.figure, "RIGHT", 12, 0) end
				t.mark:Show()
			end
		end
		if hidden then
			d.hidden:ClearAllPoints()
			d.hidden:SetPoint("TOPLEFT", d, "TOPLEFT", 4, -50 - #row.options * View.LINE - 4)
			d.hidden:SetPoint("RIGHT", d, "RIGHT", -4, 0)
			say(d.hidden, hidden, "text-3")
			d.hidden:Show()
		end
	end
	if View.error then
		say(d.status, View.error, "err")
	elseif View.armed == "vote" then
		say(d.status, L["POLL_ASK_VOTE"], "warn")
	elseif View.armed == "cancel" then
		say(d.status, L["POLL_ASK_CANCEL"], "warn")
	elseif showChoices then
		say(d.status, L["POLL_VOTE_HINT"], "text-3")
	else
		say(d.status, View.MineText(row) or (row.status == "cancelled" and L["POLL_CANCELLED_HINT"]) or L["POLL_PRIVATE"], "text-3")
	end
	d.extend:SetShown(row.canExtend)
	d.cancel:SetShown(row.canCancel)
	d.cancel:SetLabel(L[View.armed == "cancel" and "POLL_CONFIRM" or "POLL_CANCEL"])
end

function View.build(f)
	View.frame = f
	f.filter = Widgets.ChipRow(f, function(id)
		View.show, View.selected, View.choice, View.armed, View.error = id, nil, nil, nil, nil
		if f.table then f.table.offset = 0 end
		View:Redraw()
	end)
	f.filter:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.filter:SetWidth(240)
	f.new = Widgets.Button(f, { icon = ns.Assets.ActionIcon("POLL_NEW"), text = L["POLL_NEW"], style = "tonal", dense = true, onClick = function() View:OpenNew() end })
	f.new:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	buildDetail(f)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 8, maxPool = 30, memory = "community.polls",
		emptyIcon = "ballot", emptyText = L["POLL_EMPTY"], rowSetup = setupRow,
		isSelected = function(d) return d.id == View.selected end,
		onRowClick = function(d) View:Select(d.id) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.DETAIL_HEIGHT + 4)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("how_to_vote"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
end

function View.refresh(f)
	f.filter:SetItems({ { id = "open", text = L["POLL_SHOW_OPEN"] }, { id = "closed", text = L["POLL_SHOW_CLOSED"] } }, View.show)
	f.new:SetShown(P().CanWrite())
	local list = P():List({ closed = View.show == "closed", search = View.search })
	View.rows = list
	local selected
	for _, row in ipairs(list) do if row.id == View.selected then selected = row end end
	if not selected then View.selected, View.choice, View.armed = nil, nil, nil end
	local key = View.search ~= "" and "POLL_NO_MATCH" or (View.show == "closed" and "POLL_EMPTY_CLOSED")
		or (P().CanWrite() and "POLL_EMPTY_OFFICER" or "POLL_EMPTY")
	f.table:SetEmptyText(L[key])
	f.table:SetData(list, true)
	f.emptyIcon:SetShown(#list == 0)
	drawDetail(f, selected)
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("polls", { label = L["VIEW_POLLS"], order = 56, dest = "community", search = true,
		visible = function() return P() ~= nil and P().Enabled() end,
		badge = function() return P() and P().Enabled() and P():ToVote() or 0 end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			f:SetScript("OnHide", function() View.armed = nil end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

---------------------------------------------------------------------------------------------------------------------
-- The "New poll" window
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w = View.WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordPollDialog", { width = w, height = View.HEIGHT })
	local card = d.card
	d:SetTitle(L["POLL_NEW_TITLE"])
	local function label(key, x, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		fs:SetText(L[key])
		return fs
	end
	label("POLL_FIELD_QUESTION", 24, 60)
	d.q = Widgets.EditBox(card, { width = w - 48, dense = true, maxBytes = P().Q_MAX, placeholder = L["POLL_QUESTION_HINT"] })
	d.q:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -78)
	label("POLL_FIELD_OPTIONS", 24, 120)
	d.options = {}
	for i = 1, P().MAX_OPTIONS do
		local e = Widgets.EditBox(card, { width = (w - 56) / 2, dense = true, maxBytes = P().OPTION_MAX,
			placeholder = L["POLL_OPTION_HINT"]:format(i) })
		local col, line = (i - 1) % 2, floor((i - 1) / 2)
		e:SetPoint("TOPLEFT", card, "TOPLEFT", 24 + col * ((w - 56) / 2 + 8), -138 - line * 40)
		d.options[i] = e
	end
	d.add = Widgets.Button(card, { icon = ns.Assets.ActionIcon("POLL_ADD_OPTION"), text = L["POLL_ADD_OPTION"], style = "text", dense = true, onClick = function() View:AddOption() end })
	d.add:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -258)
	label("POLL_FIELD_CLOSES", 24, 300)
	local items = {}
	for _, n in ipairs(View.DAY_CHOICES) do
		items[#items + 1] = { id = n, text = L[ns.Locales.PluralKey(n, "POLL_DAY_ONE", "POLL_DAYS_CHOICE")]:format(n) }
	end
	items[#items + 1] = { id = "other", text = L["POLL_DAYS_OTHER"] }
	d.closes = Widgets.Segmented(card, items, function(id) d.days:SetShown(id == "other") end)
	d.closes:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -318)
	d.days = Widgets.EditBox(card, { width = 64, dense = true, maxLetters = 2 })
	d.days:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -358)
	label("POLL_FIELD_RESULTS", 24, 404)
	d.results = Widgets.Segmented(card, { { id = "end", text = L["POLL_RESULTS_END"] }, { id = "live", text = L["POLL_RESULTS_LIVE"] } })
	d.results:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -422)
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -462)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { text = L["POLL_CREATE"], style = "filled", onClick = function() View:Place() end })
	d.close = Widgets.Button(card, { text = L["POLL_CLOSE"], style = "outlined", onClick = function() d:Close() end })
	d:SetActions({ d.close, d.ok })
	local order = { d.q }
	for _, e in ipairs(d.options) do order[#order + 1] = e end
	order[#order + 1] = d.days
	Widgets.FormKeys(order, d.ok)
	return d
end

local function hint(d)
	if P():OtherNotaryHeard() then
		say(d.status, L["POLL_NEW_HINT"]:format(P().LIVE_MIN))
	else
		say(d.status, L["POLL_ONLY_YOU"], "warn")
	end
end

-- Shows one more choice field (MAX_OPTIONS at most).
function View:AddOption()
	local d = self.dialog
	if not d then return false end
	for _, e in ipairs(d.options) do
		if not e:IsShown() then e:Show() d.add:SetShown(not d.options[#d.options]:IsShown()) return true end
	end
	return false
end

function View:OpenNew()
	local M = P()
	if not (M and M.Enabled() and M.CanWrite()) then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	d.q:SetText("")
	for i, e in ipairs(d.options) do
		e:SetText("")
		e:SetShown(i <= M.MIN_OPTIONS)
	end
	d.add:Show()
	d.closes:Select(M.DAYS)
	d.days:SetText("")
	d.days:Hide()
	d.results:Select("end")
	hint(d)
	d:Open()
	return d
end

-- Writes what the window says. Returns the record, or false and a reason.
function View:Place()
	local d = self.dialog
	if not d then return false, "off" end
	local options = {}
	for _, e in ipairs(d.options) do
		if e:IsShown() then options[#options + 1] = e:GetText() end
	end
	local days = d.closes:Active()
	if days == "other" then days = tonumber(d.days:GetText()) or -1 end
	local rec, why = P():Create({ q = d.q:GetText(), options = options, hours = floor(days * 24), results = d.results:Active() })
	if not rec then
		say(d.status, View.ErrorText(why), "err")
		return false, why
	end
	d:Close()
	self.selected, self.show, self.choice, self.armed, self.error = rec.id, "open", nil, nil, nil
	self:Redraw()
	return rec
end

if ns.addon then
	ns.addon.PollsView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("POLLS_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.show, View.search, View.selected, View.choice, View.armed, View.error = "open", "", nil, nil, nil, nil
			if View.dialog then View.dialog:Close() end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("polls", function(id) if ns.PollsView then ns.PollsView:Open(id) end end)
