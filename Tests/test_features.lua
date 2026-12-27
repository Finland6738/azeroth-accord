-- The feature switches (Core/Features.lua): with "raid" and "season" off nothing of M10.2 and M11.7 is visible, no FDCP
-- callback is registered and nothing of it is written or sent, even with FDCP loaded and a guild choice of FDCP left
-- over from a development build. The shipped code has every milestone's switch on (M9 since M9.10, M10 since M10.10,
-- "raid" since M11.8, "recruit" since M12.9, "econ" since M13.11,
-- "bulletin" since M14.6, "community" since M15.8, "quests" since M16.6, "professions" since M17.7, "groupfinder" since M18.6, "buildkit" since M18.14,
-- "personal" since M19.7, "discovery" since M20.6, "catalog" since M24.7): their features are
-- there, and each switch still hides its own when a test turns it off.
local function A() return AzerothAccord end

local FOLDER, GLOBAL = "FinlandDragonCreditPoints", "FinlandDragonCreditPointsAPI"
local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"

local function fake()
	local f = { calls = 0 }
	f.api = setmetatable({}, { __index = function(_, k)
		f.calls = f.calls + 1
		if k == "API_VERSION" then return 1 end
		return function() f.calls = f.calls + 1 return true end
	end })
	return f
end

local function withFDCP(M)
	M.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Officer", rank = 1, guid = OFF }, { name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
	} }
	M.addons[FOLDER] = { loaded = true, version = "1.0.2" }
end

local function leftover()
	local records = A().Store:Records("guildcfg")
	records.sources = { id = "sources", author = OFF, rev = 1, time = GetServerTime(), raid = "fdcp", loot = "fdcp" }
end

describe("the raid and season switches, off", function()
	before_boot(function(M)
		withFDCP(M)
		M.features = { season = false, raid = false }
	end)

	it("is off when the switch says so", function()
		eq(A().Features.raid, false)
		falsy(A().Features.On("raid"))
		falsy(A().Features.On("unknown"))
	end)

	it("has no Raid view and no Raid tab", function()
		Mock.Slash("/accord")
		for _, v in ipairs(A().Shell:ViewList()) do truthy(v.id ~= "raid") end
		isNil(Pages.Row("raid"))
		falsy(A().Shell:Select("raid"))
		falsy(A().Shell:OpenView("raid"))
		isNil(A().RaidView.frame)
	end)

	it("falls back to another view when the last one saved was the Raid view", function()
		A().Config:Set("char.ui.lastView", "raid")
		Mock.Slash("/accord")
		eq(A().Shell.selected, "actions", "the first tab")
	end)

	it("has no /accord raid command, in the help or when typed", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		contains(help, "/accord bank")
		falsy(help:find("/accord raid", 1, true))
		Mock.Slash("/accord raid")
		contains(table.concat(Mock.PlainOutput(), "\n"), "Unknown command 'raid'")
		isNil(A().RaidView.frame)
	end)

	it("adds no Loot (FDCP) row to the member card", function()
		FinlandDragonCreditPointsAPI = fake().api
		leftover()
		local entry = A().Roster:ByGUID(BOB)
		notNil(entry)
		isNil(A().RaidView.CardSection(entry))
	end)

	it("detects nothing, calls nothing of FDCP and registers no callback", function()
		local f = fake()
		boot(function(M)
			withFDCP(M)
			M.features = { season = false, raid = false }
			FinlandDragonCreditPointsAPI = f.api
		end)
		leftover()
		Mock.Fire("ADDON_LOADED", FOLDER)
		A().Bus:Emit("SOURCES_CHANGED")
		A().Bus:Emit("INTEGRATIONS_CHANGED")
		Mock.Advance(5)
		eq(f.calls, 0)
		isNil(A().FDCP.watching)
		eq(A().FDCP.stats.registered, 0)
	end)

	it("takes no guild setting for the sources, local or received, and counts none", function()
		local ok, why = A().Integrations:SetSource("raid", "fdcp")
		falsy(ok); eq(why, "off")
		falsy(A().Store.IsActive("guildcfg"))
		local rec = { id = "sources", author = OFF, rev = 1, time = GetServerTime(), raid = "fdcp", loot = "fdcp" }
		ok, why = A().Store:Accept("guildcfg", rec, { sender = "Officer" })
		falsy(ok); eq(why, "set")
		isNil((A().Store:Put("guildcfg", "sources", { raid = "fdcp", loot = "fdcp" })))
		isNil(A().Store:Get("guildcfg", "sources"))
	end)

	it("shows nothing of it in /accord debug: no section of its own, no set in the store line", function()
		A().Integrations:Refresh()
		for _, section in ipairs(A().Diagnostics.Collect().sections) do
			truthy(section.title ~= "Integrations" and section.title ~= "FDCP", section.title)
		end
		falsy(table.concat(A().Store:DebugLines(), " "):find("guildcfg", 1, true))
	end)
end)

