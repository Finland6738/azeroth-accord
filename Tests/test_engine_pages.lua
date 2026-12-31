-- A client asks only for the sets of the pages that its player opens (M39, ADR 0062, SPEC-29 §9.3.1).
local Net = include("engine_net.lua")
local function E() return AzerothAccord.Engine end

local rng = 1
local function rand(n) rng = rng * 16807 % 2147483647 return rng % n + 1 end
-- Text that deflates to about 60%, as the records of the owner's file do.
local function text(n) local t = {} for i = 1, n do t[i] = i % 3 == 0 and "a" or string.char(35 + rand(80)) end return table.concat(t) end

-- What a member and an officer have on the shelf `page`: set, how many, bytes (the sizes of the owner's file, SPEC-29 annex A).
local MEMBER = { { "contacts", 1, 90 }, { "recipes", 3, 250 }, { "coplay", 3, 400 }, { "bank", 2, 1500 }, { "addons", 1, 2000 }, { "avail", 1, 80 }, { "quests", 1, 1800 }, { "gstats", 1, 120 } }
local OFFICER = { { "handbook", 8, 200 }, { "likes", 5, 120 }, { "builds", 4, 300 }, { "buildkit", 6, 900 } }
local PAGES = { { "contacts", "coplay", "likes" }, { "recipes", "recipecat", "cdown" }, { "bank" }, { "quests" }, { "avail" }, { "handbook" }, { "addons", "addonpins" }, { "builds", "buildkit" } }

local function idOf(c, set, k) return (set == "handbook" or set == "likes" or set == "builds" or set == "buildkit") and set .. c.index .. ":" .. k or c.guid .. ":" .. k end

-- A guild in which everybody holds all the lists, the officers and one member in four all the contents, the others only their own.
local function guild(opts)
	rng = opts.seed * 7 + 1
	local net = Net.new{ clients = opts.clients, officers = opts.officers, loss = 0.01, seed = opts.seed }
	for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
	net:advance(60)
	for i, c in ipairs(net.clients) do
		for _, kind in ipairs(MEMBER) do for k = 1, kind[2] do truthy(c.node:Write(kind[1], idOf(c, kind[1], k), { n = 0, x = text(kind[3]) })) end end
		for _, kind in ipairs(net.officers[i] and OFFICER or {}) do for k = 1, kind[2] do truthy(c.node:Write(kind[1], idOf(c, kind[1], k), { n = 0, x = text(kind[3]) })) end end
	end
	truthy(net:settle(7200), "everybody has everything")
	for i, c in ipairs(net.clients) do
		c:Logout()
		if not net.officers[i] and i % 4 ~= 0 then
			for leaf, rev in pairs(c.g.revs) do if E().Sets.Get(rev.s).shelf == "page" and rev.a ~= c.guid then c.g.revs[leaf] = nil end end
		end
		c.opened = {}
	end
	net:advance(5)
	return net
end

-- Is everything here that is on this page and that somebody online has?
local function whole(net, c, sets)
	local want = {}
	for _, s in ipairs(sets) do want[s] = true end
	for writer, shelves in pairs(c.node.ledger.seals) do
		for _, e in ipairs(shelves[2] and c.node.ledger:Missing(writer, 2) or {}) do
			if want[e.s] then for _, other in ipairs(net.clients) do if other.online and other.node.ledger.revs[e.l] then return false end end end
		end
	end
	return true
end

-- 30 minutes in which somebody comes or goes; everybody who comes opens one page after half a minute. `today`: it brings everything, as
-- before M39.
local function day(opts)
	local net = guild(opts)
	for i = 1, opts.clients, 2 do net.clients[i]:Login() end
	net:advance(120)
	net:reset()
	local pages, late, opened = {}, {}, 0
	for round = 1, 60 do
		for i, c in ipairs(net.clients) do
			local r = Net.random()
			if c.online and r < .03 then c:Logout() c.opened, late[i] = {}, nil
			elseif not c.online and r < .04 then c:Login() late[i] = { at = net.t + 30, sets = PAGES[Net.pick(#PAGES)] }
			elseif c.online and r > .98 then
				local kind = MEMBER[Net.pick(#MEMBER)]
				truthy(c.node:Write(kind[1], idOf(c, kind[1], 1), { n = round, x = text(kind[3]) }))
			end
			local p = late[i]
			if p and not p.open and net.t >= p.at then
				p.open, p.at, opened = true, net.t, opened + 1
				c.opened = { all = opts.today }
				for _, s in ipairs(p.sets) do c.opened[s] = true end
				c.node:Want(2)
			elseif p and p.open and not p.done and whole(net, c, p.sets) then p.done = true pages[#pages + 1] = net.t - p.at end
		end
		net:advance(30)
	end
	local average, busiest = net:rates()
	table.sort(pages)
	local sum = 0
	for _, v in pairs(net.sent) do if type(v) == "number" then sum = sum + v end end
	sum = sum - (net.sent.n or 0)
	log(("%s, seed %d: %.0f B/min on average, %.0f the busiest, %.0f KB in all, %.0f by whisper; %d pages opened, %d whole, half in %s s, 90%% in %s s"):format(opts.today and "today" or "pages on request",
		opts.seed, average, busiest, sum / 1024, (net.sent.WHISPER or 0) / 1024, opened, #pages, tostring(pages[math.ceil(#pages / 2)]), tostring(pages[math.ceil(#pages * .9)])))
	return average, busiest
end

local char = string.char
local function key(c) return c.keys.writer .. char(2) end
-- `n` records of one set, signed, and everybody who is online has them.
local function written(net, c, set, n)
	for k = 1, n do truthy(c.node:Write(set, idOf(c, set, k), { n = k, x = text(60) })) end
	c.node.sealAt = net.t
	net:advance(1)
end
local function forget(c, keep)   -- the lists stay, of the others' contents only those that `keep` says
	for leaf, rev in pairs(c.g.revs) do if E().Sets.Get(rev.s).shelf == "page" and rev.a ~= c.guid and not keep(rev) then c.g.revs[leaf] = nil end end
end

local function count(c, set) local n = 0 for _, rev in pairs(c.node.ledger.revs) do if rev.s == set then n = n + 1 end end return n end

describe("a client with a part of a list", function()
	it("does not answer a question for all of it, also when it does not want what it lacks", function()
		local net = Net.new{ clients = 3, officers = {}, seed = 4 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local a, b, c = net.clients[1], net.clients[2], net.clients[3]
		written(net, a, "wish", 70)
		truthy(net:settle(3600))
		b:Logout()
		local n = 0
		forget(b, function() n = n + 1 return n <= 10 end)
		b.opened = {}                                            -- no page was opened there: it does not know that something is missing
		b:Login()
		local e = b.node.exchanges.GUILD
		local Ask = E().Exchange.Item(E().Gossip.Short(a.keys.writer), 2, (b.node.gossip.GUILD:Line(a.keys.writer, 2)), true, E().Exchange.ALL, "")
		e:OnWant(Ask, c.name)
		isNil(e.offers[key(a)], "who has 10 of 70 keeps silent, or its claim would silence who has them all")
		c.node.exchanges.GUILD:OnWant(Ask, b.name)
		eq(c.node.exchanges.GUILD.offers[key(a)].all, true, "who has them all answers")
	end)

	it("goes through its list once in some seconds, however many ask for all of it", function()
		local net = Net.new{ clients = 2, officers = {}, seed = 5 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local a, c = net.clients[1], net.clients[2]
		written(net, a, "wish", 70)
		truthy(net:settle(3600))
		net:advance(60)
		local e, ledger, n = c.node.exchanges.GUILD, c.node.ledger, 0
		local Missing = ledger.Missing
		ledger.Missing = function(self, writer, shelf, limit, ...) if limit == 1 then n = n + 1 end return Missing(self, writer, shelf, limit, ...) end
		local want = E().Exchange.Item(E().Gossip.Short(a.keys.writer), 2, (c.node.gossip.GUILD:Line(a.keys.writer, 2)), true, E().Exchange.ALL, "")
		for i = 1, 20 do e:OnWant(want, "Asker" .. i) end
		eq(n, 1) eq(e.offers[key(a)].all, true)
	end)

	it("answers it the third time: a client from before M39 asks for all of a page for ever, and nobody may have it", function()
		local net = Net.new{ clients = 4, officers = {}, seed = 6 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local a, b, c, old = net.clients[1], net.clients[2], net.clients[3], net.clients[4]
		written(net, a, "wish", 50) written(net, a, "quests", 50)
		truthy(net:settle(3600))
		for _, x in ipairs({ a, b, c, old }) do x:Logout() end
		forget(b, function(rev) return rev.s == "wish" end)
		forget(c, function(rev) return rev.s == "quests" end)
		forget(old, function() return false end)
		b.opened, c.opened = { wish = true }, { quests = true }
		old.opened = { all = true }                              -- it wants every set: so it asks for all of the list
		for _, x in ipairs({ b, c, old }) do x:Login() end
		local all
		for _ = 1, 360 do net:advance(10) if count(old, "wish") == 50 and count(old, "quests") == 50 then all = true break end end
		truthy(all, count(old, "wish") .. " wishes and " .. count(old, "quests") .. " quests of 50 and 50")
	end)
end)

describe("a page that is opened", function()
	-- Three members with records of three sets; the last client knows the lists and has none of the contents.
	local function scene(seed, officers)
		local net = Net.new{ clients = 4, officers = officers or {}, seed = seed }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		for i = 1, 3 do for _, set in ipairs({ "wish", "recipes", "bank" }) do written(net, net.clients[i], set, 6) end end
		truthy(net:settle(3600))
		local late = net.clients[4]
		late:Logout()
		forget(late, function() return false end)
		late.opened = {}
		late:Login()
		net:advance(400)
		return net, late
	end

	it("asks for its sets only, and the next page for its own", function()
		local net, late = scene(11)
		eq(count(late, "wish") + count(late, "recipes") + count(late, "bank"), 0, "no page, no contents")
		late.opened.recipes = true
		late.node:Want(2)
		net:advance(300)
		eq(count(late, "recipes"), 18) eq(count(late, "wish"), 0) eq(count(late, "bank"), 0)
		late.opened.wish = true
		late.node:Want(2)
		net:advance(300)
		eq(count(late, "wish"), 18) eq(count(late, "bank"), 0)
	end)

	it("a member's card asks for that member only", function()
		local net, late = scene(12)
		local one = net.clients[2].keys.writer
		late.opened.wish = { [one] = true }
		late.node:Want(2, { [one] = true })
		net:advance(300)
		eq(count(late, "wish"), 6) eq(count(late, "recipes"), 0)
		for _, rev in pairs(late.node.ledger.revs) do if rev.s == "wish" then eq(rev.w, one) end end
	end)

	it("what is written while one is here still comes, of every page", function()
		local net, late = scene(13)
		written(net, net.clients[1], "bank", 1)
		net:advance(300)
		eq(count(late, "bank"), 1)
	end)

	it("an officer's client keeps all the pages, some contents a minute, without opening one", function()
		local net = Net.new{ clients = 4, officers = { 4 }, seed = 14 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		for i = 1, 3 do written(net, net.clients[i], "wish", 40) end
		truthy(net:settle(3600))
		local officer = net.clients[4]
		officer:Logout()
		forget(officer, function() return false end)
		officer.opened = {}
		officer:Login()
		local before = 0
		for _ = 1, 30 do
			net:advance(60)
			local n = count(officer, "wish")
			truthy(n - before <= 2 * E().Exchange.SLOW[1], "in a minute: " .. (n - before))   -- one question may be answered with the next one's
			before = n
		end
		eq(before, 120)
	end)

	it("an officer's client goes round a short list too: of 40 nobody has the newest 30", function()
		local net = Net.new{ clients = 3, officers = { 3 }, seed = 16 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local a, b, officer = net.clients[1], net.clients[2], net.clients[3]
		written(net, a, "wish", 40)
		truthy(net:settle(3600))
		for _, x in ipairs({ a, b, officer }) do x:Logout() end
		forget(officer, function() return false end)
		officer.opened = {}
		officer:Login()
		local list, has = officer.node.ledger:Missing(a.keys.writer, 2), {}   -- in the order in which it asks
		eq(#list, 40)
		for i = 31, 40 do has[list[i].l] = true end
		for leaf, rev in pairs(b.g.revs) do if rev.s == "wish" and not has[leaf] then b.g.revs[leaf] = nil end end
		b.opened = {}
		b:Login()
		net:advance(3600, 1)
		eq(count(officer, "wish"), 10)
	end)

	it("names that nobody can give do not hide those that somebody has", function()
		local net = Net.new{ clients = 3, officers = {}, seed = 15 }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local a, b, late = net.clients[1], net.clients[2], net.clients[3]
		written(net, a, "wish", 150) written(net, a, "bank", 3)
		truthy(net:settle(3600))
		for _, x in ipairs({ a, b, late }) do x:Logout() end
		-- `b` has the 20 that the late one would name last
		local leaves, has = {}, {}
		for leaf, rev in pairs(late.g.revs) do if rev.s == "wish" then leaves[#leaves + 1] = leaf end end
		table.sort(leaves)
		for i = #leaves - 19, #leaves do has[leaves[i]] = true end
		for leaf, rev in pairs(b.g.revs) do if rev.s == "wish" and not has[leaf] or rev.s == "bank" then b.g.revs[leaf] = nil end end
		forget(late, function() return false end)
		b.opened, late.opened = { wish = true }, { wish = true }
		b:Login() late:Login()
		net:advance(3600, 1)
		eq(count(late, "wish"), 20)
	end)
end)

describe("the guild's profile and its choice of the catalogue (the owner, 2026-12-31)", function()
	-- The Guild Master has written them, with the logo and `n` pages of the handbook; client 3 holds none of it and opens no page.
	local function scene(seed, officers, n)
		local net = Net.new{ clients = 3, officers = officers, seed = seed }
		for _, c in ipairs(net.clients) do c.opened = { all = true } c:Login() end
		net:advance(60)
		local boss, late = net.clients[1], net.clients[3]
		written(net, boss, "gprofile", 1) written(net, boss, "gcat", 1) written(net, boss, "glogo", 1)
		net:advance(10)
		written(net, boss, "handbook", n)
		truthy(net:settle(3600))
		for _, c in ipairs(net.clients) do c:Logout() end
		forget(late, function() return false end)
		late.opened = {}
		return net, boss, late
	end

	it("come to every client without a page; the logo does not", function()
		local net, boss, late = scene(17, { 1 }, 5)
		boss:Login() late:Login()
		eq(late.node.paged(), false, "it is no opened page: the lists of the shelf do not hurry for it")
		net:advance(400)
		eq(count(late, "gprofile"), 1) eq(count(late, "gcat"), 1)
		eq(count(late, "glogo"), 0) eq(count(late, "handbook"), 0)
	end)

	it("an officer's client names them before the rest that it keeps", function()
		local net, boss, late = scene(18, { 1, 3 }, 40)
		late:Login()
		local _, kept = E().Exchange.Part.missing(late.node.exchanges.GUILD, boss.keys.writer, 2)
		eq(#kept, 43)
		local first = { [kept[1].s] = true, [kept[2].s] = true }
		truthy(first.gprofile and first.gcat, "older than the handbook, and first all the same")
	end)

	it("and does not wait for them: nobody has the profile, the handbook comes", function()
		local net, _, late = scene(19, { 1, 3 }, 40)
		local other = net.clients[2]
		forget(other, function(rev) return rev.s == "handbook" end)
		other.opened = {}
		other:Login() late:Login()                               -- the Guild Master stays away
		net:advance(3600, 1)
		eq(count(late, "handbook"), 40) eq(count(late, "gprofile"), 0)
	end)
end)

describe("the traffic of a day with pages on request", function()
	it("30 clients that come and go, one page each (before M39: 8,240 B/min with this seed)", function()
		local average = day{ clients = 30, officers = { 1, 11, 21 }, seed = 1 }
		truthy(average < 5000, average .. " B/min")
	end)
end)
