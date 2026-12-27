-- The auction price on the Market lists (issue #844; SPEC-17 §8; SPEC-10 Q446-Q448): this player's own price per unit, a
-- column on the own wishlist and on the demand, the tooltip on the guild's wishes, the board and the auctions between
-- members; dimmed when old, empty without one, one line that says to scan without any; an open list follows the auction
-- house; never written into a record or a message; the switch "econ".
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function M() return AzerothAccord.MarketView end
local function P() return AzerothAccord.Prices end

local ME = "Player-1-0000A001"
local BOB, ANN = "Player-1-00000B0B", "Player-1-00000A77"
local LINEN, SILK = 2589, 4306
local DAY, HOUR = 86400, 3600
local COPPER = 987654          -- "98g 76s 54c": a price that nothing else could write

local function boot(mock)
	mock.features = { econ = true, auctions = true }
	mock.items.info[LINEN] = { name = "Linen Cloth" }
	mock.items.info[SILK] = { name = "Silk Cloth" }
	mock.items.cached[LINEN], mock.items.cached[SILK] = true, true
	mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		{ name = "Ann", rank = 3, guid = ANN, level = 50, class = "DRUID", online = true },
	} }
end

local function now() return GetServerTime() end
local function day(days) return tonumber(date("!%Y%m%d", now() + days * DAY)) end

local function price(item, copper, age)
	local root = A().Config.db.account
	root.prices = root.prices or { by = {} }
	local key = P().Key()
	root.prices.by[key] = root.prices.by[key] or { p = {}, t = {} }
	root.prices.by[key].p[item] = copper
	root.prices.by[key].t[item] = now() - (age or 0) * DAY
end

local function accept(set, rec)
	truthy(S():Accept(set, rec, { sender = rec.author == BOB and "Bob" or "Ann", dist = "GUILD" }))
end

local function guildWish(guid, item)
	accept("wish", { id = "W:" .. guid, author = guid, rev = 1, time = now(), e = { { i = item, n = 3, u = day(14) } } })
end

local function ad(item)
	local rec = { id = "P:" .. BOB .. ":1", author = BOB, rev = 1, time = now(), kind = "wts", item = item, count = 20,
		price = "cheap", ["until"] = now() + 3 * DAY, state = "open" }
	accept("board", rec)
	return rec
end

local function auction(item)
	local rec = { id = "A:" .. BOB .. ":1", author = BOB, rev = 1, time = now(), item = item, count = 5, start = 10, step = 2,
		ends = now() + 24 * HOUR, state = "open" }
	accept("auction", rec)
	return rec
end

