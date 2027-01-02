-- Theme, Assets and Motion (M6.10): the tokens of docs/specs/ui-style.md §4 in three themes, WCAG contrast of text on
-- surfaces, the registry of tinted regions and Theme.Apply, fonts with the game fallback, Px, the 9-slice shapes, the
-- assets table, the effects and animations preferences, and the look settings saved per account.
-- Adapted from FDCP's Tests/test_theme.lua and Tests/test_controls.lua (the motion part), same owner, GPL-3.0 (ADR 0021).

local function Th() return AzerothAccord.Theme end
local function M() return AzerothAccord.Motion end
local function C() return AzerothAccord.Config end

local function lin(c)
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end
local function luminance(c) return 0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3]) end
local function contrast(a, b)
	local la, lb = luminance(a), luminance(b)
	if la < lb then la, lb = lb, la end
	return (la + 0.05) / (lb + 0.05)
end
local function color(id, token) local t = Th().themes[id]; return t[token] end
-- The colour of a token in theme `id` and colour-vision mode `mode` (ui-style §10): the theme's, or the mode's override.
local MODES = { "normal", "rg", "by" }
local function colorM(id, token, mode) return { Th().Color(token, id, mode) } end
local W = T.include("widgets.lua")
local groupOf, first = W.group, W.first
before_boot(function() W.record() end)
local function output() return table.concat(Mock.PlainOutput(), "\n") end

