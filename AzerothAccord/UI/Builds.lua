-- BuildsView: the "Builds" page of the Community destination and its windows (M15.7; SPEC-19 §8.7; ui-style §9.6, §9.9,
-- §9.11). Lua 5.1.
--
-- Filter chips for the context, the class and the spec; at the start the character's class, the context "Raid" and the
-- character's spec (the tree with the most points) when it has builds there, else every spec. One row per build in a
-- sortable table (title, note, spec, points, level for levelling, updated, by). The chosen row opens a side sheet with
-- the note, the trees drawn read only (UI/TalentTree.lua) and "Copy code" (the one filled button); officers also have
-- Edit and Remove (a second click confirms). "Open a code" shows the trees of any Accord code without saving it.
-- Officers write with "New build" / "Edit": the class, the spec, the context, the title, the note, the pasted code (or
-- "Use my talents"), the trees as they are pasted and the game's rules the code breaks ("Save anyway"). Cancel over
-- changes and a build changed meanwhile ask once more, as the handbook editor does.
-- Nothing here buys, saves or loads a talent, and no website is named (SPEC-19 §8.6, COM-05, COM-06). Shown only while
-- the feature is on for this player.
--   View:SetContext(ctx), View:SetClass(cls), View:SetSpec(spec | "all"), View:Select(id), View:CloseSheet()
--   View:Copy(), View:Remove(), View:OpenCode(), View:OpenNew(), View:OpenEdit(id), View:UseMine(), View:Save(),
--   View:Cancel(), View:Open()
--   View.ErrorText(why), View.CodeText(read, why), View.WarningText(read)
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.BuildsView, ns.modules = View, ns.modules or {}
ns.modules.BuildsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, tostring, floor, max, min = ipairs, pairs, tostring, math.floor, math.max, math.min
local concat = table.concat
local date = date

View.TOOLBAR_HEIGHT = 40
View.CHIPS_HEIGHT = 32
View.GAP = 8
View.SHEET_WIDTH = 400
View.SHEET_PAD = 16
View.WIDE = 880               -- from this width the sheet sits beside the table, under it it covers the page
View.WIDTH, View.HEIGHT = 900, 520   -- before the page has a size
View.FOOT = 96                -- under the sheet's text: the status and the buttons
View.WHEEL_STEP = 40
View.REFRESH_DELAY = 0.4
View.WARNINGS_SHOWN = 3
View.CODE_WIDTH, View.CODE_HEIGHT = 560, 600
View.DIALOG_WIDTH, View.DIALOG_HEIGHT = 880, 600

local function B() return ns.Builds end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function className(cls) return ns.Roster and ns.Roster.ClassName(cls) or cls end
local function contextName(ctx) return L["BUILDS_CTX_" .. ctx:upper()] end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end

local function say(fs, text, token)
	Widgets.Say(fs, text, token or "text-3")
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local ERRORS = { off = "BUILDS_ERR_OFF", authority = "BUILDS_ERR_AUTHORITY", guild = "NOT_IN_GUILD",
	demo = "BUILDS_ERR_DEMO", title = "BUILDS_ERR_TITLE", note = "BUILDS_ERR_NOTE", lines = "BUILDS_ERR_LINES",
	class = "BUILDS_ERR_CLASS", spec = "BUILDS_ERR_SPEC", context = "BUILDS_ERR_CONTEXT", format = "BUILDS_ERR_FORMAT",
	damaged = "BUILDS_ERR_DAMAGED", code = "BUILDS_ERR_CODE", mismatch = "BUILDS_ERR_MISMATCH",
	trees = "BUILDS_ERR_TREES", limit = "BUILDS_ERR_LIMIT", missing = "BUILDS_ERR_MISSING", locked = "BUILDS_ERR_LOCKED",
	rate = "BUILDS_ERR_RATE" }

function View.ErrorText(why)
	local M = B()
	local text = L[ERRORS[why] or "BUILDS_ERR_OTHER"]
	if why == "title" then return text:format(M.TITLE_MAX) end
	if why == "note" then return text:format(M.NOTE_MAX) end
	if why == "lines" then return text:format(M.LINES_MAX) end
	if why == "limit" then return text:format(M.PER_SLOT, M.MAX) end
	if why == "rate" then return text:format(M.PER_HOUR) end
	return text
end

