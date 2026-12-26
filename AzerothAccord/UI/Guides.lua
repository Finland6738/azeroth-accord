-- GuidesView and GuideEditor: the Guides page of the Builds destination and the officers' editor of a guide (M18.12;
-- SPEC-24 §10; ui-style §9). Lua 5.1.
--
-- Beside the class list and under the chips of UI/BuildsShell.lua (the spec chips have "All specs" here):
--   * at the left the guides of the class the chips choose (the chosen spec and those for every spec, the chosen content
--     and those for every content; "All specs": every guide of the class), sorted by order and title, each with its
--     spec and content under the title; officers "New guide" (tonal) over the list. In a narrow room the list goes
--     over the reader;
--   * the guides are in no summary (SPEC-24 §7.7): opening the page, or choosing another class on it, asks an officer
--     online for the guides of that class this client lacks (Sync:RequestGuides, each class at most every 5 minutes); while the answer comes, a line under the list says so and the copy
--     already held stays shown; with no officer online the line says these are the guides received before;
--   * at the right the reader: the title, "spec, content, by <name>, <day>", and the text one SimpleHTML per block, as
--     the handbook's reader (SPEC-15 §4.2). A guide has no links: "[[…]]" stays text and nothing opens (§10.1). Officers
--     have Edit (outlined) and Remove (outlined, Confirm). The page has no filled button: the editor's Save is its main
--     action.
-- Accessibility (ui-style §9): the chosen guide is marked by the selection's fill and by its title's colour, never by
-- colour alone (the reader shows its title); rows are 48 high; every control has the sizes of §9.5; the reason Save is
-- off is written under the text, not only shown by a disabled button; the byte counts are words, the over-limit count
-- turns `err` and its text says so.
--
-- The editor (officers, SPEC-24 §10.2): a window over the page with the title, the spec (or All specs), the content (or
-- All content; fixed once saved, BKT-11), the order (1–99), the text in the handbook's format with its byte counts,
-- Preview, Save (the one filled button), Cancel (Confirm over changes), Save over it when another officer saved
-- meanwhile (BKT-13), Remove (Confirm). A web address in the title or the text turns Save off and says
-- "Guides cannot contain web addresses" (Q118). Never in combat; with the role lost the window closes.
--   GuidesView.List() -> the guides shown, GuidesView:Choose(id), :Refresh(), :OpenNew(), :OpenEdit(), :Remove()
--   GuideEditor:Open(id), :SetTitle(text), :SetBody(text), :SetSpec(spec), :SetContext(ctx), :SetOrder(n),
--   :TogglePreview(), :Check(), :Save(), :Cancel(), :Remove(); .dialog
local ADDON_NAME, ns = ...
ns = ns or {}
local View, Ed = {}, {}
ns.GuidesView, ns.GuideEditor, ns.modules = View, Ed, ns.modules or {}
ns.modules.GuidesView, ns.modules.GuideEditor = View, Ed

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, type, tostring, tonumber, max, min, floor, ceil = ipairs, type, tostring, tonumber, math.max, math.min,
	math.floor, math.ceil
local concat = table.concat

View.PAD = 16
View.LIST_WIDTH = 240
View.STACK_WIDTH = 560        -- a room narrower than this puts the list over the reader
View.STACK_LIST = 168         -- the list's height then
View.ROW = 48
View.WHEEL_STEP = 40
View.HEADER = 64              -- the reader's title and its line
View.FETCH_WAIT = 10          -- seconds the "asking" line stays when no answer comes

local function BK() return ns.BuildKit end
local function BS() return ns.BuildsShell end
local function C() return ns.Compat end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function writer() return officer() and BK() ~= nil and BK().Enabled() end
local function nameOf(guid) return ns.Handbook and ns.Handbook.NameOf(guid) or "?" end
local function say(fs, text, token) Widgets.Say(fs, text, token or "text-3") end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end

local function group(n)
	local s = tostring(n)
	while true do
		local k
		s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then return s end
	end
end

function View.SpecName(spec)
	if spec == BK().ALL_SPECS then return L["BK_ALL_SPECS"] end
	return ns.Specs.Name(spec)
end

function View.ContextName(ctx)
	if ctx == "all" then return L["BK_ALL_CONTENT"] end
	return BS().ContextName(ctx)
end

