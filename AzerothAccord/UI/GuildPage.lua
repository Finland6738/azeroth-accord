-- GuildPage: a guild's public page, Azeroth Guild Finder's guild page in Accord's colours (M20.7; SPEC-25 §9.2, §11;
-- DIS-06; owner, 2026-12-02). Lua 5.1.
-- Ported from Guild Finder (UI/GuildPage.lua, its mockup 02-guild-page), same owner, GPL-3.0 (ADR 0018): the same two
-- pages, the same pieces in the same places, the same glossy buttons and the metal shield; only the colours change, and
-- they are Accord's theme tokens (parchment -> surfaces, the red primary -> the accent, the gold card -> raised with an
-- accent ring, the tags -> neon / ok / accent tints, the days "on" -> accent). The banner pictures keep Guild Finder's
-- colours (Data/Banners.lua). What it shows is Accord's (DiscoverModel, GuildPageModel): no Whisper, no member's name, no
-- "How applying works"; the Discord link in a read-only field to copy from (the game opens no page).
--
--   Left page   the emblem (150, Guild Finder's frame), the name, the subtitle, the tags (languages, faction, commitment),
--               the Apply slot (page.applySlot: empty until M22.2), Contact (the Discord field, only when the part is on),
--               "Listed since · Updated" at the bottom.
--   Right page  the banner, the "Looking for" card over it (58 points), then About and Activity at the left, Members and
--               Requirements at the right (one column when the page is narrow). Both pages scroll with the wheel.
--
--   GuildPage.Create(parent) -> page
--   page:Draw({ notes = { line... }, view = GuildPageModel.View | nil })   notes: the state of the page (DiscoverView);
--     without a view only the notes show. page.shown = { section id -> true }, page.copyBox (the Discord field, .url),
--     page.view, page.buttons (every button of the page: none whispers), page.applySlot.
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.GuildPage, ns.modules = Page, ns.modules or {}
ns.modules.GuildPage = Page

local L, Widgets, Theme, Assets = ns.L, ns.Widgets, ns.Theme, ns.Assets
local type, ipairs, pairs, tostring, floor, max, min = type, ipairs, pairs, tostring, math.floor, math.max, math.min

Page.EMBLEM = 150
Page.BANNER_H = 150
Page.OVERLAP = 58          -- the "Looking for" card over the banner
Page.LOOK_X = 18
Page.GAP = 14
Page.PAD = 20
Page.CARD_TOP, Page.CARD_BOTTOM, Page.CARD_PAD = 42, 14, 16
Page.WHEEL = 48
Page.TWO_COLUMNS = 520     -- the right page at least this wide shows two columns
Page.NOTE_ICON = 16
Page.COPY_HEIGHT = 36
Page.FADE_STEPS = 8        -- the banner's fade to the page (mockup: transparent at 45 %, the page's colour at the bottom)
-- the section icons: the editor's (ProfileEditorModel.ICONS: raids, numbers too) and Members
Page.ICONS = { members = "group" }
Page.BAR_H = 72            -- the tallest bar of the Members histogram (#397)
Page.BAR_ICON = 22         -- the class icon under each bar
Page.SPEC_ICON = 22        -- a wanted spec in the "Looking for" card (#395)
-- the colour of a role around its spec icons (#395): the roles' usual blue, green and red, as theme tokens
Page.ROLE_TOKEN = { tank = "graph-6", healer = "graph-4", damage = "graph-1" }

local function PM() return ns.ProfileEditorModel end
local function icon(key) return Page.ICONS[key] or PM().ICONS[key] end

-- Guild Finder's tag kinds in Accord's tokens: the fill at 16 % and the text.
Page.TAGS = {
	lang = { fill = "neon", ink = "text-1" },
	horde = { fill = "err", ink = "err" },
	alliance = { fill = "secondary-container", ink = "on-secondary-container", alpha = 1 },
	pace = { fill = "accent", ink = "accent-text" },
	pace1 = { fill = "graph-4", ink = "graph-4" },   -- Casual, Softcore, Hardcore: a tint each (#397)
	pace2 = { fill = "graph-2", ink = "graph-2" },
	pace3 = { fill = "graph-1", ink = "graph-1" },
	ok = { fill = "ok", ink = "ok", alpha = 0.14 },
	warn = { fill = "warn", ink = "warn", alpha = 0.14 },   -- the recruitment badges (#395): open, some classes, closed
	err = { fill = "err", ink = "err", alpha = 0.14 },
	closed = { fill = "text-3", ink = "text-2" },
}

---------------------------------------------------------------------------------------------------------------------
-- Small pieces
---------------------------------------------------------------------------------------------------------------------
local function textHeight(fs, fallback)
	local h = fs:GetStringHeight()
	h = (type(h) == "number" and h > 0) and h or (fallback or 14)
	return floor(h + 0.5)
end

local function textWidth(fs)
	local w = fs:GetStringWidth()
	return (type(w) == "number" and w > 0) and floor(w + 0.5) or 0
end

local function wrapped(fs, text, width)
	fs:SetWidth(width)
	fs:SetWordWrap(true)
	fs:SetText(text or "")
	if not text or text == "" then return 0 end
	return textHeight(fs)
end

local function scroller(page, parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local body = CreateFrame("Frame", nil, scroll)
	body:SetSize(200, 1)
	scroll:SetScrollChild(body)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, (body.height or 0) - (self:GetHeight() or 0))
		self:SetVerticalScroll(min(range, max(0, (self:GetVerticalScroll() or 0) - delta * Page.WHEEL)))
	end)
	scroll.body = body
	return scroll, body
end

local function setBodyHeight(scroll, h)
	local body = scroll.body
	body.height = h
	body:SetHeight(max(1, h))
	local range = max(0, h - (scroll:GetHeight() or 0))
	if (scroll:GetVerticalScroll() or 0) > range then scroll:SetVerticalScroll(range) end
end

-- A tag: 22 high, the kind's tint behind the capital text, an optional icon before it.
local function newTag(parent)
	local t = CreateFrame("Frame", nil, parent)
	t:SetHeight(22)
	t.fill = Theme.Slice(t, "rr_fill_4", "neon", "BACKGROUND", 0.16)
	t.fill:SetAllPoints(t)
	t.icon = Widgets.Icon(t, nil, 14, "text-1")
	t.icon:SetPoint("LEFT", t, "LEFT", 6, 0)
	t.text = Widgets.Text(t, "Eyebrow", "text-1", "LEFT")
	t:EnableMouse(true)
	Widgets.Tooltip.Attach(t, function(self) return self.tip end)
	function t:Set(spec)
		local k = Page.TAGS[spec.kind] or Page.TAGS.lang
		Theme.Tint(self.fill, k.fill, k.alpha or 0.16)
		Theme.Text(self.text, k.ink)
		self.text:SetText(spec.text or "")
		self.text:ClearAllPoints()
		local lead = 8
		if spec.icon then
			Assets.SetIcon(self.icon, spec.icon, true)
			Theme.Tint(self.icon, k.ink)
			self.icon:Show()
			lead = 24
		else
			self.icon:Hide()
		end
		self.text:SetPoint("LEFT", self, "LEFT", lead, 0)
		self.tip = spec.tip and { spec.text, spec.tip } or nil
		self:SetWidth(lead + textWidth(self.text) + 8)
		self:Show()
		return self:GetWidth()
	end
	return t
end

local function pooled(pool, n, make)
	for i = 1, n do pool[i] = pool[i] or make(i) end
	for i = n + 1, #pool do pool[i]:Hide() end
	return pool
end

-- A card of the right page: Guild Finder's W.Card in Accord's surfaces; the title with its icon, the body below.
local function newCard(parent, titleKey, iconName, kind)
	local c = CreateFrame("Frame", nil, parent)
	if kind == "look" then
		-- the gold card: raised, an accent ring of two points, a shadow
		c.parts = Theme.Panel(c, { radius = 16, fill = "raised", border = false, shadow = true })
		c.ring = Theme.Slice(c, "rr_ring2_16", "accent", "BORDER")
		c.ring:SetAllPoints(c)
	else
		c.parts = Theme.Panel(c, { radius = 12, fill = "surface-2", border = "border-subtle", highlight = true })
	end
	c.icon = Widgets.Icon(c, iconName, 20, kind == "look" and "accent" or "neon")
	c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", Page.CARD_PAD, -14)
	c.title = Widgets.Text(c, "H2", "text-1", "LEFT")
	c.title:SetPoint("LEFT", c.icon, "RIGHT", 8, 0)
	c.title:SetText(L[titleKey])
	c.body = CreateFrame("Frame", nil, c)
	c.body:SetPoint("TOPLEFT", c, "TOPLEFT", Page.CARD_PAD, -Page.CARD_TOP)
	c.body:SetPoint("TOPRIGHT", c, "TOPRIGHT", -Page.CARD_PAD, -Page.CARD_TOP)
	c.body:SetHeight(1)
	function c:Size(width, bodyH)
		self:SetWidth(width)
		self.body:SetHeight(max(1, bodyH))
		self:SetHeight(Page.CARD_TOP + bodyH + Page.CARD_BOTTOM)
		return self:GetHeight()
	end
	return c
end

local function classRGB(file)
	local c = type(RAID_CLASS_COLORS) == "table" and file and RAID_CLASS_COLORS[file] or nil
	if c then return c.r, c.g, c.b end
	return 0.6, 0.6, 0.6
end

---------------------------------------------------------------------------------------------------------------------
-- Notes (the state of the page)
---------------------------------------------------------------------------------------------------------------------
local function noteHolder(page, i)
	local h = page.notePool[i]
	if h then return h end
	h = CreateFrame("Frame", nil, page.notes)
	h.icon = Widgets.Icon(h, nil, Page.NOTE_ICON, "text-2")
	h.icon:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -1)
	h.fs = Widgets.Text(h, "Body", "text-1", "LEFT")
	h.fs:SetWordWrap(true)
	if h.fs.SetJustifyV then h.fs:SetJustifyV("TOP") end
	h:EnableMouse(true)
	Widgets.Tooltip.Attach(h, function(self) return self.tip end)
	page.notePool[i] = h
	return h
end

local function drawNotes(page, notes, width)
	local y, n = 0, 0
	for _, line in ipairs(notes or {}) do
		n = n + 1
		y = y + (n > 1 and (line.gap or 4) or 0)
		local h = noteHolder(page, n)
		local indent = 0
		if line.icon then
			Assets.SetIcon(h.icon, line.icon, true)
			Theme.Tint(h.icon, line.token or "text-2")
			h.icon:Show()
			indent = Page.NOTE_ICON + 6
		else
			h.icon:Hide()
		end
		h.fs:SetFontObject(Theme.Font(line.font or "Body"))
		Theme.Text(h.fs, line.icon and "text-1" or (line.token or "text-1"))
		h.fs:ClearAllPoints()
		h.fs:SetPoint("TOPLEFT", h, "TOPLEFT", indent, 0)
		h.fs:SetPoint("RIGHT", h, "RIGHT", 0, 0)
		h.fs:SetText(line.text or "")
		h.tip = line.tip
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", page.notes, "TOPLEFT", 0, -y)
		h:SetWidth(width)
		local height = max(Page.NOTE_ICON, textHeight(h.fs))
		h:SetHeight(height)
		h:Show()
		y = y + height
		page.shown[line.id or ("note" .. n)] = true
	end
	for i = n + 1, #page.notePool do page.notePool[i]:Hide() end
	return y
end

---------------------------------------------------------------------------------------------------------------------
-- Left page
---------------------------------------------------------------------------------------------------------------------
local function buildLeft(page)
	local left = CreateFrame("Frame", nil, page)
	left.fill = left:CreateTexture(nil, "BACKGROUND")
	left.fill:SetAllPoints(left)
	Theme.Fill(left.fill, "surface-1")
	left.edge = Widgets.Divider(left, "BORDER")
	left.edge:ClearAllPoints()
	left.edge:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, 0)
	left.edge:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
	left.edge:SetWidth(Theme.Px(1, left))
	page.left = left
	page.leftScroll, page.leftBody = scroller(page, left)
	page.leftScroll:SetPoint("TOPLEFT", left, "TOPLEFT", Page.PAD, -Page.PAD)
	page.leftScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -Page.PAD, Page.PAD)
	local b = page.leftBody
	page.emblem = ns.Emblem.Create(b, Page.EMBLEM, { framed = true })
	page.name = Widgets.Text(b, "TitleLarge", "text-1", "CENTER")
	page.sub = Widgets.Text(b, "Body", "text-2", "CENTER")
	page.unconfirmed = Widgets.Text(b, "Small", "warn", "CENTER")
	page.tagHolder = CreateFrame("Frame", nil, b)
	page.tags = {}
	page.applySlot = CreateFrame("Frame", nil, b)   -- M22.2 puts the Apply button here
	page.applySlot:SetHeight(1)
	page.divider = Widgets.Divider(b)
	page.contactTitle = Widgets.Text(b, "Eyebrow", "text-3", "LEFT")
	page.contactTitle:SetText(ns.Normalize.Upper(L["GPROF_PART_CONTACT"] or ""))
	page.contactIcon = Widgets.Icon(b, icon("contact"), 14, "text-3")
	page.contactIcon:SetPoint("LEFT", page.contactTitle, "RIGHT", 6, 0)
	-- the Discord link: a read-only field, selected on focus (Ctrl+C), never a button that would open anything
	page.copyBox = Widgets.EditBox(b, { width = 260, dense = true, maxLetters = 120 })
	local edit = page.copyBox.edit
	edit:HookScript("OnTextChanged", function(self, userInput)
		if userInput and self:GetText() ~= (page.copyBox.url or "") then
			self:SetText(page.copyBox.url or "")
			self:HighlightText()
		end
	end)
	edit:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
	edit:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
	Widgets.Tooltip.Attach(edit, { L["GPROF_PART_CONTACT"], L["COPY_HINT"] })
	page.copyHint = Widgets.Text(b, "Small", "text-3", "LEFT")
	page.copyHint:SetText(L["COPY_HINT"])
	page.footer = Widgets.Text(b, "Small", "text-3", "LEFT")
	page.received = Widgets.Text(b, "Small", "text-3", "LEFT")
end

local function drawLeft(page, view, width)
	local items = {}   -- { frame, h, centred }
	local function add(frame, h, centred) items[#items + 1] = { frame = frame, h = h, centred = centred } end
	page.emblem:SetEmblem(view.emb, view.name, view.logo)
	add(page.emblem, Page.EMBLEM, true)
	add(page.name, wrapped(page.name, view.name, width), true)
	add(page.sub, wrapped(page.sub, view.sub, width), true)
	add(page.unconfirmed, wrapped(page.unconfirmed, view.unconfirmed, width), true)
	page.unconfirmed:SetShown(view.unconfirmed ~= nil)
	-- the tags, in centred rows
	pooled(page.tags, #view.tags, function() return newTag(page.tagHolder) end)
	local widths = {}
	for i, spec in ipairs(view.tags) do widths[i] = page.tags[i]:Set(spec) end
	local pos, tagsH = ns.GuildPageModel.Flow(widths, width, 6, 22, 6, "center")
	for i = 1, #view.tags do
		page.tags[i]:ClearAllPoints()
		page.tags[i]:SetPoint("TOPLEFT", page.tagHolder, "TOPLEFT", pos[i].x, -pos[i].y)
	end
	page.tagHolder:SetSize(width, max(1, tagsH))
	add(page.tagHolder, tagsH)
	page.applySlot:SetWidth(width)
	add(page.applySlot, page.applySlot.used or 0)
	-- Contact: only when the answer carries the link
	local c = view.contact
	page.divider:SetShown(c ~= nil)
	page.contactTitle:SetShown(c ~= nil)
	page.contactIcon:SetShown(c ~= nil)
	page.copyBox:SetShown(c ~= nil)
	page.copyHint:SetShown(c ~= nil)
	if c then
		page.divider:SetWidth(width)
		add(page.divider, 1)
		add(page.contactTitle, 14)
		page.copyBox.url = c.link
		page.copyBox:SetText(c.link or "")
		page.copyBox:SetWidth(width)
		add(page.copyBox, Page.COPY_HEIGHT)
		add(page.copyHint, wrapped(page.copyHint, L["COPY_HINT"], width))
		page.shown.discord = true
	else
		page.copyBox.url = nil
	end
	add(page.footer, wrapped(page.footer, view.footer, width))
	add(page.received, wrapped(page.received, view.received, width))
	page.received:SetShown(view.received ~= nil)
	local heights = {}
	for i, it in ipairs(items) do heights[i] = it.h end
	local ys, total = ns.GuildPageModel.Stack(heights, 8)
	for i, it in ipairs(items) do
		it.frame:ClearAllPoints()
		if it.centred then it.frame:SetPoint("TOP", page.leftBody, "TOP", 0, -ys[i])
		else it.frame:SetPoint("TOPLEFT", page.leftBody, "TOPLEFT", 0, -ys[i]) end
		if it.h <= 0 and it.frame ~= page.applySlot then it.frame:Hide() end
	end
	page.emblem:Show()
	page.name:Show()
	page.sub:SetShown(view.sub ~= nil)
	page.footer:SetShown(view.footer ~= "")
	return total
end

---------------------------------------------------------------------------------------------------------------------
-- Right page: the banner and the "Looking for" card
---------------------------------------------------------------------------------------------------------------------
local function buildBanner(page, b)
	local banner = CreateFrame("Frame", nil, b)
	banner:SetHeight(Page.BANNER_H)
	-- the default: no picture, the page's surface (Guild Finder's parchment in Accord's colours)
	banner.fill = Theme.Slice(banner, "rr_fill_12", "surface-3", "BACKGROUND")
	banner.fill:SetAllPoints(banner)
	banner.art = banner:CreateTexture(nil, "ARTWORK")
	banner.art:SetAllPoints(banner)
	banner.art:Hide()
	banner.fade = {}
	for i = 1, Page.FADE_STEPS do
		local t = banner:CreateTexture(nil, "ARTWORK", nil, 1)
		banner.fade[i] = t
	end
	banner.ring = Theme.Slice(banner, "rr_ring_12", "border", "OVERLAY")
	banner.ring:SetAllPoints(banner)
	page.banner = banner
end

-- The picture of `index` (Data/Banners.lua), cropped as the mockup does (the height kept, aligned right): nil draws the
-- default.
local function drawBanner(page, index, width)
	local banner = page.banner
	banner:SetWidth(width)
	local e = ns.Banners and ns.Banners.Get(index) or nil
	local path = e and Assets.Banner(e.texture) or nil
	if path then
		banner.art:SetTexture(path)
		local tex = Assets.banners[e.texture]
		local shown = min(1, (width / Page.BANNER_H) > 0 and (tex.w / tex.h) / (width / Page.BANNER_H) or 1)
		-- wider than the picture: crop top and bottom; narrower: crop the left
		if shown < 1 then
			local cut = (1 - shown) / 2
			banner.art:SetTexCoord(0, 1, cut, 1 - cut)
		else
			local keep = (width / Page.BANNER_H) / (tex.w / tex.h)
			banner.art:SetTexCoord(1 - min(1, keep), 1, 0, 1)
		end
		banner.art:Show()
	else
		banner.art:Hide()
	end
	-- the fade: from 45 % of the height to the bottom, the right page's colour up to 95 %
	local top = floor(Page.BANNER_H * 0.45)
	local step = (Page.BANNER_H - top) / Page.FADE_STEPS
	for i, t in ipairs(banner.fade) do
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", banner, "TOPLEFT", 0, -floor(top + (i - 1) * step))
		t:SetPoint("TOPRIGHT", banner, "TOPRIGHT", 0, -floor(top + (i - 1) * step))
		t:SetHeight(max(1, floor(step + 1)))
		Theme.Fill(t, "bg", 0.95 * (i / Page.FADE_STEPS) ^ 1.5)
	end
	page.shown.banner = e and e.key or "default"
end

local function newLookItem(card)
	local item = CreateFrame("Frame", nil, card.body)
	item:SetHeight(56)
	item.fill = Theme.Slice(item, "rr_fill_8", "text-1", "BACKGROUND", 0.04)
	item.fill:SetAllPoints(item)
	item.ring = Theme.Slice(item, "rr_ring_8", "accent", "BORDER", 0.35)
	item.ring:SetAllPoints(item)
	item.mark = Widgets.ClassMark(item, 44)
	item.mark:SetPoint("TOPLEFT", item, "TOPLEFT", 6, -6)
	item.cls = item:CreateTexture(nil, "OVERLAY")
	item.cls:SetSize(40, 40)
	item.cls:SetPoint("CENTER", item.mark, "CENTER", 0, 0)
	item.name = Widgets.Text(item, "H2", "text-1", "LEFT")
	item.roles = {}
	return item
end

local function roleBadge(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(20, 20)
	r.bg = Theme.Slice(r, "rr_fill_8", "surface-3", "BACKGROUND")
	r.bg:SetAllPoints(r)
	r.ring = Theme.Slice(r, "rr_ring_8", "outline", "BORDER")
	r.ring:SetAllPoints(r)
	r.icon = Widgets.Icon(r, nil, 14, "text-1", "ARTWORK")
	r.icon:SetPoint("CENTER", r, "CENTER", 0, 0)
	r:EnableMouse(true)
	Widgets.Tooltip.Attach(r, function(self) return self.tip end)
	function r:Set(spec)
		Assets.SetIcon(self.icon, spec.icon, true)
		self.tip = spec.label
		self:Show()
	end
	return r
end

-- A wanted spec: its icon (the Builds destination's, BuildsShell.SpecIcon) in a ring of its role's colour (#395).
local function specBadge(parent)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(Page.SPEC_ICON, Page.SPEC_ICON)
	b.ring = Theme.Slice(b, "rr_fill_4", "graph-6", "BACKGROUND")
	b.ring:SetAllPoints(b)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
	b.tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
	b:EnableMouse(true)
	Widgets.Tooltip.Attach(b, function(self) return self.tip end)
	function b:Set(spec)
		local BS = ns.BuildsShell
		local path = BS and BS.SpecIcon and BS.SpecIcon(spec.file, spec.tree) or nil
		Theme.Tint(self.ring, Page.ROLE_TOKEN[spec.role] or "text-3")
		if path then self.tex:SetTexture(path) self.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) self.tex:Show() else self.tex:Hide() end
		self.tip = spec.tip
		self:Show()
	end
	return b
end

local function setClassArt(item, c)
	local art = (not c.any) and ns.BuildsShell and ns.BuildsShell.ClassArt and ns.BuildsShell.ClassArt(c.file) or nil
	if c.any then
		Widgets.ClearClassMark(item.mark)
		item.cls:Hide()
		return 12
	end
	Widgets.PaintClassMark(item.mark, classRGB(c.file))
	if art and art.atlas and item.cls.SetAtlas then
		item.cls:SetAtlas(art.atlas)
		item.cls:Show()
	elseif art and art.texture then
		item.cls:SetTexture(art.texture)
		item.cls:SetTexCoord(art.coords[1], art.coords[2], art.coords[3], art.coords[4])
		item.cls:Show()
	else
		item.cls:Hide()   -- the class colour's square alone
	end
	return 60
end

local function buildLook(page, b)
	local card = newCard(b, "GPED_SEC_LOOKING", icon("recruitment"), "look")
	card:SetFrameLevel(b:GetFrameLevel() + 3)
	card.status = newTag(card)
	card.you = newTag(card)
	card.items = {}
	card.none = Widgets.Text(card.body, "Body", "text-2", "LEFT")
	card.newb = Widgets.Text(card.body, "Small", "text-2", "LEFT")
	card.legend = CreateFrame("Frame", nil, card.body)
	card.legend:SetHeight(20)
	card.legendBadges, card.legendTexts = {}, {}
	page.look = card
end

local function drawLook(page, look, width)
	local card = page.look
	local bodyW = width - 2 * Page.CARD_PAD
	card:SetWidth(width)
	-- the status after the title, "they are looking for your class" at the right (below when there is no room)
	card.status:Set({ text = ns.Normalize.Upper(look.status.text or ""), kind = look.status.tone or (look.status.open and "ok" or "closed"),
		icon = look.status.icon })
	page.shown["badge_" .. tostring(look.status.key)] = true
	card.status:ClearAllPoints()
	card.status:SetPoint("LEFT", card.title, "RIGHT", 10, 0)
	local topW = Page.CARD_PAD + 28 + textWidth(card.title) + 10 + card.status:GetWidth()
	local y = 0
	if look.wantsYou then
		local w = card.you:Set({ text = look.wantsYou, kind = "ok", icon = Widgets.TONE_ICONS.ok })
		card.you:ClearAllPoints()
		if topW + 16 + w + Page.CARD_PAD <= width then
			card.you:SetPoint("TOPRIGHT", card, "TOPRIGHT", -Page.CARD_PAD, -13)
		else
			card.you:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, 0)
			y = 22 + 8
		end
		page.shown.wantsYou = true
	else
		card.you:Hide()
	end
	-- the class boxes, in rows that wrap
	pooled(card.items, #look.classes, function() return newLookItem(card) end)
	local widths = {}
	for i, c in ipairs(look.classes) do
		local item = card.items[i]
		local lead = setClassArt(item, c)
		item.name:SetText(c.name or "")
		item.name:ClearAllPoints()
		item.name:SetPoint("TOPLEFT", item, "TOPLEFT", lead, -9)
		-- the wanted specs' icons, ringed in their role's colour (#395); the role badges for "Any class"
		local specs = c.specs or {}
		item.specs = item.specs or {}
		pooled(item.specs, #specs, function() return specBadge(item) end)
		for j, sp in ipairs(specs) do
			local badge = item.specs[j]
			badge:Set(sp)
			badge:ClearAllPoints()
			badge:SetPoint("TOPLEFT", item, "TOPLEFT", lead + (j - 1) * (Page.SPEC_ICON + 4), -28)
			page.shown["spec_" .. c.id .. "_" .. sp.key] = true
		end
		local shownRoles = #specs > 0 and {} or c.roles
		pooled(item.roles, #shownRoles, function() return roleBadge(item) end)
		for j, r in ipairs(shownRoles) do
			local badge = item.roles[j]
			badge:Set(r)
			badge:ClearAllPoints()
			badge:SetPoint("TOPLEFT", item, "TOPLEFT", lead + (j - 1) * 24, -29)
		end
		local rolesW = #specs > 0 and (#specs * (Page.SPEC_ICON + 4) - 4) or (#shownRoles * 24 - 4)
		widths[i] = lead + max(textWidth(item.name), rolesW) + 12
		item:SetWidth(widths[i])
		item:Show()
	end
	local pos, itemsH = ns.GuildPageModel.Flow(widths, bodyW, 10, 56, 8)
	for i = 1, #look.classes do
		card.items[i]:ClearAllPoints()
		card.items[i]:SetPoint("TOPLEFT", card.body, "TOPLEFT", pos[i].x, -(y + pos[i].y))
	end
	card.none:SetShown(look.none)
	if look.none then
		card.none:ClearAllPoints()
		card.none:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -y)
		itemsH = wrapped(card.none, look.status.open and L["GPED_ANY_CLASS"] or look.status.text, bodyW)
	end
	y = y + itemsH
	if look.newb then
		card.newb:ClearAllPoints()
		card.newb:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -(y + 8))
		y = y + 8 + wrapped(card.newb, look.newb, bodyW)
		card.newb:Show()
	else
		card.newb:Hide()
	end
	-- the legend of the role icons
	local x = 0
	for i, r in ipairs(look.legend) do
		local badge = card.legendBadges[i] or roleBadge(card.legend)
		card.legendBadges[i] = badge
		badge:Set(r)
		badge:ClearAllPoints()
		badge:SetPoint("LEFT", card.legend, "LEFT", x, 0)
		local text = card.legendTexts[i] or Widgets.Text(card.legend, "Small", "text-2", "LEFT")
		card.legendTexts[i] = text
		text:SetText(r.label)
		text:ClearAllPoints()
		text:SetPoint("LEFT", badge, "RIGHT", 6, 0)
		text:Show()
		x = x + 20 + 6 + textWidth(text) + 14
	end
	for i = #look.legend + 1, #card.legendBadges do card.legendBadges[i]:Hide() card.legendTexts[i]:Hide() end
	card.legend:SetShown(#look.legend > 0)
	if #look.legend > 0 then
		card.legend:ClearAllPoints()
		card.legend:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -(y + 10))
		card.legend:SetWidth(bodyW)
		y = y + 10 + 20
	end
	card:Show()
	return card:Size(width, y)
end

---------------------------------------------------------------------------------------------------------------------
-- Right page: About, Activity, Members, Requirements
---------------------------------------------------------------------------------------------------------------------
local function drawAbout(page, about, width)
	local card = page.about
	card.text:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, 0)
	local h = wrapped(card.text, about.text, width - 2 * Page.CARD_PAD)
	return card:Size(width, max(h, 16))
end

local function buildActivity(page, b)
	local card = newCard(b, "GPROF_PART_ACTIVITY", icon("activity"))
	card.pace = newTag(card.body)
	card.acts = {}
	card.days = {}
	for d = 1, 7 do
		local box = CreateFrame("Frame", nil, card.body)
		box:SetSize(36, 28)
		box.fill = Theme.Slice(box, "rr_fill_4", "surface-3", "BACKGROUND")
		box.fill:SetAllPoints(box)
		box.ring = Theme.Slice(box, "rr_ring_4", "border", "BORDER")
		box.ring:SetAllPoints(box)
		box.text = Widgets.Text(box, "Eyebrow", "text-3", "CENTER")
		box.text:SetPoint("CENTER", box, "CENTER", 0, 0)
		box:EnableMouse(true)
		Widgets.Tooltip.Attach(box, function(self) return self.tip end)
		card.days[d] = box
	end
	card.time = Widgets.Text(card.body, "MonoMedium", "text-1", "LEFT")
	card.yours = Widgets.Text(card.body, "Small", "text-3", "LEFT")
	card.yours:SetText(L["GPAGE_YOUR_TIME"])
	card.utc = Widgets.Text(card.body, "MonoSmall", "text-3", "LEFT")
	page.activity = card
end

-- An activity badge (#397): the icon of the glossary and the name on a soft tint of its kind's colour, a ring of it; the
-- first (the most important) a little taller and with a stronger ring. No numbers.
local function newChip(parent)
	local c = CreateFrame("Frame", nil, parent)
	c:SetHeight(30)
	c.fill = Theme.Slice(c, "rr_fill_8", "graph-6", "BACKGROUND", 0.16)
	c.fill:SetAllPoints(c)
	c.ring = Theme.Slice(c, "rr_ring_8", "graph-6", "BORDER", 0.35)
	c.ring:SetAllPoints(c)
	c.icon = Widgets.Icon(c, nil, 18, "graph-6")
	c.icon:SetPoint("LEFT", c, "LEFT", 8, 0)
	c.text = Widgets.Text(c, "Button", "text-1", "LEFT")
	c.text:SetPoint("LEFT", c.icon, "RIGHT", 6, 0)
	c:EnableMouse(true)
	Widgets.Tooltip.Attach(c, function(self) return self.tip end)
	function c:Set(a)
		local token = a.token or "graph-6"
		Theme.Tint(self.fill, token, a.first and 0.24 or 0.16)
		Theme.Tint(self.ring, token, a.first and 0.8 or 0.35)
		if a.icon then Assets.SetIcon(self.icon, a.icon, true) self.icon:Show() else self.icon:Hide() end
		Theme.Tint(self.icon, token)
		self.text:SetFontObject(Theme.Font(a.first and "H2" or "Button"))
		self.text:SetText(a.text or "")
		self.tip = a.tip
		self:SetHeight(a.first and 34 or 30)
		local w = 8 + 18 + 6 + textWidth(self.text) + 12
		self:SetWidth(w)
		self:Show()
		return w
	end
	return c
end

local function drawActivity(page, act, width)
	local card = page.activity
	local bodyW = width - 2 * Page.CARD_PAD
	local heights = {}
	card.pace:SetShown(act.pace ~= nil)
	if act.pace then
		card.pace:Set({ text = act.pace.text, kind = act.pace.level and ("pace" .. act.pace.level) or "pace", tip = act.pace.tip,
			icon = "event_available" })
	end
	heights[1] = act.pace and 22 or 0
	pooled(card.acts, #act.acts, function() return newChip(card.body) end)
	local widths = {}
	for i, a in ipairs(act.acts) do
		widths[i] = card.acts[i]:Set(a)
		page.shown["act_" .. tostring(a.key)] = true
	end
	local pos, actsH = ns.GuildPageModel.Flow(widths, bodyW, 8, 34, 8)
	heights[2] = actsH
	heights[3] = act.days > 0 and 28 or 0
	heights[4] = act.time and 20 or 0
	local ys, total = ns.GuildPageModel.Stack(heights, 10)
	card.pace:ClearAllPoints()
	card.pace:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -ys[1])
	for i, a in ipairs(act.acts) do
		card.acts[i]:ClearAllPoints()
		card.acts[i]:SetPoint("TOPLEFT", card.body, "TOPLEFT", pos[i].x, -(ys[2] + pos[i].y + (a.first and 0 or 2)))
	end
	for d, box in ipairs(card.days) do
		local label = act.dayLabels[d]
		box.text:SetText(label.text)
		box.tip = label.tip
		-- on: a filled soft tint with the day's letter; off: an outline only (#397)
		Theme.Tint(box.fill, label.on and "accent" or "surface-3", label.on and 0.24 or 0)
		Theme.Tint(box.ring, label.on and "accent" or "border", label.on and 0.6 or 1)
		Theme.Text(box.text, label.on and "accent-text" or "text-3")
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", card.body, "TOPLEFT", (d - 1) * 40, -ys[3])
		box:SetShown(heights[3] > 0)
	end
	card.time:SetShown(act.time ~= nil)
	card.yours:SetShown(act.time ~= nil and not act.allDay)
	card.utc:SetShown(act.utc ~= nil)
	if act.time then
		card.time:SetText(act.time)
		card.time:ClearAllPoints()
		card.time:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -ys[4])
		card.yours:ClearAllPoints()
		card.yours:SetPoint("LEFT", card.time, "RIGHT", 8, 0)
		card.utc:SetText(act.utc or "")
		card.utc:ClearAllPoints()
		card.utc:SetPoint("LEFT", card.yours, "RIGHT", 10, 0)
	end
	return card:Size(width, max(total, 16))
end

local function statCell(parent, font)
	local cell = CreateFrame("Frame", nil, parent)
	cell.n = Widgets.Text(cell, font, "text-1", "LEFT")
	cell.n:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
	cell.l = Widgets.Text(cell, "Small", "text-3", "LEFT")
	cell.l:SetPoint("TOPLEFT", cell.n, "BOTTOMLEFT", 0, -2)
	cell:EnableMouse(true)
	Widgets.Tooltip.Attach(cell, function(self) return self.tip end)
	return cell
end

-- One bar of the histogram (#397): the class colour with a light gradient to the top, a stub for an empty class, the
-- class icon under it; the tooltip says the count and the share.
local function newBar(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.back = Theme.Slice(f, "rr_fill_4", "surface-3", "BACKGROUND")
	f.bar = f:CreateTexture(nil, "ARTWORK")
	f.bar:SetTexture(Assets.textures.circle.path)
	f.bar:SetTexCoord(0.5, 0.5, 0.5, 0.5)   -- the circle's white middle: a plain colour
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f:EnableMouse(true)
	Widgets.Tooltip.Attach(f, function(self) return self.tip end)
	function f:Set(b, barW, slot)
		self:SetSize(slot, Page.BAR_H + 6 + Page.BAR_ICON)
		local x = floor((slot - barW) / 2)
		local h = b.n > 0 and max(4, floor(b.height * Page.BAR_H + 0.5)) or 2
		self.back:ClearAllPoints()
		self.back:SetPoint("BOTTOMLEFT", self, "TOPLEFT", x, -Page.BAR_H)
		self.back:SetSize(barW, Page.BAR_H)
		self.bar:ClearAllPoints()
		self.bar:SetPoint("BOTTOMLEFT", self, "TOPLEFT", x, -Page.BAR_H)
		self.bar:SetSize(barW, h)
		local r, g, bl = Theme.Readable(classRGB(b.file))   -- theme-ok: the game's class colour, readable on the theme
		if self.bar.SetGradient and CreateColor then
			self.bar:SetGradient("VERTICAL", CreateColor(r * 0.8, g * 0.8, bl * 0.8, 1), CreateColor(r, g, bl, 1))   -- theme-ok
		else
			self.bar:SetVertexColor(r, g, bl)   -- theme-ok
		end
		local art = ns.BuildsShell and ns.BuildsShell.ClassArt and ns.BuildsShell.ClassArt(b.file) or nil
		self.icon:ClearAllPoints()
		self.icon:SetPoint("TOP", self, "TOPLEFT", floor(slot / 2), -(Page.BAR_H + 6))
		self.icon:SetSize(Page.BAR_ICON, Page.BAR_ICON)
		if art and art.atlas and self.icon.SetAtlas then
			self.icon:SetAtlas(art.atlas) self.icon:Show()
		elseif art and art.texture then
			self.icon:SetTexture(art.texture)
			self.icon:SetTexCoord(art.coords[1], art.coords[2], art.coords[3], art.coords[4])
			self.icon:Show()
		else
			self.icon:Hide()
		end
		self.tip = b.tip
		self:Show()
	end
	return f
end

local function buildMembers(page, b)
	local card = newCard(b, "GPROF_PART_MEMBERS", icon("members"))
	card.cells = {
		active = statCell(card.body, "TitleLarge"), unique = statCell(card.body, "TitleLarge"),
		total = statCell(card.body, "H1"), max = statCell(card.body, "H1"),
	}
	card.cells.active.l:SetText(L["GPAGE_MEM_ACTIVE"])
	card.cells.unique.l:SetText(L["GPAGE_MEM_UNIQUE"])
	card.cells.unique.tip = { L["GPAGE_MEM_UNIQUE"], L["GPED_MEM_UNIQUE_TIP"] }
	card.cells.total.l:SetText(L["GPAGE_MEM_TOTAL"])
	card.cells.max.l:SetText(L["GPAGE_MEM_MAX"])
	-- the histogram (#397): a bar per class in its colour, the class icon under it
	card.hist = CreateFrame("Frame", nil, card.body)
	card.bars = {}
	card.mix = Widgets.Text(card.body, "Small", "text-3", "LEFT")
	page.members = card
end

local function drawMembers(page, m, width)
	local card = page.members
	local bodyW = width - 2 * Page.CARD_PAD
	local w = floor((bodyW - 12) / 2)
	local function put(cell, value, x, y)
		cell.n:SetText(value and tostring(value) or "–")
		cell.l:SetWidth(w)
		cell.l:SetWordWrap(true)
		cell:SetSize(w, 48)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", card.body, "TOPLEFT", x, -y)
	end
	put(card.cells.active, m.active, 0, 0)
	put(card.cells.unique, m.unique, w + 12, 0)
	put(card.cells.total, m.total, 0, 58)
	put(card.cells.max, m.max, w + 12, 58)
	local y = 112
	local bars = m.bars or {}
	local shown = #bars > 0 and #m.mix > 0
	card.hist:SetShown(shown)
	card.mix:SetShown(shown)
	if shown then
		local n = #bars
		local slot = floor(bodyW / n)
		local barW = max(8, min(28, slot - 8))
		card.hist:ClearAllPoints()
		card.hist:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -y)
		card.hist:SetSize(bodyW, Page.BAR_H + 6 + Page.BAR_ICON)
		pooled(card.bars, n, function() return newBar(card.hist) end)
		for i, b in ipairs(bars) do
			local bar = card.bars[i]
			bar:Set(b, barW, slot)
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", card.hist, "TOPLEFT", (i - 1) * slot, 0)
			page.shown["bar_" .. b.file] = true
		end
		card.mix:SetText(m.legend or L["GPAGE_MEM_BARS"])
		card.mix:ClearAllPoints()
		card.mix:SetPoint("TOPLEFT", card.hist, "BOTTOMLEFT", 0, -6)
		y = y + Page.BAR_H + 6 + Page.BAR_ICON + 6 + 14
	end
	return card:Size(width, y)
end

local function newReqRow(card)
	local row = CreateFrame("Frame", nil, card.body)
	row.icon = Widgets.Icon(row, nil, 18, "text-3")
	row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
	row.text = Widgets.Text(row, "Body", "text-2", "LEFT")
	row.text:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -2)
	return row
end

local function drawRequirements(page, req, width)
	local card = page.reqs
	local bodyW = width - 2 * Page.CARD_PAD
	local rows = {}
	for _, item in ipairs(req.items) do rows[#rows + 1] = item end
	if req.note then rows[#rows + 1] = { id = "note", note = true, text = req.note } end
	pooled(card.rows, #rows, function() return newReqRow(card) end)
	local heights = {}
	for i, item in ipairs(rows) do
		local row = card.rows[i]
		local glyph, token
		if item.note then glyph, token = "chat", "text-3"
		elseif item.ok == true then glyph, token = "check_circle", "ok"
		elseif item.ok == false then glyph, token = "cancel", "err"
		else glyph, token = "remove", "text-3" end
		Assets.SetIcon(row.icon, glyph, item.ok ~= nil)
		Theme.Tint(row.icon, token)
		local text = item.text
		if item.word then text = text .. " · " .. item.word end
		if item.you then text = text .. "  (" .. item.you .. ")" end
		Theme.Text(row.text, item.ok == false and "err" or (item.note and "text-2" or "text-1"))
		heights[i] = max(22, wrapped(row.text, item.note and ('"' .. text .. '"') or text, bodyW - 26) + 4)
		row:SetSize(bodyW, heights[i])
		row:Show()
		page.shown["req_" .. item.id] = true
	end
	local ys, total = ns.GuildPageModel.Stack(heights, 4)
	for i = 1, #rows do
		card.rows[i]:ClearAllPoints()
		card.rows[i]:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -ys[i])
	end
	return card:Size(width, max(total, 20))
end

---------------------------------------------------------------------------------------------------------------------
-- Raid progress (#399) and the activity numbers (#400): full width under the columns
---------------------------------------------------------------------------------------------------------------------
local function newRaidRow(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(34)
	row.icon = Widgets.Icon(row, "dragon", 18, "text-3")
	row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
	row.name = Widgets.Text(row, "BodyMedium", "text-1", "LEFT")
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -2)
	row.count = Widgets.Text(row, "MonoSmall", "text-2", "RIGHT")
	row.count:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -3)
	row.back = Theme.Slice(row, "rr_fill_4", "surface-3", "BACKGROUND")
	row.back:SetHeight(6)
	row.back:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -22)
	row.back:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -22)
	row.fill = Theme.Slice(row, "rr_fill_4", "accent", "ARTWORK")
	row.fill:SetHeight(6)
	row.fill:SetPoint("TOPLEFT", row.back, "TOPLEFT", 0, 0)
	row:EnableMouse(true)
	Widgets.Tooltip.Attach(row, function(self) return self.tip end)
	return row
end

local function buildRaids(page, b)
	local card = newCard(b, "GPROF_PART_RAIDS", icon("raids"))
	card.rows = {}
	card.last = Widgets.Text(card.body, "Small", "text-2", "LEFT")
	card.source = Widgets.Text(card.body, "Small", "text-3", "LEFT")
	page.raids = card
end

local function drawRaids(page, raids, width)
	local card = page.raids
	local bodyW = width - 2 * Page.CARD_PAD
	pooled(card.rows, #raids.rows, function() return newRaidRow(card.body) end)
	local y = 0
	for i, r in ipairs(raids.rows) do
		local row = card.rows[i]
		row:SetWidth(bodyW)
		row.name:SetText(r.name or "")
		row.count:SetText(r.text)
		Assets.SetIcon(row.icon, r.done and "check_circle" or "dragon", true)
		Theme.Text(row.count, r.done and "ok" or (r.killed > 0 and "text-1" or "text-3"))
		Theme.Text(row.name, r.killed > 0 and "text-1" or "text-3")
		Theme.Tint(row.icon, r.done and "ok" or (r.killed > 0 and "accent" or "text-3"))
		Theme.Tint(row.fill, r.done and "ok" or "accent")
		local fw = floor((bodyW - 26) * (r.fraction or 0) + 0.5)
		row.fill:SetWidth(max(1, fw))
		row.fill:SetShown(fw > 0)
		local tip = { r.name }
		if r.first then tip[#tip + 1] = L["GPAGE_RAID_FIRST"]:format(r.first) end
		for _, line in ipairs(r.tip) do tip[#tip + 1] = line end
		row.tip = tip
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -y)
		row:Show()
		page.shown["raid_" .. r.map] = true
		y = y + 34 + 4
	end
	card.last:SetShown(raids.last ~= nil)
	if raids.last then
		card.last:ClearAllPoints()
		card.last:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -(y + 2))
		y = y + 2 + wrapped(card.last, raids.last, bodyW)
	end
	card.source:ClearAllPoints()
	card.source:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -(y + 4))
	y = y + 4 + wrapped(card.source, raids.source, bodyW)
	return card:Size(width, y)
end

local function newTile(parent)
	local t = CreateFrame("Frame", nil, parent)
	t:SetHeight(76)
	t.fill = Theme.Slice(t, "rr_fill_8", "text-1", "BACKGROUND", 0.04)
	t.fill:SetAllPoints(t)
	t.icon = Widgets.Icon(t, nil, 18, "neon")
	t.icon:SetPoint("TOPLEFT", t, "TOPLEFT", 10, -10)
	t.week = Widgets.Text(t, "TitleLarge", "text-1", "LEFT")
	t.week:SetPoint("LEFT", t.icon, "RIGHT", 8, 0)
	t.label = Widgets.Text(t, "Small", "text-2", "LEFT")
	t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 10, -36)
	t.label:SetPoint("RIGHT", t, "RIGHT", -8, 0)
	t.total = Widgets.Text(t, "Small", "text-3", "LEFT")
	t.total:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -2)
	t:EnableMouse(true)
	Widgets.Tooltip.Attach(t, function(self) return self.tip end)
	return t
end

local function buildNumbers(page, b)
	local card = newCard(b, "GPROF_PART_NUMBERS", icon("numbers"))
	card.tiles = {}
	card.week = Widgets.Text(card.body, "Small", "text-2", "LEFT")
	card.week:SetText(L["GPAGE_NUM_WEEK"])
	card.source = Widgets.Text(card.body, "Small", "text-3", "LEFT")
	page.numbers = card
end

local function drawNumbers(page, nums, width)
	local card = page.numbers
	local bodyW = width - 2 * Page.CARD_PAD
	card.week:ClearAllPoints()
	card.week:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, 0)
	local y = 20
	pooled(card.tiles, #nums.tiles, function() return newTile(card.body) end)
	local cols = bodyW >= 520 and #nums.tiles or (bodyW >= 300 and 3 or 2)
	local tileW = floor((bodyW - (cols - 1) * 8) / cols)
	for i, tile in ipairs(nums.tiles) do
		local t = card.tiles[i]
		Assets.SetIcon(t.icon, tile.icon, true)
		t.week:SetText(tostring(tile.week))
		t.label:SetText(tile.label)
		t.total:SetText(tile.totalText)
		t.tip = tile.tip
		t:SetWidth(tileW)
		local c, r = (i - 1) % cols, floor((i - 1) / cols)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", card.body, "TOPLEFT", c * (tileW + 8), -(y + r * (76 + 8)))
		t:Show()
		page.shown["num_" .. tile.key] = true
	end
	local rows = floor((#nums.tiles + cols - 1) / cols)
	y = y + rows * 76 + max(0, rows - 1) * 8
	card.source:ClearAllPoints()
	card.source:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -(y + 8))
	y = y + 8 + wrapped(card.source, nums.source, bodyW)
	return card:Size(width, y)
end

local function buildRight(page)
	local right = CreateFrame("Frame", nil, page)
	right.fill = right:CreateTexture(nil, "BACKGROUND")
	right.fill:SetAllPoints(right)
	Theme.Fill(right.fill, "bg")
	page.right = right
	page.rightScroll, page.rightBody = scroller(page, right)
	page.rightScroll:SetPoint("TOPLEFT", right, "TOPLEFT", Page.PAD, -Page.PAD)
	page.rightScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", -Page.PAD, Page.PAD)
	local b = page.rightBody
	buildBanner(page, b)
	buildLook(page, b)
	page.about = newCard(b, "GPROF_PART_ABOUT", icon("about"))
	page.about.text = Widgets.Text(page.about.body, "Body", "text-2", "LEFT")
	buildActivity(page, b)
	buildMembers(page, b)
	page.reqs = newCard(b, "GPROF_PART_REQUIREMENTS", icon("requirements"))
	page.reqs.rows = {}
	buildRaids(page, b)
	buildNumbers(page, b)
end

local function drawRight(page, view, width)
	page.banner:ClearAllPoints()
	page.banner:SetPoint("TOPLEFT", page.rightBody, "TOPLEFT", 0, 0)
	drawBanner(page, view.banner, width)
	local y = Page.BANNER_H
	if view.looking then
		local h = drawLook(page, view.looking, width - 2 * Page.LOOK_X)
		page.look:ClearAllPoints()
		page.look:SetPoint("TOPLEFT", page.rightBody, "TOPLEFT", Page.LOOK_X, -(Page.BANNER_H - Page.OVERLAP))
		y = Page.BANNER_H - Page.OVERLAP + h
		page.shown.looking = true
	else
		page.look:Hide()
	end
	y = y + Page.GAP
	local two = width >= Page.TWO_COLUMNS
	local colL = two and floor((width - Page.GAP) * 1.1 / 2.1) or width
	local colR = two and (width - Page.GAP - colL) or width
	local function section(card, data, draw, w, id)
		card:SetShown(data ~= nil)
		if not data then return 0 end
		page.shown[id] = true
		return draw(page, data, w)
	end
	local aboutH = section(page.about, view.about, drawAbout, colL, "about")
	local actH = section(page.activity, view.activity, drawActivity, colL, "activity")
	local memH = section(page.members, view.members, drawMembers, colR, "members")
	local reqH = section(page.reqs, view.requirements, drawRequirements, colR, "requirements")
	local function put(card, x, at) card:ClearAllPoints() card:SetPoint("TOPLEFT", page.rightBody, "TOPLEFT", x, -at) end
	local total
	if two then
		local ly, ry, colsH = ns.GuildPageModel.Columns({ aboutH, actH }, { memH, reqH }, Page.GAP)
		put(page.about, 0, y + ly[1]); put(page.activity, 0, y + ly[2])
		put(page.members, colL + Page.GAP, y + ry[1]); put(page.reqs, colL + Page.GAP, y + ry[2])
		total = y + colsH
	else
		local ys, h = ns.GuildPageModel.Stack({ aboutH, actH, memH, reqH }, Page.GAP)
		put(page.about, 0, y + ys[1]); put(page.activity, 0, y + ys[2])
		put(page.members, 0, y + ys[3]); put(page.reqs, 0, y + ys[4])
		total = y + h
	end
	-- the raid progress and the numbers, full width (#399, #400)
	for _, extra in ipairs({ { page.raids, view.raids, drawRaids, "raids" }, { page.numbers, view.numbers, drawNumbers, "numbers" } }) do
		local h = section(extra[1], extra[2], extra[3], width, extra[4])
		if h > 0 then
			put(extra[1], 0, total + Page.GAP)
			total = total + Page.GAP + h
		end
	end
	return total + 8
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
function Page.Create(parent)
	local page = CreateFrame("Frame", nil, parent)
	page.shown, page.notePool, page.buttons = {}, {}, {}
	page.notes = CreateFrame("Frame", nil, page)
	page.notesFill = Theme.Panel(page.notes, { radius = "medium", fill = "surface-1", border = false })
	buildLeft(page)
	buildRight(page)
	page.Draw = Page.Draw
	return page
end

-- The width of the left page for the page's width: Guild Finder's 312 at most, 230 at least.
function Page.LeftWidth(width) return max(230, min(312, floor((width or 0) * 0.32))) end

function Page.Draw(page, spec)
	spec = spec or {}
	page.shown, page.view = {}, spec.view
	local width = floor(page:GetWidth() or 0)
	if width <= 0 then width = 760 end
	local view = spec.view
	local notesH = drawNotes(page, spec.notes, max(160, width - 24))
	page.notes:ClearAllPoints()
	page.notes:SetPoint("TOPLEFT", page, "TOPLEFT", 12, -12)
	page.notes:SetPoint("TOPRIGHT", page, "TOPRIGHT", -12, -12)
	page.notes:SetHeight(max(1, notesH))
	page.notes:SetShown(notesH > 0)
	local top = notesH > 0 and (notesH + 24) or 0
	page.left:SetShown(view ~= nil)
	page.right:SetShown(view ~= nil)
	if not view then return notesH end
	local lw = Page.LeftWidth(width)
	page.left:ClearAllPoints()
	page.left:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -top)
	page.left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
	page.left:SetWidth(lw)
	page.right:ClearAllPoints()
	page.right:SetPoint("TOPLEFT", page.left, "TOPRIGHT", 0, 0)
	page.right:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
	local leftW = lw - 2 * Page.PAD
	page.leftBody:SetWidth(leftW)
	setBodyHeight(page.leftScroll, drawLeft(page, view, leftW) + 8)
	local rightW = max(240, width - lw - 2 * Page.PAD)
	page.rightBody:SetWidth(rightW)
	setBodyHeight(page.rightScroll, drawRight(page, view, rightW))
	page.shown.name = true
	return top
end

if ns.addon then ns.addon.GuildPage = Page end
