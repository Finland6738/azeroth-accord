-- The claims of the auction scans between whole clients on the new engine (M35.4; SPEC-32 §7.2, §8, §9; AH-05 to AH-07, AH-13): real scans
-- of several members, the newest one everywhere, the older one taken back, a forged author, an author who leaves, a scan of another
-- realm, and the clients of an older version or with the switch off.
local SET = "ahscan"
local HOUSES = { "alliance", "neutral", "horde" }

local function guild(opts)
	local prepare = opts.prepare
	opts.setup = function(M, i, c)
		M.useEngine, M.features = true, { econ = true, auctionhouse = true }
		if prepare then prepare(M, i, c) end
	end
	opts.latency, opts.accounts, opts.loss = opts.latency or { 0.05, 0.5 }, true, 0.01
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(120)
	return sim
end
local function a(sim, i) return sim:client(i):addon() end
local function SH(sim, i) return a(sim, i).AH.Share end
-- The player of client i scans the house, `n` items in it.
local function scan(sim, i, faction, n)
	local M = sim:client(i).Mock
	local rows = {}
	for k = 1, n or 30 do rows[k] = { 1000 + k * 3, 1 + k % 5, 100 + (k * 37 + i) % 900, k % 60, 1 } end
	M.auction.rows = rows
	M.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001", faction = faction })
	M.auction.Open()
	truthy(a(sim, i).Prices:Scan())
	sim:advance(10)
	M.auction.Close()
	eq(a(sim, i).AH.Scan:State().phase, "done")
end
local function all(sim, house, by, why, skip)
	for i = 1, sim:count() do
		if sim:client(i).online and i ~= skip then
			local c = SH(sim, i):Newest(house)
			eq(c and c.by, by and sim:client(by):guid(), ("%s, client %d"):format(why or "", i))
		end
	end
end
local function login(sim, i)
	sim:client(i):login()
	sim:client(i).Mock.FastCrypto()
	sim:advance(120)
end
local function versions(sim, i)
	local n = 0
	for _, rev in pairs(a(sim, i).Engine.Live.state.node.ledger.revs) do if rev.s == SET then n = n + 1 end end
	return n
end
local function shown(sim, i)   -- the claims a client shows, without the deletions
	local n = 0
	for _, rec in pairs(a(sim, i).Store:Records(SET)) do if not rec.del then n = n + 1 end end
	return n
end

describe("the claims between clients", function()
	it("a scan is known to everybody within three minutes; the newest wins, also for who comes later; the older one is taken back", function()
		local sim = guild{ clients = 5, officers = { 1 }, offline = { 5 }, seed = 81 }
		scan(sim, 2, nil, 40)
		sim:advance(170)
		all(sim, "neutral", 2, "the first") all(sim, "horde", nil, "nobody scanned it")
		local mine, theirs = SH(sim, 2):Newest("neutral"), SH(sim, 4):Newest("neutral")
		eq(theirs.hash, mine.hash) eq(theirs.n, 40) eq(theirs.rows, 40) eq(theirs.at, mine.at) eq(theirs.name, sim:charName(2)) eq(theirs.own, false) eq(mine.own, true)
		scan(sim, 3) scan(sim, 4, "Horde", 7)
		sim:advance(170)
		all(sim, "neutral", 3, "the second") all(sim, "horde", 4, "the other house")
		sim:advance(400)
		for i = 1, 4 do eq(shown(sim, i), 2, "the older one of client 2 is gone, client " .. i) end
		login(sim, 5)
		all(sim, "neutral", 3, "a newcomer") all(sim, "horde", 4, "a newcomer")
		-- nobody scanned after it: nothing more is written, whoever logs in again
		local n = versions(sim, 1)
		sim:client(2):logout() sim:client(3):logout()
		sim:advance(60)
		login(sim, 2) login(sim, 3)
		sim:advance(600)
		eq(versions(sim, 1), n) all(sim, "neutral", 3, "after the logins")
	end)

	it("two scans while the authors do not hear each other: the later one is the newest on every client", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 82 }
		sim:client(4):logout()
		sim:setLoss(1)
		scan(sim, 2) sim:advance(20) scan(sim, 3)
		sim:advance(20)
		eq(SH(sim, 2):Newest("neutral").own, true) eq(SH(sim, 3):Newest("neutral").own, true)
		sim:setLoss(0.01)
		login(sim, 4)
		sim:advance(600)
		all(sim, "neutral", 3, "the later one")
	end)

	it("a claim in another's name is shown by nobody", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 83 }
		scan(sim, 2)
		sim:advance(120)
		-- client 3 writes, with its own key, a later scan of client 2 and one of client 4
		local node, at = a(sim, 3).Engine.Live.state.node, sim:client(3).E.GetServerTime()
		for _, of in ipairs({ 2, 4 }) do
			local guid, author = sim:client(of):guid(), node.writer.host.author
			node.writer.host.author = function() return guid end
			truthy(node:Write(SET, guid .. ":neutral", { c = SH(sim, 3).Write({ at = at, n = 1, rows = 1, bytes = 9, hash = "AAAAAAAAAAAA" }) }))
			node.writer.host.author = author
			-- and one under its own name
			truthy(node:Write(SET, guid .. ":horde", { c = SH(sim, 3).Write({ at = at, n = 1, rows = 1, bytes = 9, hash = "AAAAAAAAAAAA" }) }))
		end
		sim:advance(300)
		all(sim, "neutral", 2, "the real one", 3) all(sim, "horde", nil, "none", 3)
		for _, i in ipairs({ 1, 2, 4 }) do ne(SH(sim, i):Newest("neutral").hash, "AAAAAAAAAAAA") eq(shown(sim, i), 1, "client " .. i) end
		-- the real author's next one is not held back
		scan(sim, 4)
		sim:advance(170)
		all(sim, "neutral", 4, "the real client 4", 3)
	end)

	it("an author who leaves the guild takes the claim away", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 84 }
		scan(sim, 2)
		sim:advance(120)
		all(sim, "neutral", 2, "here")
		sim:client(2):logout()
		for _, i in ipairs({ 1, 3, 4 }) do
			local c = sim:client(i)
			for k, m in ipairs(c.Mock.guild.members) do if m.name == sim:charName(2) then table.remove(c.Mock.guild.members, k) break end end
			c.Mock.Fire("GUILD_ROSTER_UPDATE") c:addon().Store:RosterChanged()
		end
		sim:advance(60)
		all(sim, "neutral", nil, "gone")
	end)

	it("a scan of another realm is never announced (AH-07)", function()
		-- client 2 plays on a connected realm: the guild is of the other one
		local sim = guild{ clients = 3, officers = { 1 }, seed = 85 }
		local N = a(sim, 2)
		local key = N.Compat.Player.RealmKey
		N.Compat.Player.RealmKey = function() return "OtherRealm" end
		scan(sim, 2)
		truthy(N.AH.Get("OtherRealm", "neutral", "mine"), "it is kept here")
		sim:advance(900)
		for i = 1, 3 do eq(versions(sim, i), 0, "client " .. i) end
		-- back at home, the same character scans and is heard; the scan of the other realm still is not
		N.Compat.Player.RealmKey = key
		scan(sim, 2, "Horde")
		sim:advance(170)
		all(sim, "horde", 2, "at home") all(sim, "neutral", nil, "not the other")
	end)
