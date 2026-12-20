-- AccountLinks: the "Account links" page of the Officers tab (#520, review I-25; SPEC-05 §7). Lua 5.1.
-- A read-only list of the account links worth checking (UI/AccountLinksModel.lua): two account keys in one group, characters
-- joined only by the same BattleTag, links that one side does not confirm. Only an officer sees it (the page has no row for a
-- member). Nothing here changes how characters are joined or sends anything; a click on a row opens the member card of its
-- first character (the table's own `member`), and the row's tooltip says the whole fact.
--   View:Open()      the Officers tab on this page
--   View.Columns()   the columns of the table
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.AccountLinksView, ns.modules = View, ns.modules or {}
ns.modules.AccountLinksView = View

local L, Widgets = ns.L, ns.Widgets
local ipairs = ipairs

View.PAGE_ID = "accounts"
View.INFO_HEIGHT = 40
View.filter = { kind = "all" }
View.rows = {}

local function Model() return ns.AccountLinksModel end

function View.Columns()
	local M = Model()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		opts.text = function(r) return M.Text(r, id) end
		return opts
	end
	return {
		col("kind", "AL_COL_KIND", { width = 170, value = function(r) return M.ORDER[r.kind] end }),
		col("chars", "AL_COL_CHARS", { flex = 2, person = false, minWidth = 160, value = function(r) return r.names and r.names[1] or "" end }),
		col("fact", "AL_COL_FACT", { flex = 4, sortable = false }),
	}
end

local function build(f, officers)
	f.info = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.info:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
	f.info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.info:SetWordWrap(true)
	f.info:SetJustifyV("TOP")
	f.info:SetText(L["AL_HINT"])
	f.kinds = Widgets.ChipRow(f, function(id) View.filter.kind = id officers:Redraw() end)
	f.kinds:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.INFO_HEIGHT)
	f.kinds:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.table = Widgets.DataTable(f, View.Columns(), { emptyIcon = "link", emptyText = L["AL_EMPTY"], memory = "officers.accounts",
		sort = { id = "kind", desc = false }, rowHeight = 44,
		member = function(r) return r.guids end,
		rowTip = function(r) return Model().Tip(r) end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.INFO_HEIGHT - 40)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 2)
end

local function refresh(f, officers)
	local M = Model()
	local items = { { id = "all", text = L["AL_FILTER_ALL"] } }
	for _, id in ipairs(M.KINDS) do items[#items + 1] = { id = id, text = L[M.KIND_KEYS[id]] } end
	f.kinds:SetItems(items, View.filter.kind)
	local rows = M.Rows({ kind = View.filter.kind, search = officers.search or "" })
	View.rows = rows
	f.table:SetEmptyText(L[(View.filter.kind ~= "all" or (officers.search or "") ~= "") and "AL_EMPTY_FILTER" or "AL_EMPTY"])
	f.table:SetData(rows, true)
	f.count:SetText(L["AL_COUNT"]:format(#rows))
end

function View.Visible() return Model() ~= nil and Model().Allowed() == true end

function View:Open()
	local O = ns.OfficersView
	if not (O and View.Visible()) then return false end
	return O:OpenPage(View.PAGE_ID)
end

if ns.OfficersView then
	ns.OfficersView.AddPage(View.PAGE_ID, { label = L["OFF_PAGE_ACCOUNTS"], order = 36, build = build, refresh = refresh,
		visible = View.Visible })
end

if ns.addon then
	ns.addon.AccountLinksView = View
	if ns.Bus then
		local function changed() if ns.OfficersView then ns.OfficersView:Changed() end end
		ns.Bus:On("ACCOUNTS_UPDATED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("GUILD_CHANGED", function() View.rows = {} end)
	end
end
