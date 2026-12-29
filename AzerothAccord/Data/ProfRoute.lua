-- ProfRoute: the 1-300 route of a crafting profession and "best recipe now" (M17.3; SPEC-21 §6; SPEC-10 Q96). Lua 5.1.
--
-- The route goes from the character's level r to 300 one point at a time. At each point it takes, among the candidate
-- recipes the thresholds allow (orange <= s < grey), the one with the lowest expected cost of that point:
--   chance    Route.CHANCE(s, th): 1 below yellow, then (grey - s) / (grey - yellow), 0 from grey (the linear model of
--             Q96, one line). Expected crafts for a point: 1 / (chance * k), k = the points a craft gives (numSkillUps).
--   Cheapest  (the default) the missing materials of those crafts at Accord's own auction prices (Data/Prices.lua, never
--             another addon); the owned ones (Inventory:Count of M13.4: bags, bank, alts and mail as the options say; the
--             guild bank never) cost nothing and are used up in the order of the route; what a step makes joins them when
--             the step ends, so the later steps use their bolts and bars (#471; the same stock in Fewest, whose
--             "missing" materials and cost it changes the same way); a trainer recipe the character
--             has not learned adds its training cost, spread over the points it can still give (grey - s). A recipe
--             with a missing material that has no price comes after the priced ones, by the fewest crafts.
--   Fewest    the expected crafts, then the fewest different missing materials.
--   Ties      orange before yellow before green, then fewer different materials, then the lowest id (the same on every
--             computer).
-- Consecutive points with the same recipe make a step { from, to, recipe, crafts (rounded up), materials = { { item, n,
-- free } }, missing = { { item, n, price } }, cost (copper), colour at the start, learn (the training cost when the step
-- learns the recipe), estimated, fish = { [item] = { { area, base } } } }. At the maximum of a
-- rank (75, 150, 225) the route inserts a step { train = rank spell, from = to = s, max, level, cost } (ProfData.Ranks);
-- it stops when the next rank is unknown ("rank": a book or a quest) or the character's level is too low ("level"), or
-- when no candidate gives a point ("recipes").
--
-- Candidates (Q96): the learned recipes; with the option `trainer` (on) also the trainer recipes of Classic-DB the
-- window showed (so the client has them: PRF-04) that the character has not learned. Never recipes to buy, loot or get
-- from a quest. A recipe without a grey threshold or without known materials stays out and is counted.
-- Fishing + Cooking (the option `fishing`, Cooking only): only the recipes with a fish (the `fish` table) whose every fish
-- the character can catch at their fishing level (the base of an area <= the level); the fish cost nothing (caught,
-- not bought) and each step says where (the areas, lowest base first).
-- Break down (the shopping list's switch, SPEC-17 §5.3): a missing intermediate is valued at the cost of its materials.
--
--   Route.Plan(input)          the pure engine (tests): input = { rank, maxRank, target, level, criterion, candidates,
--                              owned = { [item] = n }, price = function(item) | { [item] = copper }, ranks }
--   Route:Inputs(line, opts)   the input from the game and the modules, or nil and why
--   Route:ComputeNow(line)     computes at once (tests, /accord debug); Route:Request(line, done) in the background,
--                              a job of the executor (SPEC-28 §8), never in combat; Route:Computing(line)
--   Route:Get(line)            the route held (nil until asked once); a stale one starts a new computation
--   Route:Held(line)           the route held, as it is (the levelling page; the changes are computed by themselves)
--   Route:Current(line)        the step that holds the character's level now, its index and the route
--   Route.Best(list, criterion)  pure; Route:BestNow(line) "best recipe now" from the colours of the open window
--   Route:Options() / :SetOption(key, value)   char.levelling.options: criterion, alts, mail, trainer, fishing
-- Recomputed (after DELAY seconds, gathered) on PROF_SKILLS_CHANGED, PRICES_CHANGED, REAGENTS_CHANGED,
-- PROF_THRESHOLDS_CHANGED and a change of options, for the lines that have a route held: no view needs to be open
-- (PRF-07). On INVENTORY_CHANGED (#470) the changes are gathered until LOOT_DELAY quiet seconds (a whole loot window),
-- then only a route whose owned count of one of its materials moved is computed again: looting anything else costs a
-- count, not a computation. The materials watched are those of the last inputs read. SHOPPING_CHANGED (which follows
-- every inventory change) counts only when it moved the breakdown switch. Nothing of the route is saved or sent (PRF-06).
-- Switch: Core/Features.lua "professions". Bus: PROF_ROUTE_CHANGED(skillLine): "stale" when the inputs changed (once per burst),
-- "done" when a computation ended.
-- A profession the character has not learned gets a preview route (M17.4, SPEC-21 §5): from level 1 with the first
-- rank, with the trainer recipes an alt's window showed; route.preview says so, and Route:Current answers nothing.
local ADDON_NAME, ns = ...
ns = ns or {}
local Route = {}
ns.ProfRoute, ns.modules = Route, ns.modules or {}
ns.modules.ProfRoute = Route

local type, pairs, ipairs, next, tostring, floor, ceil, min, max = type, pairs, ipairs, next, tostring, math.floor, math.ceil, math.min, math.max
local sort = table.sort

Route.TARGET = 300
Route.DELAY = 0.5         -- seconds the input changes are gathered
Route.LOOT_DELAY = 1      -- seconds without an inventory change before the material counts are compared
Route.FISH_AREAS = 3      -- areas shown for a fish
Route.COLOUR_RANK = { orange = 1, yellow = 2, green = 3, grey = 4 }
Route.OPTIONS = { criterion = "cheapest", alts = true, mail = true, trainer = true, fishing = false }
Route.CRITERIA = { cheapest = true, fewest = true }

-- The chance of a point at level s (Q96: the linear model). One line, so the model can change in one place.
function Route.CHANCE(s, th)
	if s < th.orange or s >= th.grey then return 0 end
	if s < th.yellow then return 1 end
	return (th.grey - s) / (th.grey - th.yellow)
end

local state
local function resetState()
	state = { routes = {}, pending = {}, timer = false, running = {}, epoch = ((state and state.epoch) or 0) + 1,
		used = {}, invSeq = 0, invTimer = false, stats = { computed = 0, points = 0, last = nil } }
	Route.state = state
end
resetState()

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function Route.Enabled() return ns.Features ~= nil and ns.Features.On("professions") end

---------------------------------------------------------------------------------------------------------------------
-- The pure engine
---------------------------------------------------------------------------------------------------------------------
local function colourAt(th, s)
	if s < th.yellow then return "orange" end
	if s < th.green then return "yellow" end
	if s < th.grey then return "green" end
	return "grey"
end

local function better(a, b)
	if not b then return true end
	for i = 1, #a do
		if a[i] ~= b[i] then return a[i] < b[i] end
	end
	return false
end

local function priceFn(p)
	if type(p) == "function" then return p end
	local t = type(p) == "table" and p or {}
	return function(item) return t[item] end
end

-- Ends a step: its crafts, materials and cost; what it makes joins `stock` for the later steps (#471).
local function closeStep(step, unitPrice, stock)
	if not step or not step.recipe then return end
	if step.out then stock[step.out] = (stock[step.out] or 0) + step.exact * step.made end
	step.crafts = ceil(step.exact - 1e-9)
	local materials, missing = {}, {}
	for _, r in ipairs(step.reagents) do
		materials[#materials + 1] = { item = r.item, n = step.crafts * r.n, free = step.free[r.item] or nil }
		local miss = step.miss[r.item]
		if miss and miss > 1e-9 then missing[#missing + 1] = { item = r.item, n = ceil(miss - 1e-9), price = unitPrice(r.item) } end
	end
	step.materials, step.missing = materials, missing
	step.cost = floor(step.cost + 0.5)
	step.exact, step.reagents, step.miss, step.out, step.made = nil, nil, nil, nil, nil
end

-- input.candidates = { { id, th = { orange, yellow, green, grey, k }, reagents = { { item, n } }, out (item made), made
-- (how many a craft, 1), learned, cost (copper to learn), level (character level to learn), free = { [item] = true },
-- fish = { [item] = areas }, estimated } }.
-- Returns { steps, from, to, stop, stopRank, crafts, cost, unpriced = { [item] = true }, estimated (steps) }.
-- `yield`: called after each point (the executor's; nil: in one go).
function Route.Plan(input, yield)
	local rank, cap = input.rank or 1, input.maxRank or input.rank or 1
	local target = input.target or Route.TARGET
	local fewest = input.criterion == "fewest"
	local unitPrice = priceFn(input.price)
	local stock = {}
	for item, n in pairs(input.owned or {}) do stock[item] = n end
	local ranks = {}
	for _, r in ipairs(input.ranks or {}) do ranks[#ranks + 1] = r end
	sort(ranks, function(a, b) return a.max < b.max end)
	local candidates = input.candidates or {}
	local trained, unpriced = {}, {}
	local out = { steps = {}, from = rank, to = rank, crafts = 0, cost = 0, unpriced = unpriced, estimated = 0 }
	local s, step = rank, nil

	local function evaluate(c, s)
		local p = Route.CHANCE(s, c.th)
		if p <= 0 then return nil end
		local e = 1 / (p * (c.th.k or 1))
		local cost, priced, kinds = 0, true, 0
		for _, r in ipairs(c.reagents) do
			if not (c.free and c.free[r.item]) then
				local miss = e * r.n - (stock[r.item] or 0)
				if miss > 1e-9 then
					kinds = kinds + 1
					local price = unitPrice(r.item)
					if price then cost = cost + miss * price else priced = false end
				end
			end
		end
		if not c.learned and not trained[c.id] then cost = cost + (c.cost or 0) / max(1, c.th.grey - s) end
		local colour = Route.COLOUR_RANK[colourAt(c.th, s)]
		if fewest then return { e, kinds, colour, #c.reagents, c.id }, e end
		return { priced and 0 or 1, priced and cost or e, colour, e, #c.reagents, c.id }, e
	end

	-- the best recipe of a point at level s with the stock as it is: the candidate and its expected crafts
	local function pick(s)
		local best, bestKey, bestE
		for _, c in ipairs(candidates) do
			if c.th.orange <= s and (c.learned or not (input.level and c.level and input.level < c.level)) then
				local key, e = evaluate(c, s)
				if key and better(key, bestKey) then best, bestKey, bestE = c, key, e end
			end
		end
		return best, bestE
	end

	while s < target do
		if s >= cap then
			local nextRank
			for _, r in ipairs(ranks) do
				if r.max > cap then nextRank = r break end
			end
			if not nextRank then out.stop = "rank" break end
			if input.level and nextRank.level and input.level < nextRank.level then
				out.stop, out.stopRank = "level", nextRank
				break
			end
			closeStep(step, unitPrice, stock)
			step = nil
			out.steps[#out.steps + 1] = { train = nextRank.spell, from = s, to = s, max = nextRank.max, level = nextRank.level,
				cost = nextRank.cost or 0 }
			out.cost = out.cost + (nextRank.cost or 0)
			cap = nextRank.max
		else
			local best, bestE = pick(s)
			if step and not (best and step.recipe == best.id) then
				-- the step ends here: choose again with what it made (#471)
				closeStep(step, unitPrice, stock)
				step = nil
				best, bestE = pick(s)
			end
			if not best then out.stop = "recipes" break end
			if not step then
				step = { from = s, to = s, recipe = best.id, colour = colourAt(best.th, s), exact = 0, cost = 0,
					reagents = best.reagents, out = best.out, made = best.made or 1, miss = {}, free = best.free or {},
					fish = best.fish,
					estimated = (best.th.estimated and (best.th.estimated.yellow or best.th.estimated.green
						or best.th.estimated.orange)) or false }
				out.steps[#out.steps + 1] = step
				if step.estimated then out.estimated = out.estimated + 1 end
			end
			if not best.learned and not trained[best.id] then
				trained[best.id] = true
				step.learn = best.cost or 0
				step.cost = step.cost + (best.cost or 0)
			end
			for _, r in ipairs(best.reagents) do
				if not step.free[r.item] then
					local need = bestE * r.n
					local have = stock[r.item] or 0
					local use = min(have, need)
					stock[r.item] = have - use
					local miss = need - use
					if miss > 1e-9 then
						step.miss[r.item] = (step.miss[r.item] or 0) + miss
						local price = unitPrice(r.item)
						if price then step.cost = step.cost + miss * price else unpriced[r.item] = true end
					end
				end
			end
			step.exact = step.exact + bestE
			s = s + 1
			step.to = s
			if yield then yield() end
		end
	end
	closeStep(step, unitPrice, stock)
	out.to = s
	for _, st in ipairs(out.steps) do
		if st.recipe then
			out.crafts = out.crafts + st.crafts
			out.cost = out.cost + st.cost
		end
	end
	return out
end

-- The step that holds level `rank`: the first rank step at or above it, or the first recipe step that ends above it.
function Route.CurrentStep(route, rank)
	if type(route) ~= "table" or type(route.steps) ~= "table" then return nil end
	for i, st in ipairs(route.steps) do
		if (st.recipe == nil and st.from >= rank) or (st.recipe and st.to > rank) then return st, i end
	end
	return nil
end

-- "Best recipe now" (SPEC-21 §6.5): list = { { id, difficulty (0..3), possible, value (copper of the materials of one
-- craft at prices), e (expected crafts a point) } }. The recipes that still give points and can be crafted now, by
-- colour, then by crafts possible, then by the criterion, then the lowest id.
function Route.Best(list, criterion)
	local best, bestKey
	for _, r in ipairs(list or {}) do
		if type(r.difficulty) == "number" and r.difficulty < 3 and (r.possible or 0) > 0 then
			local third = criterion == "fewest" and (r.e or 1) or (r.value or 0)
			local key = { r.difficulty, -(r.possible or 0), third, r.id }
			if better(key, bestKey) then best, bestKey = r, key end
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- Options (char.levelling.options)
---------------------------------------------------------------------------------------------------------------------
local function optionsTable(create)
	local char = ns.Config and ns.Config.db.char
	if not char then return nil end
	if type(char.levelling) ~= "table" then
		if not create then return nil end
		char.levelling = {}
	end
	if type(char.levelling.options) ~= "table" then
		if not create then return nil end
		char.levelling.options = {}
	end
	return char.levelling.options
end

function Route:Options()
	local held, out = optionsTable(false) or {}, {}
	for k, v in pairs(Route.OPTIONS) do
		local h = held[k]
		if type(h) == type(v) and (k ~= "criterion" or Route.CRITERIA[h]) then out[k] = h else out[k] = v end
	end
	local shop = ns.Shopping and ns.Shopping:Options()
	out.breakdown = shop and shop.breakdown == true or false
	return out
end

function Route:SetOption(key, value)
	local default = Route.OPTIONS[key]
	if default == nil or type(value) ~= type(default) then return false, "option" end
	if key == "criterion" and not Route.CRITERIA[value] then return false, "option" end
	local t = optionsTable(true)
	if not t then return false, "config" end
	t[key] = value
	self:Changed(nil, true)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The inputs, from the game and the modules
---------------------------------------------------------------------------------------------------------------------
local function fishAreas(item, skill)
	local PD = ns.ProfData
	local rows = PD and PD.Find("fish", item, "item") or {}
	local areas = {}
	for _, row in ipairs(rows) do
		local base = PD.FishingBase(row[1])
		if base and skill and skill >= base then areas[#areas + 1] = { area = row[1], base = base } end
	end
	sort(areas, function(a, b) if a.base ~= b.base then return a.base < b.base end return a.area < b.area end)
	while #areas > Route.FISH_AREAS do areas[#areas] = nil end
	return areas, #rows > 0
end

local function makePrice(line, breakdown)
	local P, R = ns.Prices, ns.Reagents
	local makers = breakdown and R and R:Makers() or nil
	local memo = {}
	local function price(item, depth, seen)
		if memo[item] ~= nil then return memo[item] or nil end
		local value
		if makers and depth < ((ns.Shopping and ns.Shopping.DEPTH) or 4) and not seen[item] then
			local maker = R:MakerOf(item, line, makers)
			local e = maker and R:Get(maker)
			if e then
				seen[item] = true
				local sum = 0
				for _, slot in ipairs(e.r) do
					local p = price(slot[1], depth + 1, seen)
					if not p then sum = nil break end
					sum = sum + p * slot[2]
				end
				seen[item] = nil
				if sum then value = sum / (e.made or 1) end
			end
		end
		if not value then value = P and P:Get(item) or nil end
		if depth == 0 then memo[item] = value or false end
		return value
	end
	return function(item) return price(item, 0, {}) end
end

function Route:Inputs(line, opts)
	if not Route.Enabled() then return nil, "off" end
	local PS, T, R = ns.ProfSkills, ns.SkillThresholds, ns.Reagents
	if ns.ProfSkills.Kind(line) ~= "craft" then return nil, "kind" end
	local skill = PS:Get(line)
	local preview = not skill
	if preview then skill = { rank = 1, maxRank = 75 } end
	opts = opts or self:Options()
	local fishing = opts.fishing and line == PS.COOKING
	local fishSkill = fishing and PS:Get(PS.FISHING)
	if fishing and not fishSkill then return nil, "fishing" end
	local PD = ns.ProfData
	local ids, isLearned = {}, {}
	-- a preview: nothing is learned (a list held from a dropped profession does not count)
	for _, id in ipairs(not preview and T:Learned(line) or {}) do ids[#ids + 1] = id isLearned[id] = true end
	if opts.trainer then
		for _, id in ipairs(T:Seen(line)) do
			local tr = not isLearned[id] and PD.TrainerRecipe(id)
			if tr and tr.skill == line then ids[#ids + 1] = id end
		end
	end
	local candidates, items, left = {}, {}, { thresholds = {}, reagents = {}, fish = 0 }
	local seen = {}
	for _, id in ipairs(ids) do
		local th = T:Get(id, line)
		local e = R and R:Get(id)
		if not th then
			left.thresholds[#left.thresholds + 1] = id
		elseif not e then
			left.reagents[#left.reagents + 1] = id
		else
			local c = { id = id, th = th, reagents = {}, learned = isLearned[id] or false, out = e.out, made = e.made or 1 }
			for _, slot in ipairs(e.r) do c.reagents[#c.reagents + 1] = { item = slot[1], n = slot[2] } end
			if not c.learned then
				local tr = PD.TrainerRecipe(id)
				c.cost, c.level = tr.cost, tr.level
			end
			local keep = true
			if fishing then
				c.free, c.fish = {}, {}
				local any = false
				for _, r in ipairs(c.reagents) do
					local areas, isFish = fishAreas(r.item, fishSkill.rank)
					if isFish then
						any = true
						if #areas == 0 then keep = false break end
						c.free[r.item], c.fish[r.item] = true, areas
					end
				end
				if not any then keep = false end
				if not keep then left.fish = left.fish + 1 end
			end
			if keep then
				candidates[#candidates + 1] = c
				for _, r in ipairs(c.reagents) do
					-- the materials whose owned count the route reads (a caught fish is free: never counted)
					if not seen[r.item] and not (c.free and c.free[r.item]) then
						seen[r.item] = true
						items[#items + 1] = r.item
					end
				end
			end
		end
	end
	sort(candidates, function(a, b) return a.id < b.id end)
	local owned = {}
	local Inv = ns.Inventory
	if Inv and #items > 0 then
		for item, count in pairs(Inv:CountMany(items, { alts = opts.alts, mail = opts.mail, guildBank = false })) do
			owned[item] = count.owned
		end
	end
	local ranks = {}
	for _, r in ipairs(PD.Ranks(line) or {}) do
		ranks[#ranks + 1] = { max = r.max, level = r.level, cost = r.cost, spell = r.spell }
	end
	return { line = line, rank = skill.rank, maxRank = skill.maxRank, target = Route.TARGET,
		level = compat().Player.Level(), criterion = opts.criterion, candidates = candidates, owned = owned,
		items = items, alts = opts.alts, mail = opts.mail, breakdown = opts.breakdown == true,
		price = makePrice(line, opts.breakdown), ranks = ranks, left = left, fishing = fishing or nil,
		preview = preview or nil }
end

---------------------------------------------------------------------------------------------------------------------
-- Computing and holding
---------------------------------------------------------------------------------------------------------------------
-- The materials of the inputs of `line` and the counts they were read with: what an inventory change is compared with.
local function remember(line, input)
	local counts = {}
	for _, item in ipairs(input.items) do counts[item] = input.owned[item] or 0 end
	state.used[line] = { counts = counts, alts = input.alts, mail = input.mail, breakdown = input.breakdown }
end

local function finish(line, input, route, done)
	route.line, route.left, route.fishing, route.preview = line, input.left, input.fishing, input.preview
	route.at, route.stale = compat().ServerTime(), false
	state.routes[line] = route
	state.stats.computed = state.stats.computed + 1
	state.stats.points = state.stats.points + (route.to - route.from)
	state.stats.last = ("skill line %d: %d-%d, %d step(s), %d candidate(s)"):format(line, route.from, route.to,
		#route.steps, #input.candidates)
	emit("PROF_ROUTE_CHANGED", line, "done")
	if done then done(route) end
	return route
end

-- True while a computation of `line` waits or runs. A job that an error ended (the executor told it) leaves its
-- coroutine dead.
function Route:Computing(line)
	local job = state.running[line]
	if job and job.co and coroutine.status(job.co) == "dead" then
		state.running[line] = nil
		state.stats.last = ("skill line %d: an error"):format(line)
	end
	return state.running[line] ~= nil
end

function Route:ComputeNow(line, opts)
	local input, why = self:Inputs(line, opts)
	if not input then return nil, why end
	state.running[line] = nil
	remember(line, input)
	return finish(line, input, Route.Plan(input))
end

-- Computes in the background, as a job of the executor: never in combat. `done(route)` when it ends. Returns true, or
-- false and why ("off", "paused", "dropped").
function Route:Request(line, done)
	if not Route.Enabled() then return false, "off" end
	local job = {}
	state.running[line] = job
	local how = ns.Executor:Run("check", "profession route", function(yield)
		job.co = coroutine.running()
		if state.running[line] ~= job then return end   -- a newer request or a reset dropped it
		local input = Route:Inputs(line)
		if not input then
			state.running[line] = nil
			return
		end
		remember(line, input)
		local route = Route.Plan(input, yield)
		if state.running[line] ~= job then return end
		state.running[line] = nil
		finish(line, input, route, done)
	end, { key = "route." .. tostring(line), instance = true, onDrop = function() state.running[line] = nil end })
	if how == "paused" or how == "dropped" then
		state.running[line] = nil
		return false, how
	end
	return true
end

-- The route held for a line (nil until something asked once). A stale one is still answered, and a new computation
-- starts in the background (not ahead of the one Changed gathers: a page that redraws meanwhile would compute twice).
function Route:Get(line)
	if not Route.Enabled() then return nil end
	local route = state.routes[line]
	if (not route or route.stale) and not state.pending[line] and not self:Computing(line) then self:Request(line) end
	return state.routes[line]   -- a small one ends in the call
end

-- The route held for a line, as it is: nothing is computed.
function Route:Held(line)
	if not Route.Enabled() then return nil end
	return state.routes[line]
end

-- The current step: the one that holds the character's level now (from ProfSkills, so a skill-up moves it at once,
-- even before the route is computed again), its index and the route.
function Route:Current(line)
	local route = self:Get(line)
	local skill = ns.ProfSkills and ns.ProfSkills:Get(line)
	if not (route and skill) then return nil end
	local st, i = Route.CurrentStep(route, skill.rank)
	return st, i, route
end

-- The inputs changed: the routes held go stale and are computed again DELAY seconds later (the changes gathered).
-- Only the first change of a burst is told ("stale"): the materials of a whole profession come one by one, and each one
-- redrew the tracker. `tell`: told in any case (an option the player just changed is on screen).
function Route:Changed(line, tell)
	if not Route.Enabled() then return end
	for l, route in pairs(state.routes) do
		if line == nil or l == line then
			local first = not route.stale
			route.stale = true
			state.pending[l] = true
			if first or tell then emit("PROF_ROUTE_CHANGED", l, "stale") end
		end
	end
	if state.timer or next(state.pending) == nil then return end
	state.timer = true
	local epoch = state.epoch
	local function run()
		if epoch ~= state.epoch then return end
		state.timer = false
		local lines = {}
		for l in pairs(state.pending) do lines[#lines + 1] = l end
		state.pending = {}
		sort(lines)
		for _, l in ipairs(lines) do Route:Request(l) end
	end
	if not compat().After(Route.DELAY, run) then run() end
end

-- Whether the owned count of a watched material differs from the one the inputs were read with.
local function moved(used)
	local Inv = ns.Inventory
	if not Inv then return false end
	local items = {}
	for item in pairs(used.counts) do items[#items + 1] = item end
	if #items == 0 then return false end
	local now = Inv:CountMany(items, { alts = used.alts, mail = used.mail, guildBank = false })
	for item, n in pairs(used.counts) do
		if (now[item] and now[item].owned or 0) ~= n then return true end
	end
	return false
end

-- The inventory changed (#470): after LOOT_DELAY quiet seconds, the routes whose materials moved are computed again.
function Route:InventoryChanged()
	if not Route.Enabled() or next(state.used) == nil then return end
	state.invSeq = state.invSeq + 1
	if state.invTimer then return end
	state.invTimer = true
	local epoch = state.epoch
	local function wait()
		local seq = state.invSeq
		local function look()
			if epoch ~= state.epoch then return end
			if seq ~= state.invSeq then return wait() end   -- more came meanwhile: wait again
			state.invTimer = false
			local lines = {}
			for l, used in pairs(state.used) do
				if moved(used) then lines[#lines + 1] = l end
			end
			sort(lines)
			for _, l in ipairs(lines) do Route:Changed(l) end
		end
		if not compat().After(Route.LOOT_DELAY, look) then look() end
	end
	wait()
end

-- The shopping list changed (it also says so after every inventory change): a route reads only its breakdown switch.
function Route:ShoppingChanged()
	local on = self:Options().breakdown
	for line, used in pairs(state.used) do
		if used.breakdown ~= on then self:Changed(line) end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Best recipe now (SPEC-21 §6.5)
---------------------------------------------------------------------------------------------------------------------
-- From the open window of the own profession `line`: { recipe, difficulty, colour, possible } or nil and why ("off",
-- "closed", "others", "none").
function Route:BestNow(line)
	if not Route.Enabled() then return nil, "off" end
	local C = compat()
	local base = C.TradeSkill.BaseProfessionInfo()
	if type(base) ~= "table" or base.professionID ~= line then return nil, "closed" end
	if C.TradeSkill.IsOthersWindow() then return nil, "others" end
	local opts = self:Options()
	local price = makePrice(line, false)
	local list = {}
	for _, id in ipairs(ns.SkillThresholds:Learned(line)) do
		local info = C.TradeSkill.RecipeInfo(id)
		local d = info and info.relativeDifficulty
		if type(d) == "number" and d < 3 then
			local possible = C.TradeSkill.CraftableCount(id) or 0
			if possible > 0 then
				local e = ns.Reagents and ns.Reagents:Get(id)
				local value = 0
				for _, slot in ipairs(e and e.r or {}) do value = value + (price(slot[1]) or 0) * slot[2] end
				local th = ns.SkillThresholds:Get(id, line)
				local skill = ns.ProfSkills:Get(line)
				local p = th and skill and Route.CHANCE(skill.rank, th) or 0
				list[#list + 1] = { id = id, difficulty = d, possible = possible, value = value,
					e = p > 0 and 1 / (p * th.k) or 1 / (1 - d / 3) }
			end
		end
	end
	local best = Route.Best(list, opts.criterion)
	if not best then return nil, "none" end
	return { recipe = best.id, difficulty = best.difficulty, colour = ns.SkillThresholds.COLOURS[best.difficulty],
		possible = best.possible }
end

function Route:Reset() resetState() end

-- Counts only (SPEC-09 §6).
function Route:DebugLines()
	local held = 0
	for _ in pairs(state.routes) do held = held + 1 end
	return { ("ProfRoute: %d route(s) held, %d computed, %d point(s); last: %s"):format(held, state.stats.computed,
		state.stats.points, state.stats.last or "none") }
end

if ns.addon then
	ns.addon.ProfRoute = Route
	if ns.Bus then
		ns.Bus:On("PROF_SKILLS_CHANGED", function(line) Route:Changed(line) end)
		ns.Bus:On("PROF_THRESHOLDS_CHANGED", function(line) Route:Changed(line) end)
		ns.Bus:On("INVENTORY_CHANGED", function() Route:InventoryChanged() end)
		for _, event in ipairs({ "PRICES_CHANGED", "REAGENTS_CHANGED" }) do
			ns.Bus:On(event, function() Route:Changed() end)
		end
		ns.Bus:On("SHOPPING_CHANGED", function() Route:ShoppingChanged() end)   -- the breakdown switch is its own
		ns.Bus:On("DEMO_CHANGED", function() Route:Reset() end)   -- no route of one world is shown in the other
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Route.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("ProfRoute", function() return Route:DebugLines() end)
			end
		end)
	end
end
