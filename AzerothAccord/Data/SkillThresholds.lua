-- SkillThresholds: the four thresholds of every recipe (orange, yellow, green, grey), from the client, the tables and the
-- colours seen in the open window (M17.3; SPEC-21 §4.2; SPEC-10 Q88, R35). Lua 5.1.
--
--   grey     the client: maxTrivialLevel of GetRecipeInfo, seen with the window open (verified on Forever)
--   orange   the client (a required level in GetRecipeInfo, then the guild's recipe catalogue, which holds the levels the
--            clients gave), then Classic-DB (ProfData.Orange: the trainer's required skill, else the recipe item's);
--            unknown: 1, marked estimated (the cautious side: yellow comes early, so more crafts are expected, never fewer)
--   yellow   the colours seen: orange at level r says yellow > r; yellow at r says yellow <= r and green > r; green at r
--            says green <= r. Until the limits fix it, estimated as orange + floor((grey - orange) / 4), inside them
--   green    the rule of the CMaNGOS core: floor((yellow + grey) / 2), inside the limits seen
-- An observation that contradicts the limits held (a new client build, or a change of the game) clears them for that
-- recipe and is kept alone.
--
-- Config.db.account.prof.obs[recipe] = { l = skill line, grey, o = orange from the client, k = numSkillUps (when > 1),
--     yLo, yHi, gLo, gHi = the limits seen, build }   per account, on this computer only (PRF-06, Q95): never sent
-- Config.db.char.levelling.learned[skill line] = { recipe ids learned by this character } (sorted), from the window
--
--   SkillThresholds:Observe(read)    RecipeScan:Run gives every read of an own window (RecipeScan:Read, with `info`)
--   SkillThresholds.Narrow(e, d, r)  the limits of an entry after colour d (0 orange .. 3 grey) at level r (pure)
--   SkillThresholds.Compute(e, orange, source)   the thresholds of an entry (pure)
--   SkillThresholds:Get(recipe, line) -> { orange, yellow, green, grey, k, source, estimated = { orange, yellow, green } }
--       or nil and "grey" (the client never gave its grey threshold: the recipe stays out of the route)
--   SkillThresholds:Learned(line) -> sorted ids; :IsLearned(line, recipe); :Seen(line) -> the ids seen in its window
--   SkillThresholds.Colour(th, s) -> "red" (s < orange), "orange", "yellow", "green", "grey"
-- NEW_RECIPE_LEARNED adds the recipe to the learned list of its profession (when the window showed it once).
-- Switch: Core/Features.lua "professions" (off: nothing is observed). Bus: PROF_THRESHOLDS_CHANGED(skillLine) when the
-- thresholds or the learned recipes of a profession changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local T = {}
ns.SkillThresholds, ns.modules = T, ns.modules or {}
ns.modules.SkillThresholds = T

local type, pairs, ipairs, floor, min, max = type, pairs, ipairs, math.floor, math.min, math.max
local sort = table.sort

T.MAX_LEVEL = 1000
T.COLOURS = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "grey" }

local state
local function resetState()
	state = { reads = 0, changed = 0, resets = 0 }
	T.state = state
end
resetState()

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function level(v) return type(v) == "number" and v == floor(v) and v >= 0 and v <= T.MAX_LEVEL and v or nil end

function T.Enabled() return ns.Features ~= nil and ns.Features.On("professions") end

local function obs(create)
	local account = ns.Config and ns.Config.db.account
	if not account then return nil end
	if type(account.prof) ~= "table" then
		if not create then return nil end
		account.prof = {}
	end
	if type(account.prof.obs) ~= "table" then
		if not create then return nil end
		account.prof.obs = {}
	end
	return account.prof.obs
end

local function learnedTable(create)
	local char = ns.Config and ns.Config.db.char
	if not char then return nil end
	if type(char.levelling) ~= "table" then
		if not create then return nil end
		char.levelling = {}
	end
	if type(char.levelling.learned) ~= "table" then
		if not create then return nil end
		char.levelling.learned = {}
	end
	return char.levelling.learned
end

---------------------------------------------------------------------------------------------------------------------
-- The rules (pure)
---------------------------------------------------------------------------------------------------------------------
local function contradicts(e)
	return (e.yLo and e.yHi and e.yLo > e.yHi) or (e.gLo and e.gHi and e.gLo > e.gHi)
		or (e.yLo and e.gHi and e.yLo > e.gHi) or false
end

