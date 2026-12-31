-- DiscoverView: the page *Discover* of the guild-less home, and the members' read-only *Public profile* (M20.5;
-- SPEC-25 §8, §9.1, §9.2, §11; DIS-06, DIS-09; SPEC-10 Q144, Q150, Q159, Q160, Q167, Q173-Q180). Lua 5.1.
--
-- Discover (destination Guilds, only without a guild): the side panel of the latest request (Net/Discovery.lua), or of a
-- guild opened from *Discovered guilds*: the guild's public page (UI/GuildPage.lua, Guild Finder's page in Accord's
-- colours since M20.7, drawn from GuildPageModel.View, with the requirements checked against the character and "they are
-- looking for your class"; DiscoverModel.Lines stays the plain text of the same profile), or what the request is
-- doing (asking, no answer with the game's information, uses Accord but published nothing, the wait of the limits). A
-- request opens this page (Q167). Above the panel the fallback of SPEC-25 §8: with a player targeted, the button
-- *Discover <name>'s guild*, kept current on PLAYER_TARGET_CHANGED. Never a whisper, never a member's name (DIS-06).
-- On a guild of the realm catalogue whose logo was not loaded (M24.5): *Load full profile*, disabled with the reason in
-- its tooltip when no member can be asked.
--
-- Public profile (destination Guild, for every member while the switch is on, Q159): the same panel on the guild's own
-- profile, drawn from the answer an outsider would receive (GuildProfile.Answer), with *This is what players outside the
-- guild see*, or *Not published*.
--
--   View:Open([entryId])   the Discover page, on a guild of the list when given
--   View:Ask()             the target button: Discovery:Ask on the target
--   View:Load()            Load full profile: Discovery:LoadFull on the guild shown, which stays shown
--   View:State()           { panel = DiscoverModel.Panel, notes, card, lines, view }: what the page draws (tests)
--   Member:State()         the same for the members' page
local ADDON_NAME, ns = ...
ns = ns or {}
local View = {}
local Member = {}
ns.DiscoverView, ns.GuildProfileView, ns.modules = View, Member, ns.modules or {}
ns.modules.DiscoverView = View
ns.modules.GuildProfileView = Member

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, ipairs, max, floor = type, ipairs, math.max, math.floor

View.TOOLBAR = 44
View.TICK = 1          -- seconds: the countdown while asking
-- why the target button cannot ask (Discovery:CanAsk), in its tooltip; "wait" opens the copy held instead
View.WHY = { faction = "DISC_FACTION", guild = "DISC_IN_GUILD", demo = "DISC_DEMO", busy = "DISC_ASK_LIMIT_TIP" }
-- why Load full profile cannot ask (Discovery:LoadTarget)
View.WHY_LOAD = { asking = "DISC_LOAD_ASKING", busy = "DISC_ASK_LIMIT_TIP", demo = "DISC_DEMO", none = "DISC_LOAD_NONE" }

local function M() return ns.DiscoverModel end
local function PM() return ns.ProfileEditorModel end
local function D() return ns.Discovery end
local function GP() return ns.GuildProfile end
local function now() return ns.Compat.ServerTime() end
local function clock() return ns.Compat.Now() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function enabled() return D() ~= nil and D().Enabled() end

function View.Visible() return enabled() and ns.Shell ~= nil and ns.Shell.Guildless() end
function Member.Visible()
	return enabled() and ns.Shell ~= nil and not ns.Shell.Guildless() and ns.Role ~= nil and ns.Role:InGuild()
end

local function note(id, font, token, text, gap, icon)
	if not text or text == "" then return nil end
	return { id = id, font = font, token = token, text = text, gap = gap or 4, icon = icon }
end

local function add(list, line) if line then list[#list + 1] = line end end

-- The card, the lines and the page view of an entry of Discovered (or of an answer): ProfileEditorModel.Card,
-- DiscoverModel.Lines, GuildPageModel.View.
local function profileOf(entry, viewer)
	local t = now()
	local card = PM().Card({ p = entry.p, h = entry.h, at = entry.at, st = entry.st, rp = entry.rp, gs = entry.gs },
		{ name = entry.g, faction = entry.f, now = t, offset = PM().LocalOffset(), logo = entry.lc })
	local ctx = { player = M().Player(), now = t, got = entry.got,
		unconfirmed = entry.confirmed == false and viewer ~= "member", viewer = viewer }
	local lines = M().Lines(card, entry.p, ctx)
	local view = ns.GuildPageModel.View(card, entry.p, ctx)
	return card, lines, view
end

---------------------------------------------------------------------------------------------------------------------
-- Discover
---------------------------------------------------------------------------------------------------------------------
View.opened = nil     -- the id of a guild opened from the list (nil: the latest request)
View.refused = nil    -- { why, left, name } of the last Ask the target button made that was refused

-- The player targeted, when the button may offer them: another player, of this faction.
function View.Target()
	local u = ns.Compat.Unit.Player("target")
	if not u then return nil end
	local mine = ns.Compat.Player.Faction()
	if u.faction and mine and u.faction ~= mine then return nil end
	return u
end

function View:State()
	local entry = self.opened and ns.Discovered and ns.Discovered:Get(self.opened) or nil
	if self.opened and not entry then self.opened = nil end
	local panel = M().Panel(D() and D():Current() or nil, { opened = entry, refused = self.refused, clock = clock() })
	local notes = {}
	add(notes, note("wait", "BodyMedium", "warn", panel.wait, 4, "schedule"))
	if panel.kind == "empty" then
		add(notes, note("title", "H2", "text-1", panel.title, 8))
		add(notes, note("text", "Body", "text-2", panel.text, 6))
		add(notes, note("fallback", "Small", "text-3", L["DISC_PANEL_FALLBACK"], 10, "info"))
	elseif panel.kind == "asking" then
		add(notes, note("title", "H2", "text-1", panel.title, 8))
		add(notes, note("text", "Body", "text-2", panel.text, 6))
	elseif panel.kind == "none" then
		add(notes, note("title", "H2", "text-1", panel.title, 8))
		add(notes, note("text", "Body", "text-2", panel.text, 6))
	elseif panel.kind == "noanswer" then
		add(notes, note("title", "H2", "text-1", panel.title, 8))
		add(notes, note("game", "Body", "text-1", panel.game, 6, "info"))
		add(notes, note("text", "Body", "text-2", panel.text, 6))
		if panel.entry then
			add(notes, note("held", "Small", "text-3", L["DISC_PANEL_HELD"]:format(PM().DayText(panel.entry.got)), 10, "history"))
		end
	end
	-- how the request of Load full profile goes, while the guild it asked for is shown (M24.5)
	local load, shown = self.loadRequest, panel.entry
	if load and shown and load.gameGuild and load.gameGuild:lower() == shown.g:lower() then
		if load.status == "asking" then add(notes, note("load", "BodyMedium", "text-2", L["DISC_LOAD_ASKING"], 4, "schedule"))
		elseif load.status == "noanswer" then
			add(notes, note("load", "BodyMedium", "warn", L["DISC_LOAD_NOANSWER"], 4, "warning"))
		end
	end
	local card, lines, view
	if panel.entry then card, lines, view = profileOf(panel.entry, "outsider") end
	return { panel = panel, notes = notes, card = card, lines = lines or {}, view = view, entry = panel.entry }
end

function View:Ask()
	local u = View.Target()
	if not u then return false, "target" end
	local request, why, left = D():Ask({ unit = "target" })
	if request then
		self.refused, self.opened = nil, nil
	else
		self.refused = (why == "wait" or why == "busy") and { why = why, left = left, name = ns.Compat.ShownName(u.name) } or nil
		if why == "wait" then
			-- the player asked a moment ago: their guild's copy, when there is one, with the wait above it
			local held = u.guild and ns.Discovered and ns.Discovered:Find(u.guild) or nil
			if held then self.opened = ns.Discovered.IdOf(held) end
		end
	end
	self:Redraw()
	return request, why, left
end

-- The Discover page, on the latest request, or on the guild `entryId` of the list.
function View:Open(entryId)
	if not (View.Visible() and ns.Shell) then return false end
	self.opened = entryId
	if entryId then self.refused = nil end
	local shown = ns.Shell:OpenView("discover") and true or false
	self:Redraw()
	return shown
end

-- The tooltip of Load full profile: what it does, or why it cannot now.
function View.LoadTip()
	local entry = View.drawn and View.drawn.entry
	local target, why = nil, "none"
	if entry then target, why = D():LoadTarget(entry) end
	if target then return { L["DISC_LOAD_FULL"], L["DISC_LOAD_FULL_TIP"] } end
	return { L["DISC_LOAD_FULL"], { text = L[View.WHY_LOAD[why] or "DISC_LOAD_NONE"], token = "warn" } }
end

function View:Load()
	local entry = self.drawn and self.drawn.entry
	if not (entry and D() and D().LogoWaiting(entry)) then return false end
	self.opened, self.refused = ns.Discovered.IdOf(entry), nil
	self.loading = true   -- the request keeps this page
	local request, why = D():LoadFull(entry)
	self.loading = false
	self.loadRequest = request or nil
	self:Redraw()
	return request, why
end

local function refreshLoad(f, entry)
	local wanted = entry ~= nil and D().LogoWaiting(entry)
	f.load:SetShown(wanted)
	f.load:ClearAllPoints()
	if f.back:IsShown() then f.load:SetPoint("TOPRIGHT", f.back, "TOPLEFT", -8, 0)
	else f.load:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -8) end
	f.hint:SetPoint("RIGHT", f, "RIGHT", wanted and -(172 + (f.load:GetWidth() or 0)) or -160, 0)
	if wanted then f.load:SetEnabled(D():LoadTarget(entry) ~= nil) end
end

local function refreshButton(f)
	local u = View.Target()
	f.ask:SetShown(u ~= nil)
	if u then
		f.ask:SetLabel(L["DISC_ASK_TARGET"]:format(ns.Compat.ShownName(u.name) or "?"))
		local ok, why = D():CanAsk(u)
		f.ask:SetEnabled(ok == true or why == "wait")
	end
	local back = View.opened ~= nil and D():Current() ~= nil
	f.back:SetShown(back)
	f.hint:SetShown(u == nil)
end

function View:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	refreshButton(f)
	local state = self:State()
	self.drawn = state
	refreshLoad(f, state.entry)
	if f.apply then f.apply:Update(state.entry or false) end   -- the Apply area in the page's slot (M22.2, UI/ApplyForm.lua)
	f.panel:Draw({ notes = state.notes, view = state.view })
	-- the countdown runs only while a request waits
	local asking = state.panel.kind == "asking"
	if asking and not self.ticker then
		self.ticker = ns.Compat.NewTicker(View.TICK, function() View:Redraw() end)
	elseif not asking and self.ticker then
		self.ticker:Cancel()
		self.ticker = nil
	end
end

function View.build(f)
	View.frame = f
	f.ask = Widgets.GlossButton(f, { text = "", icon = ns.Assets.ActionIcon("DISC_ASK_TARGET"), kind = "primary", size = "sm",
		onClick = function() View:Ask() end })
	f.ask:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -8)
	Widgets.Tooltip.Attach(f.ask, function()
		local u = View.Target()
		local ok, why = u and D():CanAsk(u)
		local because = View.WHY[why or ""]
		if u and not ok and because then return { L["DISC_ASK_TIP"], { text = L[because], token = "warn" } } end
		return { L["DISC_ASK_TIP"] }
	end, "BOTTOM")
	f.hint = Widgets.Text(f, "Small", "text-3", "LEFT")
	f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -14)
	f.hint:SetPoint("RIGHT", f, "RIGHT", -160, 0)
	f.hint:SetText(L["DISC_TARGET_HINT"])
	-- Guild Finder's back button: the tonal glossy pill (M20.7)
	f.back = Widgets.GlossButton(f, { text = L["DISC_BACK_LATEST"], icon = ns.Assets.ActionIcon("DISC_BACK_LATEST"), kind = "tonal",
		size = "sm", onClick = function() View.opened = nil View:Redraw() end })
	f.back:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -8)
	f.load = Widgets.GlossButton(f, { text = L["DISC_LOAD_FULL"], icon = ns.Assets.ActionIcon("DISC_LOAD_FULL"), kind = "tonal",
		size = "sm", onClick = function() View:Load() end })
	if f.load.SetMotionScriptsWhileDisabled then f.load:SetMotionScriptsWhileDisabled(true) end   -- the tooltip says why
	Widgets.Tooltip.Attach(f.load, View.LoadTip, "BOTTOM")
	f.load:Hide()
	f.panel = ns.GuildPage.Create(f)
	f.panel:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -View.TOOLBAR)
	f.panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.apply = ns.ApplyForm and ns.ApplyForm.Hook(f.panel.applySlot, function() View:Redraw() end)   -- M22.2: Apply
	f.events = CreateFrame("Frame", nil, f)
	f.events:RegisterEvent("PLAYER_TARGET_CHANGED")
	f.events:SetScript("OnEvent", function() View:Redraw() end)
	f:SetScript("OnShow", function() View:Redraw() end)
	f:SetScript("OnHide", function()
		if View.ticker then View.ticker:Cancel() View.ticker = nil end
	end)
	f:SetScript("OnSizeChanged", function() View:Redraw() end)