-- What a code says in one line, and its colour: the class, the points and the level, or why it cannot be drawn.
function View.CodeText(read, why)
	if not read then
		if why == "damaged" then return L["BUILDS_ERR_DAMAGED"], "err" end
		if why == "format" then return L["BUILDS_ERR_FORMAT"], "err" end
		return L["BUILDS_ERR_CODE"], "err"
	end
	local build = read.build
	local head = L["BUILDS_CODE_LINE"]:format(className(build.cls), ns.TalentCode.Points(build), read.level)
	if read.points == 0 then head = L["BUILDS_CODE_EMPTY"]:format(className(build.cls)) end
	if read.fits == "none" then return head .. "\n" .. L["BUILDS_NO_TREES"], "warn" end
	if read.fits == "other" then return head .. "\n" .. L["BUILDS_OTHER_TREES"], "warn" end
	if read.fits == "bad" then return head .. "\n" .. L["BUILDS_BAD_TREES"], "err" end
	return head, "text-2"
end

-- The game's rules the build breaks (SPEC-19 §8.3), or nil.
function View.WarningText(read)
	if not (read and read.fits == "ok") or #read.warnings == 0 then return nil end
	local out = {}
	for i = 1, min(#read.warnings, View.WARNINGS_SHOWN) do
		local w = read.warnings[i]
		local talent = read.shape.trees[w.tree][w.position]
		local spec = ns.Specs.Of(read.build.cls)[w.tree]
		local name = ns.TalentTree.TalentName(talent) or L["BUILDS_TALENT_AT"]:format(talent.row, talent.col)
		local tree = spec and ns.Specs.Name(spec.spec) or "?"
		if w.kind == "row" then
			out[i] = L["BUILDS_WARN_ROW"]:format(tree, escape(name), (talent.row - 1) * ns.TalentCode.ROW_POINTS)
		else
			out[i] = L["BUILDS_WARN_REQ"]:format(tree, escape(name))
		end
	end
	if #read.warnings > View.WARNINGS_SHOWN then
		out[#out + 1] = L["BUILDS_WARN_MORE"]:format(#read.warnings - View.WARNINGS_SHOWN)
	end
	return concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
-- The filters
---------------------------------------------------------------------------------------------------------------------
local function ownClass()
	local cls = ns.Compat and ns.Compat.Player.ClassFile() or nil
	if ns.Specs.Known(cls) then return cls end
	return "WARRIOR"
end

-- The spec of the character: the tree with the most points, read from the client (read only), or nil.
local function ownSpec()
	local trees, shape = nil, nil
	if ns.TalentShape then trees, shape = ns.TalentShape.Mine() end
	if not trees then return nil end
	local best, most = nil, 0
	for t, ranks in ipairs(trees) do
		local n = 0
		for _, r in pairs(ranks) do n = n + r end
		if n > most then best, most = t, n end
	end
	local row = best and ns.Specs.Of(shape.cls)[best]
	return row and row.spec or nil
end

-- Until the player chooses: the own class, "Raid", and the own spec while it has builds in the context chosen.
local function defaults()
	View.ctx = View.ctx or "raid"
	if View.pickedClass then return end
	View.cls = ownClass()
	if View.pickedSpec then return end
	if View.mine == nil then View.mine = ownSpec() or false end
	View.spec = "all"
	if View.mine and B():Count({ cls = View.cls, spec = View.mine, ctx = View.ctx }) > 0 then View.spec = View.mine end
end

-- The rows of the table: the open builds the chips let through.
local function rowsNow()
	local out = {}
	local filter = { cls = View.cls, ctx = View.ctx, spec = View.spec ~= "all" and View.spec or nil }
	for _, rec in ipairs(B():List(filter)) do
		local build = ns.TalentCode.Decode(rec.code)
		out[#out + 1] = { id = rec.id, title = rec.title, note = (rec.note:gsub("\n", " ")), spec = ns.Specs.Name(rec.spec),
			points = ns.TalentCode.Points(build), total = build.total, level = ns.TalentCode.Level(build),
			edited = rec.edited, by = nameOf(rec.author) }
	end
	return out
end

function View:Redraw()
	local f = self.frame
	if f then self.refresh(f) end
end

-- The data changed: one redraw after the burst, only while the page is visible.
function View:Changed()
	if self.timer or not (self.frame and self.frame:IsVisible()) then return end
	self.timer = true
	local scheduled = ns.Compat.After(View.REFRESH_DELAY, function()
		View.timer = nil
		if View.frame and View.frame:IsVisible() then View:Redraw() end
	end)
	if not scheduled then self.timer = nil self:Redraw() end
end

local function unarm()
	View.removing, View.error = nil, nil
end

function View:SetContext(ctx)
	self.ctx, self.chosen = ctx, nil
	unarm()
	self:Redraw()
end

function View:SetClass(cls)
	if not ns.Specs.Known(cls) then return end
	self.cls, self.spec, self.chosen = cls, "all", nil
	self.pickedClass, self.pickedSpec = true, true
	unarm()
	self:Redraw()
end

function View:SetSpec(spec)
	defaults()
	self.spec, self.chosen = spec, nil
	self.pickedClass, self.pickedSpec = true, true
	unarm()
	self:Redraw()
end

function View:Select(id)
	if not (B() and B():Get(id)) then return false end
	self.chosen, self.scrollTop = id, true
	unarm()
	self:Redraw()
	return true
end

function View:CloseSheet()
	self.chosen = nil
	unarm()
	self:Redraw()
end

function View:Open()
	if not (B() and B().Enabled() and ns.Shell) then return false end
	local shown = ns.Shell:OpenView("builds") and true or false
	self:Redraw()
	return shown
end

---------------------------------------------------------------------------------------------------------------------
-- Copy and remove
---------------------------------------------------------------------------------------------------------------------
-- "Copy code": the code selected in the copy box (an addon cannot reach the clipboard). Returns the code, or nil.
function View:Copy()
	local rec = self.chosen and B():Get(self.chosen)
	if not rec then return nil end
	ns.CopyBox:Open(rec.code, L["BUILDS_COPY_TITLE"], L["BUILDS_COPY_HINT"])
	return rec.code
end

-- "Remove": the first click asks, the second removes. Returns "confirm", the record, or false and why.
function View:Remove()
	local id = self.chosen
	if not id then return false, "missing" end
	if self.removing ~= id then
		self.removing, self.error = id, nil
		self:Redraw()
		return "confirm"
	end
	local rec, why = B():Remove(id)
	self.removing = nil
	if not rec then
		self.error = View.ErrorText(why)
		self:Redraw()
		return false, why
	end
	self.chosen = nil
	self:Redraw()
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- A scrolling holder of a text and the trees (the sheet and the two windows)
---------------------------------------------------------------------------------------------------------------------
local function scroller(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(View.SHEET_WIDTH, 1)
	scroll:SetScrollChild(page)
	scroll:EnableMouseWheel(true)
	scroll.page, scroll.height = page, 0
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	function scroll:SetContent(width, h)
		self.height = h
		self.page:SetSize(width, max(1, h))
		if self.UpdateScrollChildRect then self:UpdateScrollChildRect() end
		local range = max(0, h - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, self:GetVerticalScroll() or 0))
	end
	scroll.note = Widgets.Text(page, "Body", "text-1", "LEFT")
	scroll.note:SetJustifyV("TOP")
	scroll.note:SetWordWrap(true)
	scroll.info = Widgets.Text(page, "Small", "text-2", "LEFT")
	scroll.info:SetJustifyV("TOP")
	scroll.info:SetWordWrap(true)
	scroll.tree = ns.TalentTree.New(page)
	return scroll
end

-- Puts `note`, the line about the code and the trees one under the other, `width` points wide.
local function fill(scroll, width, note, read, why)
	local y = 0
	local function place(fs, text)
		fs:SetShown(text ~= nil)
		if not text then return end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", scroll.page, "TOPLEFT", 0, -y)
		fs:SetWidth(width)
		fs:SetText(text)
		local breaks = 1
		for _ in text:gmatch("\n") do breaks = breaks + 1 end
		y = y + max(15 * breaks, fs:GetStringHeight() or 0) + View.GAP
	end
	place(scroll.note, note)
	local text, token
	if read or why then text, token = View.CodeText(read, why) end
	place(scroll.info, text)
	if text then Theme.Text(scroll.info, token) end
	scroll.tree:ClearAllPoints()
	scroll.tree:SetPoint("TOPLEFT", scroll.page, "TOPLEFT", 0, -y)
	local h = scroll.tree:Set(read, width)
	scroll:SetContent(width, y + h)
end

---------------------------------------------------------------------------------------------------------------------
-- The side sheet: the chosen build
---------------------------------------------------------------------------------------------------------------------
local function buildSheet(f)
	local s = Widgets.SideSheet(f, { pad = View.SHEET_PAD, width = View.SHEET_WIDTH,
		onClose = function() View:CloseSheet() end, closeLabel = L["WINDOW_CLOSE"] })
	s:EnableMouse(true)
	s.scroll = scroller(s)
	s.scroll:SetPoint("TOPLEFT", s, "TOPLEFT", View.SHEET_PAD, -s.header)
	s.scroll:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -View.SHEET_PAD, View.FOOT)
	s.status = Widgets.Text(s, "Small", "warn", "LEFT")
	s.status:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", View.SHEET_PAD, 60)
	s.status:SetPoint("RIGHT", s, "RIGHT", -View.SHEET_PAD, 0)
	s.status:SetWordWrap(true)
	s.copy = Widgets.Button(s, { text = L["BUILDS_COPY"], style = "filled", dense = true, icon = "content_copy",
		onClick = function() View:Copy() end })
	s.copy:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", View.SHEET_PAD, View.SHEET_PAD)
	s.remove = Widgets.Button(s, { icon = ns.Assets.ActionIcon("BUILDS_REMOVE"), text = L["BUILDS_REMOVE"], style = "outlined", dense = true,
		onClick = function() View:Remove() end })
	s.remove:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -View.SHEET_PAD, View.SHEET_PAD)
	s.edit = Widgets.Button(s, { icon = ns.Assets.ActionIcon("BUILDS_EDIT"), text = L["BUILDS_EDIT"], style = "tonal", dense = true,
		onClick = function() View:OpenEdit(View.chosen) end })
	s.edit:SetPoint("RIGHT", s.remove, "LEFT", -View.GAP, 0)
	s:Hide()
	return s
