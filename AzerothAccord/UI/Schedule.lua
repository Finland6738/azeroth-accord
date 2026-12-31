-- ScheduleView: "Schedule", the first page of the destination Events: the guild's planned events (M32.4; SPEC-30 §9.1, §9.2, §9.7; Q298).
-- Lua 5.1. The page is there only while the switch `schedule` is on (on since M32.7b) and the guild is on the new sync engine.
--
-- One table of official events and members' runs: type, event, where, when, organiser, signed up, you, state. Every column sorts. Filters: All,
-- Official, Member runs; All, Upcoming, Past (the ten days that are kept); Only mine (answered or created by this account). The search finds a
-- title, a place or an organiser. On top, *Your next event*. A click on a row opens its card (UI/ScheduleCard.lua) in place of the list.
-- At the end of that row: *Create event* (who may make an official event or a run) and, for officers, the choice of the ranks (UI/ScheduleForm.lua,
-- UI/ScheduleDialogs.lua; M32.5). The form takes the place of the list and the card while it is open, and so does the line-up of an event
-- (UI/ScheduleLineup.lua; M32.6), which goes back to its card.
-- Under FULL points the table leaves out where and organiser, and in a narrow page (the panel of the guild window, or under NARROW points)
-- the word of the type too: the row's tooltip says them.
--
-- Places, reserve and states are worked out here from the records (GuildEvents:Standing), one event at a time through Core/Executor.lua, so a
-- long list costs no slow frame; until an event is counted its row shows three dots. Nothing runs while the page is closed, and nothing is
-- sent by looking at it.
--   View.All(), .Rows(all), .Next(all), .Mine(standing), .Answer(row), .OwnChars(), .State(event, standing), .Loading()
--   View:Open(key?) opens the page, or the card of an event; :Notice(key) the same for a notice or a row of the Action Center, which never loses
--   what the player is writing (M32.7); :ShowEvent(key), :ShowList(), :SetKind(id), :SetTime(id), :SetOnlyMine(bool)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ScheduleView, ns.modules = View, ns.modules or {}
ns.modules.ScheduleView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, concat = type, ipairs, pairs, tostring, math.floor, table.concat

View.ROW_HEIGHT = 36
View.NARROW = 700         -- under it, and in the guild window: the fewest columns, and the card in two parts
View.FULL = 1000          -- from this width: every column
View.PAD, View.GAP = 16, 12
View.NEXT_HEIGHT = 56
View.TICK = 30            -- seconds: the times and the states are written again while the page is open
View.DELAY = 0.4          -- seconds after a change of the records, so that many together are one
View.WAIT = 60            -- seconds from the first look at an empty page in which the guild's data may still be coming
View.SEP = ns.GuildEvents.SEP
View.DOTS = "..."

-- What a player said, the kinds of event, and what does not count: the icons (docs/specs/ui-icons.md) and the colours. Every one has its word.
View.ICONS = { coming = "event_available", late = "schedule", tentative = "help", reserve = "hourglass_top", absent = "event_busy",
	official = "shield_person", run = "group", discord = "forum" }
View.ANSWERS = {   -- in the order of the form
	{ id = "c", icon = "coming", word = "EVT_COMING", token = "ok" },
	{ id = "l", icon = "late", word = "EVT_LATE", token = "warn" },
	{ id = "t", icon = "tentative", word = "EVT_TENTATIVE", token = "warn" },
	{ id = "r", icon = "reserve", word = "EVT_RESERVE", token = "text-2" },
	{ id = "n", icon = "absent", word = "EVT_ABSENT", token = "text-3" },
}
local ANSWER = { w = { id = "w", icon = "absent", word = "EVT_WITHDRAWN", token = "text-3" } }
for _, a in ipairs(View.ANSWERS) do ANSWER[a.id] = a end
View.STATES = { open = { "EVT_ST_OPEN", "ok" }, full = { "EVT_ST_FULL", "warn" }, closed = { "EVT_ST_CLOSED", "neutral" },
	started = { "EVT_ST_STARTED", "accent" }, over = { "EVT_ST_OVER", "neutral" }, cancelled = { "EVT_ST_CANCELLED", "warn" },
	confirm = { "EVT_ST_CONFIRM", "warn" } }   -- over, and its attendance is to confirm: officers only (EVT-16, M32.8)

