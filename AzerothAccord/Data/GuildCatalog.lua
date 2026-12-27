-- GuildCatalog: the officers' choice to list the guild in the realm catalogue, the set `gcat` (M24.2; SPEC-25 §16.2,
-- CAT-01; ADR 0044; SPEC-10 Q270). Lua 5.1.
--
-- One record per guild, id "catalog" = { on = true | false, since = the realm day of the first time it was switched on
-- (YYYYMMDD) }, written and passed on only by the Guild Master and the officers (NET-12, `authorAny`, as `gprofile`), at
-- most GC.PER_HOUR revisions of an author an hour, at most GC.BYTES. It has a summary kind of its own (Net/Sync.lua
-- `gcat`), so a client that does not know the set ignores it and a guild that never switches it on pays nothing. It is
-- not a field of `gprofile`: a client up to 0.23 refuses a profile with a field it does not know (Q270).
--
-- The members read it to know whether they may answer an automatic request of a player without a guild (SPEC-25 §16.5,
-- built in M24.4); the officers' switch of the profile editor writes it (M24.6). This module sends nothing by itself.
--
--   GuildCatalog:Get() -> record | nil     GuildCatalog:On() -> the officers' choice, false without a record
--   GuildCatalog:Listed() -> true when the switch is on and the public profile is published
--   GuildCatalog:CanWrite()                GuildCatalog:Set(on) -> rec | nil, why
--   GuildCatalog.ValidRecord(rec)          GuildCatalog.Within(rec)
-- Switch: Features.On("catalog") (it needs `discovery`). Demo mode writes nothing.
-- Bus: GCATALOG_CHANGED() the record changed (a local write or one received).
local ADDON_NAME, ns = ...
ns = ns or {}
local GC = {}
ns.GuildCatalog, ns.modules = GC, ns.modules or {}
ns.modules.GuildCatalog = GC

local type, pairs, ipairs = type, pairs, ipairs
local floor = math.floor
local HOUR = 3600

GC.SET, GC.ID = "gcat", "catalog"
GC.BYTES = 128         -- Config.EstimateSize of the record (SPEC-25 §16.2); Net/Store.lua refuses a bigger one
GC.PER_HOUR = 10       -- revisions of one author an hour

local KNOWN = { id = true, author = true, rev = true, time = true, on = true, since = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

function GC.Enabled() return ns.Features ~= nil and ns.Features.On("catalog") end

-- A day as Compat.ServerDay gives it: YYYYMMDD.
local function isDay(v)
	if type(v) ~= "number" or v ~= floor(v) or v < 20000101 or v > 21001231 then return false end
	local month, day = floor(v / 100) % 100, v % 100
	return month >= 1 and month <= 12 and day >= 1 and day <= 31
end

ns.Store.Define("gcat", {   -- the officers' choice of the realm guild catalogue (M24.2, SPEC-25 §16.2):
	-- "catalog", one record { on, since }
	feature = "catalog",                       -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 128,                            -- GuildCatalog.BYTES
	authority = function() return true end,    -- written and passed on only by officers (NET-12, as gprofile)
	authorAny = true,                          -- the choice stays valid after its officer was demoted
	owner = function(rec) return GC.ValidRecord(rec) end,
	rate = function(rec) return GC.Within(rec) end,
})

-- The closed form of the record. A switch that is on says since when.
function GC.ValidRecord(rec)
	if type(rec) ~= "table" or rec.id ~= GC.ID then return false end
	for k in pairs(rec) do if not KNOWN[k] then return false end end
	if type(rec.on) ~= "boolean" then return false end
	if rec.since ~= nil and not isDay(rec.since) then return false end
	if rec.on and rec.since == nil then return false end
	return ns.Config.EstimateSize(rec) <= GC.BYTES
end

local rates, mine = {}, {}
function GC.Reset() rates, mine = {}, {} end

-- A revision written within the last hour counts against its author, at most PER_HOUR (as the profile, Q155).
function GC.Within(rec)
	local t, at = now(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= GC.PER_HOUR then
		rates[rec.author] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.author] = keep
	return true
end

-- The guild's record, or nil (none yet, or the switch `catalog` off).
function GC:Get()
	if not GC.Enabled() then return nil end
	local rec = store() and store():Get(GC.SET, GC.ID)
	if rec and GC.ValidRecord(rec) then return rec end
	return nil
end

function GC:On()
	local rec = self:Get()
	return rec ~= nil and rec.on == true
end

-- true when this guild answers an automatic request (SPEC-25 §16.5): the officers chose it and the profile is published.
-- Taking the profile back is enough to stop, without touching the record.
function GC:Listed()
	return self:On() and ns.GuildProfile ~= nil and ns.GuildProfile:IsPublished()
end

function GC:CanWrite()
	return GC.Enabled() and me() ~= nil and inGuild() and not demo() and officer()
end

local function mayWrite()
	if not GC.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	local t, keep = now(), {}
	for _, x in ipairs(mine) do if x > t - HOUR then keep[#keep + 1] = x end end
	mine = keep
	if #mine >= GC.PER_HOUR then return false, "rate" end
	return true
end

-- Writes the officers' choice. Returns the record (the one held when nothing changes), or nil and why: "off", "guild",
-- "demo", "authority", "rate", "invalid", "unpublished" (it is switched on only with the profile published, SPEC-25
-- §16.2), "none" (switching off what was never on), or what Store:Put says.
function GC:Set(on)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	if type(on) ~= "boolean" then return nil, "invalid" end
	if on and not (ns.GuildProfile and ns.GuildProfile:IsPublished()) then return nil, "unpublished" end
	local held = self:Get()
	if held and held.on == on then return held end
	if not held and not on then return nil, "none" end
	local since = held and held.since or compat().ServerDay()
	local rec, bad = store():Put(GC.SET, GC.ID, { on = on, since = since })
	if not rec then return nil, bad end
	mine[#mine + 1] = rec.time
	emit("GCATALOG_CHANGED")
	return rec
end

if ns.addon then
	ns.addon.GuildCatalog = GC
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, _, origin)
			if set == GC.SET and origin == "remote" then emit("GCATALOG_CHANGED") end
		end)
	end
end
