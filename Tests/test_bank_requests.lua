-- Bank requests (M5.5; SPEC-08 BANK-20..BANK-22, SPEC-03 §7, ADR 0005): a member opens and cancels requests, only officers
-- move them to approved, rejected or fulfilled, every guildmate sees every request, and every client ends with the same
-- status (network simulator).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function R() return AzerothAccord.BankRequests end
local function V() return AzerothAccord.BankView end
local function RV() return AzerothAccord.BankRequestsView end

local ME, BOB, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000C0C"
local LINEN = 2589

local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank or 3, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
		{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = OFF },
	} }
end

local function asOfficer()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = { { name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB } } }
	A().Role:Refresh()
end

describe("the text of a request", function()
	before_boot(function() guild() end)

	it("takes an item from a link or a number, and nothing else", function()
		eq(R().ParseItem("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r"), 2589)
		eq(R().ParseItem("  2589 "), 2589)
		eq(R().ParseItem(118), 118)
		isNil(R().ParseItem("linen cloth")); isNil(R().ParseItem("")); isNil(R().ParseItem(0)); isNil(R().ParseItem(nil)); isNil(R().ParseItem(2 ^ 40))
	end)

	it("cleans a reason: no control characters, no link escapes, one space, at most 120 characters", function()
		eq(R().CleanText("  need  it\n for |cffff0000raid|r  "), "need it for cffff0000raid r")
		eq(#R().CleanText(("x"):rep(500)), 120)
		eq(R().CleanText(nil), "")
	end)
end)

describe("opening, cancelling and deciding (one client)", function()
	before_boot(function() guild(3) end)

	local function mine() return S():Get("bankreq", ME .. ":1") end

	it("opens a request for an item with a reason, with its history", function()
		local seen
		A().Bus:On("BANKREQ_CHANGED", function(id, status) seen = id .. status end)
		local rec = R():Create({ kind = "withdraw", itemID = LINEN, count = 20, reason = "for the raid" })
		notNil(rec)
		eq(rec.id, ME .. ":1"); eq(rec.status, "open"); eq(rec.itemID, LINEN); eq(rec.count, 20); eq(rec.reason, "for the raid")
		eq(rec.requester, ME); eq(rec.author, ME); eq(#rec.history, 1); eq(rec.history[1].s, "open"); eq(rec.history[1].by, ME)
		eq(seen, ME .. ":1open")
		eq(R():OpenCount(), 1)
	end)

	it("opens a request for gold, and a donation; a deposit needs an item", function()
		truthy(R():Create({ kind = "withdraw", amount = 50000 }))
		truthy(R():Create({ kind = "donation", amount = 100000, reason = "weekly" }))
		truthy(R():Create({ kind = "donation", itemID = LINEN, count = 100 }))
		eq(select(2, R():Create({ kind = "deposit", amount = 5 })), "item")
		truthy(R():Create({ kind = "deposit", itemID = LINEN, count = 3 }))
		eq(S():Get("bankreq", ME .. ":2").amount, 100000, "the ids count up")
	end)

	it("refuses a bad request and says why", function()
		eq(select(2, R():Create({ kind = "steal", amount = 5 })), "kind")
		eq(select(2, R():Create({ kind = "withdraw", itemID = "nope", count = 1 })), "item")
		eq(select(2, R():Create({ kind = "withdraw", itemID = LINEN, count = 0 })), "count")
		eq(select(2, R():Create({ kind = "withdraw", itemID = LINEN, count = 10000 })), "count")
		eq(select(2, R():Create({ kind = "withdraw", amount = 0 })), "amount")
		eq(select(2, R():Create({ kind = "withdraw", amount = 1.5 })), "amount")
		eq(select(2, R():Create(nil)), "kind")
		eq(R():OpenCount(), 0)
	end)

	it("allows five open requests at a time", function()
		for i = 1, 5 do truthy(R():Create({ kind = "withdraw", amount = i * 100 })) end
		eq(select(2, R():Create({ kind = "withdraw", amount = 1000 })), "limit")
		truthy(R():Cancel(ME .. ":1"))
		truthy(R():Create({ kind = "withdraw", amount = 1000 }))
	end)

	it("the requester cancels an open request, once; not somebody else's, not a decided one", function()
		R():Create({ kind = "withdraw", amount = 100 })
		local rec = R():Cancel(ME .. ":1")
		eq(rec.status, "cancelled"); eq(#rec.history, 2); eq(rec.history[2].s, "cancelled"); eq(rec.rev, 2)
		eq(select(2, R():Cancel(ME .. ":1")), "status")
		eq(select(2, R():Cancel(ME .. ":9")), "missing")
		S():Records("bankreq")[BOB .. ":1"] = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime(), requester = BOB, kind = "withdraw",
			status = "open", amount = 5, created = GetServerTime(), history = {} }
		eq(select(2, R():Cancel(BOB .. ":1")), "owner")
	end)

	it("a member cannot decide", function()
		R():Create({ kind = "withdraw", amount = 100 })
		eq(select(2, R():Decide(ME .. ":1", "approved")), "officer")
		eq(mine().status, "open")
	end)

	it("every guildmate sees every request, and what this player may do with each", function()
		R():Create({ kind = "withdraw", itemID = LINEN, count = 5 })
		S():Records("bankreq")[BOB .. ":1"] = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime(), requester = BOB, kind = "donation",
			status = "open", amount = 5, created = GetServerTime() - 100, history = {} }
		local rows = R():List()
		eq(#rows, 2)
		eq(rows[1].own, true); eq(rows[1].canCancel, true); eq(#rows[1].moves, 0)
		eq(rows[2].own, false); eq(rows[2].canCancel, false); eq(rows[2].name, "Bob")
		eq(#R():List({ own = true }), 1)
		eq(#R():List({ status = { approved = true } }), 0)
	end)
end)

describe("an officer moves requests", function()
	before_boot(function() guild(0) end)   -- the Guild Master: these requests are the player's own (BANK-30)

	it("approves and fulfils with the history, in the right order only", function()
		A().Role:Refresh()
		local rec = R():Create({ kind = "withdraw", itemID = LINEN, count = 5 })
		local id = rec.id
		eq(R():List()[1].moves[1], "approved"); eq(#R():List()[1].moves, 3, "approve, reject or mark fulfilled")
		local a = R():Decide(id, "approved")
		eq(a.status, "approved"); eq(#a.history, 2); eq(a.history[2].s, "approved"); eq(a.history[2].by, ME); eq(a.rev, 2)
		eq(a.itemID, LINEN); eq(a.count, 5); eq(a.created, rec.created, "the content stays")
		eq(select(2, R():Decide(id, "approved")), "status")
		eq(select(2, R():Decide(id, "open")), "status")
		local f = R():Decide(id, "fulfilled")
		eq(f.status, "fulfilled"); eq(#f.history, 3)
		eq(select(2, R():Decide(id, "rejected")), "status", "a closed request does not move")
		eq(select(2, R():Cancel(id)), "status")
		eq(R():OpenCount(), 0)
	end)

	it("rejects with a reason that is kept and cleaned", function()
		A().Role:Refresh()
		local id = R():Create({ kind = "withdraw", amount = 100 }).id
		local r = R():Decide(id, "rejected", "  not now |cffff0000sorry|r ")
		eq(r.status, "rejected"); eq(r.note, "not now cffff0000sorry r")
	end)

	it("only the three decisions exist", function()
		A().Role:Refresh()
		local id = R():Create({ kind = "withdraw", amount = 100 }).id
		eq(select(2, R():Decide(id, "cancelled")), "status")
		eq(select(2, R():Decide(id, "bogus")), "status")
		eq(select(2, R():Decide("Player-1-0000FFFF:1", "approved")), "missing")
	end)

	it("the highest status wins whatever order the versions arrive in, and the content never changes", function()
		A().Role:Refresh()
		local base = { id = BOB .. ":1", requester = BOB, kind = "withdraw", amount = 5, created = GetServerTime(), history = {}, time = GetServerTime() }
		local function v(status, author, rev)
			local r = {}
			for k, x in pairs(base) do r[k] = x end
			r.status, r.author, r.rev = status, author, rev
			return r
		end
		local approved, cancelled = v("approved", OFF, 2), v("cancelled", BOB, 2)
		eq(R().Compare(approved, cancelled), 1); eq(R().Compare(cancelled, approved), -1)
		eq(R().Compare(v("fulfilled", OFF, 3), v("rejected", OFF, 9)), 1)
		eq(R().Compare(v("open", BOB, 1), nil), 1)
		eq(R().Compare(v("approved", OFF, 3), v("approved", OFF, 2)), 1, "same status: the later revision")
		local changed = v("approved", OFF, 3); changed.amount = 9
		falsy(R().Transition(base, changed))
		truthy(R().Transition(base, v("approved", OFF, 2)))
	end)
end)

describe("the requests in the network simulator", function()
	local function sendRequest(c, spec) return c:addon().BankRequests:Create(spec) end

	it("a member's request reaches every guildmate, an officer approves it and everyone shows the same status", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, seed = 81 }
		sim:advance(40)
		local rec = sendRequest(sim:client(3), { kind = "withdraw", itemID = LINEN, count = 20, reason = "raid" })
		local id = rec.id
		sim:advance(60)
		for i = 1, 5 do
			local r = sim:client(i):addon().Store:Get("bankreq", id)
			notNil(r, "client " .. i .. " sees the open request")
			eq(r.status, "open")
		end
		local decided = sim:client(1):addon().BankRequests:Decide(id, "approved")
		notNil(decided)
		sim:advance(60)
		for i = 1, 5 do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "approved", "client " .. i) end
		sim:client(2):addon().BankRequests:Decide(id, "fulfilled")
		sim:advance(60)
		for i = 1, 5 do
			local r = sim:client(i):addon().Store:Get("bankreq", id)
			eq(r.status, "fulfilled", "client " .. i); eq(#r.history, 3)
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i .. " refused nothing")
		end
	end)

	it("status changes come only from officers: a member's forged decision, or a cancel of somebody else's request, is refused", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, seed = 83 }
		sim:advance(40)
		local id = sendRequest(sim:client(3), { kind = "withdraw", amount = 100000 }).id
		sim:advance(60)
		local held = sim:client(4):addon().Store:Get("bankreq", id)
		local function forged(status, author, rev)
			local r = {}
			for k, v in pairs(held) do r[k] = v end
			r.status, r.author, r.rev, r.time = status, author, rev, held.time + 5
			return r
		end
		-- client 4 (a member) writes an approval in its own name, and one in an officer's name
		local T = sim:client(4):addon().Transport
		-- on the new engine a version in another name is signed with the writer's own key, which speaks for nobody else
		local function send(rec)
			if not Mock.engine then return T:Send("GUILD", { t = "REC", s = "bankreq", r = { rec } }) end
			local node, body = sim:client(4):addon().Engine.Live.state.node, {}
			for k, v in pairs(rec) do if k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" then body[k] = v end end
			node.writer.host.author = function() return rec.author end
			truthy(node:Write("bankreq", rec.id, body))
			sim:advance(10)
		end
		send(forged("approved", Sim.guidOf(4), 2))
		send(forged("approved", Sim.guidOf(1), 3))
		-- and a cancel of client 3's request in client 3's name
		send(forged("cancelled", Sim.guidOf(3), 4))
		sim:advance(60)
		local last = Mock.engine and 3 or 5   -- on the engine client 4 writes past the rules of its own addon, and is not asked what it shows
		for i = 1, last do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "open", "client " .. i .. " still sees it open") end
		if Mock.engine then
			eq(sim:client(5):addon().Store:Get("bankreq", id).status, "open")
			truthy(sim:client(1):addon().BankRequests:Decide(id, "rejected"))   -- and an officer's decision goes on as if nothing had been
			sim:advance(60)
			for _, i in ipairs({ 1, 2, 3, 5 }) do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "rejected", "client " .. i) end
			return
		end
		-- sync v2 (SPEC-28 §4, SYN-11…SYN-19): the approval in the member's own name is refused; the two records in other
		-- names are carried, so they wait aside, never in the Store, until a vouched row matches: none ever will
		local officer = sim:client(1):addon()
		truthy((officer.Store.stats.reasons.authority or 0) >= 1, "officers refused the member's own decision")
		truthy(officer.Vouch:Stats().held >= 2, "the decision and the cancel in other names wait aside")
		sim:advance(11 * 60)
		eq(officer.Vouch:Waiting(), 0, "and are dropped when no vouched row matches")
		for i = 1, 5 do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "open", "client " .. i .. " still sees it open") end
	end)

	it("a decision and a cancel written at the same moment end the same everywhere: the decision", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, seed = 85 }
		sim:advance(40)
		local id = sendRequest(sim:client(3), { kind = "withdraw", amount = 100000 }).id
		sim:advance(60)
		sim:client(3):restrict({ lockdown = true })     -- its cancel waits in the queue while the decision goes out
		notNil(sim:client(3):addon().BankRequests:Cancel(id))
		notNil(sim:client(1):addon().BankRequests:Decide(id, "approved"))
		sim:advance(30)
		sim:client(3):restrict({ lockdown = false })
		sim:advance(120)
		for i = 1, 5 do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "approved", "client " .. i) end
	end)

	it("a member who logs in later gets the requests from an officer", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, offline = { 5 }, seed = 87 }
		sim:advance(40)
		local id = sendRequest(sim:client(3), { kind = "donation", itemID = LINEN, count = 50 }).id
		sim:advance(60)
		sim:client(1):addon().BankRequests:Decide(id, "approved")
		sim:advance(60)
		sim:client(3):logout()
		sim:client(5):login()
		local ok = sim:advanceUntil(function()
			local r = sim:client(5):addon().Store:Get("bankreq", id)
			return r and r.status == "approved"
		end, 400)
		truthy(ok, "relayed by an officer")
	end)

	it("a request stays on the record for the requester's alt too: an alt may cancel it", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, seed = 89, accounts = true }
		sim:advance(120)
		-- clients 3 and 4 are alts of one account: each lists the other
		for _, i in ipairs({ 3, 4 }) do
			local c = sim:client(i)
			local other = Sim.guidOf(i == 3 and 4 or 3)
			local rec = c:addon().Store:Get("accounts", c:guid())
			if rec then
				local chars = {}
				for _, ch in ipairs(rec.chars) do chars[#chars + 1] = ch end
				chars[#chars + 1] = { guid = other, name = "alt" }
				c:addon().Store:Put("accounts", c:guid(), { token = rec.token, chars = chars, main = rec.main })
			end
		end
		sim:advance(120)
		local id = sendRequest(sim:client(3), { kind = "withdraw", amount = 5000 }).id
		sim:advance(60)
		local ok = sim:client(4):addon().BankRequests:Cancel(id)
		notNil(ok, "the alt is the same account")
		sim:advance(60)
		for i = 1, 4 do eq(sim:client(i):addon().Store:Get("bankreq", id).status, "cancelled", "client " .. i) end
	end)
end)

