-- Engine/Ledger: the lists and the revisions of one guild, and which of them are valid (M27.3, SPEC-29 §8.3). Lua 5.1.
--
-- Four rules, the same for all the sets:
--   1  a seal is CLOSED when a newer seal of the same writer and shelf knows its moment (Seal.Knows);
--   2  a revision is LISTED when an open seal OF ITS WRITER lists it, as it is, and no other open seal of that writer that knows
--      it leaves it out; or when a present officer endorses it and its writer is an officer no more. In both cases until its last
--      day. Of one writer the newest PER_WRITER revisions of a record count;
--   3  it is AUTHORISED by the rule of its set and the roster of now, or by that endorsement. Never because this client
--      accepted it before;
--   4  it is CURRENT when it is listed, authorised, and no other listed and authorised revision names it.
--
-- Nothing here depends on the order of arrival, on who delivered, or on what was accepted before (ENG-D2).
--
-- Anybody can sign a list that names anything: another's revision, a set, a tag or a day that are not true. So an entry is only
-- a CLAIM until the content is here; then it counts when it is in a list of the revision's own writer, on the shelf of its set,
-- and says the same as the content. What others claim about it counts for nothing (the review of M27.7 could delete anybody's
-- records through this).
--
-- The host is a table of functions that the ledger asks; the addon gives them from the game, the tests from a small world:
--   now()             the server time in seconds
--   officer(writer, guid)  true / false / nil (not known yet): the character, speaking through this key, is an officer of the
--                     roster of now
--   rights(rev)       true / false / nil: may its writer write it, by the rule of its set and the roster of now
--   plausible(writer, set)  optional: false when the writer can have nothing in this set; its claims are not missed
--   changed(set, tag) optional: something about the records with this tag changed
--   closed(old, new)  optional: an open list was closed by another
--   content(leaf, rev, there)  optional: the content of a revision came or went
--   took(leaf, entry) optional: its writer does not list it any more
--   limit(writer)     optional: nil, or for a key that was revoked the stamp after which it is worth nothing, and
--                     { [name] = true }, the names of its last good lists (Seal.Name): only these count
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Ledger = {}
Ledger.__index = Ledger
ns.Engine.Ledger, ns.modules = Ledger, ns.modules or {}
ns.modules.EngineLedger = Ledger

local pairs, ipairs, next, type, setmetatable = pairs, ipairs, next, type, setmetatable
local sort, tremove = table.sort, table.remove
local Bytes, Sets, Revision, Seal = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal

Ledger.OPEN_SEALS = 16   -- open lists of one writer and shelf (SPEC-29 §6.4): one for each crash or copy that nobody joined
Ledger.PER_WRITER = 4    -- revisions of one record by one writer that count: one, and some for copies and crashes

-- The two sets of the endorsements, by the shelf of what they endorse: an officers' leaf never goes on a members' shelf.
Ledger.ENDORSE = { now = "_endorse", page = "_endorse", officer = "_endorse!" }
local ENDORSEMENT = { _endorse = true, ["_endorse!"] = true }
local NONE = {}

-- `saved`: { seals = { [writer] = { [shelf] = { seal, ... } } }, revs = { [leaf] = revision } }, kept up to date here.
function Ledger.New(host, saved)
	saved = saved or {}
	saved.seals, saved.revs, saved.heard = saved.seals or {}, saved.revs or {}, type(saved.heard) == "table" and saved.heard or {}
	return setmetatable({ host = host, saved = saved, seals = saved.seals, revs = saved.revs,
		heard = saved.heard,   -- writer and shelf -> { [leaf] = true }: said by the writer inside an instance, the list is to come (Engine/Away.lua)
		by = {},          -- writer -> shelf -> { [leaf] = entry }: what the open lists of each say (rule 2, first half). The content itself
		                  -- stands for an entry that says the same as it, as nearly all do: five thousand entries are 2 MB
		at = {},          -- set -> tag -> { [leaf] = number of claims and endorsements }, or the leaf alone when it is one, with one claim
		loose = {},       -- "set:tag" -> { [leaf] = true }: contents here that no list names (they are in their days of grace)
		endorsers = {} }, -- leaf -> { [leaf of the endorsement] = { set, tag } }: the endorsements whose content is here
		Ledger)
