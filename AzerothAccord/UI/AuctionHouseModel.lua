-- AuctionHouseModel (UI/AuctionHouseModel.lua): the data of the Auction house page (M35.6; SPEC-32 §6.3, §11, AH-14, SPEC-10 Q427).
-- Lua 5.1. Nothing here draws, writes a saved table or asks the guild for anything: it reads what AH (Data/AuctionHouse/Store.lua),
-- AH.Share and AH.Lane hold, and keeps the open scan in a form small enough for the page.
--
-- Memory (Q427): the page takes at most 1.0 MB at the cap of 20,000 items, sorts included. Four arrays of numbers take 2.0 MB, so a
-- scan is not kept in tables of Lua but in texts of binary records: the SHEET has 13 bytes an item (id 3, price 5, quantity 3,
-- level and quality 2), in blocks of PER items; an ORDER (the rows of one sort) has 2 bytes an item. A sort keeps no key and no name:
-- it sorts short runs, keeps each as such an order and merges them, reading a key again when its turn comes.
--
-- A sort, or the reading of a scan, can take many frames: every long loop calls `yield()` (Core/Executor.lua), and stops when it
-- answers true (the page was closed, or wants something else).
--
--   Model.Load(blob, yield) -> sheet { n, blocks } | nil, why      "stopped" when yield said so, else the reason of AH.Each
--   Model.Row(sheet, i) -> id, price, qty, level, quality          i from 1 to sheet.n, in the order of the item ids
--   Model.Sort(sheet, key, desc, yield) -> order { n, blocks }, unnamed | nil     key "price", "level", "available" or "name";
--                                      items without the key (no buyout, level 0, a name not loaded) go last in both directions,
--                                      ties by item id; unnamed: how many had no name (nil for another key)
--   Model.At(order, i) -> the index in the sheet of the i-th row
--   Model.Passes(sheet, crit, i) -> whether the row passes the filters of quality, level and favourites (not search or category)
--   Model.View(sheet, order, kinds, crit, yield) -> shown, counts, missing, missingAll | nil     the rows of `order` that pass every
--                                      criterion, as an order (`order` itself when there is none); counts: { [kind] = rows } that
--                                      pass all but the category; missing/missingAll: rows of the category / of all whose name is
--                                      not loaded, counted while searching (missingAll) or when crit.names asks (M35.7).
--                                      crit = { accept = { [kind] = true }?, quality = { [q] = true }?, lo?, hi?,
--                                               fav = { [itemID] = true }?, query (lower case)?, names? }
--   Model.Outliers(sheet, blob, yield) -> { [index] = true }, n | nil     the rows of a board whose price is more than OUTLIER times
--                                      above or below the price of the same item in `blob`, the player's own scan (SPEC-32 §8)
--   Model.Realm(src) -> the realm a source is kept under          the own scan under the player's realm (AH.Scan), a board under
--                                      the guild's (AH.Lane); the two differ for a guest of a connected realm
--   Model.Sources(house) -> mine, guild            the scans held of a house: a board of a hidden author is left out, and the own
--                                      board of a scan that is held whole
--   Model.Newest(house) -> at, scan, src, claim                   the newest of the two and of the announced one
--   Model.Shown(house, pick) -> scan, src                         the source the page shows: `pick` when it is held, else the newest
--   Model.House() -> "alliance" | "neutral" | "horde"             the house the page opens on (SPEC-32 §11.1, Q409)
--   Model.Offer(house) -> claim | nil                             a newer shared scan than what is held ("Get it", §11.4)
--   Model.Estimate(bytes) -> KB, minutes
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.AuctionHouseModel, ns.modules = Model, ns.modules or {}
ns.modules.AuctionHouseModel = Model
if ns.addon then ns.addon.AuctionHouseModel = Model end

local ipairs, floor, ceil, max = ipairs, math.floor, math.ceil, math.max
local byte, char, concat, sort = string.byte, string.char, table.concat, table.sort

Model.REC = 13
Model.PER = 512           -- items of a block of a sheet
Model.ORDER_PER = 1024    -- rows of a block of an order
Model.RUN = 512           -- numbers sorted in one piece
Model.NAME_RUN = 96       -- names sorted in one piece (each comparison asks the client how the two names compare)
Model.STEP = 64           -- rows between two looks at the frame's time
Model.OUTLIER = 20
Model.OLD = 7             -- days: the line says "Old scan" (SPEC-32 §6.4; the rows are dimmed after AH.STALE)

