-- Engine/Rules: what the modules say about a version that comes (M30.1, SPEC-29 §6.5): the part of Engine/Facade.lua that the engine asks,
-- through Engine/Node.lua. Lua 5.1. The engine is off.
--
--   Standing  its right is an officer's, because of what it says        Rule     may it be: yes, no, not known yet
--   Follows   may it come after the ones before it                      Within   does its author write too often
--   Ends      the day after which it is valid for nobody
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Facade = ns.Engine.Facade

local pairs, type, setmetatable = pairs, type, setmetatable
local Sets, Revision = ns.Engine.Sets, ns.Engine.Revision
local copy, dress, into, TOGETHER = Facade.Part.copy, Facade.Part.dress, Facade.Part.into, Facade.Part.TOGETHER

-- For the node: true when the right to write this version is an officer's because of what it says, in a set that members write.
function Facade:Standing(rev)
	local def = self.host.defs[TOGETHER[rev.s] or rev.s]
	if not def or not def.authority or rev.k == 1 or Sets.Standing(rev.s, rev.i) or Sets.Get(rev.s).shelf == "officer" then return false end
	local rec = Facade.Record(rev, Revision.Body(rev))
	return rec ~= nil and def.authority(rec) == true
end

-- The older versions of a record that this one speaks about: those it names, and its author's own. `all`: every older one that is here.
local function before(ledger, rev, all)
	local named, out = {}, {}
	for _, name in pairs(rev.r or {}) do named[name] = true end
	local tag = Revision.Tag(rev.s, rev.i)
	local function look(leaf)
		local old = ledger.revs[leaf]
		if old and old.s == rev.s and old.i == rev.i and old.t < rev.t and (all or named[Revision.Name(leaf)] or (old.w == rev.w and old.a == rev.a)) then
			out[leaf] = old
		end
	end
	-- also of those in no list: the version before is in none any more as soon as its writer replaced it, and its content stays for some days
	for leaf in pairs(ledger:Contents(rev.s, tag)) do look(leaf) end
	return out
end

-- What the module says about a record: true; false, and "right" when that is because two characters are not known as one player's; or
-- false and "wait" when it may be said later. Two records may wait for each other (a sold auction for the bid that won it, and that bid
-- for its auction): a module that asks for one that waits for another record gets it.  "Not known yet" is never a no (ENG-S3): the gate would remember it for a month.
local function asked(self, def, rec)
	local asks = self.asks
	if not asks then
		asks = setmetatable({}, { __index = self.host.store })
		self.asks = asks
		asks.SameAccount = function(_, a, b)
			local same
			if self.host.sameAccount then same = self.host.sameAccount(a, b) else same = self.host.store:SameAccount(a, b) end
			if same == nil then asks.unsure = true elseif not same then asks.apart = true end
			return same == true
		end
		asks.Get = function(_, set, id)
			local held = self.host.store:Get(set, id)
			if held or not self.aside[set] or not self.aside[set][id] then return held end
			return self.aside[set][id].rec
		end
	end
	local unsure, apart = asks.unsure, asks.apart   -- of who asks, when this is asked from inside another rule
	asks.unsure, asks.apart = false, false
	local ok, why = def.owner(rec, asks)
	unsure, apart, asks.unsure, asks.apart = asks.unsure, asks.apart, unsure, apart
	if ok then return true end
	if why == "wait" or unsure then return false, "wait" end
	return false, (apart or why == "left") and "right" or nil   -- "left": somebody who is not in the guild now and may come back
end

