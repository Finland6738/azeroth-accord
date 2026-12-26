-- LevellingView: the "Levelling" page of the Professions destination (M17.4; SPEC-21 §7.1, §7.4; ui-style §9, ADR 0027).
-- Lua 5.1.
-- At the left a side menu of the professions (Widgets.SideMenu, owner, 2026-11-30, as on Recipes): the character's own
-- with their level, then under a line the ones not learned, greyed; icons only in the guild window and in a narrow page.
-- In the card beside it the title, the segmented choice Cheapest / Fewest crafts and the chips Count alts, Count mail,
-- Include trainer recipes, Break down intermediate materials (the shopping list's switch) and, for Cooking,
-- Fishing + Cooking. Under them the profession's level with a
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
--   View:Choices() -> the items of the profession menu (Widgets.SideMenu)
--   View:Shape() -> narrow, slim, compact        what the page's size asks: icons only in the menu; fewer columns and
--                                                shorter words; the low layout (one header row, Options, both buttons below)
--   View:OptionItems() -> the checks of the Options menu (the chips of the low layout)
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
View.CHIPS_TOP = 52
View.DETAIL_HEAD = 40
View.FOOTER = 48
View.MENU_WIDTH = 240      -- the menu of the professions: "Leatherworking" and its level
View.MENU_GAP = 12         -- between the menu and the card
View.CARD_PAD = 12         -- the space between the card and what it holds
View.NARROW_WIDTH = 700    -- a page narrower than this shows the menu as icons only, as on Recipes
View.SLIM_WIDTH = 600      -- a card narrower than this drops columns and shortens words
View.COMPACT_HEIGHT = 500  -- a card lower than this (or a slim one) takes the compact layout
-- the compact layout: it fits a card of 316 points (the smallest window, 720 x 460)
View.COMPACT = { pad = 6, row = 28, head = 28, top = 52, detail = 32, footer = 32, gather = 24 }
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

-- The menu: the own professions with their level first, then under a line the others, greyed (to prepare for a new
-- one). The game's picture of the profession; the tooltip of the narrow menu says the name and the level.
function View:Choices()
	local out, own = {}, {}
	local function item(line)
		local name = escape(View.ProfessionName(line))
		local it = { id = line, text = name, texture = ns.Compat.TradeSkill.ProfessionIcon(line) }
		out[#out + 1] = it
		return it, name
	end
	for _, s in ipairs(PS():Lines()) do
		own[s.skillLine] = true
		local it, name = item(s.skillLine)
		it.note = L["LVL_MENU_LEVEL"]:format(s.rank, s.maxRank)
		it.tip = L["LVL_CHOICE_OWN"]:format(name, s.rank, s.maxRank)
	end
	local mine = #out
	for _, line in ipairs(PS().ORDER) do
		if not own[line] then
			local it, name = item(line)
			it.dim, it.tip = true, L["LVL_CHOICE_OTHER"]:format(name)
		end
	end
	if mine > 0 and out[mine + 1] then out[mine + 1].divider = true end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The options (the chips; in the compact layout a menu behind the Options button)
---------------------------------------------------------------------------------------------------------------------
local OPTIONS = { { "alts", "SHOP_COUNT_ALTS", "SHOP_COUNT_ALTS_TIP" }, { "mail", "SHOP_COUNT_MAIL", "SHOP_COUNT_MAIL_TIP" },
	{ "trainer", "LVL_TRAINER", "LVL_TRAINER_TIP" }, { "breakdown", "SHOP_BREAKDOWN", "LVL_BREAKDOWN_TIP" },
	{ "fishing", "LVL_FISHING", "LVL_FISHING_TIP" } }

-- Whether the option `key` has a meaning for the profession shown.
function View:OptionShown(key)
	local line = self:Line()
	if PS().Kind(line) ~= "craft" then return false end
	if key == "mail" then return ns.Inventory == nil or ns.Inventory.READ_MAIL == true end
	if key == "fishing" then return line == PS().COOKING end
	return true
end

function View:Toggle(key)
	local on = not R():Options()[key]
	if key == "breakdown" then ns.Shopping:SetBreakdown(on) else R():SetOption(key, on) end
	self:Refresh()
end

function View:OptionItems()
	local opts, out = R():Options(), {}
	for _, o in ipairs(OPTIONS) do
		local key = o[1]
		if self:OptionShown(key) then
			out[#out + 1] = { id = key, text = L[o[2]], checked = opts[key] == true, keepOpen = true,
				onClick = function() View:Toggle(key) end }
		end
	end
	return out
end

function View:ShowOptions()
	local items = self:OptionItems()
	self.optionMenu = items
	return Widgets.Menu.Show(self.frame.options, items, 280)
end

local function closeOptions()
	local M = Widgets.Menu
	if View.optionMenu and M.IsOpen() and M.frame.items == View.optionMenu then M.Hide() end
	View.optionMenu = nil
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
-- name, icon, resolved. The icon is the Recipes tab's (Recipes.IconOf, #543): `wanted` collects the recipes to ask for.
function View.RecipeName(recipe, wanted)
	local R = ns.Recipes
	local data = R and R.SpellData(recipe)
	local icon = R and R.IconOf(recipe, wanted) or nil
	if data and data.name then return data.name, icon, true end
	return L["RV_RECIPE_ID"]:format(recipe), icon, false
end

local function colourWord(colour) return L["LVL_COLOUR_" .. tostring(colour):upper()] end

-- The rows of the route's steps and the index of the current one (nil when the level is past the route's end).
function View.StepRows(route, rank)
	local out = {}
	if not route then return out end
	rank = rank or route.from
	local _, current = R().CurrentStep(route, rank)
	local wanted = {}
	for i, st in ipairs(route.steps) do
		local row = { index = i, from = st.from, to = st.to, recipe = st.recipe, train = st.train, cost = st.cost, step = st }
		if st.recipe then
			row.name, row.icon, row.resolved = View.RecipeName(st.recipe, wanted)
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
	if ns.Recipes then ns.Recipes.AskIcons(wanted) end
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
		}, { rowHeight = View.ROW_HEIGHT, pool = 7, maxPool = 20, emptyIcon = "trending_up", emptyText = L["LVL_OTHER_NONE"], memory = "levelling.other" })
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

