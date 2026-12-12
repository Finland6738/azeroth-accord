-- Security: the observation of the guild security (SPEC-26 §3, §4; M21.2, ADR 0037). Lua 5.1.
--
-- Only an officer's client observes (SEC-02): the module starts while the switch `security` is on, the connected
-- character is an officer, there is a guild and no demo. A member's client registers no event for it, keeps no session,
-- counts no message and saves nothing. Accord observes and suggests, never acts (SEC-01): nothing here changes the guild.
--
--   Sessions   (SEC-10..SEC-13) from three sources, the most precise that answers: the system lines "came online" /
--              "went offline" (the patterns come from the client's global strings ERR_FRIEND_ONLINE_SS and
--              ERR_FRIEND_OFFLINE_S [verify on Forever], never an English text; only for names of the roster), the guild
--              club's presence changes (CLUB_MEMBER_PRESENCE_UPDATED [verify]), and the roster read every POLL seconds.
--              A start or an end not seen is the read's time minus half the interval; a session whose start or end was not
--              seen, or with more than CUT seconds between the two reads around it, is cut: it counts as a session and for
--              its minutes, never in the histogram of durations. A session the roster never saw but the system lines gave
--              counts the same as any other (SPEC-10 Q217).
--   Zones      at each complete read, the minutes since the previous read (at most CUT / 60) of every online character go
--              to the class of its roster zone (Data/SecurityZones.lua); the most frequent capital or starting zone is
--              kept as its index with a majority vote (`zt`, `zq`, Q217). No zone name is saved (SEC-04).
--   Levels     the level at the first and the last read of the week (`l0`, `l1`); the levels per online hour by band
--              (Security.BANDS, our own estimate, Q211) are computed from them, off at the maximum level.
--   Guild chat (SEC-03, SEC-15) CHAT_MSG_GUILD adds one to its sender's count: the handler takes the sender's GUID (or its
--              name, looked up in the roster) and never reads, compares, saves or sends the text.
--   Coverage   (SEC-14) the minutes of the week with a complete read in the last CUT seconds (`cov`).
--   Weeks      the ISO week in UTC, written YYYYWW (Q206, Q217): the same for every officer, in every time zone.
--
-- Saved, only in the officer's own data of the guild (GuildKey:Data().officer, which OFF-10 deletes on a demotion):
--   officer.sec      = { v = 1, w = { [YYYYWW] = { cov = minutes, r = { [GUID] = row } } }, life = { [GUID] = row }, upto = YYYYWW }
--   officer.secOpen  = { at = time of the last complete read, s = { [GUID] = { b = start, c = 1 when cut, z = class, k = index } } }
-- A weekly row is a string of base-36 numbers in the order of Security.FIELDS (SPEC-26 §4.2), a lifetime row in the order
-- of Security.LIFE (§4.4). The week in progress and the 7 before stay as weekly rows (LIVE); an older week folds into the
-- lifetime totals and is deleted. M21.4 (Data/SecurityScore.lua) writes these weeks as the records of the set `secwatch`
-- and shares them; with it the fold goes, merged with the other observers' copies, into the shared lifetime records
-- (`life:<n>`), and `life` and `upto` here are only the fallback without the shared sets.
local ADDON_NAME, ns = ...
ns = ns or {}
local Security = {}
ns.Security, ns.modules = Security, ns.modules or {}
ns.modules.Security = Security

local type, pairs, ipairs, tostring, tonumber, select, next = type, pairs, ipairs, tostring, tonumber, select, next
local floor, min, max = math.floor, math.min, math.max
local concat, sort = table.concat, table.sort

Security.AUTO = true          -- the module starts by itself (the tests start it by hand too)
Security.FEATURE = "security"
Security.POLL = 60            -- seconds between two requests of the roster (SPEC-26 §3.1, Q217)
Security.READ_DELAY = 2       -- seconds the read waits after GUILD_ROSTER_UPDATE (it comes in bursts)
Security.READ_MIN = 20        -- seconds between two reads at least
Security.CUT = 180            -- seconds without a read that cut a session, and the most a read can credit (SEC-12)
Security.LIVE = 8             -- weeks kept as weekly rows: the one in progress and 7 before (SPEC-26 §4.4)
Security.BUDGET = 1024        -- bytes of one character in one copy (SEC-16)
Security.DECAY = { 0.917, 0.083 }   -- L <- 0.917 L + 0.083 S of the folded week (half-life 8 weeks, §4.4)
Security.HISTOGRAM = { 120, 300, 1800, 7200 }   -- seconds: < 2 min, 2-5, 5-30, 30-120, >= 120 (SEC-13)
Security.ONLINE_FORMAT, Security.OFFLINE_FORMAT = "ERR_FRIEND_ONLINE_SS", "ERR_FRIEND_OFFLINE_S"
Security.PRESENCE_ONLINE, Security.PRESENCE_OFFLINE = 1, 3   -- Enum.ClubMemberPresence (dump)

