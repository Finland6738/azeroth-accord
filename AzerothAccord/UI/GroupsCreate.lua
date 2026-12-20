-- GroupsCreate: the right half of the M18 finder (SPEC-22 §3.8, §4.5, §5, §7.6, §7.7; M18.4), behind the switch
-- `groupfinder`. Lua 5.1. UI/GroupsFinder.lua builds the page and places the half; this file fills it.
--
-- Two states. No group listed: *Create group* on one screen (category, activity, role, size, levels, playstyle, note,
-- the private listing in the game's finder). A group listed: a compact summary (activity, size, places by role, Edit,
-- Delist) and, in the rest of the half, the join requests, the newest first, each with Accept and Decline and an optional
-- message. *Edit* brings the first screen back, filled in.
-- The form never scrolls. Where it does not fit with the names of its blocks it loses the title, then it turns compact:
-- no names (the tooltips keep them), role and levels on one row, round playstyle buttons, the game's finder as a round
-- button beside Create (owner, 2026-11-30).
-- The frames only draw: what they show and do is UI/GroupsCreateModel.lua. The invitation goes out only from the click on
-- Send (or a click with Shift) of Accept (GRP-07, SPEC-22 §4.5): Enter in that box does not invite.
local ADDON_NAME, ns = ...
ns = ns or {}

local View = ns.GroupsView
if not View then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, tostring = ipairs, pairs, tostring
local floor, max, min = math.floor, math.max, math.min
local concat = table.concat

