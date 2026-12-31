-- The sets that every member sees, on the new sync engine (M30.2): the rules that today's sync keeps in its protocol or in its tables and
-- that the engine has to keep in another way. The modules are the real ones; one client asks for the engine with Mock.useEngine
-- (Tests/lib/engine_store.lua), and the clients of the simulator have the whole of it. This file runs on the engine also when the rest of
-- the suite does not (AZACCORD_ENGINE).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local DAY = 86400
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }

local function single(rank, features)
	return function(M)
		M.useEngine, M.features = true, features or {}
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local function facade() return A().Engine.Live.Facade() end
local function accept(set, rec, sender)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(set, rec, { sender = sender or NAME[rec.author], dist = "GUILD" })
end
local function account(guid) return { id = guid, author = guid, token = "T" .. guid:sub(-3), chars = { { guid = guid } } } end
local function reread()
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
end
local function remove(guid)
	for i, m in ipairs(Mock.guild.members) do if m.guid == guid then return table.remove(Mock.guild.members, i) end end
end

-- A guild of whole clients on the engine, each with its key and every page open.
local function guild(opts)
	local setup = opts.setup
	opts.setup = function(M, i, c) M.useEngine = true if setup then setup(M, i, c) end end
	opts.latency, opts.accounts = opts.latency or { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(120)
	return sim
end
local function store(sim, i) return sim:client(i):addon().Store end

describe("a mentor's offer (MEN-01)", function()
	before_boot(single(3, { recruit = true }))

	it("is taken off by an officer, by no other member, and the mentor may offer again", function()
		local offer = { id = "M:" .. BOB, author = BOB, on = true, topics = { "raids" } }
		truthy(accept("mentor", offer))
		local function removal(author) return { id = "M:" .. BOB, author = author, rev = 2, time = GetServerTime() + 1, off = true, removed = true, reason = "Away" } end
		local ok, why = accept("mentor", removal(EVE))
		eq(ok, false) eq(why, "authority")
		ok, why = accept("mentor", { id = "M:" .. BOB, author = EVE, rev = 2, time = GetServerTime() + 1, off = true })
		eq(ok, false)
		eq(S():Get("mentor", "M:" .. BOB).on, true)
		Mock.Advance(5)
		truthy(accept("mentor", removal(OFF)))
		eq(S():Get("mentor", "M:" .. BOB).removed, true)
		Mock.Advance(5)
		offer.rev, offer.time = Mock.NextRev("mentor", offer.id), nil
		truthy(accept("mentor", offer))
		eq(S():Get("mentor", "M:" .. BOB).on, true)
	end)

	it("its removal is an officer's change: one that was an officer needs a confirmation", function()
		truthy(accept("mentor", { id = "M:" .. BOB, author = BOB, on = true }))
		Mock.Advance(5)
		truthy(accept("mentor", { id = "M:" .. BOB, author = OFF, rev = 2, off = true, removed = true, reason = "Away" }))
		local found = 0
		for _, rev in pairs(facade().host.node.ledger.revs) do
			if rev.s == "mentor" then found = found + 1 eq(facade().host.node.authority:Standing(rev), rev.a == OFF) end
		end
		eq(found, 2)
	end)
end)

describe("the Secret Santa (SANTA-02)", function()
	it("the organizer's draw and its pairs are written once, by an officer", function()
		local Sets = A().Engine.Sets
		eq(Sets.Who("santa", "P:1767225600:a1"), "officers") eq(Sets.Policy("santa", "P:1767225600:a1"), "append")
		eq(Sets.Who("santa", "J:1767225600:" .. BOB), "account") eq(Sets.Policy("santa", "J:1767225600:" .. BOB), "own")
	end)

	it("between clients: each giver has the pair after the draw", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 41, setup = function(M) M.features = { community = true } end }
		local boss = sim:client(1):addon()
		local t = boss.Compat.ServerTime()
		local function dayOf(at) return boss.Timeline.DayOf(at) end
		local id = boss.Santa:NewEvent({ title = "Winter gifts", note = "", join = dayOf(t + DAY), gift = dayOf(t + 10 * DAY) })
		truthy(id)
		id = type(id) == "table" and id.id or id
		sim:advance(90)
		for i = 2, 4 do truthy(sim:client(i):addon().Santa:Join(id, ""), "client " .. i) end
		sim:advance(120)
		for i = 1, 4 do sim:client(i).Mock.StepClock(2 * DAY) end
		sim:advance(30)
		local ok, why = boss.Santa:Draw(id)
		truthy(ok, tostring(why))
		sim:advance(120)
		for i = 1, 4 do
			local pairs_, draws = 0, 0
			for key in pairs(store(sim, i):Records("santa")) do
				if key:find("^P:") then pairs_ = pairs_ + 1 elseif key:find("^D:") then draws = draws + 1 end
			end
			eq(draws, 1, "client " .. i) eq(pairs_, 3, "client " .. i)
		end
	end)
end)

