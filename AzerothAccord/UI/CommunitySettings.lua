-- CommunitySettings: the "Community" page of Settings (M15.2; SPEC-19 §2.2; SPEC-10 Q66). Lua 5.1.
-- The player's switch of each community feature this version has, with what it sends and to whom, and under it, for
-- officers only, the switches of the whole guild (the record "G" of the set `community`). Only with the switch
-- "community" (Core/Features.lua). A later step of M15 adds its feature to Community.AVAILABLE and its player rows here.
--   Page.PAGE_ID, Page.Build(holder, f), Page.Refresh(f)
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.CommunitySettings, ns.modules = Page, ns.modules or {}
ns.modules.CommunitySettings = Page

local L, Widgets = ns.L, ns.Widgets
local ipairs, max, min = ipairs, math.max, math.min

Page.PAGE_ID = "community"

local function C() return ns.Community end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

-- The player's switches of a feature: { key (Community:SetMe), label, needs (another key that must be on) }.
Page.PLAYER = {
	rares = {
		{ key = "rares", label = "RARES_SWITCH" },
		{ key = "raresAuto", label = "RARES_AUTO", needs = "rares" },
	},
	legacy = {
		{ key = "legacy", label = "LEGACY_SWITCH" },
	},
	bingo = {
		{ key = "bingo", label = "BINGO_SWITCH" },
		{ key = "bingoShare", label = "BINGO_SHARE", needs = "bingo" },
	},
	quiz = {
		{ key = "quiz", label = "QUIZ_SWITCH" },
	},
	santa = {
		{ key = "santa", label = "SANTA_SWITCH" },
	},
	builds = {
		{ key = "builds", label = "BUILDS_SWITCH" },
	},
}
Page.TITLES = { rares = "SET_COMMUNITY_RARES", legacy = "SET_COMMUNITY_LEGACY",
	bingo = "SET_COMMUNITY_BINGO", quiz = "SET_COMMUNITY_QUIZ", santa = "SET_COMMUNITY_SANTA",
	builds = "SET_COMMUNITY_BUILDS" }
Page.ABOUT = { rares = "SET_COMMUNITY_RARES_ABOUT", legacy = "SET_COMMUNITY_LEGACY_ABOUT",
	bingo = "SET_COMMUNITY_BINGO_ABOUT", quiz = "SET_COMMUNITY_QUIZ_ABOUT", santa = "SET_COMMUNITY_SANTA_ABOUT",
	builds = "SET_COMMUNITY_BUILDS_ABOUT" }

function Page.Refresh(f)
	local w = f.communityWidgets
	if not (w and C() and C().Enabled()) then return end
	for _, feature in ipairs(C().AVAILABLE) do
		local guildOn = C().GuildOn(feature)
		for _, row in ipairs(Page.PLAYER[feature] or {}) do
			local control = w.me[row.key]
			control:SetChecked(C().Me(row.key))
			control:SetShown(row.needs == nil or C().Me(row.needs))
		end
		w.guildOff[feature]:SetShown(not guildOn)
		w.guild[feature]:SetChecked(guildOn)
	end
	w.guildCard:SetShown(officer())
	local y = 0
	for _, card in ipairs(w.cards) do
		if card:IsShown() then
			local h = card:Layout()
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", w.page, "TOPLEFT", 0, -y)
			y = y + h + ns.SettingsView.CARD_GAP
		end
	end
	w.height = y
	w.page:SetHeight(max(y, 1))
end

function Page.Build(holder, f)
	local S = ns.SettingsView
	local scroll = CreateFrame("ScrollFrame", nil, holder)
	scroll:SetAllPoints(holder)
	local page = CreateFrame("Frame", nil, scroll)
	page:SetSize(S.PAGE_WIDTH, 100)
	scroll:SetScrollChild(page)
	scroll:EnableMouseWheel(true)
	local w = { page = page, me = {}, guild = {}, guildOff = {}, cards = {} }
	f.communityWidgets = w
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = max(0, (w.height or 0) - (self:GetHeight() or 0))
		local v = (self:GetVerticalScroll() or 0) - delta * S.WHEEL_STEP
		self:SetVerticalScroll(min(range, max(0, v)))
	end)
	for _, feature in ipairs(C().AVAILABLE) do
		local card = S.StackCard(page)
		S.CardTitle(card, L[Page.TITLES[feature]])
		local about = card:Add(S.CardText(card, "Small", "text-2"), 8)
		about:SetText(L[Page.ABOUT[feature]])
		for _, row in ipairs(Page.PLAYER[feature] or {}) do
			w.me[row.key] = card:Add(S.SwitchRow(card, L[row.label], nil, function(on)
				C():SetMe(row.key, on)
				Page.Refresh(f)
			end), 8)
		end
		w.guildOff[feature] = card:Add(S.CardText(card, "Small", "warn"), 8)
		w.guildOff[feature]:SetText(L["SET_COMMUNITY_GUILD_OFF"])
		w.cards[#w.cards + 1] = card
	end
	local guild = S.StackCard(page)
	S.CardTitle(guild, L["SET_COMMUNITY_GUILD"])
	local about = guild:Add(S.CardText(guild, "Small", "text-2"), 8)
	about:SetText(L["SET_COMMUNITY_GUILD_ABOUT"])
	for _, feature in ipairs(C().AVAILABLE) do
		w.guild[feature] = guild:Add(S.SwitchRow(guild, L[Page.TITLES[feature]], nil, function(on)
			C():SetGuild(feature, on)
			Page.Refresh(f)
		end), 8)
	end
	w.guildCard = guild
	w.cards[#w.cards + 1] = guild
	holder:SetScript("OnShow", function() Page.Refresh(f) end)
	Page.frame = f
	Page.Refresh(f)
end

if ns.SettingsView then
	ns.SettingsView.AddPage(Page.PAGE_ID, { label = L["SET_PAGE_COMMUNITY"], order = 17, build = Page.Build,
		visible = function() return C() ~= nil and C().Enabled() end })
end

if ns.addon then
	ns.addon.CommunitySettings = Page
	if ns.Bus then
		local function changed()
			local f = Page.frame
			local holder = f and f.holders and f.holders[Page.PAGE_ID]
			if holder and holder:IsVisible() then Page.Refresh(f) end
		end
		ns.Bus:On("COMMUNITY_CHANGED", changed)
		ns.Bus:On("ROLE_CHANGED", changed)
		ns.Bus:On("GUILD_CHANGED", changed)
	end
end
