-- ScheduleLineup: the line-up of a guild event, a state of the page Schedule (M32.6; SPEC-30 §5, §9.3, §10.1; EVT-30, EVT-32 to EVT-39). Lua 5.1.
-- UI/Schedule.lua draws it in place of the card, only while the switch `schedule` is on (off until M32.7).
--
-- For who may make it: at the left who is not placed, who of the season has not answered and who is away (officers); in the middle the groups of five, the
-- reserve and, for a member run, who is not taken; at the right the roles against the event's numbers and who could fill a short one with MS2. In a narrow
-- page the three take turns. Everybody else reads the groups that were saved. With FDCP as the source of an official raid: FDCP's night, only to read.
--
-- A player is placed in four ways: click on the name, then on the place; right click for the menu (groups, reserve, out, role); drag; or the field: the
-- beginning of the name and a number, then Enter (Tab: the next name; Shift+Enter saves). The field finds every member of the guild, so it also adds by hand
-- who did not sign up. All of it stays on this computer (UI/ScheduleLineupModel.lua) until Save line-up, which sends one record.
--   Page:Open(key), :Leave() (the card again), :Close(), :Forget(), .key (the event whose line-up is open); :Draw(page), :Look()
--   Page:Pick(person, group), :Choose(char), :Place(char, group, before), :Do("fill" | "undo" | "clear" | "restore" | "save"), :Enter(), :Next()
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.ScheduleLineup, ns.modules = Page, ns.modules or {}
ns.modules.ScheduleLineup = Page

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, next, max, min, floor, ceil = ipairs, next, math.max, math.min, math.floor, math.ceil
local V, Card, LM = ns.ScheduleView, ns.ScheduleCard, ns.ScheduleLineupModel

Page.HEAD = 40
Page.LINE = 26            -- one place, one person
Page.LEFT, Page.RIGHT = 214, 190
Page.CELL = 110           -- the least width of a group: as many side by side as fit, four at most
Page.key = nil
Page.part = "groups"      -- the card that shows in a narrow page: "free", "groups" or "roles"
Page.chosen = nil         -- the character that waits for its place
Page.query, Page.nth = "", 0
Page.said = nil           -- { text, token }: what the last step did

local escape = V.Escape

---------------------------------------------------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------------------------------------------------
function Page:Open(key)
	if not V.Enabled() or not LM.Access(Card.Model(key)) then return false end
	self.key, self.part, self.chosen, self.query, self.nth, self.said = key, "groups", nil, "", 0, nil
	if self.frame then self.frame.field:SetText("") end
	V:Draw()
	self:Look()
	return true
end

function Page:Close() self.key, self.chosen, self.said = nil, nil, nil end
function Page:Leave()   -- nothing to ask: what is not saved stays on this computer
	self:Close()
	V:Draw()
end
function Page:Forget()  -- another guild
	self:Close()
	LM.undo, LM.side = {}, {}
end

function Page:Look()
	local key = self.key
	if not key or not (self.model and self.model.edit) then return end
	LM.Look(key, function() if Page.key == key and V:Shown() then V:Draw() end end)
end

---------------------------------------------------------------------------------------------------------------------
-- What the player does
---------------------------------------------------------------------------------------------------------------------
local function say(text, token) Page.said = text and { text = text, token = token or "text-2" } or nil end

-- The outcome of a step in the foot: nothing when it worked, else the reason.
local function told(ok, why, char)
	if ok then say(nil) else say(LM.Text(why, char), "warn") end
	Page.chosen = nil
	V:Draw()
	return ok == true
end

function Page:Place(char, group, before) return told(LM.Move(self.key, char, group, before)) end
function Page:Role(char, letter) return told(LM.SetRole(self.key, char, letter)) end

function Page:Choose(char)
	self.chosen = self.chosen ~= char and char or nil
	say(nil)
	V:Draw()
end

