-- CoPlay (M2.6; SPEC-07 §3.1 SOC-01..03, ADR 0008): one minute every 60 s to every pair of guild members in the group,
-- per realm day, published hourly in chunks, kept 90 days. No view: only /accord debug counts. The minutes that count are
-- what a second account confirms (SPEC-33).
local function A() return AzerothAccord end
local function P() return AzerothAccord.CoPlay end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local function g(i) return ("Player-1-%08X"):format(0x7000 + i) end

local function guild(n)
	local list = {}
	for i = 1, n or 6 do list[i] = { name = "G" .. i, level = 60, class = "MAGE", rank = 3, guid = g(i) } end
	list[#list + 1] = { name = "Officer", rank = 1, guid = "Player-1-000000FF" }
	Mock.guild.Set{ name = "Accord", myRank = 3, members = list }
end

-- the other members of the party: guild members G<i> (inGuild) and strangers
local function party(guildIds, strangers, raid)
	local members = {}
	for _, i in ipairs(guildIds) do members[#members + 1] = { name = "G" .. i, guid = g(i), inGuild = true } end
	for i = 1, strangers or 0 do members[#members + 1] = { name = "Stranger" .. i, guid = "Player-9-" .. ("%08X"):format(i), inGuild = false } end
	Mock.group.Set{ raid = raid, members = members }
end

local function day() return A().Compat.ServerDay() end

local function minutes(a, b)
	local d = P().state.days[day()]
	return d and d.pairs[P().PairKey(a, b)] or 0
end

local function pairCount()
	local n = 0
	for _ in pairs(P().state.days[day()].pairs) do n = n + 1 end
	return n
end

describe("SOC-01: the count", function()
	before_boot(function() guild() end)

	it("adds a minute to every pair of the guild members in the group, the player included", function()
		party({ 1, 2 })
		eq(P():Tick(), 3)
		eq(minutes(ME, g(1)), 1); eq(minutes(ME, g(2)), 1); eq(minutes(g(1), g(2)), 1)
		P():Tick()
		eq(minutes(g(1), g(2)), 2)
		eq(pairCount(), 3)
	end)

	it("writes the pair with the two GUIDs in order", function()
		eq(P().PairKey("b", "a"), "a:b")
		eq(P().PairKey("a", "b"), "a:b")
	end)

	it("leaves out members who are not in the guild, and counts nothing for a group of strangers", function()
		party({ 1 }, 2)
		eq(P():Tick(), 1)
		eq(minutes(ME, g(1)), 1)
		party({}, 3)
		eq(P():Tick(), 0)
	end)

	it("counts nothing alone, or without a guild", function()
		Mock.group.Leave()
		eq(P():Tick(), 0)
		party({ 1 })
		Mock.guild.Leave()
		eq(P():Tick(), 0)
	end)

	it("counts in a raid, and inside instances (SOC-02)", function()
		party({ 1, 2, 3, 4 }, 3, true)
		eq(P():Tick(), 10)
		Mock.group.secretGUIDs = false
		eq(pairCount(), 10)
	end)

	it("does not guess when GUIDs and names are hidden (secret values in an instance)", function()
		party({ 1, 2 })
		Mock.group.secretGUIDs = true
		eq(P():Tick(), 0, "only the player is known")
		eq(P().state.unreadable, 2)
		Mock.group.secretGUIDs = false
		P():Tick()
		eq(P().state.unreadable, 2)
	end)

	it("identifies a member with a hidden GUID by name, through the guild roster", function()
		A().Compat.Group.Members = function()
			return { { name = "G1-TestRealm", guid = nil, inGuild = nil }, { name = "G2", guid = g(2), inGuild = nil }, { name = "Nobody", guid = nil, inGuild = nil } }
		end
		Mock.group.Set{ members = { { name = "x", guid = "Player-1-1" } } }
		eq(P():Tick(), 3)
		eq(minutes(ME, g(1)), 1)
		eq(P().state.unreadable, 1, "Nobody is in no roster")
	end)

	it("falls back to the roster when UnitIsInMyGuild is missing", function()
		UnitIsInMyGuild = nil
		party({ 1, 2 }, 1)
		eq(P():Tick(), 3)
	end)

	it("a pair cannot have more than a day of minutes", function()
		party({ 1 })
		P():Tick()
		P().state.days[day()].pairs[P().PairKey(ME, g(1))] = P().MAX_MINUTES
		eq(P():Tick(), 0)
		eq(minutes(ME, g(1)), P().MAX_MINUTES)
	end)

	it("tells the groupGUIDs capability that guild members can be told apart in a group", function()
		eq(A().Compat:Feature("groupGUIDs"), "unknown")
		party({ 1 })
		P():Tick()
		eq(A().Compat:Feature("groupGUIDs"), "available")
	end)

	it("counts by itself every 60 seconds once started", function()
		P().AUTO = true
		party({ 1 })
		truthy(P():Start())
		falsy(P():Start())
		Mock.Advance(59)
		eq(P().state.ticks, 0)
		Mock.Advance(2)
		eq(P().state.ticks, 1)
		Mock.Advance(120)
		eq(P().state.ticks, 3)
		eq(minutes(ME, g(1)), 3)
		P():Stop()
		Mock.Advance(300)
		eq(P().state.ticks, 3)
	end)
end)

describe("SOC-03: publishing", function()
	before_boot(function() guild(45) end)

	local function ids(prefix)
		local out = {}
		for id in pairs(S():Records("coplay")) do out[#out + 1] = id end
		table.sort(out)
		return out
	end

	it("writes the own record of the day with the observer, the day and the pairs; nothing before a publication", function()
		party({ 1, 2 })
		P():Tick()
		eq(#ids(), 0)
		eq(P():Publish(), 1)
		local rec = S():Get("coplay", ("%s:%d:1"):format(ME, day()))
		eq(rec.author, ME); eq(rec.observer, ME); eq(rec.day, day())
		eq(rec.pairs[P().PairKey(ME, g(1))], 1)
		eq(rec.rev, 1)
	end)

	it("rewrites only what changed", function()
		party({ 1 })
		P():Tick()
		P():Publish()
		eq(P():Publish(), 0)
		P():Tick()
		eq(P():Publish(), 1)
		eq(S():Get("coplay", ("%s:%d:1"):format(ME, day())).rev, 2)
	end)

	it("publishes hourly while counting, at logout and when the day changes", function()
		P().AUTO = true
		party({ 1 })
		P():Start()
		Mock.Advance(59 * 60)
		eq(#ids(), 0, "not before the hour")
		Mock.Advance(2 * 60)
		eq(#ids(), 1)
		local first = S():Get("coplay", ids()[1]).pairs[P().PairKey(ME, g(1))]
		Mock.Advance(10 * 60)
		Mock.Fire("PLAYER_LOGOUT")
		truthy(S():Get("coplay", ids()[1]).pairs[P().PairKey(ME, g(1))] > first)
		-- the next day: yesterday's last minutes go out at the first count
		P():Stop()
		local yesterday = day()
		P():Tick()
		Mock.SetServerTime(GetServerTime() + 86400)
		P():Tick()
		notNil(S():Get("coplay", ("%s:%d:1"):format(ME, yesterday)))
		eq(day() ~= yesterday, true)
		eq(P().state.days[yesterday].dirty, false)
	end)

	it("splits a big raid into chunks that fit, each with a pair of the observer (NET-13)", function()
		local members = {}
		for i = 1, 39 do members[i] = i end
		party(members, 0, true)
		eq(P():Tick(), 780)
		eq(P():Publish(), 8)
		local seen, total = {}, 0
		for _, id in ipairs(ids()) do
			local rec = S():Get("coplay", id)
			local n, mine = 0, false
			for key in pairs(rec.pairs) do
				n = n + 1
				if key:find(ME, 1, true) then mine = true end
				seen[key] = (seen[key] or 0) + 1
			end
			truthy(n <= P().CHUNK_PAIRS, id .. " has " .. n)
			truthy(mine, id .. " has no pair of the observer")
			truthy(A().Config.EstimateSize(rec) <= S().SETS.coplay.maxBytes, id .. " is too big")
			total = total + n
		end
		eq(total, 780)
		for _, c in pairs(seen) do eq(c, 1) end
		-- a second observer's client accepts every chunk
		for _, id in ipairs(ids()) do
			local _, why = S():Accept("coplay", S().Copy(S():Get("coplay", id)), { sender = "Testchar" })
			falsy(why == "observer", id .. " refused as an observation")
		end
	end)

	it("continues after a /reload from what was published", function()
		party({ 1 })
		for _ = 1, 5 do P():Tick() end
		P():Publish()
		Mock.Reload()
		party({ 1 })
		P():Tick()
		eq(minutes(ME, g(1)), 6)
	end)

	it("is not published without a guild", function()
		party({ 1 })
		P():Tick()
		Mock.guild.Leave()
		eq(P():Publish(), 0)
	end)

	it("keeps the records for 90 days", function()
		party({ 1 })
		P():Tick()
		P():Publish()
		Mock.SetServerTime(GetServerTime() + 91 * 86400)
		eq(S():Prune() >= 1, true)
		eq(#ids(), 0)
	end)

	it("reports itself in /accord debug, counts only", function()
		party({ 1 })
		P():Tick()
		local text = table.concat(P():DebugLines(), "\n")
		matches(text, "1 count%(s%), 1 with guild members, 1 pair%(s%) today")
		falsy(text:find("G1", 1, true)); falsy(text:find(ME, 1, true))
	end)
end)

describe("ADR 0008 and 0059: observers are never summed; what a second one confirms counts", function()
	before_boot(function() guild() end)

	it("two observers of the same group give what both saw, not the sum", function()
		local key = P().PairKey(g(1), g(2))
		local function obs(observer, name, minutesSeen)
			return S():Accept("coplay", { id = observer .. ":" .. day() .. ":1", author = observer, observer = observer, rev = 1, time = GetServerTime(),
				day = day(), pairs = { [key] = minutesSeen } }, { sender = name })   -- both observers are in the pair
		end
		truthy(obs(g(1), "G1", 30))
		truthy(obs(g(2), "G2", 45))
		eq(P():Merged(day())[key], 30)
		-- the player's own observation of the same pair is a third witness: the second highest stays
		S():Records("coplay")[ME .. ":" .. day() .. ":1"] = { id = ME .. ":" .. day() .. ":1", author = ME, observer = ME, rev = 1,
			time = GetServerTime(), day = day(), pairs = { [key] = 20, [P().PairKey(ME, g(1))] = 3 } }
		eq(P():Merged(day())[key], 30)
		-- G1 wrote a record that day and did not see ME with them: ME alone says it, so nothing counts
		isNil(P():Merged(day())[P().PairKey(ME, g(1))])
	end)

	it("an observer who was not in the pair is refused", function()
		local key = P().PairKey(g(1), g(2))
		local ok, why = S():Accept("coplay", { id = g(3) .. ":" .. day() .. ":1", author = g(3), observer = g(3), rev = 1, time = GetServerTime(),
			day = day(), pairs = { [key] = 99 } }, { sender = "G3" })
		falsy(ok); eq(why, "observer")
	end)
end)

describe("three clients in one group (simulator)", function()
	it("each records the same minutes; every client merges them to one count, not three", function()
		local sim = Sim.new{ clients = 4, seed = 41, latency = { 0.05, 0.3 }, coplay = true }
		for i = 1, 3 do
			local c = sim:client(i)
			local others = {}
			for j = 1, 3 do
				if j ~= i then others[#others + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), inGuild = true } end
			end
			c.Mock.group.Set{ members = others }
		end
		sim:advance(10 * 60 + 5)
		for i = 1, 3 do sim:client(i).world.E.AzerothAccord.CoPlay:Publish() end
		sim:advance(30)
		local observer = sim:client(4):addon()
		local day = observer.Compat.ServerDay()
		local merged = observer.CoPlay:Merged(day)
		local key = observer.CoPlay.PairKey(Sim.guidOf(1), Sim.guidOf(2))
		eq(merged[key], 10, "ten minutes, not thirty")
		eq(observer.Store:Count("coplay"), 3, "three observers' records")
		eq(observer.Store.stats.rejected, 0)
		local count = 0
		for _ in pairs(merged) do count = count + 1 end
		eq(count, 3)
	end)
end)

describe("review DAT-02: the owner rule of a received co-play record", function()
	before_boot(function() guild() end)

	local function rec(fields)
		local d = day()
		local r = { id = g(1) .. ":" .. d .. ":1", author = g(1), observer = g(1), rev = 1, time = GetServerTime(), day = d,
			pairs = { [P().PairKey(g(1), g(2))] = 30, [P().PairKey(g(2), g(3))] = 30 } }
		for k, v in pairs(fields or {}) do r[k] = v end
		return r
	end
	local function accept(r) return S():Accept("coplay", r, { sender = "G1" }) end

	it("accepts what the addon writes, with or without the chunk number", function()
		truthy(accept(rec()))
		truthy(accept(rec{ id = g(1) .. ":" .. day() }))
	end)

	it("refuses keys that are not two GUIDs in order, minutes without a ceiling, a bad id or a day to come", function()
		local mine = P().PairKey(g(1), g(2))
		local cases = {
			{ pairs = { [mine] = 30, [1] = 5 } },
			{ pairs = { [mine] = 30, [g(1) .. ":x"] = 5 } },
			{ pairs = { [g(2) .. ":" .. g(1)] = 30 } },
			{ pairs = { [mine] = 1441 } },
			{ pairs = { [mine] = 2.5 } },
			{ pairs = { [mine] = 0 } },
			{ id = g(1) .. ":" .. day() .. ":999999" },
			{ id = g(1) .. ":" .. day() .. ":" },
			{ id = g(1) .. ":20200101:1" },
			{ day = 29991231, id = g(1) .. ":29991231:1" },
		}
		for i, c in ipairs(cases) do eq(select(2, accept(rec(c))), "owner", "case " .. i) end
	end)
end)

describe("SPEC-33: how many players saw each minute, and what counts", function()
	before_boot(function() guild() end)

	local A1, A2, B1, C1, D1 = g(1), g(2), g(3), g(4), g(5)
	local TODAY, FROM = 20261227, 20261128
	local ACCOUNT = { [A2] = A1 }   -- A1 and A2 are one account
	local function accountOf(guid) return ACCOUNT[guid] or guid end

	local function obs(author, minutesSeen, pair, d)
		return { id = author .. ":" .. (d or TODAY) .. ":1", author = author, observer = author, day = d or TODAY,
			pairs = { [pair or P().PairKey(A1, B1)] = minutesSeen } }
	end

	local function uses(...)
		local set = {}
		for _, a in ipairs({ ... }) do set[a] = true end
		return function(account) return set[account] == true end
	end

	local function run(records, users, skip)
		return P().Witnessed(records, accountOf, users, FROM, nil, nil, skip)
	end

	local function counted(records, users, only)
		return P().Counted(records, accountOf, users, FROM, nil, nil, nil, only)
	end

	-- the pair A1-B1 today: the highest value, what a second witness saw, whether the rest is seen by one player, and
	-- the minutes that count
	local function pair(records, users)
		local days = run(records, users)
		local d, key = days[TODAY], P().PairKey(A1, B1)
		local high, confirmed, byOne = d.high[key], d.confirmed[key] or 0, d.byOne[key] == true
		return high, confirmed, byOne, counted(records, users)[TODAY][key] or 0
	end

	it("classifies every case of the two-player table", function()
		local cases = {
			{ name = "both, a little apart", records = { obs(A1, 120), obs(B1, 118) }, high = 120, confirmed = 118, byOne = false, kept = 118 },
			{ name = "the second player saw much less", records = { obs(A1, 600), obs(B1, 20) }, high = 600, confirmed = 20, byOne = false, kept = 20 },
			{ name = "the second player uses Accord and saw nothing", records = { obs(A1, 600) }, users = uses(B1), high = 600, confirmed = 0, byOne = false, kept = 0 },
			{ name = "the second player has no Accord", records = { obs(A1, 120) }, high = 120, confirmed = 0, byOne = true, kept = 120 },
			{ name = "a third player came late", records = { obs(A1, 120), obs(C1, 30) }, high = 120, confirmed = 30, byOne = true, kept = 120 },
			{ name = "a third player, the second silent with Accord", records = { obs(A1, 600), obs(C1, 20) }, users = uses(B1), high = 600, confirmed = 20, byOne = false, kept = 20 },
			{ name = "both give the same", records = { obs(A1, 600), obs(B1, 600) }, high = 600, confirmed = 600, byOne = false, kept = 600 },
		}
		for _, c in ipairs(cases) do
			local high, confirmed, byOne, kept = pair(c.records, c.users)
			eq(high, c.high, c.name); eq(confirmed, c.confirmed, c.name); eq(byOne, c.byOne, c.name); eq(kept, c.kept, c.name)
		end
	end)

	it("adds the minutes of every pair and day into the three totals", function()
		local _, t = run({ obs(A1, 600), obs(C1, 30), obs(A1, 50, nil, TODAY - 1) }, uses(B1))
		eq(t.all, 650); eq(t.confirmed, 30); eq(t.one, 0); eq(t.unconfirmed, 620)
		local _, u = run({ obs(A1, 120), obs(C1, 30) })
		eq(u.all, 120); eq(u.confirmed, 30); eq(u.one, 90); eq(u.unconfirmed, 0)
	end)

	it("tells the readers how much of what counts was seen by one player", function()
		local key = P().PairKey(A1, B1)
		local days, one = counted({ obs(A1, 120), obs(C1, 30) })
		eq(days[TODAY][key], 120); eq(one[TODAY][key], 90)
		days, one = counted({ obs(A1, 120), obs(B1, 118) })
		eq(days[TODAY][key], 118); isNil((one[TODAY] or {})[key])
	end)

	it("takes the characters of one account as one witness", function()
		local high, confirmed, byOne = pair({ obs(A1, 100), obs(A2, 90) })
		eq(high, 100); eq(confirmed, 0); eq(byOne, true)
		-- the same record order the other way, and a second account after both
		eq(select(2, pair({ obs(A2, 90), obs(A1, 100), obs(B1, 40) })), 40)
	end)

	it("leaves a pair of one account out of the totals", function()
		local _, t = run({ obs(B1, 60, P().PairKey(A1, A2)) })
		eq(t.all, 0); eq(t.unconfirmed, 0)
	end)

	it("an account uses Accord from the day of its oldest record held, not before", function()
		local other = P().PairKey(B1, C1)
		eq(select(4, pair({ obs(A1, 100) })), 100)
		-- it wrote before that day, or that day: silent about this pair, so one player's word does not count
		eq(select(4, pair({ obs(A1, 100), obs(B1, 5, other, TODAY - 3) })), 0)
		eq(select(4, pair({ obs(A1, 100), obs(B1, 5, other, TODAY) })), 0)
		-- its oldest record is older than the days read: still found
		eq(select(4, pair({ obs(A1, 100), obs(B1, 5, other, FROM - 1) })), 0)
		-- its first record is later than the minutes: nobody could contradict them then
		local d = TODAY - 3
		local days = counted({ obs(A1, 100, nil, d), obs(B1, 5, other, TODAY) })
		eq(days[d][P().PairKey(A1, B1)], 100)
		-- no record of that day is asked: a friend who was offline cannot be claimed
		eq(select(4, pair({ obs(A1, 100), obs(B1, 5, other, TODAY - 20) })), 0)
	end)

	it("the census counts only for an account that never wrote a record", function()
		local other = P().PairKey(B1, C1)
		eq(select(4, pair({ obs(A1, 100) }, uses(B1))), 0)
		local d = TODAY - 3
		eq(counted({ obs(A1, 100, nil, d), obs(B1, 5, other, TODAY) }, uses(B1))[d][P().PairKey(A1, B1)], 100,
			"it wrote its first record later: the census of now says nothing about that day")
		eq(counted({ obs(A1, 100, nil, d) }, uses(B1))[d][P().PairKey(A1, B1)], nil)
	end)

	it("gives only the pairs asked, and every day with a record", function()
		local key = P().PairKey(A1, B1)
		local days = counted({ obs(A1, 100), obs(B1, 80), obs(A1, 40, P().PairKey(A1, C1), TODAY - 1) }, nil,
			function(a, b) return a == B1 or b == B1 end)
		deepEq(days, { [TODAY] = { [key] = 80 }, [TODAY - 1] = {} })
		-- the pairs left out change nothing of who uses Accord
		eq(counted({ obs(A1, 100), obs(B1, 5, P().PairKey(B1, C1)) }, nil, function(a) return a == A1 end)[TODAY][key], nil)
	end)

	local function permutations(list)
		local out = {}
		local function go(k)
			if k > #list then
				local copy = {}
				for i = 1, #list do copy[i] = list[i] end
				out[#out + 1] = copy
				return
			end
			for i = k, #list do
				list[k], list[i] = list[i], list[k]
				go(k + 1)
				list[k], list[i] = list[i], list[k]
			end
		end
		go(1)
		return out
	end

	it("gives the same answer in every order of the records, ties included", function()
		local key = P().PairKey(A1, B1)
		for _, records in ipairs({
			{ obs(A1, 600), obs(C1, 600), obs(D1, 20), obs(A2, 30) },   -- two witnesses with the highest value
			{ obs(A1, 600), obs(A2, 700), obs(C1, 600), obs(D1, 650) },
			{ obs(A1, 20), obs(C1, 20), obs(D1, 600), obs(A2, 10) },
		}) do
			local want, wantTotals = run(records, uses(B1))
			local wantCounted = counted(records, uses(B1))
			for _, order in ipairs(permutations(records)) do
				local days, totals = run(order, uses(B1))
				deepEq(days, want); deepEq(totals, wantTotals)
				deepEq(counted(order, uses(B1)), wantCounted)
			end
		end
		local high, confirmed, byOne = pair({ obs(A1, 600), obs(C1, 600) }, uses(B1))
		eq(high, 600); eq(confirmed, 600); eq(byOne, false)
		truthy(run({ obs(A1, 600), obs(C1, 600) })[TODAY].confirmed[key] == 600)
	end)

	it("leaves out what skip erases, from the days and from the totals", function()
		local days, t = run({ obs(A1, 100), obs(B1, 80), obs(C1, 40, P().PairKey(A1, C1)) }, nil,
			function(guid, d) return guid == B1 and d == TODAY end)
		eq(days[TODAY].high[P().PairKey(A1, B1)], nil)
		eq(days[TODAY].confirmed[P().PairKey(A1, B1)], nil)
		eq(t.all, 40)
	end)

	it("reads only the days asked, caps a day at 1440 and passes over what is not a pair of minutes", function()
		local odd = obs(A1, 2000)
		odd.pairs[1], odd.pairs["x"], odd.pairs[P().PairKey(A1, C1)] = 5, 5, 0
		local days, t = P().Witnessed({ odd, obs(A1, 30, nil, TODAY - 1), obs(A1, 7, nil, FROM - 1), { pairs = {} }, "x" },
			accountOf, nil, FROM, TODAY - 1)
		eq(days[TODAY], nil); eq(days[FROM - 1], nil); eq(t.all, 30)
		eq(run({ odd })[TODAY].high[P().PairKey(A1, B1)], 1440)
		eq(select(2, run({ odd })).all, 1440)
	end)

	it("runs in steps and gets to the same answer", function()
		local records = {}
		for i = 1, 30 do records[i] = obs(i % 2 == 0 and A1 or C1, i, P().PairKey(g(10 + i), g(50 + i)), TODAY - (i % 5)) end
		local want, wantTotals = run(records)
		local step = P().STEP_PAIRS
		P().STEP_PAIRS = 5
		local yields = 0
		local co = coroutine.create(function() return P().Witnessed(records, accountOf, nil, FROM, nil, coroutine.yield) end)
		local ok, days, totals = coroutine.resume(co)
		while ok and coroutine.status(co) ~= "dead" do
			yields = yields + 1
			records[#records + 1] = obs(A1, 999)   -- a record that arrives between two frames is not read
			ok, days, totals = coroutine.resume(co)
		end
		P().STEP_PAIRS = step
		truthy(ok, tostring(days)); truthy(yields > 3, yields)
		deepEq(days, want); deepEq(totals, wantTotals)
	end)

	it("takes from the census the accounts whose list is there and not expired", function()
		local now = GetServerTime()
		local function census(id, age, extra)
			local rec = { id = id, author = id, time = now - age * 86400, l = { { "AzerothAccord" } } }
			for k, v in pairs(extra or {}) do rec[k] = v end
			return rec
		end
		local removed = census(D1, 1, { del = true })
		removed.l = nil
		local users = P().CensusUsers({ census(A2, 1), census(B1, 59), census(C1, 61), removed }, accountOf, now)
		eq(users(A1), true, "the account of A2"); eq(users(B1), true); eq(users(C1), false); eq(users(D1), false)
		eq(select(3, pair({ obs(A1, 100) }, P().CensusUsers({ census(B1, 61) }, accountOf, now))), true)
		eq(select(3, pair({ obs(A1, 100) }, P().CensusUsers({ census(B1, 1) }, accountOf, now))), false)
	end)

	it("gives every reader the same minutes: the index, the merge, the group time and Played with", function()
		local seed = 37   -- its own numbers: the game has no randomseed
		local function random(lo, hi)
			seed = (seed * 16807) % 2147483647
			return lo + seed % (hi - lo + 1)
		end
		local records, list = {}, {}
		local people = { A1, B1, C1, D1, g(6) }
		for n = 1, 60 do
			local author, d = people[random(1, #people)], A().Social.AddDays(day(), -random(0, 40))
			local r = { id = author .. ":" .. d .. ":" .. n, author = author, observer = author, day = d, pairs = {} }
			for _ = 1, 4 do
				local i, j = random(1, #people), random(1, #people)
				if i ~= j then r.pairs[P().PairKey(people[i], people[j])] = random(1, 300) end
			end
			records[r.id], list[#list + 1] = r, r
		end
		local cutoff = A().Social.CutoffDay(day())
		local function itself(guid) return guid end
		local days = P().Counted(records, itself, nil, cutoff)
		local graph, held = {}, S().Records
		S().Records = function(_, set) return set == "coplay" and records or {} end
		local less = false
		for d, x in pairs(days) do
			deepEq(P():Merged(d), x)
			for key, m in pairs(x) do
				less = less or m < P().Witnessed(records, itself, nil, cutoff)[d].high[key]
				local a, b = key:match("^([^:]+):([^:]+)$")
				graph[a], graph[b] = graph[a] or {}, graph[b] or {}
				graph[a][b] = (graph[a][b] or 0) + m
				graph[b][a] = (graph[b][a] or 0) + m
			end
		end
		S().Records = held
		truthy(less, "the case has minutes that do not count")
		deepEq(A().Social.Build(list, itself, cutoff).graph, graph)
		local minutes = A().SecurityCross.GroupIndex(records, itself, cutoff, day())
		local played = A().Partners.Collect(records, { [A1] = true })
		for d in pairs(days) do
			for other, m in pairs(graph[A1] or {}) do
				local x = days[d][P().PairKey(A1, other)]
				eq(played[other] and played[other][d] and played[other][d][A1], x)
			end
		end
		for who, row in pairs(graph) do
			local total = 0
			for _, m in pairs(row) do total = total + m end
			eq(minutes[who], total)
		end
		for other, byDay in pairs(played) do
			local total = 0
			for d, byOwn in pairs(byDay) do
				if d >= cutoff then total = total + byOwn[A1] end
			end
			eq(total, graph[A1][other] or 0)
		end
	end)

	it("one false record moves neither the social index nor the group time of the security score", function()
		local d, yesterday = day(), A().Social.AddDays(day(), -1)
		local honest = {
			obs(A1, 400, P().PairKey(A1, C1), d), obs(C1, 400, P().PairKey(A1, C1), d),
			obs(B1, 400, P().PairKey(B1, C1), yesterday), obs(C1, 400, P().PairKey(B1, C1), yesterday),
			obs(D1, 300, P().PairKey(D1, C1), d), obs(C1, 300, P().PairKey(D1, C1), d),
		}
		local cutoff = A().Social.CutoffDay(d)
		local function itself(guid) return guid end
		local index = A().Social.Build(honest, itself, cutoff)
		local minutes = A().SecurityCross.GroupIndex(honest, itself, cutoff, d)
		for name, false_ in pairs({
			["with a player who was offline that day"] = obs(A1, 1440, P().PairKey(A1, B1), d),
			["more than the other player saw"] = obs(A1, 1440, P().PairKey(A1, C1), d),
		}) do
			local list = { false_ }
			for _, r in ipairs(honest) do list[#list + 1] = r end
			local after = A().Social.Build(list, itself, cutoff)
			deepEq(after.graph, index.graph, name)
			deepEq(after.accounts, index.accounts, name)
			deepEq(A().SecurityCross.GroupIndex(list, itself, cutoff, d), minutes, name)
		end
	end)

	it("works the results out again when the census changes what counts", function()
		local d, key = day(), P().PairKey(A1, B1)
		local records = S():Records("coplay")
		records["x"] = { id = "x", author = A1, rev = 1, time = GetServerTime(), day = d, observer = A1, pairs = { [key] = 400 } }
		A().Social:ComputeNow()
		A().Partners.state.stale = false
		eq(A().Social:MinutesBetween(A1, B1), 400)
		eq(A().SecurityCross:GroupMinutes(A1, d, d), 400)
		eq(P():Merged(d)[key], 400)
		S():Records("addons")[B1] = { id = B1, author = B1, rev = 1, time = GetServerTime(), l = { { "AzerothAccord" } } }
		A().Bus:Emit("STORE_CHANGED", "addons", B1, "remote")
		truthy(A().Social.state.stale, "the index")
		truthy(A().Partners.state.stale, "Played with")
		A().Social:ComputeNow()
		eq(A().Social:MinutesBetween(A1, B1), 0)
		eq(A().SecurityCross:GroupMinutes(A1, d, d), 0, "the group time is read again")
		isNil(P():Merged(d)[key])
	end)

	it("has in the demo every minute confirmed by a second player", function()
		local data = A().DemoData.Build(GetServerTime())
		local function itself(guid) return guid end
		local _, t = P().Witnessed(data.sets.coplay, itself, nil, 19700101)
		truthy(t.all > 0)
		eq(t.confirmed, t.all)
	end)

	it("counts in /accord debug only when it is asked for, in numbers", function()
		local calls, real = 0, P().Witnessed
		P().Witnessed = function(...) calls = calls + 1 return real(...) end
		party({ 1, 2 })
		for _ = 1, 10 do P():Tick() end
		P():Publish()
		Mock.Advance(3600)
		eq(calls, 0, "never in the background")
		S():Records("addons")[g(1)] = { id = g(1), author = g(1), rev = 1, time = GetServerTime(), l = { { "AzerothAccord" } } }
		local text = table.concat(P():DebugLines(), "\n")
		eq(calls, 1)
		P().Witnessed = real
		-- three pairs of ten minutes: ME-G1 (G1 uses Accord: not confirmed), ME-G2 (seen by one player), G1-G2 (G1 again)
		matches(text, "minutes of pairs in the last 30 days: 30")
		matches(text, "confirmed by a second player 0, seen by one player 10, not confirmed 20 %(66%.7%% of all%)")
		falsy(text:find("G1", 1, true)); falsy(text:find(ME, 1, true)); falsy(text:find("Player-", 1, true))
		Mock.world.inCombat = true
		P().Witnessed = function() error("counted in combat") end
		text = table.concat(P():DebugLines(), "\n")
		matches(text, "who saw each minute: not counted in combat")
		falsy(text:find("minutes of pairs", 1, true))
		P().Witnessed = real
		Mock.world.inCombat = false
		Mock.guild.Leave()
		falsy(table.concat(P():DebugLines(), "\n"):find("minutes of pairs", 1, true))
	end)
end)
