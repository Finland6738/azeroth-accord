-- The small world of the tests of the new sync engine (Tests/test_engine_*.lua): computers with the real code of
-- AzerothAccord/Engine, that meet when a test says so, and the random histories with their judge (SPEC-29 §8.4, T34). A test
-- file loads it with include("engine_world.lua").
local function E() return AzerothAccord.Engine end

local W   -- the world of one history

-- Signs every shelf of a writer that has something new. The addon does it shelf by shelf, in the node's jobs. Returns the seals, and
-- the first reason why one could not be signed.
local function sealAll(self, yield)
	local out, why = {}, nil
	for shelf in ipairs(E().Sets.SHELF) do
		if self:Pending(shelf) then
			local seal, bad = self:Seal(shelf, false, yield)
			out[#out + 1] = seal
			why = why or bad
		end
	end
	return out, why
end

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

local function deep(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = deep(v) end
	return out
end
local function shallow(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end

-- The records: 1-4 are officers' pages, 5-8 records that any member may write, on the shelf `page`; 9-10 officers' records and
-- 11-12 members' on the shelf `now`. The odd ones end.
local RECORDS = 12
local function setOf(i) return i <= 4 and "handbook" or i <= 8 and "recipecat" or i <= 10 and "goals" or "bankreq" end
local function forOfficers(i) return i <= 4 or i == 9 or i == 10 end
local OFFICERS = { handbook = true, goals = true, _endorse = true, ["_endorse!"] = true }

local PC = {}
PC.__index = PC

-- The roster of the game, the same for everybody: every person is in it, with the rank of W.officers. "W.master" is the
-- Guild Master; W.untold[guid] a member whose rank the client does not tell.
local function guidOf(person) return "Player-1-" .. ("%08X"):format(tonumber(person:match("%d+"))) end
local ROSTER = {}
function ROSTER:Member(guid)
	local person = "p" .. tonumber(guid:sub(-8), 16)
	if W.untold and W.untold[guid] then return "unknown" end
	if W.left and W.left[person] then return "gone" end
	return W.officers[person] and "officer" or "member"
end
function ROSTER:Rank(guid) return W.master and guid == guidOf(W.master) and 0 or 3 end

local function newKey(person)
	W.keys = W.keys + 1
	local pk = AzerothAccord.Ed25519.PublicKey(person .. W.keys)
	local key = { pk = pk, seed = person .. W.keys, writer = E().Revision.Writer(pk) }
	W.person[key.writer] = person
	W.pks[key.writer] = pk
	return key
end

-- What a logout leaves on disk. Lists and revisions never change once made: only the tables that hold them are copied.
local function snapshot(pc)
	local s, w = pc.ledger.saved, pc.writer.saved
	local seals = {}
	for writer, shelves in pairs(s.seals) do seals[writer] = shallow(shelves) end
	return { key = pc.key, writers = pc.auth and deep(pc.auth.writers) or nil, keep = deep(pc.keep.saved), ledger = { seals = seals, revs = shallow(s.revs) },
		writer = deep(w), saw = shallow(pc.saw) }
end
local function copyFile(f)
	local seals = {}
	for writer, shelves in pairs(f.ledger.seals) do seals[writer] = shallow(shelves) end
	return { key = f.key, writers = deep(f.writers), keep = deep(f.keep), ledger = { seals = seals, revs = shallow(f.ledger.revs) }, saw = shallow(f.saw), writer = deep(f.writer) }
end

function PC:boot(file)
	file = copyFile(file)
	self.key, self.saw = file.key, file.saw
	local person = self.person
	local host = {
		now = function() return W.now end,
		officer = function(writer) local p = W.person[writer] if not p then return nil end return W.officers[p] == true end,
		random = function(n) return random(0, n - 1) end,
		author = function() return guidOf(person) end,
		officersOnly = function(set) return OFFICERS[set] == true end,
		standing = function(rev) return OFFICERS[rev.s] == true end,
		ends = function() return W.ends end,
		guild = W.guild,
	}
	host.rights = function(rev) if OFFICERS[rev.s] then return host.officer(rev.w) end return true end
	if W.real then   -- the keys and the rights of Engine/Authority.lua, in place of the world's perfect knowledge
		local auth = E().Authority.New({ roster = ROSTER, today = function() return E().Revision.Day(W.now) end,
			sameAccount = function(a, b) return a == b end }, file.writers)
		self.auth = auth
		auth:Heard(file.key.writer, file.key.pk, guidOf(person))
		host.officer = function(writer, guid) return auth:Officer(writer, guid) end
		host.rights = function(rev) return auth:Rights(rev) end
		host.officersOnly = function(set, id) return E().Sets.Standing(set, id) end
		host.standing = function(rev) return auth:Standing(rev) end
		host.limit = function(writer) return auth:RevokedAt(writer) end
		host.content = function(leaf, rev, there) auth:Said(leaf, rev, there) end
		host.plausible = function(writer, set) return auth:Plausible(writer, set) end
	end
	host.took = function(leaf, _, writer) if self.writer then self.writer:Took(leaf, writer) end end
	host.closed = function(old, new) self.keep:Closed(old, new) end
	self.ledger = E().Ledger.New(host, file.ledger)
	if self.auth then self.auth:Attach(self.ledger) end
	self.ledger:Load()
	self.writer = E().Writer.New(self.ledger, file.key, file.writer, host)
	self.keep = E().Retention.New(self.ledger, file.keep, self.writer)
	self.writer:JudgeAll()
end

local function newPC(person)
	local pc = setmetatable({ person = person }, PC)
	pc:boot({ key = newKey(person), ledger = { seals = {}, revs = {} }, writer = {}, saw = {} })
	pc.file = snapshot(pc)
	return pc
end

-- A sweep, as the addon makes one each day while its guild is confirmed; what the writer gave up leaves the list.
function PC:sweep(yield)
	local out = self.keep:Sweep(yield)
	sealAll(self.writer)
	return out
end

function PC:logout()
	self.writer:Logout()
	self.file = snapshot(self)
	self:boot(self.file)
end

-- { [id] = heads }
function PC:view()
	local out = {}
	for i = 1, RECORDS do
		local heads = self.ledger:Heads(setOf(i), "r" .. i)
		if #heads > 0 then out[i] = heads end
	end
	return out
end

function PC:write(i, mark, unsigned)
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
	if not unsigned then sealAll(self.writer) end
end

function PC:pull(other, lost)
	if self.auth then
		self:hear(other)
		for writer, w in pairs(other.auth.writers) do self.auth:Know(writer, E().Bytes.FromText(w.pk)) end
	end
	for writer, shelves in pairs(other.ledger.seals) do
		for _, open in pairs(shelves) do
			for _, seal in ipairs(open) do
				if random() >= lost then   -- each list comes or not on its own: one shelf today, the other tomorrow
					if W.verify then
						local pk = W.pks[writer]
						eq(E().Seal.Verify(deep(seal), pk, W.guild), true, "a list that the others would refuse")
					end
					self.ledger:AddSeal(seal)
				end
			end
		end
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

-- The other computer is online too: its character announces its key. `first`: only then is it first hand.
function PC:hear(other) if self.auth then self.auth:Heard(other.key.writer, other.key.pk, guidOf(other.person)) end end

-- A key was revoked: the lists that are not good go, the good ones that were closed come back. Returns how many went.
function PC:revoke(key)
	return self.ledger:Revoke(key.writer, function(writer, shelf)
		return self.keep:Good(writer, shelf, select(2, self.auth:RevokedAt(writer)), key.pk, W.guild)
	end)
end

-- An officer's client confirms the keys it heard.
function PC:confirm()
	if not self.auth or self.auth:Officer(self.key.writer, guidOf(self.person)) ~= true then return end
	local todo = self.auth:ToConfirm(self.key.writer)
	for _, c in ipairs(todo) do self.writer:Write("_bind", c.writer .. ":" .. c.guid .. ":" .. self.key.writer, { k = "x" }) end
	if #todo > 0 then sealAll(self.writer) end
end

function PC:meet() for shelf = 1, 3 do if self.writer:Meet(shelf) then W.joined = W.joined + 1 end end end
function PC:endorse() if self.writer:Endorse() then W.endorsed = W.endorsed + 1 sealAll(self.writer) end end

local DAY = 86400
-- Every leaf that a list here names: { [leaf] = true }.
local function claims(ledger)
	local out = {}
	for _, shelves in pairs(ledger.by) do for _, entries in pairs(shelves) do for leaf in pairs(entries) do out[leaf] = true end end end
	return out
end
local function history(seed, steps, real)
	seedWith(seed)
	W = { now = 1800000000, keys = 0, person = {}, officers = { p0 = true, p1 = true, p2 = true }, revs = {}, replaced = {}, n = 0,
		pks = {}, verify = true, guild = E().Seal.Guild("Realm/Guild"), joined = 0, endorsed = 0, most = 0, gap = 0, crash = 0, concurrent = 0, real = real, waiting = 0 }
	local P, away, old, copies = {}, {}, {}, 0
	for i = 0, 4 do P[#P + 1] = newPC("p" .. i) end
	for _ = 1, steps do
		W.now = W.now + random(1, 4) * DAY / 4
		local a, e = P[random(#P)], random()
		if e < .33 then
			local i = random(RECORDS)
			if not forOfficers(i) or W.officers[a.person] then
				local heads = a.ledger:Heads(setOf(i), "r" .. i)
				local value = #heads > 0
				for _, h in ipairs(heads) do if h.rev.k == 1 then value = false end end
				a:write(i, value and random() < .3, random() < .2)   -- one in five is not signed yet when the next thing happens
			end
		elseif e < .66 then
			local b = P[random(#P)]
			if a ~= b and not away[a] and not away[b] then
				a:pull(b, .2) b:pull(a, .2)
				a:meet() b:meet()
				a:confirm() b:confirm()
				a:endorse() b:endorse()
			end
		elseif e < .80 then
			a:sweep()
			a:logout()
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
			a.key, a.ledger, a.writer, a.saw, a.file, a.keep, a.auth = c.key, c.ledger, c.writer, c.saw, c.file, c.keep, c.auth
			a.ledger.host.closed = function(x, y) a.keep:Closed(x, y) end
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
	for _, p in ipairs(P) do sealAll(p.writer) end
	for _ = 1, 10 do
		for _, a in ipairs(P) do
			for _, b in ipairs(P) do if a ~= b then a:pull(b, 0) end end
			W.now = W.now + 1
			a:confirm() a:endorse() a:meet()
		end
	end
	for round = 1, 4 do
		for _, a in ipairs(P) do
			local before = W.endorsed
			a:endorse()
			if round == 4 and W.endorsed ~= before then W.restless = true end   -- they must come to rest
		end
		for _, a in ipairs(P) do for _, b in ipairs(P) do if a ~= b then a:pull(b, 0) end end end
	end
	local bad = {}
	W.P = P
	-- a key that only some heard, with no officer who did (ENG-X5): those who do not know wait, and say so
	local waits = {}
	for i = 1, RECORDS do
		for _, p in ipairs(P) do
			local _, info = p.ledger:Heads(setOf(i), "r" .. i)
			if info.waiting > 0 then waits[i] = true end
		end
		if waits[i] then W.waiting = W.waiting + 1 end
	end
	local function text(view)
		local out = {}
		for i = 1, RECORDS do for _, h in ipairs(not waits[i] and view[i] or {}) do out[#out + 1] = i .. h.leaf end end
		return table.concat(out, " ")
	end
	if W.restless then bad[#bad + 1] = "P4 the confirmations never end" end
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
	for leaf in pairs(claims(L)) do if W.revs[leaf] and not content[leaf] then gone[#gone + 1] = leaf end end
	if #gone > 0 then W.gap = 1 end
	for leaf in pairs(shown) do
		local beside = false
		for _, g in ipairs(gone) do if W.replaced[g][leaf] then beside = true end end
		if not beside and not waits[tonumber(W.revs[leaf].i:sub(2))] then
			for g in pairs(saw) do
				if W.replaced[g][leaf] and content[g] and good(g) then bad[#bad + 1] = "P2 " .. W.revs[leaf].i .. " is back" break end
			end
		end
	end
	for leaf in pairs(held) do
		if not shown[leaf] and W.revs[leaf].k ~= 1 and good(leaf) and not waits[tonumber(W.revs[leaf].i:sub(2))] then
			local why = false
			for g, r in pairs(W.replaced) do if r[leaf] and good(g) then why = true break end end
			if not why then bad[#bad + 1] = "P3 " .. W.revs[leaf].i .. " is lost" end
		end
	end
	return bad, W
end

-- Runs `n` histories from `seed`; returns how many break each property, and what they reached.
local function run(n, seed, steps, real)
	local broken, reached = {}, { joined = 0, endorsed = 0, most = 0, gap = 0, crash = 0, concurrent = 0, waiting = 0 }
	local examples = {}
	for s = seed, seed + n - 1 do
		local bad, w = history(s, steps or 160, real)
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

-- Two or three computers that meet when the test says so.
local function world(n, over)
	Mock.FastCrypto()
	seedWith(99)
	W = { now = 1800000000, keys = 0, person = {}, officers = { p0 = true, p1 = true, p2 = true }, revs = {}, replaced = {}, n = 0,
		pks = {}, guild = E().Seal.Guild("Realm/Guild"), joined = 0, endorsed = 0, most = 0 }
	for k, v in pairs(over or {}) do W[k] = v end
	local P = {}
	for i = 1, n do P[i] = newPC("p" .. i - 1) end
	return P
end
local function later(days) W.now = W.now + (days or 1) * DAY end
local function bodies(pc, i)
	local out = {}
	for _, h in ipairs((pc.ledger:Heads(setOf(i), "r" .. i))) do out[#out + 1] = h.rev.k == 1 and "deleted" or E().Revision.Body(h.rev).n end
	table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
	return table.concat(out, " ")
end
local function meet(a, b) a:pull(b, 0) b:pull(a, 0) a:meet() W.now = W.now + 1 b:meet() a:pull(b, 0) b:pull(a, 0) end


return { PC = PC, new = world, later = later, bodies = bodies, meet = meet, claims = claims, run = run, sealAll = sealAll, copyFile = copyFile, snapshot = snapshot, setOf = setOf,
	random = random, guidOf = guidOf, state = function() return W end }
