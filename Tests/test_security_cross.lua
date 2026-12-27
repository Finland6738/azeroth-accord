-- The guild security's cross signals (M21.3; SPEC-26 §3.8, SPEC-10 Q213, Q214, Q219, ADR 0037): the alternation of two
-- characters of one player becomes a suggestion, a one-off coincidence does not, a pair seen online together or in one
-- proved account is discarded; a character online during a mock guild raid and not in it is counted; the group time is
-- read from the co-play records as the minutes that count (SPEC-33) and folds into the lifetime totals once; the account
-- link; the byte budget with full candidates; a member's client keeps nothing of it.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function X() return AzerothAccord.SecurityCross end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local SHADE, SHADOW = "Player-1-00006001", "Player-1-00006002"      -- two characters of one player, not declared
local BOB, CAT, DAN = "Player-1-00006003", "Player-1-00006004", "Player-1-00006005"
local SPY, RAIDER = "Player-1-00006006", "Player-1-00006007"
local DAY, MONDAY = 86400, 1795996800   -- 2026-11-30 00:00 UTC, a Monday: ISO week 2026-49
local WEEK = 202649

local CHARS = { { SHADE, "Shade" }, { SHADOW, "Shadow" }, { BOB, "Bob" }, { CAT, "Cat" }, { DAN, "Dan" }, { SPY, "Spy" },
	{ RAIDER, "Raider" } }

local function guild(myRank, notes)
	local members = {}
	for i, c in ipairs(CHARS) do
		members[i] = { name = c[2], level = 40, rank = 3, guid = c[1], online = false, note = notes and notes[c[1]] or nil }
	end
	Mock.guild.Set{ name = "Accord", myRank = myRank or 1, members = members }
	if A() then A().Role:Refresh() end
end

local function setup(myRank)
	return function()
		Mock.SetServerTime(MONDAY + 20 * 3600)
		guild(myRank)
	end
end

local function start()
	A().Features.security = true
	A().Features.securityv2 = false   -- these tests are about the first version of the data and the score (v2 is on by default since M21.12)
	Sec().AUTO = false
	return Sec():Start()
end

-- One complete mock roster read: `on` = { [guid] = true } for the characters online.
local function read(on)
	local rows = {}
	for i, c in ipairs(CHARS) do
		rows[i] = { guid = c[1], name = c[2] .. "-Realm", online = on[c[1]] == true, zone = on[c[1]] and "The Barrens" or "",
			level = 40 }
	end
	return Sec():Observe(rows, GetServerTime(), true)
end

-- Reads every 60 s from 20:00 UTC of day `d`; `plan(k)` gives the online set of read k (k = 0..reads-1).
local function play(d, reads, plan)
	Mock.SetServerTime(MONDAY + d * DAY + 20 * 3600)
	for k = 0, reads - 1 do
		read(plan(k))
		Mock.StepClock(60)
	end
end

-- Shade plays 10 minutes, logs out, and Shadow logs in at the next read: one alternation.
local function alternate(d)
	play(d, 25, function(k)
		if k >= 1 and k <= 10 then return { [SHADE] = true } end
		if k >= 11 and k <= 20 then return { [SHADOW] = true } end
		return {}
	end)
end

local function bobAccount(a, b)
	for guid, other in pairs({ [a] = b, [b] = a }) do
		S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "TOKEN" .. a,
			chars = { { guid = guid, name = "x" }, { guid = other, name = "y" } } }
	end
	A().Accounts:MarkDirty()
end

