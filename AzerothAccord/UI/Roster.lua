-- Roster view: the member table of the Accord panel (SPEC-05 §1, SPEC-04 §2, docs/specs/ui-style.md §3). Lua 5.1.
-- The rows come from UI/RosterModel.lua; this file only draws them, with the widget kit (UI/Widgets) and the theme
-- (UI/Theme.lua): every colour is a token, class colours come from the game. The table is a Widgets.DataTable: its rows are a
-- pool refilled while the list scrolls, so a guild of 1000 members never creates 1000 frames, and the model (not the table)
-- sorts, because the grouped view orders whole accounts.
--   toolbar    chips Online, By account (grouped, on by default); selects Class / Role / Rank / Profession; the column chooser
--              (Widgets.Menu); the count. On a narrow panel the lists shrink, then the count moves down.
--   header     one clickable title per visible column: sorts, a second click reverses (the sorted one in accent with an arrow)
--   rows       a class mark and the class-coloured name, one cell per column; in the grouped view the main leads its
--              account with a +/- button that shows the alts
-- A click on a row selects the member (Bus: ROSTER_SELECT(guid, entry)); the member card of M2.4 listens to it.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.RosterView, ns.modules = View, ns.modules or {}
ns.modules.RosterView = View

local L, Widgets, Theme, Model = ns.L, ns.Widgets, ns.Theme, ns.RosterModel
local type, ipairs, pairs, max, min = type, ipairs, pairs, math.max, math.min

View.ROW_HEIGHT = 32
View.HEADER_HEIGHT = 32
View.TOOLBAR_LINE = 40          -- one line of the toolbar (controls are 32 or 36 high)
View.POOL = 24                  -- row frames made up front (the table grows them when the window gets taller)
View.DEFAULT_WIDTH = 888        -- the width assumed before the frame has a size
View.COUNT_WIDTH = 130          -- room kept for the count at the right of the first toolbar line
View.SELECT_FLOOR = 64          -- how narrow a filter list gets before the toolbar wraps (a cut label has its tooltip)
View.INDENT = 14                -- an alt of an account is drawn this far in
View.ROLE_ICON = 14          -- the role icon before a name (ui-style §9.10: 14 inside a text)
View.ROLE_GAP = 1            -- between the two icons of a member with two sets of talents
View.EXPANDER = 32           -- the click area of a group's chevron (ui-style §9.5: at least 32)
View.SLOT = 28               -- its room before the name in a grouped table
View.ALL = "*"                  -- the id of "all" in the filter selects

View.model = nil                -- the RosterModel in use (one per session)
View.selected = nil             -- GUID of the selected member

function View:Model()
	if not self.model then
		self.model = Model.new()
		self.model:Load()
	end
	return self.model
end

local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

