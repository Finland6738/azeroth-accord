-- The categories, the search, the filters and the favourites of the Auction house page (M35.7; SPEC-32 §6.5, §11.2, SPEC-10
-- Q434-Q437): where every item goes and how the counts add up, the rows of the tree, the search over the loaded names, the Filter
-- menu with its chips and Clear, the star and the list of favourites, what a new criterion and a closed page leave behind.
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function V() return AzerothAccord.AuctionHouseView end
local function Tree() return AzerothAccord.AHTree end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local ME = "Player-1-0000A001"

local function setup(M)
	M.features = { econ = true, auctionhouse = true }
	M.guild.Set{ name = "Accord", myRank = 1, members = {} }
end

local function guard()
	for _, n in ipairs({ "PlaceAuctionBid", "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase", "CancelAuction",
		"SetFavoriteItem", "SetFavorite" }) do
		_G[n] = function() fail("called " .. n) end
		if C_AuctionHouse then C_AuctionHouse[n] = function() fail("called C_AuctionHouse." .. n) end end
	end
end

-- id, price, quantity, level, quality, class, sub-class, name (false: the client has not loaded it; nil class: unknown item)
local ITEMS = {
	{ 10, 500, 3, 20, 2, 2, 7, "Silver Sword" },
	{ 20, 900, 1, 30, 3, 2, 15, "Night Dagger" },
	{ 30, 100, 40, 0, 1, 0, 1, "Healing Potion" },
	{ 40, 200, 20, 10, 1, 0, 5, "Roast Boar" },
	{ 50, 700, 5, 45, 4, 4, 4, "Silver Plate" },
	{ 60, 50, 90, 5, 1, 7, 5, "Silk Cloth" },
	{ 70, 80, 7, 0, 0, 99, 0, "Odd Thing" },        -- a class the client has no name for
	{ 80, 60, 2, 15, 1, 2, 99, "Strange Weapon" },  -- a sub-class without a name
	{ 90, 40, 1, 12, 2 },                           -- an item the client does not know at all
	{ 100, 30, 4, 25, 1, 4, 1, false },             -- its name is not loaded yet
}

local function teach(list)
	for _, e in ipairs(list) do
		local id, name = e[1], e[8]
		if e[6] then
			Mock.items.info[id] = { name = name or "Late Robe", quality = e[5], icon = 134400, classID = e[6], subClassID = e[7] }
			Mock.items.cached[id] = name ~= false or nil
		end
	end
end

local function records(list)
	local out = {}
	for i, e in ipairs(list) do out[i] = { id = e[1], p = e[2], q = e[3], l = e[4], ql = e[5] } end
	return out
end

local function scan(list, house, at)
	teach(list)
	local ok, why = AH().Put(A().Compat.Player.RealmKey(), house or "neutral", "mine",
		{ at = at or GetServerTime(), by = ME, who = "Tester-TestRealm" }, records(list))
	truthy(ok, tostring(why))
end

local function flush() A().Executor:Flush() Mock.Advance(1) end

local function open(list)
	scan(list or ITEMS)
	truthy(A().Shell:OpenView("auctionhouse"))
	V().frame:SetSize(900, 600)
	flush()
	return V().frame
end

-- The ids the table shows, in its order.
local function ids()
	local state, out = V().state, {}
	for i = 1, state.view.n do
		out[i] = (A().AuctionHouseModel.Row(state.sheet, A().AuctionHouseModel.At(state.view, i)))
	end
	return out
end

local function sorted()
	local out = ids()
	table.sort(out)
	return out
end

-- { [key] = count } of the rows of the tree, and their order.
local function tree()
	local out, order = {}, {}
	for i, d in ipairs(V().frame.tree:GetData()) do out[d.key], order[i] = d.count, d.key end
	return out, order
end

