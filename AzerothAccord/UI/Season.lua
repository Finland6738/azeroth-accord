-- Season view: the guild's season roster (M10.3; SPEC-14 §3, §4.4; M10 integration rules; ADR 0022). Lua 5.1.
--
-- At the top, the source of the season roster (Data/Integrations.lua, the guild setting of M10.2): "Accord" or "FDCP",
-- a Widgets.Segmented only officers can change, the season picker (older seasons stay readable) and "Open FDCP" while
-- FDCP is loaded on this client. Below, depending on the source:
--   * Accord: officers (Raid.WRITERS, SPEC-10 Q21) open a season with a name (it starts today) or close the current one;
--     each raider declares for the current season MS1 with its role, MS2, OS and a note, or "Not sure yet". Saving asks
--     a second click that repeats the lock (SPEC-14 §4.4). After Season.LOCK the specs show locked, the note can still
--     change. The list shows every declaration of the chosen season, one per account (SEA-05).
--   * FDCP: Accord asks for no declaration (SEA-06): FDCP's season and pool, read from its public API at level 1 (the
--     lines of UI/Raid.lua, M11.7), or why there is nothing and the Open FDCP button at level 0.
-- Counts (M10.4, SPEC-14 §4.5; Data/Composition.lua): for the current season of the chosen source, everybody sees per
-- role the raiders by MS1, what MS2 would add, the gaps against the officers' target composition, then "Not sure yet" and
-- unknown roles apart, and the accounts without a declaration in a list of their own, never as a gap. Officers set the
-- target (with either source) and export the shown declarations (UI/ExportBox.lua, SPEC-14 §4.6).
-- With the switch "recruit" (M12.2, SPEC-16 §3.1), officers also get "Recruitment text" beside the counts (UI/Recruit.lua).
-- At the end, "Raid and loot addons in the guild" (M10.2): the same lines as the Raid view (UI/Raid.lua).
--
-- View.Model(n) reads everything now; View.Lines(model) is a plain function of it (tested offline); the frames only draw.
-- While Core/Features.lua "season" is off there is no tab, no command and nothing is redrawn.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.SeasonView, ns.modules = View, ns.modules or {}
ns.modules.SeasonView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, max, min, concat = math.floor, math.max, math.min, table.concat

View.ROW_HEIGHT = 20
View.WHEEL_STEP = 3
View.REFRESH_DELAY = 0.4
View.SEP = " · "
View.NONE = "-"                 -- the "no spec" choice of the MS2 and OS pickers
View.NAMES_PER_LINE = 8         -- names written in one line of the lists of names

View.HIDDEN = true             -- the page is hidden from the interface for the moment (owner, 2026-12-27)
local function on() return ns.Features ~= nil and ns.Features.On("season") end
View.Enabled = on

local function short(name)
	if type(name) ~= "string" then return "?" end
	return (ns.Compat.SplitName(name))
end

-- A day 20261125 as shown.
local function dayText(d) return ns.Dates.Ymd(d) end
View.DayText = dayText

-- "melee dps" with the role's icon before it (ui-style §9.10).
local function roleText(role)
	return ns.Assets.RoleLabel(role, L["SEASON_ROLE_" .. tostring(role):upper()] or tostring(role))
end

-- "Arms (melee)"
local function pickText(p)
	if type(p) ~= "table" then return nil end
	return L["SEASON_PICK"]:format(ns.Specs.Name(p.spec), roleText(p.role))
end
View.PickText = pickText