-- For the node: what the module of a set says about a version, true, false or nil (it waits for another record).
-- `always`: without what depends on a rank, which may change (the gate remembers a "no" of this kind for good).
function Facade:Rule(rev, always)
	if rev.s:sub(1, 1) == "_" then return true end   -- the engine's own sets have no module
	local def = self.host.defs[TOGETHER[rev.s] or rev.s]
	if not def then return nil end
	if not self.host.active(TOGETHER[rev.s] or rev.s) then return nil end
	local rec = Facade.Record(rev, rev.k ~= 1 and Revision.Body(rev) or nil)   -- a deletion too: not every record may be deleted
	if not rec then return false end
	dress(self, rec, TOGETHER[rev.s] or rev.s)
	-- a member's set where some of the contents are an officer's to write (the decision on a bank request): the same rule as today,
	-- looked at in the roster of now; Standing() below tells the engine, so that a former officer's decision is confirmed
	if not always and def.authority and not Sets.Standing(rev.s, rev.i) and Sets.Get(rev.s).shelf ~= "officer" and def.authority(rec) == true then
		local right = self.host.node.authority:Officer(rev.w, rev.a)
		if right ~= true then return right end
	end
	if def.observation then   -- NET-13: who says what it saw was there
		if rec.observer ~= rec.author or type(rec.pairs) ~= "table" then return false end
		local present = false
		for pair in pairs(rec.pairs) do if type(pair) == "string" and pair:find(rec.author, 1, true) then present = true end end
		if not present then return false end
	end
	if def.owner then
		local ok, why = asked(self, def, rec)
		if not ok and rev.k == 1 then
			-- a mark carries no content, and some modules look at it: then at what it deletes. Nothing of that here: not known
			why = "wait"
			for _, held in pairs(before(self.host.node.ledger, rev, true)) do
				local whole = held.k ~= 1 and Facade.Record(held, Revision.Body(held))
				if whole then
					whole.del, whole.author, whole.rev, whole.time = true, rec.author, rec.rev, rec.time
					ok, why = asked(self, def, whole)
					if ok then break end
				end
			end
		end
		if why == "wait" then
			if not always and rev.k ~= 1 then
				local of = into(self.aside, TOGETHER[rev.s] or rev.s)
				if not of[rev.i] or of[rev.i].t < rev.t then of[rev.i], self.fresh = { t = rev.t, rec = rec }, true end
			end
			return nil
		end
		if not ok then return false, why end
	end
	return self:Follows(rev, rec, def)
end

-- What a record may not change (the price of an auction, a closed order): the module's `transition`, asked about every version that
-- this one names, and about the older ones of the same author, or not naming them would be the way around it. A version that another
-- one replaced rightly in between is not in the way: the steps count one by one, as today. Nothing is said about versions whose
-- content is not here any more, as today for who comes in later.
Facade.FREE = { handbook = true }   -- its `transition` refuses nothing and remembers the other version: here State does that
Facade.CHAIN = 20                   -- versions one after the other that are followed
function Facade:Follows(rev, rec, def, depth)
	if not def.transition or Facade.FREE[rev.s] then return true end
	if rec.rev == 1 then rec = copy(rec) rec.rev = rev.t end   -- "nobody changed it" is not for the author to say: an older one is here
	depth = depth or 1
	local older = before(self.host.node.ledger, rev)
	for leaf, old in pairs(older) do
		local held = old.k ~= 1 and Facade.Record(old, Revision.Body(old)) or nil
		if held and not def.transition(held, rec) then
			local replaced, name = false, Revision.Name(leaf)
			for _, middle in pairs(older) do
				for _, n in pairs(middle ~= old and middle.r or {}) do
					if n == name and not replaced then
						replaced = middle.k == 1 or (depth < Facade.CHAIN and self:Follows(middle, Facade.Record(middle, Revision.Body(middle)), def, depth + 1))
					end
				end
			end
			if not replaced then return false end
		end
	end
	return true
end

-- For the gate: false while the author writes too often (the module's `rate`). The version is not refused: it is asked for again.
function Facade:Within(rev)
	local def = self.host.defs[TOGETHER[rev.s] or rev.s]
	if not def or not def.rate or rev.k == 1 then return true end
	local rec = Facade.Record(rev, Revision.Body(rev))
	return rec == nil or def.rate(rec) ~= false
end

-- The day after which a version is valid for nobody, as its module says it (`expires`), or nil: none. The module answers about a
-- moment, so the day is looked for: the first one at whose end it says yes. A rule that needs other records (the fourth season back)
-- may say nothing here and still hide the record in its pages.
Facade.FAR = 1000
function Facade:Ends(set, id, body, day)
	local def = self.host.defs[TOGETHER[set] or set]
	if not def or not def.expires or type(body) ~= "table" then return nil end
	local rec = copy(body)
	local t = math.floor(self.host.node.host.now())
	if Revision.Day(t) ~= day then t = day * 86400 end
	rec.id, rec.author, rec.rev, rec.time = id, self.host.node.host.me(), Revision.Stamp(t), t
	if TOGETHER[set] then rec.restricted = true end
	local function over(d) return def.expires(rec, (d + 1) * 86400) == true end
	if not over(day + Facade.FAR) then return nil end
	local low, high = day - 1, day + Facade.FAR   -- over(high) is true
	while high - low > 1 do
		local middle = math.floor((low + high) / 2)
		if over(middle) then high = middle else low = middle end
	end
	return math.max(high, day)
end
