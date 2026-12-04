-- GroupsFinder: the split page of the M18 finder (SPEC-22 §7.1-§7.5, §7.8, M18.3, M18.4), behind the switch
-- `groupfinder`.
-- Lua 5.1. It adds View.finderPage to UI/Groups.lua, which shows it in place of M9's three pages while the switch is on.
--
-- Left: the role toggles (they filter the list and set the roles of a request; round, in the game's role colours, issue
-- #382), the filters (the kinds and Fits my level as check filters with their icons: nothing ticked shows everything),
-- one dense row per group (activity and levels, leader, role slots, age, Request to join) and, under a row, the request
-- box (one or more roles, message, Send; Enter sends, Esc closes). Right: the side panel of Create group and of the player's own group with its requests
-- (UI/GroupsCreate.lua). A window too narrow for a panel of View.MIN_RIGHT makes the two halves two tabs of the page,
-- *Find* and *My group*, with the number of requests waiting.
-- The frames only draw: what they show and do is UI/GroupsModel.lua.
local ADDON_NAME, ns = ...
ns = ns or {}

local View = ns.GroupsView
if not View then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs = ipairs
local floor, max, min = math.floor, math.max, math.min

View.RIGHT_SHARE = 0.4     -- the side panel takes about 40 % of the page...
View.MIN_RIGHT = 280       -- ...never less than this, else it is not drawn
View.MIN_LEFT = 480        -- the list keeps at least this next to it
View.PANEL_GAP = 12
View.SIDE_TABS = 40        -- the row of Find / My group in a narrow window
View.FINDER_ROW = 44       -- two lines of text and a button of 32
View.AGE_FROM = 580        -- a table this wide has the age in a column of its own; narrower, after the leader's name
View.COL_SLOTS = 152
View.COL_AGE = 80
View.COL_ACTION = 160
View.BUTTON_WIDTH = 150
View.SLOT = 13             -- the picture of one place
View.SLOT_PICTURES = 10    -- the most places drawn one by one (a group of 10)
View.BOX_WIDTH, View.BOX_HEIGHT = 420, 148
View.BOX_WARNING = 34   -- the box's extra height for the no-experience warning (issue #549)

local STATUS_ROW = 20      -- the line under the table for what the last action answered

local function model() return ns.GroupsModel end

local function line(parent, font, token)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	if fs.SetMaxLines then fs:SetMaxLines(1) end
	return fs
end

local function say(self, ok, text)
	self.status.list = { text = text, token = ok and "ok" or "err" }
end

---------------------------------------------------------------------------------------------------------------------
-- The places of a group (rows and the summary of the own group)
---------------------------------------------------------------------------------------------------------------------
View.SLOT_DIM = 0.45   -- a closed row's places

-- White and the role colours need a dark ground: under a light theme, and on the chosen row of a dark one, they would
-- not be seen. So each place of a known role has a dark plate behind it.
local function paintPlace(icon)
	if not icon.role then return end
	ns.Assets.SetSlotIcon(icon, icon.role, icon.taken)
	local r, g, b = 1, 1, 1
	if icon.taken then r, g, b = ns.Assets.RoleColor(icon.role) end
	icon:SetVertexColor(r, g, b, icon.dim and View.SLOT_DIM or 1)
	icon.plate:SetColorTexture(Theme.Color(Theme.IsDark() and "bg" or "text-1"))
end

-- One place of `parent`, `size` points; View.PaintSlot says what it shows.
function View.SlotIcon(parent, size)
	local icon = Widgets.Icon(parent, "role_damage", size, "text-1", "ARTWORK")
	icon.plate = parent:CreateTexture(nil, "BORDER")
	icon.plate:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 1)
	icon.plate:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, -1)
	icon.plate:Hide()
	Theme.Call(icon, paintPlace)   -- again on a change of theme or of colour vision
	return icon
end

