-- RaidProgress: the guild's raid progress for its public profile, the part Raids (#399; SPEC-25 §3.6; SPEC-10 Q248).
-- Lua 5.1.
--
-- Nothing new is recorded: the first kill of every raid boss is already in the guild's Legacy (Data/Legacy.lua, M15.3),
-- the entry "L:boss:<encounter id>" written by a member with Accord who was in the group, with the day (`at`) and the
-- names of the guild members in it (`who`, at least half of the group). Who answers a request of a player outside the
-- guild (Net/Discovery.lua) reads those entries, keeps the raid bosses of RaidProgress.RAIDS whose entry names at least
-- MIN_WHO guild members and that an officer did not hide, and sends ONLY numbers: the encounter id, the day of the first
-- kill and how many guild members were there. Never a name, never the author of the entry.
--
--   answer `rp` = "e1.d1.w1,e2.d2.w2,..."   e an encounter id, d the day of the first kill (days since DAY0, 2024-01-01
--                                           UTC), w the guild members in the group (1-40): a text, the smallest form
--   (locally the same triples as a flat list { e1, d1, w1, ... }: RaidProgress.Decode / Encode)
--
-- The table of raids is the base game's [verify on Forever: which raids exist, their encounter ids and the order of their
-- bosses]: a boss this table does not know is kept in the answer (a newer client may know it) but not shown. The names
-- of the bosses are English, the fallback the page shows; the raid's name is the client's own (GroupActivities:Name).
--
--   RaidProgress.RAIDS                       { { map, bosses = { { id, name } } } }, in the order of the game's content
--   RaidProgress.FromLegacy(records, hidden) pure: the answer's list from Legacy records { [id] = rec }
--   RaidProgress:Current()                   the guild's list now (cached CACHE seconds), or nil
--   RaidProgress.ForAnswer(rp [, today])     the answer's text of the closed shape (from a text or a list), or nil
--   RaidProgress.Rows(rp [, opts])           the rows of the page: latest raid first, { map, name, killed, total, done,
--                                            first, last, bosses = { { id, name, day?, w? } } }
local ADDON_NAME, ns = ...
ns = ns or {}
local RP = {}
ns.RaidProgress, ns.modules = RP, ns.modules or {}
ns.modules.RaidProgress = RP

local type, pairs, ipairs, tonumber, floor, min, max = type, pairs, ipairs, tonumber, math.floor, math.min, math.max
local sort = table.sort
local DAY = 86400

