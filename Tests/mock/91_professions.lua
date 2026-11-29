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
