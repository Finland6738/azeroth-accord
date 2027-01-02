-- Theme: the tokens of docs/specs/ui-style.md §4 in three themes, the registry of tinted regions, font objects, the Px()
-- helper and the 9-slice shapes (M6.10). Lua 5.1; UI only, no game data.
-- Adapted from Finland Dragon Credit Points (UI/Theme.lua), same owner, GPL-3.0 (ADR 0021). The look settings are saved
-- per ACCOUNT (account.settings.theme / effects / animations / font, docs/specs/ui-style.md §2).
-- * Every texture is white; a region that shows a token registers itself (Theme.Tint / Theme.Text / Theme.Call) and
--   Theme.Apply recolours all of them without /reload. The registry has weak keys: a region that is gone costs nothing.
-- * A font that fails to load falls back to the game's font (SetFont answers false); "Font: game" forces the fallback.
-- * Bus: THEME_CHANGED(themeId) after Apply; it listens to CONFIG_LOADED (reads the saved look) and CONFIG_CHANGED.
local ADDON_NAME, ns = ...
ns = ns or {}

local Theme = {}
ns.Theme = Theme
if ns.addon then ns.addon.Theme = Theme end   -- also reachable from tests

local Assets = ns.Assets
local type, pairs, ipairs, pcall, tostring = type, pairs, ipairs, pcall, tostring

-- --- tokens ------------------------------------------------------------------------------------------------------------

local function hex(s)
	return { tonumber(s:sub(2, 3), 16) / 255, tonumber(s:sub(4, 5), 16) / 255, tonumber(s:sub(6, 7), 16) / 255, 1 }
end
local function rgba(r, g, b, a) return { r / 255, g / 255, b / 255, a } end

