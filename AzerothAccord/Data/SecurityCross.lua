-- SecurityCross: the cross signals of the guild security (SPEC-26 §3.8; M21.3, ADR 0037). Lua 5.1.
--
-- Four signals that join what Data/Security.lua observes with what Accord already knows. Like the observation, the
-- stateful part runs only on an officer's client while Security runs (SEC-02): a member's client counts and saves nothing.
--
--   Group time   the minutes a character played in a group with characters of OTHER accounts, read from the co-play
--                records (SPEC-07 §3, the maximum over the observers per day and pair, NET-13). It is READ when it is
--                needed and never recorded a second time (decision 5.4): the weekly rows have no group field. Only at the
--                fold of a week (SPEC-26 §4.4) the minutes of that week go once into the lifetime `gm`.
--   Account      the character shares a PROVED account (ADR 0006: mutual listing, the BattleTag, the own account) with
--                another character of the guild: a declared alt of a member with Accord. Joined only by a public note
--                (ACC-05) it is a weaker "note" link.
--   Alternation  one character goes offline and another comes online within WINDOW seconds (or the other way round), seen
--                by the observer with both ends known (a cut start or end never counts). Each character keeps at most SLOTS
--                candidate partners; a pair seen online together in one read, or already in one proved account, is
--                discarded. A candidate with at least MIN_COUNT alternations on at least MIN_DAYS different days in the
--                score window becomes the suggestion "Probably an alt of <Name>" (SPEC-10 Q213, Q219).
--   Raid time    while the observer is in a raid group with at least RAID_MEMBERS guild members (or at least half of a
--                smaller group), each read credits every online guild character's minutes to `ri` when it is in the
--                group, to `ro` when not (Q214). The group comes from the raid roster (GetRaidRosterInfo names) and the
--                co-play reading of the group; a raid slot that cannot be told apart credits no `ro` in that read (never
--                invent an absence). A calendar event without an observer in the raid gives nothing (Q219).
--
-- Saved, in the officer's own data next to the aggregates (officer.sec, Q218):
--   sec.alt = { [GUID] = "key,n,t,d1.d2...;key,n,t,..." }   up to SLOTS candidates: the partner's GUID without "Player-",
--             the lifetime number of alternations, 1 when seen together, and the day numbers (base 36, days since
--             1970-01-01 UTC) of the last DAYS_KEPT alternations. Per character, not per week: its size does not grow
--             with the weeks (SEC-16).
local ADDON_NAME, ns = ...
ns = ns or {}
local Cross = {}
ns.SecurityCross, ns.modules = Cross, ns.modules or {}
ns.modules.SecurityCross = Cross

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, min, max = math.floor, math.min, math.max
local concat, sort = table.concat, table.sort

Cross.WINDOW = 120          -- seconds between one end and the other start that make an alternation (Q213)
Cross.SKEW = 30             -- seconds a start may come before the other end: both are estimates (half a read interval)
Cross.SLOTS = 3             -- candidate partners per character (Q213)
Cross.MIN_COUNT = 3         -- alternations in the score window that make a suggestion (Q213)
Cross.MIN_DAYS = 2          -- on at least this many different days (Q213)
Cross.DAYS_KEPT = 6         -- day numbers kept per candidate (enough to count MIN_COUNT in the window)
Cross.WINDOW_WEEKS = 4      -- the score window: the week in progress and the 3 before (SPEC-26 §5.1)
Cross.RAID_MEMBERS = 10     -- guild members in the raid group that make a guild raid (Q214)

local DAY = 86400

local function compat() return ns.Compat end
local function sec() return ns.Security end

local state
local function resetState()
	state = {
		starts = {}, ends = {},   -- recent exact starts and ends: { guid, time } (memory only)
		alt = {},                 -- GUID -> decoded candidates (cache of sec.alt)
		groupCache = nil,         -- { from, to, minutes = { [GUID] = minutes } }
		stats = { alternations = 0, discarded = 0, dropped = 0, raidReads = 0, raidUnreadable = 0 },
	}
	Cross.state = state
end
resetState()
function Cross:Reset() resetState() end

---------------------------------------------------------------------------------------------------------------------
-- Days and keys
---------------------------------------------------------------------------------------------------------------------
-- The day number (days since 1970-01-01 UTC) of a server time.
function Cross.DayOf(t) return floor(t / DAY) end

