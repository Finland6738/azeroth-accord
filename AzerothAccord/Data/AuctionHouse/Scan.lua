-- AH.Scan (Data/AuctionHouse/Scan.lua): what the Auction house page keeps of a full scan (M35.3; SPEC-32 §4, §5, §12, ADR 0055,
-- requirements AH-01 to AH-04, AH-08, AH-13, AH-14). Lua 5.1.
--
-- One reader, two users: Data/Prices.lua is the only caller of ReplicateItems and the only owner of the 15-minute rule, of the
-- timeout and of the buttons. This module subscribes to the rows it reads (Prices:Subscribe) and asks the game for nothing but
-- the house that is open. It never starts a scan, and it never buys, bids, posts or cancels (AH-01).
--
-- The house is read at AUCTION_HOUSE_SHOW from the auctioneer (Compat.AuctionHouse.House), and once more at the start of the
-- scan when it was not told then; never from the character's faction. An unknown house is refused: nothing of that scan is
-- kept here (the shopping list's own prices are read as always).
--
-- Of the rows, one entry per item: p = the lowest buyout per unit (0 = none has a buyout), q = the units of all its rows, l and
-- ql = the first level and the first quality above 0 (a row whose item the client has not loaded may give 0). A row with no
-- item, or of a battle pet (all of them are the item PET_CAGE), is skipped and counted. No name of a seller or a bidder reaches
-- this file (AH-08). The list is then written as one text by AH.PutMap, in slices of the Executor (AH-14).
--
--   Scan:House() -> "alliance" | "neutral" | "horde" | nil     the house that is open now (nil: none, or unknown)
--   Scan:State() -> { phase, house, since, timeout, read, total, items, rows, skipped, left, bytes, seconds, why }
--       the progress of the last scan of this session, for the popup of M35.8; phase:
--         nil          no scan yet
--         "waiting"    asked, no list yet: since = GetTime of the press, timeout = the seconds it may take
--         "reading"    read of total rows
--         "building"   every row read, the text is being written: items
--         "done"       kept: items, rows, skipped, left (over the cap), bytes, seconds (from the press to the last row)
--         "refused"    the server sent no list (another addon scanned in the last 15 minutes)
--         "closed"     the window closed before the last row: nothing was kept
--         "cancelled"  Scan:Cancel: nothing was kept
--         "unknown"    the house could not be told: nothing was kept
--         "failed"     nothing was kept, `why` says what went wrong
--   Scan:Cancel([why]) -> true | false  stops keeping the rows of a scan that is waiting or reading (Prices goes on by itself)
-- An instance and a change of guild do the same, with `why` = "instance" or "guild". A fight does not: the rows are read on, and
-- the list is built when the Executor runs again.
-- Bus: AH_SCAN() when the state changed (once a batch while the rows are read).
-- Switch `auctionhouse` (Core/Features.lua): off, nothing is subscribed or registered and the shopping list's scan is as before.
local ADDON_NAME, ns = ...
ns = ns or {}
local AH = ns.AH
local Scan = {}
AH.Scan = Scan

local type, floor, min = type, math.floor, math.min

Scan.PET_CAGE = 82800       -- the item of every caged battle pet: it has a species, not an item of its own (Q414)

local ENDED = { refused = true, closed = true }
local state, run, house, seen
local function reset() state, run, house, seen = {}, nil, nil, "not asked" end
reset()

local function compat() return ns.Compat end
local function changed() if ns.Bus then ns.Bus:Emit("AH_SCAN") end end

local function askHouse()
	house, seen = compat().AuctionHouse.House()
end

function Scan:House() return house end

function Scan:State()
	local out = {}
	for k, v in pairs(state) do out[k] = v end
	return out
end

-- The scan ends without being kept.
local function stop(phase, why)
	run = nil
	state.phase, state.why = phase, why
	changed()
end

function Scan:Cancel(why)
	if not run or (state.phase ~= "waiting" and state.phase ~= "reading") then return false end
	stop("cancelled", why)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------------------------------------------------
local function whole(x) return type(x) == "number" and x >= 1 and floor(x) == x end

local function row(r, item, count, buyout, level, quality)
	r.rows = r.rows + 1
	if not whole(item) or item > AH.MAX_ID or item == Scan.PET_CAGE or not whole(count) then
		r.skipped = r.skipped + 1
		return
	end
	local e = r.map[item]                          -- { price, quantity, level, quality }, as AH.EncodeMap takes it
	if not e then
		e = { 0, 0, 0, 0 }
		r.map[item], r.items = e, r.items + 1
	end
	e[2] = min(e[2] + count, AH.MAX_QTY)
	local unit = type(buyout) == "number" and floor(buyout / count) or 0
	if unit > 0 and unit <= AH.MAX_PRICE and (e[1] == 0 or unit < e[1]) then e[1] = unit end
	if e[3] == 0 and whole(level) then e[3] = min(level, AH.MAX_LEVEL) end
	if e[4] == 0 and whole(quality) and quality <= AH.MAX_QUALITY then e[4] = quality end
end

-- Every row was read: the list becomes the saved text of the house, a slice a frame. The time of the scan is the end of its
-- reading, as in Prices.
local function build(r)
	local C = compat()
	local P = C.Player
	local meta = { at = C.ServerTime(), by = P.GUID(), who = P.FullName(), rows = r.rows, skipped = r.skipped }
	state.phase, state.items, state.rows, state.skipped = "building", r.items, r.rows, r.skipped
	state.seconds = floor(C.Now() - state.since + 0.5)
	changed()
	local how = ns.Executor:Run("write", "auction house scan", function(yield)
		local ok, scan = AH.PutMap(r.realm, r.house, "mine", meta, r.map, yield)
		if run ~= r then return end                -- another scan has started since: the state is its own
		if not ok then return stop("failed", scan) end
		run = nil
		state.phase, state.items, state.left, state.bytes = "done", scan.n, scan.left, #scan.blob
		changed()
	end)
	if how == "dropped" or how == "paused" then stop("failed", how) end
end

---------------------------------------------------------------------------------------------------------------------
-- The subscriber of Prices
---------------------------------------------------------------------------------------------------------------------
local function start()
	run = nil
	if not house then askHouse() end
	state = { phase = "waiting", house = house, since = compat().Now(), timeout = ns.Prices.TIMEOUT }
	if not house then return stop("unknown") end
	run = { house = house, realm = compat().Player.RealmKey(), rows = 0, skipped = 0, items = 0, map = {} }
	changed()
end

local function on(what, a, b, c, d, e)
	if what == "start" then
		start()
	elseif not run then
		return                                      -- unknown, cancelled or failed: the rest of this scan is not ours
	elseif what == "row" then
		row(run, a, b, c, d, e)
	elseif what == "batch" then
		state.phase, state.read, state.total, state.items = "reading", a, b, run.items
		changed()
	elseif what == "done" then
		build(run)
	elseif ENDED[what] then
		stop(what)
	end
end

-- Prices calls it in a pcall and would not say why it failed: an error here ends this scan, says so once, and nothing half read
-- is kept.
function Scan.On(...)
	local ok, err = pcall(on, ...)
	if ok then return end
	run = nil
	state.phase, state.why = "failed", "error"
	changed()
	if type(geterrorhandler) == "function" then geterrorhandler()(err) end
end

function Scan:OnEvent(event)
	if event == "AUCTION_HOUSE_SHOW" then
		askHouse()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		house = nil
	elseif (compat().InInstance()) then      -- PLAYER_ENTERING_WORLD
		self:Cancel("instance")
	end
end

function Scan:Reset() reset() end

---------------------------------------------------------------------------------------------------------------------
-- /accord debug: numbers only, never an item, a price, a realm or a name
---------------------------------------------------------------------------------------------------------------------
function Scan:DebugLines()
	local s = state
	local out = { ("Auction house scan: open house %s (auctioneer: %s); this session: %s%s"):format(house or "none or unknown",
		tostring(seen), s.phase or "no scan", s.why and " (" .. tostring(s.why) .. ")" or "") }
	if s.total then
		out[1] = out[1] .. (", %d of %d rows"):format(s.read or 0, s.total)
	end
	if s.seconds then out[1] = out[1] .. (", %d s"):format(s.seconds) end
	for _, e in ipairs(AH.List()) do
		if e.src == "mine" then
			local c = e.scan
			out[#out + 1] = ("Own scan, %s house: %d item(s) from %d row(s), %d skipped, %d item(s) left out, %d bytes, %d s ago"):format(
				e.house, c.n, c.rows or 0, c.skipped or 0, c.left or 0, #c.blob, compat().ServerTime() - c.at)
		end
	end
	return out
end

if ns.addon and ns.OnEnable then
	ns.OnEnable(function()
		if not AH.Enabled() or not ns.Prices then return end
		ns.Prices:Subscribe(Scan.On)
		ns.EmbedEvents(Scan)
		for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_ENTERING_WORLD" }) do
			pcall(Scan.RegisterEvent, Scan, event, function(ev) Scan:OnEvent(ev) end)
		end
		if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Scan:Cancel("guild") end) end
		if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Auction house scan", function() return Scan:DebugLines() end) end
	end)
end