-- A click on a person (nil: a free place) of a group (nil: of the lists beside).
function Page:Pick(person, group)
	local model = self.model
	if not (model and model.edit) then
		if person and person.char and ns.MemberCard then ns.MemberCard:Open(person.char) end
		return
	end
	if self.chosen and group and not (person and person.char == self.chosen) then return self:Place(self.chosen, group, person and person.char) end
	if person then self:Choose(person.char) end
end

function Page:Do(id)
	local key = self.key
	if not key then return false end
	if id == "fill" then
		local plan, why = LM.Fill(key)
		if not plan then return told(nil, why) end
		self.chosen = nil
		say(L["EVL_FILLED"]:format(plan.raid, plan.bench, plan.left))
	elseif id == "save" then
		local r = LM.Save(key)
		self.chosen = nil
		if r.rec then say(L["EVL_SAVED"], "ok") else say(r.text, "warn") end
		V:Draw()
		return r.rec ~= nil, r.why
	elseif id == "invite" or id == "arrange" then   -- the game's group, from the click (M32.12a): what the groups of this page say
		local EI = ns.EventsInvite
		if not (self.model and self.model.edit and EI.Can(id)) then return false end
		local people = EI.People(self.model)
		local result = id == "invite" and EI.Invite(people) or EI.Arrange(people)
		local words, token = Page.ResultText(id, result)
		say(words, token)
		V:Draw()
		return result.why == nil, result.why
	else
		local ok = LM[id == "undo" and "Undo" or id == "clear" and "Clear" or "Restore"](key)
		self.chosen = nil
		say(ok and id == "clear" and L["EVL_CLEARED"] or nil)
		V:Draw()
		return ok == true
	end
	V:Draw()
	return true
end

-- The field: what Enter would do is written beside it.
function Page:Command()
	local model = self.model
	return model and model.edit and LM.Command(model, self.query, self.nth) or nil
end

function Page:Enter()
	if ns.Compat.ShiftDown() then return self:Do("save") end
	local c = self:Command()
	if not c then return false end
	if not c.person then return told(nil, "nobody") end
	local ok = c.out and self:Place(c.person.char, nil) or not c.out and self:Place(c.person.char, c.group)
	if ok then
		self.query, self.nth = "", 0
		self.frame.field:SetText("")
		self:Suggest()
	end
	self.frame.field:SetFocus()   -- the next name follows at once
	return ok
end

function Page:Next()
	self.nth = self.nth + (ns.Compat.ShiftDown() and -1 or 1)
	self:Suggest()
end

function Page:Suggest()
	local f = self.frame
	if not f then return end
	local c = self:Command()
	local text = c and c.text or L["EVL_FIELD_HINT"]
	if c and c.count > 1 then text = text .. V.SEP .. L["EVL_MORE_NAMES"]:format(c.count - 1) end
	Widgets.Say(f.suggest, text, c and not c.person and "warn" or c and "text-1" or "text-3")
end

