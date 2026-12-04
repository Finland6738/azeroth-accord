-- Find a guild (M24.5; SPEC-25 §16.6, §16.8, §16.16; SPEC-10 Q275, Q278): the page of the guilds found, with the switch
-- `catalog` on. Its done-when: every filter works on both kinds of rows and the segment shows the right ones; a removed
-- guild does not come back on its own and a right-click brings it back. Also the owner's two decisions of 2026-12-04: no
-- logo in the list for a guild that entered on its own (and none asked by opening a page), and a right-click within 10
-- minutes of an automatic answer shows what just arrived instead of *No answer*.
local function A() return AzerothAccord end
local function D() return AzerothAccord.Discovery end
local function DD() return AzerothAccord.Discovered end
local function LV() return AzerothAccord.DiscoveredView end
local function V() return AzerothAccord.DiscoverView end
local function Sh() return AzerothAccord.Shell end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local ME = "Player-1-0000A001"
local ON = { discovery = true, catalog = true }

local function outsider(features)
	return function(Mk)
		Mk.features = features or ON
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", ME, 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
	end
end

-- The wait after login (IsInGuild may lag) is over.
local function settle() Mock.Advance(31) end

local function person(i, guild)
	return { name = "Met" .. i, second = "Stone", guid = ("Player-1-%08X"):format(0xC000 + i), faction = "Horde",
		guild = guild }
end

local function mouse(i, guild)
	Mock.players.Set("mouseover", person(i, guild))
	Mock.Fire("UPDATE_MOUSEOVER_UNIT")
end

local function target(i, guild) Mock.players.Set("target", person(i, guild)) end

