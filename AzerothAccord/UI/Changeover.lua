-- Changeover: the officers' page "Bring over" of Settings (M31.1, Data/Changeover.lua, SPEC-29 §11.2). Lua 5.1. It is there only for an
-- officer, and only while the new sync engine runs, which no published version does.
--
-- First the preview, with numbers: each page of the handbook, the guild page's profile and logo, each blocked player, and for each one
-- whether it will be written or is here already (never written over). Then one click. Under it, what is not brought over.
--   card 1   who signs (the officer's name and the short name of the key), or why not now; the button; an earlier copy
--   cards    the handbook, the guild page, the blocked players, and what is not brought over
local ADDON_NAME, ns = ...
ns = ns or {}
local Page = {}
ns.ChangeoverView, ns.modules = Page, ns.modules or {}
ns.modules.ChangeoverView = Page

local L, Widgets = ns.L, ns.Widgets
local ipairs, max, concat = ipairs, math.max, table.concat

Page.ID = "changeover"

local function plan() local C = ns.Changeover return C and ns.Store and ns.Store:OnEngine() and C.Plan() or nil end
-- cheap: the list of the pages asks it often, and the preview reads the old file
function Page.Visible() return ns.Changeover ~= nil and ns.Changeover.Why() ~= "off" and ns.Store:OnEngine() and ns.Role ~= nil and ns.Role:IsOfficer() end

local STATE = { new = "CHG_ROW_NEW", here = "CHG_ROW_HERE", off = "CHG_ROW_OFF" }
local KIND = { profile = "CHG_PROFILE_ROW", logo = "CHG_LOGO_ROW" }

-- The line of one row: "Rules: will be written." and the like.
function Page.Line(r)
	local label = r.kind == "seeded" and (r.label ~= "" and L["CHG_DELETED"]:format(r.label) or L["CHG_SEEDED"])
		or KIND[r.kind] and L[KIND[r.kind]] or r.label or "?"
	return L[STATE[r.state]]:format(label)
end

-- The texts of the page for a preview: { status, button (nil: no button), done, handbook, guild, blocks }, each a text.
function Page.Texts(p)
	local out, lines = {}, { page = {}, profile = {}, block = {} }
	local pages = 0
	for _, r in ipairs(p.rows) do
		local into = (r.kind == "page" or r.kind == "seeded") and lines.page or (r.kind == "block") and lines.block or lines.profile
		into[#into + 1] = Page.Line(r)
		if r.kind == "page" then pages = pages + 1 end
	end
	if p.over > 0 then lines.page[#lines.page + 1] = L["CHG_OVER"]:format(ns.Handbook.MAX_PAGES, p.over) end
	local function body(list) return #list > 0 and concat(list, "\n") or L["CHG_NONE"] end
	out.handbook, out.guild, out.blocks = { L["CHG_HANDBOOK"]:format(pages), body(lines.page) }, { L["CHG_GUILDPAGE"], body(lines.profile) },
		{ L["CHG_BLOCKS"]:format(#lines.block), body(lines.block) }
	if p.why then out.status = L["CHG_WHY_" .. p.why:upper()]
	else
		local me = ns.Compat.Player.GUID()
		out.status = L["CHG_SIGNED"]:format(ns.Provenance.AuthorName(me) or ns.Compat.Player.FullName() or "?", ns.OwnKey.Name(p.writer))
		out.button = p.new > 0 and L["CHG_BUTTON"]:format(p.new) or L["CHG_NOTHING"]
	end
	local c = p.copy
	if c and c.todo then out.done = L["CHG_GOING"]
	elseif c and c.done then out.done = L["CHG_DONE"]:format(ns.Dates.Time(c.done), c.n or 0) end
	return out
end

local function card(info, key, title)
	local S = ns.SettingsView
	local c = S.StackCard(info.page)
	local o = { card = c }
	o.title = c:Add(S.CardText(c, "H2", "text-1"), 0)
	o.text = c:Add(S.CardText(c, "Body", "text-2"), 6)
	if title then o.title:SetText(title) end
	info.cards[key] = o
	info.order[#info.order + 1] = o
	return o
end

local function layout(info)
	local S = ns.SettingsView
	local width = S.PageWidth(info.scroll)
	info.intro:SetWidth(width)
	local cards = {}
	for _, o in ipairs(info.order) do if o.card:IsShown() then cards[#cards + 1] = o.card end end
	local height = S.Grid(info.page, cards, width, 2, info.intro:GetStringHeight() + S.CARD_GAP)
	info.height = max(1, height + 8)
	S.SetPageHeight(info.scroll, info.page, info.height)
end

function Page.Refresh(info)
	local p = plan()
	if not (p and Page.Visible()) then return end
	local t = Page.Texts(p)
	info.intro:SetText(concat({ L["CHG_INTRO"], L["CHG_ONE"] }, "\n\n"))
	local top, status = info.cards.top, { t.status, t.done }
	local failed = type(info.result) == "table" and info.result.failed or {}
	local why = {}
	for id, reason in pairs(failed) do why[#why + 1] = id .. " (" .. tostring(reason) .. ")" end
	table.sort(why)
	if #why > 0 then status[#status + 1] = L["CHG_FAILED"]:format(#why, concat(why, ", ")) end
	top.text:SetText(concat(status, "\n\n"))
	info.button:SetShown(t.button ~= nil)
	if t.button then
		info.button:SetLabel(t.button)
		info.button:SetEnabled(p.new > 0)
	end
	for _, k in ipairs({ "handbook", "guild", "blocks" }) do
		info.cards[k].title:SetText(t[k][1])
		info.cards[k].text:SetText(t[k][2])
	end
	layout(info)
end

function Page.Build(holder, f)
	local S = ns.SettingsView
	local info = { cards = {}, order = {} }
	f.changeover = info
	local scroll, page = S.ScrollPage(holder, info, "height", function() if info.intro then layout(info) end end)
	info.scroll, info.page = scroll, page
	info.intro = Widgets.Text(page, "Body", "text-2", "LEFT")
	info.intro:SetWordWrap(true)
	info.intro:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
	local top = card(info, "top", L["CHG_TITLE"])
	info.button = top.card:Add(Widgets.Button(top.card, { text = L["CHG_NOTHING"], style = "filled", dense = true, onClick = function()
		local out, why = ns.Changeover.Run()
		info.result = out or why
		Page.Refresh(info)
	end }), 12)
	card(info, "handbook") card(info, "guild") card(info, "blocks")
	card(info, "not", L["CHG_NOT_TITLE"]).text:SetText(L["CHG_NOT"])
	holder:SetScript("OnShow", function() Page.Refresh(info) end)
	Page.Refresh(info)
end

local function refreshVisible()
	for _, f in ipairs(ns.SettingsView and ns.SettingsView.instances or {}) do
		local holder = f.holders and f.holders[Page.ID]
		if holder and holder:IsVisible() and f.changeover then Page.Refresh(f.changeover) end
	end
end

if ns.SettingsView then
	ns.SettingsView.AddPage(Page.ID, { label = L["SET_PAGE_CHANGEOVER"], order = 16.7, build = Page.Build, visible = Page.Visible })
end
if ns.addon then
	ns.addon.ChangeoverView = Page
	if ns.Bus then
		for _, event in ipairs({ "CHANGEOVER_CHANGED", "KEY_CHANGED", "ROLE_CHANGED", "SYNC_HELLO" }) do ns.Bus:On(event, refreshVisible) end
		local sets = {}
		for _, set in ipairs(ns.Changeover and ns.Changeover.SETS or {}) do sets[set] = true end
		ns.Bus:On("STORE_CHANGED", function(set) if sets[set] then refreshVisible() end end)   -- only the three things
	end
end
