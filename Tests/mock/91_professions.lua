-- Mock client, part 9b: the profession window's colours, the craftable counts and the calls Accord never makes (M17.3;
-- SPEC-21 §3.1, §12).
--
-- Imitates, on top of part 9 (75_tradeskill.lua): the fields of GetRecipeInfo the professions assistant reads
-- (relativeDifficulty 0 orange .. 3 grey, maxTrivialLevel, numSkillUps: verified on Forever, TradeSkillRecipeInfo has
-- no fields in the dump), C_TradeSkillUI.GetCraftableCount (in the dump) and C_SkillInfo.GetSkillLineInfoByID (in the
-- dump).
--
-- Configure (kept across Mock.Reload):
--   Mock.tradeskill.thresholds = { [recipe] = { orange, yellow, green, grey, k } }   the game's own thresholds: the colour
--       of a recipe follows the level of the open profession (own[open].rank) and changes when the level rises
--   Mock.tradeskill.craftable = { [recipe] = n }   what GetCraftableCount answers (else it counts the bags 0-4 with the
--       recipe's schematic)
--   Mock.tradeskill.craftMode = "ok" | "missing" | "error" | "blocked" | "forbidden" | "late"   what CraftRecipe does
--       (M17.5, R37): crafts (only during a click: a hardware event, else blocked); is absent; raises an error; fires
--       ADDON_ACTION_BLOCKED or ADDON_ACTION_FORBIDDEN naming Accord and does nothing; or fires the block one frame later.
--       Mock.tradeskill.crafts = { { recipe, n } } the crafts asked, Mock.tradeskill.selected = { recipe, ... } OpenRecipe
--   Mock.world.shift = true   IsShiftKeyDown;  Mock.world.casting = "name"   UnitCastingInfo("player")
--
-- The calls of SPEC-21 §3.1 that Accord never makes (BuyTrainerService, AbandonSkill, the skill headers, the window's
-- filters, CraftEnchant, CraftSalvage, RecraftRecipe) raise an error, so any test that reaches one fails.
local Mock, H = ...
local W = Mock.world
local ts = W.tradeskill

ts.thresholds = ts.thresholds or {}
ts.craftable = ts.craftable or {}

local function colourOf(t, rank)
	if rank < t[2] then return 0 end
	if rank < t[3] then return 1 end
	if rank < t[4] then return 2 end
	return 3
end

local baseInfo = C_TradeSkillUI.GetRecipeInfo
function C_TradeSkillUI.GetRecipeInfo(spellID)
	local info = baseInfo(spellID)
	local t = info and ts.thresholds[spellID]
	if t then
		local p = ts.own[ts.open]
		info.relativeDifficulty = colourOf(t, p.rank or 1)
		info.maxTrivialLevel = t[4]
		info.numSkillUps = t[5] or 1
		info.canSkillUp = info.relativeDifficulty < 3
	end
	return info
end

function C_TradeSkillUI.GetCraftableCount(spellID)
	if ts.craftable[spellID] then return ts.craftable[spellID] end
	local s = ts.schematics[spellID]
	if not s then return 0 end
	local have = {}
	for bag = 0, 4 do
		for _, it in ipairs(W.containers.bags[bag] or {}) do have[it.itemID] = (have[it.itemID] or 0) + it.count end
	end
	local n
	for _, slot in ipairs(s.reagentSlotSchematics) do
		local k = math.floor((have[slot.reagents[1].itemID] or 0) / slot.quantityRequired)
		if not n or k < n then n = k end
	end
	return n or 0
end

function C_SkillInfo.GetSkillLineInfoByID(id)
	for i = 1, C_SkillInfo.GetNumSkillLines() do
		local line = C_SkillInfo.GetSkillLineInfo(i)
		if line and line.skillID == id and not line.isHeader then return line end
	end
	return nil
end

local function forbidden(name)
	return function() error("forbidden call: " .. name .. " (SPEC-21 §3.1)", 2) end
end
BuyTrainerService = forbidden("BuyTrainerService")
ExpandSkillHeader = forbidden("ExpandSkillHeader")
CollapseSkillHeader = forbidden("CollapseSkillHeader")
SetSelectedSkill = forbidden("SetSelectedSkill")
C_SkillInfo.AbandonSkill = forbidden("C_SkillInfo.AbandonSkill")
for _, name in ipairs({ "SetSourceTypeFilter", "SetShowLearned", "SetShowUnlearned", "CraftEnchant", "CraftSalvage",
	"RecraftRecipe" }) do
	C_TradeSkillUI[name] = forbidden("C_TradeSkillUI." .. name)
end

-- Create (M17.5, SPEC-21 §7.3; R37): CraftRecipe and OpenRecipe are in the dump; whether Forever lets an addon call
-- CraftRecipe is [verify], so every answer the game could give is here.
ts.crafts = ts.crafts or {}
ts.selected = ts.selected or {}
local function blocked(event)
	Mock.Fire(event, "AzerothAccord", "C_TradeSkillUI.CraftRecipe()")
end
local function craftRecipe(recipe, n)
	local mode = ts.craftMode or "ok"
	if mode == "error" then error("Usage: C_TradeSkillUI.CraftRecipe(recipeSpellID [, numCasts])") end
	if mode == "blocked" or (Mock.hardware or 0) == 0 then blocked("ADDON_ACTION_BLOCKED") return end
	if mode == "forbidden" then blocked("ADDON_ACTION_FORBIDDEN") return end
	if mode == "late" then C_Timer.After(0, function() blocked("ADDON_ACTION_BLOCKED") end) return end
	ts.crafts[#ts.crafts + 1] = { recipe = recipe, n = n }
end
local function install()
	C_TradeSkillUI.CraftRecipe = ts.craftMode ~= "missing" and craftRecipe or nil
end
install()
ts.InstallCraft = install
function C_TradeSkillUI.OpenRecipe(recipe)
	ts.selected[#ts.selected + 1] = recipe
	Mock.Fire("OPEN_RECIPE_RESPONSE", recipe, ts.open and ts.own[ts.open] and ts.own[ts.open].skillLine or 0, 0)
end
function IsShiftKeyDown() return W.shift == true end
function UnitCastingInfo(unit)
	if unit == "player" and W.casting then return W.casting end
	return nil
end
