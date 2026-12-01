-- EmblemDesigner: the dialog an officer designs the guild emblem in (M20.3; SPEC-25 §3.5, §4, §11). Lua 5.1.
-- Adapted from Azeroth Guild Finder (UI/EmblemDesigner.lua, its SPEC-08 §2.3), same owner, GPL-3.0 (ADR 0018), restyled
-- as an Accord dialog (ui-style §9.6): the same sections, built from Data/TabardParts.lua (Background: a colour; Border: a
-- style and a colour; Emblem: a page of 16 pieces and a colour), a large live preview, Random and Reset. Every rule (pages,
-- Random, Reset) is in Data/Emblems.lua. The game's emblems are offered only when this client can load them
-- (Emblem.GameEmblemsLoad); the addon's own symbols always are. Esc closes it without changing anything.
--
--   Designer:Open(emb, opts)    opts: name (the guild's name, for the initial), onDone(emb), reset() -> the emblem Reset
--                               goes back to (Emblems.Reset of the published one and the tabard)
--   Designer:Get()  :Pick(field, value)  :CycleBorder(delta)  :Page(n)  :Random([rng])  :Reset()  :Done()  :Close()
local ADDON_NAME, ns = ...
ns = ns or {}
local Designer = {}
ns.EmblemDesigner, ns.modules = Designer, ns.modules or {}
ns.modules.EmblemDesigner = Designer

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs = type, ipairs

local function Emblems() return ns.Emblems end
local function Parts() return ns.TabardParts end

Designer.NAME = "AzerothAccordEmblemDesigner"
Designer.WIDTH, Designer.HEIGHT = 560, 500
Designer.PREVIEW = 150
Designer.SWATCH, Designer.SWATCH_GAP = 24, 6
Designer.TILE, Designer.TILE_GAP, Designer.COLS = 40, 6, 8

---------------------------------------------------------------------------------------------------------------------
-- Small controls
---------------------------------------------------------------------------------------------------------------------
-- A row of colour swatches; each one names its colour in a tooltip (never the colour alone, ui-style §10.3) and the one
-- chosen has the accent ring.
local function swatches(parent, colors, label, onPick)
	local row = CreateFrame("Frame", nil, parent)
	row.items = {}
	local S, G = Designer.SWATCH, Designer.SWATCH_GAP
	for i, c in ipairs(colors) do
		local b = CreateFrame("Button", nil, row)
		b:SetSize(S, S)
		b:SetPoint("TOPLEFT", row, "TOPLEFT", (i - 1) * (S + G), 0)
		b.color = c
		b.fill = b:CreateTexture(nil, "ARTWORK")
		b.fill:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
		b.fill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
		local r, g, bl = Emblems().RGB(c)
		b.fill:SetColorTexture(r, g, bl, 1)
		b.edge = Theme.Slice(b, "rr_ring_4", "outline", "BORDER")
		b.edge:SetAllPoints(b)
		b.ring = Theme.Slice(b, "rr_ring2_4", "accent", "OVERLAY")
		b.ring:SetAllPoints(b)
		b.ring:Hide()
		b:SetScript("OnClick", function() onPick(c) end)
		Widgets.Tooltip.Attach(b, function(self)
			return { label, L["EMB_COLOR"]:format(Emblems().Hex(self.color)) .. (self.selected and (" · " .. L["EMB_CHOSEN"]) or "") }
		end)
		row.items[i] = b
	end
	row:SetSize(#colors * (S + G) - G, S)
	function row:Select(color)
		for _, b in ipairs(self.items) do
			b.selected = b.color == color
			b.ring:SetShown(b.selected)
		end
	end
	return row
end

local function heading(parent, key)
	local t = Widgets.Text(parent, "H2", "text-1", "LEFT")
	t:SetText(L[key])
	return t
end

local function tile(parent, onPick)
	local T = Designer.TILE
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(T, T)
	b.fill = Theme.Slice(b, "rr_fill_8", "surface-2", "BACKGROUND")
	b.fill:SetAllPoints(b)
	b.edge = Theme.Slice(b, "rr_ring_8", "outline", "BORDER")
	b.edge:SetAllPoints(b)
	b.ring = Theme.Slice(b, "rr_ring2_4", "accent", "OVERLAY")
	b.ring:SetAllPoints(b)
	b.ring:Hide()
	b.piece = b:CreateTexture(nil, "ARTWORK")
	b.piece:SetPoint("TOPLEFT", b, "TOPLEFT", 5, -5)
	b.piece:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -5, 5)
	b.missing = Widgets.Text(b, "Small", "text-3", "CENTER")
	b.missing:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.over = Widgets.TrackState(b, Widgets.StateLayer(b, "text-1", { shape = 8 }))
	b:SetScript("OnClick", function(self) if self.index then onPick(self.index) end end)
	Widgets.Tooltip.Attach(b, function(self)
		if not self.index then return nil end
		local P = Parts()
		local own = P.OWN_EMBLEMS[self.index]
		local name = own and L["EMB_SYM_" .. own.key:upper()] or L["EMB_GAME_PIECE"]:format(self.index)
		return self.selected and (name .. " · " .. L["EMB_CHOSEN"]) or name
	end)
	return b
end

---------------------------------------------------------------------------------------------------------------------
-- The dialog
---------------------------------------------------------------------------------------------------------------------
local function build()
	local W, H = Designer.WIDTH, Designer.HEIGHT
	local d = Widgets.Dialog(UIParent, Designer.NAME, { width = W, height = H })
	local card, pad = d.card, Widgets.DIALOG.pad
	d:SetTitle(L["EMB_TITLE"])
	-- the preview and its two buttons at the left
	d.preview = ns.Emblem.Create(card, Designer.PREVIEW)
	d.preview:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -16)
	d.random = Widgets.Button(card, { text = L["EMB_RANDOM"], icon = "refresh", style = "tonal", dense = true,
		onClick = function() Designer:Random() end })
	d.random:SetPoint("TOPLEFT", d.preview, "BOTTOMLEFT", 0, -12)
	d.reset = Widgets.Button(card, { text = L["EMB_RESET"], style = "text", dense = true, onClick = function() Designer:Reset() end })
	d.reset:SetPoint("TOPLEFT", d.random, "BOTTOMLEFT", 0, -6)
	-- the sections at the right
	local x = pad + Designer.PREVIEW + 24
	local function at(region, y)
		region:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
	end
	local y = pad + 40
	local P = Parts()
	d.bgTitle = heading(card, "EMB_BACKGROUND")
	at(d.bgTitle, y)
	d.bgRow = swatches(card, P.COLORS.background, L["EMB_BACKGROUND"], function(c) Designer:Pick("gc", c) end)
	at(d.bgRow, y + 22)
	y = y + 22 + Designer.SWATCH * 2   -- 14 colours of the background wrap below
	-- the background row is long: two lines of seven
	for i, b in ipairs(d.bgRow.items) do
		b:ClearAllPoints()
		local col, line = (i - 1) % 7, math.floor((i - 1) / 7)
		b:SetPoint("TOPLEFT", d.bgRow, "TOPLEFT", col * (Designer.SWATCH + Designer.SWATCH_GAP), -line * (Designer.SWATCH + 4))
	end
	y = y + 16
	d.borderTitle = heading(card, "EMB_BORDER")
	at(d.borderTitle, y)
	local styles = {}
	for i = 0, P.BORDER_COUNT - 1 do styles[#styles + 1] = { id = i, text = L["EMB_BORDER_" .. P.BORDERS[i].key:upper()] } end
	d.borderStyle = Widgets.Select(card, { width = 150, choices = styles, onSelect = function(id) Designer:Pick("b", id) end })
	at(d.borderStyle, y + 22)
	d.borderRow = swatches(card, P.COLORS.border, L["EMB_BORDER"], function(c) Designer:Pick("bc", c) end)
	d.borderRow:SetPoint("LEFT", d.borderStyle, "RIGHT", 12, 0)
	y = y + 22 + 32 + 16
	d.emblemTitle = heading(card, "EMB_EMBLEM")
	at(d.emblemTitle, y)
	d.pageText = Widgets.Text(card, "Small", "text-2", "RIGHT")
	d.next = Widgets.Button(card, { text = L["EMB_NEXT_PAGE"], style = "text", dense = true,
		onClick = function() Designer:Page((Designer.page or 1) + 1) end })
	d.next:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -(y - 8))
	d.prev = Widgets.Button(card, { text = L["EMB_PREV_PAGE"], style = "text", dense = true,
		onClick = function() Designer:Page((Designer.page or 1) - 1) end })
	d.prev:SetPoint("RIGHT", d.next, "LEFT", -2, 0)
	d.pageText:SetPoint("RIGHT", d.prev, "LEFT", -6, 0)
	d.tiles = {}
	local T, G = Designer.TILE, Designer.TILE_GAP
	for i = 1, Emblems().PAGE_SIZE do
		local t = tile(card, function(index) Designer:Pick("e", index) end)
		local col, line = (i - 1) % Designer.COLS, math.floor((i - 1) / Designer.COLS)
		t:SetPoint("TOPLEFT", card, "TOPLEFT", x + col * (T + G), -(y + 26 + line * (T + G)))
		d.tiles[i] = t
	end
	y = y + 26 + 2 * (T + G) + 6
	d.emblemRow = swatches(card, P.COLORS.emblem, L["EMB_EMBLEM"], function(c) Designer:Pick("ec", c) end)
	at(d.emblemRow, y)
	d.cancel = Widgets.Button(card, { text = L["EMB_CANCEL"], style = "text", onClick = function() Designer:Close() end })
	d.done = Widgets.Button(card, { text = L["EMB_DONE"], style = "filled", onClick = function() Designer:Done() end })
	d:SetActions({ d.cancel, d.done })
	return d
