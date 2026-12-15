-- Engine/Services: what is sent first hand and never carried by others (M29.4, SPEC-29 §6.1). Lua 5.1. The engine is off.
--
--   SHORT-LIVED   group listings and rallies: the one who said it says it again while it lives, to newcomers too. Nobody repeats it,
--                 nothing is saved, and it goes by itself at its time. The author is who the server says the sender is. That it is over is
--                 said twice: a packet can get lost
--   DIRECT        a message between two players: votes, receipts, applications, equipment. With `sure` it is sent again, with
--                 growing waits, until the other one's client says that it took it; what came twice is handled once. One that does
--                 not fit in a message goes in parts
--   HAND          a member's own record for the officers (a declared absence) belongs to the officers' shelf, and a member can neither
--                 speak nor listen there. So the list and its contents go by DIRECT to one officer who is here, and to another one the
--                 next time, until one has taken them. What does not fit goes the next time: the receipt says that the first part is
--                 there. From there it is officers' data like the others
--
-- The node (Engine/Node.lua). Its host also gives: officersHere() the names of the officers who are online with the addon, and
-- direct[kind] = { take = function(body, guid, sender) -> true when it was taken, outside = true when it may come from somebody who
-- is not in the guild }.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Services = {}
Services.__index = Services
ns.Engine.Services, ns.modules = Services, ns.modules or {}
ns.modules.EngineServices = Services

local pairs, ipairs, setmetatable, type = pairs, ipairs, setmetatable, type
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local sub, byte, char = string.sub, string.byte, string.char
local sort, concat = table.sort, table.concat
local Bytes, Sets, Revision, Wire = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Wire
local num, read = Bytes.Number, Bytes.Read

Services.LONGEST = 1440        -- minutes that short-lived data may live
Services.REPEAT = 600          -- seconds: the author says it again
Services.NEWCOMER = { 5, 30 }  -- seconds after somebody came in
Services.OFTEN = 60            -- not more than once in this time, whatever happens
Services.PER_SENDER = 8        -- things of one author
Services.ALL = 200
Services.AGAIN = { 20, 3600 }  -- seconds: a direct message that was not confirmed, and the longest wait
Services.TRIES = 5             -- of an ordinary direct message
Services.HAND_TRIES = 3        -- of a list that is handed to one officer; then to another one. It is never given up
Services.PENDING = 40
Services.SEEN = 200            -- direct messages remembered, so that one that comes twice counts once
Services.BUDGET = 30           -- direct messages from one sender in a minute
Services.PART = 1100           -- bytes of one part of a long one
Services.PARTS = 8             -- of one message: about 8 KB, deflated
Services.OPEN = 20             -- messages half here, of everybody; 2 of one sender
Services.OPEN_TIME = 120       -- seconds since the last part
Services.HAND = 7000           -- bytes of a handed list with its contents; the rest goes the next time

function Services.New(node)
	return setmetatable({ node = node, mine = {}, theirs = {}, pending = {}, seen = {}, seenAt = 1, spent = {}, known = {}, open = {}, handSent = {}, id = floor(node.random() * 16777215),
		stats = { said = 0, heard = 0, dropped = 0, direct = 0, again = 0, handed = 0 } }, Services)
end

