-- CommunitySettings: the "Community" page of Settings (M15.2; SPEC-19 §2.2; SPEC-10 Q66). Lua 5.1.
-- Each community feature this version has, with what it sends and to whom: the player's switches of what they send by
-- choice (rare sightings, bingo results; the other features are always on for a member, ADR 0031) and under them, for
-- officers only, the switches of the whole guild (the record "G" of the set `community`). Only with the switch
-- "community" (Core/Features.lua). A later step of M15 adds its feature to Community.AVAILABLE.
--   Page.PAGE_ID, Page.Build(holder, f), Page.Refresh(f)
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.CommunitySettings, ns.modules = Page, ns.modules or {}
ns.modules.CommunitySettings = Page

local L, Widgets = ns.L, ns.Widgets
local ipairs = ipairs

Page.PAGE_ID = "community"

local function C() return ns.Community end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end

-- The player's choices of a feature: { key (Community:SetMe), label, needs (another key that must be on) }.
Page.PLAYER = {
	rares = {
		{ key = "rares", label = "RARES_SWITCH" },
		{ key = "raresAuto", label = "RARES_AUTO", needs = "rares" },
	},
	bingo = {
		{ key = "bingoShare", label = "BINGO_SHARE" },
	},
}
Page.TITLES = { rares = "SET_COMMUNITY_RARES", legacy = "SET_COMMUNITY_LEGACY",
	bingo = "SET_COMMUNITY_BINGO", quiz = "SET_COMMUNITY_QUIZ", santa = "SET_COMMUNITY_SANTA",
	builds = "SET_COMMUNITY_BUILDS" }
Page.ICONS = { rares = "visibility", legacy = "crown", bingo = "grid_view", quiz = "quiz", santa = "redeem",
	builds = "account_tree" }
Page.ABOUT = { rares = "SET_COMMUNITY_RARES_ABOUT", legacy = "SET_COMMUNITY_LEGACY_ABOUT",
	bingo = "SET_COMMUNITY_BINGO_ABOUT", quiz = "SET_COMMUNITY_QUIZ_ABOUT", santa = "SET_COMMUNITY_SANTA_ABOUT",
	builds = "SET_COMMUNITY_BUILDS_ABOUT" }

local function layout(w)
	local S = ns.SettingsView
	w.height = S.Grid(w.page, w.cards, S.PageWidth(w.scroll)) + 8
	S.SetPageHeight(w.scroll, w.page, w.height)
end

-- The keys of the player's switches of a feature.
function Page.Keys(feature)
	local out = {}
	for i, row in ipairs(Page.PLAYER[feature] or {}) do out[i] = row.key end
	return out
end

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
		if w.restore[feature] then ns.SettingsView.RefreshRestore(w.restore[feature], C().IsMeDefault(Page.Keys(feature))) end
		w.guild[feature]:SetChecked(guildOn)
	end
	w.guildCard:SetShown(officer())
	ns.SettingsView.RefreshRestore(w.restoreGuild, C().IsGuildDefault())
	layout(w)
end

function Page.Build(holder, f)
	local S = ns.SettingsView
	local w = { me = {}, guild = {}, guildOff = {}, restore = {}, cards = {} }
	f.communityWidgets = w
	local scroll, page = S.ScrollPage(holder, w, "height", function() if w.guildCard then layout(w) end end)
	w.scroll, w.page = scroll, page
	for _, feature in ipairs(C().AVAILABLE) do
		local card = S.StackCard(page)
		S.CardTitle(card, L[Page.TITLES[feature]], Page.ICONS[feature])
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
		-- only a card with switches of the player has something to restore (#491)
		if Page.PLAYER[feature] then
			w.restore[feature] = card:Add(S.RestoreButton(card, function()
				C():ResetMe(Page.Keys(feature))
				Page.Refresh(f)
			end), 10)
		end
		w.cards[#w.cards + 1] = card
	end
	local guild = S.StackCard(page)
	S.CardTitle(guild, L["SET_COMMUNITY_GUILD"], "shield_person")
	local about = guild:Add(S.CardText(guild, "Small", "text-2"), 8)
	about:SetText(L["SET_COMMUNITY_GUILD_ABOUT"])
	for _, feature in ipairs(C().AVAILABLE) do
		w.guild[feature] = guild:Add(S.SwitchRow(guild, L[Page.TITLES[feature]], nil, function(on)
			C():SetGuild(feature, on)
			Page.Refresh(f)
		end), 8)
	end
	w.restoreGuild = guild:Add(S.RestoreButton(guild, function()
		C():ResetGuild()
		Page.Refresh(f)
	end), 10)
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
