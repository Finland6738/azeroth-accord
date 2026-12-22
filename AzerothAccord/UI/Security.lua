-- SecurityView: the "Security" page of the Officers tab, the dialog of a label and the "Security" section of the member
-- card (M21.5; SPEC-26 §8, ADR 0037). Lua 5.1.
-- Only an officer sees any of it (SecurityModel.Allowed: an officer and the switch `security`). Nothing here changes the game
-- or a character (SEC-01): a label is a note among the officers, and the page only suggests where to look.
--   View.Columns(width)         the columns of the page for a table `width` points wide (the narrow ones first to go)
--   View:Open(guid)             the Officers tab on the Security page
--   View:OpenLabel(guid, name)  the dialog that sets or removes the label of a character
--   View:Choose(label)          the label chosen in the dialog ("suspected" | "verified" | "legit" | "malicious")
--   View:Save()                 saves the dialog's label and reason; returns true, or false and a reason
--   View:Remove()               removes the label of the dialog's character
--   View:PressRemove()          the Remove button: the first press asks (it says Confirm), the second removes
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.SecurityView, ns.modules = View, ns.modules or {}
ns.modules.SecurityView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, pairs, tostring = type, ipairs, pairs, tostring

View.PAGE_ID = "security"
View.WIDTH, View.HEIGHT = 460, 380
View.INFO_HEIGHT = 40
View.NARROW = { facts = 1000, coverage = 820, main = 640 }   -- the table width under which a column leaves (SPEC-26 §8.4)
View.filter = { light = "all", label = "any", cleared = false, former = false, search = "" }

local function Model() return ns.SecurityModel end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end

