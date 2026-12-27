-- Review: the officers' page "To review" (M30.4, SPEC-29 §8.5, §10.4). Lua 5.1. The page is there only while the new sync engine runs,
-- which no published version does.
--
-- Left   what waits for an officer: two versions of one record, and the changes of somebody who is an officer no more
-- Right  the two texts side by side, each with who wrote it and when; what the other one does not have is bright, the rest dim. Under
--        each one its button: a choice is one click on the row and one on the button. The two weigh the same: neither choice is recommended
-- More than two versions: the arrows over the right text go from one to the next.
-- The choice itself is Engine/States.lua (Settle, Confirm, Refuse).
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.ReviewView, ns.modules = View, ns.modules or {}
ns.modules.ReviewView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, max, min, tostring = ipairs, math.max, math.min, tostring

View.PAGE = "toreview"
View.LIST = 230              -- the width of the list
View.ROW = 44
View.GAP = 16
View.HEAD = 46               -- over a text: what it is, who and when
View.LINE = 4                -- between two lines
View.WHEEL = 40

local function S() return ns.RecordState end

function View.Visible()
	local f = S() and S().Facade()
	return f ~= nil and ns.Role ~= nil and ns.Role:IsOfficer() == true
end

-- The list, kept until something changes: it opens contents.
function View.Items()
	local f = View.Visible() and S().Facade()
	if not f then return {} end
	if not View.items then
		View.items = {}
		for _, item in ipairs(f:Review()) do if S().Shown(item.set) then View.items[#View.items + 1] = item end end
	end
	return View.items
end
function View.Count() return #View.Items() end

local function keyOf(item) return item.set .. "|" .. item.id .. "|" .. (item.leaf or "") end

-- "Written by X, 2026-12-15 20:10"
function View.Who(rec)
	if not rec then return "" end
	return L["REV_BY"]:format(ns.Provenance.AuthorName(rec.author), ns.Dates.Time(rec.time))
end

-- The words of a refusal.
function View.Reason(why)
	if why == "owner" or why == "authority" then return L["REV_ERR_OWNER"] end
	return L["REV_ERR"]:format(tostring(why))
end

local function finish(ok, why)
	View.error = not ok and View.Reason(why) or nil
	View.items = nil
	if ok and ns.addon then ns.addon:Print(L["REV_DONE"]) end
	View:Redraw()
	if ns.Shell then ns.Shell:UpdateBadges() end
	return ok, why
end

-- The button under the left or the right text.
function View:Choose(side)
	local item, f = self.item, S().Facade()
	if not (item and f) then return false end
	if item.kind == "late" then
		if side == 1 then return finish(f:Refuse(item)) end
		return finish(f:Confirm(item))
	end
	return finish(f:Settle(item.set, item.id, item.versions[side == 1 and 1 or self.other or 2]))
end

---------------------------------------------------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------------------------------------------------
local function pane(f, side)
	local p = CreateFrame("Frame", nil, f)
	p.title = Widgets.Text(p, "H2", "text-1", "LEFT")
	p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.who = Widgets.Text(p, "Small", "text-3", "LEFT")
	p.who:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -22)
	p.who:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -22)
	p.who:SetWordWrap(false)
	local scroll = CreateFrame("ScrollFrame", nil, p)
	scroll:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -View.HEAD)
	scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 44)
	p.scroll, p.page, p.lines, p.height = scroll, CreateFrame("Frame", nil, scroll), {}, 0
	p.page:SetSize(200, 1)
	scroll:SetScrollChild(p.page)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local v = (self:GetVerticalScroll() or 0) - delta * View.WHEEL
		self:SetVerticalScroll(min(max(0, p.height - (self:GetHeight() or 0)), max(0, v)))
	end)
	p.keep = Widgets.Button(p, { icon = ns.Assets.ActionIcon("REV_KEEP"), text = L["REV_KEEP"], style = "tonal", dense = true,
		onClick = function() View:Choose(side) end })
	p.keep:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 4)
	Widgets.Tooltip.Attach(p.keep, function() return p.tip and { p.keep:GetLabel(), { text = p.tip, token = "text-2" } } end, "TOP")
	return p
end