end

function Designer:Get() return Emblems().Sanitize(self.emb) end

function Designer:Open(emb, opts)
	if not self.dialog then self.dialog = build() end
	self.opts = opts or {}
	self.list = ns.Emblem.Available()
	self.emb = Emblems().ToCustom(emb)
	self.page = Emblems().PageOf(self.list, self.emb.e)
	self:Draw()
	self.dialog:Open()
	return self.dialog
end

function Designer:IsOpen() return self.dialog ~= nil and self.dialog:IsShown() end

function Designer:Close() if self.dialog then self.dialog:Close() end end

-- Done: the design goes back to the editor (the draft), nothing is written to the profile yet.
function Designer:Done()
	local emb = self:Get()
	self:Close()
	if emb and self.opts and self.opts.onDone then self.opts.onDone(emb) end
	return emb
end

-- field: "gc" | "bc" | "ec" (a colour) | "e" (an emblem index) | "b" (a border style).
function Designer:Pick(field, value)
	if not self.emb or self.emb[field] == value then return false end
	self.emb[field] = value
	self:Draw()
	return true
end

function Designer:CycleBorder(delta)
	local n = Parts().BORDER_COUNT
	self.emb.b = ((self.emb.b or 0) + delta) % n
	self:Draw()
end

function Designer:Page(n)
	local _, page = Emblems().Page(self.list, n)
	self.page = page
	self:Draw()
	return page
