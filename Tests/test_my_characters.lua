-- My characters (M19.2; SPEC-23 §2, §4, §5): the page of the Personal destination with one row per character of the
-- account. Its done-when: a character of the other faction and one outside the guild are listed with their gold, and the
-- total adds them up. Also: gold, free bag slots, profession levels, the recipes read and the rested state collected in
-- the background per GUID with their own time, never needing the window; the ages; sorting, hiding and deleting; the
-- switch and the demo; nothing is sent.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function My() return AzerothAccord.MyCharacters end
local function V() return AzerothAccord.MyCharactersView end

local ME, HORDE = "Player-1-0000A001", "Player-1-0000B002"
local KEY = "TestRealm/Accord"
local DAY = 86400

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.player.name, M.player.level, M.player.maxLevel = "Aria", 42, 60
		M.player.money, M.player.restXP, M.player.xpMax, M.player.resting = 123456, 5000, 10000, true
		M.containers.Set(0, { { 2589, 20 }, { 2592, 5 } })
		M.tradeskill.skillLines = true
		M.tradeskill.own = { { name = "Alchemy", skillLine = 171, rank = 250, maxRank = 300, recipes = { 2330, 2332, 2334 } },
			{ name = "Herbalism", skillLine = 182, rank = 275, maxRank = 300 } }
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 42, class = "PALADIN", online = true },
		} }
	end
end

-- Logs out and in again with the Horde character of the same account, outside any guild, with its own gold.
local function asHorde(copper)
	Mock.Relog(3600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = HORDE, "Grom", 17
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Horde", "Orc", "Orc", 2
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		Mock.player.money, Mock.player.restXP, Mock.player.resting = copper, nil, false
		Mock.containers.bags = {}
		Mock.containers.Set(0, { { 2589, 1 } })
		Mock.tradeskill.own = {}
		Mock.guild.Leave()
	end)
	Mock.Advance(5)
end

-- Back to the Alliance character in the guild: the panel opens only in a guild (Shell:OpenView), as it always did.
local function asAria()
	Mock.Relog(60, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 42
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Alliance", "Human", "Human", 1
		Mock.player.classFile, Mock.player.classId = "PALADIN", 2
		Mock.player.money, Mock.player.restXP, Mock.player.resting = 123456, 5000, true
		Mock.containers.bags = {}
		Mock.containers.Set(0, { { 2589, 20 }, { 2592, 5 } })
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 42, class = "PALADIN", online = true },
		} }
	end)
	Mock.Advance(5)
end