local function apply(e, d, r)
	if d == 0 then
		e.yLo = max(e.yLo or 0, r + 1)
	elseif d == 1 then
		e.yHi = min(e.yHi or T.MAX_LEVEL, r)
		e.gLo = max(e.gLo or 0, r + 1)
	elseif d == 2 then
		e.gHi = min(e.gHi or T.MAX_LEVEL, r)
		e.yHi = min(e.yHi or T.MAX_LEVEL, r)
	end
end

-- Narrows the limits of entry `e` after the colour `d` (relativeDifficulty: 0 orange, 1 yellow, 2 green, 3 grey) at
-- level `r`. Returns true when a contradiction cleared the limits first.
function T.Narrow(e, d, r)
	if type(e) ~= "table" or not level(r) or (d ~= 0 and d ~= 1 and d ~= 2) then return false end
	local saved = { e.yLo, e.yHi, e.gLo, e.gHi }
	apply(e, d, r)
	if not contradicts(e) then return false end
	e.yLo, e.yHi, e.gLo, e.gHi = nil, nil, nil, nil
	apply(e, d, r)
	if saved[1] == nil and saved[2] == nil and saved[3] == nil and saved[4] == nil then return false end
	return true
end

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- The thresholds of entry `e` (needs e.grey) with the orange threshold `orange` (nil: unknown) from `source`.
function T.Compute(e, orange, source)
	local grey = type(e) == "table" and level(e.grey)
	if not grey then return nil, "grey" end
	local est = { orange = false, yellow = false, green = false }
	orange = level(orange)
	if not orange then orange, source, est.orange = 1, "estimated", true end
	if orange > grey then orange = grey end
	local lo, hi = max(orange, e.yLo or orange), min(grey, e.yHi or grey)
	if lo > hi then lo = hi end
	local yellow = lo
	if lo ~= hi then
		yellow = clamp(orange + floor((grey - orange) / 4), lo, hi)
		est.yellow = true
	end
	lo, hi = max(yellow, e.gLo or yellow), min(grey, e.gHi or grey)
	if lo > hi then lo = hi end
	local green = lo
	if lo ~= hi then
		green = clamp(floor((yellow + grey) / 2), lo, hi)
		est.green = true
	end
	return { orange = orange, yellow = yellow, green = green, grey = grey, k = (type(e.k) == "number" and e.k >= 1) and e.k or 1,
		source = source, estimated = est }
end

function T.Colour(th, s)
	if type(th) ~= "table" or type(s) ~= "number" then return nil end
	if s < th.orange then return "red" end
	if s < th.yellow then return "orange" end
	if s < th.green then return "yellow" end
	if s < th.grey then return "green" end
	return "grey"
end

---------------------------------------------------------------------------------------------------------------------
-- Observing the open window
---------------------------------------------------------------------------------------------------------------------
local function same(a, b)
	for _, k in ipairs({ "l", "grey", "o", "k", "yLo", "yHi", "gLo", "gHi" }) do
		if a[k] ~= b[k] then return false end
	end
	return true
end

local function copy(e)
	local out = {}
	for k, v in pairs(e) do out[k] = v end
	return out
end

