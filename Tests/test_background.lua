-- Gathering in the background (fix of 2026-11-28): a login where no Accord window is ever opened. The game's events
-- come in a realistic order: IsInGuild is true at once, but the guild's name, the roster and the club members arrive only
-- after somebody asks the server for the roster (Tests/mock/50_guild.lua `late`). Nothing here opens a view, the
-- Action Center or the profession window. Then: the guild is known, the character is saved, its `accounts` record goes
-- out with its alts and its profession levels, a second client sees the levels, and the background modules read a fresh
-- roster.
local function A() return AzerothAccord end
local function cfg() return AzerothAccord.Config.db.account end

local ME = "Player-1-0000A001"
local ALT = "Player-1-0000A002"
local BOB = "Player-1-00000B0B"
local KEY = "TestRealm/Accord"

local OWN = {
	{ name = "Alchemy", skillLine = 171, rank = 250, maxRank = 300 },
	{ name = "Herbalism", skillLine = 182, rank = 275, maxRank = 300 },
}

local function professions(M)
	M.tradeskill.own = { OWN[1], OWN[2] }
	M.tradeskill.skillLines = true   -- the levels come from C_SkillInfo, as on WoW Forever
end

local function lateGuild(M, extra)
	local config = { name = "Accord", myRank = 3, late = true,
		members = { { name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB } } }
	for k, v in pairs(extra or {}) do config[k] = v end
	M.guild.Set(config)
end

-- An alt of this account that logged in with the addon some days ago (in the account-wide list since then).
local function altLoggedInBefore()
	cfg().chars.TestRealm = cfg().chars.TestRealm or {}
	cfg().chars.TestRealm[ALT] = { name = "Altone", classID = 5, level = 20, added = 1, seen = GetServerTime() - 3 * 86400,
		guild = KEY, guildAt = GetServerTime() - 3 * 86400 }
end

local function byId(list)
	local out = {}
	for _, p in ipairs(list or {}) do out[p.id] = p end
	return out
end

