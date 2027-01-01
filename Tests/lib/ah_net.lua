-- A guild of clients with the real code of the Auction house's data (Data/AuctionHouse/Store.lua, Share.lua, Lane.lua) on a network of the
-- tests (M35.5): GUILD and whispers on the lane's own prefix, the game's limit of ten packets and then one a second on GUILD, packets
-- that get lost, latency, logins, instances and fights. What the three files ask of the rest of the addon is answered here, so that eighty
-- clients cost seconds and not an hour. With `engine` the claims go through the real sync engine (Tests/lib/engine_net.lua, the same
-- number of clients on the same clock); without it a claim is known to everybody at once.
-- Used by Tests/test_ah_lane.lua and Tests/test_ah_lane_traffic.lua with include("ah_net.lua").
local SET = "ahscan"
local FILES = { "Store", "Share", "Lane" }

local Net = {}
Net.__index = Net
local Client = {}
Client.__index = Client

local function guidOf(i) return ("Player-5813-%08X"):format(0xA000 + i) end

-- opts: clients, loss, latency { min, max }, seed, engine (true, or a table of options for engine_net.lua), frame (seconds that a job of
-- the executor takes, 3 by default: the fingerprint of a whole board at 2 ms a frame).
function Net.new(opts)
	Mock.FastCrypto()
	local seed = (opts.seed or 1) * 7919 % 2147483646 + 1
	local net = setmetatable({ t = 0, epoch = 1800000000, queue = {}, clients = {}, opts = opts, loss = opts.loss or 0, latency = opts.latency or { 0.05, 0.5 },
		log = {}, records = {}, chunks = {} }, Net)
	function net.random(a, b)
		seed = seed * 16807 % 2147483647
		local x = (seed - 1) / 2147483646
		if not a then return x end
		if not b then a, b = 1, a end
		return a + math.floor(x * (b - a + 1))
	end
	local env = { math = setmetatable({ random = net.random }, { __index = math }) }
	env.C_ChatInfo = setmetatable({}, { __index = function() error("the lane must send with Lane.wire here") end })
	setmetatable(env, { __index = _G })
	for i, name in ipairs(FILES) do
		local file = "AzerothAccord/Data/AuctionHouse/" .. name .. ".lua"
		net.chunks[i] = function(ns)
			local chunk = assert(loadstring(Mock.ReadSource(file), "@" .. file))
			setfenv(chunk, env)
			chunk("AzerothAccord", ns)
		end
	end
	if opts.engine then
		local more = { clients = opts.clients, officers = { 1, 11, 21 }, loss = opts.loss or 0, latency = net.latency, seed = opts.seed, server = 5813 }
		for k, v in pairs(opts.engine == true and {} or opts.engine) do more[k] = v end
		net.eng = include("engine_net.lua").new(more)
		net.epoch = net.eng.epoch
	end
	for i = 1, opts.clients do
		net.clients[i] = setmetatable({ net = net, index = i, name = "C" .. i, guid = guidOf(i), online = false, account = {}, timers = {}, member = true }, Client)
	end
	return net
end

function Net:now() return math.floor(self.epoch + self.t) end

