-- The names by which Data/ and Net/ ask the interface (Core/Pages.lua, M36.2) and the events that replaced their calls
-- to a view. A test of the names, not a check of the layers: that one comes with the kit (ADR 0057).
local function A() return AzerothAccord end
local function Pages() return AzerothAccord.Pages end

local ME = "Player-1-0000A001"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = ME, online = true },
	} }
end

-- Every `Pages.Ask("name"` of the files of Data/ and Net/ as they were loaded: { name -> the files }, and the number of
-- calls whose name is not written out.
local function asked()
	local names, unnamed = {}, 0
	for _, file in ipairs(Mock.loadedFiles) do
		if file:find("^AzerothAccord/Data/") or file:find("^AzerothAccord/Net/") then
			local source = Mock.ReadSource(file)
			local calls, named = 0, 0
			for _ in source:gmatch("Pages%.Ask%(") do calls = calls + 1 end
			for name in source:gmatch('Pages%.Ask%("([%w%.]+)"') do
				named = named + 1
				names[name] = names[name] or {}
				names[name][#names[name] + 1] = file
			end
			unnamed = unnamed + calls - named
		end
	end
	return names, unnamed
end

-- Puts a recorder in place of `object[method]` for the run of `fn`; returns the calls it got, as texts.
local function spy(list, fn)
	local calls, old = {}, {}
	for i, s in ipairs(list) do
		local object, method, answer = s[1], s[2], s[3]
		old[i] = object[method]
		object[method] = function(...)
			local args = { ... }
			local from = args[1] == object and 2 or 1   -- with ":" the object comes first
			local out = {}
			for k = from, select("#", ...) do out[#out + 1] = tostring(args[k]) end
			calls[#calls + 1] = method .. "(" .. table.concat(out, ",") .. ")"
			return answer
		end
	end
	local ok, err = pcall(fn)
	for i, s in ipairs(list) do s[1][s[2]] = old[i] end
	if not ok then error(err, 0) end
	return table.concat(calls, " ")
end

describe("the registry of pages", function()
	it("gives the function's answers back, and nothing for a name nobody registered", function()
		eq(Pages().Has("test.none"), false)
		eq(select("#", Pages().Ask("test.none", 1)), 0)
		eq(Pages().Register("test.two", function(a, b) return b, a end), true)
		local x, y = Pages().Ask("test.two", 1, 2)
		eq(x, 2)
		eq(y, 1)
		eq(Pages().Register("test.two", function() return "again" end), true)
		eq(Pages().Ask("test.two"), "again")
		eq(Pages().Register("test.bad", "no function"), false)
		eq(Pages().Has("test.bad"), false)
	end)

	it("has every name that Data/ and Net/ ask for, and they write each name out", function()
		local names, unnamed = asked()
		eq(unnamed, 0)
		local n = 0
		for name, files in pairs(names) do
			n = n + 1
			truthy(Pages().Has(name), "nobody registers '" .. name .. "', asked by " .. table.concat(files, ", "))
		end
		truthy(n >= 40, "the scan found only " .. n .. " names")
	end)
end)

describe("each name opens its page", function()
	-- name, the arguments, the view that answers, its method, what the method gets
	local CASES = {
		{ "absence", {}, "SettingsView", "ShowAbsence", "ShowAbsence()" },
		{ "attendance", { "k1" }, "AttendanceView", "Open", "Open(k1)" },
		{ "auction", { "A:x:1" }, "AuctionView", "Open", "Open(A:x:1)" },
		{ "backup", {}, "SettingsView", "ShowBackup", "ShowBackup()" },
		{ "bankrequest", { "r1", "inbox" }, "BankRequestsView", "ShowRequest", "ShowRequest(r1,inbox)" },
		{ "blacklist", { 3 }, "BlacklistView", "Open", "Open(3)" },
		{ "board", { "b1" }, "BoardView", "Open", "Open(b1)" },
		{ "copywindow", {}, "CopyWindow", "Open", "Open()" },
		{ "goal", { "g1" }, "GoalsView", "Open", "Open(g1)" },
		{ "groups.listing", { "l1" }, "GroupsView", "ShowListing", "ShowListing(l1)" },
		{ "groups.mine", {}, "GroupsView", "ShowMine", "ShowMine()" },
		{ "guildblacklist", { "p1" }, "GuildBlacklistView", "Open", "Open(p1)" },
		{ "handbook", { "h1" }, "HandbookView", "Open", "Open(h1)" },
		{ "handbook", { "h1", 4 }, "HandbookView", "OpenConflict", "OpenConflict(h1,4)" },
		{ "kudos", {}, "KudosView", "Open", "Open()" },
		{ "member", { ME }, "MemberCard", "Open", "Open(" .. ME .. ")" },
		{ "news", {}, "NewsView", "Open", "Open()" },
		{ "officers", { "queue" }, "OfficersView", "OpenPage", "OpenPage(queue)" },
		{ "order", { "o1" }, "OrdersView", "Open", "Open(o1)" },
		{ "polls", { "v1" }, "PollsView", "Open", "Open(v1)" },
		{ "rally", { "y1" }, "RalliesView", "Open", "Open(y1)" },
		{ "recipe", { ME, 171, "craft" }, "RecipeView", "Open", "Open(" .. ME .. ",171,craft)" },
		{ "releasenews", { "r" }, "ReleaseNewsWindow", "Request", "Request(r)" },
		{ "repeat", { "p9" }, "RepeatsView", "Open", "Open(p9)" },
		{ "schedule", { "e1" }, "ScheduleView", "Notice", "Notice(e1)" },
		{ "schedule", {}, "ScheduleView", "Open", "Open()" },
		{ "todo", { "todo" }, "TodoView", "Open", "Open(todo)" },
		{ "trial", { "t1" }, "TrialsView", "Open", "Open(t1)" },
		{ "welcome", {}, "OnboardingView", "ShowList", "ShowList()" },
		{ "view", { "bank" }, "Shell", "OpenView", "OpenView(bank)" },
		{ "about", {}, "Shell", "OpenView", "OpenView(settings:info)" },
	}

	it("the view of each name is called with the arguments of the caller", function()
		guild()
		for _, c in ipairs(CASES) do
			local view = A()[c[3]]
			truthy(view and type(view[c[4]]) == "function", c[3] .. "." .. c[4])
			eq(spy({ { view, c[4], true } }, function() Pages().Ask(c[1], unpack(c[2])) end), c[5], c[1])
		end
	end)

	it("a line of the digest opens its view, and the page of the Action Center", function()
		local Shell, View = A().Shell, A().ActionsView
		local answer
		eq(spy({ { Shell, "OpenView", true }, { View, "ShowPage" } },
			function() answer = Pages().Ask("digest", "actions", "notices") end), "OpenView(actions) ShowPage(notices)")
		eq(answer, true)
		eq(spy({ { Shell, "OpenView", true }, { View, "ShowPage" } },
			function() Pages().Ask("digest", "actions") end), "OpenView(actions) ShowPage(inbox)")
		eq(spy({ { Shell, "OpenView", true }, { View, "ShowPage" } },
			function() Pages().Ask("digest", "roster", "x") end), "OpenView(roster)")
		eq(spy({ { Shell, "OpenView", false }, { View, "ShowPage" } },
			function() answer = Pages().Ask("digest", "actions") end), "OpenView(actions)")
		eq(answer, false)
	end)

	it("a notice of a build chooses it before its page opens", function()
		local Shell, BS = A().Shell, A().BuildsShell
		local answer
		eq(spy({ { Shell, "OpenView", true }, { BS, "SetAll" } },
			function() answer = Pages().Ask("build", "talents", "b1", nil, "MAGE", 2, "raid") end), "SetAll(MAGE,raid,2) OpenView(talents)")
		eq(answer, true)
		eq(A().TalentsView.chosen, "b1")
		eq(spy({ { Shell, "OpenView", true }, { BS, "SetClass" }, { BS, "SetSpec" } },
			function() Pages().Ask("build", "guides", "g1", "guide", "MAGE", A().BuildKit.ALL_SPECS, "all") end),
			"SetClass(MAGE) SetSpec(" .. tostring(A().BuildKit.ALL_SPECS) .. ") OpenView(guides)")
		eq(A().GuidesView.selected, "g1")
		eq(Pages().Ask("build", nil, "b1"), false)
	end)

	it("the Action Center opens for a real view name, and /accord blacklist opens its form", function()
		guild()
		eq(Pages().Ask("view", "actions"), true)
		eq(A().Shell.selected, "actions")
		truthy(spy({ { A().BlacklistView, "OpenForm", true } }, function() Pages().Ask("blacklist.command", nil) end):find("^OpenForm%("))
	end)

	it("every notice of every module opens without an error", function()
		guild()
		local Notify = A().Notify
		local errors, opened = Notify.errorCount, 0
		for _, def in ipairs(Notify:Modules()) do
			for _, k in ipairs(def.kinds) do
				if k.open or def.open then
					Notify:Open({ module = def.id, kind = k.id, key = "x#1", page = "mine", view = "actions", seq = 0, time = 0 })
					opened = opened + 1
				end
			end
		end
		truthy(opened >= 20, "only " .. opened .. " notices have an opener")
		eq(Notify.errorCount, errors)
		eq(A().Bus.errorCount, 0)
	end)

	it("the quick actions of the rows are given by name", function()
		for _, name in ipairs({ "Auction", "Bank", "Group", "Order", "Poll" }) do
			local answer
			eq(spy({ { A().ActionsQuick, name, "quick" } }, function() answer = Pages().Ask("quick." .. name:lower(), "a", "b") end),
				name .. "(a,b)")
			eq(answer, "quick")
		end
	end)

	it("the global search gets the pages the rail shows", function()
		guild()
		local pages = Pages().Ask("search.pages")
		local Shell, n = A().Shell, 0
		for _, dest in ipairs(Shell:DestList()) do n = n + #Shell:PageList(dest.id) end
		truthy(n > 0)
		eq(#pages, n)
		truthy(pages[1].key)
		truthy(pages[1].dest)
		eq(Pages().Ask("search.shows", "bank"), true)
		eq(Pages().Ask("search.shows", "nowhere"), false)
	end)
end)

describe("the events in place of a call to a view", function()
	it("reach the toasts in the order of the calls", function()
		local Toast, Bus = A().Toast, A().Bus
		eq(spy({ { Toast, "Resume" }, { Toast, "Push" }, { Toast, "Reset" }, { Toast, "Muted" } }, function()
			Bus:Emit("NOTICES_FREE")
			Bus:Emit("NOTICE_OUT", "e")
			Bus:Emit("NOTICE_MUTED", "e", "KEY")
			Bus:Emit("NOTICES_DROPPED")
		end), "Resume() Push(e) Muted(e,KEY) Reset()")
	end)

	it("reach the badges and the member card", function()
		local Bus = A().Bus
		eq(spy({ { A().Shell, "UpdateBadges" }, { A().GuildTab, "SetBadge" } }, function() Bus:Emit("BANK_WAITING_CHANGED", 3) end),
			"UpdateBadges() SetBadge(3)")
		eq(spy({ { A().MemberCard, "Refresh" } }, function() Bus:Emit("FRIENDS_CHANGED") end), "Refresh()")
	end)

	it("are delivered while the overload guard has paused Accord, as the calls were", function()
		local Bus, Perf = A().Bus, A().Perf
		local real = Perf.Paused
		Perf.Paused = function() return true end
		local got = spy({ { A().Toast, "Push" }, { A().GuildTab, "SetBadge" }, { A().Shell, "UpdateBadges" } }, function()
			Bus:Emit("NOTICE_OUT", "e")
			Bus:Emit("BANK_WAITING_CHANGED", 1)
		end)
		local other = 0
		local function listen() other = other + 1 end
		Bus:On("TEST_PAGES", listen)
		Bus:Emit("TEST_PAGES")
		Bus:Off("TEST_PAGES", listen)
		Perf.Paused = real
		eq(got, "Push(e) UpdateBadges() SetBadge(1)")
		eq(other, 0)
	end)
end)
