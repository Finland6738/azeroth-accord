-- ApplyForm: the Apply area of a discovered guild and the application form (M22.2; SPEC-25 §15.8; ADR 0038; SPEC-10
-- Q224-Q229, Q233; owner's decisions 1, 2, 5, 7 and 8 of docs/roadmap/M22-guild-applications.md). Lua 5.1.
--
-- The area is a button and one line under it: Apply when this player may apply (ApplyModel.Button), else off with the
-- reason in words and, after a withdrawal, the day it opens again; the same words are in the button's tooltip, never
-- only there. The Discover page puts it in the guild page's Apply slot, under the tags (UI/GuildPage.lua, M20.7), with
-- one call (ApplyForm.Hook) and tells it the guild it shows (area:Update(entry)); the area keeps itself current on
-- APPLICATION_CHANGED.
--
-- The form is a dialog in two steps: (1) the message (required, ApplyModel.Check; a counter of the characters), the roles
-- of the character's class and a language, both optional, the details the character adds by itself (name, class, level,
-- item level: never typed), and the note that a player applies to a guild only once; *Next* checks the message.
-- (2) the confirmation: what is sent, to whom, and the same note; *Send application* calls Applications:Apply. Esc or
-- *Cancel* closes it and nothing is sent; with a message written, both ask first (#481): *Keep writing* or *Discard*.
-- While Apply is off for want of a member asked, the area has *Ask now* (ApplyModel.AskNow). The steps work without a frame (Form:Open/SetMessage/Next/Back/Send), so the
-- tests drive them; the dialog only draws Form.state.
--
--   Form.Hook(slot, relayout) -> area  Form.Attach(parent) -> area
--   area:Update(entry | guild name | nil | false) -> height (0 when hidden)
--   Form:Open(guildSpec) -> true | false, why
--   Form:SetMessage(text)  Form:ToggleRole(bit)  Form:SetLanguage(i)
--   Form:Next() -> true | false, error text      Form:Back()      Form:Send() -> record | false, error text
--   Form:Close()                 closes at once (sent, or the player joined a guild)
--   Form:Dismiss()               *Cancel* and Esc: asks first when there is a message to lose
--   Form:Keep()  Form:Discard()  the two answers
local ADDON_NAME, ns = ...
ns = ns or {}
local Form = {}
ns.ApplyForm, ns.modules = Form, ns.modules or {}
ns.modules.ApplyForm = Form

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, max = type, ipairs, math.max

Form.NAME = "AzerothAccordApplyDialog"
Form.DISCARD = "AzerothAccordApplyDiscardDialog"
Form.WIDTH, Form.HEIGHT = 480, 500
Form.PAD = 24
Form.AREA_BUTTON = 36
Form.areas = {}       -- every area made, to keep them current
Form.state = nil      -- { guild, message, roles, lang, stage = "form" | "confirm", error, sent }

local function M() return ns.ApplyModel end
local function Ap() return ns.Applications end

---------------------------------------------------------------------------------------------------------------------
-- The steps (no frames)
---------------------------------------------------------------------------------------------------------------------
function Form:Open(guildSpec)
	local b = M().Button(guildSpec)
	if not b.show then return false, b.why or "off" end
	if not b.enabled then return false, b.why end
	local roles = 0
	for _, r in ipairs(M().RoleChoices()) do if r.on then roles = roles + r.bit end end
	if self.discard then self.discard.answered = true self.discard:Close() end
	self.state = { guild = guildSpec, name = type(guildSpec) == "table" and guildSpec.g or guildSpec, message = "",
		roles = roles, lang = 0, stage = "form" }
	self:Draw()
	if self.dialog then self.dialog:Open() end
	return true
end

function Form:SetMessage(text)
	local s = self.state
	if not s then return end
	s.message = type(text) == "string" and text or ""
	s.error = nil
	self:Draw(true)
end

function Form:ToggleRole(bit)
	local s = self.state
	if not s then return end
	local En = ns.ProfileEnums
	if En.HasRole(s.roles, bit) then s.roles = s.roles - bit else s.roles = s.roles + bit end
	self:Draw()
end

function Form:SetLanguage(i)
	local s = self.state
	if not s then return end
	s.lang = type(i) == "number" and i or 0
	self:Draw()
end

-- Step 1 -> 2: the message must be there (APP-05).
function Form:Next()
	local s = self.state
	if not s then return false end
	local clean, err = M().Check(s.message)
	if not clean then
		s.error = err
		self:Draw()
		return false, err
	end
	s.stage, s.error = "confirm", nil
	self:Draw()
	return true
end

function Form:Back()
	local s = self.state
	if not s then return end
	s.stage = "form"
	self:Draw()
end

-- Step 2: sends. A refusal goes back to the form with the reason.
function Form:Send()
	local s = self.state
	if not (s and s.stage == "confirm") then return false end
	local clean, err = M().Check(s.message)
	if not clean then
		s.stage, s.error = "form", err
		self:Draw()
		return false, err
	end
	local rec, why, info = Ap():Apply(s.guild, { m = s.message, ro = s.roles > 0 and s.roles or nil,
		lg = s.lang > 0 and s.lang or nil })
	if not rec then
		s.stage, s.error = "form", M().ErrorText(why, info)
		self:Draw()
		return false, s.error, why
	end
	if ns.addon then ns.addon:Print(L["APP_SENT"]:format(rec.g)) end
	self:Close()
	return rec
end

function Form:Close()
	self.state = nil
	if self.dialog then self.dialog:Close() end
	if self.discard then self.discard.answered = true self.discard:Close() end
end

local function written(s) return s ~= nil and s.message:find("%S") ~= nil end

local function buildDiscard()
	local d = Widgets.Dialog(UIParent, Form.DISCARD, { width = 440, height = 200 })
	d:SetTitle(L["APP_DISCARD_TITLE"])
	d.body = Widgets.Text(d.card, "Body", "text-2", "LEFT")
	d.body:SetWordWrap(true)
	d.body:SetPoint("TOPLEFT", d.card, "TOPLEFT", Form.PAD, -64)
	d.body:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -Form.PAD, -64)
	d.body:SetText(L["APP_DISCARD_TEXT"])
	d.cancel = Widgets.Button(d.card, { text = L["APP_KEEP"], style = "text", dense = true, onClick = function() Form:Keep() end })
	d.ok = Widgets.Button(d.card, { text = L["APP_DISCARD"], style = "filled", dense = true,
		onClick = function() Form:Discard() end })
	d:SetActions({ d.cancel, d.ok })
	-- Esc on the question keeps the message
	d:SetScript("OnHide", function(self)
		if self:IsShown() or self.answered then return end   -- the whole interface was hidden, or a button answered
		ns.Compat.After(0, function() if not self.answered then Form:Keep() end end)
	end)
	return d
