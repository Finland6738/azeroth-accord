-- Quests: the model of the Quests page (M16.4; SPEC-20 §7, §8; SPEC-10 Q84, Q86). Lua 5.1. It only reads: the records of
-- Data/QuestLog.lua (QuestLog:All: characters in the roster, not withdrawn), the roster, the titles of
-- Data/QuestTitle.lua and the connected character's level. Nothing here depends on a window being open.
--
-- Rows           one per quest id (QST-01), whatever the number of characters that have it:
--                { id, title, from ("client" | "sender" | "id"), sender (the senders' title or nil), level, low, high,
--                colour, band, zone (nil: none), elite, daily, group (the largest suggested group), count (characters),
--                online (how many of them), ready (how many can turn it in), mine (the connected character has it),
--                holders = { { guid, name, short, classFile, level, online, zone, isSelf, questLevel, group, flags, header,
--                time, author, part }, ... } }. The holders are what the panel of UI/QuestHolders.lua lists.
--                `level` is the most frequent quest level among the characters, the lowest of equals. Default order: by
--                characters (most first), then level, then title (the owner).
-- Colour         Accord's own table (never GetQuestDifficultyColor), one constant, Quests.COLOURS, with d = the player's
--                level minus the quest's: above +6 gray, 0 to +6 green, -1 and -2 yellow, -3 and -4 orange, -5 and below
--                red. The ideal range is the quest level ±2.
-- Zone           the header of the connected character when it has the quest, else the most frequent header among the
--                records in the client's language, else the most frequent of all (§8.4, Q84).
-- State          char.questView, per character: { search, byZone, online, mine, group, suited, hideGray,
--                sort = { id, desc } }; everything off and ordered by characters to begin with.
--   Quests:Rows() -> rows, ownLevel          every quest, in the default order
--   Quests:Filter(rows, state) -> rows       the search and the filters (all of them have to hold)
--   Quests.Group(rows) -> list               headers { header = zone text } followed by their rows, "Other" last
--   Quests:Page() -> { list, rows, total, level, ids }
--   Quests.SortHolders(holders, ownLevel) -> a sorted copy: online first, then the level closest to the player's, name
--   Quests:State(), Quests:Set(key, value)
-- Switch: Features.On("quests"), off until M16.6: there are no rows.
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Quests = {}
ns.Quests, ns.modules = Quests, ns.modules or {}
ns.modules.Quests = Quests

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local sort = table.sort

Quests.IDEAL = 2        -- the ideal range is the quest level ±2
-- From the highest `from` down: the first entry whose `from` is at most d (the player's level minus the quest's). The
-- last one has none. `colour` is the token "quest-<colour>" of UI/Theme.lua, `band` the words of the tooltip.
Quests.COLOURS = {
	{ from = 7, colour = "gray", band = "trivial" },
	{ from = 3, colour = "green", band = "easy" },
	{ from = 0, colour = "green", band = "ideal" },
	{ from = -2, colour = "yellow", band = "tough" },
	{ from = -4, colour = "orange", band = "hard" },
	{ colour = "red", band = "low" },
}
Quests.FILTERS = { "online", "mine", "group", "suited", "hideGray" }
Quests.TOGGLES = { "byZone", "online", "mine", "group", "suited", "hideGray" }   -- the chips, in their order
Quests.SORT = { id = "chars", desc = true }
Quests.SEARCH_MAX = 96

local function compat() return ns.Compat end
local function log() return ns.QuestLog end
local function enabled() return ns.Features ~= nil and ns.Features.On("quests") end
local function lower(s) return type(s) == "string" and s:lower() or "" end

local function hasFlag(flags, bit) return floor((flags or 0) / bit) % 2 == 1 end
Quests.HasFlag = hasFlag

-- The colour and the band for a character of level `playerLevel` and a quest of level `questLevel`; nil without both.
function Quests.Colour(playerLevel, questLevel)
	if type(playerLevel) ~= "number" or type(questLevel) ~= "number" or playerLevel <= 0 then return nil end
	local d = playerLevel - questLevel
	for _, c in ipairs(Quests.COLOURS) do
		if c.from == nil or d >= c.from then return c.colour, c.band end
	end
	return nil
end

-- The ideal levels of a quest of level `level`: low, high.
function Quests.Range(level)
	return max(1, level - Quests.IDEAL), level + Quests.IDEAL
end

-- true when a character of level `playerLevel` is inside the ideal range ("Suited to my level", Q86).
function Quests.Suited(playerLevel, questLevel)
	return type(playerLevel) == "number" and type(questLevel) == "number"
		and playerLevel >= questLevel - Quests.IDEAL and playerLevel <= questLevel + Quests.IDEAL
end

function Quests:PlayerLevel()
	return compat().Player.Level()
end

---------------------------------------------------------------------------------------------------------------------
-- The state of the page (char.questView)
---------------------------------------------------------------------------------------------------------------------
function Quests:State()
	local saved = ns.Config and ns.Config:Get("char.questView")
	saved = type(saved) == "table" and saved or {}
	local out = { search = type(saved.search) == "string" and saved.search or "" }
	for _, key in ipairs(Quests.TOGGLES) do out[key] = saved[key] == true end
	out.tableMode = saved.tableMode == true   -- issue #383: the table with its panel instead of the detailed mode
	local s = saved.sort
	if type(s) == "table" and type(s.id) == "string" then
		out.sort = { id = s.id, desc = s.desc == true }
	else
		out.sort = { id = Quests.SORT.id, desc = Quests.SORT.desc }
	end
	return out
end

-- Stores one value of the state: a toggle (boolean), "search" (text) or "sort" ({ id, desc }). Returns true when saved.
function Quests:Set(key, value)
	if not ns.Config then return false end
	local out = {}
	for k, v in pairs(ns.Config:Get("char.questView") or {}) do out[k] = v end
	if key == "search" then
		value = type(value) == "string" and value:sub(1, Quests.SEARCH_MAX) or ""
		out.search = value ~= "" and value or nil
	elseif key == "sort" then
		out.sort = type(value) == "table" and { id = value.id, desc = value.desc == true } or nil
	else
		out[key] = value and true or nil
	end
	return ns.Config:Set("char.questView", out)
end

---------------------------------------------------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------------------------------------------------
-- The most frequent key of `counts`; among equals the first in order.
local function mostFrequent(counts)
	local best, n
	for key, count in pairs(counts) do
		if not n or count > n or (count == n and key < best) then best, n = key, count end
	end
	return best
end

local function zoneOf(row)
	if row.ownHeader then return row.ownHeader end
	return mostFrequent(row.headersMine) or mostFrequent(row.headers)
end

local function characterOf(guid, own, ownLevel)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e and e.notInGuild then e = nil end
	local isSelf = guid == own
	local online = isSelf or (e ~= nil and e.online == true)
	return {
		guid = guid, isSelf = isSelf, online = online,
		name = e and e.name or (isSelf and compat().Player.FullName()) or nil,
		short = e and e.short or nil,
		classFile = e and e.classFile or nil,
		level = isSelf and ownLevel or (e and e.level) or nil,
		zone = online and e and e.zone or nil,
	}
end

local function before(a, b)
	if a.count ~= b.count then return a.count > b.count end
	if a.level ~= b.level then return a.level < b.level end
	local c = ns.Normalize.Collate(a.title, b.title)
	if c ~= 0 then return c < 0 end
	return a.id < b.id
end

-- Every quest of the guild's logs, in the default order, and the connected character's level.
function Quests:Rows()
	local ownLevel = self:PlayerLevel()
	if not (enabled() and log()) then return {}, ownLevel end
	local own = compat().Player.GUID()
	local locale = compat().Quest.Locale()
	local records = log():All()
	local guids = {}
	for guid in pairs(records) do guids[#guids + 1] = guid end
	sort(guids)
	local byId, rows = {}, {}
	for _, guid in ipairs(guids) do
		local rec = records[guid]
		local who = characterOf(guid, own, ownLevel)
		for _, e in ipairs(rec.q) do
			local id, level, group, flags, z = e[1], e[2], e[3], e[4], e[5]
			local row = byId[id]
			if not row then
				row = { id = id, count = 0, online = 0, ready = 0, group = 0, elite = false, daily = false, mine = false,
					holders = {}, records = {}, levels = {}, headers = {}, headersMine = {} }
				byId[id] = row
				rows[#rows + 1] = row
			end
			if not row.records[guid] then
				row.records[guid] = rec
				row.count = row.count + 1
				row.levels[level] = (row.levels[level] or 0) + 1
				row.group = max(row.group, group)
				if hasFlag(flags, log().ELITE) then row.elite = true end
				if hasFlag(flags, log().DAILY) then row.daily = true end
				if hasFlag(flags, log().READY) then row.ready = row.ready + 1 end
				if who.online then row.online = row.online + 1 end
				local header = z > 0 and type(rec.zn) == "table" and rec.zn[z] or nil
				if header then
					row.headers[header] = (row.headers[header] or 0) + 1
					if locale and rec.lc == locale then row.headersMine[header] = (row.headersMine[header] or 0) + 1 end
				end
				if who.isSelf then row.mine, row.ownHeader = true, header end
				local holder = { questLevel = level, group = group, flags = flags, header = header, time = rec.time,
					author = rec.author, part = rec.part == 1 }
				for k, v in pairs(who) do holder[k] = v end
				row.holders[#row.holders + 1] = holder
			end
		end
	end
	local Title = ns.QuestTitle
	for _, row in ipairs(rows) do
		row.level = mostFrequent(row.levels)
		row.low, row.high = Quests.Range(row.level)
		row.colour, row.band = Quests.Colour(ownLevel, row.level)
		row.zone = zoneOf(row)
		row.title, row.from = Title:Get(row.id, row.records)
		row.sender = Title:Sender(row.id, row.records)
		row.records, row.levels, row.headers, row.headersMine, row.ownHeader = nil, nil, nil, nil, nil
	end
	sort(rows, before)
	return rows, ownLevel
end

-- The holders of a row in the order of the panel (SPEC-20 §9.1): a sorted copy, online first, then the level closest to
-- the player's (an unknown level last), then the name.
function Quests.SortHolders(holders, ownLevel)
	local out = {}
	for i, h in ipairs(holders) do out[i] = h end
	local function gap(h)
		if not (h.level and h.level > 0 and ownLevel) then return 1000 end
		return abs(h.level - ownLevel)
	end
	sort(out, function(a, b)
		if a.online ~= b.online then return a.online end
		local x, y = gap(a), gap(b)
		if x ~= y then return x < y end
		local c = ns.Normalize.Collate(a.short or a.name, b.short or b.name)
		if c ~= 0 then return c < 0 end
		return a.guid < b.guid
	end)
	return out
end

-- The rows of `rows` that match the search (the title shown or the senders' one) and every filter that is on.
function Quests:Filter(rows, state, ownLevel)
	state = state or self:State()
	ownLevel = ownLevel or self:PlayerLevel()
	local needle = Fold((state.search or ""):gsub("^%s+", ""):gsub("%s+$", ""))
	local out = {}
	for _, row in ipairs(rows) do
		local ok = needle == "" or Fold(row.title):find(needle, 1, true) ~= nil
			or Fold(row.sender):find(needle, 1, true) ~= nil
		if ok and state.online then ok = row.online > 0 end
		if ok and state.mine then ok = row.mine end
		if ok and state.group then ok = row.elite or row.group > 1 end
		if ok and state.suited then ok = Quests.Suited(ownLevel, row.level) end
		if ok and state.hideGray then ok = row.colour ~= "gray" end
		if ok then out[#out + 1] = row end
	end
	return out
end

-- "Group by zone": a header { header = text, other? } before the rows of each zone, the zones in alphabetical order, the
-- rows without one under "Other" at the end. The rows of a zone keep their order.
function Quests.Group(rows)
	local zones, byZone, other = {}, {}, {}
	for _, row in ipairs(rows) do
		if row.zone then
			if not byZone[row.zone] then
				byZone[row.zone] = {}
				zones[#zones + 1] = row.zone
			end
			byZone[row.zone][#byZone[row.zone] + 1] = row
		else
			other[#other + 1] = row
		end
	end
	sort(zones, function(a, b)
		local c = ns.Normalize.Collate(a, b)
		if c ~= 0 then return c < 0 end
		return a < b
	end)
	local out = {}
	local function add(header, list, isOther)
		out[#out + 1] = { header = header, other = isOther or nil }
		for _, row in ipairs(list) do out[#out + 1] = row end
	end
	for _, z in ipairs(zones) do add(z, byZone[z]) end
	if #other > 0 then add(ns.L["QUESTS_OTHER"], other, true) end
	return out
end

-- What the page shows now: `list` (the rows, with the zone headers when grouped), `rows` (without them), `total` (the
-- quests before search and filters), `level` (the connected character's) and `ids` (the quest ids in their order).
function Quests:Page()
	local state = self:State()
	local all, ownLevel = self:Rows()
	local rows = self:Filter(all, state, ownLevel)
	local ids = {}
	for i, row in ipairs(rows) do ids[i] = row.id end
	return { list = state.byZone and Quests.Group(rows) or rows, rows = rows, total = #all, level = ownLevel, ids = ids,
		state = state }
end

if ns.addon then ns.addon.Quests = Quests end
