-- TalentsView: the Talent trees page of the Builds destination, read only (M18.8; SPEC-24 §5.1; ui-style §9). Lua 5.1.
--
-- Beside the class list and under the chips of UI/BuildsShell.lua, one card:
--   * at the top the build's title, its spec, content, author and the day of the last edit; a build menu when the spec
--     has more than one build in that content (the latest first); "Copy code" (the one filled button: the copy box of
--     M15.7) and "Open a code" (a text button); officers also "New build" and "Edit" (the window of M15.7 until the
--     editor of M18.9);
--   * the three trees drawn like the game's window (UI/TalentTree.lua, game style): the client's background art, icons,
--     ranks "n/m", the prerequisite arrows, the game's tooltip with "In this build: rank n/m". When three trees do not
--     fit even at the smallest cells (the narrow guild panel) one tree shows at a time, chosen with three chips, and a
--     line says Pop out shows all three;
--   * the bar of the points: Level (60, or the points + 9 for Questing), Available (level - 9), Spent, Remaining;
--   * the note, and "Accord never changes your talents".
-- Without a tree (no shape from the client, a code of other trees) the card says so as M15 does, and the code can
-- still be copied. Without a build for the choice: the empty state, and New build for an officer.
-- Nothing here buys, saves, loads or previews a talent (SPEC-19 §8.6, BKT-01).
--   View:Choose(id) (the build menu), View:Copy(), View:OpenCode(), View:OpenNew(), View:OpenEdit(), View:ShowTree(t)
--   View.Points(rec) -> { level, available, spent, remaining }
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.TalentsView, ns.modules = View, ns.modules or {}
ns.modules.TalentsView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, floor, max, min, date = ipairs, math.floor, math.max, math.min, date

View.PAD = 16
View.HEAD = 64            -- the title, the subtitle and the buttons
View.BAR = 48             -- the bar of the points
View.GAP = 12
View.WHEEL_STEP = 40
View.MAX_LEVEL = 60

local function B() return ns.Builds end
local function BS() return ns.BuildsShell end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end

---------------------------------------------------------------------------------------------------------------------
-- What the page shows
---------------------------------------------------------------------------------------------------------------------
-- The builds of the choice now, the latest first.
function View.List()
	local p = BS():Pick()
	return B():List({ cls = p.cls, spec = p.spec, ctx = p.ctx })
end

-- The build shown: the one chosen in the menu while it is in the list, else the latest.
function View:Current()
	local list = View.List()
	for _, rec in ipairs(list) do
		if rec.id == self.chosen then return rec, list end
	end
	return list[1], list
end

-- The four counts of the bar (SPEC-24 §5.1): Raid and PvP at level 60; Questing at the points + 9.
function View.Points(rec)
	local build = rec and ns.TalentCode.Decode(rec.code) or nil
	local spent = build and build.total or 0
	local level = View.MAX_LEVEL
	if rec and rec.ctx == "level" then
		level = min(View.MAX_LEVEL, max(ns.TalentCode.FIRST_LEVEL + 1, spent + ns.TalentCode.FIRST_LEVEL))
	end
	local available = level - ns.TalentCode.FIRST_LEVEL
	return { level = level, available = available, spent = spent, remaining = available - spent }
end

function View:Choose(id)
	self.chosen = id
	self:Redraw()
end

function View:ShowTree(t)
	self.only = t
	self:Redraw()
end

function View:Copy()
	local rec = self:Current()
	if not rec then return nil end
	ns.CopyBox:Open(rec.code, L["BUILDS_COPY_TITLE"], L["BUILDS_COPY_HINT"])
	return rec.code
end

function View:OpenCode()
	return ns.BuildsView and ns.BuildsView:OpenCode() or nil
end

-- The window of M15.7 (M18.9 gives the page its own editor), on the choice of this page.
function View:OpenNew()
	local BV = ns.BuildsView
	if not BV then return nil end
	local p = BS():Pick()
	BV.cls, BV.ctx, BV.spec, BV.pickedClass, BV.pickedSpec = p.cls, p.ctx, p.spec, true, true
	return BV:OpenNew()
end