---------------------------------------------------------------------------------------------------------------------
describe("the tree of categories", function()
	before_boot(setup)

	it("puts every item in exactly one node, the unknown ones in Other, and the counts add up", function()
		local f = open()
		local counts, order = tree()
		deepEq(order, { "all", "c4", "c0", "c7", "c2", "other" }, "by the client's names, Other last")
		-- by name: Armor, Consumable, Trade Goods, Weapon
		eq(counts.all, #ITEMS)
		eq(counts.c4, 2) eq(counts.c0, 2) eq(counts.c7, 1) eq(counts.c2, 3) eq(counts.other, 2)
		eq(counts.c4 + counts.c0 + counts.c7 + counts.c2 + counts.other, #ITEMS)
		local state = V().state
		local seen = 0
		for _, node in ipairs({ "c4", "c0", "c7", "c2", "other" }) do
			local accept = Tree().Accept(state.kinds, node)
			for i = 1, state.sheet.n do
				if accept[Tree().Code(state.kinds, i)] then seen = seen + 1 end
			end
		end
		eq(seen, #ITEMS, "no item twice, none left out")
		contains(f.foot:GetText(), L()["AHP_COUNT"]:format(#ITEMS))
	end)

	it("opens a class on a click, shows its sub-classes and narrows the list; a second click closes it", function()
		open()
		truthy(V():SetNode("c2")) flush()
		local counts, order = tree()
		deepEq(order, { "all", "c4", "c0", "c7", "c2", "s2:15", "s2:7", "s2:99", "other" })
		eq(counts["s2:15"] + counts["s2:7"] + counts["s2:99"], counts.c2)
		deepEq(sorted(), { 10, 20, 80 })
		eq(counts.all, #ITEMS, "the chosen category does not change the counts")
		truthy(V():SetNode("s2:7")) flush()
		deepEq(ids(), { 10 })
		contains(V().FootText(), L()["AHP_COUNT"]:format(1))
		V():SetNode("s2:99") flush()
		deepEq(ids(), { 80 })
		V():SetNode("c2") flush()
		V():SetNode("c2") flush()
		local _, closed = tree()
		deepEq(closed, { "all", "c4", "c0", "c7", "c2", "other" })
		deepEq(sorted(), { 10, 20, 80 }, "closed, still chosen")
		V():SetNode("other") flush()
		deepEq(sorted(), { 70, 90 })
		V():SetNode("all") flush()
		eq(V().state.view.n, #ITEMS)
		-- the rows of the tree are clicked as buttons
		V().frame.tree:VisibleRows()[2]:Click() flush()
		eq(V().state.node, "c4")
	end)

	it("names a node with the client's words only", function()
		open()
		local text = {}
		V():SetNode("c2") flush()
		for _, r in ipairs(V().frame.tree:VisibleRows()) do text[#text + 1] = r.cells.node:GetText() end
		local all = table.concat(text, "\n")
		for _, word in ipairs({ "Armor", "Consumable", "Trade Goods", "Weapon", "Daggers", "One-Handed Swords", "Other" }) do
			contains(all, word)
		end
	end)

	it("keeps the sort while narrowed, and sorts the narrowed list", function()
		open()
		V():SetNode("c2") flush()
		deepEq(ids(), { 80, 10, 20 }, "cheapest first")
		V():SortBy("price") flush()
		deepEq(ids(), { 20, 10, 80 })
		V():SortBy("level") flush()
		deepEq(ids(), { 80, 10, 20 })
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("search and filters", function()
	before_boot(setup)

	it("searches the loaded names, whatever the case, and says when names are missing", function()
		open()
		-- the name of item 100 comes because the search asks for it; item 90 is unknown and never gets one
		Mock.items.cached[100] = nil   -- its row on screen had asked for it when the page opened
		V():SetSearch("robe")
		A().Executor:Flush()
		eq(V().state.view.n, 0)
		contains(V().FootText(), L()["AHP_SEARCH_PARTIAL"]:format(2))
		Mock.Advance(20, 0.1) flush()
		deepEq(ids(), { 100 })
		contains(V().FootText(), L()["AHP_SEARCH_PARTIAL"]:format(1))
		V():SetSearch("  sIlVeR ") flush()
		deepEq(sorted(), { 10, 50 })
		local counts = tree()
		eq(counts.all, 2) eq(counts.c2, 1) eq(counts.c4, 1) isNil(counts.c0)
		V():SetSearch("zzz") flush()
		eq(V().state.view.n, 0)
		eq(V().frame.table.empty:GetText(), L()["AHP_NO_MATCH"])
		V():SetSearch("") flush()
		eq(V().state.view.n, #ITEMS)
	end)

	it("keeps saying that only the loaded names are searched when a name never comes", function()
		open({ ITEMS[1], { 110, 10, 1, 1, 1, 4, 1, false } })
		Mock.items.info[110] = nil
		V():SetSearch("sword") flush()
		Mock.Advance(20, 0.1) flush()
		deepEq(ids(), { 10 })
		contains(V().FootText(), L()["AHP_SEARCH_PARTIAL"]:format(1))
	end)

	it("applies the search of the box once the typing stops", function()
		local f = open()
		f.search.edit:SetFocus()
		f.search.edit:SetText("boar")
		f.search.edit:GetScript("OnTextChanged")(f.search.edit, true)
		isNil(V().state.query)
		Mock.Advance(1) flush()
		eq(V().state.query, "boar")
		deepEq(ids(), { 40 })
	end)

	it("filters by quality, level and favourites, with a chip each and Clear", function()
		local f = open()
		falsy(f.filterChips.clear:IsShown())
		truthy(V():ToggleFilterMenu())
		truthy(f.filter:IsShown())
		f.filter.quality[2]:Click() flush()
		f.filter.quality[3]:Click() flush()
		deepEq(sorted(), { 10, 20, 90 })
		local counts = tree()
		eq(counts.all, 3) eq(counts.c2, 2) eq(counts.other, 1) isNil(counts.c4)
		deepEq(V().FilterChips(), { { id = "quality", text = "Uncommon, Rare" } })
		truthy(f.filterChips.quality:IsShown()) truthy(f.filterChips.clear:IsShown())
		V():SetLevels("15", "25") flush()
		deepEq(ids(), { 10 })
		eq(V().FilterChips()[2].text, L()["AHP_LEVEL_CHIP"]:format("15–25"))
		f.filterChips.quality:Click() flush()
		deepEq(sorted(), { 10, 80, 100 })
		V():SetLevels("20", "") flush()
		deepEq(sorted(), { 10, 20, 50, 100 }, "an item without a level is not in a range")
		eq(V().FilterChips()[1].text, L()["AHP_LEVEL_CHIP"]:format("20+"))
		V():SetLevels(nil, 12) flush()
		deepEq(sorted(), { 40, 60, 90 })
		V():ToggleFav(60) V():SetFavOnly(true) flush()
		deepEq(ids(), { 60 })
		eq(#V().FilterChips(), 2)
		truthy(f.filter.fav:IsSelected())
		f.filterChips.clear:Click() flush()
		eq(V().state.view.n, #ITEMS)
		eq(#V().FilterChips(), 0)
		falsy(f.filterChips.clear:IsShown())
		falsy(f.filter.fav:IsSelected())
		truthy(AH().Fav(60), "Clear removes filters, not favourites")
		falsy(V():ToggleFilterMenu())
		falsy(f.filter:IsShown())
	end)

	it("applies the level range typed in the menu", function()
		local f = open()
		V():ToggleFilterMenu()
		f.filter.from.edit:SetText("40")
		f.filter.from.edit:GetScript("OnTextChanged")(f.filter.from.edit, true)
		Mock.Advance(1) flush()
		deepEq(ids(), { 50 })
	end)

	it("puts search, filters and category together", function()
		open()
		V():SetNode("c2") V():SetQuality(2, true) V():SetSearch("s") flush()
		deepEq(ids(), { 10 })
		local counts = tree()
		eq(counts.all, 1) eq(counts.c2, 1)
		V():SetNode("c4") flush()
		eq(V().state.view.n, 0)
		counts = tree()
		eq(counts.c4, 0, "the chosen node stays, with nothing in it")
	end)

	it("keeps the criteria when the house changes and drops them when the page closes", function()
		scan({ ITEMS[1], ITEMS[3] }, "horde", GetServerTime() - 60)
		open()
		V():SetSearch("sword") flush()
		V():SelectHouse("horde") flush()
		deepEq(ids(), { 10 })
		eq(tree().all, 1)
		V():ToggleFilterMenu()
		V().frame:Hide()
		local s = V().state
		isNil(s.kinds) isNil(s.view) isNil(s.counts) isNil(s.query) eq(s.node, "all")
		eq(#V().frame.tree:GetData(), 0)
		falsy(V().frame.filter:IsShown())
		eq(V().frame.search:GetText(), "")
		V().frame:Show() flush()
		eq(V().state.view.n, #ITEMS)
	end)

	it("stops the work of an old search or category for the new one", function()
		local many = {}
		for i = 1, 4000 do many[i] = { i, 1 + i % 977, 1, 1, 1, 2, i % 2 == 0 and 7 or 15, (i % 2 == 0 and "Sword " or "Dagger ") .. i } end
		open(many)
		local ms = 0
		debugprofilestop = function() ms = ms + 0.5 return ms end
		V():SetSearch("sword")
		Mock.Advance(0.05)
		eq(V().state.busy, true)
		V():SetSearch("dagger")
		V():SetNode("c2")
		Mock.Advance(0.05)
		V():SetNode("s2:15")
		A().Executor:Flush()
		eq(V().state.busy, false)
		eq(V().state.view.n, 2000)
		eq(A().Executor:Count(), 0)
		V():SetSearch("sword")
		Mock.Advance(0.05)
		V().frame:Hide()
		Mock.Advance(5)
		eq(A().Executor:Count(), 0)
		isNil(V().state.view)
	end)

	it("asks for the names of the chosen category only when it sorts by name", function()
		local many = {}
		for i = 1, 300 do many[i] = { i, i, 1, 1, 1, i <= 30 and 2 or 4, i <= 30 and 7 or 1, false } end
		open(many)
		V():SetNode("c2") flush()
		local before = #Mock.items.requests
		V():SortBy("name")
		Mock.Advance(20, 0.1) flush()
		for i = before + 1, #Mock.items.requests do truthy(Mock.items.requests[i] <= 30, tostring(Mock.items.requests[i])) end
		for i = 1, 30 do truthy(Mock.items.cached[i], "asked for " .. i) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("favourites", function()
	before_boot(setup)

	it("stars a row, keeps it through a new scan, and sends and writes nothing of the game's", function()
		guard()
		local f = open()
		local sent = #Mock.chat.sent
		local row = f.table:VisibleRows()[1]
		local id = row.data.id
		falsy(row.data.fav)
		row.star:Click()
		truthy(AH().Fav(id))
		truthy(f.table:VisibleRows()[1].data.fav)
		V():ToggleFav(50)
		eq(id, 100, "the cheapest")
		deepEq(AH().FavList(), { 50, 100 })
		scan(ITEMS, "neutral", GetServerTime() + 1)
		A().Bus:Emit("AH_LANE") flush()
		truthy(AH().Fav(50))
		V():SetFavOnly(true) flush()
		deepEq(sorted(), { 50, 100 })
		-- the star of a row in the list of favourites takes it out of the list
		V():ToggleFav(50) flush()
		deepEq(ids(), { id })
		falsy(AH().Fav(50))
		eq(#Mock.chat.sent, sent, "no message leaves for a favourite")
		V().frame:Hide() V().frame:Show() flush()
		truthy(AH().Fav(id))
		truthy(A().Config.db.account.ahouse.fav[id])
	end)

	it("says that the list is full", function()
		open()
		for i = 1, AH().MAX_FAV do truthy(AH().SetFav(100000 + i, true)) end
		falsy(V():ToggleFav(10))
		falsy(AH().Fav(10))
		contains(V().FootText(), L()["AHP_FAV_FULL"]:format(AH().MAX_FAV))
		V():SetNode("c2") flush()
		falsy(V().FootText():find(L()["AHP_FAV_FULL"]:format(AH().MAX_FAV), 1, true))
	end)
end)