local REC, PER, ORDER_PER = Model.REC, Model.PER, Model.ORDER_PER
local SPAN = 32768                      -- above every index of a sheet (AH.MAX_ITEMS is 20,000)
local MAXKEY = 17179869184              -- 2^34, above the highest price; MAXKEY x SPAN is far under 2^53
local NONE = MAXKEY + 1                 -- no key: last, whatever the direction

local function never() return false end

---------------------------------------------------------------------------------------------------------------------
-- The sheet
---------------------------------------------------------------------------------------------------------------------
function Model.Load(blob, yield)
	local AH = ns.AH
	yield = yield or never
	local blocks, buf, k, n, stopped = {}, {}, 0, 0, false
	local function add(id, price, qty, lq)
		if stopped then return end
		k, n = k + 1, n + 1
		buf[k] = char(floor(id / 65536), floor(id / 256) % 256, id % 256,
			floor(price / 4294967296), floor(price / 16777216) % 256, floor(price / 65536) % 256, floor(price / 256) % 256, price % 256,
			floor(qty / 65536), floor(qty / 256) % 256, qty % 256, floor(lq / 256), lq % 256)
		if k == PER then
			blocks[#blocks + 1] = concat(buf, "", 1, k)
			k = 0
		end
	end
	local read, why = AH.Each(blob, add, function()
		if yield() then stopped, blocks, buf = true, {}, {} end
	end)
	if stopped then return nil, "stopped" end
	if not read then return nil, why end
	if k > 0 then blocks[#blocks + 1] = concat(buf, "", 1, k) end
	return { n = n, blocks = blocks }
end

function Model.Row(sheet, i)
	local block = sheet.blocks[floor((i - 1) / PER) + 1]
	local at = (i - 1) % PER * REC
	local a, b, c, d, e, f, g, h, q1, q2, q3, l1, l2 = byte(block, at + 1, at + REC)
	local lq = l1 * 256 + l2
	return a * 65536 + b * 256 + c, d * 4294967296 + e * 16777216 + f * 65536 + g * 256 + h, q1 * 65536 + q2 * 256 + q3,
		floor(lq / 10), lq % 10
end
local row = Model.Row

---------------------------------------------------------------------------------------------------------------------
-- Orders
---------------------------------------------------------------------------------------------------------------------
local function pair(i) return char(floor(i / 256), i % 256) end

local function indexAt(text, i)
	local a, b = byte(text, 2 * i - 1, 2 * i)
	return a * 256 + b
end

function Model.At(order, i)
	return indexAt(order.blocks[floor((i - 1) / ORDER_PER) + 1], (i - 1) % ORDER_PER + 1)
end

-- An order written row by row.
local function writer()
	local blocks, buf, k, n = {}, {}, 0, 0
	local function add(i)
		k, n = k + 1, n + 1
		buf[k] = pair(i)
		if k == ORDER_PER then
			blocks[#blocks + 1] = concat(buf, "", 1, k)
			k = 0
		end
	end
	local function done()
		if k > 0 then blocks[#blocks + 1] = concat(buf, "", 1, k) end
		return { n = n, blocks = blocks }
	end
	return add, done
end

-- Merges sorted runs (texts of 2 bytes an index). head(i) is the key of index i, read when its turn comes; less(a, i, b, j)
-- compares the keys a and b of the indices i and j. A binary heap of the runs.
local function merge(runs, head, less, yield)
	local at, key, idx, heap, size = {}, {}, {}, {}, 0
	local function before(x, y) return less(key[x], idx[x], key[y], idx[y]) end
	local function down(pos)
		local r = heap[pos]
		while true do
			local child = pos * 2
			if child > size then break end
			if child < size and before(heap[child + 1], heap[child]) then child = child + 1 end
			if not before(heap[child], r) then break end
			heap[pos], pos = heap[child], child
		end
		heap[pos] = r
	end
	for r = 1, #runs do
		at[r] = 1
		idx[r] = indexAt(runs[r], 1)
		key[r] = head(idx[r])
		size = size + 1
		heap[size] = r
		if r % Model.STEP == 0 and yield() then return nil end
	end
	for pos = floor(size / 2), 1, -1 do down(pos) end
	if yield() then return nil end
	local add, done = writer()
	local out = 0
	while size > 0 do
		local r = heap[1]
		add(idx[r])
		at[r] = at[r] + 1
		if 2 * at[r] - 1 > #runs[r] then
			runs[r], key[r] = false, nil     -- the run is used up: its text can go
			heap[1] = heap[size]
			heap[size] = nil
			size = size - 1
		else
			idx[r] = indexAt(runs[r], at[r])
			key[r] = head(idx[r])
		end
		if size > 0 then down(1) end
		out = out + 1
		if out % Model.STEP == 0 and yield() then return nil end
	end
	return done()
end

local COLUMN = { price = 2, available = 3, level = 4 }

-- A sort by a number: the key and the index in one number, so that the client's own sort needs no function and ties keep the order
-- of the sheet.
local function sortNumbers(sheet, key, desc, yield)
	local column = COLUMN[key]
	local function number(i)
		local _, price, qty, level = row(sheet, i)
		local v = column == 2 and price or column == 3 and qty or level
		if v == 0 then v = NONE elseif desc then v = MAXKEY - v end
		return v * SPAN + i
	end
	local runs, run = {}, {}
	for from = 1, sheet.n, Model.RUN do
		local len = 0
		for i = from, from + Model.RUN - 1 do
			if i > sheet.n then break end
			len = len + 1
			run[len] = number(i)
			if len % Model.STEP == 0 and yield() then return nil end
		end
		for j = #run, len + 1, -1 do run[j] = nil end
		sort(run)
		local text = {}
		for j = 1, len do text[j] = pair(run[j] % SPAN) end
		runs[#runs + 1] = concat(text)
		if yield() then return nil end
	end
	run = nil
	return merge(runs, number, function(a, _, b) return a < b end, yield)
end

-- A sort by name, in the order of the game (Core/Normalize.lua), of the names the client holds now.
local function sortNames(sheet, desc, yield)
	local collate, name = ns.Normalize.Collate, ns.Compat.Item.Name
	local function head(i) return name((row(sheet, i))) or false end
	local function less(a, i, b, j)
		if a ~= b then
			if not a then return false end
			if not b then return true end
			local c = collate(a, b)
			if c ~= 0 then
				if desc then return c > 0 end
				return c < 0
			end
		end
		return i < j
	end
	local runs, unnamed = {}, 0
	local order, names = {}, {}
	for from = 1, sheet.n, Model.NAME_RUN do
		local len = 0
		for i = from, from + Model.NAME_RUN - 1 do
			if i > sheet.n then break end
			len = len + 1
			order[len] = i
			names[i] = head(i)
			if not names[i] then unnamed = unnamed + 1 end
		end
		if yield() then return nil end
		for j = #order, len + 1, -1 do order[j] = nil end
		sort(order, function(i, j) return less(names[i], i, names[j], j) end)
		local text = {}
		for j = 1, len do text[j] = pair(order[j]) end
		runs[#runs + 1] = concat(text)
		for i in pairs(names) do names[i] = nil end
		if yield() then return nil end
	end
	local out = merge(runs, head, less, yield)
	if not out then return nil end
	return out, unnamed
end

function Model.Sort(sheet, key, desc, yield)
	yield = yield or never
	if key == "name" then return sortNames(sheet, desc, yield) end
	if not COLUMN[key] then return nil end
	return sortNumbers(sheet, key, desc, yield)
end

---------------------------------------------------------------------------------------------------------------------
-- Filters, search and category (M35.7): one pass over the order of a sort, which gives the rows shown and the counts
---------------------------------------------------------------------------------------------------------------------
local function passes(crit, id, level, quality)
	if crit.quality and not crit.quality[quality] then return false end
	if crit.lo or crit.hi then
		if level == 0 or (crit.lo and level < crit.lo) or (crit.hi and level > crit.hi) then return false end
	end
	if crit.fav and not crit.fav[id] then return false end
	return true
end

function Model.Passes(sheet, crit, i)
	local id, _, _, level, quality = row(sheet, i)
	return passes(crit, id, level, quality), id
end

function Model.View(sheet, order, kinds, crit, yield)
	yield = yield or never
	local Tree, name, lower = ns.AHTree, ns.Compat.Item.Name, ns.Normalize.Lower
	local accept, query = crit.accept, crit.query
	local all = not (accept or crit.quality or crit.lo or crit.hi or crit.fav or query)
	local counts, missing, missingAll = {}, 0, 0
	local add, done
	if not all then add, done = writer() end
	local blocks, per = order.blocks, ORDER_PER
	for r = 1, order.n do
		local index = indexAt(blocks[floor((r - 1) / per) + 1], (r - 1) % per + 1)
		local id, _, _, level, quality = row(sheet, index)
		if passes(crit, id, level, quality) then
			local kind = Tree.Code(kinds, index)
			local here = not accept or accept[kind] == true
			local ok = true
			if query then
				local n = name(id)
				if not n then
					ok, missingAll = false, missingAll + 1
					if here then missing = missing + 1 end
				else
					ok = lower(n):find(query, 1, true) ~= nil
				end
			elseif crit.names and here and not name(id) then
				missing = missing + 1
			end
			if ok then
				counts[kind] = (counts[kind] or 0) + 1
				if here and add then add(index) end
			end
		end
		if r % Model.STEP == 0 and yield() then return nil end
	end
	return all and order or done(), counts, missing, missingAll
end

---------------------------------------------------------------------------------------------------------------------
-- The mark of a price that differs a lot (SPEC-32 §8)
---------------------------------------------------------------------------------------------------------------------
-- Both texts are in the order of the item ids, so they are read side by side and nothing else is kept.
function Model.Outliers(sheet, blob, yield)
	yield = yield or never
	local out, n, i, stopped = {}, 0, 1, false
	local id, price
	if sheet.n > 0 then id, price = row(sheet, 1) end
	ns.AH.Each(blob, function(other, p)
		if stopped then return end
		while id and id < other do
			i = i + 1
			if i <= sheet.n then id, price = row(sheet, i) else id = nil end
		end
		if id == other and price > 0 and p > 0 and (price > p * Model.OUTLIER or p > price * Model.OUTLIER) then
			out[i] = true
			n = n + 1
		end
	end, function()
		if yield() then stopped = true end
	end)
	if stopped then return nil end
	return out, n
end

---------------------------------------------------------------------------------------------------------------------
-- Houses and sources
---------------------------------------------------------------------------------------------------------------------
function Model.Realm(src)
	if src == "mine" then return ns.Compat.Player.RealmKey() end
	return ns.AH.Share.Realm()
end

function Model.Sources(house)
	local AH = ns.AH
	local own, shared = Model.Realm("mine"), Model.Realm("guild")
	local mine = own and AH.Get(own, house, "mine") or nil
	local guild = shared and AH.Get(shared, house, "guild") or nil
	if guild and guild.by then
		if AH.Hidden(guild.by) or mine and mine.at >= guild.at and guild.by == ns.Compat.Player.GUID() then guild = nil end
	end
	return mine, guild
end

function Model.Shown(house, pick)
	local mine, guild = Model.Sources(house)
	if pick == "guild" and guild then return guild, "guild" end
	if pick == "mine" and mine then return mine, "mine" end
	if mine and (not guild or mine.at >= guild.at) then return mine, "mine" end
	if guild then return guild, "guild" end
	return nil, nil
end

local function claimOf(house)
	local Share = ns.AH.Share
	return Share.Enabled() and Share:Newest(house) or nil
end

function Model.Newest(house)
	local scan, src = Model.Shown(house, nil)
	local claim = claimOf(house)
	local at = scan and scan.at
	if claim and (not at or claim.at > at) then at = claim.at end
	return at, scan, src, claim
end

function Model.House()
	local AH = ns.AH
	local open = AH.Scan and AH.Scan:House()
	if open then return open end
	local best, bestAt
	for _, house in ipairs(AH.HOUSES) do
		local mine = Model.Sources(house)
		if mine and (not bestAt or mine.at > bestAt) then best, bestAt = house, mine.at end
	end
	if best then return best end
	local faction = ns.Compat.Player.Faction()
	if faction == "Alliance" then return "alliance" end
	if faction == "Horde" then return "horde" end
	for _, house in ipairs(AH.HOUSES) do
		local at = Model.Newest(house)
		if at and (not bestAt or at > bestAt) then best, bestAt = house, at end
	end
	return best or "neutral"
end

function Model.Offer(house)
	local claim = claimOf(house)
	if not claim or ns.AH.Lane.Holds(house) then return nil end
	local scan = Model.Shown(house, nil)
	if scan and scan.at >= claim.at then return nil end
	return claim
end

function Model.Estimate(bytes)
	local Lane = ns.AH.Lane
	local seconds = Lane.Parts(bytes) * Lane.GAP.WHISPER + 10     -- and the question, the answer and the check
	return max(1, ceil(bytes / 1024)), max(1, ceil(seconds / 60))
end
