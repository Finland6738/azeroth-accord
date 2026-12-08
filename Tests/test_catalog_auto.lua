-- The automatic requests of the realm guild catalogue (M24.3; SPEC-25 §16.4; ADR 0044). Its done-when: two members of one
-- guild under the mouse send one request and a third within 24 hours none; a guild with no answer sleeps 24 hours, also
-- after a reload; twenty guilds met at once leave one by one, at least 5 s apart, while a right-click still works; no
-- request goes to the other faction, to a nameplate or from a character in a guild.
-- And what is kept of the answers (M24.4; SPEC-25 §16.3, §16.7, §16.9): only with c = 1 and from the unit's guild, also
-- with a member on an older Accord (simulator), and the bytes of 200 guilds met in a capital.
local function A() return AzerothAccord end
local function D() return AzerothAccord.Discovery end
local function DD() return AzerothAccord.Discovered end

local ME = "Player-1-0000A001"
local ON = { discovery = true, catalog = true }

local function guid(i) return ("Player-1-%08X"):format(0xC000 + i) end

local function person(i, guild, over)
	local p = { name = "Met" .. i, second = "Stone", guid = guid(i), faction = "Horde", guild = guild }
	for k, v in pairs(over or {}) do p[k] = v end
	return p
end

local function outsider(features)
	return function(Mk)
		Mk.features = features or ON
		Mk.player.name, Mk.player.guid = "Seeker", ME
		Mk.guild.Leave()
	end
end

-- The wait after login (IsInGuild may lag) is over.
local function settle() Mock.Advance(31) end

