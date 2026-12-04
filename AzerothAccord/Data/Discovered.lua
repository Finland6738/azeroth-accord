-- Discovered: the guilds this player discovered, kept on this computer (M20.5; SPEC-25 §9.3, DIS-08; SPEC-10 Q147,
-- Q168, Q173-Q180). Lua 5.1.
--
-- AzerothAccordPersonalDB.discovered (Config scope "personal", the Personal file of M19.1) =
--   [guild id] = { g = guild name, f = "Horde" | "Alliance", r = realm key, p = the public profile (the answer made safe),
--                  h = its fingerprint, at = when the guild last changed it, st = the statistics or nil,
--                  got = when it was last received, found = when it was first discovered, confirmed = the game gave the
--                  same guild name for the player asked, lc = the custom logo's code or nil, lh = its fingerprint (#401),
--                  lg = the fingerprint of the logo the last answer named (M24.5: a copy without it can be loaded),
--                  cat = true when it arrived on its own from the realm catalogue, asked = when an automatic request
--                  last asked for it (M24, SPEC-25 §16.4, §16.6) }
--   or a note without a profile, { g, f, r, asked, hidden }: a guild asked that did not answer (it sleeps SLEEP from
--   `asked`; the note leaves after that) or one the player took out (`hidden`: it does not come back on its own). A note
--   is no discovered guild: Get, Find, List and Count never give it.
--   The guild id is Discovery.GuildId: realm key, faction and the guild's name in lower case (Q150).
-- For the whole account, apart from the guild data: "Delete guild data" does not touch it, it is never in the personal
-- backup or an export, and it is never sent (DIS-08). Never the name of the player asked (Q147). At most MAX guilds, the
-- one received longest ago leaving, while the switch `catalog` is off; with it on there is no limit and no expiry
-- (CAT-06). Every entry read from the file is made safe again (the closed list of the public
-- fields, the closed list of the statistics, the fingerprint computed again); an entry that is not valid is dropped.
-- A Personal file written by a newer Accord is read-only (Config:IsReadOnly("personal")): the list then lives in memory
-- for the session, starting from what the file holds.
--
--   Discovered:Find(name, faction) / :Get(id) -> entry or nil
--   Discovered:Note(name, faction) -> what is held, an entry or a note, or nil
--   Discovered:Asked(name, faction[, time]) -> the entry or note with its new `asked`, or nil
--   Discovered:Put(entry[, byHand]) -> the entry kept (found, asked and cat kept from before); byHand: the player asked
--   for it, so a guild taken out comes back
--   Discovered:Remove(id) -> true: with `catalog` on the guild leaves a `hidden` note (M24.5), off it is deleted
--   Discovered:Look() -> when Find a guild was looked at last (0: never), and records now as the latest look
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

Discovered.MAX = 100            -- guilds kept (SPEC-25 §9.3, Q147) while the switch `catalog` is off (CAT-06)
Discovered.SLEEP = 86400        -- a guild asked automatically is not asked again for this long (SPEC-25 §16.4)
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
-- numbers through their ForAnswer, the fingerprint computed again. Without a profile it is a note (the head of the file),
-- kept only when it says something (`asked`, `hidden`); a hidden guild is always a note.
function Discovered.Clean(e, id)
	local D = ns.Discovery
	if type(e) ~= "table" or not D then return nil end
	local g = D.CleanName(e.g)
	if not g or not Discovered.FACTIONS[e.f] then return nil end
	local r = type(e.r) == "string" and e.r ~= "" and e.r:lower() or nil
	if not r and type(id) == "string" then r = id:match("^(.-)|") end
	r = r or compat().Player.RealmKey():lower()
	local asked = isTime(e.asked) and e.asked or nil
	if e.p == nil or e.hidden == true then
		if not (asked or e.hidden == true) then return nil end
		return { g = g, f = e.f, r = r, asked = asked, hidden = e.hidden == true or nil }
	end
	local p = D.CleanProfile(e.p)
	if not p then return nil end
	local out = { g = g, f = e.f, r = r, p = p, h = ns.GuildProfile.Print(p), asked = asked }
	out.cat = e.cat == true or nil
	out.st = ns.GuildStats and ns.GuildStats.ForAnswer(e.st) or nil
	out.rp = ns.RaidProgress and ns.RaidProgress.ForAnswer(e.rp) or nil      -- #399
	out.gs = ns.GuildActivity and ns.GuildActivity.ForAnswer(e.gs) or nil    -- #400
	out.at = isTime(e.at) and e.at or p.upd
	out.got = isTime(e.got) and e.got or 0
	out.found = isTime(e.found) and e.found or out.got
	out.confirmed = e.confirmed == true
	-- the logo the last answer named (M24.5): a fingerprint, 8 hexadecimal digits
	out.lg = type(e.lg) == "string" and e.lg:match("^%x%x%x%x%x%x%x%x$") or nil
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

-- A note that only recorded a request, and whose sleep is over, says nothing any more.
local function spent(e) return e.p == nil and not e.hidden and (e.asked or 0) <= compat().ServerTime() - Discovered.SLEEP end

