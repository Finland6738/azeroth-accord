-- Bingo and bounties (M15.4; SPEC-19 §5, BNG-01..BNG-05; SPEC-10 Q69): the same card on every client with no record;
-- the card ticks itself from the game's events (the exit criterion); an officer's card; a result only for a bingo or a
-- full card and only while shared; bounties, claims and awards; nothing ever stakes or moves gold or items (the
-- criterion of M15.4); retention; the traffic; the page, the notices, What I share, the demo; the switches.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function G() return AzerothAccord.Bingo end
local function V() return AzerothAccord.BingoView end
local function Deck() return AzerothAccord.BingoGoals end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local DAY, HOUR = 86400, 3600

-- one goal of every kind of event a card holds, and two more
local ALL = { "quest10", "dung1", "raid1", "gdung1", "bg1", "level1", "rep10", "craft5", "bank1" }
local MORE = { "like1", "group1", "quest25", "dung5", "raid3", "gdung3", "bg3", "level3", "rep30" }

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function must(v, note) truthy(v, note) return v end
local function week() return G().Week(now()) end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end
local function dayOf(t) return A().Timeline.DayOf(t) end

local function record(id, author, fields)
	local r = { id = id, author = author, rev = 1, time = now() }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end
local function result(guid, fields)
	local r = record(("P:%s:%s"):format(week(), guid), guid, { m = 7, l = 1, at = now() })
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end
local function bounty(n, fields)
	local r = record("Y:" .. n, OFF, { title = "Kill Azuregos", ["text"] = "", ["until"] = dayOf(n + 7 * DAY), max = 1,
		created = n, state = "open", time = math.max(n, now()) })
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end
local function claim(n, guid, fields)
	local r = record(("C:%d:%s"):format(n, guid), guid, { at = now(), state = "open" })
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end
local function award(n, guid, fields)
	local r = record(("A:%d:%s"):format(n, guid), OFF, { at = now() })
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(rec, sender)
	return S():Accept("bingo", rec, { sender = NAME[sender or rec.author], dist = "GUILD" })
end
local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end
local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

local function has(list, value)
	for _, v in ipairs(list) do if v == value then return true end end
	return false
end

-- Every function of the game that stakes, trades, mails, auctions or moves gold or items fails the test when called.
local forbidden = {}
local function forbidMoves()
	forbidden = {}
	local function stub(name) return function() forbidden[#forbidden + 1] = name error(name .. " was called", 0) end end
	for _, name in ipairs({ "InitiateTrade", "AcceptTrade", "SetTradeMoney", "ClickTradeButton", "AddTradeMoney",
		"PickupTradeMoney", "SendMail", "SetSendMailMoney", "SetSendMailCOD", "ClickSendMailItemButton", "TakeInboxItem",
		"TakeInboxMoney", "ReturnInboxItem", "PlaceAuctionBid", "PostAuction", "StartAuction", "CancelAuction",
		"PickupPlayerMoney", "DropCursorMoney", "DepositGuildBankMoney", "WithdrawGuildBankMoney",
		"PickupGuildBankMoney", "PickupGuildBankItem", "AutoStoreGuildBankItem", "SplitGuildBankItem",
		"PickupContainerItem", "UseContainerItem", "PickupItem", "BuyMerchantItem", "RepairAllItems" }) do
		_G[name] = stub(name)
	end
	-- the namespaces that only move things are replaced whole; of those that also read, the functions that move
	for _, space in ipairs({ "C_Mail", "C_CraftingOrders", "C_TradeInfo" }) do
		_G[space] = setmetatable({}, { __index = function(_, k) return stub(space .. "." .. k) end })
	end
	for space, list in pairs({
		C_Container = { "PickupContainerItem", "UseContainerItem", "SplitContainerItem" },
		C_AuctionHouse = { "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase",
			"ConfirmCommoditiesPurchase", "CancelAuction" },
		C_Bank = { "AutoDepositItemsIntoBank", "DepositMoney", "WithdrawMoney" },
	}) do
		_G[space] = _G[space] or {}
		for _, name in ipairs(list) do _G[space][name] = stub(space .. "." .. name) end
	end
end

-- Fires the game's events (and Accord's own) that tick the squares, `times` times.
local function play(M, kind, times)
	for i = 1, times or 1 do
		if kind == "quest" then
			M.Fire("QUEST_TURNED_IN", 100 + i, 0, 0)
		elseif kind == "dboss" or kind == "gboss" or kind == "rboss" then
			M.world.inInstance, M.world.instanceType = true, kind == "rboss" and "raid" or "party"
			M.group.Set{ raid = kind == "rboss", members = {
				{ name = "Bob", guid = BOB, inGuild = true }, { name = "Eve", guid = EVE, inGuild = true } } }
			M.Advance(G().SAME_KILL + 1)
			M.Fire("ENCOUNTER_END", 600, "Boss", 1, 5, 1, {})
		elseif kind == "bg" then
			M.world.inInstance, M.world.instanceType = false, nil
			M.Fire("PLAYER_ENTERING_WORLD", false, false)
			M.world.inInstance, M.world.instanceType = true, "pvp"
			M.Fire("PVP_MATCH_COMPLETE", 0, 600)
			M.Fire("PVP_MATCH_COMPLETE", 0, 600)
		elseif kind == "level" then
			M.Fire("PLAYER_LEVEL_UP", 40 + i)
		elseif kind == "rep" then
			M.Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Argent Dawn increased by 25.")
		elseif kind == "craft" then
			M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2330)
		elseif kind == "bank" then
			truthy(A().BankLog:Capture(1, { { kind = "deposit", name = A().Compat.Player.FullName(), itemID = 2589,
				count = i, t = now() } }))
			M.Advance(2)
		elseif kind == "like" then
			A().Bus:Emit("LIKE_RESULT", i == 1 and BOB or EVE, "ok")
		end
	end
	M.world.inInstance, M.world.instanceType = false, nil
