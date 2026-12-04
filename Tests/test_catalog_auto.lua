-- The automatic requests of the realm guild catalogue (M24.3; SPEC-25 §16.4; ADR 0044). Its done-when: two members of one
-- guild under the mouse send one request and a third within 24 hours none; a guild with no answer sleeps 24 hours, also
-- after a reload; twenty guilds met at once leave one by one, at least 5 s apart, while a right-click still works; no
-- request goes to the other faction, to a nameplate or from a character in a guild.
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

	it("the answer ends the wait, is counted and is not kept yet (M24.4), and names stay out of the debug", function()
		settle()
		local sent = capture()
		mouse(1, "Iron Wolves")
		Mock.Advance(1)
		Mock.ClearOutput()
		answer("Met1-Stone", { k = "data", g = "Iron Wolves", f = "Horde", p = profile() })
		eq(DD():Count(), 0)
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
	before_boot(outsider({ discovery = true }))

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