local function stepColumns(slim)
	local function fixed(id, key, width, field, extra)
		local c = { width = width, sortable = false, text = function(r) return r[field] end }
		for k, v in pairs(extra or {}) do c[k] = v end
		return col(id, key, c)
	end
	local function colour(r) return r.colour and token(r.colour) or "text-2" end
	-- the current step keeps a mark while another one is open
	local range = fixed("range", "LVL_COL_SKILL", slim and 64 or 90, "range", { mono = true,
		token = function(r) return r.state == "current" and "accent-text" or "text-1" end })
	local recipe = col("recipe", "RV_COL_RECIPE", { flex = 2, sortable = false, value = function(r) return r.name end,
		render = function(cell, r, row)
			cell:SetText(escape(r.name))
			Theme.Text(cell, r.recipe and colour(r) or "text-1")
			placeAfterIcon(View.frame.steps, cell, row, 2)
		end })
	if slim then
		-- the source, the state and "estimated" are in the row's tooltip
		return { range, recipe,
			col("colour", "LVL_COL_COLOUR", { width = 72, sortable = false, token = colour,
				text = function(r) return r.colour and colourWord(r.colour) or "" end }),
			fixed("crafts", "LVL_COL_CRAFTS", 64, "craftsText", { mono = true, align = "RIGHT" }),
			fixed("cost", "LVL_COL_COST", 64, "costText", { align = "RIGHT" }),
		}
	end
	return { range, recipe,
		fixed("colour", "LVL_COL_COLOUR", 130, "colourText", { token = colour }),
		fixed("crafts", "LVL_COL_CRAFTS", 90, "craftsText", { mono = true, align = "RIGHT" }),
		fixed("cost", "LVL_COL_COST", 100, "costText", { align = "RIGHT" }),
		fixed("source", "LVL_COL_SOURCE", 150, "source", { token = function() return "text-2" end }),
		fixed("state", "LVL_COL_STATE", 80, "stateText", { token = function(r)
			return r.state == "current" and "accent-text" or "text-3"
		end }),
	}
