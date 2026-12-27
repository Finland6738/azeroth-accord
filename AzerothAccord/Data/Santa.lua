-- Santa: the guild's Secret Santa, the set `santa` and the message SANTA (M15.5; SPEC-19 §7, SANTA-01..SANTA-07;
-- SPEC-10 Q71; ADR 0030). Lua 5.1.
--
-- Every giver must learn WHOM it gives a present to, and nobody else may learn it: not the recipient, not the other
-- members, and nobody may draw again to see another name. An officer's client (the organizer) draws once and publishes
-- each pair sealed with the giver's own key.
--
-- The records (GUILD, with the summary kind `ss` of its own, SPEC-19 §10.2); n is when the event was created:
--   S:<organizer GUID>:<n>  the event: { title, note, join (last day to join), gift (day of the presents), created,
--                           state = open | cancelled, cs = the organizer's commitment (32 hex) }
--   J:<n>:<GUID>            a member joins: { wish, at, state = in | out }
--   D:<n>                   the draw: { k = the number of pairs, at }; written once, never replaced
--   P:<n>:<g>               a pair: { c = the recipient's GUID sealed with the giver's key (48 hex) }; written once
--
-- The keys. Join makes a key x of 32 random bytes on the member's computer (GuildKey:Data().community.santa.keys) and
-- sends it to the organizer alone, by WHISPER (SANTA k = "key"); the organizer answers k = "ok". The key never travels
-- on GUILD or in a record (SANTA-03).
--
-- The draw is pinned by a commitment (SANTA-02, SANTA-07). New event makes a secret s of 32 random bytes that only the
-- organizer's computer holds; the event carries cs = SHA-256(s), cut to 32 hex, so s is fixed before anybody joins.
-- After the last day to join the participants are fixed too (keys arrive only until then), and the draw is a pure
-- function of s and of the participants' keys: seed = HMAC(s, "santa:<event>:draw|" .. the GUIDs and keys, sorted),
-- a Fisher-Yates shuffle from HMAC(seed, ...) and each one gives to the next in the circle (one cycle: nobody draws
-- itself). Pressing Draw twice gives the same pairs; D: and every P: are written once and refused as "locked" when
-- another one comes, from the organizer too; and once written, s and the keys received are deleted. That does not hide
-- the pairs from the organizer: until the draw s and the keys are readable in their SavedVariables, enough to work the
-- pairs out (SPEC-19 §7.6; no public-key cryptography here). A pair is g = the first 16 hex of HMAC(x, "santa:<event>:g") and
-- c = the recipient's GUID, padded with zero bytes to 24, XOR the first 24 bytes of HMAC(x, "santa:<event>:c"): only the
-- holder of x finds its g and opens its c. Accord moves no gift and no gold (COM-03).
--
--   Santa.Enabled(), Santa.Parse(id), Santa.ValidRecord(rec)
--   Santa.Seal(xhex, eventId, guid) -> g, c; Santa.Open(xhex, eventId, c) -> guid       (pure)
--   Santa.Pairs(eventId, secretHex, entries)  -> { { giver, recipient } } or nil, why  (pure; entries = { guid, x })
--   Santa:Event(), Santa:Participants(eventId), Santa:Recipient(eventId)
--   Santa:NewEvent(spec), Santa:Edit(id, spec), Santa:Cancel(id), Santa:Join(id, wish), Santa:Leave(id),
--   Santa:DrawPreview(id), Santa:Draw(id), Santa:MarkSent(id, on)                       the record, or nil and why
--   Santa:Receive(msg, sender, dist), Santa:Flush()  the keys
--   Santa.Command()                                  /accord santa
-- Bus: SANTA_CHANGED(eventId).
local ADDON_NAME, ns = ...
ns = ns or {}
local Santa = {}
ns.Santa, ns.modules = Santa, ns.modules or {}
ns.modules.Santa = Santa

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, min, max = math.floor, math.min, math.max
local sort, concat = table.sort, table.concat
local format, char, byte, rep, sub = string.format, string.char, string.byte, string.rep, string.sub
local DAY, HOUR = 86400, 3600

Santa.SET = "santa"
Santa.MODULE = "santa"            -- of the notices
Santa.MIN = 3                     -- participants of a draw
Santa.MAX = 60
Santa.TITLE_MAX = 60
Santa.NOTE_MAX = 300
Santa.LINES_MAX = 4
Santa.WISH_MAX = 120
Santa.JOIN_DAYS = 30              -- the last day to join: 1 to 30 days after the event was made
Santa.GIFT_DAYS = 30              -- the day of the presents: 1 to 30 days after the last day to join
Santa.AFTER_GIFT = 14 * DAY       -- everything goes 14 days after the day of the presents
Santa.KEEP = (Santa.JOIN_DAYS + Santa.GIFT_DAYS + 1) * DAY + Santa.AFTER_GIFT   -- J:, D:, P:, from the event's number
Santa.COOLDOWN = 30 * DAY         -- after a drawn event was cancelled, its organizer waits this long (SANTA-05)
Santa.RETRY = 15 * 60             -- seconds between two tries of a key not answered
Santa.TICK = 60
Santa.WAIT = 600                  -- a record before the one it needs is kept aside this long
Santa.WAIT_MAX = 80
Santa.PER_HOUR = 10               -- revisions of an author an hour, the pairs apart (SANTA-06)
Santa.SHUFFLES = 100              -- tries of a circle without two characters of one account side by side
Santa.GUID_MAX = 24               -- bytes a sealed GUID holds
Santa.SIZES = { S = 768, J = 384, D = 192, P = 192 }
Santa.NUMBER_SLACK = 60

local BASE = { id = true, author = true, rev = true, time = true }
local function fields(...)
	local out = {}
	for k in pairs(BASE) do out[k] = true end
	for _, k in ipairs({ ... }) do out[k] = true end
	return out
end
local FIELDS = { S = fields("title", "note", "join", "gift", "created", "state", "cs"), J = fields("wish", "at", "state"),
	D = fields("k", "at"), P = fields("c") }
local LOCKED = { "created", "join", "gift", "cs" }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function L() return ns.L end
local function dayOf(t) return ns.Timeline.DayOf(t) end
local function dayNumber(day) return ns.Timeline.DayNumber(day) end
local function endOfDay(day) return (dayNumber(day) + 1) * DAY end
local function isGUID(s) return type(s) == "string" and #s <= 40 and s:find("^Player%-%d+%-%x+$") ~= nil end
local function hex(s, n) return type(s) == "string" and #s == n and s:find("^[0-9a-f]+$") ~= nil end
local function line(v, limit) return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]") end

