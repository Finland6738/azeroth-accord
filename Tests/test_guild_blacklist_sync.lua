-- The notes of the shared blacklist between whole clients on the new engine (M33.1; SPEC-31 §5, §9.1, §10, §12): several authors, two
-- computers of one player, a note taken off that does not come back from an old file, a former officer, an author who leaves and returns,
-- and the clients of an older version.
local SET, DAY = "bnotes", 86400
local ZED, KEL = "Player-1-000002ED", "Player-1-00000CE1"

local function guild(opts)
	local prepare = opts.prepare
	opts.setup = function(M, i, c)
		M.useEngine, M.features = true, { personal = true, guildblacklist = true }
		if prepare then prepare(M, i, c) end
	end
	opts.latency, opts.accounts = opts.latency or { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(120)
	return sim
end
local function a(sim, i) return sim:client(i):addon() end
local function GB(sim, i) return a(sim, i).GuildBlacklist end
local function share(sim, i, name, guid, why)   -- the click of client i
	local e, no = a(sim, i).Blacklist:Add({ name = name, guid = guid, why = why })
	truthy(e, no)
	local rec, reason = GB(sim, i):Share(e.id)
	truthy(rec, reason)
	return e.id, rec.id
end
local function texts(sim, i, guid)
	local row, out = GB(sim, i):Match({ guid = guid }), {}
	for k, n in ipairs(row and row.notes or {}) do out[k] = n.rec.w end
	return table.concat(out, ",")
end
local function all(sim, guid, want, why, skip)
	for i = 1, sim:count() do if sim:client(i).online and i ~= skip then eq(texts(sim, i, guid), want, ("%s, client %d"):format(why or "", i)) end end
end
local function login(sim, i)
	sim:client(i):login()
	sim:client(i).Mock.FastCrypto()
	sim:advance(120)
end
local function roster(sim, who, change)   -- `change(members, i)` on the roster of the others
	for i = 1, sim:count() do
		local c = sim:client(i)
		if i ~= who then
			change(c.Mock.guild.members, i)
			if c.online then c.Mock.Fire("GUILD_ROSTER_UPDATE") c:addon().Store:RosterChanged() end
		end
	end
end
local function setRank(sim, k, index)
	sim.officer[k] = index <= 1 or nil
	sim:client(k).Mock.guild.SetMyRank(index)
	roster(sim, k, function(members) for _, m in ipairs(members) do if m.name == sim:charName(k) then m.rank = index end end end)
end
local function count(sim, i)   -- the contents of the set in a client's hands
	local n = 0
	for _, rev in pairs(a(sim, i).Engine.Live.state.node.ledger.revs) do if rev.s == SET then n = n + 1 end end
	return n
end

describe("the notes of the guild between clients", function()
	it("several authors: one row on every client within three minutes, and nothing of an entry that nobody shared", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 71, loss = 0.01 }
		truthy(a(sim, 4).Blacklist:Add({ name = "Lir Ael", why = "Only for me" }))
		share(sim, 2, "Zed Darkmoon", ZED, "two")
		sim:advance(5)
		local _, id = share(sim, 3, "Zed Darkmoon", nil, "three")
		sim:advance(175)
		all(sim, ZED, "three,two", "both notes")
		-- the text changes, and stops
		truthy(a(sim, 2).Blacklist:Edit(a(sim, 2).Blacklist:List()[1].id, "two, again"))
		sim:advance(120)
		all(sim, ZED, "two, again,three", "changed")
		truthy(GB(sim, 3):StopNote(id))
		sim:advance(120)
		all(sim, ZED, "two, again", "taken back")
		for i = 1, 5 do
			eq(#GB(sim, i):People(), 1)
			for _, rev in pairs(a(sim, i).Engine.Live.state.node.ledger.revs) do falsy(tostring(rev.b):find("Lir Ael") or tostring(rev.b):find("Only for me"), "client " .. i) end
		end
	end)

	it("taken off by an officer: gone for all, also from an old file of a member and of the author; a better note is taken", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 72 }
		local entry, id = share(sim, 2, "Zed Darkmoon", ZED, "a lie")
		sim:advance(120)
		all(sim, ZED, "a lie", "shared")
		sim:client(3):logout() sim:client(2):logout()             -- with the note in their files
		sim:advance(10)
		truthy(GB(sim, 1):TakeOff(id, "Not true"))
		sim:advance(120)
		all(sim, ZED, "", "taken off")
		sim:client(4):logout()
		login(sim, 3) login(sim, 2) login(sim, 4)
		sim:advance(600)
		all(sim, ZED, "", "after the old files")
		eq(a(sim, 2).Blacklist:Get(entry).why, "a lie", "the entry stays in the private list") isNil((GB(sim, 2):Note(a(sim, 2).Blacklist:Get(entry))))
		eq(#GB(sim, 1):TakenOff(), 1) eq(GB(sim, 1):TakenOff()[1].reason, "Not true") eq(#GB(sim, 3):TakenOff(), 0)
		-- what the author wrote elsewhere than here changes nothing until they press the button again (GBL-16)
		truthy(a(sim, 2).Blacklist:Edit(entry, "Left at the first boss"))
		sim:advance(120)
		all(sim, ZED, "", "nothing by itself")
		truthy(GB(sim, 2):Share(entry))
		sim:advance(120)
		all(sim, ZED, "Left at the first boss", "the better note")
	end)

	it("what a former officer took off stays off: a present one confirms it, also for who comes later", function()
		local sim = guild{ clients = 5, officers = { 1, 2 }, offline = { 5 }, seed = 73 }
		local _, id = share(sim, 3, "Zed Darkmoon", ZED, "a lie")
		sim:advance(90)
		truthy(GB(sim, 2):TakeOff(id, "Not true"))
		sim:advance(120)
		setRank(sim, 2, 3)
		sim:advance(1200)
		all(sim, ZED, "", "after the demotion")
		sim:client(2):logout()
		login(sim, 5)
		sim:advance(1200)
		all(sim, ZED, "", "and for a newcomer")
		eq(#GB(sim, 1):TakenOff(), 1)
		local ok, why = GB(sim, 5):TakeOff(id, "x")
		isNil(ok) eq(why, "authority")
	end)

	it("two computers of one player: one note, the newest text, and either takes it back", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 74 }
		local c = sim:client(2)
		share(sim, 2, "Zed Darkmoon", ZED, "from the first")
		sim:advance(90)
		c:logout()
		local first, key = c.saved, assert(loadstring("return " .. c.saved.AzerothAccordVaultDB))().key
		local text, seed = a(sim, 1).Engine.Bytes.ToText, a(sim, 1).Hash.SHA256("the other computer")
		c.saved = { AzerothAccordVaultDB = ("{format=1,run='on',key={seed=%q,pk=%q,made='outside'}}"):format(text(seed), text(a(sim, 1).Ed25519.PublicKey(seed))) }
		login(sim, 2)
		ne(c.E.AzerothAccordVaultDB.key.pk, key.pk, "another key")
		sim:advance(180)
		eq(a(sim, 2).Blacklist:Count(), 0, "its private list is empty")
		truthy(sim:advanceUntil(function() return #GB(sim, 2):Own() == 1 end, 1200), "an officer says that the first key is the player's too")
		eq(#GB(sim, 2):Own(), 1, "and it knows what the player shares")
		share(sim, 2, "Zed Darkmoon", ZED, "from the second")
		sim:advance(120)
		all(sim, ZED, "from the second", "one note")
		c:logout()
		c.saved = first
		login(sim, 2)
		sim:advance(120)
		all(sim, ZED, "from the second", "the first computer is back")
		local entry = a(sim, 2).Blacklist:List()[1]
		local _, differs = GB(sim, 2):Note(entry)
		eq(entry.why, "from the first") eq(differs, true)
		eq(GB(sim, 2):Stop(entry.id), 1)
		sim:advance(120)
		all(sim, ZED, "", "taken back")
	end)

	it("an author who leaves takes the notes away at once, and brings them back", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 75 }
		share(sim, 2, "Zed Darkmoon", ZED, "two") sim:advance(5)
		share(sim, 3, "Zed Darkmoon", ZED, "three")
		sim:advance(120)
		all(sim, ZED, "three,two", "both")
		sim:client(2):logout()
		local gone = {}
		roster(sim, 2, function(members, i) for k, m in ipairs(members) do if m.name == sim:charName(2) then gone[i] = table.remove(members, k) break end end end)
		sim:advance(60)
		all(sim, ZED, "three", "gone with the author")
		roster(sim, 2, function(members, i) members[#members + 1] = gone[i] end)
		login(sim, 2)
		sim:advance(600)
		all(sim, ZED, "three,two", "back")
	end)
end)

describe("the clients of an older version (SPEC-31 §10, SPEC-29 §9.8)", function()
	-- One of before M33.1: the set has no line and no name.
	local function forget(c)
		local Sets = c:addon().Engine.Sets
		local name, code = Sets.Name, Sets.ByCode
		Sets.LIST[SET] = nil
		Sets.Name = function(n) if n == 52 then return 52 end return name(n) end
		Sets.ByCode = function(n) if n ~= 52 then return code(n) end end
	end
	local function off(M, i) if i == 4 then M.features.guildblacklist = false end end

	it("who does not know the set takes everything else and asks for the notes at its update", function()
		local sim = guild{ clients = 5, officers = { 1 }, offline = { 5 }, seed = 76, prepare = off }
		forget(sim:client(4))
		share(sim, 2, "Zed Darkmoon", ZED, "two")
		truthy(a(sim, 2).Store:Put("contacts", sim:client(2):guid(), { battleTag = "Two#1", account = "T2" }))
		sim:advance(180)
		eq((a(sim, 4).Store:Get("contacts", sim:client(2):guid()) or {}).battleTag, "Two#1", "everything else")
		eq(count(sim, 4), 0) eq(#GB(sim, 4):People(), 0)
		all(sim, ZED, "two", "the newer ones", 4)
		-- the older one is alone with a newcomer: the rest comes from it
		login(sim, 5)
		all(sim, ZED, "two", "a newcomer", 4)
		sim:client(4):logout()
		sim:client(4).Mock.world.features.guildblacklist = true
		login(sim, 4)
		sim:advance(180)
		all(sim, ZED, "two", "after the update")
	end)

	it("who has the set and not yet the switch shows and writes nothing, refuses nothing for good, and has the notes when it is on", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 77, prepare = off }
		local entry = a(sim, 4).Blacklist:Add({ name = "Kel Varn", guid = KEL, why = "mine" })
		local _, id = share(sim, 2, "Zed Darkmoon", ZED, "two")
		share(sim, 3, "Kel Varn", KEL, "a lie")
		sim:advance(120)
		truthy(GB(sim, 1):TakeOff(sim:client(3):guid() .. ":" .. KEL, "Not true"))
		sim:advance(120)
		eq(#GB(sim, 4):People(), 0) isNil((GB(sim, 4):Share(entry.id)))
		eq(a(sim, 4).Engine.Live.state.node.gate.nRefused, 0, "nothing is remembered as refused")
		sim:client(4):logout()
		sim:client(4).Mock.world.features.guildblacklist = true
		login(sim, 4)
		sim:advance(120)
		all(sim, ZED, "two", "the switch is on") all(sim, KEL, "", "both forms")
		eq(a(sim, 4).Store:Get(SET, id).w, "two")
		isNil((GB(sim, 4):Note(a(sim, 4).Blacklist:List()[1])), "its own old entry is still private")
	end)
end)
