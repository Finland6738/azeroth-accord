-- The side panel that makes a bank request, on the Requests page of the Bank view, and the dialog of a rejection
-- (SPEC-08 BANK-20..BANK-26, docs/specs/ui-style.md §9.6: a side sheet). Lua 5.1.
--
-- The panel opens from the [Request] button of an item's row, with that item loaded, or empty from [New request] (gold,
-- or an item the bank does not hold). It holds the kind (Withdraw, Deposit, Donation), the item, how many (gold while the
-- item box is empty), an optional tip in gold (withdrawals of an item only) and a reason. For a withdrawal the item box picks from
-- the bank as this character sees it (BANK-25): a list under the box, filtered by what is typed, with the quantity the
-- bank holds; the line under the box says it with the age of the snapshot (the provenance label) and the quantity stops
-- there. An item link or an item number pasted into the box still works. After [Send request] the panel says so and
-- offers the Inbox, where the request is.
--
-- It stands like the member card: beside the Accord window; in the guild window's panel at the right of the page or, when
-- the page is narrow, over it. Esc closes it (it is in UISpecialFrames; while it is open beside the Accord window, the
-- window leaves that list, so the first Esc closes the panel alone).
--
-- The kind and the picked item are Mode.kind and Mode.picked of UI/BankRequests.lua, which has the plain functions.
local ADDON_NAME, ns = ...
ns = ns or {}
local Form = {}
ns.BankRequestForm, ns.modules = Form, ns.modules or {}
ns.modules.BankRequestForm = Form

local View, Mode = ns.BankView, ns.BankRequestsView
if not (View and Mode) then return end
local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, tostring, floor, max = type, ipairs, tostring, math.floor, math.max

Form.NAME = "AzerothAccordBankRequestPanel"
Form.REJECT_NAME = "AzerothAccordBankRejectDialog"
Form.GAP = 8
Form.WHEEL = 36

local function trim(s) return type(s) == "string" and (s:gsub("^%s+", ""):gsub("%s+$", "")) or "" end
local function sheet() return ns.MemberCard end

---------------------------------------------------------------------------------------------------------------------
-- Esc: the Accord window steps out of UISpecialFrames while the panel is open (Widgets.HoldEscape, review UI-01)
---------------------------------------------------------------------------------------------------------------------
local function holdWindow()
	if Form.frame then Widgets.HoldEscape(Form.frame, Form.NAME) end
end

---------------------------------------------------------------------------------------------------------------------
-- The fields
---------------------------------------------------------------------------------------------------------------------
local function closePicker(f)
	if f.picker then f.picker:Hide() end
end

-- The Tip box is for a withdrawal of an item only: a gold withdrawal takes no tip (review U-09).
local function wantsTip(f)
	return Mode.kind == "withdraw" and trim(f.item:GetText()) ~= ""
end

-- The line under the item box of a withdrawal (how many the bank holds, and how old that is) and the quantity's caption.
local function updateLines(f)
	local withdraw = Mode.kind == "withdraw"
	f.amountLabel:SetText(L[trim(f.item:GetText()) == "" and "BANKREQ_AMOUNT_GOLD" or "BANKREQ_AMOUNT_ITEM"])
	f.stock:SetShown(withdraw)
	if not withdraw then
		f.prov:SetSource(nil)
		return
	end
	local line = Mode.BankLine(f.item:GetText(), Mode.picked)
	f.stock:SetText(line.text)
	f.prov:SetSource(line.info)
end

-- The quantity box stops at what the bank holds.
local function capAmount(f)
	if Mode.kind ~= "withdraw" then return end
	local capped = Mode.CappedAmount(f.item:GetText(), f.amount:GetText(), Mode.picked)
	if capped then f.amount:SetText(capped) end
end

-- The list under the item box: the bank items that match what is typed. Closed for a deposit or a donation, for a pasted
-- link, and when nothing matches.
local function openPicker(f)
	if Mode.kind ~= "withdraw" then return closePicker(f) end
	local text = f.item:GetText() or ""
	if Mode.picked and Mode.picked.text == text then text = "" end   -- a chosen item: the whole list again
	if text:find("item:", 1, true) then return closePicker(f) end
	local choices = Mode.Choices(text)
	if #choices == 0 then return closePicker(f) end
	local offset = f.picker:IsShown() and f.list.offset or 0
	f.list:SetChoices(choices)
	f.list:Scroll(offset)
	f.picker:Show()
