-- The Auction house page (M35.6; SPEC-32 §6.3, §8, §11, AH-01, AH-06, AH-13, AH-14, SPEC-10 Q427): the switch, the house it opens on,
-- the chips, the source and its menu, "Get it", the table and its sorts, the names, the mark of an odd price, the empty states, a
-- scan or a board that arrives while the page is open, a page closed in the middle of a sort, and at the cap of 20,000 items the
-- memory and the time of the sorts.
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function V() return AzerothAccord.AuctionHouseView end
local function Model() return V() and A().AuctionHouseModel end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local DAY, CAP_ITEMS = 86400, 20000
local FORBIDDEN = { "PlaceAuctionBid", "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase", "CancelAuction",
	"SetFavoriteItem" }

local function setup(features)
	return function(M)
		M.features = features or { econ = true, auctionhouse = true }
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", rank = 2, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end

-- A generator of our own, so that every run sees the same house.
local seed = 0
local function reseed(n) seed = n end
local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n end

local WORDS = { "Linen", "Wool", "Silk", "Mageweave", "Runecloth", "Copper", "Tin", "Iron", "Mithril", "Thorium", "Potion",
	"Elixir", "Flask", "Scroll", "Pattern", "Plans", "Recipe", "Bolt", "Bar", "Ore" }

-- n items with ids 3, 6, 9...: about one in ten with no buyout and one in seven with no level.
local function items(n)
	reseed(42)
	local out = {}
	for i = 1, n do
		out[i] = { id = i * 3, p = rnd(10) == 0 and 0 or 1 + rnd(5000000), q = 1 + rnd(200), l = rnd(7) == 0 and 0 or 1 + rnd(60),
			ql = 1 + rnd(4) }
	end
	return out
end

-- Classes and sub-classes the items are spread over (M35.7): the last has no name, so it goes to "Other".
local KINDS = { { 0, 1 }, { 0, 5 }, { 2, 7 }, { 2, 15 }, { 4, 1 }, { 4, 4 }, { 7, 5 }, { 99, 0 } }

