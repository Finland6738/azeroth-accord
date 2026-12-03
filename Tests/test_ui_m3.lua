-- The views under Material 3 (M12.8, docs/specs/ui-style.md §9): every view, page and dialog of the invented guild of
-- demo mode, with every feature switch on, shows at most one filled button, and its buttons, filter chips and text
-- fields have the heights of §9.5 and §9.6.
local function A() return AzerothAccord end

-- Every shown frame under `frame`, itself included.
local function walk(frame, visit)
	if not frame:IsShown() then return end
	visit(frame)
	for _, child in ipairs({ frame:GetChildren() }) do walk(child, visit) end
end

-- Checks what shows under `frame` and adds what was seen to `seen`.
local function check(frame, where, seen)
	local W = A().Widgets
	local filled = {}
	walk(frame, function(f)
		if f.kind and W.BUTTON_KINDS[f.kind] and f.label then
			seen.buttons = seen.buttons + 1
			local h = f:GetHeight()
			truthy(h == W.HEIGHT.button or h == W.HEIGHT.dense or h == W.HEIGHT.small,
				where .. ": button " .. tostring(f:GetLabel()) .. " is " .. h .. " high")
			if f.kind == "filled" then filled[#filled + 1] = tostring(f:GetLabel()) end
		elseif f.IsSelected and f.check and f.ring then
			seen.chips = seen.chips + 1
			eq(f:GetHeight(), 32, where .. ": chip " .. tostring(f.label:GetText()))
		elseif f.edit and f.focusRing and f.placeholder then
			seen.fields = seen.fields + 1
			local h = f:GetHeight()
			truthy(h == W.HEIGHT.button or h == W.HEIGHT.dense, where .. ": a field is " .. h .. " high")
		end
	end)
	truthy(#filled <= 1, where .. ": more than one filled button: " .. table.concat(filled, ", "))
end

local function newSeen() return { buttons = 0, chips = 0, fields = 0 } end

describe("every view follows ui-style §9", function()
	before_boot(function(M)
		M.features = { season = true, raid = true, actions = true, groups = true, census = true, recruit = true, econ = true,
			bulletin = true, community = true,
			quests = true, professions = true,
			buildkit = false }   -- the M15 builds page of Community; the Builds destination has its own test below
	end)

	local function demo()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
	end

	local function open(id)
		truthy(A().Shell:OpenView(id), id .. " opens")
		Mock.Advance(2)
		return A().Shell.views[id].frame
	end

	it("each view: one filled button at most, the control heights", function()
		demo()
		local seen = newSeen()
		for _, view in ipairs(A().Shell:ViewList()) do check(open(view.id), view.id, seen) end
		truthy(seen.buttons > 20 and seen.chips > 5 and seen.fields > 5, "the views were walked")
		eq(#Mock.errors, 0)
	end)

	it("each page and mode of the views that have several", function()
		demo()
		local seen = newSeen()
		local function pages(id, list, show)
			local frame = open(id)
			for _, page in ipairs(list()) do
				show(page)
				Mock.Advance(2)
				check(frame, id .. "/" .. page, seen)
			end
		end
		local function ids(defs)
			return function()
				local out = {}
				for key, def in pairs(defs) do out[#out + 1] = type(def) == "table" and def.id or key end
				table.sort(out)
				return out
			end
		end
		pages("events", function() return { "events", "rallies" } end, function(p) A().EventsView:ShowPage(p) end)
		pages("groups", function() return { "list", "form", "mine" } end, function(p) A().GroupsView:ShowPage(p) end)
		pages("actions", ids(A().ActionsView.pages), function(p) A().ActionsView:ShowPage(p) end)
		pages("officers", ids(A().OfficersView.pages), function(p) A().OfficersView:ShowPage(p) end)
		pages("bank", ids(A().BankView.modes), function(p) A().BankView:SetMode(p) end)
		-- the request panel beside the items: Send is its one filled button
		A().BankRequestForm:Open()
		check(open("bank"), "bank/request panel", seen)
		A().BankRequestForm:Close()
		pages("market", ids(A().MarketView.modes), function(p) A().MarketView:SetMode(p) end)
		-- every order selected in turn: the buttons of the bar under the table
		for _, row in ipairs(A().Orders:List()) do
			A().OrdersView:Select(row.id)
			check(open("market"), "market/orders " .. row.id, seen)
		end
		-- and every post of the board (M13.5)
		A().MarketView:SetMode("board")
		for _, row in ipairs(A().Board:List()) do
			A().BoardView:Select(row.id)
			check(open("market"), "market/board " .. row.id, seen)
		end
		pages("bingo", function() return { "card", "bounties" } end, function(p) A().BingoView:SetTab(p) end)
		-- the quiz results, one selected (its ranking under the table); the Secret Santa drawn in the demo
		for _, row in ipairs(A().Quiz:Results()) do
			A().QuizView:Select(row.id)
			check(open("quiz"), "quiz/result " .. row.id, seen)
		end
		check(open("santa"), "santa", seen)
		-- the quests, one opened under its row (#383, the default mode), then one chosen in table mode: the holders panel
		-- beside the table (M16.5)
		local quest = A().Quests:Rows()[1]
		open("quests")
		truthy(A().QuestsView:Expand(quest.id))
		check(open("quests"), "quests/detail", seen)
		A().QuestsView:SetMode("table")
		A().QuestsView:Choose(quest.id)
		truthy(A().QuestHolders:IsShown())
		check(open("quests"), "quests/holders", seen)
		-- the guild builds: the list, and every build of the class on screen in its sheet (M15.7)
		check(open("builds"), "builds", seen)
		for _, row in ipairs(A().BuildsView.rows) do
			A().BuildsView:Select(row.id)
			check(open("builds"), "builds/" .. row.id, seen)
		end
		-- every bounty selected in turn: the buttons of the bar under the table
		for _, row in ipairs(A().Bingo:Bounties()) do
			A().BingoView:Select(row.id)
			check(open("bingo"), "bingo/bounty " .. row.id, seen)
		end
		pages("professions", function() return { "catalogue", "craft", "shopping" } end, function(p) A().RecipeView:SetMode(p) end)
		pages("reputation", ids(A().ReputationView.modes), function(p) A().ReputationView:SetMode(p) end)
		-- the levelling page: a crafting profession and the parts of the skills without a route (M17.6)
		pages("levelling", function() return { 165, 186, 393, 356, 633 } end, function(p) A().LevellingView:SetLine(p) end)
		pages("settings", ids(A().SettingsView.pages), function(p) A().SettingsView:ShowPage(p) end)
		truthy(seen.buttons > 10 and seen.chips > 10, "the pages were walked")
		eq(#Mock.errors, 0)
	end)

	it("each dialog", function()
		demo()
		open("officers")
		local seen = newSeen()
		local me = A().Compat.Player.GUID()
		local dialogs = {
			absence = function() return A().OfficersView:OpenAbsence(me, "Someone") end,
			tiers = function() A().OfficersView:OpenTiers() return A().OfficersView.tiersDialog end,
			review = function() A().OfficersView:OpenReview() return A().OfficersView.reviewDialog end,
			copy = function() return A().CopyBox:Open("QZ", "QZ") end,
			diagnostics = function() A().DiagnosticsBox:Open("QZ") return A().DiagnosticsBox.frame end,
			recruit = function() A().RecruitView:Open() return A().RecruitView.frame end,
			trial = function() return A().TrialsView:OpenStart() end,
			order = function() return A().OrdersView:OpenNew(nil, 2330) end,
			post = function() return A().BoardView:OpenNew() end,
			shopGuild = function() local d = A().ShoppingView:BuildGuildDialog() d:Open() return d end,
			shopBank = function() A().ShoppingView:BankList() return A().ShoppingView.bankDialog end,
			shopClear = function() return A().ShoppingView:ConfirmClear() end,
			levelOther = function() A().LevellingView:Open() Mock.Advance(2) return A().LevellingView:ShowOther() end,
			-- the profession tracker beside the game's window (M17.5): its Create is the one filled button
			tracker = function() A().ProfTracker:Show(165) return A().ProfTracker.frame end,
			announce = function() return A().NewsView:OpenNew() end,
			bounty = function() return A().BingoView:OpenNew() end,
			quizDecks = function() return A().QuizView:OpenDecks() end,
			buildCode = function() return A().BuildsView:OpenCode() end,
			bankReject = function() return A().BankRequestForm:AskReason({ id = "x", name = "Bob", what = "Linen Cloth x1" }) end,
			buildNew = function() return A().BuildsView:OpenNew() end,
			santaEdit = function() return A().SantaView:OpenEdit() or A().SantaView:OpenNew() end,
			bountyClaims = function() return A().BingoView:OpenClaims(A().Bingo:Bounties()[1].id) end,
			bingoCard = function()
				A().Bingo.CanChoose = function() return true end   -- offered until Wednesday only
				A().BingoView:OpenCard()
				return A().BingoView.cardDialog
			end,
			announceRemove = function()
				local list = A().News:List()
				return A().NewsView:OpenRemove(list[#list].id)
			end,
		}
		for name, show in pairs(dialogs) do
			local d = show()
			notNil(d, name)
			Mock.Advance(1)
			check(d, name, seen)
			d:Hide()
		end
		truthy(seen.buttons >= 10, "the dialogs were walked")
		eq(#Mock.errors, 0)
	end)
end)

describe("the Builds destination follows ui-style §9 (M18.8, SPEC-24 §13)", function()
	before_boot(function(M)
		M.features = { actions = true, community = true, buildkit = true }
	end)

	it("each of its five pages, in the three themes", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		local seen = newSeen()
		for _, theme in ipairs({ "nebula", "aurora", "accord" }) do
			A().Theme.Apply(theme)
			for _, page in ipairs(A().BuildsShell.PAGES) do
				truthy(A().Shell:OpenView(page.id), page.id .. " opens")
				Mock.Advance(2)
				isNil(A().Shell.views[page.id].failed, page.id)
				check(A().Shell.views[page.id].frame, theme .. "/" .. page.id, seen)
			end
			-- the talent trees of each demo build of the player's class
			A().Shell:OpenView("talents")
			Mock.Advance(2)
			local f = A().Shell.views.talents.frame
			for _, rec in ipairs(A().TalentsView.list or {}) do
				A().TalentsView:Choose(rec.id)
				check(f, theme .. "/talents " .. rec.id, seen)
			end
			-- the officers' editor of the trees (M18.9), New and Edit with Questing's level
			local ed = A().TalentEditor:OpenNew()
			if ed then
				Mock.Advance(1)
				check(ed, theme .. "/editor new", seen)
				A().TalentEditor:SetContext("level")
				check(ed, theme .. "/editor questing", seen)
				ed:Hide()
				local rec = (A().TalentsView.list or {})[1]
				local edit = rec and A().TalentEditor:OpenEdit(rec.id)
				if edit then
					check(edit, theme .. "/editor edit", seen)
					edit:Hide()
				end
			end
			-- the officers' editor of a gear set (M18.10)
			local gear = A().GearEditor:Open()
			if gear then
				Mock.Advance(1)
				check(gear, theme .. "/gear editor", seen)
				gear:Hide()
			end
			-- the officers' editor of a stat priority (M18.11), with a few rows
			local stats = A().StatsEditor:Open()
			if stats then
				A().StatsEditor:Add("STR")
				A().StatsEditor:Add("HIT")
				Mock.Advance(1)
				check(stats, theme .. "/stats editor", seen)
				stats:Hide()
			end
			-- the officers' editor of a guide (M18.12), writing and in Preview
			local guide = A().GuideEditor:Open()
			if guide then
				A().GuideEditor:SetTitle("Opening")
				A().GuideEditor:SetBody("# Opening\n- first\n1. second")
				Mock.Advance(1)
				check(guide, theme .. "/guide editor", seen)
				A().GuideEditor:TogglePreview()
				check(guide, theme .. "/guide editor preview", seen)
				guide:Hide()
			end
		end
		truthy(seen.buttons > 5 and seen.chips > 10, "the pages were walked")
		eq(#Mock.errors, 0)
	end)
end)
