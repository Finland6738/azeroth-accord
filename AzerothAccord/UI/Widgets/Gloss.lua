-- Widgets.GlossButton: Azeroth Guild Finder's glossy pill button on the guild page (M20.7; SPEC-25 §9.2). Lua 5.1.
-- Ported from Guild Finder (UI/Widgets/Buttons.lua W.Button and its Media/pill*.tga), same owner, GPL-3.0 (ADR 0018):
-- the same shape (half-circle ends at any height), the same layers (the shaded fill, the white gloss on the top half,
-- the 1 px edge, a dark rim and an outer ring), the same sizes (sm 30, md 36, lg 44). Only the colours change: they are
-- Accord's theme tokens, so the button follows the active theme (owner, 2026-12-02).
--
--   Widgets.GlossButton(parent, opts) -> button
--     opts: text, kind ("primary" | "tonal"), size ("sm" | "md" | "lg"), icon (an icon name of UI/Assets.lua), width
--           (else from the label), tooltip, onClick
--     b:SetLabel(text)  b:GetLabel()  b:SetKind(kind)  b:SetEnabled(bool)  b.kind
local ADDON_NAME, ns = ...
ns = ns or {}
local Widgets, Theme, Assets = ns.Widgets, ns.Theme, ns.Assets
local max = math.max

-- Guild Finder's kinds in Accord's tokens: red primary -> the orange accent with on-accent text, parchment tonal -> the
-- violet secondary container. `ring` is the outer ring, `rim` the dark line around the pill.
Widgets.GLOSS = {
	HEIGHT = { sm = 30, md = 36, lg = 44 },
	PAD = { sm = 14, md = 20, lg = 28 },
	KINDS = {
		primary = { fill = "accent", ink = "on-accent", rim = "scrim", ring = "neon", gloss = 0.55 },
		tonal = { fill = "secondary-container", ink = "on-secondary-container", rim = "scrim", ring = "border", gloss = 0.35 },
	},
}

-- A pill of the 64x64 texture `key` around `frame`, `out` points outside it: three textures, the two ends a half each, so
-- the ends stay round at any height (Guild Finder's NineSlice with corner = height / 2).
local function pill(frame, key, layer, sub, out)
	local path = Assets.textures[key].path
	local p = {}
	for i, part in ipairs({ "l", "m", "r" }) do
		local t = frame:CreateTexture(nil, layer, nil, sub)
		t:SetTexture(path)
		p[part] = t
		if i == 1 then t:SetTexCoord(0, 0.5, 0, 1)
		elseif i == 2 then t:SetTexCoord(0.5, 0.5, 0, 1)
		else t:SetTexCoord(0.5, 1, 0, 1) end
	end
	p.out = out or 0
	function p:Place(h)
		local o, half = self.out, (h + 2 * self.out) / 2
		self.l:ClearAllPoints()
		self.l:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
		self.l:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -o, -o)
		self.l:SetWidth(half)
		self.r:ClearAllPoints()
		self.r:SetPoint("TOPRIGHT", frame, "TOPRIGHT", o, o)
		self.r:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
		self.r:SetWidth(half)
		self.m:ClearAllPoints()
		self.m:SetPoint("TOPLEFT", self.l, "TOPRIGHT", 0, 0)
		self.m:SetPoint("BOTTOMRIGHT", self.r, "BOTTOMLEFT", 0, 0)
	end
	function p:Tint(token, alpha) for _, k in ipairs({ "l", "m", "r" }) do Theme.Tint(self[k], token, alpha) end end
	function p:SetShown(on) for _, k in ipairs({ "l", "m", "r" }) do self[k]:SetShown(on) end end
	return p
end

