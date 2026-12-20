-- GlobalSearchView: the "Search all" button and the panel it opens over the page (issue #486; SPEC-04 §9). Lua 5.1.
-- The button is in the title bar of the standalone window and, in the guild window, at the end of the row of tabs. The
-- panel covers the row and the body (the rail stays): one field, and the results of Data/GlobalSearch.lua grouped by
-- kind. A click on a result opens its page on that row; Enter opens the first one; Esc, the cross, a page of the rail
-- and a second click on the button close it. The search runs View.DEBOUNCE seconds after the last key.
--   View.Button(parent)        the labelled button (the title bar)
--   View.IconButton(parent)    the icon alone (the row of tabs)
--   View:Open(text?), :Close(), :Toggle(), :IsShown(), :Run(), :Enter(), :OpenRow(row), .result, .rows
-- Not verified in the real client: the widths and the look.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.GlobalSearchView, ns.modules = View, ns.modules or {}
ns.modules.GlobalSearchView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring = type, ipairs, tostring

View.NAME = "AzerothAccordSearch"
View.DEBOUNCE = 0.2        -- seconds after the last key before the search runs
View.REFRESH = 0.5         -- seconds after new data (a name the client loaded) before it runs again
View.ROW_HEIGHT = 32
View.TOP = 8
View.FIELD_WIDTH = 420

View.text, View.seq = "", 0

local function S() return ns.GlobalSearch end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end
local function actionIcon() return ns.Assets.ActionIcon("GSK_BUTTON") end

local TITLES = { pages = "GSK_PAGES", members = "GSK_MEMBERS", recipes = "GSK_RECIPES", bank = "GSK_BANK",
	orders = "GSK_ORDERS", wishlist = "GSK_WISHLIST" }

---------------------------------------------------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------------------------------------------------
local function tip(b)
	if Widgets.Tooltip then Widgets.Tooltip.Attach(b, { L["GSK_TITLE"], L["GSK_TIP"] }, "BOTTOM") end
	return b
end

function View.Button(parent)
	return tip(Widgets.Button(parent, { icon = actionIcon(), text = L["GSK_BUTTON"], style = "text", dense = true,
		onClick = function() View:Toggle() end }))
end

function View.IconButton(parent)
	return tip(Widgets.IconButton(parent, { icon = actionIcon(), dense = true, onClick = function() View:Toggle() end }))
end

---------------------------------------------------------------------------------------------------------------------
-- Opening a result
---------------------------------------------------------------------------------------------------------------------
local open = {}

function open.pages(row)
	return ns.Shell:OpenView(row.key)
end

-- The Roster with the member's row in sight and the card open (an alt outside the guild: the card of one that is in).
function open.members(row)
	if not ns.Shell:OpenView("roster") then return false end
	if ns.RosterView and ns.RosterView.Focus then ns.RosterView:Focus(row.guid) end
	if ns.MemberCard then ns.MemberCard:ShowGUID(row.guid) end
	return true
end

-- "Who can craft" with the recipe's name: it comes first.
function open.recipes(row)
	return ns.RecipeView ~= nil and ns.RecipeView:OpenCraft(row.name)
end

function open.bank(row)
	if not ns.Shell:OpenView("bank") then return false end
	if ns.BankView then
		ns.BankView:SetMode("requests")
		ns.Shell:SetSearchText("bank", row.name)
		ns.BankView:SetSearch(row.name)
	end
	return true
end

function open.orders(row)
	if not ns.OrdersView then return false end
	ns.Shell:SetSearchText("orders", "")
	return ns.OrdersView:Open(row.id)
end

function open.wishlist(row)
	if not (ns.MarketView and ns.MarketView:Open("wishlist")) then return false end
	ns.Shell:SetSearchText("market", row.name)
	ns.MarketView:SetSearch(row.name)
	return true
end

function View:OpenRow(row)
	local opener = type(row) == "table" and open[row.kind]
	if not (opener and not row.head and not row.more and ns.Shell) then return false end
	self:Close()
	return opener(row) and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------------------------------------------------
-- The flat list of the table: a title per group, its rows, and "+N more".
function View.Rows(result)
	local rows = {}
	for _, g in ipairs(result and result.groups or {}) do
		rows[#rows + 1] = { head = true, kind = g.kind, total = g.total }
		for _, r in ipairs(g.rows) do rows[#rows + 1] = r end
		if g.more > 0 then rows[#rows + 1] = { more = g.more, kind = g.kind } end
	end
	return rows
end

function View.NameText(row)
	if row.head then return ("%s (%d)"):format(L[TITLES[row.kind]], row.total) end
	if row.more then return L["GSK_MORE"]:format(row.more) end
	if row.icon then return ("|T%s:16:16:0:0|t %s"):format(tostring(row.icon), escape(row.name)) end
	return escape(row.name)
end

-- The info of a row is already safe: the names in it are escaped where it is made.
function View.InfoText(row)
	if row.head or row.more then return "" end
	return row.info or ""
end

local function renderName(cell, row)
	cell:SetText(View.NameText(row))
	if row.head then Theme.Text(cell, "accent-text")
	elseif row.more then Theme.Text(cell, "text-3")
	else
		Theme.Text(cell, "text-1")
		if row.kind == "members" and row.classFile then Widgets.PaintName(cell, row.classFile) end
	end
end

local function renderInfo(cell, row)
	cell:SetText(View.InfoText(row))
	Theme.Text(cell, "text-2")
end

---------------------------------------------------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------------------------------------------------
local function build(content)
	local f = CreateFrame("Frame", View.NAME, content)
	f:Hide()
	f:EnableMouse(true)   -- clicks and the wheel stay here: the page under it does not answer
	if f.EnableMouseWheel then f:EnableMouseWheel(true) end
	f:SetScript("OnMouseWheel", function() end)
	f.fill = f:CreateTexture(nil, "BACKGROUND")
	Theme.Fill(f.fill, "bg")
	f.fill:SetAllPoints(f)
	f.title = Theme.NewText(f, "TitleLarge", "text-1")
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOP - 6)
	f.title:SetText(L["GSK_TITLE"])
	f.close = Widgets.IconButton(f, { icon = "cross", dense = true, tooltip = L["WINDOW_CLOSE"],
		onClick = function() View:Close() end })
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -View.TOP)
	f.field = Widgets.EditBox(f, { width = View.FIELD_WIDTH, dense = true, search = true, placeholder = L["GSK_PLACEHOLDER"],
		clearLabel = L["SEARCH_CLEAR"], maxLetters = 80, onChange = function(text) View:Typed(text) end,
		onEnter = function() View:Enter() end })
	f.field:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -56)
	f.field:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.field.edit:SetScript("OnEscapePressed", function() View:Close() end)
	f.note = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.note:SetPoint("TOPLEFT", f.field, "BOTTOMLEFT", 4, -6)
	f.note:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.note:SetWordWrap(false)
	f.table = Widgets.DataTable(f, {
		{ id = "name", title = "", flex = 1.6, sortable = false, text = View.NameText, render = renderName },
		{ id = "info", title = "", flex = 1.4, sortable = false, text = View.InfoText, render = renderInfo },
	}, { rowHeight = View.ROW_HEIGHT, headerHeight = 1, pool = 12, maxPool = 60, emptyIcon = "search",
		onRowClick = function(row) View:OpenRow(row) end,
		member = function(row) return row.kind == "members" and not row.head and not row.more and row.guid or nil end })
	f.table.head:Hide()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -116)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f:SetScript("OnHide", function() View.seq = View.seq + 1 View.waiting = nil end)
	Widgets.CloseOnEscape(View.NAME)
	return f
