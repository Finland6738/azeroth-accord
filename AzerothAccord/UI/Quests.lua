-- QuestsView: the "Quests" page of the Groups destination (M16.4; SPEC-20 §2.3, §7, §8; ui-style §9.9, §9.11). Lua 5.1.
-- Filter chips with their icons (Group by zone, Online, I have it too, Elite or group, Suited to my level, Hide gray)
-- and, at the right of their row, the switch Detailed / Table (issue #383) over one table:
-- Quest (the title, with the marks of elite, suggested group and daily), Level ("Lv 24, ideal 22–26" in the colour of
-- the table of SPEC-20 §7), Zone, Characters (a dot when one of them is online) and Ready, every column sorting, the
-- most characters first. The panel's search box searches the titles. The frames only draw: the rows come from
-- Data/Quests.lua. While the page shows, it tells Data/QuestTitle.lua which rows are on screen, so that only those are
-- asked to the game. Only there while the switch `quests` is on.
--   View.LevelText(row), View.ReadyText(row), View.Marks(row), View.TipLines(row)   plain texts
--   View:Open(), View.Command(input)       /accord quests [text]
--   View:Toggle(key)                       a chip
--   View:Search(text)
--   View:SetPanel(panel), View:Choose(id)  the holders panel (UI/QuestHolders.lua): panel = { Show(panel, row, frame),
--                                          Hide(panel), Inset(panel)?, Place(panel)? }; a second click closes it. Inset is
--                                          the room the table leaves at its right. Without a panel a click does nothing.
--   View:SetMode(mode), View.Mode()        issue #383: "detail" (the default: a click opens the quest's row and shows its
--                                          characters under it, one quest at a time, no panel) or "table" (the panel as
--                                          above); remembered per character (char.questView.tableMode)
--   View.Children(row, description)        the rows under an open quest: one per character, then the footer row
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.QuestsView, ns.modules = View, ns.modules or {}
ns.modules.QuestsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, tostring, max, min = ipairs, tostring, math.max, math.min

View.CHIP_HEIGHT = 32
View.GAP = 12               -- between the chips and the table
View.ROW_HEIGHT = 32
View.MARK_SIZE = 14
View.LEVEL_DELAY = 1        -- after PLAYER_LEVEL_UP the game may still give the old level
View.DETAIL_ROW = 40        -- the rows of the detailed mode: a character's row holds its buttons
View.CHIPS = { byZone = "QUESTS_BY_ZONE", online = "QUESTS_ONLINE", mine = "QUESTS_MINE", group = "QUESTS_GROUP",
	suited = "QUESTS_SUITED", hideGray = "QUESTS_HIDE_GRAY" }