describe("SPEC-26 §3.8, Q213: alternation", function()
	before_boot(setup())

	it("suggests two characters of one player that alternate on several days", function()
		truthy(start())
		for _, d in ipairs({ 0, 2, 4 }) do alternate(d) end
		local s = X():Suggestion(SHADE)
		truthy(s, "a suggestion for Shade")
		eq(s.guid, SHADOW); eq(s.count, 3); eq(s.days, 3)
		eq(X():Suggestion(SHADOW).guid, SHADE, "both sides")
		local text = X():SuggestionText(SHADE)
		truthy(text and text:find("Shadow", 1, true), tostring(text))
		eq(#Mock.errors, 0)
	end)

	it("does not suggest two players who log in one after the other once", function()
		truthy(start())
		play(0, 25, function(k)
			if k >= 1 and k <= 10 then return { [BOB] = true } end
			if k >= 11 and k <= 20 then return { [CAT] = true } end
			return {}
		end)
		local c = X():Candidates(BOB)
		eq(#c, 1); eq(c[1].guid, CAT); eq(c[1].count, 1)
		isNil(X():Suggestion(BOB)); isNil(X():Suggestion(CAT))
	end)

	it("needs at least two different days: three alternations in one evening are not enough", function()
		truthy(start())
		play(0, 70, function(k)
			local slot = k % 20
			if slot >= 1 and slot <= 9 then return { [BOB] = true } end
			if slot >= 10 and slot <= 18 then return { [CAT] = true } end
			return {}
		end)
		local c = X():Candidates(BOB)[1]
		truthy(c.count >= 3, "alternations " .. c.count); eq(c.days, 1)
		isNil(X():Suggestion(BOB))
	end)

	it("ignores a logout and a login far apart", function()
		truthy(start())
		play(0, 30, function(k)
			if k >= 1 and k <= 5 then return { [BOB] = true } end
			if k >= 9 and k <= 15 then return { [CAT] = true } end   -- 4 minutes later
			return {}
		end)
		eq(#X():Candidates(BOB), 0)
	end)

	it("discards a pair seen online together", function()
		truthy(start())
		for _, d in ipairs({ 0, 2, 4 }) do alternate(d) end
		truthy(X():Suggestion(SHADE))
		play(5, 3, function() return { [SHADE] = true, [SHADOW] = true } end)
		isNil(X():Suggestion(SHADE)); isNil(X():Suggestion(SHADOW))
		truthy(X():Candidates(SHADE)[1].together)
		alternate(6)
		isNil(X():Suggestion(SHADE), "a discarded pair stays discarded")
	end)

	it("does not count a pair already in one proved account", function()
		bobAccount(SHADE, SHADOW)
		truthy(start())
		for _, d in ipairs({ 0, 2, 4 }) do alternate(d) end
		eq(#X():Candidates(SHADE), 0)
		isNil(X():Suggestion(SHADE))
		local link = X():AccountLink(SHADE)
		truthy(link and link.proved, "a proved link")
		eq(link.with[1], SHADOW)
		isNil(X():AccountLink(BOB), "no link for a character alone")
	end)

	it("never counts a cut start: the observer's first read", function()
		truthy(start())
		read({ [SHADE] = true })               -- already online at the first read: the start is not seen
		Mock.StepClock(60) read({})
		Mock.StepClock(60) read({ [SHADOW] = true })
		eq(#X():Candidates(SHADE), 1, "Shade's end is seen, Shadow's start is seen")
		Sec():Stop() start()
		Mock.StepClock(600) read({ [BOB] = true })   -- after a long pause: cut
		eq(#X():Candidates(BOB), 0)
	end)

	it("keeps at most 3 candidates and stays under the byte budget", function()
		truthy(start())
		local others = { BOB, CAT, DAN, SPY, RAIDER }
		for i, other in ipairs(others) do
			play(i - 1, 25, function(k)
				if k >= 1 and k <= 10 then return { [SHADE] = true } end
				if k >= 11 and k <= 20 then return { [other] = true } end
				return {}
			end)
		end
		eq(#X():Candidates(SHADE), 3)
		-- the largest candidates: three partners with the most alternations and six day numbers each
		local full = {}
		for i = 1, 3 do full[i] = { key = ("1-%08X"):format(0x7000 + i), n = 99999, t = true, days = { 20800, 20801, 20802, 20803, 20804, 20805 } } end
		local s = X().EncodeAlt(full)
		deepEq(X().DecodeAlt(s), full)
		local E = A().Config.EstimateSize
		local altBytes = E(SHADE) + E(s) + 4
		-- the worst case of M21.2 (8 full weekly rows and the lifetime row) plus the full candidates
		local F, full8 = Sec().CORE_FIELDS, {}
		for _, f in ipairs(F) do full8[f] = 10080 end
		full8.zt, full8.l0, full8.l1, full8.c = 12, 59, 60, 500
		local life = {}
		for _, f in ipairs(Sec().CORE_LIFE) do life[f] = 600000 end
		life.fw, life.lw, life.L, life.lv = 202001, 203052, 1000, 60
		local total = 8 * (E(SPY) + E(Sec().Encode(full8, F)) + 4) + E(SPY) + E(Sec().Encode(life, Sec().LIFE)) + 4 + altBytes
		truthy(total <= Sec().BUDGET, "worst case with the candidates " .. total .. " (candidates " .. altBytes .. ")")
		truthy(Sec():CharBytes(SHADE) <= Sec().BUDGET, "Shade " .. Sec():CharBytes(SHADE))
	end)
end)

describe("SPEC-26 §3.8, Q214: raid time", function()
	before_boot(setup())

	local function raidGroup(names)
		local members = {}
		for i, n in ipairs(names) do members[i] = { name = n[1], guid = n[2], inGuild = n[3] ~= false } end
		Mock.group.Set{ raid = true, members = members }
	end

	it("counts a character online during a guild raid and not in it", function()
		truthy(start())
		raidGroup({ { "Raider", RAIDER }, { "Bob", BOB }, { "Cat", CAT } })   -- 4 guild members of 4: a guild raid
		play(0, 31, function() return { [SPY] = true, [RAIDER] = true, [BOB] = true, [CAT] = true } end)
		local W = Sec():Peek().w[WEEK]
		local spy = Sec().Decode(W.r[SPY], Sec().FIELDS)
		local raider = Sec().Decode(W.r[RAIDER], Sec().FIELDS)
		eq(spy.ro, 30, "online 30 minutes outside the raid"); eq(spy.ri, 0)
		eq(raider.ri, 30, "30 minutes inside"); eq(raider.ro, 0)
		Mock.group.Leave()
	end)

	it("is no guild raid with few guild members", function()
		truthy(start())
		raidGroup({ { "Raider", RAIDER }, { "Out1", "Player-1-00009001", false }, { "Out2", "Player-1-00009002", false },
			{ "Out3", "Player-1-00009003", false }, { "Out4", "Player-1-00009004", false } })
		play(0, 11, function() return { [SPY] = true, [RAIDER] = true } end)
		local W = Sec():Peek().w[WEEK]
		eq(Sec().Decode(W.r[SPY], Sec().FIELDS).ro, 0)
		eq(Sec().Decode(W.r[RAIDER], Sec().FIELDS).ri, 0)
		Mock.group.Leave()
	end)

	it("credits no absence when a raid slot cannot be read", function()
		truthy(start())
		raidGroup({ { "Raider", RAIDER }, { "Bob", BOB }, { "Cat", CAT } })
		Mock.group.secretGUIDs = true
		play(0, 11, function() return { [SPY] = true, [RAIDER] = true } end)
		Mock.group.secretGUIDs = false
		eq(Sec().Decode(Sec():Peek().w[WEEK].r[SPY], Sec().FIELDS).ro, 0)
		Mock.group.Leave()
	end)
end)

describe("SPEC-26 §3.8: group time and the account", function()
	before_boot(setup())

	local function pairKey(a, b) if a > b then a, b = b, a end return a .. ":" .. b end
	local seq = 0
	local function coplay(observer, day, list)
		seq = seq + 1
		local p = {}
		for _, x in ipairs(list) do p[pairKey(x[1], x[2])] = x[3] end
		local id = observer .. ":" .. day .. ":" .. seq
		S():Records("coplay")[id] = { id = id, author = observer, rev = 1, time = GetServerTime(), day = day, observer = observer, pairs = p }
		A().Bus:Emit("STORE_CHANGED", "coplay", id, "remote")
	end

	it("reads the group time that counts, never twice, and folds it once", function()
		truthy(start())
		coplay(BOB, 20261201, { { CAT, DAN, 60 }, { SHADE, SHADOW, 90 } })
		coplay(DAN, 20261201, { { CAT, DAN, 45 } })      -- the same group seen by a second observer: 45 is what both saw
		coplay(DAN, 20261202, { { CAT, DAN, 30 } })
		bobAccount(SHADE, SHADOW)                         -- one account: its pair is no group time
		eq(X():GroupMinutes(CAT, 20261130, 20261206), 75, "45 (of 60 and 45) + 30 (Cat records nothing: one player's word)")
		eq(X():GroupWindow(CAT, MONDAY + 3 * DAY), 75)
		eq(X():GroupMinutes(SHADE, 20261130, 20261206), 0, "two characters of one account")
		for _, f in ipairs(Sec().FIELDS) do truthy(f ~= "gm", "no group field in the weekly row") end
		play(1, 5, function(k) return k >= 1 and k <= 3 and { [CAT] = true } or {} end)
		Mock.SetServerTime(MONDAY + 8 * 7 * DAY + 20 * 3600)
		read({})
		local sec = Sec():Peek()
		isNil(sec.w[WEEK], "the week is folded")
		eq(Sec():Life(CAT).gm, 75)   -- M21.4: the shared lifetime record
		Mock.StepClock(60) read({})
		Sec():Roll(GetServerTime())
		eq(Sec():Life(CAT).gm, 75, "folded once")
	end)

	it("tells a note link from a proved one", function()
		guild(1, { [BOB] = "main: Cat" })
		Mock.Advance(5)
		A().Accounts:MarkDirty()
		local link = X():AccountLink(BOB)
		truthy(link, "a link from the note")
		falsy(link.proved, "only a note")
		eq(link.with[1], CAT)
	end)
end)

describe("SEC-02: a member's client keeps no cross signal", function()
	before_boot(setup(3))

	it("counts no alternation and saves nothing", function()
		falsy(start())
		for _, d in ipairs({ 0, 2, 4 }) do alternate(d) end
		isNil((Sec():Peek()))
		eq(#X():Candidates(SHADE), 0)
		eq(X().state.stats.alternations, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find('"1-00006', 1, true), "no alternation candidate saved")
		eq(#Mock.errors, 0)
	end)
end)
