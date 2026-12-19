-- OfficerKeys: the Guild Master's page "Officers' keys" of Settings (owner, 2026-12-16; Data/OwnKey.lua, SPEC-29 §10.3). Lua 5.1. It is
-- there only for the Guild Master, and only while the new sync engine runs, which no published version does.
--
-- Each officer makes their own key on their own computer (UI/KeyPage.lua); the Guild Master's client confirms it by itself, like two
-- officers' clients (Engine/Authority.lua). Nobody sends a key, and this page never shows a secret part: only the short name of a key.
--   at the top     what this list can know: what this computer HEARD. An officer not heard yet may have a key already
--   one card each  officer, the Guild Master first: each key with confirmed (by whom) / waiting / taken back, or "not heard yet";
--                  "Take it back" opens the dialog of the page Key, with a text for the Guild Master, and asks for a confirmation
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.OfficerKeys, ns.modules = Page, ns.modules or {}
ns.modules.OfficerKeys = Page

local L, Widgets = ns.L, ns.Widgets
local ipairs, max, concat = ipairs, math.max, table.concat

Page.ID = "officerkeys"

local function live()
	local e = ns.OwnKey
	return e and ns.Store and ns.Store:OnEngine() and e.State() and e or nil
end
function Page.Visible() return live() ~= nil and ns.Role ~= nil and ns.Role:Get() == "gm" end

-- The words for one key: "Key K7PQ2M: confirmed by the Guild Master." and the like.
function Page.KeyLine(k)
	local name = ns.KeyPage.Name(k.writer)
	if k.revoked then return L["OKEYS_REVOKED"]:format(name) end
	if k.confirmed and k.master then return L["OKEYS_CONFIRMED_GM"]:format(name) end
	if k.confirmed then return L["OKEYS_CONFIRMED_TWO"]:format(name, k.n) end
	return L["OKEYS_WAITING"]:format(name)
end

-- { officers, confirmed, waiting, unheard }: an officer counts once, by their best key.
function Page.Counts(list)
	local c = { officers = #list, confirmed = 0, waiting = 0, unheard = 0 }
	for _, o in ipairs(list) do
		local best = "unheard"
		for _, k in ipairs(o.keys) do
			if not k.revoked and k.confirmed then best = "confirmed" elseif not k.revoked and best == "unheard" then best = "waiting" end
		end
		c[best] = c[best] + 1
	end
	return c
end

local function card(info, i)
	local S = ns.SettingsView
	local c = S.StackCard(info.page)
	local o = { card = c, backs = {} }
	o.title = c:Add(S.CardText(c, "H2", "text-1"), 0)
	o.text = c:Add(S.CardText(c, "Body", "text-2"), 6)
	info.cards[i] = o
	return o
end

local function back(o, j)
	if o.backs[j] then return o.backs[j] end
	local b = o.card:Add(Widgets.Button(o.card, { icon = ns.Assets.ActionIcon("KEY_TAKE_BACK"), text = L["KEY_TAKE_BACK"], style = "outlined", dense = true,
		onClick = function() if o.backs[j].key then ns.KeyPage.OpenTakeBack(o.backs[j].key) end end }), 8)
	o.backs[j] = b
	return b
end

local function layout(info)
	local S = ns.SettingsView
	local width = S.PageWidth(info.scroll)
	info.intro:SetWidth(width)
	local cards = {}
	for _, o in ipairs(info.cards) do if o.card:IsShown() then cards[#cards + 1] = o.card end end
	local height = S.Grid(info.page, cards, width, 2, info.intro:GetStringHeight() + S.CARD_GAP)
	info.height = max(1, height + 8)
	S.SetPageHeight(info.scroll, info.page, info.height)
end

function Page.Refresh(info)
	local e = live()
	if not (e and Page.Visible()) then return end
	local list = e.Officers() or {}
	local c = Page.Counts(list)
	info.intro:SetText(concat({ L["OKEYS_INTRO"], L["OKEYS_HONEST"], #list > 0 and L["OKEYS_SUMMARY"]:format(c.officers, c.confirmed, c.waiting, c.unheard)
		or L["OKEYS_EMPTY"] }, "\n\n"))
	for i, officer in ipairs(list) do
		local o = info.cards[i] or card(info, i)
		local name = ns.Provenance.AuthorName(officer.guid) or officer.name or "?"
		o.title:SetText(officer.me and L["OKEYS_YOU"]:format(name) or name)
		local lines = {}
		for _, k in ipairs(officer.keys) do lines[#lines + 1] = Page.KeyLine(k) end
		if #lines == 0 then lines[1] = L["OKEYS_NONE"] end
		o.text:SetText(concat(lines, "\n"))
		local n = 0
		for _, k in ipairs(officer.keys) do
			if not k.revoked and not officer.me then   -- the own key: the page Key
				n = n + 1
				local b = back(o, n)
				b.key = k
				b:SetLabel(L["OKEYS_TAKE_BACK"]:format(ns.KeyPage.Name(k.writer)))
				b:Show()
			end
		end
		for j = n + 1, #o.backs do o.backs[j].key = nil o.backs[j]:Hide() end
		o.card:Show()
	end
	for i = #list + 1, #info.cards do info.cards[i].card:Hide() end
	layout(info)
end

function Page.Build(holder, f)
	local S = ns.SettingsView
	local info = { cards = {} }
	f.officerKeys = info
	local scroll, page = S.ScrollPage(holder, info, "height", function() if info.intro then layout(info) end end)
	info.scroll, info.page = scroll, page
	info.intro = Widgets.Text(page, "Body", "text-2", "LEFT")
	info.intro:SetWordWrap(true)
	info.intro:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	holder:SetScript("OnShow", function() Page.Refresh(info) end)
	Page.Refresh(info)
end

local function refreshVisible()
	for _, f in ipairs(ns.SettingsView and ns.SettingsView.instances or {}) do
		local holder = f.holders and f.holders[Page.ID]
		if holder and holder:IsVisible() and f.officerKeys then Page.Refresh(f.officerKeys) end
	end
end

if ns.SettingsView then
	ns.SettingsView.AddPage(Page.ID, { label = L["SET_PAGE_OFFICERKEYS"], order = 16.5, build = Page.Build, visible = Page.Visible })
end
if ns.addon then
	ns.addon.OfficerKeys = Page
	if ns.Bus then
		for _, event in ipairs({ "KEY_CHANGED", "ROLE_CHANGED", "ROSTER_UPDATED", "RECORD_STATE_CHANGED" }) do ns.Bus:On(event, refreshVisible) end
	end
end
