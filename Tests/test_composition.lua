-- The rule of *Fill line-up* (SPEC-14 §7.4), kept since M32.7b for *Fill by role* of the guild events (SPEC-30 §5, EVT-35): Composition.PlanFill
-- alone, as a plain function. The line-up of the old page Events (the record C: of `raidev`), its places and its write into the game calendar left
-- with M32.7b; the page that uses the rule is in Tests/test_events_lineup.lua, the target composition and the counts in Tests/test_season.lua.
-- Every name here is invented.
local function P() return AzerothAccord.Composition end

local function guids(plan, where)
	local out = {}
	for _, p in ipairs(plan.places) do
		if not where or p.where == where then out[#out + 1] = p.guid end
	end
	return table.concat(out, ",")
end

describe("filling by role, the rule alone", function()
	before_boot(function(M) M.features = { season = true } end)

	it("fills each role of the target first, then the free places, then the bench", function()
		local list = { { guid = "tank1", role = "tank", sure = true }, { guid = "heal1", role = "healer", sure = true },
			{ guid = "mel1", role = "melee", sure = true }, { guid = "mel2", role = "melee", sure = true }, { guid = "rng1", role = "ranged", sure = true } }
		local plan = P().PlanFill(list, { tank = 1, healer = 0, melee = 1, ranged = 1 }, { raid = 0, bench = 0 }, 10)
		eq(plan.raid, 5) eq(plan.bench, 0) eq(plan.left, 0)
		eq(guids(plan), "tank1,mel1,rng1,heal1,mel2", "the roles of the target first, then the others in their order")
		plan = P().PlanFill(list, { tank = 1, healer = 7, melee = 1, ranged = 1 }, { raid = 0, bench = 0 }, 10)
		eq(plan.raid, 4) eq(plan.bench, 1) eq(plan.left, 0)
		eq(guids(plan, "raid"), "tank1,heal1,mel1,rng1") eq(guids(plan, "bench"), "mel2", "the places held for the healers leave no free one: the surplus is on the bench")
	end)

	it("keeps the places already there, and counts them", function()
		local count = { raid = 9, bench = 1 }
		local plan = P().PlanFill({ { guid = "a", role = "tank", sure = true }, { guid = "b", role = "melee", sure = true } }, { tank = 1 }, count, 10)
		eq(guids(plan, "raid"), "a") eq(guids(plan, "bench"), "b") eq(count.raid, 10) eq(count.bench, 2)
	end)

	it("leaves somebody without a role while the raid has places for the roles, and whoever is not sure", function()
		local plan = P().PlanFill({ { guid = "t", role = "tank", sure = true }, { guid = "x", sure = true }, { guid = "m", role = "melee", sure = false } },
			{ tank = 1, healer = 9, melee = 0, ranged = 0 }, { raid = 0, bench = 0 }, 10)
		eq(plan.raid, 1) eq(plan.bench, 0) eq(plan.left, 2) eq(guids(plan), "t")
	end)

	it("puts nobody on a bench that is full", function()
		local list = {}
		for i = 1, 3 do list[i] = { guid = "g" .. i, role = "ranged", sure = true } end
		local plan = P().PlanFill(list, {}, { raid = 10, bench = P().LINEUP_MAX - 1 }, 10)
		eq(plan.bench, 1) eq(plan.left, 2)
	end)
end)
