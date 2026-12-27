-- GuildEvents: the guild's events, sign-ups and line-ups inside Accord (M32.2; SPEC-30, ADR 0049): the records, who may write each, when
-- each ends, and the ranks that the officers chose. Lua 5.1. Core/Features.lua `schedule` (on since M32.7b), which needs `season`; and only
-- on the new sync engine. Places, order and reserve: M32.3, below. The pages: UI/Schedule.lua, UI/ScheduleCard.lua (M32.4), UI/ScheduleLineup.lua (M32.6).
--
-- The KEY of an event says what it is: "<o|m><first day>:<creator GUID>:<number>", o = official, m = a member's run, the day in days
-- since 1970 of the realm's calendar; an evening of a repeat "o<day>:<creator GUID>:r<number>". It is in the name of every record of the
-- event, so nobody makes an official event out of a run (EVT-09, EVT-40), and all of them end on one day (SPEC-30 §6.3).
--
-- The records of the set `events` (Net/Store.lua, Engine/Sets.lua). Fields are short because each one travels:
--   E:<key>            an event: the FORM and s = start (realm date and time read as UTC, as Calendar.Stamp), st = nil | "c" closed by hand |
--                      "x" cancelled, y = the reason, of = true on a run that an officer changed or cancelled, z = the server time of a
--                      closing that is not the automatic one: by hand (always with st = "c"), or at a move that put the automatic one in the past
--   S:<character>:<key> a sign-up: a = c coming | l late | t tentative | r reserve | n not coming | w withdrawn, s = the class's tree 1-3,
--                      r = role, n = note, p = the time of the place (c, l, r), t = the start it was given for (EVT-18)
--   L:<key>            a line-up: p = "<group><role>[+]<GUID without Player->" with spaces between; group 1-8, 0 = reserve, 9 = not taken (a
--                      run); "+" = added by hand (EVT-32); h = "<answer><role><GUID>" of who answered on Discord (Q294); of as above
--   R:<creator>:r<n>   a repeat: the FORM, h = the minute of the day, e = every 1 or 2 weeks, a = 7-21 days ahead, b = first day, u = last day
--   T:<creator>:<n>    a template: the FORM, h if it has an hour
--   K:<officer>:<n>    a mark of the counter: c = the warned character
--   the FORM: n title, c category, i = instance (mapID) or w = where, l minutes, x = sign-ups close so many hours before (nil: at the
--   start), m places (nil: no limit), r = places of a role { t, h, m, r }, v from level, k to rank index, f = true: closed when full,
--   d description, o = up to three pages of the handbook
-- R, T and K are the second release's: known here since M32.2, so that nobody refused them later (SPEC-30 §6.5). K is written since M32.9
-- (Data/GuildWarnings.lua), R and T since M32.10 ("Repeats and templates", below): the shape did not change.
--
-- Who writes: E:o, L:o, R, T the officers and the chosen ranks; K officers; S the account of the character; E:m, L:m the creator's account,
-- or an officer who says so (`of`). The engine asks (Engine/Sets.lua `whoOf`), and here ValidRecord, ByOfficer and IsWriter.
-- The limits on how many (60 official, 3 runs of a player) are asked by who creates, never of a record that comes: two clients would
-- disagree on which one is the fourth. Neither is the rank from which a run may be made.
--
--   GuildEvents.When(event), .Soon(event), .SEP: "2026-12-24 20:30-23:30", "in 2 h 5 min" (Core/Dates.lua)
--   GuildEvents.Enabled(), .Key(id) -> { rec, kind, day, creator, n, rep, key, char }
--   GuildEvents:Create("o" | "m", form) -> record | nil, reason        :Change(key, form)      :Close(key, true | false)
--   GuildEvents:Cancel(key, reason)     :Delete(key) only without sign-ups (EVT-19)
--   GuildEvents:Sign(character, key, { a, s, r, n }, change) -> record | nil, "other", character (another own one has signed: EVT-24)
--   GuildEvents:SaveLineup(key, places, discord): "" gives the places back to the order of the sign-ups; "source": FDCP's (EVT-39)
--   GuildEvents:Events(), :Event(key), :SignUps(key) -> { character = record }, :SignUp(key, character), :Lineup(key)
--   GuildEvents:Standing(key, places) -> who has a place, who is on the reserve and why (see "Places" below) | nil, "missing" | "roster";
--     `places`: as if this line-up were the saved one (what an organiser is still writing, M32.6)
--   GuildEvents.ByFDCP(event): the line-up of this event is FDCP's, and Accord shows and writes none of its own (EVT-39)
--   GuildEvents.Work(event, signs, lineup, world): the same from the records alone; GuildEvents.Closing(event, offset), .State(event, ...)
--   GuildEvents.CanOfficial(), .CanRun(), .CanEdit(key), .Config(), GuildEvents:SetRanks(indexes, from)
--   M32.10: GuildEvents:Repeats(), :Repeat(id), :SaveRepeat(id | nil, form), :EndRepeat(id), :GoOn(id), :Ending() -> { { rep, left } };
--     :Templates(), :Template(id), :SaveTemplate(id | nil, form), :DeleteTemplate(id); .Days(rep, from, to), .Evening(rep, day), .Worked(key),
--     .RepeatOf(key), .Weekday(day), .Begun(rep), .Today(). An evening of a repeat is in :Events() and :Event(key) like any other (`worked` = true
--     while it has no record of its own); :Delete refuses it ("repeat"): it is cancelled.
-- Reasons: "off", "demo", "guild", "roster", "player", "authority", "missing", "over", "cancelled", "start", "moved", "full", "signed",
-- "other", "own", "rank", "source", a field of the form (GE.WrongField), "answer", "note", "lineup", "repeat", "begun", "first", "last",
-- "every", "ahead", "ended", "templates", or a reason of Store:Put ("size", ...).
-- Bus: GUILD_EVENTS_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local GE = {}
ns.GuildEvents, ns.modules = GE, ns.modules or {}
ns.modules.GuildEvents = GE

local type, pairs, ipairs, next, tonumber, floor = type, pairs, ipairs, next, tonumber, math.floor
local HOUR, DAY = 3600, 86400

