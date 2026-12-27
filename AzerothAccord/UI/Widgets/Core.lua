-- Widget kit, part 1: Button (filled, tonal, outlined, text) and IconButton, Card, Badge, Divider, Tabs, Segmented, Chip
-- (the filter chip), TitleBar, Dialog, SideSheet, EditBox, ChoiceList, ModeMenu, SideMenu and ChipRow. The rest of the kit is in Controls.lua,
-- DataTable.lua, ThinBar.lua and Tooltip.lua. Lua 5.1.
-- Adapted from Finland Dragon Credit Points (UI/Widgets.lua), same owner, GPL-3.0 (ADR 0021). The look is FDCP's (colours and
-- fonts); the measurements, colour roles, states and shapes are those of docs/specs/ui-style.md §9.6 (Material 3, ADR 0027,
-- M12.7). Sizes are in points.
-- * Namespace: `ns.Widgets` (also `AzerothAccord.Widgets` for tests). Until M6.14 it was `ns.Widgets`, beside the old look of
--   UI/Skin.lua and UI/Widgets/Base.lua; M6.14 removed those two files and gave the kit the name.
-- * Every widget is made of ordinary frames and white textures tinted through UI/Theme.lua: a colour is a token, never a
--   value, and the theme follows Theme.Apply without /reload. States are Material 3 state layers in the colour of the
--   content (Widgets.StateLayer, docs/specs/ui-style.md §9.2, M12.6).
-- * Text comes in already translated by the caller (L[...]): a widget never contains a sentence. Unprotected frames only.
local ADDON_NAME, ns = ...
ns = ns or {}

local Widgets = ns.Widgets or {}
ns.Widgets = Widgets
ns.modules = ns.modules or {}
ns.modules.Widgets = Widgets
if ns.addon then ns.addon.Widgets = Widgets end   -- also reachable from tests

local Theme = ns.Theme
local Assets = ns.Assets
local Motion = ns.Motion
local max, min, floor, ipairs, pairs = math.max, math.min, math.floor, ipairs, pairs

