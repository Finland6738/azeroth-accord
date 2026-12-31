-- The new sync engine: what the independent review of M27.7 broke, one test for each finding (docs/roadmap/M27-engine-data.md).
-- Every one of these lost data, brought deleted data back, let a member attack the others or never came to rest, while the
-- first random histories saw nothing.
local World = include("engine_world.lua")
local world, later, bodies, meet, copyFile = World.new, World.later, World.bodies, World.meet, World.copyFile
local function E() return AzerothAccord.Engine end
local function W() return World.state() end
local function leafOf(pc, i) return pc.ledger:Heads(World.setOf(i), "r" .. i)[1].leaf end
local function seals(pc, shelf) return pc.ledger:OpenSeals(pc.key.writer, shelf or 2) end
local function sign(pc, shelf, entries, stamp, session)
	return E().Seal.Sign(pc.key, { guild = W().guild, shelf = shelf, stamp = stamp or E().Revision.Stamp(W().now), session = session or 77,
		list = E().Seal.Edit(E().Seal.EmptyList(), entries) })
end
local function entryOf(pc, leaf) return E().Seal.Entry(pc.ledger.revs[leaf], leaf) end

describe("a member with a modified addon", function()
	it("1: who lists another's revision and then leaves it out takes nothing away from its writer", function()
		local P = world(4)
		local a, b, m, new = P[1], P[2], P[3], P[4]
		a:write(5) a:write(6) a:write(8)
		b:pull(a, 0) m:pull(a, 0)
		local leaf = leafOf(a, 6)
		later() b.ledger:AddSeal(sign(m, "page", { entryOf(a, leaf) })) a.ledger:AddSeal(sign(m, "page", { entryOf(a, leaf) }))
		later() b.ledger:AddSeal(sign(m, "page", {})) a.ledger:AddSeal(sign(m, "page", {}))
		eq(bodies(b, 6), "2") eq(bodies(a, 6), "2")
		later() a:write(5)
		new:pull(a, 0)
		eq(bodies(new, 6), "2") eq(bodies(new, 8), "3")
	end)

	it("2: a claim that another's or an own revision is an officers' page shows nothing there", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, m = P[1], P[2], P[3]
		W().officers.p2 = nil
		a:hear(m) a:hear(b)
		b:write(2) a:pull(b, 0)
		m:pull(b, 0)
		-- an allowed record whose id and names are those of the page
		local rev, leaf = E().Revision.New({ set = "recipecat", id = "r2", author = World.guidOf("p2"), writer = m.key.writer, stamp = E().Revision.Stamp(W().now) + 5,
			session = 77, names = { leafOf(b, 2) }, body = { n = 666 } })
		local e = E().Seal.Entry(rev, leaf)
		local lie = { s = "handbook", g = E().Revision.Tag("handbook", "r2"), l = leaf, t = e.t, n = e.n }
		later()
		a.ledger:AddSeal(sign(m, "page", { lie }))
		eq(select(2, a.ledger:AddRevision(rev, leaf)), "entry")
		later()
		a.ledger:AddSeal(sign(m, "page", { e }))
		eq((a.ledger:AddRevision(rev, leaf)), "new")
		later()
		a.ledger:AddSeal(sign(m, "page", { lie }))
		eq(bodies(a, 2), "1", "the page is still the officer's")
	end)

	it("2: an endorsement counts only for what it really is, and only from an officer", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, m = P[1], P[2], P[3]
		W().officers.p2 = nil
		a:hear(m) a:hear(b)
		m:write(6) later()
		local target = leafOf(m, 6)
		for _, who in ipairs({ m, b }) do
			local e, leaf = E().Revision.New({ set = "_endorse", id = target, author = World.guidOf(who.person), writer = who.key.writer, stamp = E().Revision.Stamp(W().now),
				session = 77, body = { s = "handbook", g = E().Revision.Tag("handbook", "r2") } })
			a.ledger:AddSeal(sign(who, "now", { E().Seal.Entry(e, leaf) }))
			a.ledger:AddRevision(e, leaf)
		end
		a:pull(m, 0)
		eq(bodies(a, 2), "") eq(bodies(a, 6), "1")
	end)

	it("16: a member with 250 versions of a record does not lock it", function()
		local P = world(2)
		local a, m = P[1], P[2]
		local entries, revs = {}, {}
		for i = 1, 250 do
			local rev, leaf = E().Revision.New({ set = "recipecat", id = "r6", author = World.guidOf("p1"), writer = m.key.writer, stamp = 1000 + i, session = 77, body = { n = i } })
			entries[i], revs[leaf] = E().Seal.Entry(rev, leaf), rev
			W().revs[leaf], W().replaced[leaf] = rev, {}
		end
		a.ledger:AddSeal(sign(m, "page", entries))
		for leaf, rev in pairs(revs) do a.ledger:AddRevision(rev, leaf) end
		eq(#a.ledger:Heads("recipecat", "r6"), E().Ledger.PER_WRITER)
		later() a:write(6)
		eq(bodies(a, 6), "1")
	end)

	it("17: what a member claims in an officers' set is not missed, and nobody asks for it", function()
		local P = world(3, { real = true, master = "p0" })
		local a, m = P[1], P[3]
		W().officers.p2 = nil
		a:hear(m)
		local entries = {}
		for i = 1, 40 do entries[i] = { s = "builds", g = E().Revision.Tag("builds", "T:1"), l = E().Bytes.ToText(AzerothAccord.Hash.SHA256("x" .. i):sub(1, 16)), t = 5, n = 1 } end
		a.ledger:AddSeal(sign(m, "page", entries))
		eq(select(2, a.ledger:Heads("builds", "T:1")).missing, 0)
		eq(#a.ledger:Missing(m.key.writer, 2), 0)
	end)

	it("18: what one pushes into the days of grace pushes out only the own", function()
		local P = world(2)
		local a, m = P[1], P[2]
		a:write(6) m:write(8) later() a:write(6)
		local mine = #a.ledger.revs
		for _ = 1, 12 do later(0.01) m:write(5) end
		a:pull(m, 0)
		for _ = 1, 12 do later(0.01) m:write(5) a:pull(m, 0) end
		E().Retention.GRACE_BYTES = 5 * 260
		local old
		for leaf, rev in pairs(a.ledger.revs) do if rev.w == a.key.writer and not a.ledger:Entry(leaf, rev) then old = leaf end end
		notNil(old)
		a:sweep()
		notNil(a.ledger.revs[old], "a's own old version is still here")
		truthy(mine)
	end)
end)

describe("data that were lost", function()
	it("3: after a crash the list of one shelf comes back before the other", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) a:logout()
		later() a:write(8) a:write(12)               -- one change on each shelf, then a crash
		b:pull(a, 0)
		a:boot(a.file)
		for _, seal in ipairs(b.ledger:OpenSeals(a.key.writer, 1)) do a.ledger:AddSeal(seal) end   -- first only `now`
		a:meet()
		later() a:write(5)                            -- a new list of `page`, which never saw the lost one
		b:pull(a, 0) a:pull(b, 0) a:meet() b:pull(a, 0)
		eq(bodies(a, 8), "2") eq(bodies(b, 8), "2") eq(bodies(b, 12), "3") eq(bodies(b, 5), "4")
	end)

	it("4: the own list damaged on disk, then one write: the good one of the others is not closed", function()
		local P = world(2)
		local a, b = P[1], P[2]
		for i = 5, 8 do a:write(i) end
		b:pull(a, 0)
		a:logout()
		local file = copyFile(a.file)
		file.ledger.seals[a.key.writer][2] = { (function() local s = {} for k, v in pairs(seals(a)[1]) do s[k] = v end s.L = { k = 0, c = 4, l = { "broken" }, q = { "x" } } return s end)() }
		local out = E().Vault.Check(file.ledger)
		eq(out.hurt[a.key.writer][2], true)
		a:boot(file)
		a.writer:Forget(2)
		later() a:write(5)
		meet(a, b)
		for i = 5, 8 do truthy(bodies(a, i) ~= "", i) eq(bodies(a, i), bodies(b, i), i) end
		eq(bodies(b, 5), "5")
	end)

	it("4: another's list damaged: the mark that deleted its record stays", function()
		local P = world(3)
		local a, b, c = P[1], P[2], P[3]
		a:write(6) b:pull(a, 0) c:pull(a, 0)
		later() b:write(6, true)
		b.ledger.seals[a.key.writer] = nil
		b.ledger:Relist(a.key.writer, 2)
		later() b:write(8)
		c:pull(b, 0)
		eq(bodies(c, 6), "deleted")
	end)

	it("5: written and not signed: a logout, a second list of the same key, a write while signing", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6)
		a:write(5, nil, true) a:logout()
		eq(bodies(a, 5), "2", "after a clean logout")
		truthy(a.writer:Pending(2))
		-- a second computer with the same key signed meanwhile
		local c = setmetatable({ person = a.person }, World.PC)
		c:boot(b.file) c.key = a.key c:boot({ key = a.key, ledger = { seals = {}, revs = {} }, writer = {}, saw = {} })
		later() c:write(8)
		for _, seal in ipairs(c.ledger:OpenSeals(a.key.writer, 2)) do a.ledger:AddSeal(seal) end
		eq(bodies(a, 5), "2", "after another list of the key")
		local once = false
		World.sealAll(a.writer, function() if not once then once = true a:write(7, nil, true) end end)
		eq(bodies(a, 7), "4") truthy(a.writer:Pending(2), "still to be signed")
		a:logout()
		eq(bodies(a, 7), "4")
		World.sealAll(a.writer)
		b:pull(a, 0)
		eq(bodies(b, 5), "2") eq(bodies(b, 7), "4")
		eq(a.writer:Pending(2), false)
	end)

	it("6: after 500 sessions with changes lists are still signed, and a full list is said when one writes", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6)
		E().Writer.SESSIONS, E().Writer.HUNDRED = 12, 5
		for _ = 1, 40 do a:logout() later() a:write(5) end
		local s = seals(a)[1]
		truthy(#s.f <= 13) truthy(s.o > 0)
		b:pull(a, 0)
		eq(bodies(b, 5), bodies(a, 5)) eq(bodies(b, 6), "1")
		E().Seal.MAX = 2
		local none, why = a.writer:Write("recipecat", "one more", { n = 1 })
		isNil(none) eq(why, "entries")
	end)

	it("7: a clock a year ahead, then corrected; two computers with one key in the same second", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6)
		W().now = W().now + 365 * 86400
		a:write(5) a:logout()
		W().now = W().now - 365 * 86400
		a:write(8)
		eq(E().Seal.CheckShape(seals(a)[1]), true, "a list is never older than what it holds")
		b:pull(a, 0)
		for _, i in ipairs({ 5, 6, 8 }) do eq(bodies(b, i), bodies(a, i)) end
		local c = setmetatable({ person = a.person }, World.PC)
		c:boot(a.file) c:write(7) a:write(7)
		a:pull(c, 0) c:pull(a, 0)
		a:meet() c:meet() a:pull(c, 0) c:pull(a, 0) a:meet() c:meet() a:pull(c, 0) c:pull(a, 0)
		for _, pc in ipairs({ a, c }) do for _, s in ipairs(seals(pc)) do eq(E().Seal.CheckShape(s), true) end end
		eq(bodies(a, 7), bodies(c, 7))
	end)

	it("8: replaced data do not come back through somebody who saw only half", function()
		local P = world(4)
		local a, b, c, d = P[1], P[2], P[3], P[4]
		a:write(6) b:pull(a, 0)
		later() b:write(6)
		for _, seal in ipairs(seals(b)) do c.ledger:AddSeal(seal) end           -- c never saw a's list
		for leaf, rev in pairs(b.ledger.revs) do if rev.w == b.key.writer then c.ledger:AddRevision(rev, leaf) end end
		later() c:write(6)
		b:pull(c, 0)
		later() b:write(6)                                                       -- b's own old version leaves its list
		for _, p in ipairs(P) do for _, q in ipairs(P) do if p ~= q then p:pull(q, 0) end end end
		for _, p in ipairs(P) do eq(bodies(p, 6), "4") end
		later() b:write(6, true)
		for _, p in ipairs({ a, c, d }) do p:pull(b, 0) end
		for _, p in ipairs(P) do eq(bodies(p, 6), "deleted") end
	end)
