-- The widget kit (M6.11): Button, IconButton, Card, Divider, Badge, Tabs, Segmented, Chip, ChipRow, TitleBar, Dialog,
-- SideSheet, EditBox, ChoiceList, Switch, Slider, Select, Snackbar, Skeleton, ClassMark, ThinBar, Tooltip, Menu and
-- DataTable (docs/specs/ui-style.md §3). Every widget builds in every theme, follows Theme.Apply without /reload, takes
-- its texts only from what the caller passes, and behaves with the effects and animations preferences off.
-- The measurements, colour roles and states of each component are those of ui-style §9.6 (Material 3, M12.7).
-- Adapted from FDCP's Tests/test_controls.lua and the widget parts of its UI tests, same owner, GPL-3.0 (ADR 0021).

local function Widgets() return AzerothAccord.Widgets end
local function Th() return AzerothAccord.Theme end
local function M() return AzerothAccord.Motion end
local function C() return AzerothAccord.Config end
local W = T.include("widgets.lua")
before_boot(function() W.record() end)
local groupOf, first, groupKind = W.group, W.first, W.groupKind
-- how wide the client draws a text: a widget that fits its text is asked with its own
local function wide(text) return text:GetStringWidth() end
-- the alpha the last fade of `region` goes to
local function fadesTo(region) return Mock.Look(first(groupOf(region))).toAlpha end
-- the client's answer for where the pointer is, for a frame that the test put nowhere
local function pointerOn(frame, on) frame.IsMouseOver = function() return on end end
local function r1(texture) return (texture:GetVertexColor()) end
local function token1(token, id) return (Th().Color(token, id)) end
-- the colour a texture shows, through its vertex colour or its solid colour
local function colourOf(texture)
	if texture._asset == "outline" then texture = texture.top end   -- Theme.Outline: four textures that share a colour
	local look = Mock.Look(texture)
	return look.color or look.vertexColor
end
local function shows(texture, token, what)
	local r, g, b = Th().Color(token)
	local got = colourOf(texture)
	truthy(got, (what or token) .. ": the texture has no colour")
	near(got[1], r, 1e-6, what or token); near(got[2], g, 1e-6, what or token); near(got[3], b, 1e-6, what or token)
end
local function alphaOf(texture) return colourOf(texture)[4] end
local function inks(fs, token, what)
	local r, g, b = Th().Color(token)
	local fr, fg, fb = fs:GetTextColor()
	near(fr, r, 1e-6, what or token); near(fg, g, 1e-6, what or token); near(fb, b, 1e-6, what or token)
end

-- every region of a frame and of its children, depth first
local function walk(frame, fn)
	fn(frame)
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do fn(region) end
		for _, child in ipairs({ frame:GetChildren() }) do walk(child, fn) end
	end
end
local function count(frame)
	local n = 0
	walk(frame, function() n = n + 1 end)
	return n
