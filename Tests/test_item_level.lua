-- Item level and equipment (M19.6; SPEC-23 §6). Its done-when: another client sees the item level without asking; the
-- equipment comes only after the accept (headless multi-client test). Also: the reading 10 s after login and after a
-- change of equipment, the field `il` of the own `accounts` record and its checks, the member card, the roster column,
-- What I share, the line-up of M10 and the requests of M18, the switch `personal`, and the traffic it adds (SPEC-09 §7).
local function A() return AzerothAccord end
local function IL() return AzerothAccord.ItemLevel end

local ME, BOB, ANN = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A01"

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.guid = "Aria", 60, ME
		M.player.itemLevel = nil   -- 0 at login: the links are not ready
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 60, class = "PRIEST", online = false },
		} }
	end
end

-- An `accounts` record of another member, straight into the store.
local function record(guid, name, il)
	local rec = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "T" .. guid:sub(-3),
		chars = { { guid = guid, name = name, level = 60, inGuild = true } }, il = il }
	A().Store:Records("accounts")[guid] = rec
	A().Roster:MarkDirty(); A().Accounts:MarkDirty()
	return rec
end

-- The own record as it would be published (the character registered first, as the login does).
local function built()
	A().Accounts:RegisterSelf()
	return A().Accounts:BuildRecord()
end

