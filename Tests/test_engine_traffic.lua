-- The traffic of the new sync engine (M29.6; SPEC-29 §9.5, SPEC-09 §2): the 50 clients of test_sync_sim.lua, the same scenario, on
-- the real code of Engine/. 45 minutes in which somebody logs in or out, writes or enters a lockdown every 30 seconds; then
-- everybody logs in within two minutes; then 25 minutes at rest. 1% of the deliveries lost, one packet a second for each prefix.
--
--   first day   no key was ever seen: announcements and confirmations too. It happens once in the life of a guild
--   any day     the keys are known, half the guild is online
--
-- One seed always; five seeds, and records of ordinary size, with --long. A guild of 20 in 20 minutes, with five seeds and all the
-- kinds of day, always: it is short, and one seed alone says little. It does not take the place of the long ones.
local Net = include("engine_net.lua")

local LIMITS = { churn = 500, busiest = 2048, login = 10, steady = 100, settle = 25 * 60 }

local function run(opts)
	local N = opts.clients or 50
	local officers = {}
	for i = 1, N, 10 do officers[#officers + 1] = i end
	local net = Net.new{ clients = N, officers = officers, loss = 0.01, latency = { 0.05, 0.5 }, seed = opts.seed }
	local rand, writes, lock = Net.random, {}, {}
	local function write(c)
		local n = (writes[c.index] or 0) + 1
		writes[c.index] = n
		local more = opts.ordinary and {} or nil
		for k = 1, opts.ordinary and 6 or 0 do more[k] = { n = "Name" .. c.index .. k, l = 60 + (n + k) % 20, c = "WARRIOR", z = math.floor(rand() * 1e6) } end
		truthy(c.node:Write("accounts", c.guid, { token = "T" .. c.index, chars = { { guid = c.guid } }, ri = "hc", n = n, more = more }))
		truthy(c.node:Write("contacts", c.guid, { battleTag = c.name .. "#" .. c.index, n = n }))
	end
	if opts.first then
		for i = 1, N, 2 do net.clients[i]:Login() write(net.clients[i]) end
	else
		for i = 1, N do net.clients[i]:Login() write(net.clients[i]) end
		net:advance(60)
		truthy(net:settle(3600), "everybody knows everybody")
		for i = 2, N, 2 do net.clients[i]:Logout() end
		net:advance(30)
		net:reset()
	end
	for _ = 1, opts.rounds or 90 do
		for i = 1, N do
			local c, r = net.clients[i], rand()
			if c.online then
				if r < .04 then c:Logout()
				elseif r < .08 then write(c)
				elseif r < .10 and not lock[i] then c.held, lock[i] = true, net.t + 60 + 240 * rand() end
			elseif r < .06 then
				c:Login()
				if not writes[i] then write(c) end
			end
			if lock[i] and net.t >= lock[i] then c.held, lock[i] = false, nil end
		end
		net:advance(30)
	end
	local out = {}
	out.churn, out.busiest = net:rates()
	local types = {}
	for kind, v in pairs(net.byType) do types[#types + 1] = ("%s %d/%d KB"):format(kind, v.n, v.bytes / 1024) end
	table.sort(types)

	net:reset()
	local logins = 0
	for i = 1, N do
		local c = net.clients[i]
		c.held = false
		if not c.online then
			logins = logins + 1
			c:Login()
			if not writes[i] then write(c) end
			net:advance(2.5)
		end
	end
	local took, who, why = net:settle(2400)
	truthy(took, ("not in step after the mass login: client %s, %s"):format(tostring(who), tostring(why)))
	local sum = 0
	for _, v in pairs(net.perClient) do sum = sum + v end
	out.login, out.settle = sum / math.max(1, logins) / 1024, took
	for i = 1, N do
		for j = 1, N do eq((net.clients[i]:Body("accounts", net.clients[j].guid) or {}).n, writes[j], i .. " has the newest of " .. j) end
	end
	net:reset()
	net:advance(1500, 1)
	out.steady = net:rates()
	log(("%d clients, %s, seed %d%s: churn %.0f B/min on average, %.0f the busiest; mass login in step after %.0f s, %.1f KB per login; at rest %.1f B/min; %s"):format(
		N, opts.first and "first day" or "any day", opts.seed, opts.ordinary and ", ordinary records" or "", out.churn, out.busiest, out.settle, out.login, out.steady,
		table.concat(types, ", ")))
	return out
end

local function within(out, churn)
	for what, limit in pairs(LIMITS) do
		if what == "churn" then limit = churn or limit end
		truthy(out[what] <= limit, ("%s: %.0f, the limit is %.0f"):format(what, out[what], limit))
	end
end

describe("50 clients on the new engine (SPEC-09 §2)", function()
	it("an ordinary day is inside the limits", function() within(run{ seed = 1 }) end)
	if T.long then
		for seed = 1, 5 do
			it("the first day of a guild, seed " .. seed, function() within(run{ seed = seed, first = true }) end)
			it("ordinary records, seed " .. seed, function() within(run{ seed = seed, ordinary = true }) end)
			if seed > 1 then it("an ordinary day, seed " .. seed, function() within(run{ seed = seed }) end) end
		end
	end
end)

describe("20 clients on the new engine, five seeds", function()
	for _, day in ipairs({ { "any day" }, { "any day, ordinary records", ordinary = true }, { "the first day of a guild", first = true } }) do
		it(day[1] .. ": the average of the seeds is inside the limits", function()
			local sum = {}
			for seed = 1, 5 do
				for what, v in pairs(run{ clients = 20, rounds = 40, seed = seed, ordinary = day.ordinary, first = day.first }) do sum[what] = (sum[what] or 0) + v / 5 end
			end
			log(("%s, 20 clients, five seeds: churn %.0f B/min on average, %.0f the busiest, %.1f KB per login, in step after %.0f s, at rest %.1f B/min"):format(
				day[1], sum.churn, sum.busiest, sum.login, sum.settle, sum.steady))
			within(sum)
		end)
	end
end)

-- ENG-N5: a change reaches everybody online. A delivery is one change at one client; 1% of the packets lost, as in the scenario above.
local function reach(seed)
	local N, net = 30, nil
	net = Net.new{ clients = N, officers = { 1, 11, 21 }, loss = 0.01, latency = { 0.05, 0.5 }, seed = seed }
	for i = 1, N do net.clients[i]:Login() end
	net:advance(60)
	for i = 1, N do truthy(net.clients[i].node:Write("accounts", net.clients[i].guid, { n = 0 })) end
	truthy(net:settle(3600))
	net:advance(1800, 1)
	local open, took = {}, {}
	local function look()
		for k = #open, 1, -1 do
			local w = open[k]
			for i = 1, N do
				if not w.got[i] and (net.clients[i]:Body("accounts", w.guid) or {}).n == w.n then w.got[i], w.left = true, w.left - 1 took[#took + 1] = net.t - w.at end
			end
			if w.left == 0 then table.remove(open, k) end
		end
	end
	for k = 1, 40 do
		local c = net.clients[k % N + 1]
		truthy(c.node:Write("accounts", c.guid, { n = k, text = ("x"):rep(120) .. k }))
		open[#open + 1] = { guid = c.guid, n = k, at = net.t, got = {}, left = N }
		for _ = 1, 60 do net:advance(1) look() end
	end
	for _ = 1, 1800 do if #open == 0 then break end net:advance(1) look() end
	eq(#open, 0, "every change is everywhere")
	return took
end

describe("a change on the new engine (ENG-N5)", function()
	it("99% of the deliveries within three minutes, with 1% of the packets lost", function()
		local all = {}
		for seed = 1, 3 do for _, t in ipairs(reach(seed)) do all[#all + 1] = t end end
		table.sort(all)
		local late = 0
		for _, t in ipairs(all) do if t > 180 then late = late + 1 end end
		log(("%d deliveries: half in %.0f s, 99%% in %.0f s, 99.9%% in %.0f s, the last in %.0f s; %.2f%% later than three minutes"):format(#all, all[math.ceil(#all / 2)],
			all[math.ceil(#all * 0.99)], all[math.ceil(#all * 0.999)], all[#all], late / #all * 100))
		truthy(all[math.ceil(#all * 0.99)] <= 180)
	end)
end)
