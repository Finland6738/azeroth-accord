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