end

function Ledger:Today() return Revision.Day(self.host.now()) end

-- Where to look for a record: { [leaf] = number of claims and endorsements }. To read only.
function Ledger:Leaves(set, tag)
	local leaves = self.at[set] and self.at[set][tag]
	return type(leaves) == "string" and { [leaves] = 1 } or leaves or NONE
end

-- The entries of a writer on a shelf: { [leaf] = entry }, each a table with the s, t, n and e of Seal.Entry. To read only.
function Ledger:Entries(writer, shelf)
	local shelves = self.by[writer]
	return shelves and shelves[shelf] or NONE
end

-- What the writer of a revision says about it in its own lists, or nil: not listed, or listed as something that it is not.
function Ledger:Entry(leaf, rev)
	local shelves = self.by[rev.w]
	local entries = shelves and shelves[Sets.SHELVES[Sets.Get(rev.s).shelf]]
	local e = entries and entries[leaf]
	if e == nil or e == rev then return e end
	if e.s == rev.s and e.t == rev.t and e.n == rev.n and e.e == rev.e and (e.g or Revision.Tag(e.s, e.i)) == Revision.Tag(rev.s, rev.i) then return e end
end

---------------------------------------------------------------------------------------------------------------------
-- Rule 1 and the first half of rule 2
---------------------------------------------------------------------------------------------------------------------
local function closes(newer, older) return newer.t > older.t and Seal.Knows(newer, older.n, older.t) end

function Ledger:OpenSeals(writer, shelf)
	local shelves = self.seals[writer]
	return shelves and shelves[shelf] or {}
end

-- What the open seals list together: { [leaf] = entry }.
local function together(open, yield)
	if #open == 1 then return Seal.Index(open[1].L, yield) end
	local indexes, out = {}, {}
	for i, seal in ipairs(open) do indexes[i] = Seal.Index(seal.L, yield) end
	for i in ipairs(open) do
		for leaf, e in pairs(indexes[i]) do
			local good = true
			for j, other in ipairs(open) do
				if j ~= i and not indexes[j][leaf] and Seal.Knows(other, e.n, e.t) then good = false break end
			end
			if good then out[leaf] = e end
		end
		if yield then yield() end
	end
	return out
end

local function tell(self, set, tag) if self.host.changed and Sets.Get(set) then self.host.changed(set, tag) end end

local function point(self, set, tag, leaf, n)
	local bySet = self.at[set]
	if not bySet then bySet = {} self.at[set] = bySet end
	local leaves = bySet[tag] and self:Leaves(set, tag) or {}
	local count = (leaves[leaf] or 0) + n
	leaves[leaf] = count > 0 and count or nil
	local one, claims = next(leaves)
	if claims == 1 and next(leaves, one) == nil then leaves = one end
	bySet[tag] = one and leaves or nil
	tell(self, set, tag)
end

-- Keeps `loose` right for a content that is here, and puts it in the place of its entry.
local function settle(self, leaf)
	local rev = self.revs[leaf]
	if not rev or self.loading then return end
	local key = rev.s .. ":" .. Revision.Tag(rev.s, rev.i)
	local leaves = self.loose[key]
	if self:Entry(leaf, rev) then
		self.by[rev.w][Sets.SHELVES[Sets.Get(rev.s).shelf]][leaf] = rev
		if leaves then leaves[leaf] = nil if next(leaves) == nil then self.loose[key] = nil end end
	else
		if not leaves then leaves = {} self.loose[key] = leaves end
		leaves[leaf] = true
	end
end

-- The contents of a record that are here: { [leaf] = revision }, listed or not.
function Ledger:Contents(set, tag)
	local out = {}
	for leaf in pairs(self:Leaves(set, tag)) do out[leaf] = self.revs[leaf] end
	for leaf in pairs(self.loose[set .. ":" .. tag] or NONE) do out[leaf] = self.revs[leaf] end
	return out
end

