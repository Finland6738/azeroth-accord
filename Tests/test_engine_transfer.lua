-- Asking, answering, resuming in the new sync engine (Engine/Exchange.lua, Engine/Node.lua; M29.3, SPEC-29 §9.3, §9.4): T2, T3, T4,
-- T11, T18, T33 (the part of the exchange), ENG-P2, ENG-P3.
local Net = include("engine_net.lua")

local function deep(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = deep(v) end
	return out
end
local function many(net, i, n, size)
	for k = 1, n do truthy(net.clients[i].node:Write("recipecat", tostring(k), { n = k, text = ("x"):rep(size or 40) .. k })) end
end
local function held(c)
	local n = 0
	for _, rev in pairs(c.node.ledger.revs) do if rev.s == "recipecat" then n = n + 1 end end
	return n
end
local function settled(net, most, note)
	local took, who, why = net:settle(most)
	truthy(took, ("%s: client %s, %s"):format(note or "not in step", tostring(who), tostring(why)))
	return took
end

describe("a transfer", function()
	for _, seed in ipairs({ 31, 32, 33 }) do
	it("cut after every few packets, by a reload or a crash in turn: the rest arrives, and nearly nothing comes twice, seed " .. seed, function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = seed }
		for i = 1, 3 do net.clients[i].opened.all = true end
		net.clients[1]:Login() net.clients[2]:Login()
		net:advance(60)
		for k = 1, 60 do   -- text that does not shrink
			local text = {}
			for i = 1, 100 do text[i] = string.char(32 + Net.pick(90)) end
			truthy(net.clients[2].node:Write("recipecat", tostring(k), { n = k, text = table.concat(text) }))
		end
		settled(net, 1800)
		local c, packets, cuts, got, twice, file, again = net.clients[3], 0, 0, {}, 0, {}, {}
		c.ready = function(node)
			local take = node.gate.Revision
			node.gate.Revision = function(gate, rev, ...)
				local word, why = take(gate, rev, ...)
				if rev.s == "recipecat" and word == "taken" then
					if got[rev.i] then twice = twice + 1 again[#again + 1] = rev.i .. ":" .. tostring(why) .. "@" .. net.t end
					got[rev.i] = true
				end
				return word, why
			end
			local receive = node.Receive
			node.Receive = function(self, ...) packets = packets + 1 return receive(self, ...) end
		end
		c:Login()
		for _ = 1, 12000 do
			net:advance(1)
			if packets >= 7 then
				packets, cuts = 0, cuts + 1
				local before = held(c)
				if cuts % 3 == 0 then   -- a crash: the file of the last clean exit is what is left
					c:Logout(true)
					c.g, got = deep(file), {}
					for _, rev in pairs(file.revs or {}) do got[rev.i] = true end
					net:advance(1)
					c:Login()
				else                    -- a reload: the saved tables are those that were there
					c:Logout()
					file = deep(c.g)
					net:advance(1)
					c:Login()
					eq(held(c), before, "kept through the cut")
				end
			end
			if held(c) == 60 then break end
		end
		eq(held(c), 60, "after " .. cuts .. " cuts")
		truthy(cuts >= 6, "cut " .. cuts .. " times")
		truthy(twice <= 9, ("%d came again in %d cuts: %s"):format(twice, cuts, table.concat(again, " ")))   -- at most one message of two who answered at the same moment
	end)
	end

	for _, missing in ipairs({ 1, 17, 50, 99, 100 }) do
		it("any " .. missing .. " of 100 versions missing, the author and the officers away, one member online: complete", function()
			local net = Net.new{ clients = 4, officers = { 1 }, seed = 40 + missing, loss = 0.02 }
			for i = 1, 4 do net.clients[i].opened.all = true net.clients[i]:Login() end
			net:advance(60)
			many(net, 2, 100)
			settled(net, 3600)
			net.clients[1]:Logout() net.clients[2]:Logout() net.clients[4]:Logout()
			local c, ids = net.clients[4], {}
			for leaf, rev in pairs(c.g.revs) do if rev.s == "recipecat" then ids[#ids + 1] = leaf end end
			eq(#ids, 100)
			table.sort(ids)
			for k = 1, missing do c.g.revs[table.remove(ids, Net.pick(#ids))] = nil end
			c:Login()
			eq(held(c), 100 - missing)
			settled(net, 3600)
			eq(held(c), 100)
		end)
	end

	it("a content over one message goes in slices: to one who asks, to the whole guild, through losses, and from who does not own it", function()
		local net = Net.new{ clients = 6, officers = { 1 }, seed = 71, loss = 0.05 }
		for i = 1, 6 do net.clients[i].opened.all = true end
		for i = 1, 4 do net.clients[i]:Login() end
		net:advance(60)
		local rng, big = 7, {}
		for i = 1, 11000 do rng = (rng * 16807) % 2147483647 big[i] = string.char(33 + rng % 90) end
		big = table.concat(big)                                                        -- what does not get shorter
		truthy(net.clients[2].node:Write("recipecat", "165", { n = big }))
		truthy(net.clients[1].node:Write("handbook", "P:1", { n = ("The raid begins at nine. "):rep(200) }))
		settled(net, 3600)
		for i = 1, 4 do eq((net.clients[i]:Body("recipecat", "165") or {}).n, big, "client " .. i) end
		net.clients[2]:Logout()                                                        -- its author is away
		net.clients[5]:Login()
		settled(net, 3600)
		eq((net.clients[5]:Body("recipecat", "165") or {}).n, big)
		eq(#(net.clients[5]:Body("handbook", "P:1") or {}).n, 5000)
		for i = 1, 5 do if net.clients[i].online then for _, e in pairs(net.clients[i].node.exchanges) do isNil(next(e.cuts), "nothing half here is left") end end end
	end)

	it("what the open page shows comes before the rest (SPEC-29 §9.3)", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 73 }
		for i = 1, 2 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		local a, late, text = net.clients[2], net.clients[3], ("x"):rep(150)
		for k = 1, 120 do a.node:Write("recipecat", tostring(k), { n = k, text = text .. Net.random() .. Net.random() .. Net.random() .. Net.random() }) end
		for k = 1, 12 do a.node:Write("wish", a.guid .. ":" .. k, { n = k }) end       -- the last written: without an order they would be first
		for k = 121, 240 do a.node:Write("recipecat", tostring(k), { n = k, text = text .. Net.random() .. Net.random() .. Net.random() .. Net.random() }) end
		settled(net, 3600)
		late.opened.all, late.first = true, { wish = true }
		late:Login()
		local function count(set) local n = 0 for _, rev in pairs(late.node.ledger.revs) do if rev.s == set then n = n + 1 end end return n end
		local others
		for _ = 1, 3600 do
			net:advance(1)
			if count("wish") == 12 and not others then others = count("recipecat") end
			if count("recipecat") == 240 then break end
		end
		truthy(others and others <= 20, "records of other pages that came before: " .. tostring(others))
		eq(count("recipecat"), 240, "and the rest comes all the same")
	end)

	it("slices that nobody asked for, or that do not fit together, are not kept", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 72 }
		for i = 1, 3 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		local e = net.clients[3].node.exchanges.GUILD
		local short = AzerothAccord.Engine.Gossip.Short(net.clients[2].node.writer.key.writer)
		for i = 1, 100 do e:OnUnit(string.char(4) .. short .. string.char(2) .. ("%09d"):format(i) .. string.char(9, 1) .. ("x"):rep(900), "C2", nil) end
		isNil(next(e.cuts))
	end)

	it("one that nobody has is asked for less and less, and stops nothing else (T4)", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 51 }
		for i = 1, 3 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		many(net, 2, 10)
		settled(net, 1800)
		for i = 1, 3 do net.clients[i]:Logout() end
		local lost
		for leaf, rev in pairs(net.clients[1].g.revs) do if rev.s == "recipecat" and rev.i == "5" then lost = leaf end end
		for i = 1, 3 do net.clients[i].g.revs[lost] = nil end
		net.clients[1]:Login() net.clients[3]:Login()
		net:advance(600)
		net:reset()
		net:advance(7200, 1)
		local w = net.byType.W or { n = 0 }
		-- two clients, each every 20 minutes at most: up to a tenth sooner by chance, and up to an eighth to go with other questions
		truthy(w.n <= 2 * (7200 / (1200 * (0.9 - 1 / 8)) + 2), "questions in two hours: " .. w.n)
		net.clients[1].node:Write("recipecat", "77", { n = 77 })
		net:advance(120)
		eq((net.clients[3]:Body("recipecat", "77") or {}).n, 77)
	end)

	it("what was written a moment before a logout is signed and told at the next login, also the same day", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 62 }
		for i = 1, 3 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(120)
		net.clients[2].node:Write("recipecat", "1", { n = 1 })
		net.clients[2]:Logout()
		net:advance(60)
		net.clients[2]:Login()
		settled(net, 600)
		eq((net.clients[3]:Body("recipecat", "1") or {}).n, 1)
	end)

	it("in a fight nothing is prepared, and what was planned does not go out old (SPEC-29 §9.1)", function()
		local net = Net.new{ clients = 4, officers = { 3 }, seed = 63 }   -- client 1 is no officer: it has no key to confirm
		for i = 1, 4 do net.clients[i].opened.all = true end
		for i = 1, 3 do net.clients[i]:Login() end
		net:advance(60)
		many(net, 2, 20)
		settled(net, 1800)
		local c = net.clients[1]
		c.held = true
		net.clients[4]:Login()
		net:advance(600)
		eq(c.node.wire:Waiting("data"), 0) eq(c.node.wire:Waiting("control"), 0)
		eq(held(net.clients[4]), 20, "from the other one")
		net:reset()
		c.held = false
		net:advance(120)
		eq((net.byType.U1 or { n = 0 }).n + (net.byType.U2 or { n = 0 }).n + (net.byType.U3 or { n = 0 }).n, 0, "nothing that everybody has by now")
	end)

	it("the provider leaves in the middle: another goes on", function()
		local net = Net.new{ clients = 5, officers = { 1 }, seed = 61 }
		for i = 1, 5 do net.clients[i].opened.all = true end
		for i = 1, 4 do net.clients[i]:Login() end
		net:advance(60)
		many(net, 2, 80, 80)
		settled(net, 1800)
		net.clients[5]:Login()
		local sender
		net.tap = function(from, _, _, _, target) if target == "C5" and not sender then sender = from end end
		for _ = 1, 600 do net:advance(1) if held(net.clients[5]) > 5 then break end end
		truthy(sender and sender.online, "somebody answers by whisper")
		sender:Logout()
		truthy(held(net.clients[5]) < 80)
		settled(net, 3600)
		eq(held(net.clients[5]), 80)
	end)
end)

local function report(net, label)
	local avg, most = net:rates()
	local k = {}
	for kind, v in pairs(net.kinds or {}) do k[#k + 1] = kind .. "=" .. v end
	table.sort(k)
	log(("%s: %.0f B/min on average, %.0f the most; %s"):format(label, avg, most, table.concat(k, " ")))
end

describe("the whole engine on a network", function()
	it("a change reaches everybody who is here", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 3 }
		for i = 1, 3 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		truthy(net.clients[2].node:Write("recipecat", "171", { n = 1 }))
		truthy(net.clients[1].node:Write("goals", "G:1", { n = 2 }))
		net:advance(120)
		for i = 1, 3 do
			eq((net.clients[i]:Body("recipecat", "171") or {}).n, 1, i)
			eq((net.clients[i]:Body("goals", "G:1") or {}).n, 2, i)
		end
	end)

	for s = 1, 8 do
		it("with one packet in five lost everybody agrees in the end, seed " .. s, function()
			local net = Net.new{ clients = 8, officers = { 1, 2 }, seed = s, loss = 0.2 }
			for i = 1, 8 do net.clients[i].opened.all = true net.clients[i]:Login() end
			net:advance(60)
			for i = 1, 8 do for k = 1, 5 do truthy(net.clients[i].node:Write("recipecat", tostring(i * 100 + k), { n = k })) end end
			local took, who, why = net:settle(3600)
			report(net, "seed " .. s .. " settled in " .. tostring(took))
			truthy(took, ("not settled in an hour: client %s, %s"):format(tostring(who), tostring(why)))
			for i = 1, 8 do for j = 1, 8 do eq((net.clients[i]:Body("recipecat", tostring(j * 100 + 5)) or {}).n, 5, i .. " lacks " .. j) end end
		end)
	end

	it("an announcement that got lost is asked for and made again", function()
		local net = Net.new{ clients = 4, officers = { 1 }, seed = 21 }
		for i = 1, 4 do net.clients[i].opened.all = true end
		local deaf, asked = true, 0
		for i = 1, 4 do net.clients[i]:Login() end
		local got = {}
		for i = 1, 4 do
			local node = net.clients[i].node
			got[i] = node.Got
			node.Got = function(self, kind, ...)
				if kind == "I" and deaf then return end
				if kind == "Q" then asked = asked + 1 end
				return got[i](self, kind, ...)
			end
		end
		net:advance(30)
		truthy(net.clients[2].node:Write("recipecat", "1", { n = 1 }))
		truthy(net.clients[3].node:Write("recipecat", "2", { n = 1 }))
		net:advance(15)
		eq(net.clients[4].node.authority:Speaks(net.clients[2].keys.writer, net.clients[2].guid) == true, false)
		deaf = false
		local took, who, why = net:settle(400)
		truthy(took, tostring(who) .. " " .. tostring(why))
		truthy(asked > 0)
	end)

	it("who comes late gets what an absent writer left", function()
		local net = Net.new{ clients = 4, officers = { 1 }, seed = 11 }
		for i = 1, 4 do net.clients[i].opened.all = true end
		for i = 1, 3 do net.clients[i]:Login() end
		net:advance(60)
		for k = 1, 40 do truthy(net.clients[2].node:Write("recipecat", tostring(k), { n = k, text = ("x"):rep(60) })) end
		truthy(net:settle(1800))
		net.clients[2]:Logout()
		net:advance(60)
		net.clients[4]:Login()
		local took, who, why = net:settle(1800)
		report(net, "late " .. tostring(took))
		truthy(took, tostring(who) .. " " .. tostring(why))
		eq((net.clients[4]:Body("recipecat", "40") or {}).n, 40)
	end)

	it("a transfer cut by a reload goes on and does not start again", function()
		local net = Net.new{ clients = 3, officers = { 1 }, seed = 5 }
		for i = 1, 3 do net.clients[i].opened.all = true end
		for i = 1, 2 do net.clients[i]:Login() end
		net:advance(60)
		for k = 1, 150 do truthy(net.clients[2].node:Write("recipecat", tostring(k), { n = k, text = ("x"):rep(100) })) end
		truthy(net:settle(3600))
		net.clients[3]:Login()
		local had = 0
		for _ = 1, 400 do
			net:advance(2)
			had = 0
			for _ in pairs(net.clients[3].node.ledger.revs) do had = had + 1 end
			if had > 20 then break end
		end
		truthy(had > 20 and had < 150, "cut at " .. had)
		net.clients[3]:Logout()
		net:advance(5)
		net.clients[3]:Login()
		local after = 0
		for _ in pairs(net.clients[3].node.ledger.revs) do after = after + 1 end
		eq(after, had)
		truthy(net:settle(3600))
		eq((net.clients[3]:Body("recipecat", "150") or {}).n, 150)
	end)

	it("nothing of the officers' shelf reaches a member", function()
		local net = Net.new{ clients = 5, officers = { 1, 2 }, seed = 7, loss = 0.1 }
		local leaks = 0
		net.tap = function(_, _, text, dist, target)
			if dist == "WHISPER" then
				local i = tonumber(target:match("%d+"))
				if not net.officers[i] then net.whispers = (net.whispers or 0) + 1 end
			end
		end
		for i = 1, 5 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		local Sets, set = AzerothAccord.Engine.Sets, nil
		for name, s in pairs(Sets.LIST or Sets.list or {}) do if s.shelf == "officer" and (not set or name < set) then set = name end end
		truthy(set, "a set of the officers")
		local leaf, why = net.clients[1].node:Write(set, "X:1", { n = 9 })
		truthy(leaf, set .. " " .. tostring(why))
		net:advance(900)
		for i = 3, 5 do
			for _, shelves in pairs(net.clients[i].node.ledger.seals) do if shelves[3] then leaks = leaks + 1 end end
			if net.clients[i].node.ledger.revs[leaf] then leaks = leaks + 1 end
		end
		eq(leaks, 0)
		truthy(net.clients[2].node.ledger.revs[leaf], "the other officer has it")
	end)

	it("a guild where nothing changes is nearly silent", function()
		local net = Net.new{ clients = 20, officers = { 1 }, seed = 9 }
		for i = 1, 20 do net.clients[i].opened.all = true net.clients[i]:Login() end
		net:advance(60)
		for i = 1, 20 do net.clients[i].node:Write("recipecat", tostring(i), { n = i }) end
		truthy(net:settle(3600))
		net:advance(3600, 1)
		net:reset()
		net:advance(3600, 1)
		report(net, "quiet hour of 20")
		local avg = net:rates()
		truthy(avg < 30, "bytes a minute " .. avg)
	end)
end)

local function E() return AzerothAccord.Engine end
local function guild(n, opts)
	opts.clients = n
	local net = Net.new(opts)
	for i = 1, n do net.clients[i].opened.all = true end
	return net
end
local function login(net, from, to) for i = from, to do net.clients[i]:Login() end end

describe("long lists", function()
	it("one of many pages arrives whole, and each page goes when the lane has room", function()
		local net = guild(4, { officers = { 1 }, seed = 81 })
		login(net, 1, 3)
		net:advance(60)
		many(net, 2, 600, 5)
		settled(net, 3600)
		net.clients[2]:Logout()
		net.clients[4]:Login()
		settled(net, 5400, "600 records")
		eq(held(net.clients[4]), 600)
		eq(net.clients[1].node.wire.stats.full + net.clients[3].node.wire.stats.full, 0, "a message that found no room")
	end)

	it("one of a computer with a year of sessions, some of them known only up to a moment", function()
		local net = guild(3, { officers = { 1 }, seed = 82 })
		login(net, 1, 2)
		net:advance(60)
		local s = net.clients[2].node.writer.saved.shelves[2]
		for k = 1, 390 do s.full[k] = k * 40000 + Net.pick(30000) end
		for _ = 1, 25 do s.part[Net.pick(16000000)] = E().Revision.Stamp(net.epoch - Net.pick(100000)) end
		many(net, 2, 12)
		settled(net, 1800)
		net.clients[2]:Logout()
		net.clients[3]:Login()
		settled(net, 1800, "390 sessions")
		eq(held(net.clients[3]), 12)
	end)

	it("pages that somebody invents spoil nothing, and nobody honest is blamed", function()
		local net = guild(5, { officers = { 1 }, seed = 83 })
		login(net, 1, 4)
		net:advance(60)
		many(net, 2, 200, 5)
		settled(net, 3600)
		local seal = net.clients[2].node.ledger:OpenSeals(net.clients[2].keys.writer, 2)[1]
		local B, c = E().Bytes, net.clients[5]
		net.clients[4]:Logout() net.clients[2]:Logout()
		c:Login()
		for _ = 1, 40 do
			for i = 1, 16 do
				c.node.exchanges.GUILD:OnUnit(string.char(2) .. B.FromText(seal.w) .. string.char(2) .. B.Number(seal.t, 5) .. B.Number(seal.n, 3) .. string.char(i)
					.. ("z"):rep(31), "C4", nil)
			end
			-- and a head of its own, with a false signature and invented fingerprints
			local W = E().Wire
			local head = net.clients[5].node and ("k"):rep(32) .. W.PackHead({ h = 2, w = seal.w, t = seal.t, n = seal.n, L = { c = 200 }, g = ("B"):rep(85) .. "A" }) .. ("\0"):rep(10) .. ("p"):rep(256)
			c.node.exchanges.GUILD:OnUnit(string.char(2) .. B.FromText(seal.w) .. string.char(2) .. B.Number(seal.t, 5) .. B.Number(seal.n, 3) .. string.char(0, 1, 1) .. head, "C4", nil)
			net:advance(30)
			if held(c) == 200 then break end
		end
		eq(held(c), 200)
		for i = 1, 3 do falsy(c.node.gate:Deaf("C" .. i)) eq((c.node.gate.senders["C" .. i] or { lies = 0 }).lies, 0, "blamed: C" .. i) end
	end)
end)

describe("who cannot be asked any more", function()
	it("a page of a former officer, taken out of the list after the demotion: a newcomer gets it on the word of the officers", function()
		local net = guild(5, { officers = { 1, 2, 3 }, seed = 91 })
		login(net, 1, 4)
		net:advance(120)
		local leaf = net.clients[3].node:Write("handbook", "P:1", { n = "how we raid" })
		truthy(leaf)
		settled(net, 1200)
		net:advance(120)
		net.officers[3] = nil
		for i = 1, 4 do net.clients[i].node:RightsChanged() end
		net:advance(600)
		net.clients[3].node.writer:LeaveOut(leaf, 2)
		net.clients[3].node.sealAt = net.t
		net:advance(300)
		eq(next(net.clients[1].node.ledger:Entries(net.clients[3].keys.writer, 2)), nil, "it is in no list of its writer")
		eq((net.clients[4]:Body("handbook", "P:1") or {}).n, "how we raid")
		net.clients[3]:Logout()
		net.clients[5]:Login()
		net:advance(1500)
		eq((net.clients[5]:Body("handbook", "P:1") or {}).n, "how we raid")
	end)
end)

describe("who wants to stop the others", function()
	it("claims everything again and again: the contents arrive all the same", function()
		local net = guild(5, { officers = { 1 }, seed = 101 })
		login(net, 1, 4)
		net:advance(60)
		many(net, 2, 40, 60)
		settled(net, 1800)
		net.clients[2]:Logout() net.clients[4]:Logout()   -- C4 only claims
		local c = net.clients[5]
		c:Login()
		local claim = E().Gossip.Short(net.clients[2].keys.writer) .. string.char(2 + 16 + 32)
		for _ = 1, 1800 do
			for _, i in ipairs({ 1, 3 }) do net.clients[i].node.exchanges.GUILD:OnClaim(claim, "C4") end
			net:advance(1)
			if held(c) == 40 then break end
		end
		eq(held(c), 40)
	end)

	it("says that it answers two by whisper: who was about to say the same to everybody goes on (M31.7)", function()
		local net = guild(2, { officers = { 1 }, seed = 103 })
		login(net, 1, 2)
		many(net, 1, 3, 60)
		settled(net, 600)
		local e, w = net.clients[1].node.exchanges.GUILD, net.clients[1].keys.writer
		local function after(askers, what)
			e.offers = {}
			for i = 1, askers do e:Offer(w, 2, E().Revision.MAX_STAMP, "asker" .. i, "all") end
			e:OnClaim(E().Gossip.Short(w) .. string.char(2 + what), "C2")
			return next(e.offers) ~= nil
		end
		eq(after(3, 32 + 64), true, "three asked: they are answered on the channel, and the others do not hear a whisper")
		eq(after(2, 32 + 64), false, "two: by whisper from here too")
		eq(after(3, 32), false, "said to everybody by somebody else")
		e.offers = {}
	end)

	it("contents that are like each other go many in a message, by what they weigh deflated (M31.7)", function()
		local net = guild(2, { officers = { 1 }, seed = 104 })
		login(net, 1, 2)
		local list, room = {}, E().Wire.Room(E().Wire.PARTS, "data")
		for i = 1, 40 do
			local body = {}
			for k = 1, 12 do body["slot" .. k] = { item = 20000 + i * 40 + k, note = "Dropped by the boss number " .. k } end
			local rev, leaf = E().Revision.New({ set = "buildkit", id = "S:" .. i, author = net.clients[1].guid, writer = net.clients[1].keys.writer, stamp = 1000 + i, session = 5, body = body })
			list[i] = { rev = rev, leaf = leaf }
		end
		local e = net.clients[1].node.exchanges.GUILD
		local each = #E().Wire.PackRevision(list[1].rev)
		local n = e:SendContents(list, "GUILD")
		truthy(n * each > room * 1.5, n .. " of " .. each .. " bytes")
		for i = 1, 20 do n = e:SendContents(list, "WHISPER", "C2") net.clients[1].node.wire.lanes.data.queue = {} end
		truthy(n > 0 and e.dense <= E().Exchange.DENSE)
	end)

	it("names lists that nobody has: the honest names keep their place", function()
		local net = guild(3, { officers = { 1 }, seed = 102 })
		login(net, 1, 3)
		local e = net.clients[1].node.exchanges.GUILD
		local now = E().Revision.Stamp(net.epoch)
		for i = 1, 700 do e:Need(E().Bytes.Number(i, 4), 1, now, "C3") end
		eq(e.nNeed, E().Exchange.NEEDS)
		for i = 1, 100 do e:Need(E().Bytes.Number(5000 + i, 4), 1, now, "C2") end
		local honest, n = 0, 0
		for _, need in pairs(e.need) do n = n + 1 if need.by == "C2" then honest = honest + 1 end end
		eq(honest, 100) eq(n, E().Exchange.NEEDS) eq(e.nNeed, n)
		e:Need("abcd", 1, now + 64 * 86400, "C2")
		isNil(e.need["abcd" .. string.char(1)], "a list of tomorrow")
	end)

	it("whispers what is for everybody: not heard", function()
		local net = guild(2, { officers = { 1 }, seed = 103 })
		login(net, 1, 2)
		net:advance(60)
		local node, heard = net.clients[1].node, 0
		for _, g in pairs(node.gossip) do g.OnBeacon = function() heard = heard + 1 end g.OnLines = g.OnBeacon end
		for _, e in pairs(node.exchanges) do e.OnWant = function() heard = heard + 1 end e.OnClaim = e.OnWant end
		for _, kind in ipairs({ "B", "L", "W", "C" }) do node:Got(kind, "x", "WHISPER", "C2") end
		eq(heard, 0)
	end)
end)

describe("the pieces", function()
	it("a question comes back as it was, and what is nothing takes no room", function()
		local X, list = E().Exchange, {}
		local want = {}
		for _, have in ipairs({ 0, 1, 2 ^ 39 + 5 }) do
			for _, key in ipairs({ true, false }) do
				for _, n in ipairs({ false, 1, 60, 255 }) do
					local names = {}
					for i = 1, n and n < 255 and n or 0 do names[i] = E().Bytes.ToText(E().Bytes.Number(i, 9)) end
					local raw = {}
					for i, name in ipairs(names) do raw[i] = E().Bytes.FromText(name) end
					list[#list + 1] = X.Item("abcd", #want % 3 + 1, have, key, n or nil, table.concat(raw))
					want[#want + 1] = { short = "abcd", shelf = #want % 3 + 1, hasKey = key, have = have, n = n or 0, names = n == 255 and "all" or n and names or nil }
				end
			end
		end
		local bytes, at = table.concat(list), 1
		for _, q in ipairs(want) do
			local got
			got, at = X.ReadItem(bytes, at)
			deepEq(got, q)
		end
		eq(at, #bytes + 1) eq(#X.Item("abcd", 1, 0, true), 5)
		isNil((X.ReadItem("abc", 1))) isNil((X.ReadItem(X.Item("abcd", 1, 77, true):sub(1, -2), 1))) isNil((X.ReadItem(list[#list - 1]:sub(1, -2), 1)))
	end)

	it("asked for again while the answer is still going out: what got lost goes again", function()
		local net = guild(3, { officers = { 1 }, seed = 111 })
		login(net, 1, 3)
		net:advance(60)
		many(net, 2, 3)
		settled(net, 900)
		local node, w = net.clients[1].node, net.clients[2].keys.writer
		local e, names = node.exchanges.GUILD, {}
		for leaf in pairs(node.ledger:Entries(w, 2)) do names[#names + 1] = E().Revision.Name(leaf) end
		e:Offer(w, 2, 2 ^ 39, "C3", names)
		local offer = e.offers[w .. string.char(2)]
		offer.served = { [names[1]] = net.t - E().Exchange.FLIGHT - 1 }
		local raw = {}
		for i, name in ipairs(names) do raw[i] = E().Bytes.FromText(name) end
		e:OnWant(E().Exchange.Item(E().Gossip.Short(w), 2, 2 ^ 39, true, #names, table.concat(raw)), "C3")
		truthy(offer.leaves[names[1]]) falsy(offer.served[names[1]])
	end)

	it("two who lack different lists of one writer are both served by one answer", function()
		local net = guild(2, { officers = { 1 }, seed = 112 })
		login(net, 1, 2)
		local e = net.clients[1].node.exchanges.GUILD
		local w = net.clients[1].keys.writer
		net:advance(30)
		net.clients[1].node:Write("recipecat", "1", { n = 1 })
		net:advance(30)
		e.offers = {}
		e:Offer(w, 2, 0) e:Offer(w, 2, 500)
		eq(e.offers[w .. string.char(2)].have, 0)
		e.offers = {}
		e:Offer(w, 2, 500) e:Offer(w, 2, 400)
		eq(e.offers[w .. string.char(2)].have, 400)
	end)

	it("contents whose bytes nearly all need an escape still fit in their message", function()
		local net = guild(3, { officers = { 1 }, seed = 113 })
		login(net, 1, 2)
		net:advance(60)
		for k = 1, 4 do
			local t = {}
			for i = 1, 1290 do t[i] = string.char(Net.pick(100) <= 12 and ({ 0, 1, 10, 13 })[Net.pick(4)] or Net.pick(256) - 1) end
			truthy(net.clients[2].node:Write("recipecat", tostring(k), { n = table.concat(t) }))
		end
		settled(net, 1800)
		net.clients[2]:Logout() net.clients[3]:Login()
		settled(net, 1800)
		eq(held(net.clients[3]), 4)
	end)

	it("with the jobs in slices, as in the game: everything arrives, and no long fingerprint is made in one piece (T33)", function()
		local net = guild(6, { officers = { 1, 2 }, seed = 114, loss = 0.05, slices = 12 })
		login(net, 1, 5)
		net:advance(60)
		for i = 2, 4 do for k = 1, 25 do truthy(net.clients[i].node:Write("recipecat", tostring(i * 100 + k), { n = k, text = ("y"):rep(700) .. k })) end end
		net.clients[2].node:Write("handbook", "P:1", { n = ("The raid begins at nine. "):rep(200) })
		local whole, SHA = 0, AzerothAccord.Hash.SHA256
		AzerothAccord.Hash.SHA256 = function(text, yield) if #text > 500 and not yield then whole = whole + 1 end return SHA(text, yield) end
		local took, who, why = net:settle(5400)
		net.clients[2]:Logout()
		net.clients[6]:Login()
		local late, who2, why2 = net:settle(5400)
		AzerothAccord.Hash.SHA256 = SHA
		truthy(took, tostring(who) .. " " .. tostring(why)) truthy(late, tostring(who2) .. " " .. tostring(why2))
		eq(held(net.clients[6]), 75) eq(whole, 0)
	end)
end)