-- A place of role `role` (nil: a listing of M9, the role is not known, a person in the colour `token`).
function View.PaintSlot(icon, role, taken, token, dim)
	icon.role, icon.taken, icon.dim = role, taken, dim and true or false
	if role then
		paintPlace(icon)
	else
		ns.Assets.SetIcon(icon, "person", true)
		Theme.Tint(icon, token)
	end
	icon.plate:SetShown(role ~= nil)
	icon:Show()
end

function View.HideSlot(icon)
	icon:Hide()
	icon.plate:Hide()
end

---------------------------------------------------------------------------------------------------------------------
-- A row
---------------------------------------------------------------------------------------------------------------------
local function rowSetup(self, row)
	row.finder = true
	row.mark = Widgets.Icon(row, "group", View.MARK, "text-2", "ARTWORK")
	row.title = line(row, "BodyMedium", "text-1")
	row.leader = line(row, "Small", "text-2")
	row.style = Widgets.Badge(row, "", "neutral")
	row.meta = line(row, "Small", "text-2")
	row.slots = {}
	for i = 1, View.SLOT_PICTURES do
		row.slots[i] = View.SlotIcon(row, View.SLOT)
	end
	row.slotText = line(row, "Small", "text-1")
	row.slotSub = line(row, "Small", "text-2")
	local function button(key, style, action)
		local b = Widgets.Button(row, { text = L[key], style = style, height = Widgets.HEIGHT.small,
			width = View.BUTTON_WIDTH, onClick = function()
				if row.data then action(row.data.id) end
			end })
		-- a button that is off still says why under the mouse
		if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
		return b
	end
	row.request = button("GRPF_REQUEST", "tonal", function(id) self:Ask(id) end)
	-- a tonal button has the colour of the selected row: there it takes a ring
	row.request.edge = Theme.Slice(row.request, "rr_ring_16", "on-secondary-container", "BORDER")
	row.request.edge:SetAllPoints(row.request)
	row.withdraw = button("GRP_WITHDRAW", "outlined", function(id)
		say(self, model().Cancel(id))
		self:Redraw()
	end)
	Widgets.Tooltip.Attach(row.request, function() return row.reason and { row.reason } or nil end, "LEFT")
	row.tag = line(row, "BodyMedium", "accent-text")
	Widgets.Tooltip.Attach(row, function(r) return r.data and model().FinderTip(r.data) or nil end, "LEFT")
end

local function drawSlots(row, data, x, width, ink, faint)
	local slots = model().Slots(data.rec)
	local at, n = 0, 0
	local counts = {}
	if slots.kind == "icons" then
		for _, g in ipairs(slots.groups) do
			for i = 1, g.taken + g.free do
				local icon = row.slots[n + 1]
				if not icon then break end
				n = n + 1
				local taken = i <= g.taken
				icon:ClearAllPoints()
				icon:SetPoint("TOPLEFT", row, "TOPLEFT", x + at, -7)
				View.PaintSlot(icon, g.role, taken, taken and ink or faint, data.status ~= "open")
				at = at + View.SLOT
			end
			at = at + 4
		end
	elseif slots.kind ~= "flex" then
		for _, g in ipairs(slots.groups) do
			-- "counts": taken of the places of the role; "need": how many are wanted
			local number = slots.kind == "counts" and (g.taken .. "/" .. (g.taken + g.free)) or tostring(g.free)
			counts[#counts + 1] = ns.Assets.RoleText(g.role, View.SLOT) .. number
		end
	end
	for i = n + 1, #row.slots do View.HideSlot(row.slots[i]) end

	local first, second = table.concat(counts, " "), slots.count
	if slots.kind == "icons" then first = "" end
	if slots.kind == "flex" then first, second = slots.count, L["GRPF_ANY_ROLE"] end
	if data.status == "full" then second = second .. " - " .. L["GRP_STATUS_FULL"] end
	row.slotText:SetText(first)
	row.slotText:ClearAllPoints()
	row.slotText:SetPoint("TOPLEFT", row, "TOPLEFT", x, -7)
	row.slotText:SetWidth(width)
	Theme.Text(row.slotText, ink)
	row.slotSub:SetText(second)
	row.slotSub:ClearAllPoints()
	row.slotSub:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x, 7)
	row.slotSub:SetWidth(width)
	Theme.Text(row.slotSub, faint)
