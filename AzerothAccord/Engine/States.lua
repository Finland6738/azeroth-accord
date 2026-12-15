-- Engine/States: what the pages say about a record (M30.4, SPEC-29 §8.5, §10.4, ENG-F13). Lua 5.1. The engine is off.
--
--   conflict   two versions, and somebody has to choose
--   missing    a newer version is known, and nobody here has given it yet
--   officer    a change waits: whose it is, or whether its writer may, is not known until an officer (or its author) is online
--   here       written on this computer, and nobody else has heard of it yet
--
-- What lasts a moment is not said: the first minutes of a login, a content on its way, a change of which the others have not answered yet.
-- So the states are looked at all together, now and then and in slices (Survey), and not when something asks; the pages hear which sets
-- say something else than before (host.told). Facade:State is the raw answer for one record, without this patience.
--
-- For the officers: what they have to look at (Review), and the choice (Settle, Confirm, Refuse). A choice is a version that names all the
-- others (SPEC-29 §8.5), by the officer who chooses.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = ns.Engine.Facade

local pairs, ipairs, next, max = pairs, ipairs, next, math.max
local Sets, Revision, Ledger = ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Ledger
local into, TOGETHER = Facade.Part.into, Facade.Part.TOGETHER

Facade.LASTS = 300             -- seconds before something missing or waiting is said ...
Facade.FLOWS = 60              -- ... and not while contents were coming in these
Facade.HEARD = { 60, 1500 }    -- seconds before a change is "only here": with nobody online; with somebody (a beacon comes in 20 minutes)
Facade.LOOK = { 1, 30 }        -- seconds between two looks: when something changed, and otherwise

-- true when a version of the record waits for somebody's key or rank, and not only for another record.
local function forOfficer(self, set, id)
	local ledger, authority = self.host.node.ledger, self.host.node.authority
	for leaf in pairs(ledger.at[set] and ledger.at[set][Revision.Tag(set, id)] or {}) do
		local rev = ledger.revs[leaf]
		if rev and rev.s == set and rev.i == id and (authority:Speaks(rev.w, rev.a) ~= true
			or authority:Standing(rev) and (authority:Officer(rev.w, rev.a) == nil or ledger:IsListed(leaf, rev) == nil)) then return true end
	end
	return false
end

-- The own versions that nobody else is known to have heard of: fn(set, id).
local function unheard(self, limit, fn, yield)
	local node = self.host.node
	local now = node.host.now()
	for shelf in pairs(node.writer and Sets.SHELF or {}) do
		local held = node:Held(shelf)
		for leaf, e in pairs(node.ledger:Entries(node.writer.key.writer, shelf)) do
			local rev = e.t > held and node.ledger.revs[leaf]
			if rev and rev.k ~= 1 and rev.s:sub(1, 1) ~= "_" and now - Revision.Time(rev.t) >= limit then fn(rev.s, rev.i) end
		end
		if yield then yield() end
	end
end

