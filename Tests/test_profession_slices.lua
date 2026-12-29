-- The profession window read in slices (SPEC-28 SYN-53): in the owner's report of 2026-12-13 a scan of the open window
-- took up to 90.8 ms in one frame (12 scans, 8 visible freezes in five minutes of crafting) and a batch of materials up to
-- 49.6 ms. Here a profession of 400 recipes is read with a clock that moves at every call to the game.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Scan() return AzerothAccord.RecipeScan end
local function E() return AzerothAccord.Executor end

local ME = "Player-1-0000A001"
local LEATHER, MINING = 165, 186
local COUNT, FIRST, CLOTH = 400, 900000, 991001
local DAY = 86400

local function setup(M)
	M.features = { econ = true, professions = true, personal = true }
	M.tradeskill.skillLines = true
	M.tradeskill.AddAllRecipeIDs()
	local recipes, thresholds, schematics = {}, {}, {}
	for i = 1, COUNT do
		local id = FIRST + i
		recipes[i] = id
		thresholds[id] = { 1, 40, 60, 80 }
		schematics[id] = M.tradeskill.Schematic(CLOTH, 1, { CLOTH + i, 2 })
	end
	M.tradeskill.own = { { name = "Leatherworking", skillLine = LEATHER, rank = 50, maxRank = 75, recipes = recipes },
		{ name = "Mining", skillLine = MINING, rank = 40, maxRank = 75, recipes = { 2575, 2580 } } }
	M.tradeskill.thresholds, M.tradeskill.schematics = thresholds, schematics
	M.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "WARRIOR", online = true } } }
end

