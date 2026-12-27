-- The progress card of the auction house (M35.8; SPEC-32 §12, AH-12, AH-13): every state of its two parts, what opens it and what
-- never does, Cancel, what ends it, the tooltips of the three scan buttons, and nothing at all with the switch off.
local AhNet = include("ah_net.lua")
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function P() return AzerothAccord.AuctionPopup end
local function SV() return AzerothAccord.ShoppingView end
local function V() return AzerothAccord.AuctionHouseView end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end
local BOB = "Player-1-00000B0B"

local function setup(features)
	return function(M)
		M.features = features or { econ = true, auctionhouse = true }
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", rank = 2, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function rows(n)
	local out = {}
	for i = 1, n do out[i] = { 1000 + i, 1 + i % 5, 100 + i % 700, 1 + i % 60, 1 } end
	return out
end

-- The goblin's auction house, with n rows.
local function openHouse(n)
	Mock.auction.rows = rows(n or 40)
	Mock.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001" })
	Mock.auction.Open()
end

local function card() return P().card end
local function isShown() return P().card ~= nil and P().card:IsShown() end
local function read() return P().Parts().read end
local function share() return P().Parts().share end

-- A part of the card as it is drawn.
local function drawn(which)
	local p = card()[which]
	if not p:IsShown() then return nil end
	return { title = p.title:GetText(), text = p.text:GetText(), fraction = p.bar:GetFraction(), cancel = p.cancel:IsShown() }
end

