-- The guild auctions, peer to peer (M13.10; SPEC-17 §9, AUC-01..AUC-05; SPEC-10 Q49, Q64, Q65): the same winner on
-- every client whatever the order of the bids; ties; the skew rule against backdating; the end and the settling; the
-- seller's Sold record; the two confirmations; bids only go up; the seller and the alts do not bid; withdraw only without
-- bids; owner, shape, rate and a bid before its auction; the bags (no bound item); notices once and the Action Center;
-- the Auctions chip of the Board mode; the summary `au`; the switch "auctions"; between clients, a v0.14 client and the
-- shared traffic. The sale to the next bidder after "Not sold" (#469, AUC-06).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function U() return AzerothAccord.Auction end
local function V() return AzerothAccord.AuctionView end

local ME = "Player-1-0000A001"
local OFF, BOB, ANN, ALT, CAT = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000A77", "Player-1-00000A17",
	"Player-1-00000CA7"
local LINEN, SILK, COPPER = 2589, 4306, 2840
local HOUR = 3600

local function setup(features)
	return function(M)
		M.features = features or { econ = true, auctions = true }
		M.items.info[LINEN] = { name = "Linen Cloth" }
		M.items.info[SILK] = { name = "Silk Cloth" }
		M.items.info[COPPER] = { name = "Copper Bar" }
		M.items.cached[LINEN], M.items.cached[SILK], M.items.cached[COPPER] = true, true, true
		M.containers.Set(0, { { LINEN, 20 }, { SILK, 1, true } })
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 50, class = "DRUID", online = true },
			{ name = "Alt", rank = 4, guid = ALT, level = 10, class = "ROGUE", online = true },
			{ name = "Cat", rank = 3, guid = CAT, level = 60, class = "HUNTER", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [ANN] = "Ann", [ALT] = "Alt", [CAT] = "Cat" }

