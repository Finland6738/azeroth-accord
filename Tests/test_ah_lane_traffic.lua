-- The traffic of the lane (M35.5; SPEC-32 §10.3, ENG-N12): guilds with 40 and 80 members online, five seeds each. Everybody presses
-- *Get it* within thirty seconds; the members press one after the other; a network that loses packets; and a login after a week with the
-- claims of a guild that scans every day, through the real engine. The figures that are logged are those of SPEC-32 §10.3.
-- One seed: python -X utf8 Tests/run_tests.py test_ah_lane_traffic "seed 3"   (the filter is a part of the name)
local AhNet = include("ah_net.lua")
local HOUR, KB = 150000, 1024
local function phase(c) return c.Lane:State().phase end
local function part(e) return e.kind == "P" end
local function onGuild(e) return e.kind == "P" and e.dist == "GUILD" end
local function percentile(list, p) table.sort(list) return list[math.max(1, math.ceil(#list * p))] end

local function within(net)
	local w = net:worst()
	truthy(w.hour <= HOUR, "bytes an hour " .. w.hour) truthy(w.whisper <= 2, "whispers " .. w.whisper) truthy(w.guild <= 1, "GUILD " .. w.guild)
	return w
end
local function everybody(net, claim)
	local n, want = 0, net.clients[1]:Board("neutral")
	for _, c in ipairs(net.clients) do
		local board, scan = c:Board("neutral")
		if board and scan.hash == claim.hash then eq(board, want) n = n + 1 end
	end
	return n
end

describe("the lane in a guild", function()
	for seed = 1, 5 do
		for _, online in ipairs({ 40, 80 }) do
			it(("seed %d, %d online: everybody asks within thirty seconds"):format(seed, online), function()
				local net = AhNet.new{ clients = online, seed = seed, loss = 0.01 }
				for _, c in ipairs(net.clients) do c:Login(true) end
				local claim = net.clients[1]:Scan("neutral", 9000)
				local total, clicked, took = net.clients[1].Lane.Parts(claim.bytes), {}, {}
				for i = 2, online do clicked[i] = net.t + 1 + net.random() * 29 end
				local from = net.t
				net:untilTrue(function()
					local open = 0
					for i = 2, online do
						local c = net.clients[i]
						if clicked[i] and clicked[i] <= net.t then truthy(c.Lane:Get("neutral")) took[i], clicked[i] = net.t, nil end
						if clicked[i] or c.Lane:State().phase ~= "saved" then open = open + 1 elseif took[i] and not c.done then c.done = net.t - took[i] end
					end
					return open == 0
				end, 640)
				local w, times = within(net), {}
				for i = 2, online do if net.clients[i].done then times[#times + 1] = net.clients[i].done end end
				local n, bytes = net:sum()
				log(("seed %d, %d online: %d of %d have it, half in %.0f s, the last in %.0f s; %d packets, %.0f KB in all (%.1f boards: %d parts on GUILD, %d by whisper); the most of one client %.0f KB"):format(
					seed, online, everybody(net, claim), online, percentile(times, 0.5) or -1, percentile(times, 1) or -1, n, bytes / KB, net:sum(part) / total,
					(net:sum(onGuild)), net:sum(part) - net:sum(onGuild), w.hour / KB))
				eq(everybody(net, claim), online)
				truthy(net:sum(part) <= 5 * total, "said once, not to each")
				truthy(net.t - from <= 640)
			end)

			it(("seed %d, %d online: one after the other during an hour, five in a hundred lost"):format(seed, online), function()
				local net = AhNet.new{ clients = online, seed = 100 + seed, loss = 0.05 }
				for _, c in ipairs(net.clients) do c:Login(true) end
				local claim = net.clients[1]:Scan("neutral", 9000)
				local clicks, tries, gaveUp = {}, 0, 0
				for i = 2, online do clicks[i] = net.t + net.random() * 3300 end
				local till = net.t + 4200
				net:untilTrue(function()
					for i = 2, online do
						local c = net.clients[i]
						if clicks[i] and clicks[i] <= net.t then
							local ok = c.Lane:Get("neutral")
							if ok then tries, clicks[i], c.at = tries + 1, nil, net.t end
						elseif c.at and phase(c) ~= "saved" and (phase(c) == "nobody" or phase(c) == "incomplete") then
							gaveUp, c.at, clicks[i] = gaveUp + 1, nil, net.t + 90          -- the player presses again
						elseif c.at and phase(c) == "saved" and not c.done then c.done = net.t - c.at end
					end
					return net.t >= till
				end, 4300)
				local w, times = within(net), {}
				for i = 2, online do if net.clients[i].done then times[#times + 1] = net.clients[i].done end end
				local n, bytes = net:sum()
				log(("seed %d, %d online, spread: %d of %d have it, half in %.0f s, the last in %.0f s, given up %d times; %.0f KB in all, %.0f KB a member; the most of one client %.0f KB in an hour"):format(
					seed, online, everybody(net, claim), online, percentile(times, 0.5) or -1, percentile(times, 1) or -1, gaveUp, bytes / KB, bytes / KB / online, w.hour / KB))
				eq(everybody(net, claim), online)
			end)
		end
	end
end)

-- The claims are made by Share.lua and go through the real engine; five members scanned the three houses while three were away.
describe("a login after a week", function()
	local HOUSES, AWAY, DAY = { "neutral", "alliance", "horde" }, 3, 86400
	local function engineKB(net) local n = 0 for _, v in pairs(net.eng.perClient) do n = n + v end return n / KB end
	for seed = 1, 5 do
		for _, online in ipairs({ 40, 80 }) do
			it(("login, seed %d, %d online: the claims come with the sync, a board only when it is asked for"):format(seed, online), function()
				local net = AhNet.new{ clients = online, seed = seed, loss = 0.01, engine = true }
				for _, c in ipairs(net.clients) do c:Login(true) end
				net:advance(60, 1)
				for i, c in ipairs(net.eng.clients) do truthy(c.node:Write("accounts", c.guid, { token = "T" .. i, chars = { { guid = c.guid } } })) end
				truthy(net:settle(3600), "everybody knows everybody")
				for i = online - AWAY + 1, online do net.clients[i]:Logout() end
				net:advance(30, 1)
				local newest = {}
				for k = 1, 5 do
					for _, house in ipairs(HOUSES) do newest[house] = net.clients[k * 5 + 2]:Scan(house, 2800) net:advance(5, 1) end
				end
				truthy(net:settle(3600))
				net.epoch, net.eng.epoch = net.epoch + 7 * DAY, net.eng.epoch + 7 * DAY
				net:advance(300, 1)
				local all, most, slowest, lane = 0, 0, 0, 0
				for i = online - AWAY + 1, online do
					local c = net.clients[i]
					net.eng:reset() net:clear()
					c:Login()
					local took = net:settle(2400)
					truthy(took)
					eq(#net.log, 0, "the lane is silent at a login")
					all, most, slowest = all + engineKB(net), math.max(most, engineKB(net)), math.max(slowest, took)
					for _, house in ipairs(HOUSES) do eq(c.AH.Share:Newest(house).hash, newest[house].hash, house) end
					truthy(c.Lane:Get("neutral"))
					truthy(net:untilTrue(function() return phase(c) == "saved" end, 400, 1))
					lane = math.max(lane, select(2, net:sum()) / KB)
				end
				within(net)
				log(("login, seed %d, %d online: %.1f KB for the whole guild (the dearest of %d: %.1f), in step after %.0f s; the lane 0; then one board, asked for by hand: %.1f KB"):format(
					seed, online, all / AWAY, AWAY, most, slowest, lane))
				truthy(most <= 60) truthy(most + lane <= 60, "with a board too")
			end)
		end
	end
end)
