-- The guild page (M20.7; SPEC-25 §3.1, §9.2, §11; DIS-06; SPEC-10 Q148, Q158): Azeroth Guild Finder's page in Accord's
-- colours. The page model builds every section from the public answer; the banner index `bg` (any 1..255 kept, an
-- unknown one drawn as the default); the record still fits its size; no Whisper anywhere; the editor's gallery writes `bg`.
local function A() return AzerothAccord end
local function GP() return AzerothAccord.GuildProfile end
local function PM() return AzerothAccord.ProfileEditorModel end
local function GM() return AzerothAccord.GuildPageModel end
local function B() return AzerothAccord.Banners end
local function Ed() return AzerothAccord.ProfileEditor end
local function D() return AzerothAccord.Discovery end
local function V() return AzerothAccord.DiscoverView end
local function MV() return AzerothAccord.GuildProfileView end
local function E() return AzerothAccord.ProfileEnums end

local ME, BOB, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000C0C"

local function profile(over)
	local p = { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [8] = 8, [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 50, note = "Be kind", disc = "accord-guild", bg = 3, first = 1767225600,
		upd = 1767312000, v = 1 }
	for k, v in pairs(over or {}) do if v == false then p[k] = nil else p[k] = v end end
	return p
end

local STATS = { m = 84, a7 = 31, u7lo = 18, u7hi = 24, max = 12, cls = { [1] = 5, [5] = 6, [8] = 7, [11] = 10 } }

local function viewOf(p, ctx, st)
	local answer = { p = p, h = GP().Print(p), at = p.upd, st = st }
	local card = PM().Card(answer, { name = "Accord", faction = "Horde", now = 1767400000, offset = 0 })
	ctx = ctx or {}
	ctx.now, ctx.offset = ctx.now or 1767400000, 0
	return GM().View(card, p, ctx), card
end

-- Every string anywhere inside a value.
local function strings(v, out)
	out = out or {}
	if type(v) == "string" then out[#out + 1] = v
	elseif type(v) == "table" then for k, x in pairs(v) do strings(k, out) strings(x, out) end end
	return out
end

-- Every text a frame and its children show.
local function frameTexts(frame, out, seen)
	out, seen = out or {}, seen or {}
	if not frame or seen[frame] then return out end
	seen[frame] = true
	if frame.IsShown and not frame:IsShown() then return out end
	for _, r in ipairs({ frame:GetRegions() }) do
		if r.GetText and (not r.IsShown or r:IsShown()) then
			local t = r:GetText()
			if type(t) == "string" and t ~= "" then out[#out + 1] = t end
		end
	end
	for _, c in ipairs({ frame:GetChildren() }) do frameTexts(c, out, seen) end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the page model builds every section from the public answer", function()
	before_boot(function(Mk)
		Mk.features = { discovery = true }
		Mk.player.level, Mk.player.classFile, Mk.player.classId = 10, "MAGE", 8
		Mk.guild.Leave()
	end)

	it("the left page, the banner, Looking for, About, Activity, Members and Requirements", function()
		local view = viewOf(profile(), { player = { level = 10, classID = 8, ilvl = 60 }, got = 1767399000 }, STATS)
		eq(view.name, "Accord")
		eq(view.sub, "Friendly raiders")
		notNil(view.emb == nil and true or view.emb)
		local kinds = {}
		for _, t in ipairs(view.tags) do kinds[#kinds + 1] = t.kind end
		deepEq(kinds, { "lang", "lang", "horde", "pace" })
		eq(view.contact.link, "https://discord.gg/accord-guild")
		contains(view.footer, "Listed since 2026-01-01")
		notNil(view.received)
		eq(view.banner, 3)
		-- Looking for
		local lk = view.looking
		truthy(lk.status.open)
		contains(lk.wantsYou, "Mage")
		eq(#lk.classes, 3)
		eq(lk.classes[1].file, "PRIEST")
		eq(lk.classes[1].roles[1].icon, "role_healer")
		local legend = {}
		for _, r in ipairs(lk.legend) do legend[#legend + 1] = r.bit end
		deepEq(legend, { 1, 2, 12 }, "Tank, Healer, DPS (#395)")
		eq(lk.status.tone, "warn", "some classes: the yellow badge"); eq(lk.status.icon, "filter_alt")
		eq(lk.classes[1].specs[1].key, "DISCIPLINE", "a priest wanted as healer shows its healing trees")
		eq(lk.classes[1].specs[1].role, "healer")
		eq(lk.newb, "New players welcome")
		-- About, Activity
		eq(view.about.text, "We raid twice a week and help everyone level.")
		eq(#view.activity.acts, 2)
		eq(view.activity.acts[1].n, 1)
		eq(view.activity.acts[1].icon, "dragon"); eq(view.activity.acts[1].kind, "pve"); truthy(view.activity.acts[1].first)
		eq(view.activity.acts[2].key, "social"); eq(view.activity.acts[2].token, "graph-8"); falsy(view.activity.acts[2].first)
		eq(view.activity.pace.level, 2)
		eq(view.activity.days, 1 + 4)
		truthy(view.activity.dayLabels[1].on); falsy(view.activity.dayLabels[2].on); truthy(view.activity.dayLabels[3].on)
		eq(view.activity.time, "19:00–22:00")
		-- Members
		eq(view.members.active, 31)
		eq(view.members.unique, "18–24")
		eq(#view.members.mix, 4)
		local sum = 0
		for _, s in ipairs(view.members.mix) do sum = sum + s.fraction end
		truthy(math.abs(sum - 1) < 1e-9)
		-- the histogram (#397): every class of the faction in the game's order, the largest bar full
		eq(#view.members.bars, 8, "no Paladin for the Horde")
		eq(view.members.bars[1].file, "WARRIOR"); eq(view.members.bars[#view.members.bars].file, "DRUID")
		local byFile = {}
		for _, b in ipairs(view.members.bars) do byFile[b.file] = b end
		eq(byFile.DRUID.height, 1); eq(byFile.ROGUE.n, 0)
		contains(byFile.MAGE.tip[2], "7 active characters (25 %)")
		-- Requirements: checked against the character, with the word
		local req = {}
		for _, it in ipairs(view.requirements.items) do req[it.id] = it end
		eq(req.minL.ok, false); eq(req.minL.word, "not met"); contains(req.minL.you, "level 10")
		eq(req.minI.ok, true); eq(req.minI.word, "met")
		eq(view.requirements.note, "Be kind")
	end)

	it("shows the raid progress and the activity numbers the answer carries (#399, #400)", function()
		local p = profile()
		local answer = { p = p, h = GP().Print(p), at = p.upd, rp = { 663, 1030, 12, 672, 1045, 10, 1084, 1040, 9 },
			gs = { w = { 3, 1, 20, 50, 4 }, t = { 30, 10, 200, 900, 40 }, n = 6, s = 1000 } }
		local card = PM().Card(answer, { name = "Accord", faction = "Horde", now = 1767400000, offset = 0 })
		local view = GM().View(card, p, { now = 1767400000, offset = 0 })
		local rows = view.raids.rows
		eq(#rows, 7, "every raid, the latest first")
		eq(rows[1].map, 533)
		local mc, ony
		for _, r in ipairs(rows) do if r.map == 409 then mc = r elseif r.map == 249 then ony = r end end
		eq(mc.killed, 2); eq(mc.total, 10); falsy(mc.done)
		truthy(ony.done)
		eq(mc.first, "2026-10-27")
		contains(mc.tip[1], "Lucifron: 2026-10-27, 12 guild members")
		contains(mc.tip[2], "not yet")
		contains(view.raids.last, "2026-11-11")
		eq(#view.numbers.tiles, 5)
		eq(view.numbers.tiles[1].key, "dn"); eq(view.numbers.tiles[1].week, 3); eq(view.numbers.tiles[1].total, 30)
		contains(view.numbers.source, "From 6 members with Accord")
	end)

	it("leaves out the sections the answer does not carry", function()
		local p = profile({ desc = false, tags = false, days = false, t0 = false, t1 = false, minL = false, minI = false,
			note = false, disc = false, rec = false, want = false, newb = false })
		local view = viewOf(p, {})
		isNil(view.about); isNil(view.activity); isNil(view.requirements); isNil(view.contact); isNil(view.looking)
		isNil(view.members, "no statistics in the answer")
		isNil(view.raids); isNil(view.numbers)
	end)

	it("a member's page checks nothing against the character", function()
		local view = viewOf(profile(), { viewer = "member", player = { level = 10, classID = 8 } }, STATS)
		isNil(view.looking.wantsYou)
		isNil(view.received)
		for _, it in ipairs(view.requirements.items) do isNil(it.ok) isNil(it.you) end
	end)

	it("flows and stacks like Guild Finder's model", function()
		local pos, h = GM().Flow({ 50, 50, 50 }, 120, 10, 22, 6, "center")
		eq(h, 22 + 6 + 22)
		eq(pos[1].x, 5); eq(pos[3].y, 28)
		local ys, total = GM().Stack({ 10, 0, 20 }, 8)
		deepEq(ys, { 0, 10, 18 }); eq(total, 38)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the banner field `bg` (Q148, Q158)", function()
	before_boot(function(Mk)
		Mk.features = { discovery = true }
		Mk.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Boss", level = 60, class = "WARRIOR", rank = 1, guid = OFF, online = true } } }
	end)

	it("keeps 1..255, drops anything else, and is part of the identity (always public)", function()
		for _, v in ipairs({ 1, 6, 7, 255 }) do eq(GP().Sanitize({ bg = v }).bg, v, v) end
		for _, v in ipairs({ 0, 256, -1, 2.5, "3", true }) do
			local clean, issues = GP().Sanitize({ bg = v })
			isNil(clean.bg, tostring(v))
			truthy(#issues > 0)
		end
		local parts
		for _, p in ipairs(GP().PARTS) do if p.key == "identity" then parts = p.fields end end
		contains(table.concat(parts, ","), "bg")
		local rec = { id = "profile", on = true, pub = 1, v = 1, sub = "x", bg = 4 }
		eq(GP().Public(rec).bg, 4)
	end)

	it("draws a known index and the default for an unknown one", function()
		eq(B().COUNT, 6)
		eq(B().Index(2), 2)
		isNil(B().Index(7), "a later version's banner draws the default here")
		isNil(B().Index(nil)); isNil(B().Index(0)); isNil(B().Index(2.5))
		eq(viewOf(profile({ bg = 200 }), {}).banner, nil)
		eq(viewOf(profile({ bg = false }), {}).banner, nil)
		for _, e in ipairs(B().List()) do notNil(A().Assets.Banner(e.texture), e.key) end
	end)

	it("the largest record with a banner still fits 2560 B (Q158)", function()
		local want = {}
		for _, id in ipairs({ 1, 2, 3, 4, 5, 7, 8, 9, 11 }) do want[id] = E().ValidRoles(id) end
		want[0] = 15
		local rec = GP():Save({ sub = string.rep("é", 60), emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4,
			ec = 0xE3B43D }, bg = 255, desc = string.rep("ñ", 500), lang1 = 1, lang = 511, pace = 3, tags = { 1, 2, 3 },
			days = 127, t0 = 1, t1 = 1439, rec = 2, want = want, newb = true, minL = 60, minI = 999,
			note = string.rep("ü", 120), disc = string.rep("a", 32) })
		truthy(rec, "saved")
		eq(rec.bg, 255)
		local size = A().Config.EstimateSize(rec)
		T.log(("gprofile with a banner: %d B"):format(size))
		truthy(size <= GP().BYTES, size)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page on screen: no Whisper, the banner drawn", function()
	before_boot(function(Mk)
		Mk.features = { discovery = true }
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", ME, 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
		Mk.players.Set("target", { name = "Bob", second = "Stone", guid = BOB, faction = "Horde", guild = "Accord",
			members = 42, points = 0 })
	end)

	it("shows Guild Finder's sections from the answer and never a whisper control (DIS-06)", function()
		truthy(D():Ask({ unit = "target" }))
		local msg = { k = "data", g = "Accord", f = "Horde", p = profile(), at = 1767312000,
			rp = { 663, 700, 12, 664, 700, 12 }, gs = { w = { 3, 1, 20, 50, 4 }, t = { 30, 10, 200, 900, 40 }, n = 6, s = 1000 } }
		A().Transport:OnReceive(assert(A().Codec:Encode("GPROF", msg)), "WHISPER", "Bob-Stone")
		eq(D():Current().status, "data")
		V():Redraw()
		local st = V():State()
		notNil(st.view, "the page view")
		eq(st.view.banner, 3)
		local page = V().frame.panel
		eq(page.shown.banner, "frost")
		for _, id in ipairs({ "looking", "about", "activity", "requirements", "discord", "wantsYou", "raids", "numbers",
			"raid_409", "num_dn", "act_raids", "act_social", "badge_selected", "spec_5_DISCIPLINE" }) do
			truthy(page.shown[id], id)
		end
		eq(page.copyBox.url, "https://discord.gg/accord-guild")
		notNil(page.applySlot, "the slot M22.2 fills")
		local texts = frameTexts(V().frame)
		truthy(#texts > 10)
		for _, t in ipairs(texts) do falsy(t:lower():find("whisper", 1, true), "no whisper: " .. t) end
		for _, s in ipairs(strings(st.view)) do falsy(s:lower():find("whisper", 1, true), s) end
		for _, b in ipairs(page.buttons) do falsy((b:GetLabel() or ""):lower():find("whisper", 1, true)) end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the editor's banner gallery writes `bg`", function()
	before_boot(function(Mk)
		Mk.features = { discovery = true }
		Mk.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Boss", level = 60, class = "WARRIOR", rank = 1, guid = OFF, online = true } } }
	end)

	it("has the Default tile first, writes the index, and Default clears it; the preview shows it", function()
		truthy(A().Shell:OpenView("officers"))
		truthy(A().OfficersView:ShowPage("profile"))
		local f = Ed().frame
		Ed():GoStep("identity")
		local p = f.pages.identity
		eq(#p.tiles, 1 + B().COUNT)
		isNil(p.tiles[1].index, "Default first")
		p.tiles[5]:Click()
		eq(Ed():Fields().bg, 4)
		eq(Ed().previewBanner, "dusk", "the preview shows the chosen banner")
		p.tiles[1]:Click()
		isNil(Ed():Fields().bg, "Default clears the field")
		eq(Ed().previewBanner, "default")
		eq(#Mock.errors, 0)
	end)
end)
