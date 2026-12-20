-- Timers (M19.4; SPEC-23 §2.4, §4): profession cooldowns, saved instances, mail about to go and the resets of every
-- character of the account. Its done-when: a lockout of a character not logged in shows its bosses and its reset; a
-- cooldown that ends sends one notice. Also: everything is collected in the background per GUID with its own time,
-- never needing Accord's window; never in combat; the page and its sorting; the switch and the demo; nothing is sent.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function Tm() return AzerothAccord.Timers end
local function V() return AzerothAccord.TimersView end

local ME, HORDE = "Player-1-0000A001", "Player-1-0000B002"
local TRANSMUTE = 11479
local HOUR, DAY = 3600, 86400

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.player.name, M.player.level = "Aria", 60
		M.timers.daily, M.timers.weekly = 5 * HOUR + 20 * 60, 3 * DAY + 4 * HOUR
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		} }
	end
end

-- The Horde character of the same account, outside the guild: saved to Molten Core (two bosses of three), a transmute
-- running for two hours read from its alchemy window, and mail that goes in two days.
local function asHorde()
	Mock.Relog(3600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = HORDE, "Grom", 60
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Horde", "Orc", "Orc", 2
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * DAY, difficulty = "40 Player", raid = true,
			bosses = { { "Lucifron", true }, { "Magmadar", true }, { "Gehennas", false } } } }
		Mock.timers.cooldowns = { [TRANSMUTE] = GetServerTime() + 2 * HOUR }
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = { 2330, TRANSMUTE } } }
		Mock.guild.Leave()
	end)
	Mock.Advance(8)
	Mock.tradeskill.AddAllRecipeIDs()
	Mock.tradeskill.open = 1
	Mock.Fire("TRADE_SKILL_SHOW")
	Mock.Advance(3)
	Mock.tradeskill.open = nil
	Mock.mail.messages = { { daysLeft = 2, items = { { 2589, 4 } } }, { daysLeft = 25, items = { { 2592, 1 } } } }
	Mock.mail.Open()
	Mock.mail.Close()
end

local function asAria()
	Mock.Relog(60, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 60
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Alliance", "Human", "Human", 1
		Mock.player.classFile, Mock.player.classId = "PALADIN", 2
		Mock.timers.saved, Mock.timers.cooldowns = {}, {}
		Mock.tradeskill.own = {}
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		} }
	end)
	Mock.Advance(8)
end

