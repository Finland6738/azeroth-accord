-- Groups: the "Groups" tab, the guild's premade groups panel (SPEC-13 §6.10, M9.7). Lua 5.1.
--
-- Three pages: Groups (the list with its filters and, under it, the chosen listing with Apply or Withdraw), Post a group
-- (the form: Post, Update, Close) and My group (the leader's listing and its applicants, Accept and Decline; and, M9.8,
-- the button that also lists the group privately in the game's own Group Finder or removes it). The frames
-- only draw: what they show and do is UI/GroupsModel.lua, over Data/Groups.lua. Opening the view asks the guild for the
-- open listings (GASK, at most once every 10 minutes). The tab is there only while the switch `groups` is on.
-- With the switch `groupfinder` on (M18, SPEC-22) the three pages give way to one split page, UI/GroupsFinder.lua
-- (View.finderPage): "form" and "mine" then lead to it, and to its half of *Create group* and the player's own group
-- (View.side, which a narrow window shows as a tab of its own).
--   View:ShowPage(id)      "list" | "form" | "mine"
--   View:ShowListing(id)   opens the view on the list with that listing chosen
--   View:ShowMine()        opens the view on the leader's applicants
--   View:Compose(kind, act)  opens the form of a new listing with the kind and the activity written in (M16.5, the Quests
--                          page). Nothing is posted: that stays the player's click on Post a group, which asks first when
--                          an older listing is open. Update and Close come back when the form is left.
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.GroupsView, ns.modules = View, ns.modules or {}
ns.modules.GroupsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring = type, ipairs, pairs, tostring
local max = math.max

View.PAGER_HEIGHT = 44
View.CHIP_HEIGHT = Widgets.HEIGHT.small
View.ROW = 44                 -- a line of the form
View.DETAIL_HEIGHT = 126
View.TICK = 30                -- the ages and the time left move on while the view shows
View.CONFIRM_SECONDS = 8
View.GAME_WIDTH = 240         -- the button of the game's Group Finder on My group (M9.8)

View.pageId = "list"
View.selected = nil           -- the listing chosen in the list
View.role = nil               -- the role chosen for Apply
View.status = {}              -- page id -> { text, token }: what the last action answered

local function model() return ns.GroupsModel end
local function enabled() return ns.Groups ~= nil and ns.Groups.Enabled() end

local function say(self, page, ok, text)
	self.status[page] = { text = text, token = ok and "ok" or "err" }
end

local function showStatus(fs, status)
	Widgets.Say(fs, status and status.text, status and status.token or "text-3")
end

-- The kind chips, placed left to right and wrapping at the width of `bar`; each one is on or off by itself. Returns the
-- height used. (Widgets.Flow: a selected chip is wider by its check, and every redraw places them again.)
local function flowChips(bar, items, onClick)
	bar.buttons = bar.buttons or {}
	local width = bar:GetWidth() or 0
	if width < 100 then width = 700 end
	local shown = {}
	for i, item in ipairs(items) do
		local c = bar.buttons[i]
		if not c then
			c = Widgets.Chip(bar, { onClick = function(chip) bar.click(chip.id) end })
			bar.buttons[i] = c
		end
		c.id = item.id
		c:SetLabel(item.text)
		c:SetSelected(item.on)
		c:Show()
		shown[i] = c
	end
	for i = #items + 1, #bar.buttons do bar.buttons[i]:Hide() end
	bar.click = onClick
	local height = math.max(View.CHIP_HEIGHT, Widgets.Flow(bar, shown, width, View.CHIP_HEIGHT))
	bar:SetHeight(height)
	return height
end

local function oneLine(fs)
	if fs.SetWordWrap then fs:SetWordWrap(false) end
	return fs
end

---------------------------------------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------------------------------------
View.MARK = 18             -- the icon of a group before its kind

-- The owner's icons (2026-11-30): a listed group, a full one (filled), one that left the list.
function View.GroupIcon(status)
	if status == "open" then return "group", false end
	if status == "full" then return "group", true end
	return "group_remove", true
end

local function renderKind(f, cell, row, frame)
	cell:SetText(model().KindText(row.rec.kind))
	Theme.Text(cell, row.status == "open" and "text-1" or "text-3")
	local pos = f.table and f.table.pos and f.table.pos[1]
	if not pos then return end
	cell:ClearAllPoints()
	cell:SetWidth(math.max(pos.w - View.MARK - 6, 1))
	cell:SetPoint("LEFT", frame, "LEFT", pos.x + View.MARK + 4, 0)
	local mark = frame.groupMark
	if not mark then return end
	local name, filled = View.GroupIcon(row.status)
	ns.Assets.SetIcon(mark, name, filled)
	Theme.Tint(mark, row.status == "open" and "text-2" or "text-3")
	mark:ClearAllPoints()
	mark:SetPoint("LEFT", frame, "LEFT", pos.x, 0)
	mark:Show()
end
local function listColumns(f)
	local function col(id, key, opts)
		opts.id, opts.title, opts.sortable = id, key and L[key] or "", key ~= nil
		opts.text = opts.text or function(row) return model().Text(row, id) end
		opts.token = opts.token or function(row) return row.status == "open" and "text-1" or "text-3" end
		return opts
	end
	return {
		col("kind", "GRP_COL_KIND", { width = 96 + View.MARK, value = function(row) return model().KindText(row.rec.kind) end,
			render = function(cell, row, frame) renderKind(f, cell, row, frame) end }),
		col("activity", "GRP_COL_ACTIVITY", { flex = 3 }),
		col("levels", "GRP_COL_LEVELS", { width = 56, mono = true, value = function(row) return row.rec.min end }),
		-- by how many players the group still needs
		col("roles", "GRP_COL_ROLES", { width = 104, value = function(row)
			if row.status ~= "open" then return nil end
			local n = 0
			for _, count in pairs(row.rec.need) do n = n + count end
			return n
		end }),
		col("size", "GRP_COL_SIZE", { width = 48, mono = true, value = function(row) return row.rec.have end }),
		col("leader", "GRP_COL_LEADER", { flex = 2 }),
		col("age", "GRP_COL_AGE", { width = 72, mono = true, value = function(row) return -row.rec.created end }),
		col("left", "GRP_COL_LEFT", { width = 72, mono = true,
			value = function(row) return row.status == "open" and row.rec.ends or nil end }),
		col("state", "GRP_COL_STATE", { flex = 2, token = function(row)
			if row.app or row.mine then return "accent-text" end
			return "text-3"
		end }),
	}
end

local function buildDetail(f, self)
	local d = Widgets.Card(f)
	d:SetHeight(View.DETAIL_HEIGHT)
	d:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	d:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	local function line(font, token, y)
		local fs = oneLine(Widgets.Text(d, font, token, "LEFT"))
		fs:SetPoint("TOPLEFT", d, "TOPLEFT", 14, y)
		fs:SetPoint("RIGHT", d, "RIGHT", -14, 0)
		return fs
	end
	d.title = line("BodyMedium", "text-1", -10)
	d.title:SetPoint("RIGHT", d, "RIGHT", -304, 0)   -- the state of the application sits at its right
	d.info = line("Small", "text-2", -32)
	d.note = line("Small", "text-3", -50)
	d.roles = Widgets.ChipRow(d, function(id) self.role = id end)
	d.roles:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 12)
	d.roles:SetSize(240, Widgets.HEIGHT.small)
	d.comment = Widgets.EditBox(d, { width = 200, dense = true, maxLetters = ns.Groups.MAX_COMMENT, placeholder = L["GRP_COMMENT"] })
	d.comment:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 262, 10)
	d.apply = Widgets.Button(d, { text = L["GRP_APPLY"], style = "filled", dense = true, width = 110, onClick = function()
		say(self, "list", model().Apply(self.selected, self.role, d.comment:GetText()))
		self:Redraw()
	end })
	d.apply:SetPoint("BOTTOMLEFT", d.comment, "BOTTOMRIGHT", 8, 0)
	d.withdraw = Widgets.Button(d, { text = L["GRP_WITHDRAW"], style = "outlined", dense = true, width = 110, onClick = function()
		say(self, "list", model().Withdraw(self.selected))
		self:Redraw()
	end })
	d.withdraw:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 10)
	d.manage = Widgets.Button(d, { text = L["GRP_MANAGE"], style = "tonal", dense = true, width = 160,
		onClick = function() self:ShowPage("mine") end })
	d.manage:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 10)
	d.status = oneLine(Widgets.Text(d, "Small", "text-3", "RIGHT"))
	d.status:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -12)
	d.status:SetWidth(280)
	d:Hide()
	return d
