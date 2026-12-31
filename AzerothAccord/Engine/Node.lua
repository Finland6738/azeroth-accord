-- Engine/Node: the parts of the new sync engine put together for one guild (M29.2, SPEC-29 §6). Lua 5.1.
--
-- It only connects: who tells whom, and when. Every rule is in the parts. Heavy work goes through host.job, a job of the
-- executor; nothing here reads the game.
--
-- The host: g (the tables of Engine/Vault.lua), key { pk, seed, writer } or nil (then this client only listens), guildKey text,
-- now() server seconds, clock() seconds, random() in 0..1, me() the own GUID, send(prefix, text, dist, target) -> code, hold()
-- true while only what security needs may go out, blocked() while nothing may (not given: as hold), away() optional: true in an instance, on a flight, in a vehicle (Engine/Away.lua), closed() optional: true until OFFICER was seen to carry messages, may(what) (Engine/Guild.lua), roster (Engine/Roster.lua), guidOf(sender) the GUID of a
-- sender by the roster, online() clients heard lately, wants(set, writer) true when the player asked for what this writer has of the
-- set, paged() true once a page that needs the shelf `page` was opened, job(label, fn, always), intro(yield)
-- the announcement of this key (Engine/Keys.lua), and those of Engine/Authority.lua and Engine/Writer.lua that come from the
-- modules: sameAccount, rule, writers, standing, ends; gone(rev) and allGone(writer, set) of who left (Engine/Left.lua). changed(set, tag), known() (a new key), came(rev, sender) and event(name, ...) are
-- told what happens. yield optional: the job that makes the node, which reads the whole file.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Node = {}
Node.__index = Node
ns.Engine.Node, ns.modules = Node, ns.modules or {}
ns.modules.EngineNode = Node

local pairs, ipairs, setmetatable = pairs, ipairs, setmetatable
local Eng = ns.Engine
local Sets, Revision, Seal = Eng.Sets, Eng.Revision, Eng.Seal

Node.BATCH = 5               -- seconds: the changes of this time go in one list
Node.CARE = 60               -- seconds between two looks at keys, confirmations and endorsements
Node.ANSWERS = 2             -- officers who announce their key to a newcomer
Node.WHO = { 60, 21600 }     -- seconds: the wait before the same key is asked for again, and its longest
Node.WHOS = 40               -- keys in one question
Node.INTRO_EVERY = 30        -- seconds between two announcements of the own key, however many ask
Node.CONFIRM = { 30, 900 }   -- seconds an officer's client waits before it confirms a key: the others hear the first ones and stop
Node.CONFIRMS = 30           -- keys confirmed in one look, those that waited longest: so many go with their list in one message. Over 43 the others need the whole list
Node.AUDIENCE = { [1] = "GUILD", [2] = "GUILD", [3] = "OFFICER" }