-- Token names, in the order of the spec's table. Every theme defines every one of them (tests check the parity).
Theme.TOKENS = { "bg", "surface-1", "surface-2", "surface-3", "raised", "border-subtle", "border", "border-strong",
	-- the outline of a control (a field, a chip, an outlined or segmented button, a switch that is off): 3:1 on the
	-- surfaces it lies on, WCAG 1.4.11 (usability pass, 2026-11-30)
	"outline",
	"text-1", "text-2", "text-3", "on-accent", "accent", "accent-hover", "accent-text", "accent-2", "neon", "neon-core",
	"ok", "warn", "err", "highlight", "scrim", "grad-1", "grad-2", "grad-3", "grad-4",
	-- the colour roles Accord adds for Material 3 (docs/specs/ui-style.md §9.1, M12.6)
	"secondary-container", "on-secondary-container", "inverse-surface", "inverse-on-surface", "on-error",
	-- an active form control (#390, #437, owner 2026-12-02): a checked box, a selected chip or segment, a switch that is
	-- on, the open Select and the focused field. A teal of each theme that is no class colour of the game, 4.5:1 on every
	-- surface; what lies on it (a tick, a label) is surface-1
	"control-active",
	-- the colours of a quest's level (M16.4, SPEC-20 §7)
	"quest-gray", "quest-green", "quest-yellow", "quest-orange", "quest-red",
	-- the colours of a recipe's difficulty (M17.4, SPEC-21 §10), the same values as the quest levels
	"prof-gray", "prof-green", "prof-yellow", "prof-orange",
	-- the on-screen notice (ui-style §9.12): a dark surface in every theme, its text and the orange that makes it seen
	"toast-surface", "toast-text", "toast-accent", "toast-on-accent",
	-- the graph of the group map (ui-style §9.14, owner 2026-11-30: Obsidian's graph view): a graphite canvas, thin neutral
	-- lines, names in grey, a violet for the player under the pointer and nine colours for the communities
	"graph-bg", "graph-line", "graph-text", "graph-text-hi", "graph-accent",
	"graph-1", "graph-2", "graph-3", "graph-4", "graph-5", "graph-6", "graph-7", "graph-8", "graph-9" }

local function lightBorders(r, g, b) return rgba(r, g, b, .07), rgba(r, g, b, .13), rgba(r, g, b, .24) end

Theme.themes = {
	nebula = {
		name = "Nebula", dark = true,
		bg = hex("#0B0612"), ["surface-1"] = hex("#110A1A"), ["surface-2"] = hex("#170F22"), ["surface-3"] = hex("#1E142C"),
		raised = hex("#2A1D3B"),
		outline = hex("#6D637D"),
		["border-subtle"] = rgba(243, 238, 247, .08), border = rgba(243, 238, 247, .14), ["border-strong"] = rgba(243, 238, 247, .26),
		["text-1"] = hex("#F3EEF7"), ["text-2"] = hex("#C3B8D1"), ["text-3"] = hex("#9A8FAB"),
		["on-accent"] = hex("#1A0710"), accent = hex("#FC7E46"), ["accent-hover"] = hex("#FDA877"), ["accent-text"] = hex("#FC8C46"),
		["accent-2"] = hex("#EE4662"), neon = hex("#C45BC4"), ["neon-core"] = hex("#9A2A9A"),
		ok = hex("#46C28F"), warn = hex("#F2B33D"), err = hex("#FF6369"),
		highlight = rgba(255, 255, 255, .06), scrim = rgba(5, 2, 10, .72),
		["grad-1"] = hex("#FC8C46"), ["grad-2"] = hex("#EE4662"), ["grad-3"] = hex("#9A2A9A"), ["grad-4"] = hex("#702AA8"),
		-- M3 roles (§9.1): a muted plum tonal fill with a pale lilac on it, a light inverse surface, a dark ink on err
		["secondary-container"] = hex("#3B2A52"), ["on-secondary-container"] = hex("#EBDDF8"),
		["inverse-surface"] = hex("#E9E2F0"), ["inverse-on-surface"] = hex("#251B30"), ["on-error"] = hex("#3D0509"),
		["control-active"] = hex("#2EC4A6"),   -- the owner's teal (#437)
		["quest-gray"] = hex("#A59BB4"), ["quest-green"] = hex("#4FD08F"), ["quest-yellow"] = hex("#F7E34F"),
		["quest-orange"] = hex("#FF9A3D"), ["quest-red"] = hex("#FF737A"),
		["prof-gray"] = hex("#A59BB4"), ["prof-green"] = hex("#4FD08F"), ["prof-yellow"] = hex("#F7E34F"),
		["prof-orange"] = hex("#FF9A3D"),
		["toast-surface"] = hex("#251735"), ["toast-text"] = hex("#F8F2FC"),
		["toast-accent"] = hex("#FC8C46"), ["toast-on-accent"] = hex("#1A0710"),
		["graph-bg"] = hex("#1E1E1E"), ["graph-line"] = rgba(255, 255, 255, .13), ["graph-text"] = hex("#A0A0A0"),
		["graph-text-hi"] = hex("#EDEDED"), ["graph-accent"] = hex("#9B7BF7"),
		["graph-1"] = hex("#E0676B"), ["graph-2"] = hex("#D4A857"), ["graph-3"] = hex("#A6D46A"), ["graph-4"] = hex("#5CC45F"),
		["graph-5"] = hex("#55D0AE"), ["graph-6"] = hex("#5AAEDB"), ["graph-7"] = hex("#7D74E6"), ["graph-8"] = hex("#A55DE0"),
		["graph-9"] = hex("#DB5DA7"),
	},
	aurora = {
		name = "Aurora", dark = false,
		bg = hex("#F5F8FA"), ["surface-1"] = hex("#FFFFFF"), ["surface-2"] = hex("#EAF0F4"), ["surface-3"] = hex("#E1E9EF"),
		raised = hex("#FFFFFF"),
		outline = hex("#748493"),
		["text-1"] = hex("#0B1B2B"), ["text-2"] = hex("#3C4E60"), ["text-3"] = hex("#526476"),
		["on-accent"] = hex("#FFFFFF"), accent = hex("#0054B6"), ["accent-hover"] = hex("#003F8A"), ["accent-text"] = hex("#0054B6"),
		["accent-2"] = hex("#00766C"), neon = hex("#008F84"), ["neon-core"] = hex("#009A9A"),   -- the site's #00A89A darkened to 3:1 on the light surface (M7-1)
		ok = hex("#176A46"), warn = hex("#835300"), err = hex("#B02329"),   -- darker than FDCP: 4.5:1 as a badge (#495)
		highlight = rgba(255, 255, 255, .6), scrim = rgba(11, 27, 43, .45),
		["grad-1"] = hex("#0054B6"), ["grad-2"] = hex("#007EA8"), ["grad-3"] = hex("#00A89A"), ["grad-4"] = hex("#70C446"),
		-- M3 roles (§9.1): a light blue tonal fill with a deep navy on it, a dark inverse surface, white on err
		["secondary-container"] = hex("#C8DAF0"), ["on-secondary-container"] = hex("#0A2A4F"),
		["inverse-surface"] = hex("#24303D"), ["inverse-on-surface"] = hex("#EEF3F7"), ["on-error"] = hex("#FFFFFF"),
		["control-active"] = hex("#00695F"),   -- a deep teal for the light surfaces
		["quest-gray"] = hex("#4F5D6B"), ["quest-green"] = hex("#146440"), ["quest-yellow"] = hex("#665800"),
		["quest-orange"] = hex("#973B00"), ["quest-red"] = hex("#B01F26"),
		["prof-gray"] = hex("#4F5D6B"), ["prof-green"] = hex("#146440"), ["prof-yellow"] = hex("#665800"),
		["prof-orange"] = hex("#973B00"),
		["toast-surface"] = hex("#182636"), ["toast-text"] = hex("#F2F7FB"),
		["toast-accent"] = hex("#FF9A3D"), ["toast-on-accent"] = hex("#1F0E00"),
		["graph-bg"] = hex("#FAFAFA"), ["graph-line"] = rgba(0, 0, 0, .16), ["graph-text"] = hex("#5C5C5C"),
		["graph-text-hi"] = hex("#111111"), ["graph-accent"] = hex("#7A55E8"),
		["graph-1"] = hex("#C9474C"), ["graph-2"] = hex("#A97E22"), ["graph-3"] = hex("#6E9F2E"), ["graph-4"] = hex("#2E9A35"),
		["graph-5"] = hex("#1E9C7D"), ["graph-6"] = hex("#2A7FB0"), ["graph-7"] = hex("#4A40C4"), ["graph-8"] = hex("#8037C2"),
		["graph-9"] = hex("#B83A84"),
	},
	accord = {
		name = "Accord", dark = true,
		bg = hex("#04171A"), ["surface-1"] = hex("#0A2327"), ["surface-2"] = hex("#102E31"), ["surface-3"] = hex("#16393B"),
		raised = hex("#1D4546"),
		outline = hex("#65867F"),
		["border-subtle"] = rgba(232, 243, 236, .08), border = rgba(232, 243, 236, .14), ["border-strong"] = rgba(232, 243, 236, .26),
		["text-1"] = hex("#E8F3EC"), ["text-2"] = hex("#BFD6CB"), ["text-3"] = hex("#8FB0A3"),
		["on-accent"] = hex("#261C00"), accent = hex("#D9B54E"), ["accent-hover"] = hex("#E8CB72"), ["accent-text"] = hex("#D9B54E"),
		["accent-2"] = hex("#4FBF8E"), neon = hex("#7DE8B5"), ["neon-core"] = hex("#3FB07F"),
		ok = hex("#5CCB8D"), warn = hex("#F2B33D"), err = hex("#FF877C"),
		highlight = rgba(255, 255, 255, .06), scrim = rgba(1, 10, 12, .72),
		["grad-1"] = hex("#D9B54E"), ["grad-2"] = hex("#9FE3A8"), ["grad-3"] = hex("#4FBF8E"), ["grad-4"] = hex("#1F7A64"),
		-- M3 roles (§9.1): a dark olive-gold tonal fill (the banner's gold, muted) with a pale gold on it, a light mint
		-- inverse surface, a dark ink on err
		["secondary-container"] = hex("#3D4426"), ["on-secondary-container"] = hex("#F1E7BE"),
		["inverse-surface"] = hex("#DDEBE3"), ["inverse-on-surface"] = hex("#10292A"), ["on-error"] = hex("#3D0702"),
		["control-active"] = hex("#3DD9BA"),   -- a lighter teal: the surfaces of Accord are green themselves
		["quest-gray"] = hex("#9DB8AD"), ["quest-green"] = hex("#62D694"), ["quest-yellow"] = hex("#F7E34F"),
		["quest-orange"] = hex("#FF9A3D"), ["quest-red"] = hex("#FF9189"),
		["prof-gray"] = hex("#9DB8AD"), ["prof-green"] = hex("#62D694"), ["prof-yellow"] = hex("#F7E34F"),
		["prof-orange"] = hex("#FF9A3D"),
		["toast-surface"] = hex("#12373A"), ["toast-text"] = hex("#F1FAF4"),
		["toast-accent"] = hex("#FF9A3D"), ["toast-on-accent"] = hex("#231000"),
		["graph-bg"] = hex("#1E1E1E"), ["graph-line"] = rgba(255, 255, 255, .13), ["graph-text"] = hex("#A0A0A0"),
		["graph-text-hi"] = hex("#EDEDED"), ["graph-accent"] = hex("#9B7BF7"),
		["graph-1"] = hex("#E0676B"), ["graph-2"] = hex("#D4A857"), ["graph-3"] = hex("#A6D46A"), ["graph-4"] = hex("#5CC45F"),
		["graph-5"] = hex("#55D0AE"), ["graph-6"] = hex("#5AAEDB"), ["graph-7"] = hex("#7D74E6"), ["graph-8"] = hex("#A55DE0"),
		["graph-9"] = hex("#DB5DA7"),
	},
}
do
	local a = Theme.themes.aurora
	a["border-subtle"], a.border, a["border-strong"] = lightBorders(11, 27, 43)
end

-- --- colour vision (docs/specs/ui-style.md §10, owner 2026-12-01) ------------------------------------------------------

-- A setting apart from the theme, saved per account (account.settings.vision): "normal" leaves every colour as the theme
-- has it; "rg" (red-green: deuteranopia, protanopia) and "by" (blue-yellow: tritanopia) replace only the tokens that carry
-- a meaning, in every theme. The owner's palettes: red-green success blue, warning amber-yellow, error vermilion, neutral
-- grey; blue-yellow success teal, warning pink, error red, neutral grey. The scales (quest level, recipe difficulty) and
-- the nine graph colours were derived from those hues with a Machado 2009 simulation (tools/check_colour_vision.py keeps
-- them apart for the deficiency; Tests/test_theme.lua keeps their WCAG contrast). Normal is exactly the theme: no colour
-- and no cue changes (owner 2026-12-01).
Theme.VISIONS = { "normal", "rg", "by" }
Theme.VISION_DEFAULT = "normal"
-- The tokens a mode may replace; nothing else ever changes.
Theme.VISION_TOKENS = { "ok", "warn", "err", "quest-gray", "quest-green", "quest-yellow", "quest-orange", "quest-red",
	"prof-gray", "prof-green", "prof-yellow", "prof-orange",
	"graph-1", "graph-2", "graph-3", "graph-4", "graph-5", "graph-6", "graph-7", "graph-8", "graph-9" }

-- One mode of one theme: the three states, the five quest steps (the recipe steps are the first four, as in the themes)
-- and the nine graph colours.
local function visionSet(ok, warn, err, quest, graph)
	local v = { ok = hex(ok), warn = hex(warn), err = hex(err) }
	for i, step in ipairs({ "gray", "green", "yellow", "orange", "red" }) do
		v["quest-" .. step] = hex(quest[i])
		if i <= 4 then v["prof-" .. step] = hex(quest[i]) end
	end
	for i, c in ipairs(graph) do v["graph-" .. i] = hex(c) end
	return v
end

-- The graphs of Nebula and Accord share their canvas (graph-bg), so they share their colours.
local GRAPH_DARK_RG = { "#1E74AF", "#ECA204", "#D4651C", "#1EE2D6", "#239382", "#5EA8F9", "#9ED79C", "#C2455E", "#E87DA7" }
local GRAPH_DARK_BY = { "#279C94", "#E87DA7", "#D9353C", "#F1BE27", "#3367E6", "#39EA6C", "#797120", "#83CAFB", "#E67A2A" }

-- theme -> mode -> token -> colour. tools/check_colour_vision.py reads these lines: keep one visionSet per line.
Theme.vision = {
	nebula = {
		rg = visionSet("#268AF5", "#FBC837", "#CA765F", { "#9D9C8E", "#5E99FD", "#FBF51B", "#FEBB71", "#F67621" }, GRAPH_DARK_RG),
		by = visionSet("#19EBBF", "#FAA7DE", "#FE431E", { "#9D9C8E", "#19EBBF", "#F2BCE3", "#FE6C8F", "#FB6F49" }, GRAPH_DARK_BY),
	},
	aurora = {
		rg = visionSet("#065BB5", "#7D4D05", "#845144", { "#3F3E32", "#044CB6", "#676004", "#5F4307", "#804839" }, { "#1870AA", "#3A95B9", "#D26707", "#9E4454", "#209890", "#6178EF", "#AD3A00", "#EA4980", "#A72B7F" }),
		by = visionSet("#146350", "#9F0F80", "#B12307", { "#423C31", "#045B48", "#AB0C94", "#642D39", "#B9050E" }, { "#2A9887", "#CF6BA1", "#DB173D", "#B48427", "#8685C9", "#52721A", "#79519A", "#AD5010", "#3A95B9" }),
	},
	accord = {
		rg = visionSet("#6DACFE", "#FBC837", "#DF9885", { "#B8B9AA", "#4AB8FD", "#B8B40B", "#FECB74", "#F4967D" }, GRAPH_DARK_RG),
		by = visionSet("#19EBBF", "#F77FD9", "#FF8773", { "#B8B9AA", "#19EBBF", "#FCC6ED", "#FD8AA2", "#FE9072" }, GRAPH_DARK_BY),
	},
}

Theme.ORDER = { "nebula", "aurora", "accord" }
Theme.DEFAULT = "nebula"

function Theme.Has(id) return Theme.themes[id] ~= nil end
function Theme.List() return Theme.ORDER end
function Theme.Name(id) return Theme.themes[id] and Theme.themes[id].name or id end

local current = Theme.DEFAULT
local vision = Theme.VISION_DEFAULT
function Theme.Current() return current end
function Theme.IsDark() return Theme.themes[current].dark end
function Theme.HasVision(id) return id == "normal" or Theme.vision.nebula[id] ~= nil end
-- The colour-vision mode in use; VisionOn() is true for a deficiency mode (red-green or blue-yellow), never for normal.
function Theme.Vision() return vision end
function Theme.VisionOn() return vision ~= "normal" end

-- The colour of a token in the current theme (or `themeId`) and colour-vision mode (or `visionId`): r, g, b, a. An
-- unknown token is magenta, so a typo shows.
function Theme.Color(token, themeId, visionId)
	local id = Theme.themes[themeId or current] and (themeId or current) or Theme.DEFAULT
	local override = Theme.vision[id] and Theme.vision[id][visionId or vision]
	local c = (override and override[token]) or Theme.themes[id][token]
	if not c then return 1, 0, 1, 1 end
	return c[1], c[2], c[3], c[4]
end

-- The opacities of the Material 3 state layers (docs/specs/ui-style.md §9.2, M12.6): a layer in the colour of the
-- element's content (its on-... role, or its label's colour) over the container. Disabled shows no layer: the content at
-- 38 % and the container at 12 % of text-1. One layer at a time.
Theme.STATE = { hover = 0.08, focus = 0.10, pressed = 0.10, dragged = 0.16, disabledContent = 0.38, disabledContainer = 0.12 }

-- Series of a chart or a map (the communities of the group map, M6.14): tokens in an order where neighbours differ.
Theme.SERIES = { "accent", "neon", "ok", "warn", "accent-2", "grad-4", "err", "text-3" }
-- The communities of the group map's graph (ui-style §9.14): Obsidian's group colours, in its order.
Theme.GRAPH = { "graph-1", "graph-2", "graph-3", "graph-4", "graph-5", "graph-6", "graph-7", "graph-8", "graph-9" }

-- The colours of the game's own tooltip (GameTooltip is Blizzard's dark frame, not a themed one): white text, grey for a
-- note, gold for a highlight, from the game's colour objects when they exist. Returns r, g, b.
local GAME_COLOURS = {
	text = { "HIGHLIGHT_FONT_COLOR", 1, 1, 1 },
	muted = { "GRAY_FONT_COLOR", 0.5, 0.5, 0.5 },
	gold = { "NORMAL_FONT_COLOR", 1, 0.82, 0 },
	err = { "RED_FONT_COLOR", 1, 0.1, 0.1 },
}
function Theme.GameColor(name)
	local spec = GAME_COLOURS[name] or GAME_COLOURS.text
	local c = _G[spec[1]]
	if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
	return spec[2], spec[3], spec[4]
end

-- --- colours of the game on a light surface ----------------------------------------------------------------------------

-- The relative luminance of WCAG 2.x.
local function linear(c)
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end
local function luminance(r, g, b) return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) end

Theme.TEXT_CONTRAST = 4.5
Theme.MARK_CONTRAST = 3     -- a mark or an icon, not a text (WCAG 1.4.11)
local NEAR_WHITE = 0.9     -- a colour with no channel under this is white to the eye: it has no hue to keep

-- A colour of the game (item quality, class) as it can be seen in theme `themeId` (default: the current one). A dark
-- theme draws it as it is. On a light theme the colour is darkened, keeping its hue, until it has `minimum` contrast
-- (default TEXT_CONTRAST) on the darkest surface a row can have (secondary-container, the chosen row): the game's
-- colours are made for its dark frames (white on the white surface is invisible, green is 1.3:1). As a text (no
-- `minimum`) white, a common item, is text-1; a mark or an icon (MARK_CONTRAST) turns grey. Returns r, g, b.
function Theme.Readable(r, g, b, themeId, minimum)
	local theme = Theme.themes[themeId or current] or Theme.themes[Theme.DEFAULT]
	if theme.dark then return r, g, b end
	if not minimum and r >= NEAR_WHITE and g >= NEAR_WHITE and b >= NEAR_WHITE then
		local c = theme["text-1"]
		return c[1], c[2], c[3]
	end
	local s = theme["secondary-container"]
	local limit = (luminance(s[1], s[2], s[3]) + 0.05) / (minimum or Theme.TEXT_CONTRAST) - 0.05
	local k = 1
	while k > 0 and luminance(r * k, g * k, b * k) > limit do k = k - 0.02 end
	k = math.max(k, 0)
	return r * k, g * k, b * k
end

-- --- the registry of tinted regions -----------------------------------------------------------------------------------

-- region -> list of { kind, token, extra }. Weak keys: a destroyed or collected region drops out by itself.
local registry = setmetatable({}, { __mode = "k" })

-- On a selected row (secondary-container) the state colours and the muted text are under 4.5:1 (#495, review A-04): a
-- text in one of these tokens is written in the selection's own text colour there. The regions on a selection, weak keys.
Theme.SELECTION_SWAP = { ok = true, warn = true, err = true, ["text-3"] = true }
local onSelection = setmetatable({}, { __mode = "k" })

local function applyOne(region, entry)
	local kind = entry.kind
	if kind == "vertex" then
		local r, g, b, a = Theme.Color(entry.token)
		region:SetVertexColor(r, g, b, (a or 1) * (entry.alpha or 1))
	elseif kind == "ink" then
		local r, g, b = Theme.Color(entry.token)
		region:SetVertexColor(r, g, b, region:GetAlpha() or 1)   -- the opacity stays the one of the state shown
	elseif kind == "color" then
		local r, g, b, a = Theme.Color(entry.token)
		region:SetColorTexture(r, g, b, (a or 1) * (entry.alpha or 1))
	elseif kind == "text" then
		local token = entry.token
		if onSelection[region] and Theme.SELECTION_SWAP[token] then token = "on-secondary-container" end
		local r, g, b, a = Theme.Color(token)
		region:SetTextColor(r, g, b, a or 1)
	elseif kind == "rgb" then
		-- a colour of the game (item quality), not of a theme: darkened on a light one so that it can be read
		local r, g, b = Theme.Readable(entry.r, entry.g, entry.b)
		region:SetTextColor(r, g, b, 1)
	elseif kind == "class" then
		if Theme.IsDark() then
			region:SetTextColor(entry.r, entry.g, entry.b, 1)   -- the class colour on a dark surface
		else
			local r, g, b, a = Theme.Color("text-1")            -- on a light surface only the square is coloured
			region:SetTextColor(r, g, b, a or 1)
		end
	elseif kind == "fn" then
		entry.fn(region, current)
	end
end

-- The colour of a text is one thing: a token ("text"), a class colour ("class") or a game colour ("rgb"); setting one
-- replaces the others, so a pooled row that is filled again never keeps the colour of its previous data.
local TEXT_COLOUR = { text = true, class = true, rgb = true }

-- A texture shows one vertex colour: "vertex" (Tint) and "ink" (Ink) replace each other.
local VERTEX_COLOUR = { vertex = true, ink = true }

local function add(region, entry)
	local list = registry[region]
	if not list then list = {}; registry[region] = list end
	-- one entry per kind: registering again replaces the token (a button that changes style)
	for i, e in ipairs(list) do
		if e.kind ~= "fn" and (e.kind == entry.kind or (TEXT_COLOUR[e.kind] and TEXT_COLOUR[entry.kind])
			or (VERTEX_COLOUR[e.kind] and VERTEX_COLOUR[entry.kind])) then
			list[i] = entry; applyOne(region, entry); return region
		end
	end
	list[#list + 1] = entry
	applyOne(region, entry)
	return region
end

-- A white texture shows `token` through SetVertexColor; `alpha` multiplies the token's own alpha.
function Theme.Tint(region, token, alpha) return add(region, { kind = "vertex", token = token, alpha = alpha }) end
-- A white texture whose opacity somebody else sets (a state layer) shows `token` and keeps that opacity, here and on
-- Apply: in the game SetVertexColor's alpha and SetAlpha are one value, so Tint would make an invisible layer opaque.
function Theme.Ink(region, token) return add(region, { kind = "ink", token = token }) end
-- A solid-colour texture (SetColorTexture) in `token`.
function Theme.Fill(region, token, alpha) return add(region, { kind = "color", token = token, alpha = alpha }) end
-- A FontString (or font object) coloured with `token`.
function Theme.Text(region, token) return add(region, { kind = "text", token = token }) end
-- A FontString in a colour of the game (r, g, b in 0..1): the item quality. It survives Apply, and on a light theme it
-- is the readable shade of Theme.Readable.
function Theme.TextRGB(region, r, g, b) return add(region, { kind = "rgb", r = r, g = g, b = b }) end
-- A player's name: the class colour on the dark themes, text-1 on the light one (the square next to it carries the colour).
function Theme.ClassText(region, r, g, b) return add(region, { kind = "class", r = r, g = g, b = b }) end
-- Tells the texts of `frame` and of its children that they lie on a selected row, or no longer do. A text keeps its
-- token: Theme.Text while the row is selected still shows the selection's colour, and the token comes back with the row.
function Theme.OnSelection(frame, selected)
	selected = selected and true or nil
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do
			if onSelection[region] ~= selected then
				onSelection[region] = selected
				for _, entry in ipairs(registry[region] or {}) do
					if entry.kind == "text" then applyOne(region, entry) end
				end
			end
		end
	end
	if frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do Theme.OnSelection(child, selected) end
	end
end
-- A free function fn(region, themeId) that sets whatever a token cannot (a gradient, a blend mode); runs now and on Apply.
function Theme.Call(region, fn) return add(region, { kind = "fn", fn = fn }) end

function Theme.Count()
	local n = 0
	for _ in pairs(registry) do n = n + 1 end
	return n
end

-- The two preferences of the Settings (docs/specs/ui-style.md §2: "Neon effects", "Animations"), saved per account. Both
-- are on by default; before Config:Load (the first frames of a load) the answer is the default.
local function preference(name)
	local cfg = ns.Config
	if cfg and cfg.db then
		local v = cfg:Get("account.settings." .. name)
		if type(v) == "boolean" then return v end
	end
	return true
end
function Theme.EffectsOn() return preference("effects") end
function Theme.AnimationsOn() return preference("animations") end

-- A soft glow of Media/glow_s or glow_l behind `parent`, white and tinted with `token`. Dark themes add it to the picture
-- (blend mode ADD, the site's neon); the light theme draws it as an ordinary soft shadow at half strength. It is hidden
-- with the "Neon effects" preference off. opts: layer, alpha. Returns the texture; the caller anchors it.
function Theme.Glow(parent, key, token, opts)
	opts = opts or {}
	local tex = Theme.Slice(parent, key, token, opts.layer or "BACKGROUND", opts.alpha or 0.4)   -- no token: the caller tints it
	tex._glow = true
	Theme.Call(tex, function(region, id)
		local dark = Theme.themes[id].dark
		if region.SetBlendMode then region:SetBlendMode(dark and "ADD" or "BLEND") end
		region:SetShown(Theme.EffectsOn() and region._want ~= false)
		region._additive = dark
	end)
	return tex
end

-- Shows or hides a glow on purpose (the one neon element of a view): it still disappears with "Neon effects" off.
function Theme.GlowShow(tex, shown)
	tex._want = shown and true or false
	tex:SetShown(tex._want and Theme.EffectsOn())
end

-- A text glow for the one display title of a view: a coloured shadow of the font, dark themes and effects on only.
function Theme.TextGlow(fs, token)
	Theme.Call(fs, function(region, id)
		local on = Theme.themes[id].dark and Theme.EffectsOn()
		local r, g, b = Theme.Color(token or "accent", id)
		if region.SetShadowColor then region:SetShadowColor(r, g, b, on and 0.55 or 0) end
		if region.SetShadowOffset then region:SetShadowOffset(0, on and -1 or 0) end
		region._glowing = on
	end)
end

-- Switches the theme and recolours every registered region. Returns true when the theme exists.
function Theme.Apply(id)
	if id ~= nil then
		if not Theme.themes[id] then return false end
		current = id
	end
	for region, list in pairs(registry) do
		for _, entry in ipairs(list) do
			local ok, err = pcall(applyOne, region, entry)
			if not ok then   -- a region that fails to repaint never stops the others; /accord debug counts it (text only)
			Theme.applyFailures = (Theme.applyFailures or 0) + 1
			Theme.lastFailure = tostring(err):sub(1, 80)
		end
		end
	end
	if ns.Bus then ns.Bus:Emit("THEME_CHANGED", current) end
	return true
end

-- Reads the saved theme (account.settings.theme) and colour vision (account.settings.vision) and applies them; called
-- when the saved data is loaded.
function Theme.Load()
	local id = ns.Config and ns.Config.db and ns.Config:Get("account.settings.theme") or Theme.DEFAULT
	if not Theme.themes[id] then id = Theme.DEFAULT end
	local v = ns.Config and ns.Config.db and ns.Config:Get("account.settings.vision") or Theme.VISION_DEFAULT
	vision = Theme.HasVision(v) and v or Theme.VISION_DEFAULT
	return Theme.Apply(id)
end

-- Switches the colour-vision mode and repaints at once (no /reload); VISION_CHANGED(mode) tells the views to redraw their
-- cues. Returns true when the mode exists. Saving is the Settings' (account.settings.vision); this only applies.
function Theme.ApplyVision(id)
	if not Theme.HasVision(id) then return false end
	local changed = id ~= vision
	vision = id
	Theme.Apply()
	if changed and ns.Bus then ns.Bus:Emit("VISION_CHANGED", vision) end
	return true
end

-- --- the second cue: never colour alone (ui-style §10.3) ---------------------------------------------------------------

-- The steps of the scales: how many pips of how many a token shows (the quest level from trivial to very hard, the
-- recipe from no skill-up to a sure one).
Theme.CUE_STEPS = {
	["quest-gray"] = { 1, 5 }, ["quest-green"] = { 2, 5 }, ["quest-yellow"] = { 3, 5 }, ["quest-orange"] = { 4, 5 },
	["quest-red"] = { 5, 5 },
	["prof-gray"] = { 0, 3 }, ["prof-green"] = { 1, 3 }, ["prof-yellow"] = { 2, 3 }, ["prof-orange"] = { 3, 3 },
}
-- The shape of a state: a check, a triangle, a cross.
Theme.CUE_ICONS = { ok = "check", warn = "warn", err = "cross" }

local function byte(v) return math.floor(v * 255 + 0.5) end
local function pip(size, r, g, b)
	local c = Assets.textures.circle
	return ("|T%s:%d:%d:0:0:%d:%d:0:%d:0:%d:%d:%d:%d|t"):format(c.path, size, size, c.w, c.h, c.w, c.h,
		byte(r), byte(g), byte(b))
end

-- The second cue of a colour that carries a meaning, as a text to put next to it: "" in the normal mode and for a token
-- without a meaning. In a deficiency mode a state token gives its icon (check, triangle, cross) in its colour and a scale
-- token its pips (filled in the token's colour, the rest in outline). `size` in points (default 12 for an icon, 8 a pip).
-- `icon` names another shape for the same colour (the Roster's "up to date, not running" red, #882).
function Theme.Cue(token, size, icon)
	if not Theme.VisionOn() then return "" end
	icon = icon or Theme.CUE_ICONS[token]
	if icon then
		local r, g, b = Theme.Color(token)
		return Assets.IconText(icon, size or 12, true, r, g, b)
	end
	local step = Theme.CUE_STEPS[token]
	if not step then return "" end
	local r, g, b = Theme.Color(token)
	local o1, o2, o3 = Theme.Color("outline")
	local out = {}
	for i = 1, step[2] do
		if i <= step[1] then out[i] = pip(size or 8, r, g, b) else out[i] = pip(size or 8, o1, o2, o3) end
	end
	return table.concat(out)
end

-- `text` with its cue before it; with no cue (the normal mode) `text` exactly as it was.
function Theme.WithCue(token, text, size)
	local cue = Theme.Cue(token, size)
	if cue == "" then return text end
	return cue .. " " .. tostring(text)
end

-- Saves and applies a theme. Returns ok, reason ("bad value", or what Config:Set refused: "read-only"...).
function Theme.Set(id)
	if not Theme.themes[id] then return false, "bad value" end
	if ns.Config and ns.Config.db and ns.Config.db.account then
		local ok, why = ns.Config:Set("account.settings.theme", id)
		if not ok then return false, why end
	end
	if current ~= id then Theme.Apply(id) end   -- Config's CONFIG_CHANGED has repainted already when it was on the bus
	return true
end

-- --- Px and snapping ---------------------------------------------------------------------------------------------------

-- One physical pixel in UI units of `frame` (UIParent by default): lines of 1 px stay sharp at any UI scale.
function Theme.PixelSize(frame)
	frame = frame or UIParent
	local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
	local physical
	if GetPhysicalScreenSize then
		local ok, _, h = pcall(GetPhysicalScreenSize)
		if ok and type(h) == "number" and h > 0 then physical = h end
	end
	if not scale or scale <= 0 then scale = 1 end
	return (768 / (physical or 768)) / scale
end

function Theme.Px(n, frame) return (n or 1) * Theme.PixelSize(frame) end

-- Turns off the engine's pixel snapping for a texture (thin lines at fractional scales); each call is guarded.
function Theme.Crisp(texture)
	if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
	if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
	return texture
end

-- --- fonts -------------------------------------------------------------------------------------------------------------

-- Font objects: id -> { key of Assets.fonts, size }. Names are AzerothAccordFont<Id> (docs/specs/ui-style.md §1).
Theme.fontSpecs = {
	Display = { "display", 22 }, DisplaySmall = { "display", 15 },
	TitleLarge = { "textSemiBold", 18 }, H1 = { "textSemiBold", 16 }, H2 = { "textSemiBold", 14 },
	BodyLarge = { "text", 14 }, Body = { "text", 13 }, BodyMedium = { "textMedium", 13 }, Small = { "text", 11 },
	Eyebrow = { "textMedium", 11 }, Th = { "textSemiBold", 10 }, Tab = { "textMedium", 14 }, Button = { "textMedium", 13 },
	Mono = { "mono", 13 }, MonoMedium = { "monoMedium", 13 }, MonoSmall = { "mono", 10 },
}

-- The Material 3 type roles (docs/specs/ui-style.md §9.4, M12.6) and the font object each one uses: body and label text
-- one point under M3, like the game's text. Theme.Font, Theme.NewText and Widgets.Text take a role name as well as a font
-- id, so a view can say "title-large" instead of picking a size. The old ids stay as they are.
Theme.TYPE_ROLES = {
	["headline-small"] = "Display",   -- 22: the title "AZEROTH ACCORD"
	["title-large"] = "TitleLarge",   -- 18: dialogs, the member card
	["title-medium"] = "H1",          -- 16: card titles
	["title-small"] = "H2",           -- 14: section titles (the tabs' labels use Tab, the same size)
	["body-large"] = "BodyLarge",     -- 14: long text (the handbook)
	["body-medium"] = "Body",         -- 13: text and table cells
	["body-small"] = "Small",         -- 11: help text, subtitles, tooltips
	["label-large"] = "Button",       -- 13: buttons, chips
	["label-medium"] = "Eyebrow",     -- 11: eyebrows, column headers
	["label-small"] = "Th",           -- 10: badges, small labels
}
-- The font id of a role or of an id ("title-large" -> "TitleLarge", "Body" -> "Body").
function Theme.FontId(idOrRole) return Theme.TYPE_ROLES[idOrRole] or idOrRole end
Theme.fontStatus = {}   -- id -> "addon" | "game"
Theme.fontObjects = {}  -- id -> font object
Theme.fontPaths = {}    -- id -> the file of its Latin letters

local function gameFontPath(key)
	if key == "FRIZQT" then return _G.UNIT_NAME_FONT or "Fonts\\FRIZQT__.TTF" end
	return _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- --- font families: one face for every alphabet (issue #605, ADR 0050) -----------------------------------------------------
-- A WoW font object holds one file, and the file of Accord's Latin faces has no Cyrillic, Hangul or Han: a name typed by a
-- player in one of those scripts showed as boxes under a Latin interface on a Latin client. CreateFontFamily (in the API dump,
-- with CreateFontFamilyMemberInfo and FontAlphabet) makes one font object with a member file per alphabet. Every Accord font
-- object inherits from such a family (SetFontObject), so no view changes: the Latin member is the face the object has always
-- had, the others are the bundled Noto files (or, on a client of that script, the game's own file). Nothing is added to
-- the objects when the client has no CreateFontFamily or refuses the call: they keep their single file, as before.
Theme.family = { made = 0, objects = {}, byId = {}, form = nil, disabled = nil }
local FAMILY_PREFIX = "AzerothAccordFamily"
-- the alphabets of a family and the names the dump's enum may give them (FontAlphabet has no values in the dump: read at run time)
local ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }
local ALIASES = {
	roman = { roman = true, latin = true }, russian = { russian = true, cyrillic = true }, korean = { korean = true },
	simplifiedchinese = { simplifiedchinese = true }, traditionalchinese = { traditionalchinese = true },
}

-- The value of `name` in the form the client takes: "enum" (a value of Enum.FontAlphabet) or "string" (the name itself).
local function alphabetValue(name, form)
	if form == "string" then return name end
	local E = _G.Enum and _G.Enum.FontAlphabet
	if type(E) ~= "table" then return nil end
	for k, v in pairs(E) do
		if type(k) == "string" and ALIASES[name][k:lower()] then return v end
	end
end

-- The file of each alphabet around the Latin one: on a client of that script the game's own file (it also has the letters
-- of the names the game gives), otherwise the Noto file of Media/Fonts.
local function familyFiles(primary)
	local Locales, fonts = ns.Locales, Assets.fonts
	local own = Locales and Locales.FontGroup(Locales.Script(Locales.ClientTable())) or "latin"
	local game = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
	local han = own == "chinese" and game or fonts.notoHan.path
	-- Traditional Chinese: the game's file on a Chinese client, else the Traditional file M34.2 bundles, else the Simplified one
	local hant = own == "chinese" and game or (fonts.notoHant or fonts.notoHan).path
	return { roman = primary, russian = own == "cyrillic" and game or fonts.notoCyrillic.path,
		korean = own == "hangul" and game or fonts.notoHangul.path, simplifiedchinese = han, traditionalchinese = hant }
end

local function familyForms()
	if Theme.family.form then return { Theme.family.form } end
	local E = _G.Enum and _G.Enum.FontAlphabet
	if type(E) == "table" then return { "enum", "string" } end
	return { "string" }
end

-- The Latin look is the rule: the family must measure a Latin text like the plain file does, or it is dropped for good.
local function familySane(family, primary, size)
	local probe = Theme.probeFrame
	if not probe and CreateFrame then
		probe = CreateFrame("Frame")
		Theme.probeFrame = probe
		probe:Hide()
	end
	local a, b = probe and probe:CreateFontString(nil, "OVERLAY"), probe and probe:CreateFontString(nil, "OVERLAY")
	if not (a and b and a:SetFont(primary, size, "")) then return true end   -- nothing to compare with
	b:SetFontObject(family)
	local sample = ("Mm0 "):rep(6)   -- not a word of the interface: a measuring line
	a:SetText(sample)
	b:SetText(sample)
	local wa, wb = a:GetStringWidth(), b:GetStringWidth()
	a:SetText("")
	b:SetText("")
	return type(wa) == "number" and type(wb) == "number" and math.abs(wa - wb) < 0.5
end

-- The family for font `id` at `size` whose Latin member is `primary` (made once per combination; sizes are few). nil when
-- the client cannot make one: the caller keeps its single file.
function Theme.Family(id, size, primary)
	local fam = Theme.family
	if fam.disabled or type(_G.CreateFontFamily) ~= "function" or type(primary) ~= "string" then return nil end
	local key = ("%s|%s|%s|%s"):format(id, size, primary, tostring(_G.STANDARD_TEXT_FONT))
	if fam.objects[key] then return fam.objects[key] end
	local files = familyFiles(primary)
	for _, form in ipairs(familyForms()) do
		local members, complete = {}, true
		for _, alphabet in ipairs(ALPHABETS) do
			local value = alphabetValue(alphabet, form)
			if value == nil then complete = false break end
			members[#members + 1] = { alphabet = value, file = files[alphabet], height = size, flags = "" }
		end
		if complete then
			fam.made = fam.made + 1
			local ok, obj = pcall(_G.CreateFontFamily, FAMILY_PREFIX .. fam.made, members)
			if ok and obj ~= nil then
				if not fam.form and not familySane(obj, primary, size) then
					fam.disabled = "the family measures Latin text differently from the plain file"
					return nil
				end
				fam.form = form
				fam.objects[key] = obj
				return obj
			end
			fam.lastError = ok and "no font object" or tostring(obj):sub(1, 80)
		end
	end
	if not fam.form then fam.disabled = fam.lastError or "the alphabets could not be named" end
	return nil
end

-- Builds or refreshes every font object. `source` is "addon" (the files of Media/Fonts) or "game"; a file that does not
-- load falls back to the game font for that object. Returns the number of objects that use the game font.
function Theme.SetupFonts(source)
	source = source or (ns.Config and ns.Config.db and ns.Config:Get("account.settings.font")) or "addon"
	-- the script of the interface language (SPEC-27 §5, ADR 0045): a non-Latin one uses one font of that script for every
	-- face, whatever `source` says
	local script = ns.Locales and ns.Locales.Script() or "latin"
	-- LANG-46 (review L10N-01): a Russian, Korean or Chinese client gives its names (classes, zones, items, players) in its
	-- own script even when Accord is in a Latin language, and the six faces have no Cyrillic, Hangul or Han: on such a
	-- client every face uses the game's own file, which draws Latin as well
	if script == "latin" and ns.Locales and ns.Locales.ClientTable then
		script = ns.Locales.Script(ns.Locales.ClientTable())
	end
	local byScript = Assets.scriptFonts and Assets.scriptFonts[script] or "addon"
	Theme.fontScript = script
	local fallbacks = 0
	for id, spec in pairs(Theme.fontSpecs) do
		local asset, size = Assets.fonts[spec[1]], Theme.FontSize(spec[2])
		local obj = Theme.fontObjects[id]
		if not obj then
			obj = CreateFont(Theme.FontName(id))
			Theme.fontObjects[id] = obj
		end
		local ok = false
		local status, path
		if byScript ~= "addon" then
			local set, from, file = ns.Locales.ApplyScriptFont(obj, script, size)
			if set then ok, status, path = true, from, file end
		elseif source ~= "game" then
			ok = obj:SetFont(asset.path, size, "") and true or false
			status = ok and "addon" or nil
			path = ok and asset.path or nil
		end
		if not ok then
			path = gameFontPath(asset.fallback)
			obj:SetFont(path, size, "")
			status = "game"
		end
		-- the same file, now for the Latin letters of a family that draws the other alphabets with their own files
		local family = Theme.Family(id, size, path)
		if family then obj:SetFontObject(family) end
		Theme.family.byId[id] = family or nil
		Theme.fontPaths[id] = path
		Theme.fontStatus[id] = status
		if status == "game" then fallbacks = fallbacks + 1 end
	end
	return fallbacks
end

-- The font objects exist before the first text: normally CONFIG_LOADED builds them, but a text made before (or after a
-- failed load) would have no font, and the client refuses SetText on a FontString without one ("Font not set").
local function ensureFonts()
	if next(Theme.fontObjects) == nil then Theme.SetupFonts() end
end
Theme.EnsureFonts = ensureFonts

function Theme.Font(id) ensureFonts() return Theme.fontObjects[Theme.FontId(id)] or Theme.fontObjects.Body end
function Theme.FontName(id) return "AzerothAccordFont" .. id end

-- A FontString of `parent` in font `id` and colour `token` (registered).
function Theme.NewText(parent, id, token, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	ensureFonts()
	fs:SetFontObject(Theme.fontObjects[Theme.FontId(id)] or Theme.fontObjects.Body)
	Theme.Text(fs, token or "text-1")
	-- Chinese has no spaces between words: a text that wraps breaks between two characters (SPEC-27 LANG-62, M23.6). It
	-- matters only where the text wraps (SetWordWrap); a one-line text still ends with the client's dots [verify on Forever]
	if fs.SetNonSpaceWrap and ns.Locales and ns.Locales.NonSpaceWrap and ns.Locales.NonSpaceWrap() then fs:SetNonSpaceWrap(true) end
	return fs
end

-- Draws `fs` with the font of `script` (the name of a language in the Language menu, SPEC-27 LANG-34): the name of
-- Korean is read in Hangul even when Accord is in English. A Latin script, or a client that cannot set the font, gets the
-- face of `id` back, so a row that is reused for another choice never keeps the font of the last one. Returns true when
-- the font of the script was set. The scripts come from Locales.LANGS (one row per language, M23.6 adds its own).
function Theme.SetScriptFont(fs, id, script)
	if script and script ~= "latin" and ns.Locales and ns.Locales.ApplyScriptFont then
		local spec = Theme.fontSpecs[Theme.FontId(id)]
		if ns.Locales.ApplyScriptFont(fs, script, Theme.FontSize(spec and spec[2] or 13)) then return true end
	end
	ensureFonts()
	fs:SetFontObject(Theme.fontObjects[Theme.FontId(id)] or Theme.fontObjects.Body)
	return false
end

-- --- shapes: 9-slice fills, rings, shadows and glows --------------------------------------------------------------------

-- The opacities of control-active as a wash under a text: the chosen row of a Select and the selected text of a field.
Theme.CONTROL_ROW_ALPHA, Theme.CONTROL_SELECTION_ALPHA = 0.24, 0.40

-- The selected text of an edit box in control-active (#437); a client without SetHighlightColor keeps its own.
function Theme.Highlight(edit)
	if not edit.SetHighlightColor then return end
	Theme.Call(edit, function(region, id)
		local r, g, b = Theme.Color("control-active", id)
		region:SetHighlightColor(r, g, b, Theme.CONTROL_SELECTION_ALPHA)
	end)
end

-- --- flat boxes and outlines (ui-style §9.6, #436) --------------------------------------------------------------------

-- A form control is a flat 2D box: a plain square fill and four solid edges, never a 9-slice ring (a soft 1 pt ring
-- lands between pixels at a fractional UI scale: one side sharp, another half gone).

-- A white square of the game: tinted by a token like the addon's own textures.
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- A plain square texture in `token`.
function Theme.Flat(parent, token, layer, alpha)
	local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
	tex:SetTexture(WHITE)
	tex._asset = "flat"
	if token then Theme.Tint(tex, token, alpha) end
	return tex
end

-- `points` as a whole number of physical pixels (at least one) at `frame`'s effective scale, in its units.
function Theme.LineWidth(points, frame)
	local pixel = Theme.PixelSize(frame)
	return math.max(1, math.floor((points or 1) / pixel + 0.5)) * pixel
end

local outlines = setmetatable({}, { __mode = "k" })
local EDGES = { "top", "bottom", "left", "right" }

-- The methods of an outline: it is placed and shown like the one texture it replaces.
local Outline = {}
function Outline:Layout()
	local t = Theme.LineWidth(self.points, self.box)
	if t == self.thickness then return end
	self.thickness = t
	local box, top, bottom, left, right = self.box, self.top, self.bottom, self.left, self.right
	for _, name in ipairs(EDGES) do self[name]:ClearAllPoints() end
	top:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	top:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
	top:SetHeight(t)
	bottom:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
	bottom:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	bottom:SetHeight(t)
	-- the sides stop short of the two lines: a translucent token is never drawn twice at a corner
	left:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -t)
	left:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, t)
	left:SetWidth(t)
	right:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, -t)
	right:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, t)
	right:SetWidth(t)
end
function Outline:SetVertexColor(r, g, b, a)
	self._vertex = { r, g, b, a or 1 }
	for _, name in ipairs(EDGES) do self[name]:SetVertexColor(r, g, b, a or 1) end
end
function Outline:SetAlpha(a)
	self.alpha = a
	for _, name in ipairs(EDGES) do self[name]:SetAlpha(a) end
end
function Outline:GetAlpha() return self.alpha end
function Outline:SetShown(shown)
	self.shown = shown and true or false
	for _, name in ipairs(EDGES) do self[name]:SetShown(self.shown) end
end
function Outline:Show() self:SetShown(true) end
function Outline:Hide() self:SetShown(false) end
function Outline:IsShown() return self.shown end
function Outline:SetAllPoints(region) self.box:SetAllPoints(region) end
function Outline:SetPoint(...) self.box:SetPoint(...) end
function Outline:GetPoint(i) return self.box:GetPoint(i) end
function Outline:ClearAllPoints() self.box:ClearAllPoints() end
function Outline:SetSize(w, h) self.box:SetSize(w, h) end
function Outline:GetWidth() return self.box:GetWidth() end
function Outline:GetHeight() return self.box:GetHeight() end

-- A flat outline of `points` (default 1) in `token` on `parent`: four solid textures on `layer` (default "BORDER"), each
-- a whole number of physical pixels, so the four sides are the same at any UI scale. The caller places it like a texture
-- (SetAllPoints, SetPoint, SetSize). It measures again when it is shown, resized, or Theme.RefreshOutlines runs (a new
-- scale). opts: points, layer, alpha.
function Theme.Outline(parent, token, opts)
	opts = opts or {}
	local o = { points = opts.points or 1, shown = true, alpha = 1, _asset = "outline" }
	for name, fn in pairs(Outline) do o[name] = fn end
	o.box = CreateFrame("Frame", nil, parent)   -- carries the geometry and tells when to measure; draws nothing
	for _, name in ipairs(EDGES) do
		local tex = parent:CreateTexture(nil, opts.layer or "BORDER")
		tex:SetTexture(WHITE)
		Theme.Crisp(tex)
		o[name] = tex
	end
	o.box:SetScript("OnShow", function() o:Layout() end)
	o.box:SetScript("OnSizeChanged", function() o:Layout() end)
	o:Layout()
	outlines[o] = true
	if token then Theme.Tint(o, token, opts.alpha) end
	return o
end

-- A new UI scale, window scale or resolution: every outline measures its pixels again.
function Theme.RefreshOutlines()
	for o in pairs(outlines) do o:Layout() end
end

-- --- the interface size (Settings -> Appearance; ui-style §9.15, issue #457) -------------------------------------------

-- One setting, account.settings.windowScale (80 to 130 %), for everything Accord draws on the screen: the window
-- (UI/Window.lua) and every frame of its own that hangs on UIParent (dialogs, drop-downs, menus, its tooltip, the
-- notices and the floating icons), which register here. A frame inside the window inherits its scale and does not.
Theme.MIN_FONT = 9      -- the smallest text as drawn: points after the interface size
Theme.FIT_MIN = 0.9     -- a dialog too large for the screen shrinks no further than this (10 pt text stays at MIN_FONT)

function Theme.UIScale()
	local cfg = ns.Config
	local v = cfg and cfg.db and tonumber(cfg:Get("account.settings.windowScale"))
	return math.min(130, math.max(80, v or 100)) / 100
end

-- The size of a font object for a text of `size` points: raised so that it is never drawn under MIN_FONT (in quarters
-- of a point). Font objects are shared, so a text outside the scaled frames gets the raised size too.
function Theme.FontSize(size)
	return math.max(size, math.ceil(Theme.MIN_FONT / Theme.UIScale() * 4 - 0.001) / 4)
end

-- `want`, or less when a width x height frame (its own units) would not fit on the screen at that scale; never under
-- FIT_MIN, nor under `want` when the player chose less.
function Theme.FitScale(want, width, height)
	local sw, sh = UIParent and UIParent:GetWidth(), UIParent and UIParent:GetHeight()
	local k = want
	if sw and sw > 0 and width and width > 0 then k = math.min(k, sw / width) end
	if sh and sh > 0 and height and height > 0 then k = math.min(k, sh / height) end
	return math.max(k, math.min(want, Theme.FIT_MIN))
end

local popups = setmetatable({}, { __mode = "k" })   -- frame -> function(frame) -> width, height to keep on screen, or false
local scaleListeners = {}

local function scalePopup(frame)
	local size = popups[frame]
	if size == nil or not frame.SetScale then return false end
	local k = Theme.UIScale()
	if size then k = Theme.FitScale(k, size(frame)) end
	if frame:GetScale() == k then return false end
	frame:SetScale(k)
	return true
end

-- Gives a registered frame its scale again (a popup that opens, or changed size). Does nothing for any other frame.
function Theme.ApplyPopupScale(frame)
	if scalePopup(frame) then Theme.RefreshOutlines() end   -- whole pixels of the new scale (#436)
end

-- `frame` is a child of the screen that follows the interface size from now on. `size` (optional) returns the width and
-- height that have to stay on the screen. Never for a frame of the game (GameTooltip is shared with every addon).
function Theme.ScalePopup(frame, size)
	popups[frame] = size or false
	Theme.ApplyPopupScale(frame)
end

-- fn() runs after the registered frames changed scale: for what places itself in the screen's units.
function Theme.WhenScaled(fn) scaleListeners[#scaleListeners + 1] = fn end

-- Every registered frame, open or not, at the scale of now: after the setting, the UI scale or the resolution changed.
function Theme.Rescale()
	for frame in pairs(popups) do scalePopup(frame) end
	Theme.RefreshOutlines()
	for _, fn in ipairs(scaleListeners) do
		local ok, err = pcall(fn)
		if not ok then
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
		end
	end
end

if CreateFrame then
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("UI_SCALE_CHANGED")
	watch:RegisterEvent("DISPLAY_SIZE_CHANGED")
	watch:SetScript("OnEvent", function() Theme.Rescale() end)
	Theme.scaleWatch = watch
end

local SLICE_STRETCHED = (Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched) or 0

-- A 9-slice texture of the Media sheet `key` on `parent`: white, tinted with `token`.
function Theme.Slice(parent, key, token, layer, alpha)
	local a = Assets.textures[key]
	local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
	tex:SetTexture(a.path)
	if a.slice and tex.SetTextureSliceMargins then
		tex:SetTextureSliceMargins(a.slice, a.slice, a.slice, a.slice)
		if tex.SetTextureSliceMode then tex:SetTextureSliceMode(SLICE_STRETCHED) end
	end
	Theme.Crisp(tex)
	tex._asset = key
	if token then Theme.Tint(tex, token, alpha) end
	return tex
end

local RADII = { [4] = true, [8] = true, [12] = true, [16] = true, [18] = true, [20] = true, [28] = true }

-- The Material 3 shape scale (docs/specs/ui-style.md §9.3, M12.6): shape name -> radius in points. "none" is a plain
-- square texture, "full" the pill. 18 and 20 are not in the scale: they draw the full shape of a control 36 and 40 points
-- high (Widgets.FullRadius, M12.7).
Theme.SHAPES = { none = 0, ["extra-small"] = 4, small = 8, medium = 12, large = 16, ["extra-large"] = 28, full = "full" }

-- The Media key of a shape: Theme.ShapeSlice("large") -> "rr_fill_16", Theme.ShapeSlice("small", "ring") -> "rr_ring_8".
-- `shape` is a name of Theme.SHAPES or a radius (4, 8, 12, 16, 18, 20, 28); kind is "fill" (default) or "ring". "full" is
-- the pill for a fill and has no ring (nil); "none" has no slice (nil: the caller uses a plain texture), nor has an
-- unknown shape.
function Theme.ShapeSlice(shape, kind)
	local r = Theme.SHAPES[shape] or shape
	kind = kind == "ring" and "ring" or "fill"
	if r == "full" then return kind == "fill" and "pill" or nil end
	if not RADII[r] then return nil end
	return "rr_" .. kind .. "_" .. r
end

-- Fill + 1 px ring (+ optional shadow) behind `frame`: returns the table of the regions. opts: radius (4|8|12|16|18|20|28),
-- fill token, border token, shadow (bool), shadowAlpha.
function Theme.Panel(frame, opts)
	opts = opts or {}
	local r = Theme.SHAPES[opts.radius] or opts.radius   -- a radius or an M3 shape name ("medium")
	r = RADII[r] and r or 12
	local p = {}
	if opts.shadow then
		p.shadow = Theme.Slice(frame, "shadow", "scrim", "BACKGROUND", opts.shadowAlpha or 0.6)
		p.shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -24, 16)
		p.shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 24, -32)
		Theme.Call(p.shadow, function(region) region:SetShown(Theme.EffectsOn()) end)   -- "Neon effects: off" is flat
	end
	if opts.fill ~= false then
		p.fill = Theme.Slice(frame, "rr_fill_" .. r, opts.fill or "surface-1", "BACKGROUND")
		p.fill:SetAllPoints(frame)
	end
	if opts.border ~= false then
		p.ring = Theme.Slice(frame, "rr_ring_" .. r, opts.border or "border", "BORDER")
		p.ring:SetAllPoints(frame)
	end
	if opts.highlight then
		-- "on the dark the depth comes from the light": a 1 px line of `highlight` along the top edge, inside the corners
		p.highlight = frame:CreateTexture(nil, "BORDER", nil, 1)
		Theme.Fill(p.highlight, "highlight")
		Theme.Crisp(p.highlight)
		p.highlight:SetPoint("TOPLEFT", frame, "TOPLEFT", r, -1)
		p.highlight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -r, -1)
		p.highlight:SetHeight(Theme.Px(1, frame))
	end
	return p
end

-- What the saved data decides is read when it is loaded (login, /reload) and again when a value changes: the theme at
-- once, the effects (glows, shadows, text glow) at once, the fonts (a new font file is only read when the client starts).
if ns.Bus then
	ns.Bus:On("CONFIG_LOADED", function()
		Theme.Load()
		Theme.SetupFonts()
	end)
	ns.Bus:On("CONFIG_CHANGED", function(path)
		if path == "account.settings.theme" then Theme.Load()
		elseif path == "account.settings.vision" then
			local v = ns.Config:Get("account.settings.vision")
			Theme.ApplyVision(Theme.HasVision(v) and v or Theme.VISION_DEFAULT)
		elseif path == "account.settings.effects" then Theme.Apply()
		elseif path == "account.settings.font" then Theme.SetupFonts() end
	end)
	-- loaded before the window and the views, so the fonts and the popups have the new size when they react
	ns.Bus:On("SETTINGS_CHANGED", function(key)
		if key == "windowScale" then
			Theme.SetupFonts()
			Theme.Rescale()
		end
	end)
end

-- The probes of /accord debug (docs/specs/ui-style.md §7): what the client answered. Nothing here is a verdict: the owner
-- reads the lines in game.
function Theme.Probes()
	local res = {}
	res.scrollBox = _G.CreateScrollBoxListLinearView ~= nil and _G.ScrollUtil ~= nil
	res.dataProvider = _G.CreateDataProvider ~= nil
	local probe = Theme.probeFrame
	if not probe and CreateFrame then
		probe = CreateFrame("Frame")
		Theme.probeFrame = probe
		probe:Hide()
	end
	local tex = probe and probe:CreateTexture(nil, "BACKGROUND")
	res.slicing = tex ~= nil and tex.SetTextureSliceMargins ~= nil
	res.addBlend = tex ~= nil and tex.SetBlendMode ~= nil
	res.spriteSheet = tex ~= nil and tex.SetSpriteSheetCell ~= nil
	res.pixel = Theme.PixelSize()
	res.scale = UIParent and UIParent:GetEffectiveScale() or 1
	local refused = 0
	if tex then
		for _, path in ipairs(Assets.TexturePaths()) do
			tex:SetTexture(path)
			if tex:GetTexture() == nil then refused = refused + 1 end   -- SetTexture answers true for a file that is not there (G11)
		end
	end
	res.texturesRefused = refused
	return res
end

-- What the client does with the family (issue #605), measured on hidden font strings and only when /accord debug asks (it
-- reads the Noto files of the three scripts, which a login does not need to). For a sample of each alphabet: the width in
-- the Body font object (the family), in the file of the script alone and in the Latin face alone. A family that picks the
-- member per letter gives the width of the file and not that of the Latin face; a mixed Latin-and-Cyrillic line measures
-- like its two parts each in its own file.
Theme.ALPHABET_SAMPLES = { cyrillic = "\208\150\208\182\208\144\208\177", hangul = "\237\149\156\234\184\128", han = "\228\184\173\230\150\135" }
function Theme.AlphabetProbe()
	local out = { family = Theme.family.byId.Body ~= nil, rows = {} }
	local probe = Theme.probeFrame
	if not probe and CreateFrame then
		probe = CreateFrame("Frame")
		Theme.probeFrame = probe
		probe:Hide()
	end
	if not probe then return out end
	local function width(configure, text)
		local fs = probe:CreateFontString(nil, "OVERLAY")
		configure(fs)
		fs:SetText(text)
		local w = fs:GetStringWidth()
		fs:SetText("")
		return type(w) == "number" and w or nil
	end
	local body = Theme.Font("Body")
	local size = Theme.FontSize(Theme.fontSpecs.Body[2])
	local latin = Theme.fontPaths.Body or Assets.fonts.text.path
	local function ofObject(fs) fs:SetFontObject(body) end
	local function ofFile(path) return function(fs) fs:SetFont(path, size, "") end end
	local files = { cyrillic = Assets.fonts.notoCyrillic.path, hangul = Assets.fonts.notoHangul.path, han = Assets.fonts.notoHan.path }
	for _, script in ipairs({ "cyrillic", "hangul", "han" }) do
		local text = Theme.ALPHABET_SAMPLES[script]
		local row = { script = script, family = width(ofObject, text), file = width(ofFile(files[script]), text),
			latinOnly = width(ofFile(latin), text) }
		if row.family and row.file and row.latinOnly then
			if math.abs(row.family - row.file) < 0.5 and math.abs(row.family - row.latinOnly) >= 0.5 then row.verdict = "member"
			elseif math.abs(row.family - row.latinOnly) < 0.5 and math.abs(row.family - row.file) >= 0.5 then row.verdict = "latin-face"
			else row.verdict = "unclear" end
		end
		out.rows[#out.rows + 1] = row
	end
	local mixed = "Ab " .. Theme.ALPHABET_SAMPLES.cyrillic
	local whole = width(ofObject, mixed)
	local a, b = width(ofFile(latin), "Ab "), width(ofFile(files.cyrillic), Theme.ALPHABET_SAMPLES.cyrillic)
	out.mixed = { whole = whole, parts = a and b and (a + b) or nil }
	return out
end

-- The line of /accord debug about the font families: made or not, in which form, and what the client drew.
function Theme.AlphabetLine()
	local fam = Theme.family
	local used = 0
	for _ in pairs(fam.byId) do used = used + 1 end
	local line = ("Alphabets: family %s (%s form, %d made, %d of %d faces use it%s)"):format(
		used > 0 and "yes" or "no", fam.form or "-", fam.made, used, (function() local n = 0 for _ in pairs(Theme.fontSpecs) do n = n + 1 end return n end)(),
		fam.disabled and (", not used: " .. fam.disabled) or (type(_G.CreateFontFamily) ~= "function" and ", the client has no CreateFontFamily" or ""))
	if used == 0 then return line end
	local ok, probe = pcall(Theme.AlphabetProbe)
	if not ok then return line .. "; probe failed: " .. tostring(probe):sub(1, 60) end
	local parts = {}
	for _, row in ipairs(probe.rows) do
		parts[#parts + 1] = ("%s %s (family %s, file %s, Latin face %s)"):format(row.script, row.verdict or "?",
			row.family and ("%.1f"):format(row.family) or "-", row.file and ("%.1f"):format(row.file) or "-",
			row.latinOnly and ("%.1f"):format(row.latinOnly) or "-")
	end
	local m = probe.mixed
	parts[#parts + 1] = ("mixed line %s (whole %s, parts %s)"):format(
		m and m.whole and m.parts and (math.abs(m.whole - m.parts) < 0.5 and "per letter" or "not per letter") or "?",
		m and m.whole and ("%.1f"):format(m.whole) or "-", m and m.parts and ("%.1f"):format(m.parts) or "-")
	return line .. "; " .. table.concat(parts, "; ")
end

-- The section "Theme" of /accord debug: the look as saved and what the client answered to the probes (text and numbers only).
local function yesNo(v) return v and "yes" or "no" end
function Theme.DebugLines()
	local fallbacks, total = 0, 0
	for _, status in pairs(Theme.fontStatus) do
		total = total + 1
		if status == "game" then fallbacks = fallbacks + 1 end
	end
	local p = Theme.Probes()
	return {
		("Look: theme %s, effects %s, animations %s, font source %s; %d font object(s), %d use the game's font"):format(
			current, Theme.EffectsOn() and "on" or "off", Theme.AnimationsOn() and "on" or "off",
			(ns.Config and ns.Config.db and ns.Config:Get("account.settings.font")) or "addon", total, fallbacks),
		Theme.AlphabetLine(),
		("Registered regions: %d; repaint failures: %d%s"):format(Theme.Count(), Theme.applyFailures or 0,
			Theme.lastFailure and (" (last: " .. Theme.lastFailure .. ")") or ""),
		("Client: 9-slice %s, blend modes %s, sprite sheets %s, ScrollBox %s, DataProvider %s"):format(yesNo(p.slicing),
			yesNo(p.addBlend), yesNo(p.spriteSheet), yesNo(p.scrollBox), yesNo(p.dataProvider)),
		("Screen: one pixel is %.4f UI units at scale %.2f; textures the client refused: %d"):format(p.pixel, p.scale, p.texturesRefused),
	}
end

if ns.addon and ns.addon.AddDebugSection then
	ns.addon:AddDebugSection("Theme", function() return Theme.DebugLines() end)
end
