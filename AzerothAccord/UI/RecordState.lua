-- RecordState: the words for what the new sync engine knows of a record (M30.4, SPEC-29 §8.5, ENG-F13; Engine/States.lua). Lua 5.1.
-- The engine is off in every published version: then every function here says nothing, and no page shows anything of it.
--
--   States.Of(set, id)      { kind, others, icon, token, text, tip } of a record, or nil: there is nothing to say
--   States.Mark(set, id)    " · Two versions" for the line under a title, or ""
--   States.Page(sets)       { text, lines (of the tooltip), conflicts } for a page that shows these sets, or nil
--   States.Title(set, rec)  a short name of a record, for a list
--   States.Lines(set, rec)  a version in words, line by line: { { label or nil, text } }
--   States.PageOf(set)      the key of the page where the set is seen and changed, and its name
-- The line at the foot of a page is at the end of this file; the officers' page is UI/Review.lua.
local ADDON_NAME, ns = ...
ns = ns or {}
local States = {}
ns.RecordState, ns.modules = States, ns.modules or {}
ns.modules.RecordState = States

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, concat = type, ipairs, pairs, tostring, table.concat

-- kind -> the icon (docs/specs/ui-icons.md) and the colour; in the order in which a page says them
States.ORDER = { "conflict", "missing", "officer", "here" }
States.ICONS = { conflict = "difference", missing = "hourglass_top", officer = "shield_person", here = "database" }
States.TOKENS = { conflict = "warn", missing = "warn", officer = "text-2", here = "text-2" }
States.STRIP = 24            -- the height of the line at the foot of a page
States.CUT = 160             -- characters of a value that only a program reads

-- The sets of the pages that Shell.PAGE_SETS does not name: they need nothing more from the guild.
States.SETS = {
	news = { "news" }, motd = { "motd" }, roster = { "onotes", "accounts", "contacts" }, orders = { "orders" }, goals = { "goals" },
	["officers:inactive"] = { "absence", "ocfg" }, ["officers:timeline"] = { "timeline" }, ["officers:attendance"] = { "eventlog" }, ["officers:warnings"] = { "eventlog", "events" }, ["officers:trials"] = { "trials" },
	["officers:applications"] = { "gapp", "gblock" }, ["officers:security"] = { "secwatch", "seclabel" }, ["officers:accounts"] = { "accounts", "contacts" }, ["officers:profile"] = { "gprofile", "glogo", "gcat" },
	["settings:community"] = { "community" }, events = { "raidev", "season", "guildcfg" }, schedule = { "events", "guildcfg" },
}
-- Where a set is changed, when that is not the first page that shows it.
local HOME = { handbook = "handbook", news = "news", motd = "motd", goals = "goals", polls = "polls", raidev = "events", events = "schedule", season = "season", builds = "talents", buildkit = "gear",
	gprofile = "officers:profile", glogo = "officers:profile", gcat = "officers:profile", community = "settings:community", bingo = "bingo", santa = "santa",
	addonpins = "addons", seclabel = "officers:security", eventlog = "officers:attendance", gblock = "officers:applications", onotes = "roster", absence = "officers:inactive",
	ocfg = "officers:inactive", trials = "officers:trials", legacy = "legacy", guildcfg = "settings" }

local function facade()
	if not (ns.Store and ns.Store:OnEngine()) then return nil end
	local live = ns.Engine and ns.Engine.Live
	local f = live and live.Facade()
	return f and f.Says and f or nil
end
States.Facade = facade

-- A set whose feature is off here has no page: nothing is said of it, whatever the others wrote (`events` until Features.schedule).
function States.Shown(set) return ns.Store.IsActive(set) end

local function words(kind) return L["STATE_" .. kind:upper()] end

function States.Of(set, id)
	local f = facade()
	local s = f and States.Shown(set) and f:Says(set, id)
	if not s then return nil end
	local tip = { { text = words(s.kind) }, { text = L["STATE_" .. s.kind:upper() .. "_TIP"], token = "text-2" } }
	if s.kind == "conflict" and ns.Role and ns.Role:IsOfficer() then tip[3] = { text = L["STATE_CONFLICT_OFFICER"], token = "text-2" } end
	return { kind = s.kind, others = s.others, icon = States.ICONS[s.kind], token = States.TOKENS[s.kind], text = words(s.kind), tip = tip }
end

