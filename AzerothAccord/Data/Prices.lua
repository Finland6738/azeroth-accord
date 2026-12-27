-- Prices: Accord's own auction prices, read from the game's auction house and kept on this computer only (M13.4, own
-- prices since the fix of 2026-11-28; SPEC-17 §5.7; ECO-01, ECO-06; ADR 0028). Reused by M17. Lua 5.1.
--
-- No other addon is read or needed (SPEC-19 COM-09): the prices come from C_AuctionHouse (Core/Compat.lua
-- Compat.AuctionHouse, every call in the Forever dump), in two ways:
--   the full scan   the player presses "Scan auction house" while the auction house is open, never Accord by itself:
--                   ReplicateItems, then on REPLICATE_ITEM_LIST_UPDATE every row is read (BATCH rows a frame) and the
--                   lowest buyout per unit of each item is kept. The server allows one full scan per 15 minutes for every
--                   addon together: Accord asks at most once per SCAN_EVERY seconds (on this account, any character), and
--                   a scan with no answer in TIMEOUT seconds is "refused" (another addon may have scanned) [verify].
--   what you look at  the results the player already browses (AUCTION_HOUSE_BROWSE_RESULTS_UPDATED: the minimum
--                   price of each row) and the commodity results (COMMODITY_SEARCH_RESULTS_UPDATED: the lowest unit
--                   price): the fallback when the full scan is refused, and a newer price in any case.
-- Accord never buys, bids, posts or cancels (ECO-01): those functions are never named here.
--
-- Config.db.account.prices = { asked = server time of the last full scan asked (any realm),
--     by = { ["<realm key>|<faction>"] = { p = { [item] = copper per unit }, t = { [item] = server time seen },
--     scan = time of the last full scan read, rows = how many rows it read } } }
-- Per realm and faction (each has its own auction house); prices older than KEEP_DAYS are dropped at login. Never a
-- record, never sent, never in a summary or the backup: no traffic at all. "Delete guild data" leaves them (they belong
-- to no guild).
--
--   Prices:Level() -> 0 | 1          1 when the switch is on and this realm and faction have at least one price
--   Prices:Available() -> level == 1
--   Prices:Get(item) -> copper, age (whole days), at (server time seen) | nil
--   Prices:Count() -> how many prices this realm and faction have, the time of the last full scan read
--   Prices:CanScan() -> true | false, why ("off", "demo", "closed", "scanning", "wait"), seconds left for "wait"
--   Prices:Scan() -> true | false, why                      the button calls it (the tests too)
--   Prices:ScanState() -> { open, scanning, result, wait, scan, count, since, timeout, read, total }
--                                    result: nil, "done", "refused", "closed"; since: when the scan was asked (Compat.Now)
--   Prices.STALE = 7                 a price older than this many days is shown dimmed
--   Prices:Subscribe(fn)             the one reader's second user (M35.3, SPEC-32 §5): fn("start"), fn("row", item, count,
--                                    buyout, level, quality) for each row, fn("batch", read, total), then fn(result)
-- Switch: Core/Features.lua "econ" (off: nothing is read, nothing is asked). Bus: PRICES_CHANGED() when prices were
-- written; PRICES_SCAN() when the auction house opened or closed or a full scan started or ended.
local ADDON_NAME, ns = ...
ns = ns or {}
local Prices = {}
ns.Prices, ns.modules = Prices, ns.modules or {}
ns.modules.Prices = Prices

local type, pairs, floor, max = type, pairs, math.floor, math.max

Prices.STALE = 7            -- days: an older price is dimmed
Prices.SCAN_EVERY = 900     -- seconds between two full scans: the server's limit, shared by every addon
Prices.TIMEOUT = 60         -- seconds without the list: the scan was refused [verify on Forever]
Prices.BATCH = 500          -- replicate rows read per frame
Prices.KEEP_DAYS = 30       -- older prices are dropped at login
Prices.DAY = 86400
Prices.EVENTS = { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
	"AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED" }

local state
local function resetState()
	state = { open = false, scanning = nil, result = nil, epoch = ((state and state.epoch) or 0) + 1, scans = 0,
		refused = 0, seen = 0 }
	Prices.state = state
end
resetState()

