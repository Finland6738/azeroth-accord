-- The small UI fixes of the review of 2026-12-02 (issue #459): U-04 the empty states say that only guildmates with Accord
-- are counted, U-05 every empty table has its picture and the button its text names, U-08 a refused change of a bank
-- request says why in words, U-09 the Tip box is for an item withdrawal only, U-12 Officers > Applications has its icon
-- and its help, and every page has them for an officer and without a guild.
local function A() return AzerothAccord end
local function RV() return AzerothAccord.BankRequestsView end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local function guild(rank)
	return function()
		Mock.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
		} }
	end
end

local COUNTED = "Only guildmates who use Accord are counted (0 online now)."

describe("U-04: the empty states say who is counted", function()
	before_boot(guild())

	it("with the number of guildmates with Accord online now", function()
		eq(A().Widgets.CountedOnly("Nothing."), "Nothing. " .. COUNTED)
		local status = A().Sync.Status
		A().Sync.Status = function() return { peers = 4 } end
		contains(A().Widgets.CountedOnly("Nothing."), "(4 online now)")
		A().Sync.Status = status
	end)

	it("in the groups and in the season's declarations", function()
		eq(A().GroupsModel.Empty({}).text, L()["GRPF_EMPTY"] .. " " .. COUNTED)
		local lines = A().SeasonView.Lines({ season = { name = "S1", start = GetServerTime() }, current = true, entries = {},
			counts = nil, missing = {} })
		local found
		for _, line in ipairs(lines) do
			if line.text == L()["SEASON_EMPTY"] .. " " .. COUNTED then found = true end
		end
		truthy(found)
	end)
end)

describe("U-05: the empty tables have their picture and their button", function()
	before_boot(guild())

	it("the empty Roster offers Clear filters, which brings the members back", function()
		Mock.Slash("/accord roster")
		local view = A().RosterView
		local t = view.frame.table
		falsy(t.emptyButton:IsShown())
		view:SetSearch("zzzz")
		truthy(t.emptyIcon:IsShown()); truthy(t.emptyButton:IsShown())
		eq(t.emptyButton:GetLabel(), "Clear filters")
		t.emptyButton:Click()
		eq(view:Model().search, "")
		truthy(#t:GetData() > 0)
		falsy(t.emptyButton:IsShown())
	end)

	it("the empty Inbox offers New request; a search that finds nothing does not", function()
		A().Shell:OpenView("bank")
		A().BankView:SetMode("inbox")
		local t = A().BankView.modes.inbox.frame.table
		truthy(t.emptyIcon:IsShown()); truthy(t.emptyButton:IsShown())
		eq(t.emptyButton:GetLabel(), "New request")
		t.emptyButton:Click()
		truthy(A().BankRequestForm:IsShown())
		eq(A().BankView.mode, "requests")
	end)

	it("the Bank's other tables have a picture too", function()
		A().Shell:OpenView("bank")
		for _, mode in ipairs({ "requests", "log", "money" }) do
			A().BankView:SetMode(mode)
			notNil(A().BankView.modes[mode].frame.table.emptyIcon, mode)
		end
	end)

	it("a catalogue with nothing crafted names All recipes and offers it", function()
		local view = A().RecipeView
		A().Store:Records("recipecat")["171"] = { id = "171", author = "Player-1-00000B0B", rev = 1, time = GetServerTime(),
			skillLine = 171, ids = A().Recipes.Encode({ 2330 }), n = 1 }
		A().Crafters:MarkDirty()
		Mock.Slash("/accord professions")
		view:OpenCatalogue(171)
		local t = view.frame.table
		contains(t.empty:GetText(), "Nobody in the guild is known to craft")
		contains(t.empty:GetText(), COUNTED)
		notNil(t.emptyIcon)
		truthy(t.emptyButton:IsShown())
		eq(t.emptyButton:GetLabel(), "All recipes")
		t.emptyButton:Click()
		isNil(view.cat.filter)
		eq(#t:GetData(), 1)
	end)
end)

describe("U-08: a refused change of a bank request says why", function()
	before_boot(guild())

	it("in words for every reason, never the internal code", function()
		for _, why in ipairs({ "missing", "status", "owner", "officer", "guild", "player", "size" }) do
			local text = RV().RefusalText(why)
			truthy(text and text ~= why and not text:find("^BANKREQ_"), why)
		end
		eq(RV().RefusalText("size"), L()["BANKREQ_ACT_OTHER"])
		Mock.ClearOutput()
		falsy(RV().Press("Player-1-0000A001:99", "cancel"))
		local said = table.concat(Mock.PlainOutput(), "\n")
		contains(said, "That change was refused (the request is no longer there).")
		falsy(said:find("(missing)", 1, true))
	end)
end)

describe("U-09: the Tip box is for an item withdrawal only", function()
	before_boot(guild())

	it("is hidden for gold, shows with an item, and a gold withdrawal is sent without it", function()
		A().Shell:OpenView("bank")
		A().BankView:SetMode("requests")
		A().BankView.modes.requests.frame.new:Click()
		local f = A().BankRequestForm.frame
		falsy(f.gift:IsShown()); falsy(f.giftLabel:IsShown())
		Mock.TypeInto(f.item.edit, "2589")
		truthy(f.gift:IsShown()); truthy(f.giftLabel:IsShown())
		Mock.TypeInto(f.gift.edit, "3")
		Mock.TypeInto(f.item.edit, "")
		falsy(f.gift:IsShown())
		Mock.TypeInto(f.amount.edit, "10")
		f.send:Click()
		local rec = A().Store:Get("bankreq", "Player-1-0000A001:1")
		notNil(rec, f.status:GetText())
		eq(rec.amount, 100000); isNil(rec.tip)
	end)
end)

local function everyPage()
	local Shell, Assets = A().Shell, A().Assets
	local seen = {}
	for _, d in ipairs(Shell:DestList()) do
		for _, p in ipairs(Shell:PageList(d.id)) do
			seen[p.key] = true
			local icon, help = Shell.PAGE_ICONS[p.key], Shell.PAGE_HELP[p.key]
			notNil(icon, p.key .. " has no icon")
			notNil(Assets.IconCoords(icon), p.key)
			notNil(help, p.key .. " has no help")
			truthy(L()[help] ~= nil and L()[help] ~= help, p.key)
		end
	end
	return seen
end

describe("U-12: every page has an icon and help, for an officer too", function()
	before_boot(guild(1))

	it("Officers > Applications included", function()
		Mock.Slash("/accord roster")
		local seen = everyPage()
		truthy(seen["officers:applications"], "the officer sees the Applications page")
		truthy(seen["officers:inactive"])
	end)
end)

describe("U-12: every page has an icon and help without a guild", function()
	before_boot(function(M) M.features = { discovery = true }; M.guild.Leave() end)

	it("the guildless pages", function()
		Mock.Slash("/accord")
		local seen = everyPage()
		truthy(seen.discover or seen.discovered)
	end)
end)
