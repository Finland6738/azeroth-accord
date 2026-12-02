-- ProfileEnums: the closed lists of the public guild profile (SPEC-25 §3.1, SPEC-10 Q149, Q151), in one file. Lua 5.1
-- (no bit operators: masks use arithmetic).
-- Adapted from Azeroth Guild Finder (Data/Enums.lua, its SPEC-03 §5 and ADR 0012), same owner, GPL-3.0 (ADR 0018): the
-- same ids, so a profile reads like a Guild Finder listing. The ids written here travel in the profile and are stored:
-- an index is never reused or renumbered. The labels are Accord's keys GPROF_* (Locale/enUS.lua, itIT.lua): what travels
-- is a number, shown in the language of who looks (Q149).
local ADDON_NAME, ns = ...
ns = ns or {}
local E = {}
ns.ProfileEnums, ns.modules = E, ns.modules or {}
ns.modules.ProfileEnums = E

local type, pairs, ipairs, floor = type, pairs, ipairs, math.floor

---------------------------------------------------------------------------------------------------------------------
-- Languages: one bit each; `lang1` (the main one) is the index, `lang` the mask of all of them.
---------------------------------------------------------------------------------------------------------------------
E.LANGUAGES = {   -- index = position; label key GPROF_LANG_<KEY>, short GPROF_LANG_SHORT_<KEY>
	{ key = "en" }, { key = "de" }, { key = "fr" }, { key = "es" }, { key = "it" },
	{ key = "pt" }, { key = "ru" }, { key = "pl" }, { key = "other" },
	-- #406 (owner, 2026-12-02): twenty more, appended so that no index moves; Tagalog and Filipino are one entry
	{ key = "sv" }, { key = "da" }, { key = "no" }, { key = "fi" }, { key = "nl" },
	{ key = "uk" }, { key = "tr" }, { key = "cs" }, { key = "sk" }, { key = "ro" },
	{ key = "el" }, { key = "fil" }, { key = "bg" }, { key = "sr" }, { key = "hr" },
	{ key = "ms" }, { key = "id" }, { key = "ja" }, { key = "sl" }, { key = "vi" },
}
E.LANGUAGE_COUNT = #E.LANGUAGES
E.LANGUAGE_MASK = 2 ^ E.LANGUAGE_COUNT - 1   -- 536870911 (29 bits; 511 up to 0.23)
E.OTHER_LANGUAGE = 9
-- The game's locale -> the language index it speaks (the editor shows that one first, #395).
E.CLIENT_LANGUAGE = { enUS = 1, enGB = 1, deDE = 2, frFR = 3, esES = 4, esMX = 4, itIT = 5, ptBR = 6, ptPT = 6, ruRU = 7 }

-- The bit value of language index i (1 -> 1, 2 -> 2, 3 -> 4, ...); nil for an invalid index.
function E.LanguageBit(i)
	if type(i) ~= "number" or i ~= floor(i) or i < 1 or i > E.LANGUAGE_COUNT then return nil end
	return 2 ^ (i - 1)
end

-- true when language i is in `mask`.
function E.HasLanguage(mask, i)
	local bit = E.LanguageBit(i)
	return bit ~= nil and type(mask) == "number" and floor(mask / bit) % 2 == 1
end

