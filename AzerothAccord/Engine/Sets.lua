-- Engine/Sets: the data sets of the new sync engine (M27.1), one line for each row of docs/specs/SPEC-29-data-sets.md, which
-- says why; tools/check_data_sets.py compares the two. Lua 5.1. On since M31.4.
--
--   code      the number of the set on the wire and in the signed lists. Never reused and never changed, and a line is never taken out
--   max       the largest record, as Config.EstimateSize counts it
--   shelf     "now", "page" or "officer" (SPEC-29 §1): fixed by the protocol version, or a list would be worthless
--   policy    what happens to two concurrent revisions (SPEC-29 §8.5): "own", "append", "union", "steps", "review"
--   kinds     the sets with more than one kind of record: { pattern of the id, policy }, the first that matches
--   days      the days a revision lives after it was written, where that is a fixed number. The other ends come from the
--             record itself: its module gives them (M30)
--   leaves    the days after which the records of a character that left the guild go; 0 = at once (Engine/Left.lua). Not said: they
--             stay until their end, or need a confirmation (SPEC-29, annex A)
--   who       who may write: "officers" of the roster of now, "writers" (the officers and the ranks they chose: the module of the
--             set says), "account" (the GUID in the id is the author's, or another character of the same player), "member" (then the
--             module says whose it is: its `owner`, and `authority` for what only an officer may write in it, as the decision
--             on a bank request or the removal of a mentor's offer). `whoOf`: the kinds that differ, by the start of the id.
--             The module of the set may say no to what this allows (the ranks that write announcements, the steps of an order)
--   raid      it travels also inside an instance, first hand (Engine/Away.lua): what a raid needs while it plays (SPEC-02 §4.8)
--   everybody of the shelf `page`, but every client asks for it without a page: who answers for the guild needs it (SPEC-29 §9.3.1)
--   always    security needs it: it goes on in an instance, on a flight and in a fight (M39.2, ADR 0062). `away`, made below: raid or always
--   ephemeral short-lived, first hand only: never a revision (SPEC-29 §6.1)
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Sets = {}
ns.Engine.Sets, ns.modules = Sets, ns.modules or {}
ns.modules.EngineSets = Sets

Sets.LIST = {
	accounts = { code = 1, max = 4096, shelf = "now", policy = "own", who = "account", leaves = 30 },
	contacts = { code = 2, max = 512, shelf = "page", policy = "own", who = "account", leaves = 30 },
	recipes = { code = 3, max = 8192, shelf = "page", policy = "own", who = "account", leaves = 30 },
	recipecat = { code = 4, max = 12288, shelf = "page", policy = "union", who = "member" },
	coplay = { code = 5, max = 8192, shelf = "page", policy = "own", days = 90, who = "account" },
	likes = { code = 6, max = 512, shelf = "page", policy = "append", who = "officers" },
	bank = { code = 7, max = 12288, shelf = "page", policy = "own", who = "member" },
	bankreq = { code = 8, max = 1536, shelf = "now", policy = "steps", days = 90, who = "member" },
	guildcfg = { code = 9, max = 768, shelf = "now", policy = "review", who = "officers", raid = true },
	timeline = { code = 10, max = 8192, shelf = "officer", policy = "own", who = "officers" },
	absence = { code = 11, max = 256, shelf = "officer", policy = "own", kinds = { { ":self$", "own" }, { "", "review" } }, who = "account", whoOf = { { ":off$", "officers" }, { ":self$", "account" } } },
	onotes = { code = 12, max = 1280, shelf = "officer", policy = "review", who = "officers" },
	ocfg = { code = 13, max = 256, shelf = "officer", policy = "review", who = "officers" },
	groups = { code = 14, max = 384, ephemeral = true },
	addons = { code = 15, max = 6144, shelf = "page", policy = "own", days = 60, who = "account" },
	addonpins = { code = 16, max = 3072, shelf = "page", policy = "review", who = "officers" },
	season = { code = 17, max = 512, shelf = "page", policy = "review", kinds = { { "^E:", "own" }, { "", "review" } }, days = 730, who = "officers", whoOf = { { "^E:", "account" } }, raid = true },
	raidev = { code = 18, max = 12288, shelf = "now", policy = "review", kinds = { { "^F:", "review" }, { "^H:", "review" }, { "^C:", "review" }, { "", "own" } }, who = "account", whoOf = { { "^F:", "officers" }, { "^H:", "officers" }, { "^C:", "officers" } }, raid = true },
	avail = { code = 19, max = 256, shelf = "page", policy = "own", days = 30, who = "account" },
	rally = { code = 20, max = 384, ephemeral = true },
	handbook = { code = 21, max = 6144, shelf = "page", policy = "review", who = "writers" },
	trials = { code = 22, max = 1280, shelf = "officer", policy = "steps", kinds = { { "^T:", "steps" }, { "", "review" } }, who = "officers" },
	mentor = { code = 23, max = 384, shelf = "page", policy = "own", days = 180, who = "member" },
	orders = { code = 24, max = 512, shelf = "now", policy = "steps", days = 90, who = "member" },
	wish = { code = 25, max = 2560, shelf = "page", policy = "own", who = "account" },
	board = { code = 26, max = 448, shelf = "now", policy = "steps", who = "member" },
	auction = { code = 27, max = 416, shelf = "now", policy = "steps", who = "member" },
	goals = { code = 28, max = 448, shelf = "now", policy = "review", who = "officers" },
	news = { code = 29, max = 1024, shelf = "now", policy = "review", who = "writers", whoOf = { { "^X:", "officers" }, { "^W", "officers" } } },
	motd = { code = 30, max = 512, shelf = "now", policy = "append", kinds = { { "^X:", "review" }, { "", "append" } }, who = "member", whoOf = { { "^X:", "officers" } } },
	polls = { code = 31, max = 768, shelf = "page", policy = "review", who = "officers" },
	ballots = { code = 32, max = 256, shelf = "page", policy = "append", who = "officers" },
	community = { code = 33, max = 256, shelf = "now", policy = "review", who = "officers" },
	legacy = { code = 34, max = 3072, shelf = "page", policy = "append", kinds = { { "^L:", "append" }, { "", "review" } }, who = "officers", whoOf = { { "^L:", "member" } }, raid = true },
	bingo = { code = 35, max = 768, shelf = "page", policy = "own", kinds = { { "^P:", "own" }, { "^C:", "own" }, { "", "review" } }, who = "officers", whoOf = { { "^P:", "account" }, { "^C:", "account" } } },
	quiz = { code = 36, max = 768, shelf = "page", policy = "append", days = 90, who = "officers" },
	santa = { code = 37, max = 768, shelf = "page", policy = "own", kinds = { { "^J:", "own" }, { "^P:", "append" }, { "^D:", "append" }, { "", "review" } }, who = "officers", whoOf = { { "^J:", "account" } } },
	builds = { code = 38, max = 768, shelf = "page", policy = "review", who = "officers" },
	quests = { code = 39, max = 6144, shelf = "page", policy = "own", who = "account", leaves = 0 },
	buildkit = { code = 40, max = 4096, shelf = "page", policy = "review", who = "officers" },
	gprofile = { code = 41, max = 2560, shelf = "page", policy = "review", who = "officers", everybody = true },
	glogo = { code = 42, max = 15360, shelf = "page", policy = "review", who = "officers" },
	gcat = { code = 43, max = 128, shelf = "page", policy = "review", who = "officers", everybody = true },
	gstats = { code = 44, max = 384, shelf = "page", policy = "own", days = 60, who = "account" },
	secwatch = { code = 45, max = 8192, shelf = "officer", policy = "own", kinds = { { "^life:", "steps" }, { "", "own" } }, who = "officers", always = true },
	seclabel = { code = 46, max = 512, shelf = "officer", policy = "review", who = "officers", always = true },
	gapp = { code = 47, max = 1536, shelf = "officer", policy = "steps", who = "officers", always = true },
	gblock = { code = 48, max = 256, shelf = "officer", policy = "review", who = "officers", always = true },
	-- the officers' restricted sheets of `bank`: a set of its own here, so that the shelf never depends on the content
	["bank!"] = { code = 49, max = 12288, shelf = "officer", policy = "own", who = "officers" },
	events = { code = 50, max = 2048, shelf = "now", policy = "review", kinds = { { "^S:", "own" }, { "", "review" } }, who = "member", whoOf = { { "^[EL]:o", "writers" }, { "^[RT]:", "writers" }, { "^K:", "officers" }, { "^S:", "account" } }, raid = true },
	eventlog = { code = 51, max = 2048, shelf = "officer", policy = "review", who = "officers" },
	bnotes = { code = 52, max = 512, shelf = "now", policy = "own", days = 180, who = "member", leaves = 0 },
	cdown = { code = 53, max = 512, shelf = "page", policy = "own", days = 14, who = "account", leaves = 0 },
	ahscan = { code = 54, max = 160, shelf = "now", policy = "own", who = "account", leaves = 0 },
	-- the engine's own (SPEC-29 §10.3, §10.4, §8.7)
	_bind = { code = 60, max = 512, shelf = "now", policy = "own", who = "officers", always = true },        -- this key speaks for this character
	_revoke = { code = 61, max = 512, shelf = "now", policy = "append", who = "officers", always = true },   -- this key is worth nothing from this list on
	_endorse = { code = 62, max = 256, shelf = "now", policy = "own", who = "officers", always = true },     -- a good change of a former officer, members' shelves
	["_endorse!"] = { code = 63, max = 256, shelf = "officer", policy = "own", who = "officers", always = true },   -- the same for the officers' shelf
	_left = { code = 64, max = 128, shelf = "now", policy = "append", days = 400, who = "officers" },   -- a character left the guild
}

Sets.SHELVES = { now = 1, page = 2, officer = 3 }
Sets.SHELF = { "now", "page", "officer" }

local byCode = {}
for name, set in pairs(Sets.LIST) do
	set.name, set.away = name, set.raid or set.always
	byCode[set.code] = set
end

function Sets.Get(name) return Sets.LIST[name] end
function Sets.ByCode(code) return byCode[code] end
-- What an entry or a content calls its set: the name, or the number alone when a later version of Accord made the set (EVT-43). Nil for 0.
function Sets.Name(code) return byCode[code] and byCode[code].name or code ~= 0 and code or nil end

-- true for a set that the first version of the engine does not know: its numbers end at 49, and are 60 to 64 for the engine's own.
function Sets.Later(name) local code = Sets.LIST[name].code return code > 49 and (code < 60 or code > 64) end

-- Who may write a record: "officers", "writers", "account" or "member".
function Sets.Who(name, id)
	local set = Sets.LIST[name]
	if not set then return nil end
	for _, kind in ipairs(set.whoOf or {}) do
		if tostring(id):find(kind[1]) then return kind[2] end
	end
	return set.who
end

-- true when the right to write a record can be lost with a rank: what a former officer wrote needs a confirmation.
function Sets.Standing(name, id)
	local who = Sets.Who(name, id)
	return who == "officers" or who == "writers"
end

-- The policy of one record.
function Sets.Policy(name, id)
	local set = Sets.LIST[name]
	if not set then return nil end
	for _, kind in ipairs(set.kinds or {}) do
		if tostring(id):find(kind[1]) then return kind[2] end
	end
	return set.policy
end
