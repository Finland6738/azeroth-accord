-- The pages of a section, in a menu at the side or in the tabs at the top (issue #755, steps 2 and 3; SPEC-04 §10,
-- docs/specs/ui-style.md §9.11.1, SPEC-10 Q300-Q304): the list of the pages for each role, the categories, the three forms
-- of the menu, what is remembered, every way in, the views inside a page and the change of the setting while the window is
-- open. The widget itself is in Tests/test_widgets.lua, the rail and the tabs in Tests/test_ui_shell.lua.
local function A() return AzerothAccord end
local function Shell() return A().Shell end
local function Win() return A().Window end
local function content() return Shell().content end
local function menu() return content().menu end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end
local function setting(where) truthy(A().SettingsModel.SetLook("pageMenu", where)) end

local function guild(rank) return function(M) M.guild.Set{ name = "Accord", myRank = rank or 3 } end end

-- The row of the menu with this id, or nil when it does not show.
local function row(id)
	for i, r in ipairs(menu().ids) do if r == id then return menu().buttons[i] end end
end
local function rows() return { unpack(menu().ids) } end
local function keys(dest)
	local out = {}
	for i, p in ipairs(Shell():PageList(dest)) do out[i] = p.key end
	return out
end
-- The mock gives no width to a frame anchored by two corners: the panel gets one here, as the client would.
local function panel(width)
	content():SetWidth(width)
	Mock.RunScript(content(), "OnSizeChanged")
end
local function clicks(list) for _, id in ipairs(list) do row(id):Click() end end

