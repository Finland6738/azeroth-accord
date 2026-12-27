-- Legacy: the guild's firsts and achievements, the set `legacy` (M15.3; SPEC-19 §4, LEG-01..LEG-05; SPEC-10 Q68;
-- ADR 0030). Lua 5.1.
--
-- An ordinary set of the guild (GUILD, with the summary kind `lg` of its own, SPEC-19 §10.2) with three kinds of record:
--   L:<type>:<key>   an automatic entry, written by a member who saw it (rev 1, never changed): { t, who, at, lvl? }
--       boss  the encounter id    the first kill of a raid or world boss in a guild group (at least half of the group)
--       max   an account key      the first character of an account that reached the highest level (written by it)
--       prof  a profession id     the first of the guild at the top of a profession (written by that character)
--       ach   an achievement id   a game achievement announced in guild chat, the first time for the guild
--   O:<n>            an officer's entry, also about the past: { title, text, day, who? }; n is when it was created
--   X:<entry id>     an officer hid that entry for everyone, even one not arrived yet: { why? }
-- The id of an automatic entry comes from what happened: every client that saw it writes the SAME id and the store keeps
-- ONE. Of two with that id every client keeps the one with the earliest `at`, then the greater author (LEG-01).
-- After the event a client waits a random 5-60 s and writes only if no entry with that id arrived meanwhile; the
-- character of a `max` or `prof` entry writes at once. Nothing is written during an encounter.
--
--   Legacy.Enabled()                      Community.On("legacy")
--   Legacy.Parse(id), Legacy.ValidRecord(rec)
--   Legacy:OnEncounter(encounterID, name, success), Legacy:OnLevelUp(level), Legacy:OnSkills(),
--   Legacy:OnAchievement(text, playerName, guid)                              the game's events
--   Legacy:List({ filter, search, sort = "newest" | "oldest" }), Legacy:Get(id), Legacy:Count(), Legacy:Full()
--   Legacy:Add({ title, text, day, who }), Legacy:Edit(id, spec), Legacy:Hide(id, why)   officers; the record, or nil, why
--   Legacy.Command()                      /accord legacy
-- Switch: Core/Features.lua "community" and the guild's switch (Data/Community.lua). No local data.
-- Bus: LEGACY_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Legacy = {}
ns.Legacy, ns.modules = Legacy, ns.modules or {}
ns.modules.Legacy = Legacy

local type, pairs, ipairs, tostring, tonumber, next, floor = type, pairs, ipairs, tostring, tonumber, next, math.floor
local random = math.random
local sort, concat = table.sort, table.concat
local format = string.format
local DAY, HOUR = 86400, 3600

Legacy.SET = "legacy"
Legacy.MODULE = "legacy"          -- of the notices
Legacy.MAX = 500                  -- entries of the guild (LEG-05, SPEC-10 Q68)
Legacy.TEXT_T = 60                -- bytes of the game's text of an automatic entry
Legacy.TITLE_MAX = 60             -- bytes of an officer's title
Legacy.TEXT_MAX = 400             -- bytes of an officer's text
Legacy.LINES_MAX = 6
Legacy.WHY_MAX = 80
Legacy.NAME_MAX = 48              -- bytes of a character's name
Legacy.WHO_MAX = 40               -- names of an automatic entry
Legacy.OFFICER_WHO_MAX = 10
Legacy.WAIT = { 5, 60 }           -- seconds before an entry of something many saw is written (§4.3)
Legacy.CROWD = { boss = 40, ach = 200 }   -- how many clients may see it together: the random wait is shaped for them
Legacy.RETRY = 10                 -- seconds before a write held by an encounter is tried again
Legacy.AT_SLACK = DAY             -- `at` at most this long before the record's time (LEG-02)
Legacy.PER_HOUR = 5               -- automatic entries of one author (LEG-04)
Legacy.PER_DAY = 20
Legacy.PROF_MAX = 300             -- the top of a profession [verify on Forever]
Legacy.ENTRY_BYTES = 3072         -- estimated sizes (Config.EstimateSize), every field at its longest
Legacy.OFFICER_BYTES = 1536
Legacy.HIDE_BYTES = 256
Legacy.NOTICE_DAYS = 7            -- an entry written longer ago is history, not news
Legacy.DELAY = 1                  -- seconds the changes are collected before the notices go out
Legacy.TYPES = { boss = true, max = true, prof = true, ach = true }
Legacy.NOTIFIED = { boss = true, prof = true, ach = true, officer = true }
Legacy.FILTERS = { "all", "boss", "max", "prof", "ach", "officer" }