---------------------------------------------------------------------------------------------------------------------
-- The text, without links (SPEC-24 §10.1)
---------------------------------------------------------------------------------------------------------------------
-- The HTML of one block of the handbook's format: the writer's text escaped, nothing clickable.
function View.BlockHTML(block)
	local T = ns.HandbookText
	local text = T.Escape(block.text)
	local tag = (block.kind == "h1" or block.kind == "h2") and block.kind or "p"
	if block.kind == "li" then text = T.BULLET .. " " .. text
	elseif block.kind == "oli" then text = block.number .. " " .. text end
	return "<html><body><" .. tag .. ">" .. text .. "</" .. tag .. "></body></html>"
end

local KINDS = {
	h1 = { above = 14, line = 20 }, h2 = { above = 12, line = 18 }, p = { above = 8, line = 16 },
	li = { above = 3, line = 16 }, oli = { above = 3, line = 16 },
}
local INDENT = 14

local function estimate(block, width)
	return max(1, ceil(#block.text / max(1, floor(width / 7)))) * KINDS[block.kind].line
end

local function paintBlock(h)
	local r, g, b = Theme.Color("text-1")
	for _, tag in ipairs({ "p", "h1", "h2" }) do h:SetTextColor(tag, r, g, b) end
	if h.block then h:SetText(View.BlockHTML(h.block)) end
end

-- A frame that scrolls and shows a guide's text: reader:Show(body, width) -> the number of blocks.
local function newReader(parent)
	local r = { blocks = {}, shown = 0 }
	r.scroll = CreateFrame("ScrollFrame", nil, parent)
	r.page = CreateFrame("Frame", nil, r.scroll)
	r.page:SetSize(400, 1)
	r.scroll:SetScrollChild(r.page)
	r.scroll:EnableMouseWheel(true)
	r.scroll.height = 0
	r.scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	r.blank = Widgets.Text(r.page, "Body", "text-3", "LEFT")
	r.blank:SetPoint("TOPLEFT", r.page, "TOPLEFT", 0, 0)
	r.blank:SetText(L["BK_GUIDE_BLANK"])

	local function frame(i)
		local h = r.blocks[i]
		if h then return h end
		h = CreateFrame("SimpleHTML", nil, r.page)
		h:SetFontObject("p", Theme.Font("Body"))
		h:SetFontObject("h1", Theme.Font("H1"))
		h:SetFontObject("h2", Theme.Font("H2"))
		r.blocks[i] = h
		Theme.Call(h, paintBlock)
		return h
	end

	function r:Place()
		local width, y = self.width or 400, 0
		for i = 1, self.shown do
			local h = self.blocks[i]
			local block = h.block
			local indent = block.level and (block.level - 1) * INDENT + 6 or 0
			if i > 1 then y = y + KINDS[block.kind].above end
			local height = h.GetContentHeight and h:GetContentHeight()
			if type(height) ~= "number" or height <= 0 then height = estimate(block, width - indent) end
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", self.page, "TOPLEFT", indent, -y)
			h:SetSize(width - indent, height)
			y = y + height
		end
		self.scroll.height = y + (self.shown == 0 and 28 or 8)
		self.page:SetSize(width, max(1, self.scroll.height))
		if self.scroll.UpdateScrollChildRect then self.scroll:UpdateScrollChildRect() end
	end

	function r:Show(body, width, key)
		self.width = max(80, width or 400)
		local same = self.key == key
		self.key = key
		local blocks = ns.HandbookText.Blocks(ns.HandbookText.Clean(body or ""))
		for i, block in ipairs(blocks) do
			local h = frame(i)
			h.block = block
			paintBlock(h)
			h:Show()
		end
		for i = #blocks + 1, #self.blocks do
			self.blocks[i].block = nil
			self.blocks[i]:Hide()
		end
		self.shown = #blocks
		self.blank:SetShown(#blocks == 0)
		if not same then self.scroll:SetVerticalScroll(0) end
		self:Place()
		-- the game knows the height of a new text only once it has laid it out
		C().After(0, function() if self.key == key then self:Place() end end)
		return #blocks
	end
	return r
end
View.NewReader = newReader

---------------------------------------------------------------------------------------------------------------------
-- What the page shows
---------------------------------------------------------------------------------------------------------------------
local function filter()
	local p = BS():Pick()
	return { cls = p.cls, spec = p.all and BK().ALL_SPECS or p.spec, ctx = p.ctx }
end

-- The guides the chips choose, sorted by order and title.
function View.List() return BK():Guides(filter()) end

-- The guide shown: the one chosen while it is in the list, else the first.
function View.Current(list)
	list = list or View.List()
	for _, rec in ipairs(list) do if rec.id == View.selected then return rec end end
	return list[1]
end

function View:Choose(id)
	self.selected = id
	self.removeArmed = nil
	self:Refresh()
	return self.current ~= nil and self.current.id == id
end

-- Asks an officer for the guides this client lacks (the page was opened). The state: "asking", "nobody" or nil.
function View:Fetch(force)
	local sync = ns.Sync
	if not (sync and sync.RequestGuides) then return nil end
	local what = sync:RequestGuides(BS():Pick().cls, force)
	if what == "sent" then
		self.fetch = "asking"
		local token = {}
		self.fetchToken = token
		C().After(View.FETCH_WAIT, function()
			if self.fetchToken == token and self.fetch == "asking" then
				self.fetch = nil
				self:Refresh()
			end
		end)
	elseif what == "nobody" then
		self.fetch = "nobody"
	elseif what ~= "recent" then
		self.fetch = nil
	end
	return what
end

function View:OpenNew() return Ed:Open(nil) end
function View:OpenEdit() return self.current and Ed:Open(self.current.id) or nil end

-- Remove (officers): the first click asks, the second removes.
function View:Remove()
	local rec = self.current
	if not (rec and writer()) then return false, "authority" end
	if not self.removeArmed then
		self.removeArmed = rec.id
		self:Refresh()
		return false, "confirm"
	end
	self.removeArmed = nil
	local out, why = BK():RemoveGuide(rec.id, rec.rev)
	if not out then
		self.error = Ed.ErrorText(why)
		self:Refresh()
		return false, why
	end
	self.error = nil
	self:Refresh()
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function listRow(f, i)
	local b = f.rows[i]
	if b then return b end
	b = CreateFrame("Button", nil, f.list.page)
	b:SetHeight(View.ROW)
	b.selected = Widgets.Selection(b)
	Widgets.RowHover(b)
	b.label = Widgets.Text(b, "Body", "text-1", "LEFT")
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -8)
	b.label:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, -8)
	b.label:SetWordWrap(false)
	b.sub = Widgets.Text(b, "body-small", "text-2", "LEFT")
	b.sub:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -28)
	b.sub:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, -28)
	b.sub:SetWordWrap(false)
	b:SetScript("OnClick", function(self) if self.id then View:Choose(self.id) end end)
	f.rows[i] = b
	return b
