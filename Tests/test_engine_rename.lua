-- A guild that changes its name (M31.8, SPEC-29 §10.2): the engine knows it by its number, so the file, the signatures and the keys are the
-- same ones; the modules' own tables follow the name. Whole addons, each with the engine (the signatures are the harness's fast ones, and
-- they cover the guild like the real ones). The last part runs with the engine off. The states alone: Tests/test_engine_guild.lua.
local K, N = "Sim", "Keepers of the Vale"

local function live(c) return c:addon().Engine.Live end
local function state(c) return live(c).state end
local function ready(c) local s = state(c) return s.ready and s.node and s.node.writer and true or false end
local function guild(opts)
	opts.setup = function(M) M.useEngine = true end
	opts.latency, opts.accounts = { 0.05, 0.5 }, opts.accounts ~= false
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advanceUntil(function() for i = 1, sim:count() do if not ready(sim:client(i)) then return false end end return true end, 300)
	K = sim:client(1).Mock.guild.name
	sim:advance(120)
	return sim
end
local function rename(c, name, quiet)
	c.Mock.guild.name = name
	if c.online and not quiet then c.Mock.Fire("PLAYER_GUILD_UPDATE") end
end
local function nameKey(c) return c:addon().GuildKey:Current() end
local function files(c) return c.E.AzerothAccordVaultDB.guilds end
local function tables(c) return c.E.AzerothAccordDB.guilds end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function contacts(c, n) return c:addon().Store:Put("contacts", c:guid(), { account = "T" .. c.index, battleTag = "X#" .. n }) end
local function tag(c, of) return (c:addon().Store:Get("contacts", of:guid()) or {}).battleTag end
local function page(c, text) return c:addon().Store:Put("handbook", "P:one", { title = "One", body = text, order = 1 }) end
local function body(c) return (c:addon().Store:Get("handbook", "P:one") or {}).body end
-- The lists of everybody in a file, as they are now: the signature, and the record of each entry ("?": listed, its content not here).
local function lists(g, c)
	local out, Seal = {}, c:addon().Engine.Seal
	for w, shelves in pairs(g.seals) do
		for h, open in pairs(shelves) do
			for _, s in ipairs(open) do
				local held = {}
				for leaf in pairs(Seal.Index(s.L)) do local rev = g.revs[leaf] held[leaf] = rev and rev.s .. "|" .. rev.i or "?" end
				out[w .. h] = out[w .. h] or {}
				out[w .. h][s.g] = held
			end
		end
	end
	return out
