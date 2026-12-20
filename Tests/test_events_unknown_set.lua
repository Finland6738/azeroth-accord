-- A set that an older version of Accord does not know (M32.1; SPEC-30 §6.5, EVT-43; SPEC-29 §9.3): clients of two versions in one guild, on the
-- whole engine. The newer ones have two sets more: `later` (the members', as the events will be) and `lnotes` (the officers'). The numbers
-- 250 and 251 belong to no real set. A client of the older version is one for which these two lines are not in Engine/Sets.lua while it works.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end
local NOW, OFFICER = 1, 3

local LATER, knows, rule
local function version(newer)
	knows = newer == true
	for name, row in pairs(LATER) do E().Sets.LIST[name] = knows and row or nil end
end
local function teach()
	LATER = { later = { code = 250, max = 1024, shelf = "now", policy = "own", who = "member", name = "later", raid = true },
		lnotes = { code = 251, max = 1024, shelf = "officer", policy = "own", who = "account", name = "lnotes" } }
	local Sets = E().Sets
	for _, fn in ipairs({ "Name", "ByCode" }) do
		local real = Sets[fn]
		Sets[fn] = function(code)
			for name, row in pairs(LATER) do if knows and row.code == code then return fn == "Name" and name or row end end
			return real(code)
		end
	end
end
-- Runs fn with what the client `c` knows.
local function as(c, fn, ...)
	local before = knows
	version(c.newer)
	local out = { fn(...) }
	version(before)
	return unpack(out, 1, 4)
end