-- Every entry made safe once per session (a file edited by hand, a field an older Accord did not know).
local function checked()
	local list = root()
	if state.checked == list then return list end
	local ids = {}
	for id in pairs(list) do ids[#ids + 1] = id end
	for _, id in ipairs(ids) do
		local clean = type(id) == "string" and Discovered.Clean(list[id], id) or nil
		if clean and Discovered.IdOf(clean) == id and not spent(clean) then list[id] = clean else list[id] = nil end
	end
	state.checked = list
	return list
end

function Discovered:Get(id)
	local e = type(id) == "string" and checked()[id] or nil
	return e and e.p and e or nil
end

local function idFor(name, faction)
	local D = ns.Discovery
	return D and D.GuildId(name, faction or compat().Player.Faction())
end

function Discovered:Find(name, faction)
	local id = idFor(name, faction)
	return id and self:Get(id) or nil
end

function Discovered:Note(name, faction)
	local id = idFor(name, faction)
	return id and checked()[id] or nil
end

-- Records that an automatic request asked for this guild: its sleep starts here, answered or not.
function Discovered:Asked(name, faction, t)
	faction = faction or compat().Player.Faction()
	local id = idFor(name, faction)
	if not id then return nil end
	t = t or compat().ServerTime()
	if not isTime(t) then return nil end
	local list = checked()
	local e = list[id]
	if e then
		e.asked = t
		return e
	end
	local note = Discovered.Clean({ g = name, f = faction, asked = t })
	if not note or Discovered.IdOf(note) ~= id then return nil end
	list[id] = note
	return note
end

function Discovered:Count()
	local n = 0
	for _, e in pairs(checked()) do
		if e.p then n = n + 1 end
	end
	return n
end

-- Keeps `entry` ({ g, f, p, h, at, st, got, confirmed, cat }): the first discovery's date, the last automatic request and
-- the mark of the catalogue stay; the oldest entry leaves when the list is full (only with `catalog` off). A guild the
-- player took out never comes back on its own (an entry with `cat`); an answer asked by hand brings it back, also when
-- it carries the mark of the catalogue (`byHand`). An answer
-- the game did not confirm (a request by name) never replaces a confirmed copy (review APP-02: it could name any guild);
-- `confirmed` comes only from the request that brought the entry. Returns the entry kept (the confirmed copy, in that
-- case), or nil when it is not valid.
function Discovered:Put(entry, byHand)
	local list = checked()
	local clean = Discovered.Clean(entry)
	if not (clean and clean.p) then return nil end
	local id = Discovered.IdOf(clean)
	local old = list[id]
	if old and old.hidden and clean.cat and not byHand then return nil end
	if old and old.p then
		if old.confirmed and not clean.confirmed then return old end
		clean.found = old.found or clean.found
		clean.cat = clean.cat or old.cat
	elseif not (ns.Features and ns.Features.On("catalog")) then
		local n, oldestId, oldestAt = 0, nil, nil
		for k, e in pairs(list) do
			if e.p then
				n = n + 1
				if not oldestAt or (e.got or 0) < oldestAt then oldestId, oldestAt = k, e.got or 0 end
			end
		end
		if n >= Discovered.MAX and oldestId then list[oldestId] = nil end
	end
	if old then clean.asked = clean.asked or old.asked end
	list[id] = clean
	emit(id)
	return clean
end

-- With the realm catalogue on, a note stays in its place: the guild does not come back on its own (SPEC-25 §16.6).
function Discovered:Remove(id)
	local list = checked()
	local e = type(id) == "string" and list[id] or nil
	if not (e and e.p) then return false end
	if ns.Features and ns.Features.On("catalog") then
		list[id] = { g = e.g, f = e.f, r = e.r, asked = e.asked, hidden = true }
	else
		list[id] = nil
	end
	emit(id)
	return true
end

-- When the player looked at the list last (server time, 0 when never), recording now as the latest look: the page says
-- how many guilds arrived on their own since then (Q278).
function Discovered:Look()
	local personal = ns.Config and ns.Config.db and ns.Config.db.personal
	local writable = type(personal) == "table" and not (ns.Config.IsReadOnly and ns.Config:IsReadOnly("personal"))
	local last = state.seen
	if type(personal) == "table" and last == nil then last = personal.discoveredSeen end
	local t = floor(compat().ServerTime())
	if writable then personal.discoveredSeen, state.seen = t, nil else state.seen = t end
	return isTime(last) and last or 0
end

-- The entries of `realm` (a realm key; default the character's), each with its `id`, newest first.
function Discovered:List(realm)
	realm = (realm or compat().Player.RealmKey()):lower()
	local out = {}
	for id, e in pairs(checked()) do
		if e.p and e.r == realm then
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
function Discovered:Reset() state.memory, state.checked, state.seen = nil, false, nil end

if ns.addon then
	ns.addon.Discovered = Discovered
	if ns.Bus then ns.Bus:On("CONFIG_LOADED", function() Discovered:Reset() end) end
end
