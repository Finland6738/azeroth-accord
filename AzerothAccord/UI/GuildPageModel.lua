-- GuildPageModel: what the guild page shows, as plain Lua, no frames (M20.7; SPEC-25 §9.2, §11; DIS-06). Lua 5.1.
-- Ported from Azeroth Guild Finder (UI/GuildPageModel.lua: View, Flow, Stack, Columns), same owner, GPL-3.0 (ADR 0018).
-- The page is Guild Finder's (two pages, the banner with the "Looking for" card over it, About, Activity, Members,
-- Requirements); only the colours are Accord's (owner, 2026-12-02). What it shows is what Accord's page showed (M20.5):
-- the same sections of the answer, the same checks against the character, never a whisper, never a member's name, no
-- "How applying works" (Guild Finder's contact rows with Whisper are not ported).
-- Built from the answer only: card = ProfileEditorModel.Card(answer), p = the answer's public profile.
--
--   Model.View(card, p, ctx)  -> view | nil (no card). ctx: viewer = "outsider" (default) | "member", player
--                                (DiscoverModel.Player()), now, got (when the answer was received), unconfirmed, offset
--     view = { name, emb, logo? (the custom logo's code, #401), sub, unconfirmed?, tags = { { id, text, kind, tip } }, contact? = { link }, footer, received?,
--              banner (Banners.Index(p.bg): nil = the default), looking?, about?, activity?, members?, requirements?,
--              raids? (#399), numbers? (#400) }
--   The badges of the activities have the colour of their kind and the icon of the glossary (#397: no numbers, the first
--   one is the most important), Members a bar per class (#397), Looking for the recruitment badge and the icons of the
--   wanted specs (#395).
--   Model.Flow(widths, width, gap, rowH, rowGap [, align]) -> positions { { x, y } }, height
--   Model.Stack(heights, gap) -> ys, total          (the zero heights take no gap)
--   Model.Columns(left, right, gap) -> ly, ry, height
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.GuildPageModel, ns.modules = Model, ns.modules or {}
ns.modules.GuildPageModel = Model

local type, ipairs, pairs, tostring, floor, max = type, ipairs, pairs, tostring, math.floor, math.max
local concat = table.concat

local function E() return ns.ProfileEnums end
local function PM() return ns.ProfileEditorModel end
local function DM() return ns.DiscoverModel end
local function tr(key) return ns.L and ns.L[key] or key end

Model.ROLE_ICON = { [1] = "role_tank", [2] = "role_healer", [4] = "role_damage", [8] = "role_damage" }   -- Q164
Model.GROUP_ICON = { tank = "role_tank", healer = "role_healer", damage = "role_damage" }

-- The icon of each activity (#397, docs/specs/ui-icons.md `activity`): the glossary's word for the same thing.
Model.ACTIVITY_ICONS = { raids = "dragon", dungeons = "skull", leveling = "trending_up", questing = "explore",
	battlegrounds = "swords", worldpvp = "swords", professions = "construction", trading = "storefront",
	collecting = "diamond", roleplay = "celebration", social = "forum", events = "calendar_month", housing = "home" }
-- The colour of each kind of activity (#397, SPEC-10 Q245): theme tokens of every theme, the word and the icon with it.
Model.KIND_TOKEN = { pve = "graph-6", pvp = "graph-1", economy = "graph-2", social = "graph-8" }
-- The icon of each activity number (#400).
Model.NUMBER_ICONS = { dn = "skull", bg = "swords", pk = "swords", qt = "explore", gr = "group" }

-- A role mask as the three roles of the page (#395): Tank, Healer, DPS (Melee and Ranged together).
local function roles(mask)
	local out = {}
	for _, g in ipairs(E().ROLE_GROUPS) do
		if E().MaskAnd(mask or 0, g.mask) > 0 then
			out[#out + 1] = { bit = g.mask, key = g.key, icon = Model.GROUP_ICON[g.key], label = tr("GPED_ROLE_" .. g.key:upper()) }
		end
	end
	return out
end

-- The left page: the identity, the tags, the contact, the dates.
local function left(view, card, p, ctx, outsider)
	view.name = (card.name and card.name ~= "") and card.name or tr("GPED_GUILD_NAME_UNKNOWN")
	view.emb, view.sub, view.logo = card.emb, card.sub, card.logo
	if outsider and ctx.unconfirmed then view.unconfirmed = tr("DISC_UNCONFIRMED_LINE") end
	local tags = {}
	for _, i in ipairs(card.langIds or {}) do
		tags[#tags + 1] = { id = "lang" .. i, text = E().LanguageLabel(i), kind = "lang", tip = card.langNames }
	end
	if card.faction then
		tags[#tags + 1] = { id = "faction", kind = card.faction == "Horde" and "horde" or "alliance",
			text = card.faction == "Horde" and tr("GPED_FACTION_HORDE") or tr("GPED_FACTION_ALLIANCE") }
	end
	if card.pace then tags[#tags + 1] = { id = "pace", text = card.pace, kind = "pace", tip = card.paceTip } end
	for _, t in ipairs(tags) do t.text = ns.Normalize.Upper(t.text or "") end
	view.tags = tags
	if card.contact then view.contact = { link = card.contact.link } end
	local dates = {}
	if card.listed then dates[#dates + 1] = tr("GPED_LISTED_SINCE"):format(PM().DayText(card.listed)) end
	if card.updated then dates[#dates + 1] = tr("GPED_UPDATED"):format(PM().AgeText(max(0, (ctx.now or card.updated) - card.updated))) end
	view.footer = concat(dates, " · ")
	if outsider and type(ctx.got) == "number" and ctx.now then
		view.received = tr("DISC_RECEIVED"):format(PM().AgeText(max(0, ctx.now - ctx.got)))
	end
end

-- The "Looking for" card: the status, "they are looking for your class", the class boxes with their roles, the legend.
local function looking(card, p, ctx, outsider)
	local lk = card.looking
	if not lk then return nil end
	local badge = lk.badge or {}
	local out = { status = { text = lk.status, open = lk.open, tone = badge.tone, icon = badge.icon, key = badge.key },
		classes = {}, newb = lk.newb and tr("GPED_NEWB_YES") or nil }
	local player = ctx.player or {}
	local wanted = outsider and DM().WantedRoles(p, player) or 0
	if wanted > 0 then
		local names = {}
		for _, bit in ipairs(E().RoleList(wanted)) do names[#names + 1] = E().RoleLabel(bit) end
		out.wantsYou = tr("DISC_WANTS_YOU"):format(E().ClassLabel(player.classID) or "?", concat(names, ", "))
	end
	local seen = {}
	for _, c in ipairs(lk.classes) do
		local mask = (type(p.want) == "table" and p.want[c.id]) or 0
		local list = roles(mask)
		local specs = {}
		for _, sp in ipairs(c.specs or {}) do
			specs[#specs + 1] = { key = sp.key, tree = sp.tree, file = sp.file, role = sp.role, name = sp.name,
				tip = sp.name .. " · " .. tr("GPED_ROLE_" .. sp.role:upper()) }
		end
		out.classes[#out.classes + 1] = { id = c.id, file = c.file, name = c.name, any = c.id == 0, roles = list, specs = specs }
		for _, r in ipairs(list) do seen[r.key] = true end
	end
	out.none = #out.classes == 0
	out.legend = {}
	for _, g in ipairs(E().ROLE_GROUPS) do
		if seen[g.key] then
			out.legend[#out.legend + 1] = { bit = g.mask, key = g.key, icon = Model.GROUP_ICON[g.key], label = tr("GPED_ROLE_" .. g.key:upper()) }
		end
	end
	return out
end

local function activity(card, p, ctx)
	local a = card.activity
	if not a then return nil end
	local out = { acts = {}, time = a.time, utc = a.utc, allDay = p.t0 ~= nil and p.t0 == p.t1 }
	if card.pace then out.pace = { text = ns.Normalize.Upper(card.pace), tip = card.paceTip } end
	for i, id in ipairs(p.tags or {}) do
		local key = E().ActivityKey(id)
		local kind = key and E().ACTIVITY_KIND[key] or "pve"
		out.acts[#out.acts + 1] = { n = i, id = id, key = key, text = a.tags[i] or E().ActivityLabel(id) or "", kind = kind,
			icon = key and Model.ACTIVITY_ICONS[key] or nil, token = Model.KIND_TOKEN[kind], first = i == 1,
			tip = { a.tags[i] or "", tr("GPAGE_KIND_" .. kind:upper()) } }
	end
	if card.pace and type(p.pace) == "number" then out.pace.level = p.pace end
	local days = PM().ToLocal(p.days, p.t0, p.t1, ctx.offset or PM().LocalOffset())
	out.days = type(days) == "number" and days or 0
	out.dayLabels = {}
	for d = 1, 7 do out.dayLabels[d] = { text = PM().DayShort(d), tip = PM().DayLong(d), on = floor(out.days / 2 ^ (d - 1)) % 2 == 1 } end
	return out
end

-- Members (#397): the four numbers and a bar per class of the active characters, in the game's class order (every
-- class, an empty one as a stub), each bar scaled to the largest; the tooltip "Hunter: 12 active characters (17 %)".
local function members(card, ctx)
	local m = card.members
	if not m then return nil end
	local out = { active = m.active, total = m.total, max = m.max, mix = {}, bars = {} }
	if m.uniqueLo then
		out.unique = m.uniqueLo == m.uniqueHi and tostring(m.uniqueLo) or (m.uniqueLo .. "–" .. tostring(m.uniqueHi))
	end
	local sum, most, byFile = 0, 0, {}
	for _, c in ipairs(m.classes or {}) do
		sum = sum + (c.n or 0)
		most = max(most, c.n or 0)
		if c.file then byFile[c.file] = c end
	end
	for _, c in ipairs(m.classes or {}) do
		if sum > 0 and (c.n or 0) > 0 then
			out.mix[#out.mix + 1] = { id = c.id, file = c.file, name = c.name, n = c.n, fraction = c.n / sum }
		end
	end
	local order = ns.Specs and ns.Specs.ORDER or {}
	for _, file in ipairs(order) do
		local c = byFile[file]
		local id
		for cid, row in pairs(E().CLASS_ROLES) do if row.key == file then id = cid end end
		local faction = card.faction
		if c or not (id and faction and not E().ClassInFaction(id, faction)) then
			local n = c and c.n or 0
			local name = c and c.name or (id and E().ClassLabel(id)) or file
			local pct = sum > 0 and floor(n * 100 / sum + 0.5) or 0
			out.bars[#out.bars + 1] = { file = file, id = id, name = name, n = n, height = most > 0 and n / most or 0,
				tip = { name, tr("GPAGE_MEM_BAR_TIP"):format(n, pct) } }
		end
	end
	out.legend = tr("GPAGE_MEM_BARS")
	return out
end

-- Raid progress (#399): a row per raid, the latest content first; the bosses with the day of the first kill.
local function raids(card, ctx)
	local r = card.raids
	if not r then return nil end
	local RP = ns.RaidProgress
	local out = { rows = {} }
	local function dayText(day) return day and PM().WholeDayText(RP.TimeOf(day)) or nil end
	for _, row in ipairs(r.rows) do
		local bosses = {}
		for _, b in ipairs(row.bosses) do
			bosses[#bosses + 1] = b.day and tr("GPAGE_RAID_BOSS_KILLED"):format(b.name, dayText(b.day), b.w or 0)
				or tr("GPAGE_RAID_BOSS_OPEN"):format(b.name)
		end
		out.rows[#out.rows + 1] = { map = row.map, name = row.name, killed = row.killed, total = row.total, done = row.done,
			text = tr("GPAGE_RAID_COUNT"):format(row.killed, row.total), fraction = row.total > 0 and row.killed / row.total or 0,
			first = dayText(row.first), tip = bosses }
	end
	if r.newest and ctx.now then
		out.last = tr("GPAGE_RAID_LAST"):format(dayText(r.newest))
	end
	out.source = tr("GPAGE_RAID_SOURCE")
	return out
end

-- The activity numbers (#400): a tile per counter, the last 7 days large and the total small, and where they come from.
local function numbers(card)
	local n = card.numbers
	if not n then return nil end
	local GA = ns.GuildActivity
	local out = { tiles = {} }
	for i, key in ipairs(GA and GA.KEYS or {}) do
		out.tiles[#out.tiles + 1] = { key = key, icon = Model.NUMBER_ICONS[key], label = tr("GPAGE_NUM_" .. key:upper()),
			week = n.week[i] or 0, total = n.total[i] or 0, totalText = tr("GPAGE_NUM_TOTAL"):format(n.total[i] or 0),
			tip = { tr("GPAGE_NUM_" .. key:upper()), tr("GPAGE_NUM_TIP_" .. key:upper()) } }
	end
	out.source = tr("GPAGE_NUM_SOURCE"):format(n.sources or 0,
		PM().WholeDayText(ns.RaidProgress and ns.RaidProgress.TimeOf(n.since or 0) or nil))
	return out
end

-- Requirements: the level and the item level, checked against the character for an outsider (✓ and ✗ with a word, never
-- the colour alone, SPEC-25 §11), and the note.
local function requirements(card, p, ctx, outsider)
	local r = card.requirements
	if not r then return nil end
	local player = ctx.player or {}
	local checks = outsider and DM().Requirements(p, player) or {}
	local out = { items = {} }
	local function item(id, text, ok, mine, youKey)
		local row = { id = id, text = text }
		if outsider then
			row.ok = ok
			if ok == true then row.word = tr("DISC_REQ_MET") elseif ok == false then row.word = tr("DISC_REQ_NOT_MET") end
			if mine then row.you = tr(youKey):format(mine) end
		end
		out.items[#out.items + 1] = row
	end
	if r.level then item("minL", tr("GPED_REQ_LEVEL"):format(r.level), checks.levelOk, player.level, "DISC_REQ_YOU_LEVEL") end
	if r.itemLevel then item("minI", tr("GPED_REQ_ILVL"):format(r.itemLevel), checks.ilvlOk, player.ilvl, "DISC_REQ_YOU_ILVL") end
	if r.note and r.note ~= "" then out.note = r.note end
	if #out.items == 0 and not out.note then return nil end
	return out
end

function Model.View(card, p, ctx)
	if type(card) ~= "table" then return nil end
	p = type(p) == "table" and p or {}
	ctx = ctx or {}
	local outsider = ctx.viewer ~= "member"
	local view = { viewer = outsider and "outsider" or "member" }
	left(view, card, p, ctx, outsider)
	view.banner = ns.Banners and ns.Banners.Index(p.bg) or nil
	view.looking = looking(card, p, ctx, outsider)
	if card.about then view.about = { text = card.about.desc } end
	view.activity = activity(card, p, ctx)
	view.members = members(card, ctx)
	view.requirements = requirements(card, p, ctx, outsider)
	view.raids = raids(card, ctx)
	view.numbers = numbers(card)
	return view
end

---------------------------------------------------------------------------------------------------------------------
-- Layout helpers (Guild Finder's)
---------------------------------------------------------------------------------------------------------------------
-- Items of `widths` in rows of at most `width`; align "center" centres each row. Returns { { x, y } }, the height.
function Model.Flow(widths, width, gap, rowH, rowGap, align)
	local pos, rows, row = {}, {}, { w = 0, items = {} }
	for i, w in ipairs(widths) do
		if #row.items > 0 and row.w + gap + w > width then
			rows[#rows + 1] = row
			row = { w = 0, items = {} }
		end
		row.w = row.w + (#row.items > 0 and gap or 0) + w
		row.items[#row.items + 1] = i
	end
	if #row.items > 0 then rows[#rows + 1] = row end
	for r, rw in ipairs(rows) do
		local x = align == "center" and floor((width - rw.w) / 2) or 0
		for _, i in ipairs(rw.items) do
			pos[i] = { x = max(0, x), y = (r - 1) * (rowH + rowGap) }
			x = x + widths[i] + gap
		end
	end
	return pos, #rows > 0 and (#rows * rowH + (#rows - 1) * rowGap) or 0
end

function Model.Stack(heights, gap)
	local ys, y, any = {}, 0, false
	for i, h in ipairs(heights) do
		if h > 0 and any then y = y + gap end
		ys[i] = y
		if h > 0 then y, any = y + h, true end
	end
	return ys, y
end

function Model.Columns(leftH, rightH, gap)
	local ly, lh = Model.Stack(leftH, gap)
	local ry, rh = Model.Stack(rightH, gap)
	return ly, ry, max(lh, rh)
end

if ns.addon then ns.addon.GuildPageModel = Model end
