-- The activity numbers of the public profile (#400; SPEC-25 §3.7; SPEC-10 Q249): each character counts its own dungeon
-- runs, battlegrounds won, players killed in the open world, quests and groups with other players, in one record of
-- `gstats` written by itself (seven daily buckets and the totals, every day capped); who answers sums the guild's
-- records per account; the answer's closed shape; the size of a record; the writes are spaced.
local function A() return AzerothAccord end
local function GA() return AzerothAccord.GuildActivity end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local BOB, EVE = "Player-1-00000B0B", "Player-1-00000E0E"

local function setup(M)
	M.features = { discovery = true }
	M.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
	} }
end

describe("the record of one character (pure)", function()
	before_boot(setup)

	it("adds to today's bucket, caps a day, and moves the buckets with the days", function()
		local r = GA().New(100)
		r = GA().Add(r, "qt", 5, 100)
		eq(r.t[4], 5); eq(r.w[4], 5)
		r = GA().Add(r, "dn", 100, 100)
		eq(r.t[1], GA().CAP.dn, "a day holds at most CAP"); eq(r.w[1], GA().CAP.dn)
		r = GA().Add(r, "qt", 2, 102)
		eq(r.d, 102); eq(r.w[4], 2, "today"); eq(r.w[2 * 5 + 4], 5, "two days ago"); eq(r.t[4], 7)
		r = GA().Roll(r, 110)
		for i = 1, 35 do eq(r.w[i], 0) end
		eq(r.t[4], 7, "the totals stay")
		eq(GA().Add(r, "nope", 1, 110).t[1], r.t[1], "an unknown counter changes nothing")
	end)

	it("checks a record: its own author, the lengths, the caps, the days, and its size", function()
		local t = GetServerTime()
		local day = GA().DayOf(t)
		local f = GA().Add(GA().New(day - 3), "pk", 10, day)
		local function rec(fields, extra)
			local r = GA().Pack(fields)
			r.id, r.author, r.rev, r.time = BOB, BOB, 1, t
			for k, v in pairs(extra or {}) do r[k] = v end
			return r
		end
		local r = rec(f)
		eq(type(r.w), "string", "the buckets travel as one text")
		truthy(GA().ValidRecord(r))
		falsy(GA().ValidRecord(rec(f, { author = EVE })), "written by another character")
		falsy(GA().ValidRecord(rec(f, { w = "1,2,3" })), "35 buckets")
		falsy(GA().ValidRecord(rec(f, { t = "0,0,010,0,0" })), "canonical integers only")
		local over = GA().Unpack(r); over.w[1] = GA().CAP.dn + 1
		falsy(GA().ValidRecord(rec(over)), "over a day's cap")
		falsy(GA().ValidRecord(rec(f, { d = day + 5 })))
		falsy(GA().ValidRecord(rec(f, { name = "Bob" })), "no other field")
		-- the largest record: every counter at its cap for a long time
		local big = { s = 0, d = day, t = {}, w = {} }
		for i, k in ipairs(GA().KEYS) do big.t[i] = GA().CAP[k] * (day + 1) end
		for j = 1, 35 do big.w[j] = GA().CAP[GA().KEYS[(j - 1) % 5 + 1]] end
		truthy(GA().ValidRecord(rec(big, { rev = 99999 })))
		for i in ipairs(GA().KEYS) do big.t[i] = GA().MAX_TOTAL end   -- the longest texts a record may ever hold
		big = rec(big, { rev = 99999 })
		local size = A().Config.EstimateSize(big)
		T.log(("gstats: the largest record is %d B"):format(size))
		truthy(size <= GA().BYTES, size)
	end)

	it("sums the guild per account, only members of the roster, and lets out the closed shape", function()
		local mk = function(guid, add)
			local r = GA().New(95)
			for k, n in pairs(add) do r = GA().Add(r, k, n, 100) end
			return r
		end
		local records = { [BOB] = GA().Pack(mk(BOB, { dn = 2, qt = 10 })), [EVE] = GA().Pack(mk(EVE, { bg = 1 })),
			["Player-1-GONE"] = GA().Pack(mk(EVE, { dn = 9 })) }
		local gs = GA().Sum(records, 103, function(g) return g ~= "Player-1-GONE" end,
			function(g) return g == BOB and "acc1" or "acc2" end)
		deepEq(gs.w, { 2, 1, 0, 10, 0 }); deepEq(gs.t, { 2, 1, 0, 10, 0 }); eq(gs.n, 2); eq(gs.s, 95)
		local week = GA().Sum(records, 103, nil, nil)
		deepEq(week.w, { 11, 1, 0, 10, 0 }, "the gone character counts without a roster check")
		deepEq(GA().Sum(records, 108, function(g) return g ~= "Player-1-GONE" end).w, { 0, 0, 0, 0, 0 }, "a week later: totals only")
		isNil(GA().Sum({}, 100))
		deepEq(GA().ForAnswer(gs), gs)
		isNil(GA().ForAnswer({ w = { 1, 2 }, t = { 1, 2, 3, 4, 5 }, n = 1, s = 1 }))
		isNil(GA().ForAnswer({ w = { 1, 2, 3, 4, 5 }, t = { 1, 2, 3, 4, 5 }, n = 0, s = 1 }), "nobody counted")
		local extra = GA().ForAnswer({ w = { 1, 2, 3, 4, 5 }, t = { 1, 2, 3, 4, 5 }, n = 1, s = 1, name = "Bob" })
		isNil(extra.name, "only the closed list")
	end)
end)