-- The menu of a person: where to, and the role.
function Page:Menu(anchor, p)
	local model = self.model
	if not (model and model.edit and p and p.char) then return false end
	local items = { { text = escape(p.name), header = true } }
	local function add(text, fn, checked) items[#items + 1] = { text = text, onClick = fn, checked = checked } end
	local placed = not p.free
	for g = 1, model.shown do
		local n = #model.groups[g]
		if placed and p.group == g or n < LM.SEATS then
			add(("%s (%d/%d)"):format(LM.GroupName(g), n, LM.SEATS), function() Page:Place(p.char, g) end, placed and p.group == g)
		end
	end
	add(LM.GroupName(LM.RESERVE), function() Page:Place(p.char, LM.RESERVE) end, placed and p.group == LM.RESERVE)
	if model.run then add(LM.GroupName(LM.NOT_TAKEN), function() Page:Place(p.char, LM.NOT_TAKEN) end, placed and p.group == LM.NOT_TAKEN) end
	if placed then
		add(L["EVL_OUT"], function() Page:Place(p.char, nil) end)
		items[#items + 1] = { text = L["EVT_AS"], header = true }
		for _, letter in ipairs(LM.RolesOf(p.classFile, p.role)) do
			add(L["SEASON_ROLE_" .. ns.GuildEvents.ROLES[letter]:upper()], function() Page:Role(p.char, letter) end, p.role == letter)
		end
	end
	if ns.MemberCard then add(L["ROW_MENU_CARD"], function() ns.MemberCard:Open(p.char) end) end
	Widgets.Menu.Show(anchor, items, 220)
	return true
end

-- What the game's group was asked and what came of it (M32.12a): { text, token }. Names are cut at four.
local function nameList(names)
	local out = {}
	for i = 1, math.min(#names, 4) do out[i] = escape(names[i]) end
	return table.concat(out, ", ") .. (#names > 4 and (", +" .. (#names - 4)) or "")
end

function Page.ResultText(id, r)
	if r.why then return L["EVI_WHY_" .. r.why:upper()], "warn" end
	local parts, token = {}, "ok"
	if id == "invite" then
		parts[#parts + 1] = L["EVI_N_INVITED"]:format(r.invited)
		if r.converted then parts[#parts + 1] = L["EVI_RAIDNOW"] end
		if r.grouped > 0 then parts[#parts + 1] = L["EVI_N_HERE"]:format(r.grouped) end
		if #r.away > 0 then parts[#parts + 1] = L["EVI_N_AWAY"]:format(nameList(r.away)) token = "text-1" end
		if r.more > 0 then parts[#parts + 1] = L["EVI_MORE"]:format(r.more) token = "warn" end
		if r.failed > 0 then parts[#parts + 1] = L["EVI_N_FAILED"]:format(r.failed) token = "warn" end
	else
		if r.moved == 0 and r.stuck == 0 and #r.missing == 0 then return L["EVG_ALL_RIGHT"], "ok" end
		parts[#parts + 1] = L["EVG_N_MOVED"]:format(r.moved, r.right)
		if #r.missing > 0 then parts[#parts + 1] = L["EVG_MISSING"]:format(nameList(r.missing)) token = "text-1" end
		if r.stuck > 0 then parts[#parts + 1] = L["EVG_STUCK"]:format(r.stuck) token = "warn" end
		if r.hidden > 0 then parts[#parts + 1] = L["EVG_HIDDEN"]:format(r.hidden) end
	end
	return table.concat(parts, " "), token
end

---------------------------------------------------------------------------------------------------------------------
-- Dragging: a name follows the mouse and falls on what is under it
---------------------------------------------------------------------------------------------------------------------
local function ghost()
	local g = Page.ghost
	if g then return g end
	g = CreateFrame("Frame", nil, UIParent)
	g:SetFrameStrata("TOOLTIP")
	g:SetSize(140, Page.LINE)
	g:EnableMouse(false)
	Theme.Flat(g, "surface-3"):SetAllPoints(g)
	g.name = Widgets.Text(g, "Body", "text-1", "LEFT")
	g.name:SetPoint("LEFT", g, "LEFT", 8, 0)
	g:SetScript("OnUpdate", function(self)
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 10, y / scale + 4)
	end)
	g:Hide()
	Page.ghost = g
	return g
end

-- What is under the mouse: a group and the person there, or out = the list of who is not placed; nil elsewhere.
function Page:Under()
	local f = self.frame
	if not f then return nil end
	if f.groups:IsShown() and f.groups.scroll:IsMouseOver() then
		for _, pool in ipairs({ f.groups.cells, f.groups.heads }) do
			for _, b in ipairs(pool) do
				if b:IsShown() and b.group and b:IsMouseOver() then return b.group, b.person and b.person.char end
			end
		end
	elseif f.free:IsShown() and f.free:IsMouseOver() then return "out" end
	return nil
end

function Page:DragStart(p)
	local model = self.model
	if not (model and model.edit and p and p.char) then return end
	Widgets.Tooltip.Hide()
	self.dragged = p.char
	local g = ghost()
	Widgets.PaintName(g.name, p.classFile)
	g.name:SetText(escape(p.name))
	g:Show()
end

function Page:DragStop()
	local char = self.dragged
	self.dragged = nil
	if self.ghost then self.ghost:Hide() end
	if not char or not self.key then return end
	local group, before = self:Under()
	if group == "out" then self:Place(char, nil) elseif group and before ~= char then self:Place(char, group, before) end
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function put(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(width) end
end
local function text(parent, font, token, wrap)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWordWrap(wrap == true)
	fs.tipsWhenCut = wrap ~= true or nil
	return fs
end
local function high(fs, least) return max(least, fs:GetStringHeight() or 0) end

-- One place: the class mark, the name, a mark (late, no longer signed up, added by hand) and the role. Free: the word.
local function cell(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(Page.LINE - 2)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b.back = Theme.Flat(b, "surface-2", "BACKGROUND")
	b.back:SetAllPoints(b)
	b.selection = Widgets.Selection(b)
	Widgets.RowHover(b)
	b.mark = Widgets.ClassMark(b)
	b.mark:SetPoint("LEFT", b, "LEFT", 5, 0)
	b.name = text(b, "Body", "text-1")
	b.role = Widgets.Icon(b, "shield", 14, "text-2", "ARTWORK")
	b.role:SetPoint("RIGHT", b, "RIGHT", -5, 0)
	b.sign = Widgets.Icon(b, "warning", 14, "warn", "ARTWORK")
	Widgets.Tooltip.Attach(b, function(self)
		local p, model = self.person, Page.model
		if not (p and p.tip) then return nil end
		local out = {}
		for i, l in ipairs(p.tip) do out[i] = l end
		if model and model.edit then out[#out + 1] = { text = L["EVL_ROW_TIP"], token = "text-3" } end
		return out
	end, "BOTTOM")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then Page:Menu(self, self.person) else Page:Pick(self.person, self.group) end
	end)
	b:SetScript("OnDragStart", function(self) Page:DragStart(self.person) end)
	b:SetScript("OnDragStop", function() Page:DragStop() end)
	return b
end

local function paint(b, p, group, page, x, y, width, before)
	b.person, b.group = p, group
	put(b, page, x, y, width)
	local c = p and RAID_CLASS_COLORS and p.classFile and RAID_CLASS_COLORS[p.classFile]
	if c then Widgets.PaintClassMark(b.mark, c.r, c.g, c.b) else Widgets.ClearClassMark(b.mark) end
	b.mark:SetShown(p ~= nil)
	b.selection:SetShown(p ~= nil and p.char ~= nil and p.char == Page.chosen)
	b.back:SetShown(group ~= nil)
	b.role:SetShown(p ~= nil and p.role ~= nil)
	local sign = p and (p.icon or p.byHand and "person_add") or nil
	b.sign:SetShown(sign ~= nil)
	local right = 5
	if p and p.role then
		ns.Assets.SetIcon(b.role, ns.Assets.RoleIcon(ns.GuildEvents.ROLES[p.role]), true)
		right = right + 18
	end
	if sign then
		ns.Assets.SetIcon(b.sign, sign, true)
		Theme.Tint(b.sign, p.icon and p.token or "text-3")
		b.sign:ClearAllPoints()
		b.sign:SetPoint("RIGHT", b, "RIGHT", -right, 0)
		right = right + 18
	end
	b.name:ClearAllPoints()
	b.name:SetPoint("LEFT", b, "LEFT", p and 22 or 8, 0)
	b.name:SetPoint("RIGHT", b, "RIGHT", -right, 0)
	if p then
		Widgets.PaintName(b.name, p.classFile)
		b.name:SetText((before or "") .. escape(p.name))
	else
		Theme.Text(b.name, "text-3")
		b.name:SetText(L["EVL_FREE"])
	end
end

local function heading(parent)
	local h = CreateFrame("Frame", nil, parent)
	h:SetHeight(20)
	h.text = text(h, "BodyMedium", "text-1")
	h.text:SetPoint("LEFT", h, "LEFT", 0, 0)
	h.text:SetPoint("RIGHT", h, "RIGHT", 0, 0)
	return h
end

local function card(f)
	local c = Card.Scroller(f)
	c.cells = Card.Pool(function() return cell(c.page) end)
	c.heads = Card.Pool(function() return heading(c.page) end)
	c.notes = Card.Pool(function() return text(c.page, "Small", "text-3", true) end)
	function c:Start() self.cells:Start() self.heads:Start() self.notes:Start() end
	function c:Done(y) self.cells:Done() self.heads:Done() self.notes:Done() self:Fit(y) end
	function c:Head(words, x, y, width, group)
		local h = self.heads:Next()
		h.group = group
		put(h, self.page, x, y, width)
		h.text:SetText(words)
		return y + 22
	end
	function c:Note(words, y, width, token)
		local n = self.notes:Next()
		Theme.Text(n, token or "text-3")
		n:SetText(words)
		put(n, self.page, 0, y, width)
		return y + high(n, 14) + 8
	end
	return c
end

local function build(page)
	local f = CreateFrame("Frame", nil, page)
	f:SetAllPoints(page)
	f:SetScript("OnHide", function()   -- closed in the middle of a drag: the name does not stay on the screen
		Page.dragged = nil
		if Page.ghost then Page.ghost:Hide() end
	end)
	f.back = Widgets.Button(f, { icon = ns.Assets.ActionIcon("EVL_BACK"), text = L["EVL_BACK"], style = "text", dense = true, onClick = function() Page:Leave() end })
	f.back:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.title = text(f, "H2", "text-1")
	f.count = Widgets.Text(f, "Mono", "text-1", "RIGHT")
	f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -10)
	-- the field of the keyboard
	f.field = Widgets.EditBox(f, { width = 200, height = 32, placeholder = L["EVL_FIELD"], maxLetters = 40, onEnter = function() Page:Enter() end,
		onChange = function(value) if value ~= Page.query then Page.query, Page.nth = value, 0 Page:Suggest() end end })
	f.field.edit:SetScript("OnTabPressed", function() Page:Next() end)
	Widgets.Tooltip.Attach(f.field, { L["EVL_FIELD"], { text = L["EVL_FIELD_TIP"], token = "text-2" }, { text = L["EVL_FIELD_KEYS"], token = "text-2" } }, "BOTTOM")
	f.suggest = text(f, "Small", "text-3")
	f.parts = Widgets.Segmented(f, { { id = "free", text = L["EVL_PLAYERS"] }, { id = "groups", text = L["EVL_GROUPS"] }, { id = "roles", text = L["EVL_ROLES"] } }, function(id)
		if Page.part ~= id then Page.part = id V:Draw() end
	end)
	f.free, f.groups, f.roles = card(f), card(f), card(f)
	f.lines = Card.Pool(function()   -- a role against the event's number
		local h = heading(f.roles.page)
		h:SetHeight(Page.LINE)
		h.icon = Widgets.Icon(h, "shield", 16, "text-1", "ARTWORK")
		h.icon:SetPoint("LEFT", h, "LEFT", 0, 0)
		h.n = Widgets.Text(h, "Mono", "text-2", "RIGHT")
		h.n:SetPoint("RIGHT", h, "RIGHT", 0, 0)
		h.text:ClearAllPoints()
		h.text:SetPoint("LEFT", h, "LEFT", 22, 0)
		h.text:SetPoint("RIGHT", h, "RIGHT", -52, 0)
		return h
	end)
	-- the foot
	f.bar = Widgets.Card(f, {})
	f.bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.say = text(f.bar, "Small", "text-3", true)
	local function icon(id, key)
		return Widgets.IconButton(f.bar, { icon = ns.Assets.ActionIcon(key), dense = true, onClick = function() Page:Do(id) end,
			tooltip = function() return { L[key], { text = L[key .. "_TIP"], token = "text-2" } } end })
	end
	f.clear, f.restore = icon("clear", "EVL_CLEAR"), icon("restore", "EVL_RESTORE")
	f.invite, f.arrange = icon("invite", "EVI_INVITE"), icon("arrange", "EVI_ARRANGE")   -- the game's group (M32.12a)
	f.fill = Widgets.Button(f.bar, { text = L["EVL_FILL"], style = "tonal", dense = true, onClick = function() Page:Do("fill") end })
	Widgets.Tooltip.Attach(f.fill, { L["EVL_FILL"], { text = L["EVL_FILL_TIP"], token = "text-2" } }, "TOP")
	f.undo = Widgets.Button(f.bar, { text = L["EVL_UNDO"], style = "outlined", dense = true, onClick = function() Page:Do("undo") end })
	f.save = Widgets.Button(f.bar, { icon = ns.Assets.ActionIcon("EVL_SAVE"), text = L["EVL_SAVE"], style = "filled", dense = true, confirm = true, onClick = function() Page:Do("save") end })
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------------------------
-- Who is not placed, who has not answered, who is away: one under the other. A click chooses, the way to add by hand who has no answer.
local function drawFree(c, model, width)
	local W, y = width - 2 * V.PAD, 0
	c.page:SetWidth(W)
	c:Start()
	local function list(title, people, note)
		y = c:Head(("%s (%d)"):format(title, #people), 0, y, W)
		for _, p in ipairs(people) do
			paint(c.cells:Next(), p, nil, c.page, 0, y, W)
			y = y + Page.LINE
		end
		if note then y = c:Note(note, y + 2, W) else y = y + 6 end
	end
	list(L["EVL_NOT_PLACED"], model.free, #model.free == 0 and L[next(model.m.st.rows) and "EVL_ALL_PLACED" or "EVT_NOBODY"] or nil)
	if #model.silent > 0 then list(L["EVL_SILENT"], model.silent, L["EVL_SILENT_NOTE"]) end
	if #model.away > 0 then list(L["EVL_AWAY"], model.away) end
	c:Done(y)
end

-- The groups, as many side by side as fit; then the reserve and who is not taken, in the same columns.
local function drawGroups(c, model, width)
	local W, y = width - 2 * V.PAD, 0
	c.page:SetWidth(W)
	c:Start()
	local cols = max(1, min(4, floor((W + 12) / (Page.CELL + 12))))
	local each = floor((W - (cols - 1) * 12) / cols)
	local function flat(title, people, group, numbered)   -- a list that has no end
		y = c:Head(("%s (%d)"):format(title, #people), 0, y, W, group)
		local n = #people + (model.edit and 1 or 0)
		for i = 1, n do
			paint(c.cells:Next(), people[i], group, c.page, ((i - 1) % cols) * (each + 12), y + floor((i - 1) / cols) * Page.LINE, each, numbered and people[i] and i .. ". " or nil)
		end
		y = y + ceil(n / cols) * Page.LINE + 8
	end
	if model.access == "fdcp" then
		y = c:Note(L["EVL_FDCP"], y, W, "text-2")
		if model.night then
			flat(L["EVL_IN_RAID"], model.night.raid)
			flat(L["REVF_BENCH"], model.night.bench)
		else y = c:Note(L["EVL_FDCP_NONE"], y, W) end
		return c:Done(y)
	end
	for first = 1, model.shown, cols do
		for g = first, min(model.shown, first + cols - 1) do
			local x, group = (g - first) * (each + 12), model.groups[g]
			local at = c:Head(LM.GroupName(g), x, y, each, g)
			for i = 1, LM.SEATS do paint(c.cells:Next(), group[i], g, c.page, x, at + (i - 1) * Page.LINE, each) end
		end
		y = y + 22 + LM.SEATS * Page.LINE + 8
	end
	if model.edit or #model.groups[LM.RESERVE] > 0 then flat(L["REVF_RESERVE"], model.groups[LM.RESERVE], LM.RESERVE, true) end
	if model.run and (model.edit or #model.groups[LM.NOT_TAKEN] > 0) then flat(L["REVF_NOTTAKEN"], model.groups[LM.NOT_TAKEN], LM.NOT_TAKEN) end
	c:Done(y)
end

-- The roles against the event's numbers, and who could fill a short one with the MS2 of the season (EVT-36).
local function drawRoles(c, f, model, width)
	local W = width - 2 * V.PAD
	c.page:SetWidth(W)
	c:Start()
	f.lines:Start()
	local y = c:Head(L["EVL_ROLES"], 0, 0, W)
	for _, r in ipairs(model.roles) do
		local h = f.lines:Next()
		put(h, c.page, 0, y, W)
		ns.Assets.SetIcon(h.icon, ns.Assets.RoleIcon(r.role), true)
		h.text:SetText(L["SEASON_FIELD_" .. r.role:upper()])
		Theme.Text(h.n, r.short and "warn" or r.max and "ok" or "text-2")
		h.n:SetText(r.max and ("%d/%d"):format(r.n, r.max) or tostring(r.n))
		y = y + Page.LINE
	end
	y = y + 8
	for _, offer in ipairs(model.offers) do
		y = c:Head(L["EVL_ALSO"]:format(L["SEASON_ROLE_" .. offer.role:upper()]), 0, y, W)
		for _, p in ipairs(offer.people) do
			paint(c.cells:Next(), p, nil, c.page, 0, y, W)
			y = y + Page.LINE
		end
		y = y + 6
	end
	if #model.offers > 0 then y = c:Note(L["EVL_ALSO_NOTE"], y, W) end
	f.lines:Done()
	c:Done(y)
end

-- What the foot says: what was just done, the player that waits for a place, a newer line-up, what is not saved, who saved it.
function Page.Foot(model)
	if Page.said then return Page.said.text, Page.said.token end
	if model.loading then return L["EVT_LOADING"], "text-3" end
	if Page.chosen and model.edit then return L["EVL_CHOSEN"]:format(escape((V.Who(Page.chosen)))), "text-1" end
	if model.newer then return LM.Text("newer"), "warn" end
	if model.unsaved > 0 then return L["EVL_UNSAVED"]:format(model.unsaved), "warn" end
	local rec = model.saved
	if rec and rec.p ~= "" then
		return L["EVL_BY"]:format(escape((V.Who(rec.author))), ns.Dates.Time(rec.time)) .. (ns.RecordState and ns.RecordState.Mark(ns.GuildEvents.SET, rec.id) or ""), "text-3"
	end
	return model.edit and L["EVL_HINT"] or "", "text-3"
end

-- The buttons and the words at the foot; returns its height.
local function drawFoot(f, model, width, narrow)
	local W = width - 2 * V.PAD
	local words, token = Page.Foot(model)
	Widgets.Say(f.say, words, token)
	local EI = ns.EventsInvite
	f.invite:SetShown((model.edit and EI.Can("invite")) and true or false)   -- only a client that has the calls (M32.12a)
	f.arrange:SetShown((model.edit and EI.Can("arrange")) and true or false)
	local buttons = {}
	for _, b in ipairs({ f.invite, f.arrange, f.clear, f.restore, f.undo, f.fill, f.save }) do
		if b ~= f.invite and b ~= f.arrange then b:SetShown(model.edit) end
		if b:IsShown() then buttons[#buttons + 1] = b end
	end
	if not model.edit then
		put(f.say, f.bar, V.PAD, 12, W)
		return 24 + high(f.say, 14)
	end
	f.clear:SetEnabled(model.placed > 0 or #model.groups[LM.RESERVE] > 0 or #model.groups[LM.NOT_TAKEN] > 0)
	local seated = #EI.People(model) > 0
	f.invite:SetEnabled(seated)
	f.arrange:SetEnabled(seated)
	f.restore:SetEnabled(model.unsaved > 0)
	f.undo:SetEnabled(model.canUndo)
	f.save:SetEnabled(model.unsaved > 0)
	local room = 0
	for _, b in ipairs(buttons) do room = room + (b:GetWidth() or 90) + 8 end
	if narrow or W - room < 300 then   -- the words above the buttons
		put(f.say, f.bar, V.PAD, 10, W)
		local y = 10 + high(f.say, 14) + 8
		return y + Widgets.Flow(f.bar, buttons, W, 32, 8, V.PAD, y) + 10
	end
	local last
	for i = #buttons, 1, -1 do
		buttons[i]:ClearAllPoints()
		if last then buttons[i]:SetPoint("RIGHT", last, "LEFT", -8, 0) else buttons[i]:SetPoint("RIGHT", f.bar, "RIGHT", -V.PAD, 0) end
		last = buttons[i]
	end
	f.say:ClearAllPoints()
	f.say:SetPoint("LEFT", f.bar, "LEFT", V.PAD, 0)
	f.say:SetPoint("RIGHT", last, "LEFT", -12, 0)
	return 56
end

function Page:Draw(page)
	local model = LM.Model(self.key)
	self.model = model
	if not model or not model.access and not model.loading then self:Close() return false end   -- deleted, or nothing to show here any more
	self.frame = self.frame or build(page)
	local f = self.frame
	f:Show()
	local width = page:GetWidth() or 0
	local narrow = V.Narrow(width)
	if width < 100 then width = 900 end
	f.narrow = narrow
	f.count:SetText(model.edit and (model.limit and ("%d/%d"):format(model.placed, model.limit) or tostring(model.placed)) or "")
	Theme.Text(f.count, model.limit and model.placed > model.limit and "warn" or "text-1")
	f.title:ClearAllPoints()
	f.title:SetPoint("LEFT", f.back, "RIGHT", 12, 0)
	f.title:SetPoint("RIGHT", f.count, "LEFT", -8, 0)
	f.title:SetText(L["EVL_TITLE"] .. V.SEP .. escape(model.m.e.n))
	local top = Page.HEAD
	for _, region in ipairs({ f.field, f.suggest }) do region:SetShown(model.edit) end
	if model.edit then
		local wide = narrow and floor(width * 0.5) or 240
		put(f.field, f, 0, top, wide)
		put(f.suggest, f, wide + 12, top + 9, width - wide - 12)
		self:Suggest()
		top = top + 40
	end
	f.parts:SetShown(narrow and model.edit)
	if narrow and model.edit then
		f.parts:Select(self.part)
		put(f.parts, f, 0, top)
		top = top + 40
	end
	local foot = drawFoot(f, model, width, narrow)
	f.bar:SetHeight(foot)
	local three = model.edit and not narrow
	f.free:SetShown(three or model.edit and narrow and self.part == "free")
	f.roles:SetShown(three or model.edit and narrow and self.part == "roles")
	f.groups:SetShown(three or not model.edit or self.part == "groups")
	local function stand(c, x, w)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
		c:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, foot + V.GAP)
		c:SetWidth(w)
		return w
	end
	if f.free:IsShown() then drawFree(f.free, model, stand(f.free, 0, three and Page.LEFT or width)) end
	if f.roles:IsShown() then drawRoles(f.roles, f, model, stand(f.roles, three and width - Page.RIGHT or 0, three and Page.RIGHT or width)) end
	if f.groups:IsShown() then
		drawGroups(f.groups, model, stand(f.groups, three and Page.LEFT + V.GAP or 0, three and width - Page.LEFT - Page.RIGHT - 2 * V.GAP or width))
	end
	return true
end

if ns.addon then ns.addon.ScheduleLineup = Page end