end

local function paintSheet(f, rec, width, height)
	local s = f.sheet
	s:SetShown(rec ~= nil)
	if not rec then return end
	s:SetSize(width, height)
	local read, why = B().Read(rec.code)
	s.title:SetText(escape(rec.title))
	s.subtitle:SetText(L["BUILDS_SUBTITLE"]:format(className(rec.cls), ns.Specs.Name(rec.spec), contextName(rec.ctx),
		nameOf(rec.author)))
	if View.scrollTop then
		View.scrollTop = nil
		s.scroll:SetVerticalScroll(0)
	end
	fill(s.scroll, width - 2 * View.SHEET_PAD, rec.note ~= "" and escape(rec.note) or nil, read, why)
	local writer = officer()
	s.edit:SetShown(writer)
	s.remove:SetShown(writer)
	local armed = View.removing == rec.id
	s.remove:SetLabel(L[armed and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	if View.error then say(s.status, View.error, "err")
	elseif armed then say(s.status, L["BUILDS_REMOVE_ASK"], "warn")
	else say(s.status, L["BUILDS_NEVER_APPLIED"], "text-3") end
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function columns(levelling)
	local out = {
		{ id = "title", title = L["BUILDS_COL_BUILD"], flex = 3, text = function(r) return escape(r.title) end,
			value = function(r) return r.title:lower() end },
		{ id = "note", title = L["BUILDS_COL_NOTE"], flex = 4, text = function(r) return escape(r.note) end,
			value = function(r) return r.note:lower() end, token = function() return "text-2" end },
		{ id = "spec", title = L["BUILDS_COL_SPEC"], width = 120, value = function(r) return r.spec end,
			text = function(r) return r.spec end },
		{ id = "points", title = L["BUILDS_COL_POINTS"], width = 80, mono = true, value = function(r) return r.total end,
			text = function(r) return r.points end },
	}
	if levelling then
		out[#out + 1] = { id = "level", title = L["BUILDS_COL_LEVEL"], width = 70, mono = true,
			value = function(r) return r.level end, text = function(r) return tostring(r.level) end }
	end
	out[#out + 1] = { id = "updated", title = L["BUILDS_COL_UPDATED"], width = 100, mono = true,
		value = function(r) return r.edited end, text = function(r) return ns.Dates.Day(r.edited) end }
	out[#out + 1] = { id = "by", title = L["BUILDS_COL_BY"], width = 100, value = function(r) return r.by end,
		text = function(r) return escape(r.by) end }
	return out
end

function View.build(f)
	View.frame = f
	f.context = Widgets.ChipRow(f, function(id) View:SetContext(id) end)
	f.classes = Widgets.ChipRow(f, function(id) View:SetClass(id) end)
	f.specs = Widgets.ChipRow(f, function(id) View:SetSpec(id) end)
	f.openCode = Widgets.Button(f, { text = L["BUILDS_OPEN_CODE"], style = "text", dense = true,
		onClick = function() View:OpenCode() end })
	f.openCode:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.new = Widgets.Button(f, { text = L["BUILDS_NEW"], style = "tonal", dense = true, icon = "plus",
		onClick = function() View:OpenNew() end })
	f.table = Widgets.DataTable(f, columns(false), { memory = "community.builds",
		sort = { id = "updated", desc = true },
		isSelected = function(r) return r.id == View.chosen end,
		onRowClick = function(r) View:Select(r.id) end, member = function(r) return r.by end })
	f.sheet = buildSheet(f)
	f.emptyIcon = f:CreateTexture(nil, "ARTWORK")
	f.emptyIcon:SetSize(32, 32)
	f.emptyIcon:SetTexture(ns.Assets.textures.icons.path)
	f.emptyIcon:SetTexCoord(ns.Assets.IconCoords("account_tree"))
	Theme.Tint(f.emptyIcon, "text-3")
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
	f:SetScript("OnSizeChanged", function() View:Changed() end)
end

-- Places the chips of a row from `y`, on as many lines as they need; returns the next free y.
local function chips(f, row, items, active, y, width)
	row:SetItems(items, active)
	local shown = {}
	for _, c in ipairs(row.buttons) do if c:IsShown() then shown[#shown + 1] = c end end
	local h = max(View.CHIPS_HEIGHT, Widgets.Flow(row, shown, width, View.CHIPS_HEIGHT, 8))
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
	row:SetSize(width, h)
	return y + h + View.GAP
end

function View.refresh(f)
	local M = B()
	if not (M and M.Enabled()) then return end
	defaults()
	local width, height = f:GetWidth() or 0, f:GetHeight() or 0
	if width < 200 then width = View.WIDTH end
	if height < 200 then height = View.HEIGHT end

	local items = {}
	for _, ctx in ipairs(M.CONTEXTS) do items[#items + 1] = { id = ctx, text = contextName(ctx) } end
	-- the first row leaves room for "Open a code" at its right
	local y = chips(f, f.context, items, View.ctx, 2, max(200, width - (f.openCode:GetWidth() or 0) - 16))
	items = {}
	for _, cls in ipairs(ns.Specs.ORDER) do items[#items + 1] = { id = cls, text = className(cls) } end
	y = chips(f, f.classes, items, View.cls, y, width)
	items = { { id = "all", text = L["BUILDS_ALL_SPECS"] } }
	for _, row in ipairs(ns.Specs.BuildOf(View.cls)) do items[#items + 1] = { id = row.spec, text = ns.Specs.Name(row.spec) } end
	y = chips(f, f.specs, items, View.spec, y, width)

	local list = rowsNow()
	View.rows = list
	local chosen = View.chosen and M:Get(View.chosen)
	if View.chosen and not chosen then View.chosen, View.removing = nil, nil end

	local wide = width >= View.WIDE
	local sheetWidth = wide and View.SHEET_WIDTH or width
	local tableWidth = (chosen and wide) and (width - sheetWidth - View.GAP) or width
	local levelling = View.ctx == "level"
	if f.levelling ~= levelling then
		f.levelling = levelling
		f.table:SetColumns(columns(levelling))
	end
	f.table:ClearAllPoints()
	f.table:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
	f.table:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	f.table:SetWidth(tableWidth)
	local empty = #list == 0
	-- a narrow page shows the sheet in place of the list
	f.table:SetShown(not empty and (wide or not chosen))
	f.table:SetData(list, true)
	f.table:Layout()
	f.table:Refresh()

	f.sheet:ClearAllPoints()
	local top = wide and y or 0
	f.sheet:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -top)
	paintSheet(f, chosen, sheetWidth, max(240, height - top))

	f.empty:SetShown(empty)
	f.emptyIcon:SetShown(empty)
	f.emptyIcon:ClearAllPoints()
	f.emptyIcon:SetPoint("TOP", f, "TOP", 0, -y - 40)
	if empty then
		f.empty:SetText(L[M:Count({ cls = View.cls }) == 0 and "BUILDS_EMPTY" or "BUILDS_NO_MATCH"])
	end
	-- officers: New build, in the toolbar or under the empty state
	f.new:SetShown(officer())
	f.new:ClearAllPoints()
	if empty then f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
	else f.new:SetPoint("RIGHT", f.openCode, "LEFT", -View.GAP, 0) end
	-- the sheet and the chips of a narrow page do not mix
	local covered = chosen ~= nil and not wide
	f.context:SetShown(not covered)
	f.classes:SetShown(not covered)
	f.specs:SetShown(not covered)
	f.openCode:SetShown(not covered)
	if covered then f.new:Hide() end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	-- with the switch `buildkit` on the page leaves Community: the Builds destination has it (UI/BuildsShell.lua,
	-- SPEC-24 §2.1), and the id `builds` opens its Talent trees (Shell.ALIASES)
	ns.Shell:RegisterView("builds", { label = L["VIEW_BUILDS"], order = 55.5, dest = "community",
		visible = function()
			return B() ~= nil and B().Enabled() and not (ns.Features and ns.Features.On("buildkit"))
		end,
		build = function(f)
			View.build(f)
			-- the client may not have had the trees ready when they were first asked for: ask again on each visit
			local function visit()
				if ns.TalentShape then ns.TalentShape:Reset() end
				View.mine = nil
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
			end
			f:SetScript("OnShow", function()
				visit()
				View:Redraw()
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
				unarm()
			end)
			visit()
			View.refresh(f)
		end })
end

---------------------------------------------------------------------------------------------------------------------
-- "Open a code" (everybody): the trees of any Accord code, nothing saved
---------------------------------------------------------------------------------------------------------------------
local function buildCodeDialog()
	local w = View.CODE_WIDTH
	local d = Widgets.Dialog(UIParent, "AzerothAccordBuildCodeDialog", { width = w, height = View.CODE_HEIGHT })
	local card = d.card
	d:SetTitle(L["BUILDS_OPEN_TITLE"])
	d.field = Widgets.EditBox(card, { width = w - 48, dense = true, placeholder = L["BUILDS_PASTE_HINT"],
		onChange = function() View:PaintCode() end })
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -60)
	d.scroll = scroller(card)
	d.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -108)
	d.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -24, 76)
	d.close = Widgets.Button(card, { text = L["BUILDS_CLOSE"], style = "tonal", onClick = function() d:Close() end })
	d:SetActions({ d.close })
	return d
end

function View:PaintCode()
	local d = self.codeDialog
	if not d then return end
	local text = d.field:GetText() or ""
	local read, why = nil, nil
	if text:match("%S") then read, why = B().Read(text) end
	d.read = read
	local note = nil
	if not text:match("%S") then note = L["BUILDS_OPEN_HINT"] end
	fill(d.scroll, View.CODE_WIDTH - 48, note, read, why)
end

function View:OpenCode(code)
	if not (B() and B().Enabled()) then return nil end
	if not self.codeDialog then self.codeDialog = buildCodeDialog() end
	local d = self.codeDialog
	d.field:SetText(code or "")
	d.scroll:SetVerticalScroll(0)
	self:PaintCode()
	d:Open()
	return d
end

---------------------------------------------------------------------------------------------------------------------
-- "New build" and "Edit build" (officers)
---------------------------------------------------------------------------------------------------------------------
local function classChoices()
	local out = {}
	for _, cls in ipairs(ns.Specs.ORDER) do out[#out + 1] = { id = cls, text = className(cls), classFile = cls } end
	return out
end

local function specChoices(cls)
	local out = {}
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do out[#out + 1] = { id = row.spec, text = ns.Specs.Name(row.spec) } end
	return out
end

local function setClass(d, cls, spec)
	d.cls = cls
	d.class:Select(cls, true)
	d.spec:SetChoices(specChoices(cls))
	d.specId = spec or ns.Specs.Of(cls)[1].spec
	d.spec:Select(d.specId, true)
end

-- What the window says now, as Builds:Save takes it.
local function typed(d)
	return { cls = d.cls, spec = d.specId, ctx = d.ctx, title = d.titleBox:GetText() or "",
		note = d.edit:GetText() or "", code = d.code:GetText() or "" }
end

local function snapshot(d)
	local t = typed(d)
	return concat({ t.cls, t.spec, t.ctx, t.title, t.note, t.code }, "\001")
end

-- The line under the buttons and the label of the two buttons, by what is asked.
local function paintDialog(d)
	local armed = d.armed
	local save = armed == "warn" and "BUILDS_SAVE_ANYWAY" or (armed == "changed" and "BUILDS_SAVE_OVER" or "BUILDS_SAVE")
	d.ok:SetLabel(L[save])
	d.cancel:SetLabel(L[armed == "cancel" and "BUILDS_CONFIRM" or "BUILDS_CANCEL"])
	d.cancel:ClearAllPoints()
	d.cancel:SetPoint("RIGHT", d.ok, "LEFT", -Widgets.DIALOG.gap, 0)
	if d.message then say(d.status, d.message, d.messageToken)
	else say(d.status, L["BUILDS_EDIT_HINT"], "text-3") end
end

local function disarm(d)
	d.armed, d.message = nil, nil
end

function View:FieldsChanged()
	local d = self.dialog
	if not d or d.loading then return end
	disarm(d)
	paintDialog(d)
end

local function count(d)
	local body = ns.News.CleanBody(d.edit:GetText() or "")
	local n = 1
	for _ in body:gmatch("\n") do n = n + 1 end
	say(d.count, L["BUILDS_COUNT"]:format(#body, B().NOTE_MAX, n, B().LINES_MAX),
		(#body > B().NOTE_MAX or n > B().LINES_MAX) and "err" or "text-3")
end

-- The trees follow the code typed or pasted; a new build takes the class of the code and, until the officer chooses
-- one, the spec of the tree with the most points.
function View:CodeChanged()
	local d = self.dialog
	if not d then return end
	local text = d.code:GetText() or ""
	local read, why = nil, nil
	if text:match("%S") then read, why = B().Read(text) end
	d.read = read
	if read and not d.loading then
		local build = read.build
		if not self.editing and build.cls ~= d.cls then setClass(d, build.cls) end
		if not d.specTouched and build.cls == d.cls and build.total > 0 then
			local best = 1
			for t = 2, ns.TalentShape.TREES do
				if build.points[t] > build.points[best] then best = t end
			end
			d.specId = ns.Specs.Of(d.cls)[best].spec
			d.spec:Select(d.specId, true)
		end
	end
	local note = nil
	if not text:match("%S") then note = L["BUILDS_PASTE_NOTE"] end
	local warnings = View.WarningText(read)
	fill(d.scroll, View.DIALOG_WIDTH - 432, note or warnings, read, why)
	if warnings then Theme.Text(d.scroll.note, "warn") else Theme.Text(d.scroll.note, "text-3") end
	self:FieldsChanged()
end

local function buildDialog()
	local d = Widgets.Dialog(UIParent, "AzerothAccordBuildDialog", { width = View.DIALOG_WIDTH, height = View.DIALOG_HEIGHT })
	local card = d.card
	d:SetTitle("")
	local function label(text, x, y)
		local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		fs:SetText(text)
		return fs
	end
	local function select(x, y, onSelect)
		local s = Widgets.Select(card, { width = 168, onSelect = onSelect })
		s:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		return s
	end
	label(L["BUILDS_FIELD_CLASS"], 24, 60)
	d.class = select(24, 78, function(cls)
		setClass(d, cls)
		d.specTouched = false
		View:CodeChanged()
	end)
	d.class:SetChoices(classChoices())
	label(L["BUILDS_FIELD_SPEC"], 208, 60)
	d.spec = select(208, 78, function(spec)
		d.specId, d.specTouched = spec, true
		View:FieldsChanged()
	end)
	label(L["BUILDS_FIELD_CONTEXT"], 24, 120)
	d.context = select(24, 138, function(ctx)
		d.ctx = ctx
		View:FieldsChanged()
	end)
	local contexts = {}
	for _, ctx in ipairs(B().CONTEXTS) do contexts[#contexts + 1] = { id = ctx, text = contextName(ctx) } end
	d.context:SetChoices(contexts)
	label(L["BUILDS_FIELD_TITLE"], 24, 180)
	d.titleBox = Widgets.EditBox(card, { width = 352, dense = true, maxBytes = B().TITLE_MAX,
		onChange = function() View:FieldsChanged() end })
	d.titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -198)
	label(L["BUILDS_FIELD_NOTE"], 24, 244)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -262)
	d.field:SetSize(352, 108)
	local edit = CreateFrame("EditBox", nil, d.field)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(B().NOTE_MAX)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	edit:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function()
		count(d)
		View:FieldsChanged()
	end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.count = Widgets.Text(card, "Small", "text-3", "RIGHT")
	d.count:SetPoint("TOPRIGHT", d.field, "BOTTOMRIGHT", 0, -4)
	label(L["BUILDS_FIELD_CODE"], 24, 392)
	d.code = Widgets.EditBox(card, { width = 352, dense = true, placeholder = L["BUILDS_PASTE_HINT"],
		onChange = function() View:CodeChanged() end })
	d.code:SetPoint("TOPLEFT", card, "TOPLEFT", 24, -410)
	d.mine = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_USE_MINE"), text = L["BUILDS_USE_MINE"], style = "text", dense = true,
		onClick = function() View:UseMine() end })
	d.mine:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -454)
	d.scroll = scroller(card)
	d.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", 408, -60)
	d.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -24, 100)
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 24, 72)
	d.status:SetPoint("RIGHT", card, "RIGHT", -24, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_SAVE"), text = L["BUILDS_SAVE"], style = "filled", onClick = function() View:Save() end })
	d.cancel = Widgets.Button(card, { text = L["BUILDS_CANCEL"], style = "outlined",
		onClick = function() View:Cancel() end })
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.titleBox, d.edit, d.code }, d.ok)
	return d
