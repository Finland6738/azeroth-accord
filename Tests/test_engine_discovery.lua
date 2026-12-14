-- Who lacks what in the new sync engine (Engine/Gossip.lua; M29.2, SPEC-29 §9.2, §9.6): T1, T21, the limits of T24 that are its own.
-- Many clients with only this part: lists are names without contents, and what stands for Engine/Exchange.lua hands a list over
-- some seconds after somebody said that it is missing. The whole engine on a network: Tests/test_engine_transfer.lua.
local function E() return AzerothAccord.Engine end
local function G() return E().Gossip end

local seed = 1
local function random() seed = seed * 16807 % 2147483647 return (seed - 1) / 2147483646 end
local function writerOf(i) return E().Revision.Writer(("writer %025d"):format(i)) end

local Guild = {}
Guild.__index = Guild

local function add(c, writer, shelf, t)
	local shelves = c.ledger.seals[writer] or {}
	c.ledger.seals[writer] = shelves
	shelves[shelf] = { { t = t, g = writer .. t } }
	if not c.authority.writers[writer] then c.authority.writers[writer] = {} c.authority.count = c.authority.count + 1 end
	if c.gossip then c.gossip:Wake() end
end

-- Takes a list, unless this client can never accept that writer.
local function take(c, writer, shelf, t)
	if c.never and c.never[writer] then return end
	local mine = c.gossip:Line(writer, shelf)
	if not mine or mine < t then add(c, writer, shelf, t) end
end

