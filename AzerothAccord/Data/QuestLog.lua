-- QuestLog: the character's own quest log, shared with the guild (M16.2; SPEC-20 §3-§5; SPEC-10 Q81-Q86, R32-R34). Lua 5.1.
--
-- Reading        SPEC-20 §3: the rows 1..numShownEntries of C_QuestLog (Compat.Quest); the zone of a quest is the title of
--                the last header before it. In: ordinary quests, dailies and weeklies (flag 2), ready to turn in (4), failed
--                (8), elite (1), group quests. Out: headers, hidden and internal quests, tasks and bounties, a row without a
--                quest id. A quest under a header the player collapsed is not listed by the game: one already in the own
--                record stays while IsOnQuest says so, one accepted in this session joins, and `part` = 1 says that some
--                quests are still unknown (§3.3). Accord never expands or collapses a header and never accepts, abandons,
--                shares or watches a quest (QST-06): no such call is made.
-- Record         the data set `quests` (Net/Store.lua): id = the character's GUID, author = a character of its account,
--                { q = { { id, lv, g, f, z }, ... } sorted by quest id, zn = { header, ... }, lc = the client's language,
--                t = { [id] = the client's title }, part = 1 } or { del = true }. At most MAX_ENTRIES entries and the
--                set's maxBytes; the own record is shortened by dropping the longest titles, then the longest headers (§4.2).
-- Trust          QREC-01 first hand (the character's account) or an officer's relay; QREC-02 the shape, a bad entry refuses
--                the whole record; QREC-03 only characters in the roster (`left`; `wait` while the roster is not complete);
--                QREC-05 at most PER_HOUR revisions of a character an hour (`rate`).
-- When it goes   SPEC-20 §4.4, Q83: a change of the log (QUEST_ACCEPTED, QUEST_REMOVED, QUEST_TURNED_IN,
--                UNIT_QUEST_LOG_CHANGED "player"; QUEST_LOG_UPDATE only when marked or every READ_EVERY seconds) publishes
--                CHANGE_DELAY seconds after the last change (CHANGE_CAP at most after the first), at most once every
--                MIN_EVERY seconds, and only when the content differs. At login: after the first QUEST_LOG_UPDATE that
--                follows PLAYER_ENTERING_WORLD (or LOGIN_FALLBACK seconds without one) and once the guild is known, only if
--                the log differs from the own record, the record is missing or older than REFRESH_AGE; an empty log is
--                read again after EMPTY_RETRY seconds before it replaces a record with quests. An empty log is no record:
--                nothing goes out for it, or one `del` when the own record had quests. Nothing waits for a view
--                (QST-05): it all runs from the game's events.
-- Switch off     "Share my quest log" (account.settings.shareQuests, on by default, Q85): one `del` for every record of
--                this account's characters the client holds, then nothing is read or published; on again, the log is read
--                and published at once.
-- Ex-members     a complete roster read (Roster:Count() equal to the guild's member count) that no longer lists a
--                character removes its record from this client (§4.6); a record that arrives for it later is refused.
-- Switch: Features.On("quests") (Core/Features.lua), off until M16.6: nothing is read, written, accepted or sent. Demo mode
-- reads and publishes nothing.
-- Bus: QUESTS_CHANGED(guid) when a character's record arrived, changed or went (nil: several).
local ADDON_NAME, ns = ...
ns = ns or {}
local QuestLog = {}
ns.QuestLog, ns.modules = QuestLog, ns.modules or {}
ns.modules.QuestLog = QuestLog

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, max, min = math.floor, math.max, math.min
local byte, sort, concat = string.byte, table.sort, table.concat

local HOUR, DAY = 3600, 86400
QuestLog.SET = "quests"
QuestLog.MAX_ENTRIES = 35        -- the validation's limit, whatever the client's log can hold (§4.2)
QuestLog.MAX_ZONES = 25
QuestLog.ZONE_MAX = 48           -- bytes of a header text
QuestLog.TITLE_MAX = 96          -- bytes of a title in `t`
QuestLog.MAX_ID = 999999
QuestLog.MAX_LEVEL = 80
QuestLog.MAX_GROUP = 40
QuestLog.ELITE, QuestLog.DAILY, QuestLog.READY, QuestLog.FAILED = 1, 2, 4, 8
QuestLog.CHANGE_DELAY = 10       -- seconds after the last change (Q83)
QuestLog.CHANGE_CAP = 30         -- a stream of changes waits at most this long after its first one
QuestLog.MIN_EVERY = 60          -- seconds between two publications of a character (Q83)
QuestLog.READ_EVERY = 60         -- an unmarked QUEST_LOG_UPDATE reads the log again at most this often
QuestLog.REFRESH_AGE = DAY       -- at login, a record older than this goes out again
QuestLog.LOGIN_DELAY = 2         -- seconds after the first QUEST_LOG_UPDATE and the guild before the login check
QuestLog.LOGIN_FALLBACK = 30     -- seconds after PLAYER_ENTERING_WORLD: the login check without a QUEST_LOG_UPDATE
QuestLog.EMPTY_RETRY = { 10, 30 }   -- an empty log at login is read again after these seconds (§3.4)
QuestLog.SWITCH_DELAY = 2
QuestLog.PER_HOUR = 66           -- QREC-05: the rhythm's 60 an hour, plus 6
QuestLog.EMIT_DELAY = 1

local state
local rates = {}                 -- character GUID -> { record times of the last hour }

local function cancel(t) if t and t.Cancel then t:Cancel() end end

-- `keep`: a change of guild keeps what the session saw of the login (PLAYER_ENTERING_WORLD, the first QUEST_LOG_UPDATE
-- and the timer that stands in for it).
local function resetState(keep)
	local old = state
	if old then
		for _, key in ipairs({ "change", "login", "retry", "switch" }) do cancel(old[key]) end
		if not keep then cancel(old.fallback) end
	end
	state = { entered = false, logUpdated = false, loginDone = false, retries = 0, dirty = false, pendingSince = nil,
		lastRead = nil, lastPublish = nil, accepted = {}, emitting = false, last = nil,
		stats = { published = 0, unchanged = 0, withdrawn = 0, reads = 0, removed = 0 } }
	if keep and old then state.entered, state.logUpdated, state.fallback = old.entered, old.logUpdated, old.fallback end
	QuestLog.state = state
end
resetState()

local function compat() return ns.Compat end
local function store() return ns.Store end
local function serverTime() return compat().ServerTime() end
local function clock() return compat().Now() end
local function ownGUID() return compat().Player.GUID() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

function QuestLog.Enabled() return ns.Features ~= nil and ns.Features.On("quests") end

-- "Share my quest log": on unless the player switched it off (a damaged value counts as the default).
function QuestLog.Sharing()
	local C = ns.Config
	return not (C and C.db and C.db.account and C:Get("account.settings.shareQuests") == false)
end

---------------------------------------------------------------------------------------------------------------------
-- Texts from another client (SPEC-15 §4.4): no "|", no control characters
---------------------------------------------------------------------------------------------------------------------
local BAD = "[%z\1-\31\127|]"

-- At most `limit` bytes of `text`, never cut inside a UTF-8 character.
local function cutBytes(text, limit)
	if #text <= limit then return text end
	local i = limit + 1
	while i > 1 do
		local b = byte(text, i)
		if not b or b < 128 or b >= 192 then break end
		i = i - 1
	end
	return text:sub(1, i - 1)
end

-- A header or title as it is shared: the game's "|" sequences out, one space between words, at most `limit` bytes; nil
-- when nothing is left.
function QuestLog.Clean(text, limit)
	if type(text) ~= "string" then return nil end
	local s = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h", "")
		:gsub(BAD, " "):gsub(" +", " "):gsub("^ ", ""):gsub(" $", "")
	s = cutBytes(s, limit):gsub(" $", "")
	if s == "" then return nil end
	return s
end

local function validText(v, limit)
	return type(v) == "string" and v ~= "" and #v <= limit and not v:find(BAD)
end

local function int(v, lo, hi)
	return type(v) == "number" and v == floor(v) and v >= lo and v <= hi
end

-- true when `t` is a list 1..n with no other keys, at most `limit` long.
local function isList(t, limit)
	if type(t) ~= "table" then return false end
	local n, keys = #t, 0
	if n > limit then return false end
	for k in pairs(t) do
		if not int(k, 1, n) then return false end
		keys = keys + 1
	end
	return keys == n
end

---------------------------------------------------------------------------------------------------------------------
-- The trust rules (QREC-01..QREC-05)
---------------------------------------------------------------------------------------------------------------------
-- true when the roster read has every member of the guild (a partial roster at login removes nobody, §4.6).
function QuestLog.RosterComplete()
	local R, C = ns.Roster, compat()
	if not (R and C) then return false end
	local have = R:Count()
	local total = C.Guild.RosterCount()
	return have > 0 and type(total) == "number" and have >= total
end

local function inRoster(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e and not e.notInGuild then return true end
	return store():MemberByGUID(guid) ~= nil
end

-- QREC-02: the shape of a record that is not a withdrawal; true or false.
local function validLog(rec)
	local zn = rec.zn
	if zn ~= nil then
		if not isList(zn, QuestLog.MAX_ZONES) then return false end
		for i = 1, #zn do if not validText(zn[i], QuestLog.ZONE_MAX) then return false end end
	end
	local zones = zn and #zn or 0
	local q = rec.q
	if not isList(q, QuestLog.MAX_ENTRIES) then return false end
	local seen = {}
	for i = 1, #q do
		local e = q[i]
		if not isList(e, 5) or #e ~= 5 then return false end
		if not (int(e[1], 1, QuestLog.MAX_ID) and int(e[2], 1, QuestLog.MAX_LEVEL) and int(e[3], 0, QuestLog.MAX_GROUP)
			and int(e[4], 0, 15) and int(e[5], 0, zones)) then
			return false
		end
		if seen[e[1]] then return false end
		seen[e[1]] = true
	end
	if rec.lc ~= nil and not (type(rec.lc) == "string" and rec.lc:find("^%a%a%a%a$")) then return false end
	if rec.part ~= nil and rec.part ~= 1 then return false end
	if rec.t ~= nil then
		if type(rec.t) ~= "table" then return false end
		local n = 0
		for id, title in pairs(rec.t) do
			n = n + 1
			if n > QuestLog.MAX_ENTRIES or not int(id, 1, QuestLog.MAX_ID) or not validText(title, QuestLog.TITLE_MAX) then
				return false
			end
		end
	end
	return true
end

-- The owner rule of the set (Net/Store.lua): true, or false and the reason ("owner", "shape", "wait", "left").
function QuestLog.ValidRecord(rec, s)
	s = s or store()
	if type(rec) ~= "table" or type(rec.id) ~= "string" or not rec.id:find(s.GUID_PATTERN) then return false, "shape" end
	-- QREC-01: a character of the author's own account (an officer's relay keeps the author)
	if not s:SameAccount(rec.id, rec.author) then return false, "owner" end
	if rec.del ~= nil then
		if not (rec.del == true and rec.q == nil and rec.zn == nil and rec.lc == nil and rec.t == nil and rec.part == nil) then
			return false, "shape"
		end
	elseif not validLog(rec) then
		return false, "shape"
	end
	-- QREC-03: only characters of the guild; the own character always is
	if rec.id ~= ownGUID() and not inRoster(rec.id) then
		if not QuestLog.RosterComplete() then return false, "wait" end
		return false, "left"
	end
	return true
end

-- QREC-05: at most PER_HOUR revisions of a character in an hour (a record older than an hour is free: a sync answer).
function QuestLog.Within(rec)
	local t, at = serverTime(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.id] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= QuestLog.PER_HOUR then
		rates[rec.id] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.id] = keep
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the own log (SPEC-20 §3)
---------------------------------------------------------------------------------------------------------------------
local function clamp(v, lo, hi, default)
	v = tonumber(v)
	if not v or v ~= v then return default end
	v = floor(v)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

local function flagsOf(Q, id, frequency)
	local f = 0
	if Q.IsElite(id) then f = f + QuestLog.ELITE end
	if type(frequency) == "number" and frequency >= 1 and frequency <= 3 then f = f + QuestLog.DAILY end
	if Q.Ready(id) then f = f + QuestLog.READY end
	if Q.Failed(id) then f = f + QuestLog.FAILED end
	return f
end

local function groupOf(Q, id, suggested)
	local g = tonumber(suggested)
	if not g or g <= 0 then g = Q.GroupSize(id) end
	return clamp(g, 0, QuestLog.MAX_GROUP, 0)
end

-- What the log holds now: { list = { { id, lv, g, f, zone = text | nil }, ... } by id, part = true | nil }, or nil when the
-- client cannot list it. `old` is the own record (its quests under a collapsed header stay while IsOnQuest says so).
function QuestLog.Read(old)
	local C = compat()
	local Q = C and C.Quest
	if not (Q and Q.Available()) then return nil end
	local shown, total = Q.Counts()
	local list, byId, rows, zone = {}, {}, 0, nil
	local collapsed = false
	for i = 1, min(shown, 200) do
		local info = Q.Info(i)
		if type(info) == "table" then
			if info.isHeader then
				zone = QuestLog.Clean(info.title, QuestLog.ZONE_MAX)
				if info.isCollapsed then collapsed = true end
			else
				local id = tonumber(info.questID)
				if id and id > 0 then rows = rows + 1 end
				if id and id >= 1 and id <= QuestLog.MAX_ID and id == floor(id) and not info.isHidden and not info.isInternalOnly
					and not info.isTask and not info.isBounty and not byId[id] then
					local lv = tonumber(info.level)
					if not lv or lv <= 0 then lv = tonumber(info.difficultyLevel) end
					if not lv or lv <= 0 then lv = Q.DifficultyLevel(id) end
					local e = { id, clamp(lv, 1, QuestLog.MAX_LEVEL, 1), groupOf(Q, id, info.suggestedGroup),
						flagsOf(Q, id, info.frequency), zone = zone,
						title = QuestLog.Clean(info.title, QuestLog.TITLE_MAX) }
					list[#list + 1] = e
					byId[id] = e
				end
			end
		end
	end
	-- §3.3: the quests the game does not list under a collapsed header
	local function headerOf(id)
		local h = Q.HeaderIndex(id)
		local info = h and Q.Info(h)
		return type(info) == "table" and info.isHeader and QuestLog.Clean(info.title, QuestLog.ZONE_MAX) or nil
	end
	local kept = 0
	if collapsed or total > rows then
		local candidates = {}
		if type(old) == "table" and type(old.q) == "table" and old.del ~= true then
			for _, e in ipairs(old.q) do
				if type(e) == "table" then candidates[#candidates + 1] = { e[1], e[2], e[3], e[4] } end
			end
		end
		for id in pairs(state.accepted) do candidates[#candidates + 1] = { id } end
		for _, c in ipairs(candidates) do
			local id = tonumber(c[1])
			if id and not byId[id] and Q.IsOnQuest(id) then
				local lv = c[2] or Q.DifficultyLevel(id)
				local daily = c[4] and (c[4] % 4 >= 2) and 1 or nil
				local e = { id, clamp(lv, 1, QuestLog.MAX_LEVEL, 1), groupOf(Q, id, c[3]), flagsOf(Q, id, daily),
					zone = headerOf(id), title = QuestLog.Clean(Q.Title(id), QuestLog.TITLE_MAX) }
				list[#list + 1] = e
				byId[id] = e
				kept = kept + 1
			end
		end
	end
	sort(list, function(a, b) return a[1] < b[1] end)
	local part = (total > rows + kept) or nil
	state.lastRead = clock()
	state.stats.reads = state.stats.reads + 1
	return { list = list, part = part }
end

-- The record fields of a reading, within MAX_ENTRIES (and the game's own maximum) and the set's size limit: when too
-- big, the longest titles go first, then the longest header texts (their quests keep no zone), then the last entries.
-- `t` carries the client's own title of every quest (SPEC-20 §6, the owner's answer to Q79: the titles come from the
-- game), so that a receiver whose client does not know a quest can still show it.
function QuestLog.Fields(reading, guid)
	local C = compat()
	local limit = min(QuestLog.MAX_ENTRIES, (C and C.Quest and C.Quest.MaxQuests()) or QuestLog.MAX_ENTRIES)
	local entries = {}
	for i, e in ipairs(reading.list) do
		if i > limit then break end
		entries[i] = e
	end
	local dropped = {}            -- header texts left out for the size
	local untitled = {}           -- quests whose title is left out for the size
	local function build()
		local q, zn, zi = {}, {}, {}
		for _, e in ipairs(entries) do
			local z = 0
			if e.zone and not dropped[e.zone] then
				z = zi[e.zone]
				if not z then
					if #zn < QuestLog.MAX_ZONES then
						zn[#zn + 1] = e.zone
						z = #zn
						zi[e.zone] = z
					else
						z = 0
					end
				end
			end
			q[#q + 1] = { e[1], e[2], e[3], e[4], z }
		end
		local t, any = {}, false
		for _, e in ipairs(entries) do
			if e.title and not untitled[e[1]] then t[e[1]] = e.title any = true end
		end
		return { q = q, zn = #zn > 0 and zn or nil, lc = C and C.Quest and C.Quest.Locale() or nil, t = any and t or nil,
			part = (reading.part or #reading.list > #q) and 1 or nil }
	end
	local size, maxBytes = ns.Config.EstimateSize, store().SETS[QuestLog.SET].maxBytes
	local function fits(fields)
		local probe = { id = guid, author = guid, rev = 2147483647, time = 4294967295 }
		for k, v in pairs(fields) do probe[k] = v end
		return size(probe) <= maxBytes
	end
	local fields = build()
	while not fits(fields) do
		if fields.t then
			local longest
			for id, title in pairs(fields.t) do
				if not longest or #title > #fields.t[longest] or (#title == #fields.t[longest] and id > longest) then longest = id end
			end
			untitled[longest] = true
		elseif fields.zn then
			local longest
			for _, z in ipairs(fields.zn) do if not longest or #z > #longest then longest = z end end
			dropped[longest] = true
		elseif #entries > 0 then
			entries[#entries] = nil
		else
			break
		end
		fields = build()
	end
	return fields
end

-- true when two records hold the same log (the quests, their flags, levels, groups and zones, and `part`).
local function zoneName(rec, z) return z and z > 0 and type(rec.zn) == "table" and rec.zn[z] or "" end
function QuestLog.SameLog(a, b)
	if type(a) ~= "table" or type(b) ~= "table" or a.del == true or b.del == true then return false end
	if (a.part or 0) ~= (b.part or 0) then return false end
	local qa, qb = a.q or {}, b.q or {}
	if #qa ~= #qb then return false end
	for i = 1, #qa do
		local x, y = qa[i], qb[i]
		if type(x) ~= "table" or type(y) ~= "table" then return false end
		for k = 1, 4 do if x[k] ~= y[k] then return false end end
		if zoneName(a, x[5]) ~= zoneName(b, y[5]) then return false end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Publishing (SPEC-20 §4.4, §5)
---------------------------------------------------------------------------------------------------------------------
local function done(ok, why)
	state.last = why or (ok and "published") or nil
	return ok, why
end

-- Takes back every held record of this account's characters (one `del` each). Returns true and how many, or false and
-- "nothing".
function QuestLog:Withdraw()
	local S, me = store(), ownGUID()
	local ids = {}
	for id, rec in pairs(S:Records(QuestLog.SET)) do
		if type(rec) == "table" and rec.del ~= true and S:SameAccount(me, id) then ids[#ids + 1] = id end
	end
	sort(ids)
	local n = 0
	for _, id in ipairs(ids) do
		if S:Put(QuestLog.SET, id, { del = true }) then n = n + 1 end
	end
	if n == 0 then return done(false, "nothing") end
	state.stats.withdrawn = state.stats.withdrawn + n
	state.lastPublish = clock()
	state.last = "withdrawn"
	return true, n
end

local function ready()
	if not QuestLog.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if not (store() and ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	if not ownGUID() then return false, "player" end
	return true
end

-- Brings the own record in step with the log, or takes it back when sharing is off. `login` = true applies the login
-- rule (also a record older than REFRESH_AGE goes out). Returns true when it wrote, or false and the reason: "off",
-- "demo", "guild", "player", "api", "unchanged", "nothing" (an empty log and no record to take back, or nothing to
-- withdraw), or a reason of Store:Put.
function QuestLog:Publish(login)
	local ok, why = ready()
	if not ok then return done(false, why) end
	if not QuestLog.Sharing() then return self:Withdraw() end
	local S, me = store(), ownGUID()
	local old = S:Get(QuestLog.SET, me)
	local reading = QuestLog.Read(old)
	if not reading then return done(false, "api") end
	state.dirty, state.pendingSince = false, nil
	local fields = QuestLog.Fields(reading, me)
	-- an empty log is no record (SPEC-20 §4.4): nothing for a character that holds none (or a withdrawal), a `del` for
	-- one whose record had quests; a log whose quests are all under closed headers (`part`) still goes out
	if #fields.q == 0 and not fields.part then
		if old == nil or old.del == true then
			state.stats.unchanged = state.stats.unchanged + 1
			return done(false, "nothing")
		end
		fields = { del = true }
	end
	local same = old ~= nil and QuestLog.SameLog(old, fields)
	if same and not (login and serverTime() - (old.time or 0) > QuestLog.REFRESH_AGE) then
		state.stats.unchanged = state.stats.unchanged + 1
		return done(false, "unchanged")
	end
	local rec, err = S:Put(QuestLog.SET, me, fields)
	if not rec then return done(false, err) end
	state.lastPublish = clock()
	state.stats.published = state.stats.published + 1
	return done(true)
end

local function schedule(key, seconds, fn)
	cancel(state[key])
	local mine = state
	state[key] = compat().NewTimer(max(seconds, 0.1), function()
		if state ~= mine then return end
		state[key] = nil
		fn()
	end)
end

-- The publication after a change: CHANGE_DELAY after the last change (at most CHANGE_CAP after the first one), and never
-- sooner than MIN_EVERY after the previous publication.
local function changeDue()
	local t = clock()
	local wait = QuestLog.CHANGE_DELAY
	if state.pendingSince then wait = min(wait, max(0, state.pendingSince + QuestLog.CHANGE_CAP - t)) end
	if state.lastPublish then wait = max(wait, state.lastPublish + QuestLog.MIN_EVERY - t) end
	return wait
end

local function publishChange()
	if state.lastPublish and clock() < state.lastPublish + QuestLog.MIN_EVERY then
		schedule("change", state.lastPublish + QuestLog.MIN_EVERY - clock(), publishChange)
		return
	end
	QuestLog:Publish(false)
end

-- The log changed (`marked`: an event that says so) or may have (a QUEST_LOG_UPDATE). Nothing before the login check.
function QuestLog:Changed(marked)
	if not (ready()) or not state.loginDone then
		if marked then state.dirty = true end
		return false
	end
	if marked then
		state.dirty = true
		state.pendingSince = state.pendingSince or clock()
	elseif not state.dirty then
		-- an unmarked update: at most every READ_EVERY seconds, and never pushing back a publication on its way
		-- (one inside the window is read when the window ends: the last update may be the one that matters)
		if state.change then return false end
		local wait = changeDue()
		if state.lastRead then wait = max(wait, state.lastRead + QuestLog.READ_EVERY - clock()) end
		schedule("change", wait, publishChange)
		return true
	elseif state.change then
		return false
	end
	schedule("change", changeDue(), publishChange)
	return true
end

-- The login check (§3.4, §4.4): an empty log replacing a record with quests is read again first.
local function loginCheck()
	local ok = ready()
	if not ok or state.loginDone then return end
	if not QuestLog.Sharing() then
		state.loginDone = true
		QuestLog:Publish(true)
		return
	end
	local S, me = store(), ownGUID()
	local old = S:Get(QuestLog.SET, me)
	local reading = QuestLog.Read(old)
	if not reading then
		state.loginDone = true
		return done(false, "api")
	end
	local hadQuests = old and old.del ~= true and type(old.q) == "table" and #old.q > 0
	if #reading.list == 0 and hadQuests and state.retries < #QuestLog.EMPTY_RETRY then
		state.retries = state.retries + 1
		local wait = QuestLog.EMPTY_RETRY[state.retries] - (QuestLog.EMPTY_RETRY[state.retries - 1] or 0)
		schedule("retry", wait, loginCheck)
		state.last = "empty"
		return
	end
	state.loginDone = true
	cancel(state.fallback)
	state.fallback = nil
	QuestLog:Publish(true)
end

local function maybeLogin()
	if state.loginDone or state.login or state.retry or not state.logUpdated then return end
	if not ready() then return end
	schedule("login", QuestLog.LOGIN_DELAY, loginCheck)
end

function QuestLog:OnEnteringWorld()
	if not QuestLog.Enabled() then return end
	if not state.entered then
		state.entered = true
		-- kept across a change of guild (resetState(true)) and cancelled by a full reset
		state.fallback = compat().NewTimer(QuestLog.LOGIN_FALLBACK, function()
			state.fallback = nil
			state.logUpdated = true
			maybeLogin()
		end)
	end
end

function QuestLog:OnLogUpdate()
	if not QuestLog.Enabled() then return end
	if not state.loginDone then
		if state.entered then state.logUpdated = true end
		maybeLogin()
		return
	end
	self:Changed(false)
end

function QuestLog:OnAccepted(id)
	id = tonumber(id)
	if id and id >= 1 and id <= QuestLog.MAX_ID then state.accepted[id] = true end
	self:Changed(true)
end

function QuestLog:OnRemoved(id)
	id = tonumber(id)
	if id then state.accepted[id] = nil end
	self:Changed(true)
end

---------------------------------------------------------------------------------------------------------------------
-- The guild's records (the read API of M16.4-M16.5)
---------------------------------------------------------------------------------------------------------------------
-- The live record of a character in the guild, or nil (withdrawn, not a member, or the switch off).
function QuestLog:Of(guid)
	if not QuestLog.Enabled() then return nil end
	local rec = store():Get(QuestLog.SET, guid)
	if type(rec) ~= "table" or rec.del == true or type(rec.q) ~= "table" then return nil end
	if guid ~= ownGUID() and not inRoster(guid) then return nil end
	return rec
end

-- Every live record of a character in the roster: { [guid] = record }.
function QuestLog:All()
	local out = {}
	if not QuestLog.Enabled() then return out end
	for id in pairs(store():Records(QuestLog.SET)) do
		local rec = self:Of(id)
		if rec then out[id] = rec end
	end
	return out
end

-- §4.6: after a complete roster read, the records of characters no longer in the guild go. Returns how many.
function QuestLog:Sweep()
	if not QuestLog.Enabled() or demo() or not (ns.GuildKey and ns.GuildKey:Current()) then return 0 end
	if not QuestLog.RosterComplete() then return 0 end
	local records, me = store():Records(QuestLog.SET), ownGUID()
	local gone = {}
	for id in pairs(records) do
		if id ~= me and not inRoster(id) then gone[#gone + 1] = id end
	end
	for _, id in ipairs(gone) do records[id] = nil end
	if #gone > 0 then
		state.stats.removed = state.stats.removed + #gone
		if ns.Sync then ns.Sync:Invalidate() end
		emit("QUESTS_CHANGED", nil)
	end
	return #gone
end

local function changedSoon(guid)
	if state.emitting then
		if state.emitGUID ~= guid then state.emitGUID = nil end
		return
	end
	state.emitting, state.emitGUID = true, guid
	local mine = state
	compat().After(QuestLog.EMIT_DELAY, function()
		if state ~= mine then return end
		state.emitting = false
		emit("QUESTS_CHANGED", state.emitGUID)
	end)
end

function QuestLog:OnStoreChanged(set, id, origin)
	if set ~= QuestLog.SET or not QuestLog.Enabled() then return end
	changedSoon(id)
	-- a record of this account came from the guild (another computer, or lost data): compare again
	if origin == "remote" and id and state.loginDone then
		local me = ownGUID()
		if me and store():SameAccount(me, id) then
			if id == me or not QuestLog.Sharing() then self:Changed(true) end
		end
	end
end

function QuestLog:OnSetting(key)
	if not QuestLog.Enabled() then return end
	if key == "shareQuests" or key == "backup" then   -- a backup may bring the switch of another computer
		state.lastPublish = nil                        -- the owner's "at once": the switch is not held by MIN_EVERY
		schedule("switch", QuestLog.SWITCH_DELAY, function() QuestLog:Publish(true) end)
	elseif key == "clear" then
		state.loginDone, state.retries = false, 0
		state.logUpdated = true
		maybeLogin()
	end
end

function QuestLog:OnGuildChanged()
	resetState(true)
	maybeLogin()
end

function QuestLog:DebugLines()
	local s, S = state.stats, store()
	local records, live, quests, distinct = 0, 0, 0, {}
	for _, rec in pairs(S and S:Records(QuestLog.SET) or {}) do
		records = records + 1
		if type(rec) == "table" and rec.del ~= true and type(rec.q) == "table" then
			live = live + 1
			for _, e in ipairs(rec.q) do
				quests = quests + 1
				if type(e) == "table" and e[1] then distinct[e[1]] = true end
			end
		end
	end
	local n = 0
	for _ in pairs(distinct) do n = n + 1 end
	local by = S and S.stats.bySet[QuestLog.SET] or {}
	local refused = {}
	for _, reason in ipairs({ "relay", "owner", "shape", "left", "wait", "rate", "size" }) do
		if by[reason] then refused[#refused + 1] = reason .. " " .. by[reason] end
	end
	return {
		("Quest logs: %s; %d record(s) held, %d character(s), %d quest(s), %d distinct; sharing %s"):format(
			QuestLog.Enabled() and "on" or "off", records, live, quests, n, QuestLog.Sharing() and "on" or "off"),
		("  own: %d read(s), published %d, unchanged %d, withdrawn %d, ex-members removed %d, last %s; refused: %s"):format(
			s.reads, s.published, s.unchanged, s.withdrawn, s.removed, tostring(state.last),
			#refused > 0 and concat(refused, ", ") or "none"),
		ns.QuestTitle and ns.QuestTitle:DebugLines()[1] or nil,
	}
end

if ns.addon then
	ns.addon.QuestLog = QuestLog
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id, origin) QuestLog:OnStoreChanged(set, id, origin) end)
		ns.Bus:On("SETTINGS_CHANGED", function(key) QuestLog:OnSetting(key) end)
		ns.Bus:On("GUILD_CHANGED", function() QuestLog:OnGuildChanged() end)
		ns.Bus:On("ROSTER_UPDATED", function() QuestLog:Sweep() end)
		ns.Bus:On("DEMO_CHANGED", function() changedSoon(nil) end)
	end
	LibStub("AceEvent-3.0"):Embed(QuestLog)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not QuestLog.Enabled() then return end
			QuestLog:RegisterEvent("PLAYER_ENTERING_WORLD", function() QuestLog:OnEnteringWorld() end)
			QuestLog:RegisterEvent("QUEST_LOG_UPDATE", function() QuestLog:OnLogUpdate() end)
			QuestLog:RegisterEvent("QUEST_ACCEPTED", function(_, id) QuestLog:OnAccepted(id) end)
			QuestLog:RegisterEvent("QUEST_REMOVED", function(_, id) QuestLog:OnRemoved(id) end)
			QuestLog:RegisterEvent("QUEST_TURNED_IN", function(_, id) QuestLog:OnRemoved(id) end)
			QuestLog:RegisterEvent("UNIT_QUEST_LOG_CHANGED", function(_, unit)
				if unit == "player" then QuestLog:Changed(true) end
			end)
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Quest logs", function() return QuestLog:DebugLines() end) end
		end)
	end
end
