-- The discovery request (M20.4; SPEC-25 §6-§8; ADR 0035; SPEC-10 Q143-Q146, Q150, Q152, Q153, Q165-Q169). Its
-- done-when: an outsider receives only the public parts; a flood of requests is refused; a target without Accord shows
-- the game's information. Also: a different guild name is rejected, the other faction is never asked, the menu entry
-- and its fallbacks, the limits of both sides, the request without a guild key, the switch `discovery` off.
local function A() return AzerothAccord end
-- The hooks of the discovery alone: the Accord card entry (#512) hooks the same menus.
local function discoveryHooks(tag) return Mock.menu.Hooked(tag) - (AzerothAccord.MemberCardMenu.state.hooked > 0 and 1 or 0) end
local function D() return AzerothAccord.Discovery end
local function GP() return AzerothAccord.GuildProfile end

local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = BOB },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C" },
	{ name = "Cora", class = "PRIEST", rank = 3, guid = "Player-1-00000C0D" },
	{ name = "Dain", class = "ROGUE", rank = 3, guid = "Player-1-00000C0E" },
	{ name = "Elda", class = "DRUID", rank = 3, guid = "Player-1-00000C0F" },
	{ name = "Fenn", class = "HUNTER", rank = 3, guid = "Player-1-00000C10" },
}

-- A character without a guild, with a player targeted who is in the guild "Accord" (same faction).
local function outsider(features)
	return function(Mk)
		Mk.features = features or { discovery = true }
		Mk.player.name, Mk.player.guid = "Seeker", ME
		Mk.guild.Leave()
		Mk.players.Set("target", { name = "Bob", second = "Stone", guid = BOB, faction = "Horde", guild = "Accord",
			members = 42, points = 0 })
	end
end

-- The menus without the blacklist's own entry (M19.10, checked in test_blacklist), for the tests that count entries.
local MENU_ONLY = { discovery = true, personal = false }

-- A member (rank 3) of the guild "Accord" with Accord.
local function member(features)
	return function(Mk)
		Mk.features = features or { discovery = true }
		Mk.player.name, Mk.player.guid = "Aria", ME
		Mk.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
	end
end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target, opts = opts }
		return original(self, dist, msg, opts)
	end
	return out
end