end
-- What happened to the lists between two moments, "" for nothing. An officer's client confirms a new key by itself, 30 seconds to 15 minutes
-- after it heard it (SPEC-29 §9.2, Node.CONFIRM): a random moment, another one on another system. So a list that is signed again is right
-- when all that it had is still in it, the same versions, and what is new are first confirmations, by somebody else than `own`.
-- Anything else, and also a list signed again with nothing new in it, is said.
local function changes(before, after, own)
	local out = {}
	local function say(...) out[#out + 1] = table.concat({ ... }, " ") end
	for key in pairs(after) do if not before[key] then say(key, "is a new list") end end
	for key, was in pairs(before) do
		local had, has, same, had1 = {}, {}, true, {}
		for g, held in pairs(was) do if not (after[key] or {})[g] then same = false end for leaf, id in pairs(held) do had[leaf], had1[id] = id, true end end
		for g, held in pairs(after[key] or {}) do if not was[g] then same = false end for leaf, id in pairs(held) do has[leaf] = id end end
		if not same then
			local new = 0
			for leaf, id in pairs(had) do if not has[leaf] then say(key, "lost", id) end end
			for leaf, id in pairs(has) do
				if not had[leaf] then
					new = new + 1
					if had1[id] then say(key, "wrote again", id) elseif not id:find("^_bind|") then say(key, "wrote", id) end
				end
			end
			if new == 0 then say(key, "signed again for nothing") end
			if key:sub(1, -2) == own then say(key, "the own list was signed") end
		end
	end
	table.sort(out)
	return table.concat(out, "; ")
end
local function own(c) return state(c).node.writer.key.writer end
local function dump(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. dump(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function lies(c) local n = 0 for _, s in pairs(state(c).node.gate.senders) do n = n + s.lies end return n end
local function noErrors(sim) for i = 1, sim:count() do eq(#sim:client(i).Mock.errors, 0, "client " .. i) end end

describe("the guild changes its name (M31.8)", function()
	it("nothing of the guild's data changes: no list is signed again, no file is made, who reads the old name and who reads the new one go on together", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 81 }
		local a, b, c, d, away = sim:client(1), sim:client(2), sim:client(3), sim:client(4), sim:client(5)
		truthy(page(a, "first")) truthy(contacts(b, 1)) truthy(contacts(away, 5))
		truthy(a:addon().Store:Put("onotes", b:guid(), { char = b:guid(), text = "NOTE" }))
		sim:advance(120)
		away:logout()
		local before, revs = lists(state(c).g, c), count(state(c).g.revs)
		local number, file = state(c).session:Key(), state(c).g
		for _, x in ipairs({ a, b }) do rename(x, N) end                     -- the server tells some of them now, the others much later
		eq(nameKey(a), "TestRealm/" .. K) truthy(a:addon().Role:Unsure(), "some seconds of doubt")
		sim:advance(30)
		eq(nameKey(a), "TestRealm/" .. N) eq(nameKey(c), "TestRealm/" .. K) falsy(a:addon().Role:Unsure())
		eq(changes(before, lists(state(c).g, c), own(c)), "", "nobody signed anything again")
		truthy(contacts(b, 2)) truthy(page(a, "second")) truthy(contacts(c, 3))   -- across the two names
		sim:advance(120)
		eq(tag(c, b), "X#2") eq(body(d), "second") eq(tag(a, c), "X#3") eq(tag(a, away), "X#5")
		for _, x in ipairs({ c, d }) do rename(x, N) end
		sim:advance(30)
		rename(away, N, true)
		away:login()                                                          -- it was not there during any of this
		sim:advance(150)
		for _, x in ipairs({ a, b, c, d, away }) do
			eq(nameKey(x), "TestRealm/" .. N) eq(body(x), "second") eq(tag(x, b), "X#2") eq(tag(x, away), "X#5") eq(lies(x), 0)
			eq(count(files(x)), 1) eq(state(x).session:Key(), number) eq(count(tables(x)), 1)
		end
		eq((a:addon().Store:Get("onotes", b:guid()) or {}).text, "NOTE")
		truthy(state(c).g == file, "the same file, open all the time") truthy(count(file.revs) >= revs)
		noErrors(sim)
	end)

	it("a new member, with an empty file, reads what somebody who has been away since before wrote under the old name", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 82 }
		local a, author, late = sim:client(1), sim:client(2), sim:client(4)
		truthy(contacts(author, 7)) sim:advance(90)
		author:logout() late:logout()
		for i = 1, 4 do rename(sim:client(i), N) end
		sim:advance(60)
		late.saved = {}
		late:login()
		-- the author is away: their key counts for a newcomer once the officer's client has confirmed it, which takes up to 15 minutes (§9.2)
		sim:advanceUntil(function() return tag(late, author) ~= nil end, 1200)
		eq(tag(late, author), "X#7") eq(tag(a, author), "X#7") eq(lies(late), 0) eq(lies(a), 0)
		noErrors(sim)
	end)

	it("a /reload or a crash in the middle, and a login at which the number is late: nothing is lost, deleted or written twice", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 83 }
		local a, b, c = sim:client(1), sim:client(2), sim:client(3)
		truthy(page(a, "kept")) truthy(contacts(b, 1)) sim:advance(90)
		b:addon().GuildKey:Data().likes = { given = { acc1 = 5 } }
		b:logout() b:login() sim:advance(60)
		local saved = b.saved                                                 -- what is on the disk under the old name
		rename(b, N) sim:advance(60)
		eq(nameKey(b), "TestRealm/" .. N)
		b.online = false b.saved = saved                                      -- a crash: nothing of the change was written
		b:login() sim:advance(90)
		eq(nameKey(b), "TestRealm/" .. N) eq(b:addon().GuildKey:Data().likes.given.acc1, 5) eq(tag(b, b), "X#1")
		rename(b, "Third") sim:advance(2)                                     -- in the seconds of the doubt
		b:logout() rename(b, N, true) b:login()
		local had = lists(state(b).g or files(b)[next(files(b))], b)
		sim:advance(90)
		eq(nameKey(b), "TestRealm/" .. N) eq(b:addon().GuildKey:Data().likes.given.acc1, 5) eq(count(tables(b)), 1)
		local before = lists(state(b).g, b)
		eq(changes(had, before, own(b)), "")
		b:logout()
		b.Mock.club.noGuildId = true                                          -- the login after: the game gives the name, and the number a lot later
		b:login()
		sim:advance(30)
		isNil(nameKey(b)) eq(count(tables(b)), 1) eq(b:addon().Store:Put("contacts", b:guid(), {}), nil)
		sim:advance(60)
		eq(nameKey(b), "TestRealm/" .. N, "after a minute: the guild that had this name here") eq(body(b), "kept")
		b.Mock.club.noGuildId = nil
		sim:advance(60)
		eq(state(b).session:State(), "confirmed") eq(changes(before, lists(state(b).g, b), own(b)), "") eq(b:addon().GuildKey:Data().likes.given.acc1, 5)
		eq(tag(c, b), "X#1")
		noErrors(sim)
	end)

	it("a rename, the refund, and two in a row: each time the same data under the name of the moment", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 84 }
		local a, b = sim:client(1), sim:client(2)
		truthy(contacts(a, 1)) sim:advance(60)
		b:addon().GuildKey:Data().likes = { given = { acc1 = 5 } }
		for _, name in ipairs({ N, K, "Third", "Fourth", K }) do
			rename(a, name) rename(b, name) sim:advance(20)
			eq(nameKey(b), "TestRealm/" .. name) eq(b:addon().GuildKey:Data().likes.given.acc1, 5) eq(tag(b, a), "X#1")
			eq(count(tables(b)), 1) eq(count(files(b)), 1)
		end
		truthy(contacts(a, 2)) sim:advance(60) eq(tag(b, a), "X#2")
		noErrors(sim)
	end)

	it("what this account keeps elsewhere by the guild's name follows it too", function()
		local sim = guild{ clients = 1, officers = { 1 }, seed = 85 }
		local a = sim:client(1)
		local old, new = "TestRealm/" .. K, "TestRealm/" .. N
		local C = a:addon().Config.db
		C.personal.hidden.guilds[old] = true
		C.personal.partners = { [old] = { p = { x = 1 } }, ["Realm/Other"] = { p = { y = 1 } } }
		C.char.gprofileDraft = { [old] = { f = {}, base = 3 } }
		C.account.chars.Realm = C.account.chars.Realm or {}
		C.account.chars.Realm["Player-1-0000ABCD"] = { name = "Alt", classID = 1, level = 10, guild = old, added = 1, seen = 1 }
		C.account.chars.Realm["Player-1-0000ABCE"] = { name = "Bank", classID = 1, level = 10, guild = "Realm/Other", added = 1, seen = 1 }
		rename(a, N) sim:advance(20)
		truthy(C.personal.hidden.guilds[new]) isNil(C.personal.hidden.guilds[old])
		eq(C.personal.partners[new].p.x, 1) isNil(C.personal.partners[old]) eq(C.personal.partners["Realm/Other"].p.y, 1)
		eq(C.char.gprofileDraft[new].base, 3)
		eq(C.account.chars.Realm["Player-1-0000ABCD"].guild, new) eq(C.account.chars.Realm["Player-1-0000ABCE"].guild, "Realm/Other")
		noErrors(sim)
	end)
end)

