-- Discovered: the guilds this player discovered, kept on this computer (M20.5; SPEC-25 §9.3, DIS-08; SPEC-10 Q147,
-- Q168, Q173-Q180). Lua 5.1.
--
-- AzerothAccordPersonalDB.discovered (Config scope "personal", the Personal file of M19.1) =
--   [guild id] = { g = guild name, f = "Horde" | "Alliance", r = realm key, p = the public profile (the answer made safe),
--                  h = its fingerprint, at = when the guild last changed it, st = the statistics or nil,
--                  got = when it was last received, found = when it was first discovered, confirmed = the game gave the
--                  same guild name for the player asked, lc = the custom logo's code or nil, lh = its fingerprint (#401) }
--   The guild id is Discovery.GuildId: realm key, faction and the guild's name in lower case (Q150).
-- For the whole account, apart from the guild data: "Delete guild data" does not touch it, it is never in the personal
-- backup or an export, and it is never sent (DIS-08). Never the name of the player asked (Q147). At most MAX guilds: the
-- one received longest ago leaves. Every entry read from the file is made safe again (the closed list of the public
-- fields, the closed list of the statistics, the fingerprint computed again); an entry that is not valid is dropped.
-- A Personal file written by a newer Accord is read-only (Config:IsReadOnly("personal")): the list then lives in memory
-- for the session, starting from what the file holds.
--
--   Discovered:Find(name, faction) / :Get(id) -> entry or nil
--   Discovered:Put(entry) -> the entry kept (found kept from the first time), Discovered:Remove(id) -> true
--   Discovered:List([realm]) -> the entries of a realm (default: the character's), newest first
--   Discovered:Count(), Discovered.Clean(entry, id) -> a safe copy or nil
-- Bus: DISCOVERED_CHANGED(id) after an entry was added, renewed or removed.
local ADDON_NAME, ns = ...
ns = ns or {}
local Discovered = {}
ns.Discovered, ns.modules = Discovered, ns.modules or {}
ns.modules.Discovered = Discovered

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local floor = math.floor

Discovered.MAX = 100            -- guilds kept (SPEC-25 §9.3, Q147)
Discovered.STALE = 30 * 86400   -- an entry not renewed for 30 days has its age in the warning colour
Discovered.FACTIONS = { Horde = true, Alliance = true }

local state = { memory = nil, checked = false }
Discovered.state = state

local function compat() return ns.Compat end
local function emit(id) if ns.Bus then ns.Bus:Emit("DISCOVERED_CHANGED", id) end end

function Discovered.Enabled() return ns.Features ~= nil and ns.Features.On("discovery") end

local function isTime(v) return type(v) == "number" and v == floor(v) and v >= 0 end

-- A safe copy of an entry, or nil when it is not one: the guild's name and faction checked, the profile through the
-- closed list of Discovery.CleanProfile, the statistics through GuildStats.ForAnswer, the raid progress and the activity
-- numbers through their ForAnswer, the fingerprint computed again.
function Discovered.Clean(e, id)
	local D = ns.Discovery
	if type(e) ~= "table" or not D then return nil end
	local g = D.CleanName(e.g)
	if not g or not Discovered.FACTIONS[e.f] then return nil end
	local p = D.CleanProfile(e.p)
	if not p then return nil end
	local out = { g = g, f = e.f, p = p, h = ns.GuildProfile.Print(p) }
	out.r = type(e.r) == "string" and e.r ~= "" and e.r:lower() or nil
	if not out.r and type(id) == "string" then out.r = id:match("^(.-)|") end
	out.r = out.r or compat().Player.RealmKey():lower()
	out.st = ns.GuildStats and ns.GuildStats.ForAnswer(e.st) or nil
	out.rp = ns.RaidProgress and ns.RaidProgress.ForAnswer(e.rp) or nil      -- #399
	out.gs = ns.GuildActivity and ns.GuildActivity.ForAnswer(e.gs) or nil    -- #400
	out.at = isTime(e.at) and e.at or p.upd
	out.got = isTime(e.got) and e.got or 0
	out.found = isTime(e.found) and e.found or out.got
	out.confirmed = e.confirmed == true
	-- the custom logo (#401): the code as received (checked again in full when it is drawn) and its fingerprint
	local lc = ns.GuildLogo and ns.GuildLogo.Plausible(e.lc)
	if lc then out.lc, out.lh = lc, ns.GuildLogo.Print(lc) end
	return out
end

-- The id of an entry: realm key, faction and name in lower case.
function Discovered.IdOf(e)
	if type(e) ~= "table" or type(e.g) ~= "string" then return nil end
	return (e.r or compat().Player.RealmKey():lower()) .. "|" .. tostring(e.f or "?") .. "|" .. e.g:lower()
end

-- The table the entries live in: the Personal file, or the session's copy when that file is read-only (or not loaded).
local function root()
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) == "table" and not (Config.IsReadOnly and Config:IsReadOnly("personal")) then
		if type(personal.discovered) ~= "table" then personal.discovered = {} end
		state.memory = nil
		return personal.discovered
	end
	if not state.memory then
		state.memory = {}
		for id, e in pairs(type(personal) == "table" and type(personal.discovered) == "table" and personal.discovered or {}) do
			state.memory[id] = e
		end
	end
	return state.memory
end
Discovered.Root = root

-- Every entry made safe once per session (a file edited by hand, a field an older Accord did not know).
local function checked()
	local list = root()
	if state.checked == list then return list end
	local ids = {}
	for id in pairs(list) do ids[#ids + 1] = id end
	for _, id in ipairs(ids) do
		local clean = type(id) == "string" and Discovered.Clean(list[id], id) or nil
		if clean and Discovered.IdOf(clean) == id then list[id] = clean else list[id] = nil end
	end
	state.checked = list
	return list
end

function Discovered:Get(id) return type(id) == "string" and checked()[id] or nil end

function Discovered:Find(name, faction)
	local D = ns.Discovery
	local id = D and D.GuildId(name, faction or compat().Player.Faction())
	return id and self:Get(id) or nil
end

function Discovered:Count()
	local n = 0
	for _ in pairs(checked()) do n = n + 1 end
	return n
end

-- Keeps `entry` ({ g, f, p, h, at, st, got, confirmed }): the first discovery's date stays; the oldest entry leaves when
-- the list is full. An answer the game did not confirm (a request by name) never replaces a confirmed copy (review
-- APP-02: it could name any guild); `confirmed` comes only from the request that brought the entry. Returns the entry
-- kept (the confirmed copy, in that case), or nil when it is not valid.
function Discovered:Put(entry)
	local list = checked()
	local clean = Discovered.Clean(entry)
	if not clean then return nil end
	local id = Discovered.IdOf(clean)
	local old = list[id]
	if old then
		if old.confirmed and not clean.confirmed then return old end
		clean.found = old.found or clean.found
	else
		local n, oldestId, oldestAt = 0, nil, nil
		for k, e in pairs(list) do
			n = n + 1
			if not oldestAt or (e.got or 0) < oldestAt then oldestId, oldestAt = k, e.got or 0 end
		end
		if n >= Discovered.MAX and oldestId then list[oldestId] = nil end
	end
	list[id] = clean
	emit(id)
	return clean
end

function Discovered:Remove(id)
	local list = checked()
	if not (type(id) == "string" and list[id]) then return false end
	list[id] = nil
	emit(id)
	return true
end

-- The entries of `realm` (a realm key; default the character's), each with its `id`, newest first.
function Discovered:List(realm)
	realm = (realm or compat().Player.RealmKey()):lower()
	local out = {}
	for id, e in pairs(checked()) do
		if e.r == realm then
			local row = { id = id }
			for k, v in pairs(e) do row[k] = v end
			out[#out + 1] = row
		end
	end
	table.sort(out, function(a, b)
		if (a.got or 0) ~= (b.got or 0) then return (a.got or 0) > (b.got or 0) end
		return a.id < b.id
	end)
	return out
end

-- Forgets the session's state (a new Config load in the tests).
function Discovered:Reset() state.memory, state.checked = nil, false end

if ns.addon then
	ns.addon.Discovered = Discovered
	if ns.Bus then ns.Bus:On("CONFIG_LOADED", function() Discovered:Reset() end) end
end