function States.Mark(set, id)
	local s = States.Of(set, id)
	return s and " · " .. s.text or ""
end

-- The records of a page that have something to say, the most serious first.
function States.Page(sets)
	local f = facade()
	if not (f and sets) then return nil end
	local shown = {}
	for _, set in ipairs(sets) do if States.Shown(set) then shown[#shown + 1] = set end end
	local n = f:Counts(shown)
	local parts, lines = {}, {}
	for _, kind in ipairs(States.ORDER) do
		if n[kind] then
			parts[#parts + 1] = L["STATE_COUNT"]:format(words(kind), n[kind])
			lines[#lines + 1] = { text = L["STATE_COUNT"]:format(words(kind), n[kind]) }
			lines[#lines + 1] = { text = L["STATE_" .. kind:upper() .. "_TIP"], token = "text-2" }
		end
	end
	if #parts == 0 then return nil end
	local first
	for _, kind in ipairs(States.ORDER) do if n[kind] and not first then first = kind end end
	return { text = concat(parts, " · "), lines = lines, conflicts = n.conflict or 0, icon = States.ICONS[first], token = States.TOKENS[first] }
end

---------------------------------------------------------------------------------------------------------------------
-- A record in words
---------------------------------------------------------------------------------------------------------------------
local function escape(text) return (tostring(text):gsub("[%z\1-\9\11-\31\127]", " "):gsub("|", "||")) end
local TITLE = { "title", "name", "q", "who", "systemName" }
local TEXT = { body = true, text = true }
local LABEL = { title = "REVF_TITLE", name = "REVF_TITLE", q = "REVF_TITLE", who = "REVF_WHO", note = "REVF_NOTE", why = "REVF_NOTE", r = "REVF_NOTE", o = "REVF_CHOICES",
	["until"] = "REVF_UNTIL", ends = "REVF_UNTIL", closes = "REVF_UNTIL", gift = "REVF_UNTIL", start = "REVF_FROM", from = "REVF_FROM", join = "REVF_FROM",
	on = "REVF_ON", off = "REVF_OFF", pin = "REVF_PIN", state = "REVF_STATE", size = "REVF_SIZE", ranks = "REVF_RANKS", raid = "REVF_RAID", bench = "REVF_BENCH",
	char = "REVF_WHO", tiers = "REVF_DAYS", c = "REVF_CODE", code = "REVF_CODE", target = "REVF_TARGET", item = "REVF_ITEM" }
local SKIP = { id = true, author = true, rev = true, time = true, created = true, edited = true, v = true, restricted = true }
local GUID = "^Player%-%d+%-%x+$"

local value
local function list(t)
	local out, n = {}, 0
	for _, v in ipairs(t) do
		n = n + 1
		if n <= 40 then out[n] = type(v) == "table" and (v.title or v.n or v.name or v.folder) and escape(v.title or v.n or v.name or v.folder) or value(nil, v) end
	end
	if n == 0 then
		local keys = {}
		for k in pairs(t) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		for i, k in ipairs(keys) do if i <= 40 then out[i] = escape(k) .. " " .. value(k, t[k] == nil and t[tonumber(k)] or t[k]) end end
	end
	return concat(out, ", ")
end
function value(key, v)
	if type(v) == "boolean" then return L[v and "REVF_YES" or "REVF_NO"] end
	if type(v) == "table" then return type(v.n) == "string" and escape(v.n) or list(v) end   -- { i, n }: a rank
	if type(v) == "number" then
		if v >= 19000101 and v <= 99991231 and v % 1 == 0 and v % 100 >= 1 and v % 100 <= 31 and ns.Absence then return ns.Absence.DayText(v) end
		if v > 1000000000 then return ns.Dates.Time(v) end
		return tostring(v)
	end
	local text = tostring(v)
	if text:find(GUID) then return ns.Provenance.AuthorName(text) end
	if #text > States.CUT and (key == "c" or key == "code" or not text:find("%s")) then return L["REVF_CHARS"]:format(#text) end
	return escape(text)
end

---------------------------------------------------------------------------------------------------------------------
-- The guild events (Data/GuildEvents.lua): their fields are single letters, and a line-up is one text that only a program reads
---------------------------------------------------------------------------------------------------------------------
local CATEGORY = { raid = "GRP_KIND_RAID", dungeon = "GRP_KIND_DUNGEON", pvp = "GRP_KIND_PVP", quest = "GRP_KIND_QUEST", other = "GRP_KIND_OTHER" }
local ROLE = { t = "GRP_ROLE_T", h = "GRP_ROLE_H", m = "SEASON_FIELD_MELEE", r = "SEASON_FIELD_RANGED" }
local ROLES = { "t", "h", "m", "r" }
local ANSWER = { c = "RALLY_COMING", l = "RH_STATE_LATE", t = "RH_STATE_TENTATIVE", r = "REVF_RESERVE", n = "RALLY_NOT_COMING" }

local function roles(t)
	local out = {}
	for _, role in ipairs(ROLES) do if t[role] then out[#out + 1] = L[ROLE[role]] .. " " .. tostring(t[role]) end end
	return concat(out, ", ")
end
local function pages(slugs)
	local out = {}
	for i, slug in ipairs(slugs) do
		local page = ns.Store:Get("handbook", "P:" .. tostring(slug))
		out[i] = escape(page and page.title or slug)
	end
	return concat(out, ", ")
end
local function rank(i)
	local named = ns.Handbook.NamedRanks({ i })
	return escape(named and named[1] and named[1].n or i)
end
-- field, label, how its value reads: in the order of the form
local EVENT = {
	{ "n", "REVF_TITLE", escape }, { "st", "REVF_STATE", function(v) return L[v == "x" and "TRI_ST_CANCELLED" or "REVF_CLOSED"] end }, { "y", "BANKREQ_REASON", escape },
	{ "s", "RALLY_COL_WHEN", function(v) return ns.Dates.Stamp(v) end }, { "l", "REVF_LASTS", function(v) return L["TMR_MINUTES"]:format(v) end },
	{ "c", "RV_CATEGORY", function(v) return CATEGORY[v] and L[CATEGORY[v]] or escape(v) end },
	{ "i", "RALLY_COL_WHERE", function(v) return escape(ns.Compat.MapZoneText(v) or v) end }, { "w", "RALLY_COL_WHERE", escape },
	{ "m", "GRPF_COL_SLOTS", tostring }, { "r", "APPDESK_COL_ROLES", roles }, { "f", "REVF_FULL", function() return L["REVF_YES"] end },
	{ "x", "REVF_CLOSE", function(v) return L["REVF_BEFORE"]:format(v) end }, { "z", "REVF_CLOSE", function(v) return ns.Dates.Time(v) end }, { "v", "GPED_MIN_LEVEL", tostring }, { "k", "REVF_RANKS", rank },
	{ "o", "VIEW_HANDBOOK", pages },
}
local EVENT_KNOWN = { d = true, of = true }   -- `of`: an officer wrote it, and who wrote it is said above the text
for _, f in ipairs(EVENT) do EVENT_KNOWN[f[1]] = true end

local function eventLines(rec)
	local out, rest = {}, {}
	for _, f in ipairs(EVENT) do if rec[f[1]] ~= nil then out[#out + 1] = { label = L[f[2]], text = f[3](rec[f[1]]) } end end
	for k, v in pairs(rec) do if not SKIP[k] and not EVENT_KNOWN[k] then rest[#rest + 1] = { key = tostring(k), label = L["REVF_OTHER"], text = value(k, v) } end end
	table.sort(rest, function(a, b) return a.key < b.key end)
	for _, l in ipairs(rest) do out[#out + 1] = { label = l.label, text = l.text } end
	for line in (rec.d and rec.d .. "\n" or ""):gmatch("([^\n]*)\n") do out[#out + 1] = { text = escape(line) } end
	return out
end

-- One line for each group, so that the one that differs is the bright one; the names of a group in one order in both versions.
local function lineupLines(rec)
	local GE, out, groups, answers = ns.GuildEvents, {}, {}, {}
	for _, p in ipairs(GE.Places(rec.p, true) or {}) do
		groups[p.group] = groups[p.group] or {}
		groups[p.group][#groups[p.group] + 1] = ns.Provenance.AuthorName(p.char) .. " (" .. L[ROLE[p.role]] .. ")"
	end
	for _, p in ipairs(GE.Discord(rec.h) or {}) do answers[#answers + 1] = ns.Provenance.AuthorName(p.char) .. " (" .. L[ANSWER[p.answer]] .. ", " .. L[ROLE[p.role]] .. ")" end
	for _, i in ipairs({ 1, 2, 3, 4, 5, 6, 7, 8, 0, 9 }) do
		if groups[i] then
			table.sort(groups[i])
			out[#out + 1] = { label = i == 0 and L["REVF_RESERVE"] or i == 9 and L["REVF_NOTTAKEN"] or L["REVF_GROUP"]:format(i), text = concat(groups[i], ", ") }
		end
	end
	table.sort(answers)
	if #answers > 0 then out[#out + 1] = { label = "Discord", text = concat(answers, ", ") } end
	return out
end

-- An attendance (Data/GuildEventLog.lua): one line for each state, the names in one order in both versions.
local function attendanceLines(rec)
	local out, by = { { label = L["REVF_TITLE"], text = escape(rec.n) }, { label = L["RALLY_COL_WHEN"], text = ns.Dates.Stamp(rec.s) } }, {}
	for _, one in ipairs(ns.GuildEventLog.Places(rec.p) or {}) do
		by[one.state] = by[one.state] or {}
		by[one.state][#by[one.state] + 1] = ns.Provenance.AuthorName(one.char)
	end
	for _, s in ipairs(ns.AttendanceModel.STATES) do
		if by[s.id] then
			table.sort(by[s.id])
			out[#out + 1] = { label = L[s.word], text = concat(by[s.id], ", ") }
		end
	end
	return out
end
local function isAttendance(set, id) return set == "eventlog" and ns.GuildEventLog ~= nil and ns.GuildEventLog.EventOf(id) ~= nil end

-- A warning (Data/GuildWarnings.lua, M32.9) and its mark: the player and the words, never the letters of the record. Officers only read *To review*.
local function isWarning(set, id) return type(id) == "string" and (set == "eventlog" and id:sub(1, 2) == "W:" or set == "events" and id:sub(1, 2) == "K:") end
local function warningLines(rec)
	local out = { { label = L["WRN_COL_PLAYER"], text = ns.Provenance.AuthorName(rec.c) } }
	if rec.id:sub(1, 2) == "K:" then return out end
	local GW = ns.GuildWarnings
	out[#out + 1] = { label = L["WRN_COL_WHAT"], text = L[GW.WORDS[rec.k] or "REVF_OTHER"] }
	if rec.h then out[#out + 1] = { label = L["WRN_COL_EVENT"], text = escape(rec.h) .. ", " .. ns.Dates.UtcDay(rec.s) } end
	out[#out + 1] = { label = L["WRN_TEXT"], text = escape(rec.n) }
	if rec.b then
		out[#out + 1] = { label = L["WRN_BACK_BY"], text = ns.Provenance.AuthorName(rec.b) .. ", " .. ns.Dates.Time(rec.z) }
		out[#out + 1] = { label = L["WRN_WHY"], text = escape(rec.y) }
	end
	return out
end

local FORMED = { E = true, R = true, T = true }
local function eventKind(set, id) return set == "events" and ns.GuildEvents and ns.GuildEvents.Key(id) or nil end

-- A short name: the event's title; of a line-up, whose record has none, the title of its event.
local function eventName(x, rec)
	if FORMED[x.rec] then return rec and type(rec.n) == "string" and escape(rec.n) or nil end
	local event = x.key and ns.GuildEvents:Event(x.key)
	local name = event and escape(event.n) or ns.Provenance.AuthorName(x.char or x.creator)
	return x.rec == "L" and L["EXPORT_COL_LINEUP"] .. " · " .. name or name
end

function States.Lines(set, rec)
	if not rec then return {} end
	if rec.del then return { { text = L["REV_DELETED"], gone = true } } end
	if isAttendance(set, rec.id) then return attendanceLines(rec) end
	if isWarning(set, rec.id) then return warningLines(rec) end
	local x = eventKind(set, rec.id)
	if x and FORMED[x.rec] then return eventLines(rec) elseif x and x.rec == "L" then return lineupLines(rec) end
	local out, rest = {}, {}
	local shown = {}
	for _, key in ipairs(TITLE) do
		if type(rec[key]) == "string" and rec[key] ~= "" then out[#out + 1], shown[key] = { label = L[LABEL[key] or "REVF_TITLE"], text = value(key, rec[key]) }, true end
	end
	for k, v in pairs(rec) do
		if not shown[k] and not SKIP[k] and not TEXT[k] and v ~= "" then rest[#rest + 1] = { key = tostring(k), label = LABEL[k] and L[LABEL[k]] or L["REVF_OTHER"], text = value(k, v) } end
	end
	table.sort(rest, function(a, b) if a.label ~= b.label then return a.label < b.label end return a.key < b.key end)
	for _, l in ipairs(rest) do out[#out + 1] = { label = l.label, text = l.text } end
	for key in pairs(TEXT) do
		if type(rec[key]) == "string" then
			for line in (rec[key] .. "\n"):gmatch("([^\n]*)\n") do out[#out + 1] = { text = escape(line) } end
		end
	end
	return out
end

-- Which lines of `lines` the other version does not have: what an officer has to look at.
function States.Differ(lines, others)
	local there, out = {}, {}
	for _, l in ipairs(others) do there[(l.label or "") .. "\0" .. l.text] = true end
	for i, l in ipairs(lines) do out[i] = l.text ~= "" and not there[(l.label or "") .. "\0" .. l.text] end
	return out
end

function States.PageOf(set)
	local key = HOME[set]
	local shell = ns.Shell
	if not (key and shell) then return nil, set end
	local id, page = shell.SplitKey(key)
	local view = shell.views[id]
	local name = view and view.label
	for _, p in ipairs(page and view and type(view.pages) == "function" and view.pages() or {}) do if p.id == page then name = p.label end end
	return key, name or set
end

function States.Title(set, rec, id)
	local _, page = States.PageOf(set)
	local x = eventKind(set, id or rec and rec.id)
	local name = isWarning(set, id or rec and rec.id) and rec and type(rec.c) == "string" and ns.Provenance.AuthorName(rec.c) or nil
	name = name or x and eventName(x, rec) or isAttendance(set, id or rec and rec.id) and rec and escape(rec.n) or nil
	for _, key in ipairs(TITLE) do if not name and rec and type(rec[key]) == "string" and rec[key] ~= "" then name = escape(rec[key]) end end
	local guid = tostring(id or rec and rec.id or ""):match("Player%-%d+%-%x+")
	if not name and rec and type(rec.char) == "string" then guid = rec.char end
	if not name and guid then name = ns.Provenance.AuthorName(guid) end
	return name and L["REV_TITLE"]:format(page, name) or page
end

---------------------------------------------------------------------------------------------------------------------
-- The line at the foot of a page
---------------------------------------------------------------------------------------------------------------------
function States.SetsOf(key)
	local shell = ns.Shell
	if not (shell and key) then return nil end
	local id = shell.SplitKey(key)
	local out, seen = {}, {}
	for _, sets in ipairs({ States.SETS[key] or States.SETS[id] or {}, shell.PAGE_SETS[key] or shell.PAGE_SETS[id] or {} }) do
		for _, set in ipairs(sets) do if not seen[set] then seen[set] = true out[#out + 1] = set end end
	end
	return out
end

local function build(content)
	local b = CreateFrame("Button", nil, content)
	b:SetHeight(States.STRIP)
	b.line = b:CreateTexture(nil, "BORDER")
	Theme.Fill(b.line, "border-subtle")
	b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.line:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
	b.line:SetHeight(Theme.Px(1))
	b.icon = Widgets.Icon(b, States.ICONS.conflict, 16, "warn", "ARTWORK")
	b.icon:SetPoint("LEFT", b, "LEFT", 2, -1)
	b.text = Widgets.Text(b, "Small", "text-2", "LEFT")
	b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", 0, -1)
	b.text:SetWordWrap(false)
	Widgets.Tooltip.Attach(b, function() return b.says and b.says.lines end, "TOP")
	b:SetScript("OnClick", function()
		if b.says and b.says.conflicts > 0 and ns.ReviewView and ns.ReviewView.Visible() then ns.Shell:Select("officers:" .. ns.ReviewView.PAGE) end
	end)
	b:Hide()
	content.states = b
	return b
end

-- Shows it when there is something to say, and gives the page the room back when there is not. Returns the height that it takes.
function States.Strip(content, key)
	local says = States.Page(States.SetsOf(key))
	local b = content.states
	if not says then
		if b then b.says = nil b:Hide() end
		return 0
	end
	b = b or build(content)
	b.says = says
	ns.Assets.SetIcon(b.icon, says.icon)
	Theme.Tint(b.icon, says.token)
	b.text:SetText(says.text)
	b:Show()
	return States.STRIP
end

if ns.addon then ns.addon.RecordState = States end
