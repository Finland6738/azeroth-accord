-- Progress (M19.5; SPEC-23 §2.5, §4): the reputations, the currencies and the quest log of every character of the
-- account. Its done-when: two characters' standing with one faction shows side by side; a currency of each is listed
-- with its total. Also: everything is collected in the background per GUID with its own time, never needing Accord's
-- window; a closed header keeps its rows; never in combat; the quest log from the same reading as the guild quests;
-- the page, its modes, sorting and search; the switch and the demo; nothing is sent.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function P() return AzerothAccord.Progress end
local function V() return AzerothAccord.ProgressView end

local ME, HORDE = "Player-1-0000A001", "Player-1-0000B002"
local ARGENT, STORMWIND, ORGRIMMAR = 529, 72, 76
local HONOR, TENDER = 1792, 2032

-- Aria's reputations and currencies.
local function ariaData(M)
	M.progress.factions = {
		{ header = "Classic" },
		{ id = ARGENT, name = "Argent Dawn", standing = 6, value = 13500, lo = 9000, hi = 21000 },
		{ header = "Alliance" },
		{ id = STORMWIND, name = "Stormwind", standing = 8, value = 42500, lo = 42000, hi = 43000 },
	}
	M.progress.currencies = {
		{ header = "Player vs. Player" },
		{ id = HONOR, name = "Honor", quantity = 1250, max = 15000 },
		{ header = "Miscellaneous" },
		{ id = TENDER, name = "Trader's Tender", quantity = 500, accountWide = true },
	}
end

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.player.name, M.player.level = "Aria", 60
		ariaData(M)
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		} }
	end
end

-- The Horde character of the same account, outside the guild: Argent Dawn at Friendly, Orgrimmar, more honor, the same
-- account-wide tender, and two quests in its log.
local function asHorde()
	Mock.Relog(3600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = HORDE, "Grom", 58
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Horde", "Orc", "Orc", 2
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		Mock.progress.factions = {
			{ header = "Classic" },
			{ id = ARGENT, name = "Argent Dawn", standing = 5, value = 4500, lo = 3000, hi = 9000 },
			{ header = "Horde" },
			{ id = ORGRIMMAR, name = "Orgrimmar", standing = 7, value = 30000, lo = 21000, hi = 42000 },
		}
		Mock.progress.currencies = {
			{ header = "Player vs. Player" },
			{ id = HONOR, name = "Honor", quantity = 8400, max = 15000 },
			{ header = "Miscellaneous" },
			{ id = TENDER, name = "Trader's Tender", quantity = 500, accountWide = true },
		}
		Mock.questlog.Set({
			{ header = "Burning Steppes" },
			{ 5545, "A Taste of Flame", 50 },
			{ header = "Silithus" },
			{ 8410, "Elemental Mastery", 58, freq = 1, ready = true },
		})
		Mock.guild.Leave()
	end)
	Mock.Advance(10)
end

local function asAria()
	Mock.Relog(60, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 60
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Alliance", "Human", "Human", 1
		Mock.player.classFile, Mock.player.classId = "PALADIN", 2
		Mock.questlog.Set({})
		ariaData(Mock)
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		} }
	end)
	Mock.Advance(10)
end

local function rowOf(grid, id)
	for _, r in ipairs(grid.rows) do if r.id == id then return r end end
	return nil
end