---------------------------------------------------------------------------------------------------------------------
-- What the files see of the addon
---------------------------------------------------------------------------------------------------------------------
local function after(c, seconds, fn)
	local timer = { at = c.net.t + seconds, fn = fn }
	function timer:Cancel() self.off = true end
	c.timers[#c.timers + 1] = timer
	return timer
end

local function storeOf(c)
	local net, S = c.net, {}
	function S.Define() end           -- the set's rules are the engine's matter: with `engine`, the real addon there has them
	function S:OnEngine() return true end
	function S:RosterReady() return true end
	function S:SameAccount(a, b) return a == b end
	function S:MemberByGUID(guid)
		local m = net.clients[(tonumber(guid:sub(-8), 16) or 0) - 0xA000]
		return m and m.member and { guid = m.guid, name = m.name, online = m.online } or nil
	end
	function S:Member(name)
		local m = net.clients[tonumber(name:match("^C(%d+)$") or 0)]
		return m and self:MemberByGUID(m.guid)
	end
	function S:Records(set)
		if not net.eng then return net.records end
		local out, node = {}, net.eng.clients[c.index].node
		for _, rev in pairs(node.ledger.revs) do
			if rev.s == set and not out[rev.i] then
				local v = node:View(set, rev.i)
				if v and v.body then out[rev.i] = { id = rev.i, c = v.body.c, time = v.rev.t, author = v.rev.a } end
			end
		end
		return out
	end
	function S:Get(set, id) return self:Records(set)[id] end
	function S:Put(set, id, fields)
		eq(set, SET)
		if net.eng then return net.eng.clients[c.index].node:Write(set, id, not fields.del and fields or nil, fields.del == true) end
		net.records[id] = not fields.del and { id = id, c = fields.c, time = net:now(), author = c.guid } or nil
		for _, other in ipairs(net.clients) do if other.online then other.ns.Bus:Emit("AH_CLAIMS") end end
		return net.records[id] or true
	end
	return S
end

-- `fresh`: with nothing saved. A login keeps what the client saved, and nothing else of the session before.
function Client:Login(fresh)
	local net, c, A = self.net, self, AzerothAccord
	if fresh then self.account = {} end
	self.login, self.online, self.timers, self.events = (self.login or 0) + 1, true, {}, {}
	local on = {}
	local ns = { Hash = A.Hash, Engine = A.Engine, Store = storeOf(self), Features = { On = function() return self.off ~= true end }, Config = { db = { account = self.account } } }
	ns.Bus = { Emit = function(_, event) self.events[event] = (self.events[event] or 0) + 1 for _, fn in ipairs(on[event] or {}) do fn() end end,
		On = function(_, event, fn) on[event] = on[event] or {} on[event][#on[event] + 1] = fn end }
	ns.GuildKey = { Current = function() return self.member and "Realm/Guild" or nil end, Split = function(key) return key:match("^([^/]+)/(.+)$") end,
		NormalizeRealm = function(realm) return realm end }
	ns.Transport = { Blocked = function() return self.blocked == true end, BossSilence = function() return self.boss == true end,
		Whispering = function(name) return self.unreachable ~= true and name or nil end }
	ns.Compat = { ServerTime = function() return net:now() end, Now = function() return net.t end, InCombat = function() return self.fight == true end,
		SavedName = function(name) return name end,   -- as on a client with realms
		InInstance = function() return self.inside ~= nil, self.inside end, NewTimer = function(seconds, fn) return after(self, seconds, fn) end,
		Item = { Class = function() return 7, 0 end }, Player = { GUID = function() return self.guid end, RealmKey = function() return "Realm" end } }
	-- one job at a time takes `frame` seconds, and none is done in a fight or an instance (Core/Executor.lua)
	ns.Executor = { Run = function(_, _, _, fn)
		local login = self.login
		local function go()
			if self.login ~= login then return end
			if self.fight or self.inside then return after(self, 0.5, go) end
			fn(function() end)
		end
		after(self, net.opts.frame or 3, go)
		return "queued"
	end }
	for _, load in ipairs(net.chunks) do load(ns) end
	self.ns, self.AH, self.Lane = ns, ns.AH, ns.AH.Lane
	local tokens, at = 10, net.t
	function ns.AH.Lane.wire(text, dist, target)
		if self.inside or self.fight then fail(self.name .. " sent something in " .. (self.inside or "a fight")) end
		if dist == "WHISPER" and self.unreachable then return false, "offline" end
		eq(#ns.AH.Lane.PREFIX + #text <= 255, true, "one packet")
		if dist == "GUILD" then          -- what the client lets out
			tokens, at = math.min(10, tokens + net.t - at), net.t
			if tokens < 0.999 then net.throttled = (net.throttled or 0) + 1 return false, "wait" end
			tokens = tokens - 1
		end
		local entry = { t = net.t, from = self.index, kind = text:sub(1, 1), bytes = #ns.AH.Lane.PREFIX + #text, dist = dist, target = target, text = text }
		net.log[#net.log + 1] = entry
		if net.tap then text = net.tap(entry) or text end
		for _, to in ipairs(net.clients) do
			if to ~= self and to.online and (dist == "GUILD" and to.member or to.name == target) then
				if not (net.random() < net.loss) and not (net.lose and net.lose(entry, to)) then
					net.queue[#net.queue + 1] = { at = net.t + net.latency[1] + net.random() * (net.latency[2] - net.latency[1]), to = to, login = to.login, text = text, dist = dist, from = self.name }
				end
			end
		end
		return true
	end
	if not net.eng then return end
	local e = net.eng.clients[self.index]
	e.facade = { Changed = function(_, set) if set == SET then self.changedAt = net.t end end,
		Ends = function(_, set, _, body) local c = set == SET and ns.AH.Share.Read(body.c) return c and math.floor(c.at / 86400) + 14 or nil end }
	if not e.online then e:Login() end
	ns.AH.Share:OnHello()
end

function Client:Logout()
	self.online = false
	if self.net.eng then self.net.eng.clients[self.index]:Logout() end
end

function Net:advance(seconds, step)
	step = step or 0.5
	local till = self.t + seconds
	while self.t < till - 1e-6 do
		self.t = self.t + step
		if self.eng then self.eng:advance(step, step) end
		local later, now = {}, {}
		for _, m in ipairs(self.queue) do if m.at <= self.t then now[#now + 1] = m else later[#later + 1] = m end end
		self.queue = later
		table.sort(now, function(a, b) return a.at < b.at end)
		for _, m in ipairs(now) do if m.to.online and m.to.login == m.login then m.to.Lane:Receive(m.text, m.dist, m.from) end end
		for _, c in ipairs(self.clients) do
			if c.online then
				local waiting, due = {}, {}
				for _, timer in ipairs(c.timers) do
					if not timer.off then if timer.at <= self.t + 1e-6 then due[#due + 1] = timer else waiting[#waiting + 1] = timer end end
				end
				c.timers = waiting
				for _, timer in ipairs(due) do if not timer.off then timer.fn() end end
				if c.changedAt then c.changedAt = nil c.ns.AH.Share:Later() end
			end
		end
	end
end

function Net:untilTrue(fn, most, step)
	local from = self.t
	while not fn() do
		if self.t - from >= most then return nil end
		self:advance(step or 0.5, step)
	end
	return self.t - from
end

---------------------------------------------------------------------------------------------------------------------
-- What happens in the guild
---------------------------------------------------------------------------------------------------------------------
-- An invented house of n items; about as long as a real one is expected to be (14 bytes an item at most, SPEC-32 §6.2).
function Net:house(n)
	local items, id = {}, 0
	for i = 1, n do
		id = id + self.random(40)
		items[i] = { id = id, p = math.floor(math.exp(self.random() * math.log(6e7))), q = self.random(2000), l = self.random(0, 60), ql = self.random(0, 5) }
	end
	return items
end

-- The client scanned a house: the saved scan, and its claim.
function Client:Scan(house, n)
	local net = self.net
	truthy(self.AH.Put("Realm", house, "mine", { at = net:now(), by = self.guid, who = self.name, rows = n * 3 }, net:house(n)))
	truthy(self.AH.Share:Announce(house))
	net:advance((net.opts.frame or 3) + 1)
	local claim = self.AH.Share:Newest(house)
	truthy(claim and claim.own, "claimed") truthy(self.Lane.Holds(house), "and kept")
	return claim
end

-- With `engine`: seconds until every engine holds the same, or nil.
function Net:settle(most)
	return self:untilTrue(function() return self.t % 5 < 0.01 and self.eng:inStep() end, most, 1)
end

function Client:Board(house)
	local scan = self.AH.Get("Realm", house, "guild")
	return scan and scan.blob, scan
end

function Net:clear() self.log = {} end
-- What was sent since the last clear: packets and bytes, those that `want` says.
function Net:sum(want)
	local n, bytes = 0, 0
	for _, e in ipairs(self.log) do if not want or want(e) then n, bytes = n + 1, bytes + e.bytes end end
	return n, bytes
end

-- The most bytes that one client sent in any hour, and the most of its packets in any second by whisper and on GUILD (a W aside:
-- a member sends one a minute at most).
function Net:worst()
	local by, out = {}, { hour = 0, whisper = 0, guild = 0 }
	for _, e in ipairs(self.log) do by[e.from] = by[e.from] or {} by[e.from][#by[e.from] + 1] = e end
	for _, list in pairs(by) do
		local first, sum = 1, 0
		for i, e in ipairs(list) do
			sum = sum + e.bytes
			while list[first].t <= e.t - 3600 do sum = sum - list[first].bytes first = first + 1 end
			out.hour = math.max(out.hour, sum)
			local w, g = 0, 0
			for k = i, math.max(1, i - 12), -1 do
				if list[k].t > e.t - 1 + 1e-6 and list[k].kind ~= "W" then
					if list[k].dist == "WHISPER" then w = w + 1 else g = g + 1 end
				end
			end
			out.whisper, out.guild = math.max(out.whisper, w), math.max(out.guild, g)
		end
	end
	return out
end

return { new = Net.new, guidOf = guidOf }
