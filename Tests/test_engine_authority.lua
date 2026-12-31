-- The new sync engine: rights and former officers (Engine/Authority.lua, Engine/Writer.lua; M28.5, SPEC-29 §10.4).
-- T7, T23, ENG-S3, ENG-S5, ENG-S7; and the random histories (T34) with keys that are heard and confirmed, and ranks that change.
local World = include("engine_world.lua")
local world, later, bodies, meet, run = World.new, World.later, World.bodies, World.meet, World.run
local function E() return AzerothAccord.Engine end
local function W() return World.state() end
local function all(P) for _ = 1, 2 do for _, a in ipairs(P) do for _, b in ipairs(P) do if a ~= b then a:pull(b, 0) end end a:confirm() a:endorse() end end end

describe("random histories with keys and ranks (T34, ENG-S7)", function()
	it("no data lost, nothing back, the same view wherever the same keys are known", function()
		Mock.FastCrypto()
		local broken, reached, examples = run(Mock.histories or 200, 5000, nil, true)
		deepEq(broken, {}, examples)
		truthy(reached.endorsed > 0 and reached.joined > 0 and reached.concurrent > 0, "the hard cases are reached")
	end)
end)

describe("a demotion (T7)", function()
	it("what the officers saw as good before stays, confirmed by them, with the name of who wrote it", function()
		local P = world(4, { real = true, master = "p0" })
		local a, b, m = P[1], P[2], P[4]
		b:write(2) later()
		all(P)
		W().officers.p1 = nil
		for _, p in ipairs(P) do p:sweep() end
		isNil(next(m.ledger.endorsers))
		eq(bodies(m, 2), "", "until somebody confirms, nothing of it counts")
		all(P)
		for _, p in ipairs(P) do eq(bodies(p, 2), "1") end
		local head = m.ledger:Heads("handbook", "r2")[1]
		eq(head.rev.w, b.key.writer) eq(head.rev.a, World.guidOf("p1"))
		later() b:write(6) b:write(8)                          -- a member's records go on
		all(P)
		eq(bodies(m, 6), "2")
	end)

	it("a change written after, or dated back, counts for nobody; the version before stays", function()
		local P = world(4, { real = true, master = "p0" })
		local a, b, m = P[1], P[2], P[4]
		a:write(2) later() all(P)
		W().officers.p1 = nil
		later()
		b.writer.saved.last = 5                                  -- a modified addon: any stamp it likes
		local now = W().now
		W().now = now - 40 * 86400
		b:write(2)
		W().now = now
		all(P)
		for _, p in ipairs(P) do eq(bodies(p, 2), "1") end
		local _, info = m.ledger:Heads("handbook", "r2")
		eq(info.refused, 1)
		a.writer:Endorse()
		for target in pairs(a.ledger.endorsers) do   -- the keys that p1 confirmed as an officer are, its late page is not
			eq(a.ledger.revs[target].s, "_bind", "no officer's client confirms it alone")
		end
	end)

	it("they cannot spoil their own old work", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		b:write(2) later() all(P)
		W().officers.p1 = nil
		all(P)
		-- leaves it out of the list
		local leaf = b.ledger:Heads("handbook", "r2")[1].leaf
		b.writer:LeaveOut(leaf, 2)
		later() World.sealAll(b.writer)
		a:pull(b, 0) c:pull(b, 0) all({ a, c })
		eq(bodies(a, 2), "1") eq(bodies(c, 2), "1")
	end)

	it("when who confirmed is demoted too, the ones who are left confirm again", function()
		local P = world(4, { real = true, master = "p0" })
		local a, b, c, m = P[1], P[2], P[3], P[4]
		c:write(2) later() all(P)
		W().officers.p2 = nil all(P)
		W().officers.p1 = nil all(P)
		for _, p in ipairs(P) do eq(bodies(p, 2), "1") end
		W().officers.p3, W().officers.p0 = true, nil            -- only a new one is left, who saw it as a member
		all(P)
		for _, p in ipairs(P) do eq(bodies(p, 2), "1") end
		truthy(m and a and b)
	end)

	it("an offline officer finds the same when back (the change, the demotion and the confirmation passed meanwhile)", function()
		local P = world(5, { real = true, master = "p0" })
		W().officers.p4 = true
		all(P)
		local away = table.remove(P, 5)
		P[2]:write(2) P[2]:write(4) later() all(P)
		W().officers.p1 = nil
		all(P) later(30) P[1]:write(4) all(P)
		P[5] = away
		all(P)
		for i = 1, 4 do for _, p in ipairs(P) do eq(bodies(p, i), bodies(P[1], i)) end end
		eq(bodies(away, 2), "1") eq(bodies(away, 4), "3")
	end)

	it("a file of more than a year ago confirms nothing (T23)", function()
		local P = world(4, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		b:write(2) later() all(P)
		a:logout()
		local old = a.file
		later() c:write(2) all(P)                                -- replaced since
		W().officers.p1 = nil
		all(P) all(P)
		eq(bodies(c, 2), "2")
		later(430)
		a:boot(old)
		a:endorse()
		for leaf, day in pairs(a.writer.saved.good) do   -- what it remembered is gone; what is good was judged now, on the ranks of now
			local rev = a.ledger.revs[leaf]
			eq(day, a.ledger:Today()) eq(rev.s, "_bind") truthy(W().officers["p" .. tonumber(rev.a:sub(-8), 16)])
		end
		falsy(next(a.ledger.endorsers), "it confirms nothing of its own accord")
		all(P)
		for _, p in ipairs(P) do eq(bodies(p, 2), "2") end
	end)
end)

describe("a right that is not known (ENG-S3)", function()
	it("waits: neither yes nor no, and counts as soon as the rank is told", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b = P[1], P[2]
		W().untold = { [World.guidOf("p1")] = true }
		b:write(2) a:pull(b, 0)
		local _, info = a.ledger:Heads("handbook", "r2")
		eq(info.waiting, 1) eq(info.refused, 0)
		W().untold = nil
		eq(bodies(a, 2), "1")
	end)

	it("a key that nobody vouched for waits too; the content is here already", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		a:hear(b) b:hear(a)
		b:write(6)
		a:pull(b, 0)
		-- c gets it from a, and never met b
		local real = c.hear
		c.hear = function(self, other) if other ~= b then real(self, other) end end
		c:pull(a, 0)
		local _, info = c.ledger:Heads("recipecat", "r6")
		eq(info.waiting, 1) eq(info.missing, 0)
		a:confirm()
		c:pull(a, 0)
		eq(bodies(c, 6), "1", "an officer who heard it says so")
	end)

	it("who writes what: the account, the officers, any member; the module may say no", function()
		local P = world(3, { real = true, master = "p0" })
		local a, m = P[1], P[3]
		W().officers.p2 = nil
		a:hear(m)
		local function rights(set, id, pc)
			return a.auth:Rights({ s = set, i = id, w = pc.key.writer, a = World.guidOf(pc.person) })
		end
		local own, other = World.guidOf("p2"), World.guidOf("p1")
		eq(rights("quests", own, m), true) eq(rights("quests", other, m), false) eq(rights("quests", "nobody", m), false)
		eq(rights("recipes", own .. ":171", m), true)
		eq(rights("onotes", own, m), false) eq(rights("onotes", own, a), true)
		eq(rights("absence", own .. ":self", m), true) eq(rights("absence", own .. ":off", m), false)
		eq(rights("recipecat", "171", m), true)
		a.auth.host.rule = function() return false end
		eq(rights("recipecat", "171", m), false)
		a.auth.host.rule = nil
		-- a page that chosen ranks may write too: the module does not know a rank that the client has not told, and says no
		local chosen = false
		a.auth.host.writers = function() return chosen end
		eq(rights("handbook", "x", m), false)
		W().untold = { [own] = true }
		eq(rights("handbook", "x", m), nil, "perhaps an officer: never a no")
		chosen = true
		eq(rights("handbook", "x", m), true)
		W().untold, a.auth.host.writers = nil, nil
		W().left = { p2 = true }
		eq(rights("recipecat", "171", m), true, "who left: how long is the set's business")
	end)
end)