end
-- what the colours of a frame tree look like, as one string (textures: vertex colour and solid colour; texts: colour)
local function snapshot(frame)
	local parts = {}
	walk(frame, function(w)
		local kind = w:GetObjectType()
		if kind == "Texture" then
			local look = Mock.Look(w)
			local v = look.vertexColor or { 1, 1, 1, 1 }
			local s = ("T%.3f,%.3f,%.3f,%.3f"):format(v[1], v[2], v[3], v[4])
			if look.color then
				s = s .. ("|%.3f,%.3f,%.3f,%.3f"):format(look.color[1], look.color[2], look.color[3], look.color[4] or 1)
			end
			parts[#parts + 1] = s
		elseif kind == "FontString" or kind == "EditBox" then
			local c = Mock.Look(w).textColor or { 1, 1, 1, 1 }
			parts[#parts + 1] = ("F%.3f,%.3f,%.3f,%.3f"):format(c[1], c[2], c[3], c[4])
		end
	end)
	return table.concat(parts, ";")
end
local function texts(frame)
	local out = {}
	walk(frame, function(w)
		local kind = w:GetObjectType()
		if (kind == "FontString" or kind == "EditBox") and (w:GetText() or "") ~= "" then out[#out + 1] = w:GetText() end
	end)
	return out
end

-- Every widget once, with sentinel texts ("QZ<n>": capitals, so that DataTable's upper-casing of a title leaves them alone).
-- `text` is true when the widget shows text at all.
local function builders()
	local members = {}
	for i = 1, 5 do members[i] = { name = "QZ" .. i, level = i * 10 } end
	return {
		{ "Button filled", true, function(p) return Widgets().Button(p, { text = "QZ1", style = "filled", icon = "plus" }) end },
		{ "Button tonal", true, function(p) return Widgets().Button(p, { text = "QZ1", style = "tonal" }) end },
		{ "Button outlined", true, function(p) return Widgets().Button(p, { text = "QZ1", style = "outlined" }) end },
		{ "Button text", true, function(p) return Widgets().Button(p, { text = "QZ1", style = "text" }) end },
		{ "IconButton", false, function(p) return Widgets().IconButton(p, { icon = "cross" }) end },
		{ "Divider", false, function(p) local f = CreateFrame("Frame", nil, p); Widgets().Divider(f); return f end },
		{ "SideSheet", true, function(p)
			local f = Widgets().SideSheet(p, {})
			f.title:SetText("QZ1"); f.subtitle:SetText("QZ2")
			return f
		end },
		{ "ChipRow", true, function(p)
			local r = Widgets().ChipRow(p)
			r:SetItems({ { id = "a", text = "QZ1" }, { id = "b", text = "QZ2" } }, "a")
			return r
		end },
		{ "ModeMenu", true, function(p)
			local r = Widgets().ModeMenu(p, nil, { label = "QZ3" })
			r:SetItems({ { id = "a", text = "QZ1" }, { id = "b", text = "QZ2" } }, "a")
			return r
		end },
		{ "SideMenu", true, function(p)
			local m = Widgets().SideMenu(p)
			m:SetItems({ { id = "a", text = "QZ1", icon = "inbox" }, { id = "b", text = "QZ2", icon = "paid" } }, "a")
			return m
		end },
		{ "SideMenu pages", true, function(p)
			local m = Widgets().SideMenu(p, nil, { pageMenu = true })
			m:SetItems({ { id = "h", heading = true, text = "QZ3" }, { id = "a", text = "QZ1", icon = "inbox", group = "h", new = true }, { id = "b", text = "QZ2", icon = "paid", group = "h" } }, "a")
			return m
		end },
		{ "Card", false, function(p) return Widgets().Card(p, { hover = true, shadow = true }) end },
		{ "Badge", true, function(p) return Widgets().Badge(p, "QZ1", "ok") end },
		{ "Tabs", true, function(p)
			local t = Widgets().Tabs(p, { { id = "a", text = "QZ1", badge = "QZ2" }, { id = "b", text = "QZ3" } })
			t:Select("a")
			return t
		end },
		{ "Segmented", true, function(p)
			local s = Widgets().Segmented(p, { { id = "a", text = "QZ1" }, { id = "b", text = "QZ2" } })
			s:Select("a")
			return s
		end },
		{ "Chip", true, function(p) local c = Widgets().Chip(p, { text = "QZ1" }); c:SetSelected(true); return c end },
		{ "TitleBar", true, function(p) return Widgets().TitleBar(p, { title = "QZ1", subtitle = "QZ2", closeLabel = "QZ3" }) end },
		{ "Dialog", false, function(p) return Widgets().Dialog(p, nil, {}) end },
		{ "EditBox", true, function(p) return Widgets().EditBox(p, { placeholder = "QZ1" }) end },
		{ "ChoiceList", true, function(p)
			local l = Widgets().ChoiceList(p, {})
			l:SetChoices({ { id = 1, text = "QZ1" }, { id = 2, text = "QZ2" } })
			l:Select(1)
			return l
		end },
		{ "Switch", false, function(p) return Widgets().Switch(p, { on = true }) end },
		{ "Slider", false, function(p) return Widgets().Slider(p, { min = 0, max = 10, value = 4 }) end },
		{ "Select", true, function(p)
			return Widgets().Select(p, { placeholder = "QZ1", choices = { { id = "a", text = "QZ2" }, { id = "b", text = "QZ3" } } })
		end },
		{ "Menu", true, function(p)
			return Widgets().Menu.Show(p, { { text = "QZ1", header = true }, { text = "QZ2", checked = true }, { text = "QZ3" } })
		end },
		{ "Snackbar", true, function(p) local s = Widgets().Snackbar(p); s:Say("QZ1", "ok"); return s end },
		{ "Skeleton", false, function(p) return Widgets().Skeleton(p, 100, 12) end },
		{ "ThinBar", false, function(p) local b = Widgets().ThinBar(p, { width = 100 }); b:SetFraction(0.5); return b end },
		{ "DataTable", true, function(p)
			local t = Widgets().DataTable(p, {
				{ id = "name", title = "QZ1", text = function(d) return d.name end },
				{ id = "level", title = "QZ2", mono = true, align = "RIGHT", text = function(d) return "QZ" .. d.level end,
					value = function(d) return d.level end },
			}, { emptyText = "QZ9" })
			t:SetData(members)
			t:SortBy("name")
			return t
		end },
	}
end

describe("the kit", function()
	it("is ns.Widgets: the old look (Skin, Base) is gone (M6.14)", function()
		truthy(AzerothAccord.Widgets)
		isNil(rawget(AzerothAccord, "Kit"), "no second name for the kit (ns.Kit until M6.14)")
		isNil(AzerothAccord.Skin, "UI/Skin.lua is gone")
		for _, name in ipairs({ "Button", "Card", "Badge", "Tabs", "Segmented", "Chip", "TitleBar", "Dialog", "EditBox",
			"ChoiceList", "Switch", "Slider", "Select", "Snackbar", "Skeleton", "ClassMark", "PaintClassMark", "ThinBar",
			"DataTable", "Text", "RowHover", "PaintName", "ChipRow", "ModeMenu", "SideMenu" }) do
			eq(type(Widgets()[name]), "function", name)
		end
		eq(type(Widgets().Tooltip.Show), "function")
		eq(type(Widgets().Menu.Show), "function")
		isNil(Widgets().ShowMenu, "the old menu is gone")
		isNil(Widgets().SetTooltip, "the old tooltip is gone")
	end)
end)

describe("every widget in every theme", function()
	it("builds without an error and without a failed repaint", function()
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			local before = Th().applyFailures or 0
			local parent = CreateFrame("Frame")
			for _, b in ipairs(builders()) do
				local ok, frame = pcall(b[3], parent)
				truthy(ok, id .. " " .. b[1] .. ": " .. tostring(frame))
				truthy(frame:GetObjectType(), b[1])
			end
			Th().Apply(id)   -- a repaint of everything that was built
			eq(Th().applyFailures or 0, before, id .. ": a region failed to repaint (" .. tostring(Th().lastFailure) .. ")")
		end
	end)

	it("follows a change of theme: the colours change and come back, without /reload", function()
		local parent = CreateFrame("Frame")
		local built = {}
		for _, b in ipairs(builders()) do built[#built + 1] = { name = b[1], frame = b[3](parent) } end
		local before = {}
		for i, b in ipairs(built) do before[i] = snapshot(b.frame) end
		Th().Apply("aurora")
		for i, b in ipairs(built) do
			ne(snapshot(b.frame), before[i], b.name .. " did not follow the theme")
		end
		Th().Apply("nebula")
		for i, b in ipairs(built) do eq(snapshot(b.frame), before[i], b.name .. " did not come back") end
	end)

	it("shows tokens of the current theme: surfaces, text and the accent", function()
		local parent = CreateFrame("Frame")
		local card = Widgets().Card(parent, {})
		local badge = Widgets().Badge(parent, "QZ1", "err")
		local bar = Widgets().ThinBar(parent, { width = 100 })
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			near(r1(card.parts.fill), token1("surface-1", id), 1e-6, id)
			near(r1(badge.fill), token1("err", id), 1e-6, id)
			near((badge.label:GetTextColor()), token1("on-error", id), 1e-6, id)
			near(Mock.Look(bar.track).color[1], token1("surface-3", id), 1e-6, id)
			near(Mock.Look(bar.fill).color[1], token1("accent", id), 1e-6, id)
		end
	end)
end)

describe("text comes only from the caller", function()
	it("no widget shows a word it was not given", function()
		local parent = CreateFrame("Frame")
		for _, b in ipairs(builders()) do
			local frame = b[3](parent)
			local seen = texts(frame)
			if b[2] then truthy(#seen > 0, b[1] .. " shows no text at all") end
			for _, text in ipairs(seen) do
				truthy(text:match("^QZ%d+$"), ("%s shows %q, which no caller passed"):format(b[1], text))
			end
		end
	end)

	it("a widget built without texts shows none", function()
		local parent = CreateFrame("Frame")
		local frames = {
			Widgets().Button(parent, {}), Widgets().Chip(parent, {}), Widgets().TitleBar(parent, {}), Widgets().EditBox(parent, {}),
			Widgets().Select(parent, {}), Widgets().Tabs(parent, { { id = "a" } }), Widgets().Segmented(parent, { { id = "a" } }),
			Widgets().DataTable(parent, { { id = "x", text = function() return nil end } }, {}),
		}
		for i, f in ipairs(frames) do eq(#texts(f), 0, "widget " .. i) end
	end)
end)

describe("button (ui-style §9.6)", function()
	local function button(style, opts)
		opts = opts or {}
		opts.text, opts.style = opts.text or "Go", style
		return Widgets().Button(CreateFrame("Frame"), opts)
	end

	it("is 40 high (36 in a toolbar) with the full shape, and its label is label large", function()
		local b = button("filled")
		eq(b:GetHeight(), 40)
		eq(b.fill._asset, "rr_fill_20")
		eq(button("filled", { dense = true }):GetHeight(), 36)
		eq(button("filled", { dense = true }).fill._asset, "rr_fill_18")
		eq(button("outlined", { height = 28 }).ring._asset, "rr_ring_12", "a lower button keeps its ends round")
		eq(b.label:GetFontObject(), Th().Font("label-large"))
	end)

	it("filled: accent and on-accent; tonal: secondary-container; outlined: a border and text-2; text: accent-text", function()
		local filled = button("filled")
		shows(filled.fill, "accent"); inks(filled.label, "on-accent"); falsy(filled.ring)
		local tonal = button("tonal")
		shows(tonal.fill, "secondary-container"); inks(tonal.label, "on-secondary-container"); falsy(tonal.ring)
		local outlined = button("outlined")
		falsy(outlined.fill); shows(outlined.ring, "outline"); inks(outlined.label, "text-2")
		local plain = button("text")
		falsy(plain.fill); falsy(plain.ring); inks(plain.label, "accent-text")
	end)

	it("is one of the four kinds, tonal by default, 40 high or 36 dense (the names of M6.11 are gone, M12.8)", function()
		eq(button(nil).kind, "tonal")
		eq(button("primary").kind, "tonal")
		eq(button("filled"):GetHeight(), Widgets().HEIGHT.button)
		eq(button("filled", { dense = true }):GetHeight(), Widgets().HEIGHT.dense)
		isNil(Widgets().BUTTON_ALIASES)
	end)

	it("pads 24 at each side (16 before an icon, 12 for a text button) and fits its text unless given a width", function()
		local clicked = 0
		local b = button("filled", { text = "A longer label", onClick = function() clicked = clicked + 1 end })
		truthy(wide(b.label) > 0); eq(b:GetWidth(), 24 + wide(b.label) + 24)
		local plain = button("text", { text = "A longer label" })
		eq(plain:GetWidth(), 12 + wide(plain.label) + 12)
		local icon = button("tonal", { text = "A longer label", icon = "download" })
		eq(icon:GetWidth(), 16 + 20 + 8 + wide(icon.label) + 24)
		eq(icon.icon:GetWidth(), 20)
		local _, relative, relPoint, x = icon.icon:GetPoint(1)
		eq(relative, icon.label); eq(relPoint, "LEFT"); eq(x, -8)
		inks(icon.label, "on-secondary-container"); shows(icon.icon, "on-secondary-container")
		b:SetLabel("Hi")
		eq(b:GetWidth(), 64)
		eq(b:GetLabel(), "Hi")
		local fixed = button("tonal", { width = 150 })
		fixed:SetLabel("Short")
		eq(fixed:GetWidth(), 150, "a width is a minimum")
		-- a longer label (a translation 30 % longer) grows a button without an icon too (review UI-11)
		fixed:SetLabel("A much longer label than the width")
		truthy(24 + wide(fixed.label) + 24 > 150); eq(fixed:GetWidth(), 24 + wide(fixed.label) + 24)
		eq(fixed:LabelledWidth(), fixed:GetWidth())
		Mock.RunScript(b, "OnClick")
		eq(clicked, 1)
	end)

	it("only the filled button has a glow (with the effects on)", function()
		truthy(button("filled").glow)
		for _, style in ipairs({ "tonal", "outlined", "text" }) do falsy(button(style).glow, style) end
	end)

	it("hover lays an 8 % state layer in the label's colour, pressed 10 %, both faded in 120 ms (M12.6)", function()
		local b = button("tonal")
		shows(b.over, "on-secondary-container")
		Mock.RunScript(b, "OnEnter")
		eq(fadesTo(b.over), 0.08)
		W.lasts(first(groupOf(b.over)), 0.12)
		Mock.RunScript(b, "OnMouseDown")
		eq(fadesTo(b.over), 0.10)
		Mock.RunScript(b, "OnMouseUp")
		eq(fadesTo(b.over), 0.08)   -- still over it
		Mock.RunScript(b, "OnLeave")
		eq(fadesTo(b.over), 0)
	end)

	it("a disabled button shows its content at 38 %, its container at 12 % of text-1 and no layer (M12.6)", function()
		local b = button("tonal", { icon = "plus" })
		b:SetEnabled(false)
		near(b.label:GetAlpha(), 0.38, 1e-9)
		near(b.icon:GetAlpha(), 0.38, 1e-9)
		shows(b.fill, "text-1"); near(alphaOf(b.fill), 0.12, 1e-6)
		Mock.RunScript(b, "OnEnter")
		eq(fadesTo(b.over), 0)
		b:SetEnabled(true)
		eq(b.label:GetAlpha(), 1)
		shows(b.fill, "secondary-container")
		local o = button("outlined")
		o:SetEnabled(false)
		shows(o.ring, "text-1"); near(alphaOf(o.ring), 0.12, 1e-6)
		local f = button("filled")
		f:SetEnabled(false)
		falsy(f.glow:IsShown(), "a disabled filled button has no glow")
		f:SetEnabled(true)
		truthy(f.glow:IsShown())
	end)

	it("the layer has the colour of the content: darker, not whiter, on Aurora (M12.6)", function()
		local b = button("outlined")
		shows(b.over, "text-2")
		Th().Apply("aurora")
		near(r1(b.over), token1("text-2", "aurora"), 1e-6)
		truthy(r1(b.over) < 0.3, "Aurora's text-2 is a dark blue")
		near(r1(button("filled").over), token1("on-accent", "aurora"), 1e-6)
		Th().Apply("nebula")
	end)

	it("a press shrinks the button to 0.97 in 120 ms and releases it in 120 ms", function()
		local b = button("filled")
		Mock.RunScript(b, "OnMouseDown")
		local down, up = groupKind(b, "Scale"), nil
		for _, g in ipairs(W.groups(b)) do if g ~= down and first(g):GetObjectType() == "Scale" then up = g end end
		truthy(down:IsPlaying())
		W.lasts(first(down), 0.12); eq(Mock.Look(first(down)).smoothing, "OUT")
		eq(Mock.Look(first(down)).scaleTo[1], 0.97)
		Mock.RunScript(b, "OnMouseUp")
		falsy(down:IsPlaying()); truthy(up:IsPlaying())
		eq(Mock.Look(first(up)).scaleTo[1], 1)
	end)

	it("with Animations off the layers and the press change nothing but the alpha, at once", function()
		C():Set("account.settings.animations", false)
		local b = button()
		Mock.RunScript(b, "OnEnter")
		near(b.over:GetAlpha(), 0.08, 1e-9)
		eq(#W.groups(b.over), 0)
		Mock.RunScript(b, "OnMouseDown")
		near(b.over:GetAlpha(), 0.10, 1e-9)
		falsy(groupKind(b, "Scale"):IsPlaying())
		Mock.RunScript(b, "OnLeave")
		eq(b.over:GetAlpha(), 0)
	end)
end)

describe("a confirm button and a double click (review UI-03)", function()
	it("does not take a click that lands within CONFIRM_GUARD of its label's change", function()
		local armed, done = false, 0
		local b
		b = Widgets().Button(CreateFrame("Frame"), { text = "Vote", confirm = true, onClick = function(self)
			if not armed then armed = true; self:SetLabel("Confirm") return end
			armed = false; done = done + 1; self:SetLabel("Vote")
		end })
		b:Click()
		eq(b:GetLabel(), "Confirm")
		b:Click()   -- the second click of a double click
		eq(done, 0, "a double click does not confirm")
		Mock.Advance(Widgets().CONFIRM_GUARD + 0.1)
		b:Click()
		eq(done, 1)
		-- a button without `confirm` takes every click, as before
		local n = 0
		local plain = Widgets().Button(CreateFrame("Frame"), { text = "A", onClick = function(self) n = n + 1; self:SetLabel("B" .. n) end })
		plain:Click(); plain:Click()
		eq(n, 2)
	end)
end)

describe("icon button (ui-style §9.6)", function()
	it("is 40 (32 dense) with an icon of 20 in text-2 and a round state layer", function()
		local n = 0
		local b = Widgets().IconButton(CreateFrame("Frame"), { icon = "cross", onClick = function() n = n + 1 end })
		eq(b:GetWidth(), 40); eq(b:GetHeight(), 40)
		eq(b.icon:GetWidth(), 20); eq(b.icon:GetHeight(), 20)
		shows(b.icon, "text-2")
		eq(b.over:GetTexture(), AzerothAccord.Assets.textures.circle.path)
		shows(b.over, "text-2")
		eq(Widgets().IconButton(CreateFrame("Frame"), { icon = "cross", dense = true }):GetWidth(), 32)
		Mock.RunScript(b, "OnEnter")
		eq(fadesTo(b.over), 0.08)
		Mock.RunScript(b, "OnMouseDown")
		eq(fadesTo(b.over), 0.10)
		Mock.RunScript(b, "OnLeave")
		eq(fadesTo(b.over), 0)
		b:Click()
		eq(n, 1)
		b:SetIcon("heart")
		local l, r, t, bottom = AzerothAccord.Assets.IconCoords("heart")
		deepEq(Mock.Look(b.icon).texCoord, { l, r, t, bottom })
		b:SetEnabled(false)
		near(b.icon:GetAlpha(), 0.38, 1e-9)
		b:Click()
		eq(n, 1)
	end)

	it("says what it does in a tooltip when it is given one", function()
		local b = Widgets().IconButton(CreateFrame("Frame"), { icon = "cross", tooltip = "Close" })
		Mock.RunScript(b, "OnEnter")
		deepEq(Widgets().Tooltip.Lines(), { "Close" })
		Mock.RunScript(b, "OnLeave")
		falsy(Widgets().Tooltip.IsShown())
	end)
end)

describe("effects off", function()
	it("glows, shadows and the title glow go away and come back with the preference", function()
		local parent = CreateFrame("Frame")
		local primary = Widgets().Button(parent, { style = "filled" })
		local card = Widgets().Card(parent, { shadow = true })
		local bar = Widgets().TitleBar(parent, { title = "QZ1" })
		truthy(primary.glow:IsShown()); truthy(card.parts.shadow:IsShown()); truthy(bar.logoGlow:IsShown())
		C():Set("account.settings.effects", false)
		falsy(primary.glow:IsShown()); falsy(card.parts.shadow:IsShown()); falsy(bar.logoGlow:IsShown())
		falsy(bar.titleGlow:IsShown())
		local later = Widgets().Button(parent, { style = "filled" })
		falsy(later.glow:IsShown(), "a glow made while the effects are off is off")
		C():Set("account.settings.effects", true)
		truthy(primary.glow:IsShown()); truthy(card.parts.shadow:IsShown()); truthy(later.glow:IsShown())
	end)

	it("the light theme draws the glows as soft shadows, not additive light", function()
		local b = Widgets().Button(CreateFrame("Frame"), { style = "filled" })
		truthy(b.glow._additive)
		Th().Apply("aurora")
		falsy(b.glow._additive)
	end)
end)

describe("card and divider (ui-style §9.6)", function()
	it("a filled card is surface-1 with radius 12, padding 16 and no outline or shadow", function()
		local c = Widgets().Card(CreateFrame("Frame"), {})
		eq(c.parts.fill._asset, "rr_fill_12")
		shows(c.parts.fill, "surface-1")
		eq(c.pad, 16)
		falsy(c.parts.ring); falsy(c.parts.shadow)
		truthy(count(c) <= 12, "a card is a handful of regions")
	end)

	it("an outlined card is bg with a border ring; a floating one has a shadow", function()
		local c = Widgets().Card(CreateFrame("Frame"), { outlined = true, shadow = true })
		shows(c.parts.fill, "bg")
		eq(c.parts.ring._asset, "rr_ring_12")
		shows(c.parts.ring, "border")
		truthy(c.parts.shadow)
		shows(Widgets().Card(CreateFrame("Frame"), { fill = "surface-2" }).parts.fill, "surface-2")
	end)

	it("a card with hover shows a state layer of text-1 while the mouse is over it", function()
		local c = Widgets().Card(CreateFrame("Frame"), { hover = true })
		shows(c.over, "text-1")
		Mock.RunScript(c, "OnEnter")
		eq(fadesTo(c.over), 0.08)
		Mock.RunScript(c, "OnLeave")
		eq(fadesTo(c.over), 0)
	end)

	it("a divider is one pixel of border-subtle", function()
		local d = Widgets().Divider(CreateFrame("Frame", nil, UIParent))
		eq(d:GetHeight(), Th().Px(1))
		shows(d, "border-subtle")
	end)
end)

describe("badge (ui-style §9.6)", function()
	local function badge(...) return Widgets().Badge(CreateFrame("Frame"), ...) end

	it("a count badge is the error role: 16 high, full, 4 points each side, from 16 to 34 wide", function()
		local b = badge("3")
		eq(b:GetHeight(), 16); eq(b:GetWidth(), 16)
		eq(b.fill._asset, "rr_fill_8", "radius 8 on 16 points is the full shape")
		shows(b.fill, "err"); near(alphaOf(b.fill), 1, 1e-6)
		inks(b.label, "on-error")
		eq(b.label:GetFontObject(), Th().Font("label-small"))
		b:SetBadge("99+")
		eq(b:GetWidth(), wide(b.label) + 8); truthy(b:GetWidth() > 16 and b:GetWidth() < 34)
		b:SetBadge("1234567")
		eq(b:GetWidth(), 34)
	end)

	it("without text it is the small badge, a dot of 6", function()
		local b = badge("")
		eq(b:GetWidth(), 6); eq(b:GetHeight(), 6)
		truthy(b.dot:IsShown()); falsy(b.fill:IsShown())
		shows(b.dot, "err")
		b:SetBadge("2")
		falsy(b.dot:IsShown()); truthy(b.fill:IsShown())
	end)

	it("a status label takes its tone at 16 %, fits its text, and keeps the tone it last had", function()
		local b = badge("QZ1", "ok")
		eq(b:GetHeight(), 16); eq(b:GetWidth(), wide(b.label) + 16)
		shows(b.fill, "ok"); near(alphaOf(b.fill), 0.16, 1e-6); inks(b.label, "ok")
		truthy(b.base:IsShown(), "an opaque base under a state tone (#495)")
		shows(b.base, "surface-1"); near(alphaOf(b.base), 1, 1e-6)
		falsy(badge("1").base:IsShown()); falsy(badge("x", "accent").base:IsShown()); falsy(badge("", "ok").base:IsShown())
		b:SetBadge("A longer badge text", "warn")
		eq(b:GetWidth(), wide(b.label) + 16)
		inks(b.label, "warn")
		b:SetBadge("x")
		inks(b.label, "warn", "keeps the tone it last had")
		inks(badge("x", "nonsense").label, "text-2")
	end)
end)

describe("ChipRow keeps inside its frame (#801)", function()
	local function row(width, count, active)
		local W = Widgets()
		local bar = W.ChipRow(CreateFrame("Frame"), nil, { moreText = "More" })
		bar:SetWidth(width)
		local items = {}
		for i = 1, count do items[i] = { id = "p" .. i, text = "Provider number " .. i } end
		bar:SetItems(items, active or "p1")
		return bar, items
	end
	local function shownIds(bar)
		local out = {}
		for i = 1, bar.count do if bar.buttons[i]:IsShown() then out[#out + 1] = bar.buttons[i].id end end
		return out
	end

	it("shows every chip when they fit, or when the width is not known", function()
		local bar = row(2000, 3)
		eq(#shownIds(bar), 3); falsy(bar.more and bar.more:IsShown()); eq(#bar.overflow, 0)
		local free = Widgets().ChipRow(CreateFrame("Frame"))
		free:SetItems({ { id = "a", text = "A" }, { id = "b", text = "B" } }, "a")
		eq(#shownIds(free), 2)
	end)

	it("puts the chips without room behind More, and the row never runs past its width", function()
		for _, width in ipairs({ 300, 400, 560, 800 }) do
			local bar = row(width, 16)
			truthy(bar.width <= width, "width " .. width .. ": the row is " .. bar.width)
			truthy(#bar.overflow > 0 and bar.more:IsShown(), "More shows")
			eq(#shownIds(bar) + #bar.overflow, 16)
		end
	end)

	it("keeps the selected chip on the row, even the last one, and More lists the rest", function()
		local bar = row(400, 16, "p16")
		local ids = shownIds(bar)
		eq(ids[#ids], "p16")
		truthy(bar.width <= 400)
		bar.more:GetScript("OnClick")(bar.more)
		local menu = Widgets().Menu.frame
		eq(#menu.items, #bar.overflow)
		eq(menu.items[1].text, "Provider number " .. bar.overflow[1]:sub(2))
		menu.items[1].onClick()
		eq(bar.active, bar.overflow and "p" .. menu.items[1].text:match("%d+$"))
		truthy(bar.width <= 400)
	end)

	it("is placed again when the frame changes its width", function()
		local bar = row(2000, 8)
		eq(#bar.overflow, 0)
		bar:SetWidth(300)
		Mock.RunScript(bar, "OnSizeChanged")
		truthy(#bar.overflow > 0)
		truthy(bar.width <= 300)
		bar:SetWidth(2000)
		Mock.RunScript(bar, "OnSizeChanged")
		eq(#bar.overflow, 0)
	end)

	it("gives a chip the tooltip text of its item", function()
		local bar = Widgets().ChipRow(CreateFrame("Frame"))
		bar:SetItems({ { id = "a", text = "Short...", tip = "Short and long" }, { id = "b", text = "B" } }, "a")
		eq(bar.buttons[1].tip, "Short and long")
		isNil(bar.buttons[2].tip)
	end)
end)

describe("filter chip (ui-style §9.6)", function()
	-- the Material 3 chip, kept for a choice of one (ChipRow) and real tags: style = "chip"
	local function chip(opts)
		opts = opts or { text = "QZ1" }
		if opts.style == nil then opts.style = "chip" end
		return Widgets().Chip(CreateFrame("Frame"), opts)
	end

	it("a filter is a check-style toggle by default: no fill, no border, a box and the label (#390)", function()
		local W = Widgets()
		local c = W.Chip(CreateFrame("Frame"), { text = "QZ1" })
		eq(c.style, "check")
		eq(c:GetHeight(), 32)
		falsy(c.fill:IsShown()); falsy(c.ring:IsShown()); falsy(c.check:IsShown())
		truthy(c.boxRing:IsShown()); falsy(c.boxFill:IsShown()); falsy(c.tick:IsShown())
		eq(c.boxRing:GetWidth(), 18); eq(c.boxRing._asset, "outline"); shows(c.boxRing, "text-3")
		Mock.RunScript(c, "OnEnter"); shows(c.boxRing, "text-2", "a stronger edge under the mouse")
		Mock.RunScript(c, "OnLeave"); shows(c.boxRing, "text-3")
		local _, _, _, x = c.boxRing:GetPoint(1)
		eq(x, 8)
		_, _, _, x = c.label:GetPoint(1)
		eq(x, 8 + 18 + 8)
		inks(c.label, "text-2")
		local width = c:GetWidth()
		eq(width, 8 + 18 + 8 + wide(c.label) + 12)
		c:SetSelected(true)
		falsy(c.boxRing:IsShown()); truthy(c.boxFill:IsShown()); truthy(c.tick:IsShown())
		shows(c.boxFill, "control-active"); shows(c.tick, "surface-1"); inks(c.label, "control-active")
		eq(c.boxFill._asset, "flat", "a square box (#436)")
		falsy(c.fill:IsShown(), "still no fill"); falsy(c.ring:IsShown(), "nor a border")
		eq(c:GetWidth(), width, "the width never changes with the state")
		Mock.RunScript(c, "OnEnter")
		shows(c.over, "control-active"); near(c.over:GetAlpha(), 0.08, 1e-9)
		Mock.RunScript(c, "OnLeave")
		c:SetEnabled(false)
		near(c.label:GetAlpha(), 0.38, 1e-9); near(c.boxFill:GetAlpha(), 0.38, 1e-9)
	end)

	it("a check-style toggle with an icon: box, icon, label; the icon filled and in control-active when on; no resize", function()
		local seen = 0
		local c = Widgets().Chip(CreateFrame("Frame"), { text = "QZ1", icon = "heart", onResize = function() seen = seen + 1 end })
		local _, _, _, x = c.icon:GetPoint(1)
		eq(x, 8 + 18 + 6)
		_, _, _, x = c.label:GetPoint(1)
		eq(x, 8 + 18 + 6 + 18 + 8)
		local width = c:GetWidth()
		c:SetSelected(true); c:SetSelected(false); c:SetSelected(true)
		eq(seen, 0, "a row of filters never moves at a click"); eq(c:GetWidth(), width)
		deepEq(Mock.Look(c.icon).texCoord, { AzerothAccord.Assets.IconCoords("heart", true) }); shows(c.icon, "control-active")
		truthy(c.tick:IsShown(), "the box keeps its tick: the state is not told by colour alone")
		local round = Widgets().Chip(CreateFrame("Frame"), { round = true, icon = "heart" })
		eq(round.style, "chip", "a round chip keeps its look")
	end)

	it("off: 32 high, a flat outline, the label in text-2 with 16 points each side", function()
		local c = chip()
		eq(c:GetHeight(), 32); truthy(wide(c.label) > 0); eq(c:GetWidth(), 16 + wide(c.label) + 16)
		eq(c.ring._asset, "outline"); eq(c.fill._asset, "flat")
		truthy(c.ring:IsShown()); falsy(c.fill:IsShown()); falsy(c.check:IsShown())
		shows(c.ring, "outline"); inks(c.label, "text-2")
		eq(c.label:GetFontObject(), Th().Font("label-large"))
		local _, _, _, x = c.label:GetPoint(1)
		eq(x, 16)
	end)

	it("selected: filled in control-active, no outline, a check of 18 at 8 from the edge and 8 from the label", function()
		local c = chip()
		c:SetSelected(true)
		truthy(c:IsSelected())
		truthy(c.fill:IsShown()); falsy(c.ring:IsShown()); truthy(c.check:IsShown())
		shows(c.fill, "control-active"); shows(c.check, "surface-1")
		inks(c.label, "surface-1")
		eq(c.check:GetWidth(), 18)
		local _, _, _, x = c.check:GetPoint(1)
		eq(x, 8)
		_, _, _, x = c.label:GetPoint(1)
		eq(x, 8 + 18 + 8)
		eq(c:GetWidth(), 8 + 18 + 8 + wide(c.label) + 16)
		c:SetSelected(false)
		eq(c:GetWidth(), 16 + wide(c.label) + 16); falsy(c.check:IsShown()); inks(c.label, "text-2")
	end)

	it("with an icon: the icon stays at the left, filled when selected, and no check is drawn", function()
		local c = chip({ text = "QZ1", icon = "heart" })
		local width = 8 + 18 + 8 + wide(c.label) + 16
		eq(c:GetWidth(), width); eq(c.icon:GetWidth(), 18)
		local _, _, _, x = c.icon:GetPoint(1)
		eq(x, 8)
		deepEq(Mock.Look(c.icon).texCoord, { AzerothAccord.Assets.IconCoords("heart") }); shows(c.icon, "text-2")
		c:SetSelected(true)
		eq(c:GetWidth(), width); falsy(c.check:IsShown()); truthy(c.fill:IsShown())
		deepEq(Mock.Look(c.icon).texCoord, { AzerothAccord.Assets.IconCoords("heart", true) }); shows(c.icon, "surface-1")
		c:SetEnabled(false)
		near(c.icon:GetAlpha(), 0.38, 1e-9)
		local always = chip({ text = "QZ1", icon = "heart", filled = true })   -- the Groups pages (§9.10)
		deepEq(Mock.Look(always.icon).texCoord, { AzerothAccord.Assets.IconCoords("heart", true) })
	end)

	it("tells its caller when it grows or shrinks, once per change", function()
		local seen = {}
		local c = chip({ text = "QZ1", onResize = function(self) seen[#seen + 1] = self:GetWidth() end })
		deepEq(seen, {}, "not for its first size")
		c:SetSelected(true); c:SetSelected(true); c:SetSelected(false)
		deepEq(seen, { 8 + 18 + 8 + wide(c.label) + 16, 16 + wide(c.label) + 16 })
		c:SetLabel("QZ100")
		eq(seen[3], 16 + wide(c.label) + 16); truthy(seen[3] > seen[2])
	end)

	it("hover is a state layer in the label's colour; clicks only while enabled; disabled 38 % and 12 %", function()
		local n = 0
		local c = chip({ text = "QZ1", onClick = function() n = n + 1 end })
		Mock.RunScript(c, "OnEnter")
		near(c.over:GetAlpha(), 0.08, 1e-9); shows(c.over, "text-2")
		Mock.RunScript(c, "OnMouseDown")
		near(c.over:GetAlpha(), 0.10, 1e-9)
		c:SetSelected(true)
		shows(c.over, "surface-1")
		Mock.RunScript(c, "OnLeave")
		eq(c.over:GetAlpha(), 0)
		Mock.RunScript(c, "OnClick"); eq(n, 1)
		c:SetEnabled(false)
		Mock.RunScript(c, "OnClick"); eq(n, 1)
		near(c.label:GetAlpha(), 0.38, 1e-9)
		shows(c.fill, "text-1"); near(alphaOf(c.fill), 0.12, 1e-6)
		c:SetSelected(false)
		shows(c.ring, "text-1"); near(alphaOf(c.ring), 0.12, 1e-6)
	end)

	it("a row of chips selects one, 8 apart, and places them again when the selected one grows", function()
		local picked
		local row = Widgets().ChipRow(CreateFrame("Frame"), function(id) picked = id end)
		eq(row:GetHeight(), 32)
		row:SetItems({ { id = "a", text = "QZ1" }, { id = "b", text = "QZ2" } }, "a")
		local a, b = row.buttons[1], row.buttons[2]
		local function x(c) local _, _, _, at = c:GetPoint(1) return at end
		eq(a:GetWidth(), 8 + 18 + 8 + wide(a.label) + 16); eq(b:GetWidth(), 16 + wide(b.label) + 16)
		eq(x(a), 0); eq(x(b), a:GetWidth() + 8); eq(row.width, a:GetWidth() + 8 + b:GetWidth())
		b:Click()
		eq(picked, "b"); eq(row.active, "b")
		truthy(b:IsSelected()); falsy(a:IsSelected())
		eq(a:GetWidth(), 16 + wide(a.label) + 16); eq(b:GetWidth(), 8 + 18 + 8 + wide(b.label) + 16)
		eq(x(b), a:GetWidth() + 8); eq(row.width, a:GetWidth() + 8 + b:GetWidth())
		row:SetItems({ { id = "z", text = "QZ3" } }, "z")
		falsy(b:IsShown()); eq(row.width, 8 + 18 + 8 + wide(row.buttons[1].label) + 16)
	end)

	it("a side menu lists the modes with icon and name, the open one in a pill, with the calls of a Show menu", function()
		local picked = {}
		local menu = Widgets().SideMenu(CreateFrame("Frame"), function(id) picked[#picked + 1] = id end)
		eq(menu:GetWidth(), 188)
		menu:SetItems({ { id = "a", text = "QZ1", icon = "grid_view" }, { id = "b", text = "QZ2", icon = "inbox", badge = 2 } }, "a")
		deepEq(menu.ids, { "a", "b" }); eq(menu.active, "a")
		local a, b = menu.buttons[1], menu.buttons[2]
		eq(a:GetHeight(), 40)
		truthy(a.pill:IsShown()); falsy(b.pill:IsShown())
		inks(a.label, "on-secondary-container"); inks(b.label, "text-2")
		local l, _, t = AzerothAccord.Assets.IconCoords("grid_view", true)
		near(Mock.Look(a.icon).texCoord[1], l, 1e-6, "the open mode's icon is filled"); near(Mock.Look(a.icon).texCoord[3], t, 1e-6)
		isNil(a.badge); truthy(b.badge:IsShown()); eq(b.badge.label:GetText(), "2")
		isNil(picked[1], "SetItems chooses without calling back")
		b:Click(); b:Click()
		deepEq(picked, { "b" }); eq(menu.active, "b")
		menu:Select("a")
		eq(menu.active, "a"); eq(#picked, 1, "Select from the view is silent")
		menu:SetItems({ { id = "b", text = "QZ2", icon = "inbox", badge = 0 } }, "b")
		falsy(b:IsShown()); falsy(menu.buttons[1].badge and menu.buttons[1].badge:IsShown())
	end)

	it("a narrow side menu shows icons only, with the name in a tooltip, and fits a low page", function()
		local menu = Widgets().SideMenu(CreateFrame("Frame"))
		local items = {}
		for i = 1, 7 do items[i] = { id = i, text = "QZ" .. i, icon = "paid" } end
		menu:SetItems(items, 1)
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 56)
		falsy(menu.buttons[1].label:IsShown())
		Mock.RunScript(menu.buttons[2], "OnEnter")
		eq(Widgets().Tooltip.Owner(), menu.buttons[2])
		Mock.RunScript(menu.buttons[2], "OnLeave")
		menu:SetNarrow(false)
		truthy(menu.buttons[1].label:IsShown())
		Mock.RunScript(menu.buttons[2], "OnEnter")
		ne(Widgets().Tooltip.Owner(), menu.buttons[2], "a row with its name needs no tooltip")
		-- full: 40 high, 6 apart; the minimum window's page (328): the gaps shrink; the demo strip too (284): the rows
		for _, case in ipairs({ { 500, 40, 6 }, { 328, 40, 5 }, { 284, 38, 0 } }) do
			menu:SetHeight(case[1])
			local row, gap = menu:Metrics()
			eq(row, case[2], "row at " .. case[1]); eq(gap, case[3], "gap at " .. case[1])
			truthy(2 * 8 + 7 * row + 6 * gap <= case[1], "fits in " .. case[1])
		end
	end)

	it("a side menu of game pictures shows counts, greys an empty row and tells both in the narrow tooltip", function()
		local menu = Widgets().SideMenu(CreateFrame("Frame"), nil, { width = 224, scroll = true })
		eq(menu:GetWidth(), 224)
		menu:SetItems({ { id = 1, text = "QZ1", texture = 101, note = "12", tip = "QZ1 (12)" },
			{ id = 2, text = "QZ2", texture = 102, dim = true, divider = true } }, 1)
		local a, b = menu.buttons[1], menu.buttons[2]
		eq(a.art:GetTexture(), 101); truthy(a.art:IsShown()); falsy(a.icon:IsShown())
		eq(a.note:GetText(), "12"); inks(a.note, "on-secondary-container")
		inks(b.label, "text-3"); truthy(b.line:IsShown())
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 56); falsy(a.note:IsShown())
		Mock.RunScript(a, "OnEnter")
		eq(Widgets().Tooltip.Owner(), a)
		Mock.RunScript(a, "OnLeave")
	end)

	it("a scrolling side menu keeps its rows 32 high, scrolls the rest and brings the chosen row into view", function()
		local menu = Widgets().SideMenu(CreateFrame("Frame"), nil, { scroll = true })
		local items = {}
		for i = 1, 12 do items[i] = { id = i, text = "QZ" .. i, texture = i } end
		menu:SetItems(items, 1)
		menu:SetHeight(600)
		menu:Layout()
		falsy(menu.scrollbar:IsShown()); truthy(menu.buttons[12]:IsShown())
		menu:SetHeight(328)   -- the page of the smallest window: 9 rows of 32, 2 apart
		menu:Layout()
		local row, gap = menu:Metrics()
		eq(row, 32); eq(gap, 2)
		truthy(menu.scrollbar:IsShown()); eq(menu.shown, 9)
		truthy(menu.buttons[9]:IsShown()); falsy(menu.buttons[10]:IsShown())
		Mock.RunScript(menu, "OnMouseWheel", -1)
		eq(menu.offset, 1); falsy(menu.buttons[1]:IsShown()); truthy(menu.buttons[10]:IsShown())
		Mock.RunScript(menu, "OnMouseWheel", -99)
		eq(menu.offset, 3); truthy(menu.buttons[12]:IsShown())
		menu:SetItems(items, 1)
		eq(menu.offset, 3, "a redraw keeps the place")
		menu:SetItems(items, 2)
		eq(menu.offset, 1, "another choice is brought into view")
		menu:SetItems(items, 12)
		eq(menu.offset, 3)
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 64, "room for the bar")
	end)

	it("a side menu draws compact child rows and clears the hover when the rows move (#372)", function()
		local menu = Widgets().SideMenu(CreateFrame("Frame"), nil, { scroll = true })
		menu:SetHeight(600)
		menu:SetItems({ { id = "c1", text = "QZ1", texture = 1 }, { id = "c2", text = "QZ2", texture = 2 } }, "c1")
		local second = menu.buttons[2]
		pointerOn(second, true)
		Mock.RunScript(second, "OnEnter")
		truthy(second.hot, "the pointer is on the second class")
		pointerOn(second, false)   -- the list is rebuilt: the row moves away from under the pointer
		menu:SetItems({ { id = "c1", text = "QZ1", texture = 1 },
			{ id = "s1", text = "QZ3", texture = 3, indent = 16, compact = true },
			{ id = "c2", text = "QZ2", texture = 2 } }, "s1")
		falsy(second.hot, "no row keeps the hover of the row that moved")
		local child, class = menu.buttons[2], menu.buttons[1]
		eq(child:GetHeight(), Widgets().SIDE_CHILD_ROW, "a child row is lower")
		eq(class:GetHeight(), 40)
		eq(child.art:GetWidth(), Widgets().SIDE_CHILD_ART, "a small picture")
		eq(class.art:GetWidth(), Widgets().SIDE_ART)
		truthy(child.pill:IsShown()); falsy(class.pill:IsShown(), "only the active row has the pill")
		menu:SetItems({ { id = "c1", text = "QZ1", texture = 1 }, { id = "c2", text = "QZ2", texture = 2 } }, "c2")
		eq(menu.buttons[2]:GetHeight(), 40, "a reused row is a full row again")
		eq(menu.buttons[2].art:GetWidth(), Widgets().SIDE_ART)
	end)

	it("a side menu keeps the pill on the open row and writes the picked child row in teal (#443)", function()
		local picked = {}
		local menu = Widgets().SideMenu(CreateFrame("Frame"), function(id) picked[#picked + 1] = id end)
		menu:SetHeight(600)
		local function child(id, chosen)
			return { id = id, text = id, texture = 3, compact = true, keep = true, tint = true, picked = chosen }
		end
		menu:SetItems({ { id = "c1", text = "QZ1", texture = 1 }, child("s1", true), child("s2", false),
			{ id = "c2", text = "QZ2", texture = 2 } }, "c1")
		local class, one, two = menu.buttons[1], menu.buttons[2], menu.buttons[3]
		truthy(class.pill:IsShown()); falsy(one.pill:IsShown()); falsy(two.pill:IsShown())
		inks(one.label, "control-active"); inks(two.label, "text-2"); inks(class.label, "on-secondary-container")
		pointerOn(two, true)
		Mock.RunScript(two, "OnEnter")
		shows(two.over, "control-active", "the hover wash of a child row")
		eq(two.over._stateAlpha, Widgets().SIDE_TINT)
		two:Click()
		deepEq(picked, { "s2" }); eq(menu.active, "c1", "the pill stays on the class")
		falsy(two.pill:IsShown())
		one:Click()
		deepEq(picked, { "s2" }, "a click on the picked row does nothing")
		-- another class opens: nothing of the old one stays highlighted
		pointerOn(two, false)
		menu:SetItems({ { id = "c1", text = "QZ1", texture = 1 }, { id = "c2", text = "QZ2", texture = 2 },
			child("s3", true) }, "c2")
		falsy(menu.buttons[1].pill:IsShown(), "the class that is no longer open")
		truthy(menu.buttons[2].pill:IsShown()); falsy(menu.buttons[3].pill:IsShown())
		inks(menu.buttons[2].label, "on-secondary-container", "a reused child row is a class row again")
		isNil(menu.buttons[2].over._stateAlpha); falsy(two.hot)
		inks(menu.buttons[3].label, "control-active")
	end)

	-- --- the menu of pages (issue #755, step 1: SPEC-04 §10, ui-style §9.11.1) ---------------------------------------------

	-- ten items: two headings with pages and views, an empty heading, a page that has no heading
	local function pagesItems()
		return {
			{ id = "h1", heading = true, text = "Characters" },
			{ id = "a", text = "QZ1", icon = "grid_view", group = "h1", badge = 2 },
			{ id = "b", text = "QZ2", icon = "inbox", group = "h1", new = true },
			{ id = "b1", text = "QZ6", icon = "paid", parent = "b" },
			{ id = "b2", text = "QZ7", icon = "paid", parent = "b", badge = 4 },
			{ id = "h2", heading = true, text = "History" },
			{ id = "c", text = "QZ3", icon = "inbox", group = "h2", badge = 3, new = true },
			{ id = "d", text = "QZ4", icon = "paid", group = "h2", badge = 120 },
			{ id = "h3", heading = true, text = "Empty" },
			{ id = "e", text = "QZ5", icon = "inbox" },
		}
	end
	local function pageMenu(opts, active, items)
		local o = { pageMenu = true }
		for k, v in pairs(opts or {}) do o[k] = v end
		local menu = Widgets().SideMenu(CreateFrame("Frame"), o.onSelect, o)
		menu:SetHeight(900)
		menu:SetItems(items or pagesItems(), active or "a")
		return menu
	end
	local function rowOf(menu, id)
		for i = 1, menu.count do if menu.buttons[i].id == id then return menu.buttons[i] end end
	end
	local function pills(menu)
		local n = 0
		for i = 1, menu.count do if menu.buttons[i].pill:IsShown() then n = n + 1 end end
		return n
	end
	-- the opacity a row's state layer has now (it fades in Motion.FAST: what counts is the state it was given)
	local function layer(row) return ((row.over._stateAlpha or Th().STATE)[row.over._state]) or 0 end
	local function filled(row)   -- column and row of the cell: the outlined one can stand in the same column
		local l, _, t = AzerothAccord.Assets.IconCoords(row.iconName, true)
		return Mock.Look(row.icon).texCoord[1] == l and Mock.Look(row.icon).texCoord[3] == t
	end

	it("a menu of pages is 208 wide and its headings close and open, tell their owner and keep what the player closed", function()
		local told = {}
		local menu = pageMenu({ onToggle = function(id, closed) told[#told + 1] = id .. (closed and ":closed" or ":open") end })
		eq(menu:GetWidth(), 208); eq(menu:GetWidth(), Widgets().PAGE_MENU_WIDTH)
		truthy(menu.scrollbar, "the list scrolls without being asked")
		deepEq(menu.ids, { "h1", "a", "b", "h2", "c", "d", "e" }, "the empty heading does not show; a page without heading stays")
		local head = rowOf(menu, "h1")
		eq(head:GetHeight(), Widgets().SIDE_HEAD_ROW); eq(head:GetHeight(), 28)
		eq(head.label:GetText(), "CHARACTERS")
		eq(rowOf(menu, "a"):GetHeight(), 40)
		local l = AzerothAccord.Assets.IconCoords("expand_more")
		near(Mock.Look(head.icon).texCoord[1], l, 1e-6, "open: expand_more")
		falsy(head.badge and head.badge:IsShown(), "an open heading shows no count")
		head:Click()
		deepEq(told, { "h1:closed" }); truthy(menu:IsClosed("h1"))
		deepEq(menu.ids, { "h1", "a", "h2", "c", "d", "e" }, "closed: the open page stays in sight, the others go")
		near(Mock.Look(menu.buttons[1].icon).texCoord[1], (AzerothAccord.Assets.IconCoords("chevron_right")), 1e-6, "closed: chevron_right")
		-- the heading went on being the first row: click it again
		menu.buttons[1]:Click()
		deepEq(told, { "h1:closed", "h1:open" }); falsy(menu:IsClosed("h1"))
		deepEq(menu.ids, { "h1", "a", "b", "h2", "c", "d", "e" })
		-- the owner's own calls are silent; a heading item may say how it is, and without it the menu keeps what it has
		menu:SetClosed("h2", true)
		deepEq(told, { "h1:closed", "h1:open" }, "SetClosed does not report")
		deepEq(menu:ClosedIds(), { h2 = true })
		local items = pagesItems()
		menu:SetItems(items, "a")
		truthy(menu:IsClosed("h2"), "a list that says nothing keeps the state")
		items[1].closed = true; items[6].closed = false
		menu:SetItems(items, "a")
		truthy(menu:IsClosed("h1")); falsy(menu:IsClosed("h2"), "the state the owner gives wins")
		deepEq(menu:Items()[1].id, "h1"); eq(#menu:Items(), 10)
	end)

	it("a closed heading shows the sum of the counts and the dot of what it hides, and keeps the open page in sight", function()
		local menu = pageMenu(nil, "a")
		menu:SetClosed("h2", true)
		local head = rowOf(menu, "h2")
		truthy(head.badge:IsShown()); eq(head.badge.label:GetText(), "99+", "3 and 120")
		falsy(head.mark and head.mark:IsShown(), "no dot under a count")
		menu:SetClosed("h1", true)   -- hides b: no count, but new
		local one = rowOf(menu, "h1")
		falsy(one.badge and one.badge:IsShown()); truthy(one.mark:IsShown(), "the dot of a hidden new page")
		-- the open page of a closed heading is not hidden, so its count and its dot are not added
		menu:Select("d")
		deepEq(menu.ids, { "h1", "h2", "d", "e" }, "a is open no more: it goes with its heading; d stays in its closed one")
		local h2 = rowOf(menu, "h2")
		eq(h2.badge.label:GetText(), "3", "only c is hidden now"); truthy(h2.badge:IsShown())
		menu:SetClosed("h2", false)
		falsy(rowOf(menu, "h2").badge and rowOf(menu, "h2").badge:IsShown(), "open again: no sum")
		-- the views of a page that stays in sight stay with it
		menu:Select("b2")
		deepEq(menu.ids, { "h1", "b", "b1", "b2", "h2", "c", "d", "e" })
		-- a heading whose pages all closed away no row of theirs
		eq(pills(menu), 1)
	end)

	it("the views of a page show only under the open page, as child rows, and the page keeps no pill of its own", function()
		local menu = pageMenu(nil, "a")
		isNil(rowOf(menu, "b1"), "no views under a page that is not open")
		menu:Select("b")
		deepEq(menu.ids, { "h1", "a", "b", "b1", "b2", "h2", "c", "d", "e" })
		local v = rowOf(menu, "b1")
		eq(v:GetHeight(), Widgets().SIDE_CHILD_ROW); truthy(v.compact); eq(v.indent, 16)
		eq(v.icon:GetWidth(), Widgets().SIDE_CHILD_ART)
		eq(pills(menu), 1); truthy(rowOf(menu, "b").pill:IsShown())
		menu:Select("b2")
		eq(pills(menu), 1, "one pill only: the view's")
		truthy(rowOf(menu, "b2").pill:IsShown()); falsy(rowOf(menu, "b").pill:IsShown())
		inks(rowOf(menu, "b").label, "accent-text", "the page whose view is open")
		truthy(filled(rowOf(menu, "b")), "its icon is filled")
		inks(rowOf(menu, "b2").label, "accent-text")
		inks(rowOf(menu, "a").label, "text-2"); falsy(filled(rowOf(menu, "a")))
		-- the views' own count shows on the view, and is added to nobody
		eq(rowOf(menu, "b2").badge.label:GetText(), "4")
		menu:SetClosed("h1", true)
		eq(rowOf(menu, "h1").badge.label:GetText(), "2", "only a is hidden: the open page's views are never added")
		menu:Select("c")
		deepEq(menu.ids, { "h1", "h2", "c", "d", "e" }, "a closed heading with nothing open in it: only the heading")
		isNil(rowOf(menu, "b1"))
	end)

	it("a menu of pages has one pill, orange text on it, orange for its heading and under the pointer, in the three themes", function()
		local menu = pageMenu(nil, "b2")
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			eq(pills(menu), 1, id)
			shows(rowOf(menu, "b2").pill, "secondary-container", id .. " pill")
			inks(rowOf(menu, "b2").label, "accent-text", id .. " the open row")
			inks(rowOf(menu, "b").label, "accent-text", id .. " its page")
			inks(rowOf(menu, "h1").label, "accent-text", id .. " the category that holds it")
			inks(rowOf(menu, "h2").label, "text-2", id .. " another category, open")
			inks(rowOf(menu, "a").label, "text-2", id)
			inks(rowOf(menu, "e").label, "text-2", id)
			shows(rowOf(menu, "b").icon, "accent-text", id .. " the page's icon")
		end
		menu:SetClosed("h2", true)
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			inks(rowOf(menu, "h2").label, "text-3", id .. " a closed category")
			shows(rowOf(menu, "h2").icon, "text-3", id .. " its chevron")
		end
		-- the pointer: name, icon and a layer of the same orange (16 %, 24 % pressed); the open row has no layer
		local a = rowOf(menu, "a")
		pointerOn(a, true)
		Mock.RunScript(a, "OnEnter")
		inks(a.label, "accent-text"); shows(a.icon, "accent-text")
		shows(a.over, "accent-text", "the layer under the pointer")
		eq(a.over._stateAlpha, Widgets().SIDE_TINT); near(layer(a), 0.16, 1e-6)
		near(Widgets().SIDE_TINT.pressed, 0.24, 1e-6)
		Mock.RunScript(a, "OnMouseDown", "LeftButton")
		near(layer(a), Widgets().SIDE_TINT.pressed, 1e-6)
		Mock.RunScript(a, "OnMouseUp", "LeftButton")
		pointerOn(a, false)
		Mock.RunScript(a, "OnLeave")
		inks(a.label, "text-2"); near(layer(a), 0, 1e-6)
		local open = rowOf(menu, "b2")
		pointerOn(open, true)
		Mock.RunScript(open, "OnEnter")
		near(layer(open), 0, 1e-6, "no layer on the open row: it would take the contrast under 4.5")
		inks(open.label, "accent-text")
		Mock.RunScript(open, "OnMouseDown", "LeftButton")
		near(layer(open), 0, 1e-6, "nor pressed")
		Mock.RunScript(open, "OnMouseUp", "LeftButton")
		-- a heading under the pointer too
		local head = rowOf(menu, "h2")
		pointerOn(head, true)
		Mock.RunScript(head, "OnEnter")
		inks(head.label, "accent-text"); near(layer(head), 0.16, 1e-6)
		pointerOn(head, false)
		Mock.RunScript(head, "OnLeave")
		inks(head.label, "text-3")
	end)

	it("a menu of pages keeps its look when the theme or the colour-vision mode changes", function()
		-- without counts: a count is the red badge of the kit, a colour-vision colour that changes in its own way
		local plain = pagesItems()
		for _, it in ipairs(plain) do it.badge = nil end
		local menu = pageMenu(nil, "b2", plain)
		menu:SetClosed("h2", true)
		local want = {}
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			want[id] = snapshot(menu)
		end
		ne(want.nebula, want.aurora); ne(want.nebula, want.accord)
		for _, id in ipairs({ "aurora", "accord", "nebula" }) do
			Th().Apply(id)
			eq(snapshot(menu), want[id], id .. " repainted as it was built")
			local fresh = pageMenu(nil, "b2", plain)
			fresh:SetClosed("h2", true)
			eq(snapshot(fresh), want[id], id .. ": a menu made now looks the same")
		end
		-- none of its colours is a colour-vision colour: in every mode it is the same, with no mark added (Normal untouched)
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			local normal, words = snapshot(menu), table.concat(texts(menu), "|")
			for _, mode in ipairs({ "rg", "by", "normal" }) do
				truthy(Th().ApplyVision(mode))
				eq(snapshot(menu), normal, id .. " " .. mode)
				eq(table.concat(texts(menu), "|"), words, id .. " " .. mode .. ": no text was added")
			end
			eq(Th().VisionOn(), false)
		end
	end)

	it("the orange of the menu of pages reaches the contrasts of ui-style §9.11.1 in the three themes", function()
		local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
		local function lum(c) return 0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3]) end
		local function ratio(a, b)
			local la, lb = lum(a), lum(b)
			if la < lb then la, lb = lb, la end
			return (la + 0.05) / (lb + 0.05)
		end
		local function tok(name, id) return { Th().Color(name, id) } end
		local function over(fg, bg, alpha)
			return { fg[1] * alpha + bg[1] * (1 - alpha), fg[2] * alpha + bg[2] * (1 - alpha), fg[3] * alpha + bg[3] * (1 - alpha) }
		end
		for _, id in ipairs(Th().List()) do
			local orange, card = tok("accent-text", id), tok("surface-1", id)
			local pill = ratio(orange, tok("secondary-container", id))
			local hover = ratio(orange, over(orange, card, Widgets().SIDE_TINT.hover))
			local plain = ratio(orange, card)
			local closed = ratio(tok("text-3", id), card)
			truthy(pill >= 5.0, ("%s on the pill %.2f"):format(id, pill))
			truthy(hover >= 5.5, ("%s under the pointer %.2f"):format(id, hover))
			truthy(plain >= 7.1, ("%s on the card %.2f"):format(id, plain))
			truthy(closed >= 6.09, ("%s a closed heading %.2f"):format(id, closed))
			truthy(ratio(tok("text-2", id), card) >= 7.1, id .. " an open heading and a page")
		end
	end)

	it("a page that is new has a dot unless a count takes its place; the widget never clears it", function()
		local menu = pageMenu(nil, "a")
		local b, c = rowOf(menu, "b"), rowOf(menu, "c")
		truthy(b.mark:IsShown()); eq(b.mark:GetWidth(), 6, "the small badge")
		falsy(c.badge == nil or not c.badge:IsShown(), "c has a count")
		falsy(c.mark:IsShown(), "no dot under a count")
		falsy(rowOf(menu, "e").mark, "a page that is not new never makes one")
		eq(b.mark.tone, "accent")
		b:Click()
		truthy(rowOf(menu, "b").mark:IsShown(), "opening it does not clear it: the owner does")
		local items = pagesItems()
		items[3].new = false
		menu:SetItems(items, "b")
		falsy(rowOf(menu, "b").mark:IsShown(), "the owner cleared it")
		menu:SetNarrow(true)
		local narrowDot = rowOf(menu, "c")
		falsy(narrowDot.mark:IsShown(), "still under its count")
		local items2 = pagesItems()
		items2[7].badge = nil
		menu:SetItems(items2, "b")
		truthy(rowOf(menu, "c").mark:IsShown())
		local _, to = rowOf(menu, "c").mark:GetPoint(1)
		eq(to, rowOf(menu, "c").icon, "as icons the dot is at the icon's corner")
	end)

	it("the click on the open row goes to the owner of the menu of pages; any other row is a choice", function()
		local chosen, again = {}, {}
		local menu = pageMenu({ onSelect = function(id) chosen[#chosen + 1] = id end,
			onReselect = function(id) again[#again + 1] = id end }, "a")
		rowOf(menu, "a"):Click()
		deepEq(again, { "a" }); deepEq(chosen, {}, "not a choice: the pill and the view stay where they are")
		eq(menu.active, "a"); eq(pills(menu), 1)
		rowOf(menu, "c"):Click()
		deepEq(chosen, { "c" }); deepEq(again, { "a" }); eq(menu.active, "c")
		-- a page whose view is open: a choice of that page; the open view: the open row
		menu:Select("b2")
		rowOf(menu, "b"):Click()
		deepEq(chosen, { "c", "b" }); eq(menu.active, "b")
		menu:Select("b2")
		rowOf(menu, "b2"):Click()
		deepEq(again, { "a", "b2" })
		-- the row clicked was the one chosen even though the rows above it moved when the old page's views went
		menu:Select("b2")
		rowOf(menu, "d"):Click()
		eq(chosen[#chosen], "d"); eq(menu.active, "d")
		-- a menu that did not ask for the options still ignores the click on the open row
		local old = Widgets().SideMenu(CreateFrame("Frame"), function(id) chosen[#chosen + 1] = "old:" .. id end,
			{ onReselect = function() again[#again + 1] = "old" end })
		old:SetItems({ { id = "x", text = "QZ1", icon = "inbox" } }, "x")
		old.buttons[1]:Click()
		eq(#again, 2); eq(chosen[#chosen], "d")
	end)

	it("as icons the menu of pages is 64 wide, has no headings, shows every page and says name and category in the tooltip", function()
		local menu = pageMenu(nil, "a")
		menu:SetClosed("h2", true)
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 64, "always, so that the page beside it does not move when a bar comes")
		deepEq(menu.ids, { "a", "b", "c", "d", "e" }, "no headings; the closed one shows its pages too")
		falsy(rowOf(menu, "a").label:IsShown())
		truthy(rowOf(menu, "c").divider and rowOf(menu, "c").line:IsShown(), "a line where a category ends")
		falsy(rowOf(menu, "b").divider)
		truthy(rowOf(menu, "e").divider, "and before the page without one")
		local row = rowOf(menu, "d")
		pointerOn(row, true)
		Mock.RunScript(row, "OnEnter")
		eq(Widgets().Tooltip.Owner(), row)
		deepEq(Widgets().Tooltip.Lines(), { "QZ4", "History" })
		Mock.RunScript(row, "OnLeave")
		local own = pagesItems()
		own[2].tip = { "QZ1 (2)", { text = "new", token = "text-2" } }
		menu:SetItems(own, "a")
		Mock.RunScript(rowOf(menu, "a"), "OnEnter")
		deepEq(Widgets().Tooltip.Lines(), { "QZ1 (2)", "new", "Characters" }, "the owner's lines, then the category")
		Mock.RunScript(rowOf(menu, "a"), "OnLeave")
		Mock.RunScript(rowOf(menu, "e"), "OnEnter")
		deepEq(Widgets().Tooltip.Lines(), { "QZ5" }, "no category, no line")
		Mock.RunScript(rowOf(menu, "e"), "OnLeave")
		-- the views of the open page show as icons too
		menu:Select("b")
		deepEq(menu.ids, { "a", "b", "b1", "b2", "c", "d", "e" })
		menu:SetNarrow(false)
		eq(menu:GetWidth(), 208)
		eq(menu.ids[1], "h1"); truthy(menu:IsClosed("h2"), "what the player closed is kept through the narrow form")
	end)

	it("a menu of pages takes no key: the arrows, Enter and Esc stay with the game and the chat", function()
		local menu = pageMenu(nil, "a")
		falsy(menu:IsKeyboardEnabled())
		isNil(menu:GetScript("OnKeyDown")); isNil(menu:GetScript("OnKeyUp")); isNil(menu:GetScript("OnChar"))
		for i = 1, menu.count do
			local b = menu.buttons[i]
			falsy(b:IsKeyboardEnabled(), b.id)
			isNil(b:GetScript("OnKeyDown"), b.id)
		end
		for _, key in ipairs({ "UP", "DOWN", "ENTER", "ESCAPE", "SPACE" }) do
			falsy(menu:IsKeyboardEnabled(), key)
		end
	end)

	it("a menu of pages scrolls when it is too long and brings the open page into view", function()
		local items = {}
		items[1] = { id = "h", heading = true, text = "Many" }
		for i = 1, 20 do items[#items + 1] = { id = i, text = "QZ" .. i, icon = "inbox", group = "h" } end
		local menu = pageMenu(nil, 1, items)
		menu:SetHeight(328)
		menu:Layout()
		truthy(menu.overflow and menu.scrollbar:IsShown())
		truthy(rowOf(menu, "h"):IsShown(), "the heading is the first row")
		menu:Select(20)
		falsy(rowOf(menu, "h"):IsShown()); truthy(rowOf(menu, 20):IsShown())
		eq(menu:GetWidth(), 208)
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 64)
	end)

	it("a menu that does not ask for the menu of pages is as it was: no headings, no orange, no dot, no reselect", function()
		local chosen, again = {}, 0
		local menu = Widgets().SideMenu(CreateFrame("Frame"), function(id) chosen[#chosen + 1] = id end,
			{ onReselect = function() again = again + 1 end, onToggle = function() again = again + 1 end })
		menu:SetHeight(900)
		local items = pagesItems()
		menu:SetItems(items, "a")
		eq(menu:GetWidth(), 188); isNil(menu.scrollbar); falsy(menu.pageMenu)
		eq(menu.count, 10); eq(menu.buttons[1].label:GetText(), "Characters", "a heading is a row like another here")
		eq(menu.buttons[1]:GetHeight(), 40); eq(menu.buttons[3]:GetHeight(), 40)
		inks(menu.buttons[2].label, "on-secondary-container"); inks(menu.buttons[3].label, "text-2")
		falsy(menu.buttons[3].mark, "no dot")
		menu.buttons[2]:Click()
		eq(again, 0); deepEq(chosen, {})
		menu.buttons[3]:Click()
		deepEq(chosen, { "b" })
		menu:SetNarrow(true)
		eq(menu:GetWidth(), 56)
		eq(menu:Items(), items)
	end)

	it("a compact button of a row has a small icon and can show it alone", function()
		local b = Widgets().Button(CreateFrame("Frame"), { text = "QZ1", icon = "check", compact = true, height = 32 })
		eq(b.icon:GetWidth(), 16)
		local wide = b:GetWidth()
		eq(wide, b:LabelledWidth())
		b:SetIconOnly(true)
		eq(b:GetWidth(), 32); falsy(b.label:IsShown()); eq(b:GetLabel(), "QZ1")
		b:SetIconOnly(false)
		eq(b:GetWidth(), wide); truthy(b.label:IsShown())
		b:SetIconName("cancel")
		near(Mock.Look(b.icon).texCoord[1], (AzerothAccord.Assets.IconCoords("cancel")), 1e-6)
	end)

	it("a Show menu holds the modes of a view in one menu (M13.7: no third row), with the calls of a chip row", function()
		local picked
		local menu = Widgets().ModeMenu(CreateFrame("Frame"), function(id) picked = id end, { label = "Show" })
		eq(menu.label:GetText(), "Show")
		eq(menu.select:GetHeight(), 32)
		menu:SetItems({ { id = "a", text = "QZ1" }, { id = "b", text = "QZ2" } }, "a")
		deepEq(menu.ids, { "a", "b" })
		eq(menu.active, "a"); eq(menu.select:Selected(), "a")
		eq(menu.select.label:GetText(), "QZ1")
		isNil(picked, "SetItems chooses without calling back")
		menu.select:Select("b")
		eq(picked, "b"); eq(menu.active, "b")
		menu:Select("a")
		eq(menu.select.label:GetText(), "QZ1"); eq(picked, "b", "Select from the view is silent")
		truthy(menu.width > menu.select:GetWidth())
	end)
end)

describe("tabs", function()
	local function tabs(onSelect)
		local bar = Widgets().Tabs(CreateFrame("Frame"), {
			{ id = "roster", text = "Roster" }, { id = "prof", text = "Professions" }, { id = "bank", text = "Bank" },
		}, onSelect)
		return bar
	end

	it("selects a tab, calls back once per change and refuses an unknown or hidden one", function()
		local seen = {}
		local bar = tabs(function(id) seen[#seen + 1] = id end)
		truthy(bar:Select("roster"))
		truthy(bar:Select("roster"))
		truthy(bar:Select("prof"))
		deepEq(seen, { "roster", "prof" })
		eq(bar:Active(), "prof")
		falsy(bar:Select("nope"))
		bar:SetTabShown("bank", false)
		falsy(bar:Select("bank"))
		falsy(bar.buttons.bank:IsShown())
	end)

	it("is 48 high with a divider, the active label in accent-text and the others text-2, no box and no glow", function()
		local bar = tabs()
		bar:Select("prof")
		eq(bar:GetHeight(), 48); eq(bar.buttons.prof:GetHeight(), 48)
		shows(bar.line, "border"); eq(bar.line:GetHeight(), Th().Px(1))
		inks(bar.buttons.prof.label, "accent-text")
		inks(bar.buttons.roster.label, "text-2")
		for _, b in pairs(bar.buttons) do
			falsy(b.fill); falsy(b.ring); falsy(b.glow)
		end
		eq(bar.buttons.prof.label:GetFontObject(), Th().Font("Tab"))
	end)

	it("a state layer in the tab's own colour shows the mouse; the label keeps its colour", function()
		local bar = tabs()
		bar:Select("prof")
		local off, on = bar.buttons.roster, bar.buttons.prof
		shows(off.over, "text-2"); shows(on.over, "accent-text")
		Mock.RunScript(off, "OnEnter")
		eq(fadesTo(off.over), 0.08)
		inks(off.label, "text-2")
		Mock.RunScript(off, "OnMouseDown")
		eq(fadesTo(off.over), 0.10)
		Mock.RunScript(off, "OnLeave")
		eq(fadesTo(off.over), 0)
	end)

	it("a tab with an icon draws it 20 points before the name, in the name's colour, filled while chosen", function()
		local bar = Widgets().Tabs(CreateFrame("Frame"), { { id = "a", text = "Roster", icon = "users" }, { id = "b", text = "Bank" } })
		bar:Select("a")
		local b = bar.buttons.a
		eq(b.icon:GetWidth(), 20); eq(b.content, 20 + 8 + wide(b.label)); eq(b.w, b.content + 32)
		shows(b.icon, "accent-text")
		deepEq(Mock.Look(b.icon).texCoord, { AzerothAccord.Assets.IconCoords("users", true) })
		bar:Select("b")
		shows(b.icon, "text-2")
		deepEq(Mock.Look(b.icon).texCoord, { AzerothAccord.Assets.IconCoords("users") })
	end)

	it("the indicator is 3 high with round top corners, under the content: 2 points in, at least 24 wide", function()
		local bar = tabs()
		bar:Select("roster")
		local b1, b2 = bar.buttons.roster, bar.buttons.prof
		eq(b1.x, 0); eq(b1.w, wide(b1.label) + 32); eq(b2.x, b1.w, "the tabs abut"); eq(b2.w, wide(b2.label) + 32)
		local ind = bar.indicator
		truthy(ind:IsShown())
		eq(ind:GetHeight(), 3)
		shows(ind.middle, "accent"); shows(ind.left, "accent"); shows(ind.right, "accent")
		eq(ind.left:GetWidth(), 3); eq(ind.left:GetHeight(), 3)
		eq(ind.left:GetTexture(), AzerothAccord.Assets.textures.circle.path)
		deepEq(Mock.Look(ind.left).texCoord, { 0, 0.5, 0, 0.5 }); deepEq(Mock.Look(ind.right).texCoord, { 0.5, 1, 0, 0.5 })
		local _, _, _, x, y = ind:GetPoint(1)
		eq(x, 18); eq(y, 0); eq(ind:GetWidth(), wide(b1.label) - 4)
		bar:Select("bank")
		Mock.FinishAnimations()
		eq(ind:GetWidth(), 24, "a short name still has an indicator of 24")
		_, _, _, x = ind:GetPoint(1)
		eq(x, bar.buttons.bank.x + (bar.buttons.bank.w - 24) / 2)
		bar:SetTabText("bank", "Up")
		truthy(wide(bar.buttons.bank.label) - 4 < 24)
		eq(ind:GetWidth(), 24, "never under 24")
	end)

	it("the indicator slides to the next tab in 200 ms and rests under it", function()
		local bar = tabs()
		bar:Select("roster")
		Mock.FinishAnimations()
		bar:Select("prof")
		local g = groupKind(bar.indicator, "Translation")
		truthy(g and g:IsPlaying(), "a Translation group is playing")
		W.lasts(first(g), 0.2); eq(Mock.Look(first(g)).smoothing, "OUT")
		local to = bar.buttons.prof.x + 18
		eq(Mock.Look(first(g)).offset[1], to - 18)
		Mock.FinishAnimations()
		local _, _, _, x = bar.indicator:GetPoint(1)
		eq(x, to)
		eq(bar.indicator:GetWidth(), wide(bar.buttons.prof.label) - 4)
	end)

	it("after the bar changes width the indicator does not slide from its old place: it is simply there (2026-11-27)", function()
		local bar = tabs()
		bar:Select("roster")
		Mock.FinishAnimations()
		bar:SetWidth(bar:GetWidth() + 400)   -- the window was resized: the old place belongs to another layout
		bar:Select("prof")
		local g = groupKind(bar.indicator, "Translation")
		falsy(g and g:IsPlaying(), "no slide from a place of another layout")
		local _, _, _, x = bar.indicator:GetPoint(1)
		eq(x, bar.buttons.prof.x + 18)
	end)

	it("a second click during a slide does not start from the stale place: it stops and rests", function()
		local bar = tabs()
		bar:Select("roster")
		Mock.FinishAnimations()
		bar:Select("prof")
		bar:Select("bank")
		local _, _, _, x = bar.indicator:GetPoint(1)
		eq(x, bar.buttons.bank.x + 20)
		falsy(bar.indicator.sliding)
	end)

	it("with Animations off the indicator is simply there", function()
		C():Set("account.settings.animations", false)
		local bar = tabs()
		bar:Select("roster"); bar:Select("bank")
		eq(#W.groups(bar.indicator), 0)
		local _, _, _, x = bar.indicator:GetPoint(1)
		eq(x, bar.buttons.bank.x + 20)
	end)

	it("a tab may carry a count badge (the error role): it widens the tab and goes away when the count is nil", function()
		local bar = tabs()
		bar:Select("bank")
		local w = bar.buttons.bank.w
		truthy(bar:SetBadge("bank", "3"))
		local badge = bar.buttons.bank.badge
		truthy(badge:IsShown()); eq(badge.label:GetText(), "3")
		eq(bar.buttons.bank.w, wide(bar.buttons.bank.label) + 4 + badge:GetWidth() + 32)
		shows(badge.fill, "err"); inks(badge.label, "on-error")
		eq(bar.indicator:GetWidth(), bar.buttons.bank.content - 4, "the indicator follows the new width")
		bar:SetBadge("bank", "12")
		eq(badge.label:GetText(), "12")
		bar:SetBadge("bank", nil)
		falsy(badge:IsShown()); eq(bar.buttons.bank.w, w)
		falsy(bar:SetBadge("nope", "1"))
	end)

	it("a badge given with the tab is there from the start, and the tab text can change", function()
		local bar = Widgets().Tabs(CreateFrame("Frame"), { { id = "bank", text = "Bank", badge = "5" } })
		truthy(bar.buttons.bank.badge:IsShown())
		bar:SetTabText("bank", "Banca")
		eq(bar.buttons.bank.label:GetText(), "Banca")
		eq(bar.buttons.bank.w, wide(bar.buttons.bank.label) + 4 + bar.buttons.bank.badge:GetWidth() + 32)
	end)

	it("hiding the active tab selects the next one that shows", function()
		local bar = tabs()
		bar:Select("roster")
		bar:SetTabShown("roster", false)
		eq(bar:Active(), "prof")
		eq(bar.buttons.prof.x, 0, "the tabs close the gap")
	end)
end)

describe("segmented buttons (ui-style §9.6)", function()
	local function make(onSelect, opts)
		return Widgets().Segmented(CreateFrame("Frame"), { { id = "a", text = "Settings" }, { id = "b", text = "Info" },
			{ id = "c", text = "Look" } }, onSelect, opts)
	end

	it("32 high (40 on request), one outline of the full shape, segments side by side with a divider", function()
		local seg = make()
		eq(seg:GetHeight(), 32)
		eq(seg.ring[1]._asset, "circle_ring_32"); for _, part in ipairs(seg.ring) do shows(part, "outline") end
		local a, b = seg.buttons.a, seg.buttons.b
		eq(a:GetWidth(), 12 + 18 + 8 + wide(a.label) + 12, "12 points each side and the room of the check")
		eq(b:GetWidth(), 12 + 18 + 8 + wide(b.label) + 12)
		eq(seg:GetWidth(), a:GetWidth() + b:GetWidth() + seg.buttons.c:GetWidth())
		local _, _, _, x = b:GetPoint(1)
		eq(x, a:GetWidth(), "the segments abut")
		falsy(a.divider); eq(b.divider:GetWidth(), Th().Px(1)); shows(b.divider, "outline")
		local large = make(nil, { dense = false })
		eq(large:GetHeight(), 40); eq(large.ring[1]._asset, "circle_ring_40"); eq(large.buttons.a:GetHeight(), 40)
	end)

	it("the chosen segment is control-active with a check; the others are text-1", function()
		local seg = make()
		local a, b = seg.buttons.a, seg.buttons.b
		falsy(a.check:IsShown()); falsy(a.middle:IsShown())
		seg:Select("a")
		truthy(a.check:IsShown()); eq(a.check:GetWidth(), 18)
		for _, part in ipairs(a.selection) do truthy(part:IsShown()); shows(part, "control-active") end
		eq(#a.selection, 2, "a half circle closes the first segment")
		eq(#b.selection, 1, "a middle segment is flat")
		eq(#seg.buttons.c.selection, 2)
		inks(a.label, "surface-1"); inks(b.label, "text-1")
		local _, _, _, x = a.label:GetPoint(1)
		eq(x, (18 + 8) / 2, "the check and the label are centred together")
		local _, relative, relPoint, gap = a.check:GetPoint(1)
		eq(relative, a.label); eq(relPoint, "LEFT"); eq(gap, -8)
		falsy(b.check:IsShown())
		for _, part in ipairs(b.selection) do falsy(part:IsShown()) end
	end)

	it("outline, chosen fill and state layer share one pill silhouette (#440)", function()
		for _, height in ipairs({ 32, 40 }) do
			local seg = make(nil, { dense = height == 32 })
			local circle = AzerothAccord.Assets.textures.circle.path
			local ring = AzerothAccord.Assets.textures["circle_ring_" .. height].path
			eq(#seg.ring, 4, "two half rings and two lines")
			for i = 1, 2 do
				eq(seg.ring[i]:GetTexture(), ring); eq(seg.ring[i]:GetWidth(), height / 2); eq(seg.ring[i]:GetHeight(), height)
			end
			for _, id in ipairs({ "a", "b", "c" }) do
				local b = seg.buttons[id]
				eq(#b.overs, #b.selection)
				for i, part in ipairs(b.selection) do
					if part ~= b.middle then
						eq(part:GetTexture(), circle); eq(b.overs[i]:GetTexture(), circle)
						eq(b.overs[i]:GetWidth(), part:GetWidth()); eq(b.overs[i]:GetHeight(), part:GetHeight())
					end
				end
			end
			Mock.RunScript(seg.buttons.a, "OnEnter")
			for _, part in ipairs(seg.buttons.a.overs) do eq(fadesTo(part), 0.08) end
		end
	end)

	it("selects one segment at a time, clears, shows the mouse and locks", function()
		local seen = {}
		local seg = make(function(id) seen[#seen + 1] = id end)
		truthy(seg:Select("a")); truthy(seg:Select("b")); truthy(seg:Select("b"))
		deepEq(seen, { "a", "b" })
		falsy(seg:Select("zzz"))
		seg:Clear()
		falsy(seg:Active()); falsy(seg.buttons.b.check:IsShown())
		Mock.RunScript(seg.buttons.a, "OnEnter")
		eq(fadesTo(seg.buttons.a.over), 0.08)   -- faded in 120 ms
		Mock.RunScript(seg.buttons.a, "OnLeave")
		seg:Select("a")
		seg:SetEnabled(false)
		near(seg.buttons.a.label:GetAlpha(), 0.38, 1e-9)
		falsy(seg.buttons.a:IsEnabled())
		shows(seg.buttons.a.middle, "text-1"); near(alphaOf(seg.buttons.a.middle), 0.12, 1e-6)
		for _, part in ipairs(seg.ring) do shows(part, "text-1") end
		seg:SetEnabled(true)
		shows(seg.buttons.a.middle, "control-active")
	end)

	it("a new text moves the segments", function()
		local seg = make()
		local before, short = seg:GetWidth(), wide(seg.buttons.b.label)
		truthy(seg:SetItemText("b", "Information"))
		truthy(wide(seg.buttons.b.label) > short)
		eq(seg:GetWidth(), before + wide(seg.buttons.b.label) - short)
		falsy(seg:SetItemText("zzz", "x"))
	end)
end)

describe("title bar", function()
	it("has the logo, the title in the display face, the subtitle and a close button", function()
		local closed = 0
		local bar = Widgets().TitleBar(CreateFrame("Frame"), { title = "Azeroth Accord", subtitle = "sync", onClose = function() closed = closed + 1 end })
		eq(bar:GetHeight(), 52)
		eq(bar.logo:GetTexture(), AzerothAccord.Assets.logos.logo_64.path)
		eq(bar.title:GetText(), "Azeroth Accord"); eq(bar.subtitle:GetText(), "sync")
		eq(bar.title:GetFontObject(), Th().fontObjects.Display)
		eq(bar.close:GetWidth(), 32, "a dense icon button")
		eq(bar.close.icon:GetWidth(), 20)
		Mock.RunScript(bar.close, "OnClick")
		eq(closed, 1)
		local l, r, t, b = AzerothAccord.Assets.IconCoords("cross")
		deepEq(Mock.Look(bar.close.icon).texCoord, { l, r, t, b })
	end)

	it("the title glow is a text shadow on the dark themes and none on the light one", function()
		local bar = Widgets().TitleBar(CreateFrame("Frame"), { title = "QZ1" })
		truthy(bar.title._glowing)
		Th().Apply("aurora")
		falsy(bar.title._glowing)
	end)

	it("the close button has a tooltip when it is given a label", function()
		local bar = Widgets().TitleBar(CreateFrame("Frame"), { title = "QZ1", closeLabel = "Close" })
		Mock.RunScript(bar.close, "OnEnter")
		truthy(Widgets().Tooltip.IsShown())
		deepEq(Widgets().Tooltip.Lines(), { "Close" })
		Mock.RunScript(bar.close, "OnLeave")
		falsy(Widgets().Tooltip.IsShown())
	end)
end)

describe("dialog", function()
	it("Esc closes it: its name is in UISpecialFrames, once", function()
		local d = Widgets().Dialog(nil, "AzerothAccordTestDialog", {})
		contains(UISpecialFrames, "AzerothAccordTestDialog")
		Widgets().CloseOnEscape("AzerothAccordTestDialog")
		local n = 0
		for _, name in ipairs(UISpecialFrames) do if name == "AzerothAccordTestDialog" then n = n + 1 end end
		eq(n, 1)
		falsy(d:IsShown())
		d:Open()
		truthy(d:IsShown())
		-- what the client does on Esc: it hides the visible frames of the list
		for _, name in ipairs(UISpecialFrames) do
			local f = _G[name]
			if f and f.IsShown and f:IsShown() then f:Hide() end
		end
		falsy(d:IsShown())
	end)

	it("one Esc, one layer: a dialog over the window, then a dialog over that one (review UI-01)", function()
		local function listed(name)
			for _, n in ipairs(UISpecialFrames) do if n == name then return true end end
			return false
		end
		local function esc()   -- what the client's Esc does: hide every shown frame of the list
			for _, name in ipairs({ unpack(UISpecialFrames) }) do
				local f = _G[name]
				if f and f.IsShown and f:IsShown() then f:Hide() end
			end
			Mock.Advance(0.2)
		end
		local win = CreateFrame("Frame", "AzerothAccordTestWindow", UIParent)
		Widgets().CloseOnEscape("AzerothAccordTestWindow")
		win:Show()
		local a = Widgets().Dialog(UIParent, "AzerothAccordTestDialogA", {})
		local b = Widgets().Dialog(UIParent, "AzerothAccordTestDialogB", {})
		a:Open()
		falsy(listed("AzerothAccordTestWindow"), "the window steps out while the dialog is open")
		b:Open()
		falsy(listed("AzerothAccordTestDialogA"))
		esc()
		falsy(b:IsShown()); truthy(a:IsShown()); truthy(win:IsShown())
		esc()
		falsy(a:IsShown()); truthy(win:IsShown(), "the first Esc on a dialog leaves the window open")
		truthy(listed("AzerothAccordTestWindow"), "back in the list one frame after the dialog closed")
		esc()
		falsy(win:IsShown())
		-- the veil takes the wheel: the list under it does not scroll
		a:Open()
		truthy(pcall(Mock.Wheel, a, 1), "it takes the wheel")
	end)

	it("Esc closes an open menu alone, not the dialog under it (review UI-01)", function()
		local d = Widgets().Dialog(UIParent, "AzerothAccordTestDialogM", {})
		d:Open()
		local m = Widgets().Menu.Show(d.card, { { text = "A" } })
		for _, name in ipairs({ unpack(UISpecialFrames) }) do
			local f = _G[name]
			if f and f.IsShown and f:IsShown() then f:Hide() end
		end
		falsy(m:IsShown()); truthy(d:IsShown())
		Mock.Advance(0.2)
		d:Close()
		Mock.Advance(0.2)
	end)

	it("a veil on the DIALOG strata with a centred card that rises while it fades in", function()
		local d = Widgets().Dialog(CreateFrame("Frame"), nil, { width = 300, height = 150 })
		eq(d:GetFrameStrata(), "DIALOG")
		eq(d.card:GetWidth(), 300); eq(d.card:GetHeight(), 150)
		near(Mock.Look(d.veil).color[1], token1("scrim"), 1e-6)
		d:Open()
		local _, _, _, _, y = d.card:GetPoint(1)
		eq(y, -16, "starts 16 points low")
		W.lasts(first(groupKind(d.card, "Alpha")), 0.32)
		Mock.FinishAnimations()
		_, _, _, _, y = d.card:GetPoint(1)
		eq(y, 0); eq(d.card:GetAlpha(), 1)
		d:Close()
		falsy(d:IsShown())
	end)

	it("with Animations off it opens at once, in place", function()
		C():Set("account.settings.animations", false)
		local d = Widgets().Dialog(CreateFrame("Frame"), nil, {})
		d:Open()
		local _, _, _, _, y = d.card:GetPoint(1)
		eq(y, 0); eq(d.card:GetAlpha(), 1)
		eq(#W.groups(d.card), 0)
	end)

	it("is surface-3 with radius 28, a shadow and no outline; 420 wide, at least 280", function()
		local d = Widgets().Dialog(CreateFrame("Frame"), nil, {})
		eq(d.content, d.card)
		eq(d.card:GetWidth(), 420)
		eq(d.card.parts.fill._asset, "rr_fill_28")
		shows(d.card.parts.fill, "surface-3")
		truthy(d.card.parts.shadow); falsy(d.card.parts.ring)
		eq(Widgets().Dialog(CreateFrame("Frame"), nil, { width = 100 }).card:GetWidth(), 280)
	end)

	it("pads 24: a title large at the top, the buttons at the bottom right 8 apart", function()
		local d = Widgets().Dialog(CreateFrame("Frame"), nil, {})
		local title = d:SetTitle("Title")
		eq(title:GetText(), "Title"); eq(title:GetFontObject(), Th().Font("title-large")); inks(title, "text-1")
		local _, _, _, x, y = title:GetPoint(1)
		eq(x, 24); eq(y, -24)
		eq(d:SetTitle("Other"), title)
		local cancel = Widgets().Button(d.card, { style = "text", text = "No" })
		local ok = Widgets().Button(d.card, { style = "filled", text = "Yes" })
		d:SetActions({ cancel, ok })
		local point, relative, _, ox, oy = ok:GetPoint(1)
		eq(point, "BOTTOMRIGHT"); eq(relative, d.card); eq(ox, -24); eq(oy, 24)
		point, relative, _, ox = cancel:GetPoint(1)
		eq(point, "RIGHT"); eq(relative, ok); eq(ox, -8)
	end)
end)

describe("side sheet (ui-style §9.6)", function()
	it("is surface-1 with radius 16 and a shadow, at most 400 wide, with a header of 72 and padding 24 (16 dense)", function()
		local closed = 0
		local f = Widgets().SideSheet(CreateFrame("Frame"), { width = 600, indent = 20, onClose = function() closed = closed + 1 end })
		eq(f:GetWidth(), 400)
		eq(Widgets().SideSheet(CreateFrame("Frame"), { width = 300 }):GetWidth(), 300)
		eq(f.parts.fill._asset, "rr_fill_16"); shows(f.parts.fill, "surface-1")
		truthy(f.parts.shadow); falsy(f.parts.ring)
		eq(f.header, 72); eq(f.pad, 24)
		eq(f.title:GetFontObject(), Th().Font("title-large")); inks(f.title, "text-1")
		eq(f.subtitle:GetFontObject(), Th().Font("body-small")); inks(f.subtitle, "text-2")
		local _, _, _, x = f.title:GetPoint(1)
		eq(x, 24 + 20)
		eq(f.close:GetWidth(), 32)
		local _, _, _, cx, cy = f.close:GetPoint(1)
		eq(cx, -16); eq(cy, -20, "in the middle of the header")
		f.close:Click()
		eq(closed, 1)
		f:SetPad(16)
		_, _, _, x = f.title:GetPoint(1)
		eq(x, 16 + 20)
		_, _, _, cx = f.close:GetPoint(1)
		eq(cx, -8)
	end)
end)

describe("edit box", function()
	local function box(opts) return Widgets().EditBox(CreateFrame("Frame"), opts or {}) end

	it("maxBytes stops the text at the limit the data checks, at a whole character (review UI-05)", function()
		local got
		local b = box({ maxBytes = 10, onChange = function(text) got = text end })
		Mock.TypeInto(b.edit, "éééééé")   -- 12 bytes
		eq(b:GetText(), "ééééé")
		eq(got, "ééééé")
		Mock.TypeInto(b.edit, "abcdefghiЖ")   -- 9 + 2 bytes: the Ж does not fit whole
		eq(b:GetText(), "abcdefghi")
		b:SetText("short")
		eq(b:GetText(), "short")
	end)

	it("shows its placeholder while empty and unfocused, and gets out of the way", function()
		local b = box({ placeholder = "Search" })
		truthy(b.placeholder:IsShown()); eq(b.placeholder:GetText(), "Search")
		b.edit:SetFocus()
		falsy(b.placeholder:IsShown())
		b.edit:ClearFocus()
		truthy(b.placeholder:IsShown())
		b:SetText("abc")
		falsy(b.placeholder:IsShown())
		b:Clear()
		truthy(b.placeholder:IsShown())
		b:SetPlaceholder("Other")
		eq(b.placeholder:GetText(), "Other")
		b:SetPlaceholder(nil)
		falsy(b.placeholder:IsShown())
	end)

	it("is 40 high and square: a flat outline, text-2 under the mouse, 2 points of control-active with focus", function()
		local b = box()
		eq(b:GetHeight(), 40)
		eq(b.fill._asset, "flat"); eq(b.ring._asset, "outline"); eq(b.focusRing._asset, "outline")
		eq(b.ring.points, 1); eq(b.focusRing.points, 2)
		shows(b.fill, "surface-2"); shows(b.ring, "outline")
		falsy(b.focusRing:IsShown())
		eq(b.placeholder:GetFontObject(), Th().Font("Body"))
		Mock.RunScript(b.edit, "OnEnter")
		shows(b.ring, "text-2")
		Mock.RunScript(b.edit, "OnLeave")
		shows(b.ring, "outline")
		b.edit:SetFocus()
		truthy(b.focusRing:IsShown()); falsy(b.ring:IsShown()); shows(b.focusRing, "control-active")
		b.edit:ClearFocus()
		falsy(b.focusRing:IsShown()); truthy(b.ring:IsShown())
		b:SetEnabled(false)
		near(b.edit:GetAlpha(), 0.38, 1e-9)
		shows(b.ring, "text-1"); near(alphaOf(b.ring), 0.12, 1e-6)
		falsy(b.edit:IsEnabled())
	end)

	it("reports every edit with the text and whether the player typed it", function()
		local got = {}
		local b = box({ onChange = function(text, user) got[#got + 1] = { text, user } end })
		Mock.TypeInto(b.edit, "ab")
		b:SetText("c")
		deepEq(got, { { "ab", true }, { "c", false } })
		eq(b:GetText(), "c")
	end)

	it("Enter reports the text and leaves the field, Esc leaves it", function()
		local entered
		local b = box({ onEnter = function(text) entered = text end })
		b.edit:SetFocus()
		b:SetText("go")
		Mock.RunScript(b.edit, "OnEnterPressed")
		eq(entered, "go"); falsy(b.edit:HasFocus())
		b.edit:SetFocus()
		Mock.RunScript(b.edit, "OnEscapePressed")
		falsy(b.edit:HasFocus())
	end)
end)

describe("choice list", function()
	it("selects one row, reports a change once and scrolls the rest with the wheel", function()
		local picked = {}
		local list = Widgets().ChoiceList(CreateFrame("Frame"), { rows = 3, onSelect = function(id) picked[#picked + 1] = id end })
		local choices = {}
		for i = 1, 8 do choices[i] = { id = i, text = "Row " .. i } end
		list:SetChoices(choices)
		eq(list:Count(), 8)
		eq(list.rows[1]:IsShown(), true); eq(list.rows[1].label:GetText(), "Row 1")
		truthy(list:Select(2)); truthy(list:Select(2))
		deepEq(picked, { 2 })
		falsy(list:Select(99))
		inks(list.rows[2].label, "text-1")
		inks(list.rows[1].label, "text-1")
		truthy(list.rows[2].mark:IsShown()); falsy(list.rows[1].mark:IsShown())
		shows(list.rows[2].mark, "control-active"); near(Mock.Look(list.rows[2].mark).color[4], Th().CONTROL_ROW_ALPHA, 1e-9)
		eq(list.rows[1]:GetHeight(), 32); eq(list:GetHeight(), 3 * 32 + 8)
		eq(list.fill._asset, "flat"); eq(list.ring._asset, "outline"); shows(list.fill, "surface-2")
		local _, _, _, left = list.rows[1].label:GetPoint(1)
		eq(left, 12)
		Mock.RunScript(list.rows[1], "OnEnter")
		near(list.rows[1].over:GetAlpha(), 0.08, 1e-9); shows(list.rows[1].over, "text-1")
		Mock.RunScript(list.rows[1], "OnLeave")
		Mock.RunScript(list, "OnMouseWheel", -1)
		eq(list.rows[1].label:GetText(), "Row 3")
		list:Scroll(100)
		eq(list.rows[3].label:GetText(), "Row 8")
		list:Scroll(-100)
		eq(list.rows[1].label:GetText(), "Row 1")
		Mock.RunScript(list.rows[1], "OnClick")
		deepEq(picked, { 2, 1 })
		list:Clear()
		isNil(list:Selected())
	end)

	it("a new list keeps the selection only when it is still there", function()
		local list = Widgets().ChoiceList(CreateFrame("Frame"), { rows = 2 })
		list:SetChoices({ { id = "a", text = "A" }, { id = "b", text = "B" } })
		list:Select("b")
		list:SetChoices({ { id = "b", text = "B" } })
		eq(list:Selected(), "b")
		list:SetChoices({ { id = "c", text = "C" } })
		isNil(list:Selected())
		list:SetChoices(nil)
		eq(list:Count(), 0)
		falsy(list.rows[1]:IsShown())
	end)

	it("a choice can carry its own token for its text", function()
		local list = Widgets().ChoiceList(CreateFrame("Frame"), { rows = 2 })
		list:SetChoices({ { id = "a", text = "A", token = "err" } })
		near((list.rows[1].label:GetTextColor()), token1("err"), 1e-6)
	end)
end)

describe("switch (ui-style §9.6)", function()
	local function make(opts) return Widgets().Switch(CreateFrame("Frame"), opts or {}) end

	it("a pill of 40 x 20 in a click area of 40 x 32; off: raised inside 2 points of outline and a handle of 12", function()
		local s = make()
		eq(s:GetWidth(), 40); eq(s:GetHeight(), 32)
		local pill = AzerothAccord.Assets.textures.pill.path
		eq(s.track:GetTexture(), pill); eq(s.ring:GetTexture(), pill)
		eq(s.ring:GetWidth(), 40); eq(s.ring:GetHeight(), 20)
		eq(s.track:GetWidth(), 36); eq(s.track:GetHeight(), 16)
		shows(s.track, "raised"); shows(s.ring, "outline"); truthy(s.ring:IsShown())
		shows(s.thumb, "text-2")
		eq(s.thumb:GetWidth(), 12); eq(s.thumb:GetHeight(), 12)
		local _, _, _, x = s.thumb:GetPoint(1)
		eq(x, 10 - 6)
	end)

	it("on: the whole pill in control-active without outline and a handle of 14 in surface-1", function()
		local s = make({ on = true })
		truthy(s:IsOn())
		shows(s.track, "control-active"); falsy(s.ring:IsShown()); shows(s.thumb, "surface-1")
		eq(s.track:GetWidth(), 40); eq(s.track:GetHeight(), 20)
		eq(s.thumb:GetWidth(), 14)
		local _, _, _, x = s.thumb:GetPoint(1)
		eq(x, 30 - 7)
		Th().Apply("accord")
		near(r1(s.track), token1("control-active", "accord"), 1e-6)
		s:SetOn(false, true)
		near(r1(s.track), token1("raised", "accord"), 1e-6)
	end)

	it("toggles on click, reports the change and slides the handle", function()
		local seen
		local s = make({ onChange = function(on) seen = on end })
		falsy(s:IsOn())
		Mock.RunScript(s, "OnClick")
		truthy(s:IsOn()); eq(seen, true)
		eq(first(groupOf(s.thumb)):GetObjectType(), "Translation")
		eq(Mock.Look(first(groupOf(s.thumb))).offset[1], 20)
		Mock.FinishAnimations()
		local _, _, _, x = s.thumb:GetPoint(1)
		eq(x, 23)
		Mock.RunScript(s, "OnClick")
		falsy(s:IsOn()); eq(seen, false)
	end)

	it("a round state layer of 28 follows the handle", function()
		local s = make()
		eq(s.over:GetWidth(), 28)
		local _, relative = s.over:GetPoint(1)
		eq(relative, s.thumb)
		shows(s.over, "text-1")
		Mock.RunScript(s, "OnEnter")
		eq(fadesTo(s.over), 0.08)
		s:SetOn(true, true)
		shows(s.over, "control-active")
	end)

	it("SetOn with silent does not call back; disabled it ignores clicks, the handle at 38 % and the track at 12 %", function()
		local n = 0
		local s = make({ onChange = function() n = n + 1 end })
		s:SetOn(true, true)
		eq(n, 0); truthy(s:IsOn())
		s:SetEnabled(false)
		Mock.RunScript(s, "OnClick")
		truthy(s:IsOn()); eq(n, 0)
		near(s.thumb:GetAlpha(), 0.38, 1e-9)
		shows(s.track, "text-1"); near(alphaOf(s.track), 0.12, 1e-6)
		s:SetEnabled(true)
		shows(s.track, "control-active")
	end)

	it("with Animations off the handle is at its place at once", function()
		C():Set("account.settings.animations", false)
		local s = make()
		s:SetOn(true)
		eq(#W.groups(s.thumb), 0)
		local _, _, _, x = s.thumb:GetPoint(1)
		eq(x, 23)
	end)
end)

describe("slider", function()
	it("rounds to the step, clamps, and reports a user change", function()
		local got
		local s = Widgets().Slider(CreateFrame("Frame"), { min = 0, max = 10, step = 2, value = 3, onChange = function(v, user) got = { v, user } end })
		eq(s:GetValue(), 4)
		s:Set(99); eq(s:GetValue(), 10)
		s:Set(-5); eq(s:GetValue(), 0)
		Mock.RunScript(s, "OnValueChanged", 6, true)
		deepEq(got, { 6, true })
		Mock.RunScript(s, "OnValueChanged", 8, false)
		deepEq(got, { 8, false })
	end)

	it("the fill follows the value and the thumb takes the text colour", function()
		local s = Widgets().Slider(CreateFrame("Frame"), { min = 0, max = 100, value = 50, width = 200 })
		eq(s.fill:GetWidth(), 100)
		shows(s.track, "surface-3"); shows(s.fill, "control-active")
		s:Set(100); eq(s.fill:GetWidth(), 200)
		s:Set(0); eq(s.fill:GetWidth(), 1)
		near(r1(s.thumb), token1("text-1"), 1e-6)
		Th().Apply("aurora")
		near(r1(s.thumb), token1("text-1", "aurora"), 1e-6)
	end)
end)

describe("select", function()
	local function make(onSelect)
		return Widgets().Select(CreateFrame("Frame", nil, UIParent), { width = 160, onSelect = onSelect, placeholder = "Pick",
			choices = { { id = "a", text = "Alpha" }, { id = "b", text = "Beta" } } })
	end

	it("is a flat field of 32; its menu is flat too: surface-3 with an outline and no shadow (#387, #436)", function()
		local s = make()
		eq(s:GetHeight(), 32); eq(s.fill._asset, "flat"); eq(s.ring._asset, "outline"); shows(s.fill, "surface-2"); shows(s.ring, "outline")
		eq(s.popup:GetWidth(), 160)
		eq(s.popup:GetHeight(), 2 * 32 + 8, "no taller than its choices")
		eq(s.list.rows[1]:GetHeight(), 32)
		isNil(s.list.shadow); truthy(s.list.ring:IsShown())
		eq(s.list.fill._asset, "flat"); shows(s.list.fill, "surface-3", "never the colour of the page under it")
		eq(s.list.ring._asset, "outline"); shows(s.list.ring, "outline")
		eq(Widgets().Select(CreateFrame("Frame"), { width = 60 }).popup:GetWidth(), 112)
		Mock.RunScript(s, "OnEnter")
		shows(s.ring, "text-2")
		near(s.over:GetAlpha(), 0.08, 1e-9, "a state layer under the mouse"); shows(s.over, "text-1")
		Mock.RunScript(s, "OnMouseDown")
		near(s.over:GetAlpha(), 0.10, 1e-9)
		Mock.RunScript(s, "OnMouseUp"); Mock.RunScript(s, "OnLeave")
		eq(s.over:GetAlpha(), 0)
		s:SetEnabled(false)
		near(s.label:GetAlpha(), 0.38, 1e-9)
		shows(s.ring, "text-1"); near(alphaOf(s.ring), 0.12, 1e-6)
	end)

	it("shows the placeholder, opens a list on click and closes on a second click", function()
		local s = make()
		eq(s.label:GetText(), "Pick")
		near((s.label:GetTextColor()), token1("text-3"), 1e-6)
		Mock.RunScript(s, "OnClick")
		truthy(s:IsOpen())
		Mock.RunScript(s, "OnClick")
		falsy(s:IsOpen())
	end)

	it("choosing closes the list, shows the text and calls back once", function()
		local n, got = 0
		local s = make(function(id) n = n + 1; got = id end)
		s:Open()
		truthy(s:Select("b"))
		falsy(s:IsOpen())
		eq(s.label:GetText(), "Beta"); eq(got, "b")
		near((s.label:GetTextColor()), token1("text-1"), 1e-6)
		s:Select("b"); eq(n, 1)
		falsy(s:Select("zzz"))
		eq(s:Selected(), "b")
	end)

	it("clicking a row of the open list chooses it", function()
		local got
		local s = make(function(id) got = id end)
		s:Open()
		Mock.RunScript(s.list.rows[1], "OnClick")
		eq(got, "a"); falsy(s:IsOpen())
	end)

	it("a click outside (the catcher) closes it, and it does not use UIDropDownMenu", function()
		local templateOf, createFrame = {}, CreateFrame
		CreateFrame = function(kind, name, parent, template)
			local frame = createFrame(kind, name, parent, template)
			templateOf[frame] = template
			return frame
		end
		local s = make()
		s:Open()
		Mock.RunScript(s.catcher, "OnClick")
		falsy(s:IsOpen())
		falsy(templateOf[s.popup])
		isNil(rawget(_G, "UIDropDownMenu_Initialize"))
		eq(s.popup:GetFrameStrata(), "FULLSCREEN_DIALOG", "over a dialog's controls too (#387)")
		eq(s.popup:GetParent(), UIParent)
		eq(s.catcher:GetFrameStrata(), "FULLSCREEN")
	end)

	it("the chosen row has a wash of control-active and a tick; rows are one line, a cut one says itself in a tooltip (#387)", function()
		local s = make()
		s:Select("b", true)
		s:Open()
		local a, b = s.list.rows[1], s.list.rows[2]
		truthy(b.mark:IsShown()); truthy(b.tick:IsShown()); shows(b.tick, "control-active")
		shows(b.mark, "control-active"); near(Mock.Look(b.mark).color[4], Th().CONTROL_ROW_ALPHA, 1e-9)
		falsy(a.tick:IsShown())
		local _, _, _, x = b.tick:GetPoint(1)
		eq(x, -12)
		b.label.IsTruncated = function() return true end
		Mock.RunScript(b, "OnEnter")
		eq(Widgets().Tooltip.Owner(), b); deepEq(Widgets().Tooltip.Lines(), { "Beta" })
		Mock.RunScript(b, "OnLeave")
		falsy(Widgets().Tooltip.IsShown())
	end)

	it("the menu grows for a long choice up to 280, never narrower than the field (#387)", function()
		local s = Widgets().Select(CreateFrame("Frame", nil, UIParent), { width = 120, choices = { { id = 1, text = string.rep("x", 20) } } })
		near(s.popup:GetWidth(), 12 + wide(s.list.rows[1].label) + 12 + 18 + 8, 1e-9)
		s:SetChoices({ { id = 1, text = string.rep("x", 100) } })
		near(s.popup:GetWidth(), 280, 1e-9)
		s:SetChoices({ { id = 1, text = "x" } })
		near(s.popup:GetWidth(), 120, 1e-9)
	end)

	it("Esc closes the menu alone; Up, Down and Enter choose; other keys go on to the game (#387)", function()
		local got
		local s = make(function(id) got = id end)
		s:Open()
		Mock.RunScript(s.popup, "OnKeyDown", "A")
		truthy(s.popup:GetPropagateKeyboardInput(), "a key that is not the menu's goes on")
		Mock.RunScript(s.popup, "OnKeyDown", "ESCAPE")
		falsy(s.popup:GetPropagateKeyboardInput(), "Esc stops here: the window stays open")
		falsy(s:IsOpen())
		s:Open()
		Mock.RunScript(s.popup, "OnKeyDown", "DOWN")
		Mock.RunScript(s.popup, "OnKeyDown", "DOWN")
		near(s.list.rows[2].over:GetAlpha(), 0.08, 1e-9, "the keyboard's row shows as a hover")
		Mock.RunScript(s.popup, "OnKeyDown", "DOWN")
		Mock.RunScript(s.popup, "OnKeyDown", "UP")
		Mock.RunScript(s.popup, "OnKeyDown", "ENTER")
		eq(got, "a"); falsy(s:IsOpen())
	end)

	local function long(n)
		local choices = {}
		for i = 1, n do choices[i] = { id = i, text = "Row " .. i } end
		local s = Widgets().Select(CreateFrame("Frame"), { width = 160 })
		s:SetChoices(choices)
		return s, choices
	end

	it("shows at most five choices and a scrollbar only when there are more", function()
		local s = long(5)
		eq(#s.list.rows, 5)
		eq(s.popup:GetHeight(), 5 * 32 + 8)
		falsy(s.list.scrollbar:IsShown())
		s = long(11)
		eq(s.popup:GetHeight(), 5 * 32 + 8)
		truthy(s.list.scrollbar:IsShown())
		shows(s.list.scrollbar.thumb, "text-3")
		eq(s.list.scrollbar.thumb:GetWidth(), 6)
		near(s.list.scrollbar.thumb:GetHeight(), 160 * 5 / 11, 1e-6)
		local _, _, _, x = s.list.rows[1]:GetPoint(2)
		eq(x, -(1 + 16 + 2), "the rows end before the bar, inside the ring")
		_, _, _, x = s.list.scrollbar:GetPoint(1)
		eq(x, -3, "the bar keeps a margin inside the ring")
		Mock.RunScript(s.list, "OnMouseWheel", -1)
		eq(s.list.rows[1].label:GetText(), "Row 2", "one row for each step of the wheel")
		local _, _, _, _, y = s.list.scrollbar.thumb:GetPoint(1)
		near(y, -(160 - 160 * 5 / 11) / 6, 1e-6)
		s:SetChoices({ { id = 1, text = "Only" } })
		falsy(s.list.scrollbar:IsShown())
		_, _, _, x = s.list.rows[1]:GetPoint(2)
		eq(x, -1)
	end)

	it("opens on the chosen choice and keeps its place when the choices are given again", function()
		local s, choices = long(11)
		s:Select(9, true)
		s:Open()
		eq(s.list.rows[5].label:GetText(), "Row 9")
		s:SetChoices(choices)
		eq(s.list.rows[5].label:GetText(), "Row 9")
		s:Close()
		s:Select(1, true)
		s:Open()
		eq(s.list.rows[1].label:GetText(), "Row 1")
	end)

	it("the scrollbar is dragged, and a click on its track jumps there", function()
		Mock.SetScreen(1366, 768, 1)
		local s = long(11)
		s:Open()
		local bar = s.list.scrollbar
		bar:ClearAllPoints()   -- the mock knows the place of a frame anchored to the screen only
		bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
		bar:SetSize(16, 160)
		local top = bar:GetTop()
		Mock.MoveCursor(108, top - 10)   -- on the thumb, 10 under its top
		Mock.RunScript(bar, "OnMouseDown", "LeftButton")
		eq(s.list.offset, 0, "grabbing the thumb moves nothing")
		Mock.MoveCursor(108, top - 500)
		eq(s.list.offset, 6, "dragged past the end")
		Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		Mock.MoveCursor(108, top)
		eq(s.list.offset, 6, "let go")
		Mock.RunScript(bar, "OnMouseDown", "LeftButton")   -- on the track above the thumb
		eq(s.list.offset, 0)
		Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		truthy(s:IsOpen())
	end)

	it("a class is written in its colour, in the menu and in the field", function()
		RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 } }
		local s = Widgets().Select(CreateFrame("Frame"), { choices = { { id = "*", text = "All classes" },
			{ id = "DRUID", text = "Druid", classFile = "DRUID" } } })
		local c = RAID_CLASS_COLORS.DRUID
		near((s.list.rows[2].label:GetTextColor()), c.r, 1e-6)
		near((s.list.rows[1].label:GetTextColor()), token1("text-1"), 1e-6)
		s:Select("DRUID", true)
		near((s.label:GetTextColor()), c.r, 1e-6)
		near((s.list.rows[2].label:GetTextColor()), c.r, 1e-6)
		s:Select("*", true)
		near((s.label:GetTextColor()), token1("text-1"), 1e-6)
		Th().Apply("aurora")
		near((s.list.rows[2].label:GetTextColor()), token1("text-1", "aurora"), 1e-6)
	end)

	it("hiding the field closes the list", function()
		local s = make()
		s:Open()
		s:Hide()
		falsy(s:IsOpen())
	end)

	it("the arrow turns while it opens, and a value given at the start is shown without a callback", function()
		local called = false
		local s = Widgets().Select(CreateFrame("Frame"), { value = "a", onSelect = function() called = true end,
			choices = { { id = "a", text = "Alpha" } } })
		eq(s.label:GetText(), "Alpha"); falsy(called)
		s:Open()
		eq(first(groupOf(s.arrow)):GetObjectType(), "Rotation")
		truthy(s.focusRing:IsShown()); shows(s.focusRing, "control-active"); falsy(s.ring:IsShown())
		s:Close()
		falsy(s.focusRing:IsShown()); truthy(s.ring:IsShown()); shows(s.ring, "outline")
	end)

	it("a new list that lacks the value takes it back to the placeholder; an empty list does not open", function()
		local s = make()
		s:Select("a", true)
		s:SetChoices({ { id = "z", text = "Zed" } })
		isNil(s:Selected()); eq(s.label:GetText(), "Pick")
		s:SetChoices({})
		s:Open()
		falsy(s:IsOpen())
	end)

	it("a disabled field does not open", function()
		local s = make()
		s:SetEnabled(false)
		s:Open()
		falsy(s:IsOpen())
	end)
end)

describe("snackbar", function()
	it("is inverse-surface with radius 4 and inverse-on-surface text (ui-style §9.6)", function()
		local sb = Widgets().Snackbar(CreateFrame("Frame"))
		eq(sb:GetWidth(), 380); eq(sb:GetHeight(), 48)
		eq(sb.parts.fill._asset, "rr_fill_4"); shows(sb.parts.fill, "inverse-surface")
		falsy(sb.parts.ring)
		inks(sb.text, "inverse-on-surface")
	end)

	it("shows the text, fades in and goes away after 4 s", function()
		local sb = Widgets().Snackbar(CreateFrame("Frame"))
		falsy(sb:IsShown())
		sb:Say("Saved", "ok")
		truthy(sb:IsShown()); eq(sb:Message(), "Saved")
		Mock.FinishAnimations()
		Mock.Advance(4.1)
		Mock.FinishAnimations()
		falsy(sb:IsShown())
	end)

	it("a newer message is not cut short by the timer of the older one", function()
		local sb = Widgets().Snackbar(CreateFrame("Frame"))
		sb:Say("One", "ok", 4)
		Mock.Advance(3)
		sb:Say("Two", "err", 4)
		Mock.Advance(2)
		Mock.FinishAnimations()
		truthy(sb:IsShown()); eq(sb:Message(), "Two")
	end)

	it("Dismiss takes it away at once, with Animations off too", function()
		C():Set("account.settings.animations", false)
		local sb = Widgets().Snackbar(CreateFrame("Frame"))
		sb:Say("x", "warn")
		eq(sb:GetAlpha(), 1)
		sb:Dismiss()
		falsy(sb:IsShown())
	end)
end)

describe("skeleton, class mark and thin bar", function()
	it("a skeleton pulses while shown and stops when hidden", function()
		local sk = Widgets().Skeleton(CreateFrame("Frame"), 100, 12)
		Mock.RunScript(sk, "OnShow")
		truthy(groupOf(sk):IsPlaying())
		Mock.RunScript(sk, "OnHide")
		falsy(groupOf(sk):IsPlaying())
	end)

	it("a skeleton rests at the middle with Animations off", function()
		C():Set("account.settings.animations", false)
		local sk = Widgets().Skeleton(CreateFrame("Frame"), 100, 12)
		Mock.RunScript(sk, "OnShow")
		falsy(groupOf(sk):IsPlaying())
		near(sk:GetAlpha(), 0.675, 1e-9)
	end)

	it("an empty table with a picture centres it over the sentence, with the button of the next step", function()
		local done = 0
		local t = Widgets().DataTable(CreateFrame("Frame"), { { id = "a", title = "A", flex = 1 } },
			{ emptyText = "Nothing here.", emptyIcon = "flag", emptyAction = { text = "Do it", onClick = function() done = done + 1 end } })
		t.list:SetHeight(300)
		t:SetData({})
		truthy(t.emptyIcon:IsShown()); truthy(t.emptyButton:IsShown()); truthy(t.empty:IsShown())
		t.emptyButton:Click()
		eq(done, 1)
		t:SetData({ { a = "x" } })
		falsy(t.emptyIcon:IsShown()); falsy(t.emptyButton:IsShown()); falsy(t.empty:IsShown())
		t.list:SetHeight(60)
		t:SetData({})
		falsy(t.emptyIcon:IsShown(), "too low: the sentence alone"); truthy(t.empty:IsShown())
		t.list:SetHeight(300)
		t:SetEmptyText("")
		falsy(t.emptyIcon:IsShown(), "no sentence, no picture")
	end)

	it("a status line of a tone starts with its picture, a plain one does not", function()
		local fs = CreateFrame("Frame"):CreateFontString(nil, "OVERLAY", "GameFontNormal")
		for token, icon in pairs(Widgets().TONE_ICONS) do
			Widgets().Say(fs, "Words", token)
			eq(said(fs), "Words", token)
			truthy(fs:GetText():find("^|T") ~= nil, token)
			notNil(AzerothAccord.Assets.IconCoords(icon), icon)
		end
		Widgets().Say(fs, "Words", "text-3")
		eq(fs:GetText(), "Words")
		Widgets().Say(fs, nil, "err")
		eq(fs:GetText(), "")
	end)

	it("a search field has a magnifier, and a cross that empties it while there is text", function()
		local got = {}
		local f = Widgets().EditBox(CreateFrame("Frame"), { width = 200, search = true, clearLabel = "Clear",
			onChange = function(text, user) got[#got + 1] = text .. "/" .. tostring(user) end })
		truthy(f.glass:IsShown()); falsy(f.cross:IsShown())
		f:SetText("abc")
		truthy(f.cross:IsShown())
		f.cross:Click()
		eq(f:GetText(), ""); falsy(f.cross:IsShown())
		eq(got[#got], "/true", "the view hears it as typed by the player")
		isNil(Widgets().EditBox(CreateFrame("Frame")).glass)
	end)

	it("the class mark is hidden until painted, then the colour of the class with a glow of the same colour", function()
		local f = CreateFrame("Frame")
		local m = Widgets().ClassMark(f)
		falsy(m:IsShown()); falsy(m.glow:IsShown())
		Widgets().PaintClassMark(m, 0.25, 0.78, 0.92)
		truthy(m:IsShown()); truthy(m.glow:IsShown())
		near(r1(m), 0.25, 1e-6)
		near((m.glow:GetVertexColor()), 0.25, 1e-6)
		truthy(m.glow._glow)
		eq(m:GetWidth(), 10)
		Widgets().ClearClassMark(m)
		falsy(m:IsShown()); falsy(m.glow:IsShown())
	end)

	it("the class colour is the game's, not the theme's: it survives a change of theme and the effects switch", function()
		local m = Widgets().ClassMark(CreateFrame("Frame"), 12)
		Widgets().PaintClassMark(m, 0.77, 0.12, 0.23)
		for _, id in ipairs(Th().List()) do
			Th().Apply(id)
			near(r1(m), 0.77, 1e-6, id)
		end
		C():Set("account.settings.effects", false)
		falsy(m.glow:IsShown())
		C():Set("account.settings.effects", true)
		truthy(m.glow:IsShown())
	end)

	it("a thin bar fills a fraction of its width, clamped, and hides its fill at zero", function()
		local bar = Widgets().ThinBar(CreateFrame("Frame"), { width = 200 })
		eq(bar:GetHeight(), 4)
		shows(bar.track, "surface-3"); shows(bar.fill, "accent")
		falsy(bar.fill:IsShown())
		bar:SetFraction(0.25); eq(bar.fill:GetWidth(), 50); truthy(bar.fill:IsShown())
		bar:SetFraction(7); eq(bar:GetFraction(), 1); eq(bar.fill:GetWidth(), 200)
		bar:SetFraction(-1); eq(bar:GetFraction(), 0); falsy(bar.fill:IsShown())
		bar:SetFraction("x"); eq(bar:GetFraction(), 0)
		bar:SetWidth(100); bar:SetFraction(0.5)
		Mock.RunScript(bar, "OnSizeChanged")
		eq(bar.fill:GetWidth(), 50)
	end)
end)

describe("tooltip", function()
	it("one form (#391): surface-3, radius 8, a border ring, a shadow, padding 12, the title in text-1 medium", function()
		local owner = CreateFrame("Frame")
		local tip = Widgets().Tooltip
		falsy(tip.IsShown())
		local f = tip.Show(owner, { "Title", "One line", { text = "Note", token = "text-3" } })
		truthy(f); truthy(tip.IsShown()); eq(tip.Owner(), owner)
		deepEq(tip.Lines(), { "Title", "One line", "Note" })
		eq(f.parts.fill._asset, "rr_fill_8"); shows(f.parts.fill, "surface-3")
		eq(f.parts.ring._asset, "rr_ring_8"); shows(f.parts.ring, "border")
		truthy(f.parts.shadow:IsShown())
		inks(f.lines[1], "text-1", "the title is not orange"); inks(f.lines[2], "text-1")
		inks(f.lines[3], "text-2", "a secondary line is text-2, never text-3")
		eq(f.lines[1]:GetFontObject(), Th().Font("BodyMedium")); eq(f.lines[2]:GetFontObject(), Th().Font("Body"))
		local function at(i) local _, _, _, x, y = f.lines[i]:GetPoint(1) return x, y end
		local x1, y1 = at(1)
		local _, y2 = at(2)
		local _, y3 = at(3)
		local h1, h2, h3 = f.lines[1]:GetStringHeight(), f.lines[2]:GetStringHeight(), f.lines[3]:GetStringHeight()
		truthy(h1 > 0 and h2 > 0 and h3 > 0)
		eq(x1, 12); eq(y1, -12); eq(y2, -(12 + h1 + 6)); eq(y3, y2 - h2 - 4)
		eq(f:GetHeight(), 12 + h1 + 6 + h2 + 4 + h3 + 12)
		eq(f:GetWidth(), wide(f.lines[2]) + 24)
		eq(f:GetFrameStrata(), "TOOLTIP")
		falsy(f:IsMouseEnabled(), "the pointer goes through it")
		Th().Apply("aurora")
		near(r1(f.parts.fill), token1("surface-3", "aurora"), 1e-6)
		near((f.lines[1]:GetTextColor()), token1("text-1", "aurora"), 1e-6)
		tip.Hide()
		falsy(tip.IsShown()); isNil(tip.Owner())
	end)

	it("one short line has the same form: no light box, no other padding or radius (#391)", function()
		local tip = Widgets().Tooltip
		local owner = CreateFrame("Frame")
		local f = tip.Show(owner, "Shorter text")
		eq(f.parts.fill._asset, "rr_fill_8"); shows(f.parts.fill, "surface-3")
		inks(f.lines[1], "text-1"); eq(f.lines[1]:GetFontObject(), Th().Font("Body"))
		eq(f:GetWidth(), wide(f.lines[1]) + 24); eq(f:GetHeight(), f.lines[1]:GetStringHeight() + 24)
		local _, _, _, x, y = f.lines[1]:GetPoint(1)
		eq(x, 12); eq(y, -12)
		tip.Show(owner, { text = "Careful", token = "accent-text" })
		inks(f.lines[1], "text-1", "the accent reads as text: a tooltip is not an action")
	end)

	it("a line of a kind has the kind's icon in its colour and its text in text-1: never colour alone (#391)", function()
		local tip = Widgets().Tooltip
		local f = tip.Show(CreateFrame("Frame"), { "Title", { text = "Done", token = "ok" }, { text = "Broken", token = "err" }, "Plain" })
		inks(f.lines[2], "text-1"); inks(f.lines[3], "text-1")
		truthy(f.marks[2]:IsShown()); shows(f.marks[2], "ok")
		deepEq(Mock.Look(f.marks[2]).texCoord, { AzerothAccord.Assets.IconCoords("check_circle", true) })
		truthy(f.marks[3]:IsShown()); shows(f.marks[3], "err")
		isNil(f.marks[4]); isNil(f.marks[1])
		local _, _, _, x = f.lines[2]:GetPoint(1)
		eq(x, 12 + 14 + 6, "the text after the icon")
		_, _, _, x = f.lines[4]:GetPoint(1)
		eq(x, 12)
		f = tip.Show(CreateFrame("Frame"), { "Only", "Plain" })
		falsy(f.marks[2]:IsShown(), "a reused line drops its icon")
	end)

	it("the whole texts of a table's cut cells are all alike: no title (#391)", function()
		local tip = Widgets().Tooltip
		local f = tip.Show(CreateFrame("Frame"), { "First cut", "Second cut", title = false })
		eq(f.lines[1]:GetFontObject(), Th().Font("Body")); inks(f.lines[1], "text-1")
		local _, _, _, _, y2 = f.lines[2]:GetPoint(1)
		eq(y2, -(12 + f.lines[1]:GetStringHeight() + 4))
	end)

	it("items and spells use the game's tooltip through one wrapper, with the addon's lines in the game's colours", function()
		local tip = Widgets().Tooltip
		local owner = CreateFrame("Frame")
		truthy(tip.Item(owner, 2589, "ANCHOR_RIGHT", { "Where it is", { text = "Note", token = "text-3" } }))
		eq(Mock.Look(GameTooltip).item, 2589); eq(Mock.Look(GameTooltip).owner, owner)
		deepEq(Mock.TipLines(), { "Where it is", "Note" })
		truthy(GameTooltip:IsShown())
		tip.HideItem()
		falsy(GameTooltip:IsShown())
		truthy(tip.Spell(owner, 133, nil, { "Rank 1/5" }))
		eq(Mock.Look(GameTooltip).spell, 133); deepEq(Mock.TipLines(), { "Rank 1/5" })
		falsy(tip.Spell(owner, nil))
	end)

	it("no view calls GameTooltip itself: only the Tooltip widget and the addon-menu button do (#391)", function()
		local offenders, files = {}, 0
		for _, name in ipairs(Mock.loadedFiles) do
			if name:find("^AzerothAccord/UI/") and not name:find("Widgets/Tooltip%.lua$") then
				local source = Mock.ReadSource(name)
				if source then
					files = files + 1
					local n = 0
					for text in (source .. "\n"):gmatch("([^\n]*)\n") do
						n = n + 1
						local code = text:gsub("%-%-.*$", "")
						if code:find("GameTooltip[:%.]") then offenders[#offenders + 1] = name .. ":" .. n end
					end
				end
			end
		end
		truthy(files > 50, "the views were read")
		deepEq(offenders, {})
	end)

	it("grows to its longest line up to a maximum and anchors where asked", function()
		local owner = CreateFrame("Frame")
		local tip = Widgets().Tooltip
		local f = tip.Show(owner, { "Title", string.rep("x", 200) })
		eq(f:GetWidth(), tip.MAX_WIDTH + 24)
		local point, rel, relPoint = f:GetPoint(1)
		eq(point, "TOP"); eq(rel, owner); eq(relPoint, "BOTTOM")
		f = tip.Show(owner, "x", "RIGHT")
		point, _, relPoint = f:GetPoint(1)
		eq(point, "LEFT"); eq(relPoint, "RIGHT")
		f = tip.Show(owner, "x", "TOP")
		point, _, relPoint = f:GetPoint(1)
		eq(point, "BOTTOM"); eq(relPoint, "TOP")
		f = tip.Show(owner, "x", "LEFT")
		point, _, relPoint = f:GetPoint(1)
		eq(point, "RIGHT"); eq(relPoint, "LEFT")
	end)

	it("the same frame serves every tooltip: a shorter one hides the extra lines", function()
		local owner = CreateFrame("Frame")
		local tip = Widgets().Tooltip
		local f = tip.Show(owner, { "a", "b", "c" })
		local g = tip.Show(owner, { "d" })
		eq(f, g)
		deepEq(tip.Lines(), { "d" })
		eq(_G.AzerothAccordTooltip, f)
	end)

	it("Attach shows it on hover from a string, a list or a function, and hides it on leave and on hide", function()
		local owner = CreateFrame("Button")
		local tip = Widgets().Tooltip
		local nothing = false
		tip.Attach(owner, function(self) if nothing then return nil end return { "Live", tostring(self == owner) } end)
		Mock.RunScript(owner, "OnEnter")
		deepEq(tip.Lines(), { "Live", "true" })
		Mock.RunScript(owner, "OnLeave")
		falsy(tip.IsShown())
		Mock.RunScript(owner, "OnEnter")
		owner:Hide()
		falsy(tip.IsShown())
		owner:Show()
		nothing = true
		Mock.RunScript(owner, "OnEnter")
		falsy(tip.IsShown())
		local plain = CreateFrame("Button")
		tip.Attach(plain, "Plain text")
		Mock.RunScript(plain, "OnEnter")
		deepEq(tip.Lines(), { "Plain text" })
	end)

	it("nothing to show hides it, and a frame's own scripts survive Attach", function()
		local tip = Widgets().Tooltip
		local owner = CreateFrame("Button")
		local own = 0
		owner:SetScript("OnEnter", function() own = own + 1 end)
		tip.Attach(owner, "Text")
		Mock.RunScript(owner, "OnEnter")
		eq(own, 1); truthy(tip.IsShown())
		tip.Show(owner, nil)
		falsy(tip.IsShown())
		tip.Show(owner, {})
		falsy(tip.IsShown())
	end)

	it("the game's GameTooltip is for items only, and only through Item", function()
		local tip = Widgets().Tooltip
		local owner = CreateFrame("Button")
		truthy(tip.Item(owner, "item:19019"))
		truthy(GameTooltip:IsShown())
		eq(Mock.Look(GameTooltip).owner, owner)
		tip.HideItem()
		falsy(GameTooltip:IsShown())
		falsy(tip.Item(owner, nil))
		local linkOwner = CreateFrame("Button")
		tip.AttachItem(linkOwner, function() return "item:2589" end, "ANCHOR_TOP")
		Mock.RunScript(linkOwner, "OnEnter")
		truthy(GameTooltip:IsShown())
		Mock.RunScript(linkOwner, "OnLeave")
		falsy(GameTooltip:IsShown())
		falsy(tip.IsShown(), "the addon's own tooltip was never used for the item")
	end)
end)

describe("data table: titles and odd texts (review UI-11, UI-12)", function()
	it("a column title stays inside its column, on one line, with the whole title in a tooltip", function()
		local t = Widgets().DataTable(CreateFrame("Frame"), {
			{ id = "a", title = "A very long column title indeed", width = 60, text = function(d) return d.a end },
			{ id = "b", title = "B", flex = 1, text = function(d) return d.b end },
		}, {})
		t:SetSize(400, 300)
		t:Layout()
		local h = t.heads[1]
		truthy(h.label:GetWidth() <= h:GetWidth() - 15 + 0.5, "the title leaves the arrow its room")
		truthy(h.label.tipsWhenCut)
		eq(h.label:GetText(), "A VERY LONG COLUMN TITLE INDEED")
	end)

	it("a cell that reads 'nan' or 'inf' sorts as a text, never as a number", function()
		local t = Widgets().DataTable(CreateFrame("Frame"), { { id = "n", title = "Name", flex = 1, text = function(d) return d.n end } }, {})
		t:SetSize(400, 300)
		t:SetData({ { n = "Nan" }, { n = "Bob" }, { n = "inf" }, { n = "12" }, { n = "Ann" } })
		t:Click("n")
		local names = {}
		for i, d in ipairs(t:GetData()) do names[i] = d.n end
		if names[1] ~= "12" then   -- the first click may sort descending: read it the other way
			local back = {}
			for i = #names, 1, -1 do back[#back + 1] = names[i] end
			names = back
		end
		deepEq(names, { "12", "Ann", "Bob", "inf", "Nan" })
		local nan = Widgets().Sorted({ { v = 0 / 0 }, { v = 1 }, { v = 2 } }, function(d) return d.v end, true)
		eq(nan[1].v, 2); eq(nan[2].v, 1); truthy(nan[3].v ~= nan[3].v, "a NaN has no value: last")
	end)
end)

describe("data table", function()
	local function people(n)
		local list = {}
		for i = 1, n do
			list[i] = { name = ("Member%04d"):format((i * 7919) % 10007), level = (i * 37) % 60 + 1, class = (i % 3 == 0) and "Mage" or "Druid" }
		end
		return list
	end
	local function columns(calls)
		return {
			{ id = "name", title = "Name", flex = 2, text = function(d) return d.name end },
			{ id = "level", title = "Level", width = 60, align = "RIGHT", mono = true, text = function(d) return d.level end,
				value = function(d) if calls then calls.value = calls.value + 1 end return d.level end },
			{ id = "class", title = "Class", flex = 1, text = function(d) if calls then calls.text = calls.text + 1 end return d.class end },
		}
	end
	local function table_(n, opts, calls)
		local host = CreateFrame("Frame")
		host:SetSize(600, 500)
		local t = Widgets().DataTable(host, columns(calls), opts or { emptyText = "Nobody" })
		t:SetSize(600, 500)
		t:SetData(people(n or 100))
		return t
	end

	it("fixed columns wider than the table shrink to fit, and the table clips its children (found in game, 2026-11-26)", function()
		local cols = { { id = "name", title = "Name", flex = 1, text = function(d) return d.name end } }
		for i = 1, 10 do cols[#cols + 1] = { id = "c" .. i, title = "C" .. i, width = 120, text = function() return "x" end } end
		local host = CreateFrame("Frame")
		host:SetSize(1000, 400)
		local t = Widgets().DataTable(host, cols, {})
		t:SetSize(1000, 400)
		t:SetData(people(5))
		t:Layout()
		truthy(Mock.Look(t).clipsChildren)
		truthy(t.shrink < 1)
		local last = t.pos[#t.pos]
		truthy(last.x + last.w <= 1000, "the last column ends inside the table")
		truthy(t.pos[1].w >= 60, "the flexible column keeps its minimum")
		-- a wide table keeps the widths it asked for
		t:SetSize(2000, 400)
		t:Layout()
		eq(t.shrink, 1)
		eq(t.pos[2].w, 120)
	end)

	it("has a header of 32 on surface-2 (radius 8, label medium in text-3) and rows of 32 (ui-style §9.6)", function()
		local t = table_(10)
		eq(t.head:GetHeight(), 32); eq(t.rows[1]:GetHeight(), 32)
		eq(t.head.fill._asset, "rr_fill_8"); shows(t.head.fill, "surface-2")
		eq(t.heads[1].label:GetFontObject(), Th().Font("label-medium"))
		inks(t.heads[1].label, "text-3")
		shows(t.rows[1].line, "border-subtle")
		falsy(t.rows[1].selection:IsShown())
	end)

	it("a selected row writes the state and muted texts of a render cell in the selection's colour (#495)", function()
		local data = { { name = "one" }, { name = "two" } }
		local t = Widgets().DataTable(CreateFrame("Frame"), {
			{ id = "name", title = "Name", render = function(fs, d)
				fs:SetText(d.name)
				Th().Text(fs, "err")
			end } }, {})
		t:SetSize(600, 500)
		t:SetData(data)
		t:SetSelected(data[2])
		local rows = t:VisibleRows()
		inks(rows[2].cells[1], "on-secondary-container"); inks(rows[1].cells[1], "err")
		t:SetSelected(data[1])
		inks(rows[1].cells[1], "on-secondary-container"); inks(rows[2].cells[1], "err")
	end)

	it("the selected row is secondary-container with radius 4, its cells on-secondary-container", function()
		local wanted = "y"
		local t = Widgets().DataTable(CreateFrame("Frame"), {
			{ id = "a", title = "A", text = function(d) return d.a end },
			{ id = "b", title = "B", render = function(cell, d) cell:SetText(d.a); Th().Text(cell, "warn") end },
		}, { isSelected = function(d) return d.a == wanted end })
		t:SetSize(600, 500)
		local data = { { a = "x" }, { a = "y" } }
		t:SetData(data)
		local one, two = t.rows[1], t.rows[2]
		falsy(one.selection:IsShown()); truthy(two.selection:IsShown())
		eq(two.selection._asset, "rr_fill_4"); shows(two.selection, "secondary-container")
		inks(two.cells[1], "on-secondary-container"); inks(one.cells[1], "text-1")
		inks(two.cells[2], "on-secondary-container", "a state colour gives way to the selection's (#495)")
		Mock.RunScript(two, "OnEnter")
		shows(two.hover, "on-secondary-container")
		t:SetSelected(data[1])
		truthy(one.selection:IsShown()); falsy(two.selection:IsShown()); shows(two.hover, "text-1")
		truthy(t:IsSelected(data[1])); falsy(t:IsSelected(data[2]))
		t:SetSelected(nil)
		falsy(one.selection:IsShown()); inks(one.cells[1], "text-1")
	end)

	it("fills the visible rows only, from a pool, with the header outside the list", function()
		local t = table_(100)
		eq(#t.rows, 40)
		eq(t:Capacity(), 14)
		eq(#t:VisibleRows(), 14)
		eq(t:VisibleRows()[1].cells[1]:GetText(), t.sorted[1].name)
		eq(t.head:GetParent(), t); eq(t.list:GetParent(), t)
		eq(t.heads[1].label:GetText(), "NAME")
		falsy(t.empty:IsShown())
	end)

	it("sorts by a column, toggles the direction, keeps the order of equals and marks the column", function()
		local t = table_(100)
		truthy(t:SortBy("level"))
		local id, desc = t:GetSort()
		eq(id, "level"); eq(desc, false)
		local rows = t:GetData()
		for i = 2, #rows do truthy(rows[i - 1].level <= rows[i].level, "ascending at " .. i) end
		t:SortBy("level")
		eq(select(2, t:GetSort()), true)
		rows = t:GetData()
		for i = 2, #rows do truthy(rows[i - 1].level >= rows[i].level, "descending at " .. i) end
		t:SortBy("name", false)
		rows = t:GetData()
		for i = 2, #rows do truthy(rows[i - 1].name:lower() <= rows[i].name:lower(), "by name at " .. i) end
		near((t.heads[1].label:GetTextColor()), token1("accent-text"), 1e-6)
		near((t.heads[2].label:GetTextColor()), token1("text-3"), 1e-6)
		truthy(t.heads[1].arrow:IsShown()); falsy(t.heads[2].arrow:IsShown())
		falsy(t:SortBy("nope"))
		eq(t:VisibleRows()[1].cells[1]:GetText(), rows[1].name)
	end)

	it("equal keys keep their original order (a stable sort) and numbers sort before text", function()
		local host = CreateFrame("Frame")
		local t = Widgets().DataTable(host, { { id = "k", title = "K", text = function(d) return d.k end } }, {})
		t:SetData({ { k = "b", n = 1 }, { k = "a", n = 2 }, { k = "b", n = 3 }, { k = "a", n = 4 }, { k = "10", n = 5 }, { k = "9", n = 6 } })
		t:SortBy("k", false)
		local order = {}
		for _, d in ipairs(t:GetData()) do order[#order + 1] = d.n end
		deepEq(order, { 6, 5, 2, 4, 1, 3 })
		t:SortBy("k", true)
		order = {}
		for _, d in ipairs(t:GetData()) do order[#order + 1] = d.n end
		deepEq(order, { 1, 3, 2, 4, 5, 6 }, "descending reverses the keys, not the order of equals")
	end)

	it("scrolls with the wheel and with SetOffset, and clamps at both ends", function()
		local t = table_(100)
		t:SortBy("name", false)
		local data = t:GetData()
		Mock.RunScript(t.list, "OnMouseWheel", -1)
		eq(t.offset, 3)
		eq(t:VisibleRows()[1].cells[1]:GetText(), data[4].name)
		Mock.RunScript(t.list, "OnMouseWheel", 1)
		eq(t.offset, 0)
		t:SetOffset(-50); eq(t.offset, 0)
		t:SetOffset(500); eq(t.offset, 100 - t:Capacity())
		eq(t:VisibleRows()[#t:VisibleRows()].cells[1]:GetText(), data[100].name)
		truthy(t.scroll:IsShown())
		local short = table_(5)
		falsy(short.scroll:IsShown())
		eq(#short:VisibleRows(), 5)
	end)

	it("a thousand members: a sort or a scroll fills a pool of rows and creates no region", function()
		local calls = { value = 0, text = 0 }
		local t = table_(1000, { emptyText = "Nobody" }, calls)
		local regions = count(t)
		calls.value, calls.text = 0, 0
		t:SortBy("level")
		eq(calls.value, 1000, "each key is computed once per sort")
		truthy(calls.text <= 40, "cells are filled for the rows that show only")
		eq(count(t), regions); eq(#t.rows, 40)
		t:SortBy("level")
		t:SetOffset(600)
		t:SetData(people(1000))
		t:SortBy("name")
		eq(count(t), regions, "no region made while the data changed")
		eq(#t:GetData(), 1000)
		eq(#t:VisibleRows(), 14)
	end)

	it("the pool grows when the window gets taller, never while it is filled", function()
		local t = table_(200)
		eq(#t.rows, 40)
		t.list:SetHeight(50 * 32)
		Mock.RunScript(t, "OnSizeChanged")
		eq(#t.rows, 50)
		eq(t:Capacity(), 50)
		eq(#t:VisibleRows(), 50)
		t.list:SetHeight(500 * 32)
		Mock.RunScript(t, "OnSizeChanged")
		eq(#t.rows, 100, "capped by maxPool")
	end)

	it("shows the empty text the caller gave when there is nothing, and hides it with data", function()
		local t = table_(0)
		truthy(t.empty:IsShown()); eq(t.empty:GetText(), "Nobody")
		eq(#t:VisibleRows(), 0)
		t:SetEmptyText("Nothing here")
		eq(t.empty:GetText(), "Nothing here")
		t:SetData(people(3))
		falsy(t.empty:IsShown())
		eq(#t:VisibleRows(), 3)
		t:SetData(nil)
		truthy(t.empty:IsShown())
		local bare = Widgets().DataTable(CreateFrame("Frame"), columns(), {})
		eq(bare.empty:GetText(), "", "no text of its own")
	end)

	it("a row of a member: left click opens the card, right click the menu (review U-06)", function()
		local A = AzerothAccord
		local opened, asked, chosen = {}, {}, nil
		local Card = A.MemberCard
		local realOpen, realItems = Card.Open, Card.MenuItems
		Card.Open = function(_, ref) if ref == "gone" then return false end opened[#opened + 1] = ref return true end
		Card.MenuItems = function(refs)
			asked = refs
			if refs[1] == "gone" or refs[1] == nil then return {}, nil end
			return { { text = "Card" } }, #refs == 1 and refs[1] or nil
		end
		local columns = { { id = "a", title = "A", text = function(d) return d.a or "" end } }
		local plain = Widgets().DataTable(CreateFrame("Frame"), columns, { pool = 3,
			member = function(d) return d.who end,
			menu = function(d) return d.own and { { text = "Do", onClick = function() chosen = d.a end } } or {} end })
		plain:SetData({ { who = "Bob", own = true, a = "1" }, { who = { "gone", "Ann" }, a = "2" }, { who = "gone", a = "3" } })
		local rows = plain:VisibleRows()
		rows[1]:Click()
		rows[2]:Click()
		rows[3]:Click()
		deepEq(opened, { "Bob", "Ann" }, "the first member with a card")
		rows[1]:Click("RightButton")
		local menu = Widgets().Menu
		truthy(menu.IsOpen())
		local texts = {}
		for i, item in ipairs(menu.frame.items) do texts[i] = item.text end
		deepEq(texts, { "Bob", "Do", "Card" }, "the name, the row's actions, the card")
		deepEq(asked, { "Bob" })
		menu.frame.rows[2]:Click()
		eq(chosen, "1")
		rows[3]:Click("RightButton")
		falsy(menu.IsOpen(), "nothing to show: no menu")
		eq(#opened, 2, "a right click never opens the card by itself")
		-- a row with a meaning of its own keeps the left click; the right click still has the member
		local selected = 0
		local record = Widgets().DataTable(CreateFrame("Frame"), columns, { pool = 1,
			onRowClick = function() selected = selected + 1 end, member = function() return "Bob" end })
		record:SetData({ { a = "x" } })
		record:VisibleRows()[1]:Click()
		eq(selected, 1); eq(#opened, 2)
		record:VisibleRows()[1]:Click("RightButton")
		eq(selected, 1); truthy(menu.IsOpen())
		menu.Hide()
		Card.Open, Card.MenuItems = realOpen, realItems
	end)

	it("clicks, custom cells, row hooks, the colour of a cell and the fixed and flexible widths", function()
		local clicked, setups, updates = nil, 0, 0
		local host = CreateFrame("Frame")
		local t = Widgets().DataTable(host, {
			{ id = "a", title = "A", width = 100, text = function(d) return d.a end, token = function(d) return d.hot and "err" or nil end },
			{ id = "b", title = "B", flex = 1, render = function(cell, d) cell:SetText("<" .. d.a .. ">") end },
			{ id = "c", title = "C", flex = 3, text = function() return "c" end },
		}, { pool = 4, rowSetup = function() setups = setups + 1 end, rowUpdate = function() updates = updates + 1 end,
			onRowClick = function(d, row) clicked = { d, row } end })
		t:SetSize(928, 300)
		Mock.RunScript(t, "OnSizeChanged")
		t:SetData({ { a = "x" }, { a = "y", hot = true } })
		eq(setups, 4); eq(updates, 2)
		local rows = t:VisibleRows()
		eq(rows[2].cells[2]:GetText(), "<y>")
		near((rows[1].cells[1]:GetTextColor()), token1("text-1"), 1e-6)
		near((rows[2].cells[1]:GetTextColor()), token1("err"), 1e-6)
		Mock.RunScript(rows[2], "OnClick")
		eq(clicked[1].a, "y"); eq(clicked[2], rows[2])
		-- 928 wide: 12 of the scroll lane, 16 of margins, 100 fixed, 800 for the flexible ones shared 1:3
		eq(t.pos[1].w, 100); eq(t.pos[2].w, 200); eq(t.pos[3].w, 600)
		eq(t.pos[2].x, 108); eq(t.pos[3].x, 308)
		Mock.RunScript(rows[1], "OnEnter")   -- a state layer of text-1 at 8 % (M12.6)
		near(Mock.Look(rows[1].hover).color[1], token1("text-1"), 1e-6)
		near(rows[1].hover:GetAlpha(), 0.08, 1e-6)
		Mock.RunScript(rows[1], "OnLeave")
		near(rows[1].hover:GetAlpha(), 0, 1e-6)
	end)

	it("keeps a lane of 12 for the scroll bar: the rows and the last column end before it (#388, #386)", function()
		local W = Widgets()
		eq(W.TABLE_LANE, 12)
		local host = CreateFrame("Frame")
		local cols = { { id = "a", title = "A", flex = 1, text = function(d) return d.a end },
			{ id = "action", title = "", width = 148, sortable = false, text = function() return "" end } }
		local t = W.DataTable(host, cols, { pool = 4 })
		t:SetSize(600, 4 * 32 + 34)
		Mock.RunScript(t, "OnSizeChanged")
		local list = {}
		for i = 1, 20 do list[i] = { a = "Row " .. i } end
		t:SetData(list)
		truthy(t.scroll:IsShown(), "the list scrolls")
		local _, rel, relPoint, x = t.rows[1]:GetPoint(2)
		eq(rel, t.list); eq(relPoint, "TOPRIGHT"); eq(x, -12, "the row ends where the lane starts")
		local point, barRel, _, sx = t.scroll:GetPoint(1)
		eq(point, "TOPRIGHT"); eq(barRel, t.list); eq(sx, 0)
		eq(t.scroll:GetWidth(), 12, "the bar answers on the lane and not on the rows' buttons (#442)")
		eq(t.scroll.thumb:GetWidth(), 6); eq(t.scroll.track:GetWidth(), 6)
		local last = t.pos[#t.pos]
		truthy(last.x + last.w <= 600 - 12, "the last column ends left of the bar")
		eq(last.w, 148, "and keeps its width")
		t:SetData({ { a = "Only" } })
		falsy(t.scroll:IsShown())
		eq(t.pos[#t.pos].w, 148, "the columns do not move when the list stops scrolling")
		-- a table without the indicator (inside a sheet) keeps no lane
		local flat = W.DataTable(host, cols, { pool = 4, noScrollbar = true })
		flat:SetSize(600, 200)
		Mock.RunScript(flat, "OnSizeChanged")
		_, _, _, x = flat.rows[1]:GetPoint(2)
		eq(x, 0); eq(flat.lane, 0)
	end)

	-- 100 rows in a list 324 high: 10 rows show, the track is 320 and the thumb 32 (#460)
	local function scrolling(n)
		local t = table_(n or 100)
		t.list:SetHeight(324)
		t:SortBy("name", false)
		return t
	end
	local function thumbTop(t)
		local _, _, _, _, y = t.scroll.thumb:GetPoint(1)
		return -y
	end

	it("the scroll bar's thumb is as high as the share that shows and sits where the window is (#460)", function()
		local t = scrolling()
		eq(t:Capacity(), 10)
		eq(t.scroll:GetHeight(), 320)
		near(t.scroll.thumb:GetHeight(), 320 * 10 / 100, 1e-6)
		near(thumbTop(t), 0, 1e-6)
		t:SetOffset(45)
		near(thumbTop(t), (320 - 32) / 2, 1e-6)
		Mock.RunScript(t.list, "OnMouseWheel", -1)
		near(thumbTop(t), (320 - 32) * 48 / 90, 1e-6, "the wheel moves it too")
		t:SetOffset(90)
		near(thumbTop(t), 320 - 32, 1e-6, "at the end of the track")
		local long = scrolling(1000)
		eq(long.scroll.thumb:GetHeight(), 24, "never too small to grab")
	end)

	it("the scroll bar hides while everything fits and in a table without one (#460)", function()
		local t = scrolling(10)
		falsy(t.scroll:IsShown())
		t:SetData(people(11))
		truthy(t.scroll:IsShown())
		t:SetData(people(3))
		falsy(t.scroll:IsShown())
		local flat = table_(100, { noScrollbar = true })
		falsy(flat.scroll:IsShown())
		eq(flat.keys, nil, "no Page keys either")
	end)

	it("dragging the thumb scrolls to the row, at every interface scale (#460, #457)", function()
		for _, scale in ipairs({ 0.64, 1, 1.15 }) do
			Mock.SetScreen(1366 / 0.71, 768 / 0.71, 0.71)
			local t = scrolling()
			local data = t:GetData()
			local bar = t.scroll
			bar:SetScale(scale)
			bar:ClearAllPoints()   -- the mock knows the place of a frame anchored to the screen only
			bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
			local top, k = bar:GetTop(), bar:GetEffectiveScale() / UIParent:GetEffectiveScale()   -- the pointer is in UIParent's points
			local function at(under) Mock.MoveCursor(108 * k, (top - under) * k) end
			at(10)   -- on the thumb, 10 under its top
			Mock.RunScript(bar, "OnMouseDown", "LeftButton")
			eq(t.offset, 0, "grabbing moves nothing")
			at(10 + 144)
			eq(t.offset, 45, "half of the track, scale " .. scale)
			eq(t:VisibleRows()[1].cells.name:GetText(), data[46].name)
			near(thumbTop(t), 144, 1e-6)
			at(700)
			eq(t.offset, 90, "past the end")
			at(-50)
			eq(t.offset, 0, "past the top")
			Mock.RunScript(bar, "OnMouseUp", "LeftButton")
			at(200)
			eq(t.offset, 0, "let go")
		end
	end)

	it("a click on the track moves one page towards the pointer (#460)", function()
		Mock.SetScreen(1366, 768, 1)
		local t = scrolling()
		local bar = t.scroll
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
		local top = bar:GetTop()
		local function click(under)
			Mock.MoveCursor(108, top - under)
			Mock.RunScript(bar, "OnMouseDown", "LeftButton")
			Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		end
		click(300); eq(t.offset, 10)
		click(300); eq(t.offset, 20)
		click(2); eq(t.offset, 10, "above the thumb: back")
		t:SetOffset(85)
		click(318); eq(t.offset, 90, "clamped at the end")
		t:SetOffset(4)
		click(0); eq(t.offset, 0, "clamped at the top")
	end)

	it("the thumb answers the mouse: hover, held, rest (#460)", function()
		Mock.SetScreen(1366, 768, 1)
		local t = scrolling()
		local bar = t.scroll
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
		shows(bar.thumb, "text-3")
		Mock.RunScript(bar, "OnEnter")
		shows(bar.thumb, "text-2")
		Mock.MoveCursor(108, bar:GetTop() - 10)
		Mock.RunScript(bar, "OnMouseDown", "LeftButton")
		shows(bar.thumb, "text-1")
		Mock.RunScript(bar, "OnMouseUp", "LeftButton")
		shows(bar.thumb, "text-2")
		Mock.RunScript(bar, "OnLeave")
		shows(bar.thumb, "text-3")
	end)

	it("Page Up and Page Down while the pointer is over the table, and no other key (#460)", function()
		local t = scrolling()
		local keys = t.keys
		Mock.RunOnUpdate(0.016)
		falsy(keys:IsKeyboardEnabled(), "the pointer is elsewhere")
		pointerOn(t, true)
		Mock.RunOnUpdate(0.016)
		truthy(keys:IsKeyboardEnabled())
		Mock.RunScript(keys, "OnKeyDown", "PAGEDOWN")
		eq(t.offset, 10); eq(keys:GetPropagateKeyboardInput(), false)
		Mock.RunScript(keys, "OnKeyDown", "PAGEUP")
		eq(t.offset, 0); eq(keys:GetPropagateKeyboardInput(), false)
		for _, key in ipairs({ "ESCAPE", "W", "ENTER" }) do
			Mock.RunScript(keys, "OnKeyDown", key)
			eq(keys:GetPropagateKeyboardInput(), true, key .. " goes to the game")
			eq(t.offset, 0)
		end
		Mock.world.inCombat = true
		Mock.RunOnUpdate(0.016)
		falsy(keys:IsKeyboardEnabled(), "never in combat")
		Mock.world.inCombat = false
		Mock.RunOnUpdate(0.016)
		truthy(keys:IsKeyboardEnabled())
		t:SetData(people(3))
		falsy(keys:IsKeyboardEnabled(), "nothing to scroll: the keyboard is given back")
	end)

	it("a flexible column with minWidth takes its room before the others share the rest (#389)", function()
		local W = Widgets()
		local host = CreateFrame("Frame")
		local t = W.DataTable(host, {
			{ id = "fixed", title = "F", width = 300, text = function() return "f" end },
			{ id = "what", title = "W", flex = 1, minWidth = 160, text = function() return "w" end },
			{ id = "other", title = "O", flex = 4, text = function() return "o" end },
		}, { pool = 2 })
		t:SetSize(300 + 16 + 12 + 400, 200)
		t:Layout()
		eq(t.pos[2].w, 160, "1/5 of 400 would be 80")
		eq(t.pos[3].w, 240, "the others share what is left")
		t:SetSize(300 + 16 + 12 + 1000, 200)
		t:Layout()
		eq(t.pos[2].w, 200); eq(t.pos[3].w, 800, "wide enough: the shares as asked")
		-- on a person column minWidth replaces the name's width
		local p = W.DataTable(host, { { id = "name", title = "N", flex = 1, minWidth = 100, text = function() return "n" end },
			{ id = "x", title = "X", flex = 9, text = function() return "x" end } }, { pool = 2 })
		p:SetSize(16 + 12 + 500, 200)
		p:Layout()
		eq(p.pos[1].w, 100)
	end)

	it("a click on a header sorts, a column that says sortable = false does not", function()
		local t = Widgets().DataTable(CreateFrame("Frame"), {
			{ id = "a", title = "A", text = function(d) return d.a end },
			{ id = "b", title = "B", sortable = false, text = function(d) return d.a end },
		}, {})
		t:SetData({ { a = "2" }, { a = "1" } })
		Mock.RunScript(t.heads[1], "OnClick")
		eq(t:GetData()[1].a, "1")
		falsy(t.heads[2]:GetScript("OnClick"))
	end)

	it("follows a change of theme: rows, header and lines are repainted", function()
		local t = table_(30)
		t:SortBy("name")
		local a = snapshot(t)
		Th().Apply("aurora")
		ne(snapshot(t), a)
		near((t.heads[1].label:GetTextColor()), token1("accent-text", "aurora"), 1e-6)
		near(Mock.Look(t.rows[1].line).color[1], token1("border-subtle", "aurora"), 1e-6)
		Th().Apply("nebula")
		eq(snapshot(t), a)
	end)
end)

describe("menu", function()
	local function open(items, width)
		return Widgets().Menu.Show(CreateFrame("Frame"), items, width)
	end

	it("has the look of the menu of a Select: flat surface-3, an outline, the chosen row washed with a tick at its right (ui-style §9.6)", function()
		local m = open({ { text = "A", checked = true }, { text = "B" }, { text = "C" } })
		local s = Widgets().Select(CreateFrame("Frame"), { width = 220, choices = { { id = 1, text = "A" }, { id = 2, text = "B" }, { id = 3, text = "C" } } })
		s:Select(1, true)
		s:Open()
		local list = s.list
		for _, f in ipairs({ m, list }) do
			shows(f.fill, "surface-3"); eq(f.ring._asset, "outline"); eq(f.ring.points, 1)
			falsy(f.parts, "no rounded panel and no shadow")
			local a, b = f.rows[1], f.rows[2]
			eq(a:GetHeight(), 32)
			truthy(a.mark:IsShown()); shows(a.mark, "control-active"); near(Mock.Look(a.mark).color[4], Th().CONTROL_ROW_ALPHA, 1e-9)
			truthy(a.tick:IsShown()); shows(a.tick, "control-active"); eq(a.tick:GetWidth(), 18)
			local point, _, _, x = a.tick:GetPoint(1)
			eq(point, "RIGHT"); eq(x, -12)
			falsy(b.mark:IsShown()); falsy(b.tick:IsShown())
			local _, _, _, at, top = a:GetPoint(1)
			eq(at, 1, "inside the ring"); eq(top, -4)
			local _, _, _, lead = b.label:GetPoint(1)
			eq(lead, 12)
		end
		s:Close()
		eq(m:GetWidth(), 220); eq(m:GetHeight(), 3 * 32 + 8)
		falsy(m.rows[1].check:IsShown(), "one choice: nothing at the left")
		eq(open({ { text = "A" } }, 60):GetWidth(), 112)
		eq(open({ { text = "A" } }, 900):GetWidth(), 280)
		Mock.RunScript(m.rows[1], "OnEnter")
		near(m.rows[1].hover:GetAlpha(), 0.08, 1e-9); shows(m.rows[1].hover, "text-1")
	end)

	it("lists the items under the anchor, with a check on the checked ones and a heading that is not a choice", function()
		local clicked = {}
		local m = open({
			{ text = "Columns", header = true },
			{ text = "Zone", checked = true, onClick = function() clicked[#clicked + 1] = "zone" end },
			{ text = "Rank", onClick = function() clicked[#clicked + 1] = "rank" end },
		})
		truthy(Widgets().Menu.IsOpen())
		eq(m, Widgets().Menu.frame)
		eq(m.rows[1].label:GetText(), "Columns")
		falsy(m.rows[1].check:IsShown(), "a heading has no check")
		falsy(m.rows[1].tick:IsShown())
		truthy(m.rows[2].tick:IsShown()); falsy(m.rows[3].tick:IsShown())
		m.rows[1]:Click()
		eq(#clicked, 0)
		truthy(Widgets().Menu.IsOpen(), "a click on a heading changes nothing")
		m.rows[3]:Click()
		deepEq(clicked, { "rank" })
		falsy(Widgets().Menu.IsOpen(), "choosing closes it")
	end)

	it("keepOpen flips the check and keeps the menu open, a click outside or Esc closes it", function()
		local n = 0
		local m = open({ { text = "Zone", checked = false, keepOpen = true, onClick = function() n = n + 1 end } })
		m.rows[1]:Click()
		truthy(m.rows[1].check:IsShown()); truthy(Widgets().Menu.IsOpen()); eq(n, 1)
		m.rows[1]:Click()
		falsy(m.rows[1].check:IsShown()); eq(n, 2)
		Mock.RunScript(m.catcher, "OnClick")
		falsy(Widgets().Menu.IsOpen())
		falsy(m.catcher:IsShown())
		open({ { text = "A" } })
		truthy(Widgets().Menu.IsOpen())
		local registered = false
		for _, name in ipairs(UISpecialFrames) do if name == "AzerothAccordKitMenu" then registered = true end end
		truthy(registered, "Esc closes it")
	end)

	it("where several can be on, each has its tick at the left and no wash; an icon keeps its place beside a tick", function()
		local m = open({ { text = "Columns", header = true }, { text = "Zone", checked = true, keepOpen = true },
			{ text = "Rank", checked = true, keepOpen = true }, { text = "Note", keepOpen = true } })
		for i = 2, 3 do
			local row = m.rows[i]
			truthy(row.check:IsShown()); shows(row.check, "control-active")
			falsy(row.tick:IsShown()); falsy(row.mark:IsShown())
		end
		falsy(m.rows[4].check:IsShown())
		local function lead(row) local _, _, _, x = row.label:GetPoint(1) return x end
		eq(lead(m.rows[1]), 12, "a heading at the edge"); eq(lead(m.rows[2]), 38); eq(lead(m.rows[4]), 38)
		m = open({ { text = "Open", icon = "chevron", checked = true }, { text = "Other", icon = "chevron" } })
		truthy(m.rows[1].check:IsShown()); shows(m.rows[1].check, "text-2")
		truthy(m.rows[1].tick:IsShown()); truthy(m.rows[1].mark:IsShown())
		truthy(m.rows[2].check:IsShown()); falsy(m.rows[2].tick:IsShown())
		-- a row used again as a plain one keeps nothing of it
		m = open({ { text = "Plain" } })
		falsy(m.rows[1].check:IsShown()); falsy(m.rows[1].tick:IsShown()); falsy(m.rows[1].mark:IsShown())
		eq(lead(m.rows[1]), 12)
	end)

	it("an entry that stays open may open a shorter menu from its click", function()
		local m = open({ { text = "A" }, { text = "B", keepOpen = true, onClick = function() open({ { text = "Only" } }) end } })
		m.rows[2]:Click()
		truthy(Widgets().Menu.IsOpen()); falsy(m.rows[2]:IsShown()); eq(m.rows[1].label:GetText(), "Only")
	end)

	it("a cut entry says itself in a tooltip", function()
		local m = open({ { text = "A very long entry" } })
		m.rows[1].label.IsTruncated = function() return true end
		Mock.RunScript(m.rows[1], "OnEnter")
		deepEq(Widgets().Tooltip.Lines(), { "A very long entry" })
		Mock.RunScript(m.rows[1], "OnLeave")
		falsy(Widgets().Tooltip.IsShown())
		m.rows[1].label.IsTruncated = nil
	end)

	-- One look, one place: a view that needs a menu calls the kit (Widgets.Select, Widgets.Menu, Widgets.MenuSurface).
	it("no view draws a menu of its own: no game drop-down, no rounded small panel (ui-style §9.6)", function()
		local allowed = { ["AzerothAccord/UI/Widgets/Controls.lua"] = 1,   -- the snackbar
			["AzerothAccord/UI/AuctionPopup.lua"] = 1 }                     -- the progress card
		local offenders, files = {}, 0
		for _, name in ipairs(Mock.loadedFiles) do
			local source = name:find("^AzerothAccord/UI/") and Mock.ReadSource(name)
			if source then
				files = files + 1
				local panels = 0
				for text in (source .. "\n"):gmatch("([^\n]*)\n") do
					local code = text:gsub("%-%-.*$", "")
					if code:find("UIDropDownMenu", 1, true) then offenders[#offenders + 1] = name .. ": UIDropDownMenu" end
					if code:find('radius = "extra%-small"') then panels = panels + 1 end
				end
				if panels > (allowed[name] or 0) then offenders[#offenders + 1] = name .. ": a small rounded panel" end
			end
		end
		truthy(files > 50, "the views were read")
		deepEq(offenders, {})
	end)

	it("one menu serves every call: another list replaces the rows and the extra rows hide", function()
		local m = open({ { text = "A" }, { text = "B" }, { text = "C" } })
		local again = open({ { text = "Only" } })
		eq(m, again)
		eq(again.rows[1].label:GetText(), "Only")
		falsy(again.rows[2]:IsShown()); falsy(again.rows[3]:IsShown())
		truthy(again:GetHeight() < m.rows[1]:GetHeight() * 3)
	end)

	it("follows a change of theme", function()
		local m = open({ { text = "A", checked = true }, { text = "B" } })
		local before = snapshot(m)
		Th().Apply("aurora")
		ne(snapshot(m), before)
		Th().Apply("nebula")
		eq(snapshot(m), before)
	end)
end)

describe("data table for a caller that sorts and changes columns (M6.13)", function()
	local function make(sorted)
		local host = CreateFrame("Frame")
		host:SetSize(600, 500)
		local clicks = {}
		local t = Widgets().DataTable(host, {
			{ id = "name", title = "Name", flex = 1, text = function(d) return d.name end },
			{ id = "level", title = "Level", width = 60, text = function(d) return d.level end },
			{ id = "note", title = "Note", width = 60, sortable = false, text = function() return "" end },
		}, { onSort = function(id) clicks[#clicks + 1] = id end, pool = 10 })
		t:SetSize(600, 500)
		return t, clicks
	end
	local function data(n)
		local list = {}
		for i = 1, n do list[i] = { name = "Z" .. (100 - i), level = i } end   -- already in the order the caller wants
		return list
	end

	it("a click on a header calls the caller and does not sort; SetData keeps the given order", function()
		local t, clicks = make()
		t:SetData(data(30))
		Mock.RunScript(t.heads[2], "OnClick")
		deepEq(clicks, { "level" })
		eq(t:GetData()[1].level, 1)
		eq(t:GetData()[30].level, 30)
		falsy(t.heads[3]:GetScript("OnClick"), "a column that is not sortable has no click")
	end)

	it("SetSortMark paints the arrow and the title of the sorted column, and clears it for an unknown one", function()
		local t = make()
		truthy(t:SetSortMark("level", true))
		local id, desc = t:GetSort()
		eq(id, "level"); truthy(desc)
		truthy(t.heads[2].arrow:IsShown()); falsy(t.heads[1].arrow:IsShown())
		near((t.heads[2].label:GetTextColor()), token1("accent-text"), 1e-6)
		near((t.heads[1].label:GetTextColor()), token1("text-3"), 1e-6)
		falsy(t:SetSortMark("nope"))
		falsy(t.heads[2].arrow:IsShown())
		isNil(t:GetSort())
	end)

	it("SetData keeps the place in the list when the caller sorts, or when asked", function()
		local t = make()
		t:SetData(data(100))
		t:SetOffset(20)
		t:SetData(data(100))
		eq(t.offset, 20)
		t:SetData(data(10))
		eq(t.offset, 0, "clamped when the list got short")
		local plain = Widgets().DataTable(CreateFrame("Frame"), { { id = "a", title = "A", text = function(d) return d.level end } }, {})
		plain:SetSize(600, 500)
		plain:SetData(data(100))
		plain:SetOffset(20)
		plain:SetData(data(100))
		eq(plain.offset, 0, "a table that sorts starts at the top")
		plain:SetOffset(20)
		plain:SetData(data(100), true)
		eq(plain.offset, 20, "unless the caller asks to keep the place")
	end)

	it("SetColumns gives the table another set of columns, reusing the header buttons and the cells", function()
		local t = make()
		t:SetData(data(5))
		local head1, cell1 = t.heads[1], t.rows[1].cells[1]
		t:SetColumns({
			{ id = "level", title = "Lvl", width = 80, mono = true, text = function(d) return d.level end },
		})
		t:Refresh()
		eq(t.heads[1], head1); eq(t.rows[1].cells[1], cell1)
		eq(head1.label:GetText(), "LVL")
		falsy(t.heads[2]:IsShown()); falsy(t.heads[3]:IsShown())
		eq(t.rows[1].cells[1]:GetText(), "1")
		falsy(t.rows[1].cells[2]:IsShown()); falsy(t.rows[1].cells[3]:IsShown())
		eq(t.rows[1].cells[1]:GetFontObject(), Th().Font("Mono"))
		t:SetColumns({
			{ id = "name", title = "Name", flex = 1, text = function(d) return d.name end },
			{ id = "level", title = "Level", width = 60, text = function(d) return d.level end },
			{ id = "x", title = "X", width = 60, text = function() return "x" end },
		})
		t:Refresh()
		truthy(t.heads[3]:IsShown()); truthy(t.rows[1].cells[3]:IsShown())
		eq(t.rows[1].cells[3]:GetText(), "x")
		eq(t.rows[1].cells[1]:GetFontObject(), Th().Font("Body"))
	end)

	it("keeps the sort mark through SetColumns when the column is still there", function()
		local t = make()
		t:SetSortMark("level", false)
		t:SetColumns({ { id = "level", title = "L", width = 60, text = function(d) return d.level end },
			{ id = "name", title = "N", flex = 1, text = function(d) return d.name end } })
		truthy(t.heads[1].arrow:IsShown())
		t:SetColumns({ { id = "name", title = "N", flex = 1, text = function(d) return d.name end } })
		falsy(t.heads[1].arrow:IsShown())
		isNil(t:GetSort())
	end)
end)