-- Registers `name` in UISpecialFrames once: Esc closes the frame.
Widgets.escNames = {}   -- name -> true: the frames of Accord that Esc closes
local function closeOnEscape(name)
	if not name or type(UISpecialFrames) ~= "table" then return false end
	Widgets.escNames[name] = true
	for _, n in ipairs(UISpecialFrames) do if n == name then return true end end
	UISpecialFrames[#UISpecialFrames + 1] = name
	return true
end
Widgets.CloseOnEscape = closeOnEscape

-- One Esc, one layer (review UI-01). The game's Esc hides every shown frame of UISpecialFrames at once, so a dialog, a
-- menu or a panel open over the Accord window would take the window (and a dialog under it) with it. While such a frame
-- is shown, the other shown frames of Accord step out of the list; one frame after it hides they step back in (the game
-- may still be walking the list that closed it). Holds stack: a dialog over a dialog over the window closes one by one.
Widgets.escHolds = {}   -- { { frame, held = { names } }, ... }, the most recent last
local escWatch
local function releaseEscape()
	local holds = Widgets.escHolds
	for i = #holds, 1, -1 do
		local h = holds[i]
		if not (h.frame.IsVisible and h.frame:IsVisible()) then
			table.remove(holds, i)
			local above = holds[i]   -- a hold still open above this one keeps its names out until it closes too
			for _, name in ipairs(h.held) do
				if above then above.held[#above.held + 1] = name else closeOnEscape(name) end
			end
		end
	end
	if #holds == 0 and escWatch then escWatch:Hide() end
end
Widgets.ReleaseEscape = releaseEscape

function Widgets.HoldEscape(frame, name)
	if not frame or type(UISpecialFrames) ~= "table" then return false end
	for _, h in ipairs(Widgets.escHolds) do if h.frame == frame then return true end end
	local held = {}
	for i = #UISpecialFrames, 1, -1 do
		local n = UISpecialFrames[i]
		local other = n ~= name and Widgets.escNames[n] and _G[n]
		if other and other ~= frame and other.IsShown and other:IsShown() then
			table.remove(UISpecialFrames, i)
			held[#held + 1] = n
		end
	end
	local holds = Widgets.escHolds
	holds[#holds + 1] = { frame = frame, held = held }
	if not escWatch then
		escWatch = CreateFrame("Frame", nil, UIParent)
		escWatch:SetScript("OnUpdate", releaseEscape)
	end
	escWatch:Show()
	return true
end

-- The control heights of the views (docs/specs/ui-style.md §9.5 and §9.6, M12.8): a button of a dialog or a page, a
-- control of a toolbar or of a line of a form, and a button inside a row of a list (the smallest click area).
Widgets.HEIGHT = { button = 40, dense = 36, small = 32 }

-- The radius of the "full" shape (half the height) for a control `height` points high, among the slices of the media:
-- 20, 18 and 16 are exact for the 40, 36 and 32 point controls of §9.6; a lower one gets the nearest that still fits.
function Widgets.FullRadius(height)
	if height >= 40 then return 20 end
	if height >= 36 then return 18 end
	if height >= 32 then return 16 end
	if height >= 24 then return 12 end
	return 8
end

-- A square icon of the atlas (UI/Assets.lua), `size` points, tinted with `token`.
local function newIcon(parent, name, size, token, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetTexture(Assets.textures.icons.path)
	if name then Assets.SetIcon(t, name) end
	t:SetSize(size, size)
	if token then Theme.Tint(t, token) end
	return t
end
Widgets.Icon = newIcon

-- --- State layers (Material 3, docs/specs/ui-style.md §9.2, M12.6) ------------------------------------------------------

-- The opacities are Theme.STATE; HOVER and PRESSED are kept for the callers of M6.11 (they were white 8 % and 12 %).
Widgets.HOVER, Widgets.PRESSED = Theme.STATE.hover, Theme.STATE.pressed

-- A state layer of `frame`: a texture between the container and the content, in the colour of the content (`token`),
-- invisible until a state shows it. opts: shape (a Theme.SHAPES name or radius: a 9-slice of that shape; "circle": the
-- round layer of an icon button or a switch; without it a plain square, the rows of a list), layer ("ARTWORK"), fade
-- (true: the opacity changes in Motion.FAST, 120 ms; false: at once), anchor (a region to cover instead of the whole
-- frame). Returns the texture; Widgets.SetState paints it.
function Widgets.StateLayer(frame, token, opts)
	opts = opts or {}
	local circle = opts.shape == "circle"
	local key = not circle and opts.shape ~= nil and Theme.ShapeSlice(opts.shape) or nil
	local tex
	if circle then
		tex = frame:CreateTexture(nil, opts.layer or "ARTWORK")
		tex:SetTexture(Assets.textures.circle.path)
		Theme.Ink(tex, token)
	elseif key then
		tex = Theme.Slice(frame, key, nil, opts.layer or "ARTWORK")
		Theme.Ink(tex, token)
	else
		tex = frame:CreateTexture(nil, opts.layer or "ARTWORK")
		Theme.Fill(tex, token)
	end
	tex:SetAllPoints(opts.anchor or frame)
	tex:SetAlpha(0)
	tex._stateToken, tex._stateFade, tex._sliced = token, opts.fade ~= false, circle or key ~= nil
	return tex
end

-- Shows `state` on a layer: nil (none), "hover", "focus", "pressed" or "dragged" (Theme.STATE). Returns the opacity.
function Widgets.SetState(tex, state)
	local a = state and (tex._stateAlpha and tex._stateAlpha[state] or Theme.STATE[state]) or 0
	tex._state = state
	if tex._stateFade then Motion.Fade(tex, a, Motion.FAST) else tex:SetAlpha(a) end
	return a
end

-- The content of the element changed colour (a chip that is selected): the layer follows it.
function Widgets.SetStateColor(tex, token)
	if tex._stateToken == token then return end
	tex._stateToken = token
	if tex._sliced then Theme.Ink(tex, token) else Theme.Fill(tex, token) end
end

-- The state of a frame that has `.hot` (mouse over), `.pressed` and `.focused`: pressed wins over focus, focus over hover;
-- a disabled frame shows none.
function Widgets.StateOf(frame)
	if frame.IsEnabled and not frame:IsEnabled() then return nil end
	if frame.pressed then return "pressed" end
	if frame.focused then return "focus" end
	if frame.hot then return "hover" end
	return nil
end

-- Hover and press on `frame` paint `tex` (hooked: the frame keeps its own OnEnter / OnLeave). opts.press (true) adds the
-- pressed layer. Returns tex.
function Widgets.TrackState(frame, tex, opts)
	opts = opts or {}
	local function paint(self) Widgets.SetState(tex, Widgets.StateOf(self)) end
	frame:HookScript("OnEnter", function(self) self.hot = true; paint(self) end)
	frame:HookScript("OnLeave", function(self) self.hot, self.pressed = false, false; paint(self) end)
	if opts.press ~= false then
		frame:HookScript("OnMouseDown", function(self) self.pressed = true; paint(self) end)
		frame:HookScript("OnMouseUp", function(self) self.pressed = false; paint(self) end)
	end
	frame._statePaint = paint
	return tex
end

-- --- What every drop-down and every menu shares (docs/specs/ui-style.md §9.6: one look, Widgets.Select and Widgets.Menu) ----

-- The surface of a popup of choices: flat surface-3 with an outline of 1 in `outline`, no radius, no shadow (#436).
-- Sets f.fill and f.ring. A panel of filters under a button takes it too; a view never draws its own.
function Widgets.MenuSurface(f)
	f.fill = Theme.Flat(f, "surface-3")
	f.fill:SetAllPoints(f)
	f.ring = Theme.Outline(f, "outline")
	f.ring:SetAllPoints(f)
	return f
end

-- The chosen row of one: `row.mark`, a wash of control-active (24 %), and `row.tick`, the tick in control-active at 12
-- from the right. Both start hidden.
function Widgets.MenuChosen(row)
	row.mark = row:CreateTexture(nil, "BACKGROUND")
	Theme.Fill(row.mark, "control-active", Theme.CONTROL_ROW_ALPHA)
	row.mark:SetAllPoints(row)
	row.mark:Hide()
	row.tick = newIcon(row, "check", 18, "control-active", "ARTWORK")
	row.tick:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	row.tick:Hide()
end

-- A row is one line: a text that is cut is shown whole in a tooltip. textOf(row) -> the text, or nil for none.
function Widgets.TipWhenCut(row, textOf)
	if row.label.SetWordWrap then row.label:SetWordWrap(false) end
	if row.label.SetMaxLines then row.label:SetMaxLines(1) end
	row.label.tipsWhenCut = true
	row:HookScript("OnEnter", function(self)
		local text = textOf(self)
		if text and Widgets.Tooltip and self.label.IsTruncated and self.label:IsTruncated() then
			Widgets.Tooltip.Show(self, text, "RIGHT")
			self.cutTip = true
		end
	end)
	row:HookScript("OnLeave", function(self)
		if self.cutTip and Widgets.Tooltip then Widgets.Tooltip.Hide() end
		self.cutTip = nil
	end)
end

-- --- Button -----------------------------------------------------------------------------------------------------------

-- The four kinds of Material 3 (docs/specs/ui-style.md §9.6): fill and ring tokens, the content's token (`ink`), the
-- padding at each side, and the accent glow of the filled one (ADR 0027: the one effect a button keeps).
local BUTTON_KINDS = {
	filled   = { fill = "accent",              ink = "on-accent",              pad = 24, glow = "accent" },
	tonal    = { fill = "secondary-container", ink = "on-secondary-container", pad = 24 },
	outlined = { ring = "outline",             ink = "text-2",                 pad = 24 },
	text     = { ink = "accent-text",                                          pad = 12 },
	-- the two buttons of an on-screen notice, in its orange (ui-style §9.12)
	notice     = { fill = "toast-accent",      ink = "toast-on-accent",        pad = 16 },
	noticeText = { ink = "toast-accent",                                       pad = 12 },
}
Widgets.BUTTON_KINDS = BUTTON_KINDS
-- opts: text, style ("filled" | "tonal" | "outlined" | "text"; default tonal: a view or a dialog has at most one filled
-- button), icon (an icon name of UI/Assets.lua, 20 points before the label), width (without it the button fits its
-- text; with it the button is at least that wide and grows for a longer label, UI-11), height (40; 36 with `dense`, the toolbars and the lines of a form;
-- Widgets.HEIGHT), compact (a button in a row of a list: 8 at each side, the icon 16 and 4 before the label), onClick,
-- confirm (a "press, then Confirm" button: a click within CONFIRM_GUARD of a change of its label is not taken, UI-03).
-- :SetIconName(name) changes the icon of a button made with one; :SetIconOnly(bool) leaves the icon alone in a square
-- button (the caller gives it a tooltip with the label). Full shape, label large. Padding 24 (16 before an icon; 12
-- at each side of a text button), icon and label 8 apart. Hover lays a state layer in the label's colour at 8 % and
-- pressed 10 % (faded in 120 ms), a press shrinks the button to 0.97 (Motion.Press). Disabled: the content at 38 %, the
-- fill and ring at 12 % of text-1, no glow and no layer. :SetLabel(text), :GetLabel(), :SetEnabled(bool).
function Widgets.Button(parent, opts)
	opts = opts or {}
	local kind = BUTTON_KINDS[opts.style] and opts.style or "tonal"
	local style = BUTTON_KINDS[kind]
	local height = opts.height or (opts.dense and Widgets.HEIGHT.dense or Widgets.HEIGHT.button)
	local radius = Widgets.FullRadius(height)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(opts.width or 120, height)
	b.kind = kind
	if style.glow then
		b.glow = Theme.Glow(b, "glow_s", style.glow, { alpha = 0.3 })
		b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -18, 18)
		b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 18, -18)
	end
	if style.fill then
		b.fill = Theme.Slice(b, "rr_fill_" .. radius, style.fill, "BACKGROUND")
		b.fill:SetAllPoints(b)
	end
	if style.ring then
		b.ring = Theme.Slice(b, "rr_ring_" .. radius, style.ring, "BORDER")
		b.ring:SetAllPoints(b)
	end
	-- the state layer: the label's colour, hover 8 % and pressed 10 %, faded (M12.6)
	b.over = Widgets.StateLayer(b, style.ink, { shape = radius })
	b.label = Theme.NewText(b, "label-large", style.ink)
	local lead, trail, extra = style.pad, style.pad, 0
	local size, gap = opts.compact and 16 or 20, opts.compact and 4 or 8
	if opts.compact then lead, trail = 8, 8 end
	if opts.icon then
		lead, extra = min(lead, 16), size + gap
		b.icon = newIcon(b, opts.icon, size, style.ink, "OVERLAY")
		b.icon:SetPoint("RIGHT", b.label, "LEFT", -gap, 0)
	end
	b.label:SetPoint("CENTER", b, "CENTER", (extra + lead - trail) / 2, 0)
	b.fit = opts.width == nil
	local function fitted() return max(64, lead + extra + b.label:GetStringWidth() + trail) end
	local function size_()
		if b.iconOnly then b:SetWidth(height)
		elseif b.fit then b:SetWidth(fitted())
		else b:SetWidth(max(opts.width, fitted())) end   -- a fixed width is a minimum: a longer label grows it (UI-11)
	end
	function b:SetLabel(text)
		text = text or ""
		-- a confirm button notes when its label changed (Vote -> Confirm): see Widgets.CONFIRM_GUARD (UI-03)
		if self.labelSet and opts.confirm and text ~= (self.label:GetText() or "") then self.changedAt = GetTime() end
		self.label:SetText(text)
		size_()
	end
	function b:GetLabel() return self.label:GetText() end
	-- the width the button takes with its label shown
	function b:LabelledWidth() return self.fit and fitted() or max(opts.width, fitted()) end
	function b:SetIconName(name) if self.icon then Assets.SetIcon(self.icon, name) end end
	function b:SetIconOnly(on)
		if not self.icon then return end
		self.iconOnly = on and true or false
		self.label:SetShown(not self.iconOnly)
		self.icon:ClearAllPoints()
		if self.iconOnly then self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
		else self.icon:SetPoint("RIGHT", self.label, "LEFT", -gap, 0) end
		if not self.iconOnly and not self.fit then self:SetWidth(opts.width) end
		size_()
	end
	b:SetLabel(opts.text)
	b.labelSet = true
	local function paint(self) Widgets.SetState(self.over, Widgets.StateOf(self)) end
	b:SetScript("OnEnter", function(self) self.hot = true; paint(self) end)
	b:SetScript("OnLeave", function(self) self.hot, self.pressed = false, false; paint(self) end)
	b:SetScript("OnMouseDown", function(self) self.pressed = true; paint(self) end)
	b:SetScript("OnMouseUp", function(self) self.pressed = false; paint(self) end)
	local setEnabled = b.SetEnabled
	local STATE = Theme.STATE
	function b:SetEnabled(enabled)
		enabled = enabled and true or false
		setEnabled(self, enabled)
		self.disabled = not enabled
		self.label:SetAlpha(enabled and 1 or STATE.disabledContent)
		if self.icon then self.icon:SetAlpha(enabled and 1 or STATE.disabledContent) end
		if self.fill then
			if enabled then Theme.Tint(self.fill, style.fill)
			else Theme.Tint(self.fill, "text-1", STATE.disabledContainer) end
		end
		if self.ring then
			if enabled then Theme.Tint(self.ring, style.ring)
			else Theme.Tint(self.ring, "text-1", STATE.disabledContainer) end
		end
		if self.glow then Theme.GlowShow(self.glow, enabled) end
		if not enabled then self.hot, self.pressed = false, false end
		paint(self)
	end
	Motion.Press(b)
	if opts.onClick and opts.confirm then
		-- "press, then Confirm" on the same button: the second click of a double click lands on Confirm a few
		-- milliseconds after the first one armed it. A click that soon after the label changed is not taken (UI-03).
		b:SetScript("OnClick", function(self, ...)
			if self.changedAt and GetTime() - self.changedAt < Widgets.CONFIRM_GUARD then return end
			return opts.onClick(self, ...)
		end)
	elseif opts.onClick then
		b:SetScript("OnClick", opts.onClick)
	end
	return b
end
-- Seconds after a confirm button's label changed during which a click is not taken (a double click, UI-03).
Widgets.CONFIRM_GUARD = 0.4

-- "Press, then Confirm" for a destructive action: the first press of `key` arms `owner` (the button says CONFIRM_BUTTON)
-- and returns false; a second press of the same key returns true. A press within CONFIRM_GUARD is a double click and does
-- not count. Pressing another key arms that one instead.
function Widgets.Confirmed(owner, key)
	local a = owner.confirmArm
	if not a or a.key ~= key then
		owner.confirmArm = { key = key, at = GetTime() }
		return false
	end
	if GetTime() - a.at < Widgets.CONFIRM_GUARD then return false end
	owner.confirmArm = nil
	return true
end
function Widgets.IsArmed(owner, key) return owner.confirmArm ~= nil and owner.confirmArm.key == key end

-- --- Icon button ------------------------------------------------------------------------------------------------------

-- An icon alone: 40 points (32 with `dense`), the icon 20 in text-2, a round state layer. opts: icon (an icon name of
-- UI/Assets.lua), dense, size, ink (a token for the icon), tooltip (translated), onClick. :SetIcon(name), :SetEnabled(bool).
function Widgets.IconButton(parent, opts)
	opts = opts or {}
	local ink = opts.ink or "text-2"
	local size = opts.size or (opts.dense and 32 or 40)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.over = Widgets.TrackState(b, Widgets.StateLayer(b, ink, { shape = "circle", layer = "BACKGROUND" }))
	b.icon = newIcon(b, opts.icon, 20, ink, "OVERLAY")
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	function b:SetIcon(name) Assets.SetIcon(self.icon, name) end
	local setEnabled = b.SetEnabled
	function b:SetEnabled(enabled)
		enabled = enabled and true or false
		setEnabled(self, enabled)
		self.icon:SetAlpha(enabled and 1 or Theme.STATE.disabledContent)
		if not enabled then self.hot, self.pressed = false, false end
		Widgets.SetState(self.over, Widgets.StateOf(self))
	end
	if opts.onClick then b:SetScript("OnClick", opts.onClick) end
	if opts.tooltip and Widgets.Tooltip then Widgets.Tooltip.Attach(b, opts.tooltip, "BOTTOM") end
	return b
end

-- --- Card -------------------------------------------------------------------------------------------------------------

Widgets.CARD_PAD = 16

-- A card: radius 12, padding 16 (`.pad`). Filled (surface-1, no outline) or outlined (`outlined`: bg with a border ring),
-- the light line of the dark themes along its top edge, a shadow only when it floats (`shadow`). `hover`: a state layer
-- of text-1 (a card that is clicked). opts: width, height, fill (token), outlined, shadow, hover.
function Widgets.Card(parent, opts)
	opts = opts or {}
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(opts.width or 200, opts.height or 100)
	c.parts = Theme.Panel(c, { radius = "medium", fill = opts.fill or (opts.outlined and "bg" or "surface-1"),
		border = opts.outlined and "border" or false, shadow = opts.shadow, highlight = true })
	c.pad = Widgets.CARD_PAD
	if opts.hover then
		c:EnableMouse(true)
		c.over = Widgets.TrackState(c, Widgets.StateLayer(c, "text-1", { shape = "medium" }), { press = false })
	end
	return c
end

-- --- Divider ----------------------------------------------------------------------------------------------------------

-- A line of one pixel in border-subtle between rows and sections; the caller anchors its two ends.
function Widgets.Divider(parent, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	Theme.Fill(t, "border-subtle")
	Theme.Crisp(t)
	t:SetHeight(Theme.Px(1, parent))
	return t
end

-- --- Badge ------------------------------------------------------------------------------------------------------------

-- "err" is the badge of Material 3 (a thing to do, a count): on-error over a solid err fill. The other tones are the
-- status labels of Accord (online, main, a version): the tone's text over its colour at 16 %. The state tones (ok, warn)
-- lie on an opaque surface-1 base, so their contrast does not depend on the surface under the badge (#495).
local BADGE_TONES = { err = "err", accent = "accent-text", ok = "ok", warn = "warn", neutral = "text-2" }
Widgets.BADGE_TONES = BADGE_TONES

-- A badge: 16 high, full shape. A count badge ("err", the default) is as wide as its text plus 4 points each side, from
-- 16 to 34; a status label has 8 points each side and no maximum. Without text it is the small badge, a dot of 6.
-- :SetBadge(text, tone) (a badge keeps the tone it last had).
function Widgets.Badge(parent, text, tone)
	local f = CreateFrame("Frame", nil, parent)
	f.fill = Theme.Slice(f, "rr_fill_8", "err", "BACKGROUND")
	f.fill:SetAllPoints(f)
	f.base = Theme.Slice(f, "rr_fill_8", "surface-1", "BACKGROUND")
	f.base:SetDrawLayer("BACKGROUND", -1)
	f.base:SetAllPoints(f)
	f.base:Hide()
	f.dot = f:CreateTexture(nil, "BACKGROUND")
	f.dot:SetTexture(Assets.textures.circle.path)
	f.dot:SetAllPoints(f)
	Theme.Tint(f.dot, "err")
	f.dot:Hide()
	f.label = Theme.NewText(f, "label-small", "on-error")
	f.label:SetPoint("CENTER", f, "CENTER", 0, 0)
	function f:SetBadge(newText, newTone)
		tone = newTone or tone or "err"
		if not BADGE_TONES[tone] then tone = "neutral" end
		local token, count = BADGE_TONES[tone], tone == "err"
		self.tone = tone
		Theme.Tint(self.fill, token, count and 1 or 0.16)
		Theme.Tint(self.dot, token)
		Theme.Text(self.label, count and "on-error" or token)
		newText = newText or ""
		self.label:SetText(newText)
		local small = newText == ""
		self.dot:SetShown(small)
		self.fill:SetShown(not small)
		self.base:SetShown(not small and (tone == "ok" or tone == "warn"))
		if small then
			self:SetSize(6, 6)
		else
			local w = max(16, self.label:GetStringWidth() + (count and 8 or 16))
			self:SetSize(count and min(34, w) or w, 16)
		end
	end
	f:SetBadge(text, tone)
	return f
end

-- --- Tabs (primary) ---------------------------------------------------------------------------------------------------

Widgets.TAB_HEIGHT = 48

-- tabs: { { id = "roster", text = "Roster", icon = "users"?, badge = "3"? }, ... }. Primary tabs of Material 3
-- (docs/specs/ui-style.md §9.6): 48 high, the active one's label (and icon) in accent-text, the others text-2, a state
-- layer over the whole tab, no box, no fill and no glow. Under the active tab's content lies the indicator: 3 high with
-- round top corners, as wide as the content less 2 points each side and at least 24, in accent; it slides to the next
-- tab in 200 ms. A divider (border) runs under the bar. A tab may carry a count badge (the requests waiting on the Bank
-- tab): the caller passes its text.
-- :Select(id), :Active(), :SetTabShown(id, bool), :SetBadge(id, text|nil), :SetNew(id, bool), :SetTabText(id, text),
-- :Layout().
-- A tab marked new has a small dot at the top right of its label, over the free space (it moves nothing); a count badge
-- takes its place. Behind More the tab's menu line says opts.newText, and More carries the dot.
-- onSelect(id) runs after a change.
-- When the tabs ask for more room than the bar has (its width less :SetReserve(points), what lies over its right end),
-- they are first drawn closer (8 points each side), then without their icons (`bar.bare`), and, if they are still too
-- many, the ones that do not fit go into a menu behind a last tab, opts.moreText, which carries the sum of their counts.
-- The active tab always stays on the bar.
-- A bar whose width is not known yet shows every tab.
-- opts.iconOnly (the pages of a section at the top, issue #755, ui-style §9.11.1): a tab with an icon shows the icon alone,
-- 48 wide (TAB_ICON), 40 (TAB_ICON_TIGHT) when the room is short; its name, with its count or the word of a new page, is
-- in the tooltip; the count and the dot sit at the icon's corner; the icon under the pointer is accent-text. The name of
-- the open tab is written after the last one in accent-text (`bar.openName`), so that the icons never move: it is the
-- first thing to go when the room is short. A tab without an icon shows its name, as without the option.
Widgets.TAB_ICON, Widgets.TAB_ICON_TIGHT, Widgets.TAB_NAME_GAP = 48, 40, 16
function Widgets.Tabs(parent, tabs, onSelect, opts)
	local iconOnly = opts ~= nil and opts.iconOnly == true
	local HEIGHT = Widgets.TAB_HEIGHT
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(HEIGHT)
	bar.buttons, bar.order, bar.hidden, bar.overflow = {}, {}, {}, {}
	bar.line = bar:CreateTexture(nil, "BORDER")
	Theme.Fill(bar.line, "border")
	bar.line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
	bar.line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
	bar.line:SetHeight(Theme.Px(1))

	-- the indicator: a frame over the tabs, a bar with two quarter circles for its top corners (3, 3, 0, 0)
	local ind = CreateFrame("Frame", nil, bar)
	ind:SetHeight(3)
	ind:SetFrameLevel((bar:GetFrameLevel() or 1) + 4)
	ind.middle = ind:CreateTexture(nil, "ARTWORK")
	Theme.Fill(ind.middle, "accent")
	ind.middle:SetPoint("TOPLEFT", ind, "TOPLEFT", 3, 0)
	ind.middle:SetPoint("BOTTOMRIGHT", ind, "BOTTOMRIGHT", -3, 0)
	local function corner(point, left, right)
		local t = ind:CreateTexture(nil, "ARTWORK")
		t:SetTexture(Assets.textures.circle.path)
		t:SetTexCoord(left, right, 0, 0.5)
		t:SetSize(3, 3)
		t:SetPoint(point, ind, point, 0, 0)
		Theme.Tint(t, "accent")
		return t
	end
	ind.left, ind.right = corner("TOPLEFT", 0, 0.5), corner("TOPRIGHT", 0.5, 1)
	ind:Hide()
	bar.indicator = ind

	local PAD, TIGHT, ICON, ICON_GAP, BADGE_GAP = 16, 8, 20, 8, 4
	if iconOnly then
		bar.openName = Theme.NewText(bar, "Tab", "accent-text")
		bar.openName:SetJustifyH("LEFT")
		if bar.openName.SetWordWrap then bar.openName:SetWordWrap(false) end
		bar.openName:Hide()
	end
	-- a tab that shows its icon and no name
	local function alone(b) return iconOnly and b.icon ~= nil end
	-- the width of a tab: its content (icon, text and the badge when it shows one) and `pad` points each side
	local function wanted(b, pad)
		if alone(b) then return pad == PAD and Widgets.TAB_ICON or Widgets.TAB_ICON_TIGHT, ICON end
		local content = b.label:GetStringWidth()
		if b.icon and not bar.bare then content = content + ICON + ICON_GAP end
		if b.badge and b.badge:IsShown() then content = content + b.badge:GetWidth() + BADGE_GAP end
		return max(64, content + 2 * pad), content
	end

	-- the dot of a tab that is new (:SetNew): not under a count badge
	local function mark(b, new)
		if new and not (b.badge and b.badge:IsShown()) then
			if not b.dot then
				b.dot = Widgets.Badge(b, "", "accent")
				b.dot:SetPoint("BOTTOMLEFT", alone(b) and b.icon or b.label, "TOPRIGHT", alone(b) and -4 or 1, -4)
			end
			b.dot:Show()
		elseif b.dot then
			b.dot:Hide()
		end
	end

	local function overflowNew()
		for _, id in ipairs(bar.overflow) do
			if bar.buttons[id].isNew then return true end
		end
		return false
	end

	local function put(b, x, pad)
		local w, content = wanted(b, pad)
		b:SetWidth(w)
		b:Show()
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x, 0)
		b.x, b.w, b.content = x, w, content
		b.label:ClearAllPoints()
		local left = (w - content) / 2
		if b.icon then
			b.icon:SetShown(not bar.bare)
			b.icon:ClearAllPoints()
			b.icon:SetPoint("LEFT", b, "LEFT", left, 0)
			if not bar.bare then left = left + ICON + ICON_GAP end
		end
		b.label:SetPoint("LEFT", b, "LEFT", left, 0)
		b.label:SetShown(not alone(b))
		if b.badge and b.badge:IsShown() then
			b.badge:ClearAllPoints()
			if alone(b) then b.badge:SetPoint("BOTTOMLEFT", b.icon, "TOPRIGHT", -8, -8)
			else b.badge:SetPoint("LEFT", b.label, "RIGHT", BADGE_GAP, 0) end
		end
		mark(b, b.isNew)
		return x + w
	end

	local function newTab(text)
		local b = CreateFrame("Button", nil, bar)
		b:SetHeight(HEIGHT)
		b.label = Theme.NewText(b, "Tab", "text-2")
		b.label:SetText(text or "")
		b.over = Widgets.TrackState(b, Widgets.StateLayer(b, "text-2"))
		return b
	end

	-- the name of a tab with its count, or with the word of a page never opened: the More menu and the tooltip say it
	local function said(b)
		local text = b.label:GetText() or b.id
		if b.count then return text .. " (" .. b.count .. ")" end
		if b.isNew and opts and opts.newText then return text .. " (" .. opts.newText .. ")" end
		return text
	end

	-- The tab that opens the menu of the ones without room; made the first time it is needed.
	local function moreButton()
		if bar.more then return bar.more end
		local more = newTab(opts and opts.moreText or "...")
		more:SetScript("OnClick", function(self)
			local items = {}
			for _, id in ipairs(bar.overflow) do
				local b = bar.buttons[id]
				items[#items + 1] = { id = id, text = said(b), icon = alone(b) and b.iconName or nil, onClick = function() b:Click() end }
			end
			Widgets.Menu.Show(self, items)
		end)
		bar.more = more
		return more
	end

	-- the count on the More tab: the counts of the tabs behind it, added up
	local function moreCount(more)
		local sum, over = 0, false
		for _, id in ipairs(bar.overflow) do
			local count = bar.buttons[id].count
			if count then
				if tonumber(count) then sum = sum + tonumber(count) else over = true end
			end
		end
		local text = (over or sum > 99) and "99+" or (sum > 0 and tostring(sum)) or nil
		if text then
			if not more.badge then more.badge = Widgets.Badge(more, text) else more.badge:SetBadge(text) end
			more.badge:Show()
		elseif more.badge then
			more.badge:Hide()
		end
	end

	local function layout()
		local ids = {}
		for _, id in ipairs(bar.order) do
			if bar.hidden[id] then bar.buttons[id]:Hide() else ids[#ids + 1] = id end
		end
		local width = bar:GetWidth() or 0
		local room = width > 0 and width - (bar.reserve or 0) or nil
		local function total(pad)
			local sum = 0
			for _, id in ipairs(ids) do sum = sum + wanted(bar.buttons[id], pad) end
			return sum
		end
		-- the room is given up in this order: the space between the tabs, then the icons, then tabs go behind More
		-- (icons alone: first the name of the open page, below; then the space; then tabs go behind More)
		bar.bare = false
		local pad = PAD
		if room and total(pad) > room then pad = TIGHT end
		if room and not iconOnly and total(pad) > room then
			bar.bare, pad = true, PAD
			if total(pad) > room then pad = TIGHT end
		end
		bar.overflow = {}
		local shown = ids
		if room and total(pad) > room then
			local more = moreButton()
			-- the More tab is measured with a count of two figures, so that a new count never pushes it over the end
			local left = room - max(64, more.label:GetStringWidth() + 2 * pad + 30)
			local active = bar.active and not bar.hidden[bar.active] and bar.buttons[bar.active]
			if active then left = left - wanted(active, pad) end
			local full = false
			shown = {}
			for _, id in ipairs(ids) do
				local need = wanted(bar.buttons[id], pad)
				if id == bar.active then
					shown[#shown + 1] = id
				elseif not full and need <= left then
					shown[#shown + 1] = id
					left = left - need
				else
					full = true
					bar.overflow[#bar.overflow + 1] = id
					bar.buttons[id]:Hide()
				end
			end
		end
		local x = 0
		for _, id in ipairs(shown) do x = put(bar.buttons[id], x, pad) end
		if #bar.overflow > 0 then
			moreCount(bar.more)
			put(bar.more, x, pad)
			mark(bar.more, overflowNew())
			x = x + (bar.more.w or 0)
		elseif bar.more then
			bar.more:Hide()
		end
		if iconOnly then
			local open = bar.active and not bar.hidden[bar.active] and bar.buttons[bar.active]
			local text = open and alone(open) and open.label:GetText() or ""
			bar.openName:SetText(text)
			local need = x + Widgets.TAB_NAME_GAP + (bar.openName:GetStringWidth() or 0)
			bar.openName:SetShown(text ~= "" and (not room or need <= room))
			bar.openName:ClearAllPoints()
			bar.openName:SetPoint("LEFT", bar, "LEFT", x + Widgets.TAB_NAME_GAP, 0)
		end
	end

	-- puts the indicator under the active tab; from `fromX` (its old place) it slides there, otherwise it appears
	local function place(fromX, fromW, changed)
		local b = bar.active and bar.buttons[bar.active]
		if not b or bar.hidden[bar.active] or not b.x then
			ind:Hide(); bar.ix, bar.iw = nil, nil
			return
		end
		local w = max(24, b.content - 4)
		local x = b.x + (b.w - w) / 2
		local barW = bar:GetWidth() or 0
		local function rest(px, pw)
			ind:ClearAllPoints()
			ind:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", px, 0)
			ind:SetWidth(pw)
			bar.ix, bar.iw, bar.ixBarW = px, pw, barW
		end
		-- slide only from a place measured in the SAME layout, and not over a slide still running: an old place from
		-- another width of the bar (the window resized, tabs moved into More, the first open) sent the indicator far
		-- away, even outside the window, before it came back (found in game, 2026-11-27)
		local sameLayout = bar.ixBarW == barW and fromX ~= nil and fromX >= 0 and (barW <= 0 or fromX <= barW)   -- 0: width unknown yet
		if fromX and ind:IsShown() and changed and sameLayout and not ind.sliding then
			rest(fromX, fromW or w)
			ind.sliding = true
			local started = Motion.Slide(ind, x - fromX, 0, Motion.BASE, function() ind.sliding = nil rest(x, w) end)   -- 200 ms
			if not started then ind.sliding = nil end
		else
			if ind.sliding then Motion.Stop(ind) ind.sliding = nil end
			rest(x, w)
			local wasShown = ind:IsShown()
			ind:Show()
			if changed and not wasShown then Motion.FadeIn(ind, Motion.BASE) end
		end
	end

	local function paintTab(b)
		local ink = (b.id == bar.active or (alone(b) and b.hot)) and "accent-text" or "text-2"
		Theme.Text(b.label, ink)
		Widgets.SetStateColor(b.over, ink)
		if b.icon then
			-- the chosen view's icon is the filled one (docs/specs/ui-style.md §9.10)
			Assets.SetIcon(b.icon, b.iconName, b.id == bar.active)
			Theme.Tint(b.icon, ink)
		end
	end
	local function paint()
		for _, b in pairs(bar.buttons) do paintTab(b) end
	end
	bar.Paint = paint

	function bar:Select(id)
		if not self.buttons[id] or self.hidden[id] then return false end
		local changed = self.active ~= id
		local fromX, fromW = self.ix, self.iw
		self.active = id
		paint(); layout(); place(fromX, fromW, changed)
		if changed and onSelect then onSelect(id) end
		return true
	end
	function bar:Active() return self.active end
	function bar:SetTabShown(id, shown)
		self.hidden[id] = not shown or nil
		if not shown and self.active == id then
			for _, other in ipairs(self.order) do
				if not self.hidden[other] then self:Select(other) break end
			end
		end
		layout(); place(nil, nil, false)
	end
	-- The count badge of a tab: `text` is what the caller wants to show ("3"); nil or "" takes the badge away. It is
	-- always the badge of Material 3 (err).
	function bar:SetBadge(id, text)
		local b = self.buttons[id]
		if not b then return false end
		b.count = (text ~= nil and text ~= "") and tostring(text) or nil
		if text == nil or text == "" then
			if b.badge then b.badge:Hide() end
		else
			if not b.badge then b.badge = Widgets.Badge(b, text) else b.badge:SetBadge(text) end
			b.badge:Show()
		end
		layout(); place(nil, nil, false)
		return true
	end
	function bar:SetNew(id, new)
		local b = self.buttons[id]
		if not b then return false end
		b.isNew = new and true or nil
		mark(b, b.isNew)
		if self.more and self.more:IsShown() then mark(self.more, overflowNew()) end
		return true
	end
	function bar:SetTabText(id, text)
		local b = self.buttons[id]
		if not b then return false end
		b.label:SetText(text or "")
		layout(); place(nil, nil, false)
		return true
	end
	function bar:Layout() layout(); place(nil, nil, false) end
	-- The points at the right end of the bar that the tabs leave free.
	function bar:SetReserve(points)
		self.reserve = points or 0
		self:Layout()
	end
	bar:SetScript("OnSizeChanged", function(self) self:Layout() end)

	for _, t in ipairs(tabs) do
		local b = newTab(t.text)
		b.id = t.id
		if t.icon and Assets.IconCoords(t.icon) then
			b.icon, b.iconName = newIcon(b, t.icon, ICON, "text-2"), t.icon
		end
		b:SetScript("OnClick", function() bar:Select(t.id) end)
		if alone(b) then
			b:HookScript("OnEnter", paintTab)
			b:HookScript("OnLeave", paintTab)
			if Widgets.Tooltip then Widgets.Tooltip.Attach(b, said, "BOTTOM") end
		end
		bar.buttons[t.id] = b
		bar.order[#bar.order + 1] = t.id
		if t.badge ~= nil and t.badge ~= "" then
			b.count = tostring(t.badge)
			b.badge = Widgets.Badge(b, t.badge)
		end
	end
	layout()
	return bar
end

-- --- Segmented buttons ------------------------------------------------------------------------------------------------

-- items: { { id, text } }, 2 to 5 exclusive choices (docs/specs/ui-style.md §9.6): segments side by side in one
-- outline of 1 point (outline) with the full shape, a divider between two of them; the chosen one is filled with
-- control-active and shows a check before its label (both surface-1, #437), the others are text-1. At least
-- 12 points each side of a label, the check 18 and 8 from it; a segment keeps the room of the check, so nothing moves
-- when the choice changes. 32 high (the dense size: Accord's segmented buttons sit in toolbars, pagers and forms),
-- 40 with opts.dense = false. :Select(id), :Active(), :Clear(), :SetEnabled(bool), :SetItemText(id, text).
-- onSelect(id) runs after a change.
-- One silhouette (#440): the outline, the chosen fill and the state layer all close an end of the row with the same half
-- circle (circle, circle_ring_<height>); never a 9-slice, whose corners the client draws squarer.
function Widgets.Segmented(parent, items, onSelect, opts)
	local height = (opts and opts.dense == false) and 40 or 32
	local half = height / 2
	local CHECK, GAP, PAD = 18, 8, 12
	local seg = CreateFrame("Frame", nil, parent)
	seg:SetHeight(height)
	seg.buttons, seg.order = {}, {}
	-- the outline lies over the segments, so their fills never cover it
	seg.edge = CreateFrame("Frame", nil, seg)
	seg.edge:SetAllPoints(seg)
	seg.edge:SetFrameLevel((seg:GetFrameLevel() or 1) + 5)
	-- the outline: a half ring at each end and a line above and below between them
	seg.ring = {}
	local function halfShape(owner, key, point, layer)
		local t = owner:CreateTexture(nil, layer)
		t:SetTexture(Assets.textures[key].path)
		t:SetTexCoord(point == "LEFT" and 0 or 0.5, point == "LEFT" and 0.5 or 1, 0, 1)
		t:SetSize(half, height)
		t:SetPoint(point, owner, point, 0, 0)
		t._asset = key
		return t
	end
	for _, point in ipairs({ "LEFT", "RIGHT" }) do
		seg.ring[#seg.ring + 1] = halfShape(seg.edge, "circle_ring_" .. height, point, "BORDER")
	end
	for _, side in ipairs({ "TOP", "BOTTOM" }) do
		local line = Theme.Flat(seg.edge, nil, "BORDER")
		Theme.Crisp(line)
		line:SetPoint(side .. "LEFT", seg.edge, side .. "LEFT", half, 0)
		line:SetPoint(side .. "RIGHT", seg.edge, side .. "RIGHT", -half, 0)
		line:SetHeight(1)   -- 1 point, the width of the half rings
		seg.ring[#seg.ring + 1] = line
	end

	local function paint()
		local off = seg.enabled == false
		for id, b in pairs(seg.buttons) do
			local on = id == seg.active
			local ink = on and "surface-1" or "text-1"
			for _, part in ipairs(b.selection) do
				local paintPart = part == b.middle and Theme.Fill or Theme.Tint
				if off then paintPart(part, "text-1", Theme.STATE.disabledContainer) else paintPart(part, "control-active") end
				part:SetShown(on)
			end
			Theme.Text(b.label, off and "text-1" or ink)
			b.label:SetAlpha(off and Theme.STATE.disabledContent or 1)
			Theme.Tint(b.check, off and "text-1" or "surface-1")
			b.label:ClearAllPoints()
			b.label:SetPoint("CENTER", b, "CENTER", on and (CHECK + GAP) / 2 or 0, 0)
			b.check:SetShown(on)
			b.check:SetAlpha(off and Theme.STATE.disabledContent or 1)
			for _, part in ipairs(b.overs) do Widgets.SetStateColor(part, ink) end
		end
		for _, part in ipairs(seg.ring) do
			if off then Theme.Tint(part, "text-1", Theme.STATE.disabledContainer) else Theme.Tint(part, "outline") end
		end
	end

	function seg:Select(id)
		if not self.buttons[id] then return false end
		local changed = self.active ~= id
		self.active = id
		paint()
		if changed and onSelect then onSelect(id) end
		return true
	end
	function seg:Active() return self.active end
	-- No segment selected.
	function seg:Clear()
		self.active = nil
		paint()
	end
	-- Locked: the segments stop answering clicks and dim; the selection stays visible.
	function seg:SetEnabled(enabled)
		self.enabled = enabled ~= false
		for _, b in pairs(self.buttons) do
			b:SetEnabled(self.enabled)
			if not self.enabled then b.hot, b.pressed = false, false end
			for _, part in ipairs(b.overs) do Widgets.SetState(part, Widgets.StateOf(b)) end
		end
		paint()
	end

	local function widthOf(b) return max(48, b.label:GetStringWidth() + 2 * PAD + CHECK + GAP) end
	local function row()
		local x = 0
		for _, id in ipairs(seg.order) do
			local b = seg.buttons[id]
			b:SetWidth(widthOf(b))
			b:ClearAllPoints()
			b:SetPoint("LEFT", seg, "LEFT", x, 0)
			x = x + b:GetWidth()
		end
		seg:SetWidth(x)
	end

	for i, item in ipairs(items) do
		local first, last = i == 1, i == #items
		local b = CreateFrame("Button", nil, seg)
		b:SetHeight(height)
		-- the chosen segment's fill: a flat middle, closed by a half circle at an end of the row
		b.selection = {}
		local function shape(layer, parts)
			if first then parts[#parts + 1] = halfShape(b, "circle", "LEFT", layer) end
			if last then parts[#parts + 1] = halfShape(b, "circle", "RIGHT", layer) end
			local flat = b:CreateTexture(nil, layer)
			flat:SetPoint("TOPLEFT", b, "TOPLEFT", first and half or 0, 0)
			flat:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", last and -half or 0, 0)
			parts[#parts + 1] = flat
			return flat
		end
		b.middle = shape("BACKGROUND", b.selection)
		-- the state layer in the same pieces: b.over is the flat middle, b.overs all of them
		b.overs = {}
		b.over = shape("ARTWORK", b.overs)
		for _, part in ipairs(b.overs) do
			if part == b.over then Theme.Fill(part, "text-1") else Theme.Ink(part, "text-1") end
			part:SetAlpha(0)
			part._stateToken, part._stateFade, part._sliced = "text-1", true, part ~= b.over
		end
		local function layers(self)
			for _, part in ipairs(self.overs) do Widgets.SetState(part, Widgets.StateOf(self)) end
		end
		b:HookScript("OnEnter", function(self) self.hot = true; layers(self) end)
		b:HookScript("OnLeave", function(self) self.hot, self.pressed = false, false; layers(self) end)
		b:HookScript("OnMouseDown", function(self) self.pressed = true; layers(self) end)
		b:HookScript("OnMouseUp", function(self) self.pressed = false; layers(self) end)
		if not first then
			b.divider = b:CreateTexture(nil, "OVERLAY")
			Theme.Fill(b.divider, "outline")
			b.divider:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
			b.divider:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
			b.divider:SetWidth(Theme.Px(1))
		end
		b.label = Theme.NewText(b, "label-large", "text-1")
		b.label:SetText(item.text or "")
		b.check = newIcon(b, "check", CHECK, "surface-1", "OVERLAY")
		b.check:SetPoint("RIGHT", b.label, "LEFT", -GAP, 0)
		b:SetScript("OnClick", function() seg:Select(item.id) end)
		seg.buttons[item.id] = b
		seg.order[#seg.order + 1] = item.id
	end
	row()
	paint()
	-- A new text for a segment (a count on a page's name): the segments move to make room.
	function seg:SetItemText(id, text)
		local b = self.buttons[id]
		if not b then return false end
		b.label:SetText(text or "")
		row()
		return true
	end
	return seg
end

-- --- Chip (filter) ----------------------------------------------------------------------------------------------------

-- A filter of a page (#390, owner 2026-12-02; docs/specs/ui-style.md §9.6): a CHECK-STYLE toggle, no fill and no border.
-- A square box of 18 at the left (8 from the edge): off, a flat outline of 2 in `text-3` (text-2 under the mouse, #436);
-- on, filled in `control-active` (the teal of the active controls, #437) with a tick in `surface-1`. Then the icon, if
-- any (18, 6 after the box; filled when on), and the label (label large): text-2 off, `control-active` on. The box is always there, so
-- the width never changes with the state (a row of filters does not move at each click). 32 high; hover is a state
-- layer in the label's colour behind the whole toggle (8 %); disabled, the content is at 38 %.
-- opts.style = "chip" keeps the filter chip, for a choice of one (Widgets.ChipRow) and a real tag: a flat square box
-- (#436); off, an outline of 1 in `outline` and the label in text-2, 16 points each side; selected, control-active, no
-- outline, a check of 18 at the left (8 from the edge, 8 from the label) and the label in surface-1; the chip grows by the
-- check and calls onResize(chip). With an icon it has it at the left in both states (filled when selected, no check, the
-- width stays). With opts.filled the icon is the filled one in both states (the Groups pages; a role's icon always is).
-- With opts.round the chip is a circle as wide as it is high (always the chip style), with only the icon in its middle,
-- or only the text without one (the caller gives an icon chip its name in a tooltip); no check, the width never changes.
-- opts: style ("check" by default, "chip"), round, text, icon (a name of UI/Assets.lua), filled, onClick(chip), onResize(chip)
-- (also settable as chip.onResize), height, font (a Theme font id or role). :SetSelected(bool), :IsSelected(),
-- :SetLabel(text), :SetEnabled(bool), :SetPicture(texture). `.style` says which look it has.
Widgets.CHECK_CHIP = { box = 18, edge = 8, gap = 6, label = 8, after = 12, tick = 14 }
-- With opts.hue = { r, g, b } (issue #382: the role buttons in the game's role colours) the chip is always of the chip
-- style and always has its fill in that colour, no ring: dim while off (Widgets.HUE_OFF), lit while selected
-- (Widgets.HUE_ON), faint when disabled; the icon is text-1 while off and white on the lit fill. The icon stays the cue
-- that does not need the colour.
Widgets.HUE_OFF, Widgets.HUE_ON, Widgets.HUE_DISABLED = 0.28, 1, 0.1
function Widgets.Chip(parent, opts)
	opts = opts or {}
	local c = CreateFrame("Button", nil, parent)
	c:SetHeight(opts.height or 32)
	c.onResize = opts.onResize
	local radius = opts.round and Widgets.FullRadius(opts.height or 32) or 8
	c.round = opts.round == true
	c.style = (c.round or opts.style == "chip" or opts.hue ~= nil) and "chip" or "check"   -- a role colour: a chip
	local boxed = c.style == "check"
	local K = Widgets.CHECK_CHIP
	if c.round then c:SetWidth(opts.height or 32) end
	-- a round chip is a circle; every other one is a flat square box (#436)
	if c.round then c.fill = Theme.Slice(c, "rr_fill_" .. radius, "control-active", "BACKGROUND")
	else c.fill = Theme.Flat(c, "control-active") end
	c.fill:SetAllPoints(c)
	c.hue = opts.hue
	if c.hue then
		-- the role's own colour, set after the theme's token on every Apply
		Theme.Call(c.fill, function(region)
			local alpha = not c:IsEnabled() and Widgets.HUE_DISABLED or (c.selected and Widgets.HUE_ON or Widgets.HUE_OFF)
			region:SetVertexColor(c.hue[1], c.hue[2], c.hue[3], alpha)
		end)
	end
	if c.round then c.ring = Theme.Slice(c, "rr_ring_" .. radius, "outline", "BORDER")
	else c.ring = Theme.Outline(c, "outline") end
	c.ring:SetAllPoints(c)
	c.over = Widgets.StateLayer(c, "text-2", { shape = c.round and "circle" or nil, fade = false })
	c.check = newIcon(c, "check", 18, "surface-1", "OVERLAY")
	c.check:SetPoint("LEFT", c, "LEFT", 8, 0)
	local iconAt = 8
	if boxed then
		c.fill:Hide(); c.ring:Hide(); c.check:Hide()
		c.boxRing = Theme.Outline(c, "text-3", { points = 2, layer = "ARTWORK" })
		c.boxRing:SetSize(K.box, K.box)
		c.boxRing:SetPoint("LEFT", c, "LEFT", K.edge, 0)
		c.boxFill = Theme.Flat(c, "control-active", "ARTWORK")
		c.boxFill:SetSize(K.box, K.box)
		c.boxFill:SetPoint("LEFT", c, "LEFT", K.edge, 0)
		c.tick = newIcon(c, "check", K.tick, "surface-1", "OVERLAY")
		c.tick:SetPoint("CENTER", c.boxFill, "CENTER", 0, 0)
		iconAt = K.edge + K.box + K.gap
	end
	if opts.icon then
		c.iconName = opts.icon
		c.icon = newIcon(c, opts.icon, 18, "text-2", "OVERLAY")
		c.icon:SetPoint("LEFT", c, "LEFT", iconAt, 0)
	end
	if c.hue and c.icon then
		Theme.Call(c.icon, function(region) if c.selected then region:SetVertexColor(1, 1, 1, 1) end end)   -- theme-ok: white on the role's colour
	end
	c.label = Theme.NewText(c, opts.font or "label-large", "text-2")
	if c.round then
		if c.icon then
			c.icon:ClearAllPoints()
			c.icon:SetPoint("CENTER", c, "CENTER", 0, 0)
			c.label:Hide()
		end
		c.label:SetPoint("CENTER", c, "CENTER", 0, 0)
	end
	-- where the label starts
	local function lead(self)
		if boxed then
			local x = K.edge + K.box + K.label
			if self.icon or self.picture then x = K.edge + K.box + K.gap + 18 + K.label end
			return x
		end
		return (self.icon or self.picture or self.selected) and (8 + 18 + 8) or 16
	end
	function c:Fit()
		if self.round then return end
		local x = lead(self)
		self.label:ClearAllPoints()
		self.label:SetPoint("LEFT", self, "LEFT", x, 0)
		local w = max(32, x + self.label:GetStringWidth() + (boxed and K.after or 16))
		if w ~= self.fitted then
			local had = self.fitted ~= nil
			self.fitted = w
			self:SetWidth(w)
			if had and self.onResize then self.onResize(self) end
		end
	end
	function c:Paint()
		local off, on = not self:IsEnabled(), self.selected == true
		local content = off and Theme.STATE.disabledContent or 1
		local ink
		if boxed then
			ink = on and "control-active" or "text-2"
			if off then Theme.Tint(self.boxRing, "text-3") else Theme.Tint(self.boxRing, self.hot and "text-2" or "text-3") end
			self.boxRing:SetShown(not on)
			self.boxFill:SetShown(on)
			self.tick:SetShown(on)
			self.boxRing:SetAlpha(content); self.boxFill:SetAlpha(content); self.tick:SetAlpha(content)
		else
			ink = on and (off and "text-1" or "surface-1") or "text-2"
			if off then
				Theme.Tint(self.fill, "text-1", Theme.STATE.disabledContainer)
				Theme.Tint(self.ring, "text-1", Theme.STATE.disabledContainer)
			else
				Theme.Tint(self.fill, "control-active")
				Theme.Tint(self.ring, "outline")
			end
			self.fill:SetShown(on)
			self.ring:SetShown(not on)
			Theme.Tint(self.check, off and "text-1" or "surface-1")
			self.check:SetShown(on and not self.icon and not self.picture and not self.round)
			self.check:SetAlpha(content)
		end
		if self.hue then
			-- always filled in the hue; the selected one lit, with a white icon
			ink = "text-1"
			local alpha = off and Widgets.HUE_DISABLED or (on and Widgets.HUE_ON or Widgets.HUE_OFF)
			self.fill:SetVertexColor(self.hue[1], self.hue[2], self.hue[3], alpha)
			self.fill:Show()
			self.ring:Hide()
		end
		if self.art then
			self.art:SetShown(self.picture ~= nil)
			self.art:SetAlpha(content)
		end
		if self.icon then
			Assets.SetIcon(self.icon, self.iconName, opts.filled or on)
			if self.hue and on then
				self.icon:SetVertexColor(1, 1, 1, 1)   -- theme-ok: white on the lit fill (also after a theme's Apply, above)
			else
				Theme.Tint(self.icon, ink)
			end
			self.icon:SetAlpha(content)
		end
		Theme.Text(self.label, ink)
		self.label:SetAlpha(content)
		Widgets.SetStateColor(self.over, ink)
		Widgets.SetState(self.over, Widgets.StateOf(self))
	end
	function c:SetLabel(text)
		self.label:SetText(text or "")
		self:Fit()
	end
	-- A picture of the game in place of an icon (a spec's icon, M18.8): a file id or a path, nil for none.
	function c:SetPicture(texture)
		if texture and not self.art then
			self.art = self:CreateTexture(nil, "OVERLAY")
			self.art:SetSize(18, 18)
			self.art:SetPoint("LEFT", self, "LEFT", iconAt, 0)
		end
		self.picture = texture
		if self.art and texture then
			self.art:SetTexture(texture)
			self.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		end
		self:Paint()
		self:Fit()
	end
	function c:SetSelected(selected)
		self.selected = selected and true or false
		self:Paint()
		self:Fit()
	end
	function c:IsSelected() return self.selected == true end
	local setEnabled = c.SetEnabled
	function c:SetEnabled(enabled)
		setEnabled(self, enabled and true or false)
		if not enabled then self.hot, self.pressed = false, false end
		self:Paint()
	end
	c:SetScript("OnEnter", function(self) if self:IsEnabled() then self.hot = true; self:Paint() end end)
	c:SetScript("OnLeave", function(self) self.hot, self.pressed = false, false; self:Paint() end)
	c:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.pressed = true; self:Paint() end end)
	c:SetScript("OnMouseUp", function(self) self.pressed = false; self:Paint() end)
	if opts.onClick then c:SetScript("OnClick", function(self) if self:IsEnabled() then opts.onClick(self) end end) end
	c:SetLabel(opts.text)
	c:Paint()
	return c
end

-- --- TitleBar ---------------------------------------------------------------------------------------------------------

-- The window's title bar: 52 pt, surface-1, round logo, the title in the display face (the one text glow of the view),
-- a mono subtitle and the close button (`.close`, a dense icon button: the caller anchors its own buttons to the left
-- of it). opts: title, subtitle, closeLabel (the tooltip of the close button, translated), onClose.
function Widgets.TitleBar(parent, opts)
	opts = opts or {}
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(52)
	bar.fill = Theme.Slice(bar, "rr_fill_12", "surface-1", "BACKGROUND")
	bar.fill:SetAllPoints(bar)
	bar.line = Widgets.Divider(bar, "BORDER")
	bar.line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 12, 0)
	bar.line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -12, 0)

	bar.logoGlow = Theme.Glow(bar, "glow_s", "accent", { layer = "ARTWORK", alpha = 0.35 })
	bar.logoGlow:SetSize(64, 64)
	bar.logoGlow:SetPoint("LEFT", bar, "LEFT", 6, 0)
	bar.logo = bar:CreateTexture(nil, "OVERLAY")
	bar.logo:SetTexture(Assets.logos.logo_64.path)
	bar.logo:SetSize(32, 32)
	bar.logo:SetPoint("LEFT", bar, "LEFT", 20, 0)
	if bar.logo.SetMaskTexture then bar.logo:SetMaskTexture(Assets.textures.circle.path) end

	bar.title = Theme.NewText(bar, "Display", "text-1")
	bar.title:SetPoint("TOPLEFT", bar, "TOPLEFT", 64, -9)
	bar.title:SetText(opts.title or "")
	-- the text glow of the site's title (approximated: a coloured shadow of the font and a soft glow behind it)
	Theme.TextGlow(bar.title, "accent")
	bar.titleGlow = Theme.Glow(bar, "glow_l", "accent", { layer = "ARTWORK", alpha = 0.16 })
	bar.titleGlow:SetPoint("TOPLEFT", bar.title, "TOPLEFT", -26, 18)
	bar.titleGlow:SetPoint("BOTTOMRIGHT", bar.title, "BOTTOMRIGHT", 26, -18)
	bar.subtitle = Theme.NewText(bar, "MonoSmall", "text-3")
	bar.subtitle:SetPoint("TOPLEFT", bar.title, "BOTTOMLEFT", 0, -3)
	bar.subtitle:SetText(opts.subtitle or "")

	bar.close = Widgets.IconButton(bar, { icon = "cross", dense = true, onClick = opts.onClose, tooltip = opts.closeLabel })
	bar.close:SetPoint("RIGHT", bar, "RIGHT", -12, 0)
	return bar
end

-- --- Dialog -----------------------------------------------------------------------------------------------------------

Widgets.DIALOG = { minWidth = 280, pad = 24, gap = 8 }

-- A modal base: a dark veil (scrim; no blur: the engine cannot) over `parent` with a centred card on the DIALOG strata:
-- surface-3, radius 28, a shadow, 24 points of padding (docs/specs/ui-style.md §9.6). It enters with Motion.Rise (alpha
-- and a 16 pt rise, 320 ms). Esc closes it (it is added to UISpecialFrames under `name`).
-- opts: width (420, at least 280), height (220). :Open(), :Close(), .card, .content (the card: the caller adds its own
-- children). :SetTitle(text) puts a title large at the top; :SetActions({ button, ... }) places the buttons of the
-- bottom right, 8 points apart, in the order given (the last one is the rightmost). On the screen (no parent, or
-- UIParent) it follows the interface size, and shrinks if its card would not fit (Theme.ScalePopup, #457); inside
-- another frame it inherits that frame's scale.
function Widgets.Dialog(parent, name, opts)
	opts = opts or {}
	local D = Widgets.DIALOG
	local d = CreateFrame("Frame", name, parent or UIParent)
	d:SetAllPoints(parent or UIParent)
	d:SetFrameStrata("DIALOG")
	d:EnableMouse(true)   -- the veil swallows clicks
	if d.EnableMouseWheel then d:EnableMouseWheel(true) end   -- and the wheel: the list under it does not scroll (UI-01)
	d:SetScript("OnMouseWheel", function() end)
	d.veil = d:CreateTexture(nil, "BACKGROUND")
	Theme.Fill(d.veil, "scrim")
	d.veil:SetAllPoints(d)
	d.card = CreateFrame("Frame", nil, d)
	d.card:SetSize(max(D.minWidth, opts.width or 420), opts.height or 220)
	d.card:SetPoint("CENTER", d, "CENTER", 0, 0)
	d.card.parts = Theme.Panel(d.card, { radius = "extra-large", fill = "surface-3", border = false, shadow = true })
	d.content = d.card
	if parent == nil or parent == UIParent then
		-- the veil is anchored to the screen's corners: it still covers all of it at any scale
		Theme.ScalePopup(d, function() return d.card:GetWidth(), d.card:GetHeight() end)
		d.card:HookScript("OnSizeChanged", function() Theme.ApplyPopupScale(d) end)
	end
	d:Hide()
	closeOnEscape(name)
	-- the first Esc closes the dialog alone (UI-01); a caller that sets its own OnShow still gets this from :Open()
	if name then d:SetScript("OnShow", function(self) Widgets.HoldEscape(self, name) end) end
	function d:SetTitle(text)
		if not self.title then
			self.title = Theme.NewText(self.card, "title-large", "text-1")
			self.title:SetJustifyH("LEFT")
			self.title:SetPoint("TOPLEFT", self.card, "TOPLEFT", D.pad, -D.pad)
			self.title:SetPoint("TOPRIGHT", self.card, "TOPRIGHT", -D.pad, -D.pad)
		end
		self.title:SetText(text or "")
		return self.title
	end
	function d:SetActions(buttons)
		local last
		for i = #buttons, 1, -1 do
			local b = buttons[i]
			b:ClearAllPoints()
			if last then b:SetPoint("RIGHT", last, "LEFT", -D.gap, 0)
			else b:SetPoint("BOTTOMRIGHT", self.card, "BOTTOMRIGHT", -D.pad, D.pad) end
			last = b
		end
	end
	-- the card rises 16 points while it fades in, 320 ms, the veil fades in 200 ms (both at once with animations off)
	function d:Open()
		Theme.ApplyPopupScale(self)   -- the card may have another size than the last time
		self:Show()
		if self.Raise then self:Raise() end   -- over a dialog opened before it
		if name then Widgets.HoldEscape(self, name) end
		Motion.FadeIn(self.veil, Motion.BASE)
		Motion.Rise(self.card, 16, Motion.SLOW)
	end
	function d:Close() self:Hide() end
	return d
end

-- --- Side sheet -------------------------------------------------------------------------------------------------------

Widgets.SIDE_SHEET = { width = 400, pad = 24, densePad = 16, header = 72 }

-- The detail of one item beside a list (docs/specs/ui-style.md §9.6): surface-1, radius 16, a shadow, at most 400 wide,
-- a header of 72 with the title (title large), a subtitle and a close icon button; padding 24 (16 dense).
-- opts: name (a global name, for UISpecialFrames), width (400), height, pad, indent (room before the title, for a mark), onClose, closeLabel (the close button's
-- tooltip, translated). Fields .title, .subtitle,
-- .close, .pad, .header. :SetPad(pad) places the header again; :SetTitleEnd(points) is what the title leaves free at the
-- right (the close button, or a caller's own button).
function Widgets.SideSheet(parent, opts)
	opts = opts or {}
	local S = Widgets.SIDE_SHEET
	local f = CreateFrame("Frame", opts.name, parent)
	f:SetSize(min(opts.width or S.width, S.width), opts.height or 200)
	f.parts = Theme.Panel(f, { radius = "large", fill = "surface-1", border = false, shadow = true })
	f.header, f.indent = S.header, opts.indent or 0
	f.title = Theme.NewText(f, "title-large", "text-1")
	f.title:SetJustifyH("LEFT")
	if f.title.SetWordWrap then f.title:SetWordWrap(false) end
	f.subtitle = Theme.NewText(f, "body-small", "text-2")
	f.subtitle:SetJustifyH("LEFT")
	f.close = Widgets.IconButton(f, { icon = "cross", dense = true, onClick = opts.onClose, tooltip = opts.closeLabel })
	function f:SetTitleEnd(points)
		self.title:ClearAllPoints()
		self.title:SetPoint("TOPLEFT", self, "TOPLEFT", self.pad + self.indent, -16)
		self.title:SetPoint("RIGHT", self, "RIGHT", -points, 0)
	end
	function f:SetPad(pad)
		self.pad = pad
		self:SetTitleEnd(pad + 32)
		self.subtitle:ClearAllPoints()
		self.subtitle:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -4)
		self.subtitle:SetPoint("RIGHT", self, "RIGHT", -pad, 0)
		self.close:ClearAllPoints()
		self.close:SetPoint("TOPRIGHT", self, "TOPRIGHT", -(pad - 8), -(S.header - 32) / 2)
	end
	f:SetPad(opts.pad or S.pad)
	return f
end

-- --- Keyboard in forms ------------------------------------------------------------------------------------------------

-- Tab, Shift+Tab and Enter in a dialog or a form (#494, review A-03; docs/specs/ui-style.md §9.19). A form declares once
-- its fields in the order Tab takes them and its default button:
--   Widgets.FormKeys({ d.title, d.edit, d.days }, d.ok)
-- A field is a Widgets.EditBox, a box with `.edit`, or an edit box itself. Tab goes to the next field that shows and is
-- enabled, Shift+Tab to the one before, and both go round; a field scrolled out of a scroll frame is brought into view
-- (a frame with `.onReveal` is told). Enter in a single-line field clicks the default button, or does nothing while that
-- button is off or hidden; a text of several lines keeps Enter as a new line. `default` is a button, a function(edit)
-- that answers the button of the moment (nil: Enter does what the field did without a default), or nil (Tab only).
-- Esc is not touched. Widgets.DefaultButton(field, button) gives one field another button.

-- Enter with a default button. Returns whether it was taken, also when the button is off and nothing happens.
local function pressDefault(edit)
	local button = edit.formDefault
	if type(button) == "function" then button = button(edit) end
	if not button then return false end
	if button:IsVisible() and button:IsEnabled() then
		edit:ClearFocus()
		button:Click()
	end
	return true
end

local function editOf(field) return field.edit or field end
local function multiLine(edit) return edit.IsMultiLine ~= nil and edit:IsMultiLine() end

-- Scrolls the nearest scroll frame around `field` the least that shows it.
local function reveal(field)
	local frame = field
	-- a text of several lines is the child of its own scroll frame: what must show is the box around that
	if not field.edit and multiLine(field) then
		frame = field:GetParent()
		if frame:GetObjectType() == "ScrollFrame" then frame = frame:GetParent() end
	end
	local top, bottom = frame:GetTop(), frame:GetBottom()
	if not (top and bottom) then return end
	local scroll = frame:GetParent()
	while scroll and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
	if not scroll then return end
	local high, low = scroll:GetTop(), scroll:GetBottom()
	if not (high and low) then return end
	local at = scroll:GetVerticalScroll() or 0
	local to = at
	if top > high then to = max(0, at - (top - high))
	elseif bottom < low then to = at + min(low - bottom, high - top) end
	if to ~= at then
		scroll:SetVerticalScroll(to)
		if scroll.onReveal then scroll.onReveal() end
	end
end

local function nextField(order, edit, back)
	local from
	for i, field in ipairs(order) do
		if editOf(field) == edit then from = i end
	end
	if not from then return end
	local n = #order
	for k = 1, n - 1 do
		local field = order[(from - 1 + (back and -k or k)) % n + 1]
		local target = editOf(field)
		if target:IsVisible() and (not target.IsEnabled or target:IsEnabled()) then
			target:SetFocus()
			reveal(field)
			return
		end
	end
end

function Widgets.DefaultButton(field, button)
	local edit = editOf(field)
	if multiLine(edit) then return end
	edit.formDefault = button
	-- a Widgets.EditBox already asks for its default button; any other box is taught to
	if edit.takesDefault then return end
	edit.takesDefault = true
	local before = edit:GetScript("OnEnterPressed")
	edit:SetScript("OnEnterPressed", function(self, ...)
		if not pressDefault(self) and before then before(self, ...) end
	end)
end

function Widgets.FormKeys(fields, default)
	local order = {}
	for i, field in ipairs(fields) do order[i] = field end
	for _, field in ipairs(order) do
		editOf(field):SetScript("OnTabPressed", function(self) nextField(order, self, ns.Compat.ShiftDown()) end)
		if default then Widgets.DefaultButton(field, default) end
	end
	return order
end

-- --- EditBox ----------------------------------------------------------------------------------------------------------

-- A one-line text field (docs/specs/ui-style.md §9.6): 40 high (36 with `dense`), a flat square box (#436): surface-2 with
-- an outline of 1 point (outline; text-2 under the mouse), 2 points of control-active while it has the keyboard. opts: width, height, dense, maxLetters,
-- maxBytes (a limit in bytes, cut at a whole character: for a value the data checks with #text),
-- placeholder (text-3, shown while the field is empty and not focused), onChange(text, user) after every edit,
-- onEnter(text) (not called while the field has a default button, Widgets.FormKeys). :GetText(), :SetText(text), :Clear(), :SetPlaceholder(text), :SetFocus(), :ClearFocus(),
-- :SetEnabled(bool) (the text at 38 %, the outline at 12 % of text-1). The edit box itself is `.edit`.
-- opts.search: a search field: a magnifier at the left and, while there is text, a cross (opts.clearLabel in its
-- tooltip) that empties it and calls onChange("", true).
function Widgets.EditBox(parent, opts)
	opts = opts or {}
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(opts.width or 120, opts.height or (opts.dense and Widgets.HEIGHT.dense or Widgets.HEIGHT.button))
	f.fill = Theme.Flat(f, "surface-2")
	f.fill:SetAllPoints(f)
	f.ring = Theme.Outline(f, "outline")
	f.ring:SetAllPoints(f)
	f.focusRing = Theme.Outline(f, "control-active", { points = 2 })
	f.focusRing:SetAllPoints(f)
	f.focusRing:Hide()
	f.enabled = true
	local e = CreateFrame("EditBox", nil, f)
	local left, right = opts.search and 34 or 12, opts.search and 34 or 12
	e:SetPoint("TOPLEFT", f, "TOPLEFT", left, -2)
	e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -right, 2)
	e:SetAutoFocus(false)
	if Theme.fontObjects.Body then e:SetFontObject(Theme.fontObjects.Body) end
	if opts.maxLetters then e:SetMaxLetters(opts.maxLetters) end
	f.maxBytes = opts.maxBytes   -- a limit in bytes, like the checks of the data (UI-05): what is typed past it is cut
	Theme.Text(e, "text-1")
	Theme.Highlight(e)
	f.placeholder = Theme.NewText(f, "Body", "text-3")
	f.placeholder:SetPoint("LEFT", f, "LEFT", left, 0)
	f.placeholder:SetPoint("RIGHT", f, "RIGHT", -right, 0)
	f.placeholder:SetJustifyH("LEFT")
	f.placeholder:SetText(opts.placeholder or "")
	local function hint()
		local empty = (e:GetText() or "") == "" and not f.focused
		f.placeholder:SetShown(empty and (f.placeholder:GetText() or "") ~= "")
		if f.cross then f.cross:SetShown((e:GetText() or "") ~= "" and f.enabled) end
	end
	local function paint()
		local on = f.focused == true and f.enabled
		f.focusRing:SetShown(on)
		f.ring:SetShown(not on)
		if not f.enabled then Theme.Tint(f.ring, "text-1", Theme.STATE.disabledContainer)
		else Theme.Tint(f.ring, f.hot and "text-2" or "outline") end
	end
	e:HookScript("OnEnter", function() f.hot = true; paint() end)
	e:HookScript("OnLeave", function() f.hot = false; paint() end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self)
		if pressDefault(self) then return end
		self:ClearFocus()
		if opts.onEnter then opts.onEnter(self:GetText()) end
	end)
	e.takesDefault = true   -- Widgets.FormKeys: no script to replace, so the caller's hooks stay
	e:SetScript("OnEditFocusGained", function() f.focused = true; paint(); hint() end)
	e:SetScript("OnEditFocusLost", function() f.focused = false; paint(); hint() end)
	e:SetScript("OnTextChanged", function(self, user)
		if f.cutting then return end
		local text = self:GetText() or ""
		if f.maxBytes and #text > f.maxBytes then
			-- a letter of Cyrillic, Hangul or Han takes 2 or 3 bytes: the box stops at the limit the data checks, never
			-- inside a character, instead of a save refused later as "too long" (UI-05)
			text = ns.Normalize.Cut(text, f.maxBytes)
			f.cutting = true
			self:SetText(text)
			f.cutting = nil
		end
		hint()
		if opts.onChange then opts.onChange(text, user) end
	end)
	f.edit = e
	if opts.search then
		f.glass = newIcon(f, "search", 18, "text-2", "OVERLAY")
		f.glass:SetPoint("LEFT", f, "LEFT", 10, 0)
		f.cross = Widgets.IconButton(f, { icon = "cross", size = Widgets.HEIGHT.small, tooltip = opts.clearLabel, onClick = function()
			e:SetText("")
			hint()
			if opts.onChange then opts.onChange("", true) end
		end })
		f.cross:SetPoint("RIGHT", f, "RIGHT", -2, 0)
		f.cross:SetFrameLevel((e:GetFrameLevel() or 1) + 2)
		f.cross:Hide()
	end
	function f:GetText() return self.edit:GetText() end
	function f:SetText(text) self.edit:SetText(text or ""); hint() end
	function f:Clear() self.edit:SetText(""); hint() end
	function f:SetPlaceholder(text)
		self.placeholder:SetText(text or "")
		hint()
	end
	function f:SetFocus() self.edit:SetFocus() end
	function f:ClearFocus() self.edit:ClearFocus() end
	function f:SetEnabled(enabled)
		self.enabled = enabled and true or false
		if not self.enabled then self.hot = false; self.edit:ClearFocus() end
		self.edit:SetEnabled(self.enabled)
		self.edit:SetAlpha(self.enabled and 1 or Theme.STATE.disabledContent)
		paint()
	end
	hint()
	return f
end

-- The look of a text field around a box of more than one line (docs/specs/ui-style.md §9.6): a flat box, surface-2, an
-- outline of 1 point, 2 points of control-active while the box has the keyboard. The caller anchors the frame, puts its scroll
-- frame and edit box inside and calls :Track(edit) once.
function Widgets.TextArea(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.fill = Theme.Flat(f, "surface-2")
	f.fill:SetAllPoints(f)
	f.ring = Theme.Outline(f, "outline")
	f.ring:SetAllPoints(f)
	f.focusRing = Theme.Outline(f, "control-active", { points = 2 })
	f.focusRing:SetAllPoints(f)
	f.focusRing:Hide()
	function f:Track(edit)
		Theme.Highlight(edit)
		local function paint(on)
			self.focusRing:SetShown(on)
			self.ring:SetShown(not on)
		end
		edit:HookScript("OnEditFocusGained", function() paint(true) end)
		edit:HookScript("OnEditFocusLost", function() paint(false) end)
	end
	return f
end

-- --- ChoiceList -------------------------------------------------------------------------------------------------------

-- A list of single-choice rows (a radio list: no UIDropDownMenu, which taints, docs/specs/ui-style.md §3) drawn as a
-- flat menu (§9.6, #436): surface-2, an outline, rows of 32 (the dense menu) with 12 points each side; the chosen row
-- is a wash of control-active, the one under the mouse has a state layer. choices = { { id, text, token? } }; `rows` rows
-- show at once and the mouse wheel scrolls the rest. A choice with a `classFile` has its text in the class colour of the
-- game (Widgets.PaintName). opts: rows (6), rowHeight (32), width, onSelect(id), menu (a popup, #387: surface-3 with a
-- flat outline in `outline`, never the colour of the page under it, no shadow (#436); the chosen row has a tick in
-- control-active at its right; a row is one line, a long choice is cut with dots and shown whole in a tooltip), scrollbar (owner, 2026-11-30: while there are more choices than rows, a bar at the right says so; it can be
-- dragged and a click on its track jumps there; the wheel moves one row, and a new list keeps its place).
-- :SetChoices(list), :Select(id), :Selected(), :Clear(), :Count(), :Scroll(delta), :Reveal(id).
local SCROLL_HIT, SCROLL_WIDTH, SCROLL_MIN = 16, 6, 24   -- the bar answers on 16 points and draws 6
Widgets.SCROLL_WIDTH = SCROLL_WIDTH
-- The thumb at rest, under the mouse and while it is held, on its track: 3:1 on the track over every surface, in every
-- theme (WCAG 1.4.11, #460; Tests/test_theme.lua keeps the ratios).
Widgets.SCROLL_TOKENS = { track = "border-subtle", thumb = "text-3", hover = "text-2", drag = "text-1" }

-- The draggable scrollbar of a list of rows (ChoiceList, SideMenu, DataTable). range() answers the rows there are, the
-- rows that show and how many are scrolled past; set(offset) scrolls. The caller anchors the bar, gives it its height
-- and calls :Paint(height) after every change: the bar hides while all the rows show. opts: hit (the width that answers,
-- 16), page (a click on the track moves by the rows that show; without it the thumb jumps under the pointer).
local function scrollBar(parent, range, set, opts)
	opts = opts or {}
	local tokens = Widgets.SCROLL_TOKENS
	local bar = CreateFrame("Button", nil, parent)
	bar:SetWidth(opts.hit or SCROLL_HIT)
	bar.track = Theme.Slice(bar, "rr_fill_4", tokens.track, "BACKGROUND")
	bar.track:SetWidth(SCROLL_WIDTH)
	bar.track:SetPoint("TOP", bar, "TOP", 0, 0)
	bar.track:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
	bar.thumb = Theme.Slice(bar, "rr_fill_4", tokens.thumb, "ARTWORK")
	bar.thumb:SetWidth(SCROLL_WIDTH)
	-- the thumb: its height and how far it is from the top of the track
	local function thumb()
		local total, shown, offset = range()
		local h = bar:GetHeight() or 0
		total = max(total, 1)
		local size = min(max(h * shown / total, SCROLL_MIN), h)
		return size, (h - size) * offset / max(total - shown, 1), h
	end
	function bar:Paint(height)
		if height then self:SetHeight(height) end
		local total, shown = range()
		self:SetShown(total > shown)
		if total <= shown then return end
		local size, top = thumb()
		self.thumb:ClearAllPoints()
		self.thumb:SetPoint("TOP", self, "TOP", 0, -top)
		self.thumb:SetHeight(size)
	end
	-- how far the pointer is under the top of the bar, in the bar's own units
	local function pointer()
		local _, y = GetCursorPosition()
		local top = bar:GetTop()
		if not (y and top) then return nil end
		return top - y / (bar:GetEffectiveScale() or 1)
	end
	local grab, over
	local function ink() Theme.Tint(bar.thumb, grab and tokens.drag or over and tokens.hover or tokens.thumb) end
	local function drag()
		local at = pointer()
		if not (at and grab) then return end
		local size, _, h = thumb()
		local total, shown, offset = range()
		local part = min(max((at - grab) / max(h - size, 1), 0), 1)
		local to = floor(part * max(total - shown, 0) + 0.5)
		if to ~= offset then set(to) end
	end
	local function stop()
		grab = nil
		bar:SetScript("OnUpdate", nil)
		ink()
	end
	bar:SetScript("OnMouseDown", function(_, button)
		local at = pointer()
		if not at or (button and button ~= "LeftButton") then return end
		local size, top = thumb()
		local onThumb = at >= top and at <= top + size
		if opts.page and not onThumb then   -- one page towards the pointer
			local total, shown, offset = range()
			set(min(max(offset + (at < top and -shown or shown), 0), max(total - shown, 0)))
			return
		end
		-- on the thumb it is held where it was grabbed; on the track its middle jumps under the pointer
		grab = onThumb and at - top or size / 2
		ink()
		drag()
		bar:SetScript("OnUpdate", drag)
	end)
	bar:SetScript("OnMouseUp", stop)
	bar:SetScript("OnEnter", function() over = true; ink() end)
	bar:SetScript("OnLeave", function() over = false; ink() end)
	bar:SetScript("OnHide", function() over = false; stop() end)
	return bar
end
-- The same bar for a caller's own scrolling area: Widgets.ScrollBar(parent, range, set, opts); range() -> total, shown,
-- offset (any unit, e.g. points); set(offset); bar:Paint(height?) shows it only when total > shown (#392).
Widgets.ScrollBar = scrollBar
function Widgets.ChoiceList(parent, opts)
	opts = opts or {}
	local rows, rowH = opts.rows or 6, opts.rowHeight or 32
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(opts.width or 240, rows * rowH + 8)
	local menu = opts.menu == true
	if menu then
		Widgets.MenuSurface(f)
	else
		f.fill = Theme.Flat(f, "surface-2")
		f.fill:SetAllPoints(f)
		f.ring = Theme.Outline(f, "outline")
		f.ring:SetAllPoints(f)
	end
	local inset = menu and 1 or 0   -- the rows stay inside the menu's ring
	f.choices, f.offset, f.rowH, f.rowsShown = {}, 0, rowH, rows
	f:EnableMouseWheel(true)
	f.rows = {}
	local paintBar   -- set below, with the scrollbar
	for i = 1, rows do
		local b = CreateFrame("Button", nil, f)
		b:SetHeight(rowH)
		b:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -4 - (i - 1) * rowH)
		b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset, -4 - (i - 1) * rowH)
		if menu then
			Widgets.MenuChosen(b)
		else
			b.mark = b:CreateTexture(nil, "BACKGROUND")
			Theme.Fill(b.mark, "control-active", Theme.CONTROL_ROW_ALPHA)
			b.mark:SetAllPoints(b)
			b.mark:Hide()
		end
		b.over = Widgets.TrackState(b, Widgets.StateLayer(b, "text-1", { layer = "BORDER", fade = false }))
		b.label = Theme.NewText(b, "Body", "text-1")
		b.label:SetPoint("LEFT", b, "LEFT", 12, 0)
		b.label:SetPoint("RIGHT", b, "RIGHT", menu and -(12 + 18 + 8) or -12, 0)
		b.label:SetJustifyH("LEFT")
		if menu then Widgets.TipWhenCut(b, function(self) return self.choice and (self.choice.text or "") end) end
		b.icon = newIcon(b, "check", 18, "text-1", "ARTWORK")
		b.icon:SetPoint("LEFT", b, "LEFT", 12, 0)
		b.icon:Hide()
		b:SetScript("OnClick", function(self) if self.choice then f:Select(self.choice.id) end end)
		b:Hide()
		f.rows[i] = b
	end
	local function paint()
		for i, b in ipairs(f.rows) do
			local c = f.choices[f.offset + i]
			b.choice = c
			if c then
				local on = f.selected ~= nil and c.id == f.selected
				b.label:SetText(c.text or "")
				Theme.SetScriptFont(b.label, "Body", c.script)   -- a language name in its own script (LANG-34)
				if c.classFile then Widgets.PaintName(b.label, c.classFile)
				else Theme.Text(b.label, c.token or "text-1") end
				b.mark:SetShown(on)
				if b.tick then b.tick:SetShown(on) end
				Widgets.SetState(b.over, (f.cursor ~= nil and f.cursor == f.offset + i) and "hover" or Widgets.StateOf(b))
				b.icon:SetShown(c.icon ~= nil)
				if c.icon then
					Assets.SetIcon(b.icon, c.icon, true)
					Theme.Tint(b.icon, "text-1")
				end
				b.label:SetPoint("LEFT", b, "LEFT", c.icon and 40 or 12, 0)
				Widgets.SetStateColor(b.over, "text-1")
				b:Show()
			else
				b:Hide()
			end
		end
		if paintBar then paintBar() end
	end
	local function has(id)
		for _, c in ipairs(f.choices) do if c.id == id then return true end end
		return false
	end
	function f:SetChoices(list)
		self.choices = list or {}
		self.offset = opts.scrollbar and min(self.offset, max(#self.choices - rows, 0)) or 0
		if self.selected ~= nil and not has(self.selected) then self.selected = nil end
		paint()
	end
	function f:Select(id)
		if not has(id) then return false end
		local changed = self.selected ~= id
		self.selected = id
		paint()
		if changed and opts.onSelect then opts.onSelect(id) end
		return true
	end
	function f:Selected() return self.selected end
	function f:Clear() self.selected = nil; paint() end
	function f:Count() return #self.choices end
	function f:Scroll(delta)
		self.offset = min(max(self.offset + delta, 0), max(#self.choices - rows, 0))
		paint()
	end
	-- scrolls the least that shows the choice `id`; to the top without one
	function f:Reveal(id)
		local at
		for i, c in ipairs(self.choices) do if c.id == id then at = i break end end
		if not at then self.offset = 0
		elseif at <= self.offset then self.offset = at - 1
		elseif at > self.offset + rows then self.offset = at - rows end
		paint()
	end
	-- The keyboard's row (#387: Up and Down move it, Enter chooses it): an index in the choices, shown as a hover.
	function f:MoveCursor(delta)
		local n = #self.choices
		if n == 0 then return nil end
		local at = self.cursor
		if not at then
			for i, c in ipairs(self.choices) do if c.id == self.selected then at = i break end end
			at = at and at + delta or (delta > 0 and 1 or n)
		else
			at = at + delta
		end
		self.cursor = min(max(at, 1), n)
		self:Reveal(self.choices[self.cursor].id)
		return self.choices[self.cursor].id
	end
	function f:CursorChoice() return self.cursor and self.choices[self.cursor] and self.choices[self.cursor].id end
	function f:ClearCursor() self.cursor = nil; paint() end
	local step = opts.scrollbar and 1 or 2
	f:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta * step) end)
	if opts.scrollbar then
		local bar = scrollBar(f, function() return #f.choices, rows, f.offset end, function(offset)
			f.offset = offset
			paint()
		end)
		f.scrollbar = bar
		bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset - (menu and 2 or 0), -4)   -- a margin inside the menu's ring
		bar:SetHeight(rows * rowH)
		local shown
		paintBar = function()
			local over = #f.choices > rows
			if over ~= shown then   -- the rows end before the bar
				shown = over
				for i, b in ipairs(f.rows) do
					b:ClearAllPoints()
					b:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -4 - (i - 1) * rowH)
					b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -inset - (over and SCROLL_HIT + (menu and 2 or 0) or 0), -4 - (i - 1) * rowH)
				end
			end
			bar:Paint(rows * rowH)
		end
		paintBar()
	end
	return f
end

-- --- Small helpers for the views (M6.14) ------------------------------------------------------------------------------

-- The picture of a status line, by its tone (usability pass, 2026-11-30): done, careful and wrong are not told by the
-- colour alone.
Widgets.TONE_ICONS = { ok = "check_circle", warn = "warning", err = "error" }

-- A status line: `text` (nil: none) in the colour `token`; a done, a warning and an error start with their picture.
function Widgets.Say(fs, text, token)
	text = text or ""
	local icon = text ~= "" and Widgets.TONE_ICONS[token]
	if icon then text = Assets.IconText(icon, 14, true, Theme.Color(token)) .. " " .. text end
	fs:SetText(text)
	Theme.Text(fs, token)
end

-- A FontString in font `id` (a Theme font id) and colour `token`, justified `justify` ("LEFT" | "CENTER" | "RIGHT").
function Widgets.Text(parent, id, token, justify, layer)
	local fs = Theme.NewText(parent, id or "Body", token or "text-1", layer)
	if justify then fs:SetJustifyH(justify) end
	return fs
end

-- The hover of a list row: a state layer of text-1 under the row's texts (8 % while the mouse is over it, 10 % pressed;
-- docs/specs/ui-style.md §9.6, M12.6), like the DataTable's. Hooked, so the row keeps its own OnEnter / OnLeave (a
-- tooltip). Returns the texture (`row.hover`).
function Widgets.RowHover(row)
	row.hover = Widgets.StateLayer(row, "text-1", { layer = "BACKGROUND", fade = false })
	return Widgets.TrackState(row, row.hover)
end

-- The selected row of a list that is not a DataTable (docs/specs/ui-style.md §9.6): secondary-container with radius 4,
-- under everything else of `row`, hidden until the view shows it. The row's plain texts go to on-secondary-container.
function Widgets.Selection(row)
	local t = Theme.Slice(row, "rr_fill_4", "secondary-container", "BACKGROUND")
	t:SetDrawLayer("BACKGROUND", -1)
	t:SetAllPoints(row)
	t:Hide()
	return t
end

-- A player's name in the class colour of the game (Theme.ClassText: text-1 on the light theme), text-1 for an unknown class.
function Widgets.PaintName(fs, classFile)
	local c = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
	if c then Theme.ClassText(fs, c.r, c.g, c.b) else Theme.Text(fs, "text-1") end
end

-- Places `items` (frames that have a width) left to right on `bar`, a new line when the next one does not fit in `width`.
-- Lines are `rowHeight` high (32), `gap` apart (8) both ways; `x`, `y` are where the first one starts. Returns the
-- height the lines take.
function Widgets.Flow(bar, items, width, rowHeight, gap, x, y)
	rowHeight, gap, x, y = rowHeight or Widgets.HEIGHT.small, gap or 8, x or 0, y or 0
	local at, line = 0, 0
	for _, item in ipairs(items) do
		local w = item:GetWidth() or 0
		if at > 0 and at + w > width then at, line = 0, line + 1 end
		item:ClearAllPoints()
		item:SetPoint("TOPLEFT", bar, "TOPLEFT", x + at, -y - line * (rowHeight + gap))
		at = at + w + gap
	end
	return #items > 0 and (line + 1) * (rowHeight + gap) - gap or 0
end

-- The "Show" menu of a view's modes (ui-style §9.11, M13.7: no third navigation row): the label "Show" and a Widgets.Select
-- of the modes. The same calls as a ChipRow: :SetItems({ { id, text } }, activeId), :Select(id); `.active` the selected
-- id, `.ids` the ids in order, `.select` the menu, `.width` the width of label and menu. onSelect(id) after a choice.
-- opts: width (of the menu, 200), label (the caller's word, "Show": a widget shows no word it was not given).
function Widgets.ModeMenu(parent, onSelect, opts)
	opts = opts or {}
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(32)
	bar.ids = {}
	bar.label = Theme.NewText(bar, "BodyMedium", "text-2")
	bar.label:SetPoint("LEFT", bar, "LEFT", 0, 0)
	bar.label:SetText(opts.label or "")
	bar.select = Widgets.Select(bar, { width = opts.width or 200, onSelect = function(id)
		bar.active = id
		if onSelect then onSelect(id) end
	end })
	bar.select:SetPoint("LEFT", bar.label, "RIGHT", 8, 0)
	local function measure()
		bar.width = (bar.label:GetStringWidth() or 0) + 8 + (bar.select:GetWidth() or 0)
		bar:SetWidth(bar.width)
	end
	function bar:Select(id)
		self.active = id
		self.select:Select(id, true)
	end
	function bar:SetItems(items, active)
		local choices = {}
		self.ids = {}
		for i, item in ipairs(items) do
			choices[i] = { id = item.id, text = item.text }
			self.ids[i] = item.id
		end
		self.select:SetChoices(choices)
		self:Select(active)
		measure()
	end
	measure()
	return bar
end

-- The side menu of a view's modes (ui-style §9.11, owner, 2026-11-30: the guild Bank and the professions of the guild's
-- recipes): a surface-1 panel at the left
-- of the page, the full height the caller anchors, one row per mode with its icon and name; the open one has a pill of
-- secondary-container and the filled icon, a mode with things waiting a red count badge. The same calls as a ModeMenu:
-- :SetItems({ { id, text, icon, badge } }, activeId) (badge: a number; none or 0 shows nothing), :Select(id) (silent);
-- `.active` the selected id, `.ids` the ids in order, `.buttons[i]` the rows in order. onSelect(id) after a click on
-- another row. :SetNarrow(bool): icons only, the name in a tooltip, the badge on the icon's corner. The rows are
-- SIDE_ROW high and SIDE_GAP apart; in a low panel the gaps shrink first, then the rows. opts: width (188), scroll.
-- An item may also have `indent` (points the icon and the name move right: a row under another, as the specs of a
-- class in Builds), `texture` (a picture of the game, a path or a file id, in place of `icon`), `note` (a short
-- text at the right of the name, as a count), `dim` (there is nothing behind it yet: greyed, still clickable), `divider`
-- (a line above it) and `tip` (the lines of the narrow tooltip; the name without it). A picture of the game may also be
-- an `atlas` name (in place of `texture`), or a `texture` with its own `coords` ({ left, right, top, bottom }); `rgb`
-- ({ r, g, b }, a class colour of the game) writes the name in that colour (Theme.ClassText: on the light theme text-1).
-- With opts.scroll the rows stop shrinking at SIDE_MIN_ROW: the wheel scrolls the rest and a bar at the right says so
-- (`.offset` rows are scrolled past, `.scrollbar`); a newly chosen row is brought into view.
-- An item with `compact` is a child row (#372, the specs of a class in Builds): SIDE_CHILD_ROW high, a SIDE_CHILD_ART
-- picture and a smaller name, so it reads as under the row above and not as another one of its kind. :SetItems clears
-- the hover and pressed state of every row (a row the list moved from under the pointer kept its hover, #372) and
-- gives it back to the row the pointer is on.
-- A row that is a choice inside the open one (#443, the specs of a class in Builds) opts in with: `keep` (a click calls
-- onSelect but leaves the pill where it is, so the active row stays the one that opened it), `picked` (its name and icon
-- in control-active: it is the chosen one; a click on it does nothing; a scrolling menu brings it into view) and
-- `tint` (the mouse over paints a light wash of control-active, Widgets.SIDE_TINT).
--
-- THE MENU OF PAGES (issue #755, SPEC-04 §10, ui-style §9.11.1; step 1: the widget alone, the shell asks for it later).
-- opts.pageMenu = true is the one switch: a menu that does not ask for it is drawn and behaves exactly as above. With it:
--  * Width 208 (Widgets.PAGE_MENU_WIDTH, `opts.width` still wins) and the list always scrolls (`opts.scroll` is implied);
--    as icons it is always SIDE_NARROW_SCROLL (64) wide, so that the page beside it never moves when a bar appears.
--  * HEADINGS (categories). An item with `heading = true` is a row of SIDE_HEAD_ROW (28): the name in capitals (Label medium,
--    ns.Normalize.Upper: accents and Cyrillic too) and `expand_more` (open) or `chevron_right` (closed) at the left; a click
--    closes or opens it. The pages of a heading are the items with `group = <the heading's id>`, wherever they stand in the
--    list (the owner puts the items of a heading after it; an item without a group is never hidden and goes where it is
--    given). A heading without a page does not show. Closed: its pages are not drawn, except the one that is open (or
--    whose view is open), which stays in sight under the heading, with its views. A heading that holds the open page is in
--    `accent-text`; the others are `text-2` (open) and `text-3` (closed). The widget TAKES the state (a heading item may
--    say `closed = true | false`, which sets it; without the key the widget keeps what it has) and REPORTS a click:
--    opts.onToggle(id, closed). Saving it is the owner's. :SetClosed(id, bool) (silent), :IsClosed(id), :ClosedIds() (a
--    set copy). A closed heading shows the SUM of the `badge` of the pages it hides (99+ over 99) and the dot if one of them
--    is `new`; an open heading shows neither. As icons there are no headings and all the pages show, a line (the divider of
--    the narrow form) between two categories.
--  * VIEWS. An item with `parent = <a page's id>` is a view of it: a child row (compact, indent 16, SIDE_CHILD_ROW) that
--    shows only while its page is the open one or holds the open view. A page whose view is open has no pill (there is ONE
--    pill in the menu, on the open row, the view): its name and icon are `accent-text` and the icon is filled.
--    A view's count is not added to anything: the owner puts the count on the page when its views do not show.
--  * COLOURS, only here: the open row is the `secondary-container` pill with name and icon in `accent-text` and the icon
--    filled; the row under the pointer has name and icon in `accent-text` and a layer of the same colour (SIDE_TINT:
--    16 %, 24 % pressed), but none on the open row; the others `text-2` (`dim`: `text-3`). Every colour is a token, so
--    Theme.Apply and a change of colour-vision mode repaint it (none of these tokens is a colour-vision token).
--  * The DOT of a new page: an item with `new = true` has the small accent dot at the right of its row (at the icon's
--    corner as icons) unless a count takes its place. The widget never clears it: the owner does when it opens the page.
--  * The CLICK on the open row (a page or a view) is not ignored: opts.onReselect(id). Any other row: opts.onSelect(id),
--    after the widget made it the open one. A click on the page whose view is open is an ordinary choice of that page.
--  * The tooltip of a row as icons: its `tip` (or its name) and, under it, the name of its category.
--  * The keyboard: the widget takes none, no arrow, Enter or Esc (a menu that took them while the pointer is over it would
--    take them from walking and from the chat, SPEC-04 §10.5). Esc is the shell's (Widgets.HoldEscape).
-- :Items() returns the items last given (every one, also the hidden ones); `.ids` and `.buttons` are the ROWS that show.
Widgets.SIDE_TINT = { hover = Theme.STATE.dragged, focus = Theme.STATE.dragged, pressed = Theme.CONTROL_ROW_ALPHA }
Widgets.SIDE_CHILD_ROW, Widgets.SIDE_CHILD_ART = 28, 16
Widgets.SIDE_WIDTH, Widgets.SIDE_NARROW = 188, 56
Widgets.SIDE_ROW, Widgets.SIDE_GAP, Widgets.SIDE_PAD = 40, 6, 8
Widgets.SIDE_MIN_ROW, Widgets.SIDE_SCROLL_GAP, Widgets.SIDE_DIVIDER = 32, 2, 9
Widgets.SIDE_ART, Widgets.SIDE_NARROW_SCROLL = 22, 64
Widgets.PAGE_MENU_WIDTH, Widgets.SIDE_HEAD_ROW, Widgets.SIDE_HEAD_LEAD = 208, 28, 2
-- The state layer of the open row of a menu of pages: none (a pointer over it, a press, changes nothing: ui-style §9.11.1).
local NO_LAYER = { hover = 0, focus = 0, pressed = 0 }
function Widgets.SideMenu(parent, onSelect, opts)
	opts = opts or {}
	local pageMenu = opts.pageMenu == true
	local scrolls = opts.scroll == true or pageMenu   -- the menu of pages always scrolls when the list is too long
	local wide = opts.width or (pageMenu and Widgets.PAGE_MENU_WIDTH or Widgets.SIDE_WIDTH)
	local menu = CreateFrame("Frame", nil, parent)
	menu.parts = Theme.Panel(menu, { radius = "medium", fill = "surface-1", border = false })
	menu.ids, menu.buttons, menu.count, menu.narrow = {}, {}, 0, false
	menu.offset, menu.shown, menu.overflow = 0, 0, false
	menu.entries, menu.closed, menu.pageMenu = {}, {}, pageMenu
	menu:SetWidth(wide)

	-- the space above a row: the line of a divider, or the little room above a heading that is not the first row
	local function dividers(self)
		local n = 0
		for i = 1, self.count do n = n + (self.buttons[i].lead or 0) end
		return n
	end

	-- the height of row `b` when the rows are `row` high: a child row and a heading are lower (#372)
	local function rowHeight(b, row)
		if b and b.heading then return min(row, Widgets.SIDE_HEAD_ROW) end
		if b and b.compact then return min(row, Widgets.SIDE_CHILD_ROW) end
		return row
	end

	-- the height of all the rows at `row`, without the gaps
	local function rowsHeight(self, row)
		local h = 0
		for i = 1, self.count do h = h + rowHeight(self.buttons[i], row) end
		return h
	end

	-- the height of a row and the gap between two, for the height the menu has (unknown: the full ones)
	function menu:Metrics()
		local n, h, pad = self.count, self:GetHeight() or 0, Widgets.SIDE_PAD
		local row, gap = Widgets.SIDE_ROW, Widgets.SIDE_GAP
		if h <= 0 or n < 1 then return row, gap end
		local room = h - 2 * pad - dividers(self)
		if n > 1 then gap = max(0, min(gap, floor((room - rowsHeight(self, row)) / (n - 1)))) end
		if rowsHeight(self, row) > room then
			local least = scrolls and Widgets.SIDE_MIN_ROW or 1
			row = max(least, floor(room / n))
			if scrolls and n * row > room then gap = Widgets.SIDE_SCROLL_GAP end
		end
		return row, gap
	end

	local function paint(b)
		local on = b.id == menu.active
		local ink = on and "on-secondary-container" or b.picked and "control-active" or b.dim and "text-3" or "text-2"
		local filled = on
		if pageMenu then
			-- the menu of pages: orange (`accent-text`) says where one is; a heading is never the open row
			on = on and not b.heading
			local holder = not b.heading and not on and b.id == menu.openPage   -- its view is the open row: no pill
			if b.heading then
				ink = (b.holds or b.hot) and "accent-text" or b.closed and "text-3" or "text-2"
			else
				ink = (on or holder or b.hot) and "accent-text" or b.dim and "text-3" or "text-2"
			end
			filled = on or holder
		end
		b.active = on
		b.pill:SetShown(on)
		if b.atlas and b.art.SetAtlas then
			b.art:SetAtlas(b.atlas)
			if b.art.SetDesaturated then b.art:SetDesaturated(b.dim == true) end
			b.art:SetAlpha(b.dim and not on and 0.5 or 1)
		elseif b.texture then
			b.art:SetTexture(b.texture)
			local c = b.coords
			if c then b.art:SetTexCoord(c[1], c[2], c[3], c[4])
			else b.art:SetTexCoord(0.07, 0.93, 0.07, 0.93) end   -- without the frame drawn into the game's icons
			if b.art.SetDesaturated then b.art:SetDesaturated(b.dim == true) end
			b.art:SetAlpha(b.dim and not on and 0.5 or 1)
		else
			if b.heading then Assets.SetIcon(b.icon, b.closed and "chevron_right" or "expand_more")
			else Assets.SetIcon(b.icon, b.iconName, filled) end
			Theme.Tint(b.icon, ink)
		end
		local picture = b.texture ~= nil or (b.atlas ~= nil and b.art.SetAtlas ~= nil)
		b.icon:SetShown(not picture)
		if b.art then b.art:SetShown(picture) end
		if b.rgb and not on and not b.dim then Theme.ClassText(b.label, b.rgb[1], b.rgb[2], b.rgb[3])
		else Theme.Text(b.label, ink) end
		if b.note then Theme.Text(b.note, on and "on-secondary-container" or "text-3") end
		Widgets.SetStateColor(b.over, b.tint and "control-active" or ink)
		b.over._stateAlpha = b.tint and Widgets.SIDE_TINT or nil
		if pageMenu then
			-- under the pointer: a layer of the row's own orange; the open row takes none
			Widgets.SetStateColor(b.over, "accent-text")
			b.over._stateAlpha = on and NO_LAYER or Widgets.SIDE_TINT
			Widgets.SetState(b.over, Widgets.StateOf(b))
		end
	end

	-- puts row `b` at `y` under the top, its right edge `right` points inside the menu
	local function place(self, b, y, row, right)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", self, "TOPLEFT", Widgets.SIDE_PAD, y)
		b:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right, y)
		b:SetHeight(row)
		for _, picture in ipairs({ b.icon, b.art }) do
			picture:ClearAllPoints()
			local size = picture == b.art and Widgets.SIDE_ART or 20
			if b.compact then size = Widgets.SIDE_CHILD_ART end
			if b.heading then size = 16 end
			picture:SetSize(size, size)
			if self.narrow then picture:SetPoint("CENTER", b, "CENTER", 0, 0)
			else picture:SetPoint("LEFT", b, "LEFT", (b.heading and 16 or 24) - size / 2 + (b.indent or 0), 0) end
		end
		b.label:SetPoint("LEFT", b, "LEFT", (b.heading and 32 or b.compact and 40 or 46) + (b.indent or 0), 0)
		b.label:SetShown(not self.narrow)
		local room = 8   -- what the name leaves free at the right
		if b.note then
			local noted = not self.narrow and (b.note:GetText() or "") ~= ""
			b.note:SetShown(noted)
			if noted then room = 10 + (b.note:GetStringWidth() or 0) + 6 end
		end
		if b.badge then
			b.badge:ClearAllPoints()
			if self.narrow then b.badge:SetPoint("BOTTOMLEFT", b.icon, "TOPRIGHT", -8, -8)
			else b.badge:SetPoint("RIGHT", b, "RIGHT", -10, 0) end
			if b.badge:IsShown() then room = 50 end
		end
		if b.mark then   -- the dot of a new page: where the count goes, and never over one
			b.mark:ClearAllPoints()
			if self.narrow then b.mark:SetPoint("BOTTOMLEFT", b.icon, "TOPRIGHT", -4, -4)
			else b.mark:SetPoint("RIGHT", b, "RIGHT", -14, 0) end
			b.mark:SetShown(b.isNew == true and not (b.badge and b.badge:IsShown()))
			if b.mark:IsShown() and not self.narrow then room = max(room, 30) end
		end
		b.label:SetPoint("RIGHT", b, "RIGHT", -room, 0)
	end

	-- how many rows from the last one fit in `room`
	local function fromEnd(self, room, row, gap)
		local used, n = 0, 0
		for i = self.count, 1, -1 do
			used = used + rowHeight(self.buttons[i], row) + (n > 0 and gap or 0) + (self.buttons[i].lead or 0)
			if used > room then break end
			n = n + 1
		end
		return max(n, 1)
	end

	function menu:Layout()
		local row, gap = self:Metrics()
		local n, h, pad = self.count, self:GetHeight() or 0, Widgets.SIDE_PAD
		local room = h - 2 * pad
		local over = scrolls and h > 0 and rowsHeight(self, row) + max(n - 1, 0) * gap + dividers(self) > room
		self.overflow = over
		local width = self.narrow and ((over or pageMenu) and Widgets.SIDE_NARROW_SCROLL or Widgets.SIDE_NARROW) or wide
		if self:GetWidth() ~= width then self:SetWidth(width) end
		local last = over and n - fromEnd(self, room, row, gap) or 0   -- the furthest it scrolls
		local focus = self.focus or self.active
		if over and focus ~= self.revealed then
			for i = 1, n do
				if self.buttons[i].id == focus then
					if i <= self.offset then self.offset = i - 1
					else
						-- down the least that shows it whole
						local used, first = 0, i
						for j = i, 1, -1 do
							used = used + rowHeight(self.buttons[j], row) + (j < i and gap or 0) + (self.buttons[j].lead or 0)
							if used > room then break end
							first = j
						end
						if self.offset < first - 1 then self.offset = first - 1 end
					end
					self.revealed = focus
				end
			end
		end
		self.offset, self.last = min(max(self.offset, 0), last), last
		local y, shown, full = -pad, 0, false
		for i = 1, n do
			local b = self.buttons[i]
			local lead = b.lead or 0
			local high = rowHeight(b, row)
			local fits = i > self.offset and not full and (not over or -y - pad + lead + high <= room)
			if i > self.offset and not fits then full = true end
			b:SetShown(fits)
			if fits then
				y = y - lead
				place(self, b, y, high, over and SCROLL_HIT or pad)
				y = y - high - gap
				shown = shown + 1
			end
		end
		self.shown = shown
		if self.scrollbar then
			self.scrollbar:Paint(max(room, 0))
		end
	end

	function menu:Scroll(delta)
		if not self.overflow then return end
		self.offset = self.offset + delta   -- Layout keeps it inside the list
		self:Layout()
	end

	local function newRow()
		local b = CreateFrame("Button", nil, menu)
		b.pill = Theme.Slice(b, "rr_fill_18", "secondary-container", "BACKGROUND")
		b.pill:SetAllPoints(b)
		b.over = Widgets.TrackState(b, Widgets.StateLayer(b, "text-2", { shape = 18, layer = "BORDER" }))
		b.icon = newIcon(b, nil, 20, "text-2", "ARTWORK")
		b.art = b:CreateTexture(nil, "ARTWORK")
		b.art:SetSize(Widgets.SIDE_ART, Widgets.SIDE_ART)
		b.art:Hide()
		b.label = Theme.NewText(b, "label-large", "text-2")
		b.label:SetPoint("LEFT", b, "LEFT", 46, 0)
		b.label:SetJustifyH("LEFT")
		if b.label.SetWordWrap then b.label:SetWordWrap(false) end
		b.label.tipsWhenCut = true   -- a name the client cuts is said whole by the tooltip below (SPEC-27 LANG-60)
		b:SetScript("OnClick", function(self)
			local id = self.id   -- drawing the menu again may give this button to another row
			if self.heading then   -- a category: closes or opens, and tells its owner
				menu:Toggle(id)
				return
			end
			if id == menu.active or self.picked then
				-- the open row: the menu of pages tells its owner (a failed view, a page's own "back to the start")
				if pageMenu and id == menu.active and opts.onReselect then opts.onReselect(id) end
				return
			end
			if not self.keep then menu:Select(id) end
			if onSelect then onSelect(id) end
		end)
		if pageMenu then
			-- the orange under the pointer is the colour of the name and the icon too: they repaint with it
			b:HookScript("OnEnter", function(self) paint(self) end)
			b:HookScript("OnLeave", function(self) paint(self) end)
		end
		-- the tooltip names a row that shows no name
		if Widgets.Tooltip then
			Widgets.Tooltip.Attach(b, function(self)
				if menu.narrow then
					local tip = self.tip or self.text
					if pageMenu and self.category and self.category ~= "" then   -- the name, then the category it belongs to
						local lines = {}
						if type(tip) == "table" then
							for k, v in pairs(tip) do lines[k] = v end
						else
							lines[1] = tip
						end
						lines[#lines + 1] = { text = self.category, token = "text-2" }
						return lines
					end
					return tip
				end
				if self.label.IsTruncated and self.label:IsTruncated() then return self.text end
			end, "RIGHT")
		end
		return b
	end

	local function paintAll(self)
		for i = 1, self.count do paint(self.buttons[i]) end
	end

	-- The rows that show, for the menu of pages: the headings (none as icons) with their sum and dot, the pages of the
	-- open headings, the open page of a closed one, and the views of the open page. See the comment above the widget.
	local function pageRows(self)
		local items, active, narrow = self.entries, self.active, self.narrow
		local found
		for _, it in ipairs(items) do
			if not it.heading and it.id == active then found = it break end
		end
		local page = found and (found.parent or found.id) or nil
		self.openPage = page
		local openGroup
		for _, it in ipairs(items) do
			if not it.heading and not it.parent and it.id == page then openGroup = it.group break end
		end
		local members, names = {}, {}
		for _, it in ipairs(items) do
			if it.heading then names[it.id] = it.text or "" end
			if not it.heading and not it.parent and it.group then
				members[it.group] = (members[it.group] or 0) + 1
			end
		end
		local children = {}
		for _, it in ipairs(items) do
			if not it.heading and it.parent then
				children[it.parent] = children[it.parent] or {}
				children[it.parent][#children[it.parent] + 1] = it
			end
		end
		local rows, started, previous = {}, false, nil
		local function copy(it, extra)
			local row = {}
			for k, v in pairs(it) do row[k] = v end
			for k, v in pairs(extra or {}) do row[k] = v end
			return row
		end
		for _, it in ipairs(items) do
			if it.heading then
				if not narrow and (members[it.id] or 0) > 0 then
					local closed = self.closed[it.id] == true
					local sum, dot = 0, false
					if closed then
						for _, p in ipairs(items) do
							if not p.heading and not p.parent and p.group == it.id and p.id ~= page then
								sum = sum + (tonumber(p.badge) or 0)
								dot = dot or p.new == true
							end
						end
					end
					rows[#rows + 1] = copy(it, { heading = true, closed = closed, holds = openGroup == it.id,
						badge = closed and sum or 0, new = closed and dot or false })
				end
			elseif not it.parent then
				local hidden = not narrow and it.group and self.closed[it.group] == true and it.id ~= page
				if not hidden then
					local extra = { category = it.group and names[it.group] or nil }
					-- as icons a line shows where one category ends and the next begins
					if narrow and started and it.group ~= previous then extra.divider = true end
					started, previous = true, it.group
					rows[#rows + 1] = copy(it, extra)
					if it.id == page then
						for _, child in ipairs(children[it.id] or {}) do
							rows[#rows + 1] = copy(child, { compact = true, indent = 16, category = extra.category })
						end
					end
				end
			end
		end
		return rows
	end

	-- puts `rows` (what shows) on the buttons: the old body of :SetItems
	local function apply(self, items)
		self.ids, self.count, self.focus = {}, #items, nil
		for i, item in ipairs(items) do
			local b = self.buttons[i]
			if not b then
				b = newRow()
				self.buttons[i] = b
			end
			b.id, b.text, b.iconName = item.id, item.text, item.icon
			b.texture, b.dim, b.tip = item.texture, item.dim == true, item.tip
			b.atlas, b.coords, b.rgb = item.atlas, item.coords, item.rgb
			b.indent = item.indent or 0
			b.keep, b.picked, b.tint = item.keep == true, item.picked == true, item.tint == true
			-- headings, categories and the dot are the menu of pages's; another menu draws such an item as any row
			b.heading, b.closed, b.holds = pageMenu and item.heading == true, item.closed == true, item.holds == true
			b.category, b.isNew = pageMenu and item.category or nil, pageMenu and item.new == true
			if b.picked then self.focus = b.id end
			local compact = item.compact == true
			local font = b.heading and "label-medium" or compact and "label-medium" or "label-large"
			if font ~= (b.fontId or "label-large") then
				b.label:SetFontObject(Theme.Font(font))
			end
			b.fontId = font
			b.compact = compact
			self.ids[i] = item.id
			b.label:SetText(b.heading and ns.Normalize.Upper(item.text or "") or item.text or "")
			if item.note and not b.note then
				b.note = Theme.NewText(b, "label-medium", "text-3")
				b.note:SetPoint("RIGHT", b, "RIGHT", -10, 0)
				b.note:SetJustifyH("RIGHT")
			end
			if b.note then b.note:SetText(item.note or "") end
			b.divider = item.divider == true
			b.lead = b.divider and Widgets.SIDE_DIVIDER or (b.heading and i > 1 and Widgets.SIDE_HEAD_LEAD) or 0
			if b.divider and not b.line then
				b.line = b:CreateTexture(nil, "ARTWORK")
				Theme.Fill(b.line, "border")
				b.line:SetHeight(1)
				b.line:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 6, floor(Widgets.SIDE_DIVIDER / 2))
				b.line:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT", -6, floor(Widgets.SIDE_DIVIDER / 2))
			end
			if b.line then b.line:SetShown(b.divider) end
			local n = item.badge or 0
			if n > 0 then
				local text = n > 99 and "99+" or tostring(n)
				if b.badge then b.badge:SetBadge(text)
				else
					b.badge = Widgets.Badge(b, text)
					b.badge:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
				end
				b.badge:Show()
			elseif b.badge then
				b.badge:Hide()
			end
			if b.isNew and not b.mark then
				b.mark = Widgets.Badge(b, "", "accent")
				b.mark:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
			end
			b:Show()
		end
		for i = #items + 1, #self.buttons do self.buttons[i]:Hide() end
		paintAll(self)
		self:Layout()
		-- the rows moved: no row keeps the hover of the one that was under the pointer (#372)
		for i = 1, #self.buttons do
			local b = self.buttons[i]
			b.pressed = false
			b.hot = i <= self.count and b:IsShown() and b.IsMouseOver ~= nil and b:IsMouseOver() == true or false
			if b._statePaint then b._statePaint(b) end
			if pageMenu and i <= self.count then paint(b) end
		end
	end

	-- the menu of pages draws again from its items: the open row or a heading changed what shows
	local function refresh(self)
		apply(self, pageRows(self))
	end

	function menu:Select(id)
		self.active = id
		if pageMenu then refresh(self) else paintAll(self) end
	end

	function menu:SetItems(items, active)
		self.entries, self.active = items, active
		if pageMenu then
			for _, it in ipairs(items) do   -- a heading may say how it is; without it the menu keeps what it has
				if it.heading and it.closed ~= nil then self.closed[it.id] = it.closed == true or nil end
			end
			refresh(self)
		else
			apply(self, items)
		end
	end

	-- The items last given, all of them (`.ids` and `.buttons` are only the rows that show).
	function menu:Items() return self.entries end

	-- A heading closed or open. Silent: the owner's own call, as :Select.
	function menu:SetClosed(id, closed)
		if not pageMenu then return end
		closed = closed == true
		if (self.closed[id] == true) == closed then return end
		self.closed[id] = closed or nil
		refresh(self)
	end
	function menu:IsClosed(id) return self.closed[id] == true end
	function menu:ClosedIds()
		local out = {}
		for id in pairs(self.closed) do out[id] = true end
		return out
	end
	-- A click on a heading: the other state, drawn at once, then told to the owner (which saves it).
	function menu:Toggle(id)
		if not pageMenu then return end
		local closed = self.closed[id] ~= true
		self.closed[id] = closed or nil
		refresh(self)
		if opts.onToggle then opts.onToggle(id, closed) end
	end

	function menu:SetNarrow(narrow)
		narrow = narrow and true or false
		if narrow == self.narrow then return end
		self.narrow = narrow
		if pageMenu then refresh(self) else self:Layout() end   -- as icons there are no headings: other rows show
	end

	if scrolls then
		menu.scrollbar = scrollBar(menu, function() return menu.count, menu.count - (menu.last or 0), menu.offset end,
			function(offset)
				menu.offset = offset
				menu:Layout()
			end)
		menu.scrollbar:SetPoint("TOPRIGHT", menu, "TOPRIGHT", 0, -Widgets.SIDE_PAD)
		menu.scrollbar:Hide()
		menu:EnableMouseWheel(true)
		menu:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta) end)
	end

	-- another height: the chosen row is brought into view again
	menu:SetScript("OnSizeChanged", function(self)
		local h = self:GetHeight()
		if h ~= self.tall then self.tall, self.revealed = h, nil end
		self:Layout()
	end)
	return menu
end

-- A row of chips of which one is selected: the modes of a view, the tabs of the bank, a period. onSelect(id) after a
-- click. :SetItems({ { id, text, icon, tip } }, activeId) (icon: a name of UI/Assets.lua, given to a chip when it is made; tip: the
-- full text a short label stands for, in the chip's tooltip) makes, labels, places and selects the chips (the extra ones hide);
-- :Select(id) marks one (the selected chip grows by its check, so the row is placed again); `.buttons[i]` are the chips
-- in order (`.id` each), `.active` the selected id, `.width` the row's width. opts: height (32), gap (8), moreText (the last
-- chip, "More"). An item may have a `texture` (a picture of the game, at the left in place of the check).
-- The row never runs out of its frame (issue #801): when the chips ask for more than the frame's width, the ones that do not
-- fit hide (`.overflow`, the ids) and a last chip `.more` opens a menu with them, as the tabs of the shell do (Widgets.Tabs);
-- the selected chip always stays. A frame whose width is not known yet shows every chip; the row is placed again when the
-- frame changes its size.
function Widgets.ChipRow(parent, onSelect, opts)
	opts = opts or {}
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetHeight(opts.height or 32)
	bar.buttons, bar.gap, bar.count, bar.overflow = {}, opts.gap or 8, 0, {}

	local function select(id)
		bar:Select(id)
		if onSelect then onSelect(id) end
	end

	-- the chip that opens the menu of the ones without room; made the first time it is needed
	local function moreChip()
		if bar.more then return bar.more end
		local text = opts.moreText or (ns.L and ns.L["TABS_MORE"]) or "..."
		bar.more = Widgets.Chip(bar, { style = "chip", height = opts.height or 32, text = text, onClick = function(chip)
			local items = {}
			for _, id in ipairs(bar.overflow) do
				for i = 1, bar.count do
					local c = bar.buttons[i]
					if c.id == id then
						items[#items + 1] = { id = id, text = c.label:GetText() or tostring(id), onClick = function() select(id) end }
					end
				end
			end
			Widgets.Menu.Show(chip, items)
		end })
		return bar.more
	end

	local function place()
		local n, gap = bar.count, bar.gap
		local room = bar:GetWidth() or 0
		local widths, total = {}, 0
		for i = 1, n do
			widths[i] = bar.buttons[i]:GetWidth() or 0
			total = total + widths[i]
		end
		total = total + gap * max(0, n - 1)
		local keep, over = {}, false
		if room <= 0 or total <= room then
			for i = 1, n do keep[i] = true end
		else
			over = true
			local more = moreChip()
			local budget = room - (more:GetWidth() or 0) - gap
			local used, active = 0, nil
			for i = 1, n do if bar.buttons[i].id == bar.active then active = i end end
			if active then keep[active], used = true, widths[active] end
			for i = 1, n do
				if i ~= active then
					local need = widths[i] + (used > 0 and gap or 0)
					if used + need > budget then break end
					keep[i], used = true, used + need
				end
			end
		end
		bar.overflow = {}
		local x = 0
		for i = 1, n do
			local c = bar.buttons[i]
			if keep[i] then
				c:Show()
				c:ClearAllPoints()
				c:SetPoint("LEFT", bar, "LEFT", x, 0)
				x = x + widths[i] + gap
			else
				c:Hide()
				bar.overflow[#bar.overflow + 1] = c.id
			end
		end
		if over then
			bar.more:Show()
			bar.more:ClearAllPoints()
			bar.more:SetPoint("LEFT", bar, "LEFT", x, 0)
			x = x + bar.more:GetWidth() + gap
		elseif bar.more then
			bar.more:Hide()
		end
		bar.width = max(0, x - gap)
	end

	function bar:Select(id)
		self.active = id
		for i = 1, self.count do
			local c = self.buttons[i]
			c:SetSelected(c.id == id)
		end
		place()
	end
	function bar:SetItems(items, active)
		for i, item in ipairs(items) do
			local c = self.buttons[i]
			if not c then
				c = Widgets.Chip(self, { style = "chip", height = opts.height or 32, icon = item.icon, onClick = function(chip) select(chip.id) end })
				if Widgets.Tooltip then Widgets.Tooltip.Attach(c, function(chip) return chip.tip end, "BOTTOM") end
				self.buttons[i] = c
			end
			c.id, c.tip = item.id, item.tip
			c:SetLabel(item.text)
			if item.texture or c.picture then c:SetPicture(item.texture) end
			c:Show()
		end
		for i = #items + 1, #self.buttons do self.buttons[i]:Hide() end
		self.count = #items
		self:Select(active)
	end
	bar:SetScript("OnSizeChanged", function() place() end)
	return bar
end
