-- The guild security's observation (M21.2; SPEC-26 §3, §4, ADR 0037): sessions from a mock roster with and without the
-- system lines, cut sessions and the histogram, the zone classes from the client's mock names, the levels per online hour by
-- band, the guild chat count without its text, the ISO week in UTC, the fold into the lifetime totals, the byte budget after
-- a year of mock weeks, and a member's client that stores nothing.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function Z() return AzerothAccord.SecurityZones end

local ME = "Player-1-0000A001"
local SPY, RAIDER, CASUAL, FRIEND = "Player-1-00005001", "Player-1-00005002", "Player-1-00005003", "Player-1-00005004"
local DAY, MONDAY = 86400, 1795996800   -- 2026-11-30 00:00 UTC, a Monday: ISO week 2026-49
local WEEK = 202649

-- The client's mock names of the twelve known maps.
local NAMES = { [1453] = "Stormwind City", [1455] = "Ironforge", [1457] = "Darnassus", [1454] = "Orgrimmar",
	[1456] = "Thunder Bluff", [1458] = "Undercity", [1426] = "Dun Morogh", [1429] = "Elwynn Forest", [1438] = "Teldrassil",
	[1411] = "Durotar", [1412] = "Mulgore", [1420] = "Tirisfal Glades" }

local function guild(myRank)
	Mock.guild.Set{ name = "Accord", myRank = myRank or 1, members = {
		{ name = "Spy", level = 30, rank = 4, guid = SPY, online = false },
		{ name = "Raider", level = 60, rank = 3, guid = RAIDER, online = false },
		{ name = "Casual", level = 25, rank = 3, guid = CASUAL, online = false },
	} }
	if A() then A().Role:Refresh() end
end

local function setup(myRank)
	return function()
		Mock.SetServerTime(MONDAY + 20 * 3600)
		guild(myRank)
	end
end

-- Switches the module on and starts it by hand (no ticker: the tests read by hand), with the mock map names.
local function start()
	A().Features.security = true
	Sec().AUTO = false
	local ok = Sec():Start()
	Z():Build(function(id) return NAMES[id] end, { "Ragefire Chasm" })
	return ok
end