describe("tokens", function()
	it("three themes, Nebula the default", function()
		deepEq(Th().List(), { "nebula", "aurora", "accord" })
		eq(Th().DEFAULT, "nebula")
		eq(Th().Current(), "nebula")
		falsy(Th().Has("drago"), "Drago is FDCP's: Accord has the Accord theme")
		eq(Th().Name("accord"), "Accord")
	end)

	it("the themes are the ones the settings accept", function()
		deepEq(C().THEMES, Th().List())
		for _, id in ipairs(Th().List()) do truthy(Th().Has(id)) end
	end)

	it("every theme defines exactly the tokens of the table", function()
		local expected = {}
		for _, token in ipairs(Th().TOKENS) do expected[token] = true end
		for id, t in pairs(Th().themes) do
			for token in pairs(expected) do truthy(t[token], id .. " lacks " .. token) end
			for key, value in pairs(t) do
				if type(value) == "table" then truthy(expected[key], id .. " has an unknown token " .. key) end
			end
		end
	end)

	it("every colour is four numbers between 0 and 1", function()
		for id, t in pairs(Th().themes) do
			for _, token in ipairs(Th().TOKENS) do
				local c = t[token]
				eq(#c, 4, id .. " " .. token)
				for i = 1, 4 do truthy(c[i] >= 0 and c[i] <= 1, id .. " " .. token) end
			end
		end
	end)

	it("keeps the values of FDCP for Nebula and Aurora", function()
		local r, g, b = Th().Color("accent", "nebula")
		near(r, 0xFC / 255, 1e-6); near(g, 0x7E / 255, 1e-6); near(b, 0x46 / 255, 1e-6)
		local _, _, _, a = Th().Color("border", "nebula")
		near(a, 0.14, 1e-6)
		near((Th().Color("accent", "aurora")), 0, 1e-6)
		near((Th().Color("surface-1", "aurora")), 1, 1e-6)
	end)

	it("keeps the values of the Accord theme of the spec", function()
		local r, g, b = Th().Color("accent", "accord")
		near(r, 0xD9 / 255, 1e-6); near(g, 0xB5 / 255, 1e-6); near(b, 0x4E / 255, 1e-6)
		r, g, b = Th().Color("bg", "accord")
		near(r, 0x04 / 255, 1e-6); near(g, 0x17 / 255, 1e-6); near(b, 0x1A / 255, 1e-6)
		r, g, b = Th().Color("neon", "accord")
		near(r, 0x7D / 255, 1e-6); near(g, 0xE8 / 255, 1e-6); near(b, 0xB5 / 255, 1e-6)
		local _, _, _, a = Th().Color("scrim", "accord")
		near(a, 0.72, 1e-6)
		truthy(Th().themes.accord.dark)
		truthy(Th().themes.nebula.dark)
		falsy(Th().themes.aurora.dark)
	end)

	it("an unknown token is magenta, so a typo shows", function()
		deepEq({ Th().Color("no-such-token") }, { 1, 0, 1, 1 })
	end)
end)

describe("contrast", function()
	local surfaces = { "bg", "surface-1", "surface-2", "surface-3", "raised" }

	it("the group graph reads on its canvas: dots and the hover violet 3:1, names 4.5:1, in every theme (ui-style §9.14)", function()
		for id in pairs(Th().themes) do
			local bg = color(id, "graph-bg")
			for _, mode in ipairs(MODES) do
				for _, token in ipairs(Th().GRAPH) do
					local ratio = contrast(colorM(id, token, mode), bg)
					truthy(ratio >= 3, ("%s/%s %s on graph-bg = %.2f"):format(id, mode, token, ratio))
				end
			end
			truthy(contrast(color(id, "graph-accent"), bg) >= 3, id .. " graph-accent")
			for _, text in ipairs({ "graph-text", "graph-text-hi" }) do
				local ratio = contrast(color(id, text), bg)
				truthy(ratio >= 4.5, ("%s %s on graph-bg = %.2f"):format(id, text, ratio))
			end
		end
	end)

	it("the outline of a control reaches 3:1 on the surfaces it lies on, in every theme (usability pass)", function()
		for id in pairs(Th().themes) do
			for _, s in ipairs({ "bg", "surface-1", "surface-2", "surface-3" }) do
				local ratio = contrast(color(id, "outline"), color(id, s))
				truthy(ratio >= 3, ("%s outline on %s = %.2f"):format(id, s, ratio))
			end
		end
	end)

	it("the scroll bar's thumb reaches 3:1 on its track over every surface, in every theme (#460)", function()
		local tokens = AzerothAccord.Widgets.SCROLL_TOKENS
		for id in pairs(Th().themes) do
			local track = color(id, tokens.track)
			for _, mode in ipairs(MODES) do
				for _, s in ipairs(surfaces) do
					local under = color(id, s)
					local fill = {}
					for i = 1, 3 do fill[i] = track[i] * track[4] + under[i] * (1 - track[4]) end
					for _, state in ipairs({ "thumb", "hover", "drag" }) do
						local ratio = contrast(colorM(id, tokens[state], mode), fill)
						truthy(ratio >= 3, ("%s/%s %s on the track over %s = %.2f"):format(id, mode, tokens[state], s, ratio))
					end
				end
			end
		end
	end)

	it("a status badge reads on the light theme: its tone at 16 percent under its own text", function()
		for _, mode in ipairs(MODES) do
			for _, tone in ipairs({ "ok", "warn" }) do
				for _, s in ipairs({ "bg", "surface-1", "surface-2" }) do
					local c, under = colorM("aurora", tone, mode), color("aurora", s)
					local fill = { c[1] * 0.16 + under[1] * 0.84, c[2] * 0.16 + under[2] * 0.84, c[3] * 0.16 + under[3] * 0.84 }
					truthy(contrast(c, fill) >= 4.5, mode .. " " .. tone .. " on " .. s)
				end
			end
		end
	end)

	it("text-1 and text-2 reach 4.5:1 on every surface of every theme", function()
		for id in pairs(Th().themes) do
			for _, s in ipairs(surfaces) do
				for _, text in ipairs({ "text-1", "text-2" }) do
					local ratio = contrast(color(id, text), color(id, s))
					truthy(ratio >= 4.5, ("%s %s on %s = %.2f"):format(id, text, s, ratio))
				end
			end
		end
	end)

	it("text-3 (the muted text) reaches 3:1 and accent-text 4.5:1 on the card surfaces", function()
		for id in pairs(Th().themes) do
			for _, s in ipairs({ "bg", "surface-1", "surface-2" }) do
				local r3 = contrast(color(id, "text-3"), color(id, s))
				truthy(r3 >= 3, ("%s text-3 on %s = %.2f"):format(id, s, r3))
				local ra = contrast(color(id, "accent-text"), color(id, s))
				truthy(ra >= 4.5, ("%s accent-text on %s = %.2f"):format(id, s, ra))
			end
		end
	end)

	it("the text of the primary button reaches 4.5:1 on its accent", function()
		for id in pairs(Th().themes) do
			local ratio = contrast(color(id, "on-accent"), color(id, "accent"))
			truthy(ratio >= 4.5, ("%s on-accent on accent = %.2f"):format(id, ratio))
		end
	end)

	it("the state colours read on the window background, in every colour-vision mode", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, token in ipairs({ "ok", "warn", "err" }) do
					for _, s in ipairs({ "bg", "surface-1", "surface-2" }) do
						local ratio = contrast(colorM(id, token, mode), color(id, s))
						truthy(ratio >= 4.5, ("%s/%s %s on %s = %.2f"):format(id, mode, token, s, ratio))
					end
				end
				local ratio = contrast(color(id, "on-error"), colorM(id, "err", mode))
				truthy(ratio >= 4.5, ("%s/%s on-error on err = %.2f"):format(id, mode, ratio))
			end
		end
	end)

	-- #495 (review A-04)
	it("the ok and warn badges read: 16 percent over their opaque surface-1 base, wherever they lie (#495)", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, token in ipairs({ "ok", "warn" }) do
					local c, under = colorM(id, token, mode), color(id, "surface-1")
					local fill = { c[1] * 0.16 + under[1] * 0.84, c[2] * 0.16 + under[2] * 0.84, c[3] * 0.16 + under[3] * 0.84 }
					local ratio = contrast(c, fill)
					truthy(ratio >= 4.5, ("%s/%s %s badge = %.2f"):format(id, mode, token, ratio))
				end
			end
		end
	end)

	it("the state texts reach 4.5:1 on every surface, raised included, in every theme and mode (#495)", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, token in ipairs({ "ok", "warn", "err" }) do
					for _, s in ipairs({ "bg", "surface-1", "surface-2", "surface-3", "raised" }) do
						local ratio = contrast(colorM(id, token, mode), color(id, s))
						truthy(ratio >= 4.5, ("%s/%s %s on %s = %.2f"):format(id, mode, token, s, ratio))
					end
				end
			end
		end
	end)

	it("the error badge reads: its tone at 16 percent under its own text, in every theme and mode (#495)", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, s in ipairs({ "bg", "surface-1", "surface-2" }) do
					local c, under = colorM(id, "err", mode), color(id, s)
					local fill = { c[1] * 0.16 + under[1] * 0.84, c[2] * 0.16 + under[2] * 0.84, c[3] * 0.16 + under[3] * 0.84 }
					local ratio = contrast(c, fill)
					truthy(ratio >= 4.5, ("%s/%s err badge on %s = %.2f"):format(id, mode, s, ratio))
				end
			end
		end
	end)

	it("on a selected row the state and muted texts are in the selection's colour, 4.5:1; the token comes back (#495)", function()
		deepEq(Th().SELECTION_SWAP, { ok = true, warn = true, err = true, ["text-3"] = true })
		local row = CreateFrame("Frame")
		local child = CreateFrame("Frame", nil, row)
		local texts = { err = row:CreateFontString(), ["text-3"] = row:CreateFontString(), ok = child:CreateFontString(),
			warn = child:CreateFontString(), ["text-2"] = row:CreateFontString() }
		for token, fs in pairs(texts) do Th().Text(fs, token) end
		local function shows(fs, id, mode, token)
			local r, g, b = fs:GetTextColor()
			local c = colorM(id, token, mode)
			near(r, c[1], 1e-6, token); near(g, c[2], 1e-6, token); near(b, c[3], 1e-6, token)
		end
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				Th().Apply(id); Th().ApplyVision(mode)
				Th().OnSelection(row, true)
				for token, fs in pairs(texts) do
					local want = Th().SELECTION_SWAP[token] and "on-secondary-container" or token
					shows(fs, id, mode, want)
					local r, g, b = fs:GetTextColor()
					local ratio = contrast({ r, g, b }, color(id, "secondary-container"))
					truthy(ratio >= 4.5, ("%s/%s %s on the selected row = %.2f"):format(id, mode, token, ratio))
				end
				Th().Text(texts.err, "warn")   -- a view that paints while the row is selected
				shows(texts.err, id, mode, "on-secondary-container")
				Th().Text(texts.err, "err")
				Th().OnSelection(row, false)
				for token, fs in pairs(texts) do shows(fs, id, mode, token) end
			end
		end
		Th().ApplyVision("normal"); Th().Apply("nebula")
	end)

	local function pair(id, a, b) return contrast(color(id, a), color(id, b)) end

	it("the quest level and recipe colours reach 4.5:1 on every surface and on the selected row (M16.4, M17.4)", function()
		local on = { "bg", "surface-1", "surface-2", "surface-3", "raised", "secondary-container" }
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, token in ipairs({ "quest-gray", "quest-green", "quest-yellow", "quest-orange", "quest-red",
					"prof-gray", "prof-green", "prof-yellow", "prof-orange" }) do
					for _, s in ipairs(on) do
						local ratio = contrast(colorM(id, token, mode), color(id, s))
						truthy(ratio >= 4.5, ("%s/%s %s on %s = %.2f"):format(id, mode, token, s, ratio))
					end
				end
			end
		end
	end)

	it("the accent and the neon read as shapes (3:1) on the window background of every theme", function()
		for id in pairs(Th().themes) do
			truthy(pair(id, "accent", "bg") >= 3, id .. " accent on bg = " .. pair(id, "accent", "bg"))
			truthy(pair(id, "neon", "bg") >= 3 or id == "nebula", id .. " neon on bg")
		end
	end)

	it("the state colours read on the raised and secondary surfaces too (3:1 as a badge text on its tint)", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				for _, token in ipairs({ "ok", "warn", "err", "accent-text" }) do
					for _, s in ipairs({ "surface-3", "raised" }) do
						local ratio = contrast(colorM(id, token, mode), color(id, s))
						truthy(ratio >= 3, ("%s/%s %s on %s = %.2f"):format(id, mode, token, s, ratio))
					end
				end
			end
		end
	end)

	it("the strong border is a visible edge on every surface (1.3:1 at least)", function()
		for id, t in pairs(Th().themes) do
			local b = t["border-strong"]
			for _, s in ipairs({ "bg", "surface-1", "surface-2" }) do
				local base = t[s]
				local mixed = { b[1] * b[4] + base[1] * (1 - b[4]), b[2] * b[4] + base[2] * (1 - b[4]), b[3] * b[4] + base[3] * (1 - b[4]) }
				truthy(contrast(mixed, base) >= 1.3, id .. " border-strong on " .. s)
			end
		end
	end)

	it("the M3 roles of M12.6: text on its container 4.5:1, the tonal fill a visible step from surface-1 (ui-style §9.1)", function()
		for id in pairs(Th().themes) do
			local r = pair(id, "on-secondary-container", "secondary-container")
			truthy(r >= 4.5, ("%s on-secondary-container = %.2f"):format(id, r))
			r = pair(id, "inverse-on-surface", "inverse-surface")
			truthy(r >= 4.5, ("%s inverse-on-surface = %.2f"):format(id, r))
			r = pair(id, "on-error", "err")
			truthy(r >= 4.5, ("%s on-error on err = %.2f"):format(id, r))
			r = pair(id, "secondary-container", "surface-1")
			truthy(r >= 1.3, ("%s secondary-container on surface-1 = %.2f"):format(id, r))
			-- the inverse surface stands out of the window (a tooltip on the dark themes is light, on Aurora dark)
			r = pair(id, "inverse-surface", "bg")
			truthy(r >= 3, ("%s inverse-surface on bg = %.2f"):format(id, r))
		end
	end)

	it("the M3 roles' worst cases are the ones of the spec table (ui-style §9.1)", function()
		local function worst(a, b)
			local w = math.huge
			for id in pairs(Th().themes) do w = math.min(w, pair(id, a, b)) end
			return w
		end
		near(worst("on-secondary-container", "secondary-container"), 8.24, 0.01)
		near(worst("inverse-on-surface", "inverse-surface"), 12.01, 0.01)
		near(worst("on-error", "err"), 5.92, 0.01)
		near(worst("secondary-container", "surface-1"), 1.42, 0.01)
	end)

	-- #437 (owner 2026-12-02): the active form controls are teal. Normal and the colour-vision modes share it.
	local ON = { "bg", "surface-1", "surface-2", "surface-3" }
	local function blend(top, alpha, base)
		return { top[1] * alpha + base[1] * (1 - alpha), top[2] * alpha + base[2] * (1 - alpha), top[3] * alpha + base[3] * (1 - alpha) }
	end

	it("the active controls are teal: 4.5:1 on every surface, what lies on them reads, never the accent (#437)", function()
		for id in pairs(Th().themes) do
			for _, mode in ipairs(MODES) do
				local teal = colorM(id, "control-active", mode)
				for _, surface in ipairs({ "bg", "surface-1", "surface-2", "surface-3", "raised" }) do
					local r = contrast(teal, color(id, surface))
					truthy(r >= 4.5, ("%s/%s control-active on %s = %.2f"):format(id, mode, surface, r))
				end
				local r = contrast(color(id, "surface-1"), teal)
				truthy(r >= 4.5, ("%s/%s the tick and the label on control-active = %.2f"):format(id, mode, r))
			end
			local fr, fg, fb = Th().Color("control-active", id)
			truthy(fg > fr and fb > fr and fg >= fb, id .. ": a teal")
			local ar, ag, ab = Th().Color("accent", id)
			truthy(math.abs(fr - ar) + math.abs(fg - ag) + math.abs(fb - ab) > 0.3, id .. ": not the accent")
		end
		local r, g, b = Th().Color("control-active", "nebula")
		near(r, 0x2E / 255, 1e-6); near(g, 0xC4 / 255, 1e-6); near(b, 0xA6 / 255, 1e-6)   -- the owner's value
	end)

	it("the chosen row of a Select and the selected text of a field read on the teal wash (#437)", function()
		for id in pairs(Th().themes) do
			local teal = color(id, "control-active")
			for _, surface in ipairs({ "surface-2", "surface-3" }) do
				local row = blend(teal, Th().CONTROL_ROW_ALPHA, color(id, surface))
				for _, ink in ipairs({ "text-1", "text-2" }) do
					local r = contrast(color(id, ink), row)
					truthy(r >= 4.5, ("%s %s on the chosen row over %s = %.2f"):format(id, ink, surface, r))
				end
				local r = contrast(teal, row)
				truthy(r >= 3, ("%s the tick on the chosen row over %s = %.2f"):format(id, surface, r))
			end
			local r = contrast(color(id, "text-1"), blend(teal, Th().CONTROL_SELECTION_ALPHA, color(id, "surface-2")))
			truthy(r >= 4.5, ("%s selected text = %.2f"):format(id, r))
		end
	end)

	-- CIEDE2000, the distance of two colours as the eye sees them
	local function lab(c)
		local r, g, b = lin(c[1]), lin(c[2]), lin(c[3])
		local function f(t) if t > 0.008856 then return t ^ (1 / 3) end return 7.787 * t + 16 / 116 end
		local x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047)
		local y = f(0.2126 * r + 0.7152 * g + 0.0722 * b)
		local z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
		return 116 * y - 16, 500 * (x - y), 200 * (y - z)
	end
	local function distance(first_, second)
		local L1, a1, b1 = lab(first_)
		local L2, a2, b2 = lab(second)
		local atan2 = math.atan2 or math.atan
		local function chroma(a, b) return math.sqrt(a * a + b * b) end
		local cm = (chroma(a1, b1) + chroma(a2, b2)) / 2
		local G = 0.5 * (1 - math.sqrt(cm ^ 7 / (cm ^ 7 + 25 ^ 7)))
		a1, a2 = (1 + G) * a1, (1 + G) * a2
		local c1, c2 = chroma(a1, b1), chroma(a2, b2)
		local function hue(a, b) if a == 0 and b == 0 then return 0 end return math.deg(atan2(b, a)) % 360 end
		local h1, h2 = hue(a1, b1), hue(a2, b2)
		local dh = (c1 * c2 == 0) and 0 or h2 - h1
		if dh > 180 then dh = dh - 360 elseif dh < -180 then dh = dh + 360 end
		local dH = 2 * math.sqrt(c1 * c2) * math.sin(math.rad(dh / 2))
		local lm, cp = (L1 + L2) / 2, (c1 + c2) / 2
		local hm = h1 + h2
		if c1 * c2 ~= 0 then
			if math.abs(h1 - h2) <= 180 then hm = (h1 + h2) / 2
			elseif h1 + h2 < 360 then hm = (h1 + h2 + 360) / 2
			else hm = (h1 + h2 - 360) / 2 end
		end
		local T = 1 - 0.17 * math.cos(math.rad(hm - 30)) + 0.24 * math.cos(math.rad(2 * hm))
			+ 0.32 * math.cos(math.rad(3 * hm + 6)) - 0.20 * math.cos(math.rad(4 * hm - 63))
		local sl = 1 + 0.015 * (lm - 50) ^ 2 / math.sqrt(20 + (lm - 50) ^ 2)
		local sc, sh = 1 + 0.045 * cp, 1 + 0.015 * cp * T
		local rt = -2 * math.sqrt(cp ^ 7 / (cp ^ 7 + 25 ^ 7)) * math.sin(math.rad(60 * math.exp(-((hm - 275) / 25) ^ 2)))
		local l, c, h = (L2 - L1) / sl, (c2 - c1) / sc, dH / sh
		return math.sqrt(l * l + c * c + h * h + rt * c * h)
	end

	it("the distance formula is CIEDE2000 (white to black is 100)", function()
		near(distance({ 1, 1, 1 }, { 0, 0, 0 }), 100, 0.05)
		near(distance({ 0.2, 0.4, 0.6 }, { 0.2, 0.4, 0.6 }), 0, 1e-9)
	end)

	it("the teal is no class colour: at least 15 apart (CIEDE2000) from each, as the theme shows them (#437)", function()
		local CLASSES = { Warrior = "C69B6D", Paladin = "F48CBA", Hunter = "AAD372", Rogue = "FFF468", Priest = "FFFFFF",
			Shaman = "0070DD", Mage = "3FC7EB", Warlock = "8788EE", Druid = "FF7C0A" }
		for id in pairs(Th().themes) do
			local teal = color(id, "control-active")
			for class, hex in pairs(CLASSES) do
				local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
				-- the game's colour, and on a light theme the darkened mark of the class too
				for _, shown in ipairs({ { r, g, b }, { Th().Readable(r, g, b, id, Th().MARK_CONTRAST) } }) do
					local d = distance(teal, shown)
					truthy(d >= 15, ("%s control-active vs %s = %.1f"):format(id, class, d))
				end
			end
		end
	end)

	it("the unchecked box's outline (text-3) stands out more than the outline of a field (#436)", function()
		for id in pairs(Th().themes) do
			for _, s in ipairs(ON) do
				truthy(contrast(color(id, "text-3"), color(id, s)) > contrast(color(id, "outline"), color(id, s)), id .. " on " .. s)
			end
		end
	end)

	it("a tooltip's texts read on its surface, the secondary line too (#391)", function()
		for id in pairs(Th().themes) do
			for _, ink in ipairs({ "text-1", "text-2" }) do
				local r = pair(id, ink, "surface-3")
				truthy(r >= 4.5, ("%s %s on surface-3 = %.2f"):format(id, ink, r))
			end
		end
	end)

	it("the on-screen notice is dark in every theme, its texts read and its orange stands out (ui-style §9.12)", function()
		for id in pairs(Th().themes) do
			for _, p in ipairs({ { "toast-text", "toast-surface" }, { "toast-accent", "toast-surface" },
				{ "toast-on-accent", "toast-accent" } }) do
				local r = pair(id, p[1], p[2])
				truthy(r >= 4.5, ("%s %s on %s = %.2f"):format(id, p[1], p[2], r))
			end
			local r, g, b = Th().Color("toast-surface", id)
			truthy(math.max(r, g, b) < 0.3, id .. ": a dark surface")
			r, g, b = Th().Color("toast-accent", id)
			truthy(r > 0.9 and g > 0.4 and g < 0.75 and b < 0.35, id .. ": orange")
		end
		local function worst(a, b)
			local w = math.huge
			for id in pairs(Th().themes) do w = math.min(w, pair(id, a, b)) end
			return w
		end
		near(worst("toast-text", "toast-surface"), 12.07, 0.01)
		near(worst("toast-accent", "toast-surface"), 6.09, 0.01)
		near(worst("toast-on-accent", "toast-accent"), 8.30, 0.01)
	end)

	it("the worst cases of the Accord theme are the ones the spec table says", function()
		local worst = math.huge
		for _, s in ipairs({ "bg", "surface-1", "surface-2", "surface-3", "raised" }) do
			worst = math.min(worst, pair("accord", "text-2", s))
		end
		near(worst, 6.88, 0.01)
		near(pair("accord", "on-accent", "accent"), 8.55, 0.01)
		near(pair("accord", "accent", "bg"), 9.34, 0.01)
		near(pair("accord", "err", "surface-1"), 7.02, 0.01)
	end)
end)

