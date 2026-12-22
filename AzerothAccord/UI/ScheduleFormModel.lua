-- ScheduleFormModel: what the form of a guild event and the actions of its card say and do, without a frame (M32.5; SPEC-30 §3.1, §3.3, §8, §9.4,
-- §9.8; EVT-17 to EVT-19, EVT-52). Lua 5.1, tested offline. Only while the switch `schedule` is on (on since M32.7b).
--
-- A DRAFT is what the player is writing: every field as it was typed (texts), so that nothing is lost when the guild's data change or a save is
-- refused. The rules are Data/GuildEvents.lua's alone (GE.WrongField, GE:Create, GE:Change): this file turns the draft into the form of a
-- record, asks the data module and writes its reason in words next to the field. It adds no limit of its own; the limits in the hints are the
-- module's constants. Nothing is sent before Submit.
--   FM.New(kind), FM.FromEvent(key, mode) -> draft | nil, reason       mode: "edit" | "duplicate"
--   FM.SetKind, SetCategory, SetInstance, SetPlace, SetRole, TogglePage (they keep what the player chose by hand)
--   FM.Parse(draft) -> form | nil, field          FM.Problem(draft) -> field, text | nil        FM.Text(why, draft) -> the words of a reason
--   FM.Submit(draft) -> { rec, key } | { why, field, text, soon }        FM.Preview(draft) -> lines      FM.Actions(model) -> the icons of the card
--   FM.Group(event) -> the arguments of ScheduleView... GroupsView:Compose        FM.Ranks(), FM.SaveRanks(indexes, from)
--   M32.10: FM.NewTemplate(key?), FromTemplate(id), NewRepeat(), FromRepeat(id), ApplyTemplate(draft, id), TemplateChoices(), IsPlan(draft),
--   CanPlan(), RepeatText(first day, minute, every), WeekdayText(day), EveryChoices(), AheadChoices(current), Minutes(text), Fill(draft, form)
local ADDON_NAME, ns = ...
ns = ns or {}
local FM = {}
ns.ScheduleFormModel, ns.modules = FM, ns.modules or {}
ns.modules.ScheduleFormModel = FM

local L = ns.L
local type, ipairs, pairs, tonumber, tostring, floor, next = type, ipairs, pairs, tonumber, tostring, math.floor, next
local DAY = 86400

FM.CATEGORIES = { "raid", "dungeon", "pvp", "quest", "other" }
FM.CATEGORY_TEXT = { raid = "GRP_KIND_RAID", dungeon = "GRP_KIND_DUNGEON", pvp = "GRP_KIND_PVP", quest = "GRP_KIND_QUEST", other = "GRP_KIND_OTHER" }
FM.DURATIONS = { 30, 60, 90, 120, 150, 180, 240, 300, 360, 420, 480 }      -- minutes: the choices of Lasts (30 to 480)
FM.CLOSINGS = { 0, 1, 2, 3, 6, 12, 24, 48, 72 }                              -- hours before the start; 0: at the start
FM.ROLE_ORDER = { "t", "h", "m", "r" }
FM.PAGES_MAX = 3
FM.FIELDS = { "title", "category", "where", "start", "duration", "closing", "places", "roles", "level", "fromrank", "description", "pages" }

local function GE() return ns.GuildEvents end
local function realm() return ns.Calendar.RealmNow() end
local function trim(text) return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

