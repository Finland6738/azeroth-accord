-- GuildActivity: the guild's activity numbers for its public profile, the part Numbers (#400; SPEC-25 §3.7; SPEC-10
-- Q249). Lua 5.1.
--
-- Each character with Accord counts what it does itself, from the game's events, and keeps the counts in ONE record of
-- the set `gstats` (id = its GUID, written only by it), synced inside the guild like every set, with a summary kind of
-- its own (`gt`, Net/Sync.lua). Only numbers: five counters, their totals since the character started counting and the
-- last seven days, one bucket a day. Never a name, a zone, a time of day or a group.
--
--   counter  what counts                                                                     [verify on Forever]
--   dn       a dungeon run: a visit to a party instance with at least one boss killed, once per visit
--   bg       a battleground won (GetBattlefieldWinner = the character's faction), once per visit
--   pk       enemy players killed in the open world: the growth of the lifetime honorable kills
--            (GetPVPLifetimeStats, PLAYER_PVP_KILLS_CHANGED) while outside a battleground
--   qt       a quest turned in (QUEST_TURNED_IN)
--   gr       a group with at least one player outside the guild, once per group (until the character leaves it)
--
--   record   { s = the first day counted, d = the day of the newest bucket, t = "5 totals", w = "7 x 5 counts" }   (days
--            since RaidProgress.DAY0; t and w are integers joined by commas, the smallest form on the wire; w holds day
--            d first, then d-1 ... d-6, five counters each)
--
-- Every counter of a day is capped (CAP: a bigger number is not a day of play), a total at CAP x the days counted. Who
-- answers a request from outside the guild (Net/Discovery.lua) sums the records of the characters in the guild roster:
-- `gs` = { w = { 5 sums of the last 7 days }, t = { 5 sums of the totals }, n = the accounts that counted, s = the first
-- day }. The answer says "from N members with Accord, since <day>" (#400: never hide a number, always say where from).
-- A record is written at most every WRITE_EVERY seconds, never in combat or during a boss, and at logout.
--
--   GuildActivity.Enabled()                  the switch `discovery` (Core/Features.lua)
--   GuildActivity.ValidRecord(rec, s), GuildActivity.Expired(rec, t)       the set's rules (Net/Store.lua)
--   GuildActivity.Pack(fields), .Unpack(rec) pure: the lists <-> the record's texts
--   GuildActivity.Roll(rec, day)             pure: the record moved to `day` (old buckets dropped)
--   GuildActivity.Add(rec, key, n, day)      pure: the record with `n` more of counter `key` on `day`
--   GuildActivity.Sum(records, day, inGuild, accountOf)   pure: the answer's `gs`, or nil
--   GuildActivity:Count(key [, n]), :Flush([force]), :Current(), GuildActivity.ForAnswer(gs)
--   GuildActivity:OnQuest(), :OnEncounter(id, success), :OnBattlefield(), :OnPvPKills(), :OnGroup(), :OnWorld()
local ADDON_NAME, ns = ...
ns = ns or {}
local GA = {}
ns.GuildActivity, ns.modules = GA, ns.modules or {}
ns.modules.GuildActivity = GA

local type, pairs, ipairs, tostring, tonumber, floor, min, max = type, pairs, ipairs, tostring, tonumber, math.floor,
	math.min, math.max
local DAY = 86400

GA.SET = "gstats"
GA.KEYS = { "dn", "bg", "pk", "qt", "gr" }
GA.COUNT = #GA.KEYS
GA.DAYS = 7
GA.CAP = { dn = 30, bg = 50, pk = 500, qt = 300, gr = 60 }   -- the most of one counter in one day
GA.MAX_TOTAL = 10000000
GA.WRITE_EVERY = 1800          -- seconds between two writes of the record (and at logout)
GA.CACHE = 3600                -- seconds a computed sum is reused
GA.KEEP_DAYS = 60              -- a record not written for this long leaves (Net/Store.lua `expires`)
GA.BYTES = 384                 -- Config.EstimateSize of a record at its largest (measured in Tests/test_guild_activity.lua)
local INDEX = {}
for i, k in ipairs(GA.KEYS) do INDEX[k] = i end
GA.INDEX = INDEX
local FIELDS = { id = true, author = true, rev = true, time = true, s = true, d = true, t = true, w = true }

local function compat() return ns.Compat end
local function store() return ns.Store end
local function me() return compat() and compat().Player.GUID() or nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function isInt(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function dayOf(t) return floor(((t or 0) - 1704067200) / DAY) end   -- RaidProgress.DAY0
local function today() return dayOf(compat().ServerTime()) end
GA.DayOf = dayOf

function GA.Enabled() return ns.Features ~= nil and ns.Features.On("discovery") end

---------------------------------------------------------------------------------------------------------------------
-- The record (pure)
---------------------------------------------------------------------------------------------------------------------
local function zeros(n) local t = {} for i = 1, n do t[i] = 0 end return t end

-- A new record's fields, counting from `day`.
function GA.New(day) return { s = day, d = day, t = zeros(GA.COUNT), w = zeros(GA.COUNT * GA.DAYS) } end

-- `rec`'s fields moved to `day`: the buckets shift by the days passed; a day before `d` changes nothing. A NEW table.
function GA.Roll(rec, day)
	local out = { s = rec.s, d = rec.d, t = {}, w = {} }
	for i = 1, GA.COUNT do out.t[i] = rec.t[i] end
	local shift = day > rec.d and (day - rec.d) or 0
	for i = 1, GA.COUNT * GA.DAYS do
		local from = i - shift * GA.COUNT
		out.w[i] = from >= 1 and rec.w[from] or 0
	end
	out.d = max(rec.d, day)
	return out
end

-- `rec`'s fields with `n` more of counter `key` on `day` (the day's cap kept). A NEW table; the same when nothing fits.
function GA.Add(rec, key, n, day)
	local i = INDEX[key]
	n = floor(tonumber(n) or 0)
	local out = GA.Roll(rec, day)
	if not i or n <= 0 or day < out.d - (GA.DAYS - 1) then return out end
	local slot = (out.d - day) * GA.COUNT + i
	local room = GA.CAP[key] - out.w[slot]
	n = min(n, max(0, room))
	out.w[slot] = out.w[slot] + n
	out.t[i] = min(GA.MAX_TOTAL, out.t[i] + n)
	return out
end

-- A list of integers as the record's text ("3,0,12") and back; Decode gives nil unless the text has exactly `n`
-- non-negative integers in their canonical form.
local concat = table.concat
function GA.Encode(list) local out = {} for i, v in ipairs(list) do out[i] = tostring(floor(v)) end return concat(out, ",") end
function GA.Decode(text, n)
	if type(text) ~= "string" or #text > n * 9 then return nil end
	local out = {}
	for part in (text .. ","):gmatch("([^,]*),") do
		if not part:match("^%d+$") or (#part > 1 and part:sub(1, 1) == "0") then return nil end
		out[#out + 1] = tonumber(part)
	end
	if #out ~= n then return nil end
	return out
end

-- The record's fields from the lists, and the lists from a record (nil when its texts are not the right shape).
function GA.Pack(f) return { s = f.s, d = f.d, t = GA.Encode(f.t), w = GA.Encode(f.w) } end
function GA.Unpack(rec)
	if type(rec) ~= "table" or not (isInt(rec.s, 0, 100000) and isInt(rec.d, 0, 100000)) then return nil end
	local t, w = GA.Decode(rec.t, GA.COUNT), GA.Decode(rec.w, GA.COUNT * GA.DAYS)
	if not (t and w) then return nil end
	return { s = rec.s, d = rec.d, t = t, w = w }
end

ns.Store.Define("gstats", {   -- the activity numbers of the public profile (#400, SPEC-25 §3.7): id = character
	-- GUID, { s, d, t = 5 totals, w = 7 days x 5 }, written only by that character
	feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 384,                            -- GuildActivity.BYTES (every counter at its cap, measured)
	owner = function(rec) return GA.ValidRecord(rec) end,
	expires = function(rec, t) return GA.Expired(rec, t) end,   -- 60 days unwritten
})

-- The set's rule (Net/Store.lua `owner`): written by its own character, the texts of the right length within their
-- caps, the days in order and not after the record's time, within BYTES.
function GA.ValidRecord(rec, s)
	if type(rec) ~= "table" or type(rec.id) ~= "string" or rec.id ~= rec.author then return false end
	for k in pairs(rec) do if not FIELDS[k] then return false end end
	local f = GA.Unpack(rec)
	if not f then return false end
	local last = dayOf(rec.time or 0) + 1
	if not (f.s <= last and f.d >= f.s and f.d <= last) then return false end
	local days = f.d - f.s + 1
	for i, k in ipairs(GA.KEYS) do
		if f.t[i] > min(GA.MAX_TOTAL, GA.CAP[k] * days) then return false end
	end
	for j = 1, GA.COUNT * GA.DAYS do
		if f.w[j] > GA.CAP[GA.KEYS[(j - 1) % GA.COUNT + 1]] then return false end
	end
	return ns.Config == nil or ns.Config.EstimateSize(rec) <= GA.BYTES
end

function GA.Expired(rec, t)
	return type(rec) ~= "table" or (rec.time or 0) < (t or 0) - GA.KEEP_DAYS * DAY
end

-- The answer's sums (pure) from the records { [id] = rec }: only the characters `inGuild(guid)` says are in the roster;
-- `accountOf(guid)` groups the characters of one account (n counts accounts). nil when no record counts.
function GA.Sum(records, day, inGuildFn, accountOf)
	local w, t, accounts, n, since = zeros(GA.COUNT), zeros(GA.COUNT), {}, 0, nil
	for id, rec in pairs(type(records) == "table" and records or {}) do
		local f = GA.Unpack(rec)
		if f and (not inGuildFn or inGuildFn(id)) then
			local r = GA.Roll(f, day)
			for i = 1, GA.COUNT do
				t[i] = min(GA.MAX_TOTAL, t[i] + (r.t[i] or 0))
				for d = 0, GA.DAYS - 1 do w[i] = w[i] + (r.w[d * GA.COUNT + i] or 0) end
			end
			local acc = accountOf and accountOf(id) or id
			if not accounts[acc] then accounts[acc] = true n = n + 1 end
			since = since and min(since, f.s) or f.s
		end
	end
	if n == 0 then return nil end
	return { w = w, t = t, n = n, s = since }
end

-- What the answer may carry: a NEW table { w, t, n, s } of integers within their caps, or nil.
function GA.ForAnswer(gs)
	if type(gs) ~= "table" or type(gs.w) ~= "table" or type(gs.t) ~= "table" then return nil end
	if not (isInt(gs.n, 1, 10000) and isInt(gs.s, 0, 40000)) then return nil end
	local out = { w = {}, t = {}, n = gs.n, s = gs.s }
	for i = 1, GA.COUNT do
		if not (isInt(gs.w[i], 0, GA.MAX_TOTAL) and isInt(gs.t[i], 0, GA.MAX_TOTAL)) then return nil end
		out.w[i], out.t[i] = gs.w[i], gs.t[i]
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- This character's counts
---------------------------------------------------------------------------------------------------------------------
local state = { pending = nil, wrote = nil, dungeon = nil, battle = nil, group = nil, hk = nil }
GA.state = function() return state end

local function ready() return GA.Enabled() and me() ~= nil and inGuild() and not demo() and store() ~= nil end

-- The fields this character counts from: the pending ones, else its record, else new ones.
local function current()
	if state.pending then return state.pending end
	local f = GA.Unpack(store():Get(GA.SET, me()))
	return f or GA.New(today())
end

-- Writes the pending counts when WRITE_EVERY passed since the last write (or `force`), never in combat or during a boss.
function GA:Flush(force)
	if not (state.pending and ready()) then return false end
	local C = compat()
	if C.InCombat() or C.EncounterInProgress() then return false end
	local t = C.Now()
	if not force and state.wrote and t - state.wrote < GA.WRITE_EVERY then return false end
	local rec = store():Put(GA.SET, me(), GA.Pack(state.pending))
	if not rec then return false end
	state.pending, state.wrote = nil, t
	return true
end

-- `n` (default 1) more of counter `key` today. Returns true when it was counted.
function GA:Count(key, n)
	if not (ready() and INDEX[key]) then return false end
	state.pending = GA.Add(current(), key, n or 1, today())
	if not state.wrote then state.wrote = compat().Now() end   -- the first write waits WRITE_EVERY too
	self:Flush()
	return true
end

function GA:OnQuest() return self:Count("qt") end

-- ENCOUNTER_END with a kill inside a party instance: the first kill of a visit counts the run.
function GA:OnEncounter(encounterID, success)
	local C = compat()
	success = C.Readable(success)
	if not (success == 1 or success == true) then return false end
	local inside, kind = C.InInstance()
	if not (inside and kind == "party") or state.dungeon then return false end
	state.dungeon = true
	return self:Count("dn")
end

-- A battleground with a winner: counted once per visit when the winner is the character's faction (0 Horde, 1 Alliance).
function GA:OnBattlefield()
	local C = compat()
	local inside, kind = C.InInstance()
	if not (inside and kind == "pvp") or state.battle then return false end
	local winner = C.BattlefieldWinner()
	if winner == nil then return false end
	state.battle = true
	local faction = C.Player.Faction()
	if (winner == 0 and faction == "Horde") or (winner == 1 and faction == "Alliance") then return self:Count("bg") end
	return false
end

-- The lifetime honorable kills grew: outside a battleground, the growth is the kills of the open world.
function GA:OnPvPKills()
	local C = compat()
	local hk = C.PvPLifetimeKills and C.PvPLifetimeKills() or nil
	if type(hk) ~= "number" then return false end
	local before = state.hk
	state.hk = hk
	if not before or hk <= before then return false end
	local inside, kind = C.InInstance()
	if inside and kind == "pvp" then return false end
	return self:Count("pk", hk - before)
end

-- The group changed: a group with at least one player outside the guild counts once, until the character leaves it.
function GA:OnGroup()
	local C = compat()
	if not C.Group.InGroup() then state.group = nil return false end
	if state.group then return false end
	for _, m in ipairs(C.Group.Members()) do
		local known = m.inGuild
		if known == nil and ns.Roster and m.guid then known = ns.Roster:Member(m.guid) ~= nil end
		if known == false then
			state.group = true
			return self:Count("gr")
		end
	end
	return false
end

-- A loading screen: a new visit starts outside the instance it left.
function GA:OnWorld()
	local inside, kind = compat().InInstance()
	if not (inside and kind == "party") then state.dungeon = nil end
	if not (inside and kind == "pvp") then state.battle = nil end
	if state.hk == nil and compat().PvPLifetimeKills then state.hk = compat().PvPLifetimeKills() end
end

---------------------------------------------------------------------------------------------------------------------
-- The guild's numbers (who answers)
---------------------------------------------------------------------------------------------------------------------
local cache
function GA:Invalidate() cache = nil end

-- The guild's sums now, from this client's copy of the set; reused for CACHE seconds. nil when nothing counts.
function GA:Current()
	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	if not key or not store() or not GA.Enabled() then return nil end
	local t = compat().ServerTime()
	if cache and cache.key == key and t - cache.at < GA.CACHE then return cache.gs end
	local R, Acc = ns.Roster, ns.Accounts
	local function member(guid) return not R or R:ByGUID(guid) ~= nil end
	local function account(guid) return Acc and Acc.AccountKey and Acc:AccountKey(guid) or guid end
	local gs = GA.Sum(store():Records(GA.SET), dayOf(t), member, account)
	cache = { key = key, at = t, gs = gs }
	return gs
end

function GA.Reset()
	state = { pending = nil, wrote = nil, dungeon = nil, battle = nil, group = nil, hk = nil }
	cache = nil
end

function GA:DebugLines()
	local rec = ns.Store and me() and ns.Store:Get(GA.SET, me()) or nil
	return { ("gstats: record %s, pending %s"):format(rec and ("rev " .. tostring(rec.rev)) or "none",
		state.pending and "yes" or "no") }
end

if ns.addon then
	ns.addon.GuildActivity = GA
	ns.EmbedEvents(GA)
	local function on(event, run) pcall(GA.RegisterEvent, GA, event, run) end
	on("QUEST_TURNED_IN", function() GA:OnQuest() end)
	on("ENCOUNTER_END", function(_, id, _, _, _, success) GA:OnEncounter(id, success) end)
	on("UPDATE_BATTLEFIELD_STATUS", function() GA:OnBattlefield() end)
	on("PLAYER_PVP_KILLS_CHANGED", function() GA:OnPvPKills() end)
	on("GROUP_ROSTER_UPDATE", function() GA:OnGroup() end)
	on("PLAYER_ENTERING_WORLD", function() GA:OnWorld() end)
	on("PLAYER_REGEN_ENABLED", function() GA:Flush() end)
	on("PLAYER_LOGOUT", function() GA:Flush(true) end)
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() GA.Reset() end)
		ns.Bus:On("STORE_CHANGED", function(set) if set == GA.SET then cache = nil end end)
	end
end
