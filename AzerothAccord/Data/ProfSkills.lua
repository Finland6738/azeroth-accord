-- ProfSkills: the skill levels of the connected character's professions, read from the game in the background (M17.3;
-- SPEC-21 §3.1, §5; PRF-07). Lua 5.1.
--
-- Read from C_SkillInfo (Compat.Skill.Lines, in the Forever dump) at PLAYER_ENTERING_WORLD and at every
-- SKILL_LINES_CHANGED, with no window of Accord or of the game open. Only the skill lines of SPEC-21 §5 are kept.
-- Camping and Merchant's Favor are Forever skills no source knows: their ids are not fixed yet (no /accord debug of the
-- owner with them), so they are found by their English name [verify, M17.7] (PS.NAMED; PS.NamedKey), and /accord debug
-- lists every other skill line with its id and name, so the ids can be fixed. Kept in memory only: the level is the
-- game's, read again at every login; nothing is saved and nothing is sent (the published levels of the `accounts`
-- record, PR #210, are another module and do not change).
--
--   ProfSkills:Read()        reads the skill lines; returns the list of the lines whose level or maximum changed
--   ProfSkills:Get(line)     { skillLine, kind, rank, maxRank, name, bonus, description, key } of an own profession,
--                            or nil (`key`: "camping" or "favor" for a skill found by name)
--   ProfSkills:Lines()       the own professions in the order of SPEC-21 §5
--   ProfSkills.Kind(line)    "craft", "gather", "fishing", "forever" or nil
--   ProfSkills.Named(line)   "camping", "favor" or nil
-- With the profession window of a line open, a new level asks the window to be read again (RecipeScan:OnEvent): its
-- colours at the new level are observations of the thresholds (SPEC-21 §4.2).
-- Switch: Core/Features.lua "professions" (off: nothing is read). Bus: PROF_SKILLS_CHANGED(skillLine, oldRank, newRank)
-- (oldRank nil: the skill was not known before, for example the first read after login or after the demo).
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
-- The Forever skills found by name, after the professions of PS.ORDER (SPEC-21 §4.7) [verify].
PS.NAMED = { { key = "camping", names = { ["camping"] = true } },
	{ key = "favor", names = { ["merchant's favor"] = true, ["merchant's favour"] = true } } }

local state
local function resetState()
	state = { skills = {}, named = {}, reads = 0, changes = 0 }
	PS.state = state
end
resetState()

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function PS.Enabled() return ns.Features ~= nil and ns.Features.On("professions") end

function PS.Kind(line) return PS.KINDS[line] or (state.named[line] and "forever") or nil end
function PS.Named(line) return state.named[line] end

-- "camping" or "favor" for a skill line's name, else nil.
function PS.NamedKey(name)
	if type(name) ~= "string" then return nil end
	local needle = name:gsub("\226\128\153", "'"):lower()
	for _, def in ipairs(PS.NAMED) do
		if def.names[needle] then return def.key end
	end
	return nil
end

function PS:Read()
	local changed = {}
	if not PS.Enabled() then return changed end
	local fresh = {}
	for _, line in ipairs(compat().Skill.Lines()) do
		local id = line.skillID
		local key = not PS.KINDS[id] and PS.NamedKey(line.name) or nil
		if key then state.named[id] = key end
		local kind = PS.Kind(id)
		if kind then
			fresh[id] = { skillLine = id, kind = kind, rank = line.rank, maxRank = line.maxRank, name = line.name,
				bonus = line.bonus or 0, description = line.description, key = state.named[id] }
		end
	end
	for id, s in pairs(fresh) do
		local old = state.skills[id]
		if not old or old.rank ~= s.rank or old.maxRank ~= s.maxRank then changed[#changed + 1] = id end
	end
	for id in pairs(state.skills) do
		if not fresh[id] then changed[#changed + 1] = id end   -- a profession that was dropped
	end
	local before = state.skills
	state.skills = fresh
	state.reads = state.reads + 1
	table.sort(changed)
	for _, id in ipairs(changed) do
		state.changes = state.changes + 1
		emit("PROF_SKILLS_CHANGED", id, before[id] and before[id].rank, fresh[id] and fresh[id].rank)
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
	return { skillLine = s.skillLine, kind = s.kind, rank = s.rank, maxRank = s.maxRank, name = s.name, bonus = s.bonus,
		description = s.description, key = s.key }
end

function PS:Lines()
	local out = {}
	for _, id in ipairs(PS.ORDER) do
		if state.skills[id] then out[#out + 1] = self:Get(id) end
	end
	for _, def in ipairs(PS.NAMED) do
		for id, s in pairs(state.skills) do
			if s.key == def.key then out[#out + 1] = self:Get(id) end
		end
	end
	return out
end

function PS:Reset() resetState() end

-- Ids and levels only (SPEC-09 §6): the id of every skill line of the character, so the Forever skills can be fixed
-- (SPEC-21 §4.7).
function PS:DebugLines()
	local own = {}
	for _, s in ipairs(self:Lines()) do own[#own + 1] = ("%d %d/%d"):format(s.skillLine, s.rank, s.maxRank) end
	local all, others, named = {}, {}, {}
	for _, line in ipairs(compat().Skill.Lines()) do
		all[#all + 1] = tostring(line.skillID)
		-- the names of skills, never of characters: they say which id Camping and Merchant's Favor have (SPEC-21 §4.7)
		if not PS.KINDS[line.skillID] then others[#others + 1] = ("%d %s"):format(line.skillID, tostring(line.name)) end
	end
	for id, key in pairs(state.named) do named[#named + 1] = ("%s %d"):format(key, id) end
	table.sort(named)
	return { ("ProfSkills: %d read(s), %d change(s); own: %s"):format(state.reads, state.changes,
			#own > 0 and table.concat(own, ", ") or "none"),
		"  skill line ids: " .. (#all > 0 and table.concat(all, " ") or "none"),
		"  other skill lines: " .. (#others > 0 and table.concat(others, ", ") or "none"),
		"  Forever skills found by name [verify]: " .. (#named > 0 and table.concat(named, ", ") or "none") }
end

if ns.addon then
	ns.addon.ProfSkills = PS
	LibStub("AceEvent-3.0"):Embed(PS)
	for _, event in ipairs(PS.EVENTS) do
		pcall(PS.RegisterEvent, PS, event, function() PS:Read() end)
	end
	-- demo mode answers from the invented character, and the exit from the real one again: another character, so nothing
	-- of the one before is compared (no false skill rise)
	if ns.Bus then ns.Bus:On("DEMO_CHANGED", function() PS:Reset() PS:Read() end) end
	if ns.OnEnable then
		ns.OnEnable(function()
			if PS.Enabled() then
				if ns.addon.AddDebugSection then ns.addon:AddDebugSection("ProfSkills", function() return PS:DebugLines() end) end
				PS:Read()
			end
		end)
	end
end
