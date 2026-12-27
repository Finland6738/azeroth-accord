-- Bingo: the weekly card of goals and the bounties, the set `bingo` (M15.4; SPEC-19 §5, BNG-01..BNG-05; SPEC-10 Q69;
-- ADR 0030). Lua 5.1.
--
-- THE CARD. 3 x 3 goals of Data/BingoGoals.lua a week (Monday 00:00 UTC, "2026W48"), the same for the whole guild:
-- every client works it out from the guild key and the week alone, so no record carries it, unless an officer chose one.
-- It ticks itself from the game's events, only on the character's own client (GuildKey:Data().community.bingo[week]
-- [GUID], five weeks). A square a character cannot do shows its substitute.
-- THE BOUNTIES. A task an officer writes, with a last day; a member claims it, an officer names the winners. The name of
-- the winner in the list is the whole reward: no record has a field for gold, items or prizes, and nothing here moves
-- either (COM-03, ECO-01).
--
-- The records (GUILD, with the summary kind `bg` of its own, SPEC-19 §10.2); n is when the bounty was created:
--   K:<week>        an officer's card: { g = 9 goal ids }, written until the Wednesday of its week
--   P:<week>:<GUID> a result: { m (9 bits, the squares done), l (bingos), full?, at }, only on a bingo or a full card
--   Y:<n>           a bounty: { title, text, until (day), max, created, state = open | closed | cancelled }
--   C:<n>:<GUID>    a claim: { note?, at, state = open | withdrawn }
--   A:<n>:<GUID>    an award: { at }
--   X:<id>          an officer hid that record
--
--   Bingo.Enabled()                       Community.On("bingo")
--   Bingo.Week(t), Bingo.WeekStart(week), Bingo.Parse(id), Bingo.ValidRecord(rec), Bingo.Lines(mask)
--   Bingo:Card(week), Bingo:Cells(week), Bingo:Results(week), Bingo:CanChoose(), Bingo:SetCard(ids)
--   Bingo:Count(kind, n)                  the character did `n` of what `kind` counts
--   Bingo:OnQuest(), OnEncounter(id, success), OnBattleground(), OnLevelUp(level), OnReputation(text),
--     OnCast(unit, spellID), OnBank(), OnLike(result), OnGroup(listingId)            the game's and Accord's events
--   Bingo:Asked(), Bingo:Answer(on)       the question about sharing the player's bingo
--   Bingo:Bounties(), Bingo:Bounty(id), Bingo:Post(spec), Bingo:Close(id), Bingo:Cancel(id), Bingo:Claim(id, note),
--     Bingo:Withdraw(id), Bingo:Award(id, guid), Bingo:Hide(recordId)               the record, or nil and why
--   Bingo.Command()                       /accord bingo
-- Switch: Core/Features.lua "community" and the guild's switch (Data/Community.lua); the results go to the guild only
-- with the player's choice "bingoShare".
-- Bus: BINGO_CHANGED(week), BOUNTY_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local Bingo = {}
ns.Bingo, ns.modules = Bingo, ns.modules or {}
ns.modules.Bingo = Bingo

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, min, max = math.floor, math.min, math.max
local sort, concat = table.sort, table.concat
local format = string.format
local DAY, HOUR = 86400, 3600
local WEEK = 7 * DAY

Bingo.SET = "bingo"
Bingo.MODULE = "bingo"            -- of the notices
Bingo.SIZE = 9
Bingo.FULL = 511                  -- every square
Bingo.LINES = { { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 }, { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 }, { 1, 5, 9 }, { 3, 5, 7 } }
Bingo.CHOOSE_DAYS = 3             -- a card is chosen until the end of the Wednesday (BNG-03)
Bingo.AHEAD = 4 * WEEK            -- and at most this long before its week
Bingo.KEEP_WEEKS = 5              -- cards and results
Bingo.MAX_BOUNTIES = 5            -- open bounties of the guild (BNG-05)
Bingo.MAX_CLAIMS = 3              -- open claims of a character
Bingo.PER_HOUR = 10               -- revisions of one author (BNG-05)
Bingo.TITLE_MAX = 60
Bingo.TEXT_MAX = 300
Bingo.LINES_MAX = 4
Bingo.NOTE_MAX = 80
Bingo.DAYS_MAX = 30               -- a bounty lasts from 1 to 30 days
Bingo.DAYS = 14                   -- by default
Bingo.WINNERS_MAX = 10
Bingo.NUMBER_SLACK = 60           -- two bounties of one second: the second takes the next number
Bingo.KEEP_CLOSED = 30 * DAY      -- a bounty after it was closed
-- claims and awards go by the bounty's number alone, so every client drops them at the same time
Bingo.KEEP_CLAIMS = (30 + 31) * DAY
Bingo.SIZES = { K = 384, P = 192, Y = 768, C = 320, A = 192, X = 192 }
Bingo.NOTICE_DAYS = 7
Bingo.WAIT = 600                  -- an award before its claim is kept aside this long
Bingo.WAIT_MAX = 40
Bingo.COUNT_MAX = 100
Bingo.SAME_KILL = 60              -- seconds in which a second event of one boss is the same kill
Bingo.DELAY = 1

local BASE = { id = true, author = true, rev = true, time = true }
local function fields(...)
	local out = {}
	for k in pairs(BASE) do out[k] = true end
	for _, k in ipairs({ ... }) do out[k] = true end
	return out
