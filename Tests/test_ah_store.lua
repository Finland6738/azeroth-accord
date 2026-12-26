-- The storage of the Auction house page (M35.2; SPEC-32 §6, §14, AH-08, AH-09, AH-13, AH-14): the saved text of a scan, its encode
-- and decode, the caps, the ageing, the ceiling that drops whole scans, the favourites, the hidden authors and "Delete my
-- auction scans". Nothing here reads the game's auction house or shares anything (M35.3 and after).
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local REALM, DAY = "TestRealm", 86400
local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"

-- A generator of our own: the addon's code and the other tests share math.random, and these houses must be the same on every run.
local seed
local function reseed(n) seed = n end
local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n end
local function logrange(top) return math.floor(math.exp(rnd(1000) / 1000 * math.log(top))) end

-- A house like the real ones are expected to be: ids up to `maxid`, prices from 1 copper to 6,000 gold, small quantities, some
-- items with no buyout (price 0).
local function house(n, maxid)
	local items, used = {}, {}
	while #items < n do
		local id = 1 + rnd(maxid)
		if not used[id] then
			used[id] = true
			items[#items + 1] = { id = id, p = rnd(10) == 0 and 0 or logrange(6e7), q = 1 + logrange(300), l = rnd(121), ql = rnd(10) }
		end
	end
	return items
end

local function shuffled(items)
	local copy = {}
	for i, e in ipairs(items) do copy[i] = e end
	for i = #copy, 2, -1 do
		local j = 1 + rnd(i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function now() return GetServerTime() end

local function setup(features)
	return function(M) M.features = features or { econ = true, auctionhouse = true } end
end

-- The decoded arrays against the items they came from (sorted by id).
local function same(items, ids, prices, qtys, lqs, n)
	local sorted = {}
	for i, e in ipairs(items) do sorted[i] = e end
	table.sort(sorted, function(a, b) return a.id < b.id end)
	eq(n, #sorted)
	for i, e in ipairs(sorted) do
		if ids[i] ~= e.id or prices[i] ~= e.p or qtys[i] ~= e.q or lqs[i] ~= e.l * 10 + e.ql then
			fail(("entry %d: id %s/%s price %s/%s qty %s/%s lq %s/%s"):format(i, tostring(ids[i]), e.id, tostring(prices[i]), e.p,
				tostring(qtys[i]), e.q, tostring(lqs[i]), e.l * 10 + e.ql))
		end
	end
end

local function root() return A().Config.db.account.ahouse end

describe("the switch", function()
	before_boot(setup({ econ = true }))

	it("is off in the shipped code, and needs econ", function()
		eq(A().Features.auctionhouse, false, "off until M35.9")
		falsy(AH().Enabled())
		local f = A().Features
		f.auctionhouse = true
		truthy(f.On("auctionhouse"))
		f.econ = false
		falsy(f.On("auctionhouse"), "needs econ")
		f.econ = true
		eq(f.REQUIRES.auctionhouse[1], "econ")
	end)

	it("keeps nothing and creates nothing while it is off", function()
		local ok, why = AH().Put(REALM, "alliance", "mine", { at = now() }, { { id = 5, p = 1, q = 1 } })
		falsy(ok) eq(why, "off")
		ok, why = AH().PutBlob(REALM, "alliance", "guild", { at = now() }, "1,1,1,0")
		falsy(ok) eq(why, "off")
		ok, why = AH().SetFav(5, true)
		falsy(ok) eq(why, "off")
		ok, why = AH().Hide(BOB, true)
		falsy(ok) eq(why, "off")
		isNil(AH().Get(REALM, "alliance", "mine"))
		eq(AH().Bytes(), 0)
		eq(#AH().List(), 0)
		isNil(root(), "no table was made")
		local dropped = AH().Prune()
		eq(dropped.aged + dropped.damaged + dropped.ceiling, 0)
	end)

	it("lets the player delete what is there even with the switch off", function()
		A().Features.auctionhouse = true
		truthy(AH().Put(REALM, "horde", "mine", { at = now() }, { { id = 5, p = 1, q = 1 } }))
		truthy(AH().SetFav(5, true))
		A().Features.auctionhouse = false
		local scans, favs = AH().Clear()
		eq(scans, 1) eq(favs, 1)
		A().Features.auctionhouse = true
		eq(#AH().List(), 0)
	end)
end)

describe("the text of a scan", function()
	before_boot(setup())

	it("gives back what was put in: random houses, every field at its edges", function()
		reseed(7)
		for round = 1, 40 do
			local items = house(rnd(round < 5 and 3 or 3000), round % 2 == 0 and 60000 or 250000)
			if round % 5 == 0 then   -- the edges of every field
				items[#items + 1] = { id = 2000000, p = 9999999999, q = 999999, l = 120, ql = 9 }
				items[#items + 1] = { id = 1999999, p = 4294967296, q = 1, l = 0, ql = 0 }     -- over the 32 bits of the C library's unsigned long
				items[#items + 1] = { id = 1999998, p = 4294967295, q = 36, l = 1, ql = 1 }
				items[#items + 1] = { id = 1, p = 0, q = 1296, l = 60, ql = 5 }
			end
			local blob, info = AH().Encode(items)
			eq(info.n, #items) eq(info.left, 0) eq(info.bad, 0)
			local ids, prices, qtys, lqs, n = AH().Decode(blob)
			notNil(ids, "round " .. round)
			same(items, ids, prices, qtys, lqs, n)
		end
		local ids, _, _, _, n = AH().Decode("")
		notNil(ids) eq(n, 0, "an empty house is a valid scan")
		eq((AH().Encode({})), "")
	end)

	it("is the same text whatever the order of the entries", function()
		reseed(11)
		local items = house(2000, 250000)
		local first = AH().Encode(items)
		for _ = 1, 20 do eq(AH().Encode(shuffled(items)), first) end
		-- the same item twice is one entry, the same whichever comes first
		local twice = { { id = 9, p = 500, q = 3, l = 10, ql = 1 }, { id = 9, p = 300, q = 4, l = 12, ql = 2 }, { id = 9, p = 0, q = 1 } }
		local blob = AH().Encode(twice)
		eq(AH().Encode({ twice[3], twice[1], twice[2] }), blob)
		eq(AH().Encode({ twice[2], twice[3], twice[1] }), blob)
		local ids, prices, qtys, lqs = AH().Decode(blob)
		eq(#ids, 1) eq(prices[1], 300) eq(qtys[1], 8) eq(lqs[1], 122)
	end)

	it("keeps the entries written for the format: no escape, no name, no space", function()
		reseed(13)
		for _, maxid in ipairs({ 60000, 250000, 2000000 }) do
			local blob = AH().Encode(house(1500, maxid))
			falsy(blob:find("[^0-9a-z,;]"), "only 0-9 a-z , ;")
			eq(string.format("%q", blob), '"' .. blob .. '"', "a plain literal in the saved file")
		end
		-- an entry has four numbers and no place for a name: an owner in the input is not in the text
		local blob = AH().Encode({ { id = 5, p = 10, q = 2, l = 3, ql = 4, owner = "Seller-Realm", highBidder = "Buyer-Realm" } })
		eq(blob, "5,a,2,y")
	end)

	it("weighs 280 KB or less at 20,000 items, and what a real house is expected to weigh", function()
		reseed(17)
		for _, spec in ipairs({ { 2500, 60000 }, { 9000, 60000 }, { 9000, 250000 }, { 20000, 250000 } }) do
			local items = house(spec[1], spec[2])
			local blob = AH().Encode(items)
			local per = #blob / spec[1]
			assert(per <= 14, ("%d items, ids up to %d: %.2f bytes an entry"):format(spec[1], spec[2], per))
			assert(#blob <= 280000, #blob)
		end
		-- the worst text that is still valid: every number at the largest value, ids spread to the limit
		local worst = {}
		for i = 1, 20000 do worst[i] = { id = i * 100, p = 9999999999, q = 999999, l = 120, ql = 9 } end
		local blob = AH().Encode(worst)
		assert(#blob / 20000 <= 19.01, #blob / 20000)
	end)

	it("keeps the items of the highest price x quantity over the cap, and says how many it left out", function()
		A().AH.MAX_ITEMS = 100
		local items = {}
		for i = 1, 130 do items[i] = { id = i, p = 1000 + i * 10, q = 1, l = 0, ql = 0 } end
		items[131] = { id = 500, p = 1, q = 1 }                         -- the cheapest of all
		items[132] = { id = 501, p = 100, q = 50 }                      -- cheap, but a lot of it: 5,000
		local blob, info = AH().Encode(items)
		eq(info.n, 100) eq(info.left, 32)
		local ids = AH().Decode(blob)
		local kept = {}
		for _, id in ipairs(ids) do kept[id] = true end
		falsy(kept[500]) falsy(kept[1]) falsy(kept[31], "ids 1 to 31 are the 31 lowest values")
		truthy(kept[32])
		truthy(kept[130]) truthy(kept[501])
		-- a tie of the value goes to the lower id, whatever the order
		local ties = {}
		for i = 1, 120 do ties[i] = { id = i, p = 100, q = 2 } end
		eq(AH().Encode(shuffled(ties)), AH().Encode(ties))
		local tied = AH().Decode((AH().Encode(ties)))
		eq(tied[1], 1) eq(tied[100], 100)
	end)

	it("counts the entries that have a field out of its range", function()
		local blob, info = AH().Encode({
			{ id = 0, p = 1, q = 1 }, { id = 2000001, p = 1, q = 1 }, { id = 5, p = -1, q = 1 }, { id = 5, p = 1.5, q = 1 },
			{ id = 5, p = 1e10, q = 1 }, { id = 5, p = 1, q = 0 }, { id = 5, p = 1, q = 1000000 }, { id = 5, p = 1, q = 1, l = 121 },
			{ id = 5, p = 1, q = 1, ql = 10 }, { id = "5", p = 1, q = 1 }, "x", { id = 5, p = 0 / 0, q = 1 }, { id = 7, p = 1, q = 1 },
		})
		eq(info.n, 1) eq(info.bad, 12)
		eq(blob, "7,1,1,0")
	end)
end)

describe("a damaged text", function()
	before_boot(setup())

	local GOOD = "5,a,2,34;3,b,1,0;1z,1,9,11"

	it("is refused whole by the reader", function()
		local ids, _, _, _, n = AH().Decode(GOOD)
		notNil(ids) eq(n, 3) eq(ids[3], 79)
		local bad = {
			["upper case"] = "5,A,2,34", ["a space"] = "5,a,2, 34", ["a minus"] = "5,-a,2,34", ["three numbers"] = "5,a,2",
			["five numbers"] = "5,a,2,34,1", ["a tail"] = "5,a,2,34;", ["a lead"] = ";5,a,2,34", ["two separators"] = "5,a,2,34;;3,b,1,0",
			["a letter"] = "5,a,2,3!", ["an empty field"] = "5,,2,34", ["a gap of 0"] = "5,a,2,34;0,b,1,0",
			["an id over the limit"] = "zzzzz,1,1,0", ["a price over the limit"] = "1,zzzzzzzz,1,0", ["a quantity of 0"] = "1,1,0,0",
			["a quantity over the limit"] = "1,1,lfls,0", ["a level over 120"] = "1,1,1,xm",
			["a number of ten digits"] = "1,1,1,0000000000", ["only a space"] = " ",
		}
		for why, text in pairs(bad) do
			local got, reason = AH().Decode(text)
			isNil(got, why)
			notNil(reason, why)
		end
		isNil((AH().Decode(nil)))
		isNil((AH().Decode(5)))
	end)

	it("is refused over MAX_ITEMS", function()
		A().AH.MAX_ITEMS = 3
		local got, why = AH().Decode("1,1,1,0;1,1,1,0;1,1,1,0;1,1,1,0")
		isNil(got) eq(why, "size")
	end)

	it("is dropped and counted when the page opens it", function()
		local at = now()
		truthy(AH().Put(REALM, "alliance", "mine", { at = at }, { { id = 5, p = 10, q = 2 }, { id = 9, p = 20, q = 3 } }))
		truthy(AH().Put(REALM, "horde", "mine", { at = at }, { { id = 5, p = 10, q = 2 } }))
		eq(root().scans[REALM].alliance.mine.n, 2)
		-- ids that do not go up: the same number of entries and commas, so the cheap test of the login passes it
		root().scans[REALM].alliance.mine.blob = "9,a,2,0;0,b,1,0"
		local ids, why = AH().Open(REALM, "alliance", "mine")
		isNil(ids) eq(why, "damaged")
		eq(AH().stats.damaged, 1)
		isNil(AH().Get(REALM, "alliance", "mine"), "gone")
		isNil(root().scans[REALM].alliance)
		truthy(AH().Get(REALM, "horde", "mine"), "the other house is as it was")
		local good = AH().Open(REALM, "horde", "mine")
		notNil(good)
		eq(AH().stats.damaged, 1)
		-- an entry count that is not the saved one
		root().scans[REALM].horde.mine.n = 7
		isNil((AH().Open(REALM, "horde", "mine")))
		eq(AH().stats.damaged, 2)
		-- what the login does not look at, the page does: a character that is not in the alphabet, a comma short
		for i, text in ipairs({ "5,a,2,0;3,b,1,\0", "5,a,2,0;3,b,1", "5,a,2,0;3,B,1,0" }) do
			truthy(AH().Put(REALM, "neutral", "mine", { at = at + i }, { { id = 5, p = 10, q = 2 }, { id = 9, p = 20, q = 3 } }))
			root().scans[REALM].neutral.mine.blob = text
			isNil((AH().Open(REALM, "neutral", "mine")), text)
			eq(AH().stats.damaged, 2 + i)
		end
	end)

	it("is dropped and counted at the login, house by house", function()
		local at = now()
		for _, house in ipairs({ "alliance", "neutral", "horde" }) do
			truthy(AH().Put(REALM, house, "mine", { at = at }, { { id = 5, p = 10, q = 2 }, { id = 9, p = 20, q = 3 } }))
		end
		truthy(AH().PutBlob("Other", "horde", "guild", { at = at }, "5,a,2,0;3,b,1,0"))
		local r = root().scans
		r[REALM].alliance.mine.blob = "5,a,2,0"                    -- cut short: one entry, and the count says two
		r[REALM].neutral.mine.blob = ""                            -- nothing, and the count says two
		r[REALM].horde.mine.n = 3                                  -- the count is not the entries
		r.Other.horde.guild.blob = 17                              -- not a text
		local out = AH().Prune()
		eq(out.damaged, 4) eq(out.aged, 0)
		eq(#AH().List(), 0)
		eq(next(r), nil, "the empty tables went with them")
		eq(AH().stats.damaged, 4)
		-- a table that is not a scan, a house that does not exist, a scan under the wrong source
		root().scans = { [REALM] = { alliance = { mine = "x", guild = { src = "mine", at = at, n = 0, blob = "" } }, north = {} }, [7] = {} }
		out = AH().Prune()
		eq(out.damaged, 4)
		eq(next(root().scans), nil)
	end)
end)

describe("the age of a scan", function()
	before_boot(setup())

	it("goes at 14 days: a scan of 13 days stays and one of 15 is dropped", function()
		local t = now()
		eq(AH().KEEP, 14)
		truthy(AH().Put(REALM, "alliance", "mine", { at = t - 13 * DAY }, { { id = 5, p = 10, q = 2 } }))
		truthy(AH().Put(REALM, "horde", "mine", { at = t - 15 * DAY }, { { id = 5, p = 10, q = 2 } }))
		truthy(AH().Put(REALM, "neutral", "guild", { at = t - 14 * DAY - 1 }, { { id = 5, p = 10, q = 2 } }))
		local out = AH().Prune()
		eq(out.aged, 2) eq(out.damaged, 0)
		truthy(AH().Get(REALM, "alliance", "mine"))
		isNil(AH().Get(REALM, "horde", "mine"))
		isNil(AH().Get(REALM, "neutral", "guild"))
		eq(AH().stats.aged, 2)
		Mock.Advance(2 * DAY)
		out = AH().Prune()
		eq(out.aged, 1, "13 days and two more")
		eq(#AH().List(), 0)
	end)

	it("is run at the login: an old scan is not there after a reload", function()
		local t = now()
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, { { id = 5, p = 10, q = 2 } }))
		Mock.Advance(15 * DAY)
		Mock.Reload()
		isNil(AH().Get(REALM, "alliance", "mine"))
		eq(AH().stats.aged, 1)
	end)

	it("lets a newer scan replace the older of the same source, and never the other way", function()
		local t = now()
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, { { id = 5, p = 10, q = 2 } }))
		local ok, why = AH().Put(REALM, "alliance", "mine", { at = t - 60 }, { { id = 6, p = 10, q = 2 } })
		falsy(ok) eq(why, "older")
		truthy(AH().Put(REALM, "alliance", "mine", { at = t + 60 }, { { id = 7, p = 10, q = 2 } }))
		local ids = AH().Open(REALM, "alliance", "mine")
		eq(#ids, 1) eq(ids[1], 7, "replaced, not merged")
		-- the two sources of a house are kept side by side, and the newer is the one the page shows
		truthy(AH().PutBlob(REALM, "alliance", "guild", { at = t + 30, by = BOB, who = "Bob" }, "5,a,2,0;3,b,1,0"))
		local newest, src = AH().Newest(REALM, "alliance")
		eq(src, "mine")
		truthy(AH().PutBlob(REALM, "alliance", "guild", { at = t + 90, by = BOB, who = "Bob" }, "5,a,2,0;3,b,1,0"))
		newest, src = AH().Newest(REALM, "alliance")
		eq(src, "guild") eq(newest.who, "Bob") eq(newest.by, BOB) eq(newest.n, 2)
		truthy(AH().PutBlob(REALM, "alliance", "guild", { at = t + 90 }, "5,a,2,0"), "the same time replaces")
		eq(AH().Get(REALM, "alliance", "guild").n, 1)
		local a, b = AH().Get(REALM, "alliance", "mine"), AH().Get(REALM, "alliance", "guild")
		eq(a.src, "mine") eq(b.src, "guild")
		-- the tie goes to the own scan
		truthy(AH().Put(REALM, "alliance", "mine", { at = t + 90 }, { { id = 7, p = 10, q = 2 } }))
		eq(select(2, AH().Newest(REALM, "alliance")), "mine")
	end)

	it("refuses a blob that is not right, a house that does not exist, and a scan with no time", function()
		local t = now()
		local ok, why = AH().PutBlob(REALM, "alliance", "guild", { at = t }, "5,a,2")
		falsy(ok) eq(why, "damaged")
		ok, why = AH().Put(REALM, "elves", "mine", { at = t }, {})
		falsy(ok) eq(why, "house")
		ok, why = AH().Put(REALM, "horde", "other", { at = t }, {})
		falsy(ok) eq(why, "src")
		ok, why = AH().Put("", "horde", "mine", { at = t }, {})
		falsy(ok) eq(why, "realm")
		ok, why = AH().Put(REALM, "horde", "mine", {}, {})
		falsy(ok) eq(why, "meta")
		ok, why = AH().Put(REALM, "horde", "mine", { at = t, who = 5 }, {})
		falsy(ok) eq(why, "meta")
		eq(#AH().List(), 0)
	end)
end)

describe("the ceiling of the account", function()
	before_boot(setup())

	it("drops the oldest scan whole, never half of one", function()
		reseed(23)
		local t = now()
		local items = house(150, 60000)
		local size = #AH().Encode(items)
		A().AH.MAX_BYTES = math.floor(size * 2.5)
		truthy(AH().Put(REALM, "alliance", "mine", { at = t - 300 }, items))
		truthy(AH().Put(REALM, "neutral", "mine", { at = t - 200 }, items))
		local before = AH().Get(REALM, "neutral", "mine")
		truthy(AH().Put("Other", "horde", "mine", { at = t - 100 }, items))
		isNil(AH().Get(REALM, "alliance", "mine"), "the oldest is gone")
		isNil(root().scans[REALM].alliance, "with its table")
		truthy(AH().Get(REALM, "neutral", "mine") == before)
		truthy(AH().Bytes() <= A().AH.MAX_BYTES)
		-- what is left is whole: it decodes, to the same items
		local ids, prices, qtys, lqs, n = AH().Open(REALM, "neutral", "mine")
		same(items, ids, prices, qtys, lqs, n)
		eq(AH().stats.ceiling, 1)
		-- a newer scan makes room by dropping the oldest of the others, not itself
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, items))
		eq(AH().stats.ceiling, 2)
		isNil(AH().Get(REALM, "neutral", "mine"), "the oldest went")
		truthy(AH().Get("Other", "horde", "mine"))
		truthy(AH().Get(REALM, "alliance", "mine"))
	end)

	it("takes the received board before the own scan of the same time", function()
		local t = now()
		local items = house(100, 60000)
		local blob = AH().Encode(items)
		A().AH.MAX_BYTES = #blob + 100
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, items))
		local ok, why = AH().PutBlob(REALM, "alliance", "guild", { at = t }, blob)
		falsy(ok) eq(why, "ceiling")
		isNil(AH().Get(REALM, "alliance", "guild"))
		truthy(AH().Get(REALM, "alliance", "mine"))
	end)

	it("holds at 1.8 MB with real sizes: ten scans of 20,000 items", function()
		eq(AH().MAX_BYTES, 1800000)
		reseed(29)
		local t = now()
		local blob = AH().Encode(house(20000, 250000))
		local houses = { "alliance", "neutral", "horde" }
		for i = 1, 10 do
			local realm, slot = i <= 6 and REALM or "Other", (i - 1) % 6
			truthy(AH().PutBlob(realm, houses[slot % 3 + 1], slot < 3 and "mine" or "guild", { at = t - (10 - i) * 100 }, blob))
		end
		local keep = math.floor(1800000 / #blob)
		assert(keep < 10 and keep > 4, keep)
		truthy(AH().Bytes() <= 1800000, AH().Bytes())
		eq(#AH().List(), keep, "the oldest scans went whole, the rest is intact")
		eq(AH().List()[1].scan.at, t - (keep - 1) * 100)
		for _, e in ipairs(AH().List()) do eq(e.scan.blob, blob) eq(e.scan.n, 20000) end
		-- and the login does not change what fits
		local out = AH().Prune()
		eq(out.ceiling + out.aged + out.damaged, 0)
	end)

	it("keeps a scan that comes in over the cap: only the highest price x quantity, and the rest is counted", function()
		A().AH.MAX_ITEMS = 50
		local items = {}
		for i = 1, 80 do items[i] = { id = i, p = i * 100, q = 1 } end
		local ok, scan = AH().Put(REALM, "alliance", "mine", { at = now(), rows = 900, skipped = 4, by = ME, who = "Me" }, items)
		truthy(ok)
		eq(scan.n, 50) eq(scan.left, 30) eq(scan.rows, 900) eq(scan.skipped, 4) eq(scan.by, ME) eq(scan.who, "Me") eq(scan.src, "mine")
	end)
end)

describe("favourites and hidden authors", function()
	before_boot(setup())

	it("holds 500 favourites and refuses the 501st", function()
		for i = 1, 500 do truthy(AH().SetFav(1000 + i, true)) end
		eq(AH().FavCount(), 500)
		local ok, why = AH().SetFav(9, true)
		falsy(ok) eq(why, "full")
		truthy(AH().SetFav(1001, true), "one already there is not a new one")
		truthy(AH().SetFav(1001, false))
		eq(AH().FavCount(), 499)
		truthy(AH().SetFav(9, true))
		truthy(AH().Fav(9)) falsy(AH().Fav(1001)) falsy(AH().Fav(10))
		eq(AH().FavList()[1], 9) eq(#AH().FavList(), 500)
		for _, bad in ipairs({ 0, -4, 2000001, 1.5, "7" }) do
			local ok2, why2 = AH().SetFav(bad, true)
			falsy(ok2, tostring(bad)) eq(why2, "item")
		end
	end)

	it("holds 50 hidden authors and refuses the 51st", function()
		for i = 1, 50 do truthy(AH().Hide(("Player-1-%08X"):format(i), true)) end
		local ok, why = AH().Hide("Player-1-00000099", true)
		falsy(ok) eq(why, "full")
		truthy(AH().Hide("Player-1-00000001", true), "one already there")
		truthy(AH().Hidden("Player-1-00000001")) falsy(AH().Hidden("Player-1-00000099"))
		truthy(AH().Hide("Player-1-00000001", false))
		truthy(AH().Hide("Player-1-00000099", true))
		eq(#AH().HiddenList(), 50)
		ok, why = AH().Hide("", true)
		falsy(ok) eq(why, "guid")
		ok, why = AH().Hide(string.rep("x", 65), true)
		falsy(ok) eq(why, "guid")
	end)

	it("trims a hand-edited file to the caps at the login", function()
		local fav, hide = {}, {}
		for i = 1, 520 do fav[i] = true end
		fav[0], fav["x"], fav[7000000] = true, true, true
		for i = 1, 60 do hide[("Player-1-%08X"):format(i)] = 5 end
		hide[17] = 5
		A().Config.db.account.ahouse = { v = 1, scans = {}, fav = fav, hide = hide }
		AH().Prune()
		eq(AH().FavCount(), 500) truthy(AH().Fav(500)) falsy(AH().Fav(501))
		eq(#AH().HiddenList(), 50)
	end)

	it("is Delete my auction scans: every scan and every favourite, not the hidden authors", function()
		local t = now()
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, { { id = 5, p = 10, q = 2 } }))
		truthy(AH().PutBlob(REALM, "alliance", "guild", { at = t }, "5,a,2,0"))
		truthy(AH().Put("Other", "horde", "mine", { at = t }, { { id = 5, p = 10, q = 2 } }))
		truthy(AH().SetFav(5, true)) truthy(AH().SetFav(6, true))
		truthy(AH().Hide(BOB, true))
		local scans, favs = AH().Clear()
		eq(scans, 3) eq(favs, 2)
		eq(#AH().List(), 0) eq(AH().Bytes(), 0) eq(AH().FavCount(), 0)
		truthy(AH().Hidden(BOB))
		-- and the next scan works as the first
		truthy(AH().Put(REALM, "alliance", "mine", { at = t }, { { id = 5, p = 10, q = 2 } }))
		eq(#AH().List(), 1)
		local again, none = AH().Clear()
		eq(again, 1) eq(none, 0)
	end)

	it("leaves a table of a newer version alone", function()
		local future = { v = 2, scans = { x = 1 }, fav = { [5] = true }, hide = {}, more = "yes" }
		A().Config.db.account.ahouse = future
		local ok, why = AH().Put(REALM, "alliance", "mine", { at = now() }, { { id = 5, p = 10, q = 2 } })
		falsy(ok) eq(why, "root")
		falsy(AH().SetFav(6, true))
		eq(AH().Prune().damaged, 0)
		local scans = AH().Clear()
		eq(scans, 0)
		eq(root().v, 2) eq(root().more, "yes") eq(root().scans.x, 1) eq(root().fav[5], true) isNil(root().fav[6])
	end)
end)

describe("the saved file", function()
	before_boot(setup())

	it("keeps a scan, its favourites and its hidden authors over a reload, as plain text", function()
		reseed(31)
		local t = now()
		local items = house(3000, 250000)
		truthy(AH().Put(REALM, "neutral", "mine", { at = t, by = ME, who = "Me", rows = 9000, skipped = 12 }, items))
		truthy(AH().PutBlob("Other", "horde", "guild", { at = t - 60, by = BOB, who = "Bob", cut = 2 }, "5,a,2,34"))
		truthy(AH().SetFav(777, true)) truthy(AH().Hide(BOB, true))
		Mock.Reload()
		local ids, prices, qtys, lqs, n, scan = AH().Open(REALM, "neutral", "mine")
		notNil(ids)
		same(items, ids, prices, qtys, lqs, n)
		eq(scan.by, ME) eq(scan.who, "Me") eq(scan.rows, 9000) eq(scan.skipped, 12) eq(scan.at, t)
		local board = AH().Get("Other", "horde", "guild")
		eq(board.cut, 2) eq(board.n, 1) eq(board.src, "guild")
		truthy(AH().Fav(777)) truthy(AH().Hidden(BOB))
		eq(root().v, 1)
		-- nothing but numbers, text and tables: the entries are in the one blob, and no name of a seller is anywhere
		local function walk(v, depth)
			local kind = type(v)
			truthy(kind == "table" or kind == "string" or kind == "number" or kind == "boolean", kind)
			if kind == "table" then for k, x in pairs(v) do walk(k) walk(x) end end
		end
		walk(root())
	end)

	it("says what it holds in /accord debug", function()
		truthy(AH().Put(REALM, "alliance", "mine", { at = now() }, { { id = 5, p = 10, q = 2 } }))
		local lines = AH().DebugLines()
		eq(#lines, 1)
		contains(lines[1], "1 scan(s), 1 item(s)")
		contains(lines[1], "of 1800000 bytes")
	end)
end)
