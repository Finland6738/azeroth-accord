-- OverviewView: the Builds page of the Builds destination, the overview of one class and content (M18.13; SPEC-24 §11;
-- ui-style §9). Lua 5.1.
--
-- Beside the class list and under the content chips of UI/BuildsShell.lua (no spec chips: every spec has its card), one
-- card per spec of the class, three side by side, one under the other when the room is narrow (the guild window's
-- panel). The character's spec is the first. Each card has the client's spec icon and the spec's name, then four rows,
-- one per page:
--   * Talent trees  the latest build's points "21/30/0" and its title; with more builds "+2"; else "No build";
--   * Equipment     "You have 9 of 17" (this computer only, BuildKit:HaveCount) or "No gear set";
--   * Stats         the first three stats with their relations ("Strength > Critical strike ≥ Hit"), or "No stat priority";
--   * Guides        the titles of the guides this client holds (they arrive on demand, SPEC-24 §7.7), or "No guides yet".
-- A row opens its page with the same class, content and spec (BuildsShell:SetAll), the criterion of M18.13.
-- Accessibility (ui-style §9): each row is 48 high with the hover and pressed layers, the page's icon and name written
-- (never an icon alone), a chevron, and a tooltip "Open <page>"; nothing is said by a colour alone. The page has no
-- filled button: it only leads to the other four.
--   OverviewView.Cards() -> { { spec, t, mine, rows = { talents, gear, stats, guides } } }, OverviewView:Open(spec, page),
--   OverviewView:Refresh()
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
ns.OverviewView, ns.modules = View, ns.modules or {}
ns.modules.OverviewView = View

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, type, tostring, max, min, floor, concat = ipairs, type, tostring, math.max, math.min, math.floor, table.concat

View.PAD = 16
View.GAP = 12
View.HEAD = 56                -- the spec's icon and name
View.ROW = 56                 -- a row: 48 of target and a gap
View.CARD_MIN = 232           -- a card narrower than this: the cards go one under the other
View.WHEEL_STEP = 40
View.STATS = 3                -- the first stats shown
View.GUIDES = 2               -- the guide titles shown, then "+n"
View.PAGES = {
	{ id = "talents", icon = "park", label = "VIEW_BK_TALENTS" },
	{ id = "gear", icon = "apparel", label = "VIEW_BK_GEAR" },
	{ id = "stats", icon = "analytics", label = "VIEW_BK_STATS" },
	{ id = "guides", icon = "school", label = "VIEW_BK_GUIDES" },
}

local function B() return ns.Builds end
local function BK() return ns.BuildKit end
local function BS() return ns.BuildsShell end
local function escape(text) return ns.Contacts and ns.Contacts.Escape(text) or (tostring(text or ""):gsub("|", "||")) end

---------------------------------------------------------------------------------------------------------------------
-- What the page shows
---------------------------------------------------------------------------------------------------------------------
local function talentsRow(cls, spec, ctx)
	local list = B():List({ cls = cls, spec = spec, ctx = ctx })
	local rec = list[1]
	if not rec then return { empty = true, text = L["BK_OV_NO_BUILD"] } end
	local build = ns.TalentCode.Decode(rec.code)
	local points = build and build.points or {}
	-- the points first: they stay seen when a long title is cut
	local text = L["BK_OV_BUILD"]:format(("%d/%d/%d"):format(points[1] or 0, points[2] or 0, points[3] or 0),
		escape(rec.title))
	if #list > 1 then text = text .. "  " .. L["BK_OV_MORE"]:format(#list - 1) end
	return { text = text, id = rec.id }
end

local function gearRow(cls, spec, ctx)
	local gear = BK():Gear(cls, spec, ctx)
	if not gear then return { empty = true, text = L["BK_OV_NO_GEAR"] } end
	local n, total = BK():HaveCount(gear)
	return { text = L["BK_HAVE_COUNT"]:format(n, total), have = n, total = total }
end

local GLYPH = { [">"] = ">", [">="] = ">=", ["="] = "=" }
View.GLYPH = GLYPH

