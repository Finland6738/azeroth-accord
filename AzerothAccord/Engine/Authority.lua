-- Engine/Authority: which key speaks for which character, and who has the right to write (M28.4, M28.5, SPEC-29 §10.3, §10.4).
-- Lua 5.1. The engine is off.
--
-- Two things are certain, and both come from the game's server: who is sending a message now, and who is in the guild with
-- which rank now. Everything here is one step away from them:
--   first hand     a character announced the key itself (Engine/Keys.lua): this client heard it
--   confirmed      officers who are in the roster now, whose own keys this client heard FIRST HAND, say so (the set `_bind`):
--                  one for a member's key, the Guild Master or two different ones for the key of an officer (owner, 2026-12-13).
--                  Never a chain
-- "Not known yet" is an answer of its own: what depends on it waits (ENG-S3). Nothing here depends on what this client
-- accepted before (ENG-S7).
--
-- A key is REVOKED from a moment on, and the revocation NAMES its last good lists (Seal.Name): only these stay good. The moment
-- alone would not do, because who has the key can date a new list back. A revocation counts
-- when it is heard from the character itself, or when who may confirm the key signs it (the set `_revoke`). The signature of
-- another key of the same character is not enough: the stolen key could revoke the good one (ENG-S8).
--
-- The host: roster (Engine/Roster.lua), today() a day, sameAccount(guidA, guidB) true / false / nil (the mutual list of NET-10),
-- rule(rev) optional: true / false / nil from the module of the set, after the rule of the registry said yes; writers(rev)
-- optional: the same for the sets of chosen ranks (without it only officers); standing(rev) optional: true when this revision of
-- a members' set needs an officer (the decision on a bank request).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Authority = {}
Authority.__index = Authority
ns.Engine.Authority, ns.modules = Authority, ns.modules or {}
ns.modules.EngineAuthority = Authority

local type, pairs, ipairs, next, setmetatable = type, pairs, ipairs, next, setmetatable
local min, sub = math.min, string.sub
local Bytes, Sets, Revision, Seal = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal
local NONE = {}

Authority.KEYS = 4            -- keys of one character that count because it said so; a fifth needs an officer ...
Authority.RECENT = 30         -- ... while the others were heard in these days: an old key, of a file that was lost, keeps what it wrote and no place
Authority.ASKED = 1           -- days between two such keys of one character that an officer's client confirms: a flood of them gets one a day
Authority.ENOUGH = 2          -- an officer's client adds its confirmation while fewer present officers gave one
Authority.NAMES = 200         -- names of good lists kept for one revoked key: a character that goes on revoking adds no more
Authority.UNCONFIRMED = 30    -- days a writer nobody speaks for is remembered

-- `writers`: the saved { [writer] = { pk = text, chars = { [guid] = day heard }, asks = { [guid] = day } (one key too many: it speaks for
-- nobody until an officer confirms it), till = stamp or nil (revoked), good = { [name of a list] = true } and by = the character that said so,
-- seen = day } }.
function Authority.New(host, writers)
	return setmetatable({ host = host, writers = writers or {}, said = { _bind = {}, _revoke = {} }, ledger = nil,
		count = 0 }, Authority)   -- count: grows when the known writers change
end

-- The ledger whose records are asked for confirmations and revocations: to be given once, before it is loaded.
function Authority:Attach(ledger) self.ledger = ledger end

---------------------------------------------------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------------------------------------------------
-- A public key that came with a list: kept, so that the list can be checked. It speaks for nobody yet.
function Authority:Know(writer, pk)
	local w = self.writers[writer]
	if not w then
		w = { pk = Bytes.ToText(pk), chars = {}, seen = self.host.today() }
		self.writers[writer] = w
		self.count = self.count + 1
	end
	return w
end

function Authority:PublicKey(writer)
	local w = self.writers[writer]
	return w and Bytes.FromText(w.pk) or nil
end

-- A character announced its key itself (Keys.CheckIntro said so). Returns true when it is new; false when known; nil and
-- "keys" when the character has too many already: then only the last one that it announced is kept beside them, and an officer's client
-- confirms it (ToConfirm). Nothing of this pushes out a key that counts. `own`: the key of this computer always speaks for its player here.
function Authority:Heard(writer, pk, guid, own)
	local w, today = self.writers[writer], self.host.today()
	if w and w.chars[guid] then w.chars[guid] = today return false end
	local n = 0
	for id, other in pairs(self.writers) do
		if id ~= writer and other.chars[guid] and today - other.chars[guid] < Authority.RECENT and not self:RevokedAt(id) then n = n + 1 end
	end
	if n >= Authority.KEYS and not own and not self:Confirmed(writer, guid) then
		for id, other in pairs(self.writers) do
			if id ~= writer and other.asks and other.asks[guid] then
				other.asks[guid] = nil
				if next(other.asks) == nil then other.asks = nil end
				if next(other.chars) == nil and not other.asks and not (self.ledger and self.ledger.seals[id]) then self.writers[id] = nil self.count = self.count + 1 end
			end
		end
		w = self:Know(writer, pk)
		w.asks = w.asks or {}
		w.asks[guid] = today
		return nil, "keys"
	end
	w = self:Know(writer, pk)
	w.chars[guid] = today
	if w.asks then w.asks[guid] = nil end
	if w.asks and next(w.asks) == nil then w.asks = nil end
	return true