end

function Designer:Random(rng)
	self.emb = Emblems().Random(rng, self.list)
	self.page = Emblems().PageOf(self.list, self.emb.e)
	self:Draw()
	return self.emb
end

function Designer:Reset()
	local target = self.opts and self.opts.reset and self.opts.reset() or Emblems().Reset(nil, nil)
	self.emb = Emblems().ToCustom(target)
	self.page = Emblems().PageOf(self.list, self.emb.e)
	self:Draw()
	return self.emb
end

function Designer:Draw()
	local d, emb, P = self.dialog, self.emb, Parts()
	if not d then return end
	d.bgRow:Select(emb.gc)
	d.borderRow:Select(emb.bc)
	d.emblemRow:Select(emb.ec)
	d.borderStyle:Select(emb.b or 0, true)
	local items, page, pages = Emblems().Page(self.list, self.page)
	self.page = page
	d.pageText:SetText(L["EMB_PAGE"]:format(page, pages))
	d.prev:SetEnabled(page > 1)
	d.next:SetEnabled(page < pages)
	local er, eg, eb = Emblems().RGB(emb.ec or P.NEUTRAL.ec)
	for i, t in ipairs(d.tiles) do
		local index = items[i]
		t.index = index
		if index then
			local ok = ns.Emblem.ApplyPiece(t.piece, P.Emblem(index))
			t.piece:SetShown(ok)
			t.missing:SetText(ok and "" or "?")
			t.selected = index == emb.e
			if t.selected then t.piece:SetVertexColor(er, eg, eb, 1)
			else
				local r, g, b = Theme.Color("text-2")
				t.piece:SetVertexColor(r, g, b, 1)
			end
			t.ring:SetShown(t.selected)
			t:Show()
		else
			t:Hide()
		end
	end
	d.preview:SetEmblem(emb, self.opts and self.opts.name or nil)
end

if ns.addon then ns.addon.EmblemDesigner = Designer end