end
local FIELDS = {
	K = fields("g"),
	P = fields("m", "l", "full", "at"),
	Y = fields("title", "text", "until", "max", "created", "state"),
	C = fields("note", "at", "state"),
	A = fields("at"),
	X = fields(),
}
local BOUNTY_STATES = { open = true, closed = true, cancelled = true }
local CLAIM_STATES = { open = true, withdrawn = true }
local LOCKED = { "title", "text", "until", "max", "created" }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function deck() return ns.BingoGoals end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function dayOf(t) return ns.Timeline.DayOf(t) end
local function dayNumber(day) return ns.Timeline.DayNumber(day) end

function Bingo.Enabled() return ns.Community ~= nil and ns.Community.On("bingo") end

---------------------------------------------------------------------------------------------------------------------
-- Weeks (ISO: Monday 00:00 UTC)
---------------------------------------------------------------------------------------------------------------------
local function mondayOf(t)
	local day = floor(t / DAY)
	return (day - (day + 3) % 7) * DAY   -- 1970-01-01 was a Thursday
end

-- "2026W48": the ISO week of a server time.
function Bingo.Week(t)
	local monday = mondayOf(t or now())
	local thursday = monday + 3 * DAY
	local year = floor(dayOf(thursday) / 10000)
	local first = dayNumber(year * 10000 + 101)
	if not first then return nil end
	return format("%dW%02d", year, floor((floor(thursday / DAY) - first) / 7) + 1)
end

-- The Monday 00:00 UTC of a week id, or nil.
function Bingo.WeekStart(week)
	if type(week) ~= "string" then return nil end
	local y, w = week:match("^(%d%d%d%d)W(%d%d)$")
	y, w = tonumber(y), tonumber(w)
	if not y or w < 1 or w > 53 then return nil end
	local jan4 = dayNumber(y * 10000 + 104)
	if not jan4 then return nil end
	local start = mondayOf(jan4 * DAY) + (w - 1) * WEEK
	return Bingo.Week(start) == week and start or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Ids and shapes
---------------------------------------------------------------------------------------------------------------------
local function isGUID(s) return type(s) == "string" and #s <= 40 and s:find("^Player%-%d+%-%x+$") ~= nil end
local function number(s) return s ~= nil and #s <= 10 and s:find("^[1-9]%d*$") ~= nil and tonumber(s) or nil end

local function parseOwn(id)
	local week = id:match("^K:([^:]+)$")
	if week then
		if Bingo.WeekStart(week) then return "K", week end
		return nil
	end
	local w, guid = id:match("^P:([^:]+):([^:]+)$")
	if w then
		if Bingo.WeekStart(w) and isGUID(guid) then return "P", w, guid end
		return nil
	end
	local y = number(id:match("^Y:(%d+)$"))
	if y then return "Y", y end
	local kind, n, g = id:match("^([CA]):(%d+):([^:]+)$")
	if kind and number(n) and isGUID(g) then return kind, number(n), g end
	return nil
end

-- "K", the week; "P", the week and the GUID; "Y", its number; "C" / "A", the number and the GUID; "X", the id it hides.
function Bingo.Parse(id)
	if type(id) ~= "string" then return nil end
	local hidden = id:match("^X:(.+)$")
	if hidden then
		if not parseOwn(hidden) then return nil end
		return "X", hidden
	end
	return parseOwn(id)
end

function Bingo.Lines(mask)
	local n = 0
	if type(mask) ~= "number" then return 0 end
	for _, line in ipairs(Bingo.LINES) do
		local all = true
		for _, cell in ipairs(line) do
			if floor(mask / 2 ^ (cell - 1)) % 2 ~= 1 then all = false break end
		end
		if all then n = n + 1 end
	end
	return n
end

local function line(v, limit) return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]") end