local function compat() return ns.Compat end
local function AH() return ns.Compat.AuctionHouse end
local function now() return compat().ServerTime() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function Prices.Enabled() return ns.Features ~= nil and ns.Features.On("econ") end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- The saved table
---------------------------------------------------------------------------------------------------------------------
local function root(create)
	local account = ns.Config and ns.Config.db and ns.Config.db.account
	if not account then return nil end
	if type(account.prices) ~= "table" then
		if not create then return nil end
		account.prices = {}
	end
	local r = account.prices
	if type(r.by) ~= "table" then
		if not create then return nil end
		r.by = {}
	end
	return r
end

function Prices.Key()
	local P = compat().Player
	return P.RealmKey() .. "|" .. (P.Faction() or "?")
end

local function set(create)
	local r = root(create)
	if not r then return nil end
	local key = Prices.Key()
	local s = r.by[key]
	if type(s) ~= "table" or type(s.p) ~= "table" or type(s.t) ~= "table" then
		if not create then return nil end
		s = { p = {}, t = {} }
		r.by[key] = s
	end
	return s
end

-- Writes the prices of `low` ({ [item] = copper per unit }) seen at `at`; the number written.
local function write(low, at)
	local s = set(true)
	if not s then return 0 end
	local n = 0
	for item, copper in pairs(low) do
		s.p[item], s.t[item] = copper, at
		n = n + 1
	end
	return n
end

-- Drops the prices older than KEEP_DAYS, in every realm and faction.
function Prices:Prune()
	local r = root(false)
	if not r then return 0 end
	local limit, dropped = now() - Prices.KEEP_DAYS * Prices.DAY, 0
	for key, s in pairs(r.by) do
		if type(s) ~= "table" or type(s.p) ~= "table" or type(s.t) ~= "table" then
			r.by[key] = nil
		else
			for item in pairs(s.p) do
				local t = s.t[item]
				if type(t) ~= "number" or t < limit then s.p[item], s.t[item], dropped = nil, nil, dropped + 1 end
			end
			if next(s.p) == nil then r.by[key] = nil end
		end
	end
	return dropped
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the prices
---------------------------------------------------------------------------------------------------------------------
function Prices:Count()
	local s = Prices.Enabled() and set(false)
	if not s then return 0, nil end
	local n = 0
	for _ in pairs(s.p) do n = n + 1 end
	return n, s.scan
end

function Prices:Level()
	if not Prices.Enabled() then return 0 end
	local s = set(false)
	return (s and next(s.p) ~= nil) and 1 or 0
end

function Prices:Available() return self:Level() == 1 end

function Prices:Get(item)
	if type(item) ~= "number" or not Prices.Enabled() then return nil end
	local s = set(false)
	local copper = s and s.p[item]
	if type(copper) ~= "number" or copper <= 0 then return nil end
	local at = s.t[item]
	if type(at) ~= "number" then return floor(copper), nil, nil end
	return floor(copper), floor(max(0, now() - at) / Prices.DAY), at
end

---------------------------------------------------------------------------------------------------------------------
-- The full scan
---------------------------------------------------------------------------------------------------------------------
local function asked()
	local r = root(false)
	return r and type(r.asked) == "number" and r.asked or nil
end

function Prices:CanScan()
	if not Prices.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if not state.open then return false, "closed" end
	if state.scanning then return false, "scanning" end
	local last = asked()
	if last then
		local left = last + Prices.SCAN_EVERY - now()
		if left > 0 then return false, "wait", left end
	end
	return true
end

function Prices:ScanState()
	local _, why, left = self:CanScan()
	local count, scan = self:Count()
	return { open = state.open, scanning = state.scanning, result = state.result, wait = why == "wait" and left or nil,
		scan = scan, count = count, since = state.since, timeout = Prices.TIMEOUT, read = state.read, total = state.total }
end

