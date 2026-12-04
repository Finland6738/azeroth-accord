-- GatheringView: the parts of the Levelling page for the skills without a route (M17.6; SPEC-21 §8; ui-style §9). Lua 5.1.
-- For the profession the page shows: the level, then three lines (the band of the character's level, what it holds now,
-- and the next one) and a table:
--   Mining, Herbalism   one row per node: the node and what it gives, the level it needs as learned in game ("not seen
--                       yet" until then, "≤ 87" for one only gathered), its colour and where (zone names from the client).
--                       The colour bands are the rule (from the level needed: orange, +25 yellow, +50 green, +100 grey);
--                       the places are Classic-DB's. Mining also says the best smelting recipe while its window is open.
--   Skinning            up to which creature level the character can skin, and the places of the creatures by level.
--   Fishing             the areas with the skill they ask, the ones the character can fish in first, the chance of a
--                       catch and the fish the cooking recipes use.
--   Lockpicking         the locked boxes the account has seen, with the level their tooltip asks.
--   Camping, Merchant's Favor   the client's description and "What raised it for you" (Data/ProfSeen.lua).
-- Only zone names, never coordinates, a map or an address (SPEC-21 §8, PRF-01).
--   View.Model(line) -> { kind, band, now, next, extra, description, rows, empty }     plain data, tested offline
--   View.Zones(places) -> { names }   View.PlaceNames(npcs) -> { names }   View.Bands(rank)   View.Tip(kind, row)
--   View.New(parent) -> a panel with :Fill(model)
-- Only with the switch "professions".
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.GatheringView, ns.modules = View, ns.modules or {}
ns.modules.GatheringView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring = type, ipairs, pairs, tostring
local max, min = math.max, math.min
local sort, concat = table.sort, table.concat

View.ROW_HEIGHT = 32
View.ZONES = 8          -- zone names kept for a row (the cell cuts them, the tooltip shows them)
View.LIST = 3           -- names in a line above the table
View.PURE_FISH = 95     -- from base + 95 no fish gets away (ProfData.FishingChance)
View.UNKNOWN = 100000   -- sorts a level not seen after every known one

local MINING, SKINNING = 186, 393
local zoneCache = {}

local function PS() return ns.ProfSkills end
local function PD() return ns.ProfData end
local function Seen() return ns.ProfSeen end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

local function itemName(item)
	local info = ns.Compat.Item.Info(item)
	if not info and Seen() then Seen():WantName(item) end
	return ns.Wishlist and (ns.Wishlist.ItemName(item)) or (info and info.name) or tostring(item)
end

local function colourWord(colour)
	if colour == "red" then return L["GATH_TOO_HIGH"] end
	return colour and L["LVL_COLOUR_" .. colour:upper()] or ""
end

function View.ColourToken(colour)
	if colour == "red" then return "err" end
	if colour == "grey" then return "prof-gray" end
	return colour and ("prof-" .. colour) or "text-2"
end

---------------------------------------------------------------------------------------------------------------------
-- Zone names
---------------------------------------------------------------------------------------------------------------------
local function zoneAt(map, x, y)
	local key = map .. ":" .. x .. ":" .. y
	local name = zoneCache[key]
	if name == nil then
		name = ns.Compat.Map.ZoneAt(map, x, y) or false
		zoneCache[key] = name
	end
	return name or nil
end

-- The zone names of some places { map, x, y, count }, the ones with the most spawns first, each once.
function View.Zones(places)
	local by, out = {}, {}
	for _, p in ipairs(places or {}) do
		local name = zoneAt(p.map, p.x, p.y)
		if name then
			if not by[name] then
				by[name] = { name = name, count = 0 }
				out[#out + 1] = by[name]
			end
			by[name].count = by[name].count + (p.count or 1)
		end
	end
	sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
	local names = {}
	for i = 1, min(#out, View.ZONES) do names[i] = out[i].name end
	return names
end

-- The zone names of some NPCs of the tables (vendors, trainers), each once, in alphabetical order.
function View.PlaceNames(npcs)
	local places = {}
	for _, npc in ipairs(npcs or {}) do
		local map, x, y = PD().Place(npc)
		if map then places[#places + 1] = { map = map, x = x, y = y } end
	end
	local names = View.Zones(places)
	sort(names)
	return names
end

local function zonesText(zones, limit)
	if not zones or #zones == 0 then return "" end
	local out = {}
	for i = 1, min(#zones, limit or #zones) do out[i] = escape(zones[i]) end
	local text = concat(out, ", ")
	if limit and #zones > limit then text = text .. L["GATH_MORE"]:format(#zones - limit) end
	return text
end

---------------------------------------------------------------------------------------------------------------------
-- The bands of a level
---------------------------------------------------------------------------------------------------------------------
-- The levels a node (or a box) may need to be orange, yellow and green at skill `rank`: { { colour, from, to } } of the
-- ranges that hold a level, from the rule of the core (ProfData.GatherBands).
function View.Bands(rank)
	local out = {}
	for _, def in ipairs({ { "orange", 24, 0 }, { "yellow", 49, 25 }, { "green", 99, 50 } }) do
		local from, to = max(1, rank - def[2]), rank - def[3]
		if to >= 1 then out[#out + 1] = { colour = def[1], from = from, to = to } end
	end
	return out
end

local function range(from, to)
	if from == to then return tostring(from) end
	return L["LVL_RANGE"]:format(from, to)
end

local function bandLine(key, rank)
	local parts = {}
	for _, b in ipairs(View.Bands(rank)) do parts[#parts + 1] = L["GATH_BAND_PART"]:format(colourWord(b.colour), range(b.from, b.to)) end
	return L[key]:format(rank, concat(parts, ", "))
end

local function listed(list, text)
	local out = {}
	for i = 1, min(#list, View.LIST) do out[i] = text(list[i]) end
	local s = concat(out, "; ")
	if #list > View.LIST then s = s .. L["GATH_MORE"]:format(#list - View.LIST) end
	return s
end

-- The rows (with an exact level `req`) of the easiest colour that still gives points at `rank`, the hardest first, plus
-- that colour; and the rows of the lowest level above `rank`.
local function nowAndNext(rows, rank)
	local best, nextLevel = {}, nil
	local order = { orange = 1, yellow = 2, green = 3 }
	local colour
	for _, r in ipairs(rows) do
		if r.req then
			local c = PD().GatherColour(r.req, rank)
			if order[c] and (not colour or order[c] < order[colour]) then colour, best = c, {} end
			if c == colour then best[#best + 1] = r end
			if r.req > rank and (not nextLevel or r.req < nextLevel) then nextLevel = r.req end
		end
	end
	sort(best, function(a, b) if a.req ~= b.req then return a.req > b.req end return a.sortName < b.sortName end)
	local after = {}
	for _, r in ipairs(rows) do if nextLevel and r.req == nextLevel then after[#after + 1] = r end end
	sort(after, function(a, b) return a.sortName < b.sortName end)
	return best, colour, after, nextLevel
end

local function whereText(zones)
	local text = zonesText(zones, View.LIST)
	return text ~= "" and L["GATH_IN"]:format(text) or ""
end

---------------------------------------------------------------------------------------------------------------------
-- Mining and Herbalism
---------------------------------------------------------------------------------------------------------------------
local function levelCells(row, rank, learned)
	if row.req then
		row.levelText = tostring(row.req)
		row.colour = learned and PD().GatherColour(row.req, rank) or nil
		row.colourText = colourWord(row.colour)
	elseif row.upper then
		row.levelText = L["GATH_AT_MOST"]:format(row.upper)
		row.colourText = (learned and rank >= row.upper) and L["GATH_CAN"] or ""
	else
		row.levelText = L["GATH_NOT_SEEN"]
		row.colourText = ""
	end
	row.level = row.req or row.upper
end

local function nodeName(r) return r.node ~= "" and r.node or r.gathers end

local function smelting()
	local R = ns.ProfRoute
	local best = R and R:BestNow(MINING)
	if not best then return L["GATH_SMELT_CLOSED"] end
	local data = ns.Recipes and ns.Recipes.SpellData(best.recipe)
	return L["GATH_SMELT"]:format(escape(data and data.name or L["RV_RECIPE_ID"]:format(best.recipe)),
		colourWord(best.colour), best.possible)
end

local function nodeModel(line, rank, learned)
	local nodes = PD().Nodes(line) or {}
	local seen = Seen() and Seen():Nodes(line) or {}
	local names = {}
	for name in pairs(seen) do names[#names + 1] = name end
	sort(names)
	local rows, used = {}, {}
	for item, places in pairs(nodes) do
		local row = { item = item, gathers = itemName(item), zones = View.Zones(places) }
		local mine = {}
		for _, name in ipairs(names) do
			local e = seen[name]
			if e.items[item] then
				used[name] = true
				mine[#mine + 1] = name
				if e.req and (not row.req or e.req < row.req) then row.req = e.req end
				if e.max and (not row.upper or e.max < row.upper) then row.upper = e.max end
			end
		end
		row.node = concat(mine, ", ")
		rows[#rows + 1] = row
	end
	for _, name in ipairs(names) do
		if not used[name] then
			rows[#rows + 1] = { node = name, gathers = "", zones = {}, req = seen[name].req, upper = seen[name].max }
		end
	end
	for _, row in ipairs(rows) do
		levelCells(row, rank, learned)
		row.sortName = nodeName(row)
	end
	sort(rows, function(a, b)
		local x, y = a.level or View.UNKNOWN, b.level or View.UNKNOWN
		if x ~= y then return x < y end
		if a.sortName ~= b.sortName then return a.sortName < b.sortName end
		return (a.item or 0) < (b.item or 0)
	end)
	local best, colour, after, nextLevel = nowAndNext(rows, rank)
	local model = { kind = "node", rows = rows, empty = L["GATH_NO_NODES"], band = bandLine("GATH_BAND_NODES", rank) }
	if #best > 0 then
		model.now = L["GATH_NOW"]:format(colourWord(colour), listed(best, function(r)
			return L["GATH_ENTRY"]:format(escape(nodeName(r)), r.req) .. whereText(r.zones)
		end))
	else
		model.now = L["GATH_NOW_NONE"]
	end
	if nextLevel then
		model.next = L["GATH_NEXT"]:format(listed(after, function(r)
			return L["GATH_ENTRY"]:format(escape(nodeName(r)), r.req) .. whereText(r.zones)
		end))
	else
		model.next = L["GATH_NEXT_NONE"]
	end
	if line == MINING and learned then model.extra = smelting() end
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- Skinning
---------------------------------------------------------------------------------------------------------------------
local function skinModel(rank, learned)
	local D = PD()
	local top = D.SkinMaxLevel(rank)
	local rows = {}
	for band = 1, 96, D.SKIN_BAND do
		local places = D.SkinPlaces(band)
		if places and #places > 0 then
			local to = band + D.SKIN_BAND - 1
			local row = { from = band, to = to, req = D.SkinLevel(band), reqTo = D.SkinLevel(to), zones = View.Zones(places) }
			row.range = range(band, to)
			row.needText = range(max(row.req, 1), max(row.reqTo, 1))
			if learned then
				row.colour = band > top and "red" or D.GatherColour(max(D.SkinLevel(min(to, top)), 1), rank)
			end
			row.colourText = colourWord(row.colour)
			rows[#rows + 1] = row
		end
	end
	local here, after
	for _, r in ipairs(rows) do
		if r.from <= top then here = r end
		if r.from > top and not after then after = r end
	end
	local model = { kind = "skin", rows = rows, empty = L["GATH_NO_PLACES"], band = L["GATH_SKIN_BAND"]:format(rank, top) }
	local orange
	for lvl = 1, top do
		if D.GatherColour(max(D.SkinLevel(lvl), 1), rank) == "orange" then orange = orange or lvl end
	end
	local parts = {}
	if orange then parts[#parts + 1] = L["GATH_SKIN_ORANGE"]:format(range(orange, top)) end
	if here then parts[#parts + 1] = L["GATH_SKIN_WHERE"]:format(here.range) .. whereText(here.zones) end
	model.now = ns.Locales.Sentences(unpack(parts))
	if after then
		model.next = L["GATH_SKIN_NEXT"]:format(after.range, after.req) .. whereText(after.zones)
	else
		model.next = L["GATH_SKIN_NEXT_NONE"]
	end
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- Fishing
---------------------------------------------------------------------------------------------------------------------
local function fishModel(rank, learned)
	local D = PD()
	local rows, by = {}, {}
	for _, def in ipairs(D.Rows("fishing") or {}) do
		local area, base = def[1], def[2]
		local name = ns.Compat.Map.AreaName(area)
		if name then
			local key = name .. "\1" .. base
			local row = by[key]
			if not row then
				row = { name = name, base = base, fish = {}, seen = {} }
				by[key] = row
				rows[#rows + 1] = row
			end
			for _, item in ipairs(D.Fish(area) or {}) do
				if not row.seen[item] then
					row.seen[item] = true
					row.fish[#row.fish + 1] = itemName(item)
				end
			end
		end
	end
	for _, row in ipairs(rows) do
		row.ok = row.base <= rank
		row.baseText = row.base <= 1 and L["GATH_ANY"] or tostring(row.base)
		sort(row.fish)
		row.fishText = zonesText(row.fish)
		if learned then
			row.chance = D.FishingChance(row.base, rank)
			if not row.ok then row.chanceText, row.token = L["GATH_TOO_HIGH"], "err"
			elseif row.chance >= 100 then row.chanceText, row.token = L["GATH_SURE"], "ok"
			else row.chanceText, row.token = L["GATH_PERCENT"]:format(row.chance), "warn" end
		else
			row.chanceText = ""
		end
	end
	-- the areas the character can fish in first, the hardest of them on top; then the others, the nearest first
	sort(rows, function(a, b)
		if a.ok ~= b.ok then return a.ok end
		if a.base ~= b.base then
			if a.ok then return a.base > b.base end
			return a.base < b.base
		end
		return a.name < b.name
	end)
	local can, after = {}, {}
	for _, r in ipairs(rows) do
		if r.ok then
			if #can == 0 or r.base == can[1].base then can[#can + 1] = r end
		elseif #after == 0 or r.base == after[1].base then
			after[#after + 1] = r
		end
	end
	local model = { kind = "fish", rows = rows, empty = L["GATH_NO_PLACES"] }
	local sure = rank - View.PURE_FISH
	model.band = L["GATH_FISH_BAND"]:format(rank, rank) .. (sure >= 1 and L["GATH_FISH_SURE"]:format(sure) or "")
	local function names(list) return listed(list, function(r) return escape(r.name) end) end
	if #can > 0 then
		model.now = L["GATH_FISH_NOW"]:format(can[1].baseText, D.FishingChance(can[1].base, rank), names(can))
	else
		model.now = L["GATH_FISH_NOW_NONE"]
	end
	model.next = #after > 0 and L["GATH_FISH_NEXT"]:format(after[1].base, names(after)) or L["GATH_FISH_NEXT_NONE"]
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- Lockpicking
---------------------------------------------------------------------------------------------------------------------
local function boxModel(rank, learned)
	local rows = {}
	for _, box in ipairs(Seen() and Seen():Boxes() or {}) do
		local row = { item = box.item, name = itemName(box.item), req = box.req, level = box.req }
		row.sortName = row.name
		row.levelText = tostring(box.req)
		if learned then row.colour = PD().GatherColour(box.req, rank) end
		row.colourText = colourWord(row.colour)
		rows[#rows + 1] = row
	end
	local model = { kind = "box", rows = rows, empty = L["GATH_NO_BOXES"], band = bandLine("GATH_BAND_BOXES", rank) }
	local best, colour, after, nextLevel = nowAndNext(rows, rank)
	local function entry(r) return L["GATH_ENTRY"]:format(escape(r.name), r.req) end
	model.now = #best > 0 and L["GATH_NOW"]:format(colourWord(colour), listed(best, entry)) or L["GATH_BOX_NONE"]
	model.next = nextLevel and L["GATH_NEXT"]:format(listed(after, entry)) or L["GATH_BOX_NEXT_NONE"]
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- Camping and Merchant's Favor
---------------------------------------------------------------------------------------------------------------------
function View.WindowName(kind)
	if not kind then return "" end
	local name = ns.Compat.WindowKind(kind)
	local key = name and ("GATH_WINDOW_" .. name:upper())
	local text = key and rawget(L, key)
	return text or L["GATH_WINDOW_OTHER"]:format(kind)
end

local function spellName(id)
	if not id then return L["GATH_NO_SPELL"] end
	local info = ns.Compat.Spell.Info(id)
	if info then return info.name end
	ns.Compat.Spell.RequestData(id)
	return L["GATH_SPELL_ID"]:format(id)
end

local function foreverModel(line, skill)
	local rows = {}
	local now = ns.Compat.ServerTime()
	for i, e in ipairs(Seen() and Seen():Log(line) or {}) do
		rows[i] = { index = i, from = e.from, to = e.to, rise = L["GATH_RISE"]:format(e.from, e.to), spell = spellName(e.spell),
			window = View.WindowName(e.window), zone = e.zone or "", at = e.at,
			when = e.at and ns.Provenance.AgeText(max(0, now - e.at)) or "" }
	end
	local rank, top = skill.rank, skill.maxRank
	local model = { kind = "forever", rows = rows, empty = L["GATH_NO_RISE"], description = skill.description,
		band = L["GATH_FOREVER_BAND"]:format(rank, top) }
	local last = rows[1]
	if last then
		local what = { last.spell }
		if last.window ~= "" then what[#what + 1] = last.window end
		if last.zone ~= "" then what[#what + 1] = last.zone end
		model.now = L["GATH_FOREVER_LAST"]:format(last.rise, escape(concat(what, " · ")), last.when)
	else
		model.now = L["GATH_FOREVER_NONE"]
	end
	if rank < top then model.next = L["GATH_FOREVER_NEXT"]:format(rank + 1, top - rank, top)
	else model.next = L["GATH_FOREVER_MAX"]:format(top) end
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- The model of a skill line
---------------------------------------------------------------------------------------------------------------------
-- nil for a crafting profession (or while off). A skill not learned is shown from skill 1, without colours.
function View.Model(line)
	if not (PS() and PD() and ns.Features.On("professions")) then return nil end
	local kind = PS().Kind(line)
	if not kind or kind == "craft" then return nil end
	local skill = PS():Get(line)
	local learned = skill ~= nil
	local rank = learned and max(skill.rank, 1) or 1
	local bonus = learned and skill.bonus or 0
	local model
	if kind == "gather" and line == SKINNING then model = skinModel(rank, learned)
	elseif kind == "gather" then model = nodeModel(line, rank, learned)
	elseif kind == "fishing" then
		model = fishModel(rank + bonus, learned)
		if bonus > 0 then model.extra = L["GATH_BONUS"]:format(bonus) end
	elseif PS().Named(line) then
		if not skill then return nil end
		model = foreverModel(line, skill)
	else
		model = boxModel(rank, learned)
	end
	if not learned then model.extra = L["GATH_PREVIEW"] end
	model.line = line
	return model
end

---------------------------------------------------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------------------------------------------------
local function col(id, key, opts)
	opts.id, opts.title = id, L[key]
	return opts
end

local function textColumn(id, key, opts)
	local field = opts.field or id
	if not opts.text then opts.text = function(r) return escape(r[field]) end end
	return col(id, key, opts)
end

local function colourToken(r) return View.ColourToken(r.colour) end

local COLUMNS = {
	node = function()
		return {
			textColumn("node", "GATH_COL_NODE", { flex = 1, text = function(r) return r.node ~= "" and escape(r.node) or "—" end,
				value = function(r) return r.node end }),
			textColumn("gathers", "GATH_COL_GIVES", { flex = 1 }),
			textColumn("needs", "GATH_COL_NEEDS", { width = 110, mono = true, field = "levelText",
				value = function(r) return r.level end }),
			textColumn("colour", "LVL_COL_COLOUR", { width = 130, field = "colourText", token = colourToken }),
			textColumn("where", "GATH_COL_WHERE", { flex = 2, text = function(r) return zonesText(r.zones) end }),
		}
	end,
	skin = function()
		return {
			textColumn("level", "GATH_COL_CREATURE", { width = 140, mono = true, field = "range",
				value = function(r) return r.from end }),
			textColumn("needs", "GATH_COL_NEEDS", { width = 110, mono = true, field = "needText",
				value = function(r) return r.req end }),
			textColumn("colour", "LVL_COL_COLOUR", { width = 130, field = "colourText", token = colourToken }),
			textColumn("where", "GATH_COL_WHERE", { flex = 1, text = function(r) return zonesText(r.zones) end }),
		}
	end,
	fish = function()
		return {
			textColumn("name", "GATH_COL_AREA", { flex = 1 }),
			textColumn("base", "GATH_COL_FROM", { width = 100, mono = true, field = "baseText",
				value = function(r) return r.base end }),
			textColumn("chance", "GATH_COL_CHANCE", { width = 110, field = "chanceText",
				value = function(r) return r.chance end, token = function(r) return r.token or "text-2" end }),
			textColumn("fish", "GATH_COL_FISH", { flex = 1, text = function(r) return r.fishText end }),
		}
	end,
	box = function()
		return {
			textColumn("name", "GATH_COL_BOX", { flex = 1 }),
			textColumn("needs", "GATH_COL_NEEDS", { width = 110, mono = true, field = "levelText",
				value = function(r) return r.level end }),
			textColumn("colour", "LVL_COL_COLOUR", { width = 140, field = "colourText", token = colourToken }),
		}
	end,
	forever = function()
		return {
			textColumn("rise", "GATH_COL_RISE", { width = 100, mono = true, value = function(r) return r.to end }),
			textColumn("spell", "GATH_COL_SPELL", { flex = 1 }),
			textColumn("window", "GATH_COL_WINDOW", { width = 150 }),
			textColumn("zone", "GATH_COL_WHERE", { flex = 1 }),
			textColumn("when", "GATH_COL_WHEN", { width = 120, value = function(r) return r.at and -r.at end }),
		}
	end,
}

-- The tooltip of a row: what the cells cut, and the colours of a node whose level is known.
function View.Tip(kind, r)
	local out = {}
	local function add(text, token) if text and text ~= "" then out[#out + 1] = { text = text, token = token } end end
	if kind == "node" then
		add(escape(r.node ~= "" and r.node or r.gathers), "text-1")
		if r.node ~= "" and r.gathers ~= "" then add(L["GATH_TIP_GIVES"]:format(escape(r.gathers)), "text-2") end
		if r.req then
			local b = PD().GatherBands(r.req)
			add(L["GATH_TIP_BANDS"]:format(b.orange, b.yellow, b.green, b.grey), "text-2")
		elseif r.upper then
			add(L["GATH_TIP_AT_MOST"]:format(r.upper), "text-2")
		else
			add(L["GATH_TIP_NOT_SEEN"], "text-2")
		end
		if #r.zones > 0 then add(L["GATH_TIP_WHERE"]:format(zonesText(r.zones)), "text-2") end
	elseif kind == "skin" then
		add(L["GATH_TIP_CREATURES"]:format(r.range, r.needText), "text-1")
		if #r.zones > 0 then add(L["GATH_TIP_WHERE"]:format(zonesText(r.zones)), "text-2") end
	elseif kind == "fish" then
		add(escape(r.name), "text-1")
		if r.fishText ~= "" then add(L["GATH_TIP_FISH"]:format(r.fishText), "text-2") end
	end
	return out
end

local function newTable(panel, kind)
	local t = Widgets.DataTable(panel, COLUMNS[kind](), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		emptyIcon = "construction", emptyText = "", memory = "gathering." .. kind,
		rowSetup = function(row)
			row:HookScript("OnEnter", function(self)
				if not self.data then return end
				local tip = View.Tip(kind, self.data)
				if #tip > 0 then Widgets.Tooltip.Show(self, tip, "BOTTOM") end
			end)
			row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
		end })
	t:Hide()
	return t
end

-- One line of text that shows its whole text under the mouse (a long list of zones is cut with dots).
local function line(panel, style, token, y)
	local fs = Widgets.Text(panel, style, token, "LEFT")
	fs:SetWordWrap(false)
	fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -y)
	fs:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -y)
	local hit = CreateFrame("Frame", nil, panel)
	hit:SetAllPoints(fs)
	hit:EnableMouse(true)
	Widgets.Tooltip.Attach(hit, function()
		local text = fs:GetText()
		if text and text ~= "" then return { text } end
	end, "BOTTOM")
	return fs
end

View.TABLE_TOP, View.DESCRIPTION = 88, 36

function View.New(parent)
	local panel = CreateFrame("Frame", nil, parent)
	panel.band = line(panel, "BodyMedium", "text-1", 0)
	panel.now = line(panel, "Body", "text-1", 22)
	panel.next = line(panel, "Body", "text-2", 42)
	panel.extra = line(panel, "Small", "text-3", 64)
	panel.description = Widgets.Text(panel, "Small", "text-2", "LEFT")
	panel.description:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -View.TABLE_TOP + 4)
	panel.description:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -View.TABLE_TOP + 4)
	panel.description:SetWordWrap(true)
	panel.description:SetJustifyV("TOP")
	panel.description:SetHeight(View.DESCRIPTION - 6)
	panel.tables = {}

	function panel:Fill(model)
		self.model = model
		self.band:SetText(model.band or "")
		self.now:SetText(model.now or "")
		self.next:SetText(model.next or "")
		self.extra:SetText(model.extra or "")
		local description = model.description and escape(model.description) or ""
		self.description:SetText(description)
		self.description:SetShown(description ~= "")
		local t = self.tables[model.kind]
		if not t then
			t = newTable(self, model.kind)
			self.tables[model.kind] = t
		end
		for kind, other in pairs(self.tables) do if kind ~= model.kind then other:Hide() end end
		local top = View.TABLE_TOP + (description ~= "" and View.DESCRIPTION or 0)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -top)
		t:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
		t:Show()
		t:SetEmptyText(model.empty)
		-- another skill starts at the top of its list; the same one keeps the player's place
		local same = self.shown == model.line
		self.shown = model.line
		t:SetData(model.rows, same)
		self.table = t
	end

	return panel
end

if ns.addon then ns.addon.GatheringView = View end