-- The game's clock with the work in it: the calls that cost move it by `cost` ms each, and a look at it by almost nothing (Jobs of
-- azeroth-lib does not trust a clock that stands still).
local function workClock(cost)
	local real, t, undo = debugprofilestop, 0, {}
	debugprofilestop = function() t = t + 1e-4 return t end
	for _, name in ipairs({ "GetRecipeInfo", "GetRecipeSchematic", "GetRecipeCooldown" }) do
		local f = C_TradeSkillUI[name]
		if f then
			C_TradeSkillUI[name] = function(...) t = t + cost return f(...) end
			undo[#undo + 1] = function() C_TradeSkillUI[name] = f end
		end
	end
	return function()
		debugprofilestop = real
		for _, f in ipairs(undo) do f() end
	end
end

local function show(index)
	Mock.tradeskill.open = index
	Mock.Fire("TRADE_SKILL_SHOW")
end

-- Opens the window and stops in the middle of its scan.
local function half()
	show(1)
	local n = 0
	while Scan().state.stats.scans == 0 and n < 100 do Mock.Advance(0.1) n = n + 1 end
	Mock.Advance(0.1)
	truthy(E():Count() > 0, "the scan has stopped on its way")
	isNil(Scan().state.read, "not read to its end")
end

local function record(line) return S():Get("recipes", ME .. ":" .. (line or LEATHER)) end

describe("a profession window read in slices", function()
	before_boot(setup)

	it("no step takes much more than the cap, and everything is read", function()
		Mock.Advance(30)
		E():Reset()
		local restore = workClock(0.1)
		show(1)
		Mock.Advance(60)
		restore()
		local by = E():Stats().byLabel
		for _, label in ipairs({ "recipe scan", "recipe materials" }) do
			local s = by[label]
			notNil(s, label)
			T.log(("  %s: %d job(s), %d steps, %.1f ms in all, worst step %.2f ms"):format(label, s.jobs, s.steps, s.total, s.worst))
			truthy(s.total >= COUNT * 0.1 - 0.01, label .. " is long: " .. s.total)
			truthy(s.worst <= E().CAP + 0.5, ("%s: worst step %.2f ms"):format(label, s.worst))
		end
		eq(E():Count(), 0)
		eq(record().n, COUNT)
		eq(#A().SkillThresholds:Learned(LEATHER), COUNT)
		eq(A().SkillThresholds.state.changed, COUNT, "the colours of every recipe")
		for _, i in ipairs({ 1, COUNT / 2, COUNT }) do notNil(A().Reagents:Get(FIRST + i), "materials of recipe " .. i) end
		eq(#Mock.errors, 0)
	end)

	it("a window closed on the way is not published, and the next opening is read whole", function()
		Mock.Advance(30)
		local restore = workClock(0.1)
		half()
		Mock.tradeskill.open = nil
		Mock.Fire("TRADE_SKILL_CLOSE")
		Mock.Advance(5)
		isNil(record())
		eq(Scan().state.last, "skipped: closed")
		show(1)
		Mock.Advance(30)
		restore()
		eq(record().n, COUNT)
	end)

	it("another profession opened on the way: the two are never mixed, the new one is read", function()
		Mock.Advance(30)
		local restore = workClock(0.1)
		half()
		show(2)
		Mock.Advance(30)
		restore()
		isNil(record(), "the first was not read to its end")
		eq(record(MINING).n, 2)
	end)

	it("a skill-up on the way: read again, so the colours are those of the level they are kept with", function()
		Mock.Advance(30)
		local restore = workClock(0.1)
		half()
		Mock.tradeskill.own[1].rank = 60   -- the next colour begins here
		Mock.Advance(30)
		restore()
		eq(record().rank, 60)
		eq(record().n, COUNT)
		eq(Scan().state.stats.scans, 2)
		for i = 1, COUNT do
			local th = A().SkillThresholds:Get(FIRST + i, LEATHER)
			truthy(th.green > 40 and th.green <= 60, "recipe " .. i .. ": green from " .. th.green)
		end
	end)

	it("a change of guild on the way: nothing of the read goes to the new one", function()
		Mock.Advance(30)
		local restore = workClock(0.1)
		half()
		A().Bus:Emit("GUILD_CHANGED", "Realm/Other")
		Mock.Advance(10)
		restore()
		isNil(record())
		eq(Scan().state.stats.published, 0)
	end)

	it("a window closed while the cooldowns are read makes no recipe ready", function()
		Mock.Advance(30)
		local id, left, calls = FIRST + COUNT, 2 * DAY, 0
		C_TradeSkillUI.GetRecipeCooldown = function(spell)
			calls = calls + 1
			return Mock.tradeskill.open and spell == id and left or 0   -- a closed window says that all is ready
		end
		show(1)
		Mock.Advance(30)
		local function held()
			local part = A().Characters:Part(ME, "cooldowns")
			return part and part.list[1]
		end
		eq(held().s, id)
		local ends = held().e
		calls = 0
		local restore = workClock(0.1)
		Mock.Fire("TRADE_SKILL_LIST_UPDATE")
		local n = 0
		while calls == 0 and n < 400 do Mock.Advance(0.1) n = n + 1 end
		truthy(calls > 0 and calls < COUNT, "in the middle of the cooldowns: " .. calls)
		Mock.tradeskill.open = nil
		Mock.Advance(10)
		restore()
		truthy(calls < COUNT, "the rest is not asked")
		eq(held().e, ends, "still running")
	end)

	it("in a fight the scan waits, then reads", function()
		Mock.Advance(30)
		show(1)
		Mock.world.inCombat = true
		Mock.Advance(10)
		isNil(record())
		Mock.world.inCombat = false
		Mock.Advance(10)
		eq(record().n, COUNT)
	end)
end)

describe("the route of a profession while its materials arrive", function()
	before_boot(setup)

	it("says \"stale\" once for a burst, and an option the player changes always", function()
		local R, said = A().ProfRoute, {}
		Mock.Advance(30)
		show(1)
		Mock.Advance(60)
		notNil(R:Get(LEATHER))
		Mock.Advance(20)
		falsy(R:Held(LEATHER).stale)
		A().Bus:On("PROF_ROUTE_CHANGED", function(_, what) said[#said + 1] = what end)
		for i = 1, 50 do A().Bus:Emit("REAGENTS_CHANGED", FIRST + i) end
		deepEq(said, { "stale" })
		R:SetOption("trainer", false)
		deepEq(said, { "stale", "stale" })
		Mock.Advance(20)
		eq(said[#said], "done")
		falsy(R:Held(LEATHER).stale)
	end)
end)
