-- Assets: the one table of every texture, logo and font file of the addon (docs/specs/ui-style.md §1, §4, §7). Lua 5.1.
-- Adapted from Finland Dragon Credit Points (UI/Assets.lua), same owner, GPL-3.0 (ADR 0021).
-- * tools/check_addon.py reads this file: every path below exists in Media/ and every file of Media/ is listed here
--   (so each path is written out in full, not built from the addon name); the sizes are those of the TGA headers.
-- * All textures are white: the theme tints them (UI/Theme.lua). `slice` is the 9-slice margin in texels.
local ADDON_NAME, ns = ...
ns = ns or {}

local Assets = {}
ns.Assets = Assets
if ns.addon then ns.addon.Assets = Assets end   -- also reachable from tests

Assets.textures = {
	rr_fill_4   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_4.tga",   w = 64,  h = 64,  slice = 4 },
	rr_fill_8   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_8.tga",   w = 64,  h = 64,  slice = 8 },
	rr_fill_12  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_12.tga",  w = 64,  h = 64,  slice = 12 },
	rr_fill_16  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_16.tga",  w = 64,  h = 64,  slice = 16 },
	rr_fill_18  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_18.tga",  w = 64,  h = 64,  slice = 18 },
	rr_fill_20  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_20.tga",  w = 64,  h = 64,  slice = 20 },
	rr_fill_28  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_fill_28.tga",  w = 64,  h = 64,  slice = 28 },
	rr_ring_4   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_4.tga",   w = 64,  h = 64,  slice = 4 },
	rr_ring_8   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_8.tga",   w = 64,  h = 64,  slice = 8 },
	rr_ring_12  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_12.tga",  w = 64,  h = 64,  slice = 12 },
	rr_ring_16  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_16.tga",  w = 64,  h = 64,  slice = 16 },
	rr_ring_18  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_18.tga",  w = 64,  h = 64,  slice = 18 },
	rr_ring_20  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_20.tga",  w = 64,  h = 64,  slice = 20 },
	rr_ring_28  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring_28.tga",  w = 64,  h = 64,  slice = 28 },
	rr_ring2_4  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring2_4.tga",  w = 64,  h = 64,  slice = 4 },
	rr_ring2_16 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\rr_ring2_16.tga", w = 64,  h = 64,  slice = 16 },
	shadow      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\shadow.tga",      w = 128, h = 128, slice = 48 },
	glow_s      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\glow_s.tga",      w = 128, h = 128, slice = 48 },
	glow_l      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\glow_l.tga",      w = 128, h = 128, slice = 56 },
	pill        = { path = "Interface\\AddOns\\AzerothAccord\\Media\\pill.tga",        w = 64,  h = 32,  slice = 16 },
	circle      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\circle.tga",      w = 64,  h = 64 },
	circle_ring_32 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\circle_ring_32.tga", w = 64, h = 64 },
	circle_ring_40 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\circle_ring_40.tga", w = 64, h = 64 },
	blob_radial = { path = "Interface\\AddOns\\AzerothAccord\\Media\\blob_radial.tga", w = 128, h = 128 },
	-- Guild Finder's glossy pill (M20.7, its Media/pill*.tga byte for byte): fill with its shading, the top gloss, the edge
	pill_fill   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\pill_fill.tga",   w = 64,  h = 64 },
	pill_gloss  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\pill_gloss.tga",  w = 64,  h = 64 },
	pill_rim    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\pill_rim.tga",    w = 64,  h = 64 },
	icons       = { path = "Interface\\AddOns\\AzerothAccord\\Media\\symbols.tga",     w = 1024, h = 1024, cell = 48 },
}

