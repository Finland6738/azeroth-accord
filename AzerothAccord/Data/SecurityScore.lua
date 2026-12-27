-- SecurityScore: the score of the guild security, its lights and facts, the labels, and the officer-only sets that share
-- the observations (SPEC-26 §5, §6, §7; M21.4, ADR 0037, ADR 0023). Lua 5.1.
--
-- Accord observes and suggests, never acts (SEC-01): nothing here changes the guild, writes to a character or queues an
-- action. A member's client computes, writes and keeps nothing of it (SEC-02): the observations are written only while
-- Data/Security.lua runs on an officer's client, a label only by an officer, and the sets refuse a member (OFF-01).
--
--   Score     0-100 over the window of the last 4 weeks (the week in progress and the 3 before), from the merged weekly rows
--             (§6.3) and the cross signals (Data/SecurityCross.lua). The signals that raise sum to 100 (Score.WEIGHTS); the
--             ones that lower take points off. Lights (Score.LIGHTS, Q204, Q205): green 0-39 "Usual activity", yellow 40-64
--             "Worth a look", red 65-100 "Unusual activity"; grey "Not enough data" with no number when the character has
--             fewer than 3 sessions or 30 minutes in the window, or the guild's coverage is under 10 hours (SEC-17). No
--             computed text says spy or suspect (SEC-05).
--   Facts     the tooltip's lines (§5.4), always with the coverage, ending with "A hint, not proof: check before acting."
--   Labels    the set `seclabel` (§7, Q216): id = character GUID, { l = "suspected" | "verified" | "legit" | "malicious" | "",
--             r = reason }. Who set it is the record's author, when its time. Verified and legit exclude the character from
--             the signal (light "Cleared"), malicious keeps the light red whatever the score and needs a reason (at most
--             REASON_BYTES); "" removes a label and expires after 60 days. Newest write wins.
--   Sets      the set `secwatch` (§6.1): "w:<observer GUID>:<YYYYWW>:<p>" one part (p = 1..PARTS) of a week seen by one
--             observer { o, wk, p, cov, r = { [GUID] = row }, a = { [GUID] = alternation candidates } }, written from the
--             observer's own data (officer.sec, Data/Security.lua) at most once every PUBLISH seconds for the week in
--             progress, once for a closed week and at logout; "life:<n>" the lifetime totals of the characters of group n
--             (Hash.Fast(GUID) % LIFE_GROUPS) { n, upto, r }, `rev` = upto (SEC-20). Both sets are officer tools with the
--             summary `sc` of OHELLO (Net/Sync.lua): on OFFICER once the channel is proven, otherwise only on this computer.
--   Merge     (SEC-23, SEC-24, Q208) per character and week ONE copy wins: the most observed minutes `m`, then the most
--             coverage `cov`, then the smallest Hash.Fast of the observer's GUID; every field from that copy, never a sum.
--             At most COPIES observers per week are kept (the most coverage, then the smallest hash), on receipt too.
--   Fold      a week older than Security.LIVE folds, merged, into the lifetime records whose `upto` is older; the long-term
--             score decays with the score of that week alone (Security.WeekScore).
local ADDON_NAME, ns = ...
ns = ns or {}
local Score = {}
ns.SecurityScore, ns.modules = Score, ns.modules or {}
ns.modules.SecurityScore = Score

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, min, max = math.floor, math.min, math.max
local concat, sort = table.concat, table.sort

