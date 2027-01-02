-- The profession tracker and Create (M17.5; SPEC-21 §7.2, §7.3, §12; SPEC-10 Q97, R37): the tracker moves to the next
-- step at the next skill level (criterion of M17.5); Create crafts from the click, and when the game refuses (the call
-- missing, an error, ADDON_ACTION_BLOCKED or _FORBIDDEN, during the call or just after it) it never errors and selects
-- the recipe instead (criterion of M17.5), then says Select for that client build; Shift crafts one; nothing in combat;
-- the place is remembered; the tracker shows with no window of Accord ever opened; only for an own crafting profession;
-- Keep the tracker visible; Missing to the shopping list; the demo never reaches the game; the switch off.
local function A() return AzerothAccord end
local function T() return AzerothAccord.ProfTracker end
local function RT() return AzerothAccord.ProfRoute end
local function must(v, note) truthy(v, note) return v end

local ME = "Player-1-0000A001"
local TAILORING, MINING, ENCHANTING = 197, 186, 333
local R1, R2, R3, R4 = 990001, 990002, 990003, 990004
local E1 = 990101
local CLOTH, BOLT, DYE, SILK, DUST = 991001, 991002, 991003, 991004, 991005

local function setup(features, extra)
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
		for id, name in pairs({ [CLOTH] = "Test Cloth", [DYE] = "Test Dye", [SILK] = "Test Silk", [BOLT] = "Test Bolt",
			[DUST] = "Test Dust" }) do
			M.items.info[id] = { name = name }
			M.items.cached[id] = true
		end
		for id, name in pairs({ [R1] = "Plain Vest", [R2] = "Dyed Vest", [R3] = "Silk Vest", [R4] = "Grand Vest",
			[E1] = "Enchant Bracer" }) do
			M.spells.known[id] = { name = name, icon = 1 }
		end
		M.containers.Set(0, { { CLOTH, 20 }, { DYE, 2 } })
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "WARRIOR", online = true } } }
		if extra then extra(M) end
	end
end

local function openWindow(index)
	Mock.tradeskill.open = index or 1
	Mock.Fire("TRADE_SKILL_SHOW")
	Mock.Advance(4)   -- the scan, the materials, then the route: a chunk every frame, 0.1 s each here
end

local function closeWindow()
	Mock.tradeskill.open = nil
	Mock.Fire("TRADE_SKILL_CLOSE")
	Mock.Advance(1)
end

local function ready()
	Mock.Advance(2)
	openWindow(1)
	local d = must(T().data, "the tracker drew")
	must(d.recipe, "a recipe step")
	return T().frame, d
end

local function setMode(mode)
	Mock.tradeskill.craftMode = mode
	Mock.tradeskill.InstallCraft()
end