end

local function prepare()
	Mock.player.level = 40
	FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
	A().Recipes.ProfessionsOf = function(_, guid) return guid == ME and { { skillLine = 171 } } or {} end
	A().Recipes.Shared = function() return { ids = { 2330 } } end
end

-- The card an officer chose, in place without playing the officer.
local function choose(ids)
	local start = G().WeekStart(week())
	taken(record("K:" .. week(), OFF, { g = ids, time = math.min(now(), start + HOUR) }))
end

local function cell(id)
	for _, c in ipairs(G():Cells()) do
		if c.base == id then return c end
	end
end

---------------------------------------------------------------------------------------------------------------------
describe("the card (SPEC-19 §5.1)", function()
	before_boot(setup())

	it("names the ISO week and goes back to its Monday", function()
		eq(G().Week(1767225600), "2026W01")                        -- Thursday 2026-01-01
		eq(G().Week(G().WeekStart("2026W01") - 1), "2025W52")
		eq(G().WeekStart("2026W01"), 1767225600 - 3 * DAY)
		eq(G().Week(1798761599), "2026W53")                        -- Thursday 2026-12-31
		eq(G().Week(1798761600 + 3 * DAY), "2027W01")
		isNil(G().WeekStart("2025W53"))
		isNil(G().WeekStart("2026W00"))
		isNil(G().WeekStart("x"))
	end)

	it("is the same from the guild and the week, nine goals of nine kinds, with no record", function()
		local first = G().Computed("Accord-Test", "2026W48")
		eq(table.concat(G().Computed("Accord-Test", "2026W48"), ","), table.concat(first, ","))
		local different = 0
		for w = 10, 40 do
			local card = G().Computed("Accord-Test", "2026W" .. w)
			local kinds = {}
			eq(#card, 9)
			for _, id in ipairs(card) do
				local goal = Deck().ByID(id)
				falsy(goal.sub)
				falsy(kinds[goal.kind], id)
				kinds[goal.kind] = true
			end
			if table.concat(card, ",") ~= table.concat(first, ",") then different = different + 1 end
		end
		truthy(different >= 30)
		truthy(#Deck().Pickable() >= 16)
		eq(#G():Card(), 9)
		eq(S():Count("bingo"), 0)
		for _, goal in ipairs(Deck().LIST) do
			truthy(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")["BINGO_G_" .. goal.id:upper()] ~= "BINGO_G_" .. goal.id:upper(), goal.id)
			if goal.alt then truthy(Deck().ByID(goal.alt).sub, goal.alt) end
		end
	end)

	it("ticks itself from the game's events (the exit criterion)", function()
		prepare()
		choose(ALL)
		for _, c in ipairs(G():Cells()) do eq(c.have, 0, c.id) end
		play(Mock, "quest", 7)
		eq(cell("quest10").have, 7)
		falsy(cell("quest10").done)
		play(Mock, "quest", 3)
		truthy(cell("quest10").done)
		play(Mock, "dboss")
		truthy(cell("dung1").done)
		truthy(cell("gdung1").done, "two guildmates in the group")
		eq(cell("raid1").id, "dung3", "a raid boss is for the highest level: the substitute below it")
		play(Mock, "rboss")
		truthy(cell("raid1").done, "done at any level stays done")
		play(Mock, "bg")
		eq(cell("bg1").have, 1, "one match once")
		play(Mock, "level")
		truthy(cell("level1").done)
		play(Mock, "rep", 10)
		truthy(cell("rep10").done)
		play(Mock, "craft", 5)
		truthy(cell("craft5").done)
		play(Mock, "bank")
		truthy(cell("bank1").done)
		eq(#Mock.errors, 0)
	end)

	it("counts only what really happened", function()
		prepare()
		choose(ALL)
		Mock.world.inInstance, Mock.world.instanceType = true, "party"
		Mock.Fire("ENCOUNTER_END", 600, "Boss", 1, 5, 0, {})
		eq(cell("dung1").have, 0, "a wipe")
		Mock.Fire("ENCOUNTER_END", 600, "Boss", 1, 5, 1, {})
		Mock.Fire("ENCOUNTER_END", 600, "Boss", 1, 5, 1, {})
		eq(cell("dung1").have, 1, "the same kill once")
		eq(cell("gdung1").have, 0, "alone")
		Mock.Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Argent Dawn decreased by 5.")
		Mock.Fire("CHAT_MSG_COMBAT_FACTION_CHANGE", Mock.SECRET)
		eq(cell("rep10").have, 0)
		Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 9999)
		Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-1", 2330)
		eq(cell("craft5").have, 0)
		Mock.Fire("PVP_MATCH_COMPLETE", 0, 600)
		eq(cell("bg1").have, 0, "not in a battleground")
		A().Bus:Emit("LIKE_RESULT", BOB, "dup")
		eq(G():OnLike("dup"), false)
		A().BankLog:Capture(1, { { kind = "deposit", name = "Bob", itemID = 2589, count = 1, t = now() },
			{ kind = "withdraw", name = A().Compat.Player.FullName(), itemID = 2589, count = 1, t = now() } })
		Mock.Advance(2)
		eq(cell("bank1").have, 0)
		eq(#Mock.errors, 0)
	end)

	it("counts a battleground by its winner where the match event does not come", function()
		prepare()
		taken(record("K:" .. week(), OFF, { g = ALL, time = G().WeekStart(week()) + HOUR }))
		Mock.world.inInstance, Mock.world.instanceType = true, "pvp"
		GetBattlefieldWinner = function() return nil end
		Mock.Fire("UPDATE_BATTLEFIELD_STATUS", 1)
		eq(cell("bg1").have, 0)
		GetBattlefieldWinner = function() return 1 end
		Mock.Fire("UPDATE_BATTLEFIELD_STATUS", 1)
		Mock.Fire("UPDATE_BATTLEFIELD_STATUS", 1)
		eq(cell("bg1").have, 1)
	end)

	it("counts likes and guild groups, once per group", function()
		taken(record("K:" .. week(), OFF, { g = MORE, time = G().WeekStart(week()) + HOUR }))
		play(Mock, "like", 1)
		truthy(cell("like1").done)
		A().Groups.Mine = function(_, id) return { state = id == "g1" and "accepted" or "waiting" } end
		A().Bus:Emit("APPLICANTS_CHANGED", "g2")
		A().Bus:Emit("APPLICANTS_CHANGED", "g1")
		A().Bus:Emit("APPLICANTS_CHANGED", "g1")
		eq(cell("group1").have, 1)
	end)

	it("shows a substitute for what the character cannot do, and a done square stays", function()
		taken(record("K:" .. week(), OFF, { g = ALL, time = G().WeekStart(week()) + HOUR }))
		Mock.player.level = 60
		eq(cell("level1").id, "quest15")
		eq(cell("craft5").id, "quest15", "no profession")
		eq(cell("raid1").id, "raid1")
		eq(table.concat(G():Card(), ","), table.concat(ALL, ","), "the card is the same for all")
		Mock.player.level = 59
		play(Mock, "level")
		Mock.player.level = 60
		eq(cell("level1").id, "level1")
		truthy(cell("level1").done)
		Mock.player.level = 5
		eq(cell("bg1").id, "quest15")
	end)

	it("keeps each week apart, and only the last five", function()
		prepare()
		play(Mock, "quest")
		local book = A().Community.Book()
		for i = 1, 8 do
			Mock.Advance(7 * DAY)
			play(Mock, "quest")
		end
		local n = 0
		for _ in pairs(book.bingo) do n = n + 1 end
		eq(n, 5)
		eq(book.bingo[week()][ME].c.quest, 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the card an officer chooses (BNG-03)", function()
	before_boot(setup(1))

	it("is written until Wednesday, of nine different goals of the deck, and used by everybody", function()
		falsy(select(2, G():Card()))
		local wednesday = G().WeekStart(week()) + 2 * DAY
		if now() > wednesday then Mock.Advance(7 * DAY - (now() - G().WeekStart(week())) + HOUR) end
		eq(select(2, G():SetCard({ "quest10" })), "card")
		eq(select(2, G():SetCard({ "quest10", "quest10", "dung1", "raid1", "bg1", "level1", "rep10", "craft5", "bank1" })),
			"card")
		eq(select(2, G():SetCard({ "quest15", "dung1", "raid1", "gdung1", "bg1", "level1", "rep10", "craft5", "bank1" })),
			"card", "a substitute is not chosen")
		truthy(G():SetCard(ALL))
		local card, chosen = G():Card()
		truthy(chosen)
		eq(table.concat(card, ","), table.concat(ALL, ","))
		Mock.Advance(G().WeekStart(week()) + 3 * DAY - now() + 1)
		falsy(G():CanChoose())
		eq(select(2, G():SetCard(MORE)), "late")
		refused(record("K:" .. week(), OFF, { rev = 2, g = MORE }), nil, "owner")
	end)

	it("is refused from a member, and an unknown goal gives the computed card", function()
		local start = G().WeekStart(week())
		refused(record("K:" .. week(), BOB, { g = ALL, time = start + HOUR }), nil, "authority")
		local ids = {}
		for i, id in ipairs(ALL) do ids[i] = id end
		ids[1] = "newer1"
		taken(record("K:" .. week(), OFF, { g = ids, time = start + HOUR }))
		falsy(select(2, G():Card()))
		refused(record("K:" .. week(), OFF, { rev = 2, g = { "quest10" }, time = start + HOUR }), nil, "owner")
		refused(record("K:2026W60", OFF, { g = ALL }), nil, "owner")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("results (SPEC-19 §5.2)", function()
	before_boot(setup())

	local function row()   -- the top row: quests, a dungeon boss, a raid boss
		play(Mock, "quest", 10)
		play(Mock, "dboss")
		play(Mock, "rboss")
	end

	it("is written only for a bingo or a full card, and only while shared", function()
		prepare()
		Mock.player.level = 60
		taken(record("K:" .. week(), OFF, { g = ALL, time = G().WeekStart(week()) + HOUR }))
		falsy(G():Asked())
		play(Mock, "quest", 10)
		eq(S():Count("bingo"), 1, "no result for squares alone")
		row()
		eq(G().Lines(G():Mask()) >= 1, true)
		eq(S():Count("bingo"), 1, "not shared: only on this computer")
		truthy(G():Answer(true))
		truthy(G():Asked())
		local id = ("P:%s:%s"):format(week(), ME)
		Mock.Advance(2)
		local rec = S():Get("bingo", id)
		truthy(rec)
		eq(rec.m, G():Mask())
		isNil(rec.full)
		eq(rec.l, G().Lines(rec.m))
		local rev = rec.rev
		Mock.player.level = 40
		play(Mock, "bg")
		eq(S():Get("bingo", id).rev, rev, "a square alone writes nothing")
		play(Mock, "level")
		play(Mock, "rep", 10)
		play(Mock, "craft", 5)
		play(Mock, "bank")
		Mock.player.level = 60
		play(Mock, "rboss")
		rec = S():Get("bingo", id)
		eq(rec.m, G().FULL)
		eq(rec.l, 8)
		truthy(rec.full)
		eq(#Mock.errors, 0)
	end)

	it("writes nothing after Not now", function()
		prepare()
		Mock.player.level = 60
		taken(record("K:" .. week(), OFF, { g = ALL, time = G().WeekStart(week()) + HOUR }))
		truthy(G():Answer(false))
		truthy(G():Asked())
		row()
		eq(S():Count("bingo"), 1)
	end)

	it("is taken from its own account or an officer's relay, in its week or the one after (BNG-01, BNG-02)", function()
		refused(result(BOB), EVE, "relay")
		taken(result(BOB), OFF)
		refused(result(EVE, { m = 3, l = 0 }), nil, "owner")
		refused(result(EVE, { m = 512 }), nil, "owner")
		refused(result(EVE, { full = now() }), nil, "owner")
		refused(result(EVE, { x = 1 }), nil, "owner")
		local r = result(EVE)
		r.author = BOB
		refused(r, nil, "owner")
		refused(result(EVE, { time = G().WeekStart(week()) - 10 }), nil, "owner")
		refused(result(EVE, { time = G().WeekStart(week()) + 14 * DAY }), nil, "future")
		taken(result(EVE, { l = 5 }))
		local rows = G():Results()
		eq(#rows, 2)
		for _, row_ in ipairs(rows) do eq(row_.lines, 1, "counted from the squares") end
	end)

	it("is hidden by an officer", function()
		taken(result(BOB))
		eq(select(2, G():Hide(("P:%s:%s"):format(week(), BOB))), "authority")
		refused(record(("X:P:%s:%s"):format(week(), BOB), BOB), nil, "authority")
		taken(record(("X:P:%s:%s"):format(week(), BOB), OFF))
		eq(#G():Results(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("bounties (SPEC-19 §5.3)", function()
	before_boot(setup(1))

	it("are posted, claimed and awarded, at most `max` winners", function()
		eq(select(2, G():Post({ title = "" })), "title")
		eq(select(2, G():Post({ title = "x", days = 31 })), "days")
		eq(select(2, G():Post({ title = "x", max = 11 })), "max")
		eq(select(2, G():Post({ title = "x", ["text"] = "1\n2\n3\n4\n5" })), "text")
		local rec = must(G():Post({ title = "Kill Azuregos", ["text"] = "With the guild.", days = 7, max = 1 }))
		local n = rec.created
		eq(rec["until"], dayOf(n + 7 * DAY))
		taken(claim(n, BOB, { note = "Done" }))
		taken(claim(n, EVE))
		eq(#G():Bounty(rec.id).claims, 2)
		eq(select(2, G():Award(rec.id, ME)), "missing", "only who claimed it")
		truthy(G():Award(rec.id, BOB))
		eq(select(2, G():Award(rec.id, EVE)), "winners")
		local row = G():Bounty(rec.id)
		eq(row.winners[1].name, "Bob")
		-- two officers together can name more: all are shown, and an officer is told
		taken(award(n, EVE))
		eq(#G():Bounty(rec.id).winners, 2)
		truthy(G():Bounty(rec.id).tooMany)
	end)

	it("are claimed once and withdrawn for good, three open claims at most", function()
		local t = now()
		for i = 1, 4 do taken(bounty(t - i, { title = "Task " .. i })) end
		local id = "Y:" .. (t - 1)
		truthy(G():Claim(id, "I did"))
		eq(select(2, G():Claim(id)), "state")
		truthy(G():Withdraw(id))
		eq(select(2, G():Claim(id)), "state")
		eq(select(2, G():Withdraw(id)), "state")
		for i = 2, 4 do truthy(G():Claim("Y:" .. (t - i)), i) end
		taken(bounty(t - 9, { title = "Task 9" }))
		eq(select(2, G():Claim("Y:" .. (t - 9))), "claims")
	end)

	it("close and cancel only forward, and close by themselves after the last day", function()
		local a = must(G():Post({ title = "A", days = 1 }))
		Mock.Advance(2)
		local b = must(G():Post({ title = "B" }))
		truthy(G():Close(b.id))
		eq(select(2, G():Cancel(b.id)), "state")
		refused(bounty(b.created, { rev = 3, title = "B", ["until"] = b["until"] }), nil, "locked")
		refused(bounty(a.created, { rev = 2, title = "Another", ["until"] = a["until"] }), nil, "locked")
		Mock.Advance(2 * DAY)
		eq(G():Bounty(a.id).state, "closed")
		eq(select(2, G():Claim(a.id)), "state")
		eq(select(2, G():Close(a.id)), "state")
	end)

	it("are at most five open for the guild, ten changes of an author an hour", function()
		for i = 1, 5 do truthy(G():Post({ title = "T" .. i }), i) Mock.Advance(2) end
		eq(select(2, G():Post({ title = "T6" })), "limit")
		truthy(G():Cancel(G():Bounties()[1].id))
		local t = now() - 5 * HOUR
		local base = now() - 100
		for i = 1, 10 do taken(claim(base + i, BOB, { time = t + i })) end
		refused(claim(base + 11, BOB, { time = t + 11 }), nil, "rate")
	end)

	it("take records from who may write them, with their shape (BNG-03)", function()
		local n = now()
		refused(bounty(n, { author = BOB }), nil, "authority")
		for what, fields in pairs({ title = { title = "" }, bar = { title = "|c" }, late = { ["until"] = dayOf(n) },
			far = { ["until"] = dayOf(n + 31 * DAY) }, winners = { max = 0 }, state = { state = "won" },
			created = { created = n - 1 }, prize = { gold = 100 }, item = { item = 2589 }, stake = { stake = 1 } }) do
			local ok, why = accept(bounty(n, fields))
			eq(ok, false, what)
			eq(why, "owner", what)
		end
		taken(bounty(n, { title = ("t"):rep(60), ["text"] = ("x"):rep(300), max = 10, ["until"] = dayOf(n + 30 * DAY) }))
		refused(claim(n, BOB), EVE, "relay")
		refused(claim(n, BOB, { gold = 5 }), nil, "owner")
		taken(claim(n, BOB, { note = ("n"):rep(80) }))
		refused(award(n, BOB, { author = EVE }), nil, "authority")
		refused(award(n, BOB, { prize = "a mount" }), nil, "owner")
	end)

	it("keep an award aside until its claim arrives, and refuse it after a withdrawal", function()
		local n = now()
		taken(bounty(n))
		refused(award(n, BOB), nil, "wait")
		eq(#G().waiting, 1)
		taken(claim(n, BOB))
		truthy(S():Get("bingo", ("A:%d:%s"):format(n, BOB)), "taken with the claim")
		eq(#G().waiting, 0)
		taken(claim(n, EVE, { state = "withdrawn" }))
		refused(award(n, EVE), nil, "claim")
		local _, rejected = S():Receive("bingo", { award(n, ME) }, "Officer", "GUILD")
		eq(rejected, 0, "an award that waits is not counted against the sender")
	end)

	it("go after their time, all of them from the same moment", function()
		local t = now()
		local open = bounty(t)
		local closed = bounty(t - 1, { rev = 2, state = "closed" })
		eq(G().Expired(open, t + 30 * DAY), false)
		eq(G().Expired(open, t + 38 * DAY), true)
		eq(G().Expired(closed, t + 30 * DAY - 10), false)
		eq(G().Expired(closed, closed.time + 30 * DAY), true)
		eq(G().Expired(claim(t, BOB), t + 61 * DAY - 1), false)
		eq(G().Expired(award(t, BOB), t + 61 * DAY), true)
		local r = result(BOB)
		eq(G().Expired(r, G().WeekStart(week()) + 35 * DAY - 1), false)
		eq(G().Expired(r, G().WeekStart(week()) + 35 * DAY), true)
		eq(G().Expired(record("X:" .. r.id, OFF), G().WeekStart(week()) + 35 * DAY), true)
		taken(open)
		taken(r)
		Mock.Advance(45 * DAY)
		S():Prune()
		eq(S():Count("bingo"), 0)
	end)

	it("fit their sizes with every field at its longest", function()
		local long = "Player-1234-0ABCDEF123456789"
		for kind, rec in pairs({
			Y = bounty(4294967295, { author = long, rev = 2147483647, title = ("t"):rep(60), ["text"] = ("x"):rep(300) }),
			C = claim(4294967295, long, { rev = 2147483647, note = ("n"):rep(80), state = "withdrawn" }),
			A = award(4294967295, long, { author = long, rev = 2147483647 }),
			P = result(long, { m = 511, l = 8, full = 4294967295, rev = 2147483647 }),
			X = record("X:C:4294967295:" .. long, long, { rev = 2147483647 }),
			K = record("K:2026W48", long, { rev = 2147483647, g = { "abcdefg1", "abcdefg2", "abcdefg3", "abcdefg4",
				"abcdefg5", "abcdefg6", "abcdefg7", "abcdefg8", "abcdefg9" } }),
		}) do
			truthy(A().Config.EstimateSize(rec) <= G().SIZES[kind], kind .. " " .. A().Config.EstimateSize(rec))
			truthy(G().SIZES[kind] <= S().SETS.bingo.maxBytes)
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("nothing is staked or moved (the criterion of M15.4, COM-03, ECO-01)", function()
	before_boot(setup(1))

	it("a whole week of card and bounties calls no trade, mail, auction, bank or bag function", function()
		forbidMoves()
		prepare()
		Mock.player.level = 60
		truthy(G():Answer(true))
		taken(record("K:" .. week(), OFF, { g = ALL, time = G().WeekStart(week()) + HOUR }))
		for _, kind in ipairs({ "quest", "dboss", "gboss", "rboss", "bg", "level", "rep", "craft", "like" }) do
			play(Mock, kind, kind == "quest" and 25 or 5)
		end
		local rec = must(G():Post({ title = "Bring 20 Runecloth to the bank", ["text"] = "100g? No: recognition only." }))
		truthy(G():Claim(rec.id, "Done"))
		taken(claim(rec.created, BOB))
		truthy(V():Open())
		V():SetTab("bounties")
		V():Select(rec.id)
		truthy(V():OpenClaims(rec.id))
		truthy(V():Award(BOB))
		truthy(V():Press("close", rec.id))
		truthy(V():Press("close", rec.id))
		truthy(V():OpenNew())
		V().dialog.titleBox:SetText("Fish")
		truthy(V():Save())
		V():SetTab("card")
		V():OpenCard()
		Mock.Advance(120)
		eq(#forbidden, 0, table.concat(forbidden, ", "))
		eq(#Mock.errors, 0)
		-- and no record of the set has a place for a stake or a prize
		for id, r in pairs(S():Records("bingo")) do
			for _, field in ipairs({ "gold", "money", "copper", "item", "items", "prize", "stake", "reward" }) do
				isNil(r[field], id .. " " .. field)
			end
		end
	end)

	it("never names a function that would", function()
		for _, name in ipairs({ "Bingo", "BingoGoals" }) do
			truthy(A()[name] ~= nil, name)
		end
		for _, path in ipairs({ "AzerothAccord/Data/Bingo.lua", "AzerothAccord/Data/BingoGoals.lua",
			"AzerothAccord/UI/Bingo.lua" }) do
			local source = Mock.ReadSource(path)
			notNil(source, path)
			for _, word in ipairs({ "SendMail", "InitiateTrade", "AcceptTrade", "TradeMoney", "PlaceAuctionBid",
				"PostAuction", "GuildBankMoney", "PickupPlayerMoney", "C_AuctionHouse", "C_Mail" }) do
				falsy(source:find(word, 1, true), path .. ": " .. word)
			end
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page, the notices and the rest", function()
	before_boot(setup(1))

	it("asks about sharing, has one filled button per tab and answers /accord bingo", function()
		Mock.Slash("/accord bingo")
		truthy(V().frame:IsVisible())
		truthy(V().frame.card.share:IsShown())
		falsy(V().frame.card.switch:IsShown())
		V():Answer(false)
		falsy(V().frame.card.share:IsShown())
		truthy(V().frame.card.switch:IsShown())
		eq(#V().cells, 9)
		local rec = must(G():Post({ title = "Fish" }))
		V():SetTab("bounties")
		eq(#V().rows, 1)
		V():Select(rec.id)
		truthy(V().frame.bar.claim:IsShown())
		eq(V().frame.bar.claim.kind, "filled")
		eq(V().frame.new.kind, "tonal")
		truthy(V():Claim())
		truthy(V().frame.bar.withdraw:IsShown())
		truthy(V():Withdraw())
		eq(V():Press("cancel", rec.id), "armed")
		truthy(V():Press("cancel", rec.id))
		eq(G():Bounty(rec.id).state, "cancelled")
		eq(#Mock.errors, 0)
	end)

	it("lets an officer choose the card from the window", function()
		local wednesday = G().WeekStart(week()) + 2 * DAY
		if now() > wednesday then Mock.Advance(7 * DAY - (now() - G().WeekStart(week())) + HOUR) end
		V():Open()
		truthy(V().frame.choose:IsShown())
		truthy(V():OpenCard())
		V().picked = {}
		eq(select(2, V():SaveCard()), "card")
		for _, id in ipairs(ALL) do V():Toggle(id) end
		truthy(V():SaveCard())
		truthy(select(2, G():Card()))
	end)

	it("tells about a guildmate's bingo, a new bounty and winning, once each", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		local n = now()
		taken(result(BOB))
		taken(bounty(n))
		taken(claim(n, ME), OFF)
		taken(award(n, ME))
		Mock.Advance(A().Notify.NOTICE_WAIT + 3)
		contains(printed(), "Bob made a bingo")
		contains(printed(), "New bounty: Kill Azuregos")
		contains(printed(), "You are named a winner: Kill Azuregos")
		eq(G():Notices(), 0)
		taken(result(BOB, { rev = 2, m = 63, l = 2 }))
		eq(G():Notices(), 0, "once for a person and a week")
	end)

	it("says what it shares and counts in the debug lines without names or texts", function()
		taken(bounty(now(), { title = "Zzsecrettask" }))
		local found = {}
		for _, s in ipairs(A().ShareModel.Describe()) do found[s.id] = true end
		truthy(found.bingo)
		truthy(found.bounties)
		local report = A().Diagnostics.Report()
		contains(report, "Bingo: on; cards 0, results 0, bounties 1")
		falsy(report:find("Zzsecrettask", 1, true))
	end)

	it("has a card with a bingo, three bounties and a winner in the demo", function()
		truthy(A().Demo:Enter())
		truthy(G().Lines(G():Mask()) >= 1)
		eq(#G():Bounties(), 3)
		local winners = 0
		for _, row in ipairs(G():Bounties()) do winners = winners + #row.winners end
		eq(winners, 1)
		eq(#G():Results(), 1)
		eq(select(2, G():Post({ title = "x" })), "demo")
		V():Open()
		V():SetTab("bounties")
		eq(#Mock.errors, 0)
		A().Demo:Exit()
		eq(S():Count("bingo"), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("switched off", function()
	before_boot(setup(1, { community = true }))

	it("by the guild, it counts, writes, takes and shows nothing", function()
		local function off()
			falsy(G().Enabled())
			falsy(S().IsActive("bingo"))
			refused(result(BOB), nil, "set")
			play(Mock, "quest", 3)
			eq(G():OnLike("ok"), false)
			falsy(A().Shell.Visible(A().Shell.views.bingo))
			eq(#G():Bounties(), 0)
			eq(select(2, G():Post({ title = "x" })), "off")
			eq(A().Sync:EncodeSummary(nil, "bg"), "")
		end
		-- the member has no switch of the feature, and one saved off by an earlier version is ignored (ADR 0031)
		eq(A().Community:SetMe("bingo", false), false)
		A().Community.Book().me.bingo = false
		truthy(G().Enabled())
		eq(cell("quest10") and cell("quest10").have or 0, 0)
		truthy(A().Community:SetGuild("bingo", false))
		off()
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("there is nothing of it", function()
		falsy(G().Enabled())
		falsy(S().IsActive("bingo"))
		Mock.Fire("QUEST_TURNED_IN", 1, 0, 0)
		eq(S():Count("bingo"), 0)
		falsy(A().Shell.Visible(A().Shell.views.bingo))
		Mock.Slash("/accord bingo")
		falsy(A().Diagnostics.Report():find("Bingo:", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator (SPEC-19 §10.3): 50 clients, 20 results and 5 bounties with 30 claims.
describe("bingo between clients", function()
	it("gives every client the same card, results and bounties, within the traffic limit", function()
		local N = 50
		local sim = Sim.new{ clients = N, officers = { 1, 2 }, offline = { 49 }, latency = { 0.05, 0.5 }, seed = 157,
			accounts = true, setup = function(M, i) M.features = { community = i ~= 50 } end }
		sim:setStep(0.5)
		sim:advance(120)
		local first = sim:client(1):addon()
		local card = table.concat(first.Bingo:Card(), ",")
		for i = 2, 48 do
			eq(table.concat(sim:client(i):addon().Bingo:Card(), ","), card, "client " .. i)
		end
		eq(first.Store:Count("bingo"), 0)
		sim:resetStats()
		local bounties = {}
		for k = 1, 5 do
			local officer = sim:client(1 + k % 2):addon()
			bounties[k] = must(officer.Bingo:Post({ title = "Task " .. k, max = 2 }))
			sim:advance(90)
		end
		for i = 3, 22 do
			local ad = sim:client(i):addon()
			local w, t = ad.Bingo.Week(ad.Compat.ServerTime()), ad.Compat.ServerTime()
			truthy(ad.Store:Put("bingo", ("P:%s:%s"):format(w, ad.Compat.Player.GUID()), { m = 7, l = 1, at = t }))
			sim:advance(45)
		end
		for k = 1, 30 do
			local ad = sim:client(10 + k):addon()
			truthy(ad.Bingo:Claim(bounties[1 + k % 5].id, "Done"), "claim " .. k)
			sim:advance(30)
		end
		local boss = sim:client(1):addon()
		local row = boss.Bingo:Bounty(bounties[1].id)
		truthy(boss.Bingo:Award(row.id, row.claims[1].guid))
		sim:advance(1300)
		local want = 5 + 20 + 30 + 1
		for i = 1, 48 do eq(sim:client(i):addon().Store:Count("bingo"), want, "client " .. i) end
		local stats = sim:stats()
		sim:client(49):login()
		truthy(sim:advanceUntil(function() return sim:client(49):addon().Store:Count("bingo") == want end, 40 * 60),
			"the one that was away")
		eq(sim:client(50):addon().Store:Count("bingo"), 0)
		eq(first.Sync:EncodeSummary(), sim:client(50):addon().Sync:EncodeSummary(), "the summary of a client without it")
		for i = 1, N do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
		T.log("bingo: traffic " .. tostring(stats.avg.bytesPerMinute) .. " B/min mean, "
			.. tostring(stats.max.bytesPerMinute) .. " max")
	end)

	it("keeps the BHELLO of a large guild under the limit", function()
		local sim = Sim.new{ clients = 2, officers = { 1 }, latency = { 0.1, 0.1 }, seed = 158,
			setup = function(M) M.features = { community = true } end }
		sim:advance(5)
		local ad = sim:client(1):addon()
		local Sy, groups = ad.Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, k in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= k[3] then add(k[2](guid), k[1]) end
			end
			if i <= 40 then
				for _, k in ipairs(Sy.OWN) do add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.15.0", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		local wire = ad.Codec:Encode("BHELLO", msg)
		T.log(("bingo: a BHELLO with every summary and rs is %d B"):format(#wire))
		truthy(msg.bgb ~= nil)
		truthy(#wire <= 735, "BHELLO " .. #wire)   -- 735 B since the summary of the cooldowns (#522, SPEC-10 Q327); 720 B before (Q117)
	end)
end)
