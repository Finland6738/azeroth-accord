-- SecurityZones: the four zone classes of the guild security (SPEC-26 §3.5, M21.2), built from the names the client itself
-- gives, so they work in every language with no table of names. Lua 5.1.
--
--   Classes     "c" capital, "n" starting zone, "i" instance, "w" open world (any other name, and an empty one).
--   Known zones the six capitals and the six starting zones by uiMapID (our own list of twelve numbers [verify on Forever],
--               SPEC-10 Q212): their client names (C_Map.GetMapInfo, fallback GetRealZoneText) are the zone names the
--               roster gives. An id that does not answer is skipped and counted (`missing`, `/accord debug`).
--   Instances   GetRealZoneText(mapID) of every row of GroupActivities, the instance the observer is in (GetInstanceInfo)
--               and the observer's saved instances.
--   Classify    the class of a roster zone name and, for a capital or starting zone, its index 1..12 (`zt`, SPEC-26 §4.2).
--               A name never seen is classified at its first meeting and remembered while the game runs. Nothing here is
--               saved: only the class minutes and the index of the most frequent known zone are (SEC-04).
local ADDON_NAME, ns = ...
ns = ns or {}
local Zones = {}
ns.SecurityZones, ns.modules = Zones, ns.modules or {}
ns.modules.SecurityZones = Zones

local type, pairs, ipairs = type, pairs, ipairs

-- Stormwind City, Ironforge, Darnassus, Orgrimmar, Thunder Bluff, Undercity (uiMapID, [verify on Forever]).
Zones.CAPITALS = { 1453, 1455, 1457, 1454, 1456, 1458 }
-- Dun Morogh, Elwynn Forest, Teldrassil, Durotar, Mulgore, Tirisfal Glades (uiMapID, [verify on Forever]).
Zones.STARTING = { 1426, 1429, 1438, 1411, 1412, 1420 }
Zones.CLASSES = { "c", "n", "w", "i" }   -- the order of the row fields zc, zn, zw, zi
Zones.MAX_CACHE = 2000                    -- names remembered at most (a guild of 1000 sees far fewer zones)

local known        -- trimmed name -> { class, index }
local cache        -- trimmed name -> { class, index } of names met in the roster
local cached = 0
Zones.stats = { missing = 0, instances = 0, built = 0 }

local function compat() return ns.Compat end

local function trim(s)
	if type(s) ~= "string" then return "" end
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The client's name of a uiMapID: C_Map.GetMapInfo first, GetRealZoneText of the same id as a fallback (Q212).
local function mapName(id)
	local C = compat()
	local name = C and C.MapName and C.MapName(id)
	if not name and C and C.MapZoneText then name = C.MapZoneText(id) end
	return name
end

-- Builds the known names. `nameOf(id)` gives the name of a uiMapID (the tests give their own; the client's by default);
-- `instances` is an optional list of instance names to add to those read from the client.
function Zones:Build(nameOf, instances)
	nameOf = nameOf or mapName
	known, cache, cached = {}, {}, 0
	local stats = Zones.stats
	stats.missing, stats.instances, stats.built = 0, 0, stats.built + 1
	local function add(list, class, base)
		for i, id in ipairs(list) do
			local name = trim(nameOf(id))
			if name ~= "" then
				if not known[name] then known[name] = { class, base + i } end
			else
				stats.missing = stats.missing + 1
			end
		end
	end
	add(Zones.CAPITALS, "c", 0)
	add(Zones.STARTING, "n", #Zones.CAPITALS)
	local function instance(name)
		name = trim(name)
		if name ~= "" and not known[name] then
			known[name] = { "i", 0 }
			stats.instances = stats.instances + 1
		end
	end
	local A = ns.GroupActivities
	if A and A.List and not instances then
		local ok, rows = pcall(A.List, A)
		for _, row in ipairs(ok and rows or {}) do
			local C = compat()
			instance(C and C.MapZoneText and C.MapZoneText(row.mapID))
		end
	end
	local C = compat()
	if C and not instances then
		local info = C.InstanceInfo and C.InstanceInfo()
		if info then instance(info.name) end
		local I = C.Instances
		if I and I.Count then
			for i = 1, I.Count() do
				local saved = I.Info(i)
				if saved then instance(saved.name) end
			end
		end
	end
	for _, name in ipairs(instances or {}) do instance(name) end
	return self
end

-- Adds the name of an instance met later (the observer entered one): its minutes count as play.
function Zones:AddInstance(name)
	if not known then self:Build() end
	name = trim(name)
	if name == "" or known[name] then return end
	known[name] = { "i", 0 }
	if cache[name] then cache[name] = nil cached = cached - 1 end
	Zones.stats.instances = Zones.stats.instances + 1
end

-- class ("c", "n", "w", "i"), index (1..12 for a capital or a starting zone, else 0) of a roster zone name.
function Zones:Classify(zone)
	if not known then self:Build() end
	local name = trim(zone)
	if name == "" then return "w", 0 end
	local hit = known[name] or cache[name]
	if hit then return hit[1], hit[2] end
	if cached >= Zones.MAX_CACHE then cache, cached = {}, 0 end
	cache[name] = { "w", 0 }
	cached = cached + 1
	return "w", 0
end

-- The client's name of the known zone of index 1..12 (for the tooltip of M21.5), or nil.
function Zones:NameOf(index)
	if not known then self:Build() end
	for name, hit in pairs(known) do
		if hit[2] == index and hit[1] ~= "i" then return name end
	end
	return nil
end

-- Forget the names (a new build at the next use).
function Zones:Reset() known, cache, cached = nil, nil, 0 end

if ns.addon then ns.addon.SecurityZones = Zones end
