-- The card around every page, the line of the new engine at the foot of a page, and the last page (issue #755, steps 4 and 5;
-- SPEC-04 §10.8, SPEC-10 Q303, docs/specs/ui-style.md §9.11.1): which pages have the shell's card and which have cards of
-- their own, where the shell draws it, that a page gets its size once, and that the line of the engine and the pages Played with
-- and Blacklist are not lost. The menu itself is in Tests/test_page_menu.lua.
local function A() return AzerothAccord end
local function Shell() return A().Shell end
local function content() return Shell().content end
-- the card is a thing of the menu at the side: every group asks for it, so AZACCORD_PAGES=top changes nothing here
local function guild(rank) return function(M) M.pageMenu = "side" M.guild.Set{ name = "Accord", myRank = rank or 3 } end end
local function setting(where) truthy(A().SettingsModel.SetLook("pageMenu", where)) end
local function panel(width)
	content():SetWidth(width)
	Mock.RunScript(content(), "OnSizeChanged")
end

-- the points of a frame as { point, relative, relative point, x, y } in order
local function points(f)
	local out = {}
	for i = 1, f:GetNumPoints() do
		local point, rel, at, x, y = f:GetPoint(i)
		out[i] = { point, rel, at, x, y }
	end
	return out
end
local function anchored(f, i, point, rel, at, x, y, note)
	local p = points(f)[i]
	truthy(p, (note or "") .. " point " .. i)
	eq(p[1], point, note); eq(p[2], rel, note); eq(p[3], at, note); eq(p[4], x, note); eq(p[5], y, note)
end

-- how many times a frame was anchored anew
local function counting(f)
	local n, clear = { n = 0 }, f.ClearAllPoints
	f.ClearAllPoints = function(self, ...) n.n = n.n + 1 return clear(self, ...) end
	return n
end