function View:OpenEdit()
	local rec = self:Current()
	if not (rec and ns.BuildsView) then return nil end
	return ns.BuildsView:OpenEdit(rec.id)
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function count(f, key, x)
	local box = CreateFrame("Frame", nil, f)
	box:SetSize(120, View.BAR)
	box.value = Widgets.Text(box, "MonoMedium", "text-1", "LEFT")
	box.value:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -6)
	box.label = Widgets.Text(box, "label-medium", "text-3", "LEFT")
	box.label:SetPoint("TOPLEFT", box.value, "BOTTOMLEFT", 0, -4)
	box.label:SetText(L[key])
	return box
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
	f.copy = Widgets.Button(card, { text = L["BUILDS_COPY"], style = "filled", dense = true, icon = "content_copy",
		onClick = function() View:Copy() end })
	f.openCode = Widgets.Button(card, { text = L["BUILDS_OPEN_CODE"], style = "text", dense = true,
		onClick = function() View:OpenCode() end })
	f.edit = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_EDIT"), text = L["BUILDS_EDIT"], style = "outlined",
		dense = true, onClick = function() View:OpenEdit() end })
	f.new = Widgets.Button(card, { text = L["BUILDS_NEW"], style = "tonal", dense = true, icon = "plus",
		onClick = function() View:OpenNew() end })
	f.menu = Widgets.Select(card, { width = 220, onSelect = function(id) View:Choose(id) end })
	f.trees = Widgets.ChipRow(card, function(t) View:ShowTree(t) end)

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
	f.tree = ns.TalentTree.New(f.page, { game = true })
	f.info = Widgets.Text(f.page, "Body", "text-2", "LEFT")
	f.info:SetWordWrap(true)
	f.info:SetJustifyV("TOP")
	f.bar = CreateFrame("Frame", nil, f.page)
	f.bar.parts = Theme.Panel(f.bar, { radius = "small", fill = "surface-2", border = false })
	f.counts = {}
	for i, key in ipairs({ "BK_LEVEL", "BK_AVAILABLE", "BK_SPENT", "BK_REMAINING" }) do
		f.counts[i] = count(f.bar, key)
	end
	f.hint = Widgets.Text(f.page, "body-small", "text-3", "LEFT")
	f.hint:SetWordWrap(true)
	f.note = Widgets.Text(f.page, "Body", "text-1", "LEFT")
	f.note:SetWordWrap(true)
	f.note:SetJustifyV("TOP")
	f.never = Widgets.Text(f.page, "body-small", "text-3", "LEFT")
	f.never:SetText(L["BUILDS_NEVER_APPLIED"])

	f.emptyIcon = Widgets.Icon(card, "park", 32, "text-3", "ARTWORK")
	f.empty = Widgets.Text(card, "Body", "text-2", "CENTER")
	f.empty:SetWordWrap(true)
	f.refresh = function() View.refresh(f) end
	f:SetScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

function View:Redraw()
	local f = self.frame
	if f and f:IsVisible() then View.refresh(f) end
end

-- Puts the regions of the scrolling page one under the other; returns the height used.
local function fillPage(f, rec, width)
	local y = 0
	local read, why = B().Read(rec.code)
	f.read = read
	-- the trees: three side by side, or one at a time when they do not fit at the smallest cells
	local cols = {}
	if read and read.fits == "ok" then
		for t, tree in ipairs(read.shape.trees) do
			local widest = 1
			for _, talent in ipairs(tree) do widest = max(widest, talent.col) end
			cols[t] = widest
		end
	end
	local one = #cols > 0 and ns.TalentTree.GameCell(cols, width) == nil
	f.one = one
	f.tree:SetOnly(one and (View.only or 1) or nil)
	local h = f.tree:Set(read, width)
	f.tree:ClearAllPoints()
	f.tree:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
	y = y + h + (h > 0 and View.GAP or 0)
	-- without the trees: why, in M15's words
	local text, token = nil, nil
	if not (read and read.fits == "ok") then text, token = ns.BuildsView.CodeText(read, why) end
	f.info:SetShown(text ~= nil)
	if text then
		f.info:ClearAllPoints()
		f.info:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
		f.info:SetWidth(width)
		f.info:SetText(text)
		Theme.Text(f.info, token)
		y = y + max(30, f.info:GetStringHeight() or 0) + View.GAP
	end
	-- the four counts
	local points = View.Points(rec)
	local values = { points.level, points.available, points.spent, points.remaining }
	f.bar:ClearAllPoints()
	f.bar:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
	f.bar:SetSize(width, View.BAR)
	local each = floor(width / 4)
	for i, box in ipairs(f.counts) do
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", f.bar, "TOPLEFT", 16 + (i - 1) * each, 0)
		box.value:SetText(tostring(values[i]))
		Theme.Text(box.value, (i == 4 and values[i] < 0) and "err" or "text-1")
	end
	f.points = points
	y = y + View.BAR + View.GAP
	-- one tree at a time: why
	local narrowPanel = ns.Shell and ns.Shell.content and ns.Shell.content.mode == "tab"
	f.hint:SetShown(one)
	if one then
		f.hint:ClearAllPoints()
		f.hint:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
		f.hint:SetWidth(width)
		f.hint:SetText(L[narrowPanel and "BK_ONE_TREE_POP" or "BK_ONE_TREE"])
		y = y + 18 + View.GAP
	end
	f.note:SetShown(rec.note ~= "")
	if rec.note ~= "" then
		f.note:ClearAllPoints()
		f.note:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
		f.note:SetWidth(width)
		f.note:SetText(escape(rec.note))
		y = y + max(16, f.note:GetStringHeight() or 0) + View.GAP
	end
	f.never:ClearAllPoints()
	f.never:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -y)
	f.never:SetWidth(width)
	y = y + 16
	return y
end

