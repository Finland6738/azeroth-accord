-- Engine/Exchange: asking, answering, resuming (M29.3, SPEC-29 §9.3, §9.4). Lua 5.1. On since M31.4.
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
-- In three files: what is missing here and asked for (this one, with the constants, the state and the clock), what others miss
-- (Engine/Answers.lua), what comes (Engine/Incoming.lua).
--
-- The node (Engine/Node.lua): ledger, authority, gate, keep, wire, gossip, clock(), random(), online(), wants(set, writer) true when
-- the player asked for what this writer has of the set, keeps(set) when this client keeps it for the others, job(label, fn) runs fn(yield) in
-- the executor. While a job waits, others may change every table.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Exchange = {}
Exchange.__index = Exchange
ns.Engine.Exchange, ns.modules = Exchange, ns.modules or {}
ns.modules.EngineExchange = Exchange

local pairs, ipairs, setmetatable, type = pairs, ipairs, setmetatable, type
local max, min, floor = math.max, math.min, math.floor
local sub, byte, char = string.sub, string.byte, string.char
local concat, sort = table.concat, table.sort
local Bytes, Sets, Revision, Wire = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Wire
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
Exchange.ALL = 255            -- in a question: every content of this list, of all its sets
Exchange.NAMES = 60           -- contents named one by one in a question; ALL only when more than half is missing, and all of that is wanted
Exchange.VAIN = 2             -- questions for all that brought nothing: from then on by name, which only who has them answers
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
Exchange.REST = 300           -- seconds at most before the rest is asked for, when a part came. Sooner costs: who asks with an old list gets it whole
Exchange.FLOW = 15            -- seconds since something that was asked for came: what was asked too is on its way, and not asked again
Exchange.SLOW = { 30, 60 }    -- of what is only kept for the others: so many contents are asked for in so many seconds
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
	return setmetatable({ node = node, audience = audience, need = {}, offers = {}, half = half, nHalf = n, claimed = {}, lacks = {}, toClaim = {}, cuts = {}, gaps = {}, told = {}, wantAt = nil, nNeed = 0, nTold = 0, senders = {},
		stats = { wants = 0, units = 0, claims = 0, pages = 0, contents = 0, heard = 0, useless = 0, ignored = {} } }, Exchange)
end

Exchange.ANY = 16777215   -- the number of a session, where the one that the other has is not known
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
	if not s then s = { idle = 0, hour = 0, wants = 0, minute = 0, asked = {}, empty = {}, all = {} } self.senders[name] = s end
	if s.hour ~= floor(t / 3600) then s.hour, s.idle, s.empty, s.all = floor(t / 3600), 0, {}, {} end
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

-- The contents of a writer's shelf may be missing: a list came, or a page was opened. `vain` (questions for all that
-- brought nothing) stays: a writer that signs every minute would hide them.
function Exchange:Gap(writer, shelf)
	local old = self.gaps[writer .. char(shelf)] or {}
	self.gaps[writer .. char(shelf)] = { writer = writer, shelf = shelf, at = 0, wait = Exchange.AGAIN[1], vain = old.vain }
	soon(self, Exchange.WANT_WAIT)
end

-- Every list is looked at again: the rights changed. `only`: those of one shelf, because a page was opened.
function Exchange:LookAgain(only)
	for writer, shelves in pairs(self.node.ledger.seals) do
		for _, shelf in ipairs(self.node.gossip[self.audience].shelves) do if shelves[shelf] and shelf == (only or shelf) then self:Gap(writer, shelf) end end
	end
	for _, c in ipairs(self:Confirmed()) do if c.shelf == (only or c.shelf) then self:Gap(c.w, c.shelf) end end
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

-- While the exchange rests, the officers' channel goes on with what security needs: the contents of their other sets are neither asked for nor given.
local function rests(self, set) return self.audience == "OFFICER" and self.node.quiet and not (Sets.Get(set) or {}).always end