-- Snapshots of the bank and requests of others (M8.7, SPEC-08 BANK-25..BANK-27) -------------------------------------
local COPPER, SILK, GOLD = 2840, 4306, 10000

-- A snapshot of a tab as `author` read it, `age` seconds ago; items = { { itemID, count }, ... }.
local function snapshot(author, tab, items, age, extra)
	local slots = {}
	for i, it in ipairs(items) do slots[i] = { slot = i, itemID = it[1], count = it[2] } end
	local rec = { id = author .. ":t" .. tab, author = author, rev = 1, time = GetServerTime() - (age or 60), kind = "tab", tab = tab,
		name = "Tab " .. tab, rank = 3, it = A().Bank.EncodeItems(slots), n = #slots }
	for k, v in pairs(extra or {}) do rec[k] = v end
	S():Records("bank")[rec.id] = rec
end

local function itemNames()
	for id, name in pairs({ [LINEN] = "Linen Cloth", [COPPER] = "Copper Bar", [SILK] = "Silk Cloth" }) do
		Mock.items.info[id] = { name = name, quality = 1, icon = 132889 }
		Mock.items.cached[id] = true
	end
end

-- Linen in two tabs (20 + 15), 7 copper bars, and silk in an officers' tab.
local function stocked()
	snapshot(BOB, 1, { { LINEN, 20 }, { COPPER, 7 } }, 3 * 3600)
	snapshot(BOB, 2, { { LINEN, 15 } }, 2 * 86400)
	snapshot(OFF, 3, { { SILK, 50 } }, 60, { restricted = true, rank = 1 })
end

local function theirs(n, extra)
	local rec = { id = BOB .. ":" .. n, author = BOB, rev = 1, time = GetServerTime(), requester = BOB, kind = "withdraw", status = "open",
		itemID = LINEN, count = 3, created = GetServerTime(), history = { { s = "open", by = BOB, t = GetServerTime() } } }
	for k, v in pairs(extra or {}) do rec[k] = v end
	S():Records("bankreq")[rec.id] = rec
	return rec
end

-- The side panel of the Requests page and the Inbox, which lists the requests for everybody.
local function F() return AzerothAccord.BankRequestForm end
local function shown(frames)
	local out = {}
	for _, f in ipairs(frames) do if f:IsShown() then out[#out + 1] = f end end
	return out
end
local function openPage()
	Mock.Slash("/accord bank")
	V():SetMode("requests")
	return V().modes.requests.frame
end
local function openForm()
	openPage().new:Click()
	return F().frame
end
local function openInbox()
	Mock.Slash("/accord bank")
	V():SetMode("inbox")
	return V().modes.inbox.frame
end

describe("the request panel", function()
	before_boot(function()
		guild(3)
		Mock.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		Mock.items.cached[LINEN] = true
	end)

	it("sends a request, says so, and the Inbox lists it with its status", function()
		local f = openForm()
		f.item:SetText("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r")
		f.amount:SetText("20")
		f.reason:SetText("for the raid")
		f.send:Click()
		eq(f.item:GetText(), "", "the fields are cleared")
		truthy(f.done:IsShown()); contains(f.done:GetText(), "Request sent")
		falsy(f.send:IsShown()); falsy(f.scroll:IsShown())
		f.inbox:Click()
		falsy(f:IsShown()); eq(V().mode, "inbox")
		eq(A().BankRequestsView.focus, ME .. ":1")
		local rows = shown(V().modes.inbox.frame.table.rows)
		eq(#rows, 1)
		eq(said(rows[1].cells.status), "Open"); eq(rows[1].cells.name:GetText(), "Testchar")
		eq(rows[1].cells.what:GetText(), "Linen Cloth"); eq(rows[1].cells.count:GetText(), "20")
		eq(rows[1].cells.detail:GetText(), "Withdraw - for the raid")
		eq(rows[1].buttons[1]:GetLabel(), "Cancel"); falsy(rows[1].buttons[2]:IsShown())
	end)

	it("asks for gold while the item box is empty and says what is wrong", function()
		local f = openForm()
		eq(f.amountLabel:GetText(), "Gold")
		f.amount:SetText("12")
		f.send:Click()
		eq(S():Get("bankreq", ME .. ":1").amount, 120000)
		f.again:Click()
		truthy(f.send:IsShown()); falsy(f.done:IsShown()); eq(f.amount:GetText(), "")
		f.send:Click()
		contains(said(f.status), "Gold")
		f.item:SetText("not an item")
		eq(f.amountLabel:GetText(), "How many")
		f.send:Click()
		contains(said(f.status), "item link or an item number")
	end)

	it("the kind buttons choose the kind", function()
		local f = openForm()
		f.kindButtons[2]:Click()
		eq(RV().kind, "deposit")
		eq(f.kindButtons[2].label:GetText(), "Deposit"); truthy(f.kindButtons[2]:IsSelected()); falsy(f.kindButtons[1]:IsSelected())
		f.amount:SetText("5")
		f.send:Click()
		contains(said(f.status), "item link or an item number")
		f.item:SetText("2589"); f.amount:SetText("3")
		f.send:Click()
		eq(S():Get("bankreq", ME .. ":1").kind, "deposit")
		f.again:Click()
		eq(RV().kind, "withdraw", "a new request starts as a withdrawal")
	end)

	it("the button of an item's row opens the panel with that item loaded, with a tooltip and an icon", function()
		stocked(); itemNames()
		local page = openPage()
		local row = shown(page.table.rows)[1]
		eq(row.ask:GetLabel(), "Request"); notNil(row.ask.icon)
		Mock.RunScript(row.ask, "OnEnter")
		eq(A().Widgets.Tooltip.Owner(), row.ask)
		contains(table.concat(A().Widgets.Tooltip.Lines(), " "), "Ask the bank for " .. row.data.name)
		isNil(F().frame, "nothing is built before the first click")
		row.ask:Click()
		local f = F().frame
		truthy(f:IsShown()); eq(f.item:GetText(), row.data.name); eq(RV().picked.id, row.data.itemID)
		eq(F():SelectedItem(), row.data.itemID); truthy(row.selection:IsShown())
		f.amount:SetText("1"); f.send:Click()
		eq(S():Get("bankreq", ME .. ":1").itemID, row.data.itemID)
	end)

	it("another row loads its item instead, and the item can still be changed in the panel", function()
		stocked(); itemNames()
		local page = openPage()
		local rows = shown(page.table.rows)
		rows[1].ask:Click()
		local f = F().frame
		f.reason:SetText("old")
		rows[2].ask:Click()
		eq(f.item:GetText(), rows[2].data.name); eq(f.reason:GetText(), "")
		Mock.TypeInto(f.item.edit, "118")
		f.amount:SetText("2"); f.send:Click()
		eq(S():Get("bankreq", ME .. ":1").itemID, 118)
	end)

	it("Esc closes the panel alone: the Accord window leaves the Esc list while it is open", function()
		openForm()
		local function listed(name)
			for _, n in ipairs(UISpecialFrames) do if n == name then return true end end
			return false
		end
		truthy(listed(F().NAME)); falsy(listed(A().Window.NAME))
		eq(_G[F().NAME], F().frame)
		F().frame:Hide()   -- what CloseSpecialWindows does
		Mock.Advance(1)
		truthy(listed(A().Window.NAME)); falsy(F():IsShown())
		eq(F():Inset(), 0)
	end)

	it("the cross and another page of the menu close it", function()
		local f = openForm()
		f.close:Click()
		falsy(f:IsShown())
		openForm()
		V():SetMode("tabs")
		falsy(f:IsShown())
	end)

	it("in the guild window it stands at the right of a wide page and over a narrow one", function()
		A().MemberCard.DETACH = false
		openPage()
		V().frame:SetWidth(1000)
		V().modes.requests.frame.new:Click()
		falsy(F().narrow); eq(F():Inset(), A().MemberCard.WIDTH + F().GAP)
		V().frame:SetWidth(600); V():Redraw()
		truthy(F().narrow); eq(F():Inset(), 0)
		A().MemberCard.DETACH = true
	end)
end)

describe("the requests in the Inbox", function()
	before_boot(function()
		guild(3)
		Mock.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		Mock.items.cached[LINEN] = true
	end)

	local function theirsOpen(kind, extra)
		local rec = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime(), requester = BOB, kind = kind or "withdraw",
			status = "open", itemID = LINEN, count = 9, created = GetServerTime(), history = { { s = "open", by = BOB, t = GetServerTime() - 7200 } } }
		for k, v in pairs(extra or {}) do rec[k] = v end
		S():Records("bankreq")[rec.id] = rec
	end

	it("Cancel asks, then cancels the player's own open request and hides it", function()
		local form = openForm()
		form.amount:SetText("5"); form.send:Click()
		local f = openInbox()
		local b = f.table.rows[1].buttons[1]
		b:Click()
		eq(b:GetLabel(), "Confirm")
		b:Click()   -- a double click does not confirm
		eq(S():Get("bankreq", ME .. ":1").status, "open")
		Mock.Advance(1)
		b:Click()
		eq(S():Get("bankreq", ME .. ":1").status, "cancelled")
		eq(#shown(f.table.rows), 0)
		f.closed:Click()
		eq(#shown(f.table.rows), 1)
		eq(said(shown(f.table.rows)[1].cells.status), "Cancelled")
	end)

	it("the Item column takes the free width before Requester and Details, and is never under 160 (#389)", function()
		theirsOpen()
		local f = openInbox()
		local t = f.table
		local function w(id) for i, c in ipairs(t.columns) do if c.id == id then return t.pos[i].w end end end
		for _, width in ipairs({ 1000, 1300, 1700 }) do
			t:SetWidth(width)
			t:Layout()
			truthy(w("what") >= 160, width .. ": " .. w("what"))
			truthy(w("what") >= w("detail"), width .. ": more than Details")
		end
		truthy(w("what") > w("name"), "wide: the item first")
	end)

	it("a member sees the requests of others, but only the buttons of their own", function()
		theirsOpen("donation")
		local f = openInbox()
		contains(f.explain:GetText(), "cancel your own")
		local rows = shown(f.table.rows)
		eq(#rows, 1); eq(rows[1].cells.name:GetText(), "Bob"); falsy(rows[1].buttons[1]:IsShown())
		f.mine:Click()
		eq(#shown(f.table.rows), 0, "only mine")
		contains(f.table.empty:GetText(), "No open or approved request")
	end)

	it("an officer sees Approve, Reject and Fulfilled, and Reject asks for the reason", function()
		asOfficer()
		theirsOpen()
		local f = openInbox()
		local row = shown(f.table.rows)[1]
		eq(row.buttons[1]:GetLabel(), "Approve"); eq(row.buttons[2]:GetLabel(), "Reject"); eq(row.buttons[3]:GetLabel(), "Fulfilled")
		row.buttons[1]:Click()
		eq(S():Get("bankreq", BOB .. ":1").status, "approved")
		row = shown(f.table.rows)[1]
		eq(said(row.cells.status), "Approved"); eq(row.buttons[1]:GetLabel(), "Reject"); eq(row.buttons[2]:GetLabel(), "Fulfilled")
		row.buttons[1]:Click()
		local d = F().reject
		truthy(d:IsShown()); contains(d.body:GetText(), "Bob"); contains(d.body:GetText(), "Linen Cloth x9")
		d.cancel:Click()
		eq(S():Get("bankreq", BOB .. ":1").status, "approved", "nothing happens on Cancel")
		row.buttons[1]:Click()
		d.reason:SetText("sorry, out of stock")
		d.ok:Click()
		falsy(d:IsShown())
		eq(S():Get("bankreq", BOB .. ":1").status, "rejected")
		eq(S():Get("bankreq", BOB .. ":1").note, "sorry, out of stock")
	end)

	it("Fulfilled asks before it closes the request (#488)", function()
		asOfficer()
		theirsOpen()
		local f = openInbox()
		local b = shown(f.table.rows)[1].buttons[3]
		b:Click()
		eq(b:GetLabel(), "Confirm")
		eq(S():Get("bankreq", BOB .. ":1").status, "open")
		Mock.Advance(1)
		b:Click()
		eq(S():Get("bankreq", BOB .. ":1").status, "fulfilled")
	end)

	it("the tooltip of a row gives the history", function()
		asOfficer()
		theirsOpen("withdraw", { reason = "gear" })
		local f = openInbox()
		local row = shown(f.table.rows)[1]
		A().Widgets.Tooltip.Show(row, A().BankRequestsView.TooltipLines(row.data), "RIGHT")
		local lines = A().Widgets.Tooltip.Lines()
		eq(lines[2], "gear"); eq(lines[3], "Open by Bob, 2 h ago")
	end)
end)

describe("picking from the bank contents", function()
	before_boot(function() guild(3) itemNames() end)

	it("sums each item over the tabs this member sees, with the age of the oldest snapshot that holds it", function()
		stocked()
		local items = R():BankItems()
		eq(items[LINEN].available, 35); eq(items[LINEN].time, GetServerTime() - 2 * 86400); eq(items[LINEN].author, BOB)
		eq(items[COPPER].available, 7)
		isNil(items[SILK], "the officers' tab is not shown to a member")
	end)

	it("an officer picks from the officers' tab too", function()
		asOfficer(); stocked()
		eq(R():BankItems()[SILK].available, 50)
	end)

	it("lists the items by name, searches by name or number and shows how many are available", function()
		stocked()
		local all = RV().Choices("")
		eq(#all, 2); eq(all[1].name, "Copper Bar"); eq(all[2].name, "Linen Cloth")
		eq(all[2].available, 35); contains(all[2].text, "Linen Cloth - 35")
		eq(#RV().Choices("linen"), 1); eq(RV().Choices("  CLOTH ")[1].id, LINEN); eq(RV().Choices("2840")[1].id, COPPER)
		eq(#RV().Choices("mithril"), 0)
	end)

	it("caps a withdrawal at what the bank holds, and says the most it may ask", function()
		stocked()
		local rec, why, most = R():Create({ kind = "withdraw", itemID = LINEN, count = 36 })
		falsy(rec); eq(why, "stock"); eq(most, 35)
		eq(R():OpenCount(), 0)
		truthy(R():Create({ kind = "withdraw", itemID = LINEN, count = 35 }))
	end)

	it("keeps 1-9999 and does not cap a deposit, a donation or an item the snapshots do not show (the fallback)", function()
		stocked()
		snapshot(BOB, 4, { { 159, 20000 } })
		eq(R():MaxCount("withdraw", 159), 9999)
		eq(select(2, R():Create({ kind = "withdraw", itemID = 159, count = 10000 })), "count")
		eq(select(2, R():Create({ kind = "withdraw", itemID = LINEN, count = 0 })), "count")
		truthy(R():Create({ kind = "deposit", itemID = LINEN, count = 500 }))
		truthy(R():Create({ kind = "donation", itemID = LINEN, count = 500 }))
		truthy(R():Create({ kind = "withdraw", itemID = 118, count = 500 }), "not in the bank as seen")
		truthy(R():Create({ kind = "withdraw", itemID = SILK, count = 500 }), "in a tab this member cannot see")
	end)

	it("reads the box: the picked item, a link or a number, or the exact name of one bank item", function()
		stocked()
		eq(RV().Resolve("withdraw", "linen cloth"), LINEN)
		eq(RV().Resolve("withdraw", "|cffffffff|Hitem:118::::::::60:::::|h[Potion]|h|r"), 118)
		eq(RV().Resolve("withdraw", "2840"), COPPER)
		eq(RV().Resolve("withdraw", "Anything", { id = SILK, text = "Anything" }), SILK)
		isNil(RV().Resolve("withdraw", ""))
		eq(select(2, RV().Resolve("withdraw", "linen")), "item", "a part of a name is a search, not a choice")
		eq(select(2, RV().Resolve("deposit", "linen cloth")), "item", "only a withdrawal picks by name")
		Mock.items.info[2592] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		Mock.items.cached[2592] = true
		snapshot(BOB, 5, { { 2592, 1 } })
		eq(select(2, RV().Resolve("withdraw", "Linen Cloth")), "pick", "two items share the name")
		eq(RV().Resolve("withdraw", "Linen Cloth", { id = 2592, text = "Linen Cloth" }), 2592)
	end)

	it("the line under the box gives the quantity and the age of the snapshot (the provenance label)", function()
		contains(RV().BankLine("").text, "No bank contents seen yet")
		stocked()
		local none = RV().BankLine("")
		contains(none.text, "choose from 2 bank items"); eq(none.info.observedAt, GetServerTime() - 2 * 86400)
		local linen = RV().BankLine("Copper Bar")
		eq(linen.text, "7 in the bank"); eq(linen.max, 7)
		eq(linen.info.source, "shared"); eq(linen.info.set, "bank"); eq(linen.info.author, BOB); eq(linen.info.observedAt, GetServerTime() - 3 * 3600)
		contains(RV().BankLine("118").text, "Not in the bank")
		eq(RV().CappedAmount("Copper Bar", "50"), "7")
		isNil(RV().CappedAmount("Copper Bar", "7")); isNil(RV().CappedAmount("118", "50")); isNil(RV().CappedAmount("", "50"))
	end)

	it("the form refuses more than the bank holds and says how much it holds", function()
		stocked()
		local ok, text = RV().Submit({ kind = "withdraw", item = "Copper Bar", amount = "8" })
		falsy(ok); contains(text, "only 7")
		truthy(RV().Submit({ kind = "withdraw", item = "Copper Bar", amount = "7" }))
		eq(S():Get("bankreq", ME .. ":1").itemID, COPPER); eq(S():Get("bankreq", ME .. ":1").count, 7)
	end)
end)

describe("the tip", function()
	before_boot(function() guild(3) itemNames() end)

	local function ask(tip, extra)
		local spec = { kind = "withdraw", itemID = LINEN, count = 2, tip = tip }
		for k, v in pairs(extra or {}) do spec[k] = v end
		return R():Create(spec)
	end

	it("is optional whole gold up to 10,000 on a withdrawal of an item; 0 is none", function()
		eq(R().MAX_TIP, 10000 * GOLD)
		eq(ask(5 * GOLD).tip, 5 * GOLD)
		isNil(ask(0).tip); isNil(ask(nil).tip)
		eq(ask(R().MAX_TIP).tip, R().MAX_TIP)
		for _, bad in ipairs({ -GOLD, 1, GOLD + 1, 1.5 * GOLD, R().MAX_TIP + GOLD, "5" }) do
			eq(select(2, ask(bad)), "tip", "tip " .. tostring(bad))
		end
	end)

	it("goes with a withdrawal of an item only", function()
		eq(select(2, R():Create({ kind = "deposit", itemID = LINEN, count = 1, tip = GOLD })), "tip")
		eq(select(2, R():Create({ kind = "donation", itemID = LINEN, count = 1, tip = GOLD })), "tip")
		eq(select(2, R():Create({ kind = "withdraw", amount = 5 * GOLD, tip = GOLD })), "tip")
		eq(R():OpenCount(), 0)
	end)

	it("is read from the box in whole gold pieces", function()
		isNil(RV().ParseTip("")); isNil(RV().ParseTip(nil)); isNil(RV().ParseTip(" 0 "))
		eq(RV().ParseTip("5"), 5 * GOLD); eq(RV().ParseTip("10 000"), 10000 * GOLD)
		for _, bad in ipairs({ "-1", "1.5", "five", "10001", "1g" }) do eq(RV().ParseTip(bad), false, bad) end
		local ok, text = RV().Submit({ kind = "withdraw", item = "2589", amount = "1", tip = "1.5" })
		falsy(ok); contains(text, "Tip")
		ok, text = RV().Submit({ kind = "withdraw", item = "2589", amount = "1", tip = "3" })
		truthy(ok); contains(text, "3g"); contains(text, "deposit it in the bank")
		eq(S():Get("bankreq", ME .. ":1").tip, 3 * GOLD)
		ok, text = RV().Submit({ kind = "withdraw", item = "", amount = "10", tip = "3" })
		falsy(ok); contains(text, "only when you ask for an item")
		truthy(RV().Submit({ kind = "deposit", item = "2589", amount = "1", tip = "3" }), "a hidden tip box is ignored")
		isNil(S():Get("bankreq", ME .. ":2").tip)
	end)

	it("a record with a badly shaped tip is refused, and a tip never changes after the opening", function()
		local good = ask(2 * GOLD)
		truthy(R().ValidRecord(good, S()))
		local function with(k, v) local r = S().Copy(good) r[k] = v return r end
		falsy(R().ValidRecord(with("tip", 5), S())); falsy(R().ValidRecord(with("tip", "20000"), S()))
		falsy(R().ValidRecord(with("tip", R().MAX_TIP + GOLD), S())); falsy(R().ValidRecord(with("kind", "donation"), S()))
		truthy(R().Transition(good, with("status", "approved")))
		falsy(R().Transition(good, with("tip", 3 * GOLD)))
		local gone = S().Copy(good); gone.tip = nil
		falsy(R().Transition(good, gone))
		eq(R():Cancel(good.id).tip, 2 * GOLD, "a new revision keeps it")
	end)

	it("a record with every field at its largest stays inside the size limit of a request", function()
		local rec = { id = ME .. ":999999999", name = ("n"):rep(R().MAX_NAME), left = true, author = ME, rev = 2147483647, time = GetServerTime(), requester = ME, kind = "withdraw",
			status = "rejected", itemID = 2147483647, count = 9999, tip = R().MAX_TIP, reason = ("x"):rep(120), note = ("y"):rep(120),
			created = GetServerTime(), history = {} }
		for i = 1, R().MAX_HISTORY do rec.history[i] = { s = "cancelled", by = ME, t = GetServerTime(), left = i == R().MAX_HISTORY or nil } end
		truthy(R().ValidRecord(rec, S()))
		truthy(A().Config.EstimateSize(rec) <= S().SETS.bankreq.maxBytes, tostring(A().Config.EstimateSize(rec)))
	end)

	it("every member sees the tip of every request; the one switch can still hide the others' tips", function()
		ask(2 * GOLD)
		theirs(1, { tip = 7 * GOLD })
		local function tips()
			local out = {}
			for _, r in ipairs(R():List()) do out[r.requester] = r.tip or 0 end
			return out
		end
		eq(tips()[ME], 2 * GOLD); eq(tips()[BOB], 7 * GOLD, "SPEC-10 Q16: a member sees somebody else's tip")
		for _, r in ipairs(RV().Rows({})) do
			if r.requester == BOB then truthy(r.tipText) end
		end
		R().TIP_VISIBLE_TO = "officers"
		eq(tips()[ME], 2 * GOLD); eq(tips()[BOB], 0, "hidden by the switch")
		for _, r in ipairs(RV().Rows({})) do
			if r.requester == BOB then
				isNil(r.tipText)
				for _, line in ipairs(RV().TooltipLines(r)) do falsy(type(line) == "table" and line.text:find("Tip:")) end
			end
		end
		asOfficer()
		eq(tips()[BOB], 7 * GOLD, "an officer sees it with either value")
		R().TIP_VISIBLE_TO = "everyone"
	end)

	it("with the switch on officers, the requester's alt sees the tip too", function()
		theirs(1, { tip = 7 * GOLD })
		R().TIP_VISIBLE_TO = "officers"
		for _, pair in ipairs({ { ME, BOB }, { BOB, ME } }) do
			S():Records("accounts")[pair[1]] = { id = pair[1], author = pair[1], rev = 1, time = GetServerTime(), token = "T",
				chars = { { guid = pair[1] }, { guid = pair[2] } } }
		end
		eq(R():List()[1].tip, 7 * GOLD)
		R().TIP_VISIBLE_TO = "everyone"
	end)

	it("What I share says the tip of the player's own requests", function()
		ask(4 * GOLD)
		local lines
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "bankreq" then lines = table.concat(r.lines, "\n") end end
		contains(lines, "tip 4 gold")
	end)
end)

describe("an older client and the tip", function()
	-- The rules of a client from before M8.7: it does not know `tip`, so it neither checks nor compares it.
	local function older(c)
		local Req = c:addon().BankRequests
		local valid = Req.ValidRecord
		Req.ValidRecord = function(rec, s)
			local plain = {}
			for k, v in pairs(rec) do plain[k] = v end
			plain.tip = nil
			return valid(plain, s)
		end
		Req.Transition = function(held, rec)
			return held.requester == rec.requester and held.kind == rec.kind and held.itemID == rec.itemID and held.count == rec.count
				and held.amount == rec.amount and held.created == rec.created
		end
	end

	it("accepts the request, and an older officer's decision keeps the tip on every client", function()
		local sim = Sim.new{ clients = 4, officers = { 1, 2 }, seed = 93 }
		sim:advance(40)
		older(sim:client(1))
		local id = sim:client(3):addon().BankRequests:Create({ kind = "withdraw", itemID = LINEN, count = 2, tip = 6 * GOLD }).id
		sim:advance(60)
		eq(sim:client(1):addon().Store:Get("bankreq", id).tip, 6 * GOLD, "held as it came")
		truthy(sim:client(1):addon().BankRequests:Decide(id, "approved"))
		sim:advance(60)
		for i = 1, 4 do
			local r = sim:client(i):addon().Store:Get("bankreq", id)
			eq(r.status, "approved", "client " .. i); eq(r.tip, 6 * GOLD, "client " .. i)
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i .. " refused nothing")
		end
	end)
end)

describe("the form picks from the bank", function()
	before_boot(function() guild(3) itemNames() end)

	local function open()
		stocked()
		Mock.Slash("/accord bank")
		V():SetMode("requests")
		V().modes.requests.frame.new:Click()
		return AzerothAccord.BankRequestForm.frame
	end

	local function shownRows(list)
		local out = {}
		for _, b in ipairs(list.rows) do if b:IsShown() then out[#out + 1] = b end end
		return out
	end

	it("opens the list on the box, filters it while typing, and a click picks the item", function()
		local f = open()
		falsy(f.picker:IsShown())
		f.item.edit:SetFocus()
		truthy(f.picker:IsShown()); eq(#shownRows(f.list), 2)
		contains(f.stock:GetText(), "choose from 2 bank items")
		truthy(f.prov:IsShown()); eq(f.prov.text:GetText(), "2 d ago")
		Mock.TypeInto(f.item.edit, "lin")
		eq(#shownRows(f.list), 1); contains(shownRows(f.list)[1].label:GetText(), "Linen Cloth - 35")
		shownRows(f.list)[1]:Click()
		falsy(f.picker:IsShown()); eq(f.item:GetText(), "Linen Cloth"); eq(f.stock:GetText(), "35 in the bank")
		Mock.TypeInto(f.amount.edit, "100")
		eq(f.amount:GetText(), "35", "the quantity stops at what the bank holds")
		Mock.TypeInto(f.gift.edit, "5")
		f.send:Click()
		local rec = S():Get("bankreq", ME .. ":1")
		eq(rec.itemID, LINEN); eq(rec.count, 35); eq(rec.tip, 5 * GOLD)
		eq(f.item:GetText(), ""); eq(f.gift:GetText(), "")
		f.inbox:Click()
		local row = V().modes.inbox.frame.table.rows[1]
		eq(row.cells.gift:GetText(), "5g")
		contains(A().BankRequestsView.TooltipLines(row.data)[2].text, "Tip: 5g")
	end)

	it("a quantity typed first is capped when the item is chosen", function()
		local f = open()
		Mock.TypeInto(f.amount.edit, "100")
		eq(f.amount:GetText(), "100", "no item yet")
		f.item.edit:SetFocus()
		shownRows(f.list)[1]:Click()
		eq(f.item:GetText(), "Copper Bar"); eq(f.amount:GetText(), "7")
	end)

	it("a pasted link closes the list and still works", function()
		local f = open()
		f.item.edit:SetFocus()
		Mock.TypeInto(f.item.edit, "|cffffffff|Hitem:118::::::::60:::::|h[Potion]|h|r")
		falsy(f.picker:IsShown()); contains(f.stock:GetText(), "Not in the bank")
		f.amount:SetText("3"); f.send:Click()
		eq(S():Get("bankreq", ME .. ":1").itemID, 118)
	end)

	it("a deposit has no list, no bank line and no tip box; a click elsewhere closes the list", function()
		local f = open()
		f.item.edit:SetFocus()
		f.catcher:Click()
		falsy(f.picker:IsShown())
		f.item.edit:ClearFocus(); f.item.edit:SetFocus()
		truthy(f.picker:IsShown())
		f.kindButtons[2]:Click()
		falsy(f.picker:IsShown()); falsy(f.gift:IsShown()); falsy(f.stock:IsShown()); falsy(f.prov:IsShown())
		f.item.edit:ClearFocus(); f.item.edit:SetFocus()
		falsy(f.picker:IsShown())
		f.kindButtons[1]:Click()
		falsy(f.gift:IsShown(), "no item yet: a gold withdrawal takes no tip"); truthy(f.stock:IsShown())
		Mock.TypeInto(f.item.edit, "lin")
		truthy(f.gift:IsShown())
	end)

	it("takes Tab between its fields, and Enter sends only with the list closed (#494)", function()
		local f = open()
		f.item.edit:SetFocus()
		truthy(f.picker:IsShown())
		Mock.RunScript(f.item.edit, "OnEnterPressed")
		falsy(f.picker:IsShown(), "Enter closes the list")
		isNil(S():Get("bankreq", ME .. ":1"), "and sends nothing")
		f.item.edit:SetFocus()
		truthy(f.picker:IsShown())
		Mock.RunScript(f.item.edit, "OnTabPressed")
		falsy(f.picker:IsShown(), "Tab leaves no list over the next field")
		truthy(f.amount.edit:HasFocus())
		Mock.TypeInto(f.item.edit, "|cffffffff|Hitem:118::::::::60:::::|h[Potion]|h|r")
		f.amount:SetText("3")
		Mock.RunScript(f.amount.edit, "OnEnterPressed")
		eq(S():Get("bankreq", ME .. ":1").itemID, 118)
	end)
end)

describe("the author who left the guild (#505)", function()
	before_boot(function() guild(1) end)

	local function held(n) return S():Get("bankreq", BOB .. ":" .. (n or 1)) end

	-- Bob (or the member named) is no longer in the roster, and the client reads it again.
	local function leaves(guid)
		local members = Mock.guild.members
		for i = #members, 1, -1 do
			if members[i].guid == (guid or BOB) then table.remove(members, i) end
		end
		Mock.Fire("GUILD_ROSTER_UPDATE")
		A().Store:RosterChanged()
		A().Roster:Build()
		Mock.Advance(R().SWEEP_DELAY + 1)
	end

	local function readAgain()
		Mock.Advance(R().LEFT_AFTER)
		A().Roster:Build()
		Mock.Advance(R().SWEEP_DELAY + 1)
	end

	local function officer()
		A().Role:Refresh()
		A().Roster:Build()
		Mock.Advance(R().SWEEP_DELAY + 1)
	end

	it("never rebuilds the roster itself: a change meanwhile leaves the check to the next rebuild", function()
		officer()
		A().Actions.Refresh = function() return {} end   -- the Action Center reads the roster too
		Mock.Advance(60)   -- past what the login set
		local roster, req = A().Roster, R()
		local checks, sweep = 0, req.Sweep
		req.Sweep = function(...) checks = checks + 1 return sweep(...) end
		roster:Build()   -- queues the check
		Mock.Fire("GUILD_ROSTER_UPDATE")
		local builds = roster.state.builds
		Mock.Advance(req.SWEEP_DELAY + 1)
		eq(roster.state.builds, builds, "the check read nothing")
		eq(checks, 0)
		Mock.Advance(roster.BACKGROUND_DELAY + req.SWEEP_DELAY)
		eq(roster.state.builds, builds + 1, "the rebuild after the background delay")
		eq(checks, 1, "which queued the check again")
	end)

	it("closes the open and approved requests after complete roster reads, and keeps the name", function()
		officer()
		if Mock.engine then   -- there a record comes from a computer of its author, and a decision is a version of its own
			for n, status in ipairs({ false, "approved", "fulfilled" }) do
				local rec = theirs(n)
				S():Records("bankreq")[rec.id] = nil
				truthy(S():Accept("bankreq", rec, { sender = "Bob", dist = "GUILD" }))
				if status then truthy(R():Decide(rec.id, status)) end
			end
		else theirs(1); theirs(2, { status = "approved", author = ME, rev = 2 }); theirs(3, { status = "fulfilled", author = ME, rev = 2 }) end
		readAgain()   -- these records carry no name (an older version): it is seen in the roster
		leaves()
		eq(held(1).status, "open", "one read is not enough")
		readAgain()
		for n = 1, 2 do
			local r = held(n)
			eq(r.status, "rejected", n); eq(r.left, true); eq(r.name, "Bob"); eq(r.author, ME); isNil(r.note)
			eq(r.history[#r.history].left, true)
			truthy(R().ValidRecord(r, S()))
		end
		eq(held(1).rev, 2); eq(held(2).rev, 3)
		eq(held(3).status, "fulfilled", "a closed request stays"); isNil(held(3).left)
		eq(R():OpenCount(), 0)
		local row = R():Get(BOB .. ":1")
		eq(row.name, "Bob"); eq(row.left, true); eq(#row.moves, 0)
		eq(R():Standings()[R().AccountOf(BOB)].rejected, 0, "not counted as a refusal")
	end)

	it("says so in the Inbox and in the tooltip", function()
		officer()
		theirs(1)
		readAgain()   -- these records carry no name (an older version): it is seen in the roster
		leaves()
		readAgain()
		local f = openInbox()
		f.closed:Click()
		local row = shown(f.table.rows)[1]
		eq(said(row.cells.status), "Left the guild"); eq(row.cells.name:GetText(), "Bob")
		local lines = RV().TooltipLines(row.data)
		eq(lines[2].text, "Bob left the guild, so the request was closed")
		contains(lines[#lines].text, "Closed: left the guild")
	end)

	it("a partial roster closes nothing", function()
		officer()
		theirs(1)
		local count = GetNumGuildMembers
		GetNumGuildMembers = function() return #Mock.guild.members + 5, 1, 1 end
		leaves()
		readAgain(); readAgain()
		GetNumGuildMembers = count
		eq(held().status, "open")
	end)

	it("a roster not loaded yet, or a member without a GUID, closes nothing", function()
		officer()
		theirs(1)
		Mock.guild.members[#Mock.guild.members + 1] = { name = "Ghost", level = 1, class = "MAGE", rank = 3, online = false, zone = "",
			note = "", officerNote = "" }
		leaves()
		readAgain(); readAgain()
		eq(held().status, "open")
		local count = GetNumGuildMembers
		GetNumGuildMembers = function() return 0, 0, 0 end
		A().Roster:Build()
		eq(R():Sweep(), 0)
		GetNumGuildMembers = count
		eq(held().status, "open")
	end)

	it("an author who is still in the guild is untouched, also when seen again before the wait is over", function()
		officer()
		theirs(1)
		readAgain(); readAgain()
		eq(held().status, "open"); eq(held().rev, 1)
		local bob
		for _, m in ipairs(Mock.guild.members) do if m.guid == BOB then bob = m end end
		leaves()
		Mock.guild.members[#Mock.guild.members + 1] = bob
		readAgain()
		eq(held().status, "open"); eq(held().rev, 1)
		leaves()
		eq(held().status, "open", "the wait starts again")
	end)

	it("an alt of the same account still in the guild keeps the request; a BattleTag alone does not", function()
		officer()
		theirs(1)
		for _, pair in ipairs({ { BOB, OFF }, { OFF, BOB } }) do
			S():Records("accounts")[pair[1]] = { id = pair[1], author = pair[1], rev = 1, time = GetServerTime(), token = "T",
				chars = { { guid = pair[1] }, { guid = pair[2] } } }
		end
		A().Accounts:MarkDirty()
		leaves()
		readAgain()
		eq(held().status, "open")
		S():Records("accounts")[OFF].chars = { { guid = OFF } }
		for _, guid in ipairs({ BOB, OFF }) do
			S():Records("contacts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), account = "T", battleTag = "Bob#1234" }
		end
		A().Accounts:MarkDirty()
		readAgain(); readAgain()
		eq(held().status, "rejected"); eq(held().left, true)
	end)

	it("a member's client closes nothing, and keeps the name it saw", function()
		guild(3)
		officer()
		theirs(1)
		readAgain()
		leaves()
		readAgain(); readAgain()
		eq(held().status, "open")
		eq(R():Get(BOB .. ":1").name, "Bob")
	end)

	it("a new request carries the author's name; a left mark goes with a rejection only", function()
		A().Roster:Build()
		local rec = R():Create({ kind = "withdraw", amount = 100 })
		eq(rec.name, "Testchar")
		local function with(k, v) local r = S().Copy(rec) r[k] = v return r end
		falsy(R().ValidRecord(with("left", true), S()))
		falsy(R().ValidRecord(with("name", "|cffff0000x"), S()))
		falsy(R().ValidRecord(with("name", ("x"):rep(R().MAX_NAME + 1)), S()))
		local closed = with("status", "rejected")
		closed.left = true
		truthy(R().ValidRecord(closed, S()))
		falsy(R().ValidRecord(with("left", "yes"), S()))
	end)

	it("the close reaches every client, loses to Fulfilled and wins over an older state", function()
		local sim = Sim.new{ clients = 4, officers = { 1, 2 }, seed = 95 }
		sim:advance(40)
		local gone = Sim.guidOf(3)
		local a = sim:client(3):addon().BankRequests:Create({ kind = "withdraw", amount = 100000 }).id
		local b = sim:client(3):addon().BankRequests:Create({ kind = "withdraw", amount = 200000 }).id
		sim:advance(60)
		truthy(sim:client(1):addon().BankRequests:Decide(b, "approved"))
		sim:advance(60)
		sim:client(3):logout()
		for _, i in ipairs({ 1, 2, 4 }) do
			local c = sim:client(i)
			for n = #c.Mock.guild.members, 1, -1 do
				if c.Mock.guild.members[n].guid == gone then table.remove(c.Mock.guild.members, n) end
			end
			c.Mock.Fire("GUILD_ROSTER_UPDATE")
		end
		-- officer 2 marks b fulfilled while officer 1, which has not heard it yet, closes both
		sim:client(2):restrict({ lockdown = true })
		truthy(sim:client(2):addon().BankRequests:Decide(b, "fulfilled"))
		local req = sim:client(1):addon().BankRequests
		sim:client(1):addon().Roster:Build()
		req:Sweep()
		sim:advance(req.LEFT_AFTER + 1)
		sim:client(1):addon().Roster:Build()
		req:Sweep()
		sim:advance(30)
		sim:client(2):restrict({ lockdown = false })
		sim:advance(400)
		for _, i in ipairs({ 1, 2, 4 }) do
			local S2 = sim:client(i):addon().Store
			local ra, rb = S2:Get("bankreq", a), S2:Get("bankreq", b)
			eq(ra.status, "rejected", "client " .. i); eq(ra.left, true); eq(ra.name, sim:charName(3))
			eq(rb.status, "fulfilled", "client " .. i); isNil(rb.left)
			eq(S2.stats.reasons.owner, nil, "client " .. i .. " refused no record")
			eq(S2.stats.reasons.authority, nil)
		end
	end)
end)

describe("review DAT-03, DAT-08, DAT-09", function()
	before_boot(function() guild(3) end)

	local function decided(author, status)
		local t = GetServerTime()
		return { id = ME .. ":7", author = author, rev = 2, time = t, requester = ME, kind = "withdraw", amount = 500,
			status = status or "fulfilled", created = t - 60, history = { { s = "open", by = ME, t = t - 60 }, { s = status or "fulfilled", by = author, t = t } } }
	end

	it("DAT-03: an officer passes on the decision of an officer who was demoted or left since; a member cannot", function()
		if Mock.engine then   -- who carries it proves nothing there: a present officer confirms it (Tests/test_engine_officers.lua)
			eq((S():Accept("bankreq", decided(BOB), { sender = "Boss" })), false)
			return
		end
		truthy(S():Accept("bankreq", decided(BOB), { sender = "Boss" }), "Bob decided as an officer and is a member now")
		eq(S():Get("bankreq", ME .. ":7").status, "fulfilled")
		local gone = decided("Player-1-00000D0D", "rejected")
		gone.id = ME .. ":8"
		truthy(S():Accept("bankreq", gone, { sender = "Boss" }), "the officer left the guild")
		local forged = decided(BOB, "approved")
		forged.id = ME .. ":9"
		eq(select(2, S():Accept("bankreq", forged, { sender = "Bob" })), "authority")
	end)

	it("DAT-08: a new request never reuses the number of one pruned or lost from the store", function()
		local first = R():Create({ kind = "withdraw", amount = 100 })
		eq(first.id, ME .. ":1")
		truthy(R():Cancel(first.id))
		S():Records("bankreq")[first.id] = nil   -- retention removed it here; other clients may still hold it
		eq(R():Create({ kind = "withdraw", amount = 100 }).id, ME .. ":2")
	end)

	it("DAT-09: a reason or a note with `|` codes or control characters is refused on receipt, and an old one is shown clean", function()
		local good = decided(BOB)
		good.reason, good.note = "for the raid", "next week"
		truthy(R().ValidRecord(good, S()))
		local function with(k, v) local r = S().Copy(good) r[k] = v return r end
		falsy(R().ValidRecord(with("reason", "|TInterface\Icons\x:64|t"), S()))
		falsy(R().ValidRecord(with("reason", "a\nb"), S()))
		falsy(R().ValidRecord(with("note", "|cffff0000red|r"), S()))
		eq(select(2, S():Accept("bankreq", with("reason", "|Hitem:1|h[x]|h"), { sender = "Boss" })), "owner")
		-- a record held from before the rule
		local held = with("reason", "|TInterface\Icons\x:64|t big")
		held.note = "|cffff0000no|r"
		S():Records("bankreq")[held.id] = held
		local row = R():Get(held.id)
		falsy(row.reason:find("|", 1, true)); falsy(row.note:find("|", 1, true))
	end)
end)

describe("four eyes: no officer approves or fulfils a request of their own account (BANK-30, #513)", function()
	before_boot(function() guild(1) end)

	local function request(requester, n)
		local t = GetServerTime()
		local rec = { id = requester .. ":" .. n, author = requester, rev = 1, time = t, requester = requester, kind = "withdraw",
			status = "open", amount = 500, created = t, history = { { s = "open", by = requester, t = t } } }
		S():Records("bankreq")[rec.id] = rec
		return rec.id
	end
	local function decision(id, requester, by, status)
		local r = S().Copy(S():Get("bankreq", id))
		r.status, r.author, r.rev, r.time = status, by, 2, r.time + 5
		r.history = { r.history[1], { s = status, by = by, t = r.time } }
		return r
	end
	local function accounts(guid, other)
		S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = guid, chars = { { guid = other } } }
		A().Accounts:MarkDirty()
	end
	local function row(id) return R():Get(id) end

	it("the officer's own request: approve and fulfil are refused here and from another client; reject and cancel stay", function()
		A().Role:Refresh()
		local id = R():Create({ kind = "withdraw", amount = 100 }).id
		truthy(row(id).blocked.approved); truthy(row(id).blocked.fulfilled); falsy(row(id).blocked.rejected)
		eq(select(2, R():Decide(id, "approved")), "own")
		eq(select(2, R():Decide(id, "fulfilled")), "own")
		eq(S():Get("bankreq", id).status, "open")
		truthy(R():Cancel(id), "withdrawing stays allowed")

		local theirs_ = request(OFF, 1)
		for _, status in ipairs({ "approved", "fulfilled" }) do
			eq(select(2, S():Accept("bankreq", decision(theirs_, OFF, OFF, status), { sender = "Boss" })), "owner")
		end
		eq(S():Get("bankreq", theirs_).status, "open")
		truthy(S():Accept("bankreq", decision(theirs_, OFF, OFF, "rejected"), { sender = "Boss" }))
	end)

	it("another member's request: allowed, also when its requester passes the decision on", function()
		A().Role:Refresh()
		local id = request(BOB, 1)
		isNil(row(id).blocked)
		truthy(R():Decide(id, "approved"))
		local own = request(OFF, 2)
		truthy(S():Accept("bankreq", decision(own, OFF, ME, "approved"), { sender = "Boss" }), "decided by somebody else")
	end)

	it("an alt of the same account counts as their own", function()
		A().Role:Refresh()
		accounts(OFF, BOB); accounts(BOB, OFF)
		local id = request(BOB, 1)
		eq(select(2, S():Accept("bankreq", decision(id, BOB, OFF, "approved"), { sender = "Boss" })), "owner")
		accounts(ME, BOB); accounts(BOB, ME)
		truthy(row(id).blocked)
		eq(select(2, R():Decide(id, "fulfilled")), "own")
	end)

	it("a link that is not proved compares the characters only", function()
		A().Role:Refresh()
		accounts(OFF, BOB)   -- one side only
		local id = request(BOB, 1)
		truthy(S():Accept("bankreq", decision(id, BOB, OFF, "approved"), { sender = "Boss" }))
		isNil(row(id).blocked)
	end)

	it("the row's buttons are disabled and say why", function()
		A().Role:Refresh()
		R():Create({ kind = "withdraw", amount = 100 })
		local f = openInbox()
		local seen = {}
		for _, b in ipairs(f.table.rows[1].buttons) do
			if b:IsShown() then
				seen[b.action] = b:IsEnabled() and true or false
				if b.blocked then
					local tip = RV().ButtonTip(b)
					eq(type(tip) == "table" and tip[2] or tip, "A request of your own account: another officer or the Guild Master must approve or fulfil it.")
				end
			end
		end
		eq(seen.cancel, true); eq(seen.approved, false); eq(seen.rejected, true); eq(seen.fulfilled, false)
	end)
end)

describe("four eyes: the Guild Master is the exception (BANK-30)", function()
	before_boot(function() guild(0) end)

	it("approves and fulfils their own request; the rank comes from the roster", function()
		A().Role:Refresh()
		local id = R():Create({ kind = "withdraw", amount = 100 }).id
		isNil(R():Get(id).blocked)
		truthy(R():Decide(id, "approved"))
		truthy(R():Decide(id, "fulfilled"))
		falsy(R().SelfDecision(ME, ME))
		truthy(R().SelfDecision(OFF, OFF), "an officer who is not the Guild Master")
	end)
end)
