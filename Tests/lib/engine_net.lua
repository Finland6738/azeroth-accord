-- A guild of clients with the whole new sync engine (Engine/Node.lua) on a network of the tests: GUILD, OFFICER and whispers, the
-- client's limit of ten packets and then one a second for each prefix, packets that get lost, latency, logins and logouts.
-- Used by Tests/test_engine_*.lua with include("engine_net.lua").
local function E() return AzerothAccord.Engine end

local seed = 1
local function random()
	seed = seed * 16807 % 2147483647
	return (seed - 1) / 2147483646
end
local function pick(n) return 1 + math.floor(random() * n) end

local Net = {}
Net.__index = Net
local Client = {}
Client.__index = Client

local function guidOf(i) return ("Player-1-%08X"):format(0xA000 + i) end

-- opts: clients, officers (their indexes; the first is the Guild Master), loss, latency { min, max }, seed, wants(client, set),
-- limit (false: no limit of the client), realm (true: a sender comes as "C1-Realm", as from the game), slices (a number: the jobs wait in one queue, as in Core/Executor.lua, and each client does
-- so many pieces of them in a step; without it a job runs at once and whole).
function Net.new(opts)
	Mock.FastCrypto()
	seed = (opts.seed or 1) * 7919 % 2147483646 + 1
	local net = setmetatable({ t = 0, epoch = 1800000000, queue = {}, clients = {}, opts = opts, officers = {}, left = {}, loss = opts.loss or 0,
		latency = opts.latency or { 0.05, 0.5 }, sent = {}, perClient = {}, upTime = {}, byType = {}, guildKey = "Realm/Guild" }, Net)
	for k, i in ipairs(opts.officers or {}) do net.officers[i] = k == 1 and 0 or 1 end
	for i = 1, opts.clients do
		net.clients[i] = setmetatable({ net = net, index = i, name = "C" .. i, guid = guidOf(i), g = {}, online = false, opened = {} }, Client)
	end
	net.roster = {
		Member = function(_, guid)
			if guid == nil then return "unknown" end
			local i = tonumber(guid:sub(-8), 16) - 0xA000
			if net.left[i] then return "gone" end
			return net.officers[i] and "officer" or "member"
		end,
		Rank = function(_, guid) return net.officers[tonumber(guid:sub(-8), 16) - 0xA000] or 3 end,
	}
	return net
end

function Net:Online() local n = 0 for _, c in ipairs(self.clients) do if c.online then n = n + 1 end end return n end

local function count(net, client, prefix, packet, dist)
	local bytes = #prefix + #packet
	net.sent.n = (net.sent.n or 0) + 1
	net.sent[dist] = (net.sent[dist] or 0) + bytes
	local kind = packet:sub(2, 2)
	net.kinds = net.kinds or {}
	net.kinds[kind] = (net.kinds[kind] or 0) + bytes
	net.perClient[client.index] = (net.perClient[client.index] or 0) + bytes
end