local function statsRow(cls, spec, ctx)
	local prio = BK():Prio(cls, spec, ctx)
	if not prio then return { empty = true, text = L["BK_OV_NO_STATS"] } end
	local parts, shown = {}, min(View.STATS, #prio.rows)
	for i = 1, shown do
		local e = prio.rows[i]
		local name = BK().StatName(e.key)
		parts[#parts + 1] = BK().KnownStat(e.key) and name or escape(name)
		if i < shown and GLYPH[e.rel] then parts[#parts + 1] = GLYPH[e.rel] end
	end
	local text = concat(parts, " ")
	if #prio.rows > shown then text = text .. "  " .. L["BK_OV_MORE"]:format(#prio.rows - shown) end
	return { text = text, rows = #prio.rows }
end

local function guidesRow(cls, spec, ctx)
	local list = BK():Guides({ cls = cls, spec = spec, ctx = ctx })
	if #list == 0 then return { empty = true, text = L["BK_OV_NO_GUIDES"] } end
	local titles = {}
	for i = 1, min(View.GUIDES, #list) do titles[i] = escape(list[i].title) end
	local text = concat(titles, ", ")
	if #list > View.GUIDES then text = text .. "  " .. L["BK_OV_MORE"]:format(#list - View.GUIDES) end
	return { text = text, n = #list }
end

-- The cards of the choice now: one per spec of the class, the character's spec first.
function View.Cards()
	local p = BS():Pick()
	local out, mine = {}, nil
	local own = ns.Compat and ns.Compat.Player.ClassFile() == p.cls and p.mine or nil
	local found = BS().Find(BS().search)   -- while searching only the specs that match in this content
	for _, row in ipairs(ns.Specs.BuildOf(p.cls)) do
		local hit = found and found.entries[p.cls .. ":" .. row.spec .. ":" .. p.ctx]
		local card = not (found and not hit) and { spec = row.spec, t = row.tree, mine = row.spec == own, why = hit and hit.why or {}, rows = {
			talents = talentsRow(p.cls, row.spec, p.ctx), gear = gearRow(p.cls, row.spec, p.ctx),
			stats = statsRow(p.cls, row.spec, p.ctx), guides = guidesRow(p.cls, row.spec, p.ctx) } } or nil
		if card then
			if card.mine then mine = card else out[#out + 1] = card end
		end
	end
	if mine then table.insert(out, 1, mine) end
	return out
end

-- Opens `page` ("talents", "gear", "stats", "guides") on the class and content chosen and `spec`.
function View:Open(spec, page)
	local p = BS():Pick()
	if not BS():SetAll(p.cls, p.ctx, spec) then return false end
	if ns.addon and ns.addon.OpenView then ns.addon:OpenView(page) end
	self.opened = (self.opened or 0) + 1
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function newRow(card, page)
	local row = CreateFrame("Button", nil, card)
	row:SetHeight(48)
	Widgets.RowHover(row)
	row.page = page
	row.icon = Widgets.Icon(row, page.icon, 20, "accent", "ARTWORK")
	row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -6)
	row.label = Widgets.Text(row, "label-medium", "text-2", "LEFT")
	row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -6)
	row.label:SetText(L[page.label])
	row.value = Widgets.Text(row, "Body", "text-1", "LEFT")
	row.value:SetWordWrap(false)
	row.value:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
	row.chevron = Widgets.Icon(row, "chevron_right", 20, "text-3", "ARTWORK")
	row.chevron:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row:SetScript("OnClick", function(self) View:Open(self.spec, self.page.id) end)
	Widgets.Tooltip.Attach(row, function(self)
		return { L[self.page.label], L["BK_OV_OPEN"]:format(L[self.page.label]) }
	end)
	return row
end

local function newCard(parent)
	local card = Widgets.Card(parent, {})
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(32, 32)
	card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", View.PAD, -View.PAD)
	card.fallback = Widgets.Icon(card, "build", 32, "text-3", "ARTWORK")   -- Accord's own icon when the client has none
	card.fallback:SetPoint("TOPLEFT", card, "TOPLEFT", View.PAD, -View.PAD)
	card.name = Widgets.Text(card, "title-medium", "text-1", "LEFT")
	card.name:SetWordWrap(false)
	card.name:SetPoint("LEFT", card.icon, "RIGHT", 12, 0)
	card.badge = Widgets.Text(card, "label-medium", "text-3", "LEFT")
	card.badge:SetPoint("LEFT", card.name, "RIGHT", 8, 0)
	card.why = Widgets.Text(card, "Small", "accent", "LEFT")   -- why the search found this spec (#421)
	card.why:SetWordWrap(false)
	card.why:SetPoint("TOPLEFT", card, "TOPLEFT", View.PAD, -View.PAD - 38)
	card.rows = {}
	for i, page in ipairs(View.PAGES) do card.rows[i] = newRow(card, page) end
	return card
end

function View.build(f)
	View.frame = f
	f.chrome = BS().Chrome(f, { specs = false })
	f.scroll = CreateFrame("ScrollFrame", nil, f)
	f.page = CreateFrame("Frame", nil, f.scroll)
	f.page:SetSize(400, 1)
	f.scroll:SetScrollChild(f.page)
	f.scroll:EnableMouseWheel(true)
	f.scroll.height = 0
	f.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	f.cards = {}
	f.refresh = function() View.refresh(f) end
	f:SetScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

function View:Refresh()
	local f = self.frame
	if f and f:IsVisible() then View.refresh(f) end
end

local function cardHeight() return View.PAD + View.HEAD + #View.PAGES * View.ROW + View.PAD - 8 end

local function fill(card, d, width)
	local p = BS():Pick()
	local icon = BS().SpecIcon(p.cls, d.t, d.spec)
	card.icon:SetTexture(icon)
	card.icon:SetShown(icon ~= nil)
	card.fallback:SetShown(icon == nil)
	card.name:SetText(ns.Specs.Name(d.spec))
	card.badge:SetText(d.mine and L["BK_OV_YOURS"] or "")
	card.why:SetWidth(max(40, width - 2 * View.PAD))
	card.why:SetText(table.concat(d.why or {}, "  ·  "))
	card.name:SetWidth(max(60, min(card.name:GetStringWidth() or 0, width - 2 * View.PAD - 44 - 80) + 2))
	local y = View.PAD + View.HEAD
	for i, page in ipairs(View.PAGES) do
		local row, data = card.rows[i], d.rows[page.id]
		row.spec, row.data = d.spec, data
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -y)
		row:SetWidth(width - 16)
		row.value:SetWidth(max(40, width - 16 - 36 - 32))
		row.value:SetText(data.text)
		-- an empty part reads in text-3 and says so in words, not only by the colour
		Theme.Text(row.value, data.empty and "text-3" or "text-1")
		y = y + View.ROW
	end
end

function View.refresh(f)
	if not BS().On() then return end
	local x, y, width, height = f.chrome:Layout()
	local cards = View.Cards()
	View.cards = cards
	f.scroll:ClearAllPoints()
	f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	f.scroll:SetSize(width, height)
	local n = #cards
	local across = n > 0 and (width - (n - 1) * View.GAP) / n >= View.CARD_MIN
	View.stacked = not across
	local cardW = across and floor((width - (n - 1) * View.GAP) / n) or width
	local h = cardHeight()
	for i = 1, max(n, #f.cards) do
		local card = f.cards[i]
		if i <= n then
			if not card then
				card = newCard(f.page)
				f.cards[i] = card
			end
			card:ClearAllPoints()
			if across then
				card:SetPoint("TOPLEFT", f.page, "TOPLEFT", (i - 1) * (cardW + View.GAP), 0)
			else
				card:SetPoint("TOPLEFT", f.page, "TOPLEFT", 0, -(i - 1) * (h + View.GAP))
			end
			card:SetSize(cardW, h)
			fill(card, cards[i], cardW)
			card:Show()
		elseif card then
			card:Hide()
		end
	end
	local used = across and h or n * h + max(0, n - 1) * View.GAP
	f.scroll.height = used
	f.page:SetSize(width, max(1, used))
	if f.scroll.UpdateScrollChildRect then f.scroll:UpdateScrollChildRect() end
	View.drawn = (View.drawn or 0) + 1
end

if ns.Shell then
	ns.Shell:RegisterView("build", { label = L["VIEW_BK_BUILDS"], order = 57.1, dest = "build", search = true,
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
	ns.addon.OverviewView = View
	if ns.Bus then
		local function redraw() View:Refresh() end
		ns.Bus:On("BUILDKIT_CHANGED", redraw)
		ns.Bus:On("BUILDS_CHANGED", redraw)
		ns.Bus:On("BUILDS_PICK_CHANGED", redraw)
		ns.Bus:On("INVENTORY_CHANGED", redraw)
		ns.Bus:On("GUILD_CHANGED", redraw)
	end
end
