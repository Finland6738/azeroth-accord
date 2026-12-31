-- Floods, lies and large guilds on the new sync engine (M29.5; SPEC-29 §6.4, §9.6): T16, T17, T21, T35. The limits of the gate and
-- of the wire have their tests in test_engine_gate.lua and test_engine_wire.lua.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

local function guild(n, seed, opts)
	opts = opts or {}
	opts.clients, opts.officers, opts.seed = n, opts.officers or { 1 }, seed
	local net = Net.new(opts)
	for i = 1, n do net.clients[i]:Login() end
	net:advance(60)
	for i = 1, n do net.clients[i].node:Write("accounts", net.clients[i].guid, { n = 1 }) end
	truthy(net:settle(3600))
	return net
end
local function num(n, size) return E().Bytes.Number(n, size) end

-- A modified addon: client 2 sends what it likes. `what(k)` gives kind and bytes.
local function attack(net, seconds, every, what)
	local n = 0
	for _ = 1, seconds / every do
		n = n + 1
		local kind, bytes, dist, target = what(n)
		for _, c in ipairs(net.clients) do
			if c.online and c.index ~= 2 and (not target or c.name == target) then c.node:Got(kind, bytes, dist or "GUILD", "C2") end
		end
		net:advance(every)
	end
end

-- Bytes a minute of those who are not the attacker.
local function honest(net)
	local sum, n = 0, 0
	for i in ipairs(net.clients) do if i ~= 2 then sum, n = sum + (net.perClient[i] or 0), n + 1 end end
	return sum / n / ((net.t - net.from) / 60)
end
local function fresh(net) net:reset() net.from = net.t end
local function works(net)
	net.clients[3].node:Write("accounts", net.clients[3].guid, { n = 99 })
	net:advance(90)
	eq((net.clients[4]:Body("accounts", net.clients[3].guid) or {}).n, 99, "the others go on")
end

