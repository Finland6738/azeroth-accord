-- DemoData: the invented guild of demo mode (SPEC-11 §3.3, M7.4). Lua 5.1.
-- Pure data and a deterministic generator: no call to the game client and no other module, so it also loads outside
-- the game. Every name below is invented (no real player or guild, ADR 0019); the only things taken from the game
-- are numbers a view looks up through the client later (spell ids of recipes, item ids of the bank, whose names the
-- client gives). The same file could feed the mockup tools of ADR 0019 (tools/make_mockups.py, through lupa): names
-- and values would then come from here instead of from a list of their own. M7.4 does not need that.
--
-- DemoData.Build(now) returns everything the mode puts in place, with every time counted back from `now` (an epoch):
--   guildName, realm, key        "Demo Guild", "Demo", "Demo/Demo Guild"
--   ranks                        { { name, officer }, ... } by rank index (0 = Guild Master)
--   player                       { guid, name, classFile, classID, level, rankIndex }
--   roster                       the rows Compat.Guild.RosterRow gives, in roster order
--   token, ownChars, main        the account of the player: its token, its characters ([guid] = the entry
--                                AzerothAccordDB.chars keeps) and the main
--   sets                         [set] = { [id] = record }: the records of the guild (accounts, contacts, recipes, coplay,
--                                likes, bank, bankreq, guildcfg, timeline, absence, onotes; ocfg stays empty: the default tiers), written as the clients would hold them
--   guildData                    what GuildKey:Data() holds besides the store: { likes, bank, officer, craftAsks }
--   recruit                      the records of M12, by set (switch "recruit"): the recruitment text, the trials, the mentors
--   orders                       the records of the craft orders (M13.2, switch "econ")
--   wish, reagents               the wishlists and the invented recipe materials (M13.3, switch "econ")
--   buildkit, buildkitBuilds     the gear sets, stat priorities and guides of the Builds destination and its extra raid
--                                builds (M18.13, switch "buildkit"); buildkitHave: the two items "you have" for the play
--   saltBytes                    32 bytes for the notary's salt (the player is an officer, so the like button works)
-- The same call twice with the same `now` gives the same data.
local ADDON_NAME, ns = ...
ns = ns or {}
local DemoData = {}
ns.DemoData, ns.modules = DemoData, ns.modules or {}
ns.modules.DemoData = DemoData
if ns.addon then ns.addon.DemoData = DemoData end   -- also reachable from tests

local floor, char, format = math.floor, string.char, string.format
local DAY, HOUR = 86400, 3600

DemoData.GUILD_NAME, DemoData.REALM = "Demo Guild", "Demo"
DemoData.KEY = DemoData.REALM .. "/" .. DemoData.GUILD_NAME
DemoData.OTHER_GUILD = "Wandering Stars"
DemoData.MAX_LEVEL = 70
DemoData.MEMBERS = 60
DemoData.ONLINE = 15
DemoData.ACCOUNTS = 20
DemoData.RANKS = {
	{ name = "Guild Master", officer = true }, { name = "Officer", officer = true }, { name = "Veteran" },
	{ name = "Member" }, { name = "Initiate" },
}
-- The first member index of each rank: 1 Guild Master, 2-6 officers, 7-20 veterans, 21-45 members, 46-60 initiates.
local RANK_FROM = { 1, 2, 7, 21, 46 }
local LEVEL_BASE = { 70, 70, 68, 58, 38 }   -- the level a rank starts from (then lowered by a spread)

local CLASSES = {
	{ "WARRIOR", 1 }, { "PALADIN", 2 }, { "HUNTER", 3 }, { "ROGUE", 4 }, { "PRIEST", 5 }, { "DEATHKNIGHT", 6 },
	{ "SHAMAN", 7 }, { "MAGE", 8 }, { "WARLOCK", 9 }, { "DRUID", 11 },
}
local ZONES = { "Stormwind City", "Orgrimmar", "Dalaran", "Shattrath City", "Ironforge", "Thunder Bluff", "Elwynn Forest",
	"Durotar", "Hellfire Peninsula", "Borean Tundra" }

-- 60 invented names; the two with a space are a name and a surname (SPEC-11 §6.6).
local NAMES = {
	"Tarvelon", "Mirabeth", "Quillon", "Odrenna", "Vaskel", "Ilyndra", "Brannoc", "Sorvak", "Thessaly", "Gormund",
	"Elowen", "Kaldris", "Pennivar", "Rhosyn", "Dunmara", "Ostrel", "Yvaine", "Corvane", "Lissandre", "Halvric",
	"Nerissa", "Tobrek", "Wendolyn", "Zarith", "Aelin Duskmere", "Brynhild", "Cassivor", "Doranel", "Eswyth", "Fenwick",
	"Galdrin", "Hesperia", "Iolanthe", "Jorvik", "Kestrane", "Lumeria", "Morvaine", "Nethara", "Orsolo", "Pelagia",
	"Quenby", "Ravenna", "Silvaren", "Torvald", "Ulrica", "Vessalin", "Brom Hollowtree", "Xanthe", "Yorrick", "Zephine",
	"Ambriel", "Bastien", "Calyxa", "Dravenor", "Evandrin", "Fiorella", "Garrick", "Hildrun", "Ismeral", "Jessamine",
}
-- Out of the guild (the alts that live elsewhere).
local WANDERER, DRIFTER, OLDTIMER, SIDEKICK = "Wanderel", "Driftmoor", "Ashgrove", "Tinkerlo"

local VERSIONS = { "0.7.0", "0.7.0", "0.7.1", "0.6.2" }
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Members that are the main of one of the 20 accounts, the in-guild alts and the account each alt belongs to (an index
-- into MAINS). Member 2 is the player (an officer); member 31 is its alt in the guild.
local MAINS = { 1, 2, 3, 4, 5, 6, 7, 9, 12, 15, 18, 22, 25, 28, 33, 38, 44, 47, 52, 55 }
local ALTS = { { 30, 1 }, { 31, 2 }, { 34, 3 }, { 36, 4 }, { 40, 7 }, { 42, 8 }, { 46, 9 }, { 49, 10 }, { 53, 12 }, { 57, 13 }, { 58, 14 } }
local PLAYER_INDEX = 2
local NOADDON_ALT_NOTE = 60   -- a member without the addon whose public note says whose alt it is

---------------------------------------------------------------------------------------------------------------------
-- The generator (Park-Miller: the products stay below 2^53, so it gives the same numbers on every Lua)
---------------------------------------------------------------------------------------------------------------------
local function newRandom(seed)
	local s = seed
	return function(n)   -- 1..n
		s = (s * 16807) % 2147483647
		return 1 + s % n
	end
end

local function guidOf(n) return format("Player-9999-%08X", 0x1000 + n) end
local function dayOf(t) return tonumber((date or os.date)("!%Y%m%d", t)) end   -- `date` is the game's global
local function hex(rand, n)
	local out = {}
	for i = 1, n do out[i] = format("%x", rand(16) - 1) end
	return table.concat(out)
end
local function token(rand)
	local out = {}
	for i = 1, 22 do local k = rand(64) out[i] = ALPHABET:sub(k, k) end
	return table.concat(out) .. "=="
end

local function copyList(list)
	local out = {}
	for i, e in ipairs(list) do
		local c = {}
		for k, v in pairs(e) do c[k] = v end
		out[i] = c
	end
	return out
end

-- The role icons each invented character says (Data/RoleIcons.lua): by class, two of them with two sets of talents.
local BY_CLASS = { WARRIOR = "t", PALADIN = "ht", HUNTER = "r", ROGUE = "m", PRIEST = "h", SHAMAN = "mh", MAGE = "c", WARLOCK = "c",
	DRUID = "h" }

