-- The like interface (M4.3; SPEC-07 LIKE-01, LIKE-04, LIKE-05, LIKE-08): the Reputation view with one row per account
-- sorted by likes, the Like button with its confirmation, the pending state, the Likes section of the member card and
-- the Likes column of the roster.
local function A() return AzerothAccord end
local function L() return AzerothAccord.Likes end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ReputationView end
local function Card() return AzerothAccord.MemberCard end

local ME = "Player-1-0000A001"
local OFF, BOB, BOBALT, CAT, DAN = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000CA7", "Player-1-00000DA1"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = true },
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		{ name = "Bobalt", level = 20, class = "WARRIOR", rank = 4, guid = BOBALT, online = false },
		{ name = "Cat", level = 58, class = "ROGUE", rank = 3, guid = CAT, online = false },
		{ name = "Dan", level = 40, class = "HUNTER", rank = 3, guid = DAN, online = true },
	} }
end

local function account(guid, chars, token)
	local list = {}
	for i, g in ipairs(chars) do list[i] = { guid = g, name = "C" .. i } end
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = token, chars = list,
		main = chars[1] }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

local function entry(p, target)
	local rec = { id = p:sub(1, 16) .. ":" .. target, author = OFF, rev = 1, time = GetServerTime(), pseudonym = p, target = target, day = 20260101 }
	S():Records("likes")[rec.id] = rec
	A().Bus:Emit("STORE_CHANGED", "likes", rec.id, "remote")
end

local function world()
	account(ME, { ME }, "MYTOKEN")
	account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
	account(CAT, { CAT }, "CATTOKEN")
	entry(("11"):rep(16), BOB); entry(("22"):rep(16), BOBALT); entry(("11"):rep(16), BOBALT)
	entry(("33"):rep(16), CAT); entry(("44"):rep(16), CAT)
	entry(("55"):rep(16), DAN)
end

