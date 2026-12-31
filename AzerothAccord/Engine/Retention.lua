-- Engine/Retention: what leaves the disk, and when (M27.4, SPEC-29 §8.6, §8.7). Lua 5.1. On since M31.4.
--
-- A mark, a name and an end live in the revisions (Engine/Writer.lua). Here is the rest:
--   content  a revision that its writer lists no more, or that ended, or that goes with somebody who left (host.gone), keeps its content GRACE days, then it goes. Over
--            GRACE_BYTES the oldest of who has most go first, so that nobody can push out another's. A listed one that has not
--            ended always stays, also when somebody else replaced it: if that change turns out not to be allowed, it counts again
--   lists    the first and the last closed list of each day are kept GRACE days, as the differences from the one that closed
--            them, and so is every one that was closed by a list of less than half its length. With them a list that a stolen key
--            emptied can be rebuilt, and proven by its own signature (M28.4), also when the thief signs many times in a day
--   gaps     a revision that this computer lists and nobody has had on GAP days of play is given up by its writer. Days of play,
--            not of the calendar: who comes back after a year still meets the others first
--
-- Sweep is a job of the executor: it stops after every few records. The caller runs it once a day, only while the guild is
-- confirmed (ENG-S4).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Retention = {}
Retention.__index = Retention
ns.Engine.Retention, ns.modules = Retention, ns.modules or {}
ns.modules.EngineRetention = Retention

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local sort, tremove, insert, concat = table.sort, table.remove, table.insert, table.concat
local Seal, Sets = ns.Engine.Seal, ns.Engine.Sets

Retention.GRACE = 14              -- days
Retention.GRACE_BYTES = 1048576   -- of contents without a list
Retention.GAP = 400               -- days of play
Retention.STEP = 20               -- records looked at between two pauses
Retention.RECENT = 10             -- lists closed lately, of each long one, in memory only: who is some lists behind gets those, not the whole one
Retention.LONG = 40               -- entries: a shorter list goes whole in one message

-- `saved`: { going = { [leaf] = the day it was seen without a list }, missing = { [leaf] = { days, last day } }, closed = {
-- [writer] = { [shelf] = { newest first } } } }. The ledger tells the closed lists through its host's `closed`.
function Retention.New(ledger, saved, writer)
	saved = saved or {}
	saved.going, saved.missing, saved.closed = saved.going or {}, saved.missing or {}, saved.closed or {}
	return setmetatable({ ledger = ledger, saved = saved, writer = writer, recent = {} }, Retention)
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
	older.f, older.p, older.next, older.nextn = older.f or between.f, older.p or between.p, between.next, between.nextn
end

-- Takes one closed list out: the ones that were counted from it are counted from the one after it.
local function drop(list, i)
	local gone = list[i]
	for j, back in ipairs(list) do if j ~= i and back.next == gone.t and back.nextn == gone.n then across(gone, back) end end
	tremove(list, i)
end

