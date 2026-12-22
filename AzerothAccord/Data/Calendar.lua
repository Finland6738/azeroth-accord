-- Calendar: the realm's clock as the guild's events read it (M10.5; SPEC-14 §5.2, SPEC-30 §3). Lua 5.1.
--
-- Until M32.7b this module also read the game calendar and wrote answers into it, and held the data set `raidev` (the old page Events). The
-- guild's events of Accord took their place (SPEC-30 §12, ADR 0049): what is left are the two times every page of the events uses.
--   Calendar.Stamp(y, m, d, h, mi)   seconds of a date and time read as UTC, the realm's clock (no time zone of the computer)
--   Calendar.RealmNow()              now on that clock (Compat.RealmTime), the server time when the client has no realm clock
-- No call to C_Calendar, nothing written, accepted or sent. The set `raidev` keeps its line in Engine/Sets.lua, so that the code number 18 is
-- never given to another set; no module reads or writes it.
local ADDON_NAME, ns = ...
ns = ns or {}
local Calendar = {}
ns.Calendar, ns.modules = Calendar, ns.modules or {}
ns.modules.Calendar = Calendar

local type, floor = type, math.floor

local DAY = 86400

local function now() return ns.Compat and ns.Compat.ServerTime() or time() end

-- Seconds since 1970 of a calendar date and time read as UTC (the realm's clock of the calendar); deterministic, no
-- dependence on the computer's time zone. nil for an impossible date.
function Calendar.Stamp(y, m, d, h, mi)
	if type(y) ~= "number" or type(m) ~= "number" or type(d) ~= "number" then return nil end
	if m < 1 or m > 12 or d < 1 or d > 31 then return nil end
	local yy = m <= 2 and y - 1 or y
	local era = floor(yy / 400)
	local yoe = yy - era * 400
	local mp = (m + 9) % 12
	local doy = floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
	local days = era * 146097 + doe - 719468
	return days * DAY + (h or 0) * 3600 + (mi or 0) * 60
end

-- Now on the realm's clock of the calendar read as UTC (Compat.RealmTime), as the start of a guild event is; the server time when the client
-- has no realm clock (RAID-05).
function Calendar.RealmNow()
	local t = ns.Compat and ns.Compat.RealmTime and ns.Compat.RealmTime()
	local stamp = t and Calendar.Stamp(t.year, t.month, t.day, t.hour, t.minute)
	return stamp or now()
end

if ns.addon then ns.addon.Calendar = Calendar end
