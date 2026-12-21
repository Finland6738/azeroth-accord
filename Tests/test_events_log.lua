-- The officers' register of the guild events, the attendance (M32.8; SPEC-30 §6.1, §6.5, §7.1, §8, §13; EVT-07, EVT-41, EVT-42, EVT-44, EVT-45, OFF-10): the shape of
-- the records and their end; between whole clients on the new engine: the officers have it, and no member, no former officer and no changed addon gets or
-- writes any of it; two officers at once; a client that does not know the set. The page and what it proposes: test_events_log_view. Every message of the
-- simulator is looked at by Tests/lib/engine_leak.lua: anything of the officers' shelf for a member is an error by itself.
local function A() return AzerothAccord end
local function EL() return AzerothAccord.GuildEventLog end
local function S() return AzerothAccord.Store end
local DAY, HOUR = 86400, 3600
local ME, OFF, BOB = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B"
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function copy(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end

local function single(rank)
	return function(M)
		M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
		M.guild.Set{ name = "Accord", myRank = rank or 1, ranks = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end
end

---------------------------------------------------------------------------------------------------------------------
describe("the records (SPEC-30 §6.1)", function()
	before_boot(single())
	local function valid(more, id)
		local t = GetServerTime()
		local day = math.floor(t / DAY)
		return EL().ValidRecord(with({ id = id or ("A:o%d:%s:7"):format(day, OFF), author = OFF, rev = 1, time = t, n = "Molten Core", s = day * DAY, p = "p1-00000B0B n1-000000FF" }, more))
	end

	it("an attendance is a title, a start and one state for each character; everything else is refused", function()
		eq(valid(), true)
		for _, p in ipairs({ "", "x1-00000B0B", "p1-00000B0B p1-00000B0B", "p1-00000B0B n1-00000B0B", "p1-00000B0B  n1-000000FF", "pPlayer-1-00000B0B", " p1-00000B0B", "p", 5, "nil" }) do
			eq(valid({ p = p }), false, tostring(p))
		end
		for _, more in ipairs({ { n = "nil" }, { n = "" }, { n = ("x"):rep(49) }, { n = "|cffff0000x" }, { n = "a\nb" }, { s = "nil" }, { s = 1.5 }, { s = "x" }, { extra = 1 }, { del = true }, { c = BOB } }) do
			eq(valid(more), false)
		end
		local day = math.floor(GetServerTime() / DAY)
		eq(valid({ s = (day + 5) * DAY }), false, "over three days after the first day") eq(valid({ s = (day + 2) * DAY }), false, "not begun yet")
		for _, id in ipairs({ ("A:m%d:%s:7"):format(day, OFF), ("A:o%d:%s:7"):format(day + 200, OFF), "A:", "A:x", "B:1", ("o%d:%s:7"):format(day, OFF), "attendance" }) do eq(valid(nil, id), false, id) end
	end)

	it("a warning is known already, so that nobody refuses it later, and nothing writes one (M32.9)", function()
		local t = GetServerTime()
		local base = { id = "W:" .. OFF .. ":12", author = OFF, rev = 1, time = t, c = BOB, k = "n", n = "Signed up and did not come.", d = t }
		local function ok(more) return EL().ValidRecord(with(copy(base), more)) end
		eq(ok(), true)
		eq(ok({ e = ("o%d:%s:7"):format(math.floor(t / DAY), OFF), h = "Molten Core", s = t }), true)
		eq(ok({ b = OFF, z = t, y = "A mistake" }), true)
		for _, more in ipairs({ { c = "nil" }, { c = "Bob" }, { k = "x" }, { n = "nil" }, { n = ("x"):rep(201) }, { d = "nil" }, { d = t + DAY }, { h = "Molten Core" }, { b = OFF }, { y = "why" }, { p = "p1-0A" }, { del = true },
			{ id = "W:" .. OFF }, { id = "W:12" }, { id = "W:" .. OFF .. ":0" } }) do eq(ok(more), false) end
		-- the longest there can be: 200 letters of three bytes do not fit, 200 plain ones with everything else do
		eq(ok({ n = ("a"):rep(200), e = ("o%d:%s:12345"):format(math.floor(t / DAY), OFF), h = ("b"):rep(48), s = t, b = OFF, z = t, y = ("c"):rep(100) }), true)
	end)

	it("80 names fit in the 2,048 bytes; more are refused in words and nothing is saved", function()
		local E = A().GuildEvents
		local s = math.floor((A().Calendar.RealmNow() - 5 * HOUR) / 60) * 60
		local key = ("o%d:%s:1"):format(math.floor(s / DAY), OFF)
		truthy(S():Accept("events", { id = "E:" .. key, author = OFF, rev = 1, time = GetServerTime() - DAY, n = "Molten Core", c = "raid", i = 409, l = 180, s = s }, { sender = "Officer", dist = "GUILD" }))
		notNil(E:Event(key))
		local function many(n) local out = {} for i = 1, n do out[("Player-5813-%08X"):format(i)] = "p" end return out end
		local rec, why = EL():Confirm(key, many(80))
		truthy(rec, why) eq(#EL().Places(rec.p), 80)
		eq(select(2, EL():Confirm(key, many(200))), "size") eq(#EL().Places(EL():Get(key).p), 80)
		eq(select(2, EL():Confirm(key, {})), "nobody") eq(select(2, EL():Confirm(key, { [BOB] = "x" })), "nobody") eq(select(2, EL():Confirm("o1", { [BOB] = "p" })), "missing")
	end)

	it("ends 180 days after the first day of the event, whoever changed it and when; a warning 180 days after it was given", function()
		local t = GetServerTime()
		local day = math.floor(t / DAY)
		local rec = { id = ("A:o%d:%s:7"):format(day, OFF), time = t }
		for _, time in ipairs({ t, t + 100 * DAY }) do
			rec.time = time
			eq(EL().Expired(rec, (day + 180) * DAY + DAY - 1), false) eq(EL().Expired(rec, (day + 181) * DAY), true)
		end
		local w = { id = "W:" .. OFF .. ":1", d = t, time = t + 50 * DAY }
		eq(EL().Expired(w, t + 180 * DAY - 1), false) eq(EL().Expired(w, t + 180 * DAY), true)
	end)

	it("EVT-42: two officers at once: both versions are in To review, in words", function()
		local s = math.floor((A().Calendar.RealmNow() - 5 * HOUR) / 60) * 60
		local key = ("o%d:%s:1"):format(math.floor(s / DAY), OFF)
		truthy(S():Accept("events", { id = "E:" .. key, author = OFF, rev = 1, time = GetServerTime() - DAY, n = "Molten Core", c = "raid", i = 409, l = 180, s = s }, { sender = "Officer", dist = "GUILD" }))
		truthy(EL():Confirm(key, { [BOB] = "p", [OFF] = "l" }))
		Mock.Advance(2)
		Mock.unseen = true   -- the other one had not seen this one
		truthy(S():Accept("eventlog", { id = "A:" .. key, author = OFF, rev = 1, time = GetServerTime(), n = "Molten Core", s = s, p = "n1-00000B0B l1-000000FF" }, { sender = "Officer", dist = "OFFICER" }))
		Mock.unseen = nil
		local facade = A().Engine.Live.Facade()
		facade:Survey()   -- the engine does it every few minutes
		truthy((facade:State("eventlog", "A:" .. key) or {}).conflict)
		local RS, words = A().RecordState, {}
		for _, l in ipairs(RS.Lines("eventlog", S():Get("eventlog", "A:" .. key))) do words[#words + 1] = l.label .. ": " .. l.text end
		words = table.concat(words, " | ")
		truthy(words:find("Title: Molten Core", 1, true), words) truthy(words:find("Did not come: Bob", 1, true) or words:find("Present: Bob", 1, true), words) falsy(words:find("00000B0B", 1, true), words)
		eq((RS.PageOf("eventlog")), "officers:attendance") truthy(RS.Title("eventlog", S():Get("eventlog", "A:" .. key)):find("Molten Core", 1, true))
		truthy(A().AttendanceView:Open(key)) Mock.Advance(2)
		truthy((A().AttendanceView.holder.say:GetText() or ""):find("Two versions", 1, true), A().AttendanceView.holder.say:GetText())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Between whole clients
---------------------------------------------------------------------------------------------------------------------
local function holds(v, needle, seen)   -- anywhere in a saved file: keys and values
	if type(v) == "string" then return v:find(needle, 1, true) ~= nil end
	if type(v) ~= "table" then return false end
	seen = seen or {}
	if seen[v] then return false end
	seen[v] = true
	for k, x in pairs(v) do if holds(k, needle, seen) or holds(x, needle, seen) then return true end end
	return false
end
local guid = Sim.guidOf
local function a(sim, i) return sim:client(i):addon() end
local function guild(opts, before)
	opts.setup = function(M) M.useEngine, M.features = true, { season = true, raid = true, schedule = true } end
	opts.latency, opts.accounts = { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	if before then before(sim) end
	sim:advance(120)
	return sim
end
local function force(sim, i, set, id, body) local leaf, why = a(sim, i).Engine.Live.state.node:Write(set, id, body) truthy(leaf, why) return leaf end
-- An official event of client 1 that was over two hours ago.
local function over(sim)
	local s = math.floor((a(sim, 1).Calendar.RealmNow() - 5 * HOUR) / 60) * 60
	local key = ("o%d:%s:5"):format(math.floor(s / DAY), guid(1))
	force(sim, 1, "events", "E:" .. key, { n = "Molten Core", c = "raid", i = 409, l = 180, s = s })
	return key
end
local function fileOf(sim, i) local _, g = next(sim:client(i).E.AzerothAccordVaultDB.guilds) return g end
local function textOf(sim, i, key) local rec = a(sim, i).Store:Get("eventlog", "A:" .. key) return rec and rec.p end
local function setRank(sim, k, index)
	sim.officer[k] = index <= 1 or nil
	for i = 1, sim:count() do
		local c = sim:client(i)
		if i == k then c.Mock.guild.SetMyRank(index)
		else
			for _, m in ipairs(c.Mock.guild.members) do if m.name == sim:charName(k) then m.rank = index end end
			if c.online then c.Mock.Fire("GUILD_ROSTER_UPDATE") c:addon().Store:RosterChanged() end
		end
	end
end

describe("between clients (EVT-45)", function()
	it("the officers have it; no member, also one who comes later or has a changed addon, holds any of it or writes into it", function()
		local sim = guild{ clients = 5, officers = { 1, 2 }, offline = { 5 }, seed = 131, loss = 0.01 }
		local key = over(sim)
		sim:advance(60)
		local states = { [guid(3)] = "p", [guid(4)] = "n" }
		local rec, why = a(sim, 1).GuildEventLog:Confirm(key, states)
		truthy(rec, why)
		local text = "p" .. guid(3):sub(8) .. " n" .. guid(4):sub(8)
		eq(rec.p, text)
		sim:advance(120)
		sim:client(5):login() sim:client(5).Mock.FastCrypto()
		sim:advance(180)
		eq(textOf(sim, 2, key), text, "the other officer") truthy(holds(fileOf(sim, 2), text), "in the clear in an officer's file: what is looked for below is this")
		local function clean(when)
			for i = 3, 5 do
				truthy(a(sim, i).GuildEvents:Event(key), "client " .. i .. " has the event")
				eq(a(sim, i).Store:Count("eventlog"), 0, when .. ", client " .. i) isNil(a(sim, i).GuildEventLog:Get(key))
				falsy(holds(sim:client(i).E.AzerothAccordVaultDB, text), when .. ", the file of client " .. i) falsy(holds(sim:client(i).E.AzerothAccordDB, text), when .. ", client " .. i)
			end
		end
		clean("after a confirm")
		eq(select(2, a(sim, 3).GuildEventLog:Confirm(key, states)), "authority")
		-- client 4 has a changed addon: it signs an attendance of its own, and one over the officer's
		force(sim, 4, "eventlog", "A:" .. key, { n = "Molten Core", s = a(sim, 4).GuildEvents:Event(key).s, p = "p" .. guid(4):sub(8) })
		force(sim, 4, "events", "S:" .. guid(4) .. ":" .. key, { a = "n", s = 1, r = "m", t = a(sim, 4).GuildEvents:Event(key).s })
		sim:advance(300)
		for i = 1, 2 do
			eq(textOf(sim, i, key), text, "officer " .. i) eq(#a(sim, i).Engine.Live.Facade():Others("eventlog", "A:" .. key), 0, "nothing to review")
			eq(a(sim, i).GuildEvents:SignUps(key)[guid(4)].a, "n", "what it may write is taken from it")
		end
		falsy(holds(fileOf(sim, 4), text)) falsy(holds(fileOf(sim, 3), "p" .. guid(4):sub(8)))
		-- a change by the other officer
		truthy(a(sim, 2).GuildEventLog:Confirm(key, { [guid(3)] = "l", [guid(4)] = "e" }))
		sim:advance(120)
		text = "l" .. guid(3):sub(8) .. " e" .. guid(4):sub(8)
		eq(textOf(sim, 1, key), text) eq(a(sim, 1).GuildEventLog:Get(key).author, guid(2), "who changed it last")
		for i = 3, 5 do if i ~= 4 then falsy(holds(sim:client(i).E.AzerothAccordVaultDB, text)) end end
	end)

	it("OFF-10: a demoted officer loses it, what they confirmed included, and hears no more; the others keep it", function()
		local sim = guild{ clients = 4, officers = { 1, 2, 3 }, seed = 132 }
		local key = over(sim)
		sim:advance(60)
		truthy(a(sim, 3).GuildEventLog:Confirm(key, { [guid(4)] = "p" }))
		sim:advance(120)
		local text = "p" .. guid(4):sub(8)
		for i = 1, 3 do eq(textOf(sim, i, key), text, "officer " .. i) end
		setRank(sim, 3, 3)
		sim:advance(200)
		eq(a(sim, 3).Store:Count("eventlog"), 0) falsy(holds(fileOf(sim, 3), text)) isNil(a(sim, 3).AttendanceModel.Model(key)) falsy(a(sim, 3).GuildEventLog:ToConfirm(key))
		sim:advance(900)
		for i = 1, 2 do eq(textOf(sim, i, key), text, "EVT-41: a present officer keeps it good, officer " .. i) end
		truthy(a(sim, 1).GuildEventLog:Confirm(key, { [guid(4)] = "s" }))
		sim:advance(200)
		eq(textOf(sim, 2, key), "s" .. guid(4):sub(8))
		eq(a(sim, 3).Store:Count("eventlog"), 0) falsy(holds(fileOf(sim, 3), "s" .. guid(4):sub(8)))
	end)

	it("EVT-42: two officers confirm at the same time: both versions stay on both computers, the same one is shown, and one of them chooses", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, seed = 133 }
		local key = over(sim)
		sim:advance(60)
		truthy(a(sim, 1).GuildEventLog:Confirm(key, { [guid(3)] = "p" })) truthy(a(sim, 2).GuildEventLog:Confirm(key, { [guid(3)] = "n" }))
		sim:advance(300)
		for i = 1, 2 do
			local facade = a(sim, i).Engine.Live.Facade()
			eq(#facade:Others("eventlog", "A:" .. key), 1, "officer " .. i) truthy((facade:State("eventlog", "A:" .. key) or {}).conflict, "to review, officer " .. i)
		end
		eq(textOf(sim, 1, key), textOf(sim, 2, key))
		truthy(a(sim, 1).GuildEventLog:Confirm(key, { [guid(3)] = "e" }))   -- who has seen both and writes again settles it
		sim:advance(300)
		for i = 1, 2 do eq(textOf(sim, i, key), "e" .. guid(3):sub(8)) eq(#a(sim, i).Engine.Live.Facade():Others("eventlog", "A:" .. key), 0, "officer " .. i) end
		eq(a(sim, 3).Store:Count("eventlog"), 0)
	end)

	it("EVT-43: an officer whose version does not know the set keeps the list and gets everything else", function()
		local sim = guild({ clients = 4, officers = { 1, 2, 3 }, seed = 134 }, function(sim)
			local old = a(sim, 3)   -- a version from before M32.8: the line 51 is not there
			local Sets = old.Engine.Sets
			Sets.LIST.eventlog, old.Store.SETS.eventlog = nil, nil
			for i, set in ipairs(old.Store.SET_ORDER) do if set == "eventlog" then table.remove(old.Store.SET_ORDER, i) end end
			for i, set in ipairs(old.Officer.SETS) do if set == "eventlog" then table.remove(old.Officer.SETS, i) end end
			local by, name = Sets.ByCode, Sets.Name
			Sets.ByCode = function(code) if code == 51 then return nil end return by(code) end
			Sets.Name = function(code) if code == 51 then return 51 end return name(code) end
		end)
		local key = over(sim)
		sim:advance(60)
		truthy(a(sim, 1).GuildEventLog:Confirm(key, { [guid(4)] = "p" }))
		sim:advance(60)
		truthy(a(sim, 1).OfficerNotes:Set(guid(4), "written after the attendance"))
		truthy(a(sim, 3).OfficerNotes:Set(guid(2), "from the older one"))
		sim:advance(240)
		eq(textOf(sim, 2, key), "p" .. guid(4):sub(8))
		for i = 1, 3 do
			eq((a(sim, i).Store:Get("onotes", guid(4)) or {}).text, "written after the attendance", "officer " .. i) eq((a(sim, i).Store:Get("onotes", guid(2)) or {}).text, "from the older one", "officer " .. i)
		end
		local node = a(sim, 3).Engine.Live.state.node
		local unknown = 0
		for _, e in pairs(node.ledger:Entries(a(sim, 1).Engine.Live.state.node.writer.key.writer, 3)) do if e.s == 51 then unknown = unknown + 1 end end
		eq(unknown, 1, "the entry stays in the list as it was signed")
		eq(#sim:client(3).Mock.errors, 0)
	end)

	it("with the switch off nothing is written, asked or said", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, seed = 135 }
		local key = over(sim)
		sim:advance(60)
		for i = 1, 3 do a(sim, i).Features.schedule = false end
		local said = 0
		for i = 1, 3 do sim:client(i):tap(function(bytes, dist, _, kind) if kind == "U" and dist == "OFFICER" and bytes:find("Molten Core", 1, true) then said = said + 1 end end) end
		eq(select(2, a(sim, 1).GuildEventLog:Confirm(key, { [guid(3)] = "p" })), "off") falsy(a(sim, 1).GuildEventLog.CanSee()) falsy(a(sim, 1).Store.IsActive("eventlog"))
		isNil(a(sim, 1).Store:Put("eventlog", "A:" .. key, { n = "Molten Core", s = 1, p = "p1-0A" }))
		sim:advance(120)
		eq(said, 0)
		for i = 1, 2 do eq(#a(sim, i).GuildEventLog:Evenings(), 0) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The warnings and their number (M32.9; SPEC-30 §7.2, §11; EVT-48 to EVT-51, EVT-54; Q295, Q296). The page: test_events_log_view.
---------------------------------------------------------------------------------------------------------------------
local function GW() return AzerothAccord.GuildWarnings end
local TEXT, WHY = "Signed up and placed in group 1, did not come.", "Was ill and told us the day after."

describe("the warnings (EVT-48 to EVT-51)", function()
	before_boot(single())
	local function mark(id) return S():Get("events", GW().MarkId(id)) end

	it("EVT-48: a warning and its mark are written together, the warning first; what is wrong is refused and nothing is written", function()
		local put, writes = S().Put, {}
		S().Put = function(self, set, id, body) writes[#writes + 1] = set .. " " .. id:sub(1, 2) return put(self, set, id, body) end
		local rec, why = GW():Give(BOB, "n", "  " .. TEXT .. " ")
		S().Put = put
		truthy(rec, why) isNil(why)
		eq(table.concat(writes, ", "), "eventlog W:, events K:")
		eq(rec.c, BOB) eq(rec.k, "n") eq(rec.n, TEXT) eq(rec.d, GetServerTime()) isNil(rec.e) truthy(rec.id:find("^W:" .. ME:gsub("%-", "%%-") .. ":%d+$"), rec.id)
		local m = mark(rec.id)
		eq(m.c, BOB) eq(m.author, ME) eq(m.id, "K:" .. rec.id:sub(3))
		local fields = {}
		for k in pairs(m) do if not ({ id = 1, author = 1, rev = 1, time = 1 })[k] then fields[#fields + 1] = k end end
		eq(table.concat(fields, ","), "c", "the mark says the character and nothing else")
		eq(GW().Count(BOB), 1)
		local n = S():Count("eventlog")
		for _, case in ipairs({ { "Player-1-0000DEAD", "n", TEXT, nil, "player" }, { "Bob", "n", TEXT, nil, "player" }, { BOB, "x", TEXT, nil, "kind" }, { BOB, nil, TEXT, nil, "kind" },
			{ BOB, "n", "   ", nil, "text" }, { BOB, "n", ("x"):rep(201), nil, "text" }, { BOB, "n", "|cffff0000red", nil, "text" }, { BOB, "n", "a\nb", nil, "text" },
			{ BOB, "n", TEXT, "o20600:" .. OFF .. ":1", "event" } }) do
			eq(select(2, GW():Give(case[1], case[2], case[3], case[4])), case[5], case[5])
		end
		eq(S():Count("eventlog"), n, "nothing more was written") eq(GW().Count(BOB), 1)
		eq(select(2, GW():Give(BOB, "o", ("é"):rep(200))) , nil, "200 letters of two bytes fit")
	end)

	it("EVT-48: with an event, its title and its start; the attendance of an event that is gone may be named too", function()
		local s = math.floor((A().Calendar.RealmNow() - 5 * HOUR) / 60) * 60
		local key = ("o%d:%s:1"):format(math.floor(s / DAY), OFF)
		truthy(S():Accept("events", { id = "E:" .. key, author = OFF, rev = 1, time = GetServerTime() - DAY, n = "Molten Core", c = "raid", i = 409, l = 180, s = s }, { sender = "Officer", dist = "GUILD" }))
		local rec = GW():Give(BOB, "l", "Came an hour late, said nothing.", key)
		eq(rec.e, key) eq(rec.h, "Molten Core") eq(rec.s, s)
		eq(GW():List()[1].event.title, "Molten Core")
	end)

	it("EVT-49: taken back with why, it stops counting at once and stays in the register; nobody deletes one", function()
		local rec = GW():Give(BOB, "b", TEXT)
		eq(GW().Count(BOB), 1)
		eq(select(2, GW():TakeBack(rec.id, "")), "why") eq(select(2, GW():TakeBack(rec.id, ("y"):rep(101))), "why") eq(select(2, GW():TakeBack("W:" .. OFF .. ":999", WHY)), "missing")
		eq(GW().Count(BOB), 1, "a refused taking back changes nothing")
		local back = GW():TakeBack(rec.id, WHY)
		truthy(back)
		eq(GW().Count(BOB), 0, "at once") eq(mark(rec.id).del, true)
		eq(back.n, TEXT) eq(back.c, BOB) eq(back.d, rec.d) eq(back.b, ME) eq(back.y, WHY) eq(back.z, GetServerTime())
		local x = GW():List()[1]
		truthy(x.back) falsy(x.counting) eq(x.why, WHY) eq(x.text, TEXT)
		eq(select(2, GW():TakeBack(rec.id, WHY)), "back")
		isNil(GW().Delete) isNil(GW().Remove)
		Mock.StepClock(EL().DAYS * DAY - 10)
		eq(#GW():List(), 1, "it stays until its end") Mock.StepClock(20) eq(#GW():List(), 0)
	end)

	it("EVT-50, Q296: one number over all the characters of a player; each mark ends 90 days after it was written, by itself", function()
		local ALT = "Player-1-00000A17"
		table.insert(Mock.guild.members, { name = "Bobalt", rank = 3, guid = ALT, level = 60, class = "WARLOCK", online = true, zone = "Orgrimmar", note = "", officerNote = "" })
		Mock.Fire("GUILD_ROSTER_UPDATE") S():RosterChanged() Mock.Advance(2)
		local proved = A().Accounts.ProvedChars
		A().Accounts.ProvedChars = function(self, g) if g == BOB or g == ALT then return { BOB, ALT } end return proved(self, g) end
		local one = GW():Give(BOB, "n", TEXT)
		Mock.StepClock(DAY)
		local two = GW():Give(ALT, "l", "Late again.")
		eq(GW().Count(BOB), 2) eq(GW().Count(ALT), 2) eq(GW().Count(OFF), 0)
		local ends1, ends2 = mark(one.id).time + 90 * DAY, mark(two.id).time + 90 * DAY
		eq(GW().Count(BOB, ends1 - 1), 2) eq(GW().Count(BOB, ends1), 1) eq(GW().Count(ALT, ends2 - 1), 1) eq(GW().Count(ALT, ends2), 0)
		eq(GW():List()[1].till, ends2)
		A().Accounts.ProvedChars = proved
	end)

	it("EVT-51: when the mark or the warning is missing, the page is told and one click puts it right", function()
		-- the mark cannot be written: the warning is, and the reason says so
		local put = S().Put
		S().Put = function(self, set, id, body) if set == "events" then return nil, "size" end return put(self, set, id, body) end
		local rec, why, more = GW():Give(BOB, "n", TEXT)
		S().Put = put
		truthy(rec) eq(why, "mark") eq(more, "size")
		eq(GW().Count(BOB), 0)
		eq(#GW():Disagree(), 0, "not before the other half had the time to come")
		Mock.Advance(GW().GRACE + 1, 5)
		local d = GW():Disagree()
		eq(#d, 1) eq(d[1].id, rec.id) eq(d[1].fix, "mark")
		eq(GW():Repair(), 1)
		eq(GW().Count(BOB), 1) eq(#GW():Disagree(), 0)
		-- taken back, and the mark could not be deleted
		S().Put = function(self, set, id, body) if set == "events" then return nil, "rev" end return put(self, set, id, body) end
		truthy(GW():TakeBack(rec.id, WHY))
		S().Put = put
		eq(GW().Count(BOB), 1) Mock.Advance(GW().GRACE + 1, 5)
		d = GW():Disagree()
		eq(#d, 1) eq(d[1].fix, "unmark")
		eq(GW():Repair(), 1) eq(GW().Count(BOB), 0)
		-- a mark without any warning: said only once this computer has been here long enough to have the register
		truthy(S():Put("events", "K:" .. OFF .. ":77", { c = BOB }))
		eq(GW().Count(BOB), 1)
		Mock.Advance(GW().GRACE + 1, 5)
		GW().Reset()
		eq(#GW():Disagree(), 0, "just logged in: the register may still be coming")
		Mock.Advance(GW().SETTLE + 1, 5)
		d = GW():Disagree()
		eq(#d, 1) eq(d[1].id, "W:" .. OFF .. ":77") eq(d[1].fix, "unmark")
		eq(GW():Repair(), 1) eq(GW().Count(BOB), 0) eq(#GW():Disagree(), 0)
	end)

	it("EVT-42: two versions of a warning are said in words in To review, never the letters or a GUID", function()
		local rec = GW():Give(BOB, "n", TEXT)
		local RS, words = A().RecordState, {}
		for _, l in ipairs(RS.Lines("eventlog", GW():TakeBack(rec.id, WHY))) do words[#words + 1] = (l.label or "") .. ": " .. l.text end
		words = table.concat(words, " | ")
		truthy(words:find("Player: Bob", 1, true), words) truthy(words:find("What: Did not come", 1, true), words) truthy(words:find("What happened: " .. TEXT, 1, true), words)
		truthy(words:find("Taken back by: " .. A().Provenance.AuthorName(ME), 1, true), words) truthy(words:find("Why: " .. WHY, 1, true), words) falsy(words:find("00000B0B", 1, true), words)
		truthy(RS.Title("eventlog", S():Get("eventlog", rec.id)):find("Bob", 1, true), "the title names the warned player, not the officer")
		local m = { id = "K:" .. rec.id:sub(3), author = OFF, c = BOB }
		eq(RS.Lines("events", m)[1].text, "Bob")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The whispers of a warning: the WARN messages one client sent, put together and read with its own codec
local function whispers(sim, i)
	local out, parts, c = {}, {}, sim:client(i)
	for _, e in ipairs(c.Mock.chat.sent) do
		if e.chatType == "WHISPER" then
			local m, key, text = e.message, tostring(e.target), nil
			local first = m:byte(1)
			if first == 1 then parts[key] = m:sub(2)
			elseif first == 2 then parts[key] = (parts[key] or "") .. m:sub(2)
			elseif first == 3 then text, parts[key] = (parts[key] or "") .. m:sub(2), nil
			elseif first == 4 then text = m:sub(2)
			else text = m end
			local msg = text and c:addon().Codec:Decode(text)
			if type(msg) == "table" and msg.t == "WARN" then out[#out + 1] = { to = key:lower():gsub("%-.*$", ""), msg = msg } end
		end
	end
	return out
end
local SAID = { t = true, v = true, k = true, r = true, c = true, w = true, n = true, d = true, h = true, s = true, b = true }   -- what EVT-54 allows, the answer, and the codec's version

describe("the warnings between clients (EVT-54, Q295, §11)", function()
	it("the warned player reads kind, event, date and text, by whisper, once from each officer's computer; never the officer, why or the attendance; nobody else reads any of it", function()
		local sim = guild{ clients = 4, officers = { 1, 2 }, seed = 141 }
		local key = over(sim)
		sim:advance(60)
		truthy(a(sim, 1).GuildEventLog:Confirm(key, { [guid(3)] = "n", [guid(4)] = "p" }))
		local rec, why = a(sim, 1).GuildWarnings:Give(guid(3), "n", TEXT, key)
		truthy(rec, why) isNil(why)
		sim:advance(240)
		for i = 1, 4 do eq(a(sim, i).GuildWarnings.Count(guid(3)), 1, "the number on client " .. i) eq(a(sim, i).GuildWarnings.Count(guid(4)), 0) end
		-- the player
		local mine = a(sim, 3).GuildWarnings:Mine()
		eq(#mine, 1) eq(mine[1].kind, "n") eq(mine[1].text, TEXT) eq(mine[1].event.title, "Molten Core") eq(mine[1].at, rec.d) falsy(mine[1].back)
		local book = a(sim, 3).GuildWarnings.Book()
		for _, w in pairs(book) do for k in pairs(w) do truthy(({ k = 1, n = 1, d = 1, h = 1, s = 1, b = 1, at = 1 })[k], "field " .. k) end end
		for _, needle in ipairs({ guid(1), guid(2), sim:charName(1), sim:charName(2) }) do falsy(holds(book, needle), needle) end
		eq(a(sim, 3).Store:Count("eventlog"), 0, "no attendance, no register") isNil(a(sim, 3).GuildWarnings:Get(rec.id)) eq(#a(sim, 3).GuildWarnings:List(), 0)
		truthy(a(sim, 3).Notify:Find("events", "warned:" .. a(sim, 3).GuildWarnings.Ref(rec.id)), "the notice")
		-- the whispers: only to the warned player, with only what EVT-54 allows
		local function check(when)
			local told = 0
			for i = 1, 4 do
				for _, w in ipairs(whispers(sim, i)) do
					if w.msg.k == "w" then
						told = told + 1
						truthy(i == 1 or i == 2, when .. ": sent by an officer") eq(w.to, sim:charName(3):lower(), when .. ": only to the warned player")
						for k, v in pairs(w.msg) do
							truthy(SAID[k], when .. ": the field " .. tostring(k))
							for _, needle in ipairs({ guid(1), guid(2), sim:charName(1), sim:charName(2), WHY, "Officer" }) do falsy(tostring(v):find(needle, 1, true), when .. ": " .. needle) end
						end
					else eq(i, 3, "only the player answers") end
				end
			end
			return told
		end
		local told = check("given")
		truthy(told >= 1 and told <= 2, "once from each officer's computer: " .. told)
		sim:advance(600)
		eq(check("later"), told, "nothing again once it arrived")
		-- nobody else
		eq(#a(sim, 4).GuildWarnings:Mine(), 0)
		for i = 3, 4 do
			for _, db in ipairs({ sim:client(i).E.AzerothAccordVaultDB, sim:client(i).E.AzerothAccordDB, sim:client(i).E.AzerothAccordCharDB }) do
				if i == 4 then falsy(holds(db, TEXT), "client 4's file") end
				falsy(holds(db, WHY), "client " .. i)
			end
		end
		-- /accord debug, What I share, export: counts only
		for i = 1, 4 do
			sim:client(i):slash("/accord debug")
			local out = table.concat(sim:client(i):output(), "\n")
			truthy(out:find("GuildWarnings: ", 1, true), "the counts are there") falsy(out:find(TEXT, 1, true), "debug of client " .. i) falsy(out:find(sim:charName(3), 1, true) and i < 3, "no name")
		end
		local share = {}
		for _, row in ipairs(a(sim, 3).ShareModel.Describe()) do for _, l in ipairs(row.lines) do share[#share + 1] = l end end
		share = table.concat(share, " | ")
		truthy(share:find("Warnings you received, kept only on this computer: 1", 1, true), share) falsy(share:find(TEXT, 1, true), share)
		falsy(a(sim, 3).Export.Allowed(), "a member exports no officers' table")
		-- taken back by the other officer: at once there, the same day everywhere; the player is told, without why
		truthy(a(sim, 2).GuildWarnings:TakeBack(rec.id, WHY))
		eq(a(sim, 2).GuildWarnings.Count(guid(3)), 0, "at once")
		sim:advance(240)
		for i = 1, 4 do eq(a(sim, i).GuildWarnings.Count(guid(3)), 0, "client " .. i) end
		mine = a(sim, 3).GuildWarnings:Mine()
		eq(#mine, 1) truthy(mine[1].back) eq(mine[1].text, TEXT)
		truthy(a(sim, 3).Notify:Find("events", "warned:" .. a(sim, 3).GuildWarnings.Ref(rec.id) .. ":b"), "told that it was taken back")
		check("taken back")
		falsy(holds(sim:client(3).E.AzerothAccordVaultDB, WHY)) falsy(holds(sim:client(4).E.AzerothAccordVaultDB, WHY))
		eq(a(sim, 1).GuildWarnings:Get(rec.id).y, WHY, "why stays with the officers")
		for i = 1, 4 do eq(#sim:client(i).Mock.errors, 0) end
	end)

	it("a member, a changed addon and a demoted officer neither write nor read the register; a whisper of a member is not taken", function()
		local sim = guild{ clients = 5, officers = { 1, 2, 3 }, seed = 142 }
		local rec = a(sim, 1).GuildWarnings:Give(guid(4), "b", TEXT)
		truthy(rec)
		sim:advance(240)
		for i = 1, 3 do truthy(a(sim, i).GuildWarnings:Get(rec.id), "officer " .. i) end
		eq(select(2, a(sim, 5).GuildWarnings:Give(guid(4), "o", "Something")), "authority") eq(select(2, a(sim, 5).GuildWarnings:TakeBack(rec.id, WHY)), "authority")
		eq(#a(sim, 5).GuildWarnings:List(), 0) eq(a(sim, 5).Store:Count("eventlog"), 0) falsy(holds(fileOf(sim, 5), TEXT))
		-- client 5 has a changed addon: it signs a warning and a mark of its own, and the deletion of the officer's mark
		local t = a(sim, 5).Compat.ServerTime()
		force(sim, 5, "eventlog", "W:" .. guid(5) .. ":7", { c = guid(4), k = "o", n = "Forged by a member.", d = t })
		force(sim, 5, "events", "K:" .. guid(5) .. ":7", { c = guid(4) })
		force(sim, 5, "events", a(sim, 5).GuildWarnings.MarkId(rec.id), { del = true })
		-- and whispers a warning of its own to the player
		a(sim, 5).Transport:Send("WHISPER", { t = "WARN", k = "w", r = "0badf00d", c = guid(4), w = "o", n = "Forged by a member.", d = t }, { target = sim:charName(4) })
		sim:advance(300)
		for i = 1, 4 do
			eq(a(sim, i).GuildWarnings.Count(guid(4)), 1, "client " .. i .. ": only the officer's mark")
			isNil(a(sim, i).Store:Get("eventlog", "W:" .. guid(5) .. ":7"))
		end
		for _, w in ipairs(a(sim, 4).GuildWarnings:Mine()) do eq(w.text, TEXT) end
		eq(#a(sim, 4).GuildWarnings:Mine(), 1)
		-- officer 3 is demoted
		setRank(sim, 3, 3)
		sim:advance(200)
		eq(a(sim, 3).Store:Count("eventlog"), 0) falsy(holds(fileOf(sim, 3), TEXT)) eq(#a(sim, 3).GuildWarnings:List(), 0)
		eq(select(2, a(sim, 3).GuildWarnings:Give(guid(4), "o", "Something")), "authority") eq(select(2, a(sim, 3).GuildWarnings:TakeBack(rec.id, WHY)), "authority")
		isNil((a(sim, 3).Officer:Peek() or {}).warnSent)
		eq(a(sim, 3).GuildWarnings.Count(guid(4)), 1, "the number is everybody's")
		for i = 1, 4 do eq(#sim:client(i).Mock.errors, 0) end
	end)

	it("EVT-50: the number goes down on the same day on every client, with no message", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 143 }
		local rec = a(sim, 1).GuildWarnings:Give(guid(3), "l", "Came an hour late, said nothing.")
		sim:advance(200)
		local m = a(sim, 1).Store:Get("events", a(sim, 1).GuildWarnings.MarkId(rec.id))
		local ends = m.time + 90 * DAY
		for i = 1, 3 do
			eq(a(sim, i).Store:Get("events", m.id).time, m.time, "the same mark on client " .. i)
			eq(a(sim, i).GuildWarnings.Count(guid(3), ends - 1), 1) eq(a(sim, i).GuildWarnings.Count(guid(3), ends), 0)
		end
		-- the clocks are moved there: before any message can arrive, every client says 0
		for i = 1, 3 do sim:client(i).Mock.SetServerTime(ends) end
		for i = 1, 3 do eq(a(sim, i).GuildWarnings.Count(guid(3)), 0, "client " .. i) end
	end)

	it("§6.5: an officer of a version without the sets, and a player of a version that does not answer, keep working; the whispers to it thin out", function()
		local sim = guild({ clients = 4, officers = { 1, 2, 3 }, seed = 144 }, function(sim)
			local old = a(sim, 3)   -- a version before M32: lines 50 and 51 are not there, nor the events
			old.Features.schedule = false
			local Sets = old.Engine.Sets
			for _, set in ipairs({ "events", "eventlog" }) do
				Sets.LIST[set], old.Store.SETS[set] = nil, nil
				for i, s in ipairs(old.Store.SET_ORDER) do if s == set then table.remove(old.Store.SET_ORDER, i) end end
			end
			for i, set in ipairs(old.Officer.SETS) do if set == "eventlog" then table.remove(old.Officer.SETS, i) end end
			local by, name = Sets.ByCode, Sets.Name
			Sets.ByCode = function(code) if code == 50 or code == 51 then return nil end return by(code) end
			Sets.Name = function(code) if code == 50 or code == 51 then return code end return name(code) end
			a(sim, 4).GuildWarnings.OnMessage = function() end   -- a version of M32.8: it knows the records and not the whisper
		end)
		local rec = a(sim, 1).GuildWarnings:Give(guid(4), "n", TEXT)
		truthy(rec)
		sim:advance(60)
		truthy(a(sim, 1).OfficerNotes:Set(guid(4), "written after the warning"))
		sim:advance(240)
		eq((a(sim, 3).Store:Get("onotes", guid(4)) or {}).text, "written after the warning", "the older officer gets everything else")
		eq(a(sim, 2).GuildWarnings.Count(guid(4)), 1) eq(a(sim, 4).GuildWarnings.Count(guid(4)), 1, "the M32.8 player counts the mark")
		eq(#sim:client(3).Mock.errors, 0) eq(#sim:client(4).Mock.errors, 0)
		sim:setStep(2)
		sim:advance(3600)
		for i = 1, 2 do
			local n = 0
			for _, w in ipairs(whispers(sim, i)) do if w.msg.k == "w" then n = n + 1 end end
			truthy(n <= 7, "officer " .. i .. " whispered " .. n .. " times in an hour and more to a computer that never answers")
		end
	end)

	it("with the switch off nothing is written, whispered, counted or taken", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, seed = 145 }
		for i = 1, 3 do a(sim, i).Features.schedule = false end
		local t = a(sim, 1).Compat.ServerTime()
		eq(select(2, a(sim, 1).GuildWarnings:Give(guid(3), "n", TEXT)), "off") falsy(a(sim, 1).GuildWarnings.CanSee())
		eq(a(sim, 1).GuildWarnings.Count(guid(3)), 0) eq(a(sim, 1).GuildWarnings:Deliver(), 0)
		a(sim, 1).Transport:Send("WHISPER", { t = "WARN", k = "w", r = "0badf00d", c = guid(3), w = "o", n = TEXT, d = t }, { target = sim:charName(3) })
		sim:advance(120)
		eq(#a(sim, 3).GuildWarnings:Mine(), 0) isNil(a(sim, 3).GuildWarnings.Book())
		isNil(a(sim, 3).WarningsView.CardSection({ guid = guid(3) }))
		eq(#whispers(sim, 3), 0, "no answer")
	end)
end)
