-- About: the Info page of Settings, `/accord about` and `/accord about chat` (SPEC-04 §4 "Informazioni", M6.15). Lua 5.1.
-- Tells who made the addon and with whom (Finland, with the Italian guild NEBULA), what it is for, the licence and where to
-- find the third-party notices, and how to reach the project. The game cannot open a web page, so every link is a read-only
-- copy box (click it, Ctrl+C). Words come from locale keys; the names and the links are constants of this file.
-- Adapted from Finland Dragon Credit Points (UI/Windows/About.lua), same owner, GPL-3.0 (ADR 0021).
--   About.Lines()                 the lines of the page as text: { title, version, purpose, purpose2, madeBy, guild, permission,
--                                 icons, license, third, disclaimer }
--   About.Build(holder, f)        draws the page into `holder`; the parts are fields of f.info: .logo, .nebula (the logo of the
--                                 theme), .links[id] (copy boxes: .edit), .cards, .scroll, .page
--   About.Open() / .PrintToChat() / .Command(input)
-- Not verified in the real client: the look of the page and the copy boxes (docs/roadmap/M6-release.md, M6.15).
local ADDON_NAME, ns = ...
ns = ns or {}
local About = {}
ns.About, ns.modules = About, ns.modules or {}
ns.modules.About = About
if ns.addon then ns.addon.About = About end   -- also reachable from tests

local L, Widgets, Theme, Assets = ns.L, ns.Widgets, ns.Theme, ns.Assets
local ipairs, max = ipairs, math.max

About.AUTHOR = "Finland"
About.GUILD = "NEBULA"
About.LICENSE = "GPL-3.0"
About.PAGE_ID = "info"
-- The icons of the interface (docs/third-party.md): their licence and where they come from.
About.ICONS_LICENSE = "Apache License 2.0"
About.ICONS_SOURCE = "github.com/google/material-design-icons"
-- The links, in the order of the page; the label is the locale key ABOUT_LINK_<ID>.
-- locale-key: ABOUT_LINK_REPO ABOUT_LINK_ISSUES ABOUT_LINK_KOFI
About.LINKS = {
	{ id = "repo", url = "https://github.com/Finland6738/azeroth-accord" },
	{ id = "issues", url = "https://github.com/Finland6738/azeroth-accord/issues" },
	{ id = "kofi", url = "https://ko-fi.com/finland6738" },
}

local INNER = 472   -- the width of a card's content before the page has one
local LOGO, BADGE = 72, 64
local COLUMNS = 2   -- at most: five cards

local function version()
	local v = ns.Compat.AddonVersion()
	if not v or v == "" or v:find("@", 1, true) then return L["ABOUT_VERSION_DEV"] end
	return v
end

-- locale-key: ABOUT_VERSION ABOUT_PURPOSE ABOUT_PURPOSE2 ABOUT_MADE_BY ABOUT_GUILD ABOUT_PERMISSION ABOUT_ICONS ABOUT_LICENSE ABOUT_THIRD ABOUT_DISCLAIMER
function About.Lines()
	return {
		title = L["ADDON_TITLE"],
		version = L["ABOUT_VERSION"]:format(version()),
		purpose = L["ABOUT_PURPOSE"],
		purpose2 = L["ABOUT_PURPOSE2"],
		madeBy = L["ABOUT_MADE_BY"]:format(About.AUTHOR),
		guild = L["ABOUT_GUILD"]:format(About.GUILD),
		permission = L["ABOUT_PERMISSION"]:format(About.GUILD),
		icons = L["ABOUT_ICONS"]:format(About.ICONS_LICENSE, About.ICONS_SOURCE),
		license = L["ABOUT_LICENSE"]:format(About.LICENSE),
		third = L["ABOUT_THIRD"],
		talents = About.TalentData(),
		profData = About.ProfessionData(),
		disclaimer = L["ABOUT_DISCLAIMER"],
	}
end

-- The credit of the talent tree data (SPEC-19 §8.4, SPEC-10 Q73): only when the package has the generated table
-- (Data/TalentTrees.lua); its address appears here and in Data/TalentTrees-LICENSE.txt, never in the Builds page.
-- locale-key: ABOUT_TALENT_DATA
function About.TalentData()
	local source = ns.TalentTrees and ns.TalentTrees.SOURCE
	if type(source) ~= "table" or type(source.site) ~= "string" then return nil end
	return L["ABOUT_TALENT_DATA"]:format(source.site, source.licence or "CC BY 4.0")
end

