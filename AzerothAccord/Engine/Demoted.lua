-- Engine/Demoted: the officers' data of somebody who is an officer no more (OFF-10, M30.3, SPEC-29 §10.4). Lua 5.1. On since M31.4.
--
-- They belong to the account, and go when no character of it in the guild is an officer any more. In two looks, because nobody may be able
-- to give them back, and a rank, a roster or a guild that is not known is never a "no" (ENG-S3, ENG-S4):
--   the first    Data/Officer.lua asks Rank() and calls Demoted(): nothing of them is shown any more. Nothing is deleted yet
--   the second   GONE seconds later, or at a later login: Look() asks again. A "member" deletes them, an "officer" shows them again,
--                and what is not known waits
--
-- Deleted: the contents of the shelf `officer`, the lists of everybody else on it, and what the saved file holds about them (`waiting`,
-- `half`, `heard`, `later`, the closed lists, the confirmations, the names). Of the own list the entries stay, with no content: a list
-- without them would say to the others that this writer deleted everything, and after a promotion it would be so.
--
-- The facade's host: own() the GUIDs of this account's characters, keeps(set, record) true for what is the player's own (the declared absence).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = ns.Engine.Facade

local pairs, ipairs, next = pairs, ipairs, next
local Sets, Revision = ns.Engine.Sets, ns.Engine.Revision
local OFFICER = Sets.SHELVES.officer

Facade.GONE = 60   -- seconds between the two looks, as Engine/Roster.lua asks of two pictures

local function officers(set) local def = Sets.Get(set) return def ~= nil and def.shelf == "officer" end

-- Is this version the player's own, not the officers'?
local function kept(self, rev)
	local keeps = self.host.keeps
	local rec = keeps and Facade.Record(rev, Revision.Body(rev))
	return rec ~= nil and keeps(rev.s, rec) == true
end

-- "officer" when a character of this account is one, "member" when every one is known not to be, nil when that is not known.
function Facade:Rank()
	local host, unsure = self.host.node.host, false
	if not host.may("delete") then return nil end
	for _, guid in ipairs(self.host.own and self.host.own() or { host.me() }) do
		local rank = host.roster:Member(guid)
		if rank == "officer" then return "officer" elseif rank == "unknown" then unsure = true end
	end
	return not unsure and "member" or nil
end

-- What is not shown since the first look: for the facade's host (`dropped`).
function Facade:Hidden(set, rec)
	if not self.host.node.g.demoted or not (officers(set) or rec.restricted == true) then return false end
	return not (self.host.keeps and self.host.keeps(set, rec))
end

-- Is something of the officers here, and shown?
function Facade:HasOfficers()
	local node = self.host.node
	local ledger, own = node.ledger, node.writer and node.writer.key.writer
	if node.g.demoted then return false end
	for writer, shelves in pairs(ledger.seals) do if writer ~= own and shelves[OFFICER] then return true end end
	for leaf in pairs(own and ledger:Entries(own, OFFICER) or {}) do
		local rev = ledger.revs[leaf]
		if rev and not kept(self, rev) then return true end
	end
	for set, records in pairs(self.host.later or {}) do if officers(set) and next(records) then return true end end
	return false
end

-- The first look said "member". Returns how many records are not shown any more.
function Facade:Demoted()
	local node, sets, n = self.host.node, {}, 0
	for name in pairs(Sets.LIST) do
		local set = Facade.Part.TOGETHER[name] or name
		if officers(name) and self.host.defs[set] then sets[name] = self:Records(set) end
	end
	node.g.demoted = node.host.now()
	for name, view in pairs(sets) do
		local ids = {}
		for id, rec in pairs(view) do if self:Hidden(Facade.Part.TOGETHER[name] or name, rec) then ids[#ids + 1] = id end end
		for _, id in ipairs(ids) do if Facade.Part.show(self, name, id) then n = n + 1 end end
	end
	return n
end

-- The second look: to be called now and then.
function Facade:Look()
	local node = self.host.node
	local since = node.g.demoted
	if not since or self.deleting then return end
	local rank = self:Rank()
	if rank == "officer" then
		node.g.demoted = nil
		self:All()
	elseif rank == "member" and math.abs(node.host.now() - since) >= Facade.GONE then
		self.deleting = true
		node.job("delete", function(yield)
			if self:Rank() == "member" then self:Delete(yield) node.g.demoted = nil end
			self.deleting = nil
		end)
	end
end

local function empty(t) for k in pairs(t or {}) do t[k] = nil end end

function Facade:Delete(yield)
	local node = self.host.node
	local ledger, writer, g = node.ledger, node.writer, node.g
	local own, n = writer and writer.key.writer, 0
	-- the lists of the others, then the contents: an own one that no list has yet leaves the entries too
	for _, w in ipairs((function() local out = {} for w in pairs(ledger.seals) do out[#out + 1] = w end return out end)()) do
		ledger.heard[w .. OFFICER] = nil
		if g.keep.closed[w] then g.keep.closed[w][OFFICER] = nil end
		node.keep.recent[w .. OFFICER] = nil
		if w ~= own and ledger.seals[w][OFFICER] then
			ledger.seals[w][OFFICER] = nil
			ledger:Relist(w, OFFICER, nil, yield)
			if next(ledger.seals[w]) == nil then ledger.seals[w] = nil end
		end
	end
	local gone = {}
	for leaf, rev in pairs(ledger.revs) do if officers(rev.s) and not kept(self, rev) then gone[#gone + 1] = leaf end end
	for _, leaf in ipairs(gone) do
		if writer and writer.saved.shelves[OFFICER].fresh[leaf] then writer:LeaveOut(leaf, OFFICER) end
		ledger:DropRevision(leaf)
		g.keep.going[leaf] = nil
		n = n + 1
		if yield and n % 20 == 0 then yield() end
	end
	for leaf in pairs(writer and writer.saved.good or {}) do if not ledger.revs[leaf] then writer.saved.good[leaf] = nil end end
	if writer then for key in pairs(writer.saved.past) do if officers(key:match("^(.*):")) then writer.saved.past[key] = nil end end end
	-- what waits, what was refused (nobody knows any more of which set), what came in part, what was to be said
	for leaf, w in pairs(node.gate.waiting) do if officers(w[1].s) then node.gate:Drop(leaf) end end
	empty(node.gate.refused)
	node.gate.nRefused = 0
	empty(g.half.OFFICER)
	node:Listen("OFFICER")
	node.services.open = {}
	node.wire:Drop(function(m) return m.dist == "OFFICER" end)
	-- the facade's own tables; what is the player's own is made again from the ledger
	for _, of in ipairs({ self.host.later or {}, self.long, self.more, self.unsure, self.aside, self.waits, self.states, self.parts, self.leaves }) do
		for set in pairs(of) do if officers(set) then of[set] = nil end end
	end
	self:All()
	return n
end