GE.SET, GE.CONFIG_ID = "events", "events"       -- the set, and the record of `guildcfg` with the ranks
GE.TITLE_MAX, GE.WHERE_MAX, GE.NOTE_MAX, GE.TEXT_MAX, GE.REASON_MAX = 48, 40, 60, 700, 100   -- characters
GE.CATEGORIES = { raid = true, dungeon = true, pvp = true, quest = true, other = true }       -- GroupActivities.CATEGORIES
GE.ROLES = { t = "tank", h = "healer", m = "melee", r = "ranged" }
GE.SOONEST, GE.AHEAD = 1800, 60                 -- seconds, days: when a new event may start
GE.MOVE = 3                                     -- days after the first day that an event may be moved to (EVT-17)
GE.KEEP = 10                                    -- days after the first day (of a repeat: the last)
GE.TEMPLATE_DAYS, GE.MARK_DAYS = 400, 90
GE.REPEAT_DAYS = 182                            -- 26 weeks
GE.OFFICIAL_MAX, GE.RUNS_MAX = 60, 3            -- not yet over
GE.PER_HOUR = 60                                -- versions of one author
GE.BYTES = { E = 1536, S = 448, L = 2048, R = 1536, T = 1536, K = 192 }   -- the largest of each kind, as Config.EstimateSize counts it

local received = {}   -- author -> the times of what came
local choice          -- the choice of the ranks that the rights were looked at with
local stats = { refused = 0, written = 0 }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat().Player.GUID() end
local function realm() return ns.Calendar.RealmNow() end

function GE.Enabled()
	return ns.Features ~= nil and ns.Features.On("schedule") and store() ~= nil and store():OnEngine()
end

---------------------------------------------------------------------------------------------------------------------
-- Texts: when an event is, for the page and the Action Center
---------------------------------------------------------------------------------------------------------------------
GE.SEP = " · "
-- "2026-12-24 20:30-23:30", the realm's clock.
function GE.When(e)
	local ends = (e.s + e.l * 60) % 86400
	return ("%s-%02d:%02d"):format(ns.Dates.Stamp(e.s), floor(ends / 3600), floor(ends / 60) % 60)
end
function GE.Soon(e)
	local left = e.s - ns.Calendar.RealmNow()
	return left > 0 and ns.L["RALLY_STATE_SOON"]:format(ns.Dates.Left(left)) or ns.L["EVT_ST_STARTED"]
end

---------------------------------------------------------------------------------------------------------------------
-- Names and ends
---------------------------------------------------------------------------------------------------------------------
local GUID = "Player%-%d+%-%x+"

local function number(text) return text:find("^[1-9]%d?%d?%d?%d?$") and tonumber(text) or nil end

local function key(text)
	local kind, day, creator, r, n = text:match("^([om])([1-9]%d%d%d%d):(" .. GUID .. "):(r?)(%d+)$")
	n = n and number(n)
	if not n or r == "r" and kind ~= "o" then return nil end
	return { kind = kind, day = tonumber(day), creator = creator, n = n, rep = r == "r" or nil, key = text }
end

