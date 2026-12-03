-- Feedback: the bug button of Accord's chrome and the window it opens (owner, 2026-11-30). The button is in the title bar
-- of the standalone window and, in the guild window (which has none), at the end of the panel's row of tabs. The window
-- says why feedback matters, thanks who sends it and gives the two ways: GitHub Issues first, the main and faster one,
-- then the comments on CurseForge. The game cannot open a web page, so each address is a copy box (UI/CopyBox.lua).
-- Esc closes it. Lua 5.1.
--   Feedback.Button(parent)   the icon button, with its tooltip; the caller places it
--   Feedback:Open() / :Hide() / :IsShown(); fields of the frame: .why, .thanks, .githubLabel, .github, .curseforgeLabel,
--                             .curseforge (copy boxes: .edit), .hint, .debug, .close
-- Not verified in the real client: the look of the window and the copy boxes.
local ADDON_NAME, ns = ...
ns = ns or {}
local Feedback = {}
ns.Feedback, ns.modules = Feedback, ns.modules or {}
ns.modules.Feedback = Feedback
if ns.addon then ns.addon.Feedback = Feedback end

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local ipairs = ipairs

Feedback.NAME = "AzerothAccordFeedback"
Feedback.ICON = "bug_report"
Feedback.WIDTH = 480
Feedback.CURSEFORGE_URL = "https://www.curseforge.com/wow/addons/azeroth-accord/comments"

-- The address of the issues is the one of the Info page (UI/About.lua): it is written in one place.
function Feedback.IssuesURL()
	for _, link in ipairs(ns.About.LINKS) do
		if link.id == "issues" then return link.url end
	end
end

function Feedback.Button(parent)
	return Widgets.IconButton(parent, { icon = Feedback.ICON, dense = true, tooltip = L["FEEDBACK_TITLE"],
		onClick = function() Feedback:Open() end })
end

-- The language button (owner, 2026-12-02, M23.6b): the globe next to the bug, in the same two places. It opens a menu
-- with the choices of Settings -> General -> Language (SettingsModel.LanguageChoices: Automatic and the languages that
-- are complete and drawable, each in its own script) and saves the same per-account setting (SettingsModel.SetLanguage).
-- A new choice needs a reload (LANG-33): the chat says so, and the menu offers "Reload now" once one is pending.
Feedback.LANGUAGE_ICON = "language"

function Feedback.LanguageItems()
	local M = ns.SettingsModel
	local items, current = {}, M.GetLanguage()
	for _, c in ipairs(M.LanguageChoices()) do
		items[#items + 1] = { text = c.text, script = c.script, checked = c.id == current, id = c.id,
			onClick = function() Feedback.ChooseLanguage(c.id) end }
	end
	local code, pending = M.LanguageAfterReload()
	if pending then
		items[#items + 1] = { text = L["SET_LANG_AFTER"]:format(ns.Locales and ns.Locales.Name(code) or code), header = true }
		items[#items + 1] = { text = L["SET_LANG_RELOAD"], onClick = function() Feedback.Reload() end }
	end
	return items
end

function Feedback.ChooseLanguage(code)
	local M = ns.SettingsModel
	if code == M.GetLanguage() then return false end
	local ok = M.SetLanguage(code)
	if not ok then return false end
	local after, pending = M.LanguageAfterReload()
	if pending and ns.addon and ns.addon.Print then
		ns.addon:Print(L["LANGBTN_RELOAD"]:format(ns.Locales and ns.Locales.Name(after) or after))
	end
	return true
end

function Feedback.Reload()
	if InCombatLockdown and InCombatLockdown() then
		if ns.addon and ns.addon.Print then ns.addon:Print(L["SET_LANG_COMBAT"]) end
		return false
	end
	if type(ReloadUI) == "function" then ReloadUI() end
	return true
end

function Feedback.LanguageButton(parent)
	local b
	b = Widgets.IconButton(parent, { icon = Feedback.LANGUAGE_ICON, dense = true, tooltip = L["LANGBTN_TIP"],
		onClick = function() Widgets.Menu.Show(b, Feedback.LanguageItems(), 220) end })
	return b
end

local function build()
	local pad = Widgets.DIALOG.pad
	local inner = Feedback.WIDTH - 2 * pad
	local f = Widgets.Dialog(UIParent, Feedback.NAME, { width = Feedback.WIDTH, height = 400 })
	local card = f.card
	f:SetTitle(L["FEEDBACK_TITLE"])
	f.items = {}
	local function add(region, gap)
		f.items[#f.items + 1] = { region = region, gap = gap }
		return region
	end
	local function text(font, token, str, gap)
		local fs = Theme.NewText(card, font, token)
		fs:SetJustifyH("LEFT")
		fs:SetWidth(inner)
		fs:SetWordWrap(true)
		fs:SetText(str)
		return add(fs, gap)
	end
	local function link(url, gap)
		local box = ns.CopyBox.Link(card, url, inner)
		box.edit:HookScript("OnEscapePressed", function() Feedback:Hide() end)   -- Esc also from a box with the focus
		return add(box, gap)
	end
	f.why = text("Body", "text-2", L["FEEDBACK_WHY"], 16)
	f.thanks = text("Body", "text-1", L["FEEDBACK_THANKS"], 8)
	f.githubLabel = text("H2", "accent-text", L["FEEDBACK_GITHUB"], 16)
	f.github = link(Feedback.IssuesURL(), 6)
	f.curseforgeLabel = text("Body", "text-1", L["FEEDBACK_CURSEFORGE"], 16)
	f.curseforge = link(Feedback.CURSEFORGE_URL, 6)
	f.hint = text("Small", "text-3", L["FEEDBACK_HINT"], 12)
	f.debug = text("Small", "text-2", L["FEEDBACK_DEBUG"], 12)
	f.close = Widgets.Button(card, { text = L["COPY_CLOSE"], style = "tonal", onClick = function() Feedback:Hide() end })
	f:SetActions({ f.close })
	Widgets.FormKeys({ f.github, f.curseforge })   -- Tab only: two addresses to copy
	return f
end

-- Places the texts and the boxes one under the other and sizes the card around them: the height of a wrapped text is
-- known once it is on screen, and differs between the languages.
local function layout(f)
	local pad = Widgets.DIALOG.pad
	local y = pad + (f.title:GetStringHeight() or 0)
	for _, item in ipairs(f.items) do
		local r = item.region
		y = y + item.gap
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f.card, "TOPLEFT", pad, -y)
		if r.GetObjectType and r:GetObjectType() == "FontString" then y = y + (r:GetStringHeight() or 0)
		else y = y + (r:GetHeight() or 0) end
	end
	f.card:SetHeight(y + 16 + Widgets.HEIGHT.button + pad)
end

function Feedback:Frame()
	if not self.frame then self.frame = build() end
	return self.frame
end

function Feedback:Open()
	local f = self:Frame()
	f:Open()
	layout(f)
	return f
end

function Feedback:Hide() if self.frame then self.frame:Hide() end end
function Feedback:IsShown() return self.frame ~= nil and self.frame:IsShown() end