describe("the guild's firsts (LEG-01)", function()
	local function legacy() return guild{ clients = 4, officers = { 1 }, seed = 156, setup = function(M) M.features = { community = true } end } end
	local function write(sim, i, at)
		local ad = sim:client(i):addon()
		truthy(ad.Store:Put("legacy", "L:ach:7", { t = "Both", who = { ad.Compat.Player.FullName() }, at = at }))
	end

	it("of two who wrote without knowing of each other the earlier one counts, whoever publishes first", function()
		local sim = legacy()
		local t = sim:client(2):addon().Compat.ServerTime()
		sim:client(2):addon().Engine.Facade.PAUSE, sim:client(3):addon().Engine.Facade.PAUSE = { 10, 10 }, { 200, 200 }   -- the later one goes out first
		write(sim, 2, t - 30) write(sim, 3, t - 60)
		sim:advance(100)
		eq((store(sim, 4):Get("legacy", "L:ach:7") or {}).author, sim:client(2):guid(), "nobody knows better yet")
		sim:advance(250)
		for i = 1, 4 do eq((store(sim, i):Get("legacy", "L:ach:7") or {}).author, sim:client(3):guid(), "client " .. i) end
	end)

	it("the same thing seen by all is written by few, and nobody waits with it any more", function()
		local sim = legacy()
		local t = sim:client(2):addon().Compat.ServerTime()
		for i = 1, 4 do write(sim, i, t - i % 2) end
		sim:advance(900)
		local n, author = 0, (store(sim, 1):Get("legacy", "L:ach:7") or {}).author
		for _, rev in pairs(sim:client(1):addon().Engine.Live.state.node.ledger.revs) do if rev.s == "legacy" then n = n + 1 end end
		truthy(n >= 1 and n < 4, n .. " versions")
		for i = 1, 4 do
			eq((store(sim, i):Get("legacy", "L:ach:7") or {}).author, author, "client " .. i)
			falsy(store(sim, i):IsWaiting("legacy", "L:ach:7"), "client " .. i)
		end
	end)

	it("what only one saw is not lost when that player logs out at once and comes back days later", function()
		local sim = legacy()
		write(sim, 2, sim:client(2):addon().Compat.ServerTime())
		sim:client(2):logout()
		sim:client(2):login()
		for i = 1, 4 do sim:client(i).Mock.StepClock(DAY + 3600) end
		sim:advance(300)
		for i = 1, 4 do eq((store(sim, i):Get("legacy", "L:ach:7") or {}).author, sim:client(2):guid(), "client " .. i) end
	end)

	it("an officer's entry, the highest level and a profession do not wait: nobody else writes them", function()
		local Settle = A().Legacy.Settle
		isNil(Settle({ id = "O:5" })) isNil(Settle({ id = "L:max:" .. BOB, at = 1 })) isNil(Settle({ id = "L:prof:171", at = 1 }))
		eq(Settle({ id = "L:boss:1", at = 100 }), false, "nobody's is here")
		eq(Settle({ id = "L:boss:1", at = 100 }, { at = 104 }), true, "the same moment")
		eq(Settle({ id = "L:boss:1", at = 100 }, { at = 130 }), false, "a later one: this one is the first")
	end)
end)