local ENTRY_FIELDS = { id = true, author = true, rev = true, time = true, t = true, who = true, at = true, lvl = true }
local OFFICER_FIELDS = { id = true, author = true, rev = true, time = true, title = true, text = true, day = true,
	who = true }
local HIDE_FIELDS = { id = true, author = true, rev = true, time = true, why = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

function Legacy.Enabled() return ns.Community ~= nil and ns.Community.On("legacy") end

---------------------------------------------------------------------------------------------------------------------
-- Ids and texts
---------------------------------------------------------------------------------------------------------------------
local function entryId(id)
	local kind, key = id:match("^L:(%l+):(.+)$")
	if kind then
		if not Legacy.TYPES[kind] then return nil end
		if kind == "max" then
			if not (#key <= 40 and key:find("^Player%-%d+%-%x+$")) then return nil end
		elseif not (key:find("^[1-9]%d*$") and #key <= 9) then
			return nil
		end
		return "L", kind, key
	end
	local n = id:match("^O:([1-9]%d*)$")
	if n and #n <= 10 then return "O", "officer", tonumber(n) end
	return nil
end

-- "L", the type and the key; "O", "officer" and its number; "X" and the id it hides. Nil for anything else.
function Legacy.Parse(id)
	if type(id) ~= "string" then return nil end
	local hidden = id:match("^X:(.+)$")
	if hidden then
		if not entryId(hidden) then return nil end
		return "X", hidden
	end
	return entryId(id)
end

function Legacy.Id(kind, key) return format("L:%s:%s", kind, tostring(key)) end
function Legacy.HideId(id) return "X:" .. tostring(id) end

-- One line of at most `limit` bytes: no control characters, no "|" (SPEC-15 §4.4), trimmed, cut at a character boundary.
local function cut(text, limit)
	return (ns.Timeline.Clean(ns.News.CleanLine(text), limit):gsub(" $", ""))
end

local function line(v, limit)
	return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]")
end

local function lines(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

local function validNames(list, limit)
	if type(list) ~= "table" then return false end
	local n, seen = 0, {}
	for k in pairs(list) do
		if type(k) ~= "number" then return false end
		n = n + 1
	end
	if n > limit then return false end
	for i = 1, n do
		local name = list[i]
		if not line(name, Legacy.NAME_MAX) or seen[name] then return false end
		seen[name] = true
	end
	return true, n
end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (LEG-01..LEG-04)
---------------------------------------------------------------------------------------------------------------------
local function onlyFields(rec, fields)
	for k in pairs(rec) do if not fields[k] then return false end end
	return true
end

function Legacy.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind, sub = Legacy.Parse(rec.id)
	local size
	if kind == "L" then
		size = Legacy.ENTRY_BYTES
		if not (onlyFields(rec, ENTRY_FIELDS) and rec.rev == 1 and line(rec.t, Legacy.TEXT_T)) then return false end
		local ok, n = validNames(rec.who, Legacy.WHO_MAX)
		if not (ok and n >= 1) then return false end
		local t, at = rec.time, rec.at
		if not (type(t) == "number" and type(at) == "number" and at == floor(at) and at > 0 and at <= t
			and at >= t - Legacy.AT_SLACK) then
			return false
		end
		if rec.lvl ~= nil and not int(rec.lvl, 1, 1000) then return false end
		if (sub == "max" or sub == "prof") and not (n == 1 and rec.lvl ~= nil) then return false end
	elseif kind == "O" then
		size = Legacy.OFFICER_BYTES
		if not (onlyFields(rec, OFFICER_FIELDS) and line(rec.title, Legacy.TITLE_MAX)) then return false end
		local text = rec.text
		if not (type(text) == "string" and #text <= Legacy.TEXT_MAX and text == ns.News.CleanBody(text)
			and lines(text) <= Legacy.LINES_MAX) then
			return false
		end
		-- the day it happened, also in the past, never after the day it was written
		if not (type(rec.time) == "number" and ns.Timeline.DayNumber(rec.day)
			and rec.day <= ns.Timeline.DayOf(rec.time)) then
			return false
		end
		if rec.who ~= nil and not validNames(rec.who, Legacy.OFFICER_WHO_MAX) then return false end
	elseif kind == "X" then
		size = Legacy.HIDE_BYTES
		if not (onlyFields(rec, HIDE_FIELDS) and (rec.why == nil or line(rec.why, Legacy.WHY_MAX))) then return false end
	else
		return false
	end
	return ns.Config.EstimateSize(rec) <= size
end

ns.Store.Define("legacy", {   -- the guild's firsts (M15.3, SPEC-19 §4): "L:<type>:<key>" an automatic entry, written by
	feature = "community",                     -- any member who saw it, "O:<n>" an officer's entry, "X:<id>" a hidden one
	active = function() return ns.Community ~= nil and ns.Community.On("legacy") end,   -- the guild's switch
	maxBytes = 3072,                           -- 40 names; an officer's entry and "X:" are held smaller by Legacy.ValidRecord
	authority = function(rec) return Legacy.Authority(rec) end,   -- NET-12
	authorAny = true,                          -- an officer's entry stays valid after its author was demoted
	owner = function(rec, s) return Legacy.Owner(rec, s) end,
	compare = function(a, b) return Legacy.Compare(a, b) end,   -- LEG-01: the first stays first
	transition = function(held, rec) return Legacy.Transition(held, rec) end,   -- "locked"
	rate = function(rec) return Legacy.Within(rec) end,   -- LEG-04
	quietWait = true,                          -- a "max" entry whose account is not known yet comes again later
	-- the new engine only: many see the same first at the same moment, and one or two of them write it
	settle = function(rec, held) return Legacy.Settle(rec, held) end,
})

-- The owner rule: the shape, and for `max` that the key is of the author's own account (LEG-02). A client that does not
-- know the account's characters yet lets the entry wait for a later exchange.
function Legacy.Owner(rec, s)
	if not Legacy.ValidRecord(rec) then return false end
	local kind, sub, key = Legacy.Parse(rec.id)
	if kind == "L" and sub == "max" and not (key == rec.author or s:SameAccount(rec.author, key)) then
		return false, "wait"
	end
	return true
end

-- true for the records only officers write (NET-12).
function Legacy.Authority(rec)
	local kind = Legacy.Parse(type(rec) == "table" and rec.id or nil)
	return kind == "O" or kind == "X"
end

-- LEG-01: the first stays the first. Two automatic entries of one id: the earliest `at`, then the greater author.
function Legacy.Compare(a, b)
	if Legacy.Parse(a.id) == "L" and type(b.at) == "number" and type(a.at) == "number" then
		if a.at ~= b.at then return a.at < b.at and 1 or -1 end
		if a.author ~= b.author then return tostring(a.author) > tostring(b.author) and 1 or -1 end
	end
	return store().Compare(a, b)
end

-- The new sync engine keeps an entry that many saw (a boss, an achievement) for some minutes and then asks whether the guild still
-- needs it: `held` is the entry that came meanwhile (nil: none). Returns nil for a record that does not wait at all, true when the guild has
-- the entry already: one that is earlier than this one, or of the same moment (the clocks of a raid differ by a second or two, and of
-- forty who saw the same kill each earlier one would write). A later one is another event, and the earliest counts (LEG-01).
Legacy.SAME_EVENT = 5   -- seconds
function Legacy.Settle(rec, held)
	local kind, sub = Legacy.Parse(rec.id)
	if kind ~= "L" or sub == "max" or sub == "prof" then return nil end      -- an officer's, or the character's own: nobody else writes it
	if held == nil or type(held.at) ~= "number" or type(rec.at) ~= "number" then return false end
	return held.at <= rec.at + Legacy.SAME_EVENT
end

-- An automatic entry is written once: its author never changes it.
function Legacy.Transition(held, rec)
	if Legacy.Parse(rec.id) == "L" and type(held) == "table" and held.author == rec.author
		and (held.at ~= rec.at or held.t ~= rec.t or held.lvl ~= rec.lvl
			or concat(held.who or {}, "\n") ~= concat(rec.who or {}, "\n")) then
		return false, "locked"
	end
	return true
end

-- LEG-04: at most PER_HOUR automatic entries of one author in an hour and PER_DAY in a day, by the records' own times,
-- so a client that receives an old history takes it all.
function Legacy.Within(rec)
	if type(rec) ~= "table" or Legacy.Parse(rec.id) ~= "L" then return true end
	local t = rec.time or 0
	local hour, day = 0, 0
	for id, other in pairs(store():Records(Legacy.SET)) do
		if id ~= rec.id and type(other) == "table" and other.author == rec.author and Legacy.Parse(id) == "L" and not store():IsWaiting(Legacy.SET, id) then
			local o = other.time or 0
			if o <= t and o > t - DAY then
				day = day + 1
				if o > t - HOUR then hour = hour + 1 end
			end
		end
	end
	return hour < Legacy.PER_HOUR and day < Legacy.PER_DAY
end

---------------------------------------------------------------------------------------------------------------------
-- Reading what is held
---------------------------------------------------------------------------------------------------------------------
local function held(id)
	local rec = store():Get(Legacy.SET, id)
	return rec ~= nil and Legacy.ValidRecord(rec) and rec or nil
end

local function hiding(id) return held(Legacy.HideId(id)) end

-- The entries of the guild, the hidden ones too (LEG-05).
function Legacy:Count()
	local n = 0
	if not Legacy.Enabled() then return 0 end
	for id in pairs(store():Records(Legacy.SET)) do
		local kind = Legacy.Parse(id)
		if (kind == "L" or kind == "O") and held(id) then n = n + 1 end
	end
	return n
end

function Legacy:Full() return self:Count() >= Legacy.MAX end

---------------------------------------------------------------------------------------------------------------------
-- Writing the automatic entries (§4.2, §4.3)
---------------------------------------------------------------------------------------------------------------------
local epoch = 0
local session, stats

local function newSession()
	epoch = epoch + 1
	session = { pending = {}, profs = nil }
	stats = { written = 0, avoided = 0, skipped = 0 }
end
newSession()

local function ready() return Legacy.Enabled() and me() ~= nil and not demo() end

-- true when the character's account already has its `max` entry, whatever key it was written under.
local function haveMax()
	local mine, s = me(), store()
	local key = ns.Accounts and ns.Accounts:AccountKey(mine) or mine
	if held(Legacy.Id("max", key)) or hiding(Legacy.Id("max", key)) then return true end
	for id, rec in pairs(s:Records(Legacy.SET)) do
		local kind, sub, other = Legacy.Parse(id)
		if kind == "L" and sub == "max" and (rec.author == mine or s:SameAccount(mine, rec.author)
			or s:SameAccount(mine, other)) then
			return true
		end
	end
	return false
end

local function fire(id, fields, mine)
	if mine ~= epoch or not session.pending[id] then return end
	if not ready() then
		session.pending[id] = nil
		return
	end
	if compat().EncounterInProgress() then
		compat().After(Legacy.RETRY, function() fire(id, fields, mine) end)
		return
	end
	session.pending[id] = nil
	-- somebody else wrote it, or an officer hid it, while this client waited
	if held(id) or hiding(id) then
		stats.avoided = stats.avoided + 1
		return
	end
	local probe = { id = id, author = me(), time = now() }
	if Legacy:Full() or not Legacy.Within(probe) then
		stats.skipped = stats.skipped + 1
		return
	end
	fields.at = math.min(fields.at, floor(now()))
	if fields.at < now() - Legacy.AT_SLACK then return end
	if store():Put(Legacy.SET, id, fields) then stats.written = stats.written + 1 end
end

-- The random wait before writing, in WAIT: most draws are near its end and only a few near its start, so among CROWD
-- clients one or two write and their entry reaches the others (Sync.BATCH later) before these do.
function Legacy.Wait(kind, u)
	local lo, hi = Legacy.WAIT[1], Legacy.WAIT[2]
	local crowd = Legacy.CROWD[kind] or Legacy.CROWD.boss
	u = math.max(u or random(), 1e-9)
	local x = 1 + math.log(u) / math.log(crowd)
	return lo + (hi - lo) * math.min(1, math.max(0, x))
end

-- Something worth an entry happened. `first`: this client's own character did it, so it writes at once; else after a
-- random wait. Returns true when a write is on its way.
local function observe(id, fields, first)
	if session.pending[id] then return false end
	if held(id) or hiding(id) then
		stats.avoided = stats.avoided + 1
		return false
	end
	fields.at = floor(now())
	session.pending[id] = true
	local mine = epoch
	local wait = first and 0 or Legacy.Wait((select(2, Legacy.Parse(id))))
	if (wait == 0 and not compat().EncounterInProgress()) or not compat().After(math.max(wait, 1), function()
		fire(id, fields, mine)
	end) then
		fire(id, fields, mine)
	end
	return true
end

-- A character's name as an entry keeps it.
local function nameOf(guid, name)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	if not e and ns.Roster and name then e = ns.Roster:ByName(name) end
	if e then return cut(e.short or e.name, Legacy.NAME_MAX), true end
	return nil, false
end

local function ownName()
	local name = nameOf(me())
	if name and name ~= "" then return name end
	name = cut(compat().Player.FullName() or "", Legacy.NAME_MAX)
	return name ~= "" and name or nil
end

-- The names of the group's guild members, this character first, when at least half of the group is in the guild
-- (SPEC-10 Q68); nil otherwise, also alone.
function Legacy:GuildGroup()
	local G = compat().Group
	local members = G.Members()
	if #members == 0 then return nil end
	local mine = ownName()
	if not mine then return nil end
	local names, seen, guild = { mine }, { [mine] = true }, 1
	for _, m in ipairs(members) do
		local name, known = nameOf(m.guid, m.name)
		if m.inGuild or (m.inGuild == nil and known) then
			guild = guild + 1
			if not name and m.name then name = cut(m.name, Legacy.NAME_MAX) end
			if name and name ~= "" and not seen[name] and #names < Legacy.WHO_MAX then
				seen[name] = true
				names[#names + 1] = name
			end
		end
	end
	if guild * 2 < #members + 1 then return nil end
	return names
end

-- ENCOUNTER_END and BOSS_KILL: a raid boss, or a world boss (an encounter in a raid group outside instances).
function Legacy:OnEncounter(encounterID, name, success)
	local C = compat()
	if C.IsSecret(success) then return false end   -- a kill the client hides is not known to be one, and is never compared
	encounterID, name = C.Readable(encounterID), C.Readable(name)
	if not ready() or success == false or success == 0 then return false end
	if not (int(encounterID, 1, 999999999) and type(name) == "string") then return false end
	local inside, kind = compat().InInstance()
	if inside and kind ~= "raid" then return false end
	if not inside and not compat().Group.InRaid() then return false end
	local text = cut(name, Legacy.TEXT_T)
	local who = text ~= "" and self:GuildGroup() or nil
	if not who then return false end
	return observe(Legacy.Id("boss", encounterID), { t = text, who = who })
end

-- PLAYER_LEVEL_UP: this account's first character at the highest level.
function Legacy:OnLevelUp(level)
	if not ready() then return false end
	level = compat().Readable(level)
	local top = compat().Player.MaxLevel()
	if not (int(level, 1, 1000) and level >= top) or haveMax() then return false end
	local name = ownName()
	if not name then return false end
	local key = ns.Accounts and ns.Accounts:AccountKey(me()) or me()
	return observe(Legacy.Id("max", key), { t = name, who = { name }, lvl = level }, true)
end

-- SKILL_LINES_CHANGED: a profession of this character that reached the top while it played. The first reading is only
-- remembered: a profession already at the top is older than this.
function Legacy:OnSkills()
	if not ready() then
		session.profs = nil
		return 0
	end
	local list = compat().TradeSkill.OwnProfessions()
	if #list == 0 then return 0 end
	local before, after, posted = session.profs, {}, 0
	for _, p in ipairs(list) do
		local id, rank = p.skillLine, p.rank
		if int(id, 1, 999999999) and int(rank, 0, 1000) then
			after[id] = rank
			local old = before and before[id]
			if old and old < Legacy.PROF_MAX and rank >= Legacy.PROF_MAX then
				local name, text = ownName(), cut(p.name, Legacy.TEXT_T)
				if name and text ~= ""
					and observe(Legacy.Id("prof", id), { t = text, who = { name }, lvl = rank }, true) then
					posted = posted + 1
				end
			end
		end
	end
	session.profs = after
	return posted
end

-- CHAT_MSG_GUILD_ACHIEVEMENT: the game announced a member's achievement to the guild. Only the achievement's id and
-- name are read from its link; the line itself is never kept.
function Legacy:OnAchievement(text, playerName, guid)
	if not ready() then return false end
	local C = compat()
	text, playerName, guid = C.Readable(text), C.Readable(playerName), C.Readable(guid)
	if type(text) ~= "string" then return false end
	local id, title = text:match("|Hachievement:([1-9]%d*):[^|]*|h%[(.-)%]|h")
	if not id or #id > 9 then return false end
	title = cut(title, Legacy.TEXT_T)
	local name = nameOf(type(guid) == "string" and guid or nil, type(playerName) == "string" and playerName or nil)
	if title == "" or not name or name == "" then return false end
	return observe(Legacy.Id("ach", id), { t = title, who = { name } })
end

---------------------------------------------------------------------------------------------------------------------
-- Officers (LEG-03)
---------------------------------------------------------------------------------------------------------------------
local function mayWrite()
	if not Legacy.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	return true
end

-- A day typed as "2026-11-29", "20261129" or a number: the number YYYYMMDD, or nil.
function Legacy.ParseDay(value)
	if type(value) == "string" then
		local y, m, d = value:match("^%s*(%d%d%d%d)%-(%d%d?)%-(%d%d?)%s*$")
		if y then value = tonumber(y) * 10000 + tonumber(m) * 100 + tonumber(d)
		else value = tonumber(value:match("^%s*(%d%d%d%d%d%d%d%d)%s*$") or "") end
	end
	return ns.Timeline.DayNumber(value) and value or nil
end

-- Names typed with commas between them, or a list: cleaned, without repeats.
function Legacy.Names(value)
	local list = {}
	if type(value) == "string" then
		for part in value:gmatch("[^,;\n]+") do list[#list + 1] = part end
	elseif type(value) == "table" then
		list = value
	end
	local out, seen = {}, {}
	for _, part in ipairs(list) do
		local name = ns.News.CleanLine(part)
		if name ~= "" and not seen[name] then
			seen[name] = true
			out[#out + 1] = name
		end
	end
	return out
end

local function officerFields(spec)
	spec = type(spec) == "table" and spec or {}
	local title = ns.News.CleanLine(spec.title)
	if title == "" or #title > Legacy.TITLE_MAX then return nil, "title" end
	local text = ns.News.CleanBody(spec.text or "")
	if #text > Legacy.TEXT_MAX then return nil, "text" end
	if lines(text) > Legacy.LINES_MAX then return nil, "lines" end
	local day = Legacy.ParseDay(spec.day)
	if not day or day > ns.Timeline.DayOf(now()) then return nil, "day" end
	local who = Legacy.Names(spec.who)
	if #who > Legacy.OFFICER_WHO_MAX then return nil, "who" end
	for _, name in ipairs(who) do
		if #name > Legacy.NAME_MAX then return nil, "who" end
	end
	return { title = title, text = text, day = day, who = #who > 0 and who or nil }
end

function Legacy:Add(spec)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local fields, bad = officerFields(spec)
	if not fields then return nil, bad end
	if self:Full() then return nil, "limit" end
	local n = floor(now())
	while store():Get(Legacy.SET, "O:" .. n) do n = n + 1 end
	return store():Put(Legacy.SET, "O:" .. n, fields)
end

function Legacy:Edit(id, spec)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	if Legacy.Parse(id) ~= "O" or not held(id) or hiding(id) then return nil, "missing" end
	local fields, bad = officerFields(spec)
	if not fields then return nil, bad end
	return store():Put(Legacy.SET, id, fields)
end

-- Hides an entry for everyone. It stays hidden: there is no way back, and the same id is never written again.
function Legacy:Hide(id, why)
	local ok, reason = mayWrite()
	if not ok then return nil, reason end
	local kind = Legacy.Parse(id)
	if (kind ~= "L" and kind ~= "O") or not held(id) or hiding(id) then return nil, "missing" end
	why = ns.News.CleanLine(why or "")
	if #why > Legacy.WHY_MAX then return nil, "why" end
	return store():Put(Legacy.SET, Legacy.HideId(id), { why = why ~= "" and why or nil })
end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
-- The title of an entry in the language of today; the game's and the officers' texts as they were written.
function Legacy.Title(rec)
	local kind, sub = Legacy.Parse(rec.id)
	if kind == "O" then return rec.title end
	local L = ns.L
	if sub == "boss" then return L["LEGACY_T_BOSS"]:format(rec.t) end
	if sub == "max" then return L["LEGACY_T_MAX"]:format(rec.lvl, rec.t) end
	if sub == "prof" then return L["LEGACY_T_PROF"]:format(rec.lvl, rec.t) end
	return L["LEGACY_T_ACH"]:format(rec.t)
end

local function rowOf(rec, isOfficer)
	local kind, sub = Legacy.Parse(rec.id)
	local x = hiding(rec.id)
	if x and not isOfficer then return nil end
	local at = rec.at
	if kind == "O" then at = ns.Timeline.DayNumber(rec.day) * DAY + DAY / 2 end
	local who = {}
	for i, name in ipairs(rec.who or {}) do who[i] = name end
	return { id = rec.id, kind = sub, title = Legacy.Title(rec), text = rec.text or "", at = at,
		day = rec.day or ns.Timeline.DayOf(rec.at), who = who, hidden = x ~= nil, why = x and x.why or nil,
		time = rec.time, canEdit = isOfficer and kind == "O" and x == nil, canHide = isOfficer and x == nil }
end

local function rows()
	local out = {}
	if not Legacy.Enabled() then return out end
	local isOfficer = officer()
	for id in pairs(store():Records(Legacy.SET)) do
		local kind = Legacy.Parse(id)
		local rec = (kind == "L" or kind == "O") and held(id) or nil
		local row = rec and rowOf(rec, isOfficer)
		if row then out[#out + 1] = row end
	end
	return out
end

function Legacy:Get(id)
	if not Legacy.Enabled() then return nil end
	local kind = Legacy.Parse(id)
	local rec = (kind == "L" or kind == "O") and held(id) or nil
	return rec and rowOf(rec, officer()) or nil
end

local function matches(row, needle)
	if Fold(row.title):find(needle, 1, true) or Fold(row.text):find(needle, 1, true) then return true end
	for _, name in ipairs(row.who) do
		if Fold(name):find(needle, 1, true) then return true end
	end
	return false
end

-- opts = { filter = one of FILTERS, search, sort = "newest" (default) | "oldest" }
function Legacy:List(opts)
	opts = opts or {}
	local needle = type(opts.search) == "string" and opts.search ~= "" and Fold(opts.search) or nil
	local filter = opts.filter ~= "all" and opts.filter or nil
	local out = {}
	for _, row in ipairs(rows()) do
		if (not filter or row.kind == filter) and (not needle or matches(row, needle)) then out[#out + 1] = row end
	end
	local oldest = opts.sort == "oldest"
	sort(out, function(a, b)
		if a.at ~= b.at then
			if oldest then return a.at < b.at end
			return a.at > b.at
		end
		return a.id < b.id
	end)
	return out
end

-- When the first thing the guild's clients recorded by themselves happened.
function Legacy:Since()
	local first
	for _, row in ipairs(rows()) do
		if row.kind ~= "officer" and (not first or row.at < first) then first = row.at end
	end
	return first
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (§4.5): once per new entry
---------------------------------------------------------------------------------------------------------------------
function Legacy:Notices()
	local N = ns.Notify
	if not (Legacy.Enabled() and N and N.Enabled()) or demo() then return 0 end
	local told = N:Seen(Legacy.MODULE)
	if not told then return 0 end
	local list = rows()
	sort(list, function(a, b)
		if a.time ~= b.time then return a.time < b.time end
		return a.id < b.id
	end)
	local t, posted = now(), 0
	for _, row in ipairs(list) do
		-- an officer's entry is news when it was created, not when it was last edited
		local written = row.kind == "officer" and tonumber(row.id:match("^O:(%d+)$")) or row.time
		if Legacy.NOTIFIED[row.kind] and not row.hidden and not told[row.id]
			and written > t - Legacy.NOTICE_DAYS * DAY then
			told[row.id] = true
			posted = posted + 1
			local rec = held(row.id)
			N:Post(Legacy.MODULE, "new", { key = row.id,
				text = row.kind == "officer" and "LEGACY_NOTE_ENTRY" or "LEGACY_NOTE_FIRST",
				args = { rec.title or rec.t }, view = "legacy" })
		end
	end
	return posted
end

---------------------------------------------------------------------------------------------------------------------
-- The command, debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- /accord legacy: the page, or the settings while the feature is not available (no guild, or off for the guild).
function Legacy.Command()
	if not ns.addon then return end
	if Legacy.Enabled() then ns.addon:OpenView("legacy") return end
	ns.addon:Print(ns.L["LEGACY_ERR_OFF"])
	ns.addon:OpenView("settings:community")
end

-- Counts only: never a name or a text (SPEC-09 §6).
function Legacy:DebugLines()
	local entries, hidden = 0, 0
	for id in pairs(store():Records(Legacy.SET)) do
		local kind = Legacy.Parse(id)
		if kind == "X" then hidden = hidden + 1 elseif kind then entries = entries + 1 end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[Legacy.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Guild legacy: %s; %d entr(ies), %d hidden; written %d, not needed %d, held back %d; refused: %s"):format(
		Legacy.Enabled() and "on" or "off", entries, hidden, stats.written, stats.avoided, stats.skipped,
		#reasons > 0 and concat(reasons, ", ") or "none") }
end

Legacy.stats = function() return stats end

local told = false

-- The history changed: after a pause the notices of the new entries go out.
function Legacy:Changed()
	if told or not Legacy.Enabled() then return end
	told = true
	local mine = epoch
	local function post()
		if mine ~= epoch then return end
		told = false
		Legacy:Notices()
	end
	if not (compat() and compat().After(Legacy.DELAY, post)) then post() end
end

function Legacy:Reset()
	newSession()
	told = false
end

if ns.Notify then
	ns.Notify:Register(Legacy.MODULE, { label = "NOTICE_MODULE_LEGACY", order = 57, feature = "community",
		open = function() Legacy.Command() end,
		kinds = { { id = "new", level = "normal", off = "SET_NOTICE_LEGACY_NEW", group = "LEGACY_NOTICE_NEW_MANY" } } })
end

if ns.addon then
	ns.addon.Legacy = Legacy
	ns.EmbedEvents(Legacy)
	pcall(Legacy.RegisterEvent, Legacy, "ENCOUNTER_END", function(_, id, name, _, _, success)
		Legacy:OnEncounter(id, name, success)
	end)
	pcall(Legacy.RegisterEvent, Legacy, "BOSS_KILL", function(_, id, name) Legacy:OnEncounter(id, name) end)
	pcall(Legacy.RegisterEvent, Legacy, "PLAYER_LEVEL_UP", function(_, level) Legacy:OnLevelUp(level) end)
	pcall(Legacy.RegisterEvent, Legacy, "SKILL_LINES_CHANGED", function() Legacy:OnSkills() end)
	pcall(Legacy.RegisterEvent, Legacy, "CHAT_MSG_GUILD_ACHIEVEMENT", function(_, ...)
		local text, playerName = ...
		Legacy:OnAchievement(text, playerName, (select(12, ...)))
	end)
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set ~= Legacy.SET or not Legacy.Enabled() then return end
			emit("LEGACY_CHANGED", id)
			Legacy:Changed()
		end)
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if not Legacy.Enabled() then
				Legacy:Reset()
				if ns.Notify then ns.Notify:Drop(Legacy.MODULE) end
			else
				Legacy:OnSkills()
			end
			emit("LEGACY_CHANGED")
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Legacy:Reset()
			if key then
				Legacy:OnSkills()
				Legacy:Changed()
			end
		end)
		ns.Bus:On("ROSTER_UPDATED", function() Legacy:Changed() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Community and ns.Community.Enabled()) then return end
			if ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Guild legacy", function() return Legacy:DebugLines() end)
			end
			Legacy:OnSkills()
		end)
	end
end