local function paint(b)
	local k = Widgets.GLOSS.KINDS[b.kind]
	local on = not b.disabled
	b.ring:Tint(k.ring, on and 0.45 or 0.12)
	b.rim:Tint(k.rim, 1)
	if on then b.fill:Tint(k.fill) else b.fill:Tint("text-1", Theme.STATE.disabledContainer) end
	-- the gloss is white light, the same on every theme (never bound to a token)
	for _, part in ipairs({ "l", "m", "r" }) do b.gloss[part]:SetVertexColor(1, 1, 1, on and k.gloss or 0) end   -- theme-ok
	b.edge:Tint(k.rim, 0.6)
	Theme.Text(b.label, on and k.ink or "text-1")
	b.label:SetAlpha(on and 1 or Theme.STATE.disabledContent)
	if b.icon then
		Theme.Tint(b.icon, on and k.ink or "text-1")
		b.icon:SetAlpha(on and 1 or Theme.STATE.disabledContent)
	end
end

function Widgets.GlossButton(parent, opts)
	opts = opts or {}
	local G = Widgets.GLOSS
	local size = G.HEIGHT[opts.size] and opts.size or "md"
	local h = G.HEIGHT[size]
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(h)
	b.kind = G.KINDS[opts.kind] and opts.kind or "tonal"
	b.ring = pill(b, "pill_fill", "BACKGROUND", -3, 3)
	b.rim = pill(b, "pill_fill", "BACKGROUND", -2, 2)
	b.fill = pill(b, "pill_fill", "BACKGROUND", 0)
	b.gloss = pill(b, "pill_gloss", "BACKGROUND", 1)
	b.edge = pill(b, "pill_rim", "BACKGROUND", 2)
	for _, p in ipairs({ b.ring, b.rim, b.fill, b.gloss, b.edge }) do p:Place(h) end
	b.over = b:CreateTexture(nil, "ARTWORK")
	b.over:SetAllPoints(b)
	b.over:SetTexture(Assets.textures.pill_fill.path)
	b.over:SetVertexColor(1, 1, 1, 0)   -- theme-ok: the hover light (white 16 %, Guild Finder's), shown on enter
	b.over:Hide()
	b.label = Theme.NewText(b, size == "lg" and "title-medium" or "label-large", "text-1")
	local pad = G.PAD[size]
	local extra = 0
	if opts.icon then
		b.icon = Widgets.Icon(b, opts.icon, 18, "text-1", "OVERLAY")
		extra = 18 + 6
	end
	b.label:SetPoint("CENTER", b, "CENTER", extra / 2, 0)
	if b.icon then b.icon:SetPoint("RIGHT", b.label, "LEFT", -6, 0) end
	b.fixed = opts.width
	local function fit()
		if b.fixed then b:SetWidth(b.fixed) return end
		b:SetWidth(max(h * 2, 2 * pad + extra + (b.label:GetStringWidth() or 0)))
	end
	function b:SetLabel(text) self.label:SetText(text or "") fit() end
	function b:GetLabel() return self.label:GetText() end
	function b:SetKind(kind) if G.KINDS[kind] then self.kind = kind paint(self) end end
	local setEnabled = b.SetEnabled
	function b:SetEnabled(on)
		on = on and true or false
		setEnabled(self, on)
		self.disabled = not on
		self.over:Hide()
		paint(self)
	end
	b:SetScript("OnEnter", function(self)
		if self.disabled then return end
		self.over:SetVertexColor(1, 1, 1, 0.16)   -- theme-ok
		self.over:Show()
	end)
	b:SetScript("OnLeave", function(self) self.over:Hide() end)
	b:SetScript("OnMouseDown", function(self)
		if self.disabled then return end
		self.over:SetVertexColor(0, 0, 0, 0.18)   -- theme-ok: Guild Finder's pressed shade
		self.over:Show()
	end)
	b:SetScript("OnMouseUp", function(self) if self:IsMouseOver() then self:GetScript("OnEnter")(self) else self.over:Hide() end end)
	if opts.onClick then b:SetScript("OnClick", function(self, ...) if not self.disabled then opts.onClick(self, ...) end end) end
	if opts.tooltip then Widgets.Tooltip.Attach(b, opts.tooltip) end
	b:SetLabel(opts.text)
	paint(b)
	return b
end
