-- Specs: the classes of the base game and their three talent trees, with the roles a raider may declare for each one
-- (M10.3; SPEC-14 §4.3). Lua 5.1.
--
-- In the base game a talent tree does not decide the role, so the role is always chosen in the declaration: each tree
-- lists the roles it allows, the first one the default. A spec is stored by its key ("ARMS"); its text is the locale key
-- "SPEC_<key>" (the English tree name, translated in itIT.lua). Classes of later expansions are not here: a class the
-- table does not know can be declared only as "Not sure yet". The tree names are checked in the real client in M10.10.
local ADDON_NAME, ns = ...
ns = ns or {}
local Specs = {}
ns.Specs, ns.modules = Specs, ns.modules or {}
ns.modules.Specs = Specs

local type, ipairs = type, ipairs

Specs.ROLES = { "tank", "healer", "melee", "ranged" }

-- classFile -> { { key, roles = { first = default, ... } }, ... } in the game's tree order.
Specs.CLASSES = {
	WARRIOR = { { "ARMS", { "melee", "tank" } }, { "FURY", { "melee", "tank" } }, { "PROTECTION", { "tank", "melee" } } },
	PALADIN = { { "HOLY", { "healer" } }, { "PROTECTION", { "tank", "healer" } }, { "RETRIBUTION", { "melee", "healer" } } },
	HUNTER = { { "BEAST_MASTERY", { "ranged" } }, { "MARKSMANSHIP", { "ranged" } }, { "SURVIVAL", { "ranged", "melee" } } },
	ROGUE = { { "ASSASSINATION", { "melee" } }, { "COMBAT", { "melee" } }, { "SUBTLETY", { "melee" } } },
	PRIEST = { { "DISCIPLINE", { "healer", "ranged" } }, { "HOLY", { "healer" } }, { "SHADOW", { "ranged", "healer" } } },
	SHAMAN = { { "ELEMENTAL", { "ranged", "healer" } }, { "ENHANCEMENT", { "melee", "tank" } }, { "RESTORATION", { "healer" } } },
	MAGE = { { "ARCANE", { "ranged" } }, { "FIRE", { "ranged" } }, { "FROST", { "ranged" } } },
	WARLOCK = { { "AFFLICTION", { "ranged" } }, { "DEMONOLOGY", { "ranged" } }, { "DESTRUCTION", { "ranged" } } },
	DRUID = { { "BALANCE", { "ranged", "healer" } }, { "FERAL", { "tank", "melee" } }, { "RESTORATION", { "healer" } } },
}
-- The classes in the order the game gives them (the filter chips of the guild builds, M15.7).
Specs.ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local function find(classFile, spec)
	local list = type(classFile) == "string" and Specs.CLASSES[classFile]
	if not list or type(spec) ~= "string" then return nil end
	for _, row in ipairs(list) do
		if row[1] == spec then return row end
	end
	return nil
end

-- True when the table knows the class.
function Specs.Known(classFile)
	return type(classFile) == "string" and Specs.CLASSES[classFile] ~= nil
end