end

---------------------------------------------------------------------------------------------------------------------
-- The members' read-only page (Q159)
---------------------------------------------------------------------------------------------------------------------
function Member:State()
	local notes = {}
	local t = now()
	local answer
	if demo() then
		answer = PM().Answer(PM().DemoFields(), nil, PM().DEMO_STATS, t, { rp = PM().DEMO_RAIDS, gs = PM().DEMO_NUMBERS })
	else
		local rec = GP():Get()
		if rec and GP():IsPublished() then
			local stats = GP().PartOn(rec, "members") and ns.GuildStats and ns.GuildStats:Current() or nil
			local extra = {
				rp = GP().PartOn(rec, "raids") and ns.RaidProgress and ns.RaidProgress:Current() or nil,
				gs = GP().PartOn(rec, "numbers") and ns.GuildActivity and ns.GuildActivity:Current() or nil,
			}
			answer = GP().Answer(rec, stats, extra)
		end
	end
	add(notes, note("title", "H2", "text-1", L["GPV_TITLE"], 0, "visibility"))
	if not answer then
		add(notes, note("unpublished", "BodyMedium", "text-2", L["GPV_NOT_PUBLISHED"], 8))
		add(notes, note("unpublishedText", "Body", "text-2",
			L[ns.Role and ns.Role:IsOfficer() and "GPV_NOT_PUBLISHED_OFFICER" or "GPV_NOT_PUBLISHED_TEXT"], 4))
		return { notes = notes, lines = {} }
	end
	add(notes, note("text", "Body", "text-2", L["GPV_TEXT"], 6))
	local name = ns.Compat.Guild.GuildName()
	local card = PM().Card(answer, { name = name, faction = PM().Faction(), now = t, offset = PM().LocalOffset(),
		logo = ns.GuildLogo and ns.GuildLogo:Get() or nil })
	local lines = M().Lines(card, answer.p, { now = t, viewer = "member" })
	local view = ns.GuildPageModel.View(card, answer.p, { now = t, viewer = "member" })
	return { notes = notes, card = card, lines = lines, view = view, name = name, answer = answer }