end

function View:Frame()
	local content = ns.Shell:Content()
	if not self.frame then self.frame = build(content) end
	return self.frame
end

function View:IsShown() return self.frame ~= nil and self.frame:IsShown() end

function View:Open(text)
	local Shell = ns.Shell
	if not (S() and Shell) then return false end
	if not Shell:IsShown() then
		if not (ns.Role and ns.Role:InGuild()) and not Shell.Guildless() then return false end
		if ns.Window then ns.Window:Open() end
	end
	local content = Shell:Content()
	Shell:CloseMenu()   -- the menu of pages open over a narrow page
	local f = self:Frame()
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", content.bar, "TOPLEFT", 0, 0)
	f:SetPoint("BOTTOMRIGHT", content.card:IsShown() and content.card or content.body, "BOTTOMRIGHT", 0, 0)   -- the card of the page, when it has one
	f:SetFrameLevel((content:GetFrameLevel() or 1) + 80)   -- over every page and its own controls
	S():Invalidate()
	f:Show()
	Widgets.HoldEscape(f, View.NAME)   -- the first Esc closes the panel, not the window
	if text ~= nil then self.text = tostring(text) end
	f.field:SetText(self.text)
	f.field:SetFocus()
	self.seq = self.seq + 1
	self:Run()
	return true