-- The credit of the profession tables (M17.2; SPEC-21 §4.8, SPEC-10 Q87): only while `professions` is on and the package
-- has Data/ProfTables.lua; no address (PRF-01): it is in Data/ProfTables-LICENSE.txt and docs/third-party.md.
-- locale-key: ABOUT_PROF_DATA
function About.ProfessionData()
	if not (ns.Features and ns.Features.On("professions")) then return nil end
	local source = ns.ProfData and ns.ProfData.Source()
	if type(source) ~= "table" or type(source.name) ~= "string" then return nil end
	return L["ABOUT_PROF_DATA"]:format(source.name, source.licence or "GPL-3.0", source.rules or "CMaNGOS core",
		source.rulesLicence or "GPL-2.0-or-later")
end

---------------------------------------------------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------------------------------------------------
local function setWidth(region, width) region:SetWidth(width) end

local function text(parent, font, token, str, width)
	local fs = Widgets.Text(parent, font, token, "LEFT")
	fs:SetWidth(width or INNER)
	fs:SetWordWrap(true)
	fs:SetText(str or "")
	fs.fitWidth = setWidth
	return fs
end

-- A picture beside two texts: the logo of the addon, or the logo of the guild.
local function logoRow(card, size)
	local row = CreateFrame("Frame", nil, card)
	row:SetSize(INNER, size)
	row.logo = row:CreateTexture(nil, "ARTWORK")
	row.logo:SetSize(size, size)
	row.logo:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.fitWidth = setWidth
	return row
end

function About.Build(holder, f)
	local t = About.Lines()
	local S = ns.SettingsView
	local info = { links = {}, cards = {} }
	f.info = info
	local function layout()
		info.height = S.Grid(info.page, info.cards, S.PageWidth(info.scroll), COLUMNS)
		S.SetPageHeight(info.scroll, info.page, info.height)
	end
	local scroll, page = S.ScrollPage(holder, info, "height", function() if info.cards[5] then layout() end end)
	info.scroll, info.page = scroll, page
	local stackCard = S.StackCard

	-- 1. the addon: logo, name, version, what it does
	local c1 = stackCard(page)
	local head = logoRow(c1, LOGO)
	head.logo:SetTexture(Assets.logos.logo_256.path)
	head.title = Widgets.Text(head, "DisplaySmall", "accent-text", "LEFT")
	head.title:SetPoint("TOPLEFT", head.logo, "TOPRIGHT", 16, -8)
	head.title:SetText(t.title)
	head.version = Widgets.Text(head, "Small", "text-3", "LEFT")
	head.version:SetPoint("TOPLEFT", head.title, "BOTTOMLEFT", 0, -6)
	head.version:SetText(t.version)
	c1:Add(head, 0)
	info.logo, info.title, info.version = head.logo, head.title, head.version
	info.purpose = c1:Add(text(c1, "Body", "text-2", t.purpose), 16)
	info.purpose2 = c1:Add(text(c1, "Body", "text-2", t.purpose2), 8)

	-- what changed with this release (Data/ReleaseNews.lua, SPEC-04 §11.6): the title of each piece with its icon, a click on
	-- a row and the icon at the right open the window of the news again, with the releases the addon keeps
	local news = stackCard(page)
	info.newsTitle = news:Add(text(news, "H2", "text-1", L["ABOUT_WHATSNEW"]), 0)
	local release = ns.ReleaseNews and ns.ReleaseNews.Newest()
	local function showNews() if ns.ReleaseNewsWindow then ns.ReleaseNewsWindow:OpenAll(1) end end
	info.newsButton = Widgets.IconButton(news, { icon = "campaign", dense = true, ink = "accent-text", tooltip = L["RN_SHOW"],
		onClick = showNews })
	info.newsButton:SetPoint("TOPRIGHT", news, "TOPRIGHT", -12, -8)
	info.newsVersion = Widgets.Text(news, "Small", "text-3", "RIGHT")
	info.newsVersion:SetPoint("RIGHT", info.newsButton, "LEFT", -8, 0)
	info.newsVersion:SetText(release and L["ABOUT_VERSION"]:format(release.version) or "")
	info.news = {}
	for i, item in ipairs(release and release.items or {}) do
		local row = CreateFrame("Button", nil, news)
		row:SetSize(INNER, 34)
		Widgets.RowHover(row)
		row.icon = Widgets.Icon(row, nil, 20, "accent-text", "ARTWORK")
		Assets.SetIcon(row.icon, item.icon, true)
		row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
		row.label = Widgets.Text(row, "Body", "text-2", "LEFT")
		row.label:SetPoint("LEFT", row.icon, "RIGHT", 12, 0)
		row.label:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		row.label:SetWordWrap(false)
		row.label:SetText(L[item.title])
		row:SetScript("OnClick", showNews)
		row.fitWidth = setWidth
		info.news[i] = news:Add(row, i == 1 and 8 or 0)
	end

	-- 2. who made it
	local c2 = stackCard(page)
	info.creditsTitle = c2:Add(text(c2, "H2", "text-1", L["ABOUT_CREDITS"]), 0)
	info.madeBy = c2:Add(text(c2, "Body", "text-1", t.madeBy), 12)
	local row = logoRow(c2, BADGE)
	row.logo:SetTexture(Assets.NebulaLogo(Theme.IsDark()).path)
	Theme.Call(row.logo, function(tex) tex:SetTexture(Assets.NebulaLogo(Theme.IsDark()).path) end)   -- follows the theme
	row.guild = text(row, "Body", "text-1", t.guild, INNER - BADGE - 16)
	row.guild:SetPoint("TOPLEFT", row.logo, "TOPRIGHT", 16, -4)
	row.permission = text(row, "Small", "text-3", t.permission, INNER - BADGE - 16)
	row.permission:SetPoint("TOPLEFT", row.guild, "BOTTOMLEFT", 0, -6)
	-- the two texts beside the badge: the row grows when they are taller than it
	function row.fitWidth(self, width)
		self:SetWidth(width)
		self.guild:SetWidth(width - BADGE - 16)
		self.permission:SetWidth(width - BADGE - 16)
		self:SetHeight(max(BADGE, 4 + self.guild:GetStringHeight() + 6 + self.permission:GetStringHeight()))
	end
	c2:Add(row, 12)
	info.nebula, info.guild, info.permission = row.logo, row.guild, row.permission
	info.icons = c2:Add(text(c2, "Body", "text-2", t.icons), 12)
	if t.talents then info.talents = c2:Add(text(c2, "Body", "text-2", t.talents), 8) end
	if t.profData then info.profData = c2:Add(text(c2, "Body", "text-2", t.profData), 8) end

	-- 3. the links, in copy boxes
	local c3 = stackCard(page)
	info.linksTitle = c3:Add(text(c3, "H2", "text-1", L["ABOUT_LINKS"]), 0)
	info.linksHint = c3:Add(text(c3, "Small", "text-3", L["ABOUT_LINKS_HINT"]), 4)
	info.labels = {}
	for _, link in ipairs(About.LINKS) do
		info.labels[link.id] = c3:Add(text(c3, "Small", "text-2", L["ABOUT_LINK_" .. link.id:upper()]), 14)
		local box = ns.CopyBox.Link(c3, link.url, INNER)
		box.fitWidth = setWidth
		info.links[link.id] = c3:Add(box, 4)
	end

	-- 4. the licence and the notices
	local c4 = stackCard(page)
	info.legalTitle = c4:Add(text(c4, "H2", "text-1", L["ABOUT_LEGAL"]), 0)
	info.license = c4:Add(text(c4, "Body", "text-2", t.license), 8)
	info.third = c4:Add(text(c4, "Body", "text-2", t.third), 8)
	info.disclaimer = c4:Add(text(c4, "Small", "text-3", t.disclaimer), 12)

	for i, c in ipairs({ c1, news, c2, c3, c4 }) do info.cards[i] = c end
	holder:SetScript("OnShow", layout)
	layout()
	return info