local function battleTagOf(name)
	return (name:match("^[^%s]+")) .. "#" .. format("%04d", (#name * 977) % 9000 + 1000)
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
function DemoData.Build(now)
	now = floor(tonumber(now) or 0)
	local rand = newRandom(20260524)
	local D = { guildName = DemoData.GUILD_NAME, realm = DemoData.REALM, key = DemoData.KEY, ranks = DemoData.RANKS, sets = {},
		guildData = { likes = { given = {}, queue = {} }, bank = { history = {} } } }
	local sets = D.sets
	for _, set in ipairs({ "accounts", "contacts", "recipes", "recipecat", "coplay", "likes", "bank", "bankreq", "guildcfg", "timeline", "absence", "onotes", "ocfg" }) do sets[set] = {} end

	-- The roster ------------------------------------------------------------------------------------------------------
	local members = {}
	for i = 1, DemoData.MEMBERS do
		local rank = 0
		for r = 1, #RANK_FROM do if i >= RANK_FROM[r] then rank = r - 1 end end
		local class = CLASSES[(i * 7) % #CLASSES + 1]
		local level = LEVEL_BASE[rank + 1] - ((i * 11) % 25) + rand(5)
		level = math.max(10, math.min(DemoData.MAX_LEVEL, level))
		if i <= 6 then level = DemoData.MAX_LEVEL end
		local online = i % 4 == 2   -- 15 of the 60, the player among them
		local m = { index = i, name = NAMES[i], guid = guidOf(i), rankIndex = rank, rankName = DemoData.RANKS[rank + 1].name,
			level = level, classFile = class[1], classID = class[2], zone = ZONES[(i * 3) % #ZONES + 1], online = online }
		if not online then m.lastOnlineHours = 1 + ((i * 53) % 90) * 24 + (i * 7) % 24 end
		members[i] = m
	end
	-- a few notes: the public note of one member without the addon says whose alt it is (ACC-05)
	members[1].note, members[3].note, members[8].note = "Raid leader", "Ask for runs", "Herbalist"
	members[NOADDON_ALT_NOTE].note = "alt: " .. members[MAINS[9]].name
	members[1].officerNote = "Founder"
	members[4].officerNote = "Keeps the bank"
	D.members = members

	local rows = {}
	for i, m in ipairs(members) do
		rows[i] = { name = m.name, rankName = m.rankName, rankIndex = m.rankIndex, level = m.level, classFile = m.classFile,
			zone = m.zone, note = m.note, officerNote = m.officerNote, online = m.online, guid = m.guid,
			lastOnlineHours = m.lastOnlineHours, source = "roster" }
	end
	D.roster = rows

	local me = members[PLAYER_INDEX]
	D.player = { guid = me.guid, name = me.name, classFile = me.classFile, classID = me.classID, level = me.level, rankIndex = me.rankIndex }

	-- The accounts ------------------------------------------------------------------------------------------------------
	local accounts = {}   -- [n] = { token, chars = { entries }, main = guid, members = { indexes } }
	for n, idx in ipairs(MAINS) do
		accounts[n] = { token = token(rand), chars = {}, main = members[idx].guid, members = { idx }, version = VERSIONS[(n - 1) % #VERSIONS + 1] }
	end
	for _, alt in ipairs(ALTS) do table.insert(accounts[alt[2]].members, alt[1]) end
	local function entry(m, inGuild)
		return { guid = m.guid, name = m.name, realm = DemoData.REALM, classID = m.classID, level = m.level, inGuild = inGuild }
	end
	for _, acc in ipairs(accounts) do
		for _, idx in ipairs(acc.members) do acc.chars[#acc.chars + 1] = entry(members[idx], true) end
	end
	-- characters of an account that live outside the guild (SPEC-11 §2): another guild, no guild, and a stale one
	local outsiders = {
		{ account = 5, n = 61, name = WANDERER, class = 8, level = 61, guild = DemoData.OTHER_GUILD, seenAgo = 3 },
		{ account = 7, n = 62, name = DRIFTER, class = 4, level = 34, guild = "", seenAgo = 10 },
		{ account = 8, n = 63, name = OLDTIMER, class = 3, level = 70, guild = "Old Banner", seenAgo = 45 },
		{ account = 2, n = 64, name = SIDEKICK, class = 9, level = 22, guild = "", seenAgo = 2 },   -- the player's own third character
	}
	D.outsiders = {}
	for _, o in ipairs(outsiders) do
		local day = (now - o.seenAgo * DAY)
		local e = { guid = guidOf(o.n), name = o.name, realm = DemoData.REALM, classID = o.class, level = o.level, inGuild = false,
			guild = o.guild, seen = day - day % DAY }
		table.insert(accounts[o.account].chars, e)
		D.outsiders[#D.outsiders + 1] = e
	end
	D.accounts = accounts

	-- the account of the player: its token, its characters as AzerothAccordDB keeps them, its main
	local mine = accounts[2]
	D.token, D.main = mine.token, me.guid
	D.ownChars = {}
	for k, e in ipairs(mine.chars) do
		local seen = e.seen or now
		D.ownChars[e.guid] = { name = e.name, classID = e.classID, level = e.level, guild = e.inGuild and DemoData.KEY or e.guild,
			guildAt = seen, seen = seen, added = now - (200 - k * 30) * DAY, answered = seen }
	end

	-- every character in the guild with the addon publishes its own `accounts` record, and a `contacts` one for some
	for n, acc in ipairs(accounts) do
		for k, idx in ipairs(acc.members) do
			local m = members[idx]
			local time = now - (k * 3 + n) * HOUR
			sets.accounts[m.guid] = { id = m.guid, author = m.guid, rev = 1 + (n % 3), time = time, token = acc.token, chars = copyList(acc.chars),
				main = acc.main, addonVersion = acc.version, ri = BY_CLASS[m.classFile] }
			if k == 1 and n % 3 ~= 0 then
				local c = { id = m.guid, author = m.guid, rev = 1, time = time, account = acc.token }
				c.battleTag = battleTagOf(m.name)
				if n % 2 == 0 then c.discord = m.name:lower():gsub("%s", "_") .. "_" .. (n * 7) end
				sets.contacts[m.guid] = c
			end
		end
	end
	D.hasAddon = {}
	for _, acc in ipairs(accounts) do for _, idx in ipairs(acc.members) do D.hasAddon[members[idx].guid] = true end end

	-- Professions: three, each with real spell ids of the game (the client gives the names) ----------------------------
	local PROFESSIONS = {
		{ line = 171, name = "Alchemy", ids = { 2329, 2330, 2331, 2332, 2333, 2334, 2335, 2336, 3170, 3171, 3172, 3173, 3174,
			3175, 3176, 3177, 3447, 3448, 3449, 3450, 3451, 3452, 3453, 3454, 4508 } },
		{ line = 164, name = "Blacksmithing", ids = { 2660, 2661, 2662, 2663, 2664, 2665, 2666, 2667, 2668, 2670, 2671, 2672,
			2673, 2737, 2738, 2739, 2740, 2741, 3115, 3116, 3117, 3293, 3294, 3295 } },
		{ line = 333, name = "Enchanting", ids = { 7418, 7420, 7426, 7428, 7454, 7457, 7745, 7766, 7771, 7779, 7782, 7788, 7793,
			7795, 7857, 7859, 7861, 7863 } },
	}
	local crafters = { 1, 3, 5, 7, 9, 12, 15, 18, 22, 25, 28, 33, 38, 44, 47, 52 }   -- member indexes
	local firstOf = {}   -- skill line -> the first crafter: the author of its catalogue
	for k, idx in ipairs(crafters) do
		local m = members[idx]
		for p = 0, (k % 2) do
			local prof = PROFESSIONS[(k + p) % #PROFESSIONS + 1]
			local ids = {}
			local keep = 8 + (k * 5 + p * 3) % (#prof.ids - 7)
			for j = 1, math.min(keep, #prof.ids) do ids[j] = prof.ids[j] end
			local id = m.guid .. ":" .. prof.line
			local age = (k == 6 and p == 0) and 70 * DAY or (k * 2 + p) * HOUR   -- one list is old (dimmed)
			sets.recipes[id] = { id = id, author = m.guid, rev = 1, time = now - age, char = m.guid, skillLine = prof.line,
				ids = ids, rank = 150 + (k * 11) % 150, maxRank = 300, name = prof.name }
			firstOf[prof.line] = firstOf[prof.line] or m.guid
		end
	end
	-- the guild's catalogue of each profession: every recipe, the last ones nobody has learned, with required levels
	for _, prof in ipairs(PROFESSIONS) do
		if firstOf[prof.line] then
			local lv = {}
			for j = 1, #prof.ids do lv[j] = 1 + (j - 1) * 10 end
			local id = tostring(prof.line)
			sets.recipecat[id] = { id = id, author = firstOf[prof.line], rev = 1, time = now - 2 * DAY, skillLine = prof.line,
				name = prof.name, ids = prof.ids, lv = lv, n = #prof.ids }
		end
	end

	-- Co-play: 30 days of observations, with two groups of friends who play together ------------------------------------
	local groupA, groupB = { 1, 3, 5, 7, 9, 12 }, { 15, 18, 22, 25, 28 }
	local function pairKey(a, b) if a > b then a, b = b, a end return a .. ":" .. b end
	for d = 1, 30 do
		local t = now - d * DAY
		local day = dayOf(t)
		for g, group in ipairs({ groupA, groupB }) do
			if (d + g) % 4 ~= 0 then   -- some days a group does not meet
				local observer = members[group[(d % #group) + 1]]
				local pairs_ = {}
				for i = 1, #group do
					for j = i + 1, #group do
						if rand(5) > 1 then pairs_[pairKey(members[group[i]].guid, members[group[j]].guid)] = 20 + rand(100) end
					end
				end
				if g == 1 and d % 5 == 0 then   -- a little mixing between the groups
					pairs_[pairKey(members[groupA[1]].guid, members[groupB[1]].guid)] = 15 + rand(30)
				end
				-- the observer must be in at least one pair
				local mineSome = false
				for key in pairs(pairs_) do if key:find(observer.guid, 1, true) then mineSome = true end end
				if not mineSome then
					local other = members[group[((d + 1) % #group) + 1]]
					if other.guid ~= observer.guid then pairs_[pairKey(observer.guid, other.guid)] = 30 end
				end
				local id = observer.guid .. ":" .. day .. ":1"
				sets.coplay[id] = { id = id, author = observer.guid, rev = 1, time = t, day = day, observer = observer.guid, pairs = pairs_ }
				-- a second player of the group saw the same minutes: what counts is what two accounts confirm (SPEC-33)
				for k = 1, #group - 1 do
					local second = members[group[((d + k) % #group) + 1]]
					local theirs, mine = {}, false
					for key, minutes in pairs(pairs_) do
						theirs[key] = minutes
						if key:find(second.guid, 1, true) then mine = true end
					end
					if mine then
						local sid = second.guid .. ":" .. day .. ":1"
						sets.coplay[sid] = { id = sid, author = second.guid, rev = 1, time = t, day = day, observer = second.guid, pairs = theirs }
						break
					end
				end
			end
		end
	end

	-- Likes: 40 entries of the ledger, written by the officers (the notaries); the pseudonyms are invented -----------------
	local voters = {}
	for i = 1, 14 do voters[i] = hex(rand, 32) end
	local targets = {}
	for _, acc in ipairs(accounts) do targets[#targets + 1] = acc.main end
	local n = 0
	while n < 40 do
		local target = targets[(rand(#targets) * rand(3)) % #targets + 1]
		local pseudonym = voters[rand(#voters)]
		local id = pseudonym:sub(1, 16) .. ":" .. target
		if not sets.likes[id] then
			local notary = members[1 + (n % 6)].guid   -- the Guild Master and the five officers
			local t = now - rand(60) * DAY
			sets.likes[id] = { id = id, author = notary, rev = 1, time = t, pseudonym = pseudonym, tag = hex(rand, 16), target = target, day = dayOf(t) }
			n = n + 1
		end
	end
	D.guildData.likes.given[members[4].guid] = now - 12 * DAY   -- the player already liked one member

	-- The bank: three tabs (one for officers only), money, logs of 30 days, six requests ------------------------------------
	local reader = members[22]      -- a member (rank 3) captured the open tabs
	local officer = members[4]      -- an officer captured the officers' tab
	local function items(list)
		local parts = {}
		for slot, it in ipairs(list) do parts[slot] = format("%d.%d.%d", slot, it[1], it[2]) end
		return table.concat(parts, ","), #list
	end
	local TABS = {
		{ tab = 1, name = "Consumables", icon = "Interface\\Icons\\INV_Potion_54", author = reader, items = {
			{ 118, 20 }, { 929, 12 }, { 3827, 8 }, { 2455, 15 }, { 858, 10 }, { 1710, 9 }, { 3387, 4 }, { 5634, 6 }, { 6049, 5 }, { 2459, 7 } } },
		{ tab = 2, name = "Materials", icon = "Interface\\Icons\\INV_Ore_Copper_01", author = reader, items = {
			{ 2589, 200 }, { 2592, 160 }, { 4306, 90 }, { 2770, 180 }, { 2771, 120 }, { 2772, 75 }, { 765, 60 }, { 2447, 45 },
			{ 2840, 100 }, { 3575, 66 }, { 5498, 12 }, { 3820, 30 } } },
		{ tab = 3, name = "Officers", icon = "Interface\\Icons\\INV_Misc_Coin_01", author = officer, restricted = true, items = {
			{ 12662, 3 }, { 7078, 4 }, { 7076, 6 }, { 7910, 2 }, { 13926, 1 } } },
	}
	for k, t in ipairs(TABS) do
		local text, count = items(t.items)
		local id = t.author.guid .. ":t" .. t.tab
		sets.bank[id] = { id = id, author = t.author.guid, rev = 1, time = now - (k * 5 + 2) * HOUR, kind = "tab", tab = t.tab, name = t.name,
			icon = t.icon, rank = t.author.rankIndex, restricted = t.restricted, it = text, n = count }
	end
	local GOLD = 10000
	local money = 4835 * GOLD + 4200
	sets.bank[reader.guid .. ":money"] = { id = reader.guid .. ":money", author = reader.guid, rev = 1, time = now - 3 * HOUR, kind = "money", money = money }
	-- money over time and the logs
	local history, level = {}, money - 600 * GOLD
	for d = 30, 0, -1 do
		level = level + (rand(40) - 12) * GOLD
		history[#history + 1] = { t = now - d * DAY, m = math.max(level, 100 * GOLD) }
	end
	history[#history].m = money
	D.guildData.bank.history = history
	local MONEY_KINDS = { "deposit", "deposit", "withdraw", "repair", "deposit" }
	local logMoney, logItems = {}, { {}, {}, {} }
	local ITEM_KINDS = { "deposit", "withdraw", "deposit", "move" }
	for i = 1, 36 do
		local who = members[MAINS[(i * 5) % #MAINS + 1]].name
		local t = now - (i * 20 + rand(15)) * HOUR
		local kind = MONEY_KINDS[i % #MONEY_KINDS + 1]
		logMoney[#logMoney + 1] = format("%s,%s,0,%d,%d", kind, who, (kind == "deposit" and 25 or 12) * GOLD + rand(90) * 100, t)
		local tab = i % 2 + 1
		local list = TABS[tab].items
		local it = list[rand(#list)]
		logItems[tab][#logItems[tab] + 1] = format("%s,%s,%d,%d,%d", ITEM_KINDS[i % #ITEM_KINDS + 1], who, it[1], 1 + rand(10), t)
	end
	local function logRecord(tab, author, entries, restricted)
		local id = author.guid .. ":log:" .. tab
		sets.bank[id] = { id = id, author = author.guid, rev = 1, time = now - 4 * HOUR, kind = "log", tab = tab, rank = tab > 0 and author.rankIndex or nil,
			restricted = restricted, e = table.concat(entries, ";"), n = #entries }
	end
	-- linen given for the guild goal (M13.9)
	for _, g in ipairs({ { 7, 60, 4 }, { 12, 80, 9 }, { 3, 40, 15 } }) do
		logItems[2][#logItems[2] + 1] = format("deposit,%s,2589,%d,%d", members[g[1]].name, g[2], now - g[3] * DAY)
	end
	-- two players read the open logs: a deposit counts with two witnesses (M37.3)
	for _, who in ipairs({ reader, officer }) do
		logRecord(0, who, logMoney)
		logRecord(1, who, logItems[1])
		logRecord(2, who, logItems[2])
	end
	logRecord(3, officer, { format("deposit,%s,12662,3,%d", members[1].name, now - 5 * DAY), format("withdraw,%s,7078,2,%d", officer.name, now - 9 * DAY) }, true)
	-- the requests: one in every state, the player's own among them
	local function request(requester, n, fields, history, status, decider)
		local id = requester.guid .. ":" .. n
		local rec = { id = id, requester = requester.guid, created = fields.created, kind = fields.kind, itemID = fields.itemID, count = fields.count,
			amount = fields.amount, tip = fields.tip, reason = fields.reason, note = fields.note, status = status, history = history }
		rec.author = decider and decider.guid or requester.guid
		rec.rev = decider and 2 or 1
		rec.time = history[#history].t
		sets.bankreq[id] = rec
	end
	local function hist(...) -- { status, by, ago in hours }, ...
		local out = {}
		for i, h in ipairs({ ... }) do out[i] = { s = h[1], by = h[2].guid, t = now - h[3] * HOUR } end
		return out
	end
	local a, b, c = members[7], members[PLAYER_INDEX], members[12]
	request(a, 1, { kind = "withdraw", itemID = 2840, count = 40, reason = "Copper bars for the new smiths", tip = 2 * GOLD,
		created = now - 30 * HOUR },
		hist({ "open", a, 30 }), "open")
	request(c, 1, { kind = "withdraw", amount = 150 * GOLD, reason = "Repair bill after the raid", created = now - 80 * HOUR },
		hist({ "open", c, 80 }), "open")
	request(b, 1, { kind = "deposit", itemID = 4306, count = 30, reason = "Silk from the weekend farming", created = now - 50 * HOUR },
		hist({ "open", b, 50 }), "open")
	request(members[9], 1, { kind = "withdraw", itemID = 929, count = 5, reason = "Potions for the new tank", tip = 5 * GOLD,
		created = now - 120 * HOUR },
		hist({ "open", members[9], 120 }, { "approved", members[1], 100 }), "approved", members[1])
	request(members[15], 1, { kind = "donation", amount = 80 * GOLD, reason = "A gift for the guild", created = now - 200 * HOUR },
		hist({ "open", members[15], 200 }, { "approved", members[3], 190 }, { "fulfilled", members[4], 150 }), "fulfilled", members[4])
	local rejected = members[18]
	request(rejected, 1, { kind = "withdraw", itemID = 12662, count = 2, reason = "For my alt", note = "Officers' tab, ask again after the raid",
		created = now - 260 * HOUR }, hist({ "open", rejected, 260 }, { "rejected", members[5], 240 }), "rejected", members[5])
	request(members[25], 1, { kind = "withdraw", itemID = 2589, count = 50, reason = "No longer needed", created = now - 300 * HOUR },
		hist({ "open", members[25], 300 }, { "cancelled", members[25], 290 }), "cancelled")

	-- The settings the officers chose ------------------------------------------------------------------------------------
	sets.guildcfg.sources = { id = "sources", author = members[1].guid, rev = 1, time = now - 40 * DAY, raid = "accord", loot = "none" }

	-- The timeline (SPEC-12 §7): changes of the roster seen by two officers, the Guild Master and the player. Some were seen by
	-- both, the first one over a few minutes and the other one over days (they are one event when read, TL-09).
	local obsA, obsB = members[1], members[PLAYER_INDEX]
	local ghostGUID = guidOf(70)
	local seen = {}   -- observer guid -> day -> { events }
	local function observe(observer, ev)
		local day = dayOf(ev.b)
		seen[observer.guid] = seen[observer.guid] or {}
		seen[observer.guid][day] = seen[observer.guid][day] or {}
		table.insert(seen[observer.guid][day], ev)
	end
	local function change(ago, who, kind, fields, both)
		local m = type(who) == "number" and members[who] or nil
		local g, name = m and m.guid or ghostGUID, m and m.name or "Vexmoor"
		local at = now - ago * DAY - 7 * HOUR
		local function make(a, b)
			local e = { k = kind, g = g, n = name, a = a, b = b }
			for k, v in pairs(fields) do e[k] = v end
			return e
		end
		observe(obsA, make(at - 1800, at))
		if both then observe(obsB, make(at - 3 * DAY, at + 4 * HOUR)) end
	end
	for k, who in ipairs({ 58, 59, 60 }) do
		local m = members[who]
		change(40 - (k - 1) * 14, who, "join", { r = m.rankIndex, rn = m.rankName, l = math.max(1, m.level - 4) }, k ~= 2)
	end
	change(15, "gone", "leave", { rn = "Member", l = 55 }, true)
	change(30, 25, "rank", { f = 4, t = 3, fn = "Initiate", tn = "Member" }, true)
	change(12, 9, "rank", { f = 3, t = 2, fn = "Member", tn = "Veteran" }, false)
	change(5, 31, "level", { f = members[31].level - 3, t = members[31].level }, false)
	change(2, 12, "level", { f = members[12].level - 1, t = members[12].level }, true)
	change(10, 60, "note", { f = "", t = members[60].note }, false)
	change(1, 33, "note", { f = "Looking for a guild", t = "Raider" }, false)
	for _, observer in ipairs({ obsA, obsB }) do
		local days = {}
		for day in pairs(seen[observer.guid] or {}) do days[#days + 1] = day end
		table.sort(days)
		for _, day in ipairs(days) do
			local list, last = seen[observer.guid][day], 0
			for _, e in ipairs(list) do last = math.max(last, e.b) end
			local id = observer.guid .. ":" .. day .. ":1"
			sets.timeline[id] = { id = id, author = observer.guid, rev = 1, time = last + 600, observer = observer.guid, day = day, ev = list }
		end
	end

	-- Three declared absences (SPEC-12 §7), for members who have not been online for two weeks or more: one declared by the
	-- member, two set by the Guild Master
	local away = 0
	for i = 6, DemoData.MEMBERS do
		local m = members[i]
		if away < 3 and not m.online and m.lastOnlineHours >= 14 * 24 then
			away = away + 1
			local kind = away == 1 and "self" or "off"
			local written = now - (away * 2) * DAY
			sets.absence[m.guid .. ":" .. kind] = { id = m.guid .. ":" .. kind, author = kind == "self" and m.guid or members[1].guid,
				rev = 1, time = written, char = m.guid, from = dayOf(written), ["until"] = dayOf(now + (away * 9) * DAY) }
		end
	end

	-- Five extended notes of the officers (SPEC-12 §5, §7), written by the Guild Master and two officers; one is two lines long
	do
		local texts = {
			{ 7, 1, "Raid leader on Thursdays. Keeps the loot list.\nAsk before changing the raid times." },
			{ 12, 3, "Recruited from the trade channel, very helpful with new players." },
			{ 25, 4, "Asked for a break: exams until the end of the month." },
			{ 33, 1, "Alt of a former member, rejoined in the spring." },
			{ 40, 3, "Enchanter: wants the materials sent by mail, not traded." },
		}
		for k, n in ipairs(texts) do
			local m, author = members[n[1]], members[n[2]]
			sets.onotes[m.guid] = { id = m.guid, author = author.guid, rev = 1, time = now - (k * 3) * DAY, char = m.guid, text = n[3] }
		end
	end

	-- The officer's queue (SPEC-12 §7): four entries of the player, three still to do and one the roster showed done
	do
		local idle = {}
		for i = 21, DemoData.MEMBERS do
			local m = members[i]
			if not m.online and m.lastOnlineHours >= 14 * 24 and i ~= 31 then idle[#idle + 1] = m end
		end
		table.sort(idle, function(a, b)
			if a.lastOnlineHours ~= b.lastOnlineHours then return a.lastOnlineHours > b.lastOnlineHours end
			return a.index < b.index
		end)
		local queue = {}
		local function entry(m, daysAgo, op, fields)
			local e = { n = #queue + 1, g = m.guid, name = m.name, op = op, created = now - daysAgo * DAY, by = members[PLAYER_INDEX].guid,
				status = "open" }
			for k, v in pairs(fields or {}) do e[k] = v end
			queue[#queue + 1] = e
		end
		entry(members[25], 4, "demote", { fromRank = 3, toRank = 4 })
		entry(idle[1] or members[59], 3, "remove", { fromRank = (idle[1] or members[59]).rankIndex })
		entry(idle[2] or members[58], 2, "note", { noteKind = "public", text = "Away since the summer" })
		local done = members[9]
		entry(done, 12, "promote", { fromRank = done.rankIndex + 1, toRank = done.rankIndex, status = "done", closed = now - 2 * DAY })
		D.guildData.officer = { queue = queue, queueSeq = #queue }
	end

	-- Two craft requests the player wrote to crafters of the lists above: the reminders of the Action Center (SPEC-13)
	D.guildData.craftAsks = {
		{ guid = members[7].guid, recipeId = 2660, at = now - 2 * DAY },
		{ guid = members[3].guid, recipeId = 7418, at = now - 3 * HOUR },
	}

	-- Five craft orders in different states (SPEC-17 §11), outside D.sets: Core/Demo.lua puts them in place only while the
	-- switch `econ` is on. The player (member 2) buys three, crafts one; one delivery is confirmed by one side only.
	do
		local orders = {}
		local function order(n, buyer, crafter, recipe, count, daysAgo, fields, step, stepAgo)
			local b, c = members[buyer], members[crafter]
			local created = now - daysAgo * DAY
			local id = "O:" .. b.guid .. ":" .. n
			local rec = { id = id, author = b.guid, rev = 1, time = created, crafter = c.guid, recipe = recipe, count = count,
				mats = "buyer", created = created, state = "open" }
			for k, v in pairs(fields or {}) do rec[k] = v end
			orders[id] = rec
			if step then
				local at = now - stepAgo * HOUR
				local part = "A" .. id:sub(2)
				orders[part] = { id = part, author = c.guid, rev = 1, time = at, crafter = c.guid, state = step, at = at }
			end
			return id
		end
		order(1, PLAYER_INDEX, 7, 2663, 2, 1, { price = "mats + tip", note = "No hurry." })
		order(1, 12, PLAYER_INDEX, 2330, 5, 0.2, { mats = "crafter", price = "5g" })
		order(2, PLAYER_INDEX, 3, 7418, 1, 4, { mats = "mixed" }, "ready", 3)
		order(1, 18, 22, 2331, 10, 3, nil, "working", 20)
		order(3, PLAYER_INDEX, 5, 2332, 3, 6, nil, "handed", 5)
		D.orders = orders

		-- The materials of some of the recipes ordered above (the material demand), as the game would give them: item ids
		-- only, the names come from the game's own item data. The others (2331) stay "unknown".
		local function mats(out, ...)
			return { out = out, made = 1, r = { ... }, at = now, build = "demo" }
		end
		D.reagents = {
			[2663] = mats(2853, { 2840, 2 }),
			[2330] = mats(118, { 2447, 1 }, { 765, 1 }, { 3371, 1 }),
			-- the shopping list's (M13.4): a bolt of silk is an intermediate of the shirt
			[3839] = mats(4305, { 4306, 4 }),
			[3871] = mats(4334, { 4305, 3 }, { 2321, 1 }),
			[3276] = mats(2581, { 2589, 2 }),
		}

		-- A shopping list of three recipes with an intermediate, and an invented inventory of two characters (SPEC-17 §11):
		-- Core/Demo.lua puts them in the account copy only, under the connected character and one alt. No prices.
		D.shopping = { list = { { recipe = 3871, n = 2, line = 197 }, { recipe = 3839, n = 2, line = 197 },
			{ recipe = 3276, n = 10, line = 129 } }, breakdown = true }
		D.inventory = {
			me = { bags = { [4306] = 10, [2589] = 12, [2321] = 1, [2318] = 40, [2319] = 6, [2320] = 8 }, bank = { [4305] = 1 },
				mail = {}, hoursAgo = { 0, 30, 2 } },
			alt = { name = "Demo alt", bags = { [4306] = 6, [2319] = 14 }, bank = { [2589] = 4, [2320] = 2 }, hoursAgo = { 50, 120 } },
		}

		-- The levelling assistant (SPEC-21 §10, switch `professions`): the invented character at Leatherworking 87, what the
		-- profession window would have shown of some recipes (grey and orange; the yellow one is estimated), their invented
		-- materials and the ones learned. Recipe and item ids only: the names come from the game.
		do
			local obs, reagents = {}, {}
			local function recipe(id, orange, grey, out, ...)
				obs[id] = { l = 165, o = orange, grey = grey, build = "demo" }
				reagents[id] = mats(out, ...)
			end
			recipe(3753, 25, 85, 4237, { 2318, 2 }, { 2320, 1 })
			recipe(3763, 80, 130, 4246, { 2318, 6 }, { 2320, 2 })
			recipe(2159, 85, 135, 2308, { 2318, 10 }, { 2321, 2 })
			recipe(20648, 100, 110, 2319, { 2318, 4 })
			recipe(2165, 100, 130, 2313, { 2319, 4 }, { 2320, 1 })
			recipe(7135, 115, 165, 5961, { 2319, 12 }, { 2321, 1 })
			recipe(20649, 150, 160, 4234, { 2319, 5 })
			recipe(3780, 150, 190, 4265, { 4234, 5 }, { 2321, 1 })
			recipe(3760, 150, 200, 3719, { 4234, 5 }, { 2321, 2 })
			recipe(10482, 200, 240, 8172, { 4304, 1 }, { 4289, 1 })
			recipe(10507, 205, 245, 8173, { 4304, 5 }, { 4291, 1 })
			-- to buy or loot: shown as "Other recipes", never in the route
			recipe(3762, 100, 150, 4244, { 2319, 4 }, { 4289, 1 })
			recipe(9072, 120, 165, 7284, { 2319, 8 }, { 2321, 2 })
			D.levelling = { line = 165, skills = { { skillID = 165, name = "Leatherworking", rank = 87, maxRank = 150 } },
				learned = { 2159, 3753, 3763, 20648 }, obs = obs, reagents = reagents }
		end

		-- Three wishlists (SPEC-17 §11): the player's and two members'.
		local wish = {}
		local function list(index, hoursAgo, note, entries)
			local guid, t = members[index].guid, now - hoursAgo * HOUR
			local e = {}
			for i, w in ipairs(entries) do
				e[i] = { i = w[1], n = w[2], u = tonumber(date("!%Y%m%d", now + w[3] * DAY)), s = w[4] }
			end
			wish["W:" .. guid] = { id = "W:" .. guid, author = guid, rev = 1, time = t, e = e, note = note }
		end
		list(PLAYER_INDEX, 5, "For first aid and the new bags", { { 2589, 40, 9 }, { 4306, 12, 12, "sl" } })
		list(3, 20, nil, { { 2840, 20, 4 }, { 2589, 10, 1 } })
		list(7, 50, "No hurry", { { 774, 3, 20 } })
		D.wish = wish

		-- Six posts of the buy and sell board and a deal half way (SPEC-17 §11): the player's post that member 3
		-- confirmed and the player has not yet.
		local board = {}
		local function post(index, n, hoursAgo, kind, item, count, price, note)
			local guid, t = members[index].guid, now - hoursAgo * HOUR
			local id = "P:" .. guid .. ":" .. n
			board[id] = { id = id, author = guid, rev = 1, time = t, kind = kind, item = item, count = count, price = price,
				note = note, ["until"] = t + 3 * DAY, state = "open" }
			return id
		end
		local function answer(id, index, hoursAgo, state, note)
			local guid = members[index].guid
			local key = "D" .. id:sub(2) .. ":" .. guid
			board[key] = { id = key, author = guid, rev = 1, time = now - hoursAgo * HOUR, state = state, note = note }
		end
		local mine = post(PLAYER_INDEX, 1, 20, "wts", 2589, 40, "1g per stack", "In the bank until tonight")
		answer(mine, 3, 2, "done")
		answer(post(PLAYER_INDEX, 2, 6, "wtb", 4306, 12, "your price"), 7, 1, "want", "I have eight")
		post(3, 1, 3, "wts", 2840, 20, "2g")
		post(7, 1, 30, "wtb", 774, 3, "50s each")
		answer(post(12, 1, 9, "wts", 118, 10, "5s each"), 18, 4, "want")
		post(18, 1, 45, "wtb", 2447, 60, nil, "Any amount helps")
		D.board = board

		-- Two guild goals (SPEC-17 §11), counted from the demo's bank logs: linen still open, gold reached.
		local goals, officer = {}, members[1]
		local function goal(n, daysAgo, daysLeft, fields)
			local t = now - daysAgo * DAY
			local rec = { id = "G:" .. (floor(t) + n), author = officer.guid, rev = 1, time = t, start = dayOf(t),
				ends = dayOf(now + daysLeft * DAY), state = "open" }
			for k, v in pairs(fields) do rec[k] = v end
			goals[rec.id] = rec
		end
		goal(1, 28, 12, { kind = "items", item = 2589, target = 500, title = "Linen for the guild bags",
			note = "Put it in the Materials tab." })
		goal(2, 20, 25, { kind = "gold", target = 100 * 10000, title = "Gold for the repairs" })
		D.goals = goals

		-- Four announcements of the board (SPEC-18 §8): one pinned, one new, one that ends tomorrow. The player is
		-- recorded as having read the others (Core/Demo.lua, only while the switch `bulletin` is on).
		local news, read = {}, {}
		local function announce(n, hoursAgo, daysLeft, title, body, pin, unread)
			local t = floor(now - hoursAgo * HOUR)
			local id = "N:" .. officer.guid .. ":" .. n
			news[id] = { id = id, author = officer.guid, rev = 1, time = t, title = title, body = body, pin = pin,
				["until"] = dayOf(now + daysLeft * DAY), created = t, state = "open" }
			if not unread then read[id] = 1 end
		end
		announce(1, 200, 20, "Raid nights: Wednesday and Sunday",
			"Invites at 20:30, first pull at 20:45.\nSign up on the Events page before noon.", true)
		announce(2, 5, 12, "New bank tab for materials", "Put herbs and ore in the Materials tab.", nil, true)
		announce(3, 90, 1, "Screenshot for the guild page", "Meet in the capital tomorrow evening.")
		announce(4, 40, 30, "Welcome to our new members", "Say hello in guild chat, and ask anything you need.")
		D.news, D.newsRead = news, read

		-- Five guild messages of the history (SPEC-18 §8): one found between two days, one an officer hid. The game of
		-- the copy shows the newest (Core/Demo.lua).
		local motd, here = {}, {}
		local function message(by, daysAgo, text, betweenDays, seen)
			local at = floor(now - daysAgo * DAY)
			local id = ns.MotdHistory.Id(text, at)
			motd[id] = { id = id, author = by.guid, rev = 1, time = at, text = text, at = at,
				after = betweenDays and floor(at - betweenDays * DAY) or nil }
			if seen then here[id] = at end
			return id
		end
		message(officer, 40, "Welcome! The guild handbook is under Community.")
		message(members[3], 21, "Bring flasks on raid nights.", 2)
		local false_ = message(members[8], 12, "Free gold for the first ten who whisper me.")
		motd["X:" .. false_] = { id = "X:" .. false_, author = officer.guid, rev = 1, time = floor(now - 11 * DAY) }
		message(officer, 6, "Guild screenshot on Saturday evening.", nil, true)
		D.motdText = "Raid invites at 20:30. Sign up before noon."
		message(officer, 1, D.motdText, nil, true)
		D.motd, D.motdHere = motd, here

		-- Three polls (SPEC-18 §8): one open and not voted, one open with live totals, one closed with its results. The
		-- ballots are invented pseudonyms (nobody's): in the demo nothing is sent and no vote goes to a notary.
		local polls, ballots, voted = {}, {}, {}
		local function poll(hoursAgo, hoursLeft, q, options, results, counts, mine)
			local t = floor(now - hoursAgo * HOUR)
			local id = "Q:" .. t
			polls[id] = { id = id, author = officer.guid, rev = 1, time = t, q = q, o = options, closes = t + (hoursAgo + hoursLeft) * HOUR,
				results = results, created = t, state = "open" }
			local k = 0
			for o, n in ipairs(counts or {}) do
				for _ = 1, n do
					k = k + 1
					local a = ("%08x%08x"):format(t % 2147483647, k)
					local bid = "B:" .. t .. ":" .. a
					ballots[bid] = { id = bid, author = officer.guid, rev = 1, time = t, poll = id, o = o,
						p = a .. a, t = ("%08x%08x"):format(k, t % 2147483647) }
				end
			end
			if mine then voted[id] = { o = mine, at = floor(now - HOUR) } end
		end
		poll(20, 52, "Which evening for the guild screenshot?", { "Friday", "Saturday", "Sunday" }, "end", { 2, 4, 1 })
		poll(30, 18, "Next old raid for transmog?", { "Molten Core", "Black Temple", "Ulduar" }, "live", { 3, 5, 2 }, 2)
		poll(120, -24, "Guild bank: buy the next tab?", { "Yes", "Not yet" }, "end", { 9, 3 }, 1)
		D.polls, D.ballots, D.pollsVoted = polls, ballots, voted

		-- Three notes that came with likes to the player (SPEC-18 §8), one signed: kept only on this computer, never sent.
		local target = members[PLAYER_INDEX].guid
		local function short(m) return (m.name:match("^([^%-]+)")) end
		D.kudos = {
			["0a1b2c3d4e5f6071:" .. target] = { r = "Thanks for the Onyxia run!", day = dayOf(now - 2 * DAY),
				at = floor(now - 2 * DAY) },
			["1b2c3d4e5f607182:" .. target] = { r = "You always help the new ones. Thank you.", s = short(members[3]),
				day = dayOf(now - 5 * DAY), at = floor(now - 5 * DAY) },
			["2c3d4e5f60718293:" .. target] = { r = "Best tank of the week.", day = dayOf(now - 9 * DAY), at = floor(now - 9 * DAY) },
		}
	end

	-- Four rare sightings (SPEC-19 §9), one dead: Core/Demo.lua puts them in place only while the switch `community`
	-- is on. Invented creatures' times; only zone names, never a place in them.
	do
		local function sighting(index, minutesAgo, u, n, c, z, s)
			local m = members[index]
			return { u = u, n = n, c = c, z = z, s = s, at = floor(now - minutesAgo * 60), by = m.name:match("^([^%-]+)"),
				byClass = m.classFile }
		end
		D.rares = {
			sighting(3, 4, 14276, "Scargil", "rare", "Hillsbrad Foothills", "alive"),
			sighting(7, 18, 6118, "Varo'then's Ghost", "rare", "Azshara", "alive"),
			sighting(12, 47, 14471, "Setis", "rareelite", "Silithus", "dead"),
			sighting(18, 80, 6109, "Azuregos", "worldboss", "Azshara", "alive"),
		}
	end

	-- Ten entries of the guild legacy (SPEC-19 §9), one hidden (only officers see it): Core/Demo.lua puts them in place
	-- only while the switch `community` is on.
	do
		local legacy, officer = {}, members[2]
		local function short(m) return (m.name:match("^([^%-]+)")) end
		local function dayAt(days) return floor(now - days * DAY) end
		local function auto(kind, key, daysAgo, t, indexes, lvl)
			local by = members[indexes[1]]
			local who = {}
			for i, index in ipairs(indexes) do who[i] = short(members[index]) end
			local id = ("L:%s:%s"):format(kind, key or by.guid)
			local at = dayAt(daysAgo)
			legacy[id] = { id = id, author = by.guid, rev = 1, time = at, t = t or who[1], who = who, at = at, lvl = lvl }
			return id
		end
		local function written(daysAgo, factDaysAgo, title, text, indexes)
			local at, who = dayAt(daysAgo), nil
			for _, index in ipairs(indexes or {}) do
				who = who or {}
				who[#who + 1] = short(members[index])
			end
			local id = "O:" .. at
			legacy[id] = { id = id, author = officer.guid, rev = 1, time = at, title = title, text = text,
				day = dayOf(now - factDaysAgo * DAY), who = who }
		end
		auto("boss", 672, 3, "Ragnaros", { 3, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12 })
		auto("boss", 1084, 17, "Onyxia", { 1, 2, 3, 4, 5, 6, 7, 8 })
		auto("boss", 663, 24, "Lucifron", { 5, 1, 2, 3 })
		auto("max", nil, 52, nil, { 2 }, DemoData.MAX_LEVEL)
		auto("prof", 171, 33, "Alchemy", { 4 }, 300)
		auto("prof", 393, 12, "Skinning", { 6 }, 300)
		auto("ach", 1283, 8, "Champion of the Frozen Wastes", { 7 })
		written(40, 400, "The guild is founded", "Nine players, one tabard.", { 1, 2, 3 })
		written(10, 90, "First guild meeting in person", "Twelve of us came.", {})
		local false_ = auto("boss", 999, 6, "Hogger", { 9 })
		legacy["X:" .. false_] = { id = "X:" .. false_, author = officer.guid, rev = 1, time = dayAt(5),
			why = "Not a raid boss." }
		D.legacy = legacy
	end

	-- Six guild builds (SPEC-19 §9): two raid builds of the player's class and four of other classes and contexts. The
	-- codes are made for the trees the client gives; where it gives none, for trees of no print (shown without them).
	-- Core/Demo.lua puts them in place only while the switch `community` is on.
	if ns.TalentCode and ns.TalentShape and ns.Specs then
		local officer, builds = members[1], {}
		local mine = members[PLAYER_INDEX].classFile
		local function other(skip)
			for _, cls in ipairs(ns.Specs.ORDER) do
				if cls ~= mine then
					if skip == 0 then return cls end
					skip = skip - 1
				end
			end
		end
		-- `points` spent inside the game's rules, up to 31 in the tree `main` and the rest in the others
		local function talents(cls, main, points)
			local shape = ns.TalentShape.Of(cls)
			local trees = { {}, {}, {} }
			if not shape then
				trees[main] = { [1] = 5, [2] = 5, [3] = 3, [4] = 2 }
				return "0000", trees
			end
			local left = points
			for i, t in ipairs({ main, main % 3 + 1, (main + 1) % 3 + 1 }) do
				local room, rows = math.min(left, i == 1 and 31 or left), {}
				for pos, talent in ipairs(shape.trees[t]) do
					local above = 0
					for row, n in pairs(rows) do if row < talent.row then above = above + n end end
					local req = talent.req or 0
					if room > 0 and above >= (talent.row - 1) * ns.TalentCode.ROW_POINTS
						and (req == 0 or trees[t][req] == shape.trees[t][req].max) then
						local rank = math.min(talent.max, room)
						trees[t][pos] = rank
						rows[talent.row] = (rows[talent.row] or 0) + rank
						room, left = room - rank, left - rank
					end
				end
			end
			return shape.print, trees
		end
		local function add(daysAgo, cls, main, ctx, title, note, points, into)
			local n = floor(now - daysAgo * DAY)
			local print_, trees = talents(cls, main, points)
			local code = ns.TalentCode.Encode(cls, print_, trees)
			if not code then return end
			;(into or builds)["T:" .. n] = { id = "T:" .. n, author = officer.guid, rev = 1, time = n, cls = cls,
				spec = ns.Specs.Of(cls)[main].spec, ctx = ctx, title = title, note = note, code = code, created = n,
				edited = n, state = "open" }
		end
		add(2, mine, 1, "raid", "Raid, main build", "The one we ask for on raid nights.", 51)
		add(9, mine, 2, "raid", "Raid, off build", "When we need more damage on adds.", 51)
		add(5, mine, 1, "level", "Levelling to 40", "Take the damage talents first.", 31)
		add(12, other(0), 3, "raid", "Molten Core", "", 51)
		add(20, other(1), 2, "dungeon", "Five-player runs", "Bring your crowd control.", 41)
		add(33, other(2), 3, "pvp", "Battlegrounds", "Survival first.", 51)
		D.builds = builds

		-- The Builds destination (SPEC-24 §13, M18.13): for the player's class and one other, a raid build for every spec,
		-- a gear set, a stat priority and two guides per spec (the other class: one spec); Core/Demo.lua puts them in
		-- place only while the switch `buildkit` is on. The items are numbers the client names (like the bank's); the
		-- choice, the titles and the texts are invented. "You have it" marks two slots for the play (buildkitHave).
		local extra, kit = {}, {}
		local friend = other(0)
		add(4, mine, 3, "raid", "Raid, third spec", "For the nights we are short of this role.", 51, extra)
		add(6, friend, 1, "raid", "Raid, first spec", "", 51, extra)
		add(7, friend, 2, "raid", "Raid, second spec", "", 51, extra)
		D.buildkitBuilds = extra
		local ITEMS = {   -- slot = { item, alternative }
			[1] = { 16866 }, [2] = { 18814 }, [3] = { 16868 }, [15] = { 17102 }, [5] = { 16865 }, [9] = { 16861 },
			[10] = { 16863 }, [6] = { 16864 }, [7] = { 16867 }, [8] = { 16862 }, [11] = { 17063, 18821 },
			[12] = { 18821 }, [13] = { 11815 }, [14] = { 13965 }, [16] = { 18832 }, [17] = { 18832 }, [18] = { 17069 },
		}
		local SLOT_NOTES = { [11] = "Raid boss", [16] = "Crafted" }
		local STATS = { { "HIT", ">", "up to the cap" }, { "STR", ">=" }, { "CRIT", "=" }, { "AP", ">" }, { "AGI", "" } }
		local at = floor(now - 3 * DAY)
		local function kitRec(id, daysAgo, fields)
			fields.id, fields.author, fields.rev, fields.time = id, officer.guid, 1, floor(now - daysAgo * DAY)
			kit[id] = fields
		end
		local guideN = at - 100   -- created before the revision's time
		local function guide(cls, spec, title, body, order)
			guideN = guideN + 1
			kitRec("G:" .. guideN, 3, { cls = cls, spec = spec, ctx = "raid", title = title, body = body, order = order,
				created = guideN })
		end
		for _, cls in ipairs({ mine, friend }) do
			for t, row in ipairs(ns.Specs.Of(cls)) do
				if cls == mine or t == 1 then
					local g = {}
					for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }) do
						local e = ITEMS[slot]
						local line = slot .. ":" .. e[1] .. (e[2] and ("," .. e[2]) or "")
						if SLOT_NOTES[slot] then line = line .. ":" .. SLOT_NOTES[slot] end
						g[#g + 1] = line
					end
					kitRec("S:" .. cls .. ":" .. row.spec .. ":raid", 2 + t, { title = "First raid weeks",
						note = "What we look for first. Ask an officer before you spend points.", g = g })
					local rows = {}
					for i, r in ipairs(STATS) do
						rows[i] = r[1] .. (i < #STATS and r[2] or "") .. (r[3] and (":" .. r[3]) or "")
					end
					kitRec("P:" .. cls .. ":" .. row.spec .. ":raid", 3 + t, { note = "Hit first, then the rest.", s = rows })
					guide(cls, row.spec, "Your first raid night",
						"# Before the pull\nBring your consumables and repair.\n\n## During the fight\n- Stay with your group\n"
						.. "- Watch the raid leader's marks\n\n1. Listen\n2. Help\n3. Ask", 1)
				end
			end
			guide(cls, "ALL", "Raid etiquette", "Be on time. Say when you leave. Thank the healers.", 2)
		end
		D.buildkit = kit
		D.buildkitHave = { [ITEMS[1][1]] = true, [ITEMS[2][1]] = true }
	end

	-- Bingo and bounties (SPEC-19 §9): one result, three bounties (one with a winner) and two claims. Core/Demo.lua
	-- puts them in place, with the player's card, only while the switch `community` is on.
	do
		local records, officer = {}, members[2]
		local function add(id, author, at, fields)
			fields.id, fields.author, fields.rev, fields.time = id, author.guid, 1, floor(at)
			records[id] = fields
		end
		local function bounty(daysAgo, days, title, text, winners, state)
			local n = floor(now - daysAgo * DAY)
			add("Y:" .. n, officer, n, { title = title, text = text, ["until"] = dayOf(n + days * DAY), max = winners,
				created = n, state = state })
			return n
		end
		local kill = bounty(6, 20, "Defeat Azuregos with the guild", "Bring a raid, take a screenshot.", 3, "open")
		bounty(2, 14, "Bring 20 Runecloth to the bank", "", 2, "open")
		local fish = bounty(12, 10, "Catch a rare fish", "Any rare fish counts.", 1, "closed")
		local function claim(n, index, hoursAgo, note)
			local m, at = members[index], floor(now - hoursAgo * HOUR)
			add(("C:%d:%s"):format(n, m.guid), m, at, { note = note, at = at, state = "open" })
			return m, at
		end
		claim(kill, 5, 30, "Tonight's run")
		local winner = claim(fish, 8, 200, "Got one at the lake")
		add(("A:%d:%s"):format(fish, winner.guid), officer, now - 150 * HOUR, { at = floor(now - 150 * HOUR) })
		if ns.Bingo then
			local at, m = floor(now - 60), members[6]
			add(("P:%s:%s"):format(ns.Bingo.Week(at), m.guid), m, at, { m = 7, l = 1, at = at })
		end
		D.bingo = { records = records }
	end

	-- Two quiz results and a Secret Santa that was drawn (SPEC-19 §9): the player joined, and its own pair opens with the
	-- demo's key. Core/Demo.lua puts them in place only while the switch `community` is on.
	if ns.Quiz and ns.Santa and ns.Hash then
		local officer, quiz = members[1], {}   -- the Guild Master; the player (members[2]) only plays
		local function result(daysAgo, title, q, names, pts)
			local n = floor(now - daysAgo * DAY)
			local id = ("R:%s:%d"):format(officer.guid, n)
			quiz[id] = { id = id, author = officer.guid, rev = 1, time = n + 1200, title = title, q = q, p = #names + 4,
				top = names, pts = pts, at = n + 1200 }
		end
		result(3, "Azeroth trivia", 10, { members[5].name, members[8].name, members[3].name }, { 8, 7, 5 })
		result(17, "Dungeon bosses", 8, { members[6].name, members[5].name }, { 6, 6 })
		local santa, n = {}, floor(now - 20 * DAY)
		local eventId = ("S:%s:%d"):format(officer.guid, n)
		local function add(id, author, fields)
			fields.id, fields.author, fields.rev, fields.time = id, author, 1, fields.time or n
			santa[id] = fields
		end
		add(eventId, officer.guid, { title = "Winter Veil gifts", note = "Up to 5 gold, or something you made.",
			join = dayOf(now - 5 * DAY), gift = dayOf(now + 10 * DAY), created = n, state = "open",
			cs = ns.Hash.SHA256Hex("demo commitment"):sub(1, 32) })
		local circle = { me, members[3], members[5], members[6], members[8], members[4] }
		local wishes = { "Anything with a dragon", "Herbs for my potions", nil, "A pet", "Cloth, lots of cloth", nil }
		for i, m in ipairs(circle) do
			add(("J:%d:%s"):format(n, m.guid), m.guid, { wish = wishes[i], at = n + i * 3600, state = "in", time = n + i * 3600 })
		end
		local drawnAt = floor(now - 4 * DAY)
		add("D:" .. n, officer.guid, { k = #circle, at = drawnAt, time = drawnAt })
		local myKey = ns.Hash.SHA256Hex("demo santa key")
		for i, m in ipairs(circle) do
			local key = i == 1 and myKey or ns.Hash.SHA256Hex("demo santa key " .. i)
			local g, c = ns.Santa.Seal(key, eventId, circle[i % #circle + 1].guid)
			add(("P:%d:%s"):format(n, g), officer.guid, { c = c, time = drawnAt })
		end
		D.quiz = quiz
		D.santa = { records = santa, event = eventId, key = myKey }
	end

	-- Six listings of the guild group finder and two applications to the player's own (SPEC-13 §6.10), outside D.sets:
	-- Core/Demo.lua puts them in place only while the switch `groups` is on.
	do
		local player = members[PLAYER_INDEX]
		local listings = {}
		local function listing(m, n, minutesAgo, fields)
			local created = now - minutesAgo * 60
			local rec = { id = m.guid .. ":" .. n, author = m.guid, rev = 1, time = created, created = created, ends = created + 2 * HOUR,
				status = "open", have = 1, size = 5, min = 1, max = 60 }
			for k, v in pairs(fields) do rec[k] = v end
			listings[rec.id] = rec
			return rec
		end
		local own = listing(player, 1, 12, { kind = "dungeon", act = 329, min = 55, max = 60, have = 2, need = { t = 1, h = 1, d = 1 },
			note = "Full clear, quests welcome", meet = "At the bank" })
		local online = {}
		for _, m in ipairs(members) do
			if m.online and m ~= player then online[#online + 1] = m end
		end
		listing(online[1], 1, 4, { kind = "dungeon", act = 36, min = 15, max = 25, need = { t = 0, h = 1, d = 2 }, have = 2,
			note = "Quests first, then the full run" })
		listing(online[2], 1, 18, { kind = "raid", act = 409, size = 40, min = 60, have = 22, need = { t = 1, h = 4, d = 8 },
			note = "Bring fire resistance", meet = "Entrance, 20:45" })
		listing(online[3], 1, 27, { kind = "quest", act = "Stranglethorn Vale", min = 30, max = 45, need = { t = 0, h = 0, d = 2 } })
		listing(online[4], 1, 41, { kind = "help", act = "Elwynn Forest", size = 2, need = { t = 0, h = 0, d = 1 },
			note = "Need a hand with an elite" })
		listing(online[5], 1, 55, { kind = "farm", act = "Un'Goro Crater", min = 48, need = { t = 0, h = 1, d = 2 } })
		local apps = {}
		apps[online[6].name] = { r = "t", c = "I know the place", l = 60, at = now - 6 * 60, guid = online[6].guid }
		apps[online[7].name] = { r = "h", l = 58, at = now - 2 * 60, guid = online[7].guid }
		D.groups = { listings = listings, own = own.id, apps = apps }
	end

	-- The recruitment text (SPEC-16 §3, §8), outside D.sets: Core/Demo.lua puts them in place only while the switch
	-- `recruit` is on. An open season, a target composition it misses two roles of, and the handbook's Guild info page.
	do
		-- role -> class -> tree: the classes of Data/Specs.lua that can fill it
		local PICKS = {
			tank = { WARRIOR = "PROTECTION", PALADIN = "PROTECTION", DRUID = "FERAL" },
			healer = { PRIEST = "HOLY", PALADIN = "HOLY", SHAMAN = "RESTORATION", DRUID = "RESTORATION" },
			melee = { ROGUE = "COMBAT", WARRIOR = "FURY", SHAMAN = "ENHANCEMENT" },
			ranged = { MAGE = "FROST", HUNTER = "MARKSMANSHIP", WARLOCK = "DESTRUCTION" },
		}
		local officer, opened = members[1], now - 20 * DAY
		local season = { ["S:1"] = { id = "S:1", author = officer.guid, rev = 1, time = opened, kind = "season", n = 1,
			name = "First season", start = dayOf(opened), opened = opened } }
		local taken = {}   -- one declaration per account (SEA-05)
		for _, acc in ipairs(accounts) do
			for k = 2, #acc.members do taken[acc.members[k]] = true end
		end
		local function declare(role, count)
			for i, m in ipairs(members) do
				local spec = PICKS[role][m.classFile]
				if count > 0 and spec and not taken[i] and i ~= PLAYER_INDEX then
					taken[i], count = true, count - 1
					local id, first = "E:1:" .. m.guid, opened + i * HOUR
					season[id] = { id = id, author = m.guid, rev = 1, time = first, kind = "entry", n = 1, class = m.classFile,
						ms1 = { spec = spec, role = role }, unsure = false, first = first }
				end
			end
		end
		declare("tank", 1)
		declare("healer", 2)
		declare("melee", 2)
		declare("ranged", 3)
		D.recruit = {
			season = season,
			guildcfg = { target = { id = "target", author = officer.guid, rev = 1, time = opened, size = 10, tank = 2, healer = 3,
				melee = 2, ranged = 3 } },
			handbook = { ["P:info"] = { id = "P:info", author = officer.guid, rev = 1, time = now - 10 * DAY, title = "Guild info",
				order = 10, body = "# About us\nA relaxed guild that raids twice a week and helps new players with their first "
					.. "dungeons.\n\n# Schedule\nWednesday and Sunday, from 21:00." } },
		}
		-- Three trials (SPEC-16 §4, §8) of the members who joined last: one that ends today, one extended, one closed
		-- (passed), with two notes of the officers
		local trials = {}
		local function trial(who, author, startAgo, days, endsIn, closedAgo)
			local m = members[who]
			local start = dayOf(now - startAgo * DAY)
			local id = "T:" .. m.guid .. ":" .. start
			trials[id] = { id = id, author = members[author].guid, rev = 1 + (endsIn ~= days - startAgo and 1 or 0) + (closedAgo and 1 or 0),
				time = now - (closedAgo or startAgo) * DAY, char = m.guid, start = start, days = days,
				ends = dayOf(now + endsIn * DAY), state = closedAgo and "passed" or "open",
				closed = closedAgo and dayOf(now - closedAgo * DAY) or nil }
			return id
		end
		local function trialNote(id, author, daysAgo, text)
			local by = members[author].guid
			local nid = "N:" .. id:sub(3) .. ":" .. by
			trials[nid] = { id = nid, author = by, rev = 1, time = now - daysAgo * DAY, char = id:match("^T:([^:]+):"), text = text }
		end
		local today = trial(60, 1, 14, 14, 0)
		trialNote(today, 1, 3, "Comes to every dungeon night, asks good questions.")
		trialNote(today, 3, 1, "Late twice for the raid: talk to them before deciding.")
		trial(59, 3, 20, 14, 10)
		trial(58, 1, 40, 14, -26, 25)
		D.recruit.trials = trials
		-- Five mentor offers (SPEC-16 §6, §8) of members who play together, one per account; the members on trial above
		-- are the new members the officers get suggestions for
		local offers = {}
		for k, offer in ipairs({
			{ 1, { "raids", "dungeons" }, "Raid nights and first dungeons." },
			{ 5, { "leveling", "addons" }, "Ask me about addons." },
			{ 9, { "pvp" } },
			{ 15, { "professions", "leveling" }, "Crafting questions welcome." },
			{ 22, { "dungeons", "professions", "addons" } },
		}) do
			local m = members[offer[1]]
			local id = "M:" .. m.guid
			offers[id] = { id = id, author = m.guid, rev = 1, time = now - (12 - k) * DAY, on = true, topics = offer[2], note = offer[3] }
		end
		D.recruit.mentor = offers
		-- The welcome checklist (SPEC-16 §5, §8) of the player as a new member, two items ticked; no chat line
		D.onboarding = { [members[PLAYER_INDEX].guid] = { joined = now - 2 * DAY, how = "seen", known = true, notified = true,
			done = { read = now - DAY, main = now - DAY } } }
	end

	-- The addon census (SPEC-13 §8): the lists of the members with the addon, outside D.sets: Core/Demo.lua puts them in
	-- place only while the switch `census` is on. { folder, how many of ten have it, title, newer version, older one }.
	do
		local ADDONS = {
			{ "AzerothAccord", 10, "Azeroth Accord", "0.9.0", "0.8.0" }, { "Details", 4, "Details! Damage Meter", "10.2", "10.1" },
			{ "Bagnon", 5, nil, "2.13", "2.12" }, { "BigWigs", 3, "BigWigs Bossmods", "v320", "v318" },
			{ "DBM-Core", 6, "Deadly Boss Mods", "11.0.2", "11.0.1" }, { "Gargul", 3, nil, "7.1", "7.0" },
			{ "Leatrix_Plus", 2, "Leatrix Plus", "4.0" }, { "Questie", 8, nil, "9.1.0", "9.0.3" },
			{ "RaidCore", 1, nil, "1.4" }, { "WeakAuras", 4, nil, "5.19", "5.18" },
		}
		local lists = {}
		for i, m in ipairs(members) do
			if D.hasAddon[m.guid] then
				local l = {}
				for k, a in ipairs(ADDONS) do
					if a[2] >= 10 or (i * 7 + k * 3) % 10 < a[2] then
						local version = (i % 4 == 0 and a[5]) or a[4]
						l[#l + 1] = { a[1], version, a[3] }
					end
				end
				lists[m.guid] = { id = m.guid, author = m.guid, rev = 1, time = now - (i % 48 + 1) * HOUR, l = l }
			end
		end
		D.addons = lists
		-- the addons an officer pinned for the guild (SPEC-13 §8.8), one of them nobody uses any more
		D.addonpins = { pins = { id = "pins", author = members[1].guid, rev = 1, time = now - 3 * DAY,
			l = { { "DBM-Core", "Deadly Boss Mods" }, { "Details", "Details! Damage Meter" }, { "Questie" } } } }
	end

	-- The quest logs (SPEC-20 §10), outside D.sets: Core/Demo.lua puts them in place only while the switch `quests` is
	-- on. Ten characters, the player among them, with quests in common; the titles are invented (the client's are not read
	-- in demo mode). The levels are set around the player's, so every colour shows.
	do
		local mine = members[PLAYER_INDEX].level
		-- { title, level from the player's, suggested group, flags: 1 elite, 2 daily, zone }
		local QUESTS = {
			{ "Lanterns over the Marsh", 0, 0, 0, 1 }, { "The Ferryman's Debt", -1, 0, 0, 1 },
			{ "Stormbound Relics", 2, 5, 1, 2 }, { "Supplies for the Watch", 0, 0, 2, 2 },
			{ "The Quiet Mine", 4, 0, 0, 3 }, { "A Warden Gone Missing", 6, 3, 1, 3 },
			{ "Old Letters", -4, 0, 0, 4 }, { "First Steps Home", -10, 0, 0, 4 },
		}
		local ZONE_NAMES = { "Emberfen", "Stormreach", "Hollow Peaks", "Greenvale" }
		-- { member, hours since the record, the quests: index (negative: ready to turn in), a collapsed header }
		local LOGS = {
			{ PLAYER_INDEX, 1, { 1, -2, 3, 4, 8 } }, { 6, 2, { 1, 3, 4 } }, { 10, 1, { 1, -4, 5 } },
			{ 14, 3, { 3, 6 } }, { 1, 30, { 1, -3, 6 } }, { 3, 75, { 5, 7 }, true }, { 5, 8, { 2, -7 } },
			{ 7, 200, { 6, 8 } }, { 9, 26, { 1, 2 } }, { 12, 500, { 4, 7 } },
		}
		local logs = {}
		for _, l in ipairs(LOGS) do
			local m = members[l[1]]
			local q, zn, zi, t = {}, {}, {}, {}
			for _, n in ipairs(l[3]) do
				local def = QUESTS[math.abs(n)]
				local id = 900000 + math.abs(n)
				local zone = ZONE_NAMES[def[5]]
				if not zi[zone] then
					zn[#zn + 1] = zone
					zi[zone] = #zn
				end
				q[#q + 1] = { id, math.max(1, math.min(80, mine + def[2])), def[3], def[4] + (n < 0 and 4 or 0), zi[zone] }
				t[id] = def[1]
			end
			table.sort(q, function(a, b) return a[1] < b[1] end)
			logs[m.guid] = { id = m.guid, author = m.guid, rev = 1, time = now - l[2] * HOUR, q = q, zn = zn, lc = "enUS",
				t = t, part = l[4] and 1 or nil }
		end
		D.quests = logs
	end

	-- 32 bytes for the notary's salt
	local salt = {}
	for i = 1, 32 do salt[i] = char(rand(256) - 1) end
	D.saltBytes = table.concat(salt)
	return D
end
