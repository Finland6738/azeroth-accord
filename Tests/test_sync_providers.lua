-- Choice of provider and service limits (M25.6; SPEC-28 §7 SYN-40…SYN-44): the silence of a provider moves a request on
-- after 15 s, three providers then growing waits, any record of the group ends it; a client serves at most SERVE_MAX
-- requests at a time, the one that needs most (not the one from the highest rank) first; in the simulator no client
-- serves more than twice the average.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function M() return AzerothAccord.Manifest end
local function Tr() return AzerothAccord.Transport end
local function Sy() return AzerothAccord.Sync end
local function Ex() return AzerothAccord.Executor end
local function Codec() return AzerothAccord.Codec end

local BOB, ANN, MAL = "Player-1-00000B0B", "Player-1-00000A2A", "Player-1-00000BAD"
local OFF, OFF2 = "Player-1-000000FF", "Player-1-000000FE"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Bob", rank = 3, guid = BOB }, { name = "Ann", rank = 3, guid = ANN }, { name = "Mallory", rank = 3, guid = MAL },
		{ name = "Officer", rank = 1, guid = OFF }, { name = "Second", rank = 1, guid = OFF2 },
	} }
end

local function text(t, fields) return assert(Codec():Encode(t, fields)) end
local function arrive(t, fields, sender, dist)
	local ok, why = Tr():OnReceive(text(t, fields), dist or "WHISPER", sender)
	Ex():Flush()
	return ok, why
end

local function contact(author, tag, t)
	return { id = author, author = author, rev = 1, time = t or (GetServerTime() - 600), battleTag = tag or "Tag#1" }
end
local function recipe(author, skill)
	return { id = author .. ":" .. skill, author = author, char = author, skillLine = skill, rev = 1,
		time = GetServerTime() - 3600, rank = 300, maxRank = 300, name = "Skill" .. skill, ids = { 2329, 2330 } }