describe("colour vision (ui-style §10)", function()
	local function reset() Th().ApplyVision("normal") end

	it("three modes, normal the default, the ones the settings accept", function()
		deepEq(Th().VISIONS, { "normal", "rg", "by" })
		deepEq(C().VISIONS, Th().VISIONS)
		eq(Th().Vision(), "normal")
		falsy(Th().VisionOn())
		eq(C():Get("account.settings.vision"), "normal")
	end)

	it("every theme has both modes, and a mode replaces only the tokens that carry a meaning", function()
		local allowed = {}
		for _, t in ipairs(Th().VISION_TOKENS) do allowed[t] = true end
		for id in pairs(Th().themes) do
			for _, mode in ipairs({ "rg", "by" }) do
				local set = Th().vision[id][mode]
				truthy(set, id .. "/" .. mode)
				for token in pairs(set) do truthy(allowed[token], id .. "/" .. mode .. " " .. token) end
				for _, token in ipairs(Th().VISION_TOKENS) do truthy(set[token], id .. "/" .. mode .. " lacks " .. token) end
			end
		end
	end)

	it("normal is the theme exactly: every token, every theme", function()
		for id, t in pairs(Th().themes) do
			for _, token in ipairs(Th().TOKENS) do
				local c = colorM(id, token, "normal")
				for k = 1, 3 do eq(c[k], t[token][k], id .. " " .. token) end
			end
		end
	end)

	it("a mode changes the meaning tokens and nothing else", function()
		local allowed = {}
		for _, t in ipairs(Th().VISION_TOKENS) do allowed[t] = true end
		for id, t in pairs(Th().themes) do
			for _, token in ipairs(Th().TOKENS) do
				if not allowed[token] then deepEq(colorM(id, token, "rg"), { t[token][1], t[token][2], t[token][3], t[token][4] }) end
			end
			truthy(colorM(id, "ok", "rg")[3] > colorM(id, "ok", "rg")[2], id .. ": red-green success is blue")
		end
	end)

	it("applies live, without /reload: the regions repaint and VISION_CHANGED is told", function()
		local f = CreateFrame("Frame")
		local tex = f:CreateTexture()
		Th().Tint(tex, "ok")
		local told
		AzerothAccord.Bus:On("VISION_CHANGED", function(mode) told = mode end)
		local r0, g0, b0 = tex:GetVertexColor()
		truthy(Th().ApplyVision("rg"))
		eq(told, "rg")
		local r, g, b = tex:GetVertexColor()
		local want = Th().vision.nebula.rg.ok
		near(r, want[1], 1e-6); near(g, want[2], 1e-6); near(b, want[3], 1e-6)
		falsy(r == r0 and g == g0 and b == b0)
		falsy(Th().ApplyVision("nope"))
		reset()
		r = tex:GetVertexColor()
		near(r, r0, 1e-6)
	end)

	it("the setting is saved per account and applied by Config", function()
		local S = AzerothAccord.SettingsModel
		truthy(S.SetLook("vision", "by"))
		eq(C():Get("account.settings.vision"), "by")
		eq(Th().Vision(), "by")
		eq(S.GetLook("vision"), "by")
		falsy(S.SetLook("vision", "purple"))
		truthy(S.SetLook("vision", "normal"))
		eq(Th().Vision(), "normal")
	end)

	it("never colour alone, and in normal no cue at all (owner 2026-12-01)", function()
		reset()
		for _, token in ipairs({ "ok", "warn", "err", "quest-red", "prof-gray", "accent" }) do eq(Th().Cue(token), "") end
		eq(Th().WithCue("quest-green", "Level 12"), "Level 12")
		Th().ApplyVision("rg")
		truthy(Th().Cue("ok"):find("|T", 1, true), "a state has its icon")
		local _, pips = Th().Cue("quest-yellow"):gsub("|T", "")
		eq(pips, 5)
		_, pips = Th().Cue("prof-gray"):gsub("|T", "")
		eq(pips, 3)
		eq(Th().Cue("accent"), "")
		truthy(Th().WithCue("quest-green", "Level 12"):find("Level 12$"))
		reset()
	end)
end)