end

local function pick(f, id)
	for _, c in ipairs(f.list.choices) do
		if c.id == id then
			local text = c.name or tostring(id)
			Mode.picked = { id = id, text = text }
			f.item:SetText(text)
			break
		end
	end
	f.list:Clear()
	closePicker(f)
	f.item:ClearFocus()
	capAmount(f)
	View:Redraw()
end

local function buildPicker(f)
	local picker = CreateFrame("Frame", nil, f)
	picker:SetFrameStrata("DIALOG")
	picker:SetToplevel(true)
	picker:SetSize(sheet().WIDTH - 2 * sheet().DENSE_PAD, Mode.PICKER_ROWS * Widgets.HEIGHT.small + 8)
	picker:SetPoint("TOPLEFT", f.item, "BOTTOMLEFT", 0, -2)
	picker:Hide()
	local catcher = CreateFrame("Button", nil, picker)   -- a click anywhere else closes the list
	catcher:SetFrameStrata("DIALOG")
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameLevel(max(picker:GetFrameLevel() - 1, 0))
	catcher:SetScript("OnClick", function() closePicker(f) end)
	f.picker, f.catcher = picker, catcher
	f.list = Widgets.ChoiceList(picker, { rows = Mode.PICKER_ROWS, width = sheet().WIDTH - 2 * sheet().DENSE_PAD,
		menu = true, onSelect = function(id) pick(f, id) end })
	f.list:SetPoint("TOPLEFT", picker, "TOPLEFT", 0, 0)
	f.item.edit:HookScript("OnEditFocusGained", function() openPicker(f) end)
	f.item.edit:HookScript("OnMouseDown", function() openPicker(f) end)
	f.item.edit:HookScript("OnEscapePressed", function() closePicker(f) end)
	f.item.edit:HookScript("OnEnterPressed", function() closePicker(f) end)
end

local function clear(f)
	f.item:SetText("")
	f.amount:SetText("")
	f.gift:SetText("")
	f.reason:SetText("")
end

local function send(f)
	closePicker(f)
	local ok, text, id = Mode.Submit({ kind = Mode.kind, item = f.item:GetText(), picked = Mode.picked,
		amount = f.amount:GetText(), tip = wantsTip(f) and f.gift:GetText() or nil, reason = f.reason:GetText() })
	if ok then
		Mode.picked = nil
		clear(f)
		Form.sent = { text = text, id = id }
		Widgets.Say(f.status, "", "text-2")
	else
		Widgets.Say(f.status, text or "", "err")
	end
	View:Redraw()
end

---------------------------------------------------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------------------------------------------------
local function caption(parent, text)
	local fs = Widgets.Text(parent, "Eyebrow", "text-3", "LEFT")
	if text then fs:SetText(text) end
	return fs
end

local function wrapped(parent, token)
	local fs = Widgets.Text(parent, "Small", token or "text-3", "LEFT")
	fs:SetWordWrap(true)
	fs:SetJustifyV("TOP")
	return fs
end

