-- Engine/Ledger: the lists and the revisions of one guild, and which of them are valid (M27.3, SPEC-29 §8.3). Lua 5.1. The
-- engine is off.
--
-- Four rules, the same for all the sets:
--   1  a seal is CLOSED when a newer seal of the same writer and shelf knows its moment (Seal.Knows);
--   2  a revision is LISTED when an open seal lists it and no other open seal that knows it leaves it out; or when a present
--      officer endorses it and its writer is an officer no more. In both cases until its last day;
--   3  it is AUTHORISED by the rule of its set and the roster of now, or by that endorsement. Never because this client
--      accepted it before;
--   4  it is CURRENT when it is listed, authorised, and no other listed and authorised revision names it.
--
-- Nothing here depends on the order of arrival, on who delivered, or on what was accepted before (ENG-D2). What comes in was
-- checked before (the signature: Engine/Seal.lua; who may speak for whom: the authority of M28).
--
-- The host is a table of functions that the ledger asks; the addon gives them from the game, the tests from a small world:
--   now()             the server time in seconds
--   officer(writer)   true / false / nil (not known yet): an officer of the roster of now
--   rights(rev)       true / false / nil: may its writer write it, by the rule of its set and the roster of now
--   changed(set, tag) optional: something about the records with this tag changed
--   closed(old, new)  optional: an open list was closed by another
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Ledger = {}
Ledger.__index = Ledger
ns.Engine.Ledger, ns.modules = Ledger, ns.modules or {}
ns.modules.EngineLedger = Ledger

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local sort = table.sort
local Bytes, Sets, Revision, Seal = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal

Ledger.OPEN_SEALS = 16   -- open lists of one writer and shelf (SPEC-29 §6.4): one for each crash or copy that nobody joined

-- The two sets of the endorsements, by the shelf of what they endorse: an officers' leaf never goes on a members' shelf.
Ledger.ENDORSE = { now = "_endorse", page = "_endorse", officer = "_endorse!" }
local ENDORSEMENT = { _endorse = true, ["_endorse!"] = true }

-- `saved`: { seals = { [writer] = { [shelf] = { seal, ... } } }, revs = { [leaf] = revision } }, kept up to date here.
function Ledger.New(host, saved)
	saved = saved or {}
	saved.seals, saved.revs = saved.seals or {}, saved.revs or {}
	local self = setmetatable({ host = host, saved = saved, seals = saved.seals, revs = saved.revs,
		listed = {},      -- leaf -> its entry, with w (writer) and h (shelf): what the open seals list (rule 2, first half)
		at = {},          -- set -> tag -> { [leaf] = true }: listed or endorsed, whether or not the content is here
		endorsers = {} }, -- leaf -> { [leaf of the endorsement] = true }: the endorsements whose content is here
		Ledger)
	return self
end

-- Reads the saved lists and revisions: to be called once after New. `yield`: a job of the executor.
function Ledger:Load(yield)
	for w, shelves in pairs(self.seals) do
		for h in pairs(shelves) do
			self:Relist(w, h, nil, yield)
			if yield then yield() end
		end
	end
	local n = 0
	for leaf, rev in pairs(self.revs) do
		if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, true) end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
end

function Ledger:Today() return Revision.Day(self.host.now()) end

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

local function tell(self, set, tag) if self.host.changed then self.host.changed(set, tag) end end

function Ledger:Put(leaf, e, writer, shelf)
	e.w, e.h = writer, shelf
	self.listed[leaf] = e
	local bySet = self.at[e.s]
	if not bySet then bySet = {} self.at[e.s] = bySet end
	local leaves = bySet[e.g]
	if not leaves then leaves = {} bySet[e.g] = leaves end
	leaves[leaf] = true
	tell(self, e.s, e.g)
end

function Ledger:Take(leaf)
	local e = self.listed[leaf]
	if not e then return end
	self.listed[leaf] = nil
	self:Forget(leaf, e.s, e.g)
	tell(self, e.s, e.g)
end