function Node.New(host)
	local g = host.g
	local self = setmetatable({ host = host, g = g, clock = host.clock, random = host.random, online = host.online, paged = host.paged, event = host.event,
		gossip = {}, exchanges = {}, whoAsked = {}, confirmAt = {} }, Node)
	self.job = function(label, fn, always) return host.job("engine " .. label, fn, always) end   -- always: security's (M39.2), in a fight too
	self.blocked = host.blocked or host.hold
	self.wants = function(set, writer) return host.wants(set, writer) or self.byHand ~= nil and self.byHand.set == set or Sets.Get(set).everybody == true and not self.keeps(set) end
	-- a change made while one is here arrives at once in any case (SPEC-29 §9.2), in the pages' sets too: their notices need it
	local since = host.now()
	self.fresh = function(set, stamp) local def = Sets.Get(set) return def ~= nil and def.shelf == "page" and Revision.Time(stamp) >= since end
	-- the officers' clients keep everything of the pages for the others, taken slowly: what a member wrote can be seen when they are away (Q459)
	self.keeps = function(set) local def = Sets.Get(set) return def ~= nil and def.shelf == "page" and self:IsOfficer() end
	self.guild = Seal.Guild(host.guildKey)
	local authority = Eng.Authority.New({ roster = host.roster, today = function() return Revision.Day(host.now()) end, sameAccount = host.sameAccount,
		rule = host.rule, writers = host.writers, standing = host.standing }, g.writers)
	self.authority = authority
	local function officersOnly(set, id) return Sets.Standing(set, id) end
	local ledger
	local lhost = { now = host.now, guild = self.guild, random = function(n) return math.floor(host.random() * n) end, author = host.me,
		officer = function(writer, guid) return authority:Officer(writer, guid) end, rights = function(rev) return authority:Rights(rev) end,
		plausible = function(writer, set) return authority:Plausible(writer, set) and not (host.allGone and host.allGone(writer, set)) end, gone = host.gone, limit = function(writer) return authority:RevokedAt(writer) end,
		officersOnly = officersOnly, standing = function(rev) return authority:Standing(rev) end,
		ends = host.ends or function(set, _, _, day) local days = Sets.Get(set).days return days and day + days or nil end,
		content = function(leaf, rev, there) authority:Said(leaf, rev, there) end,
		took = function(leaf, _, writer) if self.writer then self.writer:Took(leaf, writer) end end,
		closed = function(old, new) if self.keep then self.keep:Closed(old, new) end end,
		changed = host.changed }
	ledger = Eng.Ledger.New(lhost, g)
	self.ledger = ledger
	authority:Attach(ledger)
	ledger:Load(host.yield)
	if host.key then
		self.writer = Eng.Writer.New(ledger, host.key, g.writer, lhost)
		authority:Know(host.key.writer, host.key.pk)
		if host.me() then authority:Heard(host.key.writer, host.key.pk, host.me(), true) end   -- a client without GUIDs
	end
	self.keep = Eng.Retention.New(ledger, g.keep, self.writer)
	self.gate = Eng.Gate.New({ ledger = ledger, authority = authority, guild = function() return self.guild end, may = host.may, now = host.now,
		clock = host.clock, officer = function() return self:IsOfficer() end, rule = host.never, within = host.within, refused = host.refused,
		taken = function(rev, leaf, name)
			if self.writer then self.writer:Judge(leaf, rev) end
			if host.came then host.came(rev, name) end
		end }, g.refused, g.waiting)
	self.wire = Eng.Wire.New({ send = host.send, hold = host.hold, blocked = self.blocked, closed = host.closed, clock = host.clock, random = host.random, got = function(...) self:Got(...) end })
	for _, audience in ipairs({ "GUILD", "OFFICER" }) do self:Listen(audience) end
	self.services = Eng.Services.New(self)
	self.listed = function(seal) self:Listed(seal) end
	self.careAt, self.sweptOn = host.clock() + Node.CARE, nil
	return self
end

-- A channel of the exchange, from nothing: at the start, and when what came through the officers' is deleted (Engine/Demoted.lua).
function Node:Listen(audience)
	self.gossip[audience] = Eng.Gossip.New(setmetatable({ exchange = false }, { __index = self }), audience)
	self.exchanges[audience] = Eng.Exchange.New(self, audience)
	self.gossip[audience].node.exchange = self.exchanges[audience]
end

function Node:IsOfficer() return self.host.roster:Member(self.host.me()) == "officer" end

-- The moment up to which somebody else is known to have heard of the own lists: a beacon or a line said the same (Engine/Gossip.lua); what a
-- member has for the officers, when one of them took it (Engine/Services.lua).
function Node:HeldTo(shelf, t)
	self.g.held = self.g.held or {}
	if t > (self.g.held[shelf] or 0) then self.g.held[shelf] = t end
end
function Node:Held(shelf)
	if shelf == 3 and not self:IsOfficer() then return self.g.handed or 0 end
	return self.g.held and self.g.held[shelf] or 0
end

function Node:SealSoon() self.sealAt = self.sealAt or self.clock() + Node.BATCH end
function Node:CareSoon() self.careAt = math.min(self.careAt, self.clock() + 1) end