end

local function rowUpdate(self, holder, row, data)
	local t = holder.table
	local pos = t.pos
	local M = model()
	local selected = t:IsSelected(data)
	local open = data.status == "open"
	local ink = selected and "on-secondary-container" or (open and "text-1" or "text-3")
	local soft = selected and "on-secondary-container" or (open and "text-2" or "text-3")

	-- the first column: the activity and its levels; the leader, the style, the age and the state under it
	local x, width = pos[1].x, max(pos[1].w - 8, 1)
	local name, filled = View.GroupIcon(data.status)
	ns.Assets.SetIcon(row.mark, name, filled)
	Theme.Tint(row.mark, soft)
	row.mark:ClearAllPoints()
	row.mark:SetPoint("TOPLEFT", row, "TOPLEFT", x, -5)
	local indent = View.MARK + 6
	row.title:SetText(L["GRP_ACT_CHOICE"]:format(M.Text(data, "activity"), M.LevelsText(data.rec)))
	row.title:ClearAllPoints()
	row.title:SetPoint("TOPLEFT", row, "TOPLEFT", x + indent, -7)
	row.title:SetWidth(max(width - indent, 1))
	Theme.Text(row.title, ink)

	local under = max(width - indent, 1)
	row.leader:SetText(M.Text(data, "leader"))
	local named = min(row.leader:GetStringWidth() + 2, floor(under * 0.6))
	row.leader:SetWidth(named)
	row.leader:ClearAllPoints()
	row.leader:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x + indent, 7)
	local entry = ns.Roster and ns.Roster:ByGUID(data.rec.author)
	-- the leader's name in the class colour (always written too); on the selected row it takes the row's colour
	if selected or not open then Theme.Text(row.leader, soft) else Widgets.PaintName(row.leader, entry and entry.classFile) end
	local used = named + 8
	local style = M.StyleText(data.rec.ps)
	row.style:SetShown(style ~= nil and under - used > 60)
	if row.style:IsShown() then
		row.style:SetBadge(style, "neutral")
		row.style:ClearAllPoints()
		row.style:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x + indent + used, 5)
		used = used + row.style:GetWidth() + 8
	end
	local action = M.RowAction(data)
	row.meta:SetText(M.Meta(data, nil, not holder.wide))
	row.meta:ClearAllPoints()
	row.meta:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", x + indent + used, 7)
	row.meta:SetWidth(max(under - used, 1))
	Theme.Text(row.meta, (selected or action.line == "") and soft or action.token)

	drawSlots(row, data, pos[2].x, max(pos[2].w - 8, 1), ink, soft)

	-- the last column: Request to join (off with its reason), Withdraw, or a word
	local last = pos[#pos]
	row.reason = action.reason
	row.request:SetShown(action.action == "request")
	if row.request:IsShown() then row.request:SetEnabled(action.enabled) end
	row.request.edge:SetShown(selected == true)
	row.withdraw:SetShown(action.action == "withdraw")
	for _, b in ipairs({ row.request, row.withdraw }) do
		b:ClearAllPoints()
		b:SetPoint("LEFT", row, "LEFT", last.x, 0)
	end
	row.tag:SetText(action.tag or "")
	row.tag:ClearAllPoints()
	row.tag:SetPoint("LEFT", row, "LEFT", last.x + 4, 0)
	Theme.Text(row.tag, selected and "on-secondary-container" or "accent-text")
end

local function finderColumns(wide)
	local function col(id, key, opts)
		opts.id, opts.title = id, key and L[key] or ""
		opts.sortable = key ~= nil
		opts.text = function() return "" end
		opts.render = function(cell) cell:SetText("") end   -- the row draws itself (rowUpdate)
		return opts
	end
	local out = {
		col("activity", "GRP_COL_ACTIVITY", { flex = 1, value = function(row) return row.name end }),
		-- by the places still free
		col("slots", "GRPF_COL_SLOTS", { width = View.COL_SLOTS, value = function(row)
			return row.status == "open" and (row.rec.size - row.rec.have) or nil
		end }),
	}
	if wide then
		out[#out + 1] = col("age", "GRP_COL_AGE", { width = View.COL_AGE, mono = true,
			value = function(row) return -row.rec.created end })
		out[#out].render = nil
		out[#out].text = function(row) return model().Text(row, "age") end
		out[#out].token = function(row) return row.status == "open" and "text-2" or "text-3" end
	end
	out[#out + 1] = col("action", nil, { width = View.COL_ACTION })
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The box of Request to join
---------------------------------------------------------------------------------------------------------------------
local function buildBox(left, self)
	local box = Widgets.Card(left, { fill = "surface-3", shadow = true })
	box:SetSize(View.BOX_WIDTH, View.BOX_HEIGHT)
	box:EnableMouse(true)   -- no click goes through to the rows under it
	box.title = line(box, "BodyMedium", "text-1")
	box.title:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -10)
	box.title:SetPoint("RIGHT", box, "RIGHT", -12, 0)
	box.chips = {}
	box.roles = {}
	for i, choice in ipairs(model().RoleChoices()) do
		-- issue #382: several roles may be asked ("I can tank or heal"); the last one cannot be taken away
		local chip = Widgets.Chip(box, { text = choice.text, icon = choice.icon, hue = choice.hue, onClick = function(c)
			if box.roles[c.id] then
				local n = 0
				for _ in pairs(box.roles) do n = n + 1 end
				if n > 1 then box.roles[c.id] = nil end
			else
				box.roles[c.id] = true
			end
			for _, other in ipairs(box.chips) do other:SetSelected(box.roles[other.id] == true) end
		end })
		chip.id = choice.id
		Widgets.Tooltip.Attach(chip, function() return { choice.text, L["GRPF_ROLES_TIP"] } end)
		box.chips[i] = chip
	end
	box.counter = line(box, "Small", "text-2")
	box.counter:SetJustifyH("RIGHT")
	box.counter:SetWidth(48)
	local function count(text)
		box.counter:SetText(L["GRPF_COUNT"]:format(#(text or ""), ns.Groups.MAX_COMMENT))
	end
	box.message = Widgets.EditBox(box, { dense = true, maxBytes = ns.Groups.MAX_COMMENT, placeholder = L["GRPF_MESSAGE"],
		onChange = count, onEnter = function() self:SendRequest() end })
	box.message:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -66)
	box.message:SetPoint("RIGHT", box, "RIGHT", -68, 0)
	box.counter:SetPoint("LEFT", box.message, "RIGHT", 8, 0)
	box.message.edit:HookScript("OnEscapePressed", function() self:CloseBox() end)
	box.send = Widgets.Button(box, { text = L["GRPF_SEND"], style = "tonal", height = Widgets.HEIGHT.small, width = 110,
		onClick = function() self:SendRequest() end })
	box.send:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -12, 8)
	box.cancel = Widgets.Button(box, { text = L["GRPF_CANCEL"], style = "outlined", height = Widgets.HEIGHT.small, width = 110,
		onClick = function() self:CloseBox() end })
	box.cancel:SetPoint("RIGHT", box.send, "LEFT", -8, 0)
	box.warn = Widgets.Text(box, "Small", "warn", "LEFT")   -- up to two lines
	if box.warn.SetWordWrap then box.warn:SetWordWrap(true) end
	box.warn:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -100)
	box.warn:SetPoint("RIGHT", box, "RIGHT", -12, 0)
	box.warn:SetHeight(30)
	box.warn:Hide()
	box.count = count
	box:SetScript("OnHide", function() box.message:ClearFocus() end)
	box:Hide()
	return box
end

local function holderNow(self)
	local f = self.frame and self.frame.holders.list
	return f and f.ask and f or nil
end

-- The roles of the box: the ones offered now, the chosen ones kept while they stay offered.
local function fillBox(f, choice)
	local box = f.ask
	local offered = {}
	for _, r in ipairs(choice.roles) do offered[r] = true end
	local kept = false
	for r in pairs(box.roles) do
		if offered[r] then kept = true else box.roles[r] = nil end
	end
	if not kept then
		for _, r in ipairs(choice.preselected or { choice.preselect }) do box.roles[r] = true end
	end
	box.title:SetText(choice.title)
	box.warn:SetShown(choice.noxp ~= nil)
	if choice.noxp then Widgets.Say(box.warn, choice.noxp, "warn") end
	box:SetHeight(View.BOX_HEIGHT + (choice.noxp and View.BOX_WARNING or 0))
	local shown = {}
	for _, chip in ipairs(box.chips) do
		chip:SetShown(offered[chip.id] == true)
		chip:SetSelected(box.roles[chip.id] == true)
		if offered[chip.id] then shown[#shown + 1] = chip end
	end
	Widgets.Flow(box, shown, box:GetWidth() - 24, Widgets.HEIGHT.small, 8, 12, 30)
end

-- Places the box under the row it asks for (above it near the bottom), or closes it when the row is gone, off screen or
-- takes no request any more.
local function placeBox(f, self)
	local box = f.ask
	if not self.asking then
		box:Hide()
		return
	end
	local choice, why = model().RequestChoice(self.asking)
	local index, row
	for i, r in ipairs(f.table:VisibleRows()) do
		if r.data.id == self.asking then index, row = i, r end
	end
	if not (choice and row) then
		self.asking, self.selected = nil, nil
		box:Hide()
		if why then say(self, false, why) end
		return
	end
	local width = f.leftWidth or 0
	box:SetWidth(width > 0 and min(View.BOX_WIDTH, width) or View.BOX_WIDTH)
	fillBox(f, choice)
	local height = f.table:GetHeight() or 0
	local under = f.table.headH + 2 + index * View.FINDER_ROW + box:GetHeight()
	box:ClearAllPoints()
	if height <= 0 or under <= height then box:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", 0, 0)
	else box:SetPoint("BOTTOMRIGHT", row, "TOPRIGHT", 0, 0) end
	box:SetFrameLevel((row:GetFrameLevel() or 1) + 20)
	box:Show()
end

-- Request to join on the row of listing `id`: the box opens under it (a second click closes it).
function View:Ask(id)
	local f = holderNow(self)
	if not f then return false end
	if self.asking == id then
		self:CloseBox()
		return false
	end
	if not model().RequestChoice(id) then
		self:Redraw()
		return false
	end
	self.asking, self.selected, self.status.list = id, id, nil
	f.ask.roles = {}
	f.ask.message:SetText("")
	f.ask.count("")
	self:Redraw()
	if f.ask:IsShown() then f.ask.message:SetFocus() end   -- Enter sends, Esc closes
	return f.ask:IsShown()
end

function View:CloseBox()
	local f = holderNow(self)
	self.asking, self.selected = nil, nil
	if f then
		f.ask:Hide()
		self:Redraw()
	end
end

function View:SendRequest()
	local f = holderNow(self)
	if not (f and self.asking and f.ask:IsShown()) then return false end
	local roles = {}
	for _, r in ipairs(ns.Groups.ROLES) do
		if f.ask.roles[r] then roles[#roles + 1] = r end
	end
	local ok, text = model().Request(self.asking, roles, f.ask.message:GetText())
	say(self, ok, text)
	if ok then self.asking, self.selected = nil, nil end
	self:Redraw()
	return ok
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
-- The widths of the two halves for a page `width` points wide: left, right (0: too narrow for the side panel).
function View.Split(width)
	local right = min(floor(width * View.RIGHT_SHARE), width - View.PANEL_GAP - View.MIN_LEFT)
	if right < View.MIN_RIGHT then return width, 0 end
	return width - View.PANEL_GAP - right, right
end

local function place(f, self)
	local width, height = f:GetWidth() or 0, f:GetHeight() or 0
	if width < 100 then width = 1100 end
	local left, right = View.Split(width)
	local narrow = right == 0
	local side = narrow and (self.side or "find") or nil
	f.leftWidth = left
	f.sides:SetShown(narrow)
	if narrow then
		local n = model().ApplicantCount()
		f.sides:SetItems({ { id = "find", text = L["GRPC_TAB_FIND"] },
			{ id = "mine", text = n > 0 and L["GRPC_TAB_MINE_N"]:format(n) or L["GRPC_TAB_MINE"] } }, side)
	end
	local under = narrow and View.SIDE_TABS or 0
	f.left:ClearAllPoints()
	f.left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -under)
	f.left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.left:SetWidth(left)
	f.left:SetShown(side ~= "mine")
	f.right:ClearAllPoints()
	f.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -under)
	f.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.right:SetShown(not narrow or side == "mine")
	if narrow then right = width end
	f.right:SetWidth(right)
	if f.right:IsShown() then
		self:RefreshPanel(f.panel, right, height > 0 and height - under or 0, narrow)
	end

	local used = Widgets.Flow(f.left, f.roles, left, View.CHIP_HEIGHT, 8, 0, 0)
	local row = {}
	for _, chip in ipairs(f.kinds) do row[#row + 1] = chip end
	row[#row + 1] = f.fits
	local top = used + 8
	local under = top + Widgets.Flow(f.left, row, left, View.CHIP_HEIGHT, 8, 0, top) + 8
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f.left, "TOPLEFT", 0, -under)
	f.table:SetPoint("BOTTOMRIGHT", f.left, "BOTTOMRIGHT", 0, STATUS_ROW)
	local wide = left >= View.AGE_FROM
	if wide ~= f.wide then
		f.wide = wide
		f.table:SetColumns(finderColumns(wide))
	else
		f.table:Layout()
	end
end

local function showAll(self)
	model().ShowAll()
	local content = ns.Shell and ns.Shell.content
	if content and content.bar and content.bar.searchField then content.bar.searchField:SetText("") end
	self:Redraw()
end

local function build(f, self)
	f.left = CreateFrame("Frame", nil, f)
	-- the side panel: Create group, or the player's group and its requests (UI/GroupsCreate.lua)
	f.right = Widgets.Card(f, { fill = "surface-2" })
	f.panel = self:BuildPanel(f.right)
	f.sides = Widgets.ChipRow(f, function(id)
		self.side = id
		self:Redraw()
	end)
	f.sides:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.sides:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.roles = {}
	for i, choice in ipairs(model().RoleChoices()) do
		local chip = Widgets.Chip(f.left, { text = choice.text, icon = choice.icon, hue = choice.hue, onClick = function()
			model().ToggleRole(choice.id)
			self:Redraw()
		end })
		chip.id = choice.id
		Widgets.Tooltip.Attach(chip, function() return model().RoleChoices()[i].tip end)
		f.roles[i] = chip
	end
	-- issue #382: the kinds are check filters with their icons, several at once, none ticked = all; no activity select
	f.kinds = {}
	for i, item in ipairs(model().KindChips()) do
		local chip = Widgets.Chip(f.left, { text = item.text, icon = item.icon, filled = true, onClick = function()
			model().ToggleKind(item.id)
			self:Redraw()
		end })
		chip.id = item.id
		Widgets.Tooltip.Attach(chip, function() return { item.text, L["GRPF_KIND_TIP"] } end)
		f.kinds[i] = chip
	end
	f.fits = Widgets.Chip(f.left, { text = L["GRP_FITS"], icon = model().FITS_ICON, filled = true, onClick = function()
		model().SetFits(not model().Filter().fits)
		self:Redraw()
	end })
	Widgets.Tooltip.Attach(f.fits, function() return model().FitsTip() end)
	f.table = Widgets.DataTable(f.left, finderColumns(true), { rowHeight = View.FINDER_ROW, memory = "groups.finder", pool = 12,
		emptyIcon = "group_eye", emptyText = L["GRPF_EMPTY"],
		-- one button, two next steps: switch the filters off, or create a group
		emptyAction = { text = L["GRPC_TITLE"], icon = "group_add", onClick = function()
			if f.canShowAll then showAll(self) else self:StartCreate() end
		end },
		isSelected = function(data) return data.id == self.selected end,
		member = function(data) return data.rec and data.rec.author or nil end,
		rowSetup = function(row) rowSetup(self, row) end,
		rowUpdate = function(row, data) rowUpdate(self, f, row, data) end,
		onRefresh = function(t)
			-- Show all while the filters hide the groups, Create group while the guild has none
			if not (f.canShowAll or f.canCreate) then t.emptyButton:Hide() end
			if f.ask then placeBox(f, self) end
		end })
	f.wide = true
	f.status = line(f.left, "Small", "text-3")
	f.status:SetPoint("BOTTOMLEFT", f.left, "BOTTOMLEFT", 0, 0)
	f.status:SetPoint("RIGHT", f.left, "RIGHT", 0, 0)
	f.ask = buildBox(f.left, self)
	f:SetScript("OnSizeChanged", function() if f.table then self:Redraw() end end)
	f:SetScript("OnHide", function()
		self.asking, self.answer = nil, nil
		f.ask:Hide()
		f.panel.mine.answer:Hide()
	end)
end

local function refresh(f, self)
	local chips = model().KindChips()
	for i, chip in ipairs(f.kinds) do chip:SetSelected(chips[i].on) end
	f.fits:SetSelected(model().Filter().fits)
	for i, choice in ipairs(model().RoleChoices()) do f.roles[i]:SetSelected(choice.on) end
	place(f, self)
	self.shown = model().Rows()
	local empty = model().Empty(self.shown)
	f.canShowAll = empty ~= nil and empty.showAll == true
	f.canCreate = empty ~= nil and empty.create == true
	local button = f.table.emptyButton
	button:SetLabel(f.canShowAll and L["GRPF_SHOW_ALL"] or L["GRPC_TITLE"])
	ns.Assets.SetIcon(button.icon, f.canShowAll and "filter" or "group_add")
	if empty then f.table:SetEmptyText(empty.text) end
	-- the loading mark while the page asks the guild (#556), pulsing unless the animations are off
	local asking = empty ~= nil and empty.asking == true
	if asking ~= f.asking then
		f.asking = asking
		local icon = f.table.emptyIcon
		ns.Assets.SetIcon(icon, asking and "hourglass_top" or "group_eye")
		local pulse = ns.Motion.Pulse(icon)
		if asking then pulse.Start() else pulse.Stop() end
	end
	f.table:SetData(self.shown, true)
	if self.reveal then
		-- a notice asked for a listing: the list scrolls to it
		for i, data in ipairs(f.table:GetData()) do
			if data.id == self.reveal then f.table:SetOffset(i - 1) end
		end
		self.reveal = nil
	end
	local status = self.status.list
	Widgets.Say(f.status, status and status.text, status and status.token or "text-3")
end

View.finderPage = { id = "list", label = "GRP_PAGE_LIST", build = function(f, self)
	-- the help of the page tells the split page, not M9's list
	if ns.Shell then ns.Shell.PAGE_HELP["groups:list"] = "PAGEHELP_GROUPS_FINDER" end
	build(f, self)
end, refresh = refresh }
