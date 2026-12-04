-- The registry of the account's characters (M19.1; SPEC-23 §3): one entry per GUID in its own SavedVariables file
-- (AzerothAccordPersonalDB), filled by a login with no window open; two characters of two factions, one outside the
-- guild; the parts the Personal modules register with their age; the seed from what Accord knew before; the clean-up of
-- broken entries; hiding and deleting a character, a guild or a realm; the switch "personal"; nothing of it is sent.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function personal() return AzerothAccord.Config.db.personal end

local ME, HORDE, OLD = "Player-1-0000A001", "Player-1-0000B002", "Player-1-0000C003"
local KEY = "TestRealm/Accord"
local DAY = 86400

local function setup(features)
	return function(M)
		M.features = features or { personal = true, econ = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.containers.Set(0, {})   -- every character has a backpack: with no bag slot at all nothing is read (#563)
		M.player.name, M.player.level = "Aria", 42
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 42, class = "PALADIN", online = true },
		} }
	end
end

-- Logs out and in again with the Horde character of the same account, outside any guild.
local function asHorde()
	Mock.Relog(3600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = HORDE, "Grom", 17
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Horde", "Orc", "Orc", 2
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		Mock.guild.Leave()
	end)
	Mock.Advance(5)
end

local function byGUID(list)
	local out = {}
	for _, c in ipairs(list) do out[c.guid] = c end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("a login with no window open (the criterion of M19.1)", function()
	before_boot(setup())

	it("fills the registry for two characters of two factions without any view", function()
		Mock.Advance(5)
		local me = R():Get(ME)
		notNil(me, "the logged-in character is in the registry")
		eq(me.faction, "Alliance"); eq(me.classFile, "PALADIN"); eq(me.race, "Human"); eq(me.level, 42)
		eq(me.realm, "TestRealm"); eq(me.guild, KEY); truthy(me.seen)
		asHorde()
		local list = byGUID(R():List())
		notNil(list[ME], "the first character is still there")
		local horde = list[HORDE]
		notNil(horde, "the second character joined it")
		eq(horde.faction, "Horde"); eq(horde.race, "Orc"); eq(horde.classFile, "WARRIOR"); eq(horde.level, 17)
		eq(horde.guild, "", "no guild")
		eq(list[ME].guild, KEY, "the other's guild is as it last read it")
		eq(R():List()[1].guid, HORDE, "the logged-in character first")
		isNil(A().Window.frame, "no window was ever built")
	end)

	it("keeps it in its own file, apart from the guild data", function()
		Mock.Advance(5)
		Mock.Reload()
		Mock.Advance(1)
		truthy(Mock.savedText.AzerothAccordPersonalDB:find(ME, 1, true), "written to AzerothAccordPersonalDB")
		falsy(Mock.savedText.AzerothAccordDB:find("Human", 1, true), "nothing of it in AzerothAccordDB")
		notNil(R():Get(ME), "read back after /reload")
	end)

	it("follows a level-up, a change of guild and the logout", function()
		Mock.Advance(5)
		Mock.player.level = 43
		Mock.Fire("PLAYER_LEVEL_UP", 43)
		eq(R():Get(ME).level, 43)
		Mock.Advance(600)
		Mock.guild.Leave()
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
		eq(R():Get(ME).guild, "")
		local before = R():Get(ME).seen
		Mock.Advance(60)
		Mock.Fire("PLAYER_LOGOUT")
		truthy(R():Get(ME).seen > before, "seen at the logout")
	end)

	it("sends nothing", function()
		Mock.Advance(60)
		Mock.chat.ClearSent()
		R():RecordSelf()
		R():SetPart(ME, "money", { copper = 1 })
		personal().chars[HORDE] = { name = "Grom", realm = "TestRealm" }
		R():Hide(HORDE, true)
		R():Delete(HORDE)
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
	end)
end)

