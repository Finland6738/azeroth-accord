-- Mock client, part 19: saved instances, resets and cooldowns (Accord, M19.4; SPEC-23 §4).
--
-- Imitates (all in the API dump, the globals without a signature): RequestRaidInfo (UPDATE_INSTANCE_INFO the next
-- frame), GetNumSavedInstances, GetSavedInstanceInfo, GetSavedInstanceEncounterInfo, GetQuestResetTime,
-- C_DateAndTime.GetSecondsUntilDailyReset, C_DateAndTime.GetSecondsUntilWeeklyReset, C_TradeSkillUI.GetRecipeCooldown
-- and C_Spell.GetSpellCooldown. The order of the values is the one of the game's own raid panel [verify].
--
-- Configure (kept across Mock.Reload, set again after a Mock.Relog):
--   Mock.timers.saved = { { name = "Molten Core", reset = 3600, difficulty = "40 Player", raid = true, players = 40,
--                           bosses = { { "Lucifron", true }, { "Magmadar", false } }, extended = false, locked = true } }
--   Mock.timers.cooldowns = { [spell] = server time the cooldown ends }   what both cooldown calls answer
--   Mock.timers.daily, Mock.timers.weekly   seconds to the resets (nil: the call says 0)
--   Mock.timers.requests                    how many times RequestRaidInfo was called
local Mock, H = ...
local W = Mock.world

W.timers = W.timers or { saved = {}, cooldowns = {}, requests = 0 }
local tm = W.timers
Mock.timers = tm

function RequestRaidInfo()
	tm.requests = tm.requests + 1
	C_Timer.After(0, function() Mock.Fire("UPDATE_INSTANCE_INFO") end)
end

function GetNumSavedInstances() return #tm.saved end

-- name, lockoutId, reset, difficultyId, locked, extended, instanceIDMostSig, isRaid, maxPlayers, difficultyName,
-- numEncounters, encounterProgress, extendDisabled, instanceId
function GetSavedInstanceInfo(i)
	local s = tm.saved[i]
	if not s then return nil end
	local killed = 0
	for _, b in ipairs(s.bosses or {}) do if b[2] then killed = killed + 1 end end
	return s.name, 1000 + i, s.reset or 0, 9, s.locked ~= false, s.extended == true, 0, s.raid == true, s.players or 40,
		s.difficulty or "40 Player", #(s.bosses or {}), killed, false, 409
end

-- bossName, fileDataID, isKilled, unknown
function GetSavedInstanceEncounterInfo(i, j)
	local s = tm.saved[i]
	local b = s and s.bosses and s.bosses[j]
	if not b then return nil end
	return b[1], 0, b[2] == true, false
end

function GetQuestResetTime() return tm.daily or 0 end

C_DateAndTime = C_DateAndTime or {}
function C_DateAndTime.GetSecondsUntilDailyReset() return tm.daily or 0 end
function C_DateAndTime.GetSecondsUntilWeeklyReset() return tm.weekly or 0 end

local function left(spell)
	local ends = tm.cooldowns[spell]
	if not ends then return 0 end
	return math.max(0, ends - GetServerTime())
end

-- cooldown, isDayCooldown, charges, maxCharges
function C_TradeSkillUI.GetRecipeCooldown(spell)
	local l = left(spell)
	return l > 0 and l or nil, l > 0, 0, 0
end

-- SpellCooldownInfo { startTime, duration, isEnabled, modRate } in GetTime's clock
C_Spell = C_Spell or {}
function C_Spell.GetSpellCooldown(spell)
	local l = left(spell)
	if l <= 0 then return { startTime = 0, duration = 0, isEnabled = true, modRate = 1 } end
	return { startTime = GetTime() - 10, duration = l + 10, isEnabled = true, modRate = 1 }
end