end

function View.build(f)
	View.frame = f
	f.chrome = BS().Chrome(f, { allSpecs = true })
	f.listCard = Widgets.Card(f, {})
	f.new = Widgets.Button(f.listCard, { text = L["BK_GUIDE_NEW"], style = "tonal", dense = true, icon = "plus",
		onClick = function() View:OpenNew() end })
	f.list = CreateFrame("ScrollFrame", nil, f.listCard)
	f.list.page = CreateFrame("Frame", nil, f.list)
	f.list.page:SetSize(200, 1)
	f.list:SetScrollChild(f.list.page)
	f.list:EnableMouseWheel(true)
	f.list.height = 0
	f.list:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, self.height - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	f.rows = {}
	f.over = Widgets.Text(f.listCard, "body-small", "warn", "LEFT")
	f.over:SetWordWrap(true)
	f.fetchLine = Widgets.Text(f.listCard, "body-small", "text-2", "LEFT")
	f.fetchLine:SetWordWrap(true)
	f.card = Widgets.Card(f, {})
	local card = f.card
	f.title = Widgets.Text(card, "title-large", "text-1", "LEFT")
	f.title:SetWordWrap(false)
	f.subtitle = Widgets.Text(card, "body-small", "text-2", "LEFT")
	f.subtitle:SetWordWrap(false)
	f.edit = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_EDIT"), text = L["BUILDS_EDIT"], style = "outlined",
		dense = true, onClick = function() View:OpenEdit() end })
	f.remove = Widgets.Button(card, { text = L["BUILDS_REMOVE"], style = "outlined", dense = true,
		onClick = function() View:Remove() end })
	f.status = Widgets.Text(card, "body-small", "warn", "LEFT")
	f.status:SetWordWrap(true)
	f.reader = newReader(card)
	f.emptyIcon = Widgets.Icon(card, "school", 32, "text-3", "ARTWORK")
	f.empty = Widgets.Text(card, "Body", "text-2", "CENTER")
	f.empty:SetWordWrap(true)
	f.refresh = function() View.refresh(f) end
	f:SetScript("OnSizeChanged", function() if f:IsVisible() then View.refresh(f) end end)