---------------------------------------------------------------------------------------------------------------------
-- The model and its lines
---------------------------------------------------------------------------------------------------------------------
-- Everything the lines need, for season `n` (nil: the current one, else the newest).
function View.Model(n)
	local I, Se = ns.Integrations, ns.Season
	local m = { raid = I and I:Source("raid") or "accord", canChoose = I ~= nil and I:CanChoose(), now = ns.Compat.ServerTime() }
	m.fdcp = I and I:State("fdcp") or nil
	m.canOpen = Se:CanOpen()
	m.seasons = Se:List()
	m.current = Se:Current()
	local chosen = n and Se:Get(n) or m.current or m.seasons[1]
	m.season = chosen
	if m.raid == "fdcp" then
		if m.fdcp and m.fdcp.level == 1 and ns.FDCP then
			m.ready = ns.FDCP.Ready()
			if m.ready then m.source, m.version, m.fdcpSeason, m.pool = ns.FDCP.Source(), ns.FDCP.Version(), ns.FDCP.Season(), ns.FDCP.Pool() end
		end
	elseif chosen then
		m.entries = Se:Entries(chosen.n)
		m.own = Se:Own(chosen.n)
		m.isCurrent = m.current ~= nil and chosen.n == m.current.n
		if m.isCurrent then m.canDeclare, m.why = Se:CanDeclare() end
	end
	-- the declarations in one shape (the export) and, for the current season of the source, the counts
	local C = ns.Composition
	local counted = false
	if m.raid == "fdcp" then
		if m.pool then
			m.rows, m.inactive = C.FromPool(m.pool)
			counted = true
		end
	elseif chosen then
		m.rows = C.FromAccord(m.entries)
		counted = m.isCurrent
	end
	m.canSetTarget = C:CanSet()
	m.target = C:Target()
	if counted then
		m.counts = C.Count(m.rows)
		m.gaps = C.Gaps(m.counts, m.target)
		m.missing = C.Missing(m.rows)
		m.noMS2 = m.raid == "fdcp" and m.source == "SNAPSHOT"
	end
	m.canExport = ns.Export.Allowed() and m.rows ~= nil and #m.rows > 0
	m.canRecruit = ns.Recruit ~= nil and ns.Recruit:CanSee()
	if ns.RaidView and ns.RaidView.AddonsModel then ns.RaidView.AddonsModel(m) end
	return m
end