local function tipText(lines)
	local out = {}
	for _, l in ipairs(lines or {}) do out[#out + 1] = type(l) == "table" and l.text or l end
	return table.concat(out, "\n")
end

local function byGUID(list)
	local out = {}
	for _, c in ipairs(list) do out[c.guid] = c end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.2", function()
	before_boot(setup())

	it("lists a character of the other faction outside the guild with its gold, and the total adds them up", function()
		Mock.Advance(5)
		asHorde(98765)
		local rows = byGUID(My():Rows())
		local aria, grom = rows[ME], rows[HORDE]
		notNil(aria, "the Alliance character in the guild")
		notNil(grom, "the Horde character outside any guild")
		eq(aria.faction, "Alliance"); eq(aria.guild, KEY); eq(aria.money, 123456)
		eq(grom.faction, "Horde"); eq(grom.guild, ""); eq(grom.money, 98765)
		local total = My().Total(My():Rows())
		eq(total, 123456 + 98765)
		-- the page shows them, with the total (opened from the character in the guild)
		asAria()
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 2)
		local text = V().frame.total:GetText()
		contains(text, "Total: 22g 22s 21c")
		contains(text, "2 characters")
		eq(V().GuildText(grom), "No guild")
		eq(V().FactionText(grom), "Horde")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the gold in mail (#453)", function()
	before_boot(setup())

	it("shows it next to the total, apart from the characters' gold, and in the chart as its own part", function()
		Mock.Advance(10)
		Mock.mail.messages = { { daysLeft = 20, money = 20000 }, { cod = 500, money = 999, daysLeft = 3 } }
		Mock.mail.Open()
		Mock.mail.Close()
		local rows = My():Rows()
		eq(rows[1].mailMoney, 20000)
		local total, _, mail = My().Total(rows)
		eq(total, 123456); eq(mail, 20000)
		truthy(V():Open())
		Mock.Advance(1)
		contains(V().frame.total:GetText(), "Total: 12g 34s 56c (+2g in mail)")
		contains(tipText(V().TipLines(V().rows[1])), "Gold in mail: 2g")

		local G, OT = A().GoldHistory, A().OverTimeView
		local chart = G.Chart(G:Rows(), "week", A().Compat.ServerDay())
		eq(chart.mail[#chart.x], 20000)
		eq(chart.total[#chart.x], 143456)
		eq(OT.ChartData(chart, "week").series[2].id, "mail")
		contains(tipText(OT.TipLines(chart, #chart.x, "week")), "In mail: 2g")

		-- taken out: the line goes to zero today and the history is deleted with the character
		Mock.mail.messages = {}
		Mock.mail.Open()
		Mock.mail.Close()
		eq(G:MailDays(ME)[A().Compat.ServerDay()], 0)
		isNil(G.Chart(G:Rows(), "week", A().Compat.ServerDay()).mail)
		G:Forget(ME)
		isNil(next(G:MailDays(ME)))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the parts read in the background", function()
	before_boot(setup())

	it("reads gold, bag slots, professions and rest at login with no window open", function()
		Mock.Advance(5)
		isNil(A().Window.frame, "no window was ever built")
		local p, at = R():Part(ME, "money")
		eq(p.copper, 123456); truthy(at)
		local slots = R():Part(ME, "slots")
		eq(slots.total, 16); eq(slots.free, 14)
		local profs = R():Part(ME, "profs")
		eq(#profs.list, 2)
		eq(profs.list[1].id, 171); eq(profs.list[1].r, 250); eq(profs.list[1].m, 300); truthy(profs.list[1].p)
		local rest = R():Part(ME, "rest")
		eq(rest.xp, 5000); eq(rest.max, 10000); truthy(rest.resting)
	end)

	it("follows PLAYER_MONEY, the bags, a skill-up and the rest", function()
		Mock.Advance(5)
		Mock.player.money = 200000
		Mock.Fire("PLAYER_MONEY")
		eq(R():Part(ME, "money").copper, 200000)
		Mock.containers.Set(1, { { 1, 1 } })
		Mock.containers.Changed()
		Mock.Advance(1)
		eq(R():Part(ME, "slots").total, 32)
		Mock.tradeskill.own[1].rank = 251
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(3)
		eq(R():Part(ME, "profs").list[1].r, 251)
		Mock.player.restXP, Mock.player.resting = 8000, false
		Mock.Fire("PLAYER_UPDATE_RESTING")
		Mock.Advance(2)
		eq(R():Part(ME, "rest").xp, 8000)
		falsy(R():Part(ME, "rest").resting)
	end)

	it("counts the recipes the profession window shows, per profession with its own time", function()
		Mock.Advance(5)
		Mock.tradeskill.AddAllRecipeIDs()
		Mock.tradeskill.open = 1
		Mock.Fire("TRADE_SKILL_SHOW")
		Mock.Advance(3)
		local rec = R():Part(ME, "recipes")
		notNil(rec, "read with the game's window")
		eq(rec[171].n, 3); truthy(rec[171].at)
		local row = byGUID(My():Rows())[ME]
		eq(row.profs[1].recipes, 3)
		contains(V().ProfsText(row), "Alchemy 250 (3)")
	end)

	it("waits for the end of combat", function()
		Mock.Advance(5)
		Mock.player.money = 5
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_MONEY")
		eq(R():Part(ME, "money").copper, 123456, "not in combat")
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		eq(R():Part(ME, "money").copper, 5)
	end)

	it("keeps it in the personal file and sends nothing", function()
		Mock.Advance(5)
		Mock.chat.ClearSent()
		Mock.player.money = 777
		Mock.Fire("PLAYER_MONEY")
		Mock.Fire("PLAYER_LOGOUT")
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("copper", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("copper", 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page", function()
	before_boot(setup())

	it("shows the age of every value: old in the warning colour, never read in the secondary one", function()
		Mock.Advance(5)
		local t = A().Compat.ServerTime()
		eq(V().AgeToken(t - 8 * DAY, t), "warn")
		eq(V().AgeToken(nil, t), "text-3")
		isNil(V().AgeToken(t - DAY, t))
		asHorde(10)
		Mock.Advance(10 * DAY)
		local row = byGUID(My():Rows())[ME]
		local tip = V().TipLines(row)
		local found, bank
		for _, line in ipairs(tip) do
			if type(line) == "table" and line.text:find("^Gold: read") then found = line end
			if type(line) == "table" and line.text:find("^Bank: never read") then bank = line end
		end
		notNil(found, "the gold's age")
		eq(found.token, "warn", "older than 7 days")
		notNil(bank)
		contains(bank.text, "Open the bank with this character.")
		eq(bank.token, "text-3")
		eq(V().SeenText(row), "10 d ago")
	end)

	it("says the bank and the mail were never read, then shows the free bank slots and the age of the mail (#514)", function()
		Mock.Advance(5)
		local row = byGUID(My():Rows())[ME]
		eq(V().BankText(row), "Never read", "never 0 free")
		eq(V().MailText(row), "Never read")
		Mock.containers.Set(6, { { 2589, 1 } })
		Mock.containers.OpenBank()
		Mock.containers.CloseBank()
		Mock.Advance(3 * DAY)
		row = byGUID(My():Rows())[ME]
		eq(V().BankText(row), "15/16")
		truthy(row.bankAt)
		isNil(row.mailAt, "the mail was never opened")
	end)

	it("keeps the item level of every character here, with its age, also outside the guild (#504)", function()
		Mock.player.itemLevel = 61
		Mock.Advance(15)
		local row = byGUID(My():Rows())[ME]
		eq(row.il, 61); truthy(row.ilAt)
		eq(V().ItemLevelText(row), "61")
		asHorde(10)
		Mock.player.itemLevel = 30
		Mock.Advance(15)
		local rows = byGUID(My():Rows())
		eq(rows[HORDE].il, 30, "an alt outside the guild has its own value")
		eq(rows[ME].il, 61, "the first character keeps its last reading")
		truthy(rows[ME].ilAt < rows[HORDE].ilAt, "each with its own time")
		isNil(A().Store:Get("accounts", HORDE), "the guild's record was not written for it")
		eq(V().ItemLevelText({}), "Never read", "never read says so, not 0")
		eq(V().AgeToken(rows[ME].ilAt, A().Compat.ServerTime() + 8 * DAY), "warn")
	end)

	it("builds the account's summary for the icon once, and again only when something changed (#506)", function()
		Mock.Advance(5)
		local lines = {}
		local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
		local builds = My().SummaryBuilds()
		A().Shell.FillTooltip(tip)
		local first = My().SummaryBuilds()
		eq(first, builds + 1, "built at the first look")
		local joined = table.concat(lines, "\n")
		contains(joined, "Gold of your characters: ")
		falsy(joined:find("reminder", 1, true), "a part with nothing to say has no line")
		A().Shell.FillTooltip(tip); A().Shell.FillTooltip(tip)
		eq(My().SummaryBuilds(), first, "the mouse passing again computes nothing")
		truthy(A().Todo:Add({ text = "Craft", due = A().Compat.ServerDay() }))
		lines = {}
		A().Shell.FillTooltip(tip)
		eq(My().SummaryBuilds(), first + 1, "a change of the data builds it again")
		contains(table.concat(lines, "\n"), "1 reminder due")
		Mock.Advance(70)                   -- the time alone also renews it
		A().Shell.FillTooltip(tip)
		eq(My().SummaryBuilds(), first + 2)
		eq(#Mock.errors, 0)
	end)

	it("estimates the rest of a character not logged in", function()
		Mock.Advance(5)
		asHorde(10)
		local row = byGUID(My():Rows())[ME]
		local pct, estimated = My().RestNow(row)
		eq(pct, 51, "an hour in an inn adds a little")
		truthy(estimated, "an hour after the read: an estimate")
		eq(My().RestNow(byGUID(My():Rows())[HORDE]), 0, "the logged-in one: as the game says")
		Mock.Advance(8 * 3600)
		pct, estimated = My().RestNow(byGUID(My():Rows())[ME])
		eq(pct, 56); truthy(estimated)
		contains(V().RestText(byGUID(My():Rows())[ME]), "~56%")
		Mock.Advance(400 * 3600)
		eq((My().RestNow(byGUID(My():Rows())[ME])), 150, "at most a level and a half")
	end)

	it("sorts every column", function()
		Mock.Advance(5)
		asHorde(10)
		asAria()
		truthy(V():Open())
		Mock.Advance(1)
		local tbl = V().frame.table
		tbl:SortBy("gold", true)
		eq(tbl:GetData()[1].guid, ME)
		tbl:SortBy("gold", false)
		eq(tbl:GetData()[1].guid, HORDE)
		for _, id in ipairs({ "name", "level", "il", "faction", "realm", "guild", "bags", "bank", "mail", "profs", "rest", "seen" }) do
			tbl:SortBy(id, false)
		end
		eq(#Mock.errors, 0)
	end)

	it("hides a character, shows it with Show hidden, and deletes it on the second click", function()
		Mock.Advance(5)
		asHorde(10)
		asAria()
		truthy(V():Open())
		Mock.Advance(1)
		V():Select(HORDE)
		truthy(V().frame.hide:IsShown())
		truthy(V():PressHide())
		eq(#V().rows, 1, "hidden")
		eq(My().Total(V().rows), 123456, "the total leaves it out")
		V():ShowHidden(true)
		eq(#V().rows, 2)
		V():Select(ME)
		falsy(V().frame.delete:IsShown())
		eq(select(2, V():PressDelete()), "self", "never the logged-in character")
		V():Select(HORDE)
		eq(V():PressDelete(), "armed")
		contains(V().frame.note:GetText(), "Delete Grom")
		truthy(V():PressDelete())
		isNil(R():Get(HORDE))
		eq(#V().rows, 1)
		eq(#Mock.errors, 0)
	end)

	it("filters with the search box", function()
		Mock.Advance(5)
		asHorde(10)
		asAria()
		truthy(V():Open())
		Mock.Advance(1)
		V():SetSearch("grom")
		eq(#V().rows, 1)
		V():SetSearch("accord")
		eq(V().rows[1].guid, ME, "by guild")
		V():SetSearch("")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch and the demo", function()
	before_boot(setup({ econ = true, personal = false }))   -- shipped on since M19.7

	it("off: nothing is read, no destination", function()
		Mock.Advance(5)
		falsy(My().Enabled())
		eq(#My():Rows(), 0)
		falsy(My():ReadMoney())
		falsy(V():Open())
		local shell = A().Shell
		for _, d in ipairs(shell:DestList()) do
			if d.id == "personal" then error("the Personal destination shows with the switch off") end
		end
	end)
end)

describe("in the demo", function()
	before_boot(setup())

	it("shows invented characters and writes nothing", function()
		Mock.Advance(5)
		local before = R():Part(ME, "money").copper
		truthy(A().Demo:Enter())
		Mock.player.money = 1
		Mock.Fire("PLAYER_MONEY")
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 4)
		local factions = {}
		for _, r in ipairs(V().rows) do factions[r.faction] = true end
		truthy(factions.Horde); truthy(factions.Alliance)
		V():Select(V().rows[1].guid)
		falsy(V().frame.hide:IsShown(), "nothing to hide in the demo")
		truthy(A().Demo:Exit())
		eq(R():Part(ME, "money").copper, before)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a client that answers nothing at the logout (#563)", function()
	before_boot(setup())

	-- what the client may answer while the character leaves the world
	local function leave()
		Mock.player.money, Mock.player.restXP, Mock.player.xpMax, Mock.player.resting = 0, nil, 0, false
		Mock.Fire("PLAYER_LOGOUT")
	end

	it("keeps the gold, the rest and the day's value of the gold history", function()
		Mock.Advance(10)
		local day = A().Compat.ServerDay()
		leave()
		eq(R():Part(ME, "money").copper, 123456)
		eq(A().GoldHistory:Days(ME)[day], 123456)
		local rest = R():Part(ME, "rest")
		eq(rest.xp, 5000); eq(rest.max, 10000); truthy(rest.resting)
		eq(#Mock.errors, 0)
	end)

	it("keeps the rest when only the rested experience is gone", function()
		Mock.Advance(10)
		Mock.player.restXP = nil
		Mock.Fire("PLAYER_LOGOUT")
		eq(R():Part(ME, "rest").xp, 5000)
	end)

	it("still saves a character that really has no gold", function()
		Mock.Advance(10)
		Mock.player.money = 0
		Mock.Fire("PLAYER_MONEY")
		eq(R():Part(ME, "money").copper, 0)
		eq(A().GoldHistory:Days(ME)[A().Compat.ServerDay()], 0)
		Mock.Fire("PLAYER_LOGOUT")
		eq(R():Part(ME, "money").copper, 0)
	end)

	it("never replaces a rest with one without the level's experience", function()
		Mock.Advance(10)
		Mock.player.xpMax = 0
		falsy(My():ReadRest())
		eq(R():Part(ME, "rest").max, 10000)
	end)
end)