local function texts(section)
	local out = {}
	for _, l in ipairs(section and section.lines or {}) do out[#out + 1] = l.text end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the own item level", function()
	before_boot(setup())

	it("is read 10 s after login, not before, and goes into the own record", function()
		Mock.player.itemLevel = 112
		Mock.Advance(5)
		isNil(IL().state.il, "not before READ_DELAY")
		Mock.Advance(6)
		eq(IL().state.il, 112)
		eq(built().il, 112)
		truthy(A().Accounts:Publish())
		eq(A().Store:Get("accounts", ME).il, 112)
		eq(IL():Of(ME), 112)
	end)

	it("a value of 0 at login is no value; a change of equipment is read 2 s later", function()
		Mock.Advance(11)
		isNil(IL().state.il, "0 is not an item level")
		isNil(built().il)
		Mock.SetItemLevel(118.7)
		Mock.Advance(1)
		isNil(IL().state.il)
		Mock.Advance(2)
		eq(IL().state.il, 118, "rounded down")
		Mock.containers.Equip(1, 4321)
		Mock.player.itemLevel = 121
		Mock.Advance(3)
		eq(IL().state.il, 121)
	end)

	it("a publication before the first reading keeps the value already published", function()
		Mock.player.itemLevel = 99
		Mock.Advance(11)
		truthy(A().Accounts:Publish())
		Mock.Relog(60, function() Mock.player.itemLevel = nil end)
		Mock.Advance(2)
		isNil(IL().state.il)
		eq(built().il, 99, "the held value, not nothing")
	end)

	it("reads a record's value only when it is a whole number from 1 to 1000", function()
		local Of = A().Accounts.ItemLevelOf
		eq(Of({ il = 250 }), 250)
		isNil(Of({ il = 0 })); isNil(Of({ il = 1001 })); isNil(Of({ il = 12.5 })); isNil(Of({ il = "250" })); isNil(Of({}))
		record(BOB, "Bob", 5000)
		isNil(IL():Of(BOB))
		record(BOB, "Bob", 131)
		eq(IL():Of(BOB), 131)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("where it shows", function()
	before_boot(setup())

	it("the member card: the level with its source, Ask for equipment for an online member with Accord", function()
		Mock.player.itemLevel = 120
		Mock.Advance(11)
		record(BOB, "Bob", 131)
		record(ANN, "Ann", 140)
		local Card = A().MemberCard
		local bob = Card.Describe(A().Roster:ByGUID(BOB))
		local section
		for _, s in ipairs(bob.sections) do if s.id == "gear" then section = s end end
		notNil(section, "the Equipment section")
		contains(texts(section), "Item level: 131")
		eq(section.lines[1].prov.source, "shared")
		contains(texts(section), "Ask for equipment")
		local ann = A().ItemLevelCard.CardSection(A().Roster:ByGUID(ANN))
		contains(texts(ann), "Item level: 140")
		contains(texts(ann), "can be asked while they are online")
		local mine = A().ItemLevelCard.CardSection(A().Roster:ByGUID(ME))
		contains(texts(mine), "Item level: 120")
		falsy(texts(mine):find("Ask for", 1, true), "nothing to ask oneself")
	end)

	it("the roster has an item level column, added once to a saved choice", function()
		Mock.player.itemLevel = 120
		Mock.Advance(11)
		record(BOB, "Bob", 131)
		local M = A().RosterModel
		eq(M.Cell("ilvl", A().Roster:ByGUID(BOB)), "131")
		eq(M.Cell("ilvl", A().Roster:ByGUID(ME)), "120")
		eq(M.SortValue("ilvl", A().Roster:ByGUID(BOB)), 131)
		local m = M.new()
		truthy(m:HasColumn("ilvl"), "a default column")
		A().Config:Set("char.ui.columns", { "name", "level", "zone" })
		m:Load()
		truthy(m:HasColumn("ilvl"), "joined the saved choice")
		m:ToggleColumn("ilvl")
		m:Save()
		m:Load()
		falsy(m:HasColumn("ilvl"), "only once: taken out, it stays out")
	end)

	it("What I share lists the item level and says the equipment goes only on request", function()
		Mock.player.itemLevel = 120
		Mock.Advance(11)
		truthy(A().Accounts:Publish())
		local rows = A().ShareModel.Describe()
		local text = ""
		for _, r in ipairs(rows) do if r.id == "accounts" then text = table.concat(r.lines, "\n") end end
		contains(text, "Average item level: 120")
		contains(text, "Full equipment: only to a guildmate who asks")
	end)

	it("the line-up of M10 and the requests of M18 read it", function()
		record(BOB, "Bob", 131)
		record(ANN, "Ann", 140)
		local avg, n = IL():Average({ BOB, ANN, "Player-1-00000FFF" })
		eq(avg, 135); eq(n, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the equipment on request, on one client", function()
	before_boot(setup())

	local function whisper(k, extra)
		local msg = { t = "GEAR", k = k }
		for key, v in pairs(extra or {}) do msg[key] = v end
		A().Bus:Emit("NET_MESSAGE", msg, "Bob", "WHISPER")
	end

	it("a request makes a notice whose Share sends the worn items; closing it declines", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		Mock.containers.worn = { [1] = 1001, [5] = 1005, [16] = 1016 }
		Mock.containers.enchants = { [5] = 1891 }
		whisper("ask")
		notNil(IL():Pending(BOB))
		local entry
		for _, e in ipairs(A().Notify:Entries()) do if e.module == "gear" then entry = e end end
		notNil(entry, "a notice")
		contains(A().Notify.Text(entry), "Bob asks to see your equipment")
		local sent = #Mock.chat.sent
		truthy(A().Notify:RunAction(entry))
		isNil(IL():Pending(BOB))
		Mock.Advance(1)
		truthy(#Mock.chat.sent > sent, "the answer went out")
		eq(IL().state.stats.shared, 1)
		-- a second request within 10 minutes is not heard
		whisper("ask")
		isNil(IL():Pending(BOB))
		eq(IL().state.stats.ignored, 1)
	end)

	it("an answer nobody asked for, or from outside the guild, is dropped", function()
		Mock.Advance(11)
		whisper("data", { g = { { s = 1, i = 1001 } } })
		isNil(IL():Status(BOB))
		A().Bus:Emit("NET_MESSAGE", { t = "GEAR", k = "ask" }, "Stranger", "WHISPER")
		eq(IL().state.stats.ignored, 2)
	end)

	it("the items of an answer are checked", function()
		local V = IL().ValidItems
		isNil(V("x"))
		local out = V({ { s = 5, i = 10, e = 7 }, { s = 1, i = 20, e = 0 }, { s = 5, i = 30 }, { s = 25, i = 1 }, { s = 2, i = -1 },
			"junk", { s = 3, i = 3.5 } })
		eq(#out, 2)
		eq(out[1].s, 1); isNil(out[1].e)
		eq(out[2].s, 5); eq(out[2].e, 7)
	end)

	it("cannot ask oneself, an offline member, one without Accord, or the same one twice in 10 minutes", function()
		record(BOB, "Bob", 131)
		record(ANN, "Ann", 140)
		local ok, why = IL():CanAsk(ME)
		falsy(ok); eq(why, "self")
		ok, why = IL():CanAsk(ANN)
		falsy(ok); eq(why, "offline")
		ok, why = IL():CanAsk("Player-1-0000FFFF")
		falsy(ok); eq(why, "member")
		truthy(IL():Ask(BOB))
		eq(IL():Status(BOB).status, "asked")
		ok, why = IL():CanAsk(BOB)
		falsy(ok); eq(why, "wait")
		Mock.Advance(IL().ANSWER_WAIT + 1)
		eq(IL():Status(BOB).status, "timeout")
		Mock.Advance(IL().ASK_EVERY)
		truthy(IL():CanAsk(BOB))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off", function()
	before_boot(setup({ personal = false }))

	it("nothing is read, written, shown, sent or answered", function()
		Mock.player.itemLevel = 120
		Mock.Advance(11)
		isNil(IL().state.il)
		isNil(built().il)
		record(BOB, "Bob", 131)
		isNil(IL():Of(BOB))
		isNil(A().ItemLevelCard.CardSection(A().Roster:ByGUID(BOB)))
		local M = A().RosterModel
		falsy(M.new():HasColumn("ilvl"))
		for _, c in ipairs(M.new():VisibleColumns()) do ne(c.id, "ilvl") end
		A().Bus:Emit("NET_MESSAGE", { t = "GEAR", k = "ask" }, "Bob", "WHISPER")
		isNil(IL():Pending(BOB))
		eq(IL().state.stats.asksHeard, 0)
		local ok, why = IL():Ask(BOB)
		falsy(ok); eq(why, "off")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The done-when, on simulated clients.
local function gearSetup(M, i)
	M.features = { personal = true }
	M.player.itemLevel = 100 + i
	M.containers.worn = { [1] = 2000 + i, [5] = 3000 + i, [16] = 4000 + i }
	M.containers.enchants = { [5] = 900 + i }
end

-- The GEAR messages each client put on the wire.
local function countGear(sim)
	local n = { 0 }
	for i = 1, sim:count() do
		local tr = sim:client(i):addon().Transport
		local original = tr.wire
		tr.wire = function(prio, text, dist, target, done)
			if text:find("|GEAR|", 1, true) then n[1] = n[1] + 1 end
			return original(prio, text, dist, target, done)
		end
	end
	return n
end

local function gearEntry(client)
	for _, e in ipairs(client:addon().Notify:Entries()) do if e.module == "gear" then return e end end
	return nil
end

describe("the done-when of M19.6 (multi-client)", function()
	it("another client sees the item level without asking; the equipment comes only after the accept", function()
		local sim = Sim.new{ clients = 3, seed = 196, latency = 0.1, accounts = true, setup = gearSetup }
		local gear = countGear(sim)
		local one, two, three = sim:client(1), sim:client(2), sim:client(3)
		local ok = sim:advanceUntil(function() return three:addon().ItemLevel:Of(one:guid()) == 101 end, 300)
		truthy(ok, "the third client has client 1's item level")
		eq(three:addon().RosterModel.Cell("ilvl", three:addon().Roster:ByGUID(one:guid())), "101")
		eq(gear[1], 0, "no GEAR message: nobody asked")
		-- nothing of the equipment travelled
		isNil(three:addon().ItemLevel:Status(one:guid()))

		-- client 3 asks; until client 1 accepts, nothing comes
		truthy(three:addon().ItemLevel:Ask(one:guid()))
		sim:advance(5)
		notNil(one:addon().ItemLevel:Pending(three:guid()), "client 1 has the request")
		eq(three:addon().ItemLevel:Status(one:guid()).status, "asked")
		isNil(three:addon().ItemLevel:Status(one:guid()).items)
		local entry = gearEntry(one)
		notNil(entry, "client 1 got a notice")
		truthy(one:addon().Notify:RunAction(entry), "Share")
		sim:advanceUntil(function() return three:addon().ItemLevel:Status(one:guid()).status == "data" end, 30)
		local a = three:addon().ItemLevel:Status(one:guid())
		eq(a.status, "data")
		eq(#a.items, 3)
		eq(a.items[1].s, 1); eq(a.items[1].i, 2001)
		eq(a.items[2].s, 5); eq(a.items[2].i, 3001); eq(a.items[2].e, 901)
		eq(a.il, 101)
		-- the card shows them; closed, they are gone
		local card = three:addon().ItemLevelCard.CardSection(three:addon().Roster:ByGUID(one:guid()))
		contains(texts(card), "Head:")
		contains(texts(card), "(enchanted)")
		three:addon().Bus:Emit("MEMBER_CARD_CLOSED", one:guid())
		isNil(three:addon().ItemLevel:Status(one:guid()).items)

		-- client 2 asks; client 1 closes the notice without Share: declined, nothing of the equipment
		truthy(two:addon().ItemLevel:Ask(one:guid()))
		sim:advance(5)
		local second
		for _, e in ipairs(one:addon().Notify:Entries()) do
			if e.module == "gear" and e.key:find(two:guid(), 1, true) then second = e end
		end
		notNil(second)
		truthy(one:addon().Notify:Dismiss(second))
		sim:advanceUntil(function() return two:addon().ItemLevel:Status(one:guid()).status == "no" end, 30)
		eq(two:addon().ItemLevel:Status(one:guid()).status, "no")
		isNil(two:addon().ItemLevel:Status(one:guid()).items)

		-- client 1 asks client 2, who never answers: declined after PENDING, nothing arrives
		truthy(one:addon().ItemLevel:Ask(two:guid()))
		sim:advance(one:addon().ItemLevel.PENDING + 10)
		eq(one:addon().ItemLevel:Status(two:guid()).status, "no")
		isNil(one:addon().ItemLevel:Status(two:guid()).items)
	end)

	it("a change of equipment reaches the others once, at most once per 10 minutes", function()
		local sim = Sim.new{ clients = 3, seed = 197, latency = 0.1, accounts = true, setup = gearSetup }
		local one, three = sim:client(1), sim:client(3)
		truthy(sim:advanceUntil(function() return three:addon().ItemLevel:Of(one:guid()) == 101 end, 300))
		sim:advance(60)
		one.Mock.SetItemLevel(150)
		sim:advance(120)
		eq(three:addon().ItemLevel:Of(one:guid()), 101, "not yet: the last publication was under 10 minutes ago")
		local ok, took = sim:advanceUntil(function() return three:addon().ItemLevel:Of(one:guid()) == 150 end, 15 * 60)
		truthy(ok, "it arrives")
		truthy(took <= 10 * 60, "within 10 minutes: " .. took)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the traffic it adds (SPEC-09 §7)", function()
	it("stays far under the cap: one gear change per client every 20 minutes", function()
		local N, MINUTES = 10, 60
		local function run(on)
			local sim = Sim.new{ clients = N, seed = 198, latency = { 0.05, 0.3 }, accounts = true,
				setup = function(M, i)
					gearSetup(M, i)
					M.features = { personal = on }
				end }
			sim:advance(300)
			sim:resetStats()
			for minute = 1, MINUTES do
				for i = 1, N do
					-- each client changes its equipment every 20 minutes, at its own minute
					if (minute + i) % 20 == 0 then sim:client(i).Mock.SetItemLevel(100 + i + minute) end
				end
				sim:advance(60)
			end
			return sim:stats()
		end
		local off, on = run(false), run(true)
		local added = on.avg.bytesPerMinute - off.avg.bytesPerMinute
		T.log(("item level, %d clients, %d min, a gear change every 20 min each: %.1f B/min per client without, %.1f with, %.1f added"):format(
			N, MINUTES, off.avg.bytesPerMinute, on.avg.bytesPerMinute, added))
		truthy(added <= 60, "added " .. added .. " B/min per client")
		truthy(on.avg.bytesPerMinute <= 450, "under the SPEC-09 cap of 450 B/min: " .. on.avg.bytesPerMinute)
	end)
end)
