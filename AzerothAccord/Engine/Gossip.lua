-- Engine/Gossip: who lacks what (M29.2, SPEC-29 §9.2). Lua 5.1. The engine is off.
--
-- A LINE is one writer and one shelf: the stamp of the newest open list and a short hash of all the open ones. Every client of an
-- audience (the members, the officers) knows every line of it, also of shelves whose contents it did not download: so what it
-- chose not to take never looks like a difference. A line depends on lists only, never on refused revisions, rights or choices.
--
--   BEACON  40 sums over the lines, one packet. Sent at a random moment of an interval that grows from 2 to 20 minutes while
--           nothing changes, and not at all when two different senders said the same already (Trickle, RFC 6206). After an hour
--           of silence it goes anyway: nobody can keep the others quiet with false beacons
--   LINES   the lines of the sums that differ: after a random wait, and not when somebody else said them meanwhile. A message
--           says whole sums, so that what is not there is known to be missing; a sum too long for one message goes in parts that
--           say from which line to which
-- What differs goes to Engine/Exchange.lua, which asks and answers.
--
-- The shelf `page` has sums of its own, and is in less of a hurry: while no page is open here, its differences are talked about once
-- in five minutes by the whole guild, so that one answer serves everybody who came in meanwhile. Who opens a page says so in the
-- beacon, and is answered at once. A change that happens while one is here arrives at once in any case (Exchange:Announce).
--
-- A difference that was talked about and not solved is remembered, and waits 5 minutes, then twice as long each time, up to 6
-- hours. One client that can never accept one writer leaves the guild silent. But who comes in again after a crash looks as it did
-- before, and everybody who comes for the first time looks the same: so the first two beacons of a login say that they are, and then
-- the difference is talked about as if it were new.
--
-- The node (Engine/Node.lua): ledger, authority, wire, exchange, clock(), random() in 0..1, online() how many clients are here,
-- event(name, audience) optional: told of each beacon.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Gossip = {}
Gossip.__index = Gossip
ns.Engine.Gossip, ns.modules = Gossip, ns.modules or {}
ns.modules.EngineGossip = Gossip

local pairs, ipairs, next, setmetatable = pairs, ipairs, next, setmetatable
local log, exp, max, min, floor = math.log, math.exp, math.max, math.min, math.floor
local sub, byte, char = string.sub, string.byte, string.char
local concat, sort = table.concat, table.sort
local Bytes = ns.Engine.Bytes
local num, read = Bytes.Number, Bytes.Read

Gossip.SUMS = 40
Gossip.SUM = 3                   -- bytes of each: two different ones look equal once in 16 million, until the next change
Gossip.FIRST = { 10, 30 }        -- seconds after a login before the first beacon
Gossip.SHORT, Gossip.LONG = 120, 1200   -- seconds: the interval of the beacon
Gossip.QUIET = 2                 -- equal beacons of different senders that make one's own needless
Gossip.HOUR = 3600
Gossip.LINES_WAIT = 25
Gossip.MEMO = { 300, 21600 }     -- seconds: the wait of a difference that was not solved, and its longest
Gossip.MEMOS = 500
Gossip.BEACON_EVERY = 25         -- seconds: one sender's beacons count once in this time (an honest one leaves 30 between two) ...
Gossip.ASKED_AFTER = 5           -- ... but for the first one that says that a page was opened
Gossip.LOGIN_EVERY = 120         -- seconds: one sender's word that it has just come in counts once in this time
Gossip.PAGE_REST = 300           -- seconds between two talks about the shelf `page`, when nobody has a page open
Gossip.SHORT_ID = 4              -- bytes of the writer in lines and questions
Gossip.LINE = 13                 -- bytes: writer 4, shelf 1, stamp 5, hash 3
Gossip.PER_MESSAGE = 80          -- lines
local AFTER, BEFORE = 64, 128    -- with the number of a sum: there are lines before the first one here, after the last one