end

function View:Refresh()
	local f = self.frame
	if f and f:IsVisible() then View.refresh(f) end
end

local function drawList(f, list, current, width)
	local y = 0
	for i, rec in ipairs(list) do
		local b = listRow(f, i)
		b.id = rec.id
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f.list.page, "TOPLEFT", 0, -y)
		b:SetWidth(width)
		b.label:SetText(escape(rec.title))
		b.sub:SetText(View.SpecName(rec.spec) .. " · " .. View.ContextName(rec.ctx))
		local on = current ~= nil and rec.id == current.id
		b.selected:SetShown(on)
		Theme.Text(b.label, on and "on-secondary-container" or "text-1")
		Theme.Text(b.sub, on and "on-secondary-container" or "text-2")
		b:Show()
		y = y + View.ROW
	end
	for i = #list + 1, #f.rows do f.rows[i]:Hide() end
	f.list.height = y
	f.list.page:SetSize(width, max(1, y))
	if f.list.UpdateScrollChildRect then f.list:UpdateScrollChildRect() end
	View.rowsShown = #list
end

function View.refresh(f)
	if not BS().On() then return end
	local x, y, width, height = f.chrome:Layout()
	local p = BS():Pick()
	local list = View.List()
	local current = View.Current(list)
	View.list, View.current = list, current
	if View.removeArmed and not (current and current.id == View.removeArmed) then View.removeArmed = nil end
	local pad, w = View.PAD, writer()
	local stacked = width < View.STACK_WIDTH
	View.stacked = stacked
	local listW = stacked and width or min(View.LIST_WIDTH, floor(width * 0.4))
	local listH = stacked and View.STACK_LIST or height
	f.listCard:ClearAllPoints()
	f.listCard:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	f.listCard:SetSize(listW, listH)
	f.card:ClearAllPoints()
	if stacked then
		f.card:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(y + listH + 12))
		f.card:SetSize(width, max(120, height - listH - 12))
	else
		f.card:SetPoint("TOPLEFT", f, "TOPLEFT", x + listW + 12, -y)
		f.card:SetSize(width - listW - 12, height)
	end

	-- the list
	local top = 8
	f.new:SetShown(w)
	if w then
		f.new:ClearAllPoints()
		f.new:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 8, -8)
		top = 8 + (f.new:GetHeight() or 32) + 8
	end
	local over = w and BK():GuidesOver() or 0
	f.over:SetShown(over > 0)
	local bottom = 8
	-- the answer of the officer asked: said in words, the copy held stays shown meanwhile
	local fetchText = View.fetch == "asking" and L["BK_GUIDE_ASKING"] or (View.fetch == "nobody" and L["BK_GUIDE_NOBODY"])
		or nil
	f.fetchLine:SetShown(fetchText ~= nil)
	if fetchText then
		f.fetchLine:SetText(fetchText)
		f.fetchLine:ClearAllPoints()
		f.fetchLine:SetPoint("BOTTOMLEFT", f.listCard, "BOTTOMLEFT", 12, 8)
		f.fetchLine:SetWidth(listW - 24)
		bottom = 8 + max(16, f.fetchLine:GetStringHeight() or 0) + 8
	end
	if over > 0 then
		f.over:SetText(L["BK_GUIDE_OVER"]:format(over))
		f.over:ClearAllPoints()
		f.over:SetPoint("BOTTOMLEFT", f.listCard, "BOTTOMLEFT", 12, bottom)
		f.over:SetWidth(listW - 24)
		bottom = bottom + max(16, f.over:GetStringHeight() or 0) + 8
	end
	f.list:ClearAllPoints()
	f.list:SetPoint("TOPLEFT", f.listCard, "TOPLEFT", 0, -top)
	f.list:SetPoint("BOTTOMRIGHT", f.listCard, "BOTTOMRIGHT", 0, bottom)
	drawList(f, list, current, listW)

	-- the reader
	local card, inner = f.card, (f.card:GetWidth() or 400) - 2 * pad
	local empty = current == nil
	f.emptyIcon:SetShown(empty)
	f.empty:SetShown(empty)
	for _, x_ in ipairs({ f.title, f.subtitle, f.reader.scroll }) do x_:SetShown(not empty) end
	f.edit:SetShown(w and not empty)
	f.remove:SetShown(w and not empty)
	local message = View.error or (View.removeArmed and L["BK_GUIDE_REMOVE_ASK"]) or nil
	f.status:SetShown(message ~= nil and not empty)
	if empty then
		f.emptyIcon:ClearAllPoints()
		f.emptyIcon:SetPoint("TOP", card, "TOP", 0, -pad - 40)
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
		f.empty:SetWidth(max(160, inner - 32))
		f.empty:SetText(L["BK_GUIDE_EMPTY"])
		View.drawn = (View.drawn or 0) + 1
		return
	end
	local right = -pad
	for _, b in ipairs({ f.remove, f.edit }) do
		if b:IsShown() then
			b:ClearAllPoints()
			b:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, -pad)
			right = right - (b:GetWidth() or 0) - 8
		end
	end
	f.remove:SetLabel(L[View.removeArmed and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	local titleRoom = max(80, inner + right + pad - 8)
	f.title:ClearAllPoints()
	f.title:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -pad)
	f.title:SetWidth(titleRoom)
	f.title:SetText(escape(current.title))
	f.subtitle:ClearAllPoints()
	f.subtitle:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.subtitle:SetWidth(titleRoom)
	f.subtitle:SetText(L["BK_SUBTITLE"]:format(View.SpecName(current.spec), View.ContextName(current.ctx),
		nameOf(current.author), ns.Dates.Day(current.time)))
	local textTop = View.HEADER
	if message then
		say(f.status, message, View.error and "err" or "warn")
		f.status:ClearAllPoints()
		f.status:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -textTop)
		f.status:SetWidth(inner)
		textTop = textTop + max(16, f.status:GetStringHeight() or 0) + 8
	end
	f.reader.scroll:ClearAllPoints()
	f.reader.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -textTop)
	f.reader.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, pad)
	View.blocks = f.reader:Show(current.body, inner, concat({ current.id, current.rev, current.time, floor(inner) }, ":"))
	View.drawn = (View.drawn or 0) + 1
	View.shownClass = p.cls