end

local function open(self, rec)
	local M = B()
	if not (M and M.Enabled() and officer()) then return nil end
	if ns.Compat.InCombat() then
		if ns.addon then ns.addon:Print(L["BUILDS_COMBAT"]) end
		return nil
	end
	if not self.dialog then self.dialog = buildDialog() end
	local d = self.dialog
	defaults()
	d.loading = true
	self.editing = rec and rec.id or nil
	d.baseRev = rec and rec.rev or nil
	disarm(d)
	d.title:SetText(L[rec and "BUILDS_EDIT_TITLE" or "BUILDS_NEW_TITLE"])
	setClass(d, rec and rec.cls or self.cls, rec and rec.spec or (self.spec ~= "all" and self.spec) or nil)
	d.specTouched = rec ~= nil or self.spec ~= "all"
	d.ctx = rec and rec.ctx or self.ctx
	d.context:Select(d.ctx, true)
	-- a build keeps its class and its context (BLD-03)
	d.class:SetEnabled(rec == nil)
	d.context:SetEnabled(rec == nil)
	d.titleBox:SetText(rec and rec.title or "")
	d.edit:SetText(rec and rec.note or "")
	d.code:SetText(rec and rec.code or "")
	count(d)
	self:CodeChanged()
	d.loading = nil
	d.initial = snapshot(d)
	paintDialog(d)
	d.scroll:SetVerticalScroll(0)
	d:Open()
	return d