-- A login, or the return of the guild: the beacons begin, and the key is announced.
function Node:Start(yield)
	self.gossip.GUILD:Start()
	if self:IsOfficer() then self.gossip.OFFICER:Start() end
	if self.writer then
		self.writer:JudgeAll(yield)
		for shelf in pairs(Sets.SHELF) do   -- written a moment before the last logout, and not signed yet
			if self.writer:Pending(shelf) then self.sealAt = self.clock() + Node.BATCH end
			if self:RaidPending(shelf) then self.raidAt = self.clock() + Node.BATCH end
		end
	end
	self.introAt = self.clock() + 5 + self.random() * 10
	self:RevokeAgain()
	for _, e in pairs(self.exchanges) do e:LookAgain() end
end

function Node:AnnounceKey()
	self.introAt, self.introIf = nil, nil
	if not self.host.intro then return end
	self.introSent = self.clock()
	self.job("announcement", function(yield)
		local intro = self.host.intro(yield)
		if intro then
			self.wire:Send("I", Eng.Bytes.FromText(intro.k) .. Eng.Bytes.FromText(intro.g) .. Eng.Wire.PackGuid(intro.c), "GUILD", nil, "control", "I")
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
-- Writes a value or, with `mark`, a deletion. Returns the leaf and the revision, or nil and a reason. `yield`: the content is hashed in
-- slices (15 KB take 70 ms). `more`: as in Writer:Write.
function Node:Write(set, id, body, mark, yield, more)
	if not self.writer then return nil, "key" end
	if not self.host.may("own") then return nil, "guild" end
	local leaf, rev = self.writer:Write(set, id, body, mark, yield, nil, more)
	if leaf then
		self:SealSoon()
		if Sets.Get(set).away or Sets.Get(set).shelf == "officer" then self.raidAt = self.raidAt or self.clock() + Node.BATCH end
	end
	return leaf, rev
end

function Node:View(set, id) return Eng.Policy.View(self.ledger, set, id) end

-- Takes an own version that nobody wrote (Policy.View, `blank`) out of the next list, once a real one or a deletion is here: the mark of
-- that deletion does not name it, and goes one day.
function Node:Withdraw(leaf, rev)
	if not self.writer or rev.w ~= self.writer.key.writer or not self.host.may("own") or not self.ledger:Entry(leaf, rev) then return end
	self.writer:LeaveOut(leaf, Sets.SHELVES[Sets.Get(rev.s).shelf])
	self:SealSoon()
end

-- Signs what is new and tells the others, from the list before.
local function seal(self, shelf, force, yield, secure)
	local writer = self.writer
	local open = self.ledger:OpenSeals(writer.key.writer, shelf)
	local before = #open == 1 and open[1] or nil
	local new, why
	if force then new = writer:Meet(shelf, yield) else new, why = writer:Seal(shelf, false, yield) end
	-- a member cannot speak to the officers' channel: that list is handed to one of them (Engine/Services.lua)
	if new and (shelf ~= 3 or self:IsOfficer()) then self.exchanges[Node.AUDIENCE[shelf]]:Announce(new, before, yield, secure)
	elseif new then self.services.handAt, self.services.handWait = 0, nil end
	if why and self.host.event then self.host.event("sign", why) end
	return new
end

-- `only(shelf)`: inside an instance or a fight, the shelves that are signed there; the others wait for its end. `secure`: in a fight, so it is looked at again.
function Node:SignNow(only, secure)
	self.raidAt = secure and self.clock() + Node.BATCH or nil
	if not only then self.sealAt = nil end
	local function pending(shelf) return self.writer ~= nil and self.writer:Pending(shelf) and (not only or only(shelf)) end
	local todo
	for shelf in pairs(Sets.SHELF) do if pending(shelf) then todo = true end end
	if not todo then return end
	self.job("sign", function(yield)
		for shelf in pairs(Sets.SHELF) do if pending(shelf) then seal(self, shelf, false, yield, secure) end end
	end, true)   -- one that has begun ends in the fight: left half done, a second one would sign the same shelf meanwhile
end

-- A list of somebody was taken. One of the own key means a crash or a second computer.
function Node:Listed(s)
	self:HandList(s)
	if self.writer and s.w == self.writer.key.writer then self.job("meet", function(yield) seal(self, s.h, true, yield) end, true) end
end

---------------------------------------------------------------------------------------------------------------------
-- What comes
---------------------------------------------------------------------------------------------------------------------
function Node:Receive(prefix, text, dist, sender)
	if prefix ~= Eng.Wire.PREFIX.control and prefix ~= Eng.Wire.PREFIX.data then return end
	if not self.host.may("take") then return end
	self.wire:Receive(text, dist, sender)
end

function Node:Got(kind, bytes, dist, sender)
	if self.gate:Deaf(sender) then return end
	if dist == "WHISPER" and kind ~= "D" and not self.host.guidOf(sender) then return end   -- somebody outside the guild (SPEC-29 §10.6)
	local away = self:IsAway()
	if (away or self.host.hold()) and self:GotAway(kind, bytes, dist, sender, away) then return end
	-- a whisper carries contents of pages, which are the members', short-lived records for who asked for them, and what two players say to each other (what a member has for the
	-- officers comes so: Services). Everything else is said to the whole audience, and counts only so
	if dist == "WHISPER" and kind == "D" then self.job("direct", function(yield) self.services:OnDirect(bytes, sender, yield) end) return end
	if dist == "WHISPER" and kind ~= "U" and kind ~= "E" then return end
	local audience = dist == "OFFICER" and "OFFICER" or "GUILD"
	if kind == "B" then self.gossip[audience]:OnBeacon(bytes, sender)
	elseif kind == "L" then self.gossip[audience]:OnLines(bytes, sender)
	elseif kind == "W" then self.exchanges[audience]:OnWant(bytes, sender)
	elseif kind == "C" then self.exchanges[audience]:OnClaim(bytes, sender)
	elseif kind == "U" then self.job("receive", function(yield) self.exchanges[audience]:OnUnit(bytes, sender, yield, dist == "WHISPER") end, audience == "OFFICER")
	elseif kind == "I" then self:OnIntro(bytes, sender)
	elseif kind == "Q" then self:OnWho(bytes)
	elseif kind == "R" then self:OnRevoke(bytes, sender)
	elseif kind == "E" then self.services:OnShort(bytes, sender) end
