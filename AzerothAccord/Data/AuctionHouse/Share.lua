-- AH.Share (Data/AuctionHouse/Share.lua): the claim of an auction scan in the sync engine (M35.4; SPEC-32 §7.2, §8, §9, ADR 0055,
-- requirements AH-03, AH-05 to AH-07, AH-13, AH-14). Lua 5.1.
--
-- A claim says who scanned which house, when, and the fingerprint of the board that this player holds of it. It is a record of the
-- set `ahscan` (Engine/Sets.lua, Net/Store.lua), signed by its author like every record. The board itself never travels here: only
-- the lane of M35.5 moves it, when a member asks.
--
-- The record: id = "<GUID of the scanner>:<alliance|neutral|horde>", { c = "at,n,rows,bytes,hash" }, or a deletion once retired.
-- `c` is one text, the four numbers in base 36, so that the record is at most 160 bytes: at = server time of the scan, n = items of the
-- board, rows = rows read, bytes and hash = the length of the board and the first 9 bytes of its SHA-256 as 12 base-64 characters.
--
--   who writes    the character that scanned, about itself; another character of the same player may only take it back
--   when          after the own scan (AH_SCAN "done"), and at the login for one that was not claimed yet. Never a scan of another realm
--                 (AH-07), of another character of this account, or older than LATE. One of each house every GAP seconds
--   the newest    by the stamp of the revision, never by arrival (AH-06). A claim whose `at` is not within LATE seconds before its stamp
--                 is no claim: a wrong clock cannot win
--   retired       the player's own claim of a house, once a newer one of that house is here, at a quiet moment
--   the end       KEEP days after the scan, or at once when the author left the guild
--
-- The board, for now: the MAX items of the highest price x quantity that have a buyout. M35.5 puts the guild's recipes and the
-- favourites before them (SPEC-32 §7.3), keeps the board to serve it, and fetches the others'.
--
--   Share.Enabled()                        the switch `auctionhouse` is on and the new engine answers
--   Share.Board(blob [, yield]) -> board, n | nil, why     the board of a saved scan, in the same text
--   Share.Write(claim) -> text, Share.Read(text) -> { at, n, rows, bytes, hash } | nil
--   Share:Announce(house) -> true | false, why      "off", "demo", "guild", "player", "none" (no own scan here), "realm", "late",
--                                          "same" (claimed already), "newer" (somebody scanned after it), "recent" (tried again when GAP is over),
--                                          "busy". True: the claim is being made
--   Share:Newest(house) -> { id, by, name, own, house, at, n, rows, bytes, hash, time } | nil     the shared scan of a house: the newest
--                                          claim of all, without the authors hidden on this computer and those who left
--   Share:Retire() -> how many own claims were taken back
--   Share.ValidRecord(rec, s), Share.Within(rec), Share.Expired(rec, t)      the rules of the set
-- Bus: AH_CLAIMS() when the claims held changed.
-- Switch off: nothing is registered here, and the set is not active: nothing is written, accepted or read.
local ADDON_NAME, ns = ...
ns = ns or {}
local AH = ns.AH
local Share = {}
AH.Share = Share

local type, pairs, ipairs, floor = type, pairs, ipairs, math.floor
local sort = table.sort

Share.SET = "ahscan"
Share.MAX = 2500              -- items of a board
Share.MAX_BYTES = 60000       -- of its text: 2,500 entries of 22 characters at most, and the ";"
Share.MAX_ROWS = 9999999
Share.HASH = 12
Share.KEEP = AH.KEEP * AH.DAY
Share.LATE = 1800             -- seconds: the scan is at most so much older than its claim
Share.GAP = 600               -- seconds between two claims of a house by one character
Share.FIRST = 10              -- after the first word to the guild of a session: a scan that a logout left without its claim
Share.QUIET = { 60, 300 }     -- before an own claim that is no longer the newest is taken back
Share.STUCK = 120             -- a job that was not heard of for so long was lost
Share.RETRY = 30              -- the executor was full or paused, or the player is in a fight or an instance

local HOUSE = {}
for _, house in ipairs(AH.HOUSES) do HOUSE[house] = true end

local state
local function reset()
	for _, timer in pairs(state and state.timers or {}) do timer:Cancel() end
	state = { timers = {}, making = {}, last = {}, stats = { announced = 0, retired = 0, refused = {} } }
