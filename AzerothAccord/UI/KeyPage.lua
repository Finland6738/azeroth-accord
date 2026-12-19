-- KeyPage: the page "Key" of Settings (M30.4, SPEC-29 §10.3; Data/OwnKey.lua). Lua 5.1. It is there only while the new sync engine runs,
-- which no published version does.
--
--   This computer's key   what it is for, in plain words; while it is made, a bar and "Make it now": some seconds of mouse movement
--                         fill it (owner, 2026-12-16); a new one, for members and officers
--   Made outside the game for an officer, optional: how to make one with tools/officer-key.html, where to paste it, what never to do
--   Other keys            those that speak for this character and are not of this computer: "It is mine", "It is not mine"
-- Taking a key back asks until when it was good: a moment before anybody else could have it (the dialog; also the Guild Master's, for an
-- officer's key: UI/OfficerKeys.lua).
--
-- The pasted text is a secret: it goes to the engine and nowhere else, and the box is emptied at once, whatever the answer. It is never
-- printed, logged or saved here.
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.KeyPage, ns.modules = Page, ns.modules or {}
ns.modules.KeyPage = Page

local L, Widgets = ns.L, ns.Widgets
local ipairs, pairs, max, concat = ipairs, pairs, math.max, table.concat

Page.ID = "key"
Page.TOOL_URL = "https://github.com/Finland6738/azeroth-accord/blob/main/tools/officer-key.html"
Page.DAYS = { 1, 3, 7, 14 }      -- the moments that can be chosen: the lists of the last 14 days are kept (Engine/Retention.lua)
Page.WIDTH = 460
Page.PAINT = 0.1                 -- seconds between two paintings of the bar while the mouse moves

local function live()
	local e = ns.OwnKey
	return e and ns.Store and ns.Store:OnEngine() and e.State() and e or nil
end
function Page.Visible() return live() ~= nil end

function Page.Name(writer) return ns.OwnKey.Name(writer) end
function Page.Day(day) return ns.Dates.Day(day * 86400 + 43200) end

---------------------------------------------------------------------------------------------------------------------
-- The dialog: until when was it good
---------------------------------------------------------------------------------------------------------------------
-- The choices: { { days or nil (never), text } }. A key that this computer had was the player's for a time; an unknown one perhaps never.
function Page.Choices(kind)
	local out = {}   -- kind: "unknown", "old", "mine", or "officer" (the Guild Master's page)
	if kind == "unknown" then out[1] = { text = L["KEY_BACK_NEVER"] } end
	for _, d in ipairs(Page.DAYS) do out[#out + 1] = { days = d, text = d == 1 and L["KEY_BACK_DAY"] or L["KEY_BACK_DAYS"]:format(d) } end
	if kind ~= "unknown" then out[#out + 1] = { text = L["KEY_BACK_NEVER"] } end
	return out
end

local function buildDialog()
	local d = Widgets.Dialog(UIParent, "AzerothAccordKeyDialog", { width = Page.WIDTH, height = 400 })
	local card = d.card
	d:SetTitle("")
	d.text = Widgets.Text(card, "Body", "text-2", "LEFT")
	d.text:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -8)
	d.text:SetWidth(Page.WIDTH - 48)
	d.text:SetWordWrap(true)
	d.text:SetText(L["KEY_BACK_TEXT"])
	d.rows = {}
	for i = 1, #Page.DAYS + 1 do
		local b = CreateFrame("Button", nil, card)
		b:SetSize(Page.WIDTH - 48, 28)
		b:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 124 + (#Page.DAYS + 1 - i) * 30)
		b.selected = Widgets.Selection(b)
		Widgets.RowHover(b)
		b.label = Widgets.Text(b, "Body", "text-1", "LEFT")
		b.label:SetPoint("LEFT", b, "LEFT", 10, 0)
		b:SetScript("OnClick", function() Page.Pick(i) end)
		d.rows[i] = b
	end
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 76)
	d.status:SetWidth(Page.WIDTH - 48)
	d.status:SetWordWrap(true)
	d.go = Widgets.Button(card, { icon = ns.Assets.ActionIcon("KEY_TAKE_BACK"), text = L["KEY_TAKE_BACK"], style = "filled", onClick = function() Page.TakeBack() end })
	d.close = Widgets.Button(card, { text = L["COPY_CLOSE"], style = "text", onClick = function() d:Close() end })
	d:SetActions({ d.close, d.go })
	return d
end

local function paintChoices(d)
	for i, b in ipairs(d.rows) do
		b.label:SetText(d.choices[i] and d.choices[i].text or "")
		b.selected:SetShown(i == d.pick)
		ns.Theme.Text(b.label, i == d.pick and "on-secondary-container" or "text-1")
	end
	d.go:SetLabel(L[Widgets.IsArmed(d, "back") and "CONFIRM_BUTTON" or "KEY_TAKE_BACK"])
	d.go:SetEnabled(d.pick ~= nil)
end

function Page.OpenTakeBack(key)
	if not Page.dialog then Page.dialog = buildDialog() end
	local d = Page.dialog
	d.key, d.choices, d.pick, d.confirmArm = key, Page.Choices(key.kind), nil, nil
	d.title:SetText(L["KEY_BACK_TITLE"]:format(Page.Name(key.writer)))
	d.text:SetText(L[key.kind == "officer" and "KEY_BACK_TEXT_OFFICER" or "KEY_BACK_TEXT"])
	Widgets.Say(d.status, "", "text-2")
	paintChoices(d)
	d:Open()
	return d
end

-- One of the moments: what stays is worked out and said before the player confirms.
function Page.Pick(i)
	local d, e = Page.dialog, live()
	if not (d and e and d.choices[i]) then return end
	d.pick, d.confirmArm = i, nil
	local choice = d.choices[i]
	e.Stays(d.key.writer, choice.days, function(n)
		if d.choices[d.pick or 0] ~= choice then return end
		Widgets.Say(d.status, n > 0 and L["KEY_BACK_STAYS"]:format(n) or L["KEY_BACK_STAYS_NONE"], "text-2")
	end)
	paintChoices(d)
end

function Page.TakeBack()
	local d, e = Page.dialog, live()
	if not (d and e and d.pick) then return false end
	if not Widgets.Confirmed(d, "back") then paintChoices(d) return false, "armed" end
	local officer = d.key.kind == "officer"
	e.TakeBack(d.key.writer, d.choices[d.pick].days, function(ok, why)
		if not ok then Widgets.Say(d.status, L["KEY_ERR"]:format(tostring(why)), "err") return end
		d:Close()
		if ns.addon then ns.addon:Print(L[officer and "OKEYS_BACK_DONE" or "KEY_BACK_DONE"]) end
	end, officer and d.key.guid or nil)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local ERRORS = { shape = "KEY_ERR_SHAPE", checksum = "KEY_ERR_CHECKSUM", same = "KEY_ERR_SAME" }

-- "Use this key". The text leaves the box before anything else happens.
function Page.Use(info)
	local e = live()
	local text = info.paste:GetText() or ""
	info.paste:SetText("")
	if not e then return false end
	Widgets.Say(info.said, "", "text-2")
	e.Paste(text, function(ok, why)
		if ok then Widgets.Say(info.said, L["KEY_OK"], "ok") else Widgets.Say(info.said, ERRORS[why] and L[ERRORS[why]] or L["KEY_ERR"]:format(tostring(why)), "err") end
		Page.Refresh(info)
	end)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Some seconds of mouse movement: each new position of the pointer is one reading of the key being made (Data/OwnKey.lua)
---------------------------------------------------------------------------------------------------------------------
local function paintBar(info, s)
	info.own.bar:SetFraction(s and s.making or 0)
	if s and s.making then info.own.state:SetText(L[s.here and "KEY_NEW_BUSY" or "KEY_STATE_MAKING"]:format(math.floor(s.making * 100))) end
end

function Page.Still(info)
	info.moving, info.since = nil, nil
	info.holder:SetScript("OnUpdate", nil)
	Page.Refresh(info)
end

-- One frame of the game while the pointer is watched: a new position is a reading; the bar is painted again a few times a second.
function Page.Moved(info, elapsed)
	local e = live()
	local s = e and e.State()
	if not (s and s.making and s.making < 1 and not s.full) then return Page.Still(info) end
	local x, y = GetCursorPosition()
	if x ~= info.x or y ~= info.y then
		info.x, info.y = x, y
		e.Stir(x, y)
	end
	info.since = (info.since or 0) + (elapsed or 0)
	if info.since >= Page.PAINT then
		info.since = 0
		paintBar(info, e.State())
	end
end

-- "Make it now" and "Make a new key": the bar fills while the mouse moves.
function Page.Move(info, new)
	local e = live()
	if not e then return false end
	if new then e.New() end
	local s = e.State()
	if not (s and s.making and not s.full) then return false end
	info.moving = true
	info.holder:SetScript("OnUpdate", function(_, elapsed) Page.Moved(info, elapsed) end)
	Page.Refresh(info)
	return true
end

local function otherCard(info, i)
	local S = ns.SettingsView
	local c = S.StackCard(info.page)
	local k = { card = c }
	k.title = c:Add(S.CardText(c, "H2", "text-1"), 0)
	k.text = c:Add(S.CardText(c, "Body", "text-2"), 6)
	k.mine = c:Add(Widgets.Button(c, { icon = ns.Assets.ActionIcon("KEY_IS_MINE"), text = L["KEY_IS_MINE"], style = "tonal", dense = true,
		onClick = function() local e = live() if e and k.key then e.Know(k.key.writer) end end }), 10)
	k.back = c:Add(Widgets.Button(c, { icon = ns.Assets.ActionIcon("KEY_TAKE_BACK"), text = L["KEY_NOT_MINE"], style = "outlined", dense = true,
		onClick = function() if k.key then Page.OpenTakeBack(k.key) end end }), 8)
	info.others[i] = k
	return k
end

local function layout(info)
	local S = ns.SettingsView
	local width = S.PageWidth(info.scroll)
	info.intro:SetWidth(width)
	local cards = { info.own.card, info.officer.card }
	for _, k in ipairs(info.others) do cards[#cards + 1] = k.card end
	local height = S.Grid(info.page, cards, width, 2, info.intro:GetStringHeight() + S.CARD_GAP)
	info.height = max(1, height + 8)
	S.SetPageHeight(info.scroll, info.page, info.height)
end

function Page.Refresh(info)
	local e = live()
	local s = e and e.State()
	if not s then return end
	local own, officer = info.own, info.officer
	local lines = {}
	if s.revoked then lines[1] = L["KEY_STATE_REVOKED"]
	elseif s.here then lines[1] = L["KEY_STATE_HERE"]:format(Page.Name(s.writer)) end
	if s.clash then lines[#lines + 1] = L["KEY_CLASH"] end
	if s.full then lines[#lines + 1] = L["KEY_FULL"]:format(ns.Engine.Keys.TRIES)
	elseif s.making then lines[#lines + 1] = L[s.here and "KEY_NEW_BUSY" or "KEY_STATE_MAKING"]:format(math.floor(s.making * 100)) end
	own.state:SetText(concat(lines, "\n"))
	ns.Theme.Text(own.state, (s.revoked or s.clash or s.full) and "err" or "text-1")
	own.bar:SetShown(s.making ~= nil and not s.full)
	own.bar:SetFraction(s.making or 0)
	own.move:SetShown(info.moving == true)
	own.now:SetShown(s.making ~= nil and not s.full and not info.moving)
	own.new:SetShown(s.here and not s.making)           -- members and officers alike (owner, 2026-12-16)
	officer.card:SetShown(s.officer)
	officer.state:SetText(L[s.revoked and "KEY_STATE_REVOKED" or s.made == "outside" and "KEY_OFFICER_HERE" or "KEY_OUTSIDE_OPTIONAL"])
	ns.Theme.Text(officer.state, s.revoked and "warn" or "text-2")
	local others = e.Others()
	for i, key in ipairs(others) do
		local k = info.others[i] or otherCard(info, i)
		k.key = key
		k.title:SetText(L["KEY_KIND_" .. key.kind:upper()]:format(Page.Name(key.writer)))
		local text = {}
		if key.revoked then text[1] = L["KEY_REVOKED"] elseif key.kind == "unknown" then text[1] = L["KEY_UNKNOWN_WHAT"] end
		if key.since then text[#text + 1] = L["KEY_SINCE"]:format(Page.Day(key.since)) end
		local names = {}
		for n, guid in ipairs(key.by) do names[n] = ns.Provenance.AuthorName(guid) end
		if #names > 0 then text[#text + 1] = L["KEY_BY"]:format(concat(names, ", ")) end
		k.text:SetText(concat(text, "\n"))
		k.mine:SetShown(key.kind == "unknown" and not key.revoked)
		k.back:SetShown(not key.revoked)
		k.back:SetLabel(L[key.kind == "unknown" and "KEY_NOT_MINE" or "KEY_TAKE_BACK"])
		k.card:Show()
	end
	for i = #others + 1, #info.others do info.others[i].card:Hide() end
	info.intro:SetText(#others > 0 and L["KEY_OTHER_INTRO"] or L["KEY_OTHER_NONE"])
	layout(info)
end

function Page.Build(holder, f)
	local S = ns.SettingsView
	local info = { others = {} }
	f.key = info
	local scroll, page = S.ScrollPage(holder, info, "height", function() if info.officer then layout(info) end end)
	info.scroll, info.page, info.holder = scroll, page, holder
	info.intro = Widgets.Text(page, "Body", "text-2", "LEFT")
	info.intro:SetWordWrap(true)
	info.intro:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local c = S.StackCard(page)
	local own = { card = c }
	own.title = c:Add(S.CardText(c, "H2", "text-1"), 0)
	own.title:SetText(L["KEY_TITLE"])
	own.what = c:Add(S.CardText(c, "Body", "text-2"), 6)
	own.what:SetText(L["KEY_WHAT"])
	own.state = c:Add(S.CardText(c, "Body", "text-1"), 10)
	own.bar = c:Add(Widgets.ThinBar(c, { height = 6, width = 300 }), 8)
	own.move = c:Add(S.CardText(c, "Small", "accent"), 6)
	own.move:SetText(L["KEY_MOVE"])
	own.now = c:Add(Widgets.Button(c, { icon = ns.Assets.ActionIcon("KEY_MAKE_NOW"), text = L["KEY_MAKE_NOW"], style = "tonal", dense = true,
		onClick = function() Page.Move(info) end }), 8)
	own.plain = c:Add(S.CardText(c, "Small", "text-3"), 10)
	own.plain:SetText(L["KEY_PLAIN"])
	own.new = c:Add(Widgets.Button(c, { icon = ns.Assets.ActionIcon("KEY_NEW"), text = L["KEY_NEW"], style = "outlined", dense = true,
		onClick = function() Page.Move(info, true) end }), 10)
	Widgets.Tooltip.Attach(own.new, { L["KEY_NEW"], { text = L["KEY_NEW_TIP"], token = "text-2" } }, "TOP")
	info.own = own
	local o = S.StackCard(page)
	local officer = { card = o }
	officer.title = o:Add(S.CardText(o, "H2", "text-1"), 0)
	officer.title:SetText(L["KEY_OFFICER_TITLE"])
	officer.state = o:Add(S.CardText(o, "Body", "text-1"), 6)
	officer.steps = o:Add(S.CardText(o, "Body", "text-2"), 10)
	officer.steps:SetText(L["KEY_OFFICER_STEPS"])
	officer.address = o:Add(Widgets.Button(o, { icon = ns.Assets.ActionIcon("KEY_ADDRESS"), text = L["KEY_ADDRESS"], style = "text", dense = true,
		onClick = function() ns.CopyBox:Open(Page.TOOL_URL, L["KEY_ADDRESS_HINT"]) end }), 6)
	info.paste = o:Add(Widgets.EditBox(o, { width = 300, maxLetters = 120, dense = true, placeholder = L["KEY_PASTE_HINT"] }), 10)
	officer.use = o:Add(Widgets.Button(o, { icon = ns.Assets.ActionIcon("KEY_USE"), text = L["KEY_USE"], style = "filled", dense = true, onClick = function() Page.Use(info) end }), 8)
	info.said = o:Add(S.CardText(o, "Small", "text-2"), 6)
	officer.never = o:Add(S.CardText(o, "Small", "warn"), 8)
	officer.never:SetText(L["KEY_OFFICER_NEVER"])
	info.officer = officer
	holder:SetScript("OnShow", function() Page.Refresh(info) end)
	holder:SetScript("OnHide", function() info.paste:SetText("") if info.moving then Page.Still(info) end end)
	Page.Refresh(info)
end

local function refreshVisible()
	for _, f in ipairs(ns.SettingsView and ns.SettingsView.instances or {}) do
		local holder = f.holders and f.holders[Page.ID]
		if holder and holder:IsVisible() and f.key then Page.Refresh(f.key) end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What the player has to know without opening the page
---------------------------------------------------------------------------------------------------------------------
local function open() ns.Shell:OpenView("settings:" .. Page.ID) end

function Page.ActionRows(t)
	local e, rows = live(), {}
	local s = e and e.State()
	if not s then return rows end
	local function add(key, urgency, title, detail) rows[#rows + 1] = { key = key, urgency = urgency, time = t, title = L[title], detail = L[detail], mark = key, open = open } end
	for _, k in ipairs(e.Strange()) do add("strange:" .. k.writer, 3, "KEY_ROW_STRANGER", "KEY_ROW_STRANGER_DETAIL") end
	if s.revoked then add("revoked", 3, "KEY_ROW_REVOKED", "KEY_ROW_REVOKED_DETAIL") end
	if s.clash then add("clash", 3, "KEY_ROW_CLASH", "KEY_ROW_CLASH_DETAIL") end
	return rows
end

if ns.SettingsView then
	ns.SettingsView.AddPage(Page.ID, { label = L["SET_PAGE_KEY"], order = 16, build = Page.Build, visible = Page.Visible })
end
if ns.Notify and ns.OwnKey then ns.OwnKey.Notices(open) end
if ns.Actions then
	ns.Actions:Register("key", { label = "SET_PAGE_KEY", order = 1, events = { "KEY_CHANGED", "ROLE_CHANGED", "GUILD_CHANGED" }, visible = Page.Visible,
		items = function(t) return Page.ActionRows(t) end })
end
if ns.addon then
	ns.addon.KeyPage = Page
	if ns.Bus then
		ns.Bus:On("KEY_CHANGED", refreshVisible)
		ns.Bus:On("ROLE_CHANGED", refreshVisible)
	end
end
