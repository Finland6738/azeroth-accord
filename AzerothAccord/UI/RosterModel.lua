-- RosterModel: what the Roster table shows, without any frame (SPEC-05 §1, SPEC-04 §2). Lua 5.1.
-- Columns, search, filters, sorting, the grouped-by-account view and the text of each cell are plain functions of the
-- roster (Data/Roster.lua) and the account groups (Data/Accounts.lua), so every rule is covered by offline tests; the
-- frames of UI/Roster.lua only draw the rows this model returns.
--
--   local m = Model.new()                  the data comes from ns.Roster and ns.Accounts (tests may pass their own)
--   m:SetSearch("bob"); m:SetFilter("online", true); m:SetSort("level", true); m:SetGrouped(true)
--   m:Rows()  -> { { kind = "member"|"group"|"alt", entry, group, depth, expanded, count, id }, ... }
--
-- ROS-01: sort by every column, search by name (and profession), filters online / class / rank / profession.
-- ROS-02: grouped by account: one row per account (its main) with the alts under it, expandable.
-- The choices of the player (columns, sort, grouped) are saved per character in char.ui (SPEC-04 §2).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Model = {}
ns.RosterModel, ns.modules = Model, ns.modules or {}
ns.modules.RosterModel = Model
Model.__index = Model

local L = ns.L
local type, pairs, ipairs, tostring, floor, next, unpack = type, pairs, ipairs, tostring, math.floor, next, unpack
local HUGE = math.huge

local function lower(s) return type(s) == "string" and s:lower() or "" end

---------------------------------------------------------------------------------------------------------------------
-- The role of a member (the icons before the name): from the character's talents only (M40.1, ADR 0063)
---------------------------------------------------------------------------------------------------------------------
-- The icons of a member, one or two (the keys of Assets.talentIcons), or nil: not known, the class square.
function Model.RoleIcons(entry)
	if type(entry) ~= "table" or not ns.RoleIcons then return nil end
	return ns.RoleIcons:Of(entry.guid)
end

-- The roles the Role filter offers, in its order, and the role of each icon.
Model.ROLES = { "tank", "healer", "damage" }
local ROLE_OF_ICON = { tank = "tank", healer = "healer", melee = "damage", ranged = "damage", caster = "damage" }
-- locale-key: GRP_ROLE_T GRP_ROLE_H GRP_ROLE_D
local ROLE_LABELS = { tank = "GRP_ROLE_T", healer = "GRP_ROLE_H", damage = "GRP_ROLE_D" }
-- The words of an icon.
local ICON_WORDS = { tank = "SEASON_ROLE_TANK", healer = "SEASON_ROLE_HEALER", melee = "SEASON_ROLE_MELEE",
	ranged = "SEASON_ROLE_RANGED", caster = "ROLE_CASTER" }

-- Whether a member has a role of the filter: who has two is found under both.
function Model.HasRole(entry, role)
	for _, icon in ipairs(Model.RoleIcons(entry) or {}) do if ROLE_OF_ICON[icon] == role then return true end end
	return false
end

-- "Role: healer, tank (from the talents)", or nil.
function Model.RoleLine(entry)
	local icons = Model.RoleIcons(entry)
	if not icons then return nil end
	local words = {}
	for i, icon in ipairs(icons) do words[i] = L[ICON_WORDS[icon]] end
	return L["CARD_ROLE"]:format(table.concat(words, ", "))
end

---------------------------------------------------------------------------------------------------------------------
-- The declaration of the season (the column Main spec, #492)
---------------------------------------------------------------------------------------------------------------------
-- MS1 of the character's own declaration of the season `season` (Accord's declarations only), or nil.
local function declaredMS1(guid, season)
	local Se = ns.Season
	if not (Se and season and guid and Se.Enabled() and Se.Source() == "accord") then return nil end
	local rec = ns.Store:Get(Se.SET, Se.EntryId(season.n, guid))
	return rec and not rec.del and rec.ms1 or nil
end

-- The season whose declarations count, or nil: asked once per drawing, not once per row.
function Model.Season()
	return ns.Season and ns.Season.Enabled() and ns.Season:Current() or nil
end

-- The name of the MS1 spec the member declared for `season`, or nil.
function Model.MainSpec(entry, season)
	local ms1 = type(entry) == "table" and declaredMS1(entry.guid, season)
	return ms1 and ns.Specs and ns.Specs.Name(ms1.spec) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Columns (SPEC-05 §1). `grow`: the column's share of the room a wide table has left over (UI/Widgets/DataTable.lua).
