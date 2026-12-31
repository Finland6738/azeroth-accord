-- FDCP: the provider of Finland Dragon Credit Points, the guild's loot and raid addon of the same author (M10.2 levels,
-- M11.7 reading; ADR 0022; SPEC-10 Q10). Lua 5.1.
--
-- FDCP publishes one read-only, versioned table, `FinlandDragonCreditPointsAPI` (FDCP's ADR 0009 and its wiki page
-- "API for Other Addons"). Accord reads FDCP ONLY through that table: never FDCP's SavedVariables, never its private
-- namespace, and it never writes anything of FDCP.
--
-- Levels (ADR 0022): 1 when the table is there and its API_VERSION is the one Accord knows (FDCP.API_VERSION); 0 when
-- FDCP is loaded but the table is missing or has another version (Accord only detects it and offers to open it); nil when
-- FDCP is not on this client. Data/Integrations.lua asks FDCP.API() for the level of the "fdcp" entry.
--
-- Reading (M11.7). Every getter calls the API protected and returns a NEW plain table of the fields Accord knows, checked
-- for their type; anything else (a field FDCP adds later, a wrong type) is dropped. Every field is read protected and every
-- text loses its "|" (the game's escape character), so nothing of FDCP can colour or link what Accord shows. `nil` means "not on this client"
-- (no API, not ready, the getter has nothing, or it failed), never "empty". FDCP never exposes attendance, and Accord
-- keeps none of what it reads: nothing is saved or sent.
--   FDCP.Ready()            true once FDCP has read the guild roster
--   FDCP.Version()          FDCP's own version text
--   FDCP.Source()           "LEDGER" (an officer's client: the guild's ledger) | "SNAPSHOT" (a member's client: the
--                           credits table an officer sent) | nil
--   FDCP.Season()           { id, name, state = "OPEN" | "CLOSED", updated, asOf }
--   FDCP.Pool()             { { name, faction, class, role, ms1, ms2, os, status, alts, twin } } sorted by name; a member's
--                           client has no ms2, os or twin (FDCP's snapshot does not carry them)
--   FDCP.Member(name)       one pool entry; an alt gives its main with viaAlt = true
--   FDCP.Entry(name)        the pool entry in the shape of the season roster's provider (Data/Season.lua): { name,
--                           class, role, ms1 = { name, text, role }, ms2, os } through Composition.FromPool, also for an
--                           inactive main (SPEC-14: both providers answer the same functions; RAID-03)
--   FDCP.Credits(name)      { name, credits, place, of, faction, viaAlt }: place in the loot queue, nil for an inactive main
--   FDCP.Night()            { date, instanceID, instance, size, difficulty, faction, raid = { names }, bench = { names } };
--                           nil on a member's client (FDCP gives members no nights)
--   FDCP.Rules()            { source = "GUILD" | "DEFAULT", preset, custom, metric, startCredits, awardMode, lateJoin,
--                           costs = { [category] = { [3|4|5] = n | "council" } }, responseMultiplier = { MS, OS, TMOG },
--                           bench = { effect, amount }, penalties = { absence, cheat } }; DEFAULT on a member's client
--                           (the Patto preset's defaults: a member's client has no copy of the guild's rules)
--
-- Callbacks (M11.7). FDCP:Update() registers one Accord function for each FDCP event (READY, SEASON_CHANGED,
-- POOL_CHANGED, CREDITS_CHANGED, NIGHT_CHANGED, RULES_CHANGED) only while the guild chose FDCP as a source and level 1
-- holds, and unregisters it as soon as that stops (the source changed away from FDCP, another API version after a
-- reload). It runs on INTEGRATIONS_CHANGED and SOURCES_CHANGED. Each FDCP event becomes Bus FDCP_CHANGED(event); a
-- READY that happened before Accord registered is passed on once at registration.
--
-- Switch: while Core/Features.lua "season" is off (M10; it is on with "raid" too), no callback is ever registered,
-- nothing asks FDCP for anything and /accord debug has no FDCP section. With "season" on and "raid" off only the season
-- roster counts: the callbacks are registered when the guild chose FDCP for "raid" (the loot source is an M11 choice).
--
-- Opening FDCP (level 0 and 1): FDCP.Open() runs FDCP's own /fdcp command, as typing it would; false when there is none.
local ADDON_NAME, ns = ...
ns = ns or {}
local FDCP = {}
ns.FDCP, ns.modules = FDCP, ns.modules or {}
ns.modules.FDCP = FDCP

local type, pcall, ipairs, pairs, tostring, sort = type, pcall, ipairs, pairs, tostring, table.sort

FDCP.ID = "fdcp"
FDCP.FOLDER = "FinlandDragonCreditPoints"
FDCP.GLOBAL = "FinlandDragonCreditPointsAPI"
FDCP.API_VERSION = 1        -- the only version this Accord reads; any other one falls back to level 0
FDCP.COMMAND = "/fdcp"
FDCP.EVENTS = { "READY", "SEASON_CHANGED", "POOL_CHANGED", "CREDITS_CHANGED", "NIGHT_CHANGED", "RULES_CHANGED" }
FDCP.MAX_LIST = 1000        -- a guild has at most 1000 members: longer lists are cut
FDCP.MAX_TEXT = 64

-- A text of FDCP without "|"; nil when nothing is left.
local function clean(v)
	v = v:gsub("|", "")
	if v == "" then return nil end
	return v
end

local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function lookup(t, k) return t[k] end

-- The value of a field of the table, read protected (the table may have an __index that raises).
local function field(t, k)
	local ok, v = pcall(lookup, t, k)
	if ok then return v end
	return nil
end

-- The API table when Accord may read it, else nil plus the reason: "absent" (no table) or "version" (another version;
-- the version seen, when it is a number or a short text, as the third result).
function FDCP.API()
	local api = field(_G, FDCP.GLOBAL)
	if type(api) ~= "table" then return nil, "absent" end
	local v = field(api, "API_VERSION")
	if v ~= FDCP.API_VERSION then
		if type(v) == "string" and #v <= 16 then v = clean(v)
		elseif type(v) ~= "number" then v = nil end
		return nil, "version", v
	end
	return api
end

-- Calls API function `name` (dot style) protected. Returns its first two results, or nil when there is no API of the
-- known version, no such function, or it raised.
local function call(name, ...)
	local api = FDCP.API()
	if not api then return nil end
	local fn = field(api, name)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return a, b
end
FDCP.Call = call

---------------------------------------------------------------------------------------------------------------------
-- Checked copies
---------------------------------------------------------------------------------------------------------------------
local function text(v, max)
	if type(v) ~= "string" or #v > (max or FDCP.MAX_TEXT) then return nil end
	return clean(v)
end

local function number(v)
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
	return v
end

local function oneOf(v, allowed)
	if type(v) == "string" and allowed[v] then return v end
	return nil
end

-- A player's name as Accord's roster has it (FDCP writes "Anna-Bell-Forever" or "Anna Bell-Forever" without realms, ADR 0064).
local function player(v)
	v = text(v)
	return v and ns.Compat.ShownName(v)
end

local function names(v)
	if type(v) ~= "table" then return nil end
	local out = {}
	for _, x in ipairs(v) do
		local s = player(x)
		if s then out[#out + 1] = s end
		if #out >= FDCP.MAX_LIST then break end
	end
	return out
end

local STATUS = { ACTIVE = true, TRIAL = true, INACTIVE = true }
local STATE = { OPEN = true, CLOSED = true }
local SOURCE = { LEDGER = true, SNAPSHOT = true }
local RULES_SOURCE = { GUILD = true, DEFAULT = true }

-- The days a member declared ("MON".."SUN"; FDCP gives them on an officer's client): the list, or nil without one.
local function days(v)
	if type(v) ~= "table" then return nil end
	local out = {}
	for i = 1, 7 do
		local d = text(field(v, i), 3)
		if d then out[#out + 1] = d end
	end
	return out[1] and out or nil
end

local function poolEntry(e)
	if type(e) ~= "table" then return nil end
	local function f(k) return field(e, k) end
	local name = player(f("name"))
	if not name then return nil end
	return {
		name = name, faction = text(f("faction")), class = text(f("class")), role = text(f("role")),
		ms1 = number(f("ms1")), ms2 = number(f("ms2")), os = number(f("os")),
		status = oneOf(f("status"), STATUS) or "ACTIVE",
		alts = names(f("alts")) or {}, twin = player(f("twin")), viaAlt = f("viaAlt") == true or nil,
		avail = days(f("avail")),
	}
end

local function creditEntry(c)
	if type(c) ~= "table" then return nil end
	local function f(k) return field(c, k) end
	local name, credits = player(f("name")), number(f("credits"))
	if not name or not credits then return nil end
	return { name = name, credits = credits, place = number(f("place")), of = number(f("of")), faction = text(f("faction")),
		viaAlt = f("viaAlt") == true }
end

---------------------------------------------------------------------------------------------------------------------
-- Getters
---------------------------------------------------------------------------------------------------------------------
function FDCP.Ready() return call("IsReady") == true end

function FDCP.Version()
	local v = call("GetVersion")
	return text(v, 40)
end

function FDCP.Source()
	return oneOf(call("GetSource"), SOURCE)
end

function FDCP.Season()
	local s = call("GetSeason")
	if type(s) ~= "table" then return nil end
	local function f(k) return field(s, k) end
	return { id = text(f("id")) or number(f("id")), name = text(f("name")), state = oneOf(f("state"), STATE),
		updated = text(f("updated")) or number(f("updated")), asOf = number(f("asOf")) }
end

-- The pool only when FDCP has a source of data: its empty list for "no data yet" is not an empty pool.
function FDCP.Pool()
	if not FDCP.Source() then return nil end
	local list = call("GetPool")
	if type(list) ~= "table" then return nil end
	local out = {}
	for _, e in ipairs(list) do
		local entry = poolEntry(e)
		if entry then out[#out + 1] = entry end
		if #out >= FDCP.MAX_LIST then break end
	end
	sort(out, function(a, b) return a.name < b.name end)
	return out
end

function FDCP.Member(name)
	if not text(name) then return nil end
	return poolEntry(call("GetMember", name))
end

-- The pool entry of `name` as the season roster's provider gives it (Calendar:SuggestRole reads ms1.role, ms2.role).
function FDCP.Entry(name)
	local e = FDCP.Member(name)
	if not e or not (ns.Composition and ns.Composition.FromPool) then return nil end
	local copy = {}
	for k, v in pairs(e) do copy[k] = v end
	copy.status = "ACTIVE"   -- FromPool leaves inactive mains out; a role is still a role
	local rows = ns.Composition.FromPool({ copy })
	return rows[1]
end

function FDCP.Credits(name)
	if not text(name) then return nil end
	return creditEntry(call("GetCredits", name))
end

function FDCP.CreditList()
	if not FDCP.Source() then return nil end
	local list = call("GetCreditList")
	if type(list) ~= "table" then return nil end
	local out = {}
	for _, c in ipairs(list) do
		local entry = creditEntry(c)
		if entry then out[#out + 1] = entry end
		if #out >= FDCP.MAX_LIST then break end
	end
	return out
end

-- Only who is in the raid and who is on the bench: FDCP keeps the absent list (attendance) for its officers.
function FDCP.Night()
	local n = call("GetNight")
	if type(n) ~= "table" then return nil end
	local function f(k) return field(n, k) end
	return {
		date = text(f("date")) or number(f("date")), instanceID = number(f("instanceID")), instance = text(f("instance")),
		size = number(f("size")), difficulty = text(f("difficulty")) or number(f("difficulty")), faction = text(f("faction")),
		raid = names(f("raid")) or {}, bench = names(f("bench")) or {},
	}
end

local function cell(v)
	if v == "council" then return v end
	return number(v)
end

function FDCP.Rules()
	local r = call("GetRules")
	if type(r) ~= "table" then return nil end
	local function f(k) return field(r, k) end
	-- a table field as a reader of its own fields, or nil when it is not a table
	local function sub(k)
		local t = f(k)
		if type(t) ~= "table" then return nil end
		return function(name) return field(t, name) end
	end
	local costs = {}
	local rows = f("costs")
	if type(rows) == "table" then
		for key, row in pairs(rows) do
			local category = text(key, 24)
			if category and type(row) == "table" then
				local out = {}
				for _, q in ipairs({ 3, 4, 5 }) do out[q] = cell(field(row, q)) end
				costs[category] = out
			end
		end
	end
	local rm = sub("responseMultiplier") or function() return nil end
	local bench, pen = sub("bench"), sub("penalties")
	return {
		source = oneOf(f("source"), RULES_SOURCE) or "DEFAULT", preset = text(f("preset"), 24), custom = f("custom") == true,
		metric = text(f("metric"), 24), startCredits = number(f("startCredits")), awardMode = text(f("awardMode"), 24),
		lateJoin = text(f("lateJoin"), 24), costs = costs,
		responseMultiplier = { MS = number(rm("MS")), OS = number(rm("OS")), TMOG = number(rm("TMOG")) },
		bench = bench and { effect = text(bench("effect"), 24), amount = number(bench("amount")) } or nil,
		penalties = pen and { absence = number(pen("absence")), cheat = number(pen("cheat")) } or nil,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Callbacks
---------------------------------------------------------------------------------------------------------------------
FDCP.watching = nil            -- the API table the callbacks are registered with, or nil
FDCP.stats = { events = 0, registered = 0, unregistered = 0 }

-- The one function Accord registers for every FDCP event (FDCP calls it as fn(event), protected).
local function onEvent(event)
	if type(event) ~= "string" then return end
	FDCP.stats.events = FDCP.stats.events + 1
	emit("FDCP_CHANGED", event)
end
FDCP.OnEvent = onEvent

-- True when the callbacks should be registered: the feature's switch on, level 1 and FDCP chosen as a source by the guild.
function FDCP.Wanted()
	if not (ns.Features and ns.Features.On("season")) then return false end
	local I = ns.Integrations
	if not (I ~= nil and I:Level(FDCP.ID) == 1) then return false end
	if ns.Features.On("raid") then return I:Uses(FDCP.ID) end
	return I:Source("raid") == FDCP.ID
end

function FDCP:Unwatch()
	local api = self.watching
	if not api then return false end
	self.watching = nil
	local unregister = field(api, "UnregisterCallback")
	if type(unregister) == "function" then
		for _, event in ipairs(FDCP.EVENTS) do
			if pcall(unregister, event, onEvent) then self.stats.unregistered = self.stats.unregistered + 1 end
		end
	end
	return true
end

function FDCP:Watch()
	local api = FDCP.API()
	if not api then return false end
	if self.watching == api then return true end
	if self.watching then self:Unwatch() end
	local register = field(api, "RegisterCallback")
	if type(register) ~= "function" then return false end
	for _, event in ipairs(FDCP.EVENTS) do
		if pcall(register, event, onEvent) then self.stats.registered = self.stats.registered + 1 end
	end
	self.watching = api
	-- FDCP fires READY only on a change after the registration: a READY that already happened is passed on now
	if FDCP.Ready() then emit("FDCP_CHANGED", "READY") end
	return true
end

-- Registers or unregisters the callbacks as FDCP.Wanted() says. Returns true while they are registered.
function FDCP:Update()
	if FDCP.Wanted() then return self:Watch() end
	self:Unwatch()
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Opening FDCP
---------------------------------------------------------------------------------------------------------------------
function FDCP.Open()
	local handler = ns.Compat and ns.Compat.SlashHandler and ns.Compat.SlashHandler(FDCP.COMMAND)
	if not handler then return false end
	return (pcall(handler, ""))
end

function FDCP.DebugLines()
	return { ("FDCP: callbacks %s, %d registered, %d unregistered, %d events"):format(FDCP.watching and "on" or "off",
		FDCP.stats.registered, FDCP.stats.unregistered, FDCP.stats.events) }
end

if ns.addon then
	ns.addon.FDCP = FDCP
	if ns.Bus then
		ns.Bus:On("INTEGRATIONS_CHANGED", function() FDCP:Update() end)
		ns.Bus:On("SOURCES_CHANGED", function() FDCP:Update() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.Features.On("season") and ns.addon.AddDebugSection then ns.addon:AddDebugSection("FDCP", FDCP.DebugLines) end
		end)
	end
end
