-- The first run (issue #451, review U-01, U-02, I-01; SPEC-04 §7): the welcome line once, the officers' setup row, the
-- "what is new" notice after an update, the "new" dot of the pages never opened and the minimap button with its data
-- broker object.
local function A() return AzerothAccord end
local function F() return AzerothAccord.FirstRun end
local function U() return AzerothAccord.Updates end
local function Notify() return AzerothAccord.Notify end
local function Shell() return AzerothAccord.Shell end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local function member(M) M.guild.Set{ name = "Accord", myRank = 3 } M.world.firstRun = true end
local function officer(M) M.guild.Set{ name = "Accord", myRank = 1 } M.world.firstRun = true end

-- The version this client says it runs, from before the addon loads.
local function runs(M, version)
	local get = C_AddOns.GetAddOnMetadata
	C_AddOns.GetAddOnMetadata = function(name, field)
		if name == "AzerothAccord" and field == "Version" then return version end
		return get(name, field)
	end
end

local function said(text)
	local n = 0
	for _, line in ipairs(Mock.PlainOutput()) do if line:find(text, 1, true) then n = n + 1 end end
	return n
end

local function notes(kind)
	local out = {}
	for _, e in ipairs(Notify():Entries()) do
		if e.module == "update" and e.kind == kind then out[#out + 1] = e end
	end
	return out
end

local function setupRow()
	for _, r in ipairs(A().Actions:Refresh()) do
		if r.provider == "setup" then return r end
	end
	return nil
end

describe("the welcome line", function()
	before_boot(member)

	it("says where Accord is once, at the first login with it, and never again", function()
		Mock.Advance(F().WELCOME_WAIT + 1)
		eq(said(L()["FIRSTRUN_WELCOME"]), 1)
		eq(A().Config:Get("account.welcome"), true)
		Mock.ClearOutput()
		Mock.Reload()
		Mock.Advance(F().WELCOME_WAIT + 1)
		eq(said(L()["FIRSTRUN_WELCOME"]), 0)
	end)

	it("is still said at the next login when the player left before it came", function()
		Mock.ClearOutput()
		Mock.Reload()
		Mock.Advance(F().WELCOME_WAIT + 1)
		eq(said(L()["FIRSTRUN_WELCOME"]), 1)
	end)

	it("is not said to a player who already used Accord", function()
		T.boot(function(M) member(M) AzerothAccordDB = { schemaVersion = 6 } end)
		Mock.Advance(F().WELCOME_WAIT + 1)
		eq(said(L()["FIRSTRUN_WELCOME"]), 0)
		eq(A().Config:Get("account.welcome"), true)
	end)
end)

describe("what is new after an update", function()
	before_boot(member)

	local function settle() Mock.Advance(Notify().LOGIN_MAX + Notify().TICK + 10) end
	local function window() return A().ReleaseNewsWindow end

	it("says nothing to a new install, which has seen its own version", function()
		T.boot(function(M) member(M) runs(M, "v1.0.0") end)
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
		settle()
		falsy(window():IsShown())
	end)

	it("opens the window of the news, no notice, once, when the version is higher than the one seen", function()
		settle()
		A().Config:Set("account.seenVersion", "0.23.0")
		runs(Mock, "v1.0.0")
		truthy(U():WhatsNew())
		truthy(window():IsShown())
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
		falsy(U():WhatsNew(), "not twice")
		eq(#notes("whatsnew"), 0, "the notice of issue #451 is gone: the window says it")
	end)

	it("marks a release that has no news left to tell seen, so that nothing is asked again", function()
		settle()
		A().Config:Set("account.seenVersion", "0.31.0")
		runs(Mock, "v1.0.0")
		falsy(U():WhatsNew())
		eq(A().Config:Get("account.seenVersion"), "1.0.0")
		falsy(window():IsShown())
	end)

	it("counts a build installed from a checkout like its release", function()
		A().Config:Set("account.seenVersion", nil)
		runs(Mock, "v0.30.0+dev")
		truthy(U():WhatsNew())
		eq(A().Config:Get("account.seenVersion"), "0.30.0")
		truthy(window():IsShown())
	end)

	it("says nothing for the same, an older or an unreadable version", function()
		A().Config:Set("account.seenVersion", "1.0.0")
		for _, version in ipairs({ "v1.0.0", "v0.9.0", "@project-version@", "v1.1.0-3-gabc" }) do
			runs(Mock, version)
			falsy(U():WhatsNew(), version)
		end
		eq(#notes("whatsnew"), 0)
		falsy(window():IsShown())
	end)

	it("lists the pieces of the newest release on the Info page, and opens the window from it", function()
		truthy(Shell():OpenView("settings:info"))
		local info = A().SettingsView.frame.info
		eq(#info.news, #A().ReleaseNews.Newest().items)
		eq(info.news[1].label:GetText(), L()[A().ReleaseNews.Newest().items[1].title])
		truthy(info.newsButton)
	end)

	it("keeps the switch Tell me what is new after an update, which governs the window", function()
		truthy(Notify():Module("update").byKind.whatsnew)
		eq(Notify():Module("update").byKind.whatsnew.off, "SET_NOTICE_WHATSNEW")
	end)
end)

describe("the dot of the pages never opened", function()
	before_boot(member)

	local function dot(key)
		local b = Pages.Row(key)
		local d = b.dot or b.mark   -- of a tab, of a row of the menu
		return d ~= nil and d:IsShown()
	end

	it("marks the other pages and goes when a page is opened, also after a reload", function()
		truthy(Shell():OpenView("settings"))
		falsy(dot("settings:settings"), "the page on screen is opened")
		truthy(dot("settings:info"))
		truthy(Shell():Select("settings:info"))
		falsy(dot("settings:info"))
		falsy(dot("settings:settings"))
		truthy(F():Opened("settings:info"))
		Mock.Reload()
		truthy(Shell():OpenView("settings"))
		falsy(dot("settings:info"))
	end)

	it("does not count a page as opened while the window is closed", function()
		truthy(Shell():OpenView("settings"))
		A().Window:Close()
		Shell():Select("settings:info")
		Shell():Refresh()
		truthy(F():IsNew("settings:info"))
	end)
end)

describe("the officers' setup row", function()
	before_boot(officer)

	it("leads to the configuration pages one after the other and goes when all were opened", function()
		local row = setupRow()
		notNil(row)
		eq(row.title, L()["FIRSTRUN_SETUP_TITLE"])
		local seen = {}
		for _ = 1, 4 do
			row = setupRow()
			if not row then break end
			local step = F():SetupStep()
			seen[#seen + 1] = step.key
			truthy(A().Actions:Open(row))
			truthy(F():Opened(step.key), step.key .. " opens")
		end
		deepEq(seen, { "officers:profile", "season", "settings:community" })
		isNil(setupRow())
	end)

	it("can be closed by hand, for this guild", function()
		truthy(A().Actions:Dismiss(setupRow()))
		isNil(setupRow())
		Mock.Reload()
		isNil(setupRow())
	end)

	it("is not there for a member", function()
		T.boot(member)
		isNil(setupRow())
	end)
end)

describe("the minimap button and the data broker object", function()
	before_boot(member)

	local function object() return LibStub("LibDataBroker-1.1"):GetDataObjectByName("AzerothAccord") end
	local function icon() return LibStub("LibDBIcon-1.0") end
	local function button() return icon():GetMinimapButton("AzerothAccord") end

	it("is a launcher with the addon's logo and a button on the minimap", function()
		local o = object()
		notNil(o)
		eq(o.type, "launcher")
		eq(o.icon, A().Assets.logos.logo_64.path)
		notNil(button())
		eq(button():GetParent(), Minimap)
		truthy(button():IsShown())
		eq(#Mock.errors, 0)
	end)

	it("opens and closes Accord with a left click only", function()
		object().OnClick(button(), "RightButton")
		falsy(Shell():IsShown())
		object().OnClick(button(), "LeftButton")
		truthy(Shell():IsShown())
		object().OnClick(button(), "LeftButton")
		falsy(Shell():IsShown())
	end)

	it("shows the sync state in its tooltip", function()
		local lines = {}
		object().OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end })
		eq(lines[1], L()["ADDON_TITLE"])
		eq(lines[2], L()["COMPARTMENT_HINT"])
		eq(lines[3], Shell().StatusText())
	end)

	it("hides with the setting and stays hidden after a reload", function()
		truthy(A().SettingsModel.SetLook("minimapButton", false))
		falsy(button():IsShown())
		eq(AzerothAccordDB.settings.minimapButton, false)
		Mock.Reload()
		falsy(button() ~= nil and button():IsShown())
		truthy(A().SettingsModel.SetLook("minimapButton", true))
		truthy(button():IsShown())
	end)
end)