-- The contents of a writer's shelf that are missing here: those that this client asks for, those that it only keeps for the others, and how
-- many it does not take at all. `only`: of this one set, whether it is wanted or not.
local function missing(self, writer, shelf, confirmed, only)
	local node, out, kept, others, seen = self.node, {}, {}, 0, {}
	local function refused(leaf) return node.gate:IsRefused(leaf) end
	local function put(e)
		seen[e.l] = true
		if rests(self, e.s) then others = others + 1
		elseif e.s == only or not only and (node.wants(e.s, writer) or node.fresh(e.s, e.t)) then out[#out + 1] = e
		elseif node.keeps(e.s) then table.insert(kept, Sets.Get(e.s).everybody and 1 or #kept + 1, e) else others = others + 1 end
	end
	for _, e in ipairs(node.ledger:Missing(writer, shelf, nil, refused)) do put(e) end
	for _, c in ipairs(only and {} or confirmed or self:Confirmed()) do
		if c.w == writer and c.shelf == shelf and not seen[c.l] and not node.ledger.revs[c.l] and not refused(c.l) and node.ledger:EndorsedNow(c.l) then put(c) end
	end
	return out, kept, others
end

-- The contents of a writer's shelf that are here, and what they are called: { [leaf] = revision }.
local function holding(self, writer, shelf)
	local revs, out = self.node.ledger.revs, {}
	for leaf in pairs(self.node.ledger:Entries(writer, shelf)) do out[leaf] = revs[leaf] and not rests(self, revs[leaf].s) and revs[leaf] or nil end
	for _, c in ipairs(self:Confirmed()) do
		local rev = revs[c.l]
		if rev and rev.w == writer and c.shelf == shelf and not rests(self, rev.s) and Sets.SHELVES[Sets.Get(rev.s).shelf] == shelf then out[c.l] = rev end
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

-- What the next question about a gap names of `list`, `most` at a time, and from where in the list. Nil: it says "all", which is for who has
-- less than half, wants all of it (`rest`: how many more are missing that are not in `list`), and only while that brings something. The one rule
-- for who asks (Ask) and for who hears another one ask (AskedByOther).
local function toName(self, gap, list, rest, most)
	local few, from, n, out = rest > 0 or gap.vain == Exchange.VAIN, gap.from or 0, 0, {}
	for _, seal in ipairs(self.node.ledger:OpenSeals(gap.writer, gap.shelf)) do n = n + seal.L.c end
	few = few or #list <= max(Exchange.NAMES, n / 2)
	for _, e in ipairs(list) do few = few or Sets.Later(e.s) end   -- "all" is answered also by who does not know the set, and silences the others
	if not few then return nil end
	-- the last ones that were named did not come: the next ones of a page, or what nobody has would hide what somebody has
	if gap.shelf == 2 and gap.left and #list >= gap.left then from = from + (gap.named or 0) end
	for i = 1, min(#list, most) do out[i] = list[(i - 1 + from) % #list + 1] end
	return out, from
end

-- One more question about a gap, from here or heard, with `n` missing: did the one before bring something?
local function asked(gap, n)
	if gap.was and n > Exchange.NAMES and gap.vain ~= Exchange.VAIN then gap.vain = n >= gap.was and (gap.vain or 0) + 1 or nil end
	gap.was = n
end

-- For the other two files.
Exchange.Part = { soon = soon, senderOf = senderOf, dropNeed = dropNeed, missing = missing, holding = holding, base = base, due = due, again = again, keysOf = keysOf, toName = toName, asked = asked, rests = rests }

function Exchange:Ask(yield)
	local node, t, items, soonest, confirmed = self.node, self.node.clock(), {}, nil, nil
	local gossip = node.gossip[self.audience]
	self.wantAt = nil
	local room = t >= (self.slowAt or 0) and Exchange.SLOW[1] or 0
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
		if gap and gap.slow and room <= 0 then gap.at = max(gap.at, self.slowAt + gap.wait / 8)
		elseif gap and due(gap, t) and not self.need[short .. char(gap.shelf)] then
			confirmed = confirmed or self:Confirmed()
			local list, kept, others = missing(self, gap.writer, gap.shelf, confirmed)
			local slow = #list == 0
			if slow then list = kept end
			if slow ~= (gap.slow == true) then gap.slow, gap.left = slow, nil end
			if #list == 0 and others > 0 and node.quiet then gap.at = t + Exchange.AGAIN[1]   -- the other sets: after the pause
			elseif #list == 0 then self.gaps[key], gap = nil, nil
			elseif slow and room <= 0 then gap.at = self.slowAt + gap.wait / 8
			elseif gap.left and t - (self.flowAt or -1e9) < Exchange.FLOW then
				gap.wait, gap.at = Exchange.AGAIN[1], t + Exchange.FLOW + node.random() * 5
			else
				asked(gap, #list)
				local names, named, from = {}, toName(self, gap, list, #kept + others, slow and room or Exchange.NAMES)
				for i, e in ipairs(named or names) do names[i] = sub(Bytes.FromText(e.l), 1, 9) end
				if slow then room, self.slowAt = room - #names, t + Exchange.SLOW[2] end
				items[#items + 1] = item(short, gap.shelf, base(self, gap.writer, gap.shelf), true, named and #names or Exchange.ALL, concat(names))
				again(self, gap, t, gap.left ~= nil and #list < gap.left)
				gap.left, gap.named, gap.from = #list, #names, from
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

-- Forgets the senders that were silent for an hour, and what half came and will not go on.
function Exchange:Sweep()
	local t, now = self.node.clock(), self.node.host.now()
	self.lacks = {}
	for name, s in pairs(self.senders) do if t - (s.minute + 1) * 60 > 3600 then self.senders[name] = nil end end
	for key, cut in pairs(self.cuts) do if t - cut.at > Exchange.CUT_TIME then self.cuts[key] = nil end end
	for _, key in ipairs(keysOf(self.half)) do
		if now - self.half[key].at > Exchange.HALF_TIME then self.half[key], self.nHalf = nil, self.nHalf - 1 end
	end
	for key, c in pairs(self.claimed) do if not self.senders[c.by] then self.claimed[key] = nil end end
end

-- Forgets the answers that were planned; not the rest of what this client announces itself (Exchange:Announce).
function Exchange:Drop()
	self.toClaim = {}
	for key, offer in pairs(self.offers) do if not offer.own then self.offers[key] = nil end end
end

-- Called once a second or so.
function Exchange:Tick()
	local t = self.node.clock()
	if t >= (self.sweepAt or 0) then self.sweepAt = t + 600 self:Sweep() end
	if self.wantAt and t >= self.wantAt then
		self.wantAt = t + Exchange.AGAIN[1]                     -- should the job never come
		self.node.job("ask", function(yield) self:Ask(yield) end, self.audience == "OFFICER")
	end
	if #self.toClaim > 0 then
		local claims = concat(self.toClaim, "", 1, min(#self.toClaim, 40))
		if self.node.wire:Send("C", claims, self.audience, nil, "control") or #self.toClaim > 200 then self.toClaim = {} end
	end
	self:Answers(t)
end

-- The next message of each answer whose moment has come.
function Exchange:Answers(t)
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
			end, self.audience == "OFFICER")
		end
	end
end