local function sorted(list)
	local seen, out = {}, {}
	for _, id in ipairs(list) do
		if type(id) == "number" and not seen[id] then seen[id] = true out[#out + 1] = id end
	end
	sort(out)
	return out
end

local function sameList(a, b)
	if type(a) ~= "table" or #a ~= #b then return false end
	for i, v in ipairs(a) do if b[i] ~= v then return false end end
	return true
end

-- `read` is RecipeScan:Read()'s table. Returns how many recipes changed. `yield` (a job of the executor): called between
-- two recipes; what changed is kept at the end, all at once.
function T:Observe(read, yield)
	if not T.Enabled() or type(read) ~= "table" or type(read.info) ~= "table" then return 0 end
	local line, r = read.skillLine, level(read.rank)
	local o = obs(true)
	if not (o and line) then return 0 end
	local build = compat().BuildInfo().build
	local requiredLevel = compat().TradeSkill.RequiredLevel
	local changed, news, resets = 0, {}, 0
	for id, info in pairs(read.info) do
		if yield then yield() end
		if type(id) == "number" and type(info) == "table" then
			local held = o[id]
			local e = type(held) == "table" and copy(held) or {}
			e.l = line
			e.grey = level(info.maxTrivialLevel) or e.grey
			e.o = level(requiredLevel and requiredLevel(info)) or e.o
			local k = info.numSkillUps
			e.k = (type(k) == "number" and k > 1 and k == floor(k) and k <= 10) and k or nil
			if r and type(info.relativeDifficulty) == "number" then
				if T.Narrow(e, info.relativeDifficulty, r) then resets = resets + 1 end
			end
			if not (type(held) == "table" and same(held, e)) then
				e.build = build
				news[id] = e
				changed = changed + 1
			end
		end
	end
	if yield then   -- the table may be another one after a stop
		o = obs(true)
		if not o then return 0 end
	end
	for id, e in pairs(news) do o[id] = e end
	state.resets = state.resets + resets
	local learned = learnedTable(true)
	local ids = read.ids or {}
	if read.filtered then
		local union = {}
		for _, id in ipairs(learned[line] or {}) do union[#union + 1] = id end
		for _, id in ipairs(ids) do union[#union + 1] = id end
		ids = union
	end
	ids = sorted(ids)
	local learnedChanged = not sameList(learned[line], ids)
	learned[line] = ids
	state.reads = state.reads + 1
	state.changed = state.changed + changed
	if changed > 0 or learnedChanged then emit("PROF_THRESHOLDS_CHANGED", line) end
	return changed
end

-- NEW_RECIPE_LEARNED(recipeID): the recipe joins the learned list of the profession whose window showed it.
function T:OnLearned(recipe)
	if not T.Enabled() then return false end
	local o = obs(false)
	local e = o and o[recipe]
	local line = type(e) == "table" and e.l
	if not line then return false end
	local learned = learnedTable(true)
	local list = learned[line] or {}
	for _, id in ipairs(list) do if id == recipe then return false end end
	list[#list + 1] = recipe
	learned[line] = sorted(list)
	emit("PROF_THRESHOLDS_CHANGED", line)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function catalogueLevel(recipe, line)
	local RC = ns.RecipeCatalogue
	local cat = RC and line and RC:Get(line)
	return cat and cat.levels and level(cat.levels[recipe]) or nil
end

function T:Get(recipe, line)
	if not T.Enabled() then return nil, "off" end
	local o = obs(false)
	local e = o and o[recipe]
	if type(e) ~= "table" then return nil, "grey" end
	line = line or e.l
	local orange, source = level(e.o), "client"
	if not orange then orange = catalogueLevel(recipe, line) end
	if not orange and ns.ProfData then
		orange, source = ns.ProfData.Orange(recipe)
	end
	return T.Compute(e, orange, source)
end

function T:Learned(line)
	local learned = learnedTable(false)
	local list = learned and learned[line]
	local out = {}
	for _, id in ipairs(type(list) == "table" and list or {}) do out[#out + 1] = id end
	return out
end

function T:IsLearned(line, recipe)
	for _, id in ipairs(self:Learned(line)) do if id == recipe then return true end end
	return false
end

-- The recipes of a profession the window showed (learned or not), sorted.
function T:Seen(line)
	local out = {}
	for id, e in pairs(obs(false) or {}) do
		if type(e) == "table" and e.l == line then out[#out + 1] = id end
	end
	sort(out)
	return out
end

function T:Reset() resetState() end

-- Counts only (SPEC-09 §6).
function T:DebugLines()
	local held, fixed, lines = 0, 0, {}
	for _, e in pairs(obs(false) or {}) do
		if type(e) == "table" then
			held = held + 1
			if e.yLo and e.yHi and e.yLo == e.yHi then fixed = fixed + 1 end
			if e.l then lines[e.l] = (lines[e.l] or 0) + 1 end
		end
	end
	local parts = {}
	for line, n in pairs(lines) do parts[#parts + 1] = ("%d: %d"):format(line, n) end
	sort(parts)
	return { ("SkillThresholds: %d recipe(s) seen, %d with the yellow threshold fixed, %d reset(s), %d read(s); %s"):format(
		held, fixed, state.resets, state.reads, #parts > 0 and table.concat(parts, ", ") or "none") }
end

if ns.addon then
	ns.addon.SkillThresholds = T
	ns.EmbedEvents(T)
	pcall(T.RegisterEvent, T, "NEW_RECIPE_LEARNED", function(_, recipe) T:OnLearned(recipe) end)
	if ns.OnEnable then
		ns.OnEnable(function()
			if T.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("SkillThresholds", function() return T:DebugLines() end)
			end
		end)
	end
end
