-- Who has a place in a guild event, in which order, who is on the reserve and what does not count (M32.3; SPEC-30 §3.2, §3.3, §4.2, §5: EVT-10,
-- EVT-15, EVT-17, EVT-18, EVT-24, EVT-27 to EVT-32, EVT-38). First the rules on bare records (GuildEvents.Work), then one client with the store.
-- Between whole clients: Tests/test_events_sync.lua.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local SET, DAY, HOUR = "events", 86400, 3600
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end

---------------------------------------------------------------------------------------------------------------------
-- The rules on bare records. The realm's clock is one hour ahead of the server time
---------------------------------------------------------------------------------------------------------------------
local NOW = 1800000000
local START = (math.floor(NOW / DAY) + 2) * DAY + 20 * HOUR   -- realm time
local OFFSET = HOUR
local function guid(i) return ("Player-1-%08X"):format(0xA000 + i) end
local function event(more) return with({ n = "Molten Core", c = "raid", i = 409, l = 180, s = START, m = 40 }, more) end
-- `at`: minutes before now.
local function sign(a, r, at, more)
	local held = a == "c" or a == "l" or a == "r"
	return with({ a = a, s = 1, r = r, p = held and NOW - at * 60 or nil, t = START, time = NOW - at * 60 }, more)
end
local function world(more)
	local w = with({ now = NOW, realm = NOW + OFFSET, offset = OFFSET, gone = {}, level = {}, rank = {}, mates = {} }, more)
	w.member = function(g) if w.gone[g] then return nil end return { level = w.level[g] or 60, rankIndex = w.rank[g] or 3 } end
	w.others = function(g) return w.mates[g] or {} end
	return w
end
local function numbers(list) local out = {} for i, row in ipairs(list) do out[i] = tonumber(row.char:sub(-8), 16) - 0xA000 end return table.concat(out, " ") end
local function work(e, signs, w, lineup)
	local by = {}
	for i, rec in pairs(signs) do by[guid(i)] = rec end
	return GE().Work(e, by, lineup, w or world())
