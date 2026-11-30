-- LevellingView: the "Levelling" page of the Professions destination (M17.4; SPEC-21 §7.1, §7.4; ui-style §9, ADR 0027).
-- Lua 5.1.
-- At the top the profession (a menu: the character's own first, with their level, then the others), the segmented choice
-- Cheapest / Fewest crafts and the chips Count alts, Count mail, Include trainer recipes, Break down intermediate
-- materials (the shopping list's switch) and, for Cooking, Fishing + Cooking. Under them the profession's level with a
-- ThinBar and its rank, one line that sums the route up and one with its warnings. Then the route of Data/ProfRoute.lua
-- as its list of steps in order (a route is not sorted: its columns have no click), the current step open: its
-- materials, one row each with a ThinBar owned/needed, "12 / 40" in mono, "Missing 28", the guild bank's column (dimmed
-- with age) and Accord's own auction price. The owned counts are those of M13.4 (Inventory:Count: bags, bank, mail and
-- alts as the chips say; the guild bank apart, never added); the columns of this table sort. A click opens another step.
-- "Missing to the shopping list" (the open step) and "Whole route to the shopping list" (tonal: no filled button) put
-- the recipes with their expected crafts in the shopping list, which adds up what is missing (§7.4). "Other recipes"
-- lists the recipes of the range that the route never takes (to buy, loot or get from a quest), with their source.
-- Gathering, Fishing, Lockpicking and the Forever skills show their parts instead of the route (M17.6, UI/Gathering.lua);
-- the same zone names say where the vendors of the other recipes are. No link and no address anywhere (PRF-01).
--   View:Line(), View:SetLine(line), View:Open(line), View.Command(input)      /accord level [profession]
--   View:Choices() -> { { id, text } }           the profession menu
--   View.StepRows(route, rank) -> rows, current  View.MaterialRows(route, index, current, opts)
--   View.SummaryText(route), View.Warnings(route), View.OtherRecipes(line, step)     plain data, tested offline
--   View:Select(index)                           opens a step (the current one again: the page follows it)
--   View:ToShopping(steps) -> added, left        View:AddStep(), View:AddRoute()
-- Only with the switch "professions" (which needs "econ").
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.LevellingView, ns.modules = View, ns.modules or {}
ns.modules.LevellingView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, tonumber = type, ipairs, pairs, tostring, tonumber
local max, min = math.max, math.min
local sort, concat = table.sort, table.concat

View.ROW_HEIGHT = 32
View.ICON = 20
View.SYMBOL = 18
View.CHIPS_TOP = 88
View.DETAIL_HEAD = 40
View.FOOTER = 48
View.MATS_MAX = 8          -- rows of materials before the table scrolls
View.STEPS_MIN = 3         -- rows of steps always left
View.ALTS = 3              -- alts named in the header
View.GATHER_FOOTER = 40    -- the status line under the parts of a skill without a route

View.selected = nil        -- the `from` of the step the player opened; nil: the current one
View.status, View.statusToken = nil, nil

local function R() return ns.ProfRoute end
local function PS() return ns.ProfSkills end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function now() return ns.Compat.ServerTime() end
local function ago(t) return t and ns.Provenance.AgeText(max(0, now() - t)) or nil end
local function money(c) return ns.BankView and ns.BankView.MoneyText(c) or tostring(c) end

function View.Enabled() return R() ~= nil and R().Enabled() end

---------------------------------------------------------------------------------------------------------------------
-- The profession shown
---------------------------------------------------------------------------------------------------------------------
local function saved(create)
	local char = ns.Config and ns.Config.db.char
	if not char then return nil end
	if type(char.levelling) ~= "table" then
		if not create then return nil end
		char.levelling = {}
	end
	return char.levelling
end

function View.ProfessionName(line)
	local own = PS():Get(line)
	local M = ns.RecipeModel
	if M and M.ProfessionName then return M.ProfessionName(line, own and own.name) end
	return own and own.name or tostring(line)
end

-- The chosen profession; without a choice the character's first crafting profession, else their first, else the first
-- of SPEC-21 §5.
function View:Line()
	local held = saved(false)
	local line = held and held.line
	if type(line) == "number" and PS().Kind(line) then return line end
	local own = PS():Lines()
	for _, s in ipairs(own) do if s.kind == "craft" then return s.skillLine end end
	return own[1] and own[1].skillLine or PS().ORDER[1]
end

function View:SetLine(line)
	if not PS().Kind(line) then return false end
	local held = saved(true)
	if not held then return false end
	if held.line ~= line then
		held.line = line
		View.selected, View.status, View.statusToken = nil, nil, nil
	end
	if self.frame and self.frame:IsVisible() then self:Refresh() end
	return true
end

