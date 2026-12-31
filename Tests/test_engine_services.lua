-- The officers' data, short-lived data and direct messages of the new sync engine (M29.4; SPEC-29 §6.1, §9.3).
local Net = include("engine_net.lua")

-- A message of the tests to one player: the addon itself posts only a member's list for the officers.
local function direct(services, kind, body, target, sure, done)
	return services:Post({ kind = kind, bytes = AzerothAccord.Engine.Revision.Canonical(body), target = target, lane = "control", sure = sure, done = done })
end
local function E() return AzerothAccord.Engine end

local function guild(opts)
	local net = Net.new(opts)
	for i = 1, opts.clients do net.clients[i].opened.all = true end
	return net
end
local function login(net, from, to) for i = from, to do net.clients[i]:Login() end end
local function declare(c, day) return c.node:Write("absence", c.guid .. ":self", { from = day, to = day + 7 }) end

describe("the officers' data", function()
	it("no byte of it is sent where a member hears it, and no member holds any, with one packet in ten lost", function()
		for seed = 1, 3 do
			local net = guild{ clients = 8, officers = { 1, 2, 3 }, seed = seed, loss = 0.1 }
			local onOfficer, wrong = 0, {}
			net.tap = function(from, _, text, dist, target)
				if dist == "OFFICER" then
					onOfficer = onOfficer + #text
					if not net.officers[from.index] then wrong[#wrong + 1] = from.name .. " spoke on OFFICER" end
				end
			end
			net.leak = function(why) wrong[#wrong + 1] = why end   -- every message of every client, read before it is packed (engine_net.lua)
			login(net, 1, 8)
			net:advance(60)
			local leaves = {}
			leaves[1] = net.clients[1].node:Write("onotes", "note:1", { text = "for the officers" })
			leaves[2] = net.clients[2].node:Write("ocfg", "c", { a = 1 })
			leaves[3] = declare(net.clients[6], 20700)
			leaves[4] = declare(net.clients[7], 20710)
			net:advance(1800)
			deepEq(wrong, {}, "seed " .. seed)
			truthy(onOfficer > 0)
			for i = 1, 8 do
				for k, leaf in ipairs(leaves) do
					local own = (i == 6 and k == 3) or (i == 7 and k == 4)
					eq(net.clients[i].node.ledger.revs[leaf] ~= nil, net.officers[i] ~= nil or own, ("seed %d, client %d, record %d"):format(seed, i, k))
				end
			end
		end
	end)

	it("a member's absence reaches all the officers, also when none was there; it is handed once", function()
		local net = guild{ clients = 5, officers = { 1, 2 }, seed = 8 }
		login(net, 3, 5)
		net:advance(60)
		local leaf = declare(net.clients[4], 20800)
		truthy(leaf)
		net:advance(1200)
		local hands = 0
		net.tap = function(_, _, _, dist, target) if dist == "WHISPER" and (target == "C1" or target == "C2") then hands = hands + 1 end end
		login(net, 1, 1)
		net:advance(3600, 1)
		truthy(net.clients[1].node.ledger.revs[leaf], "the officer has it")
		login(net, 2, 2)
		net.clients[4]:Logout()
		net:advance(600)
		truthy(net.clients[2].node.ledger.revs[leaf], "from the other officer")
		eq((net.clients[2]:Body("absence", net.clients[4].guid .. ":self") or {}).from, 20800)
		truthy(hands <= 4, hands .. " whispers")
		net.clients[4]:Login()
		local before = hands
		net:advance(3600, 1)
		eq(hands, before, "confirmed: never again, also after a reload")
	end)

	it("what a member has for the officers never goes to who is an officer no more, whatever the list of those who are here says (ENG-S6)", function()
		local net = guild{ clients = 4, officers = { 1 }, seed = 13 }
		net.stale = { [3] = true }
		login(net, 2, 4)
		net:advance(60)
		local hands = 0
		net.tap = function(_, _, _, dist, target) if dist == "WHISPER" and target == "C3" then hands = hands + 1 end end
		local leaf = declare(net.clients[4], 20800)
		net:advance(1800)
		eq(hands, 0)
		login(net, 1, 1)
		net:advance(1800)
		truthy(net.clients[1].node.ledger.revs[leaf], "the real one has it")
	end)

	it("a record that the officer cannot take now is handed again", function()
		local net = guild{ clients = 3, officers = { 1 }, seed = 16 }
		login(net, 1, 3)
		net:advance(60)
		local late, take = true, net.clients[1].node.gate.Revision
		net.clients[1].node.gate.Revision = function(gate, rev, ...) if late and rev.s == "absence" then return "wait", "rate" end return take(gate, rev, ...) end
		local leaf = declare(net.clients[3], 20800)
		net:advance(300)
		isNil(net.clients[1].node.ledger.revs[leaf]) isNil(net.clients[3].node.g.handed)
		late = false
		net:advance(1800)
		truthy(net.clients[1].node.ledger.revs[leaf]) truthy(net.clients[3].node.g.handed)
	end)

	it("a former officer hands over many notes that no other officer ever saw, in more than one message", function()
		local net = guild{ clients = 3, officers = { 1, 2 }, seed = 14, loss = 0.02 }
		login(net, 2, 2)
		net:advance(60)
		local leaves = {}
		for k = 1, 60 do
			local t = {}
			for i = 1, 120 do t[i] = string.char(64 + Net.pick(60)) end
			leaves[k] = net.clients[2].node:Write("onotes", "note:" .. k, { text = table.concat(t) })
			truthy(leaves[k])
		end
		net:advance(60)
		net.officers[2] = nil
		net.clients[2].node:RightsChanged()
		login(net, 1, 1)
		net:advance(3600, 1)
		local n = 0
		for _, leaf in ipairs(leaves) do if net.clients[1].node.ledger.revs[leaf] then n = n + 1 end end
		eq(n, 60)
		eq(net.clients[2].node.g.handed, net.clients[2].node.ledger:OpenSeals(net.clients[2].keys.writer, 3)[1].t, "confirmed")
	end)

	it("a list for the officers is taken only from the character itself or from an officer", function()
		local net = guild{ clients = 4, officers = { 1 }, seed = 12 }
		login(net, 1, 4)
		net:advance(60)
		net.clients[3].node.services.Hand = function() end
		local leaf = declare(net.clients[3], 20900)
		net:advance(20)
		local seal = net.clients[3].node.ledger:OpenSeals(net.clients[3].keys.writer, 3)[1]
		local bytes = net.clients[3].node.exchanges.OFFICER:PackList(seal)
		local officer = net.clients[1].node
		eq(officer.services:OnHand(bytes, net.clients[4].guid, "C4"), false)
		isNil(officer.ledger.revs[leaf])
		eq(net.clients[4].node.services:OnHand(bytes, net.clients[3].guid, "C3"), false, "a member's client takes none")
		eq(officer.services:OnHand(bytes, net.clients[3].guid, "C3"), true)
		truthy(officer.ledger.revs[leaf])
	end)
end)

describe("short-lived data", function()
	-- Every client keeps what it hears: { [set|id] = { author, body } }, as Net/Store.lua does with the rules of the modules.
	local function listening(opts)
		local net = guild(opts)
		for _, c in ipairs(net.clients) do
			c.held = {}
			c.short = function(set, id, body, author) c.held[set .. "|" .. id] = { author = author, body = body } end
		end
		return net
	end

	it("is heard by all, said to who asks for it, and never saved", function()
		local net = listening{ clients = 4, officers = { 1 }, seed = 5 }
		login(net, 1, 3)
		net:advance(30)
		eq(net.clients[2].node.services:Say("groups", "g1", { dungeon = "X", need = 2 }), true)
		net:advance(5)
		for _, i in ipairs({ 1, 3 }) do
			local got = net.clients[i].held["groups|g1"]
			eq(got.author, net.clients[2].guid) eq(got.body.need, 2)
		end
		net:reset()
		login(net, 4, 4)
		net:advance(120)
		isNil(net.clients[4].held["groups|g1"], "nobody says it again to who comes in: they ask, as today")
		isNil(net.byType.E)
		eq(net.clients[2].node.services:Say("groups", "g1", { dungeon = "X", need = 1 }, "C4"), true)   -- the answer (GASK)
		net:advance(5)
		eq(net.clients[4].held["groups|g1"].body.need, 1)
		eq(net.clients[3].held["groups|g1"].body.need, 2, "a whisper: the others do not hear it")
		for i = 1, 4 do for _, rev in pairs(net.clients[i].node.ledger.revs) do falsy(rev.s == "groups") end end
	end)

	it("is its sender's, whatever it says; too large or of another set it does not leave", function()
		local net = listening{ clients = 3, officers = { 1 }, seed = 6 }
		login(net, 1, 3)
		net:advance(30)
		local S = net.clients[3].node.services
		S:Say("rally", net.clients[2].guid .. ":1", { where = "Y", author = net.clients[2].guid })
		net:advance(5)
		eq(net.clients[1].held["rally|" .. net.clients[2].guid .. ":1"].author, net.clients[3].guid)
		for _, bad in ipairs({ { "accounts", "a", {} }, { "rally", "", {} }, { "rally", "a", { x = ("x"):rep(400) } } }) do isNil((S:Say(bad[1], bad[2], bad[3]))) end
	end)

	it("who floods is not listened to for the rest of the minute, and nobody else pays; nonsense is dropped", function()
		local net = listening{ clients = 3, officers = { 1 }, seed = 7 }
		login(net, 1, 3)
		net:advance(10)
		local c = net.clients[1]
		local S, code = c.node.services, string.char(E().Sets.Get("groups").code)
		local function body(x) return E().Revision.Canonical({ x = x }) end
		S.spent = {}
		for i = 1, 50 do S:OnShort(code .. "\2" .. ("%02d"):format(i) .. body(i), "C3") end
		S:OnShort(code .. "\1a" .. body(1), "C2")
		local mine, flood = 0, 0
		for _, m in pairs(c.held) do if m.author == net.clients[2].guid then mine = mine + 1 else flood = flood + 1 end end
		eq(mine, 1) eq(flood, E().Services.BUDGET)
		local n = S.stats.dropped
		for _, bytes in ipairs({ "", code, code .. "\0", code .. "\9ab", code .. "\1anonsense", string.char(E().Sets.Get("accounts").code) .. "\1a{}" }) do
			S:OnShort(bytes, "C2")
		end
		S:OnShort(code .. "\1b" .. E().Revision.Canonical({ x = ("x"):rep(400) }), "C2")
		eq(S.stats.dropped, n + 7)
	end)
end)

describe("direct messages", function()
	local function pair(loss, seed)
		local net = guild{ clients = 3, officers = { 1 }, seed = seed or 9, loss = loss }
		local got = {}
		net.clients[3].direct = { vote = { take = function(body, guid, sender) got[#got + 1] = { body.n, guid, sender } return body.n ~= 13 end } }
		login(net, 1, 3)
		net:advance(30)
		return net, got
	end

	it("with half of the packets lost a sure one arrives, counts once, and its end is told", function()
		local ended, arrived = 0, 0
		for seed = 1, 10 do
			local net, got = pair(0.5, seed)
			local how
			eq(direct(net.clients[2].node.services, "vote", { n = seed }, "C3", true, function(ok) how = ok end), true)
			net:advance(1500)
			truthy(how ~= nil, "it has an end") ended = ended + 1
			truthy(#got <= 1, "handled once")
			if #got == 1 then arrived = arrived + 1 eq(got[1][2], net.clients[2].guid) eq(got[1][3], "C2") end
			if how then eq(#got, 1) end
			eq(#net.clients[2].node.services.pending, 0)
		end
		truthy(arrived >= 8, arrived .. " of " .. ended)
	end)

	it("one that does not fit in a message goes in parts, and counts once; over the limit it is refused", function()
		local function noise(n) local t = {} for i = 1, n do t[i] = string.char(33 + Net.pick(90)) end return table.concat(t) end
		for seed = 1, 4 do
			local net, got = pair(0.05, 20 + seed)
			local text, how = noise(5000), nil
			net.clients[3].direct.vote.take = function(body) got[#got + 1] = body.n return true end
			eq(direct(net.clients[2].node.services, "vote", { n = text }, "C3", true, function(ok) how = ok end), true)
			net:advance(900)
			eq(how, true, "seed " .. seed) eq(#got, 1) eq(got[1], text)
			isNil(next(net.clients[3].node.services.open))
			local ok, why = direct(net.clients[2].node.services, "vote", { n = noise(20000) }, "C3", true)
			isNil(ok) eq(why, "long")
		end
	end)

	it("parts without an end, or that do not agree, fill only their sender's place (T24)", function()
		local net, got = pair(0)
		local S = net.clients[3].node.services
		local function part(id, i, total, sender) S:OnDirect("\4\0\0" .. string.char(id) .. "\4vote" .. string.char(i, total) .. "xxxx", sender) end
		for id = 1, 20 do part(id, 1, 5, "C1") end
		part(1, 1, 0, "C1") part(1, 3, 2, "C1") part(1, 2, 200, "C1")
		local n = 0
		for _ in pairs(S.open) do n = n + 1 end
		eq(n, 2)
		direct(net.clients[2].node.services, "vote", { n = ("abc"):rep(10) }, "C3", true)
		net:advance(10)
		eq(#got, 1)
	end)

	it("the receipt of \"C3-Realm\" is the one of \"C3\"", function()
		local net = guild{ clients = 3, officers = { 1 }, seed = 31, realm = true }
		local n, how = 0, nil
		net.clients[3].direct = { vote = { take = function() n = n + 1 return true end } }
		login(net, 1, 3)
		net:advance(30)
		direct(net.clients[2].node.services, "vote", { n = 1 }, "C3", true, function(ok) how = ok end)
		net:advance(60)
		eq(n, 1) eq(how, true) eq(#net.clients[2].node.services.pending, 0)
		local leaf = declare(net.clients[2], 20800)
		net:advance(900)
		truthy(net.clients[1].node.ledger.revs[leaf])
		truthy(net.clients[2].node.g.handed)
	end)

	it("one that is not taken has no receipt; who floods is not heard for the rest of the minute", function()
		local net, got = pair(0)
		local how
		direct(net.clients[2].node.services, "vote", { n = 13 }, "C3", true, function(ok) how = ok end)
		net:advance(1500)
		eq(how, false)
		net:advance(60)
		local n = #got
		for i = 1, 100 do
			net.clients[3].node.services:OnDirect("\0" .. "\0\0" .. string.char(i) .. "\4vote" .. E().Revision.Canonical({ n = i }), "C2")
		end
		eq(#got - n, E().Services.BUDGET)
	end)
end)