local function fill(p, lines, bright, width)
	p.page:SetWidth(width)
	local y = 0
	for i, l in ipairs(lines) do
		local fs = p.lines[i]
		if not fs then
			fs = Widgets.Text(p.page, "Body", "text-1", "LEFT")
			fs:SetWordWrap(true)
			p.lines[i] = fs
		end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", p.page, "TOPLEFT", 0, -y)
		fs:SetWidth(width)
		fs:SetText(l.label and L["REV_FIELD"]:format(l.label, l.text) or l.text)
		Theme.Text(fs, (bright[i] or l.gone) and "text-1" or "text-3")
		fs:Show()
		y = y + max(l.text == "" and 10 or 14, fs:GetStringHeight() or 0) + View.LINE
	end
	for i = #lines + 1, #p.lines do p.lines[i]:Hide() end
	p.height = y
	p.page:SetHeight(max(1, y))
	p.scroll:SetVerticalScroll(0)
end

local function row(f, i)
	local b = f.rows[i]
	if b then return b end
	b = CreateFrame("Button", nil, f.list)
	b:SetHeight(View.ROW)
	b:SetPoint("TOPLEFT", f.list, "TOPLEFT", 0, -(i - 1) * View.ROW)
	b:SetPoint("TOPRIGHT", f.list, "TOPRIGHT", 0, -(i - 1) * View.ROW)
	b.selected = Widgets.Selection(b)
	Widgets.RowHover(b)
	b.label = Widgets.Text(b, "Body", "text-1", "LEFT")
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -7)
	b.label:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -7)
	b.label:SetWordWrap(false)
	b.sub = Widgets.Text(b, "Small", "text-3", "LEFT")
	b.sub:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -25)
	b.sub:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -25)
	b.sub:SetWordWrap(false)
	b:SetScript("OnClick", function(self) View:Pick(self.item) end)
	f.rows[i] = b
	return b
end

function View:Pick(item)
	self.key, self.other, self.error = item and keyOf(item) or nil, 2, nil
	self:Redraw()
end

local function layout(f)
	local width = f:GetWidth() or 0
	if width <= 0 then width = 720 end
	local w = math.floor((width - View.LIST - 2 * View.GAP) / 2)
	for i, p in ipairs(f.panes) do
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", f, "TOPLEFT", View.LIST + View.GAP + (i - 1) * (w + View.GAP), -View.top)
		p:SetPoint("BOTTOM", f, "BOTTOM", 0, 24)
		p:SetWidth(w)
	end
	return w
end

