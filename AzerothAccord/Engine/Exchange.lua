-- Engine/Exchange: asking, answering, resuming (M29.3, SPEC-29 §9.3, §9.4). Lua 5.1. The engine is off.
--
-- The state of a transfer is only "what the lists name, less what is here". So a transfer cut at any moment, by a lost packet, a
-- /reload or a provider that left, goes on by itself: the next question names only the rest. No acknowledgement, no chosen
-- provider, no list of who has what.
--
--   WANT   on the channel of the audience: for each writer and shelf the stamp of the list that is here, and the contents that are
--          missing. One question for everything, after a short wait to collect; asked again after 40 s, then twice as long each time
--   CLAIM  "I answer these": the others who could stay silent. Before every answer by whisper, which they do not hear, and before
--          every long one. Each writer's part may come from somebody else, so several providers work at the same time
--   UNIT   1 the differences of a list from one that the asker has, with new contents while there is room
--          2 a whole list in pieces, when it does not fit in a message: its head (with the sessions and the
--            fingerprints of the pages) and its pages, each of which can be checked alone, whoever sent it
--          3 contents of one writer
--          4 a slice of one content that does not fit in a message (a catalogue, a page of the handbook, a logo): deflated when that
--            helps. The slices of one sender are put together, and then it is a content like the others
-- One answer on the channel serves everybody who hears it: who was about to ask the same waits, and who was about to answer the same
-- leaves out what was said. So an answer is made one message at a time, as late as possible. Each revision is checked and written
-- alone.
--
-- A content that only an officer's confirmation holds (its writer was an officer and took it out, SPEC-29 §10.4) is in no list of its
-- writer: it is asked for and given like those of the list, on the same shelf.
--
-- The node (Engine/Node.lua): ledger, authority, gate, keep, wire, gossip, clock(), random(), online(), wants(set) true when
-- this client syncs the set now, job(label, fn) runs fn(yield) in the executor. While a job waits, others may change every table.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Exchange = {}
Exchange.__index = Exchange
ns.Engine.Exchange, ns.modules = Exchange, ns.modules or {}
ns.modules.EngineExchange = Exchange

local pairs, ipairs, next, setmetatable, type = pairs, ipairs, next, setmetatable, type
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local sub, byte, char = string.sub, string.byte, string.char
local concat, sort = table.concat, table.sort
local Bytes, Sets, Revision, Seal, Wire = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Wire
local Gossip = ns.Engine.Gossip
local num, read = Bytes.Number, Bytes.Read

Exchange.WANT_WAIT = 20       -- seconds at most before a question, to collect
Exchange.UNIT_WAIT = 50       -- before an answer on the channel: the longer, the more who lack the same it serves
Exchange.WHISPER_WAIT = 15    -- before one by whisper, which serves who asked only
Exchange.AGAIN = { 40, 1200 } -- the wait of a question that brought nothing, and its longest
Exchange.JUST = 10            -- seconds: a list that everybody was told so lately is not told again to who asks: the question was on its way
Exchange.NOTHING = 32         -- in a question, with the shelf: no list of this writer is here (its moment is not said)
Exchange.NAMED = 64           -- contents are named
Exchange.HAS_KEY = 16         -- in a question, with the shelf: the key of this writer is here
Exchange.ALL = 255            -- in a question: every content of this list
Exchange.NAMES = 60           -- contents named one by one; more: ALL
Exchange.FEW = 2              -- askers that are answered by whisper; more: on the channel
Exchange.SMALL = 420          -- bytes of new contents that go with the list of the shelf `page`
Exchange.LONG = 400           -- bytes: an answer over this is claimed first
Exchange.SHORT = 4            -- entries: a list that is told whole
Exchange.SAME = 5             -- seconds: two claims as near as this are at the same moment
Exchange.FLIGHT = 10          -- seconds that a message may wait here and travel: before that, who asks for it again may still get it
Exchange.NEXT = 4             -- seconds between two messages of one answer
Exchange.OPEN_BUSY = 2        -- packets waiting for the channel: over it an answer for all waits, and somebody else may say it
Exchange.BUSY = 6             -- packets waiting in the data lane: over it an answer waits
Exchange.TOLD = { 60, 21600 } -- seconds: a list that was told is not told again unasked, and the longest wait
Exchange.NEEDS = 500          -- lists named by others and not here; full: one of who named most makes room
Exchange.GIVE_UP = 6          -- questions without an answer about a list that somebody named: about half an hour
Exchange.IDLE = 20            -- names that came to nothing, from one sender in an hour: the rest of the hour theirs are not believed
Exchange.TOLDS = 1000
Exchange.WANTS = 10           -- questions of one sender in a minute
Exchange.SAME_WANT = 30       -- seconds: the same question of the same sender is not answered twice
Exchange.EMPTY = 2            -- claims about the same line that came to nothing: for the rest of the hour that sender's are not believed
Exchange.HALF = 40            -- lists half here, of everybody
Exchange.HALF_SENDER = 6      -- of one sender: more than its ACTIVE answers. Full: the one that has waited longest for a piece goes ...
Exchange.HALF_REST = 15       -- ... if it has waited for so many seconds: a piece of it got lost
Exchange.FLOW = 15            -- seconds since something that was asked for came: what was asked too is on its way, and not asked again
Exchange.FIRST_TRIES = 3      -- questions about a list or the open page: after them the rest is asked for too
Exchange.FIRST_WAIT = 5       -- seconds between two looks whether the open page is here
Exchange.HALF_TIME = 180      -- seconds of the server without a piece: saved, so that a /reload in the middle does not start again
Exchange.HALF_BYTES = 262144  -- of all of them, before a new one begins
Exchange.ACTIVE = 4           -- long answers at the same time: the others wait, and somebody else may take them
Exchange.WHOLE = 40           -- entries: a list over this is not told to who did not ask for it, only named
Exchange.CLAIM_NEXT = 3       -- seconds between a claim and what it announces: two who claim at the same moment hear each other first
Exchange.PIECE_NEXT = 1       -- seconds between two pieces of a list
Exchange.SLICES = 24          -- of one content: over the largest set
Exchange.CUTS = 20            -- contents half here, of everybody; 2 of one sender
Exchange.CUT_TIME = 600
Exchange.PIECE = 1100         -- bytes of the head of a list in one message

