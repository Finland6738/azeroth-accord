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
-- What is known is kept FOR EACH SHELF: after a crash the list of one shelf may come back an hour before the other, and the
-- first must not say that the second was seen (the review of M27.7 lost data this way).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Writer = {}
Writer.__index = Writer
ns.Engine.Writer, ns.modules = Writer, ns.modules or {}
ns.modules.EngineWriter = Writer

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local max, min = math.max, math.min
local sort = table.sort
local Sets, Revision, Seal, Ledger = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Ledger

local ENDORSE_SETS = { _endorse = true, ["_endorse!"] = true }

Writer.NAMES_DAYS = 400    -- a name stays this long after no list names its revision any more (not in what one account writes for
                           -- itself: there the newest counts) ...
Writer.NAMES_OLD = 50      -- ... the newest of them at most: they guard from an old file whose newer list everybody lost, and from an
                           -- officer's confirmation from an old file
Writer.OLD_FILE = 400      -- days: what an older file remembers as good is judged again
Writer.SESSIONS = 400      -- over it the oldest sessions are given up, HUNDRED at a time (Seal.MAX_SESSIONS is the limit)
Writer.HUNDRED = 100
Writer.TRIES = 4           -- times that a revision is made again because something came in while its content was hashed in slices

-- `key`: { pk, seed, writer }. `saved`, as the last logout left it: last (a stamp), at (seconds), good = { [leaf] = day },
-- past = { [set:tag] = { [name] = { stamp, writer } } }, shelves = { [shelf] = { full = { sessions known whole }, part = {
-- [session] = stamp }, floor = stamp, ends = { [session] = stamp }, fresh = { [leaf] = true } } }. host, beside the ledger's
-- functions: random(n) a whole number below n, author() the GUID that acts, officersOnly(set, id) true for a record whose
-- writers need a rank, standing(rev) the same for one revision, ends(set, id, body, day) the last day of a new value or nil.
function Writer.New(ledger, key, saved, host)
	saved = saved or {}
	saved.good, saved.past, saved.shelves, saved.last = saved.good or {}, saved.past or {}, saved.shelves or {}, saved.last or 0
	local self = setmetatable({ ledger = ledger, key = key, saved = saved, host = host or ledger.host, sealed = {}, known = {}, begun = {} }, Writer)
	for shelf in pairs(Sets.SHELF) do
		local s = saved.shelves[shelf]
		if not s then s = {} saved.shelves[shelf] = s end
		s.full, s.part, s.floor, s.ends, s.fresh = s.full or {}, s.part or {}, s.floor or 0, s.ends or {}, s.fresh or {}
	end
	self.old = saved.at ~= nil and self.host.now() - saved.at > Writer.OLD_FILE * 86400
	if self.old then saved.good = {} end
	repeat self.session = self.host.random(Revision.MAX_SESSION + 1) until not self:Knows(self.session)
	-- what was written and not signed before the last logout: it is still listed, here only
	ledger.fresh = { writer = key.writer }
	for shelf, s in pairs(saved.shelves) do
		ledger.fresh[shelf] = s.fresh
		for leaf in pairs(s.fresh) do
			local rev = ledger.revs[leaf]
			if rev and not ledger:Entry(leaf, rev) then ledger:Put(leaf, Seal.Entry(rev, leaf), key.writer, shelf) elseif not rev then s.fresh[leaf] = nil end
		end
	end
	return self
end

function Writer:Knows(session)
	for shelf, s in pairs(self.saved.shelves) do
		if s.part[session] then return true end
		for _, known in ipairs(s.full) do if known == session then return true end end
		for _, seal in ipairs(self.ledger:OpenSeals(self.key.writer, shelf)) do
			if seal.n == session or seal.p[session] then return true end
			for _, known in ipairs(seal.f) do if known == session then return true end end
		end
	end
	return false
end

