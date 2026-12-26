-- What the notes of the shared blacklist cost (M33.1; SPEC-31 §9.2; the budget and the rule of stop of docs/roadmap/M33-shared-blacklist.md):
-- the traffic of an hour with 40 new notes, one login after a week, a newcomer with a full list, and the memory. The engine's own code and
-- 40 clients (Tests/lib/engine_net.lua), 1% of the packets lost, one seed; the notes are of real shape and pass the rule of the set.
-- Every number is compared with the same run without notes. The log says them (-v).
local Net = include("engine_net.lua")
local function A() return AzerothAccord end
local function GB() return AzerothAccord.GuildBlacklist end
local SET, N = "bnotes", 40

local WORDS = { "left", "the", "group", "after", "first", "boss", "took", "my", "gold", "and", "never", "came", "back", "ninja", "looted", "a", "chest", "in",
	"Scholomance", "pulled", "without", "waiting", "for", "healer", "asked", "tank", "insulted", "everybody", "rolled", "need", "on", "every", "item", "then",
	"logged", "out", "Stratholme", "twice", "sold", "false", "enchant", "kept", "tip", "mats" }
local FIRST, LAST = { "Grim", "Lir", "Zed", "Kel", "Org", "Mar", "Thal", "Bren", "Syl", "Dax" }, { "dark", "blood", "stone", "moon", "fire", "storm", "iron", "shade" }
local rng = 5
local function pick(list) rng = rng * 16807 % 2147483647 return list[1 + rng % #list] end

-- The body of a note about the k-th player, `long` bytes of text (60 to 119 otherwise).
local function note(k, long)
	local name = pick(FIRST) .. pick(LAST) .. " " .. pick(LAST):gsub("^%l", string.upper) .. pick(LAST)
	local want, out = long or 60 + (k * 37) % 60, {}
	while #table.concat(out, " ") < want do out[#out + 1] = pick(WORDS) end
	return { n = name, r = "Forever", g = ("Player-5813-%08X"):format(0x01000000 + k * 7919), w = table.concat(out, " "):sub(1, 119):gsub("%s+$", "") }
end
local sizes
local function write(c, k)
	local body = note(k)
	local id = c.guid .. ":" .. body.g
	local rec = { id = id, author = c.guid, rev = 1, time = 1800000000 }
	for f, v in pairs(body) do rec[f] = v end
	eq(GB().ValidRecord(rec), true, "a real note")
	local text = A().Engine.Revision.Canonical(body)
	sizes.n, sizes.sum, sizes.most = sizes.n + 1, sizes.sum + #text, math.max(sizes.most, #text)
	truthy(c.node:Write(SET, id, body))
end

-- `held`: the notes that are there; the last client is logged out unless `everybody`.
local function guild(held, seed)
	sizes = { n = 0, sum = 0, most = 0 }
	local net = Net.new{ clients = N, officers = { 1, 11, 21, 31 }, loss = 0.01, latency = { 0.05, 0.5 }, seed = seed or 7 }
	for i = 1, N do net.clients[i]:Login() end
	net:advance(60)
	for i = 1, N do truthy(net.clients[i].node:Write("accounts", net.clients[i].guid, { token = "T" .. i, chars = { { guid = net.clients[i].guid } } })) end
	for k = 1, held do write(net.clients[(k - 1) % (N - 1) + 1], k) end
	truthy(net:settle(3600), "everybody has them")
	return net
end
local function sum(net) local n = 0 for _, v in pairs(net.perClient) do n = n + v end return n end
local function held(c) local n = 0 for _, rev in pairs(c.node.ledger.revs) do if rev.s == SET then n = n + 1 end end return n end

describe("the traffic of the notes, 40 clients (SPEC-31 §9.2)", function()
	it("an hour with 40 new notes, and at rest with a hundred", function()
		local function hour(net, new)
			net:advance(900, 1)
			net:reset()
			for k = 1, 40 do
				if new then write(net.clients[k % N + 1], 1000 + k) end
				net:advance(90, 1)
			end
			local average, busiest = net:rates()
			return average, busiest, sum(net)
		end
		local net = guild(100)
		log(("100 notes: %.0f bytes each on average, %d the longest"):format(sizes.sum / sizes.n, sizes.most))
		local rest, _, quiet = hour(net, false)
		local average, busiest, all = hour(net, true)
		truthy(net:settle(900))
		for i = 1, N do eq(held(net.clients[i]), 140) end
		local empty = hour(guild(0), false)
		log(("at rest %.1f B/min for each client with 100 notes, %.1f with none; an hour with 40 new notes: %.1f B/min, %.1f the busiest, %.2f KB for each note"):format(
			rest, empty, average, busiest, (all - quiet) / 40 / 1024))
		truthy(rest <= 100, "at rest") truthy(average <= 500, "the hour") truthy(busiest <= 2048, "the busiest")
	end)

	-- The cost of one login for the guild (ENG-N4), as Tests/test_engine_traffic.lua takes it: the average of several, here ten players who
	-- were away and come back one after the other. One alone goes from 6 to 11 KB, by who answers twice.
	it("a login after a week in which twelve members wrote a note: at most 10 KB (the rule of stop)", function()
		local function login(new)
			local net = guild(100)
			for i = N - 9, N do net.clients[i]:Logout() end
			for k = 1, new do write(net.clients[k * 2 + 3], 2000 + k) net:advance(60, 1) end
			truthy(net:settle(900))
			net.epoch = net.epoch + 7 * 86400
			net:advance(600, 1)
			local all, most, slowest, over = 0, 0, 0, 0
			for i = N - 9, N do
				net:reset()
				net.clients[i]:Login()
				local took = net:settle(1200)
				truthy(took)
				local kb = sum(net) / 1024
				all, most, slowest = all + kb, math.max(most, kb), math.max(slowest, took)
				if kb > 10 then over = over + 1 end
				eq(held(net.clients[i]), 100 + new)
				net:advance(300, 1)
			end
			return all / 10, most, slowest, over
		end
		local none = login(0)
		local twelve, most, slowest, over = login(12)
		log(("a login after a week: %.1f KB on average with 12 new notes, %.1f the dearest of ten (%d over 10), in step after %.0f s at most; %.1f KB with none"):format(
			twelve, most, over, slowest, none))
		truthy(twelve <= 10, ("%.1f KB, the limit is 10"):format(twelve))
	end)

	it("a newcomer, once, with a full list of 300", function()
		local function newcomer(full)
			local net = guild(full)
			net:advance(600, 1)
			net.clients[N]:Logout()
			net.clients[N].g, net.clients[N].keys = {}, nil
			net:advance(60, 1)
			net:reset()
			net.clients[N]:Login()
			local took = net:settle(2400)
			truthy(took)
			eq(held(net.clients[N]), full)
			return sum(net) / 1024, took
		end
		local none, noneTook = newcomer(0)
		local full, took = newcomer(GB().MAX)
		log(("a newcomer: %.0f KB with 300 notes (in step after %.0f s), %.0f KB with none (%.0f s)"):format(full, took, none, noneTook))
		truthy(full <= 1024, "the rule of stop")
	end)
end)

describe("the memory of a full list", function()
	local function KB() collectgarbage() collectgarbage() return collectgarbage("count") end
	local function deep(t)
		if type(t) ~= "table" then return t end
		local out = {}
		for k, v in pairs(t) do out[k] = deep(v) end
		return out
	end
	-- What one client holds: its authors wrote on computers that are gone, so that no text is shared with them.
	local function weight(full)
		sizes = { n = 0, sum = 0, most = 0 }
		local net = Net.new{ clients = N + 1, officers = {}, seed = 3 }
		local keeper = net.clients[N + 1]
		keeper:Login()
		for i = 1, N do
			local c = net.clients[i]
			c:Login()
			truthy(c.node:Write("accounts", c.guid, { token = "T" .. i }))
			for k = i, full, N do write(c, k) end
			c.node.sealAt = net.t
			net:advance(1)
			keeper.node.authority:Heard(c.keys.writer, c.keys.pk, c.guid)
			for _, open in pairs(c.node.ledger.seals[c.keys.writer]) do for _, seal in ipairs(open) do eq((keeper.node.gate:List(deep(seal), c.keys.pk, c.name)), "taken") end end
			for _, rev in pairs(c.node.ledger.revs) do if rev.w == c.keys.writer then eq((keeper.node.gate:Revision(deep(rev), c.name)), "taken") end end
			c:Logout()
			c.g = {}
		end
		eq(held(keeper), full)
		for _, w in pairs(keeper.node.ledger.revs) do truthy(w.b) end
		local before = KB()
		keeper:Logout(true)
		keeper.g, keeper.jobs = {}, {}
		return before - KB()
	end
	it("300 notes: under 1 MB (the rule of stop)", function()
		-- The first guild that a process builds and drops gives back 512 KB that are not its own (CI, Linux, inside a part of the suite: 692 KB for the guild
		-- without notes the first time and 180 KB each time after). One is built and thrown away.
		weight(0)
		local none, full = weight(0), weight(GB().MAX)
		log(("the engine's data of one client: %.0f KB with 300 notes, %.0f KB with none: %.2f MB for the notes"):format(full, none, (full - none) / 1024))
		truthy(full - none > 50, "it is measured") truthy(full - none <= 1024)
	end)

	describe("in the modules", function()
		before_boot(function(M)
			M.useEngine, M.features = true, { personal = true, guildblacklist = true }
			local members = {}
			for i = 1, 100 do members[i] = { name = "Member" .. i, rank = 3, guid = Net.guidOf(i), level = 60, class = "MAGE", online = i % 5 == 0 } end
			M.guild.Set{ name = "Accord", myRank = 3, members = members }
		end)
		it("the records and the rows of the page", function()
			sizes = { n = 0, sum = 0, most = 0 }
			A().Store:RosterChanged()
			local all, before = A().Store:Records(SET), KB()
			for k = 1, GB().MAX do
				local rec = note(k)
				rec.author = Net.guidOf(k % 100 + 1)
				rec.id, rec.rev, rec.time = rec.author .. ":" .. rec.g, 1, GetServerTime() - k
				all[rec.id] = rec
			end
			local records = KB()
			GB():Reset()
			local at = Mock.RealClock()
			local n = #GB():People()
			local ms = (Mock.RealClock() - at) * 1000
			eq(n, 300)
			local rows = KB()
			log(("the records shown %.0f KB, the rows %.0f KB, made in %.1f ms on this computer"):format(records - before, rows - records, ms))
			truthy(rows - before <= 700)
		end)
	end)
end)