RP.DAY0 = 1704067200          -- 2024-01-01 00:00 UTC: day 0 of the answer
RP.MIN_WHO = 2                -- a kill shows only when its entry names at least two guild members (#399, Q248)
RP.MAX_BOSSES = 100           -- triples an answer may carry
RP.MAX_ID = 999999999
RP.MAX_DAY = 40000            -- about the year 2133
RP.CACHE = 3600               -- seconds a computed list is reused

-- The raids of the base game, oldest content first [verify on Forever]. Encounter ids of ENCOUNTER_END.
RP.RAIDS = {
	{ map = 409, bosses = { { 663, "Lucifron" }, { 664, "Magmadar" }, { 665, "Gehennas" }, { 666, "Garr" },
		{ 667, "Shazzrah" }, { 668, "Baron Geddon" }, { 669, "Sulfuron Harbinger" }, { 670, "Golemagg the Incinerator" },
		{ 671, "Majordomo Executus" }, { 672, "Ragnaros" } } },
	{ map = 249, bosses = { { 1084, "Onyxia" } } },
	{ map = 469, bosses = { { 610, "Razorgore the Untamed" }, { 611, "Vaelastrasz the Corrupt" },
		{ 612, "Broodlord Lashlayer" }, { 613, "Firemaw" }, { 614, "Ebonroc" }, { 615, "Flamegor" }, { 616, "Chromaggus" },
		{ 617, "Nefarian" } } },
	{ map = 309, bosses = { { 784, "High Priest Venoxis" }, { 785, "High Priestess Jeklik" },
		{ 786, "High Priestess Mar'li" }, { 787, "Bloodlord Mandokir" }, { 788, "Edge of Madness" }, { 789, "High Priest Thekal" },
		{ 790, "Gahz'ranka" }, { 791, "High Priestess Arlokk" }, { 792, "Jin'do the Hexxer" }, { 793, "Hakkar" } } },
	{ map = 509, bosses = { { 718, "Kurinnaxx" }, { 719, "General Rajaxx" }, { 720, "Moam" }, { 721, "Buru the Gorger" },
		{ 722, "Ayamiss the Hunter" }, { 723, "Ossirian the Unscarred" } } },
	{ map = 531, bosses = { { 709, "The Prophet Skeram" }, { 710, "Silithid Royalty" }, { 711, "Battleguard Sartura" },
		{ 712, "Fankriss the Unyielding" }, { 713, "Viscidus" }, { 714, "Princess Huhuran" }, { 715, "Twin Emperors" },
		{ 716, "Ouro" }, { 717, "C'Thun" } } },
	{ map = 533, bosses = { { 1107, "Anub'Rekhan" }, { 1110, "Grand Widow Faerlina" }, { 1116, "Maexxna" },
		{ 1117, "Noth the Plaguebringer" }, { 1112, "Heigan the Unclean" }, { 1115, "Loatheb" },
		{ 1113, "Instructor Razuvious" }, { 1109, "Gothik the Harvester" }, { 1121, "The Four Horsemen" },
		{ 1118, "Patchwerk" }, { 1111, "Grobbulus" }, { 1108, "Gluth" }, { 1120, "Thaddius" }, { 1119, "Sapphiron" },
		{ 1114, "Kel'Thuzad" } } },
}
local BOSS = {}   -- encounter id -> { raid index, boss index }
for r, raid in ipairs(RP.RAIDS) do
	for b, boss in ipairs(raid.bosses) do BOSS[boss[1]] = { r, b } end
end
function RP.Known(id) return BOSS[id] ~= nil end

local function isInt(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function compat() return ns.Compat end
local function store() return ns.Store end

function RP.Day(t) return floor(((tonumber(t) or 0) - RP.DAY0) / DAY) end
function RP.TimeOf(day) return RP.DAY0 + day * DAY end
function RP.Today() return RP.Day(compat().ServerTime()) end

---------------------------------------------------------------------------------------------------------------------
-- From the Legacy
---------------------------------------------------------------------------------------------------------------------
-- The answer's list from the Legacy records { [id] = rec } (a store's set): every "L:boss:<id>" of a raid boss of
-- RAIDS, not hidden ("X:<id>" held, or `hidden[id]`), with at least MIN_WHO names. Sorted by encounter id.
function RP.FromLegacy(records, hidden)
	if type(records) ~= "table" then return nil end
	local rows = {}
	for id, rec in pairs(records) do
		local enc = type(id) == "string" and tonumber(id:match("^L:boss:(%d+)$"))
		if enc and BOSS[enc] and type(rec) == "table" and not records["X:" .. id] and not (hidden and hidden[id]) then
			local who = type(rec.who) == "table" and #rec.who or 0
			local day = RP.Day(rec.at)
			if who >= RP.MIN_WHO and isInt(day, 0, RP.MAX_DAY) then rows[#rows + 1] = { enc, day, min(who, 40) } end
		end
	end
	if #rows == 0 then return nil end
	sort(rows, function(a, b) return a[1] < b[1] end)
	local out = {}
	for _, r in ipairs(rows) do out[#out + 1] = r[1] out[#out + 1] = r[2] out[#out + 1] = r[3] end
	return out
end

local cache
function RP:Invalidate() cache = nil end

-- The guild's list now, from this client's copy of the Legacy; reused for CACHE seconds. nil when there is nothing.
function RP:Current()
	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	if not key or not store() then return nil end
	local t = compat().ServerTime()
	if cache and cache.key == key and t - cache.at < RP.CACHE then return cache.rp end
	local list = ns.Legacy and ns.Legacy.Enabled() and RP.FromLegacy(store():Records(ns.Legacy.SET)) or nil
	cache = { key = key, at = t, rp = list }
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- The answer
---------------------------------------------------------------------------------------------------------------------
-- The flat list of triples from the answer's text (nil for anything else); a list is given back as it is.
function RP.Decode(text)
	if type(text) == "table" then return text end
	if type(text) ~= "string" or #text > RP.MAX_BOSSES * 24 then return nil end
	local out = {}
	for e, d, w in text:gmatch("(%d+)%.(%d+)%.(%d+)") do
		out[#out + 1], out[#out + 2], out[#out + 3] = tonumber(e), tonumber(d), tonumber(w)
	end
	return out
end

function RP.Encode(list)
	local parts = {}
	for i = 1, #list - 2, 3 do parts[#parts + 1] = ("%d.%d.%d"):format(list[i], list[i + 1], list[i + 2]) end
	return table.concat(parts, ",")
end

-- The answer's text of the closed shape: triples of integers, at most MAX_BOSSES, every encounter once, no day after
-- tomorrow (`today` defaults to the server's day). nil when nothing is left. `rp` is a text or a flat list.
function RP.ForAnswer(rp, today)
	rp = RP.Decode(rp)
	if type(rp) ~= "table" then return nil end
	today = today or (compat() and RP.Today()) or RP.MAX_DAY
	local out, seen, n = {}, {}, 0
	for i = 1, min(#rp, 3 * RP.MAX_BOSSES), 3 do
		local e, d, w = rp[i], rp[i + 1], rp[i + 2]
		if isInt(e, 1, RP.MAX_ID) and isInt(d, 0, min(RP.MAX_DAY, today + 1)) and isInt(w, 1, 40) and not seen[e] then
			seen[e] = true
			out[#out + 1], out[#out + 2], out[#out + 3] = e, d, w
			n = n + 1
		end
	end
	if n == 0 then return nil end
	return RP.Encode(out)
end

-- The rows of the page (#399): every raid of RAIDS, the latest content first; for each its bosses in order, with the day
-- of the first kill and the members in the group when known. opts.name(map) gives the raid's name (default
-- GroupActivities:Name). `first`/`last`: the first and the latest first-kill day of the raid.
function RP.Rows(rp, opts)
	opts = opts or {}
	local kills = {}
	rp = RP.Decode(rp)
	if type(rp) == "table" then
		for i = 1, #rp, 3 do kills[rp[i]] = { day = rp[i + 1], w = rp[i + 2] } end
	end
	local nameOf = opts.name or function(map)
		local A = ns.GroupActivities
		return A and A.Name and A:Name(map) or tostring(map)
	end
	local out, newest = {}, nil
	for r = #RP.RAIDS, 1, -1 do
		local raid = RP.RAIDS[r]
		local row = { map = raid.map, name = nameOf(raid.map), total = #raid.bosses, killed = 0, bosses = {} }
		for _, boss in ipairs(raid.bosses) do
			local k = kills[boss[1]]
			local b = { id = boss[1], name = boss[2] }
			if k then
				b.day, b.w = k.day, k.w
				row.killed = row.killed + 1
				row.first = row.first and min(row.first, k.day) or k.day
				row.last = row.last and max(row.last, k.day) or k.day
			end
			row.bosses[#row.bosses + 1] = b
		end
		row.done = row.killed == row.total
		if row.last then newest = newest and max(newest, row.last) or row.last end
		out[#out + 1] = row
	end
	return out, newest
end

-- The most guild members named in one kill of `rp` (the card's "up to N members in the group").
function RP.MostMembers(rp)
	local most = 0
	rp = RP.Decode(rp)
	if type(rp) == "table" then for i = 3, #rp, 3 do most = max(most, rp[i] or 0) end end
	return most
end

function RP.Reset() cache = nil end

if ns.addon then
	ns.addon.RaidProgress = RP
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() RP:Invalidate() end)
		ns.Bus:On("LEGACY_CHANGED", function() RP:Invalidate() end)
	end
end
