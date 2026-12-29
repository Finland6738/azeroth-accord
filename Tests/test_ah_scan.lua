-- The scan of the Auction house page (M35.3; SPEC-32 §4, §5, §14; AH-01 to AH-04, AH-08, AH-13, AH-14): the house that is open,
-- the rows that Data/Prices.lua reads and hands over, one entry per item, the progress state of the popup, and what is never
-- done: a second request to the server, a trade, a seller's name kept.
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function S() return AzerothAccord.AH.Scan end
local function P() return AzerothAccord.Prices end
local REALM = "TestRealm"
local FORBIDDEN = { "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase", "CancelAuction", "SetFavoriteItem" }

local traded
local function setup(features)
	return function(M)
		M.features = features or { econ = true, auctionhouse = true }
		traded = {}
		for _, name in ipairs(FORBIDDEN) do
			C_AuctionHouse[name] = function()
				traded[#traded + 1] = name
				error("C_AuctionHouse." .. name .. " was called", 2)
			end
		end
	end
end

-- The auctioneer: "Alliance", "Horde", nil (a goblin); false: no unit there.
local function auctioneer(faction)
	if faction == false then Mock.players.Set("npc", nil) return end
	Mock.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001", faction = faction })
end

local function open(faction) auctioneer(faction) Mock.auction.Open() end

local function entries(realm, house, src)
	local ids, prices, qtys, lqs, n = AH().Open(realm, house, src or "mine")
	if not ids then return nil end
	local out = {}
	for i = 1, n do out[ids[i]] = { p = prices[i], q = qtys[i], l = math.floor(lqs[i] / 10), ql = lqs[i] % 10 } end
	return out, n
end

-- Every text in the saved variables, keys and values.
local function savedText()
	local out, done = {}, {}
	local function walk(v)
		if type(v) == "table" then
			if done[v] then return end
			done[v] = true
			for k, x in pairs(v) do walk(k) walk(x) end
		else
			out[#out + 1] = tostring(v)
		end
	end
	walk(AzerothAccordDB)
	return table.concat(out, "\n")
end

-- 31,200 rows of 9,000 items, some for bids only, in an order that mixes the items. The totals are counted apart.
local ROWS, ITEMS = 31200, 9000
local function bigHouse()
	local rows, want = {}, {}
	for i = 1, ROWS do
		local k = (i * 7919) % ITEMS
		local id = 1000 + k * 7
		local count = 1 + i % 20
		local buyout = i % 11 == 0 and 0 or count * (100 + (i * 31) % 5000) + i % count
		rows[i] = { id, count, buyout, k % 60 + 1, k % 5 + 1, owner = "Sellername" .. i % 400, bidder = "Biddername" .. i % 90 }
		local e = want[id]
		if not e then e = { p = 0, q = 0, l = k % 60 + 1, ql = k % 5 + 1 } want[id] = e end
		e.q = e.q + count
		if buyout > 0 then
			local unit = math.floor(buyout / count)
			if e.p == 0 or unit < e.p then e.p = unit end
		end
	end
	return rows, want
end

describe("a scan of 31,200 rows", function()
	before_boot(setup())

	it("reads 500 rows a frame, each once, and keeps the right totals under the open house", function()
		local rows, want = bigHouse()
		Mock.auction.rows = rows
		local perFrame, asked = {}, {}
		local real = C_AuctionHouse.GetReplicateItemInfo
		C_AuctionHouse.GetReplicateItemInfo = function(i)
			local t = GetTime()
			perFrame[t] = (perFrame[t] or 0) + 1
			asked[i] = (asked[i] or 0) + 1
			return real(i)
		end
		open(nil)
		eq(S():House(), "neutral", "the goblin's house, though the character has a faction")
		eq(#Mock.auction.asked, 0, "opening it asks nothing")
		isNil(S():State().phase)
		truthy(P():Scan())
		eq(S():State().phase, "waiting") eq(S():State().house, "neutral") eq(S():State().timeout, P().TIMEOUT)
		Mock.Advance(3)
		local st = S():State()
		eq(st.phase, "reading") eq(st.total, ROWS)
		truthy(st.read > 0 and st.read < ROWS and st.read % 500 == 0, tostring(st.read))
		isNil(AH().Get(REALM, "neutral", "mine"), "nothing before the last row")
		Mock.Advance(10)
		st = S():State()
		eq(st.phase, "done") eq(st.items, ITEMS) eq(st.rows, ROWS) eq(st.skipped, 0) eq(st.left, 0)
		local frames, most = 0, 0
		for _, n in pairs(perFrame) do frames = frames + 1 most = math.max(most, n) end
		eq(most, 500) eq(frames, math.ceil(ROWS / 500))
		for i = 0, ROWS - 1 do if asked[i] ~= 1 then fail("row " .. i .. " was asked " .. tostring(asked[i]) .. " times") end end
		eq(#Mock.auction.asked, 1, "one request for the two users")

		local got, n = entries(REALM, "neutral")
		eq(n, ITEMS)
		for id, e in pairs(want) do
			local g = got[id]
			if not g or g.p ~= e.p or g.q ~= e.q or g.l ~= e.l or g.ql ~= e.ql then
				fail(("item %d: %s/%s %s/%s %s/%s %s/%s"):format(id, tostring(g and g.p), e.p, tostring(g and g.q), e.q,
					tostring(g and g.l), e.l, tostring(g and g.ql), e.ql))
			end
		end
		local scan = AH().Get(REALM, "neutral", "mine")
		eq(scan.by, UnitGUID("player")) eq(scan.who, A().Compat.Player.FullName()) eq(scan.rows, ROWS)
		eq(st.bytes, #scan.blob)
		isNil(AH().Get(REALM, "alliance", "mine")) isNil(AH().Get(REALM, "horde", "mine"))

		-- the shopping list got the same prices, as ever
		eq(P():ScanState().result, "done")
		for id, e in pairs(want) do
			if (P():Get(id) or 0) ~= e.p then fail("the price of " .. id .. " in Prices") end
		end

		-- no seller, no bidder (AH-08), before and after the saved file is written
		for _ = 1, 2 do
			local text = savedText()
			contains(text, scan.blob)
			isNil(text:find("Sellername", 1, true)) isNil(text:find("Biddername", 1, true))
			Mock.Reload()
		end
		contains(table.concat(S():DebugLines(), "\n"), ("neutral house: %d item(s) from %d row(s), 0 skipped, 0 item(s) left out, %d bytes"):format(
			ITEMS, ROWS, #scan.blob))
		eq(#traded, 0) eq(#Mock.auction.moves, 0) eq(#Mock.errors, 0)
	end)

	it("keeps nothing when the house closes before the last row", function()
		Mock.auction.rows = (bigHouse())
		open("Horde")
		truthy(P():Scan())
		Mock.Advance(3)
		eq(S():State().phase, "reading")
		Mock.auction.Close()
		eq(S():State().phase, "closed") isNil(S():House())
		Mock.Advance(20)
		eq(S():State().phase, "closed")
		eq(#AH().List(), 0)
		eq(#Mock.errors, 0)
	end)

	it("writes the list in slices of the executor, and the closing of the window then changes nothing", function()
		Mock.auction.rows = (bigHouse())
		open("Alliance")
		-- every look at the clock takes 0.1 ms: the cap of the frame (2 ms) is reached every 20 looks
		local ms, realClock = 0, debugprofilestop
		debugprofilestop = function() ms = ms + 0.1 return ms end
		truthy(P():Scan())
		local seen
		for _ = 1, 120 do
			Mock.Advance(0.1)
			if S():State().phase == "building" then seen = true break end
		end
		truthy(seen, "a frame with the text half written")
		eq(S():State().items, ITEMS)
		eq(P():ScanState().result, "done")
		falsy(S():Cancel(), "too late to cancel")
		Mock.auction.Close()
		Mock.Advance(5)
		debugprofilestop = realClock
		eq(S():State().phase, "done")
		local _, n = entries(REALM, "alliance")
		eq(n, ITEMS)
	end)
end)

describe("a fight, an instance and a change of guild", function()
	before_boot(setup())

	-- A scan of 6,000 rows, with `what` in the middle of the reading.
	local function reading(what)
		local rows = bigHouse()
		for i = 6001, #rows do rows[i] = nil end
		Mock.auction.rows, Mock.auction.throttle = rows, 0
		P():Reset() A().Config.db.account.prices = nil S():Reset()
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(1.2, 0.05)
		eq(S():State().phase, "reading")
		what()
		Mock.Advance(20)
		return S():State()
	end

	it("an instance and a change of guild end the reading; a fight does not", function()
		local st = reading(function() Mock.world.inInstance = true Mock.Fire("PLAYER_ENTERING_WORLD") end)
		eq(st.phase, "cancelled") eq(st.why, "instance")
		Mock.world.inInstance = false Mock.Fire("PLAYER_ENTERING_WORLD")   -- the loading screen on the way out
		st = reading(function() A().Bus:Emit("GUILD_CHANGED") end)
		eq(st.phase, "cancelled") eq(st.why, "guild")
		isNil(AH().Get(REALM, "alliance", "mine"))
		st = reading(function() Mock.world.inCombat = true Mock.Fire("PLAYER_REGEN_DISABLED") end)
		truthy(st.phase == "building" or st.phase == "done", st.phase)
		Mock.world.inCombat = false
		Mock.Advance(5)
		A().Executor:Flush()
		eq(S():State().phase, "done")
		truthy(AH().Get(REALM, "alliance", "mine"))
		eq(#Mock.errors, 0)
	end)

	it("a loading screen outside an instance changes nothing", function()
		local st = reading(function() Mock.Fire("PLAYER_ENTERING_WORLD") end)
		eq(st.phase, "done")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the entries", function()
	before_boot(setup())

	it("one per item: the lowest buyout per unit, every unit, the first level and quality; pets and rows with no item are counted", function()
		Mock.auction.rows = {
			{ 50, 20, 3000, 12, 2 }, { 50, 5, 1000, 13, 3 }, { 50, 4, 0, 12, 2 },   -- 150 each, 29 units
			{ 60, 3, 0, 5, 1 },                                      -- a bid only: no price
			{ 70, 200, 100, 1, 1 },                                  -- less than a copper each: no price
			{ 80, 1, 500, 0, 0 }, { 80, 1, 400, 44, 4 }, { 80, 1, 700, 45, 5 },     -- not loaded in the first row
			{ 90, 999999, 0, 300, -1 }, { 90, 5, 0, 1, 77 },         -- over the limits of a field
			{ 100, 1, 99999999999, 1, 1 },                           -- more than the game's gold limit
			{ S().PET_CAGE, 1, 5000, 1, 3 }, { 0, 1, 100 }, { 110, 0, 500 }, { 3000000, 1, 5 },
		}
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(3)
		local st = S():State()
		eq(st.phase, "done") eq(st.items, 6) eq(st.rows, 15) eq(st.skipped, 4)
		local got = entries(REALM, "alliance")
		local function is(id, p, q, l, ql)
			local e = got[id]
			eq(e.p, p, "price of " .. id) eq(e.q, q, "units of " .. id) eq(e.l, l, "level of " .. id) eq(e.ql, ql, "quality of " .. id)
		end
		is(50, 150, 29, 12, 2) is(60, 0, 3, 5, 1) is(70, 0, 200, 1, 1) is(80, 400, 3, 44, 4)
		is(90, 0, AH().MAX_QTY, AH().MAX_LEVEL, 0) is(100, 0, 1, 1, 1)
		eq(AH().Get(REALM, "alliance", "mine").skipped, 4)
	end)

	it("a field that the client hides costs that field only, and the hidden names are not looked at", function()
		Mock.auction.rows = { { 50, 2, 300, 7, 3 } }
		local real = C_AuctionHouse.GetReplicateItemInfo
		C_AuctionHouse.GetReplicateItemInfo = function(i)
			local v = { real(i) }
			v[4], v[14], v[15] = Mock.SECRET, Mock.SECRET, Mock.SECRET
			return unpack(v, 1, 18)
		end
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(3)
		eq(select("#", A().Compat.AuctionHouse.ReplicateRow(0)), 5, "id, count, buyout, level, quality and nothing else")
		local e = entries(REALM, "alliance")[50]
		eq(e.p, 150) eq(e.q, 2) eq(e.l, 7) eq(e.ql, 0)
		eq(#Mock.errors, 0)
	end)

	it("the text is the same with slices and without, over the cap too", function()
		local max = AH().MAX_ITEMS
		local items, map = {}, {}
		for i = 1, 900 do
			local e = { id = 5000 - i * 3, p = 1 + (i * 37) % 50, q = 1 + i % 4, l = i % 60, ql = i % 6 }
			items[i], map[e.id] = e, { e.p, e.q, e.l, e.ql }
		end
		for _, cap in ipairs({ 900, 500, 1 }) do
			AH().MAX_ITEMS = cap
			local yields = 0
			local plain, info = AH().Encode(items)
			local sliced, again = AH().EncodeMap(map, function() yields = yields + 1 end)
			eq(sliced, plain) eq(again.n, info.n) eq(again.left, 900 - cap) eq(info.n, cap)
			truthy(yields >= 9, tostring(yields))
			-- the ones of the highest price x quantity, the lower id when equal
			local order = {}
			for i, e in ipairs(items) do order[i] = e end
			table.sort(order, function(a, b)
				if a.p * a.q ~= b.p * b.q then return a.p * a.q > b.p * b.q end
				return a.id < b.id
			end)
			local ids = AH().Decode(plain)
			local kept = {}
			for _, id in ipairs(ids) do kept[id] = true end
			for i = 1, cap do truthy(kept[order[i].id], "item " .. order[i].id .. " at cap " .. cap) end
		end
		AH().MAX_ITEMS = max
	end)
end)

describe("the house", function()
	before_boot(setup())

	it("is the auctioneer's, asked again at every opening", function()
		for _, case in ipairs({ { "Alliance", "alliance" }, { "Horde", "horde" }, { "Neutral", "neutral" }, { "", "neutral" } }) do
			open(case[1])
			eq(S():House(), case[2])
			Mock.auction.Close()
			isNil(S():House())
		end
	end)

	it("unknown is refused: nothing is kept, and the shopping list still gets its prices", function()
		Mock.auction.rows = { { 50, 2, 300 } }
		local cases = {
			function() auctioneer(false) end,
			function() auctioneer("Pirates") end,
			function() auctioneer("Alliance") UnitFactionGroup = function() return Mock.SECRET end end,
			function() UnitFactionGroup = nil end,
			function() UnitExists = nil end,
		}
		for i, case in ipairs(cases) do
			local exists, faction = UnitExists, UnitFactionGroup
			case()
			Mock.auction.Open()
			isNil(S():House(), "case " .. i)
			truthy(P():Scan(), "case " .. i)
			eq(S():State().phase, "unknown", "case " .. i)
			Mock.Advance(3)
			UnitExists, UnitFactionGroup = exists, faction
			eq(S():State().phase, "unknown", "case " .. i) isNil(S():State().house)
			eq(#AH().List(), 0, "case " .. i)
			eq(P():ScanState().result, "done", "case " .. i)
			Mock.auction.Close()
			Mock.Advance(P().SCAN_EVERY)
		end
		eq(P():Get(50), 150)
		contains(S():DebugLines()[1], "UnitExists")
		eq(#Mock.errors, 0)
	end)

	it("not told at the opening is asked once more at the press", function()
		Mock.auction.rows = { { 50, 2, 300 } }
		open(false)
		isNil(S():House())
		auctioneer("Horde")
		truthy(P():Scan())
		Mock.Advance(3)
		eq(S():State().phase, "done")
		eq(entries(REALM, "horde")[50].p, 150)
	end)
end)

describe("the other ends of a scan", function()
	before_boot(setup())

	it("refused by the server; a new scan replaces the old one of the house", function()
		Mock.auction.rows = { { 50, 2, 300 } }
		Mock.auction.OtherAddonScanned()
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(P().TIMEOUT + 1)
		eq(S():State().phase, "refused")
		eq(#AH().List(), 0)
		Mock.Advance(P().SCAN_EVERY)
		truthy(P():Scan())
		Mock.Advance(3)
		eq(S():State().phase, "done")
		local first = AH().Get(REALM, "alliance", "mine")
		Mock.auction.rows = { { 60, 1, 10 } }
		Mock.Advance(P().SCAN_EVERY)
		truthy(P():Scan())
		eq(AH().Get(REALM, "alliance", "mine"), first, "the old one stays until the new one is whole")
		Mock.Advance(3)
		local got, n = entries(REALM, "alliance")
		eq(n, 1) eq(got[60].p, 10)
		eq(#AH().List(), 1)
		eq(#traded, 0)
	end)

	it("cancelled by the player: nothing is kept and Prices goes on", function()
		Mock.auction.rows = (bigHouse())
		open("Alliance")
		falsy(S():Cancel(), "nothing to cancel")
		truthy(P():Scan())
		Mock.Advance(3)
		truthy(S():Cancel())
		Mock.Advance(10)
		eq(S():State().phase, "cancelled")
		eq(#AH().List(), 0)
		eq(P():ScanState().result, "done")
	end)

	it("a failure of this module is said once, keeps nothing and never stops the shopping list", function()
		Mock.auction.rows = { { 50, 2, 300 }, { 60, 1, 10 }, { 70, 1, 10 } }
		open("Alliance")
		truthy(P():Scan())
		local max = AH().MAX_QTY
		AH().MAX_QTY = nil          -- the first row fails
		Mock.Advance(3)
		AH().MAX_QTY = max
		eq(S():State().phase, "failed")
		eq(#AH().List(), 0)
		eq(P():ScanState().result, "done") eq(P():Get(60), 10)
		eq(#Mock.errors, 1)
		Mock.ClearErrors()
	end)

	it("tells the Bus when the state changes", function()
		Mock.auction.rows = { { 50, 2, 300 } }
		local phases = {}
		A().Bus:On("AH_SCAN", function() phases[#phases + 1] = S():State().phase end)
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(3)
		eq(table.concat(phases, " "), "waiting reading building done")
	end)
end)

describe("with the switch off", function()
	before_boot(setup({ econ = true }))

	it("the scan of the shopping list is as before, and nothing of the page is read or kept", function()
		falsy(AH().Enabled())
		Mock.auction.rows = { { 50, 2, 300 }, { 60, 1, 10 } }
		local units = 0
		local real = UnitFactionGroup
		UnitFactionGroup = function(unit) if unit == "npc" then units = units + 1 end return real(unit) end
		open("Alliance")
		truthy(P():Scan())
		Mock.Advance(3)
		UnitFactionGroup = real
		eq(P():Get(50), 150) eq(P():Get(60), 10) eq(P():ScanState().result, "done")
		eq(units, 0) isNil(S():House()) isNil(S():State().phase)
		isNil(A().Config.db.account.ahouse)
		eq(#Mock.errors, 0)
	end)
end)

describe("the code", function()
	it("never names a function that trades or writes the game's favourites (AH-01), nor a seller", function()
		for _, file in ipairs({ "Core/Compat.lua", "Data/Prices.lua", "Data/AuctionHouse/Store.lua", "Data/AuctionHouse/Scan.lua" }) do
			local text = Mock.ReadSource("AzerothAccord/" .. file)
			truthy(text, file)
			for _, name in ipairs(FORBIDDEN) do isNil(text:find(name, 1, true), file .. " names " .. name) end
		end
		local text = Mock.ReadSource("AzerothAccord/Data/AuctionHouse/Scan.lua")
		isNil(text:find("ReplicateItems()", 1, true))
		isNil(text:find("AuctionHouse.Replicate", 1, true), "only Prices asks for the list")
	end)
end)