View.PANEL_PAD = 12
View.LABEL = 18            -- the line of a block's name
View.BLOCK_GAP = 10        -- between two blocks with their names, at most...
View.MIN_GAP = 6           -- ...and at least
View.COMPACT_GAP = 6       -- between two rows of the compact form, at most...
View.COMPACT_MIN_GAP = 2   -- ...and at least
View.TITLE_ROW = 32        -- the title of the form
View.ROUND = 36            -- a round button of the form; Widgets.HEIGHT.small in the compact one
View.ONE_ROW = 440         -- a compact form at least this wide has the activity beside the category
View.SELECT_WIDTH = 256    -- the narrowest side panel less its padding
View.PAIR = 300            -- a form at least this wide has the activity beside the category (issue #382)
View.CATEGORY_SHARE = 0.36 -- the category's part of that row...
View.CATEGORY_MIN, View.CATEGORY_MAX = 112, 170   -- ...between these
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
-- The form's blocks: each fills itself from the info of the form for `width`, with its name or compact, and answers its
-- height (0: not shown)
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

-- Shows the block's name and answers where its content starts.
local function head(b, compact)
	if not b.label then return 0 end
	b.label:SetShown(not compact)
	return compact and 0 or View.LABEL
end

-- Chips for `items` ({ id, text, icon?, on, enabled?, tip? }) in `block`; onClick(id). `opts`: round, size. Labelled
-- chips and round ones live in their own pool, so a block can change shape. Returns the chips shown.
local function chips(block, items, opts, onClick)
	local key = opts.round and ("round" .. opts.size) or "chips"
	block.pools = block.pools or {}
	local pool = block.pools[key] or {}
	block.pools[key] = pool
	for name, other in pairs(block.pools) do
		if name ~= key then for _, c in ipairs(other) do c:Hide() end end
	end
	block.chips, block.click = pool, onClick
	local shown = {}
	for i, item in ipairs(items) do
		local c = pool[i]
		-- a chip in a role's colour (issue #382) is one of its own
		if not c or c.iconName ~= item.icon or (c.hue ~= nil) ~= (item.hue ~= nil) then
			if c then c:Hide() end
			c = Widgets.Chip(block, { icon = item.icon, filled = item.icon ~= nil, round = opts.round, height = opts.size,
				hue = item.hue, onClick = function(chip) block.click(chip.id) end })
			if item.tip then explains(c, function(chip) return chip.tip end) end
			pool[i] = c
		end
		c.id, c.tip = item.id, item.tip
		c:SetLabel(item.text)
		c:SetEnabled(item.enabled ~= false)
		c:SetSelected(item.on)
		c:Show()
		shown[i] = c
	end
	for i = #items + 1, #pool do pool[i]:Hide() end
	return shown
end

-- Places `list` in a row from (x, y) with `gap` between them; returns the width they take.
local function inRow(block, list, x, y, gap)
	local used = 0
	for _, c in ipairs(list) do
		at(c, block, x + used, y)
		used = used + (c:GetWidth() or 0) + gap
	end
	return max(used - gap, 0)
end

local function chosenText(items)
	for _, item in ipairs(items) do
		if item.on then return item.text end
	end
	return ""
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

local function gameTip() return { L["GRPC_GAME"], L["GRP_GAME_TIP_PRIVATE"], L["GRP_GAME_TIP_FRIENDS"] } end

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

	local category = add("category", "GRPC_ACTIVITY", function(b, info, width, compact)
		local y = head(b, compact)
		setChoices(b.select, info.categories, self.form.category)
		b.select:SetWidth(max(width, 1))
		at(b.select, b, 0, y)
		return y + CHIP
	end)
	category.select = Widgets.Select(category, { width = View.SELECT_WIDTH,
		onSelect = function(id) change(self, M.SetCategory, id) end })

	-- the detailed kind (Other) and the instance, or the typed activity: side by side, as wide as the block (issue #382);
	-- beside the category (b.top: under the category's name) where the form is wide enough
	local act = add("activity", nil, function(b, info, width, compact)
		local x, y = 0, compact and 0 or (b.top or 0)
		b.kind:SetShown(info.kinds ~= nil)
		if info.kinds then
			setChoices(b.kind, info.kinds, self.form.kind)
			local kindWidth = max(96, min(floor(width * 0.4), 150))
			b.kind:SetWidth(kindWidth)
			at(b.kind, b, 0, y)
			x = kindWidth + 8
		end
		b.instance:SetShown(info.activities ~= nil)
		b.typed:SetShown(info.text ~= nil)
		b.pvp:SetShown(info.pvp ~= nil)
		if info.activities then
			setChoices(b.instance, info.activities, self.form.act)
			b.instance:SetWidth(max(width - x, 1))
			at(b.instance, b, x, y)
			return y + CHIP
		end
		local h = compact and CHIP or Widgets.HEIGHT.small
		if info.pvp then   -- #524: the battlegrounds of the client in a menu, the text beside it still typed
			local w = max(96, min(floor((width - x) * 0.45), 180))
			local picked = false
			for _, c in ipairs(info.pvp) do if c.id == self.form.act then picked = true end end
			if not picked then b.pvp.value, b.pvp.key = nil, nil end   -- a typed text is not one of the list: the menu says so
			setChoices(b.pvp, info.pvp, picked and self.form.act or nil)
			b.pvp:SetWidth(w)
			at(b.pvp, b, x, y)
			x = x + w + 8
		end
		b.typed:SetPlaceholder(info.text.placeholder)
		setText(b.typed, info.text.value)
		b.typed:SetHeight(h)
		at(b.typed, b, x, y)
		b.typed:SetPoint("RIGHT", b, "RIGHT", 0, 0)
		return y + h
	end)
	act.kind = Widgets.Select(act, { width = View.SELECT_WIDTH, onSelect = function(id) change(self, M.SetKind, id) end })
	-- typing filters the long list of the instances (issue #382)
	act.instance = Widgets.Select(act, { width = View.SELECT_WIDTH, filter = true, filterHint = L["GRPC_TYPE_TO_FILTER"],
		onSelect = function(id) change(self, M.SetAct, id) end })
	act.pvp = Widgets.Select(act, { width = View.SELECT_WIDTH, filter = true, filterHint = L["GRPC_TYPE_TO_FILTER"],
		placeholder = L["GRPC_PVP_PICK"], onSelect = function(id) change(self, M.PickBattleground, id) end })
	act.typed = Widgets.EditBox(act, { dense = true, maxLetters = ns.Groups.MAX_ACT, onChange = function(value, user)
		if user and self.form then
			M.SetAct(self.form, value)
			self:Redraw()
		end
	end })

	-- the three roles in the game's role colours, those the class cannot take disabled; one or more chosen (issue #382),
	-- their names beside them where there is room
	local role = add("role", "GRPC_ROLE", function(b, info, width, compact)
		local y = head(b, compact)
		local size = compact and CHIP or View.ROUND
		local list = chips(b, info.roles, { round = true, size = size }, function(id) change(self, M.SetRole, id) end)
		local used = inRow(b, list, 0, y, compact and 4 or 8)
		b.chosen:SetShown(not compact)
		b.chosen:SetText(info.roleNames or chosenText(info.roles))
		at(b.chosen, b, used + 12, y + (size - 14) / 2, width - used - 12)
		return y + size
	end)
	role.chosen = text(role, "BodyMedium", "text-1")

	local size = add("size", "GRPC_SIZE", function(b, info, width, compact)
		local y = head(b, compact)
		local h = compact and CHIP or View.ROUND
		local list = chips(b, info.sizes, { round = true, size = h }, function(id) change(self, M.SetSize, id) end)
		local used = inRow(b, list, 0, y, compact and 4 or 8)
		local flex = info.flex
		b.less:SetShown(flex ~= nil)
		b.more:SetShown(flex ~= nil)
		b.count:SetShown(flex ~= nil)
		b.tip = info.looking ~= "" and info.looking or nil
		local step = compact and 24 or CHIP
		b.less:SetSize(step, step)
		b.more:SetSize(step, step)
		if flex then
			b.less:SetEnabled(flex.canLess)
			b.more:SetEnabled(flex.canMore)
		end
		if compact then
			-- beside the sizes: the Flex counter, or what the group looks for (in pictures where the words do not fit)
			local x = used + 8
			local room = width - x
			b.looking:SetShown(flex == nil)
			if flex then
				at(b.less, b, x, y + 4)
				b.count:SetText(tostring(flex.n))
				at(b.count, b, x + step, y + 9, 24)
				at(b.more, b, x + step + 24, y + 4)
			else
				local words = room >= 160
				b.looking:SetText(words and info.looking or info.pictures)
				at(b.looking, b, x, y + (words and 2 or 9), room)
				b.looking:SetHeight(words and 30 or 16)
			end
			return y + h
		end
		y = y + h + 6
		if flex then
			at(b.less, b, 0, y)
			b.count:SetText(L["GRPC_N_PLAYERS"]:format(flex.n))
			at(b.count, b, 40, y + 8, 96)
			at(b.more, b, 140, y)
			y = y + CHIP + 6
		end
		b.looking:Show()
		b.looking:SetText(info.looking or "")
		at(b.looking, b, 0, y, width)
		b.looking:SetHeight(16)
		return y + 16
	end)
	size.less = Widgets.IconButton(size, { icon = "minus", dense = true, tooltip = L["GRPC_FEWER"],
		onClick = function() change(self, M.StepFlex, -1) end })
	size.more = Widgets.IconButton(size, { icon = "plus", dense = true, tooltip = L["GRPC_MORE_PLAYERS"],
		onClick = function() change(self, M.StepFlex, 1) end })
	size.count = text(size, "BodyMedium", "text-1")
	size.count:SetJustifyH("CENTER")
	size.looking = text(size, "Small", "text-1", 2)
	size:EnableMouse(true)
	Widgets.Tooltip.Attach(size, function(b) return b.tip and { b.tip } or nil end, "LEFT")

	-- the free places by role of an edit: three cells in a row
	local slots = add("slots", "GRPC_SLOTS", function(b, info, width, compact)
		if not info.slots then return 0 end
		local y = head(b, compact)
		local step = compact and 22 or 28
		local count = compact and 18 or 22
		local gap = compact and 4 or 8
		local cell = floor((width - 2 * gap) / 3)
		local named = cell >= 150
		local lead = named and 76 or (compact and 16 or 20)
		cell = min(cell, lead + 2 * step + count + 16)
		for i, row in ipairs(info.slots.rows) do
			local line = b.rows[i]
			local x = (i - 1) * (cell + gap)
			line.role = row.role
			line.name:SetText(ns.Assets.RoleLabel(row.role, named and row.text or "", 14))
			at(line.name, b, x, y + (step - 14) / 2, lead)
			line.less:SetSize(step, step)
			line.more:SetSize(step, step)
			at(line.less, b, x + lead, y)
			line.count:SetText(tostring(row.n))
			at(line.count, b, x + lead + step, y + (step - 14) / 2, count)
			at(line.more, b, x + lead + step + count, y)
			line.less:SetEnabled(row.canLess)
			line.more:SetEnabled(row.canMore)
		end
		y = y + step
		b.left:SetShown(not compact)
		if compact then return y end
		b.left:SetText(info.slots.left == 0 and L["GRPC_SLOTS_PLACED"] or L["GRPC_SLOTS_LEFT"]:format(info.slots.left))
		at(b.left, b, 0, y + 2, width)
		return y + 18
	end)
	slots.rows = {}
	for i, r in ipairs(ns.Groups.ROLES) do
		local line = {}
		local name = M.RoleText(r)
		line.name = text(slots, "BodyMedium", "text-1")
		line.less = Widgets.IconButton(slots, { icon = "minus", dense = true, tooltip = name .. ": " .. L["GRPC_SLOT_LESS"],
			onClick = function() change(self, M.MoveSlot, r, -1) end })
		line.count = text(slots, "BodyMedium", "text-1")
		line.count:SetJustifyH("CENTER")
		line.more = Widgets.IconButton(slots, { icon = "plus", dense = true, tooltip = name .. ": " .. L["GRPC_SLOT_MORE"],
			onClick = function() change(self, M.MoveSlot, r, 1) end })
		slots.rows[i] = line
	end
	slots.left = text(slots, "Small", "text-2")

	local band = add("band", "GRPC_LEVELS", function(b, info, width, compact)
		local y = head(b, compact)
		local box, h = compact and 48 or 56, compact and CHIP or Widgets.HEIGHT.dense
		setText(b.min, info.min)
		setText(b.max, info.max)
		b.min:SetSize(box, h)
		b.max:SetSize(box, h)
		at(b.min, b, 0, y)
		at(b.dash, b, box + (compact and 4 or 8), y + (h - 14) / 2, compact and 6 or 16)
		at(b.max, b, box + (compact and 12 or 28), y)
		b.tip = L["GRPC_BAND_RANGE"]:format(info.band.lo, info.band.hi)
		b.range:SetShown(not compact)
		b.range:SetText(b.tip)
		at(b.range, b, 2 * box + 36, y + (h - 14) / 2, 100)
		-- issue #549: no experience at these levels, under the boxes; the compact form says it over Create (placeFoot)
		b.noxp = info.noxp
		b.warn:SetShown(not compact and info.noxp ~= nil)
		if compact or not info.noxp then return y + h end
		Widgets.Say(b.warn, info.noxp, "warn")
		at(b.warn, b, 0, y + h + 4, width)
		b.warn:SetHeight(30)
		return y + h + 34
	end)
	local function levelBox(key)
		local box = Widgets.EditBox(band, { width = 56, dense = true, maxLetters = 3, onChange = function(value, user)
			if user and self.form then
				M.SetLevel(self.form, key, value)
				self:Redraw()
			end
		end })
		Widgets.Tooltip.Attach(box.edit, function()
			return { L["GRPC_LEVELS"], band.tip, band.noxp and { text = band.noxp, token = "warn" } or nil }
		end, "LEFT")
		return box
	end
	band.min, band.max = levelBox("min"), levelBox("max")
	band.dash = text(band, "BodyMedium", "text-2")
	band.dash:SetText("-")
	band.range = text(band, "Small", "text-2")
	band.warn = text(band, "Small", "warn", 2)

	-- icon and name; where the three do not fit a row, round buttons and the chosen name
	local style = add("style", "GRPC_STYLE", function(b, info, width, compact)
		local y = head(b, compact)
		local function toggle(id) change(self, M.ToggleStyle, id) end
		local list = chips(b, info.styles, {}, toggle)
		local need = -8
		for _, c in ipairs(list) do need = need + (c:GetWidth() or 0) + 8 end
		if need <= width then
			b.chosen:Hide()
			inRow(b, list, 0, y, 8)
			return y + CHIP
		end
		local h = compact and CHIP or View.ROUND
		local used = inRow(b, chips(b, info.styles, { round = true, size = h }, toggle), 0, y, compact and 4 or 8)
		b.chosen:Show()
		b.chosen:SetText(chosenText(info.styles))
		at(b.chosen, b, used + 12, y + (h - 14) / 2, width - used - 12)
		return y + h
	end)
	style.chosen = text(style, "BodyMedium", "text-1")

	local note = add("note", "GRPC_NOTE", function(b, info, width, compact)
		local y = head(b, compact)
		local h = compact and CHIP or Widgets.HEIGHT.dense
		b.room = info.room
		b.box:SetPlaceholder(compact and L["GRPC_NOTE"] or "")
		setText(b.box, self.form.note or "")
		b.box:SetHeight(h)
		at(b.box, b, 0, y)
		b.box:SetPoint("RIGHT", b, "RIGHT", -48, 0)
		b.count()
		return y + h
	end)
	note.room = ns.Groups.MAX_NOTE
	note.counter = text(note, "Small", "text-2")
	note.counter:SetJustifyH("RIGHT")
	note.counter:SetWidth(44)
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
	note.counter:SetPoint("LEFT", note.box, "RIGHT", 4, 0)

	-- the compact form has it as a round button beside Create (create.gameToggle)
	local game = add("game", nil, function(b, info, width, compact)
		if compact or not info.game then return 0 end
		b.switch:SetOn(info.game.on, true)
		b.name:SetText(L["GRPC_GAME"])
		at(b.name, b, 48, 1, width - 48)
		return CHIP
	end)
	game.switch = Widgets.Switch(game, { onChange = function(on)
		if self.form then self.form.game = on end
	end })
	at(game.switch, game, 0, 0)
	game.name = text(game, "Small", "text-1", 2)
	explains(game.switch, gameTip)
	-- Tab only: a group is created from a click (SPEC-22 §4.5)
	Widgets.FormKeys({ act.typed, band.min, band.max, note.box })
	return blocks
end

local function buildCreate(p, self)
	local c = CreateFrame("Frame", nil, p)
	c.icon = Widgets.Icon(c, "group_add", 20, "text-1", "ARTWORK")
	at(c.icon, c, 0, 4)
	c.title = text(c, "H2", "text-1")
	at(c.title, c, 28, 5)
	c.title:SetPoint("RIGHT", c, "RIGHT", 0, 0)
	c.view = CreateFrame("Frame", nil, c)
	c.blocks = buildBlocks(c, self)
	c.hint = text(c, "Small", "text-2", 2)
	c.submit = Widgets.Button(c, { text = L["GRPC_CREATE"], style = "filled", icon = "group_add", height = CHIP,
		onClick = function() self:SubmitForm() end })
	c.cancel = Widgets.Button(c, { text = L["GRPF_CANCEL"], style = "outlined", height = CHIP, width = 80,
		onClick = function() self:CancelForm() end })
	c.gameToggle = Widgets.Chip(c, { icon = "group_eye", round = true, height = CHIP, onClick = function(chip)
		if not self.form then return end
		self.form.game = not chip:IsSelected()
		self:Redraw()
	end })
	explains(c.gameToggle, gameTip)
	c.foot = CreateFrame("Frame", nil, c)
	c.foot:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
	c.foot:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
	return c
end

-- The height of the hint's lines for `width`: 0 without one, else one line or two.
local function hintHeight(fs, width)
	if (fs:GetText() or "") == "" then return 0 end
	local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
	return (get(fs) or 0) <= width and 16 or 30
end

-- The hint and the buttons at the bottom; returns their height.
local function placeFoot(c, info, width, compact)
	local row = {}
	local toggle = compact and info.game ~= nil
	c.gameToggle:SetShown(toggle)
	if toggle then
		c.gameToggle:SetSelected(info.game.on)
		row[1] = c.gameToggle
	end
	-- compact: the short label, and no picture where the three buttons would not share the row
	c.submit:SetLabel(compact and info.button.short or info.button.text)
	local fitted = (c.submit.label:GetStringWidth() or 0) + 68
	local left = width - (toggle and CHIP + 8 or 0) - (c.cancel:IsShown() and (c.cancel:GetWidth() or 0) + 8 or 0)
	local pictured = not compact or fitted <= left
	c.submit.icon:SetShown(pictured)
	c.submit.label:ClearAllPoints()
	c.submit.label:SetPoint("CENTER", c.submit, "CENTER", pictured and 14 or 0, 0)
	if not compact then
		c.submit:SetWidth(max(150, fitted))
	else
		c.submit:SetWidth(pictured and fitted or min(fitted - 28, left))
	end
	row[#row + 1] = c.submit
	if c.cancel:IsShown() then row[#row + 1] = c.cancel end
	if compact and info.noxp and (c.hint:GetText() or "") == "" then Widgets.Say(c.hint, info.noxp, "warn") end
	local hint = hintHeight(c.hint, width)
	local top = hint > 0 and hint + 4 or 0
	local height = top + Widgets.Flow(c.foot, row, width, CHIP, 8, 0, top)
	c.foot:SetHeight(height)
	c.hint:SetShown(hint > 0)
	at(c.hint, c.foot, 0, 0, width)
	c.hint:SetHeight(max(hint, 1))
	return height
end

-- Fills every block for this shape; returns the rows ({ { block, x, width }, ..., height }) and the height they take.
local function fillRows(c, info, width, compact)
	local rows, total = {}, 0
	local function row(...)
		local parts, height = { ... }, 0
		for _, part in ipairs(parts) do
			local b = part[1]
			b:SetWidth(part[3])
			local h = b.fill(b, info, part[3], compact) or 0
			if h > 0 then
				b:SetHeight(h)
				b:Show()
			else
				b:Hide()
			end
			height = max(height, h)
		end
		if height > 0 then
			rows[#rows + 1] = { parts = parts, height = height }
			total = total + height
		end
	end
	-- the category and the activity side by side where they fit (issue #382), the activity under the category's name
	local paired = width >= (compact and View.ONE_ROW or View.PAIR)
	c.activity.top = (paired and not compact) and View.LABEL or 0
	if not compact then
		for _, b in ipairs(c.blocks) do
			if b == c.category and paired then
				local first = max(View.CATEGORY_MIN, min(floor(width * View.CATEGORY_SHARE), View.CATEGORY_MAX))
				row({ c.category, 0, first }, { c.activity, first + 8, width - first - 8 })
			elseif not (b == c.activity and paired) then
				row({ b, 0, width })
			end
		end
		return rows, total
	end
	if paired then
		local first = max(View.CATEGORY_MIN, min(floor(width * View.CATEGORY_SHARE), View.CATEGORY_MAX))
		row({ c.category, 0, first }, { c.activity, first + 8, width - first - 8 })
	else
		row({ c.category, 0, width })
		row({ c.activity, 0, width })
	end
	local levels = 108
	row({ c.role, 0, width - levels - 8 }, { c.band, width - levels, levels })
	for _, b in ipairs({ c.size, c.slots, c.style, c.note, c.game }) do row({ b, 0, width }) end
	return rows, total
end

local SHAPES = { { title = true }, { title = false }, { title = false, compact = true } }

-- Lays the form out in the first shape that fits `room`: with the title and the blocks' names, without the title, then
-- compact. Without a height yet (room 0), the first.
local function placeForm(c, info, width, room)
	local shape, rows, top, gap, foot
	for i, s in ipairs(SHAPES) do
		local compact = s.compact == true
		local most = compact and View.COMPACT_GAP or View.BLOCK_GAP
		local least = compact and View.COMPACT_MIN_GAP or View.MIN_GAP
		local total
		shape = s
		rows, total = fillRows(c, info, width, compact)
		foot = placeFoot(c, info, width, compact)
		top = s.title and View.TITLE_ROW + 6 or 0
		-- what is left for the gaps: one between two rows and one over the foot
		gap = room > 0 and min(most, floor((room - top - total - foot) / max(#rows, 1))) or most
		if i == #SHAPES or gap >= least then
			gap = max(gap, least)
			break
		end
	end
	c.compact = shape.compact == true
	c.icon:SetShown(shape.title)
	c.title:SetShown(shape.title)
	c.view:ClearAllPoints()
	c.view:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -top)
	c.view:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -top)
	local y = 0
	for _, row in ipairs(rows) do
		for _, part in ipairs(row.parts) do
			if part[1]:IsShown() then at(part[1], c.view, part[2], y, part[3]) end
		end
		y = y + row.height + gap
	end
	c.view:SetHeight(max(y - gap, 1))
	c.used = top + y + foot   -- what the form takes of its half
end

local function refreshCreate(c, self, width, room)
	local info = model().FormInfo(self.form)
	self.formInfo = info
	ns.Assets.SetIcon(c.icon, "group_add", true)
	c.title:SetText(info.title)
	c.submit:SetEnabled(info.button.enabled)
	c.cancel:SetShown(info.cancel)
	-- what a click answered takes the hint's place until the form changes
	local status = self.status.panel
	if status then
		Widgets.Say(c.hint, status.text, status.token or "text-2")
	else
		Widgets.Say(c.hint, info.hint and info.hint.text, info.hint and info.hint.token or "text-2")
	end
	placeForm(c, info, width, room)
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
		s.slots[i] = View.SlotIcon(s, View.SLOT + 3)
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
				at(icon, s, x, y)
				View.PaintSlot(icon, g.role, taken, taken and "text-1" or "text-2")
				x = x + View.SLOT + 3
			end
			x = x + 6
		end
		y = y + View.SLOT + 7
	end
	for i = n + 1, #s.slots do View.HideSlot(s.slots[i]) end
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
	-- the mark of the player's private blacklist (M19.10): the page's icon after the name, the reason in the tooltip
	c.mark = c:CreateTexture(nil, "ARTWORK")
	c.mark:SetSize(14, 14)
	c.mark:SetTexture(ns.Assets.textures.icons.path)
	c.mark:SetTexCoord(ns.Assets.IconCoords("block"))
	Theme.Tint(c.mark, "warn")
	c.mark:Hide()
	Widgets.Tooltip.Attach(c, function()
		local r = c.data
		if not r then return nil end
		local lines = { r.short, r.who }
		if r.noxp then lines[#lines + 1] = { text = L["GRPF_NOXP_THEM"], token = "warn" } end
		if r.message then lines[#lines + 1] = r.message end
		if r.black then
			lines[#lines + 1] = { text = L[r.black.maybe and "BL_CARD_MAYBE" or "BL_CARD_LISTED"], token = "warn" }
			lines[#lines + 1] = { text = r.black.why, token = "text-2" }
		end
		return lines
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
	-- issue #382: the role to take a request of several roles as, one of those with a free slot
	a.pick = {}
	for i, r in ipairs(ns.Groups.ROLES) do
		local chip = Widgets.Chip(a, { text = model().RoleText(r), icon = ns.Assets.RoleIcon(r), hue = { ns.Assets.RoleColor(r) },
			height = CHIP, onClick = function()
				if self.answer then self.answer.role = r end
				self:Redraw()
			end })
		chip.id = r
		Widgets.Tooltip.Attach(chip, function() return { model().RoleText(r), L["GRPC_TAKE_AS_TIP"] } end, "LEFT")
		chip:Hide()
		a.pick[i] = chip
	end
	a.send = Widgets.Button(a, { text = L["GRPF_SEND"], style = "tonal", height = CHIP, width = 110,
		onClick = function() self:SendAnswer() end })
	a.cancel = Widgets.Button(a, { text = L["GRPF_CANCEL"], style = "outlined", height = CHIP, width = 110,
		onClick = function() self:CloseAnswer() end })
	a:SetScript("OnHide", function() a.message:ClearFocus() end)
	a:Hide()
	return a
end

-- Whether the open Accept box of `r` asks which role to take it as (issue #382).
local function picking(self, r)
	return self.answer ~= nil and self.answer.name == r.name and self.answer.accept == true and #(r.fits or {}) > 1
end

local function cardHeight(self, r)
	local h = View.CARD_BASE + (r.message and View.CARD_MESSAGE or 0)
	if self.answer and self.answer.name == r.name then h = h + View.CARD_ANSWER + View.LABEL * 2 end
	if picking(self, r) then h = h + CHIP + 6 end
	return h
end

local function drawCard(c, self, r, width, m)
	local inner = width - 20
	c.data = r
	c.name:SetText(r.short)
	Widgets.PaintName(c.name, r.classFile)   -- the name is always written, the colour only adds to it
	at(c.name, c, 10, 8, inner - 70 - (r.black and 20 or 0))
	c.mark:SetShown(r.black ~= nil)
	if r.black then
		c.mark:ClearAllPoints()
		c.mark:SetPoint("LEFT", c.name, "LEFT", math.min(c.name:GetStringWidth() or 0, inner - 90) + 6, 0)
	end
	c.age:SetText(r.age)
	at(c.age, c, width - 74, 9, 64)
	c.role:SetText(model().RolesNames(r.roles or { r.role }, true) .. " - " .. r.who)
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
		local pick = picking(self, r)
		a:SetHeight(View.CARD_ANSWER + View.LABEL * 2 + CHIP + (pick and CHIP + 6 or 0))
		local key = self.answer.accept and "GRPC_ACCEPT_HINT" or "GRPC_DECLINE_HINT"
		a.hint:SetText(r.canMessage and L[key] or L["GRPC_OLD_ACCORD"])
		at(a.hint, a, 0, 0, inner)
		a.hint:SetHeight(30)
		local top = 32
		local fits = {}
		for _, role in ipairs(pick and r.fits or {}) do fits[role] = true end
		if pick and not fits[self.answer.role] then self.answer.role = r.take end
		local x = 0
		for _, chip in ipairs(a.pick) do
			chip:SetShown(fits[chip.id] == true)
			if fits[chip.id] then
				chip:SetSelected(chip.id == self.answer.role)
				at(chip, a, x, top)
				x = x + (chip:GetWidth() or 0) + 8
			end
		end
		if pick then top = top + CHIP + 6 end
		a.message:SetEnabled(r.canMessage)
		at(a.message, a, 0, top)
		a.message:SetPoint("RIGHT", a, "RIGHT", -48, 0)
		a.counter:ClearAllPoints()
		a.counter:SetPoint("LEFT", a.message, "RIGHT", 8, 0)
		a.counter:SetShown(r.canMessage)
		at(a.send, a, 0, top + Widgets.HEIGHT.dense + 6)
		at(a.cancel, a, 118, top + Widgets.HEIGHT.dense + 6)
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
-- The half as a whole
---------------------------------------------------------------------------------------------------------------------
-- Builds the right half inside `right`.
function View:BuildPanel(right)
	local p = CreateFrame("Frame", nil, right)
	p:SetPoint("TOPLEFT", right, "TOPLEFT", View.PANEL_PAD, -View.PANEL_PAD)
	p:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -View.PANEL_PAD, View.PANEL_PAD)
	p.create = buildCreate(p, self)
	p.mine = buildMine(p, self)
	p.status = text(p, "Small", "text-2")
	p.status:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
	p.status:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	-- a narrow window shows this half alone: it says it too while the page asks the guild (#556)
	p.loading = CreateFrame("Frame", nil, p)
	p.loading:SetAllPoints(p)
	p.loading.icon = Widgets.Icon(p.loading, "hourglass_top", Widgets.EMPTY.icon, "text-3", "ARTWORK")
	p.loading.icon:SetPoint("TOP", p.loading, "TOP", 0, -Widgets.EMPTY.top)
	p.loading.text = text(p.loading, "Body", "text-3", 3)
	p.loading.text:SetJustifyH("CENTER")
	p.loading.text:SetPoint("TOPLEFT", p.loading.icon, "BOTTOM", -100, -Widgets.EMPTY.gap)
	p.loading.text:SetWidth(200)
	p.loading.text:SetText(L["GRPF_ASKING"])
	p.loading:Hide()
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

-- Draws the half: `width` and `height` are those of the half itself; `alone`: the list is not beside it.
function View:RefreshPanel(p, width, height, alone)
	local M = model()
	local inner = width - 2 * View.PANEL_PAD
	-- an Edit of a listing that is gone or full goes back to the summary
	if self.form and self.form.editing then
		local own = M.Own()
		if not own or own.id ~= self.form.editing then self.form = nil end
	end
	if self.draft then
		-- a listing asked by another page (Compose): it takes the half, also over an own listing
		self.form, self.composing, self.draft = M.NewForm(self.draft), true, nil
	end
	local own = M.OwnListing(self.dismissed)
	local editing = self.form and (self.form.editing or self.composing)
	local creating = (editing or not own) and true or false
	if creating and not self.form then self.form = M.NewForm() end
	if not creating then self.form = nil end

	-- over the form, what a click answered is in its hint; under the summary, at the bottom
	local status
	if not creating then status = self.status.panel end
	Widgets.Say(p.status, status and status.text, status and status.token or "text-2")
	local bottom = status and 22 or 0
	local room = height > 0 and max(height - 2 * View.PANEL_PAD - bottom, 1) or 0
	for _, part in ipairs({ p.create, p.mine }) do
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
		part:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, bottom)
		part:SetWidth(inner)
		if room > 0 then part:SetHeight(room) end
	end
	-- while the page asks the guild the form waits (#556); a form another page asked for does not
	local waiting = creating and not self.composing and not self.formShown and M.Asking() ~= nil
	if not waiting then self.formShown = true end
	p.loading:SetShown(waiting and alone == true)
	p.create:SetShown(creating and not waiting)
	p.mine:SetShown(not creating)
	if waiting then
		self.answer = nil
	elseif creating then
		self.answer = nil
		refreshCreate(p.create, self, inner, room)
	else
		refreshMine(p.mine, self, own, inner, room)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The clicks
---------------------------------------------------------------------------------------------------------------------
-- Create, Save or Replace.
function View:SubmitForm()
	if not self.form then return false end
	local ok, line = model().SubmitForm(self.form)
	say(self, ok, line)
	if ok then
		self.form, self.composing, self.dismissed, self.requestTop = nil, false, nil, 1
	end
	self:Redraw()
	return ok
end

function View:CancelForm()
	self.form, self.composing, self.status.panel = nil, false, nil
	self:Redraw()
end

-- *Edit* of the own group: the form comes back, filled in.
function View:EditOwn()
	local rec = model().Own()
	if not rec then return false end
	self.form, self.composing, self.status.panel, self.answer = model().EditForm(rec), false, nil, nil
	self:Redraw()
	return true
end

-- *Create another group* over a full one.
function View:NewGroup()
	local rec = model().OwnListing(self.dismissed)
	self.dismissed = rec and rec.id or nil
	self.form, self.composing, self.status.panel = nil, false, nil
	self:Redraw()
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
	local ok, line = model().Answer(self.answer.name, self.answer.accept, p.mine.answer.message:GetText(), self.answer.role)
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
	local act = p.create.activity
	if act.instance:IsShown() then act.instance:Open() elseif act.typed:IsShown() then act.typed:SetFocus() end
	return true
end

-- Everything of the right half goes with the guild.
function View:ResetPanel()
	self.form, self.composing, self.dismissed, self.answer, self.side = nil, false, nil, nil, nil
	self.requestTop, self.requests = 1, nil
end