---------------------------------------------------------------------------------------------------------------------
-- Short-lived
---------------------------------------------------------------------------------------------------------------------
local function pack(m, minutes)
	return num(Sets.Get(m.set).code, 1) .. num(#m.id, 1) .. m.id .. num(minutes, 2) .. (m.text or "")
end

local function say(self, m)
	local t = self.node.clock()
	local left = m.gone and 0 or max(1, floor((m.till - t) / 60 + 0.5))
	if self.node.wire:Send("E", pack(m, left), "GUILD", nil, "control", "E" .. m.set .. m.id) then
		m.at, m.next = t, t + (m.gone and Services.OFTEN or Services.REPEAT)
		self.stats.said = self.stats.said + 1
		if m.gone then m.gone = m.gone - 1 end
	else m.next = t + Services.OFTEN end
end

-- Says something short-lived, for `minutes`. `body` nil: it is over. Returns true, or nil and why not.
function Services:Say(set, id, body, minutes)
	local def = Sets.Get(set)
	if not def or not def.ephemeral then return nil, "set" end
	if type(id) ~= "string" or id == "" or #id > Revision.MAX_ID then return nil, "id" end
	local key = set .. "|" .. id
	local m = { set = set, id = id, t = self.node.clock() }
	if body == nil then
		if not self.mine[key] then return true end
		if self.mine[key].gone then return true end
		m.gone = 2                              -- times that it is still to be said
		self.mine[key] = m
	else
		local text, size = Revision.Canonical(body)
		if not text then return nil, size end
		if size > def.max then return nil, "large" end
		m.text, m.till = text, self.node.clock() + min(Services.LONGEST, max(1, minutes or 60)) * 60
		self.mine[key] = m
	end
	say(self, m)
	return true
end

function Services:OnShort(bytes, sender)
	local author = self.node.host.guidOf(sender)
	local set, n = Sets.ByCode(byte(bytes, 1) or 0), byte(bytes, 2)
	if not author or not set or not set.ephemeral or not n or n == 0 or n > Revision.MAX_ID or #bytes < 4 + n then
		self.stats.dropped = self.stats.dropped + 1
		return
	end
	local id, minutes, text = sub(bytes, 3, 2 + n), read(bytes, 3 + n, 2), sub(bytes, 5 + n)
	local of, key, t = self.theirs[author], set.name .. "|" .. id, self.node.clock()
	if minutes == 0 then
		if of and of[key] then
			of[key] = nil
			if self.node.host.short then self.node.host.short(set.name, id, nil, author, sender) end
		end
		return
	end
	if minutes > Services.LONGEST then self.stats.dropped = self.stats.dropped + 1 return end
	local body, size = Revision.Decode(text)
	if type(body) ~= "table" or size > set.max then self.stats.dropped = self.stats.dropped + 1 return end
	if not of then of = {} self.theirs[author] = of end
	if not of[key] then   -- room for one more: the author's own oldest goes, then the oldest of who has most
		local mineN, all, most = 0, 0, nil
		for guid, list in pairs(self.theirs) do
			local c = 0
			for _ in pairs(list) do c = c + 1 end
			all = all + c
			if guid == author then mineN = c end
			if not most or c > most.n or (c == most.n and guid < most.guid) then most = { n = c, guid = guid } end
		end
		local from = mineN >= Services.PER_SENDER and author or all >= Services.ALL and most.guid or nil
		if from then
			local old
			for k, m in pairs(self.theirs[from]) do if not old or m.at < self.theirs[from][old].at then old = k end end
			if old then self.theirs[from][old] = nil end
		end
	end
	of[key] = { set = set.name, id = id, body = body, till = t + minutes * 60, at = t }
	self.stats.heard = self.stats.heard + 1
	if self.node.host.short then self.node.host.short(set.name, id, body, author, sender) end
end

-- What lives now in a set: { { author, id, body, till } }, also one's own, the oldest first.
function Services:List(set)
	local t, out = self.node.clock(), {}
	for author, list in pairs(self.theirs) do
		for _, m in pairs(list) do if m.set == set and m.till > t then out[#out + 1] = { author = author, id = m.id, body = m.body, till = m.till } end end
	end
	for _, m in pairs(self.mine) do
		if m.set == set and not m.gone and m.till > t then out[#out + 1] = { author = self.node.host.me(), id = m.id, body = Revision.Decode(m.text), till = m.till } end
	end
	sort(out, function(a, b) if a.till ~= b.till then return a.till < b.till end return Bytes.Less(a.author .. a.id, b.author .. b.id) end)
	return out
end

-- Somebody came in: what lives is said again soon, and an officer may take what waits for one.
function Services:Newcomer()
	self.handWait, self.known = nil, {}
	self.handAt = min(self.handAt or 0, self.node.clock() + 30)
	local t = self.node.clock()
	for _, m in pairs(self.mine) do
		local at = max((m.at or 0) + Services.OFTEN, t + Services.NEWCOMER[1] + self.node.random() * (Services.NEWCOMER[2] - Services.NEWCOMER[1]))
		if not m.next or at < m.next then m.next = at end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Direct
---------------------------------------------------------------------------------------------------------------------
local RECEIPT, SURE, LONG = 1, 2, 4

local function post(self, d)
	local wire, flags, head = self.node.wire, d.sure and SURE or 0, num(d.id, 3) .. num(#d.kind, 1) .. d.kind
	self.stats.direct = self.stats.direct + 1
	local ok, why = wire:Send("D", char(flags) .. head .. d.bytes, "WHISPER", d.target, d.lane)
	if ok or why ~= "long" then return ok, why end
	local raw = Wire.Squeeze(d.bytes)
	local total = ceil(#raw / Services.PART)
	if total > Services.PARTS then return false, "long" end
	if wire:Waiting("data") + total * Wire.PARTS > Wire.QUEUE.data then return false, "full" end   -- all of it or nothing
	for i = 1, total do
		ok, why = wire:Send("D", char(flags + LONG) .. head .. char(i, total) .. sub(raw, (i - 1) * Services.PART + 1, i * Services.PART), "WHISPER", d.target, "data")
		if not ok then return false, why end
	end
	return true
end

-- Are the two names of one player? A whisper goes to "Bob" and comes back from "Bob-Realm": of a member the GUID says so, of somebody
-- outside the guild only the name, which host.plain writes in one way.
local function same(self, a, b)
	local plain = self.node.host.plain
	if a == b or plain and plain(a) == plain(b) then return true end
	local guid = self.node.host.guidOf(a)
	return guid ~= nil and guid == self.node.host.guidOf(b)
end

-- A part of a long message. Returns all of it when it is whole.
local function join(self, sender, id, bytes, at)
	local i, total, t = byte(bytes, at), byte(bytes, at + 1), self.node.clock()
	if not total or i < 1 or i > total or total > Services.PARTS then return nil end
	local key = sender .. ":" .. id
	local open = self.open[key]
	if not open then
		local all, his, old = 0, 0, {}
		for k, o in pairs(self.open) do
			if t - o.at > Services.OPEN_TIME then old[#old + 1] = k else all = all + 1 if o.by == sender then his = his + 1 end end
		end
		for _, k in ipairs(old) do self.open[k] = nil end
		if all >= Services.OPEN or his >= 2 then return nil end
		open = { by = sender, total = total, n = 0, parts = {} }
		self.open[key] = open
	end
	if open.total ~= total then return nil end
	open.at = t
	if not open.parts[i] then open.parts[i], open.n = sub(bytes, at + 2), open.n + 1 end
	if open.n < total then return nil end
	self.open[key] = nil
	return Wire.Loosen(concat(open.parts))
end

-- Sends a message to one player. `sure`: until it is confirmed. `done(ok)` is told how it ended. Returns true, or nil and why not.
function Services:Direct(kind, body, target, sure, done)
	local text, why = Revision.Canonical(body)
	if not text then return nil, why end
	self.id = (self.id + 1) % 16777216
	local d = { kind = kind, bytes = text, target = target, id = self.id, sure = sure, done = done, tries = 1, wait = Services.AGAIN[1], lane = "control" }
	if sure and #self.pending >= Services.PENDING then return nil, "full" end
	local ok, bad = post(self, d)
	if not ok and (bad == "long" or not sure) then return nil, bad end
	if sure then
		d.at = self.node.clock() + d.wait
		self.pending[#self.pending + 1] = d
	end
	return true
end

local function spend(self, sender)
	local minute = floor(self.node.clock() / 60)
	local s = self.spent[sender]
	if not s or s.minute ~= minute then
		if not s then
			local n = 0
			for name, x in pairs(self.spent) do n = n + 1 if x.minute ~= minute then self.spent[name] = nil end end
			if n >= Services.ALL then return false end
		end
		s = { minute = minute, n = 0 }
		self.spent[sender] = s
	end
	s.n = s.n + 1
	return s.n <= Services.BUDGET
end

local function settle(self, i, ok)
	local d = table.remove(self.pending, i)
	if d.done then d.done(ok, d) end
end

function Services:OnDirect(bytes, sender, yield)
	local flags, id, n = byte(bytes, 1), read(bytes, 2, 3), byte(bytes, 5)
	if not n or flags > 7 or not spend(self, sender) then self.stats.dropped = self.stats.dropped + 1 return end
	if flags == RECEIPT then
		for i, d in ipairs(self.pending) do if d.id == id and same(self, d.target, sender) then settle(self, i, true) return end end
		return
	end
	local kind, rest = sub(bytes, 6, 5 + n), sub(bytes, 6 + n)
	local guid = self.node.host.guidOf(sender)
	local key, taken = sender .. ":" .. id, nil
	if self.seen[key] then   -- its receipt got lost: said again, once for all the parts
		if flags >= LONG and byte(rest, 1) ~= byte(rest, 2) then return end
		taken = true
	elseif flags >= LONG then
		rest = join(self, sender, id, rest, 1)
		if not rest then return end
	end
	if taken then   -- nothing else to do
	elseif kind == "hand" then taken = self:OnHand(rest, guid, sender, yield)
	else
		local handler = self.node.host.direct and self.node.host.direct[kind]
		if not handler or (not guid and not handler.outside) then self.stats.dropped = self.stats.dropped + 1 return end
		local body = Revision.Decode(rest)
		if body == nil then self.stats.dropped = self.stats.dropped + 1 return end
		taken = handler.take(body, guid, sender)
	end
	if not taken then return end
	if not self.seen[key] then
		local old = self.seen[self.seenAt]
		if old then self.seen[old] = nil end
		self.seen[self.seenAt], self.seen[key] = key, true
		self.seenAt = self.seenAt % Services.SEEN + 1
	end
	if flags % LONG == SURE then self.node.wire:Send("D", char(RECEIPT) .. num(id, 3) .. char(0), "WHISPER", sender, "control") end
end

---------------------------------------------------------------------------------------------------------------------
-- A member's record for the officers
---------------------------------------------------------------------------------------------------------------------
-- The newest list of one's own officers' shelf that no officer confirmed yet.
local function toHand(self)
	local node = self.node
	if not node.writer or node:IsOfficer() then return nil end
	local open = node.ledger:OpenSeals(node.writer.key.writer, 3)
	local seal = open[1]
	for _, s in ipairs(open) do if s.t > seal.t then seal = s end end
	if seal and seal.t > (node.g.handed or 0) then return seal end
end

-- How it ended with one officer. Taken, and something did not fit: the rest goes soon.
local function handed(self, d, ok)
	self.handing = nil
	if not ok then return end
	for _, leaf in ipairs(d.sent) do self.handSent[leaf] = true end
	self.handWait = nil
	if d.rest then self.handAt = self.node.clock() + 2 return end
	self.node.g.handed = max(self.node.g.handed or 0, d.seal.t)
	self.stats.handed = self.stats.handed + 1
end

function Services:Hand(yield)
	local seal = toHand(self)
	if not seal or self.handing == seal.t then return end
	local node = self.node
	local here = node.host.officersHere and node.host.officersHere() or {}
	if #here == 0 then return end
	self.turn = (self.turn or floor(node.random() * #here)) + 1
	local target = here[(self.turn - 1) % #here + 1]
	if not self.known[target] then   -- an officer who came in later never heard whose key this is: said first, then handed
		self.known[target], self.turn = true, self.turn - 1
		if node.resting then node:AnnounceKey() else node.introAt, node.introIf = node.introAt or node.clock(), nil end
		self.handAt, self.handWait = node.clock() + 5, nil
		return
	end
	-- only to who the roster calls an officer now, whatever the list of those who are here says (ENG-S6)
	if node.host.roster:Member(node.host.guidOf(target)) ~= "officer" then return end
	if self.handOf ~= seal.t then self.handOf, self.handSent = seal.t, {} end
	local hand = { room = Services.HAND, skip = self.handSent, sent = {} }
	local bytes = node.exchanges.OFFICER:PackList(seal, yield, nil, true, false, nil, hand)
	if not bytes then return end
	self.id = (self.id + 1) % 16777216
	local d = { kind = "hand", bytes = bytes, target = target, id = self.id, sure = true, tries = 1, wait = Services.AGAIN[1], lane = "data", seal = seal,
		sent = hand.sent, rest = hand.rest, done = function(ok, d) handed(self, d, ok) end }
	if not post(self, d) then return end
	self.handing = seal.t
	d.at = node.clock() + d.wait
	self.pending[#self.pending + 1] = d
end

-- An officer's client takes it only from the character itself, or from another officer.
function Services:OnHand(bytes, guid, sender, yield)
	local node = self.node
	if not guid or not node:IsOfficer() then return false end
	local exchange = node.exchanges.OFFICER
	local writer, shelf, t = exchange.HeadOf(bytes)
	if not writer or shelf ~= 3 then return false end
	if node.authority:Speaks(writer, guid) ~= true and node.host.roster:Member(guid) ~= "officer" then return false end
	if (exchange:OnUnit(bytes, sender, yield, true) or 0) > 0 then return false end   -- not now: handed again, nobody else could notice the gap
	if node.gossip.OFFICER:Line(writer, 3) == nil or node.gossip.OFFICER:Line(writer, 3) < t then return false end
	for _, seal in ipairs(node.ledger:OpenSeals(writer, 3)) do if seal.t == t then exchange:SendList(seal, nil, true, yield) end end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Time
---------------------------------------------------------------------------------------------------------------------
function Services:Tick()
	local t = self.node.clock()
	for key, m in pairs(self.mine) do
		if m.gone and m.gone <= 0 or not m.gone and t >= m.till then self.mine[key] = nil
		elseif t >= m.next then say(self, m) end
	end
	for author, list in pairs(self.theirs) do
		local left = false
		for key, m in pairs(list) do
			if t >= m.till then
				list[key] = nil
				if self.node.host.short then self.node.host.short(m.set, m.id, nil, author) end
			else left = true end
		end
		if not left then self.theirs[author] = nil end
	end
	for i = #self.pending, 1, -1 do
		local d = self.pending[i]
		if t >= d.at then
			if d.tries >= (d.kind == "hand" and Services.HAND_TRIES or Services.TRIES) then settle(self, i, false)
			else
				d.tries, d.wait = d.tries + 1, min(d.wait * 2, Services.AGAIN[2])
				d.at = t + d.wait
				self.stats.again = self.stats.again + 1
				post(self, d)
			end
		end
	end
	if t >= (self.handAt or 0) and not self.handing then
		self.handAt = t + 30               -- nobody to hand it to, or nothing to hand: looked at again soon, it costs nothing
		if toHand(self) and #(self.node.host.officersHere and self.node.host.officersHere() or {}) > 0 then
			self.handWait = min((self.handWait or Services.AGAIN[1]) * 2, Services.AGAIN[2])
			self.handAt = t + self.handWait   -- each try waits longer than the last one
			self.node.job("hand", function(yield) self:Hand(yield) end)
		end
	end
end
