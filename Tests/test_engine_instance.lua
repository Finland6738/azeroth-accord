-- Inside an instance, on a flight, in a vehicle (M30.2; Engine/Away.lua, SPEC-29 §6.6, SPEC-02 §4.8): the raid's sets travel first hand, what
-- the player asks for by hand is answered, and nothing else is sent, answered or worked out; afterwards the lists decide again.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

local function guild(n, officers, opts)
	opts = opts or {}
	opts.clients, opts.officers, opts.seed = n, officers, opts.seed or 7
	local net = Net.new(opts)
	for i = 1, n do net.clients[i].opened.all = true net.clients[i]:Login() end
	net:advance(90)
	return net
end
local function body(c, set, id) return (c:Body(set, id) or {}).n end
-- The packets that a client sends from now on: { [type] = n }.
local function watch(net, c)
	local out = {}
	net.tap = function(from, _, text) if from == c then local kind = text:sub(2, 2) out[kind] = (out[kind] or 0) + 1 end end
	return out
end

-- The jobs that a client starts from now on, { [label] = n }, but for the look at the keys, which never stops (M39.2); and what ends it.
local function works(c)
	local jobs, job = {}, c.node.job
	c.node.job = function(label, fn, always)
		if label ~= "care" then jobs[label] = (jobs[label] or 0) + 1 end
		return job(label, fn, always)
	end
	return jobs, function() c.node.job = job end
end
local function toConfirm(officer) return #officer.node.authority:ToConfirm(officer.keys.writer) end