describe("registry", function()
	it("Tint, Fill and Text show the token and Apply recolours without /reload", function()
		local f = CreateFrame("Frame")
		local tex, solid = f:CreateTexture(), f:CreateTexture()
		local fs = f:CreateFontString()
		Th().Tint(tex, "accent"); Th().Fill(solid, "surface-1"); Th().Text(fs, "text-1")
		local r = tex:GetVertexColor()
		near(r, 0xFC / 255, 1e-6)
		truthy(Th().Apply("aurora"))
		eq(Th().Current(), "aurora")
		r = tex:GetVertexColor()
		near(r, 0, 1e-6)                        -- Aurora's accent #0054B6 has no red
		near(select(1, fs:GetTextColor()), 0x0B / 255, 1e-6)
		near(Mock.Look(solid).color[1], 1, 1e-6)   -- Aurora's surface-1 is white
		truthy(Th().Apply("accord"))
		near(tex:GetVertexColor(), 0xD9 / 255, 1e-6)
		near(Mock.Look(solid).color[1], 0x0A / 255, 1e-6)
	end)

	it("a theme change repaints every registered region of every kind", function()
		local f = CreateFrame("Frame")
		local regions = {}
		for i = 1, 5 do
			local tex = f:CreateTexture()
			Th().Tint(tex, "accent")
			local solid = f:CreateTexture()
			Th().Fill(solid, "bg")
			local fs = f:CreateFontString()
			Th().Text(fs, "text-1")
			regions[#regions + 1] = { tex = tex, solid = solid, fs = fs }
		end
		for _, id in ipairs({ "aurora", "accord", "nebula" }) do
			Th().Apply(id)
			for _, r in ipairs(regions) do
				near((r.tex:GetVertexColor()), (color(id, "accent")[1]), 1e-6, id)
				near(Mock.Look(r.solid).color[1], color(id, "bg")[1], 1e-6, id)
				near((r.fs:GetTextColor()), color(id, "text-1")[1], 1e-6, id)
			end
		end
	end)

	it("an unknown theme changes nothing", function()
		falsy(Th().Apply("nope"))
		eq(Th().Current(), "nebula")
	end)

	it("registering a region again replaces its token", function()
		local tex = CreateFrame("Frame"):CreateTexture()
		Th().Tint(tex, "ok"); Th().Tint(tex, "err")
		local r, g = tex:GetVertexColor()
		near(r, 1, 1e-6); near(g, 0x63 / 255, 1e-6)
	end)

	it("Call runs now and on every Apply", function()
		local seen = {}
		Th().Call({}, function(_, id) seen[#seen + 1] = id end)
		Th().Apply("accord")
		deepEq(seen, { "nebula", "accord" })
	end)

	it("announces THEME_CHANGED on the bus", function()
		local got
		AzerothAccord.Bus:On("THEME_CHANGED", function(id) got = id end)
		Th().Apply("aurora")
		eq(got, "aurora")
	end)

	it("a region that fails to repaint does not stop the others", function()
		local good = CreateFrame("Frame"):CreateTexture()
		local armed = false
		Th().Tint({ SetVertexColor = function() if armed then error("boom") end end }, "ok")
		armed = true
		Th().Tint(good, "accent")
		truthy(Th().Apply("aurora"))
		near((good:GetVertexColor()), 0, 1e-6)
	end)

	it("the registry holds its regions weakly", function()
		collectgarbage(); collectgarbage()
		local n0 = Th().Count()
		do
			local stub = { SetVertexColor = function() end }
			Th().Tint(stub, "ok")
			eq(Th().Count(), n0 + 1)
		end
		collectgarbage(); collectgarbage()
		eq(Th().Count(), n0)
	end)
end)

describe("saved look", function()
	it("the look is saved per account, with its defaults", function()
		local s = AzerothAccordDB.settings
		eq(s.theme, "nebula"); eq(s.effects, true); eq(s.animations, true); eq(s.font, "addon")
		eq(Th().Current(), "nebula")
		truthy(Th().EffectsOn()); truthy(Th().AnimationsOn())
		deepEq(AzerothAccordCharDB.ui.columns, {}, "nothing of the look is saved per character")
		isNil(AzerothAccordCharDB.theme)
	end)

	it("Theme.Set saves, applies and survives /reload", function()
		truthy(Th().Set("accord"))
		eq(Th().Current(), "accord")
		eq(C():Get("account.settings.theme"), "accord")
		Mock.Reload()
		eq(Th().Current(), "accord")
		eq(AzerothAccord.Theme.Current(), "accord")
	end)

	it("a theme chosen through Config is applied at once", function()
		truthy(C():Set("account.settings.theme", "aurora"))
		eq(Th().Current(), "aurora")
		truthy(C():Set("account.settings.theme", "nebula"))
		eq(Th().Current(), "nebula")
	end)

	it("an unknown theme is refused and the setting keeps its value", function()
		local ok, err = Th().Set("nope")
		falsy(ok); eq(err, "bad value")
		local ok2, err2 = C():Set("account.settings.theme", "nope")
		falsy(ok2); contains(err2, "not an allowed value")
		local ok3 = C():Set("account.settings.theme", "drago")
		falsy(ok3)
		eq(C():Get("account.settings.theme"), "nebula")
	end)

	it("a damaged saved theme falls back to Nebula and the other values to their defaults", function()
		AzerothAccordDB.settings.theme = "mauve"
		AzerothAccordDB.settings.effects = "yes"
		AzerothAccordDB.settings.font = 3
		Mock.Reload()
		eq(Th().Current(), "nebula")
		eq(AzerothAccordDB.settings.effects, true)
		eq(AzerothAccordDB.settings.font, "addon")
		contains(table.concat(C().issues, "\n"), "account.settings.theme")
	end)

	it("the saved data of a newer addon is not rewritten: the theme is not saved, but it still applies", function()
		T.boot(function() AzerothAccordDB = { schemaVersion = 9, settings = { theme = "accord" } } end)
		eq(Th().Current(), "accord", "the read-only copy is read")
		local ok, why = Th().Set("aurora")
		falsy(ok); eq(why, "read-only")
		eq(AzerothAccordDB.settings.theme, "accord")
	end)

	it("the preferences answer their defaults before the saved data is loaded", function()
		local saved = C().db
		C().db = {}
		truthy(Th().EffectsOn()); truthy(Th().AnimationsOn())
		C().db = saved
	end)

	it("/accord debug has a Theme section with the look and the client's answers", function()
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		local text = output()
		contains(text, "Theme")
		contains(text, "Look: theme nebula, effects on, animations on, font source addon")
		contains(text, "Client: 9-slice yes")
		contains(text, "textures the client refused: 0")
	end)
end)

describe("fonts", function()
	it("the font objects are built at login and use the files of the addon", function()
		eq(Th().fontStatus.Body, "addon")
		eq(Th().Font("Body"):GetFont(), AzerothAccord.Assets.fonts.text.path)
	end)

	it("every font object is named AzerothAccordFont<Id> and uses the files of the addon", function()
		eq(Th().SetupFonts("addon"), 0)
		for id, spec in pairs(Th().fontSpecs) do
			eq(Th().FontName(id), "AzerothAccordFont" .. id)
			notNil(_G["AzerothAccordFont" .. id], id)
			local path = Th().Font(id):GetFont()
			contains(path, "Media\\Fonts\\")
			eq(Th().fontStatus[id], "addon")
			truthy(spec[2] >= 10)
		end
		falsy(_G.FDCPFontBody)
	end)

	it("falls back to the game font when a file does not load", function()
		Mock.missingFonts[AzerothAccord.Assets.fonts.display.path] = true
		local n = Th().SetupFonts("addon")
		truthy(n >= 1)
		eq(Th().fontStatus.Display, "game")
		eq(Th().fontStatus.Body, "addon")
		local path = Th().Font("Display"):GetFont()
		falsy(path:find("Media", 1, true))
	end)

	it("the game fonts can be chosen on purpose", function()
		local n = 0
		for _ in pairs(Th().fontSpecs) do n = n + 1 end
		eq(n, 16)
		eq(Th().SetupFonts("game"), n)
		for id in pairs(Th().fontSpecs) do eq(Th().fontStatus[id], "game") end
	end)

	it("the saved setting decides the source", function()
		truthy(C():Set("account.settings.font", "game"))
		eq(Th().fontStatus.Body, "game")
		truthy(C():Set("account.settings.font", "addon"))
		eq(Th().fontStatus.Body, "addon")
		local ok, err = C():Set("account.settings.font", "serif")
		falsy(ok); contains(err, "not an allowed value")
	end)

	it("the M3 type roles have the sizes of ui-style §9.4 and the old font ids stay (M12.6)", function()
		local sizes = { ["headline-small"] = 22, ["title-large"] = 18, ["title-medium"] = 16, ["title-small"] = 14,
			["body-large"] = 14, ["body-medium"] = 13, ["body-small"] = 11, ["label-large"] = 13, ["label-medium"] = 11,
			["label-small"] = 10 }
		local n = 0
		for role, id in pairs(Th().TYPE_ROLES) do
			n = n + 1
			notNil(sizes[role], role)
			eq(Th().fontSpecs[id][2], sizes[role], role)
			eq(Th().Font(role), Th().Font(id), role)
		end
		eq(n, 10)
		for _, id in ipairs({ "Display", "DisplaySmall", "H1", "H2", "Body", "BodyMedium", "Small", "Eyebrow", "Th", "Tab",
			"Button", "Mono", "MonoMedium", "MonoSmall" }) do notNil(Th().fontSpecs[id], id) end
		eq(Th().fontSpecs.Tab[2], 14); eq(Th().fontSpecs.MonoSmall[2], 10)
		local fs = Th().NewText(CreateFrame("Frame"), "title-large", "text-1")
		eq(fs:GetFontObject(), Th().Font("TitleLarge"))
		eq(Th().FontId("Body"), "Body")
	end)

	it("a text made by the theme takes its font object and registers its colour", function()
		local fs = Th().NewText(CreateFrame("Frame"), "H1", "accent-text")
		eq(fs:GetFontObject(), Th().Font("H1"))
		Th().Apply("accord")
		near((fs:GetTextColor()), 0xD9 / 255, 1e-6)
	end)

	it("a text made before the fonts were built still gets a font (the client refuses SetText without one)", function()
		local saved = Th().fontObjects
		Th().fontObjects = {}
		local fs = Th().NewText(CreateFrame("Frame"), "Body")
		notNil(fs:GetFontObject())
		eq(fs:GetFontObject(), Th().fontObjects.Body)
		eq(Th().fontStatus.Body, "addon")
		Th().fontObjects = saved
	end)
end)

describe("pixels and shapes", function()
	it("Px gives one physical pixel in UI units", function()
		eq(select(2, GetPhysicalScreenSize()), 1080)
		UIParent:SetScale(0.5)
		near(Th().Px(1), (768 / 1080) / 0.5, 1e-9)
		near(Th().Px(2), 2 * (768 / 1080) / 0.5, 1e-9)
		UIParent:SetScale(1)
		GetPhysicalScreenSize = function() return 1366, 768 end
		near(Th().Px(3), 3, 1e-9)
	end)

	it("Px falls back to the UI scale when the screen size is unknown", function()
		GetPhysicalScreenSize = nil
		UIParent:SetScale(1)
		near(Th().Px(1), 1, 1e-9)
	end)

	it("a 9-slice texture has the margin of its radius, no snapping and its token", function()
		local f = CreateFrame("Frame")
		local tex = Th().Slice(f, "rr_fill_12", "surface-1")
		deepEq({ tex:GetTextureSliceMargins() }, { 12, 12, 12, 12 })
		eq(tex:GetTexture(), AzerothAccord.Assets.textures.rr_fill_12.path)
		eq(Mock.Look(tex).snapToPixelGrid, false)
		eq(Mock.Look(tex).texelSnappingBias, 0)
		near((tex:GetVertexColor()), 0x11 / 255, 1e-6)
	end)

	it("every sliced texture of the table gets the margin of the table", function()
		local f = CreateFrame("Frame")
		for key, a in pairs(AzerothAccord.Assets.textures) do
			if a.slice then
				local tex = Th().Slice(f, key)
				deepEq({ tex:GetTextureSliceMargins() }, { a.slice, a.slice, a.slice, a.slice }, key)
			end
		end
	end)

	it("Panel builds fill, ring and optionally a shadow behind a frame", function()
		local f = CreateFrame("Frame")
		local p = Th().Panel(f, { radius = 18, shadow = true })
		truthy(p.fill and p.ring and p.shadow)
		eq(p.fill._asset, "rr_fill_18")
		eq(p.ring._asset, "rr_ring_18")
		falsy(Th().Panel(CreateFrame("Frame"), { radius = 8 }).shadow)
	end)

	it("the M3 shape scale picks its slice by name or radius (M12.6)", function()
		eq(Th().ShapeSlice("extra-small"), "rr_fill_4")
		eq(Th().ShapeSlice("small", "ring"), "rr_ring_8")
		eq(Th().ShapeSlice("medium"), "rr_fill_12")
		eq(Th().ShapeSlice("large"), "rr_fill_16")
		eq(Th().ShapeSlice("extra-large", "ring"), "rr_ring_28")
		eq(Th().ShapeSlice(18), "rr_fill_18")
		eq(Th().ShapeSlice("full"), "pill")
		falsy(Th().ShapeSlice("full", "ring"))
		falsy(Th().ShapeSlice("none")); falsy(Th().ShapeSlice("huge")); falsy(Th().ShapeSlice(5))
		for name in pairs(Th().SHAPES) do
			local key = Th().ShapeSlice(name)
			if key then notNil(AzerothAccord.Assets.textures[key], name) end
			key = Th().ShapeSlice(name, "ring")
			if key then notNil(AzerothAccord.Assets.textures[key], name .. " ring") end
		end
		local p = Th().Panel(CreateFrame("Frame"), { radius = "extra-large" })
		eq(p.fill._asset, "rr_fill_28"); eq(p.ring._asset, "rr_ring_28")
		eq(Th().Panel(CreateFrame("Frame"), { radius = 4 }).fill._asset, "rr_fill_4")
		deepEq({ Th().Slice(CreateFrame("Frame"), "rr_fill_16"):GetTextureSliceMargins() }, { 16, 16, 16, 16 })
	end)

	it("the probes answer without an error", function()
		local p = Th().Probes()
		eq(type(p.pixel), "number")
		truthy(p.slicing)
		eq(p.texturesRefused, 0)
		Mock.missingTextures[AzerothAccord.Assets.textures.glow_s.path] = true
		eq(Th().Probes().texturesRefused, 1)
		Mock.missingTextures[AzerothAccord.Assets.logos.logo_64.path] = true
		eq(Th().Probes().texturesRefused, 2)
	end)
end)

describe("assets table", function()
	local PREFIX = "^Interface\\AddOns\\AzerothAccord\\Media\\"

	local function pow2(n)
		local p = 1
		while p < n do p = p * 2 end
		return p == n
	end

	it("lists every texture and logo with a power-of-two size, under the addon's Media folder", function()
		local A = AzerothAccord.Assets
		for _, group in ipairs({ A.textures, A.logos }) do
			for key, t in pairs(group) do
				truthy(t.path:find(PREFIX), key .. " " .. tostring(t.path))
				truthy(t.path:find("%.tga$"), key)
				truthy(pow2(t.w) and pow2(t.h), key .. " is not a power of two")
				if t.slice then truthy(t.slice * 2 <= math.min(t.w, t.h), key .. " slice margins overlap") end
			end
		end
	end)

	it("lists every font file under Media/Fonts, each with a game font to fall back to", function()
		for key, f in pairs(AzerothAccord.Assets.fonts) do
			truthy(f.path:find(PREFIX .. "Fonts\\"), key)
			truthy(f.path:find("%.ttf$"), key)
			truthy(f.fallback == "FRIZQT" or f.fallback == "STANDARD", key)
		end
	end)

	it("has the twenty-eight textures, seven logos, seventeen emblem parts, six banners and eleven fonts of Media/, each file once", function()
		local A = AzerothAccord.Assets
		local n = 0
		for _ in pairs(A.textures) do n = n + 1 end
		eq(n, 28)   -- 13 of M6.9, the shape slices 4, 16 and 28 of M12.6, the 20 and the 2 pt rings of M12.7; the pill's
		            -- fill, gloss and rim; the two rings of the circle (#440)
		n = 0
		for _ in pairs(A.logos) do n = n + 1 end
		eq(n, 7)   -- the addon's two and its circle for the news window (#753), the NEBULA two and the Guild Finder artwork's two (#529)
		n = 0
		for _ in pairs(A.emblems) do n = n + 1 end
		eq(n, 17)   -- the guild emblem's field, borders and symbols (M20), its gloss and its frame
		n = 0
		for _ in pairs(A.banners) do n = n + 1 end
		eq(n, 6)   -- the drawn banners of the guild page
		eq(#A.AllPaths(), 28 + 7 + 17 + 6 + 11)   -- the fonts: the nine of before, NotoSansTC (M34.2) and NotoSansJP (M34.7)
		eq(#A.TexturePaths(), 28 + 7 + 17 + 6)
		local seen = {}
		for _, p in ipairs(A.AllPaths()) do falsy(seen[p], "duplicate " .. p); seen[p] = true end
		truthy(seen["Interface\\AddOns\\AzerothAccord\\Media\\logo_64.tga"])
		truthy(seen["Interface\\AddOns\\AzerothAccord\\Media\\nebula_light_256.tga"])
	end)

	it("the logo of the window is the one of the table (UI/Skin.lua is gone, M6.14)", function()
		eq(AzerothAccord.Assets.logos.logo_64.w, 64)
		isNil(AzerothAccord.Skin)
	end)

	it("the NEBULA logo that goes with a surface: the dark one on the dark themes", function()
		local A = AzerothAccord.Assets
		eq(A.NebulaLogo(true), A.logos.nebula_dark)
		eq(A.NebulaLogo(false), A.logos.nebula_light)
		eq(A.NebulaLogo(Th().IsDark()), A.logos.nebula_dark)
		Th().Apply("aurora")
		eq(A.NebulaLogo(Th().IsDark()), A.logos.nebula_light)
	end)

	it("icon coordinates follow the atlas: 21 cells of 48 in a row of 1024, 21 rows in 1024", function()
		local A = AzerothAccord.Assets
		truthy(A.textures.icons.path:find("symbols.tga", 1, true))
		eq(A.textures.icons.w, 1024); eq(A.textures.icons.h, 1024); eq(A.textures.icons.cell, 48)
		local sx, sy = 48 / 1024, 48 / 1024
		deepEq({ A.IconCoords("chevron") }, { 0, sx, 0, sy })
		local l, r, t, b = A.IconCoords("check")
		near(l, sx, 1e-9); near(r, 2 * sx, 1e-9); near(t, 0, 1e-9); near(b, sy, 1e-9)
		-- the 22nd glyph starts the second row
		l, r, t = A.IconCoords(A.glyphs[22])
		near(l, 0, 1e-9); near(t, sy, 1e-9)
		isNil(A.IconCoords("nothing"))
		isNil(A.IconCoords("nothing", true))
		isNil(A.IconCoords(nil))
	end)

	it("holds 159 outlined and 94 filled distinct glyphs that fit the atlas, filled after outlined", function()
		local A = AzerothAccord.Assets
		eq(#A.glyphs, 159); eq(#A.filledGlyphs, 94)   -- ... the Security lights (M21.5), the Timeline's swap_vert and
		                                              -- edit_note (#376), the tracker's lock_open (#419), the new sync
		                                              -- engine's difference and key (M30.4), the Roster's sports_esports and mouse (#748), the guild events (M32.8-M32.12a: fact_check, swap_horiz, event_repeat, bookmark, chevron_left, view_kanban, and the Roster's power_settings_new, #882), the talents' bow and wand_stars (M40.1)
		local outlined = {}
		for _, g in ipairs(A.glyphs) do falsy(outlined[g], "duplicate " .. g); outlined[g] = true end
		local seen = {}
		for _, g in ipairs(A.filledGlyphs) do
			falsy(seen[g], "duplicate " .. g); seen[g] = true
			truthy(outlined[g], g .. " has an outlined cell too")
		end
		local per = math.floor(A.textures.icons.w / A.textures.icons.cell)
		eq(per, 21)
		truthy(#A.glyphs + #A.filledGlyphs <= per * math.floor(A.textures.icons.h / A.textures.icons.cell))
		-- every icon has its own cell
		local cells, n = {}, 0
		local function cell(name, filled)
			local l, _, t = A.IconCoords(name, filled)
			notNil(l, name)
			local key = l .. ":" .. t
			falsy(cells[key], name .. " shares a cell")
			cells[key] = true
			n = n + 1
		end
		for _, g in ipairs(A.glyphs) do cell(g) end
		for _, g in ipairs(A.filledGlyphs) do cell(g, true) end
		eq(n, 253)
		local l, _, t = A.IconCoords("home", true)   -- the first filled one: cell 160
		near(l, 12 * 48 / 1024, 1e-9); near(t, 7 * 48 / 1024, 1e-9)
	end)

	it("every name the code used before keeps working and points at a glyph of the atlas", function()
		local A = AzerothAccord.Assets
		local old = { "chevron", "check", "cross", "dashed", "skull", "shield", "heal", "sword", "star", "gear", "arrow_up",
			"arrow_down", "lock", "eye", "dot", "plus", "info", "warn", "search", "filter", "copy", "trash", "edit",
			"calendar", "clock", "user", "users", "crown", "coin", "refresh", "download", "upload", "bell", "flag", "minus",
			"gem", "bag", "book", "link", "arrow_left", "heart", "hammer", "columns" }
		local n = 0
		for _ in pairs(A.iconNames) do n = n + 1 end
		eq(n, #old + 5)   -- and the three roles, the bow and the wand (M40.1)
		for _, name in ipairs(old) do
			notNil(A.iconNames[name], name)
			notNil(A.IconCoords(name), name)
			deepEq({ A.IconCoords(name) }, { A.IconCoords(A.iconNames[name]) }, name)
		end
	end)

	it("has the destinations of the navigation rail outlined and filled; an icon without a filled cell stays outlined", function()
		local A = AzerothAccord.Assets
		for _, n in ipairs({ "home", "groups", "dragon", "group", "construction", "account_balance", "celebration",
				"shield_person", "settings" }) do
			local l, _, t = A.IconCoords(n)
			local fl, _, ft = A.IconCoords(n, true)
			notNil(l, n); notNil(fl, n)
			truthy(l ~= fl or t ~= ft, n .. " has a filled variant")
		end
		for _, n in ipairs({ "bell", "users", "hammer", "heart", "coin", "sword", "flag", "calendar", "clock", "skull", "book",
				"gem", "crown", "gear", "star" }) do
			local l, _, t = A.IconCoords(n)
			local fl, _, ft = A.IconCoords(n, true)
			truthy(l ~= fl or t ~= ft, "the view tab icon " .. n .. " has a filled variant")
		end
		deepEq({ A.IconCoords("cross", true) }, { A.IconCoords("cross") })
	end)

	it("gives the buttons of an action one icon, from the atlas (usability pass, 2026-11-30)", function()
		local A, L = AzerothAccord.Assets, LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
		local seen = {}
		for _, entry in ipairs(A.ACTIONS) do
			notNil(A.IconCoords(entry[1]), entry[1])
			for key in entry[2]:gmatch("[A-Z0-9_]+") do
				falsy(seen[key], key .. " has two icons")
				seen[key] = true
				truthy(L[key] ~= nil and L[key] ~= key, key .. " is a text of the addon")
				eq(A.ActionIcon(key), entry[1], key)
			end
		end
		eq(A.ActionIcon("NEW_WHISPER"), "chat")
		isNil(A.ActionIcon("COPY_CLOSE"))
		local b = AzerothAccord.Widgets.Button(CreateFrame("Frame"), { text = "A rather long label", width = 40, icon = "chat" })
		truthy(b:GetWidth() > 40, "a button with an icon is never narrower than its content")
		local plain = AzerothAccord.Widgets.Button(CreateFrame("Frame"), { text = "A rather long label", width = 40 })
		truthy(plain:GetWidth() > 40, "a fixed width is a minimum without an icon too (review UI-11)")
		truthy(b:GetWidth() > plain:GetWidth(), "the icon takes its own room")
	end)

	it("has the three roles, always the filled cell: tank, damage and healer", function()
		local A = AzerothAccord.Assets
		for name, glyph in pairs({ role_tank = "shield", role_damage = "swords", role_healer = "medical_services" }) do
			eq(A.iconNames[name], glyph, name)
			local l, _, t = A.IconCoords(name)
			local fl, _, ft = A.IconCoords(name, true)
			local ol, _, ot = A.IconCoords(glyph)   -- the glyph's own name still answers the outlined cell
			notNil(l, name); notNil(fl, name)
			eq(l, fl, name); eq(t, ft, name)
			truthy(l ~= ol or t ~= ot, name .. " has a filled variant")
		end
	end)

	it("writes an icon inside a text with the pixels of its cell, 14 high unless told", function()
		local A = AzerothAccord.Assets
		eq(A.IconText("check"), "|T" .. A.textures.icons.path .. ":14:14:0:0:1024:1024:48:96:0:48|t")
		contains(A.IconText("home", 20), ":20:20:0:0:1024:1024:")
		eq(A.IconText("nothing"), "")
	end)
end)

describe("text colours", function()
	it("a game colour survives Apply and a token replaces it", function()
		local fs = CreateFrame("Frame"):CreateFontString()
		Th().Text(fs, "text-1")
		Th().TextRGB(fs, 0.2, 0.4, 0.6)
		Th().Apply("accord")
		local r, g, b = fs:GetTextColor()
		near(r, 0.2, 1e-6); near(g, 0.4, 1e-6); near(b, 0.6, 1e-6)
		Th().Apply("aurora")
		Th().Text(fs, "text-3")
		Th().Apply("nebula")
		near((fs:GetTextColor()), 0x9A / 255, 1e-6)    -- the token won: one colour per text
	end)

	it("an item quality is the game's colour on the dark themes and a readable shade on the light one", function()
		-- poor, common, uncommon, rare, epic, legendary, artifact, heirloom, and the yellow of a quest item
		local qualities = { { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 },
			{ 1, 0.5, 0 }, { 0.9, 0.8, 0.5 }, { 0, 0.8, 1 }, { 1, 1, 0 } }
		for _, q in ipairs(qualities) do
			for _, id in ipairs({ "nebula", "accord" }) do
				deepEq({ Th().Readable(q[1], q[2], q[3], id) }, q, id)
			end
			local shade = { Th().Readable(q[1], q[2], q[3], "aurora") }
			for _, surface in ipairs({ "bg", "surface-1", "surface-2", "surface-3", "secondary-container" }) do
				truthy(contrast(shade, color("aurora", surface)) >= 4.5, q[1] .. "," .. q[2] .. "," .. q[3] .. " on " .. surface)
			end
		end
		deepEq({ Th().Readable(1, 1, 1, "aurora") }, { (unpack or table.unpack)(color("aurora", "text-1"), 1, 3) })
		local r, g, b = Th().Readable(0.12, 1, 0, "aurora")
		truthy(g > r and g > b, "the hue stays: an uncommon item is still green")
		local fs = CreateFrame("Frame"):CreateFontString()
		Th().TextRGB(fs, 1, 1, 1)
		Th().Apply("aurora")
		near((fs:GetTextColor()), 0x0B / 255, 1e-6)
		Th().Apply("nebula")
		near((fs:GetTextColor()), 1, 1e-6)
	end)

	it("a mark of a very light class is darkened on the light theme until it can be seen", function()
		for _, class in ipairs({ { 1, 1, 1 }, { 1, 0.96, 0.41 }, { 0.67, 0.83, 0.45 }, { 0.25, 0.78, 0.92 } }) do
			local shade = { Th().Readable(class[1], class[2], class[3], "aurora", Th().MARK_CONTRAST) }
			for _, surface in ipairs({ "bg", "surface-1", "surface-2", "surface-3", "secondary-container" }) do
				truthy(contrast(shade, color("aurora", surface)) >= 3, class[1] .. "," .. class[2] .. " on " .. surface)
			end
		end
		local m = AzerothAccord.Widgets.ClassMark(CreateFrame("Frame"))
		AzerothAccord.Widgets.PaintClassMark(m, 1, 1, 1)
		near((m:GetVertexColor()), 1, 1e-6)
		Th().Apply("aurora")
		truthy((m:GetVertexColor()) < 0.7, "the priest's square is grey on white")
		near((m.glow:GetVertexColor()), (m:GetVertexColor()), 1e-6)
		Th().Apply("accord")
		near((m:GetVertexColor()), 1, 1e-6)
	end)

	it("an inline icon takes the colour of the text, filled or outlined", function()
		local A = AzerothAccord.Assets
		Th().Apply("aurora")
		contains(A.SurfaceIconText("book", 14), ":11:27:43|t")
		contains(A.SurfaceIconText("book", 14, true), ":11:27:43|t")
		ne(A.SurfaceIconText("book", 14), A.SurfaceIconText("book", 14, true))
	end)

	it("a class name is class-coloured on the dark themes and text-1 on the light one", function()
		local fs = CreateFrame("Frame"):CreateFontString()
		Th().ClassText(fs, 0.78, 0.61, 0.43)
		near((fs:GetTextColor()), 0.78, 1e-6)
		Th().Apply("aurora")
		near((fs:GetTextColor()), 0x0B / 255, 1e-6)
		Th().Apply("accord")
		near((fs:GetTextColor()), 0.78, 1e-6)
	end)
end)

describe("glows and effects", function()
	local function glowOf() return Th().Glow(CreateFrame("Frame"), "glow_s", "neon", { alpha = 0.5 }) end

	it("a glow adds to the picture on the dark themes and blends on the light one", function()
		local g = glowOf()
		eq(g._additive, true)
		Th().Apply("aurora")
		eq(g._additive, false)
		Th().Apply("accord")
		eq(g._additive, true)
		Th().Apply("nebula")
		eq(g._additive, true)
	end)

	it("the Neon effects preference hides glows and shadows at once and brings them back", function()
		local f = CreateFrame("Frame")
		local g = Th().Glow(f, "glow_s", "neon")
		local p = Th().Panel(f, { radius = 12, shadow = true })
		truthy(Th().EffectsOn())
		truthy(g:IsShown() and p.shadow:IsShown())
		truthy(C():Set("account.settings.effects", false))
		falsy(Th().EffectsOn())
		falsy(g:IsShown()); falsy(p.shadow:IsShown())
		C():Set("account.settings.effects", true)
		truthy(g:IsShown() and p.shadow:IsShown())
	end)

	it("a glow shown on purpose still obeys the preference", function()
		local g = glowOf()
		Th().GlowShow(g, false)
		falsy(g:IsShown())
		Th().GlowShow(g, true)
		truthy(g:IsShown())
		C():Set("account.settings.effects", false)
		falsy(g:IsShown())
		Th().GlowShow(g, true)
		falsy(g:IsShown())
	end)

	it("the title glow is a coloured font shadow, only with effects on and a dark theme", function()
		local fs = CreateFrame("Frame"):CreateFontString()
		Th().TextGlow(fs, "accent")
		eq(fs._glowing, true)
		Th().Apply("aurora")
		eq(fs._glowing, false)
		Th().Apply("accord")
		eq(fs._glowing, true)
		C():Set("account.settings.effects", false)
		eq(fs._glowing, false)
	end)

	it("the dark themes put a light line along the top of a panel", function()
		local p = Th().Panel(CreateFrame("Frame"), { radius = 18, highlight = true })
		truthy(p.highlight)
		falsy(Th().Panel(CreateFrame("Frame"), { radius = 18 }).highlight)
	end)

	it("the effects setting is read again after /reload", function()
		C():Set("account.settings.effects", false)
		Mock.Reload()
		falsy(Th().EffectsOn())
		local g = Th().Glow(CreateFrame("Frame"), "glow_s", "neon")
		falsy(g:IsShown())
	end)
end)

describe("motion", function()
	it("the durations of the spec", function()
		eq(M().FAST, 0.12); eq(M().BASE, 0.2); eq(M().SLOW, 0.32)
		eq(M().PRESS, 0.97)
		eq(M().SMOOTHING, "OUT")
	end)

	it("Fade plays an alpha animation with the OUT curve and sets the end state when it finishes", function()
		local f = CreateFrame("Frame")
		f:SetAlpha(0.2)
		truthy(M().Fade(f, 1, M().BASE))
		local g = groupOf(f)
		truthy(g:IsPlaying())
		local a = first(g)
		eq(a:GetObjectType(), "Alpha")
		W.lasts(a, 0.2); eq(Mock.Look(a).smoothing, "OUT")
		eq(Mock.Look(a).fromAlpha, 0.2); eq(Mock.Look(a).toAlpha, 1)
		Mock.FinishAnimations()
		eq(f:GetAlpha(), 1)
	end)

	it("one group is reused for every fade of a region", function()
		local f = CreateFrame("Frame")
		M().Fade(f, 1, 0.2); M().Fade(f, 0, 0.2); M().Fade(f, 1, 0.2)
		eq(#W.groups(f), 1)
	end)

	it("with Animations off every call ends at once and nothing is played", function()
		truthy(C():Set("account.settings.animations", false))
		falsy(M().On())
		local ran = false
		local f = CreateFrame("Frame")
		falsy(M().Fade(f, 0.5, 0.2, function() ran = true end))
		eq(f:GetAlpha(), 0.5); truthy(ran)
		eq(#W.groups(f), 0)

		local shown = CreateFrame("Frame")
		shown:Hide()
		falsy(M().FadeIn(shown, 0.2))
		truthy(shown:IsShown()); eq(shown:GetAlpha(), 1)
		falsy(M().FadeOut(shown, 0.2))
		falsy(shown:IsShown())

		local panel = CreateFrame("Frame")
		panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		falsy(M().Rise(panel, 16, M().SLOW))
		local _, _, _, _, y = panel:GetPoint(1)
		eq(y, 0); truthy(panel:IsShown())

		local t = CreateFrame("Frame"):CreateTexture()
		falsy(M().Rotate(t, 1.5, 0.32))
		eq(#W.groups(t), 0, "no group made for a turn that is immediate")

		local at
		falsy(M().Slide(CreateFrame("Frame"), 18, 0, M().BASE, function(dx) at = dx end))
		eq(at, 18)

		local pulse = CreateFrame("Frame")
		local p = M().Pulse(pulse, 0.3, 1, 0.9)
		p.Start()
		falsy(groupOf(pulse):IsPlaying())
		near(pulse:GetAlpha(), 0.65, 1e-9)

		local b = CreateFrame("Button")
		M().Press(b)
		Mock.RunScript(b, "OnMouseDown")
		eq(#W.groups(b), 2)
		for _, g in ipairs(W.groups(b)) do falsy(g:IsPlaying()) end

		for _, g in ipairs(W.every()) do falsy(g:IsPlaying(), "no animation group is playing") end

		C():Set("account.settings.animations", true)
		truthy(M().On())
	end)

	it("the animations preference is read again after /reload", function()
		C():Set("account.settings.animations", false)
		Mock.Reload()
		falsy(M().On())
	end)

	it("FadeIn shows a hidden region from 0 and FadeOut hides it at the end", function()
		local f = CreateFrame("Frame")
		f:Hide()
		M().FadeIn(f, 0.2)
		truthy(f:IsShown()); eq(f:GetAlpha(), 0)
		Mock.FinishAnimations()
		eq(f:GetAlpha(), 1)
		M().FadeOut(f, 0.2)
		Mock.FinishAnimations()
		falsy(f:IsShown()); eq(f:GetAlpha(), 1)
	end)

	it("Rise moves a panel up while it fades in and puts it back at its anchor", function()
		local f = CreateFrame("Frame")
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		truthy(M().Rise(f, 16, M().SLOW))
		local _, _, _, x, y = f:GetPoint(1)
		eq(y, -16)
		local g = groupOf(f)
		eq(Mock.Look(W.anims(g)[2]).offset[1], 0)
		W.lasts(W.anims(g)[1], 0.32)
		Mock.FinishAnimations()
		_, _, _, x, y = f:GetPoint(1)
		eq(y, 0); eq(f:GetAlpha(), 1)
	end)

	it("a turn ends at its angle", function()
		local t = CreateFrame("Frame"):CreateTexture()
		M().Rotate(t, 0, 0)
		truthy(M().Rotate(t, math.pi / 2, M().SLOW))
		eq(first(groupOf(t)):GetObjectType(), "Rotation")
		Mock.FinishAnimations()
		eq(Mock.Look(t).rotation, math.pi / 2)
		falsy(M().Rotate(t, math.pi / 2, M().SLOW))   -- already there
	end)

	it("Slide places the region at the end of the movement", function()
		local f = CreateFrame("Frame")
		local at
		truthy(M().Slide(f, 18, 0, M().BASE, function(dx) at = dx end))
		eq(at, nil)
		Mock.FinishAnimations()
		eq(at, 18)
	end)

	it("a pulse repeats while shown and rests at the middle with animations off", function()
		local f = CreateFrame("Frame")
		local p = M().Pulse(f, 0.3, 1, 0.9)
		p.Start()
		eq(Mock.Look(groupOf(f)).looping, "BOUNCE"); truthy(groupOf(f):IsPlaying())
		C():Set("account.settings.animations", false)
		p.Start()
		falsy(groupOf(f):IsPlaying())
		near(f:GetAlpha(), 0.65, 1e-9)
	end)

	it("a press shrinks the button to 0.97 in 120 ms and releases it in 120 ms", function()
		local b = CreateFrame("Button")
		M().Press(b)
		Mock.RunScript(b, "OnMouseDown")
		local down, up = W.groups(b)[1], W.groups(b)[2]
		truthy(down:IsPlaying())
		local s = first(down)
		eq(s:GetObjectType(), "Scale"); W.lasts(s, 0.12); eq(Mock.Look(s).smoothing, "OUT")
		eq(Mock.Look(s).scaleTo[1], 0.97)
		Mock.RunScript(b, "OnMouseUp")
		falsy(down:IsPlaying()); truthy(up:IsPlaying())
		eq(Mock.Look(first(up)).scaleTo[1], 1)
	end)
end)

describe("button state textures of the mock", function()
	it("a button keeps the texture it was given and answers an empty one when it has none", function()
		local b = CreateFrame("Button")
		local fresh = b:GetPushedTexture()
		notNil(fresh)
		b:SetNormalTexture("Interface\\x")
		eq(b:GetNormalTexture():GetTexture(), "Interface\\x")
		b:SetHighlightTexture("Interface\\y")
		eq(b:GetHighlightTexture():GetTexture(), "Interface\\y")
	end)
end)

describe("flat outlines (#436)", function()
	local function pixels(outline, n, what)
		local want = n * Th().PixelSize(outline.box)
		near(outline.top:GetHeight(), want, 1e-9, what .. " top"); near(outline.bottom:GetHeight(), want, 1e-9, what .. " bottom")
		near(outline.left:GetWidth(), want, 1e-9, what .. " left"); near(outline.right:GetWidth(), want, 1e-9, what .. " right")
	end

	it("four solid edges, each a whole number of physical pixels at UI scales 0.64, 0.8 and 1.0", function()
		for _, case in ipairs({ { 0.64, 1, 2 }, { 0.8, 1, 2 }, { 1.0, 1, 3 } }) do
			local scale, thin, thick = case[1], case[2], case[3]
			Mock.SetScreen(1366 / scale, 768 / scale, scale)
			local f = CreateFrame("Frame", nil, UIParent)
			local one, two = Th().Outline(f, "outline"), Th().Outline(f, "control-active", { points = 2 })
			pixels(one, thin, "1 pt at " .. scale)
			pixels(two, thick, "2 pt at " .. scale)
			for _, edge in ipairs({ one.top, one.bottom, one.left, one.right }) do
				eq(Mock.Look(edge).snapToPixelGrid, false); eq(edge:GetTexture(), "Interface\\Buttons\\WHITE8X8")
			end
		end
	end)

	it("measures again after a new scale", function()
		Mock.SetScreen(1366, 768, 1)
		local o = Th().Outline(CreateFrame("Frame", nil, UIParent), "outline")
		local before = o.top:GetHeight()
		Mock.SetScreen(1366 / 0.5, 768 / 0.5, 0.5)
		Th().RefreshOutlines()
		truthy(o.top:GetHeight() > before, "a pixel is more units at a smaller scale")
		pixels(o, 1, "after the change")
	end)

	it("is placed, shown, faded and tinted like one texture", function()
		local f = CreateFrame("Frame", nil, UIParent)
		local o = Th().Outline(f, "outline")
		o:SetSize(18, 18); o:SetPoint("LEFT", f, "LEFT", 8, 0)
		eq(o:GetWidth(), 18)
		local _, _, _, x = o:GetPoint(1)
		eq(x, 8)
		o:Hide()
		falsy(o:IsShown()); falsy(o.top:IsShown()); falsy(o.right:IsShown())
		o:Show()
		truthy(o.left:IsShown())
		o:SetAlpha(0.38)
		near(o.bottom:GetAlpha(), 0.38, 1e-9)
		local r = Th().Color("outline", "aurora")
		Th().Apply("aurora")
		near((o.top:GetVertexColor()), r, 1e-6, "follows the theme")
		Th().Apply("nebula")
	end)
end)
