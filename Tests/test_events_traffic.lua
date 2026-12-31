-- What the guild events cost (M32.3; SPEC-30 §6.4; the budget and the rule of stop of docs/roadmap/M32-guild-events.md): one login after a week
-- away (ENG-N4a, 60 KB for the whole guild, more with more than 40 online: the owner, Q338 and Q339), many logins together (ENG-N4, 10 KB each), what one client sends in an evening with
-- a new event (ENG-N3, 500 B/min on average and 2,048 the busiest), and the memory (4 MB more). The engine's own code and its clients
-- (Tests/lib/engine_net.lua), 1% of the packets lost, five seeds, for the network and for the texts. Every record is one that Data/GuildEvents.lua
-- accepts, of the kinds and the length of a real guild; GUIDs as long as real ones. The log says the numbers (-v).
-- With --long also thirty members who changed something else in the same week, and 80 clients instead of 40.
local Net = include("engine_net.lua")
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local SET, DAY, AWAY = "events", 86400, 10
local function loginLimit(online) return 60 + 0.5 * math.max(0, online - 40) end   -- KB (SPEC-10 Q339)
local LIMITS = { login = loginLimit(40), together = 10, average = 500, busiest = 2048, memory = 4 }

local rng = 5
local function rand(n) rng = rng * 16807 % 2147483647 return 1 + rng % n end
local WORDS = { "after", "work", "maybe", "ten", "minutes", "late", "bring", "flasks", "need", "boots", "from", "Ragnaros", "can", "tank", "too", "if", "needed", "second", "boss", "kids", "bed", "sorry", "see", "you", "there",
	"Molten", "Core", "Onyxia", "Blackrock", "pull", "at", "half", "past", "eight", "please", "read", "the", "handbook", "fire", "resistance", "potions", "whisper", "me", "for", "summon", "loot", "rules", "stay", "same" }
local function words(bytes)
	local out = {}
	while #table.concat(out, " ") < bytes do out[#out + 1] = WORDS[rand(#WORDS)] end
	return (table.concat(out, " "):sub(1, bytes):gsub("%s+$", ""))
end
local function role() return ("thmr"):sub(rand(4)):sub(1, 1) end

local sizes
local function now(net) return math.floor(net.epoch + net.t) end
local function put(net, c, id, body)
	local rec = { id = id, author = c.guid, rev = 1, time = now(net) }
	for k, v in pairs(body) do rec[k] = v end
	eq(GE().ValidRecord(rec), true, id)
	local text, kind = A().Engine.Revision.Canonical(body), id:sub(1, 1)
	local s = sizes[kind] or { n = 0, sum = 0, most = 0 }
	sizes[kind] = s
	s.n, s.sum, s.most = s.n + 1, s.sum + #text, math.max(s.most, #text)
	truthy(c.node:Write(SET, id, body))
end
-- The last day of a record of an event is worked out by the facade from the module's own rule; here there is no facade.
local ENDS = { Changed = function() end, Ends = function(_, set, id) local x = set == SET and GE().Key(id) return x and x.day and x.day + GE().KEEP or nil end }

local function guild(n, seed, officers)
	sizes, rng = {}, seed * 7919 + 5
	local net = Net.new{ clients = n, officers = officers or { 1, 11, 21, 31 }, loss = 0.01, latency = { 0.05, 0.5 }, seed = seed, server = 5813 }
	for i = 1, n do net.clients[i].facade = ENDS net.clients[i]:Login() end
	net:advance(60)
	for i = 1, n do truthy(net.clients[i].node:Write("accounts", net.clients[i].guid, { token = "T" .. i, chars = { { guid = net.clients[i].guid } }, ri = "hc" })) end
	truthy(net:settle(3600), "everybody knows everybody")
	return net
end

local function sign(net, c, key, start, old)
	local a = old and "l" or ({ "c", "c", "c", "t", "n" })[rand(5)]
	local body = { a = a, s = rand(3), r = role(), t = start }
	if a == "c" or a == "l" then body.p = old and old.p or now(net) end
	if old or rand(2) == 1 then body.n = words(8 + rand(40)) end
	put(net, c, "S:" .. c.guid .. ":" .. key, body)
	return body