end

local function placeList(f)
	local top = f.kinds:GetHeight() + 8
	-- the second row: the activity, "Fits my level" and the three roles; a narrow window wraps it
	local width = f.kinds:GetWidth() or 0
	if width < 100 then width = 700 end
	local row = { f.activity, f.fits }
	for _, chip in ipairs(f.roles) do row[#row + 1] = chip end
	local under = top + Widgets.Flow(f, row, width, View.CHIP_HEIGHT, 8, 0, top) + 8
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -under)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, f.detail:IsShown() and View.DETAIL_HEIGHT + 8 or 0)
end

local function buildList(f, self)
	f.kinds = CreateFrame("Frame", nil, f)
	f.kinds:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.kinds:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.kinds:SetHeight(View.CHIP_HEIGHT)
	f.kinds:SetScript("OnSizeChanged", function(bar)
		-- only a new width moves the chips: their own height changes while they are placed
		local width = bar:GetWidth()
		if width == bar.width then return end
		bar.width = width
		if f.table then self:Redraw() end
	end)
	f.activity = Widgets.Select(f, { width = 220, onSelect = function(id)
		model().SetActivity(id)
		self:Redraw()
	end })
	f.fits = Widgets.Chip(f, { text = L["GRP_FITS"], icon = model().FITS_ICON, filled = true, onClick = function()
		model().SetFits(not model().Filter().fits)
		self:Redraw()
	end })
	Widgets.Tooltip.Attach(f.fits, function() return model().FitsTip() end)
	-- tank, healer and damage: a toggle each, with its icon; any number of them together
	f.roles = {}
	for i, choice in ipairs(model().RoleChoices()) do
		local chip = Widgets.Chip(f, { text = choice.text, icon = choice.icon, onClick = function()
			model().ToggleRole(choice.id)
			self:Redraw()
		end })
		chip.id = choice.id
		Widgets.Tooltip.Attach(chip, function() return choice.tip end)
		f.roles[i] = chip
	end
	f.detail = buildDetail(f, self)
	f.table = Widgets.DataTable(f, listColumns(f), { emptyIcon = "group_eye", emptyText = L["GRP_EMPTY"],
		emptyAction = { text = L["GRP_PAGE_FORM"], icon = "group_add", onClick = function() self:ShowPage("form") end }, memory = "groups.list",
		onRowClick = function(row) self:Choose(row.id) end,
		member = function(row) return row.rec and row.rec.author or nil end,
		isSelected = function(data) return data.id == self.selected end,
		rowSetup = function(row)
			row.groupMark = Widgets.Icon(row, "group", View.MARK, "text-2", "ARTWORK")
			Widgets.Tooltip.Attach(row, function(r) return r.data and model().TipLines(r.data) or nil end, "LEFT")
		end })
	placeList(f)
