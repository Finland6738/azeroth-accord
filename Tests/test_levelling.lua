-- The levelling page (M17.4; SPEC-21 §7.1, §7.4, §12; ui-style §9): each step shows owned/needed that matches the
-- counts of M13.4 (Inventory:Count: bags, bank, mail, alts), the guild bank apart; the missing materials reach the
-- shopping list; the steps and the current one; the profession side menu, the chips, the low layout, a profession not learned, gathering,
-- Fishing + Cooking without Fishing, the other recipes of a range; no link anywhere; /accord level; the demo; the
-- switch `professions` off.
local function A() return AzerothAccord end
local function V() return AzerothAccord.LevellingView end
local function RT() return AzerothAccord.ProfRoute end
local function SH() return AzerothAccord.Shopping end
local function Inv() return AzerothAccord.Inventory end
local function must(v, note) truthy(v, note) return v end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A0A1"
local TAILORING, COOKING, MINING = 197, 185, 186
local R1, R2, R3, R4 = 990001, 990002, 990003, 990004
local DROPPED = 3869          -- a recipe that comes only from an item (the tables say where)
local CLOTH, BOLT, DYE, SILK = 991001, 991002, 991003, 991004

local function setup(features)
	return function(M)
		M.features = features or { econ = true, professions = true }
		M.tradeskill.skillLines = true
		M.tradeskill.AddAllRecipeIDs()
		M.tradeskill.own = { { name = "Tailoring", skillLine = TAILORING, rank = 1, maxRank = 75,
			recipes = { R1, R2, R3, R4 }, levels = { [R1] = 1, [R2] = 30, [R3] = 100, [R4] = 220 } },
			{ name = "Mining", skillLine = MINING, rank = 40, maxRank = 75 } }
		M.tradeskill.thresholds = { [R1] = { 1, 40, 60, 80 }, [R2] = { 30, 110, 130, 150 }, [R3] = { 100, 180, 200, 230 },
			[R4] = { 220, 260, 290, 320 } }
		M.tradeskill.schematics = { [R1] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 2 }),
			[R2] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 3 }, { DYE, 1 }),
			[R3] = M.tradeskill.Schematic(BOLT, 1, { SILK, 2 }), [R4] = M.tradeskill.Schematic(BOLT, 1, { SILK, 4 }) }
		for id, name in pairs({ [CLOTH] = "Test Cloth", [DYE] = "Test Dye", [SILK] = "Test Silk", [BOLT] = "Test Bolt" }) do
			M.items.info[id] = { name = name }
			M.items.cached[id] = true
		end
		for id, name in pairs({ [R1] = "Plain Vest", [R2] = "Dyed Vest", [R3] = "Silk Vest", [R4] = "Grand Vest" }) do
			M.spells.known[id] = { name = name, icon = 1 }
		end
		M.containers.Set(0, { { CLOTH, 20 }, { DYE, 2 } })
		M.containers.Set(6, { { CLOTH, 7 } })
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "WARRIOR", online = true },
			{ name = "Altchar", rank = 3, guid = ALT, level = 30, class = "MAGE", online = false },
		} }
	end
end

-- The window of the first profession, an alt with materials, the mail, and the guild bank's snapshot.
local function ready()
	Mock.Advance(2)
	Mock.containers.OpenBank()
	Mock.containers.CloseBank()
	local C = A().Compat.Player
	A().Inventory.Root(true)[C.RealmKey()][ALT] = { name = "Altchar", faction = C.Faction(),
		bags = { [CLOTH] = 11, [SILK] = 3 }, bagsAt = GetServerTime() - 3600 }
	Mock.mail.messages = { { items = { { DYE, 4 } } } }
	Mock.mail.Open()
	Mock.Advance(1)
	Mock.mail.Close()
	A().BankRequests.BankItems = function()
		return { [CLOTH] = { itemID = CLOTH, available = 500, time = GetServerTime() - 3600, author = ALT } }
	end
	Mock.tradeskill.open = 1
	Mock.Fire("TRADE_SKILL_SHOW")
	Mock.Advance(3)
end

local function openPage()
	truthy(V():Open())
	Mock.Advance(3)
	return V().frame
end