local function tipText(lines)
	local out = {}
	for _, l in ipairs(lines) do out[#out + 1] = type(l) == "table" and l.text or l end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.5", function()
	before_boot(setup())

	it("two characters' standing with one faction shows side by side", function()
		Mock.Advance(10)
		asHorde()
		asAria()
		local grid = P():Grid("reps")
		eq(#grid.chars, 2, "both characters side by side")
		eq(grid.chars[1].guid, ME, "the logged-in one first")
		local argent = rowOf(grid, ARGENT)
		notNil(argent)
		eq(argent.cells[ME].r, 6)
		eq(argent.cells[HORDE].r, 5)
		isNil(rowOf(grid, STORMWIND).cells[HORDE], "Grom never met Stormwind")
		truthy(V():Open("reps"))
		Mock.Advance(1)
		local tbl = V().frame.table
		eq(#tbl.columns, 3, "Faction and one column per character")
		local row
		for _, r in ipairs(V().rows) do if r.id == ARGENT then row = r end end
		eq(tbl.columns[2].text(row), "Honored")
		eq(tbl.columns[3].text(row), "Friendly")
		local tip = tipText(V().TipLines("reps", row, V().grid.chars))
		contains(tip, "Aria (you): Honored, 4500 of 12000")
		contains(tip, "Grom: Friendly, 1500 of 6000, read 1 min ago")
	end)

	it("a currency of each is listed with its total", function()
		Mock.Advance(10)
		asHorde()
		asAria()
		local grid = P():Grid("currencies")
		local honor = rowOf(grid, HONOR)
		eq(honor.cells[ME].q, 1250)
		eq(honor.cells[HORDE].q, 8400)
		eq(honor.total, 9650)
		eq(rowOf(grid, TENDER).total, 500, "an account-wide currency counts once")
		truthy(V():Open("currencies"))
		Mock.Advance(1)
		local tbl = V().frame.table
		eq(#tbl.columns, 4, "Currency, two characters, Total")
		local row
		for _, r in ipairs(V().rows) do if r.id == HONOR then row = r end end
		eq(tbl.columns[2].text(row), "1250")
		eq(tbl.columns[3].text(row), "8400")
		eq(tbl.columns[4].text(row), "9650")
		contains(tipText(V().TipLines("currencies", row, V().grid.chars)), "Total of the characters: 9650")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("collecting in the background", function()
	before_boot(setup())

	it("reads all three at login, per GUID with its own time, never needing the window", function()
		Mock.questlog.Set({ { header = "Elwynn Forest" }, { 7, "Kobold Camp Cleanup", 5 } })
		Mock.Advance(10)
		for _, part in ipairs({ "reps", "currencies", "quests" }) do
			local data, at = R():Part(ME, part)
			notNil(data, part .. " read at login")
			truthy(at, part .. " has its time")
		end
		eq(#R():Part(ME, "reps").list, 2)
		eq(R():Part(ME, "reps").list[1].h, "Classic")
		eq(R():Part(ME, "quests").list[1][1], 7)
		eq(R():Part(ME, "quests").list[1].z, "Elwynn Forest")
		isNil(A().Window.frame, "no window was ever built")
		eq(#Mock.progress.forbidden, 0)
		eq(#Mock.questlog.forbidden, 0)
	end)

	it("follows UPDATE_FACTION and CURRENCY_DISPLAY_UPDATE", function()
		Mock.Advance(10)
		Mock.Advance(P().EVERY.reps)
		Mock.progress.factions[2].standing, Mock.progress.factions[2].value = 7, 22000
		Mock.Fire("UPDATE_FACTION")
		Mock.Advance(P().DELAY.reps + 1)
		eq(R():Part(ME, "reps").list[1].r, 7)
		Mock.progress.currencies[2].quantity = 2000
		Mock.Fire("CURRENCY_DISPLAY_UPDATE")
		Mock.Advance(P().DELAY.currencies + 1)
		eq(R():Part(ME, "currencies").list[1].q, 2000)
	end)

	it("reads a burst of reputation events at most every 30 s", function()
		Mock.Advance(10)
		local before = P().state.reads.reps
		for _ = 1, 5 do
			Mock.Fire("UPDATE_FACTION")
			Mock.Advance(1)
		end
		Mock.Advance(P().EVERY.reps + 2)
		eq(P().state.reads.reps - before, 1)
	end)

	it("keeps a faction or a currency under a header the player closed, and never opens it", function()
		Mock.Advance(10)
		Mock.Advance(P().EVERY.reps)
		Mock.progress.factions[1].collapsed = true
		Mock.progress.currencies[1].collapsed = true
		Mock.Fire("UPDATE_FACTION")
		Mock.Fire("CURRENCY_DISPLAY_UPDATE")
		Mock.Advance(P().DELAY.reps + 1)
		local ids = {}
		for _, e in ipairs(R():Part(ME, "reps").list) do ids[e.f] = e.r end
		eq(ids[ARGENT], 6, "Argent Dawn kept from the last read")
		eq(ids[STORMWIND], 8)
		local cur = {}
		for _, e in ipairs(R():Part(ME, "currencies").list) do cur[e.i] = e.q end
		eq(cur[HONOR], 1250)
		eq(#Mock.progress.forbidden, 0)
	end)

	it("an empty read right after login keeps what was there", function()
		Mock.Advance(10)
		eq(#R():Part(ME, "reps").list, 2)
		Mock.Relog(60, function() Mock.progress.factions = {} end)
		Mock.Advance(10)
		eq(#R():Part(ME, "reps").list, 2, "the list may not be loaded yet")
	end)

	it("waits for the end of combat", function()
		Mock.Advance(10)
		Mock.Advance(P().EVERY.currencies)
		Mock.progress.currencies[2].quantity = 3000
		Mock.world.inCombat = true
		Mock.Fire("CURRENCY_DISPLAY_UPDATE")
		Mock.Advance(P().DELAY.currencies + 1)
		eq(R():Part(ME, "currencies").list[1].q, 1250, "not in combat")
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		eq(R():Part(ME, "currencies").list[1].q, 3000)
	end)

	it("keeps the lists when the client answers nothing at the logout, long after login (#563)", function()
		Mock.Advance(120)
		local reps, currencies = #R():Part(ME, "reps").list, #R():Part(ME, "currencies").list
		truthy(reps > 0); truthy(currencies > 0)
		Mock.progress.factions, Mock.progress.currencies = {}, {}
		Mock.Fire("PLAYER_LOGOUT")
		eq(#R():Part(ME, "reps").list, reps)
		eq(#R():Part(ME, "currencies").list, currencies)
	end)

	it("keeps it in the personal file and sends nothing", function()
		Mock.Advance(10)
		Mock.chat.ClearSent()
		Mock.Fire("PLAYER_LOGOUT")
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("Argent Dawn", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("Argent Dawn", 1, true))
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("Trader's Tender", 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the quest logs", function()
	before_boot(setup())

	it("lists each character's quests, the one outside the guild from its own reading", function()
		Mock.Advance(10)
		asHorde()
		asAria()
		local rows = {}
		for _, r in ipairs(P():Quests()) do if r.guid == HORDE then rows[#rows + 1] = r end end
		eq(#rows, 2)
		table.sort(rows, function(a, b) return a.id < b.id end)
		eq(rows[1].title, "A Taste of Flame"); eq(rows[1].zone, "Burning Steppes"); eq(rows[1].level, 50)
		truthy(rows[2].daily); truthy(rows[2].ready)
		falsy(rows[1].guild)
		eq(V().StateText(rows[2]), "Ready to turn in, Daily")
	end)

	it("for a character in the guild takes its guild record when that is newer", function()
		Mock.questlog.Set({ { header = "Elwynn Forest" }, { 7, "Kobold Camp Cleanup", 5 } })
		Mock.Advance(40)
		local rec = A().QuestLog:Of(ME)
		notNil(rec, "the guild record of M16")
		local _, at = R():Part(ME, "quests")
		local rows = P():Quests()
		eq(#rows, 1)
		eq(rows[1].id, 7)
		eq(rows[1].title, "Kobold Camp Cleanup")
		if rec.time > at then truthy(rows[1].guild) else falsy(rows[1].guild) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page", function()
	before_boot(setup())

	it("switches modes, sorts every column and filters by the search", function()
		Mock.Advance(10)
		asHorde()
		asAria()
		truthy(V():Open("reps"))
		Mock.Advance(1)
		eq(#V().rows, 3, "Argent Dawn, Stormwind, Orgrimmar")
		local tbl = V().frame.table
		for _, c in ipairs(tbl.columns) do
			tbl:SortBy(c.id)
			eq(#V().rows, 3)
		end
		V():SetSearch("argent")
		eq(#V().rows, 1)
		V():SetSearch("grom")
		eq(#V().rows, 3, "a character's name keeps every row")
		V():SetSearch("")
		truthy(V():SetMode("quests"))
		eq(#V().rows, 2)
		for _, id in ipairs({ "char", "quest", "level", "zone", "state" }) do
			V().frame.table:SortBy(id)
			eq(#V().rows, 2)
		end
		contains(tipText(V().QuestTipLines(V().rows[1])), "Grom")
		V():SetSearch("nothing like it")
		eq(#V().rows, 0)
		truthy(V().frame.empty:IsShown())
		V():SetSearch("")
		truthy(V():SetMode("currencies"))
		eq(#V().rows, 2)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch", function()
	before_boot(setup({ econ = true, personal = false }))   -- shipped on since M19.7

	it("off: nothing is read, no page", function()
		Mock.Advance(10)
		falsy(P().Enabled())
		falsy(P():ReadReps())
		eq(#P():Grid("reps").rows, 0)
		eq(#P():Quests(), 0)
		falsy(V():Open())
	end)
end)

describe("in the demo", function()
	before_boot(setup())

	it("shows invented rows and writes nothing", function()
		Mock.Advance(10)
		local before = #R():Part(ME, "reps").list
		truthy(A().Demo:Enter())
		Mock.progress.factions[2].standing = 1
		Mock.Fire("PLAYER_LOGOUT")
		truthy(V():Open("reps"))
		Mock.Advance(1)
		eq(#V().rows, 3)
		eq(#V().grid.chars, 3)
		V():SetMode("currencies")
		eq(#V().rows, 2)
		V():SetMode("quests")
		eq(#V().rows, 3)
		truthy(A().Demo:Exit())
		eq(#R():Part(ME, "reps").list, before)
		eq(R():Part(ME, "reps").list[1].r, 6)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("pages of ten characters (#456)", function()
	before_boot(setup())

	-- Aria and 33 alts, Alt01 to Alt33, each with a faction and a currency of its own: 34 characters.
	local function alts()
		Mock.Advance(10)
		local chars = A().Config.db.personal.chars
		for i = 1, 33 do
			chars[("Player-1-0000C%03d"):format(i)] = { name = ("Alt%02d"):format(i), realm = chars[ME].realm, seen = 1,
				added = 1, parts = {
					reps = { at = 1, list = { { f = 1000 + i, n = ("Faction %02d"):format(i), r = 5 } } },
					currencies = { at = 1, list = { { i = 2000 + i, n = ("Coin %02d"):format(i), q = i } } },
				} }
		end
		return chars
	end

	local function names(grid)
		local out = {}
		for _, c in ipairs(grid.chars) do out[#out + 1] = c.name end
		return table.concat(out, " ")
	end

	local function click(button) button:GetScript("OnClick")(button, "LeftButton") end

	it("34 characters make 4 pages, and the next page lists the right ones", function()
		alts()
		local grid = P():Grid("reps")
		eq(grid.pages, 4)
		eq(grid.total, 34)
		eq(#grid.chars, 10)
		eq(grid.chars[1].guid, ME, "the logged-in one first")
		truthy(V():Open("reps"))
		Mock.Advance(1)
		local f = V().frame
		truthy(f.prev:IsShown())
		falsy(f.prev:IsEnabled(), "nothing before the first page")
		eq(f.range:GetText(), "1-10 of 34")
		click(f.next)
		eq(f.range:GetText(), "11-20 of 34")
		eq(names(V().grid), "Alt10 Alt11 Alt12 Alt13 Alt14 Alt15 Alt16 Alt17 Alt18 Alt19")
		eq(#f.table.columns, 11)
		click(f.next)
		click(f.next)
		eq(f.range:GetText(), "31-34 of 34")
		eq(names(V().grid), "Alt30 Alt31 Alt32 Alt33")
		falsy(f.next:IsEnabled(), "nothing after the last page")
		click(f.prev)
		eq(f.range:GetText(), "21-30 of 34")
		truthy(V():SetMode("quests"))
		falsy(f.next:IsShown(), "the quest list has no pages")
		eq(#Mock.errors, 0)
	end)

	it("computes the visible page only", function()
		local chars = alts()
		local walked = 0
		for _, e in pairs(chars) do
			local n = tonumber((e.name or ""):match("^Alt(%d+)$"))
			if n and (n < 10 or n > 19) then
				e.parts.reps.list = { setmetatable({}, { __index = function() walked = walked + 1 end }) }
			end
		end
		local grid = P():Grid("reps", 2)
		eq(walked, 0, "no list outside the page is read")
		eq(#grid.rows, 10, "the factions of the page's characters only")
		notNil(rowOf(grid, 1010))
		isNil(rowOf(grid, 1020))
	end)

	it("totals the currencies of the page and says so", function()
		alts()
		local grid = P():Grid("currencies", 4)
		eq(#grid.rows, 4)
		eq(rowOf(grid, 2030).total, 30)
		contains(tipText(V().TipLines("currencies", rowOf(grid, 2030), grid.chars, nil, true)),
			"Total of the characters on this page: 30")
	end)

	it("remembers the page for the account and keeps it within the pages there are", function()
		alts()
		truthy(V():Open("reps"))
		truthy(V():SetPage(3))
		eq(A().Config.db.personal.progressPage, 3)
		Mock.Reload()
		Mock.Advance(10)
		eq(P():Page(), 3)
		eq(P():Grid("reps").page, 3)
		P():SetPage(9)
		eq(P():Grid("reps").page, 4)
	end)

	it("with ten characters or fewer there is no pager", function()
		Mock.Advance(10)
		truthy(V():Open("reps"))
		Mock.Advance(1)
		falsy(V().frame.prev:IsShown())
		falsy(V().frame.next:IsShown())
		falsy(V().frame.range:IsShown())
	end)
end)