describe("the guild's name that comes late", function()
	before_boot(function(M)
		setup()(M)
		M.guild.Set{ name = "Accord", myRank = 3, late = true, members = {} }
	end)

	it("is read again until it arrives", function()
		R():RecordSelf()
		isNil(R():Get(ME).guild, "unknown, not 'no guild'")
		Mock.Advance(120)
		eq(R():Get(ME).guild, KEY)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the parts of the Personal modules", function()
	before_boot(setup())

	it("the inventory registers bags, bank and mail with their time; a stored part has its own", function()
		Mock.Advance(5)
		local ages = {}
		for _, a in ipairs(R():Ages(ME)) do ages[a.part] = a end
		notNil(ages.bags.at, "the bags were read at login")
		isNil(ages.bank.at, "the bank never read")
		isNil(ages.mail.at, "the mailbox never read")
		truthy(R():SetPart(ME, "money", { copper = 12345 }))
		local data, at = R():Part(ME, "money")
		eq(data.copper, 12345); eq(at, GetServerTime())
		Mock.Advance(3 * DAY)
		eq(R().Age(at), 3 * DAY)
		isNil(R().Age(nil), "never read")
		local names = {}
		for _, p in ipairs(R():Parts()) do names[p.name] = p.reads end
		truthy(names.bags and names.bank and names.mail)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the characters Accord knew before M19", function()
	before_boot(function(M)
		setup()(M)
		M.containers.Set(0, { { 2589, 3 } })
	end)

	it("are seeded once from the account's list and the inventory, without a faction it never read", function()
		local account = A().Config.db.account
		account.chars.TestRealm = account.chars.TestRealm or {}
		account.chars.TestRealm[OLD] = { name = "Oldie Stone", classID = 8, level = 60, added = 1, seen = 100, guild = "" }
		account.inventory = { TestRealm = { [OLD] = { name = "Oldie Stone", faction = "Horde", bags = { [2589] = 1 } } } }
		Mock.Advance(5)
		local old = R():Get(OLD)
		notNil(old)
		eq(old.name, "Oldie Stone"); eq(old.level, 60); eq(old.faction, "Horde"); eq(old.guild, "")
		truthy(personal().seeded)
		R():Delete(OLD)
		Mock.Reload()
		Mock.Advance(5)
		isNil(R():Get(OLD), "a deleted character is not seeded again")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("clean-up, hiding and deleting", function()
	before_boot(setup())

	it("drops broken entries and fields at login", function()
		Mock.Advance(5)
		local chars = personal().chars
		chars["not a guid"] = { name = "X" }
		chars[OLD] = { name = "" }
		chars[HORDE] = { name = "Grom", realm = "TestRealm", faction = "Pirates", level = "ten", seen = GetServerTime() + DAY,
			parts = { bags = "x", money = { at = "soon" }, rep = { at = 5 } } }
		truthy(R():Clean() >= 5)
		isNil(chars["not a guid"]); isNil(chars[OLD])
		local h = chars[HORDE]
		eq(h.name, "Grom"); isNil(h.faction); isNil(h.level); eq(h.seen, GetServerTime(), "a future time is clamped")
		isNil(h.parts.bags); isNil(h.parts.money); eq(h.parts.rep.at, 5)
	end)

	it("hides a character, a guild or a realm and shows it again", function()
		Mock.Advance(5)
		personal().chars[HORDE] = { name = "Grom", realm = "Other", guild = "Other/Horde Guild" }
		eq(#R():List(), 2)
		R():Hide(HORDE, true)
		eq(#R():List(), 1); eq(#R():List({ hidden = true }), 2)
		truthy(R():Get(HORDE).hidden)
		R():Hide(HORDE, false)
		R():HideGuild("Other/Horde Guild", true)
		eq(#R():List(), 1)
		R():HideGuild("Other/Horde Guild", false)
		R():HideRealm("Other", true)
		eq(#R():List(), 1)
		R():HideRealm("Other", false)
		eq(#R():List(), 2)
	end)

	it("deletes a character with what the modules kept of it, never the logged-in one", function()
		Mock.Advance(5)
		local account = A().Config.db.account
		A().Accounts:RegisterSelf()
		account.chars.TestRealm[HORDE] = { name = "Grom", classID = 1, level = 17, added = 1 }
		account.inventory = { TestRealm = { [HORDE] = { name = "Grom", bags = { [2589] = 1 }, bagsAt = 1 } } }
		personal().chars[HORDE] = { name = "Grom", realm = "TestRealm" }
		local ok, why = R():Delete(ME)
		falsy(ok); eq(why, "self")
		truthy(R():Delete(HORDE))
		isNil(R():Get(HORDE))
		isNil(account.inventory, "moved to the personal file (M19.3)")
		isNil(A().Config.db.personal.inventory.TestRealm[HORDE], "the inventory forgot it")
		isNil(account.chars.TestRealm[HORDE], "the account's list the guild sees forgot it")
		notNil(account.chars.TestRealm[ME])
	end)

	it("deletes a guild's or a realm's characters", function()
		Mock.Advance(5)
		local chars = personal().chars
		chars[HORDE] = { name = "Grom", realm = "Other", guild = "Other/Horde Guild" }
		chars[OLD] = { name = "Oldie", realm = "Other", guild = "" }
		eq(R():DeleteGuild("Other/Horde Guild"), 1)
		eq(R():DeleteRealm("TestRealm"), 0, "only the logged-in character is there")
		eq(R():DeleteRealm("Other"), 1)
		eq(#R():List(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch and the demo", function()
	before_boot(setup({ econ = true, personal = false }))   -- shipped on since M19.7

	it("off: nothing is read or written", function()
		Mock.Advance(5)
		falsy(R().Enabled())
		eq(#R():List(), 0)
		isNil(R():RecordSelf())
		eq(next(personal().chars), nil)
	end)
end)

describe("in the demo", function()
	before_boot(setup())

	it("nothing is written", function()
		Mock.Advance(5)
		local before = R():Get(ME).level
		A().Demo:Enter()
		truthy(A().Demo:IsActive())
		Mock.Fire("PLAYER_LEVEL_UP", 50)
		A().Demo:Exit()
		eq(R():Get(ME).level, before)
	end)
end)