-- The weekly row, SPEC-26 §4.2: cut sessions, complete sessions by duration, minutes online, minutes by zone class, the
-- index of the most frequent known zone, guild chat messages, the level at the first and the last read, the minutes
-- during a guild raid outside and inside the group (M21.3), and the weight of the vote of `zt` (Q217).
Security.FIELDS = { "c", "h1", "h2", "h3", "h4", "h5", "m", "zc", "zn", "zw", "zi", "zt", "g", "l0", "l1", "ro", "ri", "zq" }
-- The lifetime row, §4.4: weeks observed, first and last week, cut and complete sessions, short and long sessions, minutes
-- online and by zone class, guild chat, highest level, raid minutes outside and inside, group minutes (M21.3), the
-- long-term score times ten (M21.4).
Security.LIFE = { "n", "fw", "lw", "c", "s", "sh", "lg", "m", "zc", "zn", "zw", "zi", "g", "lv", "ro", "ri", "gm", "L" }

-- Hours online per level expected in each band (SPEC-26 §3.6, Q211): our own estimate, no experience table copied.
Security.BANDS = { { 1, 0.25 }, { 10, 0.6 }, { 20, 1.2 }, { 30, 2 }, { 40, 3 }, { 50, 4.5 } }

local WEEK_DAYS, DAY = 7, 86400
local ZONE_FIELD = { c = "zc", n = "zn", w = "zw", i = "zi" }

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function zones() return ns.SecurityZones end
local function cross() return ns.SecurityCross end

local state
local function resetState()
	state = {
		running = false, ticker = nil, readTimer = nil, lastRead = nil,
		rows = {},          -- week -> GUID -> decoded row (the saved strings, decoded at their first use)
		dirty = {},         -- week -> GUID -> true: rows to encode again (at the next reader of the saved rows, or logout)
		sec = nil,          -- the saved table `rows` and `dirty` belong to
		names = {},         -- lower-case full and short names of the last complete read -> GUID (false when two share it)
		known = {},         -- GUID -> roster name of the last complete read
		evOn = {},          -- GUID -> time of an announced start no read has confirmed yet
		offAt = {},         -- GUID -> time of an announced end (a read that still says online right after is not believed)
		stats = { reads = 0, incomplete = 0, opened = 0, closed = 0, cut = 0, system = 0, presence = 0, ignored = 0,
			chat = 0, chatUnknown = 0, folded = 0, missed = 0 },
	}
	Security.state = state
end
resetState()

---------------------------------------------------------------------------------------------------------------------
-- Weeks (ISO week in UTC, Q206)
---------------------------------------------------------------------------------------------------------------------
local function daysFromCivil(y, m, d)
	if m <= 2 then y = y - 1 end
	local era = floor(y / 400)
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = floor((153 * mp + 2) / 5) + d - 1
	return era * 146097 + yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy - 719468
end

-- The ISO week of a server time, as YYYYWW (the week runs from Monday 00:00 UTC).
local lastDay, lastWeek
function Security.WeekOf(t)
	local d = floor(t / DAY)
	if d == lastDay then return lastWeek end
	local thursday = d - (d + 3) % WEEK_DAYS + 3
	local y = tonumber(date("!%Y", thursday * DAY))
	lastDay, lastWeek = d, y * 100 + floor((thursday - daysFromCivil(y, 1, 1)) / WEEK_DAYS) + 1
	return lastWeek
end

-- The day number (since 1970-01-01) of the Monday of a week YYYYWW.
function Security.WeekStart(code)
	local y, w = floor(code / 100), code % 100
	local jan4 = daysFromCivil(y, 1, 4)
	return jan4 - (jan4 + 3) % WEEK_DAYS + (w - 1) * WEEK_DAYS
end

-- A running number of the weeks (Monday to Monday), to tell how old a week is.
local function weekIndexOfDay(d) return floor((d + 3) / WEEK_DAYS) end
function Security.WeekIndex(t) return weekIndexOfDay(floor(t / DAY)) end
function Security.CodeIndex(code) return weekIndexOfDay(Security.WeekStart(code)) end