local function classColor(classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function View.Columns(width)
	width = width or 1200
	local M = Model()
	local function col(id, key, opts)
		opts.id, opts.title = id, L[key]
		opts.text = function(r) return M.Text(r, id) end
		return opts
	end
	local out = {
		col("name", "SEC_COL_NAME", { flex = 1.4, value = function(r) return r.name end,
			render = function(cell, r)
				cell:SetText(M.Text(r, "name"))
				Theme.ClassText(cell, classColor(r.classFile))
			end }),
	}
	if width >= View.NARROW.main then out[#out + 1] = col("main", "SEC_COL_MAIN", { flex = 1.2, value = function(r) return r.main end }) end
	out[#out + 1] = col("light", "SEC_COL_LIGHT", { flex = 2, value = function(r) return r.sortKey end,
		render = function(cell, r)
			cell:SetText(M.Text(r, "light"))
			Theme.Text(cell, "text-1")
		end })
	if width >= View.NARROW.facts then out[#out + 1] = col("facts", "SEC_COL_FACTS", { flex = 3.4, sortable = false }) end
	out[#out + 1] = col("label", "SEC_COL_LABEL", { flex = 1.2, value = function(r) return r.label and r.label.label or nil end })
	if width >= View.NARROW.coverage then
		out[#out + 1] = col("coverage", "SEC_COL_COVERAGE", { width = 90, align = "RIGHT", mono = true,
			value = function(r) return r.res.window and r.res.window.m or 0 end })
	end
	return out
end

-- The character of a row, when it has a card (one that left the guild has none).
local function rowGUID(r) return not r.former and r.guid or nil end

local function labelMenu(r)
	local M = Model()
	local items = { { text = escape(r.name), header = true } }
	if ns.SecurityScore:CanLabel() then
		items[#items + 1] = { text = L["SEC_SET_LABEL"], onClick = function() View:OpenLabel(r.guid, r.name) end }
		if r.label then items[#items + 1] = { text = L["SEC_CLEAR_LABEL"], onClick = function()
			-- the menu is the first press: the dialog opens with its button already asking
			if View:OpenLabel(r.guid, r.name) then View:PressRemove() end
		end } end
	end
	-- only the header: no menu of its own
	if #items == 1 and r.former then return {} end
	return items
end

local function chips(f, key, onSelect)
	local bar = Widgets.ChipRow(f, onSelect)
	f[key] = bar
	return bar
end

local function build(f, officers)
	f.info = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.info:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -2)
	f.info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.info:SetWordWrap(true)
	f.info:SetJustifyV("TOP")
	local top = View.INFO_HEIGHT
	chips(f, "lights", function(id) View.filter.light = id officers:Redraw() end):SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top)
	f.lights:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	chips(f, "labels", function(id) View.filter.label = id officers:Redraw() end):SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top - 40)
	f.labels:SetWidth(10)
	local function toggle(key, text)
		return Widgets.Chip(f, { text = text, onClick = function(chip)
			View.filter[key] = not View.filter[key]
			chip:SetSelected(View.filter[key])
			officers:Redraw()
		end })
	end
	f.cleared = toggle("cleared", L["SEC_SHOW_CLEARED"])
	f.former = toggle("former", L["SEC_SHOW_FORMER"])
	f.table = Widgets.DataTable(f, View.Columns(f:GetWidth()), { emptyIcon = "security", emptyText = L["SEC_EMPTY_OBSERVING"],
		memory = "officers.security", sort = { id = "light", desc = true }, member = rowGUID, menu = labelMenu,
		rowSetup = function(row)
			Widgets.Tooltip.Attach(row, function(r)
				return r.data and ns.MemberCard.ClickHint(Model().Tip(r.data.guid, r.data.name), rowGUID(r.data)) or nil
			end, "LEFT")
		end })
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -top - 80)
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 20)
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 2)
	-- the prime band (M21.9): only while the format 2 switch is on, only for an officer
	f.bandFrom = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.bandFrom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 30)
	f.bandFrom:SetText(L["SEC_BAND_FROM"])
	local function choices(first, last)
		local list = {}
		for h = first, last do list[#list + 1] = { id = h, text = Model().BandHour(h) } end
		return list
	end
	local function pick()
		if f.painting then return end
		local ok, text = Model().SetBand(f.bandStart:Selected(), f.bandEnd:Selected())
		say(f.bandStatus, text or "", "err")
		if not ok then View.PaintBand(f) end
		officers:Redraw()
	end
	f.bandStart = Widgets.Select(f, { width = 92, choices = choices(0, 23), onSelect = pick })
	f.bandStart:SetPoint("LEFT", f.bandFrom, "RIGHT", 8, 0)
	f.bandTo = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.bandTo:SetPoint("LEFT", f.bandStart, "RIGHT", 8, 0)
	f.bandTo:SetText(L["SEC_BAND_TO"])
	f.bandEnd = Widgets.Select(f, { width = 92, choices = choices(1, 24), onSelect = pick })
	f.bandEnd:SetPoint("LEFT", f.bandTo, "RIGHT", 8, 0)
	f.bandStatus = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.bandStatus:SetPoint("LEFT", f.bandEnd, "RIGHT", 12, 0)
	for _, part in ipairs({ f.bandStart, f.bandEnd }) do
		Widgets.Tooltip.Attach(part, { L["SEC_BAND_TITLE"], L["SEC_BAND_TIP"], L["SEC_HINT"] }, "TOP")
	end
	f.shownWidth = nil
end

-- The line over the table: the channel is on the page's own header; here what was observed and the hint.
function View.InfoText(t)
	local M = Model()
	local _, cov = ns.SecurityScore:Window("Player-0-0", t)
	return L["SEC_INFO"]:format(math.floor((cov or 0) / 60), L[ns.Officer.ChannelProven() and "SEC_CHANNEL_OK" or "SEC_CHANNEL_NO"],
		L["SEC_HINT"])
end

-- Shows the band in use in the two fields.
function View.PaintBand(f)
	local a, b = Model().Band()
	f.painting = true
	f.bandStart:Select(a, true)
	f.bandEnd:Select(b, true)
	f.painting = false
end

local function refresh(f, officers)
	local M = Model()
	local filter = View.filter
	filter.search = officers.search or ""
	local lights = {}
	for _, id in ipairs(M.LIGHT_FILTERS) do lights[#lights + 1] = { id = id, text = L[M.LIGHT_KEYS[id]] } end
	f.lights:SetItems(lights, filter.light)
	local labels = { { id = "any", text = L["SEC_LABEL_ANY"] }, { id = "none", text = L["SEC_LABEL_NONE"] } }
	for _, id in ipairs(ns.SecurityScore.LABEL_ORDER) do labels[#labels + 1] = { id = id, text = L[ns.SecurityScore.LABELS[id]] } end
	f.labels:SetItems(labels, filter.label)
	f.labels:SetWidth(f.labels.width or 10)
	f.cleared:ClearAllPoints()
	f.cleared:SetPoint("LEFT", f.labels, "RIGHT", 16, 0)
	f.former:ClearAllPoints()
	f.former:SetPoint("LEFT", f.cleared, "RIGHT", 6, 0)
	f.cleared:SetSelected(filter.cleared)
	f.former:SetSelected(filter.former)
	local width = f.table:GetWidth() or 0
	local band = (width >= View.NARROW.facts and 3) or (width >= View.NARROW.coverage and 2) or (width >= View.NARROW.main and 1) or 0
	if f.shownWidth ~= band then
		f.shownWidth = band
		f.table:SetColumns(View.Columns(width))
	end
	local showBand = M.BandVisible()
	for _, part in ipairs({ f.bandFrom, f.bandStart, f.bandTo, f.bandEnd, f.bandStatus }) do part:SetShown(showBand) end
	f.table:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, showBand and 64 or 20)
	if showBand then View.PaintBand(f) end
	local observing = M.Observing()
	f.info:SetText(View.InfoText())
	local rows = observing and {} or M.Rows(filter)
	View.rows = rows
	f.table:SetEmptyText(L[observing and "SEC_EMPTY_OBSERVING" or "SEC_EMPTY_NONE"])
	f.table:SetData(rows, true)
	f.count:SetText(observing and "" or L["SEC_COUNT"]:format(#rows))
end

function View:Open(guid)
	local O = ns.OfficersView
	if not (O and Model().Allowed()) then return false end
	return O:OpenPage(View.PAGE_ID)
end

if ns.OfficersView then
	ns.OfficersView.AddPage(View.PAGE_ID, { label = L["OFF_PAGE_SECURITY"], order = 35, build = build, refresh = refresh,
		visible = function() return Model().Allowed() == true end })
end

---------------------------------------------------------------------------------------------------------------------
-- The dialog of a label
---------------------------------------------------------------------------------------------------------------------
local function buildDialog()
	local w, h = View.WIDTH, View.HEIGHT
	local d = Widgets.Dialog(UIParent, "AzerothAccordSecurityLabelDialog", { width = w, height = h })
	local card = d.card
	d:SetTitle("")
	d.hint = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.hint:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -8)
	d.hint:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.hint:SetWordWrap(true)
	d.hint:SetText(L["SEC_LABEL_HELP"])
	d.chips = Widgets.ChipRow(card, function(id) View:Choose(id) end)
	d.chips:SetPoint("TOPLEFT", d.hint, "BOTTOMLEFT", 0, -14)
	d.reasonLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.reasonLabel:SetPoint("TOPLEFT", d.chips, "BOTTOMLEFT", 0, -16)
	d.reasonLabel:SetText(L["SEC_REASON"])
	d.reason = Widgets.EditBox(card, { width = w - 48, dense = true, maxBytes = ns.SecurityScore.REASON_BYTES })
	d.reason:SetPoint("TOPLEFT", d.reasonLabel, "BOTTOMLEFT", 0, -6)
	d.status = Widgets.Text(card, "Small", "text-2", "LEFT")
	d.status:SetPoint("TOPLEFT", d.reason, "BOTTOMLEFT", 0, -10)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.save = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SEC_SAVE_LABEL"), text = L["SEC_SAVE_LABEL"], style = "filled", onClick = function() View:Save() end })
	d.remove = Widgets.Button(card, { icon = ns.Assets.ActionIcon("SEC_CLEAR_LABEL"), text = L["SEC_CLEAR_LABEL"], style = "outlined", onClick = function() View:PressRemove() end })
	d.close = Widgets.Button(card, { text = L["COPY_CLOSE"], style = "text", onClick = function() d:Close() end })
	d:SetActions({ d.close, d.remove, d.save })
	Widgets.FormKeys({ d.reason }, d.save)
	return d
end

function View:OpenLabel(guid, name)
	local S = ns.SecurityScore
	if not (Model().Allowed() and S:CanLabel() and type(guid) == "string") then return nil end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	d.guid, d.name = guid, name
	d.title:SetText(L["SEC_LABEL_TITLE"]:format(escape(name or "?")))
	local items = {}
	for _, id in ipairs(S.LABEL_ORDER) do items[#items + 1] = { id = id, text = L[S.LABELS[id]] } end
	local label = S:Label(guid)
	d.choice = label and label.label or nil
	d.chips:SetItems(items, d.choice)
	d.reason:SetText(label and label.reason or "")
	d.remove:SetShown(label ~= nil)
	d.confirmArm = nil
	d.remove:SetLabel(L["SEC_CLEAR_LABEL"])
	say(d.status, "")
	d:Open()
	return d
end

function View:Choose(label)
	local d = self.dialog
	if not (d and ns.SecurityScore.LABELS[label]) then return false end
	d.choice = label
	d.chips:Select(label)
	say(d.status, label == "malicious" and L["SEC_REASON_NEEDED"] or "")
	return true
end

function View:Save()
	local d = self.dialog
	if not (d and d.guid) then return false, "guid" end
	if not d.choice then say(d.status, L["SEC_ERR_LABEL"], "err") return false, "label" end
	local ok, why = Model().Apply(d.guid, d.choice, d.reason:GetText())
	if not ok then say(d.status, Model().ErrorText(why), "err") return false, why end
	d:Close()
	return true
end

function View:PressRemove()
	local d = self.dialog
	if not (d and d.guid) then return false, "guid" end
	if not Widgets.Confirmed(d, "remove") then
		d.remove:SetLabel(L["CONFIRM_BUTTON"])
		return false, "armed"
	end
	return self:Remove()
end

function View:Remove()
	local d = self.dialog
	if not (d and d.guid) then return false, "guid" end
	local ok, why = Model().Apply(d.guid, "")
	if not ok then say(d.status, Model().ErrorText(why), "err") return false, why end
	d:Close()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The member card (officers only)
---------------------------------------------------------------------------------------------------------------------
function View.CardSection(entry)
	return Model().Section(entry, function(guid, name) View:OpenLabel(guid, name) end)
end

if ns.addon and ns.Bus then
	ns.Bus:On("MEMBER_CARD_CLOSED", function() Model().confirmArm = nil end)
end

if ns.MemberCard then
	ns.MemberCard.AddSection("security", 7.55, View.CardSection)
end

if ns.addon then
	ns.addon.SecurityView = View
	if ns.Bus then
		local function changed()
			if ns.MemberCard then ns.MemberCard:Refresh() end
			if ns.OfficersView then ns.OfficersView:Changed() end
			if ns.RosterView and ns.RosterView.Changed then ns.RosterView:Changed() end
		end
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == "seclabel" or set == "secwatch" then changed() end
		end)
		local function close() if View.dialog then View.dialog:Close() end end
		ns.Bus:On("ROLE_CHANGED", function() if not Model().Allowed() then close() end end)
		ns.Bus:On("GUILD_CHANGED", close)
		ns.Bus:On("OFFICER_PURGED", close)
	end
end