function Santa.Enabled() return ns.Community ~= nil and ns.Community.On("santa") end

---------------------------------------------------------------------------------------------------------------------
-- Ids and shapes
---------------------------------------------------------------------------------------------------------------------
local function number(s) return s ~= nil and #s <= 10 and s:find("^[1-9]%d*$") ~= nil and tonumber(s) or nil end

-- "S", the number and the organizer; "J", the number and the GUID; "D", the number; "P", the number and g. Nil else.
function Santa.Parse(id)
	if type(id) ~= "string" then return nil end
	local guid, n = id:match("^S:([^:]+):(%d+)$")
	if guid then
		if isGUID(guid) and number(n) then return "S", number(n), guid end
		return nil
	end
	local kind, m, rest = id:match("^([JP]):(%d+):([^:]+)$")
	if kind and number(m) then
		if kind == "J" and isGUID(rest) then return "J", number(m), rest end
		if kind == "P" and hex(rest, 16) then return "P", number(m), rest end
		return nil
	end
	local d = number(id:match("^D:(%d+)$"))
	if d then return "D", d end
	return nil
end

function Santa.EventId(n, organizer) return format("S:%s:%d", organizer, n) end

local function breaks(text)
	local n = 0
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

function Santa.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind, n = Santa.Parse(rec.id)
	if not kind then return false end
	for k in pairs(rec) do if not FIELDS[kind][k] then return false end end
	if kind == "S" then
		if not (line(rec.title, Santa.TITLE_MAX) and type(rec.note) == "string" and #rec.note <= Santa.NOTE_MAX
			and rec.note == ns.News.CleanBody(rec.note) and breaks(rec.note) < Santa.LINES_MAX) then
			return false
		end
		if not (rec.created == n and dayNumber(rec.join) and dayNumber(rec.gift) and hex(rec.cs, 32)) then return false end
		local join, gift = dayNumber(rec.join), dayNumber(rec.gift)
		local made = floor(n / DAY)
		if not (join > made and join <= made + Santa.JOIN_DAYS and gift > join and gift <= join + Santa.GIFT_DAYS) then
			return false
		end
		if rec.state ~= "open" and rec.state ~= "cancelled" then return false end
	elseif kind == "J" then
		if rec.wish ~= nil and not line(rec.wish, Santa.WISH_MAX) then return false end
		if not (int(rec.at, n, 4294967295) and (rec.state == "in" or rec.state == "out")) then return false end
	elseif kind == "D" then
		if not (rec.rev == 1 and int(rec.k, Santa.MIN, Santa.MAX) and int(rec.at, n, 4294967295)) then return false end
	elseif kind == "P" then
		if not (rec.rev == 1 and hex(rec.c, 2 * Santa.GUID_MAX)) then return false end
	end
	return ns.Config.EstimateSize(rec) <= Santa.SIZES[kind]
end

---------------------------------------------------------------------------------------------------------------------
-- Sealing (pure)
---------------------------------------------------------------------------------------------------------------------
local function fromHex(h)
	return (h:gsub("..", function(two) return char(tonumber(two, 16)) end))
end

local function xor(a, b)
	local bx = _G.bit.bxor
	local out = {}
	for i = 1, #a do out[i] = char(bx(byte(a, i), byte(b, i)) % 256) end
	return concat(out)
end

