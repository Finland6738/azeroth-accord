-- The records of the guild events (M32.2; SPEC-30 §3, §4, §6.1 to §6.3, §8, EVT-06, EVT-14, EVT-17 to EVT-20, EVT-24, EVT-25, EVT-28, EVT-40,
-- EVT-41, EVT-52): the shape and the limits of each kind, who may write it, when it ends, and the ranks. First one client whose modules are on
-- the new engine (Tests/lib/engine_store.lua): what comes is signed by a computer of its author, whatever it says. Whole clients, one of which cheats:
-- Tests/test_events_cheat.lua.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(rank, features)
	return function(M)
		M.useEngine, M.features = true, features or { season = true, raid = true, schedule = true }
		M.guild.Set{ name = "Accord", myRank = rank or 3, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local function records() local n = 0 for _, rec in pairs(S():Records(SET)) do if not rec.del then n = n + 1 end end return n end
local function realm() return A().Calendar.RealmNow() end
-- The start of an evening so many days from now: 20:30 of the realm.
local function evening(days) return (math.floor(realm() / DAY) + days) * DAY + 20 * HOUR + 1800 end
local function keyOf(kind, creator, days, n) return ("%s%d:%s:%s"):format(kind, math.floor(evening(days) / DAY), creator, n or 1) end
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function form(more) return with({ n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, r = { t = 4, h = 10 }, d = "Bring flasks.\nRead the handbook.", s = evening(2) }, more) end
local function event(kind, creator, more, author) return with(form({ id = "E:" .. keyOf(kind, creator, 2), author = author or creator }), more) end
local function sign(char, key, more, author) return with({ id = "S:" .. char .. ":" .. key, author = author or char, a = "c", s = 1, r = "t", p = GetServerTime() - 60, t = evening(2) }, more) end
local function lineup(key, author, more) return with({ id = "L:" .. key, author = author, p = "1t1-00000B0B 1h+1-00000E0E 0m1-000000FF" }, more) end

local function accept(rec, sender)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(SET, rec, { sender = sender or NAME[rec.author], dist = "GUILD" })
end

describe("the switch", function()
	before_boot(setup(1, { season = true, raid = true, schedule = false }))
	it("off: nothing is written or taken, and the choice of the ranks is not refused for a month", function()
		falsy(GE().Enabled()) falsy(S().IsActive(SET))
		eq(select(2, GE():Create("o", form())), "off") eq(select(2, GE():Sign(ME, keyOf("o", OFF, 2), { a = "c", s = 1, r = "t" })), "off")
		eq((accept(event("o", OFF))), false) eq(#GE():Events(), 0) eq(#GE():DebugLines(), 0)
		local ok, why = A().Integrations.ValidRecord({ id = "events", ranks = {} })
		eq(ok, false) eq(why, "wait")
	end)
	it("is off as shipped, and needs `season`", function()
		local f = A().Features
		eq(f.schedule, false)
		f.schedule = true
		truthy(f.On("schedule"))
		f.season, f.raid = false, false
		falsy(f.On("schedule"))
	end)
end)

describe("the names (SPEC-30 §6.1)", function()
	before_boot(setup(3))
	it("say what the record is, and every other name is refused", function()
		local k = "o20900:" .. OFF .. ":12"
		deepEq(GE().Key("E:" .. k), { rec = "E", kind = "o", day = 20900, creator = OFF, n = 12, key = k })
		eq(GE().Key("S:" .. BOB .. ":" .. k).char, BOB) eq(GE().Key("L:m20900:" .. BOB .. ":1").kind, "m")
		eq(GE().Key("E:o20900:" .. OFF .. ":r3").rep, true) eq(GE().Key("R:" .. OFF .. ":r3").creator, OFF) eq(GE().Key("T:" .. OFF .. ":3").n, 3) eq(GE().Key("K:" .. OFF .. ":9").rec, "K")
		for _, id in ipairs({ "E:x20900:" .. OFF .. ":1", "E:o2090:" .. OFF .. ":1", "E:o020900:" .. OFF .. ":1", "E:o20900:" .. OFF .. ":0", "E:o20900:" .. OFF .. ":01",
			"E:o20900:" .. OFF .. ":123456", "E:m20900:" .. OFF .. ":r1", "E:o20900:Bob:1", "E:" .. k .. " ", "E:" .. k .. ":1", "S:" .. k, "S:Bob:" .. k, "S:" .. BOB .. ":" .. BOB .. ":" .. k,
			"L:" .. OFF, "R:" .. OFF .. ":3", "T:" .. OFF .. ":r3", "K:7", "A:" .. k, "W:" .. OFF .. ":1", "E:", "", "e:" .. k }) do isNil(GE().Key(id), id) end
		isNil(GE().Key(5)) isNil(GE().Key(nil))
	end)
end)

describe("the records and their limits", function()
	before_boot(setup(1))   -- an officer's client: it keeps what it may judge

	it("each kind of SPEC-30 §6.1 is taken from who may write it", function()
		local o, m = keyOf("o", OFF, 2), keyOf("m", EVE, 2)
		truthy(accept(event("o", OFF))) truthy(accept(event("m", EVE, { c = "dungeon", i = "nil", w = "In front of the bank", m = 5, r = "nil" })))
		truthy(accept(sign(BOB, o))) truthy(accept(sign(BOB, m, { a = "n", p = "nil", n = "На работе до девяти" }))) truthy(accept(sign(EVE, m, { a = "l", r = "h", s = 3 })))
		truthy(accept(lineup(o, OFF, { h = "ct1-00000E0E" }))) truthy(accept(lineup(m, EVE, { p = "9r1-00000B0B" })))
		local today = math.floor(realm() / DAY)
		truthy(accept(with(form({ s = "nil" }), { id = "R:" .. OFF .. ":r1", author = OFF, h = 1230, e = 1, a = 14, b = today + 2, u = today + 100 })))
		truthy(accept(with(form({ s = "nil" }), { id = "T:" .. OFF .. ":1", author = OFF })))
		truthy(accept({ id = "K:" .. OFF .. ":1", author = OFF, c = EVE }))
		truthy(accept(event("o", OFF, { id = "E:" .. keyOf("o", OFF, 2, "r1"), st = "x", y = "Christmas" })), "one evening of the repeat, cancelled")
		eq(records(), 11) eq(#GE():Events(), 4, "with the evening of the repeat a week later, worked out (M32.10)")
		eq(GE():SignUps(m)[EVE].a, "l") eq(GE():Lineup(o).h, "ct1-00000E0E")
		log(GE():DebugLines()[1])
	end)

	it("a wrong form and unknown fields are refused", function()
		local n = 0
		local function no(more) n = n + 1 local rec = event("o", OFF, more) rec.time = GetServerTime() eq(GE().ValidRecord(rec), false, tostring((next(more))) .. " " .. n) eq((accept(rec)), false, n) end
		for _, more in ipairs({ { n = "" }, { n = "  " }, { n = ("x"):rep(49) }, { n = "a\nb" }, { n = "|cffff0000x|r" }, { n = 5 }, { c = "party" }, { c = "nil" }, { i = "nil" }, { w = "Both" }, { i = 0 }, { i = 1.5 },
			{ i = "nil", w = ("w"):rep(41) }, { l = 29 }, { l = 481 }, { l = "nil" }, { x = 0 }, { x = 73 }, { m = 1 }, { m = 41 }, { r = {} }, { r = { x = 1 } }, { r = { t = 0 } }, { r = { t = 30, h = 11 } }, { r = 4 },
			{ v = 0 }, { v = 61 }, { k = 10 }, { k = -1 }, { f = false }, { f = 1 }, { d = ("d"):rep(701) }, { d = "a|b" }, { d = "a\tb" }, { d = "" }, { o = {} }, { o = { "a", "b", "c", "d" } }, { o = { "a", "a" } }, { o = { "No Slug" } },
			{ o = { x = "a" } }, { s = "nil" }, { s = evening(2) + 1 }, { s = evening(6) }, { s = 5 }, { st = "o" }, { y = "why" }, { st = "c", y = "why" }, { st = "x", y = ("y"):rep(101) }, { of = true }, { extra = 1 }, { h = 5 } }) do no(more) end
		eq(records(), 0)
		log(n .. " wrong events")
	end)

	it("EVT-17: at most three days after its first day, whoever writes it; earlier is allowed", function()
		truthy(accept(event("o", OFF)))
		eq((accept(event("o", OFF, { rev = 2, s = evening(6), time = GetServerTime() + 1 }))), false, "four days")
		eq(GE():Event(keyOf("o", OFF, 2)).s, evening(2))
		truthy(accept(event("o", OFF, { rev = 2, s = evening(5), time = GetServerTime() + 2 })))
		truthy(accept(event("o", OFF, { rev = 3, s = evening(1), time = GetServerTime() + 3 })))
		eq(GE():Event(keyOf("o", OFF, 2)).s, evening(1))
	end)

	it("no event further than 60 days, nor a sign-up for one: its records would stay for years", function()
		local far = keyOf("o", OFF, 90)
		eq((accept(event("o", OFF, { id = "E:" .. far, s = evening(90) }))), false)
		eq((accept(sign(BOB, far, { t = evening(90) }))), false) eq((accept(lineup(far, OFF))), false)
		truthy(accept(event("o", OFF, { id = "E:" .. keyOf("o", OFF, 60), s = evening(60) })))
	end)

	it("a wrong sign-up is refused", function()
		local o, n = keyOf("o", OFF, 2), 0
		local function no(more) n = n + 1 eq((accept(sign(BOB, o, more))), false, "sign-up " .. n) end
		for _, more in ipairs({ { a = "nil" }, { a = "x" }, { s = 0 }, { s = 4 }, { s = "nil" }, { r = "d" }, { r = "nil" }, { n = "" }, { n = ("n"):rep(61) }, { n = "a|b" }, { n = "a\nb" }, { p = "nil" }, { a = "n" }, { a = "t" }, { a = "w" },
			{ p = GetServerTime() + 900 }, { p = 5 }, { p = 1.5 }, { t = "nil" }, { t = evening(9) }, { t = 7 }, { invited = true } }) do no(more) end
		eq(records(), 0)
		truthy(accept(sign(BOB, o, { n = ("я"):rep(60) })), "60 letters, whatever they weigh")
		log(n .. " wrong sign-ups")
	end)

	it("a wrong line-up, repeat, template or mark is refused", function()
		local o, m, n = keyOf("o", OFF, 2), keyOf("m", EVE, 2), 0
		local function no(rec, what) n = n + 1 eq((accept(rec)), false, what or n) end
		for _, p in ipairs({ "1t1-00000B0B 2t1-00000B0B", "1x1-00000B0B", "1t1-00000B0B  2t1-00000E0E", " 1t1-00000B0B", "t1-00000B0B", "1tBob", "1t+", "9t1-00000B0B", "1t1-00000001 1t1-00000002 1t1-00000003 1t1-00000004 1t1-00000005 1t1-00000006" }) do no(lineup(o, OFF, { p = p }), p) end
		no(lineup(o, OFF, { p = "nil" })) no(lineup(o, OFF, { p = {} })) no(lineup(o, OFF, { h = "" })) no(lineup(o, OFF, { h = "wt1-00000B0B" })) no(lineup(o, OFF, { h = "ct1-00000B0B lt1-00000B0B" })) no(lineup(o, OFF, { of = true })) no(lineup(o, OFF, { x = 1 }))
		no(lineup(m, EVE, { h = "ct1-00000B0B" }), "Discord on a run")
		local today = math.floor(realm() / DAY)
		local function again(more) return with(with(form({ s = "nil" }), { id = "R:" .. OFF .. ":r1", author = OFF, h = 1230, e = 1, a = 14, b = today + 2, u = today + 100 }), more) end
		for _, more in ipairs({ { h = 1440 }, { h = "nil" }, { e = 3 }, { a = 6 }, { a = 22 }, { u = today + 1 }, { u = today + 200 }, { b = today + 90, u = today + 91 }, { b = "nil" }, { s = evening(2) }, { n = "" }, { st = "c" } }) do no(again(more), "repeat " .. next(more)) end
		no(with(form(), { id = "T:" .. OFF .. ":1", author = OFF }), "a template with a day") no(with(form({ s = "nil" }), { id = "T:" .. OFF .. ":1", author = OFF, h = 1.5 }))
		for _, more in ipairs({ { c = "Eve" }, { c = "nil" }, { c = EVE, w = "why" }, { c = EVE, n = 1 } }) do no(with({ id = "K:" .. OFF .. ":1", author = OFF }, more), "mark") end
		eq(records(), 0)
		log(n .. " wrong records")
	end)

	it("the largest of each kind fits, and what is over is refused", function()
		local long, creator = "Player-65535-FFFFFFFFFF", "Player-65535-FFFFFFFFFE"
		local today = math.floor(realm() / DAY)
		local k = ("o%d:%s:99999"):format(today + 2, creator)
		local full = { n = ("n"):rep(48), c = "dungeon", w = ("w"):rep(40), i = "nil", x = 72, m = 40, r = { t = 4, h = 10, m = 13, r = 13 }, v = 60, k = 9, f = true, d = ("d"):rep(700), o = { ("a"):rep(24), ("b"):rep(24), ("c"):rep(24) } }
		local places = {}
		for i = 1, 60 do places[i] = ("%d%s+65535-FFFFFFFF%02X"):format(i <= 40 and math.floor((i - 1) / 5) + 1 or 0, "m", i) end
		local out = {
			E = with(with(form(), full), { id = "E:" .. k, st = "x", y = ("y"):rep(100) }),
			S = sign(long, k, { a = "l", s = 3, n = ("牛"):rep(60) }), L = { id = "L:" .. k, p = table.concat(places, " ") },
			R = with(with(form(), full), { id = "R:" .. creator .. ":r99999", s = "nil", h = 1439, e = 2, a = 21, b = today + 2, u = today + 180 }),
			T = with(with(form(), full), { id = "T:" .. creator .. ":99999", s = "nil", h = 1439 }), K = { id = "K:" .. creator .. ":99999", c = long },
		}
		local said = {}
		for kind, rec in pairs(out) do
			rec.author, rec.rev, rec.time = kind == "S" and long or creator, 123456789012, GetServerTime()
			truthy(GE().ValidRecord(rec), kind .. " " .. A().Config.EstimateSize(rec))
			said[#said + 1] = ("%s %d of %d"):format(kind, A().Config.EstimateSize(rec), GE().BYTES[kind])
			truthy(GE().BYTES[kind] <= S().SETS[SET].maxBytes)
		end
		table.sort(said)
		log("the largest, as counted: " .. table.concat(said, ", "))
		out.E.d = ("д"):rep(700)
		falsy(GE().ValidRecord(out.E), "700 letters of two bytes with everything else at its largest: over 1,536")
	end)
end)

describe("who may write what (EVT-06, EVT-40, SPEC-30 §8): another client signs it all the same", function()
	before_boot(setup(3))

	local function no(rec, what, sender) eq((accept(rec, sender)), false, what) eq(records(), 0, what) end

	it("a member's official event, its line-up, a repeat, a template, a mark: refused", function()
		local today = math.floor(realm() / DAY)
		no(event("o", EVE), "an official event of a member")
		no(event("o", OFF, nil, EVE), "in the name of an officer who made none")
		no(lineup(keyOf("o", OFF, 2), EVE), "the line-up of an official event") no(lineup(keyOf("o", EVE, 2), EVE), "of a false one")
		no(event("o", OFF, { id = "E:" .. keyOf("o", OFF, 2, "r1") }, EVE), "an evening of a repeat")
		no(with(form({ s = "nil" }), { id = "R:" .. EVE .. ":r1", author = EVE, h = 1230, e = 1, a = 14, b = today + 2, u = today + 9 }), "a repeat")
		no(with(form({ s = "nil" }), { id = "T:" .. EVE .. ":1", author = EVE }), "a template")
		no({ id = "K:" .. EVE .. ":1", author = EVE, c = BOB }, "a mark of the counter")
	end)

	it("a sign-up for somebody else, also from an officer: refused", function()
		local o = keyOf("o", OFF, 2)
		no(sign(BOB, o, nil, EVE), "by a member") no(sign(BOB, o, nil, OFF), "by an officer")
		no(sign(BOB, o), "with Bob's name, sent by Eve", "Eve")
		truthy(accept(sign(BOB, o)))
		eq((accept({ id = "S:" .. BOB .. ":" .. o, author = EVE, rev = 2, time = GetServerTime() + 1, del = true })), false, "taken away by a member")
		eq((accept({ id = "S:" .. BOB .. ":" .. o, author = OFF, rev = 2, time = GetServerTime() + 1, del = true })), false, "or by an officer")
		eq(GE():SignUps(o)[BOB].a, "c")
	end)

	it("a member's run: its creator, or an officer who says so; nobody else", function()
		local m = keyOf("m", BOB, 2)
		no(event("m", BOB, nil, EVE), "a run in Bob's name") no(event("m", BOB, nil, OFF), "an officer who does not say so") no(event("m", BOB, { of = true }, EVE), "a member who says to be an officer")
		no(lineup(m, EVE), "Bob's line-up") no(lineup(m, EVE, { of = true }), "as an officer")
		truthy(accept(event("m", BOB))) truthy(accept(lineup(m, BOB)))
		eq((accept(event("m", BOB, { rev = 2, time = GetServerTime() + 1, st = "x" }, EVE))), false, "cancelled by a member")
		eq((accept({ id = "E:" .. m, author = EVE, rev = 2, time = GetServerTime() + 1, del = true })), false) eq((accept({ id = "L:" .. m, author = EVE, rev = 2, time = GetServerTime() + 1, del = true })), false)
		isNil(GE():Event(m).st)
		truthy(accept(event("m", BOB, { rev = 2, time = GetServerTime() + 2, st = "x", y = "On the same evening", of = true }, OFF)))
		eq(GE():Event(m).st, "x")
	end)

	it("an official event is not deleted or cancelled by a member", function()
		truthy(accept(event("o", OFF)))
		eq((accept({ id = "E:" .. keyOf("o", OFF, 2), author = EVE, rev = 2, time = GetServerTime() + 1, del = true })), false)
		eq((accept(event("o", OFF, { rev = 2, time = GetServerTime() + 1, st = "x" }, EVE))), false)
		isNil(GE():Event(keyOf("o", OFF, 2)).st)
	end)

	it("EVT-52: a chosen rank makes official events, and marks and choices stay the officers'", function()
		no(event("o", BOB), "before the choice")
		local function choose(rec, author) return S():Accept("guildcfg", with({ id = "events", author = author, rev = 1, time = GetServerTime() }, rec), { sender = NAME[author], dist = "GUILD" }) end
		eq((choose({ ranks = { { i = 3, n = "Member" } } }, EVE)), false, "a member chooses their own rank")
		for _, bad in ipairs({ { ranks = 1 }, { ranks = { { i = 0, n = "x" } } }, { ranks = { { i = 2 } } }, { ranks = {}, from = 3 }, { ranks = {}, more = 1 }, {} }) do eq((choose(bad, OFF)), false) end
		truthy(choose({ ranks = { { i = 2, n = "Raid lead" } } }, OFF))
		truthy(accept(event("o", BOB))) truthy(accept(lineup(keyOf("o", BOB, 2), BOB)))
		eq((accept(event("o", EVE, { id = "E:" .. keyOf("o", EVE, 2) }))), false, "another rank")
		eq((accept({ id = "K:" .. BOB .. ":1", author = BOB, c = EVE })), false, "a mark")
		-- the rank gets another name: it does not count until it is confirmed
		Mock.guild.ranks = { [0] = "Guild Master", "Officer", "Guests", "Member" }
		Mock.Fire("GUILD_ROSTER_UPDATE")
		eq(GE().IsWriter({ rankIndex = 2 }), false) eq(GE().IsWriter({ rankIndex = 1, officer = true }), true) eq(GE().IsWriter(nil), false)
	end)

	it("one author's versions of an hour are counted, and the rest waits", function()
		local o = keyOf("o", OFF, 2)
		for i = 1, GE().PER_HOUR do eq(GE().Within(sign(BOB, o, { time = GetServerTime() })), true, i) end
		eq(GE().Within(sign(BOB, o, { time = GetServerTime() })), false) eq(GE().Within(sign(EVE, o, { time = GetServerTime() })), true)
		eq(GE().Within(sign(BOB, o, { time = GetServerTime() - 2 * HOUR })), true, "who comes back after days is not held up")
	end)
end)

describe("the ends (SPEC-30 §6.3)", function()
	before_boot(setup(1))
	it("all of an event on one day, worked out from the name: moved, cancelled, or without the event", function()
		local day = math.floor(evening(2) / DAY)
		local o, last = keyOf("o", OFF, 2), (day + 11) * DAY
		for _, rec in ipairs({ event("o", OFF), event("o", OFF, { s = evening(5) }), event("o", OFF, { st = "x" }), sign(BOB, o), lineup(o, OFF), { id = "S:" .. BOB .. ":" .. o, del = true } }) do
			falsy(GE().Expired(rec, last - 1)) truthy(GE().Expired(rec, last))
		end
		local ends = A().Engine.Live.Facade()
		local today = math.floor(GetServerTime() / DAY)
		eq(ends:Ends(SET, "E:" .. o, form(), today), day + 10) eq(ends:Ends(SET, "S:" .. BOB .. ":" .. o, { a = "n" }, today), day + 10)
		-- the others: a repeat from its last day, a template and a mark from their writing
		eq(ends:Ends(SET, "R:" .. OFF .. ":r1", { u = today + 50 }, today), today + 60)
		truthy(math.abs(ends:Ends(SET, "T:" .. OFF .. ":1", {}, today) - today - 400) <= 1) truthy(math.abs(ends:Ends(SET, "K:" .. OFF .. ":1", {}, today) - today - 90) <= 1)
	end)
	it("nothing of it is shown after its end", function()
		-- of nine days ago, written then: it is kept today and tomorrow
		local o, wrote = keyOf("o", OFF, -9), GetServerTime() - 11 * DAY
		truthy(accept(event("o", OFF, { id = "E:" .. o, s = evening(-9), time = wrote })))
		truthy(accept(sign(BOB, o, { t = evening(-9), p = wrote, time = wrote + 60 })))
		eq(#GE():Events(), 1) notNil(GE():SignUps(o)[BOB])
		local today = math.floor(GetServerTime() / DAY)
		Mock.Advance((today + 2) * DAY - GetServerTime() - 60)
		eq(#GE():Events(), 1)
		Mock.Advance(120)
		eq(#GE():Events(), 0) isNil(next(GE():SignUps(o)))
		eq((accept(event("o", OFF, { id = "E:" .. keyOf("o", OFF, -12), s = evening(-12) }))), false, "and none that is over comes in")
	end)
end)

describe("what this player writes", function()
	before_boot(setup(3))

	it("a run: created, changed, moved, closed, cancelled; three at most", function()
		eq(select(2, GE():Create("o", form())), "authority") eq(select(2, GE():Create("x", form())), "authority")
		eq(select(2, GE():Create("m", form({ l = 5 }))), "duration") eq(select(2, GE():Create("m", form({ s = math.floor(realm() / 60) * 60 + 600 }))), "start") eq(select(2, GE():Create("m", form({ s = evening(61) }))), "start")
		local rec = GE():Create("m", form())
		notNil(rec)
		local k = GE().Key(rec.id).key
		eq(GE().Key(rec.id).creator, ME) eq(GE().Key(rec.id).day, math.floor(evening(2) / DAY))
		eq(GE():Change(k, form({ n = "Onyxia" })).n, "Onyxia")
		eq(select(2, GE():Change(k, form({ s = evening(6) }))), "moved") eq(GE():Change(k, form({ s = evening(5) })).s, evening(5))
		eq(GE():Close(k, true).st, "c") isNil(GE():Close(k, false).st)
		truthy(GE():SaveLineup(k, "1t1-00000B0B 9r1-00000E0E")) eq(select(2, GE():SaveLineup(k, "nonsense")), "lineup") eq(select(2, GE():SaveLineup(k, "", "ct1-00000B0B")), "lineup")
		truthy(GE():Create("m", form())) truthy(GE():Create("m", form()))
		eq(#GE():Events(), 3, "in the same second, three names")
		eq(select(2, GE():Create("m", form())), "full")
		eq(select(2, GE():Cancel(k, "a|b")), "note")
		eq(GE():Cancel(k, "No healer").y, "No healer")
		eq(select(2, GE():Change(k, form())), "cancelled") eq(select(2, GE():Cancel(k)), "cancelled")
		truthy(GE():Create("m", form()), "a cancelled one does not count")
	end)

	it("EVT-19: deleted only without sign-ups; nobody else's", function()
		local k = GE().Key(GE():Create("m", form()).id).key
		truthy(GE():SaveLineup(k, ""))
		truthy(accept(sign(BOB, k)))
		eq(select(2, GE():Delete(k)), "signed")
		truthy(accept({ id = "S:" .. BOB .. ":" .. k, author = BOB, rev = 2, time = GetServerTime() + 1, del = true }))
		truthy(GE():Delete(k)) isNil(GE():Event(k)) isNil(GE():Lineup(k))
		truthy(accept(event("m", BOB)))
		local b = keyOf("m", BOB, 2)
		for _, fn in ipairs({ "Delete", "Cancel", "Close" }) do eq(select(2, GE()[fn](GE(), b)), "authority", fn) end
		eq(select(2, GE():Change(b, form())), "authority") eq(select(2, GE():SaveLineup(b, "")), "authority") eq(select(2, GE():Delete("nothing")), "missing")
	end)

	it("the sign-up: its answers, its time and what keeps it (EVT-23, EVT-28)", function()
		truthy(accept(event("o", OFF)))
		local o, own = keyOf("o", OFF, 2), {}
		local function say(a, more) Mock.Advance(10) local rec, why = GE():Sign(ME, o, with({ a = a, s = 1, r = "t" }, more)) truthy(rec, why) own[#own + 1] = rec return rec end
		eq(say("n").a, "n", "never signed up: not coming") isNil(own[1].p)
		local at = say("c").p
		eq(say("c", { n = "with flasks" }).p, at, "the note keeps it") eq(say("l", { n = "ten minutes" }).p, at, "and so does late")
		truthy(say("c", { r = "h" }).p > at, "another role starts again")
		truthy(say("r").p > at) at = own[#own].p
		truthy(say("c").p > at, "from the reserve to a place")
		eq(say("n").a, "w", "had said to come") isNil(own[#own].p) eq(say("n").a, "w", "still withdrawn") at = say("c").p
		eq(say("t").p, nil) truthy(say("c").p > at) eq(own[#own].t, evening(2), "the start it was given for")
		local n = 0
		for _ in pairs(GE():SignUps(o)) do n = n + 1 end
		eq(n, 1)
		for _, bad in ipairs({ { a = "w" }, { a = "x" }, { s = 9 }, { r = "d" } }) do eq(select(2, GE():Sign(ME, o, with({ a = "c", s = 1, r = "t" }, bad))), "answer") end
		eq(select(2, GE():Sign(ME, o, { a = "c", s = 1, r = "t", n = ("n"):rep(61) })), "note")
		eq(select(2, GE():Sign(BOB, o, { a = "c", s = 1, r = "t" })), "own") eq(select(2, GE():Sign(ME, keyOf("o", OFF, 3), { a = "c", s = 1, r = "t" })), "missing")
		-- EVT-18: after a move the sign-up says for which start it was
		truthy(accept(event("o", OFF, { rev = 2, time = GetServerTime() + 1, s = evening(3) })))
		eq(GE():SignUps(o)[ME].t, evening(2)) eq(say("c").t, evening(3))
		truthy(accept(event("o", OFF, { rev = 3, time = GetServerTime() + 2, s = evening(3), st = "x" })))
		eq(select(2, GE():Sign(ME, o, { a = "c", s = 1, r = "t" })), "cancelled")
	end)
end)

describe("an officer", function()
	before_boot(setup(1))
	it("makes an official event, touches a run only as an officer, and chooses the ranks", function()
		local rec = GE():Create("o", form())
		eq(GE().Key(rec.id).kind, "o")
		truthy(accept(event("m", BOB)))
		local b = keyOf("m", BOB, 2)
		local can, as = GE().CanEdit(b)
		eq(can, true) eq(as, true)
		eq(select(2, GE():Delete(b)), "authority", "cancelled, not deleted")
		eq(GE():Cancel(b, "The same evening").of, true) eq(GE():Event(b).n, "Molten Core")
		eq(select(2, GE():SetRanks({ 7 })), "rank") eq(select(2, GE():SetRanks({ 2 }, 8)), "rank")
		truthy(GE():SetRanks({ 2 }, 2))
		deepEq(S():Get("guildcfg", "events").ranks, { { i = 2, n = "Raid lead" } }) eq(GE().IsWriter({ rankIndex = 2 }), true) eq(GE().IsWriter({ rankIndex = 3 }), false)
	end)
end)