-- An open list was closed by `after`. Of each day the first one and the last one stay.
function Retention:Closed(seal, after, yield)
	if after.L.c > Retention.LONG then
		local key = seal.w .. seal.h
		local recent = self.recent[key] or {}
		self.recent[key], recent[#recent + 1] = recent, seal
		if #recent > Retention.RECENT then tremove(recent, 1) end
	end
	local shelves = self.saved.closed[seal.w]
	if not shelves then shelves = {} self.saved.closed[seal.w] = shelves end
	local list = shelves[seal.h]
	if not list then list = {} shelves[seal.h] = list end
	local day, today = self.ledger:Today(), 0
	for _, back in ipairs(list) do if back.day == day and not back.fell then today = today + 1 end end
	if today >= 2 then   -- the one before this is neither the first nor the last of the day
		for i, back in ipairs(list) do if back.day == day and not back.fell then drop(list, i) break end end
	end
	local add, remove = Seal.Differences(after.L, seal.L, yield)
	local gone = {}
	for leaf in pairs(remove) do gone[#gone + 1] = leaf end
	sort(gone)
	insert(list, 1, { day = day, t = seal.t, n = seal.n, g = seal.g, d = seal.d, o = seal.o, add = Seal.PageText(add), remove = #gone > 0 and gone or nil,
		next = after.t, nextn = after.n, fell = after.L.c * 2 < seal.L.c or nil, f = not same(seal.f, after.f) and seal.f or nil, p = not same(seal.p, after.p) and seal.p or nil })
end

-- The first list of `writer` on `shelf` after the stamp `t`, of those closed lately.
function Retention:Next(writer, shelf, t)
	for _, seal in ipairs(self.recent[writer .. shelf] or {}) do if seal.t > t then return seal end end
end

-- Rebuilds the closed list of `writer` on `shelf` with the stamp `t` (and the session `n`, when given), or nil and why.
-- Its signature says whether it is right: the caller verifies it.
function Retention:Back(writer, shelf, t, yield, n)
	for _, seal in ipairs(self.recent[writer .. shelf] or {}) do if seal.t == t and (n == nil or seal.n == n) then return seal end end
	local shelves, closed = self.saved.closed[writer], {}
	for _, back in ipairs(shelves and shelves[shelf] or {}) do closed[back.t .. ":" .. back.n] = back end
	local open = {}
	for _, seal in ipairs(self.ledger:OpenSeals(writer, shelf)) do open[seal.t .. ":" .. seal.n] = seal end
	local steps, at = {}, nil
	for _, back in pairs(closed) do if back.t == t and (n == nil or back.n == n) then at = back end end
	if not at then return nil, "none" end
	while at and #steps < 200 do   -- up to a list that is open now
		steps[#steps + 1] = { t = at.t, n = at.n, g = at.g, d = at.d, o = at.o, f = at.f, p = at.p, add = at.add, remove = at.remove }   -- as now: `across` may change it in a pause
		local key = at.next .. ":" .. at.nextn
		if open[key] then
			local from = open[key]
			for i = #steps, 1, -1 do
				local back, remove = steps[i], {}
				for _, leaf in ipairs(back.remove or {}) do remove[leaf] = true end
				local list, why = Seal.Edit(from.L, Seal.OpenPage(back.add), remove, yield)
				if not list then return nil, why end
				from = { w = writer, h = shelf, t = back.t, n = back.n, g = back.g, d = back.d, o = back.o, f = back.f or from.f, p = back.p or from.p, L = list }
			end
			return from
		end
		at = closed[key]
	end
	return nil, "gap"
end

-- The closed lists of `writer` on `shelf` that `wanted(back)` says yes to, rebuilt and proven by their own signature with the key
-- `pk`: the newest first, and none that one of them closes.
local function proven(self, writer, shelf, wanted, pk, guild, yield)
	local shelves, stamps, out, all = self.saved.closed[writer], {}, {}, {}
	for i, back in ipairs(shelves and shelves[shelf] or {}) do all[i] = back end   -- `wanted` may pause
	for _, back in ipairs(all) do if wanted(back) then stamps[#stamps + 1] = { back.t, back.n } end end
	sort(stamps, function(a, b) if a[1] ~= b[1] then return a[1] > b[1] end return a[2] > b[2] end)
	for _, s in ipairs(stamps) do
		local old = false
		for _, newer in ipairs(out) do if newer.t > s[1] and Seal.Knows(newer, s[2], s[1]) then old = true end end
		local seal = not old and self:Back(writer, shelf, s[1], yield, s[2])
		if seal and wanted(seal) and Seal.Verify(seal, pk, guild, yield) then out[#out + 1] = seal end
	end
	return out
end

-- The good ones of a revoked key (`good`: { [name] = true }), for Ledger:Revoke.
function Retention:Good(writer, shelf, good, pk, guild, yield)
	return proven(self, writer, shelf, function(list) return good[Seal.Name(list, yield)] == true end, pk, guild, yield)
end

-- The names of the last lists that the key signed at `t` or before, on all shelves, as the text that a revocation carries
-- (Authority:HeardRevocation), and how many did not fit. Who revokes holds these lists, so the others can have them from here.
function Retention:GoodNames(writer, t, pk, guild, yield)
	local names = {}
	for shelf in ipairs(Sets.SHELF) do
		local open, late = {}, false
		for _, seal in ipairs(self.ledger:OpenSeals(writer, shelf)) do if seal.t <= t then open[#open + 1] = seal else late = true end end
		for _, seal in ipairs(late and proven(self, writer, shelf, function(list) return list.t <= t end, pk, guild, yield) or {}) do
			local old = false
			for _, other in ipairs(open) do if other.t > seal.t and Seal.Knows(other, seal.n, seal.t) then old = true end end
			if not old then open[#open + 1] = seal end
		end
		for _, seal in ipairs(open) do names[#names + 1] = Seal.Name(seal) end
	end
	sort(names)
	local n = math.min(#names, Seal.GOOD)
	return concat(names, "", 1, n), #names - n
end

-- One pass over everything. Returns what went: { contents, lists, gaps }.
function Retention:Sweep(yield)
	local ledger, saved, today = self.ledger, self.saved, self.ledger:Today()
	local out, n = { contents = 0, lists = 0, gaps = 0 }, 0
	local function pause()
		n = n + 1
		if yield and n % Retention.STEP == 0 then yield() end
	end
	local function forget(leaf)
		ledger:DropRevision(leaf)
		saved.going[leaf] = nil
		out.contents = out.contents + 1
	end
	-- contents without a list
	local leaves, waiting, size = {}, {}, 0
	for leaf in pairs(ledger.revs) do leaves[#leaves + 1] = leaf pause() end
	for _, leaf in ipairs(leaves) do
		local rev = ledger.revs[leaf]
		if rev then
			local ended = rev.e and rev.e < today or ledger.host.gone ~= nil and ledger.host.gone(rev)
			if not ended and (ledger:Entry(leaf, rev) or ledger.endorsers[leaf]) then saved.going[leaf] = nil
			else
				local since = saved.going[leaf]
				if not since then since = today saved.going[leaf] = today end
				if today - since >= Retention.GRACE then forget(leaf)
				else
					local bytes = #(rev.b or "") + 250
					size = size + bytes
					local mine = waiting[rev.w]
					if not mine then mine = { bytes = 0 } waiting[rev.w] = mine end
					mine.bytes = mine.bytes + bytes
					mine[#mine + 1] = { leaf = leaf, since = since, bytes = bytes, rev = rev, ended = ended }
				end
			end
		end
		pause()
	end
	while size > Retention.GRACE_BYTES do
		local most
		for _, mine in pairs(waiting) do if not most or mine.bytes > most.bytes then most = mine end end
		if not most.sorted then
			sort(most, function(a, b) if a.since ~= b.since then return a.since > b.since end return a.leaf > b.leaf end)
			most.sorted = true
		end
		local w = tremove(most)
		if not w then break end
		most.bytes, size = most.bytes - w.bytes, size - w.bytes
		if w.ended or not (ledger:Entry(w.leaf, w.rev) or ledger.endorsers[w.leaf]) then forget(w.leaf) end   -- one that a list named in a pause stays
		pause()
	end
	for leaf in pairs(saved.going) do if not ledger.revs[leaf] then saved.going[leaf] = nil end pause() end
	-- closed lists
	for writer, shelves in pairs(saved.closed) do
		for shelf, list in pairs(shelves) do
			pause()   -- before it goes: `next` cannot go on from a key that went and whose place was taken in the pause
			for i = #list, 1, -1 do
				if today - list[i].day >= Retention.GRACE then
					drop(list, i)
					out.lists = out.lists + 1
				end
			end
			if #list == 0 then shelves[shelf] = nil end
		end
		if next(shelves) == nil then saved.closed[writer] = nil end
	end
	-- the own gaps: known, and nobody has them
	local here = {}
	for shelf, name in pairs(self.writer and Sets.SHELF or {}) do
		local gaps = {}
		-- who is no officer any more deleted what they wrote as one (Engine/Demoted.lua), and nobody can give it to them: no gap
		local asks = name ~= "officer" or ledger.host.officer(self.writer.key.writer, self.writer.host.author()) == true
		for leaf in pairs(asks and ledger:Entries(self.writer.key.writer, shelf) or {}) do   -- in one go: a list signed in a pause takes some out
			if not ledger.revs[leaf] then gaps[#gaps + 1] = leaf end
		end
		for _, leaf in ipairs(gaps) do
			here[leaf] = true
			local m = saved.missing[leaf]
			if not m then m = { 0, 0 } saved.missing[leaf] = m end
			if m[2] ~= today then m[1], m[2] = m[1] + 1, today end
			if m[1] > Retention.GAP then
				saved.missing[leaf] = nil
				self.writer:LeaveOut(leaf, shelf)
				out.gaps = out.gaps + 1
			end
		end
	end
	for leaf in pairs(saved.missing) do if not here[leaf] then saved.missing[leaf] = nil end pause() end
	return out
end
