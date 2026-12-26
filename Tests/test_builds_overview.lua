-- The Builds overview, its notices, What I share, /accord debug and the demo (M18.13; SPEC-24 §11, §13): one card per
-- spec of the class and content chosen, each row of a card opening its page on the same class, content and spec (the
-- criterion); the notices of a gear set, a stat priority, a guide or a changed talent build of the player's class,
-- written by another, once per revision, with the window closed; the officers' row of What I share; the counts of
-- /accord debug; the demo fills every page (the criterion).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function K() return AzerothAccord.BuildKit end
local function C() return AzerothAccord.TalentCode end
local function BS() return AzerothAccord.BuildsShell end
local function O() return AzerothAccord.OverviewView end
local function Sh() return AzerothAccord.Shell end
local function N() return AzerothAccord.Notify end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end

local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"
local NAME = { [OFF] = "Officer", [BOB] = "Bob" }

-- Invented trees for the mock client (not the game's): { row, col, max, req }.
local TREES = {
	{ { 1, 1, 5, 0 }, { 1, 2, 5, 0 }, { 2, 1, 3, 0 }, { 2, 3, 2, 0 }, { 3, 2, 1, 2 }, { 4, 2, 5, 5 } },
	{ { 1, 2, 5, 0 }, { 1, 3, 5, 0 }, { 2, 2, 5, 0 }, { 3, 1, 2, 0 }, { 3, 3, 1, 2 }, { 5, 2, 1, 0 } },
	{ { 1, 1, 2, 0 }, { 1, 2, 5, 0 }, { 2, 2, 3, 2 }, { 3, 4, 5, 0 } },
}

local function setup(myRank, features)
	return function(M)
		M.features = features or { actions = true, community = true, buildkit = true }
		M.traits.Set("WARRIOR", TREES)
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end

local function accept(set, rec)
	local ok, why = S():Accept(set, rec, { sender = NAME[rec.author], dist = "GUILD" })
	eq(why, nil, set .. " " .. rec.id)
	eq(ok, true)
end

local function build(fields)
	local t = now()
	local r = { id = "T:" .. t, author = OFF, rev = 1, time = t, cls = "WARRIOR", spec = "FURY", ctx = "raid",
		title = "Fury raid", note = "", created = t - 50, edited = t - 50, state = "open",
		code = C().Encode("WARRIOR", A().TalentShape.Of("WARRIOR").print, { { [1] = 5, [2] = 5 }, { [1] = 3 }, {} }) }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function gear(fields)
	local r = { id = "S:WARRIOR:FURY:raid", author = OFF, rev = 1, time = now(), title = "Molten Core", note = "",
		g = { "1:90001", "2:90002" } }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function prio(fields)
	local r = { id = "P:WARRIOR:FURY:raid", author = OFF, rev = 1, time = now(), note = "",
		s = { "HIT>", "STR>=", "CRIT=", "AP" } }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function guide(fields)
	local t = now()
	local r = { id = "G:" .. (t - 100), author = OFF, rev = 1, time = t, cls = "WARRIOR", spec = "FURY", ctx = "raid",
		title = "Fury in the raid", body = "# Opening\nPull with the tank.", order = 1, created = t - 100 }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function overview()
	truthy(Sh():OpenView("build"), "the overview opens")
	Mock.Advance(2)
	return Sh().views.build.frame
end

local function cardOf(f, spec)
	for i, d in ipairs(O().cards) do if d.spec == spec then return f.cards[i], d end end
end

local function kitNotices()
	local out = {}
	for _, e in ipairs(N():Entries()) do
		if e.module == "buildkit" then out[#out + 1] = e end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the overview (SPEC-24 §11, the criterion of M18.13)", function()
	before_boot(setup(3))

	it("has the game's icon of every tree of every class, not only the player's (owner, 2026-12-01)", function()
		for _, cls in ipairs(A().Specs.ORDER) do
			for t = 1, 3 do
				local icon = BS().SpecIcon(cls, t)
				eq(type(icon), "string", cls .. " " .. t)
				truthy(icon:find("^Interface\\Icons\\"), cls .. " " .. t)
			end
		end
		eq(BS().SpecIcon("HUNTER", 1), "Interface\\Icons\\Ability_Hunter_BeastTaming")
	end)

	it("shows one card per spec, and each row of a card opens its page on that spec", function()
		truthy(A().SettingsModel.SetLook("pageMenu", "top"))   -- with the pages at the side the list is in their menu (#879)
		accept("builds", build())
		accept("builds", build({ id = "T:" .. (now() - 7), title = "Older", created = now() - 900, edited = now() - 900 }))
		accept("buildkit", gear())
		accept("buildkit", prio())
		accept("buildkit", guide())
		local f = overview()
		eq(#O().cards, #A().Specs.BuildOf(BS():Pick().cls), "one card per build spec")
		eq(f.chrome.menu.active, "WARRIOR")
		falsy(f.chrome.spec:IsShown(), "every spec has its card: no spec chips")
		local card, d = cardOf(f, "FURY")
		truthy(card:IsShown())
		eq(card.name:GetText(), A().Specs.Name("FURY"))
		local texts = {}
		for i, page in ipairs(O().PAGES) do
			texts[page.id] = card.rows[i].value:GetText()
			eq(card.rows[i].label:GetText(), W()[page.label], "the page's name is written")
		end
		eq(texts.talents:sub(1, #"10/3/0 · Fury raid"), "10/3/0 · Fury raid", "the points first")
		contains(texts.talents, "+1")
		eq(texts.gear, W()["BK_HAVE_COUNT"]:format(0, 2))
		eq(texts.stats, K().StatName("HIT") .. " > " .. K().StatName("STR") .. " >= " .. K().StatName("CRIT") .. "  +1")
		eq(texts.guides, "Fury in the raid")
		falsy(d.rows.talents.empty)
		-- a spec with nothing says so in words, in every row
		local _, arms = cardOf(f, "ARMS")
		eq(arms.rows.talents.text, W()["BK_OV_NO_BUILD"])
		eq(arms.rows.gear.text, W()["BK_OV_NO_GEAR"])
		eq(arms.rows.stats.text, W()["BK_OV_NO_STATS"])
		eq(arms.rows.guides.text, W()["BK_OV_NO_GUIDES"])
		truthy(arms.rows.gear.empty)
		-- the criterion: the four rows lead to their four pages with the same class, content and spec
		for i, page in ipairs(O().PAGES) do
			BS():SetSpec("ARMS")
			f = overview()
			card = cardOf(f, "FURY")
			card.rows[i]:Click()
			Mock.Advance(1)
			eq(Sh().selected, page.id, page.id)
			local p = BS():Pick()
			eq(p.cls, "WARRIOR"); eq(p.ctx, "raid"); eq(p.spec, "FURY", page.id)
		end
		eq(A().TalentsView:Current().title, "Fury raid")
		eq(#Mock.errors, 0)
	end)

	it("puts the cards one under the other when the room is narrow, and the player's spec first", function()
		local f = overview()
		BS().pick.mine = "PROTECTION"
		f:SetSize(520, 480)
		O():Refresh()
		truthy(O().stacked)
		eq(O().cards[1].spec, "PROTECTION")
		truthy(O().cards[1].mine)
		eq(f.cards[1].badge:GetText(), W()["BK_OV_YOURS"])
		truthy(f.cards[2]:IsShown())
		f:SetSize(1000, 600)
		O():Refresh()
		falsy(O().stacked)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the search of the Builds pages (#421)", function()
	before_boot(setup(3))

	local function filled()
		accept("builds", build())
		accept("buildkit", gear())
		accept("buildkit", prio())
		accept("buildkit", guide())
	end

	it("is on the five pages of the destination", function()
		for _, page in ipairs(BS().PAGES) do
			local view = Sh().views[page.id]
			truthy(view.search, page.id)
			eq(type(view.onSearch), "function", page.id)
		end
	end)

	it("finds a build by its stat, its title, its guide, its author and its class, and says why", function()
		filled()
		BS().index = nil
		local function why(text)
			local found = BS().Find(text)
			local hit = found and found.entries["WARRIOR:FURY:raid"]
			return hit and table.concat(hit.why, "|") or nil, found
		end
		contains(why(K().StatName("HIT")), W()["BK_WHY_STAT"]:format(K().StatName("HIT")))
		contains(why("fury in the") or "", W()["BK_WHY_GUIDE"]:format("Fury in the raid"))
		truthy(why("warrior fury"), "class and spec together")
		local _, found = why("warrior")
		eq(found.classes.WARRIOR, 1)
		local nothing = BS().Find("zzzz")
		eq(nothing.total, 0)
		isNil(BS().Find("   "))
	end)

	it("lists only the classes, specs and cards that match, keeps the text across the pages and clears with the box", function()
		filled()
		local f = overview()
		eq(#BS().ClassItems(), #A().Specs.ORDER)
		BS():SetSearch(K().StatName("HIT"))
		Mock.Advance(1)
		local items = BS().ClassItems()
		eq(#items, 1); eq(items[1].id, "WARRIOR"); eq(items[1].note, "1")
		eq(#O().cards, 1); eq(O().cards[1].spec, "FURY")
		truthy(f.cards[1].why:GetText():find(K().StatName("HIT"), 1, true), "the reason is written under the name")
		falsy(f.chrome.none:IsShown())
		-- the text stays when the page changes
		truthy(Sh():OpenView("stats"))
		Mock.Advance(1)
		eq(BS().search, K().StatName("HIT"))
		-- nothing matches: every class stays and a line says so
		BS():SetSearch("zzzz")
		truthy(Sh():OpenView("build"))
		Mock.Advance(1)
		eq(#BS().ClassItems(), #A().Specs.ORDER)
		eq(#O().cards, 0)
		truthy(Sh().views.build.frame.chrome.none:IsShown())
		contains(Sh().views.build.frame.chrome.none:GetText(), "zzzz")
		BS():SetSearch("")
		Mock.Advance(1)
		falsy(Sh().views.build.frame.chrome.none:IsShown())
		eq(#O().cards, #A().Specs.BuildOf(BS():Pick().cls))
		eq(#Mock.errors, 0)
	end)

	it("builds the index once and again only when the builds change", function()
		filled()
		local index = BS().Index()
		eq(BS().Index(), index)
		BS().Find("fury"); BS().Find("hit")
		eq(BS().Index(), index, "a key typed does not rebuild it")
		A().Bus:Emit("BUILDKIT_CHANGED")
		truthy(BS().Index() ~= index)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the notices (SPEC-24 §11)", function()
	before_boot(setup(3))

	it("tell of a set, a priority, a guide and a changed build of the player's class, once per revision", function()
		eq(A().Config:Get("account.settings.notify.buildkit.toast"), true, "a toast by default")
		eq(A().Config:Get("account.settings.notify.buildkit.chat"), true)
		Mock.Advance(N().LOGIN_MAX + 5)   -- past the login window, where notices of a kind come out as one (NTF-05)
		accept("builds", build({ edited = now() - 20 }))          -- the version that is changed: on the new engine a lone one is new
		accept("builds", build({ rev = 2, edited = now() - 10 }))
		accept("buildkit", gear())
		accept("buildkit", prio())
		accept("buildkit", guide())
		-- not news: another class, or a removed record
		accept("buildkit", gear({ id = "S:MAGE:FIRE:raid" }))
		accept("buildkit", guide({ id = "G:" .. (now() - 300), created = now() - 300, cls = "MAGE", spec = "ALL" }))
		Mock.Advance(N().NOTICE_WAIT + 5)
		local texts = {}
		for _, e in ipairs(kitNotices()) do texts[#texts + 1] = N().Text(e) end
		table.sort(texts)
		eq(#texts, 4, table.concat(texts, " | "))
		local all = table.concat(texts, "\n")
		contains(all, W()["BK_NOTE_GEAR_NEW"]:format(A().Specs.Name("FURY"), "Molten Core"))
		contains(all, W()["BK_NOTE_PRIO_NEW"]:format(A().Specs.Name("FURY"), W()["BUILDS_CTX_RAID"]))
		contains(all, W()["BK_NOTE_GUIDE_NEW"]:format("Fury in the raid"))
		contains(all, W()["BK_NOTE_BUILD_CHANGED"]:format("Fury raid"))
		eq(K():Notices(), 0, "once")
		-- a new revision is news again
		accept("buildkit", gear({ rev = 2, title = "Blackwing Lair" }))
		Mock.Advance(N().NOTICE_WAIT + 5)
		local changed = false
		for _, e in ipairs(kitNotices()) do
			changed = changed or N().Text(e) == W()["BK_NOTE_GEAR_CHANGED"]:format(A().Specs.Name("FURY"), "Blackwing Lair")
		end
		truthy(changed)
		eq(#Mock.errors, 0)
	end)

	it("come with the window closed, and open the page on the record's spec", function()
		falsy(Sh():IsShown())
		accept("buildkit", prio({ id = "P:WARRIOR:ARMS:pvp" }))
		Mock.Advance(N().NOTICE_WAIT + 5)
		local e = kitNotices()[1]
		notNil(e)
		truthy(N():Open(e))
		Mock.Advance(1)
		eq(Sh().selected, "stats")
		local p = BS():Pick()
		eq(p.spec, "ARMS"); eq(p.ctx, "pvp")
		eq(#Mock.errors, 0)
	end)

	it("say nothing of what the player wrote", function()
		local mine = A().Compat.Player.GUID()
		S():Put("buildkit", gear({ author = mine }))
		eq(K():Notices(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("What I share and /accord debug (SPEC-24 §13)", function()
	before_boot(setup(1))

	it("has a row for an officer, with what they wrote and never what they own", function()
		truthy(K():SaveGear("WARRIOR", "FURY", "raid", { title = "MC", slots = { [1] = { item = 90001 } } }))
		local row
		for _, s in ipairs(A().ShareModel.Describe()) do if s.id == "buildkit" then row = s end end
		notNil(row)
		eq(row.lines[1], W()["SHARE_BUILDKIT_TEXT"])
		eq(row.lines[2], W()["SHARE_BUILDKIT_COUNT"]:format(1))
		Mock.Slash("/accord debug")
		local debug = table.concat(Mock.PlainOutput(), "\n")
		contains(debug, "Builds kit: on; gear sets 1 live")
		contains(debug, "notices this session")
		truthy(not debug:find("MC", 1, true), "no title in the diagnostics")
	end)
end)

describe("What I share, a member", function()
	before_boot(setup(3))

	it("has no row of the Builds pages", function()
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "buildkit") end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the demo (SPEC-24 §13, the criterion of M18.13)", function()
	before_boot(setup(3))

	it("fills every page of the destination, and sends nothing", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		truthy(A().Demo:IsActive())
		local f = overview()
		eq(#O().cards, #A().Specs.BuildOf(AzerothAccord.BuildsShell:Pick().cls), "one card per build spec")
		for _, d in ipairs(O().cards) do
			local extra = A().Specs.BuildTree(BS():Pick().cls, d.spec) and not A().Specs.Roles(BS():Pick().cls, d.spec)
			for _, page in ipairs(O().PAGES) do
				if not extra then falsy(d.rows[page.id].empty, d.spec .. " " .. page.id) end   -- the demo fills the trees
			end
		end
		-- "you have it": two slots, for the play
		local d = O().cards[1]
		eq(d.rows.gear.have, 2)
		-- each page shows something
		for _, page in ipairs(O().PAGES) do
			truthy(Sh():OpenView(page.id), page.id)
			Mock.Advance(2)
			isNil(Sh().views[page.id].failed, page.id)
		end
		notNil(A().TalentsView:Current())
		truthy(#A().GearView.Rows() > 0)
		truthy(#A().StatsView.Bands() > 0)
		eq(#A().GuidesView.List(), 2, "a guide of the spec and one for every spec")
		-- the other class with a build for every spec in Raid, and the Dungeons chip
		local other
		for _, cls in ipairs(A().Specs.ORDER) do
			if cls ~= BS():Pick().cls and K():GearCount({ cls = cls }) > 0 then other = cls end
		end
		notNil(other)
		BS():SetClass(other)
		eq(A().Builds:Count({ cls = other, ctx = "raid" }), 3)
		local dungeon = false
		for _, cls in ipairs(A().Specs.ORDER) do
			for _, ctx in ipairs(BS().Contexts(cls)) do dungeon = dungeon or ctx == "dungeon" end
		end
		truthy(dungeon, "a dungeon build shows the chip")
		eq(K():Notices(), 0, "no notice in the demo")
		eq(#Mock.chat.sent, 0)
		eq(#Mock.errors, 0)
	end)
end)
