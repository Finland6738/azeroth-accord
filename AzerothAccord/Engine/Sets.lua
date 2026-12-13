-- Engine/Sets: the data sets of the new sync engine (M27.1), one line for each row of docs/specs/SPEC-29-data-sets.md, which
-- says why; tools/check_data_sets.py compares the two. Lua 5.1. The engine is off.
--
--   code      the number of the set on the wire and in the signed lists. Never reused and never changed
--   max       the largest record, as Config.EstimateSize counts it
--   shelf     "now", "page" or "officer" (SPEC-29 §1): fixed by the protocol version, or a list would be worthless
--   policy    what happens to two concurrent revisions (SPEC-29 §8.5): "own", "append", "union", "steps", "review"
--   kinds     the sets with more than one kind of record: { pattern of the id, policy }, the first that matches
--   days      the days a revision lives after it was written, where that is a fixed number. The other ends come from the
--             record itself: its module gives them (M30)
--   ephemeral short-lived, first hand only: never a revision (SPEC-29 §6.1)
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Sets = {}
ns.Engine.Sets, ns.modules = Sets, ns.modules or {}
ns.modules.EngineSets = Sets

Sets.LIST = {
	accounts = { code = 1, max = 4096, shelf = "now", policy = "own" },
	contacts = { code = 2, max = 512, shelf = "page", policy = "own" },
	recipes = { code = 3, max = 8192, shelf = "page", policy = "own" },
	recipecat = { code = 4, max = 12288, shelf = "page", policy = "union" },
	coplay = { code = 5, max = 8192, shelf = "page", policy = "own", days = 90 },
	likes = { code = 6, max = 512, shelf = "page", policy = "append" },
	bank = { code = 7, max = 12288, shelf = "page", policy = "own", days = 90 },
	bankreq = { code = 8, max = 1536, shelf = "now", policy = "steps", days = 90 },
	guildcfg = { code = 9, max = 768, shelf = "now", policy = "review" },
	timeline = { code = 10, max = 8192, shelf = "officer", policy = "own" },
	absence = { code = 11, max = 256, shelf = "officer", policy = "own", kinds = { { ":self$", "own" }, { "", "review" } } },
	onotes = { code = 12, max = 1280, shelf = "officer", policy = "review" },
	ocfg = { code = 13, max = 256, shelf = "officer", policy = "review" },
	groups = { code = 14, max = 384, ephemeral = true },
	addons = { code = 15, max = 6144, shelf = "page", policy = "own", days = 60 },
	addonpins = { code = 16, max = 3072, shelf = "page", policy = "review" },
	season = { code = 17, max = 512, shelf = "page", policy = "review", kinds = { { "^E:", "own" }, { "", "review" } }, days = 730 },
	raidev = { code = 18, max = 12288, shelf = "now", policy = "review", kinds = { { "^F:", "review" }, { "^H:", "review" }, { "^C:", "review" }, { "", "own" } } },
	avail = { code = 19, max = 256, shelf = "page", policy = "own", days = 30 },
	rally = { code = 20, max = 384, ephemeral = true },
	handbook = { code = 21, max = 6144, shelf = "page", policy = "review" },
	trials = { code = 22, max = 1280, shelf = "officer", policy = "steps", kinds = { { "^T:", "steps" }, { "", "review" } } },
	mentor = { code = 23, max = 384, shelf = "page", policy = "own", days = 180 },
	orders = { code = 24, max = 512, shelf = "now", policy = "steps", days = 90 },
	wish = { code = 25, max = 2560, shelf = "page", policy = "own" },
	board = { code = 26, max = 448, shelf = "now", policy = "steps" },
	auction = { code = 27, max = 416, shelf = "now", policy = "steps" },
	goals = { code = 28, max = 448, shelf = "now", policy = "review" },
	news = { code = 29, max = 1024, shelf = "now", policy = "review" },
	motd = { code = 30, max = 512, shelf = "now", policy = "append", kinds = { { "^X:", "review" }, { "", "append" } } },
	polls = { code = 31, max = 768, shelf = "page", policy = "review" },
	ballots = { code = 32, max = 256, shelf = "page", policy = "append" },
	community = { code = 33, max = 256, shelf = "now", policy = "review" },
	legacy = { code = 34, max = 3072, shelf = "page", policy = "append", kinds = { { "^L:", "append" }, { "", "review" } } },
	bingo = { code = 35, max = 768, shelf = "page", policy = "own", kinds = { { "^P:", "own" }, { "^C:", "own" }, { "", "review" } } },
	quiz = { code = 36, max = 768, shelf = "page", policy = "append", days = 90 },
	santa = { code = 37, max = 768, shelf = "page", policy = "own", kinds = { { "^J:", "own" }, { "^P:", "own" }, { "^D:", "append" }, { "", "review" } } },
	builds = { code = 38, max = 768, shelf = "page", policy = "review" },
	quests = { code = 39, max = 6144, shelf = "page", policy = "own" },
	buildkit = { code = 40, max = 4096, shelf = "page", policy = "review" },
	gprofile = { code = 41, max = 2560, shelf = "page", policy = "review" },
	glogo = { code = 42, max = 15360, shelf = "page", policy = "review" },
	gcat = { code = 43, max = 128, shelf = "page", policy = "review" },
	gstats = { code = 44, max = 384, shelf = "page", policy = "own", days = 60 },
	secwatch = { code = 45, max = 8192, shelf = "officer", policy = "own", kinds = { { "^life:", "steps" }, { "", "own" } } },
	seclabel = { code = 46, max = 512, shelf = "officer", policy = "review" },
	gapp = { code = 47, max = 1536, shelf = "officer", policy = "steps", days = 90 },
	gblock = { code = 48, max = 256, shelf = "officer", policy = "review" },
	-- the officers' restricted sheets of `bank`: a set of its own here, so that the shelf never depends on the content
	["bank!"] = { code = 49, max = 12288, shelf = "officer", policy = "own", days = 90 },
	-- the engine's own (SPEC-29 §10.3, §10.4, §8.7)
	_bind = { code = 60, max = 512, shelf = "now", policy = "own" },        -- this key speaks for this character
	_revoke = { code = 61, max = 512, shelf = "now", policy = "append" },   -- this key is worth nothing from this list on
	_endorse = { code = 62, max = 256, shelf = "now", policy = "own" },     -- a good change of a former officer, members' shelves
	["_endorse!"] = { code = 63, max = 256, shelf = "officer", policy = "own" },   -- the same for the officers' shelf
	_left = { code = 64, max = 128, shelf = "now", policy = "append", days = 400 },   -- a character left the guild
}

Sets.SHELVES = { now = 1, page = 2, officer = 3 }
Sets.SHELF = { "now", "page", "officer" }

local byCode = {}
for name, set in pairs(Sets.LIST) do
	set.name = name
	byCode[set.code] = set
end

function Sets.Get(name) return Sets.LIST[name] end
function Sets.ByCode(code) return byCode[code] end

-- The policy of one record.
function Sets.Policy(name, id)
	local set = Sets.LIST[name]
	if not set then return nil end
	for _, kind in ipairs(set.kinds or {}) do
		if tostring(id):find(kind[1]) then return kind[2] end
	end
	return set.policy
end