end
reset()

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat().Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function current() return ns.GuildKey ~= nil and ns.GuildKey:Current() or nil end

function Share.Enabled() return AH.Enabled() and store() ~= nil and store():OnEngine() end
local function here() return Share.Enabled() and not demo() and current() ~= nil end

-- One timer of each kind: a new one takes the place of the one that waits.
local function schedule(key, seconds, fn)
	if state.timers[key] then state.timers[key]:Cancel() end
	local mine = state
	state.timers[key] = compat().NewTimer(seconds, function()
		if state ~= mine then return end
		state.timers[key] = nil
		fn()
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- The record
---------------------------------------------------------------------------------------------------------------------
-- The two parts of an id, or nil.
function Share.Parts(id)
	if type(id) ~= "string" or #id > 50 then return nil end
	local char, house = id:match("^(Player%-%d+%-%x+):(%l+)$")
	if not char or not HOUSE[house] then return nil end
	return char, house
end

function Share.Write(claim)
	return ("%s,%s,%s,%s,%s"):format(AH.B36(claim.at), AH.B36(claim.n), AH.B36(claim.rows), AH.B36(claim.bytes), claim.hash)
end

-- A number of the text, only in the spelling that Write gives it.
local function number(text, low, high)
	if #text > 6 then return nil end
	local n = AH.From36(text)
	if not n or n < low or n > high or AH.B36(n) ~= text then return nil end
	return n
end

function Share.Read(text)
	if type(text) ~= "string" or #text > 48 then return nil end
	local at, n, rows, bytes, hash = text:match("^([0-9a-z]+),([0-9a-z]+),([0-9a-z]+),([0-9a-z]+),([%w+/]+)$")
	if not at then return nil end
	at, n, bytes = number(at, 1, 2176782335), number(n, 1, Share.MAX), number(bytes, 1, Share.MAX_BYTES)
	rows = n and number(rows, n, Share.MAX_ROWS)      -- an item has at least one row
	if not (at and rows and bytes) or not ns.Engine.Bytes.IsText(hash, Share.HASH) then return nil end
	return { at = at, n = n, rows = rows, bytes = bytes, hash = hash }
end

local OWN = { id = true, author = true, rev = true, time = true }

-- The owner rule of the set. A claim is its author's own word about what they scanned: not even another character of the same player
-- writes it, but that one may take it back.
function Share.ValidRecord(rec, s)
	s = s or store()
	local char = Share.Parts(type(rec) == "table" and rec.id)
	if not char then return false end
	if rec.del ~= nil then return rec.del == true and s:SameAccount(char, rec.author) end
	if rec.author ~= char then return false end
	for k in pairs(rec) do if not (OWN[k] or k == "c") then return false end end
	local claim = Share.Read(rec.c)
	if not claim or type(rec.time) ~= "number" then return false end
	return claim.at <= rec.time and rec.time - claim.at <= Share.LATE
end

function Share.Expired(rec, t)
	local claim = type(rec) == "table" and Share.Read(rec.c)
	return not claim or claim.at <= t - Share.KEEP
end

-- The rate of what comes: a claim signed less than GAP seconds after the last one accepted of the same id waits until GAP seconds have
-- passed here, and is asked for again later. An honest client never writes one (the server allows a scan every 15 minutes). Only
-- claims that were accepted count (`last`, from STORE_CHANGED): a forged one cannot hold back the real author's.
function Share.Within(rec)
	if type(rec) ~= "table" or rec.del ~= nil or type(rec.time) ~= "number" then return true end
	local last = state.last[rec.id]
	if not last then
		local held = store():Get(Share.SET, rec.id)
		if not held or held.del then return true end
		last = { time = held.time or 0, at = 0 }
	end
	if rec.time <= last.time or rec.time - last.time >= Share.GAP then return true end
	return now() - last.at >= Share.GAP
end

---------------------------------------------------------------------------------------------------------------------
-- The board
---------------------------------------------------------------------------------------------------------------------
-- The MAX items of the highest price x quantity, those with a buyout only (Q417); on equal values the lower id. In slices.
function Share.Board(blob, yield)
	local ids, prices, qtys, lqs, n = AH.Decode(blob, yield)
	if not ids then return nil, "damaged" end
	local values, m = {}, 0
	for i = 1, n do
		if yield and i % AH.SLICE == 0 then yield() end
		if prices[i] > 0 then m = m + 1 values[m] = prices[i] * qtys[i] end
	end
	if m == 0 then return nil, "empty" end
	local cut, room = 0, 0          -- the lowest value that stays, and how many items of exactly that value do
	if m > Share.MAX then
		sort(values)
		local first = m - Share.MAX + 1
		cut = values[first]
		for i = first, m do
			if values[i] ~= cut then break end
			room = room + 1
		end
	end
	local map = {}
	for i = 1, n do
		if yield and i % AH.SLICE == 0 then yield() end
		local value = prices[i] * qtys[i]
		if prices[i] > 0 and (value > cut or (value == cut and room > 0)) then
			if value == cut then room = room - 1 end
			map[ids[i]] = { prices[i], qtys[i], floor(lqs[i] / 10), lqs[i] % 10 }
		end
	end
	local board, info = AH.EncodeMap(map, yield)
	return board, info.n
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
-- By the stamp, then by the id: the same answer on every client, whatever came first.
local function newer(a, b)
	if a.time ~= b.time then return a.time > b.time end
	return a.id < b.id
end

local function each(fn)
	local t = now()
	for id, rec in pairs(store():Records(Share.SET)) do
		if type(rec) == "table" and rec.del == nil and not Share.Expired(rec, t) then
			local char, house = Share.Parts(id)
			if char then fn(char, house, rec) end
		end
	end
end

-- Who left counts no more at once: the engine takes the record away with a later sweep.
local function counts(char)
	return not AH.Hidden(char) and (char == me() or not store():RosterReady() or store():MemberByGUID(char) ~= nil)
end

function Share:Newest(house)
	if not here() then return nil end
	local best
	each(function(char, h, rec)
		if h == house and (best == nil or newer(rec, best)) and counts(char) then best = rec end
	end)
	if not best then return nil end
	local out, char = Share.Read(best.c), Share.Parts(best.id)
	local member = store():MemberByGUID(char)
	out.id, out.by, out.house, out.time = best.id, char, house, best.time
	out.name, out.own = member and member.name or nil, char == me()
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The own claims
---------------------------------------------------------------------------------------------------------------------
local function refuse(why)
	state.stats.refused[why] = (state.stats.refused[why] or 0) + 1
	return false, why
end

-- May the own scan of a house be claimed now? The scan, or nil and why; for "recent" also the seconds that are left.
local function due(house)
	if not AH.Enabled() then return nil, "off" end
	if demo() then return nil, "demo" end
	local key = current()
	if not key or not Share.Enabled() then return nil, "guild" end
	local guid, realm = me(), compat().Player.RealmKey()
	if not guid then return nil, "player" end
	local scan = HOUSE[house] and AH.Get(realm, house, "mine")
	if not scan or scan.by ~= guid then return nil, "none" end
	if ns.GuildKey.NormalizeRealm(realm) ~= (ns.GuildKey.Split(key)) then return nil, "realm" end
	local t = now()
	if scan.at > t or t - scan.at > Share.LATE then return nil, "late" end
	local held = store():Get(Share.SET, guid .. ":" .. house)
	local claim = held and not held.del and Share.Read(held.c)
	if claim and claim.at >= scan.at then return nil, "same" end
	local newest = Share:Newest(house)
	if newest and not newest.own and newest.at >= scan.at then return nil, "newer" end
	local left = claim and Share.GAP - (t - (held.time or 0)) or 0
	if left > 0 then return nil, "recent", left end
	return scan
end

-- In a job: the board, its fingerprint, and the record. What changed meanwhile (another scan, another guild) is looked at again.
local function make(house, scan, yield)
	local board, n = Share.Board(scan.blob, yield)
	if not board then return refuse(n) end
	local digest = ns.Hash.SHA256(board, yield)
	if not digest then return refuse("hash") end
	local still, why = due(house)
	if still ~= scan then return refuse(why or "changed") end
	local rec, no = store():Put(Share.SET, me() .. ":" .. house, { c = Share.Write({ at = scan.at, n = n,
		rows = scan.rows, bytes = #board, hash = ns.Engine.Bytes.ToText(digest:sub(1, 9)) }) })
	if not rec then return refuse(no or "set") end
	state.stats.announced = state.stats.announced + 1
	return true
end

function Share:Announce(house)
	local scan, why, left = due(house)
	if why == "recent" then schedule("announce " .. house, left + 1, function() Share:Announce(house) end) end
	if not scan then return refuse(why) end
	-- a job that an error ended does not keep the house busy for the session
	local t = compat().Now()
	if state.making[house] and t - state.making[house] < Share.STUCK then return refuse("busy") end
	local mine = state
	mine.making[house] = t
	local function again()
		mine.making[house] = nil
		if state == mine then schedule("announce " .. house, Share.RETRY, function() Share:Announce(house) end) end
	end
	local how = ns.Executor:Run("write", "auction house claim", function(yield)
		if state ~= mine then return end
		local ok = make(house, scan, yield)
		mine.making[house] = nil
		if ok and state == mine then Share:Later() end
	end, { onDrop = again })
	if how == "paused" then again() end
	return true
end

-- What another character of this player, or this one, claimed of a house, when a newer claim of it is here (SPEC-32 §9).
function Share:Retire()
	if not here() or not me() then return 0 end
	local old, newest = {}, {}
	for _, house in ipairs(AH.HOUSES) do newest[house] = Share:Newest(house) end
	each(function(char, house, rec)
		local best = newest[house]
		if best and best.id ~= rec.id and best.time > rec.time and store():SameAccount(me(), char) then old[#old + 1] = rec.id end
	end)
	sort(old)
	local n = 0
	for _, id in ipairs(old) do if store():Put(Share.SET, id, { del = true }) then n = n + 1 end end
	state.stats.retired = state.stats.retired + n
	return n
end

-- At the next quiet moment: after a pause that differs from client to client, and never in a fight or an instance.
function Share:Later(seconds)
	if state.timers.retire then return end
	local from, to = Share.QUIET[1], Share.QUIET[2]
	schedule("retire", seconds or from + (to - from) * math.random(), function()
		if compat().InCombat() or compat().InInstance() then return Share:Later(Share.RETRY) end
		Share:Retire()
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Events and /accord debug
---------------------------------------------------------------------------------------------------------------------
function Share:OnScan()
	local s = AH.Scan:State()
	if s.phase == "done" and s.house then self:Announce(s.house) end
end

function Share:OnStore(set, id, origin)
	if set ~= Share.SET then return end
	local rec = store():Get(set, id)
	if rec and not rec.del and type(rec.time) == "number" then
		local last = state.last[id]
		if not last or last.time ~= rec.time then state.last[id] = { time = rec.time, at = now() } end
		if origin == "remote" then self:Later() end
	end
	if ns.Bus then ns.Bus:Emit("AH_CLAIMS") end
end

function Share:OnHello()
	if state.greeted then return end
	state.greeted = true
	schedule("first", Share.FIRST, function()
		for _, house in ipairs(AH.HOUSES) do Share:Announce(house) end
	end)
	self:Later()
end

function Share:Reset() reset() end

-- Numbers only, never a name, a realm or a price.
function Share:DebugLines()
	local s, held, own, why = state.stats, 0, 0, {}
	if here() then each(function(char) held = held + 1 if char == me() then own = own + 1 end end) end
	for k, n in pairs(s.refused) do why[#why + 1] = k .. " " .. n end
	sort(why)
	return { ("Auction house claims: %d held, %d of this character; announced %d, taken back %d%s"):format(held, own, s.announced, s.retired,
		#why > 0 and "; not announced: " .. table.concat(why, ", ") or "") }
end

if ns.addon and ns.OnEnable then
	ns.OnEnable(function()
		if not AH.Enabled() or not ns.Bus then return end
		ns.Bus:On("AH_SCAN", function() Share:OnScan() end)
		ns.Bus:On("STORE_CHANGED", function(set, id, origin) Share:OnStore(set, id, origin) end)
		ns.Bus:On("SYNC_HELLO", function(sent) if sent then Share:OnHello() end end)
		ns.Bus:On("GUILD_CHANGED", function() reset() end)
		if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Auction house claims", function() return Share:DebugLines() end) end
	end)
end