---------------------------------------------------------------------------------------------------------------------
describe("the tracker follows the profession window", function()
	before_boot(setup())

	it("shows at TRADE_SKILL_SHOW with no window of Accord opened, hides at TRADE_SKILL_CLOSE", function()
		Mock.Advance(2)
		falsy(A().Window:IsShown())
		openWindow(1)
		truthy(T():IsShown())
		eq(T():Line(), TAILORING)
		falsy(A().Window:IsShown(), "PRF-07: no Accord window needed")
		local f = T().frame
		eq(f.title:GetText(), "Tailoring")
		matches(f.level:GetText(), "^1 / 75")
		eq(f.recipe:GetText(), "Plain Vest")
		closeWindow()
		falsy(T():IsShown())
		eq(#Mock.errors, 0)
	end)

	it("only for an own crafting profession: not a gathering skill, not somebody else's window", function()
		Mock.Advance(2)
		openWindow(2)
		falsy(T():IsShown(), "Mining has no crafting route")
		closeWindow()
		Mock.tradeskill.linked = true
		openWindow(1)
		falsy(T():IsShown(), "a profession link from the chat")
		eq(#Mock.errors, 0)
	end)

	it("the current step, its materials as owned/needed with the bags apart, possible now, the next step", function()
		local f, d = ready()
		local route = must(RT():Held(TAILORING))
		eq(d.index, 1)
		eq(d.recipe, route.steps[1].recipe)
		truthy(d.craftsLeft >= 1 and d.craftsLeft <= route.steps[1].crafts)
		eq(d.possible, C_TradeSkillUI.GetCraftableCount(d.recipe))
		eq(#d.materials, 1)
		local m = d.materials[1]
		eq(m.item, CLOTH)
		eq(m.need, 2 * d.craftsLeft)
		eq(m.bags, 20)
		eq(m.owned, A().Inventory:Count(CLOTH, { alts = true, mail = true }).owned)
		matches(said(f.rows[1].count), "^bags 20 · %d+ / %d+$")
		matches(f.possible:GetText(), "^Possible now: %d+$")
		if route.steps[2] then truthy(d.nextStep, "the next step") matches(f.nextStep:GetText(), "^Next: ") end
		eq(#Mock.errors, 0)
	end)

	it("moves to the next step at the next skill level (the criterion of M17.5)", function()
		local f, d = ready()
		local route = must(RT():Held(TAILORING))
		local first, second = route.steps[1], must(route.steps[2], "a second step")
		eq(d.index, 1)
		Mock.tradeskill.own[1].rank = first.to
		Mock.Fire("SKILL_LINES_CHANGED")
		local now = must(T().Describe(TAILORING))
		eq(now.index, 2, "the step after, by itself, before the route is computed again")
		eq(now.step, second)
		Mock.Advance(3)
		-- the route computed again from the new level: the tracker draws the step that holds it
		local drawn = must(T().data)
		truthy(drawn.step.from >= first.to and (drawn.step.recipe == nil or drawn.step.to > first.to),
			"not the step that ended")
		if not drawn.recipe then
			eq(drawn.state, "train", "the rank to learn at 75")
			matches(said(f.message), "^Train ")
			falsy(f.create:IsEnabled(), "nothing to craft")
		end
		if drawn.recipe then
			eq(f.recipe:GetText(), (A().LevellingView.RecipeName(drawn.recipe)))
		end
		matches(f.level:GetText(), "^" .. first.to .. " / 75")
		eq(#Mock.errors, 0)
	end)

	it("draws in the three themes with one filled button at most", function()
		local f = ready()
		for _, id in ipairs(A().Theme.ORDER) do
			A().Theme.Apply(id)
			Mock.Advance(1)
			truthy(f:IsVisible(), id)
			eq(f.create.kind, "filled")
			eq(f.add.kind, "text")
			eq(f.open.kind, "text")
			eq(f.create:GetHeight(), A().Widgets.HEIGHT.dense)
		end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("from one recipe to the next", function()
	before_boot(setup(nil, function(M) M.tradeskill.own[1].maxRank = 150 M.tradeskill.own[1].rank = 20 end))

	it("a skill-up past the step's end shows the next recipe and its materials", function()
		Mock.Advance(2)
		for _, id in ipairs({ R1, R2, R3, R4 }) do A().Reagents:Ensure(id) end   -- every recipe's materials read once
		openWindow(1)
		local f = must(T().frame)
		RT():ComputeNow(TAILORING)
		T():Refresh()
		local d = must(T().data)
		must(d.recipe, "the current step is a recipe: " .. tostring(d.state))
		local route = must(RT():Held(TAILORING))
		local i = d.index
		local step, after = route.steps[i], route.steps[i + 1]
		must(after and after.recipe, "a recipe step after the current one")
		Mock.tradeskill.own[1].rank = step.to
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(3)
		local drawn = must(T().data)
		truthy(drawn.recipe and drawn.step.from >= step.to, "the next recipe step")
		eq(f.recipe:GetText(), (A().LevellingView.RecipeName(drawn.recipe)))
		local e = A().Reagents:Get(drawn.recipe)
		eq(#drawn.materials, #e.r)
		eq(drawn.materials[1].need, e.r[1][2] * drawn.craftsLeft)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Create (SPEC-21 §7.3)", function()
	before_boot(setup())

	it("crafts from the click: the crafts left in the step that the bags allow", function()
		local f, d = ready()
		eq(f.create:GetLabel(), "Create")
		truthy(f.create:IsEnabled())
		f.create:Click()
		eq(#Mock.tradeskill.crafts, 1)
		eq(Mock.tradeskill.crafts[1].recipe, d.recipe)
		eq(Mock.tradeskill.crafts[1].n, math.min(d.craftsLeft, d.possible))
		eq(#Mock.tradeskill.selected, 0)
		isNil(A().Config.db.account.prof.craftBlocked)
		eq(#Mock.errors, 0)
	end)

	it("Shift crafts one (Q97)", function()
		local f = ready()
		Mock.world.shift = true
		f.create:Click()
		Mock.world.shift = false
		eq(Mock.tradeskill.crafts[1].n, 1)
		eq(#Mock.errors, 0)
	end)

	for _, mode in ipairs({ "missing", "error", "blocked", "forbidden" }) do
		it("never errors when the game refuses (" .. mode .. "): it selects the recipe, then says Select", function()
			setMode(mode)
			local f, d = ready()
			f.create:Click()
			Mock.Advance(1)
			eq(#Mock.errors, 0, "no Lua error")
			eq(#Mock.tradeskill.crafts, 0)
			deepEq(Mock.tradeskill.selected, { d.recipe }, "the fallback selects the recipe in the game's window")
			eq(A().Config.db.account.prof.craftBlocked, A().Compat.BuildInfo().build)
			eq(f.create:GetLabel(), "Select")
			truthy(f.create:IsEnabled())
			-- for this build Create no longer tries to craft
			setMode("ok")
			f.create:Click()
			eq(#Mock.tradeskill.crafts, 0)
			eq(#Mock.tradeskill.selected, 2)
			eq(#Mock.errors, 0)
		end)
	end

	it("a block that comes just after the call still falls back to selecting", function()
		setMode("late")
		local f, d = ready()
		f.create:Click()
		eq(#Mock.tradeskill.selected, 0)
		Mock.Advance(1)
		deepEq(Mock.tradeskill.selected, { d.recipe })
		eq(f.create:GetLabel(), "Select")
		eq(#Mock.errors, 0)
	end)

	it("not from code: without a click the game blocks the call, and the recipe is selected", function()
		local _, d = ready()
		local ok, what = T():Create(false)
		truthy(ok)
		eq(what, "select")
		eq(#Mock.tradeskill.crafts, 0)
		deepEq(Mock.tradeskill.selected, { d.recipe })
		eq(#Mock.errors, 0)
	end)

	it("a new client build tries to craft again", function()
		local f = ready()
		A().Config.db.account.prof.craftBlocked = "older"
		T():Refresh()
		eq(f.create:GetLabel(), "Create")
		f.create:Click()
		eq(#Mock.tradeskill.crafts, 1)
		eq(#Mock.errors, 0)
	end)

	it("nothing to craft from the bags: it selects", function()
		Mock.containers.Set(0, { { DYE, 2 } })
		Mock.containers.Changed()
		local f, d = ready()
		eq(d.possible, 0)
		eq(f.create:GetLabel(), "Select")
		f.create:Click()
		eq(#Mock.tradeskill.crafts, 0)
		deepEq(Mock.tradeskill.selected, { d.recipe })
		isNil(A().Config.db.account.prof.craftBlocked, "not a refusal of the game")
		eq(#Mock.errors, 0)
	end)

	it("waits for a cast in progress", function()
		local f = ready()
		Mock.world.casting = "Plain Vest"
		f.create:Click()
		Mock.world.casting = nil
		eq(#Mock.tradeskill.crafts, 0)
		eq(#Mock.tradeskill.selected, 0)
		matches(said(f.status), "^Wait for the craft")
		eq(#Mock.errors, 0)
	end)

	it("off in combat; a window opened in a fight shows the tracker after it", function()
		local f = ready()
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
		falsy(f.create:IsEnabled(), "Create is off in combat")
		local ok, why = T():Create(false)
		falsy(ok)
		eq(why, "combat")
		eq(#Mock.tradeskill.crafts, 0)
		eq(#Mock.tradeskill.selected, 0)
		-- the header does not move the tracker in combat
		Mock.RunScript(f.header, "OnDragStart")
		falsy(f.moving)
		closeWindow()
		falsy(T():IsShown())
		openWindow(1)
		falsy(T():IsShown(), "never appears in combat")
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(1)
		truthy(T():IsShown(), "shown after the fight")
		truthy(f.create:IsEnabled())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Enchanting selects (it wants a target)", function()
	before_boot(setup(nil, function(M)
		M.tradeskill.own = { { name = "Enchanting", skillLine = ENCHANTING, rank = 1, maxRank = 75, recipes = { E1 },
			levels = { [E1] = 1 } } }
		M.tradeskill.thresholds = { [E1] = { 1, 40, 60, 80 } }
		M.tradeskill.schematics = { [E1] = M.tradeskill.Schematic(nil, 1, { DUST, 1 }) }
		M.containers.Set(0, { { DUST, 20 } })
	end))

	it("Select, never CraftRecipe", function()
		local f, d = ready()
		truthy(d.enchanting)
		eq(f.create:GetLabel(), "Select")
		f.create:Click()
		eq(#Mock.tradeskill.crafts, 0)
		deepEq(Mock.tradeskill.selected, { E1 })
		isNil(A().Config.db.account.prof.craftBlocked)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the tracker's place and its buttons", function()
	before_boot(setup())

	it("remembers its place per account, across a /reload", function()
		local f = ready()
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 140, -90)
		Mock.RunScript(f.header, "OnDragStart")
		truthy(f.moving)
		Mock.RunScript(f.header, "OnDragStop")
		-- the client chooses the anchor of a frame that was dragged (G8 of the facts of the kit): the place counts, not the anchor
		near(f:GetLeft(), 140, 0.01) near(f:GetTop(), UIParent:GetHeight() - 90, 0.01)
		local t = A().Config.db.account.prof.tracker
		truthy(type(t.point) == "string" and type(t.x) == "number" and type(t.y) == "number")
		Mock.Reload()
		Mock.Advance(2)
		openWindow(1)
		truthy(T():IsShown())
		near(T().frame:GetLeft(), 140, 0.01) near(T().frame:GetTop(), UIParent:GetHeight() - 90, 0.01)
		local point, _, rel, x, y = T().frame:GetPoint(1)
		eq(point, t.point)
		eq(rel, t.relPoint)
		eq(x, t.x)
		eq(y, t.y)
		eq(#Mock.errors, 0)
	end)

	it("a place off the screen goes back on it", function()
		local T0 = T()
		isNil(T0.OnScreen({ point = "CENTER", x = 5000, y = 0 }, 1920, 1080))
		notNil(T0.OnScreen({ point = "CENTER", x = 300, y = -200 }, 1920, 1080))
		local f = ready()
		A().Config.db.account.prof.tracker = { point = "CENTER", relPoint = "CENTER", x = 9000, y = 0 }
		Mock.Fire("DISPLAY_SIZE_CHANGED")
		local _, _, _, x = f:GetPoint(1)
		truthy(x ~= 9000, "placed again inside the screen")
		eq(#Mock.errors, 0)
	end)

	it("Keep the tracker visible: it stays when the window closes, and Create waits for the window", function()
		local f = ready()
		T():SetKeep(true)
		closeWindow()
		truthy(T():IsShown())
		falsy(f.create:IsEnabled())
		local ok, why = T():Create(false)
		falsy(ok)
		eq(why, "closed")
		T():SetKeep(false)
		falsy(T():IsShown())
		eq(#Mock.errors, 0)
	end)

	it("the close button hides it until the next window", function()
		local f = ready()
		f.close:Click()
		falsy(T():IsShown())
		closeWindow()
		openWindow(1)
		truthy(T():IsShown())
		eq(#Mock.errors, 0)
	end)

	it("the cross keeps it closed while the window fires again; the pin shows its state (#364)", function()
		local f = ready()
		truthy(f.close:GetFrameLevel() > f.header:GetFrameLevel(), "the cross is above the dragging header")
		truthy(f.pin:GetFrameLevel() > f.header:GetFrameLevel(), "the pin is above the dragging header")
		f.close:Click()
		falsy(T():IsShown())
		Mock.Fire("TRADE_SKILL_SHOW")   -- the game fires it again with the window still open
		Mock.Advance(3)
		falsy(T():IsShown(), "still closed")
		closeWindow()
		openWindow(1)
		truthy(T():IsShown(), "the next window shows it")
		falsy(f.pin.on:IsShown())
		f.pin:Click()
		truthy(T():Keep())
		truthy(f.pin.on:IsShown(), "the pin on has its disc")
		f.pin:Click()
		falsy(f.pin.on:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("nothing leaves the tracker: the buttons one under the other, long lines wrap (#364)", function()
		local f = ready()
		local room = T().WIDTH - 2 * T().PAD + 8
		truthy(f.add:GetWidth() <= room, "Missing to the shopping list fits")
		truthy(f.open:GetWidth() <= room, "Open in Accord fits")
		local _, _, _, _, addY = f.add:GetPoint(1)
		local _, _, _, _, openY = f.open:GetPoint(1)
		truthy(openY < addY, "Open in Accord is under Missing")
		truthy(f.recipe:CanWordWrap(), "the recipe wraps")
		truthy(f.crafts:CanWordWrap(), "the crafts line wraps")
		truthy(f.nextStep:CanWordWrap(), "the next step wraps")
		near(f.crafts:GetWidth(), T().WIDTH - 2 * T().PAD, 1e-6)
		eq(#Mock.errors, 0)
	end)

	it("the lock fixes the place: no drag while locked, remembered per account (#419)", function()
		local f = ready()
		falsy(T():Locked(), "unlocked at first")
		truthy(f.lock:GetFrameLevel() > f.header:GetFrameLevel(), "the lock is above the dragging header")
		falsy(f.lock.on:IsShown())
		Mock.RunScript(f.header, "OnDragStart")
		truthy(f.moving, "unlocked: the header drags")
		Mock.RunScript(f.header, "OnDragStop")
		f.lock:Click()
		truthy(T():Locked())
		truthy(f.lock.on:IsShown(), "the lock on has its disc")
		eq(A().Config.db.account.prof.tracker.locked, true, "kept per account")
		Mock.RunScript(f.header, "OnDragStart")
		falsy(f.moving, "locked: no drag")
		falsy(T():Keep(), "the pin is apart")
		f.lock:Click()
		falsy(T():Locked())
		falsy(f.lock.on:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("Missing to the shopping list puts the step's recipe there with the crafts left", function()
		local f, d = ready()
		f.add:Click()
		local found
		for _, e in ipairs(A().Shopping:List()) do if e.recipe == d.recipe then found = e end end
		must(found, "the recipe is listed")
		eq(found.n, d.craftsLeft)
		eq(#Mock.chat.sent, 0, "nothing is sent")
		eq(#Mock.errors, 0)
	end)

	it("Open in Accord opens the levelling page on this profession", function()
		local f = ready()
		f.open:Click()
		Mock.Advance(2)
		eq(A().Shell.selected, "levelling")
		eq(A().LevellingView:Line(), TAILORING)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the demo and the switch", function()
	before_boot(setup({ econ = true, professions = true, community = true }))

	it("in the demo Create never reaches the game", function()
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		truthy(T():Show(165), "the invented Leatherworking 87")
		Mock.Advance(2)
		local f = T().frame
		falsy(f.create:IsEnabled())
		local ok, why = T():Create(false)
		falsy(ok)
		eq(why, "demo")
		eq(#Mock.tradeskill.crafts, 0)
		eq(#Mock.tradeskill.selected, 0)
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		falsy(T():IsShown(), "the demo's tracker does not stay in the real world")
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch professions off", function()
	before_boot(setup({ econ = true, professions = false }))

	it("no tracker", function()
		Mock.Advance(2)
		openWindow(1)
		falsy(T():IsShown())
		falsy(T():Show(TAILORING))
		eq(#Mock.errors, 0)
	end)
end)