end

local function materialColumns(slim)
	local S = function() return ns.ShoppingView end
	local columns = {
		col("item", "ORD_COL_ITEM", { flex = 2, value = function(r) return r.name end, render = function(cell, r, row)
			cell:SetText(escape(r.name))
			local info = ns.Compat.Item.Info(r.item)
			if ns.BankView and ns.BankView.PaintQuality then ns.BankView.PaintQuality(cell, info and info.quality)
			else Theme.Text(cell, "text-1") end
			placeAfterIcon(View.frame.mats, cell, row, 1)
		end }),
		col("bar", nil, { width = 120, render = function(cell) cell:SetText("") end }),
		col("count", "SHOP_COL_OWNED", { width = slim and 72 or 90, mono = true, align = "RIGHT",
			text = function(r) return S().CountText(r) end, value = function(r) return r.owned end }),
		col("missing", "SHOP_COL_MISSING", { width = slim and 96 or 150, text = function(r) return S().MissingText(r) end,
			value = function(r) return r.missing end, token = function(r) return r.missing > 0 and "err" or "ok" end }),
		col("bank", "SHOP_COL_BANK", { width = slim and 72 or 90, text = function(r) return S().BankText(r) end,
			value = function(r) return r.guildBank end, token = function(r)
				local old = r.guildBankAt and now() - r.guildBankAt > (ns.Provenance.DIM_DAYS.bank or 7) * 86400
				return old and "text-3" or "text-2"
			end }),
		col("price", "SHOP_COL_PRICE", { width = 100, align = "RIGHT", text = function(r) return S().PriceText(r) end,
			value = function(r) return r.price end, token = function(r)
				return (r.priceAge and r.priceAge > ns.Prices.STALE) and "text-3" or "text-2"
			end }),
	}
	if slim then   -- the bar and the price are in the row's tooltip
		table.remove(columns, 6)
		table.remove(columns, 2)
	end
	return columns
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
		local tip = d and View.StepTip(d, View.slim)
		if tip then Widgets.Tooltip.Show(self, tip, "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

-- The tooltip of a step: why it is estimated; in a slim table also what has no column. nil: nothing to say.
function View.StepTip(d, slim)
	local out = { escape(d.name) }
	local function add(text) if text and text ~= "" then out[#out + 1] = { text = text, token = "text-2" } end end
	if slim then
		add(d.colourText)
		add(d.source)
		add(d.stateText)
	end
	if d.step.estimated then out[#out + 1] = L["LVL_TIP_ESTIMATED"] end
	return #out > 1 and out or nil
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
	row.bar:SetShown(not View.slim)
	if View.slim then return end
	local pos = t.pos and t.pos[2]
	row.bar:ClearAllPoints()
	row.bar:SetPoint("LEFT", row, "LEFT", (pos and pos.x or 0) + 8, 0)
	row.bar:SetWidth(max((pos and pos.w or 120) - 16, 8))
	local f = r.need > 0 and min(r.owned, r.need) / r.need or 1
	row.bar:SetFraction(f)
	Theme.Fill(row.bar.fill, f >= 1 and "ok" or "accent")
end

-- Under 700 points the menu is a field in the first row of the card, or in the header's row (issue #755, step 4). Made the first
-- time a page is narrow.
local function pickOf(f)
	if not f.pick then
		f.pick = Widgets.ListPick(f.card, function(line) View:SetLine(line) end)
		f.pick:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
		f.pick:Follow(f.menu)
	end
	return f.pick
end

function View:Build(f)
	self.frame = f
	self.slim, self.compact, self.drawnSlim = false, false, false
	f.menu = Widgets.SideMenu(f, function(line) View:SetLine(line) end, { width = View.MENU_WIDTH, scroll = true })
	f.menu:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.menu:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.menu, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	f.body = CreateFrame("Frame", nil, f.card)
	local body = f.body
	f.title = Theme.NewText(body, "H1", "text-1")
	f.title:SetJustifyH("LEFT")
	if f.title.SetWordWrap then f.title:SetWordWrap(false) end
	f.private = Widgets.Text(body, "Small", "text-3", "LEFT")
	f.private:SetText(L["LVL_PRIVATE"])
	-- the criterion, the chips and, in the compact layout, the button that holds them
	f.criterion = Widgets.Segmented(body, { { id = "cheapest", text = L["LVL_CHEAPEST"] }, { id = "fewest", text = L["LVL_FEWEST"] } },
		function(id) if R():Options().criterion ~= id then R():SetOption("criterion", id) View:Refresh() end end)
	f.chips = {}
	for _, o in ipairs(OPTIONS) do
		local key = o[1]
		local c = Widgets.Chip(body, { text = L[o[2]], onClick = function() View:Toggle(key) end,
			onResize = function() View:Layout() end })
		Widgets.Tooltip.Attach(c, { L[o[2]], L[o[3]] }, "BOTTOM")
		c.key = key
		f.chips[#f.chips + 1] = c
		f[key] = c
	end
	f.options = Widgets.Button(body, { icon = ns.Assets.ActionIcon("LVL_OPTIONS"), text = L["LVL_OPTIONS"], style = "tonal",
		height = Widgets.HEIGHT.small, onClick = function() View:ShowOptions() end })
	Widgets.Tooltip.Attach(f.options, { L["LVL_OPTIONS"] }, "BOTTOM")
	-- the header
	f.name = Theme.NewText(body, "BodyMedium", "text-1")
	f.name:SetJustifyH("LEFT")
	if f.name.SetWordWrap then f.name:SetWordWrap(false) end
	f.bar = Widgets.ThinBar(body, { width = 200 })
	f.level = Widgets.Text(body, "Mono", "text-2", "LEFT")
	f.alt = Widgets.Text(body, "Small", "text-3", "RIGHT")
	f.alt:SetWordWrap(false)
	f.warnIcon = Widgets.Icon(body, "warning", 16, "warn", "ARTWORK")
	f.summary = Widgets.Text(body, "Small", "text-2", "LEFT")
	f.summary:SetWordWrap(false)
	f.notes = Widgets.Text(body, "Small", "warn", "LEFT")
	f.notes:SetWordWrap(false)
	f.notesHit = CreateFrame("Frame", nil, body)
	f.notesHit:SetAllPoints(f.notes)
	f.notesHit:EnableMouse(true)
	Widgets.Tooltip.Attach(f.notesHit, function() return View:NotesTip() end, "BOTTOM")
	f.message = Widgets.Text(body, "Body", "text-3", "LEFT")
	-- the parts of the skills without a route (M17.6)
	if ns.GatheringView then
		f.gather = ns.GatheringView.New(body)
		f.gather:Hide()
	end
	-- the steps
	f.steps = Widgets.DataTable(body, stepColumns(false), { rowHeight = View.ROW_HEIGHT, pool = 6, maxPool = 40,
		emptyIcon = "trending_up", emptyText = L["LVL_NO_STEPS"], rowSetup = stepSetup, rowUpdate = stepUpdate,
		isSelected = function(d) return d.index == View.openIndex end,
		onRowClick = function(d) View:Select(d.index) end })
	-- the open step
	f.stepTitle = Widgets.Text(body, "BodyMedium", "text-1", "LEFT")
	f.stepTitle:SetWordWrap(false)
	f.add = Widgets.Button(body, { icon = ns.Assets.ActionIcon("LVL_ADD_STEP"), text = L["LVL_ADD_STEP"], style = "tonal", dense = true,
		onClick = function() View:AddStep() end })
	Widgets.Tooltip.Attach(f.add, { L["LVL_ADD_STEP"], L["LVL_ADD_TIP"] }, "TOP")
	f.other = Widgets.Button(body, { text = L["LVL_OTHER"]:format(0), style = "text", dense = true,
		onClick = function() View:ShowOther() end })
	f.mats = Widgets.DataTable(body, materialColumns(false), { rowHeight = View.ROW_HEIGHT, pool = View.MATS_MAX, maxPool = 20,
		emptyIcon = "trending_up", emptyText = L["LVL_NO_MATERIALS"], rowSetup = materialSetup, rowUpdate = materialUpdate, memory = "levelling.materials" })
	-- the footer
	f.addAll = Widgets.Button(body, { icon = ns.Assets.ActionIcon("LVL_ADD_ROUTE"), text = L["LVL_ADD_ROUTE"], style = "tonal", dense = true,
		onClick = function() View:AddRoute() end })
	Widgets.Tooltip.Attach(f.addAll, { L["LVL_ADD_ROUTE"], L["LVL_ADD_TIP"] }, "TOP")
	f.status = Widgets.Text(body, "Small", "text-3", "LEFT")
	f.status:SetWordWrap(false)
	f:HookScript("OnSizeChanged", function() View:Resized() end)
	f:HookScript("OnHide", closeOptions)
end

-- The warnings under the mouse; in the compact layout the whole summary too, and what has no room there.
function View:NotesTip()
	local out = {}
	if not self.compact then return self.warnings or out end
	local f = self.frame
	local summary = f.summary:GetText()
	if summary and summary ~= "" then out[#out + 1] = summary end
	for _, w in ipairs(self.warnings or {}) do out[#out + 1] = { text = w, token = "warn" } end
	local alts = f.alt:GetText()
	if alts and alts ~= "" then out[#out + 1] = { text = alts, token = "text-3" } end
	out[#out + 1] = { text = L["LVL_PRIVATE"], token = "text-3" }
	return out
end

local function pageSize(f)
	local width = (f:GetWidth() or 0) > 100 and f:GetWidth() or 900
	local height = (f:GetHeight() or 0) > 100 and f:GetHeight() or 600
	return width, height
end

-- The width of the card's inside, its height before the padding, from the page's size. A narrow page has no menu at its left;
-- its field takes a row at the top of the card, unless the layout is compact: then the field is in the header's row.
local function cardSize(narrow, compact, side)
	local width, height = pageSize(View.frame)
	if side then return width, height end   -- the professions are in the menu of pages (#879): the card has the whole page
	if narrow then return width, height - (compact and 0 or Widgets.PICK_ROW) end
	return width - View.MENU_WIDTH - View.MENU_GAP, height
end

function View:Shape()
	local width = pageSize(self.frame)
	local content = ns.Shell and ns.Shell.content
	local side = ns.Shell ~= nil and ns.Shell.MenuAtSide() or false
	local narrow = ((content ~= nil and content.mode == "tab") or width < View.NARROW_WIDTH) and not side
	local cw, ch = cardSize(narrow, false, side)   -- with the row of the field: a page too low for that and the rest is compact
	local slim = cw - 2 * View.CARD_PAD < View.SLIM_WIDTH
	local compact = slim or ch - 2 * View.CARD_PAD < View.COMPACT_HEIGHT
	return narrow, slim, compact, side
end

-- Gives the menu, the tables and the buttons the shape of the page's size.
function View:ApplyShape()
	local f = self.frame
	local narrow, slim, compact, side = self:Shape()
	self.narrow, self.slim, self.compact, self.side = narrow, slim, compact, side
	f.menu:SetShown(not narrow and not side)
	if narrow then pickOf(f):Show() elseif f.pick then f.pick:Hide() end
	local bare = narrow or side
	if f.cardNarrow ~= bare then   -- the card's left edge moves only when the form changes
		f.cardNarrow = bare
		f.card:ClearAllPoints()
		f.card:SetPoint("TOPLEFT", bare and f or f.menu, bare and "TOPLEFT" or "TOPRIGHT", bare and 0 or View.MENU_GAP, 0)
		f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	end
	if slim ~= self.drawnSlim then
		self.drawnSlim = slim
		f.steps:SetColumns(stepColumns(slim))
		f.mats:SetColumns(materialColumns(slim))
	end
	local row = compact and View.COMPACT.row or View.ROW_HEIGHT
	f.steps:SetMetrics(row, compact and View.COMPACT.head or 32)
	f.mats:SetMetrics(row, compact and View.COMPACT.head or 32)
	f.add:SetLabel(L[slim and "LVL_ADD_STEP_SHORT" or "LVL_ADD_STEP"])
	f.addAll:SetLabel(L[slim and "LVL_ADD_ROUTE_SHORT" or "LVL_ADD_ROUTE"])
	local height = compact and Widgets.HEIGHT.small or Widgets.HEIGHT.dense
	f.add:SetHeight(height)
	f.addAll:SetHeight(height)
	f.other:SetHeight(height)
	if not compact then closeOptions() end
end

-- Another size: another shape asks for a new drawing, else the places are enough.
function View:Resized()
	local f = self.frame
	if not f then return end
	local narrow, slim, compact = self:Shape()
	if (narrow ~= self.narrow or slim ~= self.slim or compact ~= self.compact) and f:IsVisible() then self:Refresh()
	else self:Layout() end
end

local function put(region, point, to, relative, x, y)
	region:ClearAllPoints()
	region:SetPoint(point, to, relative, x, y)
end

-- The compact header: the name, the level and a short bar at the left, Options and the criterion at the right. Options
-- keeps only its icon, and the bar goes, when there is no room.
local function compactHeader(f, width)
	local body, craft = f.body, f.criterion:IsShown()
	local name = f.name:GetStringWidth() or 0
	local level = f.level:GetStringWidth() or 0
	local right = 0
	if craft then
		right = (f.criterion:GetWidth() or 0) + 8
		local labelled = f.options:LabelledWidth()
		local icon = width - right - labelled - 16 < name + level + 8
		f.options:SetIconOnly(icon)
		right = right + (icon and Widgets.HEIGHT.small or labelled) + 8
		put(f.options, "TOPRIGHT", body, "TOPRIGHT", 0, 0)
		put(f.criterion, "RIGHT", f.options, "LEFT", -8, 0)
	end
	local room = width - right - 4
	if View.narrow then   -- the field is the profession's name and level: it takes their place in the header
		local pick = pickOf(f)
		put(pick, "LEFT", body, "TOPLEFT", 0, -16)
		pick:SetWidth(max(min(Widgets.PICK_WIDTH, room), 120))
		f.bar:Hide()
		return
	end
	f.name:SetWidth(max(min(name + 1, room - level - 8), 1))
	put(f.name, "LEFT", body, "TOPLEFT", 4, -16)
	put(f.level, "LEFT", f.name, "RIGHT", 8, 0)
	local bar = min(room - name - level - 24, 120)
	f.bar:SetShown(bar >= 32)
	f.bar:SetWidth(max(bar, 32))
	put(f.bar, "LEFT", f.level, "RIGHT", 8, 0)
end

-- Places the card's content. Wide and tall: title, chips (they may take two lines), level, summary and warnings, then
-- the materials as many rows as they have (up to MATS_MAX) and the steps the rest. Compact: one header row and one
-- line of summary, and both buttons at the bottom.
function View:Layout()
	local f = self.frame
	if not f then return end
	local compact, C, body = self.compact, View.COMPACT, f.body
	local pad = compact and C.pad or View.CARD_PAD
	local cw, ch = cardSize(self.narrow, compact, self.side)
	local width, height = cw - 2 * pad, ch - 2 * pad
	local rowTop = self.narrow and not compact and Widgets.PICK_ROW or 0
	put(body, "TOPLEFT", f.card, "TOPLEFT", pad, -pad - rowTop)
	body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -pad, pad)
	-- two corners at the same height: a "RIGHT" point of the card would stretch a text down to its middle
	local function line(region, at, left)
		put(region, "TOPLEFT", body, "TOPLEFT", left or 4, -at)
		region:SetPoint("TOPRIGHT", body, "TOPRIGHT", -4, -at)
	end
	if self.narrow and not compact then put(pickOf(f), "TOPLEFT", f.card, "TOPLEFT", pad, -pad) end
	f.title:SetShown(not compact)
	f.private:SetShown(not compact)
	f.name:SetShown(compact and not self.narrow)   -- in a narrow compact header the field says the name and the level
	f.level:SetShown(not (compact and self.narrow))
	f.alt:SetShown(not compact)
	local top, gatherTop
	if compact then
		compactHeader(f, width)
		line(f.summary, 36, f.warnIcon:IsShown() and 24 or 4)
		put(f.warnIcon, "TOPLEFT", body, "TOPLEFT", 4, -35)
		f.notesHit:ClearAllPoints()
		f.notesHit:SetAllPoints(f.summary)
		line(f.message, 48)
		top, gatherTop = C.top, 36
	else
		f.bar:SetShown(true)
		f.bar:SetWidth(200)
		put(f.title, "TOPLEFT", body, "TOPLEFT", 4, -2)
		put(f.criterion, "TOPRIGHT", body, "TOPRIGHT", 0, 0)
		f.title:SetPoint("RIGHT", f.criterion, "LEFT", -12, 0)
		put(f.private, "TOPLEFT", body, "TOPLEFT", 4, -30)
		local shown = {}
		for _, c in ipairs(f.chips) do if c:IsShown() then shown[#shown + 1] = c end end
		local y = View.CHIPS_TOP   -- a skill without a route has no chips: its header moves up
		if #shown > 0 then y = y + Widgets.Flow(body, shown, width, 32, 8, 0, View.CHIPS_TOP) + 12 end
		put(f.level, "TOPLEFT", body, "TOPLEFT", 4, -y)
		put(f.bar, "LEFT", f.level, "RIGHT", 16, 0)
		put(f.alt, "TOPRIGHT", body, "TOPRIGHT", -4, -y)
		line(f.summary, y + 24)
		line(f.notes, y + 44)
		f.notesHit:ClearAllPoints()
		f.notesHit:SetAllPoints(f.notes)
		line(f.message, y + 76)
		top, gatherTop = y + 68, y + 28
	end
	if f.gather then
		put(f.gather, "TOPLEFT", body, "TOPLEFT", 0, -gatherTop)
		f.gather:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, compact and C.gather or View.GATHER_FOOTER)
	end
	local rowH = compact and C.row or View.ROW_HEIGHT
	local head = (compact and C.head or 32) + 2
	local detailHead = compact and C.detail or View.DETAIL_HEAD
	local footer = compact and C.footer or View.FOOTER
	local rows = max(2, min(self.materialCount or 4, View.MATS_MAX))
	local room = height - top - detailHead - footer
	local stepsMin = head + View.STEPS_MIN * rowH
	local matsH = min(head + rows * rowH, max(room - stepsMin, head + 2 * rowH))
	local least = head + rowH
	if room - matsH < least then matsH = max(least, room - least) end   -- lower still: one row each at the least
	local stepsH = max(room - matsH, least)
	put(f.steps, "TOPLEFT", body, "TOPLEFT", 0, -top)
	f.steps:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -top)
	f.steps:SetHeight(stepsH)
	local detail = top + stepsH + 4
	put(f.addAll, "BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, compact and 0 or 8)
	f.stepTitle:ClearAllPoints()
	if compact then
		put(f.add, "RIGHT", f.addAll, "LEFT", -8, 0)
		put(f.other, "RIGHT", body, "TOPRIGHT", 0, -(detail + 12))
		f.stepTitle:SetPoint("LEFT", body, "TOPLEFT", 4, -(detail + 12))
		f.stepTitle:SetPoint("RIGHT", f.other:IsShown() and f.other or body, f.other:IsShown() and "LEFT" or "TOPRIGHT",
			-8, f.other:IsShown() and 0 or -(detail + 12))
	else
		put(f.add, "TOPRIGHT", body, "TOPRIGHT", 0, -detail)
		put(f.other, "RIGHT", f.add, "LEFT", -8, 0)
		f.stepTitle:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -(detail + 8))
		f.stepTitle:SetPoint("RIGHT", f.other, "LEFT", -12, 0)
	end
	put(f.mats, "TOPLEFT", body, "TOPLEFT", 0, -(detail + detailHead - 4))
	f.mats:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, footer)
	f.status:ClearAllPoints()
	local craft = f.steps:IsShown()
	f.status:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, compact and (craft and 10 or 4) or 16)
	if craft then
		f.status:SetPoint("RIGHT", compact and f.add:IsShown() and f.add or f.addAll, "LEFT", -12, 0)
	else
		f.status:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -4, compact and 4 or 16)
	end
end

local ROUTE_PARTS = { "summary", "notes", "notesHit", "warnIcon", "steps", "stepTitle", "add", "other", "mats", "addAll" }

local function showRoute(f, on)
	for _, key in ipairs(ROUTE_PARTS) do f[key]:SetShown(on) end
	f.notes:SetShown(on and not View.compact)
	f.warnIcon:SetShown(on and View.compact and #(View.warnings or {}) > 0)
	f.message:SetShown(not on)
	if f.gather then f.gather:Hide() end
end

local function drawHeader(f, line, skill)
	local name = escape(View.ProfessionName(line))
	f.name:SetText(name)
	f.title:SetText(L["LVL_TITLE_OF"]:format(name))
	if skill then
		f.bar:SetFraction(skill.maxRank > 0 and skill.rank / skill.maxRank or 0)
		if View.slim then
			f.level:SetText(L["LVL_MENU_LEVEL"]:format(skill.rank, skill.maxRank))
		elseif skill.kind == "forever" then   -- no Apprentice ... Artisan: the numbers only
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
	self:ApplyShape()
	f.menu:SetItems(self:Choices(), line)
	if f.pick then f.pick:Follow(f.menu) end
	if ns.Shell then ns.Shell:SectionsChanged("levelling") end   -- the lines in the menu of pages (#879)
	f.criterion:Select(opts.criterion)
	for _, c in ipairs(f.chips) do
		c:SetSelected(opts[c.key])
		c:SetShown(not self.compact and self:OptionShown(c.key))
	end
	local craft = kind == "craft"
	f.criterion:SetShown(craft)
	f.options:SetShown(craft and self.compact)
	if not craft then closeOptions() end
	drawHeader(f, line, skill)
	if not craft then
		self.rows, self.openIndex, self.materialCount = {}, nil, nil
		showRoute(f, false)
		local model = ns.GatheringView and ns.GatheringView.Model(line)
		f.message:SetShown(false)
		Widgets.Say(f.status, L["GATH_HINT"], "text-3")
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
	View.warnings = View.Warnings(route)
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
	-- the compact footer has no room for the hint
	local hint = route.stale and L["LVL_UPDATING"] or (not self.compact and L["LVL_HINT"] or "")
	Widgets.Say(f.status, View.status or hint, View.status and View.statusToken or "text-3")
	self:Layout()   -- the step's buttons are known now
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
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
			break
		end
	until not self.again or passes >= 3
	self.drawing = false
end

if ns.Shell then
	ns.Shell:RegisterView("levelling", { label = L["LVL_TITLE"], order = 26, dest = "professions",
		visible = function() return View.Enabled() end,
		sections = function() return View:Choices(), View:Line() end,
		showSection = function(id) return View:SetLine(tonumber(id) or id) end,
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
