-- Engine/Retention: what leaves the disk, and when (M27.4, SPEC-29 §8.6, §8.7). Lua 5.1. The engine is off.
--
-- A mark, a name and an end live in the revisions (Engine/Writer.lua). Here is the rest:
--   content  a revision that no list holds any more, or that ended, keeps its content GRACE days, then it goes. Over
--            GRACE_BYTES the oldest go first. A listed one that has not ended always stays, also when somebody else replaced it:
--            if that change turns out not to be allowed, this one counts again
--   lists    the last closed list of each day is kept GRACE days, as the differences from the one after it. With them a list
--            that a stolen key emptied can be rebuilt, and proven by its own signature (M28.4)
--   gaps     a revision that this computer lists and nobody has had for GAP days is given up by its writer
--   endings  a list still names what ended until its writer signs again; nobody asks for it
--
-- Sweep is a job of the executor: it stops after every few records. The caller runs it only while the guild is confirmed
-- (ENG-S4).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Retention = {}
Retention.__index = Retention
ns.Engine.Retention, ns.modules = Retention, ns.modules or {}
ns.modules.EngineRetention = Retention

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local sort = table.sort
local Seal, Sets = ns.Engine.Seal, ns.Engine.Sets

Retention.GRACE = 14              -- days
Retention.GRACE_BYTES = 1048576   -- of contents without a list
Retention.GAP = 400               -- days
Retention.STEP = 20               -- records looked at between two pauses

-- `saved`: { going = { [leaf] = the day it was seen without a list }, missing = { [leaf] = day }, closed = { [writer] = {
-- [shelf] = { newest first } } } }. The ledger tells the closed lists through its host's `closed`.
function Retention.New(ledger, saved, writer)
	saved = saved or {}
	saved.going, saved.missing, saved.closed = saved.going or {}, saved.missing or {}, saved.closed or {}
	return setmetatable({ ledger = ledger, saved = saved, writer = writer }, Retention)
end

local function same(a, b)
	if a == b then return true end
	for k, v in pairs(a) do if b[k] ~= v then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- The differences of `older`, counted from the list that `between` was counted from: the list of `between` goes.