local function deep(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = deep(v) end
	return out
end

-- `newer`: the indexes of the clients of the newer version.
local function guild(n, newer, opts)
	opts = opts or {}
	local net = Net.new{ clients = n, officers = opts.officers or { 1 }, seed = opts.seed or 11, loss = opts.loss, latency = opts.latency }
	teach()
	for _, i in ipairs(newer) do net.clients[i].newer = true end
	for _, c in ipairs(net.clients) do
		c.said = {}   -- what it sent, by type
		local login, logout, body = c.Login, c.Logout, c.Body
		c.rule = rule
		c.ready = function(node)
			local receive, tick, send = node.Receive, node.Tick, node.wire.Send
			node.Receive = function(...) return as(c, receive, ...) end
			node.Tick = function(...) return as(c, tick, ...) end
			node.wire.Send = function(w, kind, bytes, ...)
				c.said[kind] = (c.said[kind] or 0) + 1
				return send(w, kind, bytes, ...)
			end
		end
		c.Login = function(self, g)   -- the file is looked at first, as Engine/Live.lua does
			self.g = g or self.g
			for _, part in ipairs({ "seals", "revs" }) do self.g[part] = self.g[part] or {} end
			return as(c, function() self.looked = E().Vault.Check(self.g, function() end, self.keys and self.keys.writer or "") return login(self) end)
		end
		c.Logout = function(...) return as(c, logout, ...) end
		c.Body = function(...) return as(c, body, ...) end
		c.Write = function(self, ...) local leaf, why = as(c, self.node.Write, self.node, ...) truthy(leaf, why) return leaf end
		c.Missing = function(self, writer, shelf)
			return as(c, function() return #self.node.ledger:Missing(writer, shelf, nil, function(leaf) return self.node.gate:IsRefused(leaf) end) end)
		end
	end
	-- in step: everybody signed, has the same lines, and lacks nothing of what it knows
	net.inStep = function(self)
		local one
		for _, c in ipairs(self.clients) do
			if c.online then
				for shelf = 1, 3 do if c.node.writer:Pending(shelf) then return false, c.index, "not signed" end end
				local sums = table.concat(c.node.gossip.GUILD:Sums(), ",")
				if one and sums ~= one then return false, c.index, "lines" end
				one = sums
				for writer in pairs(c.node.ledger.seals) do if c:Missing(writer, NOW) > 0 then return false, c.index, "lacks something" end end
			end
		end
		return true
	end
	return net
end
local function settled(net, most, note)
	local took, who, why = net:settle(most or 1800)
	truthy(took, ("%s: client %s, %s"):format(note or "not in step", tostring(who), tostring(why)))
	return took
end
local function reload(c, net, newer)   -- a logout, the file as the game writes it, and a login, perhaps with another version
	c:Logout()
	net:advance(2)
	c.newer = newer
	c:Login(deep(c.g))
end
local function entries(c, writer, shelf)   -- how many of its list, and how many of these are of a set it does not know
	local n, unknown = 0, 0
	for _, e in pairs(c.node.ledger:Entries(writer, shelf or NOW)) do n = n + 1 if type(e.s) == "number" then unknown = unknown + 1 end end
	return n, unknown
end
local function revisions(c, set)   -- the contents that are here and that a list of their writer names
	return as(c, function()
		local n = 0
		for leaf, rev in pairs(c.node.ledger.revs) do if rev.s == set and c.node.ledger:Entry(leaf, rev) then n = n + 1 end end
		return n
	end)
end
local function nothingIgnored(c)
	deepEq(c.node.exchanges.GUILD.stats.ignored, {}, "client " .. c.index)
	deepEq(c.node.gate.stats.refused, {}, "client " .. c.index)
end
local function start(net, ...)
	for _, i in ipairs({ ... }) do net.clients[i]:Login() end
	net:advance(60)
end

describe("a list with a set that an older client does not know", function()
	it("is kept as signed, everything else in it is taken, and the sums of the beacon are the same everywhere", function()
		for seed = 1, 3 do
			local net = guild(6, { 1, 2, 3 }, { seed = seed, loss = seed == 3 and 0.02 or 0 })
			start(net, 1, 2, 3, 4, 5)
			local author = net.clients[2]
			author:Write("accounts", author.guid, { n = 0 })
			for k = 1, 8 do author:Write("later", "S:" .. k, { n = k }) end
			settled(net)
			for k = 1, 6 do   -- one change at a time, told from the list before: its content goes along
				author:Write("later", "S:" .. k, { n = 10 + k })
				author:Write(k % 2 == 0 and "orders" or "accounts", k % 2 == 0 and "o" .. k or author.guid, { n = k })
				net:advance(20)
			end
			net.clients[6]:Login()                                   -- and an older newcomer
			settled(net)
			net:advance(300)                                         -- the newcomer learns whose key that is
			local w = author.keys.writer
			for i = 1, 6 do
				local c = net.clients[i]
				eq(c:Body("accounts", author.guid).n, 5, "client " .. i)
				for k = 2, 6, 2 do eq(c:Body("orders", "o" .. k).n, k) end
				eq(entries(c, w), 12, "client " .. i)
				eq(select(2, entries(c, w)), c.newer and 0 or 8, "client " .. i)
				eq(c.node.ledger:OpenSeals(w, NOW)[1].g, author.node.ledger:OpenSeals(w, NOW)[1].g, "the same signature")
				eq(revisions(c, "later"), c.newer and 8 or 0)
				if c.newer then eq(c:Body("later", "S:3").n, 13) end
				if seed < 3 then nothingIgnored(c) end
			end
			-- nobody asks again and again
			for _, c in ipairs(net.clients) do c.said = {} end
			net:advance(3600, 1)
			for i, c in ipairs(net.clients) do isNil(c.said.W, "client " .. i .. " asks at rest") isNil(c.said.L, "client " .. i .. " sees a difference at rest") end
		end
	end)

	it("a list in pieces, and contents of both kinds in one message", function()
		local net = guild(4, { 1, 2 })
		start(net, 1, 2)
		local author = net.clients[2]
		for k = 1, 150 do author:Write("later", "S:" .. k, { n = k }) author:Write("orders", "o" .. k, { n = k }) end
		settled(net)
		net.clients[1]:Logout()
		net.clients[3]:Login()
		settled(net)
		local c = net.clients[3]
		eq(revisions(c, "orders"), 150)
		eq(select(2, entries(c, author.keys.writer)), 150)
		truthy((net.byType.U2 or { n = 0 }).n > 0, "in pieces")
		-- one message: of the unknown set first, in the middle and last
		local fresh = net.clients[4]
		fresh:Login()
		for _, shelves in pairs({ c.node.ledger.seals[author.keys.writer] }) do
			eq((as(fresh, fresh.node.gate.List, fresh.node.gate, deep(shelves[NOW][1]), author.keys.pk, "C3")), "taken")
		end
		local bytes = as(author, function()
			local out = { string.char(3) .. E().Bytes.FromText(author.keys.writer) }
			for _, at in ipairs({ { "later", "S:1" }, { "orders", "o1" }, { "later", "S:2" }, { "later", "S:3" }, { "orders", "o2" }, { "later", "S:4" } }) do
				out[#out + 1] = E().Wire.PackRevision(author.node:View(at[1], at[2]).rev, author.keys.writer)
			end
			return table.concat(out)
		end)
		as(fresh, fresh.node.exchanges.GUILD.OnUnit, fresh.node.exchanges.GUILD, bytes, "C2", function() end, false)
		eq(revisions(fresh, "orders"), 2, "those after an unknown one are read too") eq(revisions(fresh, "later"), 0)
	end)
end)

describe("a client that is updated later", function()
	it("asks for what it skipped, without a word of the author, also after a /reload with the older version", function()
		local net = guild(4, { 1, 2 })
		start(net, 1, 2, 3)
		local author, c = net.clients[2], net.clients[3]
		for k = 1, 5 do author:Write("later", "S:" .. k, { n = k }) end
		author:Write("accounts", author.guid, { n = 1 })
		settled(net)
		author:Logout()
		reload(c, net, false)
		eq(c.looked.lists, 0, "its file has no damaged list")
		eq(select(2, entries(c, author.keys.writer)), 5, "kept in the file")
		net:advance(300)
		reload(c, net, true)
		eq(c.looked.lists, 0)
		eq(c:Missing(author.keys.writer, NOW), 5, "now they have a name")
		settled(net)
		for k = 1, 5 do eq(c:Body("later", "S:" .. k).n, k) end
		-- alone at the update: it waits, and asks less and less, until somebody comes who has them
		local d = net.clients[4]
		d:Login()
		settled(net)
		net.clients[1]:Logout()
		c:Logout()
		reload(d, net, true)
		d.said = {}
		net:advance(7200, 1)
		truthy((d.said.W or 0) >= 2 and d.said.W <= 12, "questions in two hours alone: " .. tostring(d.said.W))
		eq(d:Missing(author.keys.writer, NOW), 5)
		net.clients[1]:Login()
		settled(net)
		for k = 1, 5 do eq(d:Body("later", "S:" .. k).n, k) end
	end)

	it("and one that goes back to the older version loses nothing of its own list, and opens its file", function()
		local net = guild(3, { 1, 2 })
		start(net, 1, 2)
		local c = net.clients[2]
		for k = 1, 4 do c:Write("later", "S:" .. k, { n = k }) end
		c:Write("accounts", c.guid, { n = 1 })
		settled(net)
		c:Logout()
		local leaf, rev = next(c.g.revs)
		while rev.s ~= "later" do leaf, rev = next(c.g.revs, leaf) end
		c.g.waiting = { [leaf] = { deep(rev), 20000 } }                 -- one waited for its list when it logged out
		net:advance(2)
		c.newer = false
		c:Login(deep(c.g))
		isNil(next(c.g.waiting))
		c:Write("accounts", c.guid, { n = 2 })
		settled(net)
		for i = 1, 2 do eq(entries(net.clients[i], c.keys.writer), 5, "client " .. i) end
		eq(net.clients[1]:Body("later", "S:4").n, 4)
		reload(c, net, true)
		settled(net)
		for k = 1, 4 do eq(c:Body("later", "S:" .. k).n, k, "from who has it") end
	end)
end)

describe("a content that an older client does not have", function()
	-- an older client has the list and the contents of the other sets: it must not silence who has the rest
	for _, size in ipairs({ 5, 130 }) do
		it("comes from who has it, with an older one beside: " .. size .. " of them", function()
			for seed = 1, 3 do
				local net = guild(5, { 1, 2, 5 }, { seed = seed })
				start(net, 1, 2, 3, 4)
				local author = net.clients[2]
				for k = 1, size do author:Write("later", "S:" .. k, { n = k }) author:Write("orders", "o" .. k, { n = k }) end
				settled(net, 3600)
				author:Logout()
				for _, c in ipairs(net.clients) do c.said = {} end
				net:reset()
				net.clients[5]:Login()
				local took = settled(net, 1200, "seed " .. seed)
				eq(revisions(net.clients[5], "later"), size) eq(revisions(net.clients[5], "orders"), size)
				log(("%d + %d contents, seed %d: all in %.0f s, %d question(s); bytes of the newer holder %d, of the older ones %d and %d"):format(size, size, seed, took,
					net.clients[5].said.W or 0, net.perClient[1] or 0, net.perClient[3] or 0, net.perClient[4] or 0))
				truthy((net.clients[5].said.W or 0) <= 8)
			end
		end)
	end

	it("asked of older ones only: the list comes from them, they claim nothing they do not have, and the questions grow rare", function()
		local net = guild(5, { 1, 2, 5 })
		start(net, 1, 2, 3, 4)
		local author, late = net.clients[2], net.clients[5]
		for k = 1, 90 do author:Write("later", "S:" .. k, { n = k }) end
		author:Write("accounts", author.guid, { n = 7 })
		settled(net)
		author:Logout() net.clients[1]:Logout()
		late:Login()
		net:advance(600)
		eq(entries(late, author.keys.writer), 91, "the list, from an older one")
		eq(revisions(late, "accounts"), 1)
		eq(late:Missing(author.keys.writer, NOW), 90)
		for _, c in ipairs(net.clients) do c.said = {} end
		net:advance(7200, 1)
		truthy(late.said.W <= 12, "questions in two hours: " .. late.said.W)
		for i = 3, 4 do isNil(net.clients[i].said.C, "a claim of " .. i) isNil(net.clients[i].said.U, "an answer of " .. i) end
		net.clients[1]:Login()
		settled(net, 1800)
		eq(revisions(late, "later"), 90)
	end)

	it("more than one question can name: who answers them sixty at a time is not taken for one whose claims come to nothing", function()
		local net = guild(3, { 1, 2, 3 })
		start(net, 1, 2)
		local x, who = net.clients[1].node.exchanges.GUILD, net.clients[2].keys.writer .. "\1"
		for _, case in ipairs({ { 60, 0.25 }, { 255, 0.5 }, { 12, 1.5 } }) do
			x.claimed[who] = { by = "C2", want = { C3 = { 0, case[1] } } }
			x:Judge(who, "C3", 0, case[1])
			eq(x.senders.C2.empty[who], case[2], case[1] .. " asked, and as many again")
		end
	end)

	it("a member's, for the officers: an officer of the older version does not say that it was taken", function()
		local net = guild(3, { 2, 3 }, { officers = { 1, 3 } })
		start(net, 1, 2)
		local member = net.clients[2]
		member:Write("absence", member.guid .. ":self", { n = 1 })
		member:Write("lnotes", member.guid .. ":x", { n = 2 })
		net:advance(900)
		eq((member.g.handed or 0), 0, "not all of it was taken")
		eq(net.clients[1]:Body("absence", member.guid .. ":self").n, 1, "what it knows it took")
		net.clients[3]:Login()
		net:advance(4000, 1)
		truthy((member.g.handed or 0) > 0, "the newer officer took it")
		eq(net.clients[3]:Body("lnotes", member.guid .. ":x").n, 2)
		eq(net.clients[3]:Body("absence", member.guid .. ":self").n, 1)
	end)

	it("inside an instance: heard first hand from its writer, and left alone by an older client", function()
		local net = guild(4, { 1, 2 })
		start(net, 1, 2, 3)
		settled(net)
		for i = 1, 3 do net.clients[i].inside = true end
		net:advance(5)
		net.clients[2]:Write("later", "S:1", { n = 1 })
		net:advance(30)
		eq(net.clients[1]:Body("later", "S:1").n, 1)
		eq(revisions(net.clients[3], "later"), 0)
		for i = 1, 3 do net.clients[i].inside = nil end
		settled(net)
		eq(select(2, entries(net.clients[3], net.clients[2].keys.writer)), 1)
	end)
end)

describe("a list with unknown entries does not stay broken, nor grow for ever", function()
	it("changes, deletions and ends: the entries go when their writer takes them out", function()
		local net = guild(3, { 1, 2 })
		start(net, 1, 2, 3)
		local author, c = net.clients[2], net.clients[3]
		local w = author.keys.writer
		for round = 1, 15 do
			for k = 1, 4 do author:Write("later", "S:" .. k, { n = round }) end
			net:advance(20)
		end
		settled(net)
		eq(entries(c, w), 4, "the versions before are gone")
		for k = 1, 3 do author:Write("later", "S:" .. k, nil, true) end
		settled(net)
		eq(entries(c, w), entries(author, w))
		truthy(entries(c, w) <= 4, "at most the marks, while they are needed")
		-- an end: the content is valid until a day, and goes with the next list of its writer
		LATER.later.days = 3
		for k = 11, 16 do author:Write("later", "S:" .. k, { n = k }) end
		settled(net)
		local before = entries(c, w)
		net.epoch = net.epoch + 5 * 86400
		net:advance(60)
		author:Write("accounts", author.guid, { n = 2 })
		settled(net)
		eq(entries(c, w), entries(author, w))
		truthy(entries(c, w) <= before - 6 + 1, entries(c, w) .. " of " .. before)
		eq(c:Body("accounts", author.guid).n, 2)
	end)

	it("a former officer and one who left: the rest of the list counts as before, and the sweep does not stumble", function()
		local net = guild(4, { 1, 2 }, { officers = { 1, 2, 3 } })
		start(net, 1, 2, 3, 4)
		local author, c, m = net.clients[2], net.clients[3], net.clients[4]
		author:Write("later", "S:1", { n = 1 })
		author:Write("accounts", author.guid, { n = 1 })
		author:Write("lnotes", author.guid .. ":x", { n = 1 })
		author:Write("onotes", "note", { n = 1 })
		settled(net)
		net:advance(120)
		eq(select(2, entries(c, author.keys.writer, OFFICER)), 1)
		eq(c:Body("onotes", "note").n, 1)
		isNil(m.node.ledger.seals[author.keys.writer][OFFICER], "a member has no list of the officers")
		net.officers[2] = nil                                           -- an officer no more
		for _, x in ipairs(net.clients) do as(x, x.node.RightsChanged, x.node) end
		author:Write("accounts", author.guid, { n = 2 })
		net:advance(1200)
		settled(net)
		eq(c:Body("accounts", author.guid).n, 2) eq(m:Body("accounts", author.guid).n, 2)
		author:Logout()
		net.left[2] = true                                              -- and then out of the guild
		for _, x in ipairs(net.clients) do if x.online then as(x, x.node.RightsChanged, x.node) end end
		for _ = 1, 3 do
			net.epoch = net.epoch + 86400
			net:advance(60)
		end
		settled(net)
		eq(select(2, entries(c, author.keys.writer)), 1, "one entry, as its last list says")
		for _, x in ipairs({ c, m }) do x.said = {} end
		net:advance(3600, 1)
		isNil(c.said.W) isNil(m.said.W)
	end)
end)

describe("a client that cheats with sets that nobody knows", function()
	local function forged(c, list, shelf, t)
		return E().Seal.Sign(c.keys, { guild = c.node.guild, shelf = E().Sets.SHELF[shelf or NOW], stamp = t or E().Revision.Stamp(c.node.host.now()), session = 7, list = list })
	end
	local function invent(n, code, from)
		local out = {}
		for i = 1, n do
			out[i] = { s = code or 100 + i % 100, g = i, l = E().Bytes.ToText(AzerothAccord.Hash.SHA256("x" .. (from or 0) + i):sub(1, 16)), t = 1000, n = 7 }
		end
		return out
	end
	local function offer(c, seal, from)
		return as(c, c.node.gate.List, c.node.gate, seal, from.keys.pk, from.name)
	end

	it("the limits on the entries of a list hold, and nothing of it is asked for", function()
		local net = guild(3, {})
		start(net, 1, 2)
		local a, b = net.clients[1], net.clients[2]
		local S = E().Seal
		local full = S.Edit(S.EmptyList(), invent(S.MAX))
		eq(full.c, 2000)
		isNil((S.Edit(full, invent(1, 99, 5000))), "one more is refused where it is made")
		local most = S.MAX
		S.MAX = most + 1
		local over = forged(b, S.Edit(full, invent(1, 99, 5000)))
		S.MAX = most
		local word, why = offer(a, over, b)
		eq(word, "refused") eq(why, "list")
		eq((offer(a, forged(b, full), b)), "taken")
		eq(select(2, entries(a, b.keys.writer)), 2000)
		eq(a:Missing(b.keys.writer, NOW), 0)
		a.said = {}
		net:advance(300)
		isNil(a.said.W)
		eq(a.node.gate.nWaiting, 0)
	end)

	it("no set is not a set: the number 0, a known set on another shelf and a wrong page are refused", function()
		local net = guild(3, {})
		start(net, 1, 2)
		local a, b = net.clients[1], net.clients[2]
		local S, Sets = E().Seal, E().Sets
		local function refused(list, want, shelf)
			local word, why = offer(a, forged(b, list, shelf), b)
			eq(word, "refused") eq(why, want)
		end
		refused(S.Edit(S.EmptyList(), invent(3, 0)), "shelf")
		local mixed = invent(3)
		mixed[4] = invent(1, "onotes", 50)[1]                            -- the officers' on the shelf of everybody
		refused(S.Edit(S.EmptyList(), mixed), "shelf")
		mixed[4] = invent(1, "groups", 50)[1]                            -- a short-lived one
		refused(S.Edit(S.EmptyList(), mixed), "shelf")
		local wrong = S.Edit(S.EmptyList(), invent(60))
		wrong.l[1], wrong.l[2] = wrong.l[2], wrong.l[1]
		wrong.q[1], wrong.q[2] = wrong.q[2], wrong.q[1]
		refused(wrong, "page")
		eq(#a.node.ledger:OpenSeals(b.keys.writer, NOW), 0)
		isNil(Sets.Name(0)) isNil(Sets.Name(nil)) eq(Sets.Name(200), 200) eq(Sets.Name(1), "accounts")
		-- on the wire too: an entry with the number 0 in the differences of a list
		local good = forged(b, S.Edit(S.EmptyList(), invent(1, 100)))
		local x, sent = b.node.exchanges.GUILD, nil
		sent = x:PackList(good, nil, nil, false)
		eq(sent:byte(-31), 100)
		local bad = sent:sub(1, -32) .. "\0" .. sent:sub(-30)
		a.node.exchanges.GUILD:OnUnit(bad, "C2", function() end)
		eq(a.node.exchanges.GUILD.stats.ignored.set, 1)
	end)

	it("no right comes from it: no content, no confirmation, no record", function()
		local net = guild(3, { 2 })
		start(net, 1, 2, 3)
		local old, b = net.clients[1], net.clients[2]
		b:Write("later", "S:1", { n = 1 })
		settled(net)
		local rev = as(b, function() return b.node:View("later", "S:1").rev end)
		for _, s in ipairs({ "later", 250 }) do
			local forgedRev = deep(rev)
			forgedRev.s = s
			local word, why = as(old, old.node.gate.Revision, old.node.gate, forgedRev, "C2")
			eq(word, "refused") eq(why, "set")
		end
		isNil(E().Sets.Who(250, "x")) falsy(E().Sets.Standing(250, "x"))
		for _, c in ipairs({ old, net.clients[3] }) do
			for leaf in pairs(c.node.ledger:Entries(b.keys.writer, NOW)) do
				isNil(c.node.ledger.revs[leaf])
				falsy(c.node.ledger:EndorsedNow(leaf))
			end
		end
	end)
end)
