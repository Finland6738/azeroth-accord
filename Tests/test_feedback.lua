-- The feedback button and its window (owner, 2026-11-30): UI/Feedback.lua, the bug button of the standalone window's title
-- bar and of the panel's row of tabs in the guild window, in English and in Italian.
local function A() return AzerothAccord end
local function F() return A().Feedback end
local function Shell() return A().Shell end
local function Win() return A().Window end
local function guild() Mock.guild.Set{ name = "Accord", myRank = 3 } end

local ISSUES = "https://github.com/Finland6738/azeroth-accord/issues"
local COMMENTS = "https://www.curseforge.com/wow/addons/azeroth-accord/comments"

-- The shown texts of the window, in the order of the card.
local function texts(f)
	local out = { f.title:GetText() }
	for _, key in ipairs({ "why", "thanks", "githubLabel", "curseforgeLabel", "hint", "debug" }) do out[#out + 1] = f[key]:GetText() end
	return out
end

local function openFromTitleBar()
	Win():Open()
	local b = Win().frame.titleBar.feedback
	Mock.RunScript(b, "OnClick")
	return b, F().frame
end

describe("the feedback button", function()
	before_boot(guild)

	it("is in the title bar of the window, left of close, with the bug icon and its tooltip", function()
		local b = openFromTitleBar()
		truthy(b:IsShown())
		eq(b:GetWidth(), 32, "a dense icon button")
		local l, r, t, bottom = A().Assets.IconCoords("bug_report")
		notNil(l, "the atlas has the bug")
		deepEq(b.icon._texCoord, { l, r, t, bottom })
		local _, anchor = b:GetPoint(1)
		eq(anchor, Win().frame.titleBar.close)
		local _, popAnchor = Win().frame.titleBar.popIn:GetPoint(1)
		eq(popAnchor, b, "pop in stands left of it")
		falsy(Shell().content.bar.feedback:IsShown(), "only one in the window")
		Mock.RunScript(b, "OnEnter")
		contains(table.concat(A().Widgets.Tooltip.Lines(), " "), "Send feedback")
		eq(#Mock.errors, 0)
	end)

	it("opens a window with the reasons, the thanks and the two ways, GitHub first", function()
		local _, f = openFromTitleBar()
		truthy(F():IsShown())
		local t = texts(f)
		eq(t[1], "Send feedback")
		contains(t[2], "makes Accord better")
		contains(t[3], "Thank you")
		contains(t[4], "GitHub Issues: the main and faster way")
		contains(t[5], "CurseForge")
		contains(t[6], "Ctrl+C")
		contains(t[7], "/accord debug")
		eq(f.github:GetText(), ISSUES)
		eq(f.curseforge:GetText(), COMMENTS)
		local _, _, _, _, gy = f.github:GetPoint(1)
		local _, _, _, _, cy = f.curseforge:GetPoint(1)
		truthy(gy > cy, "GitHub is above CurseForge")
		truthy(f.card:GetHeight() > -cy, "the card holds everything")
		eq(f.close:GetLabel(), "Close")
		eq(#Mock.errors, 0)
	end)

	it("has addresses that select themselves and cannot be changed; the GitHub one is the Info page's", function()
		local _, f = openFromTitleBar()
		for box, url in pairs({ [f.github] = ISSUES, [f.curseforge] = COMMENTS }) do
			box.edit:SetText("typed by hand")
			Mock.RunScript(box.edit, "OnTextChanged", true)
			eq(box:GetText(), url, "put back")
			box.edit._highlighted = false
			Mock.RunScript(box.edit, "OnEditFocusGained")
			truthy(box.edit._highlighted, "selected")
		end
		eq(F().IssuesURL(), ISSUES)
	end)

	it("closes with Esc, from a box too, and with Close", function()
		local _, f = openFromTitleBar()
		local special = false
		for _, name in ipairs(UISpecialFrames) do if name == F().NAME then special = true end end
		truthy(special, "Esc closes it")
		Mock.RunScript(f.github.edit, "OnEscapePressed")
		falsy(F():IsShown())
		F():Open()
		f.close:Click()
		falsy(F():IsShown())
	end)
end)

describe("the feedback button in the guild window", function()
	before_boot(function()
		AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } }
		guild()
	end)

	it("ends the panel's row of tabs, right of Pop out, and opens the window", function()
		Mock.communities.Open()
		Mock.RunScript(A().GuildTab.tab, "OnClick")
		local bar = Shell().content.bar
		truthy(bar.feedback:IsShown())
		local _, anchor = bar.popOut:GetPoint(1)
		eq(anchor, bar.feedback)
		truthy(Shell().TabReserve(Shell().content) >= Shell().SEARCH_WIDTH.tab + bar.popOut:GetWidth() + 32 + 16)
		Mock.RunScript(bar.feedback, "OnClick")
		truthy(F():IsShown())
		eq(#Mock.errors, 0)
	end)
end)

describe("the feedback window of an Italian client", function()
	before_boot(function(M) M.player.locale = "itIT"; guild() end)

	it("speaks Italian", function()
		local b, f = openFromTitleBar()
		Mock.RunScript(b, "OnEnter")
		contains(table.concat(A().Widgets.Tooltip.Lines(), " "), "Invia un feedback")
		local t = texts(f)
		eq(t[1], "Invia un feedback")
		contains(t[2], "migliorare Accord")
		contains(t[3], "Grazie")
		contains(t[4], "il canale principale e più rapido")
		contains(t[5], "commento su CurseForge")
		contains(t[6], "premi Ctrl+C")
		contains(t[7], "/accord debug")
		eq(f.close:GetLabel(), "Chiudi")
		eq(f.github:GetText(), ISSUES)
		eq(f.curseforge:GetText(), COMMENTS)
		eq(#Mock.errors, 0)
	end)
end)
