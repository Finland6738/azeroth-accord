-- Engine/Gate: the only way in (M28.6, SPEC-29 §6.1, §10.6). Lua 5.1. On since M31.4.
--
-- Everything that another client sent passes here, in this order, the cheap questions first:
--   shape -> is it needed? -> signature -> key -> list -> right -> ledger
-- and gets one of three answers, each with a reason that is counted:
--   "taken"
--   "wait"     not now: the guild is in doubt, the list that names it is not here, a right is not known yet, the queue is full.
--              Nothing is lost: what waits is saved or asked for again
--   "refused"  it will not change: it is remembered for REMEMBER days and not asked for again (ENG-F9)
-- Only a FALSE SIGNATURE counts against who sent it: nobody honest forwards a list without checking it. A revision that no list
-- names proves nothing (lists travel at different moments), and neither does one without the right (#666).
--
-- The host: ledger, authority, guild() the 9 bytes, may(what) (Engine/Guild.lua), now() server seconds, clock() seconds,
-- officer() true when this client's character is an officer, rule(rev) optional: false when the module of the set says that a
-- record can never be right (with "right" when that depends on whose characters are whose, which may change), within(rev) optional: false when its author writes more often than the module of the set allows,
-- taken(rev, leaf, name) optional: told of each revision that entered (`name`: who brought it; nil: it waited here for its list).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Gate = {}
Gate.__index = Gate
ns.Engine.Gate, ns.modules = Gate, ns.modules or {}
ns.modules.EngineGate = Gate

local type, pairs, ipairs, next, setmetatable = type, pairs, ipairs, next, setmetatable
local Bytes, Sets, Revision, Seal, Keys = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Keys

Gate.FUTURE = 300            -- seconds a stamp may be ahead of this client's server clock
Gate.FALSE = 10              -- false signatures before a sender is not listened to ...
Gate.DEAF = 600              -- ... for these seconds
Gate.CHECKS = 16             -- lists of one sender checked at the same time
Gate.STRANGERS = 400         -- writers nobody speaks for
Gate.NEW_WRITERS = 100       -- of them from one sender in an hour
Gate.WAITING = 1000          -- revisions whose list is not here yet
Gate.WAITING_BYTES = 524288
Gate.REFUSED = 1000          -- refused revisions remembered
Gate.REMEMBER = 30           -- days

-- `saved`: the parts `refused` ({ [leaf] = { reason, day, writer } }) and `waiting` ({ [leaf] = { rev, day } }) of the vault.
function Gate.New(host, refused, waiting)
	local self = setmetatable({ host = host, refused = refused or {}, waiting = waiting or {}, senders = {}, stats = { taken = {}, wait = {}, refused = {}, sets = {} } }, Gate)
	self.nRefused, self.nWaiting, self.waitBytes = 0, 0, 0
	for _ in pairs(self.refused) do self.nRefused = self.nRefused + 1 end
	for leaf, w in pairs(self.waiting) do if not Sets.Get(w[1].s) then self.waiting[leaf] = nil end end   -- an older version opens the file
	for _, w in pairs(self.waiting) do self.nWaiting, self.waitBytes = self.nWaiting + 1, self.waitBytes + #(w[1].b or "") + 200 end
	return self
end

-- `rev`, of a refused revision: counted by set and reason for /accord debug, and told to the Store (`host.refused`, M30.5).
local function answer(self, what, word, reason, rev)
	local key = what .. (reason and " " .. reason or "")
	self.stats[word][key] = (self.stats[word][key] or 0) + 1
	local set = word == "refused" and reason ~= "again" and reason ~= "deaf" and type(rev) == "table" and rev.s
	if type(set) == "string" then
		set = set == "bank!" and "bank" or set
		local by = self.stats.sets[set] or {}
		self.stats.sets[set], by[reason] = by, (by[reason] or 0) + 1
		if self.host.refused then self.host.refused(set, reason) end
	end
	return word, reason
end

local function sender(self, name)
	local s = self.senders[name]
	if not s then s = { lies = 0, checking = 0, new = 0, hour = 0 } self.senders[name] = s end
	return s
end

-- true while nothing of this sender is listened to.
function Gate:Deaf(name)
	local s = self.senders[name]
	if not s or not s.deaf then return false end
	if self.host.clock() >= s.deaf then s.deaf, s.lies = nil, 0 return false end
	return true
end

local function lied(self, name)
	local s = sender(self, name)
	s.lies = s.lies + 1
	if s.lies >= Gate.FALSE then s.deaf = self.host.clock() + Gate.DEAF end
end

local function forget(self, leaf)
	if self.refused[leaf] then self.refused[leaf] = nil self.nRefused = self.nRefused - 1 end
end

local function remember(self, leaf, reason, writer)
	local day = Revision.Day(self.host.now())
	if not self.refused[leaf] then
		if self.nRefused >= Gate.REFUSED then
			local oldest, when
			for id, r in pairs(self.refused) do if not when or r[2] < when then oldest, when = id, r[2] end end
			forget(self, oldest)
		end
		self.nRefused = self.nRefused + 1
	end
	self.refused[leaf] = { reason, day, writer }
end

-- true when the revision was refused for a reason that has not changed: nobody asks for it again. What had no right counts
-- again once a present officer confirms it.
function Gate:IsRefused(leaf)
	local r = self.refused[leaf]
	if r and r[1] == "right" and self.host.ledger:EndorsedNow(leaf) then forget(self, leaf) return false end
	return r ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- An announcement, a revocation
---------------------------------------------------------------------------------------------------------------------
-- `from`: the GUID that the game's server and the roster give for the sender; `name`: the sender as the game writes it.
function Gate:Intro(intro, from, name, yield)
	if not self.host.may("take") then return answer(self, "intro", "wait", "guild") end
	if self:Deaf(name) then return answer(self, "intro", "refused", "deaf") end
	if not from then return answer(self, "intro", "wait", "roster") end
	if type(intro) == "table" and intro.c == from and type(intro.k) == "string" then   -- known already: no signature to check
		local pk = Bytes.FromText(intro.k)
		local w = pk and #pk == 32 and self.host.authority.writers[Revision.Writer(pk)]
		if w and w.chars[from] then
			self.host.authority:Heard(Revision.Writer(pk), pk, from)
			return answer(self, "intro", "taken", "again")
		end
	end
	local writer, pk = Keys.CheckIntro(intro, self.host.guild(), from, yield)
	if not writer then
		if pk == "signature" then lied(self, name) end
		return answer(self, "intro", "refused", pk)
	end
	local ok, why = self.host.authority:Heard(writer, pk, from)
	if ok == nil then return answer(self, "intro", "wait", why) end
	return answer(self, "intro", "taken")
end

---------------------------------------------------------------------------------------------------------------------
-- Lists
---------------------------------------------------------------------------------------------------------------------
-- true when a list could be new here: asked before any work on it.
function Gate:Needs(writer, shelf, t, n)
	local till = self.host.authority:RevokedAt(writer)
	if till and t > till then return false, "revoked" end
	for _, open in ipairs(self.host.ledger:OpenSeals(writer, shelf)) do
		if open.t == t and open.n == n then return false, "same" end
		if open.t > t and Seal.Knows(open, n, t) then return false, "old" end
	end
	return true
end

local function strangers(self)
	local n = 0
	for _, w in pairs(self.host.authority.writers) do if next(w.chars) == nil then n = n + 1 end end
	return n
end

-- A whole list (rebuilt by Engine/Exchange.lua from what is here and what came). `pk`: the bytes of the public key, when it came
-- with it. `guessed`: it was rebuilt on a list that is here, which may not be the one the sender meant: then a signature that does
-- not match is nobody's lie, and the whole list is to be asked for.
function Gate:List(seal, pk, name, yield, guessed)
	local host = self.host
	if not host.may("take") then return answer(self, "list", "wait", "guild") end
	if self:Deaf(name) then return answer(self, "list", "refused", "deaf") end
	if type(seal) ~= "table" or not Bytes.IsText(seal.w, Revision.WRITER) or type(seal.t) ~= "number" or type(seal.n) ~= "number"
		or not Sets.SHELF[seal.h] or not Bytes.IsText(seal.g, 86) then return answer(self, "list", "refused", "shape") end
	if Revision.Time(seal.t) > host.now() + Gate.FUTURE then return answer(self, "list", "wait", "future") end
	local needed, why = self:Needs(seal.w, seal.h, seal.t, seal.n)
	if not needed then return answer(self, "list", why == "revoked" and "refused" or "taken", why) end
	if not host.ledger:Allows(seal, yield) then return answer(self, "list", "refused", "revoked") end
	local known = host.authority:PublicKey(seal.w)
	pk = known or pk
	if not pk or #pk ~= 32 then return answer(self, "list", "wait", "key") end
	local s = sender(self, name)
	if not known then
		local hour = math.floor(host.clock() / 3600)
		if s.hour ~= hour then s.hour, s.new = hour, 0 end
		if s.new >= Gate.NEW_WRITERS or strangers(self) >= Gate.STRANGERS then return answer(self, "list", "wait", "strangers") end
	end
	if s.checking >= Gate.CHECKS then return answer(self, "list", "wait", "busy") end
	s.checking = s.checking + 1
	local ok, bad = Seal.Verify(seal, pk, host.guild(), yield)
	s.checking = s.checking - 1
	if not ok then
		if guessed then return answer(self, "list", "wait", "base") end
		if bad == "signature" or bad == "writer" then lied(self, name) end
		return answer(self, "list", "refused", bad)
	end
	if not host.may("take") then return answer(self, "list", "wait", "guild") end   -- the guild became uncertain meanwhile
	if not known then
		if ns.Ed25519.CheckKey(pk, yield) ~= true then return answer(self, "list", "refused", "key") end
		host.authority:Know(seal.w, pk)
		s.new = s.new + 1
	end
	local did = host.ledger:AddSeal(seal, yield)
	if did == "full" then return answer(self, "list", "wait", "full") end
	if did == "new" then self:Retry(seal.w, seal.h, yield) end
	return answer(self, "list", "taken", did ~= "new" and did or nil)
end

---------------------------------------------------------------------------------------------------------------------
-- Revisions
---------------------------------------------------------------------------------------------------------------------
-- The right of a revision that a list names: "taken", or why not. An officer's client keeps also what has no right now: a late
-- change of a former officer is for the officers to look at (SPEC-29 §10.4).
local function judge(self, rev, leaf, name)
	local host = self.host
	local fine, why = true, nil
	if host.rule then fine, why = host.rule(rev) end
	if fine == false then
		why = why == "right" and why or "rule"
		remember(self, leaf, why, rev.w)
		return "refused", why
	end
	local right = host.ledger:Authorised(leaf, rev)
	if right == false and not (host.authority:Standing(rev) and host.officer()) then
		remember(self, leaf, "right", rev.w)
		return "refused", "right"
	end
	local did
	did, why = host.ledger:AddRevision(rev, leaf)
	if not did then
		if why == "entry" then remember(self, leaf, "entry", rev.w) return "refused", "entry" end
		return "wait", why
	end
	forget(self, leaf)
	if host.taken then host.taken(rev, leaf, name) end
	return "taken", right == nil and "right not known" or did == "same" and "same" or nil
end

Gate.Part = { judge = judge }   -- for Engine/Away.lua

local function hold(self, rev, leaf)
	if self.waiting[leaf] then return end
	local size = #(rev.b or "") + 200
	while self.nWaiting > 0 and (self.nWaiting >= Gate.WAITING or self.waitBytes + size > Gate.WAITING_BYTES) do
		local oldest, when
		for id, w in pairs(self.waiting) do if not when or w[2] < when or (w[2] == when and w[1].t < self.waiting[oldest][1].t) then oldest, when = id, w[2] end end
		self:Drop(oldest)
	end
	self.waiting[leaf] = { rev, Revision.Day(self.host.now()) }
	self.nWaiting, self.waitBytes = self.nWaiting + 1, self.waitBytes + size
end

function Gate:Drop(leaf)
	local w = self.waiting[leaf]
	if not w then return end
	self.waiting[leaf] = nil
	self.nWaiting, self.waitBytes = self.nWaiting - 1, self.waitBytes - #(w[1].b or "") - 200
end

-- A revision. Its leaf is worked out here, so nobody can say what it is. `done`: the leaf, when Engine/Exchange.lua just worked it out
-- from these same contents. Returns the word, the reason and the leaf.
function Gate:Revision(rev, name, yield, done)
	local host = self.host
	if not host.may("take") then return answer(self, "revision", "wait", "guild") end
	if self:Deaf(name) then return answer(self, "revision", "refused", "deaf") end
	local ok, bad = Revision.Check(rev)
	if ok then ok, bad = Revision.CheckBody(rev) end
	if not ok then return answer(self, "revision", "refused", bad, rev) end
	local leaf = done or Revision.Leaf(rev, yield)
	if not leaf then return answer(self, "revision", "wait", "no bit library") end
	if host.ledger.revs[leaf] then answer(self, "revision", "taken", "same") return "taken", "same", leaf end
	if self:IsRefused(leaf) then answer(self, "revision", "refused", "again") return "refused", "again", leaf end
	if not host.ledger:IsListed(leaf, rev) then
		if not rev.e or rev.e >= Revision.Day(host.now()) then hold(self, rev, leaf) end
		answer(self, "revision", "wait", "unlisted")
		return "wait", "unlisted", leaf
	end
	if host.within and host.within(rev) == false then   -- its author writes too often: asked for again, later and later
		answer(self, "revision", "wait", "rate")
		return "wait", "rate", leaf
	end
	local word, why = judge(self, rev, leaf, name)
	answer(self, "revision", word, why, rev)
	return word, why, leaf
end

-- A list came: the revisions of this writer that waited for it are tried again. After each pause looked at anew: in a fight security goes on meanwhile.
function Gate:Retry(writer, shelf, yield)
	local ready = {}
	for leaf, w in pairs(self.waiting) do
		if w[1].w == writer and Sets.SHELVES[Sets.Get(w[1].s).shelf] == shelf and self.host.ledger:IsListed(leaf, w[1]) then ready[#ready + 1] = leaf end
	end
	for _, leaf in ipairs(ready) do
		local w = self.waiting[leaf]
		if w and self.host.ledger:IsListed(leaf, w[1]) then
			self:Drop(leaf)
			local word, why = judge(self, w[1], leaf)
			answer(self, "revision", word, why, w[1])
			if yield then yield() end
		end
	end
end

-- The roster, the keys or somebody's characters changed: what was refused only for its right may be asked for again. `writer` nil: all
-- of them. Returns how many.
function Gate:Reconsider(writer)
	local n = 0
	for leaf, r in pairs(self.refused) do
		if r[1] == "right" then
			if not writer or r[3] == writer then forget(self, leaf) n = n + 1 end
		end
	end
	return n
end

-- Forgets what is too old. Only while the guild is confirmed (the caller asks).
function Gate:Sweep()
	local today = Revision.Day(self.host.now())
	for leaf, r in pairs(self.refused) do if today - r[2] >= Gate.REMEMBER then forget(self, leaf) end end
	for leaf, w in pairs(self.waiting) do if today - w[2] >= Gate.REMEMBER then self:Drop(leaf) end end
	for name, s in pairs(self.senders) do if s.lies == 0 and s.checking == 0 and not s.deaf then self.senders[name] = nil end end
end

function Gate:DebugLines()
	local out = { ("gate: %d refused remembered, %d revision(s) wait for a list (%.0f KB)"):format(self.nRefused, self.nWaiting, self.waitBytes / 1024) }
	for _, word in ipairs({ "taken", "wait", "refused" }) do
		local parts = {}
		for what, n in pairs(self.stats[word]) do parts[#parts + 1] = what .. " " .. n end
		table.sort(parts)
		out[#out + 1] = "  " .. word .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing")
	end
	return out
end
