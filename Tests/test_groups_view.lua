-- The Groups view (M9.7; SPEC-13 §6.10): the filters, the role preselected, the form, applying, the leader's Accept
-- and Decline, the Action Center rows, the notices (the one of a new listing off by default, held in combat and quiet
-- hours), the demo, and the switches: without `groups` no tab, without `actions` no row and no notice.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function G() return AzerothAccord.Groups end
local function M() return AzerothAccord.GroupsModel end
local function View() return AzerothAccord.GroupsView end
local function Shell() return AzerothAccord.Shell end
local function N() return AzerothAccord.Notify end
local function text() return table.concat(Mock.PlainOutput(), "\n") end

local ME, BOB, ANN, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000C0C"
local DEADMINES, STOCKADE, MOLTEN = 36, 34, 409

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Bob", level = 20, class = "MAGE", rank = 3, guid = BOB, online = true },
		{ name = "Ann", level = 60, class = "PRIEST", rank = 3, guid = ANN, online = true },
		{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = true },
	} }
end

local function player(level, class)
	return function(Mk)
		Mk.player.level, Mk.player.classFile = level, class
	end
end

local function on(Mk) Mk.features = { groups = true, actions = false } guild() player(20, "PALADIN")(Mk) end
local function both(Mk) on(Mk) Mk.features = { groups = true, actions = true } end

local function hear(msg, sender) A().Bus:Emit("NET_MESSAGE", msg, sender, "WHISPER") end

local serial = 0
-- A listing heard from its leader.
local function listing(author, name, fields)
	serial = serial + 1
	local t = GetServerTime()
	local rec = { id = author .. ":" .. serial, author = author, rev = 1, time = t, kind = "dungeon", act = DEADMINES,
		min = 15, max = 25, size = 5, have = 1, need = { t = 1, h = 1, d = 2 }, created = t, ends = t + 7200, status = "open" }
	for k, v in pairs(fields or {}) do rec[k] = v end
	eq(S():Receive("groups", { rec }, name, "GUILD"), 1, "the listing is taken")
	return rec
end