-- One mock roster: `on` = { [guid] = { zone, level } } for the characters online.
local function roster(on)
	local rows = {}
	for _, c in ipairs({ { SPY, "Spy-Realm", 30 }, { RAIDER, "Raider-Realm", 60 }, { CASUAL, "Casual-Realm", 25 } }) do
		local o = on[c[1]]
		rows[#rows + 1] = { guid = c[1], name = c[2], online = o ~= nil, zone = o and o[1] or "", level = o and o[2] or c[3] }
	end
	return rows
end

local function read(on) return Sec():Observe(roster(on or {}), GetServerTime(), true) end

local function row(guid, week)
	local sec = Sec():Peek()
	local w = sec and sec.w[week or WEEK]
	return Sec().Decode(w and w.r[guid], Sec().FIELDS)
end

-- One day of the mock week: 181 reads 60 s apart from 20:00 UTC. The spy logs in twice for 3 minutes in Orgrimmar,
-- the raider plays 2 hours (1 in an instance, 1 in the open world) and writes 5 messages, the casual player plays 50
-- minutes on the days in `casualDays`, at level `casualLevel`.
local function day(d, casualLevel, casualDays)
	Mock.SetServerTime(MONDAY + d * DAY + 20 * 3600)
	for k = 0, 180 do
		local on = {}
		if (k >= 1 and k <= 3) or (k >= 101 and k <= 103) then on[SPY] = { "Orgrimmar", 30 } end
		if k >= 10 and k <= 129 then on[RAIDER] = { k < 70 and "Ragefire Chasm" or "The Barrens", 60 } end
		if casualDays[d] and k >= 40 and k <= 89 then on[CASUAL] = { "The Barrens", casualLevel } end
		read(on)
		if k == 50 then
			for i = 1, 5 do
				Mock.Fire("CHAT_MSG_GUILD", "raid tonight " .. i, "Raider-Realm", "", "", "Raider", "", 0, 0, "", 0, i, RAIDER)
			end
		end
		Mock.StepClock(60)
	end
end

local function week()
	for d = 0, 6 do day(d, d < 2 and 25 or 26, { [0] = true, [2] = true, [4] = true }) end
end

describe("SEC-10..SEC-14: a mock week gives the expected aggregates", function()
	before_boot(setup())

	it("counts sessions, minutes, zones, levels, chat and coverage", function()
		truthy(start(), "an officer's client observes")
		week()
		local spy = row(SPY)
		eq(spy.h2, 14, "14 logins of 3 minutes")
		eq(spy.h1 + spy.h3 + spy.h4 + spy.h5 + spy.c, 0)
		eq(spy.m, 42); eq(spy.zc, 42); eq(spy.zt, 4, "Orgrimmar, the fourth capital"); eq(spy.g, 0)
		eq(spy.l0, 30); eq(spy.l1, 30)
		local raider = row(RAIDER)
		eq(raider.h5, 7, "one session of 2 hours a day"); eq(raider.c, 0)
		eq(raider.m, 840)
		near(raider.zi, 420, 4, "half in the instance"); near(raider.zw, 420, 4, "half in the open world")
		eq(raider.zc + raider.zn, 0); eq(raider.zt, 0)
		eq(raider.g, 35, "5 messages a day")
		local casual = row(CASUAL)
		eq(casual.h4, 3); eq(casual.m, 150); eq(casual.zw, 150)
		eq(casual.l0, 25); eq(casual.l1, 26)
		eq(Sec():Peek().w[WEEK].cov, 7 * 180 + 6 * 3, "minutes with a complete read in the last 180 s")
		eq(#Mock.errors, 0)
	end)

	it("cuts a session whose start was not seen and keeps it out of the histogram (SEC-12)", function()
		start()
		read({ [SPY] = { "Orgrimmar", 30 } })   -- the first read: the spy is already online
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(60) read({})
		local r = row(SPY)
		eq(r.c, 1); eq(r.h1 + r.h2 + r.h3 + r.h4 + r.h5, 0)
		eq(r.m, 2, "60 s + the 30 s before it went offline, rounded")
	end)

	it("cuts a session across more than 180 s without a read, and credits at most 3 minutes", function()
		start()
		read({})
		Mock.StepClock(60) read({ [RAIDER] = { "Orgrimmar", 60 } })
		Mock.StepClock(600) read({ [RAIDER] = { "Orgrimmar", 60 } })
		Mock.StepClock(60) read({})
		local r = row(RAIDER)
		eq(r.c, 1); eq(r.h5 + r.h4 + r.h3 + r.h2 + r.h1, 0)
		eq(r.m, 4, "30 s, then 3 minutes for the 10 minutes without a read, then 30 s")
	end)

	it("changes nothing on an incomplete read (TL-01)", function()
		start()
		read({})
		Mock.StepClock(60)
		eq(Sec():Observe(roster({ [SPY] = { "Orgrimmar", 30 } }), GetServerTime(), false), "incomplete")
		eq(Sec():Peek().w[WEEK].cov, 0)
		isNil(Sec():Peek().w[WEEK].r[SPY])
	end)

	it("keeps the open sessions across a /reload and closes them as cut after a long pause (SPEC-26 §4.1)", function()
		start()
		read({})
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.Reload()
		start()
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(60) read({})
		local r = row(SPY)
		eq(r.h2, 1, "a session of 2 minutes, not cut by the reload"); eq(r.c, 0)
		read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(600)   -- the switch is on by default now: the module starts by itself at the reload, so the pause comes first
		Mock.Reload()
		start()
		eq(row(SPY).c, 1, "the observer was away 10 minutes: the open session ended as cut")
		eq(#Mock.errors, 0)
	end)
end)

describe("SEC-10, SEC-11: the system lines and the club presence (Q207, Q217)", function()
	before_boot(setup())

	local function lines()
		_G.ERR_FRIEND_ONLINE_SS = "|Hplayer:%s|h[%s]|h has come online."
		_G.ERR_FRIEND_OFFLINE_S = "%s has gone offline."
	end

	it("takes the start and the end from the lines, and counts a session no read saw like any other", function()
		lines()
		start()
		read({})
		Mock.StepClock(10)
		Mock.Fire("CHAT_MSG_SYSTEM", "|Hplayer:Spy-Realm|h[Spy]|h has come online.")
		Mock.StepClock(40)
		Mock.Fire("CHAT_MSG_SYSTEM", "Spy has gone offline.")
		Mock.StepClock(10) read({})
		local r = row(SPY)
		eq(r.h1, 1, "a login of 40 s that the roster never showed"); eq(r.c, 0)
		Mock.StepClock(5)
		Mock.Fire("CHAT_MSG_SYSTEM", "|Hplayer:Casual-Realm|h[Casual]|h has come online.")
		Mock.StepClock(55) read({ [CASUAL] = { "The Barrens", 25 } })
		Mock.StepClock(60) read({ [CASUAL] = { "The Barrens", 25 } })
		Mock.StepClock(20)
		Mock.Fire("CHAT_MSG_SYSTEM", "Casual has gone offline.")
		Mock.StepClock(40) read({ [CASUAL] = { "The Barrens", 25 } })   -- the roster still says online: not believed
		local c = row(CASUAL)
		eq(c.h2, 1, "from the line in to the line out: 135 s"); eq(c.c, 0)
		eq(c.m, 2)
		eq(Sec().state.stats.system, 4)
	end)

	it("ignores a line about a name outside the roster (a friend)", function()
		lines()
		start()
		read({})
		Mock.Fire("CHAT_MSG_SYSTEM", "|Hplayer:Stranger-Realm|h[Stranger]|h has come online.")
		eq(Sec().state.stats.ignored, 1)
		isNil(Sec():Peek().w[WEEK].r[FRIEND])
	end)

	it("works without the global strings: the roster alone", function()
		_G.ERR_FRIEND_ONLINE_SS, _G.ERR_FRIEND_OFFLINE_S = nil, nil
		start()
		read({})
		Mock.Fire("CHAT_MSG_SYSTEM", "Spy has gone offline.")
		eq(Sec().state.stats.system, 0)
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(60) read({})
		eq(row(SPY).h1, 1)
		contains(table.concat(Sec():DebugLines(), "\n"), "system lines missing")
	end)

	it("takes a presence change of the guild club", function()
		start()
		read({})
		Mock.StepClock(10)
		Sec():Announce(SPY, true, GetServerTime())
		Mock.StepClock(30)
		Sec():Announce(SPY, false, GetServerTime())
		eq(row(SPY).h1, 1)
	end)
end)

describe("SEC-03, SEC-15: the guild chat is counted, its text never read nor stored", function()
	before_boot(setup())

	it("counts by GUID, then by roster name, and drops an unknown sender", function()
		start()
		read({})
		Mock.Fire("CHAT_MSG_GUILD", "hello", "Raider-Realm", "", "", "Raider", "", 0, 0, "", 0, 1, RAIDER)
		Mock.Fire("CHAT_MSG_GUILD", "hello", "Spy", "", "", "Spy", "", 0, 0, "", 0, 2, nil)
		Mock.Fire("CHAT_MSG_GUILD", "hello", "Nobody-Realm", "", "", "Nobody", "", 0, 0, "", 0, 3, nil)
		eq(row(RAIDER).g, 1); eq(row(SPY).g, 1)
		eq(Sec().state.stats.chatUnknown, 1)
	end)

	it("never compares or keys on a secret sender or GUID: the line counts as unknown (API-02)", function()
		start()
		read({})
		local old = issecretvalue
		issecretvalue = function(v) return v == "Raider-Realm" or v == RAIDER or old(v) end
		Sec():OnGuildChat("hello", "Raider-Realm", "", "", "Raider", "", 0, 0, "", 0, 1, RAIDER)
		issecretvalue = old
		eq(Sec().state.stats.chatUnknown, 1)
		eq(row(RAIDER) and row(RAIDER).g or 0, 0)
	end)

	it("never touches the text argument", function()
		start()
		read({})
		local touched = false
		local mark = function() touched = true return "" end
		local text = setmetatable({}, { __index = mark, __tostring = mark, __concat = mark, __len = mark, __eq = mark, __lt = mark })
		Sec():OnGuildChat(text, "Raider-Realm", "", "", "Raider", "", 0, 0, "", 0, 9, RAIDER)
		falsy(touched, "the handler read the text")
		eq(row(RAIDER).g, 1)
	end)

	it("keeps no chat text in the saved data", function()
		start()
		week()
		Mock.Fire("CHAT_MSG_GUILD", "the secret plan of the guild", "Spy-Realm", "", "", "Spy", "", 0, 0, "", 0, 99, SPY)
		Mock.Reload()
		Mock.Advance(1)
		local saved = Mock.savedText.AzerothAccordDB
		truthy(saved:find("secOpen", 1, true), "the officer's data are saved")
		falsy(saved:find("secret plan", 1, true)); falsy(saved:find("raid tonight", 1, true))
		falsy(saved:find("Orgrimmar", 1, true), "no zone name either (SEC-04)")
	end)
end)

describe("SEC-02: a member's client stores nothing", function()
	before_boot(setup(3))

	it("does not start, registers nothing and saves nothing of M21 after a mock week", function()
		falsy(start(), "a member does not observe")
		falsy(Sec():IsRunning())
		for d = 0, 6 do
			Mock.SetServerTime(MONDAY + d * DAY + 20 * 3600)
			Mock.Fire("GUILD_ROSTER_UPDATE")
			Mock.Fire("CHAT_MSG_GUILD", "member text", "Raider-Realm", "", "", "Raider", "", 0, 0, "", 0, d, RAIDER)
			Mock.Fire("CHAT_MSG_SYSTEM", "Spy has gone offline.")
			eq(read({ [SPY] = { "Orgrimmar", 30 } }), "off")
			Mock.Advance(120)
		end
		isNil((Sec():Peek()))
		Mock.Reload()
		Mock.Advance(1)
		local saved = Mock.savedText.AzerothAccordDB
		falsy(saved:find("secOpen", 1, true)); falsy(saved:find("member text", 1, true))
		eq(#Mock.errors, 0)
	end)

	it("stops and loses its data when the officer is demoted (OFF-10)", function()
		guild(1)
		truthy(start())
		read({})
		Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } })
		Mock.StepClock(60) read({})
		truthy((Sec():Peek()))
		A().Accounts:RegisterSelf()
		guild(3)
		Mock.Advance(5)
		falsy(Sec():IsRunning())
		isNil((Sec():Peek()))
	end)

	it("does not start with the switch off, even for an officer", function()
		guild(1)
		A().Features.security = false
		falsy(Sec():Start())
		contains(table.concat(Sec():DebugLines(), "\n"), "switch off")
	end)
end)

describe("SPEC-26 §3.5, §3.6: zone classes and level bands", function()
	before_boot(setup())

	it("classifies by the client's names and skips an id that does not answer", function()
		Z():Build(function(id) if id ~= 1457 then return NAMES[id] end end, { "Ragefire Chasm" })
		eq(Z().stats.missing, 1)
		eq(select(1, Z():Classify("Orgrimmar")), "c"); eq(select(2, Z():Classify(" Orgrimmar ")), 4)
		eq(select(1, Z():Classify("Durotar")), "n"); eq(select(2, Z():Classify("Durotar")), 10)
		eq(Z():Classify("Ragefire Chasm"), "i")
		eq(Z():Classify("The Barrens"), "w"); eq(Z():Classify(""), "w"); eq(Z():Classify(nil), "w")
		eq(Z():Classify("Darnassus"), "w", "its id did not answer")
		eq(Z():NameOf(4), "Orgrimmar")
	end)

	it("expects levels per online hour by band, and is off at the maximum level", function()
		eq(Sec().HoursPerLevel(5, 60), 0.25); eq(Sec().HoursPerLevel(25, 60), 1.2); eq(Sec().HoursPerLevel(59, 60), 4.5)
		isNil(Sec().HoursPerLevel(60, 60))
		isNil(Sec().Stagnation(60, 60, 6000, 60), "off at the maximum level")
		eq(Sec().Stagnation(30, 30, 36, 60), 0, "0.6 h at level 30: not enough to expect a level")
		local v, e = Sec().Stagnation(25, 28, 12 * 60, 60)
		eq(e, 10); near(v, 0.7, 1e-9)
		eq(Sec().Stagnation(1, 1, 60 * 2.3, 60), 1)
		isNil(Sec().LevelsPerHour(25, 26, 30)); eq(Sec().LevelsPerHour(25, 28, 120), 1.5)
	end)
end)

describe("Q206: the week, the fold and the byte budget", function()
	before_boot(setup())

	it("cuts the ISO week in UTC", function()
		eq(Sec().WeekOf(MONDAY), 202649)
		eq(Sec().WeekOf(MONDAY - 1), 202648, "Sunday 23:59:59 UTC is the week before")
		eq(Sec().WeekOf(1798761600), 202653, "Friday 2027-01-01 belongs to week 53 of 2026")
		eq(Sec().WeekOf(1799020800), 202701, "Monday 2027-01-04")
		eq(Sec().WeekStart(202649) * DAY, MONDAY)
		eq(Sec().CodeIndex(202701) - Sec().CodeIndex(202649), 5)
	end)

	it("encodes a row as base-36 numbers and back", function()
		local r = Sec().Decode(nil, Sec().FIELDS)
		r.c, r.h2, r.m, r.zc, r.zt, r.l0, r.l1 = 1, 14, 42, 42, 4, 30, 30
		local s = Sec().Encode(r, Sec().FIELDS)
		eq(s, "1,,e,,,,16,16,,,,4,,u,u")
		deepEq(Sec().Decode(s, Sec().FIELDS), r)
	end)

	it("folds the weeks older than 8 into the lifetime totals, and a character stays under 1024 B after a year", function()
		start()
		local worst = 0
		for w = 0, 51 do
			local base = MONDAY + w * 7 * DAY
			for _, d in ipairs({ 0, 3 }) do
				Mock.SetServerTime(base + d * DAY + 18 * 3600)
				read({})
				for s, reads in ipairs({ 1, 3, 10, 40, 130 }) do   -- one login of each length, zones of every class, chat
					for k = 1, reads do
						local zone = (k % 3 == 0 and "Ragefire Chasm") or (s % 2 == 0 and "Orgrimmar") or "Durotar"
						Mock.StepClock(60) read({ [SPY] = { zone, 1 + w } })
					end
					Sec():OnGuildChat(nil, "Spy-Realm", "", "", "Spy", "", 0, 0, "", 0, s, SPY)
					Mock.StepClock(60) read({})
				end
			end
			worst = math.max(worst, Sec():CharBytes(SPY))
		end
		local sec = Sec():Peek()
		local weeks = 0
		for _ in pairs(sec.w) do weeks = weeks + 1 end
		truthy(weeks <= 8, "at most 8 live weeks, held " .. weeks)
		-- M21.4: the fold goes into the shared lifetime records (`secwatch` "life:<n>", SEC-20)
		eq(Sec():Upto(SPY), Sec().WeekOf(MONDAY + 43 * 7 * DAY), "weeks 0..43 folded")
		local life = Sec():Life(SPY)
		eq(life.n, 44); eq(life.fw, WEEK); eq(life.lw, Sec():Upto(SPY))
		eq(life.s, 44 * 2 * 5, "every complete session"); eq(life.c, 0); eq(life.sh, 44 * 2 * 2); eq(life.lg, 44 * 2 * 2)
		eq(life.g, 44 * 2 * 5); eq(life.lv, 44)
		truthy(worst <= Sec().BUDGET, "bytes per character: " .. worst)
	end)

	it("stays under the budget with the largest plausible rows", function()
		local E, F = A().Config.EstimateSize, Sec().FIELDS
		local full = {}
		for _, f in ipairs(F) do full[f] = 10080 end   -- every field as large as a whole week in minutes
		full.zt, full.l0, full.l1, full.c = 12, 59, 60, 500
		local weekly = E(SPY) + E(Sec().Encode(full, F)) + 4
		local life = {}
		for _, f in ipairs(Sec().LIFE) do life[f] = 600000 end
		life.fw, life.lw, life.L, life.lv = 202001, 203052, 1000, 60
		local total = 8 * weekly + E(SPY) + E(Sec().Encode(life, Sec().LIFE)) + 4
		truthy(total <= Sec().BUDGET, "worst case " .. total)
	end)

	it("reads 1000 rows with 300 online cheaply (the 60 s interval, Q217)", function()
		start()
		local rows = {}
		for i = 1, 1000 do
			rows[i] = { guid = ("Player-1-%08X"):format(0x9000 + i), name = "M" .. i .. "-Realm", online = i <= 300,
				zone = i % 3 == 0 and "Orgrimmar" or "The Barrens", level = 1 + i % 60 }
		end
		Sec():Observe(rows, GetServerTime(), true)
		local t0 = Mock.RealClock()
		for _ = 1, 10 do
			Mock.StepClock(60)
			Sec():Observe(rows, GetServerTime(), true)
		end
		local each = (Mock.RealClock() - t0) / 10
		truthy(each < 0.25, "a read takes " .. each .. " s")
	end)
end)
