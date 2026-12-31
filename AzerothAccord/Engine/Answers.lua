-- Engine/Answers: the part of Engine/Exchange.lua that gives others what they miss: which list or content, when, to whom, in which
-- pieces, and silence when somebody else says it (M29.3, SPEC-29 §9.3; a file of its own since M30.1). Lua 5.1. On since M31.4.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Exchange = ns.Engine.Exchange

local pairs, ipairs, next = pairs, ipairs, next
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local sub, byte, char = string.sub, string.byte, string.char
local concat, sort = table.concat, table.sort
local Bytes, Sets, Revision, Seal, Wire = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Wire
local Gossip, Part = ns.Engine.Gossip, Exchange.Part
local num = Bytes.Number
local senderOf, missing, holding, base, due, again, keysOf, toName, rests = Part.senderOf, Part.missing, Part.holding, Part.base, Part.due, Part.again, Part.keysOf, Part.toName, Part.rests

-- A list passed on the channel, from here or from somebody else. `from`: the stamp it was told from.
local function told(self, writer, shelf, t, from)
	local key, now = writer .. char(shelf), self.node.clock()
	local m = self.told[key]
	if not m or t > m.t then
		if not m then
			if self.nTold >= Exchange.TOLDS then
				local oldest for k, v in pairs(self.told) do if not oldest or v.at < self.told[oldest].at then oldest = k end end
				self.told[oldest] = nil
			else self.nTold = self.nTold + 1 end
		end
		m = { t = t, from = from, wait = Exchange.TOLD[1] }
		self.told[key] = m
	elseif t == m.t then
		if now - m.at > 5 then m.wait = min(m.wait * 2, Exchange.TOLD[2]) end
		m.from = min(m.from, from)
	else return end
	m.at = now
end

-- Somebody said its lines, and lacks this list. It was not asked for: so not when it was told a moment ago, and less and less.
-- Who still lacks it will ask.
function Exchange:Tell(writer, shelf, have)
	local gossip = self.node.gossip[self.audience]
	local m = self.told[writer .. char(shelf)]
	local t, _, line = gossip:Line(writer, shelf)
	if m and t and m.t >= t and m.from <= have and self.node.clock() < m.at + m.wait then return end
	local long = false
	for _, seal in ipairs(have == 0 and self.node.ledger:OpenSeals(writer, shelf) or {}) do if seal.L.c > Exchange.WHOLE then long = true end end
	if long then gossip:Name(line) else self:Offer(writer, shelf, have) end   -- named: who lacks it asks, and gets it by whisper
end

-- Plans an answer about a line. `have`: the stamp of the list that the other has (0: none).
function Exchange:Offer(writer, shelf, have, asker, leaves, hasKey)
	local key = writer .. char(shelf)
	local offer = self.offers[key]
	if not offer then
		offer = { writer = writer, shelf = shelf, at = self.node.clock() + Gossip.Jitter(self.node, shelf == 2 and asker and Exchange.WHISPER_WAIT or Exchange.UNIT_WAIT), askers = {}, n = 0, lack = {}, nLack = 0 }
		self.offers[key] = offer
	end
	local t = self.node.gossip[self.audience]:Line(writer, shelf)
	if t and have < t then   -- two who have different lists: from the older one, which serves both
		offer.list, offer.have = true, offer.list and min(offer.have, have) or have
		if have == 0 and not hasKey then offer.key = true end   -- somebody needs the key too
		if not asker then offer.open = true                    -- nobody asked: it is for everybody
		elseif not offer.lack[asker] then offer.lack[asker], offer.nLack = true, offer.nLack + 1 end
	end
	if asker and leaves then
		if not offer.askers[asker] then offer.askers[asker], offer.n = true, offer.n + 1
		elseif offer.n == 1 then offer.leaves, offer.all = nil, nil end   -- the same one again: what it lacks now, not what it lacked
	end
	if leaves == "all" then offer.all = true
	elseif leaves then
		offer.leaves = offer.leaves or {}
		for _, name in ipairs(leaves) do
			offer.leaves[name] = true
			local sent = offer.served and offer.served[name]
			if sent and self.node.clock() - sent > Exchange.FLIGHT then offer.served[name] = nil end   -- it did not arrive
		end
	end
end

