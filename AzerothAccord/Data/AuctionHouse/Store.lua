-- AH (Data/AuctionHouse/Store.lua): the saved data of the Auction house page, on this computer (M35.2; SPEC-32 §6, ADR 0055,
-- requirements AH-08, AH-09, AH-13, AH-14). Lua 5.1. Local storage only: nothing here reads the game's auction house, shares
-- anything or draws a page (those are M35.3 and the steps after it).
--
-- Config.db.account.ahouse = { v = 1,
--     scans = { ["<realm key>"] = { alliance|neutral|horde = { mine = Scan, guild = Scan } } },
--     fav = { [itemID] = true }, hide = { ["<GUID of an author>"] = server time it was hidden },
--     lane = { [minute of the server time] = bytes that AH.Lane sent in it } }     the last hour only (ENG-N12), over a /reload too
-- Scan = { src = "mine" | "guild", at = server time of the scan, by = GUID of the scanner, who = its name, rows = rows read,
--     skipped = rows with no item, n = items in the blob, left = items over MAX_ITEMS that were left out, cut = which rule cut
--     a board (1 to 3, a "guild" board only), hash = the fingerprint of its claim (a "guild" board only), blob = the text below }
--
-- The blob is one text, not a table of tables (memory and load time, SPEC-32 §6.3): the entries sorted by item id, joined with
-- ";"; an entry is `gap,price,qty,lq` with the four numbers in base 36 (0-9a-z): gap = the item id less the previous id (the
-- first one is the id itself), price = copper per unit (0 = no buyout among the rows), qty = how many are for sale, lq =
-- level x 10 + quality. Nothing in it needs an escape in a Lua string, so the saved file is a plain literal. The same items in
-- any order give the same blob.
--
-- No seller, bidder or buyer name is ever in an entry (AH-08): an entry has no place for one.
--
--   AH.Enabled()                              the switch `auctionhouse` (Core/Features.lua, needs `econ`) is on
--   AH.Encode(items) -> blob, { n, left, bad }   items = { { id =, p =, q =, l =, ql = }, ... } in any order
--   AH.EncodeMap(map [, yield]) -> blob, { n, left }   map = { [id] = { p, q, l, ql } }, every field in its range already;
--                                             yield (of an Executor job) is called every SLICE entries
--   AH.Each(blob, fn [, yield]) -> n | nil, why      the strict reader of a blob: fn(id, price, qty, lq) for each entry, nothing kept
--                                             (fn may be nil); some entries may have been given before a damage is found
--   AH.Decode(blob [, yield]) -> ids, prices, qtys, lqs, n | nil, why      the same as four parallel arrays
--   AH.B36(n) -> text, AH.From36(text) -> n     a whole number from 0 up in base 36, at most 9 characters
--   AH.Put(realm, house, src, meta, items) -> true, scan | false, why       a scan read on this computer ("mine")
--   AH.PutMap(realm, house, src, meta, map [, yield]) -> the same           the same, from the map of AH.Scan (M35.3)
--   AH.PutBlob(realm, house, src, meta, blob) -> true, scan | false, why    a blob received from the guild ("guild")
--   AH.PutRead(realm, house, src, meta, blob, n) -> the same                a blob that AH.Each has read already, of n entries. With
--                                             meta.hash (a board of a claim) it takes the place of any other: the claims say which is newer
--   AH.Drop(realm, house, src)                  a scan that is wrong goes, and is counted as damaged
--   AH.Get(realm, house, src) -> Scan | nil     the saved table itself: read it, never change it
--   AH.Newest(realm, house) -> Scan, src | nil  the newer of the two sources ("mine" when equal)
--   AH.Open(realm, house, src) -> ids, prices, qtys, lqs, n, Scan | nil, why     decodes; a damaged blob is dropped and counted
--   AH.List() -> { { realm, house, src, scan }, ... }       every scan held, in a fixed order
--   AH.Prune() -> { aged, damaged, ceiling }    what the login drops: older than KEEP, damaged, over MAX_BYTES
--   AH.Bytes(), AH.Items()                      what the blobs weigh, how many items they hold
--   AH.Fav(item), AH.SetFav(item, on), AH.FavList(), AH.FavCount()           Accord's own favourites (never shared)
--   AH.Hidden(guid), AH.Hide(guid, on), AH.HiddenList()                      authors hidden on this computer
--   AH.Clear() -> scans, favourites             "Delete my auction scans": every scan and every favourite; the hidden authors stay.
--                                              Bus: AH_CLEARED. Work in progress goes on, and what it brings afterwards is kept
--   AH.stats = { aged, damaged, ceiling }       counted since the login, for /accord debug
local ADDON_NAME, ns = ...
ns = ns or {}
local AH = {}
ns.AH, ns.modules = AH, ns.modules or {}
ns.modules.AH = AH