end

-- A record of `_bind` or `_revoke` came or went: its id is "<writer>:<character>:<who says it>".
function Authority:Said(leaf, rev, there)
	local said = self.said[rev.s]
	if not said then return end
	local writer, guid, by = rev.i:match("^([%w+/]+):(Player%-%d+%-%x+):([%w+/]+)$")
	if not writer or by ~= rev.w then return end   -- one writes only for oneself
	local leaves = said[writer]
	if there then
		if not leaves then leaves = {} said[writer] = leaves end
		leaves[leaf] = guid
	elseif leaves then
		leaves[leaf] = nil
		if next(leaves) == nil then said[writer] = nil end
	end
end

-- Adds to `good` the names of lists in the text of a revocation (12 characters each). What is not such a text names none.
local function names(good, text)
	if type(text) ~= "string" or #text % 12 ~= 0 or #text > 12 * Seal.GOOD then return end
	for i = 1, #text, 12 do
		local name = sub(text, i, i + 11)
		if Bytes.IsText(name, 12) then good[name] = true end
	end
end

-- Who of the present officers whose key was heard first hand says so about (writer, guid): the number of different people,
-- whether the Guild Master is one, the lowest stamp in the records, and the good lists they name.
local function voices(self, set, writer, guid)
	local people, n, master, stamp, good = {}, 0, false, nil, {}
	for leaf, about in pairs(self.said[set][writer] or {}) do
		local rev = self.ledger and self.ledger.revs[leaf]
		if about == guid and rev and self.ledger:Entry(leaf, rev) then
			local by = self.writers[rev.w]
			if by and by.chars[rev.a] and self.host.roster:Member(rev.a) == "officer" and (not self:RevokedAt(rev.w) or rev.t <= self:RevokedAt(rev.w)) then
				local known = people[rev.w]
				for other in pairs(people) do if not known and self.host.sameAccount(people[other], rev.a) then known = true end end
				if not known then people[rev.w] = rev.a n = n + 1 end
				if self.host.roster:Rank(rev.a) == 0 then master = true end
				local body = Revision.Body(rev)
				if body and type(body.t) == "number" then
					stamp = stamp and min(stamp, body.t) or body.t
					names(good, body.g)
				end
			end
		end
	end
	return n, master, stamp, good
end

local function enough(self, guid, n, master)
	if n == 0 then return false end
	local rank = self.host.roster:Member(guid)
	if rank == "officer" then return master or n >= 2 end
	if rank == "unknown" then return (master or n >= 2) and true or nil end   -- perhaps an officer: the stricter rule
	return true
end

-- true when enough officers confirm that the key speaks for the character; nil when it depends on a rank not known yet.
function Authority:Confirmed(writer, guid)
	if self.asking then return false end   -- a confirmation is never confirmed by another: one step only
	self.asking = true
	local n, master = voices(self, "_bind", writer, guid)
	self.asking = nil
	return enough(self, guid, n, master)
end

-- Does the key speak for the character? True, or nil: not known. Never "no": only the server could say that.
function Authority:Speaks(writer, guid)
	local w = self.writers[writer]
	if w and w.chars[guid] then return true end
	return self:Confirmed(writer, guid) or nil
end

-- true when this officer's client confirmed another key of the character in the last days: a key too many has to wait.
local function lately(self, me, guid)
	for _, leaves in pairs(self.said._bind) do
		for leaf, about in pairs(leaves) do
			local rev = about == guid and self.ledger.revs[leaf]
			if rev and rev.w == me and self.host.today() - Revision.Day(Revision.Time(rev.t)) < Authority.ASKED then return true end
		end
	end
	return false
end

