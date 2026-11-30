-- GroupsCreate: the right half of the M18 finder (SPEC-22 §3.8, §4.5, §5, §7.6, §7.7; M18.4), behind the switch
-- `groupfinder`. Lua 5.1. UI/GroupsFinder.lua builds the page and places the half; this file fills it.
--
-- Two states. No group listed: *Create group* on one screen (category, activity, role, I lead, size, levels, playstyle,
-- note, the private listing in the game's finder). A group listed: a compact summary (activity, size, places by role,
-- Edit, Delist) and, in the rest of the half, the join requests, the newest first, each with Accept and Decline and an
-- optional message. *Edit* brings the first screen back, filled in. Over both, the band of a proposal (§5).
-- A low window does not clip the form: the mouse wheel (or the button *More below*) moves it block by block, so a menu is
-- never cut by a scroll frame.
-- The frames only draw: what they show and do is UI/GroupsCreateModel.lua. The invitation goes out only from the click on
-- Send (or a click with Shift) of Accept (GRP-07, SPEC-22 §4.5): Enter in that box does not invite.
local ADDON_NAME, ns = ...
ns = ns or {}

local View = ns.GroupsView
if not View then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs = ipairs
local max, min = math.max, math.min
local concat = table.concat

View.PANEL_PAD = 12
View.LABEL = 18            -- the line of a block's name
View.BLOCK_GAP = 10
View.TITLE_ROW = 32        -- the title of the form, with More below at its right
View.HINT = 28             -- two lines of hint over the buttons
View.SELECT_WIDTH = 256    -- the narrowest side panel less its padding
View.CARD_BASE = 88        -- a request: name, role, buttons
View.CARD_MESSAGE = 30     -- two lines of its message
View.CARD_ANSWER = 38      -- more while its answer box is open
View.CARD_GAP = 8
View.REQUEST_HEAD = 24
View.COMPACT = 360         -- a half lower than this shows the summary without its pictures and note (in its tooltip)

local CHIP = Widgets.HEIGHT.small

local function model() return ns.GroupsModel end

local function text(parent, font, token, lines)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	if fs.SetWordWrap then fs:SetWordWrap((lines or 1) > 1) end
	if fs.SetMaxLines then fs:SetMaxLines(lines or 1) end
	if fs.SetJustifyV then fs:SetJustifyV("TOP") end
	return fs
end

