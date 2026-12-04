-- The quick actions of the Action Center (issue #490; SPEC-13 §2.5): each one calls the function of its row's page, with
-- the page's permissions (the four-eyes rule among them) and confirmations; rows without one stay as they were.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Actions() return AzerothAccord.Actions end
local function View() return AzerothAccord.ActionsView end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local ME = "Player-1-0000A001"
local OFF, BOB, ANN = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000A77"
local HOUR, DAY = 3600, 86400
local LINEN, POTION, DEADMINES = 2589, 2330, 36

local function guild(rank, level)
	Mock.guild.Set{ name = "Accord", myRank = rank or 3, members = {
		{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
		{ name = "Bob", rank = 3, guid = BOB, level = level or 60, class = "MAGE", online = true },
		{ name = "Ann", rank = 3, guid = ANN, level = level or 60, class = "DRUID", online = true },
	} }
end

local function setup(rank, features)
	return function(M)
		M.features = features or { actions = true }
		M.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		M.items.cached[LINEN] = true
		M.spells.known[POTION] = { name = "Minor Healing Potion", icon = 1 }
		guild(rank)
	end
end

local function rows(provider)
	Actions():Refresh()
	local out = {}
	for _, r in ipairs(Actions():Rows()) do
		if r.provider == provider then out[#out + 1] = r end
	end
	return out
end

local function page()
	Mock.Slash("/accord inbox")
	Mock.Advance(1)
	return View().frame.holders.inbox
end

local function shownRow(p, provider, n)
	local seen = 0
	for _, row in ipairs(p.table:VisibleRows()) do
		if row.data.provider == provider then
			seen = seen + 1
			if seen == (n or 1) then return row end
		end
	end
	return nil
end

local function click(button) button:GetScript("OnClick")(button) end

-- A click a moment later, past the guard against double clicks.
local function press(button)
	Mock.Advance(1)
	click(button)
end

-- `object[name]` counted and still run; returns the list of its calls.
local function spy(object, name)
	local calls, original = {}, object[name]
	object[name] = function(...)
		calls[#calls + 1] = { ... }
		return original(...)
	end
	return calls
end

---------------------------------------------------------------------------------------------------------------------
-- Bank
---------------------------------------------------------------------------------------------------------------------
local function request(requester, n, status, age)
	local at = GetServerTime() - (age or HOUR)
	local rec = { id = requester .. ":" .. n, author = requester, rev = 1, time = at, requester = requester, kind = "withdraw",
		status = status or "open", itemID = LINEN, count = 20, created = at, history = { { s = "open", by = requester, t = at } } }
	S():Records("bankreq")[rec.id] = rec
	A().Bus:Emit("STORE_CHANGED", "bankreq", rec.id, "remote")
	Mock.Advance(1)
	return rec.id
end

local function status(id) return S():Get("bankreq", id).status end

describe("a bank request, for an officer", function()
	before_boot(setup(1))

	it("approves from the row at one click, then asks before Fulfilled, through the page's click", function()
		local id = request(BOB, 1)
		local calls = spy(A().BankRequestsView, "Click")
		local p = page()
		local row = shownRow(p, "bank")
		truthy(row.quick:IsShown()); falsy(row.done:IsShown())
		eq(row.quick:GetLabel(), "Approve")
		press(row.quick)
		eq(status(id), "approved")
		eq(#calls, 1); eq(calls[1][2], "approved")

		row = shownRow(p, "bank")
		eq(row.data.title, "Deliver: Linen Cloth x20")
		eq(row.quick:GetLabel(), "Fulfilled")
		press(row.quick)
		eq(status(id), "approved", "the first press only asks")
		row = shownRow(p, "bank")
		eq(row.quick:GetLabel(), "Confirm")
		deepEq(View().QuickTip(row.data, false), { "Press Confirm to mark it fulfilled: the request closes for good." })
		press(row.quick)
		eq(status(id), "fulfilled")
		isNil(shownRow(p, "bank"))
		eq(#Mock.errors, 0)
	end)

	it("takes the question back when a row is opened or the view is left", function()
		local id = request(BOB, 1, "approved")
		local Page = A().BankRequestsView
		local p = page()
		press(shownRow(p, "bank").quick)
		truthy(A().Widgets.IsArmed(Page, id .. ":fulfilled"))
		View():Disarm()
		falsy(A().Widgets.IsArmed(Page, id .. ":fulfilled"))
		press(shownRow(p, "bank").quick)
		press(shownRow(p, "bank"))
		falsy(A().Widgets.IsArmed(Page, id .. ":fulfilled"), "the click on the row disarms before the page opens")
		eq(status(id), "approved")
	end)

	it("does not take a second click on the row that moved under the mouse", function()
		local first, second = request(BOB, 1, "open", 2 * HOUR), request(ANN, 1, "open", HOUR)
		local p = page()
		press(shownRow(p, "bank", 1).quick)
		eq(status(first), "approved")
		click(shownRow(p, "bank", 2).quick)
		eq(status(second), "open")
		press(shownRow(p, "bank", 2).quick)
		eq(status(second), "approved")
	end)

	it("offers nothing on a request of the officer's own account (four eyes, #513)", function()
		A().Role:Refresh()
		local id = A().BankRequests:Create({ kind = "withdraw", amount = 100 }).id
		Mock.Advance(1)
		local mine = rows("bank")
		eq(#mine, 2, "to decide, and the own reminder")
		isNil(mine[1].quick); isNil(mine[2].quick)
		eq(status(id), "open")
	end)

	it("a row read before the officer was demoted changes nothing and says why", function()
		local id = request(BOB, 1)
		local row = rows("bank")[1]
		truthy(row.quick)
		guild(3)
		A().Role:Refresh()
		Mock.ClearOutput()
		eq(Actions():Quick(row), false)
		eq(status(id), "open")
		truthy(printed() ~= "", "the refusal is said in chat")
		eq(#rows("bank"), 0)
	end)
end)

describe("a bank request, for a member", function()
	before_boot(setup(3))

	it("has no quick action on the own reminder", function()
		request(ME, 1)
		local mine = rows("bank")
		eq(#mine, 1)
		isNil(mine[1].quick)
		local p = page()
		falsy(shownRow(p, "bank").quick:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------------------------------------------------
-- Without the finder the form of M9 posts; with it, *Create* on the right half of the page, as the player does.
local function post()
	local M = A().GroupsModel
	if A().Groups.FinderOn() then
		truthy(A().Shell:OpenView("groups"))
		local V = A().GroupsView
		local f = V.frame.holders.list
		f:SetSize(1250, 900)
		f.table:SetSize(V.Split(1250), 800)
		f.table.list:SetSize(V.Split(1250), 766)
		V:Redraw()
		Mock.Advance(M.ASKING + 1)
		V:Redraw()
		click(f.panel.create.submit)
	else
		truthy((M.Submit(M.Defaults("dungeon", DEADMINES))))
	end
	Mock.Advance(2)
	truthy(M.Own(), "the listing is posted")
end

local function apply(sender, role, extra)
	local msg = { t = "GAPP", g = A().GroupsModel.Own().id, k = "apply", r = role, l = 20, a = 1 }
	for k, v in pairs(extra or {}) do msg[k] = v end
	A().Bus:Emit("NET_MESSAGE", msg, sender, "WHISPER")
	Mock.Advance(2)
end

local function groupsSetup(features)
	local base = setup(3, features)
	return function(M)
		base(M)
		guild(3, 20)   -- inside the levels of the listing
		M.player.level, M.player.classFile = 20, "PALADIN"
	end
end

describe("a request to join the own group, with the M18 finder", function()
	before_boot(groupsSetup({ actions = true, groups = true }))

	it("asks, then invites without a message through the page's answer", function()
		post()
		apply("Bob", "d")
		local calls = spy(A().GroupsModel, "Answer")
		local p = page()
		local row = shownRow(p, "groups")
		eq(row.quick:GetLabel(), "Accept")
		contains(View().QuickTip(row.data, false)[1], "without a message")
		press(row.quick)
		eq(#Mock.group.invites, 0)
		eq(#calls, 0)
		row = shownRow(p, "groups")
		eq(row.quick:GetLabel(), "Confirm")
		contains(View().QuickTip(row.data, false)[1], "Press Confirm to invite Bob")
		press(row.quick)
		deepEq(Mock.group.invites, { "Bob" })
		eq(#calls, 1); eq(calls[1][1], "Bob"); eq(calls[1][2], true); isNil(calls[1][3])
		isNil(shownRow(p, "groups"))
		eq(#Mock.errors, 0)
	end)

	it("leaves to the page a request of several free roles or of a player on the blacklist", function()
		post()
		apply("Ann", "h", { rs = "hd" })
		truthy(A().Blacklist:Add({ name = "Bob", why = "left with the loot" }))
		apply("Bob", "d")
		local list = rows("groups")
		eq(#list, 2)
		isNil(list[1].quick); isNil(list[2].quick)
		eq(#Mock.group.invites, 0)
	end)

	it("says it when the player cannot invite, and keeps the request", function()
		post()
		apply("Bob", "d")
		Mock.group.Set{ members = { { name = "Ann", guid = ANN } } }
		Mock.group.notLeader = true
		local row = rows("groups")[1]
		eq(Actions():Quick(row), "armed")
		Mock.ClearOutput()
		Mock.Advance(1)
		eq(Actions():Quick(row), false)
		Mock.group.notLeader = nil
		contains(printed(), "Only the leader")
		eq(#Mock.group.invites, 0)
		eq(#rows("groups"), 1)
	end)
end)

describe("a request to join the own group, before the finder", function()
	before_boot(groupsSetup({ actions = true, groups = true, groupfinder = false }))

	it("invites at the first click, as that page does", function()
		post()
		apply("Bob", "d")
		local calls = spy(A().GroupsModel, "Accept")
		local list = rows("groups")
		eq(#list, 1); truthy(list[1].quick, "a quick action")
		local p = page()
		press(shownRow(p, "groups").quick)
		deepEq(Mock.group.invites, { "Bob" })
		eq(#calls, 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Polls
---------------------------------------------------------------------------------------------------------------------
describe("a poll to vote", function()
	before_boot(setup(1, { actions = true, bulletin = true }))

	it("has Open poll, which opens it on its page and votes nothing", function()
		local rec = A().Polls:Create({ q = "Which evening?", options = { "Friday", "Saturday" } })
		truthy(rec)
		Mock.Advance(2)
		local calls = spy(A().PollsView, "Open")
		local p = page()
		local row = shownRow(p, "polls")
		eq(row.quick:GetLabel(), "Open poll")
		press(row.quick)
		eq(#calls, 1); eq(calls[1][2], rec.id)
		eq(A().Shell.selected, "polls")
		eq(A().PollsView.selected, rec.id)
		eq(A().Polls:Get(rec.id).you, "none")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Orders and auctions
---------------------------------------------------------------------------------------------------------------------
describe("a craft order for the player", function()
	before_boot(setup(3, { actions = true, econ = true }))

	it("asks, then accepts it through the page's step", function()
		local id = "O:" .. ANN .. ":1"
		local t = GetServerTime()
		truthy(S():Accept("orders", { id = id, author = ANN, rev = 1, time = t, crafter = ME, recipe = POTION, count = 2,
			mats = "buyer", created = t, state = "open" }, { sender = "Ann", dist = "GUILD" }))
		Mock.Advance(2)
		local calls = spy(A().OrdersView, "Press")
		local p = page()
		local row = shownRow(p, "orders")
		eq(row.quick:GetLabel(), "Accept")
		press(row.quick)
		eq(A().Orders:Get(id).state, "requested")
		row = shownRow(p, "orders")
		eq(row.quick:GetLabel(), "Confirm")
		deepEq(View().QuickTip(row.data, false), { "Press Confirm to accept the order." })
		press(row.quick)
		eq(A().Orders:Get(id).state, "accepted")
		eq(#calls, 2); eq(calls[2][2], id); eq(calls[2][3], "accept")
		eq(#Mock.errors, 0)
	end)

	it("has a button only for the steps Accept, Handed over and Received", function()
		local Q = A().ActionsQuick
		for _, step in ipairs({ "accept", "handed", "received" }) do
			eq(Q.Order({ id = "O:x:1", actions = { step } }).id, step)
		end
		for _, step in ipairs({ "cancel", "decline", "working", "ready" }) do
			isNil(Q.Order({ id = "O:x:1", actions = { step } }), step)
		end
		isNil(Q.Order({ id = "O:x:1", actions = {} }))
	end)
end)

describe("an auction", function()
	before_boot(setup(3, { actions = true, econ = true, auctions = true }))

	it("has Sold to for the seller and Deal done for the winner, through the page's step with its question", function()
		local Q = A().ActionsQuick
		local calls = {}
		local armed
		A().AuctionView.Press = function(_, id, action, guid)
			calls[#calls + 1] = { id, action, guid }
			if not armed then armed = true return "armed" end
			return true
		end
		local sell = Q.Auction({ id = "A:x:1", actions = { { action = "sell", guid = BOB }, { action = "unsold" } } }, "sell")
		eq(sell.label, "Sold to Bob")
		contains(sell.ask, "Bob")
		eq(sell.press(), "armed"); eq(sell.press(), true)
		deepEq(calls[1], { "A:x:1", "sell", BOB })
		local won = Q.Auction({ id = "A:y:1", actions = { { action = "confirm", guid = ME } } }, "won")
		eq(won.label, "Deal done")
		-- no bid, the seller waiting, the winner's confirmation already given: the page only
		isNil(Q.Auction({ id = "A:x:1", actions = { { action = "unsold" } } }, "sell"))
		isNil(Q.Auction({ id = "A:x:1", actions = { { action = "unsold" } } }, "wait"))
		isNil(Q.Auction({ id = "A:y:1", actions = { { action = "unconfirm", guid = ME } } }, "won"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the rows without a quick action", function()
	before_boot(setup(1, { actions = true, econ = false }))

	it("stay as they were: Done on a reminder, nothing on the officers' queue", function()
		ChatFrame_OpenChat = function() end
		truthy((A().Recipes:OpenCraftRequest(BOB, POTION)))
		truthy(A().OfficerOps:Add({ g = BOB, name = "Bob", op = "promote", fromRank = 3, toRank = 2 }, GetServerTime()))
		Mock.Advance(2)
		local p = page()
		local craft, officer = shownRow(p, "craft"), shownRow(p, "officer")
		truthy(craft.done:IsShown()); falsy(craft.quick:IsShown())
		falsy(officer.done:IsShown()); falsy(officer.quick:IsShown())
		eq(Actions():Quick(officer.data), false)
	end)

	it("a quick action that is not well formed is dropped, one that raises is recorded", function()
		truthy(Actions():Register("odd", { label = "ACT_PROVIDER_BANK", items = function()
			return {
				{ key = "a", urgency = 2, time = 1, title = "a", open = function() end, quick = { id = "x" } },
				{ key = "b", urgency = 2, time = 2, title = "b", open = function() end,
					quick = { id = "x", label = "X", press = function() error("boom") end } },
			}
		end }))
		local list = rows("odd")
		isNil(list[1].quick)
		local before = Actions().errorCount
		eq(Actions():Quick(list[2]), false)
		eq(Actions().errorCount, before + 1)
	end)

	it("leaves only the icon when the label does not fit the column", function()
		truthy(Actions():Register("wide", { label = "ACT_PROVIDER_BANK", items = function()
			return { { key = "a", urgency = 2, time = 1, title = "a", open = function() end,
				quick = { id = "x", label = ("W"):rep(60), icon = "check", press = function() return true end } } }
		end }))
		Mock.Advance(2)
		local row = shownRow(page(), "wide")
		truthy(row.quick.iconOnly)
		eq(View().QuickTip(row.data, true)[1], ("W"):rep(60))
	end)
end)