local function breaks(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

local function validGoals(g)
	if type(g) ~= "table" then return false end
	local n, seen = 0, {}
	for k in pairs(g) do
		if type(k) ~= "number" then return false end
		n = n + 1
	end
	if n ~= Bingo.SIZE then return false end
	for i = 1, n do
		local id = g[i]
		-- an id this client does not know (a newer deck) is kept: the card falls back to the computed one
		if type(id) ~= "string" or #id > 8 or not id:find("^%l[%l%d]*$") or seen[id] then return false end
		seen[id] = true
	end
	return true
end

function Bingo.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind, key, guid = Bingo.Parse(rec.id)
	if not kind then return false end
	for k in pairs(rec) do if not FIELDS[kind][k] then return false end end
	local t = rec.time
	if type(t) ~= "number" then return false end
	if kind == "K" then
		local start = Bingo.WeekStart(key)
		if not (validGoals(rec.g) and t < start + Bingo.CHOOSE_DAYS * DAY and t >= start - Bingo.AHEAD) then return false end
	elseif kind == "P" then
		-- BNG-02, read from the record alone: written in its week or the one after, so a late copy is the same everywhere
		local start = Bingo.WeekStart(key)
		if not (guid == rec.author and t >= start and t < start + 2 * WEEK) then return false end
		if not (int(rec.m, 1, Bingo.FULL) and int(rec.l, 0, #Bingo.LINES) and Bingo.Lines(rec.m) >= 1
			and int(rec.at, 1, 4294967295)) then
			return false
		end
		if rec.full ~= nil and not (rec.m == Bingo.FULL and int(rec.full, 1, 4294967295)) then return false end
	elseif kind == "Y" then
		if not (line(rec.title, Bingo.TITLE_MAX) and int(rec.max, 1, Bingo.WINNERS_MAX) and BOUNTY_STATES[rec.state]
			and rec.created == key and t >= key - Bingo.NUMBER_SLACK) then
			return false
		end
		local text = rec.text
		if not (type(text) == "string" and #text <= Bingo.TEXT_MAX and text == ns.News.CleanBody(text)
			and breaks(text) <= Bingo.LINES_MAX) then
			return false
		end
		local last = dayNumber(rec["until"])
		local days = last and last - floor(key / DAY)
		if not (days and days >= 1 and days <= Bingo.DAYS_MAX) then return false end
	elseif kind == "C" then
		if not (guid == rec.author and CLAIM_STATES[rec.state] and int(rec.at, 1, 4294967295)
			and (rec.note == nil or line(rec.note, Bingo.NOTE_MAX))) then
			return false
		end
	elseif kind == "A" then
		if not int(rec.at, 1, 4294967295) then return false end
	end
	return ns.Config.EstimateSize(rec) <= Bingo.SIZES[kind]
end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (BNG-01..BNG-05)
---------------------------------------------------------------------------------------------------------------------
ns.Store.Define("bingo", {   -- the weekly card and the bounties (M15.4, SPEC-19 §5): "K:" a chosen card, "P:" a
	feature = "community",                     -- result, "Y:" a bounty, "C:" a claim, "A:" an award, "X:" a hidden record
	active = function() return ns.Community ~= nil and ns.Community.On("bingo") end,   -- the guild's switch
	maxBytes = 768,                            -- a bounty; the others are held smaller by Bingo.ValidRecord
	authority = function(rec) return Bingo.Authority(rec) end,   -- NET-12
	authorAny = true,                          -- an officer's record stays valid after its author was demoted
	owner = function(rec, s) return Bingo.Owner(rec, s) end,
	transition = function(held, rec) return Bingo.Transition(held, rec) end,   -- "locked" (BNG-04)
	wait = function(rec, ctx) Bingo.Wait(rec, ctx) end,   -- an award before its claim
	quietWait = true,
	rate = function(rec) return Bingo.Within(rec) end,   -- BNG-05
	expires = function(rec, t) return Bingo.Expired(rec, t) end,
})

-- The owner rule: the shape, and for an award its claim (BNG-03): not here yet, it waits; withdrawn before the award,
-- it is refused.
function Bingo.Owner(rec, s)
	if not Bingo.ValidRecord(rec) then return false end
	local kind, n, guid = Bingo.Parse(rec.id)
	if kind == "A" then
		local claim = s:Get(Bingo.SET, format("C:%d:%s", n, guid))
		if not claim then return false, "wait" end
		if claim.state == "withdrawn" and claim.time <= rec.time then return false, "claim" end
	end
	return true
end

-- true for the records only officers write (NET-12).
function Bingo.Authority(rec)
	local kind = Bingo.Parse(type(rec) == "table" and rec.id or nil)
	return kind == "K" or kind == "Y" or kind == "A" or kind == "X"
end

-- BNG-04: a bounty goes from open to closed or cancelled and never back; a claim from open to withdrawn.
function Bingo.Transition(held, rec)
	local kind = Bingo.Parse(rec.id)
	if type(held) ~= "table" then return true end
	if kind == "Y" then
		for _, f in ipairs(LOCKED) do
			if held[f] ~= rec[f] then return false, "locked" end
		end
		if held.state ~= "open" and rec.state ~= held.state then return false, "locked" end
	elseif kind == "C" then
		if held.at ~= rec.at or held.note ~= rec.note or (held.state == "withdrawn" and rec.state ~= "withdrawn") then
			return false, "locked"
		end
	end
	return true
end

-- BNG-05: at most PER_HOUR revisions of an author in an hour, by the records' own times.
function Bingo.Within(rec)
	if type(rec) ~= "table" then return true end
	local t, n = rec.time or 0, 0
	for id, other in pairs(store():Records(Bingo.SET)) do
		if id ~= rec.id and type(other) == "table" and other.author == rec.author then
			local o = other.time or 0
			if o <= t and o > t - HOUR then n = n + 1 end
		end
	end
	return n < Bingo.PER_HOUR
end

local function endOfDay(day) return (dayNumber(day) + 1) * DAY end

local function expiry(id, rec)
	local kind, key, guid = Bingo.Parse(id)
	if kind == "X" then
		local target, k = Bingo.Parse(key)
		if target == "K" or target == "P" then return Bingo.WeekStart(k) + Bingo.KEEP_WEEKS * WEEK end
		return k and k + Bingo.KEEP_CLAIMS or nil
	end
	if kind == "K" or kind == "P" then return Bingo.WeekStart(key) + Bingo.KEEP_WEEKS * WEEK end
	if kind == "C" or kind == "A" then return key + Bingo.KEEP_CLAIMS end
	if kind == "Y" and rec then
		if rec.state ~= "open" then return (rec.time or 0) + Bingo.KEEP_CLOSED end
		return dayNumber(rec["until"]) and endOfDay(rec["until"]) + Bingo.KEEP_CLOSED or nil
	end
	return nil
end

function Bingo.Expired(rec, t)
	local at = type(rec) == "table" and expiry(rec.id, rec) or nil
	return at ~= nil and t >= at
end

-- Awards that wait for their claim.
Bingo.waiting = {}

function Bingo.Wait(rec, ctx)
	local list = Bingo.waiting
	for i = #list, 1, -1 do
		if list[i].rec.id == rec.id then table.remove(list, i) end
	end
	list[#list + 1] = { rec = store().Copy(rec), sender = ctx and ctx.sender, dist = ctx and ctx.dist, at = compat().Now() }
	while #list > Bingo.WAIT_MAX do table.remove(list, 1) end
end

-- A claim arrived: the award that waited for it is tried again. Returns how many were taken.
function Bingo.Retry(claimId)
	local list, mine = Bingo.waiting, {}
	for i = #list, 1, -1 do
		if "C" .. list[i].rec.id:sub(2) == claimId then mine[#mine + 1] = table.remove(list, i) end
	end
	local taken = 0
	for _, w in ipairs(mine) do
		if compat().Now() - w.at <= Bingo.WAIT
			and store():Accept(Bingo.SET, w.rec, { sender = w.sender, dist = w.dist }) == true then
			taken = taken + 1
		end
	end
	return taken
end

---------------------------------------------------------------------------------------------------------------------
-- Reading what is held
---------------------------------------------------------------------------------------------------------------------
local function held(id)
	local rec = store():Get(Bingo.SET, id)
	return rec ~= nil and Bingo.ValidRecord(rec) and rec or nil
end

local function hiding(id) return held("X:" .. id) ~= nil end
local function shown(id)
	if hiding(id) then return nil end
	return held(id)
end

---------------------------------------------------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------------------------------------------------
-- The card every client works out alone: a shuffle seeded by the guild key and the week, one goal per kind of event.
function Bingo.Computed(guild, week)
	local m = 2147483647
	local x = ns.Hash.Fast(tostring(guild) .. ":" .. tostring(week)) % (m - 1) + 1
	local function draw()
		x = (x * 48271) % m
		return x / m
	end
	for _ = 1, 6 do draw() end   -- neighbouring weeks start from neighbouring seeds
	local pool = deck().Pickable()
	for i = #pool, 2, -1 do
		local j = floor(draw() * i) + 1
		pool[i], pool[j] = pool[j], pool[i]
	end
	local out, kinds = {}, {}
	for _, goal in ipairs(pool) do
		if #out < Bingo.SIZE and not kinds[goal.kind] then
			kinds[goal.kind] = true
			out[#out + 1] = goal.id
		end
	end
	return out
end

-- The nine goal ids of a week, and true when an officer chose them.
function Bingo:Card(week)
	week = week or Bingo.Week(now())
	local rec = Bingo.Enabled() and shown("K:" .. week) or nil
	if rec then
		local out = {}
		for i, id in ipairs(rec.g) do
			if not deck().ByID(id) then out = nil break end
			out[i] = id
		end
		if out then return out, true end
	end
	return Bingo.Computed(ns.GuildKey and ns.GuildKey:Current() or "", week), false
end

-- The progress of this character in a week: { c = { [kind] = count }, groups = { [listing] = true } }.
local function progress(week, create)
	local b = ns.Community and ns.Community.Book() or nil
	local guid = me()
	if not (b and guid and week) then return nil end
	if type(b.bingo) ~= "table" then
		if not create then return nil end
		b.bingo = {}
	end
	local w = b.bingo[week]
	if type(w) ~= "table" then
		if not create then return nil end
		-- only the last weeks are kept
		local oldest = Bingo.Week(Bingo.WeekStart(week) - (Bingo.KEEP_WEEKS - 1) * WEEK)
		for key in pairs(b.bingo) do
			if type(key) ~= "string" or key < oldest then b.bingo[key] = nil end
		end
		w = {}
		b.bingo[week] = w
	end
	local p = w[guid]
	if type(p) ~= "table" then
		if not create then return nil end
		p = {}
		w[guid] = p
	end
	if type(p.c) ~= "table" then p.c = {} end
	return p
end

local recipeCache   -- the spell ids of the own recipes

local function ownRecipes()
	if recipeCache then return recipeCache end
	local out, guid, R = {}, me(), ns.Recipes
	if R and guid then
		for _, p in ipairs(R:ProfessionsOf(guid)) do
			local list = R:Shared(guid, p.skillLine)
			for _, id in ipairs(list and list.ids or {}) do out[id] = true end
		end
	end
	recipeCache = out
	return out
end

local function hasProfession()
	return next(ownRecipes()) ~= nil or #compat().TradeSkill.OwnProfessions() > 0
end

local function able(goal, have)
	if have >= goal.n then return true end   -- done stays done
	local level, top = compat().Player.Level() or 0, compat().Player.MaxLevel()
	if goal.min and level < goal.min then return false end
	if goal.top and level < top then return false end
	if goal.levels and level + goal.n - have > top then return false end
	if goal.prof and not hasProfession() then return false end
	return true
end

-- The nine squares of this character: { id (the goal shown), base (the card's), kind, n, have, done }.
function Bingo:Cells(week)
	week = week or Bingo.Week(now())
	local p = progress(week, false)
	local out = {}
	for i, id in ipairs(self:Card(week)) do
		local goal = deck().ByID(id)
		local have = p and p.c[goal.kind] or 0
		if goal.alt and not able(goal, have) then
			goal = deck().ByID(goal.alt)
			have = p and p.c[goal.kind] or 0
		end
		out[i] = { id = goal.id, base = id, kind = goal.kind, n = goal.n, have = min(have, goal.n), done = have >= goal.n }
	end
	return out
end

function Bingo:Mask(week)
	local mask = 0
	for i, cell in ipairs(self:Cells(week)) do
		if cell.done then mask = mask + 2 ^ (i - 1) end
	end
	return mask
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local epoch = 0
local session, stats

local function newSession()
	epoch = epoch + 1
	session = { kills = {}, battle = false }
	stats = { ticks = 0, published = 0, held = 0 }
	recipeCache = nil
	Bingo.waiting = {}
end
newSession()

local function ready() return Bingo.Enabled() and me() ~= nil and not demo() end

-- Writes a record of this client, when the others would take it (BNG-05).
local function put(id, rec)
	if not Bingo.Within({ id = id, author = me(), time = now() }) then return nil, "rate" end
	return store():Put(Bingo.SET, id, rec)
end

-- Publishes the result of the week when there is a new bingo or the card became full, and only while the player shares
-- (§5.2). Returns true when it wrote.
function Bingo:Publish(week)
	week = week or Bingo.Week(now())
	if not (ready() and ns.Community.Me("bingoShare")) then return false end
	local mask = self:Mask(week)
	local lines = Bingo.Lines(mask)
	if lines < 1 then return false end
	local id = format("P:%s:%s", week, me())
	if hiding(id) then return false end
	local old = held(id)
	local full = mask == Bingo.FULL
	if old and old.l >= lines and (old.full ~= nil or not full) then return false end
	local t = floor(now())
	local rec = put(id, { m = mask, l = lines, full = old and old.full or (full and t or nil), at = t })
	if not rec then
		stats.held = stats.held + 1
		return false
	end
	stats.published = stats.published + 1
	return true
end

-- This character did `n` (default 1) of what `kind` counts.
function Bingo:Count(kind, n)
	if not ready() then return false end
	local week = Bingo.Week(now())
	local p = progress(week, true)
	if not p then return false end
	local old = p.c[kind] or 0
	local new = min(Bingo.COUNT_MAX, old + (n or 1))
	if new == old then return false end
	p.c[kind] = new
	stats.ticks = stats.ticks + 1
	self:Publish(week)
	emit("BINGO_CHANGED", week)
	return true
end

function Bingo:OnQuest() return self:Count("quest") end

-- ENCOUNTER_END with a kill [verify on Forever]: a dungeon boss (a group of five, also with two guildmates) or a raid
-- boss (in a raid, or in a raid group outside instances).
function Bingo:OnEncounter(encounterID, success)
	local C = compat()
	encounterID, success = C.Readable(encounterID), C.Readable(success)
	if not (ready() and int(encounterID, 1, 999999999) and (success == 1 or success == true)) then return false end
	local t = C.Now()
	if session.kills[encounterID] and t - session.kills[encounterID] < Bingo.SAME_KILL then return false end
	session.kills[encounterID] = t
	local inside, kind = C.InInstance()
	if (inside and kind == "raid") or (not inside and C.Group.InRaid()) then return self:Count("rboss") end
	if not (inside and kind == "party") then return false end
	self:Count("dboss")
	local guild = 0
	for _, m in ipairs(C.Group.Members()) do
		local known = m.inGuild
		if known == nil and ns.Roster and m.guid then known = ns.Roster:Member(m.guid) ~= nil end
		if known then guild = guild + 1 end
	end
	if guild >= 2 then self:Count("gboss") end
	return true
end

-- PVP_MATCH_COMPLETE, or a battlefield status with a winner inside a battleground [verify on Forever]: once per visit.
function Bingo:OnBattleground()
	if not ready() or session.battle then return false end
	local inside, kind = compat().InInstance()
	if not (inside and kind == "pvp") then return false end
	session.battle = true
	return self:Count("bg")
end

function Bingo:OnBattlefieldStatus()
	if compat().BattlefieldWinner() == nil then return false end
	return self:OnBattleground()
end

function Bingo:OnEnteringWorld()
	local inside, kind = compat().InInstance()
	if not (inside and kind == "pvp") then session.battle = false end
end

function Bingo:OnLevelUp()
	return self:Count("level")
end

-- A line of the reputation chat that says it went UP [verify on Forever].
function Bingo:OnReputation(text)
	if not compat().ReputationGain(text) then return false end
	return self:Count("rep")
end

-- UNIT_SPELLCAST_SUCCEEDED of the player with one of its own recipes [verify on Forever].
function Bingo:OnCast(unit, spellID)
	unit, spellID = compat().Readable(unit), compat().Readable(spellID)
	if unit ~= "player" or type(spellID) ~= "number" or not ready() then return false end
	if not ownRecipes()[spellID] then return false end
	return self:Count("craft")
end

-- The deposits of this character in the guild bank logs of this week (M5): counted from the logs, never added twice.
function Bingo:OnBank()
	if not (ready() and ns.BankLog) then return false end
	local week = Bingo.Week(now())
	local start, guid, n = Bingo.WeekStart(week), me(), 0
	for _, e in ipairs(ns.BankLog:Entries()) do
		if e.kind == "deposit" and e.t >= start then
			local m = ns.Roster and ns.Roster:ByName(e.name)
			if m and m.guid == guid then n = n + 1 end
		end
	end
	local p = progress(week, n > 0)
	local have = p and p.c.bank or 0
	if n <= have then return false end
	return self:Count("bank", n - have)
end

-- A like of this account that the notary accepted (M4).
function Bingo:OnLike(result)
	if result ~= "ok" then return false end
	return self:Count("like")
end

-- A guild group this character applied to and was accepted in (M9), once per group.
function Bingo:OnGroup(listing)
	if not (ready() and ns.Groups and listing) then return false end
	local m = ns.Groups:Mine(listing)
	if not (m and m.state == "accepted") then return false end
	local p = progress(Bingo.Week(now()), true)
	if not p then return false end
	if type(p.groups) ~= "table" then p.groups = {} end
	if p.groups[listing] then return false end
	p.groups[listing] = true
	return self:Count("group")
end

---------------------------------------------------------------------------------------------------------------------
-- Sharing and the results
---------------------------------------------------------------------------------------------------------------------
function Bingo:Asked()
	local b = ns.Community and ns.Community.Book() or nil
	if not b then return true end
	return b.bingoAsked == true or b.me.bingoShare ~= nil
end

function Bingo:Answer(on)
	local b = ns.Community and ns.Community.Book() or nil
	if not b then return false, "off" end
	b.bingoAsked = true
	local ok, why = ns.Community:SetMe("bingoShare", on == true)
	emit("BINGO_CHANGED", Bingo.Week(now()))
	return ok, why
end

-- Who made a bingo in a week: { id, guid, name, classFile, lines, full, canHide }, the full cards and the most bingos
-- first. The lines are counted from the squares (BNG-02).
function Bingo:Results(week)
	local out = {}
	if not Bingo.Enabled() then return out end
	week = week or Bingo.Week(now())
	for id in pairs(store():Records(Bingo.SET)) do
		local kind, w, guid = Bingo.Parse(id)
		local rec = kind == "P" and w == week and shown(id) or nil
		if rec then
			local m = ns.Roster and ns.Roster:ByGUID(guid)
			out[#out + 1] = { id = id, guid = guid, name = m and (m.short or m.name) or nil, classFile = m and m.classFile,
				lines = Bingo.Lines(rec.m), full = rec.full ~= nil, at = rec.at, canHide = officer() }
		end
	end
	sort(out, function(a, b)
		if a.full ~= b.full then return a.full end
		if a.lines ~= b.lines then return a.lines > b.lines end
		if a.at ~= b.at then return a.at < b.at end
		return a.guid < b.guid
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Officers
---------------------------------------------------------------------------------------------------------------------
local function mayWrite(officersOnly)
	if not Bingo.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if officersOnly and not officer() then return false, "authority" end
	return true
end

-- true while an officer may still choose the card of this week (the demo offers it too; SetCard writes nothing there).
function Bingo:CanChoose()
	local t = now()
	return Bingo.Enabled() and inGuild() and officer() and t < Bingo.WeekStart(Bingo.Week(t)) + Bingo.CHOOSE_DAYS * DAY
		or false
end

function Bingo:SetCard(ids)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	if not self:CanChoose() then return nil, "late" end
	if not validGoals(ids) then return nil, "card" end
	local g = {}
	for i, id in ipairs(ids) do
		local goal = deck().ByID(id)
		if not goal or goal.sub then return nil, "card" end
		g[i] = id
	end
	local id = "K:" .. Bingo.Week(now())
	if hiding(id) then return nil, "missing" end
	return put(id, { g = g })
end

---------------------------------------------------------------------------------------------------------------------
-- Bounties (§5.3)
---------------------------------------------------------------------------------------------------------------------
-- "open" | "closed" | "cancelled": after its last day a bounty is closed by itself (BNG-04).
function Bingo.Status(rec, t)
	if rec.state ~= "open" then return rec.state end
	if dayOf(t or now()) > rec["until"] then return "closed" end
	return "open"
end

local function member(guid)
	local m = ns.Roster and ns.Roster:ByGUID(guid)
	return m and (m.short or m.name) or nil, m and m.classFile
end

local function bountyRows()
	local rows, t, guid = {}, now(), me()
	local records = store():Records(Bingo.SET)
	for id in pairs(records) do
		local kind, n = Bingo.Parse(id)
		local rec = kind == "Y" and shown(id) or nil
		if rec then
			rows[n] = { id = id, n = n, title = rec.title, ["text"] = rec.text, ["until"] = rec["until"], max = rec.max,
				created = rec.created, author = rec.author, state = Bingo.Status(rec, t), claims = {}, winners = {} }
		end
	end
	for id in pairs(records) do
		local kind, n, who = Bingo.Parse(id)
		local row = (kind == "C" or kind == "A") and rows[n] or nil
		local rec = row and shown(id) or nil
		if rec then
			local name, classFile = member(who)
			local entry = { id = id, guid = who, name = name, classFile = classFile, at = rec.at, note = rec.note }
			if kind == "A" then
				row.winners[#row.winners + 1] = entry
			elseif rec.state == "open" then
				row.claims[#row.claims + 1] = entry
				if who == guid then row.mine = "open" end
			elseif who == guid then
				row.mine = "withdrawn"
			end
		end
	end
	local byTime = function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.guid < b.guid
	end
	local out, isOfficer = {}, officer()
	for _, row in pairs(rows) do
		sort(row.claims, byTime)
		sort(row.winners, byTime)
		local won = {}
		for _, w in ipairs(row.winners) do won[w.guid] = true end
		for _, c in ipairs(row.claims) do
			c.won = won[c.guid] == true
			c.canAward = isOfficer and not c.won and row.state ~= "cancelled" and #row.winners < row.max
		end
		row.won = won[guid or ""] == true
		row.canClaim = row.state == "open" and row.mine == nil
		row.canWithdraw = row.state == "open" and row.mine == "open" and not row.won
		row.canEnd = isOfficer and row.state == "open"
		row.tooMany = isOfficer and #row.winners > row.max
		out[#out + 1] = row
	end
	sort(out, function(a, b)
		local ao, bo = a.state == "open", b.state == "open"
		if ao ~= bo then return ao end
		if a["until"] ~= b["until"] then return a["until"] < b["until"] end
		return a.n < b.n
	end)
	return out
end

function Bingo:Bounties()
	if not Bingo.Enabled() then return {} end
	return bountyRows()
end

function Bingo:Bounty(id)
	for _, row in ipairs(self:Bounties()) do
		if row.id == id then return row end
	end
	return nil
end

function Bingo:OpenCount()
	local n = 0
	for _, row in ipairs(self:Bounties()) do
		if row.state == "open" then n = n + 1 end
	end
	return n
end

-- spec = { title, text?, days? (from today to the last day), max? (winners) }
function Bingo:Post(spec)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	spec = type(spec) == "table" and spec or {}
	local title = ns.News.CleanLine(spec.title)
	if title == "" or #title > Bingo.TITLE_MAX then return nil, "title" end
	local text = ns.News.CleanBody(spec["text"] or "")
	if #text > Bingo.TEXT_MAX or breaks(text) > Bingo.LINES_MAX then return nil, "text" end
	local days = spec.days or Bingo.DAYS
	if not int(days, 1, Bingo.DAYS_MAX) then return nil, "days" end
	local winners = spec.max or 1
	if not int(winners, 1, Bingo.WINNERS_MAX) then return nil, "max" end
	if self:OpenCount() >= Bingo.MAX_BOUNTIES then return nil, "limit" end
	local n = floor(now())
	while store():Get(Bingo.SET, "Y:" .. n) do n = n + 1 end
	return put("Y:" .. n, { title = title, ["text"] = text, ["until"] = dayOf(n + days * DAY), max = winners, created = n,
		state = "open" })
end

local function finish(self, id, state)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local row = self:Bounty(id)
	if not row then return nil, "missing" end
	if row.state ~= "open" then return nil, "state" end
	local rec = held(id)
	return put(id, { title = rec.title, ["text"] = rec["text"], ["until"] = rec["until"], max = rec.max,
		created = rec.created, state = state })
end

function Bingo:Close(id) return finish(self, id, "closed") end
function Bingo:Cancel(id) return finish(self, id, "cancelled") end

function Bingo:Claim(id, note)
	local ok, why = mayWrite(false)
	if not ok then return nil, why end
	local row = self:Bounty(id)
	if not row then return nil, "missing" end
	local cid = format("C:%d:%s", row.n, me())
	if not row.canClaim or store():Get(Bingo.SET, cid) then return nil, "state" end
	note = ns.News.CleanLine(note or "")
	if #note > Bingo.NOTE_MAX then return nil, "note" end
	local mine = 0
	for _, other in ipairs(self:Bounties()) do
		if other.state == "open" and other.mine == "open" then mine = mine + 1 end
	end
	if mine >= Bingo.MAX_CLAIMS then return nil, "claims" end
	return put(cid, { note = note ~= "" and note or nil, at = floor(now()), state = "open" })
end

function Bingo:Withdraw(id)
	local ok, why = mayWrite(false)
	if not ok then return nil, why end
	local row = self:Bounty(id)
	if not row then return nil, "missing" end
	if not row.canWithdraw then return nil, "state" end
	local cid = format("C:%d:%s", row.n, me())
	local rec = held(cid)
	return put(cid, { note = rec.note, at = rec.at, state = "withdrawn" })
end

-- An officer names a winner among those who claimed it, at most `max`. Nothing is given: the name is the reward.
function Bingo:Award(id, guid)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local row = self:Bounty(id)
	if not row then return nil, "missing" end
	if row.state == "cancelled" then return nil, "state" end
	for _, c in ipairs(row.claims) do
		if c.guid == guid then
			if c.won then return nil, "state" end
			if #row.winners >= row.max then return nil, "winners" end
			return put(format("A:%d:%s", row.n, guid), { at = floor(now()) })
		end
	end
	return nil, "missing"
end

function Bingo:Hide(recordId)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local kind = Bingo.Parse(recordId)
	if not kind or kind == "X" or not held(recordId) or hiding(recordId) then return nil, "missing" end
	return put("X:" .. recordId, {})
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (§5.5)
---------------------------------------------------------------------------------------------------------------------
function Bingo:Notices()
	local N = ns.Notify
	if not (Bingo.Enabled() and N and N.Enabled()) or demo() then return 0 end
	local told = N:Seen(Bingo.MODULE)
	if not told then return 0 end
	local t, guid, posted = now(), me(), 0
	local week = Bingo.Week(t)
	local function post(kind, key, textKey, args)
		if told[key] then return end
		told[key] = true
		posted = posted + 1
		N:Post(Bingo.MODULE, kind, { key = key, text = textKey, args = args, view = "bingo" })
	end
	-- one notice for a person and a week
	for _, r in ipairs(self:Results(week)) do
		if r.guid ~= guid and r.name then
			post("done", week .. ":" .. r.guid, r.full and "BINGO_NOTE_FULL" or "BINGO_NOTE_DONE", { r.name })
		end
	end
	for _, row in ipairs(self:Bounties()) do
		if row.state == "open" and row.author ~= guid and row.created > t - Bingo.NOTICE_DAYS * DAY then
			post("bounty", row.id, "BINGO_NOTE_BOUNTY", { row.title })
		end
		for _, w in ipairs(row.winners) do
			if w.guid == guid and w.at > t - Bingo.NOTICE_DAYS * DAY then
				post("award", w.id, "BINGO_NOTE_AWARD", { row.title })
			end
		end
	end
	return posted
end

---------------------------------------------------------------------------------------------------------------------
-- The command, debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- /accord bingo: the page, or the settings while the feature is not available (no guild, or off for the guild).
function Bingo.Command()
	if not ns.addon then return end
	if Bingo.Enabled() then ns.addon:OpenView("bingo") return end
	ns.addon:Print(ns.L["BINGO_ERR_OFF"])
	ns.addon:OpenView("settings:community")
end

-- Counts only: never a name or a text (SPEC-09 §6).
function Bingo:DebugLines()
	local counts = { K = 0, P = 0, Y = 0, C = 0, A = 0, X = 0 }
	for id in pairs(store():Records(Bingo.SET)) do
		local kind = Bingo.Parse(id)
		if kind then counts[kind] = counts[kind] + 1 end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[Bingo.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Bingo: %s; cards %d, results %d, bounties %d, claims %d, awards %d, hidden %d; ticks %d, published %d, held back %d, waiting %d; refused: %s"):format(
		Bingo.Enabled() and "on" or "off", counts.K, counts.P, counts.Y, counts.C, counts.A, counts.X, stats.ticks,
		stats.published, stats.held, #Bingo.waiting, #reasons > 0 and concat(reasons, ", ") or "none") }
end

Bingo.stats = function() return stats end

local pending = {}

local function later(key, run)
	if pending[key] or not Bingo.Enabled() then return end
	pending[key] = true
	local mine = epoch
	local function go()
		if mine ~= epoch then return end
		pending[key] = nil
		run()
	end
	if not compat().After(Bingo.DELAY, go) then go() end
end

-- The records changed: after a pause the notices of the new ones go out.
function Bingo:Changed() later("notices", function() Bingo:Notices() end) end

function Bingo:Reset()
	newSession()
	pending = {}
end

if ns.Notify then
	ns.Notify:Register(Bingo.MODULE, { label = "NOTICE_MODULE_BINGO", order = 59, feature = "community",
		open = function() Bingo.Command() end,
		kinds = {
			{ id = "done", level = "normal", off = "SET_NOTICE_BINGO_DONE", group = "BINGO_NOTICE_DONE_MANY" },
			{ id = "bounty", level = "normal", off = "SET_NOTICE_BINGO_BOUNTY", group = "BINGO_NOTICE_BOUNTY_MANY" },
			{ id = "award", level = "normal", off = "SET_NOTICE_BINGO_AWARD", group = "BINGO_NOTICE_AWARD_MANY" },
		} })
end

if ns.addon then
	ns.addon.Bingo = Bingo
	ns.EmbedEvents(Bingo)
	local function on(event, run) pcall(Bingo.RegisterEvent, Bingo, event, run) end
	on("QUEST_TURNED_IN", function() Bingo:OnQuest() end)
	on("ENCOUNTER_END", function(_, id, _, _, _, success) Bingo:OnEncounter(id, success) end)
	on("PVP_MATCH_COMPLETE", function() Bingo:OnBattleground() end)
	on("UPDATE_BATTLEFIELD_STATUS", function() Bingo:OnBattlefieldStatus() end)
	on("PLAYER_ENTERING_WORLD", function() Bingo:OnEnteringWorld() end)
	on("PLAYER_LEVEL_UP", function() Bingo:OnLevelUp() end)
	on("CHAT_MSG_COMBAT_FACTION_CHANGE", function(_, text) Bingo:OnReputation(text) end)
	on("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID) Bingo:OnCast(unit, spellID) end)
	if ns.Bus then
		ns.Bus:On("LIKE_RESULT", function(_, result) Bingo:OnLike(result) end)
		ns.Bus:On("APPLICANTS_CHANGED", function(id) Bingo:OnGroup(id) end)
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == "recipes" then recipeCache = nil end
			if set == "bank" and Bingo.Enabled() and tostring(id):find(":log:", 1, true) then
				later("bank", function() Bingo:OnBank() end)
			end
			if set ~= Bingo.SET or not Bingo.Enabled() then return end
			local kind, key = Bingo.Parse(id)
			if kind == "C" then Bingo.Retry(id) end
			if kind == "X" then kind, key = Bingo.Parse(key) end
			if kind == "K" or kind == "P" then
				-- a card chosen by an officer can complete a line of squares already done
				if kind == "K" then later("publish", function() Bingo:Publish() end) end
				emit("BINGO_CHANGED", key)
			else
				emit("BOUNTY_CHANGED", id)
			end
			Bingo:Changed()
		end)
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if not Bingo.Enabled() then
				Bingo:Reset()
				if ns.Notify then ns.Notify:Drop(Bingo.MODULE) end
			else
				Bingo:Publish()
			end
			emit("BINGO_CHANGED")
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Bingo:Reset()
			if key then Bingo:Changed() end
		end)
		ns.Bus:On("ROSTER_UPDATED", function() Bingo:Changed() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Community and ns.Community.Enabled() and ns.addon.AddDebugSection) then return end
			ns.addon:AddDebugSection("Bingo", function() return Bingo:DebugLines() end)
		end)
	end
end