describe("who is not the renamed guild", function()
	local function join(c, name, number)
		c.Mock.guild.Set{ name = name, club = number, myRank = 0, members = {} }
		c.Mock.Fire("GUILD_ROSTER_UPDATE")
	end

	it("who leaves for another guild takes nothing with them, also while the game still gives the old number; at the return all is there", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 91 }
		local a, b = sim:client(1), sim:client(2)
		truthy(page(a, "ours")) sim:advance(90)
		b:addon().GuildKey:Data().likes = { given = { acc1 = 5 } }
		sim:advance(60)
		local number = state(b).session:Key()
		local had = { name = b.Mock.guild.name, members = b.Mock.guild.members, myRank = b.Mock.guild.myRank, club = b.Mock.guild.club }
		local kept = dump(state(b).g.revs)
		join(b, "Strangers", had.club)                                        -- the name came first: the club still has the old number and name
		b.Mock.guild.clubName = had.name
		sim:advance(40)
		eq(nameKey(b), "TestRealm/" .. K) isNil(tables(b)["TestRealm/Strangers"]) truthy(b:addon().Role:Unsure())
		join(b, "Strangers", "77")
		sim:advance(90)
		eq(nameKey(b), "TestRealm/Strangers") eq(state(b).session:Key(), "#77") isNil(body(b)) isNil(b:addon().GuildKey:Data().likes)
		eq(dump(files(b)[number].revs), kept, "parked, untouched") eq(tables(b)["TestRealm/" .. K].likes.given.acc1, 5)
		eq(body(a), "ours")
		b.Mock.guild.Set(had) b.Mock.guild.members = had.members
		b.Mock.Fire("GUILD_ROSTER_UPDATE")
		sim:advance(120)
		eq(nameKey(b), "TestRealm/" .. K) eq(body(b), "ours") eq(b:addon().GuildKey:Data().likes.given.acc1, 5)
		noErrors(sim)
	end)

	it("another guild that takes the freed name, or the guild closed and founded again: a file of its own, and the old data aside", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 92 }
		local a, b = sim:client(1), sim:client(2)
		truthy(page(a, "ours")) sim:advance(90)
		b:addon().GuildKey:Data().likes = { given = { acc1 = 5 } }
		local number, had = state(b).session:Key(), { name = N, members = {}, myRank = 2, club = b.Mock.guild.club }
		for i, m in ipairs(b.Mock.guild.members) do had.members[i] = m end
		rename(a, N)                                                          -- the guild is called N now; b was away and is in the new K
		b:logout()
		join(b, K, "78")
		b:login() sim:advance(90)
		eq(nameKey(b), "TestRealm/" .. K) eq(state(b).session:Key(), "#78") isNil(body(b)) isNil(b:addon().GuildKey:Data().likes)
		eq(count(files(b)), 2) eq(tables(b)["TestRealm/" .. K .. " " .. number].likes.given.acc1, 5)
		b.Mock.guild.Set(had) b.Mock.guild.members = had.members b.Mock.Fire("GUILD_ROSTER_UPDATE")
		sim:advance(120)
		eq(nameKey(b), "TestRealm/" .. N) eq(body(b), "ours") eq(b:addon().GuildKey:Data().likes.given.acc1, 5)
		eq(tables(b)["TestRealm/" .. K].club, "#78")
		noErrors(sim)
	end)

	it("a client that cheats about its guild's name or number gives nothing to the guild and changes nothing of it", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 93 }
		local a, b, thief = sim:client(1), sim:client(2), sim:client(4)
		truthy(page(a, "ours")) truthy(contacts(b, 1)) sim:advance(90)
		for i = 1, 3 do                                                       -- the thief was never in the guild for the others' rosters
			local rows = sim:client(i).Mock.guild.members
			for k = #rows, 1, -1 do if rows[k].guid == thief:guid() then table.remove(rows, k) end end
			sim:client(i).Mock.Fire("GUILD_ROSTER_UPDATE")
		end
		sim:advance(200)
		local before = count(state(b).g.seals)
		join(thief, K, "79")                                                  -- 1: the old name, its own number: no signature of it is good here
		sim:advance(90)
		eq(state(thief).session:Key(), "#79") isNil(body(thief))
		truthy(page(thief, "THEIRS")) sim:advance(120)
		eq(body(a), "ours") eq(body(b), "ours") eq(body(sim:client(3)), "ours")
		thief:addon().GuildKey.Number = function() return state(a).session:Key() end   -- 2: a modified addon that claims the number too
		thief.Mock.Fire("PLAYER_GUILD_UPDATE")
		sim:advance(90)
		truthy(page(thief, "THEIRS AGAIN")) sim:advance(150)
		for i = 1, 3 do eq(body(sim:client(i)), "ours", i) end
		eq(count(state(b).g.seals), before)
		for i = 1, 3 do eq(#sim:client(i).Mock.errors, 0) end
	end)
end)

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 1, members = {} } end)

	it("nothing of this runs: today's data are kept by the name, as before", function()
		if Mock.engine then return end
		local a = AzerothAccord
		a.GuildKey:Data().likes = { given = { acc1 = 5 } }
		Mock.guild.name = "Keepers"
		Mock.Fire("PLAYER_GUILD_UPDATE")
		Mock.Advance(60)
		eq(a.GuildKey:Current(), a.GuildKey.Compute()) truthy(a.GuildKey:Current():find("/Keepers$"))
		isNil(a.GuildKey:Data().likes)
		for _, t in pairs(AzerothAccordDB.guilds) do isNil(t.club) end
		isNil(AzerothAccordVaultDB) eq(#Mock.errors, 0)
	end)
end)
