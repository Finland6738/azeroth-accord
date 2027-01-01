-- The names in the files of this computer, in one form (M41.2; ADR 0065): the rule (Compat.SavedName, on AzerothLib-Client-1.0) against
-- the reader of the addon, the conversion of files that v1.0.4 really wrote (Tests/fixtures/saved_names_v104.lua), its copy, twice in a
-- row, stopped in the middle, the player who went back, a client with realms, and what is published before and after.
local function A() return AzerothAccord end
local function C() return AzerothAccord.Compat end
local function N() return AzerothAccord.SavedNames end
local function DB() return AzerothAccord.Config.db end

local KEY = "Forever/Accord"
local ME, ANNA, BRAM, CORA, ORSO, DORA = "Player-1-0000A001", "Player-1-00000A01", "Player-1-00000B0B", "Player-1-00000C0A", "Player-1-00000C0C", "Player-1-00000D0A"
local BELLA, CLEO, ANYA, LIRA = "Player-1-0000A002", "Player-1-0000A003", "Player-1-0000A004", "Player-1-00000E01"   -- two more of the account, one on the blacklist
local MINE, HIS = ME .. ":1", BRAM .. ":1"
local WHEN = 1767225700   -- a little after the files

local function files(which) return assert(loadstring(Mock.ReadFixture("saved_names_v104.lua")))()[which or "before"] end

-- opts: saved (a set of files), realms, size (more members, "Mem<i> Hill")
local function setup(opts)
	opts = opts or {}
	return function(M)
		M.features = { econ = true, auctionhouse = true, groups = true, groupfinder = true, personal = true }
		M.player.level, M.player.classFile, M.player.classId = 20, "PALADIN", 2
		if opts.realms then
			M.player.name = "Aria"
		else
			M.player.realm, M.player.name = "", "Aria Stone"
			local unitName = UnitName
			function UnitName(unit)
				if unitName(unit) == "Aria Stone" then return "Aria" end
				return unitName(unit)
			end
			function UnitFullName(unit) if unit == "player" then return "Aria", "Stone" end end
		end
		local members = {
			{ name = "Anna Bell", rank = 3, guid = ANNA, level = 20, class = "MAGE", online = true },
			{ name = "Bram Oak", rank = 3, guid = BRAM, level = 20, class = "WARRIOR", online = true },
			{ name = "Cora Moss-Lind", rank = 3, guid = CORA, level = 20, class = "PRIEST", online = true },
			{ name = "Orso", rank = 3, guid = ORSO, level = 20, class = "DRUID", online = true },
			{ name = "Dora Reed", rank = 3, guid = DORA, level = 20, class = "ROGUE", online = false },
		}
		M.guild.Set{ name = "Accord", myRank = 1, members = members }
		M.SetServerTime(WHEN)
		if opts.saved then
			for name, value in pairs(opts.saved) do _G[name] = value end
		end
	end
end

-- The tables of the files as v1.0.4 wrote them, put in place after the login: the modules have cleaned theirs meanwhile (no listing and no
-- bank request is in the Store of this client).
local function place(which)
	local f, db = files(which), DB()
	db.account.guilds[KEY], db.account.ahouse, db.personal.partners = f.AzerothAccordDB.guilds[KEY], f.AzerothAccordDB.ahouse, f.AzerothAccordPersonalDB.partners
	db.char.groups, db.char.namesBefore = f.AzerothAccordCharDB.groups, nil
	db.account.chars = f.AzerothAccordDB.chars
	for _, key in ipairs({ "chars", "inventory", "blacklist" }) do db.personal[key] = f.AzerothAccordPersonalDB[key] end
	return db.account.guilds[KEY], db
end