-- Somebody asked on the channel for what this client was about to ask: the answer will serve both, if it comes on the channel.
function Exchange:AskedByOther(short, shelf, have, names)
	local t, key = self.node.clock(), short .. char(shelf)
	local need = self.need[key]
	if need and due(need, t) then   -- it counts as asked from here too, with the longer wait that follows
		local same = have == 0
		for _, w in ipairs(self.node.gossip[self.audience]:Find(short)) do
			if not need.whole and base(self, w, shelf) == have then same = true end
		end
		if same then need.tries = need.tries + 1 again(self, need, t) end
	end
	if not names or shelf == 2 then return end   -- the contents of a page go by whisper, to who asks
	for _, w in ipairs(self.node.gossip[self.audience]:Find(short)) do
		local gap = self.gaps[w .. char(shelf)]
		if gap and due(gap, t) then
			local asked, all, list, kept, others = {}, true, missing(self, w, shelf)
			if names == "all" then
				Part.asked(gap, #list)
				all = gap.vain ~= Exchange.VAIN   -- nobody here has everything: this one will bring nothing either
			else
				for _, name in ipairs(names) do asked[name] = true end
				for _, e in ipairs(toName(self, gap, list, #kept + others, Exchange.NAMES) or list) do if not asked[Revision.Name(e.l)] then all = false end end
			end
			if all then again(self, gap, t) end
		end
	end
end

-- `asker` asks about a line again, with the list `have` and `n` contents missing (Exchange.ALL: who knows how many). Somebody claimed
-- the answer to its last question: did that help?
function Exchange:Judge(key, asker, have, n)
	local c = self.claimed[key]
	local before = c and c.want and c.want[asker]
	if not before then return end
	self.claimed[key] = nil
	local empty = senderOf(self, c.by).empty
	if have > before[1] or n < before[2] then empty[key] = nil
	else empty[key] = (empty[key] or 0) + (n >= Exchange.NAMES and 0.25 or 1) end   -- of so many it cannot be seen: more patience
end

-- Somebody came in (again): what it lacks now says nothing about the answers to its last questions.
function Exchange:CameIn(sender)
	for _, c in pairs(self.claimed) do c.want[sender] = nil end
end

-- Is something of this writer's shelf missing here too, wanted or not? Most clients have only the sets of the pages that were opened.
-- Looked at again after some seconds, or with another list: in a large guild many ask for the same.
local function lacking(self, writer, shelf)
	local key, t, line = writer .. char(shelf), self.node.clock(), self.node.gossip[self.audience]:Line(writer, shelf)
	local m = self.lacks[key]
	if not m or t >= m.till or m.line ~= line then
		m = { line = line, till = t + Exchange.JUST, yes = #self.node.ledger:Missing(writer, shelf, 1, function(leaf) return self.node.gate:IsRefused(leaf) end) > 0 }
		self.lacks[key] = m
	end
	return m.yes
end

function Exchange:OnWant(bytes, sender)
	local s = senderOf(self, sender)
	s.wants = s.wants + 1
	if s.wants > Exchange.WANTS then return end
	local at, node = 1, self.node
	local gossip = node.gossip[self.audience]
	while at <= #bytes do
		local q
		q, at = Exchange.ReadItem(bytes, at)
		if not q then return end
		local short, shelf, have, n, names, hasKey = q.short, q.shelf, q.have, q.n, q.names, q.hasKey
		local right = false
		for _, s in ipairs(gossip.shelves) do if s == shelf then right = true end end
		if right then self:AskedByOther(short, shelf, have, names) end
		local question = short .. shelf .. ":" .. have .. ":" .. (names == "all" and "all" or names and ns.Hash.Fast(concat(names)) or "")
		if s.asked[question] then right = false else s.asked[question] = self.node.clock() end
		for _, writer in ipairs(right and gossip:Find(short) or {}) do
			local t, key = gossip:Line(writer, shelf), writer .. char(shelf)
			self:Judge(key, sender, have, n)
			local m = self.told[key]
			local just = m and t and m.t >= t and m.from <= have and node.clock() - m.at < Exchange.JUST
			if t and have < t and not just then self:Offer(writer, shelf, have, sender, nil, hasKey) end
			if names then
				-- who lacks some of them too does not answer "all": it would give what the asker has already, and its claim would silence who has the rest
				-- A version before M39 asks for all of a page again and again, and perhaps nobody here has it: the third time it gets a part
				if names == "all" then s.all[key] = (s.all[key] or 0) + 1 end
				local can = names == "all" and (shelf == 2 and s.all[key] > Exchange.VAIN or not lacking(self, writer, shelf)) and "all" or {}
				if names ~= "all" then
					local want = {}
					for _, name in ipairs(names) do want[name] = true end
					for leaf in pairs(holding(self, writer, shelf)) do
						if want[Revision.Name(leaf)] then can[#can + 1] = Revision.Name(leaf) end
					end
				end
				if can == "all" or #can > 0 then self:Offer(writer, shelf, max(have, t or 0), sender, can) end
			end
			local offer = self.offers[key]
			if offer then
				offer.want = offer.want or {}
				offer.want[sender] = { have, n }
				-- asked again while the answer is going out: said again, or another one would begin it anew
				if offer.begun and (offer.pages or offer.leaves or offer.all) then
					self:Claim(offer, offer.pages ~= nil, offer.leaves ~= nil or offer.all ~= nil)
					offer.begun = node.clock()
				end
			end
		end
	end
end

-- A claim: the writer (4 bytes) and the shelf, +16 when the list goes too, +32 when the contents do, +64 when they go by whisper: that silences
-- nobody who is about to say them to everybody, because more than two asked there. The later one counts: who is
-- already answering stops, because the question was asked again meanwhile (a /reload) and somebody else took the rest. Two claims at
-- the same moment: the lower GUID goes on, so that exactly one does. Who claims and does not answer would keep the others silent: that
-- shows when the same asker comes back and lacks as much as before (Exchange:Judge), and then the claims of that sender are not believed.
function Exchange:OnClaim(bytes, sender)
	local node = self.node
	local from = node.host.guidOf(sender)
	local first = from ~= nil and Bytes.Less(from, node.host.me())
	for at = 1, #bytes - 4, 5 do
		local what = byte(bytes, at + 4)
		local shelf, list, contents = what % 16, floor(what / 16) % 2 == 1, floor(what / 32) % 2 == 1
		for _, writer in ipairs(self.node.gossip[self.audience]:Find(sub(bytes, at, at + 3))) do
			local key = writer .. char(shelf)
			local offer = self.offers[key]
			if contents and what >= 64 and offer and (offer.n > Exchange.FEW or offer.own) then contents = false end
			if offer and (senderOf(self, sender).empty[key] or 0) < Exchange.EMPTY and (not offer.begun or first or node.clock() - offer.begun > Exchange.SAME) then
				if offer.want then self.claimed[key] = { by = sender, want = offer.want } end
				if contents then offer.leaves, offer.all = nil, nil end
				if list then offer.list, offer.pages = nil, nil end
				if not offer.list and not offer.pages and not offer.leaves and not offer.all then self.offers[key] = nil end
			end
		end
	end
end

-- A content passed on the channel: nobody needs it from here any more.
function Exchange:Heard(rev, leaf, yield)
	local offer = self.offers[rev.w .. char(Sets.SHELVES[Sets.Get(rev.s).shelf])]
	if not offer then return end
	leaf = leaf or Revision.Leaf(rev, yield)
	if not leaf then return end
	local name = Revision.Name(leaf)
	offer.served = offer.served or {}
	offer.served[name] = self.node.clock()
	if offer.leaves then
		offer.leaves[name] = nil
		if next(offer.leaves) == nil then offer.leaves = nil end
	end
end

-- The sessions of a list in bytes: the moment given up, the whole ones (only those that the base does not have, when there is
-- one), the ones known up to a moment.
local function packSessions(seal, from)
	local had, full, part = {}, {}, {}
	if from then for _, n in ipairs(from.f) do had[n] = true end end
	local now = {}
	for _, n in ipairs(seal.f) do now[n] = true end
	local grown = from ~= nil
	for n in pairs(had) do if not now[n] then grown = false end end
	for _, n in ipairs(seal.f) do if not grown or not had[n] then full[#full + 1] = num(n, 3) end end
	local ids = {}
	for n in pairs(seal.p) do ids[#ids + 1] = n end
	sort(ids)
	for i, n in ipairs(ids) do part[i] = num(n, 3) .. num(seal.p[n], 5) end
	local flags = (grown and 1 or 0) + (seal.o > 0 and 2 or 0) + (#full > 0 and 4 or 0) + (#part > 0 and 8 or 0)
	return char(flags) .. (seal.o > 0 and num(seal.o, 5) or "") .. (#full > 0 and num(#full, 2) .. concat(full) or "") .. (#part > 0 and num(#part, 2) .. concat(part) or "")
end

-- The bytes of the differences of a list:
--   1, flags (1 with the key, 2 told from another list, 4 what the contents here name is gone too), the 32 bytes of the key, the head,
--   the moment and the session of the list they are told from, the sessions known, the names gone, the entries added, then contents
--   to the end.
-- A content that goes along is an added one, and its entry is not said: the receiver works it out from the content. So a change of one
-- record costs its content and little more than the signature. Only the entry of a later set (Sets.Later) is said too.
--
-- A list as bytes, or nil when it is too long for one message. `from`: the list it is told from, or nil: from nothing. `contents`: whether new contents go with it.
-- `known`: who asked has the key already. A short list is told from nothing: as small as its differences, and it serves everybody.
-- `hand` (Engine/Services.lua): { room = bytes, skip = { [leaf] = true } not again }; it gets sent = { the leaves that go } and
-- rest = true when something that is here did not fit. The fourth answer: the contents that go along, { [leaf] = true }.
function Exchange:PackList(seal, yield, from, contents, known, since, hand)
	local node = self.node
	local pk = node.authority:PublicKey(seal.w)
	if not pk then return nil, nil, "key" end
	local withKey = from == nil and not known
	if seal.L.c <= Exchange.SHORT then from, since = nil, nil end
	local add, remove
	if since then   -- the list that the other has is not here: what was written after it, and perhaps that is all
		add, remove = {}, {}
		for _, e in pairs(Seal.Index(seal.L, yield)) do if e.t > since then add[#add + 1] = e end end
		sort(add, function(a, b) return Bytes.Less(a.l, b.l) end)
	else add, remove = Seal.Differences(from and from.L or Seal.EmptyList(), seal.L, yield) end
	sort(add, function(a, b) if a.t ~= b.t then return a.t > b.t end return Bytes.Less(a.l, b.l) end)   -- the newest contents first
	local room, went = hand and hand.room or Wire.Room(Wire.PARTS, "data"), {}
	local function build(limit)
		local entries, more, size, all, named = {}, {}, 0, true, {}
		went = {}
		for _, e in ipairs(add) do
			local rev = contents ~= false and not (hand and hand.skip[e.l]) and (hand or not rests(self, e.s)) and node.ledger.revs[e.l]   -- one that rests: its entry only
			local raw = rev and Wire.PackRevision(rev, seal.w)
			if raw and size + #raw <= limit then
				more[#more + 1], size, went[e.l] = raw, size + #raw, true
				if Sets.Later(e.s) then entries[#entries + 1] = Seal.Pack(e) end   -- who does not know the set cannot make the entry
				for _, name in ipairs(rev.r or {}) do named[name] = true end
				if hand then hand.sent[#hand.sent + 1] = e.l end
			else
				all = false
				if hand and raw then hand.rest = true end
				entries[#entries + 1] = Seal.Pack(e)
			end
		end
		-- what the contents name is gone, as nearly always: not said twice
		local implied = next(named) ~= nil and from ~= nil
		for leaf in pairs(implied and Seal.Index(from.L, yield) or {}) do if named[Revision.Name(leaf)] and not remove[leaf] then implied = false end end
		local gone = {}
		for leaf in pairs(remove) do if not (implied and named[Revision.Name(leaf)]) then gone[#gone + 1] = sub(Bytes.FromText(leaf), 1, 9) end end
		sort(gone, Bytes.Less)
		local told = from ~= nil or since ~= nil
		return concat({ char(1, (withKey and 1 or 0) + (told and 2 or 0) + (implied and 4 or 0)), withKey and pk or "", Wire.PackHead(seal),
			told and num(from and from.t or since, 5) .. num(from and from.n or Exchange.ANY, 3) or "", packSessions(seal, from), Wire.Count(#gone), concat(gone),
			Wire.Count(#entries), concat(entries), concat(more) }), all
	end
	local function attempt(limit)
		if hand then hand.sent, hand.rest = {}, nil end
		return build(limit)
	end
	local limit = room - #attempt(0) + #add * Seal.ENTRY
	local bytes, all = attempt(contents == "small" and min(Exchange.SMALL, limit) or limit)
	if contents == "small" and not all then bytes = attempt(0) end
	while #bytes > room and limit > 100 do limit = limit * 0.7 bytes = attempt(limit) end   -- fewer contents, more entries
	if #bytes > room then bytes = attempt(0) end
	if #bytes > room then return nil, pk, "long" end
	return bytes, pk, from and from.t or since or 0, went
end

-- The writer, the shelf and the stamp of a list that came as bytes.
function Exchange.HeadOf(bytes)
	if byte(bytes, 1) ~= 1 then return nil end
	local head = Wire.ReadHead(bytes, (byte(bytes, 2) or 0) % 2 == 1 and 35 or 3)
	if head then return head.w, head.h, head.t end
end

local function sorted(names) local out = keysOf(names) sort(out) return out end

-- Sends a list: from the one that the others have, whole, or in pieces that go one at a time (Exchange:NextPiece). `offer`: the answer
-- that it belongs to. One or two who asked get the pieces by whisper, four times as fast as on the channel. The second answer: the
-- contents that went along, or nil. The third: the stamp of the list from which the answer goes on, when there is more to say. `always`: Wire:Send.
function Exchange:SendList(seal, from, contents, yield, known, since, offer, always)
	local bytes, pk, stamp, went = self:PackList(seal, yield, from, contents, known, since)
	if not pk then return false end
	local ok, why = nil, "long"
	if bytes then
		told(self, seal.w, seal.h, seal.t, stamp)
		ok, why = self.node.wire:Send("U", bytes, self.audience, nil, "data", "U" .. seal.w .. seal.h .. ":" .. seal.t, always)
		if ok then self.stats.units = self.stats.units + 1 return true, went end
	end
	if why ~= "long" then return false end
	if offer and (from or since) then   -- too much for one message: claimed first, then list after list, as they were written
		if not offer.listClaimed then
			self:Claim(offer, true)
			offer.listClaimed, offer.begun, offer.soon = true, offer.begun or self.node.clock(), true
			return false, nil, offer.have
		end
		local step = self.node.keep:Next(seal.w, seal.h, offer.have)
		local small = step and step.t < seal.t and self:PackList(step, yield, from, contents, known, since)
		if small then
			ok, why = self.node.wire:Send("U", small, self.audience, nil, "data", "U" .. step.w .. step.h .. ":" .. step.t)
			if ok or why == "full" then return ok, nil, ok and step.t or offer.have end
		end
	end
	local targets
	if offer and not offer.open and offer.nLack > 0 and offer.nLack <= Exchange.FEW and seal.h ~= 3 then targets = sorted(offer.lack)
	else told(self, seal.w, seal.h, seal.t, 0) end
	if not offer then
		local key = seal.w .. char(seal.h)
		offer = self.offers[key]
		if not offer then
			offer = { writer = seal.w, shelf = seal.h, at = self.node.clock(), askers = {}, n = 0, lack = {}, nLack = 0 }
			self.offers[key] = offer
		end
	end
	local prints = {}
	for i = 1, 2 ^ seal.L.k do prints[i] = Bytes.FromText(seal.L.q[i]) end
	-- the pages from any one on: who is cut in the middle again and again still gets the last ones
	offer.pages = offer.pages or {}
	offer.pages[#offer.pages + 1] = { seal = seal, at = 1, targets = targets, from = floor(self.node.random() * 2 ^ seal.L.k), head = pk .. Wire.PackHead(seal) .. packSessions(seal) .. concat(prints) }
	offer.begun = offer.begun or self.node.clock()
	return true
end

-- Sends the next piece of a whole list: first those of its head (the key, the head, the sessions), then its pages. Returns true when
-- there are more.
--   2  writer 9, shelf 1, stamp 5, session 3, then  0  which piece of the head  of how many  bytes
--                                              or   page number (1 to 255)  entries
function Exchange:NextPiece(offer)
	local p = offer.pages[1]
	local seal, pieces = p.seal, ceil(#p.head / Exchange.PIECE)
	local i = (p.at - pieces - 1 + p.from) % 2 ^ seal.L.k + 1
	local body = p.at <= pieces and char(0, p.at, pieces) .. sub(p.head, (p.at - 1) * Exchange.PIECE + 1, p.at * Exchange.PIECE)
		or char(i) .. Bytes.FromText(seal.L.l[i])
	body = concat({ char(2), Bytes.FromText(seal.w), char(seal.h), num(seal.t, 5), num(seal.n, 3), body })
	local went = false
	for _, target in ipairs(p.targets or { false }) do
		if self.node.wire:Send("U", body, target and "WHISPER" or self.audience, target or nil, "data") then went = true end
	end
	if not went then return true end   -- the lane is full: the same one again
	self.stats.pages, p.at = self.stats.pages + 1, p.at + 1
	if p.at > pieces + 2 ^ seal.L.k then table.remove(offer.pages, 1) end
	if #offer.pages == 0 then offer.pages = nil return false end
	return true
end

-- Does a content fit in a message with others? If not it goes in slices. What the text form adds is counted, not guessed.
local function fits(self, raw) return self.node.wire:Packets("U", ("x"):rep(10) .. raw, "data") ~= nil end

-- Sends slice number `i` of a content. Returns how many there are, or nil when it was not taken or cannot travel at all.
function Exchange:SendSlice(rev, leaf, i, targets)
	local raw = Wire.Squeeze(Wire.PackRevision(rev))     -- the whole of it: shorter than each slice by itself
	local room = Exchange.PIECE
	local total = ceil(#raw / room)
	if total > Exchange.SLICES then return nil end
	local body = concat({ char(4), Gossip.Short(rev.w), char(Sets.SHELVES[Sets.Get(rev.s).shelf]), Bytes.FromText(Revision.Name(leaf)),
		char(total), char(i), sub(raw, (i - 1) * room + 1, i * room) })
	local went = false
	for _, target in ipairs(targets or { false }) do
		if self.node.wire:Send("U", body, target and "WHISPER" or self.audience, target or nil, "data") then went = true end
	end
	if not went then return 0 end
	self.stats.slices = (self.stats.slices or 0) + 1
	return total
end

-- Sends one message of contents, the first ones of the list that fit: deflated together, so more than their own size says, and those that
-- are like each other (the gear sets) cost little. Returns how many went.
Exchange.DENSE = 5   -- times the room of a message at most: how many fitted the last time is tried first
function Exchange:SendContents(list, dist, target)
	local body, size, room = {}, 10, (self.dense or Exchange.DENSE) * Wire.Room(Wire.PARTS, "data")
	local writer = list[1].rev.w
	for _, c in ipairs(list) do
		local raw = Wire.PackRevision(c.rev, writer)
		if #body > 0 and size + #raw > room then break end
		body[#body + 1], size = raw, size + #raw
	end
	while #body > 0 do
		local ok, why = self.node.wire:Send("U", char(3) .. Bytes.FromText(writer) .. concat(body), dist, target, "data")
		if ok then break end
		if why ~= "long" then return 0 end
		for _ = 1, ceil(#body / 6) do body[#body] = nil end
		self.dense = max(1, (self.dense or Exchange.DENSE) * 0.85)
	end
	self.dense = min(Exchange.DENSE, (self.dense or Exchange.DENSE) * 1.1)
	self.stats.contents = self.stats.contents + #body
	return #body
end

-- Do the contents of an answer go by whisper?
local function whispered(offer) return offer.n <= Exchange.FEW and offer.shelf == 2 and not offer.own end

-- Claims go together, at the next tick (Exchange:Tick): the control lane has one packet a second.
function Exchange:Claim(offer, list, contents)
	self.toClaim[#self.toClaim + 1] = Gossip.Short(offer.writer) .. char(offer.shelf + (list and 16 or 0) + (contents and 32 or 0) + (contents and whispered(offer) and 64 or 0))
	self.stats.claims = self.stats.claims + 1
end

-- A change of this computer: told at once, from the list before it. What was just written in the raid's sets goes along whatever its size, and
-- what does not fit follows without being asked for: who is in an instance cannot ask (Engine/Away.lua).
Exchange.JUST_WRITTEN = 3600   -- seconds
function Exchange:Announce(seal, before, yield, always)
	local raid, node, t = {}, self.node, self.node.clock()
	for _, e in ipairs(self.audience == "GUILD" and (Seal.Differences(before and before.L or Seal.EmptyList(), seal.L, yield)) or {}) do
		if (Sets.Get(e.s) or {}).raid and node.ledger.revs[e.l] and node.host.now() - Revision.Time(e.t) < Exchange.JUST_WRITTEN then raid[e.l] = true end
	end
	local _, went = self:SendList(seal, before, (seal.h ~= 2 or next(raid) ~= nil) and true or "small", yield, nil, nil, nil, always)
	for leaf in pairs(raid) do
		if not (went and went[leaf]) then
			local key = seal.w .. char(seal.h)
			local offer = self.offers[key] or { writer = seal.w, shelf = seal.h, at = t, askers = {}, n = 0, lack = {}, nLack = 0 }
			self.offers[key] = offer
			offer.own, offer.begun, offer.leaves = true, offer.begun or t, offer.leaves or {}
			offer.leaves[Revision.Name(leaf)] = true
		end
	end
	node.gossip[self.audience]:Wake()
end

-- Sends the next message of an answer. Returns true when something is left to say.
function Exchange:Answer(offer, yield)
	local node = self.node
	if offer.pages then return self:NextPiece(offer) or offer.leaves ~= nil or offer.all == true end
	local open = node.ledger:OpenSeals(offer.writer, offer.shelf)
	offer.soon = nil
	if offer.list then
		local one, whole = #open == 1 and offer.have > 0, false
		for _, seal in ipairs(open) do if not one and seal.L.c > 8 then whole = true end end
		if whole and not offer.listClaimed then
			self:Claim(offer, true)
			offer.listClaimed, offer.begun, offer.soon = true, offer.begun or node.clock(), true
			return true
		end
		offer.list = nil
		for _, seal in ipairs(open) do
			local from = one and node.keep:Back(offer.writer, offer.shelf, offer.have, yield) or nil
			local since = one and not from and offer.have or nil
			local _, _, on = self:SendList(seal, from, offer.shelf ~= 2 and true or "small", yield, offer.have > 0 or not offer.key, since, offer)
			if on then offer.list, offer.have = true, on return true end
		end
		offer.listClaimed = nil
		offer.lack, offer.nLack, offer.open, offer.key = {}, 0, nil, nil
		return offer.pages ~= nil or offer.leaves ~= nil or offer.all == true
	end
	local list, size = {}, 0
	for leaf, rev in pairs(holding(self, offer.writer, offer.shelf)) do
		local name = Revision.Name(leaf)
		if (offer.all or (offer.leaves and offer.leaves[name])) and not (offer.served and offer.served[name]) then
			list[#list + 1], size = { rev = rev, leaf = leaf, name = name }, size + #(rev.b or "")
		end
	end
	if #list == 0 then return false end
	sort(list, function(a, b) if a.rev.t ~= b.rev.t then return a.rev.t > b.rev.t end return a.leaf < b.leaf end)   -- the newest first
	local whisper = whispered(offer)
	if not offer.begun and (whisper or size > Exchange.LONG) then
		self:Claim(offer, false, true)
		offer.begun, offer.soon = self.node.clock(), true
		return true
	end
	local targets = nil
	if whisper then targets = sorted(offer.askers) end
	offer.served = offer.served or {}
	if not fits(self, Wire.PackRevision(list[1].rev)) then   -- one at a time, a slice for each message
		local c = list[1]
		local i = offer.slicing == c.name and offer.slice + 1 or 1
		local total = self:SendSlice(c.rev, c.leaf, i, targets)
		if total == 0 then return true end                    -- the lane is full: the same one again
		offer.slicing, offer.slice = c.name, i
		if total and i < total then return true end
		offer.slicing = nil
		offer.served[c.name] = self.node.clock()
		return #list > 1
	end
	local n = 0
	if targets then for _, asker in ipairs(targets) do n = max(n, self:SendContents(list, "WHISPER", asker)) end
	else n = self:SendContents(list, self.audience) end
	for i = 1, n do offer.served[list[i].name] = self.node.clock() end
	return n < #list
end

-- What was asked for while an answer was being made, put into it.
function Exchange:Join(offer, other)
	if other.list then
		offer.list, offer.have, offer.open = true, offer.list and min(offer.have, other.have) or other.have, offer.open or other.open
		offer.key = offer.key or other.key
		for name in pairs(other.lack) do if not offer.lack[name] then offer.lack[name], offer.nLack = true, offer.nLack + 1 end end
	end
	for name in pairs(other.askers) do if not offer.askers[name] then offer.askers[name], offer.n = true, offer.n + 1 end end
	if other.all then offer.all = true end
	for name in pairs(other.leaves or {}) do offer.leaves = offer.leaves or {} offer.leaves[name] = true end
	for _, p in ipairs(other.pages or {}) do offer.pages = offer.pages or {} offer.pages[#offer.pages + 1] = p end
	if other.want then
		offer.want = offer.want or {}
		for name, w in pairs(other.want) do offer.want[name] = w end
	end
end

Part.told = told   -- for Engine/Incoming.lua