View.view = "list"        -- "list" | "month" (M32.12a, UI/ScheduleMonth.lua)
View.kind = "all"         -- "all" | "o" (official) | "m" (member runs)
View.time = "all"         -- "all" | "next" | "past"
View.mine = false
View.search = ""
View.key = nil            -- the event whose card is open
View.standings = {}       -- key -> what GuildEvents:Standing gave
View.message = nil        -- { text, token } in the foot line

local function GE() return ns.GuildEvents end
local function enabled() return GE() ~= nil and GE().Enabled() end
View.Enabled = enabled
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end
View.Escape = escape
local function fold(text) return ns.Normalize.Fold(text or "") end
local function realm() return ns.Calendar.RealmNow() end
local function now() return ns.Compat.ServerTime() end

---------------------------------------------------------------------------------------------------------------------
-- What is shown (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The characters of this account that may sign up: in the guild and linked to this one. { guid, name, classFile, level, rankIndex }.
function View.OwnChars()
	local me, out = ns.Compat.Player.GUID(), {}
	local function add(guid, c)
		local m = guid and ns.Roster:Member(guid)
		if m then out[#out + 1] = { guid = guid, name = m.short or c.name, classFile = m.classFile or c.classFile, level = m.level or c.level, rankIndex = m.rankIndex } end
	end
	add(me, { name = ns.Compat.Player.FullName(), classFile = ns.Compat.Player.ClassFile(), level = ns.Compat.Player.Level() })   -- first, also before its account is written
	for _, c in ipairs(ns.Accounts and ns.Accounts:OwnChars(true) or {}) do
		if c.guid ~= me and c.inGuild and ns.Store:SameAccount(me, c.guid) then add(c.guid, { name = c.name, classFile = ns.Roster.ClassFile(c.classID), level = c.level }) end
	end
	return out
end

-- The row of a Standing that speaks for this player: their later answer, or the character that the line-up names.
function View.Mine(st)
	local me, best = ns.Compat.Player.GUID(), nil
	if not (st and me) then return nil end
	for guid, row in pairs(st.rows) do
		if row.why ~= "gone" and row.why ~= "other" and ns.Store:SameAccount(me, guid) then
			local at, was = row.rec and row.rec.time or 0, best and best.rec and best.rec.time or 0
			if not best or at > was or at == was and guid < best.char then best = row end
		end
	end
	return best
end

-- What a row of a Standing says of the player: { text, icon, token }, or nil without a row.
function View.Answer(row)
	if not row then return nil end
	local a = row.rec and row.rec.a
	if row.why == "level" or row.why == "rank" then return { text = L["EVT_OUT"], icon = "warning", token = "warn" } end
	if row.why == "nottaken" then return { text = L["REVF_NOTTAKEN"], icon = View.ICONS.absent, token = "text-3" } end
	if row.wait and not row.left then return { text = L["EVT_RESERVE_N"]:format(row.wait), icon = View.ICONS.reserve, token = "text-2" } end
	if row.place and not row.left and a ~= "l" then a = "c" end
	local w = ANSWER[a or "c"]
	return { text = L[w.word], icon = View.ICONS[w.icon], token = w.token }
end

-- The state of an event now: the time goes on after it was counted.
function View.State(e, st)
	return GE().State(e, st ~= nil and st.full, now(), realm(), ns.Dates.Offset())
end

-- The state as it is shown: officers also see that an attendance is to confirm. Members do not: it is not theirs to read.
function View.StateShown(key, state)
	return state == "over" and ns.GuildEventLog ~= nil and ns.GuildEventLog:ToConfirm(key) and "confirm" or state
end

function View.KindText(official) return L[official and "EVT_OFFICIAL" or "EVT_RUN"] end
function View.Where(e) return e.w or ns.GroupActivities:Name(e.i) end
View.When, View.Soon = ns.GuildEvents.When, ns.GuildEvents.Soon   -- Data/GuildEvents.lua: the notices say them too

-- A character's name and class as the roster has them. A name that nobody knows any more is a question mark.
function View.Who(guid)
	local m = ns.Roster and ns.Roster:ByGUID(guid)
	return m and m.short or ns.Provenance.AuthorName(guid) or "?", m and m.classFile
end

-- true while an empty page would be a lie: the roster or the guild's file is not here yet, or after a login the others were not heard yet.
function View.Loading()
	if not enabled() then return false end
	local live = ns.Engine and ns.Engine.Live
	if live and live.Opening() or not ns.Store:RosterReady() then return true end
	if not View.since or ns.Compat.Now() - View.since > View.WAIT or #GE():Events() > 0 then return false end
	local s = ns.Sync and ns.Sync:Status() or {}
	return (s.peers or 0) > 0 and s.lastReceived == nil
end

-- Every event as the table needs it, not filtered: { key, e, official, title, where, by, byClass, start, over, st, mine, own, answer, state, signed }.
function View.All()
	if not enabled() then return {} end
	local me, t, out = ns.Compat.Player.GUID(), realm(), {}
	for _, x in ipairs(GE():Events()) do
		local e, st = x.event, View.standings[x.key]
		local r = { key = x.key, e = e, official = x.kind == "o", title = e.n, where = View.Where(e), start = e.s,
			over = t >= e.s + e.l * 60, st = st, mine = View.Mine(st) }
		r.by, r.byClass = View.Who(x.creator)
		r.own = r.mine ~= nil or me ~= nil and ns.Store:SameAccount(me, x.creator)
		r.answer, r.state, r.signed = View.Answer(r.mine), View.StateShown(x.key, View.State(e, st)), st and #st.places
		out[#out + 1] = r
	end
	return out
end

local function matches(r, needle)
	if needle == "" then return true end
	for _, text in ipairs({ r.title, r.where, r.by }) do if fold(text):find(needle, 1, true) then return true end end
	return false
end

-- The order of the list: what is not over by its start, so what is in progress comes first, then what is over, the newest first.
local function listed(a, b)
	if a.over ~= b.over then return b.over end
	if a.start ~= b.start then
		if a.over then return a.start > b.start end
		return a.start < b.start
	end
	return a.key < b.key
end

-- The events that pass the filters, in the order of the list; `whole`: for the month, whatever the time and in the order of View.All.
function View.Rows(all, whole)
	local out, needle = {}, fold(View.search)
	for _, r in ipairs(all or View.All()) do
		local time = whole or View.time == "all" or r.over == (View.time == "past")
		if time and (View.kind == "all" or r.official == (View.kind == "o")) and (not View.mine or r.own) and matches(r, needle) then
			out[#out + 1] = r
		end
	end
	if not whole then table.sort(out, listed) end
	return out
end

-- The next event this player comes to, or is on the reserve of: the first that is neither over nor cancelled.
function View.Next(all)
	for _, r in ipairs(all or View.All()) do
		local m = r.mine
		if not r.over and r.state ~= "cancelled" and m and not m.left and (m.place or m.wait) then return r end
	end
	return nil
end

-- "2026-12-24 20:30 · Starts in 2 d 3 h · Dunstan (tank) · Coming"
function View.NextText(r)
	local role = L["SEASON_ROLE_" .. GE().ROLES[r.mine.role]:upper()]
	return concat({ ns.Dates.Stamp(r.start), View.Soon(r.e), L["EVENTS_NAME_ROLE"]:format(escape((View.Who(r.mine.char))), role), r.answer.text }, View.SEP)
end

function View.SignedText(r)
	if not r.signed then return View.DOTS end
	return r.e.m and ("%d/%d"):format(r.signed, r.e.m) or tostring(r.signed)
end
function View.YouText(r)
	if r.answer then return r.answer.text end
	if not r.st then return View.DOTS end
	return (r.over or r.state == "cancelled") and "-" or L["EVENTS_ANSWER_NONE"]
end

function View.Tip(r)
	local out = { escape(r.title), { text = View.KindText(r.official) .. View.SEP .. escape(r.where), token = "text-2" }, View.When(r.e),
		L["EVT_BY"]:format(escape(r.by)) }
	local zone = ns.Dates.StampTip(r.start)
	if zone then out[#out + 1] = { text = zone, token = "text-3" } end
	local rep = GE().RepeatOf(r.key) and GE():Repeat(GE().RepeatOf(r.key))
	if rep then out[#out + 1] = { text = L["RPT_OF"]:format(ns.ScheduleFormModel.RepeatText(rep.b, rep.h, rep.e)), token = "text-2" } end   -- M32.10
	if r.st then
		out[#out + 1] = L["EVENTS_COL_SIGNED"] .. ": " .. View.SignedText(r)
		if #r.st.reserve > 0 then out[#out + 1] = L["EVT_RESERVE"] .. ": " .. #r.st.reserve end
		out[#out + 1] = L["EVT_COL_YOU"] .. ": " .. View.YouText(r)
	end
	out[#out + 1] = L["RALLY_COL_STATE"] .. ": " .. L[r.state == "confirm" and "EVA_TO_CONFIRM" or View.STATES[r.state][1]]
	return out
end

function View.EmptyText()
	if View.Loading() then return L["EVT_LOADING"] end
	if View.search ~= "" or View.kind ~= "all" or View.mine then return L["EVT_EMPTY_FILTER"] end
	return L[View.time == "past" and "EVT_EMPTY_PAST" or "EVT_EMPTY"]
end

---------------------------------------------------------------------------------------------------------------------
-- Counting: one event at a time, over the frames
---------------------------------------------------------------------------------------------------------------------
function View:Shown() return self.frame ~= nil and self.frame:IsVisible() and enabled() end

-- Works out who has a place in every event. A page that closes stops it, and the next opening begins again.
function View:Count()
	if not self:Shown() then return end
	ns.Executor:Run("check", "guild events page", function(yield)
		local made = {}
		for _, x in ipairs(self:Shown() and GE():Events() or {}) do
			if not self:Shown() then return end
			made[x.key] = GE():Standing(x.key)   -- nil until the roster is here
			yield()
		end
		if not self:Shown() then return end
		self.standings, self.counts = made, (self.counts or 0) + 1
		self:Draw()
	end, { key = "schedule.page", instance = true })
end

-- The records, the roster or the guild changed: drawn once a moment later, however many changes there were.
function View:Changed()
	if self.waiting or not self:Shown() then return end
	self.waiting = true
	ns.Compat.After(View.DELAY, function()
		self.waiting = nil
		self:Refresh()
	end)
end

function View:Refresh()
	if not self:Shown() then return end
	self:Draw()
	if self.key then ns.ScheduleLineup:Look() end   -- the lists beside its groups, while it is open
	if not self.key and not ns.ScheduleForm.draft then self:Count() end
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:SetView(id)
	if id ~= "list" and id ~= "month" then return end
	self.view, self.message = id, nil
	self:Draw()
end
function View:SetKind(id) self.kind, self.message = id, nil self:Draw() end
function View:SetTime(id) self.time, self.message = id, nil self:Draw() end
function View:SetOnlyMine(on) self.mine, self.message = on == true, nil self:Draw() end
function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search or ns.ScheduleForm.draft then return end   -- a form that is open keeps what was written
	self.search = text
	if self.key and text ~= "" then return self:ShowList() end   -- the field searches the list
	self:Draw()
end

function View:ShowEvent(key)
	self.key, self.message = key, nil
	ns.ScheduleCard:Begin()
	self:Draw()
end

function View:ShowList()
	self.key, self.message = nil, nil
	ns.ScheduleLineup:Close()
	self:Refresh()
end

-- Opens the page, or the card of the event `key` on it (a notice, a row of the Action Center).
function View:Open(key)
	if not enabled() or not ns.Shell then return false end
	if key then
		self.key, self.message = key, nil
		ns.ScheduleCard:Begin()
	end
	local shown = ns.Shell:OpenView("schedule") and true or false
	self:Refresh()
	return shown
end

-- A click on a notice or on a row of the Action Center (M32.7): the card of `key`, and never at the cost of what the player is writing. A form that
-- has a change, or an answer on a card that was touched and is not the one asked for, is asked about first (the same question as leaving the
-- form), and the page is open behind the question, so the click never looks dead. A form without a change goes by itself. The answer being
-- written on the card that is asked for stays as it is. An unsaved line-up is kept on this computer (UI/ScheduleLineup.lua, EVT-34): its page
-- gives way to the card and nothing is lost.
function View:Notice(key)
	if not enabled() or not ns.Shell then return false end
	if type(key) ~= "string" then return self:Open() end
	if not GE():Event(key) then
		self.message = { text = L["EVT_GONE"], token = "warn" }
		return self:Open()
	end
	local Form, Card = ns.ScheduleForm, ns.ScheduleCard
	local writing = Form.draft and Form.draft.touched or (not Form.draft and Card.draft and Card.draft.touched and self.key ~= nil and self.key ~= key)
	if writing then
		local shown = ns.Shell:OpenView("schedule") and true or false
		self:Refresh()
		ns.ScheduleDialogs:Ask({ title = L["EVT_ASK_OPEN"]:format(escape(GE():Event(key).n)), text = L["EVTF_ASK_LEAVE_TEXT"], confirm = L["EVT_OPEN"],
			keep = L["EVTF_KEEP_WRITING"], onConfirm = function()
				Form.draft, Form.from, Form.said = nil, nil, nil
				Card.draft = nil
				View:Open(key)
			end })
		return shown
	end
	if Form.draft then Form.draft, Form.from, Form.said = nil, nil, nil end   -- nothing was written in it
	if self.key == key and Card.draft and Card.draft.touched then   -- the card that is open: its answer stays
		ns.ScheduleLineup:Close()
		local shown = ns.Shell:OpenView("schedule") and true or false
		self:Refresh()
		return shown
	end
	return self:Open(key)
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
-- A word with its icon before it, both in the word's colour.
function View.Marked(fs, icon, text, token)
	Theme.Text(fs, token)
	local r, g, b = Theme.Color(token)
	fs:SetText((icon and ns.Assets.IconText(icon, 16, true, r, g, b) .. " " or "") .. text)
end

local function col(id, key, opts)
	opts.id, opts.title = id, L[key]
	return opts
end

-- The columns: "full", "some" (without where and organiser) or "few" (a narrow page).
local function columns(form)
	local narrow, full = form == "few", form == "full"
	local list = {
		col("type", "RALLY_COL_KIND", { width = narrow and 44 or 126, text = function(r) return View.KindText(r.official) end,
			render = function(cell, r)
				View.Marked(cell, View.ICONS[r.official and "official" or "run"], narrow and "" or View.KindText(r.official), r.official and "accent-text" or "text-2")
			end }),
		col("title", "EVENTS_COL_TITLE", { flex = 1.6, text = function(r) return escape(r.title) end, value = function(r) return r.title end }),
	}
	if full then
		list[#list + 1] = col("where", "RALLY_COL_WHERE", { flex = 1.1, text = function(r) return escape(r.where) end, value = function(r) return r.where end,
			token = function() return "text-2" end })
	end
	list[#list + 1] = col("when", "EVENTS_COL_WHEN", { width = 150, mono = true, tip = ns.Dates.ColumnTip(), text = function(r) return ns.Dates.Stamp(r.start) end,
		value = function(r) return r.start end })
	if full then
		list[#list + 1] = col("by", "EVT_COL_BY", { flex = 0.9, text = function(r) return escape(r.by) end, value = function(r) return r.by end,
			render = function(cell, r) Widgets.PaintName(cell, r.byClass) cell:SetText(escape(r.by)) end })
	end
	list[#list + 1] = col("signed", "EVENTS_COL_SIGNED", { width = narrow and 60 or 116, mono = true, text = View.SignedText, value = function(r) return r.signed end })
	list[#list + 1] = col("you", "EVT_COL_YOU", { width = narrow and 116 or 150, text = View.YouText, render = function(cell, r)
		local a = r.answer
		View.Marked(cell, a and a.icon, View.YouText(r), a and a.token or r.st and not r.over and r.state ~= "cancelled" and "accent-text" or "text-3")
	end })
	list[#list + 1] = col("state", "RALLY_COL_STATE", { width = narrow and 84 or 96, text = function(r) return L[View.STATES[r.state][1]] end,
		render = function(cell) cell:SetText("") end })
	return list
end

local function setupRow(row)
	row.bar = Widgets.ThinBar(row, { width = 44 })
	row.state = Widgets.Badge(row, "", "neutral")
end

-- The bar of the places and the badge of the state, in their columns.
local function updateRow(row, r)
	local t = View.frame.table
	row.bar:Hide()
	for i, c in ipairs(t and t.pos and t.columns or {}) do
		local p = t.pos[i]
		if p and c.id == "signed" then
			row.bar:ClearAllPoints()
			row.bar:SetPoint("LEFT", row, "LEFT", p.x + 50, 0)
			row.bar:SetShown(View.frame.form ~= "few" and r.e.m ~= nil and r.signed ~= nil)
			row.bar:SetFraction(r.e.m and r.signed and r.signed / r.e.m or 0)
		elseif p and c.id == "state" then
			local s = View.STATES[r.state]
			row.state:ClearAllPoints()
			row.state:SetPoint("LEFT", row, "LEFT", p.x, 0)
			row.state:SetBadge(L[s[1]], s[2])
		end
	end
end

-- A narrow page: the panel of the guild window, or under NARROW points.
function View.Narrow(width)
	local content = ns.Shell and ns.Shell.content
	return ((content and content.mode == "tab") or ((width or 0) > 0 and width < View.NARROW)) and true or false
end

local function formOf(width)
	if View.Narrow(width) then return "few" end
	return (width or 0) > 100 and width < View.FULL and "some" or "full"
end

local function buildNext(list)
	local n = Widgets.Card(list, {})
	n:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
	n:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
	n:SetHeight(View.NEXT_HEIGHT)
	n.icon = Widgets.Icon(n, View.ICONS.coming, 20, "ok", "ARTWORK")
	n.icon:SetPoint("LEFT", n, "LEFT", View.PAD, 0)
	n.open = Widgets.Button(n, { text = L["EVT_OPEN"], style = "tonal", dense = true, onClick = function() if n.key then View:ShowEvent(n.key) end end })
	n.open:SetPoint("RIGHT", n, "RIGHT", -View.PAD, 0)
	for name, at in pairs({ title = 11, sub = 31 }) do
		local fs = Widgets.Text(n, name == "title" and "BodyMedium" or "Small", name == "title" and "text-1" or "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", n, "TOPLEFT", View.PAD + 32, -at)
		fs:SetPoint("RIGHT", n.open, "LEFT", -12, 0)
		fs:SetWordWrap(false)
		fs.tipsWhenCut = true
		n[name] = fs
	end
	n:EnableMouse(true)
	Widgets.Tooltip.Attach(n, function() return n.key and { n.title:GetText(), n.sub:GetText() } or nil end, "BOTTOM")
	n:Hide()
	return n
end

function View.Build(f)
	View.frame = f
	local list = CreateFrame("Frame", nil, f)
	list:SetAllPoints(f)
	f.list = list
	f.next = buildNext(list)
	local main = Widgets.Card(list, {})
	f.main = main
	f.views = Widgets.Segmented(main, { { id = "list", text = L["EVM_LIST"] }, { id = "month", text = L["EVM_MONTH"] } },
		function(id) if View.view ~= id then View:SetView(id) end end)
	f.kinds = Widgets.Segmented(main, { { id = "all", text = L["EVT_ALL"] }, { id = "o", text = L["EVT_OFFICIAL"] }, { id = "m", text = L["EVT_RUNS"] } },
		function(id) if View.kind ~= id then View:SetKind(id) end end)
	f.times = Widgets.Segmented(main, { { id = "all", text = L["EVT_ALL"] }, { id = "next", text = L["EVT_UPCOMING"] }, { id = "past", text = L["EVT_PAST"] } },
		function(id) if View.time ~= id then View:SetTime(id) end end)
	f.only = Widgets.Chip(main, { text = L["EVT_MINE"], style = "chip", onClick = function() View:SetOnlyMine(not View.mine) end })
	Widgets.Tooltip.Attach(f.only, function() return { L["EVT_MINE"], { text = L["EVT_MINE_TIP"], token = "text-2" } } end, "BOTTOM")
	f.create = Widgets.Button(main, { icon = ns.Assets.ActionIcon("EVENTS_CREATE"), text = L["EVENTS_CREATE"], style = "filled", dense = true,
		onClick = function() ns.ScheduleForm:Open({ mode = "new" }) end })
	f.paste = Widgets.IconButton(main, { icon = ns.Assets.ActionIcon("RH_IMPORT_BUTTON"), dense = true,   -- M32.11: the paste of a Raid-Helper export
		tooltip = function() return { L["RH_IMPORT_BUTTON"], { text = L["RHE_PASTE_TIP"], token = "text-2" } } end,
		onClick = function() ns.RaidHelperBox:Open() end })
	f.ranks = Widgets.IconButton(main, { icon = ns.Assets.ActionIcon("EVT_RANKS"), dense = true,
		tooltip = function() return { L["EVT_RANKS"], { text = L["EVT_RANKS_TIP"], token = "text-2" } } end,
		onClick = function() ns.ScheduleDialogs:Ranks() end })
	f.views:Select(View.view)
	f.kinds:Select(View.kind)
	f.times:Select(View.time)
	f.form = formOf(f:GetWidth())
	-- no first sort and no remembered one: the rows come in the order of View.Rows, and a click on a header sorts until the next login
	f.table = Widgets.DataTable(main, columns(f.form), { rowHeight = View.ROW_HEIGHT, pool = 12, maxPool = 40, emptyIcon = "calendar_month", rowSetup = setupRow, rowUpdate = updateRow, rowTip = View.Tip,
		onRowClick = function(r) View:ShowEvent(r.key) end })
	f.foot = Widgets.Text(main, "Small", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", View.PAD, 12)
	f.foot:SetPoint("RIGHT", main, "RIGHT", -View.PAD, 0)
	f.foot:SetWordWrap(false)
	f.foot.tipsWhenCut = true
	f:SetScript("OnShow", function() View:Shows() end)
	f:SetScript("OnHide", function() View:Hides() end)
	f:HookScript("OnSizeChanged", function() if f:IsVisible() then View:Draw() end end)
	View:Shows()   -- the shell builds the page on screen: no OnShow comes first
end

function View:Shows()
	local f = self.frame
	self.since = self.since or ns.Compat.Now()
	if not f.ticker then
		if ns.Roster then ns.Roster:Watch() end
		f.ticker = ns.Compat.NewTicker(View.TICK, function() View:Draw() end) or true
	end
	self:Refresh()
end

function View:Hides()
	local f = self.frame
	if not f.ticker then return end
	if ns.Roster then ns.Roster:Unwatch() end
	if type(f.ticker) == "table" then f.ticker:Cancel() end
	f.ticker = nil
end

-- The card on top; returns the room it takes.
local function drawNext(n, r)
	n:SetShown(r ~= nil)
	n.key = r and r.key
	if not r then return 0 end
	ns.Assets.SetIcon(n.icon, r.answer.icon, true)
	Theme.Tint(n.icon, r.answer.token)
	n.title:SetText(L["EVT_NEXT"]:format(escape(r.title)))
	n.sub:SetText(View.NextText(r))
	return View.NEXT_HEIGHT + View.GAP
end

function View:Draw()
	local f = self.frame
	if not (f and f.foot and self:Shown()) then return end   -- f.foot: the page is built
	local Card, Form = ns.ScheduleCard, ns.ScheduleForm
	if Form.draft and not ns.ScheduleFormModel.IsPlan(Form.draft) then   -- what is being written takes the place of the list and the card (a template or a repeat: on its own page)
		f.list:SetShown(false)
		if Card.frame then Card.frame:SetShown(false) end
		Form:Draw(f)
		return
	end
	if Form.frame and Form.frame:GetParent() == f then Form.frame:SetShown(false) end
	local Lineup = ns.ScheduleLineup
	if Lineup.key and Lineup.key == self.key and Lineup:Draw(f) then
		f.list:SetShown(false)
		if Card.frame then Card.frame:SetShown(false) end
		return
	end
	if Lineup.frame then Lineup.frame:SetShown(false) end
	if self.key and not Card:Draw(f, self.key) then   -- it was deleted, or its ten days are over
		self.key, self.message = nil, { text = L["EVT_GONE"], token = "warn" }
	end
	if Card.frame then Card.frame:SetShown(self.key ~= nil) end
	f.list:SetShown(self.key == nil)
	if self.key then return end
	local width = f:GetWidth() or 0
	local form = formOf(width)
	if width < 100 then width = 1000 end
	local all = View.All()
	local month = self.view == "month"
	local rows = View.Rows(all, month)
	self.rows = rows
	f.main:ClearAllPoints()
	f.main:SetPoint("TOPLEFT", f.list, "TOPLEFT", 0, -drawNext(f.next, View.Next(all)))
	f.main:SetPoint("BOTTOMRIGHT", f.list, "BOTTOMRIGHT", 0, 0)
	f.only:SetSelected(self.mine)
	f.views:Select(self.view)
	f.times:SetShown(not month)
	local items = { f.views, f.kinds, f.only }
	if not month then table.insert(items, 3, f.times) end
	local FM = ns.ScheduleFormModel
	f.ranks:SetShown(FM.CanChooseRanks())
	f.create:SetShown(FM.CanCreate())
	f.paste:SetShown(ns.EventsRaidHelper ~= nil and ns.EventsRaidHelper.Can())
	if f.ranks:IsShown() then items[#items + 1] = f.ranks end
	if f.paste:IsShown() then items[#items + 1] = f.paste end
	if f.create:IsShown() then items[#items + 1] = f.create end
	local tools = Widgets.Flow(f.main, items, width - 2 * View.PAD, 32, 8, View.PAD, View.PAD)
	local Month = ns.ScheduleMonth
	if month then   -- the month takes the place of the table (M32.12a)
		f.table:SetShown(false)
		Month:Draw(f, rows, tools, width)
		local n = Month.Count(rows, Month.Grid(Month.Shown()))
		local m = self.message
		Widgets.Say(f.foot, m and m.text or View.Loading() and L["EVT_LOADING"] or n == 0 and L["EVM_EMPTY"] or L["EVM_FOOT"]:format(n), m and m.token or "text-3")
		return
	end
	Month:Hide()
	f.table:SetShown(true)
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.main, "TOPLEFT", View.PAD, -(View.PAD + tools + 10))
	f.table:SetPoint("BOTTOMRIGHT", f.main, "BOTTOMRIGHT", -View.PAD, 34)
	if form ~= f.form then
		f.form = form
		f.table:SetColumns(columns(form))
	end
	f.table:SetEmptyText(View.EmptyText())
	f.table:SetData(rows, true)
	local m = self.message
	local text = #rows == 0 and "" or View.Loading() and L["EVT_LOADING"] or L["EVT_FOOT"]:format(#rows)
	Widgets.Say(f.foot, m and m.text or text, m and m.token or "text-3")
end

if ns.Shell then
	ns.Shell:RegisterView("schedule", { label = L["VIEW_SCHEDULE"], order = 39, dest = "groups", search = true, visible = enabled,
		build = function(f) View.Build(f) end, redraw = function() View:Refresh() end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.ScheduleView = View
	if ns.Bus then
		for _, event in ipairs({ "GUILD_EVENTS_CHANGED", "GUILD_EVENTLOG_CHANGED", "ROSTER_UPDATED", "ACCOUNTS_UPDATED", "RECORD_STATE_CHANGED" }) do
			ns.Bus:On(event, function() View:Changed() end)
		end
		ns.Bus:On("SYNC_RECEIVED", function() if View.rows and #View.rows == 0 then View:Changed() end end)   -- the page may say that it is loading
		ns.Bus:On("GUILD_CHANGED", function()
			View.key, View.message, View.standings, View.since = nil, nil, {}, nil
			ns.ScheduleForm.draft, ns.ScheduleForm.from = nil, nil   -- another guild: what was written is not for it
			ns.ScheduleLineup:Forget()
			View:Changed()
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
-- an event, or the list without one
ns.Pages.Register("schedule", function(key)
	local V = ns.ScheduleView
	if not V then return end
	if key == nil then return V:Open() end
	return V:Notice(key)
end)