-- The addon's logo (the AddOn Compartment icon is the TOC's `## IconTexture`, logo_64) and the logos of the Italian
-- guild NEBULA for the credits (used with the guild's permission, docs/third-party.md): the dark one on the dark themes.
Assets.logos = {
	logo_256     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\logo_256.tga",         w = 256, h = 256 },
	logo_64      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\logo_64.tga",          w = 64,  h = 64 },
	-- the same drawing for the news window (issue #753): a circle with a soft edge in the alpha channel, drawn at 10 %
	logo_news_256 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\logo_news_256.tga",  w = 256, h = 256 },
	-- the Guild Finder artwork (supplied by the owner, issue #529), cut to a circle: the Guilds destination of the
	-- guild-less rail and the guild-less floating icon (UI/FloatIcon.lua; docs/specs/ui-icons.md §5)
	guild_finder_128 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\guild_finder_128.tga", w = 128, h = 128 },
	guild_finder_64  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\guild_finder_64.tga",  w = 64,  h = 64 },
	nebula_dark  = { path = "Interface\\AddOns\\AzerothAccord\\Media\\nebula_dark_256.tga",  w = 256, h = 256 },
	nebula_light = { path = "Interface\\AddOns\\AzerothAccord\\Media\\nebula_light_256.tga", w = 256, h = 256 },
}

-- The icons: Google's Material Symbols Rounded (Apache 2.0, docs/third-party.md) and "dragon" and "bow", our own drawings
-- (GPL-3.0), in one atlas built by tools/make_icons.py, whose lists these three mirror (tools/check_addon.py compares
-- them).
-- Glyphs in the order of the cells, 21 per row: the outlined ones first...
Assets.glyphs = {
	"chevron_right", "check", "close", "south_east", "skull", "shield", "swords", "star",
	"settings", "arrow_upward", "arrow_downward", "lock", "visibility", "fiber_manual_record", "add", "info",
	"warning", "search", "filter_alt", "content_copy", "delete", "edit", "calendar_month", "schedule", "person",
	"group", "crown", "paid", "refresh", "download", "upload", "notifications", "flag", "remove", "diamond",
	"shopping_bag", "menu_book", "link", "arrow_back", "favorite", "home", "groups", "group_add", "construction",
	"account_balance", "celebration", "shield_person", "medical_services", "view_column",
	"push_pin", "campaign",
	"history", "how_to_vote", "account_tree", "person_check",
	"handyman", "gavel", "storefront", "ballot", "grid_view", "quiz", "redeem",
	"person_search", "location_on", "calendar_add_on", "save", "file_export", "upload_file", "select_all",
	"share", "chat", "person_add", "event_available", "help", "event_busy", "done_all",
	"delete_sweep", "manage_search", "open_in_new", "close_fullscreen", "checklist", "list", "school",
	"extension", "emoji_events", "add_circle", "explore", "list_alt", "shopping_cart", "trending_up",
	"volunteer_activism", "person_off", "pending_actions", "timeline", "hourglass_top", "tune", "sensors",
	"switch_account", "inventory_2", "error", "check_circle", "palette", "contacts", "database", "backup",
	"forum", "format_size", "expand_more",
	"group_eye", "group_remove", "person_cancel",
	"bug_report",
	"language",
	"notifications_off",
	"kid_star", "military_tech", "workspace_premium", "heart_broken",
	"add_shopping_cart", "remove_shopping_cart", "shopping_cart_off",
	"dragon", "local_cafe",
	"inbox", "assignment", "receipt_long", "cancel",
	"hub",
	"eco", "back_hand", "savings", "money_bag",
	"build", "park", "apparel", "analytics",
	"send_money",
	"block",
	"show_chart",
	"security", "report", "dangerous", "radio_button_unchecked",
	"swap_vert", "edit_note",
	"lock_open",
	"difference", "key",
	-- what a member plays with, in the Roster's Addon column
	"sports_esports", "mouse",
	-- the attendance of the guild events (M32.8)
	"fact_check", "swap_horiz",
	-- the templates and repeats of the guild events (M32.10)
	"event_repeat", "bookmark",
	-- the month of the guild events (back one month) and the raid groups of a line-up (M32.12a)
	"chevron_left", "view_kanban",
	-- the Roster's Addon column: up to date, not running now (#882)
	"power_settings_new",
	-- the role icons by the talents (M40.1): the caster's wand, and the bow (our own drawing)
	"wand_stars", "bow" }
-- ...then the filled ones, for the icons that show an active state (ui-style.md §9.10).
Assets.filledGlyphs = {
	"home", "groups", "swords", "group_add", "construction", "account_balance", "celebration", "shield_person",
	"settings", "notifications", "group", "favorite", "paid", "flag", "calendar_month", "schedule", "skull",
	"menu_book", "diamond", "crown", "star", "fiber_manual_record", "shield", "medical_services", "person_check",
	"shopping_bag", "info", "refresh",
	"person_search", "location_on", "campaign", "history", "checklist", "list", "school", "extension",
	"emoji_events", "add_circle", "explore", "list_alt", "handyman", "shopping_cart", "trending_up", "storefront",
	"account_tree", "ballot", "volunteer_activism", "grid_view", "quiz", "redeem", "visibility", "person_off",
	"pending_actions", "timeline", "hourglass_top", "tune", "share", "sensors", "switch_account", "inventory_2",
	"person",
	"group_eye", "group_remove", "person_cancel",
	"kid_star", "military_tech", "workspace_premium",
	"dragon", "local_cafe",
	"inbox", "assignment", "receipt_long",
	"forum", "hub", "heart_broken",
	"eco", "back_hand", "savings", "money_bag",
	"build", "park", "apparel", "analytics",
	"send_money",
	"block",
	"show_chart",
	"security",
	"difference", "key",
	"sports_esports", "mouse",
	"fact_check",
	"wand_stars", "bow" }
-- Accord's name of an icon -> the glyph that draws it. A glyph's own name works too ("home", "groups").
Assets.iconNames = {
	chevron = "chevron_right", check = "check", cross = "close", dashed = "south_east", skull = "skull",
	shield = "shield", heal = "medical_services", sword = "swords", star = "star", gear = "settings",
	arrow_up = "arrow_upward", arrow_down = "arrow_downward", lock = "lock", eye = "visibility",
	dot = "fiber_manual_record", plus = "add", info = "info", warn = "warning", search = "search",
	filter = "filter_alt", copy = "content_copy", trash = "delete", edit = "edit", calendar = "calendar_month",
	clock = "schedule", user = "person", users = "group", crown = "crown", coin = "paid", refresh = "refresh",
	download = "download", upload = "upload", bell = "notifications", flag = "flag", minus = "remove",
	gem = "diamond", bag = "shopping_bag", book = "menu_book", link = "link", arrow_left = "arrow_back",
	heart = "favorite", hammer = "construction", role_tank = "shield", role_damage = "swords",
	role_healer = "medical_services", role_caster = "wand_stars", role_ranged = "bow", columns = "view_column" }

-- The one set of role pictures of the addon (ui-style.md §9.10, owner, 2026-11-29): the Roster's three icons of the
-- atlas, always filled. Every place that shows a role asks here (Assets.RoleIcon, RoleText, RoleLabel); no other
-- picture, letter or texture of the game stands for a role.
Assets.roleIcons = { tank = "role_tank", healer = "role_healer", damage = "role_damage" }
-- the ways the data names a role: the Roster's, the season's (melee, ranged), the group finder's letters, FDCP's codes
local ROLE_OF = { tank = "tank", t = "tank", healer = "healer", h = "healer", damage = "damage", d = "damage",
	damager = "damage", dps = "damage", melee = "damage", ranged = "damage" }
-- The five icons a member's talents give (Data/RoleIcons.lua, M40.1): the Roster and the member card only. The three of
-- them that are damage are "damage" everywhere a role is chosen by hand.
Assets.talentIcons = { tank = "role_tank", healer = "role_healer", melee = "role_damage", ranged = "role_ranged",
	caster = "role_caster" }
local ALWAYS_FILLED = {}
for _, name in pairs(Assets.roleIcons) do ALWAYS_FILLED[name] = true end
for _, name in pairs(Assets.talentIcons) do ALWAYS_FILLED[name] = true end

-- Fonts (docs/third-party.md). Orbitron ships whole (it declares a Reserved Font Name): it is used for the title only, in
-- capitals, and has no middle dot or arrow. `fallback` is the game font used when SetFont fails or the player chose the
-- game's fonts ("FRIZQT" for the display face, "STANDARD" for the others).
Assets.fonts = {
	display      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\Orbitron-Bold.ttf",         fallback = "FRIZQT" },
	text         = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\Outfit-Regular.ttf",        fallback = "STANDARD" },
	textMedium   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\Outfit-Medium.ttf",         fallback = "STANDARD" },
	textSemiBold = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\Outfit-SemiBold.ttf",       fallback = "STANDARD" },
	mono         = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\JetBrainsMono-Regular.ttf", fallback = "STANDARD" },
	monoMedium   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\JetBrainsMono-Medium.ttf",  fallback = "STANDARD" },
	-- Cyrillic, Hangul and Han (issue #605, ADR 0045): one weight each, made by tools/make_script_fonts.py
	notoCyrillic = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\NotoSans-Regular.ttf",          fallback = "STANDARD" },
	notoHangul   = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\NotoSansKR-Regular.ttf",        fallback = "STANDARD" },
	notoHan      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\NotoSansSC-Regular.ttf",        fallback = "STANDARD" },
	-- Traditional Chinese (M34.2): Big5 level 1, made by the same tool
	notoHant     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\NotoSansTC-Regular.ttf",        fallback = "STANDARD" },
	-- Japanese (M34.7): kana, JIS X 0208 kanji levels 1 and 2, made by the same tool
	notoJapanese = { path = "Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\NotoSansJP-Regular.ttf",        fallback = "STANDARD" },
}
-- The faces per script of the interface language (SPEC-27 §5, ADR 0045). The six faces above have Latin letters only, so
-- for another script every face is one of the Noto files, which also have Latin letters: "addon" is the faces above,
-- any other value a key of Assets.fonts (Core/Locales.lua ApplyScriptFont).
-- M34 (SPEC-27 §5.4): NotoSans-Regular.ttf also draws Greek, Vietnamese and Latin Extended-A and the Romanian comma letters
-- (checked in Tests/test_fonts.lua), so those scripts use it too. Traditional Chinese has its file since M34.2 and Japanese
-- since M34.7 (`notoHant`, `notoJapanese`), so both are drawable on any client (LANG-42e).
Assets.scriptFonts = { latin = "addon", cyrillic = "notoCyrillic", hangul = "notoHangul", han = "notoHan",
	greek = "notoCyrillic", vietnamese = "notoCyrillic", latinext = "notoCyrillic", hant = "notoHant", japanese = "notoJapanese" }

-- The pieces of the guild emblem drawn by the addon (SPEC-25 §3.5, M20.3): the shield, the six border styles and the eight
-- symbols, copied from Azeroth Guild Finder (Media/, made by its tools/make_media.py), same owner, GPL-3.0 (ADR 0018). White
-- shapes the renderer tints with the emblem's colours (UI/Emblem.lua); Data/TabardParts.lua names them by these keys.
Assets.emblems = {
	emblem_field        = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_field.tga",         w = 128, h = 128 },
	emblem_border_0     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_0.tga",      w = 128, h = 128 },
	emblem_border_1     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_1.tga",      w = 128, h = 128 },
	emblem_border_2     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_2.tga",      w = 128, h = 128 },
	emblem_border_3     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_3.tga",      w = 128, h = 128 },
	emblem_border_4     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_4.tga",      w = 128, h = 128 },
	emblem_border_5     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_border_5.tga",      w = 128, h = 128 },
	emblem_sym_star     = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_star.tga",      w = 64,  h = 64 },
	emblem_sym_star8    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_star8.tga",     w = 64,  h = 64 },
	emblem_sym_sun      = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_sun.tga",       w = 64,  h = 64 },
	emblem_sym_cross    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_cross.tga",     w = 64,  h = 64 },
	emblem_sym_crescent = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_crescent.tga",  w = 64,  h = 64 },
	emblem_sym_sword    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_sword.tga",     w = 64,  h = 64 },
	emblem_sym_crown    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_crown.tga",     w = 64,  h = 64 },
	emblem_sym_tower    = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_sym_tower.tga",     w = 64,  h = 64 },
	-- Guild Finder's gloss and metal frame, for the guild page's large emblem (M20.7; Emblem.Create opts.framed)
	emblem_gloss        = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_gloss.tga",         w = 128, h = 128 },
	emblem_frame        = { path = "Interface\\AddOns\\AzerothAccord\\Media\\emblem_frame.tga",         w = 128, h = 128 },
}

-- The banners of the guild page (M20.7, Data/Banners.lua): Guild Finder's mockup art drawn by tools/make_banners.py, in
-- its own colours (never tinted), opaque.
Assets.banners = {
	banner_1 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_1.tga", w = 512, h = 128 },
	banner_2 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_2.tga", w = 512, h = 128 },
	banner_3 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_3.tga", w = 512, h = 128 },
	banner_4 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_4.tga", w = 512, h = 128 },
	banner_5 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_5.tga", w = 512, h = 128 },
	banner_6 = { path = "Interface\\AddOns\\AzerothAccord\\Media\\banner_6.tga", w = 512, h = 128 },
}

-- The path of a banner by its key ("banner_3"), or nil.
function Assets.Banner(key) local t = Assets.banners[key] return t and t.path or nil end

-- The path of an emblem piece by its key ("emblem_border_2"), or nil.
function Assets.Media(key) local t = Assets.emblems[key] return t and t.path or nil end

-- The logo that goes with a theme's credits: the NEBULA logo for a dark or a light surface.
function Assets.NebulaLogo(dark)
	return dark and Assets.logos.nebula_dark or Assets.logos.nebula_light
end

-- Every file path of the tables, sorted: for the offline check and the probes.
function Assets.AllPaths()
	local out = {}
	for _, group in ipairs({ Assets.textures, Assets.logos, Assets.emblems, Assets.banners, Assets.fonts }) do
		for _, t in pairs(group) do out[#out + 1] = t.path end
	end
	table.sort(out)
	return out
end

-- Every texture file (textures and logos, not fonts): what the probes ask the client to load.
function Assets.TexturePaths()
	local out = {}
	for _, group in ipairs({ Assets.textures, Assets.logos, Assets.emblems, Assets.banners }) do
		for _, t in pairs(group) do out[#out + 1] = t.path end
	end
	table.sort(out)
	return out
end

-- glyph -> its cell (1-based) in the atlas
local outlinedCell, filledCell = {}, {}
for i, glyph in ipairs(Assets.glyphs) do outlinedCell[glyph] = i end
for i, glyph in ipairs(Assets.filledGlyphs) do filledCell[glyph] = #Assets.glyphs + i end

-- Texture coordinates of an icon in the atlas: left, right, top, bottom; nil for an unknown name. `filled` asks for the
-- filled variant; an icon that has none answers with the outlined one. A role icon (role_...) is always the filled one.
function Assets.IconCoords(name, filled)
	local glyph = Assets.iconNames[name] or name
	local i = ((filled or ALWAYS_FILLED[name]) and filledCell[glyph]) or outlinedCell[glyph]
	if not i then return nil end
	local sheet = Assets.textures.icons
	local per = math.floor(sheet.w / sheet.cell)
	local col, row = (i - 1) % per, math.floor((i - 1) / per)
	local sx, sy = sheet.cell / sheet.w, sheet.cell / sheet.h   -- the atlas is wider than it is high
	return col * sx, (col + 1) * sx, row * sy, (row + 1) * sy
end

-- A role's place in a group of the group finder (SPEC-22 §7.4, issue #557): filled, white when free and in the role's
-- colour when taken (View.PaintSlot colours it). Only in a colour-vision mode a free place is outlined, so that the two
-- differ by shape too: the one place where a role's picture is outlined.
function Assets.SetSlotIcon(texture, role, taken)
	local name = Assets.RoleIcon(role)
	if not name then return false end
	if not taken and ns.Theme and ns.Theme.VisionOn() then
		return Assets.SetIcon(texture, Assets.iconNames[name], false)
	end
	return Assets.SetIcon(texture, name, true)
end

-- Shows an icon of the atlas on a texture that holds the atlas. An icon the atlas does not have leaves it empty, never
-- an error (SetTexCoord without numbers is one). Returns true when the icon exists.
function Assets.SetIcon(texture, name, filled)
	local l, r, t, b = Assets.IconCoords(name, filled)
	if not l then
		texture:SetTexCoord(0, 0, 0, 0)
		return false
	end
	texture:SetTexCoord(l, r, t, b)
	return true
end

-- One icon per action, the same wherever the action is (usability pass, 2026-11-30, ui-style §9.10): the icon of a
-- button, by the locale key of its label. A button of a narrow list row keeps its text only. Cancel, Close, Next and
-- Confirm have none.
Assets.ACTIONS = {
	{ "copy", "KEY_ADDRESS" },
	{ "plus", "BANKREQ_NEW NEWS_NEW BRD_NEW BINGO_NEW GOAL_NEW POLL_NEW POLL_ADD_OPTION LEGACY_NEW SANTA_NEW HANDBOOK_NEW TRI_START WISH_ADD BL_NEW TODO_NEW KEY_NEW KEY_MAKE_NOW CW_ADD" },
	{ "calendar_add_on", "EVENTS_CREATE RHE_MAKE" },   -- RHE_MAKE: the paste of Raid-Helper makes an event (M32.11)
	{ "filter_alt", "AHP_FILTER" },   -- the Filter of the Auction house page (M35.7)
	{ "star", "AHP_FAV_ADD AHP_FAV_REMOVE" },   -- its favourites, Accord's own
	{ "download", "AHP_GET" },   -- "Get it": the newer scan of an auction house from the guild (M35.6)
	{ "warning", "WRN_GIVE" },   -- a warning of the guild events (M32.9)
	{ "edit", "NEWS_EDIT GOAL_EDIT BUILDS_EDIT LEGACY_EDIT SANTA_EDIT HANDBOOK_EDIT MEN_EDIT TRI_NOTE_WRITE RALLY_CHANGE LOOT_CHANGE BL_EDIT TODO_EDIT EVT_EDIT RPT_EDIT" },
	{ "trash", "NEWS_REMOVE BUILDS_REMOVE KUDOS_DELETE KUDOS_DELETE_ALL QUIZ_DELETE HANDBOOK_DELETE ONT_DELETE MYCH_DELETE DISC_REMOVE TODO_REMOVE SEC_CLEAR_LABEL GPED_LOGO_REMOVE CW_REMOVE EVT_DELETE RPT_DELETE SET_AH_DELETE" },
	{ "save", "ABS_SAVE BINGO_SAVE_CARD BUILDS_SAVE HANDBOOK_SAVE LEGACY_SAVE MEN_SAVE QUIZ_SAVE SANTA_SAVE SET_SAVE SEASON_SAVE_NOTE BL_SAVE TODO_SAVE SEC_SAVE_LABEL GPED_LOGO_SAVE EVT_SAVE EVL_SAVE" },
	{ "arrow_left", "CARD_BACK RV_BACK HANDBOOK_BACK OPS_BACK DISC_BACK_LATEST APP_BACK EVT_BACK EVL_BACK" },
	{ "file_export", "EXPORT_BUTTON SET_BACKUP_EXPORT" },
	{ "upload_file", "RH_IMPORT_BUTTON SET_BACKUP_IMPORT BK_IMPORT" },
	{ "select_all", "BACKUP_SELECT DIAG_SELECT" },
	{ "share", "RARES_SHARE RARES_SHARE_TARGET BINGO_ASK_YES BL_SHARE" },
	{ "copy", "EVT_DUPLICATE" },
	{ "event_repeat", "RPT_NEW_REPEAT RPT_GO_ON" },   -- a repeat of the guild events (M32.10)
	{ "link", "RH_MATCH" },   -- a Discord name matched to a member by hand (M32.11)
	{ "bookmark", "RPT_NEW_TEMPLATE EVT_AS_TEMPLATE" },   -- a template of the guild events (M32.10)
	{ "lock_open", "EVT_REOPEN" },
	{ "lock", "BL_ONLY_ME EVT_CLOSE_SIGNUPS" },
	{ "chat", "NEW_WHISPER" },
	{ "event_available", "RALLY_COMING" },
	{ "event_busy", "RALLY_NOT_COMING" },
	{ "open_in_new", "FDCP_OPEN POP_OUT OPS_OPEN_GUILD TRK_OPEN REV_OPEN RN_OPEN" },
	{ "close_fullscreen", "POP_IN" },
	{ "how_to_vote", "POLL_VOTE" },
	-- the quick actions of the Action Center (issue #490) say what their page's button says
	{ "person_check", "GRP_ACCEPT ORD_DO_ACCEPT EVI_INVITE" },   -- EVI_INVITE: invite the line-up of a guild event (M32.12a)
	{ "view_kanban", "EVI_ARRANGE" },   -- set the raid groups from the line-up (M32.12a)
	{ "chevron_left", "EVM_PREV" },   -- the month before (M32.12a)
	{ "chevron_right", "EVM_NEXT" },   -- the month after
	{ "done_all", "ORD_DO_HANDED" },
	{ "check", "ORD_DO_RECEIVED AUC_DO_CONFIRM REV_KEEP REV_ACCEPT KEY_USE EVA_CONFIRM" },
	{ "gavel", "AUC_DO_SELL" },
	{ "ballot", "ACT_OPEN_POLL" },
	{ "check", "OPS_MARK_DONE SANTA_MARK TRI_PASSED SEASON_SAVE BANKREQ_APPROVE APP_SEND" },
	{ "delete", "GBL_TAKE_OFF" },   -- an officer takes a note off the guild's blacklist (M33.3)
	-- the buttons of a bank request's row (owner, 2026-11-30)
	{ "cancel", "BANKREQ_CANCEL APP_WITHDRAW KEY_TAKE_BACK GBL_TAKE_BACK EVT_CANCEL_EVENT RPT_END" },
	{ "chat", "APPDESK_WHISPER APPDESK_REPLY_SEND" },
	{ "group_add", "APPDESK_INVITE EVT_MAKE_GROUP" },
	{ "forum", "APPDESK_REPLY" },
	{ "close", "APPDESK_DECLINE" },
	{ "inventory_2", "APPDESK_ARCHIVE APPDESK_UNARCHIVE" },
	{ "block", "APPDESK_BLOCK" },
	{ "person_off", "APPDESK_UNBLOCK" },
	{ "assignment", "BANKREQ_ASK APP_APPLY" },
	{ "inbox", "BANKREQ_GO_INBOX" },
	{ "done_all", "NOTICE_MARK_ALL NEWS_MARK_ALL HANDBOOK_MARK_ALL BANKREQ_FULFILL" },
	{ "delete_sweep", "NOTICE_CLEAR EVL_CLEAR" },
	-- the shopping list: add to it, take out of it, empty it (owner, 2026-11-30)
	{ "add_shopping_cart", "SHOP_ADD_TO_LIST SHOP_ADD LVL_ADD_STEP LVL_ADD_ROUTE" },
	{ "remove_shopping_cart", "SHOP_REMOVE" },
	{ "shopping_cart_off", "SHOP_CLEAR" },
	{ "handyman", "ORD_MAKE ORD_PLACE BRD_HELP CR_REQUEST" },
	-- the filter chips: with an icon a chip shows no check, the filled icon and the fill say it is on
	{ "sensors", "FILTER_ONLINE CR_ONLINE_ONLY" },
	{ "search", "CAT_SEARCH_ALL" },
	{ "switch_account", "FILTER_GROUPED" },
	{ "person", "BANKREQ_ONLY_MINE KEY_IS_MINE" },
	{ "inventory_2", "BANKREQ_SHOW_CLOSED ORD_SHOW_CLOSED TODO_SHOW_DONE" },
	{ "location_on", "RALLY_CALL" },
	{ "campaign", "SHOP_ASK_GUILD RECRUIT_BUTTON RN_SHOW EVTF_PUBLISH" },
	{ "account_balance", "SHOP_ASK_BANK" },
	{ "manage_search", "SHOP_SCAN" },
	{ "gavel", "AUC_START_BUTTON" },
	{ "flag", "GOAL_CREATE" },
	{ "heart", "KUDOS_LIKE" },
	{ "group_eye", "QUESTS_FIND_GROUP" },
	{ "refresh", "TIERS_RESET COLUMNS_RESET SET_TOAST_RESET SET_RESTORE GRP_UPDATE DISC_F_RESET APP_SEND_AGAIN ROSTER_CLEAR PAGE_REFRESH FOREIGN_AGAIN EVL_RESTORE EVA_RESTORE" },
	{ "person_search", "DISC_ASK_TARGET APP_ASK_NOW" },
	{ "download", "DISC_LOAD_FULL" },
	{ "eye", "HANDBOOK_PREVIEW OPS_REVIEW MYCH_SHOW MYCH_SHOW_HIDDEN" },
	{ "person_off", "MYCH_HIDE MEN_REMOVE BL_REMOVE" },
	-- the private blacklist (M19.10): the menu of a player and the member card
	{ "block", "BL_ADD" },
	{ "history", "HANDBOOK_REVISIONS" },
	{ "tune", "INA_TIERS LVL_OPTIONS" },
	{ "fact_check", "OFF_PAGE_ATTENDANCE" },   -- the button of an event's card (M32.8)
	{ "users", "HANDBOOK_WRITERS NEWS_WRITERS EVT_RANKS EVL_TITLE" },
	{ "book", "RAID_LOOT_PAGE CAT_BUTTON RV_CAT_ALL" },
	{ "shopping_cart", "SHOP_TITLE" },
	{ "cross", "DEMO_EXIT BANKREQ_REJECT TRI_FAILED REV_REFUSE" },
	{ "school", "MEN_OFFER" },
	{ "star", "SET_MAIN_CHOOSE" },
	{ "bell", "SET_TOAST_SAMPLE" },
	{ "account_tree", "BUILDS_USE_MINE" },
}
local actionIcon = {}
for _, entry in ipairs(Assets.ACTIONS) do
	for key in entry[2]:gmatch("[A-Z0-9_]+") do actionIcon[key] = entry[1] end
end

-- The icon of the action whose label is L[key]; nil for a button without one.
function Assets.ActionIcon(key) return actionIcon[key] end

-- An icon as an inline texture escape for a text ("|T...|t"), `size` points high (default 14); "" for an unknown name.
-- `filled` as in IconCoords; `red`, `green`, `blue` (0..1) tint it, without them it is white like the atlas.
function Assets.IconText(name, size, filled, red, green, blue)
	local l, r, t, b = Assets.IconCoords(name, filled)
	if not l then return "" end
	local sheet = Assets.textures.icons
	size = size or 14
	local tint = ""
	if red then
		local function byte(v) return math.floor(v * 255 + 0.5) end
		tint = (":%d:%d:%d"):format(byte(red), byte(green), byte(blue))
	end
	return ("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d%s|t"):format(sheet.path, size, size, sheet.w, sheet.h,
		l * sheet.w, r * sheet.w, t * sheet.h, b * sheet.h, tint)
end

-- An icon inside a text in the colour of the text on a surface (text-1 of the current theme): filled, or outlined with
-- `outlined`. An icon without a tint is white, which the light theme cannot show: every inline icon of a view asks here.
function Assets.SurfaceIconText(name, size, outlined)
	local filled = not outlined
	if not ns.Theme then return Assets.IconText(name, size, filled) end
	local r, g, b = ns.Theme.Color("text-1")
	return Assets.IconText(name, size, filled, r, g, b)
end

-- The icon name of a role, however it is named ("tank", "h", "ranged", "DAMAGER"...); nil for anything else.
function Assets.RoleIcon(role)
	local known = type(role) == "string" and ROLE_OF[role:lower()]
	return known and Assets.roleIcons[known] or nil
end

-- The game's own role colours, those of its Looking For Group role buttons (issue #382, owner: not theme tokens): blue
-- tank, green healer, red damage. Never the only cue: the role's icon is always drawn with them.
Assets.ROLE_COLORS = { tank = { 0.20, 0.48, 0.92 }, healer = { 0.18, 0.68, 0.30 }, damage = { 0.86, 0.22, 0.20 } }

-- r, g, b of a role however it is named; nil for anything else.
function Assets.RoleColor(role)
	local known = type(role) == "string" and ROLE_OF[role:lower()]
	local c = known and Assets.ROLE_COLORS[known]
	if not c then return nil end
	return c[1], c[2], c[3]
end

-- The role's icon inside a text, on-surface; "" for an unknown role.
function Assets.RoleText(role, size)
	local name = Assets.RoleIcon(role)
	return name and Assets.SurfaceIconText(name, size) or ""
end

-- `text` with the role's icon before it; `text` alone for an unknown role.
function Assets.RoleLabel(role, text, size)
	local picture = Assets.RoleText(role, size)
	if picture == "" then return text end
	return picture .. " " .. text
end