local function across(between, older)
	local add, remove = {}, {}
	for _, leaf in ipairs(between.remove or {}) do remove[leaf] = true end
	for _, e in ipairs(Seal.OpenPage(between.add)) do add[e.l] = e end
	for _, leaf in ipairs(older.remove or {}) do if add[leaf] then add[leaf] = nil else remove[leaf] = true end end
	for _, e in ipairs(Seal.OpenPage(older.add)) do if remove[e.l] then remove[e.l] = nil else add[e.l] = e end end
	local entries, gone = {}, {}
	for _, e in pairs(add) do entries[#entries + 1] = e end
	for leaf in pairs(remove) do gone[#gone + 1] = leaf end
	sort(gone)
	older.add, older.remove = Seal.PageText(entries), #gone > 0 and gone or nil
	older.f, older.p, older.next = older.f or between.f, older.p or between.p, between.next
end

-- An open list was closed by `after`. Of each day only the last one stays.
function Retention:Closed(seal, after, yield)
	local shelves = self.saved.closed[seal.w]
	if not shelves then shelves = {} self.saved.closed[seal.w] = shelves end
	local list = shelves[seal.h]
	if not list then list = {} shelves[seal.h] = list end
	local day = self.ledger:Today()
	if list[1] and list[1].day == day then
		if list[2] then across(list[1], list[2]) end
		table.remove(list, 1)
	end
	local add, remove = Seal.Differences(after.L, seal.L, yield)
	local gone = {}
	for leaf in pairs(remove) do gone[#gone + 1] = leaf end
	sort(gone)
	table.insert(list, 1, { day = day, t = seal.t, n = seal.n, g = seal.g, d = seal.d, add = Seal.PageText(add), remove = #gone > 0 and gone or nil,
		next = after.t, f = not same(seal.f, after.f) and seal.f or nil, p = not same(seal.p, after.p) and seal.p or nil })
end

-- Rebuilds the closed list of `writer` on `shelf` with the stamp `t`, or nil and why. Its signature says whether it is right:
-- the caller verifies it.
function Retention:Back(writer, shelf, t, yield)
	local shelves = self.saved.closed[writer]
	local open = self.ledger:OpenSeals(writer, shelf)
	if not (shelves and shelves[shelf]) or #open ~= 1 then return nil, "none" end
	local from = open[1]
	for _, back in ipairs(shelves[shelf]) do
		if back.next ~= from.t then return nil, "gap" end
		local remove = {}
		for _, leaf in ipairs(back.remove or {}) do remove[leaf] = true end
		local list, why = Seal.Edit(from.L, Seal.OpenPage(back.add), remove, yield)
		if not list then return nil, why end
		from = { w = writer, h = shelf, t = back.t, n = back.n, g = back.g, d = back.d, f = back.f or from.f, p = back.p or from.p, L = list }
		if from.t == t then return from end
	end
	return nil, "none"
end

-- One pass over everything. Returns what went: { contents, lists, gaps }.
function Retention:Sweep(yield)
	local ledger, saved, today = self.ledger, self.saved, self.ledger:Today()
	local out, n = { contents = 0, lists = 0, gaps = 0 }, 0
	local function pause()
		n = n + 1
		if yield and n % Retention.STEP == 0 then yield() end
	end
	-- contents without a list
	local leaves, waiting, size = {}, {}, 0
	for leaf in pairs(ledger.revs) do leaves[#leaves + 1] = leaf pause() end
	for _, leaf in ipairs(leaves) do
		local rev = ledger.revs[leaf]
		if rev then
			if ledger:IsListed(leaf, rev) or (ledger.endorsers[leaf] and not (rev.e and rev.e < today)) then saved.going[leaf] = nil
			else
				local since = saved.going[leaf]
				if not since then since = today saved.going[leaf] = today end
				if today - since >= Retention.GRACE then
					ledger:DropRevision(leaf)
					saved.going[leaf] = nil
					out.contents = out.contents + 1
				else
					local bytes = ns.Config.EstimateSize(rev)
					size = size + bytes
					waiting[#waiting + 1] = { leaf = leaf, since = since, bytes = bytes }
				end
			end
		end
		pause()
	end
	if size > Retention.GRACE_BYTES then
		sort(waiting, function(a, b) if a.since ~= b.since then return a.since < b.since end return a.leaf < b.leaf end)
		for _, w in ipairs(waiting) do
			if size <= Retention.GRACE_BYTES then break end
			ledger:DropRevision(w.leaf)
			saved.going[w.leaf] = nil
			size = size - w.bytes
			out.contents = out.contents + 1
			pause()
		end
	end
	for leaf in pairs(saved.going) do if not ledger.revs[leaf] then saved.going[leaf] = nil end pause() end
	-- closed lists
	for writer, shelves in pairs(saved.closed) do
		for shelf, list in pairs(shelves) do
			while list[#list] and today - list[#list].day >= Retention.GRACE do
				list[#list] = nil
				out.lists = out.lists + 1
			end
			if #list == 0 then shelves[shelf] = nil end
			pause()
		end
		if next(shelves) == nil then saved.closed[writer] = nil end
	end
	-- the own gaps: known, and nobody has them
	local me = self.writer and self.writer.key.writer
	for leaf, e in pairs(ledger.listed) do
		if e.w == me and not ledger.revs[leaf] then
			local since = saved.missing[leaf]
			if not since then saved.missing[leaf] = today
			elseif today - since >= Retention.GAP then
				saved.missing[leaf] = nil
				self.writer:GiveUp(leaf)
				out.gaps = out.gaps + 1
			end
		elseif saved.missing[leaf] then saved.missing[leaf] = nil end
		pause()
	end
	for leaf in pairs(saved.missing) do if not ledger.listed[leaf] then saved.missing[leaf] = nil end pause() end
	return out
end