local function at(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(max(width, 1)) end
end

local function say(self, ok, line)
	self.status.panel = { text = line, token = ok and "ok" or "err" }
end

-- The right half as it is built, or nil.
local function panelNow(self)
	local f = self.frame and self.frame.holders.list
	return f and f.panel or nil
end

-- A button that says why it is off also under the mouse of a disabled state.
local function explains(button, lines)
	if button.SetMotionScriptsWhileDisabled then button:SetMotionScriptsWhileDisabled(true) end
	Widgets.Tooltip.Attach(button, lines, "LEFT")
end

---------------------------------------------------------------------------------------------------------------------
-- The form's blocks: each fills itself from the info of the form and answers its height (0: not shown)
---------------------------------------------------------------------------------------------------------------------
local function newBlock(parent, label)
	local b = CreateFrame("Frame", nil, parent)
	if label then
		b.label = text(b, "Small", "text-2")
		at(b.label, b, 0, 0)
		b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
		b.label:SetText(L[label])
	end
	return b
end

-- Chips for `items` ({ id, text, icon?, on }) in `block`, from `y` down; onClick(id). Returns the height they take.
local function chips(block, items, width, y, onClick)
	block.chips = block.chips or {}
	block.click = onClick
	local shown = {}
	for i, item in ipairs(items) do
		local c = block.chips[i]
		if not c or c.iconName ~= item.icon then
			if c then c:Hide() end
			c = Widgets.Chip(block, { icon = item.icon, filled = item.icon ~= nil, onClick = function(chip) block.click(chip.id) end })
			block.chips[i] = c
		end
		c.id = item.id
		c:SetLabel(item.text)
		c:SetSelected(item.on)
		c:Show()
		shown[i] = c
	end
	for i = #items + 1, #block.chips do block.chips[i]:Hide() end
	return Widgets.Flow(block, shown, width, CHIP, 8, 0, y)
end

-- The choices of a Select, set only when they change (a redraw would send an open menu back to its top).
local function setChoices(select, choices, value)
	local key = {}
	for i, c in ipairs(choices) do key[i] = tostring(c.id) .. "=" .. c.text end
	key = concat(key, "\n")
	if select.key ~= key then
		select.key = key
		select:SetChoices(choices)
	end
	if value ~= nil then select:Select(value, true) end
end

local function setText(box, value)
	if box:GetText() ~= value then box:SetText(value) end
end

-- A click in the form: change it and draw it again.
local function change(self, fn, ...)
	if not self.form then return end
	fn(self.form, ...)
	self.status.panel = nil
	self:Redraw()
end

local function buildBlocks(create, self)
	local M = model()
	local body = create.view
	local blocks = {}
	local function add(name, label, fill)
		local b = newBlock(body, label)
		b.name, b.fill = name, fill
		blocks[#blocks + 1] = b
		create[name] = b
		return b
	end

	add("category", "GRPC_ACTIVITY", function(b, info, width)
		return View.LABEL + chips(b, info.categories, width, View.LABEL, function(id) change(self, M.SetCategory, id) end)
	end)

	local act = add("activity", nil, function(b, info)
		local y = 0
		b.kind:SetShown(info.kinds ~= nil)
		if info.kinds then
			setChoices(b.kind, info.kinds, self.form.kind)
			at(b.kind, b, 0, y)
			y = y + CHIP + 8
		end
		b.instance:SetShown(info.activities ~= nil)
		b.typed:SetShown(info.text ~= nil)
		if info.activities then
			setChoices(b.instance, info.activities, self.form.act)
			at(b.instance, b, 0, y)
			return y + CHIP
		end
		b.typed:SetPlaceholder(info.text.placeholder)
		setText(b.typed, info.text.value)
		at(b.typed, b, 0, y)
		b.typed:SetPoint("RIGHT", b, "RIGHT", 0, 0)
		return y + Widgets.HEIGHT.dense
	end)
	act.kind = Widgets.Select(act, { width = View.SELECT_WIDTH, rows = 5, onSelect = function(id) change(self, M.SetKind, id) end })
	act.instance = Widgets.Select(act, { width = View.SELECT_WIDTH, rows = 8,
		onSelect = function(id) change(self, M.SetAct, id) end })
	act.typed = Widgets.EditBox(act, { dense = true, maxLetters = ns.Groups.MAX_ACT, onChange = function(value, user)
		if user and self.form then
			M.SetAct(self.form, value)
			self:Redraw()
		end
	end })

	add("role", "GRPC_ROLE", function(b, info, width)
		return View.LABEL + chips(b, info.roles, width, View.LABEL, function(id) change(self, M.SetRole, id) end)
	end)

	local leads = add("leads", nil, function(b, info, width)
		b.switch:SetOn(info.leads.on, true)
		b.switch:SetEnabled(false)   -- it follows the game's group: it tells, it is not a choice
		b.tip = info.leads.tip
		b.note:SetText(info.leads.tip)
		at(b.name, b, 60, 0, width - 60)
		at(b.note, b, 60, 18, width - 60)
		return 48
	end)
	leads.switch = Widgets.Switch(leads, {})
	at(leads.switch, leads, 0, 0)
	explains(leads.switch, function() return { L["GRPC_LEADS"], leads.tip } end)
	leads.name = text(leads, "BodyMedium", "text-1")
	leads.name:SetText(L["GRPC_LEADS"])
	leads.note = text(leads, "Small", "text-2", 2)

	local size = add("size", "GRPC_SIZE", function(b, info, width)
		local y = View.LABEL
		y = y + chips(b, info.sizes, width, y, function(id) change(self, M.SetSize, id) end) + 6
		local flex = info.flex
		b.less:SetShown(flex ~= nil)
		b.more:SetShown(flex ~= nil)
		b.count:SetShown(flex ~= nil)
		if flex then
			at(b.less, b, 0, y)
			b.count:SetText(L["GRPC_N_PLAYERS"]:format(flex.n))
			at(b.count, b, 40, y + 8, 96)
			at(b.more, b, 140, y)
			b.less:SetEnabled(flex.canLess)
			b.more:SetEnabled(flex.canMore)
			y = y + CHIP + 6
		end
		b.looking:SetText(info.looking or "")
		at(b.looking, b, 0, y, width)
		return y + 30
	end)
	size.less = Widgets.IconButton(size, { icon = "minus", dense = true, tooltip = L["GRPC_FEWER"],
		onClick = function() change(self, M.StepFlex, -1) end })
	size.more = Widgets.IconButton(size, { icon = "plus", dense = true, tooltip = L["GRPC_MORE_PLAYERS"],
		onClick = function() change(self, M.StepFlex, 1) end })
	size.count = text(size, "BodyMedium", "text-1")
	size.count:SetJustifyH("CENTER")
	size.looking = text(size, "Small", "text-1", 2)

	local slots = add("slots", "GRPC_SLOTS", function(b, info, width)
		if not info.slots then return 0 end
		local y = View.LABEL
		for i, row in ipairs(info.slots.rows) do
			local line = b.rows[i]
			line.role = row.role
			line.name:SetText(ns.Assets.RoleLabel(row.role, row.text, 14))
			at(line.name, b, 0, y + 8, 96)
			at(line.less, b, 100, y)
			line.count:SetText(tostring(row.n))
			at(line.count, b, 136, y + 8, 32)
			at(line.more, b, 172, y)
			line.less:SetEnabled(row.canLess)
			line.more:SetEnabled(row.canMore)
			y = y + CHIP + 4
		end
		b.left:SetText(info.slots.left == 0 and L["GRPC_SLOTS_PLACED"] or L["GRPC_SLOTS_LEFT"]:format(info.slots.left))
		at(b.left, b, 0, y, width)
		return y + 16
	end)
	slots.rows = {}
	for i, role in ipairs(ns.Groups.ROLES) do
		local line = {}
		line.name = text(slots, "BodyMedium", "text-1")
		line.less = Widgets.IconButton(slots, { icon = "minus", dense = true, tooltip = L["GRPC_SLOT_LESS"],
			onClick = function() change(self, M.MoveSlot, role, -1) end })
		line.count = text(slots, "BodyMedium", "text-1")
		line.count:SetJustifyH("CENTER")
		line.more = Widgets.IconButton(slots, { icon = "plus", dense = true, tooltip = L["GRPC_SLOT_MORE"],
			onClick = function() change(self, M.MoveSlot, role, 1) end })
		slots.rows[i] = line
	end
	slots.left = text(slots, "Small", "text-2")

	local band = add("band", "GRPC_LEVELS", function(b, info)
		setText(b.min, info.min)
		setText(b.max, info.max)
		at(b.min, b, 0, View.LABEL)
		at(b.dash, b, 64, View.LABEL + 10, 16)
		at(b.max, b, 84, View.LABEL)
		b.range:SetText(L["GRPC_BAND_RANGE"]:format(info.band.lo, info.band.hi))
		at(b.range, b, 148, View.LABEL + 10, 100)
		return View.LABEL + Widgets.HEIGHT.dense
	end)
	local function levelBox(key)
		return Widgets.EditBox(band, { width = 56, dense = true, maxLetters = 3, onChange = function(value, user)
			if user and self.form then
				M.SetLevel(self.form, key, value)
				self:Redraw()
			end
		end })
	end
	band.min, band.max = levelBox("min"), levelBox("max")
	band.dash = text(band, "BodyMedium", "text-2")
	band.dash:SetText("-")
	band.range = text(band, "Small", "text-2")

	add("style", "GRPC_STYLE", function(b, info, width)
		return View.LABEL + chips(b, info.styles, width, View.LABEL, function(id) change(self, M.ToggleStyle, id) end)
	end)

	local note = add("note", "GRPC_NOTE", function(b, info)
		b.room = info.room
		setText(b.box, self.form.note or "")
		at(b.box, b, 0, View.LABEL)
		b.box:SetPoint("RIGHT", b, "RIGHT", -56, 0)
		b.count()
		return View.LABEL + Widgets.HEIGHT.dense
	end)
	note.room = ns.Groups.MAX_NOTE
	note.counter = text(note, "Small", "text-2")
	note.counter:SetJustifyH("RIGHT")
	note.counter:SetWidth(48)
	function note.count()
		local length = #(self.form and self.form.note or "")
		note.counter:SetText(L["GRPF_COUNT"]:format(length, note.room))
		Theme.Text(note.counter, length > note.room and "warn" or "text-2")
	end
	note.box = Widgets.EditBox(note, { dense = true, maxLetters = ns.Groups.MAX_NOTE, onChange = function(value, user)
		if not (user and self.form) then return end
		local cut = model().CutBytes(value, note.room)
		self.form.note = cut
		if cut ~= value then note.box:SetText(cut) end
		note.count()
	end })
	note.counter:SetPoint("LEFT", note.box, "RIGHT", 8, 0)

	local game = add("game", nil, function(b, info, width)
		if not info.game then return 0 end
		b.switch:SetOn(info.game.on, true)
		b.name:SetText(L["GRPC_GAME"])
		at(b.name, b, 60, 1, width - 60)
		return CHIP
	end)
	game.switch = Widgets.Switch(game, { onChange = function(on)
		if self.form then self.form.game = on end
	end })
	at(game.switch, game, 0, 0)
	game.name = text(game, "Small", "text-1", 2)
	explains(game.switch, function() return { L["GRPC_GAME"], L["GRP_GAME_TIP_PRIVATE"], L["GRP_GAME_TIP_FRIENDS"] } end)
	return blocks
end

-- Places the blocks from the one the form is scrolled to, as many as the viewport holds (all of them while it has no
-- height yet). The others hide.
local function placeBlocks(create, self, info, width)
	local body = create.view
	local list = {}
	for _, b in ipairs(create.blocks) do
		b:SetWidth(width)
		local height = b.fill(b, info, width) or 0
		b.height = height
		if height > 0 then
			b:SetHeight(height)
			list[#list + 1] = b
		else
			b:Hide()
		end
	end
	local room = body:GetHeight() or 0
	-- the first block from which the rest fits: the form scrolls no further
	local last, sum = #list, 0
	while last >= 1 do
		sum = sum + list[last].height + (sum > 0 and View.BLOCK_GAP or 0)
		if room > 0 and sum > room then break end
		last = last - 1
	end
	create.lastTop = min(last + 1, #list)
	self.formTop = max(1, min(self.formTop or 1, max(create.lastTop, 1)))
	local y, full = 0, false
	for i, b in ipairs(list) do
		local fits = i >= self.formTop and not full and (room <= 0 or i == self.formTop or y + b.height <= room)
		if i >= self.formTop and not fits then full = true end
		b:SetShown(fits)
		if fits then
			at(b, body, 0, y, width)
			y = y + b.height + View.BLOCK_GAP
		end
	end
	create.more:SetShown(create.lastTop > 1)
	create.more:SetLabel(self.formTop < create.lastTop and L["GRPC_MORE_BELOW"] or L["GRPC_BACK_TOP"])
end

-- The wheel, or the button: `step` blocks down (negative: up).
function View:ScrollForm(step)
	local p = panelNow(self)
	if not p then return end
	local last = p.create.lastTop or 1
	self.formTop = max(1, min((self.formTop or 1) + step, last))
	self:Redraw()
end

local function buildCreate(p, self)
	local c = CreateFrame("Frame", nil, p)
	c.icon = Widgets.Icon(c, "group_add", 20, "text-1", "ARTWORK")
	at(c.icon, c, 0, 4)
	c.title = text(c, "H2", "text-1")
	at(c.title, c, 28, 5)
	c.more = Widgets.Button(c, { text = L["GRPC_MORE_BELOW"], style = "text", height = CHIP, onClick = function()
		local last = c.lastTop or 1
		self:ScrollForm((self.formTop or 1) < last and 1 or -last)
	end })
	c.more:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, 0)
	c.title:SetPoint("RIGHT", c.more, "LEFT", -4, 0)
	c.view = CreateFrame("Frame", nil, c)
	c.view:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(View.TITLE_ROW + 6))
	c.view:EnableMouseWheel(true)
	c.view:SetScript("OnMouseWheel", function(_, delta) self:ScrollForm(-delta) end)
	c.blocks = buildBlocks(c, self)
	c.hint = text(c, "Small", "text-2", 2)
	c.submit = Widgets.Button(c, { text = L["GRPC_CREATE"], style = "filled", icon = "group_add", height = CHIP, width = 150,
		onClick = function() self:SubmitForm() end })
	c.cancel = Widgets.Button(c, { text = L["GRPF_CANCEL"], style = "outlined", height = CHIP, width = 90,
		onClick = function() self:CancelForm() end })
	c.foot = CreateFrame("Frame", nil, c)
	c.foot:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
	c.foot:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
	return c
end

-- The hint and the buttons at the bottom; the viewport of the blocks takes what is left of `room`.
local function placeFoot(c, width, room)
	local row = { c.submit }
	if c.cancel:IsShown() then row[2] = c.cancel end
	local buttons = Widgets.Flow(c.foot, row, width, CHIP, 8, 0, View.HINT + 6)
	local height = View.HINT + 6 + buttons
	c.foot:SetHeight(height)
	at(c.hint, c.foot, 0, 0, width)
	c.hint:SetHeight(View.HINT)
	c.view:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, height + 6)
	if room > 0 then c.view:SetHeight(max(room - View.TITLE_ROW - 12 - height, 1)) end
end

local function refreshCreate(c, self, width, room)
	local info = model().FormInfo(self.form)
	self.formInfo = info
	ns.Assets.SetIcon(c.icon, "group_add", true)
	c.title:SetText(info.title)
	c.submit:SetLabel(info.button.text)
	c.submit:SetEnabled(info.button.enabled)
	c.cancel:SetShown(info.cancel)
	Widgets.Say(c.hint, info.hint and info.hint.text, info.hint and info.hint.token or "text-2")
	placeFoot(c, width, room)
	placeBlocks(c, self, info, width)
end

---------------------------------------------------------------------------------------------------------------------
-- The own group: the summary and the requests
---------------------------------------------------------------------------------------------------------------------
local function buildSummary(m, self)
	local s = Widgets.Card(m, { fill = "surface-3" })
	s:EnableMouse(true)
	s.mark = Widgets.Icon(s, "group", 20, "text-1", "ARTWORK")
	s.title = text(s, "BodyMedium", "text-1")
	s.line = text(s, "Small", "text-2")
	s.slots = {}
	for i = 1, View.SLOT_PICTURES do
		s.slots[i] = Widgets.Icon(s, "role_damage", View.SLOT + 3, "text-1", "ARTWORK")
	end
	s.words = text(s, "Small", "text-1", 2)
	s.note = text(s, "Small", "text-2")
	local function button(key, style, icon, width, onClick)
		return Widgets.Button(s, { text = L[key], style = style, icon = icon, height = CHIP, width = width, onClick = onClick })
	end
	s.edit = button("GRPC_EDIT", "tonal", "edit", 96, function() self:EditOwn() end)
	s.delist = button("GRPC_DELIST", "outlined", "group_remove", 110, function()
		say(self, model().Delist())
		self:Redraw()
	end)
	s.again = button("GRPC_NEW", "tonal", "group_add", 150, function() self:NewGroup() end)
	-- M9.8: the game's Group Finder. Its OnClick lists or removes there (SPEC-13 LFG-02).
	s.game = button("GRP_GAME_LIST", "text", nil, 232, function()
		local b = model().GameButton()
		if not b then return end
		say(self, model()[b.action]())
		self:Redraw()
	end)
	explains(s.game, function() local b = model().GameButton() return b and b.tip or nil end)
	Widgets.Tooltip.Attach(s, function() return s.tip end, "LEFT")
	return s
end

local function drawSummary(s, info, width, compact)
	local inner = width - 20
	s.tip = info.tip
	if compact and info.note then
		s.tip = { info.note }
		for _, l in ipairs(info.tip) do s.tip[#s.tip + 1] = l end
	end
	ns.Assets.SetIcon(s.mark, "group", info.full)   -- outlined while listed, filled when full (§7.10)
	at(s.mark, s, 10, 9)
	s.title:SetText(info.title)
	at(s.title, s, 38, 10, inner - 28)
	s.line:SetText(info.line)
	at(s.line, s, 10, 34, inner)
	local y = 52
	local n, x = 0, 10
	if info.slots.kind == "icons" and not compact then
		for _, g in ipairs(info.slots.groups) do
			for i = 1, g.taken + g.free do
				local icon = s.slots[n + 1]
				if not icon then break end
				n = n + 1
				local taken = i <= g.taken
				if g.role then ns.Assets.SetSlotIcon(icon, g.role, taken)
				else ns.Assets.SetIcon(icon, "person", true) end
				Theme.Tint(icon, taken and "text-1" or "text-2")
				icon.role, icon.taken = g.role, taken
				at(icon, s, x, y)
				icon:Show()
				x = x + View.SLOT + 3
			end
			x = x + 6
		end
		y = y + View.SLOT + 7
	end
	for i = n + 1, #s.slots do s.slots[i]:Hide() end
	s.words:SetText(concat(info.words, "   "))
	at(s.words, s, 10, y, inner)
	y = y + (#info.words > 0 and 30 or 0)
	local noted = info.note ~= nil and not compact
	s.note:SetShown(noted)
	if noted then
		s.note:SetText(info.note)
		at(s.note, s, 10, y, inner)
		y = y + 18
	end
	s.edit:SetShown(not info.full)
	s.delist:SetShown(not info.full)
	s.again:SetShown(info.full)
	local game = model().GameButton()
	s.game:SetShown(game ~= nil)
	local row = {}
	if info.full then row[1] = s.again else row[1], row[2] = s.edit, s.delist end
	if game then
		s.game:SetLabel(game.text)
		s.game:SetEnabled(game.enabled)
		row[#row + 1] = s.game
	end
	y = y + 4 + Widgets.Flow(s, row, inner, CHIP, 8, 10, y + 4) + 10
	s:SetHeight(y)
	return y
end

local function newCard(list, self)
	local c = Widgets.Card(list, { fill = "surface-1" })
	c:EnableMouse(true)
	c.name = text(c, "BodyMedium", "text-1")
	c.age = text(c, "Small", "text-2")
	c.age:SetJustifyH("RIGHT")
	c.role = text(c, "Small", "text-1")
	c.message = text(c, "Small", "text-2", 2)
	local function button(key, style, icon, width, onClick)
		return Widgets.Button(c, { text = L[key], style = style, icon = icon, height = CHIP, width = width, onClick = onClick })
	end
	c.accept = button("GRPC_ACCEPT", "tonal", "person_check", 110, function()
		if c.data then self:AnswerRequest(c.data.name, true) end
	end)
	c.decline = button("GRPC_DECLINE", "text", "person_cancel", 110, function()
		if c.data then self:AnswerRequest(c.data.name, false) end
	end)
	explains(c.accept, function() return { L["GRPC_ACCEPT_TIP"] } end)
	explains(c.decline, function() return { L["GRPC_DECLINE_TIP"] } end)
	Widgets.Tooltip.Attach(c, function()
		local r = c.data
		if not r then return nil end
		return { r.short, r.who, r.message }
	end, "LEFT")
	return c
end

-- The box under a request: what the answer does, the message, Send and Cancel.
-- It belongs to the list, not to a card: a new request moves the cards and must not take the keyboard away.
local function buildAnswer(list, self)
	local a = CreateFrame("Frame", nil, list)
	a.hint = text(a, "Small", "text-2", 2)
	a.counter = text(a, "Small", "text-2")
	a.counter:SetJustifyH("RIGHT")
	a.counter:SetWidth(40)
	function a.count(value)
		a.counter:SetText(L["GRPF_COUNT"]:format(#(value or ""), ns.Groups.MAX_ANSWER))
	end
	a.message = Widgets.EditBox(a, { dense = true, maxLetters = ns.Groups.MAX_ANSWER, placeholder = L["GRPF_MESSAGE"],
		onChange = function(value) a.count(value) end,
		onEnter = function()
			-- the invitation goes out from a click only (§4.5): Enter sends a decline, never an accept
			if not self.answer then return end
			if self.answer.accept then
				say(self, true, L["GRPC_PRESS_SEND"])
				self:Redraw()
			else
				self:SendAnswer()
			end
		end })
	a.message.edit:HookScript("OnEscapePressed", function() self:CloseAnswer() end)
	a.send = Widgets.Button(a, { text = L["GRPF_SEND"], style = "tonal", height = CHIP, width = 110,
		onClick = function() self:SendAnswer() end })
	a.cancel = Widgets.Button(a, { text = L["GRPF_CANCEL"], style = "outlined", height = CHIP, width = 110,
		onClick = function() self:CloseAnswer() end })
	a:SetScript("OnHide", function() a.message:ClearFocus() end)
	a:Hide()
	return a
end

local function cardHeight(self, r)
	local h = View.CARD_BASE + (r.message and View.CARD_MESSAGE or 0)
	if self.answer and self.answer.name == r.name then h = h + View.CARD_ANSWER + View.LABEL * 2 end
	return h
end

local function drawCard(c, self, r, width, m)
	local inner = width - 20
	c.data = r
	c.name:SetText(r.short)
	Widgets.PaintName(c.name, r.classFile)   -- the name is always written, the colour only adds to it
	at(c.name, c, 10, 8, inner - 70)
	c.age:SetText(r.age)
	at(c.age, c, width - 74, 9, 64)
	c.role:SetText(ns.Assets.RoleLabel(r.role, model().RoleText(r.role), 14) .. " - " .. r.who)
	at(c.role, c, 10, 28, inner)
	local y = 46
	c.message:SetShown(r.message ~= nil)
	if r.message then
		c.message:SetText(r.message)
		at(c.message, c, 10, y, inner)
		c.message:SetHeight(View.CARD_MESSAGE - 2)
		y = y + View.CARD_MESSAGE
	end
	local open = self.answer and self.answer.name == r.name
	c.accept:SetShown(not open)
	c.decline:SetShown(not open)
	if not open then
		at(c.accept, c, 10, y)
		at(c.decline, c, 128, y)
	else
		local a = m.answer
		a:SetFrameLevel((c:GetFrameLevel() or 1) + 2)
		at(a, c, 10, y, inner)
		a:SetHeight(View.CARD_ANSWER + View.LABEL * 2 + CHIP)
		local key = self.answer.accept and "GRPC_ACCEPT_HINT" or "GRPC_DECLINE_HINT"
		a.hint:SetText(r.canMessage and L[key] or L["GRPC_OLD_ACCORD"])
		at(a.hint, a, 0, 0, inner)
		a.hint:SetHeight(30)
		a.message:SetEnabled(r.canMessage)
		at(a.message, a, 0, 32)
		a.message:SetPoint("RIGHT", a, "RIGHT", -48, 0)
		a.counter:ClearAllPoints()
		a.counter:SetPoint("LEFT", a.message, "RIGHT", 8, 0)
		a.counter:SetShown(r.canMessage)
		at(a.send, a, 0, 32 + Widgets.HEIGHT.dense + 6)
		at(a.cancel, a, 118, 32 + Widgets.HEIGHT.dense + 6)
		a:Show()
	end
end

-- The cards from the first one the list is scrolled to, as many as it holds.
local function placeCards(m, self, width)
	local list = m.list
	local requests = self.requests
	local room = list:GetHeight() or 0
	-- the open box stays in sight
	if self.answer then
		local found
		for i, r in ipairs(requests) do
			if r.name == self.answer.name then found = i end
		end
		if not found then
			self.answer = nil
		elseif found < (self.requestTop or 1) then
			self.requestTop = found
		else
			local used = 0
			local top = found
			while top >= 1 do
				used = used + cardHeight(self, requests[top]) + View.CARD_GAP
				if room > 0 and used - View.CARD_GAP > room then break end
				top = top - 1
			end
			self.requestTop = max(self.requestTop or 1, min(top + 1, found))
		end
	end
	self.requestTop = max(1, min(self.requestTop or 1, max(#requests, 1)))
	if not self.answer then
		m.answer:Hide()
	end
	local y, n, full = 0, 0, false
	for i = self.requestTop, #requests do
		local height = cardHeight(self, requests[i])
		if not full and (room <= 0 or n == 0 or y + height <= room) then
			n = n + 1
			local c = m.cards[n]
			if not c then
				c = newCard(list, self)
				m.cards[n] = c
			end
			at(c, list, 0, y, width)
			c:SetHeight(height)
			drawCard(c, self, requests[i], width, m)
			c:Show()
			y = y + height + View.CARD_GAP
		else
			full = true
		end
	end
	for i = n + 1, #m.cards do
		m.cards[i].data = nil
		m.cards[i]:Hide()
	end
	return n
end

function View:ScrollRequests(step)
	if not panelNow(self) or self.answer then return end
	self.requestTop = max(1, min((self.requestTop or 1) + step, max(#(self.requests or {}), 1)))
	self:Redraw()
end

local function buildMine(p, self)
	local m = CreateFrame("Frame", nil, p)
	m.summary = buildSummary(m, self)
	at(m.summary, m, 0, 0)
	m.head = text(m, "BodyMedium", "text-1")
	m.position = text(m, "Small", "text-2")
	m.position:SetJustifyH("RIGHT")
	m.list = CreateFrame("Frame", nil, m)
	m.list:EnableMouseWheel(true)
	m.list:SetScript("OnMouseWheel", function(_, delta) self:ScrollRequests(-delta) end)
	m.emptyIcon = Widgets.Icon(m.list, "person_add", 32, "text-3", "ARTWORK")
	m.empty = text(m.list, "Body", "text-2", 3)
	m.empty:SetJustifyH("CENTER")
	m.cards = {}
	m.answer = buildAnswer(m.list, self)
	return m
end

local function refreshMine(m, self, rec, width, height)
	local info = model().Summary(rec)
	self.summaryInfo = info
	m.summary:SetWidth(width)
	local top = drawSummary(m.summary, info, width, height > 0 and height < View.COMPACT) + 10
	self.requests = model().Requests(rec)
	-- an answer box that would not fit under the summary takes its place until it closes
	local covered = false
	if self.answer and height > 0 then
		for _, r in ipairs(self.requests) do
			if r.name == self.answer.name and cardHeight(self, r) > height - top - View.REQUEST_HEAD then covered = true end
		end
	end
	m.summary:SetShown(not covered)
	if covered then top = 0 end
	m.head:SetText(L["GRPC_REQUESTS"]:format(#self.requests))
	at(m.head, m, 0, top, width - 80)
	m.list:ClearAllPoints()
	m.list:SetPoint("TOPLEFT", m, "TOPLEFT", 0, -(top + View.REQUEST_HEAD))
	m.list:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 0, 0)
	if height > 0 then m.list:SetHeight(max(height - top - View.REQUEST_HEAD, 1)) end
	local shown = placeCards(m, self, width)
	-- where the list is, while it does not hold them all (the wheel moves it)
	m.position:SetText(shown < #self.requests
		and L["GRPC_POSITION"]:format(self.requestTop, self.requestTop + shown - 1, #self.requests) or "")
	m.position:ClearAllPoints()
	m.position:SetPoint("TOPRIGHT", m, "TOPRIGHT", 0, -(top + 2))
	local empty = #self.requests == 0
	m.emptyIcon:SetShown(empty)
	m.empty:SetShown(empty)
	if empty then
		m.emptyIcon:ClearAllPoints()
		m.emptyIcon:SetPoint("TOP", m.list, "TOP", 0, -8)
		m.empty:SetText(L[info.full and "GRPC_FULL" or "GRPC_NO_REQUESTS"])
		at(m.empty, m.list, 8, 48, width - 16)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The band of a proposal, and the half as a whole
---------------------------------------------------------------------------------------------------------------------
local function buildBanner(p, self)
	local b = Widgets.Card(p, { fill = "surface-3" })
	b.text = text(b, "Small", "text-1", 2)
	local function button(key, style, onClick)
		return Widgets.Button(b, { text = L[key], style = style, height = CHIP, width = 110, onClick = onClick })
	end
	b.review = button("GRPC_REVIEW", "tonal", function() self:ReviewProposal() end)
	b.dismiss = button("GRPC_DISMISS", "text", function()
		model().DismissProposal()
		self:Redraw()
	end)
	b.withdraw = button("GRP_WITHDRAW", "outlined", function()
		model().WithdrawProposal()
		self:Redraw()
	end)
	b.ok = button("GRPC_OK", "outlined", function()
		model().WithdrawProposal()
		self:Redraw()
	end)
	return b
end

local function drawBanner(b, info, width)
	b:SetShown(info ~= nil)
	if not info then return 0 end
	b:SetWidth(width)
	b.text:SetText(info.text)
	at(b.text, b, 10, 8, width - 20)
	b.text:SetHeight(30)
	b.review:SetShown(info.held == true)
	b.dismiss:SetShown(info.held == true)
	b.withdraw:SetShown(not info.held and not info.done)
	b.ok:SetShown(info.done == true)
	local row = {}
	if info.held then row = { b.review, b.dismiss } elseif info.done then row = { b.ok } else row = { b.withdraw } end
	local height = 44 + Widgets.Flow(b, row, width - 20, CHIP, 8, 10, 42) + 8
	b:SetHeight(height)
	return height + 10
end

-- Builds the right half inside `right`.
function View:BuildPanel(right)
	local p = CreateFrame("Frame", nil, right)
	p:SetPoint("TOPLEFT", right, "TOPLEFT", View.PANEL_PAD, -View.PANEL_PAD)
	p:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -View.PANEL_PAD, View.PANEL_PAD)
	p.banner = buildBanner(p, self)
	p.banner:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.create = buildCreate(p, self)
	p.mine = buildMine(p, self)
	p.status = text(p, "Small", "text-2")
	p.status:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
	p.status:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	-- who leads and who is in the group change what the form offers
	p:SetScript("OnEvent", function() self:Redraw() end)
	p:SetScript("OnShow", function(frame)
		frame:RegisterEvent("GROUP_ROSTER_UPDATE")
		frame:RegisterEvent("PARTY_LEADER_CHANGED")
	end)
	p:SetScript("OnHide", function(frame) frame:UnregisterAllEvents() end)
	p:GetScript("OnShow")(p)
	return p
end

-- Draws the half: `width` and `height` are those of the half itself.
function View:RefreshPanel(p, width, height)
	local M = model()
	local inner = width - 2 * View.PANEL_PAD
	-- an Edit of a listing that is gone or full goes back to the summary
	if self.form and self.form.editing then
		local own = M.Own()
		if not own or own.id ~= self.form.editing then self.form = nil end
	end
	if self.draft then
		-- a listing asked by another page (Compose): it takes the half, also over an own listing
		self.form, self.composing, self.draft, self.formTop = M.NewForm(self.draft), true, nil, 1
	end
	local own = M.OwnListing(self.dismissed)
	local editing = self.form and (self.form.editing or self.composing)
	local creating = (editing or not own) and true or false
	if creating and not self.form then self.form, self.formTop = M.NewForm(), 1 end
	if not creating then self.form = nil end

	local top = drawBanner(p.banner, M.ProposalInfo(), inner)
	local status = self.status.panel
	Widgets.Say(p.status, status and status.text, status and status.token or "text-2")
	local bottom = status and 22 or 0
	local room = height > 0 and max(height - 2 * View.PANEL_PAD - top - bottom, 1) or 0
	for _, part in ipairs({ p.create, p.mine }) do
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
		part:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, bottom)
		part:SetWidth(inner)
		if room > 0 then part:SetHeight(room) end
	end
	p.create:SetShown(creating)
	p.mine:SetShown(not creating)
	if creating then
		self.answer = nil
		refreshCreate(p.create, self, inner, room)
	else
		refreshMine(p.mine, self, own, inner, room)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The clicks
---------------------------------------------------------------------------------------------------------------------
-- Create, Save, Replace or Ask the leader.
function View:SubmitForm()
	if not self.form then return false end
	local ok, line, what = model().SubmitForm(self.form)
	say(self, ok, line)
	if ok and what ~= "proposed" then
		self.form, self.composing, self.dismissed, self.requestTop = nil, false, nil, 1
	end
	self:Redraw()
	return ok
end

function View:CancelForm()
	self.form, self.composing, self.status.panel, self.formTop = nil, false, nil, 1
	self:Redraw()
end

-- *Edit* of the own group: the form comes back, filled in.
function View:EditOwn()
	local rec = model().Own()
	if not rec then return false end
	self.form, self.composing, self.status.panel, self.formTop, self.answer = model().EditForm(rec), false, nil, 1, nil
	self:Redraw()
	return true
end

-- *Create another group* over a full one.
function View:NewGroup()
	local rec = model().OwnListing(self.dismissed)
	self.dismissed = rec and rec.id or nil
	self.form, self.composing, self.status.panel, self.formTop = nil, false, nil, 1
	self:Redraw()
end

-- *Review* of a member's proposal: the form comes filled in; only the leader's click on Create lists it.
function View:ReviewProposal()
	local info = model().ProposalInfo()
	if not (info and info.held) then return false end
	self.form, self.composing, self.formTop = model().FormFromProposal(info.p), true, 1
	self.status.panel = nil
	self:Redraw()
	return true
end

-- Accept or Decline of a request: opens its box; a click with Shift answers at once, without a message. Runs in the click.
function View:AnswerRequest(name, accept)
	local p = panelNow(self)
	if not p then return false end
	if ns.Compat.ShiftDown() then
		self.answer = nil
		say(self, model().Answer(name, accept, nil))
		self:Redraw()
		return true
	end
	self.answer, self.status.panel = { name = name, accept = accept }, nil
	local a = p.mine.answer
	a.message:SetText("")
	a.count("")
	self:Redraw()
	if a:IsShown() and a.message.enabled then a.message:SetFocus() end
	return true
end

function View:CloseAnswer()
	self.answer = nil
	self:Redraw()
end

-- Send: the answer with its message. Accept invites here, in the click (GRP-07).
function View:SendAnswer()
	local p = panelNow(self)
	if not (p and self.answer) then return false end
	local ok, line = model().Answer(self.answer.name, self.answer.accept, p.mine.answer.message:GetText())
	say(self, ok, line)
	if ok then self.answer = nil end
	self:Redraw()
	return ok
end

-- The empty list's *Create group*: shows the right half and puts the player on the activity.
function View:StartCreate()
	self.side = "mine"
	self:Redraw()
	local p = panelNow(self)
	if not (p and p.create:IsShown()) then return false end
	self.formTop = 1
	self:Redraw()
	local act = p.create.activity
	if act.instance:IsShown() then act.instance:Open() elseif act.typed:IsShown() then act.typed:SetFocus() end
	return true
end

-- Everything of the right half goes with the guild.
function View:ResetPanel()
	self.form, self.composing, self.dismissed, self.answer, self.side = nil, false, nil, nil, nil
	self.formTop, self.requestTop, self.requests = 1, 1, nil
end

if ns.addon and ns.Bus then ns.Bus:On("PROPOSAL_CHANGED", function() View:Changed() end) end