---------------------------------------------------------------------------------------------------------------------
-- The widths add up to what the table of a window of the default size holds (1252). The Likes and BattleTag columns left
-- the table (owner, 2026-11-30) and their room went to the names (a Forever "Name Surname", behind the mark and the
-- chevron) and to the professions with their ranks.
Model.COLUMNS = {
	{ id = "name", label = "COL_NAME", width = 250, grow = 1, always = true },
	{ id = "level", label = "COL_LEVEL", width = 40 },
	-- widths tuned on the owner's screenshot (2026-11-27): rank and zone were cut
	{ id = "class", label = "COL_CLASS", width = 80 },
	-- MS1 of the season declaration (#492): optional, only while a season of Accord's roster is open
	{ id = "ms1", label = "COL_MS1", width = 110, season = true, fromName = true },
	{ id = "rank", label = "COL_RANK", width = 115 },
	{ id = "zone", label = "COL_ZONE", width = 175 },
	{ id = "lastOnline", label = "COL_LAST_ONLINE", width = 95 },
	{ id = "prof1", label = "COL_PROF1", width = 212, grow = 1 },
	{ id = "prof2", label = "COL_PROF2", width = 212, grow = 1 },
	-- the header is an icon, its words are in the tooltip (owner, 2026-12-16)
	{ id = "addon", label = "COL_ADDON", width = 70, headIcon = "extension", tipKey = "COL_ADDON_TIP" },
	-- the light and the score of the guild security (M21.5, SPEC-26 §8.2): only for an officer, only while the switch
	-- `security` is on; shown, it takes its room from the names, like the item level
	{ id = "security", label = "COL_SECURITY", width = 74, feature = "security", officer = true, fromName = true },
	-- the number of warnings of the guild events (M32.9, EVT-50): for everybody, a column the player switches on, only while the switch
	-- `schedule` is on and the guild is on the new engine; the header is the icon
	{ id = "warnings", label = "COL_WARNINGS", width = 56, feature = "schedule", headIcon = "warning", tipKey = "COL_WARNINGS_TIP", fromName = true,
		on = function() return ns.GuildWarnings ~= nil and ns.GuildWarnings.Enabled() end },
}
Model.NAME_MIN = 140   -- the columns with `fromName` never leave the names narrower than this
Model.DEFAULT_COLUMNS = { "name", "level", "class", "rank", "zone", "lastOnline", "prof1", "prof2", "addon" }

-- Whether a column can be shown now: a column with `feature` only while that switch is on, one with `season` only while
-- a season is open and its declarations are Accord's.
function Model.ColumnOn(c)
	if type(c) ~= "table" then return false end
	if c.officer and not (ns.SecurityModel and ns.SecurityModel.Allowed()) then return false end   -- officers only (SEC-02)
	if c.season and not (Model.Season() and ns.Season.Source() == "accord") then return false end
	if c.on and not c.on() then return false end
	return c.feature == nil or (ns.Features ~= nil and ns.Features.On(c.feature))
end

local byId = {}
for _, c in ipairs(Model.COLUMNS) do byId[c.id] = c end
Model.COLUMN = byId

---------------------------------------------------------------------------------------------------------------------
-- Cell values
---------------------------------------------------------------------------------------------------------------------
-- "3 h ago" for a number of hours since the member was last online.
function Model.LastOnlineText(hours)
	if type(hours) ~= "number" then return L["LAST_UNKNOWN"] end
	if hours < 1 then return L["LAST_LT_HOUR"] end
	if hours < 24 then return L["AGO_HOURS"]:format(floor(hours)) end
	local days = floor(hours / 24)
	if days < 60 then return L["AGO_DAYS"]:format(days) end
	if days < 730 then return L["AGO_MONTHS"]:format(floor(days / 30)) end
	return L["AGO_YEARS"]:format(floor(days / 365))
end

function Model.ProfessionText(p)
	if type(p) ~= "table" then return "" end
	local name = p.name or (p.id and L["PROF_UNKNOWN"]:format(p.id)) or "?"
	if p.rank then return name .. " " .. p.rank .. (p.maxRank and ("/" .. p.maxRank) or "") end
	return name
end

-- The profession in slot `i` (1 or 2) of an entry. Professions come sorted as the source gave them.
local function professionOf(entry, i)
	return entry.professions and entry.professions[i] or nil
end

-- The Accord version a record says, to show: "v0.16.0" -> "0.16.0", cleaned like any text of others (control characters
-- out, `|` doubled, at most 20 characters); nil when there is none or it is a development build's "@project-version@".
function Model.VersionText(v)
	if type(v) ~= "string" or v:find("@", 1, true) then return nil end
	v = v:gsub("%c", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^[vV]", "")
	v = v:sub(1, 20)
	if v == "" then return nil end
	return (v:gsub("|", "||"))
end

-- A version as a number to sort by (0.16.0 -> 16000), or nil when the text does not start with one.
function Model.VersionNumber(v)
	if type(v) ~= "string" then return nil end
	local a, b, c = v:match("^%s*[vV]?(%d+)%.(%d+)%.?(%d*)")
	a, b, c = tonumber(a), tonumber(b), tonumber(c) or 0
	if not (a and b) or a >= 1000 or b >= 1000 or c >= 1000 then return nil end
	return (a * 1000 + b) * 1000 + c
end

---------------------------------------------------------------------------------------------------------------------
-- The Addon column: a dot, not the version (owner, 2026-12-16; SPEC-05 §1)
---------------------------------------------------------------------------------------------------------------------
-- "live" up to date and running now, "idle" up to date and not running (red like "old", told apart by its power
-- symbol, #882), "liveOld" not up to date and running, "old" not
-- up to date and not running, "none" never seen with Accord. `rank` orders the sort; a state without one goes last.
Model.ADDON_STATES = {
	live    = { rank = 1, glyph = "fiber_manual_record", filled = true, tone = "ok", cue = "ok", label = "ADDON_STATE_LIVE" },
	idle    = { rank = 2, glyph = "power_settings_new", filled = false, tone = "err", cue = "err", cueIcon = "minus", label = "ADDON_STATE_IDLE" },
	liveOld = { rank = 3, glyph = "fiber_manual_record", filled = true, tone = "warn", cue = "warn", label = "ADDON_STATE_LIVE_OLD" },
	old     = { rank = 4, glyph = "fiber_manual_record", filled = true, tone = "err", cue = "err", label = "ADDON_STATE_OLD" },
	none    = { glyph = "fiber_manual_record", filled = true, tone = "text-1", label = "ADDON_STATE_NONE" },
}
Model.ADDON_DOT = 14   -- points
-- What a member who runs Accord plays with (Data/InputDevice.lua): the icon takes the place of the dot, in its colour.
Model.ADDON_INPUTS = {
	[1] = { glyph = "sports_esports", label = "ADDON_TIP_PAD" },
	[2] = { glyph = "mouse", label = "ADDON_TIP_MOUSE" },
}

-- What every cell of the column is compared with, asked once per drawing: `latest` = the newest release this client
-- knows (Data/Updates.lua), `running` = the GUIDs whose Accord the sync heard lately (the guildmates the top bar counts).
function Model.NewAddonContext()
	local latest = ns.Updates and ns.Updates:Latest()
	local running = {}
	local peers = ns.Sync and ns.Sync.Peers and ns.Sync:Peers() or {}
	for _, p in pairs(peers) do if p.guid then running[p.guid] = true end end
	local demo = ns.Demo ~= nil and ns.Demo:IsActive() or false
	local inputOf
	if demo then   -- invented, one in three on a controller
		inputOf = function(e) return e.guid and (e.guid:byte(-1) % 3 == 0 and 1 or 2) or nil end
	elseif ns.InputDevice then
		inputOf = function(e) return ns.InputDevice:Of(e.guid) end
	end
	return { latest = Model.VersionNumber(latest), latestText = latest, running = running, demo = demo, inputOf = inputOf }
end

-- true while the member's Accord is running: this client's own character, else one the sync heard and the roster does
-- not show offline. The invented guild of the demo mode has no sync: there, online with Accord.
local function addonRunning(e, ctx)
	if e.notInGuild then return false end
	if e.isSelf then return true end
	if e.online == false then return false end
	if ctx.demo then return e.hasAddon == true and e.online == true end
	return e.guid ~= nil and ctx.running[e.guid] == true
end

-- A development build (a checkout says "@project-version@") counts as up to date; a record without any version does not.
local function addonCurrent(e, ctx)
	local v = e.addonVersion
	if type(v) ~= "string" then return false end
	if v:find("@", 1, true) then return true end
	local n = Model.VersionNumber(v)
	return n ~= nil and (ctx.latest == nil or n >= ctx.latest)
end

-- The state of the member's dot (a key of ADDON_STATES), or nil for a character outside the guild without a record.
function Model.AddonState(e, ctx)
	ctx = ctx or Model.NewAddonContext()
	local running = addonRunning(e, ctx)
	if not (e.hasAddon or running) then
		if e.notInGuild then return nil end
		return "none"
	end
	if addonCurrent(e, ctx) then return running and "live" or "idle" end
	return running and "liveOld" or "old"
end

-- What the member plays with (a key of ADDON_INPUTS), only for one whose Accord runs now; else nil.
function Model.AddonInput(e, ctx, state)
	if (state ~= "live" and state ~= "liveOld") or not ctx.inputOf then return nil end
	local v = ctx.inputOf(e)
	return Model.ADDON_INPUTS[v] and v or nil
end

-- The dot, or the icon of the input, as an inline picture; in a colour-vision mode the shape of the state (check,
-- triangle, cross; a minus for "up to date, not running", the other red) follows it.
function Model.AddonDot(state, input)
	local s = Model.ADDON_STATES[state]
	if not s then return "" end
	local r, g, b = 1, 1, 1
	if ns.Theme then r, g, b = ns.Theme.Color(s.tone) end
	local i = Model.ADDON_INPUTS[input]
	local dot = ns.Assets.IconText(i and i.glyph or s.glyph, Model.ADDON_DOT, i ~= nil or s.filled, r, g, b)
	local cue = ns.Theme and s.cue and ns.Theme.Cue(s.cue, 12, s.cueIcon) or ""
	if cue ~= "" then return dot .. " " .. cue end
	return dot
end

-- The tooltip of the dot: the state in words, the version, and what cannot be known.
function Model.AddonTip(e, ctx)
	ctx = ctx or Model.NewAddonContext()
	local state = Model.AddonState(e, ctx)
	if not state then return nil end
	-- locale-key: ADDON_STATE_LIVE ADDON_STATE_IDLE ADDON_STATE_LIVE_OLD ADDON_STATE_OLD ADDON_STATE_NONE
	-- locale-key: ADDON_TIP_PAD ADDON_TIP_MOUSE
	local lines = { L[Model.ADDON_STATES[state].label] }
	local input = Model.AddonInput(e, ctx, state)
	if input then lines[#lines + 1] = L[Model.ADDON_INPUTS[input].label] end
	if state ~= "none" then
		local v = e.addonVersion
		local text = Model.VersionText(v)
		if text then lines[#lines + 1] = L["ADDON_TIP_VERSION"]:format(text)
		elseif type(v) == "string" and v:find("@", 1, true) then lines[#lines + 1] = L["ADDON_TIP_DEV"]
		else lines[#lines + 1] = L["ADDON_TIP_NO_VERSION"] end
		if (state == "liveOld" or state == "old") and ctx.latestText then
			lines[#lines + 1] = L["ADDON_TIP_LATEST"]:format(ctx.latestText)
		end
	end
	if e.notInGuild then lines[#lines + 1] = L["ADDON_TIP_OUTSIDE"]
	elseif e.online and not addonRunning(e, ctx) then lines[#lines + 1] = L["ADDON_TIP_UNHEARD"] end
	return lines
end

-- The text of a cell and a colour hint ("class", "muted", "green", "red" or nil). `addon` = Model.NewAddonContext().
function Model.Cell(id, e, season, addon)
	if id == "ms1" then
		return Model.MainSpec(e, season or Model.Season()) or ""
	elseif id == "name" then
		return e.short or e.name or "?", e.notInGuild and "muted" or "class"
	elseif id == "level" then
		return e.level and tostring(e.level) or ""
	elseif id == "class" then
		return ns.Roster.ClassName(e.classFile) or "", "class"
	elseif id == "rank" then
		return e.rankName or ""
	elseif id == "zone" then
		return e.zone or ""
	elseif id == "lastOnline" then
		if e.notInGuild then   -- a character outside the guild: only when it last logged in (its guild is in the details)
			local seen = e.altGuild and e.altGuild.seen
			return seen and ns.Provenance.SeenText(seen) or L["LAST_UNKNOWN"], "muted"
		end
		if e.online then return L["ONLINE"], "green" end
		return Model.LastOnlineText(e.lastOnlineHours), "muted"
	elseif id == "prof1" or id == "prof2" then
		local p = professionOf(e, id == "prof1" and 1 or 2)
		if not p then return "", "muted" end
		return Model.ProfessionText(p), p.source == "shared" and "muted" or nil
	elseif id == "addon" then
		addon = addon or Model.NewAddonContext()
		local state = Model.AddonState(e, addon)
		if not state then return "", "muted" end
		return Model.AddonDot(state, Model.AddonInput(e, addon, state))   -- the colour is inside the picture
	elseif id == "security" then
		-- the light and the score of an officer's view (M21.5); nothing for anyone else
		if ns.SecurityModel then return ns.SecurityModel.Cell(e) end
		return ""
	elseif id == "warnings" then
		-- one number for each player (M32.9, EVT-50); nothing when there is none
		local n = e.guid and not e.notInGuild and ns.GuildWarnings and ns.GuildWarnings.Count(e.guid) or 0
		if n == 0 then return "" end
		return tostring(n)
	elseif id == "social" then
		-- the index; a dash when the member has group play but under 5 hours (SOC-04)
		local x = ns.Social
		if not (x and x.CanSee and e.guid and x:CanSee(e.guid)) then return "" end
		local s = x:ForGUID(e.guid)
		if not s then return "", "muted" end
		if not s.index then return "-", "muted" end
		return tostring(s.index)
	end
	return ""
end

-- Sort values: a number or a lower-case string, nil when the member has nothing for this column (nil sorts last).
local function sortValue(id, e, season, addon)
	if id == "ms1" then
		local spec = Model.MainSpec(e, season or Model.Season())
		return spec and lower(spec) or nil
	elseif id == "name" then return lower(e.short or e.name)
	elseif id == "level" then return e.level
	elseif id == "class" then return lower(ns.Roster.ClassName(e.classFile))
	elseif id == "rank" then return e.rankIndex
	elseif id == "zone" then return e.zone and lower(e.zone) or nil
	elseif id == "lastOnline" then
		if e.notInGuild then
			local seen = e.altGuild and e.altGuild.seen
			return seen and math.max(0, ns.Compat.ServerTime() - seen) / 3600 or nil
		end
		if e.online then return -1 end
		return e.lastOnlineHours
	elseif id == "prof1" or id == "prof2" then
		local p = professionOf(e, id == "prof1" and 1 or 2)
		return p and lower(p.name or "") or nil
	elseif id == "addon" then
		-- by the state of the dot, then by version; never seen with Accord always last
		addon = addon or Model.NewAddonContext()
		local state = Model.AddonState(e, addon)
		local rank = state and Model.ADDON_STATES[state].rank
		if not rank then return nil end
		return rank * 1e10 + (Model.VersionNumber(e.addonVersion) or 0)
	elseif id == "security" then
		return ns.SecurityModel and ns.SecurityModel.Sort(e) or nil
	elseif id == "warnings" then
		local n = e.guid and not e.notInGuild and ns.GuildWarnings and ns.GuildWarnings.Count(e.guid) or 0
		return n > 0 and n or nil
	elseif id == "social" then
		local x = ns.Social
		return x and x.Index and x:Index(e.guid) or nil
	end
	return nil
end
Model.SortValue = sortValue

---------------------------------------------------------------------------------------------------------------------
-- Instance
---------------------------------------------------------------------------------------------------------------------
function Model.new(opts)
	opts = opts or {}
	local m = setmetatable({
		search = "", filters = {}, sort = { key = "name", desc = false }, grouped = false, expanded = {},
		columns = nil, rows = nil, members = opts.members, groupOf = opts.groupOf, version = 0,
	}, Model)
	m.columns = m:DefaultColumns()
	return m
end

function Model:DefaultColumns()
	local out = {}
	for _, id in ipairs(Model.DEFAULT_COLUMNS) do
		if Model.ColumnOn(byId[id]) then out[#out + 1] = id end
	end
	return out
end

-- The data sources: ns.Roster / ns.Accounts unless the test gave its own.
function Model:Members()
	if self.members then return self.members() end
	return ns.Roster and ns.Roster:Members() or {}
end

function Model:GroupOf(guid)
	if self.groupOf then return self.groupOf(guid) end
	return ns.Accounts and ns.Accounts:GroupOf(guid) or nil
end

-- The season of the Main spec sort: asked once until the next Invalidate.
function Model:CurrentSeason()
	if self.season == nil then self.season = Model.Season() or false end
	return self.season or nil
end

-- The dots' context: asked once until the next Invalidate, so the sort and the cells agree.
function Model:AddonContext()
	self.addon = self.addon or Model.NewAddonContext()
	return self.addon
end

function Model:Invalidate()
	self.season = nil
	self.addon = nil
	self.rows = nil
	self.version = self.version + 1
end

function Model:SetSearch(text)
	text = Fold(type(text) == "string" and text or "")
	if text == self.search then return false end
	self.search = text
	self:Invalidate()
	return true
end

-- key: "online" (boolean), "class" (class file), "role" (Model.ROLES), "rank" (rank index), "profession" (id or
-- lower-case name).
-- nil or false clears it.
function Model:SetFilter(key, value)
	if value == false then value = nil end
	if self.filters[key] == value then return false end
	self.filters[key] = value
	self:Invalidate()
	return true
end

function Model:ClearFilters()
	self.filters = {}
	self.search = ""
	self:Invalidate()
end

function Model:HasFilters()
	return next(self.filters) ~= nil or self.search ~= ""
end

-- Sorts by `key`; the same key again flips the direction unless `desc` is given.
function Model:SetSort(key, desc)
	if not byId[key] then return false end
	if desc == nil then
		desc = (self.sort.key == key) and not self.sort.desc or false
	end
	self.sort = { key = key, desc = desc and true or false }
	self:Invalidate()
	return true
end

function Model:SetGrouped(on)
	on = on and true or false
	if self.grouped == on then return false end
	self.grouped = on
	self:Invalidate()
	return true
end

function Model:ToggleExpand(groupId)
	-- the row as drawn: a group the search opened (UI-08) closes on the first click, and stays closed (false)
	local open = self.expanded[groupId] == true
	for _, row in ipairs(self.rows or {}) do
		if row.kind == "group" and row.group and row.group.id == groupId then open = row.expanded == true end
	end
	if not open then
		self.expanded[groupId] = true
	elseif self:HasFilters() then
		self.expanded[groupId] = false
	else
		self.expanded[groupId] = nil
	end
	self:Invalidate()
	return self.expanded[groupId] == true
end

function Model:ExpandAll(on)
	self.expanded = {}
	if on then
		for _, g in ipairs(ns.Accounts and ns.Accounts:Groups() or {}) do self.expanded[g.id] = true end
	end
	self:Invalidate()
end

-- Shown columns: ids in table order. The name column is always there; unknown ids (a column that has left) are dropped.
function Model:SetColumns(ids)
	local want = {}
	for _, id in ipairs(ids or {}) do want[id] = true end
	want.name = true
	local out = {}
	for _, c in ipairs(Model.COLUMNS) do
		if want[c.id] then out[#out + 1] = c.id end
	end
	self.columns = out
	self:Invalidate()
end

function Model:ToggleColumn(id)
	if not byId[id] or byId[id].always then return false end
	local want = {}
	local has = false
	for _, c in ipairs(self.columns) do
		if c == id then has = true else want[#want + 1] = c end
	end
	if not has then want[#want + 1] = id end
	self:SetColumns(want)
	return not has
end

function Model:HasColumn(id)
	for _, c in ipairs(self.columns) do if c == id then return true end end
	return false
end

-- The visible columns as definitions, in order.
function Model:VisibleColumns()
	local out = {}
	local taken = 0
	for _, id in ipairs(self.columns) do
		local c = byId[id]
		if Model.ColumnOn(c) then
			out[#out + 1] = c
			if c.fromName then taken = taken + c.width end
		end
	end
	if taken > 0 then
		for i, c in ipairs(out) do
			if c.id == "name" then
				local copy = {}
				for k, v in pairs(c) do copy[k] = v end
				copy.width = math.max(Model.NAME_MIN, c.width - taken)
				out[i] = copy
			end
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
local function matchesSearch(self, e)
	local s = self.search
	if s == "" then return true end
	if Fold(e.name):find(s, 1, true) then return true end
	for _, p in ipairs(e.professions or {}) do
		if p.name and Fold(p.name):find(s, 1, true) then return true end
	end
	return false
end

local function hasProfession(e, key)
	for _, p in ipairs(e.professions or {}) do
		if p.id == key or (p.name and lower(p.name) == key) then return true end
	end
	return false
end

local function matches(self, e)
	local f = self.filters
	if f.online and not e.online then return false end
	if f.class and e.classFile ~= f.class then return false end
	if f.role and not Model.HasRole(e, f.role) then return false end
	if f.rank ~= nil and e.rankIndex ~= f.rank then return false end
	if f.profession ~= nil and not hasProfession(e, f.profession) then return false end
	return matchesSearch(self, e)
end

local function compare(self, a, b, valueOf)
	local va, vb = valueOf(a), valueOf(b)
	local desc = self.sort.desc
	if va == nil or vb == nil then
		if va == nil and vb == nil then return nil end
		return vb == nil   -- a missing value sorts last whatever the direction
	end
	if va == vb then return nil end
	if type(va) == "string" and type(vb) == "string" then
		-- texts in the order of the game (names, classes, zones; SPEC-27 LANG-70)
		local c = ns.Normalize.Collate(va, vb)
		if c == 0 then return nil end
		if desc then return c > 0 end
		return c < 0
	end
	if desc then return va > vb end
	return va < vb
end

local function nameOf(e) return lower(e.short or e.name) end

-- `fn` remembered per item for one sort (review UI-07): table.sort compares each item about 2 log2(n) times, and a key
-- such as the security score is worked out over several weeks of facts. nil is remembered too.
local NONE = {}
local function memo(fn)
	local cache = {}
	return function(x)
		local v = cache[x]
		if v == nil then
			v = fn(x)
			cache[x] = v == nil and NONE or v
			return v
		end
		if v == NONE then return nil end
		return v
	end
end
Model.Memo = memo

local function sortEntries(self, list, valueOf)
	valueOf, nameOf = memo(valueOf), memo(nameOf)
	table.sort(list, function(a, b)
		local r = compare(self, a, b, valueOf)
		if r ~= nil then return r end
		local na, nb = nameOf(a), nameOf(b)
		local c = ns.Normalize.Collate(na, nb)
		if c ~= 0 then return c < 0 end
		if na ~= nb then return na < nb end
		return tostring(a.guid) < tostring(b.guid)
	end)
end

-- The member entry of a group member that is not in the roster (claimed by the account, ACC-03).
local function pseudoEntry(m)
	local R = ns.Roster
	local classFile = m.classFile or (m.classID and R and R.ClassFile(m.classID)) or nil
	return { name = m.name or "?", short = m.name, guid = m.guid, level = m.level, classID = m.classID, classFile = classFile,
		online = false, professions = {}, notInGuild = true, claimed = true, altGuild = m.altGuild }
end

Model.PseudoEntry = pseudoEntry

local function flatRows(self, members)
	local list = {}
	for _, e in ipairs(members) do
		if matches(self, e) then list[#list + 1] = e end
	end
	local col = self.sort.key
	local addon = col == "addon" and self:AddonContext() or nil   -- asked once, not once per member
	local season = self:CurrentSeason()
	sortEntries(self, list, function(e) return sortValue(col, e, season, addon) end)
	local rows = {}
	for i, e in ipairs(list) do rows[i] = { kind = "member", entry = e, depth = 0, id = e.guid or e.name } end
	return rows
end

local function groupedRows(self, members)
	local filtering = self:HasFilters()
	local byGUID = {}
	for _, e in ipairs(members) do if e.guid then byGUID[e.guid] = e end end
	local units, seen = {}, {}
	for _, e in ipairs(members) do
		local g = e.guid and self:GroupOf(e.guid) or nil
		if g and #g.members > 1 then
			if not seen[g.id] then
				seen[g.id] = true
				local entries = {}
				for _, gm in ipairs(g.members) do
					local re = byGUID[gm.guid]
					entries[#entries + 1] = { entry = re or pseudoEntry(gm), isMain = gm.guid == g.main }
				end
				units[#units + 1] = { group = g, entries = entries }
			end
		else
			units[#units + 1] = { entries = { { entry = e, isMain = true } } }
		end
	end

	local col = self.sort.key
	local addon = col == "addon" and self:AddonContext() or nil   -- asked once, not once per member
	local season = self:CurrentSeason()
	local shown = {}
	for _, u in ipairs(units) do
		local head
		for _, x in ipairs(u.entries) do if x.isMain then head = x.entry end end
		head = head or u.entries[1].entry
		-- an account is listed when any of its members matches
		local alts, any = {}, false
		local altHit = false   -- a search or a filter found an alt, not (only) the main: the account opens (UI-08)
		for _, x in ipairs(u.entries) do
			if matches(self, x.entry) then
				any = true
				if x.entry ~= head then alts[#alts + 1] = x.entry; altHit = true end
			end
		end
		if any then
			if not u.group then alts = {} end
			-- the row shows the character of the account that is online now (an account has one at a time; if the data
			-- ever shows two, the most recently seen), else the main (#881). It must pass the search and the filters.
			local face = head
			if u.group then
				local best
				for _, x in ipairs(u.entries) do
					local e = x.entry
					if e.online and not e.notInGuild and matches(self, e) then
						if not best or (e.lastOnlineHours or 0) < (best.lastOnlineHours or 0) then best = e end
					end
				end
				if best and best ~= head then
					face = best
					-- the shown character leaves the list under the row, the main joins it
					local rest = {}
					for _, e in ipairs(alts) do if e ~= face then rest[#rest + 1] = e end end
					if matches(self, head) then rest[#rest + 1] = head end
					alts = rest
				end
			end
			shown[#shown + 1] = { head = head, face = face, alts = alts, group = u.group, altHit = altHit and filtering }
		end
	end
	-- order the accounts by their main's value (the most recent last-online of the account for that column)
	local function valueOf(u)
		if col == "lastOnline" then
			local best
			for _, x in ipairs(u.group and u.group.members or {}) do
				local e = byGUID[x.guid]
				local v = e and sortValue("lastOnline", e)
				if v ~= nil and (best == nil or v < best) then best = v end
			end
			if best ~= nil then return best end
		end
		return sortValue(col, u.face, season, addon)
	end
	valueOf = memo(valueOf)
	table.sort(shown, function(a, b)
		local r = compare(self, a, b, valueOf)
		if r ~= nil then return r end
		local na, nb = nameOf(a.face), nameOf(b.face)
		if na ~= nb then return na < nb end
		return tostring(a.face.guid) < tostring(b.face.guid)
	end)

	local rows = {}
	for _, u in ipairs(shown) do
		if u.group then
			-- open: the player opened it, or a search or a filter matched one of its alts (unless the player closed it)
			local mark = self.expanded[u.group.id]
			local open = mark == true or (mark == nil and u.altHit == true)
			rows[#rows + 1] = { kind = "group", entry = u.face, main = u.head, group = u.group, depth = 0, expanded = open, count = #u.alts,
				id = "g:" .. u.group.id }
			if open then
				sortEntries(self, u.alts, function(e) return sortValue(col, e, season, addon) end)
				for _, e in ipairs(u.alts) do
					rows[#rows + 1] = { kind = "alt", entry = e, group = u.group, depth = 1, id = e.guid or e.name }
				end
			end
		else
			rows[#rows + 1] = { kind = "member", entry = u.face, depth = 0, id = u.face.guid or u.face.name }
		end
	end
	return rows
end

-- The rows to draw, rebuilt only after a change of search, filters, sort, grouping or data (Invalidate).
function Model:Rows()
	if self.rows then return self.rows end
	local members = self:Members()
	self.rows = self.grouped and groupedRows(self, members) or flatRows(self, members)
	return self.rows
end

function Model:Count()
	return #self:Rows()
end

-- The characters that the search and the filters let through (the count of the toolbar, UI-09): in the grouped view a
-- row is an account, so the number of rows would mix accounts and characters.
function Model:MatchCount()
	local n = 0
	for _, e in ipairs(self:Members()) do if matches(self, e) then n = n + 1 end end
	return n
end

-- The characters in the guild that the table shows, in its order: in the grouped view every account is taken as open, so
-- the alts a closed row hides are there too. For the export (SPEC-12 §6).
function Model:Entries()
	local rows = self:Rows()
	if self.grouped then
		local open = self.expanded
		local all = {}
		for _, row in ipairs(rows) do if row.group then all[row.group.id] = true end end
		self.expanded = all
		rows = groupedRows(self, self:Members())
		self.expanded = open
	end
	local out = {}
	for _, row in ipairs(rows) do
		if not row.entry.notInGuild then out[#out + 1] = row.entry end
	end
	return out
end

-- What the filter menus offer, from the members the roster has now: { { key, label }, ... } sorted by label.
function Model:Choices(kind)
	local seen, out = {}, {}
	if kind == "role" then   -- always the three, with their icons
		for _, role in ipairs(Model.ROLES) do
			out[#out + 1] = { key = role, label = L[ROLE_LABELS[role]], icon = ns.Assets.RoleIcon(role) }
		end
		return out
	end
	for _, e in ipairs(self:Members()) do
		if kind == "class" and e.classFile and not seen[e.classFile] then
			seen[e.classFile] = true
			out[#out + 1] = { key = e.classFile, label = ns.Roster.ClassName(e.classFile) }
		elseif kind == "rank" and e.rankIndex ~= nil and not seen[e.rankIndex] then
			seen[e.rankIndex] = true
			out[#out + 1] = { key = e.rankIndex, label = e.rankName or tostring(e.rankIndex), order = e.rankIndex }
		elseif kind == "profession" then
			for _, p in ipairs(e.professions or {}) do
				local key = p.id or (p.name and lower(p.name))
				if key ~= nil and not seen[key] then
					seen[key] = true
					out[#out + 1] = { key = key, label = Model.ProfessionText({ name = p.name, id = p.id }) }
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.order and b.order then return a.order < b.order end
		return ns.Normalize.Less(a.label, b.label)
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Saved choices (char.ui)
---------------------------------------------------------------------------------------------------------------------
function Model:Save()
	local C = ns.Config
	if not C then return end
	C:Set("char.ui.columns", { unpack(self.columns) })
	C:Set("char.ui.sort", { key = self.sort.key, desc = self.sort.desc })
	C:Set("char.ui.byAccount", self.grouped)
end

function Model:Load()
	local C = ns.Config
	if not C then return end
	local cols = C:Get("char.ui.columns")
	if type(cols) == "table" and #cols > 0 then
		self:SetColumns(cols)
	end
	local sort = C:Get("char.ui.sort")
	if type(sort) == "table" and byId[sort.key] then self.sort = { key = sort.key, desc = sort.desc == true } end
	self.grouped = C:Get("char.ui.byAccount") ~= false
	self:Invalidate()
end

if ns.addon then ns.addon.RosterModel = Model end
