-- SharePanel: the "What I share" page of Settings (SPEC-11 §5, M7.6). One card per data set this character publishes, with
-- who receives it, when it goes out and its current content (UI/ShareModel.lua reads the records the client last sent).
-- The page only shows: it has no switch (owner, 2026-11-30, ADR 0031).
-- Fields of the frame `f.share`: .cards[id] = { card, title, to, content, updated }, .intro, .empty. Lua 5.1.
local ADDON_NAME, ns = ...
ns = ns or {}
local L, Widgets = ns.L, ns.Widgets
local Panel = {}
ns.SharePanel, ns.modules = Panel, ns.modules or {}
ns.modules.SharePanel = Panel

local ipairs, max, xpcall = ipairs, math.max, xpcall
Panel.PAGE_ID = "share"

local function newCard(f, id)
	local info = f.share
	local S = ns.SettingsView
	local c = S.StackCard(info.page)
	local k = { card = c }
	k.title = c:Add(S.CardText(c, "H2", "text-1"), 0)
	k.to = c:Add(S.CardText(c, "Small", "text-3"), 4)
	k.content = c:Add(S.CardText(c, "Body", "text-2"), 10)
	k.updated = c:Add(S.CardText(c, "Small", "text-3"), 8)
	info.cards[id] = k
	return k
end

-- The intro (and the "nothing yet" line) across the page, then the cards of the last rows in columns.
local function layout(info)
	local S = ns.SettingsView
	local width = S.PageWidth(info.scroll)
	info.intro:SetWidth(width)
	info.empty:SetWidth(width)
	local y = info.intro:GetStringHeight() + S.CARD_GAP
	if #info.rows == 0 then y = y + info.empty:GetStringHeight() + S.CARD_GAP end
	local cards = {}
	for i, row in ipairs(info.rows) do cards[i] = info.cards[row.id].card end
	local height = S.Grid(info.page, cards, width, nil, y)
	if #cards == 0 then height = y - S.CARD_GAP end
	info.height = max(1, height + 8)
	S.SetPageHeight(info.scroll, info.page, info.height)
end

local function fill(f, row)
	local info = f.share
	local k = info.cards[row.id] or newCard(f, row.id)
	k.title:SetText(row.title)
	k.to:SetText(row.to .. " · " .. row.when .. (row.always and (" · " .. L["SHARE_ALWAYS"]) or ""))
	k.content:SetText(table.concat(row.lines, "\n"))
	k.updated:SetText(row.age and (row.age .. " · " .. L["SHARE_REVISION"]:format(row.rev)) or "")
	k.updated:SetShown(row.age ~= nil)
	k.card:Show()
end

-- Fills the cards from the model (the records last sent) and lays them out.
function Panel.Refresh(f)
	local info = f.share
	if not info then return end
	local rows = ns.ShareModel.Describe()
	-- without a guild nothing is published to one: the intro says so when there is something to show (M24.5)
	local guildless = ns.Shell ~= nil and ns.Shell.Guildless() and #rows > 0
	info.intro:SetText(L[guildless and "SHARE_INTRO_GUILDLESS" or "SHARE_INTRO"])
	for _, k in pairs(info.cards) do k.card:Hide() end
	info.empty:SetShown(#rows == 0)
	-- the layout knows only the rows whose card is filled: the page can change size while this loop runs (#936)
	local drawn = {}
	for _, row in ipairs(rows) do
		if xpcall(function() fill(f, row) end, ns.ShareModel.Report) then
			drawn[#drawn + 1] = row
		elseif info.cards[row.id] then
			info.cards[row.id].card:Hide()
		end
	end
	info.rows = drawn
	layout(info)
end

function Panel.Build(holder, f)
	local info = { cards = {}, rows = {} }
	f.share = info
	local scroll, page = ns.SettingsView.ScrollPage(holder, info, "height", function()
		if info.intro and info.empty then layout(info) end
	end)
	info.scroll, info.page = scroll, page
	local function across(token)
		local fs = Widgets.Text(page, "Body", token, "LEFT")
		fs:SetWordWrap(true)
		return fs
	end
	info.intro = across("text-2")
	info.intro:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	info.intro:SetText(L["SHARE_INTRO"])
	info.empty = across("text-3")
	info.empty:SetPoint("TOPLEFT", info.intro, "BOTTOMLEFT", 0, -ns.SettingsView.CARD_GAP)
	info.empty:SetText(L["SHARE_EMPTY"])
	holder:SetScript("OnShow", function() Panel.Refresh(f) end)
	Panel.Refresh(f)
end

-- Every page built is refreshed when what it shows changes and it is on screen.
local function refreshVisible()
	local V = ns.SettingsView
	if not V then return end
	for _, f in ipairs(V.instances) do
		local holder = f.holders and f.holders[Panel.PAGE_ID]
		if holder and holder:IsVisible() then Panel.Refresh(f) end
	end
end

if ns.SettingsView then
	ns.SettingsView.AddPage(Panel.PAGE_ID, { label = L["SHARE_TAB"], order = 15, build = Panel.Build, guildless = true })
end
if ns.Bus then
	ns.Bus:On("SETTINGS_CHANGED", refreshVisible)
	ns.Bus:On("STORE_CHANGED", function(_, _, origin) if origin == "local" or origin == "backup" then refreshVisible() end end)
	ns.Bus:On("GUILD_CHANGED", refreshVisible)
	ns.Bus:On("MENTORS_CHANGED", refreshVisible)
	ns.Bus:On("ROLE_CHANGED", refreshVisible)
end
if ns.addon then ns.addon.SharePanel = Panel end
