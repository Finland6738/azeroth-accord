-- The new sync engine: what a record shows when it has more than one current revision (Engine/Policy.lua; M27.5, SPEC-29 §8.5).
-- T6 (ENG-F6, ENG-F10, ENG-D2, ENG-D5): every order of arrival gives the same view on every client, and no change to a record
-- that officers settle disappears.
local World = include("engine_world.lua")
local world, later = World.new, World.later
local function E() return AzerothAccord.Engine end
local function P() return AzerothAccord.Engine.Policy end
local function view(pc, set, id) return P().View(pc.ledger, set, id) end

local function write(pc, set, id, body, mark)
	World.state().ends = nil
	local leaf, rev = pc.writer:Write(set, id, body, mark)
	truthy(leaf, rev)
	World.state().revs[leaf], World.state().replaced[leaf] = rev, {}
	World.sealAll(pc.writer)
	return leaf
end
local function everybody(P0, order)
	for _, i in ipairs(order or { 1, 2, 3, 4 }) do
		for j = 1, #P0 do if P0[i] and i ~= j then P0[i]:pull(P0[j], 0) end end
	end
	for i = 1, #P0 do for j = 1, #P0 do if i ~= j then P0[i]:pull(P0[j], 0) end end end
end
local ORDERS = { { 1, 2, 3, 4 }, { 4, 3, 2, 1 }, { 2, 4, 1, 3 }, { 3, 1, 4, 2 } }

-- Writes three versions at the same time on three computers, lets everybody meet in each order, and gives the one view.
local function concurrent(set, id, bodies, check, first)
	for _, order in ipairs(ORDERS) do
		local pcs = world(4)
		World.state().officers = { p0 = true, p1 = true, p2 = true, p3 = true }
		if first then write(pcs[4], set, id, first) everybody(pcs) later() end
		for i, b in ipairs(bodies) do World.state().now = World.state().now + 1 write(pcs[i], set, id, b ~= "delete" and b or nil, b == "delete") end
		everybody(pcs, order)
		local one
		for _, pc in ipairs(pcs) do
			local v = view(pc, set, id)
			local text = (v.leaf or "-") .. tostring(v.conflict) .. #v.others
			one = one or text
			eq(text, one, "the same on every computer")
			check(v, pcs)
		end
	end
end