function View.refresh(f)
	if not BS().On() then return end
	local x, y, width, height = f.chrome:Layout()
	local p = BS():Pick()
	local rec, list = View:Current()
	if rec then View.chosen = rec.id end
	View.list = list

	local card, pad = f.card, View.PAD
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	card:SetSize(width, height)
	local inner = width - 2 * pad
	local writer = officer() and B():CanWrite()
	local empty = rec == nil

	-- the head: title and subtitle at the left, the buttons at the right
	f.copy:SetShown(not empty)
	f.openCode:SetShown(true)
	f.edit:SetShown(writer and not empty)
	f.new:SetShown(writer)
	local right = -pad
	for _, b in ipairs({ f.copy, f.openCode, f.edit, f.new }) do
		if b:IsShown() then
			b:ClearAllPoints()
			b:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, -pad)
			right = right - (b:GetWidth() or 0) - 8
		end
	end
	local titleRoom = max(80, inner + right + pad - 8)
	f.title:ClearAllPoints()
	f.title:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -pad)
	f.title:SetWidth(titleRoom)
	f.subtitle:ClearAllPoints()
	f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.subtitle:SetWidth(titleRoom)
	f.title:SetShown(not empty)
	f.subtitle:SetShown(not empty)
	local top = pad + View.HEAD - 16

	-- the build menu, when the choice has more than one
	f.menu:SetShown(#list > 1)
	if #list > 1 then
		local choices = {}
		for _, r in ipairs(list) do
			choices[#choices + 1] = { id = r.id, text = L["BK_BUILD_ITEM"]:format(escape(r.title), nameOf(r.author)) }
		end
		f.menu:SetChoices(choices)
		f.menu:Select(rec.id, true)
		f.menu:ClearAllPoints()
		f.menu:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -top)
		top = top + 32 + View.GAP
	end

	f.scroll:SetShown(not empty)
	f.emptyIcon:SetShown(empty)
	f.empty:SetShown(empty)
	if empty then
		f.trees:Hide()
		f.emptyIcon:ClearAllPoints()
		f.emptyIcon:SetPoint("TOP", card, "TOP", 0, -top - 24)
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
		f.empty:SetWidth(max(200, inner - 32))
		f.empty:SetText(L[B():Count({ cls = p.cls }) == 0 and "BUILDS_EMPTY" or "BK_NO_BUILD"])
		f.new:ClearAllPoints()
		f.new:SetPoint("TOP", f.empty, "BOTTOM", 0, -16)
		View.drawn = (View.drawn or 0) + 1
		return
	end

	f.title:SetText(escape(rec.title))
	f.subtitle:SetText(L["BK_SUBTITLE"]:format(ns.Specs.Name(rec.spec), BS().ContextName(rec.ctx), nameOf(rec.author),
		date("%Y-%m-%d", rec.edited)))

	-- one tree at a time: its chips over the scrolling page
	local probe = B().Read(rec.code)
	local cols = {}
	if probe and probe.fits == "ok" then
		for t, tree in ipairs(probe.shape.trees) do
			local widest = 1
			for _, talent in ipairs(tree) do widest = max(widest, talent.col) end
			cols[t] = widest
		end
	end
	local one = #cols > 0 and ns.TalentTree.GameCell(cols, inner) == nil
	f.trees:SetShown(one)
	if one then
		local items = {}
		for t, row in ipairs(ns.Specs.Of(rec.cls)) do
			items[t] = { id = t, text = L["TALENT_TREE_HEAD"]:format(ns.Specs.Name(row.spec), probe.build.points[t] or 0) }
		end
		f.trees:SetItems(items, View.only or 1)
		f.trees:ClearAllPoints()
		f.trees:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -top)
		top = top + 32 + View.GAP
	end

	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -top)
	f.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, pad)
	local used = fillPage(f, rec, inner)
	f.scroll.height = used
	f.page:SetSize(inner, max(1, used))
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("talents", { label = L["VIEW_BK_TALENTS"], order = 57.2, dest = "build",
		visible = function() return BS() ~= nil and BS().On() end,
		build = function(f)
			View.build(f)
			-- the client may not have had the trees ready when they were first asked for: ask again on each visit
			local function visit()
				if ns.TalentShape then ns.TalentShape:Reset() end
				if ns.Roster and not f.watching then f.watching = true ns.Roster:Watch() end
			end
			f:SetScript("OnShow", function()
				visit()
				View.refresh(f)
			end)
			f:SetScript("OnHide", function()
				if f.watching then f.watching = false ns.Roster:Unwatch() end
			end)
			visit()
			View.refresh(f)
		end })
end

if ns.addon then
	ns.addon.TalentsView = View
	if ns.Bus then
		local function changed() View:Redraw() end
		ns.Bus:On("BUILDS_PICK_CHANGED", function()
			View.chosen, View.only = nil, nil
			changed()
		end)
		ns.Bus:On("ROSTER_UPDATED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("GUILD_CHANGED", function()
			View.chosen, View.only = nil, nil
			changed()
		end)
	end
end