end

local function refreshDetail(f, self)
	local d = f.detail
	local info = self.selected and model().Detail(self.selected)
	if not info then
		self.selected = nil
		d:Hide()
		return
	end
	d:Show()
	d.title:SetText(info.title)
	d.info:SetText(info.info)
	d.note:SetText(info.note)
	local known = false
	for _, r in ipairs(info.roles) do
		if r.id == self.role then known = true end
	end
	if not known then self.role = info.preselect end
	d.roles:SetItems(info.roles, self.role)
	d.roles:SetShown(info.canApply)
	d.comment:SetShown(info.canApply)
	d.apply:SetShown(info.canApply)
	d.withdraw:SetShown(info.canWithdraw)
	d.manage:SetShown(info.own and info.row.status == "open")
	local status = self.status.list
	if not status then
		local text = info.hint or info.state
		status = text ~= "" and { text = text, token = info.hint and "text-3" or "accent-text" } or nil
	end
	showStatus(d.status, status)
end

local function refreshList(f, self)
	flowChips(f.kinds, model().KindChips(), function(id)
		model().ToggleKind(id)
		self:Redraw()
	end)
	f.activity:SetChoices(model().ActivityChoices())
	f.activity:Select(model().session.act, true)
	f.fits:SetSelected(model().Filter().fits)
	for i, choice in ipairs(model().RoleChoices()) do f.roles[i]:SetSelected(choice.on) end
	refreshDetail(f, self)
	placeList(f)
	self.shown = model().Rows()
	f.table:SetEmptyText(Widgets.CountedOnly(L["GRP_EMPTY"]))
	f.table:SetData(self.shown, true)