local type, pairs, ipairs, next, floor, huge = type, pairs, ipairs, next, math.floor, math.huge
local concat, sort = table.concat, table.sort
local sfind, ssub, tonumber = string.find, string.sub, tonumber

AH.VERSION = 1
AH.HOUSES = { "alliance", "neutral", "horde" }
AH.SOURCES = { "mine", "guild" }
AH.DAY = 86400
AH.KEEP = 14                -- days: an older scan is dropped at login
AH.STALE = 2                -- days: rows are dimmed after this (the page, M35.6)
AH.MAX_ITEMS = 20000        -- items kept of one scan; over it the highest price x quantity stay
AH.MAX_BYTES = 1800000      -- the blobs of the whole account; over it the oldest scan goes, whole
AH.SLICE = 100             -- entries encoded between two looks at the frame's time (M35.3)
AH.MAX_FAV = 500
AH.MAX_HIDDEN = 50
AH.MAX_ID = 2000000         -- the limits of a field (SPEC-32 §7.5)
AH.MAX_PRICE = 9999999999   -- copper: the game's gold limit
AH.MAX_QTY = 999999
AH.MAX_LEVEL = 120
AH.MAX_QUALITY = 9

local HOUSE, SOURCE = {}, {}
for _, h in ipairs(AH.HOUSES) do HOUSE[h] = true end
for _, s in ipairs(AH.SOURCES) do SOURCE[s] = true end
local SRC_RANK = { guild = 1, mine = 2 }          -- on equal times the received board goes first

AH.stats = { aged = 0, damaged = 0, ceiling = 0 }
local stats = AH.stats

local function now() return ns.Compat.ServerTime() end
function AH.Enabled() return ns.Features ~= nil and ns.Features.On("auctionhouse") end

local function isint(x, lo, hi) return type(x) == "number" and x >= lo and x <= hi and floor(x) == x end

---------------------------------------------------------------------------------------------------------------------
-- Base 36
---------------------------------------------------------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local DIGIT = {}
for i = 1, 36 do DIGIT[i - 1] = ssub(DIGITS, i, i) end

-- n: an integer from 0 up; "0".."z", "10"...
local function b36(n)
	if n < 36 then return DIGIT[n] end
	local t, i = {}, 0
	while n > 0 do
		local d = n % 36
		i = i + 1
		t[i] = DIGIT[d]
		n = (n - d) / 36
	end
	for a = 1, floor(i / 2) do t[a], t[i + 1 - a] = t[i + 1 - a], t[a] end
	return concat(t)
end

-- The six characters that fit in the 32 bits of an `unsigned long` of the C library (the Windows one): `tonumber(s, 36)` is
-- not trusted beyond them. A token of up to 9 characters (36^9 is under 2^53): the low six by tonumber, the rest above them.
local LOW, LOWN = 6, 2176782336     -- 36^6
local function from36(s)
	local len = #s
	if len <= LOW then return tonumber(s, 36) end
	return tonumber(ssub(s, 1, len - LOW), 36) * LOWN + tonumber(ssub(s, len - LOW + 1), 36)
end
AH.B36, AH.From36 = b36, from36