-- Takes a leaf out of `at` when nothing lists or endorses it any more.
function Ledger:Forget(leaf, set, tag)
	if self.listed[leaf] or self.endorsers[leaf] then return end
	local bySet = self.at[set]
	local leaves = bySet and bySet[tag]
	if leaves then
		leaves[leaf] = nil
		if next(leaves) == nil then bySet[tag] = nil end
	end
end

-- Works out again what `writer` lists on `shelf`. `before`: the one open seal of before, when there was only one.
function Ledger:Relist(writer, shelf, before, yield)
	local open = self:OpenSeals(writer, shelf)
	if before and #open == 1 then   -- the usual case: one list after another, only the pages that differ are opened
		local add, remove = Seal.Differences(before.L, open[1].L, yield)
		for leaf in pairs(remove) do self:Take(leaf) end
		for _, e in ipairs(add) do self:Put(e.l, e, writer, shelf) end
		return
	end
	local now = together(open, yield)
	for leaf, e in pairs(self.listed) do
		if e.w == writer and e.h == shelf and not now[leaf] then now[leaf] = false end
	end
	for leaf, e in pairs(now) do
		if not e then self:Take(leaf) elseif not self.listed[leaf] then self:Put(leaf, e, writer, shelf) end
	end
end

-- Takes a seal that was verified. Returns "new", "same" (it is here), "old" (an open one closes it) or "full" (too many open
-- ones: it is not taken, and the caller keeps asking until the writer has joined them; none is dropped).
function Ledger:AddSeal(seal, yield)
	local shelves = self.seals[seal.w]
	if not shelves then shelves = {} self.seals[seal.w] = shelves end
	local open = shelves[seal.h] or {}
	for _, other in ipairs(open) do
		if other.t == seal.t and other.n == seal.n then return "same" end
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

---------------------------------------------------------------------------------------------------------------------
-- Revisions and endorsements
---------------------------------------------------------------------------------------------------------------------
-- Takes the content of a revision that a list names. Returns "new" or "same", or nil and why not: "unlisted" (no list here
-- names it: no blame, lists travel at different moments), "entry" (the list says something else about it).
function Ledger:AddRevision(rev, leaf)
	if self.revs[leaf] then return "same" end
	local e = self.listed[leaf]
	if not e then
		if not self:EndorsedNow(leaf) then return nil, "unlisted" end
	elseif e.s ~= rev.s or e.g ~= Revision.Tag(rev.s, rev.i) or e.t ~= rev.t or e.n ~= rev.n or e.e ~= rev.e or e.w ~= rev.w then
		return nil, "entry"
	end
	self.revs[leaf] = rev
	if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, true) end
	tell(self, rev.s, Revision.Tag(rev.s, rev.i))
	return "new"
end

-- Drops the content of a revision (Engine/Retention.lua decides when).
function Ledger:DropRevision(leaf)
	local rev = self.revs[leaf]
	if not rev then return end
	if ENDORSEMENT[rev.s] then self:Endorsement(leaf, rev, false) end
	self.revs[leaf] = nil
end

-- An endorsement: { s = set, g = tag } of the revision whose leaf is its id.
function Ledger:Endorsement(leaf, rev, there)
	local target, b = rev.i, Revision.Body(rev)
	if not Bytes.IsText(target, Revision.LEAF) or type(b) ~= "table" or type(b.s) ~= "string" or type(b.g) ~= "number" then return end
	local set = Sets.Get(b.s)
	if not set or Ledger.ENDORSE[set.shelf] ~= rev.s then return end   -- on the wrong shelf: worth nothing
	local by = self.endorsers[target]
	if there then
		if not by then by = {} self.endorsers[target] = by end
		by[leaf] = true
		local bySet = self.at[b.s]
		if not bySet then bySet = {} self.at[b.s] = bySet end
		bySet[b.g] = bySet[b.g] or {}
		bySet[b.g][target] = true
	elseif by then
		by[leaf] = nil
		if next(by) == nil then self.endorsers[target] = nil self:Forget(target, b.s, b.g) end
	end
	tell(self, b.s, b.g)