describe("a member with a modified addon", function()
	it("false beacons, different each time: the guild talks little, and stays in step", function()
		local net = guild(10, 3)
		net:advance(600) fresh(net)
		attack(net, 3600, 5, function()
			local out = { "\1" }
			for i = 1, E().Gossip.SUMS do out[i + 1] = num(math.floor(Net.random() * 16777215), 3) end
			return "B", table.concat(out)
		end)
		local b = honest(net)
		log(("false beacons: %.0f B/min for each of the others"):format(b))
		truthy(b < 500, b)
		works(net)
	end)

	it("beacons equal to the others' do not keep anybody silent", function()
		local net = guild(6, 4)
		fresh(net)
		local said = 0
		net.tap = function(from) if from.index ~= 2 then said = said + 1 end end
		attack(net, 7200, 30, function()
			local out = { "\0" }
			for i, s in ipairs(net.clients[1].node.gossip.GUILD:Sums()) do out[i + 1] = num(s, 3) end
			return "B", table.concat(out)
		end)
		truthy(said >= 2, "packets of the others in two hours: " .. said)
	end)

	it("lines with invented times: asked for a few times, then not believed", function()
		local net = guild(10, 5)
		net:advance(600) fresh(net)
		local writers = {}
		for i = 3, 10 do writers[i] = E().Gossip.Short(net.clients[i].keys.writer) end
		attack(net, 7200, 10, function(k)
			local all, body = {}, {}
			for b = 1, E().Gossip.SUMS do all[b] = string.char(b) end
			for i = 3, 10 do body[#body + 1] = writers[i] .. "\1" .. num(4200000000 + k, 5) .. "\1\2\3" end
			for j = 1, 40 do body[#body + 1] = num(j * 7919 + k, 4) .. "\1" .. num(5000, 5) .. "\1\2\3" end
			return "L", string.char(#all) .. table.concat(all) .. table.concat(body)
		end)
		local b = honest(net)
		log(("invented lines: %.0f B/min for each of the others"):format(b))
		truthy(b < 500, b)
		for i = 3, 10 do truthy(net.clients[i].node.exchanges.GUILD.nNeed <= E().Exchange.NEEDS) end
		works(net)
	end)

	it("a flood of questions is answered a few times a minute", function()
		local net = guild(10, 6)
		net:advance(600) fresh(net)
		attack(net, 1800, 1, function(k)
			local i = k % 10 + 1
			return "W", E().Exchange.Item(E().Gossip.Short(net.clients[i].keys.writer), 1, 0, true, 255, "")
		end)
		local b = honest(net)
		log(("flood of questions: %.0f B/min for each of the others"):format(b))
		truthy(b < 1000, b)
		works(net)
	end)

	it("thousands of lists of invented writers: at most 100 an hour enter, and no memory grows without end", function()
		local net = guild(5, 7)
		local node = net.clients[3].node
		local e = node.exchanges.GUILD
		for k = 1, 3000 do
			local bytes = string.char(1) .. "\0" .. "\1" .. num(k, 9) .. num(1000, 5) .. num(5, 3) .. num(0, 2) .. ("g"):rep(64) .. "\0\0\0"
			node:Got("U", bytes, "GUILD", "C2")
		end
		truthy(e.nTold <= E().Exchange.TOLDS, e.nTold)
		local n = 0
		for _ in pairs(e.told) do n = n + 1 end
		eq(n, e.nTold)
		works(net)
	end)
end)

describe("what is kept in memory", function()
	it("lists and contents that come half: so many of everybody and of one sender, the others go on, and they are forgotten (T24)", function()
		local net = guild(4, 8)
		local node = net.clients[3].node
		local e, X = node.exchanges.GUILD, E().Exchange
		local function half(i, by) e:OnUnit("\2" .. num(i, 9) .. "\1" .. num(1000, 5) .. num(5, 3) .. "\1" .. ("x"):rep(31), by, nil) end
		for i = 1, 20 do half(i, "C2") end
		eq(e.nHalf, X.HALF_SENDER, "of one")
		for by = 1, 20 do for i = 1, 5 do half(100 * by + i, "C" .. (100 + by)) end end
		eq(e.nHalf, X.HALF, "of all")
		-- a large one of somebody else fills the bytes
		for _, h in pairs(e.half) do h.size = X.HALF_BYTES end
		half(9999, "C4") eq(e.nHalf, X.HALF)
		-- contents: 30 that are missing, one slice of each from many
		net.clients[2].node.writer.saved.shelves[1].full = {}
		for k = 1, 30 do net.clients[2].node:Write("board", "B:" .. k, { n = k }) end
		net:advance(60)
		local gone, w = {}, net.clients[2].keys.writer
		for leaf in pairs(node.ledger:Entries(w, 1)) do if node.ledger.revs[leaf] and node.ledger.revs[leaf].s == "board" then gone[#gone + 1] = leaf end end
		eq(#gone, 30)
		for _, leaf in ipairs(gone) do node.ledger:DropRevision(leaf) end
		local function cut(i, by) e:OnUnit("\4" .. E().Gossip.Short(w) .. "\1" .. E().Bytes.FromText(E().Revision.Name(gone[i])) .. "\5\1" .. ("x"):rep(50), by, nil) end
		local function count() local n = 0 for _ in pairs(e.cuts) do n = n + 1 end return n end
		for i = 1, 30 do cut(i, "C2") end
		eq(count(), 2, "of one")
		for i = 1, 30 do cut(i, "C" .. (200 + i)) end
		eq(count(), X.CUTS, "of all")
		e:LookAgain()                       -- as at a login: contents do not vanish by themselves
		net:advance(1300, 1)
		eq(count(), 0) eq(e.nHalf, 0) isNil(next(e.half))
		for _, leaf in ipairs(gone) do truthy(node.ledger.revs[leaf], "and what was missing is here again") end
		for i = 1, 300 do e:OnWant(X.Item(E().Gossip.Short(w), 1, 0, true), "D" .. i) node.gossip.GUILD:OnBeacon(("x"):rep(121), "D" .. i) end
		net:advance(4500, 5)
		local function names(t) local n = 0 for k in pairs(t) do if k:find("^D") then n = n + 1 end end return n end
		eq(names(e.senders), 0, "who is silent for an hour is forgotten") eq(names(node.gossip.GUILD.last), 0)
		works(net)
	end)

	it("a beacon of a guild with 2,000 lines works out no line again (ENG-N1)", function()
		local net = guild(2, 10)
		local node = net.clients[1].node
		for i = 1, 1000 do
			local w = E().Bytes.ToText(num(i, 9))
			node.ledger.seals[w] = { { { t = i, g = "g" .. i } }, { { t = i, g = "h" .. i } } }
		end
		local gossip, n, Fast = node.gossip.GUILD, 0, AzerothAccord.Hash.Fast
		gossip:Sums()
		AzerothAccord.Hash.Fast = function(s) n = n + 1 return Fast(s) end
		local sums = gossip:Sums()
		AzerothAccord.Hash.Fast = Fast
		eq(n, 0) eq(#sums, E().Gossip.SUMS)
	end)
end)

describe("one who can never accept one writer (T21)", function()
	it("leaves the guild silent", function()
		local net = guild(20, 9)
		-- client 5 holds a later revocation of client 7's key, which the others do not know
		local w = net.clients[7].keys.writer
		net.clients[5].node.authority:HeardRevocation(w, net.clients[7].guid, 1)
		net.clients[5].node.ledger:Revoke(w)
		net:advance(3600, 1)
		net:reset()
		net:advance(7200, 1)
		local avg, most = net:rates()
		log(("an unsolvable difference: %.0f B/min on average, %.0f the most"):format(avg, most))
		truthy(avg < 30, avg)
	end)
end)

-- What kept 1,000 newcomers from getting in step (found on 2026-12-30), each cause in small.
describe("long lists that many need (T35)", function()
	-- `n` clients in step on the `size` records of client 1; then `lose(i, k)` says whether client i loses the record k, the oldest first.
	local function half(n, size, seed, lose)
		local net = Net.new{ clients = n, officers = { 1 }, seed = seed, loss = 0.01 }
		for i = 1, n do net.clients[i]:Login() end
		net:advance(60)
		for k = 1, size do net.clients[1].node:Write("board", "B:" .. k, { n = k }) if k % 40 == 0 then net:advance(20) end end
		truthy(net:settle(3600))
		local w, leaves = net.clients[1].keys.writer, {}
		for leaf, rev in pairs(net.clients[1].node.ledger.revs) do if rev.s == "board" then leaves[tonumber(rev.i:sub(3))] = leaf end end
		for i = 2, n do for k = 1, size do if lose(i, k) then net.clients[i].node.ledger:DropRevision(leaves[k]) end end end
		return net, w
	end
	local function lacks(net, i, w) return #net.clients[i].node.ledger:Missing(w, 1) end

	it("everybody has the same part, only the author has the rest: it is not silenced by who has nothing new to give", function()
		local net, w = half(12, 160, 13, function(_, k) return k <= 80 end)
		local author = net.clients[1].node
		author.random = function() return 0.98 end   -- the last one to speak: of 1,000 clients somebody is always quicker than the author
		for i = 2, 12 do net.clients[i].node.exchanges.GUILD:LookAgain() end
		net:reset()
		net:advance(600)
		log(("80 of 160 missing: %d messages of contents"):format(net.byType.U3.n))
		for i = 2, 12 do eq(lacks(net, i, w), 0, "client " .. i) end
	end)

	it("the author is away and nobody has everything: asked for by name after two questions in vain", function()
		local net, w = half(4, 200, 14, function(i, k) return k % 3 ~= i - 2 end)   -- a third each, so more than half is missing
		net.clients[1]:Logout()
		for i = 2, 4 do net.clients[i].node.exchanges.GUILD:LookAgain() end
		net:reset()
		local t = 0
		while t < 1500 and lacks(net, 2, w) + lacks(net, 3, w) + lacks(net, 4, w) > 0 do net:advance(10) t = t + 10 end
		log(("a third of 200 each, the author away: everything after %d s, %d messages of contents"):format(t, net.byType.U3 and net.byType.U3.n or 0))
		for i = 2, 4 do eq(lacks(net, i, w), 0, "client " .. i) end
	end)

	it("who heard the others ask, and lost a part of the answer, asks again within five minutes", function()
		local net, w = half(3, 4, 16, function(i) return i == 3 end)
		local e, short = net.clients[3].node.exchanges.GUILD, E().Gossip.Short(net.clients[1].keys.writer)
		e:Gap(w, 1)
		local gap = e.gaps[w .. "\1"]
		for _ = 1, 6 do gap.at = 0 e:AskedByOther(short, 1, 0, "all") end
		e.wantAt = gap.at
		truthy(gap.at - net.t > 600, "it asked nothing, and waits " .. gap.at - net.t)
		for _, rev in pairs(net.clients[1].node.ledger.revs) do
			if rev.i == "B:1" then net.clients[1].node.exchanges.GUILD:SendContents({ { rev = rev } }, "GUILD") end
		end
		net:advance(5)
		eq(lacks(net, 3, w), 3)
		truthy(gap.at - net.t <= 300, "it still waits " .. gap.at - net.t)
		net:advance(400)
		eq(lacks(net, 3, w), 0)
	end)

	it("who is some lists behind gets those lists, one after the other, not the whole of the last one", function()
		local net, w = half(4, 200, 17, function() return false end)
		local late = net.clients[4]
		late:Logout()
		for turn = 1, 3 do
			for k = 1, 30 do net.clients[1].node:Write("board", "N:" .. turn .. ":" .. k, { n = k }) end
			net:advance(60)
		end
		truthy(net:settle(600))
		net:reset()
		late:Login()
		truthy(net:settle(900))
		eq(lacks(net, 4, w), 0)
		isNil(net.byType.U2, "no whole list")
		log(("three lists of 30 behind: %d messages, %.1f KB"):format(net.byType.U1.n, net.byType.U1.bytes / 1024))
	end)

	it("who lacks 100 of 300 contents asks for these, not for all", function()
		local net, w = half(4, 300, 18, function(i, k) return i == 4 and k <= 100 end)
		net:reset()
		local before = 0
		for i = 1, 4 do before = before + net.clients[i].node.exchanges.GUILD.stats.contents end
		net.clients[4].node.exchanges.GUILD:LookAgain()
		net:advance(400)
		eq(lacks(net, 4, w), 0)
		for i = 1, 4 do before = before - net.clients[i].node.exchanges.GUILD.stats.contents end
		truthy(-before <= 130, -before .. " contents sent")
	end)

	it("an officer with 200 keys to confirm: so many at a time that each list goes in one message, the longest waiting first", function()
		local net = guild(6, 15)
		local node, t = net.clients[1].node, net.t
		for i = 1, 200 do
			local w = E().Bytes.ToText(num(i, 9))
			node.authority:Know(w, num(i, 32)).chars[Net.guidOf(1000 + i)] = E().Revision.Day(net.epoch + t)
			node.confirmAt[w .. Net.guidOf(1000 + i)] = t - i
		end
		net:reset()
		local function confirmed(c) local out, n = {}, 0 for _, rev in pairs(c.node.ledger.revs) do local i = rev.s == "_bind" and tonumber(rev.i:match("Player%-1%-(%x+)"), 16) - 0xA000 - 1000 if i and i > 0 then out[i], n = true, n + 1 end end return out, n end
		node:Care()
		local first, n = confirmed(net.clients[1])
		truthy(n >= 20 and n <= 43, n)   -- 43 entries fill a message
		for i = 201 - n, 200 do truthy(first[i], "key " .. i) end
		net:advance(600)
		isNil(net.byType.U2, "no list had to go whole")
		for i = 1, 6 do eq(select(2, confirmed(net.clients[i])), 200, "client " .. i) end
	end)
end)

describe("many who log in together (T35)", function()
	local function together(n, known)
		local net = Net.new{ clients = n, officers = { 1, 2, 3 }, seed = 13, loss = 0.01 }
		for i = 1, known do net.clients[i]:Login() end
		net:advance(60)
		for i = 1, known do net.clients[i].node:Write("accounts", net.clients[i].guid, { n = i }) end
		truthy(net:settle(3600))
		net:reset()
		for i = known + 1, n do net.clients[i]:Login() net:advance(0.5) end
		local took, who, why = net:settle(3600)
		truthy(took, tostring(who) .. " " .. tostring(why))
		local sum = 0
		for _, v in pairs(net.perClient) do sum = sum + v end
		local each = sum / (n - known) / 1024
		log(("%d log in together with %d who know: in step after %.0f s, %.1f KB for each login"):format(n - known, known, took, each))
		return each, took
	end
	it("80 newcomers: under 10 KB each, in step within 25 minutes", function()
		local each, took = together(100, 20)
		truthy(each < 10, each) truthy(took < 1500, took)
	end)
	if T.long then it("1,000 newcomers", function() local each = together(1020, 20) truthy(each < 10, each) end) end
end)
