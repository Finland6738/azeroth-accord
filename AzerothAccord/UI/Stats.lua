-- StatsView and StatsEditor: the Stats page of the Builds destination and the officers' editor of a stat priority
-- (M18.11; SPEC-24 §9; ui-style §9). Lua 5.1.
--
-- Beside the class list and under the chips of UI/BuildsShell.lua, one card:
--   * at the top "Stat priority", its spec, content, author and day; officers "Edit" (outlined) and, without a
--     priority, "New stat priority" (tonal). The page has no filled button: the editor's Save is its main action;
--   * the note, then one row per stat in the officers' order: the rank, the name (the client's own string, so it follows
--     the client's language: BuildKit.StatName) and the row's short note in text-2. Stats tied by "=" share a band and a
--     rank. Between two bands the relation in large type (">" or "≥") with its words ("more important", "a little more
--     important"); inside a band "=" with "as important". A key this client does not know shows as the key.
-- Accessibility (ui-style §9): the relation is a symbol and words, never a colour alone; the order is also the rank
-- written on each row; rows are 40 high; the editor's controls have the sizes of §9.5 and every icon button a tooltip.
--
-- The editor (officers, SPEC-24 §9.2): a window over the page with the note and one row per stat: the rank, the name,
-- the relation with the next stat (a menu; none on the last row), the short note (20 bytes), Move up, Move down and
-- Remove; under the rows "Add stat" (a menu of the keys not used yet, until 12). Save (the one filled button), Cancel
-- (Confirm over changes), Save over it when another officer saved meanwhile (BKT-13), Remove (Confirm); never in combat.
-- Class, spec and content are the page's.
--   StatsView.Bands() -> { { rank, rows = { { key, name, note, rel } }, rel } }, StatsView:Refresh(), :OpenNew(), :OpenEdit()
--   StatsEditor:Open(), :Add(key), :Move(i, delta), :Drop(i), :SetRelation(i, rel), :SetNote(i, text), :Save(),
--   :Cancel(), :Remove(); .dialog, .items
local ADDON_NAME, ns = ...
ns = ns or {}
local View, Ed = {}, {}
ns.StatsView, ns.StatsEditor, ns.modules = View, Ed, ns.modules or {}
ns.modules.StatsView, ns.modules.StatsEditor = View, Ed

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, type, tostring, max, min, floor = ipairs, type, tostring, math.max, math.min, math.floor
local concat, tremove = table.concat, table.remove

View.PAD = 16
View.ROW = 40
View.REL = 32                 -- the row of a relation between two bands
View.EQ = 20                  -- the "=" between two rows of a band
View.RANK = 36                -- the column of the rank
View.WHEEL_STEP = 40

local function BK() return ns.BuildKit end
local function BS() return ns.BuildsShell end
local function C() return ns.Compat end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end

-- The symbol and the words of a relation (SPEC-24 §9.2): never the symbol alone.
View.GLYPH = { [">"] = ">", [">="] = ">=", ["="] = "=" }
View.WORDS = { [">"] = "BK_REL_GT", [">="] = "BK_REL_GE", ["="] = "BK_REL_EQ" }

function View.RelationText(rel) return View.GLYPH[rel] .. "  " .. L[View.WORDS[rel]] end

---------------------------------------------------------------------------------------------------------------------
-- What the page shows
---------------------------------------------------------------------------------------------------------------------
function View.Prio()
	local p = BS():Pick()
	return BK():Prio(p.cls, p.spec, p.ctx)
end

-- The bands of a priority: the stats tied by "=" together, each band with its rank and its relation with the next
-- band (">" or ">="; nil for the last).
function View.Bands(prio)
	prio = prio or View.Prio()
	local out = {}
	if not prio then return out end
	local band
	for _, e in ipairs(prio.rows) do
		if not band then
			band = { rank = #out + 1, rows = {} }
			out[#out + 1] = band
		end
		band.rows[#band.rows + 1] = { key = e.key, name = BK().StatName(e.key), note = e.note, rel = e.rel,
			known = BK().KnownStat(e.key) }
		if e.rel ~= "=" then
			band.rel = e.rel ~= "" and e.rel or nil
			band = nil
		end
	end
	return out
end

function View:OpenNew() return Ed:Open() end
function View:OpenEdit() return Ed:Open() end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function newRow(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(View.ROW)
	row.rank = Widgets.Text(row, "title-medium", "accent", "CENTER")
	row.rank:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.rank:SetWidth(View.RANK)
	row.name = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.name:SetWordWrap(false)
	row.name:SetPoint("LEFT", row, "LEFT", View.RANK + 8, 0)
	row.note = Widgets.Text(row, "body-small", "text-2", "LEFT")
	row.note:SetWordWrap(false)
	row.note:SetPoint("LEFT", row.name, "RIGHT", 12, 0)
	return row
end

local function newRelation(parent, small)
	local r = CreateFrame("Frame", nil, parent)
	r:SetHeight(small and View.EQ or View.REL)
	r.glyph = Widgets.Text(r, small and "title-medium" or "title-large", small and "text-2" or "accent", "CENTER")
	r.glyph:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.glyph:SetWidth(View.RANK)
	r.words = Widgets.Text(r, "label-medium", "text-3", "LEFT")
	r.words:SetPoint("LEFT", r, "LEFT", View.RANK + 8, 0)
	return r
end

local function newBand(parent)
	local b = CreateFrame("Frame", nil, parent)
	b.fill = Theme.Slice(b, "rr_fill_8", "surface-2", "BACKGROUND")
	b.fill:SetAllPoints(b)
	return b
end

local function pool(list, make, parent, i)
	if not list[i] then
		list[i] = make(parent)
		list[i]:SetFrameLevel((parent:GetFrameLevel() or 1) + 2)
	end
	return list[i]
end

function View.build(f)
	View.frame = f
	f.chrome = BS().Chrome(f)
	local card = Widgets.Card(f, {})
	f.card = card
	f.title = Widgets.Text(card, "title-medium", "text-1", "LEFT")
	f.title:SetWordWrap(false)
	f.subtitle = Widgets.Text(card, "body-small", "text-2", "LEFT")
	f.subtitle:SetWordWrap(false)
	f.edit = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_EDIT"), text = L["BUILDS_EDIT"], style = "outlined",
		dense = true, onClick = function() View:OpenEdit() end })
	f.new = Widgets.Button(card, { text = L["BK_STATS_NEW"], style = "tonal", dense = true, icon = "plus",
		onClick = function() View:OpenNew() end })
	f.scroll = CreateFrame("ScrollFrame", nil, card)
	f.page = CreateFrame("Frame", nil, f.scroll)
	f.page:SetSize(400, 1)
	f.scroll:SetScrollChild(f.page)
	f.scroll:EnableMouseWheel(true)
	f.scroll.height = 0
	f.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	f.note = Widgets.Text(f.page, "Body", "text-1", "LEFT")
	f.note:SetWordWrap(true)
	f.note:SetJustifyV("TOP")
	f.rows, f.rels, f.eqs, f.bands = {}, {}, {}, {}
	f.emptyIcon = Widgets.Icon(card, "analytics", 32, "text-3", "ARTWORK")
	f.empty = Widgets.Text(card, "Body", "text-2", "CENTER")
	f.empty:SetWordWrap(true)
	f.refresh = function() View.refresh(f) end
	f:SetScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

function View:Refresh()
	local f = self.frame
	if f and f:IsVisible() then View.refresh(f) end
end

local function hideAll(list) for _, x in ipairs(list) do x:Hide() end end

-- Lays the bands out from `top`; returns the height used.
local function layBands(f, bands, width, top)
	hideAll(f.rows) hideAll(f.rels) hideAll(f.eqs) hideAll(f.bands)
	local y, nRow, nEq = top, 0, 0
	for i, band in ipairs(bands) do
		local b = pool(f.bands, newBand, f.page, i)
		local start = y
		for j, d in ipairs(band.rows) do
			if j > 1 then
				nEq = nEq + 1
				local eq = pool(f.eqs, function(p) return newRelation(p, true) end, f.page, nEq)
				eq.glyph:SetText(View.GLYPH["="])
				eq.words:SetText(L[View.WORDS["="]])
				eq:ClearAllPoints()
				eq:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
				eq:SetWidth(width)
				eq:Show()
				y = y + View.EQ
			end
			nRow = nRow + 1
			local row = pool(f.rows, newRow, f.page, nRow)
			row.data = d
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
			row:SetWidth(width)
			-- the rank on every row of a band: the order is written, not only drawn
			row.rank:SetText(tostring(band.rank))
			row.name:SetText(d.known and d.name or escape(d.name))
			Theme.Text(row.name, d.known and "text-1" or "text-2")
			local nameW = min(row.name:GetStringWidth() or 0, floor(width * 0.6))
			row.name:SetWidth(max(40, nameW + 2))
			row.note:SetText(d.note ~= "" and escape(d.note) or "")
			row.note:SetWidth(max(40, width - View.RANK - 8 - nameW - 24))
			row:Show()
			y = y + View.ROW
		end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -start)
		b:SetSize(width, y - start)
		-- the band under its rows: rows and relations sit one level above it
		b:SetFrameLevel((f.page:GetFrameLevel() or 1) + 1)
		b:Show()
		if band.rel then
			local r = pool(f.rels, newRelation, f.page, i)
			r.glyph:SetText(View.GLYPH[band.rel])
			r.words:SetText(L[View.WORDS[band.rel]])
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
			r:SetWidth(width)
			r:Show()
			y = y + View.REL
		end
	end
	View.shown = nRow
	return y
end

function View.refresh(f)
	if not BS().On() then return end
	local x, y, width, height = f.chrome:Layout()
	local p = BS():Pick()
	local prio = View.Prio()
	local bands = View.Bands(prio)
	View.prio, View.bands = prio, bands
	local card, pad = f.card, View.PAD
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	card:SetSize(width, height)
	local inner = width - 2 * pad
	local writer = officer() and BK().Enabled()
	local empty = prio == nil

	f.edit:SetShown(writer and not empty)
	f.new:SetShown(writer and empty)
	local right = -pad
	if f.edit:IsShown() then
		f.edit:ClearAllPoints()
		f.edit:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, -pad)
		right = right - (f.edit:GetWidth() or 0) - 8
	end
	local titleRoom = max(80, inner + right + pad - 8)
	for _, fs in ipairs({ f.title, f.subtitle }) do fs:SetShown(not empty) fs:SetWidth(titleRoom) end
	f.title:ClearAllPoints()
	f.title:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -pad)
	f.subtitle:ClearAllPoints()
	f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.scroll:SetShown(not empty)
	f.emptyIcon:SetShown(empty)
	f.empty:SetShown(empty)
	if empty then
		hideAll(f.rows) hideAll(f.rels) hideAll(f.eqs) hideAll(f.bands)
		f.emptyIcon:ClearAllPoints()
		f.emptyIcon:SetPoint("TOP", card, "TOP", 0, -pad - 40)
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
		f.empty:SetWidth(max(200, inner - 32))
		f.empty:SetText(L["BK_STATS_EMPTY"])
		f.new:ClearAllPoints()
		f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
		View.drawn = (View.drawn or 0) + 1
		return
	end
	local rec = prio.rec
	f.title:SetText(L["BK_STATS_TITLE"])
	f.subtitle:SetText(L["BK_SUBTITLE"]:format(ns.Specs.Name(p.spec), BS().ContextName(p.ctx), nameOf(rec.author),
		ns.Dates.Day(rec.time)))
	local top = pad + 52
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -top)
	f.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, pad)
	local yy = 0
	f.note:SetShown(rec.note ~= "")
	if rec.note ~= "" then
		f.note:ClearAllPoints()
		f.note:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, 0)
		f.note:SetWidth(inner)
		f.note:SetText(escape(rec.note))
		yy = max(16, f.note:GetStringHeight() or 0) + 12
	end
	yy = layBands(f, bands, inner, yy) + 12
	f.scroll.height = yy
	f.page:SetSize(inner, max(1, yy))
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
	View.drawn = (View.drawn or 0) + 1
