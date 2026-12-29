-- The route engine of the professions assistant (M17.3; SPEC-21 §4.2, §6, §12; SPEC-10 Q88, Q96): the route of a test
-- profession reaches 300 with only the recipes the thresholds allow; a skill-up moves to the next step with no view
-- open; orange and yellow as §6.3 says; the owned materials are used up in the route's order; without prices the
-- fewest crafts; the ranks and the character's level; the colours narrow the thresholds and the estimate stays inside
-- them; "best recipe now" follows the colours; Fishing + Cooking; the calls of §3.1 Accord never makes fail the test
-- (Tests/mock/91_professions.lua); the switch `professions` (on since M17.7) and `econ`.
local function A() return AzerothAccord end
local function RT() return AzerothAccord.ProfRoute end
local function TH() return AzerothAccord.SkillThresholds end
local function PS() return AzerothAccord.ProfSkills end
local function must(v, note) truthy(v, note) return v end

local TAILORING, COOKING, FISHING = 197, 185, 356

-- A test profession: six recipes in a row, each with one material, and four ranks.
local function th(o, y, g, grey, k) return { orange = o, yellow = y, green = g, grey = grey, k = k or 1 } end
local function rec(id, t, item, n, extra)
	local c = { id = id, th = t, reagents = { { item = item, n = n or 1 } }, learned = true }
	for k, v in pairs(extra or {}) do c[k] = v end
	return c
end
local RANKS = { { max = 75, level = 5, cost = 10, spell = 1 }, { max = 150, level = 10, cost = 500, spell = 2 },
	{ max = 225, level = 20, cost = 5000, spell = 3 }, { max = 300, level = 35, cost = 50000, spell = 4 } }
local function profession()
	return {
		rec(101, th(1, 30, 45, 60), 1), rec(102, th(50, 80, 95, 110), 2), rec(103, th(100, 125, 140, 155), 3),
		rec(104, th(150, 175, 190, 205), 4), rec(105, th(200, 225, 240, 255), 5), rec(106, th(250, 275, 290, 305), 6),
	}
end
local function plan(extra)
	local input = { rank = 1, maxRank = 75, level = 60, criterion = "cheapest", candidates = profession(), owned = {},
		price = { 100, 100, 100, 100, 100, 100 }, ranks = RANKS }
	for k, v in pairs(extra or {}) do input[k] = v end
	return RT().Plan(input)
end
local function byId(list)
	local out = {}
	for _, c in ipairs(list) do out[c.id] = c end
	return out
