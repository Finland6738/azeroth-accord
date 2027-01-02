-- The new sync engine in whole addons (M30.1; Engine/Live.lua): the simulator's clients, each with the real game session, roster,
-- key, executor and Store. M25's sync is gone since M31.5.
local DEADMINES = 36
local function on(sim)
	for i = 1, sim:count() do
		local c = sim:client(i)
		if c.online then c.Mock.FastCrypto() end
	end
end
local function guild(n, officers, opts)
	opts = opts or {}
	opts.clients, opts.officers, opts.seed = n, officers, opts.seed or 5
	opts.latency, opts.loss = { 0.05, 0.5 }, opts.loss or 0
	opts.setup = function(M, _, c) M.features = opts.features or { groups = true, groupfinder = false } M.player.level = 20 if not c.sim.off then c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end end
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	on(sim)
	return sim
end
local function live(c) return c:addon().Engine.Live end
local function state(c) return live(c).state end
local function contacts(c, n) return c:addon().Store:Put("contacts", c:guid(), { account = "T" .. c.index, battleTag = "X#" .. n }) end

describe("the engine in whole addons", function()
	it("starts, makes a key from the readings, knows the guild and the roster", function()
		local sim = guild(2, { 1 })
		eq(live(sim:client(1)).Mode(), "on")
		sim:advance(180)
		for i = 1, 2 do
			local c = sim:client(i)
			local s = state(c)
			eq(s.session:State(), "confirmed", i)
			truthy(s.keys:Get(), "a key, client " .. i)
			truthy(s.node and s.node.writer, "a node that writes, client " .. i)
			for j = 1, 2 do eq(s.roster:Member(sim:client(j):guid()), j == 1 and "officer" or "member", "client " .. i .. " about " .. j) end
			truthy(#live(c).DebugLines() >= 4)
		end
	end)

	it("a record written through the Store reaches the others, and a page's set waits for its page", function()
		local sim = guild(4, { 1 }, { levels = true })                -- no page is open until one is, as in the game
		sim:advance(240)
		local a, b, late = sim:client(2), sim:client(3), sim:client(4)
		late:logout()
		local rec, why = a:addon().Store:Put("goals", "G:1", {})
		isNil(rec) truthy(why)
		truthy(a:addon().Store:Put("accounts", a:guid(), { token = "Tok", chars = { { guid = a:guid() } } }))
		local boss = sim:client(1)
		truthy(contacts(a, 1))
		sim:advance(180)
		eq((b:addon().Store:Get("accounts", a:guid()) or {}).token, "Tok")
		truthy(boss:addon().Store:Get("accounts", a:guid()))
		-- written while b is here: it comes at once, with no page (SPEC-29 §9.3.1). Who comes later gets a page's set with its page
		eq((b:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#1")
		late:login() late.Mock.FastCrypto()
		sim:advance(180)
		eq((late:addon().Store:Get("accounts", a:guid()) or {}).token, "Tok")
		isNil(late:addon().Store:Get("contacts", a:guid()), "before its page")
		truthy(live(late).Page({ "contacts" }))
		sim:advance(180)
		eq((late:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#1")
		-- nothing of today's sync was sent (the messages between players are not its)
		local other = {}
		for i = 1, 4 do for _, e in ipairs(sim:client(i).Mock.chat.sent) do if e.prefix ~= "AzAccord3" and e.prefix ~= "AzAccord3d" and b:addon().Transport.OLD_SYNC[e.message:match("%|(%u+)%|") or "HELLO"] then other[#other + 1] = e.chatType .. " " .. e.message:gsub("[^%w|]", ""):sub(1, 12) end end end
		deepEq(other, {})
	end)

	it("what is written in the first seconds, before anybody knows the writer's key, is shown to all of them", function()
		local sim = guild(5, { 2 })
		sim:advanceUntil(function() return state(sim:client(1)).node ~= nil and state(sim:client(1)).node.writer ~= nil end, 300)
		local a = sim:client(1)
		truthy(a:addon().Store:Put("accounts", a:guid(), { token = "Early", chars = { { guid = a:guid() } } }))
		sim:advance(240)
		for i = 2, 5 do eq((sim:client(i):addon().Store:Get("accounts", a:guid()) or {}).token, "Early", "client " .. i) end
	end)

	it("a group listing of today's finder goes out first hand, is heard, told to a newcomer who asks, and never saved by the engine", function()
		local sim = guild(4, { 1 })
		sim:advance(240)
		sim:client(4):logout()
		local a, b, late = sim:client(2), sim:client(3), sim:client(4)
		local spec = { kind = "dungeon", act = DEADMINES, need = { t = 1, h = 1, d = 2 }, min = 1, max = 60 }
		local listing, why = a:addon().Groups:Post(spec)
		truthy(listing, tostring(why))
		sim:advance(60)
		truthy(b:addon().Store:Get("groups", listing.id), "heard")
		sim:advance(a:addon().Groups.ASK_HANDLE)   -- one question of a player is answered in this time, and they asked at their first login
		late:login() late.Mock.FastCrypto()
		sim:advance(300)
		truthy(late:addon().Store:Get("groups", listing.id), "a newcomer")
		a:addon().Groups:Close(listing.id)
		sim:advance(60)
		falsy(b:addon().Groups:IsOpen(b:addon().Store:Get("groups", listing.id) or {}))
		for _, c in ipairs({ a, b }) do for _, rev in pairs(state(c).node.ledger.revs) do truthy(rev.s ~= "rally" and rev.s ~= "groups") end end
	end)

	it("who is accepted in a group hears it before the group closes, also when the whisper waits longer (GRP-07)", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		local listing = a:addon().Groups:Post({ kind = "dungeon", act = DEADMINES, need = { d = 1 }, size = 2, min = 1, max = 60 })
		sim:advance(10)
		local seen = {}
		b:addon().Bus:On("APPLICANTS_CHANGED", function(id) seen[#seen + 1] = b:addon().Groups:Mine(id).state end)
		truthy(b:addon().Groups:Apply(listing.id, "d"))
		sim:advance(5)
		a:addon().Transport:HoldWhispers(4)   -- after a loading screen whispers wait; GUILD does not
		truthy(a:addon().Groups:Accept(listing.id, a:addon().Groups:Applicants(listing.id)[1].name))
		sim:advance(20)
		eq(b:addon().Groups:Mine(listing.id).state, "accepted")
		for _, s in ipairs(seen) do ne(s, "closed") end
		eq(b:addon().Groups:Status(b:addon().Store:Get("groups", listing.id)), "full")
	end)

	it("a whisper of the engine to somebody who is not here leaves no line of the game in the chat", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		local Tr = a:addon().Transport
		local function line(name) return a.E.ERR_CHAT_PLAYER_NOT_FOUND_S:format(name) end
		eq(Tr.SystemFilter(nil, nil, line("Gone-Realm")), false)
		state(a).node.wire:Send("D", "x", "WHISPER", "Gone-Realm", "control")
		sim:advance(2)
		eq(Tr.SystemFilter(nil, nil, line("Gone-Realm")), true)
		Tr:OnSystemMessage(line("Gone-Realm"))
		local before = #a.Mock.chat.sent
		state(a).node.wire:Send("D", "x", "WHISPER", "Gone-Realm", "control")
		sim:advance(2)
		for i = before + 1, #a.Mock.chat.sent do ne(a.Mock.chat.sent[i].target, "Gone-Realm") end
	end)

	it("after a logout and a login it goes on from the file, with the same key", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		truthy(contacts(b, 1))
		sim:advance(60)
		local pk = state(b).keys:Get().pk
		b:logout()
		a:addon().Store:Put("accounts", a:guid(), { token = "While away", chars = { { guid = a:guid() } } })
		sim:advance(120)
		b:login()
		b.Mock.FastCrypto()
		sim:advance(180)
		eq(state(b).keys:Get().pk, pk)
		eq(b:addon().Store:Get("contacts", b:guid()).battleTag, "X#1")
		eq((b:addon().Store:Get("accounts", a:guid()) or {}).token, "While away")
	end)

	it("the game does not give the guild for a while: nothing is sent, nothing is lost, writing goes on", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		local g = a.Mock.guild
		local name = g.name
		g.name = nil
		a.Mock.Fire("PLAYER_GUILD_UPDATE")
		eq(state(a).session:State(), "uncertain")
		local from = #a.Mock.chat.sent
		truthy(contacts(a, 7))
		sim:advance(90)
		eq(#a.Mock.chat.sent, from)
		g.name = name
		a.Mock.Fire("PLAYER_GUILD_UPDATE")
		live(b).Page({ "contacts" })
		sim:advance(180)
		eq(state(a).session:State(), "confirmed")
		eq((b:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#7")
	end)

	it("demo mode: the invented guild is shown, nothing is sent or written, and afterwards all goes on", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		local A = a:addon()
		truthy(contacts(a, 1))
		sim:advance(60)
		local guilds = a.E.AzerothAccordVaultDB.guilds
		local count = 0
		for _ in pairs(guilds) do count = count + 1 end
		local real, from = A.Store:Get("contacts", a:guid()), #a.Mock.chat.sent
		truthy(A.Demo:Enter())
		truthy(next(A.Store:Records("news")), "the demo's announcements")
		isNil(A.Store:Get("contacts", a:guid()))
		A.Store:Put("recipecat", "9", { skillLine = 9 })
		truthy(contacts(b, 5))
		sim:advance(90)
		eq(#a.Mock.chat.sent, from, "nothing sent")
		truthy(A.Demo:Exit())
		for _ in pairs(guilds) do count = count - 1 end
		eq(count, 0, "no file for the invented guild")
		sim:advance(120)
		isNil(next(A.Store:Records("news")))
		isNil(A.Store:Get("recipecat", "9"))
		deepEq(A.Store:Get("contacts", a:guid()), real)
		live(a).Page({ "contacts" })
		sim:advance(180)
		eq((A.Store:Get("contacts", b:guid()) or {}).battleTag, "X#5")
	end)

	it("a module that writes at the logout writes into the engine, whoever is told of the logout first", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		local A = a:addon()
		local wrote
		local after = a.E.CreateFrame("Frame")                    -- made after the engine's own: told after it
		after:RegisterEvent("PLAYER_LOGOUT")
		after:SetScript("OnEvent", function() wrote = contacts(a, 9) end)
		a:logout()
		truthy(wrote, "written")
		a:login() a.Mock.FastCrypto()
		sim:advance(120)
		eq((a:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#9")
		for _, g in pairs(a.E.AzerothAccordDB.guilds or {}) do isNil(((g.store or {}).sets or {}).contacts) end
	end)

	it("until the guild's file is open the modules know no guild, and nothing goes into today's tables", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		truthy(contacts(a, 1))
		a:logout() a:login()
		local A = a:addon()
		eq(state(a).ready, nil) eq(A.GuildKey:Current(), nil)
		local facade = state(a).facade
		state(a).facade = nil                                     -- its file is still being read
		eq(next(A.Store:Records("contacts")), nil)
		eq(select(2, contacts(a, 2)), "guild")
		state(a).facade = facade
		a.Mock.FastCrypto()
		truthy(sim:advanceUntil(function() return A.GuildKey:Current() ~= nil end, 90))
		truthy(state(a).roster:Current(), "and who is an officer is known by then")
		eq(A.Store:Get("contacts", a:guid()).battleTag, "X#1")
	end)

	it("a damaged content in the file stops nothing, and comes again from the others", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		truthy(contacts(b, 4))
		live(a).Page({ "contacts" }) sim:advance(120)
		eq((a:addon().Store:Get("contacts", b:guid()) or {}).battleTag, "X#4")
		a:logout()
		local n, m
		a.saved.AzerothAccordVaultDB, n = a.saved.AzerothAccordVaultDB:gsub("X#4", "X#5")
		a.saved.AzerothAccordVaultDB, m = a.saved.AzerothAccordVaultDB:gsub('%["revs"%]={', '["revs"]={["xxxxxxxxxxxxxxxxxxxxxx"]={["b"]=5},')
		truthy(n > 0 and m > 0)
		a:login()
		a.Mock.FastCrypto()
		live(a).Page({ "contacts" })
		sim:advance(400)
		eq((a:addon().Store:Get("contacts", b:guid()) or {}).battleTag, "X#4")
	end)

	it("a login inside an instance: the guild's data are there, and nothing is sent", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		truthy(contacts(a, 1))
		a:logout()
		a.Mock.world.inInstance, a.Mock.world.instanceType = true, "raid"
		a:login()
		a.Mock.FastCrypto()
		local from = #a.Mock.chat.sent
		truthy(sim:advanceUntil(function() return a:addon().GuildKey:Current() ~= nil end, 90))
		eq((a:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#1")
		eq(#a.Mock.chat.sent, from)
	end)

	it("inside a raid the officers' choices arrive, the rest waits, and a first seen by many is written by few of them", function()
		local sim = guild(6, { 1 }, { seed = 25, features = { groups = true, groupfinder = false, raid = true, season = true, community = true } })
		sim:advance(240)
		for i = 1, 5 do
			local M = sim:client(i).Mock
			M.world.inInstance, M.world.instanceType = true, "raid"
			M.Fire("PLAYER_ENTERING_WORLD", false, false)
		end
		sim:advance(5)
		truthy(sim:client(1):addon().Loot:Set({ system = "rolls", addon = "none" }))
		truthy(contacts(sim:client(6), 5))
		local t = sim:client(1):addon().Compat.ServerTime()
		for i = 1, 5 do
			local ad = sim:client(i):addon()
			truthy(ad.Store:Put("legacy", "L:boss:672", { t = "Ragnaros", who = { ad.Compat.Player.FullName() }, at = t }))
		end
		sim:advance(400)
		for i = 2, 6 do eq((sim:client(i):addon().Store:Get("guildcfg", "loot") or {}).system, "rolls", "client " .. i) end
		for i = 1, 5 do isNil(sim:client(i):addon().Store:Get("contacts", sim:client(6):guid()), "client " .. i) end
		local n = 0
		for _, rev in pairs(state(sim:client(1)).node.ledger.revs) do if rev.s == "legacy" then n = n + 1 end end
		truthy(n >= 1 and n <= 3, n .. " versions of one boss")
		for i = 1, 5 do falsy(sim:client(i):addon().Store:IsWaiting("legacy", "L:boss:672"), "client " .. i) end
	end)

	it("a full queue of the executor loses no update and no list", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a, b = sim:client(1), sim:client(2)
		local X = b:addon().Executor
		local run, dropped = X.Run, 0
		X.Run = function(self, q, label, fn, opts) if label:find("^engine") then dropped = dropped + 1 if opts and opts.onDrop then opts.onDrop() end return "dropped" end return run(self, q, label, fn, opts) end
		truthy(b:addon().Store:Put("accounts", b:guid(), { token = "Mine", chars = { { guid = b:guid() } } }))
		state(b).facade:All()
		sim:advance(20)
		truthy(dropped > 0)
		X.Run = run
		a:addon().Store:Put("accounts", a:guid(), { token = "Tok", chars = { { guid = a:guid() } } })
		sim:advance(120)
		eq((b:addon().Store:Get("accounts", a:guid()) or {}).token, "Tok")
		eq((a:addon().Store:Get("accounts", b:guid()) or {}).token, "Mine")
	end)

	it("a roster that says the same again makes nothing be worked out again", function()
		local sim = guild(3, { 1 })
		sim:advance(300)
		local a = sim:client(2)
		local s = state(a)
		local built, changed = s.roster.stats.built, 0
		local rights = s.node.RightsChanged
		s.node.RightsChanged = function(...) changed = changed + 1 return rights(...) end
		for _ = 1, 10 do a.Mock.Fire("GUILD_ROSTER_UPDATE") sim:advance(31) end
		truthy(s.roster.stats.built >= built + 8, "the roster was read")
		truthy(changed <= 1, "rights looked at again " .. changed .. " times")   -- once: who was never seen is gone for certain now
	end)

	it("a player's name is written in one way, with the realm or without", function()
		local P = AzerothAccord.Engine.Live.Plain
		local own = GetNormalizedRealmName()
		eq(P("Bob-" .. own), "Bob") eq(P("Bob"), "Bob") eq(P("Bob-Burning Blade"), P("Bob-BurningBlade")) eq(P("Bob-BurningBlade"), "Bob-BurningBlade")
	end)

	it("an officer confirms each key once, and a guild that changes nothing signs nothing", function()
		local sim = guild(4, { 1, 2 })
		sim:advance(1200)
		local function count()
			local n = 0
			for _, rev in pairs(state(sim:client(3)).node.ledger.revs) do if rev.s == "_bind" then n = n + 1 end end
			return n
		end
		local before = count()
		truthy(before >= 2 and before <= 8, "confirmations " .. before)
		sim:advance(1800)
		eq(count(), before)
	end)

	it("during a boss encounter sends only what security needs, and the rest after it", function()
		local sim = guild(2, { 1 }, { setup = function(M, _, c) M.features = { season = true, groups = true, groupfinder = false } M.player.level = 20 c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end })
		sim:advance(240)
		local a, b = sim:client(1), sim:client(2)
		a.Mock.Fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
		local from = #a.Mock.chat.sent
		truthy(contacts(a, 3))
		sim:advance(60)
		-- security never stops (M39.2, SPEC-29 §6.6.1): the officers' beacon goes out during a boss too, and nothing else
		local said = {}
		for i = from + 1, #a.Mock.chat.sent do
			local e = a.Mock.chat.sent[i]
			said[#said + 1] = e.chatType .. " " .. e.prefix .. " " .. e.message:sub(1, 3)
		end
		deepEq(said, { "OFFICER AzAccord3 3B1" })
		isNil(b:addon().Store:Get("contacts", a:guid()), "not during the fight")
		from = #a.Mock.chat.sent
		a.Mock.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
		sim:advance(60)
		truthy(#a.Mock.chat.sent > from)
		eq((b:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#3")
	end)

	it("the modules hear that the guild was told, once they know it themselves, and which sets brought something", function()
		local sim = guild(2, { 1 })
		local a, b, hello, known, got = sim:client(1), sim:client(2), 0, nil, {}
		b:addon().Bus:On("SYNC_HELLO", function(sent) if sent then hello = hello + 1 known = known or b:addon().GuildKey:Current() end end)
		b:addon().Bus:On("SYNC_RECEIVED", function(set, n) got[set] = (got[set] or 0) + n end)
		sim:advance(240)
		truthy(hello >= 1) truthy(known, "the guild is known by then")
		truthy(a:addon().Store:Put("accounts", a:guid(), { token = "Tok", chars = { { guid = a:guid() } } }))
		sim:advance(90)
		eq(got.accounts, 1)
	end)

	-- AUC-05: a bid heard from its own bidder more than 30 seconds after the click counts at its arrival, against a clock set
	-- back. A packet of the bid that gets lost is asked for and comes later from the bidder: that is no live broadcast, and a
	-- bid made in time must not turn into one made after the end.
	it("a bid made in the last minute of an auction wins although its first packets got lost (AUC-05)", function()
		local LINEN = 2589
		local function setup(M, _, c)
			M.features = { econ = true, auctions = true }
			M.player.level = 20
			M.items.info[LINEN] = { name = "Linen Cloth" }
			M.items.cached[LINEN] = true
			M.containers.Set(0, { { LINEN, 20 } })
			if not c.sim.off then c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end
		end
		local sim = Sim.new{ clients = 2, officers = { 1 }, seed = 5, latency = { 0.05, 0.5 }, loss = 0, setup = setup }
		sim:setStep(0.5)
		on(sim)
		sim:advance(240)
		local seller, bidder = sim:client(1), sim:client(2)
		local posted, why = seller:addon().Auction:Post({ item = LINEN, count = 20, start = 10, step = 1, hours = 1 })
		truthy(posted, tostring(why))
		sim:advance(600)
		truthy(bidder:addon().Auction:Get(posted.id), "the bidder sees the auction")
		sim:advance(posted.ends - bidder:addon().Compat.ServerTime() - 20)
		local clicked, from = bidder:addon().Compat.ServerTime(), sim.time
		truthy(bidder:addon().Auction:Bid(posted.id, 15))
		sim:setLoss(function(a, _, entry) return a.index == 2 and entry.prefix == "AzAccord3d" and sim.time - from < 25 end)
		local heard = sim:advanceUntil(function() local r = seller:addon().Auction:Get(posted.id) return r.bidCount > 0 end, 600)
		truthy(heard, "the bid never arrived")
		local late = sim.time - from
		-- after the end of the auction and before its settling. When it comes back depends on the random waits, so on the machine
		-- too: what counts as live is pinned by the check of Facade.LIVE below
		local A = bidder:addon()
		truthy(late > 30 and late > posted.ends - clicked and late < A.Auction.SETTLE, "the case is not the one meant: " .. late)
		truthy(A.Engine.Facade.LIVE < A.Auction.SKEW, "a version heard later than the auctions allow is not the bidder's live word")
		log(("the bid made %d s before the end arrived after %.0f s"):format(posted.ends - clicked, late))
		sim:advance(900)                                             -- past the end and the settling
		for i = 1, 2 do
			local row = sim:client(i):addon().Auction:Get(posted.id)
			eq(row and row.state, "ended", "client " .. i)
			eq(row.winner, bidder:guid(), ("client %d: a bid made %d s before the end that arrived %d s later"):format(i, posted.ends - clicked, late))
			eq(row.price, 15, "client " .. i)
		end
	end)

	-- SPEC-29 §9.2: "a change made while one is here arrives at once in any case". The notices of the handbook, the polls, the
	-- likes or the gear sets come from records of the pages' sets, also for who has not opened any page.
	it("a change of a page's set made while one is here arrives with no page open, a short content and a long one", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		truthy(contacts(a, 7))
		local ids = {}
		for k = 1, 300 do ids[k] = 1000 + k * 37 end
		truthy(a:addon().Store:Put("recipes", a:guid() .. ":171", { char = a:guid(), skillLine = 171, name = "Alchemy", rank = 1, maxRank = 300,
			ids = a:addon().Recipes.Encode(ids), n = #ids }))
		sim:advance(180)                                             -- ENG-N5
		eq((b:addon().Store:Get("contacts", a:guid()) or {}).battleTag, "X#7")
		eq((b:addon().Store:Get("recipes", a:guid() .. ":171") or {}).n, 300)
	end)

	it("in a test without the switch nothing starts and no table is made", function()
		eq(AzerothAccord.Engine.Live.Mode(), nil)
		isNil(AzerothAccord.Engine.Live.Facade())
		isNil(AzerothAccordVaultDB)
	end)

	-- M31.4: on for everybody. Tests/lib/harness.lua switches Live.AUTO off where a test does not ask for it. Since M31.5 there is no
	-- development switch: neither "side" nor anything else in the file changes it.
	it("on for everybody since M31.4, in a package and in a development copy alike; off with a newer file", function()
		local Live, Config = AzerothAccord.Engine.Live, AzerothAccord.Config
		Live.AUTO = true
		eq(Live.Mode(), "on", "no file yet")
		Config.DEV = false
		eq(Live.Mode(), "on", "a package")
		AzerothAccordVaultDB = { format = 1, run = "side" }
		eq(Live.Mode(), "on", "the switch of the side by side is gone")
		Config.DEV = true
		eq(Live.Mode(), "on", "in a development copy too")
		AzerothAccordVaultDB.run = nil
		eq(Live.Mode(), "on")
		AzerothAccordVaultDB = { format = AzerothAccord.Engine.Vault.FORMAT + 1 }
		eq(Live.Mode(), nil, "a file of a newer Accord is not read, and not written")
		Live.AUTO = false
	end)

	-- M31.5: starting, the engine no longer switches off the signal to M25's clients (a leftover of M30.1 kept Upgrade.AUTO off, so the
	-- signal of SPEC-29 §11.5, step 3, never went out in the game).
	it("tells M25's clients of a newer version on their prefix while it runs", function()
		local sim = guild(2, { 1 }, { upgrade = true })
		local c = sim:client(1)
		local A = c:addon()
		truthy(A.Upgrade.AUTO, "still on after the engine started")
		eq(live(c).Mode(), "on")
		sim:advance(120)                                      -- the modules know the guild once the engine has read its file
		sim:advance(A.Upgrade.SIGNAL_DELAY[2] + 5)
		local n = 0
		for _, e in ipairs(c.Mock.chat.SentWithPrefix(A.Codec.PREFIX)) do
			if e.message == A.Codec.ENGINE_TEXT then n = n + 1 eq(e.chatType, "GUILD") end
		end
		eq(n, 1, "the header 3|UPGRADE| once, on GUILD")
		eq(#c.Mock.errors, 0)
	end)

	-- After #799: a value that the client hides is never compared or used as a name (the engine's own addon-message handler).
	it("an addon message with a hidden prefix, text, channel or sender is dropped before anything looks at it", function()
		local sim = guild(2, { 1 })
		sim:advance(180)
		local a, b = sim:client(1), sim:client(2)
		local s = state(a)
		local got, receive = 0, s.node.Receive
		s.node.Receive = function(self, ...) got = got + 1 return receive(self, ...) end
		local prefix = a:addon().Engine.Wire.PREFIX.data
		local old = a.E.issecretvalue
		for _, hidden in ipairs({ "prefix", "text", "dist", "sender", "none" }) do
			local args = { prefix = prefix, text = "x", dist = "GUILD", sender = b:fullName() }
			a.E.issecretvalue = function(v) return hidden ~= "none" and v == args[hidden] end
			local before = got
			s.frame:GetScript("OnEvent")(s.frame, "CHAT_MSG_ADDON", args.prefix, args.text, args.dist, args.sender)
			eq(got - before, hidden == "none" and 1 or 0, hidden)
		end
		a.E.issecretvalue = old
		s.node.Receive = receive
		eq(#a.Mock.errors, 0)
	end)
end)