-- What this officer's client should confirm: { { writer, guid }, ... } heard first hand, of characters in the guild, that
-- fewer than ENOUGH present officers confirmed and not this one.
function Authority:ToConfirm(me)
	local out = {}
	for writer, w in pairs(self.writers) do
		if writer ~= me and not self:RevokedAt(writer) then
			local guids = {}
			for guid in pairs(w.chars) do guids[guid] = true end
			for guid in pairs(w.asks or {}) do if not lately(self, me, guid) then guids[guid] = true end end
			for guid in pairs(guids) do
				local rank = self.host.roster:Member(guid)
				if rank == "officer" or rank == "member" then
					local mine = self.ledger:Heads("_bind", writer .. ":" .. guid .. ":" .. me)[1]
					if not mine and voices(self, "_bind", writer, guid) < Authority.ENOUGH then out[#out + 1] = { writer = writer, guid = guid } end
				end
			end
		end
	end
	return out
end

-- The keys that speak for one of `mine` (a list of GUIDs) and are not `own` nor accepted by the player: { { writer, guid } }.
function Authority:Strangers(mine, own, accepted)
	local out = {}
	for _, guid in ipairs(mine) do
		for writer in pairs(self.writers) do
			if writer ~= own and not (accepted and accepted[writer]) and not self:RevokedAt(writer) and self:Speaks(writer, guid) then
				out[#out + 1] = { writer = writer, guid = guid }
			end
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Revocation
---------------------------------------------------------------------------------------------------------------------
-- The character `guid` (from the game's server) revokes a key that speaks for it, from the stamp `t` on: 0 = all of it. `good`:
-- the names of its last good lists (Retention:GoodNames). Returns true when it counts, and true again when it says something new. Of two revocations the earlier moment
-- counts; a list that only the later one named is then too young.
function Authority:HeardRevocation(writer, guid, t, good)
	if type(t) ~= "number" or not (t >= 0) or not self:Speaks(writer, guid) then return false end
	local w = self.writers[writer]
	if not w then return false end
	local all, n, news = w.good or {}, 0, not w.till or t < w.till
	if news then w.till, w.by = t, guid end
	for _ in pairs(all) do n = n + 1 end
	if n < Authority.NAMES then
		names(all, good)
		for _ in pairs(all) do n = n - 1 end
		news = news or n < 0
	end
	w.good = all
	return true, news
end

-- The stamp after which the key is worth nothing and the names of the lists that stay good, or nil when the key is good.
function Authority:RevokedAt(writer)
	local w = self.writers[writer]
	local till, good = w and w.till, w and w.good or NONE
	if self.said._revoke[writer] and not self.asking then
		self.asking = true
		for _, guid in pairs(self.said._revoke[writer]) do
			local n, master, stamp, named = voices(self, "_revoke", writer, guid)
			if stamp and enough(self, guid, n, master) then
				till = till and min(till, stamp) or stamp
				for name in pairs(good) do named[name] = true end
				good = named
			end
		end
		self.asking = nil
	end
	if till then return till, good end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Rights
---------------------------------------------------------------------------------------------------------------------
-- Is the character, speaking through this key, an officer of the roster of now? True, false, or nil: not known.
function Authority:Officer(writer, guid)
	local rank = self.host.roster:Member(guid)
	if rank == "member" or rank == "gone" then return false end
	if rank == "unknown" or not self:Speaks(writer, guid) then return nil end
	return true
end

-- May the writer of this revision write it, by the rule of its set and the roster of now?
function Authority:Rights(rev)
	if self:Speaks(rev.w, rev.a) ~= true then return nil end
	local who, right = Sets.Who(rev.s, rev.i), nil
	if who == "officers" then right = self:Officer(rev.w, rev.a)
	elseif who == "writers" then
		right = self:Officer(rev.w, rev.a)
		if right ~= true and self.host.writers then
			local chosen = self.host.writers(rev)
			if chosen or right == false then right = chosen end   -- the module's "no" for a rank that is not known is no "no" (ENG-S3)
		end
	elseif who == "account" then
		local owner = rev.i:match("Player%-%d+%-%x+")
		if not owner then right = false
		elseif owner == rev.a or self:Speaks(rev.w, owner) then right = true
		else right = self.host.sameAccount(owner, rev.a) end
	else right = self.host.roster:Member(rev.a) ~= "unknown" or nil end   -- "member": also one who left: the set says how long
	if right == true and self.host.rule then return self.host.rule(rev) end
	return right
end

-- false when the writer is known to speak only for plain members, and the set is the officers': what it claims there is not
-- missed, and nobody asks for it.
function Authority:Plausible(writer, set)
	local def, w = Sets.Get(set), self.writers[writer]
	if not def or def.who ~= "officers" or def.whoOf or not w or next(w.chars) == nil then return true end
	for guid in pairs(w.chars) do if self.host.roster:Member(guid) ~= "member" then return true end end
	return false
end

-- true when the right to write this revision can be lost with a rank (Writer:Judge, the endorsements).
function Authority:Standing(rev)
	return Sets.Standing(rev.s, rev.i) or (self.host.standing ~= nil and self.host.standing(rev) == true)
end

Authority.Voices, Authority.Enough = voices, enough   -- for Engine/Revoke.lua

-- Forgets the keys that speak for nobody and that no list here needs. Returns how many.
function Authority:Sweep()
	local today, n = self.host.today(), 0
	for writer, w in pairs(self.writers) do
		if next(w.chars) == nil and not self.said._bind[writer] and not (self.ledger and self.ledger.seals[writer])
			and today - (w.seen or today) >= Authority.UNCONFIRMED then
			self.writers[writer] = nil
			n, self.count = n + 1, self.count + 1
		end
	end
	return n
end