function Exchange.New(node, audience)
	local saved = node.g
	if type(saved.half) ~= "table" then saved.half = {} end
	if type(saved.half[audience]) ~= "table" then saved.half[audience] = {} end
	local half, n, now = saved.half[audience], 0, node.host.now()
	for key, h in pairs(half) do
		local good = type(h) == "table" and type(h.at) == "number" and math.abs(now - h.at) <= Exchange.HALF_TIME and type(h.by) == "string"
			and type(h.size) == "number" and (h.total == nil or type(h.total) == "number") and type(h.head) == "table" and type(h.pages) == "table"
		for _, part in ipairs(good and { h.head, h.pages } or {}) do
			for i, text in pairs(part) do if type(i) ~= "number" or type(text) ~= "string" then good = false end end
		end
		if good then n = n + 1 else half[key] = nil end
	end
	return setmetatable({ node = node, audience = audience, need = {}, offers = {}, half = half, nHalf = n, claimed = {}, toClaim = {}, cuts = {}, gaps = {}, told = {}, wantAt = nil, nNeed = 0, nTold = 0, senders = {},
		stats = { wants = 0, units = 0, claims = 0, pages = 0, contents = 0, heard = 0, useless = 0, ignored = {} } }, Exchange)
end

local ANY = 16777215   -- the number of a session, where the one that the other has is not known
local function soon(self, wait)
	local at = self.node.clock() + Gossip.Jitter(self.node, wait)
	if not self.wantAt or at < self.wantAt then self.wantAt = at end
end

---------------------------------------------------------------------------------------------------------------------
-- What is missing here
---------------------------------------------------------------------------------------------------------------------
-- What one sender did in this hour and in this minute. Bounded by the members of the guild: the server says who sends.
local function senderOf(self, name)
	local t = self.node.clock()
	local s = self.senders[name]
	if not s then s = { idle = 0, hour = 0, wants = 0, minute = 0, asked = {}, empty = {} } self.senders[name] = s end
	if s.hour ~= floor(t / 3600) then s.hour, s.idle, s.empty = floor(t / 3600), 0, {} end
	if s.minute ~= floor(t / 60) then
		s.minute, s.wants = floor(t / 60), 0
		for k, at in pairs(s.asked) do if t - at > Exchange.SAME_WANT then s.asked[k] = nil end end
	end
	return s
end

local function dropNeed(self, key)
	if self.need[key] then self.need[key], self.nNeed = nil, self.nNeed - 1 end
end

-- Takes out one need of the sender that named most. False when that is `by` itself.
local function roomFor(self, by)
	local count, most = {}, nil
	for _, need in pairs(self.need) do
		local who = need.by or ""
		count[who] = (count[who] or 0) + 1
		if not most or count[who] > count[most] or (count[who] == count[most] and who < most) then most = who end
	end
	if (count[by or ""] or 0) + 1 >= count[most] then return false end
	local old
	for key, need in pairs(self.need) do
		if (need.by or "") == most and (not old or need.tries > self.need[old].tries) then old = key end
	end
	dropNeed(self, old)
	return true
end

-- Somebody named a line that is newer than the one here (or is not here). `short`: the first bytes of the writer. `by`: who says
-- so; a line is only a word until the signed list comes, so who names many that nobody has is not believed for a while.
function Exchange:Need(short, shelf, t, by)
	if Revision.Time(t) > self.node.host.now() + ns.Engine.Gate.FUTURE then return end   -- no such list would be taken
	local key = short .. char(shelf)
	local need = self.need[key]
	if not need or t > need.t then
		if by and senderOf(self, by).idle >= Exchange.IDLE then return end
		if need and need.by == by then need.t = t return end   -- the same one says a later moment: the waits go on as they were
		if not need then
			if self.nNeed >= Exchange.NEEDS and not roomFor(self, by) then return end   -- the next beacon names it again
			self.nNeed = self.nNeed + 1
		end
		self.need[key] = { short = short, shelf = shelf, t = t, at = 0, wait = Exchange.AGAIN[1], by = by, tries = 0 }
		soon(self, Exchange.WANT_WAIT)
	elseif need.at <= self.node.clock() then soon(self, Exchange.WANT_WAIT) end
end

-- The contents of a writer's shelf may be missing: a list came, or a page was opened.
function Exchange:Gap(writer, shelf)
	self.gaps[writer .. char(shelf)] = { writer = writer, shelf = shelf, at = 0, wait = Exchange.AGAIN[1] }
	soon(self, Exchange.WANT_WAIT)
end

-- Every list is looked at again: a page was opened, the rights changed.
function Exchange:LookAgain()
	for writer, shelves in pairs(self.node.ledger.seals) do
		for _, shelf in ipairs(self.node.gossip[self.audience].shelves) do if shelves[shelf] then self:Gap(writer, shelf) end end
	end
	for _, c in ipairs(self:Confirmed()) do if c.shelf then self:Gap(c.w, c.shelf) end end
end