function Form:Build(parent)
	local f = Widgets.SideSheet(parent, { name = self.NAME, width = sheet().WIDTH, height = 200,
		onClose = function() Form:Close() end, closeLabel = L["WINDOW_CLOSE"] })
	f:Hide()
	f:EnableMouse(true)
	f.title:SetText(L["BANKREQ_NEW"])
	Widgets.CloseOnEscape(self.NAME)

	-- the fields scroll in a page too low for them; Send and its answer stay at the foot
	f.scroll = CreateFrame("ScrollFrame", nil, f)
	f.page = CreateFrame("Frame", nil, f.scroll)
	f.page:SetSize(sheet().WIDTH, 1)
	f.scroll:SetScrollChild(f.page)
	f.scroll:EnableMouseWheel(true)
	f.scroll:SetScript("OnMouseWheel", function(scroll, delta)
		closePicker(f)
		local range = max(0, (Form.height or 0) - (scroll:GetHeight() or 0))
		local at = (scroll:GetVerticalScroll() or 0) - delta * Form.WHEEL
		scroll:SetVerticalScroll(math.min(range, max(0, at)))
	end)
	local page = f.page

	local kinds = ns.BankRequests and ns.BankRequests.KINDS or { "withdraw", "deposit", "donation" }
	f.kinds = Widgets.ChipRow(page, function(kind)
		Mode.kind = kind
		closePicker(f)
		View:Redraw()
	end)
	local items = {}
	for i, kind in ipairs(kinds) do items[i] = { id = kind, text = Mode.KindText(kind) } end
	f.kinds:SetItems(items, Mode.kind)
	f.kindButtons = f.kinds.buttons
	for i, b in ipairs(f.kindButtons) do b.kind = kinds[i] end
	f.tip = wrapped(page)
	f.itemLabel = caption(page)
	f.item = Widgets.EditBox(page, { dense = true, maxLetters = 120, onChange = function(_, user)
		if not f.picker then return end   -- the panel is still being built
		if f.gift:IsShown() ~= wantsTip(f) then Form:Refresh() end   -- the Tip box comes and goes with the item
		if user then
			Mode.picked = nil
			Form.sent = nil
			openPicker(f)
			capAmount(f)
		end
		updateLines(f)
	end })
	f.stock = wrapped(page)
	f.prov = Widgets.Provenance(page)   -- who read the bank and how old the snapshot is (M7.2)
	f.amountLabel = caption(page)
	f.amount = Widgets.EditBox(page, { dense = true, maxLetters = 9, onChange = function(_, user)
		if user then capAmount(f) end
	end })
	f.giftLabel = caption(page, L["BANKREQ_GIFT"])
	f.gift = Widgets.EditBox(page, { dense = true, maxLetters = 6 })
	f.reasonLabel = caption(page, L["BANKREQ_REASON"])
	f.reason = Widgets.EditBox(page, { dense = true, maxLetters = 120 })

	f.send = Widgets.Button(f, { text = L["BANKREQ_SEND"], icon = ns.Assets.ActionIcon("BANKREQ_SEND"), style = "filled",
		dense = true, onClick = function() send(f) end })
	f.status = wrapped(f, "text-2")

	-- after Send: the confirmation, the way to the list and a new, empty request
	f.done = wrapped(f, "ok")
	f.inbox = Widgets.Button(f, { text = L["BANKREQ_GO_INBOX"], icon = "inbox", style = "filled", dense = true,
		onClick = function() Form:GoToInbox() end })
	f.again = Widgets.Button(f, { text = L["BANKREQ_NEW"], icon = "plus", style = "text", dense = true,
		onClick = function() Form:Open() end })

	buildPicker(f)
	-- with the list of items open, Enter on the item closes it and sends nothing; Tab leaves it closed behind
	Widgets.FormKeys({ f.item, f.amount, f.gift, f.reason }, function(edit)
		if edit == f.item.edit and f.picker:IsShown() then return nil end
		return f.send
	end)
	f.item.edit:HookScript("OnTabPressed", function() closePicker(f) end)
	f:SetScript("OnShow", function() holdWindow() end)
	f:SetScript("OnHide", function()
		closePicker(f)
		if not f:IsShown() then   -- closed (Esc, the cross), not only hidden with the window
			View:Layout()
			local t = View:Table()
			if t then t:Refresh() end
		end
	end)
	self.frame = f
	return f
end

