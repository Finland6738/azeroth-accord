-- Widget kit, part 2: Switch, Slider, Select (a dropdown without UIDropDownMenu, which taints), Menu (a popup of checks, M6.13),
-- Snackbar, Skeleton and the class mark (the glowing square next to a player's name): the remaining components of
-- docs/specs/ui-style.md §3 (M6.11), measured and coloured as §9.6 says (Material 3, M12.7).
-- Adapted from Finland Dragon Credit Points (UI/Widgets/Controls.lua), same owner, GPL-3.0 (ADR 0021). Ordinary unprotected
-- frames; every colour is a theme token; text comes in already translated. Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
local Widgets, Theme, Motion, Assets = ns.Widgets, ns.Theme, ns.Motion, ns.Assets
local max, min, floor = math.max, math.min, math.floor

-- --- Switch -----------------------------------------------------------------------------------------------------------

-- The switch (docs/specs/ui-style.md §9.6; made smaller on 2026-11-30, owner): a track of 40 x 20 with the full shape in
-- a click area of 40 x 32. The track is the `pill` texture drawn whole, never 9-sliced, so its ends stay round at every
-- scale. Off: a raised track inside an outline of 2 points and a handle (text-2) of 12; on: the track is control-active
-- (#437) and the handle (surface-1) 14. The handle's centre slides from 10 to 30 points in 200 ms; a state layer of 28 around it shows
-- the mouse. Disabled: the handle at 38 %, the track at 12 % of text-1, no outline. opts: on (bool), onChange(on)
-- after a click or :SetOn(v) without `silent`. :IsOn(), :SetOn(v, silent), :SetEnabled(bool).
local SWITCH = { width = 40, height = 20, ring = 2, off = { size = 12, centre = 10 }, on = { size = 14, centre = 30 } }
function Widgets.Switch(parent, opts)
	opts = opts or {}
	local b = CreateFrame("CheckButton", nil, parent)
	b:SetSize(SWITCH.width, Widgets.HEIGHT.small)
	local function pill(layer)
		local t = b:CreateTexture(nil, layer)
		t:SetTexture(Assets.textures.pill.path)
		t:SetSize(SWITCH.width, SWITCH.height)
		t:SetPoint("CENTER", b, "CENTER", 0, 0)
		return Theme.Crisp(t)
	end
	b.ring = pill("BACKGROUND")   -- the outline of the switch that is off: what the smaller track leaves around itself
	Theme.Tint(b.ring, "outline")
	b.track = pill("BORDER")
	Theme.Tint(b.track, "raised")
	b.thumb = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.thumb:SetTexture(Assets.textures.circle.path)
	Theme.Tint(b.thumb, "text-2")
	b.over = Widgets.StateLayer(b, "text-1", { shape = "circle", layer = "ARTWORK" })
	b.over:ClearAllPoints()
	b.over:SetSize(28, 28)
	b.over:SetPoint("CENTER", b.thumb, "CENTER", 0, 0)
	Widgets.TrackState(b, b.over)
	b.on = false
	-- the handle as it is `on` or off, with its centre at `centre` points from the left
	local function thumbAt(centre)
		local look = b.on and SWITCH.on or SWITCH.off
		b.thumb:SetSize(look.size, look.size)
		b.thumb:ClearAllPoints()
		b.thumb:SetPoint("LEFT", b, "LEFT", centre - look.size / 2, 0)
	end
	local function paint()
		local off = not b:IsEnabled()
		local outlined = not b.on and not off
		local inset = outlined and 2 * SWITCH.ring or 0
		b.track:SetSize(SWITCH.width - inset, SWITCH.height - inset)
		if off then
			Theme.Tint(b.track, "text-1", Theme.STATE.disabledContainer)
		else
			Theme.Tint(b.track, b.on and "control-active" or "raised")
		end
		b.ring:SetShown(outlined)
		Theme.Tint(b.thumb, b.on and (off and "text-1" or "surface-1") or "text-2")
		b.thumb:SetAlpha(off and Theme.STATE.disabledContent or 1)
		Widgets.SetStateColor(b.over, b.on and "control-active" or "text-1")
	end
	function b:IsOn() return self.on end
	function b:SetOn(v, silent)
		v = v and true or false
		if v == self.on then return end
		local from = (self.on and SWITCH.on or SWITCH.off).centre
		self.on = v
		local to = (v and SWITCH.on or SWITCH.off).centre
		paint()
		thumbAt(from)
		Motion.Slide(self.thumb, to - from, 0, Motion.BASE, function() thumbAt(to) end)
		if not silent and opts.onChange then opts.onChange(v) end
	end
	local setEnabled = b.SetEnabled
	function b:SetEnabled(enabled)
		setEnabled(self, enabled and true or false)
		if not enabled then self.hot, self.pressed = false, false end
		paint()
		Widgets.SetState(self.over, Widgets.StateOf(self))
	end
	b:SetScript("OnClick", function(self)
		if self:IsEnabled() then self:SetOn(not self.on) end
	end)
	b.on = opts.on and true or false
	paint()
	thumbAt((b.on and SWITCH.on or SWITCH.off).centre)
	return b
end

-- --- Slider -----------------------------------------------------------------------------------------------------------

-- A horizontal slider: a track of 4 points in surface-3, a flat control-active fill and a round thumb. opts: min, max, step, value, width,
-- onChange(value, user). :Set(v) (silent), :GetValue(). The value is rounded to the step.
function Widgets.Slider(parent, opts)
	opts = opts or {}
	local lo, hi, step = opts.min or 0, opts.max or 100, opts.step or 1
	local s = CreateFrame("Slider", nil, parent)
	s:SetSize(opts.width or 200, 20)
	s:SetOrientation("HORIZONTAL")
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s.track = s:CreateTexture(nil, "BACKGROUND")
	Theme.Fill(s.track, "surface-3")
	s.track:SetPoint("LEFT", s, "LEFT", 0, 0)
	s.track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	s.track:SetHeight(4)
	s.fill = s:CreateTexture(nil, "ARTWORK")
	Theme.Fill(s.fill, "control-active")
	s.fill:SetPoint("LEFT", s, "LEFT", 0, 0)
	s.fill:SetHeight(4)
	s:SetThumbTexture(Assets.textures.circle.path)
	s.thumb = s:GetThumbTexture()
	if s.thumb then
		s.thumb:SetSize(16, 16)
		Theme.Tint(s.thumb, "text-1")
	end
	local function refresh()
		local v = s:GetValue()
		local span = hi - lo
		local f = span > 0 and (v - lo) / span or 0
		s.fill:SetWidth(max((s:GetWidth() or opts.width or 200) * f, 1))
	end
	function s:Set(v)   -- silent
		v = min(max(tonumber(v) or lo, lo), hi)
		if step > 0 then v = lo + floor((v - lo) / step + 0.5) * step end
		self:SetValue(v)
		refresh()
	end
	s:SetScript("OnValueChanged", function(self, value, user)
		refresh()
		if opts.onChange then opts.onChange(value, user and true or false) end
	end)
	s:SetScript("OnSizeChanged", refresh)
	s:Set(opts.value or lo)
	return s
end

-- --- Select (a dropdown without UIDropDownMenu) -------------------------------------------------------------------------

Widgets.MENU_ROWS = 5   -- the rows of a drop-down menu
Widgets.MENU_MIN, Widgets.MENU_MAX = 112, 280   -- the width of a drop-down menu

-- A field that shows the chosen text; a click opens a menu below it and a click outside closes it (#387, 2026-12-02: one
-- look for every Select of the addon). The field (docs/specs/ui-style.md §9.6): a flat square box (#436), surface-2, an
-- outline of 1 point (text-2 under the mouse) with a state layer of text-1 (hover 8 %, pressed 10 %), 2 points of control-active and the
-- chevron turned up while it is open, at 38 % when disabled; 32 high (it sits in toolbars and forms: the dense size).
-- The menu is a flat ChoiceList (surface-3 and an outline in `outline`, no shadow: never the colour of the page
-- under it), a child of the screen on the FULLSCREEN_DIALOG strata over everything of the window (a dialog's controls
-- too), 4 points under the field; as wide as the field, at least 112, wider for a longer choice up to 280; rows of 32 on
-- one line (a cut choice in a tooltip), the chosen one washed in control-active with a tick, and no taller than its
-- choices. It shows at most Widgets.MENU_ROWS choices (owner, 2026-11-30); with more, a scrollbar inside the ring says
-- so, and it opens on the chosen one. Keys while it is open (out of combat): Up and Down move a row, Enter chooses it,
-- Esc closes the menu ALONE (not the window); the other keys go on to the game.
-- choices = { { id, text, classFile?, icon?, script? } } (a `script` draws the text with the game font of that script, LANG-34; a class is written in its colour, in the field too; an icon is drawn
-- before the name, there too). opts: width, height (32),
-- choices, value, onSelect(id), placeholder.
-- opts.filter (issue #382): a type-ahead field over the menu (opts.filterHint its placeholder) that takes the keyboard
-- when the menu opens; typing keeps the choices whose text holds what was typed (any case), Enter takes the first one,
-- Esc closes. Without it the Select is as before.
-- :SetChoices(list), :Select(id, silent), :Selected(), :Open(), :Close(), :IsOpen(), :SetEnabled(bool),
-- :Filter(text) (the choices the type-ahead keeps, also offline).
function Widgets.Select(parent, opts)
	opts = opts or {}
	local width, rows = opts.width or 200, Widgets.MENU_ROWS
	local sel = CreateFrame("Button", nil, parent)
	sel:SetSize(width, opts.height or 32)
	sel.fill = Theme.Flat(sel, "surface-2")
	sel.fill:SetAllPoints(sel)
	sel.over = Widgets.StateLayer(sel, "text-1", { fade = false })
	sel.ring = Theme.Outline(sel, "outline")
	sel.ring:SetAllPoints(sel)
	sel.focusRing = Theme.Outline(sel, "control-active", { points = 2 })
	sel.focusRing:SetAllPoints(sel)
	sel.focusRing:Hide()
	sel.label = Theme.NewText(sel, "Body", "text-1")
	sel.label:SetPoint("LEFT", sel, "LEFT", 12, 0)
	sel.label:SetPoint("RIGHT", sel, "RIGHT", -34, 0)
	sel.label:SetJustifyH("LEFT")
	if sel.label.SetWordWrap then sel.label:SetWordWrap(false) end   -- one line: a long choice is cut
	sel.label.tipsWhenCut = true   -- and the tooltip of the field says it whole (SPEC-27 LANG-60)
	sel.icon = Widgets.Icon(sel, "chevron", 18, "text-1", "OVERLAY")
	sel.icon:SetPoint("LEFT", sel, "LEFT", 12, 0)
	sel.icon:Hide()
	sel.arrow = Widgets.Icon(sel, "chevron", 18, "text-2", "OVERLAY")
	sel.arrow:SetPoint("RIGHT", sel, "RIGHT", -8, 0)
	Motion.Rotate(sel.arrow, -math.pi / 2, 0)   -- the chevron of the atlas points right: down while closed
	sel.choices = opts.choices or {}

	-- the popup: a child of the screen on the top strata (a catcher under it: a click outside closes) and the menu under
	-- the field
	local menuWidth = max(Widgets.MENU_MIN, width)
	sel.popup = CreateFrame("Frame", nil, UIParent)
	sel.popup:SetFrameStrata("FULLSCREEN_DIALOG")
	sel.popup:SetToplevel(true)
	sel.popup:SetClampedToScreen(true)
	sel.popup:SetPoint("TOPLEFT", sel, "BOTTOMLEFT", 0, -4)
	sel.popup:Hide()
	Theme.ScalePopup(sel.popup)   -- the interface size (#457)
	sel.catcher = CreateFrame("Button", nil, sel.popup)
	sel.catcher:SetFrameStrata("FULLSCREEN")
	sel.catcher:SetAllPoints(UIParent)
	sel.catcher:SetScript("OnClick", function() sel:Close() end)
	sel.list = Widgets.ChoiceList(sel.popup, { rows = rows, width = menuWidth, menu = true,
		scrollbar = true, onSelect = function(id) sel:Select(id) end })
	local top = 0
	if opts.filter then
		top = Widgets.HEIGHT.small + 4
		sel.find = Widgets.EditBox(sel.popup, { width = menuWidth, height = Widgets.HEIGHT.small, search = true,
			placeholder = opts.filterHint, onChange = function(text) sel:Filter(text) end,
			onEnter = function()
				local first = sel.shown and sel.shown[1]
				if first then sel:Select(first.id) else sel:Close() end
			end })
		sel.find:SetPoint("TOPLEFT", sel.popup, "TOPLEFT", 0, 0)
		sel.find:SetPoint("TOPRIGHT", sel.popup, "TOPRIGHT", 0, 0)
		sel.find.edit:SetScript("OnEscapePressed", function(self)
			self:ClearFocus()
			sel:Close()
		end)
	end
	sel.list:SetPoint("TOPLEFT", sel.popup, "TOPLEFT", 0, -top)
	sel.list:SetPoint("TOPRIGHT", sel.popup, "TOPRIGHT", 0, -top)
	-- the keys of the open menu; Esc closes the menu alone (UI-01). The keyboard is taken only while it is open and never
	-- in combat (the game guards SetPropagateKeyboardInput there); then Esc does what it did before.
	sel.popup:SetScript("OnKeyDown", function(self, key)
		local mine = key == "ESCAPE" or key == "UP" or key == "DOWN" or key == "ENTER"
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not mine) end
		if key == "ESCAPE" then sel:Close()
		elseif key == "UP" then sel.list:MoveCursor(-1)
		elseif key == "DOWN" then sel.list:MoveCursor(1)
		elseif key == "ENTER" then
			local id = sel.list:CursorChoice()
			if id ~= nil then sel:Select(id) else sel:Close() end
		end
	end)

	local function choiceOf(id)
		for _, c in ipairs(sel.choices) do if c.id == id then return c end end
	end
	local function textOf(id)
		local c = choiceOf(id)
		return c and c.text
	end
	-- the field's width in the menu's units: they differ for a field the interface size does not scale (the guild panel)
	local function fieldWidth()
		local mine, theirs = sel:GetEffectiveScale(), sel.popup:GetEffectiveScale()
		if mine and theirs and mine > 0 and theirs > 0 then return width * mine / theirs end
		return width
	end
	-- as wide as the field, wider for a longer choice, up to MENU_MAX
	local function size()
		local h = max(1, min(rows, #(sel.shown or sel.choices))) * sel.list.rowH + 8
		local probe, longest, icon = sel.list.rows[1].label, 0, false
		for _, c in ipairs(sel.choices) do
			probe:SetText(c.text or "")
			longest = max(longest, probe:GetStringWidth() or 0)
			icon = icon or c.icon ~= nil
		end
		local need = longest + 12 + (icon and 28 or 0) + 12 + 18 + 8 + (#sel.choices > rows and 18 or 0)
		local field = fieldWidth()
		menuWidth = min(Widgets.MENU_MAX, max(Widgets.MENU_MIN, field, math.ceil(need)))
		menuWidth = max(menuWidth, max(Widgets.MENU_MIN, field))   -- never narrower than the field
		sel.list:SetHeight(h)
		sel.list:SetWidth(menuWidth)
		sel.popup:SetSize(menuWidth, h + top)
	end
	-- the plain text of a choice, for the type-ahead: no colour codes, no pictures, lower case
	local function plain(text)
		text = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
		return text:lower()
	end
	function sel:Filter(text)
		local needle = plain(text):gsub("^%s+", ""):gsub("%s+$", "")
		local out = {}
		for _, c in ipairs(self.choices) do
			if needle == "" or plain(c.text):find(needle, 1, true) then out[#out + 1] = c end
		end
		self.shown = out
		self.list.cursor = nil
		self.list:SetChoices(out)
		if self.value ~= nil then self.list:Select(self.value) end
		size()
		return out
	end
	local function paint()
		local text = sel.value ~= nil and textOf(sel.value) or nil
		local icon = text and choiceOf(sel.value).icon
		sel.icon:SetShown(icon ~= nil)
		if icon then Assets.SetIcon(sel.icon, icon, true) end
		sel.label:SetPoint("LEFT", sel, "LEFT", icon and 38 or 12, 0)
		sel.label:SetText(text or opts.placeholder or "")
		Theme.SetScriptFont(sel.label, "Body", text and choiceOf(sel.value).script or nil)   -- LANG-34
		local classFile = text and choiceOf(sel.value).classFile
		if classFile then Widgets.PaintName(sel.label, classFile)
		else Theme.Text(sel.label, text and "text-1" or "text-3") end
	end
	local function outline()
		local off, open = not sel:IsEnabled(), sel.popup:IsShown()
		sel.focusRing:SetShown(open and not off)
		sel.ring:SetShown(not open or off)
		if off then Theme.Tint(sel.ring, "text-1", Theme.STATE.disabledContainer)
		else Theme.Tint(sel.ring, sel.hot and "text-2" or "outline") end
		Widgets.SetState(sel.over, Widgets.StateOf(sel))
	end
	function sel:SetChoices(list)
		self.choices = list or {}
		self.shown = nil
		self.list.cursor = nil
		self.list:SetChoices(self.choices)
		size()
		if self.value ~= nil and textOf(self.value) == nil then self.value = nil end
		if self.value ~= nil then self.list:Select(self.value) end
		paint()
	end
	function sel:Select(id, silent)
		if textOf(id) == nil then return false end
		local changed = self.value ~= id
		-- a redraw writes the value the field already has: an open menu stays as the player left it (#556)
		if silent and not changed then return true end
		self.value = id
		self.list:Select(id)
		paint()
		if not silent then self:Close() end
		if changed and not silent and opts.onSelect then opts.onSelect(id) end
		return true
	end
	function sel:Selected() return self.value end
	function sel:IsOpen() return self.popup:IsShown() end
	function sel:Open()
		if not self:IsEnabled() or #self.choices == 0 or self:IsOpen() then return end
		self.list.cursor = nil
		Theme.ApplyPopupScale(self.popup)
		size()   -- before Reveal: measuring writes into the first row, which Reveal paints again
		if self.find then
			self.find:SetText("")
			self:Filter("")
		end
		self.list:Reveal(self.value)
		self.popup:SetFrameLevel(max((self:GetFrameLevel() or 1) + 10, 10))
		self.popup:Show()
		local fight = InCombatLockdown and InCombatLockdown()
		if self.popup.EnableKeyboard then self.popup:EnableKeyboard(not fight) end
		if self.find then self.find:SetFocus() end
		Motion.FadeIn(self.popup, Motion.BASE)
		Motion.Rotate(self.arrow, math.pi / 2, Motion.BASE)   -- up while open
		outline()
	end
	function sel:Close()
		if not self.popup:IsShown() then return end
		if self.popup.EnableKeyboard then self.popup:EnableKeyboard(false) end
		if self.find then
			self.find:ClearFocus()
			if self.shown then
				self.shown = nil
				self.list:SetChoices(self.choices)
				if self.value ~= nil then self.list:Select(self.value) end
				size()
			end
		end
		self.popup:Hide()
		Motion.Rotate(self.arrow, -math.pi / 2, Motion.BASE)
		outline()
	end
	local setEnabled = sel.SetEnabled
	function sel:SetEnabled(enabled)
		setEnabled(self, enabled and true or false)
		if not enabled then self.hot = false; self:Close() end
		self.label:SetAlpha(enabled and 1 or Theme.STATE.disabledContent)
		self.icon:SetAlpha(enabled and 1 or Theme.STATE.disabledContent)
		self.arrow:SetAlpha(enabled and 1 or Theme.STATE.disabledContent)
		outline()
	end
	if Widgets.Tooltip then
		Widgets.Tooltip.Attach(sel, function(self)
			local text = not self:IsOpen() and self.value ~= nil and textOf(self.value) or nil
			if text and self.label.IsTruncated and self.label:IsTruncated() then return { text } end
		end, "BOTTOM")
	end
	sel:SetScript("OnClick", function(self) if self:IsOpen() then self:Close() else self:Open() end end)
	sel:SetScript("OnHide", function(self) self:Close() end)
	sel:SetScript("OnEnter", function(self) self.hot = true; outline() end)
	sel:SetScript("OnLeave", function(self) self.hot, self.pressed = false, false; outline() end)
	sel:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.pressed = true; outline() end end)
	sel:SetScript("OnMouseUp", function(self) self.pressed = false; outline() end)
	sel:SetChoices(sel.choices)
	if opts.value ~= nil then sel:Select(opts.value, true) end
	return sel
end

-- --- ListPick ---------------------------------------------------------------------------------------------------------

-- The list at the left of a page (the professions of Recipes and Levelling, the characters of the Diary, the steps of the
-- public profile) as a menu in the page's toolbar, when the page is narrower than Widgets.PICK_NARROW points (issue #755,
-- step 4; docs/specs/ui-style.md §9.11.1, rule 2): then the page has no column of icons beside it. It is a Widgets.Select that
-- follows the items of the page's Widgets.SideMenu, so the two never say different things; the page shows one of them.
-- :Follow(menu) takes the menu's items and its open row (no heading, no divider, a dimmed item in text-3, the note after
-- the name), and writes nothing: a choice goes to `onSelect`, the same function as the menu's.
Widgets.PICK_NARROW = 700   -- a page narrower than this shows its list as a menu
Widgets.PICK_ROW = 40       -- the toolbar row that holds it: the field (32) and 8 under it
Widgets.PICK_WIDTH = 240
function Widgets.ListPick(parent, onSelect, opts)
	opts = opts or {}
	local pick = Widgets.Select(parent, { width = opts.width or Widgets.PICK_WIDTH, onSelect = onSelect, placeholder = opts.placeholder })
	-- the field is made when it shows (a page that is not narrow pays nothing): :Follow only says which menu it follows
	function pick:Draw()
		local menu, choices = self.followed, {}
		if not menu then return end
		self.stale = nil
		for _, item in ipairs(menu:Items() or {}) do
			if not item.heading then
				local text = tostring(item.text or "")
				local note = item.note or (type(item.badge) == "number" and item.badge > 0 and item.badge or nil)   -- what is still missing, as the menu's count
				if note then text = text .. "  " .. tostring(note) end
				choices[#choices + 1] = { id = item.id, text = text, icon = item.icon, classFile = item.classFile,
					token = item.dim and "text-3" or nil }
			end
		end
		self:SetChoices(choices)
		if menu.active ~= nil then self:Select(menu.active, true) end
	end
	function pick:Follow(menu)
		self.followed = menu
		if self:IsVisible() then self:Draw() else self.stale = true end
	end
	pick:HookScript("OnShow", function(self) if self.stale then self:Draw() end end)
	return pick
end

-- --- Snackbar ---------------------------------------------------------------------------------------------------------

-- A short confirmation at the bottom right of `host` (docs/specs/ui-style.md §9.6): 380 x 48, radius 4,
-- inverse-surface with the text in inverse-on-surface, shown for 4 s with a fade. :Say(text, tone, seconds) (the tone
-- of M6.11 is accepted and not drawn: a snackbar has one look), :Dismiss(), :Message() (:Show and :Hide stay the
-- frame's own).
function Widgets.Snackbar(host)
	local sb = CreateFrame("Frame", nil, host)
	sb:SetSize(380, 48)
	sb:SetFrameStrata("DIALOG")
	sb:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -16, 16)
	sb.parts = Theme.Panel(sb, { radius = "extra-small", fill = "inverse-surface", border = false, shadow = true })
	sb.text = Theme.NewText(sb, "Body", "inverse-on-surface")
	sb.text:SetPoint("LEFT", sb, "LEFT", 16, 0)
	sb.text:SetPoint("RIGHT", sb, "RIGHT", -16, 0)
	sb.text:SetJustifyH("LEFT")
	sb.ticket = 0
	sb:Hide()
	function sb:Say(text, _, seconds)
		self.ticket = self.ticket + 1
		local mine = self.ticket
		self.text:SetText(text or "")
		self:SetFrameLevel(host:GetFrameLevel() + 20)
		Motion.FadeIn(self, Motion.BASE)
		C_Timer.After(seconds or 4, function()
			if self.ticket == mine and self:IsShown() then Motion.FadeOut(self, Motion.BASE) end
		end)
	end
	function sb:Dismiss()
		self.ticket = self.ticket + 1
		Motion.Fade(self, 0, 0)
		self:Hide()
		self:SetAlpha(1)
	end
	function sb:Message() return self.text:GetText() end
	return sb
end

-- --- Skeleton ---------------------------------------------------------------------------------------------------------

-- A loading placeholder: a rounded surface-3 rectangle whose alpha pulses while it is shown (still with animations off).
-- The data of the addon is local, so this serves the few things that take a moment (a sync, the item cache).
function Widgets.Skeleton(parent, width, height)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width or 120, height or 14)
	f.fill = Theme.Slice(f, "rr_fill_8", "surface-3", "BACKGROUND")
	f.fill:SetAllPoints(f)
	f.pulse = Motion.Pulse(f, 0.35, 1, 0.9)
	f:SetScript("OnShow", function() f.pulse.Start() end)
	f:SetScript("OnHide", function() f.pulse.Stop() end)
	return f
end

-- --- Class mark -------------------------------------------------------------------------------------------------------

-- The square's colour: the game's class colour, on a light theme darkened until the square can be seen (a priest's white
-- square on white was invisible). Runs when painted and on every change of theme.
local function showClassColour(square, themeId)
	local c = square.rgb
	if not c then return end
	local r, g, b = Theme.Readable(c[1], c[2], c[3], themeId, Theme.MARK_CONTRAST)
	square:SetVertexColor(r, g, b, 1)
	if square.glow then square.glow:SetVertexColor(r, g, b, 0.5) end
end

-- The square of 10 pt next to a player's name, with the small glow of the site ("the name in the class colour with a
-- square that shines"): returns the texture; `.glow` is the glow behind it. Both stay hidden until Widgets.PaintClassMark gives
-- them the class colour (a colour of the game, not of a theme).
function Widgets.ClassMark(parent, size)
	size = size or 10
	local square = Theme.Slice(parent, "rr_fill_8", nil, "ARTWORK")
	square:SetSize(size, size)
	square:Hide()
	square.glow = Theme.Glow(parent, "glow_s", nil, { layer = "BACKGROUND" })
	square.glow:SetSize(size * 2.6, size * 2.6)
	square.glow:SetPoint("CENTER", square, "CENTER", 0, 0)
	Theme.GlowShow(square.glow, false)
	Theme.Call(square, showClassColour)
	return square
end

-- Colours the square and its glow (class colours come from the game: r, g, b in 0..1) and shows them.
function Widgets.PaintClassMark(square, r, g, b)
	square.rgb = square.rgb or {}
	square.rgb[1], square.rgb[2], square.rgb[3] = r, g, b
	showClassColour(square)
	square:Show()
	if square.glow then Theme.GlowShow(square.glow, true) end
end

-- Hides the square and its glow (a pooled row that shows no class).
function Widgets.ClearClassMark(square)
	square:Hide()
	if square.glow then Theme.GlowShow(square.glow, false) end
end

-- --- Menu -------------------------------------------------------------------------------------------------------------

-- A popup list under an anchor, for the choices that are checks rather than one pick (the Roster's column chooser): no
-- UIDropDownMenu, which taints. It has the look of the menu of a Widgets.Select (docs/specs/ui-style.md §9.6;
-- Widgets.MenuSurface): flat surface-3 with an outline, no radius, no shadow, 112 to 280 wide (220 by default), rows of
-- 32 on one line with 12 points each side. Where one entry is the choice, it is washed in control-active with the tick
-- at its right; where several can be on (an item with keepOpen) each has its tick at the left and no wash.
-- items = { { text, checked, onClick(item), keepOpen, header, token?, script?, icon? } }: a click runs onClick and closes the menu,
-- unless the item has keepOpen (its check flips and the menu stays: several columns in a row); a `header` is a heading,
-- not a choice; `icon` (a name of UI/Assets.lua) is drawn before the label. One menu is open at a time; a click anywhere else or Esc closes it.
-- Widgets.Menu.Show(anchor, items, width) -> the frame, .Hide(), .IsOpen(), .frame (rows in .frame.rows, the items in .frame.items).
local Menu = {}
Widgets.Menu = Menu
local MENU_ROW, MENU_WIDTH, MENU_MIN, MENU_MAX, MENU_NAME = 32, 220, 112, 280, "AzerothAccordKitMenu"
local MENU_PAD, MENU_EDGE, MENU_LEAD = 4, 12, 12 + 18 + 8   -- over and under the rows; a side; a side with a mark in it

local function buildMenu()
	local menu = CreateFrame("Frame", MENU_NAME, UIParent)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	Widgets.MenuSurface(menu)
	menu.rows, menu.items = {}, {}
	menu.catcher = CreateFrame("Button", nil, UIParent)
	menu.catcher:SetAllPoints(UIParent)
	menu.catcher:SetFrameStrata("FULLSCREEN")
	menu.catcher:SetScript("OnClick", function() Menu.Hide() end)
	menu.catcher:Hide()
	menu:SetScript("OnHide", function() menu.catcher:Hide() end)
	menu:Hide()
	Theme.ScalePopup(menu, function(self) return self:GetWidth(), self:GetHeight() end)
	Widgets.CloseOnEscape(MENU_NAME)
	return menu
end

-- The marks of a row: the tick at the left among several (menu.several), else the wash and the tick at the right.
local function paintChosen(menu, row)
	local it = row.item
	if not it then return end   -- its click opened a shorter menu
	local on = it.checked == true and not it.header
	row.check:SetShown(not it.header and (it.icon ~= nil or (on and menu.several)))
	row.tick:SetShown(on and (it.icon ~= nil or not menu.several))
	row.mark:SetShown(on and not menu.several)
end

local function menuRow(menu, i)
	local row = CreateFrame("Button", nil, menu)
	row:SetHeight(MENU_ROW)
	Widgets.MenuChosen(row)
	-- the hover: a state layer of text-1 at 8 % (docs/specs/ui-style.md §9.2, M12.6)
	row.hover = Widgets.StateLayer(row, "text-1", { layer = "BORDER", fade = false })
	row.check = Widgets.Icon(row, "check", 18, "control-active")   -- at the left: the item's icon, or the tick among several
	row.check:SetPoint("LEFT", row, "LEFT", MENU_EDGE, 0)
	row.label = Theme.NewText(row, "Body", "text-1")
	row.label:SetJustifyH("LEFT")
	row:SetScript("OnEnter", function(self) if self.item and not self.item.header then Widgets.SetState(self.hover, "hover") end end)
	row:SetScript("OnLeave", function(self) Widgets.SetState(self.hover, nil) end)
	row:SetScript("OnClick", function(self)
		local it = self.item
		if not it or it.header then return end
		if it.onClick then it.onClick(it) end
		if it.keepOpen then
			it.checked = not it.checked
			paintChosen(menu, self)
		else
			Menu.Hide()
		end
	end)
	Widgets.TipWhenCut(row, function(self) return self.item and self.item.text end)
	menu.rows[i] = row
	return row
end

function Menu.Show(anchor, items, width)
	local menu = Menu.frame
	if not menu then menu = buildMenu(); Menu.frame = menu end
	menu.items, menu.width = items or {}, min(MENU_MAX, max(MENU_MIN, width or MENU_WIDTH))
	menu:SetSize(menu.width, 2 * MENU_PAD + #menu.items * MENU_ROW)
	-- the room beside the labels, the same for every row: a mark at the left (an icon, a tick among several), a tick at the right
	local left, right = false, false
	menu.several = false
	for _, item in ipairs(menu.items) do if item.keepOpen and not item.header then menu.several = true end end
	for _, item in ipairs(menu.items) do
		left = left or menu.several or item.icon ~= nil
		right = right or (item.checked == true and (item.icon ~= nil or not menu.several))
	end
	Theme.ApplyPopupScale(menu)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	for i, item in ipairs(menu.items) do
		local row = menu.rows[i] or menuRow(menu, i)
		row.item = item
		row:SetWidth(menu.width - 2)   -- inside the ring
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -MENU_PAD - (i - 1) * MENU_ROW)
		ns.Assets.SetIcon(row.check, item.icon or "check")
		Theme.Tint(row.check, item.icon and "text-2" or "control-active")
		paintChosen(menu, row)
		row.label:ClearAllPoints()
		row.label:SetPoint("LEFT", row, "LEFT", left and not item.header and MENU_LEAD or MENU_EDGE, 0)
		row.label:SetPoint("RIGHT", row, "RIGHT", right and -MENU_LEAD or -MENU_EDGE, 0)
		row.label:SetText(item.text or "")
		Theme.SetScriptFont(row.label, "Body", item.script)   -- LANG-34: a language written in its own script
		Theme.Text(row.label, item.header and "text-2" or item.token or "text-1")
		Widgets.SetState(row.hover, nil)
		row:Show()
	end
	for i = #menu.items + 1, #menu.rows do menu.rows[i].item = nil; menu.rows[i]:Hide() end
	menu:SetFrameLevel(max((anchor.GetFrameLevel and anchor:GetFrameLevel() or 1) + 10, 1))
	menu.catcher:Show()
	menu:Show()
	Widgets.HoldEscape(menu, MENU_NAME)   -- Esc closes the menu alone, not the dialog or the window under it (UI-01)
	Motion.FadeIn(menu, Motion.FAST)
	return menu
end

function Menu.Hide()
	if Menu.frame then Menu.frame:Hide() end
end

function Menu.IsOpen()
	return Menu.frame ~= nil and Menu.frame:IsShown() == true
end