end
local function line(text) return { p = (text:gsub("#(%d+)", function(i) return guid(tonumber(i)):sub(8) end)) } end
local function why(st, i) return st.rows[guid(i)].why end
-- All of a result as one text.
local function said(st)
	local out = { st.state, tostring(st.full), tostring(st.free), tostring(st.closes), tostring(st.line) }
	for _, name in ipairs({ "places", "reserve", "tentative", "absent", "apart" }) do
		out[#out + 1] = name
		for _, row in ipairs(st[name]) do
			out[#out + 1] = table.concat({ row.char, row.role, tostring(row.place), tostring(row.wait), tostring(row.why), tostring(row.after), tostring(row.moved), tostring(row.group), tostring(row.left), tostring(row.hand) }, ",")
		end
	end
	for _, r in ipairs({ "t", "h", "m", "r" }) do out[#out + 1] = r .. st.roles[r].n .. tostring(st.roles[r].max) end
	return table.concat(out, ";")
end

describe("the places", function()
	it("EVT-27, EVT-28: coming and late have one, in the order of their time; the lower character when it is the same second", function()
		local st = work(event{ m = 3 }, { sign("c", "t", 10), sign("l", "h", 30), sign("c", "m", 20), sign("c", "r", 20), sign("t", "r", 50), sign("n", "r", 50), sign("w", "r", 50) })
		eq(numbers(st.places), "2 3 4") eq(numbers(st.reserve), "1") eq(numbers(st.tentative), "5") eq(numbers(st.absent), "6 7")
		eq(st.state, "full") eq(st.full, true) eq(st.free, 0) eq(why(st, 1), "full") eq(st.rows[guid(1)].wait, 1) eq(st.rows[guid(3)].place, 2) isNil(why(st, 3))
		st = work(event{ m = "nil" }, { sign("c", "t", 10), sign("c", "t", 20) })
		eq(st.state, "open") isNil(st.free) eq(#st.places, 2) eq(st.roles.t.n, 2) isNil(st.roles.t.max)
	end)

	it("the places of a role: who finds none waits, and others behind take theirs; full when every role is", function()
		local e = event{ m = 5, r = { t = 1, h = 1 } }
		local st = work(e, { sign("c", "t", 50), sign("c", "t", 40), sign("c", "m", 30), sign("c", "h", 20), sign("l", "h", 10) })
		eq(numbers(st.places), "1 3 4") eq(numbers(st.reserve), "2 5") eq(why(st, 2), "role") eq(st.state, "open") eq(st.free, 2) eq(st.roles.h.n, 1) eq(st.roles.h.max, 1)
		st = work(event{ m = "nil", r = { t = 1, h = 1, m = 1, r = 1 } }, { sign("c", "t", 4), sign("c", "h", 3), sign("c", "m", 2), sign("c", "r", 1) })
		eq(st.state, "full", "no role has a place, with no limit for all")
	end)

	it("EVT-29: a free place goes to the first of the reserve who fits it", function()
		local e = event{ m = 3, r = { t = 1 } }
		local signs = { sign("c", "t", 50), sign("c", "m", 40), sign("c", "h", 30), sign("c", "t", 20), sign("c", "r", 10) }
		eq(numbers(work(e, signs).reserve), "4 5")
		signs[2] = sign("w", "m", 1)
		local st = work(e, signs)
		eq(numbers(st.places), "1 3 5", "the tank waits for the place of a tank") eq(numbers(st.reserve), "4") eq(why(st, 4), "role")
		signs[1] = sign("n", "t", 1)
		eq(numbers(work(e, signs).places), "3 4 5")
	end)

	it("who said Reserve waits behind who wanted a place, and has none by themselves", function()
		local st = work(event{ m = 2 }, { sign("r", "t", 60), sign("c", "t", 30), sign("c", "m", 20), sign("c", "h", 10), sign("r", "h", 50) })
		eq(numbers(st.places), "2 3") eq(numbers(st.reserve), "4 1 5") eq(why(st, 1), "answer")
		st = work(event(), { sign("r", "t", 60) })
		eq(#st.places, 0, "comes only if needed: the organiser says it") eq(st.state, "open") eq(st.free, 40)
	end)
end)

describe("closing (SPEC-30 §3.2)", function()
	it("the time: at the start, or so many hours before it, on the realm's clock", function()
		eq(GE().Closing(event(), OFFSET), START - HOUR) eq(GE().Closing(event{ x = 24 }, OFFSET), START - 25 * HOUR) eq(GE().Closing(event{ st = "c", z = NOW - 60 }, OFFSET), NOW - 60)
		local function state(e, t) return GE().State(e, false, t, t + OFFSET, OFFSET) end
		local e, start = event{ x = 2 }, START - OFFSET
		eq(state(e, start - 2 * HOUR - 1), "open") eq(state(e, start - 2 * HOUR), "closed") eq(state(e, start), "started") eq(state(e, start + 180 * 60 - 1), "started") eq(state(e, start + 180 * 60), "over")
		eq(state(event{ st = "x" }, start + DAY), "cancelled") eq(state(event{ st = "c", z = NOW }, NOW), "closed") eq(GE().State(event(), true, NOW, NOW, 0), "full")
	end)

	it("after it: at the end of the reserve with the mark, also when there is room; who had a place keeps it as late", function()
		local e = event{ m = 3, st = "c", z = NOW - 25 * 60 }
		local st = work(e, { sign("c", "t", 60), sign("l", "h", 50, { time = NOW }), sign("c", "m", 20), sign("r", "m", 40), sign("r", "h", 10), sign("n", "t", 5) })
		eq(st.state, "closed") eq(numbers(st.places), "1 2") eq(st.free, 1) eq(st.full, false)
		eq(numbers(st.reserve), "4 3 5") eq(why(st, 3), "closed") eq(st.rows[guid(3)].after, true) isNil(st.rows[guid(4)].after) eq(numbers(st.absent), "6", "EVT-15: that is always said")
		-- when a place gets free, only who was in time moves up
		st = work(with(e, { m = 1 }), { sign("w", "t", 1), sign("c", "h", 50), sign("c", "h", 40), sign("c", "m", 20) })
		eq(numbers(st.places), "2") eq(numbers(st.reserve), "3 4")
		-- opened again: by the order of their time, without the mark
		st = work(with(e, { m = 3, st = "nil", z = "nil" }), { sign("c", "t", 60), sign("c", "m", 20) })
		eq(st.state, "open") eq(numbers(st.places), "1 2") isNil(st.rows[guid(2)].after)
	end)

	it("the same second as the closing is after it", function()
		local e = event{ st = "c", z = NOW - 600 }
		local st = work(e, { sign("c", "t", 10), sign("c", "t", 10, { p = NOW - 601 }) })
		eq(numbers(st.places), "2") eq(numbers(st.reserve), "1")
	end)

	it("a cancelled event gives no place; the answers stay", function()
		local st = work(event{ st = "x" }, { sign("c", "t", 9), sign("t", "t", 9), sign("n", "t", 9) }, nil, line("1t#1"))
		eq(#st.places, 0) eq(#st.reserve, 0) eq(numbers(st.apart), "1 2") eq(why(st, 1), "cancelled") eq(numbers(st.absent), "3") eq(st.state, "cancelled")
	end)
end)

describe("what does not count", function()
	it("EVT-31: the level and the rank of the roster", function()
		local w = world{ level = { [guid(1)] = 57, [guid(2)] = 58 }, rank = { [guid(3)] = 5, [guid(4)] = 4 } }
		local st = work(event{ v = 58, k = 4, m = 2 }, { sign("c", "t", 90), sign("c", "t", 30), sign("c", "t", 80), sign("c", "t", 20), sign("n", "t", 5) }, w)
		eq(numbers(st.places), "2 4") eq(numbers(st.apart), "1 3") eq(why(st, 1), "level") eq(why(st, 3), "rank") eq(numbers(st.absent), "5")
		w.level[guid(1)] = 58
		eq(numbers(work(event{ v = 58, m = 2 }, { sign("c", "t", 90), sign("c", "t", 30) }, w).places), "1 2", "a level gained counts, at its own time")
	end)

	it("who left the guild has no place", function()
		local st = work(event{ m = 1 }, { sign("c", "t", 90), sign("c", "t", 30) }, world{ gone = { [guid(1)] = true } })
		eq(numbers(st.places), "2") eq(why(st, 1), "gone")
	end)

	it("EVT-24: one character for each player, the later one, whatever it says", function()
		local mates = { [guid(1)] = { guid(2), guid(9) }, [guid(2)] = { guid(1), guid(9) } }
		local function at(one, two) return work(event(), { one, two, sign("c", "m", 5) }, world{ mates = mates }) end
		local st = at(sign("c", "t", 30), sign("c", "h", 20))
		eq(numbers(st.places), "2 3") eq(why(st, 1), "other") eq(numbers(st.apart), "1")
		eq(numbers(at(sign("c", "t", 30, { time = NOW }), sign("c", "h", 20)).places), "1 3", "the later one is by when it was written, and keeps its own place")
		eq(numbers(at(sign("c", "t", 30), sign("n", "h", 20)).places), "3", "and also when it says not coming")
		eq(numbers(at(sign("c", "t", 20), sign("c", "h", 20)).places), "1 3", "the lower one in the same second")
		st = work(event(), { sign("c", "t", 30), sign("c", "h", 20) }, world{ mates = mates, gone = { [guid(2)] = true } })
		eq(numbers(st.places), "1", "the one that left the guild says nothing")
	end)

	it("EVT-18: after a move the sign-up counts, with a mark", function()
		local st = work(event{ s = START + DAY }, { sign("c", "t", 30), sign("c", "t", 20, { t = START + DAY }) })
		eq(numbers(st.places), "1 2") eq(st.rows[guid(1)].moved, true) isNil(st.rows[guid(2)].moved)
	end)
end)

describe("a saved line-up (EVT-30, EVT-32, EVT-38)", function()
	it("gives the places, and nobody moves up by themselves", function()
		local signs = { sign("c", "t", 60), sign("c", "h", 50), sign("l", "m", 40), sign("r", "m", 30), sign("c", "r", 20), sign("t", "r", 10), sign("w", "h", 1) }
		local st = work(event{ m = 5 }, signs, nil, line("1h#2 1t#4 2h#7 2r+#8 0m#3"))
		eq(st.line, true) eq(numbers(st.places), "2 4 7 8") eq(numbers(st.reserve), "3 1 5") eq(st.free, 1) eq(st.state, "open") eq(numbers(st.tentative), "6") eq(#st.absent, 0)
		eq(why(st, 1), "line") eq(why(st, 3), "line") eq(st.rows[guid(4)].role, "t", "the role is the line-up's") eq(st.rows[guid(4)].group, 1) eq(st.roles.t.n, 1)
		eq(st.rows[guid(7)].left, true, "no longer signed up, until the organiser moves them") isNil(st.rows[guid(2)].left)
		eq(st.rows[guid(8)].hand, true) isNil(st.rows[guid(8)].left) isNil(st.rows[guid(8)].rec)
		-- whom the line-up names and who has taken the sign-up away, or left the guild
		st = work(event(), { [3] = sign("c", "t", 5) }, world{ gone = { [guid(3)] = true, [guid(5)] = true } }, line("1t#1 1t+#2 1t#3 1t+#5"))
		eq(st.rows[guid(1)].left, true) isNil(st.rows[guid(2)].left) eq(st.rows[guid(3)].left, true) eq(st.rows[guid(5)].left, true) eq(#st.places, 4)
	end)

	it("full by the line-up; not taken in a run; an empty line-up is none", function()
		local signs = { sign("c", "t", 60), sign("c", "h", 50), sign("c", "m", 40) }
		local st = work(event{ m = 2 }, signs, nil, line("1t#1 1m#3 9h#2"))
		eq(st.state, "full") eq(numbers(st.apart), "2") eq(why(st, 2), "nottaken") eq(#st.reserve, 0)
		st = work(event{ m = 2 }, signs, nil, { p = "" })
		isNil(st.line) eq(numbers(st.places), "1 2")
	end)
end)

describe("the same data give the same view (EVT-10)", function()
	local seed
	local function rand(n) seed = seed * 16807 % 2147483647 return 1 + seed % n end   -- the same on every system
	local function pick(list) return list[rand(#list)] end
	it("200 random orders of arrival, old versions after new ones: one result, and it keeps the rules", function()
		local full, waited, apart = 0, 0, 0
		for case = 1, 8 do
			seed = case * 7919
			local e = event{ m = ({ 10, 25, 40, "nil" })[case % 4 + 1], r = case % 2 == 0 and { t = 2, h = 4, m = 8 } or "nil", x = case % 3 == 0 and 30 or "nil", v = case % 2 == 1 and 50 or "nil", k = case > 4 and 4 or "nil" }
			if case == 5 then e.st, e.z = "c", NOW - 3 * HOUR end
			local w = world()
			local versions = {}
			for i = 1, 45 do
				w.level[guid(i)], w.rank[guid(i)] = 45 + rand(15), rand(5)
				if rand(20) == 1 then w.gone[guid(i)] = true end
				if i % 9 == 0 then w.mates[guid(i)], w.mates[guid(i - 1)] = { guid(i - 1) }, { guid(i) } end
				local minute = 1 + rand(30) * 20                       -- many in the same second
				for v = 1, rand(3) do
					local a = pick{ "c", "c", "c", "c", "l", "r", "t", "n" }
					versions[#versions + 1] = { char = guid(i), rec = sign(a, pick{ "t", "h", "m", "m", "r", "r" }, minute, { time = NOW - minute * 60 + v }) }
				end
			end
			local lineup = case == 8 and line("1t#1 1h#2 1m#3 2r#4 0r#5") or nil
			local one, st
			for _ = 1, 25 do
				for i = #versions, 2, -1 do local j = rand(i) versions[i], versions[j] = versions[j], versions[i] end
				local signs = {}
				for _, v in ipairs(versions) do if not signs[v.char] or signs[v.char].time < v.rec.time then signs[v.char] = v.rec end end
				st = GE().Work(e, signs, lineup, w)
				one = one or said(st)
				eq(said(st), one, "case " .. case)
			end
			-- the rules, asked of the result itself
			local seen, roles = {}, { t = 0, h = 0, m = 0, r = 0 }
			for _, list in ipairs({ st.places, st.reserve, st.tentative, st.absent, st.apart }) do for _, row in ipairs(list) do isNil(seen[row.char]) seen[row.char] = true end end
			for _, v in ipairs(versions) do eq(seen[v.char], true, "nobody is lost") end
			for _, row in ipairs(st.places) do roles[row.role] = roles[row.role] + 1 end
			if e.m then truthy(lineup or #st.places <= e.m) end
			if not lineup then
				for i, row in ipairs(st.places) do
					truthy(row.rec.a == "c" or row.rec.a == "l") truthy(row.rec.p < st.closes) eq(row.place, i)
					local before = st.places[i - 1]
					if before then truthy(before.rec.p < row.rec.p or before.rec.p == row.rec.p and before.char < row.char) end
					truthy(not e.r or roles[row.role] <= (e.r[row.role] or 99)) truthy(not w.gone[row.char])
				end
				for _, row in ipairs(st.reserve) do
					if row.why == "full" then eq(#st.places, e.m) elseif row.why == "role" then eq(roles[row.role], e.r[row.role]) end
				end
			end
			if st.full then full = full + 1 end
			waited, apart = waited + #st.reserve, apart + #st.apart
		end
		truthy(full > 0 and waited > 0 and apart > 0, "the cases say something")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- One client with the store and the roster
---------------------------------------------------------------------------------------------------------------------
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local function setup(rank)
	return function(M)
		M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
		M.guild.Set{ name = "Accord", myRank = rank or 3, ranks = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 40, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local function realm() return A().Calendar.RealmNow() end
local function evening(days) return (math.floor(realm() / DAY) + days) * DAY + 20 * HOUR end
local function keyOf(kind, creator) return ("%s%d:%s:1"):format(kind, math.floor(evening(2) / DAY), creator) end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, no = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, no)
end
local function come(kind, creator, more) accept(with({ id = "E:" .. keyOf(kind, creator), author = creator, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(2) }, more)) return keyOf(kind, creator) end
local function said_(char, k, ago, more) accept(with({ id = "S:" .. char .. ":" .. k, author = char, a = "c", s = 1, r = "t", p = GetServerTime() - ago, t = evening(2) }, more)) end
local function names(list) local out = {} for i, row in ipairs(list) do out[i] = row.char == ME and "me" or NAME[row.char] end return table.concat(out, " ") end

describe("one client", function()
	before_boot(setup(3))

	it("the standing of an event from the records and the game's roster", function()
		eq(select(2, GE():Standing("nothing")), "missing")
		local o = come("o", OFF, { m = 2, v = 50 })
		said_(BOB, o, 300) said_(EVE, o, 200, { r = "h" }) said_(OFF, o, 100, { r = "m" })
		truthy(GE():Sign(ME, o, { a = "c", s = 1, r = "r" }))
		local st = GE():Standing(o)
		eq(names(st.places), "Eve Officer") eq(names(st.reserve), "me") eq(names(st.apart), "Bob") eq(st.rows[BOB].why, "level") eq(st.state, "full")
		accept({ id = "S:" .. EVE .. ":" .. o, author = EVE, rev = 2, time = GetServerTime() + 1, a = "w", s = 1, r = "h", t = evening(2) })
		eq(names(GE():Standing(o).places), "Officer me", "without a message to anybody")
		accept({ id = "L:" .. o, author = OFF, p = "1h" .. EVE:sub(8) .. " 0r" .. ME:sub(8) })
		st = GE():Standing(o)
		eq(names(st.places), "Eve") eq(st.rows[EVE].left, true) eq(names(st.reserve), "me Officer") eq(st.free, 1)
	end)

	it("EVT-24: two characters of one player that say of each other that they are one", function()
		local o = come("o", OFF)
		for _, pair in ipairs({ { EVE, BOB }, { BOB, EVE } }) do
			truthy(S():Accept("accounts", { id = pair[1], author = pair[1], rev = 1, time = GetServerTime() - 900, token = "TOKEN", chars = { { guid = pair[1], name = NAME[pair[1]], level = 60 }, { guid = pair[2], name = NAME[pair[2]], level = 60 } } }, { sender = NAME[pair[1]] }))
		end
		said_(EVE, o, 300, { time = GetServerTime() - 300 }) said_(BOB, o, 200)
		truthy(S():SameAccount(EVE, BOB), "the two are one player")
		local st = GE():Standing(o)
		eq(names(st.places), "Bob") eq(st.rows[EVE].why, "other")
	end)

	it("closed when full: a new coming, or another role, finds no reserve to go to; everything else is said", function()
		local o = come("o", OFF, { m = 2, r = { t = 1 }, f = true })
		said_(EVE, o, 300)
		eq(select(2, GE():Sign(ME, o, { a = "c", s = 1, r = "t" })), "full", "the place of the tank is taken")
		truthy(GE():Sign(ME, o, { a = "c", s = 1, r = "m" }))
		truthy(GE():Sign(ME, o, { a = "l", s = 1, r = "m", n = "ten minutes" }), "what keeps the place")
		eq(select(2, GE():Sign(ME, o, { a = "c", s = 1, r = "t" })), "full")
		eq(GE():Standing(o).rows[ME].role, "m", "and nothing was lost by asking")
		truthy(GE():Sign(ME, o, { a = "n", s = 1, r = "m" }))
		said_(BOB, o, 0, { r = "h" })
		eq(GE():Standing(o).state, "full")
		eq(select(2, GE():Sign(ME, o, { a = "r", s = 1, r = "m" })), "full") truthy(GE():Sign(ME, o, { a = "t", s = 1, r = "m" })) truthy(GE():Sign(ME, o, { a = "n", s = 1, r = "m" }))
	end)
end)

describe("the organiser", function()
	before_boot(setup(1))

	it("closes by hand and opens again: the moment is in the event, and a change of the text does not move it", function()
		local rec = GE():Create("o", { n = "Molten Core", c = "raid", i = 409, l = 180, s = evening(2) })
		local k = GE().Key(rec.id).key
		said_(EVE, k, 60)
		Mock.Advance(600)
		local closed = GE():Close(k, true)
		eq(closed.st, "c") eq(closed.z, GetServerTime())
		local shown = {}
		for _, l in ipairs(A().RecordState.Lines(SET, closed)) do shown[#shown + 1] = (l.label or "") .. "=" .. l.text end
		matches(table.concat(shown, "\n"), "Sign%-ups close=%d%d%d%d%-%d%d%-%d%d %d%d:%d%d", "in words in To review, as every field")
		Mock.Advance(600)
		said_(BOB, k, 0)
		Mock.Advance(600)
		eq(GE():Close(k, true).z, closed.z)
		eq(GE():Change(k, { n = "Onyxia", c = "raid", i = 249, l = 180, s = evening(2) }).z, closed.z)
		local st = GE():Standing(k)
		eq(st.state, "closed") eq(names(st.places), "Eve") eq(names(st.reserve), "Bob") eq(st.rows[BOB].after, true)
		local again = GE():Close(k, false)
		isNil(again.st) isNil(again.z)
		eq(names(GE():Standing(k).places), "Eve Bob")
		isNil(GE():Cancel(k, "").z)
		eq(GE():Standing(k).state, "cancelled")
	end)

	it("EVT-17: a move that puts the closing in the past takes nobody's place away", function()
		local f = { n = "Molten Core", c = "raid", i = 409, l = 180, s = evening(3), x = 24 }
		local k = GE().Key(GE():Create("o", f).id).key
		said_(EVE, k, 60, { t = evening(3) })
		eq(GE():Standing(k).state, "open")
		local moved = GE():Change(k, with(with({}, f), { s = math.floor(realm() / 60) * 60 + 5 * HOUR }))
		eq(moved.z, GetServerTime() + 1)
		Mock.Advance(60)
		said_(BOB, k, 0)
		local st = GE():Standing(k)
		eq(st.state, "closed") eq(names(st.places), "Eve") eq(st.rows[EVE].moved, true) eq(names(st.reserve), "Bob")
		-- and moved back, the sign-ups are open again for everybody
		isNil(GE():Change(k, f).z)
		eq(names(GE():Standing(k).places), "Eve Bob")
	end)

	it("a closing by hand without its moment, or in the future, is refused", function()
		local rec = { id = "E:" .. keyOf("o", OFF), author = OFF, rev = 1, time = GetServerTime(), n = "Molten Core", c = "raid", i = 409, l = 180, s = evening(2), st = "c" }
		eq(GE().ValidRecord(rec), false)
		for _, z in ipairs({ GetServerTime() + 900, 5, 1.5 + GetServerTime() - 60, "now" }) do rec.z = z eq(GE().ValidRecord(rec), false, tostring(z)) end
		rec.z = GetServerTime()
		eq(GE().ValidRecord(rec), true)
	end)
end)