describe("the policies", function()
	it("own: the newest counts, and nobody is asked", function()
		concurrent("quests", "x", { { n = 1 }, { n = 2 }, { n = 3 } }, function(v)
			eq(v.body.n, 3) eq(v.conflict, false) eq(#v.others, 0)
		end)
		concurrent("quests", "x", { { n = 1 }, "delete" }, function(v) isNil(v.body) notNil(v.rev) end, { n = 0 })
	end)

	it("append: the first one counts, whatever comes later or says it replaces it", function()
		concurrent("likes", "x", { { n = 1 }, { n = 2 }, { n = 3 } }, function(v) eq(v.body.n, 1) end, nil)
		concurrent("likes", "x", { { n = 1 }, { n = 2 } }, function(v) eq(v.body.n, 0) eq(v.conflict, false) end, { n = 0 })
	end)

	it("append: the module's own order, and a removal", function()
		P().ORDER.legacy = function(a, b) if a.at ~= b.at then return a.at < b.at end end
		concurrent("legacy", "L:x", { { at = 30 }, { at = 10 }, { at = 20 } }, function(v) eq(v.body.at, 10) end)
		P().ORDER.legacy = nil
		local pcs = world(2)
		write(pcs[1], "motd", "M:1", { n = 1 }) everybody(pcs) later()
		write(pcs[2], "motd", "M:1", nil, true) everybody(pcs)
		isNil(view(pcs[1], "motd", "M:1").body)
	end)

	it("union: the contents are joined, the newest first", function()
		concurrent("recipecat", "171", { { ids = { [5] = true }, v = 1 }, { ids = { [6] = true }, v = 2 }, { ids = { [7] = true } } }, function(v)
			deepEq(v.body, { ids = { [5] = true, [6] = true, [7] = true }, v = 2 })
			eq(v.conflict, false)
		end)
		P().JOIN.recipecat = function(bodies) return { n = #bodies } end
		concurrent("recipecat", "171", { { a = 1 }, { a = 2 } }, function(v) eq(v.body.n, 2) end)
		P().JOIN.recipecat = nil
	end)

	it("steps: the one that went further counts, the newest of the same step; the other stays until it is named", function()
		local rank = { open = 1, approved = 2, done = 3 }
		P().RANK.bankreq = function(body) return rank[body.st] or 0 end
		concurrent("bankreq", "x", { { st = "done", n = 1 }, { st = "approved", n = 2 }, { st = "open", n = 3 } }, function(v)
			eq(v.body.st, "done") eq(#v.others, 2) eq(v.conflict, false)
		end, { st = "open", n = 0 })
		concurrent("bankreq", "x", { { st = "approved", n = 1 }, { st = "approved", n = 2 } }, function(v) eq(v.body.n, 2) end)
		P().RANK.bankreq = nil
	end)

	it("review: all stay, one is shown with a mark, and a third that names them settles it (ENG-D5)", function()
		concurrent("handbook", "P:x", { { text = "a" }, { text = "b" }, { text = "c" } }, function(v)
			eq(v.body.text, "c") eq(v.conflict, true) eq(#v.others, 2)
			eq(E().Revision.Body(v.others[1].rev).text .. E().Revision.Body(v.others[2].rev).text, "ba")
		end, { text = "0" })
		local pcs = world(3)
		write(pcs[1], "handbook", "P:x", { text = "a" }) write(pcs[2], "handbook", "P:x", { text = "b" })
		everybody(pcs)
		eq(view(pcs[3], "handbook", "P:x").conflict, true)
		later()
		write(pcs[3], "handbook", "P:x", { text = "a" })      -- choosing one
		everybody(pcs)
		for _, pc in ipairs(pcs) do local v = view(pc, "handbook", "P:x") eq(v.body.text, "a") eq(v.conflict, false) eq(#v.others, 0) end
		later()
		write(pcs[1], "handbook", "P:x", nil, true)           -- deleting
		everybody(pcs)
		for _, pc in ipairs(pcs) do isNil(view(pc, "handbook", "P:x").body) end
	end)

	it("review: a change beside a deletion shows the change, and asks", function()
		concurrent("onotes", "x", { { text = "kept" }, "delete" }, function(v)
			eq(v.body.text, "kept") eq(v.conflict, true) eq(v.others[1].rev.k, 1)
		end, { text = "0" })
		concurrent("onotes", "x", { "delete", "delete" }, function(v) isNil(v.body) eq(v.conflict, false) end, { text = "0" })
	end)

	it("review: what nobody wrote gives way to a text and to a deletion, and two of them ask nothing", function()
		local plain = view
		view = function(pc, set, id) return P().View(pc.ledger, set, id, nil, nil, function(rev) return (E().Revision.Body(rev) or {}).tpl == true end) end
		concurrent("handbook", "P:x", { "delete", { text = "default", tpl = true } }, function(v) isNil(v.body) notNil(v.mark) eq(v.conflict, false) eq(#v.others, 0) eq(#v.beaten, 1) end, { text = "0" })
		concurrent("handbook", "P:x", { { text = "mine" }, { text = "default", tpl = true } }, function(v) eq(v.body.text, "mine") eq(v.conflict, false) end)
		concurrent("handbook", "P:x", { { text = "a", tpl = true }, { text = "b", tpl = true } }, function(v) eq(v.body.text, "b") eq(v.conflict, false) eq(#v.others, 0) end)
		concurrent("handbook", "P:x", { { text = "a" }, { text = "b" }, { text = "c", tpl = true } }, function(v) eq(v.body.text, "b") eq(v.conflict, true) eq(#v.others, 1) end)
		view = plain
	end)

	it("review: the same text written twice is no conflict", function()
		concurrent("handbook", "P:x", { { text = "a" }, { text = "a" } }, function(v) eq(v.conflict, false) eq(#v.others, 1) end)
	end)

	it("says what it does not know: missing, waiting for a right, refused", function()
		local pcs = world(2)
		write(pcs[1], "handbook", "P:x", { text = "a" })
		local b = pcs[2]
		for _, open in pairs(pcs[1].ledger.seals[pcs[1].key.writer]) do for _, seal in ipairs(open) do b.ledger:AddSeal(seal) end end
		local v = view(b, "handbook", "P:x")
		isNil(v.body) eq(v.missing, 1)
		b:pull(pcs[1], 0)
		local person = World.state().person
		person[pcs[1].key.writer] = nil                       -- nobody told yet whose key it is
		v = view(b, "handbook", "P:x")
		isNil(v.body) eq(v.waiting, 1)
		person[pcs[1].key.writer] = "p4"                      -- a member, not an officer
		v = view(b, "handbook", "P:x")
		isNil(v.body) eq(v.refused, 1)
	end)

	-- Found by the random histories with keys: the computers that did not know the key showed less, and did not say so.
	it("says that it waits for a confirmation whose key nobody knows, with the content here or not (ENG-X5)", function()
		local pcs = world(4)
		local a, b, c, new = pcs[1], pcs[2], pcs[3], pcs[4]
		b:write(2) a:pull(b, 0)
		World.state().officers.p1 = nil
		a:endorse()
		b:pull(a, 0) World.later() b:write(2)                 -- the former officer leaves the good page out: a late one takes its place
		a:pull(b, 0) c:pull(a, 0) c:pull(b, 0)
		local function info(pc) return select(2, pc.ledger:Heads("handbook", "r2")) end
		eq(World.bodies(c, 2), "1") eq(info(c).waiting, 0)
		local person, who = World.state().person, a.key.writer
		person[who] = nil                                     -- nobody told yet whose key confirms it
		new:pull(a, 0) new:pull(b, 0)
		eq(World.bodies(c, 2), "") eq(info(c).waiting, 1, "the content is here")
		eq(World.bodies(new, 2), "") eq(info(new).waiting, 1, "only the confirmation is here") eq(info(new).missing, 0)
		person[who] = "p3"                                    -- a member: worth nothing, and nothing to wait for
		eq(info(c).waiting, 0) eq(info(new).waiting, 0)
		person[who] = "p0"
		eq(World.bodies(c, 2), "1")
		eq(info(new).missing, 1, "to be asked for now")
		new:pull(a, 0)
		eq(World.bodies(new, 2), "1") eq(info(new).waiting, 0)
	end)

	it("does not wait for a confirmation of what somebody with the right replaced", function()
		local pcs = world(3)
		local a, b, c = pcs[1], pcs[2], pcs[3]
		b:write(2) a:pull(b, 0)
		World.state().officers.p1 = nil
		a:endorse()
		b:pull(a, 0) World.later() b:write(2)
		a:pull(b, 0) c:pull(a, 0) c:pull(b, 0)
		World.later() c:write(2)                              -- p2, an officer
		World.state().person[a.key.writer] = nil
		local _, info = c.ledger:Heads("handbook", "r2")
		eq(World.bodies(c, 2), "3") eq(info.waiting, 0)
	end)

	-- p0 has two computers with the same key. A page of p1, an officer no more, was confirmed and then replaced by p2, whose key
	-- the second computer of p0 does not know.
	local function twoComputers()
		local pcs = world(3)
		local a, b, c = pcs[1], pcs[2], pcs[3]
		local a2 = setmetatable({ person = a.person }, World.PC)
		a2:boot(World.snapshot(a))
		b:write(2) a:pull(b, 0) a2:pull(b, 0) c:pull(b, 0)
		local page
		for leaf, rev in pairs(b.ledger.revs) do if rev.s == "handbook" then page = leaf end end
		local host, unknown = a2.ledger.host, { [c.key.writer] = true }
		local officer = host.officer
		host.officer = function(writer) if unknown[writer] then return nil end return officer(writer) end
		return a, a2, c, unknown, function(pc) return pc.ledger:EndorsedNow(page) end
	end

	-- Found by the random histories with keys (seed 202414): one took the confirmation back, the other wrote it again, for ever.
	it("two computers of one key come to rest when only one knows who replaced the confirmed page", function()
		local a, a2, c, unknown, confirmed = twoComputers()
		World.state().officers.p1 = nil
		a:endorse() c:pull(a, 0) a2:pull(a, 0) a:meet() a2:meet()
		World.later() c:write(2)
		local function round()
			World.state().now = World.state().now + 1
			for _, x in ipairs({ a, a2 }) do x:pull(c, 0) x:pull(x == a and a2 or a, 0) x:meet() x:endorse() end
		end
		for _ = 1, 4 do round() end
		local before = World.state().endorsed
		for _ = 1, 6 do round() end
		eq(World.state().endorsed, before, "the confirmations rest")
		eq(confirmed(a), false, "who knows the new version took it back") eq(confirmed(a2), false)
		eq(World.bodies(a, 2), "2")
		-- the second computer hears that the key is a plain member's: the page needs its confirmation again
		unknown[c.key.writer] = nil
		World.state().person[c.key.writer] = "p4"
		a2:endorse()
		eq(confirmed(a2), true) eq(World.bodies(a2, 2), "1")
	end)

	it("a version by a key that nobody knows does not stop the first confirmation of the page that it names", function()
		local _, a2, c, _, confirmed = twoComputers()
		World.later() c:write(2)
		World.state().officers.p1 = nil
		a2:pull(c, 0)
		eq(select(2, a2.ledger:Heads("handbook", "r2")).waiting, 1, "the new version is here, and whose it is is not known")
		a2:endorse()
		eq(confirmed(a2), true)
	end)
end)

describe("every set", function()
	it("shows the same on every computer after random concurrent changes, and review never hides one", function()
		local ids = { handbook = "P:x", onotes = "x", likes = "x", bankreq = "x", recipecat = "1", quests = "x", season = "S:1", legacy = "X:1",
			absence = "Player-1-01:off", santa = "S:1", trials = "T:x" }
		for set, id in pairs(ids) do
			local pcs = world(4)
			World.state().officers = { p0 = true, p1 = true, p2 = true, p3 = true }
			for n = 1, 14 do
				later()
				local pc = pcs[World.random(4)]
				local heads = pc.ledger:Heads(set, id)
				write(pc, set, id, { n = n }, #heads > 0 and heads[1].rev.k ~= 1 and World.random() < .2)
				local a, b = pcs[World.random(4)], pcs[World.random(4)]
				if a ~= b then a:pull(b, .3) end
			end
			everybody(pcs)
			local one = view(pcs[1], set, id)
			for _, pc in ipairs(pcs) do
				local v = view(pc, set, id)
				eq(v.leaf, one.leaf, set) eq(v.conflict, one.conflict, set) eq(#v.others, #one.others, set)
				if E().Sets.Policy(set, id) == "review" then
					local heads = pc.ledger:Heads(set, id)
					eq(#v.others + (v.leaf and 1 or 0), v.leaf and #heads or 0, set)
				end
			end
		end
	end)
end)