local subscribers = {}
function Prices:Subscribe(fn) subscribers[#subscribers + 1] = fn end
-- In a pcall: a subscriber that fails never stops the shopping list's scan.
local function tell(...)
	for i = 1, #subscribers do pcall(subscribers[i], ...) end
end

local function finish(result)
	state.scanning, state.result = nil, result
	state.epoch = state.epoch + 1          -- the timeout and the batches of this scan stop
	if result == "refused" then state.refused = state.refused + 1 end
	tell(result)
	emit("PRICES_SCAN")
end

function Prices:Scan()
	local ok, why = self:CanScan()
	if not ok then return false, why end
	local r = root(true)
	if not r then return false, "off" end
	r.asked = now()
	state.scans = state.scans + 1
	state.scanning, state.result = "waiting", nil
	state.since, state.read, state.total = compat().Now(), 0, 0
	state.epoch = state.epoch + 1
	local epoch = state.epoch
	tell("start")
	local call = AH().Replicate()
	if call ~= compat().AVAILABLE then
		finish("refused")
		return false, "refused"
	end
	compat().After(Prices.TIMEOUT, function()
		if epoch == state.epoch and state.scanning == "waiting" then finish("refused") end
	end)
	emit("PRICES_SCAN")
	return true
end

-- Reads the replicate list BATCH rows a frame; writes the lowest buyout per unit when the last row is read.
local function read()
	local total = AH().NumReplicate()
	if total <= 0 then return end            -- not there yet: wait for the next update (or the timeout)
	state.scanning, state.total = "reading", total
	emit("PRICES_SCAN")
	local epoch, low, index = state.epoch, {}, 0
	local function step()
		if epoch ~= state.epoch or state.scanning ~= "reading" then return end
		local last = math.min(index + Prices.BATCH, total) - 1
		for i = index, last do
			local item, count, buyout, level, quality = AH().ReplicateRow(i)
			tell("row", item, count, buyout, level, quality)
			if item and count and count > 0 and buyout and buyout > 0 then
				local unit = floor(buyout / count)
				if unit > 0 and (low[item] == nil or unit < low[item]) then low[item] = unit end
			end
		end
		index = last + 1
		state.read = index
		tell("batch", index, total)
		if index < total then
			if not compat().After(0, step) then return step() end
			return
		end
		write(low, now())
		local s = set(true)
		if s then s.scan, s.rows = now(), total end
		finish("done")
		emit("PRICES_CHANGED")
	end
	step()
end

---------------------------------------------------------------------------------------------------------------------
-- What the player looks at
---------------------------------------------------------------------------------------------------------------------
local function seen(low)
	if next(low) == nil then return end
	state.seen = state.seen + write(low, now())
	emit("PRICES_CHANGED")
end

function Prices:ReadBrowse()
	local low = {}
	for _, r in ipairs(AH().BrowseRows()) do
		if r.minPrice > 0 and (low[r.itemID] == nil or r.minPrice < low[r.itemID]) then low[r.itemID] = r.minPrice end
	end
	seen(low)
end

function Prices:ReadCommodity(item)
	local unit = AH().CommodityLowest(item)
	if unit then seen({ [item] = unit }) end
end

function Prices:OnEvent(event, arg)
	if not Prices.Enabled() then return end
	if event == "AUCTION_HOUSE_SHOW" then
		state.open, state.result = true, nil
		emit("PRICES_SCAN")
	elseif event == "AUCTION_HOUSE_CLOSED" then
		state.open = false
		if state.scanning then finish("closed") else emit("PRICES_SCAN") end
	elseif demo() then
		return                               -- the demo shows invented data (SPEC-17 §11): nothing real is written
	elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
		if state.scanning == "waiting" then read() end
	elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
		self:ReadBrowse()
	elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
		if type(arg) == "number" then self:ReadCommodity(arg) end
	end
end

function Prices:Reset() resetState() end

-- Counts only (SPEC-17 §11): never prices or items.
function Prices:DebugLines()
	local count, scan = self:Count()
	local r = root(false)
	local realms = 0
	for _ in pairs(r and r.by or {}) do realms = realms + 1 end
	return { ("Prices (own): %d here, %d realm-faction set(s), last full scan %s; auction house %s%s; %d scan(s) asked, %d refused, %d seen while browsing"):format(
		count, realms, scan and tostring(now() - scan) .. " s ago" or "never", state.open and "open" or "closed",
		state.scanning and (", " .. state.scanning) or "", state.scans, state.refused, state.seen) }
end

if ns.addon then
	ns.addon.Prices = Prices
	ns.EmbedEvents(Prices)
	for _, event in ipairs(Prices.EVENTS) do
		pcall(Prices.RegisterEvent, Prices, event, function(ev, arg) Prices:OnEvent(ev, arg) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Prices.Enabled() then
				Prices:Prune()
				if ns.addon.AddDebugSection then
					ns.addon:AddDebugSection("Prices", function() return Prices:DebugLines() end)
				end
			end
		end)
	end
end