describe("the engine inside an instance", function()
	it("the sets that travel there are those of M25's pause", function()
		local Sets, today = E().Sets, { raidev = true, season = true, guildcfg = true, legacy = true, events = true }
		for name, set in pairs(Sets.LIST) do eq(set.raid == true, today[name] == true, name) end
	end)

	it("takes a raid's record from its writer, and no other one; nothing is sent", function()
		local net = guild(4, { 1 })
		local boss, raider = net.clients[1], net.clients[2]
		raider.inside = true
		net:advance(5)
		local sent = watch(net, raider)
		boss.node:Write("accounts", boss.guid, { n = 1 })
		net:advance(30)
		-- the list of this change was not looked at here, so the next one is told from a list that is not here
		boss.node:Write("guildcfg", "loot", { n = 2 })
		net:advance(30)
		eq(body(raider, "guildcfg", "loot"), 2) isNil(body(raider, "accounts", boss.guid))
		eq(body(net.clients[3], "accounts", boss.guid), 1, "outside they have both")
		boss.node:Write("guildcfg", "loot", { n = 3 })
		net:advance(30)
		eq(body(raider, "guildcfg", "loot"), 3, "a later version of it too")
		boss.node:Write("guildcfg", "loot", nil, true)
		net:advance(30)
		isNil(body(raider, "guildcfg", "loot"), "and its deletion")
		eq(next(sent), nil, "silent")
		raider.inside = false
		truthy(net:settle(900))
		eq(body(raider, "accounts", boss.guid), 1)
		eq(next(raider.node.ledger.heard), nil, "the lists say it now")
	end)

	it("what is written inside reaches who is outside and who is inside, also when it does not fit in a message", function()
		local net = guild(5, { 1 })
		local boss, raider, outside = net.clients[1], net.clients[2], net.clients[3]
		boss.inside, raider.inside = true, true
		net:advance(5)
		boss.node:Write("accounts", boss.guid, { n = 1 })
		net:advance(60)
		isNil(body(outside, "accounts", boss.guid), "the rest waits")
		local long = {}
		for i = 1, 400 do long[i] = ("%08X"):format(Net.random() * 2 ^ 31) end
		boss.node:Write("raidev", "C:1", { n = 7, list = table.concat(long, " ") })
		net:advance(60)
		eq(body(raider, "raidev", "C:1"), 7, "inside") eq(#raider:Body("raidev", "C:1").list, 400 * 9 - 1)
		eq(body(outside, "raidev", "C:1"), 7, "outside")
		eq(body(outside, "accounts", boss.guid), 1, "the list names all the changes of its shelf, so this one went with it")
		raider.node:Write("season", "E:1:" .. raider.guid, { n = 4 })   -- on the shelf of the pages
		net:advance(60)
		for _, i in ipairs({ 1, 3, 4, 5 }) do eq(body(net.clients[i], "season", "E:1:" .. raider.guid), 4, "client " .. i) end
	end)

	it("nothing goes out during a boss, and the raid's record goes after it", function()
		local net = guild(3, { 1 })
		local boss = net.clients[1]
		boss.inside = true
		net:advance(5)
		boss.held = true
		local sent = watch(net, boss)
		boss.node:Write("guildcfg", "loot", { n = 1 })
		net:advance(300)
		eq(next(sent), nil)
		boss.held = false
		net:advance(30)
		eq(body(net.clients[2], "guildcfg", "loot"), 1)
	end)

	it("believes only the player who wrote it, and nothing that a later list left out", function()
		local net = guild(4, { 1 })
		local boss, raider, liar = net.clients[1], net.clients[2], net.clients[3]
		boss.node:Write("raidev", "F:1", { n = 1 })
		net:advance(30)
		local old
		for leaf, rev in pairs(boss.node.ledger.revs) do if rev.s == "raidev" then old = rev end end
		boss.node:Write("raidev", "F:1", { n = 2 })
		net:advance(60)
		eq(body(raider, "raidev", "F:1"), 2)
		raider.node.ledger:DropRevision(E().Revision.Leaf(old))
		raider.inside = true
		net:advance(2)
		local gate = raider.node.gate
		eq(select(2, gate:FirstHand(old, boss.guid, boss.name)), "old")
		local R = E().Revision
		local new = R.New({ set = "raidev", id = "F:2", author = boss.guid, writer = boss.keys.writer, stamp = R.Stamp(net.epoch + net.t), session = boss.node.writer.session, names = {}, body = { n = 9 } })
		local word, why = gate:FirstHand(new, liar.guid, liar.name)
		eq(word, "wait") eq(why, "key")
		isNil(body(raider, "raidev", "F:2"))
		local mine = R.New({ set = "raidev", id = "F:2", author = liar.guid, writer = liar.keys.writer, stamp = R.Stamp(net.epoch + net.t), session = liar.node.writer.session, names = {}, body = { n = 9 } })
		word, why = gate:FirstHand(mine, liar.guid, liar.name)
		eq(word, "refused") eq(why, "right", "an officer's event")
		isNil(body(raider, "raidev", "F:2")) eq(next(raider.node.ledger.heard), nil, "and nothing of it is left")
		eq(gate:FirstHand(new, boss.guid, boss.name), "taken")
		eq(body(raider, "raidev", "F:2"), 9)
	end)

	it("what was heard inside is still there after a /reload", function()
		local net = guild(3, { 1 })
		local boss, raider = net.clients[1], net.clients[2]
		raider.inside = true
		net:advance(5)
		boss.node:Write("raidev", "F:1", { n = 1 })
		net:advance(30)
		raider:Logout() raider:Login()
		net:advance(5)
		eq(body(raider, "raidev", "F:1"), 1)
		-- the one who wrote it takes it back while nobody inside can hear: after the instance it goes
		raider.held = true
		boss.node:Write("raidev", "F:1", nil, true)
		net.loss = 1
		net:advance(30)
		net.loss, raider.held, raider.inside = 0, false, false
		truthy(net:settle(1800))
		isNil(body(raider, "raidev", "F:1"))
	end)

	it("a raid that leaves together does not speak at the same moment", function()
		local net = guild(8, { 1 })
		for i = 1, 8 do net.clients[i].inside = true end
		net:advance(60)
		for i = 1, 8 do net.clients[i].node:Write("accounts", net.clients[i].guid, { n = i }) end
		net:advance(60)
		local from, first = net.t, {}
		net.tap = function(c) first[c.index] = first[c.index] or net.t - from end
		for i = 1, 8 do net.clients[i].inside = false end
		net:advance(70)
		local low, high = 99, 0
		for i = 1, 8 do truthy(first[i], "client " .. i) low, high = math.min(low, first[i]), math.max(high, first[i]) end
		truthy(low >= 5, "not at once: " .. low) truthy(high - low >= 10, "spread: " .. (high - low))
		truthy(net:settle(900))
	end)

	it("what the player asks for by hand comes, and only that", function()
		local net = guild(4, { 1 })
		local a, b = net.clients[2], net.clients[3]
		b.node:Write("recipes", b.guid .. ":171", { n = 1 })
		truthy(net:settle(600))
		a.inside = true
		net:advance(5)
		b.node:Write("recipes", b.guid .. ":171", { n = 2, pad = ("x"):rep(900) })
		b.node:Write("contacts", b.guid, { n = 3 })
		net.clients[4].node:Write("recipes", net.clients[4].guid .. ":171", { n = 4 })
		net:advance(60)
		eq(body(a, "recipes", b.guid .. ":171"), 1)
		local sent = watch(net, a)
		a.node:ByHand("recipes", a.node:LinesOf(function(guid) return guid == b.guid end))
		net:advance(60)
		eq(body(a, "recipes", b.guid .. ":171"), 2)
		isNil(body(a, "recipes", net.clients[4].guid .. ":171"), "nobody asked for this one")
		truthy(sent.W >= 1 and sent.W <= 3, "questions: " .. tostring(sent.W))
		sent.W = nil
		eq(next(sent), nil)
		isNil(a.node:LinesOf(function() return false end), "nobody could have it")
		-- the first question gets lost: it is asked again
		net:advance(130)
		b.node:Write("recipes", b.guid .. ":171", { n = 5 })
		net:advance(8)
		b.node:Write("accounts", b.guid, { n = 6 })   -- his other shelf: no answer to this question
		net.loss = 1
		a.node:ByHand("recipes", a.node:LinesOf(function(guid) return guid == b.guid end))
		net:advance(5)
		net.loss = 0
		net:advance(100)
		eq(body(a, "recipes", b.guid .. ":171"), 5) isNil(body(a, "accounts", b.guid))
	end)

	it("an announcement of the own key that waited when the instance began still goes", function()
		local net = guild(2, { 1 })
		local a, sent = net.clients[2], nil
		a.node.wire:Send("I", ("x"):rep(105), "GUILD", nil, "control", "I")
		a.node.wire:Send("B", ("x"):rep(121), "GUILD", nil, "control", "B")
		a.inside = true
		sent = watch(net, a)
		net:advance(5)
		deepEq(sent, { I = 1 })
	end)

	it("costs nothing while the others go on: no job but the look at the keys, no packet, no list looked at", function()
		local net = guild(6, { 1 })
		local raider, late = net.clients[2], net.clients[3]
		net:advance(1200)   -- until the officer has confirmed every key: that comes in there too (the next test)
		eq(toConfirm(net.clients[1]), 0)
		late:Logout()
		raider.inside = true
		net:advance(5)
		local sent, jobs, stop = watch(net, raider), works(raider)
		local lists = raider.node.gate.stats.taken.list
		for n = 1, 60 do
			local c = net.clients[4 + n % 3]
			c.node:Write("accounts", c.guid, { n = n })
			net:advance(20)
		end
		eq(next(sent), nil) eq(next(jobs), nil, "no work") eq(raider.node.gate.stats.taken.list, lists)
		late:Login()   -- and he asks the guild for what he missed
		for _ = 1, 60 do
			net:advance(4)
			isNil(next(raider.node.exchanges.GUILD.offers), "no answer is planned") isNil(raider.node.gossip.GUILD.plan)
		end
		eq(body(late, "accounts", net.clients[4].guid), 60, "the others answered")
		eq(toConfirm(net.clients[1]), 0, "the same key again: nothing to confirm")
		eq(next(sent), nil, "not from inside")
		jobs.key = nil   -- his announcement is looked at: it costs nothing when his key is known
		eq(next(jobs), nil)
		for n = 1, 10 do
			net.clients[1].node:Write("raidev", "F:" .. n, { n = n })
			net:advance(20)
		end
		for n = 1, 10 do eq(body(raider, "raidev", "F:" .. n), n) end
		eq(jobs.raid, 10, "one for each record of the raid") jobs.raid = nil
		eq(next(jobs), nil)
		raider.inside = false
		stop()
		truthy(net:settle(900), "and afterwards it has the rest")
	end)

	it("while an officer confirms the keys: one job for each of those messages, no other one, and nothing is sent", function()
		local net = guild(6, { 1 })
		local boss, raider = net.clients[1], net.clients[2]
		truthy(toConfirm(boss) > 0)
		raider.inside = true
		net:advance(5)
		local sent, jobs = watch(net, raider), works(raider)
		local said, wire = 0, boss.node.wire
		local send = wire.Send
		wire.Send = function(w, kind, bytes, dist, ...)
			local ok, why = send(w, kind, bytes, dist, ...)
			if ok and kind == "U" and dist == "GUILD" then said = said + 1 end
			return ok, why
		end
		net:advance(1200)
		eq(toConfirm(boss), 0)
		truthy(said > 0)
		eq(jobs.raid, said) jobs.raid = nil
		eq(next(jobs), nil) eq(next(sent), nil)
		for i = 3, 6 do eq(raider.node.authority:Confirmed(net.clients[i].keys.writer, net.clients[i].guid), true, "it counts there, client " .. i) end
	end)
end)

describe("a whisper from outside the guild", function()
	it("is not looked at, but for the messages that may come from there", function()
		local net = guild(2, { 1 })
		local a, seen = net.clients[1], {}
		a.node.host.guidOf = function() return nil end
		a.node.exchanges.GUILD.OnUnit = function() seen[#seen + 1] = "U" end
		a.node.services.OnDirect = function() seen[#seen + 1] = "D" end
		a.node:Got("U", "x", "WHISPER", "Stranger")
		a.node:Got("D", "x", "WHISPER", "Stranger")
		deepEq(seen, { "D" })
	end)
end)
