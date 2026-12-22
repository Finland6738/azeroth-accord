-- What one read of the guild roster costs the observers (#684): the security observer and the timeline read the roster
-- of the game every 20 to 30 seconds, for hours. The same 73 members as in the owner's report of 2026-12-10, 17 online.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function TL() return AzerothAccord.Timeline end

local MEMBERS, ONLINE = 73, 17
local function guidOf(i) return ("Player-1-%08X"):format(0xB000 + i) end

local function guild()
	Mock.SetServerTime(1795996800 + 20 * 3600)   -- a Monday evening: no change of week during a test
	local members = {}
	for i = 1, MEMBERS - 1 do
		members[i] = { name = "Member" .. i, guid = guidOf(i), rank = 3 + i % 3, level = 20 + i % 40, online = i < ONLINE,
			class = "MAGE", zone = i < ONLINE and "The Barrens" or "Orgrimmar", note = "note " .. i, officerNote = "" }
	end
	Mock.guild.Set{ name = "Accord", myRank = 1, members = members }
	if A() then A().Role:Refresh() end
end

local function start()
	A().Features.security = true
	A().Features.securityv2 = false   -- these tests are about the first version of the data and the score (v2 is on by default since M21.12)
	Sec().AUTO = false
	truthy(Sec():Start())
end

-- KB allocated by `fn`, with the collector stopped.
local function allocated(fn)
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	fn()
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	return kb
end

-- The average of `n` reads, 25 seconds apart.
local function perRead(observer, n, between)
	local total = 0
	for i = 1, n do
		Mock.Advance(25)
		if between then between(i) end
		total = total + allocated(function() eq((observer:Read()), observer == Sec() and "read" or "applied") end)
	end
	return total / n
end

describe("one read of a 73-member roster (#684)", function()
	before_boot(guild)

	it("allocates little when nothing changed, and little more when a few members did", function()
		start()
		Sec():Read()
		TL():Read()
		local sec, timeline = perRead(Sec(), 8), perRead(TL(), 8)
		local function zones(i) for k = 1, 3 do Mock.guild.members[k].zone = "Zone " .. (i + k) end end
		local sec3, timeline3 = perRead(Sec(), 8, zones), perRead(TL(), 8, zones)
		local text = ("security %.1f KB, timeline %.1f KB; with 3 changed rows %.1f and %.1f KB"):format(sec, timeline, sec3, timeline3)
		T.log("  per read: " .. text)
		truthy(sec < 30 and timeline < 30, text)
		truthy(sec3 < 40 and timeline3 < 40, text)
	end)
end)

describe("a read that changed nothing hides nothing from the next one (#684)", function()
	before_boot(guild)

	it("gives back the same list and the same rows while the game says the same, and a new row for a change", function()
		local G = A().Compat.Guild
		local rows = G.Roster()
		eq(#rows, MEMBERS)
		eq(G.Roster(), rows, "nothing changed: the same list")
		Mock.guild.members[1].zone = "Durotar"
		local next = G.Roster()
		truthy(next ~= rows and next[2] ~= rows[2], "a new list, a new row")
		eq(rows[2].zone, "The Barrens", "who holds the old one still reads the old one"); eq(next[2].zone, "Durotar")
		eq(next[3], rows[3], "the rows of the others are the same")
		Mock.guild.members[1].online = false
		Mock.guild.members[1].lastOnline = { 0, 0, 2, 1 }
		eq(G.Roster()[2].online, false); eq(G.Roster()[2].lastOnlineHours, 49)
		Mock.guild.members[1].lastOnline = { 0, 0, 2, 2 }
		eq(G.Roster()[2].lastOnlineHours, 50)
		local members = Mock.guild.members
		members[1], members[2] = members[2], members[1]   -- another order, as the game's window sorts it
		eq(G.Roster()[2].guid, guidOf(2)); eq(G.Roster()[3].guid, guidOf(1))
		table.remove(members)   -- the last one left
		eq(#G.Roster(), MEMBERS - 1); eq(G.Roster()[2].guid, guidOf(2))
	end)

	it("keeps a hidden value out of the rows, and sees it when it can be read again", function()
		local G = A().Compat.Guild
		G.Roster()
		local real = issecretvalue
		issecretvalue = function(v) return v == "note 1" end
		isNil(G.Roster()[2].note)
		issecretvalue = real
		eq(G.Roster()[2].note, "note 1")
	end)

	it("the timeline still sees a join, a leave, a rank, a level and a note after unchanged reads", function()
		TL():Read()
		for _ = 1, 3 do
			Mock.Advance(30)
			eq((TL():Read()), "applied")
		end
		local at = A().Officer:Peek().snap.at
		eq(at, GetServerTime(), "an unchanged read moves the time of the snapshot")
		Mock.Advance(30)
		local m = Mock.guild.members
		m[1].rank, m[2].level, m[3].note = 5, 59, "changed"
		m[4] = { name = "Newcomer", guid = guidOf(900), rank = 4, level = 1, online = true, class = "MAGE", zone = "", note = "" }
		local result, n = TL():Read()
		eq(result, "applied"); eq(n, 5)
		local kinds = {}
		for _, p in ipairs(A().Officer:Peek().pend) do
			kinds[p.ev.k] = p.ev.g
			eq(p.ev.a, at); eq(p.ev.b, GetServerTime())
		end
		deepEq(kinds, { rank = guidOf(1), level = guidOf(2), note = guidOf(3), leave = guidOf(4), join = guidOf(900) })
		Mock.Advance(30)
		eq(select(2, TL():Read()), 0, "seen once")
	end)

	it("the security observer still sees who joined, left, levelled and changed name, and an incomplete read", function()
		start()
		for _ = 1, 3 do eq((Sec():Read()), "read") Mock.Advance(25) end
		local m = Mock.guild.members
		local known = Sec().state.known
		m[1].name, m[2].level = "Renamed", 59
		m[3] = { name = "Newcomer", guid = guidOf(900), rank = 4, level = 1, online = true, class = "MAGE", zone = "Durotar", note = "" }
		eq((Sec():Read()), "read")
		truthy(Sec().state.known ~= known)
		eq(Sec():GuidOfName("Renamed"), guidOf(1)); isNil(Sec():GuidOfName("Member1"))
		eq(Sec():GuidOfName("Newcomer"), guidOf(900)); isNil(Sec():GuidOfName("Member3"))
		local sec, open = Sec():Peek()
		isNil(open.s[guidOf(3)], "the session of who left is closed"); notNil(open.s[guidOf(900)])
		local w = sec.w[Sec().WeekOf(GetServerTime())]
		eq(Sec().Decode(w.r[guidOf(3)], Sec().FIELDS).c, 1, "as cut")
		eq(Sec().Decode(w.r[guidOf(2)], Sec().FIELDS).l1, 59)
		local real = GetNumGuildMembers
		GetNumGuildMembers = function() return 200, 10, 10 end
		eq((Sec():Read()), "incomplete")
		GetNumGuildMembers = real
	end)

	it("the minutes of the reads are saved at logout and at a change of guild, though no read writes them", function()
		start()
		for _ = 1, 5 do Sec():Read() Mock.Advance(60) end
		local code = Sec().WeekOf(GetServerTime())
		local saved = A().Officer:Peek().sec
		eq(Sec().Decode(saved.w[code].r[guidOf(1)], Sec().FIELDS).m, 0, "waiting in memory")
		Mock.Fire("PLAYER_LOGOUT")
		eq(Sec().Decode(saved.w[code].r[guidOf(1)], Sec().FIELDS).m, 4)
		Sec():Read()
		Mock.guild.Set{ name = "Others", myRank = 1, members = {} }
		A().Role:Refresh()
		eq(Sec().Decode(saved.w[code].r[guidOf(1)], Sec().FIELDS).m, 5, "into the guild they were seen in")
	end)
end)