local function sentences(...) return A().Locales.Sentences(...) end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off (AH-13)", function()
	before_boot(setup({ econ = true }))

	local function fresh(n)
		if P() and P().card then P():Close() end
		A().Prices:Reset()
		A().Config.db.account.prices = nil
		Mock.auction.throttle, Mock.auction.answer, Mock.auction.delay = 0, true, 0
		openHouse(n)
	end

	-- the card with the reading part only, and no Cancel
	local function reading()
		truthy(isShown(), "the card is shown")
		eq(card().head:GetText(), L()["VIEW_AUCTIONHOUSE"])
		isNil(share()) isNil(drawn("share"))
		local r = drawn("read")
		eq(r.title, L()["AHP_READ_TITLE"])
		falsy(r.cancel)
		return r
	end

	local function page()
		truthy(A().Shell:OpenView("shopping"))
		return SV().frame.scan
	end

	it("a press of the tab waits, reads and says what it kept, with nothing of the page's scan made", function()
		fresh(6000)
		truthy(SV().auctionTab)
		eq(SV().ScanTip()[2].text, L()["SHOP_SCAN_TIP"])
		Mock.auction.delay = 20
		SV().auctionTab:Click()
		eq(#Mock.auction.asked, 1)
		eq(reading().text, L()["AHP_WAITING"]:format(60))
		Mock.Advance(15, 0.1)
		eq(reading().text, L()["AHP_WAITING"]:format(45), "the second count runs")
		truthy(reading().fraction > 0.2)
		local batches, redraws = {}, 0
		A().Prices:Subscribe(function(what)
			if what == "batch" then batches[#batches + 1] = reading().text end
		end)
		A().Bus:On("PRICES_SCAN", function() redraws = redraws + 1 end)
		Mock.Advance(20, 0.05)
		eq(batches[1], L()["AHP_ROWS"]:format(500, 6000))
		eq(batches[12], L()["AHP_ROWS"]:format(6000, 6000))
		truthy(redraws <= 2, "no PRICES_SCAN for each batch")
		local r = reading()
		eq(r.text, L()["SHOP_SCAN_DONE"]:format(6000))
		eq(r.fraction, 1)
		isNil(AH().Scan:State().phase) isNil(AH().Lane:State().phase)
		isNil(A().Config.db.account.ahouse)
		eq(#Mock.errors, 0)
	end)

	it("a press of the tab closes its tooltip, which would cover the card", function()
		fresh()
		Mock.RunScript(SV().auctionTab, "OnEnter")
		truthy(A().Widgets.Tooltip.IsShown())
		SV().auctionTab:Click()
		falsy(A().Widgets.Tooltip.IsShown())
		truthy(isShown())
		Mock.Advance(5)
		eq(#Mock.errors, 0)
	end)

	it("a press from the page opens the same card", function()
		fresh()
		page():Click()
		eq(reading().text, L()["AHP_WAITING"]:format(60))
		Mock.Advance(5)
		eq(reading().text, L()["SHOP_SCAN_DONE"]:format(40))
		eq(#Mock.errors, 0)
	end)

	it("keeps what it says when the auction house is closed and opened again", function()
		fresh()
		SV().auctionTab:Click()
		Mock.Advance(5)
		Mock.auction.Close()
		Mock.auction.Open()
		eq(reading().text, L()["SHOP_SCAN_DONE"]:format(40))
		eq(#Mock.errors, 0)
	end)

	it("refused when the server sends nothing for 60 seconds", function()
		fresh()
		Mock.auction.answer = false
		SV().auctionTab:Click()
		Mock.Advance(61, 0.5)
		eq(reading().text, L()["AHP_REFUSED"])
		eq(reading().fraction, 0)
		eq(#Mock.errors, 0)
	end)

	it("refused at once", function()
		fresh()
		local real = A().Compat.AuctionHouse.Replicate
		A().Compat.AuctionHouse.Replicate = function() return "unavailable" end
		local ok, why = SV():Scan()
		A().Compat.AuctionHouse.Replicate = real
		falsy(ok) eq(why, "refused")
		eq(reading().text, L()["AHP_REFUSED"])
		eq(#Mock.errors, 0)
	end)

	it("the auction house closed before the end", function()
		fresh(40000)
		SV().auctionTab:Click()
		Mock.Advance(1.2, 0.05)
		eq(A().Prices:ScanState().scanning, "reading")
		Mock.auction.Close()
		eq(reading().text, L()["AHP_CLOSED"])
		eq(#Mock.errors, 0)
	end)

	it("closed by hand, the scan goes on and the card stays closed; nothing is drawn for a hidden card", function()
		fresh(40000)
		SV().auctionTab:Click()
		Mock.Advance(1.2, 0.05)
		eq(A().Prices:ScanState().scanning, "reading")
		local drawings, real = 0, P().Refresh
		P().Refresh = function(...) drawings = drawings + 1 return real(...) end
		card().close:Click()
		Mock.Advance(20, 0.05)
		P().Refresh = real
		falsy(isShown())
		eq(A().Prices:ScanState().result, "done")
		truthy(A().Prices:Get(1001))
		eq(#Mock.errors, 0)
	end)

	it("a press that asked the game nothing opens nothing", function()
		fresh()
		Mock.auction.Close()
		falsy(SV():Scan())
		falsy(isShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the three scan buttons", function()
	before_boot(setup())

	it("say in the same words that they read and share (AH-12), and each of them opens the card", function()
		openHouse()
		eq(SV().ScanTip()[2].text, L()["AHP_SCAN_TIP"])
		truthy(A().Shell:OpenView("auctionhouse"))
		local page = V().frame.scan
		truthy(A().Shell:OpenView("shopping"))
		local shopping = SV().frame.scan
		for _, button in ipairs({ SV().auctionTab, shopping, page }) do
			A().Prices:Reset()
			A().Config.db.account.prices = nil
			openHouse()
			if P().card then P():Close() end
			Mock.RunScript(button, "OnEnter")
			contains(table.concat(A().Widgets.Tooltip.Lines(), "\n"), L()["AHP_SCAN_TIP"])
			Mock.RunScript(button, "OnLeave")
			falsy(isShown())
			button:Click()
			truthy(isShown())
			Mock.Advance(5)
		end
		falsy(page:IsEnabled(), "off for 15 minutes, as the other two")
		eq(#Mock.errors, 0)
	end)

	it("a scan that nobody pressed for opens nothing, and nor does a press that asked the game nothing", function()
		openHouse()
		truthy(A().Prices:Scan())
		Mock.Advance(5)
		falsy(isShown())
		falsy(SV():Scan(), "too soon")
		falsy(isShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("reading the house", function()
	before_boot(setup())

	it("waits for the server, reads the rows, builds the list and says what it read", function()
		openHouse(6000)
		Mock.auction.delay = 20
		SV():Scan()
		truthy(isShown())
		eq(read().title, L()["AHP_READ_TITLE"])
		eq(drawn("read").text, L()["AHP_WAITING"]:format(60))
		isNil(share()) isNil(drawn("share"))
		Mock.Advance(15, 0.1)
		eq(drawn("read").text, L()["AHP_WAITING"]:format(45), "the second count runs")
		truthy(drawn("read").fraction > 0.2) truthy(drawn("read").cancel)
		Mock.Advance(5.3, 0.05)
		local r = drawn("read")
		contains(r.text, "6000")
		truthy(r.fraction > 0 and r.fraction <= 1)
		Mock.Advance(10, 0.1)
		A().Executor:Flush()
		r = drawn("read")
		eq(r.text, L()["AHP_READ_DONE"]:format(L()["AHP_NEUTRAL"], 6000, 6000, AH().Scan:State().seconds))
		eq(r.fraction, 1) falsy(r.cancel)
		eq(share().title, L()["AHP_SHARE_TITLE"])
		eq(#Mock.errors, 0)
	end)

	it("every other state and end of the first part", function()
		openHouse()
		SV():Scan()
		local function says(state, text)
			AH().Scan.State = function() return state end
			P():Refresh()
			eq(read().text, text)
			eq(drawn("read").text, text)
		end
		says({ phase = "reading", read = 12000, total = 31200 }, L()["AHP_ROWS"]:format(12000, 31200))
		says({ phase = "building", items = 8412 }, L()["AHP_BUILDING"]:format(8412))
		falsy(read().cancel)
		for phase, key in pairs({ refused = "AHP_REFUSED", closed = "AHP_CLOSED", cancelled = "AHP_CANCELLED",
			unknown = "AHP_UNKNOWN", failed = "AHP_FAILED" }) do
			says({ phase = phase }, L()[key])
			falsy(read().cancel) isNil(share())
		end
	end)

	it("says that the game refused, also when it refuses at once", function()
		openHouse()
		A().Compat.AuctionHouse.Replicate = function() return "unavailable" end
		local ok, why = SV():Scan()
		falsy(ok) eq(why, "refused")
		truthy(isShown())
		eq(read().text, L()["AHP_REFUSED"])
	end)

	it("Cancel keeps nothing of a half read; closing the card stops nothing", function()
		openHouse(6000)
		SV():Scan()
		Mock.Advance(1.2, 0.05)
		eq(AH().Scan:State().phase, "reading")
		card().read.cancel:Click()
		eq(read().text, L()["AHP_CANCELLED"]) falsy(read().cancel)
		Mock.Advance(20)
		A().Executor:Flush()
		isNil(AH().Get(A().Compat.Player.RealmKey(), "neutral", "mine"))
		A().Prices:Reset() A().Config.db.account.prices = nil AH().Scan:Reset()
		Mock.auction.throttle = 0
		openHouse(6000)
		SV():Scan()
		Mock.Advance(1.2, 0.05)
		card().close:Click()
		falsy(isShown())
		deepEq(P().Parts(), {})
		Mock.Advance(20)
		A().Executor:Flush()
		truthy(AH().Get(A().Compat.Player.RealmKey(), "neutral", "mine"), "it was read to the end")
		falsy(isShown())
	end)

	-- The same action must end the same way with the card open and closed: the card shows the work, it does not decide it.
	local EVENTS = {
		fight = function() Mock.world.inCombat = true Mock.Fire("PLAYER_REGEN_DISABLED") end,
		instance = function() Mock.world.inInstance = true Mock.Fire("PLAYER_ENTERING_WORLD") end,
		guild = function() A().Bus:Emit("GUILD_CHANGED") end,
	}

	local function quiet()
		Mock.world.inCombat, Mock.world.inInstance = false, false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(30)      -- the pause after a fight, in which the lane still asks nothing
	end

	-- A scan of 6,000 rows with `kind` in the middle of the reading: what the card said, and what became of the scan.
	local function during(kind, closed)
		quiet()
		Mock.auction.throttle = 0
		A().Prices:Reset() A().Config.db.account.prices = nil AH().Scan:Reset()
		A().Config.db.account.ahouse = nil
		openHouse(6000)
		SV():Scan()
		Mock.Advance(1.2, 0.05)
		eq(AH().Scan:State().phase, "reading")
		if closed then card().close:Click() end
		EVENTS[kind]()
		local said = not closed and read() or nil
		Mock.Advance(20)
		quiet()
		Mock.Advance(5)
		A().Executor:Flush()
		local st = AH().Scan:State()
		local kept = AH().Get(A().Compat.Player.RealmKey(), "neutral", "mine") ~= nil
		return { st.phase, st.why or "", kept }, said
	end

	it("a fight cancels nothing: the rows are read on, with the card open or closed", function()
		local open, said = during("fight")
		local closed = during("fight", true)
		deepEq(open, { "done", "", true }) deepEq(closed, open)
		contains(said.text, "Reading rows") truthy(said.cancel)
		eq(#Mock.errors, 0)
	end)

	it("an instance and a change of guild end the reading the same way with the card open or closed", function()
		for kind, key in pairs({ instance = "AHP_STOP_INSTANCE", guild = "AHP_STOP_GUILD" }) do
			local open, said = during(kind)
			local closed = during(kind, true)
			deepEq(open, { "cancelled", kind, false }) deepEq(closed, open)
			eq(said.text, L()[key]) falsy(said.cancel)
		end
		eq(#Mock.errors, 0)
	end)

	it("says that a fight pauses the building of the list, and goes on after it", function()
		quiet()
		openHouse()
		SV():Scan()
		AH().Scan.State = function() return { phase = "building", items = 40, house = "neutral" } end
		-- the client's lock of combat is not on yet when the first event comes
		Mock.Fire("PLAYER_REGEN_DISABLED")
		eq(drawn("read").text, L()["AHP_PAUSE_FIGHT"])
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(30)      -- the pause after a fight, in which the lane still asks nothing
		eq(drawn("read").text, L()["AHP_BUILDING"]:format(40))
	end)

	it("a real fetch: the same end with the card open or closed", function()
		AH().Share.Enabled = function() return true end
		AH().Share.Here = function() return true end
		AH().Share.Newest = function(_, house)
			return { id = "x", by = BOB, name = "Bob-TestRealm", own = false, house = house, at = GetServerTime() - 60, n = 100,
				rows = 100, bytes = 2000, hash = "000000000099", time = GetServerTime() }
		end
		AH().Lane.wire = function() return true end
		local function fetch(kind, closed)
			quiet()
			AH().Lane:Reset()
			local ok, why = AH().Lane:Get("neutral")
			truthy(ok, tostring(why))
			P():OnGet("neutral", ok)
			if closed then card().close:Click() end
			EVENTS[kind]()
			Mock.Advance(3, 0.1)
			local phase = AH().Lane:State().phase or "forgotten"
			local said = not closed and share().text or nil
			return phase, said
		end
		for kind, want in pairs({ fight = { "asking", "AHP_PAUSE_FIGHT" }, instance = { "stopped", "AHP_STOP_INSTANCE" },
			guild = { "forgotten", "AHP_STOP_GUILD" } }) do
			local open, said = fetch(kind)
			local closed = fetch(kind, true)
			eq(open, want[1], kind) eq(closed, open, kind)
			eq(said, L()[want[2]], kind)
		end
		eq(#Mock.errors, 0)
	end)

	it("stands at the side of the auction house window, over the page when it is closed, and counts nothing when hidden", function()
		openHouse()
		Mock.auction.answer = false
		SV():Scan()
		local point, rel, relPoint = card():GetPoint(1)
		eq(point, "TOPLEFT") eq(rel, AuctionHouseFrame) eq(relPoint, "TOPRIGHT")
		truthy(A().Shell:OpenView("auctionhouse"))
		Mock.auction.Close()
		point, rel = card():GetPoint(1)
		eq(point, "BOTTOMRIGHT") eq(rel, V().frame)
		V().frame:Hide()
		point, rel = card():GetPoint(1)
		eq(rel, UIParent)
		local drawings, real = 0, P().Refresh
		P().Refresh = function(...) drawings = drawings + 1 return real(...) end
		card().close:Click()
		Mock.Advance(30)
		eq(drawings, 0)
		P().Refresh = real
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("sharing and receiving", function()
	before_boot(setup())

	local function scanned()
		openHouse()
		SV():Scan()
		Mock.Advance(5)
		A().Executor:Flush()
		eq(AH().Scan:State().phase, "done")
		return AH().Get(A().Compat.Player.RealmKey(), "neutral", "mine")
	end

	it("after the own scan: announced and waiting, sending to one and to many, sent", function()
		local mine = scanned()
		AH().Share.Here = function() return true end
		AH().Share.Newest = function() return nil end
		AH().Share.Refused = function() return nil end
		P():Refresh()
		eq(share().text, L()["AHP_ANNOUNCING"])
		for why, key in pairs({ recent = "AHP_ANNOUNCE_LATER", newer = "AHP_ANNOUNCE_NEWER", realm = "AHP_ANNOUNCE_REALM",
			guild = "AHP_NOT_SHARED" }) do
			AH().Share.Refused = function() return why end
			eq(share().text, L()[key])
		end
		AH().Share.Here = function() return false end
		eq(share().text, L()["AHP_NOT_SHARED"])
		AH().Share.Here = function() return true end
		AH().Share.Newest = function() return { own = true, at = mine.at } end
		A().Bus:Emit("AH_CLAIMS")
		eq(drawn("share").text, sentences(L()["AHP_ANNOUNCED"], L()["AHP_WAIT_REQUESTS"]))
		falsy(drawn("share").cancel)
		local serving = { to = 1, names = { "Bob-TestRealm" }, done = 118, total = 146 }
		AH().Lane.Serving = function() return serving end
		A().Bus:Emit("AH_LANE")
		eq(drawn("share").text, L()["AHP_SENDING"]:format("Bob", 118, 146))
		truthy(drawn("share").cancel)
		truthy(math.abs(drawn("share").fraction - 118 / 146) < 0.001)
		serving.to, serving.names = 3, { "Bob-TestRealm", "Carol-TestRealm", "Dan-TestRealm" }
		eq(share().text, L()["AHP_SENDING_MANY"]:format(3, 118, 146))
		AH().Lane.Serving = function() return nil end
		AH().Lane.Served = function() return 3 end
		A().Bus:Emit("AH_LANE")
		eq(drawn("share").text, L()["AHP_SENT"]:format(3))
		falsy(drawn("share").cancel)
	end)

	it("Cancel while it is being sent; a fight pauses the sending, an instance and a change of guild end it", function()
		scanned()
		local stopped, serving = 0, { to = 1, names = { "Bob" }, done = 1, total = 10 }
		AH().Lane.Serving = function() return serving end
		AH().Lane.StopServing = function() stopped = stopped + 1 return true end
		P():Fight(true)
		eq(share().text, L()["AHP_PAUSE_FIGHT"]) truthy(share().cancel)
		P():Fight(false)
		eq(share().text, L()["AHP_SENDING"]:format("Bob", 1, 10))
		P():Interrupt("instance")
		eq(share().text, L()["AHP_STOP_INSTANCE"])
		P():Interrupt("guild")
		eq(share().text, L()["AHP_STOP_GUILD"])
		eq(stopped, 0, "the card stops nothing by itself")
		P():OnScanPress()
		card().share.cancel:Click()
		eq(stopped, 1) eq(share().text, L()["AHP_SEND_STOPPED"]) falsy(share().cancel)
	end)

	it("an instance does not end an announced scan that waits for requests", function()
		scanned()
		AH().Lane.Serving = function() return nil end
		local before = share().text
		P():Interrupt("instance")
		eq(share().text, before)
	end)

	it("every state and end of a fetch after Get it", function()
		local state = { phase = "asking", house = "neutral", got = 0, total = 146, name = "Carol-TestRealm",
			at = GetServerTime() - 7200 }
		AH().Lane.State = function() return state end
		P():OnGet("neutral", true)
		truthy(isShown()) isNil(read())
		local function says(phase, text, cancel)
			state.phase = phase
			A().Bus:Emit("AH_LANE")
			eq(drawn("share").text, text)
			eq(drawn("share").cancel, cancel or false)
			eq(drawn("share").title, L()["AHP_RECV_TITLE"])
		end
		says("asking", L()["AHP_ASKING"], true)
		state.got = 40
		says("receiving", L()["AHP_GETTING"]:format(40, 146), true)
		state.from, state.left = "Carol-TestRealm", 50
		says("receiving", L()["AHP_RECEIVING"]:format("Carol", 40, 146, 1), true)
		truthy(math.abs(drawn("share").fraction - 40 / 146) < 0.001)
		says("checking", L()["AHP_CHECKING"], true)
		says("saved", L()["AHP_SAVED"]:format(L()["AHP_NEUTRAL"], "Carol", A().Dates.Age(7200)))
		says("damaged", L()["AHP_DAMAGED"])
		says("nobody", L()["AHP_NOBODY"])
		says("incomplete", L()["AHP_INCOMPLETE"])
		says("stopped", L()["AHP_STOP_INSTANCE"])
		says("old", L()["AHP_OLDER"])
		says("cancelled", L()["AHP_GET_CANCELLED"])
		says("failed", L()["AHP_GET_FAILED"])
	end)

	it("says why Get it was refused, and counts down the wait", function()
		AH().Lane.State = function() return {} end
		for why, key in pairs({ none = "AHP_NO_SHARE", have = "AHP_HAVE", instance = "AHP_NOT_INSTANCE",
			fight = "AHP_NOT_FIGHT", held = "AHP_HELD", off = "AHP_GET_FAILED" }) do
			P():OnGet("neutral", false, why)
			eq(share().text, L()[key]) falsy(share().cancel)
		end
		P():OnGet("neutral", false, "wait", 3)
		eq(drawn("share").text, L()["AHP_ASKED_RECENTLY"]:format(3))
		Mock.Advance(2.2, 0.1)
		eq(drawn("share").text, L()["AHP_ASKED_RECENTLY"]:format(1))
		AH().Lane.State = function() return { phase = "asking", house = "horde", got = 0, total = 9 } end
		P():OnGet("neutral", false, "busy")
		eq(share().text, L()["AHP_ASKING"], "the fetch that is going on")
	end)

	it("the button of the page opens it", function()
		AH().Lane.Get = function() return false, "none" end
		truthy(A().Shell:OpenView("auctionhouse"))
		V():SelectHouse("neutral")
		falsy(isShown())
		V().frame.get:Click()
		truthy(isShown())
		eq(share().text, L()["AHP_NO_SHARE"])
	end)

	it("only Cancel stops the fetch: a fight, an instance and a change of guild do not make the card do it", function()
		local state, cancelled = { phase = "receiving", house = "neutral", got = 3, total = 9 }, 0
		AH().Lane.State = function() return state end
		AH().Lane.Cancel = function() cancelled = cancelled + 1 state = { phase = "cancelled", house = "neutral" } return true end
		P():OnGet("neutral", true)
		P():Fight(true)
		eq(share().text, L()["AHP_GETTING"]:format(3, 9), "parts that are on their way still come")
		state.phase = "checking"
		P():Refresh()
		eq(share().text, L()["AHP_PAUSE_FIGHT"])
		P():Fight(false)
		eq(share().text, L()["AHP_CHECKING"])
		state.phase = "receiving"
		P():Interrupt("instance")
		eq(cancelled, 0)
		P():Interrupt("guild")
		eq(share().text, L()["AHP_STOP_GUILD"]) eq(cancelled, 0)
		P():OnGet("neutral", true)
		card().share.cancel:Click()
		eq(cancelled, 1) eq(share().text, L()["AHP_GET_CANCELLED"])
		eq(#Mock.errors, 0)
	end)

	it("a change of guild that the lane saw first is still said", function()
		local state = { phase = "asking", house = "neutral", got = 0, total = 9 }
		AH().Lane.State = function() return state end
		P():OnGet("neutral", true)
		state = {}
		A().Bus:Emit("GUILD_CHANGED")
		eq(share().text, L()["AHP_STOP_GUILD"])
	end)

	it("the page's footer says what is being sent, and the card stays closed", function()
		AH().Lane.Serving = function() return { to = 1, names = { "Bob-TestRealm" }, done = 2, total = 8 } end
		truthy(A().Shell:OpenView("auctionhouse"))
		A().Bus:Emit("AH_LANE")
		contains(V().FootText(), L()["AHP_SENDING"]:format("Bob", 2, 8))
		falsy(isShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Lane:StopServing and what a real fetch leaves", function()
	before_boot(function(M) M.features = { econ = true, auctionhouse = true } end)

	local function guild(n)
		local net = AhNet.new({ clients = n, seed = 31 })
		for _, c in ipairs(net.clients) do c:Login(true) end
		return net
	end

	it("nothing more is sent, the same board is not answered again, and the next one is", function()
		local net = guild(2)
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		local serving = net.clients[1].Lane:Serving()
		truthy(serving.total > 100 and serving.done > 0 and serving.done < serving.total)
		truthy(net.clients[1].Lane:StopServing())
		isNil(net.clients[1].Lane:Serving())
		net:clear()
		net:advance(300)
		eq(net:sum(function(e) return e.from == 1 end), 0)
		isNil(net.clients[2]:Board("neutral"), "nothing of a half fetch is kept")
		falsy(net.clients[1].Lane:StopServing(), "nothing left to stop")
		net:advance(400)
		local claim = net.clients[1]:Scan("horde", 400)
		truthy(net.clients[2].Lane:Get("horde"))
		truthy(net:untilTrue(function() return net.clients[2]:Board("horde") ~= nil end, 200))
		eq(net.clients[1].Lane:Served(), 1) truthy(claim)
	end)

	it("Cancel of a fetch keeps nothing of it", function()
		local net = guild(2)
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		truthy(net.clients[2].Lane:Cancel())
		net:advance(200)
		isNil(net.clients[2]:Board("neutral"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("whole clients", function()
	it("the scanner's card follows the announcement; a board asked for by another opens nothing", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, seed = 91, latency = { 0.05, 0.5 }, accounts = true, loss = 0,
			setup = function(M) M.useEngine, M.features = true, { econ = true, auctionhouse = true } end }
		sim:setStep(0.5)
		sim:advance(120)
		local function addon(i) return sim:client(i):addon() end
		local function popup(i) return addon(i).AuctionPopup end
		local M, list = sim:client(2).Mock, {}
		for k = 1, 700 do list[k] = { 1000 + k * 3, 1 + k % 5, 100 + (k * 37) % 900, k % 60, 1 } end
		M.auction.rows = list
		M.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001" })
		M.auction.Open()
		truthy(addon(2).ShoppingView:Scan())
		sim:advance(60)
		eq(popup(2).Parts().share.text,
			sentences(L()["AHP_ANNOUNCED"], L()["AHP_WAIT_REQUESTS"]))
		popup(2):Close()
		sim:advance(170)
		local ok, why = addon(3).AH.Lane:Get("neutral")
		truthy(ok, tostring(why))
		popup(3):OnGet("neutral", ok, why)
		sim:advance(60)
		eq(addon(3).AH.Lane:State().phase, "saved")
		local c3 = popup(3).Parts()
		truthy(c3.share and c3.share.fraction == 1)
		falsy(c3.read)
		for _, i in ipairs({ 1, 2, 4 }) do
			local card = popup(i).card
			falsy(card and card:IsShown(), "client " .. i)
		end
		eq(addon(2).AH.Lane:Served(), 1)
		for i = 1, 4 do eq(#sim:client(i).Mock.errors, 0) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- "Delete my auction scans" (M35.9, SPEC-32 §13): the button of the Settings, and what is open when it is pressed
local function settings()
	truthy(A().Shell:OpenView("settings"))
	return A().SettingsView.frame
end

local function press(f)
	f.ahDelete:Click()
	Mock.Advance(1)
	f.ahDelete:Click()
end

local function held() return AH().Get(A().Compat.Player.RealmKey(), "neutral", "mine") end

describe("Delete my auction scans: the switch off", function()
	before_boot(setup({ econ = true }))

	it("has no button in the Settings and no row in What I share, and the prices keep their text", function()
		local f = settings()
		falsy(f.ahDelete:IsShown()) falsy(f.ahText:IsShown()) falsy(f.ahStatus:IsShown())
		for _, row in ipairs(A().ShareModel.Describe()) do
			truthy(row.id ~= "ahscan")
			if row.id == "prices" then deepEq(row.lines, { L()["SHARE_PRICES_TEXT"] }) end
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("Delete my auction scans: the switch on", function()
	before_boot(setup())

	local function fresh()
		if P().card then P():Close() end
		A().Prices:Reset() AH().Scan:Reset()
		A().Config.db.account.prices, A().Config.db.account.ahouse = nil, nil
		Mock.auction.throttle = 0
	end

	it("What I share says what a scan gives to the guild, beside the shopping list's prices (SPEC-32 §13)", function()
		fresh()
		openHouse()
		SV():Scan()
		Mock.Advance(5) A().Executor:Flush()
		local rows, at = A().ShareModel.Describe(), {}
		for i, row in ipairs(rows) do at[row.id] = i end
		eq(at.ahscan, at.prices + 1)
		deepEq(rows[at.prices].lines, { L()["SHARE_PRICES_TEXT_AH"] })
		local row = rows[at.ahscan]
		eq(row.title, L()["SHARE_AH"]) eq(row.to, L()["SHARE_TO_GUILD"])
		deepEq(row.lines, { L()["SHARE_AH_TEXT"], L()["SHARE_AH_LINE"]:format(L()["AHP_NEUTRAL"], 40) })
		eq(row.records, 1)
	end)

	it("asks to confirm, deletes the scans and the favourites, and leaves the page and the card empty and without error", function()
		fresh()
		openHouse()
		SV():Scan()
		Mock.Advance(5) A().Executor:Flush()
		truthy(held())
		truthy(AH().SetFav(1001, true))
		truthy(A().Shell:OpenView("auctionhouse"))
		Mock.Advance(2) A().Executor:Flush()
		truthy(#V().frame.table:VisibleRows() > 0, "the page shows the scan")
		truthy(isShown())
		local f = settings()
		truthy(f.ahDelete:IsShown())
		f.ahDelete:Click()
		eq(f.ahDelete.label:GetText(), L()["CONFIRM_BUTTON"])
		truthy(held(), "one press deletes nothing")
		Mock.Advance(1)
		f.ahDelete:Click()
		eq(f.ahDelete.label:GetText(), L()["SET_AH_DELETE"])
		isNil(held())
		falsy(AH().Fav(1001))
		contains(f.ahStatus:GetText(), L()["SET_AH_DELETED"]:format(2, 1))   -- the own scan and the list made of it
		falsy(isShown(), "the card of a finished scan goes with it")
		truthy(A().Shell:OpenView("auctionhouse"))
		Mock.Advance(2) A().Executor:Flush()
		eq(#V().frame.table:VisibleRows(), 0)
		eq(V().SourceText(), "")
		press(settings())
		eq(#Mock.errors, 0)
	end)

	it("empties a page that is on screen", function()
		fresh()
		openHouse()
		SV():Scan()
		Mock.Advance(5) A().Executor:Flush()
		truthy(A().Shell:OpenView("auctionhouse"))
		Mock.Advance(2) A().Executor:Flush()
		truthy(#V().frame.table:VisibleRows() > 0)
		AH().Clear()
		Mock.Advance(2) A().Executor:Flush()
		eq(#V().frame.table:VisibleRows(), 0)
		eq(V().SourceText(), "")
		eq(#Mock.errors, 0)
	end)

	it("lets a scan that is being read go on: it stays on the card and is kept", function()
		fresh()
		openHouse(6000)
		SV():Scan()
		Mock.Advance(1.2, 0.05)
		eq(AH().Scan:State().phase, "reading")
		AH().Clear()
		truthy(isShown())
		contains(read().text, "6000")
		Mock.Advance(30, 0.1) A().Executor:Flush()
		eq(AH().Scan:State().phase, "done")
		truthy(held())
		eq(#Mock.errors, 0)
	end)
end)

describe("Delete my auction scans while a board travels", function()
	before_boot(function(M) M.features = { econ = true, auctionhouse = true } end)

	local function half()
		local net = AhNet.new({ clients = 2, seed = 37 })
		for _, c in ipairs(net.clients) do c:Login(true) end
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		truthy(net.clients[1].Lane:Serving())
		return net
	end

	it("on the side that asks, the fetch goes on and what comes is kept", function()
		local net = half()
		net.clients[2].AH.Clear()
		truthy(net:untilTrue(function() return net.clients[2]:Board("neutral") ~= nil end, 300))
		eq(net.clients[2].Lane:State().phase, "saved")
	end)

	it("on the side that sends, the board that is gone is not sent any more", function()
		local net = half()
		net.clients[1].AH.Clear()
		net:advance(2)
		isNil(net.clients[1].Lane:Serving())
		net:clear()
		net:advance(100)
		eq(net:sum(function(e) return e.from == 1 end), 0)
		isNil(net.clients[2]:Board("neutral"))
	end)
end)