end

function View:Close()
	if self.frame and self.frame:IsShown() then self.frame:Hide() end
end

function View:Toggle()
	if self:IsShown() then self:Close() return false end
	return self:Open()
end

-- A key: the search waits for the last one.
function View:Typed(text)
	text = type(text) == "string" and text or ""
	if text == self.text then return end
	self.text = text
	self.seq = self.seq + 1
	local seq = self.seq
	local function fire()
		if seq == View.seq then View:Run() end
	end
	if not ns.Compat.After(View.DEBOUNCE, fire) then fire() end
end

-- Searches and draws. `keep` holds the place in the list (new data under the same text).
function View:Run(keep)
	local f = self.frame
	if not (f and f:IsShown()) then return false end
	self.ran = self.text
	local result = S():Search(self.text)
	self.result, self.rows = result, View.Rows(result)
	local empty = ""
	if result.status == "short" then empty = L["GSK_HINT"]
	elseif result.status == "none" then empty = L["GSK_NONE"]:format(escape(self.text)) end
	f.table:SetEmptyText(empty)
	if not keep then f.table.offset = 0 end
	f.table:SetData(self.rows, keep)
	f.note:SetText(result.combat and L["GSK_COMBAT"] or "")
	return true
end

-- Enter opens the first result of what is typed, also before the wait is over.
function View:Enter()
	if self.ran ~= self.text then
		self.seq = self.seq + 1
		self:Run()
	end
	for _, row in ipairs(self.rows or {}) do
		if not row.head and not row.more then return self:OpenRow(row) end
	end
	return false
end

-- New data while the panel is open: one search after the burst.
function View:Changed()
	if self.waiting or not self:IsShown() then return end
	self.waiting = true
	local function fire()
		View.waiting = nil
		View:Run(true)
	end
	if not ns.Compat.After(View.REFRESH, fire) then fire() end
end

if ns.addon then
	ns.addon.GlobalSearchView = View
	ns.EmbedEvents(View)
	-- names the client loads later, and the end of a fight
	pcall(View.RegisterEvent, View, "GET_ITEM_INFO_RECEIVED", function()
		if View:IsShown() and View.result and View.result.pending > 0 then
			S():Invalidate("bank")
			S():Invalidate("wishlist")
			View:Changed()
		end
	end)
	pcall(View.RegisterEvent, View, "PLAYER_REGEN_ENABLED", function()
		if View:IsShown() and View.result and View.result.combat then View:Changed() end
	end)
	if ns.Bus then
		ns.Bus:On("RECIPE_NAMES_UPDATED", function() View:Changed() end)
		ns.Bus:On("RECIPES_UPDATED", function() View:Changed() end)
		ns.Bus:On("ROLE_CHANGED", function() View:Changed() end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.text, View.result, View.rows = "", nil, nil
			View:Close()
		end)
	end
end