end

-- A click on a row: that listing shows under the table, with the role preselected for it.
function View:Choose(id)
	if self.selected ~= id then
		self.selected, self.role, self.status.list = id, nil, nil
		local f = self.frame and self.frame.holders.list
		if f then f.detail.comment:SetText("") end
	end
	self:Redraw()
end

---------------------------------------------------------------------------------------------------------------------
-- The form
---------------------------------------------------------------------------------------------------------------------
local FIELDS = { "min", "max", "size", "have", "t", "h", "d", "note", "meet" }

local function formValues(f)
	local v = { kind = f.kind:Selected(), duration = f.chosenDuration }
	if v.kind == "dungeon" or v.kind == "raid" then v.act = f.instance:Selected() else v.act = f.actText:GetText() end
	for _, key in ipairs(FIELDS) do v[key] = f.boxes[key]:GetText() end
	return v
end

local function fillForm(f, v)
	f.kind:Select(v.kind, true)
	local isInstance = v.kind == "dungeon" or v.kind == "raid"
	f.instance:SetShown(isInstance)
	f.actText:SetShown(not isInstance)
	if isInstance then
		f.instance:SetChoices(model().ActivityList(v.kind))
		if v.act then f.instance:Select(v.act, true) end
	else
		f.actText:SetText(type(v.act) == "string" and v.act or "")
	end
	for _, key in ipairs(FIELDS) do f.boxes[key]:SetText(v[key] or "") end
	f.chosenDuration = v.duration
	f.duration:Clear()
	for _, s in ipairs(model().DURATIONS) do
		if s == v.duration then f.duration:Select(s) end
	end
end

local function disarm(f)
	f.armed = false
	f.post:SetLabel(L["GRP_POST"])
end