end)

describe("the clients that do not take part (AH-13; SPEC-29 §9.8)", function()
	-- A client of v1.0.0: the set has no line and no name, as Sets.Name says it for a number that it does not know.
	local function forget(c)
		local Sets = c:addon().Engine.Sets
		local name, code = Sets.Name, Sets.ByCode
		Sets.LIST[SET] = nil
		Sets.Name = function(n) if n == 54 then return 54 end return name(n) end
		Sets.ByCode = function(n) if n ~= 54 then return code(n) end end
	end
	local function off(M, i) if i == 4 then M.features.auctionhouse = false end end

	it("who does not know the set takes everything else, passes nothing wrong on, and has the claims after its update", function()
		local sim = guild{ clients = 5, officers = { 1 }, offline = { 5 }, seed = 86, prepare = off }
		forget(sim:client(4))
		scan(sim, 2)
		truthy(a(sim, 2).Store:Put("contacts", sim:client(2):guid(), { battleTag = "Two#1", account = "T2" }))
		sim:advance(180)
		eq((a(sim, 4).Store:Get("contacts", sim:client(2):guid()) or {}).battleTag, "Two#1", "everything else")
		eq(versions(sim, 4), 0) isNil(SH(sim, 4):Newest("neutral"))
		all(sim, "neutral", 2, "the newer ones", 4)
		login(sim, 5)
		all(sim, "neutral", 2, "a newcomer", 4)
		sim:client(4):logout()
		sim:client(4).Mock.world.features.auctionhouse = true
		login(sim, 4)
		sim:advance(180)
		all(sim, "neutral", 2, "after the update")
	end)

	it("who has the switch off writes, announces and shows nothing, refuses nothing for good, and has the claims when it is on", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 87, prepare = off }
		local M = sim:client(4).Mock
		M.auction.rows = { { 50, 1, 100 } }
		M.auction.Open()
		truthy(a(sim, 4).Prices:Scan())
		sim:advance(300)
		M.auction.Close()
		for i = 1, 4 do eq(versions(sim, i), 0, "client " .. i) end
		scan(sim, 2)
		sim:advance(180)
		isNil(SH(sim, 4):Newest("neutral")) eq(shown(sim, 4), 0)
		eq(a(sim, 4).Engine.Live.state.node.gate.nRefused, 0, "nothing is remembered as refused")
		sim:client(4):logout()
		sim:client(4).Mock.world.features.auctionhouse = true
		login(sim, 4)
		sim:advance(120)
		all(sim, "neutral", 2, "the switch is on")
	end)

	it("a whole guild with the switch off, as it is released: no byte of the set", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 88, prepare = function(M) M.features.auctionhouse = nil end }
		for i = 1, 3 do
			local M = sim:client(i).Mock
			M.auction.rows = { { 50, 1, 100 } }
			M.auction.Open()
			truthy(a(sim, i).Prices:Scan())
		end
		sim:advance(600)
		for i = 1, 3 do eq(a(sim, i).Features.auctionhouse, false) eq(versions(sim, i), 0, "client " .. i) for _, h in ipairs(HOUSES) do isNil(SH(sim, i):Newest(h)) end end
	end)
end)