-- Looks at everything. Returns the sets of which something else is to be said: { [set] = true }.
function Facade:Survey(yield)
	local node = self.host.node
	local t, since, told = node.clock(), {}, {}
	local flows = t - (node.exchanges.GUILD.flowAt or -1e9) < Facade.FLOWS or t - (node.exchanges.OFFICER.flowAt or -1e9) < Facade.FLOWS
	self.stated = nil
	local function say(name, id, kind, n)
		local of = into(told, name)
		if not of[id] then of[id] = { kind = kind, others = n } end
	end
	local function lasts(key)
		since[key] = self.since and self.since[key] or t
		return not flows and t - since[key] >= Facade.LASTS
	end
	for name, states in pairs(self.states) do
		local ids = {}   -- made in one go: `show` changes the table between two slices
		for id, s in pairs(states) do ids[#ids + 1] = { id, s } end
		for _, x in ipairs(ids) do
			local id, s = x[1], x[2]
			if s.conflict then say(name, id, "conflict", s.others)
			elseif s.missing > 0 then if lasts(name .. "|" .. id) then say(name, id, "missing") end
			elseif s.waiting > 0 and (forOfficer(self, name, id) or Facade.Part.APART[name] and forOfficer(self, Facade.Part.APART[name], id)) then
				if lasts(name .. "|" .. id) then say(name, id, "officer") end
			end
			if yield then yield() end
		end
	end
	unheard(self, Facade.HEARD[node.online() > 1 and 2 or 1], function(set, id) say(TOGETHER[set] or set, id, "here") end, yield)
	local news = {}
	for _, pair in ipairs({ { told, self.told or {} }, { self.told or {}, told } }) do
		for set, of in pairs(pair[1]) do
			for id, s in pairs(of) do
				local other = pair[2][set] and pair[2][set][id]
				if not other or other.kind ~= s.kind or other.others ~= s.others then news[set] = true end
			end
		end
	end
	self.since, self.told = since, told
	return news
end

-- To be called now and then: the survey, when it is time, and who listens is told. Nothing is said before the modules know the guild.
function Facade:Look4States()
	local node = self.host.node
	local t = node.clock()
	if self.surveying and t - self.surveying < Facade.STUCK or t - (self.surveyed or -1e9) < Facade.LOOK[self.stated and 1 or 2] then return end
	self.surveying = t
	node.job("states", function(yield)
		local news = self:Survey(yield)
		self.surveying, self.surveyed = nil, node.clock()
		for set in pairs(news) do if self.host.told then self.host.told(set, yield) end end
	end)
end

-- What is to be said about a record: { kind, others = how many more versions there are }, or nil.
function Facade:Says(set, id) return self.told and self.told[set] and self.told[set][id] or nil end

-- The same for whole sets: { [kind] = how many records }.
function Facade:Counts(sets)
	local out = {}
	for _, set in ipairs(sets) do
		for _, s in pairs(self.told and self.told[set] or {}) do out[s.kind] = (out[s.kind] or 0) + 1 end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- For the officers
---------------------------------------------------------------------------------------------------------------------
-- The changes of a record by somebody who is an officer no more, that nobody confirmed and no good version replaces (SPEC-29 §10.4 point
-- 5). Not those that this client confirms by itself, because it saw them while their writer was one.
local function late(self, set, id)
	local node, out = self.host.node, {}
	local ledger, writer = node.ledger, node.writer
	local _, named = ledger:Listed(set, id)
	for leaf in pairs(ledger.at[set] and ledger.at[set][Revision.Tag(set, id)] or {}) do
		local rev = ledger.revs[leaf]
		if rev and rev.s == set and rev.i == id and node.authority:Standing(rev) and not named[Revision.Name(leaf)]
			and ledger.host.officer(rev.w, rev.a) == false and ledger:Entry(leaf, rev) and ledger:Authorised(leaf, rev) == false
			and not (writer and writer.saved.good[leaf]) then out[#out + 1] = { leaf = leaf, rev = rev } end
	end
	table.sort(out, Ledger.Newest)
	return out
end

-- What the officers have to look at: { { set, id, kind = "conflict" | "late", versions = { record, ... }, leaf } }, the newest first. Of a
-- conflict the first version is the one shown; a late change is the second one, beside what is shown now (or alone).
function Facade:Review()
	local out, node = {}, self.host.node
	if not node.writer or not node:IsOfficer() then return out end
	for set, states in pairs(self.states) do
		for id, s in pairs(states) do
			local rec = s.conflict and self.views[set] and self.views[set][id]
			if rec then
				local versions = { rec }
				for _, other in ipairs(self:Others(set, id)) do versions[#versions + 1] = other end
				out[#out + 1] = { set = set, id = id, kind = "conflict", versions = versions, time = versions[2] and max(rec.time, versions[2].time) or rec.time }
			end
		end
	end
	for set, waits in pairs(self.waits) do
		local name = TOGETHER[set] or set
		for id in pairs(waits) do
			for _, h in ipairs(late(self, set, id)) do
				local rec = Facade.Part.dress(self, Facade.Record(h.rev, Revision.Body(h.rev)), name)
				out[#out + 1] = { set = name, id = id, kind = "late", leaf = h.leaf, at = set, versions = { self.views[name] and self.views[name][id], rec }, late = rec, time = rec.time }
			end
		end
	end
	table.sort(out, function(a, b)
		if a.time ~= b.time then return a.time > b.time end
		return a.set .. a.id < b.set .. b.id
	end)
	return out
end

-- Chooses the version `rec` (one of Review's) of a conflict: written again, it names them all. Returns the record, or nil and a reason.
function Facade:Settle(set, id, rec)
	if not self.host.node:IsOfficer() then return nil, "authority" end
	return self:Put(set, id, rec)
end

-- A late change of a former officer: confirmed, as an officer's client does by itself with what it saw in time. When its writer did not know
-- what is shown now, a confirmation would leave two versions to choose from, and the officer has just chosen: it is written again, for both ...
function Facade:Confirm(item)
	local node = self.host.node
	local rev = node.ledger.revs[item.leaf]
	if not rev or not node:IsOfficer() or not node:SignsAsOfficer() then return nil, "authority" end
	local names = {}
	for _, name in ipairs(rev.r or {}) do names[name] = true end
	for _, h in ipairs((node.ledger:Heads(item.at, item.id))) do if not names[Revision.Name(h.leaf)] then return self:Instead(item, item.late) end end
	local leaf, why = node.writer:Write(Ledger.ENDORSE[Sets.Get(rev.s).shelf], item.leaf, { s = rev.s, g = Revision.Tag(rev.s, rev.i), w = rev.w }, nil, nil, rev.e or false)
	if not leaf then return nil, why end
	node:SealSoon()
	return true
end

-- ... or left out for everybody: what is shown now is written again and names it; with nothing shown, a deletion.
function Facade:Refuse(item)
	local now = self.views[item.set] and self.views[item.set][item.id]
	return self:Instead(item, now and not now.del and now or { del = true })
end

-- Writes `rec` in the place of what is shown and of the late change.
function Facade:Instead(item, rec)
	if not self.host.node.ledger.revs[item.leaf] or not self.host.node:IsOfficer() then return nil, "authority" end
	local leaf, why = Facade.Part.write(self, item.at, item.id, rec, nil, { seen = item.leaf })
	if not leaf then return nil, why end
	if Facade.Part.show(self, item.at, item.id) then self.host.emit(item.set, item.id, "local", "changed") end
	return true
end
