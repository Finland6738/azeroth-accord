-- AttendanceModel: the five states of a player in the attendance of a guild event (M32.8; SPEC-30 §7.1), with the letter
-- that Data/GuildEventLog.lua writes. What the officers' page says and does with them is in UI/AttendanceModel.lua, which
-- names the calendar views and adds it to this table (M36.1). Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
local AM = {}
ns.AttendanceModel, ns.modules = AM, ns.modules or {}
ns.modules.AttendanceModel = AM

local ipairs = ipairs

-- The five states, in the order of the page and of the numbers of the field: the icon (docs/specs/ui-icons.md), the colour, the word.
AM.STATES = {
	{ id = "p", icon = "present", token = "ok", word = "EVA_PRESENT", tip = "EVA_PRESENT_TIP" },
	{ id = "l", icon = "late", token = "warn", word = "EVA_LATE", tip = "EVA_LATE_TIP" },
	{ id = "s", icon = "stood", token = "text-1", word = "EVA_STOOD", tip = "EVA_STOOD_TIP" },
	{ id = "e", icon = "excused", token = "text-1", word = "EVA_EXCUSED", tip = "EVA_EXCUSED_TIP" },
	{ id = "n", icon = "missing", token = "err", word = "EVA_MISSING", tip = "EVA_MISSING_TIP" },
}
AM.ICONS = { present = "check", late = "schedule", stood = "swap_horiz", excused = "event_busy", missing = "close" }
AM.BY = {}
for _, s in ipairs(AM.STATES) do AM.BY[s.id] = s end

if ns.addon then ns.addon.AttendanceModel = AM end
