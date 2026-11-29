-- ProfSkills: the skill levels of the connected character's professions, read from the game in the background (M17.3;
-- SPEC-21 §3.1, §5; PRF-07). Lua 5.1.
--
-- Read from C_SkillInfo (Compat.Skill.Lines, in the Forever dump) at PLAYER_ENTERING_WORLD and at every
-- SKILL_LINES_CHANGED, with no window of Accord or of the game open. Only the skill lines of SPEC-21 §5 are kept
-- (Camping and Merchant's Favor get their ids in M17.6, from the owner's /accord debug). Kept in memory only: the level
-- is the game's, read again at every login; nothing is saved and nothing is sent (the published levels of the
-- `accounts` record, PR #210, are another module and do not change).
--
--   ProfSkills:Read()        reads the skill lines; returns the list of the lines whose level or maximum changed
--   ProfSkills:Get(line)     { skillLine, kind, rank, maxRank, name } of an own profession, or nil
--   ProfSkills:Lines()       the own professions in the order of SPEC-21 §5
--   ProfSkills.Kind(line)    "craft", "gather", "fishing", "forever" or nil
-- With the profession window of a line open, a new level asks the window to be read again (RecipeScan:OnEvent): its
-- colours at the new level are observations of the thresholds (SPEC-21 §4.2).
-- Switch: Core/Features.lua "professions" (off: nothing is read). Bus: PROF_SKILLS_CHANGED(skillLine).
local ADDON_NAME, ns = ...
ns = ns or {}
local PS = {}
ns.ProfSkills, ns.modules = PS, ns.modules or {}
ns.modules.ProfSkills = PS

local type, pairs, ipairs = type, pairs, ipairs

PS.COOKING, PS.FISHING, PS.FIRST_AID, PS.ENCHANTING = 185, 356, 129, 333
-- SPEC-21 §5, in its order: the crafting professions, gathering, fishing, Lockpicking.
PS.ORDER = { 171, 164, 333, 202, 165, 197, 185, 129, 186, 182, 393, 356, 633 }
PS.KINDS = { [171] = "craft", [164] = "craft", [333] = "craft", [202] = "craft", [165] = "craft", [197] = "craft",
	[185] = "craft", [129] = "craft", [186] = "gather", [182] = "gather", [393] = "gather", [356] = "fishing",
	[633] = "forever" }
PS.EVENTS = { "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED" }

local state
local function resetState()
	state = { skills = {}, reads = 0, changes = 0 }
	PS.state = state
end
resetState()

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function PS.Enabled() return ns.Features ~= nil and ns.Features.On("professions") end

function PS.Kind(line) return PS.KINDS[line] end

function PS:Read()
	local changed = {}
	if not PS.Enabled() then return changed end
	local fresh = {}
	for _, line in ipairs(compat().Skill.Lines()) do
		local id = line.skillID
		if PS.KINDS[id] then
			fresh[id] = { skillLine = id, kind = PS.KINDS[id], rank = line.rank, maxRank = line.maxRank, name = line.name }
		end
	end
	for id, s in pairs(fresh) do
		local old = state.skills[id]
		if not old or old.rank ~= s.rank or old.maxRank ~= s.maxRank then changed[#changed + 1] = id end
	end
	for id in pairs(state.skills) do
		if not fresh[id] then changed[#changed + 1] = id end   -- a profession that was dropped
	end
	state.skills = fresh
	state.reads = state.reads + 1
	table.sort(changed)
	for _, id in ipairs(changed) do
		state.changes = state.changes + 1
		emit("PROF_SKILLS_CHANGED", id)
	end
	if #changed > 0 then
		-- the open window shows new colours at the new level: read it again (debounced by RecipeScan)
		local base = compat().TradeSkill.BaseProfessionInfo()
		local open = type(base) == "table" and base.professionID
		for _, id in ipairs(changed) do
			if open == id and ns.RecipeScan then ns.RecipeScan:OnEvent() break end
		end
	end
	return changed
end

function PS:Get(line)
	local s = state.skills[line]
	if not s then return nil end
	return { skillLine = s.skillLine, kind = s.kind, rank = s.rank, maxRank = s.maxRank, name = s.name }
end

function PS:Lines()
	local out = {}
	for _, id in ipairs(PS.ORDER) do
		if state.skills[id] then out[#out + 1] = self:Get(id) end
	end
	return out
end

function PS:Reset() resetState() end

-- Ids and levels only (SPEC-09 §6): the id of every skill line of the character, so the Forever skills can be fixed
-- (SPEC-21 §4.7).
function PS:DebugLines()
	local own = {}
	for _, s in ipairs(self:Lines()) do own[#own + 1] = ("%d %d/%d"):format(s.skillLine, s.rank, s.maxRank) end
	local all = {}
	for _, line in ipairs(compat().Skill.Lines()) do all[#all + 1] = tostring(line.skillID) end
	return { ("ProfSkills: %d read(s), %d change(s); own: %s"):format(state.reads, state.changes,
			#own > 0 and table.concat(own, ", ") or "none"),
		"  skill line ids: " .. (#all > 0 and table.concat(all, " ") or "none") }
end

if ns.addon then
	ns.addon.ProfSkills = PS
	LibStub("AceEvent-3.0"):Embed(PS)
	for _, event in ipairs(PS.EVENTS) do
		pcall(PS.RegisterEvent, PS, event, function() PS:Read() end)
	end
	-- demo mode answers from the invented character, and the exit from the real one again
	if ns.Bus then ns.Bus:On("DEMO_CHANGED", function() PS:Read() end) end
	if ns.OnEnable then
		ns.OnEnable(function()
			if PS.Enabled() then
				if ns.addon.AddDebugSection then ns.addon:AddDebugSection("ProfSkills", function() return PS:DebugLines() end) end
				PS:Read()
			end
		end)
	end
end