-- The weights of the FIRST version (SPEC-26 §5.1 before issue #829, Q205; M21.4): used while the officers' switch
-- `securityv2` is off, unchanged.
Score.WEIGHTS_V1 = {
	short = 35,          -- short sessions (raise)
	shortFull = 6,       -- short sessions that give the whole weight
	stagnant = 15,       -- levels stuck per online hour (raise), 0 at the maximum level
	zones = 25,          -- minutes in a capital or (without levels gained) a starting zone (raise)
	zonesTop = 40,       -- the same at the maximum level, which takes the weight of the levels
	silent = 15,         -- guild chat silence against the sessions (raise)
	raidOut = 10,        -- online during a guild raid, not in it (raise)
	raidOutFull = 90,    -- minutes that give the whole weight; with minutes inside the raid too it counts a quarter
	groupEvery = 15,     -- minutes grouped with other accounts per point taken off (lower)
	groupMax = 40,
	account = 60,        -- a declared alt of a member with Accord (lower)
	accountNote = 25,    -- joined only by a public note
	alternation = 30,    -- the suggestion "Probably an alt of" (lower)
	raidInEvery = 30,    -- minutes inside a guild raid per point taken off (lower)
	raidInMax = 20,
}
Score.LIGHTS = { yellow = 40, red = 65 }   -- green 0-39, yellow 40-64, red 65-100

-- The score v2 (issue #829, ADR 0053, SPEC-26 §5.1): nine signals in five families, the weights of the raising ones sum to
-- 100 (stalled levels and the zones share 8 + 8, and 0 + 16 at the maximum level). Used while the officers' switch
-- `securityv2` is on; with it off the first version above is computed.
Score.WEIGHTS = {
	short = 30, checkin = 15,          -- A: session behaviour
	prime = 5, regular = 5,            -- B: time of day
	isolation = 15, raidAvoid = 12,    -- C: guild integration
	stalled = 8, zones = 8, zonesTop = 16,   -- D: character activity (zonesTop at the maximum level, where stalled is 0)
	silent = 2,                        -- E: communication
}
Score.SIGNALS = { "short", "checkin", "prime", "regular", "isolation", "raidAvoid", "stalled", "zones", "silent" }
Score.FAMILIES = { short = "A", checkin = "A", prime = "B", regular = "B", isolation = "C", raidAvoid = "C", stalled = "D",
	zones = "D", silent = "E" }
Score.FAMILY_ORDER = { "A", "B", "C", "D", "E" }
-- The thresholds and caps of the v2 rules, in one place.
Score.V2 = {
	shortFull = 6,                       -- short sessions that give the whole weight
	checkinMinDays = 14, checkinMinC = 3, checkinFull = 0.5,   -- observed days needed (Q340); check-in days; share of D that gives all
	primeSessions = 10, primeCover = 0.60, primeShare = 0.10,  -- Q342
	regularSessions = 8, regularLo = 0.40, regularSpan = 0.40, -- Q343
	cohortMin = 10, socialMin = 0.70,    -- Q341
	isolationGroup = 60,                 -- minutes grouped that remove the isolation signal
	raidMin = 30, raidFull = 90,
	groupEvery = 15, groupPerCompanion = 3, groupCompanions = 3, groupCap = 10,   -- Q344
	altCap = 5, altProved = 5, altNote = 2, altPartner = 5,
	raidInEvery = 30, raidInMax = 20,
	gateFamilies = 2, gatePoints = 8,    -- SEC-26
	needFamilies = 3, needWeight = 60,   -- SEC-29 (Q347)
	longMin = 4,                         -- weeks folded before the new long-term score is shown (Q350)
}
Score.MIN_SESSIONS = 3        -- in the window, else grey (SEC-17)
Score.MIN_MINUTES = 30
Score.MIN_COVERAGE = 600      -- minutes of guild coverage in the window (10 hours)
Score.WINDOW_WEEKS = 4
Score.COPIES = 3              -- observers kept per week (SEC-24)
Score.PARTS = 8               -- parts of one observer's week (§4.5)
Score.PART_BYTES = 8192       -- Store.SETS.secwatch.maxBytes
Score.PUBLISH = 3600          -- seconds between two writes of the week in progress (§6.2)
Score.LIFE_GROUPS = 16
Score.LABEL_GROUPS = 8
Score.REASON_BYTES = 120      -- a label's reason (Q216)
Score.CLEARED_DAYS = 60       -- a removed label expires after these days
Score.KEEP_WEEKS = 9          -- a week's records expire this many weeks after its end (§6.1)

-- The labels (SPEC-26 §7, Q203): the code in the record and its text.
Score.LABELS = { suspected = "SEC_LABEL_SUSPECTED", verified = "SEC_LABEL_VERIFIED", legit = "SEC_LABEL_LEGIT",
	malicious = "SEC_LABEL_MALICIOUS" }
Score.LABEL_ORDER = { "suspected", "verified", "legit", "malicious" }
Score.CLEARS = { verified = true, legit = true }   -- these exclude the character from the signal
-- The words of the lights (SEC-05: never spy, suspect or the like).
Score.WORDS = { green = "SEC_LIGHT_GREEN", yellow = "SEC_LIGHT_YELLOW", red = "SEC_LIGHT_RED", grey = "SEC_LIGHT_GREY",
	cleared = "SEC_LIGHT_CLEARED", malicious = "SEC_LIGHT_MALICIOUS" }

local DAY, WEEK_MINUTES = 86400, 7 * 1440
local SUM = { "c", "h1", "h2", "h3", "h4", "h5", "m", "zc", "zn", "zw", "zi", "g", "ro", "ri" }

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function sec() return ns.Security end
local function cross() return ns.SecurityCross end
local function store() return ns.Store end
local function v2On() return ns.Features ~= nil and ns.Features.On("securityv2") end
Score.V2On = v2On
local function hash(s) return ns.Hash.Fast(tostring(s)) end
local function L(key) local t = ns.L return t and t[key] or key end

local state
local function resetState()
	state = {
		version = 0,         -- grows with every change of the observations: the merged weeks are computed again
		merged = {},         -- week -> { at, version, cov, rows, from, copies }
		alt = nil,           -- { version, at, byObserver = { [observer] = { [GUID] = candidates } } }
		folded = {},         -- weeks already folded in this session
		stats = { published = 0, puts = 0, refused = 0, dropped = 0, folded = 0, lifeDropped = 0, trimmed = 0 },
	}
	Score.state = state
end
resetState()

function Score:Reset() resetState() end
function Score:Changed() state.version = state.version + 1 end

local function myGUID() return compat().Player.GUID() end

local function maxLevel()
	local C = compat()
	return (C and C.Player and C.Player.MaxLevel and C.Player.MaxLevel()) or 60
end

-- true when the observations are shared through the sets: the switch is on and this client has a guild.
function Score:Shares()
	local S = store()
	return S ~= nil and S.IsActive("secwatch") and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- Records: shapes, groups, expiry, the copies kept
---------------------------------------------------------------------------------------------------------------------
local function guidOk(g) return type(g) == "string" and #g <= 40 and g:find(store().GUID_PATTERN) ~= nil end

-- true for a week code YYYYWW that can exist.
function Score.ValidWeek(code)
	if type(code) ~= "number" or code ~= floor(code) then return false end
	local y, w = floor(code / 100), code % 100
	return y >= 2000 and y <= 2200 and w >= 1 and w <= 53
end

local function rowsOk(r, limit, pattern)
	if type(r) ~= "table" then return false end
	for k, v in pairs(r) do
		if not guidOk(k) or type(v) ~= "string" or #v > limit or not v:find(pattern) then return false end
	end
	return true
end

local ROW, ALT = "^[0-9a-z,%-]*$", "^[0-9A-Za-z,;%.%-=]*$"   -- a `-` is a field whose data were shed (SEC-35)
local WATCH_KEYS = { id = true, author = true, rev = true, time = true, o = true, wk = true, p = true, cov = true, r = true, a = true,
	v = true, cd = true, pc = true, pb = true, tz = true }   -- the header of format 2 (SPEC-26 §4.2)
local LIFE_KEYS = { id = true, author = true, rev = true, time = true, n = true, upto = true, r = true }

ns.Store.Define("secwatch", {   -- the guild security (M21.4, SPEC-26 §6): "w:<observer GUID>:<YYYYWW>:<p>" one part of
	-- a week seen by one observer { o, wk, p, cov, r = { [GUID] = row }, a = { [GUID] = candidates } },
	-- "life:<n>" the lifetime totals of the characters of group n { n, upto, r = { [GUID] = row } }
	feature = "security",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 8192,
	officerTool = true,                        -- OFF-01..OFF-09: officers only, on OFFICER once the channel is proven
	restricted = function() return true end,
	authority = function() return true end,
	authorAny = true,                          -- an observation stays valid after its observer was demoted
	owner = function(rec) return Score.ValidWatch(rec) end,
	revision = function(rec) return Score.Revision(rec) end,   -- SEC-20: rev = upto
	admit = function(rec, records) return Score.Admit(rec, records) end,   -- SEC-24
	expires = function(rec, t) return Score.WatchExpired(rec, t) end,
})

-- The owner rule of a `secwatch` record: a part of a week written by its observer itself, or a lifetime record.
function Score.ValidWatch(rec)
	if type(rec) ~= "table" or type(rec.id) ~= "string" then return false end
	local n = rec.id:match("^life:(%d+)$")
	if n then
		for k in pairs(rec) do if not LIFE_KEYS[k] then return false end end
		return tonumber(n) == rec.n and rec.n >= 0 and rec.n < Score.LIFE_GROUPS and Score.ValidWeek(rec.upto)
			and rowsOk(rec.r, 200, ROW)
	end
	for k in pairs(rec) do if not WATCH_KEYS[k] then return false end end
	local o, wk, p = rec.id:match("^w:(.+):(%d%d%d%d%d%d):(%d+)$")
	if not (o and o == rec.o and o == rec.author and tonumber(wk) == rec.wk and tonumber(p) == rec.p) then return false end
	if not (Score.ValidWeek(rec.wk) and rec.p >= 1 and rec.p <= Score.PARTS) then return false end
	if type(rec.cov) ~= "number" or rec.cov < 0 or rec.cov > WEEK_MINUTES + 60 then return false end
	if rec.v ~= nil and rec.v ~= 2 then return false end
	for _, k in ipairs({ "cd", "pc", "pb", "tz" }) do
		local n = rec[k]
		if n ~= nil and (rec.v ~= 2 or type(n) ~= "number" or n ~= floor(n) or n < -200 or n > 10000) then return false end
	end
	if not rowsOk(rec.r, 160, ROW) then return false end
	return rec.a == nil or rowsOk(rec.a, 200, ALT)
end

-- The group of the summary `sc` (SPEC-26 §6.2): "secwatch:<YYYYWW>" (at most 9) or "seclife:<n>" (16).
function Score.WatchGroup(rec)
	if rec.n ~= nil then return "seclife:" .. tostring(rec.n) end
	return "secwatch:" .. tostring(rec.wk)
end

-- SEC-20: a lifetime record's revision is its last week folded.
function Score.Revision(rec)
	if type(rec) == "table" and rec.n ~= nil and Score.ValidWeek(rec.upto) then return rec.upto end
	return nil
end

-- A week's records go KEEP_WEEKS weeks after its end, the same on every client; the lifetime records never.
function Score.WatchExpired(rec, t)
	if type(rec) ~= "table" then return true end
	if rec.n ~= nil then return false end
	if not Score.ValidWeek(rec.wk) then return true end
	return floor(t / DAY) >= sec().WeekStart(rec.wk) + 7 + Score.KEEP_WEEKS * 7
end

-- The week of a weekly record's id, or nil (a lifetime record).
local function weekOfId(id)
	local wk = type(id) == "string" and id:match("^w:.+:(%d%d%d%d%d%d):%d+$")
	return wk and tonumber(wk) or nil
end

-- The observers of week `code` in `records`: { [observer] = cov }.
local function observersOf(records, code)
	local out = {}
	for id, rec in pairs(records) do
		if type(rec) == "table" and weekOfId(id) == code and type(rec.author) == "string" then
			out[rec.author] = max(out[rec.author] or 0, tonumber(rec.cov) or 0)
		end
	end
	return out
end

-- The observers ranked: the most coverage first, then the smallest hash of the GUID.
local function ranked(covs)
	local list = {}
	for o, cov in pairs(covs) do list[#list + 1] = { o = o, cov = cov, h = hash(o) } end
	sort(list, function(a, b)
		if a.cov ~= b.cov then return a.cov > b.cov end
		if a.h ~= b.h then return a.h < b.h end
		return a.o < b.o
	end)
	return list
end
Score.Ranked = ranked

-- SEC-24: true when the observer of the weekly record `rec` is among the COPIES best of its closed week once it is
-- counted; the records of an observer it pushes out are deleted from `records`. A lifetime record is always admitted, and
-- so is every copy of the week in progress: its coverage still grows on each observer at its own moments, and a rule on
-- it would make the officers push each other's copies out at every hourly write (measured in Tests/test_sync_sim.lua,
-- SPEC-10 Q220). The merge counts at most COPIES copies of any week (Score:Copies).
function Score.Admit(rec, records)
	local code = weekOfId(rec and rec.id)
	if not code then return true end
	if code >= sec().WeekOf(now()) then return true end
	local covs = observersOf(records, code)
	local o = rec.author
	covs[o] = max(covs[o] or 0, tonumber(rec.cov) or 0)
	local list = ranked(covs)
	if #list <= Score.COPIES then return true end
	local keep = {}
	for i = 1, Score.COPIES do keep[list[i].o] = true end
	if not keep[o] then
		state.stats.refused = state.stats.refused + 1
		return false
	end
	local gone = {}
	for id, r in pairs(records) do
		if weekOfId(id) == code and not keep[r.author] then gone[#gone + 1] = id end
	end
	for _, id in ipairs(gone) do
		records[id] = nil
		state.stats.trimmed = state.stats.trimmed + 1
		if ns.Bus then ns.Bus:Emit("STORE_CHANGED", "secwatch", id, "remote") end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The merge of the copies (SEC-23, Q208)
---------------------------------------------------------------------------------------------------------------------
local function decode(row, v2) return sec().Decode(row, sec().FIELDS, v2) end

-- The copies of week `code`: { [observer] = { cov, rows = { [GUID] = row string } } }; this client's own copy comes from
-- its own data (the freshest), the others from the records. At most COPIES, the rule of SEC-24.
function Score:Copies(code)
	local by = {}
	local me = myGUID()
	local records = store():Records("secwatch")
	for id, rec in pairs(records) do
		if weekOfId(id) == code and type(rec.r) == "table" and type(rec.author) == "string" then
			local e = by[rec.author]
			if not e then e = { cov = 0, rows = {} } by[rec.author] = e end
			e.cov = max(e.cov, tonumber(rec.cov) or 0)
			if rec.v == 2 then e.v, e.head = 2, { cd = rec.cd, pc = rec.pc, pb = rec.pb, tz = rec.tz } end
			for guid, row in pairs(rec.r) do
				local held = e.rows[guid]
				if not held or decode(row).m > decode(held).m then e.rows[guid] = row end   -- a part written before a move
			end
		end
	end
	local data = sec() and sec():Peek()
	local own = me and data and type(data.w) == "table" and data.w[code]
	if own and type(own.r) == "table" then
		by[me] = { cov = tonumber(own.cov) or 0, rows = own.r, v = own.v }
		if own.v == 2 then by[me].head = { cd = own.cd, pc = own.pc, pb = own.pb, tz = own.tz } end
	end
	local covs = {}
	for o, e in pairs(by) do covs[o] = e.cov end
	local list = ranked(covs)
	local out = {}
	for i = 1, min(#list, Score.COPIES) do out[list[i].o] = by[list[i].o] end
	return out, #list
end

-- The merged week `code`: { cov = the highest coverage of the copies, rows = { [GUID] = decoded row }, from = { [GUID] =
-- observer }, copies }. Kept while nothing changed (and at most a few seconds).
function Score:Merged(code)
	local c = state.merged[code]
	local t = compat().Now()
	if c and c.version == state.version and t - c.at < 5 then return c end
	local copies, total = self:Copies(code)
	local best, from, cov = {}, {}, 0
	local covOf, hashOf = {}, {}
	local heads, pcMax = {}, {}   -- the header of each copy of format 2; the highest band coverage per band (SEC-32)
	for o, e in pairs(copies) do
		covOf[o], hashOf[o] = e.cov, hash(o)
		cov = max(cov, e.cov)
		if e.head then
			heads[o] = e.head
			local pb = tonumber(e.head.pb)
			if pb then pcMax[pb] = max(pcMax[pb] or 0, tonumber(e.head.pc) or 0) end
		end
	end
	for o, e in pairs(copies) do
		for guid, row in pairs(e.rows) do
			local r = decode(row, e.v == 2)
			local held = best[guid]
			local win = not held
			if held then
				local h = from[guid]
				if r.m ~= held.m then win = r.m > held.m
				elseif covOf[o] ~= covOf[h] then win = covOf[o] > covOf[h]
				elseif hashOf[o] ~= hashOf[h] then win = hashOf[o] < hashOf[h]
				else win = o < h end
			end
			if win then best[guid], from[guid] = r, o end
		end
	end
	c = { at = t, version = state.version, cov = cov, rows = best, from = from, copies = total, heads = heads, pcMax = pcMax }
	state.merged[code] = c
	return c
end

-- The weeks of the window that holds `t`, newest first.
function Score.WindowWeeks(t)
	local out = {}
	for k = 0, Score.WINDOW_WEEKS - 1 do out[#out + 1] = sec().WeekOf(t - k * 7 * DAY) end
	return out
end

local function popcount7(n)
	local c = 0
	for i = 0, 6 do if floor(n / 2 ^ i) % 2 == 1 then c = c + 1 end end
	return c
end

-- The prime band's length in minutes a day (SEC-32), 24 hours when start and end are the same.
local function bandMinutes()
	local B = sec().BAND
	local h = (B[2] - B[1]) % 24
	return (h == 0 and 24 or h) * 60
end

-- The days of week `code` that count in a window that ends at `t`: 7, fewer for the week in progress.
local function weekDays(code, t)
	return max(0, min(7, t / DAY - sec().WeekStart(code)))
end

local function newWindow()
	local w = {}
	for _, f in ipairs(SUM) do w[f] = 0 end
	w.l0, w.l1, w.zt = 0, 0, 0
	-- format 2 (SPEC-26 §3.9): check-in days and the days they were observed on, the prime band (minutes in it, observed
	-- minutes and sessions of the weeks recorded with the band in use, the guild's coverage of the band and the minutes the
	-- band lasted), the login buckets, and what was shed
	w.ckDays, w.obsDays = 0, 0
	w.pmP, w.pmT, w.pmS, w.pcSum, w.pcDen = 0, 0, 0, 0, 0
	w.rgN, w.rgB = 0, {}
	return w
end

-- Adds the format-2 data of one week `code` (merged week `M`, the character's row `r` or nil) to the window `w` that ends at `t`.
local function addV2(w, M, r, guid, code, t)
	local key = sec().BandKey()
	local pc = M.pcMax and M.pcMax[key]
	if pc then
		w.pcSum = w.pcSum + pc
		w.pcDen = w.pcDen + bandMinutes() * weekDays(code, t)
	end
	if not (r and r.v2) then return end
	local head = M.heads and M.heads[M.from[guid]]
	if not head and M.heads then head = select(2, next(M.heads)) end
	local complete = r.h1 + r.h2 + r.h3 + r.h4 + r.h5
	if type(r.d) == "number" then
		w.ckDays = w.ckDays + (sec().CheckinDays(r.d) or 0)
		w.obsDays = w.obsDays + popcount7(floor(tonumber(head and head.cd) or 0))
	elseif r.d == false then w.shedD = true end
	if type(r.pm) == "number" and head and tonumber(head.pb) == key then
		w.pmP, w.pmT, w.pmS = w.pmP + r.pm, w.pmT + r.m, w.pmS + r.c + complete
	elseif r.pm == false then w.shedPm = true end
	if type(r.rg) == "string" then
		for _, e in ipairs(sec().RgParse(r.rg)) do w.rgB[e[1]] = (w.rgB[e[1]] or 0) + e[2] end
		w.rgN = w.rgN + complete
	elseif r.rg == false then w.shedRg = true end
end

-- The window of `guid`: the sums of its merged weekly rows (plus l0 at the start, l1 at the end, zt the most voted
-- known zone), the guild's coverage in minutes, and the number of weeks it was seen.
function Score:Window(guid, t)
	t = t or now()
	local w = newWindow()
	local cov, seen, votes = 0, 0, {}
	local weeks = Score.WindowWeeks(t)
	for i = #weeks, 1, -1 do   -- oldest first
		local M = self:Merged(weeks[i])
		cov = cov + M.cov
		local r = M.rows[guid]
		addV2(w, M, r, guid, weeks[i], t)
		if r then
			seen = seen + 1
			for _, f in ipairs(SUM) do w[f] = w[f] + (r[f] or 0) end
			if w.l0 == 0 and r.l0 > 0 then w.l0 = r.l0 end
			if r.l1 > 0 then w.l1 = r.l1 end
			if r.zt > 0 then votes[r.zt] = (votes[r.zt] or 0) + r.zq end
		end
	end
	local top = 0
	for index, n in pairs(votes) do
		if n > top or (n == top and index < w.zt) then w.zt, top = index, n end
	end
	return w, cov, seen
end

---------------------------------------------------------------------------------------------------------------------
-- The score (SPEC-26 §5)
---------------------------------------------------------------------------------------------------------------------
local function clamp(n, lo, hi) return max(lo, min(hi, n)) end

-- The score of a window `w` (sums as Score:Window gives them) with the cross signals `x` = { top = the maximum level,
-- group = minutes grouped with other accounts, account = "proved" | "note" | nil, alternation = true when a partner is
-- suggested }. Returns the score 0..100 and the parts: each raising signal's value 0..1 and points, each lowering one's
-- points. Pure.
function Score.Compute(w, x)
	local W = Score.WEIGHTS_V1
	x = x or {}
	local top = x.top or 60
	local complete = w.h1 + w.h2 + w.h3 + w.h4 + w.h5
	local sessions = complete + w.c
	local short, long = w.h1 + w.h2, w.h4 + w.h5
	local level = max(w.l0, w.l1)
	local atTop = level >= top
	local gained = (w.l0 > 0 and w.l1 > 0) and max(0, w.l1 - w.l0) or 0
	local p = {}
	p.short = 0
	if complete >= Score.MIN_SESSIONS then
		local f = long == 0 and 1 or (long == 1 and 0.5 or 0)
		p.short = (short / complete) * min(1, short / W.shortFull) * f
	end
	p.stagnant = 0
	if not atTop and w.l0 >= 1 then p.stagnant = sec().Stagnation(w.l0, w.l1, w.m, top) or 0 end
	p.zones = 0
	if w.m >= Score.MIN_MINUTES then p.zones = min(1, (w.zc + (gained == 0 and w.zn or 0)) / w.m) end
	p.silent = sessions >= Score.MIN_SESSIONS and max(0, 1 - w.g / sessions) or 0
	p.raidOut = 0
	if w.ro >= 30 then p.raidOut = min(1, w.ro / W.raidOutFull) * (w.ri > 0 and 0.25 or 1) end
	local weights = { short = W.short, stagnant = atTop and 0 or W.stagnant, zones = atTop and W.zonesTop or W.zones,
		silent = W.silent, raidOut = W.raidOut }
	local raise, points = 0, {}
	for k, weight in pairs(weights) do
		points[k] = weight * p[k]
		raise = raise + points[k]
	end
	points.group = min(W.groupMax, floor((x.group or 0) / W.groupEvery))
	points.account = (x.account == "proved" and W.account) or (x.account == "note" and W.accountNote) or 0
	points.alternation = x.alternation and W.alternation or 0
	points.raidIn = min(W.raidInMax, floor(w.ri / W.raidInEvery))
	local lower = points.group + points.account + points.alternation + points.raidIn
	return clamp(floor(raise - lower + 0.5), 0, 100), { values = p, points = points, raise = raise, lower = lower,
		atTop = atTop, sessions = sessions, complete = complete, short = short, long = long, gained = gained }
end

-- The light of a score: "green", "yellow" or "red".
function Score.LightOf(s)
	if s >= Score.LIGHTS.red then return "red" end
	if s >= Score.LIGHTS.yellow then return "yellow" end
	return "green"
end

-- SEC-17: true when the window has enough for a score; false plus "unseen" | "sessions" | "minutes" | "coverage".
function Score.Enough(w, cov)
	local sessions = w.c + w.h1 + w.h2 + w.h3 + w.h4 + w.h5
	if sessions == 0 and w.m == 0 then return false, "unseen" end
	if sessions < Score.MIN_SESSIONS then return false, "sessions" end
	if w.m < Score.MIN_MINUTES then return false, "minutes" end
	if (cov or 0) < Score.MIN_COVERAGE then return false, "coverage" end
	return true
end

-- The account link of `guid` for the score: "proved", "note" or nil, and the link itself.
local function accountOf(guid)
	local X = cross()
	local link = X and X:AccountLink(guid)
	if not link then return nil, nil end
	return link.proved and "proved" or "note", link
end

-- The suggested alternation partner of `guid` over every observer's candidates (SPEC-26 §3.8): per partner the copy with
-- the most alternations in the window; seen together by any observer discards it (it disproves one game account).
function Score:Partner(guid, t)
	local X = cross()
	if not X then return nil end
	t = t or now()
	local best = {}
	local function take(list)
		for _, c in ipairs(list) do
			local b = best[c.guid]
			if not b then best[c.guid] = { guid = c.guid, count = c.count, days = c.days, together = c.together,
				sameAccount = c.sameAccount }
			else
				b.together = b.together or c.together
				if c.count > b.count or (c.count == b.count and c.days > b.days) then b.count, b.days = c.count, c.days end
			end
		end
	end
	take(X:Candidates(guid, t))
	local me = myGUID()
	for o, alts in pairs(self:AltCopies()) do
		if o ~= me and alts[guid] then take(X:CandidatesOf(guid, X.DecodeAlt(alts[guid]), t)) end
	end
	local pick
	for _, c in pairs(best) do
		if not c.together and not c.sameAccount and c.count >= X.MIN_COUNT and c.days >= X.MIN_DAYS then
			if not pick or c.count > pick.count or (c.count == pick.count and c.guid < pick.guid) then pick = c end
		end
	end
	return pick and { guid = pick.guid, count = pick.count, days = pick.days } or nil
end

-- The alternation candidates of the other observers: the `a` of each observer's newest week. { [observer] = { [GUID] = s } }
function Score:AltCopies()
	local c = state.alt
	local t = compat().Now()
	if c and c.version == state.version and t - c.at < 5 then return c.byObserver end
	local newest, by = {}, {}
	for id, rec in pairs(store():Records("secwatch")) do
		local code = weekOfId(id)
		if code and type(rec.a) == "table" then
			local o = rec.author
			if not newest[o] or code > newest[o] then newest[o], by[o] = code, {} end
			if code == newest[o] then for guid, s in pairs(rec.a) do by[o][guid] = s end end
		end
	end
	state.alt = { version = state.version, at = t, byObserver = by }
	return by
end

-- The label of `guid`: { label, reason, by, at } or nil.
function Score:Label(guid)
	local S = store()
	if not (S and S.IsActive("seclabel")) then return nil end
	local rec = S:Get("seclabel", guid)
	if not (rec and Score.LABELS[rec.l]) then return nil end
	return { label = rec.l, reason = rec.r, by = rec.author, at = rec.time }
end

-- The lifetime row of `guid` from the shared records (decoded; zeros when none) and the record's last week folded.
function Score:LifeRow(guid)
	local S = store()
	local rec = S and S:Get("secwatch", "life:" .. (hash(guid) % Score.LIFE_GROUPS))
	local row = rec and type(rec.r) == "table" and rec.r[guid]
	return sec().Decode(row, sec().LIFE), rec and rec.upto or nil, row
end

-- Everything about `guid` at `t`: { guid, light, score (nil when grey), raw (the computed score, also when grey, cleared
-- or malicious), why (grey), parts, window, coverage, group, account, link, partner, label, long, first }.
function Score:Of(guid, t)
	t = t or now()
	if v2On() then return self:Of2(guid, t) end
	local w, cov, seen = self:Window(guid, t)
	local X = cross()
	local res = { guid = guid, window = w, coverage = cov, seen = seen }
	res.group = X and X:GroupWindow(guid, t) or 0
	res.account, res.link = accountOf(guid)
	res.partner = self:Partner(guid, t)
	res.raw, res.parts = Score.Compute(w, { top = maxLevel(), group = res.group, account = res.account,
		alternation = res.partner ~= nil })
	local ok, why = Score.Enough(w, cov)
	if ok then res.light, res.score = Score.LightOf(res.raw), res.raw else res.light, res.why = "grey", why end
	res.label = self:Label(guid)
	if res.label then
		if res.label.label == "malicious" then res.light = "malicious"
		elseif Score.CLEARS[res.label.label] then res.light = "cleared" end
	end
	local life, upto, held = self:LifeRow(guid)
	if held then res.long, res.first = life.L / 10, life.fw end
	return res
end

---------------------------------------------------------------------------------------------------------------------
-- The score v2 (issue #829, ADR 0053; SPEC-26 §5): nine signals in five families, N/A is never 0, the red gate, the alt rule
---------------------------------------------------------------------------------------------------------------------

-- Social-index coverage (Q341): the share of the comparable characters whose account is known through Accord, because the
-- group time of a member without the addon is only seen when a companion runs it. Replaceable by the tests.
function Score.SocialCoverage(guids)
	local A = ns.Accounts
	if not (A and A.TokenOf) then return 0 end
	local known = 0
	for _, g in ipairs(guids) do if A:TokenOf(g) then known = known + 1 end end
	return #guids > 0 and known / #guids or 0
end

-- The comparison cohort of the weeks `weeks` (SPEC-26 §3.9, Q341): per character the observed minutes, the sessions and the
-- highest level, the observed minutes of the characters with at least 3 sessions in each level class (sorted), whether any
-- guild raid was observed and the social-index coverage. Computed when the score is computed, kept while nothing changes.
function Score:Cohort(weeks, t)
	local key = concat(weeks, ",")
	state.cohort = state.cohort or {}
	local c = state.cohort[key]
	local at = compat().Now()
	if c and c.version == state.version and at - c.at < 5 then return c end
	local top = maxLevel()
	local by, raid = {}, false
	for _, code in ipairs(weeks) do
		local M = self:Merged(code)
		for guid, r in pairs(M.rows) do
			local e = by[guid]
			if not e then e = { m = 0, n = 0, lv = 0 } by[guid] = e end
			e.m = e.m + r.m
			e.n = e.n + r.c + r.h1 + r.h2 + r.h3 + r.h4 + r.h5
			e.lv = max(e.lv, r.l0, r.l1)
			if r.ro + r.ri > 0 then raid = true end
		end
	end
	local lists, ok = { top = {}, low = {} }, {}
	for guid, e in pairs(by) do
		e.top = e.lv >= top
		if e.n >= Score.MIN_SESSIONS then
			local list = lists[e.top and "top" or "low"]
			list[#list + 1] = e.m
			ok[#ok + 1] = guid
		end
	end
	sort(lists.top) sort(lists.low)
	c = { at = at, version = state.version, byGuid = by, lists = lists, raid = raid, count = #ok, social = Score.SocialCoverage(ok) }
	state.cohort[key] = c
	return c
end

-- `Gm`: the median of the observed minutes of the cohort's characters of the same level class, the character itself left
-- out. Returns the median, or nil and the number of comparable characters (fewer than 10: the signal is N/A, Q341).
function Score.CohortMedian(c, guid, isTop)
	local list = c.lists[isTop and "top" or "low"]
	local n, skip = #list, nil
	local e = c.byGuid[guid]
	if e and e.n >= Score.MIN_SESSIONS and e.top == (isTop and true or false) then
		local lo, hi = 1, n   -- the first position of this character's own minutes
		while lo < hi do
			local mid = floor((lo + hi) / 2)
			if list[mid] < e.m then lo = mid + 1 else hi = mid end
		end
		skip, n = lo, n - 1
	end
	if n < Score.V2.cohortMin then return nil, n end
	local function at(k) if skip and k >= skip then return list[k + 1] end return list[k] end
	if n % 2 == 1 then return at((n + 1) / 2), n end
	return (at(n / 2) + at(n / 2 + 1)) / 2, n
end

-- The observed minutes of the account `acct` (a key of Accounts:AccountKey) in a cohort: its proved characters together.
local function accountMinutes(c, acct)
	local A = ns.Accounts
	local chars = A and A.ProvedChars and A:ProvedChars(acct) or { acct }
	local m = 0
	for _, g in ipairs(chars) do
		local e = c.byGuid[g]
		if e then m = m + e.m end
	end
	return m
end

-- The companions of a character as the score reads them: { { minutes, own } } (the minutes grouped with that other account
-- and the account's own observed minutes in the window, for the cohort rule of Q344).
local function companionsOf(c, per)
	local list = {}
	for acct, minutes in pairs(per or {}) do list[#list + 1] = { minutes = minutes, own = accountMinutes(c, acct) } end
	return list
end

-- The score v2 of a window `w` (sums as Score:Window gives them, with the format-2 data) and the cross signals `x` = { top =
-- the maximum level, Gm, cohortN, social (the cohort's numbers), raidSeen (a guild raid was observed), group (minutes grouped
-- with other accounts), companions (companionsOf), account = "proved" | "note" | nil, alternation = true when a partner is
-- suggested }. Returns S (0..100, shown) and the parts: every signal (a value and points, or n/a with the reason, or off),
-- the points of each family, S0 (before the alt deduction), the deductions and what SEC-29 and the red gate need. Pure.
function Score.Compute2(w, x)
	local V, W = Score.V2, Score.WEIGHTS
	x = x or {}
	local top = x.top or 60
	local complete = w.h1 + w.h2 + w.h3 + w.h4 + w.h5
	local sessions = complete + w.c
	local short, long = w.h1 + w.h2, w.h4 + w.h5
	local level = max(w.l0, w.l1)
	local atTop = level >= top
	local gained = (w.l0 > 0 and w.l1 > 0) and max(0, w.l1 - w.l0) or 0
	local weights = { short = W.short, checkin = W.checkin, prime = W.prime, regular = W.regular, isolation = W.isolation,
		raidAvoid = W.raidAvoid, stalled = atTop and 0 or W.stalled, zones = atTop and W.zonesTop or W.zones, silent = W.silent }
	local sig, extra = {}, {}
	local function na(key, why, a, b) sig[key] = { na = true, why = why, a = a, b = b } end
	local function value(key, v) sig[key] = { value = v, points = weights[key] * v } end

	if complete < Score.MIN_SESSIONS then na("short", "sessions", Score.MIN_SESSIONS, complete)
	else
		local f = long == 0 and 1 or (long == 1 and 0.5 or 0)
		value("short", (short / complete) * min(1, short / V.shortFull) * f)
	end

	if w.obsDays < V.checkinMinDays then na("checkin", w.shedD and "shed" or "days", V.checkinMinDays, w.obsDays)
	else
		extra.C, extra.D = w.ckDays, w.obsDays
		value("checkin", w.ckDays >= V.checkinMinC and min(1, w.ckDays / (V.checkinFull * w.obsDays)) or 0)
	end

	local cover = w.pcDen > 0 and w.pcSum / w.pcDen or 0
	if w.pmS < V.primeSessions then na("prime", w.shedPm and "shed" or "sessions", V.primeSessions, w.pmS)
	elseif cover < V.primeCover then na("prime", "primecov", floor(cover * 100 + 0.5), floor(V.primeCover * 100 + 0.5))
	elseif w.pmT <= 0 then na("prime", "minutes", Score.MIN_MINUTES, 0)
	else value("prime", clamp(1 - w.pmP / (V.primeShare * w.pmT), 0, 1)) end

	if w.rgN < V.regularSessions then na("regular", w.shedRg and "shed" or "sessions", V.regularSessions, w.rgN)
	else
		local counts = {}
		for _, n in pairs(w.rgB) do counts[#counts + 1] = n end
		sort(counts, function(a, b) return a > b end)
		local topSum = 0
		for i = 1, min(4, #counts) do topSum = topSum + counts[i] end
		topSum = min(topSum, w.rgN)
		extra.rgTop, extra.R = topSum, topSum / w.rgN
		value("regular", clamp((extra.R - V.regularLo) / V.regularSpan, 0, 1))
	end

	if x.Gm == nil then
		if (x.cohortN or 0) < V.cohortMin then na("isolation", "cohort", x.cohortN or 0, V.cohortMin)
		else na("isolation", "social", floor((x.social or 0) * 100 + 0.5), floor(V.socialMin * 100 + 0.5)) end
	elseif (x.social or 0) < V.socialMin then na("isolation", "social", floor((x.social or 0) * 100 + 0.5), floor(V.socialMin * 100 + 0.5))
	else
		local lowActivity = x.Gm > 0 and clamp(1 - w.m / x.Gm, 0, 1) or 0
		value("isolation", lowActivity * clamp(1 - (x.group or 0) / V.isolationGroup, 0, 1))
	end

	if not x.raidSeen then na("raidAvoid", "raid")
	else value("raidAvoid", w.ro >= V.raidMin and min(1, w.ro / V.raidFull) * (w.ri > 0 and 0.25 or 1) or 0) end

	if atTop then sig.stalled = { off = true }
	elseif w.l0 < 1 then na("stalled", "level")
	else value("stalled", sec().Stagnation(w.l0, w.l1, w.m, top) or 0) end

	if w.m < Score.MIN_MINUTES then na("zones", "minutes", Score.MIN_MINUTES, floor(w.m + 0.5))
	else value("zones", min(1, (w.zc + (gained == 0 and w.zn or 0)) / w.m)) end

	if sessions < Score.MIN_SESSIONS then na("silent", "sessions", Score.MIN_SESSIONS, sessions)
	else value("silent", max(0, 1 - w.g / sessions)) end

	local raise, fam, evaluable, computable, naCount = 0, {}, {}, 0, 0
	for _, f in ipairs(Score.FAMILY_ORDER) do fam[f] = 0 end
	for _, k in ipairs(Score.SIGNALS) do
		local e = sig[k]
		e.family, e.weight = Score.FAMILIES[k], weights[k]
		if e.na then naCount = naCount + 1
		elseif not e.off then
			raise = raise + e.points
			fam[e.family] = fam[e.family] + e.points
			evaluable[e.family] = true
			computable = computable + e.weight
		end
	end
	local nf, strong = 0, 0
	for _, f in ipairs(Score.FAMILY_ORDER) do
		if evaluable[f] then nf = nf + 1 end
		if fam[f] >= V.gatePoints then strong = strong + 1 end
	end

	-- the deductions, all capped (§5.1)
	local gpoints, gcount = 0, 0
	for _, c in ipairs(x.companions or {}) do
		if x.Gm == nil or (c.own or 0) >= x.Gm then   -- a companion counts only if it is itself busy (Q344)
			local p = min(V.groupPerCompanion, floor((c.minutes or 0) / V.groupEvery))
			if p >= 1 then gcount, gpoints = gcount + 1, gpoints + p end
		end
	end
	local group = gcount >= V.groupCompanions and min(V.groupCap, gpoints) or 0
	local raidIn = min(V.raidInMax, floor(w.ri / V.raidInEvery))
	local alt = (x.account == "proved" and V.altProved or (x.account == "note" and V.altNote or 0))
		+ (x.alternation and V.altPartner or 0)
	alt = min(V.altCap, alt)
	local s0 = raise - group - raidIn
	local s = clamp(floor(s0 - alt + 0.5), 0, 100)
	return s, { signals = sig, raise = raise, fam = fam, nf = nf, strong = strong, computable = computable, naCount = naCount,
		group = group, groupCompanions = gcount, raidIn = raidIn, alt = alt, lower = group + raidIn + alt, s0 = s0,
		overall = nf >= V.needFamilies and computable >= V.needWeight, atTop = atTop, sessions = sessions, complete = complete,
		short = short, long = long, gained = gained, C = extra.C, D = extra.D, R = extra.R, rgTop = extra.rgTop,
		Gm = x.Gm, cohortN = x.cohortN }
end

-- The light of a v2 score (SEC-26, SEC-27): red needs S0 of 65 or more AND at least two families with 8 points each, decided
-- on S0 before the alt deduction; a total of 65 or more that fails the gate is yellow (and the second return value true).
function Score.Light2(parts, s)
	local V = Score.V2
	if floor(parts.s0 + 0.5) >= Score.LIGHTS.red then
		if parts.strong >= V.gateFamilies then return "red" end
		return "yellow", true
	end
	if s >= Score.LIGHTS.yellow then return "yellow" end
	return "green"
end

-- Everything about `guid` at `t` with the rules of the score v2 (the same shape as the first version's result, plus `v2`,
-- the signals in `parts.signals`, `held` (a total of 65 held back by the gate), `capped` (SEC-28), `verifiedAlt`, `long1` and
-- `long2` with `weeks2` the two long-term scores, never added).
function Score:Of2(guid, t)
	local w, cov, seen = self:Window(guid, t)
	local X = cross()
	local res = { guid = guid, window = w, coverage = cov, seen = seen, v2 = true }
	res.group = X and X:GroupWindow(guid, t) or 0
	res.account, res.link = accountOf(guid)
	res.partner = self:Partner(guid, t)
	local c = self:Cohort(Score.WindowWeeks(t), t)
	local top = maxLevel()
	local Gm, n = Score.CohortMedian(c, guid, max(w.l0, w.l1) >= top)
	local x = { top = top, Gm = Gm, cohortN = n, social = c.social, raidSeen = c.raid, group = res.group,
		companions = companionsOf(c, X and X:CompanionsWindow(guid, t)), account = res.account, alternation = res.partner ~= nil }
	res.raw, res.parts = Score.Compute2(w, x)
	res.label = self:Label(guid)
	local ok, why = Score.Enough(w, cov)
	if ok and not res.parts.overall then
		ok, why = false, res.parts.nf < Score.V2.needFamilies and "families" or "weight"
	end
	if ok then
		res.score = res.raw
		res.light, res.held = Score.Light2(res.parts, res.raw)
		-- SEC-28: a declared and verified alt (a proved account link nobody contests) is yellow at most; the raw score stays
		res.verifiedAlt = res.account == "proved" and not (res.label and (res.label.label == "suspected" or res.label.label == "malicious"))
		if res.verifiedAlt and res.light == "red" then res.light, res.capped = "yellow", true end
	else res.light, res.why = "grey", why end
	if res.label then
		if res.label.label == "malicious" then res.light = "malicious"
		elseif Score.CLEARS[res.label.label] then res.light = "cleared" end
	end
	local life, _, held = self:LifeRow(guid)
	if held then
		res.first = life.fw
		if life.L > 0 or not life.n2 then res.long1 = life.L / 10 end
		if (life.n2 or 0) >= Score.V2.longMin and life.L2 then res.long2, res.weeks2 = life.L2 / 10, life.n2 end
	end
	return res
end

-- The single-week score of rule 2 (SPEC-26 §4.4, Q349): the rules of §5 on one week `code` alone (`r` is the character's row
-- of that week decoded for format 2), with that week's cohort, group time and account. nil when the week has too little of the
-- character (under 3 sessions or 30 minutes) or SEC-29 fails (it then decays nothing). Security:StampScores stores it as `sw`.
function Score:WeekOnly2(r, code, guid)
	if type(r) ~= "table" or not Score.ValidWeek(code) then return nil end
	local t = (sec().WeekStart(code) + 7) * DAY - 1
	local M = self:Merged(code)
	local w = newWindow()
	for _, f in ipairs(SUM) do w[f] = r[f] or 0 end
	w.l0, w.l1 = r.l0 or 0, r.l1 or 0
	local sessions = w.c + w.h1 + w.h2 + w.h3 + w.h4 + w.h5
	if sessions < Score.MIN_SESSIONS or w.m < Score.MIN_MINUTES then return nil end
	addV2(w, M, r, guid, code, t)
	local X = cross()
	local c = self:Cohort({ code }, t)
	local top = maxLevel()
	local Gm, n = Score.CohortMedian(c, guid, max(w.l0, w.l1) >= top)
	local account = guid and accountOf(guid) or nil
	local partner = guid and self:Partner(guid, t) or nil
	local x = { top = top, Gm = Gm, cohortN = n, social = c.social, raidSeen = c.raid, group = (X and guid) and X:GroupWeek(guid, code) or 0,
		companions = companionsOf(c, (X and guid) and X:CompanionsWeek(guid, code) or nil), account = account, alternation = partner ~= nil }
	local s, parts = Score.Compute2(w, x)
	if not parts.overall then return nil end
	return s
end

-- The score of one folded week alone (the decay of the long-term score, SPEC-26 §4.4), or nil when the week has not enough
-- of the character to count (it then decays nothing).
function Score:WeekOnly(r, code, guid)
	local w = {}
	for _, f in ipairs(SUM) do w[f] = r[f] or 0 end
	w.l0, w.l1 = r.l0 or 0, r.l1 or 0
	local sessions = w.c + w.h1 + w.h2 + w.h3 + w.h4 + w.h5
	if sessions < Score.MIN_SESSIONS or w.m < Score.MIN_MINUTES then return nil end
	local X = cross()
	local group = (X and guid) and X:GroupWeek(guid, code) or 0
	local account = guid and accountOf(guid) or nil
	local partner = guid and self:Partner(guid, (sec().WeekStart(code) + 7) * DAY - 1) or nil
	return (Score.Compute(w, { top = maxLevel(), group = group, account = account, alternation = partner ~= nil }))
end

---------------------------------------------------------------------------------------------------------------------
-- The facts (SPEC-26 §5.4)
---------------------------------------------------------------------------------------------------------------------
local function nameOf(guid)
	local R = ns.Roster
	local e = R and guid and R:ByGUID(guid)
	return e and e.name or nil
end

local function pct(a, b) if not b or b <= 0 then return 0 end return floor(100 * a / b + 0.5) end

local function duration(minutes)
	local s = floor(minutes * 60 + 0.5)
	return L("SEC_DURATION"):format(floor(s / 60), s % 60)
end

local function weekText(code) return ("%d-%02d"):format(floor(code / 100), code % 100) end

-- The word of a result's light.
function Score.Word(res) return L(Score.WORDS[res.light] or "SEC_LIGHT_GREY") end

-- The lines of the tooltip of `guid` at `t` (or of a result of Score:Of), in the language of the interface. Lines without
-- data are left out; the last one is always the hint.
function Score:Facts(guid, t)
	local res = type(guid) == "table" and guid or self:Of(guid, t)
	if res.v2 then return self:Facts2(res, t) end
	t = t or now()
	local w, p = res.window, res.parts
	local lines = {}
	local function add(s) lines[#lines + 1] = s end
	if res.score and res.light ~= "cleared" then add(L("SEC_FACT_HEAD"):format(Score.Word(res), res.score))
	else add(Score.Word(res)) end
	if res.why then   -- not enough data: why (SEC-17)
		if res.why == "unseen" then add(L("SEC_NOT_SEEN"))
		elseif res.why == "sessions" then add(L("SEC_GREY_SESSIONS"):format(p.sessions))
		elseif res.why == "minutes" then add(L("SEC_GREY_MINUTES"):format(floor(w.m + 0.5)))
		elseif res.why == "coverage" then add(L("SEC_GREY_COVERAGE"):format(floor(res.coverage / 60))) end
	end
	if res.light == "cleared" then add(L("SEC_FACT_CLEARED"):format(res.raw)) end
	local span = (t / 60) - ((ns.SecurityCross and ns.SecurityCross.WindowStart(t) or floor(t / DAY)) * 1440)
	add(L("SEC_FACT_WINDOW"):format(floor(res.coverage / 60), pct(res.coverage, span)))
	if p.sessions > 0 then
		add(L("SEC_FACT_SESSIONS"):format(p.sessions, duration(w.m / p.sessions), p.short, p.long))
	end
	if w.m > 0 or w.l1 > 0 then
		local hours = w.m / 60
		if p.atTop then add(L("SEC_FACT_LEVELS_TOP"):format(hours, max(w.l0, w.l1)))
		else
			local lph = sec().LevelsPerHour(w.l0, w.l1, w.m)
			add(L("SEC_FACT_LEVELS"):format(hours, w.l0, w.l1, lph and ("%.1f"):format(lph) or "-"))
		end
	end
	if w.m > 0 then
		local place = ""
		local Z = ns.SecurityZones
		local zone = w.zt > 0 and Z and Z.NameOf and Z:NameOf(w.zt)
		if zone then
			local share = (w.zc + w.zn) / w.m
			place = (share >= 0.9 and L("SEC_FACT_ALWAYS") or L("SEC_FACT_MOSTLY")):format(zone)
		end
		local line = L("SEC_FACT_ZONES"):format(pct(w.zc, w.m), place, pct(w.zi, w.m))
		if w.zn > 0 then line = line .. L("SEC_FACT_STARTING"):format(pct(w.zn, w.m)) end
		add(line)
	end
	add(L("SEC_FACT_GROUP"):format(floor(res.group + 0.5)))
	add(L("SEC_FACT_CHAT"):format(w.g))
	if w.ro > 0 then add(L("SEC_FACT_RAID_OUT"):format(floor(w.ro + 0.5))) end
	if w.ri > 0 then add(L("SEC_FACT_RAID_IN"):format(floor(w.ri + 0.5))) end
	if res.partner then
		add(L("SEC_FACT_ALT"):format(nameOf(res.partner.guid) or res.partner.guid, res.partner.count, res.partner.days))
	end
	if res.link then
		local other = res.link.main ~= res.guid and res.link.main or res.link.with[1]
		add(L(res.account == "proved" and "SEC_FACT_ACCOUNT_PROVED" or "SEC_FACT_ACCOUNT_NOTE"):format(nameOf(other) or tostring(other)))
	else
		add(L("SEC_FACT_ACCOUNT_NONE"))
	end
	if res.long then add(L("SEC_FACT_LONG"):format(floor(res.long + 0.5), weekText(res.first))) end
	if res.label then
		local by = nameOf(res.label.by) or L("SEC_FORMER_OFFICER")
		add(L("SEC_FACT_LABEL"):format(L(Score.LABELS[res.label.label]), by, ns.Dates.Day(res.label.at or 0)))
		if res.label.reason and res.label.reason ~= "" then add(L("SEC_FACT_REASON"):format(res.label.reason)) end
	end
	add(L("SEC_HINT"))
	return lines
end

-- The names of the nine signals and the reasons of an n/a, as keys of the interface texts.
local SIGNAL_TEXT = { short = "SEC_SIG_SHORT", checkin = "SEC_SIG_CHECKIN", prime = "SEC_SIG_PRIME", regular = "SEC_SIG_REGULAR",
	isolation = "SEC_SIG_ISOLATION", raidAvoid = "SEC_SIG_RAID", stalled = "SEC_SIG_STALLED", zones = "SEC_SIG_ZONES",
	silent = "SEC_SIG_SILENT" }
local NA_TEXT = { sessions = "SEC_NA_SESSIONS", days = "SEC_NA_DAYS", primecov = "SEC_NA_PRIME", cohort = "SEC_NA_COHORT",
	social = "SEC_NA_SOCIAL", raid = "SEC_NA_RAID", minutes = "SEC_NA_MINUTES", shed = "SEC_NA_SHED", level = "SEC_NA_LEVEL" }

-- The line of a signal that could not be computed: its name and why (never shown as 0, SPEC-26 §5.1).
function Score.NaLine(key, e)
	local reason = L(NA_TEXT[e.why] or "SEC_NA_SHED")
	if e.a ~= nil then reason = reason:format(e.a, e.b) end
	return L("SEC_FACT_NA"):format(L(SIGNAL_TEXT[key]), reason)
end

-- The facts of a result of the score v2 (§5.4): the same lines as the first version's plus the check-in, prime-time,
-- regularity and isolation lines, the n/a lines, the deductions apart, the gate and the alt cap, the two long-term scores.
function Score:Facts2(res, t)
	t = t or now()
	local w, p, sig = res.window, res.parts, res.parts.signals
	local lines = {}
	local function add(s) lines[#lines + 1] = s end
	if res.score and res.light ~= "cleared" then add(L("SEC_FACT_HEAD"):format(Score.Word(res), res.score))
	else add(Score.Word(res)) end
	if res.why then   -- not enough data: why (SEC-17, SEC-29)
		if res.why == "unseen" then add(L("SEC_NOT_SEEN"))
		elseif res.why == "sessions" then add(L("SEC_GREY_SESSIONS"):format(p.sessions))
		elseif res.why == "minutes" then add(L("SEC_GREY_MINUTES"):format(floor(w.m + 0.5)))
		elseif res.why == "coverage" then add(L("SEC_GREY_COVERAGE"):format(floor(res.coverage / 60)))
		elseif res.why == "families" then add(L("SEC_GREY_FAMILIES"):format(p.nf))
		elseif res.why == "weight" then add(L("SEC_GREY_WEIGHT"):format(floor(p.computable + 0.5))) end
	end
	if res.light == "cleared" then add(L("SEC_FACT_CLEARED"):format(res.raw)) end
	if res.capped then
		local link = res.link
		local other = link and (link.main ~= res.guid and link.main or link.with[1])
		add(L("SEC_FACT_VERIFIED_ALT"):format(res.raw, other and nameOf(other) or "?"))
	end
	if res.held then add(L("SEC_FACT_ONE_KIND")) end
	local span = (t / 60) - ((ns.SecurityCross and ns.SecurityCross.WindowStart(t) or floor(t / DAY)) * 1440)
	add(L("SEC_FACT_WINDOW"):format(floor(res.coverage / 60), pct(res.coverage, span)))
	if p.sessions > 0 then
		add(L("SEC_FACT_SESSIONS"):format(p.sessions, duration(w.m / p.sessions), p.short, p.long))
	end
	if sig.checkin and not sig.checkin.na then add(L("SEC_FACT_CHECKIN"):format(p.C, p.D)) end
	if sig.prime and not sig.prime.na then
		local B = sec().BAND
		add(L("SEC_FACT_PRIME"):format(B[1], B[2], floor(w.pmP + 0.5), floor(w.pmT + 0.5)))
	end
	if sig.regular and not sig.regular.na then add(L("SEC_FACT_REGULAR"):format(p.rgTop, w.rgN)) end
	if w.m > 0 or w.l1 > 0 then
		local hours = w.m / 60
		if p.atTop then add(L("SEC_FACT_LEVELS_TOP"):format(hours, max(w.l0, w.l1)))
		else
			local lph = sec().LevelsPerHour(w.l0, w.l1, w.m)
			add(L("SEC_FACT_LEVELS"):format(hours, w.l0, w.l1, lph and ("%.1f"):format(lph) or "-"))
		end
	end
	if w.m > 0 then
		local place = ""
		local Z = ns.SecurityZones
		local zone = w.zt > 0 and Z and Z.NameOf and Z:NameOf(w.zt)
		if zone then
			local share = (w.zc + w.zn) / w.m
			place = (share >= 0.9 and L("SEC_FACT_ALWAYS") or L("SEC_FACT_MOSTLY")):format(zone)
		end
		local line = L("SEC_FACT_ZONES"):format(pct(w.zc, w.m), place, pct(w.zi, w.m))
		if w.zn > 0 then line = line .. L("SEC_FACT_STARTING"):format(pct(w.zn, w.m)) end
		add(line)
	end
	if sig.isolation and not sig.isolation.na then add(L("SEC_FACT_ISOLATION"):format(floor(w.m + 0.5), floor((p.Gm or 0) + 0.5))) end
	add(L("SEC_FACT_GROUP"):format(floor(res.group + 0.5)))
	add(L("SEC_FACT_CHAT"):format(w.g))
	if w.ro > 0 then add(L("SEC_FACT_RAID_OUT"):format(floor(w.ro + 0.5))) end
	if w.ri > 0 then add(L("SEC_FACT_RAID_IN"):format(floor(w.ri + 0.5))) end
	for _, k in ipairs(Score.SIGNALS) do   -- what could not be computed, and why: never a 0
		if sig[k].na then add(Score.NaLine(k, sig[k])) end
	end
	if p.naCount > 0 then add(L("SEC_FACT_NA_COUNT"):format(p.naCount)) end
	if sig.checkin and not sig.checkin.na and p.C >= Score.V2.checkinMinC then add(L("SEC_FACT_LITTLE_TIME")) end
	if p.group > 0 then add(L("SEC_FACT_DEDUCT_GROUP"):format(p.groupCompanions, p.group)) end
	if p.raidIn > 0 then add(L("SEC_FACT_DEDUCT_RAID"):format(p.raidIn)) end
	if res.partner then
		add(L("SEC_FACT_ALT"):format(nameOf(res.partner.guid) or res.partner.guid, res.partner.count, res.partner.days))
	end
	if res.link then
		local other = res.link.main ~= res.guid and res.link.main or res.link.with[1]
		add(L(res.account == "proved" and "SEC_FACT_ACCOUNT_PROVED" or "SEC_FACT_ACCOUNT_NOTE"):format(nameOf(other) or tostring(other)))
	else
		add(L("SEC_FACT_ACCOUNT_NONE"))
	end
	if p.alt > 0 then add(L("SEC_FACT_DEDUCT_ALT"):format(p.alt)) end
	if res.long1 or res.long2 then   -- the two long-term scores apart, never added or compared (Q349)
		local parts = {}
		if res.long1 then parts[#parts + 1] = L("SEC_FACT_LONG_V1"):format(floor(res.long1 + 0.5)) end
		if res.long2 then parts[#parts + 1] = L("SEC_FACT_LONG_V2"):format(floor(res.long2 + 0.5), res.weeks2) end
		if res.first and res.first > 0 then parts[#parts + 1] = L("SEC_FACT_FIRST"):format(weekText(res.first)) end
		add(concat(parts, " · "))
	end
	if res.label then
		local by = nameOf(res.label.by) or L("SEC_FORMER_OFFICER")
		add(L("SEC_FACT_LABEL"):format(L(Score.LABELS[res.label.label]), by, ns.Dates.Day(res.label.at or 0)))
		if res.label.reason and res.label.reason ~= "" then add(L("SEC_FACT_REASON"):format(res.label.reason)) end
	end
	add(L("SEC_HINT"))
	return lines
end

function Score:FactsText(guid, t) return concat(self:Facts(guid, t), "\n") end

---------------------------------------------------------------------------------------------------------------------
-- Labels (SPEC-26 §7, Q216)
---------------------------------------------------------------------------------------------------------------------
-- `text` cut to at most `n` bytes, never in the middle of a UTF-8 character, without a trailing space.
function Score.CutBytes(text, n)
	if #text <= n then return text end
	local cut = max(0, n)
	while cut > 0 do   -- never cut a UTF-8 character in two
		local b = text:byte(cut + 1)
		if not b or b < 0x80 or b >= 0xC0 then break end
		cut = cut - 1
	end
	return (text:sub(1, cut):gsub(" +$", ""))
end

-- A reason as it is saved: one line, no control characters, trimmed, at most REASON_BYTES bytes (whole characters).
function Score.CleanReason(text)
	text = tostring(text or "")
	text = text:gsub("[\r\n\t]", " "):gsub("[%z\1-\31\127]", ""):gsub("|", "/")
	text = text:gsub("^ +", ""):gsub(" +$", "")
	return Score.CutBytes(text, Score.REASON_BYTES)
end

local LABEL_KEYS = { id = true, author = true, rev = true, time = true, l = true, r = true }

ns.Store.Define("seclabel", {   -- the labels of the guild security (M21.4, SPEC-26 §7): id = character GUID, { l, r }
	feature = "security",
	maxBytes = 512,
	officerTool = true,
	restricted = function() return true end,
	authority = function() return true end,
	authorAny = true,                          -- a label stays valid after its officer was demoted
	owner = function(rec) return Score.ValidLabel(rec) end,
	expires = function(rec, t) return Score.LabelExpired(rec, t) end,
})

function Score.ValidLabel(rec)
	if type(rec) ~= "table" or not guidOk(rec.id) then return false end
	for k in pairs(rec) do if not LABEL_KEYS[k] then return false end end
	if rec.l ~= "" and not Score.LABELS[rec.l] then return false end
	local r = rec.r
	if r ~= nil and (type(r) ~= "string" or #r > Score.REASON_BYTES or r:find("[%z\1-\31\127|]")) then return false end
	if rec.l == "malicious" and (r == nil or r == "") then return false end   -- a grave claim says why (Q203)
	if rec.l == "" and r ~= nil and r ~= "" then return false end
	return true
end

function Score.LabelGroup(rec) return "seclabel:" .. (hash(rec.id) % Score.LABEL_GROUPS) end

function Score.LabelExpired(rec, t)
	return type(rec) ~= "table" or (rec.l == "" and (rec.time or 0) < t - Score.CLEARED_DAYS * DAY)
end

-- true when this client may set a label now (an officer, the switch on, not the demo).
function Score:CanLabel()
	if not (ns.Role and ns.Role:IsOfficer()) then return false, "officer" end
	if ns.Demo and ns.Demo:IsActive() then return false, "demo" end
	local S = store()
	if not (S and S.IsActive("seclabel")) then return false, "off" end
	return true
end

-- Sets the label of `guid` ("suspected" | "verified" | "legit" | "malicious"), with an optional reason (required for
-- "malicious"). Returns the record, or nil plus "officer" | "demo" | "off" | "guid" | "label" | "reason" | a Store reason.
function Score:SetLabel(guid, label, reason)
	local ok, why = self:CanLabel()
	if not ok then return nil, why end
	if not guidOk(guid) then return nil, "guid" end
	if not Score.LABELS[label] then return nil, "label" end
	reason = Score.CleanReason(reason)
	if label == "malicious" and reason == "" then return nil, "reason" end
	-- SEC-35: the reason is the only part of the label that gives way, so that the character fits in 1024 B
	local Sec = sec()
	local data = Sec and Sec:Peek()
	if data and reason ~= "" then
		local held = self:LabelBytes(guid)
		local base = ns.Config.EstimateSize({ id = guid, author = myGUID() or "", rev = 99999999, time = 4294967295, l = label }) + 8
		local room = Sec.BUDGET - (Sec:CharBytes(guid) - held) - base
		if room < #reason then reason = Score.CutBytes(reason, max(label == "malicious" and 1 or 0, room)) end
	end
	local rec, err = store():Put("seclabel", guid, { l = label, r = reason ~= "" and reason or nil })
	if rec then self:Changed() end
	return rec, err
end

-- SEC-35 (step 6 of Security.Fit): cuts `excess` bytes off the reason of the label of `guid`, when this officer wrote it.
-- Returns true when the reason became shorter.
function Score:CutReason(guid, excess)
	local S = store()
	local rec = S and S.IsActive("seclabel") and S:Get("seclabel", guid)
	if not (rec and type(rec.r) == "string" and rec.r ~= "" and rec.author == myGUID() and excess > 0) then return false end
	local keep = max(rec.l == "malicious" and 1 or 0, #rec.r - excess)
	local text = Score.CutBytes(rec.r, keep)
	if #text >= #rec.r or (text == "" and rec.l == "malicious") then return false end
	return S:Put("seclabel", guid, { l = rec.l, r = text ~= "" and text or nil }) ~= nil
end

-- Removes the label of `guid`: an empty label, a new revision that reaches every officer and expires after 60 days.
function Score:ClearLabel(guid)
	local ok, why = self:CanLabel()
	if not ok then return nil, why end
	if not store():Get("seclabel", guid) then return nil, "none" end
	local rec, err = store():Put("seclabel", guid, { l = "" })
	if rec then self:Changed() end
	return rec, err
end

---------------------------------------------------------------------------------------------------------------------
-- Writing the observer's own weeks (SPEC-26 §6.1, §6.2)
---------------------------------------------------------------------------------------------------------------------
local function E(v) return ns.Config.EstimateSize(v) end
local function entry(k, v) return E(k) + E(v) + 4 end

local function sameTable(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if b[k] ~= v then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- The parts of one observer's week: { { r = {}, a = {} }, ... } with every part within PART_BYTES, at most PARTS; the
-- characters with the fewest minutes are left out when it does not fit. Returns the parts and the number left out.
function Score.Split(me, code, cov, rows, alts)
	local guids, mOf = {}, {}
	for guid, row in pairs(rows) do guids[#guids + 1] = guid mOf[guid] = decode(row).m end
	for guid in pairs(alts or {}) do if not rows[guid] then guids[#guids + 1] = guid mOf[guid] = -1 end end
	-- the most observed first: when it does not fit, the last ones are left out
	sort(guids, function(a, b) if mOf[a] ~= mOf[b] then return mOf[a] > mOf[b] end return a < b end)
	local base = E({ id = ("w:%s:%d:%d"):format(me, code, Score.PARTS), author = me, rev = 99999999, time = 4294967295,
		o = me, wk = code, p = Score.PARTS, cov = cov, r = {}, a = {},
			v = 2, cd = 127, pc = 1680, pb = 2024, tz = -48 })
	local limit = Score.PART_BYTES
	local parts, dropped = {}, 0
	local part, size
	local function open()
		part, size = { r = {}, a = {} }, base
		parts[#parts + 1] = part
	end
	open()
	for _, guid in ipairs(guids) do
		local need = (rows[guid] and entry(guid, rows[guid]) or 0) + (alts and alts[guid] and entry(guid, alts[guid]) or 0)
		if size + need > limit then
			if #parts >= Score.PARTS then dropped = dropped + 1 need = nil else open() end
		end
		if need then
			if rows[guid] then part.r[guid] = rows[guid] end
			if alts and alts[guid] then part.a[guid] = alts[guid] end
			size = size + need
		end
	end
	return parts, dropped
end

-- Writes the parts of week `code` of this observer that changed. Returns the number of records written.
local function putWeek(self, me, code, w, alts)
	local S = store()
	local records = S:Records("secwatch")
	local cov = floor((tonumber(w.cov) or 0) + 0.5)
	local own = {}
	for id, rec in pairs(records) do
		if weekOfId(id) == code and rec.author == me then own[rec.p] = rec end
	end
	-- SEC-24: not among the 3 best observers of the week: this copy is not written, and an older one of it goes
	if not Score.Admit({ id = ("w:%s:%d:1"):format(me, code), author = me, cov = cov }, records) then
		for p, rec in pairs(own) do
			records[rec.id] = nil
			if ns.Bus then ns.Bus:Emit("STORE_CHANGED", "secwatch", rec.id, "remote") end
		end
		return 0
	end
	-- the header of a week of format 2 (SEC-31, SEC-32), the same in every part
	local head
	if w.v == 2 then
		head = { v = 2, cd = floor(tonumber(w.cd) or 0), pc = floor((tonumber(w.pc) or 0) + 0.5), pb = tonumber(w.pb) or 0, tz = tonumber(w.tz) or 0 }
	end
	local parts, dropped = Score.Split(me, code, cov, w.r or {}, alts)
	state.stats.dropped = state.stats.dropped + dropped
	local n = 0
	for p, part in ipairs(parts) do
		local held = own[p]
		local a = next(part.a) and part.a or nil
		local same = held and held.cov == cov and sameTable(held.r, part.r) and sameTable(held.a or {}, a or {})
		if same then
			for _, k in ipairs({ "v", "cd", "pc", "pb", "tz" }) do if held[k] ~= (head and head[k] or nil) then same = false end end
		end
		if not same then
			local rec = S:Put("secwatch", ("w:%s:%d:%d"):format(me, code, p), { o = me, wk = code, p = p, cov = cov, r = part.r, a = a,
				v = head and head.v, cd = head and head.cd, pc = head and head.pc, pb = head and head.pb, tz = head and head.tz })
			if rec then n = n + 1 else state.stats.refused = state.stats.refused + 1 end
		end
	end
	return n
end

-- Writes this observer's weeks to the set: the week in progress at most once every PUBLISH seconds (or now when `force`,
-- at logout), a closed week when it differs from what was written. Only while the observation runs (an officer's client).
-- Returns the number of records written.
function Score:Publish(t, force)
	local Sec = sec()
	if not (Sec and Sec:IsRunning() and self:Shares()) then return 0 end
	local me = myGUID()
	local data = Sec:Peek(true)
	if not (me and data and type(data.w) == "table") then return 0 end
	t = t or now()
	local current = Sec.WeekOf(t)
	local records = store():Records("secwatch")
	local n = 0
	for code, w in pairs(data.w) do
		if type(code) == "number" and type(w) == "table" then
			local due = true
			if code == current and not force then
				local first = records[("w:%s:%d:1"):format(me, code)]
				if first and t - (first.time or 0) < Score.PUBLISH then due = false end
			end
			-- the alternation candidates travel with the week in progress: per character, not per week (§4.2)
			if due then
				Sec:Peek()   -- the rows of the last reads are written first
				n = n + putWeek(self, me, code, w, code == current and type(data.alt) == "table" and data.alt or nil)
			end
		end
	end
	if n > 0 then
		state.stats.published = state.stats.published + 1
		state.stats.puts = state.stats.puts + n
		self:Changed()
	end
	return n
end

-- After each complete read of the observer (Data/Security.lua).
function Score:AfterRead(t)
	self:Changed()
	self:Publish(t)
end

---------------------------------------------------------------------------------------------------------------------
-- The fold into the shared lifetime totals (SPEC-26 §4.4, SEC-20)
---------------------------------------------------------------------------------------------------------------------
-- Keeps a lifetime record within the set's size: the characters seen longest ago go first (counted).
local function fit(n, upto, r)
	local function size() return E({ id = "life:" .. n, author = "Player-0-00000000", rev = upto, time = 4294967295, n = n,
		upto = upto, r = r }) end
	if size() <= Score.PART_BYTES then return r end
	local list = {}
	for guid, row in pairs(r) do list[#list + 1] = { guid = guid, lw = sec().Decode(row, sec().LIFE).lw } end
	sort(list, function(a, b) if a.lw ~= b.lw then return a.lw < b.lw end return a.guid < b.guid end)
	local i = 1
	while size() > Score.PART_BYTES and list[i] do
		r[list[i].guid] = nil
		state.stats.lifeDropped = state.stats.lifeDropped + 1
		i = i + 1
	end
	return r
end

-- Folds the merged week `code` into every lifetime record whose `upto` is older. Returns the records written.
function Score:FoldWeek(code)
	local S, Sec, X = store(), sec(), cross()
	state.version = state.version + 1   -- read the copies afresh
	local M = self:Merged(code)
	local groups = {}
	for guid, row in pairs(M.rows) do
		local n = hash(guid) % Score.LIFE_GROUPS
		local g = groups[n]
		if not g then g = {} groups[n] = g end
		g[guid] = row
	end
	local written = 0
	for n, rows in pairs(groups) do
		local id = "life:" .. n
		local held = S:Get("secwatch", id)
		if not (held and (tonumber(held.upto) or 0) >= code) then
			local r = {}
			for guid, s in pairs(held and type(held.r) == "table" and held.r or {}) do r[guid] = s end
			for guid, row in pairs(rows) do
				local life = Sec.FoldRow(Sec.Decode(r[guid], Sec.LIFE), row, code, guid)
				if X then X:Fold(guid, code, life) end   -- the group minutes of the week, once (§3.8)
				Sec:Fit(guid, life)   -- SEC-35: the optional all-time data go first when the character is over the budget
				r[guid] = Sec.Encode(life, Sec.LIFE)
			end
			r = fit(n, code, r)
			if S:Put("secwatch", id, { n = n, upto = code, r = r }) then written = written + 1 end
		end
	end
	state.stats.folded = state.stats.folded + 1
	return written
end

-- Folds every week older than Security.LIVE weeks that this client holds (its own or another observer's) and has not
-- folded yet, oldest first. Returns the number of weeks folded.
function Score:Fold(t)
	if not self:Shares() then return 0 end
	local Sec = sec()
	local current = Sec.WeekIndex(t)
	local codes, seen = {}, {}
	local function consider(code)
		if type(code) == "number" and not seen[code] and not state.folded[code] and Score.ValidWeek(code)
			and current - Sec.CodeIndex(code) >= Sec.LIVE then
			seen[code] = true
			codes[#codes + 1] = code
		end
	end
	local data = Sec:Peek(true)
	for code in pairs(data and type(data.w) == "table" and data.w or {}) do consider(code) end
	for id in pairs(store():Records("secwatch")) do consider(weekOfId(id)) end
	sort(codes)
	for _, code in ipairs(codes) do
		self:FoldWeek(code)
		state.folded[code] = true
	end
	if #codes > 0 then self:Changed() end
	return #codes
end

-- The lifetime row's last week folded for `guid` (nil when none).
function Score:Upto(guid)
	local _, upto = self:LifeRow(guid)
	return upto
end

-- The bytes of the label of `guid` in this copy (SEC-16).
function Score:LabelBytes(guid)
	local S = store()
	local rec = S and S.IsActive("seclabel") and S:Get("seclabel", guid)
	return rec and E(rec) or 0
end

---------------------------------------------------------------------------------------------------------------------
-- Debug (no names, GUIDs or text: SPEC-09 §6)
---------------------------------------------------------------------------------------------------------------------
function Score:DebugLines()
	local s = state.stats
	local weeks, lives, labels = 0, 0, 0
	if self:Shares() then
		for id in pairs(store():Records("secwatch")) do
			if weekOfId(id) then weeks = weeks + 1 else lives = lives + 1 end
		end
		for _ in pairs(store():Records("seclabel")) do labels = labels + 1 end
	end
	local proven = ns.Officer and ns.Officer.ChannelProven()
	return {
		("  shared: %d week part(s), %d lifetime record(s), %d label(s); officer channel %s"):format(weeks, lives, labels,
			proven and "working" or "not proven yet (kept on this computer)"),
		("  written %d time(s), %d record(s); copies refused %d, trimmed %d (SEC-24); characters left out %d, lifetime %d; weeks folded %d"):format(
			s.published, s.puts, s.refused, s.trimmed, s.dropped, s.lifeDropped, s.folded),
	}
end

-- The decay of the long-term score at each fold (Security.FoldRow) takes the score of the folded week alone.
if ns.Security then
	ns.Security.WeekScore = function(r, code, guid) return Score:WeekOnly(r, code, guid) end
	ns.Security.WeekScore2 = function(r, code, guid) return Score:WeekOnly2(r, code, guid) end   -- M21.8: StampScores calls it
end

if ns.Bus then
	ns.Bus:On("STORE_CHANGED", function(set) if set == "secwatch" or set == "seclabel" or set == "accounts" then Score:Changed() end end)
	ns.Bus:On("GUILD_CHANGED", function() resetState() end)
	ns.Bus:On("OFFICER_PURGED", function() resetState() end)   -- Q209: a demoted officer keeps nothing, not even in memory
end
if ns.addon then
	ns.addon.SecurityScore = Score
	ns.EmbedEvents(Score)
	-- the week in progress is written at logout too (SPEC-26 §6.2): it reaches the others with the next summary
	Score:RegisterEvent("PLAYER_LOGOUT", function() pcall(Score.Publish, Score, now(), true) end)
end
