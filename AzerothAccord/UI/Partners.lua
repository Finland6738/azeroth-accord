-- PartnersView: "Played with", a page of the Personal destination (M19.9; SPEC-23 §2.6; SPEC-10 Q181–Q183; ui-style §9.9,
-- §9.11, §9.14). Lua 5.1. Three modes in a side menu, as Progress and the Bank:
--   Guildmates  one row per guildmate's account (its main): hours together, days, last time, which of this account's
--               characters played with them; every column sorts; the search filters by name; a click opens the member card.
--   Graph       the player pinned at the centre, the guildmates around (at most Partners.GRAPH_MAX, the ones with most
--               hours), the line as thick as the time together, drawn by the group map's own canvas (UI/GroupMap.lua's
--               Graph, the layout of Data/GroupMap.lua); a click on a dot opens the member card.
--   Statistics  this account's only (Q183): hours with the guild in 30 and 90 days, guildmates, likes given and received
--               (never who gave them), kudos received, the hours of the week the account plays, the social index.
-- With guilds of before, a Guild menu over the page shows their sums (Q182). Nothing here is sent (SPEC-23 PER-01).
--   View.LastText(day, today), .TipLines(row), .StatLines(stats), View:SetMode(id), :SetSearch(text), :SetGuild(key),
--   :Rows(), :Open(mode)
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local View = {}
ns.PartnersView, ns.modules = View, ns.modules or {}
ns.modules.PartnersView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring, floor, max, lower = type, ipairs, pairs, tostring, math.floor, math.max, string.lower

View.ROW_HEIGHT = 32
View.FOOT_HEIGHT = 24
View.BAR_HEIGHT = 40
View.MODES = { "guildmates", "graph", "stats" }
View.MODE_LABEL = { guildmates = "PTN_MODE_LIST", graph = "PTN_MODE_GRAPH", stats = "PTN_MODE_STATS" }
View.MODE_ICON = { guildmates = "list", graph = "hub", stats = "analytics" }
View.MENU_GAP = 12
View.CARD_PAD = 14
View.NARROW_WIDTH = 700
View.CELL_W, View.CELL_H, View.CELL_GAP, View.DAY_W = 16, 12, 2, 36
View.STAT_LINES = 7
View.ALPHA = { 0.2, 0.4, 0.65, 0.9 }   -- the own levels of the week, as the Availability page's "Mine"
View.DAYS = { "MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN" }

View.mode = "guildmates"
View.search = ""
View.guild = nil      -- nil: the current guild (else the first with data)

local function P() return ns.Partners end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function hours(minutes) return L["SOC_HOURS"]:format(floor((minutes or 0) / 6 + 0.5) / 10) end
local function today() return ns.Compat.ServerDay() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- "today", "yesterday", "3 days ago"
function View.LastText(day, now)
	if type(day) ~= "number" then return "-" end
	local n = ns.Social.DaysBetween(day, now or today())
	if n <= 0 then return L["PTN_TODAY"] end
	if n == 1 then return L["PTN_YESTERDAY"] end
	return L["PTN_DAYS_AGO"]:format(n)
end

local function nameOf(r) return escape(r.name or L["SOC_FORMER"]) end

-- The name of a partner's character for the tooltip.
local function charName(guid, r)
	local R = ns.Roster
	local e = R and R:ByGUID(guid)
	if e then return escape(e.short or e.name or "?") end
	if guid == r.guid and r.name then return escape(r.name) end
	return L["SOC_FORMER"]
end