local function client(guild, i, opts)
	local c = { name = "C" .. i, guild = guild, said = { B = 0, L = 0 }, bytes = 0, needs = 0, tells = 0, never = opts.never }
	c.ledger = { seals = {}, OpenSeals = function(_, w, s) local x = c.ledger.seals[w] return x and x[s] or {} end }
	c.authority = { writers = {}, count = 0 }
	c.clock, c.random = function() return guild.t end, random
	c.online = function() return #guild.clients end
	c.paged = function() return c.page == true end
	c.wire = { Send = function(_, kind, bytes, audience)
		c.said[kind], c.bytes = c.said[kind] + 1, c.bytes + #bytes + 20
		truthy(#bytes <= E().Wire.Room(6, "control"), "fits in a message")
		if guild.tap then guild.tap(c, kind, bytes) end
		for _, other in ipairs(guild.clients) do
			if other ~= c then guild.queue[#guild.queue + 1] = { at = guild.t + 0.1 + random() * 0.4, to = other, kind = kind, bytes = bytes, from = c.name } end
		end
		return true
	end }
	c.exchange = {
		Tell = function(_, writer, shelf, have)
			c.tells = c.tells + 1
			guild.later[#guild.later + 1] = { at = guild.t + 5 + random() * 20, from = c, writer = writer, shelf = shelf, have = have }
		end,
		Need = function(_, short, shelf)
			c.needs = c.needs + 1
			guild.later[#guild.later + 1] = { at = guild.t + 5 + random() * 20, ask = c, short = short, shelf = shelf }
		end,
	}
	c.gossip = G().New(c, "GUILD")
	return c
end

local function new(n, opts)
	opts = opts or {}
	seed = opts.seed or 7
	local guild = setmetatable({ t = 0, clients = {}, queue = {}, later = {} }, Guild)
	for i = 1, n do guild.clients[i] = client(guild, i, opts) end
	for i = 1, n do
		for w = 1, opts.writers or 10 do add(guild.clients[i], writerOf(w), 1, 100) end
		guild.clients[i].gossip:Start()
	end
	return guild
end

function Guild:advance(seconds)
	local till = self.t + seconds
	while self.t < till do
		self.t = self.t + 1
		local queue, later = self.queue, self.later
		self.queue, self.later = {}, {}
		for _, m in ipairs(queue) do
			if m.at > self.t then self.queue[#self.queue + 1] = m
			elseif m.kind == "B" then m.to.gossip:OnBeacon(m.bytes, m.from)
			else m.to.gossip:OnLines(m.bytes, m.from) end
		end
		for _, l in ipairs(later) do
			if l.at > self.t then self.later[#self.later + 1] = l
			elseif l.from then   -- told on the channel: everybody hears it
				local t = l.from.gossip:Line(l.writer, l.shelf)
				if t then for _, c in ipairs(self.clients) do take(c, l.writer, l.shelf, t) end end
			else
				for _, c in ipairs(self.clients) do
					for _, w in ipairs(c.gossip:Find(l.short)) do
						local t = c.gossip:Line(w, l.shelf)
						if t then take(l.ask, w, l.shelf, t) end
					end
				end
			end
		end
		for _, c in ipairs(self.clients) do c.gossip:Tick() end
	end
end

function Guild:total(what)
	local n = 0
	for _, c in ipairs(self.clients) do n = n + (what == "bytes" and c.bytes or c.said[what]) end
	return n
end
function Guild:reset() for _, c in ipairs(self.clients) do c.said, c.bytes, c.needs, c.tells = { B = 0, L = 0 }, 0, 0, 0 end end
function Guild:agree()
	local one
	for _, c in ipairs(self.clients) do
		local sums = table.concat(c.gossip:Sums(), ",")
		if one and one ~= sums then return false end
		one = sums
	end
	return true
end

describe("who lacks what", function()
	it("clients in step send only beacons, and each of them no more in a larger guild (T1, ENG-P1, ENG-P5)", function()
		local per = {}
		for _, n in ipairs({ 2, 10, 50 }) do
			local guild = new(n, { writers = n })
			guild:advance(3600)
			guild:reset()
			guild:advance(4 * 3600)
			eq(guild:total("L"), 0, "lines")
			per[#per + 1] = guild:total("B") / 4
			log(("%d clients: %.1f beacons an hour in the whole guild, %.1f B/min for each client"):format(n, per[#per], guild:total("bytes") / 240 / n))
		end
		-- two speak in each interval of 20 minutes, and each client once an hour whatever it hears (SPEC-29 §9.2)
		truthy(per[3] <= 50 + 12, per[3])
		truthy(per[3] / 50 <= per[2] / 10 and per[2] / 10 <= per[1] / 2, "the cost of one client does not grow with the guild")
	end)

	it("a list that somebody lacks: one says the lines, and all have it", function()
		for s = 1, 5 do
			local guild = new(20, { seed = s * 99 })
			guild:advance(1800)
			guild:reset()
			add(guild.clients[4], writerOf(77), 1, 500)     -- nobody heard it
			add(guild.clients[9], writerOf(3), 1, 600)      -- a newer one
			local from = guild.t
			while not guild:agree() and guild.t < from + 3000 do guild:advance(5) end
			truthy(guild:agree(), "seed " .. s)
			truthy(guild:total("L") <= 8, "lines said " .. guild:total("L"))
		end
	end)

	it("one client that can never accept one writer leaves the guild silent (T21, ENG-P3)", function()
		local guild = new(20)
		guild.clients[7].never = { [writerOf(88)] = true }
		for _, c in ipairs(guild.clients) do if not c.never then add(c, writerOf(88), 1, 900) end end
		guild:advance(6 * 3600)
		guild:reset()
		guild:advance(6 * 3600)
		log(("an unsolved difference: %d lines and %d beacons in six hours, %.1f B/min for each client"):format(guild:total("L"), guild:total("B"), guild:total("bytes") / 360 / 20))
		truthy(guild:total("L") <= 6, guild:total("L"))
		truthy(guild:total("bytes") / 360 / 20 < 10)
	end)

	it("who comes in as empty as the one before, or again after a crash, is answered like the first one", function()
		local guild = new(6, { writers = 30 })
		guild:advance(1800)
		for round = 1, 6 do
			local c = client(guild, 7, {})
			guild.clients[7] = c
			c.gossip:Start()
			guild:advance(150)
			truthy(guild:agree(), "login " .. round)
		end
	end)

	it("two halves that did not hear each other, and one client that hears both: all the same (T18, the part of the lines)", function()
		local guild = new(10)
		for i = 1, 5 do add(guild.clients[i], writerOf(100 + i % 2), 1, 700) end
		for i = 6, 10 do add(guild.clients[i], writerOf(200 + i % 2), 1, 800) end
		guild:advance(1200)
		truthy(guild:agree())
	end)
end)

describe("the beacon", function()
	it("of somebody who says again and again that they have just come in counts as that once in two minutes", function()
		local guild = new(2)
		guild:advance(1800)
		guild:reset()
		local c = guild.clients[1]
		for _ = 1, 24 do
			guild:advance(25)
			c.gossip:OnBeacon("\2" .. ("\1"):rep(120), "Liar")
		end
		truthy(guild:total("L") <= 6, guild:total("L"))
	end)

	it("is kept for oneself when two different senders said the same, never because of one, and goes every hour anyway", function()
		local guild = new(1)
		local c = guild.clients[1]
		guild:advance(60)
		local function same(from) c.gossip:OnBeacon(("\0") .. (function() local o = {} for i, s in ipairs(c.gossip:Sums()) do o[i] = E().Bytes.Number(s, 3) end return table.concat(o) end)(), from) end
		for _ = 1, 40 do guild:advance(30) same("False") end
		local one = c.said.B
		truthy(one >= 4, "one sender alone silences nobody: " .. one)
		guild:reset()
		for _ = 1, 4 * 120 do guild:advance(30) same("False") same("Friend") end
		truthy(c.said.B >= 2 and c.said.B <= 5, "in four hours " .. c.said.B)
	end)

	it("false ones, with invented sums: few count, the memory has its limit, and the others go on (T24)", function()
		local guild = new(6)
		guild:advance(1800)
		guild:reset()
		local c = guild.clients[1]
		for _ = 1, 600 do
			guild:advance(1)
			local o = { string.char(guild.t % 2) }
			for i = 2, 41 do o[i] = E().Bytes.Number(math.floor(random() * 2 ^ 24), 3) end
			for _, x in ipairs(guild.clients) do x.gossip:OnBeacon(table.concat(o), "Flood") end
		end
		truthy(c.gossip.stats.differences <= 600 / 12, c.gossip.stats.differences)
		eq(c.gossip.nMemo, G().MEMOS)
		truthy(guild:total("L") <= 60, "the guild spoke " .. guild:total("L") .. " times in ten minutes")
		add(guild.clients[2], writerOf(55), 1, 999)
		guild:advance(1200)
		truthy(guild:agree())
	end)

	it("of a wrong size is nobody's", function()
		local c = new(1).clients[1]
		for _, n in ipairs({ 0, 1, 120, 122, 161, 400 }) do c.gossip:OnBeacon(("x"):rep(n), "Bob") end
		eq(next(c.gossip.last), nil) isNil(c.gossip.plan)
	end)
end)

describe("the shelf page", function()
	local function sum(guild) local L = 0 for _, c in ipairs(guild.clients) do L = L + c.said.L end return L end

	it("is talked about once in five minutes while nobody has a page open, and at once when somebody opens one", function()
		local guild = new(8)
		guild:advance(1800)
		guild.clients[2].gossip.pageAt = guild.t + 300
		for _, c in ipairs(guild.clients) do c.gossip.pageAt = guild.t + 300 end
		guild:reset()
		for _, c in ipairs(guild.clients) do if c ~= guild.clients[3] then add(c, writerOf(41), 2, 900) end end
		guild:advance(60)
		eq(sum(guild), 0)
		local c = guild.clients[3]
		c.page = true
		c.gossip:Open()
		guild:advance(60)
		truthy(sum(guild) >= 1, "the answer") eq((c.gossip:Line(writerOf(41), 2)), 900)
	end)

	it("who goes from page to page says it once", function()
		local guild = new(3)
		local c = guild.clients[1]
		guild:advance(600)
		c.page = true
		guild:reset()
		for _ = 1, 30 do c.gossip:Open() guild:advance(2) end
		truthy(c.said.B <= 2, c.said.B)
		guild:advance(600)
		for _ = 1, 30 do c.gossip:Open() guild:advance(2) end
		truthy(c.said.B >= 2)
	end)

	it("a page opened right after the login is told in a few seconds, with the first beacon", function()
		local guild = new(2)
		local c = guild.clients[1]
		c.page = true
		guild:advance(1)
		c.gossip:Open()
		guild:advance(5)
		eq(c.said.B, 1)
	end)
end)

describe("lines", function()
	it("a sum with more lines than one message holds goes in parts, and nobody takes the other parts for missing", function()
		local guild = new(2, { writers = 0 })
		local a, b = guild.clients[1], guild.clients[2]
		local n, i = 0, 0
		local third = nil
		while n < 300 do   -- invented writers, all in one sum
			i = i + 1
			local w = E().Bytes.ToText(string.char(math.floor(i / 256), i % 256, 1, 2, 3, 4, 5, 6, 7))
			if (math.floor(i / 256) * 256 + i % 256) % 20 == 4 then
				n = n + 1
				if n ~= 150 then add(a, w, 1, 5) else third = w end
				if n ~= 10 and n ~= 290 and n ~= 1 and n ~= 300 then add(b, w, 1, 5) end
			end
		end
		a.gossip:SayLines({ [5] = true })
		eq(a.said.L, 4)
		for _, m in ipairs(guild.queue) do b.gossip:OnLines(m.bytes, m.from) end
		eq(b.needs, 4, "what b lacks")
		eq(b.tells, 1, "what a lacks")
		truthy(third)
	end)

	it("nonsense changes nothing", function()
		local c = new(1).clients[1]
		for _, bytes in ipairs({ "", "\0", "\5", "\1\1x", "\2\1", "\1\70", "\2\70\1" .. ("x"):rep(13), "\1\200" .. ("x"):rep(12) }) do c.gossip:OnLines(bytes, "Bob") end
		eq(c.needs, 0) eq(c.tells, 0)
		for _ = 1, 300 do
			local o = {}
			for i = 1, 1 + math.floor(random() * 60) do o[i] = string.char(math.floor(random() * 256)) end
			c.gossip:OnLines(table.concat(o), "Bob")
			c.gossip:OnBeacon(table.concat(o), "Bob")
		end
	end)
end)
