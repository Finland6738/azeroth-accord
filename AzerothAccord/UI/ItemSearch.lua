-- ItemSearchView: "Search", the second page of the Personal destination (M19.3; SPEC-23 §2.2; ui-style §9.9, §9.11).
-- Lua 5.1. The search box of the bar looks for an item by name (any part, any case), id or link in the bags, banks and
-- mail of every character of this WoW account and in the guild bank snapshot (M5); one row per item: Item, Total (the
-- characters and the account bank), Where (each character with its places), Guild bank. Every column sorts. The tooltip
-- of a row is the one the game's item tooltips get (Data/ItemSearch.lua TipLines). Everything here stays on this
-- computer (SPEC-23 PER-01).
--   View.ItemText(row), .TotalText, .WhereText, .GuildText, .SummaryText(result)
--   View:SetSearch(text), :Rows(), :Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ItemSearchView, ns.modules = View, ns.modules or {}
ns.modules.ItemSearchView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, concat = type, ipairs, tostring, table.concat

View.ROW_HEIGHT = 32
View.TOOLBAR_HEIGHT = 36
View.WHERE_MAX = 3         -- characters named in the Where cell; the rest are "+N"
View.RETRY = 1             -- seconds before a search runs again while item names are loading
View.RETRY_MAX = 5         -- times a search runs again for the same text: an item the client never loads (an item
                           -- gone from the game, still in an alt's saved inventory) stops it (PER-04)

View.search = ""
View.result = nil

local function S() return ns.ItemSearch end
local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
function View.ItemText(row)
	local name = escape(row.name or "?")
	if row.icon then return ("|T%s:16:16:0:0|t %s"):format(tostring(row.icon), name) end
	return name
end

function View.TotalText(row) return tostring(row.n or 0) end

-- "Aria 12 · Grom 3 · +2": the characters by count, the account bank last.
function View.WhereText(row)
	local out = {}
	for i, c in ipairs(row.chars or {}) do
		if i > View.WHERE_MAX then
			out[#out + 1] = L["ISRCH_MORE_SHORT"]:format(#row.chars - View.WHERE_MAX)
			break
		end
		out[#out + 1] = ("%s %d"):format(escape(c.name or "?"), c.n)
	end
	if (row.account or 0) > 0 then out[#out + 1] = ("%s %d"):format(L["ISRCH_ACCOUNT_BANK"], row.account) end
	if #out == 0 then return L["ISRCH_NONE"] end
	return concat(out, " · ")
end

function View.GuildText(row)
	if row.guild == nil then return "" end
	if row.guild == 0 then return L["ISRCH_NONE"] end
	return tostring(row.guild)
end

function View.SummaryText(result)
	if not result or result.empty then return L["ISRCH_HINT"] end
	local text = L["ISRCH_FOUND"]:format(#result.rows)
	if (result.more or 0) > 0 then text = text .. " · " .. L["ISRCH_MORE"]:format(result.more) end
	if (result.loading or 0) > 0 then text = text .. " · " .. L["ISRCH_LOADING"]:format(result.loading) end
	return text
end

-- The tooltip of a row: the item, then the lines the game's tooltip gets.
function View.TipLines(row)
	local out = { escape(row.name or "?") }
	for _, line in ipairs(S():TipLines(row.item)) do
		local text = line.right and (escape(line.left) .. ": " .. line.right) or line.left
		out[#out + 1] = { text = text, token = line.kind == "shopping" and "warn" or "text-2" }
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

function View:Changed()
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

function View:SetSearch(text)
	text = type(text) == "string" and text or ""
	if text == self.search then return end
	self.search = text
	self.tries = 0
	self:Redraw()
end

function View:Rows()
	self.result = S() and S():Search(self.search) or { rows = {}, empty = true }
	return self.result.rows
end

function View:Open()
	if not (S() and S().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("search") and true or false
	self:Redraw()
	return shown
end

-- While the client loads item names a search runs again after View.RETRY seconds (GET_ITEM_INFO_RECEIVED comes per
-- item), at most View.RETRY_MAX times for one text (PER-04).
local function retry()
	if View.retrying or (View.tries or 0) >= View.RETRY_MAX then return end
	View.tries = (View.tries or 0) + 1
	View.retrying = true
	local function fire()
		View.retrying = false
		View:Changed()
	end
	if not ns.Compat.After(View.RETRY, fire) then View.retrying = false end
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		return opts
	end
	return {
		col("item", "ISRCH_COL_ITEM", { flex = 1.4, text = View.ItemText, value = function(r) return r.name end,
			token = function() return "text-1" end }),
		col("total", "ISRCH_COL_TOTAL", { width = 64, align = "RIGHT", mono = true, text = View.TotalText,
			value = function(r) return r.n end, token = function() return "text-1" end }),
		col("where", "ISRCH_COL_WHERE", { flex = 1.6, text = View.WhereText,
			value = function(r) return #(r.chars or {}) end, token = function() return "text-2" end }),
		col("guild", "ISRCH_COL_GUILD", { width = 96, align = "RIGHT", mono = true, text = View.GuildText,
			value = function(r) return r.guild end, token = function() return "text-2" end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

function View.build(f)
	View.frame = f
	f.summary = Widgets.Text(f, "Body", "text-2", "LEFT")
	f.summary:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -10)
	f.summary:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.summary:SetWordWrap(false)
	f.table = Widgets.DataTable(f, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		memory = "personal.search", sort = { id = "item" }, rowSetup = setupRow })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR_HEIGHT)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("search"))
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -View.TOOLBAR_HEIGHT - 48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", f, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", f, "RIGHT", -24, 0)
end

function View.refresh(f)
	local list = View:Rows()
	local result = View.result
	say(f.summary, View.SummaryText(result), "text-2")
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[result.empty and "ISRCH_EMPTY" or "ISRCH_NO_MATCH"]) end
	f.table:SetData(list, true)
	if (result.loading or 0) > 0 then retry() else View.tries = 0 end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("search", { label = L["VIEW_ISRCH"], order = 76, dest = "personal", search = true, guildless = true,
		visible = function() return S() ~= nil and S().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			View.refresh(f)
		end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.ItemSearchView = View
	if ns.Bus then
		for _, event in ipairs({ "INVENTORY_CHANGED", "CHARACTERS_CHANGED", "SHOPPING_CHANGED" }) do
			ns.Bus:On(event, function() View:Changed() end)
		end
		ns.Bus:On("STORE_CHANGED", function(set) if set == "bank" then View:Changed() end end)
	end
end