describe("this character's counts", function()
	before_boot(setup)

	it("counts quests, dungeon runs once a visit, battlegrounds won and groups with other players, then writes", function()
		Mock.Fire("QUEST_TURNED_IN", 100, 0, 0)
		Mock.Fire("QUEST_TURNED_IN", 101, 0, 0)
		isNil(S():Get("gstats", ME), "the first write waits WRITE_EVERY")
		Mock.world.inInstance, Mock.world.instanceType = true, "party"
		Mock.Fire("ENCOUNTER_END", 600, "Boss", 1, 5, 1, {})
		Mock.Fire("ENCOUNTER_END", 601, "Boss", 1, 5, 1, {})
		Mock.Fire("ENCOUNTER_END", 602, "Boss", 1, 5, 0, {})
		Mock.world.inInstance, Mock.world.instanceType = false, nil
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		Mock.world.inInstance, Mock.world.instanceType = true, "party"
		Mock.Fire("ENCOUNTER_END", 603, "Boss", 1, 5, 1, {})
		Mock.group.Set{ raid = false, members = { { name = "Bob", guid = BOB, inGuild = true },
			{ name = "Stranger", guid = "Player-1-00000555", inGuild = false } } }
		Mock.Fire("GROUP_ROSTER_UPDATE")
		Mock.Fire("GROUP_ROSTER_UPDATE")
		local p = GA().state().pending
		eq(p.t[4], 2, "two quests"); eq(p.t[1], 2, "two runs: one per visit"); eq(p.t[5], 1, "one group")
		Mock.Advance(GA().WRITE_EVERY + 1)
		Mock.Fire("QUEST_TURNED_IN", 102, 0, 0)
		local rec = S():Get("gstats", ME)
		notNil(rec, "written after WRITE_EVERY")
		eq(GA().Unpack(rec).t[4], 3)
		truthy(GA().ValidRecord(rec))
		-- the guild's numbers for an answer
		GA():Invalidate()
		local gs = GA():Current()
		eq(gs.n, 1); eq(gs.w[4], 3)
		-- What I share lists the counts, numbers only
		local row
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "gstats" then row = r end end
		notNil(row, "a row in What I share")
		contains(row.lines[1], "Quests completed 3")
		eq(#Mock.errors, 0)
	end)

end)