---------------------------------------------------------------------------------------------------------------------
-- Encode
---------------------------------------------------------------------------------------------------------------------
-- The same item twice in the input (a caller's mistake, not a thing a scan does) is one entry whatever the order: the lowest
-- price that is a price, the sum of the quantities, the highest level and quality.
local function merge(m, id, p, q, l, ql)
	local e = m[id]
	if not e then m[id] = { p, q, l, ql } return end
	if e[1] == 0 or (p ~= 0 and p < e[1]) then e[1] = p end
	e[2] = e[2] + q
	if e[2] > AH.MAX_QTY then e[2] = AH.MAX_QTY end
	if l > e[3] then e[3] = l end
	if ql > e[4] then e[4] = ql end
end

-- items: { { id =, p = copper per unit (0: no buyout), q =, l = level (0 when missing), ql = quality (0 when missing) }, ... }.
-- An entry with a field out of its range is skipped and counted in `bad`. Over MAX_ITEMS the entries of the highest p x q
-- stay (ties: the lower id), `left` says how many did not.
-- Returns the blob and { n = entries in it, left = items over the cap, bad = entries refused }.
function AH.Encode(items)
	local m, bad = {}, 0
	if type(items) == "table" then
		for _, e in ipairs(items) do
			local id, p, q, l, ql = nil, nil, nil, nil, nil
			if type(e) == "table" then id, p, q, l, ql = e.id, e.p, e.q, e.l or 0, e.ql or 0 end
			if isint(id, 1, AH.MAX_ID) and isint(p, 0, AH.MAX_PRICE) and isint(q, 1, AH.MAX_QTY)
				and isint(l, 0, AH.MAX_LEVEL) and isint(ql, 0, AH.MAX_QUALITY) then
				merge(m, id, p, q, l, ql)
			else
				bad = bad + 1
			end
		end
	end
	local blob, info = AH.EncodeMap(m)
	info.bad = bad
	return blob, info
end

-- The same from { [id] = { p, q, l, ql } }: what a scan has gathered is written without a second copy of it.
function AH.EncodeMap(m, yield)
	local slice = AH.SLICE
	local ids, n = {}, 0
	for id in pairs(m) do n = n + 1 ids[n] = id end
	sort(ids)
	local left = 0
	if n > AH.MAX_ITEMS then
		-- the numbers alone are sorted (a comparison function over a whole house is too long for a frame): `cut` is the lowest
		-- value that stays, `room` how many entries of exactly that value do, the lower ids first
		local values = {}
		for i = 1, n do
			if yield and i % slice == 0 then yield() end
			values[i] = m[ids[i]][1] * m[ids[i]][2]
		end
		sort(values)
		left = n - AH.MAX_ITEMS
		local cut, room = values[left + 1], 0
		for i = left + 1, n do
			if values[i] ~= cut then break end
			room = room + 1
		end
		local kept, k = {}, 0
		for i = 1, n do
			if yield and i % slice == 0 then yield() end
			local value = m[ids[i]][1] * m[ids[i]][2]
			if value > cut or (value == cut and room > 0) then
				if value == cut then room = room - 1 end
				k = k + 1
				kept[k] = ids[i]
			end
		end
		ids, n = kept, k
	end
	local parts, prev = {}, 0
	for i = 1, n do
		if yield and i % slice == 0 then yield() end
		local id = ids[i]
		local e = m[id]
		parts[i] = b36(id - prev) .. "," .. b36(e[1]) .. "," .. b36(e[2]) .. "," .. b36(e[3] * 10 + e[4])
		prev = id
	end
	if yield then yield() end
	return concat(parts, ";"), { n = n, left = left }
end

---------------------------------------------------------------------------------------------------------------------
-- Decode
---------------------------------------------------------------------------------------------------------------------
local ENTRY = "^([0-9a-z]+),([0-9a-z]+),([0-9a-z]+),([0-9a-z]+)()"
local MAXLEN = 9

-- The strict reader: any text that is not exactly what Encode writes is refused whole, with the reason ("type", "format",
-- "length", "order", "range", "size"). It keeps nothing: what is done with an entry is fn's.
-- `yield` (of an Executor job) is called every SLICE entries.
function AH.Each(blob, fn, yield)
	if type(blob) ~= "string" then return nil, "type" end
	local len, n = #blob, 0
	if len == 0 then return 0 end
	local max_items, max_id, max_price, max_qty, max_lq = AH.MAX_ITEMS, AH.MAX_ID, AH.MAX_PRICE, AH.MAX_QTY,
		AH.MAX_LEVEL * 10 + AH.MAX_QUALITY
	local pos, id, slice = 1, 0, AH.SLICE
	while true do
		local from, _, g, p, q, lq, nextpos = sfind(blob, ENTRY, pos)
		if not from then return nil, "format" end
		if #g > MAXLEN or #p > MAXLEN or #q > MAXLEN or #lq > MAXLEN then return nil, "length" end
		local gap = from36(g)
		if gap < 1 then return nil, "order" end
		id = id + gap
		if id > max_id then return nil, "range" end
		local price, qty, l = from36(p), from36(q), from36(lq)
		if price > max_price or qty < 1 or qty > max_qty or l > max_lq then return nil, "range" end
		n = n + 1
		if n > max_items then return nil, "size" end
		if fn then fn(id, price, qty, l) end
		if yield and n % slice == 0 then yield() end
		if nextpos > len then break end
		if sfind(blob, "^;", nextpos) == nil then return nil, "format" end
		pos = nextpos + 1
		if pos > len then return nil, "format" end      -- a ";" with nothing after it
	end
	return n
end

-- Four parallel arrays and the count; the arrays are the cost of the open page only.
function AH.Decode(blob, yield)
	local ids, prices, qtys, lqs, k = {}, {}, {}, {}, 0
	local n, why = AH.Each(blob, function(id, price, qty, lq)
		k = k + 1
		ids[k], prices[k], qtys[k], lqs[k] = id, price, qty, lq
	end, yield)
	if not n then return nil, why end
	return ids, prices, qtys, lqs, n
end

-- The cheap test of the login: a text, with as many entries as `n` says (the ";" counted in C: about 1.5 ms for a scan at the cap;
-- the alphabet and every number are checked by Decode, when the page opens the scan, because a look at each character costs 7 ms).
local function looksRight(blob, n)
	if type(blob) ~= "string" then return false end
	if blob == "" then return n == 0 end
	local semi, pos = 0, 1
	while true do
		local at = sfind(blob, ";", pos, true)
		if not at then break end
		semi, pos = semi + 1, at + 1
	end
	return semi + 1 == n
end

---------------------------------------------------------------------------------------------------------------------
-- The saved table
---------------------------------------------------------------------------------------------------------------------
-- nil when there is no account table yet, or when the table was written by a newer version of the addon (it is left as it is).
local function root(create)
	local account = ns.Config and ns.Config.db and ns.Config.db.account
	if not account then return nil end
	local r = account.ahouse
	if type(r) ~= "table" then
		if not create then return nil end
		r = {}
		account.ahouse = r
	end
	if type(r.v) == "number" and r.v > AH.VERSION then return nil end
	if type(r.scans) ~= "table" or type(r.fav) ~= "table" or type(r.hide) ~= "table" or type(r.v) ~= "number" then
		if not create then return nil end
		if type(r.scans) ~= "table" then r.scans = {} end
		if type(r.fav) ~= "table" then r.fav = {} end
		if type(r.hide) ~= "table" then r.hide = {} end
		r.v = AH.VERSION
	end
	return r
end

local function goodRealm(realm) return type(realm) == "string" and realm ~= "" and #realm <= 80 end

local function validScan(s, src)
	return type(s) == "table" and s.src == src and type(s.at) == "number" and s.at >= 0 and isint(s.n, 0, AH.MAX_ITEMS)
		and type(s.blob) == "string" and looksRight(s.blob, s.n)
end

local function drop(r, realm, house, src)
	local h = r.scans[realm] and r.scans[realm][house]
	if not h then return end
	h[src] = nil
	if next(h) == nil then
		r.scans[realm][house] = nil
		if next(r.scans[realm]) == nil then r.scans[realm] = nil end
	end
end

local function each(r, fn)
	for realm, houses in pairs(r.scans) do
		if type(houses) == "table" then
			for house, sources in pairs(houses) do
				if type(sources) == "table" then
					for src, scan in pairs(sources) do fn(realm, house, src, scan) end
				end
			end
		end
	end
end

-- Every scan held, in a fixed order: the oldest first, the received board before the own scan of the same time, then by name.
local function listed(r)
	local list = {}
	each(r, function(realm, house, src, scan)
		if type(realm) == "string" and HOUSE[house] and SOURCE[src] and type(scan) == "table" then
			list[#list + 1] = { realm = realm, house = house, src = src, scan = scan, at = type(scan.at) == "number" and scan.at or 0 }
		end
	end)
	sort(list, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		if a.src ~= b.src then return SRC_RANK[a.src] < SRC_RANK[b.src] end
		if a.realm ~= b.realm then return a.realm < b.realm end
		return a.house < b.house
	end)
	return list
end

local function bytes(scan) return type(scan.blob) == "string" and #scan.blob or 0 end

-- Over MAX_BYTES the oldest scan goes, whole, until it fits (never half of one). The number dropped.
local function enforce(r)
	local list, total = listed(r), 0
	for _, e in ipairs(list) do total = total + bytes(e.scan) end
	local dropped, i = 0, 1
	while total > AH.MAX_BYTES and list[i] do
		local e = list[i]
		total = total - bytes(e.scan)
		drop(r, e.realm, e.house, e.src)
		dropped, i = dropped + 1, i + 1
	end
	stats.ceiling = stats.ceiling + dropped
	return dropped
end

---------------------------------------------------------------------------------------------------------------------
-- Scans
---------------------------------------------------------------------------------------------------------------------
local function metaOk(meta)
	if type(meta) ~= "table" or not isint(meta.at, 0, huge) then return false end
	for _, k in ipairs({ "rows", "skipped", "left" }) do
		if meta[k] ~= nil and not isint(meta[k], 0, huge) then return false end
	end
	if meta.cut ~= nil and not isint(meta.cut, 1, 3) then return false end
	if meta.hash ~= nil and (type(meta.hash) ~= "string" or #meta.hash ~= 12) then return false end
	for _, k in ipairs({ "by", "who" }) do
		if meta[k] ~= nil and (type(meta[k]) ~= "string" or #meta[k] > 64) then return false end
	end
	return true
end

local function put(realm, house, src, meta, blob, n, left)
	if not AH.Enabled() then return false, "off" end
	if not goodRealm(realm) then return false, "realm" end
	if not HOUSE[house] then return false, "house" end
	if not SOURCE[src] then return false, "src" end
	if not metaOk(meta) then return false, "meta" end
	local r = root(true)
	if not r then return false, "root" end
	local held = r.scans[realm] and r.scans[realm][house] and r.scans[realm][house][src]
	if not meta.hash and validScan(held, src) and held.at > meta.at then return false, "older" end
	if type(r.scans[realm]) ~= "table" then r.scans[realm] = {} end
	if type(r.scans[realm][house]) ~= "table" then r.scans[realm][house] = {} end
	local scan = { src = src, at = meta.at, by = meta.by, who = ns.Compat.SavedName(meta.who), rows = meta.rows or 0, skipped = meta.skipped or 0,
		n = n, left = left or meta.left or 0, cut = meta.cut, hash = meta.hash, blob = blob }
	r.scans[realm][house][src] = scan
	enforce(r)
	if r.scans[realm] == nil or r.scans[realm][house] == nil or r.scans[realm][house][src] ~= scan then return false, "ceiling" end
	return true, scan
end

-- A scan read on this computer: the items are encoded and kept (the cap and the ceiling apply).
function AH.Put(realm, house, src, meta, items)
	if not AH.Enabled() then return false, "off" end
	local blob, info = AH.Encode(items)
	return put(realm, house, src, meta, blob, info.n, info.left)
end

-- The same from the map that AH.Scan gathers, in slices of the Executor.
function AH.PutMap(realm, house, src, meta, map, yield)
	if not AH.Enabled() then return false, "off" end
	local blob, info = AH.EncodeMap(map, yield)
	return put(realm, house, src, meta, blob, info.n, info.left)
end

-- A blob that came from outside: it is read whole, and kept only if all of it is right.
function AH.PutBlob(realm, house, src, meta, blob)
	if not AH.Enabled() then return false, "off" end
	local n = AH.Each(blob)
	if not n then return false, "damaged" end
	return put(realm, house, src, meta, blob, n, 0)
end

-- One that was read in slices (AH.Lane, AH.Share).
function AH.PutRead(realm, house, src, meta, blob, n) return put(realm, house, src, meta, blob, n, 0) end

function AH.Drop(realm, house, src)
	local r = AH.Enabled() and root(false)
	if not r then return end
	drop(r, realm, house, src)
	stats.damaged = stats.damaged + 1
end

-- What the lane sent in each minute of the last hour, or nil when the table is not ours to write.
function AH.LaneLog()
	local r = AH.Enabled() and root(true)
	if not r then return nil end
	if type(r.lane) ~= "table" then r.lane = {} end
	return r.lane
end

function AH.Get(realm, house, src)
	if not AH.Enabled() then return nil end
	local r = root(false)
	local s = r and type(r.scans[realm]) == "table" and type(r.scans[realm][house]) == "table" and r.scans[realm][house][src]
	if type(s) == "table" and type(s.blob) == "string" then return s end
	return nil
end

function AH.Newest(realm, house)
	local a, b = AH.Get(realm, house, "mine"), AH.Get(realm, house, "guild")
	if a and b then
		if type(b.at) == "number" and type(a.at) == "number" and b.at > a.at then return b, "guild" end
		return a, "mine"
	end
	if a then return a, "mine" end
	if b then return b, "guild" end
	return nil
end

-- The decoded scan, for the page. A blob that does not decode is dropped on the spot and counted: the page then says "no scan".
function AH.Open(realm, house, src)
	local s = AH.Get(realm, house, src)
	if not s then return nil, "none" end
	local ids, prices, qtys, lqs, n = AH.Decode(s.blob)
	if not ids or n ~= s.n then
		local r = root(false)
		if r then drop(r, realm, house, src) end
		stats.damaged = stats.damaged + 1
		return nil, "damaged"
	end
	return ids, prices, qtys, lqs, n, s
end

function AH.List()
	local r = AH.Enabled() and root(false)
	local out = {}
	if not r then return out end
	for i, e in ipairs(listed(r)) do out[i] = { realm = e.realm, house = e.house, src = e.src, scan = e.scan } end
	return out
end

function AH.Bytes()
	local r, total = AH.Enabled() and root(false), 0
	if not r then return 0 end
	each(r, function(_, _, _, scan) if type(scan) == "table" then total = total + bytes(scan) end end)
	return total
end

function AH.Items()
	local r, total = AH.Enabled() and root(false), 0
	if not r then return 0 end
	each(r, function(_, _, _, scan) if type(scan) == "table" and type(scan.n) == "number" then total = total + scan.n end end)
	return total
end

---------------------------------------------------------------------------------------------------------------------
-- The login
---------------------------------------------------------------------------------------------------------------------
-- A list that a hand-edited file made invalid or too long: the wrong keys go, and of the rest the lowest keys stay.
local function trim(map, max, valid)
	local keys = {}
	for k, v in pairs(map) do
		if valid(k, v) then keys[#keys + 1] = k else map[k] = nil end
	end
	sort(keys)
	for i = max + 1, #keys do map[keys[i]] = nil end
end

-- Drops what is older than KEEP days, what is damaged (the cheap test), then the oldest scans over MAX_BYTES. A table written by
-- a newer version of the addon is not touched.
function AH.Prune()
	local out = { aged = 0, damaged = 0, ceiling = 0 }
	if not AH.Enabled() then return out end
	local r = root(false)
	if not r then return out end
	local limit = now() - AH.KEEP * AH.DAY
	for realm, houses in pairs(r.scans) do
		if type(realm) ~= "string" or type(houses) ~= "table" then
			r.scans[realm] = nil
			out.damaged = out.damaged + 1
		else
			for house, sources in pairs(houses) do
				if not HOUSE[house] or type(sources) ~= "table" then
					houses[house] = nil
					out.damaged = out.damaged + 1
				else
					for src, scan in pairs(sources) do
						if not SOURCE[src] or not validScan(scan, src) then
							sources[src] = nil
							out.damaged = out.damaged + 1
						elseif scan.at < limit then
							sources[src] = nil
							out.aged = out.aged + 1
						end
					end
					if next(sources) == nil then houses[house] = nil end
				end
			end
			if next(houses) == nil then r.scans[realm] = nil end
		end
	end
	trim(r.fav, AH.MAX_FAV, function(k, v) return isint(k, 1, AH.MAX_ID) and v == true end)
	trim(r.hide, AH.MAX_HIDDEN, function(k, v) return type(k) == "string" and k ~= "" and #k <= 64 and type(v) == "number" end)
	out.ceiling = enforce(r)
	stats.aged, stats.damaged = stats.aged + out.aged, stats.damaged + out.damaged
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Favourites and hidden authors (this computer only, never shared)
---------------------------------------------------------------------------------------------------------------------
function AH.Fav(item)
	local r = AH.Enabled() and root(false) or nil
	return r ~= nil and r.fav[item] == true
end

function AH.FavCount()
	local r = AH.Enabled() and root(false)
	if not r then return 0 end
	local n = 0
	for _ in pairs(r.fav) do n = n + 1 end
	return n
end

function AH.FavList()
	local r, list = AH.Enabled() and root(false), {}
	if not r then return list end
	for item in pairs(r.fav) do list[#list + 1] = item end
	sort(list)
	return list
end

-- true | false, "off" | "item" | "full" (MAX_FAV: the player removes one first)
function AH.SetFav(item, on)
	if not AH.Enabled() then return false, "off" end
	if not isint(item, 1, AH.MAX_ID) then return false, "item" end
	if on == false then
		local r = root(false)
		if r then r.fav[item] = nil end
		return true
	end
	local r = root(true)
	if not r then return false, "root" end
	if r.fav[item] ~= true and AH.FavCount() >= AH.MAX_FAV then return false, "full" end
	r.fav[item] = true
	return true
end

function AH.Hidden(guid)
	local r = AH.Enabled() and root(false) or nil
	return r ~= nil and r.hide[guid] ~= nil
end

function AH.HiddenList()
	local r, list = AH.Enabled() and root(false), {}
	if not r then return list end
	for guid in pairs(r.hide) do list[#list + 1] = guid end
	sort(list)
	return list
end

-- true | false, "off" | "guid" | "full" (MAX_HIDDEN)
function AH.Hide(guid, on)
	if not AH.Enabled() then return false, "off" end
	if type(guid) ~= "string" or guid == "" or #guid > 64 then return false, "guid" end
	if on == false then
		local r = root(false)
		if r then r.hide[guid] = nil end
		return true
	end
	local r = root(true)
	if not r then return false, "root" end
	if r.hide[guid] == nil then
		if #AH.HiddenList() >= AH.MAX_HIDDEN then return false, "full" end
		r.hide[guid] = now()
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Delete my auction scans
---------------------------------------------------------------------------------------------------------------------
-- Every scan (the own ones and the boards received) and the favourites leave this computer; the hidden authors stay (a choice,
-- not a scan). It works with the switch off too: what a player put there can always go. The numbers removed.
function AH.Clear()
	local account = ns.Config and ns.Config.db and ns.Config.db.account
	local r = account and type(account.ahouse) == "table" and account.ahouse
	if not r or (type(r.v) == "number" and r.v > AH.VERSION) then return 0, 0 end
	local scans, favs = 0, 0
	if type(r.scans) == "table" then
		each(r, function() scans = scans + 1 end)
		r.scans, r.namesBefore = {}, nil   -- and the copy of the authors' names (Data/SavedNames.lua)
	end
	if type(r.fav) == "table" then
		for _ in pairs(r.fav) do favs = favs + 1 end
		r.fav = {}
	end
	if ns.Bus then ns.Bus:Emit("AH_CLEARED") end      -- the page and the card let go of what they show
	return scans, favs
end

function AH.DebugLines()
	local r = root(false)
	local fav, hidden, scans = 0, 0, 0
	if r then
		for _ in pairs(r.fav) do fav = fav + 1 end
		for _ in pairs(r.hide) do hidden = hidden + 1 end
		each(r, function() scans = scans + 1 end)
	end
	return { ("Auction house: %d scan(s), %d item(s), %d of %d bytes; %d favourite(s), %d hidden author(s); dropped since the login: %d aged, %d damaged, %d over the ceiling"):format(
		scans, AH.Items(), AH.Bytes(), AH.MAX_BYTES, fav, hidden, stats.aged, stats.damaged, stats.ceiling) }
end

if ns.addon then
	ns.addon.AH = AH
	if ns.OnEnable then
		ns.OnEnable(function()
			if AH.Enabled() then
				AH.Prune()
				if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Auction house", function() return AH.DebugLines() end) end
			end
		end)
	end
end