end
local function rowOf(set, author, recs)
	local leaves, t = {}, 0
	for i, r in ipairs(recs) do
		leaves[i] = M().Leaf(set, r)
		if r.time > t then t = r.time end
	end
	return { a = author, s = set, n = #recs, t = t, f = M().Combine(set, author, leaves) }
end

local function entry(key, d, t)
	local function be(n, bytes)
		local out = {}
		for i = bytes, 1, -1 do out[i] = string.char(n % 256) n = math.floor(n / 256) end
		return table.concat(out)
	end
	return be(key, 4) .. be(d, 3) .. be(t, 4)
end

-- What the player's client sent, decoded: a list of { t, dist, target, msg }.
local function sent()
	local out = {}
	for _, e in ipairs(Mock.chat.SentWithPrefix(Codec().PREFIX)) do
		local msg = Codec():Decode(e.message)
		if msg then out[#out + 1] = { t = msg.t, dist = e.chatType, target = e.target, msg = msg } end
	end
	return out
end
local function reqs()
	local out = {}
	for _, e in ipairs(sent()) do if e.t == "REQ" then out[#out + 1] = e end end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("a provider that says nothing (SYN-42)", function()
	before_boot(function() guild() end)

	-- Bob's group is held, at one version, by four peers; a vouched row of Bob's lets the members be asked too
	local function setup()
		local key, t = Sy().KeyOf(BOB), GetServerTime() - 100
		Mock.Advance(6)
		arrive("MANIFEST", { r = { rowOf("contacts", BOB, { contact(BOB, "Bob#1", t) }) } }, "Bob", "WHISPER")
		for _, name in ipairs({ "Ann", "Mallory", "Officer", "Second" }) do arrive("HELLO", { s = entry(key, 77, t) }, name, "GUILD") end
		Mock.chat.sent = {}
		Mock.Advance(6)
		return key, t
	end

	it("15 seconds without a word: the next provider, three in all, then a growing wait, then another round", function()
		local key = setup()
		local asked, r = {}, reqs()
		eq(#r, 1, "one provider")
		asked[r[1].target] = true
		-- not before the 15 seconds
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE - 3)
		eq(#reqs(), 0, "still waiting")
		Mock.Advance(6)
		r = reqs()
		eq(#r, 1, "the next provider")
		truthy(not asked[r[1].target], "another peer than the first")
		asked[r[1].target] = true
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE + 6)
		r = reqs()
		eq(#r, 1, "and a third one")
		truthy(not asked[r[1].target], "a peer not asked yet")
		eq(Sy().state.stats.silences, 2)
		-- the third is silent too: the round is over, the group waits
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE + 1)
		eq(Sy().state.stats.silences, 3)
		eq(Sy().state.stats.tooManyTries, 1)
		Mock.Advance(Sy().REQ_BACKOFF[1] - 20)
		eq(#reqs(), 0, "nothing during the wait")
		-- the wait ends: a new round, with the first wait doubled the next time
		Mock.Advance(26)
		eq(#reqs(), 1, "a new round after the wait")
		eq(Sy().state.stats.backoffs, 1)
		eq(Sy().state.tries[key].rounds, 1)
		local firstWait, secondWait = Sy().REQ_BACKOFF[1], Sy().REQ_BACKOFF[2]
		truthy(secondWait > firstWait, "the waits grow")
	end)

	it("records of the group from anybody end the search and the wait", function()
		local key, t = setup()
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE + 6)   -- the first one is silent: the second is asked
		eq(#reqs(), 1)
		-- the author's own records arrive (any sender would do for the group's key)
		arrive("REC", { s = "contacts", r = { contact(BOB, "Bob#1", t) } }, "Bob", "WHISPER")
		isNil(Sy().state.tries[key], "no tries kept")
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE * 4 + Sy().REQ_BACKOFF[2])
		eq(#reqs(), 0, "nobody is asked any more")
	end)

	it("a provider that is heard from (any record) is not silent", function()
		local key = setup()
		local first = reqs()[1].target
		local guidOf = { Bob = BOB, Ann = ANN, Mallory = MAL, Officer = OFF, Second = OFF2 }
		Mock.chat.sent = {}
		Mock.Advance(5)
		-- the provider sends records of its own group meanwhile (a long answer: the one asked for comes later)
		arrive("REC", { s = "contacts", r = { contact(guidOf[first], "Own#1") } }, first, "WHISPER")
		Mock.Advance(Sy().REQ_SILENCE + 1)
		eq(Sy().state.stats.silences, 0, "no silence counted")
		eq(#reqs(), 0, "nobody else asked")
		isNil(Sy().state.tries[key])
	end)

	it("a NACK of a provider already given up does not count against the one asked now", function()
		local key = setup()
		local first = reqs()[1].target
		Mock.chat.sent = {}
		Mock.Advance(Sy().REQ_SILENCE + 6)
		local second = reqs()[1].target
		truthy(first ~= second)
		local before = Sy().state.tries[key].n
		arrive("NACK", { a = { key } }, first, "WHISPER")   -- late
		eq(Sy().state.tries[key].n, before, "not counted")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("requests served at the same time (SYN-43, SYN-44)", function()
	before_boot(function() guild() end)

	local G1a, G1b, G3, G6 = MAL, OFF, ANN, BOB

	-- this client holds four groups of 1, 1, 3 and 6 records
	local function hold()
		arrive("REC", { s = "contacts", r = { contact(MAL, "Mal#1") } }, "Mallory", "WHISPER")
		arrive("REC", { s = "contacts", r = { contact(OFF, "Off#1") } }, "Officer", "WHISPER")
		local ann = { contact(ANN, "Ann#1") }
		for i = 1, 2 do ann[#ann + 1] = recipe(ANN, 100 + i) end
		arrive("REC", { s = "contacts", r = { ann[1] } }, "Ann", "WHISPER")
		arrive("REC", { s = "recipes", r = { ann[2], ann[3] } }, "Ann", "WHISPER")
		local bob = { contact(BOB, "Bob#1") }
		arrive("REC", { s = "contacts", r = { bob[1] } }, "Bob", "WHISPER")
		local list = {}
		for i = 1, 5 do list[i] = recipe(BOB, 200 + i) end
		arrive("REC", { s = "recipes", r = list }, "Bob", "WHISPER")
		Mock.Advance(10)
	end

	local function ask(name, who)
		return arrive("REQ", { s = "*", a = { Sy().KeyOf(who) }, h = { -1 } }, name, "WHISPER")
	end

	-- the authors of the REC messages on GUILD sent since, in order
	local function answered()
		local out = {}
		for _, e in ipairs(sent()) do
			if e.t == "REC" and e.dist == "GUILD" and e.msg.s ~= Sy().HI_SET and e.msg.r and e.msg.r[1] then
				if out[#out] ~= e.msg.r[1].author then out[#out + 1] = e.msg.r[1].author end   -- a group may take several messages
			end
		end
		return out
	end
	local function nacksTo(name)
		local n = 0
		for _, e in ipairs(sent()) do if e.t == "NACK" and e.target == name then n = n + 1 end end
		return n
	end

	it("answers the first requests and makes the others wait for a place; the one that needs most goes first", function()
		hold()
		Sy().SERVE_MAX = 1
		Mock.chat.sent = {}
		ask("Ann", G1a)        -- takes the only place
		ask("Second", G3)      -- needs 3: waits
		ask("Officer", G6)     -- needs 6, from an officer; the rank does not matter, the need does: waits too
		ask("Mallory", G1b)    -- needs 1: waits
		Mock.Advance(0.5)
		eq(Sy():Serving(), 1)
		deepEq(answered(), { MAL }, "only the first is answered now")
		eq(Sy().state.stats.serveQueued, 3)
		Mock.Advance(2)
		-- the place is free: the biggest need is served first, whoever asked
		local got = answered()
		eq(got[2], BOB, "the request that needs most, not the first nor the officer's by rank")
		Mock.Advance(12)
		got = answered()
		eq(got[3], ANN, "then the next biggest")
		eq(got[4], OFF, "and the smallest last, after waiting for its place")
		eq(#got, 4)
		eq(nacksTo("Mallory"), 0, "it waited less than SERVE_WAIT")
		Sy().SERVE_MAX = 2
	end)

	it("a full waiting list: the request that needs more takes the place of the one that needs least; one that needs less is answered NACK", function()
		hold()
		Sy().SERVE_MAX, Sy().SERVE_WAIT_MAX = 1, 1
		Mock.chat.sent = {}
		ask("Ann", G1a)        -- takes the place
		ask("Second", G3)      -- waits
		ask("Officer", G6)     -- needs more: takes its place in the list, "Second" is answered NACK
		Mock.Advance(0.5)
		eq(nacksTo("Second"), 1)
		eq(Sy().state.stats.serveEvicted, 1)
		ask("Mallory", G1b)    -- needs less than the one waiting: NACK at once
		Mock.Advance(0.5)
		eq(nacksTo("Mallory"), 1)
		Mock.Advance(2)
		eq(answered()[2], BOB)
		Sy().SERVE_MAX, Sy().SERVE_WAIT_MAX = 2, 3
	end)

	it("a request that waits longer than SERVE_WAIT is answered NACK", function()
		hold()
		Sy().SERVE_MAX, Sy().SERVE_WAIT = 1, 1
		Mock.chat.sent = {}
		ask("Ann", G6)         -- takes the place for the time of its messages
		ask("Second", G1a)
		Mock.Advance(1.4)
		eq(nacksTo("Second"), 1, "its asker goes to the next provider")
		eq(Sy().state.stats.serveFull, 1)
		Sy().SERVE_MAX, Sy().SERVE_WAIT = 2, 8
	end)

	it("the same asker does not take a second place, and a place is free again when its answer is sent", function()
		hold()
		Sy().SERVE_MAX = 1
		Mock.chat.sent = {}
		ask("Ann", G1a)
		arrive("REQ", { s = "*", a = { Sy().KeyOf(G1b), Sy().KeyOf(G3) }, h = { -1, -1 } }, "Ann", "WHISPER")   -- the same asker
		eq(Sy().state.stats.serveQueued, 0, "the asker has its place already")
		Mock.Advance(5)
		eq(Sy():Serving(), 0, "the places are free after the short answers")
		Mock.chat.sent = {}
		ask("Mallory", G6)
		Mock.Advance(1)
		eq(#answered(), 1, "a new request is answered at once")
		Sy().SERVE_MAX = 2
	end)

	it("a request for one set (a view that needs it now) is not held back", function()
		hold()
		Sy().SERVE_MAX = 1
		ask("Ann", G6)
		Mock.chat.sent = {}
		arrive("REQ", { s = "contacts", a = { Sy().KeyOf(BOB) } }, "Mallory", "WHISPER")
		Mock.Advance(1)
		local n = 0
		for _, e in ipairs(sent()) do if e.t == "REC" and e.target == "Mallory" then n = n + 1 end end
		eq(n, 1, "answered at once by WHISPER")
		Sy().SERVE_MAX = 2
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator: a guild of old members and newcomers who log in together.
local CLIENTS, NEW = 12, { 9, 10, 11, 12 }
local SEEDS = { 3, 11 }

local function run(seed, away)
	local sim = Sim.new{ clients = CLIENTS, officers = { 1, 2, 3 }, latency = { 0.05, 0.3 }, seed = seed, manifest = true, offline = NEW }
	sim:setStep(2)
	local isNew = {}
	for _, i in ipairs(NEW) do isNew[i] = true end
	for i = 1, CLIENTS do
		if not isNew[i] then
			local c = sim:client(i)
			truthy(c:addon().Store:Put("accounts", c:guid(), { token = "T" .. i, chars = { { guid = c:guid() } } }))
			truthy(c:addon().Store:Put("contacts", c:guid(), { battleTag = c.name .. "#" .. i }))
			for k = 1, 4 do
				truthy(c:addon().Store:Put("recipes", c:guid() .. ":" .. (100 + k), { char = c:guid(), skillLine = 100 + k, rank = 300, maxRank = 300,
					name = "Skill" .. k, ids = { 2329, 2330 } }))
			end
		end
	end
	sim:advance(14 * 60)   -- everybody old is aligned and has announced its rows
	for _, i in ipairs(away) do sim:client(i):logout() end
	sim:advance(30)
	sim:resetStats()
	local base = {}
	for i = 1, CLIENTS do
		local c = sim:client(i)
		if c.online then base[i] = { c:addon().Sync.state.stats.reqServed, c:addon().Sync.state.stats.nacksSent } end
	end
	for _, i in ipairs(NEW) do sim:client(i):login() end
	sim:advance(12 * 60)
	local served, nacks, total, n, maxServed, maxIndex = {}, 0, 0, 0, 0, 0
	for i = 1, CLIENTS do
		local c = sim:client(i)
		if c.online and base[i] then
			local s = c:addon().Sync.state.stats
			served[i] = s.reqServed - base[i][1]
			nacks = nacks + (s.nacksSent - base[i][2])
			total, n = total + served[i], n + 1
			if served[i] > maxServed then maxServed, maxIndex = served[i], i end
		end
	end
	-- what each newcomer holds of everything there is
	local missing = 0
	for _, i in ipairs(NEW) do
		for j = 1, CLIENTS do
			if not isNew[j] and not sim:client(i):addon().Store:Get("contacts", Sim.guidOf(j)) then missing = missing + 1 end
		end
	end
	return { served = served, total = total, avg = n > 0 and total / n or 0, max = maxServed, maxIndex = maxIndex, nacks = nacks,
		missing = missing, providers = n }
end

describe("in the simulator (SPEC-28 §7: no client serves more than twice the average)", function()
	it("with the authors online, the load is spread among the authors", function()
		for _, seed in ipairs(SEEDS) do
			local r = run(seed, {})
			local list = {}
			for i = 1, CLIENTS do if r.served[i] then list[#list + 1] = i .. "=" .. r.served[i] end end
			T.log(("seed %d, all online: %d requests served by %d clients, average %.1f, most %d (client %d), NACK %d, newcomers missing %d; %s")
				:format(seed, r.total, r.providers, r.avg, r.max, r.maxIndex, r.nacks, r.missing, table.concat(list, " ")))
			truthy(r.max <= 2 * r.avg, ("seed %d: client %d served %d, the average is %.1f"):format(seed, r.maxIndex, r.max, r.avg))
		end
	end)

	it("with half of the authors gone, officers and members who hold their groups serve", function()
		for _, seed in ipairs(SEEDS) do
			local r = run(seed, { 4, 5, 6, 7 })
			local list = {}
			for i = 1, CLIENTS do if r.served[i] then list[#list + 1] = i .. "=" .. r.served[i] end end
			T.log(("seed %d, four authors gone: %d requests served by %d clients, average %.1f, most %d (client %d), NACK %d, newcomers missing %d; %s")
				:format(seed, r.total, r.providers, r.avg, r.max, r.maxIndex, r.nacks, r.missing, table.concat(list, " ")))
			truthy(r.max <= 2 * r.avg, ("seed %d: client %d served %d, the average is %.1f"):format(seed, r.maxIndex, r.max, r.avg))
		end
	end)
end)