end

function Member:Redraw()
	local f = self.frame
	if not (f and f:IsVisible()) then return end
	local state = self:State()
	self.drawn = state
	f.panel:Draw({ notes = state.notes, view = state.view })
end

function Member.build(f)
	Member.frame = f
	f.panel = ns.GuildPage.Create(f)
	f.panel:SetAllPoints(f)
	f:SetScript("OnShow", function() Member:Redraw() end)
	f:SetScript("OnSizeChanged", function() Member:Redraw() end)
end

---------------------------------------------------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------------------------------------------------
if ns.Shell then
	ns.Shell:RegisterView("discover", { label = L["VIEW_DISCOVER"], order = 70, dest = "guilds", guildless = true,
		visible = View.Visible,
		build = function(f)
			View.build(f)
			View:Redraw()
		end })
	ns.Shell:RegisterView("profile", { label = L["VIEW_GPROFILE"], order = 80, dest = "guild",
		visible = Member.Visible,
		build = function(f)
			Member.build(f)
			Member:Redraw()
		end })
end

if ns.addon then
	ns.addon.DiscoverView = View
	ns.addon.GuildProfileView = Member
	if ns.Bus then
		ns.Bus:On("DISCOVERY_UPDATED", function(request)
			-- a new request opens the page (Q167), once: what it reads of the game later does not. So does a right-click
			-- answered with what had just arrived (`show`, M24.5). *Ask now* of the Apply area (#481) and *Load full
			-- profile* (M24.5) keep the guild shown
			local new = type(request) == "table" and ((request.status == "asking" and not request.paged) or request.show == true)
			if type(request) == "table" then request.show, request.paged = nil, true end
			if new and View.Visible() and not View.loading and not (ns.ApplyModel and ns.ApplyModel.asking) then
				View.opened, View.refused = nil, nil
				if ns.Shell then ns.Shell:OpenView("discover") end
			end
			View:Redraw()
		end)
		ns.Bus:On("DISCOVERED_CHANGED", function() View:Redraw() end)
		ns.Bus:On("GPROFILE_CHANGED", function() Member:Redraw() end)
		ns.Bus:On("GLOGO_CHANGED", function() Member:Redraw() end)   -- the custom logo (#401)
		ns.Bus:On("SETTINGS_CHANGED", function(key)                  -- "Show custom guild logos"
			if key == "logos" then View:Redraw() Member:Redraw() end
		end)
		ns.Bus:On("DEMO_CHANGED", function() Member:Redraw() end)
		ns.Bus:On("GUILD_CHANGED", function()
			View.opened, View.refused, View.loadRequest = nil, nil, nil
			View:Redraw()
			Member:Redraw()
		end)
	end
end
