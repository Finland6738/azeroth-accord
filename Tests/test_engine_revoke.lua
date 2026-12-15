-- The new sync engine: a key that is taken back goes round the guild (Engine/Revoke.lua), the fifth key of a character
-- (Engine/Authority.lua), and a new key in the place of the old one (Data/OwnKey.lua). M30.4, SPEC-29 §10.3. T16, T22, T24.
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end
local guidOf = Net.guidOf

---------------------------------------------------------------------------------------------------------------------
-- The fifth key
---------------------------------------------------------------------------------------------------------------------
describe("the keys of one character (Authority.KEYS)", function()
	local day, A, n
	local function guid(i) return ("Player-1-%08X"):format(i) end
	local function w(i) return ("WRITER%06d"):format(i) end
	local PK = ("k"):rep(32)
	local function authority()
		day, n = 20000, 0
		A = E().Authority.New({ today = function() return day end, sameAccount = function(a, b) return a == b end,
			roster = { Member = function(_, g) return g == guid(1) and "officer" or "member" end, Rank = function(_, g) return g == guid(1) and 0 or 3 end } })
		A:Attach({ revs = {}, seals = {}, Entry = function() return true end, Heads = function(self, set, id)
			local out = {}
			for leaf, rev in pairs(self.revs) do if rev.s == set and rev.i == id then out[#out + 1] = { leaf = leaf, rev = rev } end end
			return out
		end })
		A:Heard(w(1), PK, guid(1))
	end
	-- the officer's client confirms what it should
	local function confirm()
		local done = {}
		for _, c in ipairs(A:ToConfirm(w(1))) do
			n = n + 1
			local rev = { s = "_bind", i = c.writer .. ":" .. c.guid .. ":" .. w(1), a = guid(1), w = w(1), b = "{}", t = E().Revision.Stamp(day * 86400 + 600) }
			A.ledger.revs[n] = rev
			A:Said(n, rev, true)
			done[#done + 1] = c.writer
		end
		return done
	end
	local function keys() local c = 0 for id in pairs(A.writers) do if id ~= w(1) then c = c + 1 end end return c end

	it("who loses the saved file four times over the years is not locked out: an old key takes no place, and keeps what it wrote", function()
		authority()
		for i = 1, 4 do eq(A:Heard(w(50 + i), PK, guid(9)), true) day = day + 100 end
		eq(A:Heard(w(55), PK, guid(9)), true, "the fifth, with no officer who has to do anything")
		for i = 1, 5 do eq(A:Speaks(w(50 + i), guid(9)), true, i) end
	end)

	it("five in a month: the fifth speaks as soon as an officer's client confirmed it, which it does by itself", function()
		authority()
		for i = 1, 4 do A:Heard(w(50 + i), PK, guid(9)) end
		confirm()
		day = day + 2
		local none, why = A:Heard(w(55), PK, guid(9))
		isNil(none) eq(why, "keys") eq(A:Speaks(w(55), guid(9)), nil)
		deepEq(confirm(), { w(55) })
		eq(A:Speaks(w(55), guid(9)), true)
		eq(A:Heard(w(55), PK, guid(9)), true, "announced again: first hand now")
		isNil(A.writers[w(55)].asks)
	end)

	it("a flood of announced keys pushes out none that counts, fills nothing, and gets one confirmation a day", function()
		authority()
		for i = 1, 4 do A:Heard(w(50 + i), PK, guid(9)) end
		confirm()
		day = day + 2
		local before = keys()
		for i = 100, 300 do isNil((A:Heard(w(i), PK, guid(9)))) end
		eq(keys(), before + 1, "only the last one is kept")
		eq(#confirm(), 1)
		for i = 301, 400 do A:Heard(w(i), PK, guid(9)) eq(#confirm(), 0, "the same day") end
		for i = 1, 4 do eq(A:Speaks(w(50 + i), guid(9)), true, i) end
		isNil(A:Speaks(w(399), guid(9)))
		day = day + 1
		eq(#confirm(), 1, "the next day")
	end)

	it("the key of this computer always speaks for its player here", function()
		authority()
		for i = 1, 4 do A:Heard(w(50 + i), PK, guid(9)) end
		eq(A:Heard(w(60), PK, guid(9), true), true)
		eq(A:Speaks(w(60), guid(9)), true)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- A revocation in a guild
---------------------------------------------------------------------------------------------------------------------
describe("a key that is taken back (T16, T22)", function()
	local function guild(opts)
		local net = Net.new(opts)
		for i = 1, opts.clients do net.clients[i].opened.all = true end
		return net
	end
	local function value(c, id) local b = c:Body("contacts", c.net.clients[4].guid) return b and b.v end
	local function write(c, v) truthy(c.node:Write("contacts", c.guid, { v = v })) end
	-- the same player with a new key, on the same file or on an empty one
	local function newKey(c, empty)
		local old = c.keys
		c:Logout()
		c.keys = nil
		c.net.t = c.net.t + 1
		c:Login(empty and {} or (function() c.g.writer = {} return c.g end)())
		return old
	end

	it("with a moment before the theft: what was written before stays for everybody, what came after goes, also for who was not there", function()
		for seed = 1, 2 do
			local net = guild{ clients = 6, officers = { 1, 2 }, seed = seed, loss = 0.02 }
			for i = 1, 6 do net.clients[i]:Login() end
			net:advance(120)
			local victim, away = net.clients[4], net.clients[6]
			write(victim, 1)
			net:advance(900)
			for i = 1, 6 do eq(value(net.clients[i]), 1, i) end
			away:Logout()
			net:advance(86400 / 24)
			local moment = E().Revision.Stamp(net.epoch + net.t)
			net:advance(600)
			write(victim, 666)                                   -- whoever has the copy writes with the same key
			net:advance(900)
			eq(value(net.clients[3]), 666)
			local old = newKey(victim)
			net:advance(120)
			eq(select(2, victim.node:Revoke(victim.keys.writer, moment)), "own", "never the key that this computer has")
			eq(victim.node:Revoke(old.writer, moment), true)
			net:advance(1500)
			for i = 1, 5 do eq(value(net.clients[i]), 1, "seed " .. seed .. ", client " .. i) end
			-- an officer wrote it down
			local records = 0
			for _, rev in pairs(net.clients[3].node.ledger.revs) do if rev.s == "_revoke" then records = records + 1 eq(net.officers[tonumber(rev.a:sub(-8), 16) - 0xA000] ~= nil, true) end end
			truthy(records >= 1 and records <= 2, records .. " records")
			-- who was away learns it from the record, with the victim gone
			victim:Logout()
			away:Login()
			net:advance(1800)
			eq(value(away), 1, "from the officers' record")
			truthy(away.node.authority:RevokedAt(old.writer))
		end
	end)

	it("never mine: nothing of it stays, and the new key writes the record again", function()
		local net = guild{ clients = 5, officers = { 1, 2 }, seed = 5 }
		for i = 1, 5 do net.clients[i]:Login() end
		net:advance(120)
		local victim = net.clients[4]
		write(victim, 666)
		net:advance(600)
		local old = newKey(victim)
		net:advance(120)
		eq(victim.node:Stays(old.writer, 0), 0)
		truthy(victim.node:Stays(old.writer, E().Revision.Stamp(net.epoch + net.t)) >= 1)
		eq(victim.node:Revoke(old.writer, 0), true)
		net:advance(900)
		for i = 1, 5 do isNil(value(net.clients[i]), i) end
		write(victim, 2)
		net:advance(600)
		for i = 1, 5 do eq(value(net.clients[i]), 2, i) end
	end)

	it("with no officer online the character says it again to who comes in, and stops when enough officers wrote it", function()
		local net = guild{ clients = 5, officers = { 1, 2 }, seed = 7 }
		for i = 1, 5 do net.clients[i]:Login() end
		net:advance(120)
		local victim = net.clients[4]
		write(victim, 666)
		net:advance(600)
		net.clients[1]:Logout() net.clients[2]:Logout() net.clients[5]:Logout()
		local old = newKey(victim)
		net:advance(60)
		eq(victim.node:Revoke(old.writer, 0), true)
		net:advance(120)
		isNil(value(net.clients[3]))
		net.clients[5]:Login()
		net:advance(300)
		isNil(value(net.clients[5]), "said again")
		net.clients[1]:Login()                                       -- the Guild Master: one is enough
		net:advance(1500)
		local before = (net.byType.R or { n = 0 }).n
		truthy(before >= 3)
		net.clients[2]:Login()
		net:advance(600)
		eq(net.byType.R.n, before, "an officer's record says it now")
		isNil(value(net.clients[2]))
	end)

	it("only the character itself is heard: what somebody else says about a key changes nothing", function()
		local net = guild{ clients = 5, officers = { 1 }, seed = 9 }
		for i = 1, 5 do net.clients[i]:Login() end
		net:advance(120)
		write(net.clients[4], 1)
		net:advance(600)
		local key = net.clients[4].keys
		local liar = net.clients[5].node
		liar.wire:Send("R", E().Bytes.FromText(key.writer) .. E().Bytes.Number(0, 5), "GUILD", nil, "control")
		for _, bad in ipairs({ "", "x", ("x"):rep(15), ("x"):rep(14 + 9 * 37) }) do liar.wire:Send("R", bad, "GUILD", nil, "control") end
		net:advance(600)
		for i = 1, 4 do eq(value(net.clients[i]), 1, i) isNil(net.clients[i].node.authority:RevokedAt(key.writer)) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Whole addons: the key page's functions
---------------------------------------------------------------------------------------------------------------------
describe("the key of this computer in whole addons", function()
	local TEXT = "AZK1-AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8-Wuxz"
	local function guild(n, officers, seed)
		local sim = Sim.new{ clients = n, officers = officers, seed = seed or 5, latency = { 0.05, 0.5 }, accounts = true,
			setup = function(M, _, c) M.useEngine = true M.strictKeys = true M.features = { raid = true } c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end }
		sim:setStep(0.5)
		return sim
	end
	local function live(sim, i) return sim:client(i):addon().OwnKey end
	local function store(sim, i) return sim:client(i):addon().Store end
	-- anywhere in a table, as text
	local function holds(v, needle, seen)
		if type(v) == "string" then return v:find(needle, 1, true) ~= nil end
		if type(v) ~= "table" then return false end
		seen = seen or {}
		if seen[v] then return false end
		seen[v] = true
		for k, x in pairs(v) do if holds(k, needle, seen) or holds(x, needle, seen) then return true end end
		return false
	end

	it("an officer's changes wait for the officer key; what they wrote as a member stays after it", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local S, L = store(sim, 1), live(sim, 1)
		local s = L.State()
		eq(s.made, "game") eq(s.officer, true) eq(s.needs, true)
		local rec, why = S:Put("guildcfg", "handbook", { ranks = {} })
		isNil(rec) eq(why, "officer key")
		rec, why = S:Put("handbook", "P:long", { title = "Long", body = ("text "):rep(300), order = 10 })
		isNil(rec) eq(why, "officer key", "a long text is refused at once too, not shown and taken away")
		truthy(S:Put("contacts", sim:client(1):guid(), { account = "T1", battleTag = "X#1" }), "a member's record needs no such key")
		local answer
		L.Paste(TEXT:sub(1, -2) .. "q", function(ok, bad) answer = bad end) sim:advance(1) eq(answer, "checksum")
		L.Paste("hello", function(ok, bad) answer = bad end) sim:advance(1) eq(answer, "shape")
		truthy(S:Put("contacts", sim:client(1):guid(), { account = "T1", battleTag = "X#2" }))   -- not signed yet: the new key has to write it again
		L.Paste(" " .. TEXT .. "\n", function(ok) answer = ok end)
		sim:advance(60)
		eq(answer, true)
		s = L.State()
		eq(s.made, "outside") eq(s.needs, false)
		eq(S:Get("contacts", sim:client(1):guid()).battleTag, "X#2")
		truthy(S:Put("guildcfg", "handbook", { ranks = {} }))
		sim:client(2):addon().Engine.Live.Page("roster")
		sim:advance(400)
		eq((store(sim, 2):Get("contacts", sim:client(1):guid()) or {}).battleTag, "X#2", "the others have it")
		truthy(store(sim, 2):Get("guildcfg", "handbook"))
		L.Paste(TEXT, function(_, bad) answer = bad end) sim:advance(1) eq(answer, "same")
		-- the private part is in the engine's own file and nowhere else, and the old one is gone
		local old = L.Others()[1]
		eq(old.kind, "old") eq(#L.Strange(), 0)
		local env = sim:client(1).E
		local seed = env.AzerothAccordVaultDB.key.seed
		for name, t in pairs(env) do if type(name) == "string" and name:find("^AzerothAccord.*DB$") then eq(holds(t, seed), name == "AzerothAccordVaultDB", name) end end
		local report = table.concat(sim:client(1):addon().Diagnostics.Lines and sim:client(1):addon().Diagnostics.Lines() or sim:client(1):addon().Engine.Live.DebugLines(), "\n")
		falsy(report:find(seed, 1, true)) falsy(report:find("AZK1", 1, true))
		for _, e in ipairs(sim:client(1).Mock.chat.sent) do falsy(e.message:find(seed, 1, true)) falsy(e.message:find("AZK1", 1, true)) end
	end)

	it("a member makes a new key while the old one goes on, and takes the old one back", function()
		local sim = guild(4, { 1, 2 })
		sim:advance(240)
		local L, me = live(sim, 3), sim:client(3):guid()
		for i = 1, 2 do live(sim, i).Paste(sim:client(i):addon().Engine.Keys.Text(("%d"):format(i):rep(32)), function() end) end
		for i = 1, 4 do sim:client(i):addon().Engine.Live.Page("roster") end
		sim:advance(60)
		truthy(store(sim, 3):Put("contacts", me, { account = "T3", battleTag = "Good#1" }))
		sim:advance(2 * 86400 / 24)
		local before = L.State().writer
		eq(L.New(), true)
		sim:advance(5)
		truthy(L.State().making) eq(L.State().writer, before)
		sim:advanceUntil(function() return L.State().writer ~= before end, 600)
		local others = L.Others()
		eq(#others, 1) eq(others[1].writer, before) eq(others[1].kind, "old")
		sim:advance(120)
		local n, done
		L.Stays(before, 1, function(x) n = x end)
		L.TakeBack(before, nil, function(ok) done = ok end)
		sim:advance(900)
		eq(n, 0, "a day ago there was nothing") eq(done, true)
		eq(L.Others()[1].revoked, true)
		for i = 1, 4 do isNil(store(sim, i):Get("contacts", me), "client " .. i) end
		eq(L.State().revoked, false)
	end)

	it("a key that an officer confirmed for this character, and that this computer does not know, is strange until the player says it is theirs", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		live(sim, 1).Paste(sim:client(1):addon().Engine.Keys.Text(("1"):rep(32)), function() end)
		sim:advance(1200)
		-- the saved files of the third one are lost: a new key, and the old one is known through the officer
		local c = sim:client(3)
		c:logout()
		c.saved.AzerothAccordVaultDB = nil
		c:login()
		sim:advance(900)
		local L = live(sim, 3)
		local strange = L.Strange()
		eq(#strange, 1) eq(#strange[1].by, 1) eq(strange[1].by[1], sim:client(1):guid())
		L.Know(strange[1].writer)
		eq(#L.Strange(), 0) eq(L.Others()[1].kind, "mine")
	end)
end)