-- the icon before each filter (issue #383; docs/specs/ui-icons.md, prefix questchip)
View.CHIP_ICONS = { byZone = "location_on", online = "sensors", mine = "person", group = "star",
	suited = "person_check", hideGray = "filter_alt" }
-- the marks after a title (Material Symbols already in the atlas)
View.ICONS = { elite = "star", group = "group", daily = "refresh" }

View.selected = nil         -- the quest id the panel shows (table mode)
View.open = nil             -- the quest id opened in the detailed mode
View.panel = nil

local function model() return ns.Quests end
local function enabled() return ns.Features ~= nil and ns.Features.On("quests") end

---------------------------------------------------------------------------------------------------------------------
-- Texts (plain functions, tested offline)
---------------------------------------------------------------------------------------------------------------------
function View.LevelText(row) return L["QUESTS_LEVEL"]:format(row.level, row.low, row.high) end

function View.ReadyText(row)
	if row.ready <= 0 then return "" end
	return L["QUESTS_READY_N"]:format(row.ready)
end

-- The marks of a row, in their order: { { icon, text? } }.
function View.Marks(row)
	local out = {}
	if row.elite then out[#out + 1] = { icon = View.ICONS.elite } end
	if row.group > 1 then out[#out + 1] = { icon = View.ICONS.group, text = tostring(row.group) } end
	if row.daily then out[#out + 1] = { icon = View.ICONS.daily } end
	return out
end

function View.ColourToken(row) return row.colour and ("quest-" .. row.colour) or "text-1" end

-- "detail" or "table" (issue #383).
function View.Mode() return model():State().tableMode and "table" or "detail" end

-- A row of the table that is not a quest: a zone's header, or a row under an open quest.
local function notQuest(row) return row.header ~= nil or row.holder ~= nil or row.footer == true end

-- The rows under an open quest in the detailed mode: one per character of `description` (QuestHolders.Describe), then
-- the footer (Find a group, the note of the quests hidden in a collapsed header).
function View.Children(row, description)
	local out = {}
	local part = false
	for _, h in ipairs(description and description.rows or {}) do
		out[#out + 1] = { holder = h, quest = row }
		if h.part then part = true end
	end
	if description and (description.canFind or part) then
		out[#out + 1] = { footer = true, quest = row, canFind = description.canFind, part = part }
	end
	return out
end

function View.TipLines(row)
	local out = { row.title }
	local function add(text, token) out[#out + 1] = { text = text, token = token or "text-2" } end
	add(View.LevelText(row), View.ColourToken(row))
	if row.band then add(L["QUESTS_BAND_" .. row.band:upper()], View.ColourToken(row)) end
	add(row.zone or L["QUESTS_OTHER"])
	if row.elite then add(L["QUESTS_TIP_ELITE"]) end
	if row.group > 1 then add(L["QUESTS_TIP_GROUP"]:format(row.group)) end
	if row.daily then add(L["QUESTS_TIP_DAILY"]) end
	add(L["QUESTS_TIP_CHARS"]:format(row.count, row.online))
	if row.ready > 0 then add(L["QUESTS_TIP_READY"]:format(row.ready)) end
	if row.mine then add(L["QUESTS_TIP_MINE"], "accent-text") end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The table
---------------------------------------------------------------------------------------------------------------------
-- A header row of "Group by zone" has no sort key, so a sort keeps the zones where they are.
local function key(fn)
	return function(row)
		if notQuest(row) then return nil end
		return fn(row)
	end
end

local function plain(fn)
	return function(row)
		if notQuest(row) then return "" end
		return fn(row)
	end
end

local function hideMarks(row)
	for _, m in ipairs(row.marks or {}) do
		m.icon:Hide()
		m.text:Hide()
	end
end

-- The title, cut short enough to leave room for its marks at the right end of the column.
local function drawTitle(f, cell, data, row)
	hideMarks(row)
	local pos = f.table.pos and f.table.pos[1]
	local width = pos and max(pos.w - 8, 1) or 200
	if data.holder or data.footer then   -- drawn by the row itself (drawChild)
		cell:SetText("")
		return
	end
	if data.header then
		cell:SetWidth(width)
		cell:SetText(data.header)
		Theme.Text(cell, "accent-text")
		return
	end
	local marks = View.Marks(data)
	local used = 0
	for i, mark in ipairs(marks) do
		local m = row.marks[i]
		ns.Assets.SetIcon(m.icon, mark.icon, true)   -- filled on the Groups pages (ui-style §9.10)
		m.text:SetText(mark.text or "")
		m.width = View.MARK_SIZE + (mark.text and (m.text:GetStringWidth() + 2) or 0)
		used = used + m.width + 6
	end
	cell:SetWidth(max(width - used, 1))
	-- the detailed mode: a chevron before the title, closed or open (issue #383)
	local chevron = ""
	if View.Mode() == "detail" then
		chevron = ns.Assets.SurfaceIconText(data.id == View.open and "expand_more" or "chevron_right", 14, true) .. " "
	end
	cell:SetText(chevron .. data.title)
	Theme.Text(cell, "text-1")
	local x = 4
	for i = 1, #marks do
		local m = row.marks[i]
		m.icon:ClearAllPoints()
		m.icon:SetPoint("LEFT", cell, "RIGHT", x, 0)
		m.icon:Show()
		m.text:ClearAllPoints()
		m.text:SetPoint("LEFT", m.icon, "RIGHT", 2, 0)
		m.text:SetShown(marks[i].text ~= nil)
		x = x + m.width + 6
	end
end

local function columns(f)
	local function col(id, title, opts)
		opts.id, opts.title = id, L[title]
		return opts
	end
	return {
		col("quest", "QUESTS_COL_QUEST", { flex = 3, text = function(row) return row.header or row.title or "" end,
			value = key(function(row) return row.title end),
			render = function(cell, data, row) drawTitle(f, cell, data, row) end }),
		-- the colour of the level, and in a colour-vision mode its pips too (ui-style §10.3): never the colour alone
		col("level", "QUESTS_COL_LEVEL", { width = 150,
			text = plain(function(row) return Theme.WithCue(View.ColourToken(row), View.LevelText(row)) end),
			value = key(function(row) return row.level end),
			token = function(row) return row.header and "text-3" or View.ColourToken(row) end }),
		col("zone", "QUESTS_COL_ZONE", { flex = 2, text = plain(function(row) return row.zone or L["QUESTS_OTHER"] end),
			value = key(function(row) return row.zone end), token = function() return "text-2" end }),
		col("chars", "QUESTS_COL_CHARS", { width = 108, mono = true,
			text = plain(function(row) return tostring(row.count) end),
			value = key(function(row) return row.count end),
			render = function(cell, data, row)
				cell:SetText(notQuest(data) and "" or tostring(data.count))
				Theme.Text(cell, "text-1")
				local on = not notQuest(data) and data.online > 0
				if on then
					row.dot:ClearAllPoints()
					row.dot:SetPoint("LEFT", cell, "LEFT", (cell:GetStringWidth() or 0) + 6, 0)
				end
				row.dot:SetShown(on)
			end }),
		col("ready", "QUESTS_COL_READY", { width = 92, text = plain(View.ReadyText),
			value = key(function(row) return row.ready > 0 and row.ready or nil end),
			token = function() return "ok" end }),
	}
end

-- The parts of a row under an open quest (detailed mode): a character, or the footer.
local function setupChild(row)
	local c = CreateFrame("Frame", nil, row)
	c:SetAllPoints(row)
	c:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
	local function text(font, token)
		local fs = Widgets.Text(c, font, token, "LEFT")
		if fs.SetWordWrap then fs:SetWordWrap(false) end
		return fs
	end
	c.name = text("BodyMedium", "text-1")
	c.info = text("Small", "text-2")
	c.state = text("Small", "text-2")
	local H = ns.QuestHolders
	c.whisper = Widgets.Button(c, { icon = ns.Assets.ActionIcon("NEW_WHISPER"), text = L["NEW_WHISPER"], style = "text",
		height = Widgets.HEIGHT.small, width = 96, onClick = function()
			if row.data and row.data.holder and H then H:Whisper(row.data.holder.guid) end
			View:Redraw()
		end })
	c.invite = Widgets.Button(c, { icon = "person_check", text = L["NEW_INVITE"], style = "tonal", height = Widgets.HEIGHT.small,
		width = 112, onClick = function()
			if row.data and row.data.holder and H then H:Invite(row.data.holder.guid) end
			View:Redraw()
		end })
	c.find = Widgets.Button(c, { icon = ns.Assets.ActionIcon("QUESTS_FIND_GROUP"), text = L["QUESTS_FIND_GROUP"],
		style = "tonal", height = Widgets.HEIGHT.small, width = 260, onClick = function()
			if row.data and row.data.quest and H then H:FindGroup(row.data.quest) end
		end })
	c.note = text("Small", "text-3")
	c:Hide()
	row.child = c
end

-- Draws a row under an open quest: a character (name in its class colour, level in the quest's colour, class, online
-- and zone, Ready or Failed; Whisper and Invite), or the footer (Find a group, the note, what the last click answered).
local function drawChild(row, data)
	local c = row.child
	local holder, footer = data.holder, data.footer == true
	c:SetShown(holder ~= nil or footer)
	if not (holder or footer) then return end
	local width = row:GetWidth() or 600
	local indent = 28
	c.name:SetShown(holder ~= nil)
	c.info:SetShown(holder ~= nil)
	c.state:SetShown(holder ~= nil)
	c.whisper:SetShown(holder ~= nil and holder.whisper == true)
	c.invite:SetShown(holder ~= nil and holder.invite == true)
	c.find:SetShown(footer and data.canFind == true)
	c.note:SetShown(footer)
	if footer then
		c.find:ClearAllPoints()
		c.find:SetPoint("LEFT", c, "LEFT", indent, 0)
		local status = ns.QuestHolders and ns.QuestHolders.status
		local note = status and status.text or (data.part and L["QUESTS_HOLDER_PART"]) or ""
		c.note:SetText(note)
		Theme.Text(c.note, status and status.token or "text-3")
		c.note:ClearAllPoints()
		if data.canFind then c.note:SetPoint("LEFT", c.find, "RIGHT", 12, 0)
		else c.note:SetPoint("LEFT", c, "LEFT", indent, 0) end
		c.note:SetPoint("RIGHT", c, "RIGHT", -8, 0)
		return
	end
	local right = 8
	c.invite:ClearAllPoints()
	c.invite:SetPoint("RIGHT", c, "RIGHT", -right, 0)
	if holder.invite then right = right + 112 + 8 end
	c.whisper:ClearAllPoints()
	c.whisper:SetPoint("RIGHT", c, "RIGHT", -right, 0)
	if holder.whisper then right = right + 96 + 8 end
	local room = max(width - indent - right - 8, 60)
	c.name:SetText(holder.name)
	Widgets.PaintName(c.name, holder.classFile)   -- the name is always written, the colour only adds to it
	c.name:ClearAllPoints()
	c.name:SetPoint("TOPLEFT", c, "TOPLEFT", indent, -5)
	c.name:SetWidth(min(room * 0.45, (c.name:GetStringWidth() or 0) + 4))
	local who = {}
	if holder.level then who[#who + 1] = Theme.WithCue(holder.levelToken, L["CARD_LEVEL"]:format(holder.level)) end
	if holder.className then who[#who + 1] = holder.className end
	if holder.account then who[#who + 1] = holder.account end
	c.info:SetText(table.concat(who, " · "))
	c.info:ClearAllPoints()
	c.info:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
	c.info:SetWidth(max(room - (c.name:GetWidth() or 0) - 8, 20))
	local state = { holder.status }
	if holder.failed then state[#state + 1] = L["QUESTS_HOLDER_FAILED"]
	elseif holder.ready then state[#state + 1] = L["QUESTS_HOLDER_READY"] end
	if holder.part then state[#state + 1] = L["QUESTS_HOLDER_PART"] end
	c.state:SetText(table.concat(state, " · "))
	Theme.Text(c.state, holder.failed and "err" or (holder.ready and "ok") or (holder.online and "ok" or "text-3"))
	c.state:ClearAllPoints()
	c.state:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", indent, 5)
	c.state:SetWidth(room)
end

local function setupRow(row)
	setupChild(row)
	row.marks = {}
	for i = 1, 3 do
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(View.MARK_SIZE, View.MARK_SIZE)
		icon:SetTexture(ns.Assets.textures.icons.path)
		Theme.Tint(icon, "text-2")
		icon:Hide()
		local text = Widgets.Text(row, "Small", "text-2", "LEFT")
		text:Hide()
		row.marks[i] = { icon = icon, text = text }
	end
	row.dot = row:CreateTexture(nil, "ARTWORK")
	row.dot:SetSize(8, 8)
	row.dot:SetTexture(ns.Assets.textures.icons.path)
	row.dot:SetTexCoord(ns.Assets.IconCoords("dot", true))
	Theme.Tint(row.dot, "ok")
	row.dot:Hide()
	row:HookScript("OnEnter", function(self)
		if self.data and not notQuest(self.data) then Widgets.Tooltip.Show(self, View.TipLines(self.data), "BOTTOM") end
	end)
	row:HookScript("OnLeave", function() Widgets.Tooltip.Hide() end)
end

---------------------------------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------------------------------
local function shown(f) return f ~= nil and f:IsVisible() == true end

-- Tells the titles which quests are on screen (nil: none).
function View:Report()
	local f = self.frame
	if not ns.QuestTitle or self.drawing then return end
	if not (enabled() and shown(f)) then return ns.QuestTitle:Rows(nil) end
	local ids = {}
	local chosen = self.panel and self.selected or nil
	for _, row in ipairs(f.table:VisibleRows()) do
		if row.data and not notQuest(row.data) then
			ids[#ids + 1] = row.data.id
			if row.data.id == chosen then chosen = nil end
		end
	end
	ids[#ids + 1] = chosen   -- the panel's quest, scrolled out of the table
	ns.QuestTitle:Rows(ids)
end

local function placeChips(f)
	local width = f.chips:GetWidth() or 0
	if width < 100 then width = 700 end
	-- the switch Detailed / Table at the right end of the first row of chips
	local switch = (f.mode and f.mode:GetWidth() or 0) + 12
	local height = max(View.CHIP_HEIGHT, Widgets.Flow(f.chips, f.chips.buttons, max(width - switch, 100), View.CHIP_HEIGHT))
	f.chips:SetHeight(height)
	if f.mode then
		f.mode:ClearAllPoints()
		f.mode:SetPoint("TOPRIGHT", f.chips, "TOPRIGHT", 0, 0)
	end
	local panel = View.panel
	local inset = (View.Mode() == "table" and panel and panel.Inset) and panel:Inset() or 0
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(height + View.GAP))
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, 0)
end

local function refreshPanel(self, page)
	local panel = self.panel
	if not panel then return end
	if View.Mode() ~= "table" then   -- the detailed mode has no panel: the characters are in the table
		self.selected = nil
		panel:Hide()
		return
	end
	local chosen
	for _, row in ipairs(page.rows) do
		if row.id == self.selected then chosen = row end
	end
	if chosen then
		panel:Show(chosen, self.frame)
	else
		self.selected = nil
		panel:Hide()
	end
end

function View:Redraw()
	local f = self.frame
	if not (f and enabled()) then return end
	local page = model():Page()
	self.page = page
	for _, chip in ipairs(f.chips.buttons) do chip:SetSelected(page.state[chip.id]) end
	local mode = View.Mode()
	if f.mode then f.mode:Select(mode) end
	f.table:SetMetrics(mode == "detail" and View.DETAIL_ROW or View.ROW_HEIGHT, View.ROW_HEIGHT)
	refreshPanel(self, page)
	placeChips(f)
	f.table:SetEmptyText(L[page.total == 0 and "QUESTS_EMPTY" or "QUESTS_NO_MATCH"])
	-- the detailed mode: the open quest's characters under its row (one quest at a time)
	local list = page.list
	if mode == "detail" and self.open then
		local found
		list = {}
		for _, row in ipairs(page.list) do
			list[#list + 1] = row
			if row.id == self.open and not row.header then
				found = true
				local d = ns.QuestHolders and ns.QuestHolders.Describe(row, model():PlayerLevel()) or nil
				for _, child in ipairs(View.Children(row, d)) do list[#list + 1] = child end
			end
		end
		if not found then self.open, list = nil, page.list end
	end
	-- the table fills its rows twice while it keeps the place in the list: the titles are told once, at the end
	self.drawing = true
	f.table:SetData(list, true)
	self.drawing = nil
	self:Report()
end

function View:Changed()
	if enabled() and shown(self.frame) then self:Redraw() end
end

local function toTop(self)
	if self.frame then self.frame.table:SetOffset(0) end
end

function View:Toggle(id)
	model():Set(id, not model():State()[id])
	toTop(self)
	self:Redraw()
end

function View:Search(text)
	model():Set("search", text)
	toTop(self)
	self:Redraw()
end

-- The search box of the panel is shared by the views: it shows this page's search while the page does.
local function searchBox()
	local content = ns.Shell and ns.Shell.content
	return content and content.bar.search
end

function View:ShowSearch()
	local box = searchBox()
	if box and ns.Shell.selected == "quests" then box:SetText(model():State().search) end
end

local function hideSearch()
	local box = searchBox()
	local mine = model():State().search
	if box and mine ~= "" and box:GetText() == mine then box:SetText("") end
end

function View:SetPanel(panel)
	self.panel = panel
end

function View:Choose(id)
	if not self.panel then return false end
	if id == self.selected then id = nil end
	self.selected = id
	self:Redraw()
	return true
end

-- Detailed mode: opens quest `id` under its row and closes the one open before (accordion); a second click closes it.
function View:Expand(id)
	if id == self.open then id = nil end
	self.open = id
	if ns.QuestHolders then ns.QuestHolders.status = nil end
	self:Redraw()
	return id ~= nil
end

-- A click on a quest row: it opens under its row (detailed mode) or in the panel (table mode).
function View:Click(id)
	if View.Mode() == "detail" then return self:Expand(id) end
	return self:Choose(id)
end

-- "detail" or "table", remembered per character.
function View:SetMode(mode)
	model():Set("tableMode", mode == "table")
	self.open, self.selected = nil, nil
	if ns.QuestHolders then ns.QuestHolders.status = nil end
	self:Redraw()
end

function View:Open()
	if not (enabled() and ns.Shell) then return false end
	if not ns.Shell:OpenView("quests") then return false end
	self:ShowSearch()
	self:Redraw()
	return true
end

-- /accord quests [text]: the page, with the search filled in when a text follows.
function View.Command(input)
	local text = type(input) == "string" and input:match("^%s*%S+%s+(.-)%s*$") or nil
	if text and text ~= "" then
		model():Set("search", text)
		toTop(View)
	end
	return View:Open()
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
-- While the page is on screen the roster is watched: who is online, the levels.
local function watch(f, on)
	if on and not f.watching then
		f.watching = true
		if ns.Roster then ns.Roster:Watch() end
	elseif not on and f.watching then
		f.watching = false
		if ns.Roster then ns.Roster:Unwatch() end
	end
end

function View:Build(f)
	self.frame = f
	f.chips = CreateFrame("Frame", nil, f)
	f.chips:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.chips:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.chips:SetHeight(View.CHIP_HEIGHT)
	f.chips.buttons = {}
	for i, id in ipairs(model().TOGGLES) do
		-- issue #383: every filter with its icon, all of the same look (the shared chip)
		local chip = Widgets.Chip(f.chips, { text = L[View.CHIPS[id]], icon = View.CHIP_ICONS[id], filled = true,
			onClick = function() View:Toggle(id) end,
			onResize = function() if f.table then placeChips(f) end end })
		chip.id = id
		Widgets.Tooltip.Attach(chip, function() return { L[View.CHIPS[id]], L[View.CHIPS[id] .. "_TIP"] } end)
		f.chips.buttons[i] = chip
	end
	-- the switch of issue #383: the detailed mode (rows that open, the default) or the table with its panel
	f.mode = Widgets.Segmented(f.chips, { { id = "detail", text = L["QUESTS_MODE_DETAIL"] },
		{ id = "table", text = L["QUESTS_MODE_TABLE"] } }, function(id)
			if id ~= View.Mode() then View:SetMode(id) end
		end)
	f.mode:Select(View.Mode())
	Widgets.Tooltip.Attach(f.mode, function() return { L["QUESTS_MODE_TIP"] } end)
	f.table = Widgets.DataTable(f, columns(f), { rowHeight = View.Mode() == "detail" and View.DETAIL_ROW or View.ROW_HEIGHT,
		headerHeight = View.ROW_HEIGHT, pool = 14,
		sort = model():State().sort,
		onSorted = function(id, desc) model():Set("sort", { id = id, desc = desc }) end,
		level = function(row) return row.header and 0 or ((row.holder or row.footer) and 2 or 1) end,
		isSelected = function(row)
			if notQuest(row) or row.id == nil then return false end
			return row.id == (View.Mode() == "detail" and View.open or View.selected)
		end,
		onRowClick = function(row) if not notQuest(row) then View:Click(row.id) end end,
		onRefresh = function() View:Report() end,
		rowSetup = setupRow,
		rowUpdate = function(row, data) drawChild(row, data) end })
	placeChips(f)
	f.chips:SetScript("OnSizeChanged", function()
		if View.panel and View.panel.Place then View.panel:Place() end
		placeChips(f)
	end)
	f:SetScript("OnShow", function() watch(f, true) View:ShowSearch() View:Redraw() end)
	f:SetScript("OnHide", function() watch(f, false) hideSearch() View:Report() end)
	watch(f, true)
	self:ShowSearch()
	self:Redraw()
end

if ns.Shell then
	ns.Shell:RegisterView("quests", { label = L["VIEW_QUESTS"], order = 41, dest = "groups", search = true,
		visible = enabled, onSearch = function(text) View:Search(text) end, build = function(f) View:Build(f) end })
end

if ns.addon then
	ns.addon.QuestsView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("QUESTS_CHANGED", changed)
		ns.Bus:On("QUEST_TITLES_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("SETTINGS_CHANGED", changed)
		ns.Bus:On("VISION_CHANGED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.selected, View.open = nil, nil
			changed()
		end)
	end
	LibStub("AceEvent-3.0"):Embed(View)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not enabled() then return end
			-- the colours follow the connected character's level
			View:RegisterEvent("PLAYER_LEVEL_UP", function()
				ns.Compat.After(View.LEVEL_DELAY, function() View:Changed() end)
			end)
		end)
	end
end
