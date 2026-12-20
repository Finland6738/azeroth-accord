-- The guild legacy (M15.3; SPEC-19 §4, LEG-01..LEG-05; SPEC-10 Q68): the same achievement seen by many clients is one
-- entry, also with crossed writes (the criterion of M15.3); the first stays the first; a group under half of the guild
-- writes nothing; `max` and `prof` first hand; the officers' entries, edits and hidings; nothing during an encounter;
-- the rate; the limit of 500; the traffic of a raid; the page, the notice, What I share, the demo; the switches.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function G() return AzerothAccord.Legacy end
local function V() return AzerothAccord.LegacyView end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local DAY, HOUR = 86400, 3600

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local function entry(author, kind, key, fields)
	local t = (fields and fields.time) or now()
	local r = { id = ("L:%s:%s"):format(kind, key), author = author, rev = 1, time = t, t = "Ragnaros",
		who = { NAME[author] or "Somebody" }, at = (fields and fields.at) or t }
	if kind == "max" or kind == "prof" then r.lvl = 60 end
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function officerEntry(n, fields)
	local r = { id = "O:" .. n, author = OFF, rev = 1, time = now(), title = "Founded", text = "Nine of us.", day = 20260101 }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(rec, sender)
	return S():Accept("legacy", rec, { sender = NAME[sender or rec.author], dist = "GUILD" })
end

local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end

local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

