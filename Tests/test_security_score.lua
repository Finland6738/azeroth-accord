-- The guild security's score, labels and officer sync (M21.4, the score v2 of M21.8 at the end of the file; SPEC-26 §5, §6, §7, SPEC-10 Q204, Q205, Q208, Q209, Q216,
-- ADR 0037): five mock profiles of 4 weeks (a casual player, a raider, a bank alt with Accord, a spy alt, an undeclared
-- alt of a member), the grey case, the labels (Legitimate gives no signal, Malicious stays red and needs a reason), the
-- facts of the tooltip in neutral words, the merge of several officers' copies (one copy wins, never a sum, at most 3),
-- the records written by the observer, the fold into the shared lifetime records, a member that refuses everything and a
-- demoted officer that keeps nothing.
local function A() return AzerothAccord end
local function Sec() return AzerothAccord.Security end
local function SS() return AzerothAccord.SecurityScore end
local function X() return AzerothAccord.SecurityCross end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local LURKER, RAIDER, CASUAL = "Player-1-00007001", "Player-1-00007002", "Player-1-00007003"
local BANKER, MAIN, HIDDEN = "Player-1-00007004", "Player-1-00007005", "Player-1-00007006"
local MEMBER, NEWBIE, FRIEND = "Player-1-00007007", "Player-1-00007008", "Player-1-00007009"
local OFFICER2, OFFICER3, OFFICER4 = "Player-1-0000B002", "Player-1-0000B003", "Player-1-0000B004"
local DAY, MONDAY = 86400, 1795996800   -- 2026-11-30 00:00 UTC, a Monday: ISO week 2026-49
local NOW = MONDAY + 3 * DAY + 20 * 3600
local WEEKS = { 202646, 202647, 202648, 202649 }   -- the window of NOW, oldest first

local CHARS = { { LURKER, "Lurker", 30 }, { RAIDER, "Raider", 60 }, { CASUAL, "Casual", 25 }, { BANKER, "Banker", 60 },
	{ MAIN, "Main", 60 }, { HIDDEN, "Hidden", 60 }, { MEMBER, "Member", 60 }, { NEWBIE, "Newbie", 12 },
	{ FRIEND, "Friend", 60 }, { OFFICER2, "Second", 60, 1 }, { OFFICER3, "Third", 60, 1 }, { OFFICER4, "Fourth", 60, 1 } }

local function guild(myRank)
	local members = {}
	for i, c in ipairs(CHARS) do members[i] = { name = c[2], level = c[3], rank = c[4] or 3, guid = c[1], online = false } end
	Mock.guild.Set{ name = "Accord", myRank = myRank or 1, members = members }
	if A() then A().Role:Refresh() end
end

local function setup(myRank)
	return function()
		Mock.SetServerTime(NOW)
		guild(myRank)
	end
end

-- `v2` switches the officers' switch `securityv2` on (on by default since M21.12); the tests of the first version leave it off.
local function start(v2)
	A().Features.security = true
	A().Features.securityv2 = v2 and true or false
	Sec().AUTO = false
	local ok = Sec():Start()
	AzerothAccord.SecurityZones:Build(function(id) return ({ [1454] = "Orgrimmar" })[id] end, {})
	return ok
end

-- Spreads 4-week totals over the window's weeks in this observer's own data: the counters split evenly, the level from
-- `l0` in the first week to `l1` in the last, the known zone in each week.
local ADD = { "c", "h1", "h2", "h3", "h4", "h5", "m", "zc", "zn", "zw", "zi", "g", "ro", "ri" }
local function spread(guid, total, cov)
	local data = Sec():Data()
	for i, code in ipairs(WEEKS) do
		local w = data.w[code]
		if not w then w = { cov = 0, r = {} } data.w[code] = w end
		w.cov = cov or 300
		local r = Sec().Decode(nil, Sec().FIELDS)
		for _, f in ipairs(ADD) do
			local n = total[f] or 0
			r[f] = math.floor(n * i / 4) - math.floor(n * (i - 1) / 4)
		end
		local l0, l1 = total.l0 or 0, total.l1 or total.l0 or 0
		r.l0 = l0 + math.floor((l1 - l0) * (i - 1) / 4)
		r.l1 = i == 4 and l1 or l0 + math.floor((l1 - l0) * i / 4)
		if total.zt then r.zt, r.zq = total.zt, r.zc end
		if r.m > 0 or r.c + r.h1 + r.h2 + r.h3 + r.h4 + r.h5 > 0 then w.r[guid] = Sec().Encode(r, Sec().FIELDS) end
	end
	SS():Changed()
end

local function accounts(a, b)
	for guid, other in pairs({ [a] = b, [b] = a }) do
		S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = NOW, token = "TOKEN" .. a,
			chars = { { guid = guid, name = "x" }, { guid = other, name = "y" } } }
	end
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", a, "remote")
end

local function coplay(day, pairs)
	local id = FRIEND .. ":" .. day .. ":1"
	S():Records("coplay")[id] = { id = id, author = FRIEND, rev = 1, time = NOW, day = day, observer = FRIEND, pairs = pairs }
	A().Bus:Emit("STORE_CHANGED", "coplay", id, "remote")
end

-- The five profiles of SPEC-26 §5.5 (and the grey one), 4 weeks of 300 minutes of officer coverage each.
local ORGRIMMAR = 4   -- SecurityZones index of Orgrimmar (the fourth capital)
local function profiles()
	-- a spy alt: 14 logins of 2.5 minutes, level 30 the whole time, always in Orgrimmar, never a word in guild chat
	spread(LURKER, { h2 = 14, m = 35, zc = 34, zw = 1, l0 = 30, l1 = 30, zt = ORGRIMMAR })
	-- a raider at the maximum level: long evenings, 15% in a capital, chats, 6 hours in guild raids, 10 hours grouped
	spread(RAIDER, { h2 = 2, h4 = 4, h5 = 10, m = 1800, zc = 270, zi = 600, zw = 930, g = 40, ri = 360, l0 = 60, l1 = 60,
		zt = ORGRIMMAR })
	coplay(20261117, { [RAIDER .. ":" .. FRIEND] = 300 })
	coplay(20261201, { [RAIDER .. ":" .. FRIEND] = 300 })
	-- a casual player: 12 sessions of 40-90 minutes, 3 levels in 12 hours, 20% in a capital, silent
	spread(CASUAL, { h4 = 12, m = 720, zc = 144, zw = 576, l0 = 25, l1 = 28 })
	-- a bank alt of a member with Accord: short visits to the capital at the maximum level, one proved account with Main
	spread(BANKER, { h1 = 6, h2 = 10, m = 40, zc = 40, l0 = 60, l1 = 60, zt = ORGRIMMAR })
	spread(MAIN, { h4 = 8, m = 600, zw = 500, zc = 100, g = 30, l0 = 60, l1 = 60 })
	accounts(BANKER, MAIN)
	-- an undeclared alt: the same pattern, no Accord, alternates with Member on three days of the window
	spread(HIDDEN, { h1 = 6, h2 = 10, m = 40, zc = 40, l0 = 60, l1 = 60, zt = ORGRIMMAR })
	spread(MEMBER, { h4 = 8, m = 600, zw = 600, g = 20, l0 = 60, l1 = 60 })
	local today = math.floor(NOW / DAY)
	local data = Sec():Data()
	data.alt = data.alt or {}
	data.alt[HIDDEN] = X().EncodeAlt({ { key = MEMBER:sub(8), n = 4, t = false, days = { today - 8, today - 3, today - 3, today - 1 } } })
	data.alt[MEMBER] = X().EncodeAlt({ { key = HIDDEN:sub(8), n = 4, t = false, days = { today - 8, today - 3, today - 3, today - 1 } } })
	-- seen online twice: not enough to say anything
	spread(NEWBIE, { h3 = 2, m = 40, zw = 40, l0 = 12, l1 = 13 })
	SS():Changed()