end

function View:OpenNew() return open(self, nil) end

function View:OpenEdit(id)
	local rec = id and B() and B():Get(id)
	if not rec then return nil end
	return open(self, rec)
end

-- "Use my talents": the code of the character's talents, read only. Returns the code, or nil.
function View:UseMine()
	local d = self.dialog
	if not d then return nil end
	local trees, shape = nil, nil
	if ns.TalentShape then trees, shape = ns.TalentShape.Mine() end
	local code = trees and ns.TalentCode.Encode(shape.cls, shape.print, trees) or nil
	if not code then
		d.message, d.messageToken = L["BUILDS_NO_MINE"], "err"
		paintDialog(d)
		return nil
	end
	if self.editing and shape.cls ~= d.cls then
		d.message, d.messageToken = View.ErrorText("mismatch"), "err"
		paintDialog(d)
		return nil
	end
	d.code:SetText(code)
	self:CodeChanged()
	return code
end

-- Writes what the window says. Returns the record, or false and a reason ("warnings": asked once more).
function View:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local spec = typed(d)
	if d.armed ~= "warn" and d.armed ~= "changed" and View.WarningText(d.read) then
		d.armed, d.message, d.messageToken = "warn", L["BUILDS_WARN_ASK"], "warn"
		paintDialog(d)
		return false, "warnings"
	end
	local rec, why, author = B():Save(self.editing, spec, d.baseRev)
	if not rec then
		if why == "changed" then
			-- another officer saved meanwhile: say so, and a second click writes over that revision
			local held = B():Get(self.editing)
			d.baseRev = held and held.rev
			d.armed, d.message, d.messageToken = "changed", L["BUILDS_CHANGED_BY"]:format(nameOf(author)), "warn"
		else
			d.armed, d.message, d.messageToken = nil, View.ErrorText(why), "err"
		end
		paintDialog(d)
		return false, why
	end
	d:Close()
	-- the filters follow, so the build written is on screen
	self.cls, self.ctx, self.pickedClass, self.pickedSpec = rec.cls, rec.ctx, true, true
	if self.spec ~= "all" then self.spec = rec.spec end
	self.chosen, self.scrollTop = rec.id, true
	unarm()
	self:Redraw()
	return rec
end

-- "Cancel": over changes the first click asks. Returns true when the window closed.
function View:Cancel()
	local d = self.dialog
	if not d then return true end
	if d.armed ~= "cancel" and snapshot(d) ~= d.initial then
		d.armed, d.message, d.messageToken = "cancel", L["BUILDS_CANCEL_ASK"], "warn"
		paintDialog(d)
		return false
	end
	disarm(d)
	d:Close()
	return true
end

if ns.addon then
	ns.addon.BuildsView = View
	if ns.Bus then
		local function changed() View:Changed() end
		ns.Bus:On("BUILDS_CHANGED", changed)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("ROLE_CHANGED", function()
			if View.dialog and not officer() then View.dialog:Close() end
			changed()
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.ctx, View.cls, View.spec, View.chosen, View.mine = nil, nil, nil, nil, nil
			View.pickedClass, View.pickedSpec, View.editing = nil, nil, nil
			unarm()
			if View.dialog then View.dialog:Close() end
			if View.codeDialog then View.codeDialog:Close() end
			changed()
		end)
	end
end