end

---------------------------------------------------------------------------------------------------------------------
-- The commands
---------------------------------------------------------------------------------------------------------------------
-- The credits in the chat, links included (they can be selected and copied from the chat frame).
function About.PrintToChat()
	local ACC, t = ns.addon, About.Lines()
	ACC:Print(t.title .. " - " .. t.version)
	ACC:Print(t.madeBy)
	ACC:Print(t.guild)
	ACC:Print(t.permission)
	ACC:Print(t.icons)
	if t.talents then ACC:Print(t.talents) end
	if t.profData then ACC:Print(t.profData) end
	for _, link in ipairs(About.LINKS) do ACC:Print(L["ABOUT_LINK_" .. link.id:upper()] .. ": " .. link.url) end
	ACC:Print(t.license)
	ACC:Print(t.disclaimer)
end

function About.Open()
	if not (ns.Shell and ns.SettingsView and ns.Shell:OpenView("settings")) then return About.PrintToChat() end
	local f = ns.SettingsView.frame
	if f then ns.SettingsView:ShowPage(f, About.PAGE_ID) end
end

-- /accord about: opens the Info page; /accord about chat: prints the credits in the chat instead.
function About.Command(input)
	local _, arg = ns.addon:GetArgs(input or "", 2)
	if arg and arg:lower() == "chat" then return About.PrintToChat() end
	About.Open()
end

if ns.SettingsView then
	ns.SettingsView.AddPage(About.PAGE_ID, { label = L["ABOUT_TAB"], order = 20, build = About.Build, guildless = true })
end

-- asked by name by Data/ and Net/ (Core/Pages.lua)
-- the Info page, where the version and the download route are
ns.Pages.Register("about", function()
	if ns.Shell then ns.Shell:OpenView("settings:" .. (ns.About and ns.About.PAGE_ID or "info")) end
end)