describe("the raid switch, on", function()
	before_boot(function(M)
		withFDCP(M)
		M.features = { raid = true }
	end)

	it("brings the view, the command and the debug sections back, through a /reload too", function()
		Mock.Reload()
		truthy(A().Features.On("raid"))
		truthy(A().Shell:OpenView("raid"))
		eq(A().Shell.selected, "raid")
		Mock.Slash("/accord help")
		contains(table.concat(Mock.PlainOutput(), "\n"), "/accord raid")
		contains(A().Diagnostics.Report(), "Integrations")
	end)
end)

describe("the raid switch, off, in demo mode", function()
	before_boot(function(M) M.features = { raid = false } end)

	it("shows no Raid view in the invented guild either", function()
		Mock.Slash("/accord demo")
		for _, view in ipairs(AzerothAccord.VIEWS) do Mock.Slash("/accord " .. view) end
		Mock.Advance(2)
		for _, v in ipairs(A().Shell:ViewList()) do truthy(v.id ~= "raid") end
		isNil(A().RaidView.frame)
		eq(#Mock.errors, 0)
	end)
end)

describe("the switches of M9, as shipped (M9.10)", function()
	before_boot(withFDCP)

	local M9 = { { "actions", "inbox" }, { "groups", "groups" }, { "addons", "addons" } }

	it("are on", function()
		for _, name in ipairs({ "actions", "groups", "census" }) do
			eq(A().Features[name], true)
			truthy(A().Features.On(name), name)
		end
		truthy(A().Store.IsActive("groups"))
		truthy(A().Store.IsActive("addons"))
	end)

	it("show their views, commands and help lines", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, pair in ipairs(M9) do
			contains(help, "/accord " .. pair[2])
			Mock.Slash("/accord " .. pair[2])
			eq(A().Shell.selected, pair[1])
			truthy(A().Shell.views[pair[1]].frame:IsVisible(), pair[1])
			isNil(A().Shell.views[pair[1]].failed, pair[1])
		end
		eq(#Mock.errors, 0)
	end)

	it("show the Compartment line, the notice modules, the sharing switch and the debug sections", function()
		A().Store:Records("bankreq")[BOB .. ":1"] = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime(),
			requester = BOB, kind = "withdraw", status = "open", amount = 10000, created = GetServerTime(), history = {} }
		A().Bus:Emit("STORE_CHANGED", "bankreq", BOB .. ":1", "remote")
		Mock.Advance(65)
		local tip = { lines = {} }
		function tip:AddLine(t) self.lines[#self.lines + 1] = t end
		A().Shell.FillTooltip(tip)
		contains(table.concat(tip.lines, "\n"), "Action Center")
		local modules = {}
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do modules[def.id] = true end
		truthy(modules.bank); truthy(modules.groups); truthy(modules.digest)
		local share = false
		for _, section in ipairs(A().ShareModel.Describe()) do if section.id == "addons" then share = true end end
		truthy(share, "What I share lists the addons")
		local titles = {}
		for _, section in ipairs(A().Diagnostics.Collect().sections) do titles[section.title] = true end
		for _, title in ipairs({ "Actions", "Notify", "Digest", "Groups", "Game finder", "Census" }) do truthy(titles[title], title) end
	end)
end)

describe("the switch of M10, as shipped (M10.10)", function()
	before_boot(withFDCP)

	it("is on", function()
		eq(A().Features.season, true)
		truthy(A().Features.On("season"))
		for _, set in ipairs({ "guildcfg", "season", "avail", "rally" }) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows its views, commands and help lines", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, view in ipairs({ "season", "availability" }) do
			contains(help, "/accord " .. view)
			Mock.Slash("/accord " .. view)
			eq(A().Shell.selected, view)
			truthy(A().Shell.views[view].frame:IsVisible(), view)
			isNil(A().Shell.views[view].failed, view)
		end
		local titles = {}
		for _, section in ipairs(A().Diagnostics.Collect().sections) do titles[section.title] = true end
		truthy(titles.Integrations); truthy(titles.FDCP)
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M11, as shipped (M11.8)", function()
	before_boot(withFDCP)

	it("is on", function()
		eq(A().Features.raid, true)
		truthy(A().Features.On("raid"))
		for _, set in ipairs({ "guildcfg", "handbook" }) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows the Handbook and Raid views, their commands and help lines, and the loot source", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, view in ipairs({ "handbook", "raid" }) do
			contains(help, "/accord " .. view)
			Mock.Slash("/accord " .. view)
			eq(A().Shell.selected, view)
			truthy(A().Shell.views[view].frame:IsVisible(), view)
			isNil(A().Shell.views[view].failed, view)
		end
		truthy(A().Integrations:SetSource("loot", "fdcp"))
		eq(#Mock.errors, 0)
	end)

	it("remembers the Handbook view as the last one", function()
		Mock.Slash("/accord handbook")
		eq(A().Config:Get("char.ui.lastView"), "handbook")
	end)
end)

describe("the switch of M12, as shipped (M12.9)", function()
	before_boot(withFDCP)

	it("is on", function()
		eq(A().Features.recruit, true)
		truthy(A().Features.On("recruit"))
		for _, set in ipairs({ "trials", "mentor" }) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows its commands and help lines, the Mentors page, the Trials page and the sharing rows", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		contains(help, "/accord recruit")
		contains(help, "/accord welcome")
		Mock.Slash("/accord recruit")
		Mock.Slash("/accord welcome")
		Mock.Slash("/accord reputation")
		truthy(A().Shell:OpenView("mentors"), "the Mentors page of Guild (M13.7)")
		truthy(A().OfficersView:OpenPage("trials"))
		local share = {}
		for _, section in ipairs(A().ShareModel.Describe()) do share[section.id] = true end
		truthy(share.welcome); truthy(share.mentor)
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch recruit (M12), off", function()
	before_boot(function(M)
		withFDCP(M)
		M.features = { recruit = false }
	end)

	-- the whole behaviour of each part with the switch off is in the tests of M12.2-M12.5
	it("hides the commands, the Mentors mode and the sharing rows, and takes no record", function()
		eq(A().Features.recruit, false)
		falsy(A().Features.On("recruit"))
		for _, set in ipairs({ "trials", "mentor" }) do falsy(A().Store.IsActive(set), set) end
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		falsy(help:find("/accord recruit", 1, true))
		falsy(help:find("/accord welcome", 1, true))
		Mock.Slash("/accord reputation")
		falsy(A().ReputationView:SetMode("mentors"))
		falsy(A().OfficersView:OpenPage("trials"))
		for _, section in ipairs(A().ShareModel.Describe()) do
			truthy(section.id ~= "welcome" and section.id ~= "mentor", section.id)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M13, as shipped (M13.11)", function()
	before_boot(withFDCP)

	local SETS = { "orders", "wish", "board", "goals" }
	local COMMANDS = { "market", "shopping", "goals" }

	it("is on", function()
		eq(A().Features.econ, true)
		truthy(A().Features.On("econ"))
		for _, set in ipairs(SETS) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows its commands and help lines, the views and the sharing rows", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, command in ipairs(COMMANDS) do contains(help, "/accord " .. command) end
		for _, command in ipairs(COMMANDS) do Mock.Slash("/accord " .. command) end
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("Unknown command", 1, true))
		local views = {}
		for _, v in ipairs(A().Shell:ViewList()) do views[v.id] = true end
		for _, id in ipairs({ "market", "orders", "shopping", "goals" }) do truthy(views[id], id) end
		local share = {}
		for _, section in ipairs(A().ShareModel.Describe()) do share[section.id] = true end
		for _, set in ipairs(SETS) do
			if set ~= "goals" then truthy(share[set], set) end  -- the goals row is for officers
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch econ (M13), off", function()
	before_boot(function(M)
		withFDCP(M)
		M.features = { econ = false }
	end)

	-- the whole behaviour of each part with the switch off is in the tests of M13.2-M13.9
	it("hides the commands, the views and the sharing rows, and takes no record", function()
		eq(A().Features.econ, false)
		falsy(A().Features.On("econ"))
		for _, set in ipairs({ "orders", "wish", "board", "goals" }) do falsy(A().Store.IsActive(set), set) end
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, command in ipairs({ "market", "shopping", "goals" }) do
			falsy(help:find("/accord " .. command, 1, true), command)
			Mock.Slash("/accord " .. command)
			contains(table.concat(Mock.PlainOutput(), "\n"), "Unknown command '" .. command .. "'")
		end
		for _, v in ipairs(A().Shell:ViewList()) do
			truthy(v.id ~= "market" and v.id ~= "orders" and v.id ~= "shopping" and v.id ~= "goals", v.id)
		end
		falsy(A().Shell:OpenView("market"))
		for _, section in ipairs(A().ShareModel.Describe()) do
			truthy(section.id ~= "orders" and section.id ~= "wish" and section.id ~= "board" and section.id ~= "goals", section.id)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the actions switch, off", function()
	before_boot(function(M)
		M.features = { actions = false }
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Officer", rank = 1, guid = OFF }, { name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		} }
	end)

	local function request()
		A().Store:Records("bankreq")[BOB .. ":1"] = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime(), requester = BOB,
			kind = "withdraw", status = "open", amount = 10000, created = GetServerTime(), history = {} }
		A().Bus:Emit("STORE_CHANGED", "bankreq", BOB .. ":1", "remote")
		Mock.Advance(65)
	end

	it("is off when the switch says so", function()
		eq(A().Features.actions, false)
		falsy(A().Features.On("actions"))
	end)

	it("has no Action Center view, command, help line or tooltip line, and lists nothing", function()
		request()
		Mock.Slash("/accord")
		for _, v in ipairs(A().Shell:ViewList()) do truthy(v.id ~= "actions") end
		isNil(Pages.Row("actions"))
		falsy(A().Shell:Select("actions"))
		Mock.Slash("/accord help")
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("/accord inbox", 1, true))
		Mock.Slash("/accord inbox")
		contains(table.concat(Mock.PlainOutput(), "\n"), "Unknown command 'inbox'")
		eq(#A().Actions:Rows(), 0)
		eq(A().Actions:Count(), 0)
		local tip = { lines = {} }
		function tip:AddLine(t) self.lines[#self.lines + 1] = t end
		A().Shell.FillTooltip(tip)
		falsy(table.concat(tip.lines, "\n"):find("Action Center", 1, true))
		isNil(A().ActionsView.frame)
		falsy(A().Diagnostics.Report():find("Actions:", 1, true))
	end)

	it("keeps no craft reminder", function()
		ChatFrame_OpenChat = function() end
		C_Spell.GetSpellLink = nil
		Mock.spells.known[2330] = { name = "Minor Healing Potion", icon = 1 }
		truthy((A().Recipes:OpenCraftRequest(BOB, 2330)))
		isNil(A().GuildKey:Data().craftAsks)
	end)
end)

describe("the switch groups (M9.6) is off", function()
	before_boot(function(M)
		M.features = { groups = false, quests = false }   -- the quest log would send its own record meanwhile
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		} }
	end)

	it("switched off: the set takes nothing, GAPP and GASK are ignored, nothing is sent", function()
		eq(A().Features.groups, false)
		falsy(A().Features.On("groups"))
		falsy(A().Store.IsActive("groups"))
		local t = GetServerTime()
		local rec = { id = BOB .. ":1", author = BOB, rev = 1, time = t, kind = "quest", act = "x", min = 1, max = 60, size = 5,
			have = 1, need = { d = 1 }, created = t, ends = t + 3600, status = "open" }
		eq(A().Store:Receive("groups", { rec }, "Bob", "GUILD"), 0)
		local before = #Mock.chat.sent
		A().Bus:Emit("NET_MESSAGE", { t = "GASK", h = "" }, "Bob", "GUILD")
		A().Bus:Emit("NET_MESSAGE", { t = "GAPP", g = "x", k = "apply", r = "t" }, "Bob", "WHISPER")
		falsy(A().Groups:Post({ kind = "quest", act = "x", need = { d = 1 } }))
		Mock.Advance(120)
		eq(#Mock.chat.sent, before)
		eq(A().Store:Count("groups"), 0)
	end)
end)

describe("the switch census (M9.9) is off", function()
	before_boot(function(M)
		M.features = { census = false, quests = false }
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		} }
	end)

	-- the whole behaviour with the switch off and on is in Tests/test_addons_census.lua
	it("switched off: no view, and nothing of the addon census is sent", function()
		eq(A().Features.census, false)
		falsy(A().Features.On("census"))
		falsy(A().Store.IsActive("addons"))
		A().Config.db.account.settings.notify.groups.off.match = true   -- else the first HELLO asks for the groups (GASK)
		local before = #Mock.chat.sent
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(200)
		eq(#Mock.chat.sent, before)
		eq(A().Store:Count("addons"), 0)
		for _, v in ipairs(A().Shell:ViewList()) do truthy(v.id ~= "addons") end
	end)
end)

describe("the switch of M14, as shipped (M14.6)", function()
	before_boot(withFDCP)

	local SETS = { "news", "motd", "polls", "ballots" }
	local COMMANDS = { "news", "motd", "polls", "kudos" }

	it("is on", function()
		eq(A().Features.bulletin, true)
		truthy(A().Features.On("bulletin"))
		for _, set in ipairs(SETS) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows its commands and help lines, the pages and the sharing rows", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, command in ipairs(COMMANDS) do
			contains(help, "/accord " .. command)
			Mock.Slash("/accord " .. command)
			eq(A().Shell.selected, command)
			truthy(A().Shell.views[command].frame:IsVisible(), command)
			isNil(A().Shell.views[command].failed, command)
		end
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("Unknown command", 1, true))
		local share = {}
		for _, section in ipairs(A().ShareModel.Describe()) do share[section.id] = true end
		-- the Announcements and Polls rows are for who writes them: the officer of this guild
		for _, id in ipairs({ "news", "motd", "ballots", "polls", "kudos", "kudosgot" }) do truthy(share[id], id) end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch bulletin (M14), off", function()
	before_boot(function(M)
		withFDCP(M)
		M.features = { bulletin = false }
	end)

	-- the whole behaviour of each part with the switch off is in the tests of M14.2-M14.5
	it("hides the commands, the pages and the sharing rows, and takes no record", function()
		eq(A().Features.bulletin, false)
		falsy(A().Features.On("bulletin"))
		for _, set in ipairs({ "news", "motd", "polls", "ballots" }) do falsy(A().Store.IsActive(set), set) end
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		for _, command in ipairs({ "news", "motd", "polls", "kudos" }) do
			falsy(help:find("/accord " .. command, 1, true), command)
			Mock.Slash("/accord " .. command)
			contains(table.concat(Mock.PlainOutput(), "\n"), "Unknown command '" .. command .. "'")
			falsy(A().Shell:OpenView(command), command)
		end
		for _, v in ipairs(A().Shell:ViewList()) do
			truthy(v.id ~= "news" and v.id ~= "motd" and v.id ~= "polls" and v.id ~= "kudos", v.id)
		end
		for _, section in ipairs(A().ShareModel.Describe()) do
			truthy(section.id ~= "news" and section.id ~= "motd" and section.id ~= "polls" and section.id ~= "ballots"
				and section.id ~= "kudos" and section.id ~= "kudosgot", section.id)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M15, as shipped (M15.8)", function()
	before_boot(withFDCP)

	local SETS = { "community", "legacy", "bingo", "quiz", "santa", "builds" }
	local COMMANDS = { "builds", "legacy", "bingo", "quiz", "santa" }
	local OPENS = { builds = "talents" }   -- /accord builds opens the Builds destination's Talent trees (M18.14)

	it("is on", function()
		eq(A().Features.community, true)
		truthy(A().Features.On("community"))
		for _, set in ipairs(SETS) do truthy(A().Store.IsActive(set), set) end
	end)

	it("shows its commands and help lines, the pages, the settings page and the sharing rows", function()
		Mock.Slash("/accord help")
		local help = table.concat(Mock.PlainOutput(), "\n")
		contains(help, "/accord rares")
		for _, command in ipairs(COMMANDS) do
			contains(help, "/accord " .. command)
			Mock.Slash("/accord " .. command)
			local view = OPENS[command] or command
			eq(A().Shell.selected, view)
			truthy(A().Shell.views[view].frame:IsVisible(), command)
			isNil(A().Shell.views[view].failed, command)
		end
		-- the sightings are the player's choice, off until switched on
		Mock.Slash("/accord rares")
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("Unknown command", 1, true))
		truthy(A().Shell:OpenView("settings:community"))
		local share = {}
		for _, section in ipairs(A().ShareModel.Describe()) do share[section.id] = true end
		-- bounties, quiz results and builds are for who writes them: the officer of this guild
		for _, id in ipairs({ "rares", "legacy", "bingo", "bounties", "quiz", "quizResults", "santa", "builds" }) do
			truthy(share[id], id)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M16, as shipped (M16.6)", function()
	before_boot(withFDCP)

	it("is on", function()
		eq(A().Features.quests, true)
		truthy(A().Features.On("quests"))
		truthy(A().Store.IsActive("quests"))
	end)

	it("shows its command and help line, the page, the sharing row and the debug section", function()
		Mock.Slash("/accord help")
		contains(table.concat(Mock.PlainOutput(), "\n"), "/accord quests")
		Mock.Slash("/accord quests")
		eq(A().Shell.selected, "quests")
		truthy(A().Shell.views.quests.frame:IsVisible())
		isNil(A().Shell.views.quests.failed)
		local share = false
		for _, section in ipairs(A().ShareModel.Describe()) do if section.id == "quests" then share = true end end
		truthy(share, "What I share lists the quest log")
		local titles = {}
		for _, section in ipairs(A().Diagnostics.Collect().sections) do titles[section.title] = true end
		truthy(titles["Quest logs"])
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M17, as shipped (M17.7)", function()
	before_boot(withFDCP)

	it("is on, with econ under it", function()
		eq(A().Features.professions, true)
		truthy(A().Features.On("professions"))
		truthy(A().ProfData.Rows("rank"), "the tables decode")
	end)

	it("shows its command and help line, the page, the sharing row, the credit and the debug sections", function()
		Mock.Slash("/accord help")
		contains(table.concat(Mock.PlainOutput(), "\n"), "/accord level")
		Mock.Slash("/accord level")
		eq(A().Shell.selected, "levelling")
		truthy(A().Shell.views.levelling.frame:IsVisible())
		isNil(A().Shell.views.levelling.failed)
		truthy(A().About.ProfessionData(), "the credit of the tables")
		local share = false
		for _, section in ipairs(A().ShareModel.Describe()) do if section.id == "levelling" then share = true end end
		truthy(share, "What I share says the route stays local")
		local titles = {}
		for _, section in ipairs(A().Diagnostics.Collect().sections) do titles[section.title] = true end
		for _, title in ipairs({ "ProfSkills", "SkillThresholds", "ProfRoute", "ProfSeen", "ProfTracker" }) do
			truthy(titles[title], title)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M18, as shipped (M18.6)", function()
	before_boot(withFDCP)

	it("is on, with groups under it", function()
		eq(A().Features.groupfinder, true)
		truthy(A().Features.On("groupfinder"))
		truthy(A().Groups.FinderOn())
	end)

	it("gives the Groups view the split page instead of the three pages of M9", function()
		Mock.Slash("/accord groups")
		eq(A().Shell.selected, "groups")
		local view = A().Shell.views.groups
		truthy(view.frame:IsVisible())
		isNil(view.failed)
		deepEq(view.pages(), { { id = "list", label = "Group finder" } })
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of the Builds destination, as shipped (M18.14)", function()
	before_boot(withFDCP)

	it("is on, and needs community", function()
		eq(A().Features.buildkit, true)
		truthy(A().Features.On("buildkit"))
		deepEq(A().Features.REQUIRES.buildkit, { "community" })
		A().Features.community = false
		falsy(A().Features.On("buildkit"), "nothing of it without community")
		A().Features.community = true
		A().Features.buildkit = false
		falsy(A().Features.On("buildkit"))
		A().Features.buildkit = true
	end)

	it("puts Builds in the rail after Economy and before Raid (owner, 2026-12-01), and opens Talent trees from /accord builds", function()
		local order = {}
		for i, d in ipairs(A().Shell:DestList()) do order[d.id] = i end
		eq(order.build, order.economy + 1)
		Mock.Slash("/accord builds")
		Mock.Advance(2)
		eq(A().Shell.selected, "talents")
		eq(A().Shell.content.dest, "build")
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M19, as shipped (M19.7)", function()
	before_boot(withFDCP)

	it("is on, and needs no other switch", function()
		eq(A().Features.personal, true)
		truthy(A().Features.On("personal"))
		isNil(A().Features.REQUIRES.personal)
		A().Features.personal = false
		falsy(A().Features.On("personal"))
		A().Features.personal = true
	end)

	it("puts Personal in the rail after Home (owner, 2026-12-01), with its pages", function()
		local order = {}
		for i, d in ipairs(A().Shell:DestList()) do order[d.id] = i end
		eq(order.personal, order.home + 1)
		local keys = {}
		for _, p in ipairs(A().Shell:PageList("personal")) do keys[#keys + 1] = p.key end
		deepEq(keys, { "characters", "search", "timers", "progress", "todo", "overtime", "diary", "partners", "blacklist" })   -- by category (#755); Played with M19.9, Blacklist M19.10, Over time M19.11, Diary M19.13, To-do M19.14
		truthy(A().Shell:OpenView("characters"))
		eq(A().Shell.content.dest, "personal")
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M20, as shipped (M20.6)", function()
	before_boot(withFDCP)

	it("is on, needs no other switch, and each part goes quiet when it is turned off", function()
		eq(A().Features.discovery, true)
		truthy(A().Features.On("discovery"))
		isNil(A().Features.REQUIRES.discovery)
		truthy(A().Store.IsActive("gprofile"))
		truthy(A().GuildProfile:CanWrite())
		A().Features.discovery = false
		falsy(A().Features.On("discovery"))
		falsy(A().Store.IsActive("gprofile"))
		falsy(A().GuildProfile:CanWrite())
		eq(select(2, A().GuildProfile:Save({ sub = "x" })), "off")
		A().Features.discovery = true
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M21 (on since M21.6)", function()
	before_boot(withFDCP)

	it("is on, needs no other switch, and Eligible no longer says the switch is off", function()
		eq(A().Features.security, true)
		truthy(A().Features.On("security"))
		isNil(A().Features.REQUIRES.security)
		truthy(select(2, A().Security:Eligible()) ~= "switch off")   -- who observes is test_security (SEC-02)
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M22 (on since M22.4)", function()
	before_boot(withFDCP)

	it("is on and needs `discovery`", function()
		eq(A().Features.applications, true)
		truthy(A().Features.On("applications"))
		deepEq(A().Features.REQUIRES.applications, { "discovery" })
		A().Features.discovery = false
		falsy(A().Features.On("applications"), "without discovery")
		A().Features.discovery = true
		eq(#Mock.errors, 0)
	end)
end)

describe("the catalogue switch, as shipped", function()
	it("is on and needs `discovery`", function()
		eq(A().Features.catalog, true)
		truthy(A().Features.On("catalog"))
		deepEq(A().Features.REQUIRES.catalog, { "discovery" })
		A().Features.discovery = false
		falsy(A().Features.On("catalog"), "without discovery")
		A().Features.discovery = true
	end)
end)

describe("the switch of M32, as shipped (M32.7b)", function()
	before_boot(withFDCP)

	it("is on, needs `season`, and has guild events on the new sync engine, which runs in every copy since M31.4; the old page Events is gone", function()
		eq(A().Features.schedule, true)
		truthy(A().Features.On("schedule"))
		deepEq(A().Features.REQUIRES.schedule, { "season" })
		truthy(A().Store:OnEngine(), "the engine runs in every copy since M31.4") truthy(A().GuildEvents.Enabled())
		isNil(A().Shell.views.events) isNil(A().EventsView) isNil(A().Store.SETS.raidev)
		Mock.Slash("/accord help")
		falsy(table.concat(Mock.PlainOutput(), "\n"):find("/accord events -", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

describe("the switch of M32 on the new sync engine", function()
	before_boot(function(M) M.useEngine = true withFDCP(M) end)

	it("shows Schedule, and /accord events opens it", function()
		truthy(A().Store:OnEngine()) truthy(A().GuildEvents.Enabled())
		Mock.Slash("/accord events")
		eq(A().Shell.selected, "schedule")
		truthy(A().Shell.views.schedule.frame:IsVisible())
		isNil(A().Shell.views.schedule.failed)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Raid tab is hidden from the interface for the moment (owner, 2026-12-22)", function()
	before_boot(function(M) M.features = { season = true, raid = true } withFDCP(M) end)

	it("has no tab and no menu entry as shipped, and comes back when View.HIDDEN is false", function()
		A().RaidView.HIDDEN = true
		truthy(A().Features.On("raid"))
		falsy(A().Shell.Visible(A().Shell.views.raid))
		A().RaidView.HIDDEN = false
		truthy(A().Shell.Visible(A().Shell.views.raid))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Raid destination is hidden from the interface for the moment (owner, 2026-12-27)", function()
	before_boot(function(M) M.features = { season = true, raid = true, recruit = true, schedule = true } withFDCP(M) end)

	local function asShipped()
		A().RaidView.HIDDEN, A().SeasonView.HIDDEN = true, true
		A().Shell:Refresh()
	end

	it("ships with both pages hidden: the rail has no Raid entry, the other pages of the switch stay", function()
		eq(T.shipped.raid, true)
		eq(T.shipped.season, true)
		asShipped()
		for _, d in ipairs(A().Shell:DestList()) do ne(d.id, "raid") end
		truthy(A().Shell.Visible(A().Shell.views.availability))
		truthy(A().Shell.Visible(A().Shell.views.schedule))
		truthy(A().Features.On("season"), "the switch is as it was")
		A().SeasonView.HIDDEN = false
		truthy(A().Shell.Visible(A().Shell.views.season), "false brings it back")
	end)

	it("offers no way into the hidden pages", function()
		asShipped()
		local before = #Mock.chat
		Mock.Slash("/accord help")
		for i = before + 1, #Mock.chat do
			falsy(tostring(Mock.chat[i]):find("/accord season ", 1, true), tostring(Mock.chat[i]))
			falsy(tostring(Mock.chat[i]):find("/accord raid ", 1, true), tostring(Mock.chat[i]))
		end
		eq(A().Pages.Ask("view.shows", "season"), false)
		falsy(A().Shell:OpenView("season"))
		for _, step in ipairs(A().FirstRun.SETUP) do
			if step.key == "season" then truthy(step.done(), "nothing to set up on a hidden page") end
		end
	end)

	it("a saved last page that was Season opens another page", function()
		asShipped()
		A().Config:Set("char.ui.lastView", "season")
		ne(A().Shell:DefaultKey(), "season")
		notNil(A().Shell:DefaultKey())
	end)
end)