-- The pair of the giver whose key is `xhex` (64 hex), for `recipient`: its g (16 hex) and c (48 hex).
function Santa.Seal(xhex, eventId, recipient)
	local x = fromHex(xhex)
	local g = sub(ns.Hash.HMACHex(x, "santa:" .. eventId .. ":g"), 1, 16)
	local mask = sub(ns.Hash.HMAC(x, "santa:" .. eventId .. ":c"), 1, Santa.GUID_MAX)
	local padded = recipient .. rep("\0", Santa.GUID_MAX - #recipient)
	return g, ns.Hash.ToHex(xor(padded, mask))
end

function Santa.Tag(xhex, eventId) return sub(ns.Hash.HMACHex(fromHex(xhex), "santa:" .. eventId .. ":g"), 1, 16) end

-- The recipient a key opens from `c`, or nil when it is not this key's pair.
function Santa.Open(xhex, eventId, c)
	if not (hex(xhex, 64) and hex(c, 2 * Santa.GUID_MAX)) then return nil end
	local mask = sub(ns.Hash.HMAC(fromHex(xhex), "santa:" .. eventId .. ":c"), 1, Santa.GUID_MAX)
	local guid = xor(fromHex(c), mask):gsub("%z+$", "")
	return isGUID(guid) and guid or nil
end

function Santa.Commit(secretHex) return sub(ns.Hash.SHA256Hex(secretHex), 1, 32) end

local function randomBelow(seed, label, n)
	local h = ns.Hash.HMAC(seed, label)
	local v = 0
	for i = 1, 6 do v = v * 256 + byte(h, i) end   -- 48 bits: the bias of the modulo is below 2^-42
	return v % n
end

-- The draw, as a pure function of the organizer's secret and of the participants { guid, x } (SANTA-07): the same
-- inputs give the same circle, on any computer, at any time. `sameAccount(a, b)` (optional) is asked to keep two
-- characters of one account apart. Returns { { giver = entry, recipient = entry } }, or nil and why.
function Santa.Pairs(eventId, secretHex, entries, sameAccount)
	if not hex(secretHex, 64) then return nil, "secret" end
	if #entries < Santa.MIN then return nil, "few" end
	if #entries > Santa.MAX then return nil, "many" end
	local list = {}
	for i, e in ipairs(entries) do list[i] = e end
	sort(list, function(a, b) return a.guid < b.guid end)
	local parts = {}
	for i, e in ipairs(list) do parts[i] = e.guid .. ":" .. e.x end
	local seed = ns.Hash.HMAC(fromHex(secretHex), "santa:" .. eventId .. ":draw|" .. concat(parts, "|"))
	for attempt = 1, Santa.SHUFFLES do
		local circle = {}
		for i, e in ipairs(list) do circle[i] = e end
		for i = #circle, 2, -1 do
			local j = randomBelow(seed, attempt .. ":" .. i, i) + 1
			circle[i], circle[j] = circle[j], circle[i]
		end
		local out, ok = {}, true
		for i, giver in ipairs(circle) do
			local recipient = circle[i % #circle + 1]
			if sameAccount and sameAccount(giver.guid, recipient.guid) then ok = false break end
			out[i] = { giver = giver, recipient = recipient }
		end
		if ok then return out end
	end
	return nil, "accounts"
end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (SANTA-01..SANTA-07)
---------------------------------------------------------------------------------------------------------------------
local function eventOf(n, s)
	for id, rec in pairs((s or store()):Records(Santa.SET)) do
		local kind, m = Santa.Parse(id)
		if kind == "S" and m == n and Santa.ValidRecord(rec) then return rec end
	end
	return nil
end
Santa.EventOf = eventOf

local function countPairs(n, s, except)
	local c = 0
	local prefix = "P:" .. n .. ":"
	for id in pairs(s:Records(Santa.SET)) do
		if id ~= except and sub(id, 1, #prefix) == prefix then c = c + 1 end
	end
	return c
end

ns.Store.Define("santa", {   -- the Secret Santa (M15.5, SPEC-19 §7): "S:" an event, "J:" a join, "D:" the draw, "P:" a
	feature = "community",                     -- sealed pair; D: and P: are written once (SANTA-02)
	active = function() return Santa.Active() end,   -- the guild's switch
	maxBytes = 768,                            -- an event; the others are held smaller by Santa.ValidRecord
	authority = function(rec) return Santa.Authority(rec) end,   -- NET-12
	authorAny = true,                          -- an event and its draw stay valid after the organizer was demoted
	owner = function(rec, s) return Santa.Owner(rec, s) end,
	transition = function(held, rec) return Santa.Transition(held, rec) end,   -- "locked"
	wait = function(rec, ctx) Santa.Wait(rec, ctx) end,   -- before its event
	quietWait = true,
	rate = function(rec) return Santa.Within(rec) end,   -- SANTA-06
	expires = function(rec, t) return Santa.Expired(rec, t) end,
})

-- The owner rule: the shape, who writes what, and what must be there first (an early record waits for it).
function Santa.Owner(rec, s)
	if not Santa.ValidRecord(rec) then return false end
	local kind, n, key = Santa.Parse(rec.id)
	if kind == "S" then return rec.author == key end                                 -- SANTA-01
	local event = eventOf(n, s)
	if kind == "J" then
		if rec.author ~= key or #key > Santa.GUID_MAX then return false end
		if not event then return false, "wait" end
		return rec.time <= endOfDay(event.join)                                       -- joining closes on its day
	end
	if not event then return false, "wait" end
	if rec.author ~= event.author then return false end                              -- SANTA-02: the organizer alone
	if kind == "D" then return rec.time >= endOfDay(event.join) end                  -- after the last day to join
	local draw = s:Get(Santa.SET, "D:" .. n)
	if not (draw and Santa.ValidRecord(draw)) then return false, "wait" end
	return countPairs(n, s, rec.id) < draw.k                                          -- at most k pairs
end

-- true for the records only officers write and pass on (NET-12).
function Santa.Authority(rec)
	local kind = Santa.Parse(type(rec) == "table" and rec.id or nil)
	return kind == "S" or kind == "D" or kind == "P"
end

local function same(a, b)
	return a.rev == b.rev and a.time == b.time and a.author == b.author
end

-- SANTA-02: a draw and its pairs are written once and never replaced, by anybody. An event keeps its dates and its
-- commitment, and a cancelled one stays cancelled.
function Santa.Transition(held, rec)
	if type(held) ~= "table" then return true end
	local kind = Santa.Parse(rec.id)
	if kind == "D" or kind == "P" then
		if same(held, rec) then return true end
		return false, "locked"
	end
	if kind == "S" then
		for _, f in ipairs(LOCKED) do
			if held[f] ~= rec[f] then return false, "locked" end
		end
		if held.state == "cancelled" and rec.state ~= "cancelled" then return false, "locked" end
	end
	return true
end

-- SANTA-06: at most PER_HOUR revisions of an author an hour, by the records' own times; the pairs of a draw apart.
function Santa.Within(rec)
	if type(rec) ~= "table" or Santa.Parse(rec.id) == "P" then return true end
	local t, n = rec.time or 0, 0
	for id, other in pairs(store():Records(Santa.SET)) do
		if id ~= rec.id and type(other) == "table" and other.author == rec.author and Santa.Parse(id) ~= "P" then
			local o = other.time or 0
			if o <= t and o > t - HOUR then n = n + 1 end
		end
	end
	return n < Santa.PER_HOUR
end

local function eventEnds(rec)
	local at = endOfDay(rec.gift) + Santa.AFTER_GIFT
	if rec.state == "cancelled" then at = max(at, (rec.time or 0) + Santa.COOLDOWN) end
	return at
end

-- An event goes 14 days after its day of presents (a cancelled one stays at least COOLDOWN, SANTA-05); the joins, the
-- draw and the pairs go KEEP after the event's number, from the id alone, so every client drops them together.
function Santa.Expired(rec, t)
	if type(rec) ~= "table" then return false end
	local kind, n = Santa.Parse(rec.id)
	if kind == "S" then return Santa.ValidRecord(rec) and t >= eventEnds(rec) end
	return n ~= nil and t >= n + Santa.KEEP
end

-- Records that wait for their event or their draw.
Santa.waiting = {}

function Santa.Wait(rec, ctx)
	local list = Santa.waiting
	for i = #list, 1, -1 do
		if list[i].rec.id == rec.id then table.remove(list, i) end
	end
	list[#list + 1] = { rec = store().Copy(rec), sender = ctx and ctx.sender, dist = ctx and ctx.dist, at = compat().Now() }
	while #list > Santa.WAIT_MAX do table.remove(list, 1) end
end

-- An event or a draw arrived: what waited for it is tried again. Returns how many were taken.
function Santa.Retry()
	local list = Santa.waiting
	Santa.waiting = {}
	local taken = 0
	for _, w in ipairs(list) do
		if compat().Now() - w.at <= Santa.WAIT then
			if store():Accept(Santa.SET, w.rec, { sender = w.sender, dist = w.dist }) == true then taken = taken + 1 end
		end
	end
	return taken
end

---------------------------------------------------------------------------------------------------------------------
-- Local data: the keys (SPEC-19 §2.6)
---------------------------------------------------------------------------------------------------------------------
-- { keys = { [event] = x }, sent = { [event] = { at, ok } }, secret = { [event] = s }, got = { [event] = { [GUID] = x } },
--   marked = { [event] = true }, told = { [event .. kind] = true } }; every secret here is hex text.
local function book()
	local b = ns.Community and ns.Community.Book()
	if not b then return nil end
	if type(b.santa) ~= "table" then b.santa = {} end
	local s = b.santa
	for _, k in ipairs({ "keys", "sent", "secret", "got", "marked", "told" }) do
		if type(s[k]) ~= "table" then s[k] = {} end
	end
	return s
end
Santa.Book = book

-- true while this client organizes an event not drawn yet: Santa:Event still names it with the guild's switch off.
function Santa.Organizing()
	local b = book()
	return b ~= nil and next(b.secret) ~= nil
end

-- true while this client takes and sends the records of the set (SPEC-19 §2.2): the feature is on.
function Santa.Active() return Santa.Enabled() end

local function held(id)
	local rec = store():Get(Santa.SET, id)
	return rec ~= nil and Santa.ValidRecord(rec) and rec or nil
end

local function accountOf(guid) return ns.Accounts and ns.Accounts:AccountKey(guid) or guid end

local function nameOf(guid)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or nil, e and e.classFile or nil
end

-- The joins of an event in state "in", one per account (the earliest, SANTA-04), and the others of those accounts.
local function joins(n)
	local all = {}
	local prefix = "J:" .. n .. ":"
	for id, rec in pairs(store():Records(Santa.SET)) do
		if sub(id, 1, #prefix) == prefix and Santa.ValidRecord(rec) and rec.state == "in" then all[#all + 1] = rec end
	end
	sort(all, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.author < b.author
	end)
	local kept, extra, byAccount = {}, {}, {}
	for _, rec in ipairs(all) do
		local account = accountOf(rec.author)
		if byAccount[account] then extra[#extra + 1] = rec
		else byAccount[account] = rec kept[#kept + 1] = rec end
	end
	return kept, extra
end

-- The event of the guild shown on the page: the newest that has not gone.
function Santa:Event()
	if not Santa.Enabled() and not Santa.Organizing() then return nil end
	local best
	local t = now()
	for id, rec in pairs(store():Records(Santa.SET)) do
		if Santa.Parse(id) == "S" and Santa.ValidRecord(rec) and t < eventEnds(rec) then
			if not best or rec.created > best.created then best = rec end
		end
	end
	if not best then return nil end
	local _, n = Santa.Parse(best.id)
	local b, mine = book(), me()
	local kept, extra = joins(n)
	local myJoin, myAccount, extraMine = nil, accountOf(mine), false
	for _, rec in ipairs(kept) do if accountOf(rec.author) == myAccount then myJoin = rec end end
	for _, rec in ipairs(extra) do if rec.author == mine then extraMine = true end end
	local own = held(("J:%d:%s"):format(n, tostring(mine)))
	local draw = held("D:" .. n)
	local open = best.state == "open"
	local joining = open and not draw and t < endOfDay(best.join)
	local organizer = best.author == mine
	local name, class = nameOf(best.author)
	local row = { id = best.id, n = n, title = best.title, note = best.note, join = best.join, gift = best.gift,
		state = best.state, organizer = organizer, organizerName = name or "?", organizerClass = class,
		count = #kept, drawn = draw ~= nil, k = draw and draw.k or nil, joining = joining,
		joined = own ~= nil and own.state == "in", wish = own and own.wish or nil, alt = myJoin ~= nil and myJoin.author ~= mine,
		extra = extraMine, marked = b and b.marked[best.id] == true or false }
	row.canJoin = joining and Santa.Enabled() and not row.joined and myJoin == nil and #(mine or "") <= Santa.GUID_MAX
	row.canLeave = joining and row.joined
	row.canDraw = organizer and open and not draw and t >= endOfDay(best.join) and b ~= nil and b.secret[best.id] ~= nil
	row.canCancel = organizer and open
	row.canEdit = organizer and open
	local sent = b and b.sent[best.id]
	row.keyState = row.joined and (sent and sent.ok and "received" or "waiting") or nil
	if draw and b and b.keys[best.id] then
		local guid = self:Recipient(best.id)
		if guid then
			local j = held(("J:%d:%s"):format(n, guid))
			local rname, rclass = nameOf(guid)
			row.recipient = { guid = guid, name = rname or "?", class = rclass, wish = j and j.wish or nil }
		end
	end
	return row
end

-- The organizer's list: every join "in" and whether its key arrived (SANTA-04: only one per account counts).
function Santa:Participants(eventId)
	local kind, n, organizer = Santa.Parse(eventId)
	if kind ~= "S" or organizer ~= me() then return {} end
	local b = book()
	local got = b and b.got[eventId] or {}
	local kept, extra = joins(n)
	local out = {}
	for _, rec in ipairs(kept) do
		local name, class = nameOf(rec.author)
		out[#out + 1] = { guid = rec.author, name = name or "?", class = class, key = got[rec.author] ~= nil, at = rec.at }
	end
	for _, rec in ipairs(extra) do
		local name, class = nameOf(rec.author)
		out[#out + 1] = { guid = rec.author, name = name or "?", class = class, key = false, alt = true, at = rec.at }
	end
	return out
end

-- The recipient of this account's giver in a drawn event, or nil.
function Santa:Recipient(eventId)
	local b = book()
	local x = b and b.keys[eventId]
	local _, n = Santa.Parse(eventId)
	if not (x and n) then return nil end
	local pair = held(("P:%d:%s"):format(n, Santa.Tag(x, eventId)))
	return pair and Santa.Open(x, eventId, pair.c) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function mayWrite(officersOnly)
	if not Santa.Active() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if officersOnly and not officer() then return false, "authority" end
	return true
end

local function put(id, rec)
	if not Santa.Within({ id = id, author = me(), time = now() }) then return nil, "rate" end
	return store():Put(Santa.SET, id, rec)
end

local function cleanNote(text)
	return ns.News.CleanBody(type(text) == "string" and text or "")
end

-- spec = { title, note, join, gift }: join and gift are days ("2026-12-20" or a number YYYYMMDD).
function Santa:NewEvent(spec)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	if not Santa.Enabled() then return nil, "off" end
	spec = type(spec) == "table" and spec or {}
	local title = ns.News.CleanLine(spec.title)
	if title == "" or #title > Santa.TITLE_MAX then return nil, "title" end
	local note = cleanNote(spec.note)
	if #note > Santa.NOTE_MAX or breaks(note) >= Santa.LINES_MAX then return nil, "note" end
	local t = floor(now())
	local today = floor(t / DAY)
	local join, gift = ns.Legacy.ParseDay(spec.join), ns.Legacy.ParseDay(spec.gift)
	if not join or dayNumber(join) <= today or dayNumber(join) > today + Santa.JOIN_DAYS then return nil, "join" end
	if not gift or dayNumber(gift) <= dayNumber(join) or dayNumber(gift) > dayNumber(join) + Santa.GIFT_DAYS then
		return nil, "gift"
	end
	-- one event of the guild at a time; after a drawn event was cancelled, its organizer waits (SANTA-05, SANTA-06)
	for id, rec in pairs(store():Records(Santa.SET)) do
		local kind, n = Santa.Parse(id)
		if kind == "S" and Santa.ValidRecord(rec) and t < eventEnds(rec) then
			if rec.state == "open" and t < endOfDay(rec.gift) then return nil, "busy" end
			if rec.state == "cancelled" and rec.author == me() and held("D:" .. n) and t < rec.time + Santa.COOLDOWN then
				return nil, "cooldown"
			end
		end
	end
	local b = book()
	if not b then return nil, "guild" end
	local secret = ns.Hash.RandomBytes(32)
	if not secret then return nil, "random" end
	local n = t
	while eventOf(n) do n = n + 1 end
	local id = Santa.EventId(n, me())
	local secretHex = ns.Hash.ToHex(secret)
	b.secret[id] = secretHex
	b.got[id] = {}
	local rec, bad = put(id, { title = title, note = note, join = join, gift = gift, created = n, state = "open",
		cs = Santa.Commit(secretHex) })
	if not rec then b.secret[id], b.got[id] = nil, nil end
	return rec, bad
end

local function ownEvent(id)
	local rec = held(id)
	if not rec or Santa.Parse(id) ~= "S" then return nil, "missing" end
	if rec.author ~= me() then return nil, "authority" end
	if rec.state ~= "open" then return nil, "closed" end
	return rec
end

function Santa:Edit(id, spec)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local rec, bad = ownEvent(id)
	if not rec then return nil, bad end
	spec = type(spec) == "table" and spec or {}
	local title = ns.News.CleanLine(spec.title)
	if title == "" or #title > Santa.TITLE_MAX then return nil, "title" end
	local note = cleanNote(spec.note)
	if #note > Santa.NOTE_MAX or breaks(note) >= Santa.LINES_MAX then return nil, "note" end
	return put(id, { title = title, note = note, join = rec.join, gift = rec.gift, created = rec.created, state = "open",
		cs = rec.cs })
end

-- Cancels an event, drawn or not; its pairs stay sealed. The organizer's secret and keys go with it.
function Santa:Cancel(id)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local rec, bad = ownEvent(id)
	if not rec then return nil, bad end
	local out, err = put(id, { title = rec.title, note = rec.note, join = rec.join, gift = rec.gift, created = rec.created,
		state = "cancelled", cs = rec.cs })
	if out then
		local b = book()
		b.secret[id], b.got[id] = nil, nil
	end
	return out, err
end

function Santa:Join(id, wish)
	local ok, why = mayWrite(false)
	if not ok then return nil, why end
	if not Santa.Enabled() then return nil, "off" end
	local row = self:Event()
	if not (row and row.id == id) then return nil, "missing" end
	if not row.joining then return nil, "closed" end
	if row.alt then return nil, "alt" end
	if row.joined then return nil, "joined" end
	if #me() > Santa.GUID_MAX then return nil, "guid" end
	wish = ns.News.CleanLine(wish or "")
	if #wish > Santa.WISH_MAX then return nil, "wish" end
	local x = ns.Hash.RandomBytes(32)
	if not x then return nil, "random" end
	local b = book()
	local rec, bad = put(("J:%d:%s"):format(row.n, me()), { wish = wish ~= "" and wish or nil, at = floor(now()),
		state = "in" })
	if not rec then return nil, bad end
	b.keys[id], b.sent[id] = ns.Hash.ToHex(x), nil
	self:Flush()
	return rec
end

function Santa:Leave(id)
	local ok, why = mayWrite(false)
	if not ok then return nil, why end
	local row = self:Event()
	if not (row and row.id == id) then return nil, "missing" end
	if not row.canLeave then return nil, "closed" end
	local own = held(("J:%d:%s"):format(row.n, me()))
	local rec, bad = put(own.id, { wish = own.wish, at = own.at, state = "out" })
	if rec then
		local b = book()
		b.keys[id], b.sent[id] = nil, nil
	end
	return rec, bad
end

-- The participants a draw would take now (those with a key), and those it would leave out, by name.
local function drawable(id)
	local kind, n = Santa.Parse(id)
	local b = book()
	local got = b and b.got[id] or {}
	local kept = joins(n)
	local entries, missing = {}, {}
	for _, rec in ipairs(kept) do
		if got[rec.author] then entries[#entries + 1] = { guid = rec.author, x = got[rec.author] }
		else missing[#missing + 1] = nameOf(rec.author) or "?" end
	end
	sort(missing)
	return entries, missing, kind
end

-- For the confirm window: { count, missing = { names } }, or nil and why.
function Santa:DrawPreview(id)
	local row = self:Event()
	if not (row and row.id == id) then return nil, "missing" end
	if not row.organizer then return nil, "authority" end
	if row.drawn then return nil, "drawn" end
	if not row.canDraw then return nil, "early" end
	local entries, missing = drawable(id)
	return { count = #entries, missing = missing }
end

-- The draw, once (SANTA-02, SANTA-07). Returns the record D:, or nil and why ("drawn", "early", "few", "secret", ...).
function Santa:Draw(id)
	local ok, why = mayWrite(true)
	if not ok then return nil, why end
	local event, bad = ownEvent(id)
	if not event then return nil, bad end
	local kind, n = Santa.Parse(id)
	if held("D:" .. n) then return nil, "drawn" end
	if now() < endOfDay(event.join) then return nil, "early" end
	local b = book()
	local secret = b and b.secret[id]
	-- only the secret the event committed to can draw: another computer, or a secret made again, cannot
	if not (secret and Santa.Commit(secret) == event.cs) then return nil, "secret" end
	local entries = drawable(id)
	local list, err = Santa.Pairs(id, secret, entries, function(a, c) return store():SameAccount(a, c) end)
	if not list then return nil, err end
	local draw, werr = store():Put(Santa.SET, "D:" .. n, { k = #list, at = floor(now()) })
	if not draw then return nil, werr end
	for _, p in ipairs(list) do
		local g, c = Santa.Seal(p.giver.x, id, p.recipient.guid)
		store():Put(Santa.SET, ("P:%d:%s"):format(n, g), { c = c })
	end
	-- forgotten: the addon cannot work the pairs out again (a copy of the saved file still could, SPEC-19 §7.6)
	b.secret[id], b.got[id] = nil, nil
	list, entries, secret = nil, nil, nil
	emit("SANTA_CHANGED", id)
	return draw
end

function Santa:MarkSent(id, on)
	local b = book()
	if not b then return nil, "guild" end
	b.marked[id] = on and true or nil
	emit("SANTA_CHANGED", id)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The keys (SANTA-03)
---------------------------------------------------------------------------------------------------------------------
local stats = { keysSent = 0, keysGot = 0, dropped = {}, drawn = 0 }
local pendingKeys = {}            -- organizer: keys that came before their join, in memory: { [GUID] = { msg, sender, at } }

local function drop(why)
	stats.dropped[why] = (stats.dropped[why] or 0) + 1
	return false, why
end

local function send(target, msg)
	if not ns.Transport then return nil end
	msg.t = "SANTA"
	return ns.Transport:Send("WHISPER", msg, { target = target, key = "SANTA|" .. msg.k .. "|" .. msg.e .. "|"
		.. tostring(msg.g), ttl = 600 })
end

-- Sends the keys not answered yet to their organizers (every RETRY seconds, until the last day to join).
function Santa:Flush()
	if not Santa.Enabled() or demo() then return 0 end
	local b = book()
	if not b then return 0 end
	local t, count, mine = floor(now()), 0, me()
	for id, x in pairs(b.keys) do
		local event = held(id)
		local sent = b.sent[id]
		if event and event.state == "open" and t < endOfDay(event.join) and not (sent and sent.ok) then
			if event.author == mine then
				-- the organizer joins its own event: the key stays on this computer
				if b.got[id] then b.got[id][mine] = x end
				b.sent[id] = { at = t, ok = true }
			elseif not sent or t - sent.at >= Santa.RETRY then
				local member = ns.Store:MemberByGUID(event.author)
				if member and member.name and send(member.name, { k = "key", e = id, g = mine, x = x }) then
					b.sent[id] = { at = t, ok = false }
					stats.keysSent = stats.keysSent + 1
					count = count + 1
				end
			end
		end
	end
	return count
end

local function takeKey(msg, sender, member)
	local b = book()
	local event = held(msg.e)
	if not (b and event and event.author == me()) then return drop("event") end    -- only the organizer's client
	if event.state ~= "open" or now() >= endOfDay(event.join) or b.secret[msg.e] == nil then return drop("closed") end
	if not (isGUID(msg.g) and hex(msg.x, 64)) then return drop("shape") end
	if not store():SameAccount(member.guid, msg.g) then return drop("account") end
	local _, n = Santa.Parse(msg.e)
	local join = held(("J:%d:%s"):format(n, msg.g))
	if not (join and join.state == "in") then
		-- the join may still be on its way: kept aside in memory, answered when it arrives
		pendingKeys[msg.g] = { msg = msg, sender = sender, member = member, at = compat().Now() }
		return drop("wait")
	end
	local got = b.got[msg.e]
	got[msg.g] = msg.x
	stats.keysGot = stats.keysGot + 1
	send(sender, { k = "ok", e = msg.e, g = msg.g })
	emit("SANTA_CHANGED", msg.e)
	return true
end

-- A join arrived: a key that waited for it is taken.
local function retryKeys()
	for guid, p in pairs(pendingKeys) do
		if compat().Now() - p.at > Santa.WAIT then pendingKeys[guid] = nil
		else
			local _, n = Santa.Parse(p.msg.e)
			local join = n and held(("J:%d:%s"):format(n, guid))
			if join then
				pendingKeys[guid] = nil
				if join.state == "in" then takeKey(p.msg, p.sender, p.member) end
			end
		end
	end
end

function Santa:Receive(msg, sender, dist)
	if not (ns.Community and ns.Community.Enabled()) then return false, "off" end
	if not Santa.Active() or demo() then return drop("off") end
	if dist ~= "WHISPER" then return drop("dist") end                               -- SANTA-03
	if type(msg) ~= "table" or type(msg.e) ~= "string" or Santa.Parse(msg.e) ~= "S" then return drop("shape") end
	local member = ns.Store:Member(sender)
	if not member or type(member.guid) ~= "string" or member.guid == me() then return drop("member") end
	if msg.k == "key" then return takeKey(msg, sender, member) end
	if msg.k == "ok" then
		local b = book()
		local event = held(msg.e)
		if not (b and event and event.author == member.guid and b.keys[msg.e]) then return drop("event") end
		b.sent[msg.e] = { at = floor(now()), ok = true }
		emit("SANTA_CHANGED", msg.e)
		return true
	end
	return drop("shape")
end

---------------------------------------------------------------------------------------------------------------------
-- Clean-up, notices, the command and debug
---------------------------------------------------------------------------------------------------------------------
-- The local secrets of events that are gone (14 days after the day of presents), cancelled or drawn.
function Santa:Cleanup()
	local b = book()
	if not b then return end
	local t = now()
	for _, name in ipairs({ "keys", "sent", "secret", "got", "marked" }) do
		for id in pairs(b[name]) do
			local rec = held(id)
			local _, n = Santa.Parse(id)
			-- an event not here (yet, or any more): its key stays until the event's records would have gone
			local gone = (rec and t >= eventEnds(rec)) or (not rec and (not n or t >= n + Santa.KEEP))
			if (name == "secret" or name == "got") and rec and (rec.state ~= "open" or (n and held("D:" .. n))) then
				gone = true
			end
			if gone then b[name][id] = nil end
		end
	end
end

function Santa:Notices()
	local N = ns.Notify
	if not (Santa.Enabled() and N and N.Enabled()) or demo() then return 0 end
	local b = book()
	if not b then return 0 end
	local row = self:Event()
	if not row then return 0 end
	local posted = 0
	if row.state == "open" and row.joining and not row.organizer and not b.told[row.id .. ":open"] then
		b.told[row.id .. ":open"] = true
		posted = posted + 1
		N:Post(Santa.MODULE, "open", { key = row.id, text = "SANTA_NOTICE_OPEN", args = { row.title }, view = "santa" })
	end
	if row.recipient and not b.told[row.id .. ":drawn"] then
		b.told[row.id .. ":drawn"] = true
		posted = posted + 1
		-- the name is read on the page, never in the notice
		N:Post(Santa.MODULE, "drawn", { key = row.id .. ":drawn", text = "SANTA_NOTICE_DRAWN", args = { row.title },
			view = "santa" })
	end
	return posted
end

function Santa.Command()
	if not ns.addon then return end
	if Santa.Enabled() then ns.addon:OpenView("santa") return end
	ns.addon:Print(L()["SANTA_ERR_OFF"])
	ns.addon:OpenView("settings:community")
end

-- Counts only: never a name, a GUID, a wish or a key (SPEC-09 §6).
function Santa:DebugLines()
	local b = book()
	local waiting = 0
	for id, x in pairs(b and b.keys or {}) do
		if not (b.sent[id] and b.sent[id].ok) and x then waiting = waiting + 1 end
	end
	local dropped = {}
	for why, n in pairs(stats.dropped) do dropped[#dropped + 1] = why .. " " .. n end
	sort(dropped)
	return { ("Secret Santa: %s; %d record(s); keys sent %d, received %d, waiting %d; dropped: %s"):format(
		Santa.Enabled() and "on" or "off", store():Count(Santa.SET), stats.keysSent, stats.keysGot, waiting,
		#dropped > 0 and concat(dropped, ", ") or "none") }
end

Santa.stats = function() return stats end

function Santa:Reset()
	stats = { keysSent = 0, keysGot = 0, dropped = {}, drawn = 0 }
	pendingKeys = {}
	Santa.waiting = {}
end

if ns.Codec then
	ns.Codec:RegisterType("SANTA", { k = "string", e = "string" })
end

if ns.Notify then
	ns.Notify:Register(Santa.MODULE, { label = "NOTICE_MODULE_SANTA", order = 61, feature = "community",
		open = function() Santa.Command() end,
		kinds = {
			{ id = "open", level = "normal", off = "SET_NOTICE_SANTA_OPEN", group = "SANTA_NOTICE_OPEN_MANY" },
			{ id = "drawn", level = "normal", off = "SET_NOTICE_SANTA_DRAWN", group = "SANTA_NOTICE_DRAWN_MANY" },
		} })
end

if ns.addon then
	ns.addon.Santa = Santa
	local told = false
	local function later()
		if told or not Santa.Enabled() then return end
		told = true
		local function go()
			told = false
			Santa:Notices()
		end
		if not compat().After(1, go) then go() end
	end
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == "SANTA" then Santa:Receive(msg, sender, dist) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set ~= Santa.SET or not Santa.Active() then return end
			local kind = Santa.Parse(id)
			if kind == "S" or kind == "D" then Santa.Retry() end
			if kind == "J" then retryKeys() end
			if kind == "S" then Santa:Flush() end
			emit("SANTA_CHANGED", id)
			later()
		end)
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if not Santa.Enabled() and ns.Notify then ns.Notify:Drop(Santa.MODULE) end
			emit("SANTA_CHANGED")
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Santa:Reset()
			if key then later() end
		end)
		ns.Bus:On("ROSTER_UPDATED", function() later() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Community and ns.Community.Enabled()) then return end
			if ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Secret Santa", function() return Santa:DebugLines() end)
			end
			if compat().NewTicker then
				compat().NewTicker(Santa.TICK, function()
					if Santa.Active() then
						Santa:Cleanup()
						Santa:Flush()
					end
				end)
			end
		end)
	end
end
