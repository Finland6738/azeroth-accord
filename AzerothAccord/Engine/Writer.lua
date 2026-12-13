-- Engine/Writer: what this computer writes and signs (M27.3, SPEC-29 §8.1-§8.4). Lua 5.1. The engine is off.
--
--   Write     makes a revision that names the ones it replaces; it is valid here at once, before it is signed
--   Seal      signs one list for all the changes of a shelf (some seconds later: M30 sets the moment)
--   Meet      after a list of this same key came in that this computer's sessions do not know (a crash, a copied computer, an
--             old backup): takes its sessions in, and signs one list for all of them
--   Endorse   an officer's client confirms the good changes of former officers
--
-- Who signs (SPEC-29 §8.3): a writer leaves out of the list only what THEY replaced or ended. A revision replaced by somebody
-- else stays listed, so that if the other's change turns out not to be allowed the earlier version is still there.
--
-- Sessions. Every run of the game has a number. A seal says which sessions of its writer it knows: the whole ones, whose final
-- file this computer loaded, and those it only met through others, up to a moment. A number that the file knows is drawn again.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Writer = {}
Writer.__index = Writer
ns.Engine.Writer, ns.modules = Writer, ns.modules or {}
ns.modules.EngineWriter = Writer

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local max = math.max
local sort = table.sort
local Sets, Revision, Seal, Ledger = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Ledger

local ENDORSE_SETS = { _endorse = true, ["_endorse!"] = true }

Writer.NAMES_DAYS = 90     -- in the officers' sets a name stays this long after no list names its revision any more ...
Writer.NAMES_OLD = 50      -- ... the newest of them at most: they only guard from an officer's confirmation from an old file

-- `key`: { pk, seed, writer }. `saved`: { last = stamp, full = { sessions known whole }, part = { [session] = stamp }, good =
-- { [leaf] = day }, past = { [set .. tag] = { [name] = stamp } } }, as the last logout left it. host, beside the ledger's
-- functions: random(n) a whole number below n, author() the GUID that acts, officersOnly(set, id) true for a record that
-- only officers write, ends(set, id, body, day) the last day of a new value or nil.
function Writer.New(ledger, key, saved, host)
	saved = saved or {}
	local self = setmetatable({ ledger = ledger, key = key, saved = saved, host = host or ledger.host, fresh = {} }, Writer)
	saved.full, saved.part, saved.good, saved.past = saved.full or {}, saved.part or {}, saved.good or {}, saved.past or {}
	saved.last = saved.last or 0
	-- a file from long ago confirms nothing by itself: what it remembers as good may have been replaced since
	if saved.at and self.host.now() - saved.at > Writer.NAMES_DAYS * 86400 then saved.good = {} end
	repeat self.session = self.host.random(Revision.MAX_SESSION + 1) until not self:Knows(self.session)
	self.sealed = false
	return self
end

function Writer:Knows(session)
	if self.saved.part[session] then return true end
	for _, s in ipairs(self.saved.full) do if s == session then return true end end
	for _, shelf in pairs(self.ledger.seals[self.key.writer] or {}) do
		for _, seal in ipairs(shelf) do if Seal.Knows(seal, session, 0) then return true end end
	end
	return false
end

-- What the next login must find: to be called at logout, on the tables that are saved.
function Writer:Logout()
	if self.sealed then self.saved.full = Seal.AddSession(self.saved.full, self.session) end
	self.saved.part[self.session] = nil
	self.saved.at = self.host.now()
end