end

---------------------------------------------------------------------------------------------------------------------
-- The editor (officers)
---------------------------------------------------------------------------------------------------------------------
Ed.WIDTH, Ed.HEIGHT = 720, 740
Ed.PAD = 24
Ed.FOOT = 128             -- the counts, the status and the buttons

local ERRORS = { off = "BUILDS_ERR_OFF", guild = "BK_ERR_GUILD", demo = "BK_ERR_DEMO", authority = "BK_ERR_GUIDE_AUTHORITY",
	rate = "BK_ERR_RATE", class = "BK_ERR_CHOICE", spec = "BK_ERR_CHOICE", context = "BK_ERR_CHOICE",
	title_empty = "BK_ERR_GUIDE_TITLE_EMPTY", title = "BK_ERR_TITLE", body = "BK_ERR_GUIDE_BODY",
	address = "BK_ERR_GUIDE_ADDRESS", limit = "BK_ERR_GUIDE_LIMIT", total = "BK_ERR_GUIDE_TOTAL",
	order = "BK_ERR_GUIDE_ORDER", locked = "BK_ERR_CHOICE", size = "BK_ERR_GUIDE_BODY", missing = "BK_ERR_GUIDE_MISSING" }
function Ed.ErrorText(why) return L[ERRORS[why] or "BK_ERR_GUIDE_MISSING"] end

local function texts(d)
	local T = ns.HandbookText
	return T.Clean(d.titleBox:GetText() or "", true), T.Clean(d.edit:GetText() or "")
end

local function snapshot(d)
	local title, body = texts(d)
	return concat({ title, body, tostring(d.spec), tostring(d.ctx), tostring(d.orderBox:GetText() or "") }, "\1")
end

function Ed:Check()
	local d = self.dialog
	if not d then return nil end
	local title, body = texts(d)
	local check = BK():CheckGuide(d.id, { cls = d.cls, title = title, body = body })
	local n = tonumber(d.orderBox:GetText() or "")
	if not check.reason and not (n and n == floor(n) and n >= 1 and n <= BK().ORDER_MAX) then check.reason = "order" end
	return check
end