-- A raid group: `guild` members of the guild and `others` strangers besides the player.
local function raid(M, guild, others, instance)
	local members = {}
	for _, m in ipairs(guild) do members[#members + 1] = { name = m[1], guid = m[2], inGuild = true } end
	for i = 1, others or 0 do
		members[#members + 1] = { name = "Stranger" .. i, guid = ("Player-1-%08X"):format(0xDD00 + i), inGuild = false }
	end
	M.world.inInstance, M.world.instanceType = instance ~= "none", instance or "raid"
	M.group.Set{ raid = true, members = members }
end

local function kill(M, id, name, success)
	M.Fire("ENCOUNTER_START", id, name or "Ragnaros", 1, 40)
	M.Fire("ENCOUNTER_END", id, name or "Ragnaros", 1, 40, success or 1, {})
end

---------------------------------------------------------------------------------------------------------------------
describe("a first kill (SPEC-19 §4.2, §4.3)", function()
	before_boot(setup())

	it("draws its wait between 5 and 60 seconds, mostly near the end", function()
		eq(G().Wait("boss", 0), 5)
		eq(G().Wait("boss", 1), 60)
		eq(G().Wait("boss", 1 / 40), 5)
		truthy(G().Wait("boss", 0.5) > 45)
		truthy(G().Wait("ach", 0.5) > G().Wait("boss", 0.5))
	end)

	it("is written after 5 to 60 seconds, with the guild members who were there", function()
		raid(Mock, { { "Officer", OFF }, { "Bob", BOB } }, 1)
		kill(Mock, 672)
		eq(S():Count("legacy"), 0)
		Mock.Advance(4)
		eq(S():Count("legacy"), 0)
		Mock.Advance(58)
		local rec = S():Get("legacy", "L:boss:672")
		truthy(rec)
		eq(rec.t, "Ragnaros")
		eq(#rec.who, 3, "the stranger is not named")
		eq(rec.who[2], "Officer")
		eq(G():List()[1].title, "First kill: Ragnaros")
		eq(#Mock.errors, 0)
	end)

	it("is not written for a dungeon, a wipe, a group under half of the guild, or alone", function()
		eq(G():OnEncounter(1, "Boss", 1), false, "alone")
		raid(Mock, { { "Bob", BOB } }, 3)
		eq(G():OnEncounter(2, "Boss", 1), false, "two of five")
		raid(Mock, { { "Bob", BOB } }, 2)
		truthy(G():OnEncounter(3, "Boss", 1), "two of four are half")
		raid(Mock, { { "Bob", BOB } }, 0, "party")
		eq(G():OnEncounter(4, "Boss", 1), false, "a dungeon")
		raid(Mock, { { "Bob", BOB } }, 0)
		eq(G():OnEncounter(5, "Boss", 0), false, "a wipe")
		raid(Mock, { { "Bob", BOB } }, 0, "none")
		truthy(G():OnEncounter(6, "Azuregos", 1), "a world boss in a raid group")
		Mock.Advance(70)
		eq(S():Count("legacy"), 2)
	end)

	it("a result the client hides is not a kill and is never compared (secret values)", function()
		raid(Mock, { { "Bob", BOB } }, 2)
		local old = issecretvalue
		issecretvalue = function(v) return v == 777 or (old and old(v)) or false end
		local ok, result = pcall(G().OnEncounter, G(), 9, "Boss", 777)
		issecretvalue = old
		truthy(ok, "no error")
		eq(result, false, "unknown is not a kill")
		truthy(G():OnEncounter(9, "Boss", 1), "the same boss is still counted when the client says so")
	end)

	it("is one entry when it arrived while this client waited, and once for BOSS_KILL and ENCOUNTER_END", function()
		raid(Mock, { { "Bob", BOB } })
		kill(Mock, 672)
		Mock.Fire("BOSS_KILL", 672, "Ragnaros")
		taken(entry(BOB, "boss", 672))
		Mock.Advance(70)
		eq(S():Count("legacy"), 1)
		eq(S():Get("legacy", "L:boss:672").author, BOB)
		eq(G().stats().written, 0)
		eq(G().stats().avoided, 1)
		kill(Mock, 672)
		Mock.Advance(70)
		eq(G().stats().written, 0, "the guild has it")
	end)

	it("waits for the end of an encounter", function()
		raid(Mock, { { "Bob", BOB } })
		kill(Mock, 672)
		Mock.Fire("ENCOUNTER_START", 673, "Next", 1, 40)
		Mock.Advance(120)
		eq(S():Count("legacy"), 0)
		Mock.Fire("ENCOUNTER_END", 673, "Next", 1, 40, 0, {})
		Mock.Advance(15)
		eq(S():Count("legacy"), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("levels, professions and achievements", function()
	before_boot(setup())

	it("writes the first character of the account at the highest level at once, and only that one", function()
		local top = A().Compat.Player.MaxLevel()
		eq(G():OnLevelUp(top - 1), false)
		Mock.Fire("PLAYER_LEVEL_UP", top)
		Mock.Advance(1)
		local rec = S():Get("legacy", "L:max:" .. ME)
		truthy(rec)
		eq(rec.lvl, top)
		eq(rec.who[1], rec.t)
		eq(G():OnLevelUp(top), false, "the account has it")
	end)

	it("writes a profession that reaches the top while playing, not one that was there already", function()
		Mock.tradeskill.skillLines = true
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300 },
			{ name = "Skinning", skillLine = 393, rank = 299, maxRank = 300 } }
		eq(G():OnSkills(), 0, "the first reading")
		eq(S():Count("legacy"), 0)
		Mock.tradeskill.own[2].rank = 300
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(1)
		eq(S():Count("legacy"), 1)
		local rec = S():Get("legacy", "L:prof:393")
		eq(rec.t, "Skinning")
		eq(rec.lvl, 300)
	end)

	it("writes a game achievement announced to the guild once", function()
		local function announce(name, guid)
			Mock.Fire("CHAT_MSG_GUILD_ACHIEVEMENT",
				"%s has earned the achievement |cffffff00|Hachievement:1283:" .. guid .. ":1|h[Classic Raider]|h|r!", name, "", "",
				name, "", 0, 0, "", 0, 1, guid)
		end
		announce("Bob", BOB)
		announce("Eve", EVE)
		announce("Stranger", "Player-1-0000DEAD")
		Mock.Advance(70)
		eq(S():Count("legacy"), 1)
		local rec = S():Get("legacy", "L:ach:1283")
		eq(rec.t, "Classic Raider")
		eq(rec.who[1], "Bob")
		eq(G():OnAchievement(Mock.SECRET, Mock.SECRET, Mock.SECRET), false)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the trust rules (LEG-01..LEG-05)", function()
	before_boot(setup())

	it("keep the first: the earliest, then the greater author, in either order", function()
		local t = now()
		taken(entry(BOB, "boss", 1, { time = t, at = t - 10 }))
		refused(entry(EVE, "boss", 1, { time = t, at = t - 5 }), nil, "older")
		taken(entry(EVE, "boss", 1, { time = t, at = t - 20 }))
		eq(S():Get("legacy", "L:boss:1").author, EVE)
		taken(entry(EVE, "boss", 2, { at = t - 10 }))
		refused(entry(BOB, "boss", 2, { at = t - 10 }), nil, "older")
		taken(entry(BOB, "boss", 3, { at = t - 10 }))
		taken(entry(EVE, "boss", 3, { at = t - 10 }))
		refused(entry(EVE, "boss", 3, { at = t - 10 }), nil, "same")
		refused(entry(EVE, "boss", 3, { at = t - 30 }), nil, "locked")
	end)

	it("check the shape: rev 1, the times, the names, the level of max and prof", function()
		local t = now()
		refused(entry(BOB, "boss", 1, { rev = 2 }), nil, "owner")
		refused(entry(BOB, "boss", 1, { at = t + 5 }), nil, "owner")
		refused(entry(BOB, "boss", 1, { at = t - DAY - 5 }), nil, "owner")
		refused(entry(BOB, "boss", 1, { who = {} }), nil, "owner")
		refused(entry(BOB, "boss", 1, { who = { "a|b" } }), nil, "owner")
		refused(entry(BOB, "boss", 1, { x = 1 }), nil, "owner")
		refused(entry(BOB, "kill", 1), nil, "owner")
		refused(entry(BOB, "prof", 171, { who = { "Bob", "Eve" } }), nil, "owner")
		local r = entry(BOB, "prof", 171)
		r.lvl = nil
		refused(r, nil, "owner")
	end)

	it("take max and prof only from their account or an officer's relay", function()
		refused(entry(BOB, "prof", 171), EVE, "relay")
		taken(entry(BOB, "prof", 171), OFF)
		refused(entry(BOB, "max", EVE), nil, "wait")
		taken(entry(BOB, "max", BOB))
		if not Mock.engine then eq(S().stats.bySet.legacy.wait, 1) end   -- the engine counts at its gate
		local _, rejected = S():Receive("legacy", { entry(EVE, "max", BOB) }, "Eve", "GUILD")
		eq(rejected, 0, "a max entry that waits is not counted against the sender")
	end)

	it("take at most 5 automatic entries of an author an hour and 20 a day", function()
		local t = now() - 5 * HOUR
		for i = 1, 5 do taken(entry(BOB, "boss", i, { time = t + i })) end
		refused(entry(BOB, "boss", 6, { time = t + 6 }), nil, "rate")
		taken(entry(EVE, "boss", 6, { time = t + 6 }))
		local n = 5
		for hour = 1, 4 do
			for i = 1, 5 do
				n = n + 1
				local ok = accept(entry(BOB, "boss", 100 + n, { time = t + hour * (HOUR + 10) + i }))
				eq(ok, n <= 20, "entry " .. n)
			end
		end
	end)

	it("let officers write, edit and hide; a hidden entry stays hidden", function()
		refused(officerEntry(1, { author = BOB }), nil, "authority")
		taken(officerEntry(1))
		taken(officerEntry(1, { rev = 2, title = "The guild is founded" }))
		refused(officerEntry(2, { day = 20991231 }), nil, "owner")
		refused(officerEntry(2, { text = "1\n2\n3\n4\n5\n6\n7" }), nil, "owner")
		refused({ id = "X:O:1", author = BOB, rev = 1, time = now() }, nil, "authority")
		taken({ id = "X:L:boss:9", author = OFF, rev = 1, time = now(), why = "never happened" })
		taken(entry(BOB, "boss", 9))
		eq(#G():List(), 1, "a member does not see the hidden one")
		raid(Mock, { { "Bob", BOB } })
		taken({ id = "X:L:boss:8", author = OFF, rev = 1, time = now() })
		eq(G():OnEncounter(8, "Hogger", 1), false, "the same id finds itself hidden")
		eq(select(2, G():Add({ title = "x", day = "2026-01-01" })), "authority")
		eq(select(2, G():Hide("O:1")), "authority")
	end)

	it("fit their sizes with every field at its longest", function()
		local who = {}
		for i = 1, 40 do who[i] = ("N%02d"):format(i) .. ("n"):rep(45) end
		taken(entry(BOB, "boss", 1, { t = ("t"):rep(60), who = who, lvl = 1000 }))
		taken(officerEntry(2, { title = ("t"):rep(60), text = ("x"):rep(400), who = { unpack(who, 1, 10) } }))
		taken({ id = "X:O:2", author = OFF, rev = 1, time = now(), why = ("w"):rep(80) })
		local wire = A().Codec:Encode("REC", { s = "legacy", r = { S():Get("legacy", "L:boss:1") } })
		T.log(("legacy: the largest automatic entry is %d B encoded"):format(#wire))
	end)

	it("stop at 500 entries", function()
		local records = S():Records("legacy")
		for i = 1, 499 do records["L:boss:" .. i] = entry(BOB, "boss", i, { time = now() - 10 * DAY }) end
		falsy(G():Full())
		records["O:5"] = officerEntry(5)
		truthy(G():Full())
		raid(Mock, { { "Bob", BOB } })
		kill(Mock, 900)
		Mock.Advance(70)
		isNil(S():Get("legacy", "L:boss:900"))
		eq(G().stats().skipped, 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("officers, the page and the notice", function()
	before_boot(setup(1))

	it("writes, edits and hides from the page, with one filled button", function()
		eq(select(2, G():Add({ title = "", day = "2026-01-01" })), "title")
		eq(select(2, G():Add({ title = "x", day = "soon" })), "day")
		eq(select(2, G():Add({ title = "x", day = "2026-01-01", who = "a,b,c,d,e,f,g,h,i,j,k" })), "who")
		truthy(V():Open())
		truthy(V().frame.new:IsShown())
		local d = V():OpenNew()
		d.titleBox:SetText("The guild is founded")
		d.edit:SetText("Nine of us.")
		d.day:SetText("2025-12-05")
		d.who:SetText("Bob, Eve, Gone")
		local rec = V():Save()
		truthy(rec)
		eq(rec.day, 20251205)
		eq(#rec.who, 3)
		local row = V().rows[1]
		contains(V().NamesText(row), "Gone")
		truthy(row.canEdit)
		truthy(V():OpenEdit(rec.id))
		V().dialog.titleBox:SetText("Founded")
		truthy(V():Save())
		eq(S():Get("legacy", rec.id).rev, 2)
		truthy(V():OpenHide(rec.id))
		truthy(V():ConfirmHide())
		eq(#V().rows, 1, "officers still see it")
		truthy(V().rows[1].hidden)
		falsy(V().rows[1].canHide)
		eq(select(2, G():Edit(rec.id, { title = "x", day = "2026-01-01" })), "missing")
		eq(#Mock.errors, 0)
	end)

	it("filters, searches and sorts", function()
		taken(entry(BOB, "boss", 1, { at = now() - 100, time = now() - 100 }))
		taken(entry(BOB, "prof", 171, { t = "Alchemy" }))
		eq(G():List()[1].kind, "prof")
		eq(G():List({ sort = "oldest" })[1].kind, "boss")
		eq(#G():List({ filter = "boss" }), 1)
		eq(#G():List({ filter = "ach" }), 0)
		eq(#G():List({ search = "alch" }), 1)
		V():Open()
		V():SetFilter("prof")
		eq(#V().rows, 1)
		contains(said(V().frame.status), "Recorded since")
	end)

	it("tells once about a first and an officer's entry, never about a level or an old one", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		taken(entry(BOB, "boss", 1))
		taken(entry(BOB, "max", BOB))
		taken(entry(BOB, "boss", 2, { t = "Old", time = now() - 30 * DAY }))
		Mock.Advance(A().Notify.NOTICE_WAIT + 2)
		contains(printed(), "Guild first: Ragnaros")
		falsy(printed():find("Old", 1, true))
		eq(G():Notices(), 0)
		eq(#A().Notify:Entries(), 1)
		truthy(G():Add({ title = "A picnic", day = "2025-12-02" }))
		Mock.Advance(A().Notify.NOTICE_WAIT + 2)
		contains(printed(), "Guild legacy: A picnic")
	end)

	it("answers /accord legacy, says what it shares and counts in the debug lines", function()
		Mock.Slash("/accord legacy")
		truthy(V().frame:IsVisible())
		local found
		for _, s in ipairs(A().ShareModel.Describe()) do found = found or s.id == "legacy" end
		truthy(found)
		taken(entry(BOB, "boss", 1, { t = "Zzsecretboss" }))
		local report = A().Diagnostics.Report()
		contains(report, "Guild legacy: on; 1 entr")
		falsy(report:find("Zzsecretboss", 1, true))
	end)

	it("has ten entries in the demo, one hidden", function()
		truthy(A().Demo:Enter())
		local hidden = 0
		for _, row in ipairs(G():List()) do if row.hidden then hidden = hidden + 1 end end
		eq(#G():List(), 10)
		eq(hidden, 1)
		eq(select(2, G():Add({ title = "x", day = "2026-01-01" })), "demo")
		V():Open()
		eq(#Mock.errors, 0)
	end)

	it("keeps the BHELLO of a large guild under the limit", function()
		local Sy, groups = A().Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, k in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= k[3] then add(k[2](guid), k[1]) end
			end
			if i <= 40 then
				for _, k in ipairs(Sy.OWN) do add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.15.0", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		local wire = A().Codec:Encode("BHELLO", msg)
		T.log(("legacy: a BHELLO with every summary and rs is %d B"):format(#wire))
		truthy(msg.lgb ~= nil)
		truthy(#wire <= 735, "BHELLO " .. #wire)   -- 735 B since the summary of the cooldowns (#522, SPEC-10 Q327); 720 B before (Q117)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("switched off", function()
	before_boot(setup(1, { community = true }))

	it("by the guild, it writes, takes and shows nothing", function()
		local function off()
			falsy(G().Enabled())
			falsy(S().IsActive("legacy"))
			refused(entry(BOB, "boss", 1), nil, "set")
			raid(Mock, { { "Bob", BOB } })
			eq(G():OnEncounter(2, "Boss", 1), false)
			eq(G():OnLevelUp(60), false)
			falsy(A().Shell.Visible(A().Shell.views.legacy))
			eq(#G():List(), 0)
			eq(A().Sync:EncodeSummary(nil, "lg"), "")
		end
		-- the member has no switch of the feature, and one saved off by an earlier version is ignored (ADR 0031)
		eq(A().Community:SetMe("legacy", false), false)
		A().Community.Book().me.legacy = false
		truthy(G().Enabled())
		truthy(A().Community:SetGuild("legacy", false))
		off()
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("there is nothing of it", function()
		falsy(G().Enabled())
		falsy(S().IsActive("legacy"))
		raid(Mock, { { "Bob", BOB } })
		kill(Mock, 672)
		Mock.Fire("PLAYER_LEVEL_UP", 60)
		Mock.Advance(70)
		eq(S():Count("legacy"), 0)
		falsy(A().Shell.Visible(A().Shell.views.legacy))
		Mock.Slash("/accord legacy")
		contains(printed(), "legacy")
		falsy(A().Diagnostics.Report():find("Guild legacy", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator (SPEC-19 §10.3): a raid of 40 with 8 bosses, then a client that was away and one without the switch.
describe("the guild legacy between clients", function()
	it("keeps one entry for an achievement many clients saw (the criterion of M15.3)", function()
		local N, BOSSES = 42, 8
		local sim = Sim.new{ clients = N, officers = { 1, 2 }, offline = { 41 }, latency = { 0.05, 0.5 }, seed = 155,
			accounts = true, setup = function(M, i) M.features = { community = i ~= 42 } end }
		local puts, bytes = 0, 0
		for i = 1, N do
			local tr = sim:client(i):addon().Transport
			local original = tr.wire
			tr.wire = function(prio, text, dist, target, done)
				local m = sim:client(i):addon().Codec:Decode(text)
				if m and m.t == "REC" and m.s == "legacy" then puts, bytes = puts + 1, bytes + #text end
				return original(prio, text, dist, target, done)
			end
		end
		sim:setStep(0.5)
		sim:advance(120)
		local who = {}
		for i = 1, 40 do
			local P = sim:client(i):addon().Compat.Player
			who[i] = { name = P.FullName(), guid = P.GUID(), inGuild = true }
		end
		for i = 1, 40 do
			local M = sim:client(i).Mock
			local members = {}
			for j = 1, 40 do if j ~= i then members[#members + 1] = who[j] end end
			M.world.inInstance, M.world.instanceType = true, "raid"
			M.group.Set{ raid = true, members = members }
			M.Fire("PLAYER_ENTERING_WORLD", false, false)   -- the loading screen into the raid: the sync pauses (M25.3)
		end
		for boss = 1, BOSSES do
			for i = 1, 40 do kill(sim:client(i).Mock, 600 + boss, "Boss " .. boss) end
			sim:advance(180)
		end
		local function leave()
			for i = 1, 40 do
				local M = sim:client(i).Mock
				M.world.inInstance, M.world.instanceType = false, "none"
				M.Fire("PLAYER_ENTERING_WORLD", false, false)
			end
		end
		sim:advance(1300)
		local first = sim:client(1):addon()
		for boss = 1, BOSSES do
			local id = "L:boss:" .. (600 + boss)
			local rec = first.Store:Get("legacy", id)
			truthy(rec, id)
			eq(#rec.who, 40)
			for i = 2, 40 do
				local other = sim:client(i):addon().Store:Get("legacy", id)
				truthy(other, id .. " on client " .. i)
				eq(other.author, rec.author, id .. " the same entry on client " .. i)
				eq(other.at, rec.at)
			end
		end
		eq(first.Store:Count("legacy"), BOSSES)
		T.log(("legacy: %d bosses, %d REC on the wire (%.1f per boss), %d B"):format(BOSSES, puts, puts / BOSSES, bytes))
		truthy(puts / BOSSES <= 3, "writes per boss: " .. puts / BOSSES)
		-- the raid ends (outside the instance the others answer again, M25.3), then the one that was away logs in
		if Mock.engine then
			local n = 0
			for _, rev in pairs(first.Engine.Live.state.node.ledger.revs) do if rev.s == "legacy" then n = n + 1 end end
			T.log(("legacy on the new engine: %d versions for %d bosses"):format(n, BOSSES))
			truthy(n / BOSSES <= 3, "versions per boss: " .. n / BOSSES)
		end
		leave()
		sim:client(41):login()
		truthy(sim:advanceUntil(function() return sim:client(41):addon().Store:Count("legacy") == BOSSES end, 40 * 60),
			"the one that was away")
		eq(sim:client(42):addon().Store:Count("legacy"), 0)
		if Mock.engine then return end   -- the rest is about the summaries of today's protocol
		local summary = sim:client(42):addon().Sync:EncodeSummary()
		eq(first.Sync:EncodeSummary(), summary, "the per-author summary of a client without it")
		for i = 1, N do
			eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i)
		end
	end)

	it("agrees on the first when two write the same one crossed", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, latency = { 2, 2 }, seed = 156, accounts = true,
			setup = function(M) M.features = { community = true } end }
		sim:advance(120)
		local function write(i, at)
			local ad = sim:client(i):addon()
			local name = ad.Compat.Player.FullName()
			truthy(ad.Store:Put("legacy", "L:ach:7", { t = "Both", who = { name }, at = at }))
		end
		local now2 = sim:client(2):addon().Compat.ServerTime()
		write(2, now2 - 30)
		write(3, now2 - 60)
		sim:advance(1300)
		local winner = sim:client(3):addon().Compat.Player.GUID()
		for i = 1, 4 do
			local rec = sim:client(i):addon().Store:Get("legacy", "L:ach:7")
			truthy(rec, "client " .. i)
			eq(rec.author, winner, "client " .. i)
		end
	end)
end)
