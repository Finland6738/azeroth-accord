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
--     view = { name, emb, sub, unconfirmed?, tags = { { id, text, kind, tip } }, contact? = { link }, footer, received?,
--              banner (Banners.Index(p.bg): nil = the default), looking?, about?, activity?, members?, requirements? }
--   Model.Flow(widths, width, gap, rowH, rowGap [, align]) -> positions { { x, y } }, height
--   Model.Stack(heights, gap) -> ys, total          (the zero heights take no gap)
--   Model.Columns(left, right, gap) -> ly, ry, height
local ADDON_NAME, ns = ...
ns = ns or {}
local Model = {}
ns.GuildPageModel, ns.modules = Model, ns.modules or {}
ns.modules.GuildPageModel = Model

local type, ipairs, tostring, floor, max = type, ipairs, tostring, math.floor, math.max
local concat = table.concat

local function E() return ns.ProfileEnums end
local function PM() return ns.ProfileEditorModel end
local function DM() return ns.DiscoverModel end
local function tr(key) return ns.L and ns.L[key] or key end

Model.ROLE_ICON = { [1] = "role_tank", [2] = "role_healer", [4] = "role_damage", [8] = "role_damage" }   -- Q164

local function roles(mask)
	local out = {}
	for _, bit in ipairs(E().RoleList(mask or 0)) do
		out[#out + 1] = { bit = bit, icon = Model.ROLE_ICON[bit], label = E().RoleLabel(bit) }
	end
	return out
end

-- The left page: the identity, the tags, the contact, the dates.
local function left(view, card, p, ctx, outsider)
	view.name = (card.name and card.name ~= "") and card.name or tr("GPED_GUILD_NAME_UNKNOWN")
	view.emb, view.sub = card.emb, card.sub
	if outsider and ctx.unconfirmed then view.unconfirmed = tr("DISC_UNCONFIRMED_LINE") end
	local tags = {}
	if p.lang1 then
		tags[#tags + 1] = { id = "lang" .. p.lang1, text = E().LanguageLabel(p.lang1), kind = "lang", tip = card.langNames }
		for i = 1, E().LANGUAGE_COUNT do
			if i ~= p.lang1 and type(p.lang) == "number" and floor(p.lang / E().LanguageBit(i)) % 2 == 1 then
				tags[#tags + 1] = { id = "lang" .. i, text = E().LanguageLabel(i), kind = "lang", tip = card.langNames }
			end
		end
	end
	if card.faction then
		tags[#tags + 1] = { id = "faction", kind = card.faction == "Horde" and "horde" or "alliance",
			text = card.faction == "Horde" and tr("GPED_FACTION_HORDE") or tr("GPED_FACTION_ALLIANCE") }
	end
	if card.pace then tags[#tags + 1] = { id = "pace", text = card.pace, kind = "pace", tip = card.paceTip } end
	for _, t in ipairs(tags) do t.text = (t.text or ""):upper() end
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
	local out = { status = { text = lk.status, open = lk.open }, classes = {}, newb = lk.newb and tr("GPED_NEWB_YES") or nil }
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
		out.classes[#out.classes + 1] = { id = c.id, file = c.file, name = c.name, any = c.id == 0, roles = list }
		for _, r in ipairs(list) do seen[r.bit] = true end
	end
	out.none = #out.classes == 0
	out.legend = {}
	for _, r in ipairs(E().ROLES) do
		if seen[r.bit] then out.legend[#out.legend + 1] = { bit = r.bit, icon = Model.ROLE_ICON[r.bit], label = E().RoleLabel(r.bit) } end
	end
	return out
end

local function activity(card, p, ctx)
	local a = card.activity
	if not a then return nil end
	local out = { acts = {}, time = a.time, utc = a.utc, allDay = p.t0 ~= nil and p.t0 == p.t1 }
	if card.pace then out.pace = { text = card.pace:upper(), tip = card.paceTip } end
	for i, text in ipairs(a.tags or {}) do out.acts[i] = { n = i, text = text } end
	local days = PM().ToLocal(p.days, p.t0, p.t1, ctx.offset or PM().LocalOffset())
	out.days = type(days) == "number" and days or 0
	out.dayLabels = {}
	for d = 1, 7 do out.dayLabels[d] = { text = PM().DayShort(d), tip = PM().DayLong(d), on = floor(out.days / 2 ^ (d - 1)) % 2 == 1 } end
	return out
end

local function members(card)
	local m = card.members
	if not m then return nil end
	local out = { active = m.active, total = m.total, max = m.max, mix = {} }
	if m.uniqueLo then
		out.unique = m.uniqueLo == m.uniqueHi and tostring(m.uniqueLo) or (m.uniqueLo .. "–" .. tostring(m.uniqueHi))
	end
	local sum = 0
	for _, c in ipairs(m.classes or {}) do sum = sum + (c.n or 0) end
	for _, c in ipairs(m.classes or {}) do
		if sum > 0 and (c.n or 0) > 0 then
			out.mix[#out.mix + 1] = { id = c.id, file = c.file, name = c.name, n = c.n, fraction = c.n / sum }
		end
	end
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
	view.members = members(card)
	view.requirements = requirements(card, p, ctx, outsider)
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
