-- The officers' inbox, the notices and the counter (M5.6; SPEC-08 BANK-23, BANK-24): how many requests wait, who is told when
-- a request arrives or is decided, the inbox with its "looks delivered" proposal, and the counter on the tab.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Inbox() return AzerothAccord.BankInbox end
local function V() return AzerothAccord.BankView end
local function text() return table.concat(Mock.PlainOutput(), "\n") end

local ME, BOB, BOBALT, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000C0C"
local LINEN = 2589
local HOUR = 3600

local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank or 3, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
		{ name = "Bobalt", level = 20, class = "WARRIOR", rank = 4, guid = BOBALT },
		{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = OFF },
	} }
end

local function names()
	Mock.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
	Mock.items.cached[LINEN] = true
end

local function account(guid, chars, token)
	local list = {}
	for i, g in ipairs(chars) do list[i] = { guid = g, name = "C" .. i } end
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = token, chars = list, main = chars[1] }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

-- A request record as another client would have sent it, announced on the Bus like an accepted remote record.
local function arrive(requester, n, status, extra, age)
	local id = requester .. ":" .. n
	local rec = { id = id, author = requester, rev = 1, time = GetServerTime(), requester = requester, kind = "withdraw", status = status or "open",
		itemID = LINEN, count = 20, created = GetServerTime() - (age or 0), history = { { s = "open", by = requester, t = GetServerTime() - (age or 0) } } }
	if rec.status ~= "open" and rec.status ~= "cancelled" then rec.author = OFF end
	for k, v in pairs(extra or {}) do rec[k] = v end
	S():Records("bankreq")[id] = rec
	A().Bus:Emit("STORE_CHANGED", "bankreq", id, "remote")
	return rec
end

local function asOfficer()
	guild(1)
	A().Role:Refresh()
end

local function entry(kind, name, item, count, t) return { kind = kind, name = name, itemID = item, count = count, t = t } end

