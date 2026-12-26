-- Mock client, part 10d: the game's auction house, for Accord's own prices (SPEC-17 §5.7; ECO-01, ECO-06).
--
-- Imitates: C_AuctionHouse (dump: system AuctionHouse) ReplicateItems, GetNumReplicateItems, GetReplicateItemInfo (0-based
-- index, the 18 returns of the dump), GetBrowseResults (BrowseResultInfo), GetNumCommoditySearchResults,
-- GetCommoditySearchResultInfo (CommoditySearchResultInfo), the events AUCTION_HOUSE_SHOW / AUCTION_HOUSE_CLOSED,
-- REPLICATE_ITEM_LIST_UPDATE, AUCTION_HOUSE_BROWSE_RESULTS_UPDATED, COMMODITY_SEARCH_RESULTS_UPDATED and the window
-- AuctionHouseFrame (made at the first Open).
-- The server's limit: one full scan per `throttle` seconds (900) for every addon together, only while the auction house
-- is open; a refused ReplicateItems is silent, as it is thought to be in the client [verify]. The answer comes `delay`
-- seconds after the call (a timer).
-- Every function that would buy, bid, post or cancel records its name in Mock.auction.moves and raises: Accord never
-- calls one (ECO-01).
--
-- Configure (kept across Mock.Reload):
--   Mock.auction.rows = { { itemID, count, buyout, level, quality, owner = name, bidder = name } }      the whole auction
--       house (buyout 0: bid only; level and quality 1, owner "Seller" and no bidder when a row does not say)
--   Mock.auction.browse = { { itemID, minPrice } }         what the player browses
--   Mock.auction.commodities = { [itemID] = { { unitPrice, quantity } } }
--   Mock.auction.throttle (900), Mock.auction.delay (1), Mock.auction.answer (true: the server sends the list)
--   Mock.auction.Open() / Close() / Browse() / Commodity(itemID) / OtherAddonScanned()
--   Mock.auction.asked     the server times ReplicateItems was called at; Mock.auction.sent: how many were answered
local Mock, H = ...
local W = Mock.world

W.auction = W.auction or { rows = {}, browse = {}, commodities = {}, throttle = 900, delay = 1, answer = true,
	asked = {}, sent = 0, moves = {}, open = false }
local ah = W.auction
Mock.auction = ah

local replicated = {}

C_AuctionHouse = {}

function C_AuctionHouse.ReplicateItems()
	local now = GetServerTime()
	ah.asked[#ah.asked + 1] = now
	if not ah.open or not ah.answer then return end
	if ah.last and now - ah.last < ah.throttle then return end   -- refused, silently
	ah.last = now
	C_Timer.After(ah.delay, function()
		if not ah.open then return end
		replicated = {}
		for i, r in ipairs(ah.rows) do replicated[i] = r end
		ah.sent = ah.sent + 1
		Mock.Fire("REPLICATE_ITEM_LIST_UPDATE")
	end)
end

function C_AuctionHouse.GetNumReplicateItems() return #replicated end

-- name, texture, count, qualityID, usable, level, levelType, minBid, minIncrement, buyoutPrice, bidAmount, highBidder,
-- bidderFullName, owner, ownerFullName, saleStatus, itemID, hasAllInfo
function C_AuctionHouse.GetReplicateItemInfo(index)
	local r = replicated[index + 1]
	if not r then return nil, nil, 0, 0, nil, 0, nil, 0, 0, 0, 0, nil, nil, nil, nil, 0, 0, nil end
	local bid = math.max(1, math.floor((r[3] > 0 and r[3] or 100) / 2))
	return "Item " .. r[1], 134400, r[2], r[5] or 1, true, r[4] or 1, nil, bid, 1, r[3], 0, r.bidder, r.bidder,
		r.owner or "Seller", r.owner or "Seller", 0, r[1], true
end

function C_AuctionHouse.GetBrowseResults()
	local out = {}
	for i, r in ipairs(ah.browse) do
		out[i] = { itemKey = { itemID = r[1], itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, totalQuantity = 1,
			minPrice = r[2], containsOwnerItem = false }
	end
	return out
end

function C_AuctionHouse.GetNumCommoditySearchResults(itemID) return #(ah.commodities[itemID] or {}) end

function C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
	local r = (ah.commodities[itemID] or {})[i]
	if not r then return nil end
	return { itemID = itemID, quantity = r[2], unitPrice = r[1], auctionID = i, owners = {}, totalNumberOfOwners = 1,
		numOwnerItems = 0, containsOwnerItem = false, containsAccountItem = false }
end

for _, name in ipairs({ "PlaceBid", "PostItem", "PostCommodity", "ConfirmPostItem", "ConfirmPostCommodity",
	"StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "CancelAuction", "CancelSell", "CancelCommoditiesPurchase",
	"CloseAuctionHouse" }) do
	C_AuctionHouse[name] = function()
		ah.moves[#ah.moves + 1] = "C_AuctionHouse." .. name
		error("C_AuctionHouse." .. name .. " was called", 2)
	end
end
for _, name in ipairs({ "PlaceAuctionBid", "PostAuction", "StartAuction", "CancelAuction" }) do
	_G[name] = function()
		ah.moves[#ah.moves + 1] = name
		error(name .. " was called", 2)
	end
end

function ah.Open()
	if not AuctionHouseFrame then CreateFrame("Frame", "AuctionHouseFrame", UIParent) end
	AuctionHouseFrame:Show()
	ah.open = true
	Mock.Fire("AUCTION_HOUSE_SHOW")
end

function ah.Close()
	ah.open = false
	replicated = {}
	if AuctionHouseFrame then AuctionHouseFrame:Hide() end
	Mock.Fire("AUCTION_HOUSE_CLOSED")
end

function ah.Browse() Mock.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end
function ah.Commodity(itemID) Mock.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", itemID) end
function ah.OtherAddonScanned() ah.last = GetServerTime() end