end
local function recipeSteps(route)
	local out = {}
	for _, st in ipairs(route.steps) do if st.recipe then out[#out + 1] = st end end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the pure engine (SPEC-21 §6)", function()
	it("reaches 300 with only the recipes the thresholds allow, training each rank on the way", function()
		local route = plan()
		isNil(route.stop)
		eq(route.from, 1)
		eq(route.to, 300)
		local cands = byId(profession())
		local trains, s = {}, 1
		for _, st in ipairs(route.steps) do
			eq(st.from, s, "the steps follow each other")
			if st.recipe then
				local t = cands[st.recipe].th
				truthy(t.orange <= st.from, "orange at the start of the step")
				truthy(st.to <= t.grey, "never past the grey threshold")
				truthy(st.crafts >= st.to - st.from, "at least one craft a point")
			else
				trains[#trains + 1] = st.from
				eq(st.to, st.from)
			end
			s = st.to
		end
		eq(table.concat(trains, " "), "75 150 225")
		truthy(route.crafts >= 299)
	end)

	it("prefers the orange recipe unless a yellow one is cheaper per point", function()
		-- at 10: A is orange (one craft a point), B is yellow with chance (25 - 10) / (25 - 5) = 0.75
		local function pick(priceB)
			local route = RT().Plan({ rank = 10, maxRank = 11, target = 11, criterion = "cheapest",
				candidates = { rec(1, th(1, 20, 30, 40), 11), rec(2, th(1, 5, 15, 25), 12) },
				price = { [11] = 10, [12] = priceB } })
			return route.steps[1].recipe
		end
		eq(pick(4), 2, "yellow: 4 / 0.75 = 5.3 per point, less than 10")
		eq(pick(9), 1, "yellow: 9 / 0.75 = 12 per point, more than 10")
		eq(pick(7.5), 1, "the same cost a point: orange first")
	end)

	it("uses up the owned materials in the route's order, then buys", function()
		local route = plan({ owned = { [1] = 10 } })
		local first = recipeSteps(route)[1]
		eq(first.recipe, 101)
		eq(first.from, 1)
		eq(first.colour, "orange")
		truthy(first.crafts >= 29)
		eq(first.materials[1].n, first.crafts)
		eq(first.missing[1].n, first.crafts - 10, "only the part not owned is missing")
		truthy(first.cost > (first.crafts - 11) * 100 and first.cost <= (first.crafts - 10) * 100, "the expected crafts, priced")
	end)

	it("without prices: the recipes with every material owned first, the others by the fewest crafts", function()
		local route = RT().Plan({ rank = 10, maxRank = 20, target = 11, criterion = "cheapest",
			candidates = { rec(1, th(1, 20, 30, 40), 11), rec(2, th(1, 2, 5, 25), 12), rec(3, th(1, 2, 3, 30), 13) },
			owned = { [13] = 50 }, price = {} })
		eq(route.steps[1].recipe, 3, "green but owned: a known cost of 0")
		route = RT().Plan({ rank = 10, maxRank = 20, target = 11, criterion = "cheapest",
			candidates = { rec(1, th(1, 20, 30, 40), 11), rec(2, th(1, 2, 5, 25), 12) }, price = {} })
		eq(route.steps[1].recipe, 1, "no price at all: the fewest crafts")
		truthy(route.unpriced[11])
		route = RT().Plan({ rank = 10, maxRank = 20, target = 11, criterion = "cheapest",
			candidates = { rec(1, th(1, 20, 30, 40), 11), rec(2, th(1, 2, 5, 25), 12) }, price = { [12] = 1000 } })
		eq(route.steps[1].recipe, 2, "a known price comes before a material without one")
	end)

	it("Fewest crafts takes the orange recipe even when it is dearer", function()
		local input = { rank = 10, maxRank = 20, target = 11, criterion = "fewest",
			candidates = { rec(1, th(1, 20, 30, 40), 11), rec(2, th(1, 2, 5, 25), 12) }, price = { [11] = 1000, [12] = 1 } }
		eq(RT().Plan(input).steps[1].recipe, 1)
		input.criterion = "cheapest"
		eq(RT().Plan(input).steps[1].recipe, 2)
	end)

	it("adds a trainer recipe's cost once, spread over the points it can still give", function()
		local trainer = rec(2, th(1, 30, 40, 50), 12, 1, { learned = false, cost = 4900 })
		local route = RT().Plan({ rank = 1, maxRank = 20, target = 20, criterion = "cheapest",
			candidates = { rec(1, th(1, 30, 40, 50), 11), trainer }, price = { [11] = 200, [12] = 1 } })
		eq(#route.steps, 1)
		eq(route.steps[1].recipe, 2, "4900 / 49 + 1 = 101 a point, less than 200")
		eq(route.steps[1].learn, 4900)
		eq(route.cost, 4900 + 19)
		trainer.level = 30
		route = RT().Plan({ rank = 1, maxRank = 20, target = 20, level = 20, criterion = "cheapest",
			candidates = { rec(1, th(1, 30, 40, 50), 11), trainer }, price = { [11] = 200, [12] = 1 } })
		eq(route.steps[1].recipe, 1, "the character is too low to learn it")
	end)

	it("stops at a rank it does not know, or one the character is too low for", function()
		local route = plan({ ranks = { RANKS[1], RANKS[2] } })
		eq(route.stop, "rank")
		eq(route.to, 150)
		route = plan({ level = 15 })
		eq(route.stop, "level")
		eq(route.to, 150)
		eq(route.stopRank.level, 20)
		route = plan({ candidates = { rec(101, th(1, 30, 45, 60), 1) } })
		eq(route.stop, "recipes")
		eq(route.to, 60, "nothing gives a point from grey on")
	end)

	it("gives k points a craft with numSkillUps", function()
		local route = RT().Plan({ rank = 1, maxRank = 20, target = 11, candidates = { rec(1, th(1, 30, 40, 50, 2), 11) },
			price = { [11] = 1 } })
		eq(route.steps[1].crafts, 5)
	end)

	it("calls the yield it is given after each point, and none of its own inside a coroutine", function()
		local yields = 0
		local input = { rank = 1, maxRank = 300, criterion = "cheapest", candidates = profession(), price = {} }
		local route = RT().Plan(input, function() yields = yields + 1 end)
		eq(yields, 299, "one a point")
		eq(route.to, 300)
		local co = coroutine.create(function() return RT().Plan(input) end)
		local ok, whole = coroutine.resume(co)
		truthy(ok)
		eq(coroutine.status(co), "dead", "without a yield it runs in one go")
		eq(whole.to, 300)
	end)

	it("best recipe now: the colour first, then how many are possible, then the cost", function()
		local best = RT().Best({ { id = 1, difficulty = 2, possible = 9, value = 1 }, { id = 2, difficulty = 1, possible = 1, value = 50 },
			{ id = 3, difficulty = 0, possible = 0, value = 1 }, { id = 4, difficulty = 3, possible = 9, value = 0 },
			{ id = 5, difficulty = 1, possible = 4, value = 90 }, { id = 6, difficulty = 1, possible = 4, value = 80 } })
		eq(best.id, 6, "yellow (no orange can be crafted), 4 possible, the cheaper materials")
		isNil(RT().Best({ { id = 4, difficulty = 3, possible = 9 } }), "grey gives nothing")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Cloth (11) -> bolt (21) -> shirt: the bolt recipe is orange to 10 and grey at 11, so it gives exactly 10 bolts.
describe("intermediate crafts join the stock of the later steps (#471)", function()
	local CL, BT, DY = 11, 21, 31
	local function make(extra)
		local bolt = rec(201, th(1, 11, 11, 11), CL, 2, { out = BT, made = 1 })
		for k, v in pairs(extra or {}) do bolt[k] = v end
		return bolt
	end
	local function run(candidates, extra)
		local input = { rank = 1, maxRank = 75, target = 21, criterion = "cheapest", candidates = candidates,
			price = { [CL] = 100, [BT] = 1000, [DY] = 500 } }
		for k, v in pairs(extra or {}) do input[k] = v end
		return RT().Plan(input)
	end
	local shirt = rec(202, th(11, 30, 40, 50), BT)

	it("does not buy again the bolts an earlier step made", function()
		local route = run({ make(), shirt })
		eq(#route.steps, 2)
		eq(route.steps[2].recipe, 202)
		eq(route.steps[2].materials[1].n, 10, "the step still uses the bolts")
		eq(#route.steps[2].missing, 0, "made by the step before")
		eq(route.steps[2].cost, 0)
		eq(route.cost, 10 * 2 * 100, "only the cloth")
		isNil(route.steps[1].out, "no internal field stays in a step")
		isNil(route.steps[1].made)
	end)

	it("buys only what the crafted ones do not cover", function()
		local route = run({ make(), shirt }, { target = 26 })
		eq(route.steps[2].missing[1].n, 5)
		eq(route.cost, 2000 + 5 * 1000)
		route = run({ make({ made = 2 }), shirt }, { target = 26 })
		eq(#route.steps[2].missing, 0, "two bolts a craft: 20 for 15 shirts")
		eq(route.cost, 2000)
	end)

	it("lets Cheapest choose a recipe for the bolts it has made", function()
		local dyed = rec(203, th(11, 30, 40, 50), DY)
		local route = run({ make(), shirt, dyed })
		eq(route.steps[2].recipe, 202, "the bolts cost nothing now; dye costs 500")
		route = run({ make({ out = 99 }), shirt, dyed })
		eq(route.steps[2].recipe, 203, "without them the dye is cheaper than a bolt")
		eq(route.cost, 2000 + 10 * 500)
	end)

	it("counts them in Fewest crafts too: the same recipes, nothing missing for what was made", function()
		local with = run({ make(), shirt }, { criterion = "fewest" })
		local without = run({ make({ out = 99 }), shirt }, { criterion = "fewest" })
		eq(with.crafts, without.crafts)
		eq(with.steps[2].recipe, without.steps[2].recipe)
		eq(#with.steps[2].missing, 0)
		eq(without.steps[2].missing[1].n, 10)
	end)

	it("changes nothing when no recipe of the route uses what is made", function()
		local function flat(route)
			local out = { route.cost, route.crafts }
			for _, st in ipairs(route.steps) do
				out[#out + 1] = ("%s:%d-%d:%s:%d"):format(tostring(st.recipe or st.train), st.from, st.to, tostring(st.cost),
					#(st.missing or {}))
			end
			return table.concat(out, " ")
		end
		for _, criterion in ipairs({ "cheapest", "fewest" }) do
			local made = profession()
			for _, c in ipairs(made) do c.out, c.made = 9000 + c.id, 1 end
			eq(flat(plan({ criterion = criterion, candidates = made })), flat(plan({ criterion = criterion })), criterion)
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the thresholds (SPEC-21 §4.2, Q88)", function()
	it("narrows the limits with the colours seen and keeps the estimate inside them", function()
		local T = TH()
		local e = { grey = 100 }
		local t = T.Compute(e, 60, "trainer")
		eq(t.yellow, 70, "orange + (grey - orange) / 4")
		eq(t.green, 85, "half way between yellow and grey")
		truthy(t.estimated.yellow and t.estimated.green)
		T.Narrow(e, 0, 72)
		eq(T.Compute(e, 60).yellow, 73, "orange at 72: yellow above 72")
		T.Narrow(e, 1, 75)
		t = T.Compute(e, 60)
		eq(t.yellow, 73)
		eq(t.green, 86)
		T.Narrow(e, 0, 74)
		t = T.Compute(e, 60)
		eq(t.yellow, 75, "orange at 74, yellow at 75: fixed")
		falsy(t.estimated.yellow)
		T.Narrow(e, 2, 85)
		eq(T.Compute(e, 60).green, 85, "green at 85: green is 85 or less")
		truthy(T.Narrow(e, 0, 90), "orange at 90 contradicts yellow at 75: the limits are cleared")
		eq(e.yLo, 91)
		isNil(e.yHi)
		isNil(T.Compute({}, 1), "no grey threshold: out of the route")
		t = T.Compute({ grey = 40 }, nil)
		eq(t.orange, 1)
		truthy(t.estimated.orange)
		eq(T.Colour(th(10, 20, 30, 40), 5), "red")
		eq(T.Colour(th(10, 20, 30, 40), 25), "yellow")
		eq(T.Colour(th(10, 20, 30, 40), 40), "grey")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- A test profession in the fake client: Tailoring with four invented recipes, colours that follow the level.
local R1, R2, R3, R4, RT_TRAIN = 990001, 990002, 990003, 990004, 990005
local CLOTH, BOLT, DYE, SILK, TRAINCLOTH = 991001, 991002, 991003, 991004, 991005

local function client(features)
	return function(M)
		M.features = features or { econ = true, professions = true }
		M.tradeskill.skillLines = true
		M.tradeskill.AddAllRecipeIDs()
		M.tradeskill.own = { { name = "Tailoring", skillLine = TAILORING, rank = 1, maxRank = 300,
			recipes = { R1, R2, R3, R4 }, levels = { [R1] = 1, [R2] = 70, [R3] = 140, [R4] = 220 } } }
		M.tradeskill.thresholds = { [R1] = { 1, 40, 60, 80 }, [R2] = { 70, 110, 130, 150 }, [R3] = { 140, 180, 200, 230 },
			[R4] = { 220, 260, 290, 320 } }
		M.tradeskill.schematics = { [R1] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 2 }),
			[R2] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 3 }, { DYE, 1 }),
			[R3] = M.tradeskill.Schematic(BOLT, 1, { SILK, 2 }), [R4] = M.tradeskill.Schematic(BOLT, 1, { SILK, 4 }) }
		M.containers.Set(0, { { CLOTH, 20 } })
	end
end

local function openWindow()
	Mock.tradeskill.open = 1
	Mock.Fire("TRADE_SKILL_SHOW")
	Mock.Advance(3)
end

describe("the switch professions off", function()
	before_boot(client({ econ = true, professions = false }))

	it("reads, observes and computes nothing while it is off", function()
		falsy(A().Features.On("professions"))
		eq(#PS():Lines(), 0)
		openWindow()
		eq(#TH():Learned(TAILORING), 0)
		isNil(A().Config.db.account.prof)
		local route, why = RT():ComputeNow(TAILORING)
		isNil(route)
		eq(why, "off")
		isNil(RT():BestNow(TAILORING))
	end)
end)

describe("the switch professions with econ off", function()
	before_boot(client({ econ = false, professions = true }))

	it("stays off", function()
		falsy(A().Features.On("professions"))
		eq(select(2, RT():ComputeNow(TAILORING)), "off")
	end)
end)

describe("the route from the game (SPEC-21 §6.1, §6.4)", function()
	before_boot(client())

	it("reads the levels in the background and the window's colours as observations", function()
		local s = must(PS():Get(TAILORING))
		eq(s.rank, 1)
		eq(s.kind, "craft")
		isNil(PS():Get(45), "a weapon skill is not a profession")
		openWindow()
		eq(table.concat(TH():Learned(TAILORING), " "), table.concat({ R1, R2, R3, R4 }, " "))
		local t = must(TH():Get(R1, TAILORING))
		eq(t.grey, 80, "maxTrivialLevel")
		eq(t.orange, 1, "the client's required level")
		eq(t.source, "client")
		eq(A().Config.db.account.prof.obs[R1].yLo, 2, "orange at 1: yellow above 1")
	end)

	it("reaches 300 with only the recipes the thresholds allow", function()
		openWindow()
		local route = must(RT():ComputeNow(TAILORING))
		isNil(route.stop)
		eq(route.to, 300)
		for _, st in ipairs(recipeSteps(route)) do
			local t = TH():Get(st.recipe, TAILORING)
			truthy(t.orange <= st.from and st.to <= t.grey, "step " .. st.from .. "-" .. st.to)
		end
		eq(#route.left.thresholds, 0)
		eq(#route.left.reagents, 0)
	end)

	it("moves to the next step at a skill-up, with no view open, and computes it again in the background", function()
		Mock.containers.Set(0, {})   -- nothing owned, no prices: by the fewest crafts
		openWindow()
		local route = must(RT():ComputeNow(TAILORING))
		local steps = recipeSteps(route)
		local first, second = steps[1], steps[2]
		eq(select(1, RT():Current(TAILORING)).recipe, first.recipe)
		local events = {}
		A().Bus:On("PROF_ROUTE_CHANGED", function(line, what) events[#events + 1] = what end)
		Mock.tradeskill.open = nil
		Mock.Fire("TRADE_SKILL_CLOSE")
		Mock.tradeskill.own[1].rank = first.to
		Mock.Fire("SKILL_LINES_CHANGED")
		local now = RT():Current(TAILORING)
		eq(now.recipe, second.recipe, "the next step at once")
		Mock.Advance(3)
		local again = RT():Get(TAILORING)
		eq(again.from, first.to, "computed again from the new level")
		eq(recipeSteps(again)[1].recipe, second.recipe)
		eq(events[1], "stale")
		eq(events[#events], "done")
		falsy(A().Shell and A().Shell.IsShown and A().Shell:IsShown(), "no view was opened")
	end)

	it("computes again when the owned materials change", function()
		openWindow()
		local before = must(RT():ComputeNow(TAILORING))
		local cost = recipeSteps(before)[1].missing[1]
		Mock.containers.Set(0, { { CLOTH, 1000 } })
		Mock.containers.Changed()
		Mock.Advance(5)   -- the read of the bags, the quiet LOOT_DELAY, then the computation
		local after = RT():Get(TAILORING)
		truthy(after.at and not after.stale)
		eq(#recipeSteps(after)[1].missing, 0, "the cloth is owned now")
		truthy(cost, "it was missing before")
	end)

	-- the route held and settled: nothing else is left to compute
	local function settled()
		openWindow()
		must(RT():ComputeNow(TAILORING))
		Mock.Advance(10)
		local events = {}
		A().Bus:On("PROF_ROUTE_CHANGED", function(line, what) events[#events + 1] = what end)
		return RT().state.stats.computed, events
	end

	it("computes nothing when something no route uses is looted (#470)", function()
		local computed, events = settled()
		Mock.containers.Set(0, { { CLOTH, 20 }, { 991999, 3 } })
		Mock.containers.Changed()
		Mock.Advance(10)
		eq(RT().state.stats.computed, computed)
		eq(#events, 0, "not even marked stale")
		falsy(RT():Held(TAILORING).stale)
	end)

	it("computes once for a whole loot window with materials (#470)", function()
		local computed = settled()
		for i = 1, 5 do   -- one item after the other, slower than the read of the bags
			Mock.containers.Set(0, { { CLOTH, 20 + i }, { 991999, i } })
			Mock.containers.Changed()
			Mock.Advance(0.7)
		end
		eq(RT().state.stats.computed, computed, "still gathering")
		Mock.Advance(10)
		eq(RT().state.stats.computed, computed + 1)
		falsy(RT():Held(TAILORING).stale)
	end)

	it("computes again when the breakdown switch moves, not for another shopping change", function()
		local computed = settled()
		A().Shopping:Changed()
		Mock.Advance(10)
		eq(RT().state.stats.computed, computed)
		A().Shopping:SetBreakdown(true)
		Mock.Advance(10)
		eq(RT().state.stats.computed, computed + 1)
	end)

	it("never computes in combat", function()
		openWindow()
		must(RT():ComputeNow(TAILORING))
		Mock.world.inCombat = true
		Mock.tradeskill.own[1].rank = 50
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(5)
		truthy(RT():Get(TAILORING).stale, "waits for the end of the fight")
		Mock.world.inCombat = false
		Mock.Advance(3)
		eq(RT():Get(TAILORING).from, 50)
	end)

	it("best recipe now follows the window's colours", function()
		Mock.tradeskill.own[1].rank = 75
		Mock.Fire("SKILL_LINES_CHANGED")
		openWindow()
		Mock.containers.Set(0, { { CLOTH, 20 }, { DYE, 5 } })
		local best = must(RT():BestNow(TAILORING))
		eq(best.recipe, R2, "R1 is green at 75, R2 orange")
		eq(best.colour, "orange")
		eq(best.possible, 5)
		Mock.containers.Set(0, { { CLOTH, 20 } })
		best = must(RT():BestNow(TAILORING))
		eq(best.recipe, R1, "R2 cannot be crafted without dye: R1, green")
		eq(best.colour, "green")
		eq(best.possible, 10)
		Mock.tradeskill.own[1].rank = 120
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.containers.Set(0, { { CLOTH, 20 }, { DYE, 5 } })
		best = must(RT():BestNow(TAILORING))
		eq(best.recipe, R2, "R1 is grey at 120")
		eq(best.colour, "yellow", "the colour the window shows at 120")
		Mock.tradeskill.open = nil
		eq(select(2, RT():BestNow(TAILORING)), "closed")
	end)
end)

describe("best recipe now without a craftable orange recipe", function()
	before_boot(client())

	it("takes nothing grey and nothing that cannot be crafted", function()
		Mock.tradeskill.own[1].rank = 85
		Mock.Fire("SKILL_LINES_CHANGED")
		openWindow()
		local best, why = RT():BestNow(TAILORING)
		isNil(best, "R1 is grey at 85, R2 needs dye")
		eq(why, "none")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Fishing + Cooking: a recipe with a fish of the `fish` table, one without.
describe("Fishing + Cooking (SPEC-21 §4.6)", function()
	local FISHR, MEATR, SPICE, MEAT = 992001, 992002, 992003, 992004
	local fishItem, fishArea, fishBase

	before_boot(function(M)
		M.features = { econ = true, professions = true }
		M.tradeskill.skillLines = true
		M.tradeskill.AddAllRecipeIDs()
		M.tradeskill.own = { { name = "Cooking", skillLine = COOKING, rank = 1, maxRank = 300, recipes = { FISHR, MEATR },
			levels = { [FISHR] = 1, [MEATR] = 1 } }, { name = "Fishing", skillLine = FISHING, rank = 1, maxRank = 300 } }
		M.tradeskill.thresholds = { [FISHR] = { 1, 200, 250, 320 }, [MEATR] = { 1, 200, 250, 320 } }
	end)

	local function setFish()
		local P = A().ProfData
		-- the fish of the table with the lowest base, and the level that can catch it
		for _, row in ipairs(P.Rows("fish")) do
			local base = P.FishingBase(row[1])
			if base and (not fishBase or base < fishBase) then fishItem, fishArea, fishBase = row[2], row[1], base end
		end
		Mock.tradeskill.schematics = { [FISHR] = Mock.tradeskill.Schematic(1, 1, { fishItem, 1 }, { SPICE, 1 }),
			[MEATR] = Mock.tradeskill.Schematic(2, 1, { MEAT, 1 }) }
	end

	it("uses only the fish recipes whose fish the character can catch, the fish free, and says where", function()
		setFish()
		truthy(fishItem, "the fish table has a fish")
		Mock.tradeskill.own[2].rank = math.max(1, fishBase)
		Mock.Fire("SKILL_LINES_CHANGED")
		openWindow()
		local plain = must(RT():ComputeNow(COOKING))
		truthy(#recipeSteps(plain) >= 1)
		must(RT():SetOption("fishing", true))
		local route = must(RT():ComputeNow(COOKING))
		local steps = recipeSteps(route)
		for _, st in ipairs(steps) do eq(st.recipe, FISHR, "only the fish recipe") end
		local st = steps[1]
		local fish = must(st.fish and st.fish[fishItem])
		eq(fish[1].base, fishBase)
		for _, m in ipairs(st.missing) do ne(m.item, fishItem, "the fish is caught, not bought") end
		eq(route.left.fish, 1, "the meat recipe is left out")
	end)

	it("leaves a fish recipe out when the fishing level is too low", function()
		setFish()
		if fishBase <= 1 then return end   -- the lowest base of the table is reachable at level 1
		openWindow()
		must(RT():SetOption("fishing", true))
		local route = must(RT():ComputeNow(COOKING))
		eq(#recipeSteps(route), 0)
		eq(route.stop, "recipes")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the calls Accord never makes (SPEC-21 §3.1)", function()
	before_boot(client())

	it("fail the test when reached", function()
		raises(function() BuyTrainerService(1) end, "forbidden call")
		raises(function() C_TradeSkillUI.CraftEnchant() end, "forbidden call")
		raises(function() C_SkillInfo.AbandonSkill(197) end, "forbidden call")
	end)

	it("are not reached by reading, observing, computing and best now", function()
		openWindow()
		must(RT():ComputeNow(TAILORING))
		RT():BestNow(TAILORING)
		Mock.tradeskill.own[1].rank = 100
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(5)
		truthy(RT():Get(TAILORING))
	end)
end)

describe("nothing of the route is sent (PRF-06)", function()
	before_boot(client())

	it("sends no message while it reads, observes and computes", function()
		openWindow()
		local sent = #Mock.chat.sent
		must(RT():ComputeNow(TAILORING))
		Mock.tradeskill.own[1].rank = 60
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(3)
		eq(#Mock.chat.sent, sent)
	end)
end)