-- What officers confirm on the shelves of this audience: { { l = leaf, s = set, w = writer, shelf } }. Few: only former officers have any.
function Exchange:Confirmed()
	local ledger, out = self.node.ledger, {}
	for leaf, by in pairs(ledger.endorsers) do
		for id in pairs(by) do
			local said = ledger.revs[id]
			local body = said and Revision.Body(said)
			local set = body and Sets.Get(body.s)
			local shelf = set and Sets.SHELVES[set.shelf]
			if shelf and Bytes.IsText(body.w, Revision.WRITER) then
				for _, mine in ipairs(self.node.gossip[self.audience].shelves) do
					if mine == shelf then out[#out + 1] = { l = leaf, s = body.s, w = body.w, shelf = shelf, t = said.t } end
				end
				break
			end
		end
	end
	return out
end

-- The contents that are missing and that this client syncs.
local function missing(self, writer, shelf, confirmed)
	local node, out, seen = self.node, {}, {}
	local function refused(leaf) return node.gate:IsRefused(leaf) end
	for _, e in ipairs(node.ledger:Missing(writer, shelf, nil, refused)) do
		if node.wants(e.s) then out[#out + 1], seen[e.l] = e, true end
	end
	for _, c in ipairs(confirmed or self:Confirmed()) do
		if c.w == writer and c.shelf == shelf and not seen[c.l] and not node.ledger.revs[c.l] and node.wants(c.s) and not refused(c.l)
			and node.ledger:EndorsedNow(c.l) then out[#out + 1] = c end
	end
	return out
end

-- The open page first (SPEC-29 §9.3). Of what is missing of one writer, what that page shows; nothing of it: all the rest. The second
-- answer is "page", or "rest" while nothing else may be asked: the lists and the page of the other writers come before it.
local function firstOf(self, list)
	local wanted, out = self.node.first, {}
	if not wanted then return list end
	for _, e in ipairs(list) do if wanted(e.s) then out[#out + 1] = e end end
	if #out > 0 then return out, "page" end
	return list, "rest"
end

-- Is a list, or something of the open page, still on its way? What was asked for FIRST_TRIES times and did not come holds nothing up.
local function pageComing(self)
	for _, need in pairs(self.need) do if need.shelf == 2 and need.tries <= Exchange.FIRST_TRIES then return true end end
	for _, gap in pairs(self.gaps) do if gap.shelf == 2 and gap.first ~= "rest" and (gap.tries or 0) <= Exchange.FIRST_TRIES then return true end end   -- nil: not looked at yet
	return false
end

-- The contents of a writer's shelf that are here, and what they are called: { [leaf] = revision }.
local function holding(self, writer, shelf)
	local revs, out = self.node.ledger.revs, {}
	for leaf in pairs(self.node.ledger:Entries(writer, shelf)) do out[leaf] = revs[leaf] end
	for _, c in ipairs(self:Confirmed()) do
		local rev = revs[c.l]
		if rev and rev.w == writer and c.shelf == shelf and Sets.SHELVES[Sets.Get(rev.s).shelf] == shelf then out[c.l] = rev end
	end
	return out
end

-- The stamp of the one open list that is here: the base of the differences. 0 when there is none, or more than one.
local function base(self, writer, shelf)
	local open = self.node.ledger:OpenSeals(writer, shelf)
	return #open == 1 and open[1].t or 0
end

-- A question goes together with those whose moment is near: in the last quarter of their wait (`wait` is the next one, twice as long).
local function due(q, t) return q.at <= t + q.wait / 8 end
local function again(self, q, t, changed)
	if changed then q.wait = Exchange.AGAIN[1] end
	q.at = t + q.wait * (0.9 + 0.2 * self.node.random())   -- not all at the same moment
	q.wait = min(q.wait * 2, Exchange.AGAIN[2])
end

-- One line of a question: writer 4, shelf with the flags 1, the moment of the list that is here 5, the number of contents and their
-- names 9 each. What is nothing is not said.
local function item(short, shelf, have, hasKey, n, names)
	return short .. char(shelf + (hasKey and Exchange.HAS_KEY or 0) + (have == 0 and Exchange.NOTHING or 0) + (n and Exchange.NAMED or 0))
		.. (have == 0 and "" or num(have, 5)) .. (n and char(n) .. names or "")
end
local function readItem(bytes, at)
	local flags = byte(bytes, at + 4)
	if not flags then return nil end
	local q = { short = sub(bytes, at, at + 3), shelf = flags % 16, hasKey = floor(flags / 16) % 2 == 1, have = 0, n = 0 }
	at = at + 5
	if floor(flags / 32) % 2 == 0 then
		q.have = read(bytes, at, 5)
		if not q.have then return nil end
		at = at + 5
	end
	if floor(flags / 64) % 2 == 1 then
		q.n = byte(bytes, at)
		if not q.n then return nil end
		at = at + 1
		if q.n == Exchange.ALL then q.names = "all"
		elseif at + q.n * 9 - 1 > #bytes then return nil
		else
			q.names = {}
			for i = 1, q.n do q.names[i] = Bytes.ToText(sub(bytes, at + (i - 1) * 9, at + i * 9 - 1)) end
			at = at + q.n * 9
		end
	end
	return q, at
end
Exchange.Item, Exchange.ReadItem = item, readItem

local function keysOf(t) local out = {} for k in pairs(t) do out[#out + 1] = k end return out end

function Exchange:Ask(yield)
	local node, t, items, soonest, confirmed = self.node, self.node.clock(), {}, nil, nil
	local gossip = node.gossip[self.audience]
	self.wantAt = nil
	for _, key in ipairs(keysOf(self.need)) do
		local need = self.need[key]
		if need then
			local here, writer = false, nil
			for _, w in ipairs(gossip:Find(need.short)) do
				writer = writer or w
				local myT, till = gossip:Line(w, need.shelf), node.authority:RevokedAt(w)
				if myT and myT >= need.t or till and need.t > till then here = true end
			end
			if here then dropNeed(self, key)
			elseif due(need, t) and need.tries > 0 and t - (self.flowAt or -1e9) < Exchange.FLOW then
				need.wait, need.at = Exchange.AGAIN[1], t + Exchange.FLOW + node.random() * 5
			elseif due(need, t) and need.tries >= Exchange.GIVE_UP then
				if need.by then local s = senderOf(self, need.by) s.idle = s.idle + 1 end
				dropNeed(self, key)
			elseif due(need, t) then
				items[#items + 1] = item(need.short, need.shelf, writer and not need.whole and base(self, writer, need.shelf) or 0, writer ~= nil)
				need.tries = need.tries + 1
				again(self, need, t)
			end
			if self.need[key] then soonest = min(soonest or need.at, need.at) end
		end
	end
	for _, key in ipairs(keysOf(self.gaps)) do
		local gap = self.gaps[key]
		local short = gap and Gossip.Short(gap.writer)
		if gap and due(gap, t) and not self.need[short .. char(gap.shelf)] then
			confirmed = confirmed or self:Confirmed()
			local list, first = missing(self, gap.writer, gap.shelf, confirmed), nil
			if gap.shelf == 2 then list, first = firstOf(self, list) end
			if first ~= gap.first then gap.first, gap.tries, gap.left = first, 0, nil end   -- the page is here now, or another one was opened
			if #list == 0 then self.gaps[key], gap = nil, nil
			elseif first == "rest" and not gap.left and pageComing(self) then gap.at = t + Exchange.FIRST_WAIT
			elseif gap.left and t - (self.flowAt or -1e9) < Exchange.FLOW then
				gap.wait, gap.at = Exchange.AGAIN[1], t + Exchange.FLOW + node.random() * 5
			else
				local names, few = {}, #list <= Exchange.NAMES
				if few then for i, e in ipairs(list) do names[i] = sub(Bytes.FromText(e.l), 1, 9) end end
				items[#items + 1] = item(short, gap.shelf, base(self, gap.writer, gap.shelf), true, few and #list or Exchange.ALL, concat(names))
				again(self, gap, t, gap.left ~= nil and #list < gap.left)
				gap.left, gap.tries = #list, (gap.tries or 0) + 1
			end
			if yield then yield() end
		end
		if gap then soonest = min(soonest or gap.at, gap.at) end
	end
	self:SendItems(items)
	if soonest then soonest = max(soonest, t + 1) self.wantAt = min(self.wantAt or soonest, soonest) end
end

-- The parts of a question, in as many messages as they need.
function Exchange:SendItems(items)
	local body, size, room = {}, 0, Wire.Room(Wire.PARTS, "control")
	local function send()
		if #body == 0 then return end
		local ok, why = self.node.wire:Send("W", concat(body), self.audience, nil, "control")
		if ok then self.stats.wants = self.stats.wants + 1
		elseif why == "long" and #body > 1 then   -- more escapes than usual: in two halves
			local first, second = {}, {}
			for i, item in ipairs(body) do if i <= #body / 2 then first[#first + 1] = item else second[#second + 1] = item end end
			self:SendItems(first) self:SendItems(second)
		end
		body, size = {}, 0
	end
	for _, item in ipairs(items) do
		if size + #item > room then send() end
		body[#body + 1], size = item, size + #item
	end
	send()
end

---------------------------------------------------------------------------------------------------------------------
-- What others miss
---------------------------------------------------------------------------------------------------------------------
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
			local asked, all = {}, true
			if names ~= "all" then
				for _, name in ipairs(names) do asked[name] = true end
				for _, e in ipairs(missing(self, w, shelf)) do if not asked[Revision.Name(e.l)] then all = false end end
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
	else empty[key] = (empty[key] or 0) + (n == Exchange.ALL and 0.25 or 1) end   -- of so many it cannot be seen: more patience
end

-- Somebody came in (again): what it lacks now says nothing about the answers to its last questions.
function Exchange:CameIn(sender)
	for _, c in pairs(self.claimed) do c.want[sender] = nil end
end

function Exchange:OnWant(bytes, sender)
	local s = senderOf(self, sender)
	s.wants = s.wants + 1
	if s.wants > Exchange.WANTS then return end
	local at, node = 1, self.node
	local gossip = node.gossip[self.audience]
	while at <= #bytes do
		local q
		q, at = readItem(bytes, at)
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
				local can = names == "all" and "all" or {}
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

-- A claim: the writer (4 bytes) and the shelf, +16 when the list goes too, +32 when the contents do. The later one counts: who is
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
local function readSessions(bytes, at, from)
	local flags = byte(bytes, at)
	if not flags or flags > 15 or (flags % 2 == 1 and not from) then return nil end
	local o, full, part = 0, {}, {}
	at = at + 1
	if floor(flags / 2) % 2 == 1 then
		o = read(bytes, at, 5)
		if not o then return nil end
		at = at + 5
	end
	if flags % 2 == 1 then for _, s in ipairs(from.f) do full[#full + 1] = s end end
	if floor(flags / 4) % 2 == 1 then
		local n = read(bytes, at, 2)
		if not n or n > Seal.MAX_SESSIONS or at + 1 + n * 3 > #bytes then return nil end
		for i = 1, n do full[#full + 1] = read(bytes, at + 2 + (i - 1) * 3, 3) end
		at = at + 2 + n * 3
	end
	sort(full)
	if flags >= 8 then
		local m = read(bytes, at, 2)
		if not m or m > Seal.MAX_SESSIONS or at + 1 + m * 8 > #bytes then return nil end
		for i = 1, m do part[read(bytes, at + 2 + (i - 1) * 8, 3)] = read(bytes, at + 5 + (i - 1) * 8, 5) end
		at = at + 2 + m * 8
	end
	return { o = o, f = full, p = part }, at
end

-- The bytes of the differences of a list:
--   1, flags (1 with the key, 2 told from another list, 4 what the contents here name is gone too), the 32 bytes of the key, the head,
--   the moment and the session of the list they are told from, the sessions known, the names gone, the entries added, then contents
--   to the end.
-- A content that goes along is an added one, and its entry is not said: the receiver works it out from the content. So a change of one
-- record costs its content and little more than the signature.
--
-- A list as bytes, or nil when it is too long for one message. `from`: the list it is told from, or nil: from nothing. `contents`: whether new contents go with it.
-- `known`: who asked has the key already. A short list is told from nothing: as small as its differences, and it serves everybody.
-- `hand` (Engine/Services.lua): { room = bytes, skip = { [leaf] = true } not again }; it gets sent = { the leaves that go } and
-- rest = true when something that is here did not fit.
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
	local room = hand and hand.room or Wire.Room(Wire.PARTS, "data")
	local function build(limit)
		local entries, more, size, all, named = {}, {}, 0, true, {}
		for _, e in ipairs(add) do
			local rev = contents ~= false and not (hand and hand.skip[e.l]) and node.ledger.revs[e.l]
			local raw = rev and Wire.PackRevision(rev, seal.w)
			if raw and size + #raw <= limit then
				more[#more + 1], size = raw, size + #raw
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
			told and num(from and from.t or since, 5) .. num(from and from.n or ANY, 3) or "", packSessions(seal, from), Wire.Count(#gone), concat(gone),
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
	return bytes, pk, from and from.t or since or 0
end

-- The writer, the shelf and the stamp of a list that came as bytes.
function Exchange.HeadOf(bytes)
	if byte(bytes, 1) ~= 1 then return nil end
	local head = Wire.ReadHead(bytes, (byte(bytes, 2) or 0) % 2 == 1 and 35 or 3)
	if head then return head.w, head.h, head.t end
end

local function sorted(names) local out = keysOf(names) sort(out) return out end

-- Sends a list: from the one that the others have, whole, or in pieces that go one at a time (Exchange:NextPiece). `offer`: the answer
-- that it belongs to. One or two who asked get the pieces by whisper, four times as fast as on the channel.
function Exchange:SendList(seal, from, contents, yield, known, since, offer)
	local bytes, pk, stamp = self:PackList(seal, yield, from, contents, known, since)
	if not pk then return false end
	local ok, why = nil, "long"
	if bytes then
		told(self, seal.w, seal.h, seal.t, stamp)
		ok, why = self.node.wire:Send("U", bytes, self.audience, nil, "data")
		if ok then self.stats.units = self.stats.units + 1 return true end
	end
	if why ~= "long" then return false end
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
local function fits(self, raw) return #raw + 10 <= Wire.Room(Wire.PARTS, "data") and self.node.wire:Packets("U", ("x"):rep(10) .. raw, "data") ~= nil end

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

-- Sends one message of contents, the first ones of the list that fit. Returns how many went.
function Exchange:SendContents(list, dist, target)
	local body, size, room = {}, 10, Wire.Room(Wire.PARTS, "data")
	local writer = list[1].rev.w
	for _, c in ipairs(list) do
		local raw = Wire.PackRevision(c.rev, writer)
		if size + #raw > room then break end
		body[#body + 1], size = raw, size + #raw
	end
	while #body > 0 do
		local ok, why = self.node.wire:Send("U", char(3) .. Bytes.FromText(writer) .. concat(body), dist, target, "data")
		if ok then break end
		if why ~= "long" then return 0 end
		body[#body] = nil   -- more escapes than usual
	end
	self.stats.contents = self.stats.contents + #body
	return #body
end

-- Claims go together, at the next tick (Exchange:Tick): the control lane has one packet a second.
function Exchange:Claim(offer, list, contents)
	self.toClaim[#self.toClaim + 1] = Gossip.Short(offer.writer) .. char(offer.shelf + (list and 16 or 0) + (contents and 32 or 0))
	self.stats.claims = self.stats.claims + 1
end

-- A change of this computer: told at once, from the list before it.
function Exchange:Announce(seal, before, yield)
	self:SendList(seal, before, seal.h == 2 and "small" or true, yield)
	self.node.gossip[self.audience]:Wake()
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
		offer.list, offer.listClaimed = nil, nil
		for _, seal in ipairs(open) do
			local from = one and node.keep:Back(offer.writer, offer.shelf, offer.have, yield) or nil
			local since = one and not from and offer.have or nil
			self:SendList(seal, from, offer.shelf ~= 2 and true or "small", yield, offer.have > 0 or not offer.key, since, offer)
		end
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
	local whisper = offer.n <= Exchange.FEW and offer.shelf == 2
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

---------------------------------------------------------------------------------------------------------------------
-- What comes
---------------------------------------------------------------------------------------------------------------------
-- A list is here, or is not needed: the questions and answers about it are settled.
local function settled(self, writer, shelf, t)
	local key = Gossip.Short(writer) .. char(shelf)
	local need = self.need[key]
	if need and need.t <= t then dropNeed(self, key) end
	local offer = self.offers[writer .. char(shelf)]
	if offer and offer.list and (self.node.gossip[self.audience]:Line(writer, shelf) or 0) <= t then
		offer.list = nil
		if not offer.leaves and not offer.all then self.offers[writer .. char(shelf)] = nil end
	end
end

-- `alone`: it was whispered, so the others did not hear it. Returns how many could not enter now.
-- `writer`: the one that the message says once for all; `leaves`: theirs, in order, when they were worked out already.
local function contentsOf(self, bytes, at, sender, yield, alone, writer, leaves)
	local n, i = 0, 0
	while at <= #bytes do
		local rev, nextAt = Wire.ReadRevision(bytes, at, writer)
		if not rev then break end
		at, i = nextAt, i + 1
		local leaf = leaves and leaves[i]
		if self.node.wants(rev.s) then
			local word, why
			word, why, leaf = self.node.gate:Revision(rev, sender, yield, leaf)
			if word == "taken" then
				if why ~= "same" then self.flowAt = self.node.clock() end
				if rev.s == "_endorse" or rev.s == "_endorse!" then   -- what it confirms may be in no list
					local body = Revision.Body(rev)
					local set = body and Sets.Get(body.s)
					if set and Bytes.IsText(body.w, Revision.WRITER) and Sets.SHELVES[set.shelf] then self:Gap(body.w, Sets.SHELVES[set.shelf]) end
				end
			elseif word == "wait" then n = n + 1 end
		end
		if not alone then self:Heard(rev, leaf, yield) end
	end
	return n
end

local function list(self, seal, pk, sender, yield, guessed)
	local node = self.node
	local word, why = node.gate:List(seal, pk, sender, yield, guessed)
	if word == "taken" then
		settled(self, seal.w, seal.h, seal.t)
		if why == nil then
			self.flowAt = node.clock()
			node.gossip[self.audience]:Wake()
			self:Gap(seal.w, seal.h)
			if node.listed then node.listed(seal) end
		else self.stats.useless = self.stats.useless + 1 end
	elseif why == "base" then
		local key = Gossip.Short(seal.w) .. char(seal.h)
		self:Need(Gossip.Short(seal.w), seal.h, seal.t)
		local need = self.need[key]
		if need and not need.whole then need.whole, need.at = true, 0 soon(self, Exchange.WANT_WAIT) end
	end
	return word
end

-- A list that says nothing that can be used here: why, for the report.
local function ignored(self, why)
	local n = self.stats.ignored
	n[why] = (n[why] or 0) + 1
end

local function differences(self, bytes, sender, yield, alone)
	local node, at, pk = self.node, 3, nil
	local flags = byte(bytes, 2)
	if not flags or flags > 7 then return ignored(self, "head") end
	if flags % 2 == 1 then pk, at = sub(bytes, 3, 34), 35 end
	local head
	head, at = Wire.ReadHead(bytes, at)
	if not head then return ignored(self, "head") end
	local shelves = node.gossip[self.audience].shelves
	if head.h ~= shelves[1] and head.h ~= shelves[2] then return ignored(self, "shelf") end
	local fromT, fromN = 0, 0
	if floor(flags / 2) % 2 == 1 then
		fromT, fromN = read(bytes, at, 5), read(bytes, at + 5, 3)
		if not fromN then return ignored(self, "head") end
		at = at + 8
	end
	local from = nil
	if fromT > 0 then
		for _, seal in ipairs(node.ledger:OpenSeals(head.w, head.h)) do if seal.t == fromT and (seal.n == fromN or fromN == ANY) then from = seal end end
	end
	local needed = node.gate:Needs(head.w, head.h, head.t, head.n)
	told(self, head.w, head.h, head.t, fromT)
	if not needed then settled(self, head.w, head.h, head.t) end
	if fromT > 0 and not from and needed then   -- told from a list that is not here
		self:Need(Gossip.Short(head.w), head.h, head.t)
		return ignored(self, "base")
	end
	local sessions
	if fromT > 0 and not from then sessions, at = readSessions(bytes, at, { f = {} })   -- only to find where the contents begin
	else sessions, at = readSessions(bytes, at, from) end
	if not sessions then return ignored(self, "sessions") end
	local implied, nGone, nAdd = flags >= 4, nil, nil
	nGone, at = Wire.ReadCount(bytes, at)
	if not nGone or at + nGone * 9 > #bytes then return ignored(self, "gone") end
	local gone = {}
	for i = 1, nGone do gone[Bytes.ToText(sub(bytes, at + (i - 1) * 9, at - 1 + i * 9))] = true end
	nAdd, at = Wire.ReadCount(bytes, at + nGone * 9)
	if not nAdd or at - 1 + nAdd * Seal.ENTRY > #bytes then return ignored(self, "entries") end
	local add = {}
	for i = 1, nAdd do
		add[i] = Seal.ReadEntry(bytes, at + (i - 1) * Seal.ENTRY)
		if not add[i].s then return ignored(self, "set") end
	end
	at = at + nAdd * Seal.ENTRY
	local leaves = {}
	if needed then
		local from2 = at
		while from2 <= #bytes do   -- the entries of the contents that go along
			local rev, nextAt = Wire.ReadRevision(bytes, from2, head.w)
			local leaf = rev and Revision.Leaf(rev, yield)
			if not leaf then return ignored(self, "content") end
			from2 = nextAt
			leaves[#leaves + 1], add[#add + 1] = leaf, Seal.Entry(rev, leaf)
			if implied then for _, name in ipairs(rev.r or {}) do gone[name] = true end end
		end
		local remove = {}
		if next(gone) and from then for leaf in pairs(Seal.Index(from.L, yield)) do if gone[Revision.Name(leaf)] then remove[leaf] = true end end end
		local built = Seal.Edit(from and from.L or Seal.EmptyList(), add, remove, yield)
		if not built then return ignored(self, "edit") end
		list(self, { w = head.w, h = head.h, t = head.t, n = head.n, g = head.g, L = built, f = sessions.f, p = sessions.p, o = sessions.o, d = "" }, pk, sender,
			yield, from ~= nil or built.c ~= head.count)
	end
	return contentsOf(self, bytes, at, sender, yield, alone, head.w, leaves)
end

-- A slice of a content that is missing here. What is put together is read like any other content: the gate works out its leaf.
local function slice(self, bytes, sender, yield, alone)
	local short, shelf, name = sub(bytes, 2, 5), byte(bytes, 6), sub(bytes, 7, 15)
	local total, i = byte(bytes, 16), byte(bytes, 17)
	if not i or i < 1 or i > total or total > Exchange.SLICES or #bytes < 18 then return end
	local node, t, key = self.node, self.node.clock(), sender .. "|" .. name
	local cut, writer = self.cuts[key], nil
	if not cut then
		local text = Bytes.ToText(name)
		for _, w in ipairs(node.gossip[self.audience]:Find(short)) do
			for _, e in ipairs(missing(self, w, shelf)) do if Revision.Name(e.l) == text then writer = w end end
		end
		if not writer then return end
		local all, his = 0, 0
		for k, c in pairs(self.cuts) do
			if t - c.at > Exchange.CUT_TIME then self.cuts[k] = nil
			else all = all + 1 if c.by == sender then his = his + 1 end end
		end
		if all >= Exchange.CUTS or his >= 2 then return end
		cut = { by = sender, name = name, total = total, parts = {}, got = 0, writer = writer }
		self.cuts[key] = cut
	end
	if cut.total ~= total then self.cuts[key] = nil return end
	cut.at = t
	if not cut.parts[i] then cut.parts[i], cut.got = sub(bytes, 18), cut.got + 1 end
	local gap = self.gaps[cut.writer .. char(shelf)]      -- the rest is on its way
	if gap then gap.at = max(gap.at, t + Exchange.AGAIN[1]) end
	if cut.got < total then return end
	for k, c in pairs(self.cuts) do if c.name == name then self.cuts[k] = nil end end   -- and what another one was sending
	local raw = Wire.Loosen(concat(cut.parts))
	if raw then contentsOf(self, raw, 1, sender, yield, alone) end
end

-- The head of a list that came in pieces, read: the fields of the seal without its pages, and the fingerprints of these. nil: it is none.
local function readHead(half, w, h, t, n)
	for j = 1, half.total or 0 do if not half.head[j] then return nil end end
	if not half.total then return nil end
	local whole = concat(half.head, "", 1, half.total)
	local head, at = Wire.ReadHead(whole, 33)
	if not head or head.w ~= w or head.h ~= h or head.t ~= t or head.n ~= n then return nil end
	local sessions
	sessions, at = readSessions(whole, at)
	local k = Seal.Exponent(head.count)
	if not sessions or #whole - at + 1 ~= 16 * 2 ^ k then return nil end
	local prints = {}
	for i = 1, 2 ^ k do prints[i] = Bytes.ToText(sub(whole, at + (i - 1) * 16, at + i * 16 - 1)) end
	return { w = w, h = h, t = t, n = n, g = head.g, L = { k = k, c = head.count, l = half.pages, q = {} }, f = sessions.f, p = sessions.p, o = sessions.o, d = "" },
		prints, sub(whole, 1, 32)
end

-- A piece of a whole list. Each sender's head has a place of its own, because only the signature says which one is true, and that needs
-- every page. A page counts for every head that names its fingerprint, whoever sent it: nobody can spoil what others say, and who is
-- cut or changes provider keeps the pages that are here.
local function piece(self, bytes, sender, yield)
	if #bytes < 20 then return end
	local w, h, t, n, i = Bytes.ToText(sub(bytes, 2, 10)), byte(bytes, 11), read(bytes, 12, 5), read(bytes, 17, 3), byte(bytes, 20)
	local node, now = self.node, self.node.host.now()
	if not node.gate:Needs(w, h, t, n) then settled(self, w, h, t) return end
	local about = "|" .. w .. h .. ":" .. t .. ":" .. n
	local mine = self.half[sender .. about]
	if not mine then
		local his, size, oldest = 0, 0, nil
		for _, k in ipairs(keysOf(self.half)) do
			local v = self.half[k]
			if now - v.at > Exchange.HALF_TIME then self.half[k] = nil self.nHalf = self.nHalf - 1
			else
				size = size + v.size
				if v.by == sender then
					his = his + 1
					if not oldest or v.at < self.half[oldest].at then oldest = k end
				end
			end
		end
		if his >= Exchange.HALF_SENDER and now - self.half[oldest].at >= Exchange.HALF_REST then
			size = size - self.half[oldest].size
			self.half[oldest], self.nHalf, his = nil, self.nHalf - 1, his - 1
		end
		if self.nHalf >= Exchange.HALF or his >= Exchange.HALF_SENDER or size >= Exchange.HALF_BYTES then return end
		mine = { pages = {}, head = {}, by = sender, size = 0 }
		self.half[sender .. about], self.nHalf = mine, self.nHalf + 1
	end
	mine.at = now
	local need = self.need[Gossip.Short(w) .. char(h)]      -- the rest is on its way
	if need and need.t <= t then need.at = max(need.at, node.clock() + Exchange.AGAIN[1]) end
	local heads = {}   -- the halves of this list whose head is here: { half, seal, prints, pk }
	if i == 0 then
		local j, total = byte(bytes, 21), byte(bytes, 22)
		if not total or j < 1 or j > total or total > 8 or (mine.total or total) ~= total then return end
		if not mine.head[j] then mine.total, mine.head[j], mine.size = total, sub(bytes, 23), mine.size + #bytes end
	end
	for _, k in ipairs(keysOf(self.half)) do
		local half = self.half[k]
		if sub(k, -#about) == about and half.total then
			local seal, prints, pk = readHead(half, w, h, t, n)
			if seal then heads[#heads + 1] = { half = half, seal = seal, prints = prints, pk = pk, key = k } end
		end
	end
	if i > 0 then
		local text = Bytes.ToText(sub(bytes, 21))
		if #heads == 0 then mine.pages[i], mine.size = text, mine.size + #bytes return end   -- its head is still to come
		local print = Seal.PagePrint(text, yield)
		for _, x in ipairs(heads) do
			if x.prints[i] == print then
				x.half.at = now
				if not x.half.pages[i] then x.half.pages[i], x.half.size = text, x.half.size + #text end
			end
		end
	else   -- a head: what came before it, and what others sent of the same list, are looked at now
		for _, x in ipairs(heads) do
			if x.half == mine then
				for p = 1, 2 ^ x.seal.L.k do
					if mine.pages[p] and Seal.PagePrint(mine.pages[p], yield) ~= x.prints[p] then mine.pages[p] = nil end
					for _, k in ipairs(mine.pages[p] and {} or keysOf(self.half)) do
						local other = self.half[k]
						local text = other and other ~= mine and sub(k, -#about) == about and other.pages[p]
						if text and not mine.pages[p] and Seal.PagePrint(text, yield) == x.prints[p] then mine.pages[p] = text end
					end
				end
			end
		end
	end
	for _, x in ipairs(heads) do
		local all = self.half[x.key] == x.half
		for p = 1, 2 ^ x.seal.L.k do if not x.half.pages[p] then all = false end end
		if all then
			self.half[x.key], self.nHalf = nil, self.nHalf - 1
			if list(self, x.seal, x.pk, x.half.by, yield) == "taken" then
				for _, k in ipairs(keysOf(self.half)) do if sub(k, -#about) == about then self.half[k], self.nHalf = nil, self.nHalf - 1 end end
				return
			end
		end
	end
end

-- Returns how many contents of a list that came with them could not enter now, or nil.
function Exchange:OnUnit(bytes, sender, yield, alone)
	self.stats.heard = self.stats.heard + 1
	local kind = byte(bytes, 1)
	if kind == 1 then return differences(self, bytes, sender, yield, alone)
	elseif kind == 2 then piece(self, bytes, sender, yield)
	elseif kind == 3 then contentsOf(self, bytes, 11, sender, yield, alone, #bytes > 10 and Bytes.ToText(sub(bytes, 2, 10)) or nil)
	elseif kind == 4 then slice(self, bytes, sender, yield, alone) end
end

-- Forgets the senders that were silent for an hour, and what half came and will not go on.
function Exchange:Sweep()
	local t, now = self.node.clock(), self.node.host.now()
	for name, s in pairs(self.senders) do if t - (s.minute + 1) * 60 > 3600 then self.senders[name] = nil end end
	for key, cut in pairs(self.cuts) do if t - cut.at > Exchange.CUT_TIME then self.cuts[key] = nil end end
	for _, key in ipairs(keysOf(self.half)) do
		if now - self.half[key].at > Exchange.HALF_TIME then self.half[key], self.nHalf = nil, self.nHalf - 1 end
	end
	for key, c in pairs(self.claimed) do if not self.senders[c.by] then self.claimed[key] = nil end end
end

-- Forgets the answers that were planned.
function Exchange:Drop() self.offers, self.toClaim = {}, {} end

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

-- Called once a second or so.
function Exchange:Tick()
	local t = self.node.clock()
	if t >= (self.sweepAt or 0) then self.sweepAt = t + 600 self:Sweep() end
	if self.wantAt and t >= self.wantAt then
		self.wantAt = t + Exchange.AGAIN[1]                     -- should the job never come
		self.node.job("ask", function(yield) self:Ask(yield) end)
	end
	if #self.toClaim > 0 then
		local claims = concat(self.toClaim, "", 1, min(#self.toClaim, 40))
		if self.node.wire:Send("C", claims, self.audience, nil, "control") or #self.toClaim > 200 then self.toClaim = {} end
	end
	local ready, active = nil, 0
	for key, offer in pairs(self.offers) do
		if offer.begun then active = active + 1 end
		if t >= offer.at then ready = ready or {} ready[#ready + 1] = key end
	end
	if not ready then return end
	local offers = self.offers
	-- what was begun first, then the shelf that everybody needs
	sort(ready, function(a, b)
		local x, y = offers[a], offers[b]
		if (x.begun ~= nil) ~= (y.begun ~= nil) then return x.begun ~= nil end
		if x.shelf ~= y.shelf then return x.shelf < y.shelf end
		return a < b
	end)
	for _, key in ipairs(ready) do
		local offer = offers[key]
		local long = not offer.begun and (offer.leaves or offer.all or offer.have == 0)
		local waiting, open = self.node.wire:Waiting("data")
		if waiting > Exchange.BUSY or open > Exchange.OPEN_BUSY and not offer.begun then offer.at = t + (offer.begun and 1 or 2)   -- as late as possible: somebody may say it meanwhile
		elseif long and active >= Exchange.ACTIVE then offer.at = t + 1 + self.node.random()               -- the next one free takes it
		else
			if long then active = active + 1 end
			offers[key] = nil
			self.node.job("answer", function(yield)
				if self:Answer(offer, yield) then
					offer.at = self.node.clock() + (offer.soon and Exchange.CLAIM_NEXT or offer.pages and Exchange.PIECE_NEXT or Exchange.NEXT)
					local other = self.offers[key]
					if other then self:Join(offer, other) end   -- asked for something more meanwhile
					self.offers[key] = offer
				end
			end)
		end
	end
end