local function ids(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.id end
	return out
end

local function apply(sender, id, role, comment)
	hear({ t = "GAPP", g = id, k = "apply", r = role, c = comment, l = 20 }, sender)
end

local function form(change)
	local v = M().Defaults("dungeon", DEADMINES)
	for k, x in pairs(change or {}) do v[k] = x end
	return v
end

local function open()
	truthy(Shell():OpenView("groups"))
	return View().frame
end

local function click(button) button:GetScript("OnClick")(button) end

describe("the Groups view, the switch `groups` off", function()
	before_boot(function(Mk) Mk.features = { actions = true, groups = false } guild() end)

	it("has no tab, no command, no help line, no Settings row, no Action Center row or chip", function()
		Mock.Slash("/accord")
		for _, v in ipairs(Shell():ViewList()) do truthy(v.id ~= "groups") end
		isNil(Shell().content.tabs.buttons.groups)
		falsy(Shell():Select("groups"))
		falsy(View():ShowMine())
		falsy(View():ShowListing("x"))
		Mock.Slash("/accord help")
		falsy(text():find("/accord groups", 1, true))
		Mock.Slash("/accord groups")
		contains(text(), "Unknown command 'groups'")
		isNil(View().frame)
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do truthy(def.id ~= "groups") end
		for _, c in ipairs(A().ActionsView.Chips()) do truthy(c.id ~= "groups") end
		eq(#G():ActionRows(), 0)
		A().Bus:Emit("GROUPS_CHANGED", "x")
		eq(#N():Entries(), 0)
		eq(#Mock.errors, 0)
	end)
end)

describe("the Groups view, `groups` on and `actions` off", function()
	before_boot(on)

	it("shows the tab and the command, but no Action Center row and no notice", function()
		Mock.Slash("/accord help")
		contains(text(), "/accord groups")
		Mock.Slash("/accord groups")
		eq(Shell().selected, "groups")
		isNil(Shell().views.groups.failed)
		local rec = M().Submit(form())
		truthy(rec)
		local id = M().Own().id
		apply("Bob", id, "d")
		eq(M().ApplicantCount(), 1)
		eq(A().Actions:Count(), 0)
		listing(ANN, "Ann")
		Mock.Advance(10)
		eq(#N():Entries(), 0)
		eq(#Mock.errors, 0)
	end)

	it("asks the guild for the open listings when it opens, at most once in ten minutes", function()
		local before = G().state.stats.asks
		open()
		eq(G().state.stats.asks, before + 1)
		Shell():Select("roster")
		Shell():Select("groups")
		eq(G().state.stats.asks, before + 1)
	end)
end)

describe("the list and its filters", function()
	before_boot(on)

	local dungeon, raid, quest
	local function three()
		dungeon = listing(BOB, "Bob", { note = "quests first", created = GetServerTime() - 30 })
		raid = listing(ANN, "Ann", { kind = "raid", act = MOLTEN, size = 40, min = 60, max = 60, need = { t = 2 },
			created = GetServerTime() - 20 })
		quest = listing(OFF, "Boss", { kind = "quest", act = "Westfall", min = 10, max = 30, need = { h = 1 },
			meet = "the tower", created = GetServerTime() - 10 })
	end

	it("lists the newest first and hides what is outside the player's level, unless asked", function()
		three()
		deepEq(ids(M().Rows()), { quest.id, dungeon.id })
		M().SetFits(false)
		deepEq(ids(M().Rows()), { quest.id, raid.id, dungeon.id })
		eq(A().Config:Get("account.settings.groupFilter").fits, false, "saved")
	end)

	it("filters by type, activity, role and the search text", function()
		three()
		M().SetFits(false)
		M().ToggleKind("raid"); M().ToggleKind("quest")
		deepEq(ids(M().Rows()), { quest.id, raid.id })
		M().ToggleKind("all")
		M().SetActivity("dungeon:" .. DEADMINES)
		deepEq(ids(M().Rows()), { dungeon.id })
		eq(#M().ActivityChoices(), 4, "All activities and the three held")
		M().SetActivity("")
		M().ToggleRole("h")
		deepEq(ids(M().Rows()), { quest.id, dungeon.id })
		M().ToggleRole("h")
		M().SetSearch("TOWER")
		deepEq(ids(M().Rows()), { quest.id })
		M().SetSearch("bob")
		deepEq(ids(M().Rows()), { dungeon.id })
	end)

	it("has a chip for All, Dungeon, Raid, Quest and PvP only", function()
		local function chips(list)
			local out = {}
			for i, c in ipairs(list) do out[i] = c.id end
			return out
		end
		deepEq(chips(M().KindChips()), { "all", "dungeon", "raid", "quest", "pvp" })
		local f = open().holders.list
		local shown = {}
		for _, c in ipairs(f.kinds.buttons) do
			if c:IsShown() then shown[#shown + 1] = c.label:GetText() end
		end
		deepEq(shown, { "All", "Dungeon", "Raid", "Quest", "PvP" })
	end)

	it("shows the listings of the kinds without a chip under All only", function()
		M().SetFits(false)
		local kinds = { "elite", "farm", "prof", "help", "other" }
		for i, kind in ipairs(kinds) do
			listing(BOB, "Bob", { kind = kind, act = "QZ " .. kind, created = GetServerTime() - 10 + i })
		end
		local seen = {}
		for _, row in ipairs(M().Rows()) do seen[row.rec.kind] = true end
		for _, kind in ipairs(kinds) do truthy(seen[kind], kind .. " shows under All") end
		for _, chip in ipairs({ "dungeon", "raid", "quest", "pvp" }) do
			M().ToggleKind(chip)
			eq(#M().Rows(), 0, "none of them is under " .. chip)
			M().ToggleKind("all")
		end
		eq(#M().Rows(), #kinds)
	end)

	it("has a button for tank, healer and damage whatever the class, each with its icon and a tooltip", function()
		A().Compat.Player.ClassFile = function() return "MAGE" end
		local roles, icons = {}, {}
		for i, c in ipairs(M().RoleChoices()) do
			roles[i], icons[i] = c.id, c.icon
			eq(c.tip[1], c.text)
			eq(#c.tip, 2)
		end
		deepEq(roles, { "t", "h", "d" })
		deepEq(icons, { "role_tank", "role_healer", "role_damage" })
		local f = open().holders.list
		eq(#f.roles, 3)
		for i, chip in ipairs(f.roles) do
			truthy(chip:IsShown())
			deepEq(chip.icon._texCoord, { A().Assets.IconCoords(icons[i], true) }, "filled while off too")
		end
	end)

	it("toggles the roles together from their buttons, tank included", function()
		three()
		M().SetFits(false)
		local f = open().holders.list
		local tank, healer = f.roles[1], f.roles[2]
		click(tank)
		truthy(tank:IsSelected()); falsy(healer:IsSelected())
		deepEq(tank.icon._texCoord, { A().Assets.IconCoords("role_tank", true) }, "filled while on")
		deepEq(ids(View().shown), { raid.id, dungeon.id })
		click(healer)
		deepEq(ids(View().shown), { quest.id, raid.id, dungeon.id })
		click(tank)
		deepEq(ids(View().shown), { quest.id, dungeon.id })
		deepEq(A().Config:Get("account.settings.groupFilter").roles, { h = true })
	end)

	it("switches Fits my level from its button, which keeps its icon", function()
		three()
		local f = open().holders.list
		local fits = f.fits
		truthy(fits:IsSelected()); truthy(fits.icon:IsShown()); falsy(fits.check:IsShown())
		deepEq(fits.icon._texCoord, { A().Assets.IconCoords("person_check", true) })
		deepEq(ids(View().shown), { quest.id, dungeon.id })
		local width = fits:GetWidth()
		click(fits)
		falsy(fits:IsSelected())
		deepEq(fits.icon._texCoord, { A().Assets.IconCoords("person_check", true) }, "filled while off too")
		eq(fits:GetWidth(), width, "the same width on and off")
		deepEq(ids(View().shown), { quest.id, raid.id, dungeon.id })
	end)

	it("preselects the saved role of the game's Group Finder, then the group's, then the class's", function()
		local rec = { need = { t = 1, h = 1, d = 1 } }
		eq(G().PreferredRole(rec), "t", "the first the class can take")
		eq(G().PreferredRole({ need = { d = 1 } }), "d")
		UnitGroupRolesAssigned = function() return "HEALER" end
		eq(G().PreferredRole(rec), "h")
		C_LFGListRoles = { GetSavedRoles = function() return { tank = false, healer = false, dps = true } end }
		eq(G().PreferredRole(rec), "d")
		eq(G().PreferredRole({ need = { h = 1 } }), "h", "a saved role that is not needed is passed over")
		isNil(G().SeasonRole(), "no season before M10")
		G().SeasonRole = function() return "t" end
		eq(G().PreferredRole(rec), "t", "M10's declaration comes first")
		G().SeasonRole = function() return nil end
		C_LFGListRoles, UnitGroupRolesAssigned = nil, nil
		A().Compat.Player.ClassFile = function() return "MAGE" end
		isNil(G().PreferredRole({ need = { t = 1 } }))
	end)

	it("applies from the panel under the list and withdraws", function()
		three()
		local f = open()
		eq(#View().shown, 2)
		View():Choose(dungeon.id)
		local d = f.holders.list.detail
		truthy(d:IsShown())
		eq(View().role, "t", "preselected")
		truthy(d.apply:IsShown()); falsy(d.withdraw:IsShown()); falsy(d.manage:IsShown())
		click(d.apply)
		eq(G():Mine(dungeon.id).state, "waiting")
		eq(G():Mine(dungeon.id).r, "t")
		falsy(d.apply:IsShown()); truthy(d.withdraw:IsShown())
		eq((M().Text(View().shown[2], "state"):gsub("|T.-|t ", "")), "Applied as Tank, waiting")
		click(d.withdraw)
		isNil(G():Mine(dungeon.id))
		eq(said(d.status), "Application withdrawn.")
		eq(#Mock.errors, 0)
	end)

	it("offers no Apply outside the levels, and shows a closed listing as closed", function()
		three()
		local info = M().Detail(raid.id)
		falsy(info.canApply)
		eq(info.hint, "Your level is outside the levels of this group.")
		Mock.guild.members[1].online = false
		Mock.Fire("GUILD_ROSTER_UPDATE")
		info = M().Detail(dungeon.id)
		falsy(info.canApply)
		eq(info.state, "Leader offline")
		isNil(M().Detail("nothing:1"))
	end)
end)

describe("the form", function()
	before_boot(on)

	it("starts from the activity's levels and size, the player's instances first", function()
		local list = M().ActivityList("dungeon")
		local row = A().GroupActivities:Get(list[1].id)
		truthy(row.min <= 20 and row.max >= 20)
		local v = M().Defaults("dungeon", STOCKADE)
		eq(v.act, STOCKADE); eq(v.min, "22"); eq(v.max, "30"); eq(v.size, "5")
		eq(M().Defaults("help").size, "2")
		for _, kind in ipairs({ "dungeon", "raid" }) do
			for _, c in ipairs(M().ActivityList(kind)) do
				local d = M().Defaults(kind, c.id)
				truthy(d.t + d.h + d.d <= d.size - 1, kind .. " " .. c.id .. ": the defaults fit the instance")
			end
		end
	end)

	it("says what is wrong and posts nothing", function()
		local cases = {
			{ { min = "ten" }, "Check the levels: from 1 to the highest level, minimum first." },
			{ { min = "30", max = "20" }, "Check the levels: from 1 to the highest level, minimum first." },
			{ { size = "9" }, "Check the group size: 2 to 40, no more than the instance takes." },
			{ { have = "-1" }, "The players in the group must be at least 1 and fewer than the group size." },
			{ { t = "x" }, "Ask for at least one role, and no more players than the free places." },
			{ { t = "0", h = "0", d = "" }, "Ask for at least one role, and no more players than the free places." },
			{ { kind = "quest", act = "  " }, "Say what the group is for." },
		}
		for _, c in ipairs(cases) do
			local ok, why = M().Submit(form(c[1]))
			falsy(ok); eq(why, c[2])
		end
		eq(#G():List(), 0)
	end)

	it("asks before replacing the open listing, then updates and closes it", function()
		truthy((M().Submit(form({ note = "first" }))))
		local first = M().Own().id
		local ok, why, ask = M().Submit(form({ note = "second" }))
		falsy(ok); truthy(ask); contains(why, "Click again")
		eq(M().Own().id, first)
		truthy((M().Submit(form({ note = "second" }), true)))
		truthy(M().Own().id ~= first)
		Mock.Advance(11)
		truthy((M().Update(form({ note = "third", have = "2", t = "0" }))))
		Mock.Advance(11)
		local rec = M().Own()
		eq(rec.note, "third"); eq(rec.have, 2); eq(rec.need.t, 0)
		truthy((M().Close()))
		isNil(M().Own())
		falsy((M().Close()))
	end)

	it("does not undo an Accept with the numbers the form was filled with", function()
		truthy((M().Submit(form())))
		open()
		View():ShowPage("form")
		local f = View().frame.holders.form
		local id = M().Own().id
		apply("Bob", id, "h")
		Mock.Advance(11)
		truthy((M().Accept("Bob")))
		eq(f.boxes.h:GetText(), "0", "the untouched fields follow the group")
		f.boxes.note:SetText("one healer found")
		click(f.update)
		Mock.Advance(11)
		local rec = M().Own()
		eq(rec.need.h, 0); eq(rec.have, 2); eq(rec.note, "one healer found")
		-- an Accept still waiting to be written is kept too
		apply("Ann", id, "d")
		truthy((M().Accept("Ann")))
		f.boxes.meet:SetText("at the gate")
		click(f.update)
		Mock.Advance(11)
		rec = M().Own()
		eq(rec.need.d, 1); eq(rec.have, 3); eq(rec.meet, "at the gate"); eq(rec.note, "one healer found")
		eq(#Mock.errors, 0)
	end)

	it("works from the buttons of the page", function()
		open()
		View():ShowPage("form")
		local f = View().frame.holders.form
		eq(f.kind:Selected(), "dungeon")
		notNil(f.instance:Selected())
		falsy(f.update:IsShown())
		f.boxes.note:SetText("bring water")
		click(f.post)
		local own = M().Own()
		notNil(own)
		eq(own.note, "bring water")
		truthy(f.update:IsShown()); truthy(f.close:IsShown())
		click(f.post)
		eq(f.post:GetLabel(), "Close the old one and post")
		eq(M().Own().id, own.id)
		Mock.Advance(View().CONFIRM_SECONDS + 1)
		eq(f.post:GetLabel(), "Post")
		f.kind:Select("quest")
		truthy(f.actText:IsShown()); falsy(f.instance:IsShown())
		eq(said(f.boxes.note), "bring water", "the note stays when the type changes")
		click(f.close)
		isNil(M().Own())
		eq(#Mock.errors, 0)
	end)
end)

describe("the leader's applicants", function()
	before_boot(both)

	local function posted()
		truthy((M().Submit(form())))
		return M().Own().id
	end

	it("lists them with Accept and Decline, which invite and answer", function()
		local id = posted()
		apply("Bob", id, "d", "ready")
		Mock.Advance(2)
		apply("Ann", id, "h")
		open()
		truthy(View():ShowMine())
		local f = View().frame.holders.mine
		eq(#View().shownApplicants, 2)
		local a = View().shownApplicants[1]
		eq(a.name, "Bob"); eq(a.comment, "ready"); eq(M().ApplicantText(a, "level"), "20")
		eq(Shell().BadgeText(Shell().views.groups), "2")
		local rows = f.table:VisibleRows()
		click(rows[1].accept)
		deepEq(Mock.group.invites, { "Bob" })
		eq(#View().shownApplicants, 1)
		click(f.table:VisibleRows()[1].decline)
		eq(#View().shownApplicants, 0)
		deepEq(Mock.group.invites, { "Bob" }, "Decline invites nobody")
		eq(said(f.status), "Application declined.")
		eq(#Mock.errors, 0)
	end)

	it("says why an invitation cannot go", function()
		local id = posted()
		apply("Bob", id, "d")
		Mock.group.Set{ members = { { name = "Ann", guid = ANN } } }
		Mock.group.notLeader = true
		local ok, why = M().Accept("Bob")
		falsy(ok); eq(why, "Only the leader of your party or raid can invite.")
		Mock.group.notLeader = nil
		eq(M().ApplicantCount(), 1)
	end)

	it("puts one urgent row per applicant in the Action Center, which goes when answered", function()
		local id = posted()
		apply("Bob", id, "d", "ready")
		apply("Ann", id, "h")
		Mock.Advance(1)
		local rows = A().Actions:Refresh()
		eq(#rows, 2)
		eq(rows[1].provider, "groups"); eq(rows[1].urgency, 3)
		local titles = { rows[1].title, rows[2].title }
		contains(titles, "Bob wants to join as damage"); contains(titles, "Ann wants to join as healer")
		A().Actions:Open(rows[1])
		eq(Shell().selected, "groups"); eq(View().pageId, "mine")
		truthy((M().Decline("Bob")))
		eq(#A().Actions:Refresh(), 1)
		M().Close()
		eq(#A().Actions:Refresh(), 0)
	end)

	it("posts an alert for a new applicant, which opens the applicants", function()
		local id = posted()
		apply("Bob", id, "d")
		local e = N():Entries()[1]
		eq(e.module, "groups"); eq(e.kind, "applicant"); eq(e.level, "alert")
		eq(N().Text(e), "Bob wants to join as damage")
		apply("Bob", id, "d", "again")
		eq(#N():Entries(), 1, "the same application is told once")
		View().pageId = "list"
		truthy(N():Open(e))
		eq(View().pageId, "mine")
	end)

	it("gives the leader a box on screen for each applicant, and the candidate one for the answer", function()
		Mock.Advance(400)
		truthy(A().SettingsModel.SetKind("groups", "match", false))   -- the listing below is not what is looked at
		local id = posted()
		apply("Bob", id, "d")
		apply("Ann", id, "h")
		Mock.Advance(5)
		local toast = AzerothAccord.Toast
		eq(toast.shown[1].text:GetText(), "Bob wants to join as damage")
		eq(toast.shown[2].text:GetText(), "Ann wants to join as healer")
		Mock.Advance(toast.SECONDS + 1)
		apply("Bob", id, "d")
		Mock.Advance(5)
		falsy(toast.frame:IsShown(), "once each")
		local rec = listing(ANN, "Ann")
		truthy((M().Apply(rec.id, "d")))
		hear({ t = "GAPP", g = rec.id, k = "accept" }, "Ann")
		hear({ t = "GAPP", g = rec.id, k = "accept" }, "Ann")
		Mock.Advance(5)
		eq(toast.frame.text:GetText(), "Ann accepted you: watch for the invitation")
		Mock.Advance(toast.SECONDS + 1)
		falsy(toast.frame:IsShown())
	end)

	it("tells the candidate the leader's answer", function()
		local rec = listing(ANN, "Ann")
		truthy((M().Apply(rec.id, "d")))
		hear({ t = "GAPP", g = rec.id, k = "accept" }, "Ann")
		local found
		for _, e in ipairs(N():Entries()) do if e.kind == "answer" then found = e end end
		notNil(found)
		eq(N().Text(found), "Ann accepted you: watch for the invitation")
		N():Open(found)
		eq(View().selected, rec.id)
	end)
end)

describe("the notice of a new listing", function()
	before_boot(both)

	local function matches()
		local out = {}
		for _, e in ipairs(N():Entries()) do if e.kind == "match" then out[#out + 1] = e end end
		return out
	end
	local function enable()
		Mock.Advance(400)   -- past the window of the login, which groups the notices (NTF-05)
		Mock.ClearOutput()
	end

	it("is on by default, with a box on screen", function()
		eq(A().SettingsModel.GetKind("groups", "match"), true)
		enable()
		listing(BOB, "Bob")
		Mock.Advance(10)
		eq(#matches(), 1)
		falsy(matches()[1].muted)
		contains(AzerothAccord.Toast.frame.text:GetText(), "New group: ")
	end)

	it("switched off: it goes to the history, muted, and nothing comes out", function()
		truthy(A().SettingsModel.SetKind("groups", "match", false))
		Mock.ClearOutput()
		listing(BOB, "Bob")
		Mock.Advance(10)
		eq(#matches(), 1)
		truthy(matches()[1].muted)
		falsy(text():find("New group", 1, true))
		truthy(N():Module("groups").byKind.match.optIn, "its muted entries stay out of the login digest")
	end)

	it("comes out once switched on, only for what fits the filters, the level and a role of the player", function()
		enable()
		local f = G():Filter()
		f.kinds = { dungeon = true }
		G():SetFilter(f)
		listing(OFF, "Boss", { kind = "quest", act = "Westfall" })
		listing(ANN, "Ann", { min = 40, max = 60 })
		eq(#matches(), 0)
		A().Compat.Player.ClassFile = function() return "MAGE" end
		listing(OFF, "Boss", { need = { t = 1 } })
		eq(#matches(), 0, "no role of the class is wanted")
		local rec = listing(BOB, "Bob")
		Mock.Advance(10)
		eq(#matches(), 1)
		falsy(matches()[1].muted)
		contains(text(), "New group: " .. G().ActivityName(rec) .. ", led by Bob")
	end)

	it("looks only at the chosen roles, and comes at most once in five minutes", function()
		enable()
		local f = G():Filter()
		f.roles = { h = true }
		G():SetFilter(f)
		listing(BOB, "Bob", { need = { d = 2 } })
		eq(#matches(), 0)
		listing(ANN, "Ann")
		listing(OFF, "Boss")
		eq(#matches(), 1)
		Mock.Advance(G().MATCH_EVERY + 1)
		listing(BOB, "Bob")
		eq(#matches(), 2)
	end)

	it("waits during combat and in the quiet hours", function()
		enable()
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
		listing(BOB, "Bob")
		Mock.Advance(20)
		falsy(text():find("New group", 1, true), "held in combat")
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(10)
		contains(text(), "New group")
		Mock.ClearOutput()
		local hour = 23
		A().Compat.LocalHour = function() return hour end
		truthy(A().SettingsModel.SetQuiet("on", true))
		Mock.Advance(G().MATCH_EVERY)
		listing(ANN, "Ann")
		Mock.Advance(20)
		falsy(text():find("New group", 1, true), "held in the quiet hours")
		hour = 12
		Mock.Advance(70)
		contains(text(), "New group")
	end)

	it("has its four switches in the Notifications card of Settings (the fourth, `game`, from M9.8)", function()
		local found
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do if def.id == "groups" then found = def end end
		notNil(found)
		eq(#found.kinds, 4)
		eq(found.kinds[4].id, "game")
		truthy(Shell():OpenView("settings"))
		eq(#Mock.errors, 0)
	end)
end)

describe("the saved filters", function()
	it("are added to the account's settings by the migration, and a damaged value is reset", function()
		local db = { settings = {} }
		A().Config.migrations.account[4](db)
		eq(db.settings.groupFilter.fits, true)
		falsy(A().Config:Set("account.settings.groupFilter", { kinds = { dungeon = "yes" } }))
		falsy(A().Config:Set("account.settings.groupFilter", { fits = 1 }))
		truthy(A().Config:Set("account.settings.groupFilter", { kinds = { raid = true }, fits = false, roles = {} }))
	end)

	it("saved with a kind that lost its chip, becomes All when read and is never saved with one again", function()
		for _, kind in ipairs({ "elite", "farm", "prof", "help", "other" }) do
			A().Config.db.account.settings.groupFilter = { kinds = { dungeon = true, [kind] = true }, fits = false,
				roles = { t = true } }
			truthy(G():MigrateFilter(), kind)
			deepEq(A().Config:Get("account.settings.groupFilter"), { kinds = {}, fits = false, roles = { t = true } }, kind)
			truthy(M().KindChips()[1].on, "All is on")
			falsy(G():MigrateFilter(), "once")
		end
		M().ToggleKind("elite")
		deepEq(A().Config:Get("account.settings.groupFilter").kinds, {})
		M().ToggleKind("pvp"); M().ToggleKind("quest")
		falsy(G():MigrateFilter(), "a choice of chips is left alone")
		deepEq(A().Config:Get("account.settings.groupFilter").kinds, { pvp = true, quest = true })
	end)
end)

describe("the saved filters of an older version", function()
	before_boot(function(Mk)
		on(Mk)
		AzerothAccordDB = { schemaVersion = 5,
			settings = { groupFilter = { kinds = { elite = true }, fits = false, roles = { h = true } } } }
	end)

	it("are migrated to All when the saved data is loaded, keeping the rest", function()
		deepEq(AzerothAccordDB.settings.groupFilter, { kinds = {}, fits = false, roles = { h = true } })
		eq(#Mock.errors, 0)
	end)
end)

describe("the demo", function()
	before_boot(function(Mk) Mk.features = { groups = true, actions = true } end)

	it("shows six listings and two applicants to the player's own", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		eq(#G():List(), 6)
		eq(M().ApplicantCount(), 2)
		eq(#G():ActionRows(), 2)
		Mock.Slash("/accord groups")
		for _, page in ipairs({ "list", "form", "mine" }) do View():ShowPage(page) end
		isNil(Shell().views.groups.failed)
		for _, e in ipairs(G():List()) do truthy(G().ValidRecord(e.rec), e.rec.id) end
		eq(#Mock.chat.sent, 0)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- M18.3: the split page and the group list (SPEC-22 §7.1-§7.5, §7.8), the switch `groupfinder`
---------------------------------------------------------------------------------------------------------------------
-- The finder of M18 on, the player a paladin of level 20.
local function split(Mk) on(Mk) Mk.features = { groups = true, groupfinder = true, actions = false } end

local function sentGroups()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		if msg.t == "GAPP" then out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target } end
		return original(self, dist, msg, opts)
	end
	return out
end

local function page()
	open()
	return View().frame.holders.list
end

-- A page of a window `width` wide.
local function sized(width, height)
	local f = page()
	f:SetSize(width, height or 600)
	f.table:SetSize(View().Split(width), (height or 600) - 100)
	f.table.list:SetSize(View().Split(width), (height or 600) - 134)
	View():Redraw()
	return f
end

local function rowFor(f, id)
	for _, r in ipairs(f.table:VisibleRows()) do
		if r.data.id == id then return r end
	end
	return nil
end

local function shown(f) return ids(View().shown) end

-- An M18 listing: its leader's role `lr` written.
local function finderListing(author, name, fields)
	local f = { lr = "t", need = { h = 1, d = 3 } }
	for k, v in pairs(fields or {}) do f[k] = v end
	return listing(author, name, f)
end

local function escape(edit) Mock.RunScript(edit, "OnEscapePressed") end
local function enter(edit) Mock.RunScript(edit, "OnEnterPressed") end

describe("the split page of the M18 finder", function()
	before_boot(split)

	it("is one page: the list on the left and a side panel, hidden in a narrow window", function()
		local f = page()
		deepEq(Shell().views.groups.pages(), { { id = "list", label = "Group finder" } })
		isNil(Shell().views.groups.failed)
		local left, right = View().Split(1250)
		eq(right, 500); eq(left, 1250 - 500 - View().PANEL_GAP)
		left, right = View().Split(800)
		eq(left, View().MIN_LEFT); truthy(right >= View().MIN_RIGHT)
		left, right = View().Split(608)
		eq(left, 608); eq(right, 0, "too narrow: the list takes the page")
		f = sized(1250)
		truthy(f.right:IsShown()); truthy(f.wide); eq(#f.table.columns, 4, "the age has its column")
		f = sized(608)
		falsy(f.right:IsShown()); truthy(f.wide); eq(f.leftWidth, 608)
		f = sized(800)
		truthy(f.right:IsShown()); falsy(f.wide); eq(#f.table.columns, 3, "the age goes after the leader's name")
		contains(Shell():HelpLines()[2], "The role buttons filter the list")
		truthy(View():ShowMine()); eq(View().pageId, "list")
		truthy(View():ShowPage("form")); eq(View().pageId, "list")
		truthy(View():Compose("quest", "Hogger")); eq(View().pageId, "list")
		eq(#Mock.errors, 0)
	end)

	it("toggles the roles of the game's Group Finder, else the class's, until the player chooses", function()
		deepEq(G():Filter().roles, { t = true, h = true, d = true }, "a paladin")
		C_LFGListRoles = { GetSavedRoles = function() return { tank = false, healer = true, dps = false } end }
		deepEq(G():Filter().roles, { h = true })
		M().ToggleKind("quest")
		deepEq(A().Config:Get("account.settings.groupFilter").roles, {}, "the defaults are not saved")
		M().ToggleRole("h")
		local saved = A().Config:Get("account.settings.groupFilter")
		truthy(saved.chosen); deepEq(saved.roles, {})
		deepEq(G():Filter().roles, {}, "all off is a choice")
		C_LFGListRoles = nil
	end)

	it("filters by the role toggles: a free place for one of them, any role in Flex", function()
		local healer = finderListing(BOB, "Bob", { need = { h = 1 }, have = 4, created = GetServerTime() - 30 })
		local flex = finderListing(ANN, "Ann", { fx = true, need = { d = 3 }, have = 2, min = 1, max = 60,
			created = GetServerTime() - 20 })
		local full = finderListing(OFF, "Boss", { status = "full", have = 5, need = {}, created = GetServerTime() - 10 })
		local f = page()
		for _, chip in ipairs(f.roles) do click(chip) end   -- the three of the paladin: all off
		deepEq(shown(), { full.id, flex.id, healer.id }, "no role: the full one shows too, grey")
		click(f.roles[1])   -- tank
		deepEq(shown(), { flex.id })
		click(f.roles[2])   -- tank and healer
		deepEq(shown(), { flex.id, healer.id })
		eq(f.roles[1].icon:IsShown(), true)
		contains(M().RoleChoices()[1].tip[2], "ask to join")
	end)

	it("keeps the chips and Fits my level", function()
		local dungeon = finderListing(BOB, "Bob")
		local raid = finderListing(ANN, "Ann", { kind = "raid", act = MOLTEN, size = 40, min = 60, max = 60, have = 1,
			need = { t = 3, h = 8, d = 28 } })
		local f = page()
		deepEq(shown(), { dungeon.id })
		click(f.fits)
		deepEq(shown(), { raid.id, dungeon.id })
		click(f.kinds[3])   -- Raid
		deepEq(shown(), { raid.id })
		click(f.kinds[1])
		eq(#shown(), 2)
	end)

	it("draws the places: pictures for 5, numbers for 40, the count for Flex, a picture without role for M9", function()
		local five = M().Slots({ size = 5, have = 3, lr = "h", need = { d = 2 } })
		eq(five.kind, "icons"); eq(five.count, "3/5")
		local taken, free = 0, 0
		for _, g in ipairs(five.groups) do taken, free = taken + g.taken, free + g.free end
		eq(taken, 3); eq(free, 2)
		eq(five.groups[1].role, "t"); eq(five.groups[2].role, "h"); eq(five.groups[2].taken, 1)
		-- two tanks and a healer: the places taken still add up to the players there
		local two = M().Slots({ size = 5, have = 3, lr = "t", need = { d = 2 } })
		taken = 0
		for _, g in ipairs(two.groups) do taken = taken + g.taken end
		eq(taken, 3)
		eq(M().Slots({ size = 40, have = 10, lr = "t", need = { t = 3, h = 6, d = 21 } }).kind, "counts")
		eq(M().Slots({ size = 10, have = 4, fx = true, need = { d = 6 } }).kind, "flex")
		eq(M().Slots({ size = 15, have = 4, need = { d = 6 } }).kind, "need")
		local old = M().Slots({ size = 5, have = 1, need = { t = 1, h = 1, d = 2 } })
		eq(old.kind, "icons"); isNil(old.groups[1].role); eq(old.groups[1].taken, 1)
		contains(M().SlotsWords({ size = 5, have = 1, need = { t = 1 } }), "Role unknown: 1")
		contains(M().SlotsWords({ size = 5, have = 3, lr = "h", need = { d = 2 } }), "Healer 1/1")

		local a = finderListing(BOB, "Bob", { lr = "h", have = 3, need = { d = 2 }, ps = "l" })
		local b = finderListing(ANN, "Ann", { kind = "raid", act = MOLTEN, size = 40, min = 1, max = 60, have = 10,
			need = { t = 3, h = 6, d = 21 } })
		local c = finderListing(OFF, "Boss", { fx = true, size = 10, have = 4, need = { t = 2, h = 2, d = 2 } })
		local f = sized(1250)
		local row = rowFor(f, a.id)
		local pictures = {}
		for _, icon in ipairs(row.slots) do
			if icon:IsShown() then pictures[#pictures + 1] = icon end
		end
		eq(#pictures, 5)
		truthy(pictures[1].taken ~= nil)
		for _, icon in ipairs(pictures) do
			local name = A().Assets.RoleIcon(icon.role)
			local glyph = icon.taken and name or A().Assets.iconNames[name]
			deepEq(icon._texCoord, { A().Assets.IconCoords(glyph, icon.taken) }, "filled when taken, outlined when free")
		end
		eq(row.slotSub:GetText(), "3/5")
		contains(row.title:GetText(), "(15-25)")
		eq(row.leader:GetText(), "Bob")
		truthy(row.style:IsShown()); eq(row.style.label:GetText(), "Learning")
		row = rowFor(f, b.id)
		contains(row.slotText:GetText(), "1/4"); eq(row.slotSub:GetText(), "10/40")
		row = rowFor(f, c.id)
		eq(row.slotText:GetText(), "4/10"); eq(row.slotSub:GetText(), "Any role")
		eq(#Mock.errors, 0)
	end)

	it("says Full in words, with the filled picture of a group", function()
		local full = finderListing(OFF, "Boss", { status = "full", have = 5, need = {} })
		M().ShowAll()
		local f = sized(800)
		local row = rowFor(f, full.id)
		eq(row.slotSub:GetText(), "5/5 - Full")
		deepEq(row.mark._texCoord, { A().Assets.IconCoords("group", true) })
		falsy(row.request:IsShown())
		contains(row.meta:GetText(), "Full")
	end)

	it("sends a request with the role of the toggles and a message, by Enter; Esc closes the box", function()
		local rec = finderListing(BOB, "Bob", { need = { t = 1, h = 1, d = 2 }, lr = "d" })
		local sent = sentGroups()
		local f = sized(1250)
		click(f.roles[1])   -- tank off: healer and damage stay on
		local row = rowFor(f, rec.id)
		truthy(row.request:IsShown()); truthy(row.request:IsEnabled()); isNil(row.reason)
		click(row.request)
		local box = f.ask
		truthy(box:IsShown())
		eq(box.role, "h", "preset from the toggles")
		truthy(box.message.edit:HasFocus())
		escape(box.message.edit)
		falsy(box:IsShown()); isNil(View().asking); falsy(box.message.edit:HasFocus())
		eq(#sent, 0)
		click(rowFor(f, rec.id).request)
		click(box.chips[3])   -- damage instead
		eq(box.role, "d")
		Mock.TypeInto(box.message.edit, "two hours | free")
		View():Redraw()
		eq(box.message:GetText(), "two hours | free", "a redraw keeps what was typed")
		eq(box.counter:GetText(), "16/60")
		enter(box.message.edit)
		Mock.Advance(1)
		falsy(box:IsShown())
		eq(#sent, 1)
		eq(sent[1].dist, "WHISPER"); eq(sent[1].target, "Bob")
		eq(sent[1].msg.k, "apply"); eq(sent[1].msg.r, "d"); eq(sent[1].msg.c, "two hours free"); eq(sent[1].msg.a, 1)
		eq(said(f.status), "Request sent to the leader.")
		row = rowFor(f, rec.id)
		falsy(row.request:IsShown()); truthy(row.withdraw:IsShown())
		contains(row.meta:GetText(), "Requested as Damage, waiting")
		click(row.withdraw)
		eq(said(f.status), "Request withdrawn.")
		truthy(rowFor(f, rec.id).request:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("offers only the free roles the class takes, every one in Flex", function()
		local rec = finderListing(BOB, "Bob", { lr = "t", need = { h = 1, d = 3 } })
		deepEq(M().RequestChoice(rec.id).roles, { "h", "d" })
		local flex = finderListing(ANN, "Ann", { fx = true, min = 1, max = 60, need = { d = 1 }, have = 4 })
		deepEq(M().RequestChoice(flex.id).roles, { "t", "h", "d" })
		A().Compat.Player.ClassFile = function() return "MAGE" end
		deepEq(M().RequestChoice(flex.id).roles, { "d" })
	end)

	it("switches Request to join off outside the band, without a place, offline, after a decline and past three", function()
		local high = finderListing(ANN, "Ann", { min = 40, max = 50 })
		local tank = finderListing(BOB, "Bob", { need = { t = 1 }, have = 4, lr = "h" })
		M().SetFits(false); M().ShowAll()
		local function action(rec)
			for _, row in ipairs(M().Rows()) do
				if row.id == rec.id then return M().RowAction(row) end
			end
		end
		local a = action(high)
		eq(a.action, "request"); falsy(a.enabled); eq(a.reason, "Your level is outside 40-50.")
		local f = sized(1250)
		local row = rowFor(f, high.id)
		falsy(row.request:IsEnabled()); eq(row.reason, "Your level is outside 40-50.")
		Mock.RunScript(row.request, "OnEnter")
		deepEq(A().Widgets.Tooltip.Lines(), { "Your level is outside 40-50." })
		eq(View():Ask(high.id), false); falsy(f.ask:IsShown())
		A().Compat.Player.ClassFile = function() return "MAGE" end
		eq(action(tank).reason, "No free place for your roles.")
		A().Compat.Player.ClassFile = function() return "PALADIN" end
		truthy(action(tank).enabled)

		truthy((M().Request(tank.id, "t")))
		hear({ t = "GAPP", g = tank.id, k = "decline", m = "next time" }, "Bob")
		a = action(tank)
		falsy(a.enabled); eq(a.reason, "You can ask again in 10 min."); eq(a.line, "Declined: ask again in 10 min")
		local tip = {}
		for _, line in ipairs(M().FinderTip(M().Rows()[1].id == tank.id and M().Rows()[1] or M().Rows()[2])) do
			tip[#tip + 1] = type(line) == "table" and line.text or line
		end
		contains(table.concat(tip, "\n"), "Leader's message: next time")
		Mock.Advance(G().DECLINE_WAIT + 1)
		truthy(action(tank).enabled)

		G().Waiting = function() return G().MAX_MINE end
		eq(action(tank).reason, "You already have 3 requests waiting.")
		G().Waiting = function() return 0 end
		Mock.guild.members[1].online = false
		Mock.Fire("GUILD_ROSTER_UPDATE")
		eq(action(tank).reason, "The leader is not online.")
		eq(#Mock.errors, 0)
	end)

	it("closes the box when its listing takes no request any more", function()
		local rec = finderListing(BOB, "Bob")
		local f = sized(1250)
		click(rowFor(f, rec.id).request)
		truthy(f.ask:IsShown())
		Mock.guild.members[1].online = false
		Mock.Fire("GUILD_ROSTER_UPDATE")
		View():Redraw()
		falsy(f.ask:IsShown()); isNil(View().asking)
	end)

	it("says why the list is empty, and offers Show all only for the filters", function()
		local f = page()
		eq(M().Empty({}).text, "Asking the guild for open groups...")
		Mock.Advance(M().ASKING + 1)
		eq(f.table.empty:GetText(), "No guild groups right now.")
		falsy(f.table.emptyButton:IsShown())
		finderListing(ANN, "Ann", { min = 40, max = 50 })
		View():Redraw()
		eq(f.table.empty:GetText(), "No groups for your level. Switch off Fits my level to see all.")
		falsy(f.table.emptyButton:IsShown())
		finderListing(BOB, "Bob")
		click(f.kinds[3])   -- Raid
		eq(f.table.empty:GetText(), "No groups match your filters.")
		truthy(f.table.emptyButton:IsShown())
		click(f.table.emptyButton)
		eq(#View().shown, 1)
		truthy(G():Filter().fits, "Fits my level stays")
		eq(#Mock.errors, 0)
	end)

	it("scrolls to the listing a notice is about", function()
		local wanted = finderListing(BOB, "Bob", { created = GetServerTime() - 100 })
		for i = 1, 20 do
			finderListing(ANN, "Ann", { act = "Q" .. i, kind = "quest", min = 1, max = 60, created = GetServerTime() - i })
			Mock.guild.members[2].online = true
		end
		sized(1250, 300)
		truthy(View():ShowListing(wanted.id))
		eq(View().selected, wanted.id)
		eq(#Mock.errors, 0)
	end)
end)
