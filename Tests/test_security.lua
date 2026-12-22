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

	it("M21.9: a member cannot see or set the prime band and keeps no trace of it", function()
		A().Features.securityv2 = true
		falsy(Sec().BandAllowed())
		local ok, why = Sec():SetBand(18, 22)
		falsy(ok); eq(why, "officer")
		eq(Sec().BAND[1], 20)
		local O = A().Officer:Peek()
		isNil(O and O.secBand, "nothing saved")
	end)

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

-- Format 2 (issue #829, SPEC-26 §3.9, §4.2, §4.5; M21.7): the day states, the observed days, the prime band, the login
-- buckets, the version, the old rows, the fold of `ck`, `pm` and `L2`, and the hard 1024 B limit.
describe("M21.7: data format 2", function()
	before_boot(setup())

	-- the guild realm is one hour ahead of UTC (4 quarter hours)
	local function realm()
		A().Compat.RealmTime = function()
			local m = (math.floor(GetServerTime() % DAY / 60) + 60) % 1440
			return { year = 2026, month = 12, day = 1, hour = math.floor(m / 60), minute = m % 60 }
		end
	end

	local function start2()
		realm()
		A().Features.securityv2 = true
		return start()
	end

	-- the spy is online `minutes` minutes (one read a minute) from `hour` UTC of day `d`
	local function session(d, hour, minutes)
		Mock.SetServerTime(MONDAY + d * DAY + hour * 3600)
		read({})
		for _ = 1, minutes do Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } }) end
		Mock.StepClock(60) read({})
	end

	it("keeps the check-in day states, the prime-band minutes and the login buckets of a mock week", function()
		truthy(start2())
		session(0, 18, 3) session(0, 20, 3)    -- two short sessions on day 0: a check-in day; the second in the band
		session(1, 20, 3)                      -- one short session on day 1
		session(2, 20, 40)                     -- a session of 40 min on day 2
		session(2, 21, 2)                      -- a short one on a plain day stays plain
		local w = Sec():Peek().w[WEEK]
		eq(w.v, 2, "the week is of format 2")
		eq(w.tz, 4, "the realm is one hour ahead"); eq(w.pb, 2024, "the band 20:00-24:00")
		local r = row(SPY)
		eq(Sec().DayState(r.d, 0), 2); eq(Sec().DayState(r.d, 1), 1); eq(Sec().DayState(r.d, 2), 3); eq(Sec().DayState(r.d, 3), 0)
		eq(Sec().CheckinDays(r.d), 1)
		-- 20:00 UTC is 21:00 in the realm: all but the first session (19:00) count in the band
		near(r.pm, 3 + 3 + 40 + 2, 3, "minutes in the band")
		local list = Sec().RgParse(r.rg)
		eq(#list, 3, "three buckets of the realm day")
		eq(list[1][1], 76); eq(list[1][2], 1)   -- 19:00 = bucket 76
		eq(list[2][1], 84); eq(list[2][2], 3)   -- 21:00 = bucket 84: three sessions
		eq(list[3][1], 88); eq(list[3][2], 1)   -- 22:00 = bucket 88
		eq(#Mock.errors, 0)
	end)

	it("sets an observed day only with 30 minutes of guild coverage (SEC-31)", function()
		start2()
		session(0, 20, 40)    -- 42 reads: more than 30 minutes of coverage on day 0
		session(1, 20, 10)    -- 12 minutes on day 1: not an observed day
		local w = Sec():Peek().w[WEEK]
		eq(w.cd, 1, "only day 0")
		truthy(w.pc and w.pc >= 40, "coverage inside the band")
	end)

	it("never counts a cut session as short, and a cut one of 30 minutes only disqualifies its day (SEC-30)", function()
		start2()
		read({ [SPY] = { "Orgrimmar", 30 } })   -- already online at the first read: cut
		for _ = 1, 35 do Mock.StepClock(60) read({ [SPY] = { "Orgrimmar", 30 } }) end
		Mock.StepClock(60) read({})
		local r = row(SPY)
		eq(r.c, 1); eq(Sec().DayState(r.d, 0), 3, "a cut session with 30 observed minutes or more")
		session(1, 20, 3)
		session(1, 21, 3)
		eq(Sec().DayState(row(SPY).d, 1), 2)
		-- a short cut session does nothing to its day
		Mock.SetServerTime(MONDAY + 3 * DAY + 20 * 3600)
		read({ [SPY] = { "Orgrimmar", 30 } }) Mock.StepClock(60) read({})
		eq(Sec().DayState(row(SPY).d, 3), 0)
	end)

	it("reads a row of format 1 with the new fields unavailable, not 0 (SEC-34)", function()
		local f1 = Sec().Decode("1,,e,,,,16,16", Sec().FIELDS)
		isNil(f1.d); isNil(f1.pm); isNil(f1.rg); isNil(f1.sw)
		eq(f1.c, 1); eq(f1.h2, 14); eq(f1.m, 42)
		local f2 = Sec().Decode("1,,e,,,,16,16", Sec().FIELDS, true)
		eq(f2.d, 0); eq(f2.pm, 0); eq(f2.rg, ""); eq(f2.sw, 0)
		-- the same bytes decode both ways, and a field that is in the row is always read
		local s = Sec().Encode({ c = 1, d = 54, pm = 100, rg = "2c3", sw = 51 }, Sec().FIELDS)
		local back = Sec().Decode(s, Sec().FIELDS)
		eq(back.d, 54); eq(back.pm, 100); eq(back.rg, "2c3"); eq(back.sw, 51)
		-- the lifetime row of the first version has none of the new totals
		local life = Sec().Decode("5,a,b", Sec().LIFE)
		isNil(life.ck); isNil(life.L2); eq(life.L, 0)
	end)

	it("writes no format 2 with the switch off", function()
		A().Features.securityv2 = false
		realm()
		start()
		session(0, 20, 3)
		local w = Sec():Peek().w[WEEK]
		isNil(w.v); isNil(w.cd); isNil(w.pb)
		local r = row(SPY)
		isNil(r.d); isNil(r.pm); isNil(r.rg)
		eq(r.h2, 1)
	end)

	it("starts a new epoch when the band changes: nothing is reclassified (SEC-32, Q342)", function()
		start2()
		session(0, 20, 10)
		local before = row(SPY).pm
		truthy(before > 0)
		Sec().BAND = { 6, 10 }
		session(1, 20, 10)   -- 21:00 in the realm: outside the new band
		local w = Sec():Peek().w[WEEK]
		eq(w.pb, 610, "the week now records the new band")
		local w2 = Sec():Peek().w[WEEK]
		eq(Sec().Decode(w2.r[SPY], Sec().FIELDS, true).pm, 0, "the counters restart at the change, no old minute is moved")
		eq(row(SPY).h4 + row(SPY).h3, 2, "the other counters are untouched")
		Sec().BAND = { 20, 24 }
	end)

	it("M21.9: the band is an officer setting: validated, saved with the officer's data, kept over a restart", function()
		start2()
		truthy(Sec().BandAllowed())
		eq(Sec().BAND[1], 20); eq(Sec().BAND[2], 24, "the default band")
		local ok, why = Sec():SetBand(22, 22)
		falsy(ok); eq(why, "range", "the same hour twice is refused")
		falsy((Sec():SetBand(-1, 5)) ); falsy((Sec():SetBand(5, 25)) ); falsy((Sec():SetBand(5.5, 9)) ); falsy((Sec():SetBand("5", 9)) )
		eq(Sec().BAND[1], 20, "a refused band changes nothing")
		truthy(Sec():SetBand(18, 0), "an end of 0 reads as 24")
		eq(Sec().BandKey(), 1824)
		truthy(Sec():SetBand(22, 2), "a band across midnight")
		eq(Sec().BandKey(), 2202)
		local O = A().Officer:Peek()
		eq(O.secBand[1], 22); eq(O.secBand[2], 2)
		Sec():Stop()
		eq(Sec().BAND[1], 20, "a stopped module holds nothing of it")
		truthy(start())
		eq(Sec().BandKey(), 2202, "the band survives a restart (a reload)")
		A().Features.securityv2 = false
		falsy(Sec().BandAllowed(), "no setting with the switch off")
		local off, offWhy = Sec():SetBand(10, 12)
		falsy(off); eq(offWhy, "switch")
		O.secBand = { 99, 1 }
		Sec():LoadBand()
		eq(Sec().BandKey(), 2024, "a damaged saved band falls back to the default")
	end)

	it("M21.9: a change of the setting starts the epoch at the next read, in the header", function()
		start2()
		session(0, 20, 10)
		eq(Sec():Peek().w[WEEK].pb, 2024)
		truthy(Sec():SetBand(6, 10))
		session(1, 20, 10)
		local w = Sec():Peek().w[WEEK]
		eq(w.pb, 610, "the week records the band in use")
		eq(Sec().Decode(w.r[SPY], Sec().FIELDS, true).pm, 0, "the counters restart; the 21:00 session is outside 06:00-10:00")
	end)

	it("folds a week of format 2 into ck, pm and L2, and keeps L for the weeks of the first version (Q349)", function()
		start2()
		Sec().WeekScore = function() return 30 end
		local sec = Sec():Data()
		local function put(code, v2, fields)
			sec.w[code] = { cov = 100, v = v2 and 2 or nil, r = { [SPY] = Sec().Encode(fields, Sec().FIELDS) } }
		end
		put(202639, false, { c = 0, h3 = 3, m = 100 })
		put(202640, true, { h3 = 3, m = 100, d = 2 + 2 * 4 + 3 * 16, pm = 60, sw = 51 })
		put(202645, true, { h3 = 3, m = 100, d = 2, pm = 10 })   -- left the 4 weeks of the score: gets its sw
		Sec().WeekScore2 = function() return 40 end
		Sec():Roll(MONDAY + 20 * 3600)
		local life = Sec():Life(SPY)
		eq(life.n, 2); eq(life.ck, 2, "two check-in days of the week of format 2")
		eq(life.pm, 60)
		eq(life.n2, 1); eq(life.L2, 42, "0.083 * 50 times ten")
		eq(life.L, 25, "L takes only the week of the first version: 0.083 * 30 times ten")
		local stamped = Sec().Decode(sec.w[202645].r[SPY], Sec().FIELDS, true)
		eq(stamped.sw, 41, "the score of 40, plus one")
		truthy(sec.w[202645].swd)
		Sec().WeekScore2 = nil
	end)

	it("keeps a character under 1024 B after a year of format 2 without shedding anything (SEC-16, SEC-35)", function()
		start2()
		Sec().WeekScore2 = function() return 40 end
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
		T.log(("one character after a year of format 2: %d B at most; shed %d"):format(worst, Sec().state.stats.shed))
		truthy(worst <= Sec().BUDGET, "bytes per character: " .. worst)
		eq(Sec().state.stats.shed, 0, "the plausible case never sheds")
		local life = Sec():Life(SPY)
		truthy((life.n2 or 0) > 30, "weeks folded into L2: " .. tostring(life.n2))
		truthy((life.ck or 0) >= 0 and (life.pm or 0) > 0, "the all-time totals of format 2 grow")
		Sec().WeekScore2 = nil
	end)

	-- SEC-35: the worst case, every field full, three full companions, is never above 1024 B after Fit
	local function fullCase()
		local sec = Sec():Data()
		for k = 0, 7 do
			local code = 202649 - k
			local fields = {}
			for _, f in ipairs(Sec().CORE_FIELDS) do fields[f] = 10080 end
			fields.zt, fields.l0, fields.l1, fields.c = 12, 59, 60, 500
			fields.d, fields.pm, fields.rg, fields.sw = 16383, 1680, "2c32d32e3zz", 101
			sec.w[code] = { cov = 10080, v = 2, r = { [SPY] = Sec().Encode(fields, Sec().FIELDS) } }
		end
		local life = {}
		for _, f in ipairs(Sec().LIFE) do life[f] = 600000 end
		life.fw, life.lw, life.L, life.lv, life.L2, life.n2 = 202001, 203052, 1000, 60, 1000, 90
		local X = AzerothAccord.SecurityCross
		local list = {}
		for i = 1, 3 do
			list[i] = { key = ("1-%07X"):format(0xA000 + i), n = 1000, t = false, days = { 20000, 20001, 20002, 20003, 20004, 20005 } }
		end
		sec.alt = { [SPY] = X.EncodeAlt(list) }
		return life
	end

	it("never goes over 1024 B in the worst case, and the data that gave way read as unavailable (SEC-35)", function()
		start2()
		local life = fullCase()
		truthy(Sec():CharBytes(SPY) + A().Config.EstimateSize(Sec().Encode(life, Sec().LIFE)) + 4 > Sec().BUDGET, "the case is over")
		local n = Sec():Fit(SPY, life)
		truthy(n > 0, "something was shed")
		local sec = Sec():Peek()
		local total = Sec():CharBytes(SPY) + A().Config.EstimateSize(Sec().Encode(life, Sec().LIFE)) + 4
		truthy(total <= Sec().BUDGET, "bytes after Fit: " .. total)
		-- the all-time optional data go first, and are nil, not 0
		isNil(life.ck); isNil(life.L2); isNil(life.n2)
		eq(life.n, 600000, "the mandatory part is untouched")
		-- the mandatory part of every week is untouched
		local r = Sec().Decode(sec.w[202649].r[SPY], Sec().FIELDS, true)
		eq(r.m, 10080); eq(r.h3, 10080)
		eq(Sec().state.stats.shed, n)
	end)

	it("sheds in the fixed order: the all-time data, rg, pm, the companions, d (SEC-35)", function()
		start2()
		local life = fullCase()
		local sec = Sec():Peek()
		local order = {}
		local function snapshot()
			local oldest = Sec().Decode(sec.w[202642].r[SPY], Sec().FIELDS, true)
			local nAlt = #AzerothAccord.SecurityCross.DecodeAlt(sec.alt and sec.alt[SPY])
			return { life = life.ck ~= nil, rg = oldest.rg ~= false, pm = oldest.pm ~= false, alt = nAlt, d = oldest.d ~= false }
		end
		local seen = {}
		local limit = Sec().BUDGET
		Sec().BUDGET = 100000   -- measure step by step: lower the limit by hand
		for budget = 1300, 700, -10 do
			Sec().BUDGET = budget
			Sec():Fit(SPY, life)
			local s = snapshot()
			if s.life == false and not seen.life then seen.life = budget end
			if s.rg == false and not seen.rg then seen.rg = budget end
			if s.pm == false and not seen.pm then seen.pm = budget end
			if s.alt < 3 and not seen.alt then seen.alt = budget end
			if s.d == false and not seen.d then seen.d = budget end
		end
		Sec().BUDGET = limit
		truthy(seen.life and seen.rg and seen.pm and seen.alt, "every step happened")
		truthy(seen.life >= seen.rg and seen.rg >= seen.pm and seen.pm >= seen.alt, "life, rg, pm, companions in this order")
		-- the weeks are shed oldest first
		local newest = Sec().Decode(sec.w[202649].r[SPY], Sec().FIELDS, true)
		truthy(newest.d ~= false or seen.d, "the newest week keeps its data longest")
	end)

	it("fits a character that grows past the budget at a write, by itself (SEC-35)", function()
		start2()
		fullCase()
		start2()
		session(0, 20, 5)   -- any write of the week of format 2 runs Fit
		Sec():Peek()
		truthy(Sec():CharBytes(SPY) <= Sec().BUDGET, "bytes " .. Sec():CharBytes(SPY))
	end)
end)