local function gprof(list)
	local out = {}
	for _, e in ipairs(list) do if e.msg.t == "GPROF" then out[#out + 1] = e end end
	return out
end

-- A message from another player, through the codec and the transport, as the wire brings it.
local function deliver(sender, fields)
	local text = assert(A().Codec:Encode("GPROF", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

-- What a message looks like after the wire: encoded and decoded.
local function wire(msg)
	local text = assert(A().Codec:Encode(msg.t, msg))
	return assert(A().Codec:Decode(text))
end

local function output() return table.concat(Mock.PlainOutput(), "\n") end

-- Every value (not key) inside a table that is a string.
local function stringValues(v, out)
	out = out or {}
	if type(v) == "string" then out[#out + 1] = v
	elseif type(v) == "table" then for _, x in pairs(v) do stringValues(x, out) end end
	return out
end

local function keysOf(t)
	local out = {}
	for k in pairs(t or {}) do out[#out + 1] = tostring(k) end
	table.sort(out)
	return out
end

-- Every string anywhere inside a value.
local function strings(v, out)
	out = out or {}
	if type(v) == "string" then out[#out + 1] = v
	elseif type(v) == "table" then for k, x in pairs(v) do strings(k, out) strings(x, out) end end
	return out
end

local function content()
	return { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 0, note = "Be kind", disc = "accord-guild" }
end

-- The guild's record, straight into the store as a member holds it after the sync.
local function putRecord(fields)
	local rec = { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(), on = true, pub = 31,
		first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(content()) do rec[k] = v end
	for k, v in pairs(fields or {}) do rec[k] = v end
	truthy(GP().ValidRecord(rec), "a valid record")
	A().Store:Records("gprofile")["profile"] = rec
	return rec
end

-- A data answer as a member would send it.
local function dataAnswer(over)
	local p = { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level.", lang1 = 5, pace = 2,
		tags = { 1 }, rec = 1, first = 1767225600, upd = 1767312000, v = 1 }
	local msg = { k = "data", g = "Accord", f = "Horde", p = p, at = 1767312000 }
	for k, v in pairs(over or {}) do msg[k] = v end
	return msg
end

---------------------------------------------------------------------------------------------------------------------
describe("the menu entry Discover guild (SPEC-25 §8)", function()
	before_boot(outsider(MENU_ONLY))

	it("shows on another player of the same faction for a character without a guild, and asks", function()
		eq(discoveryHooks("MENU_UNIT_TARGET"), 1)
		eq(discoveryHooks("MENU_UNIT_FRIEND"), 1)
		local root = Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })
		eq(#root.buttons, 1)
		eq(root.buttons[1].text, "Discover guild")
		local sent = capture()
		root.buttons[1].fn()
		eq(#gprof(sent), 1, "the click asks")
		eq(gprof(sent)[1].target, "Bob-Stone", "the whole name of the unit, never the first name alone")
	end)

	it("never shows for the other faction, a creature, oneself, or with the switch off (Q152)", function()
		Mock.players.Set("target", { name = "Orc", second = "Far", guid = "Player-1-00000F00", faction = "Alliance", guild = "Other" })
		eq(#Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" }).buttons, 0, "the other faction")
		Mock.players.Set("target", nil)
		Mock.creatures.Set("target", { id = 61, name = "Hogger", class = "elite" })
		eq(#Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target", name = "Hogger" }).buttons, 0, "a creature")
		Mock.creatures.Set("target", nil)
		eq(#Mock.menu.Open("MENU_UNIT_PLAYER", { unit = "player" }).buttons, 0, "oneself")
		eq(#Mock.menu.Open("MENU_UNIT_FRIEND", { name = "Seeker" }).buttons, 0, "oneself from the chat")
		eq(#Mock.menu.Open("MENU_UNIT_FRIEND", { name = "Ann", server = "Dale" }).buttons, 1, "a name in the chat")
		A().Features.discovery = false
		eq(#Mock.menu.Open("MENU_UNIT_FRIEND", { name = "Ann", server = "Dale" }).buttons, 0, "switch off")
	end)

	it("the fallbacks: /accord guild Name and /accord guild with a player targeted", function()
		local sent = capture()
		truthy(Mock.Slash("/accord guild Ann-Dale"))
		eq(gprof(sent)[1].target, "Ann-Dale")
		Mock.Slash("/accord guild")
		eq(gprof(sent)[2].target, "Bob-Stone")
		Mock.players.Set("target", nil)
		Mock.ClearOutput()
		Mock.Slash("/accord guild")
		contains(output(), "Target a player, or type /accord guild Name.")
	end)
end)

describe("the menu when Blizzard_Menu loads late (R47)", function()
	before_boot(function(Mk) outsider(MENU_ONLY)(Mk) Mk.menu.Remove() end)

	it("is hooked at ADDON_LOADED, and the fallback works before", function()
		falsy(A().DiscoveryMenu.state.hooked > 0)
		contains(A().DiscoveryMenu.Status(), "not available")
		truthy(D():Ask({ unit = "target" }), "the command works without the menu")
		Mock.menu.Load()
		eq(discoveryHooks("MENU_UNIT_TARGET"), 1)
		contains(A().DiscoveryMenu.Status(), "hooked 6 menus")
	end)

	it("takes a secret name or unit of a menu as no target, never comparing it (API-02)", function()
		local M = A().DiscoveryMenu
		eq(M.Spec({ chatTarget = "Kel Varn" }).name, "Kel Varn")
		local old = issecretvalue
		issecretvalue = function(v) return v == "Kel Varn" or v == "target" or old(v) end
		local spec = M.Spec({ chatTarget = "Kel Varn" })
		local unit = M.Spec({ unit = "target" })
		issecretvalue = old
		isNil(spec); isNil(unit)
	end)
end)

describe("a character in a guild (Q143)", function()
	before_boot(member(MENU_ONLY))

	it("sees no entry and cannot ask", function()
		Mock.players.Set("target", { name = "Zed", second = "Far", guid = "Player-1-00000F01", faction = "Horde", guild = "Other" })
		eq(#Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" }).buttons, 0)
		local sent = capture()
		local ok, why = D():Ask({ unit = "target" })
		falsy(ok); eq(why, "guild")
		eq(#gprof(sent), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("asking (SPEC-25 §6.1, §6.3, §6.4)", function()
	before_boot(outsider())

	it("leaves without a guild key and carries the game's guild name; the other faction is never asked", function()
		local sent = capture()
		local req = D():Ask({ unit = "target" })
		notNil(req)
		local e = gprof(sent)[1]
		eq(e.dist, "WHISPER"); eq(e.msg.k, "ask"); eq(e.msg.n, "Accord"); isNil(e.msg.h)
		truthy(e.opts.guildless)
		Mock.Advance(1)
		eq(#Mock.chat.sent, 1, "it went: no guild to wait for")
		Mock.players.Set("target", { name = "Orc", second = "Far", guid = "Player-1-00000F00", faction = "Alliance", guild = "Other" })
		local ok, why = D():Ask({ unit = "target" })
		falsy(ok); eq(why, "faction")
		eq(#gprof(sent), 1, "nothing to the other faction")
	end)

	it("is dropped if the character joins a guild while it waits", function()
		Mock.chat.lockdown = true
		truthy(D():Ask({ name = "Ann-Dale" }))
		Mock.Advance(1)
		Mock.guild.Set{ name = "New Home", myRank = 4, members = {} }
		Mock.chat.lockdown = false
		Mock.Advance(6)
		eq(#Mock.chat.sent, 0, "a guildless request never leaves from inside a guild")
	end)

	it("asks the same player once in 10 minutes and at most 6 players in 10 minutes (Q145)", function()
		truthy(D():Ask({ name = "Ann-Dale" }))
		Mock.ClearOutput()
		local ok, why, left = D():Ask({ name = "ann dale" })
		falsy(ok); eq(why, "wait"); truthy(left > 590)
		contains(output(), "you can ask again in 10 min")
		for i = 1, 5 do truthy(D():Ask({ name = "Other" .. i .. "-Dale" })) end
		ok, why = D():Ask({ name = "Seventh-Dale" })
		falsy(ok); eq(why, "busy")
		Mock.Advance(601)
		truthy(D():Ask({ name = "Seventh-Dale" }))
		truthy(D():Ask({ name = "Ann-Dale" }), "10 minutes later")
	end)

	it("a request without an answer stops counting after 2 minutes; an answered one keeps counting (#472)", function()
		truthy(D():Ask({ name = "Ann-Dale" }))
		deliver("Ann-Dale", { k = "none", g = "Accord" })
		for i = 1, 5 do truthy(D():Ask({ name = "Silent" .. i .. "-Dale" })) end
		Mock.Advance(119)
		local ok, why, left = D():Ask({ name = "Next-Dale" })
		falsy(ok); eq(why, "busy"); truthy(left > 0 and left < 2, "the seconds until a place is free")
		Mock.Advance(2)
		ok, why = D():Ask({ name = "Silent1-Dale" })
		falsy(ok); eq(why, "wait", "the same silent player still waits 10 minutes")
		for i = 1, 5 do truthy(D():Ask({ name = "Next" .. i .. "-Dale" }), "freed " .. i) end
		ok, why = D():Ask({ name = "Next6-Dale" })
		falsy(ok); eq(why, "busy", "the answered one still counts: never more than 6")
		Mock.Advance(121)
		for i = 6, 10 do truthy(D():Ask({ name = "Next" .. i .. "-Dale" })) end
		ok, why = D():Ask({ name = "Next11-Dale" })
		falsy(ok); eq(why, "busy")
		Mock.Advance(360)   -- 10 minutes after the answered one
		for i = 11, 16 do truthy(D():Ask({ name = "Next" .. i .. "-Dale" })) end
	end)

	it("an answer that is dropped still keeps its place (#472)", function()
		for i = 1, 6 do
			truthy(D():Ask({ name = "Other" .. i .. "-Dale" }))
			deliver("Other" .. i .. "-Dale", { k = "data" })
		end
		Mock.Advance(121)
		local ok, why = D():Ask({ name = "Seventh-Dale" })
		falsy(ok); eq(why, "busy")
	end)

	it("a different guild name is rejected (Q150); the right one is taken and held", function()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer({ g = "Other Guild" }))
		eq(D():Current().status, "asking", "another guild's answer is dropped")
		deliver("Bob-Stone", dataAnswer())
		local req = D():Current()
		eq(req.status, "data")
		eq(req.guildName, "Accord")
		truthy(req.held.confirmed, "the unit's guild confirmed it")
		eq(D():Held("Accord").p.sub, "Friendly raiders")
		eq(D():Held("Accord").h, GP().Print(D():Held("Accord").p))
	end)

	it("drops an answer nobody asked for, one from another name, one again, one late", function()
		deliver("Eve-Stone", dataAnswer())
		eq(D():Held("Accord"), nil, "nobody asked")
		D():Ask({ unit = "target" })
		deliver("Eve-Stone", dataAnswer())
		eq(D():Current().status, "asking", "not the name asked")
		Mock.Advance(31)
		deliver("Bob-Stone", dataAnswer())
		eq(D():Current().status, "noanswer", "too late")
		isNil(D():Held("Accord"))
	end)

	it("takes an answer after the 15 s of waiting but within 30 s", function()
		D():Ask({ unit = "target" })
		Mock.Advance(16)
		eq(D():Current().status, "noanswer")
		deliver("Bob-Stone", { k = "none", g = "Accord" })
		eq(D():Current().status, "none")
		contains(output(), "Accord uses Accord but has not published a profile.")
		deliver("Bob-Stone", dataAnswer())
		eq(D():Current().status, "none", "one answer per request")
	end)

	it("from the chat, without a unit, the guild name is the answer's own and says so (Q150)", function()
		D():Ask({ name = "Ann", server = "Dale" })
		Mock.ClearOutput()
		deliver("Ann-Dale", dataAnswer({ g = "Far Guild" }))
		local req = D():Current()
		eq(req.status, "data")
		falsy(req.held.confirmed)
		contains(output(), "Guild name as given by this player's Accord")
	end)

	-- review APP-02: a request by name has no confirmation of the game, so its answer can name any guild
	it("never replaces a confirmed copy with an answer the game did not confirm (review APP-02)", function()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer())
		truthy(D():Held("Accord").confirmed)
		Mock.Advance(601)
		D():Ask({ name = "Eve", server = "Dale" })
		local p = dataAnswer().p
		p.sub = "Fake recruiters"
		deliver("Eve-Dale", dataAnswer({ p = p }))
		local held = D():Held("Accord")
		eq(held.p.sub, "Friendly raiders", "the confirmed copy stays")
		truthy(held.confirmed)
	end)

	it("makes an answer safe: only the public fields, numbers only in the statistics", function()
		D():Ask({ unit = "target" })
		local p = dataAnswer().p
		p.on, p.pub, p.apps, p.author, p.roster = true, 127, true, "Player-1-00000C0C", { "Bob", "Boss" }
		p.sub = "Raiders |cffff0000red|r"
		deliver("Bob-Stone", dataAnswer({ p = p, st = { m = 80, a7 = 30, u7lo = 20, u7hi = 25, max = 12, cls = { [8] = 5 },
			names = { "Bob" }, last = { [BOB] = 1 } } }))
		local held = D():Held("Accord")
		notNil(held)
		for _, k in ipairs({ "on", "pub", "apps", "author", "roster" }) do isNil(held.p[k], k) end
		eq(held.p.sub, "Raiders ||cffff0000red||r", "no formatting code")
		deepEq(keysOf(held.st), { "a7", "cls", "m", "max", "u7hi", "u7lo" })
		for _, s in ipairs(stringValues(held.st)) do fail("a string in the statistics: " .. s) end
	end)

	it("a request with the fingerprint held gets `same` and keeps the copy", function()
		D():Ask({ unit = "target" })
		deliver("Bob-Stone", dataAnswer())
		local h = D():Held("Accord").h
		Mock.Advance(601)
		local sent = capture()
		D():Ask({ unit = "target" })
		eq(gprof(sent)[1].msg.h, h, "the held fingerprint goes with the request")
		deliver("Bob-Stone", { k = "same", h = h })
		eq(D():Current().status, "data")
		eq(D():Current().held.h, h)
	end)

	it("demo mode sends nothing", function()
		A().Demo:Enter()
		local ok, why = D():Ask({ unit = "target" })
		falsy(ok); eq(why, "demo")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a target without Accord: the game's information (SPEC-25 §7, Q144, Q153)", function()
	before_boot(outsider())

	it("shows the game's guild and members after 15 s without an answer, never 'does not use Accord'", function()
		local req = D():Ask({ unit = "target" })
		eq(Mock.players.notified, 1, "one inspect")
		Mock.Advance(1)
		eq(req.game.guild, "Accord"); eq(req.game.members, 42); isNil(req.game.points, "0 points are not shown")
		eq(Mock.players.cleared, 1, "the inspect Accord started is cleared")
		Mock.ClearOutput()
		Mock.Advance(15)
		eq(req.status, "noanswer")
		local out = output()
		contains(out, "No answer from this player's Accord. They may not use Accord, or may be busy")
		contains(out, "The game says: guild Accord, 42 members.")
		falsy(out:find("does not use Accord", 1, true))
	end)

	it("from the chat: no inspect, and the player is told to target them", function()
		D():Ask({ name = "Ann-Dale" })
		eq(Mock.players.notified, 0)
		Mock.ClearOutput()
		Mock.Advance(16)
		contains(output(), "Target this player to see their guild.")
	end)

	it("no inspect in combat, with the game's inspect window open, or within 10 s of the last", function()
		Mock.world.inCombat = true
		local req = D():Ask({ unit = "target" })
		eq(Mock.players.notified, 0); eq(req.game.guild, "Accord", "the guild's name comes at once anyway")
		Mock.world.inCombat = false
		Mock.players.inspectWindow = true
		Mock.players.Set("target", { name = "Cid", second = "Stone", guid = "Player-1-00000B10", faction = "Horde", guild = "Accord" })
		D():Ask({ unit = "target" })
		eq(Mock.players.notified, 0)
		Mock.players.inspectWindow = false
		Mock.players.Set("target", { name = "Dee", second = "Stone", guid = "Player-1-00000B11", faction = "Horde", guild = "Accord" })
		D():Ask({ unit = "target" })
		eq(Mock.players.notified, 1)
		Mock.players.Set("target", { name = "Eli", second = "Stone", guid = "Player-1-00000B12", faction = "Horde", guild = "Accord" })
		D():Ask({ unit = "target" })
		eq(Mock.players.notified, 1, "one inspect every 10 s")
	end)

	it("an inspect that never answers is cleared after 5 s", function()
		Mock.players.Set("target", { name = "Bob", second = "Stone", guid = BOB, faction = "Horde", guild = "Accord", silent = true })
		local req = D():Ask({ unit = "target" })
		Mock.Advance(6)
		eq(Mock.players.cleared, 1)
		isNil(req.game.members)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("answering (SPEC-25 §6.2, §6.3, §6.5)", function()
	before_boot(member())

	it("an outsider receives only the public parts, with the guild's name and faction, no names", function()
		putRecord()
		local sent = capture()
		truthy(deliver("Stranger-Far", { k = "ask" }))
		local out = gprof(sent)
		eq(#out, 1)
		eq(out[1].target, "Stranger-Far"); eq(out[1].dist, "WHISPER"); eq(out[1].opts.ttl, 20)
		local msg = wire(out[1].msg)
		eq(msg.k, "data"); eq(msg.g, "Accord"); eq(msg.f, "Horde")
		deepEq(keysOf(msg.p), { "days", "desc", "emb", "first", "lang", "lang1", "minI", "minL", "newb", "note", "pace", "rec",
			"sub", "t0", "t1", "tags", "upd", "v", "want" })
		isNil(msg.p.disc, "Contact is off"); isNil(msg.st, "Members is off")
		eq(msg.h, GP().Print(msg.p))
		local names = { Aria = true, Bob = true, Boss = true, Cora = true, Dain = true, Elda = true, Fenn = true }
		for _, s in ipairs(strings(msg)) do
			falsy(names[s], "a member's name: " .. s)
			falsy(s:find("^Player%-"), "a GUID: " .. s)
		end
		Mock.Advance(1)
		Mock.Advance(5)
		truthy(#Mock.chat.sent >= 1, "sent from inside the guild to a player outside it")
		eq(Mock.chat.sent[1].chatType, "WHISPER"); eq(Mock.chat.sent[1].target, "Stranger-Far")
	end)

	it("with Members on and 5 or more active: the statistics, numbers only", function()
		putRecord({ pub = 127 })
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		local msg = wire(gprof(sent)[1].msg)
		eq(msg.p.disc, "accord-guild", "Contact is on")
		notNil(msg.st)
		eq(msg.st.a7, 7)
		for _, s in ipairs(stringValues(msg.st)) do fail("a string in the statistics: " .. s) end
	end)

	it("answers `none` when not published, `same` for the fingerprint held", function()
		putRecord({ on = false })
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		deepEq(wire(gprof(sent)[1].msg).k, "none")
		eq(gprof(sent)[1].msg.g, "Accord")
		local rec = putRecord()
		local h = GP().Answer(rec).h
		deliver("Other-Far", { k = "ask", h = h })
		local same = gprof(sent)[2].msg
		eq(same.k, "same"); eq(same.h, h); isNil(same.p)
	end)

	it("stays silent before the first sync exchange when it has no record, then answers `none`", function()
		local sent = capture()
		deliver("Stranger-Far", { k = "ask" })
		eq(#gprof(sent), 0, "no `none` for a record that may not be here yet")
		A().Sync.Lacks = function() return false end
		deliver("Other-Far", { k = "ask" })
		eq(gprof(sent)[1].msg.k, "none")
	end)

	it("a flood of requests is refused: one answer per sender in 10 minutes, 20 profiles and 40 answers an hour", function()
		local rec = putRecord()
		local sent = capture()
		for _ = 1, 5 do deliver("Stranger-Far", { k = "ask" }) end
		eq(#gprof(sent), 1, "the same sender: one answer, the others ignored in silence")
		for i = 1, 30 do deliver("Asker" .. i .. "-Far", { k = "ask" }) end
		eq(#gprof(sent), 20, "20 profiles an hour")
		local h = GP().Answer(rec).h
		for i = 31, 60 do deliver("Asker" .. i .. "-Far", { k = "ask", h = h }) end
		eq(#gprof(sent), 40, "40 answers an hour in all")
		local ign = D():DebugLines()
		contains(table.concat(ign, "\n"), "hour")
		falsy(table.concat(ign, "\n"):find("Asker", 1, true), "never a name in /accord debug")
		Mock.Advance(3601)
		deliver("Late-Far", { k = "ask" })
		eq(#gprof(sent), 41, "the next hour")
	end)

	it("forgets a sender once its window is over, and keeps it inside (review M-25)", function()
		putRecord()
		local sent = capture()
		local st = D().state()
		deliver("Old-Far", { k = "ask" })
		Mock.Advance(D().ANSWER_EVERY - 1)
		deliver("Mid-Far", { k = "ask" })
		eq(#keysOf(st.answered), 2, "still inside the window")
		deliver("Old-Far", { k = "ask" })
		eq(#gprof(sent), 2, "no second answer inside it")
		Mock.Advance(6)
		deliver("New-Far", { k = "ask" })
		deepEq(keysOf(st.answered), { "mid-far", "new-far" })
		st.logoAnswered["gone-far"] = -D().LOGO_EVERY
		local code = "x"
		local GL, get, print_ = A().GuildLogo, A().GuildLogo.Get, A().GuildLogo.Print
		GL.Get, GL.Print = function() return code end, function() return "0123abcd" end
		deliver("New-Far", { k = "lask", h = "0123abcd" })
		GL.Get, GL.Print = get, print_
		deepEq(keysOf(st.logoAnswered), { "new-far" })
	end)

	it("a sender that floods the decoder is in quarantine, outside the guild too (SPEC-11 §6.3)", function()
		putRecord()
		A().Transport.FLOOD = { 300, 60 }
		local sent = capture()
		for _ = 1, 10 do deliver("Noisy-Far", { k = "ask", n = string.rep("x", 40) }) end
		truthy(A().Transport:IsQuarantined("Noisy-Far"))
		eq(#gprof(sent), 1)
	end)

	it("an answer that has not left within 20 s is dropped", function()
		putRecord()
		Mock.chat.lockdown = true
		deliver("Stranger-Far", { k = "ask" })
		Mock.Advance(21)
		Mock.chat.lockdown = false
		Mock.Advance(6)
		eq(#Mock.chat.sent, 0)
	end)

	it("GPROF is the only type taken from outside the roster", function()
		local IL = A().ItemLevel
		local before = IL.state.stats.ignored
		A().Transport:OnReceive(assert(A().Codec:Encode("GEAR", { k = "ask" })), "WHISPER", "Stranger-Far")
		eq(IL.state.stats.ignored, before + 1, "another type from outside the roster is dropped as before")
		isNil(IL:Pending("Stranger-Far"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch `discovery` turned off", function()
	before_boot(outsider({ personal = false, discovery = false }))

	it("no entry, no command, no request, no answer", function()
		eq(discoveryHooks("MENU_UNIT_TARGET"), 0)
		Mock.ClearOutput()
		Mock.Slash("/accord guild Ann-Dale")
		contains(output(), "Unknown command")
		local ok, why = D():Ask({ name = "Ann-Dale" })
		falsy(ok); eq(why, "off")
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("two clients and an outsider", function()
	it("the outsider gets the profile from a member who holds the synced record, and only its public parts", function()
		local function roster(i)
			local list = {}
			for j = 1, 2 do
				if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j == 1 and 1 or 3 } end
			end
			return list
		end
		local sim = Sim.new{ clients = 3, officers = { 1 }, latency = { 0.05, 0.2 }, seed = 41,
			setup = function(Mk, i)
				Mk.features = { discovery = true }
				if i == 3 then Mk.guild.Leave()
				else Mk.guild.Set{ name = "Sim Guild", myRank = i == 1 and 1 or 3, officerRanks = 1, members = roster(i) } end
			end }
		sim:advance(200)
		local a1, a2, a3 = sim:client(1):addon(), sim:client(2):addon(), sim:client(3):addon()
		local f = content()
		local rec = a1.GuildProfile:Commit(f, nil, { pub = 31, on = true })
		notNil(rec, "the officer publishes")
		sim:advance(60)
		notNil(a2.Store:Get("gprofile", "profile"), "synced to the member")
		local req = a3.Discovery:Ask({ name = Sim.nameOf(2) })
		notNil(req, "the outsider asks the member")
		sim:advance(10)
		eq(req.status, "data")
		local held = a3.Discovery:Held("Sim Guild")
		notNil(held)
		deepEq(held.p, a2.GuildProfile.Public(a2.Store:Get("gprofile", "profile")))
		isNil(held.p.disc)
		isNil(a3.Store:Get("gprofile", "profile"), "nothing enters the outsider's store")
		eq(#Mock.errors, 0)
	end)

	it("a member who comes later has it without a page, and answers for the guild; the page Profile still says that it loads (M39.2)", function()
		local function roster(i)
			local list = {}
			for j = 1, 2 do
				if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j == 1 and 1 or 3 } end
			end
			return list
		end
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 2 }, latency = { 0.05, 0.2 }, seed = 43, levels = true,   -- no page is open
			setup = function(Mk, i)
				Mk.features = { discovery = true }
				if i == 3 then Mk.guild.Leave()
				else Mk.guild.Set{ name = "Sim Guild", myRank = i == 1 and 1 or 3, officerRanks = 1, members = roster(i) } end
			end }
		sim:advance(200)
		notNil(sim:client(1):addon().GuildProfile:Commit(content(), nil, { pub = 31, on = true }))
		sim:advance(60)
		sim:client(2):login()
		sim:advance(1500)
		local a2, a3 = sim:client(2):addon(), sim:client(3):addon()
		notNil(a2.Store:Get("gprofile", "profile"), "no page was opened")
		eq(a2.Sync:Lacks("gprofile"), false)
		notNil(a3.Discovery:Ask({ name = Sim.nameOf(2) }))
		sim:advance(10)
		notNil(a3.Discovery:Held("Sim Guild"), "the member answers")
		eq(a2.Sync:Loading({ "gprofile", "glogo", "gstats", "gcat" }), false, "no page is open")
		eq(a2.Sync:Want({ "gprofile", "glogo", "gstats", "gcat" }), true, "the page opens: it still asks")
		eq(a2.Sync:Loading({ "gprofile", "glogo", "gstats", "gcat" }), true)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The list without a cap (M24.2; SPEC-25 §16.6, §16.11; CAT-06). With the switch `catalog` off the list stays the one
-- of M20, at most Discovered.MAX guilds (test_guildless_home).
describe("the discovered guilds with the catalogue (M24.2)", function()
	local function DD() return A().Discovered end
	before_boot(outsider({ discovery = true, catalog = true }))

	local function profile(sub)
		return { sub = sub or "Friendly raiders", lang1 = 5, lang = 16, first = 1767225600, upd = 1767312000, v = 1 }
	end
	local function put(name, over)
		local e = { g = name, f = "Horde", p = profile(), got = GetServerTime() }
		for k, v in pairs(over or {}) do e[k] = v end
		return DD():Put(e)
	end

	it("keeps 1000 guilds and reads them back safely after a reload", function()
		for i = 1, 1000 do truthy(put("Guild " .. i, { cat = i % 2 == 0 or nil, asked = GetServerTime() })) end
		eq(DD():Count(), 1000)
		Mock.Reload()
		eq(DD():Count(), 1000)
		eq(#DD():List(), 1000)
		local first, last = DD():Find("Guild 1"), DD():Find("Guild 1000")
		notNil(first, "no cap: the oldest stays")
		isNil(first.cat); eq(last.cat, true); eq(last.asked, GetServerTime())
		eq(last.h, GP().Print(last.p))
		eq(#Mock.errors, 0)
	end)

	it("reads an entry without the new fields, and makes the new ones safe", function()
		truthy(put("Old Guild"))
		truthy(put("Odd Guild"))
		local saved = A().Config.db.personal.discovered
		local old, odd = DD().IdOf(DD():Find("Old Guild")), DD().IdOf(DD():Find("Odd Guild"))
		saved[old].cat, saved[old].asked, saved[old].hidden = nil, nil, nil
		saved[odd].cat, saved[odd].asked, saved[odd].hidden = "yes", "yesterday", 1
		Mock.Reload()
		eq(DD():Count(), 2)
		for _, id in ipairs({ old, odd }) do
			local e = DD():Get(id)
			notNil(e)
			isNil(e.cat); isNil(e.asked); isNil(e.hidden)
		end
		eq(#Mock.errors, 0)
	end)

	it("keeps the day of the last automatic request and the mark of the catalogue across a new answer", function()
		truthy(put("Accord", { cat = true }))
		local t = GetServerTime()
		notNil(DD():Asked("Accord"))
		Mock.Advance(100)
		local e = put("Accord")   -- asked by hand: no `cat` in it
		eq(e.cat, true); eq(e.asked, t)
		eq(#Mock.errors, 0)
	end)

	it("remembers a guild asked without an answer until its sleep is over, and never shows it", function()
		local t = GetServerTime()
		local note = DD():Asked("Silent")
		eq(note.asked, t); isNil(note.p)
		eq(DD():Count(), 0); eq(#DD():List(), 0); isNil(DD():Find("Silent"))
		Mock.Reload()
		eq(DD():Note("Silent").asked, t, "the sleep survives a reload")
		eq(DD():Count(), 0)
		Mock.Advance(DD().SLEEP + 1)
		Mock.Reload()
		isNil(DD():Note("Silent"), "the note left")
		truthy(DD():Asked("Silent"))
		truthy(put("Silent"))
		eq(DD():Count(), 1)
		notNil(DD():Find("Silent").asked)
		eq(#Mock.errors, 0)
	end)

	it("does not bring a hidden guild back on its own; an answer asked by hand does", function()
		truthy(put("Accord", { cat = true }))
		local saved = A().Config.db.personal.discovered
		local id = next(saved)
		saved[id] = { g = "Accord", f = "Horde", r = saved[id].r, hidden = true, p = saved[id].p }
		Mock.Reload()
		Mock.Advance(DD().SLEEP + 1)
		Mock.Reload()
		eq(DD():Count(), 0)
		eq(DD():Note("Accord").hidden, true, "a hidden note stays")
		isNil(DD():Note("Accord").p, "and holds no profile")
		isNil(put("Accord", { cat = true }))
		eq(DD():Count(), 0)
		truthy(put("Accord"))
		eq(DD():Count(), 1)
		isNil(DD():Find("Accord").hidden)
		eq(#Mock.errors, 0)
	end)

	it("drops what is neither an entry nor a note", function()
		truthy(put("Accord"))
		local saved = A().Config.db.personal.discovered
		local r = saved[next(saved)].r
		saved[r .. "|Horde|empty"] = { g = "Empty", f = "Horde", r = r }
		saved[r .. "|Horde|broken"] = { g = "Broken", f = "Horde", r = r, p = 5, asked = GetServerTime() }
		Mock.Reload()
		eq(DD():Count(), 1)
		isNil(DD():Note("Empty")); isNil(DD():Note("Broken"))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Who answers an automatic request (M24.4; SPEC-25 §16.5, CAT-01): only a guild that chose the catalogue, with c = 1.
local function putCatalog(on)
	A().Store:Records("gcat")["catalog"] = { id = "catalog", author = "Player-1-00000C0C", rev = 1, time = GetServerTime(),
		on = on, since = 20261204 }
end

describe("answering an automatic request (SPEC-25 §16.5)", function()
	before_boot(member({ discovery = true, catalog = true }))

	it("answers data and same with c = 1 for a listed guild; a request by hand never carries c", function()
		local rec = putRecord()
		putCatalog(true)
		truthy(A().GuildCatalog:Listed())
		local sent = capture()
		truthy(deliver("Auto-Far", { k = "ask", a = 1, n = "Accord" }))
		local msg = wire(gprof(sent)[1].msg)
		eq(msg.k, "data"); eq(msg.c, 1); eq(msg.g, "Accord")
		isNil(msg.p.disc, "only the parts switched on, as by hand")
		truthy(deliver("Held-Far", { k = "ask", a = 1, h = GP().Answer(rec).h }))
		msg = wire(gprof(sent)[2].msg)
		eq(msg.k, "same"); eq(msg.c, 1)
		truthy(deliver("Hand-Far", { k = "ask" }))
		isNil(gprof(sent)[3].msg.c)
		contains(table.concat(D():DebugLines(), "\n"), "heard 2, answered 2")
	end)

	it("stays silent without the switch on a published profile, and a right-click after it is still answered", function()
		local sent = capture()
		local function silent(why, sender)
			deliver(sender, { k = "ask", a = 1, n = "Accord" })
			eq(#gprof(sent), 0, why)
		end
		silent("no record at all", "A-Far")
		putRecord()
		silent("a published profile, no choice of the officers", "B-Far")
		putCatalog(false)
		silent("switched off", "C-Far")
		putCatalog(true)
		putRecord({ on = false })
		silent("the profile taken back", "D-Far")
		A().Store:Records("gprofile")["profile"] = nil
		A().Sync.Lacks = function() return false end
		silent("no profile: not even a `none`", "E-Far")
		eq(next(D().state().answered), nil, "nothing remembered")
		contains(table.concat(D():DebugLines(), "\n"), "unlisted 5")
		putRecord()
		putCatalog(false)
		silent("off again", "F-Far")
		deliver("F-Far", { k = "ask" })
		eq(gprof(sent)[1].msg.k, "data", "the same player by right-click")
	end)

	it("counts automatic and manual requests in the same limits (SPEC-25 §6.3)", function()
		local rec = putRecord()
		putCatalog(true)
		local sent = capture()
		deliver("One-Far", { k = "ask", a = 1 })
		deliver("One-Far", { k = "ask" })
		eq(#gprof(sent), 1, "one answer per sender in 10 minutes")
		for i = 1, 30 do deliver("Asker" .. i .. "-Far", { k = "ask", a = i % 2 == 0 and 1 or nil }) end
		eq(#gprof(sent), 20, "20 profiles an hour in all")
		local h = GP().Answer(rec).h
		for i = 31, 60 do deliver("Asker" .. i .. "-Far", { k = "ask", a = 1, h = h }) end
		eq(#gprof(sent), 40, "40 answers an hour in all")
	end)
end)

describe("an automatic request with the switch `catalog` off", function()
	before_boot(member({ discovery = true, catalog = false }))

	it("is not answered, whatever the store holds", function()
		putRecord()
		putCatalog(true)
		local sent = capture()
		deliver("Auto-Far", { k = "ask", a = 1 })
		eq(#gprof(sent), 0)
		deliver("Auto-Far", { k = "ask" })
		eq(gprof(sent)[1].msg.k, "data")
	end)
end)