end

-- The question: the form is out of the way meanwhile, its state kept.
local function ask()
	local s = Form.state
	if not s then return end
	s.asking = true
	if not (CreateFrame and UIParent and Widgets and Widgets.Dialog) then return end
	Form.discard = Form.discard or buildDiscard()
	Form.discard.answered = false
	if Form.dialog then Form.dialog:Close() end
	Form.discard:Open()
end

function Form:Dismiss()
	if not written(self.state) then return self:Close() end
	ask()
end

function Form:Keep()
	local s = self.state
	if not (s and s.asking) then return end
	s.asking = nil
	if self.discard then self.discard.answered = true self.discard:Close() end
	self:Draw()
	if self.dialog then self.dialog:Open() end
end

function Form:Discard() self:Close() end

function Form:IsOpen() return self.state ~= nil end

---------------------------------------------------------------------------------------------------------------------
-- The dialog
---------------------------------------------------------------------------------------------------------------------
local function text(card, font, token)
	local fs = Widgets.Text(card, font, token, "LEFT")
	fs:SetWordWrap(true)
	if fs.SetJustifyV then fs:SetJustifyV("TOP") end
	return fs
end

local function build()
	local P, W = Form.PAD, Form.WIDTH
	local inner = W - 2 * P
	local d = Widgets.Dialog(UIParent, Form.NAME, { width = W, height = Form.HEIGHT })
	local card = d.card
	d:SetTitle("")
	local function at(region, y, width)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", card, "TOPLEFT", P, -y)
		if width then region:SetWidth(width) end
	end
	-- step 1
	d.once = text(card, "Small", "text-2")
	at(d.once, 60, inner)
	d.details = text(card, "Small", "text-3")
	at(d.details, 108, inner)
	d.msgLabel = Widgets.Text(card, "BodyMedium", "text-1", "LEFT")
	at(d.msgLabel, 134)
	d.msgLabel:SetText(L["APP_FORM_MESSAGE"])
	d.field = Widgets.TextArea(card)
	at(d.field, 154)
	d.field:SetSize(inner, 112)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(Ap().MSG_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function(self, user) if user then Form:SetMessage(self:GetText()) end end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	Widgets.Tooltip.Attach(d.field, { L["APP_FORM_MESSAGE"], L["APP_FORM_MESSAGE_TIP"] })
	d.edit = edit
	d.count = Widgets.Text(card, "Small", "text-3", "RIGHT")
	d.count:SetPoint("TOPRIGHT", card, "TOPRIGHT", -P, -270)
	d.rolesLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	at(d.rolesLabel, 292)
	d.rolesLabel:SetText(L["APP_FORM_ROLES"])
	d.chips = {}
	d.langLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.lang = Widgets.Select(card, { width = 200, choices = M().LanguageChoices(), filter = true,
		filterHint = L["GRPC_TYPE_TO_FILTER"], onSelect = function(v) Form:SetLanguage(v) end })
	Widgets.Tooltip.Attach(d.lang, { L["APP_FORM_LANG"], L["APP_FORM_LANG_TIP"] }, "BOTTOM")
	d.langLabel:SetText(L["APP_FORM_LANG"])
	-- step 2
	d.confirm = text(card, "Body", "text-1")
	at(d.confirm, 60, inner)
	d.preview = text(card, "Body", "text-2")
	d.confirmOnce = text(card, "Small", "text-2")
	-- both
	d.status = text(card, "Small", "err")
	d.cancel = Widgets.Button(card, { text = L["APP_CANCEL"], style = "text", dense = true, onClick = function() Form:Dismiss() end })
	d.next = Widgets.Button(card, { text = L["APP_NEXT"], style = "filled", dense = true, onClick = function() Form:Next() end })
	d.back = Widgets.Button(card, { text = L["APP_BACK"], icon = ns.Assets.ActionIcon("APP_BACK"), style = "text", dense = true,
		onClick = function() Form:Back() end })
	d.send = Widgets.Button(card, { text = L["APP_SEND"], icon = ns.Assets.ActionIcon("APP_SEND"), style = "filled", dense = true,
		width = 180, onClick = function() Form:Send() end })
	-- Esc: the game hides the dialog before anyone can refuse, so the question comes a frame later (the game is still
	-- walking its list of frames to close). Hidden with the whole interface (IsShown stays true), nothing changes.
	d:SetScript("OnHide", function(self)
		local s = Form.state
		if self:IsShown() or not s or s.asking then return end
		if not written(s) then Form.state = nil return end
		s.asking = true
		ns.Compat.After(0, function() if Form.state == s then ask() end end)
	end)
	return d
end

-- The role chips of this character's class, made again when the class changes (another character).
local function chips(d, s)
	local choices = M().RoleChoices()
	for i, r in ipairs(choices) do
		local chip = d.chips[i]
		if not chip then
			chip = Widgets.Chip(d.card, { text = r.text, onClick = function(self) Form:ToggleRole(self.bit) end })
			d.chips[i] = chip
		end
		chip.bit = r.bit
		if chip.SetLabel then chip:SetLabel(r.text) end
		chip:SetSelected(ns.ProfileEnums.HasRole(s.roles, r.bit))
		chip:Show()
	end
	for i = #choices + 1, #d.chips do d.chips[i]:Hide() end
	local shown = {}
	for i = 1, #choices do shown[i] = d.chips[i] end
	return Widgets.Flow(d.card, shown, Form.WIDTH - 2 * Form.PAD, 32, 8, Form.PAD, 312)
end

-- Draws Form.state on the dialog (built the first time). `typing`: only the counter and the error change.
function Form:Draw(typing)
	local s = self.state
	if not s then return end
	if not (CreateFrame and UIParent and Widgets and Widgets.Dialog) then return end
	local d = self.dialog or build()
	self.dialog = d
	d.count:SetText(M().Count(s.message))
	Widgets.Say(d.status, s.error or "", "err")
	if typing then return end
	local form = s.stage == "form"
	d:SetTitle(L[form and "APP_FORM_TITLE" or "APP_CONFIRM_TITLE"]:format(s.name or "?"))
	for _, r in ipairs({ d.once, d.details, d.msgLabel, d.field, d.count, d.rolesLabel, d.langLabel, d.lang, d.cancel, d.next }) do
		r:SetShown(form)
	end
	for _, r in ipairs({ d.confirm, d.preview, d.confirmOnce, d.back, d.send }) do r:SetShown(not form) end
	local P, inner = Form.PAD, Form.WIDTH - 2 * Form.PAD
	if form then
		d.once:SetText(L["APP_ONCE"])
		d.details:SetText(M().Details())
		if (d.edit:GetText() or "") ~= s.message then d.edit:SetText(s.message) end
		local used = chips(d, s)
		local roleCount = #M().RoleChoices()
		d.rolesLabel:SetShown(roleCount > 0)
		local y = 312 + max(used, 0) + 12
		d.langLabel:ClearAllPoints()
		d.langLabel:SetPoint("TOPLEFT", d.card, "TOPLEFT", P, -y)
		d.lang:ClearAllPoints()
		d.lang:SetPoint("TOPLEFT", d.card, "TOPLEFT", P, -(y + 18))
		d.lang:Select(s.lang or 0, true)
		d:SetActions({ d.cancel, d.next })
	else
		for _, c in ipairs(d.chips) do c:Hide() end
		d.confirm:SetText(L["APP_CONFIRM_TEXT"]:format(s.name or "?"))
		local y = 60 + max(16, d.confirm:GetStringHeight() or 16) + 12
		d.preview:ClearAllPoints()
		d.preview:SetPoint("TOPLEFT", d.card, "TOPLEFT", P, -y)
		d.preview:SetWidth(inner)
		d.preview:SetText(M().Details() .. "\n\n" .. (Ap().CleanMessage(s.message) or ""))
		y = y + max(16, d.preview:GetStringHeight() or 16) + 12
		d.confirmOnce:ClearAllPoints()
		d.confirmOnce:SetPoint("TOPLEFT", d.card, "TOPLEFT", P, -y)
		d.confirmOnce:SetWidth(inner)
		d.confirmOnce:SetText(L["APP_ONCE"])
		d:SetActions({ d.back, d.send })
	end
	d.status:ClearAllPoints()
	d.status:SetPoint("BOTTOMLEFT", d.card, "BOTTOMLEFT", P, P + Widgets.HEIGHT.dense + 10)
	d.status:SetWidth(inner)
end

---------------------------------------------------------------------------------------------------------------------
-- The Apply area
---------------------------------------------------------------------------------------------------------------------
local function areaUpdate(area, entry)
	if entry ~= nil then area.entry = entry end
	if entry == false then area.entry = nil end
	local b = M().Button(area.entry)
	area.model = b
	if not b.show then
		area:Hide()
		area:SetHeight(1)
		area.used = 0
		if area.onResize then area.onResize(area, 0) end
		return 0
	end
	area.button:SetLabel(b.label)
	area.button:SetEnabled(b.enabled)
	Widgets.Say(area.note, b.note or "", b.token or "text-3")
	area.askNow:SetShown(b.askNow == true)
	area.askNow:SetEnabled(b.askNow == true and not b.askBusy)
	local width = area:GetWidth() or 0
	if width <= 0 then width = 260 end
	area.note:SetWidth(max(120, width))
	local h = Form.AREA_BUTTON + 6 + max(14, area.note:GetStringHeight() or 14)
	if b.askNow then h = h + 6 + Widgets.HEIGHT.small end
	area:SetHeight(h)
	area.used = h
	area:Show()
	if area.onResize then area.onResize(area, h) end
	return h
end

-- The Apply area on `parent` (the caller anchors it). area:Update(entry) with a Discovered entry ({ g, f, ... }), a
-- guild name, nil (the same guild again) or false (none): returns the height it takes, 0 when hidden.
function Form.Attach(parent)
	local area = CreateFrame("Frame", nil, parent)
	area:SetHeight(1)
	local function click() if area.entry then Form:Open(area.entry) end end
	-- the page's own glossy pill (Guild Finder's primary button, M20.7) where it exists, else the kit's filled button
	if Widgets.GlossButton then
		area.button = Widgets.GlossButton(area, { text = L["APP_APPLY"], icon = ns.Assets.ActionIcon("APP_APPLY"),
			kind = "primary", size = "md", onClick = click })
		area.button:SetPoint("TOP", area, "TOP", 0, 0)
	else
		area.button = Widgets.Button(area, { text = L["APP_APPLY"], icon = ns.Assets.ActionIcon("APP_APPLY"), style = "filled",
			width = 160, onClick = click })
		area.button:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
	end
	Widgets.Tooltip.Attach(area.button, function()
		local b = area.model
		local lines = { L["APP_APPLY"], L["APP_APPLY_TIP"] }
		if b and b.note and b.note ~= "" then lines[#lines + 1] = { text = b.note, token = b.token or "text-3" } end
		return lines
	end, "BOTTOM")
	area.note = Widgets.Text(area, "Small", "text-3", "CENTER")
	area.note:SetWordWrap(true)
	area.note:SetPoint("TOP", area, "TOP", 0, -(Form.AREA_BUTTON + 6))
	area.askNow = Widgets.Button(area, { text = L["APP_ASK_NOW"], icon = ns.Assets.ActionIcon("APP_ASK_NOW"), style = "outlined",
		height = Widgets.HEIGHT.small, onClick = function() Form.AskNow(area) end })
	area.askNow:SetPoint("TOP", area.note, "BOTTOM", 0, -6)
	area.askNow:Hide()
	Widgets.Tooltip.Attach(area.askNow, { L["APP_ASK_NOW"], L["APP_ASK_NOW_TIP"] }, "BOTTOM")
	area.Update = areaUpdate
	area:Hide()
	Form.areas[#Form.areas + 1] = area
	return area
end

-- *Ask now* (#481): the page stays on this guild while the member targeted is asked.
function Form.AskNow(area)
	local entry = area and area.entry
	if not entry then return false end
	local V, Di = ns.DiscoverView, ns.Discovered
	if V and Di and type(entry) == "table" and Di:Get(Di.IdOf(entry) or "") then V.opened = Di.IdOf(entry) end
	local request, why = M().AskNow(entry)
	Form.RefreshAreas()
	return request, why
end

-- The hook of a guild page (UI/Discover.lua): the area fills `slot`, the empty frame UI/GuildPage.lua keeps under the
-- tags (page.applySlot), and tells it the height it takes (slot.used, which the page reads as it lays out). The page
-- calls area:Update(entry) before it draws; when an answer changes the area's height, `relayout()` draws the page again.
function Form.Hook(slot, relayout)
	local area = Form.Attach(slot)
	area:SetPoint("TOPLEFT", slot, "TOPLEFT", 0, 0)
	area:SetPoint("TOPRIGHT", slot, "TOPRIGHT", 0, 0)
	area.onResize = function(_, h)
		slot.used = h
		slot:SetHeight(max(1, h))
	end
	area.relayout = relayout
	return area
end

function Form.RefreshAreas()
	for _, area in ipairs(Form.areas) do
		local before = area.used
		area:Update()
		if area.relayout and area.used ~= before then area.relayout() end
	end
end

if ns.addon then
	ns.addon.ApplyForm = Form
	if ns.Bus then
		ns.Bus:On("APPLICATION_CHANGED", function() Form.RefreshAreas() end)
		ns.Bus:On("DISCOVERY_UPDATED", function() Form.RefreshAreas() end)
		ns.Bus:On("GUILD_CHANGED", function()
			Form:Close()
			ns.ApplyModel.asked = nil
			Form.RefreshAreas()
		end)
		ns.Bus:On("DEMO_CHANGED", function() Form.RefreshAreas() end)
	end
end