-- The menu: the own professions with their level first, then the others (to prepare for a new one).
function View:Choices()
	local out, own = {}, {}
	for _, s in ipairs(PS():Lines()) do
		own[s.skillLine] = true
		out[#out + 1] = { id = s.skillLine, text = L["LVL_CHOICE_OWN"]:format(escape(View.ProfessionName(s.skillLine)), s.rank, s.maxRank) }
	end
	for _, line in ipairs(PS().ORDER) do
		if not own[line] then
			out[#out + 1] = { id = line, text = L["LVL_CHOICE_OTHER"]:format(escape(View.ProfessionName(line))), token = "text-3" }
		end
	end
	return out
end

-- The professions of the account's other characters at this line, from their last published record (read only, Q98):
-- "Name 150", highest first.
function View.Alts(line)
	local A, S, out = ns.Accounts, ns.Store, {}
	if not (A and S and ns.GuildKey and ns.GuildKey:Current()) then return out end
	for _, c in ipairs(A:OwnChars()) do
		if not c.isSelf then
			for _, p in ipairs(A.ProfsOf(S:Get("accounts", c.guid))) do
				if p.id == line then out[#out + 1] = { name = c.name or "?", rank = p.rank } end
			end
		end
	end
	sort(out, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.name < b.name end)
	return out
end

local RANKS = { [75] = "LVL_RANK_APPRENTICE", [150] = "LVL_RANK_JOURNEYMAN", [225] = "LVL_RANK_EXPERT",
	[300] = "LVL_RANK_ARTISAN" }
function View.RankName(maximum)
	return RANKS[maximum] and L[RANKS[maximum]] or tostring(maximum)
end

---------------------------------------------------------------------------------------------------------------------
-- The steps
---------------------------------------------------------------------------------------------------------------------
function View.RecipeName(recipe)
	local data = ns.Recipes and ns.Recipes.SpellData(recipe)
	if data and data.name then return data.name, data.icon, true end
	return L["RV_RECIPE_ID"]:format(recipe), nil, false
end

local function colourWord(colour) return L["LVL_COLOUR_" .. tostring(colour):upper()] end

-- The rows of the route's steps and the index of the current one (nil when the level is past the route's end).
function View.StepRows(route, rank)
	local out = {}
	if not route then return out end
	rank = rank or route.from
	local _, current = R().CurrentStep(route, rank)
	for i, st in ipairs(route.steps) do
		local row = { index = i, from = st.from, to = st.to, recipe = st.recipe, train = st.train, cost = st.cost, step = st }
		if st.recipe then
			row.name, row.icon, row.resolved = View.RecipeName(st.recipe)
			row.range = L["LVL_RANGE"]:format(st.from, st.to)
			row.colour = st.colour
			row.colourText = st.estimated and L["LVL_ESTIMATED"]:format(colourWord(st.colour)) or colourWord(st.colour)
			row.crafts = st.crafts
			row.craftsText = L["LVL_CRAFTS"]:format(st.crafts)
			row.source = st.learn and L["LVL_FROM_TRAINER"]:format(money(st.learn)) or ""
		else
			row.name = L["LVL_TRAIN"]:format(View.RankName(st.max))
			row.range, row.colourText, row.craftsText = tostring(st.from), "", ""
			row.source = st.level and st.level > 0 and L["LVL_CHAR_LEVEL"]:format(st.level) or ""
		end
		row.costText = st.cost and st.cost > 0 and money(st.cost) or ""
		if current == nil or i < current then row.state = "done"
		elseif i == current then row.state = "current"
		elseif i == current + 1 then row.state = "next"
		else row.state = "later" end
		row.stateText = row.state == "later" and "" or L["LVL_STATE_" .. row.state:upper()]
		out[#out + 1] = row
	end
	return out, current
end

local function areaName(area)
	return ns.Compat.Map.AreaName(area)
end

-- The materials of step `index`: need from the route, owned from the counts of M13.4 (`opts`: alts, mail), the guild
-- bank apart, Accord's own price. `earlier` is what the steps between the current one and this one use of the same item.
function View.MaterialRows(route, index, current, opts)
	local st = route and route.steps[index]
	if not (st and st.recipe) then return {} end
	opts = opts or R():Options()
	local earlier = {}
	for i = current or index, index - 1 do
		for _, m in ipairs(route.steps[i].materials or {}) do earlier[m.item] = (earlier[m.item] or 0) + m.n end
	end
	local items = {}
	for _, m in ipairs(st.materials) do items[#items + 1] = m.item end
	local Inv, P = ns.Inventory, ns.Prices
	local counts = Inv and Inv:CountMany(items, { alts = opts.alts, mail = opts.mail, guildBank = true }) or {}
	local out = {}
	for _, m in ipairs(st.materials) do
		local c = counts[m.item] or { owned = 0, alts = {}, others = {}, ages = {} }
		local r = { item = m.item, need = m.n, owned = c.owned, missing = max(0, m.n - c.owned), broken = 0, count = c,
			guildBank = c.guildBank, guildBankAt = c.guildBankAt, earlier = earlier[m.item], free = m.free,
			areas = m.free and st.fish and st.fish[m.item] or nil }
		r.name = ns.Wishlist and (ns.Wishlist.ItemName(m.item)) or tostring(m.item)
		if P and not m.free then r.price, r.priceAge, r.priceAt = P:Get(m.item) end
		out[#out + 1] = r
	end
	return out
end

function View.MaterialTip(r)
	local out = ns.ShoppingView.MaterialTip(r, R():Options())
	if r.earlier and r.earlier > 0 then
		out[#out + 1] = { text = L["LVL_TIP_EARLIER"]:format(r.earlier), token = "warn" }
	end
	if r.areas then
		local places = {}
		for _, a in ipairs(r.areas) do
			local name = areaName(a.area)
			if name then places[#places + 1] = L["LVL_TIP_AREA"]:format(escape(name), a.base) end
		end
		out[#out + 1] = { text = #places > 0 and L["LVL_TIP_FISH"]:format(concat(places, ", ")) or L["LVL_TIP_FISH_ANY"],
			token = "text-2" }
	end
	return out
end

-- "To 300: 14 steps, ≈ 410 crafts, ≈ 38g at auction prices, oldest price 3 h ago".
function View.SummaryText(route)
	if not route or #route.steps == 0 then return "" end
	local parts = { L["LVL_SUM_STEPS"]:format(route.to, #route.steps, route.crafts) }
	local P = ns.Prices
	if P and P:Available() then
		local oldest
		for _, st in ipairs(route.steps) do
			for _, m in ipairs(st.missing or {}) do
				local _, _, at = P:Get(m.item)
				if at and (not oldest or at < oldest) then oldest = at end
			end
		end
		local text = L["LVL_SUM_COST"]:format(money(route.cost))
		if oldest then text = text .. L["LVL_SUM_AGE"]:format(ago(oldest)) end
		parts[#parts + 1] = text
	else
		parts[#parts + 1] = L["SHOP_NO_PRICES"]
	end
	return concat(parts, ", ")
end

-- The lines under the summary: why the route stops, what stayed out, what is only estimated.
function View.Warnings(route)
	local out = {}
	if not route then return out end
	if route.preview then out[#out + 1] = L["LVL_WARN_PREVIEW"] end
	if route.stop == "level" then
		out[#out + 1] = L["LVL_STOP_LEVEL"]:format(route.to, View.RankName(route.stopRank.max), route.stopRank.level)
	elseif route.stop == "rank" then
		out[#out + 1] = L["LVL_STOP_RANK"]:format(route.to)
	elseif route.stop == "recipes" then
		out[#out + 1] = L["LVL_STOP_RECIPES"]:format(route.to)
	end
	local left = route.left or {}
	if #(left.reagents or {}) > 0 then out[#out + 1] = L["LVL_WARN_REAGENTS"]:format(#left.reagents) end
	if #(left.thresholds or {}) > 0 then out[#out + 1] = L["LVL_WARN_THRESHOLDS"]:format(#left.thresholds) end
	if (left.fish or 0) > 0 then out[#out + 1] = L["LVL_WARN_FISH"]:format(left.fish) end
	if (route.estimated or 0) > 0 then out[#out + 1] = L["LVL_WARN_ESTIMATED"]:format(route.estimated) end
	local unpriced = 0
	for _ in pairs(route.unpriced or {}) do unpriced = unpriced + 1 end
	if unpriced > 0 and ns.Prices and ns.Prices:Available() then out[#out + 1] = L["LVL_WARN_UNPRICED"]:format(unpriced) end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Other recipes of a range (Q96): to buy, loot or get from a quest. The route never takes them.
---------------------------------------------------------------------------------------------------------------------
local SOURCES = { { "vendor", "LVL_SRC_VENDOR" }, { "limited", "LVL_SRC_LIMITED" }, { "drop", "LVL_SRC_DROP" },
	{ "world", "LVL_SRC_WORLD" }, { "quest", "LVL_SRC_QUEST" } }

function View.OtherRecipes(line, step)
	local T, PD, out = ns.SkillThresholds, ns.ProfData, {}
	if not (T and PD and step and step.recipe) then return out end
	local learned = {}
	for _, id in ipairs(T:Learned(line)) do learned[id] = true end
	for _, id in ipairs(T:Seen(line)) do
		local items = not learned[id] and not PD.TrainerRecipe(id) and PD.RecipeItems(id)
		local th = items and #items > 0 and T:Get(id, line)
		if th and th.orange < step.to and th.grey > step.from then
			local has, vendors, listed = {}, {}, {}
			for _, it in ipairs(items) do
				local src = PD.ItemSource(it.item) or {}
				for _, s in ipairs(SOURCES) do if src[s[1]] then has[s[1]] = true end end
				for _, npc in ipairs(src.vendors or {}) do
					if not listed[npc] then listed[npc] = true vendors[#vendors + 1] = npc end
				end
			end
			if has.limited then has.vendor = nil end
			if has.world then has.drop = nil end
			local words = {}
			local zones = ns.GatheringView and ns.GatheringView.PlaceNames(vendors) or {}
			for _, s in ipairs(SOURCES) do
				if has[s[1]] then
					local word = L[s[2]]
					if #zones > 0 and (s[1] == "vendor" or s[1] == "limited") then
						word = L["LVL_SRC_AT"]:format(word, escape(concat(zones, ", ")))
					end
					words[#words + 1] = word
				end
			end
			out[#out + 1] = { recipe = id, name = View.RecipeName(id), orange = th.orange, grey = th.grey,
				source = #words > 0 and concat(words, ", ") or L["LVL_SRC_UNKNOWN"] }
		end
	end
	sort(out, function(a, b) if a.orange ~= b.orange then return a.orange < b.orange end return a.recipe < b.recipe end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------------------------------------------------
local function setStatus(text, token)
	View.status, View.statusToken = text, token
	if View.frame and View.frame:IsVisible() then View:Refresh() end
end

-- Opens a step. The current one: the page follows the level again.
function View:Select(index)
	local row = self.rows and self.rows[index]
	if not row then return false end
	View.selected = row.state ~= "current" and row.from or nil
	if self.frame and self.frame:IsVisible() then self:Refresh() end
	return true
end

-- Puts the recipes of `steps` in the shopping list with their expected crafts (a recipe in two steps adds them up; one
-- already listed keeps the larger number). Returns how many recipes went in and how many did not fit.
function View:ToShopping(steps)
	local S = ns.Shopping
	if not (S and View.Enabled()) then return 0, 0 end
	local crafts, order = {}, {}
	for _, st in ipairs(steps or {}) do
		if st.recipe then
			if not crafts[st.recipe] then crafts[st.recipe] = 0 order[#order + 1] = st.recipe end
			crafts[st.recipe] = crafts[st.recipe] + st.crafts
		end
	end
	local line, added, left, why = self:Line(), 0, 0, nil
	for _, recipe in ipairs(order) do
		local e, reason = S:AddAtLeast(recipe, min(crafts[recipe], S.QTY_MAX), line)
		if e then added = added + 1 else left, why = left + 1, reason end
	end
	if left > 0 and why == "full" then
		setStatus(L["LVL_ADDED_FULL"]:format(added, left, S.MAX_RECIPES), "warn")
	elseif left > 0 then
		setStatus(ns.ShoppingView and ns.ShoppingView.ErrorText(why) or tostring(why), "err")
	elseif added > 0 then
		setStatus(L["LVL_ADDED"]:format(added), "ok")
	end
	return added, left
end

function View:AddStep()
	local row = self.rows and self.openIndex and self.rows[self.openIndex]
	if not row then return 0, 0 end
	return self:ToShopping({ row.step })
end

-- Every step that remains, the first ones first (they are kept when the list is full).
function View:AddRoute()
	local steps = {}
	for _, row in ipairs(self.rows or {}) do
		if row.state ~= "done" then steps[#steps + 1] = row.step end
	end
	return self:ToShopping(steps)
end

function View:Open(line)
	if not View.Enabled() or not ns.Shell then return false end
	if line then self:SetLine(line) end
	return ns.Shell:OpenView("levelling") and true or false
end

-- The skill line named by `text`: its number, or the start of the profession's name in the client's language.
function View.LineOf(text)
	local number = tonumber(text)
	if number then return PS().Kind(number) and number or nil end
	local needle = text:lower()
	local lines = {}
	for _, s in ipairs(PS():Lines()) do lines[#lines + 1] = s.skillLine end   -- the Forever skills have no fixed id
	for _, line in ipairs(PS().ORDER) do lines[#lines + 1] = line end
	for _, line in ipairs(lines) do
		local name = View.ProfessionName(line):lower()
		if name:sub(1, #needle) == needle then return line end
	end
	return nil
end

-- /accord level [profession]
function View.Command(input)
	local word = tostring(input or ""):match("^%s*%S+%s+(.-)%s*$")
	local line
	if word and word ~= "" then
		line = View.LineOf(word)
		if not line and ns.addon then ns.addon:Print(L["LVL_UNKNOWN_PROF"]:format(escape(word))) end
	end
	View:Open(line)
end

---------------------------------------------------------------------------------------------------------------------
-- The dialog of the other recipes
---------------------------------------------------------------------------------------------------------------------
local function col(id, key, opts)
	opts.id, opts.title = id, key and L[key] or ""
	if opts.sortable == nil then opts.sortable = key ~= nil end
	return opts
end

function View:ShowOther()
	local row = self.rows and self.openIndex and self.rows[self.openIndex]
	if not row or not row.recipe then return nil end
	local list = View.OtherRecipes(self:Line(), row.step)
	if not self.otherDialog then
		local d = Widgets.Dialog(UIParent, "AzerothAccordLevellingOtherDialog", { width = 620, height = 380 })
		d:SetTitle(L["LVL_OTHER_TITLE"])
		d.hint = Widgets.Text(d.card, "Small", "text-3", "LEFT")
		d.hint:SetPoint("TOPLEFT", d.card, "TOPLEFT", Widgets.DIALOG.pad, -56)
		d.hint:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -Widgets.DIALOG.pad, -56)
		d.hint:SetText(L["LVL_OTHER_HINT"])
		d.table = Widgets.DataTable(d.card, {
			col("recipe", "RV_COL_RECIPE", { flex = 2, value = function(r) return r.name end, text = function(r)
				return escape(r.name)
			end }),
			col("skill", "LVL_COL_SKILL", { width = 100, mono = true, value = function(r) return r.orange end,
				text = function(r) return L["LVL_RANGE"]:format(r.orange, r.grey) end }),
			col("source", "LVL_COL_SOURCE", { width = 200, text = function(r) return r.source end }),
		}, { rowHeight = View.ROW_HEIGHT, pool = 7, maxPool = 20, emptyText = L["LVL_OTHER_NONE"], memory = "levelling.other" })
		d.table:SetPoint("TOPLEFT", d.card, "TOPLEFT", Widgets.DIALOG.pad, -84)
		d.table:SetPoint("BOTTOMRIGHT", d.card, "BOTTOMRIGHT", -Widgets.DIALOG.pad, 64)
		d.close = Widgets.Button(d.card, { text = L["SHOP_CLOSE"], style = "text", dense = true, onClick = function() d:Close() end })
		d:SetActions({ d.close })
		self.otherDialog = d
	end
	self.otherDialog.table:SetData(list)
	self.otherDialog:Open()
	return self.otherDialog
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function placeAfterIcon(t, cell, frame, column)
	local pos = t.pos and t.pos[column]
	if pos then
		cell:ClearAllPoints()
		cell:SetWidth(max(pos.w - View.ICON - 16, 1))
		cell:SetPoint("LEFT", frame, "LEFT", pos.x + View.ICON + 8, 0)
	end
end

local function token(colour) return colour == "grey" and "prof-gray" or ("prof-" .. tostring(colour)) end
View.ColourToken = token

local function stepColumns()
	local function fixed(id, key, width, field, extra)
		local c = { width = width, sortable = false, text = function(r) return r[field] end }
		for k, v in pairs(extra or {}) do c[k] = v end
		return col(id, key, c)
	end
	local function colour(r) return r.colour and token(r.colour) or "text-2" end
	return {
		fixed("range", "LVL_COL_SKILL", 90, "range", { mono = true }),
		col("recipe", "RV_COL_RECIPE", { flex = 2, sortable = false, value = function(r) return r.name end,
			render = function(cell, r, row)
				cell:SetText(escape(r.name))
				Theme.Text(cell, r.recipe and colour(r) or "text-1")
				placeAfterIcon(View.frame.steps, cell, row, 2)
			end }),
		fixed("colour", "LVL_COL_COLOUR", 130, "colourText", { token = colour }),
		fixed("crafts", "LVL_COL_CRAFTS", 90, "craftsText", { mono = true, align = "RIGHT" }),
		fixed("cost", "LVL_COL_COST", 100, "costText", { align = "RIGHT" }),
		fixed("source", "LVL_COL_SOURCE", 150, "source", { token = function() return "text-2" end }),
		fixed("state", "LVL_COL_STATE", 80, "stateText", { token = function(r)
			return r.state == "current" and "accent-text" or "text-3"
		end }),
	}
end

local function materialColumns()
	local S = function() return ns.ShoppingView end
	return {
		col("item", "ORD_COL_ITEM", { flex = 2, value = function(r) return r.name end, render = function(cell, r, row)
			cell:SetText(escape(r.name))
			local info = ns.Compat.Item.Info(r.item)
			if ns.BankView and ns.BankView.PaintQuality then ns.BankView.PaintQuality(cell, info and info.quality)
			else Theme.Text(cell, "text-1") end
			placeAfterIcon(View.frame.mats, cell, row, 1)
		end }),
		col("bar", nil, { width = 120, render = function(cell) cell:SetText("") end }),
		col("count", "SHOP_COL_OWNED", { width = 90, mono = true, align = "RIGHT",
			text = function(r) return S().CountText(r) end, value = function(r) return r.owned end }),
		col("missing", "SHOP_COL_MISSING", { width = 150, text = function(r) return S().MissingText(r) end,
			value = function(r) return r.missing end, token = function(r) return r.missing > 0 and "err" or "ok" end }),
		col("bank", "SHOP_COL_BANK", { width = 90, text = function(r) return S().BankText(r) end,
			value = function(r) return r.guildBank end, token = function(r)
				local old = r.guildBankAt and now() - r.guildBankAt > (ns.Provenance.DIM_DAYS.bank or 7) * 86400
				return old and "text-3" or "text-2"
			end }),
		col("price", "SHOP_COL_PRICE", { width = 100, align = "RIGHT", text = function(r) return S().PriceText(r) end,
			value = function(r) return r.price end, token = function(r)
				return (r.priceAge and r.priceAge > ns.Prices.STALE) and "text-3" or "text-2"
			end }),
	}
end

local function setIcon(row, texture, t, column)
	local pos = t.pos and t.pos[column]
	local x = pos and pos.x or 8
	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", row, "LEFT", x, 0)
	if texture then row.icon:SetTexture(texture) row.icon:Show() else row.icon:Hide() end
	return x
end

local function stepSetup(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(View.ICON, View.ICON)
	row.symbol = Widgets.Icon(row, "book", View.SYMBOL, "text-2", "ARTWORK")   -- a rank to learn
	row:HookScript("OnEnter", function(self)
		local d = self.data
		if d and d.step.estimated then Widgets.Tooltip.Show(self, { escape(d.name), L["LVL_TIP_ESTIMATED"] }, "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

local function stepUpdate(row, d)
	local x = setIcon(row, d.icon, View.frame.steps, 2)
	row.symbol:ClearAllPoints()
	row.symbol:SetPoint("LEFT", row, "LEFT", x, 0)
	row.symbol:SetShown(d.recipe == nil)
end

local function materialSetup(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(View.ICON, View.ICON)
	row.bar = Widgets.ThinBar(row, { width = 104 })
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.MaterialTip(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

local function materialUpdate(row, r)
	local t = View.frame.mats
	setIcon(row, ns.Compat.Item.Icon(r.item), t, 1)
	local pos = t.pos and t.pos[2]
	row.bar:ClearAllPoints()
	row.bar:SetPoint("LEFT", row, "LEFT", (pos and pos.x or 0) + 8, 0)
	row.bar:SetWidth(max((pos and pos.w or 120) - 16, 8))
	local f = r.need > 0 and min(r.owned, r.need) / r.need or 1
	row.bar:SetFraction(f)
	Theme.Fill(row.bar.fill, f >= 1 and "ok" or "accent")
end

function View:Build(f)
	self.frame = f
	f.title = Theme.NewText(f, "H1", "text-1")
	f.title:SetJustifyH("LEFT")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -10)
	f.title:SetText(L["LVL_TITLE"])
	f.private = Widgets.Text(f, "Small", "text-3", "RIGHT")
	f.private:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -10)
	f.private:SetText(L["LVL_PRIVATE"])
	-- the toolbar: the profession, the criterion, the chips
	f.profession = Widgets.Select(f, { width = 240, rows = 13, onSelect = function(line) View:SetLine(line) end })
	f.profession:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -48)
	f.criterion = Widgets.Segmented(f, { { id = "cheapest", text = L["LVL_CHEAPEST"] }, { id = "fewest", text = L["LVL_FEWEST"] } },
		function(id) if R():Options().criterion ~= id then R():SetOption("criterion", id) View:Refresh() end end)
	f.criterion:SetPoint("LEFT", f.profession, "RIGHT", 12, 0)
	f.chips = {}
	local function chip(key, text, tip)
		local c = Widgets.Chip(f, { text = text, onClick = function(ch)
			local on = not ch:IsSelected()
			if key == "breakdown" then ns.Shopping:SetBreakdown(on) else R():SetOption(key, on) end
			View:Refresh()
		end, onResize = function() View:Layout() end })
		Widgets.Tooltip.Attach(c, { text, tip }, "BOTTOM")
		f.chips[#f.chips + 1] = c
		f[key] = c
		return c
	end
	chip("alts", L["SHOP_COUNT_ALTS"], L["SHOP_COUNT_ALTS_TIP"])
	chip("mail", L["SHOP_COUNT_MAIL"], L["SHOP_COUNT_MAIL_TIP"])
	chip("trainer", L["LVL_TRAINER"], L["LVL_TRAINER_TIP"])
	chip("breakdown", L["SHOP_BREAKDOWN"], L["LVL_BREAKDOWN_TIP"])
	chip("fishing", L["LVL_FISHING"], L["LVL_FISHING_TIP"])
	-- the header
	f.name = Theme.NewText(f, "BodyMedium", "text-1")
	f.name:SetJustifyH("LEFT")
	f.bar = Widgets.ThinBar(f, { width = 200 })
	f.level = Widgets.Text(f, "Mono", "text-2", "LEFT")
	f.alt = Widgets.Text(f, "Small", "text-3", "RIGHT")
	f.alt:SetWordWrap(false)
	f.summary = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.summary:SetWordWrap(false)
	f.notes = Widgets.Text(f, "Small", "warn", "LEFT")
	f.notes:SetWordWrap(false)
	f.notesHit = CreateFrame("Frame", nil, f)
	f.notesHit:SetAllPoints(f.notes)
	f.notesHit:EnableMouse(true)
	Widgets.Tooltip.Attach(f.notesHit, function() return View.warnings or {} end, "BOTTOM")
	f.message = Widgets.Text(f, "Body", "text-3", "LEFT")
	-- the parts of the skills without a route (M17.6)
	if ns.GatheringView then
		f.gather = ns.GatheringView.New(f)
		f.gather:Hide()
	end
	-- the steps
	f.steps = Widgets.DataTable(f, stepColumns(), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 40,
		emptyIcon = "trending_up", emptyText = L["LVL_NO_STEPS"], rowSetup = stepSetup, rowUpdate = stepUpdate,
		isSelected = function(d) return d.index == View.openIndex end,
		onRowClick = function(d) View:Select(d.index) end })
	-- the open step
	f.stepTitle = Widgets.Text(f, "BodyMedium", "text-1", "LEFT")
	f.stepTitle:SetWordWrap(false)
	f.add = Widgets.Button(f, { icon = ns.Assets.ActionIcon("LVL_ADD_STEP"), text = L["LVL_ADD_STEP"], style = "tonal", dense = true, width = 230,
		onClick = function() View:AddStep() end })
	Widgets.Tooltip.Attach(f.add, { L["LVL_ADD_STEP"], L["LVL_ADD_TIP"] }, "TOP")
	f.other = Widgets.Button(f, { text = L["LVL_OTHER"]:format(0), style = "text", dense = true, width = 170,
		onClick = function() View:ShowOther() end })
	f.other:SetPoint("RIGHT", f.add, "LEFT", -8, 0)
	f.mats = Widgets.DataTable(f, materialColumns(), { rowHeight = View.ROW_HEIGHT, pool = View.MATS_MAX, maxPool = 20,
		emptyText = L["LVL_NO_MATERIALS"], rowSetup = materialSetup, rowUpdate = materialUpdate, memory = "levelling.materials" })
	-- the footer
	f.addAll = Widgets.Button(f, { icon = ns.Assets.ActionIcon("LVL_ADD_ROUTE"), text = L["LVL_ADD_ROUTE"], style = "tonal", dense = true, width = 250,
		onClick = function() View:AddRoute() end })
	f.addAll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 8)
	Widgets.Tooltip.Attach(f.addAll, { L["LVL_ADD_ROUTE"], L["LVL_ADD_TIP"] }, "TOP")
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 4, 16)
	f.status:SetPoint("RIGHT", f.addAll, "LEFT", -12, 0)
	f.status:SetWordWrap(false)
	f:HookScript("OnSizeChanged", function() View:Layout() end)
end

-- Places everything under the toolbar: the chips may take two lines, the materials as many rows as they have (up to
-- MATS_MAX), the steps the rest.
function View:Layout()
	local f = self.frame
	if not f then return end
	local width = (f:GetWidth() or 0) > 100 and f:GetWidth() or 900
	local height = (f:GetHeight() or 0) > 100 and f:GetHeight() or 600
	local shown = {}
	for _, c in ipairs(f.chips) do if c:IsShown() then shown[#shown + 1] = c end end
	local y = View.CHIPS_TOP   -- a skill without a route has no chips: its header moves up
	if #shown > 0 then y = y + Widgets.Flow(f, shown, width, 32, 8, 0, View.CHIPS_TOP) + 12 end
	f.name:ClearAllPoints()
	f.name:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -y)
	f.bar:ClearAllPoints()
	f.bar:SetPoint("LEFT", f.name, "RIGHT", 12, 0)
	f.level:ClearAllPoints()
	f.level:SetPoint("LEFT", f.bar, "RIGHT", 12, 0)
	-- two corners at the same height: a "RIGHT" point of the page would stretch a text down to its middle
	local function line(region, at)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -at)
		region:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -at)
	end
	f.alt:ClearAllPoints()
	f.alt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -y)
	line(f.summary, y + 24)
	line(f.notes, y + 44)
	line(f.message, y + 76)
	if f.gather then
		f.gather:ClearAllPoints()
		f.gather:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(y + 28))
		f.gather:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.GATHER_FOOTER)
	end
	local top = y + 68
	local head = 34
	local rows = max(2, min(self.materialCount or 4, View.MATS_MAX))
	local room = height - top - View.DETAIL_HEAD - View.FOOTER
	local stepsMin = head + View.STEPS_MIN * View.ROW_HEIGHT
	local matsH = min(head + rows * View.ROW_HEIGHT + 2, max(room - stepsMin, head + 2 * View.ROW_HEIGHT))
	local stepsH = max(room - matsH, stepsMin)
	f.steps:ClearAllPoints()
	f.steps:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.steps:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -top)
	f.steps:SetHeight(stepsH)
	local detail = top + stepsH + 4
	f.add:ClearAllPoints()
	f.add:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -detail)
	f.stepTitle:ClearAllPoints()
	f.stepTitle:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -(detail + 8))
	f.stepTitle:SetPoint("RIGHT", f.other, "LEFT", -12, 0)
	f.mats:ClearAllPoints()
	f.mats:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(detail + View.DETAIL_HEAD - 4))
	f.mats:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, View.FOOTER)
end

local ROUTE_PARTS = { "summary", "notes", "notesHit", "steps", "stepTitle", "add", "other", "mats", "addAll" }

local function showRoute(f, on)
	for _, key in ipairs(ROUTE_PARTS) do f[key]:SetShown(on) end
	f.message:SetShown(not on)
	if f.gather then f.gather:Hide() end
end

local function drawHeader(f, line, skill)
	f.name:SetText(escape(View.ProfessionName(line)))
	if skill then
		f.bar:SetFraction(skill.maxRank > 0 and skill.rank / skill.maxRank or 0)
		if skill.kind == "forever" then   -- no Apprentice ... Artisan: the numbers only
			f.level:SetText(L["LVL_LEVEL_PLAIN"]:format(skill.rank, skill.maxRank))
		else
			f.level:SetText(L["LVL_LEVEL"]:format(skill.rank, skill.maxRank, View.RankName(skill.maxRank)))
		end
	else
		f.bar:SetFraction(0)
		f.level:SetText(L["LVL_NOT_LEARNED"])
	end
	local alts = {}
	for i, a in ipairs(View.Alts(line)) do
		if i > View.ALTS then break end
		alts[#alts + 1] = L["LVL_ALT"]:format(escape(a.name), a.rank)
	end
	f.alt:SetText(#alts > 0 and L["LVL_ALTS"]:format(concat(alts, ", ")) or "")
end

function View:Draw()
	local f = self.frame
	local line = self:Line()
	local opts = R():Options()
	local skill = PS():Get(line)
	local kind = PS().Kind(line)
	f.profession:SetChoices(self:Choices())
	f.profession:Select(line, true)
	f.criterion:Select(opts.criterion)
	f.alts:SetSelected(opts.alts)
	f.mail:SetSelected(opts.mail)
	f.mail:SetShown(ns.Inventory == nil or ns.Inventory.READ_MAIL)
	f.trainer:SetSelected(opts.trainer)
	f.breakdown:SetSelected(opts.breakdown)
	f.fishing:SetSelected(opts.fishing)
	f.fishing:SetShown(line == PS().COOKING)
	local craft = kind == "craft"
	f.criterion:SetShown(craft)
	for _, c in ipairs(f.chips) do
		if not craft then c:Hide() elseif c ~= f.mail and c ~= f.fishing then c:Show() end
	end
	drawHeader(f, line, skill)
	if not craft then
		self.rows, self.openIndex, self.materialCount = {}, nil, nil
		showRoute(f, false)
		local model = ns.GatheringView and ns.GatheringView.Model(line)
		f.message:SetShown(false)
		f.status:SetText(L["GATH_HINT"])
		Theme.Text(f.status, "text-3")
		self:Layout()
		if model and f.gather then
			f.gather:Show()
			f.gather:Fill(model)
		end
		return
	end
	local route, message
	if opts.fishing and line == PS().COOKING and not PS():Get(PS().FISHING) then
		message = L["LVL_NEEDS_FISHING"]
	else
		-- a stale route is computed again by itself (ProfRoute gathers the changes): asking only for a missing one
		route = R():Held(line) or R():Get(line)
		if not route then
			message = ns.Compat.InCombat() and L["LVL_WAIT_COMBAT"] or L["LVL_COMPUTING"]
		elseif #route.steps == 0 then
			if skill and skill.rank >= R().TARGET then message = L["LVL_DONE"]
			elseif route.stop == "recipes" or route.preview then message = L["LVL_NOTHING_SEEN"] end
			if message and #View.Warnings(route) > 0 and not route.preview then
				message = message .. "\n" .. concat(View.Warnings(route), "\n")
			end
		end
	end
	if message then
		self.rows, self.openIndex, self.materialCount = {}, nil, nil
		showRoute(f, false)
		f.message:SetText(message)
		f.status:SetText(View.status or "")
		self:Layout()
		return
	end
	showRoute(f, true)
	local rows, current = View.StepRows(route, skill and skill.rank or nil)
	self.rows = rows
	local open
	if View.selected then
		for _, r in ipairs(rows) do if r.from == View.selected then open = r.index break end end
		if not open then View.selected = nil end
	end
	open = open or current or (rows[#rows] and #rows or nil)
	self.openIndex = open
	local mats = open and View.MaterialRows(route, open, current, opts) or {}
	self.materialRows = mats
	self.materialCount = #mats
	f.summary:SetText(View.SummaryText(route))
	View.warnings = View.Warnings(route)
	f.notes:SetText(concat(View.warnings, " · "))
	self:Layout()
	f.steps:SetData(rows, true)
	-- when the current step moves, bring it into sight (once: the player's scroll is kept after that)
	local follow = line .. ":" .. tostring(current and rows[current].from)
	if current and View.followed ~= follow then
		View.followed = follow
		f.steps:SetOffset(max(0, current - 2))
	end
	local row = open and rows[open]
	local others = row and View.OtherRecipes(line, row.step) or {}
	if row and row.recipe then
		f.stepTitle:SetText(L["LVL_STEP_TITLE"]:format(row.range, escape(row.name), row.crafts))
	elseif row then
		f.stepTitle:SetText(L["LVL_TRAIN_TITLE"]:format(escape(row.name),
			row.step.level or 0, money(row.step.cost or 0)))
	else
		f.stepTitle:SetText("")
	end
	f.other:SetLabel(L["LVL_OTHER"]:format(#others))
	f.other:SetShown(#others > 0)
	f.mats:SetEmptyText(L[(row and not row.recipe) and "LVL_TRAIN_HINT" or "LVL_NO_MATERIALS"])
	f.mats:SetData(mats, true)
	local missing, remaining = false, false
	for _, m in ipairs(mats) do if m.missing > 0 then missing = true end end
	for _, r in ipairs(rows) do if r.recipe and r.state ~= "done" then remaining = true end end
	f.add:SetShown(row ~= nil and row.recipe ~= nil)
	f.add:SetEnabled(missing)
	f.addAll:SetEnabled(remaining)
	local hint = route.stale and L["LVL_UPDATING"] or L["LVL_HINT"]
	f.status:SetText(View.status or hint)
	Theme.Text(f.status, View.status and View.statusToken or "text-3")
end

-- Draws again; a route computed at once while drawing asks for one more pass instead of drawing inside itself.
function View:Refresh()
	if not self.frame then return end
	if self.drawing then self.again = true return end
	self.drawing = true
	local passes = 0
	repeat
		self.again = false
		passes = passes + 1
		local ok, err = pcall(self.Draw, self)
		if not ok then
			if geterrorhandler then geterrorhandler()(err) end
			break
		end
	until not self.again or passes >= 3
	self.drawing = false
end

if ns.Shell then
	ns.Shell:RegisterView("levelling", { label = L["LVL_TITLE"], order = 26, dest = "professions",
		visible = function() return View.Enabled() end,
		build = function(f)
			View:Build(f)
			f:HookScript("OnShow", function() View:Refresh() end)
			View:Refresh()
		end })
end

if ns.addon then
	ns.addon.LevellingView = View
	if ns.Bus then
		local function changed()
			if View.Enabled() and View.frame and View.frame:IsVisible() then View:Refresh() end
		end
		ns.Bus:On("PROF_ROUTE_CHANGED", function(line) if View.Enabled() and line == View:Line() then changed() end end)
		-- SHOPPING_CHANGED gathers what the counts come from: the bags, the materials, the prices, the guild bank
		for _, event in ipairs({ "SHOPPING_CHANGED", "PROF_SKILLS_CHANGED", "PROF_THRESHOLDS_CHANGED", "RECIPE_NAMES_UPDATED",
			"PROF_SEEN_CHANGED" }) do
			ns.Bus:On(event, changed)
		end
		for _, event in ipairs({ "GUILD_CHANGED", "DEMO_CHANGED" }) do
			ns.Bus:On(event, function()
				View.selected, View.status, View.statusToken = nil, nil, nil
				changed()
			end)
		end
	end
end