-- `audience`: "GUILD" (the shelves now and page) or "OFFICER" (the officers' shelf).
function Gossip.New(node, audience)
	local self = setmetatable({ node = node, audience = audience, shelves = audience == "OFFICER" and { 3 } or { 1, 2 },
		lines = {}, memo = {}, nMemo = 0, heard = {}, last = {}, plan = nil,
		interval = Gossip.SHORT, stats = { beacons = 0, equal = 0, lines = 0, differences = 0 } }, Gossip)
	return self
end

-- A wait of exponential shape: of many who could answer a few do early, and the others hear them (SPEC-29 §9.2).
function Gossip.Jitter(node, longest)
	local n = max(2, node.online())
	local l = log(n) + 1
	return 0.2 + longest / l * log(1 + node.random() * (exp(l) - 1))
end

---------------------------------------------------------------------------------------------------------------------
-- Lines and sums
---------------------------------------------------------------------------------------------------------------------
local function shortOf(writer) return sub(Bytes.FromText(writer), 1, Gossip.SHORT_ID) end

-- The line of a writer on a shelf: stamp and hash, or nil. Worked out again only when its open lists change.
function Gossip:Line(writer, shelf)
	local open = self.node.ledger:OpenSeals(writer, shelf)
	if #open == 0 then return nil end
	local key = writer .. shelf
	local line = self.lines[key]
	if line and line.open == open then return line.t, line.h, line end   -- h: 3 bytes
	local t, all = 0, {}
	for i, seal in ipairs(open) do t = max(t, seal.t) all[i] = seal.g end
	sort(all, Bytes.Less)
	local h = ns.Hash.Fast(concat(all)) % 16777216
	line = { open = open, t = t, h = h, short = shortOf(writer) }
	line.shelf = shelf
	line.sum = ns.Hash.Fast(line.short .. shelf .. ":" .. t .. ":" .. h)   -- kept: a beacon of a large guild adds up some thousands
	self.lines[key] = line
	return line.t, line.h, line
end

local HALF = Gossip.SUMS / 2
-- The sum of a line: the shelf `now` in the first half, `page` in the second, the officers' everywhere.
local function bucket(short, shelf)
	local n = byte(short, 1) * 256 + byte(short, 2)
	if shelf == 3 then return n % Gossip.SUMS + 1 end
	return n % HALF + 1 + (shelf == 2 and HALF or 0)
end

-- Every line of the audience, also of writers whose character is not known here: a sum that depends on what one client happens to
-- know differs for ever between clients that hold the same lists. How many unknown writers there may be is the gate's business.
-- { { writer, short (4 bytes), shelf, t, h, bucket } }.
function Gossip:All()
	local out = {}
	for writer, shelves in pairs(self.node.ledger.seals) do
		for _, shelf in ipairs(self.shelves) do
			if shelves[shelf] then
				local t, h, line = self:Line(writer, shelf)
				if t then
					out[#out + 1] = { writer = writer, short = line.short, shelf = shelf, t = t, h = h, sum = line.sum, bucket = bucket(line.short, shelf) }
				end
			end
		end
	end
	return out
end

function Gossip:Sums(all)
	local sums = {}
	for i = 1, Gossip.SUMS do sums[i] = 0 end
	for _, l in ipairs(all or self:All()) do
		sums[l.bucket] = (sums[l.bucket] + l.sum) % 256 ^ Gossip.SUM
	end
	return sums
end

---------------------------------------------------------------------------------------------------------------------
-- Beacons
---------------------------------------------------------------------------------------------------------------------
function Gossip:Start()
	local t = self.node.clock()
	self.fireAt = t + Gossip.FIRST[1] + self.node.random() * (Gossip.FIRST[2] - Gossip.FIRST[1])
	self.turnAt, self.first, self.sentAt, self.new = self.fireAt, true, t, 2
	self.interval, self.heard = Gossip.SHORT, {}
	self.pageAt = t + Gossip.PAGE_REST * (0.5 + self.node.random() / 2)
end

-- Is the shelf `page` to be talked about now? `asked`: the other one has a page open.
local function pageNow(self, asked)
	return self.audience == "OFFICER" or asked or self.node.paged() or self.node.clock() >= (self.pageAt or 0)
end

-- A page was opened here: the others are told at once what this client has. Who goes from page to page says it once: the beacon
-- is the same for all of them, and the next ones say that a page is open too.
function Gossip:Open()
	local t = self.node.clock()
	if self.first then self.fireAt = min(self.fireAt or t + 3, t + 3)
	elseif not self.askedAt or t - self.askedAt >= Gossip.PAGE_REST then self:Beacon() end
end

local function begin(self, interval)
	local t = self.node.clock()
	self.interval, self.heard = interval, {}
	self.fireAt, self.turnAt = t + interval * (0.5 + self.node.random() / 2), t + interval
end

-- Something changed here, or somebody differs: the beacons come fast again.
function Gossip:Wake()
	if not self.first and self.interval > Gossip.SHORT * 2 then begin(self, Gossip.SHORT) end
end

function Gossip:Beacon()
	local asked = self.node.paged()
	local out = { char((asked and 1 or 0) + ((self.new or 0) > 0 and 2 or 0)) }
	for i, s in ipairs(self:Sums()) do out[i + 1] = num(s, Gossip.SUM) end
	if self.node.wire:Send("B", concat(out), self.audience, nil, "control", "B" .. self.audience) then
		self.sentAt = self.node.clock()
		if asked then self.askedAt = self.sentAt end
		self.new = (self.new or 1) - 1
		self.stats.beacons = self.stats.beacons + 1
		if self.node.event then self.node.event("beacon", self.audience) end
	end
end

-- Forgets the senders that were silent for an hour, and the lines of writers that are here no more.
function Gossip:Sweep()
	local t, seals = self.node.clock(), self.node.ledger.seals
	for name, last in pairs(self.last) do if t - last.at > 3600 then self.last[name] = nil end end
	for key in pairs(self.lines) do if not seals[sub(key, 1, -2)] then self.lines[key] = nil end end
end

-- Called once a second or so.
function Gossip:Tick()
	local t = self.node.clock()
	if t >= (self.sweepAt or 0) then self.sweepAt = t + 600 self:Sweep() end
	if self.fireAt and t >= self.fireAt then
		self.fireAt = nil
		local equal = 0
		for _ in pairs(self.heard) do equal = equal + 1 end
		if self.first or equal < Gossip.QUIET or t - self.sentAt >= Gossip.HOUR * max(1, self.node.online() / 100) then self:Beacon()
		else self.stats.equal = self.stats.equal + 1 end
	end
	if self.turnAt and t >= self.turnAt then
		local first = self.first
		self.first = nil
		begin(self, first and Gossip.SHORT or min(Gossip.LONG, self.interval * 2))
	end
	if self.plan and t >= self.plan.at then
		local plan = self.plan
		self.plan = nil
		self:SayLines(plan.buckets)
	end
end

-- A line to be said soon, instead of the long list behind it: who lacks that list will ask. Not when somebody else says it first.
function Gossip:Name(line)
	if not line then return end
	local plan = self.plan
	if not plan then
		plan = { at = self.node.clock() + Gossip.Jitter(self.node, Gossip.LINES_WAIT), buckets = {} }
		self.plan = plan
	end
	plan.buckets[bucket(line.short, line.shelf)] = true
end

-- The buckets that were not talked about lately: { [bucket] = true }, or nil. `login`: the other one has just come in.
local function fresh(self, differ, mine, theirs, login)
	local t, out = self.node.clock(), nil
	for i in pairs(differ) do
		local key = i .. ":" .. mine[i] .. ":" .. theirs[i]
		local m = self.memo[key]
		if not m or t >= m.at or login then
			if m and login then m.wait = Gossip.MEMO[1]
			elseif not m then
				if self.nMemo >= Gossip.MEMOS then
					local oldest for k, v in pairs(self.memo) do if not oldest or v.at < self.memo[oldest].at then oldest = k end end
					self.memo[oldest] = nil
				else self.nMemo = self.nMemo + 1 end
				m = { wait = Gossip.MEMO[1] }
				self.memo[key] = m
			else m.wait = min(m.wait * 2, Gossip.MEMO[2]) end
			m.at = t + m.wait
			out = out or {}
			out[i] = true
		end
	end
	return out
end

function Gossip:OnBeacon(bytes, sender)
	if #bytes ~= 1 + Gossip.SUMS * Gossip.SUM then return end
	local t = self.node.clock()
	local asked, login = byte(bytes, 1) % 2 == 1, floor(byte(bytes, 1) / 2) % 2 == 1
	local last = self.last[sender]
	if last and t - last.at < (asked and not last.asked and Gossip.ASKED_AFTER or Gossip.BEACON_EVERY) then return end
	if last then last.at, last.asked = t, asked else last = { at = t, asked = asked } self.last[sender] = last end
	login = login and (not last.login or t - last.login >= Gossip.LOGIN_EVERY)
	if login then last.login = t end
	local page = pageNow(self, asked)
	local mine, theirs, differ = self:Sums(), {}, {}
	for i = 1, Gossip.SUMS do
		theirs[i] = read(bytes, (i - 1) * Gossip.SUM + 2, Gossip.SUM)
		if theirs[i] ~= mine[i] and (page or i <= HALF) then differ[i] = true end
	end
	-- the sum with the own line is the same there: that client has the own lists
	local own = self.node.writer and self.node.writer.key.writer
	for _, shelf in ipairs(own and self.shelves or {}) do
		local line, _, l = self:Line(own, shelf)
		if line and mine[bucket(l.short, shelf)] == theirs[bucket(l.short, shelf)] then self.node:HeldTo(shelf, line) end
	end
	if next(differ) == nil then self.heard[sender] = true return end
	self.stats.differences = self.stats.differences + 1
	local new = fresh(self, differ, mine, theirs, login)
	if not new then return end
	self:Wake()
	local plan = self.plan
	if not plan then
		plan = { at = t + Gossip.Jitter(self.node, Gossip.LINES_WAIT), buckets = {} }
		self.plan = plan
	end
	for i in pairs(new) do plan.buckets[i] = true end
end

---------------------------------------------------------------------------------------------------------------------
-- Lines
---------------------------------------------------------------------------------------------------------------------
-- Lines of the shelf `page` were said: enough for a while.
local function pageSaid(self, buckets)
	if self.audience == "OFFICER" then return end
	for i in pairs(buckets) do if i > HALF then self.pageAt = self.node.clock() + Gossip.PAGE_REST return end end
end

local function lineOf(l) return l.short .. char(l.shelf) .. num(l.t, 5) .. num(l.h, 3) end

local function say(self, head, body)
	self.node.wire:Send("L", char(#head) .. concat(head) .. concat(body), self.audience, nil, "control")
	self.stats.lines = self.stats.lines + 1
end

-- A sum with more lines than one message holds: each message begins with the last line of the one before, so nothing is between two.
local function sayLong(self, id, lines)
	local from = 1
	repeat
		local to = min(#lines, from + Gossip.PER_MESSAGE - 1)
		local body = {}
		for i = from, to do body[#body + 1] = lineOf(lines[i]) end
		say(self, { char(id + (from > 1 and AFTER or 0) + (to < #lines and BEFORE or 0)) }, body)
		from = to
	until to >= #lines
end

function Gossip:SayLines(buckets)
	pageSaid(self, buckets)
	local by, ids = {}, {}
	for i in pairs(buckets) do ids[#ids + 1], by[i] = i, {} end
	sort(ids)
	for _, l in ipairs(self:All()) do if by[l.bucket] then by[l.bucket][#by[l.bucket] + 1] = l end end
	local head, body = {}, {}
	for _, id in ipairs(ids) do
		local lines = by[id]
		sort(lines, function(a, b) return Bytes.Less(a.short .. char(a.shelf), b.short .. char(b.shelf)) end)
		if #head > 0 and #body + #lines > Gossip.PER_MESSAGE then say(self, head, body) head, body = {}, {} end
		if #lines > Gossip.PER_MESSAGE then sayLong(self, id, lines)
		else
			head[#head + 1] = char(id)
			for _, l in ipairs(lines) do body[#body + 1] = lineOf(l) end
		end
	end
	if #head > 0 then say(self, head, body) end
end

-- The writers that begin with these bytes: usually one.
function Gossip:Find(short)
	local index = self.index
	if not index or self.indexOf ~= self.node.authority.count then
		index = {}
		for writer in pairs(self.node.authority.writers) do
			local s = shortOf(writer)
			index[s] = index[s] or {}
			index[s][#index[s] + 1] = writer
		end
		self.index, self.indexOf = index, self.node.authority.count
	end
	return index[short] or {}
end

function Gossip:OnLines(bytes, sender)
	local count = byte(bytes, 1)
	if not count or count == 0 or #bytes < 1 + count or (#bytes - 1 - count) % Gossip.LINE ~= 0 then return end
	local buckets, first, last = {}, nil, nil   -- of a part: from which line to which it speaks
	for i = 2, 1 + count do
		local id = byte(bytes, i)
		if id >= AFTER then
			if count > 1 or #bytes < 2 + Gossip.LINE then return end
			if floor(id / AFTER) % 2 == 1 then first = sub(bytes, 3, 7) end
			if id >= BEFORE then last = sub(bytes, #bytes - Gossip.LINE + 1, #bytes - Gossip.LINE + 5) end
			id = id % AFTER
		end
		buckets[id] = true
	end
	pageSaid(self, buckets)
	local theirs, exchange = {}, self.node.exchange
	for at = 2 + count, #bytes, Gossip.LINE do
		local short, shelf = sub(bytes, at, at + 3), byte(bytes, at + 4)
		local t, h = read(bytes, at + 5, 5), read(bytes, at + 10, 3)
		local right = false
		for _, s in ipairs(self.shelves) do if s == shelf then right = true end end
		if right and buckets[bucket(short, shelf)] then
			theirs[short .. char(shelf)] = true
			local have = false
			for _, writer in ipairs(self:Find(short)) do
				local myT, myH = self:Line(writer, shelf)
				if myT and myT > t then have = true exchange:Tell(writer, shelf, t)
				elseif myT == t and myH == h then
					have = true
					if self.node.writer and writer == self.node.writer.key.writer then self.node:HeldTo(shelf, t) end
				elseif myT == t then exchange:Tell(writer, shelf, 0) end   -- one moment, other lists: both sides give theirs
			end
			if not have then exchange:Need(short, shelf, t, sender) end
		end
	end
	for _, l in ipairs(self:All()) do
		local key = l.short .. char(l.shelf)
		if buckets[l.bucket] and not theirs[key] and not (first and Bytes.Less(key, first)) and not (last and Bytes.Less(last, key)) then
			exchange:Tell(l.writer, l.shelf, 0)
		end
	end
	-- somebody said these sums: silent about them, unless here there is something else to say (the offers do that)
	if self.plan then
		for i in pairs(buckets) do self.plan.buckets[i] = nil end
		if next(self.plan.buckets) == nil then self.plan = nil end
	end
end

Gossip.Short = shortOf
