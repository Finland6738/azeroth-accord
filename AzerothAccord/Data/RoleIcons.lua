-- RoleIcons: the role icon of a member comes from the character's talents (M40.1; ADR 0063, SPEC-05 §1.2). Lua 5.1.
--
-- The rules, approved by the owner (2026-12-31): the tree with the most points decides (the same points: the first in the
-- game's order), with exceptions by talent. The icons are "caster" (wand), "ranged" (bow), "melee" (swords), "tank"
-- (shield) and "healer" (healer's case). Each client works out its OWN icons and says only those, one letter each, in the
-- field `ri` of its own `accounts` record ("h", or "ht" with two sets of talents that differ): never the talents. The
-- letters follow the order of the game's two sets, so changing the active set sends nothing.
--
--   RoleIcons.Pick(classFile, points, has)   the icon of one set: points = { n1, n2, n3 }, has(key) says whether a talent
--                                            of RoleIcons.TALENTS is taken; nil without points or for an unknown class
--   RoleIcons.Code(classFile, sets)          the field of the sets of TalentShape.Sets ("" when none has points)
--   RoleIcons.Parse(code)                    { "healer", "tank" } of a field, or nil when it is not one
--   RoleIcons:Read()                         reads the own talents; a difference goes out (Accounts:RoleIconsChanged)
--   RoleIcons:ForRecord()                    the field for the own record, or nil
--   RoleIcons:Of(guid)                       the icons of a character of the guild, or nil: not known
--
-- The talents are recognised by the character's class, tree, row and column in the shipped table (Data/TalentTrees.lua),
-- and only while the client's trees are the shipped ones; never by name (ADR 0063, SPEC-10 Q461).
-- No switch, no local data. Bus: ROLE_ICONS_CHANGED() the own icons read changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local R = {}
ns.RoleIcons, ns.modules = R, ns.modules or {}
ns.modules.RoleIcons = R

local type, pairs, ipairs, pcall = type, pairs, ipairs, pcall
local concat = table.concat

R.READ_DELAY = 10     -- seconds after login before a change is looked for: the roster has loaded and the first record is out
R.EVENT_DELAY = 2      -- seconds after a change of talents: the game says several events for one change
R.EVENTS = { "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }

R.LETTERS = { tank = "t", healer = "h", melee = "m", ranged = "r", caster = "c" }
local ICON_OF = {}
for icon, letter in pairs(R.LETTERS) do ICON_OF[letter] = icon end

---------------------------------------------------------------------------------------------------------------------
-- The rules (pure functions)
---------------------------------------------------------------------------------------------------------------------
-- The talents of the exceptions: { tree, row, column, spells = { [id] = true }? }, the places of Data/TalentTrees.lua
-- (talentsforever.com, data of 2026-12-25), each confirmed from the talent's name in that source. Holy Shock is the only
-- one whose ids it gives (its four ranks); the debug report compares them with the client's.
R.TALENTS = {
	DRUID = { thickHide = { 2, 2, 4 }, naturalReaction = { 2, 6, 4 } },
	PALADIN = { healingLight = { 1, 2, 1 }, illumination = { 1, 3, 2 },
		holyShock = { 1, 5, 2, spells = { [1311606] = true, [20473] = true, [20929] = true, [20930] = true } } },
	PRIEST = { powerInLight = { 1, 1, 1 }, renewedHope = { 1, 5, 3 }, searingLight = { 2, 4, 3 } },
	SHAMAN = { anticipation = { 2, 3, 4 }, toughness = { 2, 4, 1 }, spiritWeapons = { 2, 5, 1 } },
}

-- One rule per tree, in the game's order: an icon, or a function of has(key).
local RULES = {
	DRUID = { "caster", function(has) return has("naturalReaction") and has("thickHide") and "tank" or "melee" end, "healer" },
	HUNTER = { "ranged", "ranged", "melee" },
	MAGE = { "caster", "caster", "caster" },
	WARLOCK = { "caster", "caster", "caster" },
	ROGUE = { "melee", "melee", "melee" },
	PALADIN = { function(has)   -- the shockadin
		return has("holyShock") and not has("healingLight") and not has("illumination") and "melee" or "healer"
	end, "tank", "melee" },
	PRIEST = { function(has)
		if has("renewedHope") then return "healer" end
		return has("powerInLight") and has("searingLight") and "caster" or "healer"
	end, "healer", "caster" },
	SHAMAN = { "caster", function(has)
		return has("anticipation") and has("toughness") and has("spiritWeapons") and "tank" or "melee"
	end, "healer" },
	WARRIOR = { "melee", "melee", "tank" },
}

function R.Pick(classFile, points, has)
	local rules = RULES[classFile]
	if not rules or type(points) ~= "table" then return nil end
	local best
	for t = 1, 3 do
		local n = points[t] or 0
		if n > 0 and (not best or n > points[best]) then best = t end
	end
	local rule = best and rules[best]
	if type(rule) == "function" then return rule(has) end
	return rule
end

-- Whether the exceptions of a class may be asked of a set: every tree they read is the shipped one, talent by talent. With
-- any difference a place could be another talent, so the tree with the most points decides alone.
function R.Exceptions(classFile, set)
	for _, talent in pairs(R.TALENTS[classFile] or {}) do if not set.same[talent[1]] then return false end end
	return true
end

-- Whether a set of TalentShape.Sets has a talent of R.TALENTS.
function R.Has(classFile, set, key)
	local talent = R.TALENTS[classFile] and R.TALENTS[classFile][key]
	if not talent or not R.Exceptions(classFile, set) then return false end
	return set.cells[ns.TalentShape.Cell(talent[1], talent[2], talent[3])] ~= nil
end

function R.Code(classFile, sets)
	local out, seen = {}, {}
	for _, set in ipairs(sets) do
		local icon = R.Pick(classFile, set.points, function(key) return R.Has(classFile, set, key) end)
		if icon and not seen[icon] then
			seen[icon] = true
			out[#out + 1] = R.LETTERS[icon]
		end
	end
	return concat(out)
end

function R.Parse(code)
	if type(code) ~= "string" or #code < 1 or #code > 2 then return nil end
	local a, b = ICON_OF[code:sub(1, 1)], ICON_OF[code:sub(2, 2)]
	if not a or (#code == 2 and (not b or a == b)) then return nil end
	return { a, b }
end

---------------------------------------------------------------------------------------------------------------------
-- The own icons
---------------------------------------------------------------------------------------------------------------------
local state = { code = nil, sets = {}, started = false, timer = false, stats = { reads = 0, failed = 0, changes = 0 } }
R.state = state

local function compat() return ns.Compat end
local function me() return compat() and compat().Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

local function published()
	local guid = me()
	local rec = ns.Store and guid and ns.Store:Get("accounts", guid)
	return rec and R.Parse(rec.ri) and rec.ri or nil
end

-- What the game says now, kept in the state: the field, "" when no point is spent, nil when the talents cannot be read
-- (what was known stays).
local function look()
	state.stats.reads = state.stats.reads + 1
	local cls = compat() and compat().Player.ClassFile()
	local ok, sets = pcall(ns.TalentShape.Sets)
	if not (ok and sets and cls) then
		state.stats.failed = state.stats.failed + 1
		return nil
	end
	state.code, state.sets, state.class = R.Code(cls, sets), sets, cls
	return state.code
end

function R:Read()
	if demo() then return nil end
	local before = state.code
	local code = look()
	if not code then return nil end
	if code ~= before and ns.Bus then ns.Bus:Emit("ROLE_ICONS_CHANGED") end
	if code ~= (published() or "") and ns.Accounts then
		state.stats.changes = state.stats.changes + 1
		ns.Accounts:RoleIconsChanged()
	end
	return code
end

-- The first publication of a session reads the talents itself; without an answer the value already published stays.
function R:ForRecord()
	if demo() then return published() end
	local code = state.code or look() or published()
	return code ~= "" and code or nil
end

-- A change of talents: one reading EVENT_DELAY seconds later, for all the events of the change.
function R:Soon()
	if state.timer or not state.started then return false end
	state.timer = true
	local ok = compat().After(R.EVENT_DELAY, function()
		state.timer = false
		R:Read()
	end)
	if not ok then state.timer = false end
	return ok and true or false
end

-- At login (and after /reload): the first reading READ_DELAY seconds later, whatever the events before it.
function R:Start()
	return compat().After(R.READ_DELAY, function()
		state.started = true
		R:Read()
	end) and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- Everybody's icons
---------------------------------------------------------------------------------------------------------------------
function R:Of(guid)
	if type(guid) ~= "string" then return nil end
	if state.code and guid == me() and not demo() then return R.Parse(state.code) end
	local rec = ns.Store and ns.Store:Get("accounts", guid)
	if not rec or rec.del == true then return nil end
	return R.Parse(rec.ri)
end

-- Counts, and the talents of the exceptions with the client's spell ids (SPEC-09 §6, SPEC-10 Q461).
function R:DebugLines()
	local s = state.stats
	local out = { ("Role icons: own %s; sets of talents read %d; readings %d, without an answer %d, changes %d"):format(
		state.code == nil and "not read" or state.code == "" and "none" or state.code, #state.sets, s.reads, s.failed, s.changes) }
	for i, set in ipairs(state.sets) do
		local trees, ids = {}, {}
		for t = 1, 3 do trees[t] = ("%d %s"):format(set.points[t] or 0, set.same[t] and "same" or "DIFFERENT") end
		out[#out + 1] = ("set %d%s: points and shipped table by tree: %s; exceptions %s"):format(i, set.active and " (active)" or "",
			concat(trees, ", "), not R.TALENTS[state.class] and "none for this class" or R.Exceptions(state.class, set) and "on"
			or "OFF: a tree is not the shipped one")
		for key, talent in pairs(R.TALENTS[state.class] or {}) do
			local id = set.ids[ns.TalentShape.Cell(talent[1], talent[2], talent[3])]
			ids[#ids + 1] = ("%s %s%s%s"):format(key, id and tostring(id) or "?", R.Has(state.class, set, key) and " taken" or "",
				id and talent.spells and (talent.spells[id] and " (id as in the source)" or " (id NOT as in the source)") or "")
		end
		table.sort(ids)
		if ids[1] then out[#out + 1] = ("set %d, spell ids: %s"):format(i, concat(ids, ", ")) end
	end
	return out
end

if ns.addon then
	ns.addon.RoleIcons = R
	ns.EmbedEvents(R)
	if ns.OnEnable then
		ns.OnEnable(function()
			-- an event that this client does not know is no error: the others still say it
			for _, event in ipairs(R.EVENTS) do pcall(R.RegisterEvent, R, event, function() R:Soon() end) end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Role icons", function() return R:DebugLines() end) end
			R:Start()
		end)
	end
end
