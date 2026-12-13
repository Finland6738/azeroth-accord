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
local function E() return AzerothAccord.Engine end

local W   -- the world of one history

-- The client has no math.randomseed, and neither has the mock: a generator of our own, so that a history can be run again.
local state = 1
local function seedWith(n) state = n * 7919 % 2147483646 + 1 end
local function random(a, b)
	state = state * 16807 % 2147483647
	local x = (state - 1) / 2147483646
	if not a then return x end
	if not b then a, b = 1, a end
	return a + math.floor(x * (b - a + 1))
end

local function shallow(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end

-- The records: 1-4 are officers' pages, 5-8 records that any member may write; the odd ones end.
local function setOf(i) return i <= 4 and "handbook" or "recipecat" end
local OFFICERS = { handbook = true, _endorse = true, ["_endorse!"] = true }

local PC = {}
PC.__index = PC

local function newKey(person)
	W.keys = W.keys + 1
	local pk = AzerothAccord.Ed25519.PublicKey(person .. W.keys)
	local key = { pk = pk, seed = person .. W.keys, writer = E().Revision.Writer(pk) }
	W.person[key.writer] = person
	return key
end

-- What a logout leaves on disk. Lists and revisions never change once made: only the tables that hold them are copied.
local function snapshot(pc)
	local s, w = pc.ledger.saved, pc.writer.saved
	local seals = {}
	for writer, shelves in pairs(s.seals) do seals[writer] = shallow(shelves) end
	local past = {}
	for k, v in pairs(w.past) do past[k] = v end
	return { key = pc.key, ledger = { seals = seals, revs = shallow(s.revs) },
		writer = { last = w.last, full = w.full, part = shallow(w.part), good = shallow(w.good), past = past, at = w.at }, saw = shallow(pc.saw) }
end
local function copyFile(f)
	local seals = {}
	for writer, shelves in pairs(f.ledger.seals) do seals[writer] = shallow(shelves) end
	return { key = f.key, ledger = { seals = seals, revs = shallow(f.ledger.revs) }, saw = shallow(f.saw),
		writer = { last = f.writer.last, full = f.writer.full, part = shallow(f.writer.part), good = shallow(f.writer.good),
			past = shallow(f.writer.past), at = f.writer.at } }
end

function PC:boot(file)
	file = copyFile(file)
	self.key, self.saw = file.key, file.saw
	local person = self.person
	local host = {
		now = function() return W.now end,
		officer = function(writer) local p = W.person[writer] if not p then return nil end return W.officers[p] == true end,
		random = function(n) return random(0, n - 1) end,
		author = function() return "Player-1-" .. ("%08X"):format(tonumber(person:match("%d+"))) end,
		officersOnly = function(set) return OFFICERS[set] == true end,
		ends = function() return W.ends end,
		guild = W.guild,
	}
	host.rights = function(rev) if OFFICERS[rev.s] then return host.officer(rev.w) end return true end
	self.ledger = E().Ledger.New(host, file.ledger)
	self.ledger:Load()
	self.writer = E().Writer.New(self.ledger, file.key, file.writer, host)
end

local function newPC(person)
	local pc = setmetatable({ person = person }, PC)
	pc:boot({ key = newKey(person), ledger = { seals = {}, revs = {} }, writer = { full = {}, part = {}, good = {}, past = {} }, saw = {} })
	pc.file = snapshot(pc)
	return pc
end

function PC:logout()
	self.writer:Logout()
	self.file = snapshot(self)
	self:boot(self.file)
end

-- { [id] = heads }
function PC:view()
	local out = {}
	for i = 1, 8 do
		local heads = self.ledger:Heads(setOf(i), "r" .. i)
		if #heads > 0 then out[i] = heads end
	end
	return out
end

function PC:write(i, mark)
	local heads = self.ledger:Heads(setOf(i), "r" .. i)
	local replaced = {}
	for _, h in ipairs(heads) do
		replaced[h.leaf] = true
		for leaf in pairs(W.replaced[h.leaf]) do replaced[leaf] = true end
		W.most = math.max(W.most, #(h.rev.r or {}))
	end
	W.ends = i % 2 == 1 and E().Revision.Day(W.now) + random(30, 150) or nil
	W.n = W.n + 1
	local leaf, rev = self.writer:Write(setOf(i), "r" .. i, { n = W.n }, mark)
	truthy(leaf, rev)
	W.revs[leaf], W.replaced[leaf] = rev, replaced
	self.saw[leaf] = true
	self.writer:SealAll()
end

function PC:pull(other, lost)
	for _, shelves in pairs(other.ledger.seals) do
		for _, open in pairs(shelves) do for _, seal in ipairs(open) do self.ledger:AddSeal(seal) end end
	end
	for pass = 1, 2 do   -- the endorsements first: they make others listed
		for leaf, rev in pairs(other.ledger.revs) do
			if (rev.s:sub(1, 1) == "_") == (pass == 1) and not self.ledger.revs[leaf] and self.ledger:IsListed(leaf, rev) and random() >= lost then
				if self.ledger:AddRevision(rev, leaf) then self.writer:Judge(leaf, rev) end
			end
		end
	end
	for leaf in pairs(other.saw) do   -- whoever receives a list knows that something replaced the old one
		for mine in pairs(self.ledger.revs) do
			local r = W.replaced[mine]
			if r and r[leaf] then self.saw[leaf] = true break end
		end
	end
	for leaf in pairs(self.ledger.revs) do if W.revs[leaf] then self.saw[leaf] = true end end
end

function PC:meet() for shelf = 1, 3 do if self.writer:Meet(shelf) then W.joined = W.joined + 1 end end end
function PC:endorse() if self.writer:Endorse() then W.endorsed = W.endorsed + 1 self.writer:SealAll() end end

local DAY = 86400
local function history(seed, steps)
	seedWith(seed)
	W = { now = 1800000000, keys = 0, person = {}, officers = { p0 = true, p1 = true, p2 = true }, revs = {}, replaced = {}, n = 0,
		guild = E().Seal.Guild("Realm/Guild"), joined = 0, endorsed = 0, most = 0, gap = 0, crash = 0, concurrent = 0 }
	local P, away, old, copies = {}, {}, {}, 0
	for i = 0, 4 do P[#P + 1] = newPC("p" .. i) end
	for _ = 1, steps do
		W.now = W.now + random(1, 4) * DAY / 4
		local a, e = P[random(#P)], random()
		if e < .33 then
			local i = random(8)
			if i > 4 or W.officers[a.person] then
				local heads = a.ledger:Heads(setOf(i), "r" .. i)
				local value = #heads > 0
				for _, h in ipairs(heads) do if h.rev.k == 1 then value = false end end
				a:write(i, value and random() < .3)
			end
		elseif e < .66 then
			local b = P[random(#P)]
			if a ~= b and not away[a] and not away[b] then
				a:pull(b, .2) b:pull(a, .2)
				a:meet() W.now = W.now + 1 b:meet()
				a:endorse() b:endorse()
			end
		elseif e < .80 then a:logout()
		elseif e < .85 then a:boot(a.file) W.crash = W.crash + 1
		elseif e < .87 then old[a] = old[a] or a.file
		elseif e < .89 and old[a] then a:boot(old[a])
		elseif e < .905 and copies < 2 then
			local c = setmetatable({ person = a.person }, PC)
			c:boot(a.file)
			c.file = a.file
			P[#P + 1] = c
			copies = copies + 1
		elseif e < .915 then
			local c = newPC(a.person)
			a.key, a.ledger, a.writer, a.saw, a.file = c.key, c.ledger, c.writer, c.saw, c.file
		elseif e < .95 then away[a] = not away[a] or nil
		elseif e < .97 then
			local n = 0
			for _ in pairs(W.officers) do n = n + 1 end
			if not W.officers[a.person] then W.officers[a.person] = true elseif n > 1 then W.officers[a.person] = nil end
		end
	end
	-- what the judge needs to know before everybody meets
	local saw, held, content = {}, {}, {}
	for _, p in ipairs(P) do
		for leaf in pairs(p.saw) do saw[leaf] = true end
		for leaf, rev in pairs(p.ledger.revs) do
			if W.revs[leaf] then
				content[leaf] = true
				if p.ledger:IsListed(leaf, rev) then held[leaf] = true end
			end
		end
	end
	for _ = 1, 10 do
		for _, a in ipairs(P) do
			for _, b in ipairs(P) do if a ~= b then a:pull(b, 0) end end
			W.now = W.now + 1
			a:endorse() a:meet()
		end
	end
	for _ = 1, 4 do
		for _, a in ipairs(P) do a:endorse() end
		for _, a in ipairs(P) do for _, b in ipairs(P) do if a ~= b then a:pull(b, 0) end end end
	end
	local bad = {}
	local function text(view)
		local out = {}
		for i = 1, 8 do for _, h in ipairs(view[i] or {}) do out[#out + 1] = i .. h.leaf end end
		return table.concat(out, " ")
	end
	local first, shown = text(P[1]:view()), {}
	for i = 2, #P do if text(P[i]:view()) ~= first then bad[#bad + 1] = "P1 computers disagree" break end end
	for _, heads in pairs(P[1]:view()) do
		if #heads > 1 then W.concurrent = W.concurrent + 1 end
		for _, h in ipairs(heads) do shown[h.leaf] = true end
	end
	local L, today = P[1].ledger, E().Revision.Day(W.now)
	local function good(leaf)
		local rev = W.revs[leaf]
		return (not rev.e or rev.e >= today) and L:Authorised(leaf, rev) == true
	end
	local gone = {}   -- listed, and nobody has the content: the known gap (ENG-X1)
	for leaf in pairs(L.listed) do if W.revs[leaf] and not content[leaf] then gone[#gone + 1] = leaf end end
	if #gone > 0 then W.gap = 1 end
	for leaf in pairs(shown) do
		local beside = false
		for _, g in ipairs(gone) do if W.replaced[g][leaf] then beside = true end end
		if not beside then
			for g in pairs(saw) do
				if W.replaced[g][leaf] and content[g] and good(g) then bad[#bad + 1] = "P2 " .. W.revs[leaf].i .. " is back" break end
			end
		end
	end
	for leaf in pairs(held) do
		if not shown[leaf] and W.revs[leaf].k ~= 1 and good(leaf) then
			local why = false
			for g, r in pairs(W.replaced) do if r[leaf] and good(g) then why = true break end end
			if not why then bad[#bad + 1] = "P3 " .. W.revs[leaf].i .. " is lost" end
		end
	end
	return bad, W
end

-- Runs `n` histories from `seed`; returns how many break each property, and what they reached.
local function run(n, seed, steps)
	local broken, reached = {}, { joined = 0, endorsed = 0, most = 0, gap = 0, crash = 0, concurrent = 0 }
	local examples = {}
	for s = seed, seed + n - 1 do
		local bad, w = history(s, steps or 160)
		local seen = {}
		for _, b in ipairs(bad) do
			local p = b:sub(1, 2)
			if not seen[p] then seen[p] = true broken[p] = (broken[p] or 0) + 1 end
			examples[#examples + 1] = s .. ": " .. b
		end
		for k in pairs(reached) do reached[k] = k == "most" and math.max(reached[k], w[k]) or reached[k] + w[k] end
	end
	return broken, reached, table.concat(examples, "; ", 1, math.min(#examples, 4))
end

describe("random histories (T34)", function()
	it("no data lost, nothing replaced comes back, every computer agrees", function()
		Mock.FastCrypto()
		local n = Mock.histories or 300
		local broken, reached, examples = run(n, 1)
		deepEq(broken, {}, examples)
		truthy(reached.joined > 0 and reached.endorsed > 0 and reached.crash > 0 and reached.concurrent > 0 and reached.gap > 0, "the hard cases are reached")
		truthy(reached.most >= 3, "names on one revision: " .. reached.most)
	end)

	it("the fast hash of these tests gives the addon's digests", function()
		local real = AzerothAccord.Hash.SHA256
		local digests = {}
		for _, text in ipairs({ "", "abc", ("x"):rep(200), "\0\255" }) do digests[text] = real(text) end
		Mock.FastCrypto()
		for text, d in pairs(digests) do eq(AzerothAccord.Hash.SHA256(text), d) end
	end)

	-- Each rule switched off: the judge must notice, or it would not notice a mistake in the code either.
	local function broken(name, want, off, n)
		it("the judge notices: " .. name, function()
			Mock.FastCrypto()
			off(E())
			local got, _, examples = run(n or 30, 1000)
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
	end)
	broken("a newer list closes the older one whatever it knows", "P3", function(eng) eng.Seal.Knows = function(_, _, t) return t > 0 end end)
	broken("a writer leaves out what somebody else replaced", "P3", function(eng)
		local real = eng.Writer.Keep
		eng.Writer.Keep = function(self, shelf)
			local out = real(self, shelf)
			for leaf in pairs(out) do
				local rev = self.ledger.revs[leaf]
				if rev then
					local e = self.ledger.listed[leaf]
					for other in pairs(self.ledger.at[e.s][e.g]) do
						local r = self.ledger.revs[other]
						for _, name in ipairs(r and r.r or {}) do if name == eng.Revision.Name(leaf) then out[leaf] = nil end end
					end
				end
			end
			return out
		end
	end, 120)
end)

-- Two or three computers that meet when the test says so.
local function world(n, over)
	Mock.FastCrypto()
	seedWith(99)
	W = { now = 1800000000, keys = 0, person = {}, officers = { p0 = true, p1 = true, p2 = true }, revs = {}, replaced = {}, n = 0,
		guild = E().Seal.Guild("Realm/Guild"), joined = 0, endorsed = 0, most = 0 }
	for k, v in pairs(over or {}) do W[k] = v end
	local P = {}
	for i = 1, n do P[i] = newPC("p" .. i - 1) end
	return P
end
local function later(days) W.now = W.now + (days or 1) * DAY end
local function bodies(pc, i)
	local out = {}
	for _, h in ipairs((pc.ledger:Heads(setOf(i), "r" .. i))) do out[#out + 1] = h.rev.k == 1 and "deleted" or h.rev.b.n end
	table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
	return table.concat(out, " ")
end
local function meet(a, b) a:pull(b, 0) b:pull(a, 0) a:meet() W.now = W.now + 1 b:meet() a:pull(b, 0) b:pull(a, 0) end

describe("the cases of SPEC-29 §8.3", function()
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
		local known = a.file.writer.full
		eq(#known, 2)
		local draws = { known[1], known[2], 12345 }
		local w = E().Writer.New(a.ledger, a.key, { full = known }, { now = a.ledger.host.now, random = function() return table.remove(draws, 1) end })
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
		W.officers.p1 = nil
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
		b.ledger.listed[leaf].e = 5
		eq(select(2, b.ledger:AddRevision(rev, leaf)), "entry", "the list says another last day")
		b.ledger.listed[leaf].e = rev.e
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
