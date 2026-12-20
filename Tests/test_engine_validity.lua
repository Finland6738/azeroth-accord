-- The new sync engine: when a revision is valid (Engine/Ledger.lua, Engine/Writer.lua; M27.3, SPEC-29 §8.3, §8.4).
--
-- T34: random histories of five players, with logouts, crashes, copied computers (the same key twice), old backups put back,
-- lost files, long absences, promotions, demotions and one transfer in five lost; then everybody meets. A JUDGE knows what
-- each computer really saw, which the rules never read, and says whether
--   P1  every computer shows the same;
--   P2  nothing that was replaced or deleted is back;
--   P3  nothing that was there is lost without somebody having replaced it on purpose.
-- Each rule is also switched off, to prove that the judge notices. The scenario is the one of the model of SPEC-29 §8.4
-- (tools/bench/sync_models/validity_model.py), here on the real code. T6, T15 and the limits have tests of their own.
--
-- AZACCORD_HISTORIES=20000 in the environment runs as many as an approval asks for.
local World = include("engine_world.lua")
local PC, world, later, bodies, meet, run, copyFile = World.PC, World.new, World.later, World.bodies, World.meet, World.run, World.copyFile
local function E() return AzerothAccord.Engine end

describe("random histories (T34)", function()
	it("no data lost, nothing replaced comes back, every computer agrees", function()
		Mock.FastCrypto()
		local n = Mock.histories or 300
		local broken, reached, examples = run(n, 1)
		deepEq(broken, {}, examples)
		truthy(reached.joined > 0 and reached.endorsed > 0 and reached.crash > 0 and reached.concurrent > 0 and reached.gap > 0, "the hard cases are reached")
		truthy(reached.most >= 3, "names on one revision: " .. reached.most)
		log(("%d histories: %d joined lists, %d confirmations, %d crashes, %d concurrent, %d gaps, %d names at most"):format(n, reached.joined, reached.endorsed, reached.crash,
			reached.concurrent, reached.gap, reached.most))
	end)

	it("the fast hash of these tests gives the addon's digests", function()
		local real = AzerothAccord.Hash.SHA256
		local digests = {}
		for _, text in ipairs({ "", "abc", ("x"):rep(200), "\0\255" }) do digests[text] = real(text) end
		Mock.FastCrypto()
		for text, d in pairs(digests) do eq(AzerothAccord.Hash.SHA256(text), d) end
	end)

	-- Each rule switched off: the judge must notice, or it would not notice a mistake in the code either.
	local function broken(name, want, off, n, real)
		it("the judge notices: " .. name, function()
			Mock.FastCrypto()
			off(E())
			local got, _, examples = run(n or 30, 1000, nil, real)
			truthy((got[want] or 0) > 0, want .. " never broken; " .. examples)
		end)
	end

	broken("the names cut to two", "P2", function(eng)
		local real = eng.Revision.Names
		eng.Revision.Names = function(leaves)
			local names = real(leaves)
			return names and { names[#names - 1] or names[#names], names[#names - 1] and names[#names] or nil } or nil
		end
	end)
	broken("a deletion mark dropped at the next list", "P2", function(eng) eng.Writer.MarkNeeded = function() return false end end)
	broken("acceptance by memory", "P1", function(eng)
		local real = eng.Ledger.Authorised
		eng.Ledger.Authorised = function(self, leaf, rev)
			self.memory = self.memory or {}
			if real(self, leaf, rev) == true then self.memory[leaf] = true end
			return self.memory[leaf] or false
		end
	end, 30, true)   -- with keys and ranks: there the rights change
	broken("a newer list closes the older one whatever it knows", "P3", function(eng) eng.Seal.Knows = function(_, _, t) return t > 0 end end)
end)

describe("the cases of SPEC-29 §8.3", function()
	-- A stolen key replaces a page; its owner goes on writing, then the key is revoked from the moment of the theft.
	local function stolen()
		local P = world(3, { real = true, master = "p0" })
		local a, b, c = P[1], P[2], P[3]
		local function all() for _ = 1, 2 do for _, x in ipairs(P) do for _, y in ipairs(P) do if x ~= y then x:pull(y, 0) end end x:confirm() end end end
		a:write(2) all()
		later()
		local theft = E().Revision.Stamp(World.state().now)
		later() b:write(2) all()
		eq(bodies(c, 2), "2")
		later() a:write(4) all()                               -- a list of the owner signed after the replacement
		for _, p in ipairs({ a, c }) do
			p.auth:HeardRevocation(b.key.writer, World.guidOf("p1"), theft, b.keep:GoodNames(b.key.writer, theft, b.key.pk, World.state().guild))
			p:revoke(b.key)
		end
		return bodies(a, 2), bodies(c, 2)
	end
	it("what a key replaced is back when the key is revoked: its writer never left it out", function()
		local a, c = stolen()
		eq(a, "1") eq(c, "1")
	end)
	it("with that rule switched off the page would be lost", function()
		local eng = E()
		local real = eng.Writer.Keep
		eng.Writer.Keep = function(self, shelf)
			local out = real(self, shelf)
			for leaf in pairs(out) do
				local rev = self.ledger.revs[leaf]
				for _, r in pairs(rev and self.ledger.revs or {}) do
					for _, name in ipairs(r.r or {}) do if name == eng.Revision.Name(leaf) then out[leaf] = nil end end
				end
			end
			return out
		end
		local a, c = stolen()
		eng.Writer.Keep = real
		eq(a, "") eq(c, "")
	end)

	it("a crash: the computer takes its data back from the others and signs one list with both (T11)", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(5) a:logout()
		later() a:write(6) a:write(7)
		b:pull(a, 0)
		a:boot(a.file)                       -- a crash: yesterday's file, others hold today's list
		eq(bodies(a, 6), "")
		later() a:write(8)
		meet(a, b)
		for i = 5, 8 do truthy(bodies(a, i) ~= "", i) eq(bodies(a, i), bodies(b, i)) end
		eq(#a.ledger:OpenSeals(a.key.writer, 2), 1, "one list again")
	end)

	it("a backup of two years ago brings nothing back (T8)", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) a:write(2) a:logout()
		local backup = a.file
		later() a:write(6, true) a:write(2, true) a:logout()
		b:pull(a, 0)
		later(730)
		a:boot(backup)
		truthy(bodies(a, 6) ~= "", "it is there before anybody is met")
		meet(a, b)
		for _, p in ipairs(P) do
			falsy(bodies(p, 6):find("%d")) falsy(bodies(p, 2):find("%d"))
		end
	end)

	it("a copied computer with the same key, both used: both sets of data stay (T15)", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(5) a:logout()
		local c = setmetatable({ person = a.person }, PC)
		c:boot(a.file)
		truthy(c.writer.session ~= a.writer.session)
		later() a:write(6) later() c:write(8)
		b:pull(a, 0) b:pull(c, 0)
		eq(#b.ledger:OpenSeals(a.key.writer, 2), 2, "two lists that do not know each other")
		for i = 5, 8 do if i ~= 7 then truthy(bodies(b, i) ~= "", i) end end
		meet(a, c)
		meet(a, b) meet(c, b) meet(a, b)
		for i = 5, 8 do if i ~= 7 then eq(bodies(a, i), bodies(b, i)) eq(bodies(c, i), bodies(b, i)) truthy(bodies(c, i) ~= "") end end
		eq(#b.ledger:OpenSeals(a.key.writer, 2), 1)
	end)

	it("a session number that the file knows is drawn again (T15)", function()
		local P = world(1)
		local a = P[1]
		a:write(5) a:logout()
		a:write(6) a:logout()
		local known = a.file.writer.shelves[2].full
		eq(#known, 2)
		local draws = { known[1], known[2], 12345 }
		local w = E().Writer.New(a.ledger, a.key, { shelves = { [2] = { full = known } } }, { now = a.ledger.host.now, random = function() return table.remove(draws, 1) end })
		eq(w.session, 12345)
	end)

	it("a change replaced by somebody without the right: the version before counts again", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(2) b:pull(a, 0)
		local before = bodies(b, 2)
		later() b:write(2)
		a:pull(b, 0)
		truthy(bodies(a, 2) ~= before)
		later()
		a:write(6)                            -- signs a list again: what somebody else replaced is still in it
		World.state().officers.p1 = nil
		eq(bodies(a, 2), before)
		eq(bodies(b, 2), before)
	end)

	it("two officers change the same record: both stay, in every order of arrival, until a third names them (T6)", function()
		for order = 1, 6 do
			local P = world(3)
			local a, b, c = P[1], P[2], P[3]
			a:write(2) b:pull(a, 0) c:pull(a, 0)
			later() a:write(2) b:write(2)
			local pulls = { { a, b, c }, { b, a, c }, { c, a, b }, { c, b, a }, { a, c, b }, { b, c, a } }
			for _, p in ipairs(pulls[order]) do for _, q in ipairs(P) do if p ~= q then p:pull(q, 0) end end end
			for _, p in ipairs(P) do for _, q in ipairs(P) do if p ~= q then p:pull(q, 0) end end end
			for _, p in ipairs(P) do eq(bodies(p, 2), "2 3") end
			later() c:write(2)
			a:pull(c, 0) b:pull(c, 0)
			for _, p in ipairs(P) do eq(bodies(p, 2), "4") end
		end
	end)

	it("what is not listed, or is listed otherwise, does not enter", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(5)
		local leaf, rev = next(a.ledger.revs)
		eq(select(2, b.ledger:AddRevision(rev, leaf)), "unlisted")
		for _, seal in ipairs(a.ledger:OpenSeals(a.key.writer, 2)) do b.ledger:AddSeal(seal) end
		local _, info = b.ledger:Heads("recipecat", "r5")
		eq(info.missing, 1)
		eq(#b.ledger:Missing(a.key.writer, 2), 1)
		b.ledger:Entries(a.key.writer, 2)[leaf].e = 5
		eq(select(2, b.ledger:AddRevision(rev, leaf)), "entry", "the list says another last day")
		b.ledger:Entries(a.key.writer, 2)[leaf].e = rev.e
		eq(b.ledger:AddRevision(rev, leaf), "new") eq(b.ledger:AddRevision(rev, leaf), "same")
		eq(#b.ledger:Missing(a.key.writer, 2), 0)
	end)

	it("at most sixteen open lists of one writer: the next one is not taken, and none is dropped (T24)", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(5) a:logout()
		local file = a.file
		for k = 1, E().Ledger.OPEN_SEALS + 2 do   -- as many crashes that nobody joined
			a:boot(file)
			later() a:write(6)
			for _, seal in ipairs(a.ledger:OpenSeals(a.key.writer, 2)) do
				local want = k <= E().Ledger.OPEN_SEALS and "new" or "full"
				eq(b.ledger:AddSeal(seal), want, k)
			end
		end
		eq(#b.ledger:OpenSeals(a.key.writer, 2), E().Ledger.OPEN_SEALS)
	end)

	it("reads the saved tables back to the same view, in slices", function()
		local P = world(2)
		local a, b = P[1], P[2]
		for i = 1, 8 do a:write(i) end
		b:pull(a, 0) b:write(3) b:write(6)
		a:pull(b, 0)
		local before = {}
		for i = 1, 8 do before[i] = bodies(a, i) end
		a:logout()
		for i = 1, 8 do eq(bodies(a, i), before[i]) end
		local n = 0
		E().Ledger.New(a.ledger.host, copyFile(a.file).ledger):Load(function() n = n + 1 end)
		truthy(n >= 2)
	end)
end)