-- The languages in the order the editor and the page show them (#395, #406): the language of the game first, then the
-- others by their name in the language of who looks, "Other" last. `locale` defaults to the game's.
function E.LanguageOrder(locale)
	if locale == nil and type(GetLocale) == "function" then locale = GetLocale() end
	local first = E.CLIENT_LANGUAGE[locale]
	local list = {}
	for i = 1, E.LANGUAGE_COUNT do
		if i ~= first and i ~= E.OTHER_LANGUAGE then list[#list + 1] = i end
	end
	table.sort(list, function(a, b)
		local la, lb = E.LanguageLabel(a) or "", E.LanguageLabel(b) or ""
		if la ~= lb then return la < lb end
		return a < b
	end)
	if first then table.insert(list, 1, first) end
	list[#list + 1] = E.OTHER_LANGUAGE
	return list
end

-- The languages of `mask`, in the order of E.LanguageOrder.
function E.LanguagesOf(mask, locale)
	local out = {}
	for _, i in ipairs(E.LanguageOrder(locale)) do
		if E.HasLanguage(mask, i) then out[#out + 1] = i end
	end
	return out
end

-- The lowest language of `mask` (the `lang1` older clients still read, #395 Q4), or nil.
function E.LowestLanguage(mask)
	for i = 1, E.LANGUAGE_COUNT do
		if E.HasLanguage(mask, i) then return i end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Activities (`tags`, 1 to 3 per guild, in order of importance). Index stable forever; label key GPROF_ACT_<id>.
-- `verify`: to be confirmed against the content really present on Forever (SPEC-10 Q157): the editor does not offer it
-- (E.Offered) until the checklist of M20.6 says so; a profile that carries it is still valid and shown.
---------------------------------------------------------------------------------------------------------------------
E.ACTIVITIES = {
	{ id = 1, key = "raids" }, { id = 2, key = "dungeons" }, { id = 3, key = "leveling" },
	{ id = 4, key = "questing" }, { id = 5, key = "battlegrounds" }, { id = 6, key = "worldpvp" },
	{ id = 7, key = "professions" }, { id = 8, key = "trading" }, { id = 9, key = "collecting" },
	{ id = 10, key = "roleplay" }, { id = 11, key = "social" }, { id = 12, key = "events" },
	{ id = 13, key = "housing", verify = true },
}
E.ACTIVITY_COUNT = #E.ACTIVITIES
E.MAX_TAGS = 3

-- The kind of each activity, for the colour of its badge on the guild page (#397, SPEC-10 Q245): PvE, PvP, the economy,
-- the social life. The icon of each is GuildPageModel.ACTIVITY_ICONS (docs/specs/ui-icons.md, `activity`).
E.ACTIVITY_KIND = { raids = "pve", dungeons = "pve", leveling = "pve", questing = "pve", battlegrounds = "pvp",
	worldpvp = "pvp", professions = "economy", trading = "economy", collecting = "economy", roleplay = "social",
	social = "social", events = "social", housing = "social" }

-- The key of an activity id ("raids"), or nil.
function E.ActivityKey(id)
	local a = E.IsActivity(id) and E.ACTIVITIES[id] or nil
	return a and a.key or nil
end

function E.IsActivity(id)
	return type(id) == "number" and id == floor(id) and id >= 1 and id <= E.ACTIVITY_COUNT
end

-- The activities the editor offers, in order: every one without `verify` (SPEC-10 Q157).
function E.Offered()
	local out = {}
	for _, a in ipairs(E.ACTIVITIES) do
		if not a.verify then out[#out + 1] = a.id end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Commitment (`pace`, required): the guild's commitment, not permadeath. Label keys GPROF_PACE_<id>, tooltip GPROF_PACE_<id>_TIP.
---------------------------------------------------------------------------------------------------------------------
E.PACE = { CASUAL = 1, SOFTCORE = 2, HARDCORE = 3 }
E.PACE_COUNT = 3

function E.IsPace(v)
	return type(v) == "number" and v == floor(v) and v >= 1 and v <= E.PACE_COUNT
end

---------------------------------------------------------------------------------------------------------------------
-- Recruiting state (`rec`): closed / open / only some classes or roles. Label keys GPROF_REC_<n>.
---------------------------------------------------------------------------------------------------------------------
E.RECRUITING = { CLOSED = 0, OPEN = 1, SOME = 2 }
-- The badge of each state (#395, owner 2026-12-02): green open, yellow open to some classes or roles, red closed. The
-- word and the icon always go with the colour (ProfileEditorModel.STATUS_ICONS).
E.RECRUITING_TONE = { [0] = "err", [1] = "ok", [2] = "warn" }

---------------------------------------------------------------------------------------------------------------------
-- Roles: bit masks (Tank 1, Healer 2, Melee DPS 4, Ranged DPS 8), Guild Finder's four (SPEC-10 Q151). Label keys
-- GPROF_ROLE_<KEY>. For the comparison with the character, Melee and Ranged both count as Accord's DPS (E.AccordRole).
---------------------------------------------------------------------------------------------------------------------
E.ROLES = {
	{ bit = 1, key = "tank" }, { bit = 2, key = "healer" }, { bit = 4, key = "melee" }, { bit = 8, key = "ranged" },
}
E.ROLE = { TANK = 1, HEALER = 2, MELEE = 4, RANGED = 8 }
E.ROLE_MASK = 15
-- The three roles of the editor and the page (#395): Tank, Healer and DPS; DPS stands for Melee and Ranged together (the
-- record keeps the four bits of Guild Finder, Q151).
E.ROLE_GROUPS = { { key = "tank", mask = 1 }, { key = "healer", mask = 2 }, { key = "damage", mask = 4 + 8 } }

-- Intersection of two masks (0..15), without bit operators.
function E.MaskAnd(a, b)
	local r, bit = 0, 1
	for _ = 1, 4 do
		if floor(a / bit) % 2 == 1 and floor(b / bit) % 2 == 1 then r = r + bit end
		bit = bit * 2
	end
	return r
end

-- true when the role bit `bit` is set in `mask`.
function E.HasRole(mask, bit)
	return type(mask) == "number" and type(bit) == "number" and floor(mask / bit) % 2 == 1
end

-- The mask as a list of bits, in role order.
function E.RoleList(mask)
	local list = {}
	for _, r in ipairs(E.ROLES) do
		if E.HasRole(mask, r.bit) then list[#list + 1] = r.bit end
	end
	return list
end

-- The role of Accord's group finder (M18: "tank", "healer", "dps") a role bit stands for (Q151).
function E.AccordRole(bit)
	if bit == 1 then return "tank" elseif bit == 2 then return "healer" elseif bit == 4 or bit == 8 then return "dps" end
	return nil
end

-- A role mask as a number 1..15 (integer); nil otherwise.
function E.IsRoleMask(v)
	return type(v) == "number" and v == floor(v) and v >= 1 and v <= E.ROLE_MASK
end

---------------------------------------------------------------------------------------------------------------------
-- Classes: ids as in the client (C_CreatureInfo.GetClassInfo). The list is read from the client through Compat; the
-- static one below is the fallback and the source of the role table. A class the table does not know allows every
-- role (a client newer than this file must not lose data).
---------------------------------------------------------------------------------------------------------------------
-- classID -> { key, roles = valid role mask }. Combinations to be confirmed with Forever's content [verify].
E.CLASS_ROLES = {
	[1] = { key = "WARRIOR", roles = 1 + 4 },
	[2] = { key = "PALADIN", roles = 1 + 2 + 4 },
	[3] = { key = "HUNTER", roles = 8 },
	[4] = { key = "ROGUE", roles = 4 },
	[5] = { key = "PRIEST", roles = 2 + 8 },
	[7] = { key = "SHAMAN", roles = 2 + 4 + 8 },
	[8] = { key = "MAGE", roles = 8 },
	[9] = { key = "WARLOCK", roles = 8 },
	[11] = { key = "DRUID", roles = 1 + 2 + 4 + 8 },
}
E.FALLBACK_CLASSES = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }

-- Faction restriction [verify on Forever]: Paladin is Alliance only, Shaman Horde only (original game).
E.CLASS_FACTION = { [2] = "Alliance", [7] = "Horde" }
E.FACTIONS = { Alliance = true, Horde = true }

-- Valid role mask of a class (15 for an unknown class).
function E.ValidRoles(classID)
	local c = E.CLASS_ROLES[classID]
	return c and c.roles or E.ROLE_MASK
end

-- `mask` reduced to the roles `classID` can play; classID 0 means any class (only the mask range is applied).
function E.FilterRoles(classID, mask)
	if type(mask) ~= "number" then return 0 end
	mask = floor(mask) % 16
	if classID == 0 then return mask end
	return E.MaskAnd(mask, E.ValidRoles(classID))
end

-- The playable class ids, ascending: from the client through Compat, else the static list.
function E.ClassIds()
	local compat = ns.Compat
	local list = compat and compat.Classes and compat.Classes()
	local ids = {}
	if list then
		for _, c in ipairs(list) do ids[#ids + 1] = c.id end
	else
		for _, id in ipairs(E.FALLBACK_CLASSES) do ids[#ids + 1] = id end
	end
	return ids
end

-- true when this class can be played by `faction` ("Alliance" | "Horde"); an unknown faction restricts nothing.
function E.ClassInFaction(classID, faction)
	local only = E.CLASS_FACTION[classID]
	if not only or not E.FACTIONS[faction] then return true end
	return only == faction
end

-- The class ids offered to a faction (editor and filters), ascending.
function E.ClassesForFaction(faction)
	local out = {}
	for _, id in ipairs(E.ClassIds()) do
		if E.ClassInFaction(id, faction) then out[#out + 1] = id end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Labels (AceLocale keys GPROF_*; the key itself when the locale lacks it)
---------------------------------------------------------------------------------------------------------------------
local function L(key)
	local locale = ns.L
	if not locale then return key end
	local v = locale[key]
	return v or key
end

function E.LanguageLabel(i) local l = E.LANGUAGES[i] return l and L("GPROF_LANG_" .. l.key:upper()) or nil end
function E.LanguageShort(i) local l = E.LANGUAGES[i] return l and L("GPROF_LANG_SHORT_" .. l.key:upper()) or nil end
function E.ActivityLabel(id) return E.IsActivity(id) and L("GPROF_ACT_" .. id) or nil end
function E.PaceLabel(v) return E.IsPace(v) and L("GPROF_PACE_" .. v) or nil end
function E.PaceTip(v) return E.IsPace(v) and L("GPROF_PACE_" .. v .. "_TIP") or nil end
function E.RecruitingLabel(v)
	return (v == 0 or v == 1 or v == 2) and L("GPROF_REC_" .. v) or nil
end
function E.RoleLabel(bit)
	for _, r in ipairs(E.ROLES) do
		if r.bit == bit then return L("GPROF_ROLE_" .. r.key:upper()) end
	end
	return nil
end
-- Class name: the client's own (localized) name, else Accord's name of the class file.
function E.ClassLabel(classID)
	local compat = ns.Compat
	local list = compat and compat.Classes and compat.Classes()
	if list then
		for _, c in ipairs(list) do
			if c.id == classID and c.name then return c.name end
		end
	end
	local c = E.CLASS_ROLES[classID]
	if not c then return nil end
	local R = ns.Roster
	return R and R.ClassName and R.ClassName(c.key) or c.key
end

if ns.addon then ns.addon.ProfileEnums = E end
