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
--   Overload   (M39.2, ADR 0062) when the overload guard has paused Accord (Core/Perf.lua), the observation goes on alone until
--              the /reload: the events and the two timers of this file are light work, and touch only this officer's own data.
--              What it writes for the other officers waits: the set `secwatch`, the folding of old weeks.
--   Weeks      the ISO week in UTC, written YYYYWW (Q206, Q217): the same for every officer, in every time zone.
--
-- Saved, only in the officer's own data of the guild (GuildKey:Data().officer, which OFF-10 deletes on a demotion):
--   officer.sec      = { v = 1, w = { [YYYYWW] = { cov = minutes, r = { [GUID] = row } } }, life = { [GUID] = row }, upto = YYYYWW }
--   officer.secBand  = { start hour, end hour } the prime band setting (M21.9, SEC-32); absent = the default 20..24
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
Security.CORE_FIELDS = { "c", "h1", "h2", "h3", "h4", "h5", "m", "zc", "zn", "zw", "zi", "zt", "g", "l0", "l1", "ro", "ri", "zq" }
-- Format 2 (issue #829, SPEC-26 §4.2, M21.7) appends the optional fields: the seven check-in day states `d` (SEC-30), the
-- minutes in the prime band `pm` (SEC-32), the busiest login buckets `rg` (SEC-33, a string) and the single-week score
-- `sw` (the score + 1: 0 is "none"). A row of format 1 has none of them: they decode as nil, "unavailable", never 0.
Security.OPTIONAL_FIELDS = { "d", "pm", "rg", "sw" }
-- The lifetime row, §4.4: weeks observed, first and last week, cut and complete sessions, short and long sessions, minutes
-- online and by zone class, guild chat, highest level, raid minutes outside and inside, group minutes (M21.3), the
-- long-term score times ten (M21.4).
Security.CORE_LIFE = { "n", "fw", "lw", "c", "s", "sh", "lg", "m", "zc", "zn", "zw", "zi", "g", "lv", "ro", "ri", "gm", "L" }
-- Format 2 appends the check-in days `ck`, the prime-band minutes `pm`, the long-term score of rule 2 times ten `L2` and
-- the number of weeks folded into it `n2` (§4.4); optional too (SEC-35).
Security.OPTIONAL_LIFE = { "ck", "pm", "L2", "n2" }
Security.FIELDS, Security.LIFE = {}, {}
for _, f in ipairs(Security.CORE_FIELDS) do Security.FIELDS[#Security.FIELDS + 1] = f end
for _, f in ipairs(Security.OPTIONAL_FIELDS) do Security.FIELDS[#Security.FIELDS + 1] = f end
for _, f in ipairs(Security.CORE_LIFE) do Security.LIFE[#Security.LIFE + 1] = f end
for _, f in ipairs(Security.OPTIONAL_LIFE) do Security.LIFE[#Security.LIFE + 1] = f end
local OPTIONAL, STRING = { d = true, pm = true, rg = true, sw = true, ck = true, L2 = true, n2 = true }, { rg = true }
Security.WINDOW_WEEKS = 4     -- weeks of the score window: a week of format 2 leaving it gets its `sw` (§4.4)
Security.CHECKIN_MIN = 30     -- minutes: a session of this length or more makes the day a plain day (SEC-30)
Security.DAY_MIN = 30         -- minutes of guild coverage that make a day an observed day (SEC-31)
Security.DEFAULT_BAND = { 20, 24 }
Security.BAND = { 20, 24 }    -- the prime band in use, in guild-realm hours, start and end (SEC-32): the officer's setting, M21.9
Security.BUCKET = 15          -- minutes of one login bucket (SEC-33)

-- Hours online per level expected in each band (SPEC-26 §3.6, Q211): our own estimate, no experience table copied.
Security.BANDS = { { 1, 0.25 }, { 10, 0.6 }, { 20, 1.2 }, { 30, 2 }, { 40, 3 }, { 50, 4.5 } }

local WEEK_DAYS, DAY = 7, 86400
local ZONE_FIELD = { c = "zc", n = "zn", w = "zw", i = "zi" }

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function zones() return ns.SecurityZones end
local function cross() return ns.SecurityCross end
local function overloaded() return ns.Perf ~= nil and ns.Perf.Paused() end

local state
local function resetState()
	state = {
		running = false, ticker = nil, readTimer = nil, lastRead = nil,
		guild = nil,        -- the guild key it was started for
		rows = {},          -- week -> GUID -> decoded row (the saved strings, decoded at their first use)
		dirty = {},         -- week -> GUID -> true: rows to encode again (at the next reader of the saved rows, or logout)
		sec = nil,          -- the saved table `rows` and `dirty` belong to
		names = {},         -- lower-case full and short names of the last complete read -> GUID (false when two share it)
		known = {},         -- GUID -> roster name of the last complete read
		evOn = {},          -- GUID -> time of an announced start no read has confirmed yet
		offAt = {},         -- GUID -> time of an announced end (a read that still says online right after is not believed)
		stats = { reads = 0, incomplete = 0, opened = 0, closed = 0, cut = 0, system = 0, presence = 0, ignored = 0,
			chat = 0, chatUnknown = 0, folded = 0, missed = 0, shed = 0 },
		tz = nil, tzAt = nil,   -- the realm offset in quarter hours and the time it was read (format 2)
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
		local v = t[f]
		if type(v) == "string" and STRING[f] then out[i] = v
		elseif v == false and OPTIONAL[f] then out[i] = "-"   -- the data were shed to stay within the budget (SEC-35)
		else out[i] = base36(v or 0) end
		if out[i] ~= "" then last = i end
	end
	return concat(out, ",", 1, last)
end

-- `v2` is true for a weekly row of a week of format 2: its optional fields that are not in the string are then 0 (or ""),
-- otherwise nil (unavailable, SEC-34). A field that is in the string is always read.
function Security.Decode(s, fields, v2)
	local t, i = {}, 0
	for _, f in ipairs(fields) do
		if not OPTIONAL[f] then t[f] = 0 elseif v2 then t[f] = STRING[f] and "" or 0 end
	end
	if v2 then t.v2 = true end
	if type(s) ~= "string" then return t end
	for part in (s .. ","):gmatch("([^,]*),") do
		i = i + 1
		local f = fields[i]
		if not f then break end
		if part == "-" and OPTIONAL[f] then t[f] = false
		elseif STRING[f] then
			if part ~= "" then t[f] = part:match("^[0-9a-z]*$") or "" elseif v2 then t[f] = "" end
		elseif part ~= "" then t[f] = tonumber(part, 36) or 0
		elseif not OPTIONAL[f] then t[f] = 0 end
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Format 2: day states, the prime band, the login buckets (SPEC-26 §3.9, M21.7)
---------------------------------------------------------------------------------------------------------------------
local function v2On() return ns.Features ~= nil and ns.Features.On("securityv2") end

-- The state (0..3) of day `slot` (0..6) in the 14-bit number `d` (SEC-30).
function Security.DayState(d, slot)
	if type(d) ~= "number" then return nil end
	return floor(d / 4 ^ slot) % 4
end

-- `d` with day `slot` moved by a complete session that is short (`long` false) or reaches the check-in minimum.
function Security.DayAdd(d, slot, long)
	d = type(d) == "number" and d or 0
	local cur = floor(d / 4 ^ slot) % 4
	local new = cur
	if long then new = 3 elseif cur == 0 then new = 1 elseif cur == 1 then new = 2 end
	return d + (new - cur) * 4 ^ slot
end

-- The number of days of state 2 (a check-in day) in `d`; nil when `d` is unavailable.
function Security.CheckinDays(d)
	if type(d) ~= "number" then return nil end
	local n = 0
	for slot = 0, 6 do if floor(d / 4 ^ slot) % 4 == 2 then n = n + 1 end end
	return n
end

-- The login buckets `rg`: per bucket two base-36 characters for the bucket (0..95) and one for the count (at most 35).
function Security.RgParse(s)
	local list = {}
	if type(s) ~= "string" then return list end
	for i = 1, #s - 2, 3 do
		local b, n = tonumber(s:sub(i, i + 1), 36), tonumber(s:sub(i + 2, i + 2), 36)
		if b and n and b < 96 and n > 0 then list[#list + 1] = { b, n } end
	end
	return list
end

local function rgWrite(list)
	sort(list, function(a, b) return a[1] < b[1] end)
	local out = {}
	for i, e in ipairs(list) do
		out[i] = DIGITS:sub(floor(e[1] / 36) + 1, floor(e[1] / 36) + 1) .. DIGITS:sub(e[1] % 36 + 1, e[1] % 36 + 1)
			.. DIGITS:sub(e[2] + 1, e[2] + 1)
	end
	return concat(out)
end

-- One more login in `bucket`: only the 4 busiest are kept, so the result is a lower bound (SEC-33). A new bucket takes the
-- place of one that holds a single login, otherwise it is not kept.
function Security.RgAdd(s, bucket)
	local list, found = Security.RgParse(s), false
	for _, e in ipairs(list) do
		if e[1] == bucket then e[2], found = min(35, e[2] + 1), true end
	end
	if not found then
		if #list < 4 then
			list[#list + 1] = { bucket, 1 }
		else
			local at
			for i, e in ipairs(list) do
				if e[2] == 1 and (not at or e[1] > list[at][1]) then at = i end
			end
			if at then list[at] = { bucket, 1 } end
		end
	end
	return rgWrite(list)
end

-- The guild-realm clock against UTC in quarter hours, or nil without the realm clock (SEC-32 [to verify] on Forever).
function Security.RealmOffset(t)
	local C = compat()
	local rt = C and C.RealmTime and C.RealmTime()
	if type(rt) ~= "table" or not (tonumber(rt.hour) and tonumber(rt.minute)) then return nil end
	local diff = (rt.hour * 60 + rt.minute - floor(t % DAY / 60)) % 1440
	if diff > 720 then diff = diff - 1440 end
	return floor(diff / 15 + 0.5)
end

-- The realm offset, read again at most every 15 minutes.
function Security.Tz(t)
	if state.tzAt and math.abs(t - state.tzAt) < 900 then return state.tz end
	state.tz, state.tzAt = Security.RealmOffset(t), t
	return state.tz
end

-- The band setting (SEC-32, M21.9): whole hours, start 0..23 and end 1..24 (0 reads as 24), never the same hour twice.
-- Saved with the officer's own data (`secBand`), never shared and never in a member's data.
function Security.ValidBand(a, b)
	if type(a) ~= "number" or type(b) ~= "number" or a ~= floor(a) or b ~= floor(b) then return nil end
	if b == 0 then b = 24 end
	if a < 0 or a > 23 or b < 1 or b > 24 or a == b then return nil end
	return a, b
end

-- The band in use is the saved one, else the default. Read when the module starts and when it is set.
function Security:LoadBand()
	local O = ns.Officer and ns.Officer:Peek()
	local saved = O and type(O.secBand) == "table" and O.secBand or nil
	local a, b
	if saved then a, b = Security.ValidBand(saved[1], saved[2]) end
	if not a then a, b = Security.DEFAULT_BAND[1], Security.DEFAULT_BAND[2] end
	Security.BAND = { a, b }
	return Security.BandKey()
end

-- true while an officer may see and change the band: the format 2 switch is on and the role is officer.
function Security.BandAllowed()
	return v2On() and ns.Role ~= nil and ns.Role:IsOfficer() == true
end

-- Sets the band for this officer. Returns true, or false and why ("switch" | "officer" | "range" | "data"). The new epoch (Q342)
-- starts at the next read (`Header`): nothing stored is reclassified.
function Security:SetBand(a, b)
	if not Security.BandAllowed() then return false, ns.Features and ns.Features.On("securityv2") and "officer" or "switch" end
	a, b = Security.ValidBand(a, b)
	if not a then return false, "range" end
	local O = ns.Officer and ns.Officer:Data()
	if not O then return false, "data" end
	O.secBand = { a, b }
	self:LoadBand()
	return true
end

-- The band as one number (start hour * 100 + end hour), the same in the week's header (`pb`).
function Security.BandKey() return Security.BAND[1] * 100 + Security.BAND[2] end

-- true when server time `t` is inside the prime band for a realm offset `tz`.
function Security.InBand(t, tz)
	local h = floor(((floor(t % DAY / 60) + tz * 15) % 1440) / 60)
	local a, b = Security.BAND[1], Security.BAND[2]
	if a < b then return h >= a and h < b end
	return h >= a or h < b
end

-- The bucket (0..95) of the realm day a session that started at `b` falls in.
function Security.BucketOf(b, tz)
	return floor(((floor(b % DAY / 60) + tz * 15) % 1440) / Security.BUCKET)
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
	if overloaded() and ns.Role then   -- the role and the guild are read by events that are silent now, and nobody is told of a change
		ns.Role:Refresh()
		if state.running and ns.Role:GuildKey() ~= state.guild then return false, "another guild" end
	end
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
	if type(w) ~= "table" then
		w = { cov = 0, r = {} }
		if v2On() then w.v = 2 end   -- a week is of format 2 from its first record (SEC-34): the switch turned on mid-week waits
		sec.w[code] = w
	end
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
		local w = weekOf(sec, code)
		r = Security.Decode(w.r[guid], Security.FIELDS, w.v == 2)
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
local fitNow   -- below
flush = function()
	local sec = state.sec
	if not sec or next(state.dirty) == nil then return end
	local dirty = state.dirty
	state.dirty = {}
	local fit = {}
	for code, list in pairs(dirty) do
		local w = sec.w[code]
		local cache = state.rows[code]
		if w and cache then
			for guid in pairs(list) do
				if cache[guid] then
					w.r[guid] = Security.Encode(cache[guid], Security.FIELDS)
					if w.v == 2 then fit[guid] = true end
				end
			end
		end
	end
	for guid in pairs(fit) do fitNow(sec, guid) end   -- SEC-35: a character that grew past the budget gives up optional data
end

---------------------------------------------------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------------------------------------------------
-- Minutes online of a character, to its zone class and, for a known zone, to the vote of its most frequent one.
local function addMinutes(sec, t, guid, minutes, class, index)
	if minutes <= 0 then return end
	local r = rowOf(sec, Security.WeekOf(t), guid)
	r.m = r.m + minutes
	if r.pm then   -- format 2: the minutes inside the prime band (SEC-32)
		local tz = Security.Tz(t)
		if tz and Security.InBand(t, tz) then r.pm = r.pm + minutes end
	end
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

-- The day slot (0..6) of the week `code` that server time `b` falls in.
local function slotOf(code, b)
	return max(0, min(6, floor(b / DAY) - Security.WeekStart(code)))
end

local function countDay(r, code, b, long)
	if r.d then r.d = Security.DayAdd(r.d, slotOf(code, b), long) end
end

-- A complete session of a row of format 2: its day (SEC-30) and its login bucket (SEC-33).
local function countComplete(r, code, b, e)
	if not r.d then return end
	countDay(r, code, b, (e - b) >= Security.CHECKIN_MIN * 60)
	local tz = Security.Tz(e)
	if tz and r.rg then r.rg = Security.RgAdd(r.rg, Security.BucketOf(b, tz)) end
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
		if secs > 0 then
			addMinutes(sec, e, guid, secs / 60, s.z, s.k)
			if s.om then s.om = s.om + secs / 60 end
		end
	end
	if not cut then
		local X = cross()
		if X then X:OnEnd(guid, e) end   -- an end seen: the alternation looks for a start near it (SPEC-26 §3.8)
	end
	local code = sessionWeek(s.b, e)
	local r = rowOf(sec, code, guid)
	if cut or s.c == 1 then
		r.c = r.c + 1
		state.stats.cut = state.stats.cut + 1
		-- a cut session is never a short one; one that reached the check-in minutes can only disqualify its day (SEC-30)
		if r.d and (s.om or 0) >= Security.CHECKIN_MIN then countDay(r, code, s.b, true) end
	else
		local key = bin(e - s.b)
		r[key] = r[key] + 1
		countComplete(r, code, s.b, e)
	end
	state.stats.closed = state.stats.closed + 1
end

-- A whole session that only the system lines or the club presence saw (it started and ended between two reads).
local function between(sec, guid, b, e)
	local code = sessionWeek(b, e)
	local r = rowOf(sec, code, guid)
	local key = bin(e - b)
	r[key] = r[key] + 1
	countComplete(r, code, b, e)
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
	if r.v2 then
		-- a week of format 2 (§4.4, Q349): the first version's `L` never takes it; `L2` takes the week's own score `sw`
		-- (the score + 1, stamped when the week left the score window), and the totals of format 2 grow
		life.ck = (life.ck or 0) + (Security.CheckinDays(r.d) or 0)
		life.pm = (life.pm or 0) + (type(r.pm) == "number" and r.pm or 0)
		if type(r.sw) == "number" and r.sw > 0 then
			life.n2 = (life.n2 or 0) + 1
			life.L2 = floor((Security.DECAY[1] * (life.L2 or 0) / 10 + Security.DECAY[2] * (r.sw - 1)) * 10 + 0.5)
		end
	else
		local score = Security.WeekScore and Security.WeekScore(r, code, guid)   -- M21.4 (SecurityScore) gives it
		if type(score) == "number" then
			life.L = floor((Security.DECAY[1] * life.L / 10 + Security.DECAY[2] * score) * 10 + 0.5)
		end
	end
	return life
end

-- Format 2 (§4.4): a week that leaves the score window of 4 weeks gets its own score `sw` once, so that the fold at the 8th
-- week still has it. The rule of the score is M21.8 (`Security.WeekScore2`); without it nothing is stamped.
function Security:StampScores(sec, current)
	local score = Security.WeekScore2
	if not score then return end
	for code, w in pairs(sec.w) do
		if type(code) == "number" and type(w) == "table" and w.v == 2 and not w.swd
			and current - Security.CodeIndex(code) >= Security.WINDOW_WEEKS then
			flush()
			for guid, str in pairs(w.r or {}) do
				local r = Security.Decode(str, Security.FIELDS, true)
				local v = (r.sw or 0) == 0 and score(r, code, guid)
				if type(v) == "number" then
					r.sw = max(0, min(100, floor(v + 0.5))) + 1
					w.r[guid] = Security.Encode(r, Security.FIELDS)
				end
			end
			state.rows[code], state.dirty[code] = nil, nil
			w.swd = true
		end
	end
end

-- Folds every week older than LIVE weeks (and newer than `upto`) into the lifetime rows, then deletes it. Returns the
-- number of weeks folded.
function Security:Roll(t)
	local sec = self:Data()
	if not sec then return 0 end
	local current = Security.WeekIndex(t)
	self:StampScores(sec, current)   -- format 2: the week that left the score window keeps its own score for the fold
	-- M21.4: the old weeks fold, merged with the other observers' copies, into the shared lifetime records (SEC-20)
	local SS = ns.SecurityScore
	local shared = SS ~= nil and SS:Shares()
	if shared then state.stats.folded = state.stats.folded + SS:Fold(t) end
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
				local life = Security.FoldRow(Security.Decode(sec.life[guid], Security.LIFE), Security.Decode(s, Security.FIELDS, sec.w[code].v == 2), code, guid)
				local X = cross()
				if X then X:Fold(guid, code, life) end   -- the group minutes of the week, once (SPEC-26 §3.8)
				fitNow(sec, guid, life)   -- SEC-35: the optional all-time data go first when the character is over the budget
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

-- The GUID of a roster name ("Name", "Name-Realm" or any form of Compat.ShownName), or nil when the last read has no such member or two share it.
function Security:GuidOfName(name)
	local shown = lower(compat().ShownName(name))
	name = lower(name)
	if not name or name == "" then return nil end
	local guid = state.names[name]
	if guid == nil then guid = state.names[shown] end
	if guid == nil then
		local short = name:match("^([^%-]+)%-")
		if short then guid = state.names[short] end
	end
	return guid or nil
end

-- The header of a week of format 2 (SEC-31, SEC-32): the realm offset, the band and its epoch, the observed days and the
-- coverage inside the band. Called at every complete read, before its minutes are added; `gap` is the time since the
-- previous read (the minutes it adds to the coverage, capped like the week's `cov`).
function Security:Header(sec, w, code, t, gap)
	local tz = Security.Tz(t)
	if tz then w.tz = tz end
	local key = Security.BandKey()
	if w.pb == nil then
		w.pb = key
	elseif w.pb ~= key then   -- a change of the band starts a new epoch (Q342): nothing is reclassified, the counters restart
		flush()
		for guid, str in pairs(w.r) do
			local r = Security.Decode(str, Security.FIELDS, true)
			if type(r.pm) == "number" and r.pm > 0 then
				r.pm = 0
				w.r[guid] = Security.Encode(r, Security.FIELDS)
			end
		end
		state.rows[code], state.dirty[code] = nil, nil
		w.pb, w.pc = key, 0
	end
	if gap and gap > 0 then
		local minutes = min(gap, Security.CUT) / 60
		local slot = slotOf(code, t)
		w.cvd = type(w.cvd) == "table" and w.cvd or {}
		w.cvd[slot + 1] = (w.cvd[slot + 1] or 0) + minutes
		if w.cvd[slot + 1] >= Security.DAY_MIN and floor((w.cd or 0) / 2 ^ slot) % 2 == 0 then
			w.cd = (w.cd or 0) + 2 ^ slot
		end
		if tz and Security.InBand(t, tz) then w.pc = (w.pc or 0) + minutes end
	end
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
	local alone = overloaded()
	if not alone then self:Roll(t) end
	local CUT = Security.CUT
	local tp = open.at
	if tp and tp > t then tp = t end
	local gap = tp and (t - tp) or nil
	local code = Security.WeekOf(t)
	local w = weekOf(sec, code)
	if w.v == 2 then self:Header(sec, w, code, t, gap) end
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
					s = { b = b, c = cut, om = v2On() and 0 or nil }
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
					if s.om then s.om = s.om + secs / 60 end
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
	if SS and not alone then SS:AfterRead(t) end   -- the week in progress goes to the set `secwatch` (at most once an hour, M21.4)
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
	end, true)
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
	state.running, state.guild = true, ns.Role and ns.Role:GuildKey()
	self:LoadBand()
	local Z = zones()
	if Z then Z:Build() end
	self:Resume(now())
	if self.RegisterEvent then
		for event, fn in pairs(EVENTS) do self:RegisterEvent(event, fn) end
	end
	if self.AUTO then
		state.ticker = compat().NewTicker(Security.POLL, function()
			if Security:Eligible() then askRoster() else Security:Stop() end
		end, true)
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
	Security.BAND = { Security.DEFAULT_BAND[1], Security.DEFAULT_BAND[2] }   -- nothing of the officer's setting stays in memory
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
-- candidates and its label (SEC-16). `life` (a decoded lifetime row) stands in for the saved one, when a fold has not
-- written it yet.
local function charBytes(sec, guid, life)
	local total = 0
	for _, w in pairs(sec.w or {}) do
		local s = type(w.r) == "table" and w.r[guid]
		if s then total = total + entrySize(guid, s) end
	end
	local SS = ns.SecurityScore
	if life then
		total = total + entrySize(guid, Security.Encode(life, Security.LIFE))
	else
		local row
		if SS and SS:Shares() then row = select(3, SS:LifeRow(guid)) else row = sec.life and sec.life[guid] end
		if row then total = total + entrySize(guid, row) end
	end
	if SS then total = total + SS:LabelBytes(guid) end
	local X = cross()
	if X then total = total + X:Bytes(guid) end   -- the alternation candidates (SPEC-26 §3.8)
	return total
end

function Security:CharBytes(guid)
	local sec = self:Peek()
	if not sec then return 0 end
	return charBytes(sec, guid)
end

-- SEC-35: the 1024 B limit is hard. The mandatory part (the weekly rows and the lifetime row of format 1, the label without
-- its reason) fits by construction; the optional data are shed in this fixed order, the same on every client, until the
-- character fits: 1. the all-time L2, n2, ck, pm; 2. the weekly rg; 3. the weekly pm; 4. the alternation candidates;
-- 5. the weekly d; 6. the reason of the label (its author's own). A signal whose data were shed reads N/A (`false` in the
-- row), never 0. Returns the number of steps taken.
local function shedWeekly(sec, guid, field)
	local codes = {}
	for code, w in pairs(sec.w or {}) do
		if type(code) == "number" and type(w) == "table" and w.v == 2 and type(w.r) == "table" and w.r[guid] then
			codes[#codes + 1] = code
		end
	end
	sort(codes)
	for _, code in ipairs(codes) do
		local w = sec.w[code]
		local r = Security.Decode(w.r[guid], Security.FIELDS, true)
		local v = r[field]
		if (type(v) == "number" and v > 0) or (type(v) == "string" and v ~= "") then
			r[field] = false
			w.r[guid] = Security.Encode(r, Security.FIELDS)
			local cache = state.rows[code] and state.rows[code][guid]
			if cache then cache[field] = false end   -- the decoded copy must not bring the data back at the next write
			return true
		end
	end
	return false
end

local function shedLife(sec, guid, life)
	local stored = not life and not (ns.SecurityScore and ns.SecurityScore:Shares()) and sec.life and sec.life[guid]
	local row = life or (stored and Security.Decode(stored, Security.LIFE))
	if not row then return false end
	local any = false
	for _, f in ipairs(Security.OPTIONAL_LIFE) do
		if row[f] then row[f], any = nil, true end
	end
	if any and not life then sec.life[guid] = Security.Encode(row, Security.LIFE) end
	return any
end

fitNow = function(sec, guid, life)
	local limit, n = Security.BUDGET, 0
	local function step(f)
		local did = false
		while charBytes(sec, guid, life) > limit and f() do n, did = n + 1, true end
		return did
	end
	if charBytes(sec, guid, life) <= limit then return 0 end
	step(function() return shedLife(sec, guid, life) end)
	step(function() return shedWeekly(sec, guid, "rg") end)
	step(function() return shedWeekly(sec, guid, "pm") end)
	local X = cross()
	if X then step(function() return X:Shed(guid) end) end
	step(function() return shedWeekly(sec, guid, "d") end)
	local SS = ns.SecurityScore
	if SS then
		step(function() return SS:CutReason(guid, charBytes(sec, guid, life) - limit) end)
	end
	state.stats.shed = state.stats.shed + n
	return n
end

function Security:Fit(guid, life)
	local sec = self:Peek()
	if not sec then return 0 end
	return fitNow(sec, guid, life)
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
		("  format 2: %s; %d optional data shed to stay within the size limit"):format(v2On() and "on" or "off", s.shed),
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
	ns.EmbedEvents(Security, true)   -- light work: it goes on after the overload guard
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() Security:Stop() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("ROLE_CHANGED", function() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("DEMO_CHANGED", function() if Security.AUTO then Security:Start() end end)
		ns.Bus:On("OFFICER_PURGED", function() Security:Stop() end)
	end
	if ns.OnEnable then ns.OnEnable(function() if Security.AUTO then Security:Start() end end) end
end