-- What the name of a record says: { rec = "E" | "S" | ..., and of an event's: kind, day, creator, n, rep, key, char }. Nil: no such name.
function GE.Key(id)
	if type(id) ~= "string" or #id > 96 then return nil end
	local rec, rest = id:match("^([ESLRTK]):(.+)$")
	if not rec then return nil end
	local out
	if rec == "E" or rec == "L" then out = key(rest)
	elseif rec == "S" then
		local char, of = rest:match("^(" .. GUID .. "):(.+)$")
		out = of and key(of)
		if out then out.char = char end
	else
		local creator, r, n = rest:match("^(" .. GUID .. "):(r?)(%d+)$")
		n = n and number(n)
		if n and (r == "r") == (rec == "R") then out = { creator = creator, n = n } end
	end
	if not out then return nil end
	out.rec = rec
	return out
end

function GE.EventId(k) return "E:" .. k end
function GE.SignId(char, k) return "S:" .. char .. ":" .. k end
function GE.LineupId(k) return "L:" .. k end

-- The day of a record of an event comes from its name alone, so every client says the same without having the event (SPEC-30 §6.3).
function GE.Expired(rec, t)
	local x = GE.Key(type(rec) == "table" and rec.id)
	if not x then return true end
	local at = rec.time or 0
	if x.day then return t >= (x.day + GE.KEEP + 1) * DAY end
	if x.rec == "T" then return at <= t - GE.TEMPLATE_DAYS * DAY end
	if x.rec == "K" then return at <= t - GE.MARK_DAYS * DAY end
	if type(rec.u) == "number" then return t >= (rec.u + GE.KEEP + 1) * DAY end
	return at <= t - (GE.AHEAD + GE.REPEAT_DAYS + GE.KEEP) * DAY   -- a repeat that was deleted: later than any end it can have had
end

---------------------------------------------------------------------------------------------------------------------
-- The records
---------------------------------------------------------------------------------------------------------------------
local function whole(v, low, high) return type(v) == "number" and v == floor(v) and v >= low and v <= high end

-- One text without game codes and control characters (EVT-14), of so many characters; `lines`: the line break is allowed.
local function text(v, max, lines)
	if type(v) ~= "string" or v:find("^%s*$") or #v > 4 * max or not ns.Handbook.IsClean(v, lines) then return false end
	local _, n = v:gsub("[^\128-\191]", "")
	return n <= max
end

local OWN = { id = true, author = true, rev = true, time = true }
local FORM = { n = true, c = true, i = true, w = true, l = true, x = true, m = true, r = true, v = true, k = true, f = true, d = true, o = true }
local MORE = {
	E = { s = true, st = true, y = true, of = true, z = true }, R = { h = true, e = true, a = true, b = true, u = true }, T = { h = true },
	S = { a = true, s = true, r = true, n = true, p = true, t = true }, L = { p = true, h = true, of = true }, K = { c = true },
}
local FORMED = { E = true, R = true, T = true }

-- The first field of a form that is wrong, or nil.
function GE.WrongField(f)
	if not text(f.n, GE.TITLE_MAX) then return "title" end
	if not GE.CATEGORIES[f.c] then return "category" end
	if (f.i == nil) == (f.w == nil) then return "where" end
	if f.i ~= nil and not whole(f.i, 1, ns.GroupActivities.MAX_MAP) or f.w ~= nil and not text(f.w, GE.WHERE_MAX) then return "where" end
	if not whole(f.l, 30, 480) then return "duration" end
	if f.x ~= nil and not whole(f.x, 1, 72) then return "closing" end
	if f.m ~= nil and not whole(f.m, 2, 40) then return "places" end
	if f.r ~= nil then
		local sum = 0
		if type(f.r) ~= "table" or next(f.r) == nil then return "roles" end
		for role, n in pairs(f.r) do
			if not GE.ROLES[role] or not whole(n, 1, 40) then return "roles" end
			sum = sum + n
		end
		if sum > (f.m or 40) then return "roles" end
	end
	if f.v ~= nil and not whole(f.v, 1, 60) then return "level" end
	if f.k ~= nil and not whole(f.k, 0, 9) then return "fromrank" end
	if f.f ~= nil and f.f ~= true then return "places" end
	if f.d ~= nil and not text(f.d, GE.TEXT_MAX, true) then return "description" end
	if f.o ~= nil then
		local n, seen = 0, {}
		if type(f.o) ~= "table" then return "pages" end
		for _ in pairs(f.o) do n = n + 1 end
		if n < 1 or n > 3 or n ~= #f.o then return "pages" end
		for _, slug in ipairs(f.o) do
			if type(slug) ~= "string" or not ns.Handbook.SlugOf("P:" .. slug) or seen[slug] then return "pages" end
			seen[slug] = true
		end
	end
	return nil
end

-- "1t5813-01000000 0h+5813-01000001" -> { { group, role, char, hand }, ... }, or nil. Nobody is there twice, and a group has five places.
function GE.Places(list, run)
	if type(list) ~= "string" then return nil end
	local out, seen, full = {}, {}, {}
	if list == "" then return out end
	for one in (list .. " "):gmatch("(.-) ") do
		local group, role, hand, char = one:match("^(%d)([thmr])(%+?)(%d+%-%x+)$")
		group = tonumber(group)
		if not group or seen[char] or group == 9 and not run then return nil end
		seen[char], full[group] = true, (full[group] or 0) + 1
		if group >= 1 and group <= 8 and full[group] > 5 then return nil end
		out[#out + 1] = { group = group, role = role, char = "Player-" .. char, hand = hand == "+" }
	end
	return out
end

-- { { answer, role, char }, ... } of who answered on Discord, or nil.
function GE.Discord(list)
	if type(list) ~= "string" or list == "" then return nil end
	local out, seen = {}, {}
	for one in (list .. " "):gmatch("(.-) ") do
		local answer, role, char = one:match("^([cltrn])([thmr])(%d+%-%x+)$")
		if not answer or seen[char] then return nil end
		seen[char] = true
		out[#out + 1] = { answer = answer, role = role, char = "Player-" .. char }
	end
	return out
end

local HOLDS = { c = true, l = true, r = true }   -- the answers with a time of the place

local CHECK = {
	E = function(rec, x)
		local day = whole(rec.s, 0, 2 ^ 32) and rec.s % 60 == 0 and floor(rec.s / DAY)
		if not day or day > x.day + GE.MOVE or day < x.day - GE.AHEAD - 1 then return false end
		if rec.st ~= nil and rec.st ~= "c" and rec.st ~= "x" then return false end
		if (rec.st == "c" or rec.z ~= nil) and not whole(rec.z, (x.day - GE.AHEAD - 2) * DAY, (rec.time or 0) + 300) then return false end
		return rec.y == nil or rec.st == "x" and text(rec.y, GE.REASON_MAX)
	end,
	S = function(rec, x)
		if not (HOLDS[rec.a] or rec.a == "t" or rec.a == "n" or rec.a == "w") or not whole(rec.s, 1, 3) or not GE.ROLES[rec.r] then return false end
		if rec.n ~= nil and not text(rec.n, GE.NOTE_MAX) or not whole(rec.t, (x.day - GE.AHEAD - 1) * DAY, (x.day + GE.MOVE + 1) * DAY) then return false end
		if not HOLDS[rec.a] then return rec.p == nil end
		return whole(rec.p, (x.day - GE.AHEAD - 2) * DAY, (rec.time or 0) + 300)   -- nobody signs up later than they write
	end,
	L = function(rec, x) return GE.Places(rec.p, x.kind == "m") ~= nil and (rec.h == nil or x.kind == "o" and GE.Discord(rec.h) ~= nil) end,
	R = function(rec)
		return whole(rec.h, 0, 1439) and whole(rec.e, 1, 2) and whole(rec.a, 7, 21) and whole(rec.b, 10000, 99999)
			and whole(rec.u, rec.b, rec.b + GE.REPEAT_DAYS) and rec.b <= floor((rec.time or 0) / DAY) + GE.AHEAD + 1
	end,
	T = function(rec) return rec.h == nil or whole(rec.h, 0, 1439) end,
	K = function(rec) return type(rec.c) == "string" and #rec.c <= 40 and rec.c:find("^" .. GUID .. "$") ~= nil end,
}

-- An officer's own version of a run or of its line-up: the right to write it is an officer's (Store.SETS.events `authority`).
function GE.ByOfficer(rec) return type(rec) == "table" and rec.of ~= nil end

ns.Store.Define("events", {   -- guild events, sign-ups, line-ups (M32.2, SPEC-30 §6.1), and the kinds of the second release
	feature = "schedule",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	active = function() return ns.Store:OnEngine() end,   -- a set of the new engine alone, as `bnotes`
	maxBytes = 2048,                           -- a line-up; the other kinds are held smaller by GuildEvents.ValidRecord
	owner = function(rec, s) return GE.ValidRecord(rec, s) end,
	authority = function(rec) return GE.ByOfficer(rec) end,   -- an officer's hand on a member's run
	writer = function(_, member) return GE.IsWriter(member) end,   -- official ones: the chosen ranks too
	rate = function(rec) return GE.Within(rec) end,
	expires = function(rec, t) return GE.Expired(rec, t) end,   -- 10 days after the first day
})

-- The owner rule of the set. Who may write an official event, a repeat, a template or a mark is asked by the engine before.
function GE.ValidRecord(rec, s)
	s = s or store()
	local x = GE.Key(type(rec) == "table" and rec.id)
	if not x then return false end
	if rec.del ~= nil then
		if rec.del ~= true then return false end
	else
		local more = MORE[x.rec]
		for k in pairs(rec) do if not (OWN[k] or more[k] or FORMED[x.rec] and FORM[k]) then return false end end
		if FORMED[x.rec] and GE.WrongField(rec) or not CHECK[x.rec](rec, x) then return false end
		if rec.of ~= nil and (rec.of ~= true or x.kind ~= "m") then return false end
		-- no event is made for a day so far away that its records would stay for years
		if x.day and x.day > floor((rec.time or 0) / DAY) + GE.AHEAD + 1 then return false end
		if ns.Config.EstimateSize(rec) > GE.BYTES[x.rec] then return false end
	end
	if x.rec == "S" then return s:SameAccount(x.char, rec.author) end
	if x.kind == "m" and not rec.of then return s:SameAccount(x.creator, rec.author) end
	return true
end

-- The rate of what comes, as the mentors' (Data/Mentors.lua): over it a version is asked for again later.
function GE.Within(rec)
	if type(rec) ~= "table" then return true end
	local t, at, keep = now(), rec.time or 0, {}
	if at <= t - HOUR then return true end
	for _, one in ipairs(received[rec.author] or {}) do if one > t - HOUR then keep[#keep + 1] = one end end
	received[rec.author] = keep
	if #keep >= GE.PER_HOUR then return false end
	keep[#keep + 1] = at
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Rights (SPEC-30 §8)
---------------------------------------------------------------------------------------------------------------------
-- The owner rule of the record `events` of `guildcfg`: { ranks = { { i, n } }, from = { i, n } or nil }. While the switch is off it is not
-- refused but not known yet: a refusal would be remembered for a month, also after the update that turns the switch on.
function GE.ValidRanks(rec)
	if not GE.Enabled() then return false, "wait" end
	for k in pairs(rec) do if not (OWN[k] or k == "ranks" or k == "from") then return false end end
	return ns.Handbook.ValidRanks(rec.ranks) and (rec.from == nil or type(rec.from) == "table" and ns.Handbook.ValidRanks({ rec.from }))
end

local function config()
	local rec = store():Get("guildcfg", GE.CONFIG_ID)
	return rec and rec.ranks and GE.ValidRanks(rec) and rec or nil
end

-- The choice of the ranks, for the dialog: { ranks = { { i, n } }, from = { i, n } or nil } or nil.
function GE.Config() return config() end

function GE.IsWriter(member)
	if type(member) ~= "table" then return false end
	if member.rankIndex == 0 or member.officer == true then return true end
	local c = config()
	return c ~= nil and ns.Handbook.InRanks(member, c.ranks)
end

local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

local function here()
	if not GE.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if ns.GuildKey == nil or ns.GuildKey:Current() == nil then return false, "guild" end
	if not me() then return false, "player" end
	if not store():RosterReady() then return false, "roster" end
	return true
end

function GE.CanOfficial() return here() and (officer() or GE.IsWriter(store():MemberByGUID(me()))) end

-- Every member may make a run, unless the officers chose a rank from which (Q297).
function GE.CanRun()
	if not here() then return false end
	local c, m = config(), store():MemberByGUID(me())
	if officer() or not (c and c.from and ns.Handbook:RankStillValid(c.from)) then return true end
	return m ~= nil and m.rankIndex ~= nil and m.rankIndex <= c.from.i
end

-- May this player change the event, and its line-up? True, and true again when it is as an officer, on somebody else's run.
function GE.CanEdit(k)
	local x = GE.Key(GE.EventId(tostring(k)))
	if not x or not here() then return false end
	if x.kind == "o" then return GE.CanOfficial() end
	if store():SameAccount(me(), x.creator) then return true end
	return officer(), officer()
end

-- `indexes`: the ranks that may make official events besides the officers; `from`: the lowest rank that may make a run, nil: all.
function GE:SetRanks(indexes, from)
	local ok, why = here()
	if not ok then return nil, why end
	if not officer() then return nil, "authority" end
	local ranks = ns.Handbook.NamedRanks(indexes)
	local lowest = from and ns.Handbook.NamedRanks({ from })
	if not ranks or from and not lowest then return nil, "rank" end
	return store():Put("guildcfg", GE.CONFIG_ID, { ranks = ranks, from = lowest and lowest[1] or nil })
end

---------------------------------------------------------------------------------------------------------------------
-- What is here
---------------------------------------------------------------------------------------------------------------------
local function live(rec, t) return type(rec) == "table" and rec.del == nil and not GE.Expired(rec, t) end

local function get(id)
	local rec = GE.Enabled() and store():Get(GE.SET, id) or nil
	return live(rec, now()) and rec or nil
end
function GE:Event(k) return get(GE.EventId(k)) or GE.Worked(k) end
-- EVT-39: with FDCP as the guild's source for the raid, the line-up of an official raid is FDCP's. One saved before stays, and shows again
-- with Accord as the source, as in Data/Composition.lua.
function GE.ByFDCP(e)
	local x = type(e) == "table" and GE.Key(e.id)
	return x ~= nil and x ~= false and x.kind == "o" and e.c == "raid" and ns.Integrations ~= nil and ns.Integrations:Source("raid") == "fdcp"
end
function GE:Lineup(k)
	if GE.ByFDCP(self:Event(k)) then return nil end
	return get(GE.LineupId(k))
end

local function each(kind, fn)
	if not GE.Enabled() then return end
	local t = now()
	for id, rec in pairs(store():Records(GE.SET)) do
		if id:sub(1, 1) == kind and live(rec, t) then fn(rec, GE.Key(id)) end
	end
end

-- The events, by their start: what their name says (GE.Key), and `event` = the record; with the evenings of the repeats (M32.10).
function GE:Events()
	local out = {}
	each("E", function(rec, x) x.event = rec out[#out + 1] = x end)
	GE.EachWorked(function(e, x) x.event = e out[#out + 1] = x end)
	table.sort(out, function(a, b) if a.event.s ~= b.event.s then return a.event.s < b.event.s end return a.key < b.key end)
	return out
end

function GE:SignUps(k)
	local out = {}
	if not GE.Enabled() or type(k) ~= "string" then return out end
	local t, tail = now(), ":" .. k
	for id, rec in pairs(store():Records(GE.SET)) do   -- by the end of the name: a page asks for every event, and reading each name costs more
		if id:sub(1, 2) == "S:" and id:sub(-#tail) == tail and live(rec, t) then out[id:sub(3, -#tail - 1)] = rec end
	end
	return out
end

function GE:SignUp(k, char) return get(GE.SignId(char, k)) end

local function over(e) return realm() >= e.s + e.l * 60 end

---------------------------------------------------------------------------------------------------------------------
-- Places (SPEC-30 §3.2, §4.2, §5): worked out from the records by every client, never sent (EVT-10)
---------------------------------------------------------------------------------------------------------------------
-- Same records, same roster, same account links: same result, whatever came first. So nothing here looks at who this player is or at what
-- was shown before, and every order ends with the character's GUID.
--
-- Standing: { state = "open" | "full" | "closed" | "started" | "over" | "cancelled", full = no place left, whatever the state, closes = the
--   closing in server time, line = true when a saved line-up gives the places, free = places left (nil: no limit), roles = { [role] = { n, max } },
--   places, reserve = rows in their order, tentative, absent (not coming, withdrawn), apart = rows that do not count, rows = { character = row } }
-- Row: { char, rec = the sign-up (nil: only in the line-up), role, place = its number or nil, wait = its number on the reserve or nil,
--   why = not a place because: "full", "role" (no place of that role), "answer" (said reserve), "closed" (after the closing), "line" (not in
--   the groups of the line-up); apart because: "gone", "other" (another character of the player signed up later), "level", "rank",
--   "nottaken", "cancelled"
--   after = true: signed up after the closing, moved = true: for another start (EVT-18), group, hand = in the line-up (EVT-32),
--   left = true: in the line-up and not signed up any more (EVT-38) }

-- The moment from which a sign-up goes to the end of the reserve, in server time. `offset`: from the server time to the realm's clock.
function GE.Closing(e, offset)
	if e.st == "c" then return e.z end
	local at = e.s - (e.x or 0) * HOUR - (offset or 0)
	return e.z and e.z > at and e.z or at
end

function GE.State(e, full, t, realmTime, offset)
	if e.st == "x" then return "cancelled" end
	if realmTime >= e.s + e.l * 60 then return "over" end
	if realmTime >= e.s then return "started" end
	if e.st == "c" or t >= GE.Closing(e, offset) then return "closed" end
	return full and "full" or "open"
end

local function byPlace(a, b)
	if a.rec.p ~= b.rec.p then return a.rec.p < b.rec.p end
	return a.char < b.char
end
local function byLater(a, b)
	if a.rec.time ~= b.rec.time then return a.rec.time > b.rec.time end
	return a.char < b.char
end
local function byChar(a, b) return a.char < b.char end

-- `signs`: { character = sign-up }; `lineup`: the record or nil; `world`: { now, realm, offset, member(guid) -> { level, rankIndex } or nil
-- when it is not in the guild, others(guid) -> the other characters of its player }.
function GE.Work(e, signs, lineup, world)
	local closes = GE.Closing(e, world.offset)
	local out = { closes = closes, places = {}, reserve = {}, tentative = {}, absent = {}, apart = {}, rows = {}, roles = {} }
	for role in pairs(GE.ROLES) do out.roles[role] = { n = 0, max = e.r and e.r[role] } end

	-- one answer for each player, the later one (EVT-24), of who is in the guild
	local all, speaks = {}, {}
	for char, rec in pairs(signs) do
		local row = { char = char, rec = rec, role = rec.r, moved = rec.t ~= e.s or nil, after = HOLDS[rec.a] and rec.p >= closes or nil }
		out.rows[char], all[#all + 1] = row, row
	end
	table.sort(all, byLater)
	for _, row in ipairs(all) do
		local member = world.member(row.char)
		if not member then row.why = "gone"
		else
			for _, other in ipairs(world.others(row.char)) do if speaks[other] then row.why = "other" end end
			if not row.why then
				speaks[row.char] = true
				local a = row.rec.a
				if (HOLDS[a] or a == "t") and e.st == "x" then row.why = "cancelled"
				elseif (HOLDS[a] or a == "t") and e.v and member.level and member.level < e.v then row.why = "level"   -- EVT-31
				elseif (HOLDS[a] or a == "t") and e.k and member.rankIndex and member.rankIndex > e.k then row.why = "rank" end
			end
		end
	end

	local seated = {}
	local function seat(row)
		out.places[#out.places + 1] = row
		row.place, row.why, seated[row] = #out.places, nil, true
		out.roles[row.role].n = out.roles[row.role].n + 1
	end
	local function wait(row, why)
		out.reserve[#out.reserve + 1] = row
		row.wait, row.why, seated[row] = #out.reserve, why, true
	end

	-- a saved line-up gives the places, and nobody moves up by themselves (EVT-30); an empty one is none
	local line = e.st ~= "x" and lineup and lineup.p ~= "" and GE.Places(lineup.p, true) or nil
	for _, one in ipairs(line or {}) do
		local row = out.rows[one.char] or { char = one.char }
		local a = row.rec and row.rec.a
		out.rows[one.char], row.group, row.role, row.hand = row, one.group, one.role, one.hand or nil
		row.left = (a == nil and not one.hand or a == "n" or a == "w" or row.why == "gone" or row.why == "other" or not a and not world.member(one.char)) or nil
		if one.group == 9 then row.why, seated[row], out.apart[#out.apart + 1] = "nottaken", true, row
		elseif one.group == 0 then wait(row, "line")
		else seat(row) end
	end
	out.line = line and true or nil

	-- the order of the sign-ups: who said coming or late in time has a place while there is one (EVT-27); then, on the reserve, who found
	-- none, who said reserve, and who came after the closing. Only the first of the three get a place by themselves (EVT-29)
	local first, second, last = {}, {}, {}
	for _, row in ipairs(all) do
		local a = row.rec.a
		if seated[row] then a = nil
		elseif row.why then a = nil out.apart[#out.apart + 1] = row
		elseif a == "t" then out.tentative[#out.tentative + 1] = row
		elseif not HOLDS[a] then out.absent[#out.absent + 1] = row
		else
			local list = row.after and last or a == "r" and second or first
			list[#list + 1] = row
		end
	end
	table.sort(first, byPlace) table.sort(second, byPlace) table.sort(last, byPlace)
	table.sort(out.apart, byChar) table.sort(out.tentative, byChar) table.sort(out.absent, byChar)
	local none = {}
	for _, row in ipairs(first) do
		local role = out.roles[row.role]
		if line then none[#none + 1] = { row, "line" }
		elseif e.m and #out.places >= e.m then none[#none + 1] = { row, "full" }
		elseif role.max and role.n >= role.max then none[#none + 1] = { row, "role" }
		else seat(row) end
	end
	for _, one in ipairs(none) do wait(one[1], one[2]) end
	for _, row in ipairs(second) do wait(row, "answer") end
	for _, row in ipairs(last) do wait(row, "closed") end

	local full = true
	for _, role in pairs(out.roles) do full = full and role.max ~= nil and role.n >= role.max end
	out.full = full or e.m ~= nil and #out.places >= e.m
	out.free = e.m and math.max(0, e.m - #out.places) or nil
	out.state = GE.State(e, out.full, world.now, world.realm, world.offset)
	return out
end

-- What this client knows of the guild. A roster that is not whole yet makes nobody "gone".
local function world()
	local s, whole = store(), nil
	return { now = now(), realm = realm(), offset = ns.Dates.Offset() or 0,
		member = function(guid)
			local m = s:MemberByGUID(guid)
			if m then return { rankIndex = m.rankIndex, level = (ns.Roster:Member(guid) or m).level } end
			if whole == nil then whole = ns.Roster:IsComplete() end
			return not whole and {} or nil
		end,
		others = function(guid)
			local out, rec = {}, s:Get("accounts", guid)
			for _, c in ipairs(rec and type(rec.chars) == "table" and rec.chars or {}) do
				local other = type(c) == "table" and c.guid or c
				if other ~= guid and s:SameAccount(guid, other) then out[#out + 1] = other end
			end
			return out
		end }
end

function GE:Standing(k, places)
	local e = self:Event(k)
	if not e then return nil, "missing" end
	if not store():RosterReady() then return nil, "roster" end
	local line = self:Lineup(k)
	if places and not GE.ByFDCP(e) then line = { p = places } end
	return GE.Work(e, self:SignUps(k), line, world())
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function refuse(why, more) stats.refused = stats.refused + 1 return nil, why, more end

local function put(id, body)
	local rec, why = store():Put(GE.SET, id, body)
	if not rec then return refuse(why) end
	stats.written = stats.written + 1
	return rec
end

local function form(f, start)
	local out = { s = start }
	for k in pairs(FORM) do out[k] = f[k] end
	return out
end

-- The event that this player may change, and its fields to write again.
local function editable(k)
	local ok, why = here()
	if not ok then return refuse(why) end
	local e = GE:Event(k)
	if not e then return refuse("missing") end
	local can, as = GE.CanEdit(k)
	if not can then return refuse("authority") end
	if e.st == "x" then return refuse("cancelled") end
	if over(e) then return refuse("over") end
	local body = form(e, e.s)
	body.st, body.z, body.of = e.st, e.z, as and true or nil
	return e, body
end

local function closing(e) return GE.Closing(e, ns.Dates.Offset()) end

-- The `z` of an event that is not closed by hand, whose sign-ups were open until `was`: nil while the automatic closing is still to come.
local function closed(e, was)
	local t = floor(now()) + 1
	e.st, e.z = nil, nil
	if not was or closing(e) >= t then return nil end
	was = math.min(was, t)
	return was > closing(e) and was or nil
end

function GE:Create(kind, f)
	local ok, why = here()
	if not ok then return refuse(why) end
	if not (kind == "o" and GE.CanOfficial() or kind == "m" and GE.CanRun()) then return refuse("authority") end
	local wrong, t = GE.WrongField(f), realm()
	if wrong then return refuse(wrong) end
	if not whole(f.s, t + GE.SOONEST, t + GE.AHEAD * DAY) or f.s % 60 ~= 0 then return refuse("start") end
	local n = 0
	for _, x in ipairs(self:Events()) do
		if x.kind == kind and not over(x.event) and x.event.st ~= "x" and (kind == "o" or store():SameAccount(me(), x.creator)) then n = n + 1 end
	end
	if n >= (kind == "o" and GE.OFFICIAL_MAX or GE.RUNS_MAX) then return refuse("full") end
	-- the second of the day it is written in: two computers of one player do not take the same number
	local day, num = floor(f.s / DAY), floor(now()) % DAY + 1
	local function id() return ("E:%s%d:%s:%d"):format(kind, day, me(), num) end
	while store():Get(GE.SET, id()) do num = num % 99999 + 1 end
	return put(id(), form(f, f.s))
end

function GE:Change(k, f)
	local e, body = editable(k)
	if not e then return nil, body end
	local wrong = GE.WrongField(f)
	if wrong then return refuse(wrong) end
	local start = f.s or e.s
	if start ~= e.s then
		if not whole(start, realm(), 2 ^ 32) or start % 60 ~= 0 then return refuse("start") end
		if floor(start / DAY) > GE.Key(e.id).day + GE.MOVE then return refuse("moved") end   -- EVT-17: for another week it is duplicated
	end
	local new = form(f, start)
	new.st, new.z, new.of = body.st, body.z, body.of
	-- the automatic closing is in the past now: who had signed up until this moment was in time, and keeps the place
	if not new.st then new.z = closed(new, closing(e)) end
	return put(e.id, new)
end

function GE:Close(k, by)
	local e, body = editable(k)
	if not e then return nil, body end
	if by and e.st ~= "c" then body.st, body.z = "c", math.min(closing(e), floor(now()))
	elseif not by then body.st, body.z = nil, closed(body, e.z) end
	return put(e.id, body)
end

function GE:Cancel(k, reason)
	local e, body = editable(k)
	if not e then return nil, body end
	body.st, body.y, body.z = "x", reason ~= "" and reason or nil, nil
	if body.y ~= nil and not text(body.y, GE.REASON_MAX) then return refuse("note") end
	return put(e.id, body)
end

-- EVT-19: who signed up must read that it was cancelled. An officer cancels a run, and does not delete it.
function GE:Delete(k)
	local ok, why = here()
	if not ok then return refuse(why) end
	local e = self:Event(k)
	if not e then return refuse("missing") end
	local can, as = GE.CanEdit(k)
	if not can or as then return refuse("authority") end
	if GE.Key(e.id).rep then return refuse("repeat") end   -- its record would bring the evening back from the repeat: it is cancelled
	if next(self:SignUps(k)) then return refuse("signed") end
	if get(GE.LineupId(k)) then put(GE.LineupId(k), { del = true }) end
	return put(e.id, { del = true })
end

-- The answer of the player with one of their characters (EVT-06, EVT-23 to EVT-25, EVT-28). `change`: another character of theirs has
-- signed up for it, and gives way. Whoever had said to come and does not any more has withdrawn.
function GE:Sign(char, k, f, change)
	local ok, why = here()
	if not ok then return refuse(why) end
	if type(char) ~= "string" or not store():SameAccount(me(), char) or not store():MemberByGUID(char) then return refuse("own") end
	local e = self:Event(k)
	if not e then return refuse("missing") end
	if e.st == "x" then return refuse("cancelled") end
	if over(e) then return refuse("over") end
	if not (HOLDS[f.a] or f.a == "t" or f.a == "n") or not whole(f.s, 1, 3) or not GE.ROLES[f.r] then return refuse("answer") end
	local note = f.n ~= "" and f.n or nil
	if note and not text(note, GE.NOTE_MAX) then return refuse("note") end
	local old, others = nil, {}
	for who, rec in pairs(self:SignUps(k)) do
		if who == char then old = rec elseif store():SameAccount(me(), who) then others[#others + 1] = who end
	end
	if others[1] and not change then return refuse("other", others[1]) end
	local a, place, same = f.a, nil, nil
	if a == "n" and old and old.a ~= "n" then a = "w" end
	if HOLDS[a] then
		same = old and old.p and old.r == f.r and (old.a == "r") == (a == "r")   -- coming and late are one place
		place = same and old.p or floor(now())
	end
	local body = { a = a, s = f.s, r = f.r, n = note, p = place, t = e.s }
	if e.f and place and not same then   -- closed when full: no reserve to go to
		if not store():RosterReady() then return refuse("roster") end
		local signs = self:SignUps(k)
		for _, who in ipairs(others) do signs[who] = nil end
		signs[char] = { a = a, r = f.r, p = place, t = e.s, time = floor(now()) }
		local st = GE.Work(e, signs, self:Lineup(k), world())
		if not st.rows[char].place and (st.full or st.rows[char].why == "role") then return refuse("full") end
	end
	local rec, no = put(GE.SignId(char, k), body)
	if not rec then return nil, no end
	for _, who in ipairs(others) do put(GE.SignId(who, k), { del = true }) end
	return rec
end

-- One save is one record (EVT-34). `places`, `discord`: the texts of the record, as GE.Places and GE.Discord read them.
function GE:SaveLineup(k, places, discord)
	local e, body = editable(k)
	if not e then return nil, body end
	if GE.ByFDCP(e) then return refuse("source") end
	local x = GE.Key(e.id)
	if not GE.Places(places, x.kind == "m") or discord ~= nil and (x.kind ~= "o" or not GE.Discord(discord)) then return refuse("lineup") end
	return put(GE.LineupId(k), { p = places, h = discord, of = body.of })
end

---------------------------------------------------------------------------------------------------------------------
-- Repeats and templates (M32.10; SPEC-30 §3.4, EVT-21, EVT-22)
---------------------------------------------------------------------------------------------------------------------
-- A repeat R:<creator>:r<n> is one record; its evenings are worked out by every client from it alone (EVT-21): the days b, b + 7e, ... up to u,
-- each "o<day>:<creator>:r<n>", the start at the minute h of the realm's day. Only day numbers and minutes: no clock of the computer and no
-- summer time goes into a name or a start, so every client says the same. An evening shows from `a` days before its day until its records end
-- (GE.KEEP days after it). An evening that is changed or cancelled has a record E of its own with the same name (EVT-22): that one is shown, and
-- it stays when the repeat changes. A deleted record of an evening hides it too: nobody can make it come back from the repeat.
GE.TEMPLATES_MAX = 20
GE.ENDING = 14                                  -- days before the last day: the Action Center asks whether to go on
GE.AHEADS = { 7, 10, 14, 21 }                   -- the choices of the form (the record allows 7 to 21)

local function today() return floor(realm() / DAY) end
GE.Today = today

-- 0 Sunday ... 6 Saturday of a day number (1 January 1970 was a Thursday).
function GE.Weekday(day) return (day + 4) % 7 end

function GE.RepeatId(creator, n) return ("R:%s:r%d"):format(creator, n) end
-- The id of the repeat of an evening's key, or nil.
function GE.RepeatOf(k)
	local x = type(k) == "string" and key(k)
	return x and x.rep and GE.RepeatId(x.creator, x.n) or nil
end

function GE.IsEvening(rep, day) return day >= rep.b and day <= rep.u and (day - rep.b) % (7 * rep.e) == 0 end

-- The days of the evenings of `rep` from `from` to `to`, in order.
function GE.Days(rep, from, to)
	local step, out = 7 * rep.e, {}
	local first = rep.b
	if from > first then first = rep.b + math.ceil((from - rep.b) / step) * step end
	for day = first, math.min(rep.u, to), step do out[#out + 1] = day end
	return out
end

-- The evening as the repeat makes it. Never written as it is: a change writes the form of it (GE:Change, GE:Cancel).
function GE.Evening(rep, day)
	local x = GE.Key(rep.id)
	local e = { id = ("E:o%d:%s:r%d"):format(day, x.creator, x.n), author = rep.author, rev = rep.rev, time = rep.time, s = day * DAY + rep.h * 60, worked = true }
	for k in pairs(FORM) do e[k] = rep[k] end
	if rep.r then e.r = {} for role, n in pairs(rep.r) do e.r[role] = n end end
	if rep.o then e.o = { unpack(rep.o) } end
	return e
end

-- Whether the first evening has been shown: from then on its weekday and how often stay, or the evenings would change their names.
function GE.Begun(rep) return rep.b <= today() + rep.a end

local function shown(rep, day, d) return day <= d + rep.a and day >= d - GE.KEEP end

-- The evening `k` worked out from its repeat, when it has no record of its own and is shown now; else nil.
function GE.Worked(k)
	local x = GE.Enabled() and type(k) == "string" and key(k)
	if not (x and x.rep) or store():Get(GE.SET, GE.EventId(k)) then return nil end
	local rep = get(GE.RepeatId(x.creator, x.n))
	if not (rep and GE.IsEvening(rep, x.day) and shown(rep, x.day, today())) then return nil end
	local e = GE.Evening(rep, x.day)
	return live(e, now()) and e or nil
end

-- fn(event, GE.Key) for each evening of the live repeats that is shown and has no record of its own.
function GE.EachWorked(fn)
	local t, d = now(), today()
	each("R", function(rep)
		for _, day in ipairs(GE.Days(rep, d - GE.KEEP, d + rep.a)) do
			local e = GE.Evening(rep, day)
			if store():Get(GE.SET, e.id) == nil and live(e, t) then fn(e, GE.Key(e.id)) end
		end
	end)
end

local function byTitle(a, b) if a.n ~= b.n then return tostring(a.n) < tostring(b.n) end return a.id < b.id end
local function list(kind)
	local out = {}
	each(kind, function(rec) out[#out + 1] = rec end)
	table.sort(out, byTitle)
	return out
end
function GE:Repeats() return list("R") end
function GE:Templates() return list("T") end
function GE:Repeat(id) return type(id) == "string" and id:sub(1, 2) == "R:" and get(id) or nil end
function GE:Template(id) return type(id) == "string" and id:sub(1, 2) == "T:" and get(id) or nil end

-- Another repeat of the same title that begins in the three weeks after the last day: it goes on, and nobody is asked any more.
local function goesOn(rep)
	local found = false
	each("R", function(other) if other.id ~= rep.id and other.n == rep.n and other.b > rep.u and other.b <= rep.u + 21 then found = true end end)
	return found
end

-- The repeats that end in the next GE.ENDING days and that no other one goes on from (SPEC-30 §3.4): { rep, left = days }.
function GE:Ending()
	local out, d = {}, today()
	for _, rep in ipairs(self:Repeats()) do
		if rep.u >= d and rep.u - d <= GE.ENDING and not goesOn(rep) then out[#out + 1] = { rep = rep, left = rep.u - d } end
	end
	return out
end

local function official()
	local ok, why = here()
	if not ok then return false, why end
	if not GE.CanOfficial() then return false, "authority" end
	return true
end

-- A new name: the second of the day it is written in, or the next free one.
local function fresh(pattern)
	local num = floor(now()) % DAY + 1
	while store():Get(GE.SET, pattern:format(me(), num)) do num = num % 99999 + 1 end
	return pattern:format(me(), num)
end

local function copyForm(f, out)
	for k in pairs(FORM) do out[k] = f[k] end
	return out
end

-- The evenings of `rep` after `last` that people had answered, or that have a record of their own, are cancelled: who signed up must read it
-- (EVT-19). An evening that nobody answered just goes. Returns how many were cancelled.
local function leave(rep, last)
	local n, d = 0, today()
	for _, day in ipairs(GE.Days(rep, math.max(last + 1, d), d + rep.a)) do
		local k = GE.Evening(rep, day).id:sub(3)
		local e = GE:Event(k)
		if e and e.st ~= "x" and (not e.worked or next(GE:SignUps(k))) and GE:Cancel(k, "") then n = n + 1 end
	end
	return n
end

-- Saves a repeat: `id` nil makes a new one. `f`: the form and h (minute of the day), e (1 or 2 weeks), a (days ahead), b (first day), u (last day).
-- Once it has begun, b and e stay. A last day brought nearer cancels the evenings that had answers and come after it.
function GE:SaveRepeat(id, f)
	local ok, why = official()
	if not ok then return refuse(why) end
	local old = id and self:Repeat(id)
	if id and not old then return refuse("missing") end
	local wrong = GE.WrongField(f)
	if wrong then return refuse(wrong) end
	local d = today()
	local b, e = f.b, f.e
	if old and GE.Begun(old) then
		if b ~= old.b or e ~= old.e then return refuse("begun") end
	elseif not whole(b, d, d + GE.AHEAD) then return refuse("first") end
	if e ~= 1 and e ~= 2 then return refuse("every") end
	if not whole(f.h, 0, 1439) then return refuse("start") end
	if not whole(f.a, 7, 21) then return refuse("ahead") end
	if not whole(f.u, math.max(b, d), b + GE.REPEAT_DAYS) then return refuse("last") end
	local body = copyForm(f, { h = f.h, e = e, a = f.a, b = b, u = f.u })
	if old and f.u < old.u then leave(old, f.u) end
	return put(id or fresh("R:%s:r%d"), body)
end

-- No evening after today: the last day is today. A repeat that has not begun goes. The evenings that had answers are cancelled.
function GE:EndRepeat(id)
	local ok, why = official()
	if not ok then return refuse(why) end
	local rep = self:Repeat(id)
	if not rep then return refuse("missing") end
	local d = today()
	if rep.b > d then
		leave(rep, rep.b - 1)
		return put(id, { del = true })
	end
	if rep.u <= d then return refuse("ended") end
	leave(rep, d)
	return put(id, copyForm(rep, { h = rep.h, e = rep.e, a = rep.a, b = rep.b, u = d }))
end

-- Goes on: a new repeat with the same form, from the first evening after the last day (or the next one from today), as long as the old one.
-- A repeat lasts at most 26 weeks from its first day (the record of M32.2), so going on is a new one, whose evenings have other names.
function GE:GoOn(id)
	local ok, why = official()
	if not ok then return refuse(why) end
	local rep = self:Repeat(id)
	if not rep then return refuse("missing") end
	local step, d = 7 * rep.e, today()
	local b = rep.u - (rep.u - rep.b) % step + step
	if b < d then b = rep.b + math.ceil((d - rep.b) / step) * step end
	local body = copyForm(rep, { h = rep.h, e = rep.e, a = rep.a, b = b, u = b + math.max(rep.u - rep.b, step) })
	if body.u > b + GE.REPEAT_DAYS then body.u = b + GE.REPEAT_DAYS end
	if b > d + GE.AHEAD then return refuse("first") end
	return put(fresh("R:%s:r%d"), body)
end

-- Saves a template: `id` nil makes a new one (at most GE.TEMPLATES_MAX in the guild, asked here only). `f`: the form, h = the minute or nil.
function GE:SaveTemplate(id, f)
	local ok, why = official()
	if not ok then return refuse(why) end
	if id and not self:Template(id) then return refuse("missing") end
	local wrong = GE.WrongField(f)
	if wrong then return refuse(wrong) end
	if f.h ~= nil and not whole(f.h, 0, 1439) then return refuse("start") end
	if not id and #self:Templates() >= GE.TEMPLATES_MAX then return refuse("templates") end
	return put(id or fresh("T:%s:%d"), copyForm(f, { h = f.h }))
end

function GE:DeleteTemplate(id)
	local ok, why = official()
	if not ok then return refuse(why) end
	if not self:Template(id) then return refuse("missing") end
	return put(id, { del = true })
end

---------------------------------------------------------------------------------------------------------------------
-- Events and /accord debug
---------------------------------------------------------------------------------------------------------------------
function GE:Reset() received, choice = {}, nil end

-- An event of a chosen rank may come before the choice, and is refused for its right: when the choice changes it is looked at again.
local function chosen()
	local rec = store():Get("guildcfg", GE.CONFIG_ID)
	local of = rec and tostring(rec.author) .. ":" .. tostring(rec.time) .. ":" .. tostring(rec.rev) or "none"
	if of == choice then return end
	choice = of
	local facade = ns.Engine.Live.Facade()
	if facade then facade.host.node:RightsChanged() facade:All() end
	ns.Bus:Emit("GUILD_EVENTS_CHANGED")
end

-- Counts only: never a name, a GUID or a text.
function GE:DebugLines()
	if not GE.Enabled() then return {} end
	local n = { E = 0, S = 0, L = 0, R = 0, T = 0 }
	for kind in pairs(n) do each(kind, function() n[kind] = n[kind] + 1 end) end
	local w = 0
	GE.EachWorked(function() w = w + 1 end)
	return { ("GuildEvents: %d event(s), %d sign-up(s), %d line-up(s), %d repeat(s) with %d evening(s) worked out, %d template(s); this session %d written, %d refused"):format(
		n.E, n.S, n.L, n.R, w, n.T, stats.written, stats.refused) }
end

if ns.addon then
	ns.addon.GuildEvents = GE
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == GE.SET then ns.Bus:Emit("GUILD_EVENTS_CHANGED")
			elseif set == "guildcfg" and id == GE.CONFIG_ID and GE.Enabled() then chosen() end
		end)
		ns.Bus:On("GUILD_CHANGED", function() GE:Reset() end)
	end
end
