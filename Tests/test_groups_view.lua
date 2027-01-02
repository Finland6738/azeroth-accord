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

-- The tests of M9's view keep the switch `groupfinder` off (on since M18.6): they check the three pages of M9, which a
-- client before M18 still shows and the code falls back to with the switch off. M18's own tests use `split` and `noisy`.
local function on(Mk) Mk.features = { groups = true, groupfinder = false, actions = false } guild() player(20, "PALADIN")(Mk) end
local function both(Mk) on(Mk) Mk.features = { groups = true, groupfinder = false, actions = true } end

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
		isNil(Pages.Row("groups"))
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

	it("has a filter for Dungeon, Raid, Quest and PvP only, and no All (issue #382: none ticked shows all)", function()
		local function chips(list)
			local out = {}
			for i, c in ipairs(list) do out[i] = c.id end
			return out
		end
		deepEq(chips(M().KindChips()), { "dungeon", "raid", "quest", "pvp" })
		for _, c in ipairs(M().KindChips()) do eq(c.icon, M().KIND_ICON[c.id]) end
		local f = open().holders.list
		local shown = {}
		for _, c in ipairs(f.kinds.buttons) do
			if c:IsShown() then shown[#shown + 1] = c.label:GetText() end
		end
		deepEq(shown, { "Dungeon", "Raid", "Quest", "PvP" })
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
			deepEq(Mock.Look(chip.icon).texCoord, { A().Assets.IconCoords(icons[i], true) }, "filled while off too")
		end
	end)

	it("toggles the roles together from their buttons, tank included", function()
		three()
		M().SetFits(false)
		local f = open().holders.list
		local tank, healer = f.roles[1], f.roles[2]
		click(tank)
		truthy(tank:IsSelected()); falsy(healer:IsSelected())
		deepEq(Mock.Look(tank.icon).texCoord, { A().Assets.IconCoords("role_tank", true) }, "filled while on")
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
		deepEq(Mock.Look(fits.icon).texCoord, { A().Assets.IconCoords("person_check", true) })
		deepEq(ids(View().shown), { quest.id, dungeon.id })
		local width = fits:GetWidth()
		click(fits)
		falsy(fits:IsSelected())
		deepEq(Mock.Look(fits.icon).texCoord, { A().Assets.IconCoords("person_check", true) }, "filled while off too")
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

	it("has its five switches in the Notifications card of Settings (the fourth, `game`, from M9.8; the fifth, `queue`, from #524)", function()
		local found
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do if def.id == "groups" then found = def end end
		notNil(found)
		local shownKinds = {}
		for _, k in ipairs(found.kinds) do
			if A().SettingsModel.KindShown(k) then shownKinds[#shownKinds + 1] = k.id end
		end
		deepEq(shownKinds, { "applicant", "answer", "match", "game", "queue" }, "M18.5's two wait for the switch `groupfinder`, and `queue` (#524) comes with the others")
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
			-- the M18 finder (on as shipped) remembers that the player chose the roles (`chosen`)
			deepEq(A().Config:Get("account.settings.groupFilter"), { kinds = {}, fits = false, roles = { t = true }, chosen = true },
				kind)
			for _, c in ipairs(M().KindChips()) do falsy(c.on, "nothing ticked: all") end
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

describe("the demo with the finder of M9", function()
	before_boot(function(Mk) Mk.features = { groups = true, groupfinder = false, actions = true } end)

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

describe("the demo with the finder of M18, as shipped", function()
	before_boot(function(Mk) Mk.features = { groups = true, actions = true } end)

	it("shows its listings on the split page, and the player's own group with its requests", function()
		truthy(G().FinderOn())
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		eq(#G():List(), 6)
		eq(M().ApplicantCount(), 2)
		Mock.Slash("/accord groups")
		for _, p in ipairs({ "list", "form", "mine" }) do View():ShowPage(p) end
		isNil(Shell().views.groups.failed)
		deepEq(Shell().views.groups.pages(), { { id = "list", label = "Group finder" } })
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
	T.resize(f, width, height or 600)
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
		click(f.kinds[2])   -- Raid
		deepEq(shown(), { raid.id })
		click(f.kinds[1])   -- and Dungeon: both
		eq(#shown(), 2)
		click(f.kinds[1])
		click(f.kinds[2])   -- none ticked: all
		eq(#shown(), 2)
		isNil(f.activity, "no menu of the activities any more")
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
		local function check(vision)
			for _, icon in ipairs(pictures) do
				local name = A().Assets.RoleIcon(icon.role)
				local shape = { A().Assets.IconCoords(name, true) }
				if vision and not icon.taken then shape = { A().Assets.IconCoords(A().Assets.iconNames[name]) } end
				deepEq(Mock.Look(icon).texCoord, shape, "always filled; outlined only when free in a colour-vision mode")
				local r, g, b = 1, 1, 1
				if icon.taken then r, g, b = A().Assets.RoleColor(icon.role) end
				deepEq(Mock.Look(icon).vertexColor, { r, g, b, 1 }, "white when free, the role's colour when taken")
				truthy(icon.plate:IsShown())
			end
		end
		check()
		for _, themeId in ipairs(A().Theme.ORDER) do
			A().Theme.Apply(themeId)
			check()
			local Th = A().Theme
			deepEq(Mock.Look(pictures[1].plate).color, { Th.Color(Th.IsDark() and "bg" or "text-1") }, themeId)
		end
		A().Theme.Apply(A().Theme.DEFAULT)
		for _, mode in ipairs({ "rg", "by" }) do
			A().Theme.ApplyVision(mode)
			check(true)
		end
		A().Theme.ApplyVision("normal")
		check()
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
		eq(Mock.Look(row.slots[1]).vertexColor[4], A().GroupsView.SLOT_DIM, "a closed row's places are dimmed")
		deepEq(Mock.Look(row.mark).texCoord, { A().Assets.IconCoords("group", true) })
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
		deepEq(box.roles, { h = true, d = true }, "preset from the toggles: both still on")
		truthy(box.message.edit:HasFocus())
		escape(box.message.edit)
		falsy(box:IsShown()); isNil(View().asking); falsy(box.message.edit:HasFocus())
		eq(#sent, 0)
		click(rowFor(f, rec.id).request)
		click(box.chips[2])   -- healer off: damage alone
		deepEq(box.roles, { d = true })
		click(box.chips[3])   -- the last one stays
		deepEq(box.roles, { d = true })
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

	it("warns of no experience in the row's tooltip and in the request box (issue #549)", function()
		local rec = finderListing(BOB, "Bob", { min = 15, max = 60 })
		M().SetFits(false); M().ShowAll()
		local function tip()
			local out = {}
			for _, line in ipairs(M().FinderTip(M().Rows()[1])) do out[#out + 1] = type(line) == "table" and line.text or line end
			return table.concat(out, "\n")
		end
		contains(tip(), "No experience here from level 31.")
		isNil(M().RequestChoice(rec.id).noxp, "level 20 still gets experience")
		local f = sized(1250)
		click(rowFor(f, rec.id).request)
		falsy(f.ask.warn:IsShown()); eq(f.ask:GetHeight(), View().BOX_HEIGHT)
		A().Compat.Player.Level = function() return 40 end
		View():Redraw()
		contains(tip(), "You get no experience here at your level.")
		truthy(f.ask.warn:IsShown()); eq(f.ask:GetHeight(), View().BOX_HEIGHT + View().BOX_WARNING)
		contains(f.ask.warn:GetText(), "You get no experience here at your level.")
		truthy(M().RequestChoice(rec.id).noxp)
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
		eq(f.table.empty:GetText(), "No guild groups right now. Only guildmates who use Accord are counted (0 online now).")
		truthy(f.table.emptyButton:IsShown())
		eq(f.table.emptyButton:GetLabel(), "Create group")
		finderListing(ANN, "Ann", { min = 40, max = 50 })
		View():Redraw()
		eq(f.table.empty:GetText(), "No groups for your level. Switch off Fits my level to see all.")
		falsy(f.table.emptyButton:IsShown())
		finderListing(BOB, "Bob")
		click(f.kinds[2])   -- Raid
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

---------------------------------------------------------------------------------------------------------------------
-- M18.4: Create group, and your group's requests (SPEC-22 §3.8, §4.5, §5, §7.6, §7.7)
---------------------------------------------------------------------------------------------------------------------
-- The right half of a page `width` x `height`.
local function half(width, height)
	local f = sized(width or 1250, height or 900)
	Mock.Advance(M().ASKING + 1)   -- the form comes once the page has asked the guild (#556)
	View():Redraw()
	return f.panel, f
end

local function chipOf(block, id)
	for _, c in ipairs(block.chips) do
		if c:IsShown() and c.id == id then return c end
	end
	return nil
end

-- a choice of the form: the activity's menu, else a button of the block
local function pick(p, block, id)
	if block == "category" then return p.create.category.select:Select(id) end
	click(chipOf(p.create[block], id))
end

local function own() return M().Own() end

-- A request heard from `sender` on the player's own listing; `old`: from an Accord that reads no answer message.
local function ask(sender, role, message, old)
	hear({ t = "GAPP", g = own().id, k = "apply", r = role, c = message, l = 20, a = not old and 1 or nil }, sender)
end

-- What the game's invite got and every GAPP answer sent.
local function answers()
	local sent = sentGroups()
	return function() return Mock.group.invites, sent end
end

local function card(p, name)
	for _, c in ipairs(p.mine.cards) do
		if c:IsShown() and c.data and c.data.name == name then return c end
	end
	return nil
end

describe("Create group on the right half", function()
	before_boot(split)

	it("creates a dungeon group of 5 whose roles follow on their own", function()
		local p = half()
		truthy(p.create:IsShown()); falsy(p.mine:IsShown())
		eq(p.create.title:GetText(), "Create group")
		pick(p, "role", "h")   -- issue #382: a second role; the leader counts in the first, the tank
		eq(p.create.size.looking:GetText(), "Looking for 1 healer, 3 damage")
		eq(p.create.role.chosen:GetText(), "Tank / Healer")
		pick(p, "role", "t")   -- tank off: the healer alone
		eq(p.create.size.looking:GetText(), "Looking for 1 tank, 3 damage")
		eq(p.create.submit:GetLabel(), "Create"); truthy(p.create.submit:IsEnabled())
		Mock.TypeInto(p.create.note.box.edit, "quests too")
		click(p.create.submit)
		local rec = own()
		eq(rec.size, 5); eq(rec.lr, "h"); eq(rec.note, "quests too"); isNil(rec.fx)
		deepEq(rec.need, { t = 1, d = 3 })
		truthy(p.mine:IsShown()); falsy(p.create:IsShown())
		eq(p.status:GetText():find("Group posted", 1, true) ~= nil, true)
		eq(p.mine.head:GetText(), "Join requests (0)")
		eq(p.mine.empty:GetText(), "No requests yet. Members who ask to join will appear here.")
		eq(p.mine.summary.line:GetText(), "1/5 players")
		contains(p.mine.summary.words:GetText(), "Healer 1/1")
		eq(#Mock.errors, 0)
	end)

	it("lists the battlegrounds of the client for PvP: a pick is the activity and the size, the typed text stays (#524)", function()
		Mock.pvp.Set{ battlegrounds = { { name = "Warsong Gulch", maxPlayers = 10, mapID = 489 }, { name = "Alterac Valley", maxPlayers = 40, mapID = 30 } } }
		A().Compat.Player.Level = function() return 60 end
		local p = half()
		pick(p, "category", "pvp")
		local act = p.create.activity
		truthy(act.pvp:IsShown()); truthy(act.typed:IsShown())
		act.pvp:Select("Warsong Gulch")
		eq(act.typed:GetText(), "Warsong Gulch")
		truthy(chipOf(p.create.size, 10) and chipOf(p.create.size, 10):IsSelected())
		truthy((View():SubmitForm()))
		eq(own().kind, "pvp"); eq(own().act, "Warsong Gulch"); eq(own().size, 10)
		eq(#Mock.errors, 0)
	end)

	it("a PvP listing shows its places without a tank, and the form wants no tank (#524, Q328)", function()
		local s = M().Slots({ kind = "pvp", size = 10, have = 1, lr = "h", need = { h = 1, d = 8 } })
		eq(s.kind, "icons")
		local roles = {}
		for _, g in ipairs(s.groups) do roles[g.role] = g end
		isNil(roles.t, "no tank group")
		eq(roles.h.taken, 1); eq(roles.d.free, 8)
		local old = M().Slots({ kind = "dungeon", size = 10, have = 1, lr = "h", need = { t = 2, h = 1, d = 6 } })
		eq(#old.groups, 3, "any other kind keeps its tanks")
		Mock.pvp.Set{ battlegrounds = { { name = "Warsong Gulch", maxPlayers = 10, mapID = 489 } } }
		A().Compat.Player.Level = function() return 60 end
		local p = half()
		pick(p, "category", "pvp")
		p.create.activity.pvp:Select("Warsong Gulch")
		truthy((View():SubmitForm()))
		deepEq(own().need, { h = 2, d = 7 }, "the form writes the PvP roles: no tank, the leader a damage dealer")
	end)

	it("a PvP form with no list from the client is the typed text of before (#524)", function()
		local p = half()
		pick(p, "category", "pvp")
		falsy(p.create.activity.pvp:IsShown()); truthy(p.create.activity.typed:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("creates a raid of 40 and shows its places by role with numbers", function()
		A().Compat.Player.Level = function() return 60 end
		local p = half()
		pick(p, "category", "raid")
		p.create.activity.instance:Select(MOLTEN)
		pick(p, "role", "t")
		eq(p.create.size.looking:GetText(), "Looking for 3 tank, 8 healer, 28 damage")
		truthy(chipOf(p.create.size, 40)); isNil(chipOf(p.create.size, 5), "an instance offers its own size or Flex")
		truthy((View():SubmitForm()))
		local rec = own()
		eq(rec.size, 40); eq(rec.act, MOLTEN); eq(rec.min, 60)
		local words = p.mine.summary.words:GetText()
		contains(words, "Tank 1/4"); contains(words, "Healer 0/8"); contains(words, "Damage 0/28")
		for _, icon in ipairs(p.mine.summary.slots) do falsy(icon:IsShown()) end
		eq(#Mock.errors, 0)
	end)

	it("creates a Flex group, of any size from 2 to 40", function()
		local p = half()
		pick(p, "category", "pvp")
		falsy(p.create.submit:IsEnabled()); contains(p.create.hint:GetText(), "Say what the group is for.")
		Mock.TypeInto(p.create.activity.typed.edit, "Warsong Gulch")
		truthy(p.create.submit:IsEnabled())
		pick(p, "size", "flex")
		truthy(p.create.size.count:IsShown())
		for _ = 1, 5 do click(p.create.size.more) end
		eq(p.create.size.looking:GetText(), "Any role, up to 10 players")
		for _ = 1, 20 do click(p.create.size.less) end
		falsy(p.create.size.less:IsEnabled())
		for _ = 1, 8 do click(p.create.size.more) end
		pick(p, "style", "r")
		click(p.create.submit)
		local rec = own()
		truthy(rec.fx); eq(rec.size, 10); eq(rec.ps, "r"); eq(rec.act, "Warsong Gulch")
		eq(p.mine.summary.line:GetText(), "1/10 players - Flex - Relaxed")
		eq(p.mine.summary.words:GetText(), "Any role")
		eq(#Mock.errors, 0)
	end)

	it("offers the detailed kinds under Other and keeps the levels inside the instance's", function()
		local p = half()
		pick(p, "category", "other")
		truthy(p.create.activity.kind:IsShown())
		p.create.activity.kind:Select("farm")
		eq(View().form.kind, "farm")
		pick(p, "category", "dungeon")
		p.create.activity.instance:Select(DEADMINES)
		eq(p.create.band.min:GetText(), "15"); eq(p.create.band.max:GetText(), "23")
		Mock.TypeInto(p.create.band.min.edit, "10")
		falsy(p.create.submit:IsEnabled()); contains(p.create.hint:GetText(), "within 15-60")
		Mock.TypeInto(p.create.band.min.edit, "18")
		truthy(p.create.submit:IsEnabled())
		click(p.create.submit)
		eq(own().min, 18); eq(own().max, 23)
		eq(#Mock.errors, 0)
	end)

	it("takes a dungeon's max up to 60 and warns there of no experience (issue #549)", function()
		local p = half()
		p.create.activity.instance:Select(DEADMINES)
		falsy(p.create.band.warn:IsShown(), "the band itself gives experience")
		Mock.TypeInto(p.create.band.max.edit, "60")
		truthy(p.create.submit:IsEnabled())
		truthy(p.create.band.warn:IsShown())
		contains(p.create.band.warn:GetText(), "No experience here from level 31.")
		for _, size in ipairs({ { 280, 328 }, { 608, 288 } }) do
			View():RefreshPanel(p, size[1], size[2])
			truthy(p.create.compact); falsy(p.create.band.warn:IsShown())
			contains(p.create.hint:GetText(), "No experience here from level 31.")
			truthy(p.create.used <= size[2] - 2 * View().PANEL_PAD, tostring(p.create.used))
		end
		View():RefreshPanel(p, 500, 612)
		click(p.create.submit)
		eq(own().min, 15); eq(own().max, 60)
		eq(#Mock.errors, 0)
	end)

	it("writes no note longer than the room the listing leaves", function()
		local p = half()
		local note = p.create.note
		truthy(note.room > 0 and note.room <= 80)
		Mock.TypeInto(note.box.edit, string.rep("à", 60))
		truthy(#View().form.note <= note.room)
		eq(#View().form.note % 2, 0, "never cut inside a character")
		click(p.create.submit)
		eq(own().note, View().form and View().form.note or own().note)
		truthy(own())
		eq(#Mock.errors, 0)
	end)

	it("offers the three roles, those the class cannot take disabled with the reason", function()
		A().Compat.Player.ClassFile = function() return "PRIEST" end
		local p = half()
		local tank, healer, damage = chipOf(p.create.role, "t"), chipOf(p.create.role, "h"), chipOf(p.create.role, "d")
		truthy(tank and healer and damage)
		falsy(tank:IsEnabled()); truthy(healer:IsEnabled()); truthy(damage:IsEnabled())
		deepEq(tank.tip, { "Tank", { text = "Your class cannot take this role.", token = "err" } })
		click(tank)
		falsy(View().form.role == "t")
		click(healer)
		truthy(healer:IsSelected()); eq(p.create.role.chosen:GetText(), "Healer")
		eq(#Mock.errors, 0)
	end)

	it("has icons on the activity menu and the playstyles, round sizes", function()
		local p = half()
		eq(p.create.category.select.icon:IsShown(), true)
		for _, c in ipairs(p.create.category.select.choices) do truthy(c.icon, c.id) end
		local info = View().formInfo
		eq(info.styles[1].icon, "local_cafe"); eq(info.styles[2].icon, "school"); eq(info.styles[3].icon, "emoji_events")
		local five = chipOf(p.create.size, 5)
		truthy(five.round); eq(five:GetWidth(), five:GetHeight())
		eq(#Mock.errors, 0)
	end)

	it("keeps the whole form in sight: full where it fits, compact in a low half, never a scroll", function()
		local p = half(1250, 900)
		View():RefreshPanel(p, 500, 612)
		falsy(p.create.compact); truthy(p.create.note:IsShown()); truthy(p.create.note.label:IsShown())
		isNil(p.create.more)
		for _, size in ipairs({ { 280, 328 }, { 608, 288 } }) do   -- the narrowest side panel, the lowest narrow tab
			View():RefreshPanel(p, size[1], size[2])
			truthy(p.create.compact); falsy(p.create.title:IsShown()); falsy(p.create.note.label:IsShown())
			for _, name in ipairs({ "category", "activity", "role", "size", "band", "style", "note" }) do
				truthy(p.create[name]:IsShown(), name)
			end
			truthy(p.create.used <= size[2] - 2 * View().PANEL_PAD,
				("%d of %d"):format(p.create.used, size[2] - 2 * View().PANEL_PAD))
		end
		eq(#Mock.errors, 0)
	end)

	it("fits an edit with its places by role in the narrowest side panel", function()
		local p = half()
		click(p.create.submit)
		truthy(View():EditOwn())
		View():RefreshPanel(p, 280, 328)
		truthy(p.create.slots:IsShown())
		truthy(p.create.used <= 328 - 2 * View().PANEL_PAD, tostring(p.create.used))
		pick(p, "category", "quest")
		Mock.TypeInto(p.create.activity.typed.edit, "Hogger")
		View():RefreshPanel(p, 280, 328)
		eq(p.create.submit:GetLabel(), "Replace", "the short label of the compact form")
		truthy(p.create.used <= 328 - 2 * View().PANEL_PAD, tostring(p.create.used))
		eq(#Mock.errors, 0)
	end)

	it("takes the activity of the Quests page, and of the empty list's button", function()
		local p, f = half()
		truthy(View():Compose("quest", "Hogger"))
		eq(View().form.kind, "quest"); eq(p.create.activity.typed:GetText(), "Hogger")
		eq(View().side, "mine")
		Mock.Advance(M().ASKING + 1)
		View():Redraw()
		click(f.table.emptyButton)
		truthy(p.create.activity.typed.edit:HasFocus())
		eq(#Mock.errors, 0)
	end)

	it("makes the halves two tabs in a narrow window", function()
		local p, f = half(608, 600)
		truthy(f.sides:IsShown()); falsy(f.right:IsShown()); truthy(f.left:IsShown())
		click(f.sides.buttons[2])
		truthy(f.right:IsShown()); falsy(f.left:IsShown()); truthy(p.create:IsShown())
		click(f.sides.buttons[1])
		truthy(f.left:IsShown()); falsy(f.right:IsShown())
		truthy(View():ShowMine())
		truthy(f.right:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("lists privately in the game's finder only when asked", function()
		local listed = {}
		A().GameFinder.Capable = function() return true end
		A().GameFinder.List = function(_, id) listed[#listed + 1] = id return true end
		A().Compat.LFG.ActivityFor = function() return 1 end
		local p = half()
		truthy(p.create.game:IsShown()); falsy(p.create.game.switch:IsOn()); falsy(p.create.gameToggle:IsShown())
		View():RefreshPanel(p, 280, 328)
		falsy(p.create.game:IsShown()); truthy(p.create.gameToggle:IsShown())
		click(p.create.gameToggle)
		truthy(View().form.game)
		View():RefreshPanel(p, 280, 328)   -- the click drew the page again at its own size
		truthy(p.create.gameToggle:IsSelected())
		click(p.create.gameToggle)
		falsy(View().form.game)
		View():RefreshPanel(p, 500, 612)
		click(p.create.game.switch)
		click(p.create.submit)
		deepEq(listed, { own().id })
		eq(#Mock.errors, 0)
	end)
end)

describe("while the page asks the guild (#556)", function()
	before_boot(split)

	it("shows the loading mark, no form yet, then the empty page and the form", function()
		local f = page()
		local p = f.panel
		truthy(M().Asking())
		eq(f.table.empty:GetText(), "Asking the guild for open groups...")
		falsy(p.create:IsShown()); falsy(p.mine:IsShown())
		falsy(f.table.emptyButton:IsShown())
		Mock.Advance(M().ASKING + 1)
		falsy(M().Asking())
		truthy(p.create:IsShown()); falsy(p.loading:IsShown())
		truthy(f.table.emptyButton:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("says so in the half of a narrow window too", function()
		local f = sized(608, 600)
		click(f.sides.buttons[2])
		truthy(f.panel.loading:IsShown()); falsy(f.panel.create:IsShown())
		Mock.Advance(M().ASKING + 1)
		falsy(f.panel.loading:IsShown()); truthy(f.panel.create:IsShown())
	end)

	it("stops asking on time when the question went out before the page opened", function()
		truthy(G():Ask())
		Mock.Advance(2)
		local f = page()
		falsy(f.panel.create:IsShown())
		Mock.Advance(M().ASKING - 1)
		truthy(f.panel.create:IsShown())
	end)

	it("keeps an open menu and the choice through later redraws", function()
		local f = sized(1250, 900)
		Mock.Advance(M().ASKING + 1)
		local p = f.panel
		for _, select in ipairs({ p.create.category.select, p.create.activity.instance }) do
			select:Open()
			truthy(select:IsOpen())
			local value = select:Selected()
			View():Redraw()
			Mock.Fire("GUILD_ROSTER_UPDATE")
			finderListing(BOB, "Bob")
			A().Bus:Emit("GROUPS_CHANGED")
			Mock.Advance(View().TICK + 1)
			truthy(select:IsOpen())
			eq(select:Selected(), value)
			select:Close()
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("a member who does not lead", function()
	before_boot(split)

	it("has Create off, with the reason", function()
		Mock.group.notLeader = true
		Mock.group.Set{ members = { { name = "Bob", guid = BOB, class = "MAGE", level = 20, leader = true } } }
		local p = half()
		isNil(p.create.leads); isNil(p.banner)
		eq(p.create.submit:GetLabel(), "Create")
		falsy(p.create.submit:IsEnabled())
		contains(p.create.hint:GetText(), "Only the group leader can list it.")
		falsy((View():SubmitForm())); isNil(own())
		Mock.group.notLeader = nil
		eq(#Mock.errors, 0)
	end)
end)

describe("your group and its requests", function()
	before_boot(split)

	local function listed()
		Mock.guild.members[2].level, Mock.guild.members[3].level = 20, 20   -- all inside the levels of the Deadmines
		Mock.Fire("GUILD_ROSTER_UPDATE")
		Mock.Advance(2)
		local p, f = half()
		pick(p, "role", "h")
		pick(p, "role", "t")   -- issue #382: a click adds or takes away a role: the healer alone
		click(p.create.submit)
		truthy(own())
		return p, f
	end

	it("shows the requests the newest first, with role, level, class and message", function()
		local p = listed()
		ask("Bob", "d", "two hours")
		Mock.Advance(5)
		ask("Ann", "d")
		View():Redraw()
		eq(p.mine.head:GetText(), "Join requests (2)")
		eq(p.mine.cards[1].data.name, "Ann"); eq(p.mine.cards[2].data.name, "Bob")
		local c = card(p, "Bob")
		contains(c.role:GetText(), "Damage - level 20 Mage"); eq(c.message:GetText(), "two hours")
		falsy(card(p, "Ann").message:IsShown())
		eq(c.accept:GetLabel(), "Accept"); eq(c.decline:GetLabel(), "Decline")
		eq(#Mock.errors, 0)
	end)

	it("invites only on the leader's click on Send, never by Enter, and puts the player in the slot", function()
		local p = listed()
		local get = answers()
		ask("Bob", "d", "hi")
		View():Redraw()
		click(card(p, "Bob").accept)
		local invites, sent = get()
		eq(#invites, 0); eq(#sent, 0)
		local box = p.mine.answer
		truthy(box:IsShown()); truthy(box.message.edit:HasFocus())
		Mock.TypeInto(box.message.edit, "at the gate")
		enter(box.message.edit)
		eq(#invites, 0, "Enter never invites")
		contains(p.status:GetText(), "Click Send to invite.")
		Mock.Advance(2)
		eq(#invites, 0, "nothing invites by itself")
		eq(box.message:GetText(), "at the gate", "kept over redraws")
		click(box.send)
		Mock.Advance(1)
		deepEq(invites, { "Bob" })
		eq(sent[1].msg.k, "accept"); eq(sent[1].msg.m, "at the gate")
		falsy(box:IsShown())
		contains(p.mine.summary.words:GetText(), "Damage 1/3")
		eq(p.mine.summary.line:GetText(), "2/5 players")
		local lines = {}
		for _, l in ipairs(p.mine.summary.tip) do lines[#lines + 1] = type(l) == "table" and l.text or l end
		contains(table.concat(lines, "\n"), "Bob (Mage 20) - Damage - invited")
		eq(#Mock.errors, 0)
	end)

	it("tells the leader in the tooltip that a request gets no experience (issue #549)", function()
		local p = listed()
		truthy(G():Update(own().id, { max = 60 }))
		Mock.guild.members[2].level = 40
		Mock.Fire("GUILD_ROSTER_UPDATE")
		Mock.Advance(15)
		hear({ t = "GAPP", g = own().id, k = "apply", r = "d", l = 40, a = 1 }, "Bob")
		View():Redraw()
		local c = card(p, "Bob")
		truthy(c.data.noxp)
		Mock.RunScript(c, "OnEnter")
		local lines = {}
		for _, l in ipairs(A().Widgets.Tooltip.Lines()) do lines[#lines + 1] = type(l) == "table" and l.text or l end
		contains(table.concat(lines, "\n"), "Gets no experience here at this level.")
		eq(#Mock.errors, 0)
	end)

	it("declines with the leader's message, by Enter too; Esc closes the box", function()
		local p = listed()
		local get = answers()
		ask("Bob", "d")
		View():Redraw()
		click(card(p, "Bob").decline)
		escape(p.mine.answer.message.edit)
		falsy(p.mine.answer:IsShown()); eq(M().ApplicantCount(), 1)
		click(card(p, "Bob").decline)
		Mock.TypeInto(p.mine.answer.message.edit, "full tonight")
		enter(p.mine.answer.message.edit)
		Mock.Advance(1)
		local invites, sent = get()
		eq(#invites, 0); eq(sent[1].msg.k, "decline"); eq(sent[1].msg.m, "full tonight")
		eq(M().ApplicantCount(), 0)
		eq(#Mock.errors, 0)
	end)

	it("says an older Accord gets no message, and answers it without one", function()
		local p = listed()
		local get = answers()
		ask("Bob", "d", nil, true)
		View():Redraw()
		click(card(p, "Bob").accept)
		local box = p.mine.answer
		falsy(box.message.enabled)
		contains(box.hint:GetText(), "older")
		click(box.send)
		Mock.Advance(1)
		local invites, sent = get()
		deepEq(invites, { "Bob" }); isNil(sent[1].msg.m)
		eq(#Mock.errors, 0)
	end)

	it("answers at once on a click with Shift", function()
		local p = listed()
		local get = answers()
		ask("Bob", "d")
		View():Redraw()
		Mock.world.shift = true
		click(card(p, "Bob").accept)
		Mock.world.shift = false
		Mock.Advance(1)
		local invites, sent = get()
		deepEq(invites, { "Bob" }); eq(sent[1].msg.k, "accept")
		eq(#Mock.errors, 0)
	end)

	it("edits the same listing, moving a free place between the roles", function()
		local p = listed()
		ask("Bob", "d")
		local id = own().id
		click(p.mine.summary.edit)
		truthy(p.create:IsShown()); eq(p.create.title:GetText(), "Edit group")
		eq(p.create.submit:GetLabel(), "Save"); truthy(p.create.cancel:IsShown())
		local slots = p.create.slots
		click(slots.rows[3].less)
		falsy(p.create.submit:IsEnabled()); contains(p.create.hint:GetText(), "Places left to give a role: 1")
		click(slots.rows[1].more)
		truthy(p.create.submit:IsEnabled())
		Mock.Advance(G().REWRITE_GAP + 1)
		click(p.create.submit)
		Mock.Advance(G().REWRITE_GAP + 1)
		eq(own().id, id); deepEq(own().need, { t = 2, d = 2 })
		eq(M().ApplicantCount(), 1, "the requests waiting stay")
		truthy(p.mine:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("warns before another activity closes the listing, and Cancel keeps it", function()
		local p = listed()
		ask("Bob", "d")
		local id = own().id
		click(p.mine.summary.edit)
		pick(p, "category", "quest")
		Mock.TypeInto(p.create.activity.typed.edit, "Hogger")
		eq(p.create.submit:GetLabel(), "Replace my group")
		contains(p.create.hint:GetText(), "Requests waiting: 1.")
		click(p.create.cancel)
		eq(own().id, id); truthy(p.mine:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("delists, and shows a full group with the filled picture until the leader creates another", function()
		local p = listed()
		click(p.mine.summary.delist)
		isNil(own()); truthy(p.create:IsShown()); falsy(p.create.cancel:IsShown())
		pick(p, "category", "quest")
		Mock.TypeInto(p.create.activity.typed.edit, "Hogger")
		pick(p, "size", "flex")
		for _ = 1, 3 do click(p.create.size.less) end
		click(p.create.submit)
		ask("Bob", "d")
		View():Redraw()
		click(card(p, "Bob").accept)
		click(p.mine.answer.send)
		Mock.Advance(1)
		isNil(own())
		truthy(p.mine:IsShown(), "the full group stays in sight")
		contains(p.mine.summary.line:GetText(), "2/2 players")
		contains(p.mine.summary.line:GetText(), "Full")
		deepEq(Mock.Look(p.mine.summary.mark).texCoord, { A().Assets.IconCoords("group", true) })
		falsy(p.mine.summary.edit:IsShown()); truthy(p.mine.summary.again:IsShown())
		click(p.mine.summary.again)
		truthy(p.create:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("keeps the open box in sight in a low window and says where the list is", function()
		local p = listed()
		ask("Bob", "d", "one"); Mock.Advance(2); ask("Ann", "d", "two"); Mock.Advance(2); ask("Boss", "d", "three")
		T.resize(p.mine:GetParent():GetParent():GetParent(), 1250, 360)
		View():Redraw()
		eq(p.mine.position:GetText(), "1-1 of 3")
		Mock.RunScript(p.mine.list, "OnMouseWheel", -1)
		eq(p.mine.position:GetText(), "2-2 of 3")
		View().requestTop = 1
		View():AnswerRequest("Bob", false)
		truthy(card(p, "Bob"), "the request being answered shows")
		eq(#Mock.errors, 0)
	end)

	it("keeps to one filled button and the control heights", function()
		local p, f = half()
		local function filled(frame, n)
			if not frame:IsShown() then return n end
			local W = A().Widgets
			if frame.kind and W.BUTTON_KINDS[frame.kind] and frame.label then
				truthy(frame:GetHeight() >= W.HEIGHT.small, tostring(frame:GetLabel()))
				if frame.kind == "filled" then n = n + 1 end
			end
			for _, child in ipairs({ frame:GetChildren() }) do n = filled(child, n) end
			return n
		end
		eq(filled(f, 0), 1, "Create")
		click(p.create.submit)
		ask("Bob", "d")
		View():Redraw()
		click(card(p, "Bob").accept)
		eq(filled(f, 0), 0, "the summary and an open box")
		click(p.mine.summary.edit)
		eq(filled(f, 0), 1, "Save")
		eq(#Mock.errors, 0)
	end)

	it("gives the whole height to an open answer box in a low window", function()
		local p, f = listed()
		ask("Bob", "d", "a message")
		T.resize(f, 1250, 320)
		View():Redraw()
		truthy(p.mine.summary:IsShown())
		for _, icon in ipairs(p.mine.summary.slots) do falsy(icon:IsShown(), "compact") end
		click(card(p, "Bob").accept)
		falsy(p.mine.summary:IsShown()); truthy(p.mine.answer:IsShown())
		escape(p.mine.answer.message.edit)
		truthy(p.mine.summary:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("counts the requests on the narrow window's tab", function()
		local p, f = listed()
		ask("Bob", "d")
		T.resize(f, 608, 600)
		View().side = "find"
		View():Redraw()
		eq(f.sides.buttons[2].label:GetText(), "My group (1)")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- M18.5: the notices (SPEC-22 §8). The window stays closed: nothing may depend on it.
---------------------------------------------------------------------------------------------------------------------
local function noisy(Mk) on(Mk) Mk.features = { groups = true, groupfinder = true, actions = true } end

local function T() return AzerothAccord.Toast end

local function notices(kind)
	local out = {}
	for _, e in ipairs(N():Entries()) do if e.kind == kind then out[#out + 1] = e end end
	return out
end

local function past() Mock.Advance(400) end   -- the window of the login groups the notices (NTF-05)

local function boxes()
	local out = {}
	for i, box in ipairs(T().shown) do out[i] = box.text:GetText() end
	return out
end

local function listedByMe()
	Mock.guild.members[2].level, Mock.guild.members[3].level = 20, 20   -- Ann and Boss inside the levels of the Deadmines
	Mock.Fire("GUILD_ROSTER_UPDATE")
	Mock.Advance(1)
	local rec = G():Post({ kind = "dungeon", act = DEADMINES, role = "t" })
	truthy(rec)
	return rec.id
end

local function requests(sender, id, role, message)
	hear({ t = "GAPP", g = id, k = "apply", r = role or "d", c = message, l = 20, a = 1 }, sender)
end

-- The player asks to join Ann's listing; returns it.
local function asked()
	local rec = finderListing(ANN, "Ann")
	truthy(G():Apply(rec.id, "d", "hi"))
	return rec
end

describe("the leader's notice of a request (M18.5)", function()
	before_boot(noisy)

	it("says who, the role and the message, with Open, and opens the requests, the window closed until then", function()
		past()
		local id = listedByMe()
		requests("Bob", id, "d", "can stay two hours")
		isNil(View().frame, "no window")
		Mock.Advance(5)
		local e = notices("applicant")[1]
		eq(N().Text(e), 'Bob wants to join as damage: "can stay two hours"')
		local box = T().frame
		eq(box.text:GetText(), N().Text(e))
		eq(box.view:GetLabel(), "Open")
		truthy(box.mute:IsShown())
		click(box.view)
		eq(Shell().selected, "groups"); eq(View().side, "mine")
		eq(#Mock.errors, 0)
	end)

	it("without a message it is the sentence alone", function()
		past()
		requests("Ann", listedByMe(), "h")
		eq(N().Text(notices("applicant")[1]), "Ann wants to join as healer")
	end)

	it("is muted from the box: the waiting ones of the kind do not come out, the next ones are muted", function()
		past()
		local id = listedByMe()
		requests("Bob", id, "d")
		Mock.Advance(5)
		requests("Ann", id, "h")   -- still waiting for its burst
		click(T().frame.mute)
		eq(A().SettingsModel.GetKind("groups", "applicant"), false)
		deepEq(boxes(), { "Group notices of this kind are off. Settings can turn them on again." })
		local hint = T().frame
		falsy(hint.mute:IsShown()); falsy(hint.view:IsShown())
		Mock.Advance(T().SECONDS + 5)
		eq(#T().shown, 0, "Ann's did not come out")
		requests("Boss", id, "d")
		Mock.Advance(5)
		eq(#T().shown, 0)
		truthy(notices("applicant")[1].muted, "it stays in the history as muted")
		eq(#notices("applicant"), 3)
		eq(#Mock.errors, 0)
	end)

	it("is muted from its row of the Notices page too, and comes back from Settings", function()
		past()
		local id = listedByMe()
		requests("Bob", id, "d")
		Mock.Advance(5)
		truthy(Shell():OpenView("actions"))
		truthy(A().ActionsView:ShowPage("notices"))
		local f = A().ActionsView.frame.holders.notices
		local row = f.table:VisibleRows()[1]
		truthy(row.mute:IsShown())
		click(row.mute)
		eq(A().SettingsModel.GetKind("groups", "applicant"), false)
		falsy(f.table:VisibleRows()[1].mute:IsShown())
		truthy(A().SettingsModel.SetKind("groups", "applicant", true))
		truthy(N():CanMute(notices("applicant")[1]))
		eq(#Mock.errors, 0)
	end)

	it("has a switch in Settings for every kind, the lost lead included", function()
		Mock.Slash("/accord settings")
		local kinds = A().SettingsView.frame.noticeKinds
		for _, k in ipairs({ "applicant", "answer", "match", "game", "leader", "queue" }) do
			notNil(kinds and kinds["groups." .. k], k)
		end
		isNil(kinds["groups.proposal"])
	end)
end)

describe("the candidate's notice of the answer (M18.5)", function()
	before_boot(noisy)

	local function answered(msg)
		past()
		local rec = asked()
		msg.t, msg.g = "GAPP", rec.id
		hear(msg, "Ann")
		local e = notices("answer")[1]
		return e and N().Text(e)
	end

	it("carries the leader's message when accepted", function()
		truthy(A().SettingsModel.SetKind("groups", "match", false))   -- the listing itself is not what is looked at
		eq(answered({ k = "accept", m = "meet at the gate" }),
			'Ann accepted you: "meet at the gate". Watch for the invitation.')
		isNil(View().frame, "no window")
		Mock.Advance(5)
		eq(#T().shown, 1)
		truthy(T().frame.mute:IsShown())
	end)

	it("carries it when declined", function()
		eq(answered({ k = "decline", m = "we need |cff00ff00 more" }), 'Ann declined: "we need cff00ff00 more"')
	end)

	it("says the sentence of M9 without a message", function()
		eq(answered({ k = "accept" }), "Ann accepted you: watch for the invitation")
	end)

	it("says why the leader's client declined", function()
		eq(answered({ k = "decline", w = "level" }), "Ann's group: your level is outside the group's range.")
	end)

	it("says that no slot is left for the role, and nothing for a listing that filled", function()
		eq(answered({ k = "full", w = "role" }), "Ann's group: no free slot for your role any more.")
		local other = asked()
		hear({ t = "GAPP", g = other.id, k = "full" }, "Ann")
		eq(#notices("answer"), 1)
	end)
end)

describe("New group for you (M18.5)", function()
	before_boot(noisy)

	local function again(rec, change)
		local copy = {}
		for k, v in pairs(rec) do copy[k] = v end
		for k, v in pairs(change) do copy[k] = v end
		copy.rev, copy.time = rec.rev + 1, rec.time + 1
		eq(S():Receive("groups", { copy }, "Ann", "GUILD"), 1)
		return copy
	end

	it("comes for a new group with a slot for the level and the roles, and never for a change", function()
		past()
		local rec = finderListing(ANN, "Ann")
		eq(#notices("match"), 1)
		eq(N().Text(notices("match")[1]), "New group for you: The Deadmines (Ann)")
		past()
		N():MarkAllRead()
		again(rec, { note = "now with a note", need = { d = 2 }, have = 3 })
		Mock.Advance(5)
		eq(#notices("match"), 1)
	end)

	it("stays quiet about a group that only fits after a change", function()
		past()
		local rec = finderListing(ANN, "Ann", { min = 30, max = 40 })
		past()
		again(rec, { min = 15, max = 25 })
		eq(#notices("match"), 0)
	end)

	it("takes any role in Flex, and only the roles that are on among the class's", function()
		past()
		finderListing(ANN, "Ann", { fx = true, size = 10, need = { d = 1 } })
		eq(#notices("match"), 1)
		G():SetFilter({ kinds = {}, fits = true, roles = { h = true }, chosen = true })
		past()
		finderListing(ANN, "Ann", { need = { d = 2 } })
		eq(#notices("match"), 1, "healer only: no slot")
		G():SetFilter({ kinds = {}, fits = true, roles = {}, chosen = true })
		past()
		finderListing(ANN, "Ann", { need = { d = 2 } })
		eq(#notices("match"), 2, "every toggle off: the class's roles")
	end)

	it("stops once muted", function()
		past()
		finderListing(ANN, "Ann")
		Mock.Advance(5)
		click(T().frame.mute)
		past()
		finderListing(ANN, "Ann")
		Mock.Advance(5)
		eq(#T().shown, 0)
		truthy(notices("match")[1].muted)
	end)
end)

describe("the lost lead (M18.5)", function()
	before_boot(noisy)

	it("tells the old leader that the listing closed", function()
		past()
		listedByMe()
		Mock.group.notLeader = true
		Mock.group.Set{ members = { { name = "Bob", guid = BOB, class = "MAGE", level = 20, leader = true } } }
		Mock.Fire("PARTY_LEADER_CHANGED")
		Mock.Advance(1)
		eq(N().Text(notices("leader")[1]), "You no longer lead the group: your listing is closed.")
		Mock.group.notLeader = nil
		eq(#Mock.errors, 0)
	end)
end)

describe("the notices with the switch `groupfinder` off (M18.5)", function()
	before_boot(both)

	it("stay those of M9: no message, View, no mute button, no new switches", function()
		past()
		truthy((M().Submit(form())))
		requests("Bob", M().Own().id, "d", "ready")
		Mock.Advance(5)
		eq(N().Text(notices("applicant")[1]), "Bob wants to join as damage")
		eq(T().frame.view:GetLabel(), "View")
		falsy(T().frame.mute:IsShown())
		Mock.Slash("/accord settings")
		isNil(A().SettingsView.frame.noticeKinds["groups.leader"])
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Issue #382: role colours, several roles, a typeable activity
---------------------------------------------------------------------------------------------------------------------
describe("several roles and the role colours (issue #382)", function()
	before_boot(split)

	it("draws the role buttons in the game's role colours, always with their icon", function()
		local f = page()
		for i, chip in ipairs(f.roles) do
			local r, g, b = A().Assets.RoleColor(M().RoleChoices()[i].id)
			deepEq(chip.hue, { r, g, b })
			truthy(chip.icon:IsShown(), "the icon is the cue that needs no colour")
			truthy(chip.fill:IsShown(), "filled in its colour, on or off")
		end
		local p = half()
		for _, id in ipairs({ "t", "h", "d" }) do notNil(chipOf(p.create.role, id).hue, id) end
	end)

	it("asks for two roles at once: r the first, rs both, and says so on the row", function()
		local rec = finderListing(BOB, "Bob", { need = { t = 1, h = 1, d = 2 }, lr = "d" })
		local sent = sentGroups()
		local f = sized(1250)
		click(rowFor(f, rec.id).request)
		local box = f.ask
		deepEq(box.roles, { t = true, h = true, d = true }, "every role toggled on top and offered")
		click(box.chips[3])   -- damage off
		click(box.send)
		Mock.Advance(1)
		eq(sent[1].msg.r, "t"); eq(sent[1].msg.rs, "th")
		contains(rowFor(f, rec.id).meta:GetText(), "Tank / Healer")
		eq(#Mock.errors, 0)
	end)

	it("creates a group whose leader takes two roles, and edits it with both", function()
		local p = half()
		pick(p, "role", "h")
		click(p.create.submit)
		eq(own().lr, "t"); eq(own().la, "h")
		click(p.mine.summary.edit)
		deepEq(View().form.roles, { "t", "h" })
		truthy(chipOf(p.create.role, "t"):IsSelected()); truthy(chipOf(p.create.role, "h"):IsSelected())
		eq(#Mock.errors, 0)
	end)

	it("shows a request of several roles and asks Accept which one to take it as", function()
		Mock.guild.members[2].level = 20   -- Ann inside the levels of the Deadmines
		Mock.Fire("GUILD_ROSTER_UPDATE")
		Mock.Advance(2)
		local p = half()
		click(p.create.submit)   -- the tank leads: a healer and three damage wanted
		truthy(own())
		local get = answers()
		hear({ t = "GAPP", g = own().id, k = "apply", r = "h", rs = "hd", l = 20, a = 1 }, "Ann")
		View():Redraw()
		local c = card(p, "Ann")
		contains(c.role:GetText(), "Healer"); contains(c.role:GetText(), "Damage")
		click(c.accept)
		local box = p.mine.answer
		falsy(box.pick[1]:IsShown()); truthy(box.pick[2]:IsShown()); truthy(box.pick[3]:IsShown())
		truthy(box.pick[2]:IsSelected(), "the first role of the request with a slot")
		click(box.pick[3])
		truthy(box.pick[3]:IsSelected()); falsy(box.pick[2]:IsSelected())
		click(box.send)
		Mock.Advance(1)
		local invites, sent = get()
		deepEq(invites, { "Ann" })
		eq(sent[1].msg.k, "accept"); eq(sent[1].msg.r, "d")
		eq(#Mock.errors, 0)
	end)

	it("filters the instances as the player types; Enter takes the first one", function()
		local p = half()
		local sel = p.create.activity.instance
		local all = #sel.choices
		sel:Open()
		truthy(sel.find:IsShown()); truthy(sel.find.edit:HasFocus())
		Mock.TypeInto(sel.find.edit, "zzzz")
		eq(#sel.shown, 0)
		local target
		for _, c in ipairs(sel.choices) do if c.id ~= sel:Selected() then target = c end end
		local word = target.text:gsub("|T.-|t", ""):match("(%a%a%a%a+)")
		Mock.TypeInto(sel.find.edit, word:upper())
		truthy(#sel.shown >= 1 and #sel.shown <= all)
		local first = sel.shown[1].id
		enter(sel.find.edit)
		falsy(sel:IsOpen())
		eq(View().form.act, first)
		eq(#sel.list.choices or all, all, "closed, the menu has every choice again")
		eq(#Mock.errors, 0)
	end)
end)
