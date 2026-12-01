-- GuildStats: the 7-day statistics of the public profile, the part Members (M20.2; SPEC-25 §3.4; SPEC-10 Q146). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Data/Stats.lua, its SPEC-03 §4), same owner, GPL-3.0 (ADR 0018), WITHOUT its
-- anonymous tokens GTOK and their option: Accord already knows which characters are one account from the mutual lists of
-- the set `accounts` (ADR 0006), so nothing new is sent and there is no switch of the player (ADR 0031).
--
--   m        members, from the roster count
--   a7       active characters: online now, or last online less than ACTIVE_HOURS ago
--   u7lo/hi  unique active players as a range: every account of Accord among the active characters counts once (its
--            key Accounts:AccountKey), the active characters without Accord count from 1 (lo) to one each (hi); both
--            capped at a7
--   max      active characters at the highest level of the client
--   cls      the class mix of the active characters { [classID] = n }
-- Numbers only: never a name, a GUID, a time of login or an account. Computed on the client that answers (M20.4), from its
-- roster, at most once per CACHE seconds (the copy stays in memory, never saved, never in the record `gprofile`).
-- GuildStats.ForAnswer lets them out only with at least MIN_ACTIVE active characters (in a small guild the numbers would
-- say who plays).
--
--   GuildStats.FromRoster(rows, maxLevel, classMap [, hours])   pure: { m, a7, max, cls }
--   GuildStats.UniqueRange(a7, counts)                          pure: lo, hi from { [account] = active characters }
--   GuildStats.IsActive(row [, hours]), GuildStats.ClassMap()
--   GuildStats:Compute(), GuildStats:Current()                  the guild's numbers now / cached; nil and "guild" | "roster"
--   GuildStats.ForAnswer(st)                                    a copy of the closed list of fields, or nil
local ADDON_NAME, ns = ...
ns = ns or {}
local Stats = {}
ns.GuildStats, ns.modules = Stats, ns.modules or {}
ns.modules.GuildStats = Stats

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local floor, max, min = math.floor, math.max, math.min

Stats.ACTIVE_HOURS = 168          -- a7: last online less than 7 days (168 hours) ago, or online now
Stats.CACHE = 3600                -- seconds a computed result is reused (SPEC-25 §3.4: at most once an hour)
Stats.MIN_ACTIVE = 5              -- fewer active characters: nothing leaves (SPEC-25 §3.4)
Stats.MAX = 1000000               -- the largest number a field may carry
Stats.FIELDS = { "m", "a7", "u7lo", "u7hi", "max" }   -- with `cls`, the closed list of what leaves

local cache = nil                 -- { key, at, st }

local function compat() return ns.Compat end
local function clock() return compat().ServerTime() end
local function guildKey() return ns.GuildKey and ns.GuildKey:Current() or nil end