function View:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	local items = View.Items()
	local picked
	for _, item in ipairs(items) do if keyOf(item) == self.key then picked = item end end
	picked = picked or items[1]
	self.item, self.key = picked, picked and keyOf(picked)
	local rows = max(1, math.floor((f.list:GetHeight() or 0) / View.ROW))
	self.offset = min(self.offset or 0, max(0, #items - rows))
	for i = 1, max(#f.rows, min(#items, rows)) do
		local item, b = items[i + self.offset], row(f, i)
		b:SetShown(item ~= nil and i <= rows)
		if item then
			b.item = item
			b.label:SetText(S().Title(item.set, item.late or item.versions[1], item.id))
			b.sub:SetText(L[item.kind == "late" and "REV_KIND_LATE" or "REV_KIND_CONFLICT"])
			local on = item == picked
			b.selected:SetShown(on)
			Theme.Text(b.label, on and "on-secondary-container" or "text-1")
			Theme.OnSelection(b, on)
		end
	end
	f.empty:SetShown(not picked)
	f.list:SetShown(picked ~= nil)
	f.count:SetText(picked and L["REV_COUNT"]:format(#items) or "")
	f.status:SetText(self.error or "")
	local where = picked and S().PageOf(picked.set)
	f.open:SetShown(where ~= nil and ns.Pages.Ask("view.shows", (ns.Shell.SplitKey(where))) ~= false)   -- never a hidden page
	for _, p in ipairs(f.panes) do p:SetShown(picked ~= nil) end
	if not picked then f.prev:Hide() f.next:Hide() return end
	local width = layout(f)
	local late = picked.kind == "late"
	local n = late and 2 or min(max(2, self.other or 2), #picked.versions)
	self.other = n
	local a, b = picked.versions[1], late and picked.late or picked.versions[n]
	local left, right = S().Lines(picked.set, a), S().Lines(picked.set, b)
	local one, two = f.panes[1], f.panes[2]
	one.title:SetText(L["REV_SHOWN"])
	one.who:SetText(a and View.Who(a) or L["REV_NOTHING"])
	two.title:SetText(L[late and "REV_LATE" or "REV_OTHER"])
	two.who:SetText(View.Who(b))
	fill(one, left, S().Differ(left, right), width)
	fill(two, right, S().Differ(right, left), width)
	one.keep:SetLabel(L[late and "REV_REFUSE" or "REV_KEEP"])
	one.keep:SetIconName(ns.Assets.ActionIcon(late and "REV_REFUSE" or "REV_KEEP"))
	two.keep:SetLabel(L[late and "REV_ACCEPT" or "REV_KEEP"])
	one.tip, two.tip = L[late and "REV_REFUSE_TIP" or "REV_KEEP_TIP"], L[late and "REV_ACCEPT_TIP" or "REV_KEEP_TIP"]
	local more = not late and #picked.versions > 2
	f.prev:SetShown(more)
	f.next:SetShown(more)
	if more then
		f.prev:SetEnabled(n > 2)
		f.next:SetEnabled(n < #picked.versions)
	end
end

local function build(f)
	View.frame = f
	f.rows, f.panes = {}, {}
	f.help = Widgets.Text(f, "Small", "text-2", "LEFT")
	f.help:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	f.help:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	f.help:SetWordWrap(true)
	f.help:SetText(L["REV_HELP"])
	View.top = 40
	f.list = CreateFrame("Frame", nil, f)
	f.list:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.top)
	f.list:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 24)
	f.list:SetWidth(View.LIST)
	f.list:EnableMouseWheel(true)
	f.list:SetScript("OnMouseWheel", function(_, delta) View.offset = max(0, (View.offset or 0) - delta) View:Redraw() end)
	for side = 1, 2 do f.panes[side] = pane(f, side) end
	f.open = Widgets.Button(f.panes[1], { icon = ns.Assets.ActionIcon("REV_OPEN"), text = L["REV_OPEN"], style = "text", dense = true,
		onClick = function()
			local key = View.item and S().PageOf(View.item.set)
			if key then ns.Shell:OpenView(key) end
		end })
	f.open:SetPoint("LEFT", f.panes[1].keep, "RIGHT", 8, 0)
	Widgets.Tooltip.Attach(f.open, { L["REV_OPEN"], { text = L["REV_OPEN_TIP"], token = "text-2" } }, "TOP")
	local function step(d) return function() View.other = (View.other or 2) + d View:Redraw() end end
	f.next = Widgets.IconButton(f.panes[2], { icon = "arrow_down", dense = true, tooltip = L["REV_NEXT"], onClick = step(1) })
	f.next:SetPoint("TOPRIGHT", f.panes[2], "TOPRIGHT", 0, 6)
	f.prev = Widgets.IconButton(f.panes[2], { icon = "arrow_up", dense = true, tooltip = L["REV_PREV"], onClick = step(-1) })
	f.prev:SetPoint("RIGHT", f.next, "LEFT", 0, 0)
	f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
	f.empty:SetPoint("TOP", f, "TOP", 0, -100)
	f.empty:SetText(L["REV_EMPTY"])
	f.count = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 2)
	f.status = Widgets.Text(f, "Small", "err", "RIGHT")
	f.status:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
	f:SetScript("OnSizeChanged", function() View:Redraw() end)
	f:HookScript("OnShow", function() View.items = nil View:Redraw() end)
end

-- The Action Center: one row for each thing to review.
function View.ActionRows()
	local rows = {}
	for _, item in ipairs(View.Items()) do
		local rec = item.late or item.versions[1]
		rows[#rows + 1] = { key = ns.Hash and tostring(ns.Hash.Fast(keyOf(item))) or keyOf(item):sub(1, 60), urgency = 2, time = item.time, who = ns.Provenance.AuthorName((item.late or item.versions[2]).author),
			title = L[item.kind == "late" and "REV_ROW_LATE" or "REV_ROW_CONFLICT"]:format(S().Title(item.set, rec, item.id)), detail = L["REV_ROW_DETAIL"],
			open = function() View.key = keyOf(item) ns.Shell:OpenView("officers:" .. View.PAGE) View:Redraw() end }
	end
	return rows
end

function View:Changed()
	self.items = nil
	if self.frame and self.frame:IsVisible() then self:Redraw() end
end

if ns.OfficersView then
	ns.OfficersView.AddPage(View.PAGE, { label = L["OFF_PAGE_REVIEW"], order = 5, build = build, refresh = function() View:Redraw() end, visible = View.Visible })
end
if ns.Actions then
	ns.Actions:Register("review", { label = "OFF_PAGE_REVIEW", order = 6, events = { "RECORD_STATE_CHANGED", "ROLE_CHANGED", "GUILD_CHANGED" },
		visible = View.Visible, items = function() return View.ActionRows() end })
end
if ns.addon then
	ns.addon.ReviewView = View
	if ns.Bus then
		for _, event in ipairs({ "RECORD_STATE_CHANGED", "ROLE_CHANGED", "GUILD_CHANGED" }) do
			ns.Bus:On(event, function() View:Changed() if ns.Shell and View.Visible() then ns.Shell:UpdateBadges() end end)
		end
	end
end
