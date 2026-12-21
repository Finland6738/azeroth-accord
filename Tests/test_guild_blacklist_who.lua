-- Who is who on the shared blacklist (M33.1; SPEC-31 §4, GBL-10 to GBL-13, GBL-18, GBL-19): by GUID, else by the whole name; a rename, an
-- old name taken by another player, a first name alone; the notes of several members in one row; a listed player who joins and leaves the
-- guild; an author who leaves. One client whose modules are on the new engine.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Blacklist end
local function GB() return AzerothAccord.GuildBlacklist end
local function S() return AzerothAccord.Store end
local SET, DAY = "bnotes", 86400
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ZED, KEL = "Player-1-000002ED", "Player-1-00000CE1"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }

-- `forever`: a client without realms, where a whole name has two words.
local function setup(rank, forever)
	return function(M)
		M.useEngine, M.features = true, { personal = true, guildblacklist = true }
		if forever then M.player.realm = "" end
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local function take(author, about, name, why, more)
	local rec = { id = author .. ":" .. about, author = author, rev = 1, time = GetServerTime(), n = name, r = A().Compat.Player.RealmKey(), w = why or "He left",
		g = about:find("^Player") and about or nil }
	for k, v in pairs(more or {}) do rec[k] = v end
	truthy(S():Accept(SET, rec, { sender = NAME[author], dist = "GUILD" }))
	Mock.Advance(2)
end
local function reread()
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
end
local function join(name, guid)
	table.insert(Mock.guild.members, { name = name, rank = 3, guid = guid, level = 60, class = "ROGUE", online = true })
	reread()
end
local function leave(guid)
	for i, m in ipairs(Mock.guild.members) do if m.guid == guid then table.remove(Mock.guild.members, i) break end end
	reread()
end
local function texts(row) local out = {} for i, n in ipairs(row and row.notes or {}) do out[i] = n.rec.w end return table.concat(out, ",") end