describe("a login with no window open", function()
	before_boot(function(M)
		lateGuild(M)
		professions(M)
	end)

	it("the guild's name is not known at login, and arrives without any view asking for the roster", function()
		isNil(A().GuildKey:Current(), "nothing has arrived yet")
		eq(A().Roster.state.watchers, 0)
		Mock.Advance(30)
		eq(A().GuildKey:Current(), KEY)
		truthy(Mock.guild.requests >= 1, "the addon asked the server itself")
		notNil(cfg().guilds[KEY], "the guild's table is saved")
	end)

	it("saves the character, publishes its record with the alts and the profession levels", function()
		A().Accounts.AUTO = true   -- as in the game (the offline harness switches the automatic start off)
		altLoggedInBefore()
		Mock.Advance(60)
		notNil(cfg().chars.TestRealm[ME], "the own character is in the account's list")
		local rec = A().Store:Get("accounts", ME)
		notNil(rec, "the own record was published")
		local listed = {}
		for _, c in ipairs(rec.chars) do listed[c.guid] = c end
		notNil(listed[ME]); notNil(listed[ALT], "the alt that logged in before is listed")
		local p = byId(rec.profs)
		eq(p[171].r, 250); eq(p[171].m, 300); eq(p[171].n, "Alchemy")
		eq(p[182].r, 275)
	end)

	it("publishes a new level after SKILL_LINES_CHANGED, at most once per PROFS_MIN", function()
		A().Accounts.AUTO = true
		Mock.Advance(60)
		local first = A().Store:Get("accounts", ME).rev
		Mock.tradeskill.own[1] = { name = "Alchemy", skillLine = 171, rank = 251, maxRank = 300 }
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.tradeskill.own[1] = { name = "Alchemy", skillLine = 171, rank = 252, maxRank = 300 }
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(A().Accounts.PROFS_MIN + 10)
		local rec = A().Store:Get("accounts", ME)
		eq(byId(rec.profs)[171].r, 252)
		eq(rec.rev, first + 1, "two skill-ups, one publication")
	end)

	it("asks the server for the roster now and then, never in combat, and rebuilds it without a view", function()
		Mock.Advance(30)
		eq(A().Roster.state.watchers, 0)
		-- Bob logs off: the client learns it only from a fresh roster
		Mock.guild.members[1].online = false
		local asked = Mock.guild.requests
		Mock.Advance(A().Roster.BACKGROUND_EVERY + A().Roster.BACKGROUND_DELAY + 5)
		truthy(Mock.guild.requests > asked, "asked again in the background")
		local bob = A().Roster.state.byGUID[BOB]   -- the built list itself: no lazy rebuild by the reader
		notNil(bob)
		eq(bob.online, false, "the background modules read the fresh roster")
		Mock.world.inCombat = true
		asked = Mock.guild.requests
		Mock.Advance(A().Roster.BACKGROUND_EVERY * 2 + 1)
		eq(Mock.guild.requests, asked, "nothing is asked in combat")
		Mock.world.inCombat = false
	end)

	it("reminds the player, in the Action Center, of the own professions whose recipes were never read", function()
		Mock.Advance(30)
		local rows = A().RecipeScan:ActionRows()
		eq(#rows, 2)
		for _, r in ipairs(rows) do eq(r.urgency, 1) end
		-- the Alchemy window was opened once: its record is there, the reminder goes
		truthy(A().Store:Put("recipes", ME .. ":171", { char = ME, skillLine = 171, name = "Alchemy", rank = 250, maxRank = 300,
			ids = "", n = 0, h = "0" }))
		rows = A().RecipeScan:ActionRows()
		eq(#rows, 1)
		contains(rows[1].title, "Herbalism")
		-- closed by hand, it stays closed
		rows[1].dismiss()
		eq(#A().RecipeScan:ActionRows(), 0)
		for _, line in ipairs(Mock.PlainOutput()) do falsy(line:find("Herbalism", 1, true), "no chat message: " .. line) end
	end)
end)

describe("a login where only the guild club gives the name (WoW Forever)", function()
	before_boot(function(M)
		lateGuild(M)
		M.guild.noInfoName = true
	end)

	it("learns the guild when the clubs load, without waiting for the roster", function()
		isNil(A().GuildKey:Current())
		Mock.Advance(1)
		Mock.guild.Reveal("INITIAL_CLUBS_LOADED")
		eq(A().GuildKey:Current(), KEY)
	end)
end)

describe("the levels of a member's professions in the roster", function()
	before_boot(function(M)
		M.guild.Set{ name = "Accord", myRank = 3, members = { { name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB,
			professions = { { id = 171, name = "Alchemy", rank = 1 }, { id = 182, name = "Herbalism", rank = 1 } } } } }
		M.club.fill = { professions = true, rankOne = true, guid = true }
	end)

	local function accounts(time, profs, rev)
		return A().Store:Accept("accounts", { id = BOB, author = BOB, rev = rev or 1, time = time, token = "TBOB",
			chars = { { guid = BOB, name = "Bob", level = 60 } }, profs = profs }, { sender = "Bob" })
	end
	local function recipes(time, rank)
		return A().Store:Accept("recipes", { id = BOB .. ":171", author = BOB, rev = 1, time = time, char = BOB, skillLine = 171,
			name = "Alchemy", rank = rank, maxRank = 300, ids = "", n = 0, h = "0" }, { sender = "Bob" })
	end

	it("come from the accounts record when no profession window was read (the club says 1)", function()
		truthy(accounts(GetServerTime(), { { id = 171, r = 250, m = 300, n = "Alchemy" }, { id = 182, r = 275, m = 300 } }))
		local p = byId(A().Roster:ByGUID(BOB).professions)
		eq(p[171].rank, 250); eq(p[171].maxRank, 300)
		eq(p[182].rank, 275)
	end)

	it("the recipes record's rank wins when it is newer, the accounts record's when it is", function()
		local t = GetServerTime()
		truthy(accounts(t - 100, { { id = 171, r = 250, m = 300 } }))
		truthy(recipes(t - 10, 260))
		eq(byId(A().Roster:ByGUID(BOB).professions)[171].rank, 260)
		truthy(accounts(t, { { id = 171, r = 270, m = 300 } }, 2))
		eq(byId(A().Roster:ByGUID(BOB).professions)[171].rank, 270)
	end)

	it("shows them on a member without club professions, and ignores what is not a level", function()
		Mock.club.fill = { guid = true }
		truthy(accounts(GetServerTime(), { { id = 171, r = 250, m = 300, n = "Alchemy|cff" }, { id = "x", r = 5 }, { id = 182, r = -3 },
			{ id = 164, r = 9999 } }))
		local list = A().Roster:ByGUID(BOB).professions
		eq(#list, 1)
		eq(list[1].id, 171); eq(list[1].rank, 250); eq(list[1].name, "Alchemy||cff")
		eq(list[1].source, "shared")
	end)
end)

describe("two clients, no window open on either", function()
	it("the second client sees the first one's alts and profession levels", function()
		local sim = Sim.new{ clients = 2, seed = 61, latency = 0.1, accounts = true, setup = function(M, i)
			M.guild.hidden = true   -- the guild's name and roster arrive only after a request
			M.club.fill = { professions = true, rankOne = true, guid = true }
			if i == 1 then professions(M) end
		end }
		local one, two = sim:client(1):addon(), sim:client(2):addon()
		local alt = "Player-1-0000DD09"   -- not one of the simulator's GUIDs
		one.Accounts:Register{ guid = alt, name = "Altone", realm = "TestRealm", classID = 5, level = 20 }
		local function seen()
			local e = two.Roster:ByGUID(Sim.guidOf(1))
			local p = e and byId(e.professions)
			return p and p[171] and p[171].rank
		end
		local ok, took = sim:advanceUntil(function() return seen() == 250 end, 300)
		truthy(ok, "the levels reached the second client")
		T.log(("levels seen by the second client after %.0f s"):format(took))
		eq(byId(two.Roster:ByGUID(Sim.guidOf(1)).professions)[182].rank, 275)
		local g = two.Accounts:GroupOf(Sim.guidOf(1))
		notNil(g, "the first client's record arrived")
		notNil(g.byGUID[alt], "with its alt")
		-- a skill-up on the first client reaches the second one, still without any window
		sim:client(1).Mock.tradeskill.own[1] = { name = "Alchemy", skillLine = 171, rank = 251, maxRank = 300 }
		sim:client(1).Mock.Fire("SKILL_LINES_CHANGED")
		ok = sim:advanceUntil(function() return seen() == 251 end, one.Accounts.PROFS_MIN + 120)
		truthy(ok, "the new level reached the second client")
	end)
end)

-- The quest log (M16.2, SPEC-20 QST-05): read and published at login with no Accord window open, once the guild's name
-- arrives late and the game sends its first QUEST_LOG_UPDATE.
describe("the quest log at a login with no window open", function()
	before_boot(function(M)
		lateGuild(M)
		M.features = { quests = true }
		M.questlog.Set({ { header = "Elwynn Forest" }, { 54, "Report to Goldshire", 5 }, { 62, "The Fargodeep Mine", 7 } })
	end)

	it("publishes the own record without any view, and a change after it", function()
		Mock.questlog.Update()
		Mock.Advance(5)
		isNil(A().Store:Get("quests", ME), "the guild is not known yet")
		Mock.Advance(40)
		eq(A().Roster.state.watchers, 0, "no view watches the roster")
		local rec = A().Store:Get("quests", ME)
		notNil(rec, "published once the guild is known")
		eq(#rec.q, 2)
		Mock.Advance(A().QuestLog.MIN_EVERY)
		Mock.questlog.Remove(62, true)
		Mock.Advance(A().QuestLog.CHANGE_DELAY + 1)
		eq(#A().Store:Get("quests", ME).q, 1)
		eq(#Mock.questlog.forbidden, 0)
	end)
end)
