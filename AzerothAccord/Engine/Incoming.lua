-- Engine/Incoming: the part of Engine/Exchange.lua that reads what comes: lists and their differences, contents, slices of a content,
-- lists in pieces (M29.3, SPEC-29 §9.3, §9.4; a file of its own since M30.1). Everything goes through Engine/Gate.lua. Lua 5.1.
-- On since M31.4.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Exchange = ns.Engine.Exchange

local pairs, ipairs, next = pairs, ipairs, next
local max, floor = math.max, math.floor
local sub, byte, char = string.sub, string.byte, string.char
local concat, sort = table.concat, table.sort
local Bytes, Sets, Revision, Seal, Wire = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision, ns.Engine.Seal, ns.Engine.Wire
local Gossip, Part = ns.Engine.Gossip, Exchange.Part
local read = Bytes.Read
local soon, dropNeed, missing, keysOf, told = Part.soon, Part.dropNeed, Part.missing, Part.keysOf, Part.told

-- The sessions of a list, as Engine/Answers.lua packs them.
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

-- A content that was missing came, so somebody here has them: the rest of that list does not wait the longest time. Each question of others that
-- was heard had doubled the wait, and who lost one message of the answer would sit it out, up to 20 minutes.
local function near(self, writer, shelf)
	local gap, at = self.gaps[writer .. char(shelf)], self.node.clock() + Exchange.REST
	if gap and gap.at > at then
		gap.at = at - self.node.random() * 60   -- not all at the same moment
		soon(self, Exchange.REST)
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
		local leaf, known = leaves and leaves[i], Sets.Get(rev.s)
		if not known then n = n + 1                -- of a later version: not for here. A member's, for the officers, is handed to another one
		elseif self.node.wants(rev.s, rev.w) or self.node.fresh(rev.s, rev.t) or self.node.keeps(rev.s) then
			local word, why
			word, why, leaf = self.node.gate:Revision(rev, sender, yield, leaf)
			if word == "taken" then
				if why ~= "same" then self.flowAt = self.node.clock() near(self, rev.w, Sets.SHELVES[known.shelf]) end
				if rev.s == "_endorse" or rev.s == "_endorse!" then   -- what it confirms may be in no list
					local body = Revision.Body(rev)
					local set = body and Sets.Get(body.s)
					if set and Bytes.IsText(body.w, Revision.WRITER) and Sets.SHELVES[set.shelf] then self:Gap(body.w, Sets.SHELVES[set.shelf]) end
				end
			elseif word == "wait" then n = n + 1 end
		end
		if known and not alone then self:Heard(rev, leaf, yield) end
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

-- Where the contents begin in the differences of a list, and their writer. Nothing else is read.
function Exchange.ContentsAt(bytes)
	local flags = byte(bytes, 2)
	if not flags or flags > 7 then return nil end
	local head, at = Wire.ReadHead(bytes, flags % 2 == 1 and 35 or 3)
	if not head then return nil end
	if floor(flags / 2) % 2 == 1 then at = at + 8 end
	local sessions, n
	sessions, at = readSessions(bytes, at, { f = {} })
	if not sessions then return nil end
	n, at = Wire.ReadCount(bytes, at)
	if not n then return nil end
	n, at = Wire.ReadCount(bytes, at + n * 9)
	if not n then return nil end
	return at + n * Seal.ENTRY, head.w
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
		for _, seal in ipairs(node.ledger:OpenSeals(head.w, head.h)) do if seal.t == fromT and (seal.n == fromN or fromN == Exchange.ANY) then from = seal end end
	end
	local needed = node.gate:Needs(head.w, head.h, head.t, head.n)
	told(self, head.w, head.h, head.t, fromT)
	-- somebody was quicker: what waits here for its packet would say the same to everybody once more
	if fromT == 0 and not alone then node.wire:Drop(function(m) return m.key == "U" .. head.w .. head.h .. ":" .. head.t and not m.started end) end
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
			local known = rev and Sets.Get(rev.s)      -- not known: its entry is among those that are said
			local leaf = known and Revision.Leaf(rev, yield)
			if not rev or known and not leaf then return ignored(self, "content") end
			from2 = nextAt
			leaves[#leaves + 1], add[#add + 1] = leaf or false, leaf and Seal.Entry(rev, leaf) or nil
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

-- Puts a slice beside the others of the same sender. `writer`: whose content it is. Returns all of them when none is missing.
function Exchange:PutSlice(bytes, sender, writer)
	local name, total, i = sub(bytes, 7, 15), byte(bytes, 16), byte(bytes, 17)
	if not i or i < 1 or i > total or total > Exchange.SLICES or #bytes < 18 then return nil end
	local t, key = self.node.clock(), sender .. "|" .. name
	local cut = self.cuts[key]
	if not cut then
		local all, his = 0, 0
		for k, c in pairs(self.cuts) do
			if t - c.at > Exchange.CUT_TIME then self.cuts[k] = nil
			else all = all + 1 if c.by == sender then his = his + 1 end end
		end
		if all >= Exchange.CUTS or his >= 2 then return nil end
		cut = { by = sender, name = name, total = total, parts = {}, got = 0, writer = writer }
		self.cuts[key] = cut
	end
	if cut.total ~= total then self.cuts[key] = nil return nil end
	cut.at = t
	if not cut.parts[i] then cut.parts[i], cut.got = sub(bytes, 18), cut.got + 1 end
	if cut.got < total then return nil end
	for k, c in pairs(self.cuts) do if c.name == name then self.cuts[k] = nil end end   -- and what another one was sending
	return cut
end

-- A slice of a content that is missing here. What is put together is read like any other content: the gate works out its leaf.
local function slice(self, bytes, sender, yield, alone)
	if #bytes < 18 then return end
	local node, shelf, name = self.node, byte(bytes, 6), sub(bytes, 7, 15)
	local open = self.cuts[sender .. "|" .. name]
	local writer = open and open.writer
	if not open then
		local text = Bytes.ToText(name)
		for _, w in ipairs(node.gossip[self.audience]:Find(sub(bytes, 2, 5))) do
			local list, kept = missing(self, w, shelf)
			for _, of in ipairs({ list, kept }) do for _, e in ipairs(of) do if Revision.Name(e.l) == text then writer = w end end end
		end
		if not writer then return end
	end
	local cut = self:PutSlice(bytes, sender, writer)
	local gap = self.gaps[writer .. char(shelf)]          -- the rest is on its way
	if gap then gap.at = max(gap.at, node.clock() + Exchange.AGAIN[1]) end
	if not cut then return end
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
	local shelves = node.gossip[self.audience].shelves
	if h ~= shelves[1] and h ~= shelves[2] then return ignored(self, "shelf") end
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