-- Every GPROF handed to the transport from now on.
local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		if msg.t == "GPROF" then out[#out + 1] = { msg = msg, target = opts.target } end
		return original(self, dist, msg, opts)
	end
	return out
end

local function answer(i, fields)
	local text = assert(A().Codec:Encode("GPROF", fields))
	return A().Transport:OnReceive(text, "WHISPER", "Met" .. i .. "-Stone")
end

local function profile(over)
	local p = { sub = "Friendly raiders", lang1 = 5, lang = 16, rec = 1, want = { [0] = 15 }, pace = 2, tags = { 1 },
		first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(over or {}) do p[k] = v end
	return p
end

local function data(guild, over, pOver)
	local msg = { k = "data", g = guild, f = "Horde", p = profile(pOver), at = 1767312000 }
	for k, v in pairs(over or {}) do msg[k] = v end
	return msg
end

-- A guild that arrives on its own: member `i` under the mouse, who answers for the catalogue.
local function arrives(i, guild, over, pOver)
	mouse(i, guild)
	local msg = data(guild, over, pOver)
	msg.c = 1
	answer(i, msg)
	Mock.Advance(6)
end

-- A guild put in the list as a right-click would.
local function asked(name, over, pOver)
	local e = { g = name, f = "Horde", p = profile(pOver), got = GetServerTime(), confirmed = true }
	for k, v in pairs(over or {}) do e[k] = v end
	return DD():Put(e)
end

local function open()
	Mock.Slash("/accord")
	Sh():Select("discovered")
	LV():Redraw()
	return LV().frame
end

local function names(rows)
	local out = {}
	for _, r in ipairs(rows) do out[#out + 1] = r.name end
	table.sort(out)
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("Find a guild (SPEC-25 §16.6)", function()
	before_boot(outsider())

	it("is the page's name, with the segment All · Discovered · Catalogue", function()
		local f = open()
		eq(Sh().views.discovered.label, "Find a guild")
		eq(Sh().PAGE_HELP.discovered, "PAGEHELP_FIND_GUILD")
		notNil(f.segment)
		eq(f.segment:Active(), "all")
		eq(f.segment.order[1], "all"); eq(f.segment.order[2], "discovered"); eq(f.segment.order[3], "catalog")
		eq(f.table.empty:GetText(), L()["DISC_FIND_EMPTY"])
	end)

	it("shows the rows of the segment, and every filter works on both kinds", function()
		settle()
		arrives(1, "Iron Wolves", nil, { rec = 1 })
		arrives(2, "Quiet Owls", nil, { rec = 0, want = false })
		asked("Hand Picked", nil, { rec = 1 })
		asked("Closed Door", nil, { rec = 0, want = false })
		local f = open()
		deepEq(names(LV().rows), { "Closed Door", "Hand Picked", "Iron Wolves", "Quiet Owls" })
		truthy(LV():SetSegment("catalog"))
		eq(f.segment:Active(), "catalog")
		deepEq(names(LV().rows), { "Iron Wolves", "Quiet Owls" })
		LV():ToggleFilter("recruiting")
		deepEq(names(LV().rows), { "Iron Wolves" })
		contains(LV().counted, "1 of 2 guilds")
		LV():SetSegment("discovered")
		deepEq(names(LV().rows), { "Hand Picked" })
		LV():SetSegment("all")
		deepEq(names(LV().rows), { "Hand Picked", "Iron Wolves" })
		LV():SetFilter("paces", 1)
		eq(#LV().rows, 0)
		eq(f.table.empty:GetText(), L()["DISC_LIST_NO_MATCH"])
		LV():ResetFilters()
		eq(#LV().rows, 4)
		eq(LV().segment, "all", "Reset leaves the segment")
		falsy(LV():SetSegment("bogus"))
	end)

	it("says why a segment is empty", function()
		asked("Hand Picked")
		local f = open()
		LV():SetSegment("catalog")
		eq(f.table.empty:GetText(), L()["DISC_FIND_EMPTY_CATALOGUE"])
		DD():Remove(A().Discovery.GuildId("Hand Picked", "Horde"))
		settle()
		arrives(1, "Iron Wolves")
		LV():SetSegment("discovered")
		eq(f.table.empty:GetText(), L()["DISC_FIND_EMPTY_DISCOVERED"])
	end)

	it("marks a guild of the catalogue with the icon and the word, and shows no logo for it", function()
		settle()
		arrives(1, "Iron Wolves")
		asked("Hand Picked")
		-- both have a logo kept: only the one asked by hand shows it
		for _, name in ipairs({ "Iron Wolves", "Hand Picked" }) do
			local id = D().GuildId(name, "Horde")
			DD().Root()[id].lc = "AAL1:test"
		end
		local f = open()
		local byName = {}
		for _, r in ipairs(LV().rows) do byName[r.name] = r end
		truthy(byName["Iron Wolves"].cat)
		falsy(byName["Hand Picked"].cat)
		isNil(byName["Iron Wolves"].logo)
		eq(byName["Hand Picked"].logo, "AAL1:test")
		local source
		for _, c in ipairs(f.table.columns) do if c.id == "source" then source = c end end
		notNil(source)
		eq(source.text(byName["Iron Wolves"]), "Catalogue")
		eq(source.text(byName["Hand Picked"]), "")
		local cell
		for _, row in ipairs(f.table.rows) do
			if row.data and row.data.name == "Iron Wolves" then cell = row.cells.source:GetText() end
		end
		contains(cell, "Catalogue")
		contains(cell, "|T")
	end)

	it("asks nothing and no logo by opening the page or a guild", function()
		settle()
		arrives(1, "Iron Wolves", { lg = "0123abcd" })
		local sent = capture()
		open()
		truthy(V():Open(LV().rows[1].id))
		V():Redraw()
		Mock.Advance(5)
		eq(#sent, 0)
	end)

	it("says how many guilds arrived on their own since the last look", function()
		settle()
		arrives(1, "Iron Wolves")
		asked("Hand Picked")
		Mock.Advance(1)
		open()
		contains(LV().counted, "1 new guild since you last looked")
		Sh():Select("discover")
		Mock.Advance(10)
		arrives(2, "Quiet Owls")
		arrives(3, "Night Watch")
		Sh():Select("discovered")
		LV():Redraw()
		contains(LV().counted, "2 new guilds since you last looked")
		Sh():Select("discover")
		Mock.Advance(10)
		Sh():Select("discovered")
		LV():Redraw()
		falsy(LV().counted:find("new", 1, true))
		notNil(A().Config.db.personal.discoveredSeen)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Remove (SPEC-25 §16.6, Q278)", function()
	before_boot(outsider())

	local function removed(name)
		open()
		local id = D().GuildId(name, "Horde")
		falsy(LV():Remove(id))
		truthy(LV():Remove(id))
		eq(DD():Count(), 0)
		return id
	end

	it("does not let the guild come back on its own, also after a reload", function()
		settle()
		arrives(1, "Iron Wolves")
		removed("Iron Wolves")
		truthy(DD():Note("Iron Wolves").hidden)
		Mock.Reload()
		settle()
		Mock.Advance(86400)
		local sent = capture()
		mouse(2, "Iron Wolves")
		eq(#sent, 0, "a removed guild is not asked on its own")
		eq(DD():Count(), 0)
	end)

	it("comes back with a right-click on a member", function()
		settle()
		arrives(1, "Iron Wolves")
		removed("Iron Wolves")
		target(2, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		answer(2, data("Iron Wolves"))
		eq(DD():Count(), 1)
		isNil(DD():Find("Iron Wolves").cat)
	end)

	it("comes back with a right-click on the member who answered a moment ago", function()
		settle()
		arrives(1, "Iron Wolves")
		removed("Iron Wolves")
		target(1, "Iron Wolves")
		local sent = capture()
		truthy(D():Ask({ unit = "target" }))
		eq(#sent, 0)
		eq(DD():Count(), 1)
		-- and again after a second Remove, while the first right-click still counts
		removed("Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		eq(DD():Count(), 1)
	end)

	it("comes back also on a member asked by hand a moment ago", function()
		target(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		answer(1, data("Iron Wolves"))
		removed("Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		eq(DD():Count(), 1)
		falsy(D():Ask({ unit = "target" }), "held again: the usual wait")
	end)

	it("is not undone by a logo that arrives late", function()
		target(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		answer(1, data("Iron Wolves", { lg = "0123abcd" }))
		removed("Iron Wolves")
		local ok, why = D():OnMessage({ t = "GPROF", k = "logo", h = "0123abcd", c = "x" }, "Met1-Stone", "WHISPER")
		falsy(ok)
		eq(DD():Count(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a right-click right after an automatic answer (owner, 2026-12-04)", function()
	before_boot(outsider())

	it("shows the copy that just arrived, sends nothing and opens the page", function()
		settle()
		arrives(1, "Iron Wolves")
		falsy(A().Window:IsShown())
		target(1, "Iron Wolves")
		local sent = capture()
		Mock.ClearOutput()
		local request = D():Ask({ unit = "target" })
		truthy(request)
		eq(#sent, 0, "the member would not answer again")
		eq(request.status, "data")
		truthy(A().Window:IsShown())
		eq(Sh().selected, "discover")
		eq(V():State().panel.kind, "data")
		eq(V():State().card.name, "Iron Wolves")
		contains(table.concat(Mock.PlainOutput(), "\n"), "Iron Wolves: public profile received.")
		Mock.Advance(20)
		eq(request.status, "data", "never No answer")
		truthy(DD():Find("Iron Wolves").cat, "still of the catalogue")
		deepEq(D():AskedFor("Iron Wolves"), { "Met1-Stone" })
		falsy(D():Ask({ unit = "target" }), "the usual wait now")
	end)

	it("works from the chat, by the name alone", function()
		settle()
		arrives(1, "Iron Wolves")
		local sent = capture()
		local request = D():Ask({ name = "Met1-Stone" })
		eq(request.status, "data")
		eq(#sent, 0)
	end)

	it("asks as usual after ten minutes, or when the player changed guild", function()
		settle()
		arrives(1, "Iron Wolves")
		local sent = capture()
		target(1, "Other Banner")
		eq(D():Ask({ unit = "target" }).status, "asking")
		eq(#sent, 1)
		Mock.Advance(601)
		target(1, "Iron Wolves")
		eq(D():Ask({ unit = "target" }).status, "asking")
		eq(#sent, 2)
	end)

	it("shows an older client's answer too: the guild then enters by hand", function()
		settle()
		mouse(1, "Iron Wolves")
		answer(1, data("Iron Wolves"))   -- no `c`: a member up to 0.23 (Q278)
		eq(DD():Count(), 0)
		Mock.Advance(3)
		target(1, "Iron Wolves")
		local sent = capture()
		local request = D():Ask({ unit = "target" })
		eq(request.status, "data")
		eq(#sent, 0)
		isNil(DD():Find("Iron Wolves").cat)
	end)

	it("says an older client's guild has published nothing", function()
		settle()
		mouse(1, "Iron Wolves")
		answer(1, { k = "none", g = "Iron Wolves" })
		target(1, "Iron Wolves")
		eq(D():Ask({ unit = "target" }).status, "none")
		eq(V():State().panel.kind, "none")
	end)

	it("never brings the logo of a catalogue guild; an older client's guild gets it as always", function()
		settle()
		A().GuildLogo.Shown = function() return true end
		arrives(1, "Iron Wolves", { lg = "0123abcd" })
		local sent = capture()
		target(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		eq(#sent, 0, "only Load full profile asks it")
		mouse(2, "Quiet Owls")
		answer(2, data("Quiet Owls", { lg = "0123abcd" }))   -- no `c`: not of the catalogue
		Mock.Advance(6)
		local later = capture()
		target(2, "Quiet Owls")
		truthy(D():Ask({ unit = "target" }))
		eq(#later, 1)
		eq(later[1].msg.k, "lask"); eq(later[1].target, "Met2-Stone")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Load full profile (owner, 2026-12-04)", function()
	before_boot(outsider())

	local H = "0123abcd"

	-- A guild of the catalogue with a logo, then its page; the player looks at nobody.
	local function arrivedPage()
		settle()
		A().GuildLogo.Shown = function() return true end
		arrives(1, "Iron Wolves", { lg = H })
		Mock.players.Set("mouseover", nil)
		open()
		truthy(V():Open(LV().rows[1].id))
		return V().frame
	end

	it("shows on a guild of the catalogue with a logo not loaded, and only there", function()
		local f = arrivedPage()
		truthy(f.load:IsShown())
		eq(f.load:GetLabel(), "Load full profile")
		asked("Hand Picked", { lg = H })
		V():Open(D().GuildId("Hand Picked", "Horde"))
		falsy(f.load:IsShown(), "asked by hand: the logo comes as always")
		DD():Put({ g = "Plain Banner", f = "Horde", p = profile(), cat = true, got = GetServerTime(), confirmed = true })
		V():Open(D().GuildId("Plain Banner", "Horde"))
		falsy(f.load:IsShown(), "no logo to load")
	end)

	it("is disabled, with the way out, while the member who answered does not answer again", function()
		local f = arrivedPage()
		Mock.Advance(120)
		V():Redraw()
		falsy(f.load:IsEnabled())
		local tip = V().LoadTip()
		eq(tip[2].text, L()["DISC_LOAD_NONE"])
	end)

	it("is the only way to the logo: a right-click on a member brings none", function()
		arrivedPage()
		Mock.Advance(601)
		local sent = capture()
		target(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		answer(1, data("Iron Wolves", { lg = H }))
		eq(#sent, 1)
		eq(sent[1].msg.k, "ask")
		truthy(DD():Find("Iron Wolves").cat)
		-- and the button then asks that member for the logo alone, at once
		V():Open(D().GuildId("Iron Wolves", "Horde"))
		truthy(V().frame.load:IsEnabled())
		truthy(V():Load())
		eq(#sent, 2)
		eq(sent[2].msg.k, "lask"); eq(sent[2].msg.h, H); eq(sent[2].target, "Met1-Stone")
		falsy(V().frame.load:IsEnabled())
		eq(V().LoadTip()[2].text, L()["DISC_LOAD_ASKING"])
	end)

	it("brings none either when the right-click overtakes the automatic request", function()
		settle()
		A().GuildLogo.Shown = function() return true end
		local sent = capture()
		mouse(1, "Iron Wolves")
		target(1, "Iron Wolves")
		truthy(D():Ask({ unit = "target" }))
		local msg = data("Iron Wolves", { lg = H })
		msg.c = 1
		answer(1, msg)
		eq(#sent, 2, "the automatic ask and the right-click, no lask")
		truthy(DD():Find("Iron Wolves").cat)
	end)

	it("takes the logo from the member who just answered", function()
		local f = arrivedPage()
		local sent = capture()
		truthy(f.load:IsEnabled())
		truthy(V():Load())
		eq(#sent, 1)
		eq(sent[1].msg.k, "lask"); eq(sent[1].msg.h, H); eq(sent[1].target, "Met1-Stone")
		eq(Sh().selected, "discover")
		eq(V():State().entry.g, "Iron Wolves")
	end)

	it("asks that member by hand once they answer again, silently and by name only in memory", function()
		local f = arrivedPage()
		Mock.Advance(601)
		V():Redraw()
		truthy(f.load:IsEnabled())
		local sent = capture()
		Mock.ClearOutput()
		local request = V():Load()
		truthy(request)
		eq(#sent, 1)
		eq(sent[1].msg.k, "ask"); isNil(sent[1].msg.a); notNil(sent[1].msg.h); eq(sent[1].target, "Met1-Stone")
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("Met1", 1, true), "the name is not shown")
		eq(V():State().panel.kind, "list", "the page stays on the guild")
		eq(V():State().notes[1].text, L()["DISC_LOAD_ASKING"])
		falsy(f.load:IsEnabled())
		answer(1, { k = "same", h = sent[1].msg.h, lg = H })
		eq(sent[2].msg.k, "lask")
		truthy(DD():Find("Iron Wolves").cat, "still of the catalogue")
		truthy(DD():Find("Iron Wolves").confirmed)
		local saved = A().Config.db.personal.discovered[D().GuildId("Iron Wolves", "Horde")]
		for _, v in pairs(saved) do falsy(type(v) == "string" and v:find("Met1", 1, true), "never saved") end
	end)

	it("asks the player targeted first, when they are of that guild", function()
		local f = arrivedPage()
		Mock.Advance(120)
		target(2, "Iron Wolves")
		Mock.Fire("PLAYER_TARGET_CHANGED")
		V():Redraw()
		truthy(f.load:IsEnabled())
		local sent = capture()
		truthy(V():Load())
		eq(sent[1].target, "Met2-Stone"); eq(sent[1].msg.k, "ask")
		Mock.Advance(16)
		V():Redraw()
		eq(V():State().notes[1].text, L()["DISC_LOAD_NOANSWER"])
	end)

	it("keeps the limits of a request by hand", function()
		local f = arrivedPage()
		Mock.Advance(601)
		for i = 11, 16 do
			target(i, "Guild " .. i)
			truthy(D():Ask({ unit = "target" }, true))
		end
		Mock.players.Set("target", nil)
		V():Open(D().GuildId("Iron Wolves", "Horde"))
		falsy(f.load:IsEnabled())
		eq(V().LoadTip()[2].text, L()["DISC_ASK_LIMIT_TIP"])
		falsy(V():Load())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("What I share, without a guild (SPEC-25 §16.8)", function()
	before_boot(outsider())

	it("has one row, Guild catalogue", function()
		local rows = A().ShareModel.Describe()
		eq(#rows, 1)
		eq(rows[1].title, "Guild catalogue")
		contains(rows[1].lines[1], "no guild")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Find a guild with the switch `catalog` off", function()
	before_boot(outsider({ discovery = true, catalog = false }))

	it("is Discovered guilds as before: no segment, Remove deletes, no row in What I share", function()
		asked("Hand Picked")
		local f = open()
		eq(Sh().views.discovered.label, "Discovered guilds")
		eq(Sh().PAGE_HELP.discovered, "PAGEHELP_DISCOVERED")
		isNil(f.segment)
		for _, c in ipairs(f.table.columns) do truthy(c.id ~= "source") end
		local id = D().GuildId("Hand Picked", "Horde")
		falsy(LV():Remove(id))
		truthy(LV():Remove(id))
		isNil(DD():Note("Hand Picked"))
		eq(f.table.empty:GetText(), L()["DISC_LIST_EMPTY"])
		eq(#A().ShareModel.Describe(), 0)
	end)
end)
