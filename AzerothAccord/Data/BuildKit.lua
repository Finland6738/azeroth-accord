-- BuildKit: the set `buildkit` of the Builds destination, the gear sets (M18.10), stat priorities (M18.11) and guides
-- (M18.12) (SPEC-24 §7, §8.3, BKT-01..BKT-14; ADR 0034). Lua 5.1.
--
-- One set of the guild with a summary kind of its own (`bk`, `bkb`, author key "[" .. GUID), asked for and answered on
-- GUILD like the handbook, never pushed (Net/Sync.lua, SPEC-24 §7.6). Written only by the Guild Master and the officers
-- (BKT-09, NET-12 `authorAny`): any officer edits any record.
--   S:<CLS>:<SPEC>:<ctx>   a gear set, one per class, spec and content (ctx raid | pvp | level, never dungeon):
--                          { title, note, g = { "<slot>:<item>[,<alt>[,<alt>]][:<note>]", ... } } or { del = true }
--   P:<CLS>:<SPEC>:<ctx>   a stat priority (M18.11), one per class, spec and content:
--                          { note, s = { "<key>[<rel>][:<note>]", ... } } or { del = true }; <rel> (">", ">=", "=") is the
--                          relation with the next stat, missing on the last only (SPEC-24 §7.3)
--   G:<n>                  a guide (M18.12), n the second it was created (two in one second take the next number):
--                          { cls, spec (a spec key or ALL), ctx (raid | pvp | level | all), title, body, order, created }
--                          or { del = true }; the body is the handbook's text (Data/HandbookText.lua) without links or
--                          web addresses (SPEC-24 §10.1, Q118); cls, ctx and created never change (BKT-11); a removed
--                          guide is forgotten after 30 days (BKT-12)
--                          Guides are in no summary: a client asks an officer for the guides of the class the Guides
--                          page shows (Sync:RequestGuides, by WHISPER; SPEC-24 §7.7); a guide saved goes once on GUILD
-- Records hold item IDs and stat keys only (BKT-03): names, qualities, icons and tooltips come from the client when
-- shown, the stat names from the client's global strings (BuildKit.StatName). A guide holds the officers' own text.
-- "You have it" (§8.3, BKT-07) is computed here from the inventory of M13.4 and its worn part, on this computer only:
-- it never enters a record, a summary or a message.
-- Accord never equips, moves or uses an item (BKT-01): nothing here or in UI/Gear.lua calls the game's equip calls.
--
--   BuildKit.Enabled()                      the switch `buildkit` and the guild's builds
--   BuildKit.GearId(cls, spec, ctx), BuildKit.PrioId(cls, spec, ctx), BuildKit.Parse(id) -> kind, cls, spec, ctx
--   BuildKit.ParseSlot(text) -> { slot, item, alts, note } | nil, BuildKit.SlotText(entry)
--   BuildKit.ParseStat(text) -> { key, rel, note } | nil, BuildKit.StatText(entry)
--   BuildKit.Owner(rec), BuildKit.Within(rec), BuildKit.ValidGear(rec), BuildKit.ValidPrio(rec)
--   BuildKit:CanWrite()                     true for an officer
--   BuildKit:Gear(cls, spec, ctx)           { rec, slots = { [slot] = entry } } of a live gear set, or nil
--   BuildKit:GearCount(filter)              live gear sets matching { cls, spec, ctx }
--   BuildKit:SaveGear(cls, spec, ctx, f, baseRev)   officers; f = { title, note, slots = { [slot] = { item, alts, note } } };
--                                           the record, or nil and why: "off", "guild", "demo", "authority", "rate",
--                                           "class", "spec", "context", "title", "note", "lines", "slot", "item",
--                                           "twice" (an item twice in one slot), "slotnote", "empty", "size", "changed"
--                                           (another officer saved meanwhile: the third value is that author)
--   BuildKit:RemoveGear(cls, spec, ctx, baseRev)    officers; the record, or nil and why ("missing")
--   BuildKit:Prio(cls, spec, ctx)           { rec, rows = { { key, rel, note } } } of a live stat priority, or nil
--   BuildKit:PrioRecord(cls, spec, ctx), BuildKit:PrioCount(filter)
--   BuildKit:SavePrio(cls, spec, ctx, f, baseRev)   officers; f = { note, rows = { { key, rel, note } } } in order (the
--                                           last row's relation is dropped); nil and why: the reasons of SaveGear and
--                                           "stat" (a key not in BuildKit.STATS), "twice", "relation", "statnote",
--                                           "many" (more than STATS_MAX)
--   BuildKit:RemovePrio(cls, spec, ctx, baseRev)
--   BuildKit.HasAddress(text)               true when a text holds a web address (Q118)
--   BuildKit.ValidGuide(rec), BuildKit.Transition(held, rec), BuildKit.Expired(rec, t)
--   BuildKit:Guide(id)                      the live guide record, or nil
--   BuildKit:Guides(filter)                 the live guides shown for { cls, spec, ctx } (spec and ctx also match ALL /
--                                           all; spec ALL in the filter: every spec), sorted by order, title, id; the
--                                           guides over the guild's limits are left out (BKT-14)
--   BuildKit:GuideCount(filter), BuildKit:GuidesOver()   live guides; those over the limits (kept, not shown)
--   BuildKit:CheckGuide(id, f) -> { title, body, total, reason }   what stops a save before it is tried: reason nil,
--                                           "title_empty", "title", "body", "address", "limit", "total"
--   BuildKit:SaveGuide(id, f, baseRev)      officers; id nil for a new guide; f = { cls, spec, ctx, title, body, order };
--                                           nil and why: the reasons of SaveGear, CheckGuide's, "order", "locked"
--                                           (class or content of a guide changed), "missing"
--   BuildKit:RemoveGuide(id, baseRev)
--   BuildKit.StatName(key)                  the client's name of a stat, else Accord's, else the key itself (§9.1)
--   BuildKit.FitsSlot(item, slot)           false when the client says the item goes elsewhere, else true
--   BuildKit:Have(item) -> { mine = "equipped" | "bags" | "bank" | "mail" | "account" | nil, on = { names }, age }
--   BuildKit:HaveCount(gear) -> n, total    slots whose item or an alternative the connected character has
-- Switch: Core/Features.lua "buildkit" (needs "community") and the guild's builds. No local data of its own (M18.10-M18.12).
-- Bus: BUILDKIT_CHANGED(id).
local ADDON_NAME, ns = ...
ns = ns or {}
local BK = {}
ns.BuildKit, ns.modules = BK, ns.modules or {}
ns.modules.BuildKit = BK

local type, pairs, ipairs, tostring, tonumber, floor = type, pairs, ipairs, tostring, tonumber, math.floor
local sort, concat = table.sort, table.concat
local HOUR, DAY = 3600, 86400

BK.SET = "buildkit"
BK.WRITERS = "officers"            -- who writes (BKT-09): the Guild Master and the officers
BK.CONTEXTS = { "raid", "pvp", "level" }
BK.TITLE_MAX = 40
BK.NOTE_MAX = 300
BK.LINES_MAX = 6
BK.SLOT_NOTE_MAX = 32              -- the officer's short note of a slot ("Ragnaros", "Crafted: Blacksmithing")
BK.ALTS = 2                        -- alternatives per slot
BK.ITEM_MAX = 9999999
BK.GEAR_BYTES = 2048               -- the limit of a gear set (SPEC-24 §7.2, measured in Tests/test_buildkit.lua)
BK.WRITES_PER_HOUR = 30            -- revisions of one author (BKT-14), as the handbook
BK.PRIO_NOTE_MAX = 200             -- the note of a stat priority (SPEC-24 §7.3)
BK.PRIO_LINES_MAX = 4
BK.STATS_MAX = 12                  -- stats in one priority
BK.STAT_NOTE_MAX = 20              -- the short note of a row ("up to 9%", "cap 315")
BK.STAT_KEY_MAX = 12               -- a key a newer client may add: up to 12 capitals or digits
BK.PRIO_BYTES = 1024               -- the limit of a stat priority (SPEC-24 §7.3, measured in Tests/test_buildkit.lua)
BK.GUIDE_TITLE_MAX = 40            -- a guide (SPEC-24 §7.4, §7.5): its title, body and order
BK.GUIDE_BODY_MAX = 3000
BK.ORDER_MAX = 99
BK.GUIDE_BYTES = 4096              -- the limit of a guide record: the set's maxBytes (SPEC-24 §7.4)
BK.GUIDES_MAX = 40                 -- live guides of the guild
BK.GUIDES_PER_CLASS = 8            -- live guides of one class
BK.GUIDES_TOTAL = 48000            -- bytes of every live guide's body together
BK.GUIDE_KEEP_REMOVED = 30 * DAY   -- a removed guide is forgotten after this (BKT-12)
BK.ALL_SPECS = "ALL"               -- a guide for every spec of its class
BK.GUIDE_CONTEXTS = { "raid", "pvp", "level", "all" }   -- "all": every content
-- The endings of a word that make it a web address (SPEC-24 §10.1, SPEC-10 Q118).
BK.ADDRESS_ENDINGS = { "com", "net", "org", "gg", "io", "eu" }
-- The relation of a stat with the next one: more important, a little more important, as important (SPEC-24 §7.3).
BK.RELATIONS = { ">", ">=", "=" }
-- The fixed keys of the stats (SPEC-24 §9.1, SPEC-10 Q119), in the order of the menu of the editor.
BK.STATS = { "STR", "AGI", "STA", "INT", "SPI", "AP", "RAP", "CRIT", "HIT", "HASTE", "WSKILL", "DPS", "SP", "HEAL",
	"SCRIT", "SHIT", "MP5", "ARMOR", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKV", "RES" }
-- The game's global strings that name each stat, the first the client has wins (read at run time, BKT-02) [verify]:
-- none is in the API dump, which lists functions only. Accord's own word (BK_STAT_<key>) when none is there.
BK.STAT_GLOBALS = {
	STR = { "SPELL_STAT1_NAME", "ITEM_MOD_STRENGTH_SHORT" }, AGI = { "SPELL_STAT2_NAME", "ITEM_MOD_AGILITY_SHORT" },
	STA = { "SPELL_STAT3_NAME", "ITEM_MOD_STAMINA_SHORT" }, INT = { "SPELL_STAT4_NAME", "ITEM_MOD_INTELLECT_SHORT" },
	SPI = { "SPELL_STAT5_NAME", "ITEM_MOD_SPIRIT_SHORT" }, AP = { "ITEM_MOD_ATTACK_POWER_SHORT", "ATTACK_POWER" },
	RAP = { "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", "RANGED_ATTACK_POWER" },
	CRIT = { "ITEM_MOD_CRIT_RATING_SHORT", "STAT_CRITICAL_STRIKE" }, HIT = { "ITEM_MOD_HIT_RATING_SHORT" },
	HASTE = { "ITEM_MOD_HASTE_RATING_SHORT", "STAT_HASTE" }, WSKILL = { "WEAPON_SKILL" },
	DPS = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" }, SP = { "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SPELL_POWER_SHORT" },
	HEAL = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT" }, SCRIT = { "ITEM_MOD_CRIT_SPELL_RATING_SHORT" },
	SHIT = { "ITEM_MOD_HIT_SPELL_RATING_SHORT" }, MP5 = { "ITEM_MOD_MANA_REGENERATION_SHORT" }, ARMOR = { "ARMOR" },
	DEF = { "DEFENSE", "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT" }, DODGE = { "STAT_DODGE", "DODGE" },
	PARRY = { "STAT_PARRY", "PARRY" }, BLOCK = { "STAT_BLOCK", "BLOCK" }, BLOCKV = { "ITEM_MOD_BLOCK_VALUE_SHORT" },
	RES = { "RESISTANCE_LABEL" },
}
-- The game's equipment slots a gear set may fill (never 4 shirt nor 19 tabard), in the order of the character window:
-- the left column, the right column, then the weapons (SPEC-24 §8.1).
BK.SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
BK.LEFT = { 1, 2, 3, 15, 5, 9 }
BK.RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
BK.WEAPONS = { 16, 17, 18 }
-- The game's global strings of the slot names (read at run time, BKT-02) [verify]; Accord's text when one is missing.
BK.SLOT_GLOBALS = { [1] = "HEADSLOT", [2] = "NECKSLOT", [3] = "SHOULDERSLOT", [5] = "CHESTSLOT", [6] = "WAISTSLOT",
	[7] = "LEGSSLOT", [8] = "FEETSLOT", [9] = "WRISTSLOT", [10] = "HANDSSLOT", [11] = "FINGER0SLOT", [12] = "FINGER1SLOT",
	[13] = "TRINKET0SLOT", [14] = "TRINKET1SLOT", [15] = "BACKSLOT", [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT",
	[18] = "RANGEDSLOT" }
-- Where the client says an item goes (C_Item.GetItemInfoInstant's itemEquipLoc) -> the slots it fits.
BK.EQUIP_LOC = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
	INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
	INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
	INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
	INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }

local SLOT, CONTEXT, STAT, RELATION = {}, {}, {}, {}
for _, s in ipairs(BK.SLOTS) do SLOT[s] = true end
for _, k in ipairs(BK.STATS) do STAT[k] = true end
for _, r in ipairs(BK.RELATIONS) do RELATION[r] = true end
for _, c in ipairs(BK.CONTEXTS) do CONTEXT[c] = true end
local GEAR_FIELDS = { id = true, author = true, rev = true, time = true, title = true, note = true, g = true, del = true }
local PRIO_FIELDS = { id = true, author = true, rev = true, time = true, note = true, s = true, del = true }
local GUIDE_FIELDS = { id = true, author = true, rev = true, time = true, cls = true, spec = true, ctx = true,
	title = true, body = true, order = true, created = true, del = true }
local GUIDE_CONTEXT = {}
for _, c in ipairs(BK.GUIDE_CONTEXTS) do GUIDE_CONTEXT[c] = true end

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

function BK.Enabled()
	return ns.Features ~= nil and ns.Features.On("buildkit") and ns.Builds ~= nil and ns.Builds.Enabled() == true
end

---------------------------------------------------------------------------------------------------------------------
-- Ids and the text of a slot
---------------------------------------------------------------------------------------------------------------------
local function specOf(cls, spec)
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do   -- the trees and the builds' own specs
		if row.spec == spec then return true end
	end
	return false
end

function BK.GearId(cls, spec, ctx) return "S:" .. tostring(cls) .. ":" .. tostring(spec) .. ":" .. tostring(ctx) end
function BK.PrioId(cls, spec, ctx) return "P:" .. tostring(cls) .. ":" .. tostring(spec) .. ":" .. tostring(ctx) end
function BK.GuideId(n) return "G:" .. tostring(n) end

local KINDS = { S = "gear", P = "prio" }

-- The kind ("gear", "prio", "guide"), and for a gear set or a priority its class, spec and content, or nil. A guide's id
-- holds only its number: its class, spec and content are fields.
function BK.Parse(id)
	if type(id) ~= "string" then return nil end
	local n = id:match("^G:([1-9]%d*)$")
	if n and #n <= 12 then return "guide" end
	local k, cls, spec, ctx = id:match("^(%u):([%u_]+):([%u_]+):(%l+)$")   -- BEAST_MASTERY has an underscore
	if KINDS[k] and ns.Specs.Known(cls) and specOf(cls, spec) and CONTEXT[ctx] then return KINDS[k], cls, spec, ctx end
	return nil
end

local function item(v)
	local n = tonumber(v)
	if not (n and n == floor(n) and n >= 1 and n <= BK.ITEM_MAX) then return nil end
	if tostring(n) ~= v then return nil end   -- digits only, no leading zero or sign
	return n
end

local function cleanLine(v, max)
	return type(v) == "string" and #v <= max and not v:find("[%c|]") and v == ns.News.CleanLine(v)
end

-- One slot of a gear set: "<slot>:<item>[,<alt>[,<alt>]][:<note>]" -> { slot, item, alts, note }, or nil.
function BK.ParseSlot(text)
	if type(text) ~= "string" then return nil end
	local slot, items, rest = text:match("^(%d+):([%d,]+)(.*)$")
	slot = tonumber(slot)
	if not (slot and SLOT[slot] and tostring(slot) == text:match("^(%d+)")) then return nil end
	local note = ""
	if rest ~= "" then
		note = rest:match("^:(.+)$")
		if not (note and cleanLine(note, BK.SLOT_NOTE_MAX)) then return nil end
	end
	local list = {}
	for part in (items .. ","):gmatch("([^,]*),") do list[#list + 1] = part end
	if #list < 1 or #list > 1 + BK.ALTS then return nil end
	local seen, out = {}, {}
	for i, part in ipairs(list) do
		local n = item(part)
		if not n or seen[n] then return nil end   -- an item twice in one slot is refused (SPEC-24 §7.2)
		seen[n] = true
		out[i] = n
	end
	local alts = {}
	for i = 2, #out do alts[#alts + 1] = out[i] end
	return { slot = slot, item = out[1], alts = alts, note = note }
end

function BK.SlotText(e)
	local parts = { tostring(e.item) }
	for _, a in ipairs(e.alts or {}) do parts[#parts + 1] = tostring(a) end
	local text = e.slot .. ":" .. concat(parts, ",")
	if e.note and e.note ~= "" then text = text .. ":" .. e.note end
	return text
end

-- One row of a stat priority: "<key>[<rel>][:<note>]" -> { key, rel, note } (rel "" when none), or nil. A key this
-- client does not know is read as it is (a newer client may add one, SPEC-24 §9.1).
function BK.ParseStat(text)
	if type(text) ~= "string" then return nil end
	local key, rest = text:match("^(%u[%u%d]*)(.*)$")
	if not key or #key > BK.STAT_KEY_MAX then return nil end
	local rel = rest:match("^>=") or rest:match("^[>=]") or ""
	rest = rest:sub(#rel + 1)
	local note = ""
	if rest ~= "" then
		note = rest:match("^:(.+)$")
		if not (note and cleanLine(note, BK.STAT_NOTE_MAX)) then return nil end
	end
	return { key = key, rel = rel, note = note }
end

function BK.StatText(e)
	local text = e.key .. (e.rel or "")
	if e.note and e.note ~= "" then text = text .. ":" .. e.note end
	return text
end

local function lines(text)
	local n = 1
	for _ in text:gmatch("\n") do n = n + 1 end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Shape and trust (BKT-09..BKT-14): the rules Net/Store.lua applies
---------------------------------------------------------------------------------------------------------------------
function BK.ValidGear(rec)
	if type(rec) ~= "table" or BK.Parse(rec.id) ~= "gear" then return false end
	for k in pairs(rec) do if not GEAR_FIELDS[k] then return false end end
	if rec.del ~= nil then
		-- removed: no other field (BKT-12)
		return rec.del == true and rec.title == nil and rec.note == nil and rec.g == nil
	end
	if not cleanLine(rec.title, BK.TITLE_MAX) then return false end
	local note = rec.note
	if not (type(note) == "string" and #note <= BK.NOTE_MAX and note == ns.News.CleanBody(note)
		and lines(note) <= BK.LINES_MAX) then
		return false
	end
	if type(rec.g) ~= "table" or #rec.g < 1 or #rec.g > #BK.SLOTS then return false end
	local n, used = 0, {}
	for _ in pairs(rec.g) do n = n + 1 end
	if n ~= #rec.g then return false end
	for _, text in ipairs(rec.g) do
		local e = BK.ParseSlot(text)
		if not e or used[e.slot] then return false end
		used[e.slot] = true
	end
	return ns.Config.EstimateSize(rec) <= BK.GEAR_BYTES
end

function BK.ValidPrio(rec)
	if type(rec) ~= "table" or BK.Parse(rec.id) ~= "prio" then return false end
	for k in pairs(rec) do if not PRIO_FIELDS[k] then return false end end
	if rec.del ~= nil then
		return rec.del == true and rec.note == nil and rec.s == nil
	end
	local note = rec.note
	if not (type(note) == "string" and #note <= BK.PRIO_NOTE_MAX and note == ns.News.CleanBody(note)
		and lines(note) <= BK.PRIO_LINES_MAX) then
		return false
	end
	if type(rec.s) ~= "table" or #rec.s < 1 or #rec.s > BK.STATS_MAX then return false end
	local n, used = 0, {}
	for _ in pairs(rec.s) do n = n + 1 end
	if n ~= #rec.s then return false end
	for i, text in ipairs(rec.s) do
		local e = BK.ParseStat(text)
		if not e or used[e.key] then return false end
		-- a relation with the next stat on every row but the last, and none on the last
		if (i < #rec.s) ~= (e.rel ~= "") then return false end
		used[e.key] = true
	end
	return ns.Config.EstimateSize(rec) <= BK.PRIO_BYTES
end

-- True when `text` holds a web address (SPEC-24 §10.1, SPEC-10 Q118): "://", "www.", a word of the form
-- "name.domain/…", or a word that ends in .com, .net, .org, .gg, .io or .eu. "[[…]]" is no address: it stays text.
function BK.HasAddress(text)
	if type(text) ~= "string" then return false end
	local s = text:gsub("%u", function(c) return string.char(c:byte() + 32) end)
	if s:find("://", 1, true) or s:find("www.", 1, true) then return true end
	if s:find("[%w%-_]%.%a[%w%-]*/") then return true end
	s = " " .. s .. " "
	for _, ending in ipairs(BK.ADDRESS_ENDINGS) do
		if s:find("[%w%-_]%." .. ending .. "[^%w%-_]") then return true end
	end
	return false
end

local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end

-- A guide's text as it may be saved and shown (the handbook's cleaning, SPEC-15 §4.4).
local function guideText(v, title)
	local T, H = ns.HandbookText, ns.Handbook
	return type(v) == "string" and T ~= nil and H ~= nil and H.IsClean(v, not title) and v == T.Clean(v, title)
end

function BK.ValidGuide(rec)
	if type(rec) ~= "table" or BK.Parse(rec.id) ~= "guide" then return false end
	for k in pairs(rec) do if not GUIDE_FIELDS[k] then return false end end
	if rec.del ~= nil then
		-- removed: no other field (BKT-12)
		for k in pairs(GUIDE_FIELDS) do
			if rec[k] ~= nil and k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" and k ~= "del" then
				return false
			end
		end
		return rec.del == true
	end
	if not (ns.Specs.Known(rec.cls) and (rec.spec == BK.ALL_SPECS or specOf(rec.cls, rec.spec))
		and GUIDE_CONTEXT[rec.ctx]) then
		return false
	end
	local title, body = rec.title, rec.body
	if not (guideText(title, true) and title ~= "" and #title <= BK.GUIDE_TITLE_MAX) then return false end
	if not (guideText(body) and #body <= BK.GUIDE_BODY_MAX) then return false end
	if BK.HasAddress(title) or BK.HasAddress(body) then return false end   -- no links (decision 3, §10.1)
	if not int(rec.order, 1, BK.ORDER_MAX) then return false end
	if not (int(rec.created, 1, 1e12) and type(rec.time) == "number" and rec.created <= rec.time) then return false end
	return ns.Config.EstimateSize(rec) <= BK.GUIDE_BYTES
end

ns.Store.Define("buildkit", {   -- the Builds destination (M18.10, SPEC-24 §7): "S:<CLS>:<SPEC>:<ctx>" a gear set,
	-- "P:<CLS>:<SPEC>:<ctx>" a stat priority (M18.11), "G:<n>" a guide (M18.12)
	feature = "buildkit",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	active = function() return ns.Builds ~= nil and ns.Builds.Enabled() end,   -- the guild's switch of the builds
	maxBytes = 4096,                           -- the largest kind (a guide, M18.12); BuildKit.Owner checks each kind's
	keepDeleted = true,                        -- a removed set or priority stays a `del` record: it does not come back (BKT-12)
	authority = function() return true end,    -- written and passed on only by officers (NET-12, BKT-09)
	authorAny = true,                          -- any officer edits any record; it stays valid after its author was demoted
	owner = function(rec) return BK.Owner(rec) end,   -- BKT-10
	rate = function(rec) return BK.Within(rec) end,   -- BKT-14
	transition = function(held, rec) return BK.Transition(held, rec) end,   -- BKT-11
	expires = function(rec, t) return BK.Expired(rec, t) end,   -- a guide: 30 days removed
})

-- BKT-10: the shape of each kind.
function BK.Owner(rec)
	if type(rec) ~= "table" then return false end
	local kind = BK.Parse(rec.id)
	if kind == "gear" then return BK.ValidGear(rec) end
	if kind == "prio" then return BK.ValidPrio(rec) end
	if kind == "guide" then return BK.ValidGuide(rec) end
	return false
end

-- BKT-11: a guide's class, content and creation never change, and a removed guide never comes back. Gear sets and
-- priorities have their class, spec and content in the id.
function BK.Transition(held, rec)
	if type(held) ~= "table" or BK.Parse(rec.id) ~= "guide" then return true end
	if held.del then
		-- an older revision is merely older (Store.Compare), not refused
		if rec.del or ns.Store.Compare(rec, held) <= 0 then return true end
		return false, "locked"
	end
	if rec.del then return true end
	if held.cls ~= rec.cls or held.ctx ~= rec.ctx or held.created ~= rec.created then return false, "locked" end
	return true
end

-- BKT-12: a removed guide is forgotten after GUIDE_KEEP_REMOVED; a removed set or priority stays.
function BK.Expired(rec, t)
	return type(rec) == "table" and rec.del == true and BK.Parse(rec.id) == "guide" and type(rec.time) == "number"
		and t >= rec.time + BK.GUIDE_KEEP_REMOVED
end

local rates = {}   -- author GUID -> times of its revisions of the last hour (in memory, per session)
local mine = {}    -- this client's own revisions of the last hour: Save refuses what peers would

-- BKT-14: a revision written within the last hour counts against its author, at most WRITES_PER_HOUR.
function BK.Within(rec)
	local t, at = now(), type(rec) == "table" and rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(rates[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	if #keep >= BK.WRITES_PER_HOUR then
		rates[rec.author] = keep
		return false
	end
	keep[#keep + 1] = at
	rates[rec.author] = keep
	return true
end

function BK:ResetRates() rates, mine = {}, {} end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function held(id)
	local rec = store():Get(BK.SET, id)
	return rec ~= nil and BK.Owner(rec) and rec or nil
end

local function gearOf(rec)
	local slots = {}
	for _, text in ipairs(rec.g) do
		local e = BK.ParseSlot(text)
		slots[e.slot] = e
	end
	return { rec = rec, slots = slots }
end

-- The live gear set of a class, spec and content: { rec, slots = { [slot] = { slot, item, alts, note } } }, or nil.
function BK:Gear(cls, spec, ctx)
	if not BK.Enabled() then return nil end
	local rec = held(BK.GearId(cls, spec, ctx))
	if not rec or rec.del then return nil end
	return gearOf(rec)
end

-- The record held for a gear set, removed or not (the editor's base revision).
function BK:GearRecord(cls, spec, ctx)
	if not BK.Enabled() then return nil end
	return held(BK.GearId(cls, spec, ctx))
end

local function count(want, filter)
	filter = type(filter) == "table" and filter or {}
	local n = 0
	if not BK.Enabled() then return 0 end
	for id, rec in pairs(store():Records(BK.SET)) do
		local kind, cls, spec, ctx = BK.Parse(id)
		if kind == want and not rec.del and BK.Owner(rec) and (filter.cls == nil or filter.cls == cls)
			and (filter.spec == nil or filter.spec == spec) and (filter.ctx == nil or filter.ctx == ctx) then
			n = n + 1
		end
	end
	return n
end

-- The live gear sets that match `filter` ({ cls, spec, ctx }, each optional).
function BK:GearCount(filter) return count("gear", filter) end

-- The live stat priority of a class, spec and content: { rec, rows = { { key, rel, note } } } in order, or nil.
function BK:Prio(cls, spec, ctx)
	if not BK.Enabled() then return nil end
	local rec = held(BK.PrioId(cls, spec, ctx))
	if not rec or rec.del then return nil end
	local rows = {}
	for i, text in ipairs(rec.s) do rows[i] = BK.ParseStat(text) end
	return { rec = rec, rows = rows }
end

-- The record held for a stat priority, removed or not (the editor's base revision).
function BK:PrioRecord(cls, spec, ctx)
	if not BK.Enabled() then return nil end
	return held(BK.PrioId(cls, spec, ctx))
end

-- The live stat priorities that match `filter` ({ cls, spec, ctx }, each optional).
function BK:PrioCount(filter) return count("prio", filter) end

-- The name of a stat: the client's global string (in the client's language), else Accord's word, else the key itself
-- (a key a newer client added, SPEC-24 §9.1).
function BK.StatName(key)
	for _, g in ipairs(BK.STAT_GLOBALS[key] or {}) do
		local v = _G[g]
		-- a plain name only: never a format string of the game ("%d Armor") nor a coloured one
		if type(v) == "string" and v ~= "" and #v <= 40 and not v:find("[%%|]") then return v end
	end
	if STAT[key] then return ns.L["BK_STAT_" .. key] end
	return tostring(key)
end

function BK.KnownStat(key) return STAT[key] == true end

-- The name of a slot: the game's global string, else Accord's.
function BK.SlotName(slot)
	local key = BK.SLOT_GLOBALS[slot]
	local v = key and _G[key]
	if type(v) == "string" and v ~= "" then return v end
	return ns.L["BK_SLOT_" .. tostring(slot)]
end

-- false when the client says the item goes in another slot; true when it fits or the client does not say.
function BK.FitsSlot(itemID, slot)
	local loc = compat().Item.EquipLoc and compat().Item.EquipLoc(itemID) or nil
	local fits = loc and BK.EQUIP_LOC[loc]
	if not fits then return true end
	for _, s in ipairs(fits) do if s == slot then return true end end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Writing (officers, BKT-09)
---------------------------------------------------------------------------------------------------------------------
function BK:CanWrite()
	return BK.Enabled() and me() ~= nil and inGuild() and not demo() and officer()
end

local function mayWrite()
	if not BK.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	local t, keep = now(), {}
	for _, x in ipairs(mine) do if x > t - HOUR then keep[#keep + 1] = x end end
	mine = keep
	if #mine >= BK.WRITES_PER_HOUR then return false, "rate" end
	return true
end

local function put(id, f)
	local rec, why = store():Put(BK.SET, id, f)
	if rec then mine[#mine + 1] = rec.time end
	return rec, why
end

local function choice(cls, spec, ctx, idOf)
	if not ns.Specs.Known(cls) then return nil, "class" end
	if not specOf(cls, spec) then return nil, "spec" end
	if not CONTEXT[ctx] then return nil, "context" end
	return (idOf or BK.GearId)(cls, spec, ctx)
end

-- The fields of a gear set as an officer typed them, cleaned; nil and why.
local function gearFields(f)
	f = type(f) == "table" and f or {}
	local title = ns.News.CleanLine(f.title or "")
	if #title > BK.TITLE_MAX then return nil, "title" end
	local note = ns.News.CleanBody(f.note or "")
	if #note > BK.NOTE_MAX then return nil, "note" end
	if lines(note) > BK.LINES_MAX then return nil, "lines" end
	local g = {}
	for slot, e in pairs(type(f.slots) == "table" and f.slots or {}) do
		if not SLOT[slot] then return nil, "slot" end
		if type(e) == "table" and e.item ~= nil then
			local main = tonumber(e.item)
			if not (main and item(tostring(main))) then return nil, "item" end
			local seen, alts = { [main] = true }, {}
			for _, a in ipairs(type(e.alts) == "table" and e.alts or {}) do
				local n = tonumber(a)
				if not (n and item(tostring(n))) then return nil, "item" end
				if seen[n] then return nil, "twice" end
				seen[n] = true
				alts[#alts + 1] = n
			end
			if #alts > BK.ALTS then return nil, "item" end
			local slotNote = ns.News.CleanLine(e.note or "")
			if #slotNote > BK.SLOT_NOTE_MAX then return nil, "slotnote" end
			g[#g + 1] = { slot = slot, item = main, alts = alts, note = slotNote }
		end
	end
	if #g == 0 then return nil, "empty" end
	-- in the order of the character window, so two officers writing the same set write the same text
	local order = {}
	for i, s in ipairs(BK.SLOTS) do order[s] = i end
	sort(g, function(a, b) return order[a.slot] < order[b.slot] end)
	local texts = {}
	for i, e in ipairs(g) do texts[i] = BK.SlotText(e) end
	return { title = title, note = note, g = texts }
end

function BK:SaveGear(cls, spec, ctx, f, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local id, bad = choice(cls, spec, ctx)
	if not id then return nil, bad end
	local fields, badField = gearFields(f)
	if not fields then return nil, badField end
	local rec = store():Get(BK.SET, id)
	-- an officer who saves over a revision that arrived while editing knows it (BKT-13)
	if rec and baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
	local out, whyPut = put(id, fields)
	if not out then return nil, whyPut == "owner" and "size" or whyPut end
	return out
end

function BK:RemoveGear(cls, spec, ctx, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local id, bad = choice(cls, spec, ctx)
	if not id then return nil, bad end
	local rec = held(id)
	if not rec or rec.del then return nil, "missing" end
	if baseRev ~= nil and baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
	return put(id, { del = true })
end

-- The fields of a stat priority as an officer wrote them, cleaned; nil and why.
local function prioFields(f)
	f = type(f) == "table" and f or {}
	local note = ns.News.CleanBody(f.note or "")
	if #note > BK.PRIO_NOTE_MAX then return nil, "note" end
	if lines(note) > BK.PRIO_LINES_MAX then return nil, "lines" end
	local rows = type(f.rows) == "table" and f.rows or {}
	if #rows == 0 then return nil, "empty" end
	if #rows > BK.STATS_MAX then return nil, "many" end
	local s, used = {}, {}
	for i, r in ipairs(rows) do
		local key = type(r) == "table" and r.key or nil
		if not STAT[key] then return nil, "stat" end
		if used[key] then return nil, "twice" end
		used[key] = true
		local rel = ""
		if i < #rows then
			rel = r.rel
			if not RELATION[rel] then return nil, "relation" end
		end
		local statNote = ns.News.CleanLine(r.note or "")
		if #statNote > BK.STAT_NOTE_MAX then return nil, "statnote" end
		s[i] = BK.StatText({ key = key, rel = rel, note = statNote })
	end
	return { note = note, s = s }
end

function BK:SavePrio(cls, spec, ctx, f, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local id, bad = choice(cls, spec, ctx, BK.PrioId)
	if not id then return nil, bad end
	local fields, badField = prioFields(f)
	if not fields then return nil, badField end
	local rec = store():Get(BK.SET, id)
	if rec and baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
	local out, whyPut = put(id, fields)
	if not out then return nil, whyPut == "owner" and "size" or whyPut end
	return out
end

function BK:RemovePrio(cls, spec, ctx, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local id, bad = choice(cls, spec, ctx, BK.PrioId)
	if not id then return nil, bad end
	local rec = held(id)
	if not rec or rec.del then return nil, "missing" end
	if baseRev ~= nil and baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
	return put(id, { del = true })
end

---------------------------------------------------------------------------------------------------------------------
-- Guides (M18.12, SPEC-24 §7.4, §10)
---------------------------------------------------------------------------------------------------------------------
local function guideLess(a, b)
	if a.order ~= b.order then return a.order < b.order end
	if a.title ~= b.title then return a.title < b.title end
	return a.id < b.id
end

-- Every live guide held, sorted by order, title and id, each marked `over` when it is past a limit of the guild
-- (BKT-14): the guild's count, the class's count, or the bytes of every body together. A receiver keeps such a guide
-- (the state converges) but the page does not show it.
local function liveGuides()
	local list = {}
	for id, rec in pairs(store():Records(BK.SET)) do
		if BK.Parse(id) == "guide" and not rec.del and BK.Owner(rec) then list[#list + 1] = rec end
	end
	sort(list, guideLess)
	local n, bytes, perClass, out = 0, 0, {}, {}
	for i, rec in ipairs(list) do
		local c = (perClass[rec.cls] or 0) + 1
		local over = n + 1 > BK.GUIDES_MAX or c > BK.GUIDES_PER_CLASS or bytes + #rec.body > BK.GUIDES_TOTAL
		if not over then
			n, bytes, perClass[rec.cls] = n + 1, bytes + #rec.body, c
		end
		out[i] = { rec = rec, over = over }
	end
	return out, n, bytes, perClass
end

-- The live guide `id`, or nil.
function BK:Guide(id)
	if not BK.Enabled() or BK.Parse(id) ~= "guide" then return nil end
	local rec = held(id)
	if not rec or rec.del then return nil end
	return rec
end

local function matches(rec, filter)
	if filter.cls ~= nil and rec.cls ~= filter.cls then return false end
	if filter.spec ~= nil and filter.spec ~= BK.ALL_SPECS and rec.spec ~= filter.spec and rec.spec ~= BK.ALL_SPECS then
		return false
	end
	if filter.ctx ~= nil and rec.ctx ~= filter.ctx and rec.ctx ~= "all" then return false end
	return true
end

-- The live guides shown for `filter` ({ cls, spec, ctx }, each optional): the chosen spec and the guides for every spec
-- (spec ALL: every guide of the class), the chosen content and the guides for every content. Sorted by order, title.
function BK:Guides(filter)
	filter = type(filter) == "table" and filter or {}
	local out = {}
	if not BK.Enabled() then return out end
	for _, g in ipairs((liveGuides())) do
		if not g.over and matches(g.rec, filter) then out[#out + 1] = g.rec end
	end
	return out
end

function BK:GuideCount(filter) return #self:Guides(filter) end

-- The live guides held past the guild's limits (kept, not shown): their number.
function BK:GuidesOver()
	if not BK.Enabled() then return 0 end
	local n = 0
	for _, g in ipairs((liveGuides())) do if g.over then n = n + 1 end end
	return n
end

-- What stops a save of the guide `id` (nil: a new one) with this cleaned title and body, and its class: { title, body,
-- total (the bytes of every body the save would leave), reason }. reason nil, "title_empty", "title", "body",
-- "address", "limit" (40 guides, or 8 of the class), "total".
function BK:CheckGuide(id, f)
	f = type(f) == "table" and f or {}
	local title, body = f.title or "", f.body or ""
	local out = { title = #title, body = #body, total = #body }
	local list = liveGuides()
	local n, perClass = 0, 0
	for _, g in ipairs(list) do
		if g.rec.id ~= id and not g.over then
			n = n + 1
			out.total = out.total + #g.rec.body
			if g.rec.cls == f.cls then perClass = perClass + 1 end
		end
	end
	if title == "" then out.reason = "title_empty"
	elseif #title > BK.GUIDE_TITLE_MAX then out.reason = "title"
	elseif #body > BK.GUIDE_BODY_MAX then out.reason = "body"
	elseif BK.HasAddress(title) or BK.HasAddress(body) then out.reason = "address"
	elseif n + 1 > BK.GUIDES_MAX or perClass + 1 > BK.GUIDES_PER_CLASS then out.reason = "limit"
	elseif out.total > BK.GUIDES_TOTAL then out.reason = "total" end
	return out
end

function BK:SaveGuide(id, f, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	f = type(f) == "table" and f or {}
	if not ns.Specs.Known(f.cls) then return nil, "class" end
	if not (f.spec == BK.ALL_SPECS or specOf(f.cls, f.spec)) then return nil, "spec" end
	if not GUIDE_CONTEXT[f.ctx] then return nil, "context" end
	local order = tonumber(f.order) or 50
	if not int(order, 1, BK.ORDER_MAX) then return nil, "order" end
	local T = ns.HandbookText
	local title, body = T.Clean(f.title or "", true), T.Clean(f.body or "")
	local t = floor(now())
	local fields = { cls = f.cls, spec = f.spec, ctx = f.ctx, title = title, body = body, order = order }
	if id == nil then
		local n = t                -- two in one second take the next number; `created` stays the time it was written
		while store():Get(BK.SET, BK.GuideId(n)) do n = n + 1 end
		id = BK.GuideId(n)
		fields.created = t
	else
		local rec = held(id)
		if BK.Parse(id) ~= "guide" or not rec or rec.del then return nil, "missing" end
		if rec.cls ~= f.cls or rec.ctx ~= f.ctx then return nil, "locked" end
		-- an officer who saves over a revision that arrived while editing knows it (BKT-13)
		if baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
		fields.created = rec.created
	end
	local check = self:CheckGuide(id, { cls = f.cls, title = title, body = body })
	if check.reason then return nil, check.reason end
	local out, whyPut = put(id, fields)
	if not out then return nil, whyPut == "owner" and "size" or whyPut end
	return out
end

function BK:RemoveGuide(id, baseRev)
	local ok, why = mayWrite()
	if not ok then return nil, why end
	local rec = BK.Parse(id) == "guide" and held(id) or nil
	if not rec or rec.del then return nil, "missing" end
	if baseRev ~= nil and baseRev ~= false and rec.rev ~= baseRev then return nil, "changed", rec.author end
	return put(id, { del = true })
end

---------------------------------------------------------------------------------------------------------------------
-- "You have it" (SPEC-24 §8.3, BKT-07): on this computer only
---------------------------------------------------------------------------------------------------------------------
local checked = 0   -- the items of the gear sets checked this session (/accord debug: a count only)

-- Where the connected character has `item` (worn first), the other characters of the account that have it, and the age
-- of the read of the part found when it is older than a day.
function BK:Have(itemID)
	local out = { on = {} }
	-- demo mode (SPEC-24 §13): two slots marked for the play, nothing read
	local play = demo() and ns.Demo.state and ns.Demo.state.data and ns.Demo.state.data.buildkitHave
	if play then
		if play[itemID] then out.mine = "bags" end
		return out
	end
	local inv = ns.Inventory
	if not (inv and inv.Enabled() and type(itemID) == "number") then return out end
	checked = checked + 1
	local c = inv:Count(itemID, { alts = true, mail = true })
	local t = now()
	local function age(at)
		if type(at) == "number" and t - at > DAY then return floor((t - at) / DAY) end
		return nil
	end
	if (c.worn or 0) > 0 then out.mine = "equipped"
	elseif c.bags > 0 then out.mine, out.age = "bags", age(c.ages.bags)
	elseif c.bank > 0 then out.mine, out.age = "bank", age(c.ages.bank)
	elseif c.mail > 0 then out.mine, out.age = "mail", age(c.ages.mail)
	elseif c.account > 0 then out.mine = "account" end
	local names, seen = {}, {}
	for _, ch in ipairs(inv:Characters()) do names[ch.guid] = ch.name end
	for _, part in ipairs({ c.alts, c.others, c.wornBy or {} }) do
		for guid in pairs(part) do
			local name = names[guid]
			if name and not seen[name] then
				seen[name] = true
				out.on[#out.on + 1] = (name:match("^([^%-]+)") or name)
			end
		end
	end
	sort(out.on)
	return out
end

-- The slots of a gear set whose item or an alternative the connected character has, and the slots filled.
function BK:HaveCount(gear)
	local n, total = 0, 0
	if type(gear) ~= "table" then return 0, 0 end
	for _, e in pairs(gear.slots) do
		total = total + 1
		local have = self:Have(e.item).mine ~= nil
		for _, a in ipairs(e.alts) do
			if not have and self:Have(a).mine ~= nil then have = true end
		end
		if have then n = n + 1 end
	end
	return n, total
end

---------------------------------------------------------------------------------------------------------------------
-- Diagnostics: counts only, never a name, a title or an item (SPEC-09 §6)
---------------------------------------------------------------------------------------------------------------------
function BK:DebugLines()
	local live, removed = { gear = 0, prio = 0, guide = 0 }, { gear = 0, prio = 0, guide = 0 }
	for id, rec in pairs(store():Records(BK.SET)) do
		local kind = BK.Parse(id)
		if kind and type(rec) == "table" then
			if rec.del then removed[kind] = removed[kind] + 1 else live[kind] = live[kind] + 1 end
		end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[BK.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Builds kit: %s; gear sets %d live, %d removed; stat priorities %d live, %d removed; guides %d live, %d removed, %d over the limits; refused: %s; items checked for \"you have it\": %d; notices this session: %d"):format(
		BK.Enabled() and "on" or "off", live.gear, removed.gear, live.prio, removed.prio, live.guide, removed.guide,
		BK:GuidesOver(), #reasons > 0 and concat(reasons, ", ") or "none", checked, BK.noticesPosted) }
end

---------------------------------------------------------------------------------------------------------------------
-- Notices (SPEC-24 §11, M18.13): a gear set, a stat priority or a guide new or changed for the character's class, and a
-- talent build of that class changed (the new ones are M15's `builds.new`), written by another in the last 7 days; one
-- per revision of a record. Read from the Store: they come whether the window is open or not.
---------------------------------------------------------------------------------------------------------------------
BK.MODULE = "buildkit"
BK.NOTICE_DAYS = 7
BK.NOTICE_DELAY = 1                 -- seconds the changes are collected before the notices go out
BK.noticesPosted = 0                -- this session (/accord debug)

local NOTE = { gear = "BK_NOTE_GEAR", prio = "BK_NOTE_PRIO", guide = "BK_NOTE_GUIDE", build = "BK_NOTE_BUILD" }

local function ctxName(ctx)
	local L = ns.L
	if ctx == "level" then return L["BK_CTX_QUESTING"] end
	if ctx == "all" then return L["BK_ALL_CONTENT"] end
	return L["BUILDS_CTX_" .. tostring(ctx):upper()] or tostring(ctx)
end

local function specName(spec)
	if spec == BK.ALL_SPECS then return ns.L["BK_ALL_SPECS"] end
	return ns.Specs.Name(spec)
end

-- What is news for `cls` now: { { id, kind, rev, new, spec, ctx, title } } sorted by id.
function BK:News(cls)
	local out = {}
	if not BK.Enabled() then return out end
	local t, mineGUID, since = now(), me(), now() - BK.NOTICE_DAYS * DAY
	for id, rec in pairs(store():Records(BK.SET)) do
		local kind, rcls, spec, ctx = BK.Parse(id)
		if kind == "guide" and type(rec) == "table" then rcls, spec, ctx = rec.cls, rec.spec, rec.ctx end
		if kind and rcls == cls and type(rec) == "table" and not rec.del and BK.Owner(rec) and rec.author ~= mineGUID
			and type(rec.time) == "number" and rec.time > since and rec.time <= t + HOUR then
			out[#out + 1] = { id = id, kind = kind, rev = rec.rev, new = (rec.rev or 1) <= 1, spec = spec, ctx = ctx,
				title = rec.title }
		end
	end
	local B = ns.Builds
	if B then
		for _, rec in ipairs(B:List({ cls = cls })) do
			if rec.author ~= mineGUID and (rec.rev or 1) > 1 and (rec.edited or 0) > (rec.created or 0)
				and (rec.edited or 0) > since then
				out[#out + 1] = { id = rec.id, kind = "build", rev = rec.rev, new = false, spec = rec.spec, ctx = rec.ctx,
					title = rec.title }
			end
		end
	end
	sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- Posts the notices of what is news and not told yet (the book keeps the revision told). Returns how many.
function BK:Notices()
	local N = ns.Notify
	if not (BK.Enabled() and N and N.Enabled()) or demo() then return 0 end
	local told = N:Seen(BK.MODULE)
	if not told then return 0 end
	local posted = 0
	for _, e in ipairs(self:News(compat().Player.ClassFile())) do
		if (told[e.id] or 0) < (e.rev or 1) then
			told[e.id] = e.rev or 1
			posted = posted + 1
			local key = NOTE[e.kind] .. (e.new and "_NEW" or "_CHANGED")
			local args
			if e.kind == "prio" then args = { specName(e.spec), ctxName(e.ctx) }
			elseif e.kind == "guide" or e.kind == "build" then args = { e.title or "" }
			else args = { specName(e.spec), e.title or "" } end
			N:Post(BK.MODULE, "changed", { key = e.id, text = key, args = args,
				view = ({ gear = "gear", prio = "stats", guide = "guides", build = "talents" })[e.kind] })
		end
	end
	BK.noticesPosted = BK.noticesPosted + posted
	return posted
end

local noticeWaiting, noticeEpoch = false, 0

function BK:Changed()
	if noticeWaiting or not BK.Enabled() then return end
	noticeWaiting = true
	local started = noticeEpoch
	local function post()
		if started ~= noticeEpoch then return end
		noticeWaiting = false
		BK:Notices()
	end
	if not (compat() and compat().After(BK.NOTICE_DELAY, post)) then post() end
end

-- A notice opens its page on the record's class, content and spec (UI/BuildsShell.lua), or the page alone.
function BK.OpenNotice(entry)
	local id = entry and entry.key
	local kind, cls, spec, ctx = BK.Parse(id)
	if kind == "guide" then
		local rec = BK:Guide(id)
		if rec then cls, spec, ctx = rec.cls, rec.spec, rec.ctx end
	elseif not kind and ns.Builds then
		local rec = ns.Builds:Get(id)
		if rec then cls, spec, ctx = rec.cls, rec.spec, rec.ctx end
	end
	return ns.Pages.Ask("build", entry and entry.view, id, kind, cls, spec, ctx) or false
end

if ns.Notify then
	ns.Notify:Register(BK.MODULE, { label = "NOTICE_MODULE_BUILDKIT", order = 63.5, feature = "buildkit",
		open = function(entry) BK.OpenNotice(entry) end,
		kinds = { { id = "changed", level = "normal", off = "SET_NOTICE_BK_CHANGED", group = "BK_NOTICE_MANY" } } })
end

if ns.addon then
	ns.addon.BuildKit = BK
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == BK.SET and BK.Enabled() then emit("BUILDKIT_CHANGED", id) end
		end)
	end
	if ns.Bus then
		ns.Bus:On("BUILDKIT_CHANGED", function() BK:Changed() end)
		ns.Bus:On("BUILDS_CHANGED", function(id) if id then BK:Changed() end end)
		ns.Bus:On("GUILD_CHANGED", function() noticeWaiting, noticeEpoch = false, noticeEpoch + 1 end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if BK.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Builds kit", function() return BK:DebugLines() end)
			end
		end)
	end
end
