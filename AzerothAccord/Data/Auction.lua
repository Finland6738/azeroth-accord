-- Auction: the guild auctions, peer to peer, part of the board (M13.10; SPEC-17 §9, AUC-01..AUC-05; SPEC-10 Q49, Q64,
-- Q78; ADR 0028). Lua 5.1.
--
-- No host: every client computes the same winner from the same bids, and the seller need not be online. The set
-- `auction` is an ordinary set of the guild (GUILD) with a summary kind of its own (`au` in HELLO and DIGEST, `aub` in
-- BHELLO, SPEC-17 §9.6), never `ec`: a client released before it (v0.14) computes those summaries without it.
--   A:<seller GUID>:<n>               an auction, written only by the seller's account: { item, count 1..QTY_MAX, start
--                                     (whole gold), step (the minimum raise, whole gold), ends (server time), note?,
--                                     state = open | withdrawn | sold | unsold, with (the winner, with sold), price (gold,
--                                     with sold) }
--                                     A receiver takes a sold record only when it holds the bid it speaks of: of `with`, of
--                                     at least `price`, made before `ends`; until then it waits for it (`wait`, AUC-06).
--   B:<seller GUID>:<n>:<GUID>        the bid of a character on that auction, written only by its account: { amount
--                                     (whole gold), at (server time of the click), state = bid | done }
-- One bid per bidder and auction: a raise is a revision with a higher amount and a new `at`; a bid never goes down nor
-- back (AUC-03). The content of an auction never changes, and a withdrawn or closed one is never reopened (AUC-02). A bid
-- that arrives before its auction waits for it (AUC-04). Times are checked with the server time (GetServerTime) of who
-- receives, never the computer's clock (AUC-05).
--
-- The rule, the same on every client (SPEC-17 §9.3):
--   valid    amount >= start; the effective time not after `ends`; never the seller or an alt of the seller;
--   winner   the highest amount, then the earliest effective time, then the lower GUID;
--   raise    the minimum raise (best + step) is checked only by the bidder's client: a receiver never drops a bid for it;
--   skew     a bid heard first hand on GUILD (the bidder's own live broadcast) with `at` more than SKEW seconds before its
--            arrival counts at its arrival; one more than SKEW seconds in the future is refused ("future"). A bid that
--            came in a whisper or from a relay (a catch-up after a login) keeps its `at`: a client that was away cannot tell
--            a late copy from a late bid (SPEC-10 Q78);
--   settle   for SETTLE seconds after `ends` the auction is "closing" and takes the bids still in flight; then every client
--            that held the auction open in this session (so it heard the whole settling, the catch-up of its login
--            included) freezes the winner it computed (GuildKey:Data().econ.auc.frozen). A client that was away at the end
--            (the seller, typically) computes the winner from the bids it holds after its catch-up, never from the bids it
--            had when it logged out (ECO-01);
--   seller   from the seller's Sold to <name> (or Not sold) record on, every client shows the seller's winner. The deal is
--            closed with the two confirmations, as on the board: the auction sold to a character and that character's bid
--            done; a revision that takes one back more than Board.LOCK_GRACE seconds after the deal closed is refused;
--   next     after Not sold the seller may also sell to the next bidder (#469): the first bid of the order below the
--            winner's, or below the last one the seller sold to (GuildKey:Data().econ.auc.tried, local), never of their
--            accounts. It is an ordinary sold record, so older clients read it as any sale.
-- No extension in the last minutes, no automatic bids, no deposits, no penalties (SPEC-10 Q64). No GDKP (SPEC-10 Q30):
-- the item comes from the seller's bags, and a bound item cannot be listed. Accord never moves gold or items (ECO-01).
--
--   Auction.ValidRecord(rec, s), Auction.Transition(held, rec), Auction.Arrived(rec, ctx)   the store's rules
--   Auction.Best(a, bids, eff)        the winning bid of the rule, or nil
--   Auction.Next(valid, best, tried)  the next bidder after a "Not sold", or nil
--   Auction:Row(a, t), :Get(id), :List(opts), :OpenCount(), :OfMember(guid)
--   Auction:Post(spec)                spec = { item, count?, start, step?, hours?, note? }: the record, or nil and why
--   Auction:Bid(id, amount)           the bid written, or nil and why
--   Auction:Act(id, action, guid)     "withdraw", "sell" (guid: the winner), "next" (guid: the next bidder), "unsold",
--                                     "confirm", "unconfirm"
--   Auction.BagItems()                { [item] = { free = n, bound = n } } of the bags of this character
-- Switch: Core/Features.lua "auctions" (it also needs "econ"). Bus: AUCTION_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Auction = {}
ns.Auction, ns.modules = Auction, ns.modules or {}
ns.modules.Auction = Auction

local type, pairs, ipairs, tostring, tonumber, unpack = type, pairs, ipairs, tostring, tonumber, unpack
local floor, max, min = math.floor, math.max, math.min
local sort, concat = table.sort, table.concat
local DAY, HOUR = 86400, 3600

Auction.SET = "auction"
Auction.HOURS = 24            -- how long an auction holds by default (SPEC-10 Q64)
Auction.HOURS_MIN = 1
Auction.HOURS_MAX = 72
Auction.MAX_OPEN = 3          -- open auctions of one account
Auction.QTY_MAX = 200
Auction.GOLD_MAX = 999999     -- the start, a bid, the price (whole gold)
Auction.STEP_MAX = 99999
Auction.NOTE_MAX = 80         -- bytes
Auction.SKEW = 30             -- seconds: AUC-05, the anti-backdating rule
Auction.SETTLE = 300          -- seconds of "closing" after the end
Auction.KEEP_DAYS = 7         -- after the end (or after the deal closed)
Auction.AUCTION_BYTES = 416   -- estimated size of an auction (Config.EstimateSize)
Auction.BID_BYTES = 224
Auction.WRITES_PER_HOUR = 20
Auction.WAIT = 600            -- AUC-04: seconds a bid waits for its auction
Auction.WAIT_MAX = 200
Auction.NOTICE_WAIT = 3       -- seconds the chat lines of one burst wait (without the Action Center)
Auction.MAX_LINES = 3
Auction.TICK = 60             -- seconds between two looks at the clock (the end, the settling)

local STATES = { open = true, withdrawn = true, sold = true, unsold = true }
local BID_STATES = { bid = true, done = true }
local FIELDS = { id = true, author = true, rev = true, time = true, item = true, count = true, start = true, step = true,
	ends = true, note = true, state = true, with = true, price = true }
local BID_FIELDS = { id = true, author = true, rev = true, time = true, amount = true, at = true, state = true }
local LOCKED = { "item", "count", "start", "step", "ends" }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function lockGrace() return ns.Board and ns.Board.LOCK_GRACE or 600 end

function Auction.Enabled() return ns.Features ~= nil and ns.Features.On("auctions") end

local function isGUID(g) return type(g) == "string" and #g <= 40 and g:find(store().GUID_PATTERN) ~= nil end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

function Auction.Clean(value)
	if ns.Board then return ns.Board.Clean(value) end
	return type(value) == "string" and value or ""
end

local function validText(v, limit)
	return v == nil or (type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]"))
end

---------------------------------------------------------------------------------------------------------------------
-- Ids
---------------------------------------------------------------------------------------------------------------------
-- "A", the seller's GUID and the number; "B", the same and the bidder's GUID. Nil for anything else.
function Auction.Parse(id)
	if type(id) ~= "string" then return nil end
	local seller, n = id:match("^A:(Player%-%d+%-%x+):([1-9]%d*)$")
	if seller then
		if #seller > 40 or #n > 9 then return nil end
		return "A", seller, tonumber(n)
	end
	local bidder
	seller, n, bidder = id:match("^B:(Player%-%d+%-%x+):([1-9]%d*):(Player%-%d+%-%x+)$")
	if not seller or #seller > 40 or #n > 9 or #bidder > 40 then return nil end
	return "B", seller, tonumber(n), bidder
end

function Auction.AuctionId(seller, n) return "A:" .. tostring(seller) .. ":" .. tostring(n) end
function Auction.BidId(auctionId, guid) return "B" .. tostring(auctionId):sub(2) .. ":" .. tostring(guid) end
local function auctionIdOf(bidId) return "A" .. (tostring(bidId):sub(2):gsub(":[^:]+$", "")) end
Auction.AuctionIdOf = auctionIdOf

---------------------------------------------------------------------------------------------------------------------
-- Local data (GuildKey:Data().econ.auc: never sent)
--   arrived[bid id] = { r = rev, t = server time }   when a bid was heard first hand on GUILD (the skew rule)
--   frozen[auction id] = { w = winner GUID or false, p = amount }   the winner fixed at the end of the settling
--   tried[auction id] = the bidder this seller last sold to (#469)
--   told[key] = true   the notices given (without the Action Center); done[key] = true   rows closed by hand
---------------------------------------------------------------------------------------------------------------------
local function econ()
	local data = inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.econ) ~= "table" then data.econ = {} end
	return data.econ
end

local function local_(part, create)
	local e = econ()
	if not e then return nil end
	if type(e.auc) ~= "table" then
		if not create then return nil end
		e.auc = {}
	end
	if type(e.auc[part]) ~= "table" then
		if not create then return nil end
		e.auc[part] = {}
	end
	return e.auc[part]
end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (AUC-01..AUC-05)
---------------------------------------------------------------------------------------------------------------------
local function onlyFields(rec, fields)
	for k in pairs(rec) do if not fields[k] then return false end end
	return true
end

local function validAuction(rec, s, seller)
	if not (onlyFields(rec, FIELDS) and s:SameAccount(seller, rec.author)) then return false end
	if not (int(rec.item, 1, 2147483647) and int(rec.count, 1, Auction.QTY_MAX) and int(rec.start, 1, Auction.GOLD_MAX)
		and int(rec.step, 1, Auction.STEP_MAX) and validText(rec.note, Auction.NOTE_MAX)) then
		return false
	end
	local t, ends = rec.time, rec.ends
	if not (type(t) == "number" and int(ends, 1, 4294967295) and ends <= t + Auction.HOURS_MAX * HOUR + Auction.SKEW) then
		return false
	end
	if not STATES[rec.state] then return false end
	if rec.state == "withdrawn" and t >= ends then return false end              -- only while it runs
	if (rec.state == "sold" or rec.state == "unsold") and t < ends then return false end   -- only after the end
	if rec.state ~= "sold" then return rec.with == nil and rec.price == nil end
	return isGUID(rec.with) and not s:SameAccount(seller, rec.with) and int(rec.price, rec.start, Auction.GOLD_MAX)
end

-- AUC-06 (#469): the bid a sold record speaks of is the one of `with`, of at least its price (a raise this seller missed
-- only makes it higher) and made before the end. It may be held, or still waiting for this very auction (AUC-04).
local function placed(s, rec)
	local bidId = Auction.BidId(rec.id, rec.with)
	local function fits(b) return b ~= nil and b.amount >= rec.price and b.at <= rec.ends end
	if fits(s:Get(Auction.SET, bidId)) then return true end
	for _, w in ipairs(Auction.waiting) do
		if w.rec.id == bidId and fits(w.rec) then return true end
	end
	return false
end

ns.Store.Define("auction", {   -- the guild auctions (M13.10, SPEC-17 §9): "A:<GUID>:<n>" an auction of its seller,
	feature = "auctions",                      -- "B:<seller>:<n>:<GUID>" a character's bid on it
	maxBytes = 416,                            -- an auction; a bid is held to 224 bytes by Auction.ValidRecord
	owner = function(rec, s) return Auction.ValidRecord(rec, s) end,   -- AUC-01
	transition = function(held, rec) return Auction.Transition(held, rec) end,   -- AUC-02, 03: "locked"
	wait = function(rec, ctx) Auction.Wait(rec, ctx) end,   -- AUC-04
	quietWait = true,                          -- a bid before its auction is an honest client's
	arrived = function(rec, ctx, held) Auction.Arrived(rec, ctx, held) end,   -- AUC-05
	rate = function(rec) return Auction.Within(rec) end,
	expires = function(rec, t) return Auction.Expired(rec, t) end,   -- 7 days after
})

function Auction.ValidRecord(rec, s)
	s = s or store()
	if type(rec) ~= "table" then return false, "owner" end
	local kind, seller, _, bidder = Auction.Parse(rec.id)
	if kind == "A" then
		if not validAuction(rec, s, seller) or ns.Config.EstimateSize(rec) > Auction.AUCTION_BYTES then return false, "owner" end
		if rec.state == "sold" and not placed(s, rec) then return false, "wait" end   -- AUC-06
		return true
	end
	if kind ~= "B" then return false, "owner" end
	if not (onlyFields(rec, BID_FIELDS) and BID_STATES[rec.state] and int(rec.amount, 1, Auction.GOLD_MAX)
		and int(rec.at, 1, 4294967295) and type(rec.time) == "number" and rec.at <= rec.time + Auction.SKEW
		and s:SameAccount(bidder, rec.author) and not s:SameAccount(seller, bidder)
		and ns.Config.EstimateSize(rec) <= Auction.BID_BYTES) then
		return false, "owner"
	end
	if rec.at > now() + Auction.SKEW then return false, "future" end                -- AUC-05
	if not s:Get(Auction.SET, auctionIdOf(rec.id)) then return false, "wait" end    -- AUC-04
	return true
end

-- The time the deal of auction `a` closed (sold to the character of bid `b`, and that bid done), or nil.
function Auction.ClosedAt(a, b)
	if not (a and b and a.state == "sold" and b.state == "done") then return nil end
	local _, _, _, bidder = Auction.Parse(b.id)
	if a.with ~= bidder or auctionIdOf(b.id) ~= a.id then return nil end
	return max(a.time or 0, b.time or 0)
end

function Auction.Transition(held, rec)
	if type(held) ~= "table" or store().Compare(rec, held) <= 0 then return true end   -- the store keeps the one it holds
	local kind = Auction.Parse(rec.id)
	local closed
	if kind == "A" then
		for _, key in ipairs(LOCKED) do
			if rec[key] ~= held[key] then return false, "locked" end
		end
		if held.state == "withdrawn" and rec.state ~= "withdrawn" then return false, "locked" end
		if (held.state == "sold" or held.state == "unsold") and rec.state ~= "sold" and rec.state ~= "unsold" then
			return false, "locked"
		end
		if held.state == "sold" and not (rec.state == "sold" and rec.with == held.with and rec.price == held.price) then
			closed = Auction.ClosedAt(held, store():Get(Auction.SET, Auction.BidId(held.id, held.with)))
		end
	else
		if rec.amount < held.amount or rec.at < held.at then return false, "locked" end   -- AUC-03: only up
		if held.state == "done" and rec.state ~= "done" then
			closed = Auction.ClosedAt(store():Get(Auction.SET, auctionIdOf(held.id)), held)
		end
	end
	if closed and (rec.time or 0) > closed + lockGrace() then return false, "locked" end
	return true
end

-- The store calls this for every record it took: a bid heard first hand on GUILD is the bidder's own live broadcast,
-- and its arrival is kept for the skew rule. Anything else (a whisper, a relay) keeps no arrival. `held` is the revision
-- the store held before: a revision with the same `at` and amount is the winner's "Deal done" or "Take back", not a new
-- click, and keeps the arrival of the bid as it was (ECO-02); a "done" revision is never a click either.
function Auction.Arrived(rec, ctx, held)
	local kind = Auction.Parse(type(rec) == "table" and rec.id or nil)
	if kind ~= "B" then return end
	local book = local_("arrived", true)
	if not book then return end
	if (type(held) == "table" and held.at == rec.at and held.amount == rec.amount) or rec.state == "done" then
		local a = book[rec.id]
		if a then a.r = rec.rev end
		return
	end
	local member = ctx and ctx.member
	if member == nil and ctx and ctx.sender then member = store():Member(ctx.sender) end
	local live = ctx ~= nil and ctx.dist == "GUILD" and type(member) == "table" and type(member.guid) == "string"
		and store():SameAccount(member.guid, rec.author)
	if live then book[rec.id] = { r = rec.rev, t = now() } else book[rec.id] = nil end
end

-- The time a bid counts at on this client.
function Auction.EffectiveAt(b)
	local book = local_("arrived")
	local a = book and book[b.id]
	if a and a.r == b.rev and type(a.t) == "number" and b.at < a.t - Auction.SKEW then return a.t end
	return b.at
end

-- AUC-04, AUC-06: the bids that arrived before their auction and the sold records that arrived before their bid, tried
-- again when what they wait for does.
Auction.waiting = {}
local retrying = {}   -- auction id -> true while a Retry started by Auction.Wait runs

local function auctionOfWaiting(rec)
	return Auction.Parse(rec.id) == "B" and auctionIdOf(rec.id) or rec.id
end

function Auction.Wait(rec, ctx)
	local list = Auction.waiting
	for i = #list, 1, -1 do
		if list[i].rec.id == rec.id then
			if store().Compare(list[i].rec, rec) > 0 then return end   -- the newer revision is the one waiting
			table.remove(list, i)
		end
	end
	list[#list + 1] = { rec = store().Copy(rec), sender = ctx and ctx.sender, dist = ctx and ctx.dist, at = compat().Now() }
	while #list > Auction.WAIT_MAX do table.remove(list, 1) end
	-- a bid that waits for an auction whose sold record waits for it: the two are tried together
	local auctionId = auctionOfWaiting(rec)
	if auctionId == rec.id or retrying[auctionId] then return end
	for _, w in ipairs(list) do
		if w.rec.id == auctionId then
			retrying[auctionId] = true
			Auction.Retry(auctionId)
			retrying[auctionId] = nil
			return
		end
	end
end

-- The bids first: a sold record reads them, held or still waiting.
function Auction.Retry(auctionId)
	local list, mine = Auction.waiting, {}
	for i = #list, 1, -1 do
		if auctionOfWaiting(list[i].rec) == auctionId then table.insert(mine, 1, table.remove(list, i)) end
	end
	local taken = 0
	for _, kind in ipairs({ "B", "A" }) do
		for _, w in ipairs(mine) do
			if Auction.Parse(w.rec.id) == kind and compat().Now() - w.at <= Auction.WAIT
				and store():Accept(Auction.SET, w.rec, { sender = w.sender, dist = w.dist }) == true then
				taken = taken + 1
			end
		end
	end
	return taken
end

-- Retention: an auction and its bids go KEEP_DAYS after the end, or after the deal closed.
function Auction.Expired(rec, t)
	local kind = Auction.Parse(type(rec) == "table" and rec.id or nil)
	if not kind then return true end
	local s, keep = store(), Auction.KEEP_DAYS * DAY
	if kind == "B" then
		local a = s:Get(Auction.SET, auctionIdOf(rec.id))
		if a then return Auction.Expired(a, t) end
		return (rec.time or 0) < t - Auction.HOURS_MAX * HOUR - Auction.SETTLE - keep
	end
	local base = rec.ends or 0
	if rec.state == "sold" and type(rec.with) == "string" then
		local at = Auction.ClosedAt(rec, s:Get(Auction.SET, Auction.BidId(rec.id, rec.with)))
		if at and at > base then base = at end
	end
	return base < t - keep
end

---------------------------------------------------------------------------------------------------------------------
-- Rate
---------------------------------------------------------------------------------------------------------------------
local received, written = {}, {}

local function recent(list, t)
	local keep = {}
	for _, at in ipairs(list or {}) do if at > t - HOUR then keep[#keep + 1] = at end end
	return keep
end

function Auction.Within(rec)
	if type(rec) ~= "table" then return true end
	local t, at = now(), rec.time or 0
	if at <= t - HOUR then return true end
	local list = recent(received[rec.author], t)
	received[rec.author] = list
	if #list >= Auction.WRITES_PER_HOUR then return false end
	list[#list + 1] = at
	return true
end

function Auction:ResetRates() received, written = {}, {} end

---------------------------------------------------------------------------------------------------------------------
-- The rule
---------------------------------------------------------------------------------------------------------------------
-- The records held, as a list of { id, record }: it does not change while a read in slices walks it (#686).
local function heldRecords()
	local out = {}
	for id, rec in pairs(store():Records(Auction.SET)) do out[#out + 1] = { id, rec } end
	return out
end

-- The bids held, by auction id. `records`, `yield`: of a read in slices.
local function bidsByAuction(records, yield)
	local out = {}
	for _, r in ipairs(records or heldRecords()) do
		local id, rec = r[1], r[2]
		if yield then yield() end
		if Auction.Parse(id) == "B" then
			local a = auctionIdOf(id)
			out[a] = out[a] or {}
			out[a][#out[a] + 1] = rec
		end
	end
	return out
end

-- The bids that count, as { guid, amount, at, rec }, best first (SPEC-17 §9.3 points 1 and 2). `eff` gives the time a bid
-- counts at (default: Auction.EffectiveAt).
function Auction.Valid(a, bids, eff)
	eff = eff or Auction.EffectiveAt
	local _, seller = Auction.Parse(a.id)
	local out = {}
	for _, b in ipairs(bids or {}) do
		local _, _, _, bidder = Auction.Parse(b.id)
		local at = eff(b)
		if bidder and b.amount >= a.start and at <= a.ends and not store():SameAccount(seller, bidder) then
			out[#out + 1] = { guid = bidder, amount = b.amount, at = at, rec = b }
		end
	end
	sort(out, function(x, y)
		if x.amount ~= y.amount then return x.amount > y.amount end
		if x.at ~= y.at then return x.at < y.at end
		return x.guid < y.guid
	end)
	return out
end

function Auction.Best(a, bids, eff) return Auction.Valid(a, bids, eff)[1] end

-- The next bidder after a "Not sold" (#469): the first of `valid` below the winner `best`, or below `tried` (the bidder
-- the seller last sold to) when that one is further down; never a character of their accounts. Nil when there is none.
function Auction.Next(valid, best, tried)
	if not best then return nil end
	local from, found = 0, false
	for i, v in ipairs(valid) do
		if v.guid == best.guid then found = true end
		if v.guid == best.guid or v.guid == tried then from = i end
	end
	for i = from + 1, #valid do
		local v = valid[i]
		-- a winner fixed here whose bid no longer counts: only bids that do not beat it
		if (found or v.amount <= best.amount) and not store():SameAccount(best.guid, v.guid)
			and not (tried and store():SameAccount(tried, v.guid)) then
			return v
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function entryOf(guid) return ns.Roster and ns.Roster:ByGUID(guid) or nil end

local function nameOf(guid)
	local e = entryOf(guid)
	return e and (e.short or e.name) or "?"
end
Auction.NameOf = nameOf

local function own(guid)
	local mine = me()
	return mine ~= nil and guid ~= nil and store():SameAccount(mine, guid)
end

local function itemName(item)
	if ns.Wishlist and ns.Wishlist.ItemName then return (ns.Wishlist.ItemName(item)) end
	local info = compat().Item.Info(item)
	return info and info.name or tostring(item)
end

-- The auctions this session held while they were still open: auction id -> server time first held. In memory only, so
-- empty after every login and /reload (ECO-01).
local live = {}

-- The winner this client fixed at the end of the settling, when this session held the auction open: it heard the whole
-- settling. A client back after the end has no say here and computes the winner from the bids (ECO-01).
local function frozenOf(a, best, t)
	if t < a.ends + Auction.SETTLE then return nil end
	local book = local_("frozen")
	local held = book and book[a.id]
	if held then return held end
	local first = live[a.id]
	if not (first and first <= a.ends) then return nil end
	book = local_("frozen", true)
	if not book then return nil end
	held = { w = best and best.guid or false, p = best and best.amount or 0 }
	book[a.id] = held
	return held
end

-- What the viewer may do with a row now: { { action, guid?, amount? } }.
function Auction.Allowed(row)
	local out = {}
	local function add(action, guid, amount) out[#out + 1] = { action = action, guid = guid, amount = amount } end
	local st = row.state
	if st == "withdrawn" or st == "closed" then return out end
	if row.mine then
		if st == "open" and row.bidCount == 0 then add("withdraw") end
		if (st == "ended" or st == "unsold") and row.best then add("sell", row.best.guid) end
		if st == "unsold" and row.nextBid then add("next", row.nextBid.guid, row.nextBid.amount) end
		if st == "ended" or st == "sold" then add("unsold") end
		return out
	end
	if st == "open" then add("bid") end
	local my = row.my
	if my and row.winner and own(row.winner) and (st == "ended" or st == "sold") then
		if my.state == "done" then add("unconfirm", my.guid) else add("confirm", my.guid) end
	end
	return out
end

-- One auction as the views use it, or nil for a record that is not an auction.
-- row.state: "open" | "closing" | "ended" (the seller's word missing) | "sold" | "closed" | "unsold" | "withdrawn"
function Auction:Row(a, t, bids)
	local kind, seller = Auction.Parse(type(a) == "table" and a.id or nil)
	if kind ~= "A" then return nil end
	t = t or now()
	bids = bids or bidsByAuction()[a.id] or {}
	local valid = Auction.Valid(a, bids)
	local best = valid[1]
	local state
	if a.state == "withdrawn" then state = "withdrawn"
	elseif a.state == "sold" then state = "sold"
	elseif a.state == "unsold" then state = "unsold"
	elseif t < a.ends then
		state = "open"
		live[a.id] = live[a.id] or t
	elseif t < a.ends + Auction.SETTLE then state = "closing"
	else state = "ended" end
	-- after the settling the winner is fixed (the one frozen here), and the seller's record has the last word
	if state == "ended" or state == "unsold" then
		local frozen = frozenOf(a, best, t)
		if frozen then
			best = nil
			if frozen.w then
				for _, v in ipairs(valid) do if v.guid == frozen.w then best = v end end
				best = best or { guid = frozen.w, amount = frozen.p, at = a.ends }
			end
		end
	elseif state == "sold" then
		frozenOf(a, best, t)
	end
	local winner, price = nil, nil
	if state == "sold" then winner, price = a.with, a.price
	elseif state == "ended" and best then winner, price = best.guid, best.amount end
	local my, closedAt = nil, nil
	for _, b in ipairs(bids) do
		local _, _, _, bidder = Auction.Parse(b.id)
		if own(bidder) and (not my or (b.time or 0) > (my.time or 0)) then
			my = { guid = bidder, amount = b.amount, at = b.at, state = b.state, time = b.time or 0, rev = b.rev }
		end
		if state == "sold" and bidder == a.with then closedAt = Auction.ClosedAt(a, b) end
	end
	if closedAt then state = "closed" end
	local e = entryOf(seller)
	local row = {
		id = a.id, rec = a, seller = seller, sellerName = nameOf(seller), online = e ~= nil and e.online == true,
		item = a.item, itemName = itemName(a.item), count = a.count, start = a.start, step = a.step, note = a.note,
		ends = a.ends, left = max(0, a.ends - t), state = state, best = best, bestName = best and nameOf(best.guid) or nil,
		bidCount = #bids, validCount = #valid, winner = winner, winnerName = winner and nameOf(winner) or nil,
		price = price, my = my, mine = own(seller), closedAt = closedAt, posted = a.time or 0,
	}
	row.minBid = best and (state == "open" or state == "closing") and best.amount + a.step or a.start
	if row.mine and state == "unsold" then
		local tried = local_("tried")
		row.nextBid = Auction.Next(valid, best, tried and tried[a.id])
	end
	row.actions = Auction.Allowed(row)
	return row
end

function Auction:Get(id)
	if not (Auction.Enabled() and inGuild() and id) then return nil end
	return self:Row(store():Get(Auction.SET, id))
end

-- Every auction held. `yield` (a job of the executor, #686): called between two records.
local function rows(t, yield)
	local out = {}
	if not (Auction.Enabled() and inGuild()) then return out end
	t = t or now()
	local records = heldRecords()
	local bids = bidsByAuction(records, yield)
	for _, r in ipairs(records) do
		if yield then yield() end
		local row = Auction:Row(r[2], t, bids[r[1]] or {})
		if row then out[#out + 1] = row end
	end
	return out
end

local RUNNING = { open = 1, closing = 1, ended = 2, sold = 2, unsold = 3, closed = 3 }

-- The auctions shown: running first (ending soonest first), then the ended ones (newest end first); withdrawn ones and the
-- auctions of hidden board authors left out (the player's own always shown). opts = { search, t }.
function Auction:List(opts)
	opts = opts or {}
	local needle = type(opts.search) == "string" and opts.search ~= "" and Fold(opts.search) or nil
	local hidden = ns.Board and function(guid) return ns.Board:IsHidden(guid) end or function() return false end
	local out = {}
	for _, row in ipairs(rows(opts.t)) do
		local keep = row.state ~= "withdrawn" and (row.mine or not hidden(row.seller))
		if keep and needle then
			keep = Fold(row.itemName):find(needle, 1, true) ~= nil or Fold(row.sellerName):find(needle, 1, true) ~= nil
		end
		if keep then out[#out + 1] = row end
	end
	sort(out, function(a, b)
		local ra, rb = RUNNING[a.state] or 4, RUNNING[b.state] or 4
		if ra ~= rb then return ra < rb end
		if ra == 1 and a.ends ~= b.ends then return a.ends < b.ends end
		if a.ends ~= b.ends then return a.ends > b.ends end
		return a.id < b.id
	end)
	return out
end

function Auction:OpenCount()
	local n = 0
	for _, row in ipairs(rows()) do
		if row.mine and (row.state == "open" or row.state == "closing") then n = n + 1 end
	end
	return n
end

function Auction:OfMember(guid)
	local out = {}
	for _, row in ipairs(self:List()) do
		if row.seller == guid and row.state == "open" then out[#out + 1] = row end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The seller's bags (SPEC-17 §9.1: no GDKP, only the seller's own items)
---------------------------------------------------------------------------------------------------------------------
-- { [item] = { free = n, bound = n } } of the bags 0-5 of this character. A slot whose binding the client does not say
-- counts as free [verify].
function Auction.BagItems()
	local C, out = compat().Container, {}
	if not C then return out end
	for _, bag in ipairs(C.BAGS) do
		for slot = 1, C.Slots(bag) do
			local id, n, bound = C.Item(bag, slot)
			if id then
				local e = out[id]
				if not e then e = { free = 0, bound = 0 } out[id] = e end
				if bound then e.bound = e.bound + n else e.free = e.free + n end
			end
		end
	end
	return out
end

-- The items that may be listed now: { { item, name, count } } sorted by name.
function Auction.Listable()
	local out = {}
	for item, e in pairs(Auction.BagItems()) do
		if e.free > 0 then out[#out + 1] = { item = item, name = itemName(item), count = e.free } end
	end
	sort(out, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.item < b.item end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function put(id, fields)
	local t = now()
	written = recent(written, t)
	if #written >= Auction.WRITES_PER_HOUR then return nil, "rate" end
	local rec, why = store():Put(Auction.SET, id, fields)
	if rec then written[#written + 1] = t end
	return rec, why
end

local function nextNumber(seller)
	local e = econ()
	local highest = e and tonumber(e.aucNext) or 0
	for id in pairs(store():Records(Auction.SET)) do
		local kind, guid, n = Auction.Parse(id)
		if kind == "A" and guid == seller and n > highest then highest = n end
	end
	return highest + 1
end

local function ready()
	if not Auction.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	return true
end

-- A new auction of the connected character. Why: "off", "guild", "item", "bound" (only a bound one in the bags), "bags"
-- (not in the bags, or fewer), "count", "start", "step", "hours", "note", "limit" (MAX_OPEN), "rate", or a reason of
-- Store:Put.
function Auction:Post(spec)
	local ok, why = ready()
	if not ok then return nil, why end
	spec = type(spec) == "table" and spec or {}
	if not int(spec.item, 1, 2147483647) then return nil, "item" end
	local count = spec.count == nil and 1 or tonumber(spec.count)
	if not int(count, 1, Auction.QTY_MAX) then return nil, "count" end
	local inBags = Auction.BagItems()[spec.item]
	if not inBags or inBags.free == 0 then return nil, inBags and inBags.bound > 0 and "bound" or "bags" end
	if count > inBags.free then return nil, "bags" end
	local start = tonumber(spec.start)
	if not int(start, 1, Auction.GOLD_MAX) then return nil, "start" end
	local step = spec.step == nil and 1 or tonumber(spec.step)
	if not int(step, 1, Auction.STEP_MAX) then return nil, "step" end
	local hours = spec.hours == nil and Auction.HOURS or tonumber(spec.hours)
	if not int(hours, Auction.HOURS_MIN, Auction.HOURS_MAX) then return nil, "hours" end
	local note = Auction.Clean(spec.note)
	if #note > Auction.NOTE_MAX then return nil, "note" end
	if self:OpenCount() >= Auction.MAX_OPEN then return nil, "limit" end
	local seller = me()
	local n = nextNumber(seller)
	local rec, w = put(Auction.AuctionId(seller, n), { item = spec.item, count = count, start = start, step = step,
		ends = floor(now() + hours * HOUR), note = note ~= "" and note or nil, state = "open" })
	if not rec then return nil, w end
	local e = econ()
	if e then e.aucNext = n end
	return rec
end

-- A bid (or a raise) of the connected character. Why: "off", "guild", "missing", "own" (the seller's account), "closed"
-- (not running any more), "amount" (not whole gold, or too high), "low" (below the start or the best + step: SPEC-17 §9.3
-- point 3), "raise" (not above the own bid), "rate", or a reason of Store:Put.
function Auction:Bid(id, amount)
	local ok, why = ready()
	if not ok then return nil, why end
	local row = self:Get(id)
	if not row then return nil, "missing" end
	if row.mine then return nil, "own" end
	if row.state ~= "open" then return nil, "closed" end
	amount = tonumber(amount)
	if not int(amount, 1, Auction.GOLD_MAX) then return nil, "amount" end
	if amount < row.minBid then return nil, "low" end
	local bidId = Auction.BidId(id, me())
	local held = store():Get(Auction.SET, bidId)
	if held and amount <= held.amount then return nil, "raise" end
	return put(bidId, { amount = amount, at = floor(now()), state = "bid" })
end

-- One step of the seller or the winner. Why: "off", "guild", "missing", "state", "rate", or a reason of Store:Put.
function Auction:Act(id, action, guid)
	local ok, why = ready()
	if not ok then return false, why end
	local row = self:Get(id)
	if not row then return false, "missing" end
	local allowed = nil
	for _, a in ipairs(row.actions) do
		if a.action == action and (guid == nil or a.guid == nil or a.guid == guid) then allowed = allowed or a end
	end
	if not allowed or action == "bid" then return false, "state" end
	local rec, w
	if row.mine then
		local fields = store().Copy(row.rec)
		fields.id, fields.author, fields.rev, fields.time, fields.with, fields.price = nil, nil, nil, nil, nil, nil
		if action == "withdraw" then fields.state = "withdrawn"
		elseif action == "sell" then
			fields.state, fields.with, fields.price = "sold", allowed.guid, row.best and row.best.amount or row.start
		elseif action == "next" then
			fields.state, fields.with, fields.price = "sold", allowed.guid, allowed.amount
		else fields.state = "unsold" end
		rec, w = put(id, fields)
		if rec and fields.with then
			local tried = local_("tried", true)
			if tried then tried[id] = fields.with end
		end
	else
		local bidId = Auction.BidId(id, allowed.guid)
		local held = store():Get(Auction.SET, bidId)
		if not held then return false, "state" end
		rec, w = put(bidId, { amount = held.amount, at = held.at, state = action == "confirm" and "done" or "bid" })
	end
	if not rec then return false, w end
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- The Action Center (SPEC-17 §9.5): the seller and the winner, until the deal is closed
---------------------------------------------------------------------------------------------------------------------
local function openAuction(id)
	return function() ns.Pages.Ask("auction", id) end
end

function Auction:ActionRows(t, yield)
	local L, out = ns.L, {}
	for _, row in ipairs(rows(t, yield)) do
		if yield then yield() end
		local id = row.id
		local function add(prefix, urgency, who, title)
			out[#out + 1] = { key = prefix .. ":" .. id, urgency = urgency, time = row.ends, who = who, title = title,
				mark = row.state, open = openAuction(id),
				quick = ns.Pages.Ask("quick.auction", row, prefix) }
		end
		local what = L["ORD_ITEM"]:format(row.count, row.itemName)
		if row.mine and row.state == "ended" then
			add("sell", 2, row.winnerName, row.winner and L["AUC_ACT_SELL"]:format(what, row.winnerName, row.price)
				or L["AUC_ACT_NOBID"]:format(what))
		elseif row.mine and row.state == "sold" then
			add("wait", 1, row.winnerName, L["AUC_ACT_WAIT"]:format(what, row.winnerName))
		elseif not row.mine and row.winner and own(row.winner) and (row.state == "ended" or row.state == "sold") then
			add("won", row.my and row.my.state == "done" and 1 or 2, row.sellerName,
				L["AUC_ACT_WON"]:format(what, row.price, row.sellerName))
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (SPEC-17 §9.5): once each, also after a /reload or another login
---------------------------------------------------------------------------------------------------------------------
local function centre()
	local N = ns.Notify
	return N and N.Enabled() and N or nil
end

local function seenBook()
	if not inGuild() then return nil end
	local N = centre()
	if N then return N:Seen("auctions") end
	return local_("told", true)
end

-- The notices an auction gives this account now: { key, kind, text, args, entry? (the key of the history entry) }.
local function noticesOf(row)
	local out = {}
	local function add(key, kind, text, ...)
		out[#out + 1] = { key = row.id .. ":" .. key, kind = kind, text = text, args = { ... } }
	end
	local what = ns.L["ORD_ITEM"]:format(row.count, row.itemName)
	-- the seller: one entry per auction while unread (NTF-07), so the entry's key is not the book's
	if row.mine and (row.state == "open" or row.state == "closing") and row.best and not own(row.best.guid) then
		add("bid:" .. row.best.amount, "bid", "AUC_NOTE_BID", what, row.bestName, row.best.amount)
		out[#out].entry = row.id .. ":bid"
	end
	local my = row.my
	if my and (row.state == "open" or row.state == "closing") and row.best and not own(row.best.guid) then
		add("outbid:" .. tostring(my.rev), "outbid", "AUC_NOTE_OUTBID", what, row.bestName, row.best.amount)
	end
	if not row.mine and row.winner and own(row.winner) and (row.state == "ended" or row.state == "sold") then
		add("won", "won", "AUC_NOTE_WON", what, row.price, row.sellerName)
	end
	if row.mine and row.state == "ended" then
		if row.winner then add("ended", "ended", "AUC_NOTE_ENDED", what, row.winnerName, row.price)
		else add("ended", "ended", "AUC_NOTE_NOBID", what) end
	end
	return out
end

local chat = { pending = {}, timer = false, epoch = 0 }

local function flushChat()
	chat.timer = false
	local list = chat.pending
	chat.pending = {}
	if #list == 0 or not ns.addon then return end
	for i = 1, min(#list, Auction.MAX_LINES) do ns.addon:Print(list[i]) end
	if #list > Auction.MAX_LINES then ns.addon:Print(ns.L["NOTICE_MORE"]:format(#list - Auction.MAX_LINES)) end
end

local function say(text)
	chat.pending[#chat.pending + 1] = text
	if chat.timer then return end
	chat.timer = true
	local epoch = chat.epoch
	if not compat().After(Auction.NOTICE_WAIT, function() if epoch == chat.epoch then flushChat() end end) then flushChat() end
end

-- Gives the notices of one auction (or of all, `id` nil) not given yet. Returns how many.
function Auction:Notices(id)
	if not Auction.Enabled() then return 0 end
	local book = seenBook()
	if not book then return 0 end
	local list
	if id then
		local row = self:Get(id)
		list = row and { row } or {}
	else
		list = rows()
	end
	local N, posted = centre(), 0
	for _, row in ipairs(list) do
		for _, n in ipairs(noticesOf(row)) do
			if not book[n.key] then
				book[n.key] = true
				posted = posted + 1
				if N then
					local aid, kind = row.id, n.kind
					N:Post("auctions", n.kind, { key = n.entry or n.key, text = n.text, args = n.args, view = "market", page = "board",
						still = function()
							local held = Auction:Get(aid)
							if not held then return false end
							if kind == "outbid" or kind == "bid" then return held.state == "open" or held.state == "closing" end
							return held.state ~= "withdrawn"
						end })
				else
					say(ns.L[n.text]:format(unpack(n.args)))
				end
			end
		end
	end
	return posted
end

-- The first run of a guild: everything held counts as told. The local keys of auctions that are gone are dropped.
function Auction:Baseline()
	if not Auction.Enabled() then return end
	local s = store()
	local e = econ()
	if e and type(e.auc) == "table" then
		for part, book in pairs(e.auc) do
			if type(book) == "table" then
				for key in pairs(book) do
					local id = type(key) == "string" and (key:match("^(A:[^:]+:%d+)") or (key:match("^B:") and auctionIdOf(key)))
					if id and not s:Get(Auction.SET, id) then book[key] = nil end
				end
			end
		end
	end
	local book = seenBook()
	if not book or book.__baseline then return end
	for _, row in ipairs(rows()) do
		for _, n in ipairs(noticesOf(row)) do book[n.key] = true end
	end
	book.__baseline = true
end

---------------------------------------------------------------------------------------------------------------------
-- Debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- Counts only (SPEC-09 §6).
function Auction:DebugLines()
	local auctions, bids, running = 0, 0, 0
	for id in pairs(inGuild() and store():Records(Auction.SET) or {}) do
		local kind = Auction.Parse(id)
		if kind == "A" then auctions = auctions + 1 elseif kind == "B" then bids = bids + 1 end
	end
	for _, row in ipairs(rows()) do if row.state == "open" or row.state == "closing" then running = running + 1 end end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[Auction.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Auctions: %d auction(s) (%d running), %d bid(s), %d waiting for their auction; refused: %s"):format(
		auctions, running, bids, #Auction.waiting, #reasons > 0 and concat(reasons, ", ") or "none") }
end

local tick = { epoch = 0 }

-- Every TICK seconds: an auction that ends or settles changes by the clock alone.
local function schedule()
	local epoch = tick.epoch
	compat().After(Auction.TICK, function()
		if epoch ~= tick.epoch or not Auction.Enabled() then return end
		if inGuild() then
			Auction:Notices()
			emit("AUCTION_CHANGED", nil)
		end
		schedule()
	end)
end

function Auction:Start()
	tick.epoch = tick.epoch + 1
	if Auction.Enabled() then schedule() end
end

function Auction:Reset()
	Auction.waiting = {}
	chat.pending, chat.timer, chat.epoch = {}, false, chat.epoch + 1
end

local function onStoreChanged(set, id)
	if set ~= Auction.SET then return end
	local kind = Auction.Parse(id)
	if not kind then return emit("AUCTION_CHANGED", nil) end
	local auctionId = kind == "B" and auctionIdOf(id) or id
	if #Auction.waiting > 0 then Auction.Retry(auctionId) end
	emit("AUCTION_CHANGED", auctionId)
	Auction:Notices(auctionId)
end

if ns.Actions then
	ns.Actions:Register("auctions", { label = "ACT_PROVIDER_AUCTIONS", order = 23, feature = "auctions",
		visible = function() return Auction.Enabled() end,
		events = { "AUCTION_CHANGED", "ROSTER_UPDATED", "ACCOUNTS_UPDATED" },
		items = function(t, yield) return Auction:ActionRows(t, yield) end })
end

if ns.Notify then
	ns.Notify:Register("auctions", { label = "ACT_PROVIDER_AUCTIONS", order = 23, feature = "auctions",
		open = function(entry)
			local id = type(entry.key) == "string" and entry.key:match("^(A:[^:]+:%d+):") or nil
			ns.Pages.Ask("auction", id)
		end,
		kinds = {
			{ id = "bid", level = "normal", off = "SET_NOTICE_AUCTIONS_BID", group = "AUC_NOTICE_BID_MANY" },
			{ id = "outbid", level = "normal", off = "SET_NOTICE_AUCTIONS_OUTBID", group = "AUC_NOTICE_OUTBID_MANY" },
			{ id = "won", level = "normal", off = "SET_NOTICE_AUCTIONS_WON", group = "AUC_NOTICE_WON_MANY" },
			{ id = "ended", level = "normal", off = "SET_NOTICE_AUCTIONS_ENDED", group = "AUC_NOTICE_ENDED_MANY" },
		} })
end

if ns.addon then
	ns.addon.Auction = Auction
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", onStoreChanged)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Auction:Reset()
			if key then Auction:Baseline() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not Auction.Enabled() then return end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Auctions", function() return Auction:DebugLines() end) end
			Auction:Baseline()
			Auction:Start()
		end)
	end
end