-- The first day of the score window that holds `t`: the Monday of the week WINDOW_WEEKS - 1 before.
function Cross.WindowStart(t)
	return 7 * (sec().WeekIndex(t) - (Cross.WINDOW_WEEKS - 1)) - 3
end

-- The realm day YYYYMMDD of a day number (the co-play records are kept per realm day; the UTC day is close enough).
function Cross.Ymd(d) return tonumber(date("!%Y%m%d", d * DAY)) end

local PREFIX = "Player-"
local function keyOf(guid) return guid:sub(1, #PREFIX) == PREFIX and guid:sub(#PREFIX + 1) or ("=" .. guid) end
local function guidOf(key) return key:sub(1, 1) == "=" and key:sub(2) or (PREFIX .. key) end
Cross.GuidOf = guidOf

---------------------------------------------------------------------------------------------------------------------
-- Account (SPEC-26 §3.8, ADR 0006)
---------------------------------------------------------------------------------------------------------------------
-- The account link of `guid` to the other guild characters: { proved = true|false, with = { GUID, ... }, main = GUID }
-- (proved: one account by mutual listing, BattleTag or this client's own account; false: joined only by a note), or nil
-- when no other character of the guild shares its account.
function Cross:AccountLink(guid)
	local A = ns.Accounts
	local g = A and type(guid) == "string" and A:GroupOf(guid)
	local me = g and g.byGUID and g.byGUID[guid]
	if not me then return nil end
	local with, proved = {}, not me.hint
	local anyProved = false
	for _, m in ipairs(g.members) do
		if m.guid ~= guid and m.inGuild then
			with[#with + 1] = m.guid
			if not m.hint then anyProved = true end
		end
	end
	if #with == 0 then return nil end
	return { proved = proved and anyProved, with = with, main = g.main }
end

-- true when two characters are in one proved account.
function Cross:SameAccount(a, b)
	local A = ns.Accounts
	if not A then return false end
	return A:AccountKey(a) == A:AccountKey(b)
end

---------------------------------------------------------------------------------------------------------------------
-- Group time (SPEC-07 §3, NET-13): read, never recorded twice
---------------------------------------------------------------------------------------------------------------------
-- Minutes per character with characters of other accounts, from `records` (co-play records) for the realm days
-- from..to (YYYYMMDD, both included): per day and pair the maximum over the observers, then summed. Pure.
function Cross.GroupIndex(records, accountOf, from, to)
	local days = {}
	for _, rec in pairs(records) do
		local day = type(rec) == "table" and tonumber(rec.day)
		if day and day >= from and day <= to and type(rec.pairs) == "table" then
			local d = days[day]
			if not d then d = {} days[day] = d end
			for pair, minutes in pairs(rec.pairs) do
				if type(minutes) == "number" and minutes > (d[pair] or 0) then d[pair] = minutes end
			end
		end
	end
	local out, acc, per = {}, {}, {}
	local function account(guid)
		local k = acc[guid]
		if k == nil then k = accountOf(guid) or guid acc[guid] = k end
		return k
	end
	for _, d in pairs(days) do
		for pair, minutes in pairs(d) do
			local a, b = pair:match("^([^:]+):([^:]+)$")
			if a and b and account(a) ~= account(b) then
				out[a] = (out[a] or 0) + minutes
				out[b] = (out[b] or 0) + minutes
				-- per companion ACCOUNT, for the caps of the score v2 (SPEC-26 §5.1, Q344)
				local pa, pb = per[a], per[b]
				if not pa then pa = {} per[a] = pa end
				if not pb then pb = {} per[b] = pb end
				pa[account(b)] = (pa[account(b)] or 0) + minutes
				pb[account(a)] = (pb[account(a)] or 0) + minutes
			end
		end
	end
	return out, per
end

local function accountOf(guid) return ns.Accounts and ns.Accounts:AccountKey(guid) or guid end

-- Minutes `guid` played with other accounts in the realm days from..to (YYYYMMDD). The index of one range is kept until
-- the co-play records or the accounts change.
function Cross:GroupMinutes(guid, from, to)
	local c = state.groupCache
	if not (c and c.from == from and c.to == to) then
		local records = ns.Store and ns.Store:Records("coplay") or {}
		local minutes, per = Cross.GroupIndex(records, accountOf, from, to)
		c = { from = from, to = to, minutes = minutes, per = per }
		state.groupCache = c
	end
	return c.minutes[guid] or 0, c.per[guid]
end

-- Minutes `guid` played with other accounts in the score window that holds `t` (default: now).
function Cross:GroupWindow(guid, t)
	t = t or compat().ServerTime()
	return (self:GroupMinutes(guid, Cross.Ymd(Cross.WindowStart(t)), Cross.Ymd(Cross.DayOf(t))))
end

-- The group minutes of a whole ISO week YYYYWW (used once, at its fold).
function Cross:GroupWeek(guid, code)
	local d0 = sec().WeekStart(code)
	return (self:GroupMinutes(guid, Cross.Ymd(d0), Cross.Ymd(d0 + 6)))
end

-- The companions of `guid` in the score window that holds `t` (or in the ISO week `code`): { [account key] = minutes }, the
-- minutes grouped with each other account (SPEC-26 §5.1: the caps per companion and the cohort rule). Empty when none.
function Cross:CompanionsWindow(guid, t)
	t = t or compat().ServerTime()
	local _, per = self:GroupMinutes(guid, Cross.Ymd(Cross.WindowStart(t)), Cross.Ymd(Cross.DayOf(t)))
	return per or {}
end

function Cross:CompanionsWeek(guid, code)
	local d0 = sec().WeekStart(code)
	local _, per = self:GroupMinutes(guid, Cross.Ymd(d0), Cross.Ymd(d0 + 6))
	return per or {}
end

function Cross:Invalidate() state.groupCache = nil end

---------------------------------------------------------------------------------------------------------------------
-- Alternation (Q213, Q219)
---------------------------------------------------------------------------------------------------------------------
-- Candidates: a list of { key, n, t, days = { day numbers, oldest first } }.
function Cross.DecodeAlt(s)
	local out = {}
	if type(s) ~= "string" then return out end
	for part in s:gmatch("[^;]+") do
		local key, n, t, ds = part:match("^([^,]*),([^,]*),([^,]*),?(.*)$")
		if key and key ~= "" then
			local days = {}
			for d in ds:gmatch("[^%.]+") do days[#days + 1] = tonumber(d, 36) end
			out[#out + 1] = { key = key, n = tonumber(n, 36) or 0, t = t == "1", days = days }
		end
	end
	return out
end

function Cross.EncodeAlt(list)
	local B = sec().Base36
	local parts = {}
	for i, c in ipairs(list) do
		local ds = {}
		for j, d in ipairs(c.days) do ds[j] = B(d) end
		parts[i] = concat({ c.key, B(c.n), c.t and "1" or "", concat(ds, ".") }, ",")
	end
	return concat(parts, ";")
end

local function altTable()
	local S = sec()
	local data = S and S:Data()
	if not data then return nil end
	if type(data.alt) ~= "table" then data.alt = {} end
	return data.alt
end

local function candidates(guid)
	local list = state.alt[guid]
	if not list then
		local saved = altTable()
		list = Cross.DecodeAlt(saved and saved[guid])
		state.alt[guid] = list
	end
	return list
end

local function save(guid)
	local saved = altTable()
	if not saved then return end
	local list = state.alt[guid]
	saved[guid] = (list and #list > 0) and Cross.EncodeAlt(list) or nil
end

local function find(list, key)
	for i, c in ipairs(list) do if c.key == key then return c, i end end
	return nil
end

local function inWindow(c, first)
	local n = 0
	for _, d in ipairs(c.days) do if d >= first then n = n + 1 end end
	return n
end

-- One alternation of `guid` with `other` on day `day`: adds to the candidate, or makes room for it (an old candidate, a
-- discarded one, or a single coincidence goes first); returns false when there was no room.
local function addOne(guid, other, day, first)
	local list = candidates(guid)
	local key = keyOf(other)
	local c = find(list, key)
	if c and c.t then return false end   -- seen together: discarded for good
	if not c then
		if #list >= Cross.SLOTS then
			local victim
			for i, x in ipairs(list) do   -- 1. no alternation in the window, 2. seen together, 3. a single one in the window
				if inWindow(x, first) == 0 then victim = i break end
			end
			if not victim then for i, x in ipairs(list) do if x.t then victim = i break end end end
			if not victim then
				for i, x in ipairs(list) do if inWindow(x, first) <= 1 then victim = i break end end
			end
			if not victim then state.stats.dropped = state.stats.dropped + 1 return false end
			table.remove(list, victim)
		end
		c = { key = key, n = 0, t = false, days = {} }
		list[#list + 1] = c
	end
	c.n = c.n + 1
	c.days[#c.days + 1] = day
	while #c.days > Cross.DAYS_KEPT do table.remove(c.days, 1) end
	save(guid)
	return true
end

local function alternation(a, b, t)
	if a == b then return end
	if Cross:SameAccount(a, b) then state.stats.discarded = state.stats.discarded + 1 return end
	local day, first = Cross.DayOf(t), Cross.WindowStart(t)
	addOne(a, b, day, first)
	addOne(b, a, day, first)
	state.stats.alternations = state.stats.alternations + 1
end

local function prune(list, t)
	local keep = Cross.WINDOW + ((sec() and sec().CUT) or 180)
	local i = 1
	while i <= #list do
		if t - list[i][2] > keep then table.remove(list, i) else i = i + 1 end
	end
end

-- A session start seen at its time `b` (not cut). Called by Security while it observes.
function Cross:OnStart(guid, b)
	prune(state.ends, b)
	for _, e in ipairs(state.ends) do
		local d = b - e[2]
		if e[1] ~= guid and d >= -Cross.SKEW and d <= Cross.WINDOW then alternation(e[1], guid, b) end
	end
	state.starts[#state.starts + 1] = { guid, b }
end

-- A session end seen at its time `e` (not cut). Called by Security while it observes.
function Cross:OnEnd(guid, e)
	prune(state.starts, e)
	for _, s in ipairs(state.starts) do
		local d = s[2] - e
		if s[1] ~= guid and d >= -Cross.SKEW and d <= Cross.WINDOW then alternation(guid, s[1], s[2]) end
	end
	state.ends[#state.ends + 1] = { guid, e }
end

-- After a complete read: two characters online together cannot be one game account, their candidate is discarded.
function Cross:OnOnline(online)
	local saved = altTable()
	if not saved then return end
	for guid in pairs(online) do
		if saved[guid] then
			local changed = false
			for _, c in ipairs(candidates(guid)) do
				if not c.t and online[guidOf(c.key)] then
					c.t, changed = true, true
					state.stats.discarded = state.stats.discarded + 1
				end
			end
			if changed then save(guid) end
		end
	end
end

-- The candidates of `guid` in the score window that holds `t`: a list of { guid, count, days, together, sameAccount,
-- total }, the most alternations first.
function Cross:Candidates(guid, t)
	local S = sec()
	local data = S and S:Peek()
	return self:CandidatesOf(guid, state.alt[guid] or Cross.DecodeAlt(data and type(data.alt) == "table" and data.alt[guid]), t)
end

-- The same for a decoded list of candidates (Cross.DecodeAlt), mine or of another observer's copy (M21.4).
function Cross:CandidatesOf(guid, list, t)
	t = t or compat().ServerTime()
	local first = Cross.WindowStart(t)
	local out = {}
	for _, c in ipairs(list) do
		local count, seen, days = 0, {}, 0
		for _, d in ipairs(c.days) do
			if d >= first then
				count = count + 1
				if not seen[d] then seen[d] = true days = days + 1 end
			end
		end
		local other = guidOf(c.key)
		out[#out + 1] = { guid = other, count = count, days = days, together = c.t, total = c.n,
			sameAccount = self:SameAccount(guid, other) }
	end
	sort(out, function(x, y)
		if x.count ~= y.count then return x.count > y.count end
		return x.guid < y.guid
	end)
	return out
end

-- The suggested partner of `guid`: { guid, count, days } with at least MIN_COUNT alternations on MIN_DAYS days in the
-- window, never one seen together or already in the same proved account; nil when none.
function Cross:Suggestion(guid, t)
	for _, c in ipairs(self:Candidates(guid, t)) do
		if not c.together and not c.sameAccount and c.count >= Cross.MIN_COUNT and c.days >= Cross.MIN_DAYS then
			return { guid = c.guid, count = c.count, days = c.days }
		end
	end
	return nil
end

-- "Probably an alt of <Name>" for the suggestion of `guid`, or nil.
function Cross:SuggestionText(guid, t)
	local s = self:Suggestion(guid, t)
	if not s then return nil end
	local R = ns.Roster
	local e = R and R:ByGUID(s.guid)
	local name = e and e.name or s.guid
	local L = ns.L or {}
	return (L["SEC_PROBABLY_ALT"] or "Probably an alt of %s"):format(name), s
end

---------------------------------------------------------------------------------------------------------------------
-- Raid time (Q214, Q219)
---------------------------------------------------------------------------------------------------------------------
-- The one rule of a guild raid (Q214): at least RAID_MEMBERS guild characters in the raid group, or at least half of a
-- smaller group. `inGuild` counts the observer; `size` is the size of the group. Also used by the personal pre-pull check
-- (Data/PrePull.lua, #516), which reads no one else's data.
function Cross.IsGuildRaid(inGuild, size)
	if type(inGuild) ~= "number" or type(size) ~= "number" or size < 1 then return false end
	return inGuild >= Cross.RAID_MEMBERS or inGuild * 2 >= size
end

-- The guild characters in the observer's raid group, when it is a guild raid: a set { [GUID] = true } and whether every
-- slot was told apart; nil when the observer is in no guild raid. `guidOfName` turns a raid roster name into a GUID.
function Cross:GuildRaid(guidOfName)
	local C = compat()
	local G = C and C.Group
	if not (G and G.InRaid()) then return nil end
	local size = G.Size()
	local set, inGuild, unknown = {}, 0, 0
	local me = C.Player.GUID()
	if me then set[me], inGuild = true, 1 end
	for i = 1, min(size, 40) do
		local row = G.RaidRosterRow(i)
		local guid = row and guidOfName and guidOfName(row.name)
		if guid then
			if not set[guid] then set[guid], inGuild = true, inGuild + 1 end
		elseif not row then
			unknown = unknown + 1
		end
	end
	-- the co-play reading of the group (UnitGUID, UnitIsInMyGuild): members the raid roster names did not give
	if ns.CoPlay and ns.CoPlay.GuildMembersInGroup then
		local list, unreadable = ns.CoPlay:GuildMembersInGroup()
		for _, guid in ipairs(list) do
			if not set[guid] then set[guid], inGuild = true, inGuild + 1 end
		end
		if unreadable and unreadable > 0 then unknown = max(unknown, unreadable) end
	end
	if not Cross.IsGuildRaid(inGuild, size) then return nil end
	state.stats.raidReads = state.stats.raidReads + 1
	if unknown > 0 then state.stats.raidUnreadable = state.stats.raidUnreadable + 1 end
	return set, unknown == 0
end

---------------------------------------------------------------------------------------------------------------------
-- Fold and size
---------------------------------------------------------------------------------------------------------------------
-- At the fold of week `code` (Security:Roll): its group minutes go once into the lifetime `gm`.
function Cross:Fold(guid, code, life)
	life.gm = (life.gm or 0) + floor(self:GroupWeek(guid, code) + 0.5)
	return life
end

-- SEC-35: gives up the last candidate of `guid` (the third first), the suggestion and its deduction with it. Returns true
-- when there was one.
function Cross:Shed(guid)
	local list = candidates(guid)
	if #list == 0 then return false end
	list[#list] = nil
	save(guid)
	return true
end

-- The bytes of the candidates of one character (counted in Security:CharBytes).
function Cross:Bytes(guid)
	local S = sec()
	local data = S and S:Peek()
	local s = data and type(data.alt) == "table" and data.alt[guid]
	if not s then return 0 end
	local E = ns.Config.EstimateSize
	return E(guid) + E(s) + 4
end

function Cross:DebugLines()
	local s = state.stats
	return {
		("  cross: %d alternation(s), %d discarded, %d dropped (slots full); raid reads %d (%d with an unreadable slot)"):format(
			s.alternations, s.discarded, s.dropped, s.raidReads, s.raidUnreadable),
	}
end

if ns.addon then ns.addon.SecurityCross = Cross end
if ns.Bus then
	ns.Bus:On("STORE_CHANGED", function(set) if set == "coplay" or set == "accounts" then Cross:Invalidate() end end)
	ns.Bus:On("ACCOUNTS_UPDATED", function() Cross:Invalidate() end)
	ns.Bus:On("GUILD_CHANGED", function() resetState() end)
	ns.Bus:On("OFFICER_PURGED", function() resetState() end)
end
