-- BingoGoals: the deck of the weekly bingo card (M15.4; SPEC-19 §5.1; SPEC-10 Q69). Lua 5.1.
--
-- A goal is { id, kind (what the game's events count, Data/Bingo.lua), n (how many), min (the lowest level that can do
-- it), top (only at the highest level), levels (it asks that many levels), prof (it needs a profession), alt (the goal
-- shown instead to a character that cannot do it), sub (only a substitute: never picked for a card) }.
-- The card is the same for the whole guild: only the square a character cannot do shows its substitute. A goal whose
-- event the in-game check does not find leaves the deck (M15.8). Its text is the locale key "BINGO_G_<ID>".
--   Goals.LIST, Goals.ByID(id), Goals.Pickable()      the goals a card may hold, in the order of the deck
local ADDON_NAME, ns = ...
ns = ns or {}
local Goals = {}
ns.BingoGoals, ns.modules = Goals, ns.modules or {}
ns.modules.BingoGoals = Goals

local ipairs = ipairs

Goals.BG_LEVEL = 10               -- the lowest level of the battlegrounds

Goals.LIST = {
	{ id = "quest10", kind = "quest", n = 10 },
	{ id = "quest25", kind = "quest", n = 25 },
	{ id = "dung1", kind = "dboss", n = 1 },
	{ id = "dung5", kind = "dboss", n = 5 },
	{ id = "raid1", kind = "rboss", n = 1, top = true, alt = "dung3" },
	{ id = "raid3", kind = "rboss", n = 3, top = true, alt = "dung3" },
	{ id = "gdung1", kind = "gboss", n = 1 },
	{ id = "gdung3", kind = "gboss", n = 3 },
	{ id = "bg1", kind = "bg", n = 1, min = Goals.BG_LEVEL, alt = "quest15" },
	{ id = "bg3", kind = "bg", n = 3, min = Goals.BG_LEVEL, alt = "quest15" },
	{ id = "level1", kind = "level", n = 1, levels = true, alt = "quest15" },
	{ id = "level3", kind = "level", n = 3, levels = true, alt = "quest15" },
	{ id = "rep10", kind = "rep", n = 10 },
	{ id = "rep30", kind = "rep", n = 30 },
	{ id = "craft5", kind = "craft", n = 5, prof = true, alt = "quest15" },
	{ id = "craft20", kind = "craft", n = 20, prof = true, alt = "quest15" },
	{ id = "bank1", kind = "bank", n = 1 },
	{ id = "like1", kind = "like", n = 1 },
	{ id = "like3", kind = "like", n = 3 },
	{ id = "group1", kind = "group", n = 1 },
	{ id = "group3", kind = "group", n = 3 },
	-- substitutes: never picked, so a card never shows the same square twice
	{ id = "dung3", kind = "dboss", n = 3, sub = true },
	{ id = "quest15", kind = "quest", n = 15, sub = true },
}

local byID = {}
for _, goal in ipairs(Goals.LIST) do byID[goal.id] = goal end

function Goals.ByID(id) return byID[id] end

function Goals.Pickable()
	local out = {}
	for _, goal in ipairs(Goals.LIST) do
		if not goal.sub then out[#out + 1] = goal end
	end
	return out
end

if ns.addon then ns.addon.BingoGoals = Goals end
