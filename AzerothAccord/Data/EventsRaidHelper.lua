-- EventsRaidHelper: the paste of a Raid-Helper export makes an official guild event (M32.11; SPEC-30 §10.2, Q294). Lua 5.1. Only with the switch
-- `schedule` on and on the new engine (GuildEvents.Enabled), and only for who may make official events. Off in every version until M32.7b.
--
-- The reader (Data/RaidHelperText.lua) and the matching (Data/RaidHelper.lua: the Discord name of the contacts, a character's name, a hand match,
-- the character of the account) are the old ones, as they are. What changes is the end: no write into the game calendar, no record of `raidev`.
--   Paste        ER.Check(text, opts) -> preview, event | nil, reason   (RaidHelper:Preview: title, start, who matched, who did not)
--   The event    the officer's form (UI/ScheduleFormModel.lua FM.FromRaidHelper) is filled with the title and the time, and the officer says where; the
--                event is made by the form, as any official event, by GuildEvents:Create. Nothing is written before that click.
--   From Discord the matched sign-ups go with the line-up record of the new event, in its field `h` (SPEC-30 §6.1): "<answer><role><character>" for
--                each, answer c coming, l late, t tentative, r reserve (the bench), n not coming (absence). One record, the officer's (EVT-06: nobody
--                writes another's answer). They are not places and not answers: they show as *From Discord* until the player answers in Accord, and an
--                organiser can place them (UI/ScheduleLineupModel.lua).
--   Hand match   ER.Learn(name, member): remembered on this computer only (SPEC-10 Q22), as before.
--   ER.Of(key) -> every one of `h`; ER.Unanswered(key, standing) -> who has no answer in Accord, in the order of the export.
-- Bus: none. Nothing here is sent but the line-up record.
local ADDON_NAME, ns = ...
ns = ns or {}
local ER = {}
ns.EventsRaidHelper, ns.modules = ER, ns.modules or {}
ns.modules.EventsRaidHelper = ER

local ipairs, pairs, type, sort = ipairs, pairs, type, table.sort

ER.MAX_BYTES = 960                 -- of the text `h`, so that a saved line-up of 40 places still fits its record (GuildEvents.BYTES.L)
ER.ANSWER = { signed = "c", late = "l", tentative = "t", bench = "r", absence = "n" }
ER.ROLE = { tank = "t", healer = "h", melee = "m", ranged = "r" }
ER.ORDER = { c = 1, l = 2, r = 3, t = 4, n = 5 }   -- when not all fit, the last are left out
ER.STATE = { c = "signed", l = "late", t = "tentative", r = "bench", n = "absence" }

local function GE() return ns.GuildEvents end
local function RH() return ns.RaidHelper end

-- Who may paste: who may make an official event of the guild.
function ER.Can()
	return GE() ~= nil and GE().Enabled() and GE().CanOfficial() == true
end

-- Reads a pasted text and says what it would make: the preview of RaidHelper:Preview, and the parsed event. Or nil and a reason ("off", "officer",
-- a reason of the reader: "empty", "broken", ..., or "title", "start").
function ER.Check(text, opts)
	if not (GE() and GE().Enabled()) then return nil, "off" end
	if not ER.Can() then return nil, "officer" end
	local event, why = ns.RaidHelperText.Parse(text)
	if not event then return nil, why end
	local preview, reason = RH():Preview(event, opts)
	if not preview then return nil, reason end
	return preview, event
end

-- The title of the new event: the export's, without the doubled bars of the game's escape codes, and as long as an event's title may be.
function ER.Title(title)
	local s = tostring(title or ""):gsub("||", "|"):gsub("|", ""):gsub("%c", " ")
	s = s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local n, i = 0, 1
	while i <= #s do
		local b = s:byte(i)
		local size = b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1
		n = n + 1
		if n > GE().TITLE_MAX then return (s:sub(1, i - 1):gsub(" +$", "")) end
		i = i + size
	end
	return s
end

-- The role letter of a matched sign-up: the one of the export, else the first that its class allows, else melee.
local function letter(s)
	if s.role and ER.ROLE[s.role] then return ER.ROLE[s.role] end
	local member = ns.Roster and ns.Roster:ByGUID(s.guid)
	local tree = member and ns.Specs.Of(member.classFile)[1]
	return tree and ER.ROLE[tree.roles[1]] or "m"
end

-- The text `h` of a preview: { text, n (the entries), left (matched members that did not fit) } or nil without anybody.
function ER.Discord(preview)
	local list = {}
	for i, s in ipairs(preview.signups) do
		local answer = ER.ANSWER[s.state]
		local char = type(s.guid) == "string" and s.guid:match("^Player%-(%d+%-%x+)$")
		if answer and char then list[#list + 1] = { answer = answer, role = letter(s), char = char, at = i } end
	end
	sort(list, function(a, b)
		if a.answer ~= b.answer then return ER.ORDER[a.answer] < ER.ORDER[b.answer] end
		return a.at < b.at
	end)
	local out, size = {}, 0
	for _, one in ipairs(list) do
		local part = one.answer .. one.role .. one.char
		if size + #part + 1 > ER.MAX_BYTES then break end
		out[#out + 1], size = part, size + #part + 1
	end
	if #out == 0 then return nil end
	return table.concat(out, " "), #out, #list - #out
end

-- The line-up record of a new event, with `text` as what was said on Discord and no place given: the officer's own record, one for the whole paste.
-- Returns the record, or nil and a reason of GuildEvents:SaveLineup.
function ER.Attach(key, text)
	return GE():SaveLineup(key, "", text)
end

-- A hand match of a name that matched nobody, kept on this computer only. Returns true, or false and a reason ("name", "member", "off").
function ER.Learn(name, memberName)
	if not ER.Can() then return false, "officer" end
	return RH().Learn(name, memberName)
end

---------------------------------------------------------------------------------------------------------------------
-- Reading it back
---------------------------------------------------------------------------------------------------------------------
-- What the line-up record of an event says was answered on Discord: { { answer, role, char, state } } in the order of the export, or an empty list.
function ER.Of(key)
	local out = {}
	local rec = GE():Lineup(key)
	for _, one in ipairs(rec and rec.h and GE().Discord(rec.h) or {}) do
		out[#out + 1] = { answer = one.answer, role = one.role, char = one.char, state = ER.STATE[one.answer] }
	end
	return out
end

-- char -> the entry, for everybody that the line-up record says was answered for on Discord (also who has answered here since).
function ER.Told(key)
	local out = {}
	for _, one in ipairs(ER.Of(key)) do out[one.char] = one end
	return out
end

-- Who was answered for on Discord and has not answered in Accord (with any character of their account, whatever they said), and is still in the
-- guild: the same list, without the others. `standing`: GuildEvents:Standing(key), which says who has a sign-up.
function ER.Unanswered(key, standing)
	local out = {}
	local said = {}
	for char, row in pairs(standing and standing.rows or {}) do
		if row.rec then said[RH().AccountKey(char)] = true end
	end
	for _, one in ipairs(ER.Of(key)) do
		if not said[RH().AccountKey(one.char)] and ns.Store:MemberByGUID(one.char) then out[#out + 1] = one end
	end
	return out
end

if ns.addon then ns.addon.EventsRaidHelper = ER end