function Writer:Stamp()
	local t = max(Revision.Stamp(self.host.now()), self.saved.last + 1)
	self.saved.last = t
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
-- The names a new revision of this record carries: the current ones, and those they name that some list still holds. In the
-- officers' sets also those that no list holds any more, for a while. nil and "names" when they are too many.
local function namesFor(self, set, id, heads)
	local ledger, leaves, still = self.ledger, {}, {}
	local tag = Revision.Tag(set, id)
	for leaf in pairs(ledger.at[set] and ledger.at[set][tag] or {}) do still[Revision.Name(leaf)] = true end
	local names, old = {}, {}
	for _, h in ipairs(heads) do
		leaves[#leaves + 1] = h.leaf
		names[Revision.Name(h.leaf)] = true
	end
	local guarded = self.host.officersOnly(set, id)
	local past = guarded and self.saved.past[set .. ":" .. tag] or {}
	local oldest = self.saved.last - Writer.NAMES_DAYS * 86400 * Revision.TICKS
	for _, h in ipairs(heads) do
		for _, name in ipairs(h.rev.r or {}) do
			if not names[name] then
				names[name] = true
				if still[name] then leaves[#leaves + 1] = name
				elseif guarded then
					local t = past[name] or h.rev.t - 1
					if t >= oldest then old[#old + 1] = { name = name, t = t } end
				end
			end
		end
	end
	sort(old, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end)
	for i = 1, math.min(#old, Writer.NAMES_OLD) do leaves[#leaves + 1] = old[i].name end
	if guarded then   -- when was each of them written: for the next one who writes here
		local keep = {}
		for _, h in ipairs(heads) do keep[Revision.Name(h.leaf)] = h.rev.t end
		for i = 1, math.min(#old, Writer.NAMES_OLD) do keep[old[i].name] = old[i].t end
		self.saved.past[set .. ":" .. tag] = keep
	end
	return leaves
end

-- The last day of a revision that replaces others: never before theirs, or the old ones would come back (SPEC-29 §8.6).
local function endFor(self, set, id, heads, own, mark)
	local last = mark and 0 or own
	if not last then return nil end
	local function count(e)
		if not last then return end
		if not e then last = nil elseif e > last then last = e end
	end
	local named = {}
	for _, h in ipairs(heads) do
		count(h.rev.e)
		for _, name in ipairs(h.rev.r or {}) do named[name] = true end
	end
	local at = self.ledger.at[set]
	for leaf in pairs(at and at[Revision.Tag(set, id)] or {}) do   -- only named: its entry tells the day
		local e = self.ledger.listed[leaf]
		if e and named[Revision.Name(leaf)] then count(e.e) end
	end
	return last ~= 0 and last or nil
end

-- Writes a value, or with `mark` the deletion of a record. Returns the leaf and the revision, or nil and a reason. The new
-- revision is listed at once, here only; Seal signs it.
function Writer:Write(set, id, body, mark, yield)
	local ledger = self.ledger
	local heads = ledger:Heads(set, id)
	if mark and #heads == 0 then return nil, "nothing" end
	local leaves = namesFor(self, set, id, heads)
	local stamp = self:Stamp()
	local day = Revision.Day(Revision.Time(stamp))
	local rev, leaf = Revision.New({ set = set, id = id, author = self.host.author(), writer = self.key.writer, stamp = stamp,
		session = self.session, names = leaves, body = body, mark = mark,
		ends = endFor(self, set, id, heads, not mark and self.host.ends(set, id, body, day) or nil, mark) }, yield)
	if not rev then return nil, leaf end
	local shelf = Sets.SHELVES[Sets.Get(set).shelf]
	ledger:Put(leaf, Seal.Entry(rev, leaf), self.key.writer, shelf)
	ledger:AddRevision(rev, leaf)
	local fresh = self.fresh[shelf]
	if not fresh then fresh = {} self.fresh[shelf] = fresh end
	fresh[leaf] = true
	self:Judge(leaf, rev)
	return leaf, rev
end

---------------------------------------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------------------------------------
-- true while a deletion mark is still needed: somebody else's list, or an endorsement, still holds something it names and
-- that has not ended. The officers' marks stay NAMES_DAYS more after they were written.
function Writer:MarkNeeded(rev)
	local ledger, today = self.ledger, self.ledger:Today()
	if self.host.officersOnly(rev.s, rev.i) and (not rev.e or rev.e >= today)
		and self.saved.last - rev.t < Writer.NAMES_DAYS * 86400 * Revision.TICKS then return true end
	local names = {}
	for _, name in ipairs(rev.r) do names[name] = true end
	for leaf in pairs(ledger.at[rev.s] and ledger.at[rev.s][Revision.Tag(rev.s, rev.i)] or {}) do
		if names[Revision.Name(leaf)] then
			local e = ledger.listed[leaf]
			if ledger.endorsers[leaf] or (e and e.w ~= self.key.writer and (not e.e or e.e >= today)) then return true end
		end
	end
	return false
end

-- The entries this computer signs now on a shelf: { [leaf] = entry }.
function Writer:Keep(shelf)
	local ledger, me, today = self.ledger, self.key.writer, self.ledger:Today()
	local own, named = {}, {}
	for leaf, e in pairs(ledger.listed) do
		if e.w == me and e.h == shelf and (not e.e or e.e >= today) then
			own[leaf] = e
			local rev = ledger.revs[leaf]
			for _, name in ipairs(rev and rev.r or {}) do named[name] = true end
		end
	end
	local out, fresh = {}, self.fresh[shelf] or {}
	for leaf, e in pairs(own) do
		local rev = ledger.revs[leaf]
		if not rev then out[leaf] = e          -- known and missing: kept until Engine/Retention.lua gives it up
		elseif not named[Revision.Name(leaf)] and (rev.k ~= 1 or fresh[leaf] or self:MarkNeeded(rev)) then out[leaf] = e end
	end
	return out
end

-- Signs the list of a shelf when it has to change. Returns the new seal, or nil (nothing to sign) and a reason when it failed.
function Writer:Seal(shelf, force, yield)
	local ledger, me = self.ledger, self.key.writer
	local open = ledger:OpenSeals(me, shelf)
	local base = open[1]
	for _, seal in ipairs(open) do if seal.t > base.t then base = seal end end
	local keep = self:Keep(shelf)
	if yield then yield() end
	local list = base and base.L or Seal.EmptyList()
	local add, remove = {}, {}
	local held = Seal.Index(list, yield)
	for leaf, e in pairs(keep) do if not held[leaf] then add[#add + 1] = e end end
	for leaf in pairs(held) do if not keep[leaf] then remove[leaf] = true end end
	if #add == 0 and next(remove) == nil and not force then return nil end
	local new, why = Seal.Edit(list, add, remove, yield)
	if not new then return nil, why end
	local full, part = self:Sessions()
	local seal, bad = Seal.Sign(self.key, { guild = self.host.guild, shelf = Sets.SHELF[shelf], stamp = self:Stamp(), session = self.session,
		full = full, part = part, list = new }, base, yield)
	if not seal then return nil, bad end
	self.fresh[shelf], self.sealed = nil, true
	ledger:AddSeal(seal, yield)
	return seal
end

-- Signs every shelf that has something new. Returns the seals.
function Writer:SealAll(yield)
	local out = {}
	for shelf in pairs(Sets.SHELF) do
		if self.fresh[shelf] then out[#out + 1] = self:Seal(shelf, false, yield) end
	end
	return out
end

-- Leaves a revision that nobody has had for a long time out of the next list (Engine/Retention.lua).
function Writer:GiveUp(leaf)
	local e = self.ledger.listed[leaf]
	if not e or e.w ~= self.key.writer then return end
	self.ledger:Take(leaf)
	self.fresh[e.h] = self.fresh[e.h] or {}
end

-- The sessions that a seal signed now knows: the same tables while nothing changed, so that they are hashed once.
function Writer:Sessions()
	local known = self.known
	if not known then
		known = { full = self.saved.full, part = {} }
		for s, t in pairs(self.saved.part) do known.part[s] = t end
		self.known = known
	end
	return known.full, known.part
end

-- Looks at the open lists of this same key on a shelf. A list of a session that this computer does not know means a crash, a
-- second computer or a backup: what it lists was taken in by the ledger already; here its sessions are learned, and one list
-- is signed for all. Returns the seal, or nil when there was nothing to join.
function Writer:Meet(shelf, yield)
	local open, saved, found = self.ledger:OpenSeals(self.key.writer, shelf), self.saved, {}
	for _, seal in ipairs(open) do
		if seal.n ~= self.session and (saved.part[seal.n] or -1) < seal.t and not Seal.Knows({ n = -1, t = 0, f = saved.full, p = {} }, seal.n, 0) then
			found[#found + 1] = seal
		end
	end
	if #found == 0 then return nil end
	local full, part = saved.full, {}
	for s, t in pairs(saved.part) do part[s] = t end
	for _, seal in ipairs(found) do
		for _, s in ipairs(seal.f) do if s ~= self.session then full = Seal.AddSession(full, s) end end
		for s, t in pairs(seal.p) do part[s] = max(t, part[s] or 0) end
		part[seal.n] = max(seal.t, part[seal.n] or 0)
	end
	for _, s in ipairs(full) do part[s] = nil end
	part[self.session] = nil
	local joined = #open > 1
	-- the list is worked out with the lists that are open now, before one of them closes the others
	saved.full, saved.part, self.known = full, part, nil
	return joined and self:Seal(shelf, true, yield) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Former officers (SPEC-29 §10.4)
---------------------------------------------------------------------------------------------------------------------
-- Remembers a change that was good while its writer was an officer: the only ones that this client confirms later. The
-- callers of M28 wait for a whole roster read after the change came.
function Writer:Judge(leaf, rev)
	if self.host.officersOnly(rev.s, rev.i) and not ENDORSE_SETS[rev.s] and self.ledger:Authorised(leaf, rev) == true then
		self.saved.good[leaf] = self.ledger:Today()
	end
end

-- The leaves that a present officer's client should confirm now: good changes of people who are officers no more, that a list
-- still holds, and that are current or would be lost. What another of them replaced needs nothing.
function Writer:ToEndorse()
	local ledger, want = self.ledger, {}
	for leaf in pairs(self.saved.good) do
		local rev = ledger.revs[leaf]
		if rev and ledger.host.officer(rev.w) == false and ledger:IsListed(leaf, rev) then want[leaf] = rev end
	end
	for leaf in pairs(ledger.endorsers) do
		local rev = ledger.revs[leaf]
		if rev and not want[leaf] and ledger:IsListed(leaf, rev) and ledger:EndorsedNow(leaf) then want[leaf] = rev end
	end
	local out, named = {}, {}
	for leaf, rev in pairs(want) do
		local keep = ledger:Authorised(leaf, rev) ~= true
		for _, h in ipairs(ledger:Heads(rev.s, rev.i)) do if h.leaf == leaf then keep = true end end
		if keep then
			out[leaf] = rev
			for _, name in ipairs(rev.r or {}) do named[name] = true end
		end
	end
	for leaf in pairs(out) do if named[Revision.Name(leaf)] then out[leaf] = nil end end
	return out
end

-- Writes the endorsements that are missing and takes out those that are not needed any more. Returns true when a list changed.
function Writer:Endorse(yield)
	local ledger, me = self.ledger, self.key.writer
	if self.host.officer(me) ~= true then return false end
	local want, changed = self:ToEndorse(), false
	local mine = {}
	for leaf, e in pairs(ledger.listed) do
		local rev = e.w == me and ENDORSE_SETS[e.s] and ledger.revs[leaf]
		if rev then mine[rev.i] = leaf end
	end
	for target, rev in pairs(want) do
		if not mine[target] then
			local shelf = Sets.Get(rev.s).shelf
			if self:Write(Ledger.ENDORSE[shelf], target, { s = rev.s, g = Revision.Tag(rev.s, rev.i) }, nil, yield) then changed = true end
		end
	end
	for target, leaf in pairs(mine) do
		if not want[target] then
			local shelf = ledger.listed[leaf].h
			ledger:Take(leaf)   -- an own record: the next list leaves it out, no mark is needed
			self.fresh[shelf] = self.fresh[shelf] or {}
			changed = true
		end
	end
	return changed
end