-- The automatic requests handed to the transport from now on: { target, msg, opts, at }.
local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		if msg.t == "GPROF" and msg.k == "ask" then
			out[#out + 1] = { dist = dist, msg = msg, target = opts.target, opts = opts, at = GetTime() }
		end
		return original(self, dist, msg, opts)
	end
	return out
end

local function autos(sent)
	local out = {}
	for _, e in ipairs(sent) do if e.msg.a == 1 then out[#out + 1] = e end end
	return out
end

local function mouse(i, guild, over)
	Mock.players.Set("mouseover", person(i, guild, over))
	Mock.Fire("UPDATE_MOUSEOVER_UNIT")
end

local function answer(sender, fields)
	local text = assert(A().Codec:Encode("GPROF", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function output() return table.concat(Mock.PlainOutput(), "\n") end
local function debugText() return table.concat(D():DebugLines(), "\n") end

local function profile()
	return { sub = "Friendly raiders", lang1 = 5, lang = 16, first = 1767225600, upd = 1767312000, v = 1 }
end

---------------------------------------------------------------------------------------------------------------------
describe("an automatic request (SPEC-25 §16.4)", function()
	before_boot(outsider())

	it("is one `ask` with a = 1, by whisper, silent, without an inspect", function()
		settle()
		local sent = capture()
		Mock.ClearOutput()
		mouse(1, "Iron Wolves")
		eq(#sent, 1)
		local e = sent[1]
		eq(e.dist, "WHISPER"); eq(e.target, "Met1-Stone"); eq(e.msg.a, 1); eq(e.msg.n, "Iron Wolves"); isNil(e.msg.h)
		truthy(e.opts.guildless); eq(e.opts.ttl, 15)
		eq(Mock.players.notified, 0, "no inspect")
		isNil(D():Current(), "not the request of the Discover panel")
		Mock.Advance(20)
		eq(output(), "", "nothing in the chat, also without an answer")
		eq(#Mock.chat.sent, 1, "it went")
		eq(#Mock.errors, 0)
	end)

	it("two members of one guild send one request, a third within 24 hours none", function()
		settle()
		local sent = capture()
		mouse(1, "Iron Wolves")
		mouse(2, "Iron Wolves")
		eq(#sent, 1)
		Mock.Advance(60)
		mouse(3, "Iron Wolves")
		Mock.players.Set("target", person(4, "Iron Wolves"))
		Mock.Fire("PLAYER_TARGET_CHANGED")
		eq(#sent, 1)
		Mock.Advance(86400)
		mouse(3, "Iron Wolves")
		eq(#sent, 2, "a day later")
		contains(debugText(), "sleep")
	end)

	it("a guild with no answer sleeps 24 hours, also after a reload", function()
		settle()
		local sent = capture()
		mouse(1, "Silent Ones")
		eq(#sent, 1)
		Mock.Advance(20)
		eq(DD():Count(), 0, "a note, not a discovered guild")
		notNil(DD():Note("Silent Ones").asked)
		contains(debugText(), "automatic: asked 1, no answer 1")
		Mock.Reload()
		settle()
		sent = capture()
		mouse(2, "Silent Ones")
		eq(#sent, 0, "still asleep")
		Mock.Advance(86400)
		mouse(2, "Silent Ones")
		eq(#sent, 1)
		eq(#Mock.errors, 0)
	end)

	it("asks a held guild only when its copy is older than a day, with its fingerprint; a hidden one never", function()
		settle()
		truthy(DD():Put({ g = "Held", f = "Horde", p = profile(), got = GetServerTime() }))
		local sent = capture()
		mouse(1, "Held")
		eq(#sent, 0, "renewed a moment ago")
		Mock.Advance(86401)
		mouse(1, "Held")
		eq(#sent, 1)
		eq(sent[1].msg.h, DD():Find("Held").h)
		Mock.Advance(20)
		mouse(2, "Held")
		eq(#sent, 1, "asked: asleep, whatever the age of the copy")
		DD().Root()[A().Discovery.GuildId("Gone", "Horde")] = { g = "Gone", f = "Horde", r = DD():Find("Held").r, hidden = true }
		Mock.Advance(86401)
		mouse(3, "Gone")
		eq(#sent, 1)
		eq(#Mock.errors, 0)
	end)

	it("never to the other faction, a nameplate, oneself, a creature or a player without a guild", function()
		settle()
		local sent = capture()
		mouse(1, "Other Side", { faction = "Alliance" })
		mouse(2, "No Faction", { faction = false })
		mouse(3, nil)
		Mock.players.Set("nameplate1", person(4, "Plates"))
		falsy(D():Auto("nameplate1"))
		eq(select(2, D():Auto("player")), "unit")
		Mock.players.Set("mouseover", nil)
		Mock.creatures.Set("mouseover", { id = 61, name = "Hogger", class = "elite" })
		Mock.Fire("UPDATE_MOUSEOVER_UNIT")
		eq(#sent, 0)
		eq(DD():Count(), 0); isNil(DD():Note("Other Side")); isNil(DD():Note("Plates"))
		eq(#Mock.errors, 0)
	end)

	it("goes although the client says sends are restricted (WoW Forever), not after it refused one", function()
		settle()
		local sent = capture()
		Mock.chat.restricted = true
		Mock.chat.QueueResults(0)   -- Forever: the flag is up and the send succeeds
		mouse(1, "Iron Wolves")
		eq(#sent, 1)
		Mock.Advance(20)
		eq(#Mock.chat.sent, 1, "it went")
		mouse(2, "Second Ones")     -- the mock refuses this one, as the flag says: Accord holds for a minute
		eq(#sent, 2)
		Mock.Advance(20)
		mouse(3, "Third Ones")
		eq(#sent, 2, "held")
		isNil(DD():Note("Third Ones"), "a skipped guild does not sleep")
		contains(debugText(), "held 1")
		Mock.chat.restricted = false
		eq(#Mock.errors, 0)
	end)

	it("never in combat, during a boss, in an instance with the pause on, in a lockdown, or in demo mode", function()
		settle()
		local sent = capture()
		Mock.world.inCombat = true
		mouse(1, "Fighters")
		Mock.world.inCombat = false
		A().Compat.encounter = A().Compat.Now()
		mouse(1, "Fighters")
		A().Compat.encounter = nil
		A().Config:Set("account.settings.syncPause", true)
		Mock.world.inInstance = true
		mouse(1, "Fighters")
		Mock.chat.lockdown = true
		A().Config:Set("account.settings.syncPause", false)
		mouse(1, "Fighters")
		Mock.chat.lockdown = false
		eq(#sent, 0)
		isNil(DD():Note("Fighters"), "a skipped guild does not sleep")
		local text = debugText()
		for _, reason in ipairs({ "boss 1", "combat 1", "held 1", "instance 1" }) do contains(text, reason) end
		mouse(1, "Fighters")
		eq(#sent, 1, "inside an instance with the pause off")
		Mock.world.inInstance = false
		Mock.Advance(20)
		A().Demo:Enter()
		mouse(2, "Demo Guild")
		eq(#sent, 1)
		eq(#Mock.errors, 0)
	end)

	it("waits 30 s after login, when the game may not know the guild yet", function()
		local sent = capture()
		mouse(1, "Early")
		eq(#sent, 0)
		settle()
		mouse(1, "Early")
		eq(#sent, 1)
	end)

	it("the answer ends the wait and is counted, and names stay out of the debug", function()
		settle()
		local sent = capture()
		mouse(1, "Iron Wolves")
		Mock.Advance(1)
		Mock.ClearOutput()
		answer("Met1-Stone", { k = "data", g = "Iron Wolves", f = "Horde", p = profile(), c = 1 })
		eq(DD():Count(), 1)
		eq(output(), "")
		Mock.Advance(4.5)
		mouse(2, "Second")
		eq(#sent, 2, "5 s after the first, not 15")
		answer("Met1-Stone", { k = "none", g = "Iron Wolves" })
		local text = debugText()
		contains(text, "answers in: data 1")
		falsy(text:find("Met1", 1, true)); falsy(text:find("Iron Wolves", 1, true))
		eq(#Mock.errors, 0)
	end)

	it("skips a player or a guild just asked by hand, and takes the answer for the request by hand", function()
		settle()
		Mock.players.Set("target", person(1, "Iron Wolves"))
		local sent = capture()
		truthy(D():Ask({ unit = "target" }))
		mouse(1, "Iron Wolves")
		mouse(2, "Iron Wolves")
		eq(#autos(sent), 0)
		answer("Met1-Stone", { k = "none", g = "Iron Wolves" })
		eq(D():Current().status, "none")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("twenty guilds met at once", function()
	before_boot(outsider())

	local function raid()
		local members = {}
		for i = 1, 20 do
			Mock.players.Set("raid" .. i, person(i, "Guild " .. i))
			members[i] = { name = "Met" .. i, guid = guid(i) }
		end
		Mock.group.Set{ raid = true, members = members }
	end

	-- Advances `seconds`, answering every automatic request at once when `reply`.
	local function run(sent, seconds, reply)
		local answered = 0
		for _ = 1, seconds * 2 do
			Mock.Advance(0.5)
			while reply and answered < #sent do
				answered = answered + 1
				local e = sent[answered]
				if e.msg.a == 1 then answer(e.target, { k = "none", g = e.msg.n }) end
			end
		end
	end

	local function check(sent, gap)
		local guilds, last = {}, nil
		for _, e in ipairs(autos(sent)) do
			falsy(guilds[e.msg.n], "each guild once")
			guilds[e.msg.n] = true
			if last then truthy(e.at - last >= gap - 0.001 and e.at - last < gap + 1, "gap " .. (e.at - last)) end
			last = e.at
		end
		eq(#autos(sent), 20)
	end

	it("a raid's guilds leave one by one, at least 5 s apart, and a right-click works meanwhile", function()
		settle()
		local sent = capture()
		raid()
		eq(#sent, 1, "one at a time")
		run(sent, 30, true)
		for i = 51, 56 do
			truthy(D():Ask({ name = "Hand" .. i .. "-Stone" }), "6 by hand: the automatic ones do not count")
		end
		run(sent, 120, true)
		check(sent, 5)
		eq(#Mock.errors, 0)
	end)

	it("without answers each waits 15 s", function()
		settle()
		local sent = capture()
		raid()
		run(sent, 330)
		check(sent, 15)
		run(sent, 60)
		eq(#sent, 20, "then nothing: every guild sleeps")
		eq(#Mock.errors, 0)
	end)

	it("under the mouse within a second: one leaves, the others at their next meeting", function()
		settle()
		local sent = capture()
		for i = 1, 20 do
			mouse(i, "Guild " .. i)
			Mock.Advance(0.05)
		end
		eq(#sent, 1)
		truthy(D():Ask({ unit = "mouseover" }), "a right-click on the last one")
		eq(#sent, 2); isNil(sent[2].msg.a)
		Mock.players.Set("mouseover", nil)
		Mock.Advance(20)
		eq(#sent, 2, "no name was queued")
		mouse(2, "Guild 2")
		eq(#autos(sent), 2)
		contains(debugText(), "wait 19")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a character in a guild", function()
	before_boot(function(Mk)
		Mk.features = ON
		Mk.player.name, Mk.player.guid = "Aria", ME
		Mk.guild.Set{ name = "Accord", myRank = 3, members = { { name = "Boss", class = "PALADIN", rank = 1, guid = guid(99) } } }
	end)

	it("never asks on its own", function()
		settle()
		local sent = capture()
		mouse(1, "Iron Wolves")
		Mock.players.Set("target", person(2, "Others"))
		Mock.Fire("PLAYER_TARGET_CHANGED")
		eq(select(2, D():Auto("mouseover")), "guild")
		eq(#sent, 0)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch `catalog` off", function()
	before_boot(outsider({ discovery = true, catalog = false }))

	it("sends nothing on its own and shows no line in the debug", function()
		settle()
		local sent = capture()
		mouse(1, "Iron Wolves")
		eq(select(2, D():Auto("mouseover")), "off")
		eq(#sent, 0)
		falsy(debugText():find("automatic", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- What is kept of an automatic answer (M24.4; SPEC-25 §16.3, §16.7, Q278)
local function listed(guild, over)
	local m = { k = "data", g = guild, f = "Horde", p = profile(), at = 1767312000, c = 1 }
	for k, v in pairs(over or {}) do m[k] = v end
	return m
end

describe("the answer to an automatic request", function()
	before_boot(outsider())

	it("with c = 1 is kept: marked cat, confirmed, silent, no logo asked, and an application can go to the member", function()
		settle()
		local sent = capture()
		local others = {}
		local original = A().Transport.Send
		A().Transport.Send = function(self, dist, msg, opts)
			if msg.t == "GPROF" and msg.k ~= "ask" then others[#others + 1] = msg.k end
			return original(self, dist, msg, opts)
		end
		mouse(1, "Iron Wolves")
		Mock.Advance(1)
		Mock.ClearOutput()
		answer("Met1-Stone", listed("Iron Wolves", { lg = "0123abcd" }))
		local held = DD():Find("Iron Wolves")
		notNil(held)
		eq(held.cat, true); eq(held.confirmed, true); eq(held.p.sub, "Friendly raiders"); notNil(held.asked)
		isNil(held.lc)
		eq(#others, 0, "no `lask`")
		eq(output(), "")
		deepEq(D():AskedFor("iron wolves"), { "Met1-Stone" })
		isNil(D():Current(), "not the request of the Discover panel")
		Mock.Advance(120)
		deepEq(D():AskedFor("Iron Wolves"), { "Met1-Stone" }, "kept for the session")
		eq(#Mock.errors, 0)
	end)

	it("without c = 1 is dropped and the guild sleeps (a member up to 0.23 ignores a)", function()
		settle()
		local sent = capture()
		mouse(1, "Not Listed")
		answer("Met1-Stone", listed("Not Listed", { c = false }))
		eq(DD():Count(), 0)
		Mock.Advance(6)
		mouse(2, "Silent Too")
		answer("Met2-Stone", { k = "none", g = "Silent Too" })
		Mock.Advance(6)
		mouse(3, "Odd One")
		answer("Met3-Stone", listed("Odd One", { c = 2 }))
		eq(DD():Count(), 0)
		deepEq(D():AskedFor("Not Listed"), {})
		notNil(DD():Note("Not Listed").asked)
		Mock.Advance(60)
		mouse(4, "Not Listed")
		eq(#sent, 3, "asleep")
		contains(debugText(), "unlisted 3")
		eq(#Mock.errors, 0)
	end)

	it("of another guild than the unit's is dropped, as one of the other faction or without a name", function()
		settle()
		local function meet(i, over)
			mouse(i, "Guild " .. i)
			answer("Met" .. i .. "-Stone", listed("Guild " .. i, over))
			Mock.Advance(6)
		end
		meet(1, { g = "Another Guild" })
		meet(2, { f = "Alliance" })
		meet(3, { g = "|cffff0000Guild 3|r" })
		meet(4, { p = 5 })
		eq(DD():Count(), 0)
		isNil(DD():Find("Another Guild")); isNil(DD():Note("Another Guild"))
		deepEq(D():AskedFor("Another Guild"), {})
		contains(debugText(), "guild 1")
		meet(5)
		eq(DD():Count(), 1)
		eq(#Mock.errors, 0)
	end)

	it("same with c = 1 renews the copy held, confirms it and marks it cat; without c it changes nothing", function()
		settle()
		truthy(DD():Put({ g = "Held", f = "Horde", p = profile(), got = GetServerTime() }))
		local h = DD():Find("Held").h
		local first = DD():Find("Held").got
		Mock.Advance(86401)
		mouse(1, "Held")
		answer("Met1-Stone", { k = "same", h = h })
		eq(DD():Find("Held").got, first); isNil(DD():Find("Held").cat)
		Mock.Advance(86401)
		mouse(2, "Held")
		answer("Met2-Stone", { k = "same", h = "00000000", c = 1 })
		eq(DD():Find("Held").got, first, "another fingerprint")
		Mock.Advance(86401)
		mouse(3, "Held")
		answer("Met3-Stone", { k = "same", h = h, c = 1 })
		local held = DD():Find("Held")
		truthy(held.got > first); eq(held.cat, true); eq(held.confirmed, true); eq(held.found, first)
		eq(#Mock.errors, 0)
	end)

	it("goes to a right-click that overtook it: the panel shows it and the guild is one of the catalogue", function()
		settle()
		Mock.players.Set("target", person(1, "Iron Wolves"))
		local sent = capture()
		mouse(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		eq(#sent, 2)
		answer("Met1-Stone", listed("Iron Wolves"))
		eq(D():Current().status, "data")
		eq(DD():Find("Iron Wolves").cat, true)
		Mock.players.Set("target", nil); Mock.players.Set("mouseover", nil)
		Mock.Advance(20)
		contains(debugText(), "automatic: asked 1, no answer 0")
		eq(#Mock.errors, 0)
	end)

	it("from the chat too: the unit's guild still holds for a right-click by name", function()
		settle()
		mouse(1, "Iron Wolves")
		truthy(D():Ask({ name = "Met1-Stone" }))
		answer("Met1-Stone", listed("Another Guild"))
		isNil(DD():Find("Another Guild"))
		eq(D():Current().status, "asking")
		eq(#Mock.errors, 0)
	end)

	it("a request by hand is kept without cat", function()
		settle()
		Mock.players.Set("target", person(1, "Iron Wolves"))
		truthy(D():Ask({ unit = "target" }))
		answer("Met1-Stone", listed("Iron Wolves", { c = false }))
		isNil(DD():Find("Iron Wolves").cat)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The network simulator: client 1 is a character without a guild, every other client a member of a guild of its own
-- with a published profile.
local DESC = "We are a friendly guild that raids on Wednesday and Sunday evenings, helps new players level and gear up, "
	.. "and runs dungeons most nights. No attendance rules for casual members, a calm voice chat, and loot decided by "
	.. "the officers together with the raid. Crafters of every profession are welcome, as are alts and returning players."

local function capitalRecord()
	return { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(), on = true, pub = 127,
		first = 1767225600, upd = 1767312000, v = 1, sub = "Friendly raiders who like to help", desc = DESC,
		emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D }, lang1 = 5, lang = 1 + 16, pace = 2,
		tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 }, newb = true,
		minL = 20, minI = 0, note = "Tell us when you can play and what you like to do.", disc = "friendly-raiders" }
end

-- guild(i): the guild of member client i; chose(i): its officers switched the catalogue on; old(i): its member runs an
-- Accord up to 0.23, which does not read `a`.
local function town(members, opts)
	local sim = Sim.new{ clients = members + 1, latency = { 0.05, 0.2 }, step = 0.5, seed = 24, sync = false,
		only = opts.only,
		setup = function(Mk, i)
			Mk.features = ON
			if i == 1 then Mk.guild.Leave()
			else Mk.guild.Set{ name = opts.guild(i), myRank = 3, members = {} } end
		end }
	sim:advance(31)
	for i = 2, members + 1 do
		local a = sim:client(i):addon()
		local rec = capitalRecord()
		rec.time = sim:client(i).E.GetServerTime()
		a.Store:Records("gprofile")["profile"] = rec
		truthy(a.GuildProfile:Get(), "a valid profile")
		if opts.chose(i) then
			a.Store:Records("gcat")["catalog"] = { id = "catalog", author = rec.author, rev = 1, time = rec.time, on = true,
				since = 20261204 }
			truthy(a.GuildCatalog:Listed())
		end
		if opts.old and opts.old(i) then
			local original = a.Discovery.OnMessage
			a.Discovery.OnMessage = function(self, msg, sender, dist)
				if type(msg) == "table" then msg.a = nil end
				return original(self, msg, sender, dist)
			end
		end
	end
	return sim
end

-- The asker's mouse goes over member i.
local function meet(sim, i, guild)
	local c = sim:client(1)
	c.Mock.players.Set("mouseover", { name = c.sim:charName(i), guid = Sim.guidOf(i), faction = "Horde", guild = guild })
	c.Mock.Fire("UPDATE_MOUSEOVER_UNIT")
end

describe("who answers, with real members (simulator)", function()
	-- 2: current, no choice; 3: older, no choice; 4: older, chose; 5: current, chose
	local function guild(i) return "Guild " .. i end

	it("a guild without gcat never enters the list on its own, also when its member ignores a (Q278)", function()
		local sim = town(4, { guild = guild, chose = function(i) return i >= 4 end, old = function(i) return i == 3 or i == 4 end })
		for i = 2, 5 do
			meet(sim, i, guild(i))
			sim:advance(20)
		end
		local a = sim:client(1):addon()
		eq(sim:client(2).sent.WHISPER.msgs, 0, "a current member of a guild that did not choose is silent")
		truthy(sim:client(3).sent.WHISPER.msgs > 0, "an older one answers as to a right-click")
		truthy(sim:client(4).sent.WHISPER.msgs > 0)
		eq(a.Discovered:Count(), 1)
		isNil(a.Discovered:Find("Guild 2")); isNil(a.Discovered:Find("Guild 3"))
		isNil(a.Discovered:Find("Guild 4"), "chose, but the older member cannot say so")
		local held = a.Discovered:Find("Guild 5")
		notNil(held); eq(held.cat, true); eq(held.confirmed, true)
		eq(#sim:client(1).Mock.errors, 0)
	end)
end)

local ANSWER_DATA = { ProfileEnums = true, TabardParts = true, Emblems = true, GuildProfile = true, GuildCatalog = true, Discovered = true }
local function answerFiles(name)
	return Sim.lean(name) or ANSWER_DATA[name:match("^AzerothAccord/Data/(%w+)%.lua$") or ""] == true
end

describe("200 guilds in a capital (SPEC-25 §16.9)", function()
	it("the bytes of the asker and of the answerers, the first day and the next", function()
		local N = 200
		local function guild(i) return ("Capital Guild %03d"):format(i) end
		-- only the network layer and what a profile's answer reads: 201 whole clients take many minutes to build (the
		-- bytes are the same as with whole clients, measured so once)
		local sim = town(N, { guild = guild, chose = function() return true end, only = answerFiles })
		local asker = sim:client(1)
		-- only the asker and the member met run frames: the others' clocks move alone (201 clients awake take too long)
		for i = 2, N + 1 do sim:client(i).online = false end

		local function round()
			sim:resetStats()
			local from = sim.time
			for i = 2, N + 1 do
				local member = sim:client(i)
				member.online = true
				meet(sim, i, guild(i))
				sim:advance(6)
				member.online = false
			end
			asker.Mock.players.Set("mouseover", nil)
			sim:advance(30)
			local out = { seconds = sim.time - from, askMsgs = asker.sent.WHISPER.msgs, askBytes = asker.sent.WHISPER.bytes,
				gotBytes = asker.recv.WHISPER.bytes, msgs = 0, bytes = 0, min = math.huge, max = 0 }
			for i = 2, N + 1 do
				local s = sim:client(i).sent.WHISPER
				out.msgs, out.bytes = out.msgs + s.msgs, out.bytes + s.bytes
				out.min, out.max = math.min(out.min, s.bytes), math.max(out.max, s.bytes)
			end
			return out
		end
		local function report(day, r)
			T.log(("[M24.4] %s: %d s; asker sent %d msgs %d B (%.1f B per guild), received %d B; answerers sent %d msgs "
				.. "%d B in all, %d-%d B each"):format(day, r.seconds, r.askMsgs, r.askBytes, r.askBytes / N, r.gotBytes,
				r.msgs, r.bytes, r.min, r.max))
		end

		local first = round()
		local a = asker:addon()
		eq(a.Discovered:Count(), N, "every guild met is in the list")
		report("day 1", first)

		-- a day later: the copies are older than 24 hours and unchanged
		sim:setStep(60)
		sim:advance(86400)
		sim:setStep(0.5)
		local second = round()
		eq(a.Discovered:Count(), N)
		report("day 2", second)

		-- SPEC-25 §16.9: a request of about 40 B per guild a day, at most one every 5 s
		truthy(first.askMsgs == N, "one request per guild: " .. first.askMsgs)
		truthy(first.askBytes / N < 150, "ask " .. first.askBytes / N)
		truthy(first.bytes <= 400 * 1024, "day 1 " .. first.bytes)
		truthy(first.max <= 2560 + 12 * 20, "one data answer " .. first.max)
		truthy(second.askMsgs == N)
		truthy(second.max < first.min, "an unchanged profile is a `same`")
		eq(#asker.Mock.errors, 0)
	end)
end)