-- Places the fields for the panel's width; returns the height they take.
local function place(f, width, pad)
	local inner = width - 2 * pad
	local y, gap = 0, Form.GAP
	local function at(region, x, w)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", f.page, "TOPLEFT", x or pad, -y)
		if w then region:SetWidth(w) end
	end
	local function text(fs)
		at(fs, pad, inner)
		y = y + max(14, fs:GetStringHeight() or 14) + gap
	end
	local shown = {}
	for _, b in ipairs(f.kinds.buttons) do if b:IsShown() then shown[#shown + 1] = b end end
	local chips = max(Widgets.HEIGHT.small, Widgets.Flow(f.kinds, shown, inner, Widgets.HEIGHT.small, gap))
	at(f.kinds, pad, inner)
	f.kinds:SetHeight(chips)
	y = y + chips + gap
	text(f.tip)
	at(f.itemLabel)
	y = y + 16
	at(f.item, pad, inner)
	y = y + Widgets.HEIGHT.dense + 4
	if f.stock:IsShown() then
		text(f.stock)
		if f.prov:IsShown() then
			at(f.prov)
			y = y + max(14, f.prov:GetHeight() or 14) + gap
		end
	else
		y = y + gap - 4
	end
	local tip = f.gift:IsShown()
	local half = tip and floor((inner - gap) / 2) or inner
	at(f.amountLabel)
	at(f.giftLabel, pad + half + gap)
	y = y + 16
	at(f.amount, pad, half)
	at(f.gift, pad + half + gap, half)
	y = y + Widgets.HEIGHT.dense + gap
	at(f.reasonLabel)
	y = y + 16
	at(f.reason, pad, inner)
	return y + Widgets.HEIGHT.dense + gap
end

function Form:Refresh()
	local f = self.frame
	if not (f and f:IsShown()) then return end
	local Card = sheet()
	local width = f:GetWidth() or 0
	if width < 100 then width = Card.WIDTH end
	local pad = self.detached and Card.PAD or Card.DENSE_PAD
	if f.pad ~= pad then f:SetPad(pad) end
	local inner = width - 2 * pad
	local sent = self.sent
	f.scroll:SetShown(not sent)
	f.send:SetShown(not sent)
	f.status:SetShown(not sent)
	f.done:SetShown(sent ~= nil)
	f.inbox:SetShown(sent ~= nil)
	f.again:SetShown(sent ~= nil)
	if sent then
		closePicker(f)
		f.done:ClearAllPoints()
		f.done:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -f.header)
		f.done:SetWidth(inner)
		f.done:SetText(sent.text)
		local y = f.header + max(14, f.done:GetStringHeight() or 14) + 16
		f.inbox:ClearAllPoints()
		f.inbox:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -y)
		f.again:ClearAllPoints()
		f.again:SetPoint("TOPLEFT", f.inbox, "BOTTOMLEFT", 0, -Form.GAP)
		return
	end
	f.kinds:Select(Mode.kind)
	f.tip:SetText(L["BANKREQ_TIP_" .. Mode.kind:upper()])
	local withdraw = Mode.kind == "withdraw"
	f.itemLabel:SetText(L[withdraw and "BANKREQ_ITEM_BANK" or "BANKREQ_ITEM"])
	f.item:SetPlaceholder(L[withdraw and "BANKREQ_ITEM_HINT_BANK" or "BANKREQ_ITEM_HINT"])
	f.gift:SetShown(wantsTip(f))
	f.giftLabel:SetShown(wantsTip(f))
	if f.picker:IsShown() then openPicker(f) end
	updateLines(f)
	f.send:ClearAllPoints()
	f.send:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", pad, pad)
	f.send:SetWidth(inner)
	f.status:ClearAllPoints()
	f.status:SetPoint("BOTTOMLEFT", f.send, "TOPLEFT", 0, Form.GAP)
	f.status:SetWidth(inner)
	local said = f.status:GetText() or ""
	local foot = pad + Widgets.HEIGHT.dense + Form.GAP + (said ~= "" and max(14, f.status:GetStringHeight() or 14) + Form.GAP or 0)
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -f.header)
	f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, foot)
	f.picker:SetWidth(inner)
	f.list:SetWidth(inner)
	self.height = place(f, width, pad)
	f.page:SetSize(width, max(1, self.height))
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
end

-- Beside the Accord window; in the guild window's panel at the right of the page or, when the page is narrow, over it.
function Form:Place()
	local f, view = self.frame, View.frame
	if not (f and view and f:IsShown()) then return end
	local Card = sheet()
	local win = Card.DetachedHost()
	self.detached = win ~= nil
	f:ClearAllPoints()
	if win then
		self.narrow = false
		Card.PlaceDetached(f, win)
		return
	end
	local width = view:GetWidth() or 0
	self.narrow = width > 0 and width < Card.WIDE
	if self.narrow then
		f:SetPoint("TOPLEFT", view.card, "TOPLEFT", 0, 0)
		f:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
		f:SetWidth(max(Card.WIDTH, width - (view.viewsAtSide and 0 or (view.menu:GetWidth() or 0) + View.MENU_GAP)))
	else
		f:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 0)
		f:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
		f:SetWidth(Card.WIDTH)
	end
	f:SetFrameLevel((view:GetFrameLevel() or 1) + 20)
end

-- The room the page leaves at its right.
function Form:Inset()
	local f = self.frame
	if f and f:IsShown() and not self.narrow and not self.detached then return sheet().WIDTH + Form.GAP end
	return 0
