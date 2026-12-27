-- BuildsShell: the Builds destination of the rail and what its five pages share (M18.8; SPEC-24 §2; ui-style §9.11).
-- Lua 5.1.
--
-- The destination `build` (Shell.DESTINATIONS) has five pages, each a view of the shell: Builds (`build`,
-- UI/BuildsOverview.lua), Talent trees
-- (`talents`, UI/TalentsPage.lua), Equipment (`gear`, UI/Gear.lua), Stats (`stats`, UI/Stats.lua) and Guides (`guides`,
-- UI/Guides.lua). The pages that have no
-- step yet say what is coming. All of them share one choice, kept for the session (never saved): the class, the content
-- and the spec. Every page draws the same chrome with BuildsShell.Chrome:
--   * the class list at the left (Widgets.SideMenu, 188 wide): one row per class in the order of Specs.ORDER, with the
--     client's class icon and the name in the class colour, the number of builds at the right; the classes with nothing
--     written are dim but clickable. In the narrow guild panel and under 700 points it is a menu (Widgets.Select);
--   * the content chips: Raid, PvP, Questing, and Dungeons only while the class chosen has a `dungeon` build (Q112);
--   * the spec chips, with the client's spec icon; on the Guides page also "All specs" (opts.allSpecs, SPEC-24 §2.3):
--     its choice (`pick.all`) is kept beside the spec, which the other pages go on showing.
-- At the start: the character's class, Raid, and the character's spec (the tree with the most points) while it has a
-- build there, else the first spec that has one. Until the player chooses, the default follows the data that arrives.
-- Everything shows only with the switch `buildkit` on and the guild's builds on (Builds.Enabled).
--
--   BuildsShell.On()                  the destination shows
--   BuildsShell:Pick()                the choice now: cls, ctx, spec (defaults applied)
--   BuildsShell:SetClass(cls), :SetContext(ctx), :SetSpec(spec)   a choice of the player (BUILDS_PICK_CHANGED);
--                                     :SetSpec("ALL") chooses All specs (pick.all), another spec clears it
--   BuildsShell.Contexts(cls)         the content chips of a class: { "raid", "pvp", "level" [, "dungeon"] }
--   BuildsShell.ClassItems()          the rows of the class list
--   BuildsShell.ClassArt(cls)         the client's class icon: { atlas } or { texture, coords }, or nil
--   BuildsShell.Chrome(f, opts)       builds the shared chrome on a page; f.chrome:Layout() -> x, y, width, height of
--                                     the room left for the page; opts.specs (false: no spec chips)
--   BuildsShell.PAGES                 the five pages: id, icon, label key, order, the key of the empty text
--   BuildsShell:SetSearch(text)       the search box of the page bar (#421), shared by the five pages and kept when the
--                                     player changes page; BuildsShell.OnSearch is the handler the pages register
--   BuildsShell.Index()               what each class, spec and content holds, as terms to search: class, spec and
--                                     content names and, of the builds, talents (spells), the equipment's items, the
--                                     stats, the guides' titles and the authors; built once and again only when the
--                                     builds change (BUILDS_CHANGED, BUILDKIT_CHANGED, GUILD_CHANGED), not per key
--   BuildsShell.Find(text)            { entries = { ["CLS:spec:ctx"] = { why = { "Talent: X", ... } } }, classes = { cls = n },
--                                     specs = { ["CLS:spec"] = true }, total, text }, or nil while the text is empty;
--                                     every word of the text must be found in the terms of the entry
--   The class menu then lists the classes with a match (the number of matches at the right), the spec rows the specs
--   with one in the content chosen (a tip says why), the overview the cards of those specs with the reason under the
--   name, and a line over the page says when nothing matches.
local ADDON_NAME, ns = ...
ns = ns or {}
local BS = {}
ns.BuildsShell, ns.modules = BS, ns.modules or {}
ns.modules.BuildsShell = BS

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs, pairs, type, max, floor = ipairs, pairs, type, math.max, math.floor

BS.MENU_WIDTH = 188
BS.NARROW_WIDTH = 700        -- a page narrower than this shows the classes in a menu
BS.GAP = 12                  -- between the class list and the page
BS.CHIPS_HEIGHT = 32
BS.ROW_GAP = 8
BS.SELECT_WIDTH = 180
BS.CONTEXTS = { "raid", "pvp", "level" }   -- the contents offered (owner's decision 2, SPEC-24 §4.1)
BS.CLASS_FILE = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"   -- [verify] with CLASS_ICON_TCOORDS

BS.PAGES = {
	{ id = "build", icon = "build", label = "VIEW_BK_BUILDS", order = 57.1 },   -- UI/BuildsOverview.lua (M18.13)
	{ id = "talents", icon = "park", label = "VIEW_BK_TALENTS", order = 57.2 },
	{ id = "gear", icon = "apparel", label = "VIEW_BK_GEAR", order = 57.3 },   -- UI/Gear.lua (M18.10)
	{ id = "stats", icon = "analytics", label = "VIEW_BK_STATS", order = 57.4 },   -- UI/Stats.lua (M18.11)
	{ id = "guides", icon = "school", label = "VIEW_BK_GUIDES", order = 57.5 },   -- UI/Guides.lua (M18.12)
}

local function B() return ns.Builds end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function BS.On()
	return ns.Features ~= nil and ns.Features.On("buildkit") and B() ~= nil and B().Enabled() == true
end

local function className(cls) return ns.Roster and ns.Roster.ClassName(cls) or cls end
BS.ClassName = className

function BS.ContextName(ctx)
	if ctx == "level" then return L["BK_CTX_QUESTING"] end
	return L["BUILDS_CTX_" .. ctx:upper()]
end

---------------------------------------------------------------------------------------------------------------------
-- The choice
---------------------------------------------------------------------------------------------------------------------
BS.pick = { cls = nil, ctx = nil, spec = nil, picked = false, mine = nil, all = false }
BS.ALL_SPECS = "ALL"

local function ownClass()
	local cls = ns.Compat and ns.Compat.Player.ClassFile() or nil
	if ns.Specs.Known(cls) then return cls end
	return "WARRIOR"
end

-- The character's spec: the tree with the most points, read from the client (read only), or false.
local function ownSpec()
	if not ns.TalentShape then return false end
	local trees, shape = ns.TalentShape.Mine()
	if not trees then return false end
	local best, most = nil, 0
	for t, ranks in ipairs(trees) do
		local n = 0
		for _, r in pairs(ranks) do n = n + r end
		if n > most then best, most = t, n end
	end
	local row = best and ns.Specs.Of(shape.cls)[best]
	return row and row.spec or false
end

local function count(filter) return B() and B():Count(filter) or 0 end

-- The content chips of a class: Raid, PvP, Questing, and Dungeons while the class has a dungeon build.
function BS.Contexts(cls)
	local out = {}
	for i, ctx in ipairs(BS.CONTEXTS) do out[i] = ctx end
	if count({ cls = cls, ctx = "dungeon" }) > 0 then out[#out + 1] = "dungeon" end
	return out
end

local function offered(cls, ctx)
	for _, c in ipairs(BS.Contexts(cls)) do if c == ctx then return true end end
	return false
end

-- The spec of a class to show in a content: `prefer` while it has a build there, else the first that has one, else
-- `prefer` or the first spec.
local function specFor(cls, ctx, prefer)
	local specs = ns.Specs.BuildOf(cls)
	if prefer and count({ cls = cls, ctx = ctx, spec = prefer }) > 0 then return prefer end
	for _, row in ipairs(specs) do
		if count({ cls = cls, ctx = ctx, spec = row.spec }) > 0 then return row.spec end
	end
	return prefer or (specs[1] and specs[1].spec)
end

local function knownSpec(cls, spec)
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do if row.spec == spec then return true end end
	return false
end

-- The choice now, the defaults applied: until the player chooses they follow the data.
function BS:Pick()
	local p = self.pick
	if not p.picked then
		p.cls = ownClass()
		p.ctx = p.ctx or "raid"
		if p.mine == nil then p.mine = ownSpec() end
		local mine = p.mine and knownSpec(p.cls, p.mine) and p.mine or nil
		p.spec = specFor(p.cls, p.ctx, mine)
	end
	if not offered(p.cls, p.ctx) then p.ctx = "raid" end
	if not knownSpec(p.cls, p.spec) then p.spec = specFor(p.cls, p.ctx, nil) end
	return p
end

local function chose(self)
	self.pick.picked = true
	emit("BUILDS_PICK_CHANGED")
end

function BS:SetClass(cls)
	if not ns.Specs.Known(cls) then return false end
	local p = self:Pick()
	p.cls = cls
	if not offered(cls, p.ctx) then p.ctx = "raid" end
	p.spec = specFor(cls, p.ctx, cls == ownClass() and p.mine or nil)
	chose(self)
	return true
end

function BS:SetContext(ctx)
	local p = self:Pick()
	if not offered(p.cls, ctx) then return false end
	p.ctx = ctx
	-- the spec stays while it has a build in the new content, else the first that has one
	p.spec = specFor(p.cls, ctx, p.spec)
	chose(self)
	return true
end

function BS:SetSpec(spec)
	local p = self:Pick()
	if spec == BS.ALL_SPECS then
		p.all = true
		chose(self)
		return true
	end
	if not knownSpec(p.cls, spec) then return false end
	p.spec, p.all = spec, false
	chose(self)
	return true
end

-- The whole choice at once (the editor of M18.9 shows the build it saved): false for a class or spec not known.
function BS:SetAll(cls, ctx, spec)
	if not (ns.Specs.Known(cls) and knownSpec(cls, spec)) then return false end
	local p = self:Pick()
	p.cls, p.ctx, p.spec = cls, ctx, spec
	chose(self)
	return true
end

-- A new guild, a new session of the choice.
function BS:Reset()
	self.pick = { cls = nil, ctx = nil, spec = nil, picked = false, mine = nil, all = false }
end

---------------------------------------------------------------------------------------------------------------------
-- The search (#421)
---------------------------------------------------------------------------------------------------------------------
BS.search = ""
BS.WHY_MAX = 3              -- the reasons written under a match
BS.REINDEX_AFTER = 5        -- seconds before names the client had not loaded yet are looked up again
BS.ALL_CONTEXTS = { "raid", "pvp", "level", "dungeon" }

local function lower(text) return tostring(text or ""):lower() end

local function authorName(rec)
	return rec and rec.author and ns.Handbook and ns.Handbook.NameOf and ns.Handbook.NameOf(rec.author) or nil
end

-- The names of the talents of a decoded build, from the client's spells; `pending` when the client has not loaded one.
local function talentTerms(add, cls, rec)
	local TC, TS, Spell = ns.TalentCode, ns.TalentShape, ns.Compat and ns.Compat.Spell
	if not (TC and TS and Spell and type(rec.code) == "string") then return false end
	local build = TC.Decode(rec.code)
	local shape = build and TS.Of(cls)
	if not (shape and shape.print == build.print) then return false end
	local pending = false
	for t, ranks in pairs(build.trees) do
		for pos, rank in pairs(ranks) do
			local talent = shape.trees[t] and shape.trees[t][pos]
			if rank > 0 and talent and talent.spell then
				local info = Spell.Info(talent.spell)
				if info then add("BK_WHY_TALENT", info.name) else pending = true end
			end
		end
	end
	return pending
end

local function entryTerms(cls, spec, ctx)
	local terms, pending = {}, false
	local function add(key, text)
		if type(text) == "string" and text ~= "" then terms[#terms + 1] = { key = key, text = text, low = lower(text) } end
	end
	local any = false
	if B() then
		for _, rec in ipairs(B():List({ cls = cls, spec = spec, ctx = ctx })) do
			any = true
			add("BK_WHY_TITLE", rec.title)
			add("BK_WHY_AUTHOR", authorName(rec))
			if talentTerms(add, cls, rec) then pending = true end
		end
	end
	local BK = ns.BuildKit
	if BK then
		local gear = ctx ~= "dungeon" and BK:Gear(cls, spec, ctx) or nil
		if gear then
			any = true
			add("BK_WHY_AUTHOR", authorName(gear.rec))
			for _, e in pairs(gear.slots) do
				for _, id in ipairs({ e.item, unpack(e.alts or {}) }) do
					local info = ns.Compat and ns.Compat.Item.Info(id)
					if info then add("BK_WHY_ITEM", info.name) else pending = true end
				end
			end
		end
		local prio = ctx ~= "dungeon" and BK:Prio(cls, spec, ctx) or nil
		if prio then
			any = true
			add("BK_WHY_AUTHOR", authorName(prio))
			for _, row in ipairs(prio.rows or {}) do add("BK_WHY_STAT", BK.StatName(row.key)) end
		end
		for _, g in ipairs(BK:Guides({ cls = cls, spec = spec, ctx = ctx })) do
			any = true
			add("BK_WHY_GUIDE", g.title)
			add("BK_WHY_AUTHOR", authorName(g))
		end
	end
	if not any then return nil end
	-- the names that need no tag: the class, the spec and the content
	add(nil, className(cls))
	add(nil, ns.Specs.Name(spec))
	add(nil, BS.ContextName(ctx))
	return terms, pending
end

local function now() return ns.Compat and ns.Compat.Now and ns.Compat.Now() or (GetTime and GetTime()) or 0 end

-- The index: { entries = { { cls, spec, ctx, terms } }, at, pending }.
function BS.Index()
	local held = BS.index
	if held and not (held.pending and now() - held.at >= BS.REINDEX_AFTER) then return held end
	local index = { entries = {}, at = now(), pending = false }
	if ns.Specs then
		for _, cls in ipairs(ns.Specs.ORDER) do
			for _, row in ipairs(ns.Specs.BuildOf(cls)) do
				for _, ctx in ipairs(BS.ALL_CONTEXTS) do
					local terms, pending = entryTerms(cls, row.spec, ctx)
					if terms then
						index.entries[#index.entries + 1] = { cls = cls, spec = row.spec, ctx = ctx, terms = terms }
						if pending then index.pending = true end
					end
				end
			end
		end
	end
	BS.index, BS.found = index, nil
	return index
end

local function words(text)
	local out = {}
	for w in lower(text):gmatch("%S+") do out[#out + 1] = w end
	return out
end

-- The matches of `text`: every word must be in one term of the entry; the tagged terms found are the reasons.
function BS.Find(text)
	local list = words(text)
	if #list == 0 then return nil end
	local index = BS.Index()
	local key = table.concat(list, " ")
	if BS.found and BS.found.text == key and BS.found.index == index then return BS.found end
	local found = { text = key, index = index, entries = {}, classes = {}, specs = {}, total = 0 }
	for _, e in ipairs(index.entries) do
		local why, ok = {}, true
		for _, w in ipairs(list) do
			local hit
			for _, term in ipairs(e.terms) do
				if term.low:find(w, 1, true) then
					hit = hit or term
					if term.key then hit = term break end
				end
			end
			if not hit then ok = false break end
			if hit.key then
				local line = L[hit.key]:format(hit.text)
				local seen = false
				for _, x in ipairs(why) do if x == line then seen = true end end
				if not seen and #why < BS.WHY_MAX then why[#why + 1] = line end
			end
		end
		if ok then
			found.entries[e.cls .. ":" .. e.spec .. ":" .. e.ctx] = { why = why }
			found.classes[e.cls] = (found.classes[e.cls] or 0) + 1
			found.specs[e.cls .. ":" .. e.spec] = true
			found.total = found.total + 1
		end
	end
	BS.found = found
	return found
end

-- The reasons a spec matches in the content chosen: { "Talent: X", ... } (empty while not searching).
function BS.WhyOf(cls, spec, ctx)
	local found = BS.Find(BS.search)
	local hit = found and found.entries[cls .. ":" .. spec .. ":" .. ctx]
	return hit and hit.why or {}
end

-- The text of the search box: the same for the five pages, kept when the player changes page.
function BS:SetSearch(text)
	text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
	if text == self.search then return end
	self.search = text
	emit("BUILDS_PICK_CHANGED")
end
function BS.OnSearch(text) BS:SetSearch(text) end

local function changedIndex() BS.index, BS.found = nil, nil end

---------------------------------------------------------------------------------------------------------------------
-- The client's pictures (SPEC-24 §3.1): never shipped
---------------------------------------------------------------------------------------------------------------------
-- The class icon of the game: its atlas "classicon-<class>" [verify], else the class sheet of the character creation
-- with the game's coordinates (CLASS_ICON_TCOORDS) [verify], else nil (Accord's own icon).
function BS.ClassArt(cls)
	if type(cls) ~= "string" then return nil end
	local atlas = "classicon-" .. cls:lower()
	if ns.Compat.HasAtlas(atlas) then return { atlas = atlas } end
	local coords = type(CLASS_ICON_TCOORDS) == "table" and CLASS_ICON_TCOORDS[cls] or nil
	if type(coords) == "table" and #coords == 4 then return { texture = BS.CLASS_FILE, coords = coords } end
	return nil
end

-- The icon of each talent tree, as the game's talent frame shows it, in the tree order of Data/Specs.lua: the same for
-- every class, not only the player's (the client gives only its own, and not always the right one: owner, 2026-12-01).
-- Files of the game's Interface\Icons [verify in game].
BS.SPEC_ICONS = {
	WARRIOR = { "Ability_Rogue_Eviscerate", "Ability_Warrior_InnerRage", "INV_Shield_06" },
	PALADIN = { "Spell_Holy_HolyBolt", "Spell_Holy_DevotionAura", "Spell_Holy_AuraOfLight" },
	HUNTER = { "Ability_Hunter_BeastTaming", "Ability_Marksmanship", "Ability_Hunter_SwiftStrike" },
	ROGUE = { "Ability_Rogue_Eviscerate", "Ability_BackStab", "Ability_Stealth" },
	PRIEST = { "Spell_Holy_WordFortitude", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowWordPain" },
	SHAMAN = { "Spell_Nature_Lightning", "Spell_Nature_LightningShield", "Spell_Nature_MagicImmunity" },
	MAGE = { "Spell_Holy_MagicalSentry", "Spell_Fire_FireBolt02", "Spell_Frost_FrostBolt02" },
	WARLOCK = { "Spell_Shadow_DeathCoil", "Spell_Shadow_Metamorphosis", "Spell_Shadow_RainOfFire" },
	DRUID = { "Spell_Nature_StarFall", "Ability_Druid_CatForm", "Spell_Nature_HealingTouch" },
}
-- The builds' own specs (Specs.BUILD_EXTRA): the icon the owner chose for each (2026-12-01) [verify in game].
BS.EXTRA_ICONS = { GUARDIAN = "Ability_Racial_BearForm", SMITER = "Spell_Holy_HolySmite", SHOCKADIN = "Spell_Holy_SearingLight" }

-- The icon of the tree `t` (1..3) of a class, or of the build spec `spec` when it is one of the builds' own: the
-- table's, else the client's, else nil (Accord's own icon).
function BS.SpecIcon(cls, t, spec)
	if spec and BS.EXTRA_ICONS[spec] then return "Interface\\Icons\\" .. BS.EXTRA_ICONS[spec] end
	local list = type(cls) == "string" and BS.SPEC_ICONS[cls] or nil
	local file = list and type(t) == "number" and list[t] or nil
	if file then return "Interface\\Icons\\" .. file end
	local info = ns.TalentShape and ns.TalentShape.SpecInfo and ns.TalentShape.SpecInfo(cls, t) or nil
	return info and info.icon or nil
end

local function classRGB(cls)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
	if type(c) == "table" and c.r then return { c.r, c.g, c.b } end
	return nil
end

function BS.ClassItems()
	local out = {}
	local found = BS.Find(BS.search)
	if found and found.total == 0 then found = nil end   -- nothing matches: all the classes stay, a line says so
	for _, cls in ipairs(ns.Specs.ORDER) do
		local n = found and (found.classes[cls] or 0) or count({ cls = cls })
		if not found or n > 0 then
			local art = BS.ClassArt(cls)
			out[#out + 1] = { id = cls, text = className(cls), icon = "person", atlas = art and art.atlas,
				texture = art and art.texture, coords = art and art.coords, note = n > 0 and tostring(n) or "",
				rgb = classRGB(cls), tip = { className(cls), L["BK_CLASS_COUNT"]:format(n) } }
		end
	end
	return out
end

-- The icon before each content's name (owner, 2026-12-01).
BS.CONTEXT_ICONS = { raid = "dragon", pvp = "swords", level = "explore", dungeon = "skull" }

local function contextItems(cls)
	local out = {}
	for _, ctx in ipairs(BS.Contexts(cls)) do
		out[#out + 1] = { id = ctx, text = BS.ContextName(ctx), icon = BS.CONTEXT_ICONS[ctx] }
	end
	return out
end

local function specItems(cls, all)
	local out = {}
	if all then out[1] = { id = BS.ALL_SPECS, text = L["BK_ALL_SPECS"] } end
	local found = BS.Find(BS.search)
	if found and found.total == 0 then found = nil end
	for _, row in ipairs(ns.Specs.BuildOf(cls)) do
		if not found or found.specs[cls .. ":" .. row.spec] then
			out[#out + 1] = { id = row.spec, text = ns.Specs.Name(row.spec), texture = BS.SpecIcon(cls, row.tree, row.spec) }
		end
	end
	return out
end

BS.SPEC_PREFIX = "spec:"   -- the id of a spec's row in the class menu
BS.SPEC_INDENT = 16

-- The tooltip of a spec row: its name and, while searching, why it matches in the content chosen.
function BS.SpecTip(cls, s)
	local tip = { s.text }
	if s.id ~= BS.ALL_SPECS then
		for _, line in ipairs(BS.WhyOf(cls, s.id, BS:Pick().ctx)) do tip[#tip + 1] = line end
	end
	return tip
end

-- The class menu (owner, 2026-12-01): the classes in their colour with their coloured icon; the chosen class opens
-- its specs under it (with "All specs" first on the Guides page), so the page has no spec chips. `specs` false: the
-- classes only (the overview). The open class is the active row; the chosen spec has `picked` (teal name), and every
-- spec row has the teal wash under the mouse (#443). Returns the items and the active id.
function BS.MenuItems(specs, all)
	local p = BS:Pick()
	local out = {}
	local chosen = (all and p.all) and BS.ALL_SPECS or p.spec
	for _, item in ipairs(BS.ClassItems()) do
		out[#out + 1] = item
		if specs and item.id == p.cls then
			for _, s in ipairs(specItems(p.cls, all)) do
				-- a compact child row (#372): lower, a small icon and a smaller name, under its class
				out[#out + 1] = { id = BS.SPEC_PREFIX .. s.id, text = s.text, texture = s.texture,
					indent = BS.SPEC_INDENT, compact = true, tip = BS.SpecTip(p.cls, s),
					keep = true, tint = true, picked = s.id == chosen }
			end
		end
	end
	return out, p.cls
end

-- The classes as the rows of the menu of pages under the open Builds page (issue #879; Shell:RegisterView `sections`): the
-- same rows as the class list (class picture, name in the class colour, count of builds), and the open class. The specs
-- stay the chips of the page (BS.Chrome) while the classes are in that menu.
function BS.Sections()
	return BS.ClassItems(), BS:Pick().cls
end

-- A click in the class menu: a class, or a spec of the open class.
function BS.MenuSelect(id)
	local spec = type(id) == "string" and id:sub(1, #BS.SPEC_PREFIX) == BS.SPEC_PREFIX and id:sub(#BS.SPEC_PREFIX + 1)
	if spec then return BS:SetSpec(spec) end
	return BS:SetClass(id)
end

---------------------------------------------------------------------------------------------------------------------
-- The chrome of a page
---------------------------------------------------------------------------------------------------------------------
-- True while the page shows the classes in a menu: the guild window's panel, or a page under 700 points.
function BS.Narrow(width)
	local content = ns.Shell and ns.Shell.content
	return (content ~= nil and content.mode == "tab") or (width or 0) < BS.NARROW_WIDTH
end

local function pageSize(f)
	local w, h = f:GetWidth() or 0, f:GetHeight() or 0
	if w < 200 then w = 900 end
	if h < 200 then h = 520 end
	return w, h
end

function BS.Chrome(f, opts)
	opts = opts or {}
	local c = { frame = f, specs = opts.specs ~= false, allSpecs = opts.allSpecs == true }
	c.menu = Widgets.SideMenu(f, BS.MenuSelect, { width = BS.MENU_WIDTH, scroll = true })
	c.select = Widgets.Select(f, { width = BS.SELECT_WIDTH, onSelect = function(cls) BS:SetClass(cls) end })
	c.context = Widgets.ChipRow(f, function(ctx) BS:SetContext(ctx) end)
	c.spec = Widgets.ChipRow(f, function(spec) BS:SetSpec(spec) end)
	if not c.specs then c.spec:Hide() end
	c.none = Widgets.Text(f, "Body", "text-3", "LEFT")
	c.none:SetWordWrap(false)

	-- Places everything for the page's size and the choice now; returns the room left: x, y, width, height.
	function c:Layout()
		local p = BS:Pick()
		local width, height = pageSize(f)
		-- the pages at the side: the classes are rows of the menu of pages (BS.Sections), the page has no list of its own
		local side = ns.Shell ~= nil and ns.Shell.MenuAtSide()
		local narrow = BS.Narrow(width) and not side
		self.narrow, self.side = narrow, side == true
		local x, y = 0, 0
		self.menu:SetShown(not narrow and not side)
		self.select:SetShown(narrow)
		if narrow then
			local choices = {}
			for _, item in ipairs(BS.ClassItems()) do
				choices[#choices + 1] = { id = item.id, text = item.text, classFile = item.id }
			end
			self.select:SetChoices(choices)
			self.select:Select(p.cls, true)
			self.select:ClearAllPoints()
			self.select:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			y = BS.CHIPS_HEIGHT + BS.ROW_GAP
		elseif not side then
			self.menu:ClearAllPoints()
			self.menu:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			self.menu:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
			self.menu:SetItems(BS.MenuItems(self.specs, self.allSpecs))
			x = (self.menu:GetWidth() or BS.MENU_WIDTH) + BS.GAP
		end
		local room = width - x
		local function row(bar, items, active)
			bar:SetItems(items, active)
			local shown = {}
			for _, chip in ipairs(bar.buttons) do if chip:IsShown() then shown[#shown + 1] = chip end end
			local h = max(BS.CHIPS_HEIGHT, Widgets.Flow(bar, shown, room, BS.CHIPS_HEIGHT, 8))
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
			bar:SetSize(room, h)
			y = y + h + BS.ROW_GAP
		end
		row(self.context, contextItems(p.cls), p.ctx)
		self.spec:SetShown(self.specs and (narrow or side))
		if self.specs and (narrow or side) then   -- the class menu is hidden or in the menu of pages: the specs are chips
			row(self.spec, specItems(p.cls, self.allSpecs), (self.allSpecs and p.all) and BS.ALL_SPECS or p.spec)
		end
		-- the search found nothing: a line over the page says so (the classes and the page stay)
		local found = BS.Find(BS.search)
		local nothing = found ~= nil and found.total == 0
		self.none:SetShown(nothing)
		if nothing then
			self.none:ClearAllPoints()
			self.none:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
			self.none:SetWidth(max(60, room))
			self.none:SetText(L["BK_SEARCH_NONE"]:format(BS.search))
			y = y + 24
		end
		return x, y, room, max(1, height - y)
	end

	f.chrome = c
	return c
end

---------------------------------------------------------------------------------------------------------------------
-- The pages that have no step yet: the chrome and what is coming
---------------------------------------------------------------------------------------------------------------------
local function soonPage(page)
	return function(f)
		local c = BS.Chrome(f, { specs = page.id ~= "build" })
		f.emptyIcon = Widgets.Icon(f, page.icon, 32, "text-3", "ARTWORK")
		f.empty = Widgets.Text(f, "Body", "text-2", "CENTER")
		f.empty:SetText(L[page.soon])
		f.empty:SetWordWrap(true)
		local function refresh()
			if not BS.On() then return end
			local x, y, w = c:Layout()
			f.emptyIcon:ClearAllPoints()
			f.emptyIcon:SetPoint("TOP", f, "TOPLEFT", x + floor(w / 2), -y - 40)
			f.empty:ClearAllPoints()
			f.empty:SetPoint("TOP", f.emptyIcon, "BOTTOM", 0, -12)
			f.empty:SetWidth(max(200, w - 48))
		end
		f.refresh = refresh
		f:SetScript("OnShow", refresh)
		f:SetScript("OnSizeChanged", function() if f:IsVisible() then refresh() end end)
		refresh()
	end
end

-- Redraws the pages on screen (the choice or the data changed).
function BS:Changed()
	for _, page in ipairs(BS.PAGES) do
		local view = ns.Shell and ns.Shell.views[page.id]
		local f = view and view.frame
		if f and f:IsVisible() and f.refresh then
			f.refresh()
			if ns.Shell then ns.Shell:SectionsChanged(page.id) end   -- the classes in the menu of pages (#879)
		end
	end
end

if ns.Shell then
	for _, page in ipairs(BS.PAGES) do
		if page.soon then
			ns.Shell:RegisterView(page.id, { label = L[page.label], order = page.order, dest = "build", visible = BS.On,
				search = true, onSearch = BS.OnSearch, build = soonPage(page),
				sections = BS.Sections, showSection = function(id) return BS:SetClass(id) end })
		end
	end
end

if ns.addon then
	ns.addon.BuildsShell = BS
	if ns.Bus then
		local function changed() BS:Changed() end
		ns.Bus:On("BUILDS_PICK_CHANGED", changed)
		ns.Bus:On("BUILDS_CHANGED", function() changedIndex() changed() end)
		ns.Bus:On("BUILDKIT_CHANGED", function() changedIndex() changed() end)
		ns.Bus:On("GUILD_CHANGED", function()
			changedIndex()
			BS.search = ""
			BS:Reset()
			changed()
		end)
	end
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
-- A notice of a build, gear set or guide (Data/BuildKit.lua): its class, content and spec are chosen, then its page opens.
ns.Pages.Register("build", function(view, id, kind, cls, spec, ctx)
	local BS, BK = ns.BuildsShell, ns.BuildKit
	if BS and cls then
		if spec == BK.ALL_SPECS then
			BS:SetClass(cls)
			BS:SetSpec(BK.ALL_SPECS)
		else
			BS:SetAll(cls, ctx ~= "all" and ctx or BS:Pick().ctx, spec)
		end
		if kind == "guide" and ns.GuidesView then ns.GuidesView.selected = id end
		if not kind and ns.TalentsView then ns.TalentsView.chosen = id end
	end
	if view and ns.Shell then return ns.Shell:OpenView(view) and true or false end
	return false
end)