local function paint(d)
	local check = Ed:Check()
	local armed = d.armed
	local B = BK()
	say(d.count, L["BK_GUIDE_COUNT"]:format(group(check.body), group(B.GUIDE_BODY_MAX)),
		check.body > B.GUIDE_BODY_MAX and "err" or "text-3")
	say(d.total, L["BK_GUIDE_COUNT_ALL"]:format(group(check.total), group(B.GUIDES_TOTAL)),
		check.total > B.GUIDES_TOTAL and "err" or "text-3")
	d.ok:SetLabel(L[armed == "changed" and "BUILDS_SAVE_OVER" or "BUILDS_SAVE"])
	d.cancel:SetLabel(L[armed == "cancel" and "BUILDS_CONFIRM" or "BUILDS_CANCEL"])
	d.remove:SetLabel(L[armed == "remove" and "BUILDS_CONFIRM" or "BUILDS_REMOVE"])
	d.toggle:SetLabel(L[d.preview and "HANDBOOK_WRITE" or "HANDBOOK_PREVIEW"])
	-- the reason Save is off is written, never only shown by the disabled button
	d.ok:SetEnabled(check.reason == nil)
	d.reason = check.reason
	if d.message then say(d.status, d.message, d.messageToken)
	elseif check.reason then say(d.status, Ed.ErrorText(check.reason), check.reason == "title_empty" and "text-2" or "err")
	else say(d.status, L["BK_GUIDE_EDIT_HINT"], "text-3") end
	d.field:SetShown(not d.preview)
	d.syntax:SetShown(not d.preview)
	d.reader.scroll:SetShown(d.preview)
	if d.preview then
		local _, body = texts(d)
		d.reader:Show(body, Ed.WIDTH - 2 * Ed.PAD, "preview:" .. #body)
	end
end

local function disarm(d) d.armed, d.message = nil, nil end

local function typed(d)
	if d.loading then return end
	if d.armed ~= "changed" then disarm(d) end
	paint(d)
end

local function specChoices(cls)
	local out = { { id = BK().ALL_SPECS, text = L["BK_ALL_SPECS"] } }
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do out[#out + 1] = { id = row.spec, text = ns.Specs.Name(row.spec) } end
	return out
end

local function contextChoices()
	local out = {}
	for _, ctx in ipairs(BK().GUIDE_CONTEXTS) do out[#out + 1] = { id = ctx, text = View.ContextName(ctx) } end
	return out
end

local function label(card, text, x, y)
	local fs = Widgets.Text(card, "Small", "text-2", "LEFT")
	fs:SetPoint("TOPLEFT", card, "TOPLEFT", x, y)
	fs:SetText(text)
	return fs
end

local function build()
	local d = Widgets.Dialog(UIParent, "AzerothAccordGuideEditor", { width = Ed.WIDTH, height = Ed.HEIGHT })
	local card, pad = d.card, Ed.PAD
	local full = Ed.WIDTH - 2 * pad
	d:SetTitle("")
	d.choice = Widgets.Text(card, "Body", "text-2", "RIGHT")
	d.choice:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -pad - 6)
	label(card, L["BUILDS_FIELD_TITLE"], pad, -64)
	d.titleBox = Widgets.EditBox(card, { width = full, dense = true, placeholder = L["BK_GUIDE_TITLE_HINT"],
		onChange = function() typed(d) end })
	d.titleBox:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -82)
	label(card, L["BUILDS_FIELD_SPEC"], pad, -124)
	d.specSel = Widgets.Select(card, { width = 220, onSelect = function(spec)
		if not d.loading then Ed:SetSpec(spec) end
	end })
	d.specSel:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -142)
	label(card, L["BK_FIELD_CONTENT"], pad + 236, -124)
	d.ctxSel = Widgets.Select(card, { width = 220, choices = contextChoices(), onSelect = function(ctx)
		if not d.loading then Ed:SetContext(ctx) end
	end })
	d.ctxSel:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 236, -142)
	label(card, L["BK_GUIDE_ORDER"], pad + 472, -124)
	d.orderBox = Widgets.EditBox(card, { width = 96, dense = true, maxLetters = 2, placeholder = "1-99",
		onChange = function() typed(d) end })
	d.orderBox:SetPoint("TOPLEFT", card, "TOPLEFT", pad + 472, -144)
	d.syntax = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.syntax:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -186)
	d.syntax:SetWidth(full)
	d.syntax:SetText(L["BK_GUIDE_SYNTAX"])
	-- the text: a box of several lines that scrolls with the wheel and follows the cursor; no SetMaxBytes, so a longer
	-- pasted text is shown whole and cannot be saved, never cut in silence (as the handbook)
	d.field = Widgets.TextArea(card)
	d.field:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -206)
	d.field:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT)
	local scroll = CreateFrame("ScrollFrame", nil, d.field)
	scroll:SetPoint("TOPLEFT", d.field, "TOPLEFT", 10, -8)
	scroll:SetPoint("BOTTOMRIGHT", d.field, "BOTTOMRIGHT", -10, 8)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * View.WHEEL_STEP)))
	end)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	if Theme.fontObjects and Theme.fontObjects.Body then edit:SetFontObject(Theme.fontObjects.Body) end
	Theme.Text(edit, "text-1")
	edit:SetWidth(full - 20)
	scroll:SetScrollChild(edit)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	edit:SetScript("OnTextChanged", function() typed(d) end)
	edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
		local top, height = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
		local line = -(y or 0)
		if line < top then scroll:SetVerticalScroll(line)
		elseif height > 0 and line + (h or 0) > top + height then scroll:SetVerticalScroll(line + (h or 0) - height) end
	end)
	d.field:Track(edit)
	d.field:EnableMouse(true)
	d.field:SetScript("OnMouseDown", function() edit:SetFocus() end)
	d.edit = edit
	d.reader = newReader(card)
	d.reader.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -186)
	d.reader.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT)
	d.reader.scroll:Hide()
	d.count = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.count:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, Ed.FOOT - 22)
	d.total = Widgets.Text(card, "Small", "text-3", "RIGHT")
	d.total:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -pad, Ed.FOOT - 22)
	d.status = Widgets.Text(card, "Small", "text-3", "LEFT")
	d.status:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, 72)
	d.status:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
	d.status:SetWordWrap(true)
	d.ok = Widgets.Button(card, { icon = ns.Assets.ActionIcon("BUILDS_SAVE"), text = L["BUILDS_SAVE"], style = "filled",
		onClick = function() Ed:Save() end })
	d.cancel = Widgets.Button(card, { text = L["BUILDS_CANCEL"], style = "outlined", onClick = function() Ed:Cancel() end })
	d.toggle = Widgets.Button(card, { text = L["HANDBOOK_PREVIEW"], style = "tonal", onClick = function() Ed:TogglePreview() end })
	d.toggle:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", pad, pad)
	d.remove = Widgets.Button(card, { text = L["BUILDS_REMOVE"], style = "outlined", onClick = function() Ed:Remove() end })
	d.remove:SetPoint("LEFT", d.toggle, "RIGHT", 8, 0)
	d:SetActions({ d.cancel, d.ok })
	Widgets.FormKeys({ d.titleBox, d.orderBox, d.edit }, d.ok)
	return d