local function name(list, loaded)
	for _, e in ipairs(list) do
		local kind = KINDS[1 + (e.id / 3) % #KINDS]
		Mock.items.info[e.id] = { name = ("%s %s %d"):format(WORDS[1 + e.id % #WORDS], WORDS[1 + (e.id * 7) % #WORDS], e.id),
			quality = e.ql, icon = 134400, classID = kind[1], subClassID = kind[2] }
		Mock.items.cached[e.id] = loaded ~= false or nil
	end
end

local function realm() return A().Compat.Player.RealmKey() end

local function scan(house, list, at)
	local ok, s = AH().Put(realm(), house, "mine", { at = at or now(), by = ME, who = "Tester-TestRealm" }, list)
	truthy(ok, tostring(s))
	return s
end

local hashes = 0
local function board(house, list, at, by, who)
	hashes = hashes + 1
	local ok, s = AH().PutBlob(AH().Share.Realm(), house, "guild",
		{ at = at or now(), by = by or BOB, who = who or "Bob-TestRealm", hash = ("%012d"):format(hashes) }, (AH().Encode(list)))
	truthy(ok, tostring(s))
	return s
end

local function open()
	truthy(A().Shell:OpenView("auctionhouse"))
	local f = V().frame
	f:SetSize(900, 600)
	A().Executor:Flush()
	Mock.Advance(1)
	return f
end

local function flush() A().Executor:Flush() Mock.Advance(1) end

local function rows()
	local out = {}
	for i, r in ipairs(V().frame.table:VisibleRows()) do out[i] = r.data end
	return out
end

-- The ids of the whole list, in the order the page shows it.
local function order()
	local state, out = V().state, {}
	for i = 1, state.order.n do out[i] = (Model().Row(state.sheet, Model().At(state.order, i))) end
	return out
end

-- The same order worked out the plain way: items without the key last in both directions, ties by item id.
local function expected(list, key, desc)
	local value = {
		price = function(e) return e.p ~= 0 and e.p or nil end,
		level = function(e) return e.l ~= 0 and e.l or nil end,
		available = function(e) return e.q end,
		name = function(e) return Mock.items.cached[e.id] and Mock.items.info[e.id].name:lower() or nil end,
	}
	local v, sorted = value[key], {}
	for i, e in ipairs(list) do sorted[i] = e end
	table.sort(sorted, function(a, b)
		local x, y = v(a), v(b)
		if x ~= y then
			if x == nil then return false end
			if y == nil then return true end
			if desc then return x > y end
			return x < y
		end
		return a.id < b.id
	end)
	local out = {}
	for i, e in ipairs(sorted) do out[i] = e.id end
	return out
end

local function guard()
	for _, n in ipairs(FORBIDDEN) do
		_G[n] = function() fail("called " .. n) end
		if C_AuctionHouse then C_AuctionHouse[n] = function() fail("called C_AuctionHouse." .. n) end end
	end
end

local function sameList(a, b)
	eq(#a, #b)
	for i = 1, #b do
		if a[i] ~= b[i] then fail(("row %d: item %s, expected %s"):format(i, tostring(a[i]), tostring(b[i]))) end
	end
end

local function garbage() collectgarbage("collect") collectgarbage("collect") return collectgarbage("count") end

---------------------------------------------------------------------------------------------------------------------
describe("the page and the switch", function()
	before_boot(setup({ econ = true }))

	it("with the switch off there is no page, no tab and nothing is listened to", function()
		falsy(A().Shell:OpenView("auctionhouse"))
		isNil(A().AuctionHouseView)
		for _, id in ipairs(A().Config.VIEWS) do if id == "auctionhouse" then return end end
		fail("the view is not in Config.VIEWS")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an open page", function()
	before_boot(setup())

	it("says that a house has no scan, and reads and asks nothing", function()
		guard()
		local asked = 0
		local get = AH().Lane.Get
		AH().Lane.Get = function(...) asked = asked + 1 return get(...) end
		local f = open()
		local s = V().state
		isNil(s.scan) isNil(s.sheet)
		eq(#f.table:VisibleRows(), 0)
		eq(f.table.empty:GetText(), L()["AHP_NONE"])
		eq(V().FootText(), "") eq(V().SourceText(), "")
		falsy(f.get:IsShown()) falsy(f.menu:IsShown())
		for _, house in ipairs(AH().HOUSES) do eq(V().ChipText(house), V().HouseName(house) .. " · —") end
		deepEq(V().ChipTip("horde"), { "Horde", L()["AHP_NO_SCAN"] })
		eq(asked, 0)
	end)

	it("opens on the house of the newest own scan, with the age on each chip", function()
		local list = items(50)
		name(list)
		scan("alliance", list, now() - 3 * DAY)
		scan("horde", list, now() - 3600)
		local f = open()
		local s = V().state
		eq(s.house, "horde") eq(s.src, "mine") eq(s.sheet.n, 50)
		contains(V().ChipText("horde"), A().Dates.Age(3600))
		contains(V().ChipText("alliance"), A().Dates.Age(3 * DAY))
		contains(V().ChipText("neutral"), "—")
		contains(V().SourceText(), "Your scan")
		contains(V().SourceText(), "50 items")
		contains(V().FootText(), "50 items")
		eq(#rows(), #f.table:VisibleRows())
		truthy(#rows() > 5 and #rows() <= 17, tostring(#rows()))
		truthy(V():SelectHouse("alliance")) flush()
		eq(V().state.house, "alliance") eq(V().state.sheet.n, 50)
		falsy(V():SelectHouse("moon"))
		truthy(V():SelectHouse("neutral")) flush()
		isNil(V().state.sheet) eq(#f.table:VisibleRows(), 0)
	end)

	it("sorts every column, the items without the key last both ways and ties by item id", function()
		guard()
		local list = items(1500)
		name(list)
		scan("neutral", list)
		local f = open()
		eq(V().state.sortKey, "price") eq(V().state.sortDesc, false)
		sameList(order(), expected(list, "price", false))
		for _, case in ipairs({ { "price", true }, { "level", false }, { "level", true }, { "available", false },
			{ "available", true }, { "name", false }, { "name", true } }) do
			V():SortBy(case[1]) flush()
			eq(V().state.sortKey, case[1]) eq(V().state.sortDesc, case[2])
			sameList(order(), expected(list, case[1], case[2]))
		end
		-- a click on a header does the same, and the choice is remembered
		f.table.heads[2]:Click() flush()
		eq(V().state.sortKey, "price")
		local key, desc = A().Widgets.SortMemory.Get(V().SORT_MEMORY)
		eq(key, "price") eq(desc, false)
		-- a sort that is held comes back at once
		V():SortBy("price")
		eq(V().state.busy, false) eq(V().state.sortDesc, true)
		sameList(order(), expected(list, "price", true))
	end)

	it("shows price as coins, the name with its icon and quality, a dash for what is not there", function()
		local list = { { id = 3, p = 123456, q = 7, l = 0, ql = 3 }, { id = 6, p = 0, q = 1, l = 12, ql = 1 } }
		name(list)
		scan("neutral", list)
		local f = open()
		local first, second = f.table:VisibleRows()[1], f.table:VisibleRows()[2]
		eq(first.cells.price:GetText(), "123456c")
		contains(first.cells.name:GetText(), Mock.items.info[3].name)
		contains(first.cells.name:GetText(), "|T134400:16:16|t ")
		eq(first.cells.level:GetText(), "—")
		eq(first.cells.available:GetText(), "7")
		eq(second.cells.price:GetText(), "—")
		eq(second.cells.level:GetText(), "12")
	end)

	it("asks for the names of what is shown, and for all of them only while sorted by name", function()
		local list = items(600)
		name(list, false)
		scan("neutral", list)
		open()
		local asked = #Mock.items.requests
		truthy(asked > 0 and asked <= 20, tostring(asked))
		V():SortBy("name")
		truthy(V().state.naming ~= nil)
		contains(V().FootText(), "Loading names")
		Mock.Advance(90, 0.05)
		A().Executor:Flush()
		isNil(V().state.naming)
		for _, e in ipairs(list) do truthy(Mock.items.cached[e.id], "asked for " .. e.id) end
		sameList(order(), expected(list, "name", false))
		eq(V().FootText(), "600 items")
	end)

	it("stops asking for names when the page closes", function()
		local list = items(3000)
		name(list, false)
		scan("neutral", list)
		open()
		V():SortBy("name")
		Mock.Advance(1)
		V().frame:Hide()
		local asked = #Mock.items.requests
		Mock.Advance(20)
		eq(#Mock.items.requests, asked)
		isNil(V().state.naming)
	end)

	it("takes a scan that arrives while it is open", function()
		local list = items(100)
		name(list)
		scan("neutral", list, now() - DAY)
		open()
		eq(V().state.sheet.n, 100)
		local more = items(220)
		name(more)
		scan("neutral", more)
		AH().Scan.State = function() return { phase = "done" } end
		A().Bus:Emit("AH_SCAN")
		flush()
		eq(V().state.sheet.n, 220)
		contains(V().SourceText(), "220 items")
		sameList(order(), expected(more, "price", false))
	end)

	it("takes a board that arrives, marks what differs a lot, and lets the source be chosen and its author hidden", function()
		local mine = { { id = 3, p = 1000, q = 1, l = 1, ql = 1 }, { id = 6, p = 1000, q = 1, l = 1, ql = 1 },
			{ id = 9, p = 1000, q = 1, l = 1, ql = 1 } }
		local theirs = { { id = 3, p = 30000, q = 1, l = 1, ql = 1 }, { id = 6, p = 1500, q = 1, l = 1, ql = 1 },
			{ id = 9, p = 40, q = 1, l = 1, ql = 1 } }
		name(mine)
		scan("neutral", mine, now() - DAY)
		local f = open()
		eq(V().state.src, "mine") isNil(V().state.outliers)
		board("neutral", theirs)
		A().Bus:Emit("AH_LANE")
		flush()
		local s = V().state
		eq(s.src, "guild")
		contains(V().SourceText(), "Board from Bob")
		local marked = {}
		for index in pairs(s.outliers) do marked[#marked + 1] = (Model().Row(s.sheet, index)) end
		table.sort(marked)
		deepEq(marked, { 3, 9 })
		for _, d in ipairs(rows()) do eq(d.outlier, d.id ~= 6) end
		local menu = V().MenuItems()
		eq(#menu, 3) eq(menu[2].checked, true) eq(menu[3].icon, "block")
		truthy(f.menu:IsShown())
		menu[1].onClick() flush()
		eq(V().state.src, "mine")
		menu = V().MenuItems()
		menu[3].onClick() flush()
		eq(V().state.src, "mine") truthy(AH().Hidden(BOB))
		menu = V().MenuItems()
		eq(#menu, 2) eq(menu[2].icon, "visibility") contains(menu[2].text, "Bob")
		menu[2].onClick() flush()
		falsy(AH().Hidden(BOB))
		eq(V().state.src, "guild")
	end)

	it("reads the own scan of a player whose realm is not the guild's", function()
		local list = items(20)
		name(list)
		AH().Share.Realm = function() return "OtherRealm" end
		scan("neutral", list)
		open()
		eq(V().state.src, "mine") eq(V().state.sheet.n, 20)
	end)

	it("leaves the own board out while the own scan is as new", function()
		local list = items(20)
		name(list)
		local s = scan("neutral", list)
		board("neutral", list, s.at, ME, "Tester-TestRealm")
		open()
		eq(V().state.src, "mine")
		eq(#V().MenuItems(), 1)
	end)

	it("says that a scan is old and dims its rows", function()
		local list = items(20)
		name(list)
		scan("neutral", list, now() - 8 * DAY)
		local f = open()
		contains(V().SourceText(), "Old scan")
		eq(f.table:VisibleRows()[1]:GetAlpha(), 0.6)
	end)

	it("drops a damaged scan when it opens it", function()
		local list = items(20)
		name(list)
		local s = scan("neutral", list)
		s.blob = s.blob .. ";"
		open()
		isNil(AH().Get(realm(), "neutral", "mine"))
		isNil(V().state.sheet)
		eq(V().frame.table.empty:GetText(), L()["AHP_NONE"])
	end)

	it("shows the newer scan of the guild with its size, and gets it only when asked", function()
		local asked = 0
		AH().Share.Enabled = function() return true end
		AH().Share.Realm = function() return realm() end
		AH().Share.Newest = function(_, house)
			if house ~= "neutral" then return nil end
			return { id = "x", by = BOB, name = "Bob-TestRealm", own = false, house = house, at = now() - 60, n = 2500, rows = 2500,
				bytes = 31000, hash = "000000000099", time = now() }
		end
		AH().Lane.Get = function() asked = asked + 1 return false, "busy" end
		local f = open()
		V():SelectHouse("neutral") flush()
		local text, button = V().GetText()
		truthy(button) truthy(f.get:IsShown())
		contains(text, "Bob") contains(text, "31 KB")
		eq(f.table.empty:GetText(), L()["AHP_NOT_HELD"])
		contains(V().ChipTip("neutral")[2], "Bob")
		eq(asked, 0)
		f.get:Click()
		eq(asked, 1)
		contains(V().GetText(), L()["AHP_GET_FAILED"])
		AH().Lane.State = function() return { phase = "receiving", house = "neutral", got = 3, total = 40 } end
		A().Bus:Emit("AH_LANE")
		eq(f.getText:GetText(), L()["AHP_GETTING"]:format(3, 40))
		falsy(f.get:IsShown())
	end)

	it("lets the scan go when it closes in the middle of a sort", function()
		local list = items(6000)
		name(list)
		scan("neutral", list)
		open()
		local ms = 0
		debugprofilestop = function() ms = ms + 0.5 return ms end
		V():SortBy("name")
		eq(V().state.busy, true)
		Mock.Advance(0.2)
		eq(V().state.busy, true, "still sorting")
		V().frame:Hide()
		local s = V().state
		isNil(s.sheet) isNil(s.order) isNil(s.scan) eq(s.busy, false) eq(#s.cache, 0)
		Mock.Advance(30)
		eq(A().Executor:Count(), 0)
		isNil(s.sheet) isNil(s.order)
		eq(#V().frame.table:GetData(), 0)
		-- opened again it starts over
		V().frame:Show()
		A().Executor:Flush()
		eq(s.sheet.n, 6000) eq(s.order.n, 6000)
	end)

	it("changes house in the middle of a sort without mixing the two", function()
		local a, b = items(3000), items(40)
		name(a)
		scan("alliance", a, now() - 60)
		scan("horde", b)
		open()
		V():SelectHouse("alliance") flush()
		local ms = 0
		debugprofilestop = function() ms = ms + 0.5 return ms end
		V():SortBy("name")
		Mock.Advance(0.1)
		V():SelectHouse("horde")
		A().Executor:Flush()
		eq(V().state.sheet.n, 40) eq(V().state.order.n, 40)
		sameList(order(), expected(b, "name", false))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("at the cap of 20,000 items (Q427, AH-14)", function()
	before_boot(setup())

	local CASES = { { "price", false }, { "price", true }, { "level", false }, { "level", true }, { "available", false },
		{ "available", true }, { "name", false }, { "name", true } }

	-- The units of work between two yields are the same at every run, so each is timed three times and its smallest time
	-- counts: what is left is its own cost, not a pause of the computer. The clock counts whole milliseconds.
	it("does the reading and every sort in units that fit a frame", function()
		local list = items(CAP_ITEMS)
		name(list)
		local blob = AH().Encode(list)
		local mine = AH().Encode(items(CAP_ITEMS))
		local M = A().AuctionHouseModel
		local worst, where = 0, ""
		local function timed(what, fn)
			local best, out, total = {}, nil, math.huge
			for _ = 1, 3 do
				local nth, last = 0, Mock.CpuMs()
				local from = last
				local function yield()
					nth = nth + 1
					local gap = Mock.CpuMs() - last
					if not best[nth] or gap < best[nth] then best[nth] = gap end
					last = Mock.CpuMs()
					return false
				end
				out = fn(yield)
				yield()
				total = math.min(total, Mock.CpuMs() - from)
			end
			for i, gap in ipairs(best) do
				if gap > worst then worst, where = gap, ("%s, unit %d of %d"):format(what, i, #best) end
			end
			log(("%s: %d units, %.0f ms"):format(what, #best, total))
			return out
		end
		local sheet = timed("reading the scan", function(yield) return M.Load(blob, yield) end)
		eq(sheet.n, CAP_ITEMS)
		for _, case in ipairs(CASES) do
			local o = timed(("sort by %s %s"):format(case[1], case[2] and "down" or "up"),
				function(yield) return M.Sort(sheet, case[1], case[2], yield) end)
			eq(o.n, CAP_ITEMS)
		end
		timed("comparing with the own scan", function(yield) return M.Outliers(sheet, mine, yield) end)
		local T = A().AHTree
		local kinds = timed("placing the items in the tree", function(yield)
			return T.Classify(sheet.n, function(i) return (M.Row(sheet, i)) end, yield)
		end)
		eq(kinds.n, CAP_ITEMS)
		timed("counting the tree", function(yield) return T.Count(kinds, yield) end)
		local order = M.Sort(sheet, "price", false)
		local crit = { accept = T.Accept(kinds, "c2"), quality = { [1] = true, [2] = true }, lo = 5, hi = 55, query = "silk" }
		local view = timed("search, filters and category", function(yield) return M.View(sheet, order, kinds, crit, yield) end)
		truthy(view.n > 0 and view.n < CAP_ITEMS)
		log(("the longest unit of work: %.0f ms (%s)"):format(worst, where))
		truthy(worst <= 4, ("a unit of %.0f ms: %s"):format(worst, where))
	end)

	it("opens and sorts by price in slices, under 5 s of them", function()
		local list = items(CAP_ITEMS)
		name(list)
		scan("neutral", list)
		debugprofilestop = Mock.CpuMs
		local E = A().Executor
		E:Reset()
		truthy(A().Shell:OpenView("auctionhouse"))
		local f = V().frame
		f:SetSize(900, 600)
		local frames = 0
		while V().state.busy and frames < 5000 do Mock.Advance(0.02, 0.02) frames = frames + 1 end
		eq(V().state.busy, false)
		local s = E:Stats().byLabel["auction house page"]
		log(("opening (read and sort by price): %d slices, %.0f ms in all, the longest %.0f ms"):format(s.steps, s.total, s.worst))
		truthy(s.total < 5000) truthy(s.steps > 10)
		sameList(order(), expected(list, "price", false))
		E:Reset()
		V():SortBy("price")
		frames = 0
		while V().state.busy and frames < 5000 do Mock.Advance(0.02, 0.02) frames = frames + 1 end
		s = E:Stats().byLabel["auction house page"]
		log(("sort by price, the scan already read: %d slices, %.0f ms in all, the longest %.0f ms"):format(s.steps, s.total, s.worst))
		truthy(s.total < 5000) truthy(s.steps > 10)
	end)

	it("takes at most 1.0 MB while it is open, the sorts and what they use on the way included", function()
		local list = items(CAP_ITEMS)
		name(list)
		scan("neutral", list)
		board("neutral", list, now() - 60)
		list = nil
		open()
		V():Release()
		local M = A().AuctionHouseModel
		local base, peak, k = 0, 0, 0
		local function sample()
			k = k + 1
			if k % 25 == 0 then peak = math.max(peak, garbage() - base) end
		end
		local load, sort, view = M.Load, M.Sort, M.View
		local T = A().AHTree
		local classify = T.Classify
		T.Classify = function(n, idAt, yield) return classify(n, idAt, function() sample() return yield() end) end
		M.View = function(sheet, order, kinds, crit, yield)
			return view(sheet, order, kinds, crit, function() sample() return yield() end)
		end
		M.Load = function(blob, yield) return load(blob, function() sample() return yield() end) end
		M.Sort = function(sheet, key, desc, yield) return sort(sheet, key, desc, function() sample() return yield() end) end
		base = garbage()
		V():Refresh()
		A().Executor:Flush()
		for _, case in ipairs(CASES) do
			V():SortBy(case[1]) A().Executor:Flush()
		end
		V():SortBy("price") A().Executor:Flush()
		eq(V().state.sheet.n, CAP_ITEMS)
		eq(#V().state.cache, V().CACHE)
		local held = garbage() - base
		-- the tree opened on a class, a search, every filter: the rows shown are an order of their own
		for i = 1, CAP_ITEMS do AH().SetFav(i * 3, true) end   -- the list stops at its 500
		V():SetNode("c2") A().Executor:Flush()
		for _, q in ipairs(V().QUALITIES) do V():SetQuality(q, true) A().Executor:Flush() end
		V():SetLevels(1, 60) A().Executor:Flush()
		V():SetSearch("o") A().Executor:Flush()
		truthy(V().state.view.n > 100 and V().state.view.n < CAP_ITEMS)
		sample()
		held = math.max(held, garbage() - base)
		peak = math.max(peak, held)
		V():SetFavOnly(true) A().Executor:Flush()
		V():ClearFilters() V():SetSearch("") V():SetNode("all") A().Executor:Flush()
		held = math.max(held, garbage() - base)
		peak = math.max(peak, held)
		log(("the open page at %d items: %.0f KB held with %d sorts, the tree and the filters, %.0f KB at the most at work"):format(
			CAP_ITEMS, held, #V().state.cache, peak))
		truthy(k > 100)
		truthy(held <= 1024, tostring(held))
		truthy(peak <= 1024, tostring(peak))
		-- the board of somebody else with its marks
		V():SelectSource("guild") A().Executor:Flush()
		eq(V().state.src, "guild")
		local marked = garbage() - base
		log(("with the guild's board of the same size and its comparison: %.0f KB"):format(marked))
		truthy(marked <= 1024, tostring(marked))
		V():Release()
		local after = garbage() - base
		log(("after the page closes: %.0f KB"):format(after))
		truthy(after < 64, tostring(after))
	end)
end)