-- The trees of a class: { { spec = "ARMS", roles = { ... } }, ... }, or an empty list.
function Specs.Of(classFile)
	local out = {}
	for _, row in ipairs(type(classFile) == "string" and Specs.CLASSES[classFile] or {}) do
		out[#out + 1] = { spec = row[1], roles = row[2] }
	end
	return out
end

-- The builds' own specs beside the three trees (owner, 2026-12-01): a way to play one tree, for the Builds destination
-- only (talent builds, gear, stats, guides). { key, tree (the index of the tree it uses), roles }. Never in the raid
-- roster, the groups or anything that reads Specs.Of.
Specs.BUILD_EXTRA = {
	DRUID = { { "GUARDIAN", 2, { "tank" } } },
	PRIEST = { { "SMITER", 2, { "ranged", "healer" } } },
	PALADIN = { { "SHOCKADIN", 1, { "melee", "healer" } } },
}

-- The specs of the Builds destination: the trees (`tree` = their index), then the class's BUILD_EXTRA.
-- { { spec, roles, tree, extra }, ... }
function Specs.BuildOf(classFile)
	local out = {}
	for t, row in ipairs(Specs.Of(classFile)) do out[#out + 1] = { spec = row.spec, roles = row.roles, tree = t } end
	for _, row in ipairs(type(classFile) == "string" and Specs.BUILD_EXTRA[classFile] or {}) do
		out[#out + 1] = { spec = row[1], tree = row[2], roles = row[3], extra = true }
	end
	return out
end

-- The tree a build spec uses (1..3), or nil.
function Specs.BuildTree(classFile, spec)
	for _, row in ipairs(Specs.BuildOf(classFile)) do if row.spec == spec then return row.tree end end
	return nil
end

-- The roles a tree of a class allows (the first the default), or nil.
function Specs.Roles(classFile, spec)
	local row = find(classFile, spec)
	return row and row[2] or nil
end

-- True when `role` is allowed for the tree `spec` of `classFile`.
function Specs.Valid(classFile, spec, role)
	local roles = Specs.Roles(classFile, spec)
	if not roles then return false end
	for _, r in ipairs(roles) do
		if r == role then return true end
	end
	return false
end

-- The English name of a tree ("BEAST_MASTERY" -> "Beast Mastery"), for the exports, which are not translated.
function Specs.English(spec)
	if type(spec) ~= "string" then return "?" end
	return (spec:lower():gsub("_", " "):gsub("(%a)(%a*)", function(first, rest) return first:upper() .. rest end))
end

-- The game's specialization ids, as another addon declares them (FDCP's pool, M10.4): id -> { tree, role }. A damage
-- dealer is melee or ranged by its tree, as above. [verify] on WoW Forever, as the ids of FDCP's own table.
Specs.GAME = {
	[71] = { "ARMS", "melee" }, [72] = { "FURY", "melee" }, [73] = { "PROTECTION", "tank" },
	[65] = { "HOLY", "healer" }, [66] = { "PROTECTION", "tank" }, [70] = { "RETRIBUTION", "melee" },
	[253] = { "BEAST_MASTERY", "ranged" }, [254] = { "MARKSMANSHIP", "ranged" }, [255] = { "SURVIVAL", "ranged" },
	[259] = { "ASSASSINATION", "melee" }, [260] = { "COMBAT", "melee" }, [261] = { "SUBTLETY", "melee" },
	[256] = { "DISCIPLINE", "healer" }, [257] = { "HOLY", "healer" }, [258] = { "SHADOW", "ranged" },
	[262] = { "ELEMENTAL", "ranged" }, [263] = { "ENHANCEMENT", "melee" }, [264] = { "RESTORATION", "healer" },
	[62] = { "ARCANE", "ranged" }, [63] = { "FIRE", "ranged" }, [64] = { "FROST", "ranged" },
	[265] = { "AFFLICTION", "ranged" }, [266] = { "DEMONOLOGY", "ranged" }, [267] = { "DESTRUCTION", "ranged" },
	[102] = { "BALANCE", "ranged" }, [103] = { "FERAL", "melee" }, [104] = { "GUARDIAN", "tank" },
	[105] = { "RESTORATION", "healer" },
}

-- The English tree name and the role of a game specialization id, or nil (unknown id).
function Specs.Game(id)
	local row = Specs.GAME[id]
	if not row then return nil end
	return Specs.English(row[1]), row[2]
end

-- The text of a tree ("Arms"), or the key itself when the locale has none.
function Specs.Name(spec)
	if type(spec) ~= "string" then return "?" end
	local text = ns.L and ns.L["SPEC_" .. spec]
	return type(text) == "string" and text or spec
end

if ns.addon then ns.addon.Specs = Specs end