function Net:deliver(from, prefix, text, dist, target)
	if self.tap then self.tap(from, prefix, text, dist, target) end
	for _, c in ipairs(self.clients) do
		if c.online and c ~= from and (dist == "GUILD" or (dist == "OFFICER" and self.officers[c.index]) or (dist == "WHISPER" and (c.name == target or c.name .. "-Realm" == target))) then
			if random() >= self.loss then
				local at = self.t + self.latency[1] + random() * (self.latency[2] - self.latency[1])
				self.queue[#self.queue + 1] = { at = at, to = c, login = c.login, prefix = prefix, text = text, dist = dist, from = from.name .. (self.opts.realm and "-Realm" or "") }
			end
		end
	end
end

-- What of the officers' shelf is in a message for the members' channel or for one who is no officer (T27, ENG-S6); nil: nothing. Asked
-- about every message of every test that uses this file.
local function leak(net, kind, bytes, dist, target)
	if dist == "OFFICER" then return nil end
	local W, Sets = E().Wire, E().Sets
	local function contents(at)
		local writer = E().Bytes.ToText(bytes:sub(2, 10))
		while at and at <= #bytes do
			local rev, nextAt = W.ReadRevision(bytes, at, writer)
			if rev and Sets.Get(rev.s).shelf == "officer" then return rev.s .. " on " .. dist end
			at = nextAt
		end
	end
	if kind == "U" then
		local form = bytes:byte(1)
		if form == 1 and select(2, E().Exchange.HeadOf(bytes)) == 3 or form == 2 and bytes:byte(11) == 3 or form == 4 and bytes:byte(6) == 3 then
			return "a list or a slice of the officers on " .. dist
		end
		return form == 3 and contents(11) or nil
	elseif kind == "C" then for at = 5, #bytes, 5 do if bytes:byte(at) % 16 == 3 then return "a claim of the officers" end end
	elseif kind == "L" then for at = 2 + bytes:byte(1), #bytes, 13 do if bytes:byte(at + 4) == 3 then return "a line of the officers" end end
	elseif kind == "W" then
		local at = 1
		while at <= #bytes do
			local q
			q, at = E().Exchange.ReadItem(bytes, at)
			if q.shelf == 3 then return "a question of the officers" end
		end
	elseif kind == "D" and bytes:find("hand", 1, true) == 6 and not net.officers[tonumber(target:match("%d+"))] then return "handed to a member" end
	return nil
end

function Client:Login(g)
	local net = self.net
	if g then self.g = g end
	for _, part in ipairs({ "seals", "revs", "writer", "keep", "writers", "refused", "waiting", "half" }) do self.g[part] = self.g[part] or {} end
	self.login = (self.login or 0) + 1
	self.online, self.since, self.jobs = true, net.t, {}
	self.keys = self.keys or {}
	if not self.keys.pk then
		self.keys.seed = ("seed %d %d"):format(self.index, net.t)
		self.keys.pk = AzerothAccord.Ed25519.PublicKey(self.keys.seed)
		self.keys.writer = E().Revision.Writer(self.keys.pk)
	end
	local tokens, at = {}, {}
	local key = E().Keys.New({ seed = "", pk = "" })
	key.key = self.keys
	self.node = E().Node.New({ g = self.g, key = self.keys, guildKey = net.guildKey,
		now = function() return net.epoch + net.t + (self.skew or 0) end, clock = function() return net.t end, random = random,
		me = function() return self.guid end,
		send = function(prefix, text, dist, target)
			if dist ~= "WHISPER" and net.opts.limit ~= false then   -- what the client lets out
				tokens[prefix] = math.min(10, (tokens[prefix] or 10) + (net.t - (at[prefix] or net.t)))
				at[prefix] = net.t
				if tokens[prefix] < 0.999 then return 3 end
				tokens[prefix] = tokens[prefix] - 1
			end
			eq(#prefix + #text <= 255, true)
			count(net, self, prefix, text, dist)
			net:deliver(self, prefix, text, dist, target)
			return 0
		end,
		hold = function() return self.held == true end, away = function() return self.inside == true end, may = function(what) return self.doubt ~= true or what == "own" end,
		roster = net.roster, guidOf = function(sender) local i = tonumber(sender:match("%d+")) return guidOf(i) end,
		online = function() return net:Online() end,
		wants = function(set)
			local s = E().Sets.Get(set)
			if s.shelf == "officer" then return net.officers[self.index] ~= nil end
			return s.shelf == "now" or self.opened.all == true or self.opened[set] == true
		end,
		officersHere = function()
			local out = {}
			for _, c in ipairs(net.clients) do if c.online and c ~= self and (net.officers[c.index] or net.stale and net.stale[c.index]) then out[#out + 1] = c.name end end
			return out
		end,
		direct = self.direct, short = self.short,
		paged = function() return next(self.opened) ~= nil end,
		first = function(set) return self.first ~= nil and self.first[set] == true end, plain = self.plain,
		job = function(_, fn)
			if not net.opts.slices then fn(function() end) return end
			self.jobs[#self.jobs + 1] = coroutine.create(fn)
		end,
		intro = function(yield) return key:Intro(E().Seal.Guild(net.guildKey), self.guid, yield) end,
		changed = function(set, tag) if self.facade then self.facade:Changed(set, tag) end end,
		never = self.never or self.rule, rule = self.rule, standing = self.standing,
		ends = function(set, id, body, day)
			local days = E().Sets.Get(set).days
			return days and day + days or self.facade and self.facade:Ends(set, id, body, day) or nil
		end,
		sameAccount = function(a, b) return a == b end })
	local wire, put = self.node.wire, self.node.wire.Send   -- what each type of message costs, and how many went
	wire.Send = function(w, kind, bytes, dist, target, lane, key)
		local why = leak(net, kind, bytes, dist, target)
		if why and net.leak then net.leak(self.name .. ": " .. why) elseif why then error(self.name .. ": " .. why) end
		local ok, why = put(w, kind, bytes, dist, target, lane, key)
		if ok then
			local name = kind .. (kind == "U" and bytes:byte(1) or "")
			local all = net.byType[name] or { n = 0, bytes = 0 }
			net.byType[name] = all
			all.n = all.n + 1
			for _, packet in ipairs(w:Packets(kind, bytes, lane or "control")) do all.bytes = all.bytes + #packet end
		end
		return ok, why
	end
	if self.ready then self.ready(self.node) end
	self.node:Start()
end

-- `crash`: the file of the last logout is what is left.
function Client:Logout(crash)
	if not self.online then return end
	self.online = false
	self.net.upTime[self.index] = (self.net.upTime[self.index] or 0) + self.net.t - self.since
	if not crash then self.node:Logout() end
	self.node = nil
end

-- The first jobs of the queue, a few pieces of them.
function Client:work()
	for _ = 1, self.net.opts.slices or 0 do
		local co = self.jobs[1]
		if not co then return end
		local ok, err = coroutine.resume(co, coroutine.yield)
		if not ok then error("a job of " .. self.name .. ": " .. tostring(err)) end
		if coroutine.status(co) == "dead" then table.remove(self.jobs, 1) end
	end
end

function Net:advance(seconds, step)
	step = step or 0.5
	local till = self.t + seconds
	while self.t < till - 1e-6 do
		self.t = self.t + step
		local later, now = {}, {}
		for _, m in ipairs(self.queue) do if m.at <= self.t then now[#now + 1] = m else later[#later + 1] = m end end
		self.queue = later
		table.sort(now, function(a, b) return a.at < b.at end)
		for _, m in ipairs(now) do if m.to.online and m.to.login == m.login then m.to.node:Receive(m.prefix, m.text, m.dist, m.from) end end
		for _, c in ipairs(self.clients) do if c.online then c:work() c.node:Tick() end end
	end
end

function Net:reset()
	self.sent, self.perClient, self.upTime, self.kinds, self.byType = {}, {}, {}, {}, {}
	for _, c in ipairs(self.clients) do c.since = self.t end
end

-- Bytes a minute for each client that was online: average, most, and each.
function Net:rates()
	local all, sum, most = {}, 0, 0
	for i, c in ipairs(self.clients) do
		local up = (self.upTime[i] or 0) + (c.online and self.t - c.since or 0)
		if up > 60 then
			local r = (self.perClient[i] or 0) / (up / 60)
			all[#all + 1], sum, most = r, sum + r, math.max(most, r)
		end
	end
	return sum / math.max(1, #all), most, all
end

function Client:Body(set, id) local v = self.node:View(set, id) return v.body end

-- Is every change of those online signed, do they all know the same lines, have what they want, and know whose it is? Returns
-- false, the client and the reason otherwise.
function Net:inStep()
	local one
	for _, c in ipairs(self.clients) do
		if c.online then
			for shelf in pairs(E().Sets.SHELF) do if c.node.writer:Pending(shelf) then return false, c.index, "not signed" end end
			for _, rev in pairs(c.node.ledger.revs) do
				if c.node.authority:Speaks(rev.w, rev.a) ~= true then return false, c.index, "whose is " .. rev.s .. " " .. rev.i end
			end
			local sums = table.concat(c.node.gossip.GUILD:Sums(), ",")
			if one and sums ~= one then return false, c.index, "lines" end
			one = sums
			for writer, shelves in pairs(c.node.ledger.seals) do
				for shelf in pairs(shelves) do
					for _, e in ipairs(c.node.ledger:Missing(writer, shelf, nil, function(leaf) return c.node.gate:IsRefused(leaf) end)) do
						if c.node.wants(e.s) then return false, c.index, "lacks " .. e.s end
					end
				end
			end
		end
	end
	return true
end

-- Seconds until everybody is in step, or nil.
function Net:settle(most)
	local from = self.t
	while self.t - from < most do
		if self:inStep() then return self.t - from end
		self:advance(5)
	end
	return nil, select(2, self:inStep())
end

return { new = Net.new, random = random, pick = pick, guidOf = guidOf }
