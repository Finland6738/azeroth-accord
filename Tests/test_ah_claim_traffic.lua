-- What the claims of the auction scans cost (M35.4; SPEC-32 §7.2, the budget of docs/roadmap/M35-auction-house.md): one login after a week
-- in which five members scanned costs the guild 2.5 KB more at most than the same login without claims, and stays under 60 KB (ENG-N4a).
-- The engine's own code and 40 clients (Tests/lib/engine_net.lua), 1% of the packets lost, GUIDs as long as real ones, claims that
-- Data/AuctionHouse/Share.lua accepts. One login is noisy (who answers twice, what is lost): each seed is the average of ten players who
-- come back one after the other, and the limit is on the average of the seeds. One test for each seed, so that the seeds can run side
-- by side (run_tests.py "seed 3"); the average of all is a test of its own, that makes what no other one made. The log says the numbers.
-- Two states of the week, with all three houses of each scanner: "taken back", as the module leaves it (who sees a newer scan takes the own
-- older claim back, so three claims are left), which has the limit of 2.5 KB; and "all fifteen left", when every scanner logged out before
-- that. The second one measures 2.6 KB, over the 2.5 of the plan (SPEC-10 Q423): KEPT only guards that it does not grow.
local Net = include("engine_net.lua")
local function A() return AzerothAccord end
local function SH() return AzerothAccord.AH.Share end
local SET, N, AWAY, DAY = "ahscan", 40, 10, 86400
local HOUSES = { "neutral", "alliance", "horde" }
local SEEDS = 5
local LIMIT, KEPT = 2.5, 3   -- KB
local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local rng = 5
local function rand(n) rng = rng * 16807 % 2147483647 return 1 + rng % n end
local function now(net) return math.floor(net.epoch + net.t) end
local sizes
local function claim(net, c, house)
	local hash = {}
	for i = 1, 12 do local k = rand(64) hash[i] = LETTERS:sub(k, k) end
	local id, rows = c.guid .. ":" .. house, 20000 + rand(60000)
	local body = { c = SH().Write({ at = now(net) - 5, n = 2500, rows = rows, bytes = 25000 + rand(9000), hash = table.concat(hash) }) }
	eq(SH().ValidRecord({ id = id, author = c.guid, rev = 1, time = now(net), c = body.c }), true, "a real claim")
	sizes.n, sizes.sum = sizes.n + 1, sizes.sum + #A().Engine.Revision.Canonical(body)
	truthy(c.node:Write(SET, id, body))
end
local ENDS = { Changed = function() end, Ends = function(_, set, _, body) local c = set == SET and SH().Read(body.c) return c and math.floor(c.at / DAY) + 14 or nil end }
local function sum(net) local n = 0 for _, v in pairs(net.perClient) do n = n + v end return n / 1024 end
local function shown(c, houses)      -- the claims that count
	local n = 0
	for h = 1, houses do for k = 1, 5 do if c:Body(SET, c.net.clients[k * 5 + 2].guid .. ":" .. HOUSES[h]) then n = n + 1 end end end
	return n
end

local function guild(seed)
	sizes, rng = { n = 0, sum = 0 }, seed * 7919 + 5
	local net = Net.new{ clients = N, officers = { 1, 11, 21 }, loss = 0.01, latency = { 0.05, 0.5 }, seed = seed, server = 5813 }
	for i = 1, N do net.clients[i].facade = ENDS net.clients[i]:Login() end
	net:advance(60, 1)
	for i = 1, N do truthy(net.clients[i].node:Write("accounts", net.clients[i].guid, { token = "T" .. i, chars = { { guid = net.clients[i].guid } } })) end
	truthy(net:settle(3600), "everybody knows everybody")
	return net
end

-- KB for the whole guild of a login after a week, the average of ten. `houses`: how many each of the five scanned while they were away.
local function login(seed, houses, retire)
	local net = guild(seed)
	for i = N - AWAY + 1, N do net.clients[i]:Logout() end
	net:advance(30, 1)
	for h = 1, houses do
		for k = 1, 5 do
			claim(net, net.clients[k * 5 + 2], HOUSES[h])
			net:advance(8, 1)
			if retire and k > 1 then      -- who scanned before sees it and takes the own one back (Share:Retire)
				local old = net.clients[k * 5 - 3]
				net:advance(180, 1)
				truthy(old.node:Write(SET, old.guid .. ":" .. HOUSES[h], nil, true))
				net:advance(8, 1)
			end
		end
	end
	truthy(net:settle(3600))
	net.epoch = net.epoch + 7 * DAY
	net:advance(300, 1)
	local all, most, slowest = 0, 0, 0
	for i = N - AWAY + 1, N do
		net:reset()
		net.clients[i]:Login()
		local took = net:settle(2400)
		truthy(took)
		eq(shown(net.clients[i], houses), retire and houses or 5 * houses, "it has every claim, and none that was taken back")
		all, most, slowest = all + sum(net), math.max(most, sum(net)), math.max(slowest, took)
		net:advance(120, 1)
	end
	return all / AWAY, most, slowest
end

local done = {}
local function seedOf(seed)
	local r = done[seed]
	if not r then
		r = {}
		r.none = login(seed, 0)
		r.one = login(seed, 1)
		r.three, r.most, r.slowest = login(seed, 3)
		r.back = login(seed, 3, true)
		done[seed] = r
	end
	return r
end

describe("a login after a week with five scanners", function()
	for seed = 1, SEEDS do
		it("seed " .. seed .. ": every claim arrives, under 60 KB", function()
			local r = seedOf(seed)
			log(("seed %d: %.2f KB without claims; one house each %+.2f, all three %+.2f taken back, %+.2f all fifteen left; %.1f the dearest of ten, in step after %.0f s; %.0f bytes a claim"):format(
				seed, r.none, r.one - r.none, r.back - r.none, r.three - r.none, r.most, r.slowest, sizes.sum / sizes.n))
			truthy(r.most <= 60)
		end)
	end

	it("on average 2.5 KB more at most, with all three houses of each", function()
		local one, back, three = 0, 0, 0
		for seed = 1, SEEDS do
			local r = seedOf(seed)
			one, back, three = one + (r.one - r.none) / SEEDS, back + (r.back - r.none) / SEEDS, three + (r.three - r.none) / SEEDS
		end
		log(("%d seeds: %+.2f KB with one house each; all three: %+.2f KB taken back, %+.2f KB all fifteen left"):format(SEEDS, one, back, three))
		truthy(one <= LIMIT, "one house") truthy(back <= LIMIT, ("%.2f KB more, the limit is 2.5"):format(back))
		truthy(three <= KEPT, ("all left: %.2f KB more"):format(three))
	end)
end)

describe("the traffic of a scan", function()
	it("one more scan, known to forty clients", function()
		local net = guild(9)
		net:advance(600, 1)
		net:reset() net:advance(300, 1)
		local rest = sum(net)
		net:reset()
		for k = 1, 5 do claim(net, net.clients[k * 7], "neutral") net:advance(60, 1) end
		truthy(net:settle(600))
		log(("a new claim: %.2f KB for the whole guild (%.2f KB in the same five minutes without)"):format((sum(net) - rest) / 5, rest))
		truthy((sum(net) - rest) / 5 <= 5)
	end)
end)