end

function Node:OnIntro(bytes, sender)
	if #bytes < 97 then return end
	local guid = Eng.Wire.ReadGuid(bytes, 97)
	local intro = { k = Eng.Bytes.ToText(bytes:sub(1, 32)), g = Eng.Bytes.ToText(bytes:sub(33, 96)), c = guid }
	local from = self.host.guidOf(sender)
	self.job("key", function(yield)
		local word, why = self.gate:Intro(intro, from, sender, yield)
		if word ~= "taken" then return end
		for _, e in pairs(self.exchanges) do e:CameIn(sender) end
		local rank = self.host.roster:Member(from)
		if rank == "officer" then
			self.officersHeard = self.officersHeard or {}
			self.officersHeard[from] = self.clock()
		end
		self.services:Newcomer()
		self:RevokeAgain()
		if why == nil then                          -- a new key here: its confirmations, its contents
			self.careAt = math.min(self.careAt, self.clock() + 10 + self.random() * 20)
			if self:IsOfficer() and not self.introAt then self.introAt = self.clock() + Eng.Gossip.Jitter(self, 20) self.introIf = true end
			self.gate:Reconsider()
			if self.host.known then self.host.known() end
		end
	end)
end

-- WHO: an announcement is one packet and can get lost. Then this client has contents and does not know whose they are, or does not
-- count what an officer confirms, until the next login of that player. So it asks, by the first bytes of the writer, and whoever
-- holds the key announces it again. Several who lack the same key: one asks. A key whose owner is away is asked for less and less.
local function putOff(self, writer, t)
	local who = self.whoAsked[writer]
	if not who then who = { wait = Node.WHO[1] } self.whoAsked[writer] = who
	else who.wait = math.min(who.wait * 2, Node.WHO[2]) end
	who.at = t + who.wait
