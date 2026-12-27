-- Dates: the one formatter of every date and time the addon shows (review U-10, #489; docs/specs/ui-style.md §9.18).
-- The rule:
--   clock     the realm's: the guild's common reference, the same one the game calendar uses. A stored server time
--             (GetServerTime) is moved to it by the difference between the realm's calendar and the server time now, to
--             the quarter hour; a client without a realm clock shows the computer's time and says nothing about it.
--   form      absolute (date, or date and time) for a moment to plan or to cite: events, closings, history entries,
--             "updated on"; relative ("2 h ago") for how old a datum or a request is.
--   format    the day in the order of the language (DATE_FORMAT: {y} {m} {d}), the time in 24 hours.
--   tooltip   wherever a time of day is shown: "Realm time", with the computer's time when it is another one. A surface
--             without tooltips (a toast, a text box) adds "(realm time)" only when the two differ.
-- Only display: what is stored, sent, exported or typed into a field is unchanged ("YYYY-MM-DD", IsoDay, IsoStamp).
-- The change to or from summer time between now and a shown time is not seen (that time is an hour off). Lua 5.1.
--
--   Dates.Offset()          seconds from the server time to the realm's clock, nil without a realm clock
--   Dates.Day(t)            a server time -> its day on the realm's calendar
--   Dates.Time(t)           a server time -> day and time of day, realm
--   Dates.Clock(t)          a server time -> time of day, realm
--   Dates.Stamp(stamp)      a calendar start (the realm's clock read as UTC, Calendar.Stamp) -> day and time of day
--   Dates.UtcDay(t)         a time that stands for a whole UTC day (a day number turned into seconds) -> that day
--   Dates.Ymd(day)          a stored day YYYYMMDD -> the day
--   Dates.IsoDay(day), Dates.IsoStamp(stamp)     the form of the input fields and the exports, never localised
--   Dates.Left(seconds)     "3 d 4 h" / "5 h 20 min" / "12 min": the time left, rounded up to the minute
--   Dates.Age(seconds)      "just now" / "5 min ago" / "3 h ago" / "3 d ago" / "4 mo ago" / "2 y ago" (SPEC-11 §1.2)
--   Dates.RealmTip(t), Dates.StampTip(stamp)     the tooltip line, nil when there is nothing to say
--   Dates.ColumnTip()       the header tooltip of a column of realm times, nil without a realm clock
--   Dates.Noted(text, t), Dates.StampNoted(text, stamp)    `text` for a surface without tooltips
--   Dates.HoverTip(frame, source)    a table row's tooltip: source(row.data) gives its lines, or nil to leave it
local ADDON_NAME, ns = ...
ns = ns or {}
local type, floor, abs = type, math.floor, math.abs

local Dates = {}
ns.Dates = Dates
ns.modules = ns.modules or {}
ns.modules.Dates = Dates
if ns.addon then ns.addon.Dates = Dates end   -- also reachable from tests

local DAY = 86400
local STEP = 900              -- every time zone is a whole number of quarter hours
local MAX_OFFSET = 15 * 3600  -- further than any time zone: the calendar answered something else

local function serverTime() return ns.Compat and ns.Compat.ServerTime() or time() end

-- Days from 1970-01-01 of a civil date, so that this file needs nothing of Data/.
local function stampOf(y, m, d, h, mi)
	if m <= 2 then y = y - 1 end
	local era = floor(y / 400)
	local yoe = y - era * 400
	local doy = floor((153 * ((m + 9) % 12) + 2) / 5) + d - 1
	local days = era * 146097 + yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy - 719468
	return days * DAY + h * 3600 + mi * 60
end

function Dates.Offset()
	local t = ns.Compat and ns.Compat.RealmTime and ns.Compat.RealmTime()
	if not t then return nil end
	local offset = floor((stampOf(t.year, t.month, t.day, t.hour, t.minute) - serverTime()) / STEP + 0.5) * STEP
	if abs(offset) > MAX_OFFSET then return nil end
	return offset
end

---------------------------------------------------------------------------------------------------------------------
-- The parts of a moment and their texts
---------------------------------------------------------------------------------------------------------------------
local function parts(fmt, t)
	local p = date(fmt, t)
	return type(p) == "table" and p or nil
end

-- The realm's calendar at the server time `t`; the computer's when there is no realm clock.
local function realmParts(t)
	local offset = Dates.Offset()
	if offset then return parts("!*t", t + offset) end
	return parts("*t", t)
end

local function dayOf(p)
	local f = ns.L["DATE_FORMAT"]
	local map = { y = ("%04d"):format(p.year), m = ("%02d"):format(p.month), d = ("%02d"):format(p.day) }
	return (f:gsub("{([ymd])}", map))
end

local function clockOf(p) return ("%02d:%02d"):format(p.hour, p.min) end
local function timeOf(p) return dayOf(p) .. " " .. clockOf(p) end

local function show(p, text) return p and text(p) or "?" end

function Dates.Day(t) if type(t) ~= "number" then return "?" end return show(realmParts(t), dayOf) end
function Dates.Time(t) if type(t) ~= "number" then return "?" end return show(realmParts(t), timeOf) end
function Dates.Clock(t) if type(t) ~= "number" then return "?" end return show(realmParts(t), clockOf) end
function Dates.Stamp(stamp) if type(stamp) ~= "number" then return "?" end return show(parts("!*t", stamp), timeOf) end
function Dates.UtcDay(t) if type(t) ~= "number" then return "?" end return show(parts("!*t", t), dayOf) end

local function split(day) return floor(day / 10000), floor(day / 100) % 100, day % 100 end

function Dates.Ymd(day)
	if type(day) ~= "number" then return "?" end
	local y, m, d = split(day)
	return dayOf({ year = y, month = m, day = d })
end

function Dates.IsoDay(day)
	if type(day) ~= "number" then return "?" end
	return ("%04d-%02d-%02d"):format(split(day))
end

function Dates.IsoStamp(stamp)
	if type(stamp) ~= "number" then return "?" end
	local p = parts("!*t", stamp)
	if not p then return "?" end
	return ("%04d-%02d-%02d %02d:%02d"):format(p.year, p.month, p.day, p.hour, p.min)
end

---------------------------------------------------------------------------------------------------------------------
-- Ages
---------------------------------------------------------------------------------------------------------------------
function Dates.Age(seconds)
	local L = ns.L
	if type(seconds) ~= "number" or seconds < 60 then return L["AGO_NOW"] end
	if seconds < 3600 then return L["AGO_MINUTES"]:format(floor(seconds / 60)) end
	if seconds < DAY then return L["AGO_HOURS"]:format(floor(seconds / 3600)) end
	local days = floor(seconds / DAY)
	if days < 60 then return L["AGO_DAYS"]:format(days) end
	if days < 730 then return L["AGO_MONTHS"]:format(floor(days / 30)) end
	return L["AGO_YEARS"]:format(floor(days / 365))
end

-- "3 d 4 h", "5 h 20 min", "12 min": the time left, rounded up to the minute.
function Dates.Left(seconds)
	local L = ns.L
	local m = floor((math.max(0, seconds or 0) + 59) / 60)
	if m >= 1440 then return L["TMR_DAYS"]:format(floor(m / 1440), floor((m % 1440) / 60)) end
	if m >= 60 then return L["TMR_HOURS"]:format(floor(m / 60), m % 60) end
	return L["TMR_MINUTES"]:format(m)
end

---------------------------------------------------------------------------------------------------------------------
-- "Realm time"
---------------------------------------------------------------------------------------------------------------------
-- The computer's time for the server time `t` when it reads differently from the realm's `shown`: the time of day
-- alone on the same day, else with the day.
local function yours(t, shown)
	local here = parts("*t", t)
	if not (here and shown) or timeOf(here) == timeOf(shown) then return nil end
	return dayOf(here) == dayOf(shown) and clockOf(here) or timeOf(here)
end

local function otherTime(t)
	local offset = type(t) == "number" and Dates.Offset()
	if not offset then return nil end
	return yours(t, parts("!*t", t + offset))
end

local function otherStampTime(stamp)
	local offset = type(stamp) == "number" and Dates.Offset()
	if not offset then return nil end
	return yours(stamp - offset, parts("!*t", stamp))
end

local function tipLine(other)
	if other then return ns.L["DATE_REALM_YOURS"]:format(other) end
	return ns.L["DATE_REALM"]
end

function Dates.RealmTip(t)
	if type(t) ~= "number" or not Dates.Offset() then return nil end
	return tipLine(otherTime(t))
end

-- A calendar start is the realm's time whether or not the client tells the realm's clock.
function Dates.StampTip(stamp)
	if type(stamp) ~= "number" then return nil end
	return tipLine(otherStampTime(stamp))
end

function Dates.ColumnTip()
	if not Dates.Offset() then return nil end
	return ns.L["DATE_REALM"]
end

function Dates.Noted(text, t)
	if otherTime(t) then return ns.L["DATE_REALM_SHORT"]:format(text) end
	return text
end

function Dates.StampNoted(text, stamp)
	if otherStampTime(stamp) then return ns.L["DATE_REALM_SHORT"]:format(text) end
	return text
end

function Dates.HoverTip(frame, source)
	frame:HookScript("OnEnter", function(self)
		local tip = self.data and source(self.data)
		if tip then ns.Widgets.Tooltip.Show(self, tip, "BOTTOM") end
	end)
	frame:HookScript("OnLeave", function() ns.Widgets.Tooltip.Hide() end)
end