---------------------------------------------------------------------------------------------------------------------
-- Who can do what
---------------------------------------------------------------------------------------------------------------------
-- The kinds this player may create: "o" (official), "m" (member run).
function FM.Kinds()
	local out = {}
	if GE() and GE().CanOfficial() then out[#out + 1] = "o" end
	if GE() and GE().CanRun() then out[#out + 1] = "m" end
	return out
end
function FM.CanCreate() return #FM.Kinds() > 0 end
function FM.CanChooseRanks() return GE() ~= nil and GE().Enabled() and ns.Role ~= nil and ns.Role:IsOfficer() == true and GE().CanOfficial() == true end

---------------------------------------------------------------------------------------------------------------------
-- Texts of the choices
---------------------------------------------------------------------------------------------------------------------
function FM.DurationText(minutes)
	if minutes < 60 then return L["EVTF_MIN"]:format(minutes) end
	if minutes % 60 == 0 then return L["EVTF_H"]:format(minutes / 60) end
	return L["EVTF_HMIN"]:format(floor(minutes / 60), minutes % 60)
end
function FM.ClosingText(hours) return hours == 0 and L["EVTF_AT_START"] or L["EVTF_BEFORE"]:format(hours) end

-- `current`: a value of an event that was made elsewhere and is not one of the usual choices: it is offered too, so the field never shows nothing.
local function with(list, current, text)
	local out, found = {}, false
	for _, v in ipairs(list) do
		if v == current then found = true end
	end
	if current ~= nil and not found then
		list = { unpack(list) }
		list[#list + 1] = current
		table.sort(list)
	end
	for i, v in ipairs(list) do out[i] = { id = v, text = text(v) } end
	return out
end
function FM.DurationChoices(current) return with(FM.DURATIONS, current, FM.DurationText) end
function FM.ClosingChoices(current) return with(FM.CLOSINGS, current, FM.ClosingText) end
function FM.CategoryChoices()
	local out = {}
	for i, c in ipairs(FM.CATEGORIES) do out[i] = { id = c, text = L[FM.CATEGORY_TEXT[c]] } end
	return out
end
function FM.PlacesChoices()
	local out = { { id = 0, text = L["EVTF_NO_LIMIT"] } }
	for n = 2, 40 do out[#out + 1] = { id = n, text = tostring(n) } end
	return out
end
function FM.KindChoices()
	local out = {}
	for _, kind in ipairs(FM.Kinds()) do out[#out + 1] = { id = kind, text = L[kind == "o" and "EVT_OFFICIAL" or "EVT_RUN"] } end
	return out
end

-- The instances of a category that has them (raid, dungeon), then "another place": { { id = mapID | "text", text } }; nil for the others.
FM.TEXT = "text"
function FM.InstanceChoices(category, current)
	if category ~= "raid" and category ~= "dungeon" then return nil end
	local out, found = {}, false
	for _, row in ipairs(ns.GroupActivities:List(category)) do
		out[#out + 1] = { id = row.mapID, text = (ns.GroupActivities:Name(row.mapID):gsub("|", "||")) }
		if row.mapID == current then found = true end
	end
	if current and not found then out[#out + 1] = { id = current, text = (ns.GroupActivities:Name(current):gsub("|", "||")) } end   -- an instance of another client's table
	out[#out + 1] = { id = FM.TEXT, text = L["EVTF_PLACE_OTHER"] }
	return out
end

-- The ranks of the guild that a form can name: { { id = index, text } }, from the Guild Master down.
function FM.RankChoices(first)
	local out = {}
	for _, rank in ipairs(ns.Compat.Guild.Ranks()) do
		if rank.index >= (first or 0) and rank.index <= 9 then out[#out + 1] = { id = rank.index, text = (tostring(rank.name):gsub("|", "||")) } end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The draft
---------------------------------------------------------------------------------------------------------------------
-- "2026-12-24", "20:30" of a start (the realm's clock read as UTC).
local function dayOf(stamp) return ns.Dates.IsoStamp(stamp):sub(1, 10) end
local function timeOf(stamp) return ns.Dates.IsoStamp(stamp):sub(12, 16) end

-- The places and the roles of the guild's target composition (SPEC-30 §3.1: an official raid begins with it), or nil.
local function target()
	local t = ns.Composition and ns.Composition:Target()
	if not t then return nil end
	return t.size, { t = t.tank, h = t.healer, m = t.melee, r = t.ranged }
end

-- Places and level of the instance chosen, and the target composition of an official raid: only while the player has not written their own.
function FM.FromInstance(d)
	local row = d.inst and ns.GroupActivities:Get(d.inst)
	local mine = d.mine
	if row then
		if not mine.places then d.places = row.size >= 2 and row.size <= 40 and row.size or nil end
		if not mine.level then d.level = row.min and row.min > 1 and tostring(row.min) or "" end
	end
	if d.kind == "o" and d.category == "raid" then
		local size, roles = target()
		if size and not mine.roles then
			if not mine.places then d.places = size end
			d.roles = {}
			for role, n in pairs(roles) do if n > 0 then d.roles[role] = tostring(n) end end
		end
	end
end

function FM.SetCategory(d, category)
	if d.category == category and (d.inst ~= nil or d.mode ~= "new") then return end
	d.category = category
	local list = FM.InstanceChoices(category)
	if list then
		d.inst, d.useText = list[1] and list[1].id ~= FM.TEXT and list[1].id or nil, false
		if d.inst == nil then d.useText = true end
		d.where = ""
	else
		d.inst, d.useText = nil, false
		d.where = ""
	end
	FM.FromInstance(d)
end

-- A choice of the menu Where: an instance, or "another place" (the text).
function FM.SetPlace(d, id)
	if id == FM.TEXT then d.inst, d.useText = nil, true
	else d.inst, d.useText, d.where = tonumber(id), false, "" end
	FM.FromInstance(d)
end

function FM.SetKind(d, kind)
	if d.kind == kind or d.discord then return end   -- what came from Raid-Helper is an official event only (SPEC-30 §10.2)
	d.kind = kind
	FM.FromInstance(d)
end

function FM.SetPlaces(d, n) d.places, d.mine.places = n and n > 0 and n or nil, true end
function FM.SetLevel(d, text) d.level, d.mine.level = text, true end
function FM.SetRole(d, role, text)
	d.roles[role] = text ~= "" and text or nil
	d.mine.roles = true
end

-- The handbook pages of the guild that an event can name: { { slug, title } } in the handbook's order.
function FM.PageChoices()
	local out = {}
	for _, rec in ipairs(ns.Handbook:Pages()) do
		local slug = ns.Handbook.SlugOf(rec.id)
		if slug then out[#out + 1] = { slug = slug, title = (tostring(rec.title):gsub("|", "||")) } end
	end
	return out
end
function FM.TogglePage(d, slug)
	for i, one in ipairs(d.pages) do
		if one == slug then table.remove(d.pages, i) return true end
	end
	if #d.pages >= FM.PAGES_MAX then return false end
	d.pages[#d.pages + 1] = slug
	return true
end

function FM.New(kind)
	local d = { mode = "new", kind = kind, title = "", category = "raid", where = "", day = dayOf(realm() + DAY), time = "20:30", length = 180, closing = 0,
		places = nil, roles = {}, level = "", rank = nil, full = false, text = "", pages = {}, mine = {}, touched = false, tried = false }
	FM.SetCategory(d, "raid")
	return d
end

-- M32.11 (SPEC-30 §10.2): the draft of an official event from the paste of a Raid-Helper export: its title and its time, the places and the roles that the
-- guild's target gives (as for any official raid), and what was said on Discord (`d.discord` = { text, n, left }), which goes into the line-up with the event.
-- The officer says where, and may change anything; nothing is written before Publish. Returns the draft, or nil and a reason.
function FM.FromRaidHelper(preview)
	local ER = ns.EventsRaidHelper
	if not (ER and ER.Can()) then return nil, "authority" end
	local d = FM.New("o")
	d.title, d.touched = ER.Title(preview.title), true
	d.day, d.time = dayOf(preview.start), timeOf(preview.start)
	local text, n, left = ER.Discord(preview)
	if text then d.discord = { text = text, n = n, left = left } end
	return d
end

-- The draft of an event that is changed ("edit": nothing else changes) or made again ("duplicate": the same one a week later; the sign-ups stay).
function FM.FromEvent(key, mode)
	local e = GE() and GE():Event(key)
	if not e then return nil, "missing" end
	local x = GE().Key(e.id)
	local d = FM.New(x.kind)
	d.mode, d.key, d.seen, d.kind = mode == "duplicate" and "duplicate" or "edit", key, e.rev, x.kind
	FM.Fill(d, e)
	local start = e.s + (d.mode == "duplicate" and 7 * DAY or 0)
	d.day, d.time = dayOf(start), timeOf(start)
	d.evening = x.rep and d.mode == "edit" or nil   -- an evening of a repeat: the change is for this evening only (EVT-22)
	return d
end

-- The fields of a form (an event, a template, a repeat) into the draft: everything but the day and the start.
function FM.Fill(d, f)
	d.title, d.category, d.inst, d.where, d.useText = f.n, f.c, f.i, f.w or "", f.w ~= nil and FM.InstanceChoices(f.c) ~= nil
	d.length, d.closing, d.places = f.l, f.x or 0, f.m
	d.roles, d.level, d.rank, d.full = {}, f.v and tostring(f.v) or "", f.k, f.f == true
	for role, n in pairs(f.r or {}) do d.roles[role] = tostring(n) end
	d.text, d.pages = f.d or "", { unpack(f.o or {}) }
	d.mine = { places = true, level = true, roles = true }
end

---------------------------------------------------------------------------------------------------------------------
-- Templates and repeats (M32.10; SPEC-30 §3.4): the same form, in the modes "template" (no day, the start may be empty) and "repeat" (the
-- first day gives the weekday; how often, how many days ahead it shows, the last day). Only who may make official events (GE.CanOfficial).
---------------------------------------------------------------------------------------------------------------------
FM.EVERY = { 1, 2 }
FM.WEEKS = 8              -- the last day a new repeat proposes: so many weeks after the first
local WEEKDAYS = { [0] = "AVAIL_DAY_SUN", "AVAIL_DAY_MON", "AVAIL_DAY_TUE", "AVAIL_DAY_WED", "AVAIL_DAY_THU", "AVAIL_DAY_FRI", "AVAIL_DAY_SAT" }

function FM.IsPlan(d) return d ~= nil and (d.mode == "template" or d.mode == "repeat") end
function FM.CanPlan() return GE() ~= nil and GE().CanOfficial() == true end
local function hhmm(h) return ("%02d:%02d"):format(floor(h / 60), h % 60) end
FM.HHMM = hhmm
function FM.WeekdayText(day) return L[WEEKDAYS[GE().Weekday(day)]] end
-- "Every Thursday, 20:30" or "Every 2 weeks, Thursday, 20:30".
function FM.RepeatText(b, h, e)
	local day = FM.WeekdayText(b)
	if e == 2 then return L["RPT_EVERY_2"]:format(day, hhmm(h)) end
	return L["RPT_EVERY_1"]:format(day, hhmm(h))
end
function FM.EveryChoices() return { { id = 1, text = L["RPT_WEEKLY"] }, { id = 2, text = L["RPT_FORTNIGHTLY"] } } end
function FM.AheadChoices(current)
	return with(GE().AHEADS, current, function(n) return L["RPT_AHEAD_N"]:format(n) end)
end

-- "20:30" -> 1230, or nil.
function FM.Minutes(text)
	local h, mi = trim(text):match("^(%d%d?):(%d%d)$")
	h, mi = tonumber(h), tonumber(mi)
	if not h or h > 23 or mi > 59 then return nil end
	return h * 60 + mi
end
local function dayNumber(text) local s = FM.ParseStart(text, "00:00") return s and floor(s / DAY) or nil end

-- A new template; `key`: from the card of that event.
function FM.NewTemplate(key)
	local d = FM.New("o")
	d.mode, d.time = "template", ""
	local e = key and GE():Event(key)
	if e then FM.Fill(d, e) d.time = timeOf(e.s) end
	return d
end
function FM.FromTemplate(id)
	local t = GE():Template(id)
	if not t then return nil, "missing" end
	local d = FM.New("o")
	d.mode, d.id, d.seen = "template", id, t.rev
	FM.Fill(d, t)
	d.time = t.h and hhmm(t.h) or ""
	return d
end
function FM.NewRepeat()
	local d = FM.New("o")
	d.mode, d.every, d.ahead = "repeat", 1, 14
	local b = dayNumber(d.day)
	d.last = b and dayOf((b + 7 * FM.WEEKS) * DAY) or ""
	return d
end
function FM.FromRepeat(id)
	local r = GE():Repeat(id)
	if not r then return nil, "missing" end
	local d = FM.New("o")
	d.mode, d.id, d.seen = "repeat", id, r.rev
	FM.Fill(d, r)
	d.day, d.time, d.every, d.ahead, d.last = dayOf(r.b * DAY), hhmm(r.h), r.e, r.a, dayOf(r.u * DAY)
	d.begun = GE().Begun(r) or nil   -- the first day and how often stay
	return d
end

-- The templates as the menu of a new event offers them: { { id, text } }, empty without one.
function FM.TemplateChoices()
	local out = {}
	if not FM.CanPlan() then return out end
	out[1] = { id = "", text = L["RPTF_NO_TEMPLATE"] }
	for _, t in ipairs(GE():Templates()) do out[#out + 1] = { id = t.id, text = (tostring(t.n):gsub("|", "||")) } end
	if #out == 1 then return {} end
	return out
end
-- A template chosen in a new event: everything but the day; its start if it has one.
function FM.ApplyTemplate(d, id)
	local t = id ~= "" and GE():Template(id)
	if not t then d.template = nil return false end
	FM.Fill(d, t)
	if t.h then d.time = hhmm(t.h) end
	d.template = id
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- From the draft to a record
---------------------------------------------------------------------------------------------------------------------
-- A start from the day "YYYY-MM-DD" and the time "HH:MM", or nil.
function FM.ParseStart(day, time)
	local y, m, dd = trim(day):match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
	local h, mi = trim(time):match("^(%d%d?):(%d%d)$")
	if not (y and h) then return nil end
	y, m, dd, h, mi = tonumber(y), tonumber(m), tonumber(dd), tonumber(h), tonumber(mi)
	if m < 1 or m > 12 or dd < 1 or dd > 31 or h > 23 or mi > 59 then return nil end
	local s = ns.Calendar.Stamp(y, m, dd, h, mi)
	if not s or ns.Dates.IsoStamp(s) ~= ("%04d-%02d-%02d %02d:%02d"):format(y, m, dd, h, mi) then return nil end   -- 31 February
	return s
end

-- A whole number typed, nil when nothing was typed, false when it is not a number.
local function number(text)
	text = trim(text)
	if text == "" then return nil end
	local n = text:find("^%d+$") and #text <= 6 and tonumber(text)
	return n or false
end

-- The form of a record, the numbers read; or nil and the first field that is wrong. What a number may be is the data module's to say.
function FM.Parse(d)
	local f = { n = trim(d.title), c = d.category, l = d.length, x = d.closing and d.closing > 0 and d.closing or nil, f = d.full and true or nil }
	if d.inst then f.i = d.inst else f.w = trim(d.where) end
	if d.mode == "template" then
		if trim(d.time) ~= "" then
			f.h = FM.Minutes(d.time)
			if not f.h then return nil, "start" end
		end
	elseif d.mode == "repeat" then
		f.b, f.h = dayNumber(d.day), FM.Minutes(d.time)
		if not (f.b and f.h) then return nil, "start" end
		f.u = dayNumber(d.last)
		if not f.u then return nil, "last" end
		f.e, f.a = d.every, d.ahead
	else
		f.s = FM.ParseStart(d.day, d.time)
		if not f.s then return nil, "start" end
	end
	local places = d.places
	f.m = places and places > 0 and places or nil
	local level = number(d.level)
	if level == false then return nil, "level" end
	f.v = level
	f.k = d.rank
	local roles, any = {}, false
	for _, role in ipairs(FM.ROLE_ORDER) do
		local n = number(d.roles[role] or "")
		if n == false then return nil, "roles" end
		if n and n > 0 then roles[role], any = n, true end
	end
	f.r = any and roles or nil
	if trim(d.text) ~= "" then f.d = trim(d.text) end
	if #d.pages > 0 then f.o = { unpack(d.pages) } end
	local wrong = GE().WrongField(f)
	if wrong then return nil, wrong end
	return f
end

-- The words of a reason, next to its field. A reason of the data module that no field owns is general.
local FIELD_OF = { start = "start", moved = "start", first = "start", begun = "start", last = "last", every = "every", ahead = "every", title = "title", category = "category", where = "where", duration = "duration", closing = "closing",
	places = "places", roles = "roles", level = "level", fromrank = "fromrank", description = "description", pages = "pages" }
function FM.FieldOf(why) return FIELD_OF[why] end

local TEXTS = { title = "EVTF_ERR_TITLE", category = "EVTF_ERR_CATEGORY", where = "EVTF_ERR_WHERE", duration = "EVTF_ERR_DURATION", closing = "EVTF_ERR_CLOSING",
	places = "EVTF_ERR_PLACES", roles = "EVTF_ERR_ROLES", level = "EVTF_ERR_LEVEL", fromrank = "EVTF_ERR_RANK", description = "EVTF_ERR_DESCRIPTION",
	pages = "EVTF_ERR_PAGES", moved = "EVTF_ERR_MOVED", signed = "EVTF_ERR_SIGNED", changed = "EVTF_ERR_CHANGED", authority = "EVTF_ERR_AUTHORITY",
	over = "EVT_IS_OVER", cancelled = "EVT_IS_CANCELLED", missing = "EVT_GONE", roster = "EVT_LOADING", note = "EVTF_ERR_REASON",
	begun = "RPTF_ERR_BEGUN", ended = "RPTF_ERR_ENDED", ["repeat"] = "RPTF_ERR_REPEAT", every = "RPTF_ERR_EVERY", ahead = "RPTF_ERR_EVERY" }

function FM.Text(why, d)
	if why == "start" and d and d.mode == "template" then return L["RPTF_ERR_TIME"] end
	if why == "start" and d and d.mode == "repeat" then return L["EVTF_ERR_START_EDIT"] end
	if why == "first" then return L["RPTF_ERR_FIRST"]:format(GE().AHEAD) end
	if why == "last" then return L["RPTF_ERR_LAST"]:format(GE().REPEAT_DAYS / 7) end
	if why == "templates" then return L["RPTF_ERR_TEMPLATES"]:format(GE().TEMPLATES_MAX) end
	if why == "start" then
		if d and d.mode == "edit" then return L["EVTF_ERR_START_EDIT"] end
		local s = d and FM.ParseStart(d.day, d.time)
		if s and s < realm() + GE().SOONEST then return L["EVTF_ERR_SOON"], "soon" end
		return L["EVTF_ERR_START"]:format(GE().SOONEST / 60, GE().AHEAD)
	end
	if why == "full" then
		if d and d.kind == "o" then return L["EVTF_ERR_FULL_O"]:format(GE().OFFICIAL_MAX) end
		return L["EVTF_ERR_FULL_M"]:format(GE().RUNS_MAX)
	end
	if why == "moved" then return L["EVTF_ERR_MOVED"]:format(GE().MOVE) end
	return L[TEXTS[why] or "EVT_ERR_OTHER"]
end

-- The first field that is wrong and what to say about it, or nil.
function FM.Problem(d)
	local _, field = FM.Parse(d)
	if field then return field, (FM.Text(field, d)) end
	return nil
end

-- Publishes (a new event, a copy) or saves (a change). Returns { rec, key } when it is written; else { why, field (the one it belongs to, or nil),
-- text (its words), soon (the start is too near: the group finder is the answer) }.
function FM.Submit(d)
	local f, field = FM.Parse(d)
	if not f then
		local text, soon = FM.Text(field, d)
		return { why = field, field = field, text = text, soon = soon }
	end
	local rec, why
	if FM.IsPlan(d) then
		local now = d.id and (d.mode == "template" and GE():Template(d.id) or d.mode == "repeat" and GE():Repeat(d.id))
		if now and now.rev ~= d.seen then
			d.seen = now.rev
			return { why = "changed", text = FM.Text("changed", d) }
		end
		if d.mode == "template" then rec, why = GE():SaveTemplate(d.id, f) else rec, why = GE():SaveRepeat(d.id, f) end
		if rec then return { rec = rec, id = rec.id } end
		local text = FM.Text(why, d)
		return { why = why, field = FM.FieldOf(why), text = text }
	end
	if d.mode == "edit" then
		local e = GE():Event(d.key)
		if e and e.rev ~= d.seen then   -- somebody else changed it while this was written: look again, then save
			d.seen = e.rev
			return { why = "changed", text = FM.Text("changed", d) }
		end
		rec, why = GE():Change(d.key, f)
	else
		rec, why = GE():Create(d.kind, f)
	end
	if rec then
		local out = { rec = rec, key = rec.id:sub(3) }
		if d.discord and d.mode == "new" then   -- what was said on Discord goes with the event, in the line-up record of this officer
			local line, wrong = ns.EventsRaidHelper.Attach(out.key, d.discord.text)
			out.discord, out.discordWhy = line ~= nil, wrong
		end
		return out
	end
	local text, soon = FM.Text(why, d)
	return { why = why, field = FM.FieldOf(why), text = text, soon = soon }
end

-- What the members will see, in lines: { title, when, places and level }.
function FM.Preview(d)
	local s = FM.ParseStart(d.day, d.time)
	local lines = { trim(d.title) ~= "" and trim(d.title) or L["EVTF_UNTITLED"] }
	local when = s and ns.Dates.Stamp(s) or "?"
	if d.mode == "template" then when = FM.Minutes(d.time) and trim(d.time) or "-"
	elseif d.mode == "repeat" then
		local b, h = dayNumber(d.day), FM.Minutes(d.time)
		when = b and h and FM.RepeatText(b, h, d.every) or "?"
	end
	lines[2] = when .. ns.ScheduleView.SEP .. FM.DurationText(d.length)
	local bits = { d.places and L["EVT_PLACES"]:format(d.places) or L["EVTF_NO_LIMIT"] }
	local level = number(d.level)
	if level then bits[#bits + 1] = L["EVT_FROM_LEVEL"]:format(level) end
	lines[3] = table.concat(bits, ns.ScheduleView.SEP)
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- The card: what can be done with the event (EVT-17, EVT-18, EVT-19)
---------------------------------------------------------------------------------------------------------------------
-- { { id, label, tip, enabled, why } } in the order of the icons. Hidden: an action that this player never has. `m`: ScheduleCard.Model.
function FM.Actions(m)
	local out = {}
	if not m then return out end
	local function add(id, label, tip, enabled, why)
		if enabled == nil then enabled = true end
		out[#out + 1] = { id = id, label = L[label], tip = tip and L[tip], enabled = enabled == true, why = why and L[why] }
	end
	local e, run, evening = m.e, m.x.kind == "m", m.x.rep
	if m.canEdit then
		if m.ends then add("edit", "EVT_EDIT", evening and "EVT_EDIT_ONE_TIP" or "EVT_EDIT_TIP") end
		add("duplicate", "EVT_DUPLICATE", "EVT_DUPLICATE_TIP", FM.CanCreate(), "EVT_NO_CREATE")
		if not run and FM.CanPlan() then add("template", "EVT_AS_TEMPLATE", "EVT_AS_TEMPLATE_TIP", #GE():Templates() < GE().TEMPLATES_MAX, "RPTF_NO_TEMPLATE_ROOM") end
		if m.ends then
			if e.st == "c" then add("open", "EVT_REOPEN", "EVT_REOPEN_TIP")
			else add("close", "EVT_CLOSE_SIGNUPS", "EVT_CLOSE_TIP", m.state == "open" or m.state == "full", "EVT_NO_CLOSE") end
			if run then add("group", "EVT_MAKE_GROUP", "EVT_GROUP_TIP", ns.GroupsView ~= nil and ns.Groups ~= nil and ns.Groups.Enabled() == true, "EVT_NO_GROUP") end
			add("cancel", "EVT_CANCEL_EVENT", evening and "EVT_CANCEL_ONE_TIP" or "EVT_CANCEL_TIP")
		end
		local signed = next(GE():SignUps(m.key)) ~= nil
		if not evening then   -- an evening of a repeat is cancelled, never deleted: the repeat would bring it back
			add("delete", "EVT_DELETE", "EVT_DELETE_TIP", not signed and not m.asOfficer, m.asOfficer and "EVT_NO_DELETE_OFFICER" or "EVT_NO_DELETE")
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Do
---------------------------------------------------------------------------------------------------------------------
-- The arguments of the group finder's form for a member run (SPEC-30 §9.8): the activity, the level; the size is the instance's own. Nothing is published.
function FM.Group(e)
	local act = e.i or e.w or ""
	local levels = nil
	if e.v then levels = { min = e.v, max = math.max(e.v, ns.Compat.Player.MaxLevel() or e.v) } end
	return e.c, act, levels
end

function FM.MakeGroup(key)
	local e = GE():Event(key)
	if not (e and ns.GroupsView) then return false, "missing" end
	if not ns.GroupsView:Compose(FM.Group(e)) then return false, "off" end
	return true
end

-- The ranks as the dialog shows them: { official = { [index] = true }, stale = { names }, from = index | nil }.
function FM.Ranks()
	local c = GE().Config()
	local out = { official = {}, stale = {}, from = nil }
	for _, r in ipairs(c and c.ranks or {}) do
		if ns.Handbook:RankStillValid(r) then out.official[r.i] = true else out.stale[#out.stale + 1] = r.n end
	end
	if c and c.from then
		if ns.Handbook:RankStillValid(c.from) then out.from = c.from.i else out.stale[#out.stale + 1] = c.from.n end
	end
	return out
end

local RANK_TEXT = { authority = "EVTF_ERR_AUTHORITY", rank = "EVTF_ERR_RANK_GONE" }
function FM.SaveRanks(set, from)
	local list = {}
	for i = 1, 9 do if set[i] then list[#list + 1] = i end end
	local rec, why = GE():SetRanks(list, from)
	if rec then return true end
	return false, L[RANK_TEXT[why] or "EVT_ERR_OTHER"]
end

if ns.addon then ns.addon.ScheduleFormModel = FM end