end

-- Opens the editor: on the guide `id`, or a new guide of the page's class, spec and content.
function Ed:Open(id)
	local M = BK()
	if not (M and M.Enabled() and officer()) then return nil end
	if C().InCombat() then
		if ns.addon then ns.addon:Print(L["BK_GUIDE_COMBAT"]) end
		return nil
	end
	local rec = id and M:Guide(id) or nil
	if id and not rec then return nil end
	if not self.dialog then self.dialog = build() end
	local d = self.dialog
	local p = BS():Pick()
	d.loading = true
	disarm(d)
	d.preview = nil
	d.id = rec and rec.id or nil
	d.baseRev = rec and rec.rev or nil
	d.cls = rec and rec.cls or p.cls
	d.spec = rec and rec.spec or (p.all and M.ALL_SPECS or p.spec)
	d.ctx = rec and rec.ctx or ((p.ctx == "dungeon") and "raid" or p.ctx)
	d.title:SetText(L[rec and "BK_GUIDE_EDIT_TITLE" or "BK_GUIDE_NEW_TITLE"])
	d.choice:SetText(BS().ClassName(d.cls))
	d.specSel:SetChoices(specChoices(d.cls))
	d.specSel:Select(d.spec, true)
	d.ctxSel:Select(d.ctx, true)
	-- the content of a saved guide never changes (BKT-11)
	d.ctxSel:SetEnabled(rec == nil)
	d.titleBox:SetText(rec and rec.title or "")
	d.orderBox:SetText(tostring(rec and rec.order or 50))
	d.edit:SetText(rec and rec.body or "")
	d.edit:SetCursorPosition(0)
	d.remove:SetShown(rec ~= nil)
	d.loading = nil
	d.initial = snapshot(d)
	paint(d)
	d:Open()
	return d
end

function Ed:SetTitle(text)
	local d = self.dialog
	if not d then return false end
	d.titleBox:SetText(text or "")
	typed(d)
	return true
end

