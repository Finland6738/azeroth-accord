-- ProfTracker: the small movable tracker beside the game's profession window, and its Create button (M17.5; SPEC-21
-- §7.2, §7.3; SPEC-10 Q97, R37; ui-style §9: a compact M3 card, Material Symbols icons). Lua 5.1.
--
-- Shown at TRADE_SKILL_SHOW for a crafting profession of the character's own (not a link, the guild's view or an NPC:
-- Compat.TradeSkill.IsOthersWindow), hidden at TRADE_SKILL_CLOSE unless "Keep the tracker visible" (the pin) is on; it
-- needs no window of Accord (PRF-07). It never appears in combat: a window opened in a fight shows it after the fight;
-- one already on screen stays, cannot be moved, and its Create is off.
-- Content: the profession and "87 / 150"; the current step of the route (Data/ProfRoute.lua: Route:Current follows the
-- live level, so a skill-up moves it to the next step at once) with its recipe in the colour it has, "Craft ≈ 6 more"
-- and a ThinBar to the end of the step; its materials for those crafts as owned/needed (Inventory:Count of M13.4, the
-- options of the levelling page) with the bags apart (a craft takes only from there); "Possible now: 4"
-- (GetCraftableCount); the best recipe now when it is another one (§6.5); the next step.
-- Buttons: Create (filled, the only one), Missing to the shopping list and Open in Accord (text, one under the other;
-- the icon alone with the label in the tooltip when a translation is wider than the tracker). Long lines wrap (#364).
-- The cross hides it until the profession window closes (TRADE_SKILL_SHOW fired again does not bring it back); the pin
-- (Keep the tracker visible) shows its state with a tonal disc; both sit above the dragging header (#364).
-- Create (§7.3), only from the click (a hardware event), out of combat, with the window open on this profession and no
-- cast in progress: C_TradeSkillUI.CraftRecipe(recipe, n), n = min(crafts left in the step, possible now), Shift: 1.
-- When the call is missing, fails or the game blocks it (ADDON_ACTION_BLOCKED / _FORBIDDEN naming Accord, during the call
-- or just after it) it selects the recipe in the game's window instead (C_TradeSkillUI.OpenRecipe), and from then on,
-- for that client build (account.prof.craftBlocked), the button says Select. Enchanting (it wants a target) and a recipe
-- that cannot be crafted now always select. Never a Lua error, never a frame of the game touched, nothing crafted by
-- itself. Nothing is sent (PRF-06).
-- Lock (owner, 2026-12-02, #419): a lock beside the pin fixes the place; while locked the header does not drag. The pin
-- keeps its meaning (Keep the tracker visible).
-- Place: account.prof.tracker = { point, relPoint, x, y, keep, locked }; the first time beside the game's window (read only),
-- dragged by its header, kept inside the screen (clamped, and placed again when the screen or the UI scale changes).
--   Tracker.Describe(line) -> the data drawn (plain, tested offline)   Tracker.CraftsLeft(step, rank, th)
--   Tracker.Mode(d) -> "craft" | "select", why                         Tracker:Create(shift) -> ok, what, n
--   Tracker:Show(line), :Hide(), :Dismiss(), :IsShown(), :Refresh(), :SetKeep(on), :Keep(), :AddMissing(), :OpenPage()
-- Only with the switch "professions" (which needs "econ").
local ADDON_NAME, ns = ...
ns = ns or {}
local Tracker = {}
ns.ProfTracker, ns.modules = Tracker, ns.modules or {}
ns.modules.ProfTracker = Tracker

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, max, min, ceil, floor = type, ipairs, pairs, tostring, math.max, math.min, math.ceil, math.floor

Tracker.WIDTH = 300
Tracker.PAD = 12
Tracker.HEADER = 40
Tracker.ROW = 22
Tracker.MATS_MAX = 6          -- material rows shown (the rest in one line)
Tracker.GAP = 8
Tracker.BLOCK_WINDOW = 3      -- seconds after a Create in which a late ADDON_ACTION_BLOCKED still counts
Tracker.REFRESH_DELAY = 0.2   -- the game's craft and bag events come in bursts

local state
local function resetState()
	state = { line = nil, combat = false, pendingShow = nil, dismissed = false, calling = nil, blocked = false,
		last = nil, status = nil, statusToken = nil, timer = false,
		stats = { shown = 0, crafted = 0, selected = 0, blocked = 0, refused = 0 } }
	Tracker.state = state
end
resetState()

local function C() return ns.Compat end
local function R() return ns.ProfRoute end
local function PS() return ns.ProfSkills end
local function LV() return ns.LevellingView end

function Tracker.Enabled() return R() ~= nil and R().Enabled() end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() == true end
local function inCombat() return state.combat or C().InCombat() end

-- account.prof.tracker
local function saved(create)
	local account = ns.Config and ns.Config.db.account
	if not account then return nil end
	if type(account.prof) ~= "table" then
		if not create then return nil end
		account.prof = {}
	end
	if type(account.prof.tracker) ~= "table" then
		if not create then return nil end
		account.prof.tracker = {}
	end
	return account.prof.tracker
end

local function build() return C().BuildInfo().build end

function Tracker.CraftBlocked()
	local account = ns.Config and ns.Config.db.account
	local prof = account and account.prof
	return type(prof) == "table" and prof.craftBlocked ~= nil and prof.craftBlocked == build()
end

local function markBlocked()
	local account = ns.Config and ns.Config.db.account
	if not account or demo() then return end
	if type(account.prof) ~= "table" then account.prof = {} end
	account.prof.craftBlocked = build()
	state.stats.blocked = state.stats.blocked + 1
end

---------------------------------------------------------------------------------------------------------------------
-- The data (plain, tested offline)
---------------------------------------------------------------------------------------------------------------------
-- The expected crafts from level `rank` to the end of `step`: the chance of each point (Route.CHANCE, Q96) with the
-- step's thresholds `th`; without them the step's crafts in proportion. At least 1 while the step is not done.
function Tracker.CraftsLeft(step, rank, th)
	if type(step) ~= "table" or not step.recipe then return 0 end
	local from = max(step.from, rank or step.from)
	if from >= step.to then return 0 end
	local total, ok = 0, type(th) == "table" and type(th.grey) == "number"
	if ok then
		local k = th.k or 1
		for s = from, step.to - 1 do
			local p = R().CHANCE(s, th)
			if p <= 0 then ok = false break end
			total = total + 1 / (p * k)
		end
	end
	if not ok then
		local span = max(1, step.to - step.from)
		total = (step.crafts or 0) * (step.to - from) / span
	end
	return max(1, ceil(total - 1e-9))
end

-- true when the game's window is open on this own profession.
local function windowOn(line)
	local base = C().TradeSkill.BaseProfessionInfo()
	return type(base) == "table" and base.professionID == line and not C().TradeSkill.IsOthersWindow()
end
Tracker.WindowOn = windowOn

local function itemName(item) return ns.Wishlist and ns.Wishlist.ItemName(item) or tostring(item) end

-- What the tracker shows for `line`: { line, name, rank, maxRank, rankName, state ("step", "train", "computing",
-- "done", "none"), step, index, recipe, recipeName, icon, colour, estimated, craftsLeft, fraction, materials = { { item,
-- name, need, owned, bags, missing } }, more (rows left out), possible, best = { recipe, name, colour, possible },
-- nextStep = { text }, window (open on this profession), enchanting }, or nil when the line is not an own crafting
-- profession.
function Tracker.Describe(line)
	if not (Tracker.Enabled() and line) then return nil end
	local skill = PS():Get(line)
	if not skill or PS().Kind(line) ~= "craft" then return nil end
	local d = { line = line, name = LV().ProfessionName(line), rank = skill.rank, maxRank = skill.maxRank,
		rankName = LV().RankName(skill.maxRank), window = windowOn(line), materials = {}, more = 0,
		enchanting = line == PS().ENCHANTING }
	local step, index, route = R():Current(line)
	d.route = route
	if not route then
		d.state = R():Held(line) == nil and "computing" or "none"
		return d
	end
	if not step then
		d.state = skill.rank >= R().TARGET and "done" or "none"
		d.stop = route.stop
		return d
	end
	d.step, d.index = step, index
	if not step.recipe then
		d.state = "train"
		d.trainText = L["LVL_TRAIN"]:format(LV().RankName(step.max))
		d.level = step.level
	else
		d.state = "step"
		d.recipe = step.recipe
		local wanted = {}
		d.recipeName, d.icon = LV().RecipeName(step.recipe, wanted)
		if ns.Recipes then ns.Recipes.AskIcons(wanted) end
		local th = ns.SkillThresholds and ns.SkillThresholds:Get(step.recipe, line)
		d.colour = th and ns.SkillThresholds.Colour(th, skill.rank) or step.colour
		if d.colour == "red" then d.colour = step.colour end
		d.estimated = step.estimated
		d.craftsLeft = Tracker.CraftsLeft(step, skill.rank, th)
		d.fraction = (skill.rank - step.from) / max(1, step.to - step.from)
		d.possible = C().TradeSkill.CraftableCount(step.recipe) or 0
		local info = d.window and C().TradeSkill.RecipeInfo(step.recipe)
		if info and info.isEnchantingRecipe then d.enchanting = true end
		-- the materials of the crafts left (the recipe's own reagents: what Create takes from the bags)
		local e = ns.Reagents and ns.Reagents:Get(step.recipe)
		local opts = R():Options()
		local items = {}
		for _, slot in ipairs(e and e.r or {}) do items[#items + 1] = slot[1] end
		local counts = ns.Inventory and ns.Inventory:CountMany(items, { alts = opts.alts, mail = opts.mail }) or {}
		for i, slot in ipairs(e and e.r or {}) do
			if i > Tracker.MATS_MAX then d.more = d.more + 1 else
				local c = counts[slot[1]] or { owned = 0, bags = 0 }
				local need = slot[2] * d.craftsLeft
				d.materials[#d.materials + 1] = { item = slot[1], name = itemName(slot[1]), need = need, owned = c.owned or 0,
					bags = c.bags or 0, missing = max(0, need - (c.owned or 0)) }
			end
		end
	end
	-- the best recipe now, when it is not the step's (§6.5)
	if d.window then
		local best = R():BestNow(line)
		if best and best.recipe ~= d.recipe then
			d.best = { recipe = best.recipe, name = (LV().RecipeName(best.recipe)), colour = best.colour, possible = best.possible }
		end
	end
	local nextStep = route.steps[index + 1]
	if nextStep then
		if nextStep.recipe then
			d.nextStep = { text = L["TRK_NEXT"]:format(L["LVL_RANGE"]:format(nextStep.from, nextStep.to),
				(LV().RecipeName(nextStep.recipe))) }
		else
			d.nextStep = { text = L["TRK_NEXT_TRAIN"]:format(nextStep.from, LV().RankName(nextStep.max)) }
		end
	end
	return d
end

-- What a click on Create does now: "craft" or "select", or nil and why ("none", "combat", "closed", "demo").
function Tracker.Mode(d)
	if not (d and d.recipe) then return nil, "none" end
	if demo() then return nil, "demo" end
	if inCombat() then return nil, "combat" end
	if not d.window then return nil, "closed" end
	if d.enchanting then return "select", "target" end
	if Tracker.CraftBlocked() then return "select", "blocked" end
	if (d.possible or 0) < 1 then return "select", "materials" end
	return "craft"
end

---------------------------------------------------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------------------------------------------------
local function setStatus(text, token)
	state.status, state.statusToken = text, token
end

local function selectRecipe(recipe)
	local st = C().TradeSkill.SelectRecipe(recipe)
	if st == C().AVAILABLE then
		state.stats.selected = state.stats.selected + 1
		setStatus(L["TRK_SELECTED"], "text-2")
		return true
	end
	setStatus(L["TRK_SELECT_FAILED"], "warn")
	return false
end

-- The click on Create. Returns true and "craft" (and the crafts asked) or "select", or false and why.
function Tracker:Create(shift)
	local d = Tracker.Describe(state.line)
	local mode, why = Tracker.Mode(d)
	if not mode then
		state.stats.refused = state.stats.refused + 1
		setStatus(L["TRK_WHY_" .. why:upper()], "warn")
		self:Refresh()
		return false, why
	end
	if C().TradeSkill.Casting() then
		setStatus(L["TRK_WHY_BUSY"], "warn")
		self:Refresh()
		return false, "busy"
	end
	if mode == "craft" then
		local n = shift and 1 or max(1, min(d.craftsLeft, d.possible))
		state.calling, state.blocked = d.recipe, false
		local st = C().TradeSkill.Craft(d.recipe, n)
		state.calling = nil
		if st == C().AVAILABLE and not state.blocked then
			state.last = { recipe = d.recipe, at = C().Now() }
			state.stats.crafted = state.stats.crafted + 1
			setStatus(L["TRK_CRAFTING"]:format(n), "text-2")
			self:Refresh()
			return true, "craft", n
		end
		markBlocked()   -- missing, failed or blocked: Select from now on, for this build
	end
	local ok = selectRecipe(d.recipe)
	self:Refresh()
	return ok, "select"
end

-- ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN (isTainted = the addon's name, function).
function Tracker:OnBlocked(addon, fn)
	if addon ~= ADDON_NAME then return end
	local named = fn ~= nil and tostring(fn):find("CraftRecipe", 1, true) ~= nil
	if state.calling and (named or fn == nil) then
		state.blocked = true
		return
	end
	local last = state.last
	if named and last and C().Now() - last.at <= Tracker.BLOCK_WINDOW then
		state.last = nil
		markBlocked()
		selectRecipe(last.recipe)
		self:Refresh()
	end
end

-- "Missing to the shopping list": the step's recipe with the crafts left (a recipe already listed keeps the larger
-- number, Shopping:AddAtLeast), so the shopping list counts what is missing (§7.4).
function Tracker:AddMissing()
	local d = Tracker.Describe(state.line)
	local S = ns.Shopping
	if not (S and d and d.recipe) then return false end
	local e, why = S:AddAtLeast(d.recipe, min(d.craftsLeft, S.QTY_MAX), d.line)
	if e then setStatus(L["LVL_ADDED"]:format(1), "ok")
	else setStatus(ns.ShoppingView and ns.ShoppingView.ErrorText(why) or tostring(why), "err") end
	self:Refresh()
	return e ~= nil
end

-- "Open in Accord": the levelling page on this profession, following the current step.
function Tracker:OpenPage()
	if not state.line or not LV() then return false end
	LV().selected = nil
	return LV():Open(state.line)
end

function Tracker:Keep()
	local t = saved(false)
	return t ~= nil and t.keep == true
end

function Tracker:Locked()
	local t = saved(false)
	return t ~= nil and t.locked == true
end

-- The lock (#419): a locked tracker stays where it is; the header drags only when it is unlocked.
function Tracker:SetLocked(on)
	local t = saved(true)
	if not t then return false end
	t.locked = on and true or nil
	local f = self.frame
	if on and f and f.moving then
		f.moving = false
		f:StopMovingOrSizing()
		savePosition(f)
	end
	self:Refresh()
	return true
end

function Tracker:SetKeep(on)
	local t = saved(true)
	if not t then return false end
	t.keep = on and true or nil
	if not on and state.line and not windowOn(state.line) then self:Hide() else self:Refresh() end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------------------
local function colourToken(colour) return LV().ColourToken(colour) end

local function savePosition(f)
	local point, _, relPoint, x, y = f:GetPoint(1)
	local t = saved(true)
	if t and type(point) == "string" and type(x) == "number" and type(y) == "number" then
		t.point, t.relPoint, t.x, t.y = point, type(relPoint) == "string" and relPoint or point, x, y
	end
end

-- A saved place that still lies on the screen (the offsets of a smaller screen or a larger UI scale may not), or nil.
function Tracker.OnScreen(t, sw, sh)
	if type(t) ~= "table" or type(t.point) ~= "string" or type(t.x) ~= "number" or type(t.y) ~= "number" then return nil end
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return t end
	if math.abs(t.x) > sw or math.abs(t.y) > sh then return nil end
	return t
end

function Tracker:Place()
	local f = self.frame
	if not f then return end
	f:ClearAllPoints()
	local t = Tracker.OnScreen(saved(false), UIParent:GetWidth(), UIParent:GetHeight())
	if t then
		f:SetPoint(t.point, UIParent, t.relPoint or t.point, t.x, t.y)
		return
	end
	local right, top = C().TradeSkill.WindowCorner()
	local sw = UIParent:GetWidth() or 0
	if right and top and (sw <= 0 or right + Tracker.GAP + Tracker.WIDTH <= sw) then
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + Tracker.GAP, top)   -- beside the game's window
	else
		f:SetPoint("LEFT", UIParent, "CENTER", 260, 80)
	end
end

local function materialRow(f, i)
	local r = f.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, f)
	r:SetHeight(Tracker.ROW)
	r.name = Widgets.Text(r, "Small", "text-1", "LEFT")
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	r.name:SetWordWrap(false)
	r.count = Widgets.Text(r, "MonoSmall", "text-2", "RIGHT")
	r.count:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
	r.name:SetPoint("RIGHT", r.count, "LEFT", -8, 0)
	r.bar = Widgets.ThinBar(r, { height = 2 })
	r.bar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 3)
	r.bar:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 3)
	f.rows[i] = r
	return r
end

function Tracker:Build()
	local f = CreateFrame("Frame", "AzerothAccordProfTracker", UIParent)
	self.frame = f
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetSize(Tracker.WIDTH, 200)
	f.parts = Theme.Panel(f, { radius = "medium", fill = "surface-1", border = "border", shadow = true, highlight = true })
	-- the header: drag it to move the tracker (never in combat)
	f.header = CreateFrame("Frame", nil, f)
	f.header:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.header:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.header:SetHeight(Tracker.HEADER)
	f.header:EnableMouse(true)
	f.header:RegisterForDrag("LeftButton")
	f.header:SetScript("OnDragStart", function()
		if inCombat() or Tracker:Locked() then return end
		f.moving = true
		f:StartMoving()
	end)
	f.header:SetScript("OnDragStop", function()
		if not f.moving then return end
		f.moving = false
		f:StopMovingOrSizing()
		savePosition(f)
	end)
	f.close = Widgets.IconButton(f, { icon = "cross", dense = true, tooltip = L["TRK_CLOSE"],
		onClick = function() Tracker:Dismiss() end })
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
	f.pin = Widgets.IconButton(f, { icon = "push_pin", dense = true, onClick = function() Tracker:SetKeep(not Tracker:Keep()) end })
	f.pin:SetPoint("RIGHT", f.close, "LEFT", 0, 0)
	Widgets.Tooltip.Attach(f.pin, function() return { L["TRK_KEEP"], Tracker:Keep() and L["TRK_KEEP_ON"] or L["TRK_KEEP_OFF"] } end, "BOTTOM")
	-- the pin on: a disc in control-active behind it, so the state shows at a glance (#364)
	f.pin.on = Theme.Slice(f.pin, "rr_fill_16", "control-active", "BACKGROUND")
	f.pin.on:SetAllPoints(f.pin)
	-- the lock (#419): fixes the place; open lock = it can be dragged by its header
	f.lock = Widgets.IconButton(f, { icon = "lock_open", dense = true, onClick = function() Tracker:SetLocked(not Tracker:Locked()) end })
	f.lock:SetPoint("RIGHT", f.pin, "LEFT", 0, 0)
	Widgets.Tooltip.Attach(f.lock, function() return { L["TRK_LOCK"], Tracker:Locked() and L["TRK_LOCK_ON"] or L["TRK_LOCK_OFF"] } end, "BOTTOM")
	f.lock.on = Theme.Slice(f.lock, "rr_fill_16", "control-active", "BACKGROUND")
	f.lock.on:SetAllPoints(f.lock)
	-- the header takes the drag: the two buttons sit above it, so it never takes their clicks (#364)
	local level = (f.header:GetFrameLevel() or 1) + 2
	f.close:SetFrameLevel(level)
	f.pin:SetFrameLevel(level)
	f.lock:SetFrameLevel(level)
	f.title = Widgets.Text(f, "BodyMedium", "text-1", "LEFT")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", Tracker.PAD, -12)
	f.title:SetPoint("RIGHT", f.lock, "LEFT", -4, 0)
	f.title:SetWordWrap(false)
	f.level = Widgets.Text(f, "MonoSmall", "text-2", "LEFT")
	f.recipe = Widgets.Text(f, "Body", "text-1", "LEFT")
	f.recipe:SetWordWrap(true)
	f.crafts = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.crafts:SetWordWrap(true)
	f.bar = Widgets.ThinBar(f, { width = Tracker.WIDTH - 2 * Tracker.PAD })
	f.rows = {}
	f.more = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.possible = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.best = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.best:SetWordWrap(true)
	f.nextStep = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.nextStep:SetWordWrap(true)
	f.message = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.message:SetWordWrap(true)
	f.create = Widgets.Button(f, { text = L["TRK_CREATE"], style = "filled", dense = true, icon = "hammer",
		onClick = function() Tracker:Create(C().ShiftDown()) end })
	Widgets.Tooltip.Attach(f.create, function() return Tracker.CreateTip() end, "TOP")
	f.add = Widgets.Button(f, { icon = ns.Assets.ActionIcon("LVL_ADD_STEP"), text = L["LVL_ADD_STEP"], style = "text", dense = true, onClick = function() Tracker:AddMissing() end })
	Widgets.Tooltip.Attach(f.add, { L["LVL_ADD_STEP"], L["LVL_ADD_TIP"] }, "TOP")
	f.open = Widgets.Button(f, { icon = ns.Assets.ActionIcon("TRK_OPEN"), text = L["TRK_OPEN"], style = "text", dense = true, onClick = function() Tracker:OpenPage() end })
	Widgets.Tooltip.Attach(f.open, { L["TRK_OPEN"] }, "TOP")
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetWordWrap(true)
	f:Hide()
	self:Place()
	return f
end

function Tracker.CreateTip()
	local d = Tracker.data
	local mode, why = Tracker.Mode(d)
	local lines = { mode == "select" and L["TRK_SELECT"] or L["TRK_CREATE"] }
	if mode == "craft" then lines[#lines + 1] = L["TRK_CREATE_TIP"]
	elseif mode == "select" then lines[#lines + 1] = L["TRK_SELECT_WHY_" .. why:upper()]
	elseif why then lines[#lines + 1] = L["TRK_WHY_" .. why:upper()] end
	return lines
end

-- Places the lines from the top; returns the height used.
local function stack(f, region, y, height, gap)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", f, "TOPLEFT", Tracker.PAD, -y)
	region:SetPoint("RIGHT", f, "RIGHT", -Tracker.PAD, 0)
	region:Show()
	return y + (height or 16) + (gap or 4)
end

-- A text that wraps inside the tracker (#364: long lines ran out of it or over the bar): its height, at least `least`.
local function wrapped(fs, least)
	fs:SetWidth(Tracker.WIDTH - 2 * Tracker.PAD)
	return max(least, fs:GetStringHeight() or least)
end
Tracker.Wrapped = wrapped

-- A text button that fits the tracker: its label, or its icon alone (the tooltip says it) when the label is too wide.
local function fitButton(b)
	local room = Tracker.WIDTH - 2 * Tracker.PAD + 8
	b:SetIconOnly(false)
	if (b:GetWidth() or 0) > room then b:SetIconOnly(true) end
end


function Tracker:Draw()
	local f = self.frame
	local d = Tracker.Describe(state.line)
	Tracker.data = d
	for _, r in ipairs(f.rows) do r:Hide() end
	for _, region in ipairs({ f.recipe, f.crafts, f.bar, f.more, f.possible, f.best, f.nextStep, f.message }) do region:Hide() end
	if not d then
		f.title:SetText(L["LVL_TITLE"])
		f.level:SetText("")
		f.message:SetText(L["LVL_NO_ROUTE_KIND"])
	else
		f.title:SetText(d.name)
		f.level:SetText(L["LVL_LEVEL"]:format(d.rank, d.maxRank, d.rankName))
	end
	local y = stack(f, f.level, Tracker.HEADER - 6, 14, 8)
	if d and d.state == "step" then
		f.recipe:SetText(d.recipeName)
		Theme.Text(f.recipe, colourToken(d.colour))
		y = stack(f, f.recipe, y, wrapped(f.recipe, 18), 2)
		local word = L["LVL_COLOUR_" .. tostring(d.colour):upper()] or ""
		if d.estimated then word = L["LVL_ESTIMATED"]:format(word) end
		f.crafts:SetText(L["TRK_CRAFTS"]:format(word, d.craftsLeft, L["LVL_RANGE"]:format(d.step.from, d.step.to)))
		y = stack(f, f.crafts, y, wrapped(f.crafts, 14), 6)
		f.bar:SetFraction(d.fraction)
		y = stack(f, f.bar, y, 4, 8)
		for i, m in ipairs(d.materials) do
			local r = materialRow(f, i)
			r.name:SetText(m.name)
			r.count:SetText(L["TRK_COUNT"]:format(m.bags, min(m.owned, m.need), m.need))
			Theme.Text(r.count, m.missing > 0 and "warn" or "ok")
			r.bar:SetFraction(m.need > 0 and m.owned / m.need or 1)
			y = stack(f, r, y, Tracker.ROW, 0)
		end
		if d.more > 0 then
			f.more:SetText(L["TRK_MORE"]:format(d.more))
			y = stack(f, f.more, y, 14)
		end
		f.possible:SetText(L["TRK_POSSIBLE"]:format(d.possible))
		y = stack(f, f.possible, y + 2, 14)
	elseif d then
		local text = d.state == "train" and ns.Locales.Sentences(L["SENTENCE_STOP"]:format(d.trainText), L["LVL_TRAIN_HINT"])
			or d.state == "computing" and L["LVL_COMPUTING"] or d.state == "done" and L["LVL_DONE"]
			or (d.stop == "recipes" and L["LVL_NOTHING_SEEN"]) or L["LVL_NO_STEPS"]
		f.message:SetText(text)
	end
	if f.message:GetText() and f.message:GetText() ~= "" and (not d or d.state ~= "step") then
		y = stack(f, f.message, y, max(14, f.message:GetStringHeight() or 14), 6)
	end
	if d and d.best then
		f.best:SetText(L["TRK_BEST"]:format(d.best.name, L["LVL_COLOUR_" .. tostring(d.best.colour):upper()] or "", d.best.possible))
		y = stack(f, f.best, y, wrapped(f.best, 14))
	end
	if d and d.nextStep then
		f.nextStep:SetText(d.nextStep.text)
		y = stack(f, f.nextStep, y, wrapped(f.nextStep, 14))
	end
	-- the buttons
	local mode = Tracker.Mode(d)
	f.create:SetLabel(mode == "select" and L["TRK_SELECT"] or L["TRK_CREATE"])
	f.create:SetEnabled(mode ~= nil)
	f.create:ClearAllPoints()
	f.create:SetPoint("TOPLEFT", f, "TOPLEFT", Tracker.PAD, -(y + 4))
	y = y + 4 + f.create:GetHeight() + 4
	-- the two text buttons one under the other, each inside the tracker (#364)
	fitButton(f.add)
	fitButton(f.open)
	f.add:ClearAllPoints()
	f.add:SetPoint("TOPLEFT", f, "TOPLEFT", Tracker.PAD - 8, -y)
	f.add:SetEnabled(d ~= nil and d.recipe ~= nil)
	y = y + f.add:GetHeight()
	f.open:ClearAllPoints()
	f.open:SetPoint("TOPLEFT", f, "TOPLEFT", Tracker.PAD - 8, -y)
	y = y + f.open:GetHeight() + 2
	Widgets.Say(f.status, state.status or "", state.statusToken or "text-3")
	if state.status then y = stack(f, f.status, y, max(14, f.status:GetStringHeight() or 14)) else f.status:Hide() end
	Theme.Tint(f.pin.icon, self:Keep() and "surface-1" or "text-2")
	f.pin.on:SetShown(self:Keep())
	local locked = self:Locked()
	f.lock:SetIcon(locked and "lock" or "lock_open")
	Theme.Tint(f.lock.icon, locked and "surface-1" or "text-2")
	f.lock.on:SetShown(locked)
	f:SetHeight(y + Tracker.PAD - 4)
end

function Tracker:Refresh()
	if not (self.frame and self.frame:IsShown()) then return end
	local ok, err = pcall(self.Draw, self)
	if not ok then
		if ns.Diagnostics then ns.Diagnostics.Capture(err) end
		if geterrorhandler then geterrorhandler()(err) end
	end
end

-- Shows the tracker for own crafting profession `line` (not in combat: it waits for the end of the fight).
function Tracker:Show(line)
	if not (Tracker.Enabled() and line) or not Tracker.Describe(line) then return false end
	if inCombat() then state.pendingShow = line return false end
	if state.line ~= line then state.status, state.statusToken = nil, nil end
	state.line, state.pendingShow = line, nil
	local char = ns.Config and ns.Config.db.char
	if type(char) == "table" then
		if type(char.levelling) ~= "table" then char.levelling = {} end
		char.levelling.tracked = line
	end
	local f = self.frame or self:Build()
	if not f:IsShown() then
		state.stats.shown = state.stats.shown + 1
		self:Place()
		f:Show()
	end
	if R():Held(line) == nil then R():Get(line) end   -- the route is computed in the background
	self:Refresh()
	return true
end

function Tracker:Hide()
	state.pendingShow = nil
	if self.frame then
		if self.frame.moving then self.frame.moving = false self.frame:StopMovingOrSizing() end
		self.frame:Hide()
	end
end

-- The close button: hidden until the next time a profession window opens.
function Tracker:Dismiss()
	state.dismissed = true
	self:Hide()
end

function Tracker:IsShown() return self.frame ~= nil and self.frame:IsShown() end
function Tracker:Line() return state.line end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
function Tracker:OnWindowShow()
	if not Tracker.Enabled() then return end
	local base = C().TradeSkill.BaseProfessionInfo()
	local line = type(base) == "table" and base.professionID or nil
	if not line or line == 0 or C().TradeSkill.IsOthersWindow() or PS().Kind(line) ~= "craft" or not PS():Get(line) then
		if self:IsShown() and not self:Keep() then self:Hide() else self:Refresh() end
		return
	end
	-- closed with the cross: it stays closed while this window is open, whatever the game fires again (#364)
	if state.dismissed then return end
	self:Show(line)
end

function Tracker:OnWindowClose()
	state.pendingShow = nil
	state.dismissed = false   -- the next profession window shows it again
	if self:Keep() then self:Refresh() else self:Hide() end
end

function Tracker:OnCombat(on)
	state.combat = on
	if on and self.frame and self.frame.moving then
		self.frame.moving = false
		self.frame:StopMovingOrSizing()
		savePosition(self.frame)
	end
	if not on and state.pendingShow then
		local line = state.pendingShow
		state.pendingShow = nil
		if windowOn(line) then self:Show(line) end
	end
	self:Refresh()
end

-- The game's craft and bag events come in bursts: one draw REFRESH_DELAY later.
function Tracker:Later()
	if state.timer or not self:IsShown() then return end
	state.timer = true
	local function run() state.timer = false Tracker:Refresh() end
	if not C().After(Tracker.REFRESH_DELAY, run) then run() end
end

-- At login with the pin on: the profession tracked last, when the character still has it (PRF-07).
function Tracker:Restore()
	if not (Tracker.Enabled() and self:Keep()) or self:IsShown() or state.dismissed then return end
	local char = ns.Config and ns.Config.db.char
	local line = type(char) == "table" and type(char.levelling) == "table" and char.levelling.tracked or nil
	if type(line) == "number" then self:Show(line) end
end

function Tracker:Reset()
	self:Hide()
	resetState()
end

-- Counts only (SPEC-09 §6).
function Tracker:DebugLines()
	local s = state.stats
	return { ("ProfTracker: %s; shown %d, crafted %d, selected %d, refused %d, blocked %d; Create %s on this build"):format(
		self:IsShown() and ("on skill line " .. tostring(state.line)) or "hidden", s.shown, s.crafted, s.selected, s.refused,
		s.blocked, Tracker.CraftBlocked() and "blocked (Select)" or "not blocked") }
end

if ns.addon then
	ns.addon.ProfTracker = Tracker
	ns.EmbedEvents(Tracker)
	local function on(event, fn) pcall(Tracker.RegisterEvent, Tracker, event, fn) end
	on("TRADE_SKILL_SHOW", function() Tracker:OnWindowShow() end)
	on("TRADE_SKILL_CLOSE", function() Tracker:OnWindowClose() end)
	for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "UPDATE_TRADESKILL_CAST_STOPPED",
		"BAG_UPDATE_DELAYED" }) do
		on(event, function() Tracker:Later() end)
	end
	-- the lockdown starts after PLAYER_REGEN_DISABLED, so the event itself says it
	on("PLAYER_REGEN_DISABLED", function() Tracker:OnCombat(true) end)
	on("PLAYER_REGEN_ENABLED", function() Tracker:OnCombat(false) end)
	C().OnBlocked(function(addon, fn) Tracker:OnBlocked(addon, fn) end)   -- the one handler of both events (issue #455)
	for _, event in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
		on(event, function() if Tracker:IsShown() then Tracker:Place() end end)
	end
	if ns.Bus then
		ns.Bus:On("PROF_ROUTE_CHANGED", function(line, what)
			if line ~= state.line then return end
			if what == "done" then Tracker:Refresh() else Tracker:Later() end   -- the result at once, "stale" with the burst
		end)
		for _, event in ipairs({ "PROF_SKILLS_CHANGED", "PROF_THRESHOLDS_CHANGED", "SHOPPING_CHANGED", "INVENTORY_CHANGED",
			"RECIPE_NAMES_UPDATED" }) do
			ns.Bus:On(event, function() Tracker:Later() end)
		end
		ns.Bus:On("DEMO_CHANGED", function() Tracker:Reset() end)   -- no tracker of one world in the other
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not Tracker.Enabled() then return end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("ProfTracker", function() return Tracker:DebugLines() end) end
			C().After(2, function() Tracker:Restore() end)
		end)
	end
end