local function names(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.name .. "=" .. r.total end
	return out
end

local function shownRows()
	local out = {}
	local f = V().modes.likes.frame
	for _, row in ipairs(f.table.rows) do if row:IsShown() then out[#out + 1] = row end end
	return out
end

local function rowOf(name)
	for _, row in ipairs(shownRows()) do if row.data.name == name then return row end end
end

local function head(id)
	for _, b in ipairs(V().modes.likes.frame.table.heads) do if b.col.id == id then return b end end
end

describe("the rows", function()
	before_boot(function() guild() end)

	it("one row per account, the main shown, sorted by likes with shared places", function()
		world()
		local rows = V().LikeRows()
		deepEq(names(rows), { "Bob=2", "Cat=2", "Dan=1", "Officer=0", "Testchar=0" })
		eq(rows[1].chars, 2); eq(rows[1].guid, BOB)
		eq(rows[1].place, 1); eq(rows[2].place, 1); eq(rows[3].place, 3); eq(rows[4].place, 4); eq(rows[5].place, 4)
		eq(rows[1].state, "can"); eq(rows[5].state, "self")
		truthy(rows[1].online)
	end)

	it("sorts by name both ways and by fewest likes", function()
		world()
		deepEq(names(V().LikeRows({ sort = { key = "name" } })), { "Bob=2", "Cat=2", "Dan=1", "Officer=0", "Testchar=0" })
		deepEq(names(V().LikeRows({ sort = { key = "name", desc = true } })), { "Testchar=0", "Officer=0", "Dan=1", "Cat=2", "Bob=2" })
		deepEq(names(V().LikeRows({ sort = { key = "likes", desc = false } })), { "Officer=0", "Testchar=0", "Dan=1", "Bob=2", "Cat=2" })
	end)

	it("the search finds an account by any of its characters", function()
		world()
		deepEq(names(V().LikeRows({ search = "bobal" })), { "Bob=2" })
		deepEq(names(V().LikeRows({ search = "zzz" })), {})
	end)

	it("a badge by the share of the likes out of the players in the top five ranks", function()
		local B = V().BadgeFor
		eq(B(0, 40), "heart_broken"); eq(B(3, 0), "crown")
		for _, c in ipairs({ { 1, "kid_star" }, { 4, "kid_star" }, { 5, "military_tech" }, { 10, "military_tech" },
				{ 11, "workspace_premium" }, { 20, "workspace_premium" }, { 21, "emoji_events" }, { 30, "emoji_events" },
				{ 31, "crown" }, { 90, "crown" } }) do
			eq(B(c[1], 40), c[2], c[1] .. " of 40")
		end
		eq(select(2, B(90, 40)), 100)
		world()
		local rows = V().LikeRows()
		-- ranks 1, 3 and 4 count, a rank of 5 or more does not
		eq(rows[1].players, 5); eq(rows[1].percent, 40); eq(rows[1].badge, "workspace_premium")
		Mock.guild.members[2].rank, Mock.guild.members[3].rank = 5, 7
		A().Roster:MarkDirty()
		eq(V().LikeRows()[1].players, 4)
	end)

	it("never shows who gave a like: a row has totals and the player's own state only", function()
		world()
		for _, row in ipairs(V().LikeRows()) do
			for k in pairs(row) do
				truthy(k == "key" or k == "guid" or k == "name" or k == "classFile" or k == "level" or k == "online" or k == "chars"
					or k == "names" or k == "total" or k == "state" or k == "place" or k == "isMain" or k == "battleTag" or k == "discord"
					or k == "hours" or k == "top" or k == "players" or k == "badge" or k == "percent", k)
			end
		end
	end)
end)

describe("the view", function()
	-- the two clicks are M4's like: with bulletin (M14.5) on it asks in a dialog (Tests/test_kudos.lua)
	before_boot(function(M) guild() M.features = { bulletin = false } end)

	local function open()
		world()
		Mock.Slash("/accord reputation")
		Mock.Advance(1)
	end

	it("opens with /accord reputation: a heart, a badge, the name, the contacts, last online and the total", function()
		open()
		truthy(V().frame:IsVisible())
		local rows = shownRows()
		eq(#rows, 5)
		eq(rows[1].cells.name:GetText(), "Bob  +1"); eq(rows[1].cells.likes:GetText(), "2")
		isNil(rows[1].cells.level); isNil(rows[1].cells.rank); eq(rows[1].cells.lastOnline:GetText(), "Online")
		eq(rows[1].cells.battleTag:GetText(), ""); eq(rows[1].cells.discord:GetText(), "")
		isNil(rows[1].cells.chars); isNil(rows[1].cells.place)
		truthy(rows[1].like:IsShown())
		deepEq(rows[1].like.icon._texCoord, { A().Assets.IconCoords("favorite") }, "outlined: not given yet")
		truthy(rows[1].badge:IsShown()); falsy(rows[1].mark:IsShown())
		deepEq(rows[1].badge._texCoord, { A().Assets.IconCoords("workspace_premium", true) })
		local none = rowOf("Officer")
		truthy(none.badge:IsShown())
		deepEq(none.badge._texCoord, { A().Assets.IconCoords("heart_broken", true) }, "no likes yet")
		-- the badge is in the class colour: a priest's and a mage's
		RAID_CLASS_COLORS = { PRIEST = { r = 1, g = 1, b = 1 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
		V():Redraw()
		rows = shownRows()
		none = rowOf("Officer")
		for _, row in ipairs({ none, rows[1] }) do
			local c = RAID_CLASS_COLORS[row.data.classFile]
			local r, g, b = row.badge:GetVertexColor()
			near(r, c.r, 1e-6); near(g, c.g, 1e-6); near(b, c.b, 1e-6)
		end
		RAID_CLASS_COLORS = nil
		falsy(rows[1].cells.name:CanWordWrap(), "a long name is cut, never wrapped")
		local mine = rowOf("Testchar")
		falsy(mine.like:IsShown())
		eq(mine.cells.name:GetText(), "Testchar (you)")
		A().GuildKey:Data().likes = { given = { [CAT] = GetServerTime() }, queue = {} }
		V():Changed()
		Mock.Advance(1)
		local liked = rowOf("Cat")
		deepEq(liked.like.icon._texCoord, { A().Assets.IconCoords("favorite", true) }, "filled: given")
		liked.like:Click()
		eq(L():StateOf(CAT), "given")
	end)

	it("a like needs two clicks; then the heart is a clock while no officer is online", function()
		open()
		local row = rowOf("Cat")
		row.like:Click()
		eq(row.like.look, "armed")
		deepEq(row.like.tip, { "Click again to confirm: a like cannot be taken back" })
		eq(L():StateOf(CAT), "can", "nothing given yet")
		row.like:Click()
		eq(L():StateOf(CAT), "pending")
		Mock.Advance(1)
		local again = rowOf("Cat")
		eq(again.like.look, "pending")
		deepEq(again.like.icon._texCoord, { A().Assets.IconCoords("schedule") })
		contains(table.concat(Mock.PlainOutput(), " "), "Your like for Cat is on its way")
	end)

	it("the confirmation expires", function()
		open()
		rowOf("Dan").like:Click()
		Mock.Advance(V().LIKE_CONFIRM + 1)
		rowOf("Dan").like:Click()
		eq(L():StateOf(DAN), "can")
	end)

	it("sorts from the header and filters from the panel's search box", function()
		open()
		head("name"):Click()
		eq(shownRows()[1].data.name, "Bob")
		head("name"):Click()
		eq(shownRows()[1].data.name, "Testchar")
		Mock.TypeInto(A().Shell.content.bar.search, "dan")
		eq(#shownRows(), 1)
		eq(shownRows()[1].cells.name:GetText(), "Dan")
	end)

	it("shows the shared BattleTag and Discord name of an account, escaped; the own ones from the game", function()
		world()
		S():Records("contacts")[BOBALT] = { id = BOBALT, author = BOBALT, rev = 1, time = GetServerTime(), battleTag = "Bob#1234",
			discord = "bob.mage" }
		A().Config:Set("account.settings.discord", "me.here")
		local by = {}
		for _, r in ipairs(V().LikeRows()) do by[r.name] = r end
		eq(by.Bob.battleTag, "Bob#1234"); eq(by.Bob.discord, "bob.mage")
		isNil(by.Cat.battleTag); isNil(by.Cat.discord)
		eq(by.Testchar.discord, "me.here")
		eq(by.Testchar.battleTag, A().Contacts:OwnBattleTag())
		Mock.Slash("/accord reputation")
		Mock.Advance(1)
		eq(rowOf("Bob").cells.battleTag:GetText(), "Bob#1234"); eq(rowOf("Bob").cells.discord:GetText(), "bob.mage")
	end)

	it("a narrow page shows the menu as icons only and leaves last online out", function()
		open()
		local f = V().frame
		f:SetWidth(600)
		V():Layout()
		eq(f.menu:GetWidth(), 56)
		isNil(rowOf("Bob").cells.lastOnline)
		eq(rowOf("Bob").cells.likes:GetText(), "2")
		eq(rowOf("Bob").cells.name:GetText(), "Bob  +1")
		f:SetWidth(900)
		V():Layout()
		eq(f.menu:GetWidth(), 188)
		eq(rowOf("Bob").cells.lastOnline:GetText(), "Online")
	end)

	it("a click on a row opens the member card in the roster", function()
		open()
		rowOf("Cat"):Click()
		eq(A().Shell.selected, "roster")
		truthy(Card():IsShown())
		eq(Card().entry.guid, CAT)
	end)

	it("a refusal of the notary is told in the chat", function()
		open()
		A().Bus:Emit("LIKE_RESULT", DAN, "conflict")
		contains(table.concat(Mock.PlainOutput(), " "), "Your like for Dan was not recorded")
	end)

	it("has its modes in a menu at the left, each with its icon (Groups only for officers; Mentors is a page of Guild)", function()
		open()
		local menu = V().frame.menu
		deepEq(menu.ids, { "likes", "social", "new" })
		local icons = {}
		for i = 1, menu.count do icons[i] = menu.buttons[i].iconName end
		deepEq(icons, { "favorite", "forum", "person_search" })
		local _, rel, at = V().frame.card:GetPoint(1)
		eq(rel, menu); eq(at, "TOPRIGHT")
		menu.buttons[2]:Click()
		eq(V().mode, "social")
		eq(AzerothAccord.Shell.content.tabs:Active(), "reputation", "one row of tabs: the Guild pages")
	end)
end)

describe("the member card and the roster column", function()
	-- M4's two clicks, as above
	before_boot(function(M) guild() M.features = { bulletin = false } end)

	local function lines(guid)
		local d = Card().Describe(A().Roster:ByGUID(guid))
		for _, s in ipairs(d.sections) do if s.id == "likes" then return s.lines end end
	end

	it("shows the account's total and the Like action, confirmed by a second click", function()
		world()
		local l = lines(BOBALT)
		eq(l[1].text, "Likes received: 2 (the same on all this player's characters)")
		eq(l[2].text, "Like this player"); truthy(l[2].action)
		eq(l[2].top, "like"); eq(l[2].label, "Like"); isNil(l[2].note)
		l[2].onClick()
		l = lines(BOBALT)
		eq(l[2].text, "Click again to confirm: a like cannot be taken back")
		eq(l[2].label, "Confirm"); eq(l[2].note, l[2].text, "the warning shows under the row of buttons")
		l[2].onClick()
		eq(lines(BOB)[2].text, "Your like is waiting for an officer with the addon to come online.")
		eq(lines(BOBALT)[2].text, "Your like is waiting for an officer with the addon to come online.")
	end)

	it("says when the player already liked, and has no action on the player's own characters", function()
		world()
		local data = A().GuildKey:Data()
		data.likes = { given = { [CAT] = GetServerTime() }, queue = {} }
		eq(lines(CAT)[2].text, "You liked this player.")
		eq(#lines(ME), 1)
	end)

	it("hides the Like button of the card once given, to any character, from any of the player's own", function()
		world()
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		A().MemberCard:ShowGUID(BOBALT)
		local like = Card().frame.actions.like
		truthy(like:IsShown())
		-- kept in the account-wide saved data (AzerothAccordDB), so every character of this computer sees it
		A().GuildKey:Data().likes = { given = { [BOB] = GetServerTime() }, queue = {} }
		eq(A().Config.db.account.guilds[A().GuildKey:Current()].likes.given[BOB] ~= nil, true)
		A().Bus:Emit("LIKES_UPDATED")
		falsy(like:IsShown())
	end)

	it("the Likes column shows the total, green when liked, grey while pending", function()
		world()
		local M = A().RosterModel
		eq(A().RosterView.LIKE_MARKS.given[1], "favorite"); eq(A().RosterView.LIKE_MARKS.pending[1], "schedule")
		local text, color = M.Cell("likes", A().Roster:ByGUID(BOBALT))
		eq(text, "2"); isNil(color)
		A().GuildKey:Data().likes = { given = { [CAT] = 1 }, queue = { [DAN] = { at = 1, n = "x" } } }
		eq(select(2, M.Cell("likes", A().Roster:ByGUID(CAT))), "green")
		eq(select(2, M.Cell("likes", A().Roster:ByGUID(DAN))), "grey")
		eq(M.SortValue("likes", A().Roster:ByGUID(BOB)), 2)
		Mock.Slash("/accord roster")
		Mock.Advance(2)
		local V, seen = A().RosterView, {}
		local at
		for i, col in ipairs(V.frame.table.columns) do if col.id == "likes" then at = i end end
		for _, row in ipairs(V.frame.table.rows) do
			if row:IsShown() then seen[row.data.entry.guid] = row.cells[at]:GetText() end
		end
		truthy(seen[CAT]:find("|T") ~= nil, "a heart beside the given like")
		truthy(seen[DAN]:find("|T") ~= nil, "a clock beside the pending one")
		eq(seen[BOB]:find("|T"), nil)
	end)
end)