function Ed:SetBody(text)
	local d = self.dialog
	if not d then return false end
	d.edit:SetText(text or "")
	typed(d)
	return true
end

function Ed:SetOrder(n)
	local d = self.dialog
	if not d then return false end
	d.orderBox:SetText(tostring(n or ""))
	typed(d)
	return true
end

function Ed:SetSpec(spec)
	local d = self.dialog
	if not d then return false end
	for _, c in ipairs(specChoices(d.cls)) do
		if c.id == spec then
			d.spec = spec
			if d.specSel:Selected() ~= spec then d.specSel:Select(spec, true) end
			typed(d)
			return true
		end
	end
	return false
end

function Ed:SetContext(ctx)
	local d = self.dialog
	if not (d and d.id == nil) then return false end
	for _, c in ipairs(BK().GUIDE_CONTEXTS) do
		if c == ctx then
			d.ctx = ctx
			if d.ctxSel:Selected() ~= ctx then d.ctxSel:Select(ctx, true) end
			typed(d)
			return true
		end
	end
	return false
end

function Ed:TogglePreview()
	local d = self.dialog
	if not d then return false end
	d.preview = not d.preview
	if d.preview then d.edit:ClearFocus() d.titleBox:ClearFocus() end
	paint(d)
	return d.preview
end

function Ed:Save()
	local d = self.dialog
	if not d then return false, "off" end
	local check = self:Check()
	if check.reason then
		paint(d)
		return false, check.reason
	end
	local title, body = texts(d)
	local base = d.baseRev
	if d.armed == "changed" then base = false end   -- Save over it: the officer keeps theirs (BKT-13)
	local rec, why, author = BK():SaveGuide(d.id, { cls = d.cls, spec = d.spec, ctx = d.ctx, title = title, body = body,
		order = tonumber(d.orderBox:GetText()) }, base)
	if not rec then
		if why == "changed" then
			d.armed, d.message, d.messageToken = "changed", L["BK_GUIDE_CHANGED_BY"]:format(nameOf(author)), "warn"
		else
			d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		end
		paint(d)
		return false, why
	end
	d:Close()
	-- the page shows the guide saved
	View.selected = rec.id
	local p = BS():Pick()
	if p.cls ~= rec.cls then BS():SetClass(rec.cls) end
	View:Refresh()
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
	if not (d and d.id) then return false, "missing" end
	if d.armed ~= "remove" then
		d.armed, d.message, d.messageToken = "remove", L["BK_GUIDE_REMOVE_ASK"], "warn"
		paint(d)
		return false, "confirm"
	end
	local rec, why = BK():RemoveGuide(d.id, d.baseRev)
	if not rec then
		d.armed, d.message, d.messageToken = nil, Ed.ErrorText(why), "err"
		paint(d)
		return false, why
	end
	d:Close()
	View:Refresh()
	return rec
end

if ns.Shell then
	ns.Shell:RegisterView("guides", { label = L["VIEW_BK_GUIDES"], order = 57.5, dest = "build", search = true,
		onSearch = function(text) BS().OnSearch(text) end,
		sections = function() local b = BS() if b then return b.Sections() end end,
		showSection = function(id) local b = BS() if b then return b:SetClass(id) end end,
		visible = function() return BS() ~= nil and BS().On() end,
		build = function(f)
			View.build(f)
			f:SetScript("OnShow", function()
				View:Fetch()
				View.refresh(f)
			end)
			View:Fetch()
			View.refresh(f)
		end })
end

if ns.addon then
	ns.addon.GuidesView, ns.addon.GuideEditor = View, Ed
	if ns.Bus then
		local function redraw() View:Refresh() end
		ns.Bus:On("BUILDKIT_CHANGED", redraw)
		ns.Bus:On("SYNC_RECEIVED", function(set)
			if set == "buildkit" and View.fetch == "asking" then View.fetch = nil end
			redraw()
		end)
		ns.Bus:On("BUILDS_PICK_CHANGED", function()
			View.removeArmed, View.error = nil, nil
			if View.frame and View.frame:IsVisible() then View:Fetch() end
			redraw()
		end)
		ns.Bus:On("ROLE_CHANGED", function()
			if Ed.dialog and not officer() then Ed.dialog:Close() end
			redraw()
		end)
		ns.Bus:On("GUILD_CHANGED", function()
			if Ed.dialog then Ed.dialog:Close() end
			View.selected, View.fetch, View.fetchToken = nil, nil, nil
			redraw()
		end)
	end
end