local function rowsOf(guid, kind)
	local out = {}
	for _, r in ipairs(Tm():Rows()) do
		if r.guid == guid and (not kind or r.kind == kind) then out[#out + 1] = r end
	end
	return out
end

local function notices()
	local out = {}
	for _, e in ipairs(A().Notify:Entries()) do
		if e.module == "personal" and e.kind == "cooldown" then out[#out + 1] = A().Notify.Text(e) end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.4", function()
	before_boot(setup())

	it("a lockout of a character not logged in shows its bosses and its reset", function()
		Mock.Advance(8)
		asHorde()
		asAria()
		local list = rowsOf(HORDE, "lockout")
		eq(#list, 1)
		local lock = list[1]
		eq(lock.name, "Molten Core"); eq(lock.killed, 2); eq(lock.total, 3)
		truthy(lock.ends > GetServerTime() and lock.ends <= GetServerTime() + 3 * DAY, "its reset, as a time")
		truthy(V():Open())
		Mock.Advance(1)
		local tip = {}
		for _, l in ipairs(V().TipLines(lock)) do tip[#tip + 1] = type(l) == "table" and l.text or l end
		tip = table.concat(tip, "\n")
		contains(tip, "Lucifron: killed")
		contains(tip, "Gehennas: not killed")
		contains(tip, "Resets in 2 d 23 h")
		eq(V().DetailText(lock), "2/3 bosses")
		contains(V().frame.resets:GetText(), "Daily reset in 5 h 20 min")
		contains(V().frame.resets:GetText(), "Weekly reset in 3 d 4 h")
	end)

	it("a cooldown that ends sends one notice", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 8)
		asHorde()
		asAria()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		local cd = rowsOf(HORDE, "cooldown")
		eq(#cd, 1, "the transmute, read with the alchemy window")
		falsy(cd[1].ready)
		eq(#notices(), 0, "nothing while it runs")
		Mock.Advance(3 * HOUR)
		A().Notify:Check()
		local told = notices()
		eq(#told, 1)
		contains(told[1], "is ready on Grom")
		truthy(rowsOf(HORDE, "cooldown")[1].ready)
		eq(V().EndsText(rowsOf(HORDE, "cooldown")[1]), "Ready")
		Mock.Advance(HOUR)
		A().Notify:Check()
		Mock.Reload()
		Mock.Advance(A().Notify.LOGIN_MAX + 10)
		A().Notify:Check()
		eq(#notices(), 1, "never twice, not even after /reload")
	end)

	it("says it as one chat line to a character without a guild (#465)", function()
		Mock.Advance(8)
		asHorde()   -- Grom, without a guild, with the transmute running
		local function times()
			local n = 0
			for _, line in ipairs(Mock.PlainOutput()) do
				if line:find("is ready on Grom", 1, true) then n = n + 1 end
			end
			return n
		end
		Mock.chat.ClearSent()
		Mock.Advance(HOUR)
		eq(times(), 0, "nothing while it runs")
		Mock.Advance(2 * HOUR)
		eq(times(), 1, "no window and no notification center needed")
		Mock.Advance(HOUR)
		Mock.Reload()
		Mock.Advance(5 * 60)
		eq(times(), 1, "never twice")
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("collecting in the background", function()
	before_boot(setup())

	it("reads the saved instances at login and after a boss kill, never needing the window", function()
		Mock.timers.saved = { { name = "Onyxia's Lair", reset = 2 * DAY, raid = true, bosses = { { "Onyxia", false } } } }
		Mock.Advance(8)
		local saved, at = R():Part(ME, "saved")
		notNil(saved, "read at login")
		truthy(at)
		eq(saved.list[1].k, 0)
		Mock.timers.saved[1].bosses[1][2] = true
		Mock.Fire("BOSS_KILL", 1084, "Onyxia")
		Mock.Advance(3)
		eq(R():Part(ME, "saved").list[1].k, 1)
		isNil(A().Window.frame, "no window was ever built")
	end)

	it("keeps a cooldown seen once and reads it again from the spell, without the window", function()
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = { TRANSMUTE } } }
		Mock.timers.cooldowns = { [TRANSMUTE] = GetServerTime() + DAY }
		Mock.Advance(8)
		Mock.tradeskill.AddAllRecipeIDs()
		Mock.tradeskill.open = 1
		Mock.Fire("TRADE_SKILL_SHOW")
		Mock.Advance(3)
		Mock.tradeskill.open = nil
		local ends = R():Part(ME, "cooldowns").list[1].e
		truthy(math.abs(ends - (GetServerTime() + DAY)) < 60)
		Mock.timers.cooldowns[TRANSMUTE] = GetServerTime() + 3 * DAY   -- crafted again elsewhere
		Mock.Fire("SPELL_UPDATE_COOLDOWN")
		Mock.Advance(2)
		truthy(R():Part(ME, "cooldowns").list[1].e > ends + DAY, "the new end, from C_Spell.GetSpellCooldown")
	end)

	it("never makes a cooldown ready from the spell's read alone, only from the window (PER-02)", function()
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = { TRANSMUTE } } }
		Mock.timers.cooldowns = { [TRANSMUTE] = GetServerTime() + 3 * DAY }
		Mock.Advance(8)
		Mock.tradeskill.AddAllRecipeIDs()
		Mock.tradeskill.open = 1
		Mock.Fire("TRADE_SKILL_SHOW")
		Mock.Advance(3)
		Mock.tradeskill.open = nil
		local ends = R():Part(ME, "cooldowns").list[1].e
		-- the client does not report it on the spell (or lost its start after a restart)
		Mock.timers.cooldowns[TRANSMUTE] = nil
		Mock.Fire("SPELL_UPDATE_COOLDOWN")
		Mock.Advance(2)
		eq(R():Part(ME, "cooldowns").list[1].e, ends, "still running")
		-- nor shortens it
		Mock.timers.cooldowns[TRANSMUTE] = GetServerTime() + DAY
		Mock.Fire("SPELL_UPDATE_COOLDOWN")
		Mock.Advance(2)
		eq(R():Part(ME, "cooldowns").list[1].e, ends)
		eq(#notices(), 0)
		-- the window's read does
		Mock.timers.cooldowns[TRANSMUTE] = nil
		Mock.tradeskill.open = 1
		Mock.Fire("TRADE_SKILL_SHOW")
		Mock.Advance(3)
		Mock.tradeskill.open = nil
		truthy(R():Part(ME, "cooldowns").list[1].e <= GetServerTime(), "ready")
	end)

	it("renews the time of an unchanged read without telling anybody (PER-01)", function()
		Mock.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 300, maxRank = 300, recipes = { TRANSMUTE } } }
		Mock.timers.cooldowns = { [TRANSMUTE] = GetServerTime() + DAY }
		Mock.Advance(8)
		Mock.tradeskill.AddAllRecipeIDs()
		Mock.tradeskill.open = 1
		Mock.Fire("TRADE_SKILL_SHOW")
		Mock.Advance(3)
		Mock.tradeskill.open = nil
		local changed = 0
		A().Bus:On("CHARACTERS_CHANGED", function() changed = changed + 1 end)
		local _, before = R():Part(ME, "cooldowns")
		for _ = 1, 5 do
			Mock.Fire("SPELL_UPDATE_COOLDOWN")
			Mock.Advance(2)
		end
		eq(changed, 0, "nothing changed, nothing redrawn")
		local _, after = R():Part(ME, "cooldowns")
		truthy(after > before, "the read's time is renewed")
		Mock.timers.cooldowns[TRANSMUTE] = GetServerTime() + 3 * DAY
		Mock.Fire("SPELL_UPDATE_COOLDOWN")
		Mock.Advance(2)
		eq(changed, 1, "a new end is a change")
	end)

	it("keeps the lockouts that still run when a read comes back empty before the server answered (PER-06)", function()
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * DAY, raid = true, bosses = { { "Lucifron", true } } } }
		Mock.Advance(8)
		eq(#R():Part(ME, "saved").list, 1)
		Mock.Reload()
		Mock.timers.saved = {}   -- the next session: the client's count is still zero
		Mock.Fire("PLAYER_LOGOUT")
		eq(#R():Part(ME, "saved").list, 1, "an empty read before the answer does not wipe them")
		Mock.Advance(8)
		eq(#R():Part(ME, "saved").list, 0, "the server's answer does")
	end)

	it("the weekly raid grid says saved, free or not read since the reset, and 'free' only after a reading past it (#517)", function()
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * DAY, difficulty = "40 Player", raid = true,
			bosses = { { "Lucifron", true }, { "Magmadar", false } } } }
		Mock.Advance(8)
		local g = Tm():RaidGrid(1, 10)
		eq(#g.rows, 1); eq(g.rows[1].name, "Molten Core (40 Player)")
		local c = g.rows[1].cells[ME]
		eq(c.s, "saved"); eq(c.k, 1); eq(c.t, 2)
		Mock.Reload()
		Mock.timers.saved = {}              -- the lockout ended
		Mock.Advance(8)
		g = Tm():RaidGrid(1, 10)
		eq(#g.rows, 1, "the raid stays known after its lockout ended")
		eq(g.rows[1].cells[ME].s, "free", "read after the last weekly reset and not saved")
		Mock.Advance(5 * DAY)               -- no reading since: the weekly reset has passed again
		g = Tm():RaidGrid(1, 10)
		eq(g.rows[1].cells[ME].s, "stale", "not read since the reset: never 'free'")
		truthy(g.rows[1].cells[ME].at)
		Mock.timers.weekly = nil            -- the client does not say when the reset is
		Mock.Advance(8)
		eq(Tm():RaidGrid(1, 10).rows[1].cells[ME].s, "stale", "without the reset time nothing can be said")
		Mock.timers.weekly = 3 * DAY
		asHorde()
		g = Tm():RaidGrid(1, 10)
		eq(g.total, 2); eq(#g.rows, 1)
		eq(g.rows[1].cells[HORDE].s, "saved")
		notNil(g.rows[1].cells[ME], "the first character is in the grid too")
		eq(Tm():RaidGrid(2, 1).chars[1].guid ~= Tm():RaidGrid(1, 1).chars[1].guid, true, "pages of characters")
		eq(#Mock.errors, 0)
	end)

	it("shows the raids as a mode of Progress with the words saved, free and not read, and nothing is sent (#517)", function()
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * DAY, difficulty = "40 Player", raid = true,
			bosses = { { "Lucifron", true }, { "Magmadar", false } } } }
		Mock.Advance(8)
		local PV = AzerothAccord.ProgressView
		truthy(PV:Open("raids"))
		Mock.Advance(1)
		eq(PV.mode, "raids")
		eq(#PV.rows, 1)
		eq(PV.CellText("raids", PV.rows[1].cells[ME]), "Saved 1/2")
		eq(PV.RaidText({ s = "free" }), "Free")
		eq(PV.RaidText({ s = "stale" }), "Not read")
		eq(PV.RaidText({ s = "never" }), "Never read")
		local tip = PV.TipLines("raids", PV.rows[1], PV.grid.chars)
		contains(tip[2].text, "saved, 1 of 2 bosses killed, resets in")
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("Magmadar", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("Magmadar", 1, true))
		eq(#Mock.errors, 0)
	end)

	it("keeps the running lockouts when the logout read is empty, even after the server answered (#563)", function()
		Mock.timers.saved = { { name = "Molten Core", reset = 3 * DAY, raid = true, bosses = { { "Lucifron", true } } } }
		Mock.Advance(8)
		Mock.timers.saved = {}
		Mock.Fire("PLAYER_LOGOUT")
		eq(#R():Part(ME, "saved").list, 1)
	end)

	it("waits for the end of combat", function()
		Mock.Advance(8)
		Mock.timers.saved = { { name = "Zul'Gurub", reset = DAY, raid = true, bosses = { { "Venoxis", true } } } }
		Mock.world.inCombat = true
		Mock.Fire("UPDATE_INSTANCE_INFO")
		eq(#R():Part(ME, "saved").list, 0, "not in combat")
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		eq(#R():Part(ME, "saved").list, 1)
	end)

	it("keeps it in the personal file and sends nothing", function()
		Mock.timers.saved = { { name = "Molten Core", reset = DAY, raid = true, bosses = { { "Lucifron", true } } } }
		Mock.Advance(8)
		Mock.chat.ClearSent()
		Mock.Fire("PLAYER_LOGOUT")
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("Lucifron", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("Lucifron", 1, true))
	end)

	it("shows mail with only gold about to go (#453)", function()
		Mock.Advance(8)
		Mock.mail.messages = { { daysLeft = 2, money = 20000 } }
		Mock.mail.Open()
		Mock.mail.Close()
		local mail = rowsOf(ME, "mail")
		eq(#mail, 1)
		eq(mail[1].count, 0); eq(mail[1].money, 20000)
		eq(V().DetailText(mail[1]), "2g")
		contains(table.concat((function()
			local out = {}
			for _, l in ipairs(V().TipLines(mail[1])) do out[#out + 1] = type(l) == "table" and l.text or l end
			return out
		end)(), "\n"), "2g returns to its sender or is deleted in")
		eq(#Mock.errors, 0)
	end)

	it("drops a lockout past its reset and shows mail about to go", function()
		Mock.Advance(8)
		asHorde()
		asAria()
		local mail = rowsOf(HORDE, "mail")
		eq(#mail, 1, "only the message that goes within a week")
		eq(mail[1].count, 1)
		eq(V().DetailText(mail[1]), "1 items")
		Mock.Advance(3 * DAY)
		eq(#rowsOf(HORDE, "lockout"), 0)
		eq(#rowsOf(HORDE, "mail"), 0, "gone: returned or deleted")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page", function()
	before_boot(setup())

	it("sorts every column and filters by the search", function()
		Mock.Advance(8)
		asHorde()
		asAria()
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 3, "a cooldown, a lockout, mail")
		local tbl = V().frame.table
		for _, id in ipairs({ "char", "kind", "what", "ends", "detail" }) do
			tbl:SortBy(id)
			eq(#V().rows, 3)
		end
		V():SetSearch("molten")
		eq(#V().rows, 1)
		V():SetSearch("nothing like it")
		eq(#V().rows, 0)
		truthy(V().frame.empty:IsShown())
		V():SetSearch("")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch and the demo", function()
	before_boot(setup({ econ = true, personal = false }))   -- shipped on since M19.7

	it("off: nothing is read, no page, no notice", function()
		Mock.timers.saved = { { name = "Molten Core", reset = DAY, bosses = { { "Lucifron", true } } } }
		Mock.Advance(8)
		falsy(Tm().Enabled())
		eq(#Tm():Rows(), 0)
		falsy(Tm():ReadSaved())
		eq(Tm():Notices(), 0)
		falsy(V():Open())
		eq(Mock.timers.requests, 0, "the server was never asked")
	end)
end)

describe("in the demo", function()
	before_boot(setup())

	it("shows invented rows and writes nothing", function()
		Mock.Advance(8)
		local before = #R():Part(ME, "saved").list
		truthy(A().Demo:Enter())
		Mock.timers.saved = { { name = "Molten Core", reset = DAY, bosses = { { "Lucifron", true } } } }
		Mock.Fire("UPDATE_INSTANCE_INFO")
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 5)
		local kinds = {}
		for _, r in ipairs(V().rows) do kinds[r.kind] = true end
		truthy(kinds.cooldown); truthy(kinds.lockout); truthy(kinds.mail)
		truthy(A().Demo:Exit())
		eq(#R():Part(ME, "saved").list, before)
		eq(#Mock.errors, 0)
	end)
end)