describe("the handbook: two writers at once (HBK-04)", function()
	it("the one whose text lost is told, the other one is not, also when the winner went on from the own text", function()
		local sim = guild{ clients = 4, officers = { 1, 2 }, seed = 51, setup = function(M) M.features = { raid = true } end }
		local function book(i) return sim:client(i):addon().Handbook end
		local function base(i) return store(sim, i):Get("handbook", "P:rules").rev end
		truthy(book(1):Save("P:rules", { title = "Rules", body = "Base.", order = 20 }))
		sim:advance(90)
		truthy(book(1):Save("P:rules", { title = "Rules", body = "One." }, { base = base(1) }))
		sim:advance(1)
		truthy(book(2):Save("P:rules", { title = "Rules", body = "Two." }, { base = base(2) }))
		sim:advance(2)
		truthy(book(2):Save("P:rules", { title = "Rules", body = "Two, again." }, { base = base(2) }))
		sim:advance(120)
		for i = 1, 4 do
			eq(store(sim, i):Get("handbook", "P:rules").body, "Two, again.", "client " .. i)
			eq(#book(i):Conflicts(), i == 1 and 1 or 0, "client " .. i)
			eq(sim:client(i):addon().Engine.Live.Facade():State("handbook", "P:rules").conflict, true, "client " .. i)
		end
		local lost = book(1):Conflicts()[1]
		truthy(book(1):Restore(lost.id, lost.rev))
		sim:advance(90)
		for i = 1, 4 do
			eq(store(sim, i):Get("handbook", "P:rules").body, "One.", "client " .. i)
			eq(#book(i):Conflicts(), 0, "nobody is told again, client " .. i)
			isNil(sim:client(i):addon().Engine.Live.Facade():State("handbook", "P:rules"), "settled, client " .. i)
		end
	end)
end)

describe("the handbook on the engine (M30.4)", function()
	local function book(sim, i) return sim:client(i):addon().Handbook end
	local function raid(M) M.features = { raid = true } end
	local function state(sim, i) return sim:client(i):addon().Engine.Live.state end

	it("a default page made too late leaves the list of who made it, so that it does not come back when the mark of the deletion goes", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, offline = { 2 }, seed = 61, setup = raid }
		sim:advance(100)
		truthy(sim:client(1):addon().HandbookDefaults:Seed())
		sim:advance(10)
		truthy(book(sim, 1):Delete("P:faq", store(sim, 1):Get("handbook", "P:faq").rev))
		sim:advance(10)
		sim:client(2):login()
		sim:client(2).Mock.FastCrypto()
		sim:advanceUntil(function() return state(sim, 2).ready end, 120)
		local two = sim:client(2):addon()
		two.HandbookDefaults.waited = true
		eq(two.HandbookDefaults:Seed(), 6)
		local function listed(id)
			local node = state(sim, 2).node
			for _, e in pairs(node.ledger:Entries(node.writer.key.writer, 2)) do if e.s == "handbook" and e.i == id then return true end end
			return false
		end
		truthy(listed("P:faq"))
		sim:advance(900)
		falsy(listed("P:faq"), "the deleted one")
		truthy(listed("P:rules"), "of two that nobody wrote the newest is shown")
		for i = 1, 3 do truthy(store(sim, i):Get("handbook", "P:faq").del, "client " .. i) eq(#book(sim, i):Conflicts(), 0) isNil(state(sim, i).facade:State("handbook", "P:rules")) end
	end)

	it("the default pages are not offered while what the others have is still to come", function()
		local sim = guild{ clients = 2, officers = { 1, 2 }, seed = 62, setup = raid }
		sim:advance(100)
		local D = sim:client(2):addon().HandbookDefaults
		truthy(D.waited)
		state(sim, 2).open.handbook = { at = sim:client(2):addon().Compat.Now() }
		falsy(D:CanSeed(), "the page has just opened")
		sim:advance(61)
		truthy(D:CanSeed())
		local need = state(sim, 2).node.exchanges.GUILD.need
		need.test = { short = "abc", shelf = 2, t = 1, at = 1e9, wait = 1, tries = 0 }
		falsy(D:CanSeed(), "a list of somebody is still to come")
		need.test.shelf = 1
		truthy(D:CanSeed(), "of other pages")
		need.test = nil
	end)

	it("a text that lost while its writer was not in the game is told at the login, once", function()
		local sim = guild{ clients = 2, officers = { 1, 2 }, seed = 63, setup = raid }
		truthy(book(sim, 1):Save("P:rules", { title = "Rules", body = "Base.", order = 20 }))
		sim:advance(90)
		local base = store(sim, 1):Get("handbook", "P:rules").rev
		truthy(book(sim, 1):Save("P:rules", { title = "Rules", body = "One." }, { base = base }))
		sim:advance(1)
		truthy(book(sim, 2):Save("P:rules", { title = "Rules", body = "Two." }, { base = store(sim, 2):Get("handbook", "P:rules").rev }))
		sim:advance(60)
		eq(#book(sim, 1):Conflicts(), 1)
		-- as if it had come in while the guild's file was still being opened: nobody was told
		local hb = book(sim, 1).LocalData()
		hb.revs["P:rules"] = nil
		local function again()
			sim:client(1):logout()
			sim:advance(5)
			sim:client(1):login()
			sim:client(1).Mock.FastCrypto()
			sim:advanceUntil(function() return state(sim, 1).ready end, 120)
			sim:advance(5)
		end
		again()
		eq(#book(sim, 1):Conflicts(), 1, "told at the login")
		eq(book(sim, 1):Conflicts()[1].title, "Rules")
		book(sim, 1):Dismiss("P:rules")
		again()
		eq(#book(sim, 1):Conflicts(), 0, "dismissed: not told again")
		eq(state(sim, 1).facade:State("handbook", "P:rules").conflict, true, "the two versions are still there")
		-- the numbers of the revisions are to be read
		local list = book(sim, 1):Revisions("P:rules")
		eq(book(sim, 1).Number(list[1]), #list)
		for _, r in ipairs(list) do truthy(book(sim, 1).Number(r) < 10) end
	end)
end)

describe("who left the guild (#473)", function()
	local function contact(guid) return { id = guid, author = guid, account = "T" .. guid:sub(-3), battleTag = "X#1" } end
	local function share(guid) truthy(accept("accounts", account(guid))) truthy(accept("contacts", contact(guid))) end
	local function said() return facade():SaidLeft(BOB) end

	describe("an officer's client", function()
		before_boot(single(1))
		it("says the day, after a while, and takes it back when the player returns", function()
			share(BOB)
			local day = math.floor(GetServerTime() / DAY)
			local bob = remove(BOB)
			reread()
			isNil(said(), "not at once: another officer may say it")
			Mock.Advance(901)
			eq(said(), day * DAY)
			table.insert(Mock.guild.members, bob)
			Mock.StepClock(5 * DAY)
			reread()
			Mock.Advance(901)
			isNil(said())
			remove(BOB)
			reread()
			Mock.Advance(901)
			eq(said(), (day + 5) * DAY, "the next leaving has its own day")
		end)

		it("says nothing that somebody said already", function()
			share(BOB)
			remove(BOB)
			reread()
			Mock.Advance(901)
			local n = 0
			for _, rev in pairs(facade().host.node.ledger.revs) do if rev.s == "_left" then n = n + 1 end end
			reread()
			Mock.Advance(901)
			for _, rev in pairs(facade().host.node.ledger.revs) do if rev.s == "_left" then n = n - 1 end end
			eq(n, 0)
		end)
	end)

	describe("a member's client", function()
		before_boot(single(3))
		it("counts from the day that an officer said, says nothing itself, and asks for nothing that went", function()
			share(BOB) share(EVE)
			remove(BOB)
			reread()
			Mock.Advance(901)
			isNil(said(), "a member says nothing")
			-- an officer saw it 20 days before this client: its word comes in
			local node = facade().host.node
			local Eng, t = A().Engine, GetServerTime()
			truthy(accept("accounts", account(OFF)))
			local author
			for writer, w in pairs(node.authority.writers) do if w.chars[OFF] then author = writer end end
			local key = { seed = "seed " .. OFF, pk = A().Ed25519.PublicKey("seed " .. OFF), writer = author }
			local rev, leaf = Eng.Revision.New({ set = "_left", id = BOB, author = OFF, writer = author, stamp = Eng.Revision.Stamp(t), session = 7, names = {}, body = { d = math.floor(t / DAY) - 20 } })
			node.ledger:Put(leaf, Eng.Seal.Entry(rev, leaf), key.writer, 1)
			truthy(node.ledger:AddRevision(rev, leaf))
			Mock.StepClock(9 * DAY)
			reread()
			notNil(S():Get("contacts", BOB), "29 days")
			Mock.StepClock(DAY)
			reread()
			isNil(S():Get("contacts", BOB), "30 days") isNil(S():Get("accounts", BOB)) notNil(S():Get("contacts", EVE))
			-- what comes again later is not shown either, and after the days of grace the contents leave the disk
			local writer
			for w, x in pairs(node.authority.writers) do if x.chars[BOB] then writer = w end end
			node.keep:Sweep()
			Mock.StepClock(15 * DAY)
			node.keep:Sweep()
			for _, r in pairs(node.ledger.revs) do ne(r.a, BOB) end
			for shelf = 1, 2 do
				truthy(next(node.ledger:Entries(writer, shelf)), "the lists still name them")
				eq(#node.ledger:Missing(writer, shelf), 0, "and nobody asks for them")
			end
			isNil(S():Get("contacts", BOB))
		end)

		it("a quest log refused while its player was away from the guild is not refused for a month", function()
			Mock.Advance(1)
			local rule = A().Engine.Facade.Rule
			local def = S().SETS.quests
			local owner = def.owner
			def.owner = function() return false, "left" end
			local R = A().Engine.Revision
			local rev = R.New({ set = "quests", id = BOB, author = BOB, writer = "AAAAAAAAAAAA", stamp = R.Stamp(GetServerTime()), session = 1, names = {}, body = { q = "" } })
			A().Features.quests = true
			local ok, why = rule(facade(), rev, true)
			def.owner = owner
			eq(ok, false) eq(why, "right", "looked at again when the roster changes")
		end)
	end)
end)

-- Only that member's records of that set are asked for, from anybody who has them (M39).
describe("a view that needs one member's records", function()
	it("gets them from who has them, the author away or not, and does not ask twice", function()
		local sim = guild{ clients = 4, officers = { 2 }, seed = 33, levels = true }
		local function list(c) return { char = c:guid(), skillLine = 171, name = "Alchemy", rank = 250, maxRank = 300, ids = c:addon().Recipes.Encode({ 2003, 2006 }), n = 2 } end
		for i = 1, 4 do if i ~= 3 then sim:client(i):addon().Sync:Want({ "recipes" }) end end
		sim:advance(60)
		local author = sim:client(1)
		local id = author:guid() .. ":171"
		sim:client(3):logout()                                       -- what is written while one is here would arrive by itself
		truthy(author:addon().Store:Put("recipes", id, list(author)))
		local other = sim:client(4)
		truthy(other:addon().Store:Put("recipes", other:guid() .. ":171", list(other)))
		sim:advance(120)
		sim:client(3):login()
		sim:advance(60)
		local viewer = sim:client(3):addon()
		isNil(viewer.Store:Get("recipes", id), "no page is open there, and it was written before")
		eq(viewer.Sync:RequestSet("nonsense", author:guid()), "invalid") eq(viewer.Sync:RequestSet("recipes", nil), "invalid")
		eq(viewer.Sync:RequestSet("recipes", sim:client(3):guid()), "own")
		author:logout()
		sim:advance(5)
		local status, name = viewer.Sync:RequestSet("recipes", author:guid())
		eq(status, "sent") notNil(name)
		eq(viewer.Sync:RequestSet("recipes", author:guid()), "recent")
		truthy(sim:advanceUntil(function() return viewer.Store:Get("recipes", id) ~= nil end, 240), "from who holds a copy")
		eq(viewer.Recipes:Lookup(author:guid(), 171).ids[1], 2003)
		isNil(viewer.Store:Get("recipes", other:guid() .. ":171"), "nobody asked for this one's")
		eq(viewer.Sync:WantOf(author:guid(), { "recipes" }), false, "nothing new")
		eq(viewer.Sync:Want({ "recipes" }), true, "the page of all the recipes")
		truthy(sim:advanceUntil(function() return viewer.Store:Get("recipes", other:guid() .. ":171") ~= nil end, 240), "and then it comes")
	end)

	it("says that nobody is there", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 34, levels = true }
		local other = sim:client(1):guid()
		sim:client(1):logout()
		sim:advance(30)
		eq(sim:client(2):addon().Sync:RequestSet("recipes", other), "nobody")
	end)
end)

describe("who takes rare sightings (SPEC-19 §3.3)", function()
	it("is known from each one's own record: there is no greeting to say it in", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 152, setup = function(M) M.features = { community = true } M.creatures.Zone("Hillsbrad Foothills") end }
		for i = 1, 3 do truthy(sim:client(i):addon().Community:SetMe("rares", true)) end
		sim:advance(120)
		eq(#sim:client(2):addon().Rares:Recipients(), 2)
		eq(#sim:client(4):addon().Rares:Recipients(), 3, "and who did not choose them knows it too")
		truthy(sim:client(3):addon().Community:SetMe("rares", false) ~= nil)
		sim:advance(120)
		eq(#sim:client(2):addon().Rares:Recipients(), 1, "taken back")
	end)
end)