local function entryLine(row)
	local r = row.rec
	local parts = { short(row.name or row.guid) }
	local className = r.class and ns.Roster and ns.Roster.ClassName(r.class)
	if className then parts[#parts + 1] = className end
	if r.unsure then
		parts[#parts + 1] = L["SEASON_UNSURE"]
	else
		parts[#parts + 1] = L["RAID_MS1"]:format(pickText(r.ms1))
		if r.ms2 then parts[#parts + 1] = L["RAID_MS2"]:format(pickText(r.ms2)) end
		if r.os then parts[#parts + 1] = L["RAID_OS"]:format(pickText(r.os)) end
	end
	if r.note then parts[#parts + 1] = L["SEASON_NOTE_LINE"]:format(r.note) end
	return { text = concat(parts, View.SEP), member = row.name, guid = row.guid, table = "season.entries",
		cells = { name = short(row.name or row.guid), class = className or "",
			ms1 = r.unsure and L["SEASON_UNSURE"] or pickText(r.ms1) or "", ms2 = not r.unsure and pickText(r.ms2) or "",
			os = not r.unsure and pickText(r.os) or "", note = r.note or "" } }
end
View.EntryLine = entryLine

local function ownLines(m, add)
	local own = m.own
	if not m.isCurrent then
		if own then add(L["SEASON_OWN_OLD"]:format(entryLine({ rec = own, name = ns.Compat.Player.FullName() }).text), "sub") end
		return
	end
	if m.why == "account" and own then
		local member = ns.Roster and ns.Roster:ByGUID(ns.Season.EntryChar(own))
		add(L["SEASON_OWN_ALT"]:format(short(member and member.name or "?")), "muted")
		return
	end
	if not own then
		add(L["SEASON_OWN_NONE"], "muted")
	elseif ns.Season.IsLocked(own, m.now) then
		local until_ = own.first + ns.Season.LOCK
		add(L["SEASON_OWN_LOCKED"]:format(ns.Dates.Time(until_)), "sub", ns.Dates.RealmTip(until_))
		if own.unsure and not own.conv then add(L["SEASON_OWN_UNSURE_ONCE"], "muted") end
	else
		local left = max(1, floor((own.first + ns.Season.LOCK - m.now) / 60 + 0.5))
		add(L["SEASON_OWN_WINDOW"]:format(left), "sub")
	end
	add(L["SEASON_HOLDS"], "muted")
end

-- A line of text, then the short names under it, NAMES_PER_LINE to a line.
local function nameLines(out, head, names)
	if #names == 0 then return end
	out[#out + 1] = { text = head:format(#names), sub = true }
	for i = 1, #names, View.NAMES_PER_LINE do
		local part = {}
		for j = i, min(#names, i + View.NAMES_PER_LINE - 1) do part[#part + 1] = short(names[j]) end
		out[#out + 1] = { text = concat(part, ", "), indent = true }
	end
end

-- Roles by MS1, what MS2 would add and the gaps against the target (SPEC-14 §4.5).
local function countLines(out, m, add)
	local c = m.counts
	if not c then return end
	add(L["SEASON_ROLES"], "sub")
	local t = m.target
	if t then
		add(L["SEASON_TARGET_LINE"]:format(t.size), "muted")
		local free = t.size
		for _, role in ipairs(ns.Composition.ROLES) do free = free - t[role] end
		if free > 0 then add(L["SEASON_TARGET_FREE"]:format(free), "muted") end
	else
		add(L["SEASON_TARGET_NONE"], "muted")
	end
	if m.noMS2 then add(L["SEASON_MS2_OFFICERS"], "muted") end
	for i, role in ipairs(ns.Composition.ROLES) do
		local plain = L["SEASON_FIELD_" .. role:upper()]
		local field = ns.Assets.RoleLabel(role, plain)
		local parts = { L["SEASON_COUNT"]:format(field, c.ms1[role]) }
		if not m.noMS2 then parts[#parts + 1] = L["SEASON_COUNT_MS2"]:format(c.ms2[role]) end
		local g = m.gaps and m.gaps[i]
		if g then
			parts[#parts + 1] = L["SEASON_COUNT_TARGET"]:format(g.target)
			if g.missing == 0 then
				parts[#parts + 1] = L["SEASON_COUNT_MET"]
			else
				parts[#parts + 1] = L["SEASON_COUNT_MISSING"]:format(g.missing)
				if not m.noMS2 then parts[#parts + 1] = L["SEASON_COUNT_COVER"]:format(g.cover) end
			end
		end
		out[#out + 1] = { text = concat(parts, View.SEP), indent = true, warn = g ~= nil and g.missing > 0 or nil,
			table = "season.roles", keys = { role = plain },
			cells = { role = field, ms1 = tostring(c.ms1[role]),
				ms2 = not m.noMS2 and tostring(c.ms2[role]) or "", target = g and tostring(g.target) or "",
				missing = g and tostring(g.missing) or "", cover = g and not m.noMS2 and tostring(g.cover) or "" } }
	end
	nameLines(out, L["SEASON_UNSURE_NAMES"], c.unsure)
	nameLines(out, L["SEASON_NOROLE_NAMES"], c.unknown)
	if (m.inactive or 0) > 0 then add(L["SEASON_INACTIVE"]:format(m.inactive), "muted") end
end

-- { { text, heading?, sub?, muted?, warn?, indent?, tip? } } for a model.
function View.Lines(m)
	local out = {}
	local function add(text, kind, tip)
		local l = { text = text, tip = tip }
		if kind then l[kind] = true end
		out[#out + 1] = l
	end
	add(L["RAID_SEASON"], "heading")
	if m.raid == "fdcp" then
		add(L["SEASON_FDCP_SOURCE"], "muted")
		if #(m.seasons or {}) > 0 then add(L["SEASON_FDCP_HIDDEN"], "muted") end
		local RV = ns.RaidView
		local why = RV.Problem(m)
		if why then
			add(why, "warn")
		else
			add(L["FDCP_STATUS"]:format(m.version or "?", m.source == "LEDGER" and L["FDCP_FROM_LEDGER"] or L["FDCP_FROM_SNAPSHOT"]), "muted")
			local s = m.fdcpSeason
			if s then
				local state = s.state == "OPEN" and L["SEASON_OPEN"] or s.state == "CLOSED" and L["SEASON_CLOSED"] or "?"
				add(L["RAID_SEASON_LINE"]:format(s.name or tostring(s.id or "?"), state))
			end
			countLines(out, m, add)
			if m.pool == nil then add(L["RAID_NO_POOL"], "muted")
			elseif #m.pool == 0 then add(L["RAID_POOL_EMPTY"], "muted")
			else
				add(L["RAID_POOL"]:format(#m.pool), "sub")
				if m.source == "SNAPSHOT" then add(L["RAID_POOL_MEMBER"], "muted") end
				for _, e in ipairs(m.pool) do out[#out + 1] = RV.MemberLine(e) end
			end
			nameLines(out, L["SEASON_MISSING"], m.missing or {})
		end
	else
		local s = m.season
		if not s then
			add(m.canOpen and L["SEASON_NONE_OFFICER"] or L["SEASON_NONE"], "muted")
		else
			local state = s.closed and L["SEASON_CLOSED"] or L["SEASON_OPEN"]
			add(L["SEASON_LINE"]:format(s.name, state, dayText(s.start)))
			if not m.current then add(m.canOpen and L["SEASON_NONE_OFFICER"] or L["SEASON_NONE"], "muted") end
			ownLines(m, add)
			countLines(out, m, add)
			add(L["SEASON_LIST"]:format(#m.entries), "sub")
			if #m.entries == 0 then add(ns.Widgets.CountedOnly(L["SEASON_EMPTY"]), "muted") end
			local hidden = 0
			for _, row in ipairs(m.entries) do
				out[#out + 1] = entryLine(row)
				hidden = hidden + #row.hidden
			end
			if hidden > 0 then add(L["SEASON_HIDDEN_ALTS"]:format(hidden), "muted") end
			nameLines(out, L["SEASON_MISSING"], m.missing or {})
		end
	end
	if m.addons and ns.RaidView.AddonsLines then ns.RaidView.AddonsLines(out, m, add) end
	return out
end

-- The tables of the lines (ui-style §9.9): the declarations and the counts per role, with those of the Raid view.
local function tables()
	local function column(id, key, opts)
		opts = opts or { flex = 1 }
		opts.id, opts.title = id, L[key]
		return opts
	end
	local function number(id, key, width) return column(id, key, { width = width or 90, align = "RIGHT", mono = true }) end
	local function warn(l) return l.warn and "warn" or nil end
	local out = {
		["season.entries"] = { memory = "season.entries", member = function(l) return l.guid or l.member end, columns = {
			column("name", "COL_NAME", { flex = 1.2 }), column("class", "COL_CLASS", { flex = 0.8 }),
			column("ms1", "SEASON_MS1", { flex = 1, tip = L["SEASON_MS1_TIP"] }), column("ms2", "SEASON_MS2", { flex = 1, tip = L["SEASON_MS2_TIP"] }), column("os", "SEASON_OS", { flex = 1, tip = L["SEASON_OS_TIP"] }),
			column("note", "SEASON_COL_NOTE", { flex = 1.4 }) } },
		["season.roles"] = { memory = "season.roles", columns = {
			column("role", "SEASON_COL_ROLE", { flex = 1, token = warn }), column("ms1", "SEASON_MS1", { width = 70, align = "RIGHT", mono = true, tip = L["SEASON_MS1_TIP"] }),
			column("ms2", "SEASON_MS2", { width = 70, align = "RIGHT", mono = true, tip = L["SEASON_MS2_TIP"] }), number("target", "SEASON_COL_TARGET"),
			number("missing", "SEASON_COL_MISSING"), number("cover", "SEASON_COL_COVER", 140) } },
	}
	for key, spec in pairs(ns.RaidView and ns.RaidView.Tables or {}) do out[key] = spec end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The declaration form (pure helpers, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The spec choices for a class: { { id = "ARMS", text = "Arms" } }, with "-" first when `optional`.
function View.SpecChoices(classFile, optional)
	local out = {}
	if optional then out[1] = { id = View.NONE, text = L["SEASON_NO_SPEC"] } end
	for _, s in ipairs(ns.Specs.Of(classFile)) do out[#out + 1] = { id = s.spec, text = ns.Specs.Name(s.spec) } end
	return out
end

function View.RoleChoices(classFile, spec)
	local out = {}
	for _, r in ipairs(ns.Specs.Roles(classFile, spec) or {}) do out[#out + 1] = { id = r, text = roleText(r) } end
	return out
end

-- The declaration from the form's values: { ms1 = { spec, role }, ms2?, os?, note }.
function View.Declaration(v)
	local function p(spec, role)
		if spec == nil or spec == View.NONE or role == nil then return nil end
		return { spec = spec, role = role }
	end
	return { ms1 = p(v.ms1, v.ms1role), ms2 = p(v.ms2, v.ms2role), os = p(v.os, v.osrole), note = v.note, unsure = v.unsure }
end

local REASONS = { off = "SEASON_ERR_OFF", source = "SEASON_ERR_SOURCE", season = "SEASON_ERR_SEASON", account = "SEASON_ERR_ACCOUNT",
	class = "SEASON_ERR_CLASS", content = "SEASON_ERR_CONTENT", locked = "SEASON_ERR_LOCKED", officer = "SEASON_ERR_OFFICER",
	name = "SEASON_ERR_NAME", target = "SEASON_ERR_TARGET" }
function View.ReasonText(why)
	return L[REASONS[why] or "SEASON_ERR_OTHER"]
end

-- The target from the editor's values: the size as chosen, an empty field is 0, anything else than a number is kept
-- out (SetTarget then refuses it).
function View.Target(v)
	local t = { size = tonumber(v.size) }
	for _, role in ipairs(ns.Composition.ROLES) do
		local text = v[role]
		if text == nil or text == "" then t[role] = 0 else t[role] = tonumber(text) end
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function label(f, text, x, y)
	local t = Widgets.Text(f, "BodyMedium", "text-2", "LEFT")
	t:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - 11)
	t:SetText(text)
	return t
end

-- locale-key: SEASON_MS1_TIP SEASON_MS2_TIP SEASON_OS_TIP
-- MS1, MS2 and OS beside the form's pickers: pointing at the word says what it means.
local function specLabel(f, key, x)
	local text = label(f, L[key], x, 0)
	local hit = CreateFrame("Frame", nil, f)
	hit:SetAllPoints(text)
	hit:EnableMouse(true)
	Widgets.Tooltip.Attach(hit, function() return L[key .. "_TIP"] end, "TOP")
end

local function pair(f, x, y, optional, key)
	local spec = Widgets.Select(f, { width = 120, onSelect = function() View:SpecPicked(key) end })
	spec:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - 2)
	local role = Widgets.Select(f, { width = 90 })
	role:SetPoint("LEFT", spec, "RIGHT", 6, 0)
	spec.optional = optional
	return spec, role
end

function View:Build(f)
	self.frame = f
	f.sourceLabel = label(f, L["SOURCE_RAID"], 0, 0)
	f.sourceSeg = Widgets.Segmented(f, { { id = "accord", text = L["SOURCE_ACCORD"] }, { id = "fdcp", text = L["SOURCE_FDCP"] } },
		function(id)
			if View.painting then return end
			local ok = ns.Integrations and ns.Integrations:SetSource("raid", id)
			if not ok then View:Redraw() end
		end)
	f.sourceSeg:SetPoint("TOPLEFT", f, "TOPLEFT", 130, 0)
	f.picker = Widgets.Select(f, { width = 180, onSelect = function(id)
		if View.painting then return end
		View.chosen = tonumber(id)
		View:Redraw()
	end })
	f.picker:SetPoint("TOPLEFT", f.sourceSeg, "TOPRIGHT", 16, 0)
	f.open = Widgets.Button(f, { icon = ns.Assets.ActionIcon("FDCP_OPEN"), text = L["FDCP_OPEN"], style = "outlined", dense = true, onClick = function() ns.FDCP.Open() end })
	f.open:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)

	-- officers: open or close a season
	f.officer = CreateFrame("Frame", nil, f)
	f.officer:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -44)
	f.officer:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.officer:SetHeight(36)
	f.seasonName = Widgets.EditBox(f.officer, { width = 200, dense = true, maxLetters = ns.Season.NAME_MAX, placeholder = L["SEASON_NAME_HINT"] })
	f.seasonName:SetPoint("TOPLEFT", f.officer, "TOPLEFT", 0, 0)
	f.openSeason = Widgets.Button(f.officer, { text = L["SEASON_OPEN_BUTTON"], style = "tonal", dense = true, onClick = function()
		View:OpenSeason(f.seasonName:GetText())
	end })
	f.openSeason:SetPoint("LEFT", f.seasonName, "RIGHT", 8, 0)
	f.closeSeason = Widgets.Button(f.officer, { text = L["SEASON_CLOSE_BUTTON"], style = "outlined", dense = true, onClick = function()
		View:PressCloseSeason()
	end })
	f.closeSeason:SetPoint("LEFT", f.openSeason, "RIGHT", 8, 0)
	Widgets.FormKeys({ f.seasonName }, f.openSeason)

	f.export = Widgets.Button(f, { icon = ns.Assets.ActionIcon("EXPORT_BUTTON"), text = L["EXPORT_BUTTON"], style = "tonal", dense = true, onClick = function() View:Export() end })

	-- officers: the recruitment text (M12.2)
	f.recruit = Widgets.Button(f, { icon = ns.Assets.ActionIcon("RECRUIT_BUTTON"), text = L["RECRUIT_BUTTON"], style = "tonal", width = 170, dense = true,
		onClick = function() if ns.RecruitView then ns.RecruitView:Open() end end })

	-- officers: the target composition
	f.target = CreateFrame("Frame", nil, f)
	f.target:SetHeight(36)
	label(f.target, L["SEASON_TARGET"], 0, 0)
	f.size = Widgets.Select(f.target, { width = 120 })
	f.size:SetPoint("TOPLEFT", f.target, "TOPLEFT", 70, -2)
	local sizes = {}
	for _, n in ipairs(ns.Composition.SIZES) do sizes[#sizes + 1] = { id = tostring(n), text = L["SEASON_TARGET_SIZE"]:format(n) } end
	f.size:SetChoices(sizes)
	f.counts = {}
	local x = 200
	for _, role in ipairs(ns.Composition.ROLES) do
		label(f.target, L["SEASON_FIELD_" .. role:upper()], x, 0)
		local box = Widgets.EditBox(f.target, { width = 40, dense = true, maxLetters = 2 })
		box:SetPoint("TOPLEFT", f.target, "TOPLEFT", x + 58, 0)
		f.counts[role] = box
		x = x + 106
	end
	f.setTarget = Widgets.Button(f.target, { text = L["SEASON_TARGET_BUTTON"], style = "tonal", dense = true,
		onClick = function() View:SetTarget() end })
	f.setTarget:SetPoint("TOPLEFT", f.target, "TOPLEFT", x, 0)
	local order = {}
	for _, role in ipairs(ns.Composition.ROLES) do order[#order + 1] = f.counts[role] end
	Widgets.FormKeys(order, f.setTarget)

	-- the own declaration
	f.form = CreateFrame("Frame", nil, f)
	f.form:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.form:SetHeight(80)
	specLabel(f.form, "SEASON_MS1", 0)
	f.ms1, f.ms1role = pair(f.form, 40, 0, false, "ms1")
	specLabel(f.form, "SEASON_MS2", 270)
	f.ms2, f.ms2role = pair(f.form, 310, 0, true, "ms2")
	specLabel(f.form, "SEASON_OS", 540)
	f.os, f.osrole = pair(f.form, 570, 0, true, "os")
	f.note = Widgets.EditBox(f.form, { width = 300, dense = true, maxLetters = ns.Season.NOTE_MAX, placeholder = L["SEASON_NOTE_HINT"] })
	f.note:SetPoint("TOPLEFT", f.form, "TOPLEFT", 0, -44)
	f.unsure = Widgets.Button(f.form, { text = L["SEASON_UNSURE_BUTTON"], style = "outlined", dense = true, onClick = function() View:Save(true) end })
	f.unsure:SetPoint("LEFT", f.note, "RIGHT", 8, 0)
	f.save = Widgets.Button(f.form, { icon = ns.Assets.ActionIcon("SEASON_SAVE"), text = L["SEASON_SAVE"], style = "filled", dense = true, onClick = function() View:Save(false) end })
	f.save:SetPoint("LEFT", f.unsure, "RIGHT", 8, 0)
	f.saveNote = Widgets.Button(f.form, { icon = ns.Assets.ActionIcon("SEASON_SAVE_NOTE"), text = L["SEASON_SAVE_NOTE"], style = "text", dense = true, onClick = function() View:SaveNote() end })
	f.saveNote:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
	Widgets.FormKeys({ f.note }, f.save)
	f.message = Widgets.Text(f, "Small", "text-3", "LEFT")

	f.list = Widgets.Sheet(f, { rowHeight = View.ROW_HEIGHT, wheelStep = View.WHEEL_STEP, tables = tables(),
		paint = function(fs, l) ns.RaidView.PaintLine(fs, l) end,
		indent = function(l) return ns.RaidView.LineIndent(l) end })
	f.list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f:SetScript("OnShow", function() View:Redraw() end)
	self:Redraw()
end

function View:Say(text)
	local f = self.frame
	if f then f.message:SetText(text or "") end
	self.said = text
end

function View:SpecPicked(key)
	local f = self.frame
	if not f or self.painting then return end
	local spec = f[key]:Selected()
	local roleSel = f[key .. "role"]
	roleSel:SetChoices(View.RoleChoices(self.class, spec))
	local roles = ns.Specs.Roles(self.class, spec)
	if roles then roleSel:Select(roles[1], true) end
	self.confirming = nil
	f.save:SetLabel(L["SEASON_SAVE"])
end

function View:OpenSeason(name)
	local rec, why = ns.Season:Open(name)
	if rec then
		self.chosen = nil
		if self.frame then self.frame.seasonName:Clear() end
		self:Say(L["SEASON_OPENED"]:format(rec.name))
	else
		self:Say(View.ReasonText(why))
	end
	self:Redraw()
	return rec, why
end

-- "Close season" cannot be undone: "press, then Confirm".
function View:PressCloseSeason()
	local cur = ns.Season:Current()
	if not cur then return false end
	if not Widgets.Confirmed(self, "close:" .. cur.n) then
		self:Redraw()
		return "armed"
	end
	local ok = self:CloseSeason()
	return ok
end

function View:CloseSeason()
	local cur = ns.Season:Current()
	if not cur then return false end
	local ok, why = ns.Season:Close(cur.n)
	self:Say(ok and L["SEASON_CLOSED_DONE"]:format(cur.name) or View.ReasonText(why))
	self:Redraw()
	return ok
end

function View:SetTarget()
	local f = self.frame
	if not f then return false end
	local v = { size = f.size:Selected() }
	for role, box in pairs(f.counts) do v[role] = box:GetText() end
	local ok, why = ns.Composition:SetTarget(View.Target(v))
	self:Say(ok and L["SEASON_TARGET_SAVED"] or View.ReasonText(why == "content" and "target" or why))
	if ok then self.targetKey = nil end
	self:Redraw()
	return ok, why
end

-- The shown declarations as CSV or text for Discord, in the officers' export box.
function View:Export()
	local m = View.Model(self.chosen)
	if not m.canExport then return nil end
	return ns.ExportBox:Open("season", m.rows)
end

-- The form's values now.
function View:FormValues()
	local f = self.frame
	return { ms1 = f.ms1:Selected(), ms1role = f.ms1role:Selected(), ms2 = f.ms2:Selected(), ms2role = f.ms2role:Selected(),
		os = f.os:Selected(), osrole = f.osrole:Selected(), note = f.note:GetText() }
end

-- Saving needs a second click that repeats the lock (SPEC-14 §4.4).
function View:Save(unsure)
	local f = self.frame
	if not f then return nil end
	local mode = unsure and "unsure" or "declare"
	if self.confirming ~= mode then
		self.confirming = mode
		local button = unsure and f.unsure or f.save
		button:SetLabel(L["SEASON_CONFIRM"])
		self:Say(L["SEASON_CONFIRM_HINT"])
		return nil, "confirm"
	end
	self.confirming = nil
	local v = self:FormValues()
	v.unsure = unsure
	local rec, why = ns.Season:Declare(View.Declaration(v))
	self:Say(rec and L["SEASON_SAVED"] or View.ReasonText(why))
	self:Redraw()
	return rec, why
end

function View:SaveNote()
	local rec, why = ns.Season:SetNote(self.frame and self.frame.note:GetText() or "")
	self:Say(rec and L["SEASON_SAVED"] or View.ReasonText(why))
	self:Redraw()
	return rec, why
end

local function fillForm(f, own, class)
	local function set(sel, roleSel, p, optional)
		sel:SetChoices(View.SpecChoices(class, optional))
		local spec = p and p.spec or (optional and View.NONE or nil)
		if spec then sel:Select(spec, true) end
		roleSel:SetChoices(View.RoleChoices(class, p and p.spec))
		if p then roleSel:Select(p.role, true) end
	end
	set(f.ms1, f.ms1role, own and own.ms1, false)
	set(f.ms2, f.ms2role, own and own.ms2, true)
	set(f.os, f.osrole, own and own.os, true)
	f.note:SetText(own and own.note or "")
end

-- The theme changed: the role icons inside the texts take its colour; what the form has chosen stays.
function View:Recolour()
	local f = self.frame
	if not f then return end
	for _, key in ipairs({ "ms1", "ms2", "os" }) do
		f[key .. "role"]:SetChoices(View.RoleChoices(self.class, f[key]:Selected()))
	end
	self:Changed()
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local m = View.Model(self.chosen)
	self.model = m
	self.painting = true
	f.sourceSeg:Select(m.raid)
	local choices = {}
	for _, s in ipairs(m.seasons) do
		choices[#choices + 1] = { id = tostring(s.n), text = s.closed and L["SEASON_PICK_CLOSED"]:format(s.name) or s.name }
	end
	f.picker:SetChoices(choices)
	if m.season then f.picker:Select(tostring(m.season.n), true) end
	f.sourceSeg:SetEnabled(m.canChoose)
	f.picker:SetShown(m.raid ~= "fdcp" and #choices > 0)
	f.open:SetShown(m.fdcp ~= nil and m.fdcp.level ~= nil)

	local y = -44
	local officer = m.raid ~= "fdcp" and m.canOpen
	f.officer:SetShown(officer)
	if officer then
		f.closeSeason:SetShown(m.current ~= nil)
		local cur = ns.Season:Current()
		f.closeSeason:SetLabel(L[cur and Widgets.IsArmed(View, "close:" .. cur.n) and "CONFIRM_BUTTON" or "SEASON_CLOSE_BUTTON"])
	end
	f.export:SetShown(m.canExport)
	f.export:ClearAllPoints()
	f.export:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, y)
	f.recruit:SetShown(m.canRecruit)
	f.recruit:ClearAllPoints()
	if m.canExport then
		f.recruit:SetPoint("TOPRIGHT", f.export, "TOPLEFT", -8, 0)
	else
		f.recruit:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, y)
	end
	if officer or m.canExport or m.canRecruit then y = y - 44 end
	f.target:SetShown(m.canSetTarget)
	if m.canSetTarget then
		f.target:ClearAllPoints()
		f.target:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
		f.target:SetPoint("RIGHT", f, "RIGHT", 0, 0)
		-- refilled only when the guild's target changed, so that a redraw does not undo what is being typed
		local t = m.target
		local key = t and tostring(t.rev) .. ":" .. tostring(t.author) or "none"
		if self.targetKey ~= key then
			self.targetKey = key
			f.size:Select(tostring(t and t.size or 40), true)
			for role, box in pairs(f.counts) do box:SetText(t and tostring(t[role]) or "") end
		end
		y = y - 44
	end
	local own = m.own
	local declare = m.raid ~= "fdcp" and m.isCurrent and m.canDeclare == true
	f.form:SetShown(declare)
	if declare then
		f.form:ClearAllPoints()
		f.form:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
		f.form:SetPoint("RIGHT", f, "RIGHT", 0, 0)
		local me = ns.Compat.Player.GUID()
		local member = me and ns.Roster and ns.Roster:ByGUID(me)
		self.class = member and member.classFile or (UnitClass and select(2, UnitClass("player"))) or nil
		local formKey = tostring(own and own.rev) .. ":" .. tostring(m.current and m.current.n)
		if self.formKey ~= formKey then
			self.formKey = formKey
			fillForm(f, own, self.class)
		end
		local locked = own ~= nil and ns.Season.IsLocked(own, m.now)
		local convertible = own ~= nil and own.unsure == true and not own.conv
		local specsOpen = not locked or convertible
		for _, k in ipairs({ "ms1", "ms1role", "ms2", "ms2role", "os", "osrole" }) do f[k]:SetEnabled(specsOpen) end
		f.save:SetEnabled(specsOpen)
		f.unsure:SetEnabled(not locked)
		f.saveNote:SetShown(own ~= nil)
		if self.confirming == nil then
			f.save:SetLabel(L["SEASON_SAVE"])
			f.unsure:SetLabel(L["SEASON_UNSURE_BUTTON"])
		end
		y = y - 84
	end
	self.painting = false
	f.message:ClearAllPoints()
	f.message:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
	f.message:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.message:SetText(self.said or "")
	y = y - 20
	f.list:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)

	local lines = View.Lines(m)
	self.shown = lines
	f.list:SetLines(lines)
end

function View:Scroll(delta)
	local f = self.frame
	return f ~= nil and f.list:Scroll(delta)
end

function View:Changed()
	if self.refreshTimer or not (self.frame and self.frame:IsVisible()) then return end
	self.refreshTimer = true
	local scheduled = ns.Compat and ns.Compat.After(View.REFRESH_DELAY, function()
		View.refreshTimer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.refreshTimer = nil self:Redraw() end
end

if ns.Shell then
	-- Hidden for the moment (owner, 2026-12-27): no tab, no menu entry, and with the Raid page hidden too the rail has no
	-- Raid destination. The data, the switch `season` and the code are as they were. Set View.HIDDEN to false to show it.
	ns.Shell:RegisterView("season", { label = L["VIEW_SEASON"], order = 45, visible = function() return not View.HIDDEN and on() end,
		build = function(f) View:Build(f) end })
end

if ns.addon then
	ns.addon.SeasonView = View
	if ns.Bus then
		local function changed() if on() then View:Changed() end end
		for _, event in ipairs({ "SEASON_CHANGED", "SOURCES_CHANGED", "INTEGRATIONS_CHANGED", "FDCP_CHANGED", "ROLE_CHANGED", "CENSUS_CHANGED", "ROSTER_UPDATED", "ACCOUNTS_UPDATED" }) do
			ns.Bus:On(event, changed)
		end
		ns.Bus:On("THEME_CHANGED", function() if on() then View:Recolour() end end)
	end
end