local function texts(lines)
	local out = {}
	for _, line in ipairs(lines or {}) do out[#out + 1] = type(line) == "table" and line.text or line end
	return table.concat(out, "\n")
end

local function open(mode)
	truthy(M():Open(mode))
	Mock.Advance(2)
end

-- Everything the addon keeps except its own prices, and everything it sent, as one text.
local function written()
	local out, seen = {}, {}
	local prices = A().Config.db.account.prices
	local function walk(v)
		if type(v) == "table" then
			if v == prices or seen[v] then return end
			seen[v] = true
			for k, x in pairs(v) do walk(k); walk(x) end
		else
			out[#out + 1] = tostring(v)
		end
	end
	walk(AzerothAccordDB)
	walk(Mock.chat.sent)
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the auction price on the Market lists (issue #844)", function()
	before_boot(boot)

	it("a column on the own wishlist: the price per unit, dimmed when old, empty without one; the tooltip has the age", function()
		A().Wishlist:Add(LINEN, 5)
		A().Wishlist:Add(SILK, 1)
		price(LINEN, 150, 8)
		open("wishlist")
		local f = A().WishlistView.frame
		local rows = {}
		for _, r in ipairs(f.own:VisibleRows()) do rows[r.data.item] = r.cells.price:GetText() end
		eq(rows[LINEN], "1s 50c")
		eq(rows[SILK], "", "no price: an empty cell, not a zero")
		eq(M().PriceToken(LINEN), "text-3", "older than 7 days")
		price(LINEN, 150, 1)
		eq(M().PriceToken(LINEN), "text-2")
		local tip = texts(A().WishlistView.OwnTip({ item = LINEN, itemName = "Linen Cloth" }))
		matches(tip, "Auction price: 1s 50c each")
		isNil(A().WishlistView.OwnTip({ item = SILK, itemName = "Silk Cloth" }), "no price: no tooltip of its own")
		falsy(f.scan:IsShown(), "there are prices")
		eq(#Mock.errors, 0)
	end)

	it("says to scan without any price, and keeps the empty states", function()
		open("wishlist")
		local f = A().WishlistView.frame
		truthy(f.scan:IsShown())
		matches(f.scan:GetText(), "Scan the auction house")
		contains(f.own.empty:GetText(), "wished")
		open("demand")
		local d = A().DemandView.frame
		truthy(d.scan:IsShown())
		contains(d.table.empty:GetText(), "material is needed")
	end)

	it("the guild's wishes, the board and the auctions say it in the tooltip, beside the author's own words", function()
		guildWish(BOB, LINEN)
		ad(LINEN)
		auction(LINEN)
		open("board")
		local board = A().BoardView
		local row = A().Board:Get("P:" .. BOB .. ":1")
		contains(texts(board.TipLines(row)), "Scan the auction house")
		local auc = A().Auction:Get("A:" .. BOB .. ":1")
		contains(texts(A().AuctionView.TipLines(auc)), "Scan the auction house")
		price(LINEN, 150)
		local tip = texts(board.TipLines(row))
		contains(tip, "cheap")
		matches(tip, "Auction price: 1s 50c each")
		matches(texts(A().AuctionView.TipLines(auc)), "Auction price: 1s 50c each")
		open("wishlist")
		matches(texts(A().WishlistView.Tip(A().Wishlist:Guild()[1])), "Auction price: 1s 50c each")
		price(SILK, 10)
		A().Config.db.account.prices.by[P().Key()].p[LINEN] = nil
		falsy(texts(board.TipLines(row)):find("Auction price", 1, true), "an item without a price says nothing")
		falsy(texts(board.TipLines(row)):find("Scan the auction", 1, true))
		eq(row.price, "cheap", "the ad's price is the poster's text (ECO-04)")
	end)

	it("the demand: the column and the cost of what is needed", function()
		A().Goals.Demand = function() return { { id = "G:1", item = LINEN, missing = 40, title = "Cloth" } } end
		price(LINEN, 150)
		open("demand")
		local f = A().DemandView.frame
		eq(f.table:VisibleRows()[1].cells.price:GetText(), "1s 50c")
		local tip = texts(A().DemandView.Tip(A().DemandView.rows[1]))
		matches(tip, "Auction price: 1s 50c each")
		contains(tip, "All 40 needed: ~60s at auction prices")
		falsy(f.scan:IsShown())
	end)

	it("an open list follows the auction house, once per burst", function()
		A().Wishlist:Add(LINEN, 5)
		open("wishlist")
		local f = A().WishlistView.frame
		eq(f.own:VisibleRows()[1].cells.price:GetText(), "")
		local before = M().drawn
		Mock.auction.Open()
		Mock.auction.browse = { { LINEN, 321 } }
		Mock.auction.Browse()
		Mock.auction.Browse()
		Mock.Advance(2)
		eq(f.own:VisibleRows()[1].cells.price:GetText(), "3s 21c")
		eq(M().drawn, before + 1, "one redraw for the two results")
		eq(#Mock.errors, 0)
	end)

	it("never writes the price into a record or a message", function()
		price(LINEN, COPPER)
		price(SILK, COPPER)
		guildWish(BOB, LINEN)
		ad(LINEN)
		auction(LINEN)
		A().Wishlist:Add(LINEN, 5)
		truthy(A().Board:Post({ kind = "wtb", item = SILK, count = 1 }))
		for _, mode in ipairs({ "wishlist", "demand", "board" }) do open(mode) end
		A().BoardView.side = "auctions"
		open("board")
		A().WishlistView.Tip(A().Wishlist:Guild()[1])
		Mock.Advance(10 * 60)
		local all = written()
		falsy(all:find(tostring(COPPER), 1, true), "the copper of the price")
		falsy(all:find("98g", 1, true), "the price as text")
	end)
end)

describe("the auction price with the switch econ off", function()
	before_boot(function(mock) boot(mock); mock.features = { econ = false } end)

	it("reads none and says nothing", function()
		price(LINEN, 150)
		isNil((M().Price(LINEN)))
		falsy(M().NoPrices())
		deepEq(M().PriceTip({}, LINEN, true), {})
	end)
end)