local function buildForm(f, self)
	local function label(key, x, row)
		local fs = oneLine(Widgets.Text(f, "Small", "text-3", "LEFT"))
		fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(row - 1) * View.ROW - 13)
		fs:SetText(L[key])
		return fs
	end
	local function place(region, x, row)
		-- by the middle of the line: a select is 32 high, a field 36
		local inset = math.floor((View.ROW - 4 - (region:GetHeight() or 36)) / 2)
		region:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(row - 1) * View.ROW - inset)
		return region
	end
	f.boxes = {}
	local function box(key, labelKey, x, row, width, letters, labelWidth)
		local fs = label(labelKey, x, row)
		fs:SetWidth(labelWidth - 6)
		if ns.Assets.RoleIcon(key) then   -- a role's field has its icon (ui-style §9.10), in the theme's colour
			Theme.Call(fs, function(region) region:SetText(ns.Assets.RoleLabel(key, L[labelKey])) end)
		end
		f.boxes[key] = place(Widgets.EditBox(f, { width = width, dense = true, maxLetters = letters }), x + labelWidth, row)
		return f.boxes[key]
	end
	local G = ns.Groups
	local kinds = {}
	for i, kind in ipairs(G.KINDS) do kinds[i] = { id = kind, text = model().KindText(kind) } end

	label("GRP_FIELD_KIND", 0, 1)
	f.kind = place(Widgets.Select(f, { width = 150, choices = kinds, onSelect = function(kind)
		self.status.form = nil
		local v, old = model().Defaults(kind), formValues(f)
		v.note, v.meet, v.duration = old.note, old.meet, old.duration or v.duration
		fillForm(f, v)
		self:Redraw()
	end }), 90, 1)
	label("GRP_FIELD_ACTIVITY", 256, 1)
	f.instance = place(Widgets.Select(f, { width = 270, onSelect = function(id)
		local v, old = model().Defaults(f.kind:Selected(), id), formValues(f)
		f.boxes.min:SetText(v.min)
		f.boxes.max:SetText(v.max)
		f.boxes.size:SetText(v.size)
		for _, r in ipairs(ns.Groups.ROLES) do f.boxes[r]:SetText(v[r]) end
		f.chosenDuration = old.duration
	end }), 336, 1)
	f.actText = place(Widgets.EditBox(f, { width = 270, dense = true, maxLetters = G.MAX_ACT }), 336, 1)

	box("min", "GRP_FIELD_MIN", 0, 2, 50, 3, 90)
	box("max", "GRP_FIELD_MAX", 150, 2, 50, 3, 80)
	box("size", "GRP_FIELD_SIZE", 290, 2, 50, 2, 80)
	box("have", "GRP_FIELD_HAVE", 430, 2, 50, 2, 126)
	f.boxes.have:SetPlaceholder(L["GRP_AUTO"])
	box("t", "GRP_FIELD_TANKS", 0, 3, 50, 2, 90)
	box("h", "GRP_FIELD_HEALERS", 150, 3, 50, 2, 80)
	box("d", "GRP_FIELD_DAMAGE", 290, 3, 50, 2, 80)
	box("note", "GRP_FIELD_NOTE", 0, 4, 516, G.MAX_NOTE, 90)
	box("meet", "GRP_FIELD_MEET", 0, 5, 320, G.MAX_MEET, 90)

	label("GRP_FIELD_DURATION", 0, 6)
	local durations = {}
	for i, s in ipairs(model().DURATIONS) do durations[i] = { id = s, text = model().LeftText(s) } end
	f.duration = place(Widgets.Segmented(f, durations, function(s) f.chosenDuration = s end), 90, 6)

	f.post = place(Widgets.Button(f, { text = L["GRP_POST"], style = "filled", dense = true, width = 210, icon = "group_add", onClick = function()
		local ok, text, ask = model().Submit(formValues(f), f.armed)
		if ask then
			f.armed = true
			f.post:SetLabel(L["GRP_POST_CONFIRM"])
			ns.Compat.After(View.CONFIRM_SECONDS, function() disarm(f) end)
		else
			disarm(f)
		end
		say(self, "form", ok, text)
		if ask then self.status.form.token = "warn" end
		self:Redraw()
	end }), 90, 7)
	f.update = Widgets.Button(f, { icon = ns.Assets.ActionIcon("GRP_UPDATE"), text = L["GRP_UPDATE"], style = "tonal", dense = true, width = 110, onClick = function()
		say(self, "form", model().Update(formValues(f), f.original))
		self:Redraw()
	end })
	f.update:SetPoint("LEFT", f.post, "RIGHT", 8, 0)
	f.close = Widgets.Button(f, { text = L["GRP_CLOSE"], style = "outlined", dense = true, width = 150, icon = "group_remove", onClick = function()
		say(self, "form", model().Close())
		self:Redraw()
	end })
	f.close:SetPoint("LEFT", f.update, "RIGHT", 8, 0)
	f.status = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 90, -7 * View.ROW - 4)
	f.status:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	-- Tab only: a listing is posted from a click (SPEC-15, the game's own listing asks for one)
	local order = { f.actText }
	for _, key in ipairs(FIELDS) do order[#order + 1] = f.boxes[key] end
	Widgets.FormKeys(order)
	f.loaded = false
end

-- What was typed stays: the fields are filled the first time, and again when the player's open listing changes.
local function refreshForm(f, self)
	local own = model().Own()
	local id = own and own.id or "none"
	if self.draft then
		-- a new listing asked by another page (Compose): it takes the form's place, also over an open listing
		disarm(f)
		fillForm(f, self.draft)
		self.draft, f.original, f.loaded, f.composing = nil, nil, id, true
	elseif f.loaded ~= id then
		f.composing = false
		local first = f.loaded == false
		f.loaded = id
		if own then
			f.original = model().Values(own)
			fillForm(f, f.original)
		else
			f.original = nil
			if first then fillForm(f, model().Defaults("dungeon")) end
		end
	elseif own and not f.composing then
		-- the group changed (an applicant accepted): the fields the leader did not touch follow it
		local fresh = model().Values(own)
		for _, key in ipairs(FIELDS) do
			if f.boxes[key]:GetText() == f.original[key] then
				f.boxes[key]:SetText(fresh[key])
				f.original[key] = fresh[key]
			end
		end
	end
	local editing = own ~= nil and not f.composing
	f.update:SetShown(editing)
	f.close:SetShown(editing)
	showStatus(f.status, self.status.form or (editing and { text = L["GRP_OWN_HINT"], token = "text-3" }))
end

---------------------------------------------------------------------------------------------------------------------
-- My group
---------------------------------------------------------------------------------------------------------------------
local function applicantColumns()
	local function col(id, key, opts)
		opts.id, opts.title, opts.sortable = id, key and L[key] or "", key ~= nil
		opts.text = opts.text or function(a) return model().ApplicantText(a, id) end
		return opts
	end
	return {
		col("name", "GRP_COL_NAME", { flex = 2, render = function(fs, a)
			fs:SetText(model().ApplicantText(a, "name"))
			Widgets.PaintName(fs, a.classFile)
		end }),
		col("class", "GRP_COL_CLASS", { flex = 1 }),
		col("level", "GRP_COL_LEVEL", { width = 52, mono = true, value = function(a) return a.level end }),
		col("role", "GRP_COL_ROLE", { width = 96, value = function(a) return model().RoleText(a.role) end }),
		col("comment", "GRP_COL_COMMENT", { flex = 3, token = function() return "text-2" end }),
		col("age", "GRP_COL_AGE", { width = 72, mono = true, token = function() return "text-3" end,
			value = function(a) return -a.at end }),
		col("buttons", nil, { width = 232, text = function() return "" end }),
	}
end

local function applicantRow(self, row)
	local function button(key, style, x, action, icon)
		local b = Widgets.Button(row, { text = L[key], style = style, height = Widgets.HEIGHT.small, width = 108, icon = icon, onClick = function()
			if not row.data then return end
			say(self, "mine", model()[action](row.data.applicant))
			self:Redraw()
		end })
		b:SetPoint("RIGHT", row, "RIGHT", x, 0)
		return b
	end
	-- accepting invites to the group (owner's icons, 2026-11-30)
	row.decline = button("GRP_DECLINE", "text", -8, "Decline", "person_cancel")
	row.accept = button("GRP_ACCEPT", "tonal", -120, "Accept", "person_check")
end

local function buildMine(f, self)
	f.title = oneLine(Widgets.Text(f, "BodyMedium", "text-1", "LEFT"))
	f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -4)
	f.title:SetPoint("RIGHT", f, "RIGHT", -150, 0)
	f.info = oneLine(Widgets.Text(f, "Small", "text-2", "LEFT"))
	f.info:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -26)
	f.info:SetPoint("RIGHT", f, "RIGHT", -150, 0)
	f.close = Widgets.Button(f, { text = L["GRP_CLOSE"], style = "outlined", dense = true, width = 160, icon = "group_remove", onClick = function()
		say(self, "mine", model().Close())
		self:Redraw()
	end })
	f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -6)
	-- M9.8: the game's Group Finder. Its OnClick is the only place that lists or removes there (SPEC-13 LFG-02).
	f.game = Widgets.Button(f, { text = L["GRP_GAME_LIST"], style = "tonal", dense = true, width = View.GAME_WIDTH, onClick = function()
		local b = model().GameButton()
		if not b then return end
		say(self, "mine", model()[b.action]())
		self:Redraw()
	end })
	f.game:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
	Widgets.Tooltip.Attach(f.game, function() local b = model().GameButton() return b and b.tip or nil end, "LEFT")
	f.table = Widgets.DataTable(f, applicantColumns(), { emptyIcon = "person_add", emptyText = L["GRP_NO_APPLICANTS"], rowHeight = 36,
		memory = "groups.applicants", member = function(a) return a.guid or a.applicant end,
		rowSetup = function(row)
			applicantRow(self, row)
			Widgets.Tooltip.Attach(row, function(r)
				local a = r.data
				return a and { model().ApplicantText(a, "name"), a.comment and model().ApplicantText(a, "comment") or nil } or nil
			end, "LEFT")
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -50)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.status = oneLine(Widgets.Text(f, "Small", "text-3", "LEFT"))
	f.status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.status:SetPoint("RIGHT", f, "RIGHT", 0, 0)
end

local function refreshMine(f, self)
	local own = model().Own()
	if own then
		local d = model().Detail(own.id)
		f.title:SetText(d.title)
		f.info:SetText(d.info)
		f.table.empty:SetText(L["GRP_NO_APPLICANTS"])
	else
		f.title:SetText(L["GRP_NO_OWN"])
		f.info:SetText("")
		f.table.empty:SetText("")
	end
	f.close:SetShown(own ~= nil)
	local game = model().GameButton()
	f.game:SetShown(game ~= nil)
	if game then
		f.game:SetLabel(game.text)
		f.game:SetEnabled(game.enabled)
	end
	local inset = game and -(150 + View.GAME_WIDTH + 8) or -150
	f.title:SetPoint("RIGHT", f, "RIGHT", inset, 0)
	f.info:SetPoint("RIGHT", f, "RIGHT", inset, 0)
	self.shownApplicants = model().ApplicantRows()
	f.table:SetData(self.shownApplicants, true)
	showStatus(f.status, self.status.mine)
end

---------------------------------------------------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------------------------------------------------
View.pages = {
	{ id = "list", label = "GRP_PAGE_LIST", build = buildList, refresh = refreshList },
	{ id = "form", label = "GRP_PAGE_FORM", build = buildForm, refresh = refreshForm },
	{ id = "mine", label = "GRP_PAGE_MINE", build = buildMine, refresh = refreshMine },
}

-- The pages on show: M9's three, or the split page of the M18 finder.
local function pagesNow()
	if ns.Groups and ns.Groups.FinderOn() and View.finderPage then return { View.finderPage } end
	return View.pages
end

local function pageOf(id)
	for _, p in ipairs(pagesNow()) do
		if p.id == id then return p end
	end
	return nil
end

-- `id`, or the split page for a page the M18 finder does not have.
local function pageFor(id)
	if pageOf(id) then return id end
	local pages = pagesNow()
	return #pages == 1 and pages[1].id or id
end

-- On the split page "form" and "mine" are its right half.
local function sideOf(self, id)
	if (id == "form" or id == "mine") and not pageOf(id) then self.side = "mine" end
end

function View:ShowPage(id)
	sideOf(self, id)
	id = pageFor(id)
	local def = pageOf(id)
	if not def then return false end
	local left = self.pageId ~= id
	if left then self.status = {} end
	self.pageId = id
	local f = self.frame
	if not f then return true end
	-- a composed listing left unposted gives the form back to the open listing
	local form = f.holders.form
	if left and form and form.composing and id ~= "form" and model().Own() then form.composing, form.loaded = false, false end
	if not f.holders[id] then
		local holder = CreateFrame("Frame", nil, f)
		holder:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		holder:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
		f.holders[id] = holder
		def.build(holder, self)
	end
	for pid, holder in pairs(f.holders) do holder:SetShown(pid == id) end
	if ns.Shell then ns.Shell:PageShown("groups", id) end
	self:Redraw()
	return true
end

function View:Redraw()
	local f = self.frame
	if not f then return end
	local holder, def = f.holders[self.pageId], pageOf(self.pageId)
	if holder and def then def.refresh(holder, self) end
end

-- While the view is on screen the roster is watched (who is online decides what is open) and the ages move on.
local function watch(f, on)
	if on and not f.ticker then
		if ns.Roster then ns.Roster:Watch() end
		f.ticker = ns.Compat.NewTicker(View.TICK, function() View:Redraw() end) or true
	elseif not on and f.ticker then
		if ns.Roster then ns.Roster:Unwatch() end
		if type(f.ticker) == "table" then f.ticker:Cancel() end
		f.ticker = nil
	end
end

local function opened(f)
	watch(f, true)
	-- the listings posted while this client was away (SPEC-13 §6.7); the split page says it is asking for a moment
	ns.Groups:Ask()
	if ns.Groups.FinderOn() then
		-- the form of the side waits for the answers once per opening, never again while the player uses it (#556)
		View.formShown = false
		local left = ns.GroupsModel.Asking()
		if left then ns.Compat.After(left + 0.1, function() View:Redraw() end) end
	end
	View:Redraw()
end

function View:Build(f)
	self.frame = f
	f.holders = {}
	f:SetScript("OnShow", function() opened(f) end)
	f:SetScript("OnHide", function() watch(f, false) end)
	self:ShowPage(self.pageId)
	opened(f)
end

function View:Search(text)
	model().SetSearch(text)
	self.side = "find"
	if self.pageId ~= "list" then self:ShowPage("list") else self:Redraw() end
end

function View:Open(page)
	sideOf(self, page)
	page = pageFor(page)
	self.pageId = page
	self.status = {}
	if not (ns.Shell and ns.Shell:OpenView("groups")) then return false end
	return self:ShowPage(page)
end

function View:ShowListing(id)
	if not enabled() then return false end
	if id then
		-- the filters must not hide the listing a notice is about
		model().ResetSession()
		self.selected, self.role = id, nil
		self.reveal, self.side = id, "find"   -- the split page of M18 scrolls to it
	end
	return self:Open("list")
end

function View:ShowMine()
	if not enabled() then return false end
	return self:Open("mine")
end

-- The form of a new listing filled in by another page: `kind`, `act` and, for a quest (issue #383), `levels` = { min, max }
-- (its ideal range), so that only Create is left to press.
function View:Compose(kind, act, levels)
	if not enabled() then return false end
	local values = model().Defaults(kind)
	-- an instance of the table is its mapID (a guild event, SPEC-30 §9.8); any other activity is a text
	if type(act) == "number" and ns.GroupActivities:Get(act) then values.act = act
	else values.act = ns.Groups.CleanText(act, ns.Groups.MAX_ACT) end
	if type(levels) == "table" and levels.min and levels.max then
		values.min, values.max, values.levels = tostring(levels.min), tostring(levels.max), true
	end
	self.draft = values
	return self:Open("form")
end

-- The refresh button (#569): the listings are asked for at once. The page is redrawn by the shell, never opened again,
-- so the form of the side stays as the player left it (#556).
function View:Ask()
	ns.Groups:Ask(true)
	local left = ns.Groups.FinderOn() and ns.GroupsModel.Asking()
	if left then ns.Compat.After(left + 0.1, function() View:Redraw() end) end
end

-- A listing, an application or the roster changed: the badge, and the page when it is on screen.
function View:Changed()
	if not enabled() then return end
	if ns.Shell then ns.Shell:UpdateBadges() end
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

if ns.Shell then
	ns.Shell:RegisterView("groups", { label = L["VIEW_GROUPS"], order = 40, search = true, visible = enabled,
		badge = function() return enabled() and model().ApplicantCount() or 0 end,
		onSearch = function(text) View:Search(text) end, build = function(f) View:Build(f) end,
		onRefresh = function() View:Ask() end, redraw = function() View:Redraw() end,
		-- the three pages are tabs of the Events destination (id `groups`) (M13.7); the applicants waiting are on "My groups"
		pages = function()
			local list = {}
			for i, p in ipairs(pagesNow()) do list[i] = { id = p.id, label = L[p.label] } end
			return list
		end,
		page = function() return pageFor(View.pageId) end, showPage = function(id) View:ShowPage(id) end,
		pageBadge = function(id)
			local mine = id == "mine" or (ns.Groups.FinderOn() and id == "list")
			return mine and enabled() and model().ApplicantCount() or 0
		end })
end

if ns.addon then
	ns.addon.GroupsView = View
	if ns.Bus then
		ns.Bus:On("GROUPS_CHANGED", function() View:Changed() end)
		ns.Bus:On("APPLICANTS_CHANGED", function() View:Changed() end)
		ns.Bus:On("ROSTER_UPDATED", function() View:Changed() end)
		ns.Bus:On("THEME_CHANGED", function() View:Changed() end)   -- the role icons in the texts take the new colour
		ns.Bus:On("GUILD_CHANGED", function()
			View.selected, View.role, View.status = nil, nil, {}
			View.asking, View.reveal, View.draft = nil, nil, nil
			if View.ResetPanel then View:ResetPanel() end
			local form = View.frame and View.frame.holders.form
			if form then form.loaded = false end
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
ns.Pages.Register("groups.mine", function() return ns.GroupsView and ns.GroupsView:ShowMine() end)
ns.Pages.Register("groups.listing", function(id) return ns.GroupsView and ns.GroupsView:ShowListing(id) end)