---------------------------------------------------------------------------------------------------------------------
-- Rows: base-36 numbers separated by commas, a zero written as nothing, trailing zeros left out
---------------------------------------------------------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function base36(n)
	n = floor(n + 0.5)
	if n <= 0 then return "" end
	local out = {}
	while n > 0 do
		local r = n % 36
		out[#out + 1] = DIGITS:sub(r + 1, r + 1)
		n = (n - r) / 36
	end
	return string.reverse(concat(out))
end
Security.Base36 = base36

function Security.Encode(t, fields)
	local out, last = {}, 0
	for i, f in ipairs(fields) do
		out[i] = base36(t[f] or 0)
		if out[i] ~= "" then last = i end
	end
	return concat(out, ",", 1, last)
end

function Security.Decode(s, fields)
	local t, i = {}, 0
	for _, f in ipairs(fields) do t[f] = 0 end
	if type(s) ~= "string" then return t end
	for part in (s .. ","):gmatch("([^,]*),") do
		i = i + 1
		local f = fields[i]
		if not f then break end
		t[f] = part ~= "" and (tonumber(part, 36) or 0) or 0
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Levels per online hour (SPEC-26 §3.6)
---------------------------------------------------------------------------------------------------------------------
local function maxLevel()
	local C = compat()
	return (C and C.Player and C.Player.MaxLevel and C.Player.MaxLevel()) or 60
end

-- Hours online per level expected at `level`, or nil at the maximum level (the signal is off there).
function Security.HoursPerLevel(level, top)
	top = top or maxLevel()
	if type(level) ~= "number" or level < 1 or level >= top then return nil end
	local h = Security.BANDS[1][2]
	for _, band in ipairs(Security.BANDS) do
		if level >= band[1] then h = band[2] end
	end
	return h
end

-- The stagnation of a window (SPEC-26 §3.6): value 0..1, the levels expected E and gained G. nil at the maximum level.
-- A character with too few hours to expect a level (E < 1), and one never online, gives 0: that is inactivity (M8).
function Security.Stagnation(l0, l1, minutes, top)
	local h = Security.HoursPerLevel(l0, top)
	if not h then return nil end
	local expected = (minutes or 0) / 60 / h
	local gained = max(0, (l1 or l0) - l0)
	if expected < 1 then return 0, expected, gained end
	return max(0, 1 - gained / expected), expected, gained
end

-- Levels gained per online hour, or nil without an hour online.
function Security.LevelsPerHour(l0, l1, minutes)
	if not minutes or minutes < 60 then return nil end
	return max(0, (l1 or l0) - l0) / (minutes / 60)
end

---------------------------------------------------------------------------------------------------------------------
-- Eligibility and the saved data
---------------------------------------------------------------------------------------------------------------------
-- true when this client observes now; false and why when not.
function Security:Eligible()
	if not (ns.Features and ns.Features.On(Security.FEATURE)) then return false, "switch off" end
	if ns.Demo and ns.Demo:IsActive() then return false, "demo" end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false, "no guild" end
	if not (ns.Role and ns.Role:IsOfficer()) then return false, "not an officer" end
	if ns.Config and ns.Config.IsReadOnly and ns.Config:IsReadOnly("account") then return false, "read only" end
	if not compat().Player.GUID() then return false, "no character" end
	return true
end

-- The saved tables, created on first use: only ever called while the module runs on an officer's client.
function Security:Data()
	local O = ns.Officer and ns.Officer:Data()
	if not O then return nil end
	local sec = O.sec
	if type(sec) ~= "table" or sec.v ~= 1 then sec = { v = 1, w = {}, life = {} } O.sec = sec end
	if type(sec.w) ~= "table" then sec.w = {} end
	if type(sec.life) ~= "table" then sec.life = {} end
	local open = O.secOpen
	if type(open) ~= "table" or type(open.s) ~= "table" then open = { s = {} } O.secOpen = open end
	return sec, open
end

local flush   -- below

-- The saved tables when they exist (never creates them). The rows that changed are written back first; `weeksOnly` (a
-- caller at every read that looks at the weeks, not at their rows) leaves them waiting.
function Security:Peek(weeksOnly)
	local O = ns.Officer and ns.Officer:Peek()
	if not O then return nil end
	if not weeksOnly then flush() end
	return type(O.sec) == "table" and O.sec or nil, type(O.secOpen) == "table" and O.secOpen or nil
end

local function weekOf(sec, code)
	local w = sec.w[code]
	if type(w) ~= "table" then w = { cov = 0, r = {} } sec.w[code] = w end
	if type(w.r) ~= "table" then w.r = {} end
	return w
end

-- The decoded row of a character in a week (created when missing).
local function rowOf(sec, code, guid)
	if state.sec ~= sec then   -- another saved table (a guild, an import): what was decoded is not of it
		flush()
		state.sec, state.rows = sec, {}
	end
	local cache = state.rows[code]
	if not cache then cache = {} state.rows[code] = cache end
	local r = cache[guid]
	if not r then
		r = Security.Decode(weekOf(sec, code).r[guid], Security.FIELDS)
		cache[guid] = r
	end
	local d = state.dirty[code]
	if not d then d = {} state.dirty[code] = d end
	d[guid] = true
	return r
end

-- Writes the rows that changed back as strings. Not at every read (#684: a new string per member online, every 25
-- seconds): the decoded rows are the truth while the module runs, and whoever reads the saved ones (Security:Peek), the
-- fold, a stop and the logout, the only moment the game saves them, write them first.
flush = function()
	local sec = state.sec
	if not sec or next(state.dirty) == nil then return end
	for code, list in pairs(state.dirty) do
		local w = sec.w[code]
		local cache = state.rows[code]
		if w and cache then
			for guid in pairs(list) do
				if cache[guid] then w.r[guid] = Security.Encode(cache[guid], Security.FIELDS) end
			end
		end
	end
	state.dirty = {}
end

---------------------------------------------------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------------------------------------------------
-- Minutes online of a character, to its zone class and, for a known zone, to the vote of its most frequent one.
local function addMinutes(sec, t, guid, minutes, class, index)
	if minutes <= 0 then return end
	local r = rowOf(sec, Security.WeekOf(t), guid)
	r.m = r.m + minutes
	local f = ZONE_FIELD[class] or "zw"
	r[f] = r[f] + minutes
	if index and index > 0 and (class == "c" or class == "n") then
		if r.zt == index then r.zq = r.zq + minutes
		elseif r.zq <= minutes then r.zt, r.zq = index, minutes - r.zq   -- the majority vote: the leader keeps the difference
		else r.zq = r.zq - minutes end
	end
end

local function bin(seconds)
	for i, edge in ipairs(Security.HISTOGRAM) do
		if seconds < edge then return "h" .. i end
	end
	return "h5"
end

-- The week a session counts in: the week of its start while it is still live, else the week of its end.
local function sessionWeek(t0, t1)
	local code = Security.WeekOf(t0)
	if Security.WeekIndex(t1) - Security.CodeIndex(code) >= Security.LIVE then code = Security.WeekOf(t1) end
	return code
end

-- Closes the open session of `guid` at time `e`: the minutes since the last read, then one session (cut or by duration).
local function close(sec, open, guid, e, cut)
	local s = open.s[guid]
	if not s then return end
	open.s[guid] = nil
	if e < s.b then e = s.b end
	local tp = open.at
	if tp then
		local secs = min(e - max(tp, s.b), Security.CUT)
		if secs > 0 then addMinutes(sec, e, guid, secs / 60, s.z, s.k) end
	end
	if not cut then
		local X = cross()
		if X then X:OnEnd(guid, e) end   -- an end seen: the alternation looks for a start near it (SPEC-26 §3.8)
	end
	local r = rowOf(sec, sessionWeek(s.b, e), guid)
	if cut or s.c == 1 then
		r.c = r.c + 1
		state.stats.cut = state.stats.cut + 1
	else
		local key = bin(e - s.b)
		r[key] = r[key] + 1
	end
	state.stats.closed = state.stats.closed + 1
end

-- A whole session that only the system lines or the club presence saw (it started and ended between two reads).
local function between(sec, guid, b, e)
	local r = rowOf(sec, sessionWeek(b, e), guid)
	local key = bin(e - b)
	r[key] = r[key] + 1
	addMinutes(sec, e, guid, min(e - b, Security.CUT) / 60, "w", 0)   -- no zone was read: open world (§3.5)
	state.stats.closed = state.stats.closed + 1
	local X = cross()
	if X then X:OnStart(guid, b) X:OnEnd(guid, e) end
end

---------------------------------------------------------------------------------------------------------------------
-- Fold (SPEC-26 §4.4)
---------------------------------------------------------------------------------------------------------------------
-- Adds one weekly row (of character `guid`) to a lifetime row.
function Security.FoldRow(life, r, code, guid)
	life.n = life.n + 1
	if life.fw == 0 or code < life.fw then life.fw = code end
	if code > life.lw then life.lw = code end
	local complete = r.h1 + r.h2 + r.h3 + r.h4 + r.h5
	life.c, life.s = life.c + r.c, life.s + complete
	life.sh, life.lg = life.sh + r.h1 + r.h2, life.lg + r.h4 + r.h5
	for _, f in ipairs({ "m", "zc", "zn", "zw", "zi", "g", "ro", "ri" }) do life[f] = life[f] + r[f] end
	life.lv = max(life.lv, r.l0, r.l1)
	local score = Security.WeekScore and Security.WeekScore(r, code, guid)   -- M21.4 (SecurityScore) gives it
	if type(score) == "number" then
		life.L = floor((Security.DECAY[1] * life.L / 10 + Security.DECAY[2] * score) * 10 + 0.5)
	end
	return life
end

-- Folds every week older than LIVE weeks (and newer than `upto`) into the lifetime rows, then deletes it. Returns the
-- number of weeks folded.
function Security:Roll(t)
	local sec = self:Data()
	if not sec then return 0 end
	-- M21.4: the old weeks fold, merged with the other observers' copies, into the shared lifetime records (SEC-20)
	local SS = ns.SecurityScore
	local shared = SS ~= nil and SS:Shares()
	if shared then state.stats.folded = state.stats.folded + SS:Fold(t) end
	local current = Security.WeekIndex(t)
	local old = {}
	for code in pairs(sec.w) do
		if type(code) == "number" and current - Security.CodeIndex(code) >= Security.LIVE then old[#old + 1] = code end
	end
	if #old == 0 then return 0 end
	flush()
	sort(old)
	for _, code in ipairs(old) do
		if not shared and not (sec.upto and code <= sec.upto) then
			for guid, s in pairs(sec.w[code].r or {}) do
				local life = Security.FoldRow(Security.Decode(sec.life[guid], Security.LIFE), Security.Decode(s, Security.FIELDS), code, guid)
				local X = cross()
				if X then X:Fold(guid, code, life) end   -- the group minutes of the week, once (SPEC-26 §3.8)
				sec.life[guid] = Security.Encode(life, Security.LIFE)
			end
			sec.upto = code
			state.stats.folded = state.stats.folded + 1
		end
		sec.w[code], state.rows[code], state.dirty[code] = nil, nil, nil
	end
	return #old
end

---------------------------------------------------------------------------------------------------------------------
-- Observation
---------------------------------------------------------------------------------------------------------------------
local function lower(s) return type(s) == "string" and s:lower() or nil end

-- The names and the GUIDs of a complete read; the index is kept while the same characters have the same names (#684).
local function indexNames(rows)
	local n, same = 0, true
	for _, row in ipairs(rows) do
		if type(row.guid) == "string" then
			if state.known[row.guid] ~= (row.name or true) then same = false break end
			n = n + 1
		end
	end
	if same then
		for _ in pairs(state.known) do n = n - 1 end
		if n == 0 then return end
	end
	local names, known = {}, {}
	local function put(key, guid)
		if not key or key == "" then return end
		local held = names[key]
		if held == nil then names[key] = guid elseif held ~= guid then names[key] = false end
	end
	for _, row in ipairs(rows) do
		local guid = row.guid
		if type(guid) == "string" then
			known[guid] = row.name or true
			local full = lower(row.name)
			put(full, guid)
			if full then put(full:match("^([^%-]+)%-"), guid) end
		end
	end
	state.names, state.known = names, known
end

-- The GUID of a roster name ("Name" or "Name-Realm"), or nil when the last read has no such member or two share it.
function Security:GuidOfName(name)
	name = lower(name)
	if not name or name == "" then return nil end
	local guid = state.names[name]
	if guid == nil then
		local short = name:match("^([^%-]+)%-")
		if short then guid = state.names[short] end
	end
	return guid or nil
end

-- Reads one complete roster (rows as Compat.Guild.Roster gives them) at server time `t`. Returns "off", "incomplete" or
-- "read", plus the number of characters online.
function Security:Observe(rows, t, complete)
	if not state.running then return "off", 0 end   -- SEC-02: only while the module runs on an officer's client
	local sec, open = self:Data()
	if not sec then return "off", 0 end
	state.stats.reads = state.stats.reads + 1
	if complete ~= true then
		state.stats.incomplete = state.stats.incomplete + 1
		return "incomplete", 0
	end
	t = floor(t)
	self:Roll(t)
	local CUT = Security.CUT
	local tp = open.at
	if tp and tp > t then tp = t end
	local gap = tp and (t - tp) or nil
	local code = Security.WeekOf(t)
	local w = weekOf(sec, code)
	if gap and gap > 0 then w.cov = (w.cov or 0) + min(gap, CUT) / 60 end
	indexNames(rows)
	local Z, X = zones(), cross()
	local online, onlineSet = 0, {}
	-- a guild raid of the observer (SPEC-26 §3.8, Q214): the online minutes of this read go to `ri` or `ro`
	local raid, raidComplete
	if X then raid, raidComplete = X:GuildRaid(function(name) return self:GuidOfName(name) end) end
	for _, row in ipairs(rows) do
		local guid = row.guid
		if type(guid) == "string" then
			local s = open.s[guid]
			local off = state.offAt[guid]
			local isOn = row.online == true and not (off and tp and off > tp and not s and not state.evOn[guid])
			if isOn then
				online = online + 1
				local class, index = Z:Classify(row.zone)
				if not s then
					local on, b, cut = state.evOn[guid], nil, nil
					if on and on <= t and (not tp or on >= tp - CUT) then b = on
					elseif not gap or gap > CUT then b, cut = t, 1
					else b = t - floor(gap / 2) end
					s = { b = b, c = cut }
					open.s[guid] = s
					state.stats.opened = state.stats.opened + 1
					if not cut and X then X:OnStart(guid, b) end   -- a start seen: the alternation (SPEC-26 §3.8)
				elseif gap and gap > CUT then
					s.c = 1   -- unseen time inside the session: it may hide a logout and a login (SEC-12)
				end
				state.evOn[guid], state.offAt[guid] = nil, nil
				local from = tp and max(tp, s.b) or t
				local secs = min(t - from, CUT)
				if secs > 0 then
					addMinutes(sec, t, guid, secs / 60, class, index)
					if raid and (raid[guid] or raidComplete) then   -- an unreadable raid slot credits no `ro`: never invent an absence
						local r = rowOf(sec, Security.WeekOf(t), guid)
						if raid[guid] then r.ri = r.ri + secs / 60 else r.ro = r.ro + secs / 60 end
					end
				end
				onlineSet[guid] = true
				s.z, s.k = class, index > 0 and index or nil
				local level = tonumber(row.level)
				if level and level >= 1 then
					local r = rowOf(sec, code, guid)
					if r.l0 == 0 then r.l0 = level end
					r.l1 = level
				end
			elseif s then
				local e = (gap and gap <= CUT) and (t - floor(gap / 2)) or (tp or t)
				close(sec, open, guid, e, not gap or gap > CUT)
			end
		end
	end
	-- a character no longer in the roster (left the guild) ends its session as cut
	for guid in pairs(open.s) do
		if not state.known[guid] then close(sec, open, guid, tp or t, true) end
	end
	-- an announced start that no read confirmed within CUT: a session that came and went unseen (its end unknown)
	for guid, on in pairs(state.evOn) do
		if t - on > CUT then
			state.evOn[guid] = nil
			if state.known[guid] then
				local r = rowOf(sec, sessionWeek(on, t), guid)
				r.c = r.c + 1
				state.stats.missed = state.stats.missed + 1
			end
		end
	end
	for guid, off in pairs(state.offAt) do if t - off > CUT then state.offAt[guid] = nil end end
	if X then X:OnOnline(onlineSet) end   -- two characters online together are not one game account
	open.at = t
	local SS = ns.SecurityScore
	if SS then SS:AfterRead(t) end   -- the week in progress goes to the set `secwatch` (at most once an hour, M21.4)
	return "read", online
end

-- A start or an end announced by a system line or the club presence, at server time `t`.
function Security:Announce(guid, isOnline, t)
	if not state.running then return false end
	local sec, open = self:Data()
	if not (sec and state.known[guid]) then state.stats.ignored = state.stats.ignored + 1 return false end
	t = floor(t or now())
	if isOnline then
		if not open.s[guid] then state.evOn[guid] = t end
		state.offAt[guid] = nil
	else
		local on = state.evOn[guid]
		if open.s[guid] then
			close(sec, open, guid, t, false)
		elseif on then
			between(sec, guid, on, t)
		end
		state.evOn[guid], state.offAt[guid] = nil, t
	end
	return true
end

-- CHAT_MSG_SYSTEM: a line that the client's own online or offline sentence reads, about a member of the roster.
function Security:OnSystem(text)
	if not state.running then return end
	local C = compat()
	local caps = C.FormatCaptures(text, Security.ONLINE_FORMAT)
	local isOnline = caps ~= nil
	if not caps then caps = C.FormatCaptures(text, Security.OFFLINE_FORMAT) end
	if not caps then return end
	for _, name in ipairs(caps) do
		local guid = self:GuidOfName(name)
		if guid then
			state.stats.system = state.stats.system + 1
			self:Announce(guid, isOnline, now())
			return
		end
	end
	state.stats.ignored = state.stats.ignored + 1   -- a friend outside the guild
end

-- CLUB_MEMBER_PRESENCE_UPDATED of the guild club.
function Security:OnPresence(clubId, memberId, presence)
	if not state.running then return end
	if presence ~= Security.PRESENCE_ONLINE and presence ~= Security.PRESENCE_OFFLINE then return end
	local C = compat()
	if clubId == nil or clubId ~= C.Guild.ClubId() then return end
	local info = C.Club.MemberInfo(clubId, memberId)
	local guid = info and info.guid
	if type(guid) ~= "string" then return end
	state.stats.presence = state.stats.presence + 1
	self:Announce(guid, presence == Security.PRESENCE_ONLINE, now())
end

-- CHAT_MSG_GUILD (SEC-03, SEC-15). The arguments are passed on untouched: the first one, the text, is never read here.
-- Only the sender (argument 2) and the GUID (argument 12) are taken, and only when readable: a secret value is never
-- compared or used as a key (API-02); such a line counts as unknown.
function Security:OnGuildChat(...)
	if not state.running then return end
	local C = ns.Compat
	local sender = C.Readable((select(2, ...)))
	local guid = C.Readable((select(12, ...)))
	if not (type(guid) == "string" and state.known[guid]) then guid = self:GuidOfName(sender) end
	if not guid then state.stats.chatUnknown = state.stats.chatUnknown + 1 return end
	local sec = self:Data()
	if not sec then return end
	local r = rowOf(sec, Security.WeekOf(now()), guid)
	r.g = r.g + 1
	state.stats.chat = state.stats.chat + 1
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the roster by itself, starting and stopping
---------------------------------------------------------------------------------------------------------------------
-- Reads the roster now. Returns what Observe returns, or "off".
function Security:Read()
	if not state.running then return "off", 0 end
	if not self:Eligible() then self:Stop() return "off", 0 end
	state.lastRead = compat().Now()
	local rows, complete = ns.Timeline.ReadRoster()
	return self:Observe(rows, now(), complete)
end

function Security:OnRosterEvent()
	if not state.running or state.readTimer then return end
	local wait = Security.READ_DELAY
	if state.lastRead then wait = max(wait, Security.READ_MIN - (compat().Now() - state.lastRead)) end
	state.readTimer = compat().NewTimer(wait, function()
		state.readTimer = nil
		Security:Read()
	end)
end

local function askRoster()
	if ns.Roster then ns.Roster:Request() else compat().Guild.RequestRoster() end
end

-- After a pause of the observer (a /reload, a new login): the open sessions continue when the last read is less than CUT
-- old, otherwise they end as cut at that read (SPEC-26 §4.1).
function Security:Resume(t)
	local sec, open = self:Data()
	if not sec then return 0 end
	local at = open.at
	if not at or t - at < Security.CUT then return 0 end
	local n = 0
	for guid in pairs(open.s) do
		close(sec, open, guid, at, true)
		n = n + 1
	end
	return n
end

local EVENTS = {
	GUILD_ROSTER_UPDATE = function() Security:OnRosterEvent() end,
	CHAT_MSG_GUILD = function(_, ...) Security:OnGuildChat(...) end,
	CHAT_MSG_SYSTEM = function(_, text) Security:OnSystem(text) end,
	PLAYER_LOGOUT = function() flush() end,   -- the game saves the variables after it
	CLUB_MEMBER_PRESENCE_UPDATED = function(_, clubId, memberId, presence) Security:OnPresence(clubId, memberId, presence) end,
}

-- Starts the observation when this client may observe; stops it otherwise. Returns true while it runs.
function Security:Start()
	if not self:Eligible() then self:Stop() return false end
	if state.running then return true end
	state.running = true
	local Z = zones()
	if Z then Z:Build() end
	self:Resume(now())
	if self.RegisterEvent then
		for event, fn in pairs(EVENTS) do self:RegisterEvent(event, fn) end
	end
	if self.AUTO then
		state.ticker = compat().NewTicker(Security.POLL, function()
			if Security:Eligible() then askRoster() else Security:Stop() end
		end)
		askRoster()
	end
	return true
end

-- Stops observing: no event, no timer, nothing in memory. The saved data stay (OFF-10 deletes them on a demotion).
function Security:Stop()
	if self.UnregisterEvent then
		for event in pairs(EVENTS) do pcall(self.UnregisterEvent, self, event) end
	end
	for _, key in ipairs({ "readTimer", "ticker" }) do
		if state[key] then state[key]:Cancel() end
	end
	flush()   -- into the table the rows came from, whatever the guild or the role is by now
	local stats = state.stats
	resetState()
	state.stats = stats
	local X = cross()
	if X then X:Reset() end
end

function Security:IsRunning() return state.running == true end

---------------------------------------------------------------------------------------------------------------------
-- Size (SEC-16)
---------------------------------------------------------------------------------------------------------------------
local function entrySize(key, value)
	local E = ns.Config.EstimateSize
	return E(key) + E(value) + 4
end

-- The lifetime row of `guid` (decoded, zeros when none): the shared record of M21.4 when the sets are on, else this copy.
function Security:Life(guid)
	local SS = ns.SecurityScore
	if SS and SS:Shares() then return (SS:LifeRow(guid)) end
	local sec = self:Peek()
	return Security.Decode(sec and type(sec.life) == "table" and sec.life[guid], Security.LIFE)
end

-- The last week folded into the lifetime row of `guid`, or nil.
function Security:Upto(guid)
	local SS = ns.SecurityScore
	if SS and SS:Shares() then return SS:Upto(guid) end
	local sec = self:Peek()
	return sec and sec.upto or nil
end

-- The bytes of everything kept of one character in this copy: its live weekly rows, its lifetime row, its alternation
-- candidates and its label (SEC-16).
function Security:CharBytes(guid)
	local sec = self:Peek()
	if not sec then return 0 end
	local total = 0
	for _, w in pairs(sec.w or {}) do
		local s = type(w.r) == "table" and w.r[guid]
		if s then total = total + entrySize(guid, s) end
	end
	local SS = ns.SecurityScore
	local life
	if SS and SS:Shares() then life = select(3, SS:LifeRow(guid)) else life = sec.life and sec.life[guid] end
	if life then total = total + entrySize(guid, life) end
	if SS then total = total + SS:LabelBytes(guid) end
	local X = cross()
	if X then total = total + X:Bytes(guid) end   -- the alternation candidates (SPEC-26 §3.8)
	return total
end

---------------------------------------------------------------------------------------------------------------------
-- Debug (no names, GUIDs, zones or text: SPEC-09 §6)
---------------------------------------------------------------------------------------------------------------------
function Security:DebugLines()
	local ok, why = self:Eligible()
	local sec, open = self:Peek()
	local s = state.stats
	local weeks, rows, lives, opened = 0, 0, 0, 0
	for _, w in pairs(sec and sec.w or {}) do
		weeks = weeks + 1
		for _ in pairs(type(w.r) == "table" and w.r or {}) do rows = rows + 1 end
	end
	for _ in pairs(sec and sec.life or {}) do lives = lives + 1 end
	for _ in pairs(open and open.s or {}) do opened = opened + 1 end
	local C, Z = compat(), zones()
	local size = sec and ns.Config.EstimateSize(sec) or 0
	local lines = {
		("Security: %s%s"):format(state.running and "observing" or "not observing", ok and "" or (" (" .. tostring(why) .. ")")),
		("  sources: roster %d read(s) (%d incomplete), system lines %s (%d), club presence %d"):format(s.reads, s.incomplete,
			(C.HasFormat(Security.ONLINE_FORMAT) and C.HasFormat(Security.OFFLINE_FORMAT)) and "available" or "missing",
			s.system, s.presence),
		("  sessions: %d open, %d opened, %d closed (%d cut, %d missed); chat %d (%d unknown sender); ignored %d"):format(
			opened, s.opened, s.closed, s.cut, s.missed, s.chat, s.chatUnknown, s.ignored),
		("  data: %d week(s), %d weekly row(s), %d lifetime row(s), %d week(s) folded, about %.1f KB; zone ids missing %d"):format(
			weeks, rows, lives, s.folded, size / 1024, Z and Z.stats.missing or 0),
	}
	local X = cross()
	if X then for _, line in ipairs(X:DebugLines()) do lines[#lines + 1] = line end end
	local SS = ns.SecurityScore
	if SS then for _, line in ipairs(SS:DebugLines()) do lines[#lines + 1] = line end end
	return lines
end

if ns.addon then
	ns.addon.Security = Security
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Security", function() return Security:DebugLines() end) end
	ns.EmbedEvents(Security)
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() Security:Stop() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("ROLE_CHANGED", function() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("DEMO_CHANGED", function() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("OFFICER_PURGED", function() Security:Stop() end)
	end
	if ns.OnEnable then ns.OnEnable(function() if Security.AUTO then Security:Start() end end) end
end