end)

describe("former officers", function()
	local function all(P) for _ = 1, 2 do for _, x in ipairs(P) do for _, y in ipairs(P) do if x ~= y then x:pull(y, 0) end end x:confirm() x:endorse() end end end

	it("9: an empty list signed before anybody confirmed destroys nothing", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		b:write(2) b:write(4) later() all(P)
		W().officers.p1 = nil
		local pages = {}
		for leaf, rev in pairs(b.ledger.revs) do if rev.s == "handbook" then pages[#pages + 1] = leaf end end
		eq(#pages, 2)
		for _, leaf in ipairs(pages) do b.writer:LeaveOut(leaf, 2) end
		later() World.sealAll(b.writer)
		a:pull(b, 0) c:pull(b, 0)
		a:endorse() c:endorse()
		all({ a, c })
		eq(bodies(a, 2), "1") eq(bodies(a, 4), "2") eq(bodies(c, 2), "1")
	end)

	it("9: an officer back after a long time confirms what is good; one unknown answer takes nothing back", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		b:write(2) all(P)
		a:logout() later(500) a:boot(a.file)
		W().officers.p1 = nil
		a:endorse()
		for _, p in ipairs({ c }) do p:pull(a, 0) end
		eq(bodies(a, 2), "1") eq(bodies(c, 2), "1")
		W().untold = { [World.guidOf("p1")] = true }
		for _ = 1, 3 do a:endorse() c:endorse() end
		W().untold = nil
		eq(bodies(a, 2), "1")
	end)

	it("12: the confirmations come to rest", function()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		b:write(2) later() all(P) c:write(2) later() all(P)      -- b's page was replaced by c
		W().officers.p1 = nil
		for _ = 1, 3 do all(P) end
		local before = W().endorsed
		for _ = 1, 6 do for _, p in ipairs(P) do p:endorse() end end
		eq(W().endorsed, before)
		eq(bodies(a, 2), "2")
	end)

	it("14: what is only confirmed, with the content away, is said to be missing", function()
		local P = world(4, { real = true, master = "p0" })
		local a, b, c, new = P[1], P[2], P[3], P[4]
		b:write(2) later() all({ a, b, c })
		W().officers.p1 = nil
		a:endorse() c:endorse() a:pull(c, 0)
		new:hear(a) new:hear(b) new:hear(c)
		for _, seal in ipairs(a.ledger:OpenSeals(a.key.writer, 1)) do new.ledger:AddSeal(seal) end
		for leaf, rev in pairs(a.ledger.revs) do if rev.s == "_endorse" then new.ledger:AddRevision(rev, leaf) end end
		eq(select(2, new.ledger:Heads("handbook", "r2")).missing, 1)
		local page = leafOf(a, 2)
		local asked = false
		for leaf in pairs(new.ledger.endorsers) do if leaf == page and not new.ledger.revs[leaf] and new.ledger:EndorsedNow(leaf) then asked = true end end
		eq(asked, true)
	end)
end)

describe("the lists", function()
	it("11: two empty lists of a thief on one day, and a join: the good one is still there", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) b:pull(a, 0)
		local good = seals(a)[1]
		a:logout()
		local file = copyFile(a.file)
		later() a:write(5) b:pull(a, 0)                          -- what the crash loses
		a:boot(file) later() a:write(8)
		b:pull(a, 0)
		a:pull(b, 0) a:meet() b:pull(a, 0)                       -- one list for both
		local joined = seals(a)[1]
		for k = 1, 3 do b.ledger:AddSeal(E().Seal.Sign(a.key, { guild = W().guild, shelf = "page", stamp = joined.t + k, session = joined.n, full = joined.f,
			part = joined.p, floor = joined.o, list = E().Seal.EmptyList() })) end
		eq(bodies(b, 6), "")
		local back = b.keep:Good(a.key.writer, 2, { [E().Seal.Name(joined)] = true }, a.key.pk, W().guild)[1]
		notNil(back) eq(back.t, joined.t) deepEq(back.L.l, joined.L.l)
		notNil((b.keep:Back(a.key.writer, 2, good.t)), "and the one before the crash")
	end)

	it("15: two different lists of one moment: the same on every computer, whichever comes first", function()
		local P = world(3)
		local a, b, m = P[1], P[2], P[3]
		local function rev(i)
			local r, leaf = E().Revision.New({ set = "recipecat", id = "r" .. i, author = World.guidOf("p2"), writer = m.key.writer, stamp = 1000 + i, session = 77, body = { n = i } })
			return r, leaf
		end
		local r5, l5 = rev(5) local r6, l6 = rev(6)
		local one = sign(m, "page", { E().Seal.Entry(r5, l5) }, 5000)
		local two = sign(m, "page", { E().Seal.Entry(r6, l6) }, 5000)
		eq(a.ledger:AddSeal(one), "new") eq(a.ledger:AddSeal(two), "new") eq(b.ledger:AddSeal(two), "new") eq(b.ledger:AddSeal(one), "new")
		for _, p in ipairs({ a, b }) do p.ledger:AddRevision(r5, l5) p.ledger:AddRevision(r6, l6) end
		eq(bodies(a, 5), bodies(b, 5)) eq(bodies(a, 6), bodies(b, 6))
		eq(a.ledger:AddSeal(one), "same")
	end)
end)