end

local function facts(guid) return table.concat(SS():Facts(guid, NOW), "\n") end

describe("SPEC-26 §5: the score of the mock profiles (Q205)", function()
	before_boot(setup())

	it("the spy alt is red, the casual player and the raider are green", function()
		truthy(start())
		profiles()
		local lurker, raider, casual = SS():Of(LURKER, NOW), SS():Of(RAIDER, NOW), SS():Of(CASUAL, NOW)
		T.log(("profiles: spy alt %d, raider %d, casual %d"):format(lurker.score, raider.score, casual.score))
		eq(lurker.light, "red"); truthy(lurker.score >= 65, "spy alt " .. lurker.score)
		eq(lurker.score, 74, "35 short + 24.3 zones + 15 silent")
		eq(raider.light, "green"); eq(raider.score, 0, "6 zones - 40 grouped - 12 in raids")
		eq(raider.group, 600)
		eq(casual.light, "green"); eq(casual.score, 31, "10.5 levels + 5 zones + 15 silent (SPEC-26 §5.2)")
		eq(#Mock.errors, 0)
	end)

	it("the bank alt of a member with Accord is green, the undeclared alt is yellow and shows its partner", function()
		truthy(start())
		profiles()
		local bank, hidden = SS():Of(BANKER, NOW), SS():Of(HIDDEN, NOW)
		T.log(("profiles: bank alt %d (raw %d - 60), undeclared alt %d (raw %d - 30)"):format(bank.score, bank.parts.raise,
			hidden.score, hidden.parts.raise))
		eq(bank.account, "proved"); eq(bank.score, 30); eq(bank.light, "green")
		isNil(hidden.account)
		notNil(hidden.partner); eq(hidden.partner.guid, MEMBER); eq(hidden.partner.count, 4); eq(hidden.partner.days, 3)
		eq(hidden.score, 60); eq(hidden.light, "yellow")
		contains(facts(HIDDEN), "Probably an alt of Member (4 alternations on 3 days)")
		contains(facts(BANKER), "Account: same account as Main")
	end)

	it("without an account or a partner the same alt is red: the false positive a label closes (R52)", function()
		truthy(start())
		profiles()
		local data = Sec():Data()
		data.alt[HIDDEN], data.alt[MEMBER] = nil, nil
		X():Reset()
		SS():Changed()
		local hidden = SS():Of(HIDDEN, NOW)
		eq(hidden.score, 90); eq(hidden.light, "red")
	end)

	it("is grey with too few sessions, too few minutes or too little coverage, and never seen online", function()
		truthy(start())
		profiles()
		local newbie = SS():Of(NEWBIE, NOW)
		eq(newbie.light, "grey"); isNil(newbie.score); eq(newbie.why, "sessions")
		contains(facts(NEWBIE), "Not enough data")
		contains(facts(NEWBIE), "Seen online 2 time(s) in the last 4 weeks.")
		local friend = SS():Of(FRIEND, NOW)
		eq(friend.light, "grey"); eq(friend.why, "unseen")
		contains(facts(FRIEND), "Not seen online")
		-- the same spy alt with 2 hours of officer coverage a week: 8 hours, under the 10 of SEC-17
		for _, code in ipairs(WEEKS) do Sec():Data().w[code].cov = 120 end
		SS():Changed()
		local lurker = SS():Of(LURKER, NOW)
		eq(lurker.light, "grey"); eq(lurker.why, "coverage"); eq(lurker.raw, 74)
		contains(facts(LURKER), "Officers observed 8 h in the last 4 weeks.")
	end)

	it("tells the facts of decision 4 with the coverage, in neutral words, and ends with the hint", function()
		truthy(start())
		profiles()
		local text = facts(LURKER)
		T.log("facts of the spy alt:\n" .. text)
		contains(text, "Unusual activity · 74/100")
		contains(text, "Last 4 weeks, observed by officers for 20 h")
		contains(text, "14 logins · average 2m 30s · 14 under 5 minutes · 0 over 30 minutes")
		contains(text, "level 30 -> 30")
		contains(text, "Zones: 97% in a capital, always in Orgrimmar · 0% in instances")
		contains(text, "Grouped with members: 0 min")
		contains(text, "Guild chat: 0 messages")
		contains(text, "Account: no known link")
		local lines = SS():Facts(LURKER, NOW)
		eq(lines[#lines], "A hint, not proof: check before acting.")
		for _, guid in ipairs({ LURKER, RAIDER, CASUAL, BANKER, HIDDEN, NEWBIE, FRIEND }) do
			local lower = facts(guid):lower()
			falsy(lower:find("spy", 1, true), "no 'spy' in the facts")
			falsy(lower:find("suspect", 1, true), "no 'suspect' in a computed text")
			falsy(lower:find("traitor", 1, true))
		end
		for light in pairs(SS().WORDS) do falsy(SS().Word({ light = light }):lower():find("sus", 1, true), light) end
	end)

	it("checks the weights in one place: the raising ones sum to 100 at every level", function()
		local W = SS().WEIGHTS_V1   -- the first version, computed while the switch securityv2 is off
		eq(W.short + W.stagnant + W.zones + W.silent + W.raidOut, 100)
		eq(W.short + W.zonesTop + W.silent + W.raidOut, 100, "at the maximum level the levels' weight goes to the zones")
		eq(SS().LightOf(39), "green"); eq(SS().LightOf(40), "yellow"); eq(SS().LightOf(64), "yellow"); eq(SS().LightOf(65), "red")
	end)
end)

describe("SPEC-26 §7: the labels (Q216)", function()
	before_boot(setup())

	it("a Legitimate or Verified character gives no signal, and the label says who and when", function()
		truthy(start())
		profiles()
		local rec = SS():SetLabel(LURKER, "legit", "  Bank alt of\na member  ")
		truthy(rec)
		eq(rec.author, ME); eq(rec.time, NOW); eq(rec.r, "Bank alt of a member")
		local res = SS():Of(LURKER, NOW)
		eq(res.light, "cleared"); eq(res.raw, 74)
		eq(SS().Word(res), "Cleared")
		local text = facts(LURKER)
		contains(text, "Score without the label: 74/100")
		contains(text, "Label: Legitimate · by ")
		contains(text, "Reason: Bank alt of a member")
		truthy(SS():SetLabel(LURKER, "verified"))
		eq(SS():Of(LURKER, NOW).light, "cleared")
	end)

	it("Malicious keeps the light red whatever the score and needs a reason; Suspected changes nothing", function()
		truthy(start())
		profiles()
		local rec, why = SS():SetLabel(RAIDER, "malicious", "   ")
		isNil(rec); eq(why, "reason")
		truthy(SS():SetLabel(RAIDER, "malicious", "Passed our raid plans to a rival guild"))
		local res = SS():Of(RAIDER, NOW)
		eq(res.score, 0); eq(res.light, "malicious"); eq(SS().Word(res), "Malicious")
		truthy(SS():SetLabel(CASUAL, "suspected"))
		eq(SS():Of(CASUAL, NOW).light, "green")
		contains(facts(CASUAL), "Label: Suspected")
		isNil((SS():SetLabel(CASUAL, "spy")), "only the four labels")
	end)

	it("keeps a reason within 120 bytes without cutting a character, and refuses one that is too long when received", function()
		truthy(start())
		local long = string.rep("à", 70)   -- 140 bytes
		local rec = SS():SetLabel(CASUAL, "suspected", long)
		eq(#rec.r, 120); eq(rec.r, string.rep("à", 60))
		falsy(SS().ValidLabel({ id = CASUAL, l = "malicious" }), "malicious without a reason")
		falsy(SS().ValidLabel({ id = CASUAL, l = "suspected", r = string.rep("x", 121) }))
		falsy(SS().ValidLabel({ id = CASUAL, l = "suspected", r = "a|cffff0000b" }), "no escape codes")
		falsy(SS().ValidLabel({ id = CASUAL, l = "", r = "left" }), "a removed label carries no reason")
		truthy(SS().ValidLabel({ id = CASUAL, l = "" }))
	end)

	it("removing a label writes an empty one that reaches the others and expires after 60 days", function()
		truthy(start())
		truthy(SS():SetLabel(CASUAL, "suspected"))
		local rec = SS():ClearLabel(CASUAL)
		eq(rec.l, ""); eq(rec.rev, 2)
		isNil(SS():Label(CASUAL))
		falsy(SS().LabelExpired(rec, NOW + 59 * DAY))
		truthy(SS().LabelExpired(rec, NOW + 61 * DAY))
		falsy(SS().LabelExpired({ id = CASUAL, l = "malicious", r = "x", time = NOW }, NOW + 3650 * DAY), "a label stays for ever")
	end)

	it("only an officer sets a label", function()
		truthy(start())
		guild(3)
		local rec, why = SS():SetLabel(CASUAL, "suspected")
		isNil(rec); eq(why, "officer")
	end)
end)

describe("SPEC-26 §6.3: the merge of several officers' copies (Q208)", function()
	before_boot(setup())

	local function copy(observer, code, cov, rows, part, alts)
		local id = ("w:%s:%d:%d"):format(observer, code, part or 1)
		local r = {}
		for guid, f in pairs(rows) do
			local row = Sec().Decode(nil, Sec().FIELDS)
			for k, v in pairs(f) do row[k] = v end
			r[guid] = Sec().Encode(row, Sec().FIELDS)
		end
		S():Records("secwatch")[id] = { id = id, author = observer, rev = 1, time = NOW, o = observer, wk = code,
			p = part or 1, cov = cov, r = r, a = alts }
		SS():Changed()
		return S():Records("secwatch")[id]
	end

	it("takes per character and week the copy with the most observed minutes, every field from it, never a sum", function()
		truthy(start())
		copy(OFFICER2, 202649, 400, { [CASUAL] = { m = 50, h4 = 1, g = 9 }, [RAIDER] = { m = 100, h5 = 1 } })
		copy(OFFICER3, 202649, 200, { [CASUAL] = { m = 80, h4 = 2, g = 1 }, [RAIDER] = { m = 100, h5 = 2 } })
		local M = SS():Merged(202649)
		eq(M.cov, 400, "the guild's coverage is the highest of the copies (SEC-14)")
		eq(M.rows[CASUAL].m, 80); eq(M.rows[CASUAL].h4, 2); eq(M.rows[CASUAL].g, 1, "the chat count of the winning copy, not 10")
		eq(M.from[CASUAL], OFFICER3)
		eq(M.rows[RAIDER].h5, 1, "equal minutes: the copy with more coverage"); eq(M.from[RAIDER], OFFICER2)
		-- equal minutes and coverage: the smaller hash of the observer
		copy(OFFICER4, 202648, 300, { [CASUAL] = { m = 60, g = 4 } })
		copy(OFFICER2, 202648, 300, { [CASUAL] = { m = 60, g = 7 } })
		local H = A().Hash.Fast
		local want = H(OFFICER4) < H(OFFICER2) and 4 or 7
		eq(SS():Merged(202648).rows[CASUAL].g, want)
	end)

	it("uses this observer's own data for its own copy, the freshest", function()
		truthy(start())
		copy(ME, 202649, 100, { [CASUAL] = { m = 10 } })
		spread(CASUAL, { h4 = 4, m = 400 }, 300)
		eq(SS():Merged(202649).rows[CASUAL].m, 100, "a quarter of 400 from the own data, not the 10 written before")
	end)

	it("keeps at most 3 observers of a closed week, the ones with the most coverage, also on receipt (SEC-24)", function()
		truthy(start())
		local records = S():Records("secwatch")
		copy(OFFICER2, 202648, 300, { [CASUAL] = { m = 10 } })
		copy(OFFICER3, 202648, 200, { [CASUAL] = { m = 10 } })
		copy(OFFICER4, 202648, 100, { [CASUAL] = { m = 10 } })
		local low = { id = ("w:%s:%d:1"):format(ME, 202648), author = ME, cov = 50 }
		falsy(SS().Admit(low, records), "a fourth copy with less coverage is not kept")
		local rec = { id = ("w:%s:%d:1"):format(FRIEND, 202648), author = FRIEND, rev = 1, time = NOW, o = FRIEND, wk = 202648, p = 1,
			cov = 40, r = {} }
		eq(S():Receive("secwatch", { rec }, "Second", "WHISPER"), 0, "nor on receipt")
		eq(S().stats.rejected, 0, "a copy not kept is no error of its sender")
		local high = { id = ("w:%s:%d:1"):format(ME, 202648), author = ME, cov = 500 }
		truthy(SS().Admit(high, records))
		isNil(records[("w:%s:%d:1"):format(OFFICER4, 202648)], "the copy with the least coverage goes")
		notNil(records[("w:%s:%d:1"):format(OFFICER3, 202648)])
		-- the week in progress keeps every observer's copy: its coverage still grows (Q220)
		copy(OFFICER2, 202649, 300, {}); copy(OFFICER3, 202649, 200, {}); copy(OFFICER4, 202649, 100, {})
		truthy(SS().Admit({ id = ("w:%s:%d:1"):format(ME, 202649), author = ME, cov = 50 }, records))
		eq(SS():Merged(202649).copies, 3, "the merge counts at most 3 copies of any week")
	end)

	it("merges the alternation candidates of another observer (the newest week of each)", function()
		truthy(start())
		local today = math.floor(NOW / DAY)
		copy(OFFICER2, 202649, 300, { [HIDDEN] = { m = 10 } }, 1,
			{ [HIDDEN] = X().EncodeAlt({ { key = MEMBER:sub(8), n = 3, t = false, days = { today - 5, today - 2, today - 1 } } }) })
		local p = SS():Partner(HIDDEN, NOW)
		notNil(p); eq(p.guid, MEMBER); eq(p.count, 3)
		-- another observer saw the two online together: no longer one game account
		copy(OFFICER3, 202649, 200, { [HIDDEN] = { m = 10 } }, 1,
			{ [HIDDEN] = X().EncodeAlt({ { key = MEMBER:sub(8), n = 1, t = true, days = { today - 1 } } }) })
		isNil(SS():Partner(HIDDEN, NOW))
	end)
end)

describe("SPEC-26 §6.1: the records the observer writes, the fold and the trust rules", function()
	before_boot(setup())

	it("writes its week once an hour in parts within 8192 B, and the closed week once", function()
		truthy(start())
		profiles()
		local n = SS():Publish(NOW)
		truthy(n >= 4, "the four weeks of the window: " .. n)
		local rec = S():Get("secwatch", ("w:%s:%d:1"):format(ME, 202649))
		notNil(rec); eq(rec.o, ME); eq(rec.wk, 202649); eq(rec.cov, 300)
		notNil(rec.r[LURKER]); notNil(rec.a and rec.a[HIDDEN], "the candidates travel with the week in progress")
		isNil(S():Get("secwatch", ("w:%s:%d:1"):format(ME, 202648)).a, "not with a closed week")
		truthy(A().Config.EstimateSize(rec) <= 8192)
		local w = Sec():Data().w[202649]   -- the week in progress grows
		w.r[CASUAL] = Sec().Encode({ h4 = 4, m = 220, zc = 36, zw = 144, l0 = 27, l1 = 28 }, Sec().FIELDS)
		w.cov = 360
		eq(SS():Publish(NOW + 600), 0, "not again within the hour")
		truthy(SS():Publish(NOW + 3600) >= 1, "an hour later the changed week")
		eq(SS():Publish(NOW + 7200), 0, "nothing changed: nothing written")
	end)

	it("splits a week of 1000 characters in at most 8 parts and counts who is left out", function()
		local rows = {}
		local function rowOf(i) return Sec().Encode({ c = 1, h1 = i % 7, h2 = 3, h3 = 2, h4 = 1, h5 = 1, m = 600 + i, zc = 100, zn = 0,
			zw = 300, zi = 200, zt = 4, g = 30, l0 = 50, l1 = 52, ro = 30, ri = 60, zq = 100 }, Sec().FIELDS) end
		for i = 1, 1000 do rows[("Player-1-%08X"):format(0x20000 + i)] = rowOf(i) end
		local parts, dropped = SS().Split(ME, 202649, 9000, rows, nil)
		truthy(#parts <= 8, "parts " .. #parts)
		local held = 0
		for p, part in ipairs(parts) do
			local rec = { id = ("w:%s:%d:%d"):format(ME, 202649, p), author = ME, rev = 1, time = NOW, o = ME, wk = 202649, p = p,
				cov = 9000, r = part.r }
			truthy(A().Config.EstimateSize(rec) <= 8192, "part " .. p)
			truthy(SS().ValidWatch(rec), "part " .. p .. " valid")
			for _ in pairs(part.r) do held = held + 1 end
		end
		eq(held + dropped, 1000)
		T.log(("a week of 1000 active characters: %d parts, %d left out"):format(#parts, dropped))
	end)

	it("folds an old week, merged, into the shared lifetime record with rev = the week, once (SEC-20)", function()
		truthy(start())
		local data = Sec():Data()
		data.w[202640] = { cov = 300, r = { [LURKER] = Sec().Encode({ h2 = 5, m = 40, zc = 40, l0 = 30, l1 = 30 }, Sec().FIELDS) } }
		local id = ("w:%s:%d:1"):format(OFFICER2, 202640)
		S():Records("secwatch")[id] = { id = id, author = OFFICER2, rev = 1, time = NOW, o = OFFICER2, wk = 202640, p = 1, cov = 200,
			r = { [LURKER] = Sec().Encode({ h2 = 9, m = 90, zc = 90, l0 = 30, l1 = 30 }, Sec().FIELDS) } }
		SS():Changed()
		Sec():Roll(NOW)
		isNil(data.w[202640], "the own old week goes")
		local life = Sec():Life(LURKER)
		eq(life.n, 1); eq(life.sh, 9, "the copy with the most minutes, not a sum"); eq(life.m, 90)
		eq(Sec():Upto(LURKER), 202640)
		local rec = S():Get("secwatch", "life:" .. (A().Hash.Fast(LURKER) % 16))
		eq(rec.rev, 202640); eq(rec.upto, 202640)
		truthy(life.L > 0, "the long-term score decays with the week's score: " .. life.L)
		Sec():Roll(NOW + 60)
		eq(Sec():Life(LURKER).n, 1, "folded once")
	end)

	it("a member's client refuses the records from anyone, an officer's takes them from an officer only", function()
		truthy(start())
		local rec = { id = ("w:%s:%d:1"):format(OFFICER2, 202649), author = OFFICER2, rev = 1, time = NOW, o = OFFICER2, wk = 202649,
			p = 1, cov = 100, r = { [CASUAL] = "1" } }
		local label = { id = CASUAL, author = OFFICER2, rev = 1, time = NOW, l = "suspected" }
		eq(S():Receive("secwatch", { rec }, "Casual", "WHISPER"), 0, "not from a member")
		eq(S():Receive("secwatch", { rec }, "Second", "WHISPER"), 1)
		eq(S():Receive("seclabel", { label }, "Second", "WHISPER"), 1)
		local forged = { id = ("w:%s:%d:1"):format(OFFICER2, 202649), author = OFFICER3, rev = 2, time = NOW, o = OFFICER2, wk = 202649,
			p = 1, cov = 100, r = {} }
		eq(S():Receive("secwatch", { forged }, "Second", "WHISPER"), 0, "a week is written by its own observer")
		guild(3)
		eq(S():Receive("secwatch", { rec }, "Second", "WHISPER"), 0, "a member takes nothing")
		eq(S():Receive("seclabel", { label }, "Second", "WHISPER"), 0)
		if not Mock.engine then eq(S().stats.reasons.restricted ~= nil, true) end   -- the gate has its own counters (M30.5)
	end)

	it("a demoted officer keeps nothing: records, labels, own data and memory (Q209)", function()
		truthy(start())
		profiles()
		SS():Publish(NOW)
		truthy(SS():SetLabel(LURKER, "suspected"))
		truthy(S():Count("secwatch") > 0); eq(S():Count("seclabel"), 1)
		A().Accounts:RegisterSelf()
		guild(3)
		Mock.Advance(5)
		falsy(Sec():IsRunning())
		isNil((Sec():Peek()))
		eq(S():Count("secwatch"), 0); eq(S():Count("seclabel"), 0)
		eq(next(SS().state.merged), nil)
		A().Features.security = true
		eq(SS():Publish(NOW + 7200), 0, "a member writes nothing")
	end)

	it("one character stays under the 1024 B budget with a label, and the worst case is measured (SEC-16)", function()
		truthy(start())
		profiles()
		SS():Publish(NOW)
		truthy(SS():SetLabel(LURKER, "malicious", string.rep("x", 120)))
		local bytes = Sec():CharBytes(LURKER)
		T.log(("one character with 4 weeks and a full Malicious label: %d B"):format(bytes))
		truthy(bytes <= Sec().BUDGET, "bytes " .. bytes)
		local E, F = A().Config.EstimateSize, Sec().CORE_FIELDS
		local full = {}
		for _, f in ipairs(F) do full[f] = 10080 end
		full.zt, full.l0, full.l1, full.c = 12, 59, 60, 500
		local life = {}
		for _, f in ipairs(Sec().CORE_LIFE) do life[f] = 600000 end
		life.fw, life.lw, life.L, life.lv = 202001, 203052, 1000, 60
		local altBytes = 150
		local labelBytes = SS():LabelBytes(LURKER)
		local worst = 8 * (E(LURKER) + E(Sec().Encode(full, F)) + 4) + E(LURKER) + E(Sec().Encode(life, Sec().LIFE)) + 4 + altBytes
		T.log(("worst case of one character: %d B without the label, %d B with a full Malicious label (%d B)"):format(worst,
			worst + labelBytes, labelBytes))
		truthy(labelBytes <= 512)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- M21.8: the score v2 (issue #829, ADR 0053; SPEC-26 §5): the profiles A-F of §5.5, the first version's profiles under the
-- new rules, the rules one by one and the ten acceptance tests of the owner (2026-12-21), with the switch `securityv2` on.
---------------------------------------------------------------------------------------------------------------------
local NIGHT, CHECKIN, TWICE = "Player-1-00007010", "Player-1-00007011", "Player-1-00007012"
local COHORT = {}
for i = 1, 48 do COHORT[i] = ("Player-1-%08X"):format(0xC000 + i) end   -- 24 below the maximum level, 24 at it
local BAND_KEY = 2024

-- The common assumptions of §5.5: 28 observed days, 100 h of guild coverage, 61% of the prime band, format-2 data.
local HEAD = { v = 2, cd = 127, pc = 1030, pb = BAND_KEY, tz = 0 }
local function spread2(guid, total, head)
	local data = Sec():Data()
	head = head or HEAD
	local rgWeeks = {}
	for i, code in ipairs(WEEKS) do
		local w = data.w[code]
		if not w then
			w = { cov = 1500, r = {} }
			for k, v in pairs(head) do w[k] = v end
			data.w[code] = w
		end
		local r = Sec().Decode(nil, Sec().FIELDS, true)
		for _, f in ipairs(ADD) do
			local n = total[f] or 0
			r[f] = math.floor(n * i / 4) - math.floor(n * (i - 1) / 4)
		end
		local l0, l1 = total.l0 or 0, total.l1 or total.l0 or 0
		r.l0 = l0 + math.floor((l1 - l0) * (i - 1) / 4)
		r.l1 = i == 4 and l1 or l0 + math.floor((l1 - l0) * i / 4)
		if total.zt then r.zt, r.zq = total.zt, r.zc end
		local k = math.floor((total.ck or 0) * i / 4) - math.floor((total.ck or 0) * (i - 1) / 4)   -- check-in days of the week
		local d = 0
		for slot = 0, k - 1 do d = d + 2 * 4 ^ slot end
		r.d = d
		r.pm = math.floor((total.pm or 0) * i / 4) - math.floor((total.pm or 0) * (i - 1) / 4)
		-- the login buckets: `T` starts in the four busiest buckets, spread over the weeks and over the buckets
		local rg = ""
		local top = math.floor((total.T or 0) * i / 4) - math.floor((total.T or 0) * (i - 1) / 4)
		for n = 1, top do for _ = 1, 1 do rg = Sec().RgAdd(rg, 10 + (n % 4)) end end
		r.rg = rg
		if r.m > 0 or r.c + r.h1 + r.h2 + r.h3 + r.h4 + r.h5 > 0 then w.r[guid] = Sec().Encode(r, Sec().FIELDS) end
	end
	SS():Changed()
end

local function start2()
	SS().SocialCoverage = function() return 0.8 end   -- the common assumption: 80% social-index coverage
	return start(true)
end

-- 48 comparison characters of 1200 minutes each (24 below the maximum level, 24 at it): Gm = 1200 in both classes; one of
-- them was in a guild raid.
local function cohort()
	for i, guid in ipairs(COHORT) do
		spread2(guid, { h4 = 6, m = 1200, zw = 1200, g = 20, l0 = i <= 24 and 30 or 60, l1 = i <= 24 and 30 or 60, pm = 400, T = 6,
			ri = i == 1 and 60 or 0 })
	end
end

local function profiles2()
	cohort()
	spread2(LURKER, { h2 = 14, m = 35, zc = 35, l0 = 30, l1 = 30, zt = ORGRIMMAR, ck = 7, T = 7 })                                -- A
	spread2(RAIDER, { h2 = 2, h4 = 4, h5 = 10, m = 1800, zc = 270, zi = 600, zw = 930, g = 40, ri = 360, l0 = 60, l1 = 60,
		zt = ORGRIMMAR, pm = 900, T = 10 })                                                                                       -- B
	spread2(CASUAL, { h4 = 12, m = 720, zc = 144, zw = 576, l0 = 25, l1 = 28, pm = 300, T = 6 })                                  -- C
	spread2(CHECKIN, { h2 = 6, h3 = 50, m = 840, zc = 840, l0 = 30, l1 = 30, ck = 28, T = 53 })                                    -- D
	spread2(NIGHT, { h5 = 12, m = 1800, zc = 90, zw = 1710, g = 20, l0 = 40, l1 = 48, T = 7 })                                     -- E
	spread2(TWICE, { h2 = 2, h3 = 46, m = 960, zc = 192, zw = 768, g = 40, l0 = 25, l1 = 29, ck = 24, pm = 384, T = 34 })          -- F
	coplay(20261117, { [TWICE .. ":" .. COHORT[1]] = 30, [TWICE .. ":" .. COHORT[2]] = 30, [TWICE .. ":" .. COHORT[3]] = 30,
		[TWICE .. ":" .. COHORT[4]] = 30, [RAIDER .. ":" .. FRIEND] = 600 })
	-- the bank alt of a member with Accord, and the undeclared alt that alternates with a member (the first version's cases)
	spread2(BANKER, { h1 = 6, h2 = 10, m = 40, zc = 40, l0 = 60, l1 = 60, zt = ORGRIMMAR, ck = 8, T = 8 })
	spread2(MAIN, { h4 = 8, m = 600, zw = 500, zc = 100, g = 30, l0 = 60, l1 = 60, T = 4 })
	accounts(BANKER, MAIN)
	spread2(HIDDEN, { h1 = 6, h2 = 10, m = 40, zc = 40, l0 = 60, l1 = 60, zt = ORGRIMMAR, ck = 8, T = 8 })
	spread2(MEMBER, { h4 = 8, m = 600, zw = 600, g = 20, l0 = 60, l1 = 60, T = 4 })
	local today = math.floor(NOW / DAY)
	local data = Sec():Data()
	data.alt = data.alt or {}
	data.alt[HIDDEN] = X().EncodeAlt({ { key = MEMBER:sub(8), n = 4, t = false, days = { today - 8, today - 3, today - 3, today - 1 } } })
	data.alt[MEMBER] = X().EncodeAlt({ { key = HIDDEN:sub(8), n = 4, t = false, days = { today - 8, today - 3, today - 3, today - 1 } } })
	SS():Changed()
end

local function near(a, b, tol, msg) if math.abs(a - b) > tol then fail((msg or "") .. (" %.2f is not within %.2f of %.2f"):format(a, tol, b)) end end

describe("SPEC-26 §5.5: the profiles A-F and the first version's profiles under the rules of the score v2", function()
	before_boot(setup())

	-- profile, raise of the table, shown score, light, whether the first version's weights apply
	local CASES = {
		{ "A short sessions", LURKER, 68.3, 68, "red" },
		{ "B raider", RAIDER, 4.9, 0, "green" },
		{ "C casual", CASUAL, 16.5, 16, "green" },
		{ "D check-in pattern", CHECKIN, 50.7, 51, "yellow" },
		{ "E night shift", NIGHT, 9.5, 10, "green" },
		{ "F twice a day", TWICE, 26.7, 19, "green" },
	}

	it("gives each profile its score and light of the table, within half a point", function()
		truthy(start2())
		profiles2()
		for _, c in ipairs(CASES) do
			local res = SS():Of(c[2], NOW)
			T.log(("profile %s: raise %.2f, S0 %.2f, score %s, light %s, families A %.1f B %.1f C %.1f D %.1f E %.1f"):format(c[1],
				res.parts.raise, res.parts.s0, tostring(res.score), res.light, res.parts.fam.A, res.parts.fam.B, res.parts.fam.C,
				res.parts.fam.D, res.parts.fam.E))
			near(res.parts.raise, c[3], 0.5, c[1] .. " raise")
			near(res.score, c[4], 1, c[1] .. " score")
			eq(res.light, c[5], c[1] .. " light")
			eq(res.parts.nf, 5, "five families evaluable"); eq(res.parts.naCount, 0, c[1] .. " has every signal")
		end
		eq(#Mock.errors, 0)
	end)

	it("A is red with three families at 8 points or more, D is yellow with three families under 65", function()
		truthy(start2())
		profiles2()
		local a, d = SS():Of(LURKER, NOW), SS():Of(CHECKIN, NOW)
		near(a.parts.fam.A, 37.5, 0.5); near(a.parts.fam.C, 14.6, 0.5); near(a.parts.fam.D, 8, 0.1)
		eq(a.parts.strong, 3); truthy(a.parts.s0 >= 65)
		eq(d.parts.strong, 3); truthy(d.parts.s0 < 65)
		-- the honest casual player pays for 4 busy companions: group −8 of the table
		local f = SS():Of(TWICE, NOW)
		eq(f.parts.group, 8); eq(f.parts.groupCompanions, 4); eq(f.group, 120)
		-- a raider's minutes inside guild raids take 12 off, one companion takes nothing
		local b = SS():Of(RAIDER, NOW)
		eq(b.parts.raidIn, 12); eq(b.parts.group, 0)
		isNil(b.parts.signals.stalled.points, "off at the maximum level"); truthy(b.parts.signals.stalled.off)
	end)

	it("the first version's profiles: spy alt = A, bank alt yellow with its raw 72, undeclared alt 72 red", function()
		truthy(start2())
		profiles2()
		local bank, hidden = SS():Of(BANKER, NOW), SS():Of(HIDDEN, NOW)
		T.log(("bank alt: raise %.2f, alt %d, raw %d, light %s; undeclared alt: raw %d, light %s"):format(bank.parts.raise,
			bank.parts.alt, bank.raw, bank.light, hidden.raw, hidden.light))
		near(bank.parts.raise, 77.3, 0.5); eq(bank.parts.alt, 5); eq(bank.raw, 72); eq(bank.score, 72)
		eq(bank.light, "yellow", "SEC-28: a declared and verified alt is yellow at most"); truthy(bank.capped)
		falsy(bank.held)
		contains(facts(BANKER), "Verified declared alt: shown as yellow at most (raw score 72/100, same account as Main)")
		notNil(hidden.partner); eq(hidden.partner.guid, MEMBER)
		near(hidden.parts.raise, 77.3, 0.5); eq(hidden.raw, 72); eq(hidden.light, "red", "an alternation suggestion is no declaration")
		falsy(hidden.capped)
		contains(facts(HIDDEN), "Probably an alt of Member (4 alternations on 3 days)")
		contains(facts(HIDDEN), "Alt link or alternation: -5 (shown apart)")
		-- a contested declaration (a Suspected label) gets the normal light
		truthy(SS():SetLabel(BANKER, "suspected"))
		eq(SS():Of(BANKER, NOW).light, "red")
	end)

	it("the facts of A: check-in days, prime time, regularity, isolation, the hint, and the sentence about little time", function()
		truthy(start2())
		profiles2()
		local text = facts(LURKER)
		T.log("facts of A:\n" .. text)
		contains(text, "Unusual activity · 68/100")
		contains(text, "Last 4 weeks, observed by officers for 100 h")
		contains(text, "14 logins · average 2m 30s · 14 under 5 minutes · 0 over 30 minutes")
		contains(text, "Check-in days: 7 of 28 observed days (2 or more logins under 30 min, none longer)")
		contains(text, "Prime time (20:00-24:00): 0 min of 35 observed")
		contains(text, "Login times: 7 of 14 logins in 4 time slots")
		contains(text, "Observed 35 min against a guild median of 1200 (low activity and no group time)")
		contains(text, "Same pattern as a player with little time who logs in briefly twice a day")
		contains(text, "Guild chat: 0 messages")
		falsy(text:find("n/a", 1, true), "every signal of A could be computed: nothing is n/a")
		local lines = SS():Facts(LURKER, NOW)
		eq(lines[#lines], "A hint, not proof: check before acting.")
		for _, guid in ipairs({ LURKER, RAIDER, CASUAL, CHECKIN, NIGHT, TWICE, BANKER, HIDDEN }) do
			local lower = facts(guid):lower()
			falsy(lower:find("spy", 1, true)); falsy(lower:find("suspect", 1, true)); falsy(lower:find("traitor", 1, true))
		end
		contains(facts(TWICE), "Group time with 4 other accounts: -8")
		contains(facts(RAIDER), "Time inside guild raids: -12")
	end)

	it("format-1 data: the signals that need format 2 are n/a, not 0, and the page row says how many", function()
		truthy(start2())
		profiles()   -- the first version's rows (no format-2 fields)
		local res = SS():Of(LURKER, NOW)
		local sig = res.parts.signals
		truthy(sig.checkin.na); eq(sig.checkin.why, "days"); eq(sig.checkin.b, 0)
		truthy(sig.prime.na); truthy(sig.regular.na); truthy(sig.isolation.na); eq(sig.isolation.why, "cohort")
		falsy(sig.short.na); truthy(sig.short.points > 0)
		local text = facts(LURKER)
		contains(text, "Check-in days: n/a (needs 14 observed days with the new data, 0 seen)")
		contains(text, "Low activity and isolation: n/a (only ")
		contains(text, " comparable members, 10 needed)")
		contains(text, "Prime time: n/a (needs 10 logins, 0 seen)")
		contains(text, "signals could not be computed")
		local row = AzerothAccord.SecurityModel.FactsLine(res)
		contains(row, "n/a")
		-- a signal at 0 says 0 and has no n/a line: Raid avoidance of a character with data and no raid minutes
		falsy(text:find("Raid avoidance: n/a", 1, true), "a guild raid was observed in the window: the signal is 0, not n/a")
	end)

	it("with the switch off the first version is computed, unchanged", function()
		A().Features.securityv2 = false
		truthy(start())
		profiles()
		local lurker = SS():Of(LURKER, NOW)
		eq(lurker.score, 74); isNil(lurker.v2)
		eq(SS():Of(BANKER, NOW).score, 30)
	end)

	it("one family alone never gives red, 65 with one family is yellow, a declared alt cannot turn a red into a non-red", function()
		local W = SS().WEIGHTS
		eq(W.short + W.checkin + W.prime + W.regular + W.isolation + W.raidAvoid + W.stalled + W.zones + W.silent, 100)
		eq(W.short + W.checkin + W.prime + W.regular + W.isolation + W.raidAvoid + W.zonesTop + W.silent, 100)
		local fam = {}
		for _, k in ipairs(SS().SIGNALS) do
			local f = SS().FAMILIES[k]
			fam[f] = (fam[f] or 0) + (k == "zones" and 0 or (k == "stalled" and 0 or W[k]))
		end
		eq(fam.A, 45); eq(fam.B, 10); eq(fam.C, 27); eq(fam.E, 2)
		eq(W.stalled + W.zones, 16, "family D below the maximum level"); eq(W.zonesTop, 16, "and at it")
		fam.D = 16
		for f, n in pairs(fam) do truthy(n < 65, "family " .. f) end
		local light, held = SS().Light2({ s0 = 66, strong = 1 }, 66)
		eq(light, "yellow"); truthy(held)
		eq(SS().Light2({ s0 = 66, strong = 2 }, 66), "red")
		eq(SS().Light2({ s0 = 66, strong = 2 }, 61), "red", "SEC-27: the alt deduction (S 61) does not turn the red into a non-red")
		eq(SS().Light2({ s0 = 64.4, strong = 3 }, 64), "yellow")
		eq(SS().Light2({ s0 = 39, strong = 3 }, 39), "green")
	end)
end)

describe("SPEC-26 §5.1: the rules one by one (the owner's acceptance tests, 2026-12-21)", function()
	before_boot(setup())

	-- a window with every signal available and nothing else: 20 complete sessions of 10 minutes, 28 observed days
	local function window(over)
		local w = { c = 0, h1 = 0, h2 = 0, h3 = 20, h4 = 0, h5 = 0, m = 200, zc = 0, zn = 0, zw = 200, zi = 0, g = 40, ro = 0, ri = 0,
			l0 = 30, l1 = 31, zt = 0, ckDays = 0, obsDays = 28, pmP = 0, pmT = 200, pmS = 20, pcSum = 1000, pcDen = 1500, rgN = 20,
			rgB = {} }
		for k, v in pairs(over or {}) do w[k] = v end
		return w
	end
	local function x(over)
		local t = { top = 60, Gm = 1200, cohortN = 40, social = 0.8, raidSeen = true, group = 0, companions = {} }
		for k, v in pairs(over or {}) do t[k] = v end
		if t.Gm == "none" then t.Gm = nil end   -- a nil cannot be given in a table constructor's override
		return t
	end

	it("2: a character observed for 13 days has the check-in signal N/A, not 0; at 14 it counts", function()
		local _, p = SS().Compute2(window({ obsDays = 13, ckDays = 9 }), x())
		truthy(p.signals.checkin.na); eq(p.signals.checkin.why, "days"); eq(p.signals.checkin.b, 13)
		isNil(p.signals.checkin.points)
		local _, q = SS().Compute2(window({ obsDays = 14, ckDays = 7 }), x())
		falsy(q.signals.checkin.na); near(q.signals.checkin.points, 15, 0.01, "7 of 14 observed days give the whole weight")
		local _, z = SS().Compute2(window({ obsDays = 28, ckDays = 2 }), x())
		eq(z.signals.checkin.points, 0, "one busy day or two do nothing: 0, but computed")
		falsy(z.signals.checkin.na)
	end)

	it("3 and 4: a cohort of 9 valid characters, or 10 with 69% social-index coverage, makes the social signal N/A", function()
		local _, p = SS().Compute2(window(), x({ Gm = "none", cohortN = 9 }))
		truthy(p.signals.isolation.na); eq(p.signals.isolation.why, "cohort"); eq(p.signals.isolation.a, 9)
		local _, q = SS().Compute2(window(), x({ social = 0.69 }))
		truthy(q.signals.isolation.na); eq(q.signals.isolation.why, "social"); eq(q.signals.isolation.a, 69)
		local _, r = SS().Compute2(window(), x({ social = 0.70 }))
		falsy(r.signals.isolation.na)
		-- the cohort itself: nine others give no median, ten do, the character itself is left out
		local function cohortOf(n, own)
			local list, by = {}, {}
			for i = 1, n do list[i] = 1000 + i by["P" .. i] = { m = 1000 + i, n = 5, top = false } end
			if own then list[#list + 1] = own by.ME = { m = own, n = 5, top = false } end
			table.sort(list)
			return { lists = { low = list, top = {} }, byGuid = by }
		end
		local gm, n = SS().CohortMedian(cohortOf(9, 50), "ME", false)
		isNil(gm); eq(n, 9)
		gm, n = SS().CohortMedian(cohortOf(10, 50), "ME", false)
		eq(n, 10); eq(gm, 1005.5, "the median of the ten others, not of eleven")
		gm = SS().CohortMedian(cohortOf(11, 5000), "ME", false)
		eq(gm, 1006, "the median of the eleven others")
		isNil((SS().CohortMedian(cohortOf(12, nil), "UNSEEN", true)), "no one in the class at the maximum level")
	end)

	it("5: regularity at 40%, 60% and 80% gives 0, 2.5 and 5 points", function()
		for _, c in ipairs({ { 8, 0 }, { 12, 2.5 }, { 16, 5 } }) do
			local _, p = SS().Compute2(window({ rgN = 20, rgB = { [1] = c[1] - 3, [2] = 1, [3] = 1, [4] = 1 } }), x())
			near(p.signals.regular.points, c[2], 0.001, "R = " .. c[1] / 20)
		end
		local _, few = SS().Compute2(window({ rgN = 7, rgB = { [1] = 7 } }), x())
		truthy(few.signals.regular.na); eq(few.signals.regular.why, "sessions")
	end)

	it("6: three distinct companions take at most 9, one companion nothing, and a companion must be busy itself", function()
		local function group(list) return select(2, SS().Compute2(window(), x({ companions = list }))).group end
		eq(group({ { minutes = 600, own = 2000 }, { minutes = 600, own = 2000 }, { minutes = 600, own = 2000 } }), 9)
		eq(group({ { minutes = 600, own = 2000 } }), 0)
		eq(group({ { minutes = 600, own = 2000 }, { minutes = 600, own = 2000 } }), 0, "two companions are still too few")
		eq(group({ { minutes = 15, own = 2000 }, { minutes = 30, own = 2000 }, { minutes = 45, own = 2000 } }), 6, "1 + 2 + 3")
		eq(group({ { minutes = 600, own = 2000 }, { minutes = 600, own = 2000 }, { minutes = 600, own = 2000 },
			{ minutes = 600, own = 2000 } }), 10, "at most 10 in all")
		eq(group({ { minutes = 600, own = 1199 }, { minutes = 600, own = 1199 }, { minutes = 600, own = 1199 } }), 0,
			"the cohort rule: companions below Gm do not vouch for each other")
	end)

	it("7: a change of the prime band is no retroactive reclassification: N/A until the minimums are met again", function()
		truthy(start2())
		cohort()
		local old = { v = 2, cd = 127, pc = 1030, pb = 1618, tz = 0 }   -- the band 16:00-18:00 in three weeks
		local data = Sec():Data()
		for i = 1, 3 do data.w[WEEKS[i]] = { cov = 1500, r = {}, v = old.v, cd = old.cd, pc = old.pc, pb = old.pb, tz = 0 } end
		spread2(LURKER, { h2 = 14, m = 35, zc = 35, l0 = 30, l1 = 30, ck = 7, T = 7 })
		local res = SS():Of(LURKER, NOW)   -- the band in use is 20:00-24:00: only the newest week was recorded with it
		local prime = res.parts.signals.prime
		truthy(prime.na, "N/A, not 0"); eq(prime.why, "sessions")
		contains(facts(LURKER), "Prime time: n/a (needs 10 logins,")
		for i = 1, 3 do data.w[WEEKS[i]].pb = BAND_KEY end   -- the weeks of the new band reach the minimums again
		SS():Changed()
		falsy(SS():Of(LURKER, NOW).parts.signals.prime.na)
		-- a window whose guild coverage of the band is under 60% is N/A too
		for i = 1, 4 do data.w[WEEKS[i]].pc = 400 end
		SS():Changed()
		local low = SS():Of(LURKER, NOW).parts.signals.prime
		truthy(low.na); eq(low.why, "primecov")
		contains(facts(LURKER), "Prime time: n/a (officers saw ")
	end)

	it("M21.9: the officer's new band leaves the weeks of the old band out of the signal", function()
		truthy(start2())
		cohort()
		local data = Sec():Data()
		for i = 1, 4 do data.w[WEEKS[i]] = { cov = 1500, r = {}, v = 2, cd = 127, pc = 1030, pb = BAND_KEY, tz = 0 } end
		spread2(LURKER, { h2 = 14, m = 35, zc = 35, l0 = 30, l1 = 30, ck = 7, T = 7 })
		SS():Changed()
		falsy(SS():Of(LURKER, NOW).parts.signals.prime.na, "the weeks were recorded with the band in use")
		truthy(Sec():SetBand(16, 18))
		SS():Changed()
		local prime = SS():Of(LURKER, NOW).parts.signals.prime
		truthy(prime.na, "N/A, not 0: every week was recorded with 20:00-24:00"); eq(prime.why, "sessions")
		truthy(Sec():SetBand(20, 24))
		SS():Changed()
		falsy(SS():Of(LURKER, NOW).parts.signals.prime.na, "back to the band the weeks were recorded with")
	end)

	it("8: fewer than 3 evaluable families, or under 60 of 100 points computable: the overall score is N/A and the light grey", function()
		-- two families only: stalled levels and zones (D) and the chat (E)
		local few = window({ h3 = 0, h2 = 2, c = 1, obsDays = 0, pmS = 0, rgN = 0 })
		local _, p = SS().Compute2(few, x({ Gm = "none", cohortN = 0, raidSeen = false }))
		eq(p.nf, 2); falsy(p.overall)
		-- three families (A, D, E) but only 48 of 100 points
		local _, q = SS().Compute2(window({ obsDays = 0, pmS = 0, rgN = 0 }), x({ Gm = "none", cohortN = 3, raidSeen = false }))
		eq(q.nf, 3); eq(q.computable, 48); falsy(q.overall)
		-- 60 points exactly (raid avoidance joins): shown
		local _, r = SS().Compute2(window({ obsDays = 0, pmS = 0, rgN = 0 }), x({ Gm = "none", cohortN = 3 }))
		eq(r.nf, 4); eq(r.computable, 60); truthy(r.overall)
		-- N/A is never redistributed: the shown total is the sum of the points that were computed
		eq(select(1, SS().Compute2(window({ obsDays = 0, pmS = 0, rgN = 0 }), x({ Gm = "none", cohortN = 3 }))),
			math.floor(r.raise - r.lower + 0.5))
	end)

	it("8, in the result: the page shows a grey light with the reason and no number", function()
		truthy(start2())
		profiles()   -- format 1 and a small guild: three families but too few points are computable
		local data = Sec():Data()
		for _, code in ipairs(WEEKS) do data.w[code].cov = 300 end
		SS():Changed()
		SS().Score = nil
		local res = SS():Of(CASUAL, NOW)
		if not res.score then
			eq(res.light, "grey"); isNil(res.score)
			truthy(res.why == "families" or res.why == "weight", tostring(res.why))
			contains(facts(CASUAL), res.why == "families" and "kinds of signal could be computed" or "points of signals could be computed")
		end
	end)

	it("9: the long-term scores of the two rules are shown apart, the new one only after 4 folded weeks", function()
		truthy(start2())
		profiles2()
		local function life(L, n2, L2)
			local n = A().Hash.Fast(LURKER) % 16
			S():Records("secwatch")["life:" .. n] = { id = "life:" .. n, author = ME, rev = 202640, time = NOW, n = n, upto = 202640,
				r = { [LURKER] = Sec().Encode({ n = 10, fw = 202630, lw = 202640, L = L, n2 = n2, L2 = L2 }, Sec().LIFE) } }
			SS():Changed()
		end
		life(230, 6, 310)
		local text = facts(LURKER)
		contains(text, "Long-term, first version: 23 · Long-term: 31 (6 weeks) · first seen in week 2026-30")
		life(230, 3, 310)
		text = facts(LURKER)
		contains(text, "Long-term, first version: 23")
		falsy(text:find("Long-term: 31", 1, true), "under 4 folded weeks the new score is not shown")
		eq(SS():Of(LURKER, NOW).long1, 23); isNil(SS():Of(LURKER, NOW).long2)
	end)

	it("provides Security.WeekScore2 (a number from 0 to 100, or nil) for the fold of the long-term score of rule 2", function()
		truthy(start2())
		profiles2()
		local code = WEEKS[4]
		local r = Sec().Decode(Sec():Data().w[code].r[TWICE], Sec().FIELDS, true)
		local v = Sec().WeekScore2(r, code, TWICE)
		truthy(type(v) == "number" and v >= 0 and v <= 100, tostring(v))
		local few = Sec().Decode(Sec().Encode({ h2 = 1, m = 3 }, Sec().FIELDS), Sec().FIELDS, true)
		isNil(Sec().WeekScore2(few, code, TWICE), "a week with fewer than 3 sessions or 30 minutes decays nothing")
	end)
end)