-- the medium and large slices of the frames that show, down to a few levels: what a page draws as a card of its own
local function cardsOf(frame, depth)
	local found = {}
	local function walk(f, level)
		if level > (depth or 5) or not f:IsShown() then return end
		for _, r in ipairs(f._regions or {}) do
			local a = r._asset
			if a == "rr_fill_12" or a == "rr_fill_16" then found[#found + 1] = level .. ":" .. a end
		end
		for _, c in ipairs(f._children or {}) do walk(c, level + 1) end
	end
	walk(frame, 0)
	return found
end

local function pageKeys()
	local out = {}
	for _, d in ipairs(Shell():DestList()) do
		for _, p in ipairs(Shell():PageList(d.id)) do out[#out + 1] = p.key end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("which pages have the shell's card (SPEC-04 §10.8)", function()
	it("every page is in one of the two states, and nothing is listed that does not exist", function()
		T.boot(function(M) guild(0)(M) M.useEngine = true end)
		for id, mine in pairs(Shell().OWN_CARD) do
			eq(mine, true, id)
			notNil(Shell().views[(Shell().SplitKey(id))], id .. " is not a page")
		end
		local keys = pageKeys()
		truthy(#keys > 50, "all the pages of the Guild Master")
		for _, key in ipairs(keys) do
			local own = Shell().OWN_CARD[key] or Shell().OWN_CARD[(Shell().SplitKey(key))]
			eq(Shell().CardAround(key), not own, key)
		end
		falsy(Shell().CardAround(nil))
		-- the pages that the settings of the game hide, and the guild-less ones, are in the table too
		for _, key in ipairs({ "builds", "groups:form", "groups:mine", "discover" }) do truthy(Shell().OWN_CARD[key], key) end
		-- the ones without a card of their own, in every destination that has some
		for _, key in ipairs({ "roster", "characters", "search", "timers", "mentors", "availability", "orders", "shopping", "market", "goals",
			"season", "events", "raid", "handbook", "polls", "kudos", "rares", "motd", "officers:queue", "officers:inactive", "officers:timeline",
			"officers:security", "officers:accounts", "officers:applications", "officers:trials", "officers:toreview", "discovered", "applications" }) do
			truthy(Shell().CardAround(key), key)
		end
	end)

	it("a page that gets the card draws no card of its own", function()
		T.boot(function(M) guild(0)(M) M.useEngine = true end)
		Mock.Slash("/accord")
		local checked = 0
		for _, key in ipairs(pageKeys()) do
			if Shell().CardAround(key) then
				truthy(Shell():Select(key, true), key)
				local view = Shell().views[(Shell().SplitKey(key))]
				deepEq(cardsOf(view.frame), {}, key .. " draws a card of its own: say so in Shell.OWN_CARD")
				checked = checked + 1
			end
		end
		truthy(checked >= 20, "the pages were looked at")
		T.boot(function(M) M.pageMenu = "side" M.features = { discovery = true } M.guild.Leave() end)
		Mock.Slash("/accord")
		for _, key in ipairs({ "discovered", "applications" }) do
			truthy(Shell():Select(key, true), key)
			deepEq(cardsOf(Shell().views[key].frame), {}, key)
		end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the card around a page", function()
	before_boot(guild(3))

	it("is drawn by the shell where the page is anchored: 14 points inside it, the menu's room at its left", function()
		Mock.Slash("/accord roster")
		panel(1380)
		local c = content()
		truthy(c.cardOn); truthy(c.card:IsShown()); eq(c.page, c.card)
		anchored(c.card, 1, "TOPLEFT", c.bar, "BOTTOMLEFT", 220, -12, "the card")
		anchored(c.card, 2, "BOTTOMRIGHT", c, "BOTTOMRIGHT", -16, 16, "the card")
		anchored(c.body, 1, "TOPLEFT", c.card, "TOPLEFT", 14, -14, "the page in the card")
		anchored(c.body, 2, "BOTTOMRIGHT", c.card, "BOTTOMRIGHT", -14, 14, "the page in the card")
		truthy(c.body:GetFrameLevel() > c.card:GetFrameLevel(), "the page lies over its card")
		eq(Shell().views.roster.frame:GetParent(), c.body)
	end)

	it("is the surface of the Bank's card, in the same tokens", function()
		Mock.Slash("/accord roster")
		local fill = content().card.parts.fill
		eq(fill._asset, "rr_fill_12")
		eq(content().card.parts.ring, nil, "no border")
	end)

	it("is not there around a page that has cards of its own: that page has the whole space", function()
		Mock.Slash("/accord roster")
		panel(1380)
		local c = content()
		Shell():Select("bank", true)
		falsy(c.cardOn); falsy(c.card:IsShown()); eq(c.page, c.body)
		anchored(c.body, 1, "TOPLEFT", c.bar, "BOTTOMLEFT", 220, -12, "the Bank")
		anchored(c.body, 2, "BOTTOMRIGHT", c, "BOTTOMRIGHT", -16, 16, "the Bank")
		Shell():Select("characters", true)
		truthy(c.card:IsShown()); eq(c.page, c.card)
		anchored(c.body, 1, "TOPLEFT", c.card, "TOPLEFT", 14, -14, "back in the card")
	end)

	it("is only there while the menu is open: not as icons, not over the page, not with the tabs, not in the guild window", function()
		Mock.Slash("/accord roster")
		panel(1380)
		local c = content()
		truthy(c.card:IsShown())
		c.bar.menu:Click()
		eq(c.menuForm, "icons"); falsy(c.card:IsShown()); eq(c.page, c.body)
		anchored(c.body, 1, "TOPLEFT", c.bar, "BOTTOMLEFT", 76, -12, "as icons")
		c.bar.menu:Click()
		truthy(c.card:IsShown())
		panel(1000)   -- a narrow panel: icons, and the button opens the menu over the page
		falsy(c.card:IsShown()); eq(c.menuForced, true)
		c.bar.menu:Click()
		truthy(c.menuOver); falsy(c.card:IsShown())
		c.bar.menu:Click()
		panel(1380)
		truthy(c.card:IsShown())
		setting("top")
		falsy(c.cardOn); falsy(c.card:IsShown()); eq(c.page, c.body)
		anchored(c.body, 1, "TOPLEFT", c.bar, "BOTTOMLEFT", 0, -12, "with the tabs the page is as before")
		setting("side")
		truthy(c.card:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("is not there in a destination with one page and no views, which has no menu", function()
		T.boot(function(M) guild(3)(M) M.features = { discovery = false } end)
		Mock.Slash("/accord roster")
		panel(1380)
		-- Guild has five pages; a destination of one page and no views shows no menu (SPEC-04 §10.2)
		local one
		for _, d in ipairs(Shell():DestList()) do if #Shell():PageList(d.id) == 1 then one = d.id end end
		if one then
			Shell():SelectDest(one)
			isNil(content().menuForm); falsy(content().card:IsShown())
		end
		eq(#Mock.errors, 0)
	end)

	it("gives a page its size once: the same frame anchored again only when the card comes or goes", function()
		Mock.Slash("/accord roster")
		panel(1380)
		local c = content()
		local body, card = counting(c.body), counting(c.card)
		Shell():Select("characters", true)   -- card to card
		Shell():Select("search", true)
		Shell():Select("timers", true)
		eq(body.n, 0, "the body was not anchored again"); eq(card.n, 0, "nor the card")
		Shell():Select("bank", true)          -- card to none
		eq(body.n, 1); eq(card.n, 0)
		Shell():Select("progress", true)      -- none to none (both have their own)
		eq(body.n, 1)
		Shell():Select("roster", true)        -- none to card
		eq(body.n, 2); eq(card.n, 1)
		-- and a page is built after the shell gave it its place: its frame has the size of the card inside
		local built = Shell().views.mentors.frame
		isNil(built)
		Shell():Select("mentors", true)
		eq(Shell().views.mentors.frame:GetParent(), c.body)
		eq(#Mock.errors, 0)
	end)

	it("takes the global search with it: the panel of the search covers the card", function()
		Mock.Slash("/accord roster")
		panel(1380)
		local c = content()
		A().GlobalSearchView:Open("")
		local f = A().GlobalSearchView:Frame()
		anchored(f, 2, "BOTTOMRIGHT", c.card, "BOTTOMRIGHT", 0, 0, "over the card")
		A().GlobalSearchView:Close()
		Shell():Select("bank", true)
		A().GlobalSearchView:Open("")
		anchored(A().GlobalSearchView:Frame(), 2, "BOTTOMRIGHT", c.body, "BOTTOMRIGHT", 0, 0, "over the page that has none")
		A().GlobalSearchView:Close()
		eq(#Mock.errors, 0)
	end)

	it("works with both values of the setting for every page: the page frame is the card or the body, never both", function()
		for _, where in ipairs({ "side", "top" }) do
			setting(where)
			Mock.Slash("/accord roster")
			panel(1380)
			for _, key in ipairs(pageKeys()) do
				if Shell():Select(key, true) then
					local c = content()
					local want = where == "side" and c.menuForm == "open" and Shell().CardAround(key)
					eq(c.card:IsShown(), want == true, where .. " " .. key)
					eq(c.page, want and c.card or c.body, where .. " " .. key)
				end
			end
		end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the line of the new engine at the foot of a page (UI/RecordState.lua)", function()
	local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"
	before_boot(function(M)
		M.pageMenu = "side"
		M.useEngine, M.features = true, { raid = true, bulletin = true, discovery = true }
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end)
	local function accept(rec)
		rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
		return A().Store:Accept("handbook", rec, { sender = rec.author == OFF and "Officer" or "Bob", dist = "GUILD" })
	end
	local function conflict()
		truthy(accept({ id = "P:rules", author = OFF, title = "Rules", body = "One.", order = 10 }))
		Mock.Advance(2)
		Mock.unseen = true
		truthy(accept({ id = "P:rules", author = OFF, title = "Rules", body = "Two.", order = 10, time = GetServerTime() }))
		Mock.unseen = nil
		local facade = A().Engine.Live.Facade()
		for set in pairs(facade:Survey()) do A().Bus:Emit("RECORD_STATE_CHANGED", set) end
	end

	it("has a place: under the card, as wide as the page, 24 points high", function()
		conflict()
		truthy(Shell():OpenView("handbook"))
		panel(1380)
		local c, s = content(), content().states
		truthy(s:IsShown()); eq(c.statesHeight, A().RecordState.STRIP)
		eq(s:GetNumPoints(), 2)
		anchored(s, 1, "TOPLEFT", c.card, "BOTTOMLEFT", 0, 0, "under the card")
		anchored(s, 2, "TOPRIGHT", c.card, "BOTTOMRIGHT", 0, 0, "under the card")
		eq(s:GetHeight(), 24)
		-- the card gave up the room: its foot is the strip's height higher
		anchored(c.card, 2, "BOTTOMRIGHT", c, "BOTTOMRIGHT", -16, 16 + 24, "the card above the line")
		matches(s.text:GetText(), "Two versions")
	end)

	it("has a place with no card too: under the page, and with the tabs at the top", function()
		conflict()
		local c = content()
		Shell().OWN_CARD.handbook = true   -- as a page that has cards of its own
		truthy(Shell():OpenView("handbook"))
		panel(1380)
		c, s = content(), content().states
		falsy(c.card:IsShown()); eq(c.page, c.body)
		anchored(s, 1, "TOPLEFT", c.body, "BOTTOMLEFT", 0, 0, "under the page")
		anchored(s, 2, "TOPRIGHT", c.body, "BOTTOMRIGHT", 0, 0, "under the page")
		Shell().OWN_CARD.handbook = nil
		setting("top")
		falsy(c.card:IsShown())
		anchored(s, 1, "TOPLEFT", c.body, "BOTTOMLEFT", 0, 0, "the tabs")
		setting("side")
		anchored(s, 1, "TOPLEFT", c.card, "BOTTOMLEFT", 0, 0, "the card is back, and the line follows")
		eq(#Mock.errors, 0)
	end)

	it("is anchored once, and follows the page when the menu closes", function()
		conflict()
		truthy(Shell():OpenView("handbook"))
		panel(1380)
		local c, s = content(), content().states
		local n = counting(s)
		Shell():UpdateStates(); Shell():UpdateStates()
		eq(n.n, 0, "nothing moved")
		c.bar.menu:Click()
		anchored(s, 1, "TOPLEFT", c.body, "BOTTOMLEFT", 0, 0, "as icons")
		eq(n.n, 1)
	end)

	it("says nothing, and has no frame, when the engine is off (a newer file, or a test that does not start it)", function()
		T.boot(guild(3))
		Mock.Slash("/accord handbook")
		isNil(content().states)
		eq(content().statesHeight or 0, 0)
		anchored(content().card, 2, "BOTTOMRIGHT", content(), "BOTTOMRIGHT", -16, 16, "the whole height")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the last page", function()
	before_boot(guild(3))

	it("every page of every destination can be remembered, Played with and Blacklist too", function()
		local known = {}
		for _, v in ipairs(A().Config.VIEWS) do known[v] = true end
		for id in pairs(Shell().views) do truthy(known[id], id .. " is not in Config.VIEWS: it would not be the last page") end
		for _, id in ipairs({ "partners", "blacklist" }) do
			Mock.Slash("/accord " .. id)
			eq(Shell().selected, id)
			eq(A().Config:Get("char.ui.lastView"), id)
		end
	end)

	it("opens on it at the next login", function()
		for _, id in ipairs({ "partners", "blacklist" }) do
			T.boot(function(M) guild(3)(M) AzerothAccordCharDB = { schemaVersion = 1, ui = { lastView = id } } end)
			eq(A().Config:Get("char.ui.lastView"), id)
			Mock.Slash("/accord")
			eq(Shell().selected, id)
		end
		eq(#Mock.errors, 0)
	end)
end)