-- Every table as one text, in a fixed order.
local function text(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, out = {}, {}
	for k in pairs(value) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i, k in ipairs(keys) do out[i] = tostring(k) .. "=" .. text(value[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function all()
	local db = DB()
	db.account.guilds[KEY].lastSeen = nil   -- Data/GuildKey.lua writes it when somebody asks for the guild
	return text({ db.account.guilds[KEY], db.account.ahouse, db.personal.partners, db.char.groups, db.char.namesBefore,
		db.account.chars, db.personal.chars, db.personal.inventory, db.personal.blacklist })
end

---------------------------------------------------------------------------------------------------------------------
describe("the rule of the files", function()
	before_boot(setup())

	it("gives the whole name with Forever, and the reader gives it back", function()
		for _, form in ipairs({ "Anna Bell", "Anna-Bell", "Anna Bell-Forever", "Anna-Bell-Forever" }) do
			eq(C().SavedName(form), "Anna-Bell-Forever", form)
		end
		eq(C().WithoutForever("Anna-Bell-Forever"), "Anna Bell")
		eq(C().ShownName("Anna-Bell-Forever"), "Anna Bell")
		for _, name in ipairs({ "Anna Bell", "Zoë Ødegård", "Aria Stone", "Anna Forever", "Cora Moss" }) do
			eq(C().WithoutForever((C().SavedName(name, true))), name, "the same text back: " .. name)
			truthy(C().SameName(C().SavedName(name), name))
			truthy(C().SameName(name, name))
		end
		falsy(C().SameName("Anna-Bell-Forever", "Anna May"))
		falsy(C().SameName(nil, "Anna Bell"))
	end)

	it("leaves a name that is not sure as it is", function()
		for _, name in ipairs({ "Anna", "Anna-Forever", "Cora Moss-Lind", "Anna Bell-Hill", "", ANNA }) do
			local saved, why = C().SavedName(name)
			eq(saved, name)
			notNil(why, name)
			eq(C().WithoutForever(saved), name, "and reads it as before: " .. name)
		end
		isNil(C().SavedName(nil))
		eq(C().SavedName(Mock.SECRET), Mock.SECRET)
		eq(C().SavedName("Anna-Bell", true), "Anna-Bell", "exact: it would not read back as the same text")
	end)

	-- Two readers: where the library answers, the addon reads the same player. Where it does not, the addon's reader decides for the screen.
	it("never differs from the library where the library is sure", function()
		local Client, unsure = LibStub("AzerothLib-Client-1.0"), {}
		for _, name in ipairs({ "Anna Bell", "Anna-Bell", "Anna Bell-Forever", "Anna-Bell-Forever", "Anna", "Anna-Forever", "Anna Bell-Hill",
			"Cora Moss-Lind", "Zoë-Ødegård", "Aria Stone", "Anna Forever" }) do
			local shown, why = Client.ShownName(name)
			if shown and not why then eq(C().ShownName(name), shown, name) else unsure[#unsure + 1] = name end
		end
		deepEq(unsure, { "Anna", "Anna-Forever", "Anna Bell-Hill", "Cora Moss-Lind" })
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the files of v1.0.4", function()
	it("are not touched at the login, and are converted some seconds later", function()
		T.boot(setup({ saved = files() }))
		local data = DB().account.guilds[KEY]
		eq(data.officer.queue[1].name, "Anna Bell")
		eq(data.digest.roster[DORA], "Dora Reed")
		eq(N().state.runs, 0)
		Mock.Advance(N().START + 2)
		eq(N().state.runs, 1)
		eq(data.officer.queue[1].name, "Anna-Bell-Forever")
		eq(data.officer.namesBefore.queue[1], "Anna Bell")
		eq(DB().account.schemaVersion, files().AzerothAccordDB.schemaVersion, "v1.0.4 can still write them")
	end)

	it("wait for the end of a fight", function()
		T.boot(setup({ saved = files() }))
		Mock.world.inCombat = true
		Mock.Advance(N().START + 20)
		eq(DB().account.guilds[KEY].officer.queue[1].name, "Anna Bell")
		Mock.world.inCombat = false
		Mock.Advance(3)
		eq(DB().account.guilds[KEY].officer.queue[1].name, "Anna-Bell-Forever")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the conversion", function()
	before_boot(setup())

	it("brings each of the ten tables to one form and keeps what was there", function()
		Mock.Advance(20)
		local g, db = place()
		local app = text(db.char.groups.apps[MINE]["Anna Bell"])
		truthy(N():Run() > 0)
		eq(db.account.ahouse.scans.Forever.alliance.mine.who, "Aria-Stone-Forever")
		deepEq(g.digest.roster, { [ANNA] = "Anna-Bell-Forever", [BRAM] = "Bram-Oak-Forever", [CORA] = "Cora Moss-Lind", [DORA] = "Dora-Reed-Forever",
			[ORSO] = "Orso", [ME] = g.digest.roster[ME] })
		deepEq(g.bankreqNames, { [ANNA] = "Anna-Bell-Forever", [CORA] = "Cora-Moss-Forever" })   -- v1.0.4 had cut "-Lind" already
		eq(g.officer.queue[1].name, "Anna-Bell-Forever")
		eq(g.officer.queue[2].name, "Cora Moss-Lind")
		eq(g.officer.snap.m[DORA].n, "Dora-Reed-Forever")
		eq(g.officer.snap.m[CORA].n, "Cora Moss-Lind")
		eq(db.personal.partners[KEY].p[ANNA].n, "Anna-Bell-Forever")
		eq(db.personal.partners[KEY].p[ANNA].m, 50)
		local G = db.char.groups
		isNil(G.apps[MINE]["Anna Bell"])
		eq(text(G.apps[MINE]["Anna-Bell-Forever"]), app, "the request itself is the same")
		notNil(G.apps[MINE]["Cora Moss-Lind"])
		notNil(G.roles.Orso)
		isNil(G.declined[MINE]["Bram Oak"])
		eq(type(G.declined[MINE]["Bram-Oak-Forever"]), "number")
		eq(G.mine[HIS].leader, "Bram-Oak-Forever")
		-- the copies, each in the table that owns the data
		eq(db.account.ahouse.namesBefore.scans["Forever/alliance/mine"], "Aria Stone")
		eq(g.namesBefore.roster[DORA], "Dora Reed")
		eq(g.namesBefore.bankreqNames[ANNA], "Anna Bell")
		eq(g.officer.namesBefore.snap[DORA], "Dora Reed")
		eq(db.personal.partners[KEY].namesBefore.partners[ANNA], "Anna Bell")
		eq(text(db.char.namesBefore.apps[MINE .. "/Anna Bell"]), app)
		eq(db.char.namesBefore.mine[HIS], "Bram Oak")
		isNil(g.namesBefore.roster[CORA], "nothing changed, nothing to keep")
	end)

	it("changes nothing the second time, and loses the copy after thirty days", function()
		Mock.Advance(20)
		local g = place()
		N():Run()
		local first = all()
		eq(N():Run(), 0)
		eq(all(), first)
		Mock.SetServerTime(GetServerTime() + N().KEEP - 60)
		eq(N():Run(), 0)
		notNil(g.namesBefore)
		Mock.SetServerTime(GetServerTime() + 120)
		eq(N():Run(), 0)
		isNil(g.namesBefore) isNil(g.officer.namesBefore) isNil(DB().char.namesBefore) isNil(DB().account.ahouse.namesBefore)
		isNil(DB().personal.partners[KEY].namesBefore)
		eq(g.digest.roster[DORA], "Dora-Reed-Forever")
	end)

	it("stopped at any pause loses nothing, and the next one ends as if it had not stopped", function()
		Mock.Advance(20)
		local slice = N().SLICE
		N().SLICE = 1
		place()
		local pauses = 0
		N():Run(function() pauses = pauses + 1 end)
		local whole = all()
		truthy(pauses > 10)
		for stop = 1, pauses do
			local g, db = place()
			local n = 0
			falsy(pcall(function() N():Run(function() n = n + 1 if n == stop then error("stop") end end) end))
			-- every name is there, in one of the two forms
			for guid, name in pairs(files().AzerothAccordDB.guilds[KEY].digest.roster) do truthy(C().SameName(g.digest.roster[guid], name), name) end
			for guid, e in pairs(files().AzerothAccordDB.guilds[KEY].officer.snap.m) do truthy(C().SameName(g.officer.snap.m[guid].n, e.n), e.n) end
			eq(#A().OfficerOps:Entries(), 2)
			truthy(C().SameName(db.char.groups.mine[HIS].leader, "Bram Oak"))
			N():Run()
			eq(all(), whole, "stopped at pause " .. stop)
		end
		N().SLICE = slice
	end)

	it("joins the two forms of one player and keeps both in the copy", function()
		Mock.Advance(20)
		local _, db = place()
		local G, t = db.char.groups, GetServerTime()
		-- as the new version left them, before the player went back to v1.0.4
		G.apps[MINE]["Anna Bell"] = { r = "h", at = t - 10, guid = ANNA }
		G.apps[MINE]["Anna-Bell-Forever"] = { r = "d", rs = "dh", at = t - 90, guid = ANNA, c = "hello", l = 20, a = true }
		G.roles["Bram Oak"] = { r = "t", at = t - 90, joined = true }
		G.roles["Bram-Oak-Forever"] = { r = "d", at = t - 10 }
		G.declined[MINE]["Bram Oak"], G.declined[MINE]["Bram-Oak-Forever"] = t - 500, t - 20
		N():Run()
		deepEq(G.apps[MINE]["Anna-Bell-Forever"], { r = "h", at = t - 10, guid = ANNA, c = "hello", l = 20, a = true })
		isNil(G.apps[MINE]["Anna Bell"])
		deepEq(G.roles["Bram-Oak-Forever"], { r = "d", at = t - 10, joined = true })
		isNil(G.roles["Bram Oak"])
		eq(G.declined[MINE]["Bram-Oak-Forever"], t - 20, "the longer wait")
		local before = db.char.namesBefore
		deepEq(before.apps[MINE .. "/Anna Bell"], { r = "h", at = t - 10, guid = ANNA })
		deepEq(before.apps[MINE .. "/Anna-Bell-Forever"], { r = "d", rs = "dh", at = t - 90, guid = ANNA, c = "hello", l = 20, a = true })
		deepEq(before.roles["Bram Oak"], { r = "t", at = t - 90, joined = true })
		eq(before.declined[MINE .. "/Bram Oak"], t - 500)
		eq(N().state.joined, 3)
	end)

	it("goes on after the player used v1.0.4 again", function()
		Mock.Advance(20)
		local g, db = place("back")
		eq(g.officer.snap.m[ANNA].n, "Anna Bell", "v1.0.4 wrote its own form again")
		eq(db.personal.partners[KEY].p[ANNA].n, "Anna-Bell-Forever")
		truthy(N():Run() > 0)
		eq(g.officer.snap.m[ANNA].n, "Anna-Bell-Forever")
		for name in pairs(db.char.groups.roles) do truthy(name == "Orso" or name == "Anna-Bell-Forever", name) end
		for _, e in ipairs(g.officer.queue) do truthy(e.name == "Anna-Bell-Forever" or e.name == "Cora Moss-Lind", e.name) end
	end)

	it("drops the copy with the data it belongs to", function()
		Mock.Advance(20)
		local g, db = place()
		N():Run()
		A().AH.Clear()
		isNil(db.account.ahouse.namesBefore)
		db.personal.partners[KEY].p[BRAM] = nil
		A().Partners:Forget()
		deepEq(db.personal.partners[KEY].namesBefore.partners, { [ANNA] = "Anna Bell" })
		A().Officer:Purge()
		isNil(g.officer, "a demotion takes the officer's copy too")
	end)

	it("leaves a file of a newer version alone", function()
		Mock.Advance(20)
		local g = place()
		A().Config.readOnly.account = true
		N():Run()
		eq(g.officer.queue[1].name, "Anna Bell")
		eq(DB().char.groups.mine[HIS].leader, "Bram-Oak-Forever", "the other files have their own answer")
	end)

	it("keeps a copy of at most some 100 KB for a guild of 1,000", function()
		Mock.Advance(20)
		local g = place()
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x1000 + i)
			g.digest.roster[guid] = ("Member%d Longsurname"):format(i)
			g.officer.snap.m[guid] = { n = g.digest.roster[guid], r = 3, rn = "Member", l = 20, p = "" }
		end
		N():Run()
		local size = #text(g.namesBefore) + #text(g.officer.namesBefore)
		truthy(size < 110000, size)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The account's characters, My characters, the bags and the private blacklist (Q464).
describe("the tables with the realm beside the name", function()
	before_boot(setup())

	local function names()
		local db, out = DB(), {}
		for guid, e in pairs(db.account.chars.Forever) do out["account " .. guid] = e.name end
		for guid, e in pairs(db.personal.chars) do out["mine " .. guid] = e.name end
		for guid, e in pairs(db.personal.inventory.Forever) do out["bags " .. guid] = e.name end
		for id, e in ipairs(db.personal.blacklist.list) do out["bl " .. id] = e.name end
		return out
	end
	local AFTER = { ["bl 1"] = "Grim-Tusk-Forever", ["bl 2"] = "Lira-Vane-Forever", ["bl 3"] = "Nox" }
	for _, t in ipairs({ "account ", "mine ", "bags " }) do
		AFTER[t .. ME], AFTER[t .. BELLA], AFTER[t .. CLEO], AFTER[t .. ANYA] = "Aria-Stone-Forever", "Bella-Moor-Forever", "Cleo Moss-Lind", "Anya-Moor-Forever"
	end

	-- What the pages and the other modules get.
	local function read()
		local out = {}
		for _, c in ipairs(A().Accounts:OwnChars()) do out[#out + 1] = "account " .. c.name end
		for _, c in ipairs(A().Characters:List()) do out[#out + 1] = "mine " .. c.name end
		for _, c in ipairs(A().Inventory:Characters()) do out[#out + 1] = "bags " .. c.name end
		for _, e in ipairs(A().Blacklist:List()) do out[#out + 1] = A().BlacklistView.TipLines(e)[1] end
		out[#out + 1] = A().Todo:Who(BELLA).name
		return out
	end

	it("take the form of the files, keep the realm, and are read as before", function()
		Mock.Advance(20)
		local _, db = place()
		local before = read()
		eq(before[1], "account Aria Stone")
		N():Run()
		deepEq(names(), AFTER)
		deepEq(read(), before)
		eq(db.personal.chars[BELLA].realm, "Forever")
		eq(db.personal.blacklist.list[1].realm, "Forever")
		eq(db.account.chars.Forever[BELLA].nameBefore.name, "Bella Moor")
		isNil(db.account.chars.Forever[CLEO].nameBefore)
		eq(N():Run(), 0)
		Mock.SetServerTime(GetServerTime() + N().KEEP + 60)
		eq(N():Run(), 0)
		for _, map in ipairs({ db.account.chars.Forever, db.personal.chars, db.personal.inventory.Forever, db.personal.blacklist.list }) do
			for _, e in pairs(map) do isNil(e.nameBefore) end
		end
		deepEq(names(), AFTER)
	end)

	it("the blacklist finds the same players", function()
		Mock.Advance(20)
		place()
		N():Run()
		local B = A().Blacklist
		local function match(name, guid) local e, maybe = B:Match({ name = name, guid = guid }) return e and e.id, maybe end
		for _, form in ipairs({ "Grim Tusk", "grim-tusk", "Grim-Tusk-Forever" }) do
			local id, maybe = match(form) eq(id, 1, form) falsy(maybe)
		end
		local id, maybe = match("Grim") eq(id, 1) truthy(maybe)
		id, maybe = match("Nox Vale") eq(id, 3) truthy(maybe)
		eq((match("Somebody Else", LIRA)), 2)
		isNil(match("Lira Moss"))
		local e, why, old = B:Add({ name = "Grim Tusk", why = "again" })
		isNil(e) eq(why, "exists") eq(old.id, 1)
		e = B:Add({ name = "Odd Fellow", why = "asked for gold" })
		eq(e.name, "Odd-Fellow-Forever") eq(B.NameOf(e), "Odd Fellow")
	end)

	it("new writes have the form, and a login changes nothing again", function()
		Mock.Advance(20)
		local _, db = place()
		N():Run()
		A().Accounts:RegisterSelf() A().Characters:RecordSelf()
		deepEq(names(), AFTER)
		db.account.chars.Forever[ME], db.personal.chars[ME] = nil, nil
		A().Accounts:RegisterSelf() A().Characters:RecordSelf()
		deepEq(names(), AFTER)
		eq(N():Run(), 0)
		-- the client gives the first name of another character: no rename
		local info = C().Player.InfoByGUID
		C().Player.InfoByGUID = function(guid) return guid == BELLA and { name = "Bella" } or nil end
		A().Accounts:Prune()
		eq(db.account.chars.Forever[BELLA].name, "Bella-Moor-Forever")
		C().Player.InfoByGUID = function(guid) return guid == BELLA and { name = "Berta" } or nil end
		A().Accounts:Prune()
		eq(db.account.chars.Forever[BELLA].name, "Berta", "a new first name is a new name")
		C().Player.InfoByGUID = info
		N():Run()
		eq(db.account.chars.Forever[BELLA].name, "Berta", "and the copy does not undo it")
	end)

	it("the surname that v1.0.4 dropped comes back from the copy", function()
		Mock.Advance(20)
		local _, db = place("back")
		eq(db.account.chars.Forever[BELLA].name, "Bella", "what v1.0.4 made of Bella-Moor-Forever")
		N():Run()
		deepEq(names(), AFTER)
	end)

	it("a name that would be too long for v1.0.4 stays as it is, and its entry is kept", function()
		Mock.Advance(20)
		local _, db = place()
		local long = ("A"):rep(20) .. " " .. ("b"):rep(20)   -- 41 bytes, 49 in the form of the files
		db.personal.chars[BELLA].name, db.account.chars.Forever[BELLA].name = long, long
		N():Run()
		eq(db.personal.chars[BELLA].name, long)
		eq(db.account.chars.Forever[BELLA].name, long)
		A().Characters:Clean()
		notNil(db.personal.chars[BELLA])
		local most = ("A"):rep(20) .. " " .. ("b"):rep(19)
		db.personal.chars[BELLA].name = most
		N():Run()
		eq(#db.personal.chars[BELLA].name, 48)
		A().Characters:Clean()
		eq(A().Characters:Get(BELLA).name, most)
	end)

	it("the backup has the text of before, and what comes back from it has the form", function()
		Mock.Advance(20)
		place()
		local function content() local c = A().Backup:Content() c.made = nil return text({ c.account.chars, c.personal }) end
		local before = content()
		truthy(before:find("name=Bella Moor", 1, true))
		N():Run()
		eq(content(), before)
		local c = A().Backup:Content()
		local _, db = place()
		N():Run()
		db.account.chars.Forever[BELLA], db.personal.blacklist.list[1] = nil, nil
		eq(A().Backup:Preview(c).added[1].name, "Bella Moor")
		truthy(A().Backup:Apply(c))
		eq(db.account.chars.Forever[BELLA].name, "Bella-Moor-Forever")
		eq(A().Blacklist:Match({ name = "Grim Tusk" }).name, "Grim-Tusk-Forever")
	end)

	it("a real realm beside the name keeps the name", function()
		Mock.Advance(20)
		local _, db = place()
		db.account.chars.Realm = { [ORSO] = { name = "Orso Bruno", seen = 1, added = 1 } }
		db.personal.chars[ORSO] = { name = "Orso Bruno", realm = "Realm", seen = 1, added = 1 }
		N():Run()
		eq(db.account.chars.Realm[ORSO].name, "Orso Bruno")
		eq(db.personal.chars[ORSO].name, "Orso Bruno")
		eq(C().PairName("Anna-Bell-Forever", "Realm"), "Anna-Bell-Forever")
	end)
end)

-- The signed records made of them: the account's own record, the note of the guild's blacklist and its id.
describe("what is signed from the tables with the realm beside the name", function()
	local function signed(convert, early)
		T.boot(function(M)
			setup()(M)
			M.useEngine, M.features = true, { personal = true, guildblacklist = true }
		end)
		Mock.Advance(40)
		place()
		if convert then truthy(N():Run() > 0) end
		local GB, B, out = A().GuildBlacklist, A().Blacklist, {}
		local real = C().Player.NoRealms
		if early then C().Player.NoRealms = function() return false end end   -- the client has not said yet that there are no realms
		local rec = A().Accounts:BuildRecord()
		rec.token = nil
		out[1] = text(rec)
		C().Player.NoRealms = real
		for _, id in ipairs({ 1, 2 }) do
			local note, why = GB:Share(id)
			truthy(note, why)
			out[#out + 1] = note.id .. " " .. text({ note.n, note.r, note.g, note.w })
			eq(GB:Note(B:Get(id)).id, note.id)
		end
		local held = #GB:Own()
		truthy(B:Edit(1, "another reason"))
		eq(#GB:Own(), held, "the same note, not a second one")
		local note = GB:Note(B:Get(1))
		out[#out + 1] = note.id .. " " .. text({ note.n, note.r, note.g, note.w })
		truthy(B:Remove(1))
		eq(#GB:Own(), held - 1, "the note goes with the entry")
		return out
	end

	it("is the same text before and after, also before the client has answered", function()
		local before = signed(false)
		local whole = table.concat(before, "\n")
		for _, part in ipairs({ "name=Bella Moor", "name=Cleo Moss-Lind", "Grim Tusk", "Lira Vane" }) do truthy(whole:find(part, 1, true), part .. " in: " .. whole) end
		falsy(whole:find("-Forever", 1, true), whole)
		deepEq(signed(true), before)
		deepEq(signed(true, true), before)
	end)

	-- The canonical text is what the engine hashes and signs. It is taken from the files of v1.0.4 before the pass has started, at every
	-- pause of the pass, and after it; each time the two notes are taken back and written anew.
	it("is the same bytes before the pass has started, while it is half done, and after it", function()
		local saved = files()
		T.boot(function(M)
			setup({ saved = saved })(M)
			M.useEngine, M.features = true, { personal = true, guildblacklist = true }
		end)
		Mock.Advance(5)
		local S, GB, B, Accounts = A().Store, A().GuildBlacklist, A().Blacklist, A().Accounts
		GB.WRITES_PER_HOUR = 1000
		local canonical = A().Engine.Revision.Canonical
		local function bytes()
			local out = { (assert(canonical(Accounts:BuildRecord()))) }
			for _, id in ipairs({ 1, 2 }) do
				local old = GB:Note(B:Get(id))
				if old then truthy(GB:StopNote(old.id)) end
				local note, why = GB:Share(id)
				truthy(note, why)
				out[#out + 1] = note.id .. " " .. canonical({ n = note.n, r = note.r, g = note.g, w = note.w })
			end
			return out
		end
		eq(N().state.runs, 0, "the pass has not started")
		eq(DB().account.chars.Forever[BELLA].name, "Bella Moor")
		local before = bytes()
		truthy(before[1]:find("Bella Moor", 1, true))
		truthy(before[2]:find("Grim Tusk", 1, true))
		truthy(Accounts:Publish() or S:Get("accounts", ME))
		local _, again = Accounts:Publish()
		eq(again, "unchanged")
		local stamp = S:Get("accounts", ME).rev

		local slice, pauses, mixed = N().SLICE, 0, 0
		N().SLICE = 1
		local function forms()   -- how many of the names that go into the records have the new form
			local n = 0
			for _, e in pairs(DB().account.chars.Forever) do if e.name:find("-Forever", 1, true) then n = n + 1 end end
			for _, e in ipairs(DB().personal.blacklist.list) do if e.name:find("-Forever", 1, true) then n = n + 1 end end
			return n
		end
		N():Run(function()
			pauses = pauses + 1
			if forms() > 0 and forms() < 5 then mixed = mixed + 1 end
			deepEq(bytes(), before, "pause " .. pauses)
			local _, why = Accounts:Publish()
			eq(why, "unchanged", "nothing new to sign at pause " .. pauses)
		end)
		N().SLICE = slice
		truthy(mixed >= 4, mixed)
		eq(forms(), 5)
		deepEq(bytes(), before)
		Mock.Advance(N().START + 5)   -- and the pass of the login
		deepEq(bytes(), before)
		eq(select(2, Accounts:Publish()), "unchanged")
		eq(S:Get("accounts", ME).rev, stamp)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The text of the backup: made by v1.0.4, made here after the conversion, and made by v1.0.4 on converted files (the player went back).
describe("a backup of v1.0.4 and one made after the conversion", function()
	before_boot(setup())

	local function people()
		local db, out, n = DB(), {}, 0
		for realm, list in pairs(db.account.chars) do
			for guid, e in pairs(list) do out[#out + 1] = realm .. " " .. guid .. " " .. e.name .. " " .. tostring(e.level) .. " " .. tostring(e.classID) n = n + 1 end
		end
		local list = {}
		for _, e in pairs(db.personal.blacklist and db.personal.blacklist.list or {}) do list[#list + 1] = e.name .. " " .. e.realm .. " " .. tostring(e.guid) .. " " .. e.why end
		table.sort(out) table.sort(list)
		return { chars = out, blacklist = list }, n, #list
	end

	it("restore to the same characters and the same blacklist, with no entry twice", function()
		Mock.Advance(20)
		local Backup, db = A().Backup, DB()
		place()
		N():Run()
		local own = assert(Backup:Export())
		local converted = people()
		local texts = { ["v1.0.4"] = files("backup"), new = own, ["v1.0.4 after going back"] = files("backupBack") }
		local function import(text, why)
			local content, no = Backup.Decode(text)
			truthy(content, no)
			local summary, refused = Backup:Apply(content)
			truthy(summary, why .. ": " .. tostring(refused))
			return summary
		end

		-- a computer without them: only the character itself is there
		local results = {}
		for name, text in pairs(texts) do
			db.account.chars, db.personal.blacklist = {}, nil
			A().Accounts:RegisterSelf()
			A().Blacklist:Reset()
			local s = import(text, name)
			eq(s.chars, 3, name) eq(s.blacklist, 3, name)
			results[name] = people()
			-- the other texts on top of it
			for other, more in pairs(texts) do
				s = import(more, other .. " after " .. name)
				eq(s.chars, 0, other .. " after " .. name) eq(s.blacklist, 0, other .. " after " .. name)
			end
			local now, chars, entries = people()
			deepEq(now, results[name]) eq(chars, 4) eq(entries, 3)
			N():Run()
			deepEq((people()), results[name], "already in the form of the files")
		end
		deepEq(results["v1.0.4"], converted)
		deepEq(results.new, converted)
		deepEq(results["v1.0.4 after going back"], converted)

		-- on the files as they are, converted or not
		for _, convert in ipairs({ true, false }) do
			for name, text in pairs(texts) do
				place()
				A().Blacklist:Reset()
				if convert then N():Run() end
				local s = import(text, name)
				eq(s.chars, 0, name) eq(s.blacklist, 0, name)
				N():Run()
				deepEq((people()), converted, name)
			end
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a client with realms", function()
	it("changes nothing and writes names as before", function()
		T.boot(setup({ saved = files(), realms = true }))
		Mock.Advance(60)
		eq(N().state.runs, 0)
		local g = place()
		local before = all()
		eq(N():Run(), 0)
		eq(all(), before)
		eq(g.officer.queue[1].name, "Anna Bell")
		for _, name in ipairs({ "Anna", "Anna-Realm", "Anna-Other Realm", "Anna Bell" }) do eq(C().SavedName(name), name) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- A request from its arrival to the answer, for a name that keeps its form: with realms, and a name that is not sure.
describe("a request whose name has one form only", function()
	local function request(opts, name)
		T.boot(setup(opts))
		Mock.Advance(20)
		local G, id = A().Groups, ME .. ":7"
		A().Store:Records("groups")[id] = { id = id, author = ME, rev = 1, time = GetServerTime(), kind = "dungeon", act = 36, min = 15, max = 25, size = 5,
			have = 1, need = { t = 1, h = 1, d = 2 }, created = GetServerTime(), ends = GetServerTime() + 7200, status = "open", lr = "t" }
		local function ask(k) A().Bus:Emit("NET_MESSAGE", { t = "GAPP", g = id, k = k, r = "d", l = 20, a = 1 }, name, "WHISPER") end
		ask("apply")
		eq(#G:Applicants(id), 1)
		eq(G:Applicants(id)[1].name, name)
		notNil(DB().char.groups.apps[id][name], "saved as it is")
		ask("apply")
		eq(#G:Applicants(id), 1)
		ask("cancel")
		eq(#G:Applicants(id), 0)
		ask("apply")
		truthy(G:Decline(id, name))
		eq(#G:Applicants(id), 0)
		eq(type(DB().char.groups.declined[id][name]), "number")
		ask("apply")
		eq(#G:Applicants(id), 0, "the wait after a No")
	end

	it("with realms", function() request({ realms = true }, "Orso") end)
	it("without realms, a first name alone", function() request({}, "Orso") end)
	it("without realms, a surname with a hyphen", function() request({}, "Cora Moss-Lind") end)
end)

---------------------------------------------------------------------------------------------------------------------
-- What leaves this computer, from the same files, before the conversion and after it.
describe("what is published", function()
	before_boot(setup())

	local function capture()
		local out, Tr = {}, A().Transport
		Tr.Send = function(_, dist, msg, opts) out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target, key = opts and opts.key } return true end
		return out
	end

	-- The officer's observation, the bank, the commands and the whispers of the group finder on the files as they are now.
	local function publish(g)
		local out = {}
		g.officer.pend = nil
		local rows = {}
		for _, row in ipairs((A().Timeline.ReadRoster())) do if row.guid ~= DORA then rows[#rows + 1] = row end end
		eq((A().Timeline:Observe(rows, GetServerTime(), true)), "applied")
		for _, p in ipairs(g.officer.pend or {}) do out[#out + 1] = text(p.ev) end
		for _, guid in ipairs({ ANNA, CORA, "Player-1-0000FFFF" }) do out[#out + 1] = "bank " .. tostring(A().BankRequests:NameOf({ requester = guid })) end
		g.bankreqNames["Player-1-0000FFFF"] = nil
		for _, e in ipairs(A().OfficerOps:Entries()) do out[#out + 1] = A().OfficerOps.Command(e) end
		local sent, real = {}, A().Transport.Send
		sent = capture()
		local listing = { id = MINE, author = ME, rev = 1, time = GetServerTime(), kind = "dungeon", act = 36, min = 15, max = 25, size = 5, have = 1,
			need = { t = 1, h = 1, d = 2 }, created = GetServerTime(), ends = GetServerTime() + 7200, status = "open", lr = "t" }
		A().Store:Records("groups")[MINE] = listing
		for _, a in ipairs(A().Groups:Applicants(MINE)) do out[#out + 1] = "applicant " .. text(a) end
		truthy(A().Groups:Decline(MINE, "Anna Bell", "sorry"))
		falsy(A().Groups:CanMessage(MINE, "Anna Bell"))
		truthy(A().Groups:Withdraw(HIS))
		truthy(A().Groups:Close(MINE))
		for _, m in ipairs(sent) do if m.msg.t == "GAPP" then out[#out + 1] = text(m) end end
		A().Transport.Send = real
		A().Store:Records("groups")[MINE] = nil
		return out
	end

	it("is the same text before and after", function()
		Mock.Advance(20)
		local function prepare()
			local g = place()
			g.bankreqNames["Player-1-0000FFFF"] = "Dora Reed"   -- one who is not in the roster any more
			return g
		end
		local before = publish(prepare())
		local g = prepare()
		truthy(N():Run() > 0)
		eq(g.bankreqNames["Player-1-0000FFFF"], "Dora-Reed-Forever")
		local after = publish(g)
		deepEq(after, before)
		local whole = table.concat(after, "\n")
		for _, part in ipairs({ "n=Dora Reed", "bank Dora Reed", "/gpromote Anna Bell", "/gremove Cora Moss-Lind", "target=Anna Bell", "target=Bram Oak" }) do
			truthy(whole:find(part, 1, true), part .. " in: " .. whole)
		end
		falsy(whole:find("Forever", 1, true), whole)
	end)

	it("new entries are written in the form of the files and read as the roster writes them", function()
		Mock.Advance(20)
		local g, db = place()
		N():Run()
		local O, G = A().OfficerOps, A().Groups
		local e = O:Add({ g = DORA, name = "Dora Reed", op = "demote", fromRank = 3, toRank = 4 })
		eq(e.name, "Dora-Reed-Forever")
		eq(O.Command(e), "/gdemote Dora Reed")
		eq(A().OfficersView.QueueText(e, "name"), "Dora Reed")
		local id = ME .. ":7"
		A().Store:Records("groups")[id] = { id = id, author = ME, rev = 1, time = GetServerTime(), kind = "dungeon", act = 36, min = 15, max = 25, size = 5,
			have = 1, need = { t = 1, h = 1, d = 2 }, created = GetServerTime(), ends = GetServerTime() + 7200, status = "open", lr = "t" }
		local function ask(k, r) A().Bus:Emit("NET_MESSAGE", { t = "GAPP", g = id, k = k, r = r, l = 20, a = 1 }, "Anna Bell", "WHISPER") end
		ask("apply", "d")
		notNil(db.char.groups.apps[id]["Anna-Bell-Forever"])
		eq(G:Applicants(id)[1].name, "Anna Bell")
		ask("cancel")
		eq(#G:Applicants(id), 0)
		ask("apply", "d")
		truthy(G:CanMessage(id, "Anna Bell"))
		truthy(G:Decline(id, "Anna Bell"))
		eq(G:CheckRequest(A().Store:Get("groups", id), { r = "d", l = 20 }, { name = "Anna Bell", guid = ANNA }), "decline", "the wait counts")
		A().Partners.Fold(db.personal.partners[KEY].p, { [DORA] = { [20200103] = { [ME] = 5 } } }, 0, 20200103, function() return "Dora Reed", "ROGUE" end)
		eq(db.personal.partners[KEY].p[DORA].n, "Dora-Reed-Forever")
		-- the snapshot that is in the form of the files is not made again when nothing changed
		local entry = g.officer.snap.m[ANNA]
		A().Timeline:Observe((A().Timeline.ReadRoster()), GetServerTime(), true)
		eq(g.officer.snap.m[ANNA], entry)
	end)
end)
