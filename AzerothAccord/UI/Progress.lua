-- ProgressView: "Progress", the fourth page of the Personal destination (M19.5; SPEC-23 §2.5; ui-style §9.9, §9.11).
-- Lua 5.1. Four modes (three until #517) in a side menu (no third level of tabs):
--   Reputations  one row per faction, one column per character side by side: its standing ("Honored") in a colour by
--                standing; the tooltip gives the reputation within the standing and the age of the read.
--   Currencies   one row per currency, one column per character with its quantity, and the Total (an account-wide
--                currency counted once).
--   Quests       one row per quest of each character's log: Character, Quest, Level, Zone, State.
-- The grids show Progress.GRID_CHARS characters side by side (the logged-in one first); with more, Previous and Next
-- under the table turn the page (#456). Every column sorts; the search box filters by faction, currency, quest, zone or
-- character (in a grid, of the page on screen).
--   Raids        one row per raid some character was seen saved in, one column per character: Saved 6/10, Free, or Not
--                read (#517; "Free" only when that character was read after the weekly reset).
-- Everything here stays on this computer (SPEC-23 PER-01).
--   View.StandingText(cell), .CellText(kind, cell), .TipLines(kind, row, chars), .QuestTipLines(row), .StateText(row),
--   View:SetMode(id),
--   View:SetSearch(text), :Grid(), :SetPage(n), :QuestRows(), :Open()
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.ProgressView, ns.modules = View, ns.modules or {}
ns.modules.ProgressView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, floor, max, lower = type, ipairs, tostring, math.floor, math.max, string.lower

View.ROW_HEIGHT = 32
View.PAGER_HEIGHT = 36         -- the room under a grid of more than one page
View.PAGER_LABEL = 96
View.MODES = { "reps", "currencies", "quests", "raids" }
View.MODE_LABEL = { reps = "PRG_MODE_REPS", currencies = "PRG_MODE_CURR", quests = "PRG_MODE_QUESTS", raids = "PRG_MODE_RAIDS" }
View.MODE_ICON = { reps = "military_tech", currencies = "paid", quests = "assignment", raids = "dragon" }
View.MENU_GAP = 12             -- between the side menu and the card (as the Bank)
View.CARD_PAD = 14
View.NARROW_WIDTH = 700        -- a narrower page shows the menu as icons only
View.EMPTY = { reps = "PRG_EMPTY_REPS", currencies = "PRG_EMPTY_CURR", quests = "PRG_EMPTY_QUESTS", raids = "PRG_EMPTY_RAIDS" }
View.NONE = "-"

View.mode = "reps"
View.search = ""

local function P() return ns.Progress end
local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function age(at, t) return ns.Provenance.AgeText(max(0, (t or now()) - at)) end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- The game's own name of a standing (FACTION_STANDING_LABELn, in the client's language), else Accord's.
function View.StandingName(r)
	if type(r) ~= "number" then return View.NONE end
	local game = _G["FACTION_STANDING_LABEL" .. r]
	if type(game) == "string" and game ~= "" then return game end
	return L["PRG_STANDING_" .. r] or View.NONE
end

function View.StandingText(cell)
	if type(cell) ~= "table" or not cell.r then return View.NONE end
	return View.StandingName(cell.r)
end

-- How far into its standing: 4500 / 12000, or nil when the bounds are unknown (the last standing has none).
function View.Within(cell)
	if not (cell and cell.c and cell.lo and cell.hi and cell.hi > cell.lo) then return nil end
	return max(0, cell.c - cell.lo), cell.hi - cell.lo
end

-- The weekly raid grid (#517): saved with its bosses, free (read after the weekly reset), or not read. The word says it, the
-- colour only helps.
function View.RaidText(cell)
	if type(cell) ~= "table" or cell.s == "never" then return L["MYCH_NEVER"] end
	if cell.s == "saved" then
		if cell.k and cell.t then return L["PRG_RAID_SAVED"]:format(cell.k, cell.t) end
		return L["PRG_RAID_SAVED_PLAIN"]
	end
	if cell.s == "free" then return L["PRG_RAID_FREE"] end
	return L["PRG_RAID_STALE"]
end

function View.RaidToken(cell)
	if type(cell) ~= "table" then return "text-3" end
	if cell.s == "saved" then return "warn" end
	if cell.s == "free" then return "ok" end
	return "text-3"
end

function View.CellText(kind, cell)
	if kind == "raids" then return View.RaidText(cell) end
	if type(cell) ~= "table" then return View.NONE end
	if kind == "reps" then return View.StandingText(cell) end
	return tostring(cell.q or 0)
end

-- Hated..Unfriendly in the warning colour, Neutral and Friendly plain, Honored and above `ok`.
function View.StandingToken(cell)
	if type(cell) ~= "table" or not cell.r then return "text-3" end
	if cell.r <= 3 then return "warn" end
	if cell.r >= 6 then return "ok" end
	return "text-1"
end

local function charName(c)
	local name = escape(c.name or c.char or "?")
	if c.isSelf then name = name .. " " .. L["MYCH_YOU"] end
	return name
end

-- The tooltip of a grid row: one line per character side by side (its standing and how far into it, or its quantity),
-- with the age of its read; for a currency the total (of this page only when there are more pages, Q136).
function View.TipLines(kind, row, chars, t, paged)
	t = t or now()
	local out = { escape(row.name or "?") }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	if row.header then add(escape(row.header), "text-3") end
	for _, char in ipairs(chars or {}) do
		local cell = row.cells[char.guid]
		local read = type(char.at) == "number" and L["PRG_TIP_AGE"]:format(age(char.at, t)) or ""
		if kind == "raids" then
			local name, text = charName(char), nil
			if not cell or cell.s == "never" then text = L["PRG_TIP_RAID_NEVER"]:format(name)
			elseif cell.s == "saved" then
				local left = ns.TimersView and ns.TimersView.LeftText(max(0, (cell.r or t) - t)) or ""
				text = (cell.k and cell.t and L["PRG_TIP_RAID_SAVED"]:format(name, cell.k, cell.t, left)
					or L["PRG_TIP_RAID_SAVED_PLAIN"]:format(name, left)) .. (cell.x and (" " .. L["TMR_EXTENDED"]) or "")
			elseif cell.s == "free" then text = L["PRG_TIP_RAID_FREE"]:format(name, age(cell.at or t, t))
			else text = L["PRG_TIP_RAID_STALE"]:format(name, cell.at and age(cell.at, t) or L["MYCH_NEVER"]) end
			add(text, View.RaidToken(cell))
		elseif not cell then
			add(L["PRG_TIP_NONE"]:format(charName(char)) .. read, "text-3")
		elseif kind == "reps" then
			local into, span = View.Within(cell)
			local text = into and L["PRG_TIP_REP"]:format(charName(char), View.StandingText(cell), into, span)
				or L["PRG_TIP_REP_TOP"]:format(charName(char), View.StandingText(cell))
			if cell.w then text = text .. " " .. L["PRG_TIP_ATWAR"] end
			add(text .. read, View.StandingToken(cell))
		else
			local text = L["PRG_TIP_QTY"]:format(charName(char), cell.q or 0)
			if cell.m then text = text .. " " .. L["PRG_TIP_MAX"]:format(cell.m) end
			add(text .. read, "text-1")
		end
	end
	if kind == "currencies" then
		add(L[paged and "PRG_TIP_TOTAL_PAGE" or "PRG_TIP_TOTAL"]:format(row.total or 0))
		if row.accountWide then add(L["PRG_TIP_ACCOUNT"], "text-3") end
	end
	return out
end

function View.StateText(row)
	local out = {}
	if row.failed then out[#out + 1] = L["PRG_STATE_FAILED"] end
	if row.ready then out[#out + 1] = L["PRG_STATE_READY"] end
	if row.daily then out[#out + 1] = L["PRG_STATE_DAILY"] end
	if row.elite then out[#out + 1] = L["PRG_STATE_ELITE"] end
	if row.group and row.group > 1 then out[#out + 1] = L["PRG_STATE_GROUP"]:format(row.group) end
	return table.concat(out, ", ")
end

local function questTitle(row)
	return row.title and escape(row.title) or L["PRG_QUEST_ID"]:format(row.id or 0)
end

function View.QuestTipLines(row, t)
	t = t or now()
	local out = { questTitle(row) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(charName(row))
	if row.zone then add(escape(row.zone), "text-3") end
	local state = View.StateText(row)
	if state ~= "" then add(state, row.failed and "warn" or (row.ready and "ok" or "text-2")) end
	if row.guild then add(L["PRG_TIP_GUILD"], "text-3") end
	if type(row.at) == "number" then add(L["TMR_TIP_READ"]:format(age(row.at, t)), "text-3") end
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
	self:Redraw()
end

function View:SetMode(id)
	if not self.MODE_LABEL[id] or id == self.mode then return false end
	self.mode = id
	self:Redraw()
	return true
end

local function found(needle, ...)
	if needle == "" then return true end
	for i = 1, select("#", ...) do
		local s = select(i, ...)
		if type(s) == "string" and Fold(s):find(needle, 1, true) then return true end
	end
	return false
end

-- The grid of the open mode (reps or currencies), its rows filtered by the search (a character's name keeps them all).
function View:Grid(kind)
	kind = kind or self.mode
	local g = P() and P():Grid(kind) or { chars = {}, rows = {}, page = 1, pages = 1 }
	local needle = Fold(self.search or "")
	if needle == "" then return g end
	for _, c in ipairs(g.chars) do
		if found(needle, c.name) then return g end
	end
	local rows = {}
	for _, r in ipairs(g.rows) do
		if found(needle, r.name, r.header) then rows[#rows + 1] = r end
	end
	g.rows = rows
	return g
end

-- Turns the grid to page `n` (kept for the account) and shows it from its first row.
function View:SetPage(n)
	if not (P() and P():SetPage(n)) then return false end
	self:Redraw()
	if self.frame then self.frame.table:SetOffset(0) end
	return true
end

function View:QuestRows()
	local all = P() and P():Quests() or {}
	local needle, out = lower(self.search or ""), {}
	for _, r in ipairs(all) do
		if found(needle, r.char, r.title, r.zone) then out[#out + 1] = r end
	end
	return out
end

function View:Open(mode)
	if not (P() and P().Enabled() and ns.Shell) then return false end
	if mode then self.mode = self.MODE_LABEL[mode] and mode or self.mode end
	local shown = ns.Shell:OpenView("progress") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function col(id, title, opts)
	opts.id, opts.title = id, title
	return opts
end

local function gridColumns(kind, chars)
	local cols = {
		col("name", L[kind == "reps" and "PRG_COL_FACTION" or (kind == "raids" and "PRG_COL_RAID" or "PRG_COL_CURRENCY")], { flex = 1.4,
			text = function(r) return escape(r.name or "?") end, value = function(r) return r.name or "" end,
			token = function() return "text-1" end }),
	}
	for _, c in ipairs(chars) do
		local guid = c.guid
		cols[#cols + 1] = col("c:" .. guid, escape(c.name or "?"), { flex = 1, align = (kind == "reps" or kind == "raids") and "LEFT" or "RIGHT",
			mono = kind == "currencies",
			text = function(r) return View.CellText(kind, r.cells[guid]) end,
			value = function(r)
				local cell = r.cells[guid]
				if not cell then return nil end
				if kind == "reps" then return (cell.r or 0) * 1e7 + (cell.c or 0) end
				if kind == "raids" then return ({ saved = 3, free = 2, stale = 1 })[cell.s] or 0 end
				return cell.q or 0
			end,
			token = function(r)
				local cell = r.cells[guid]
				if kind == "reps" then return View.StandingToken(cell) end
				if kind == "raids" then return View.RaidToken(cell) end
				return cell and "text-1" or "text-3"
			end })
	end
	if kind == "currencies" then
		cols[#cols + 1] = col("total", L["PRG_COL_TOTAL"], { width = 96, align = "RIGHT", mono = true,
			text = function(r) return tostring(r.total or 0) end, value = function(r) return r.total or 0 end,
			token = function() return "text-1" end })
	end
	return cols
end

local function questColumns()
	return {
		col("char", L["PRG_COL_CHAR"], { flex = 1, text = charName, value = function(r) return r.char end,
			render = function(cell, r)
				cell:SetText(charName(r))
				Widgets.PaintName(cell, r.classFile)
			end }),
		col("quest", L["PRG_COL_QUEST"], { flex = 1.6, text = questTitle, value = function(r) return r.title or "" end,
			token = function() return "text-1" end }),
		col("level", L["PRG_COL_LEVEL"], { width = 64, align = "RIGHT", mono = true,
			text = function(r) return r.level and tostring(r.level) or View.NONE end, value = function(r) return r.level end,
			token = function() return "text-2" end }),
		col("zone", L["PRG_COL_ZONE"], { flex = 1, text = function(r) return r.zone and escape(r.zone) or "" end,
			value = function(r) return r.zone or "" end, token = function() return "text-2" end }),
		col("state", L["PRG_COL_STATE"], { flex = 0.9, text = View.StateText,
			token = function(r) return r.failed and "warn" or (r.ready and "ok" or "text-2") end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if not self.data then return end
		if View.mode == "quests" then
			Widgets.Tooltip.Show(self, View.QuestTipLines(self.data), "BOTTOM")
		else
			local g = View.grid
			Widgets.Tooltip.Show(self, View.TipLines(View.mode, self.data, g and g.chars, nil, g and g.pages > 1), "BOTTOM")
		end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

-- The modes as rows of the menu of pages (Shell:DrawMenu, issue #755) or of the page's own, and the open one.
function View:Sections()
	local items = {}
	for i, id in ipairs(View.MODES) do items[i] = { id = id, text = L[View.MODE_LABEL[id]], icon = View.MODE_ICON[id] } end
	return items, self.mode
end

-- The modes in a side menu with their icons, the open one in a card beside it, as the Bank (owner, 2026-12-01).
function View.build(f)
	View.frame = f
	f.modes = Widgets.SideMenu(f, function(id) View:SetMode(id) end)
	f.modes:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.modes:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.card = CreateFrame("Frame", nil, f)
	f.card:SetPoint("TOPLEFT", f.modes, "TOPRIGHT", View.MENU_GAP, 0)
	f.card:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.card.parts = Theme.Panel(f.card, { radius = "medium", fill = "surface-1", border = false })
	local body = CreateFrame("Frame", nil, f.card)
	body:SetPoint("TOPLEFT", f.card, "TOPLEFT", View.CARD_PAD, -View.CARD_PAD)
	body:SetPoint("BOTTOMRIGHT", f.card, "BOTTOMRIGHT", -View.CARD_PAD, View.CARD_PAD)
	f.body = body
	f.table = Widgets.DataTable(body, gridColumns("reps", {}), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		rowSetup = setupRow })
	f.table:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
	f.table:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)
	local function turn(step)
		if View.grid then View:SetPage(View.grid.page + step) end
	end
	f.prev = Widgets.Button(body, { text = L["PRG_PREV"], style = "text", dense = true, width = 100,
		onClick = function() turn(-1) end })
	f.prev:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, 0)
	f.range = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.range:SetWidth(View.PAGER_LABEL)
	f.range:SetPoint("LEFT", f.prev, "RIGHT", 8, 0)
	f.next = Widgets.Button(body, { text = L["PRG_NEXT"], style = "text", dense = true, width = 100,
		onClick = function() turn(1) end })
	f.next:SetPoint("LEFT", f.range, "RIGHT", 8, 0)
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("trending_up"))
	f.emptyIcon:SetPoint("TOP", body, "TOP", 0, -48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f:HookScript("OnSizeChanged", function() View.Layout(f) end)
end

-- Icons only in the panel inside the guild window and in a narrow page.
function View.Layout(f)
	ns.Shell.OwnMenu(f, f.modes, f.card, View.MENU_GAP, View.NARROW_WIDTH)
end

function View.refresh(f)
	local mode, list = View.mode, nil
	View.Layout(f)
	if not f.viewsAtSide then f.modes:SetItems(View:Sections()) end
	if mode == "quests" then
		list = View:QuestRows()
		View.grid = nil
		f.table:SetColumns(questColumns())
	else
		local g = View:Grid(mode)
		View.grid = g
		list = g.rows
		f.table:SetColumns(gridColumns(mode, g.chars))
	end
	View.rows = list
	local empty = #list == 0
	f.table:SetShown(not empty)
	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	if empty then f.empty:SetText(L[View.search ~= "" and "PRG_NO_MATCH" or View.EMPTY[mode]]) end
	local g = View.grid
	local paged = g ~= nil and g.pages > 1
	f.prev:SetShown(paged)
	f.range:SetShown(paged)
	f.next:SetShown(paged)
	if paged then
		f.range:SetText(L["PRG_PAGE_RANGE"]:format(g.first, g.last, g.total))
		f.prev:SetEnabled(g.page > 1)
		f.next:SetEnabled(g.page < g.pages)
	end
	f.table:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, paged and View.PAGER_HEIGHT or 0)
	f.table:SetData(list, true)
	ns.Shell:SectionsChanged("progress")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("progress", { label = L["VIEW_PRG"], order = 78, dest = "personal", search = true, guildless = true,
		visible = function() return P() ~= nil and P().Enabled() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			View.refresh(f)
		end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.ProgressView = View
	if ns.Bus then
		ns.Bus:On("CHARACTERS_CHANGED", function() View:Changed() end)
		ns.Bus:On("QUESTS_CHANGED", function() View:Changed() end)
	end
end