-- What the next login must find: to be called at logout, on the tables that are saved.
function Writer:Logout()
	for shelf, t in pairs(self.sealed) do
		local s = self.saved.shelves[shelf]
		s.full = Seal.AddSession(s.full, self.session)
		s.ends[self.session], s.part[self.session] = t, nil
	end
	self.saved.at = self.host.now()
end

-- A stamp for something new: after everything this computer wrote or saw of its own key.
function Writer:Stamp(after)
	local t = max(Revision.Stamp(self.host.now()), self.saved.last + 1, (after or 0) + 1)
	self.saved.last = t
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
-- Is the revision with this name known to be out of every list? `about`: { stamp, writer } when it was seen once. Only its own
-- writer's list can tell: without it the answer is no.
local function unlisted(self, set, name, about)
	if not about then return false end
	local ledger, shelf = self.ledger, Sets.SHELVES[Sets.Get(set).shelf]
	if #ledger:OpenSeals(about[2], shelf) == 0 then return false end
	for leaf in pairs(ledger:Entries(about[2], shelf)) do if Revision.Name(leaf) == name then return false end end
	return true
end

-- The names a new revision of this record carries: the current ones; those they name, and those that these name in turn, as long
-- as somebody's list may still hold them; and for a while also those that no list holds any more: the list that left them out may
-- be lost by everybody who had it, and an older one come back. Not where one account writes for itself and the newest counts.
-- Returns them, and the names as { [name] = true }.
local function namesFor(self, set, id, heads)
	local ledger, leaves, names, tag = self.ledger, {}, {}, Revision.Tag(set, id)
	local key = set .. ":" .. tag
	local past, here = self.saved.past[key] or {}, {}
	for leaf in pairs(ledger:Leaves(set, tag)) do here[Revision.Name(leaf)] = leaf end
	for leaf in pairs(ledger:Contents(set, tag)) do here[Revision.Name(leaf)] = leaf end
	local guarded = self.host.officersOnly(set, id) or Sets.Policy(set, id) ~= "own"
	local oldest = self.saved.last - Writer.NAMES_DAYS * 86400 * Revision.TICKS
	local sure, unsure, old, about = {}, {}, {}, {}
	local todo = {}
	for _, h in ipairs(heads) do
		local name = Revision.Name(h.leaf)
		names[name] = true
		sure[#sure + 1], about[name] = h.leaf, { h.rev.t, h.rev.w }
		todo[#todo + 1] = h.rev
	end
	while #todo > 0 do
		local rev = table.remove(todo)
		for _, name in ipairs(rev.r or {}) do
			if not names[name] then
				names[name] = true
				local leaf = here[name]
				local content = leaf and ledger.revs[leaf]
				local known = content and { content.t, content.w } or past[name]
				if content then todo[#todo + 1] = content end   -- what it names may be somewhere too
				about[name] = known
				local e = content and ledger:Entry(leaf, content)
				if e or (leaf and not content) or (leaf and ledger.endorsers[leaf]) then sure[#sure + 1] = name
				elseif not unlisted(self, set, name, known) then unsure[#unsure + 1] = { name, known and known[1] or rev.t - 1 }
				elseif guarded and known[1] >= oldest then old[#old + 1] = { name, known[1] } end
			end
		end
	end
	if self.saved.shelves[Sets.SHELVES[Sets.Get(set).shelf]].hurt then   -- the own list was damaged: the own versions that are here
		for leaf, rev in pairs(ledger:Contents(set, tag)) do
			local name = Revision.Name(leaf)
			if rev.w == self.key.writer and rev.i == id and not names[name] then
				names[name], about[name] = true, { rev.t, rev.w }
				sure[#sure + 1] = name
			end
		end
	end
	local function young(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end
	sort(old, young) sort(unsure, young)
	for i = 1, min(#old, Writer.NAMES_OLD) do unsure[#unsure + 1] = old[i] end
	-- what a list here holds is never cut: over the limit the change is refused. The others go, the oldest first
	for _, n in ipairs(unsure) do if #sure < Revision.MAX_NAMES then sure[#sure + 1] = n[1] end end
	for _, n in ipairs(sure) do leaves[#leaves + 1] = n end
	local keep = {}
	for _, n in ipairs(leaves) do local name = Revision.Name(n) keep[name] = about[name] end
	self.saved.past[key] = next(keep) and keep or nil
	return leaves, names
end

-- What is written once (policy "append") replaces nothing: the first one counts, also of two that did not know of each other, and the
-- module of the set takes only a first version of it. A deletion names what it deletes, as everywhere.
local function replaces(self, set, id, heads, mark)
	if not mark and Sets.Policy(set, id) == "append" then return {}, {} end
	return namesFor(self, set, id, heads)
end

-- What a version of this record would replace if it were written now: empty for a first version.
function Writer:Names(set, id, mark)
	return (replaces(self, set, id, (self.ledger:Heads(set, id)), mark))
end

-- The last day of a revision that replaces others: never before theirs, or the old ones would come back (SPEC-29 §8.6).
local function endFor(self, set, id, heads, names, own, mark)
	local last = mark and 0 or own
	if not last then return nil end
	local function count(e)
		if not last then return end
		if not e then last = nil elseif e > last then last = e end
	end
	for _, h in ipairs(heads) do count(h.rev.e) end
	local ledger = self.ledger
	for leaf in pairs(ledger:Leaves(set, Revision.Tag(set, id))) do   -- only named
		if names[Revision.Name(leaf)] then
			local rev = ledger.revs[leaf]
			if rev then count(rev.e) else count(nil) end
		end
	end
	return last ~= 0 and last or nil
end

-- Writes a value, or with `mark` the deletion of a record. Returns the leaf and the revision, or nil and a reason. The new
-- revision is listed at once, here only; Seal signs it. `ends`: the last day, in place of the one of the set (false: none).
-- `more`, for Engine/Facade.lua: stamp, taken before with Writer:Stamp; seen, the leaf that the player had before them when they wrote:
-- replaced too, also while the right to it is not known here.
function Writer:Write(set, id, body, mark, yield, ends, more)
	local ledger = self.ledger
	local shelf = Sets.SHELVES[Sets.Get(set).shelf]
	local heads, bare = ledger:Heads(set, id), more and more.seen   -- a mark for `seen` alone: a late change that the officers leave out
	if mark and #heads == 0 and not bare then return nil, "nothing" end
	local count = 0
	for _ in pairs(ledger:Entries(self.key.writer, shelf)) do count = count + 1 end
	if count >= Seal.MAX then return nil, "entries" end        -- said now, not when the list is signed
	local rev, leaf
	for try = 1, Writer.TRIES do
		local leaves, names = replaces(self, set, id, heads, mark)
		local seen = more and more.seen and (mark or Sets.Policy(set, id) ~= "append") and ledger.revs[more.seen]
		if seen and seen.s == set and seen.i == id and not names[Revision.Name(more.seen)] and #leaves < Revision.MAX_NAMES then
			names[Revision.Name(more.seen)] = true
			leaves[#leaves + 1] = more.seen
		end
		local latest = 0
		for _, h in ipairs(heads) do if h.rev.w == self.key.writer then latest = max(latest, h.rev.t) end end
		local stamp = try == 1 and more and more.stamp or nil
		if not stamp or stamp <= latest or stamp <= (self.begun[shelf] or 0) then stamp = self:Stamp(latest) end
		local own = ends or nil
		if ends == nil and not mark then own = self.host.ends(set, id, body, Revision.Day(Revision.Time(stamp))) end
		local cut = false
		rev, leaf = Revision.New({ set = set, id = id, author = self.host.author(), writer = self.key.writer, stamp = stamp,
			session = self.session, names = leaves, body = body, mark = mark,
			ends = endFor(self, set, id, heads, names, own, mark) }, yield and try < Writer.TRIES and function() cut = true yield() end or nil)
		if not rev then return nil, leaf end
		-- the hash of a long content waits for other work. A list begun meanwhile is younger than this stamp and does not name the
		-- revision: it would say that it is out. And a version that came meanwhile has to be named: made again, the last time in one go
		if not cut then break end
		local now = ledger:Heads(set, id)
		local same = #now == #heads and (self.begun[shelf] or 0) < stamp
		for i, h in ipairs(now) do if not heads[i] or heads[i].leaf ~= h.leaf then same = false end end
		if same then break end
		heads = now
		if mark and #heads == 0 and not bare then return nil, "nothing" end
	end
	self.saved.shelves[shelf].fresh[leaf] = true
	ledger:Put(leaf, Seal.Entry(rev, leaf), self.key.writer, shelf)
	ledger:AddRevision(rev, leaf)
	self:Judge(leaf, rev)
	return leaf, rev
end

-- Takes an own revision out of the next list, with no mark (an own record needs none).
function Writer:LeaveOut(leaf, shelf)
	self.saved.shelves[shelf].fresh[leaf] = nil
	self.ledger:Take(leaf, self.key.writer, shelf)
	self.saved.shelves[shelf].change = true
end

---------------------------------------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------------------------------------
-- true while a deletion mark is still needed: somebody else's list, or an endorsement, may still hold something it names and
-- that has not ended. What is not known counts as yes.
function Writer:MarkNeeded(rev)
	local ledger, today = self.ledger, self.ledger:Today()
	if rev.e and rev.e < today then return false end
	if self.host.officersOnly(rev.s, rev.i) and self.saved.last - rev.t < Writer.NAMES_DAYS * 86400 * Revision.TICKS then return true end
	local tag = Revision.Tag(rev.s, rev.i)
	local past, here = self.saved.past[rev.s .. ":" .. tag] or {}, {}
	for leaf in pairs(ledger:Leaves(rev.s, tag)) do here[Revision.Name(leaf)] = leaf end
	for leaf in pairs(ledger:Contents(rev.s, tag)) do here[Revision.Name(leaf)] = leaf end
	for _, name in ipairs(rev.r) do
		local leaf = here[name]
		local content = leaf and ledger.revs[leaf]
		local writer = content and content.w or past[name] and past[name][2]
		if leaf and ledger.endorsers[leaf] then return true end
		if writer ~= self.key.writer then
			if content and ledger:Entry(leaf, content) then
				if not content.e or content.e >= today then return true end
			elseif leaf and not content then return true
			elseif not unlisted(self, rev.s, name, writer and { 0, writer }) then return true end
		end
	end
	return false
end

-- The entries this computer signs now on a shelf: { [leaf] = entry }. `yield`: between some of them.
function Writer:Keep(shelf, yield)
	local ledger, today, n = self.ledger, self.ledger:Today(), 0
	local mine, named, own = ledger:Entries(self.key.writer, shelf), {}, {}
	for leaf, e in pairs(mine) do own[leaf] = e end
	for leaf, e in pairs(own) do
		if e.e and e.e < today then own[leaf] = nil
		else
			local rev = ledger.revs[leaf]
			for _, name in ipairs(rev and rev.r or {}) do named[name] = true end
		end
	end
	if yield then yield() end
	local out, fresh = {}, self.saved.shelves[shelf].fresh
	for leaf, e in pairs(own) do
		local rev = ledger.revs[leaf]
		if not rev then out[leaf] = e          -- known and missing: kept until Engine/Retention.lua gives it up
		elseif not named[Revision.Name(leaf)] and (rev.k ~= 1 or fresh[leaf] or self:MarkNeeded(rev)) then out[leaf] = e end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
	return out
end

-- The sessions that a list signed now on a shelf knows: the same tables while nothing changed, so that they are hashed once.
-- Too many: the oldest are given up, and every session up to the last moment of them counts as known.
function Writer:Sessions(shelf)
	local known = self.known[shelf]
	if known then return known.full, known.part, known.floor end
	local s = self.saved.shelves[shelf]
	if #s.full > Writer.SESSIONS then
		local list = {}
		for _, n in ipairs(s.full) do list[#list + 1] = n end
		sort(list, function(a, b) local x, y = s.ends[a] or 0, s.ends[b] or 0 if x ~= y then return x < y end return a < b end)
		local gone = {}
		for i = 1, Writer.HUNDRED do
			gone[list[i]] = true
			s.floor = max(s.floor, s.ends[list[i]] or 0)
			s.ends[list[i]] = nil
		end
		local full = {}
		for _, n in ipairs(s.full) do if not gone[n] then full[#full + 1] = n end end
		s.full = full
		for n, t in pairs(s.part) do if t <= s.floor then s.part[n] = nil end end
	end
	known = { full = s.full, part = {}, floor = s.floor }
	for n, t in pairs(s.part) do known.part[n] = t end
	self.known[shelf] = known
	return known.full, known.part, known.floor
end

-- The list of now has the moment `stamp` and the entries `keep`. What was written after it is still to be signed; what was
-- written before and is not in it (replaced, deleted or ended before any list had it) leaves the entries of this computer too:
-- no signed list names it, so nothing else would take it out, and a later list would bring it back once its mark is gone.
local function settled(self, shelf, stamp, keep)
	local fresh = self.saved.shelves[shelf].fresh
	local entries, gone = self.ledger:Entries(self.key.writer, shelf), {}
	for leaf in pairs(fresh) do
		local e = entries[leaf]
		if not e or e.t < stamp then
			fresh[leaf] = nil
			if e and not keep[leaf] then gone[#gone + 1] = leaf end
		end
	end
	for _, leaf in ipairs(gone) do self.ledger:Take(leaf, self.key.writer, shelf) end
end

-- Signs the list of a shelf when it has to change. Returns the new seal, or nil (nothing to sign) and a reason when it failed:
-- what was to be signed is still there for the next time.
function Writer:Seal(shelf, force, yield)
	local ledger, me, s = self.ledger, self.key.writer, self.saved.shelves[shelf]
	local open = ledger:OpenSeals(me, shelf)
	local base, after = open[1], 0
	for _, seal in ipairs(open) do
		if seal.t > base.t then base = seal end
		after = max(after, seal.t)
	end
	-- a list is never older than what it holds, whatever the clock says; and its moment is taken first, so that what is written
	-- while it is being signed is younger than it
	for _, e in pairs(ledger:Entries(me, shelf)) do after = max(after, e.t) end
	local stamp = self:Stamp(after)
	self.begun[shelf] = stamp
	local keep = self:Keep(shelf, yield)
	local list = base and base.L or Seal.EmptyList()
	local add, remove = {}, {}
	local held = Seal.Index(list, yield)
	for leaf, e in pairs(keep) do
		if not held[leaf] then add[#add + 1] = e.i and Seal.Entry(e, leaf) or e end   -- e.i: its content stands for it
	end
	for leaf in pairs(held) do if not keep[leaf] then remove[leaf] = true end end
	if #add == 0 and next(remove) == nil and not force then
		s.change = nil
		settled(self, shelf, stamp, keep)
		return nil
	end
	local new, why = Seal.Edit(list, add, remove, yield)
	if not new then return nil, why end
	local full, part, floorAt = self:Sessions(shelf)
	local seal, bad = Seal.Sign(self.key, { guild = self.host.guild, shelf = Sets.SHELF[shelf], stamp = stamp, session = self.session,
		full = full, part = part, floor = floorAt, list = new }, base, yield)
	if not seal then return nil, bad end
	settled(self, shelf, stamp, keep)
	s.change = nil
	self.sealed[shelf] = seal.t
	ledger:AddSeal(seal, yield)
	return seal
end

-- true when a shelf has something to sign.
function Writer:Pending(shelf)
	local s = self.saved.shelves[shelf]
	return s.change == true or next(s.fresh) ~= nil
end

-- Signs every shelf that has something new. Returns the seals, and the first reason why one could not be signed.
function Writer:SealAll(yield)
	local out, why = {}, nil
	for shelf in pairs(Sets.SHELF) do
		if self:Pending(shelf) then
			local seal, bad = self:Seal(shelf, false, yield)
			out[#out + 1] = seal
			why = why or bad
		end
	end
	return out, why
end

-- Looks at the open lists of this same key on a shelf. A list of a session that this computer does not know means a crash, a
-- second computer or a backup: what it lists was taken in by the ledger already; here its sessions are learned, and one list
-- is signed for all. Returns the seal, or nil when there was nothing to join.
function Writer:Meet(shelf, yield)
	local s, found, open = self.saved.shelves[shelf], {}, self.ledger:OpenSeals(self.key.writer, shelf)
	local mine = { n = -1, t = 0, f = s.full, p = s.part, o = s.floor }
	for _, seal in ipairs(open) do
		self.saved.last = max(self.saved.last, seal.t)
		if seal.n ~= self.session and not Seal.Knows(mine, seal.n, seal.t) then found[#found + 1] = seal end
	end
	if #found == 0 then return nil end
	local joined = #open > 1
	local full, part = s.full, {}
	for n, t in pairs(s.part) do part[n] = t end
	for _, seal in ipairs(found) do
		for _, n in ipairs(seal.f) do
			if n ~= self.session then
				full = Seal.AddSession(full, n)
				s.ends[n] = max(s.ends[n] or 0, seal.t)
			end
		end
		for n, t in pairs(seal.p) do part[n] = max(t, part[n] or 0) end
		part[seal.n] = max(seal.t, part[seal.n] or 0)
		s.floor = max(s.floor, seal.o)
	end
	for _, n in ipairs(full) do part[n] = nil end
	part[self.session] = nil
	s.full, s.part, s.hurt, self.known[shelf] = full, part, nil, nil
	return joined and self:Seal(shelf, true, yield) or nil
end

-- The saved lists of this key were damaged on a shelf: what they knew is not known any more, so that the next list does not
-- close the good ones that others hold.
function Writer:Forget(shelf)
	local s = self.saved.shelves[shelf]
	s.full, s.part, s.floor, s.ends, s.hurt, self.known[shelf] = {}, {}, 0, {}, true, nil
end

---------------------------------------------------------------------------------------------------------------------
-- Former officers (SPEC-29 §10.4)
---------------------------------------------------------------------------------------------------------------------
-- Remembers a change that was good while its writer was an officer: the only ones that this client confirms later. The
-- callers of M28 wait for a whole roster read after the change came.
function Writer:Judge(leaf, rev)
	if self.host.standing(rev) and not ENDORSE_SETS[rev.s] and self.host.rights(rev) == true and self.ledger:Entry(leaf, rev) then
		self.saved.good[leaf] = self.ledger:Today()
	end
end

-- Judges everything that is here: at a login, once the roster is whole. An officer back after a year has nothing in `good`, and
-- confirms what is good now like the others.
function Writer:JudgeAll(yield)
	local leaves = {}
	for leaf in pairs(self.ledger.revs) do leaves[#leaves + 1] = leaf end
	for n, leaf in ipairs(leaves) do
		local rev = self.ledger.revs[leaf]
		if rev then self:Judge(leaf, rev) end
		if yield and n % 50 == 0 then yield() end
	end
end

-- The ledger says that the writer of a revision lists it no more (host.took). While the writer is an officer that is a normal
-- change. Who is an officer no more cannot take back what was good: it stays to be confirmed.
function Writer:Took(leaf, writer)
	if not self.saved.good[leaf] then return end
	local rev = self.ledger.revs[leaf]
	if rev and rev.w == writer and self.host.officer(rev.w, rev.a) == true then self.saved.good[leaf] = nil end
end

-- The leaves that a present officer's client should confirm now: { [leaf] = revision }. The good changes of people who are known
-- not to be officers any more, and those that are confirmed already (`mine`: by this key), but for those that another valid
-- revision names. Whether a revision is valid is asked here without the confirmations of this key, or the answer would change
-- with itself and the confirmation come and go for ever. Also returns, as { [set .. name] = true }, what is named by a revision of
-- which the right is not known.
function Writer:ToEndorse(mine, yield)
	local ledger, me, today = self.ledger, self.key.writer, self.ledger:Today()
	local candidates = {}
	local function look(leaf)
		local rev = ledger.revs[leaf]
		if rev and not candidates[leaf] and (not rev.e or rev.e >= today) and ledger.host.officer(rev.w, rev.a) == false then candidates[leaf] = rev end
	end
	local good = {}
	for leaf in pairs(self.saved.good) do good[#good + 1] = leaf end
	for n, leaf in ipairs(good) do look(leaf) if yield and n % 50 == 0 then yield() end end
	for leaf in pairs(ledger.endorsers) do
		local rev = ledger.revs[leaf]
		if rev and ledger:EndorsedNow(leaf, rev, me) then look(leaf) end
	end
	if not self.old then for leaf in pairs(mine or {}) do look(leaf) end end   -- a file from long ago is no reason to go on
	local named, doubt = {}, {}
	for leaf, rev in pairs(candidates) do
		for _, name in ipairs(rev.r or {}) do named[rev.s .. name] = true end
		for other in pairs(ledger:Leaves(rev.s, Revision.Tag(rev.s, rev.i))) do
			local q = ledger.revs[other]
			if q and other ~= leaf and q.s == rev.s and q.i == rev.i and q.r and ledger:Entry(other, q) and (not q.e or q.e >= today) then
				local right = ledger.host.rights(q)
				local into = right == true and named or right == nil and doubt
				if into then for _, name in ipairs(q.r) do into[q.s .. name] = true end end
			end
		end
	end
	local out = {}
	for leaf, rev in pairs(candidates) do if not named[rev.s .. Revision.Name(leaf)] then out[leaf] = rev end end
	return out, doubt
end

-- true when this key confirmed the leaf before, and a later list of it does not: another computer of the same key took it back.
local function takenBack(self, target)
	local ledger = self.ledger
	for id in pairs(ledger.endorsers[target] or {}) do
		local said = ledger.revs[id]
		if said and said.w == self.key.writer and not ledger:Entry(id, said) then return true end
	end
	return false
end

-- Writes the endorsements that are missing and takes out those that are not needed any more. Returns true when a list changed.
function Writer:Endorse(yield)
	local ledger, me = self.ledger, self.key.writer
	if self.host.officer(me, self.host.author()) ~= true then return false end
	local mine, changed = {}, false
	for shelf in pairs(Sets.SHELF) do
		for leaf, e in pairs(ledger:Entries(me, shelf)) do
			local rev = ENDORSE_SETS[e.s] and ledger.revs[leaf]
			if rev then mine[rev.i] = { leaf, shelf } end
		end
	end
	local want, doubt = self:ToEndorse(mine, yield)
	for target, rev in pairs(want) do
		-- what another computer of this key took back is not written again while it may be right: it may know whose the newer
		-- version is, and the two would go on for ever. A first confirmation never waits, or anybody could prevent it
		if not mine[target] and not (doubt[rev.s .. Revision.Name(target)] and takenBack(self, target)) then
			local shelf = Sets.Get(rev.s).shelf
			if self:Write(Ledger.ENDORSE[shelf], target, { s = rev.s, g = Revision.Tag(rev.s, rev.i), w = rev.w }, nil, yield, rev.e or false) then changed = true end
		end
	end
	for target, m in pairs(mine) do
		local rev = ledger.revs[target]
		-- taken back only on a known answer: with the content here, and its writer known to be or not to be an officer
		if not want[target] and rev and ledger.host.officer(rev.w, rev.a) ~= nil then
			self:LeaveOut(m[1], m[2])
			changed = true
		end
	end
	return changed
end