function Ledger:Put(leaf, e, writer, shelf)
	local shelves = self.by[writer]
	if not shelves then shelves = {} self.by[writer] = shelves end
	local entries = shelves[shelf]
	if not entries then entries = {} shelves[shelf] = entries end
	if entries[leaf] then self:Take(leaf, writer, shelf, true) end
	entries[leaf] = e
	settle(self, leaf)
	point(self, e.s, e.g, leaf, 1)
end

function Ledger:Take(leaf, writer, shelf, silent)
	local entries = self:Entries(writer, shelf)
	local e = entries[leaf]
	if not e then return end
	entries[leaf] = nil
	settle(self, leaf)
	point(self, e.s, e.g or Revision.Tag(e.s, e.i), leaf, -1)
	if self.host.took and not silent then self.host.took(leaf, e, writer) end
end

-- Works out again what `writer` lists on `shelf`. `before`: the one open seal of before, when there was only one. What the
-- writer of this computer wrote and did not sign yet stays (`fresh`: { [leaf] = true }), unless a list of the same key that
-- knows that moment leaves it out: signed by this key in a session that was lost, after the same file.
function Ledger:Relist(writer, shelf, before, yield)
	local open = self:OpenSeals(writer, shelf)
	local fresh, heard = self.fresh and self.fresh.writer == writer and self.fresh[shelf] or NONE, self.heard[writer .. shelf]
	local first = (self.seals[writer] or NONE)[shelf]
	if before and #open == 1 and next(fresh) == nil and not heard then   -- the usual case: one list after another, only the pages that differ are opened
		local add, remove = Seal.Differences(before.L, open[1].L, yield)
		if (self.seals[writer] or NONE)[shelf] ~= first then return self:Relist(writer, shelf, nil, yield) end
		local put = {}   -- the new ones first: a record whose version changes is never without any in between
		for _, e in ipairs(add) do put[e.l] = true self:Put(e.l, e, writer, shelf) end
		for leaf in pairs(remove) do if not put[leaf] then self:Take(leaf, writer, shelf) end end
		return
	end
	local now, n = together(open, yield), 0
	for leaf, e in pairs(now) do
		if not self:Entries(writer, shelf)[leaf] then self:Put(leaf, e, writer, shelf) end
		if heard then heard[leaf] = nil end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
	if (self.seals[writer] or NONE)[shelf] ~= first then return self:Relist(writer, shelf, nil, yield) end   -- security changed them in a pause, in a fight
	local gone = {}
	heard = self.heard[writer .. shelf]   -- also what was heard meanwhile
	for leaf, e in pairs(self:Entries(writer, shelf)) do
		if not now[leaf] then
			local own, said = fresh[leaf], heard and heard[leaf]
			local stays = own or said
			for _, seal in ipairs(stays and open or NONE) do
				if Seal.Knows(seal, e.n, e.t) then
					stays = nil
					if own then fresh[leaf] = nil end
					if said then heard[leaf] = nil end
				end
			end
			if not stays then gone[#gone + 1] = leaf end
		end
	end
	for i, leaf in ipairs(gone) do
		self:Take(leaf, writer, shelf)
		if yield and i % 20 == 0 then yield() if (self.seals[writer] or NONE)[shelf] ~= first then return self:Relist(writer, shelf, nil, yield) end end
	end
	if heard and next(heard) == nil then self.heard[writer .. shelf] = nil end
end

-- false when the key of the list was revoked and the list is not one of the good ones that the revocation names. The moment alone
-- is not enough: who has the key can date a new list back (SPEC-29 §10.3).
function Ledger:Allows(seal, yield)
	if not self.host.limit then return true end
	local till, good = self.host.limit(seal.w)
	return till == nil or seal.t <= till and good ~= nil and good[Seal.Name(seal, yield)] == true
end

-- Takes a seal that was verified. Returns "new", "same" (it is here), "old" (an open one closes it), "revoked" (Ledger:Allows
-- says no) or "full" (too many open ones: it is not taken, and the caller keeps asking until the writer has joined them; none is dropped).
function Ledger:AddSeal(seal, yield)
	local shelves = self.seals[seal.w]
	if not shelves then shelves = {} self.seals[seal.w] = shelves end
	local open = shelves[seal.h] or {}
	if not self:Allows(seal) then return "revoked" end
	for _, other in ipairs(open) do
		-- two different lists of one moment are a fork (ENG-X6): both stay, and only what both say counts
		if other.t == seal.t and other.n == seal.n and other.g == seal.g then return "same" end
		if closes(other, seal) then return "old" end
	end
	local kept = {}
	for _, other in ipairs(open) do if not closes(seal, other) then kept[#kept + 1] = other end end
	if #kept >= Ledger.OPEN_SEALS then return "full" end
	if self.host.closed then for _, other in ipairs(open) do if closes(seal, other) then self.host.closed(other, seal) end end end
	kept[#kept + 1] = seal
	shelves[seal.h] = kept
	local before = #open == 1 and #kept == 1 and open[1] or nil
	self:Relist(seal.w, seal.h, before, yield)
	return "new"
end

-- The key of `writer` was revoked: the lists that are not among its good ones go, and the good ones that they had closed take
-- their place. `back(writer, shelf)` gives those, rebuilt and verified (Retention:Good). Without them nothing of that shelf is
-- valid until somebody brings a good list again. Returns the number of lists that went.
function Ledger:Revoke(writer, back, yield)
	local shelves, gone = self.seals[writer], 0
	for shelf in pairs(Sets.SHELF) do
		local late = false
		for _, seal in ipairs(shelves and shelves[shelf] or NONE) do if not self:Allows(seal, yield) then late = true end end
		if late then
			local good, kept = back and back(writer, shelf) or NONE, {}   -- it may take a while: what is open is read after it
			for _, seal in ipairs(shelves[shelf] or NONE) do if self:Allows(seal) then kept[#kept + 1] = seal else gone = gone + 1 end end
			for _, seal in ipairs(good) do
				local there = not self:Allows(seal)
				for _, other in ipairs(kept) do if other.g == seal.g or closes(other, seal) then there = true end end
				if not there then
					for k = #kept, 1, -1 do if closes(seal, kept[k]) then tremove(kept, k) end end
					kept[#kept + 1] = seal
				end
			end
			shelves[shelf] = #kept > 0 and kept or nil
			self:Relist(writer, shelf, nil, yield)
		end
	end
	return gone
end

-- Reads the saved lists and revisions: to be called once after New. `yield`: a job of the executor.
function Ledger:Load(yield)
	self.loading = true                                  -- the contents are looked at once, at the end
	for w, shelves in pairs(self.seals) do
		for h in pairs(shelves) do
			self:Relist(w, h, nil, yield)
			if yield then yield() end
		end
	end
	local said = {}
	for _, heard in pairs(self.heard) do for leaf in pairs(heard) do said[#said + 1] = leaf end end
	for key in pairs(self.heard) do self.heard[key] = nil end
	self.loading = nil
	for _, leaf in ipairs(said) do if self.revs[leaf] then self:Hear(leaf, self.revs[leaf]) end end
	local leaves = {}
	for leaf in pairs(self.revs) do leaves[#leaves + 1] = leaf end
	for n, leaf in ipairs(leaves) do
		local rev = self.revs[leaf]
		if rev then
			settle(self, leaf)
			if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, true) end
			if self.host.content then self.host.content(leaf, rev, true) end
		end
		if yield and n % 50 == 0 then yield() end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Revisions and endorsements
---------------------------------------------------------------------------------------------------------------------
-- Takes the content of a revision that its writer lists. Returns "new" or "same", or nil and why not: "unlisted" (no list of its
-- writer names it here: no blame, lists travel at different moments), "entry" (its writer's own list says something else).
function Ledger:AddRevision(rev, leaf)
	if self.revs[leaf] then return "same" end
	if not self:Entry(leaf, rev) and not self:EndorsedNow(leaf, rev) then
		local shelf = Sets.SHELVES[Sets.Get(rev.s).shelf]
		return nil, self:Entries(rev.w, shelf)[leaf] and "entry" or "unlisted"
	end
	self.revs[leaf] = rev
	settle(self, leaf)
	if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, true) end
	if self.host.content then self.host.content(leaf, rev, true) end
	tell(self, rev.s, Revision.Tag(rev.s, rev.i))
	return "new"
end

-- Drops the content of a revision (Engine/Retention.lua decides when).
function Ledger:DropRevision(leaf)
	local rev = self.revs[leaf]
	if not rev then return end
	if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, false) end
	if self.host.content then self.host.content(leaf, rev, false) end
	local entries = self:Entries(rev.w, Sets.SHELVES[Sets.Get(rev.s).shelf])
	if entries[leaf] == rev then entries[leaf] = Seal.Entry(rev, leaf) end
	self.revs[leaf] = nil
	local key = rev.s .. ":" .. Revision.Tag(rev.s, rev.i)
	if self.loose[key] then
		self.loose[key][leaf] = nil
		if next(self.loose[key]) == nil then self.loose[key] = nil end
	end
end

-- An endorsement: its id is the leaf it endorses, its content { s = set, g = tag, w = writer } of that revision.
function Ledger:Endorsement(leaf, rev, there)
	local target, b = rev.i, Revision.Body(rev)
	if not Bytes.IsText(target, Revision.LEAF) or type(b) ~= "table" or type(b.s) ~= "string" or type(b.g) ~= "number" then return end
	local set = Sets.Get(b.s)
	if not set or Ledger.ENDORSE[set.shelf] ~= rev.s or ENDORSEMENT[b.s] then return end   -- on the wrong shelf: worth nothing
	local by = self.endorsers[target]
	if there then
		if not by then by = {} self.endorsers[target] = by end
		if by[leaf] then return end
		by[leaf] = { b.s, b.g }
		point(self, b.s, b.g, target, 1)
	elseif by and by[leaf] then
		by[leaf] = nil
		if next(by) == nil then self.endorsers[target] = nil end
		point(self, b.s, b.g, target, -1)
	end
end

-- true when a present officer endorses the leaf, in a list of the writer's own; nil when it is not known yet of somebody, else false.
-- `rev`: the content of the leaf, when it is here: an endorsement that says another set or record about it counts for nothing.
-- `except`: a writer whose word is left out.
function Ledger:EndorsedNow(leaf, rev, except)
	local by = self.endorsers[leaf]
	if not by then return false end
	local today, maybe = self:Today(), false
	for id, what in pairs(by) do
		local said = self.revs[id]
		if said and said.w ~= except and (not rev or (what[1] == rev.s and what[2] == Revision.Tag(rev.s, rev.i))) then
			local e = self:Entry(id, said)
			if e and (not e.e or e.e >= today) then
				local officer = self.host.officer(said.w, said.a)
				if officer == true then return true elseif officer == nil then maybe = true end
			end
		end
	end
	if maybe then return nil end
	return false
end

-- Rule 2, but for the number of revisions of one writer. `rev` is the content. nil: only a confirmation holds it, and whose key
-- confirms it, or whether its writer is an officer, is not known yet.
function Ledger:IsListed(leaf, rev)
	if rev.e and rev.e < self:Today() then return false end
	if self:Entry(leaf, rev) then return true end
	-- endorsed, and its writer is known not to be an officer any more
	local endorsed = self:EndorsedNow(leaf, rev)
	if endorsed == false then return false end
	local officer = self.host.officer(rev.w, rev.a)
	if officer == true then return false end
	if officer == nil then return nil end
	return endorsed
end

-- Rule 3: true, false, or nil when it is not known yet.
function Ledger:Authorised(leaf, rev)
	local right = self.host.rights(rev)
	if right == true then return true end
	if right == false and self.host.officer(rev.w, rev.a) == false then return self:EndorsedNow(leaf, rev) end
	return right
end

---------------------------------------------------------------------------------------------------------------------
-- Rule 4
---------------------------------------------------------------------------------------------------------------------
local function newest(a, b)
	if a.rev.t ~= b.rev.t then return a.rev.t > b.rev.t end
	return Bytes.Less(b.leaf, a.leaf)
end
Ledger.Newest = newest

-- true when somebody who could have something in the set claims the leaf (its content is not here).
local function missed(self, leaf, set, tag)
	if self:EndorsedNow(leaf) then return true end
	local today = self:Today()
	for writer, shelves in pairs(self.by) do
		local entries = shelves[Sets.SHELVES[Sets.Get(set).shelf]]
		local e = entries and entries[leaf]
		if e and e.s == set and e.g == tag and (not e.e or e.e >= today)
			and not (self.host.plausible and self.host.plausible(writer, set) == false) then return true end
	end
	return false
end

-- The listed and authorised revisions of a record in no order, the names they carry as { [name] = true }, and what is known to be
-- in the way of a full answer: { missing = n (claimed, the content is not here), waiting = n (a right, or who confirms, not
-- known), refused = n (listed, without the right) }.
function Ledger:Listed(set, id)
	local tag = Revision.Tag(set, id)
	local leaves, info = self:Leaves(set, tag), { missing = 0, waiting = 0, refused = 0 }
	if leaves == NONE then return {}, {}, info end
	local good, named, writers, unsure = {}, {}, {}, {}
	for leaf in pairs(leaves) do
		local rev = self.revs[leaf]
		if not rev then
			if missed(self, leaf, set, tag) then info.missing = info.missing + 1
			elseif self:EndorsedNow(leaf) == nil then unsure[#unsure + 1] = leaf end
		elseif rev.s == set and rev.i == id then
			local listed = self:IsListed(leaf, rev)
			if listed then
				local mine = writers[rev.w]
				if not mine then mine = {} writers[rev.w] = mine end
				mine[#mine + 1] = { leaf = leaf, rev = rev }
			elseif listed == nil then unsure[#unsure + 1] = leaf end
		end
	end
	for _, mine in pairs(writers) do
		if #mine > 1 then sort(mine, newest) end
		for i = 1, math.min(#mine, Ledger.PER_WRITER) do
			local h = mine[i]
			local right = self:Authorised(h.leaf, h.rev)
			if right then
				good[#good + 1] = h
				for _, name in ipairs(h.rev.r or NONE) do named[name] = true end
			elseif right == nil then info.waiting = info.waiting + 1
			else info.refused = info.refused + 1 end
		end
	end
	-- held only by a confirmation of which that is not known: it waits (ENG-X5), unless a good one names it anyway
	for _, leaf in ipairs(unsure) do if not named[Revision.Name(leaf)] then info.waiting = info.waiting + 1 end end
	return good, named, info
end

-- The current revisions of a record, the newest first: { { leaf, rev }, ... }, deletion marks too, the counts of Listed, and all of them.
function Ledger:Heads(set, id)
	local good, named, info = self:Listed(set, id)
	local heads = {}
	for _, h in ipairs(good) do if not named[Revision.Name(h.leaf)] then heads[#heads + 1] = h end end
	if #heads > 1 then sort(heads, newest) end
	return heads, info, good
end

-- Of the listed and authorised revisions of a record (what Listed says) those that no such deletion mark names (the append sets).
function Ledger:Good(set, id, good)
	good = good or self:Listed(set, id)
	local removed, out = {}, {}
	for _, h in ipairs(good) do if h.rev.k == 1 then for _, name in ipairs(h.rev.r) do removed[name] = true end end end
	for _, h in ipairs(good) do if not removed[Revision.Name(h.leaf)] then out[#out + 1] = h end end
	return out
end

-- The ids of a set that have a revision here: { [id] = true }.
function Ledger:Ids(set, yield)
	local out, n = {}, 0
	for tag in pairs(self.at[set] or NONE) do
		for leaf in pairs(self:Leaves(set, tag)) do
			local rev = self.revs[leaf]
			if rev and rev.s == set then out[rev.i] = true end
		end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
	return out
end

-- The entries of the lists of `writer` on `shelf` whose content is not here, the newest first. `refused` (Gate:IsRefused): those
-- that nobody should ask for again are left out, and so is what belongs to a set that this version does not know.
function Ledger:Missing(writer, shelf, limit, refused)
	local out, today = {}, self:Today()
	local plausible = self.host.plausible
	for leaf, e in pairs(self:Entries(writer, shelf)) do
		if not self.revs[leaf] and Sets.Get(e.s) and (not e.e or e.e >= today) and not (refused and refused(leaf)) and not (plausible and plausible(writer, e.s) == false) then
			out[#out + 1] = e
			if limit == 1 then return out end   -- only whether there is one
		end
	end
	sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return Bytes.Less(a.l, b.l) end)
	while limit and #out > limit do out[#out] = nil end
	return out
end
