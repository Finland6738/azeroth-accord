-- Security never stops (M39.2; ADR 0062, SPEC-29 §6.6): in an instance, on a flight and in a fight the officers' channel goes on with what security
-- needs, a revoked key is said and heard, and everything else rests as before. Only the client itself stops it, and then it leaves first.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

local function guild(n, officers, opts)
	opts = opts or {}
	opts.clients, opts.officers, opts.seed = n, officers, opts.seed or 11
	local net = Net.new(opts)
	for i = 1, n do net.clients[i].opened.all = true net.clients[i]:Login() end
	net:advance(120)
	return net
end
local function body(c, set, id) return (c:Body(set, id) or {}).n end
-- The packets that a client sends from now on, as "type channel", in their order.
local function watch(net, c)
	local out = {}
	net.tap = function(from, _, text, dist) if from == c then out[#out + 1] = text:sub(2, 2) .. " " .. dist end end
	return out
end
-- What each list that a client says on GUILD from now on has that the one before had not, as { [set] = how many }.
local function told(c)
	local out, last, wire = {}, {}, c.node.wire
	local function now(shelf) local seal = c.node.ledger:OpenSeals(c.keys.writer, shelf)[1] return seal and seal.L or E().Seal.EmptyList() end
	for shelf = 1, 2 do last[shelf] = now(shelf) end
	local send = wire.Send
	wire.Send = function(w, kind, bytes, dist, ...)
		local writer, shelf
		if kind == "U" then writer, shelf = E().Exchange.HeadOf(bytes) end
		if dist == "GUILD" and writer == c.keys.writer then
			local sets, list = {}, now(shelf)
			for _, e in ipairs((E().Seal.Differences(last[shelf], list))) do sets[e.s] = (sets[e.s] or 0) + 1 end
			out[#out + 1], last[shelf] = sets, list
		elseif dist == "GUILD" then out[#out + 1] = { ["not an own list: " .. kind] = 1 } end
		return send(w, kind, bytes, dist, ...)
	end
	return out
end
-- The same player with a new key on the same file; returns the old one.
local function newKey(c)
	local old, file = c.keys, c.g
	c:Logout()
	c.keys, c.net.t = nil, c.net.t + 1
	file.writer = {}
	c:Login(file)
	return old
end

describe("security in an instance, on a flight and in a fight", function()
	it("is these sets and no other one", function()
		local always = { secwatch = true, seclabel = true, gapp = true, gblock = true, _bind = true, _revoke = true, _endorse = true, ["_endorse!"] = true }
		for name, set in pairs(E().Sets.LIST) do
			eq(set.always == true, always[name] == true, name)
			eq(set.away == true, set.raid == true or set.always == true, name)
		end
	end)

	for _, where in ipairs({ "inside", "fight" }) do
		it("reaches the officers and leaves them, and their other sets rest until the end: " .. where, function()
			local net = guild(5, { 1, 2, 3 })
			local a, b, c = net.clients[1], net.clients[2], net.clients[3]
			b[where] = true
			net:advance(5)
			a.node:Write("onotes", "note", { n = 1 })
			a.node:Write("gblock", "one", { n = 2 })
			net:advance(120)
			eq(body(b, "gblock", "one"), 2, "it comes")
			b.node:Write("gblock", "two", { n = 3 })
			net:advance(120)
			for i, x in ipairs({ a, c }) do eq(body(x, "gblock", "two"), 3, "it goes, " .. i) end
			for _, i in ipairs({ 4, 5 }) do isNil(body(net.clients[i], "gblock", "one"), "never to a member") end
			b[where] = nil
			truthy(net:settle(1200))
			eq(body(b, "onotes", "note"), 1, "and the rest afterwards")
		end)

		it("what was missed is asked for and given there: " .. where, function()
			local net = guild(4, { 1, 2 })
			local a, b = net.clients[1], net.clients[2]
			b:Logout()
			a.node:Write("gblock", "one", { n = 1 })
			a.node:Write("onotes", "note", { n = 2 })
			net:advance(60)
			a[where], b[where] = true, true
			b:Login()
			net:advance(600)
			eq(body(b, "gblock", "one"), 1)
			isNil(body(b, "onotes", "note"), "not asked for and not given")
			a[where], b[where] = nil, nil
			net:advance(1200)
			eq(body(b, "onotes", "note"), 2, "it was not forgotten")
		end)

		it("a note that is signed there together with security waits for the end: " .. where, function()
			local net = guild(3, { 1, 2 })
			local a, b = net.clients[1], net.clients[2]
			a[where] = true
			net:advance(5)
			a.node:Write("onotes", "note", { n = 1 })
			a.node:Write("gblock", "one", { n = 2 })
			net:advance(120)
			eq(body(b, "gblock", "one"), 2)
			isNil(body(b, "onotes", "note"), "its entry came, not the content")
			a[where] = nil
			net:advance(600)
			eq(body(b, "onotes", "note"), 1, "asked for and given afterwards")
		end)

		it("a revoked key is heard, written down and told: " .. where, function()
			local net = guild(6, { 1, 2 })
			local victim, other = net.clients[4], net.clients[5]
			victim.node:Write("accounts", victim.guid, { n = 666 })
			net:advance(300)
			eq(body(other, "accounts", victim.guid), 666)
			local old = newKey(victim)
			net:advance(120)
			for i = 1, 6 do net.clients[i][where] = true end
			net:advance(5)
			eq(victim.node:Revoke(old.writer, 0), true)
			net:advance(1500)
			for i = 1, 6 do
				local c = net.clients[i]
				truthy(c.node.authority:RevokedAt(old.writer), "client " .. i)
				isNil(c.node.ledger.seals[old.writer] and next(c.node.ledger.seals[old.writer]), "its lists are gone, client " .. i)
			end
			local written = 0
			for _, rev in pairs(other.node.ledger.revs) do if rev.s == "_revoke" then written = written + 1 end end
			truthy(written >= 1, "an officer's record of it reached a member")
		end)
	end

	it("in a fight nothing else is sent, and nothing else is worked out", function()
		local net = guild(4, { 1 })
		local a, member = net.clients[1], net.clients[2]
		net:advance(1200)   -- until the officer has confirmed every key: that is security too, and speaks on GUILD (the next test)
		eq(#a.node.authority:ToConfirm(a.keys.writer), 0)
		a.fight = true
		net:advance(2)
		local sent, jobs, job = watch(net, a), {}, a.node.job
		a.node.job = function(label, fn, always) if not always then jobs[label] = true end return job(label, fn, always) end
		a.node:Write("accounts", a.guid, { n = 1 })
		a.node:Write("guildcfg", "loot", { n = 2 })
		member.node:Write("accounts", member.guid, { n = 3 })
		net:advance(300)
		for _, what in ipairs(sent) do truthy(what:find("OFFICER", 1, true), what) end
		isNil(body(a, "accounts", member.guid), "what came waits for the end")
		jobs.receive, jobs.key = nil, nil   -- a message that came: it waits in its job
		eq(next(jobs), nil)
		a.fight, a.node.job = nil, job
		net:advance(120)
		eq(body(a, "accounts", member.guid), 3)
		eq(body(member, "guildcfg", "loot"), 2, "and what was written in it goes")
	end)

	it("in a fight GUILD hears an officer only when a key is confirmed: what else waits goes with that list, and makes none", function()
		local net = guild(4, { 1 })
		local a = net.clients[1]
		local due = #a.node.authority:ToConfirm(a.keys.writer)
		truthy(due > 0)
		a.fight = true
		net:advance(2)
		local sent, lists, confirmed = watch(net, a), told(a), 0
		a.node:Write("accounts", a.guid, { n = 1 })
		a.node:Write("guildcfg", "loot", { n = 2 })
		net:advance(1200)
		for _, what in ipairs(sent) do truthy(what == "U GUILD" or what:find("OFFICER", 1, true), what) end
		for i, sets in ipairs(lists) do
			local names = {}
			for name, n in pairs(sets) do names[#names + 1] = name .. " " .. n end
			truthy((sets._bind or 0) > 0, "list " .. i .. " of " .. #lists .. " brings a confirmed key: " .. table.concat(names, ", "))
			confirmed = confirmed + sets._bind
		end
		eq(confirmed, due)
	end)

	it("while the client lets nothing out it waits too, and then leaves before the rest", function()
		local net = guild(3, { 1, 2 })
		local a = net.clients[1]
		a.held = true
		net:advance(2)
		local sent = watch(net, a)
		for i = 1, 10 do a.node.wire:Send("U", ("x"):rep(150 + i), "GUILD", nil, "data", "waits" .. i) end
		a.node:Write("gblock", "one", { n = 1 })
		net:advance(60)
		eq(#sent, 0)
		a.held = nil
		net:advance(1)
		local first
		for _, what in ipairs(sent) do if what:sub(1, 1) == "U" then first = first or what end end
		eq(first, "U OFFICER")
	end)

	it("a full lane of other messages leaves room for security", function()
		local net = guild(2, { 1 })
		local wire = net.clients[1].node.wire
		net.clients[1].held = true
		local n = 0
		while wire:Send("U", ("x"):rep(150), "GUILD", nil, "data", "k" .. n) do n = n + 1 end
		truthy(n > 10)
		eq(wire:Send("U", ("y"):rep(150), "OFFICER", nil, "data", "security"), true)
	end)

	it("a list that is worked out when a fight begins says the truth after it, although its key was revoked meanwhile", function()
		local net = guild(3, { 1, 2 })
		local a, b = net.clients[1], net.clients[2]
		for i = 1, 120 do b.node:Write("onotes", "g" .. i, { n = i }) end
		net:advance(60)
		local ledger, writer, shelf = a.node.ledger, b.keys.writer, E().Sets.SHELVES.officer
		truthy(next(ledger:Entries(writer, shelf)))
		local shelves = ledger.seals[writer]
		local co = coroutine.create(function() ledger:Relist(writer, shelf, nil, coroutine.yield) end)
		truthy(coroutine.resume(co))
		eq(coroutine.status(co), "suspended")
		shelves[shelf] = nil   -- what Ledger:Revoke does
		ledger:Relist(writer, shelf)
		eq(next(ledger:Entries(writer, shelf)), nil)
		while coroutine.status(co) ~= "dead" do truthy(coroutine.resume(co)) end
		eq(next(ledger:Entries(writer, shelf)), nil, "nothing of it came back")
	end)
end)

-- An ordinary job stands still in a fight and one of security goes on: what the first one goes on with may have changed.
describe("a job that stands still while security goes on", function()
	local function begin(fn) local co = coroutine.create(fn) truthy(coroutine.resume(co)) eq(coroutine.status(co), "suspended") return co end
	local function finish(co) while coroutine.status(co) ~= "dead" do local ok, err = coroutine.resume(co) truthy(ok, err) end end

	it("contents that waited for their list: some went in the pause, the others are tried", function()
		local net = guild(2, { 1 })
		local a, b = net.clients[1], net.clients[2]
		for i = 1, 5 do b.node:Write("wish", b.guid .. ":" .. i, { n = i }) end
		net:advance(60)
		local ledger, gate, leaves = a.node.ledger, a.node.gate, {}
		for leaf, rev in pairs(ledger.revs) do if rev.s == "wish" then leaves[#leaves + 1] = { leaf, rev } end end
		eq(#leaves, 5)
		for _, x in ipairs(leaves) do   -- as if they had come before their list
			ledger:DropRevision(x[1])
			gate.waiting[x[1]] = { x[2], E().Revision.Day(net.epoch + net.t) }
			gate.nWaiting, gate.waitBytes = gate.nWaiting + 1, gate.waitBytes + #(x[2].b or "") + 200
		end
		local co = begin(function() gate:Retry(b.keys.writer, 2, coroutine.yield) end)
		local gone, left = nil, 0
		for _, x in ipairs(leaves) do if gate.waiting[x[1]] and not gone then gone = x[1] gate:Drop(gone) end end   -- as the full memory of the gate does
		truthy(gone)
		finish(co)
		for _, x in ipairs(leaves) do if ledger.revs[x[1]] then left = left + 1 end end
		eq(left, 4, "all but the one that went") isNil(ledger.revs[gone])
		eq(gate.nWaiting, 0) eq(gate.waitBytes, 0)
	end)

	it("the sweep of the old lists: one of them goes, and in the pause another shelf of the writer has its first", function()
		local net = guild(2, { 1 })
		local keep, step = net.clients[1].node.keep, E().Retention.STEP
		E().Retention.STEP = 1                                   -- a pause at each one
		local closed = {}
		for i = 1, 6 do closed["w" .. i] = { [2] = { { day = 0, t = i, n = 1, next = 0, nextn = 0 } } } end   -- all of them too old
		keep.saved.closed = closed
		local co = begin(function() keep:Sweep(coroutine.yield) end)
		while coroutine.status(co) ~= "dead" do
			for i = 1, 6 do      -- of three from the start, of the others at the moment in which the old one is gone and the table is still looked at
				local shelves = closed["w" .. i]
				if shelves and not shelves[3] and (i <= 3 or not shelves[2]) then shelves[3] = { { day = keep.ledger:Today(), t = 9, n = 1, next = 0, nextn = 0 } } end
			end
			local ok, err = coroutine.resume(co)
			truthy(ok, err)
		end
		E().Retention.STEP = step
		for i = 1, 6 do isNil((closed["w" .. i] or {})[2]) end
		for i = 1, 3 do eq(#closed["w" .. i][3], 1) end
	end)

	it("the sweep of the own gaps: the own list changes meanwhile", function()
		local net = guild(2, { 1 })
		local a = net.clients[1]
		local keep, step, n = a.node.keep, E().Retention.STEP, 0
		for i = 1, 12 do a.node:Write("gblock", "g" .. i, { n = i }) end
		net:advance(30)
		E().Retention.STEP = 1
		local ledger, looked = a.node.ledger, false                -- true once the sweep looks at the own list of the officers' shelf
		ledger.Entries = function(self, writer, shelf) looked = looked or shelf == 3 return E().Ledger.Entries(self, writer, shelf) end
		local co = begin(function() keep:Sweep(coroutine.yield) end)
		while coroutine.status(co) ~= "dead" do
			if looked and n < 20 then
				n, net.t = n + 1, net.t + 1
				for i = 1, 12 do a.node:Write("gblock", "g" .. i, { n = 100 * n + i }) end
				a.node.writer:Seal(3)                               -- all that was in the list before leaves it
			end
			local ok, err = coroutine.resume(co)
			truthy(ok, err)
		end
		E().Retention.STEP, ledger.Entries = step, nil
		truthy(looked)
	end)
end)
