-- GuildEvents: the guild's events, sign-ups and line-ups inside Accord (M32.2; SPEC-30, ADR 0049): the records, who may write each, when
-- each ends, and the ranks that the officers chose. Lua 5.1. OFF until M32.7: Core/Features.lua `schedule`, which needs `season`; and only
-- on the new sync engine. Places, order and reserve come with M32.3, the pages with M32.4.
--
-- The KEY of an event says what it is: "<o|m><first day>:<creator GUID>:<number>", o = official, m = a member's run, the day in days
-- since 1970 of the realm's calendar; an evening of a repeat "o<day>:<creator GUID>:r<number>". It is in the name of every record of the
-- event, so nobody makes an official event out of a run (EVT-09, EVT-40), and all of them end on one day (SPEC-30 §6.3).
--
-- The records of the set `events` (Net/Store.lua, Engine/Sets.lua). Fields are short because each one travels:
--   E:<key>            an event: the FORM and s = start (realm date and time read as UTC, as Calendar.Stamp), st = nil | "c" closed by hand |
--                      "x" cancelled, y = the reason, of = true on a run that an officer changed or cancelled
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
-- R, T and K are the second release's: known here, so that nobody refuses them later, and written by nobody (SPEC-30 §6.5).
--
-- Who writes: E:o, L:o, R, T the officers and the chosen ranks; K officers; S the account of the character; E:m, L:m the creator's account,
-- or an officer who says so (`of`). The engine asks (Engine/Sets.lua `whoOf`), and here ValidRecord, ByOfficer and IsWriter.
-- The limits on how many (60 official, 3 runs of a player) are asked by who creates, never of a record that comes: two clients would
-- disagree on which one is the fourth. Neither is the rank from which a run may be made.
--
--   GuildEvents.Enabled(), .Key(id) -> { rec, kind, day, creator, n, rep, key, char }
--   GuildEvents:Create("o" | "m", form) -> record | nil, reason        :Change(key, form)      :Close(key, true | false)
--   GuildEvents:Cancel(key, reason)     :Delete(key) only without sign-ups (EVT-19)
--   GuildEvents:Sign(character, key, { a, s, r, n }, change) -> record | nil, "other", character (another own one has signed: EVT-24)
--   GuildEvents:SaveLineup(key, places, discord)
--   GuildEvents:Events(), :Event(key), :SignUps(key) -> { character = record }, :Lineup(key)
--   GuildEvents.CanOfficial(), .CanRun(), .CanEdit(key), GuildEvents:SetRanks(indexes, from)
-- Reasons: "off", "demo", "guild", "roster", "player", "authority", "missing", "over", "cancelled", "start", "moved", "full", "signed",
-- "other", "own", "rank", a field of the form (GE.WrongField), "answer", "note", "lineup", or a reason of Store:Put ("size", ...).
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
	E = { s = true, st = true, y = true, of = true }, R = { h = true, e = true, a = true, b = true, u = true }, T = { h = true },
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
function GE:Event(k) return get(GE.EventId(k)) end
function GE:Lineup(k) return get(GE.LineupId(k)) end

local function each(kind, fn)
	if not GE.Enabled() then return end
	local t = now()
	for id, rec in pairs(store():Records(GE.SET)) do
		if id:sub(1, 1) == kind and live(rec, t) then fn(rec, GE.Key(id)) end
	end
end

-- The events, by their start: what their name says (GE.Key), and `event` = the record.
function GE:Events()
	local out = {}
	each("E", function(rec, x) x.event = rec out[#out + 1] = x end)
	table.sort(out, function(a, b) if a.event.s ~= b.event.s then return a.event.s < b.event.s end return a.key < b.key end)
	return out
end

function GE:SignUps(k)
	local out = {}
	each("S", function(rec, x) if x.key == k then out[x.char] = rec end end)
	return out
end

local function over(e) return realm() >= e.s + e.l * 60 end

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
	body.st, body.of = e.st, as and true or nil
	return e, body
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
	new.st, new.of = body.st, body.of
	return put(e.id, new)
end

function GE:Close(k, closed)
	local e, body = editable(k)
	if not e then return nil, body end
	body.st = closed and "c" or nil
	return put(e.id, body)
end

function GE:Cancel(k, reason)
	local e, body = editable(k)
	if not e then return nil, body end
	body.st, body.y = "x", reason ~= "" and reason or nil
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
	if next(self:SignUps(k)) then return refuse("signed") end
	if self:Lineup(k) then put(GE.LineupId(k), { del = true }) end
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
	local a, place = f.a, nil
	if a == "n" and old and old.a ~= "n" then a = "w" end
	if HOLDS[a] then
		local same = old and old.p and old.r == f.r and (old.a == "r") == (a == "r")   -- coming and late are one place
		place = same and old.p or floor(now())
	end
	local rec, no = put(GE.SignId(char, k), { a = a, s = f.s, r = f.r, n = note, p = place, t = e.s })
	if not rec then return nil, no end
	for _, who in ipairs(others) do put(GE.SignId(who, k), { del = true }) end
	return rec
end

-- One save is one record (EVT-34). `places`, `discord`: the texts of the record, as GE.Places and GE.Discord read them.
function GE:SaveLineup(k, places, discord)
	local e, body = editable(k)
	if not e then return nil, body end
	local x = GE.Key(e.id)
	if not GE.Places(places, x.kind == "m") or discord ~= nil and (x.kind ~= "o" or not GE.Discord(discord)) then return refuse("lineup") end
	return put(GE.LineupId(k), { p = places, h = discord, of = body.of })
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
	local n = { E = 0, S = 0, L = 0 }
	for kind in pairs(n) do each(kind, function() n[kind] = n[kind] + 1 end) end
	return { ("GuildEvents: %d event(s), %d sign-up(s), %d line-up(s); this session %d written, %d refused"):format(n.E, n.S, n.L, stats.written, stats.refused) }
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
