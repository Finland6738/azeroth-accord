-- BuildKit: the set `buildkit` of the Builds destination, the gear sets (M18.10), stat priorities (M18.11) and guides
-- (M18.12) (SPEC-24 §7, §8.3, BKT-01..BKT-14; ADR 0034). Lua 5.1.
--
-- One set of the guild with a summary kind of its own (`bk`, `bkb`, author key "[" .. GUID), asked for and answered on
-- GUILD like the handbook, never pushed (Net/Sync.lua, SPEC-24 §7.6). Written only by the Guild Master and the officers
-- (BKT-09, NET-12 `authorAny`): any officer edits any record.
--   S:<CLS>:<SPEC>:<ctx>   a gear set, one per class, spec and content (ctx raid | pvp | level, never dungeon):
--                          { title, note, g = { "<slot>:<item>[,<alt>[,<alt>]][:<note>]", ... } } or { del = true }
-- Records hold item IDs only (BKT-03): names, qualities, icons and tooltips come from the client when shown. The kinds
-- of M18.11 (P:) and M18.12 (G:) are refused until their steps (`owner`).
-- "You have it" (§8.3, BKT-07) is computed here from the inventory of M13.4 and its worn part, on this computer only:
-- it never enters a record, a summary or a message.
-- Accord never equips, moves or uses an item (BKT-01): nothing here or in UI/Gear.lua calls the game's equip calls.
--
--   BuildKit.Enabled()                      the switch `buildkit` and the guild's builds
--   BuildKit.GearId(cls, spec, ctx), BuildKit.Parse(id) -> kind, cls, spec, ctx
--   BuildKit.ParseSlot(text) -> { slot, item, alts, note } | nil, BuildKit.SlotText(entry)
--   BuildKit.Owner(rec), BuildKit.Within(rec), BuildKit.ValidGear(rec)
--   BuildKit:CanWrite()                     true for an officer
--   BuildKit:Gear(cls, spec, ctx)           { rec, slots = { [slot] = entry } } of a live gear set, or nil
--   BuildKit:GearCount(filter)              live gear sets matching { cls, spec, ctx }
--   BuildKit:SaveGear(cls, spec, ctx, f, baseRev)   officers; f = { title, note, slots = { [slot] = { item, alts, note } } };
--                                           the record, or nil and why: "off", "guild", "demo", "authority", "rate",
--                                           "class", "spec", "context", "title", "note", "lines", "slot", "item",
--                                           "twice" (an item twice in one slot), "slotnote", "empty", "size", "changed"
--                                           (another officer saved meanwhile: the third value is that author)
--   BuildKit:RemoveGear(cls, spec, ctx, baseRev)    officers; the record, or nil and why ("missing")
--   BuildKit.FitsSlot(item, slot)           false when the client says the item goes elsewhere, else true
--   BuildKit:Have(item) -> { mine = "equipped" | "bags" | "bank" | "mail" | "account" | nil, on = { names }, age }
--   BuildKit:HaveCount(gear) -> n, total    slots whose item or an alternative the connected character has
-- Switch: Core/Features.lua "buildkit" (needs "community") and the guild's builds. No local data of its own in M18.10.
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

local SLOT, CONTEXT = {}, {}
for _, s in ipairs(BK.SLOTS) do SLOT[s] = true end
for _, c in ipairs(BK.CONTEXTS) do CONTEXT[c] = true end
local GEAR_FIELDS = { id = true, author = true, rev = true, time = true, title = true, note = true, g = true, del = true }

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
	for _, row in ipairs(ns.Specs.Of(cls)) do
		if row.spec == spec then return true end
	end
	return false
end

function BK.GearId(cls, spec, ctx) return "S:" .. tostring(cls) .. ":" .. tostring(spec) .. ":" .. tostring(ctx) end

-- The kind ("gear"), class, spec and content of an id, or nil.
function BK.Parse(id)
	if type(id) ~= "string" then return nil end
	local cls, spec, ctx = id:match("^S:([%u_]+):([%u_]+):(%l+)$")   -- BEAST_MASTERY has an underscore
	if cls and ns.Specs.Known(cls) and specOf(cls, spec) and CONTEXT[ctx] then return "gear", cls, spec, ctx end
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

-- BKT-10: the shape of each kind; the kinds of the next steps are refused until then.
function BK.Owner(rec)
	if type(rec) ~= "table" then return false end
	if BK.Parse(rec.id) == "gear" then return BK.ValidGear(rec) end
	return false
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

-- The live gear sets that match `filter` ({ cls, spec, ctx }, each optional).
function BK:GearCount(filter)
	filter = type(filter) == "table" and filter or {}
	local n = 0
	if not BK.Enabled() then return 0 end
	for id, rec in pairs(store():Records(BK.SET)) do
		local kind, cls, spec, ctx = BK.Parse(id)
		if kind == "gear" and not rec.del and BK.Owner(rec) and (filter.cls == nil or filter.cls == cls)
			and (filter.spec == nil or filter.spec == spec) and (filter.ctx == nil or filter.ctx == ctx) then
			n = n + 1
		end
	end
	return n
end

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

local function choice(cls, spec, ctx)
	if not ns.Specs.Known(cls) then return nil, "class" end
	if not specOf(cls, spec) then return nil, "spec" end
	if not CONTEXT[ctx] then return nil, "context" end
	return BK.GearId(cls, spec, ctx)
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

---------------------------------------------------------------------------------------------------------------------
-- "You have it" (SPEC-24 §8.3, BKT-07): on this computer only
---------------------------------------------------------------------------------------------------------------------
local checked = 0   -- the items of the gear sets checked this session (/accord debug: a count only)

-- Where the connected character has `item` (worn first), the other characters of the account that have it, and the age
-- of the read of the part found when it is older than a day.
function BK:Have(itemID)
	local out = { on = {} }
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
	local live, removed = 0, 0
	for _, rec in pairs(store():Records(BK.SET)) do
		if type(rec) == "table" and rec.del then removed = removed + 1 else live = live + 1 end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[BK.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("Builds kit: %s; gear sets %d live, %d removed; refused: %s; items checked for \"you have it\": %d"):format(
		BK.Enabled() and "on" or "off", live, removed, #reasons > 0 and concat(reasons, ", ") or "none", checked) }
end

if ns.addon then
	ns.addon.BuildKit = BK
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == BK.SET and BK.Enabled() then emit("BUILDKIT_CHANGED", id) end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if BK.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Builds kit", function() return BK:DebugLines() end)
			end
		end)
	end
end