local function log(author, tab, entries)
	local id = author .. ":log:" .. tab
	S():Records("bank")[id] = { id = id, author = author, rev = 1, time = GetServerTime(), kind = "log", tab = tab, rank = tab > 0 and 3 or nil,
		e = A().BankLog.Encode(entries), n = #entries }
end

describe("the counter", function()
	before_boot(function() guild(3) names() end)

	it("counts the open requests for an officer and nothing for a member", function()
		arrive(BOB, 1, "open"); arrive(BOB, 2, "open"); arrive(BOB, 3, "approved"); arrive(BOB, 4, "cancelled")
		eq(Inbox().PendingCount(), 0, "a member sees no counter")
		asOfficer()
		eq(Inbox().PendingCount(), 2, "approved and cancelled ones are not waiting for a decision")
	end)
end)

describe("the counter on the tab, the panel and the compartment", function()
	before_boot(function() guild(3) names() end)

	local function attach()
		Mock.communities.Open()
		return A().GuildTab.tab
	end

	it("shows the number on the tab for an officer, and nothing for 0 or for a member", function()
		local tab = attach()
		arrive(BOB, 1, "open")
		falsy(tab.badge:IsShown(), "a member: no mark")
		asOfficer()
		A().Bus:Emit("STORE_CHANGED", "bankreq", BOB .. ":1", "remote")
		truthy(tab.badge:IsShown()); eq(tab.badge.label:GetText(), "1")
		arrive(BOB, 2, "open")
		eq(tab.badge.label:GetText(), "2")
		arrive(BOB, 1, "approved", { rev = 2 }); arrive(BOB, 2, "rejected", { rev = 2 })
		falsy(tab.badge:IsShown(), "nothing waits")
	end)

	it("a tab that attaches after the counter was set shows it at once", function()
		asOfficer()
		arrive(BOB, 1, "open")
		A().Bus:Emit("ROLE_CHANGED")
		local tab = attach()
		eq(tab.badge.label:GetText(), "1")
	end)

	it("the Economy icon of the rail and the compartment tooltip say how many wait", function()
		asOfficer()
		arrive(BOB, 1, "open"); arrive(BOB, 2, "open")
		Mock.Slash("/accord bank")
		local bank = A().Shell.content.rail.items.economy   -- the Bank is the one page of Economy (M13.7): no tab, the icon
		eq(bank.name, "Economy")
		truthy(bank.badge:IsShown())
		eq(bank.badge.label:GetText(), "2")
		local tip = { lines = {} }
		function tip:AddLine(t) self.lines[#self.lines + 1] = t end
		A().Shell.FillTooltip(tip)
		contains(tip.lines, "2 bank request(s) waiting for an officer")
		arrive(BOB, 1, "approved", { rev = 2 }); arrive(BOB, 2, "approved", { rev = 2 })
		falsy(bank.badge:IsShown(), "nothing waits: no badge")
	end)
end)

-- The notices of M5, which the bank prints itself while the switch `actions` is off; with it on they go through the
-- notification centre (Tests/test_notify.lua).
describe("the notices", function()
	before_boot(function(M) M.features = { actions = false } guild(3) names() end)

	it("an install or a new guild starts silent: what is held counts as seen", function()
		asOfficer()
		local id = BOB .. ":1"
		S():Records("bankreq")[id] = { id = id, author = BOB, rev = 1, time = GetServerTime(), requester = BOB, kind = "withdraw", status = "open",
			itemID = LINEN, count = 20, created = GetServerTime(), history = {} }
		A().GuildKey:Data().bank = nil          -- the first run of this guild: nothing was ever told
		Inbox():Baseline()
		A().Bus:Emit("STORE_CHANGED", "bankreq", id, "remote")
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		falsy(text():find("New bank request"), "an old request is not news")
	end)

	it("an officer is told once about a new request, with who and what", function()
		asOfficer()
		Inbox():Baseline()
		arrive(BOB, 1, "open")
		arrive(BOB, 1, "open")   -- the same version again
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		local out = text()
		contains(out, "New bank request from Bob: Linen Cloth x20.")
		local _, n = out:gsub("New bank request", "")
		eq(n, 1)
	end)

	it("a member is not told about requests of others, and nobody about their own", function()
		Inbox():Baseline()
		arrive(BOB, 1, "open")
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		falsy(text():find("New bank request"))
		asOfficer()
		local rec = A().BankRequests:Create({ kind = "withdraw", amount = 100 })
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		falsy(text():find("New bank request"), "an officer's own request is no news")
	end)

	it("the requester is told when an officer approves, rejects or fulfils", function()
		Inbox():Baseline()
		local rec = A().BankRequests:Create({ kind = "withdraw", itemID = LINEN, count = 20 })
		local function decided(status, extra)
			local r = {}
			for k, v in pairs(S():Get("bankreq", rec.id)) do r[k] = v end
			r.status, r.author, r.rev, r.time = status, OFF, r.rev + 1, GetServerTime()
			r.history = { r.history[1], { s = status, by = OFF, t = GetServerTime() } }
			for k, v in pairs(extra or {}) do r[k] = v end
			S():Records("bankreq")[rec.id] = r
			A().Bus:Emit("STORE_CHANGED", "bankreq", rec.id, "remote")
			Mock.Advance(Inbox().NOTICE_WAIT + 1)
		end
		decided("approved")
		contains(text(), "Your bank request (Linen Cloth x20) was approved by Boss.")
		decided("fulfilled")
		contains(text(), "was marked as fulfilled by Boss")
	end)

	it("a rejection carries the officer's reason", function()
		Inbox():Baseline()
		local rec = A().BankRequests:Create({ kind = "withdraw", amount = 50000 })
		local r = S():Get("bankreq", rec.id)
		r.status, r.author, r.rev, r.note = "rejected", OFF, 2, "out of stock"
		r.history = { r.history[1], { s = "rejected", by = OFF, t = GetServerTime() } }
		A().Bus:Emit("STORE_CHANGED", "bankreq", rec.id, "remote")
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		contains(text(), "was rejected by Boss")
		contains(text(), "Reason: out of stock")
	end)

	it("the notices of one burst are printed together: three lines and the rest counted", function()
		asOfficer()
		Inbox():Baseline()
		for n = 1, 5 do arrive(BOB, n, "open") end
		Mock.Advance(1)
		falsy(text():find("New bank request"), "they wait for the rest of the burst")
		Mock.Advance(Inbox().NOTICE_WAIT)
		local _, lines = text():gsub("New bank request", "")
		eq(lines, 3)
		contains(text(), "...and 2 more bank notices")
	end)

	it("remembers what it told, so a reload does not repeat it", function()
		asOfficer()
		Inbox():Baseline()
		arrive(BOB, 1, "open")
		Mock.Advance(Inbox().NOTICE_WAIT + 1)
		eq(A().GuildKey:Data().bank.seen[BOB .. ":1"], "open")
	end)
end)

describe("the proposal: a movement of the bank that looks like the delivery", function()
	before_boot(function() guild(1) names() end)

	local function request(extra) return arrive(BOB, 1, "approved", extra, 5 * HOUR) end

	it("matches a withdrawal of the item by a character of the requester's account, after the request", function()
		account(BOB, { BOB, BOBALT }, "T"); account(BOBALT, { BOBALT, BOB }, "T")
		local now = GetServerTime()
		log(OFF, 1, { entry("withdraw", "Bobalt", LINEN, 20, now - 2 * HOUR) })
		local r = A().BankRequests:Get(request().id)
		local e = Inbox():Suggest(r)
		notNil(e); eq(e.name, "Bobalt"); eq(e.itemID, LINEN)
	end)

	it("does not match another kind, another item, a smaller count, an earlier time or another account", function()
		local now = GetServerTime()
		local r = A().BankRequests:Get(request().id)
		log(OFF, 1, { entry("deposit", "Bob", LINEN, 20, now - 2 * HOUR) })
		isNil(Inbox():Suggest(r), "a deposit is not a withdrawal")
		log(OFF, 1, { entry("withdraw", "Bob", 118, 20, now - 2 * HOUR) })
		isNil(Inbox():Suggest(r), "another item")
		log(OFF, 1, { entry("withdraw", "Bob", LINEN, 5, now - 2 * HOUR) })
		isNil(Inbox():Suggest(r), "fewer than asked")
		log(OFF, 1, { entry("withdraw", "Bob", LINEN, 20, now - 9 * HOUR) })
		isNil(Inbox():Suggest(r), "before the request")
		log(OFF, 1, { entry("withdraw", "Ann", LINEN, 20, now - 2 * HOUR) })
		isNil(Inbox():Suggest(r), "somebody else")
		log(OFF, 1, { entry("withdraw", "Bob-Realm", LINEN, 25, now - 2 * HOUR) })
		notNil(Inbox():Suggest(r), "the realm is ignored and more than asked is fine")
	end)

	it("a deposit or a donation of an item matches a deposit, and gold matches the money log", function()
		local now = GetServerTime()
		local rd = A().BankRequests:Get(arrive(BOB, 2, "approved", { kind = "donation" }, 5 * HOUR).id)
		log(OFF, 1, { entry("deposit", "Bob", LINEN, 20, now - HOUR) })
		notNil(Inbox():Suggest(rd))
		local rg = A().BankRequests:Get(arrive(BOB, 3, "approved", { kind = "withdraw", itemID = false, count = false, amount = 50000 }, 5 * HOUR).id)
		isNil(Inbox():Suggest(rg))
		log(OFF, 0, { entry("withdraw", "Bob", 0, 60000, now - HOUR) })
		local e = Inbox():Suggest(rg)
		notNil(e); eq(e.count, 60000)
	end)
end)

describe("the inbox mode", function()
	before_boot(function() guild(1) names() end)

	local function shown(frames)
		local out = {}
		for _, f in ipairs(frames) do if f:IsShown() then out[#out + 1] = f end end
		return out
	end

	it("is there for a member too, without proposals, counter or officer's buttons", function()
		guild(3)
		A().Role:Refresh()
		arrive(BOB, 1, "open", nil, HOUR)
		log(OFF, 1, { entry("withdraw", "Bob", LINEN, 20, GetServerTime() - 60) })
		Mock.Slash("/accord bank")
		truthy(V():SetMode("inbox"))
		eq(#Inbox():Rows(), 1)
		isNil(Inbox():Rows()[1].suggestion)
		local row = V().modes.inbox.frame.table.rows[1]
		falsy(row.buttons[1]:IsShown())
		local inMenu = V().frame.viewsAtSide and Pages.Row("bank/inbox") or V().frame.menu.buttons[3]   -- the menu of pages, or the Bank's own (#755)
		eq(inMenu.iconName, "inbox")
		local badge = inMenu.badge
		falsy(badge and badge:IsShown())
	end)

	it("leaves the closed requests out until they are asked for, and can keep only the player's own", function()
		A().Role:Refresh()
		arrive(BOB, 1, "open"); arrive(BOB, 2, "rejected"); arrive(ME, 1, "fulfilled")
		eq(#Inbox():Rows(), 1)
		eq(#Inbox():Rows({ showClosed = true }), 3)
		eq(#Inbox():Rows({ showClosed = true, own = true }), 1)
	end)

	it("lists what waits for an officer, oldest first, with the suggestion, and Fulfilled closes it", function()
		A().Role:Refresh()
		local now = GetServerTime()
		arrive(BOB, 1, "open", nil, 3 * HOUR)
		arrive(BOB, 2, "approved", { itemID = LINEN, count = 20 }, 6 * HOUR)
		arrive(BOB, 3, "fulfilled", nil, 7 * HOUR)
		log(OFF, 1, { entry("withdraw", "Bob", LINEN, 20, now - HOUR) })
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		local f = V().modes.inbox.frame
		local rows = shown(f.table.rows)
		eq(#rows, 2)
		eq(said(rows[1].cells.status), "Approved"); eq(said(rows[2].cells.status), "Open")
		contains(said(rows[1].cells.detail), "Looks delivered: Bob - Linen Cloth x20, 1 h ago")
		eq(rows[1].buttons[1]:GetLabel(), "Reject"); eq(rows[1].buttons[2]:GetLabel(), "Fulfilled")
		eq(rows[2].buttons[1]:GetLabel(), "Approve")
		local function cell(b) local at = Mock.Look(b.icon).texCoord return { at[1], at[3] } end
		local function icon(name) local l, _, top = A().Assets.IconCoords(name) return { l, top } end
		deepEq(cell(rows[1].buttons[1]), icon("cross")); deepEq(cell(rows[1].buttons[2]), icon("done_all"))
		deepEq(cell(rows[2].buttons[1]), icon("check"))
		rows[1].buttons[2]:Click()
		eq(rows[1].buttons[2]:GetLabel(), "Confirm", "Fulfilled asks first (#488)")
		Mock.Advance(1)
		rows[1].buttons[2]:Click()
		eq(S():Get("bankreq", BOB .. ":2").status, "fulfilled")
		eq(#shown(f.table.rows), 1)
	end)

	it("says when nothing waits", function()
		A().Role:Refresh()
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		contains(V().modes.inbox.frame.table.empty:GetText(), "No open or approved request")
	end)
end)

describe("notices in the network simulator", function()
	it("an online officer is told about a member's request, and the requester about the officer's decision", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, seed = 91 }
		sim:advance(400)   -- past the login window, in which the notification centre groups notices (NTF-05)
		local id = sim:client(3):addon().BankRequests:Create({ kind = "withdraw", itemID = LINEN, count = 20 }).id
		sim:advance(60)
		local function out(i) return table.concat(sim:client(i):output(), "\n") end
		contains(out(1), "New bank request from " .. Sim.nameOf(3))
		contains(out(2), "New bank request from " .. Sim.nameOf(3))
		falsy(out(4):find("New bank request"), "a member is not told")
		falsy(out(3):find("New bank request"), "nor the requester")
		eq(sim:client(1):addon().BankInbox.PendingCount(), 1)
		eq(sim:client(4):addon().BankInbox.PendingCount(), 0)
		sim:client(1):addon().BankRequests:Decide(id, "approved")
		sim:advance(60)
		contains(out(3), "Your bank request")
		contains(out(3), "was approved by " .. Sim.nameOf(1))
		falsy(out(4):find("Your bank request"))
		eq(sim:client(2):addon().BankInbox.PendingCount(), 0, "the other officer's counter went down")
	end)
end)

-- M8.7: the officers' list and the "looks paid" hint (SPEC-08 BANK-26, BANK-27) --------------------------------------------
local GOLD = 10000

local function money(entries) log(OFF, 0, entries) end
local function deposit(name, copper, age) return entry("deposit", name, 0, copper, GetServerTime() - age) end

-- Three waiting requests: Bob's oldest with no tip, then 2 gold, then 9 gold (the newest).
local function three()
	arrive(BOB, 1, "open", nil, 5 * HOUR)
	arrive(BOB, 2, "approved", { tip = 2 * GOLD }, 4 * HOUR)
	arrive(BOB, 3, "open", { tip = 9 * GOLD }, 3 * HOUR)
end

local function ids(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = tonumber(r.id:match(":(%d+)$")) end
	return out
end

describe("the sort orders of the officers' list", function()
	before_boot(function() guild(1) names() end)

	it("oldest first by default, newest first, or the highest tip first", function()
		A().Role:Refresh(); three()
		deepEq(ids(Inbox():Rows()), { 1, 2, 3 })
		deepEq(ids(Inbox():Rows({ sort = "oldest" })), { 1, 2, 3 })
		deepEq(ids(Inbox():Rows({ sort = "newest" })), { 3, 2, 1 })
		deepEq(ids(Inbox():Rows({ sort = "tip" })), { 3, 2, 1 })
		arrive(BOB, 4, "open", { tip = 2 * GOLD }, 9 * HOUR)
		arrive(BOB, 5, "open", nil, 8 * HOUR)
		deepEq(ids(Inbox():Rows({ sort = "tip" })), { 3, 4, 2, 5, 1 }, "equal tips and no tip: the oldest first")
		deepEq(ids(Inbox():Rows({ sort = "oldest" })), { 4, 5, 1, 2, 3 })
	end)

	it("shows date and time, requester, item, quantity and tip, and the headers change the order", function()
		A().Role:Refresh(); three()
		arrive(BOB, 4, "open", { itemID = false, count = false, amount = 50000 }, HOUR)
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		local t = V().modes.inbox.frame.table
		local function cell(i, id) return t.rows[i].cells[id]:GetText() end
		eq(cell(1, "date"), date("%Y-%m-%d %H:%M", GetServerTime() - 5 * HOUR))
		eq(cell(1, "name"), "Bob"); eq(cell(1, "what"), "Linen Cloth"); eq(cell(1, "count"), "20"); eq(cell(1, "gift"), "-")
		eq(cell(2, "gift"), "2g")
		eq(cell(4, "what"), "5g", "a request for gold"); eq(cell(4, "count"), "")
		local head = {}
		for _, b in ipairs(t.heads) do head[b.col.id] = b end
		eq(head.gift.label:GetText(), "TIP"); eq(head.date.label:GetText(), "DATE AND TIME")
		deepEq({ t:GetSort() }, { "date", false }, "oldest first")
		head.gift:Click()
		eq(cell(1, "gift"), "2g"); eq(cell(2, "gift"), "9g", "ascending, those without a tip last"); eq(cell(3, "gift"), "-")
		head.gift:Click()
		eq(cell(1, "gift"), "9g"); eq(cell(2, "gift"), "2g")
		head.date:Click(); head.date:Click()
		eq(cell(1, "what"), "5g", "newest first")
	end)
end)

describe("the proposal: a deposit of gold that looks like the payment of a tip", function()
	before_boot(function() guild(1) names() end)

	local function tipped(n, status, tip, age) return arrive(BOB, n, status, { tip = tip }, age).id end

	it("matches a deposit of at least the tip by a character of the account, after the request", function()
		A().Role:Refresh()
		account(BOB, { BOB, BOBALT }, "T"); account(BOBALT, { BOBALT, BOB }, "T")
		local id = tipped(1, "open", 5 * GOLD, 5 * HOUR)
		money({ deposit("Bobalt", 6 * GOLD, 2 * HOUR) })
		local e = Inbox():Payments()[id]
		notNil(e); eq(e.name, "Bobalt"); eq(e.count, 6 * GOLD)
		eq(Inbox():Rows()[1].paid.count, 6 * GOLD)
	end)

	it("does not match less gold, a withdrawal, an item, an earlier time or another account", function()
		A().Role:Refresh()
		local id = tipped(1, "open", 5 * GOLD, 5 * HOUR)
		local function none(why) isNil(Inbox():Payments()[id], why) end
		money({ deposit("Bob", 5 * GOLD - 1, 2 * HOUR) }); none("less than the tip")
		money({ deposit("Bob", 3 * GOLD, 2 * HOUR), deposit("Bob", 2 * GOLD, HOUR) }); none("small deposits are not added up")
		money({ entry("withdraw", "Bob", 0, 5 * GOLD, GetServerTime() - HOUR) }); none("a withdrawal")
		money({ deposit("Bob", 5 * GOLD, 9 * HOUR) }); none("before the request")
		money({ deposit("Ann", 5 * GOLD, HOUR) }); none("somebody else")
		money({})
		log(OFF, 1, { entry("deposit", "Bob", LINEN, 5 * GOLD, GetServerTime() - HOUR) }); none("an item log")
		money({ deposit("Bob-Realm", 5 * GOLD, HOUR) })
		notNil(Inbox():Payments()[id])
	end)

	it("one deposit pays one tip, the oldest request first; rejected and cancelled ones take none", function()
		A().Role:Refresh()
		local rejected = tipped(1, "rejected", GOLD, 9 * HOUR)
		local cancelled = tipped(2, "cancelled", GOLD, 8 * HOUR)
		local first = tipped(3, "fulfilled", GOLD, 7 * HOUR)
		local second = tipped(4, "open", GOLD, 6 * HOUR)
		money({ deposit("Bob", GOLD, HOUR) })
		local paid = Inbox():Payments()
		isNil(paid[rejected]); isNil(paid[cancelled]); notNil(paid[first]); isNil(paid[second])
		money({ deposit("Bob", GOLD, HOUR), deposit("Bob", 2 * GOLD, 2 * HOUR) })
		paid = Inbox():Payments()
		eq(paid[first].count, 2 * GOLD, "the oldest deposit first"); eq(paid[second].count, GOLD)
	end)

	it("is for officers only, and says nothing about a request without a tip", function()
		A().Role:Refresh()
		local id = tipped(1, "open", GOLD, 5 * HOUR)
		arrive(BOB, 2, "open", nil, 4 * HOUR)
		money({ deposit("Bob", 2 * GOLD, HOUR) })
		notNil(Inbox():Payments()[id]); isNil(Inbox():Payments()[BOB .. ":2"])
		guild(3)
		A().Role:Refresh()
		deepEq(Inbox():Payments(), {})
	end)

	it("the officers' list and the tooltip say Looks paid; the officer still marks the request", function()
		A().Role:Refresh()
		local id = tipped(1, "approved", GOLD, 5 * HOUR)
		money({ deposit("Bob", GOLD, HOUR) })
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		local row = V().modes.inbox.frame.table.rows[1]
		contains(said(row.cells.detail), "Looks paid: Bob deposited 1g, 1 h ago")
		eq(S():Get("bankreq", id).status, "approved", "nothing is marked by itself")
		local lines = A().BankRequestsView.TooltipLines(row.data)
		local found = false
		for _, line in ipairs(lines) do if type(line) == "table" and line.text:find("Looks paid", 1, true) then found = true end end
		truthy(found)
	end)
end)

describe("the Inbox in the Bank's menu", function()
	before_boot(function() guild(1) names() end)

	it("carries the count of the waiting requests as a red badge on its row; the other rows have none", function()
		A().Role:Refresh(); three()
		Mock.Slash("/accord bank")
		Mock.Advance(1)
		-- with the pages at the side the row is in their menu (#755); then the Bank's own menu
		truthy(A().SettingsModel.SetLook("pageMenu", "side"))
		eq(Pages.Row("bank/inbox").badge.label:GetText(), tostring(Inbox().PendingCount()))
		isNil(Pages.Row("bank/requests").badge)
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))
		local menu = V().frame.menu
		deepEq(menu.ids, { "tabs", "requests", "inbox", "log", "donations", "money" })
		local row = menu.buttons[3]
		eq(row.iconName, "inbox")
		truthy(row.badge:IsShown()); eq(row.badge.label:GetText(), tostring(Inbox().PendingCount()))
		eq(row.badge.tone, "err")
		isNil(menu.buttons[2].badge)
	end)
end)

describe("the requesters' ranks (BANK-28)", function()
	before_boot(function() guild(1) names() end)

	local DAY = 24 * HOUR
	local function done(n, daysAgo)
		local t = GetServerTime() - daysAgo * DAY
		return arrive(BOB, n, "fulfilled", { history = { { s = "open", by = BOB, t = t - HOUR }, { s = "fulfilled", by = OFF, t = t } } }, daysAgo * DAY + HOUR)
	end

	it("goes from new to greeder with the withdrawals fulfilled", function()
		local Req = A().BankRequests
		local expected = { [0] = "new", "occasional", "occasional", "regular", "regular", "regular", "frequent", "frequent",
			"frequent", "frequent", "greeder", "greeder" }
		for n = 0, 11 do eq(Req.RankOf(n), expected[n], "with " .. n) end
	end)

	it("counts the withdrawals of an account's characters in the last 90 days; deposits and donations are not taken", function()
		account(BOB, { BOB, BOBALT }, "bobtoken")
		account(BOBALT, { BOBALT, BOB }, "bobtoken")
		done(1, 1); done(2, 10); done(3, 200)
		arrive(BOB, 4, "rejected", nil, DAY)
		arrive(BOBALT, 1, "open", nil, DAY)
		arrive(BOB, 5, "fulfilled", { kind = "donation" }, DAY)
		local Req = A().BankRequests
		local s = Req:Standings()[Req.AccountOf(BOB)]
		eq(Req.AccountOf(BOBALT), Req.AccountOf(BOB))
		eq(s.asked, 4); eq(s.received, 2); eq(s.rejected, 1)
		eq(s.last, GetServerTime() - DAY)
	end)

	it("an officer sees the rank's icon before the name, with the figures under the mouse", function()
		RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
		A().Role:Refresh()
		done(1, 1); done(2, 2); done(3, 3)
		arrive(BOB, 4, "open", nil, HOUR)
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		local row = V().modes.inbox.frame.table.rows[1]
		eq(row.data.standing.rank, "regular")
		truthy(row.rank:IsShown())
		local l, _, top = A().Assets.IconCoords("redeem", true)
		local at, tint = Mock.Look(row.rank).texCoord, Mock.Look(row.rank).vertexColor
		near(at[1], l, 1e-6); near(at[3], top, 1e-6)
		-- the colour of the requester's class (Bob is a mage), as the name's (owner, 2026-12-01)
		eq(row.rank.classFile, "MAGE")
		local r, g, b = row.cells.name:GetTextColor()
		near(tint[1], r, 0.01); near(tint[2], g, 0.01); near(tint[3], b, 0.01)
		local lines = A().BankRequestsView.RankLines(row.data)
		contains(lines[1], "Regular")
		contains(lines[3], "4 asked, 3 fulfilled, 0 rejected")
		contains(table.concat({ lines[4], lines[5] }, " "), "Last fulfilled")
		Mock.RunScript(row.rankHit, "OnEnter")
		eq(A().Widgets.Tooltip.Owner(), row.rankHit)
		RAID_CLASS_COLORS = nil
	end)

	it("a member sees no rank", function()
		guild(3)
		A().Role:Refresh()
		done(1, 1)
		arrive(BOB, 2, "open", nil, HOUR)
		Mock.Slash("/accord bank")
		V():SetMode("inbox")
		local row = V().modes.inbox.frame.table.rows[1]
		isNil(row.data.standing)
		falsy(row.rank:IsShown()); falsy(row.rankHit:IsShown())
		isNil(A().BankRequestsView.RankLines(row.data))
	end)
end)

describe("M37.3: what the officers are told when one player saw the entry", function()
	before_boot(function() guild(1) names() end)

	local function later()
		Mock.SetServerTime(A().BankLog.CONFIRM_FROM + 10 * 86400)
		A().Role:Refresh()
	end

	it("offers the hints all the same, and says which were seen by one player only", function()
		later()
		arrive(BOB, 1, "approved", { kind = "donation", tip = 10000 }, 5 * HOUR)
		local t = GetServerTime() - HOUR
		log(BOB, 1, { entry("deposit", "Bob", LINEN, 20, t) })
		log(BOB, 0, { entry("deposit", "Bob", 0, 20000, t) })
		local row = Inbox():Rows()[1]
		notNil(row.suggestion); notNil(row.paid)
		eq(row.suggestionByOne, true); eq(row.paidByOne, true)
		local function detail() return (A().BankRequestsView.DetailText(A().BankRequestsView.Rows()[1])) end
		local _, said = detail():gsub("seen by one player only", "")
		eq(said, 2, "both hints say it")
		log(OFF, 1, { entry("deposit", "Bob", LINEN, 20, t) })
		log(OFF, 0, { entry("deposit", "Bob", 0, 20000, t) })
		row = Inbox():Rows()[1]
		notNil(row.suggestion); notNil(row.paid)
		isNil(row.suggestionByOne); isNil(row.paidByOne)
		contains(detail(), "Looks delivered")
		falsy(detail():find("seen by one player", 1, true))
	end)

	it("does not say a requester gave nothing when what they gave waits", function()
		later()
		arrive(BOB, 1, "open")
		local nothing = "Gave: nothing in the bank log"
		local function lines()
			local d = A().BankRequestsView.Rows()[1]
			local out = {}
			for _, line in ipairs(A().BankRequestsView.RankLines(d)) do out[#out + 1] = type(line) == "table" and line.text or line end
			return table.concat(out, "\n"), d
		end
		contains((lines()), nothing)
		falsy((lines()):find("Waiting for a second look", 1, true))
		log(BOB, 0, { entry("deposit", "Bob", 0, 20000, GetServerTime() - HOUR) })
		local text, d = lines()
		falsy(text:find(nothing, 1, true))
		isNil(d.standing.donated); eq(d.standing.waiting.waitingGold, 20000)
		contains(text, "Waiting for a second look: 1 deposit(s), 0 items, 2g")
		log(OFF, 0, { entry("deposit", "Bob", 0, 20000, GetServerTime() - HOUR) })
		text, d = lines()
		eq(d.standing.donated.gold, 20000); isNil(d.standing.waiting)
		falsy(text:find("Waiting for a second look", 1, true))
		log(BOB, 0, { entry("deposit", "Bob", 0, 20000, GetServerTime() - HOUR), entry("deposit", "Bob", 0, 30000, GetServerTime() - 2 * HOUR) })
		text = lines()
		contains(text, "Waiting for a second look: 1 deposit(s), 0 items, 3g")
	end)
end)
