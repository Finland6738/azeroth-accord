-- ScheduleCard: the card of a guild event, a state of the page Schedule (M32.4; SPEC-30 §3.2, §4, §9.3, §9.7; EVT-06, EVT-13, EVT-15, EVT-18,
-- EVT-23 to EVT-31, EVT-38). Lua 5.1. UI/Schedule.lua draws it in place of the list; only while the switch `schedule` is on (on since M32.7b).
--
-- At the left what the event is, with the pages of the handbook; at the right the sign-ups by role, then late, tentative, reserve, not coming
-- and who does not count, each with the reason; below, always in the same place, the own answer: You come with, As, Note, the five answers and
-- Save. In a narrow page the two cards take turns (Event, Sign-ups). A name opens the member card.
--
-- Everything is what GuildEvents:Standing says: this page decides nothing about places. Character and role are chosen already (EVT-26): MS1 of the
-- season, MS2 when the places of MS1's role are taken, else the class. What the player is writing (the draft) stays when the data change. Only
-- Save sends, one record. Over the cards, for who may change the event (M32.5): icons with their tooltip: edit (a new day or start moves it,
-- EVT-17, EVT-18), duplicate, close the sign-ups or open them again, make the group (a member run), cancel with a reason, delete (only without
-- sign-ups, EVT-19). What cannot be taken back asks first (UI/ScheduleDialogs.lua). The button Line-up opens its page (UI/ScheduleLineup.lua, M32.6): for
-- who may make it, and for everybody once it is saved. The button Attendance, for officers once an official event has started (UI/Attendance.lua, M32.8). For officers of a guild with FDCP the facts of an official raid say what FDCP does not see (§10.1).
--   Card.Model(key) -> what the card shows; .People(model) -> its lists; .Facts(model); .Status(model); .Hint(model, draft); .Propose(char, standing)
--   Card.Actions(model) -> the icons; Card:Do(id); Card:Begin() forgets the draft; :Draw(page, key) -> false when there is no such event; :Pick(answer), :SetChar(guid), :SetSpec(id), :SetNote(text), :Save()
local ADDON_NAME, ns = ...
ns = ns or {}
local Card = {}
ns.ScheduleCard, ns.modules = Card, ns.modules or {}
ns.modules.ScheduleCard = Card

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, tonumber, max, min, floor, ceil = ipairs, tostring, tonumber, math.max, math.min, math.floor, math.ceil
local V = ns.ScheduleView

Card.HEAD = 40            -- the row of Back, over the cards
Card.INFO_WIDTH = 318     -- the card at the left
Card.LINE = 24            -- one person, one fact
Card.WHEEL_STEP = 48
Card.WIDE, Card.HALF = 560, 300   -- four columns of roles from this width, two from the other
Card.ROLES = { "t", "h", "m", "r" }
Card.part = "event"       -- the card that shows in a narrow page: "event" or "people"
Card.draft = nil          -- { char, spec = "<tree><role>", a, n, touched }

local function GE() return ns.GuildEvents end
local escape = V.Escape
local function now() return ns.Compat.ServerTime() end
local function realm() return ns.Calendar.RealmNow() end
local HOLDS = { c = true, l = true, r = true }