local function auction(guid, n, fields)
	local r = { id = "A:" .. guid .. ":" .. (n or 1), author = guid, rev = 1, time = now(), item = LINEN, count = 5,
		start = 10, step = 2, ends = now() + 24 * HOUR, state = "open" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function bid(auctionId, guid, amount, fields)
	local r = { id = "B" .. auctionId:sub(2) .. ":" .. guid, author = guid, rev = 1, time = now(), amount = amount,
		at = now(), state = "bid" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(rec, sender, dist)
	return S():Accept("auction", rec, { sender = NAME[sender or rec.author], dist = dist or "GUILD" })
end

local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

local function must(rec, why) truthy(rec, tostring(why)) return rec end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local function linkAccounts(a, b)
	for _, g in ipairs({ a, b }) do
		S():Records("accounts")[g] = { id = g, author = g, rev = 1, time = now(), token = "tok" .. a,
			chars = { { guid = a }, { guid = b } }, main = a }
	end
end

local function clear()
	local recs = S():Records("auction")
	for id in pairs(recs) do recs[id] = nil end
	local data = A().GuildKey:Data()
	if data.econ then data.econ.auc = nil end
	U():ResetRates()
end

-- Every function of the game that moves gold or items fails the test when called (ECO-01).
local function forbidTrade()
	for _, name in ipairs({ "InitiateTrade", "AcceptTrade", "SendMail", "TakeInboxItem", "PlaceAuctionBid",
		"PostAuction", "DepositGuildBankMoney", "WithdrawGuildBankMoney", "PickupContainerItem" }) do
		_G[name] = function() fail("called " .. name) end
	end
end

---------------------------------------------------------------------------------------------------------------------
describe("the rule, the same on every client (SPEC-17 §9.3)", function()
	before_boot(setup())

	-- the order in which a client hears the bids never changes the winner (the criterion of M13.10)
	it("gives the same winner whatever the order the bids arrive in", function()
		local a = auction(BOB)
		local t0 = now()
		local bids = {
			bid(a.id, ANN, 40, { at = t0 - 5, time = t0 - 5 }),
			bid(a.id, CAT, 40, { at = t0 - 10, time = t0 - 10 }),   -- the same amount, earlier: wins
			bid(a.id, OFF, 30),
			bid(a.id, ME, 39),
		}
		local orders = { { 1, 2, 3, 4 }, { 4, 3, 2, 1 }, { 3, 1, 4, 2 } }
		for _, order in ipairs(orders) do
			clear()
			truthy(accept(a))
			for _, i in ipairs(order) do
				local b = bids[i]
				truthy(accept(b, b.author == ME and OFF or b.author, b.author == ME and "WHISPER" or nil), b.id)
			end
			local row = U():Get(a.id)
			eq(row.best.guid, CAT, "order " .. table.concat(order, ","))
			eq(row.best.amount, 40)
			eq(row.validCount, 4)
		end
	end)

	it("breaks a tie of amount and time with the lower GUID, and counts only bids at the start or above", function()
		local a = auction(BOB, 1, { start = 50 })
		truthy(accept(a))
		local t = now() - 3
		truthy(accept(bid(a.id, CAT, 60, { at = t, time = t })))
		truthy(accept(bid(a.id, ANN, 60, { at = t, time = t })))
		truthy(accept(bid(a.id, OFF, 49)))
		local row = U():Get(a.id)
		eq(row.best.guid, ANN, "A77 < CA7")
		eq(row.validCount, 2, "49 is below the start")
		eq(row.bidCount, 3)
	end)

	it("counts a backdated bid at its arrival, so it does not win (AUC-05)", function()
		local a = auction(BOB)
		truthy(accept(a))
		Mock.Advance(120)
		truthy(accept(bid(a.id, CAT, 40, { at = now() - 10, time = now() - 10 })))   -- honest: 10 s on the way
		-- Ann says she bid two minutes ago, the same amount: her bid counts now, after Cat's
		truthy(accept(bid(a.id, ANN, 40, { at = now() - 110, time = now() })))
		local row = U():Get(a.id)
		eq(row.best.guid, CAT)
		eq(U().EffectiveAt(S():Get("auction", U().BidId(a.id, ANN))), now())
		-- the same bid relayed by an officer (a catch-up) keeps its `at`: a client that was away cannot judge it (Q65)
		clear()
		truthy(accept(a))
		truthy(accept(bid(a.id, CAT, 40, { at = now() - 10, time = now() - 10 })))
		truthy(accept(bid(a.id, ANN, 40, { at = now() - 110, time = now() }), OFF))
		eq(U():Get(a.id).best.guid, ANN)
	end)

	it("refuses a bid from the future and drops one after the end, but takes one in flight while closing", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		refused(bid(a.id, ANN, 20, { at = now() + 60, time = now() + 60 }), ANN, "future")
		truthy(accept(bid(a.id, ANN, 20, { at = now() + 20 })), "inside the skew")
		Mock.Advance(HOUR + 20)
		eq(U():Get(a.id).state, "closing")
		-- clicked 5 s before the end, heard 20 s after it: it counts
		truthy(accept(bid(a.id, CAT, 30, { at = a.ends - 5, time = a.ends - 5 })))
		eq(U():Get(a.id).best.guid, CAT)
		-- clicked after the end: never counts
		truthy(accept(bid(a.id, OFF, 90, { at = a.ends + 10, time = a.ends + 10 })))
		eq(U():Get(a.id).best.guid, CAT)
		-- said to be before the end, heard four minutes after it: counts at its arrival, after the end
		Mock.Advance(220)
		truthy(accept(bid(a.id, ME, 95, { at = a.ends - 1, time = now() }), OFF, "GUILD"))   -- an officer's relay keeps it
		eq(U():Get(a.id).best.guid, ME)
		S():Records("auction")[U().BidId(a.id, ME)] = nil
		local late = bid(a.id, ALT, 99, { at = a.ends - 1, time = now() })
		truthy(accept(late))
		eq(U():Get(a.id).best.guid, CAT, "a live bid that says it is older than it is")
		eq(select(2, U():Bid(a.id, 120)), "closed")
	end)

	it("fixes the winner after the settling, and the seller's record aligns a client that lost a bid", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		truthy(accept(bid(a.id, CAT, 30)))
		Mock.Advance(HOUR + U().SETTLE + 1)
		local row = U():Get(a.id)
		eq(row.state, "ended")
		eq(row.winner, CAT)
		-- a bid that came later from a relay does not change the winner fixed here
		truthy(accept(bid(a.id, ANN, 50, { at = a.ends - 30, time = a.ends - 30 }), OFF, "WHISPER"))
		eq(U():Get(a.id).winner, CAT, "frozen")
		-- the seller saw Ann's bid: its Sold to Ann aligns this client
		truthy(accept(auction(BOB, 1, { rev = 2, ends = a.ends, state = "sold", with = ANN, price = 50 })))
		row = U():Get(a.id)
		eq(row.state, "sold")
		eq(row.winner, ANN)
		eq(row.price, 50)
	end)

	-- review ECO-01: the seller logs out with the auction open and is back after the settling
	it("a client away at the end computes the winner from the bids after its catch-up, never from what it had", function()
		local rec = must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		truthy(accept(bid(rec.id, ANN, 20)))
		Mock.Relog(HOUR + U().SETTLE + 120)
		-- the catch-up: an officer relays the bids made while this client was away, one at a time
		truthy(accept(bid(rec.id, ANN, 50, { rev = 2, at = rec.ends - 600, time = rec.ends - 600 }), OFF, "WHISPER"))
		local row = U():Get(rec.id)
		eq(row.state, "ended")
		eq(row.winner, ANN)
		truthy(accept(bid(rec.id, CAT, 80, { at = rec.ends - 300, time = rec.ends - 300 }), OFF, "WHISPER"))
		row = U():Get(rec.id)
		eq(row.winner, CAT, "not frozen on the bids held at the logout")
		eq(row.price, 80)
		eq(row.actions[1].action, "sell")
		eq(row.actions[1].guid, CAT)
	end)

	-- review ECO-02: "Deal done" and "Take back" are revisions of the winning bid with its old `at`
	it("keeps the winner when the winner's Deal done or Take back is heard first hand after the end", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		local t0 = now()
		truthy(accept(bid(a.id, CAT, 80, { at = t0, time = t0 })))
		truthy(accept(bid(a.id, ANN, 60, { at = t0, time = t0 })))
		Mock.Advance(HOUR + 10)
		eq(U():Get(a.id).state, "closing")
		truthy(accept(bid(a.id, CAT, 80, { rev = 2, at = t0, time = now(), state = "done" })))
		eq(U():Get(a.id).best.guid, CAT, "Deal done keeps the bid's arrival")
		eq(U().EffectiveAt(S():Get("auction", U().BidId(a.id, CAT))), t0)
		truthy(accept(bid(a.id, CAT, 80, { rev = 3, at = t0, time = now(), state = "bid" })))
		eq(U():Get(a.id).best.guid, CAT, "Take back too")
		-- a client that never held the bid hears only the Deal done: it is no click either
		-- (another auction of the same moment: nothing of it was here)
		local other = S().Copy(a)
		other.id = a.id:gsub(":1$", ":2")
		truthy(accept(other))
		truthy(accept(bid(other.id, ANN, 60, { at = t0, time = t0 })))
		truthy(accept(bid(other.id, CAT, 80, { rev = 2, at = t0, time = now(), state = "done" })))
		eq(U():Get(other.id).best.guid, CAT)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the records of the auctions (AUC-01..AUC-04)", function()
	before_boot(setup())

	it("takes an auction from its seller's account or an officer's relay, a bid from its bidder, nobody else", function()
		truthy(accept(auction(BOB)))
		refused(auction(ANN, 1, { author = BOB }), BOB, "owner")
		refused(auction(ANN), BOB, "relay")
		truthy(accept(auction(ANN), OFF))
		local id = "A:" .. BOB .. ":1"
		refused(bid(id, ANN, 20, { author = CAT }), CAT, "owner")
		refused(bid(id, ANN, 20), CAT, "relay")
		truthy(accept(bid(id, ANN, 20)))
	end)

	it("never takes a bid of the seller or of an alt of the seller", function()
		truthy(accept(auction(BOB)))
		local id = "A:" .. BOB .. ":1"
		refused(bid(id, BOB, 20), BOB, "owner")
		linkAccounts(BOB, ALT)
		refused(bid(id, ALT, 20), ALT, "owner")
		refused(bid(id, ALT, 20, { author = BOB }), BOB, "owner")
	end)

	it("refuses a shape that is not the auctions'", function()
		for what, fields in pairs({
			item = { item = 0 }, none = { count = 0 }, many = { count = 201 }, start = { start = 0 }, rich = { start = 1000000 },
			frac = { start = 1.5 }, step = { step = 0 }, far = { ends = now() + 73 * HOUR }, state = { state = "done" },
			note = { note = ("n"):rep(81) }, bar = { note = "|c" }, withOpen = { with = ANN }, soldEarly = { state = "sold",
			with = ANN, price = 10 }, extra = { gold = 5 }, id = { id = "A:x:1" },
		}) do
			local ok, why = accept(auction(BOB, 1, fields), BOB)
			eq(ok, false, what); eq(why, "owner", what)
		end
		truthy(accept(auction(BOB, 1, { count = 200, start = 999999, step = 99999, note = ("n"):rep(80),
			ends = now() + 72 * HOUR })))
		local id = "A:" .. BOB .. ":1"
		for what, fields in pairs({ zero = { amount = 0 }, frac = { amount = 2.5 }, state = { state = "won" },
			extra = { note = "x" }, late = { at = now() + 40, time = now() } }) do
			local ok, why = accept(bid(id, ANN, 10, fields), ANN)
			eq(ok, false, what); eq(why, "owner", what)
		end
	end)

	it("holds the longest records inside their sizes", function()
		local long, other = "Player-1234-0ABCDEF123456789", "Player-1234-0ABCDEF987654321"
		local a = { id = "A:" .. long .. ":999999999", author = long, rev = 2147483647, time = now(), item = 2147483647,
			count = 200, start = 999999, step = 99999, ends = 4294967295, note = ("n"):rep(80), state = "sold",
			with = other, price = 999999 }
		truthy(A().Config.EstimateSize(a) <= U().AUCTION_BYTES, "auction " .. A().Config.EstimateSize(a))
		local b = { id = "B:" .. long .. ":999999999:" .. other, author = other, rev = 2147483647, time = now(),
			amount = 999999, at = 4294967295, state = "done" }
		truthy(A().Config.EstimateSize(b) <= U().BID_BYTES, "bid " .. A().Config.EstimateSize(b))
		eq(S().SETS.auction.maxBytes, U().AUCTION_BYTES)
	end)

	it("never changes an auction, and a bid only goes up (AUC-02, AUC-03)", function()
		local a = auction(BOB)
		truthy(accept(a))
		for what, fields in pairs({ item = { item = SILK }, count = { count = 6 }, start = { start = 11 },
			step = { step = 3 }, ends = { ends = a.ends + 60 } }) do
			local f = { rev = 2, ends = a.ends }
			for k, v in pairs(fields) do f[k] = v end
			local ok, why = accept(auction(BOB, 1, f), BOB)
			eq(ok, false, what); eq(why, "locked", what)
		end
		truthy(accept(auction(BOB, 1, { rev = 2, ends = a.ends, state = "withdrawn" })))
		refused(auction(BOB, 1, { rev = 3, ends = a.ends }), BOB, "locked")
		local id = a.id
		truthy(accept(bid(id, ANN, 30)))
		Mock.Advance(5)
		refused(bid(id, ANN, 25, { rev = 2 }), ANN, "locked")
		refused(bid(id, ANN, 35, { rev = 2, at = now() - 60, time = now() }), ANN, "locked")
		truthy(accept(bid(id, ANN, 35, { rev = 2 })))
	end)

	it("keeps a bid that arrives before its auction (AUC-04), and limits the writes of one author", function()
		local a = auction(BOB)
		refused(bid(a.id, ANN, 20), ANN, "wait")
		eq(#U().waiting, 1)
		truthy(accept(a))
		eq(#U().waiting, 0)
		truthy(S():Get("auction", U().BidId(a.id, ANN)))
		U():ResetRates()
		for n = 1, 20 do truthy(accept(auction(CAT, n)), "auction " .. n) end
		refused(auction(CAT, 21), CAT, "rate")
	end)

	it("goes seven days after the end, with its bids", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		truthy(accept(bid(a.id, ANN, 20)))
		Mock.StepClock(HOUR + 6 * 86400)
		S():Prune()
		eq(S():Count("auction"), 2)
		Mock.StepClock(2 * 86400)
		S():Prune()
		eq(S():Count("auction"), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the steps of the seller and of the bidders", function()
	before_boot(setup())

	it("puts up only an unbound item from the bags, at most three at a time", function()
		forbidTrade()
		eq(select(2, U():Post({ item = SILK, start = 10 })), "bound")
		eq(select(2, U():Post({ item = COPPER, start = 10 })), "bags")
		eq(select(2, U():Post({ item = LINEN, count = 21, start = 10 })), "bags")
		eq(select(2, U():Post({ item = LINEN, start = 0 })), "start")
		eq(select(2, U():Post({ item = LINEN, start = 10, hours = 73 })), "hours")
		eq(select(2, U():Post({ item = LINEN, start = 10, hours = 0 })), "hours")
		local rec = must(U():Post({ item = LINEN, count = 5, start = 10, step = 2 }))
		eq(rec.ends, now() + 24 * HOUR)
		eq(rec.step, 2)
		must(U():Post({ item = LINEN, start = 10 }))
		must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		eq(select(2, U():Post({ item = LINEN, start = 10 })), "limit")
		local list = U().Listable()
		eq(#list, 1)
		eq(list[1].item, LINEN)
	end)

	it("withdraws only an auction without bids", function()
		local rec = must(U():Post({ item = LINEN, start = 10 }))
		local first = must(U():Post({ item = LINEN, start = 10 }))
		truthy(U():Act(rec.id, "withdraw"))
		eq(U():Get(rec.id).state, "withdrawn")
		truthy(accept(bid(first.id, ANN, 10)))
		eq(select(2, U():Act(first.id, "withdraw")), "state")
	end)

	it("bids at the start, then at least the best plus the step, and only up", function()
		local a = auction(BOB)
		truthy(accept(a))
		eq(select(2, U():Bid(a.id, 9)), "low")
		must(U():Bid(a.id, 10))
		eq(select(2, U():Bid(a.id, 10)), "low", "best + step")
		truthy(accept(bid(a.id, ANN, 15)))
		eq(U():Get(a.id).minBid, 17)
		eq(select(2, U():Bid(a.id, 16)), "low")
		eq(select(2, U():Bid(a.id, 2.5)), "amount")
		must(U():Bid(a.id, 17))
		eq(U():Get(a.id).best.guid, ME)
		eq(S():Get("auction", U().BidId(a.id, ME)).rev, 2)
		-- a receiver does not check the raise: a crossing bid of 16 is valid, mine still wins
		truthy(accept(bid(a.id, CAT, 16)))
		eq(U():Get(a.id).best.guid, ME)
		local mine = must(U():Post({ item = LINEN, start = 10 }))
		eq(select(2, U():Bid(mine.id, 50)), "own")
	end)

	it("closes the deal with the two confirmations, and a closed deal is not reopened", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		must(U():Bid(a.id, 20))
		Mock.Advance(HOUR + U().SETTLE + 1)
		local row = U():Get(a.id)
		eq(row.winner, ME)
		eq(row.actions[1].action, "confirm")
		-- my confirmation alone leaves it waiting for the seller
		truthy(U():Act(a.id, "confirm"))
		eq(U():Get(a.id).state, "ended")
		truthy(accept(auction(BOB, 1, { rev = 2, ends = a.ends, state = "sold", with = ME, price = 20 })))
		row = U():Get(a.id)
		eq(row.state, "closed")
		eq(V().StatusText(row), "Deal closed between Bob and Testchar (20g)")
		eq(#row.actions, 0)
		-- inside the grace a withdrawal that crossed the confirmation stands; after it, it is refused
		Mock.Advance(A().Board.LOCK_GRACE + 10)
		refused(auction(BOB, 1, { rev = 3, ends = a.ends, state = "unsold" }), BOB, "locked")
	end)

	it("lets the seller mark it sold or not sold, and lets the winner take back before the seller", function()
		local rec = must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		truthy(accept(bid(rec.id, ANN, 12)))
		truthy(accept(bid(rec.id, CAT, 14)))
		Mock.Advance(HOUR + U().SETTLE + 1)
		local row = U():Get(rec.id)
		eq(row.state, "ended")
		eq(row.actions[1].action, "sell")
		eq(row.actions[1].guid, CAT)
		truthy(U():Act(rec.id, "sell", CAT))
		row = U():Get(rec.id)
		eq(row.state, "sold")
		eq(S():Get("auction", rec.id).price, 14)
		truthy(U():Act(rec.id, "unsold"))
		eq(U():Get(rec.id).state, "unsold")
		truthy(U():Act(rec.id, "sell", CAT))
		eq(U():Get(rec.id).state, "sold")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the sale to the next bidder after Not sold (#469)", function()
	before_boot(setup())

	-- an own auction with the bids of `list` ({ guid, amount, seconds before now }), ended and settled
	local function ended(list)
		local rec = must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		local t = now()
		for _, b in ipairs(list) do
			truthy(accept(bid(rec.id, b[1], b[2], { at = t - (b[3] or 0), time = t - (b[3] or 0) }), OFF, "WHISPER"), b[1])
		end
		Mock.Advance(HOUR + U().SETTLE + 1)
		return rec
	end

	local function steps(id)
		local out = {}
		for _, a in ipairs(U():Get(id).actions) do
			out[#out + 1] = a.guid and (a.action .. " " .. NAME[a.guid]) or a.action
		end
		return table.concat(out, ", ")
	end

	-- the seller's record of `a` in a later revision
	local function revision(a, rev, fields)
		local f = { rev = rev, ends = a.ends }
		for k, v in pairs(fields) do f[k] = v end
		return auction(BOB, 1, f)
	end

	it("goes down the order of the bids, one bidder at a time, and never past a bid that does not count", function()
		local rec = ended({ { CAT, 40 }, { OFF, 30 }, { ANN, 30, 10 }, { ALT, 9 } })
		-- clicked after the end: never a bidder of this auction
		truthy(accept(bid(rec.id, BOB, 35, { at = rec.ends + 5, time = now() }), OFF, "WHISPER"))
		eq(steps(rec.id), "sell Cat, unsold", "nothing to pass on to before Not sold")
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Cat, next Ann", "the same amount as the officer's, earlier")
		eq(select(2, U():Act(rec.id, "next", OFF)), "state", "only the next one")
		truthy(U():Act(rec.id, "next", ANN))
		local row = U():Get(rec.id)
		eq(row.state, "sold")
		eq(row.winner, ANN)
		eq(row.price, 30)
		eq(U():ActionRows()[1].key, "wait:" .. rec.id)
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Cat, next Officer", "below the one just sold to")
		truthy(U():Act(rec.id, "next", OFF))
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Cat", "nobody left")
		-- the winner again, and the order starts over under them
		truthy(U():Act(rec.id, "sell", CAT))
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Cat, next Ann")
		eq(#Mock.errors, 0)
	end)

	it("breaks a tie with the GUID, skips the winner's alts and keeps a bid whose Deal done was taken back", function()
		local rec = ended({ { OFF, 40 }, { ALT, 35 }, { CAT, 30, 5 }, { ANN, 30, 5 } })
		linkAccounts(OFF, ALT)
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Officer, next Ann", "A77 < CA7; the alt of the winner is not another bidder")
		local held = S():Get("auction", U().BidId(rec.id, ANN))
		truthy(accept(bid(rec.id, ANN, 30, { rev = 2, at = held.at, time = now(), state = "done" })))
		truthy(accept(bid(rec.id, ANN, 30, { rev = 3, at = held.at, time = now() })))
		eq(steps(rec.id), "sell Officer, next Ann", "a bid cannot be withdrawn (AUC-03)")
	end)

	it("offers nothing with one bidder or on a withdrawn auction", function()
		local rec = ended({ { CAT, 40 } })
		truthy(U():Act(rec.id, "unsold"))
		eq(steps(rec.id), "sell Cat")
		local gone = must(U():Post({ item = LINEN, start = 10 }))
		truthy(U():Act(gone.id, "withdraw"))
		eq(steps(gone.id), "")
	end)

	it("is the seller's step only", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		must(U():Bid(a.id, 20))
		truthy(accept(bid(a.id, ANN, 30)))
		Mock.Advance(HOUR + U().SETTLE + 1)
		truthy(accept(revision(a, 2, { state = "unsold" })))
		eq(steps(a.id), "")
		eq(select(2, U():Act(a.id, "next", ME)), "state")
		refused(revision(a, 3, { state = "sold", with = ME, price = 20 }), CAT, "relay")
		refused(revision(a, 3, { author = CAT, state = "sold", with = ME, price = 20 }), CAT, "owner")
		eq(U():Get(a.id).state, "unsold")
	end)

	it("takes a sale only to somebody who really bid that much (AUC-06)", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		truthy(accept(bid(a.id, ANN, 20)))
		truthy(accept(bid(a.id, CAT, 30)))
		Mock.Advance(HOUR + U().SETTLE + 1)
		truthy(accept(bid(a.id, ALT, 50, { at = a.ends + 5, time = now() }), OFF, "WHISPER"))
		truthy(accept(revision(a, 2, { state = "unsold" })))
		refused(revision(a, 3, { state = "sold", with = OFF, price = 20 }), BOB, "wait")
		refused(revision(a, 3, { state = "sold", with = ANN, price = 21 }), BOB, "wait")
		refused(revision(a, 3, { state = "sold", with = ALT, price = 50 }), BOB, "wait")
		refused(revision(a, 3, { state = "sold", with = ANN, price = 9 }), BOB, "owner")
		refused(revision(a, 3, { state = "sold", with = BOB, price = 20 }), BOB, "owner")
		eq(U():Get(a.id).state, "unsold")
		truthy(accept(revision(a, 4, { state = "sold", with = ANN, price = 20 })))
		eq(U():Get(a.id).winner, ANN)
		eq(#Mock.errors, 0)
	end)

	it("keeps a sale that arrives before its bid, also on a client that has neither (AUC-04, AUC-06)", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		Mock.Advance(HOUR + U().SETTLE + 1)
		local sold = revision(a, 2, { state = "sold", with = ANN, price = 20 })
		local its = bid(a.id, ANN, 20, { at = a.ends - 60, time = a.ends - 60 })
		refused(sold, BOB, "wait")
		eq(#U().waiting, 1)
		truthy(accept(its, OFF, "WHISPER"))
		eq(S():Get("auction", a.id).state, "sold")
		eq(#U().waiting, 0)
		-- a newcomer, the sale first: the auction waits for the bid and the bid for the auction
		clear()
		refused(sold, BOB, "wait")
		accept(its, OFF, "WHISPER")
		eq(S():Get("auction", a.id).state, "sold")
		truthy(S():Get("auction", its.id))
		eq(#U().waiting, 0)
		-- and the bid first
		clear()
		refused(its, ANN, "wait")
		truthy(accept(sold))
		truthy(S():Get("auction", its.id))
		eq(#U().waiting, 0)
		-- a forged one stays out, whatever else arrives
		clear()
		refused(revision(a, 3, { state = "sold", with = CAT, price = 20 }), BOB, "wait")
		accept(its, OFF, "WHISPER")
		isNil(S():Get("auction", a.id))
		eq(#Mock.errors, 0)
	end)

	-- an older client knows only the fields and the states of M13.10: a new one would be refused and held against us
	it("writes an ordinary sold record, as older clients know it", function()
		local rec = ended({ { CAT, 40 }, { ANN, 30 } })
		truthy(U():Act(rec.id, "unsold"))
		truthy(U():Act(rec.id, "next", ANN))
		local known = { id = true, author = true, rev = true, time = true, item = true, count = true, start = true,
			step = true, ends = true, note = true, state = true, with = true, price = true }
		local written = S():Get("auction", rec.id)
		for k in pairs(written) do truthy(known[k], "new field " .. k) end
		eq(written.state, "sold")
		eq(written.with, ANN)
		eq(written.price, 30)
	end)

	it("tells the next bidder what it tells a winner, and lets them close the deal", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		must(U():Bid(a.id, 20))
		truthy(accept(bid(a.id, ANN, 30)))
		Mock.Advance(HOUR + U().SETTLE + 70)
		local function won()
			local n = 0
			for _, e in ipairs(A().Notify:Entries()) do if e.module == "auctions" and e.kind == "won" then n = n + 1 end end
			return n
		end
		eq(won(), 0)
		truthy(accept(revision(a, 2, { state = "unsold" })))
		truthy(accept(revision(a, 3, { state = "sold", with = ME, price = 20 })))
		eq(won(), 1)
		eq(U():ActionRows()[1].key, "won:" .. a.id)
		eq(U():Get(a.id).actions[1].action, "confirm")
		truthy(U():Act(a.id, "confirm"))
		eq(U():Get(a.id).state, "closed")
		eq(#Mock.errors, 0)
	end)

	it("asks once, with the name and the price, and then writes", function()
		local rec = ended({ { CAT, 40 }, { ANN, 30 } })
		truthy(U():Act(rec.id, "unsold"))
		truthy(A().MarketView:Open("board"))
		Mock.Advance(2)
		truthy(V():Open(rec.id))
		local foot = A().BoardView.frame.auctions.foot
		truthy(foot.buttons.next:IsShown())
		eq(V():Press(rec.id, "next", ANN), "armed")
		contains(foot.detail:GetText(), "Ann")
		contains(foot.detail:GetText(), "30g")
		truthy(V():Press(rec.id, "next", ANN))
		eq(S():Get("auction", rec.id).with, ANN)
		falsy(foot.buttons.next:IsShown())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the notices and the Action Center (SPEC-17 §9.5)", function()
	before_boot(setup())

	local function entries(kind)
		local n = 0
		for _, e in ipairs(A().Notify:Entries()) do if e.module == "auctions" and e.kind == kind then n = n + 1 end end
		return n
	end

	it("tells an outbid bidder and the winner once each, with a row until the deal closes", function()
		local a = auction(BOB, 1, { ends = now() + HOUR })
		truthy(accept(a))
		must(U():Bid(a.id, 20))
		truthy(accept(bid(a.id, ANN, 30)))
		truthy(accept(bid(a.id, ANN, 32, { rev = 2 })))
		eq(entries("outbid"), 1)
		must(U():Bid(a.id, 40))
		Mock.Advance(HOUR + U().SETTLE + 70)
		eq(entries("won"), 1)
		local rows = U():ActionRows()
		eq(#rows, 1)
		eq(rows[1].key, "won:" .. a.id)
		eq(rows[1].urgency, 2)
		Mock.Advance(600)
		eq(entries("won"), 1, "once")
		truthy(U():Act(a.id, "confirm"))
		truthy(accept(auction(BOB, 1, { rev = 2, ends = a.ends, state = "sold", with = ME, price = 40 })))
		eq(#U():ActionRows(), 0)
		eq(#Mock.errors, 0)
	end)

	it("tells the seller of a new bid: one notice per auction while unread, with the newest bid", function()
		local N = A().Notify
		Mock.Advance(N.LOGIN_MAX + 5)
		Mock.ClearOutput()
		local rec = must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		truthy(accept(bid(rec.id, ANN, 12)))
		eq(entries("bid"), 1)
		Mock.Advance(10)
		contains(A().Toast.frame.text:GetText(), "Ann bid 12g")
		truthy(accept(bid(rec.id, CAT, 15)))
		Mock.Advance(10)
		eq(entries("bid"), 1, "grouped while unread")
		contains(N.Text(N:Find("auctions", rec.id .. ":bid")), "15g")
		falsy(printed():find("bid 15g", 1, true), "it does not come out again")
		N:MarkAllRead()
		Mock.Advance(120)
		eq(entries("bid"), 1)
		truthy(accept(bid(rec.id, ANN, 20, { rev = 2 })))
		eq(entries("bid"), 2, "a new one after the first was read")
		eq(#Mock.errors, 0)
	end)

	it("tells the seller once when the auction ends, with a row until it is marked", function()
		local rec = must(U():Post({ item = LINEN, start = 10, hours = 1 }))
		truthy(accept(bid(rec.id, ANN, 12)))
		Mock.Advance(HOUR + U().SETTLE + 70)
		eq(entries("ended"), 1)
		local rows = U():ActionRows()
		eq(rows[1].key, "sell:" .. rec.id)
		truthy(U():Act(rec.id, "sell", ANN))
		eq(U():ActionRows()[1].key, "wait:" .. rec.id)
		truthy(U():Act(rec.id, "unsold"))
		eq(#U():ActionRows(), 0)
		Mock.Advance(600)
		eq(entries("ended"), 1, "once")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Auctions chip of the Board mode", function()
	before_boot(setup())

	local function open()
		truthy(A().MarketView:Open("board"))
		Mock.Advance(2)
		A().BoardView.side = "auctions"
		A().MarketView:Redraw()
		return A().BoardView.frame
	end

	it("puts up from the window and bids with two clicks", function()
		local f = open()
		truthy(f.auctions:IsShown())
		falsy(f.table:IsShown())
		truthy(f.auctions.warning:IsShown())
		f.auctions.warning.ok:Click()
		falsy(f.auctions.warning:IsShown())
		f.new:Click()
		local d = V().dialog
		truthy(d:IsShown())
		eq(d.item:Selected(), LINEN)
		d.start:SetText("10")
		d.ok:Click()
		falsy(d:IsShown())
		eq(U():OpenCount(), 1)
		truthy(accept(auction(BOB)))
		truthy(V():Open("A:" .. BOB .. ":1"))
		local part = f.auctions
		eq(part.amount:GetText(), "10")
		eq(V():Press("A:" .. BOB .. ":1", "bid"), "armed")
		truthy(V():Press("A:" .. BOB .. ":1", "bid"))
		eq(S():Get("auction", U().BidId("A:" .. BOB .. ":1", ME)).amount, 10)
		eq(part.amount:GetText(), "12")
		contains(V().StatusText(U():Get("A:" .. BOB .. ":1")), "10g by Testchar")
		A().BoardView.side = "all"
		A().MarketView:Redraw()
		falsy(f.auctions:IsShown())
		truthy(f.table:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("says the character's gold when asking a bid, in the warning colour when short, and still bids (#468)", function()
		local f = open()
		truthy(accept(auction(BOB)))
		local id = "A:" .. BOB .. ":1"
		truthy(V():Open(id))
		local gold = f.auctions.foot.gold
		Mock.player.money = 100000
		local text, token = V().HaveGold(10)
		contains(text, "You have 10g on this character")
		eq(token, "text-3", "exactly enough")
		eq(V():Press(id, "bid"), "armed")
		contains(gold:GetText(), "You have 10g on this character")
		falsy(gold:GetText():find("|T", 1, true), "no warning icon")
		V().armed = nil
		Mock.player.money = 99999
		eq(select(2, V().HaveGold(10)), "warn")
		eq(V():Press(id, "bid"), "armed")
		contains(gold:GetText(), "You have 9g 99s 99c on this character")
		truthy(V():Press(id, "bid"), "never blocked")
		eq(S():Get("auction", U().BidId(id, ME)).amount, 10)
		eq(gold:GetText(), "")
		eq(#Mock.errors, 0)
	end)

	it("shows the auctions on the member card, in What I share and /accord debug", function()
		truthy(accept(auction(BOB)))
		local section = A().OrdersView.CardSection(A().Roster:ByGUID(BOB))
		contains(section.lines[#section.lines].text, "Auction 5 × Linen Cloth · Starts at 10g")
		must(U():Bid("A:" .. BOB .. ":1", 10))
		local found
		for _, s in ipairs(A().ShareModel.Describe()) do if s.id == "auction" then found = s end end
		contains(table.concat(found.lines, "\n"), "Your bid on 5 × Linen Cloth: 10g, open")
		local report = A().Diagnostics.Report()
		contains(report, "Auctions: 1 auction(s) (1 running), 1 bid(s), 0 waiting for their auction; refused: none")
		falsy(report:find("Linen", 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the summary of the auctions (SPEC-17 §9.6)", function()
	before_boot(setup())

	it("goes in au, even empty, and leaves the other summaries as they were", function()
		local sent, T_ = {}, A().Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		local function last(t)
			for i = #sent, 1, -1 do if sent[i].t == t then return sent[i] end end
		end
		A().Sync:SendHello()
		local first = last("HELLO")
		eq(first.au, "")
		local s0, ec0, bt0 = first.s, first.ec, first.bt
		must(U():Post({ item = LINEN, start = 10 }))
		Mock.Advance(400)
		A().Sync:SendHello()
		local second = last("HELLO")
		eq(#second.au, 11, "one entry: this seller")
		eq(second.s, s0, "an older client sees nothing new")
		eq(second.ec, ec0)
		eq(second.bt, bt0)
		A().Sync.BLOCK_OVER = -1
		Mock.Advance(400)
		A().Sync:SendHello()
		eq(#last("BHELLO").aub, 3)
		A().Sync.BLOCK_OVER = 200
	end)

	it("measures a BHELLO of a large guild with every summary", function()
		local Sy, groups = A().Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			for _, kind in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= kind[3] then
					local name = kind[2](guid)
					groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = kind[1] }
				end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.15.0", j = 1 }
		local wire = A().Codec:Encode("BHELLO", msg)
		T.log(("auctions: a BHELLO with every summary is %d B"):format(#wire))
		truthy(#wire <= 660, "BHELLO " .. #wire)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch auctions off", function()
	before_boot(setup({ econ = true, auctions = false }))

	it("shows, writes, takes and sends nothing of it", function()
		eq(A().Features.auctions, false)
		falsy(A().Features.On("auctions"))
		falsy(S().IsActive("auction"))
		eq(select(2, U():Post({ item = LINEN, start = 10 })), "off")
		eq(select(2, U():Bid("A:" .. BOB .. ":1", 10)), "off")
		refused(auction(BOB), BOB, "set")
		isNil(V():OpenNew())
		falsy(V():Open())
		deepEq(V().CardLines(BOB), {})
		deepEq(U():ActionRows(), {})
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "auction") end
		falsy(A().Diagnostics.Report():find("Auctions:", 1, true))
		truthy(A().MarketView:Open("board"))
		Mock.Advance(2)
		A().BoardView.side = "auctions"
		A().MarketView:Redraw()
		eq(A().BoardView.side, "all")
		local sent, T_ = {}, A().Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		A().Sync:SendHello()
		A().Sync.BLOCK_OVER = -1
		Mock.Advance(400)
		A().Sync:SendHello()
		A().Sync.BLOCK_OVER = 200
		for _, m in ipairs(sent) do
			isNil(m.au)
			isNil(m.aub)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch econ off", function()
	before_boot(setup({ econ = false, auctions = true }))

	it("is off too: the auctions are part of the board", function()
		falsy(A().Features.On("auctions"))
		falsy(S().IsActive("auction"))
		eq(select(2, U():Post({ item = LINEN, start = 10 })), "off")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator
---------------------------------------------------------------------------------------------------------------------
describe("the auctions between clients", function()
	local function simulated(M)
		M.features = { econ = true, auctions = true }
		M.containers.Set(0, { { LINEN, 20 } })
	end

	local function winner(sim, i, id)
		local row = sim:client(i):addon().Auction:Get(id)
		return row and row.winner, row and row.state
	end

	it("gives every client the same winner, also with bids crossing at the end, and one that was away", function()
		local sim = Sim.new{ clients = 6, officers = { 1 }, offline = { 6 }, setup = simulated, accounts = true, seed = 151,
			latency = { 0.05, 1.5 } }
		sim:advance(120)
		local seller = sim:client(2)
		local rec = must(seller:addon().Auction:Post({ item = LINEN, start = 10, step = 1, hours = 1 }))
		sim:advance(60)
		for _, i in ipairs({ 3, 4, 5 }) do must(sim:client(i):addon().Auction:Bid(rec.id, 10 + i)) end
		sim:advance(HOUR - 90)
		-- three bids of the same amount in the last second, heard in different orders by every client
		for _, i in ipairs({ 5, 3, 4 }) do must(sim:client(i):addon().Auction:Bid(rec.id, 30)) end
		sim:advance(60)
		local first = nil
		for i = 1, 5 do
			local row = sim:client(i):addon().Auction:Get(rec.id)
			eq(row.state, "closing", "client " .. i)
			first = first or row.best.guid
			eq(row.best.guid, first, "client " .. i)
		end
		sim:advance(300)
		for i = 1, 5 do
			local w, st = winner(sim, i, rec.id)
			eq(w, first, "client " .. i)
			eq(st, "ended")
		end
		truthy(seller:addon().Auction:Act(rec.id, "sell", first))
		sim:advance(60)
		sim:client(6):login()
		truthy(sim:advanceUntil(function() return winner(sim, 6, rec.id) == first end, 25 * 60), "the one away")
		for i = 1, 6 do
			for why in pairs(sim:client(i):addon().Store.stats.reasons) do eq(why, "wait", "client " .. i) end
			eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i)
		end
	end)

	it("brings the sale to the next bidder to every client, and to one that was away", function()
		local sim = Sim.new{ clients = 5, officers = { 1 }, offline = { 5 }, setup = simulated, accounts = true, seed = 153 }
		sim:advance(120)
		local seller = sim:client(2)
		local rec = must(seller:addon().Auction:Post({ item = LINEN, start = 10, hours = 1 }))
		sim:advance(60)
		must(sim:client(3):addon().Auction:Bid(rec.id, 12))
		sim:advance(60)
		must(sim:client(4):addon().Auction:Bid(rec.id, 20))
		sim:advance(HOUR + 400)
		truthy(seller:addon().Auction:Act(rec.id, "unsold"))
		sim:advance(60)
		local second = sim:client(3):guid()
		truthy(seller:addon().Auction:Act(rec.id, "next", second))
		sim:advance(60)
		for i = 1, 4 do
			local w, st = winner(sim, i, rec.id)
			eq(w, second, "client " .. i)
			eq(st, "sold")
		end
		sim:client(5):login()
		truthy(sim:advanceUntil(function() return winner(sim, 5, rec.id) == second end, 25 * 60), "the one away")
		for i = 1, 5 do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
	end)

	-- A client released before M13.10 (v0.14) does not know the set: here it is switched off in it, after every login.
	local function makeOld(c)
		local Store = c:addon().Store
		local original = Store.IsActive
		Store.IsActive = function(set)
			if set == "auction" then return false end
			return original(set)
		end
	end

	it("leaves a v0.14 client as before: nothing pushed, asked or refused", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 3 }, setup = simulated, accounts = true, seed = 152 }
		makeOld(sim:client(4))
		sim:advance(120)
		local rec = must(sim:client(2):addon().Auction:Post({ item = LINEN, start = 10 }))
		sim:advance(60)
		must(sim:client(1):addon().Auction:Bid(rec.id, 12))
		sim:advance(120)
		local old = sim:client(4):addon()
		eq(old.Store:Count("auction"), 0)
		sim:client(3):login()
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Store:Count("auction") == 2 end, 25 * 60), "the newcomer")
		sim:advance(600)
		if Mock.engine then   -- the rest is about the summaries of today's protocol: a whole guild changes over on one day
			eq(old.Store:Count("auction"), 0)
			return
		end
		local s, c = old.Sync:EncodeSummary(), old.Sync:EncodeSummary(nil, true)
		local ec, bt = old.Sync:EncodeSummary(nil, "ec"), old.Sync:EncodeSummary(nil, "bt")
		for i = 1, 3 do
			local Sy = sim:client(i):addon().Sync
			eq(Sy:EncodeSummary(), s, "the per-author summary, client " .. i)
			eq(Sy:EncodeSummary(nil, true), c, "the census's extra summary, client " .. i)
			eq(Sy:EncodeSummary(nil, "ec"), ec, "the summary of M13, client " .. i)
			eq(Sy:EncodeSummary(nil, "bt"), bt, "the summary of M14, client " .. i)
		end
		eq(#old.Sync:EncodeSummary(nil, "au"), 0, "the old client has no summary of the auctions")
		local seen = 0
		for i = 1, 4 do
			local Tr = sim:client(i):addon().Transport
			local original = Tr.Send
			Tr.Send = function(self, dist, msg, opts)
				if msg.t == "REC" and msg.s == "auction" then seen = seen + 1 end
				return original(self, dist, msg, opts)
			end
		end
		local pushes = 0
		for i = 1, 3 do pushes = pushes + sim:client(i):addon().Sync.state.stats.pushes end
		for round = 1, 2 do
			sim:client(4):logout()
			sim:client(4):login()
			makeOld(sim:client(4))
			if round == 2 then for i = 1, 4 do sim:client(i):addon().Sync.BLOCK_OVER = -1 end end
			sim:advance(45 * 60)
		end
		truthy(sim:client(4):addon().Sync.state.stats.bhellosSent >= 1, "the old client sent a BHELLO")
		eq(seen, 0, "no record of the auctions sent to it or because of it")
		local after = 0
		for i = 1, 3 do after = after + sim:client(i):addon().Sync.state.stats.pushes end
		eq(after, pushes, "nobody pushed anything to it")
		eq(sim:client(4):addon().Sync.state.stats.requests, 0, "and it asked for nothing")
		for i = 1, 4 do
			local Ci = sim:client(i):addon()
			-- a bid that reaches the newcomer before its auction waits for it (AUC-04): the only refusal allowed
			for why in pairs(Ci.Store.stats.reasons) do eq(why, "wait", "client " .. i) end
			eq(Ci.Sync.state.stats.quarantined, 0)
		end
	end)

	-- The scenario of M10.8 (SPEC-17 §9.6, §10.3): 50 clients, 45 minutes of churn; with `with`, an auction every 6 minutes
	-- and, in the last 5 minutes of one put up before the measure, 30 bids raising each other. One client in ten has the
	-- switch off.
	local function churn(with)
		local N = 50
		local function off(i) return i % 10 == 0 end
		local sim = Sim.new{ clients = N, officers = { 1, 11, 21, 31, 41 }, latency = { 0.05, 0.5 }, loss = 0.01, seed = 42,
			setup = function(M, i)
				M.features = { econ = true, auctions = not off(i) }
				M.containers.Set(0, { { LINEN, 200 } })
			end }
		sim:setStep(0.5)
		local rand = function() return Sim.draw(sim) end
		local writes = {}
		local function writeNext(c)
			writes[c.index] = (writes[c.index] or 0) + 1
			local S_, guid = c:addon().Store, c:guid()
			truthy(S_:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = writes[c.index] }))
			truthy(S_:Put("contacts", guid, { battleTag = c.name .. "#" .. c.index, n = writes[c.index] }))
		end
		for i = 1, N do if sim:client(i).online then writeNext(sim:client(i)) end end
		local auctions, bids, hot, price = 0, 0, nil, 10
		if with then
			sim:advance(60)
			local rec = must(sim:client(1):addon().Auction:Post({ item = LINEN, count = 200, start = 10, step = 1, hours = 1,
				note = ("n"):rep(80) }))
			hot, auctions = { id = rec.id, seller = sim:client(1) }, 1
			sim:advance(29 * 60)
		else
			sim:advance(30 * 60)
		end
		for i = 2, N, 2 do sim:client(i):logout() end
		sim:resetStats()
		local function anyOnline(fn)
			for _ = 1, 100 do
				local c = sim:client(1 + math.floor(rand() * N) % N)
				if c.online and not off(c.index) and fn(c) then return end
			end
		end
		for step = 1, 90 do
			for i = 1, N do
				local c, r = sim:client(i), rand()
				if c.online then
					if r < 0.04 and c ~= (hot and hot.seller) then c:logout() elseif r < 0.08 then writeNext(c) end
				elseif r < 0.06 then
					c:login()
					if not writes[i] then writeNext(c) end
				end
			end
			if with and step % 12 == 1 then
				anyOnline(function(c)
					local rec = c:addon().Auction:Post({ item = LINEN, count = 200, start = 10, step = 1, hours = 1,
						note = ("n"):rep(80) })
					if not rec then return false end
					auctions = auctions + 1
					return true
				end)
			end
			-- the last five minutes of the auction put up before the measure (it ends near step 60)
			if with and hot and step >= 50 and step < 60 then
				for _ = 1, 3 do
					anyOnline(function(c)
						if c == hot.seller then return false end
						price = price + 1
						if not c:addon().Auction:Bid(hot.id, price) then return false end
						bids = bids + 1
						return true
					end)
				end
			end
			sim:advance(30)
		end
		for i = 1, N do
			local c = sim:client(i)
			if c.online then
				for why, n in pairs(c:addon().Store.stats.reasons) do
					-- `timeout` is nobody's refusal (SPEC-28 SYN-19, Store:CountRefused): a record carried by a member waited 10
					-- minutes for a vouched row and was dropped, to be asked for again. With sync v2 and the logouts of this
					-- churn it happens (client 3, one record, on the Linux CI); more than a few would mean that rows do not
					-- arrive, so a small bound stays.
					if why == "timeout" then
						truthy(n <= 3, "client " .. i .. " dropped " .. n .. " for timeout")
					elseif why ~= "wait" then
						fail("client " .. i .. " refused " .. n .. " for " .. why)
					end
				end
				eq(c:addon().Sync.state.stats.quarantined, 0)
			end
		end
		return sim:stats(), auctions, bids
	end

	it("50 clients of a guild in step stay inside the shared traffic budget (SPEC-09 §7)", function()
		local base = churn(false)
		local st, auctions, bids = churn(true)
		T.log(("auctions: churn %.0f B/min per client on average (%.0f without it), %.0f at most (%.0f); %d auctions, %d bids"):format(
			st.avg.bytesPerMinute, base.avg.bytesPerMinute, st.max.bytesPerMinute, base.max.bytesPerMinute, auctions, bids))
		truthy(auctions >= 5, "auctions " .. auctions)
		truthy(bids >= 25, "bids " .. bids)
		truthy(st.avg.bytesPerMinute <= 450, "churn average " .. st.avg.bytesPerMinute)
		truthy(st.max.bytesPerMinute <= 2048, "churn busiest client " .. st.max.bytesPerMinute)
	end)
end)