end
local function form(official, start)
	return { n = words(12 + rand(24)), c = official and "raid" or "dungeon", i = 400 + rand(30), s = start, l = 180, m = official and 40 or 5, r = official and { t = 4, h = 10 } or nil,
		v = official and 58 or nil, d = words(official and 300 + rand(200) or 60 + rand(120)), o = official and { "raid-rules", "loot-rules" } or nil }
end
local function lineup(net, among, first, official)
	local out = {}
	for i = 1, official and math.min(30, among) or 5 do
		out[i] = ("%d%s%s"):format(i <= 25 and math.floor((i - 1) / 5) + 1 or 0, role(), net.clients[(i + first) % among + 1].guid:sub(8))
	end
	return { p = table.concat(out, " ") }
end
-- One event with everything that happens to it, as steps to do in their order: { when, what }.
local function happens(net, todo, among, k, official, by)
	local day = math.floor(now(net) / DAY) + 1 + (k * 3) % 7
	local key, start = (official and "o" or "m") .. day .. ":" .. by.guid .. ":" .. (30000 + k * 37), day * DAY + 73800
	todo[#todo + 1] = { k, function() put(net, by, "E:" .. key, form(official, start)) end }
	local signed = {}
	for i = 1, official and math.min(30, among) or 5 do
		local c, said = net.clients[(i * 7 + k * 3) % among + 1], nil
		while signed[c] do c = net.clients[c.index % among + 1] end
		signed[c] = true
		todo[#todo + 1] = { k + rand(300) / 100, function() said = sign(net, c, key, start) end }
		if i % 4 == 0 then todo[#todo + 1] = { k + 3.5 + rand(300) / 100, function() sign(net, c, key, start, said) end } end
	end
	if k % 3 ~= 0 then todo[#todo + 1] = { k + 4, function() put(net, by, "E:" .. key, form(official, start)) end } end
	for v = 1, 2 do todo[#todo + 1] = { k + 5 + v, function() put(net, by, "L:" .. key, lineup(net, among, k, official)) end } end
end
-- The events of a week (SPEC-30 §6.4): 4 official ones with 30 sign-ups, 10 runs with 5; one sign-up in four is changed, 9 events are
-- changed, 28 line-ups are saved. Only the first `among` clients write.
local round = 0
local function week(net, among, gap)
	local todo = {}
	for n = 1, 14 do
		round = round + 1
		local official = n <= 4
		happens(net, todo, among, n, official, net.clients[official and ({ 1, 11, among > 20 and 21 or 11 })[n % 3 + 1] or (round * 7) % among + 1])
	end
	table.sort(todo, function(a, b) return a[1] < b[1] end)
	for _, one in ipairs(todo) do one[2]() net:advance(gap, 1) end
end
local function sum(net) local n = 0 for _, v in pairs(net.perClient) do n = n + v end return n / 1024 end
local function held(c)   -- the records, whatever their versions
	local n, seen = 0, {}
	for _, rev in pairs(c.node.ledger.revs) do if rev.s == SET and not seen[rev.i] then n, seen[rev.i] = n + 1, true end end
	return n
end

-- A guild in which ten were away for a week: before they left there had been a week of events too, as in every guild that uses them.
local function away(opts)
	local n = opts.clients or 40
	local net = guild(n, opts.seed)
	if opts.before ~= false then
		week(net, n, 4)
		truthy(net:settle(3600))
		net.epoch = net.epoch + 5 * DAY
	end
	for i = n - (opts.away or AWAY) + 1, n do net.clients[i]:Logout() end
	net:advance(30)
	sizes = {}
	if opts.events ~= false then week(net, n - (opts.away or AWAY), 8) end
	for i = 1, opts.other or 0 do truthy(net.clients[i].node:Write("accounts", net.clients[i].guid, { token = "T" .. i, chars = { { guid = net.clients[i].guid } }, ri = "hc", n = 2 })) net:advance(8, 1) end
	truthy(net:settle(3600))
	net.epoch = net.epoch + 7 * DAY
	net:advance(300, 1)
	return net, n
end

local function login(opts)
	local net, n = away(opts)
	local all, most, slowest, sender = 0, 0, 0, 0
	for i = n - AWAY + 1, n do
		net:reset()
		net.clients[i]:Login()
		local took, who, why = net:settle(2400)
		truthy(took, ("not in step: client %s, %s"):format(tostring(who), tostring(why)))
		eq(held(net.clients[i]), held(net.clients[1]), "it has every record")
		all, most, slowest = all + sum(net), math.max(most, sum(net)), math.max(slowest, took)
		for _, v in pairs(net.perClient) do sender = math.max(sender, v / 1024) end
		net:advance(120, 1)
	end
	log(("one login after a week, %d clients, seed %d%s%s%s: %.1f KB on average for the whole guild, %.1f the dearest of ten; one client sent at most %.1f; in step after %.0f s; %d records of events here"):format(
		n, opts.seed, opts.before == false and ", no events before" or "", opts.events == false and ", no events that week" or "", opts.other and (", and %d other changes"):format(opts.other) or "", all / AWAY, most, sender, slowest, held(net.clients[1])))
	return all / AWAY, most
end

-- Everybody who was away comes within some minutes, as in T30.
local function together(opts)
	local half = (opts.clients or 40) / 2
	local net, n = away{ clients = opts.clients, seed = opts.seed, away = half, before = opts.before, events = opts.events }
	net:reset()
	local from = net.t
	for i = n - half + 1, n do net.clients[i]:Login() net:advance(2.5, 0.5) end
	local took = net:settle(2400)
	truthy(took)
	local each = sum(net) / half
	net:advance(math.max(0, 45 * 60 - (net.t - from)), 1)
	local average, busiest = net:rates()
	log(("%d logins together after a week, %d clients, seed %d: %.1f KB each, in step %.0f s after the last; over 45 minutes %.0f B/min for each client, %.0f the busiest"):format(half, n, opts.seed, each, took, average, busiest))
	return each, average, busiest
end

-- An evening of 45 minutes as the one of Tests/test_engine_traffic.lua (somebody logs in or out or writes something every 30 seconds), in which an official event
-- is published, forty people sign up within ten minutes, ten change their answer, and the line-up is saved three times.
local function evening(opts)
	local n = opts.clients or 40
	local net = guild(n, opts.seed)
	week(net, n, 4)
	truthy(net:settle(3600))
	for i = 2, n, 2 do net.clients[i]:Logout() end
	net:advance(30)
	net:reset()
	sizes = {}
	local day = math.floor(now(net) / DAY) + 3
	local key, start = "o" .. day .. ":" .. net.clients[1].guid .. ":77", day * DAY + 73800
	local said, waiting, changes, saves, worst, ten = {}, {}, 0, 0, 0, {}
	for i = 1, n do waiting[i] = i end
	for step = 1, 90 do
		if opts.events ~= false and step == 2 then put(net, net.clients[1], "E:" .. key, form(true, start)) end
		for i = 2, n do
			local c, r = net.clients[i], Net.random()
			if c.online then
				if r < .04 then c:Logout()
				elseif r < .08 then truthy(c.node:Write("accounts", c.guid, { token = "T" .. i, chars = { { guid = c.guid } }, ri = "hc", n = step })) end
			elseif r < .06 then c:Login() end
		end
		if opts.events ~= false then
			for _ = 1, step > 2 and step <= 22 and 2 or 0 do      -- whoever is not here now logs in to answer
				local i = table.remove(waiting, 1)
				local c = i and net.clients[i]
				if c then if not c.online then c:Login() end said[i] = sign(net, c, key, start) end
			end
			if step > 24 and changes < 10 and step % 4 == 0 then
				changes = changes + 1
				local c = net.clients[changes * 3 + 1]
				if c.online then sign(net, c, key, start, said[c.index]) end
			end
			if step % 25 == 5 and saves < 3 then saves = saves + 1 put(net, net.clients[1], "L:" .. key, lineup(net, n, step, true)) end
		end
		net:advance(30)
		ten[step] = sum(net)
		if step > 20 then worst = math.max(worst, ten[step] - ten[step - 20]) end
	end
	local average, busiest = net:rates()
	truthy(net:settle(2400))
	log(("an evening, %d clients, seed %d%s: %.0f B/min for each client, %.0f the busiest; the worst ten minutes %.0f"):format(n, opts.seed, opts.events == false and ", no new event" or "", average, busiest, worst * 1024 / 10 / net:Online()))
	return average, busiest
end

local function seeds(fn, opts)
	local out = {}
	for seed = 1, opts.seeds or 5 do
		opts.seed = seed
		for k, v in ipairs({ fn(opts) }) do out[k] = (out[k] or 0) + v / (opts.seeds or 5) end
	end
	return out[1], out[2], out[3]
end
local function within(value, limit, what) truthy(value <= limit, ("%s: %.1f, the limit is %d"):format(what, value, limit)) end

describe("the traffic of the guild events", function()
	it("one login after a week away: at most 60 KB for the whole guild (ENG-N4a)", function()
		local average = seeds(login, {})
		log(("five seeds: %.1f KB"):format(average))
		for kind, s in pairs(sizes) do log(("%s: %d written in a week, %.0f bytes on average, %d the longest"):format(kind, s.n, s.sum / s.n, s.most)) end
		within(average, LIMITS.login, "one login after a week")
	end)

	it("twenty logins together after a week: at most 10 KB each (ENG-N4), and each client inside its limits", function()
		local each, average, busiest = seeds(together, {})
		log(("five seeds: %.1f KB for each login, %.0f B/min, %.0f the busiest"):format(each, average, busiest))
		within(each, LIMITS.together, "each login") within(average, LIMITS.average, "each client") within(busiest, LIMITS.busiest, "the busiest")
	end)

	it("an evening in which forty people sign up: at most 500 B/min for each client, 2,048 for the busiest (ENG-N3)", function()
		local average, busiest = seeds(evening, {})
		log(("five seeds: %.0f B/min, %.0f the busiest"):format(average, busiest))
		within(average, LIMITS.average, "each client") within(busiest, LIMITS.busiest, "the busiest")
	end)

	if T.long then
		it("one login, with thirty other changes in the week", function() within((seeds(login, { other = 30 })), LIMITS.login, "with other changes") end)
		for what, more in pairs({ ["80 clients online"] = {}, ["80 clients online, the first week of events"] = { before = false }, ["80 clients online, thirty other changes"] = { other = 30 } }) do
			it("one login, " .. what .. ": at most 80 KB", function()
				more.clients = 80
				within((seeds(login, more)), loginLimit(80), what)
			end)
		end
	end
end)

-- The most that is alive at the same time (SPEC-30 §6.4): about 530 records, 38 events with 38 line-ups and 454 sign-ups, of 80 members.
describe("the memory of the guild events", function()
	local WRITERS, EVENTS, EACH = 80, 38, 12
	local engine                                            -- MB
	local function KB() collectgarbage() collectgarbage() return collectgarbage("count") end
	local function deep(t)
		if type(t) ~= "table" then return t end
		local out = {}
		for k, v in pairs(t) do out[k] = deep(v) end
		return out
	end
	-- What each of them has written: { [client] = { { id, body } } }, as put() asks for it.
	local function written(net)
		local by, all = {}, 0
		local real = put
		put = function(_, c, id, body) by[c.index] = by[c.index] or {} table.insert(by[c.index], { id, body }) all = all + 1 end
		for k = 1, EVENTS do
			local official, c = k % 7 < 2, net.clients[k % 4 * 10 + 1]
			if not official then c = net.clients[(k * 7) % WRITERS + 1] end
			local day = math.floor(now(net) / DAY) - 9 + k % 20
			local key, start = (official and "o" or "m") .. day .. ":" .. c.guid .. ":" .. (30000 + k * 37), day * DAY + 73800
			put(net, c, "E:" .. key, form(official, start)) put(net, c, "L:" .. key, lineup(net, WRITERS, k, official))
			for i = 1, official and 28 or 6 do sign(net, net.clients[(i * 7 + k * 3) % WRITERS + 1], key, start) end
		end
		put = real
		return by, all
	end

	it("in the engine, with the lists that say who wrote what", function()
		-- One client that took it all; its authors wrote on computers that are gone, so that no text is shared with them.
		local function weight(events)
			sizes, rng = {}, 5
			local net = Net.new{ clients = WRITERS + 1, officers = { 1, 11, 21, 31 }, seed = 3, server = 5813 }
			local keeper = net.clients[WRITERS + 1]
			keeper.facade = ENDS
			keeper:Login()
			local by, all = {}, 0
			if events then by, all = written(net) end
			for i = 1, WRITERS do
				local c = net.clients[i]
				c.facade = ENDS
				c:Login()
				truthy(c.node:Write("accounts", c.guid, { token = "T" .. i }))
				for _, one in ipairs(by[i] or {}) do put(net, c, one[1], one[2]) end
				c.node.sealAt = net.t
				net:advance(1)
				keeper.node.authority:Heard(c.keys.writer, c.keys.pk, c.guid)
				for _, open in pairs(c.node.ledger.seals[c.keys.writer]) do for _, seal in ipairs(open) do eq((keeper.node.gate:List(deep(seal), c.keys.pk, c.name)), "taken") end end
				for _, rev in pairs(c.node.ledger.revs) do if rev.w == c.keys.writer then eq((keeper.node.gate:Revision(deep(rev), c.name)), "taken") end end
				c:Logout()
				c.g = {}
			end
			eq(held(keeper), all)
			local before = KB()
			keeper:Logout(true)
			keeper.g, keeper.jobs = {}, {}
			return before - KB(), all
		end
		-- The first guild that a process builds and drops gives back 512 KB that are not its own (CI, Linux: 833 KB for the guild without events the
		-- first time and 321 KB each time after, in a whole part of the suite as alone; it made "full minus none" negative, -0.09 MB). One is built and thrown away.
		weight(false)
		local none = weight(false)
		local full, n = weight(true)
		engine = (full - none) / 1024
		log(("the engine's data of one client: %.2f MB for %d records of events"):format(engine, n))
		truthy(n > 500 and engine > 0.1, "it is measured")
		within(engine, LIMITS.memory, "the engine alone")
	end)

	describe("in the modules", function()
		before_boot(function(M)
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
			local members = {}
			for i = 1, 100 do members[i] = { name = "Member" .. i, rank = 3, guid = ("Player-5813-%08X"):format(0xA000 + i), level = 60, class = "MAGE", online = i % 5 == 0 } end
			M.guild.Set{ name = "Accord", myRank = 3, members = members }
		end)
		it("the records as the pages read them, and the places of every event", function()
			A().Store:RosterChanged()
			sizes, rng = {}, 5
			local net = Net.new{ clients = WRITERS, officers = { 1, 11, 21, 31 }, seed = 3, server = 5813 }
			net.epoch = GetServerTime()
			local by, n = written(net)
			local all, before = A().Store:Records(SET), KB()
			for i, list in pairs(by) do
				for k, one in ipairs(list) do
					local rec = deep(one[2])
					rec.id, rec.author, rec.rev, rec.time = one[1] .. "", net.clients[i].guid, 1, GetServerTime() - k
					all[rec.id] = rec
				end
			end
			local records, at, standing, places = KB(), Mock.RealClock(), {}, 0
			for _, x in ipairs(GE():Events()) do
				local st = GE():Standing(x.key)
				standing[#standing + 1], places = st, places + #st.places + #st.reserve
			end
			local ms = (Mock.RealClock() - at) * 1000
			eq(#standing, EVENTS) truthy(places > 300, places)
			local after = KB()
			log(("%d records shown: %.2f MB, the places of %d events: %.2f MB, worked out in %.0f ms on this computer; with the engine %.2f MB"):format(
				n, (records - before) / 1024, #standing, (after - records) / 1024, ms, (engine or 0) + (after - before) / 1024))
			within((engine or 0) + (after - before) / 1024, LIMITS.memory, "all of it")
			notNil(standing[1])
		end)
	end)
end)