---------------------------------------------------------------------------------------------------------------------
-- Colours
---------------------------------------------------------------------------------------------------------------------
local function classColor(classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

-- The colour hint of RosterModel.Cell as a theme token ("class" is the game's colour, handled apart).
local TONE = { muted = "text-3", grey = "text-3", green = "ok", red = "err" }

local function paintCell(fs, color, entry)
	if color == "class" then
		Theme.ClassText(fs, classColor(entry.classFile))
	else
		Theme.Text(fs, TONE[color] or "text-1")
	end
end

-- The colour of a role icon: the class colour of the game; on the light theme a shade dark enough to be seen.
local function roleColor(classFile, themeId)
	local r, g, b = classColor(classFile)
	return ns.Theme.Readable(r, g, b, themeId, ns.Theme.MARK_CONTRAST)
end

---------------------------------------------------------------------------------------------------------------------
-- Toolbar
---------------------------------------------------------------------------------------------------------------------
local FILTERS = {   -- the four selects: kind, the label of "all", their width and how narrow a short toolbar makes them
	{ kind = "class", all = "FILTER_ALL_CLASSES", title = "COL_CLASS", width = 140, min = 120 },
	{ kind = "role", all = "FILTER_ALL_ROLES", title = "GRP_COL_ROLE", width = 140, min = 120 },
	{ kind = "rank", all = "FILTER_ALL_RANKS", title = "COL_RANK", width = 150, min = 120 },
	-- wide enough for "All professions" on one line (owner, 2026-11-27: it wrapped at 128)
	{ kind = "profession", all = "FILTER_ALL_PROFESSIONS", title = "FILTER_PROFESSION", width = 180, min = 160 },
}

local function exportAllowed() return ns.Export ~= nil and ns.Export.Allowed() end

local function buildToolbar(self, f)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetHeight(View.TOOLBAR_LINE)
	bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	local model = self:Model()
	-- a selected chip grows by its check: the toolbar places its controls again
	local function resized() View:LayoutToolbar() end
	bar.online = Widgets.Chip(bar, { text = L["FILTER_ONLINE"], icon = ns.Assets.ActionIcon("FILTER_ONLINE"), onResize = resized, onClick = function(chip)
		model:SetFilter("online", not chip:IsSelected())
		View:Changed()
	end })
	bar.grouped = Widgets.Chip(bar, { text = L["FILTER_GROUPED"], icon = ns.Assets.ActionIcon("FILTER_GROUPED"), onResize = resized, onClick = function(chip)
		model:SetGrouped(not chip:IsSelected())
		model:Save()   -- kept over a /reload, like the columns and the sort (UI-09)
		View:Changed()
	end })
	Widgets.Tooltip.Attach(bar.grouped, { L["FILTER_GROUPED"], L["FILTER_GROUPED_TIP"] }, "BOTTOM")
	-- the two toggles as icons alone, for a toolbar too short for their names (#568)
	bar.onlineIcon = Widgets.Chip(bar, { round = true, icon = ns.Assets.ActionIcon("FILTER_ONLINE"), onClick = function(chip)
		model:SetFilter("online", not chip:IsSelected())
		View:Changed()
	end })
	Widgets.Tooltip.Attach(bar.onlineIcon, { L["FILTER_ONLINE"] }, "BOTTOM")
	bar.groupedIcon = Widgets.Chip(bar, { round = true, icon = ns.Assets.ActionIcon("FILTER_GROUPED"), onClick = function(chip)
		model:SetGrouped(not chip:IsSelected())
		model:Save()
		View:Changed()
	end })
	Widgets.Tooltip.Attach(bar.groupedIcon, { L["FILTER_GROUPED"], L["FILTER_GROUPED_TIP"] }, "BOTTOM")
	bar.onlineIcon:Hide()
	bar.groupedIcon:Hide()
	for _, fl in ipairs(FILTERS) do
		bar[fl.kind] = Widgets.Select(bar, { width = fl.width or 128, placeholder = L[fl.title], onSelect = function(id)
			model:SetFilter(fl.kind, id ~= View.ALL and id or nil)
			View:Changed()
		end })
	end
	-- round buttons with an icon (owner, 2026-11-28); their names are in the tooltips
	bar.columns = Widgets.IconButton(bar, { icon = "columns", dense = true, onClick = function(b) View:ShowColumnMenu(b) end })
	Widgets.Tooltip.Attach(bar.columns, { L["COLUMNS"], L["COLUMNS_TIP"] }, "BOTTOM")
	-- officers only (SPEC-12 §6): the export of the characters the table shows
	bar.export = Widgets.IconButton(bar, { icon = "file_export", dense = true,
		onClick = function() View:OpenExport() end })
	Widgets.Tooltip.Attach(bar.export, { L["EXPORT_BUTTON"] }, "BOTTOM")
	bar.count = Theme.NewText(bar, "Small", "text-3")
	bar.count:SetJustifyH("RIGHT")
	bar.count:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -8, -13)
	bar:SetScript("OnSizeChanged", function(self)
		-- against the width the last layout used; the height it sets is not a reason to run again
		if (self:GetWidth() or 0) ~= View.layoutWidth then View:LayoutToolbar() end
	end)
	f.toolbar = bar
	bar.export:SetShown(exportAllowed())
end

function View:OpenExport()
	if not exportAllowed() then return nil end
	return ns.ExportBox:Open("roster", self:Model():Entries())
end

-- Puts the controls on one line (owner, 2026-12-03, #568; Columns and Export beside the professions list). When the line
-- is short: the four lists shrink; then the count moves to a second line; then the two toggles become icons; then the
-- lists shrink down to SELECT_FLOOR. Only a toolbar too narrow even for that wraps, the professions list and the two
-- buttons together. The table starts under the last line.
local GAP = 8

local function toolbarItems(bar, compact)
	local items = { compact and bar.onlineIcon or bar.online, compact and bar.groupedIcon or bar.grouped,
		bar.class, bar.role, bar.rank, bar.profession, bar.columns }
	-- a member has no export button: it takes no room
	if bar.export:IsShown() then items[#items + 1] = bar.export end
	return items
end

-- The width of `items` in a line with the lists whole, and how much the lists can give up.
local function measure(items, floor)
	local spare = 0
	for _, fl in ipairs(FILTERS) do spare = spare + fl.width - (floor or fl.min) end
	local natural = -GAP
	for _, item in ipairs(items) do natural = natural + (item:GetWidth() or 0) + GAP end
	return natural, spare
end

function View:LayoutToolbar()
	local f = self.frame
	if not (f and f.toolbar) then return end
	local bar = f.toolbar
	local width = bar:GetWidth() or 0
	self.layoutWidth = width
	if width < 100 then width = View.DEFAULT_WIDTH - (self.inset or 0) end
	for _, fl in ipairs(FILTERS) do bar[fl.kind]:SetWidth(fl.width) end
	local counted = width - View.COUNT_WIDTH
	local steps = {   -- icons instead of names?, the lists' floor (nil: their minimum), the room of the line
		{ false, nil, counted }, { false, nil, width },
		{ true, nil, counted }, { true, nil, width }, { true, View.SELECT_FLOOR, width },
	}
	local items, natural, spare, room, floor
	for _, step in ipairs(steps) do
		items = toolbarItems(bar, step[1])
		natural, spare = measure(items, step[2])
		self.compact = step[1]
		if natural - spare <= step[3] then room, floor = step[3], step[2] break end
	end
	bar.online:SetShown(not self.compact)
	bar.grouped:SetShown(not self.compact)
	bar.onlineIcon:SetShown(self.compact)
	bar.groupedIcon:SetShown(self.compact)
	self.toolbarItems = items
	if room and natural > room then
		for _, fl in ipairs(FILTERS) do
			bar[fl.kind]:SetWidth(fl.width - (natural - room) * (fl.width - (floor or fl.min)) / spare)
		end
	end
	local used = { [0] = 0 }   -- line -> where its last control ends
	local x, line = 0, 0
	for _, item in ipairs(items) do
		local w = item:GetWidth() or 0
		if not room and x > 0 then
			local unit = w
			if item == bar.profession then   -- with its buttons
				unit = w + GAP + bar.columns:GetWidth()
				if bar.export:IsShown() then unit = unit + GAP + bar.export:GetWidth() end
			end
			if item ~= bar.columns and item ~= bar.export and x + unit > width then x, line = 0, line + 1 end
		end
		item:ClearAllPoints()
		-- by the middle of its line: the controls are not all of one height
		item:SetPoint("LEFT", bar, "TOPLEFT", x, -(line + 0.5) * View.TOOLBAR_LINE)
		used[line] = x + w
		x = x + w + GAP
	end
	-- the count: at the right of the first line, else of the last one, else on a line of its own
	local at = 0
	if used[0] > width - View.COUNT_WIDTH then
		at = line
		if used[line] > width - View.COUNT_WIDTH then at = line + 1 end
	end
	bar.count:ClearAllPoints()
	bar.count:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -GAP, -(at * View.TOOLBAR_LINE + 13))
	self.countLine = at
	self.toolbarLines = max(line, at) + 1
	bar:SetHeight(self.toolbarLines * View.TOOLBAR_LINE)
end

function View:ShowColumnMenu(anchor)
	local model = self:Model()
	local items = {}
	for _, c in ipairs(Model.COLUMNS) do
		if not c.always and Model.ColumnOn(c) then
			items[#items + 1] = { text = L[c.label], checked = model:HasColumn(c.id), keepOpen = true,
				onClick = function() model:ToggleColumn(c.id) model:Save() View:Changed(true) end }
		end
	end
	items[#items + 1] = { text = L["COLUMNS_RESET"], onClick = function()
		model:SetColumns(model:DefaultColumns())
		model:Save()
		View:Changed(true)
	end }
	return Widgets.Menu.Show(anchor, items)
end

-- Chips, selects and their choices follow the model (a filter set elsewhere, the roster changed).
local function syncToolbar(self)
	local f = self.frame
	if not (f and f.toolbar) then return end
	local bar, model = f.toolbar, self:Model()
	bar.online:SetSelected(model.filters.online == true)
	bar.onlineIcon:SetSelected(model.filters.online == true)
	bar.grouped:SetSelected(model.grouped == true)
	bar.groupedIcon:SetSelected(model.grouped == true)
	for _, fl in ipairs(FILTERS) do
		local sel = bar[fl.kind]
		local choices = { { id = View.ALL, text = L[fl.all] } }
		for _, c in ipairs(model:Choices(fl.kind)) do choices[#choices + 1] = { id = c.key, text = c.label, icon = c.icon, classFile = fl.kind == "class" and c.key or nil } end
		sel:SetChoices(choices)
		local want = model.filters[fl.kind]
		if want == nil or not sel:Select(want, true) then sel:Select(View.ALL, true) end
	end
	View:LayoutToolbar()   -- on opening too: the first layout can come before the frame has its size (#568)
end

---------------------------------------------------------------------------------------------------------------------
-- Table
---------------------------------------------------------------------------------------------------------------------
-- While the table is visible the roster follows the server (Roster:Watch): asked for fresh data at most every 15 s and
-- rebuilt after a burst of changes. Idempotent, so OnShow and the first draw cannot count twice.
function View:StartWatch()
	if self.watching or not ns.Roster then return end
	self.watching = true
	ns.Roster:Watch()
end

function View:StopWatch()
	if Widgets.Menu.IsOpen() then Widgets.Menu.Hide() end
	if not self.watching then return end
	self.watching = false
	if ns.Roster then ns.Roster:Unwatch() end
end

-- The player's own like to this member, as a line of the row's tooltip: the locale key by state.
View.LIKE_LINES = { given = "CARD_LIKE_GIVEN", pending = "CARD_LIKE_PENDING" }

local function likeLine(entry)
	local likes = ns.Likes
	if not (likes and likes.StateOf and entry.guid) or entry.notInGuild then return nil end
	return View.LIKE_LINES[likes:StateOf(entry.guid)]
end

-- The tooltip of a row: the name, how many alts a group row hides, and the click.
local function rowTip(row)
	local d = row.data
	if not d then return nil end
	local lines = { d.entry.name or "?" }
	local roleLine = Model.RoleLine(d.entry)
	if roleLine then
		local pictures = {}
		for i, icon in ipairs(Model.RoleIcons(d.entry)) do
			pictures[i] = ns.Assets.IconText(ns.Assets.talentIcons[icon], 14, true, roleColor(d.entry.classFile))
		end
		lines[#lines + 1] = table.concat(pictures, " ") .. " " .. roleLine
	end
	if d.kind == "group" then
		if d.main and d.main ~= d.entry then lines[#lines + 1] = L["ROW_TIP_GROUP_MAIN"]:format(d.main.name or "?") end
		lines[#lines + 1] = L["ROW_TIP_GROUP"]:format(d.count)
	end
	local like = likeLine(d.entry)
	if like then lines[#lines + 1] = L[like] end
	if d.entry.notInGuild and d.entry.altGuild then   -- the cell is narrow: the whole line, and where it comes from (M7.3)
		lines[#lines + 1] = ns.Provenance.AltGuildText(d.entry.altGuild)
		for _, tip in ipairs(ns.Provenance.TipLines(ns.Provenance.AltGuildInfo(d.entry.altGuild))) do lines[#lines + 1] = tip end
	end
	lines[#lines + 1] = L["ROW_TIP_CLICK"]   -- a left click: the card; a right click: the menu
	return lines
end

-- The invisible button over a profession cell (PRO-02): a click opens that member's recipe list; the tooltip says where
-- the profession comes from and how old it is (PRO-01).
function View.ProfessionTip(data, slot)
	local p = data and data.entry and data.entry.professions and data.entry.professions[slot]
	if not p then return nil end
	local lines = { Model.ProfessionText(p) }
	for _, tip in ipairs(ns.Provenance.TipLines(ns.Provenance.ProfessionInfo(p))) do lines[#lines + 1] = tip end
	lines[#lines + 1] = L["PROF_TIP_CLICK"]
	return lines
end

local function profButton(row, i)
	row.profButtons = row.profButtons or {}
	local b = row.profButtons[i]
	if b then return b end
	b = CreateFrame("Button", nil, row)
	b:SetHeight(View.ROW_HEIGHT)
	b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then return View.frame.table:ShowRowMenu(self:GetParent()) end
		local data = self:GetParent().data
		if data and self.slot and ns.RecipeView then ns.RecipeView:OpenFor(data.entry, self.slot) end
	end)
	Widgets.Tooltip.Attach(b, function(self) return View.ProfessionTip(self:GetParent().data, self.slot) end, "RIGHT")
	row.profButtons[i] = b
	return b
end

local function fillProfessionButtons(self, row, data)
	local t, e, used = self.frame.table, data.entry, {}
	for i, col in ipairs(t.columns) do
		local slot = col.id == "prof1" and 1 or (col.id == "prof2" and 2 or nil)
		if slot and ns.RecipeView and e.professions and e.professions[slot] and t.pos then
			local b = profButton(row, i)
			b.slot = slot
			b:ClearAllPoints()
			b:SetPoint("LEFT", row, "LEFT", t.pos[i].x, 0)
			b:SetWidth(max(t.pos[i].w - 4, 1))
			b:Show()
			used[i] = true
		end
	end
	for i, b in pairs(row.profButtons or {}) do
		if not used[i] then b.slot = nil b:Hide() end
	end
end

-- The invisible button over the Security cell of an officer's roster (M21.5): the tooltip of the facts (SPEC-26 §8.2).
function View.SecurityTip(data)
	local M = ns.SecurityModel
	local e = data and data.entry
	if not (M and e and e.guid and not e.notInGuild) then return nil end
	return M.Tip(e.guid, e.short or e.name)
end

local function fillSecurityButton(self, row, data)
	local t, used = self.frame.table, false
	for i, col in ipairs(t.columns) do
		if col.id == "security" and t.pos and data.kind ~= "group" and data.entry and data.entry.guid then
			local b = row.secButton
			if not b then
				b = CreateFrame("Button", nil, row)
				b:SetHeight(View.ROW_HEIGHT)
				b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
				b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				b:SetScript("OnClick", function(btn, button)
					if button == "RightButton" then return View.frame.table:ShowRowMenu(btn:GetParent()) end
					local d = btn:GetParent().data
					if d then View:Select(d) end
				end)
				Widgets.Tooltip.Attach(b, function(btn) return View.SecurityTip(btn:GetParent().data) end, "RIGHT")
				row.secButton = b
			end
			b:ClearAllPoints()
			b:SetPoint("LEFT", row, "LEFT", t.pos[i].x, 0)
			b:SetWidth(max(t.pos[i].w - 4, 1))
			b:Show()
			used = true
		end
	end
	if not used and row.secButton then row.secButton:Hide() end
end

-- The invisible button over the Addon cell: the tooltip of the dot (the state in words, the version).
function View.AddonTip(data)
	local e = data and data.entry
	if not e then return nil end
	return Model.AddonTip(e, View:Model():AddonContext())
end

local function fillAddonButton(self, row, data)
	local t, used = self.frame.table, false
	for i, col in ipairs(t.columns) do
		if col.id == "addon" and t.pos and data.entry and Model.AddonState(data.entry, self:Model():AddonContext()) then
			local b = row.addonButton
			if not b then
				b = CreateFrame("Button", nil, row)
				b:SetHeight(View.ROW_HEIGHT)
				b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
				b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
				b:SetScript("OnClick", function(btn, button)
					if button == "RightButton" then return View.frame.table:ShowRowMenu(btn:GetParent()) end
					local d = btn:GetParent().data
					if d then View:Select(d) end
				end)
				Widgets.Tooltip.Attach(b, function(btn) return View.AddonTip(btn:GetParent().data) end, "RIGHT")
				row.addonButton = b
			end
			b:ClearAllPoints()
			b:SetPoint("LEFT", row, "LEFT", t.pos[i].x, 0)
			b:SetWidth(max(t.pos[i].w - 4, 1))
			b:Show()
			used = true
		end
	end
	if not used and row.addonButton then row.addonButton:Hide() end
end

local function paintRoleIcon(icon, themeId)
	local r, g, b = roleColor(icon.classFile, themeId)
	icon:SetVertexColor(r, g, b, 1)
end

View.PaintRoleIcon = paintRoleIcon   -- the member card draws the same icon

-- The role icons of a member on the two textures made for them (`first`, `first.second`), or nothing: returns whether
-- one is shown. The member card draws its own the same way.
function View.ShowRoleIcons(first, entry)
	local icons = Model.RoleIcons(entry)
	for i, texture in ipairs({ first, first.second }) do
		local icon = icons and icons[i]
		if icon then
			ns.Assets.SetIcon(texture, ns.Assets.talentIcons[icon])   -- filled (owner, 2026-11-28)
			texture.classFile = entry.classFile
			paintRoleIcon(texture)
		end
		texture:SetShown(icon ~= nil)
	end
	return icons ~= nil
end

-- The two textures, hidden: the second one beside the first.
function View.NewRoleIcons(parent, size)
	local textures = {}
	for i = 1, 2 do
		local t = parent:CreateTexture(nil, "ARTWORK")
		t:SetTexture(ns.Assets.textures.icons.path)
		t:SetSize(size, size)
		t:Hide()
		Theme.Call(t, paintRoleIcon)
		textures[i] = t
	end
	textures[2]:SetPoint("LEFT", textures[1], "RIGHT", View.ROLE_GAP, 0)
	textures[1].second = textures[2]
	return textures[1]
end

-- The room the second role icon of a member takes before the name: 0 with one or none.
local function secondIcon(entry)
	local icons = Model.RoleIcons(entry)
	return icons and icons[2] and View.ROLE_ICON + View.ROLE_GAP or 0
end

-- How far the name is pushed right: the +/- slot (when grouped) and the indent of an alt, then the mark (the role icons,
-- or the class square of a member without a role).
local function nameOffset(self, data)
	local slot = self:Model().grouped and View.SLOT or 0
	return slot + (data.depth or 0) * View.INDENT
end

-- One cell: the text of RosterModel.Cell in its colour; the name also moves right of the class mark.
local function renderCell(self, index, id)
	return function(cell, data, row)
		local e = data.entry
		local text, color = Model.Cell(id, e, self.season, id == "addon" and self:Model():AddonContext() or nil)
		cell:SetText(text or "")
		paintCell(cell, color, e)
		-- on the selected row the plain texts are on-secondary-container; the name keeps the class colour
		if color ~= "class" and self.selected ~= nil and e.guid == self.selected then Theme.Text(cell, "on-secondary-container") end
		if id == "name" then
			local t = self.frame.table
			local pos = t.pos and t.pos[index]
			if pos then
				local off = nameOffset(self, data) + 18 + secondIcon(e)
				cell:ClearAllPoints()
				cell:SetWidth(max(pos.w - off - 8, 1))
				cell:SetPoint("LEFT", row, "LEFT", pos.x + off, 0)
			end
		end
	end
end

local NUMERIC = { level = true }

local function tableColumns(self)
	local out = {}
	for i, col in ipairs(self:Model():VisibleColumns()) do
		out[i] = { id = col.id, title = L[col.label], width = col.width, grow = col.grow,
			headIcon = col.headIcon, tip = col.tipKey and L[col.tipKey],   -- locale-key: COL_ADDON_TIP COL_WARNINGS_TIP
			mono = NUMERIC[col.id] or nil, render = renderCell(self, i, col.id) }
	end
	return out
end

local function rowSetup(row)
	row.mark = Widgets.ClassMark(row, 10)
	row.role = View.NewRoleIcons(row, View.ROLE_ICON)
	row.expander = CreateFrame("Button", nil, row)
	row.expander:SetSize(View.EXPANDER, View.ROW_HEIGHT)
	row.expander:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	row.expander.over = Widgets.TrackState(row.expander, Widgets.StateLayer(row.expander, "accent-text", { shape = "circle", layer = "BACKGROUND" }))
	row.expander.icon = Widgets.Icon(row.expander, "chevron_right", 18, "accent-text", "OVERLAY")
	row.expander.icon:SetPoint("CENTER", row.expander, "CENTER", 0, 0)
	row.expander:SetScript("OnClick", function(btn)
		local data = btn:GetParent().data
		if data and data.group then
			View:Model():ToggleExpand(data.group.id)
			View:Changed()
		end
	end)
	row.expander:Hide()
	Widgets.Tooltip.Attach(row, rowTip, "RIGHT")
end

local function rowUpdate(row, data)
	local self = View
	local t = self.frame.table
	local e = data.entry
	local pos1 = t.pos and t.pos[1] or { x = 8 }
	local indent = (data.depth or 0) * View.INDENT
	local grouped = self:Model().grouped
	-- the +/- button of a group (account) row; every row of a grouped table leaves its slot
	if data.kind == "group" then
		row.expander:ClearAllPoints()
		row.expander:SetPoint("LEFT", row, "LEFT", pos1.x + indent - 7, 0)
		ns.Assets.SetIcon(row.expander.icon, data.expanded and "expand_more" or "chevron_right")
		row.expander:SetShown(data.count > 0)
	else
		row.expander:Hide()
	end
	-- before the name, in the class colour of the game: the icons of the member's talents (one or two), else the square
	-- of the class
	local at = pos1.x + indent + (grouped and View.SLOT or 0)
	row.mark:ClearAllPoints()
	row.mark:SetPoint("LEFT", row, "LEFT", at, 0)
	row.role:ClearAllPoints()
	row.role:SetPoint("LEFT", row, "LEFT", at - 2, 0)
	if View.ShowRoleIcons(row.role, e) then
		Widgets.ClearClassMark(row.mark)
	else
		if e.classFile then Widgets.PaintClassMark(row.mark, classColor(e.classFile)) else Widgets.ClearClassMark(row.mark) end
	end
	fillProfessionButtons(self, row, data)
	fillSecurityButton(self, row, data)
	fillAddonButton(self, row, data)
end

function View:Build(f)
	self.frame = f
	buildToolbar(self, f)
	local t = Widgets.DataTable(f, tableColumns(self), {
		rowHeight = View.ROW_HEIGHT, headerHeight = View.HEADER_HEIGHT, pool = View.POOL, maxPool = 80,
		isSelected = function(data) return View.selected ~= nil and data.entry.guid == View.selected end,
		onSort = function(id)
			local m = View:Model()
			m:SetSort(id)
			m:Save()
			View:Changed()
		end,
		onRowClick = function(data) View:Select(data) end,
		member = function(data) return data.entry.guid end,
		rowSetup = rowSetup, rowUpdate = rowUpdate,
		emptyIcon = "list",
		emptyAction = { text = L["ROSTER_CLEAR"], icon = ns.Assets.ActionIcon("ROSTER_CLEAR"), onClick = function() View:ClearFilters() end },
		-- the button only where the search or a filter hides the members
		onRefresh = function(t) if not f.canClear then t.emptyButton:Hide() end end,
	})
	f.table = t
	self.columnsKey = nil
	f:SetScript("OnShow", function() View:StartWatch() View:Changed() end)
	f:SetScript("OnHide", function() View:StopWatch() end)
	f:SetScript("OnSizeChanged", function()
		if ns.MemberCard and ns.MemberCard:IsShown() then ns.MemberCard:Place() ns.MemberCard:Layout() end
		View:Reflow()
	end)
	self:Reflow()
	self:Changed(true)
	if f:IsVisible() then self:StartWatch() end   -- a new frame is shown without an OnShow
end

-- The table gives room to the member card when it sits beside it (Card:Inset): the toolbar and the table end that many
-- pixels before the right edge; the toolbar wraps to what is left.
function View:Reflow()
	local f = self.frame
	if not f or not f.toolbar then return end
	local inset = ns.MemberCard and ns.MemberCard:Inset() or 0
	self.inset = inset
	f.toolbar:ClearAllPoints()
	f.toolbar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.toolbar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, 0)
	self:LayoutToolbar()
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.toolbar, "BOTTOMLEFT", 0, -8)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, 0)
	f.table:Layout()
	f.table:Refresh()   -- Layout puts the cells back where a plain table has them: the name cell moves again
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
-- How many rows the table shows at once.
function View:VisibleRows()
	local t = self.frame and self.frame.table
	return t and t:Capacity() or 0
end

-- The visible columns changed (the column chooser): the table takes the new set.
local function applyColumns(self)
	local model = self:Model()
	local ids = {}   -- the visible ones: a column can come and go with a season or a switch
	for i, c in ipairs(model:VisibleColumns()) do ids[i] = c.id end
	local key = table.concat(ids, ",")
	if key == self.columnsKey then return end
	self.columnsKey = key
	self.frame.table:SetColumns(tableColumns(self))
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local model = self:Model()
	local rows = model:Rows()
	local t = f.table
	self.season = Model.Season()
	applyColumns(self)
	t:SetSortMark(model.sort.key, model.sort.desc)
	local members = #model:Members()
	f.canClear = members > 0 and model:HasFilters() and true or false
	t:SetEmptyText(members == 0 and L["ROSTER_EMPTY"] or L["ROSTER_NO_MATCH"])
	t:SetData(rows)
	-- the characters that match, of all of them: in the grouped view a row is an account, not a character (UI-09)
	f.toolbar.count:SetText(L["ROSTER_COUNT"]:format(model:MatchCount(), members))
	self.drawn = (self.drawn or 0) + 1
end

-- The model changed (a filter, the sort, the data): rebuild the rows and draw; `reset` goes back to the top, otherwise
-- the table keeps its place (a changed row set simply clamps it).
function View:Changed(reset)
	local f = self.frame
	self:Model():Invalidate()
	if f and f.table and reset then f.table.offset = 0 end
	syncToolbar(self)
	self:Redraw()
end

function View:Scroll(delta)
	local t = self.frame and self.frame.table
	if not t then return false end
	local before = t.offset
	t:SetOffset(before + delta)
	return t.offset ~= before
end

-- Takes away the search and every filter (the button of the empty Roster).
function View:ClearFilters()
	self:Model():ClearFilters()
	if ns.Shell and ns.Shell.SetSearchText then ns.Shell:SetSearchText("roster", "") end
	self:Changed(true)
end

function View:SetSearch(text)
	if self:Model():SetSearch(text) then
		if self.frame then self.frame.table.offset = 0 end
		self:Redraw()
	end
end

function View:Select(data)
	if not data then return end
	self.selected = data.entry.guid
	self:Redraw()
	emit("ROSTER_SELECT", data.entry.guid, data.entry)
end

if ns.Shell then
	ns.Shell:RegisterView("roster", {
		label = L["VIEW_ROSTER"], order = 10, search = true,
		build = function(f) View:Build(f) end,
		onSearch = function(text) View:SetSearch(text) end,
	})
end

if ns.addon then
	ns.addon.RosterView = View
	if ns.Bus then
		local function refresh()
			if View.frame and View.frame:IsVisible() then View:Changed() elseif View.model then View.model:Invalidate() end
		end
		ns.Bus:On("ROSTER_UPDATED", refresh)
		ns.Bus:On("THEME_CHANGED", refresh)    -- the colours of the Addon dots are inside the text
		ns.Bus:On("VISION_CHANGED", refresh)
		ns.Bus:On("ACCOUNTS_UPDATED", refresh)
		ns.Bus:On("SEASON_CHANGED", refresh)   -- the column Main spec
		ns.Bus:On("ROLE_ICONS_CHANGED", refresh)   -- the own talents
		ns.Bus:On("ROLE_CHANGED", function()
			local bar = View.frame and View.frame.toolbar
			if not bar then return end
			bar.export:SetShown(exportAllowed())
			View:LayoutToolbar()
		end)
		ns.Bus:On("GUILD_CHANGED", function() View.selected = nil refresh() end)
	end
end