end

function Form:IsShown() return self.frame ~= nil and self.frame:IsShown() end

-- The item the open panel asks to withdraw, or nil (its row is marked in the list).
function Form:SelectedItem()
	if not (self:IsShown() and not self.sent and Mode.picked) then return nil end
	return Mode.picked.id
end

-- Opens the panel on the Requests page: a withdrawal, with spec.item (and spec.name, spec.count, spec.reason) loaded, or
-- empty; spec.note is a line to show over Send. Returns false while the Bank view is not built.
function Form:Open(spec)
	if not View.frame then return false end
	spec = spec or {}
	local f = self.frame or self:Build(View.frame)
	View.mode = "requests"
	Mode.kind = "withdraw"
	Mode.picked = spec.item and { id = spec.item, text = spec.name or tostring(spec.item) } or nil
	self.sent = nil
	closePicker(f)
	clear(f)
	if Mode.picked then f.item:SetText(Mode.picked.text) end
	if spec.count then f.amount:SetText(tostring(spec.count)) end
	if spec.reason then
		f.reason:SetText(ns.BankRequests.CleanText(spec.reason))
	end
	Widgets.Say(f.status, spec.note or "", "text-2")
	f.scroll:SetVerticalScroll(0)
	f:Show()
	holdWindow()
	View:Redraw()
	return true
end

-- Hides the panel; the page is not drawn again (View:Redraw calls this when another mode takes over).
function Form:Hide()
	self.sent = nil
	if self.frame and self.frame:IsShown() then self.frame:Hide() end
end

function Form:Close()
	self:Hide()
	View:Redraw()
end

function Form:GoToInbox()
	local id = self.sent and self.sent.id
	self:Hide()
	Mode.showClosed = false
	return Mode.Reveal(id)
end

---------------------------------------------------------------------------------------------------------------------
-- The reason of a rejection
---------------------------------------------------------------------------------------------------------------------
function Form:BuildReject()
	if self.reject then return self.reject end
	local D = Widgets.DIALOG
	local d = Widgets.Dialog(UIParent, self.REJECT_NAME, { width = 420, height = 224 })
	d:SetTitle(L["BANKREQ_REJECT_TITLE"])
	d.body = Widgets.Text(d.card, "Small", "text-2", "LEFT")
	d.body:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.pad, -64)
	d.body:SetPoint("TOPRIGHT", d.card, "TOPRIGHT", -D.pad, -64)
	d.label = caption(d.card, L["BANKREQ_REJECT_REASON"])
	d.label:SetPoint("TOPLEFT", d.card, "TOPLEFT", D.pad, -92)
	d.reason = Widgets.EditBox(d.card, { width = 420 - 2 * D.pad, dense = true, maxLetters = 120 })
	d.reason:SetPoint("TOPLEFT", d.label, "BOTTOMLEFT", 0, -4)
	d.cancel = Widgets.Button(d.card, { text = L["BANKREQ_CANCEL"], style = "text", dense = true,
		onClick = function() d:Close() end })
	d.ok = Widgets.Button(d.card, { text = L["BANKREQ_REJECT"], icon = ns.Assets.ActionIcon("BANKREQ_REJECT"),
		style = "filled", dense = true, onClick = function() Form:Reject() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.reason }, d.ok)
	self.reject = d
	return d
end

-- An officer pressed [Reject] on the row `row`: asks for the reason before the request is rejected.
function Form:AskReason(row)
	local d = self:BuildReject()
	d.id = row.id
	d.body:SetText(L["BANKREQ_REJECT_BODY"]:format(row.name or "?", row.what or ""))
	d.reason:SetText("")
	d:Open()
	return d
end

function Form:Reject()
	local d = self.reject
	if not (d and d.id) then return false end
	local id = d.id
	d.id = nil
	d:Close()
	return Mode.Press(id, "rejected", d.reason:GetText())
end

if ns.Window and ns.Window.WhenMoved then
	ns.Window.WhenMoved(function()
		if Form.detached and Form:IsShown() then Form:Place() Form:Refresh() end
	end)
end

if ns.addon then
	ns.addon.BankRequestForm = Form
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function()
			Form:Hide()
			if Form.reject then Form.reject.id = nil Form.reject:Close() end
		end)
	end
end