local function byItem(rows)
	local out = {}
	for _, r in ipairs(rows) do out[r.item] = r end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("owned and needed (the criterion of M17.4)", function()
	before_boot(setup())

	it("each step shows the counts of M13.4, the guild bank apart", function()
		ready()
		openPage()
		local route = must(RT():Get(TAILORING))
		local checked = 0
		for _, opts in ipairs({ { alts = true, mail = true }, { alts = false, mail = true }, { alts = true, mail = false } }) do
			for i, step in ipairs(route.steps) do
				if step.recipe then
					local rows = V().MaterialRows(route, i, 1, opts)
					eq(#rows, #step.materials, "step " .. i)
					for n, r in ipairs(rows) do
						local count = Inv():Count(r.item, { alts = opts.alts, mail = opts.mail, guildBank = true })
						eq(r.item, step.materials[n].item)
						eq(r.need, step.materials[n].n)
						eq(r.owned, count.owned, "step " .. i .. " item " .. r.item)
						eq(r.missing, math.max(0, r.need - count.owned))
						eq(r.guildBank, count.guildBank)
						eq(A().ShoppingView.CountText(r), ("%d / %d"):format(math.min(count.owned, r.need), r.need))
						checked = checked + 1
					end
				end
			end
		end
		truthy(checked >= 6, "the steps were compared")
		local cloth = Inv():Count(CLOTH, { alts = true, mail = true, guildBank = true })
		eq(cloth.owned, 38, "bags 20, bank 7, the alt 11; the guild bank is never added")
		eq(cloth.guildBank, 500)
		eq(Inv():Count(DYE, { alts = true, mail = true }).owned, 6, "bags 2, mail 4")
	end)

	it("the open step's table draws those rows, and the chips change them", function()
		ready()
		local f = openPage()
		local rows = byItem(f.mats:GetData())
		eq(rows[CLOTH].owned, 38)
		eq(rows[CLOTH].guildBank, 500)
		local cell = said(f.mats.rows[1].cells.count)
		matches(cell, "^%d+ / %d+$")
		f.alts:Click()
		Mock.Advance(3)
		falsy(RT():Options().alts)
		eq(byItem(f.mats:GetData())[CLOTH].owned, 27, "Count alts off")
		f.alts:Click()
		Mock.containers.Set(0, { { CLOTH, 1 } })
		Mock.containers.Changed()
		Mock.Advance(3)
		eq(byItem(f.mats:GetData())[CLOTH].owned, 19, "updates while crafting: bags 1, bank 7, alt 11")
		eq(#Mock.errors, 0)
	end)

	it("the materials sort by their columns; the route does not", function()
		ready()
		local f = openPage()
		truthy(f.mats:Click("count"))
		eq(select(1, f.mats:GetSort()), "count")
		for _, id in ipairs({ "range", "recipe", "colour", "crafts", "cost", "source", "state" }) do
			falsy(f.steps:Click(id), id .. ": the route is a list in order (SPEC-21 §7.1)")
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("missing to the shopping list (SPEC-21 §7.4)", function()
	before_boot(setup())

	it("the step's recipe goes in the list, and the list misses what the page misses", function()
		ready()
		local f = openPage()
		local row = must(V().rows[V().openIndex])
		local page = byItem(f.mats:GetData())
		truthy(f.add:IsEnabled())
		f.add:Click()
		local list = SH():List()
		eq(#list, 1)
		eq(list[1].recipe, row.recipe)
		eq(list[1].n, row.step.crafts)
		eq(list[1].line, TAILORING)
		local result = byItem(SH():Compute().rows)
		local missing = 0
		for item, r in pairs(page) do
			eq(result[item].need, r.need, "item " .. item)
			eq(result[item].owned, r.owned, "item " .. item)
			eq(result[item].missing, r.missing, "item " .. item)
			missing = missing + r.missing
		end
		truthy(missing > 0, "something was missing")
		matches(said(f.status), "in the shopping list")
		f.add:Click()
		eq(SH():List()[1].n, row.step.crafts, "twice asks for nothing more")
		SH():Set(row.recipe, 999)
		f.add:Click()
		eq(SH():List()[1].n, 999, "a larger number is kept")
	end)

	it("the whole route: every recipe once, with its crafts added up", function()
		ready()
		local f = openPage()
		local crafts, recipes = {}, 0
		for _, step in ipairs(RT():Get(TAILORING).steps) do
			if step.recipe then
				if not crafts[step.recipe] then recipes = recipes + 1 end
				crafts[step.recipe] = (crafts[step.recipe] or 0) + step.crafts
			end
		end
		truthy(recipes >= 2, "the route has several recipes")
		f.addAll:Click()
		eq(#SH():List(), recipes)
		for _, e in ipairs(SH():List()) do eq(e.n, math.min(crafts[e.recipe], 999)) end
		local result = byItem(SH():Compute().rows)
		for _, step in ipairs(RT():Get(TAILORING).steps) do
			for _, m in ipairs(step.missing or {}) do truthy(result[m.item] and result[m.item].missing > 0, "item " .. m.item) end
		end
		eq(#Mock.errors, 0)
	end)

	it("keeps the first steps when the list is full and says how many stayed out", function()
		ready()
		openPage()
		for i = 1, SH().MAX_RECIPES - 1 do truthy(SH():Add(10000 + i)) end
		local added, left = V():AddRoute()
		eq(added, 1)
		truthy(left >= 1)
		eq(SH():List()[SH().MAX_RECIPES].recipe, V().rows[1].recipe, "the first step is kept")
		matches(said(V().frame.status), "did not fit")
	end)

	it("sends nothing", function()
		ready()
		openPage()
		Mock.chat.sent = {}
		V():AddRoute()
		Mock.Advance(1)
		for _, m in ipairs(Mock.chat.sent) do
			falsy(tostring(m.text or ""):find("990001", 1, true), "nothing of the route travels")
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page (SPEC-21 §7.1)", function()
	before_boot(setup())

	it("is a page of Professions; the current step is open and a click opens another", function()
		ready()
		local f = openPage()
		eq(A().Shell.selected, "levelling")
		eq(A().Shell.content.dest, "professions")
		deepEq(Pages.Keys(), { "professions", "orders", "shopping", "levelling" })
		eq(V():Line(), TAILORING, "the first crafting profession")
		matches(f.level:GetText(), "^1 / 75 · Apprentice")
		matches(f.summary:GetText(), "^To 300: %d+ step")
		local rows = f.steps:GetData()
		truthy(#rows >= 3)
		eq(rows[1].state, "current")
		eq(rows[2].state, "next")
		eq(V().openIndex, 1)
		local trains = 0
		for _, r in ipairs(rows) do if not r.recipe then trains = trains + 1 matches(r.name, "^Train ") end end
		eq(trains, 3, "the ranks at 75, 150 and 225")
		matches(rows[1].colourText, "orange")
		V():Select(2)
		eq(V().openIndex, 2)
		matches(f.stepTitle:GetText(), rows[2].recipe and "crafts" or "character level")
		for _, r in ipairs(rows) do
			if not r.recipe then
				V():Select(r.index)
				falsy(f.add:IsShown(), "nothing to craft in a rank step")
				eq(#f.mats:GetData(), 0)
				break
			end
		end
		V():Select(1)
		isNil(V().selected, "the current step again: the page follows the level")
		eq(#Mock.errors, 0)
	end)

	it("draws in the three themes", function()
		ready()
		local f = openPage()
		for _, id in ipairs(A().Theme.ORDER) do
			A().Theme.Apply(id)
			Mock.Advance(1)
			truthy(f:IsVisible(), id)
			truthy(#f.steps:GetData() > 0, id)
		end
		eq(#Mock.errors, 0)
	end)

	it("moves to the next step at the next skill level", function()
		ready()
		local f = openPage()
		local first = f.steps:GetData()[1]
		local second = f.steps:GetData()[2]
		Mock.tradeskill.own[1].rank = first.to
		Mock.tradeskill.open = nil
		Mock.Fire("TRADE_SKILL_CLOSE")
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(5)
		local now = V().rows[V().openIndex]
		eq(now.state, "current")
		eq(now.recipe, second.recipe)
		eq(now.from, first.to)
		eq(#Mock.errors, 0)
	end)

	it("the criterion and the chips are kept in the route's options", function()
		ready()
		local f = openPage()
		f.criterion.buttons.fewest:Click()
		eq(RT():Options().criterion, "fewest")
		f.mail:Click()
		falsy(RT():Options().mail)
		f.trainer:Click()
		falsy(RT():Options().trainer)
		f.breakdown:Click()
		truthy(SH():Options().breakdown, "the shopping list's switch")
		falsy(f.fishing:IsShown(), "only for Cooking")
		Mock.Advance(3)
		eq(#Mock.errors, 0)
	end)

	it("the side menu: own professions with their level, then under a line the others, greyed", function()
		ready()
		local f = openPage()
		local items = V():Choices()
		eq(items[1].id, TAILORING)
		eq(items[1].note, "1/75")
		eq(items[1].texture, A().Compat.TradeSkill.ProfessionIcon(TAILORING))
		falsy(items[1].dim)
		eq(items[2].id, MINING)
		eq(#items, #A().ProfSkills.ORDER)
		truthy(items[3].dim)
		truthy(items[3].divider)
		falsy(items[4].divider)
		isNil(items[3].note)
		matches(items[3].tip, "not learned")
		eq(f.menu.active, TAILORING)
		eq(#f.menu.ids, #items)
		f.menu.buttons[2]:Click()
		eq(V():Line(), MINING, "a click on the menu opens that profession")
		eq(f.menu.active, MINING)
		matches(f.title:GetText(), "^Levelling %- ")
		eq(#Mock.errors, 0)
	end)

	it("a large page: the whole menu, the chips, every column", function()
		ready()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		local f = openPage()
		f:SetSize(1250, 590)
		V():Refresh()
		falsy(V().narrow)
		falsy(V().compact)
		truthy(f.menu:IsShown()); falsy(f.pick and f.pick:IsShown())
		truthy(f.title:IsShown())
		truthy(f.alts:IsShown())
		falsy(f.options:IsShown())
		eq(#f.steps.columns, 7)
		eq(#f.mats.columns, 6)
		eq(f.steps.rowH, V().ROW_HEIGHT)
		eq(f.add:GetLabel(), "Missing to the shopping list")
	end)

	it("the smallest window: a field for the professions, Options in place of the chips, fewer columns", function()
		ready()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		local f = openPage()
		f:SetSize(608, 328)
		V():Refresh()
		truthy(V().narrow)
		truthy(V().slim)
		truthy(V().compact)
		falsy(f.menu:IsShown()); truthy(f.pick:IsShown())
		eq(f.pick:Selected(), f.menu.active, "the field shows the open profession")
		falsy(f.name:IsShown(), "the field says the name, the level and the bar are not drawn twice")
		falsy(f.level:IsShown()); falsy(f.bar:IsShown())
		eq(select(5, f.body:GetPoint(1)), -V().COMPACT.pad, "no row of its own: it is in the header")
		falsy(f.title:IsShown())
		for _, chip in ipairs(f.chips) do falsy(chip:IsShown()) end
		truthy(f.options:IsShown())
		eq(#f.steps.columns, 5)
		eq(#f.mats.columns, 4)
		eq(f.steps.rowH, V().COMPACT.row)
		eq(f.add:GetLabel(), "Add missing")
		eq(f.addAll:GetLabel(), "Whole route")
		eq(f.level:GetText(), "1/75")
		truthy(f.steps:GetHeight() >= V().COMPACT.head + 3 * V().COMPACT.row, "three steps show")
		truthy(f.mats:IsShown())
		local tip = V().StepTip(f.steps:GetData()[1], true)
		matches(tip[2].text, "orange")
		local all = {}
		for _, line in ipairs(V():NotesTip()) do all[#all + 1] = type(line) == "table" and line.text or line end
		contains(table.concat(all, " "), "To 300")
		-- the Options menu holds the chips
		local items = V():OptionItems()
		eq(items[1].id, "alts")
		truthy(items[1].checked)
		f.options:Click()
		truthy(A().Widgets.Menu.IsOpen())
		items[1].onClick(items[1])
		falsy(RT():Options().alts)
		-- a gathering skill has no options
		V():SetLine(MINING)
		falsy(f.options:IsShown())
		truthy(f.gather:IsShown())
		falsy(A().Widgets.Menu.IsOpen())
		-- large again
		f:SetSize(1250, 590)
		V():SetLine(TAILORING)
		falsy(V().compact)
		eq(#f.steps.columns, 7)
		truthy(f.alts:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("under 700 points the professions are a field in the card's first row, and nothing is lost on the way (#755, step 4)", function()
		ready()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		local f = openPage()
		f:SetSize(1250, 590)
		V():Refresh()
		truthy(f.menu:IsShown()); falsy(f.pick and f.pick:IsShown())
		local _, rel = f.card:GetPoint(1)
		eq(rel, f.menu, "the card is beside the menu")
		V():SetLine(MINING)
		local moved, clear = 0, f.card.ClearAllPoints
		f.card.ClearAllPoints = function(self, ...) moved = moved + 1 return clear(self, ...) end
		f:SetSize(680, 590)
		V():Refresh()
		falsy(f.menu:IsShown()); truthy(f.pick:IsShown()); truthy(V().narrow)
		eq(moved, 1, "the card moves once when the width crosses 700")
		V():Refresh(); V():Resized()
		eq(moved, 1, "and not again at the same width")
		_, rel = f.card:GetPoint(1)
		eq(rel, f, "the card has the whole page")
		eq(f.pick:Selected(), MINING, "the field says which profession is open")
		eq(V():Line(), MINING)
		eq(select(5, f.body:GetPoint(1)), -(V().CARD_PAD + A().Widgets.PICK_ROW), "the field has a row above the card's content")
		-- every profession of the menu is in the field, the dimmed ones too, with the level after the name
		eq(#f.pick.choices, #f.menu:Items())
		matches(f.pick.choices[1].text, "%d+/75")
		eq(f.pick.choices[#f.pick.choices].token, "text-3", "a profession not learned is dimmed")
		-- a choice in the field is the menu's choice
		f.pick:Select(TAILORING)
		eq(V():Line(), TAILORING); eq(f.menu.active, TAILORING)
		f:SetSize(1250, 590)
		V():Refresh()
		truthy(f.menu:IsShown()); falsy(f.pick and f.pick:IsShown())
		eq(moved, 2)
		eq(V():Line(), TAILORING, "back at the side: the same profession")
		eq(select(5, f.body:GetPoint(1)), -V().CARD_PAD)
		eq(#Mock.errors, 0)
	end)

	it("a wide but low page keeps every column and takes the low layout", function()
		ready()
		local f = openPage()
		f:SetSize(1250, 360)
		V():Refresh()
		falsy(V().narrow)
		falsy(V().slim)
		truthy(V().compact)
		eq(#f.steps.columns, 7)
		truthy(f.options:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("a gathering skill shows its own parts instead of a route", function()
		ready()
		local f = openPage()
		truthy(V():SetLine(MINING))
		truthy(f.gather:IsShown())
		falsy(f.message:IsShown())
		falsy(f.steps:IsShown())
		falsy(f.criterion:IsShown())
		for _, chip in ipairs(f.chips) do falsy(chip:IsShown()) end
		V():SetLine(TAILORING)
		truthy(f.steps:IsShown())
		falsy(f.gather:IsShown())
		truthy(f.alts:IsShown())
		eq(A().Config.db.char.levelling.line, TAILORING, "remembered")
	end)

	it("a profession not learned: a preview from 1, or what to do", function()
		ready()
		local f = openPage()
		V():SetLine(171)
		Mock.Advance(3)
		truthy(f.message:IsShown())
		matches(said(f.message), "open this profession")
		eq(f.level:GetText(), "Not learned")
		local route = must(RT():Get(171))
		truthy(route.preview)
		isNil(RT():Current(171), "no current step without the profession")
		eq(#Mock.errors, 0)
	end)

	it("Fishing + Cooking without Fishing says so", function()
		ready()
		local f = openPage()
		V():SetLine(COOKING)
		truthy(f.fishing:IsShown())
		f.fishing:Click()
		Mock.Advance(1)
		matches(said(f.message), "needs the Fishing skill")
		eq(#Mock.errors, 0)
	end)

	it("/accord level opens it, also on a profession by name or number", function()
		ready()
		Mock.Slash("/accord level")
		Mock.Advance(1)
		eq(A().Shell.selected, "levelling")
		Mock.Slash("/accord level " .. MINING)
		eq(V():Line(), MINING)
		Mock.Slash("/accord level " .. V().ProfessionName(TAILORING):sub(1, 5):lower())
		eq(V():Line(), TAILORING)
		Mock.ClearOutput()
		Mock.Slash("/accord level nonsense")
		eq(V():Line(), TAILORING)
		contains(table.concat(Mock.output, " "), "nonsense")
		Mock.ClearOutput()
		Mock.Slash("/accord help")
		contains(table.concat(Mock.output, " "), "/accord level")
	end)

	it("What I share says that the route stays here", function()
		ready()
		local found
		for _, row in ipairs(A().ShareModel.Describe()) do if row.id == "levelling" then found = row end end
		truthy(found)
		contains(table.concat(found.lines, " "), "stay on this computer")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the other recipes of a range (Q96)", function()
	before_boot(function(M)
		setup()(M)
		M.tradeskill.own[1].recipes = { R1, R2, R3, R4, DROPPED }
		M.tradeskill.thresholds[DROPPED] = { 1, 40, 60, 80 }
		M.tradeskill.own[1].levels[DROPPED] = 1
		M.spells.known[DROPPED] = { name = "Found Pattern Shirt", icon = 1 }
	end)

	it("lists what to buy, loot or earn with its source, and the route never takes it", function()
		ready()
		A().Config.db.char.levelling.learned[TAILORING] = { R1, R2, R3, R4 }
		A().Bus:Emit("PROF_THRESHOLDS_CHANGED", TAILORING)
		local f = openPage()
		truthy(A().ProfData.RecipeItems(DROPPED)[1], "an item teaches it")
		isNil(A().ProfData.TrainerRecipe(DROPPED))
		for _, r in ipairs(V().rows) do truthy(r.recipe ~= DROPPED) end
		local others = V().OtherRecipes(TAILORING, V().rows[1].step)
		eq(#others, 1)
		eq(others[1].recipe, DROPPED)
		truthy(others[1].source ~= "")
		truthy(f.other:IsShown())
		matches(f.other:GetLabel(), "%(1%)")
		falsy(V().OtherRecipes(TAILORING, { recipe = R4, from = 200, to = 220 })[1], "out of its range")
		local d = must(V():ShowOther())
		eq(#d.table:GetData(), 1)
		truthy(d.table:Click("skill"), "its columns sort")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("no link and no address (PRF-01)", function()
	before_boot(setup())

	it("no text of the page points to a website", function()
		local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")
		local seen = 0
		for key, text in pairs(L) do
			if type(key) == "string" and key:find("^LVL_") then
				seen = seen + 1
				falsy(tostring(text):lower():find("http", 1, true), key)
				falsy(tostring(text):lower():find("www.", 1, true), key)
			end
		end
		truthy(seen > 40)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the demo (SPEC-21 §10)", function()
	before_boot(setup())

	it("an invented Leatherworking 87 with its route, nothing read from the game, the real one back after", function()
		ready()
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		local f = openPage()
		eq(V():Line(), 165)
		matches(f.level:GetText(), "^87 / 150")
		local route = must(RT():Get(165))
		truthy(#route.steps >= 3)
		eq(route.from, 87)
		truthy(#f.mats:GetData() >= 1)
		local rows = f.mats:GetData()
		local owned = 0
		for _, r in ipairs(rows) do owned = owned + r.owned end
		truthy(owned > 0, "the invented inventory counts")
		local summary = f.summary:GetText()
		matches(summary, "^To %d+: %d+ step")
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		eq(V():Line(), TAILORING)
		eq(A().ProfSkills:Get(165), nil)
		eq(A().ProfSkills:Get(TAILORING).rank, 1)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch professions off", function()
	before_boot(setup({ econ = true, professions = false }))

	it("no page, no tab, no command", function()
		Mock.Advance(2)
		falsy(V().Enabled())
		falsy(V():Open())
		eq(select(1, V():AddRoute()), 0)
		Mock.Slash("/accord level")
		falsy(A().Shell.selected == "levelling")
		Mock.Slash("/accord shopping")
		deepEq(Pages.Keys(), { "professions", "orders", "shopping" })
		eq(#Mock.errors, 0)
	end)
end)

describe("the recipes' icons (#543)", function()
	before_boot(setup())

	it("are the Recipes tab's (the made item), asked for when not cached, in the route, tracker data and list", function()
		ready()
		Mock.items.info[BOLT].icon = 134830
		openPage()
		Mock.Advance(5)
		local step
		for _, r in ipairs(V().frame.steps:GetData()) do if r.recipe == R1 then step = r end end
		must(step)
		eq(step.icon, 134830, "not the spell's generic icon")
		local route = RT():ComputeNow(TAILORING)
	A().Config.db.account.reagents = nil
		V().StepRows(route, 1)
		Mock.Advance(5)
		truthy(A().Reagents:Get(R1), "asked for again")
		truthy(SH():Add(R1, 1))
		eq(AzerothAccord.ShoppingView.RecipeRows()[1].icon, 134830)
	end)
end)