-- The tooltip of a row: the guildmate, their characters with their hours, then this account's characters with theirs.
function View.TipLines(r)
	local out = { nameOf(r) }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(L["PTN_TIP_SUMMARY"]:format(hours(r.minutes), r.days or 0, View.LastText(r.last)), "text-1")
	local chars = {}
	for guid, m in pairs(r.chars or {}) do chars[#chars + 1] = { guid = guid, m = m } end
	table.sort(chars, function(a, b) if a.m ~= b.m then return a.m > b.m end return a.guid < b.guid end)
	if #chars > 1 then
		add(L["PTN_TIP_THEIRS"], "text-3")
		for _, c in ipairs(chars) do add(L["PTN_TIP_CHAR"]:format(charName(c.guid, r), hours(c.m))) end
	end
	local _, mine = P().WithText(r)
	if #mine > 0 then
		add(L["PTN_TIP_YOURS"], "text-3")
		for _, e in ipairs(mine) do add(L["PTN_TIP_CHAR"]:format(escape(e.name), hours(e.m))) end
	end
	if not demo() and View:IsCurrent() then add(L["ROW_TIP_CLICK"], "text-3") end
	return out
end

-- The lines of the statistics: { { text, heading, muted } }.
function View.StatLines(s)
	local out = {}
	local function add(text, opts)
		opts = opts or {}
		opts.text = text
		out[#out + 1] = opts
	end
	add(L["PTN_STAT_TIME"]:format(hours(s.m30), hours(s.m90)))
	add(L["PTN_STAT_PARTNERS"]:format(s.partners30 or 0, s.partners90 or 0))
	add(L["PTN_STAT_LIKES"]:format(s.likesGiven or 0, s.likesReceived or 0))
	if s.kudos then add(L["PTN_STAT_KUDOS"]:format(s.kudos)) end
	if s.index then add(L["PTN_STAT_INDEX"]:format(s.index))
	elseif s.minutes and s.minutes > 0 then add(L["PTN_STAT_INDEX_LOW"], { muted = true })
	else add(L["PTN_STAT_INDEX_NONE"], { muted = true }) end
	add(L["PTN_STAT_NOTE"], { muted = true })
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

-- The guild shown: the chosen one while it still has data, else the current guild, else the first with data.
function View:Guild()
	local list = P() and P():Guilds() or {}
	for _, k in ipairs(list) do if k == self.guild then return k, list end end
	return list[1], list
end

function View:IsCurrent()
	local key = self:Guild()
	return key ~= nil and key == (ns.GuildKey and ns.GuildKey:Current())
end

function View:SetGuild(key)
	if key == self.guild then return false end
	self.guild = key
	self:Redraw()
	return true
end

-- The rows of the guild shown, filtered by the search (the guildmate's name or one of this account's characters).
function View:Rows()
	if not (P() and (P().Enabled() or demo())) then return {} end
	local all = P():Rows(self:Guild())
	local needle = Fold(self.search or "")
	if needle == "" then return all end
	local out = {}
	for _, r in ipairs(all) do
		local with = P().WithText(r)
		if Fold(r.name or ""):find(needle, 1, true) or Fold(with):find(needle, 1, true) then out[#out + 1] = r end
	end
	return out
end

function View:OpenCard(r)
	if not (r and r.guid) or demo() or not self:IsCurrent() then return false end
	if ns.ReputationView then return ns.ReputationView:OpenCard({ guid = r.guid }) end
	return false
end

function View:Open(mode)
	if not (P() and P().Enabled() and ns.Shell) then return false end
	if mode then self.mode = self.MODE_LABEL[mode] and mode or self.mode end
	local shown = ns.Shell:OpenView("partners") and true or false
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

local function columns()
	return {
		col("name", L["PTN_COL_NAME"], { flex = 1.2, text = nameOf, value = function(r) return lower(r.name or "~") end,
			render = function(cell, r)
				cell:SetText(nameOf(r))
				if r.name then Widgets.PaintName(cell, r.classFile) else Theme.Text(cell, "text-3") end
			end }),
		col("hours", L["PTN_COL_HOURS"], { width = 84, align = "RIGHT", mono = true,
			text = function(r) return hours(r.minutes) end, value = function(r) return r.minutes end,
			token = function() return "text-1" end }),
		col("days", L["PTN_COL_DAYS"], { width = 64, align = "RIGHT", mono = true,
			text = function(r) return tostring(r.days or 0) end, value = function(r) return r.days or 0 end,
			token = function() return "text-2" end }),
		col("last", L["PTN_COL_LAST"], { width = 112, text = function(r) return View.LastText(r.last) end,
			value = function(r) return r.last end, token = function() return "text-2" end }),
		col("with", L["PTN_COL_WITH"], { flex = 1.2, text = function(r) return escape((P().WithText(r))) end,
			value = function(r) return lower((P().WithText(r))) end, token = function() return "text-2" end }),
	}
end

local function setupRow(row)
	row:HookScript("OnEnter", function(self)
		if self.data then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

-- The graph: built on first use, by the group map's canvas.
local function graphTooltip(g, i)
	local node = g.nodes[i]
	if i == 1 then
		return { L["PTN_YOU"], { text = L["PTN_GRAPH_YOU"]:format(#g.nodes - 1, hours(node.minutes)), token = "text-2" } }
	end
	local r = View.byKey and View.byKey[node.key]
	if r then return View.TipLines(r) end
	return { escape(node.name or L["SOC_FORMER"]), { text = hours(node.minutes), token = "text-2" } }
end

local function ensureGraph(f)
	if f.graph then return f.graph end
	local GV = ns.GroupMapView
	f.graph = GV.NewGraph(f.graphHolder, {
		nameOf = function(key) return key end,
		tooltip = graphTooltip,
		token = function(node, i) return i == 1 and "graph-accent" or "graph-6" end,
		thickness = function(e) return 1 + 3 * (e.share or 0) end,
		onClick = function(node) if node.key ~= P().ME then View:OpenCard(View.byKey and View.byKey[node.key]) end end,
		alwaysNamed = { [1] = true },
		empty = L["PTN_GRAPH_EMPTY"],
	})
	f.graph.frame.canvas:SetPoint("BOTTOMRIGHT", f.graphHolder, "BOTTOMRIGHT", 0, 0)
	return f.graph
end

-- The week's grid of the statistics: one row per day, one cell per hour, the own levels as shades of the accent.
local function paintCell(back)
	local level = back.level or 0
	if level == 0 then
		local r, g, b = Theme.Color("surface-2")
		back:SetColorTexture(r, g, b, 1)
	else
		local r, g, b = Theme.Color("accent")
		back:SetColorTexture(r, g, b, View.ALPHA[level + 1] or 1)
	end
end

local function buildStats(parent)
	local s = CreateFrame("Frame", nil, parent)
	s.lines = {}
	for i = 1, View.STAT_LINES do
		local t = Widgets.Text(s, "Body", "text-1", "LEFT")
		t:SetPoint("TOPLEFT", s, "TOPLEFT", 4, -(i - 1) * 24)
		t:SetPoint("RIGHT", s, "RIGHT", -4, 0)
		s.lines[i] = t
	end
	s.weekTitle = Widgets.Text(s, "H2", "text-1", "LEFT")
	s.weekTitle:SetPoint("TOPLEFT", s, "TOPLEFT", 4, -View.STAT_LINES * 24 - 8)
	s.weekTitle:SetText(L["PTN_STAT_WEEK"])
	local grid = CreateFrame("Frame", nil, s)
	grid:SetPoint("TOPLEFT", s.weekTitle, "BOTTOMLEFT", 0, -8)
	local w, h, gap, left = View.CELL_W, View.CELL_H, View.CELL_GAP, View.DAY_W
	grid:SetSize(left + 24 * (w + gap), 16 + 7 * (h + gap))
	grid.cells = {}
	for hour = 0, 23, 3 do
		local t = Widgets.Text(grid, "Small", "text-3", "LEFT")
		t:SetPoint("TOPLEFT", grid, "TOPLEFT", left + hour * (w + gap), 0)
		t:SetText(("%02d"):format(hour))
	end
	for d = 1, 7 do
		local y = -16 - (d - 1) * (h + gap)
		local t = Widgets.Text(grid, "Small", "text-2", "LEFT")
		t:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, y)
		t:SetText(L["AVAIL_SHORT_" .. View.DAYS[d]])
		for hour = 0, 23 do
			local index = (d - 1) * 24 + hour
			local b = CreateFrame("Frame", nil, grid)
			b:SetSize(w, h)
			b:SetPoint("TOPLEFT", grid, "TOPLEFT", left + hour * (w + gap), y)
			b:EnableMouse(true)
			b.back = b:CreateTexture(nil, "BACKGROUND")
			b.back:SetAllPoints(b)
			Theme.Call(b.back, paintCell)
			Widgets.Tooltip.Attach(b, function()
				local AV = ns.AvailabilityView
				local name = AV and AV.CellName(index) or tostring(index)
				return { name, L["AVAIL_LEVEL_" .. (b.back.level or 0)] }
			end, "RIGHT")
			grid.cells[index] = b
		end
	end
	s.grid = grid
	s.noWeek = Widgets.Text(s, "Body", "text-3", "LEFT")
	s.noWeek:SetPoint("TOPLEFT", s.weekTitle, "BOTTOMLEFT", 0, -8)
	s.noWeek:SetPoint("RIGHT", s, "RIGHT", -4, 0)
	s.noWeek:SetText(L["PTN_STAT_WEEK_NONE"])
	return s
end

local function drawStats(s, stats)
	local lines = View.StatLines(stats)
	View.statLines = lines
	for i, t in ipairs(s.lines) do
		local l = lines[i]
		t:SetText(l and l.text or "")
		Theme.Text(t, l and l.muted and "text-3" or "text-1")
		t:SetShown(l ~= nil)
	end
	local avail = stats.avail
	s.grid:SetShown(avail ~= nil)
	s.noWeek:SetShown(avail == nil)
	if avail then
		for index, b in pairs(s.grid.cells) do
			b.back.level = avail[index] or 0
			paintCell(b.back)
		end
	end
end

-- The modes as rows of the menu of pages (Shell:DrawMenu, issue #755) or of the page's own, and the open one.
function View:Sections()
	local items = {}
	for i, id in ipairs(View.MODES) do items[i] = { id = id, text = L[View.MODE_LABEL[id]], icon = View.MODE_ICON[id] } end
	return items, self.mode
end

-- The modes in a side menu, the open one in a card beside it (as Progress).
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
	-- the Guild menu, only with sums of more than one guild (Q182)
	f.guildSelect = Widgets.Select(body, { width = 240, placeholder = L["PTN_GUILD"],
		onSelect = function(id) View:SetGuild(id) end })
	f.guildSelect:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
	f.guildSelect:Hide()
	f.content = CreateFrame("Frame", nil, body)
	f.content:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, View.FOOT_HEIGHT)
	f.table = Widgets.DataTable(f.content, columns(), { rowHeight = View.ROW_HEIGHT, pool = 10, maxPool = 40,
		rowSetup = setupRow, memory = "personal.partners",
		-- no card in the demo or for another character's list
		member = function(r) return not demo() and View:IsCurrent() and r.guid or nil end })
	f.table:SetAllPoints(f.content)
	f.graphHolder = CreateFrame("Frame", nil, f.content)
	f.graphHolder:SetAllPoints(f.content)
	f.stats = buildStats(f.content)
	f.stats:SetAllPoints(f.content)
	f.foot = Widgets.Text(body, "Body", "text-3", "LEFT")
	f.foot:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 4, 4)
	f.foot:SetPoint("RIGHT", body, "RIGHT", -4, 0)
	f.emptyIcon = body:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("hub"))
	f.emptyIcon:SetPoint("TOP", body, "TOP", 0, -48)
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(body, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f.empty:SetPoint("LEFT", body, "LEFT", 24, 0)
	f.empty:SetPoint("RIGHT", body, "RIGHT", -24, 0)
	f:HookScript("OnSizeChanged", function() View.Layout(f) end)
end

function View.Layout(f)
	ns.Shell.OwnMenu(f, f.modes, f.card, View.MENU_GAP, View.NARROW_WIDTH)
end

local function guildName(key)
	local _, name = ns.GuildKey.Split(key)
	return name or key
end

-- A signature of the graph's rows: the drawing is made again only when they change.
local function signature(rows, n)
	local parts = {}
	for i = 1, math.min(#rows, n) do parts[i] = rows[i].key .. "=" .. rows[i].minutes end
	return table.concat(parts, ",")
end

function View.refresh(f)
	local mode = View.mode
	View.Layout(f)
	if not f.viewsAtSide then f.modes:SetItems(View:Sections()) end
	local Pa = P()
	if Pa and not demo() then Pa:Refresh(false) end
	-- the guild menu
	local key, guilds = View:Guild()
	local showMenu = #guilds > 1 and not demo()
	if showMenu then
		local choices = {}
		for i, k in ipairs(guilds) do choices[i] = { id = k, text = escape(guildName(k)) } end
		f.guildSelect:SetChoices(choices)
		f.guildSelect:Select(key, true)
	end
	f.guildSelect:SetShown(showMenu)
	f.content:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, showMenu and -View.BAR_HEIGHT or 0)
	-- the rows
	local rows = View:Rows()
	View.rows = rows
	View.byKey = {}
	for _, r in ipairs(rows) do View.byKey[r.key] = r end
	local computing = Pa and Pa:Computing()
	local noGuild = key == nil and not demo()
	local foot = ""
	local empty
	f.table:SetShown(mode == "guildmates")
	f.graphHolder:SetShown(mode == "graph")
	f.stats:SetShown(mode == "stats")
	if noGuild then
		empty = L["PTN_NO_GUILD"]
	elseif mode == "guildmates" then
		if #rows == 0 then
			empty = computing and L["PTN_READING"] or L[View.search ~= "" and "PTN_NO_MATCH" or "PTN_EMPTY"]
		end
		f.table:SetData(rows, true)
		if #rows > 0 then foot = L["PTN_FOOT"]:format(#rows) end
	elseif mode == "graph" then
		local g = ensureGraph(f)
		local all = View.search ~= "" and P():Rows(key) or rows
		for _, r in ipairs(all) do View.byKey[r.key] = r end   -- the graph ignores the search: every dot can be clicked
		local sig = signature(all, Pa.GRAPH_MAX) .. "|" .. tostring(key)
		if sig ~= View.graphSig then
			View.graphSig = sig
			local gg = Pa.Graph(all, Pa.GRAPH_MAX, L["PTN_YOU"])
			View.drawing = #all > 0 and { graph = gg, layout = ns.GroupMap.NewLayout(gg) } or nil
		end
		g:SetDrawing(View.drawing)
		local more = View.drawing and View.drawing.graph.more or 0
		if more > 0 then foot = L["PTN_GRAPH_MORE"]:format(more) end
		if #all == 0 and computing then g.frame.canvas.status:SetText(L["PTN_READING"]) end
	else
		drawStats(f.stats, Pa:Stats())
		if not View:IsCurrent() and not demo() then foot = L["PTN_STAT_OTHER_GUILD"] end
	end
	if empty then
		f.table:Hide()
		f.graphHolder:Hide()
		f.stats:Hide()
	end
	f.empty:SetShown(empty ~= nil)
	f.emptyIcon:SetShown(empty ~= nil)
	if empty then f.empty:SetText(empty) end
	f.foot:SetText(foot)
	ns.Shell:SectionsChanged("partners")
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("partners", { label = L["VIEW_PTN"], order = 78.3, dest = "personal", search = true, guildless = true,
		visible = function() return P() ~= nil and P().Enabled() end,
		onRefresh = function() P():Refresh(true) end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View:Redraw() end)
			View.refresh(f)
		end,
		sections = function() return View:Sections() end, showSection = function(id) return View:SetMode(id) end,
		onSearch = function(text) View:SetSearch(text) end })
end

if ns.addon then
	ns.addon.PartnersView = View
	if ns.Bus then
		ns.Bus:On("PARTNERS_UPDATED", function() View:Changed() end)
		ns.Bus:On("SOCIAL_UPDATED", function() if View.mode == "stats" then View:Changed() end end)
		ns.Bus:On("GUILD_CHANGED", function() View.graphSig = nil View:Changed() end)
	end
end