for _, forever in ipairs({ true, false }) do
	describe("who is who, " .. (forever and "on Forever" or "on a client with realms"), function()
		before_boot(setup(3, forever))

		it("by GUID: a rename changes nothing, and who takes the old name is not listed (GBL-12)", function()
			take(BOB, ZED, "Zed Darkmoon")
			notNil(GB():Match({ guid = ZED, name = "Zed Darkmoon" }))
			notNil(GB():Match({ guid = ZED, name = "Other Name" }), "renamed")
			notNil(GB():Match({ guid = ZED }))
			isNil(GB():Match({ guid = KEL, name = "Zed Darkmoon" }), "another player with that name")
			notNil(GB():Match({ name = "zed darkmoon" }), "who is known only by the whole name")
			isNil(GB():Match({ name = "Zed" })) isNil(GB():Match({ name = "Zed Dark" })) isNil(GB():Match({})) isNil(GB():Match(nil))
		end)

		it("without a GUID by the whole name, never by the first name (GBL-11)", function()
			take(BOB, "~0a1b2c3d", "Zed Darkmoon")
			notNil(GB():Match({ guid = KEL, name = "Zed Darkmoon" }))
			isNil(GB():Match({ guid = KEL, name = "Zed" })) isNil(GB():Match({ name = "Zed Brightmoon" }))
			-- the private list says "maybe" here
			truthy(B():Add({ name = "Lir Ael", why = "x" }))
			eq(select(2, B():Match({ name = "Lir" })), true)
		end)

		it("one player, several notes: one row, the newest first, no score (GBL-10)", function()
			take(BOB, ZED, "Zed Darkmoon", "first")
			take(EVE, "~0a1b2c3d", "ZED Darkmoon", "second")        -- the same whole name, without a GUID
			take(OFF, ZED, "New Name", "third")                     -- renamed since
			take(EVE, KEL, "Kel Varn", "other")
			local rows = GB():People()
			eq(#rows, 2)
			eq(rows[1].notes[1].rec.n, "Kel Varn")
			eq(texts(rows[2]), "third,second,first") eq(rows[2].notes[1].rec.n, "New Name") eq(rows[2].guid, ZED)
			eq(rows[2].notes[1].by, "Officer") eq(rows[2].notes[3].char, BOB) eq(rows[2].notes[1].own, false)
			for _, who in ipairs({ { guid = ZED }, { name = "Zed Darkmoon" }, { name = "New Name" } }) do eq(texts(GB():Match(who)), "third,second,first") end
		end)

		it("two players who had one name: a note without a GUID stands alone, and the name alone says nobody", function()
			take(BOB, ZED, "Zed Darkmoon", "first")
			take(EVE, KEL, "Zed Darkmoon", "second")
			eq(#GB():People(), 2)
			isNil(GB():Match({ name = "Zed Darkmoon" }))
			take(OFF, "~0a1b2c3d", "Zed Darkmoon", "third")
			eq(#GB():People(), 3)
			eq(texts(GB():Match({ guid = ZED, name = "Zed Darkmoon" })), "first")
		end)

		it("a listed player who joins is gone for members, and back when they leave (GBL-18)", function()
			take(BOB, ZED, "Zed Darkmoon") take(EVE, "~0a1b2c3d", "Kel Varn")
			eq(#GB():People(), 2)
			join("Zed Darkmoon", ZED) join("Kel Varn", KEL)
			eq(#GB():People(), 0) isNil(GB():Match({ guid = ZED, name = "Zed Darkmoon" })) isNil(GB():Match({ guid = KEL, name = "Kel Varn" }))
			notNil(S():Get(SET, BOB .. ":" .. ZED), "nothing is refused or thrown away")
			leave(ZED)
			eq(#GB():People(), 1) notNil(GB():Match({ guid = ZED }))
			leave(KEL)
			eq(#GB():People(), 2)
			-- a member who has the name of somebody listed by GUID: the name alone says nobody
			join("Zed Darkmoon", KEL)
			isNil(GB():Match({ name = "Zed Darkmoon" })) notNil(GB():Match({ guid = ZED }))
		end)

		it("a character that wrote and leaves takes the notes away (GBL-19)", function()
			take(BOB, ZED, "Zed Darkmoon", "first") take(EVE, ZED, "Zed Darkmoon", "second")
			leave(BOB)
			eq(texts(GB():People()[1]), "second")
			leave(EVE)
			eq(#GB():People(), 0) isNil(GB():Match({ guid = ZED }))
			join("Bob", BOB)
			eq(texts(GB():People()[1]), "first", "back")
		end)

		it("while the roster is not read nobody is shown", function()
			take(BOB, ZED, "Zed Darkmoon")
			local real = S().RosterReady
			S().RosterReady = function() return false end
			GB():Reset()
			eq(#GB():People(), 0) isNil(GB():Match({ guid = ZED }))
			local id = B():Add({ name = "Kel Varn", why = "x" }).id
			local e, why = GB():Share(id)
			isNil(e) eq(why, "roster", "perhaps a guildmate")
			S().RosterReady = real
			GB():Reset()
			eq(#GB():People(), 1)
		end)

		it("a name or a GUID that the game hides is not compared", function()
			take(BOB, ZED, "Zed Darkmoon")
			local old = issecretvalue
			issecretvalue = function(v) return v == "Zed Darkmoon" or v == ZED or old(v) end
			isNil(GB():Match({ guid = ZED, name = "Zed Darkmoon" }))
			issecretvalue = old
			notNil(GB():Match({ guid = ZED, name = "Zed Darkmoon" }))
		end)
	end)
end

describe("a name of one word", function()
	describe("on Forever is a first name", function()
		before_boot(setup(3, true))
		it("and is nobody's whole name, also between two notes; the GUID still says it", function()
			take(BOB, "~0a1b2c3d", "Zed", "first") take(EVE, "~0a1b2c3d", "Zed", "second")
			eq(#GB():People(), 2, "perhaps two players")
			isNil(GB():Match({ name = "Zed" })) isNil(GB():Match({ guid = ZED, name = "Zed" })) isNil(GB():Match({ name = "Zed Darkmoon" }))
			take(OFF, ZED, "Zed", "third")
			eq(texts(GB():Match({ guid = ZED, name = "Zed" })), "third")
			-- so a player shares no such note (Q335): with the GUID, from the target, the same name is fine, and the entry stays private until then
			local id = B():Add({ name = "Kel", why = "x" }).id
			local e, why = GB():Share(id)
			isNil(e) eq(why, "name") isNil((GB():Note(B():Get(id)))) eq(B():Get(id).why, "x")
			B():Seen("whisper", { guid = KEL, name = "Kel" })
			eq(B():Get(id).guid, KEL) isNil((GB():Note(B():Get(id))), "learning shares nothing")
			truthy(GB():Share(id)) eq(GB():Note(B():Get(id)).g, KEL)
		end)
	end)
	describe("with realms is a whole name", function()
		before_boot(setup(3))
		it("of that realm only, and can be shared", function()
			truthy(GB():Share(B():Add({ name = "Kel", why = "x" }).id))
			take(BOB, "~0a1b2c3d", "Zed")
			notNil(GB():Match({ name = "Zed" })) isNil(GB():Match({ name = "Zed-OtherRealm" }))
		end)
	end)
end)

describe("for an officer", function()
	before_boot(setup(1))
	it("a listed player who joined stays in the list, and says so", function()
		take(BOB, ZED, "Zed Darkmoon")
		isNil(GB():People()[1].joined)
		join("Zed Darkmoon", ZED)
		eq(#GB():People(), 1) eq(GB():People()[1].joined, true) eq(GB():Match({ guid = ZED }).joined, true)
	end)
end)

describe("two characters of one player (GBL-10)", function()
	before_boot(setup(3))
	it("have one note: the newest counts", function()
		local function account(guid, chars) return { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "TBOB", chars = chars } end
		local both = { { guid = BOB, name = "Bob" }, { guid = EVE, name = "Eve" } }
		for _, guid in ipairs({ BOB, EVE }) do truthy(S():Accept("accounts", account(guid, both), { sender = NAME[guid], dist = "GUILD" })) end
		A().Accounts:Rebuild()
		take(BOB, ZED, "Zed Darkmoon", "old") take(EVE, ZED, "Zed Darkmoon", "new")
		eq(texts(GB():People()[1]), "new")
		-- one of them changes the note of the other
		take(BOB, KEL, "Kel Varn", "Bob's")
		truthy(S():Accept(SET, { id = BOB .. ":" .. KEL, author = EVE, rev = 2, time = GetServerTime(), n = "Kel Varn", r = "TestRealm", g = KEL, w = "Eve's" },
			{ sender = "Eve", dist = "GUILD" }))
		Mock.Advance(1)
		eq(texts(GB():Match({ guid = KEL })), "Eve's")
	end)
end)

describe("the disk (SPEC-29 §8.7)", function()
	before_boot(setup(3))
	it("the notes of who left are on no disk after the days of grace, and nobody asks for them", function()
		take(BOB, ZED, "Zed Darkmoon") take(EVE, ZED, "Zed Darkmoon")
		leave(BOB)
		local node = A().Engine.Live.Facade().host.node
		local function held(guid) for _, rev in pairs(node.ledger.revs) do if rev.s == SET and rev.a == guid then return true end end return false end
		node.keep:Sweep()
		truthy(held(BOB), "the days of grace")
		Mock.StepClock(15 * DAY)
		node.keep:Sweep()
		falsy(held(BOB)) truthy(held(EVE))
		for writer in pairs(node.ledger.seals) do eq(#node.ledger:Missing(writer, 1), 0) end
		eq(#GB():People(), 1)
	end)
end)