end

---------------------------------------------------------------------------------------------------------------------
-- The editor (officers)
---------------------------------------------------------------------------------------------------------------------
Ed.WIDTH, Ed.HEIGHT = 680, 720
Ed.PAD = 24
Ed.TOP = 176              -- the note
Ed.FOOT = 96
Ed.ROW = 40
Ed.items = {}

local ERRORS = { off = "BUILDS_ERR_OFF", guild = "BK_ERR_GUILD", demo = "BK_ERR_DEMO", authority = "BK_ERR_STATS_AUTHORITY",
	rate = "BK_ERR_RATE", class = "BK_ERR_CHOICE", spec = "BK_ERR_CHOICE", context = "BK_ERR_CHOICE",
	note = "BK_ERR_NOTE", lines = "BK_ERR_NOTE", stat = "BK_ERR_STAT", twice = "BK_ERR_STAT",
	relation = "BK_ERR_RELATION", statnote = "BK_ERR_STATNOTE", many = "BK_ERR_MANY", empty = "BK_ERR_STATS_EMPTY",
	size = "BK_ERR_STATS_SIZE", missing = "BK_ERR_STATS_MISSING" }
function Ed.ErrorText(why) return L[ERRORS[why] or "BK_ERR_STAT"] end

local function snapshot(d)
	local parts = { d.edit:GetText() or "" }
	for _, it in ipairs(Ed.items) do parts[#parts + 1] = it.key .. (it.rel or "") .. ":" .. (it.note or "") end
	return concat(parts, "\1")
end

local function paint(d)
	local armed = d.armed
	d.ok:SetLabel(L[armed == "changed" and "BUILDS_SAVE_OVER" or "BUILDS_SAVE"])
	d.cancel:SetLabel(L[armed == "cancel" and "BUILDS_CONFIRM" or "BUILDS_CANCEL"])
	d.remove:SetLabel(L[armed == "remove" and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	if d.message then say(d.status, d.message, d.messageToken)
	else say(d.status, L["BK_STATS_EDIT_HINT"], "text-3") end
end

local function disarm(d) d.armed, d.message = nil, nil end

local function relationChoices()
	local out = {}
	for _, rel in ipairs(BK().RELATIONS) do out[#out + 1] = { id = rel, text = View.RelationText(rel) } end
	return out
end

local function newEditRow(d, i)
	local r = CreateFrame("Frame", nil, d.page)
	r:SetSize(Ed.WIDTH - 2 * Ed.PAD, Ed.ROW)
	r.index = i
	r.rank = Widgets.Text(r, "label-large", "text-2", "CENTER")
	r.rank:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.rank:SetWidth(24)
	r.name = Widgets.Text(r, "Body", "text-1", "LEFT")
	r.name:SetPoint("LEFT", r, "LEFT", 28, 0)
	r.name:SetWidth(150)
	r.name:SetWordWrap(false)
	r.rel = Widgets.Select(r, { width = 156, choices = relationChoices(), onSelect = function(rel)
		if not d.loading then Ed:SetRelation(r.index, rel) end
	end })
	r.rel:SetPoint("LEFT", r, "LEFT", 184, 0)
	r.note = Widgets.EditBox(r, { width = 136, dense = true, placeholder = L["BK_STATS_NOTE_HINT"],
		maxLetters = BK().STAT_NOTE_MAX, onChange = function(text)
			if not d.loading then Ed:SetNote(r.index, text) end
		end })
	r.note:SetPoint("LEFT", r.rel, "RIGHT", 8, 0)
	r.up = Widgets.IconButton(r, { icon = "arrow_upward", dense = true, tooltip = L["BK_STATS_UP"],
		onClick = function() Ed:Move(r.index, -1) end })
	r.up:SetPoint("LEFT", r.note, "RIGHT", 4, 0)
	r.down = Widgets.IconButton(r, { icon = "arrow_downward", dense = true, tooltip = L["BK_STATS_DOWN"],
		onClick = function() Ed:Move(r.index, 1) end })
	r.down:SetPoint("LEFT", r.up, "RIGHT", 0, 0)
	r.drop = Widgets.IconButton(r, { icon = "delete", dense = true, tooltip = L["BK_STATS_DROP"],
		onClick = function() Ed:Drop(r.index) end })
	r.drop:SetPoint("LEFT", r.down, "RIGHT", 0, 0)
	return r
end

-- The choices of "Add stat": the keys not used yet, by their names.
local function addChoices()
	local used, out = {}, {}
	for _, it in ipairs(Ed.items) do used[it.key] = true end
	for _, key in ipairs(BK().STATS) do
		if not used[key] then out[#out + 1] = { id = key, text = BK().StatName(key) } end
	end
	return out
end

-- Draws the rows from Ed.items.
local function render(d)
	d.loading = true
	local n = #Ed.items
	for i = 1, BK().STATS_MAX do
		local r = d.rows[i]
		local it = Ed.items[i]
		r:SetShown(it ~= nil)
		if it then
			r.rank:SetText(tostring(i))
			r.name:SetText(BK().StatName(it.key))
			r.rel:SetShown(i < n)
			if i < n then r.rel:Select(it.rel or ">", true) end
			if (r.note:GetText() or "") ~= (it.note or "") then r.note:SetText(it.note or "") end
			r.up:SetEnabled(i > 1)
			r.down:SetEnabled(i < n)
		end
	end
	local choices = addChoices()
	d.add:SetChoices(choices)
	d.add.value = nil
	d.add:SetChoices(choices)
	d.add:SetShown(n < BK().STATS_MAX)
	d.add:ClearAllPoints()
	d.add:SetPoint("TOPLEFT", d.page, "TOPLEFT", 28, -(n * Ed.ROW + 4))
	d.scroll.height = n * Ed.ROW + 48
	d.page:SetHeight(max(1, d.scroll.height))
	d.loading = nil
end

local function changed(d)
	if d.armed ~= "changed" then disarm(d) end
	render(d)
	paint(d)
end

local function build()
	local d = Widgets.Dialog(UIParent, "AzerothAccordStatsEditor", { width = Ed.WIDTH, height = Ed.HEIGHT })
	local card, pad = d.card, Ed.PAD
	d:SetTitle("")
	d.choice = Widgets.Text(card, "Body", "text-2", "RIGHT")
	d.choice:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -pad - 6)
	local noteLabel = Widgets.Text(card, "Small", "text-2", "LEFT")
	noteLabel:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -64)
	noteLabel:SetText(L["BUILDS_FIELD_NOTE"])
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -82)
	d.field:SetSize(Ed.WIDTH - 2 * pad, 72)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(BK().PRIO_NOTE_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function()
		if not d.loading then
			if d.armed ~= "changed" then disarm(d) end
			paint(d)
		end
	end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	local heads = Widgets.Text(card, "label-medium", "text-3", "LEFT")
	heads:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 28, -Ed.TOP - 4)
	heads:SetText(L["BK_STATS_COLUMNS"])
	d.heads = heads
	d.scroll = CreateFrame("ScrollFrame", nil, card)
	d.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -Ed.TOP - 24)
	d.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT)
	d.page = CreateFrame("Frame", nil, d.scroll)
	d.page:SetSize(Ed.WIDTH - 2 * pad, 1)
	d.scroll:SetScrollChild(d.page)
	d.scroll:EnableMouseWheel(true)
	d.scroll.height = 0
	d.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	d.rows = {}
	for i = 1, BK().STATS_MAX do
		local r = newEditRow(d, i)
		r:SetPoint("TOPLEFT", d.page, "TOPLEFT", 0, -(i - 1) * Ed.ROW)
		d.rows[i] = r
	end
	d.add = Widgets.Select(d.page, { width = 220, placeholder = L["BK_STATS_ADD"], onSelect = function(key)
		if not d.loading then Ed:Add(key) end
	end })
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, 72)
	d.status:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_SAVE"), text = L["BUILDS_SAVE"], style = "filled",
		onClick = function() Ed:Save() end })
	d.cancel = Widgets.Button(card, { text = L["BUILDS_CANCEL"], style = "outlined", onClick = function() Ed:Cancel() end })
	d.remove = Widgets.Button(card, { text = L["BUILDS_REMOVE"], style = "outlined", onClick = function() Ed:Remove() end })
	d.remove:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, pad)
	d:SetActions({ d.cancel, d.ok })
	local order = { d.edit }
	for _, r in ipairs(d.rows) do order[#order + 1] = r.note end
	Widgets.FormKeys(order, d.ok)
	return d
end

-- Opens the editor on the page's class, spec and content: the priority held, or an empty one.
function Ed:Open()
	local M = BK()
	if not (M and M.Enabled() and officer()) then return nil end
	if C().InCombat() then
		if ns.addon then ns.addon:Print(L["BUILDS_COMBAT"]) end
		return nil
	end
	if not self.dialog then self.dialog = build() end
	local d = self.dialog
	local p = BS():Pick()
	d.loading = true
	disarm(d)
	d.cls, d.spec, d.ctx = p.cls, p.spec, p.ctx
	local held = M:PrioRecord(p.cls, p.spec, p.ctx)
	local prio = M:Prio(p.cls, p.spec, p.ctx)
	d.baseRev = held and held.rev or nil
	d.exists = prio ~= nil
	d.title:SetText(L[prio and "BK_STATS_EDIT_TITLE" or "BK_STATS_NEW_TITLE"])
	d.choice:SetText(concat({ BS().ClassName(p.cls), ns.Specs.Name(p.spec), BS().ContextName(p.ctx) }, " · "))
	d.remove:SetShown(prio ~= nil)
	d.edit:SetText(prio and prio.rec.note or "")
	-- a key this client does not know stays as it is: the officer may keep it or remove it
	local items = {}
	for i, e in ipairs(prio and prio.rows or {}) do items[i] = { key = e.key, rel = e.rel ~= "" and e.rel or nil, note = e.note } end
	self.items = items
	for _, r in ipairs(d.rows) do r.note:SetText("") end
	render(d)
	d.initial = snapshot(d)
	paint(d)
	d:Open()
	d.scroll:SetVerticalScroll(0)
	return d
end

-- Adds a stat at the end; the row before it gets ">" if it had no relation.
function Ed:Add(key)
	local d = self.dialog
	if not d or #self.items >= BK().STATS_MAX or not BK().KnownStat(key) then return false end
	for _, it in ipairs(self.items) do if it.key == key then return false end end
	local last = self.items[#self.items]
	if last and not last.rel then last.rel = ">" end
	self.items[#self.items + 1] = { key = key, note = "" }
	changed(d)
	return true
end

-- Moves the stat at `i` one row up (-1) or down (1); the relations stay with the places.
function Ed:Move(i, delta)
	local d = self.dialog
	local j = i + delta
	local a, b = self.items[i], self.items[j]
	if not (d and a and b) then return false end
	a.key, b.key, a.note, b.note = b.key, a.key, b.note, a.note
	changed(d)
	return true
end

function Ed:Drop(i)
	local d = self.dialog
	if not (d and self.items[i]) then return false end
	tremove(self.items, i)
	changed(d)
	return true
end

function Ed:SetRelation(i, rel)
	local d = self.dialog
	local it = self.items[i]
	if not (d and it and View.GLYPH[rel] and i < #self.items) then return false end
	it.rel = rel
	changed(d)
	return true
end

-- The note of a row, as typing would.
function Ed:SetNote(i, text)
	local d = self.dialog
	local it = self.items[i]
	if not (d and it) then return false end
	it.note = text or ""
	local r = d.rows[i]
	if (r.note:GetText() or "") ~= it.note then
		d.loading = true
		r.note:SetText(it.note)
		d.loading = nil
	end
	if d.armed ~= "changed" then disarm(d) end
	paint(d)
	return true
end

function Ed:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local rows = {}
	for i, it in ipairs(self.items) do rows[i] = { key = it.key, rel = it.rel, note = it.note } end
	local base = d.baseRev
	if d.armed == "changed" then base = false end   -- Save over it: the officer keeps theirs (BKT-13)
	local rec, why, author = BK():SavePrio(d.cls, d.spec, d.ctx, { note = d.edit:GetText() or "", rows = rows }, base)
	if not rec then
		if why == "changed" then
			d.armed, d.message, d.messageToken = "changed", L["BUILDS_CHANGED_BY"]:format(nameOf(author)), "warn"
		else
			d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		end
		paint(d)
		return false, why
	end
	d:Close()
	BS():SetAll(d.cls, d.ctx, d.spec)
	return rec
end

function Ed:Cancel()
	local d = self.dialog
	if not d then return true end
	if d.armed ~= "cancel" and snapshot(d) ~= d.initial then
		d.armed, d.message, d.messageToken = "cancel", L["BUILDS_CANCEL_ASK"], "warn"
		paint(d)
		return false
	end
	disarm(d)
	d:Close()
	return true
end

function Ed:Remove()
	local d = self.dialog
	if not (d and d.exists) then return false, "missing" end
	if d.armed ~= "remove" then
		d.armed, d.message, d.messageToken = "remove", L["BK_STATS_REMOVE_ASK"], "warn"
		paint(d)
		return false, "confirm"
	end
	local rec, why = BK():RemovePrio(d.cls, d.spec, d.ctx, d.baseRev)
	if not rec then
		d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		paint(d)
		return false, why
	end
	d:Close()
	if View.frame then View:Refresh() end
	return rec
end

if ns.Shell then
	ns.Shell:RegisterView("stats", { label = L["VIEW_BK_STATS"], order = 57.4, dest = "build", search = true,
		onSearch = function(text) BS().OnSearch(text) end,
		sections = function() local b = BS() if b then return b.Sections() end end,
		showSection = function(id) local b = BS() if b then return b:SetClass(id) end end,
		visible = function() return BS() ~= nil and BS().On() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function() View.refresh(f) end)
			View.refresh(f)
		end })
end

if ns.addon then
	ns.addon.StatsView, ns.addon.StatsEditor = View, Ed
	if ns.Bus then
		local function redraw() View:Refresh() end
		ns.Bus:On("BUILDKIT_CHANGED", redraw)
		ns.Bus:On("BUILDS_PICK_CHANGED", redraw)
		ns.Bus:On("ROLE_CHANGED", function()
			if Ed.dialog and not officer() then Ed.dialog:Close() end
			redraw()
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			if Ed.dialog then Ed.dialog:Close() end
			redraw()
		end)
	end
end