end

function Node:AskWho(yield)
	local authority, t, seen, unknown, n = self.authority, self.clock(), {}, {}, 0
	local own = self.writer and self.writer.key.writer
	for _, rev in pairs(self.ledger.revs) do
		local key = rev.w .. rev.a
		if rev.w ~= own and not seen[key] then
			seen[key] = true
			local w = authority.writers[rev.w]
			local deafTo = rev.s == "_bind" and not (w and w.chars[rev.a]) and self.host.roster:Member(rev.a) == "officer"
			if deafTo or authority:Speaks(rev.w, rev.a) ~= true then unknown[rev.w] = true end
		end
		n = n + 1
		if yield and n % 100 == 0 then yield() end
	end
	for writer in pairs(self.whoAsked) do if not unknown[writer] then self.whoAsked[writer] = nil end end
	local ask = {}
	for writer in pairs(unknown) do
		local who = self.whoAsked[writer]
		if not who or t >= who.at then ask[#ask + 1] = writer end
	end
	if #ask == 0 then return end
	table.sort(ask, Eng.Bytes.Less)
	local body = {}
	for i = 1, math.min(#ask, Node.WHOS) do body[i] = Eng.Gossip.Short(ask[i]) end
	if self.wire:Send("Q", table.concat(body), "GUILD", nil, "control", "Q") then
		for i = 1, #body do putOff(self, ask[i], t) end
	end
end

function Node:OnWho(bytes)
	local size = Eng.Gossip.SHORT_ID
	if #bytes % size ~= 0 or #bytes > Node.WHOS * size then return end
	local t, own = self.clock(), self.writer and Eng.Gossip.Short(self.writer.key.writer)
	for at = 1, #bytes, size do
		local short = bytes:sub(at, at + size - 1)
		if short == own then
			if not self.introAt then
				self.introAt = math.max(t + self.random() * 3, (self.introSent or 0) + Node.INTRO_EVERY)
				self.introIf = nil
			end
		else for _, writer in ipairs(self.gossip.GUILD:Find(short)) do putOff(self, writer, t) end end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Time
---------------------------------------------------------------------------------------------------------------------
-- Keys to confirm, good changes of former officers, keys revoked: every minute or so.
function Node:Care()
	if not self.host.may("officer") then return end
	self.job("care", function(yield)
		local authority, ledger, taken = self.authority, self.ledger, {}
		for writer, w in pairs(authority.writers) do if w.till or authority.said._revoke[writer] then taken[#taken + 1] = writer end end
		for _, writer in ipairs(taken) do
			ledger:Revoke(writer, function(who, shelf)   -- does nothing when only good lists are here
				return self.keep:Good(who, shelf, select(2, authority:RevokedAt(who)) or {}, authority:PublicKey(who), self.guild, yield)
			end, yield)
			yield()
		end
		if not self.writer or not self:IsOfficer() then return end
		-- every officer hears a new key at the same moment: each waits a time of its own, then looks again whether it is needed
		local t = self.clock()
		local due = self:WriteRevocations(t, yield)
		local ready = {}
		for _, c in ipairs(authority:ToConfirm(self.writer.key.writer, yield)) do
			local key = c.writer .. c.guid
			c.at = self.confirmAt[key] or t + Node.CONFIRM[1] + self.random() * (Node.CONFIRM[2] - Node.CONFIRM[1])
			due[key] = c.at
			if t >= c.at then ready[#ready + 1] = c end
		end
		table.sort(ready, function(a, b) return a.at < b.at end)
		for i = 1, math.min(#ready, Node.CONFIRMS) do
			local c, me = ready[i], self.writer.key.writer   -- looked at again: others may have confirmed it in a pause, or the key or a rank is gone
			if self:IsOfficer() and authority:Wants(me, c.writer, c.guid) then self:Write("_bind", c.writer .. ":" .. c.guid .. ":" .. me, { v = 1 }, nil, yield) end
			yield()
		end
		self.confirmAt = due
		if self.writer:Endorse(yield) then self:SealSoon() self.raidAt = self.raidAt or self.sealAt end
	end, true)
end

-- In a fight or an instance nothing is prepared, and what was planned is dropped: it would go out old. Who still lacks it asks again
-- (SPEC-29 §9.1). On the officers' channel only while the client lets nothing out.
function Node:Quiet()
	for _, audience in ipairs(self.blocked() and { "GUILD", "OFFICER" } or { "GUILD" }) do
		self.exchanges[audience]:Drop()
		self.gossip[audience].plan = nil
	end
end

-- What never stops (M39.2, ADR 0062): the revocations, the officers' channel, the look at the keys. While the client lets nothing out, only the last.
function Node:TickSecurity(t, second)
	if second and not self.blocked() then
		self:TickRevoke(t)
		if self:IsOfficer() then
			if not self.gossip.OFFICER.turnAt then self.gossip.OFFICER:Start() end
			self.gossip.OFFICER:Tick()
			self.exchanges.OFFICER:Tick()
		end
	end
	if t >= self.careAt then
		self.careAt = t + Node.CARE * (0.8 + 0.4 * self.random())
		self:Care()
		if not self.quiet then self.job("who", function(yield) self:AskWho(yield) end) end
	end
end

-- Called a few times a second while the guild is confirmed or uncertain.
function Node:Tick()
	local t, may = self.clock(), self.host.may
	local resting, held, second = may("send") and self:Resting(t), self.host.hold(), t >= (self.secondAt or 0)
	self.quiet = resting or held
	if second then self.secondAt = t + 1 end
	if may("send") and held then
		self:Quiet()
		if self.raidAt and t >= self.raidAt then self:SignNow(function(shelf) return self:RaidPending(shelf, "always") end, true) end
	elseif resting then self:TickAway(t, second)
	elseif may("send") then
		if self.introAt and t >= self.introAt then
			local heard = 0
			for _, at in pairs(self.officersHeard or {}) do if t - at < 60 then heard = heard + 1 end end
			if self.introIf and heard >= Node.ANSWERS then self.introAt, self.introIf = nil, nil else self:AnnounceKey() end
		end
		if self.sealAt and t >= self.sealAt then self:SignNow() end
		if second then self.gossip.GUILD:Tick() self.exchanges.GUILD:Tick() self.services:Tick() end
	end
	local function secure(yield) self:TickSecurity(t, second) if yield then yield() end self.wire:Pump() end
	if may("send") and not held then secure() elseif may("send") and second then self.job("security", secure, true) end
	if may("delete") then
		local day = Revision.Day(self.host.now())
		if self.g.swept ~= day then
			self.g.swept = day
			self.job("sweep", function(yield) self.keep:Sweep(yield) self.gate:Sweep() self.authority:Sweep() self:SignNow() end)
		end
	end
end

-- The roster or the keys say something else: what was refused for its right is looked at again.
function Node:RightsChanged()
	self.gate:Reconsider()
	for _, e in pairs(self.exchanges) do e:LookAgain() end
	self.careAt = math.min(self.careAt, self.clock() + 1)
end

-- Somebody's list of characters changed: what was refused because two characters were not known to be one player's.
function Node:AccountsChanged()
	if self.gate:Reconsider() > 0 then for _, e in pairs(self.exchanges) do e:LookAgain() end end
end

-- The player wants something: all the lists are looked at again, those of one shelf (a page was opened), or those of some writers (`lines`).
function Node:Want(shelf, lines)
	self.gossip.GUILD:Open()
	for writer in pairs(lines or {}) do self.exchanges.GUILD:Gap(writer, shelf) end
	for _, e in pairs(lines and {} or self.exchanges) do e:LookAgain(shelf) end
end

function Node:Logout() if self.writer then self.writer:Logout() end end