---------------------------------------------------------------------------------------------------------------------
describe("the pages of each destination (SPEC-04 §10.1)", function()
	-- the list of §10.1 with the switches as they ship; `rares` shows once a sighting is shared or looked for
	local MEMBER = {
		home = { "actions:inbox", "actions:notices", "news", "motd" },
		personal = { "characters", "search", "timers", "progress", "todo", "overtime", "diary", "partners", "blacklist" },
		guild = { "roster", "reputation", "mentors", "addons", "gblacklist", "profile" },
		groups = { "schedule", "groups:list", "quests", "rallies", "availability" },   -- Schedule: switch on and the engine in every copy (M32.7b, M31.4)
		professions = { "professions", "orders", "shopping", "levelling" },
		economy = { "bank", "market", "goals" },
		build = { "build", "talents", "gear", "stats", "guides" },
		raid = { "season", "raid" },   -- Events left with M32.7b
		community = { "handbook", "polls", "kudos", "legacy", "bingo", "quiz" },
		settings = { "settings:settings", "settings:share", "settings:community", "settings:info" },
	}
	-- since M31.4 the engine runs in every copy (To review) and since M32.7b the switch `schedule` is on (Attendance, Warnings)
	local OFFICERS = { "officers:toreview", "officers:queue", "officers:inactive", "officers:timeline", "officers:attendance",
		"officers:warnings", "officers:security", "officers:accounts", "officers:applications", "officers:trials", "officers:profile" }

	local function compare(want)
		local seen = {}
		for _, d in ipairs(Shell():DestList()) do
			local got = keys(d.id)
			if want[d.id] then deepEq(got, want[d.id], d.id) end
			for _, key in ipairs(got) do
				isNil(seen[key], key .. " twice")
				seen[key] = true
			end
		end
		for dest in pairs(want) do truthy(#keys(dest) > 0, dest) end
	end

	it("a member, an officer, the Guild Master", function()
		T.boot(guild(3))
		compare(MEMBER)
		eq(#keys("officers"), 0)
		for _, rank in ipairs({ 1, 0 }) do
			T.boot(guild(rank))
			local want = {}
			for dest, list in pairs(MEMBER) do want[dest] = list end
			want.officers, want.community = OFFICERS, nil
			want.groups = { "schedule", "groups:list", "quests", "rallies", "availability", "repeats" }   -- Templates and repeats: officers (M32.10)
			if rank == 0 then want.settings = nil end
			compare(want)
		end
	end)

	it("with the new sync engine: To review first among the Officers", function()
		T.boot(function(M) guild(0)(M) M.useEngine = true end)
		eq(keys("officers")[1], "officers:toreview")
		eq(keys("officers")[2], "officers:queue")
	end)

	it("without a guild: Guilds, Personal and Settings, with the same menu", function()
		T.boot(function(M) M.features = { discovery = true } M.guild.Leave() end)
		local dests = {}
		for i, d in ipairs(Shell():DestList()) do dests[i] = d.id end
		deepEq(dests, { "guilds", "personal", "settings" })
		eq(keys("guilds")[1], "discover")
		Mock.Slash("/accord")
		truthy(menu():IsVisible())
		deepEq(rows(), keys("guilds"), "a flat list")
		Shell():SelectDest("personal")
		eq(row("personal:characters").heading, true)
	end)

	it("every view has a destination, every page of a destination with categories has one of them", function()
		T.boot(function(M) guild(0)(M) M.useEngine = true end)
		for id, view in pairs(Shell().views) do notNil(view.dest or Shell().VIEW_DEST[id], id .. " has no destination") end
		for dest, list in pairs(Shell().CATEGORIES) do
			notNil(Shell().Destination(dest), dest)
			local named = {}
			for _, c in ipairs(list) do
				for _, key in ipairs(c.pages) do
					isNil(named[key], key .. " in two categories")
					named[key] = true
					local id = Shell().SplitKey(key)
					eq(Shell().DestOf(Shell().views[id]), dest == "community" and id == "builds" and "community" or dest, key)
				end
			end
			-- also the pages that a switch hides today
			for id, view in pairs(Shell().views) do
				if Shell().DestOf(view) == dest then
					for _, p in ipairs(Shell().PagesOf(view) or { { } }) do
						local key = p.id and id .. ":" .. p.id or id
						truthy(named[key], key .. " has no category in " .. dest)
					end
				end
			end
		end
	end)

	it("no page is lost or doubled with any switch off", function()
		T.boot(guild(0))
		for name, on in pairs(A().Features) do
			if on == true then
				A().Features[name] = false
				local listed, n = {}, 0
				for _, d in ipairs(Shell():DestList()) do
					for _, p in ipairs(Shell():PageList(d.id)) do
						isNil(listed[p.key], name .. " off: " .. p.key .. " twice")
						listed[p.key], n = true, n + 1
					end
				end
				for _, view in ipairs(Shell():ViewList()) do
					for _, p in ipairs(Shell().PagesOf(view) or { {} }) do
						local key = p.id and view.id .. ":" .. p.id or view.id
						truthy(listed[key], name .. " off: " .. key .. " is lost")
						n = n - 1
					end
				end
				eq(n, 0, name)
				A().Features[name] = true
			end
		end
	end)

	it("the first row is the page that a destination opens the first time", function()
		T.boot(guild(0))
		Mock.Slash("/accord")
		for _, d in ipairs(Shell():DestList()) do
			Shell().destLast[d.id] = nil
			Shell():SelectDest(d.id, true)
			local first = keys(d.id)[1]
			eq(Shell():KeyOf(Shell().selected), first, d.id)
			for _, id in ipairs(rows()) do if not row(id).heading then eq(id, first) break end end
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the menu at the side", function()
	before_boot(guild(3))

	it("takes the place of the tabs: one pill, the page's name in the row, the page at its right", function()
		Mock.Slash("/accord mentors")
		isNil(content().tabs)
		deepEq(rows(), { "roster", "reputation", "mentors", "addons", "gblacklist", "profile" })
		eq(menu().active, "mentors")
		eq(menu():GetWidth(), A().Widgets.PAGE_MENU_WIDTH)
		local pills = 0
		for i = 1, menu().count do if menu().buttons[i].pill:IsShown() then pills = pills + 1 end end
		eq(pills, 1)
		local bar = content().bar
		truthy(bar.menu:IsShown())
		eq(bar.title:GetText(), "Guild")
		eq(bar.page:GetText(), "Mentors")
		falsy(bar.way:IsShown(), "the menu has its words")
		local _, rel, at, x = content().page:GetPoint(1)
		eq(rel, bar); eq(at, "BOTTOMLEFT"); eq(x, 208 + 12)
		row("addons"):Click()
		eq(Shell().selected, "addons")
		eq(bar.page:GetText(), "Guild addons")
		eq(AzerothAccordCharDB.ui.lastView, "addons")
		truthy(Shell().views.addons.frame:IsVisible())
	end)

	it("a destination with categories has their headings, all open; a closed one is saved for the account and keeps the open page", function()
		Mock.Slash("/accord characters")
		deepEq(rows(), { "personal:characters", "characters", "search", "timers", "progress", "todo", "personal:history",
			"overtime", "diary", "personal:players", "partners", "blacklist" })
		eq(row("personal:characters").label:GetText(), "CHARACTERS")
		row("personal:characters"):Click()
		deepEq(rows(), { "personal:characters", "characters", "personal:history", "overtime", "diary", "personal:players",
			"partners", "blacklist" }, "the open page stays in sight")
		row("personal:history"):Click()
		deepEq(A().Config:Get("account.settings.menuClosed"), { ["personal:characters"] = true, ["personal:history"] = true })
		-- a way in from anywhere does not change what the player closed
		Shell():OpenView("timers")
		deepEq(rows(), { "personal:characters", "timers", "personal:history", "personal:players", "partners", "blacklist" })
		Mock.Reload()
		Mock.Slash("/accord diary")
		-- the diary has its characters under it (issue #879): All characters and the one of the test
		deepEq(rows(), { "personal:characters", "personal:history", "diary", "diary/all", "diary/Player-1-0000A001",
			"personal:players", "partners", "blacklist" })
		row("personal:characters"):Click()
		deepEq(A().Config:Get("account.settings.menuClosed"), { ["personal:history"] = true }, "only the closed ones are saved")
	end)

	it("a category without a page has no heading, and one alone shows its pages without it", function()
		for _, id in ipairs({ "bingo", "quiz", "santa" }) do Shell().views[id].visible = function() return false end end
		Mock.Slash("/accord handbook")
		deepEq(rows(), { "handbook", "polls", "kudos", "legacy" })
	end)

	it("the counts: on the page, on the view that has it while the views show, summed on a closed category", function()
		local n = 2
		Shell().views.timers.badge = function() return n end
		Shell().views.todo.badge = function() return 3 end
		Shell().views.bank.badge = function() return 4 end
		A().BankView.modes.inbox.badge = function() return 4 end
		Mock.Slash("/accord characters")
		eq(row("timers").badge.label:GetText(), "2")
		row("personal:characters"):Click()
		eq(row("personal:characters").badge.label:GetText(), "5", "the sum of the pages it hides")
		n = 7
		Shell():UpdateBadges()
		eq(row("personal:characters").badge.label:GetText(), "10")
		eq(content().rail.items.personal.badge.label:GetText(), "10", "the rail keeps its sum")
		Shell():OpenView("goals")
		eq(row("bank").badge.label:GetText(), "4")
		row("bank"):Click()
		eq(row("bank/inbox").badge.label:GetText(), "4", "on the view")
		falsy(row("bank").badge and row("bank").badge:IsShown(), "and not twice")
		row("market"):Click()
		eq(row("bank").badge.label:GetText(), "4", "back on the page")
	end)

	it("the dot of a page never opened goes when it is opened, and a closed category shows it", function()
		Mock.Slash("/accord characters")
		falsy(row("characters").mark and row("characters").mark:IsShown(), "open now")
		truthy(row("diary").mark:IsShown())
		row("personal:history"):Click()
		truthy(row("personal:history").mark:IsShown())
		row("personal:history"):Click()
		clicks({ "diary", "overtime" })
		falsy(row("diary").mark:IsShown())
		truthy(A().Config:Get("account.seenPages").diary)
		row("personal:history"):Click()
		falsy(row("personal:history").mark and row("personal:history").mark:IsShown(), "nothing new in it")
	end)

	it("a click on the open page: a failed view is built again, a page's own start runs, pill and view stay", function()
		local fail, starts = true, 0
		Shell():RegisterView("mentors", { label = "Mentors", order = 3, build = function() if fail then error("broken") end end })
		Mock.Slash("/accord mentors")
		Mock.ClearErrors()
		notNil(Shell().views.mentors.failed)
		fail = false
		row("mentors"):Click()
		isNil(Shell().views.mentors.failed)
		eq(menu().active, "mentors")
		Shell().views.professions.onTabClick = function() starts = starts + 1 end
		Shell():OpenView("professions")
		row("professions"):Click()
		eq(starts, 1)
		Shell():OpenView("bank")
		A().BankView:SetMode("log")
		row("bank"):Click()
		eq(A().BankView.mode, "log")
		eq(menu().active, "bank/log")
	end)

	it("a theme change and a colour-vision mode repaint it with the rest", function()
		Mock.Slash("/accord roster")
		for _, id in ipairs(A().Theme.ORDER) do
			A().Theme.Apply(id)
			eq((row("roster").label:GetTextColor()), (A().Theme.Color("accent-text", id)), id)
			eq((row("mentors").label:GetTextColor()), (A().Theme.Color("text-2", id)), id)
			eq((content().bar.page:GetTextColor()), (A().Theme.Color("text-2", id)), id)
		end
		truthy(A().SettingsModel.SetLook("vision", "rg"))
		eq(menu().active, "roster")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the forms of the menu (SPEC-04 §10.2, ui-style §9.11.1)", function()
	before_boot(guild(3))

	local function words() return not menu().narrow end
	local function room() local _, _, _, x = content().page:GetPoint(1) return x end

	it("open from 1100 points, icons under; with the names in the rail 16 more", function()
		Mock.Slash("/accord characters")
		panel(1100)
		truthy(words()); eq(room(), 220)
		panel(1099)
		falsy(words()); eq(room(), 76); eq(menu():GetWidth(), 64)
		truthy(content().bar.menu:IsShown())
		deepEq(rows(), keys("personal"), "no headings: every page")
		panel(1100)
		truthy(words()); eq(room(), 220)
		truthy(A().SettingsModel.SetLook("railLabels", true))
		falsy(words())
		panel(1036 + A().Shell.RAIL_WIDE)
		truthy(words())
		deepEq(A().Config:Get("account.settings.menuIcons"), {}, "a narrow panel writes nothing")
	end)

	it("the button closes it to icons and opens it, for that destination only, and the choice is remembered", function()
		Mock.Slash("/accord roster")
		local button = content().bar.menu
		Mock.RunScript(button, "OnEnter")
		eq(A().Widgets.Tooltip.Lines()[1], "Close the menu")
		Mock.RunScript(button, "OnLeave")
		button:Click()
		falsy(words()); eq(room(), 76)
		eq((content().bar.page:GetTextColor()), (A().Theme.Color("accent-text")), "as icons the row says where one is")
		Mock.RunScript(button, "OnEnter")
		eq(A().Widgets.Tooltip.Lines()[1], "Open the menu")
		Mock.RunScript(button, "OnLeave")
		deepEq(A().Config:Get("account.settings.menuIcons"), { guild = true })
		Shell():SelectDest("personal")
		truthy(words()); eq(room(), 220)
		Mock.Reload()
		Mock.Slash("/accord roster")
		falsy(words())
		content().bar.menu:Click()
		truthy(words())
		deepEq(A().Config:Get("account.settings.menuIcons"), {})
	end)

	it("as icons the row says the whole way, and leaves out the category when it has no room", function()
		Mock.Slash("/accord progress")
		content().bar.menu:Click()
		local bar = content().bar
		eq(bar.way:GetText(), "Characters ·")
		truthy(bar.way:IsShown())
		eq(bar.page:GetText(), "Progress · " .. row("progress/reps").text)
		bar:SetWidth(Shell().TabReserve(content()) + 200)
		Shell():PanelResized()
		falsy(bar.way:IsShown())
		truthy(bar.page:IsShown())
	end)

	it("in the guild window it is icons, and the button opens it over the page", function()
		T.boot(function(M)
			guild(3)(M)
			AzerothAccordDB = { schemaVersion = 6, settings = { guildPanel = true } }
		end)
		Mock.communities.Open()
		A().GuildTab.tab:Click()
		Shell():Select("roster")
		falsy(words()); eq(room(), 76)
		content().bar.menu:Click()
		truthy(words())
		eq(room(), 76, "the page keeps its place")
		content().bar.popOut:Click()
		truthy(Win():IsShown())
		isNil(content().menuOver, "the panel moved: it is closed")
		truthy(words(), "and the window has the room for it")
		eq(room(), 220)
	end)

	it("over the page: every way of closing it", function()
		Mock.Slash("/accord roster")
		panel(900)
		local button, catcher = content().bar.menu, content().menuCatcher
		local function over() return content().menuOver == true and catcher:IsVisible() and words() end
		local function reopen(note)
			if not over() then button:Click() end
			truthy(over(), note)
		end
		reopen("the button")
		truthy(catcher:GetFrameLevel() > content().body:GetFrameLevel() + 20, "over the side panels of the page")
		truthy(menu():GetFrameLevel() > catcher:GetFrameLevel())
		truthy(button:GetFrameLevel() > catcher:GetFrameLevel(), "its button answers")
		button:Click()
		falsy(over(), "the button again")
		falsy(words()); falsy(catcher:IsShown())
		-- Esc: the menu, not the window
		reopen()
		Mock.Advance(0.1)
		local names = table.concat(UISpecialFrames, ",")
		contains(names, Shell().MENU_NAME)
		falsy(names:find(Win().NAME, 1, true), "the window is out of the list while the menu is open")
		catcher:Hide()   -- what the game does with a frame of UISpecialFrames
		falsy(over(), "Esc")
		truthy(Win():IsShown())
		Mock.Advance(0.1)
		contains(table.concat(UISpecialFrames, ","), Win().NAME, "and back when it is closed")
		-- a click beside it
		reopen()
		catcher:Click()
		falsy(over(), "a click beside it")
		eq(Shell().selected, "roster", "which did not reach the page")
		-- a page chosen in it, also the open one
		reopen()
		row("mentors"):Click()
		falsy(over(), "a page chosen"); eq(Shell().selected, "mentors")
		reopen()
		row("mentors"):Click()
		falsy(over(), "the open page")
		-- a page with views keeps it until a view is chosen
		reopen()
		row("reputation"):Click()
		truthy(over(), "Reputation has views")
		row("reputation/social"):Click()
		falsy(over(), "a view chosen"); eq(A().ReputationView.mode, "social")
		-- a heading does not close it
		Shell():SelectDest("personal")
		reopen()
		row("personal:players"):Click()
		truthy(over(), "a heading keeps it")
		-- another destination, a way in, the global search, a wide panel, the window closed
		content().rail.items.guild:Click()
		falsy(over(), "another destination")
		reopen()
		Shell():OpenView("roster")
		falsy(over(), "a link to a page")
		reopen()
		A().GlobalSearchView:Open()
		falsy(over(), "the global search")
		A().GlobalSearchView:Close()
		reopen()
		panel(1300)
		isNil(content().menuOver, "a wide panel"); truthy(words()); falsy(catcher:IsShown())
		panel(900)
		reopen()
		Win():Close()
		isNil(content().menuOver, "the window closed")
		Win():Open()
		falsy(over()); falsy(words())
		eq(#Mock.errors, 0)
	end)

	-- left, top, right, bottom of a frame, from the anchors the shell gave it (y grows downwards)
	local function box(f, w, h)
		if f == content() then return { 0, 0, w, h } end
		local e = {}
		for i = 1, f:GetNumPoints() do
			local point, rel, at, x, y = f:GetPoint(i)
			local b = box(rel, w, h)
			local bx = at:find("LEFT") and b[1] or at:find("RIGHT") and b[3] or (b[1] + b[3]) / 2
			local by = at:find("TOP") and b[2] or at:find("BOTTOM") and b[4] or (b[2] + b[4]) / 2
			if point:find("LEFT") then e[1] = bx + x elseif point:find("RIGHT") then e[3] = bx + x end
			if point:find("TOP") then e[2] = by - y elseif point:find("BOTTOM") then e[4] = by - y end
		end
		e[3] = e[3] or e[1] + f:GetWidth()
		e[1] = e[1] or e[3] - f:GetWidth()
		e[4] = e[4] or e[2] + f:GetHeight()
		e[2] = e[2] or e[4] - f:GetHeight()
		return e
	end

	it("nothing lies over anything else, from the smallest window to the widest; a page has 624 points or more", function()
		Mock.Slash("/accord roster")
		for _, w in ipairs({ 796, 960, 1099, 1100, 1380, 1600 }) do
			panel(w)
			local h = 408
			local m, b, bar = box(menu(), w, h), box(content().page, w, h), box(content().bar, w, h)
			truthy(m[1] >= A().Shell.RAIL_NARROW, w .. ": beside the rail")
			eq(b[1] - m[3], 12, w .. ": the page beside the menu")
			truthy(m[2] >= bar[4] and b[2] >= bar[4], w .. ": under the row")
			eq(m[4], b[4], w .. ": the same foot"); eq(m[2], b[2], w .. ": the same top")
			truthy(b[3] <= w, w .. ": inside the panel")
			eq(b[3] - b[1], w - (w >= 1100 and 316 or 172), w .. ": the width of ui-style §9.11.1")
			truthy(b[3] - b[1] >= 624, w .. ": never narrower than it can be with the tabs")
		end
		setting("top")
		panel(720)
		local b = box(content().page, 720, 408)
		eq(b[3] - b[1], 624)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the views inside a page (SPEC-10 Q300)", function()
	before_boot(guild(1))

	local WITH = {
		bank = { view = "BankView", menu = "menu", sections = { "tabs", "requests", "inbox", "log", "donations", "money" } },
		reputation = { view = "ReputationView", menu = "menu", sections = { "likes", "social", "groups", "new" } },
		progress = { view = "ProgressView", menu = "modes", sections = { "reps", "currencies", "quests", "raids" } },
		overtime = { view = "OverTimeView", menu = "modes", sections = { "gold", "played" } },
		partners = { view = "PartnersView", menu = "modes", sections = { "guildmates", "graph", "stats" } },
		todo = { view = "TodoView", menu = "modes", sections = { "tasks", "reminders" } },
		market = { view = "MarketView", menu = "bar", sections = { "wishlist", "demand", "board" } },
	}

	it("at the side they are rows under their page and the page has no menu of its own; at the top it is the other way", function()
		for key, w in pairs(WITH) do
			setting("side")
			Mock.Slash("/accord " .. key)
			local view = A()[w.view]
			local f = view.frame
			falsy(f[w.menu]:IsShown(), key .. ": one menu, not two")
			local under = {}
			for _, id in ipairs(rows()) do
				local section = id:match("^" .. key .. "/(.+)$")
				if section then
					under[#under + 1] = section
					truthy(row(id).compact, id)
					notNil(A().Assets.IconCoords(row(id).iconName), id .. " has an icon")
				end
			end
			deepEq(under, w.sections, key)
			for _, section in ipairs(w.sections) do
				row(key .. "/" .. section):Click()
				eq(view.mode, section, key)
				eq(menu().active, key .. "/" .. section)
				falsy(row(key).pill:IsShown(), "the pill is on the view")
				eq((row(key).label:GetTextColor()), (A().Theme.Color("accent-text")), key)
			end
			if f.card then
				local _, rel = f.card:GetPoint(1)
				eq(rel, f, key .. ": the card fills the page")
			end
			-- the setting changes while the page is open: the same page and the same view, with its own menu
			setting("top")
			eq(Shell().selected, key)
			eq(view.frame, f, "not built again")
			eq(view.mode, w.sections[#w.sections], key)
			truthy(f[w.menu]:IsShown(), key .. ": its own menu at the top")
			eq(f[w.menu].active, w.sections[#w.sections], key)
			deepEq(f[w.menu].ids, w.sections, key)
			falsy(menu():IsShown())
			eq(content().tabs:Active(), key)
			if f.card then
				local _, rel = f.card:GetPoint(1)
				eq(rel, f[w.menu], key)
			end
		end
		eq(#Mock.errors, 0)
	end)

	it("show only under the open page, as icons too", function()
		Mock.Slash("/accord goals")
		deepEq(rows(), { "bank", "market", "goals" })
		row("market"):Click()
		deepEq(rows(), { "bank", "market", "market/wishlist", "market/demand", "market/board", "goals" })
		panel(900)
		deepEq(rows(), { "bank", "market", "market/wishlist", "market/demand", "market/board", "goals" })
		eq(content().bar.page:GetText(), "Market · Wishlist")
	end)

	it("a page that opens on a view moves the pill to it, however it is opened", function()
		Mock.Slash("/accord roster")
		truthy(A().MarketView:Open("board"))
		eq(menu().active, "market/board")
		truthy(A().ProgressView:Open("quests"))
		eq(menu().active, "progress/quests")
		truthy(A().TodoView:Open("reminders"))
		eq(menu().active, "todo/reminders")
		Shell():OpenView("bank")
		A().BankView:SetMode("items")
		eq(menu().active, "bank/requests", "an old name of a view")
		Shell():OnSearch("")
		A().BankView:SetMode("tabs")
		Mock.TypeInto(content().bar.search, "potion")
		eq(menu().active, "bank/requests", "a search typed in the Tabs goes to the list")
		Shell():SelectDest("personal")
		eq(menu().active, "todo/reminders", "the page and the view seen last")
	end)

	it("a page is built once and drawn no more than with the tabs", function()
		local drawn = {}
		for _, where in ipairs({ "top", "side" }) do
			T.boot(function(M) M.pageMenu = where end)
			drawn[where] = {}
			for key, w in pairs(WITH) do
				Mock.Slash("/accord " .. key)
				local view = A()[w.view]
				local frame = view.frame
				local first = view.drawn
				view:SetMode(w.sections[2])
				Shell():SelectDest("settings")
				Shell():OpenView(key)
				eq(view.frame, frame)
				drawn[where][key] = first .. "," .. view.drawn
			end
			for key, w in pairs(WITH) do drawn[where][key] = drawn[where][key] .. "," .. A()[w.view].drawn end
		end
		deepEq(drawn.side, drawn.top)
	end)

	it("the content is called narrow for the width it has, not for the menu that is gone", function()
		Mock.Slash("/accord reputation")
		local f = A().ReputationView.frame
		f:SetWidth(624)
		A().ReputationView:Layout()
		falsy(f.narrow, "624 for the card: more than the 500 that it has beside its own menu at 700")
		f:SetWidth(480)
		A().ReputationView:Layout()
		truthy(f.narrow)
		setting("top")
		f:SetWidth(624)
		A().ReputationView:Layout()
		truthy(f.narrow, "with its own menu")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the setting: at the side or at the top (Q304)", function()
	before_boot(guild(3))

	it("is at the side before anybody chooses, also for who updates; Restore defaults puts it back", function()
		eq(A().SettingsModel.GetLook("pageMenu"), "side")
		T.boot(function(M)
			guild(3)(M)
			AzerothAccordDB = { schemaVersion = 6, settings = { theme = "aurora" } }
		end)
		eq(A().SettingsModel.GetLook("pageMenu"), "side")
		setting("top")
		falsy(A().SettingsModel.SetLook("pageMenu", "left"))
		Mock.Reload()
		eq(A().SettingsModel.GetLook("pageMenu"), "top")
		truthy(A().SettingsModel.RestoreGroup("look"))
		eq(A().SettingsModel.GetLook("pageMenu"), "side")
	end)

	it("a damaged value is the side, and a damaged set of categories is empty", function()
		T.boot(function(M)
			guild(3)(M)
			AzerothAccordDB = { schemaVersion = 6, settings = { pageMenu = "left", menuClosed = { x = 3 }, menuIcons = 1 } }
		end)
		eq(A().Config:Get("account.settings.pageMenu"), "side")
		deepEq(A().Config:Get("account.settings.menuClosed"), {})
		deepEq(A().Config:Get("account.settings.menuIcons"), {})
	end)

	it("the card of the Settings has the choice; it shows at once and the open page stays", function()
		Mock.Slash("/accord settings")
		local f = A().SettingsView.frame
		eq(f.pageMenu.seg:Active(), "side")
		eq(f.pageMenu.label:GetText(), "Pages of a section")
		f.discordEdit:SetText("typed, not saved")
		f.discordEdit:SetFocus()
		local frame = Shell().views.settings.frame
		f.pageMenu.seg.buttons.top:Click()
		eq(f.pageMenu.seg:Active(), "top")
		notNil(content().tabs); truthy(content().tabs:IsVisible())
		falsy(menu():IsShown()); falsy(content().bar.menu:IsShown()); falsy(content().bar.page:IsShown())
		eq(content().tabs:Active(), "settings:settings")
		local _, _, _, x = content().page:GetPoint(1)
		eq(x, 0, "the page has the whole width")
		eq(Shell().views.settings.frame, frame)
		eq(f.discordEdit:GetText(), "typed, not saved")
		setting("side")
		truthy(menu():IsVisible()); isNil(content().tabs)
		eq(menu().active, "settings:settings")
		eq(f.discordEdit:GetText(), "typed, not saved")
	end)

	it("what is typed in a page with views stays, and the text of its search", function()
		Mock.Slash("/accord todo")
		truthy(A().TodoView:OpenForm({}))
		local f = A().TodoView.frame
		Mock.TypeInto(f.text.edit or f.text, "Buy arrows")
		for _, where in ipairs({ "top", "side" }) do
			setting(where)
			eq(Shell().selected, "todo")
			truthy(f.formFrame:IsShown(), where)
			eq(f.text:GetText(), "Buy arrows", where)
		end
		Shell():OpenView("bank")
		Mock.TypeInto(content().bar.search, "potion")
		setting("top")
		eq(content().bar.searchField:GetText(), "potion")
		eq(A().BankView.search, "potion")
	end)

	it("the window: 1600 by default and 796 at least at the side, 1380 and 720 at the top; a chosen size stays", function()
		Mock.SetScreen(1920, 1080, 1)
		Mock.Slash("/accord")
		local f = Win().frame
		eq(f:GetWidth(), 1600)
		deepEq(f._bounds, { 796, 460, 1600, 1000 })
		setting("top")
		eq(f:GetWidth(), 1380, "a window never resized takes the default of the choice")
		deepEq(f._bounds, { 720, 460, 1600, 1000 })
		eq(f:GetLeft(), 270, "around its centre")
		A().Config:Set("char.ui.windowSize", { w = 740, h = 500, v = Win().SIZE_VERSION })
		Mock.Reload()
		Mock.Slash("/accord")
		f = Win().frame
		eq(f:GetWidth(), 740)
		setting("side")
		eq(f:GetWidth(), 796, "under the new least width")
		eq(A().Config:Get("char.ui.windowSize").w, 796)
		f:SetSize(1000, 600)
		A().Config:Set("char.ui.windowSize", { w = 1000, h = 600, v = Win().SIZE_VERSION })
		setting("top") setting("side")
		eq(f:GetWidth(), 1000, "the player's own size")
	end)

	it("a window that was never opened asks for nothing", function()
		setting("top")
		isNil(content())
		setting("side")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
for _, where in ipairs({ "side", "top" }) do describe("every way in (SPEC-04 §10.4), at the " .. where, function()
	before_boot(function(M) guild(1)(M) M.pageMenu = where end)

	local function onScreen(key, note)
		local id, page = Shell().SplitKey(key)
		eq(Shell().selected, id, note or key)
		if page then eq(Shell():KeyOf(id), key, note) end
		truthy(Shell().views[id].frame:IsVisible(), note or key)
		if where == "top" then eq(content().tabs:Active(), key, note)
		else eq(menu().active:match("^[^/]+"), key, note) end
	end

	it("/accord <page>, by its id and by the older words; Shell:OpenView; the global search", function()
		for _, d in ipairs(Shell():DestList()) do
			for _, p in ipairs(Shell():PageList(d.id)) do
				truthy(Shell():IsPageKey(p.key), p.key)
				Shell():OpenView(p.key)
				onScreen(p.key)
				eq(content().dest, d.id)
				truthy(A().Config:Get("account.seenPages")[p.key], p.key .. " is opened now")
			end
		end
		Mock.Slash("/accord talents") onScreen("talents")
		Mock.Slash("/accord officers:queue") onScreen("officers:queue")
		Mock.Slash("/accord reputation") onScreen("reputation")
		Shell():OpenView("builds") onScreen("talents", "an alias")
		eq(#Mock.errors, 0)
	end)

	it("the name of a category finds its pages in the global search", function()
		local result = A().GlobalSearch:Search("recruitment")
		local found = {}
		for _, g in ipairs(result.groups) do
			if g.kind == "pages" then for _, r in ipairs(g.rows) do found[#found + 1] = r.key end end
		end
		for _, key in ipairs({ "officers:applications", "officers:trials", "officers:profile" }) do contains(found, key) end
	end)

	it("the rail opens the page seen last; the last page comes back at login, an old id too", function()
		Mock.Slash("/accord mentors")
		content().rail.items.settings:Click()
		content().rail.items.guild:Click()
		onScreen("mentors")
		Mock.Reload()
		Mock.Slash("/accord")
		onScreen("mentors")
		local saved = AzerothAccordDB
		T.boot(function() AzerothAccordDB = saved AzerothAccordCharDB = { schemaVersion = 1, ui = { lastView = "season" } } end)
		Mock.Slash("/accord")
		onScreen("season")
	end)

	it("a view that changes its own page takes the menu or the tabs with it", function()
		Mock.Slash("/accord officers:queue")
		A().OfficersView:OpenPage("timeline")
		onScreen("officers:timeline")
		eq(AzerothAccordCharDB.ui.lastView, "officers:timeline")
	end)

	it("a page that a change of role takes away gives its place to the first one", function()
		Mock.Slash("/accord officers:queue")
		Mock.guild.Set{ name = "Accord", myRank = 5 }
		A().Role:Refresh()
		falsy(Shell().selected == "officers")
		truthy(Shell().views[Shell().selected].frame:IsVisible())
		eq(#Mock.errors, 0)
	end)
end) end

---------------------------------------------------------------------------------------------------------------------
describe("the menu in the nine languages", function()
	it("draws every destination with its own words, and no text comes from another language", function()
		for _, lang in ipairs({ "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN" }) do
			T.boot(function(M) M.player.locale = lang guild(0)(M) end)
			Mock.Slash("/accord")
			for _, d in ipairs(Shell():DestList()) do
				Shell():SelectDest(d.id)
				for i, id in ipairs(menu().ids) do
					local b = menu().buttons[i]
					truthy((b.label:GetText() or "") ~= "", lang .. " " .. id)
				end
			end
			eq(#Mock.errors, 0, lang)
		end
	end)
end)