---------------------------------------------------------------------------------------------------------------------
-- What is shown (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
local function rankName(i)
	local named = ns.Handbook.NamedRanks({ i })
	return escape(named and named[1] and named[1].n or i)
end
local function roleName(letter) return L["SEASON_ROLE_" .. GE().ROLES[letter]:upper()] end

-- The trees of a class with the roles each may have: { { id = "3t", tree, role = "t", spec, text } }. A class nobody knows has none.
function Card.Specs(classFile)
	local out = {}
	for tree, spec in ipairs(ns.Specs.Of(classFile)) do
		for _, role in ipairs(spec.roles) do
			for _, letter in ipairs(Card.ROLES) do
				if GE().ROLES[letter] == role then
					out[#out + 1] = { id = tree .. letter, tree = tree, role = letter, spec = spec.spec, text = ns.Specs.Name(spec.spec) .. ", " .. roleName(letter) }
				end
			end
		end
	end
	return out
end

-- The specialisation and the role proposed for a character (EVT-26), as an id of Card.Specs.
function Card.Propose(char, st)
	local specs, own = Card.Specs(char.classFile), nil
	local function find(pick)   -- the tree and the role; else the role alone (FDCP names its trees in its own way)
		local role
		for _, s in ipairs(pick and specs or {}) do
			if GE().ROLES[s.role] == pick.role then
				if s.spec == pick.spec then return s end
				role = role or s
			end
		end
		return role
	end
	if ns.Season and ns.Season.Source() == "accord" then
		local season = ns.Season:Current()
		own = season and ns.Season:Own(season.n) or nil
		if own and (own.unsure or ns.Season.EntryChar(own) ~= char.guid) then own = nil end
	elseif ns.Integrations and char.guid == ns.Compat.Player.GUID() then
		local p = ns.Integrations:Provider("raid")
		own = p and p.Entry and p.Entry(ns.Compat.Player.FullName())
	end
	local first, second = find(own and own.ms1), find(own and own.ms2)
	local function full(s)
		local r = st and st.roles[s.role]
		return r ~= nil and r.max ~= nil and r.n >= r.max
	end
	if first and second and full(first) and not full(second) then return second.id end
	return (first or specs[1] or {}).id
end

-- What the card shows: { key, x, e, st, loading, state, ends = false once nothing can be answered, mine, chars, canEdit }, or nil without the event.
-- `places`: as if this line-up were the saved one (the page of the line-up, while it is written).
function Card.Model(key, places)
	local e = V.Enabled() and GE():Event(key)
	if not e then return nil end
	local st = GE():Standing(key, places)
	local can, as = GE().CanEdit(key)
	local m = { key = key, x = GE().Key(e.id), e = e, st = st, loading = st == nil, state = V.State(e, st), mine = V.Mine(st), chars = V.OwnChars(),
		canEdit = can == true, asOfficer = as == true, discord = {}, told = {} }
	-- M32.11: who was answered for on Discord (the paste of Raid-Helper) and has not answered here
	if st and ns.EventsRaidHelper then
		m.discord, m.told = ns.EventsRaidHelper.Unanswered(key, st), ns.EventsRaidHelper.Told(key)
	end
	m.ends = m.state ~= "over" and m.state ~= "cancelled"
	return m
end

-- One person of a list: { char, name, classFile, text, token, icon, tip }. `list`: which one it is.
local WAITS = { role = "EVT_W_ROLE", answer = "EVT_W_ANSWER", closed = "EVT_W_CLOSED", line = "EVT_W_LINE" }
local function person(m, row, list)
	local name, classFile = V.Who(row.char)
	local rec, e = row.rec, m.e
	local note = rec and rec.n and escape(rec.n)
	local p = { char = row.char, name = name, classFile = classFile, token = "text-3", tip = { escape(name) } }
	local function tip(text, token) p.tip[#p.tip + 1] = { text = text, token = token or "text-2" } end
	local tree = rec and ns.Specs.Of(classFile)[rec.s]
	local spec = tree and ns.Specs.Name(tree.spec) or ""
	tip(spec ~= "" and spec .. ", " .. roleName(row.role) or roleName(row.role))
	if note then tip(note, "text-1") end
	p.text = list ~= "role" and note or spec   -- in the columns of the roles the specialisation, in the lists the note
	local function mark(text, token)           -- why it is where it is, before the note
		p.text, p.token = list ~= "role" and note and text .. V.SEP .. note or text, token or p.token
		tip(text)
	end
	if list == "role" and rec and rec.a == "l" then
		p.icon, p.token = V.ICONS.late, "warn"
		tip(L["EVT_LATE"])
	end
	if list == "reserve" and WAITS[row.why] then mark(L[WAITS[row.why]])
	elseif row.why == "level" then mark(L["EVT_FROM_LEVEL"]:format(e.v), "warn")
	elseif row.why == "rank" then mark(L["EVT_FROM_RANK"]:format(rankName(e.k)), "warn")
	elseif row.why == "gone" then mark(L["EVT_W_GONE"])
	elseif row.why == "other" then mark(L["EVT_W_OTHER"])
	elseif row.why == "nottaken" then mark(L["REVF_NOTTAKEN"])
	elseif list == "absent" and rec.a == "w" then mark(L["EVT_WITHDRAWN"]) end
	if row.left then
		mark(L["EVT_W_LEFT"], "warn")
		p.icon = "warning"
	elseif row.hand then mark(L[m.told and m.told[row.char] and not rec and "EVT_DISCORD" or "EVT_W_HAND"]) end
	if row.moved and m.canEdit and m.ends and rec.a ~= "n" and rec.a ~= "w" then   -- EVT-18: the organiser sees who has not said that the new time is good
		tip(L["EVT_W_MOVED"])
		p.icon = p.icon or "warning"
	end
	return p
end
Card.Person = person

-- The people said for on Discord, as the lists show them: { char, name, classFile, icon, text, token, tip }, in the order of the export.
function Card.DiscordPeople(m)
	local out = {}
	for i, one in ipairs(m.discord) do
		local name, classFile = V.Who(one.char)
		local answer = V.Answer({ rec = { a = one.answer } })
		local p = { char = one.char, name = name, classFile = classFile, icon = answer.icon, token = answer.token, text = answer.text, discord = one, role = one.role,
			tip = { escape(name) } }
		p.tip[2] = { text = roleName(one.role), token = "text-2" }
		p.tip[3] = { text = L["EVT_DISCORD_TIP"], token = "text-3" }
		out[i] = p
	end
	return out
end

-- The lists of the card: { roles = { { role, title, n, max, people } x 4 }, more = { { id, title, icon, token, people } } }, in `more` only those with somebody.
function Card.People(m)
	local st, out = m.st, { roles = {}, more = {} }
	if not st then return out end
	local late = {}
	for i, letter in ipairs(Card.ROLES) do
		local name, people = GE().ROLES[letter], {}
		for _, row in ipairs(st.places) do
			if row.role == letter then
				people[#people + 1] = person(m, row, "role")
				if row.rec and row.rec.a == "l" and not row.left then late[#late + 1] = person(m, row, "late") end
			end
		end
		out.roles[i] = { role = name, title = L["SEASON_FIELD_" .. name:upper()], n = st.roles[letter].n, max = st.roles[letter].max, people = people }
	end
	local function add(id, title, icon, token, rows)
		local people = id == "late" and rows or {}
		for i, row in ipairs(id ~= "late" and rows or {}) do
			people[i] = person(m, row, id)
			if id == "reserve" then people[i].name = i .. ". " .. people[i].name end
		end
		if #people > 0 then out.more[#out.more + 1] = { id = id, title = L[title], icon = icon, token = token, people = people } end
	end
	add("late", "EVT_LATE", V.ICONS.late, "warn", late)
	add("tentative", "EVT_TENTATIVE", V.ICONS.tentative, "warn", st.tentative)
	add("reserve", "EVT_RESERVE", V.ICONS.reserve, "text-2", st.reserve)
	if #m.discord > 0 and m.state ~= "cancelled" then   -- M32.11: said on Discord, until the player answers here; no place of their own
		out.more[#out.more + 1] = { id = "discord", title = L["EVT_DISCORD"], icon = V.ICONS.discord, token = "text-2", people = Card.DiscordPeople(m) }
	end
	add("absent", "EVT_S_ABSENT", V.ICONS.absent, "text-3", st.absent)
	if m.state == "cancelled" then add("apart", "EVT_S_HAD", V.ICONS.coming, "text-3", st.apart)
	else add("apart", "EVT_OUT", "warning", "warn", st.apart) end
	return out
end

-- SPEC-30 §10.1: FDCP proposes a credit for who did not play and does not see the sign-ups here. For the officers of a guild that uses it, on an official
-- raid: the names of who said in time that they would not come, or declared an absence for the day. nil for everybody else.
function Card.Excused(m)
	local I = ns.Integrations
	if m.x.kind ~= "o" or m.e.c ~= "raid" or not (I and I:Uses("fdcp")) or not (ns.Role and ns.Role:IsOfficer()) or not m.st or m.state == "cancelled" then return nil end
	local out, seen = {}, {}
	local function add(guid, name)
		local key = guid and ns.RaidHelper.AccountKey(guid) or name
		if not seen[key] then seen[key], out[#out + 1] = true, escape(name) end
	end
	for _, row in ipairs(m.st.absent) do if row.rec.time < m.st.closes then add(row.char, (V.Who(row.char))) end end
	local away = Card.away   -- the absences of the whole guild: not at every key that is pressed
	if not away or away.at ~= m.e.s or now() - away.read > 30 then
		away = { at = m.e.s, read = now(), list = ns.Absence and ns.Absence:Covering(m.e.s) or {} }
		Card.away = away
	end
	for _, one in ipairs(away.list) do
		local member = ns.Roster:ByName(one.name)
		add(member and member.guid, member and member.short or one.name)
	end
	table.sort(out, ns.Normalize.Less)
	return out
end

-- The facts at the left: { { icon, text, token? } }.
function Card.Facts(m)
	local e, out = m.e, {}
	local function add(icon, text, token) out[#out + 1] = { icon = icon, text = text, token = token } end
	add("calendar_month", V.When(e))
	if realm() < e.s then add("schedule", V.Soon(e)) end
	add("location_on", escape(V.Where(e)) .. (e.m and V.SEP .. L["EVT_PLACES"]:format(e.m) or ""))
	if m.state == "open" or m.state == "full" then
		add("lock_open", L["EVT_CLOSES"]:format(ns.TimersView.LeftText(GE().Closing(e, ns.Dates.Offset()) - now())))
	elseif m.state == "closed" then add("lock", L["EVT_CLOSED"]) end
	add("person", L["EVT_BY"]:format(escape((V.Who(m.x.creator)))))
	if e.v then add("info", L["EVT_FROM_LEVEL"]:format(e.v)) end
	if e.k then add("info", L["EVT_FROM_RANK"]:format(rankName(e.k))) end
	if e.y then add("info", L["EVT_REASON"]:format(escape(e.y)), "warn") end
	local says = ns.RecordState and ns.RecordState.Of(GE().SET, e.id)
	if says then add(says.icon, says.text, says.token) end
	local excused = Card.Excused(m)
	if excused then
		add("paid", L["EVL_FDCP_CARD"])
		if #excused > 0 then add(V.ICONS.absent, L["EVL_EXCUSED"]:format(table.concat(excused, ", "))) end
	end
	return out
end

-- Where this player stands, in one line: { text, icon, token }.
function Card.Status(m)
	if m.loading then return { text = L["EVT_LOADING"], icon = V.ICONS.reserve, token = "text-2" } end
	if m.state == "cancelled" then return { text = L["EVT_IS_CANCELLED"], icon = "info", token = "warn" } end
	local row = m.mine
	if not row and m.ends and #m.discord > 0 then   -- M32.11: said on Discord, not here yet
		local me = ns.Compat.Player.GUID()
		for _, one in ipairs(m.discord) do
			if me and ns.Store:SameAccount(me, one.char) then
				local a = V.Answer({ rec = { a = one.answer } })
				return { text = L["EVT_DISCORD_YOU"]:format(a.text), icon = V.ICONS.discord, token = "accent-text" }
			end
		end
	end
	if not row then return { text = L[m.ends and "EVENTS_ANSWER_NONE" or "EVT_IS_OVER"], icon = "info", token = m.ends and "accent-text" or "text-2" } end
	local a = V.Answer(row)
	if row.place and not row.left then a.text = row.group and L["EVT_GROUP"]:format(row.group) or L["EVT_PLACE"]
	elseif row.wait and not row.left then a.text = L["EVT_WAIT"]:format(row.wait) end
	a.text = escape((V.Who(row.char))) .. ": " .. a.text .. (row.rec and ns.RecordState and ns.RecordState.Mark(GE().SET, row.rec.id) or "")
	return a
end

local function charOf(m, guid)
	for _, c in ipairs(m.chars) do if c.guid == guid then return c end end
	return nil
end
local function split(spec) return tonumber((spec or ""):sub(1, 1)), (spec or ""):sub(2, 2) end
-- The saved answer of the character of the draft.
local function saved(m, d) return m.mine and m.mine.char == d.char and m.mine.rec or nil end

-- The other character of this player that has answered, or nil: who saves with another one changes it (EVT-24).
function Card.Other(m, d)
	local row = m.mine
	return row and row.rec and row.char ~= d.char and row.char or nil
end

-- Is the draft what is saved already? A sign-up for another start is not: saving it again says that the new time is good (EVT-18).
function Card.Same(m, d)
	local rec = saved(m, d)
	if not rec or not d.a then return false end
	local tree, role = split(d.spec)
	return (rec.a == d.a or rec.a == "w" and d.a == "n") and rec.s == tree and rec.r == role and (rec.n or "") == (d.n or "") and rec.t == m.e.s
end

-- What the player should know before Save: a text and its colour. The first that is true.
function Card.Hint(m, d)
	local e, st, char, rec = m.e, m.st, charOf(m, d.char), saved(m, d)
	if not char or not st then return L["EVT_LOADING"], "text-3" end
	local other = Card.Other(m, d)
	if other then return L["EVT_H_OTHER"]:format(escape((V.Who(other))), escape(char.name)), "warn" end
	if rec and rec.t ~= e.s and rec.a ~= "w" and rec.a ~= "n" and rec.a == d.a then return L["EVT_H_MOVED"], "warn" end
	if d.a == "n" then return "", "text-3" end
	if e.v and char.level and char.level < e.v then return L["EVT_H_LEVEL"]:format(e.v), "warn" end
	if e.k and char.rankIndex and char.rankIndex > e.k then return L["EVT_H_RANK"]:format(rankName(e.k)), "warn" end
	local _, role = split(d.spec)
	if not HOLDS[d.a] or rec and rec.p and rec.r == role and (rec.a == "r") == (d.a == "r") then return "", "text-3" end   -- the place it has stays
	local r = st.roles[role]
	local none = st.full or r ~= nil and r.max ~= nil and r.n >= r.max
	if e.f and none then return L["EVT_H_FULL"], "warn" end
	if m.state == "closed" or m.state == "started" then return L["EVT_H_CLOSED"], "warn" end
	if d.a == "r" then return "", "text-3" end
	if st.line then return L["EVT_H_LINE"], "text-2" end
	if none then return L["EVT_H_RESERVE"], "warn" end
	return "", "text-3"
end

local ERRORS = { full = "EVT_H_FULL", over = "EVT_IS_OVER", cancelled = "EVT_IS_CANCELLED", missing = "EVT_GONE", note = "EVT_ERR_NOTE", roster = "EVT_LOADING",
	own = "EVT_ERR_OWN" }
function Card.ErrorText(why) return L[ERRORS[why] or "EVT_ERR_OTHER"] end

-- Why Save cannot be pressed: a text, or nil.
function Card.Blocked(m, d)
	if not d.char or not m.st then return L["EVT_LOADING"] end
	if not d.a then return L["EVT_H_PICK"] end
	if not d.spec then return L["EVENTS_ERR_ROLE"] end
	if Card.Same(m, d) then return L["EVT_H_SAME"] end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The own answer
---------------------------------------------------------------------------------------------------------------------
function Card:Begin() self.draft, self.said, self.part, self.done = nil, nil, "event", nil if ns.ScheduleLineup then ns.ScheduleLineup:Close() end end

---------------------------------------------------------------------------------------------------------------------
-- What can be done with the event (M32.5)
---------------------------------------------------------------------------------------------------------------------
Card.ACTION_KEYS = { edit = "EVT_EDIT", duplicate = "EVT_DUPLICATE", template = "EVT_AS_TEMPLATE", close = "EVT_CLOSE_SIGNUPS", open = "EVT_REOPEN",
	group = "EVT_MAKE_GROUP", cancel = "EVT_CANCEL_EVENT", delete = "EVT_DELETE" }
Card.ACTION_ORDER = { "edit", "duplicate", "template", "close", "open", "group", "cancel", "delete" }
Card.STRIP = 36           -- the row of the icons, when there is one

function Card.Actions(m) return ns.ScheduleFormModel.Actions(m) end

function Card:Do(id)
	local m, FM = self.model, ns.ScheduleFormModel
	if not (m and FM) then return false end
	local function say(text, token)
		self.done = { text = text, token = token or "ok" }
		V:Draw()
	end
	if id == "edit" or id == "duplicate" then
		local ok, why = ns.ScheduleForm:Open({ mode = id, key = m.key })
		if not ok then say(FM.Text(why), "warn") end
		return ok
	elseif id == "template" then   -- M32.10: the form of a template with this event's content, on the page Templates and repeats
		local ok, why = ns.ScheduleForm:Open({ mode = "template", key = m.key })
		if not ok then say(FM.Text(why), "warn") end
		return ok
	elseif id == "close" or id == "open" then
		local rec, why = GE():Close(m.key, id == "close")
		if rec then say(L[id == "close" and "EVT_CLOSED_DONE" or "EVT_OPENED_DONE"]) else say(FM.Text(why), "warn") end
		return rec ~= nil
	elseif id == "group" then
		local ok = FM.MakeGroup(m.key)
		if not ok then say(L["EVT_ERR_OTHER"], "warn") end
		return ok
	elseif id == "cancel" then   -- the reason is for the people who signed up; it cannot be taken back
		return ns.ScheduleDialogs:Ask({ title = L["EVTF_ASK_CANCEL"], text = L["EVTF_ASK_CANCEL_TEXT"], confirm = L["EVT_CANCEL_EVENT"],
			field = { label = L["EVTF_REASON"], max = GE().REASON_MAX }, onConfirm = function(text)
				local rec, why = GE():Cancel(m.key, (text:gsub("^%s+", ""):gsub("%s+$", "")))
				if not rec then return (FM.Text(why)) end
				say(L["EVTF_CANCELLED_DONE"])
			end })
	elseif id == "delete" then
		return ns.ScheduleDialogs:Ask({ title = L["EVTF_ASK_DELETE"], text = L["EVTF_ASK_DELETE_TEXT"], confirm = L["EVT_DELETE"], onConfirm = function()
			local rec, why = GE():Delete(m.key)
			if not rec then return (FM.Text(why)) end
			V:ShowList()
			V.message = { text = L["EVTF_DELETED_DONE"], token = "ok" }
			V:Draw()
		end })
	end
	return false
end

-- What the form shows while the player has written nothing: the saved answer, or the proposal.
local function fresh(m, guid)
	local rec = m.mine and m.mine.rec
	local char = charOf(m, guid or rec and m.mine.char or ns.Compat.Player.GUID()) or m.chars[1]
	if not char then return { n = "" } end
	if rec and m.mine.char == char.guid then return { char = char.guid, spec = rec.s .. rec.r, a = rec.a == "w" and "n" or rec.a, n = rec.n or "" } end
	return { char = char.guid, spec = Card.Propose(char, m.st), n = "" }
end

local function touch(self)
	self.draft.touched, self.said = true, nil
	V:Draw()
end
function Card:Pick(a) if self.draft then self.draft.a = a touch(self) end end
function Card:SetSpec(id) if self.draft then self.draft.spec = id touch(self) end end
function Card:SetNote(text) if self.draft and self.draft.n ~= text then self.draft.n = text touch(self) end end
function Card:SetChar(guid)
	local m, old = self.model, self.draft
	if not (m and old and charOf(m, guid)) then return end
	self.draft = fresh(m, guid)
	self.draft.a, self.draft.n = old.a or self.draft.a, old.n
	touch(self)
end

function Card:Save()
	local m, d = self.model, self.draft
	if not (m and d and m.ends) or Card.Blocked(m, d) then return false end
	local tree, role = split(d.spec)
	local note = d.n:gsub("^%s+", ""):gsub("%s+$", "")
	-- the page has said that another character gives way (the hint and the word on the button): this click is the answer
	local rec, why = GE():Sign(d.char, m.key, { a = d.a, s = tree, r = role, n = note }, Card.Other(m, d) ~= nil)
	if rec then self.draft, self.said = nil, { text = L["EVT_SAVED"], token = "ok" }
	elseif why == "other" then self.said = nil   -- another computer of this player answered meanwhile: the page shows it now, and asks
	else self.said = { text = Card.ErrorText(why), token = "warn" } end
	V:Draw()
	return rec ~= nil, why
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function line(parent, font, token, justify)   -- one line of text, cut with dots
	local fs = Widgets.Text(parent, font, token, justify or "LEFT")
	fs:SetWordWrap(false)
	fs.tipsWhenCut = true
	return fs
end
local function wrapped(parent, font, token)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap(true)
	return fs
end
local function put(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(width) end
end
local function high(fs, least) return max(least, fs:GetStringHeight() or 0) end

-- Frames used again: :Next() gives one, :Done() hides the rest.
local function pool(make)
	local p = { n = 0 }
	function p:Start() self.n = 0 end
	function p:Next()
		self.n = self.n + 1
		self[self.n] = self[self.n] or make()
		self[self.n]:Show()
		return self[self.n]
	end
	function p:Done() for i = self.n + 1, #self do self[i]:Hide() end end
	return p
end

Card.Pool = pool

-- A card whose content scrolls: .page holds it, :Fit(height) says how high it is.
local function scroller(parent)
	local c = Widgets.Card(parent, {})
	local scroll = CreateFrame("ScrollFrame", nil, c)
	scroll:SetPoint("TOPLEFT", c, "TOPLEFT", V.PAD, -V.PAD)
	scroll:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -V.PAD, V.PAD)
	c.scroll, c.page, c.high = scroll, CreateFrame("Frame", nil, scroll), 0
	c.page:SetSize(200, 1)
	scroll:SetScrollChild(c.page)
	scroll:EnableMouseWheel(true)
	local function to(y)
		scroll:SetVerticalScroll(min(max(0, c.high - (scroll:GetHeight() or 0)), max(0, y)))
		c.scrollbar:Paint(scroll:GetHeight() or 0)
	end
	c.scrollbar = Widgets.ScrollBar(c, function() return c.high, scroll:GetHeight() or 0, scroll:GetVerticalScroll() or 0 end, to)
	c.scrollbar:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -V.PAD)
	scroll:SetScript("OnMouseWheel", function(self, delta) to((self:GetVerticalScroll() or 0) - delta * Card.WHEEL_STEP) end)
	function c:Fit(height)
		self.high = height
		self.page:SetHeight(max(1, height))
		if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
		to(scroll:GetVerticalScroll() or 0)
	end
	return c
end

Card.Scroller = scroller

local function buildInfo(f)
	local c = scroller(f)
	f.info = c
	local page = c.page
	c.title = wrapped(page, "H2", "text-1")
	c.kind = line(page, "BodyMedium", "text-1")
	c.state = Widgets.Badge(page, "", "neutral")
	c.line1, c.line2 = Widgets.Divider(page), Widgets.Divider(page)
	c.text = wrapped(page, "Body", "text-2")
	c.book = line(page, "Small", "text-2")
	c.book:SetText(L["EVT_BOOK"])
	c.facts = pool(function()
		local b = CreateFrame("Frame", nil, page)
		b.icon = Widgets.Icon(b, "info", 16, "text-2", "ARTWORK")
		b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -2)
		b.text = wrapped(b, "Body", "text-1")
		b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 24, -2)
		return b
	end)
	c.links = pool(function()
		return Widgets.Button(page, { icon = "menu_book", text = "", style = "text", dense = true, onClick = function(b) ns.HandbookView:Open("P:" .. b.slug) end })
	end)
end

local function drawInfo(c, m, width)
	local e, page, W, official = m.e, c.page, width - 2 * V.PAD, m.x.kind == "o"
	page:SetWidth(W)
	c.title:SetText(escape(e.n))
	put(c.title, page, 0, 0, W)
	local y = high(c.title, 20) + 8
	V.Marked(c.kind, V.ICONS[official and "official" or "run"], V.KindText(official), official and "accent-text" or "text-2")
	local state = V.StateShown(m.key, m.state)
	local s = V.STATES[state]
	c.state:SetBadge(L[state == "confirm" and "EVA_TO_CONFIRM" or s[1]], s[2])
	c.state:ClearAllPoints()
	c.state:SetPoint("TOPRIGHT", page, "TOPLEFT", W, -y)
	put(c.kind, page, 0, y, max(40, W - (c.state:GetWidth() or 60) - 8))
	y = y + 26
	c.facts:Start()
	for _, fact in ipairs(Card.Facts(m)) do
		local b = c.facts:Next()
		ns.Assets.SetIcon(b.icon, fact.icon)
		Theme.Tint(b.icon, fact.token or "text-2")
		b.text:SetWidth(W - 24)
		b.text:SetText(fact.text)
		local h = max(Card.LINE, high(b.text, 16) + 6)
		b:SetSize(W, h)
		put(b, page, 0, y)
		y = y + h
	end
	c.facts:Done()
	local function rule(t, on)
		t:SetShown(on)
		if not on then return end
		put(t, page, 0, y + 8, W)
		y = y + 18
	end
	rule(c.line1, e.d ~= nil)
	c.text:SetShown(e.d ~= nil)
	if e.d then
		c.text:SetText(escape(e.d))
		put(c.text, page, 0, y, W)
		y = y + high(c.text, 16) + 4
	end
	rule(c.line2, e.o ~= nil)
	c.book:SetShown(e.o ~= nil)
	c.links:Start()
	if e.o then
		put(c.book, page, 0, y, W)
		y = y + 20
		for _, slug in ipairs(e.o) do
			local rec, b = ns.Store:Get("handbook", "P:" .. slug), c.links:Next()
			b.slug = slug
			b:SetLabel(escape(rec and rec.title or slug))
			b:SetEnabled(rec ~= nil)   -- the page is not here yet, or was deleted
			put(b, page, -12, y)
			y = y + 34
		end
	end
	c.links:Done()
	c:Fit(y)
end

local function buildPeople(f)
	local c = scroller(f)
	f.people = c
	local page = c.page
	c.title = line(page, "H2", "text-1")
	c.title:SetText(L["EVT_SIGNUPS"])
	c.count = Widgets.Text(page, "Mono", "text-1", "RIGHT")
	c.places = Widgets.ThinBar(page, { width = 44 })
	c.none = wrapped(page, "Body", "text-3")
	c.line = Widgets.Divider(page)
	c.heads = pool(function()
		local h = CreateFrame("Frame", nil, page)
		h:SetHeight(Card.LINE)
		h.icon = Widgets.Icon(h, "info", 16, "text-1", "ARTWORK")
		h.icon:SetPoint("LEFT", h, "LEFT", 0, 0)
		h.n = Widgets.Text(h, "Mono", "text-2", "RIGHT")
		h.n:SetPoint("RIGHT", h, "RIGHT", 0, 0)
		h.text = line(h, "BodyMedium", "text-1")
		h.text:SetPoint("LEFT", h, "LEFT", 22, 0)
		return h
	end)
	c.rows = pool(function()
		local b = CreateFrame("Button", nil, page)
		b:SetHeight(Card.LINE)
		Widgets.RowHover(b)
		b.mark = Widgets.ClassMark(b)
		b.mark:SetPoint("LEFT", b, "LEFT", 3, 0)
		b.name, b.text = line(b, "Body", "text-1"), line(b, "Small", "text-3")
		b.name:SetPoint("LEFT", b, "LEFT", 20, 0)
		Widgets.Tooltip.Attach(b, function(self) return self.person and self.person.tip or nil end, "BOTTOM")
		b:SetScript("OnClick", function(self) if self.person and ns.MemberCard then ns.MemberCard:Open(self.person.char) end end)
		return b
	end)
end

-- One person: the mark and the name in the class colour, then the specialisation (at the right, in the columns of the roles) or the note.
local function drawPerson(b, p, page, x, y, width, column)
	b.person = p
	put(b, page, x, y, width)
	local c = RAID_CLASS_COLORS and p.classFile and RAID_CLASS_COLORS[p.classFile]
	if c then Widgets.PaintClassMark(b.mark, c.r, c.g, c.b) else Widgets.ClearClassMark(b.mark) end
	Widgets.PaintName(b.name, p.classFile)
	b.name:SetText(escape(p.name))
	V.Marked(b.text, p.icon, p.text, p.token)
	local half = floor((width - 24) * (column and 0.56 or 0.4))
	b.name:SetWidth(half)
	b.text:SetJustifyH(column and "RIGHT" or "LEFT")
	b.text:ClearAllPoints()
	b.text:SetPoint("LEFT", b, "LEFT", 24 + half, 0)
	b.text:SetWidth(max(10, width - 24 - half))
end

local function drawPeople(c, m, width)
	local page, W, limit = c.page, width - 2 * V.PAD, m.e.m
	page:SetWidth(W)
	local n = m.st and #m.st.places or 0
	put(c.title, page, 0, 0, max(40, W - 120))
	c.count:ClearAllPoints()
	c.count:SetPoint("TOPRIGHT", page, "TOPLEFT", W - (limit and 52 or 0), -3)
	c.count:SetText(not m.st and "" or limit and ("%d/%d"):format(n, limit) or tostring(n))
	c.places:SetShown(limit ~= nil and m.st ~= nil)
	c.places:ClearAllPoints()
	c.places:SetPoint("TOPRIGHT", page, "TOPLEFT", W, -9)
	c.places:SetFraction(limit and n / limit or 0)
	local lists = Card.People(m)
	local y, some = 32, n > 0 or #lists.more > 0
	c.none:SetShown(not some)
	c.line:SetShown(n > 0 and #lists.more > 0)
	c.heads:Start()
	c.rows:Start()
	local function head(icon, token, text, x, w)
		local h = c.heads:Next()
		h:SetWidth(w)
		put(h, page, x, y)
		ns.Assets.SetIcon(h.icon, icon, true)
		Theme.Tint(h.icon, token)
		h.text:SetText(text)
		return h
	end
	if not some then
		c.none:SetText(L[m.loading and "EVT_LOADING" or "EVT_NOBODY"])
		put(c.none, page, 0, y, W)
		y = y + 20
	end
	if n > 0 then   -- the four roles, side by side as far as they fit
		local cols = W >= Card.WIDE and 4 or W >= Card.HALF and 2 or 1
		local each = floor((W - (cols - 1) * 16) / cols)
		for first = 1, 4, cols do
			local tall = 0
			for i = first, min(4, first + cols - 1) do
				local role, x = lists.roles[i], (i - first) * (each + 16)
				local h = head(ns.Assets.RoleIcon(role.role), "text-1", role.title, x, each)
				h.n:SetText(role.max and ("%d/%d"):format(role.n, role.max) or tostring(role.n))
				h.text:SetWidth(max(10, each - 22 - 44))
				for k, p in ipairs(role.people) do drawPerson(c.rows:Next(), p, page, x, y + 26 + (k - 1) * Card.LINE, each, true) end
				tall = max(tall, 26 + #role.people * Card.LINE)
			end
			y = y + tall + 10
		end
		put(c.line, page, 0, y, W)
		y = y + 8
	end
	local cols = W >= Card.WIDE and 2 or 1
	local each = floor((W - (cols - 1) * 16) / cols)
	for _, list in ipairs(lists.more) do
		local h = head(list.icon, list.token, ("%s (%d)"):format(list.title, #list.people), 0, W)
		h.n:SetText("")
		h.text:SetWidth(W - 22)
		y = y + 26
		for k, p in ipairs(list.people) do drawPerson(c.rows:Next(), p, page, ((k - 1) % cols) * (each + 16), y + floor((k - 1) / cols) * Card.LINE, each, false) end
		y = y + ceil(#list.people / cols) * Card.LINE + 8
	end
	c.heads:Done()
	c.rows:Done()
	c:Fit(y)
end

local function buildForm(f)
	local c = Widgets.Card(f, {})
	f.form = c
	c:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	c:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	c.status = line(c, "BodyMedium", "text-1")
	c.labels = {}
	for i, key in ipairs({ "EVT_WITH", "EVT_AS", "EVT_NOTE" }) do
		c.labels[i] = line(c, "Small", "text-2")
		c.labels[i]:SetText(L[key])
	end
	c.char = Widgets.Select(c, { width = 180, onSelect = function(id) if not Card.painting then Card:SetChar(id) end end })
	c.spec = Widgets.Select(c, { width = 180, onSelect = function(id) if not Card.painting then Card:SetSpec(id) end end })
	c.note = Widgets.EditBox(c, { width = 200, height = 32, maxLetters = GE().NOTE_MAX, placeholder = L["GPED_ITEM_OPTIONAL"],
		onChange = function(text, user) if user and not Card.painting then Card:SetNote(text) end end })
	c.answers = {}
	for i, a in ipairs(V.ANSWERS) do
		local b = Widgets.Chip(c, { text = L[a.word], icon = V.ICONS[a.icon], style = "chip", onClick = function() Card:Pick(a.id) end })
		Widgets.Tooltip.Attach(b, function() return { L[a.word], { text = L[a.word .. "_TIP"], token = "text-2" } } end, "TOP")
		b.answer, c.answers[i] = a.id, b
	end
	c.save = Widgets.Button(c, { icon = ns.Assets.ActionIcon("EVT_SAVE"), text = L["EVT_SAVE"], style = "filled", dense = true, confirm = true,
		onClick = function() Card:Save() end })
	if c.save.SetMotionScriptsWhileDisabled then c.save:SetMotionScriptsWhileDisabled(true) end
	Widgets.Tooltip.Attach(c.save, function()   -- off: the reason under the mouse
		local why = Card.model and Card.draft and Card.Blocked(Card.model, Card.draft)
		return why and { L["EVT_SAVE"], { text = why, token = "text-2" } } or nil
	end, "TOP")
	c.hint = wrapped(c, "Small", "text-3")
	Widgets.FormKeys({ c.note }, c.save)
end

-- Fills the form and returns the height it takes.
local function drawForm(c, m, width)
	local W, d, status = width - 2 * V.PAD, Card.draft, Card.Status(m)
	V.Marked(c.status, status.icon, status.text, status.token)
	put(c.status, c, V.PAD, 12, W)
	local on = m.ends and not m.loading and #m.chars > 0
	for _, list in ipairs({ c.labels, c.answers, { c.char, c.spec, c.note, c.save, c.hint } }) do
		for _, region in ipairs(list) do region:SetShown(on) end
	end
	if not on then return 42 end
	Card.painting = true
	local choices = {}
	for i, own in ipairs(m.chars) do
		choices[i] = { id = own.guid, classFile = own.classFile, text = ("%s, %s %d"):format(escape(own.name), ns.Roster.ClassName(own.classFile) or "?", own.level or 0) }
	end
	c.char:SetChoices(choices)
	c.char:Select(d.char, true)
	c.spec:SetChoices(Card.Specs((charOf(m, d.char) or {}).classFile))
	if d.spec then c.spec:Select(d.spec, true) end
	if c.note:GetText() ~= d.n then c.note:SetText(d.n) end
	for _, b in ipairs(c.answers) do b:SetSelected(b.answer == d.a) end
	Card.painting = nil
	-- the fields: on one line, or the note under the two menus
	local one = W >= 520
	local menu = one and min(220, floor((W - 24) * 0.3)) or floor((W - 12) / 2)
	put(c.labels[1], c, V.PAD, 40, menu)
	put(c.char, c, V.PAD, 56, menu)
	put(c.labels[2], c, V.PAD + menu + 12, 40, menu)
	put(c.spec, c, V.PAD + menu + 12, 56, menu)
	local x, y, room = V.PAD, 94, W
	if one then x, y, room = V.PAD + 2 * (menu + 12), 40, W - 2 * (menu + 12) end
	put(c.labels[3], c, x, y, room)
	put(c.note, c, x, y + 16, room)
	y = y + 58
	-- the answers, with Save at the end of their last line
	c.save:SetLabel(L[Card.Other(m, d) and "EVT_CHANGE" or "EVT_SAVE"])
	y = y + Widgets.Flow(c, c.answers, W - (c.save:GetWidth() or 90) - 12, 32, 8, V.PAD, y)
	c.save:ClearAllPoints()
	c.save:SetPoint("TOPRIGHT", c, "TOPRIGHT", -V.PAD, -(y - 34))
	c.save:SetEnabled(Card.Blocked(m, d) == nil)
	local text, token = Card.Hint(m, d)
	if Card.said then text, token = Card.said.text, Card.said.token end
	Widgets.Say(c.hint, text, token)
	put(c.hint, c, V.PAD, y + 8, W)
	return y + 8 + high(c.hint, 14) + 10
end

local function build(page)
	local f = CreateFrame("Frame", nil, page)
	f:SetAllPoints(page)
	f.back = Widgets.Button(f, { icon = ns.Assets.ActionIcon("EVT_BACK"), text = L["EVT_BACK"], style = "text", dense = true, onClick = function() V:ShowList() end })
	f.back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.parts = Widgets.Segmented(f, { { id = "event", text = L["EVENTS_COL_TITLE"] }, { id = "people", text = L["EVT_SIGNUPS"] } }, function(id)
		if Card.part ~= id then Card.part = id V:Draw() end
	end)
	f.parts:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -2)
	buildInfo(f)
	buildPeople(f)
	buildForm(f)
	-- over the cards, for who may change the event: one icon for each action, the tooltip says it (a choice in a row is never a long button)
	f.strip = CreateFrame("Frame", nil, f)
	f.strip:SetHeight(Card.STRIP)
	f.act = {}
	for _, id in ipairs(Card.ACTION_ORDER) do
		local b = Widgets.IconButton(f.strip, { icon = ns.Assets.ActionIcon(Card.ACTION_KEYS[id]), dense = true, onClick = function() Card:Do(id) end })
		if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end   -- off: the reason under the mouse
		Widgets.Tooltip.Attach(b, function(self)
			local a = self.action
			if not a then return nil end
			local out = { a.label }
			if a.tip then out[#out + 1] = { text = a.tip, token = "text-2" } end
			if not a.enabled and a.why then out[#out + 1] = { text = a.why, token = "warn" } end
			return out
		end, "BOTTOM")
		b.id, f.act[id] = id, b
	end
	f.done = line(f.strip, "Small", "text-2")
	f.lineup = Widgets.Button(f, { icon = ns.Assets.ActionIcon("EVL_TITLE"), text = L["EVL_TITLE"], style = "tonal", dense = true, onClick = function() ns.ScheduleLineup:Open(Card.model.key) end })
	Widgets.Tooltip.Attach(f.lineup, function()
		local m = Card.model
		local access = m and ns.ScheduleLineupModel.Access(m)
		return access and { L["EVL_TITLE"], { text = L[access == "edit" and "EVL_TIP_EDIT" or "EVL_TIP_READ"], token = "text-2" } } or nil
	end, "BOTTOM")
	f.attendance = Widgets.Button(f, { icon = ns.Assets.ActionIcon("OFF_PAGE_ATTENDANCE"), text = L["OFF_PAGE_ATTENDANCE"], style = "tonal", dense = true, onClick = function() ns.AttendanceView:Open(Card.model.key) end })
	Widgets.Tooltip.Attach(f.attendance, { L["OFF_PAGE_ATTENDANCE"], { text = L["EVA_TIP_OPEN"], token = "text-2" } }, "BOTTOM")
	return f
end

-- Attendance is a button of an official event from its start, for officers of the game (M32.8, SPEC-30 §9.3): not for a rank that was chosen for the events.
function Card.CanAttend(m)
	return m ~= nil and m.x.kind == "o" and (m.state == "started" or m.state == "over") and ns.GuildEventLog ~= nil and ns.GuildEventLog.CanSee()
end

-- The icons that this player has for this event, left to right; the word of what was done after them. Returns the room the row takes.
local function drawStrip(f, m, width)
	local actions, by = Card.Actions(m), {}
	for _, a in ipairs(actions) do by[a.id] = a end
	-- Line-up: at the right of the head; in a narrow page, whose head is full, before the icons
	local LM, narrow = ns.ScheduleLineupModel, f.narrow
	local access = LM.Access(m)
	local moved = access == "edit" and LM.Unsaved(m.key) or 0
	f.lineup:SetShown(access ~= nil)
	f.lineup:ClearAllPoints()
	if narrow then f.lineup:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -Card.HEAD) else f.lineup:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) end
	local attend = Card.CanAttend(m)
	f.attendance:SetShown(attend)
	f.attendance:ClearAllPoints()
	if narrow then f.attendance:SetPoint("TOPLEFT", f, "TOPLEFT", access and (f.lineup:GetWidth() or 100) + 8 or 0, -Card.HEAD)
	elseif access then f.attendance:SetPoint("RIGHT", f.lineup, "LEFT", -8, 0) else f.attendance:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0) end
	local said = Card.done or moved > 0 and { text = L["EVL_UNSAVED_CARD"]:format(moved), token = "warn" } or nil
	local shown = #actions > 0 or said ~= nil or narrow and (access ~= nil or attend)
	f.strip:SetShown(shown)
	if not shown then return 0 end
	f.strip:ClearAllPoints()
	f.strip:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(Card.HEAD - 4))
	f.strip:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -(Card.HEAD - 4))
	local x = narrow and (access and (f.lineup:GetWidth() or 100) + 8 or 0) + (attend and (f.attendance:GetWidth() or 100) + 8 or 0) or 0
	for _, id in ipairs(Card.ACTION_ORDER) do
		local b, a = f.act[id], by[id]
		b.action = a
		b:SetShown(a ~= nil)
		if a then
			b:ClearAllPoints()
			b:SetPoint("LEFT", f.strip, "LEFT", x, 0)
			b:SetEnabled(a.enabled)
			x = x + 36
		end
	end
	f.done:SetShown(said ~= nil)
	f.done:ClearAllPoints()
	f.done:SetPoint("LEFT", f.strip, "LEFT", x + 8, 0)
	f.done:SetPoint("RIGHT", f.strip, "RIGHT", 0, 0)
	Widgets.Say(f.done, said and said.text or "", said and said.token or "text-2")
	return Card.STRIP
end

-- Draws the card of the event `key` on the page; false when there is no such event any more.
function Card:Draw(page, key)
	local m = Card.Model(key)
	self.model = m
	if not m then self.draft = nil return false end
	self.frame = self.frame or build(page)
	local f = self.frame
	if not (self.draft and self.draft.touched and charOf(m, self.draft.char)) then self.draft = fresh(m) end
	local width = page:GetWidth() or 0
	local narrow = V.Narrow(width)
	if width < 100 then width = 900 end
	f.narrow = narrow
	local foot = drawForm(f.form, m, width)
	f.form:SetHeight(foot)
	f.parts:SetShown(narrow)
	f.parts:Select(self.part)
	local top = Card.HEAD + drawStrip(f, m, width)
	f.info:SetShown(not narrow or self.part == "event")
	f.people:SetShown(not narrow or self.part == "people")
	local infoWidth = narrow and width or Card.INFO_WIDTH
	f.info:ClearAllPoints()
	f.info:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, foot + V.GAP)
	f.info:SetWidth(infoWidth)
	local x = narrow and 0 or infoWidth + V.GAP
	f.people:ClearAllPoints()
	f.people:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
	f.people:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, foot + V.GAP)
	if f.info:IsShown() then drawInfo(f.info, m, infoWidth) end
	if f.people:IsShown() then drawPeople(f.people, m, width - x) end
	return true
end

if ns.addon then ns.addon.ScheduleCard = Card end