end

-- true when a present officer endorses the leaf: the endorsement is in an open list, and who wrote it is an officer now.
function Ledger:EndorsedNow(leaf)
	local by = self.endorsers[leaf]
	if not by then return false end
	local today = self:Today()
	for id in pairs(by) do
		local e = self.listed[id]
		if e and (not e.e or e.e >= today) and self.host.officer(e.w) == true then return true end
	end
	return false
end

-- Rule 2: is the revision listed now? `rev` may be nil when only its entry is here.
function Ledger:IsListed(leaf, rev)
	local e = self.listed[leaf]
	local last = e and e.e or rev and rev.e
	if last and last < self:Today() then return false end
	if e then return true end
	-- endorsed, and its writer is known not to be an officer any more
	return rev ~= nil and self.host.officer(rev.w) == false and self:EndorsedNow(leaf)
end

-- Rule 3: true, false, or nil when it is not known yet.
function Ledger:Authorised(leaf, rev)
	local right = self.host.rights(rev)
	if right == true then return true end
	if self.host.officer(rev.w) == false and self:EndorsedNow(leaf) then return true end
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

-- The current revisions of a record, the newest first: { { leaf, rev }, ... }, deletion marks too. Second result: what is
-- known to be in the way of a full answer: { missing = n (listed, the content is not here), waiting = n (a right not known),
-- refused = n (listed, without the right) }.
function Ledger:Heads(set, id)
	local good, named, info = self:Listed(set, id)
	local heads = {}
	for _, h in ipairs(good) do if not named[Revision.Name(h.leaf)] then heads[#heads + 1] = h end end
	if #heads > 1 then sort(heads, newest) end
	return heads, info
end

-- Every listed and authorised revision of a record that no listed and authorised deletion mark names (the append sets).
function Ledger:Good(set, id)
	local good = self:Listed(set, id)
	local removed, out = {}, {}
	for _, h in ipairs(good) do if h.rev.k == 1 then for _, name in ipairs(h.rev.r) do removed[name] = true end end end
	for _, h in ipairs(good) do if not removed[Revision.Name(h.leaf)] then out[#out + 1] = h end end
	return out
end

-- The listed and authorised revisions of a record in no order, the names they carry as { [name] = true }, and the counts.
function Ledger:Listed(set, id)
	local bySet, info = self.at[set], { missing = 0, waiting = 0, refused = 0 }
	local leaves = bySet and bySet[Revision.Tag(set, id)]
	if not leaves then return {}, {}, info end
	local good, named = {}, {}
	for leaf in pairs(leaves) do
		local rev = self.revs[leaf]
		if self:IsListed(leaf, rev) then
			if not rev then info.missing = info.missing + 1
			elseif rev.i == id then
				local right = self:Authorised(leaf, rev)
				if right then
					good[#good + 1] = { leaf = leaf, rev = rev }
					for _, name in ipairs(rev.r or {}) do named[name] = true end
				elseif right == nil then info.waiting = info.waiting + 1
				else info.refused = info.refused + 1 end
			end
		end
	end
	return good, named, info
end

-- The ids of a set that have a listed revision here: { [id] = true }.
function Ledger:Ids(set, yield)
	local out, n = {}, 0
	for _, leaves in pairs(self.at[set] or {}) do
		for leaf in pairs(leaves) do
			local rev = self.revs[leaf]
			if rev then out[rev.i] = true end
		end
		n = n + 1
		if yield and n % 50 == 0 then yield() end
	end
	return out
end

-- The leaves that the lists of `writer` on `shelf` name and that are not here, the newest first.
function Ledger:Missing(writer, shelf, limit)
	local out, today = {}, self:Today()
	for leaf, e in pairs(self.listed) do
		if e.w == writer and e.h == shelf and not self.revs[leaf] and (not e.e or e.e >= today) then out[#out + 1] = e end
	end
	sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return Bytes.Less(a.l, b.l) end)
	while limit and #out > limit do out[#out] = nil end
	return out
end
