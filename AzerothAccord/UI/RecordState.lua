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
	["officers:inactive"] = { "absence", "ocfg" }, ["officers:timeline"] = { "timeline" }, ["officers:trials"] = { "trials" },
	["officers:applications"] = { "gapp", "gblock" }, ["officers:security"] = { "secwatch", "seclabel" }, ["officers:accounts"] = { "accounts", "contacts" }, ["officers:profile"] = { "gprofile", "glogo", "gcat" },
	["settings:community"] = { "community" }, events = { "raidev", "season", "guildcfg" },
}
-- Where a set is changed, when that is not the first page that shows it.
local HOME = { handbook = "handbook", news = "news", motd = "motd", goals = "goals", polls = "polls", raidev = "events", season = "season", builds = "talents", buildkit = "gear",
	gprofile = "officers:profile", glogo = "officers:profile", gcat = "officers:profile", community = "settings:community", bingo = "bingo", santa = "santa",
	addonpins = "addons", seclabel = "officers:security", gblock = "officers:applications", onotes = "roster", absence = "officers:inactive",
	ocfg = "officers:inactive", trials = "officers:trials", legacy = "legacy", guildcfg = "settings" }

local function facade()
	if not (ns.Store and ns.Store:OnEngine()) then return nil end
	local live = ns.Engine and ns.Engine.Live
	local f = live and live.Facade()
	return f and f.Says and f or nil
end
States.Facade = facade

local function words(kind) return L["STATE_" .. kind:upper()] end

function States.Of(set, id)
	local f = facade()
	local s = f and f:Says(set, id)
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
	local n = f and sets and f:Counts(sets)
	if not n then return nil end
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
	if type(v) == "table" then return list(v) end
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

function States.Lines(set, rec)
	if not rec then return {} end
	if rec.del then return { { text = L["REV_DELETED"], gone = true } } end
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
	local name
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