---------------------------------------------------------------------------------------------------------------------
-- Pure math
---------------------------------------------------------------------------------------------------------------------
local function isInt(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

-- classFile ("WARRIOR") -> classID, from the client's class list, else the static table of Data/ProfileEnums.lua.
function Stats.ClassMap()
	local map = {}
	local list = compat() and compat().Classes and compat().Classes()
	for _, c in ipairs(list or {}) do
		if c.file then map[c.file] = c.id end
	end
	for id, c in pairs(ns.ProfileEnums and ns.ProfileEnums.CLASS_ROLES or {}) do
		if map[c.key] == nil then map[c.key] = id end
	end
	return map
end

-- true when a roster row counts as an active character: online now, or last online less than `hours` ago.
function Stats.IsActive(row, hours)
	if type(row) ~= "table" then return false end
	if row.online then return true end
	local h = tonumber(row.lastOnlineHours)
	return h ~= nil and h >= 0 and h < (hours or Stats.ACTIVE_HOURS)
end

-- The aggregates of a roster: rows = { { level, classFile | classID, online, lastOnlineHours } }, maxLevel = the
-- highest level (nil: unknown, then `max` is left out), classMap = classFile -> classID. Returns { m, a7, max, cls }.
function Stats.FromRoster(rows, maxLevel, classMap, hours)
	classMap = classMap or {}
	local st, cls, classes = { m = 0, a7 = 0 }, {}, 0
	local atMax = 0
	for _, row in ipairs(rows or {}) do
		st.m = st.m + 1
		if Stats.IsActive(row, hours) then
			st.a7 = st.a7 + 1
			if maxLevel and row.level == maxLevel then atMax = atMax + 1 end
			local id = row.classID
			if type(id) ~= "number" then id = classMap[row.classFile] end
			if type(id) == "number" then
				if not cls[id] then classes = classes + 1 cls[id] = 0 end
				cls[id] = cls[id] + 1
			end
		end
	end
	if maxLevel then st.max = atMax end
	if classes > 0 then st.cls = cls end
	return st
end

-- The unique players range from a7 and the active characters of each known account { [account] = n }. Returns lo, hi.
function Stats.UniqueRange(a7, counts)
	a7 = tonumber(a7) or 0
	local distinct, covered = 0, 0
	for _, n in pairs(counts or {}) do
		if type(n) == "number" and n >= 1 then
			distinct = distinct + 1
			covered = covered + floor(n)
		end
	end
	local uncovered = max(0, a7 - covered)
	local lo = distinct + (uncovered > 0 and 1 or 0)
	local hi = distinct + uncovered
	return min(lo, a7), min(hi, a7)
end

-- The accounts of Accord among the active rows: { [account key] = active characters }. A character counts as one of
-- Accord when the guild holds its own `accounts` record; its account is Accounts:AccountKey (the mutual lists).
function Stats.Accounts(rows, hours)
	local counts = {}
	local S, A = ns.Store, ns.Accounts
	if not (S and A) then return counts end
	for _, row in ipairs(rows or {}) do
		if row.guid and Stats.IsActive(row, hours) and S:Get("accounts", row.guid) then
			local key = A:AccountKey(row.guid) or row.guid
			counts[key] = (counts[key] or 0) + 1
		end
	end
	return counts
end

---------------------------------------------------------------------------------------------------------------------
-- The statistics of the player's guild
---------------------------------------------------------------------------------------------------------------------
function Stats:Invalidate() cache = nil end

-- Computes the statistics of the player's guild now. Returns st, or nil plus "guild" or "roster".
function Stats:Compute()
	if not guildKey() then return nil, "guild" end
	local C = compat()
	local rows = C.Guild.Roster()
	if #rows == 0 then return nil, "roster" end
	local st = Stats.FromRoster(rows, C.Player.MaxLevel(), Stats.ClassMap())
	local total = tonumber((C.Guild.RosterCount()))
	if total and total > st.m then st.m = min(total, C.Guild.MAX_ROSTER or 1000) end
	st.u7lo, st.u7hi = Stats.UniqueRange(st.a7, Stats.Accounts(rows))
	return st
end

local function copy(st)
	local out = {}
	for f, v in pairs(st) do
		if type(v) == "table" then
			local t = {}
			for id, n in pairs(v) do t[id] = n end
			out[f] = t
		else
			out[f] = v
		end
	end
	return out
end

-- The statistics of the player's guild, reused for CACHE seconds. Returns st (a copy), or nil plus a reason.
function Stats:Current()
	local key = guildKey()
	if not (cache and cache.key == key and clock() - cache.at < Stats.CACHE) then
		local st, why = self:Compute()
		if not st then return nil, why end
		cache = { key = key, at = clock(), st = st }
	end
	return copy(cache.st)
end

-- What the answer may carry (SPEC-25 §3.4): a NEW table with only the fields of the closed list, numbers only, or nil
-- when there is nothing or fewer than MIN_ACTIVE active characters.
function Stats.ForAnswer(st)
	if type(st) ~= "table" or not isInt(st.a7, 0, Stats.MAX) or st.a7 < Stats.MIN_ACTIVE then return nil end
	local out = {}
	for _, f in ipairs(Stats.FIELDS) do
		if isInt(st[f], 0, Stats.MAX) then out[f] = st[f] end
	end
	if type(st.cls) == "table" then
		local cls, any = {}, false
		for id, n in pairs(st.cls) do
			if isInt(id, 1, 1000) and isInt(n, 1, Stats.MAX) then cls[id] = n any = true end
		end
		if any then out.cls = cls end
	end
	return out
end

if ns.addon then
	ns.addon.GuildStats = Stats
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Stats:Invalidate() end) end
end
