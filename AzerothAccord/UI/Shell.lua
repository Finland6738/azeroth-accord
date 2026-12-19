-- Shell: the Accord panel, its navigation rail and its pages (SPEC-04 §2-§4, docs/specs/ui-style.md §3, §9.11). Lua 5.1.
--
-- One content frame, shown in one host at a time: the panel of the Accord tab in the guild window (UI/GuildTab.lua) or
-- the standalone window (UI/Window.lua). The host draws what is around it (the window: its panel and title bar; the
-- guild window: a fill of the theme over Blizzard's content area). Navigation has two levels (ui-style §9.11, M13.7):
--   * level 1, the navigation rail at the left: one icon per destination of Shell.DESTINATIONS (Home, Personal, Guild,
--     Groups, Professions, Economy, Builds, Raid, Community, Officers, and Settings at the bottom), 24 pt icons on 56 pt items with
--     the name under the icon (Settings -> "Names in the rail", off by default since 2026-12-01: icons only, 64 wide, a round state
--     layer, the name in a tooltip on the theme's surface in the icon's colour);
--     the active one has its icon filled and in accent-text, with nothing behind it (a background shows only under the
--     mouse); a destination carries the sum of its views' badges. A destination without a visible view has no icon
--     (Officers for a member);
--   * level 2, one row at the top of the content: the destination's name, then one tab (ns.Widgets.Tabs) per page of it.
--     A page is a registered view (Roster, Bank...) or, for a view that has pages of its own (`pages`), one of them
--     (Officers: Inactive, Queue, Timeline...). A destination with one page shows only its name;
--   * at the right of that row: the search box, while the selected view can search, the refresh button of the page
--     (#569, Shell:RefreshPage), the help button, and Pop out in the guild window; there the row ends with the button of
--     the global search (UI/GlobalSearch.lua, #486; in the standalone window it is in the title bar);
--   * the body: the selected view, or a welcome text while no view exists;
--   * in the guild window only, a line under the body with the sync state (the window has it in its title bar).
-- There is no third row: what a view shows inside a page is chosen with filter chips or a "Show" menu.
-- Without a guild (M20.5; SPEC-25 §9.1; SPEC-10 Q127, Q154), with the switch `discovery` on, the panel opens in the
-- standalone window with a reduced rail: Guilds (Discover, Discovered guilds), Personal and Settings (Shell.Guildless).
-- Only a view that says `guildless = true` shows there; the views of the guild never do. Joining a guild brings the
-- usual rail back at the next GUILD_CHANGED; leaving one brings this one.
-- Every colour is a token of UI/Theme.lua, so Theme.Apply repaints the shell without /reload. The views draw with
-- the widget kit: each gets a plain frame that fills the body.
-- The panel holds no protected action, so it opens and closes in combat too (GT-06).
local ADDON_NAME, ns = ...
ns = ns or {}
local Shell = {}
ns.Shell, ns.modules = Shell, ns.modules or {}
ns.modules.Shell = Shell

local L, Widgets, Theme = ns.L, ns.Widgets, ns.Theme
local type, pairs, ipairs, tostring, floor, pcall = type, pairs, ipairs, tostring, math.floor, pcall

Shell.NAME = "AzerothAccordShell"
Shell.PAD = 16            -- between the rail and the row of pages, the body; at the right edge of the host
Shell.TOP = 4             -- above the tab bar
Shell.TAB_BAR = Widgets.TAB_HEIGHT   -- the height of the tabs (48)
Shell.STRIP = 40          -- the Demo strip above the tab bar (demo mode, SPEC-11 §3.1)
Shell.GAP = 12            -- between the tab bar and the body
Shell.FOOTER = 24         -- the sync-state line of the guild window
Shell.SEARCH_WIDTH = { window = 168, tab = 118 }   -- narrower by the refresh button (#569): the tabs keep their room
Shell.STATUS_REFRESH = 30
Shell.REFRESH_EVERY = 10  -- seconds the refresh button waits (loading) after a click that asked the guild (#569)
-- destinations whose pages read only this computer: a refresh asks nobody
Shell.LOCAL_DEST = { personal = true, settings = true }
Shell.RAIL = 80           -- the width of the navigation rail with the names (ui-style §9.11)
Shell.RAIL_NARROW = 64    -- without the names (the default since 2026-12-01, owner): icons only
Shell.RAIL_ROUND = 40     -- the state layer of an item without its name: a circle behind the icon (owner, 2026-12-01)
Shell.RAIL_ITEM = 56      -- the height of one of its items with the names
Shell.RAIL_ITEM_ICONS = 46 -- and without them: the circle of 40 and 6 apart, as the narrow side menu (#393, 2026-12-02)
Shell.RAIL_ICON = 24
Shell.RAIL_ART = 30       -- the Guild Finder artwork of the Guilds destination: a picture reads larger than a glyph (#529)
Shell.RAIL_ART_IDLE = 0.8 -- its opacity while another destination is chosen
Shell.RAIL_TOP = 8        -- above its first item and under its last (Settings)
Shell.RAIL_STATE = { 56, 32 }  -- the state layer of an item (hover, press), a pill behind the icon
Shell.RAIL_ICON_TOP = 8        -- above the icon of an item that shows its name under it
Shell.RAIL_GAP = 9             -- between the guild's destinations and Settings: the divider and 4 above and under it
Shell.RAIL_INSET = 16          -- of the divider from the rail's edges
Shell.RAIL_NAMED_MIN = 42      -- the lowest item that still holds the icon and its name
Shell.TITLE_GAP = 24      -- between the destination's name and its first tab

-- The destinations of the rail (owner, 2026-11-27, ui-style §9.11): id, icon of the atlas, name, order. A new
-- milestone adds pages to one of them, never an icon (a new destination needs the owner's consent).
Shell.DESTINATIONS = {   -- in the owner's order (2026-12-01)
	-- only without a guild (M20.5, Q154): the guilds discovered. Its icon is the owner's Guild Finder artwork (issue #529,
	-- docs/specs/ui-icons.md §5), a picture in its own colours: `icon` stays for the badge's place and the tests
	{ id = "guilds", icon = "groups", art = "guild_finder_64", label = L["NAV_GUILDS"] },
	{ id = "home", icon = "home", label = L["NAV_HOME"] },
	-- the ninth, the owner's (2026-11-28; SPEC-23 §2, Q105), behind the switch `personal`: this account's characters (M19)
	{ id = "personal", icon = "person", label = L["NAV_PERSONAL"] },
	{ id = "guild", icon = "groups", label = L["NAV_GUILD"] },
	{ id = "groups", icon = "calendar_month", label = L["NAV_GROUPS"] },
	{ id = "professions", icon = "construction", label = L["NAV_PROFESSIONS"] },
	{ id = "economy", icon = "account_balance", label = L["NAV_ECONOMY"] },
	-- the tenth, the owner's (2026-11-30; SPEC-24 §2.2), behind the switch `buildkit`; opens on the Builds overview (M18.13)
	{ id = "build", icon = "build", label = L["NAV_BUILD"], start = "build" },
	{ id = "raid", icon = "dragon", label = L["NAV_RAID"] },
	{ id = "community", icon = "celebration", label = L["NAV_COMMUNITY"] },
	{ id = "officers", icon = "shield_person", label = L["NAV_OFFICERS"] },
	{ id = "settings", icon = "settings", label = L["NAV_SETTINGS"], bottom = true },
}

-- The destination of each view of the map; a view may say its own (`dest`). One that says nothing goes to Community.
Shell.VIEW_DEST = {
	actions = "home", news = "home", motd = "home",
	roster = "guild", reputation = "guild", mentors = "guild", addons = "guild", profile = "guild",
	discover = "guilds", discovered = "guilds", applications = "guilds",
	season = "raid", events = "raid", raid = "raid",
	groups = "groups", quests = "groups", rallies = "groups", availability = "groups",
	professions = "professions", orders = "professions", shopping = "professions", levelling = "professions",
	bank = "economy", market = "economy", goals = "economy",
	handbook = "community", polls = "community", kudos = "community", rares = "community", legacy = "community",
	bingo = "community", quiz = "community", santa = "community", builds = "community",
	build = "build", talents = "build", gear = "build", stats = "build", guides = "build",
	characters = "personal", search = "personal", timers = "personal", progress = "personal", overtime = "personal", diary = "personal", todo = "personal", partners = "personal", blacklist = "personal",
	officers = "officers",
	settings = "settings",
}
Shell.DEFAULT_DEST = "community"

-- What each page is for, by the key of its tab: the locale key of the sentence the help button shows.
Shell.PAGE_HELP = {
	["actions:inbox"] = "PAGEHELP_ACTIONS", ["actions:notices"] = "PAGEHELP_NOTICES", news = "PAGEHELP_NEWS",
	motd = "PAGEHELP_MOTD", roster = "PAGEHELP_ROSTER", reputation = "PAGEHELP_REPUTATION",
	mentors = "PAGEHELP_MENTORS", addons = "PAGEHELP_ADDONS", season = "PAGEHELP_SEASON",
	events = "PAGEHELP_EVENTS", raid = "PAGEHELP_RAID", availability = "PAGEHELP_AVAILABILITY",
	["groups:list"] = "PAGEHELP_GROUPS_LIST", ["groups:form"] = "PAGEHELP_GROUPS_FORM",
	["groups:mine"] = "PAGEHELP_GROUPS_MINE", quests = "PAGEHELP_QUESTS", rallies = "PAGEHELP_RALLIES",
	professions = "PAGEHELP_PROFESSIONS", orders = "PAGEHELP_ORDERS", shopping = "PAGEHELP_SHOPPING",
	levelling = "PAGEHELP_LEVELLING", bank = "PAGEHELP_BANK", market = "PAGEHELP_MARKET", goals = "PAGEHELP_GOALS",
	handbook = "PAGEHELP_HANDBOOK", builds = "PAGEHELP_BUILDS", polls = "PAGEHELP_POLLS", kudos = "PAGEHELP_KUDOS",
	legacy = "PAGEHELP_LEGACY", bingo = "PAGEHELP_BINGO", quiz = "PAGEHELP_QUIZ", santa = "PAGEHELP_SANTA",
	rares = "PAGEHELP_RARES", build = "PAGEHELP_BK_BUILDS", talents = "PAGEHELP_BK_TALENTS",
	gear = "PAGEHELP_BK_GEAR", stats = "PAGEHELP_BK_STATS", guides = "PAGEHELP_BK_GUIDES", characters = "PAGEHELP_MYCH", search = "PAGEHELP_ITEMSEARCH", timers = "PAGEHELP_TIMERS", progress = "PAGEHELP_PROGRESS", overtime = "PAGEHELP_OVERTIME", diary = "PAGEHELP_DIARY", todo = "PAGEHELP_TODO", partners = "PAGEHELP_PARTNERS", blacklist = "PAGEHELP_BLACKLIST", ["officers:inactive"] = "PAGEHELP_OFF_INACTIVE",
	["officers:queue"] = "PAGEHELP_OFF_QUEUE", ["officers:timeline"] = "PAGEHELP_OFF_TIMELINE",
	["officers:applications"] = "PAGEHELP_OFF_APPLICATIONS", ["officers:trials"] = "PAGEHELP_OFF_TRIALS", ["officers:profile"] = "PAGEHELP_OFF_PROFILE", ["officers:security"] = "PAGEHELP_OFF_SECURITY",
	["officers:toreview"] = "PAGEHELP_OFF_REVIEW",
	["settings:settings"] = "PAGEHELP_SET_GENERAL",
	["settings:share"] = "PAGEHELP_SET_SHARE", ["settings:community"] = "PAGEHELP_SET_COMMUNITY",
	["settings:info"] = "PAGEHELP_SET_INFO", ["settings:key"] = "PAGEHELP_SET_KEY", ["settings:officerkeys"] = "PAGEHELP_SET_OFFICERKEYS", ["settings:changeover"] = "PAGEHELP_SET_CHANGEOVER",
	discover = "PAGEHELP_DISCOVER", discovered = "PAGEHELP_DISCOVERED", profile = "PAGEHELP_GPROFILE",
	applications = "PAGEHELP_APPLICATIONS",
}

-- The icon of each page's tab, by its key ("view", or "view:page"): the same picture as the module's notices where it
-- has one (UI/Toast.lua). The tabs drop their icons before they go behind More (Widgets.Tabs). A page without an
-- entry has no icon.
Shell.PAGE_ICONS = {
	["actions:inbox"] = "checklist", ["actions:notices"] = "notifications", news = "campaign", motd = "history",
	roster = "list", reputation = "favorite", mentors = "school", addons = "extension",
	season = "emoji_events", events = "calendar_month", raid = "dragon", availability = "schedule",
	["groups:list"] = "group_eye", ["groups:form"] = "group_add", ["groups:mine"] = "group", quests = "explore",
	rallies = "location_on",
	professions = "list_alt", orders = "handyman", shopping = "shopping_cart", levelling = "trending_up",
	bank = "account_balance", market = "storefront", goals = "flag",
	handbook = "menu_book", builds = "account_tree", polls = "ballot", kudos = "volunteer_activism", legacy = "crown",
	bingo = "grid_view", quiz = "quiz", santa = "redeem", rares = "visibility",
	build = "build", talents = "park", gear = "apparel", stats = "analytics", guides = "school",
	characters = "person", search = "inventory_2", timers = "schedule", progress = "trending_up", overtime = "show_chart", diary = "history", todo = "checklist", partners = "hub", blacklist = "block",
	["officers:inactive"] = "person_off", ["officers:queue"] = "pending_actions", ["officers:timeline"] = "timeline",
	["officers:applications"] = "assignment", ["officers:trials"] = "hourglass_top", ["officers:profile"] = "workspace_premium", ["officers:security"] = "security", ["officers:toreview"] = "difference",
	["settings:settings"] = "tune", ["settings:share"] = "share", ["settings:community"] = "celebration",
	["settings:info"] = "info", ["settings:key"] = "key", ["settings:officerkeys"] = "key", ["settings:changeover"] = "upload",
	discover = "person_search", discovered = "list", profile = "workspace_premium", applications = "assignment",
}

-- The sets each page shows, by the key of its tab or by its view (SPEC-28 §5, SYN-21, SYN-22; M25.7): opening the page
-- asks the guild for them (Sync:Want), and the page says it is loading while they come (Shell.PageLoading). The level
-- "always" (Sync.ALWAYS) syncs by itself; a page without an entry reads only that, this computer or short-lived sets.
Shell.PAGE_SETS = {
	roster = { "contacts", "coplay", "likes" }, reputation = { "likes" }, mentors = { "mentor" },
	addons = { "addons", "addonpins" }, profile = { "gprofile", "glogo", "gstats", "gcat" },
	season = { "season" }, events = { "raidev", "season" }, raid = { "raidev", "season", "avail" },
	availability = { "avail" }, quests = { "quests" },
	professions = { "recipes", "recipecat" }, orders = { "orders", "recipecat" }, shopping = { "orders", "wish", "recipecat" },
	levelling = { "recipes" }, bank = { "bank", "bankreq" }, market = { "auction", "board" }, goals = { "goals" },
	handbook = { "handbook" }, polls = { "polls", "ballots" }, kudos = { "likes" }, legacy = { "legacy" },
	bingo = { "bingo" }, quiz = { "quiz" }, santa = { "santa" }, builds = { "builds" },
	build = { "builds", "buildkit" }, talents = { "builds" }, gear = { "buildkit" }, stats = { "buildkit" },
	guides = { "buildkit" },
}

-- Keys of before that open a page which moved (SPEC-24 §2.1): used when the old view does not show and the new one does.
Shell.ALIASES = { builds = "talents", ["community:builds"] = "talents" }

Shell.views = {}        -- id -> { id, label, order, dest, build(frame), frame, search, onSearch(text), badge(), pages... }
Shell.pageOf = {}       -- view id -> the page shown last of a view with pages
Shell.destLast = {}     -- destination id -> the key of its page shown last
Shell.host = nil        -- the host the content is in now: { frame, mode = "tab" | "window", name, onLeave, onStatus }

---------------------------------------------------------------------------------------------------------------------
-- Views
---------------------------------------------------------------------------------------------------------------------
-- A view registers itself: def = { label, order, build(frame) -> nil, search = bool, onSearch(text), badge() -> n,
-- visible() -> bool (a view without it always shows; one that says no has no tab and cannot be selected), dest (the
-- destination, default Shell.VIEW_DEST), pageLabel (its tab's text when not `label`), onRefresh() (what the refresh button
-- asks for beyond the sync), redraw() (how it redraws; without it the OnShow script of its frame runs) }. A view with pages of its own
-- adds pages() -> { { id, label } } (the visible ones, in order), showPage(id) (shows that page; the view then calls
-- Shell:PageShown) and page() -> id (the one it shows), and may add pageBadge(id) -> n. Each page gets a tab.
function Shell:RegisterView(id, def)
	if type(id) ~= "string" or type(def) ~= "table" or type(def.build) ~= "function" then return false end
	def.id = id
	def.order = def.order or 100
	self.views[id] = def
	if self.content then self:Refresh() end
	return true
end

-- The number a badge function gives (0 when it has none or raises).
local function count(fn, ...)
	if type(fn) ~= "function" then return 0 end
	local ok, n = pcall(fn, ...)
	if not ok or type(n) ~= "number" or n <= 0 then return 0 end
	return floor(n)
end

local function countText(n) if n <= 0 then return nil end return n > 99 and "99+" or tostring(n) end

-- The count on a view's tab: the number its `badge` function gives when above 0 ("99+" from 100), else nil (no badge).
function Shell.BadgeText(view)
	if type(view) ~= "table" then return nil end
	return countText(count(view.badge))
end

-- Puts the counts on the rail and on the tabs again (a badge changed: Data/BankInbox.lua calls this).
function Shell:UpdateBadges()
	local content = self.content
	if not content then return end
	local sums = {}
	for _, view in pairs(self.views) do
		if Shell.Visible(view) then
			local d = Shell.DestOf(view)
			sums[d] = (sums[d] or 0) + count(view.badge)
		end
	end
	if content.rail then
		for id, item in pairs(content.rail.items) do item:SetCount(countText(sums[id] or 0)) end
	end
	local tabs = content.tabs
	if not tabs or not content.pageList then return end
	for _, p in ipairs(content.pageList) do
		if tabs.buttons[p.key] then
			local view = self.views[p.view]
			local n = p.page and count(view and view.pageBadge, p.page) or count(view and view.badge)
			tabs:SetBadge(p.key, countText(n))
		end
	end
end

local function inGuild()
	return ns.Role and ns.Role:InGuild()
end

-- true while the panel is the guild-less home (SPEC-25 §9.1): no guild, and the switch `discovery` on.
function Shell.Guildless()
	return not inGuild() and ns.Features ~= nil and ns.Features.On("discovery") == true
end

-- true when the view may show now. Without a guild only the views that say `guildless` may.
function Shell.Visible(view)
	if not view then return false end
	if view.guildless ~= true and Shell.Guildless() then return false end
	if type(view.visible) ~= "function" then return true end
	local ok, yes = pcall(view.visible)
	return ok and yes == true
end

function Shell:ViewList()
	local list = {}
	for _, v in pairs(self.views) do if Shell.Visible(v) then list[#list + 1] = v end end
	table.sort(list, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.id < b.id
	end)
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Destinations and pages
---------------------------------------------------------------------------------------------------------------------
local DEST = {}
for i, d in ipairs(Shell.DESTINATIONS) do d.order = i DEST[d.id] = d end

function Shell.Destination(id) return DEST[id] end

function Shell.DestOf(view)
	local d = type(view) == "table" and (view.dest or Shell.VIEW_DEST[view.id]) or nil
	return DEST[d] and d or Shell.DEFAULT_DEST
end

-- The pages of a view that has some ({ { id, label } }), else nil.
function Shell.PagesOf(view)
	if type(view) ~= "table" or type(view.pages) ~= "function" then return nil end
	local ok, list = pcall(view.pages)
	if not ok or type(list) ~= "table" or #list == 0 then return nil end
	return list
end

-- "officers:queue" -> "officers", "queue"; "roster" -> "roster", nil.
function Shell.SplitKey(key)
	if type(key) ~= "string" then return nil, nil end
	local id, page = key:match("^([^:]+):(.+)$")
	if id then return id, page end
	return key, nil
end

local function hasPage(view, page)
	for _, p in ipairs(Shell.PagesOf(view) or {}) do if p.id == page then return true end end
	return false
end

-- The page a view with pages shows: the one chosen last (a tab, or the view itself through Shell:PageShown), else the
-- one the view says, else its first.
function Shell:CurrentPage(view)
	local pages = Shell.PagesOf(view)
	if not pages then return nil end
	if hasPage(view, self.pageOf[view.id]) then return self.pageOf[view.id] end
	local now = type(view.page) == "function" and select(2, pcall(view.page)) or nil
	if hasPage(view, now) then return now end
	return pages[1].id
end

-- The key of the tab of a view: its id, or "id:page" for a view with pages.
function Shell:KeyOf(id)
	local view = self.views[id]
	local page = view and self:CurrentPage(view)
	return page and (id .. ":" .. page) or id
end

-- The tabs of destination `dest`: { { key, view, page?, text } } in order.
function Shell:PageList(dest)
	local list = {}
	for _, v in ipairs(self:ViewList()) do
		if Shell.DestOf(v) == dest then
			local pages = Shell.PagesOf(v)
			if pages then
				for _, p in ipairs(pages) do
					list[#list + 1] = { key = v.id .. ":" .. p.id, view = v.id, page = p.id, text = p.label or p.id }
				end
			else
				list[#list + 1] = { key = v.id, view = v.id, text = v.pageLabel or v.label or v.id }
			end
		end
	end
	return list
end

-- The destinations that have a visible view, in the order of the rail.
function Shell:DestList()
	local has = {}
	for _, v in pairs(self.views) do if Shell.Visible(v) then has[Shell.DestOf(v)] = true end end
	local list = {}
	for _, d in ipairs(Shell.DESTINATIONS) do if has[d.id] then list[#list + 1] = d end end
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Sync state ("3 guildmates with Accord online · updated 2 min ago")
---------------------------------------------------------------------------------------------------------------------
function Shell.Ago(seconds) return ns.Provenance.AgeText(seconds) end   -- one scale for every age (SPEC-11 §1.2)

-- The sets of the page on screen (Shell.PAGE_SETS), or nil.
function Shell:PageSets()
	if not self.selected then return nil end
	return Shell.PAGE_SETS[self:KeyOf(self.selected)] or Shell.PAGE_SETS[self.selected]
end

-- true while the page on screen waits for the records of its sets from the guild (SPEC-28 SYN-21): it shows what it has
-- meanwhile, and the sync state and its refresh button say it is loading.
function Shell.PageLoading()
	if (ns.Demo and ns.Demo:IsActive()) or Shell.Guildless() then return false end
	local sets = Shell:PageSets()
	return sets ~= nil and ns.Sync ~= nil and ns.Sync.Loading ~= nil and ns.Sync:Loading(sets) == true
end

-- The page on screen opened: the guild is asked for its sets (Sync:Want, once per set and session), and its loading
-- state is shown.
function Shell:WantPage()
	local sets = self:PageSets()
	if sets and not (ns.Demo and ns.Demo:IsActive()) and ns.Sync and ns.Sync.Want then ns.Sync:Want(sets) end
	self:UpdateLoading()
end

function Shell.StatusText()
	if ns.Demo and ns.Demo:IsActive() then return L["DEMO_STATUS"] end   -- the sync state means nothing in the demo
	if Shell.Guildless() then return L["GUILDLESS_STATUS"] end            -- no guild, nothing to sync
	local status = ns.Sync and ns.Sync.Status and ns.Sync:Status() or { peers = 0 }
	local peers = L["STATUS_PEERS"]:format(status.peers or 0)
	if status.paused then return peers .. " · " .. L["STATUS_PAUSED"] end   -- in an instance (SPEC-02 §4.8)
	if Shell.PageLoading() then return peers .. " · " .. L["STATUS_LOADING_PAGE"] end   -- SYN-21
	if not status.lastReceived then return peers .. " · " .. L["STATUS_NEVER"] end
	local now = ns.Compat and ns.Compat.ServerTime() or time()
	return peers .. " · " .. L["STATUS_UPDATED"]:format(Shell.Ago(now - status.lastReceived))
end

---------------------------------------------------------------------------------------------------------------------
-- The content frame
---------------------------------------------------------------------------------------------------------------------
local function buildBar(content)
	local bar = CreateFrame("Frame", nil, content)
	bar:SetHeight(Shell.TAB_BAR)
	-- the destination's name at the start of the row (ui-style §9.11), and the divider under the whole row
	bar.title = Theme.NewText(bar, "TitleLarge", "text-1")
	bar.title:SetPoint("LEFT", bar, "LEFT", 0, 0)
	bar.title:SetJustifyH("LEFT")
	bar.line = bar:CreateTexture(nil, "BORDER")
	Theme.Fill(bar.line, "border")
	bar.line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
	bar.line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
	bar.line:SetHeight(Theme.Px(1))
	-- the search box: the Widgets field is `searchField`; `search` is its edit box, where the views and the tests type
	bar.searchField = Widgets.EditBox(bar, { width = Shell.SEARCH_WIDTH.window, dense = true, placeholder = L["SEARCH_PLACEHOLDER"],
		search = true, clearLabel = L["SEARCH_CLEAR"],
		onChange = function(text, user) Shell:SearchEdited(text or "", user) end })
	bar.search = bar.searchField.edit
	-- an icon alone (usability pass, 2026-11-30): it leaves the narrow row to the tabs; the name is in the tooltip
	bar.popOut = Widgets.IconButton(bar, { icon = ns.Assets.ActionIcon("POP_OUT"), dense = true, onClick = function() Shell:PopOut() end })
	-- the guild window has no title bar: Send feedback ends the row there (in the window it is in the title bar)
	bar.feedback = ns.Feedback.Button(bar)
	bar.feedback:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	bar.language = ns.Feedback.LanguageButton(bar)   -- the globe, left of the bug (M23.6b)
	bar.language:SetPoint("RIGHT", bar.feedback, "LEFT", -4, 0)
	-- search the whole addon (#486), left of the globe; in the window it is in the title bar
	bar.find = Widgets.IconButton(bar, { icon = ns.Assets.ActionIcon("GSK_BUTTON"), dense = true,
		onClick = function() if ns.GlobalSearchView then ns.GlobalSearchView:Toggle() end end })
	bar.find:SetPoint("RIGHT", bar.language, "LEFT", -4, 0)
	if Widgets.Tooltip then Widgets.Tooltip.Attach(bar.find, { L["GSK_TITLE"], L["GSK_TIP"] }, "BOTTOM") end
	bar.popOut:SetPoint("RIGHT", bar.find, "LEFT", -8, 0)
	if Widgets.Tooltip then Widgets.Tooltip.Attach(bar.popOut, { L["POP_OUT"], L["POP_OUT_TIP"] }, "BOTTOM") end
	-- read the page again, asking the guild at once (#569)
	bar.refresh = Widgets.IconButton(bar, { icon = ns.Assets.ActionIcon("PAGE_REFRESH"), dense = true,
		onClick = function() Shell:RefreshPage() end })
	if bar.refresh.SetMotionScriptsWhileDisabled then bar.refresh:SetMotionScriptsWhileDisabled(true) end
	if Widgets.Tooltip then
		Widgets.Tooltip.Attach(bar.refresh, function()
			return { L["PAGE_REFRESH"], L[Shell.refreshing and "PAGE_REFRESH_WAIT"
				or (Shell.loading and "PAGE_LOADING_TIP" or "PAGE_REFRESH_TIP")] }
		end, "BOTTOM")
	end
	-- "what is this page": its sentence under the mouse, and on a click
	bar.help = Widgets.IconButton(bar, { icon = "help", dense = true, onClick = function(b)
		local lines = Shell:HelpLines()
		if lines and Widgets.Tooltip then Widgets.Tooltip.Show(b, lines, "BOTTOM") end
	end })
	-- at the end of the row on every page, with or without a search box (#381): layout() anchors it, and the search box
	-- to its left
	if Widgets.Tooltip then Widgets.Tooltip.Attach(bar.help, function() return Shell:HelpLines() end, "BOTTOM") end
	content.bar = bar
end

---------------------------------------------------------------------------------------------------------------------
-- The navigation rail (ui-style §9.11; M3 navigation rail, icons and their names)
---------------------------------------------------------------------------------------------------------------------
-- true while the rail writes the name under each icon (Settings -> Appearance, off by default).
function Shell.RailLabels()
	return ns.Config ~= nil and ns.Config.db ~= nil and ns.Config:Get("account.settings.railLabels") == true
end

-- The width of the rail now: narrower without the names.
function Shell.RailWidth() return Shell.RailLabels() and Shell.RAIL or Shell.RAIL_NARROW end

local function newRailItem(rail, dest)
	local item = CreateFrame("Button", nil, rail)
	item:SetSize(Shell.RAIL, Shell.RAIL_ITEM)
	item.id, item.name, item.iconName = dest.id, dest.label or dest.id, dest.icon
	-- the only background of an item: the state layer under the mouse (hover, press), in the colour of the icon; the
	-- active destination has none of its own (ui-style §9.11, owner, 2026-11-27)
	local hit = CreateFrame("Frame", nil, item)
	hit:SetSize(Shell.RAIL_STATE[1], Shell.RAIL_STATE[2])
	hit:SetPoint("CENTER", item, "CENTER", 0, 0)
	item.over = Widgets.TrackState(item, Widgets.StateLayer(item, "text-2", { shape = "full", anchor = hit, layer = "BORDER" }))
	item.icon = Widgets.Icon(item, dest.icon, Shell.RAIL_ICON, "text-2", "ARTWORK")
	item.icon:SetPoint("CENTER", item, "CENTER", 0, 0)
	if dest.art and ns.Assets.logos[dest.art] then
		-- a picture instead of the glyph (the Guilds destination, issue #529): never tinted; the glyph keeps the place
		item.art = item:CreateTexture(nil, "ARTWORK")
		item.art:SetTexture(ns.Assets.logos[dest.art].path)
		item.art:SetSize(Shell.RAIL_ART, Shell.RAIL_ART)
		item.art:SetPoint("CENTER", item.icon, "CENTER", 0, 0)
		item.icon:Hide()
	end
	item.text = Theme.NewText(item, "label-medium", "text-2")
	item.text:SetJustifyH("CENTER")
	if item.text.SetWordWrap then item.text:SetWordWrap(false) end
	item.text:SetText(item.name)
	-- with the name the icon sits at the top of the item and the state layer behind it; without, both in the middle
	-- an item lower than RAIL_ITEM (a short rail) draws the icon and the name closer, the state layer in its middle
	function item:SetLabelled(on, height)
		on = on and true or false
		height = height or Shell.RAIL_ITEM
		local short = height < Shell.RAIL_ITEM
		self:SetHeight(height)
		if on then hit:SetSize(Shell.RAIL_STATE[1], math.min(Shell.RAIL_STATE[2], height))
		else
			local d = math.min(Shell.RAIL_ROUND, height)
			hit:SetSize(d, d)   -- a circle: the state layer's shape is "full"
		end
		self.text:ClearAllPoints()
		self.text:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 2, short and 1 or 4)
		self.text:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -2, short and 1 or 4)
		self.labelled = on
		self.text:SetShown(on)
		hit:ClearAllPoints()
		self.icon:ClearAllPoints()
		if on then
			local top = math.max(1, math.min(Shell.RAIL_ICON_TOP, height - 48))
			self.icon:SetPoint("TOP", self, "TOP", 0, -top)
			hit:SetPoint("CENTER", short and self or self.icon, "CENTER", 0, 0)
		else
			self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
			hit:SetPoint("CENTER", self, "CENTER", 0, 0)
		end
	end
	function item:SetActive(on)
		on = on and true or false
		self.active = on
		ns.Assets.SetIcon(self.icon, self.iconName, on)
		Theme.Tint(self.icon, on and "accent-text" or "text-2")
		if self.art then self.art:SetAlpha(on and 1 or Shell.RAIL_ART_IDLE) end   -- the picture keeps its colours
		Theme.Text(self.text, on and "accent-text" or "text-2")
		Widgets.SetStateColor(self.over, on and "accent-text" or "text-2")
	end
	-- an item hidden under the mouse (the window closes) gets no OnLeave: it comes back without the layer
	item:HookScript("OnHide", function(self)
		self.hot, self.pressed = false, false
		Widgets.SetState(self.over, nil)
	end)
	-- the M3 badge: the count at the top right of the icon (the err badge of the kit)
	function item:SetCount(text)
		if not text then
			if self.badge then self.badge:Hide() end
			return
		end
		if not self.badge then
			self.badge = Widgets.Badge(self, text)
			self.badge:SetFrameLevel((self:GetFrameLevel() or 1) + 3)
			self.badge:SetPoint("BOTTOMLEFT", self.icon, "TOPRIGHT", -10, -8)
		else
			self.badge:SetBadge(text)
		end
		self.badge:Show()
	end
	-- the tooltip names an item that shows no name
	if Widgets.Tooltip then
		-- on the theme's surface, the name in the colour of the icon: accent while active (owner, 2026-12-01)
		Widgets.Tooltip.Attach(item, function(self)
			if self.labelled then return nil end
			return { { text = self.name, token = self.active and "accent-text" or "text-2" } }
		end, "RIGHT")
	end
	item:SetScript("OnClick", function(self) Shell:SelectDest(self.id, true) end)
	item:SetLabelled(Shell.RailLabels())
	item:SetActive(false)
	return item
end

local function buildRail(content)
	local rail = CreateFrame("Frame", nil, content)
	rail:SetWidth(Shell.RAIL)
	rail.line = rail:CreateTexture(nil, "BORDER")
	Theme.Fill(rail.line, "border-subtle")
	rail.line:SetPoint("TOPRIGHT", rail, "TOPRIGHT", 0, 0)
	rail.line:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", 0, 0)
	rail.line:SetWidth(Theme.Px(1))
	-- between the guild's destinations and Settings (ui-style §9.6, §9.11)
	rail.divider = rail:CreateTexture(nil, "BORDER")
	Theme.Fill(rail.divider, "border")
	rail.divider:SetHeight(Theme.Px(1))
	rail.divider:Hide()
	rail.items = {}
	for _, d in ipairs(Shell.DESTINATIONS) do rail.items[d.id] = newRailItem(rail, d) end
	content.rail = rail
end

-- The height of the rail's items when `n` of them share a rail `height` tall: RAIL_ITEM with the names (`labelled`,
-- by default the setting), RAIL_ITEM_ICONS with the icons alone (#393), less when they do not fit (the smallest window,
-- the guild window). A height not known yet (0) leaves them whole.
function Shell.RailItemHeight(height, n, labelled)
	if labelled == nil then labelled = Shell.RailLabels() end
	local whole = labelled and Shell.RAIL_ITEM or Shell.RAIL_ITEM_ICONS
	if not height or height <= 0 or n <= 0 then return whole end
	return math.min(whole, floor((height - 2 * Shell.RAIL_TOP - Shell.RAIL_GAP) / n))
end

-- Shows the icons of the destinations that have a visible view: from the top, a divider and Settings at the bottom.
local function layoutRail(content, list)
	local rail = content.rail
	local width = Shell.RailWidth()
	rail:SetWidth(width)
	local shown = {}
	for _, d in ipairs(list) do shown[d.id] = d end
	local height = Shell.RailItemHeight(rail:GetHeight(), #list)
	-- too low for the names: icons alone, the name in the tooltip
	local named = Shell.RailLabels() and height >= Shell.RAIL_NAMED_MIN
	local y, above, bottom = -Shell.RAIL_TOP, false, false
	rail.order = {}
	for _, d in ipairs(Shell.DESTINATIONS) do
		local item = rail.items[d.id]
		item:SetWidth(width)
		item:SetLabelled(named, height)
		item:ClearAllPoints()
		item:SetShown(shown[d.id] ~= nil)
		if shown[d.id] then
			if d.bottom then
				item:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, Shell.RAIL_TOP)
				bottom = true
			else
				item:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, y)
				y = y - height
				above = true
			end
			rail.order[#rail.order + 1] = d.id
		end
	end
	local line = Shell.RAIL_TOP + height + floor(Shell.RAIL_GAP / 2)
	rail.divider:ClearAllPoints()
	rail.divider:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", Shell.RAIL_INSET, line)
	rail.divider:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", -Shell.RAIL_INSET, line)
	rail.divider:SetShown(above and bottom)
end

-- The strip of demo mode, over the row of pages: the warning colour, what the mode does and the way out.
local function buildStrip(content)
	local strip = CreateFrame("Frame", nil, content)
	strip:SetHeight(Shell.STRIP)
	strip.fill = strip:CreateTexture(nil, "BACKGROUND")
	Theme.Fill(strip.fill, "warn", 0.16)
	strip.fill:SetAllPoints(strip)
	strip.line = strip:CreateTexture(nil, "BORDER")
	Theme.Fill(strip.line, "warn")
	strip.line:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, 0)
	strip.line:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, 0)
	strip.line:SetHeight(Theme.Px(1))
	strip.exit = Widgets.Button(strip, { icon = ns.Assets.ActionIcon("DEMO_EXIT"), text = L["DEMO_EXIT"], style = "outlined", height = Widgets.HEIGHT.small,
		onClick = function() if ns.Demo then ns.Demo:Exit() end end })
	strip.exit:SetPoint("RIGHT", strip, "RIGHT", -6, 0)
	strip.text = Theme.NewText(strip, "Body", "warn")
	strip.text:SetPoint("LEFT", strip, "LEFT", 10, 0)
	strip.text:SetPoint("RIGHT", strip.exit, "LEFT", -8, 0)
	strip.text:SetJustifyH("LEFT")
	strip.text:SetText(L["DEMO_STRIP"])
	content.strip = strip
	return strip
end

-- The left edge of what lies right of the rail.
local function leftEdge() return Shell.RailWidth() + Shell.PAD end

-- The strip shows while demo mode is on, and the row of pages moves down under it.
local function layoutDemo(content)
	local on = ns.Demo ~= nil and ns.Demo:IsActive()
	if on and not content.strip then buildStrip(content) end
	if content.strip then
		content.strip:SetShown(on)
		content.strip:ClearAllPoints()
		content.strip:SetPoint("TOPLEFT", content, "TOPLEFT", leftEdge(), -Shell.TOP)
		content.strip:SetPoint("TOPRIGHT", content, "TOPRIGHT", -Shell.PAD, -Shell.TOP)
	end
	local top = Shell.TOP + (on and (Shell.STRIP + 4) or 0)
	local bar = content.bar
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", content, "TOPLEFT", leftEdge(), -top)
	bar:SetPoint("TOPRIGHT", content, "TOPRIGHT", -Shell.PAD, -top)
end

local function buildFooter(content)
	local footer = CreateFrame("Frame", nil, content)
	footer:SetHeight(Shell.FOOTER)
	footer:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", Shell.PAD, 0)
	footer:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -Shell.PAD, 0)
	footer.line = footer:CreateTexture(nil, "BORDER")
	Theme.Fill(footer.line, "border-subtle")
	footer.line:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
	footer.line:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
	footer.line:SetHeight(Theme.Px(1))
	content.status = Theme.NewText(footer, "MonoSmall", "text-3")
	content.status:SetPoint("RIGHT", footer, "RIGHT", 0, -1)
	content.status:SetJustifyH("RIGHT")
	content.footer = footer
end

local function buildBody(content)
	local body = CreateFrame("Frame", nil, content)
	content.body = body
	local empty = CreateFrame("Frame", nil, body)
	empty:SetAllPoints(body)
	empty.icon = empty:CreateTexture(nil, "ARTWORK")
	empty.icon:SetSize(56, 56)
	empty.icon:SetPoint("TOP", empty, "TOP", 0, -40)
	empty.icon:SetTexture(ns.Assets.logos.logo_64.path)
	empty.title = Theme.NewText(empty, "H2", "text-1")
	empty.title:SetJustifyH("CENTER")
	empty.title:SetPoint("TOP", empty.icon, "BOTTOM", 0, -12)
	empty.title:SetText(L["EMPTY_TITLE"])
	empty.text = Theme.NewText(empty, "Body", "text-2")
	empty.text:SetJustifyH("CENTER")
	empty.text:SetPoint("TOP", empty.title, "BOTTOM", 0, -10)
	empty.text:SetWidth(380)
	empty.text:SetText(L["EMPTY_TEXT"])
	content.empty = empty
end

function Shell:Content()
	if self.content then return self.content end
	local content = CreateFrame("Frame", Shell.NAME, UIParent)
	content:Hide()
	buildRail(content)
	buildBar(content)
	buildFooter(content)
	buildBody(content)
	content.tabsCache = {}
	-- a resized window gives the rail another height
	content.rail:SetScript("OnSizeChanged", function() layoutRail(content, Shell:DestList()) end)
	content:SetScript("OnShow", function() Shell:StartStatus() Shell:Refresh() end)
	content:SetScript("OnHide", function()
		Shell:StopStatus()
		if ns.GlobalSearchView then ns.GlobalSearchView:Close() end
	end)
	self.content = content
	return content
end

-- The row of tabs for the pages in `list` (one destination). Widgets.Tabs takes its tabs when it is made, so each set of
-- pages has its own bar, kept and shown again when the destination comes back (a view that registers later or a changed
-- label makes a new one). A click on a tab goes through Shell:Select with `retry`, so a click on the tab of a view that
-- failed builds it again (the bar itself does not call back for the active tab).
local function tabsKey(list)
	local parts = {}
	for i, p in ipairs(list) do parts[i] = p.key .. "=" .. tostring(p.text) end
	return table.concat(parts, "\n")
end

local function buildTabs(content, list)
	local key = tabsKey(list)
	if content.tabs and content.tabsKey == key then return content.tabs end
	if content.tabs then content.tabs:Hide() end
	local tabs = content.tabsCache[key]
	if not tabs then
		local defs = {}
		for i, p in ipairs(list) do defs[i] = { id = p.key, text = p.text, icon = Shell.PAGE_ICONS[p.key] } end
		tabs = Widgets.Tabs(content.bar, defs, nil, { moreText = L["TABS_MORE"], newText = L["TAB_NEW"] })
		tabs:SetPoint("BOTTOMLEFT", content.bar, "BOTTOMLEFT", 0, 0)
		tabs:SetPoint("BOTTOMRIGHT", content.bar, "BOTTOMRIGHT", 0, 0)
		for id, b in pairs(tabs.buttons) do
			b:HookScript("OnClick", function() Shell:Select(id, true) end)
		end
		content.tabsCache[key] = tabs
	end
	content.tabs, content.tabsKey = tabs, key
	-- the search box and Pop out lie over the right end of the row (its line runs under them)
	local level = (tabs:GetFrameLevel() or 1) + 2
	content.bar.searchField:SetFrameLevel(level)
	content.bar.popOut:SetFrameLevel(level)
	content.bar.help:SetFrameLevel(level)
	content.bar.refresh:SetFrameLevel(level)
	content.bar.feedback:SetFrameLevel(level)
	content.bar.language:SetFrameLevel(level)
	content.bar.find:SetFrameLevel(level)
	return tabs
end

-- What depends on the host: Pop out, Send feedback and the footer only in the guild window, the width of the search
-- box, the rail, the body.
local function layout(content, mode)
	layoutDemo(content)
	local bar, tab = content.bar, mode == "tab"
	bar.popOut:SetShown(tab)
	bar.feedback:SetShown(tab)
	bar.language:SetShown(tab)
	bar.find:SetShown(tab)
	local field = bar.searchField
	field:SetWidth(Shell.SEARCH_WIDTH[tab and "tab" or "window"])
	-- the help button ends the row (#381): at the right edge in the window, left of Pop out in the guild window (whose
	-- feedback and language buttons keep the end); the search box left of it. A hidden help button keeps its place, so
	-- the search box never moves from one page to the next.
	bar.help:ClearAllPoints()
	if tab then bar.help:SetPoint("RIGHT", bar.popOut, "LEFT", -8, 0)
	else bar.help:SetPoint("RIGHT", bar, "RIGHT", 0, 0) end
	bar.refresh:ClearAllPoints()
	bar.refresh:SetPoint("RIGHT", bar.help, "LEFT", 0, 0)
	field:ClearAllPoints()
	field:SetPoint("RIGHT", bar.refresh, "LEFT", -4, 0)
	content.footer:SetShown(tab)
	local rail = content.rail
	rail:ClearAllPoints()
	rail:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
	if tab then rail:SetPoint("BOTTOMLEFT", content.footer, "TOPLEFT", -Shell.PAD, 0)
	else rail:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 0, 0) end
	local body = content.body
	body:ClearAllPoints()
	body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -Shell.GAP)
	local foot = content.statesHeight or 0   -- the line of UI/RecordState.lua, when there is something to say
	if tab then body:SetPoint("BOTTOMRIGHT", content.footer, "TOPRIGHT", 0, 4 + foot)
	else body:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -Shell.PAD, Shell.PAD + foot) end
	content.mode = tab and "tab" or "window"
end

-- The room the tabs leave at the right of the row: the search box (also while the selected view has none, so that the
-- tabs do not move from one page to the next) and, in the guild window, Pop out, the global search, the language menu
-- and Send feedback.
function Shell.TabReserve(content)
	local tab = content.mode == "tab"
	local reserve = Shell.SEARCH_WIDTH[tab and "tab" or "window"] + 8 + (content.bar.help:GetWidth() or 0) + 4 + (content.bar.refresh:GetWidth() or 0)
	if tab then
		reserve = reserve + (content.bar.popOut:GetWidth() or 0) + 8 + (content.bar.feedback:GetWidth() or 0) + 4 + (content.bar.language:GetWidth() or 0) + 8
			+ (content.bar.find:GetWidth() or 0) + 4
	end
	return reserve
end

---------------------------------------------------------------------------------------------------------------------
-- Refresh, selection, search
---------------------------------------------------------------------------------------------------------------------
-- The view to show when none is chosen: the one remembered (char.ui.lastView: a view id, or "id:page" since M13.7),
-- else the first page of the first destination.
function Shell:DefaultKey()
	local last = self:Resolve(ns.Config and ns.Config:Get("char.ui.lastView"))
	local id, page = Shell.SplitKey(last)
	if id and Shell.Visible(self.views[id]) then
		if page and hasPage(self.views[id], page) then self.pageOf[id] = page end
		return id
	end
	local dests = self:DestList()
	local first = dests[1] and self:PageList(dests[1].id)[1]
	if first and first.page then self.pageOf[first.view] = first.page end
	return first and first.view or nil
end

-- The row of the selected view's destination: its name, and its tabs when it has more than one page.
local function showRow(self, content)
	local view = self.selected and self.views[self.selected]
	local dest = view and Shell.DestOf(view)
	local d = DEST[dest]
	content.dest = dest
	content.bar.title:SetText(d and d.label or "")
	local list = dest and self:PageList(dest) or {}
	content.pageList = list
	if #list > 1 then
		local tabs = buildTabs(content, list)
		tabs:ClearAllPoints()
		tabs:SetPoint("BOTTOMLEFT", content.bar, "BOTTOMLEFT", (content.bar.title:GetStringWidth() or 0) + Shell.TITLE_GAP, 0)
		tabs:SetPoint("BOTTOMRIGHT", content.bar, "BOTTOMRIGHT", 0, 0)
		tabs:Show()
		tabs:SetReserve(Shell.TabReserve(content))
		tabs:Select(self:KeyOf(self.selected))
	elseif content.tabs then
		content.tabs:Hide()
		content.tabs, content.tabsKey = nil, nil
	end
	for id, item in pairs(content.rail.items) do item:SetActive(id == dest) end
	if dest then self.destLast[dest] = self:KeyOf(self.selected) end
	-- sync levels (M25.7): the page on screen asks the guild for its sets, and says while it waits for them
	if self.selected and content:IsVisible() then self:WantPage() end
	-- the "new" dot of the pages never opened (Data/FirstRun.lua): the page on screen is opened now
	local first = ns.FirstRun
	if not first then return end
	if self.selected and content:IsVisible() then first:Seen(self:KeyOf(self.selected)) end
	if content.tabs and #list > 1 then
		for _, p in ipairs(list) do content.tabs:SetNew(p.key, first:IsNew(p.key)) end
	end
end

function Shell:Refresh()
	local content = self.content
	if not content then return end
	layout(content, self.host and self.host.mode or "window")
	layoutRail(content, self:DestList())
	local list = self:ViewList()
	if #list == 0 then
		if content.tabs then content.tabs:Hide() end
		content.tabs, content.tabsKey, content.pageList = nil, nil, nil
		content.bar.title:SetText("")
		for _, item in pairs(content.rail.items) do item:SetActive(false) end
		self.selected = nil
		content.empty:Show()
	else
		if not (self.selected and Shell.Visible(self.views[self.selected])) then
			self.selected = self:DefaultKey()
		end
		content.empty:Hide()
		self:ShowSelected()
	end
	self:UpdateSearch()
	self:UpdateStatus()
	self:UpdateStates()
end

-- Draws a view for the first time. A view that raises while it is built (a game update changed an API, a bug of ours)
-- must not take the panel with it: the error goes to the game's error handler (and so to /accord debug), the view shows
-- a short text saying so, and the other views keep working. Clicking its tab again tries to build it afresh.
local function buildView(content, view)
	local frame = CreateFrame("Frame", nil, content.body)
	frame:SetAllPoints(content.body)
	view.frame = frame
	local ok, err = xpcall(view.build, function(e)
		if ns.Diagnostics then ns.Diagnostics.Capture(e) end
		if geterrorhandler then pcall(geterrorhandler(), e) end
		return e
	end, frame)
	if ok then return true end
	view.failed = tostring(err)
	local title = Theme.NewText(frame, "H2", "err")
	title:SetJustifyH("CENTER")
	title:SetPoint("TOP", frame, "TOP", 0, -60)
	title:SetText(L["VIEW_ERROR_TITLE"])
	local text = Theme.NewText(frame, "Body", "text-2")
	text:SetJustifyH("CENTER")
	text:SetPoint("TOP", title, "BOTTOM", 0, -10)
	text:SetWidth(380)
	text:SetText(L["VIEW_ERROR_TEXT"])
	frame.errorTitle, frame.errorText = title, text
	return false
end

function Shell:ShowSelected()
	local content = self.content
	local selected = self.selected and self.views[self.selected]
	for id, view in pairs(self.views) do
		if id == self.selected then
			if not view.frame then
				-- while a view is built it shows its own first page: the page chosen is shown just below
				self.building = true
				buildView(content, view)
				self.building = nil
			end
			view.frame:Show()
		elseif view.frame then
			view.frame:Hide()
		end
	end
	-- a view with pages shows the page chosen (it calls Shell:PageShown back)
	if selected and not selected.failed and Shell.PagesOf(selected) and type(selected.showPage) == "function" then
		self.showing = true
		pcall(selected.showPage, self:CurrentPage(selected))
		self.showing = nil
	end
	showRow(self, content)
	self:UpdateBadges()
	self:UpdateSearch()
end

-- The key to open for `key`: its alias (Shell.ALIASES) while the view of `key` does not show and the alias's does.
function Shell:Resolve(key)
	local alias = type(key) == "string" and Shell.ALIASES[key] or nil
	if not alias then return key end
	local id = Shell.SplitKey(key)
	if Shell.Visible(self.views[id]) then return key end
	local to = Shell.SplitKey(alias)
	if Shell.Visible(self.views[to]) then return alias end
	return key
end

-- Selects `key`: a view id, or "id:page" for a page of a view with pages. `retry` is true for a click on a tab or on the
-- rail: a view whose build failed is then built afresh.
function Shell:Select(key, retry)
	key = self:Resolve(key)
	local id, page = Shell.SplitKey(key)
	local view = id and self.views[id]
	if not Shell.Visible(view) then return false end
	if page and not hasPage(view, page) then return false end
	if ns.GlobalSearchView then ns.GlobalSearchView:Close() end   -- a page chosen: the search over it goes (#486)
	if retry and view.failed and view.frame then
		view.frame:Hide()
		view.frame, view.failed = nil, nil
	end
	self.selected = id
	if page then self.pageOf[id] = page end
	-- a click on the tab may put the view back on its start (`onTabClick`: the Professions view shows the guild's recipes)
	if retry and type(view.onTabClick) == "function" then pcall(view.onTabClick) end
	if self.content then self:ShowSelected() self:UpdateStates() end
	if ns.Config then ns.Config:Set("char.ui.lastView", self:KeyOf(id)) end
	return true
end

-- A click on the rail: the destination's page shown last, else its first.
function Shell:SelectDest(dest, retry)
	local list = self:PageList(dest)
	if #list == 0 then return false end
	local last = self.destLast[dest] or (DEST[dest] and DEST[dest].start)
	for _, p in ipairs(list) do
		if p.key == last then return self:Select(last, retry) end
	end
	return self:Select(list[1].key, retry)
end

-- A view with pages changed its page itself (View:OpenPage, a link of the Action Center): the tabs follow.
function Shell:PageShown(id, page)
	local view = self.views[id]
	if not (view and hasPage(view, page)) then return false end
	if self.building then return true end
	self.pageOf[id] = page
	if self.showing or self.selected ~= id then return true end
	if ns.Config then ns.Config:Set("char.ui.lastView", id .. ":" .. page) end
	local content = self.content
	if content then
		showRow(self, content)
		self:UpdateBadges()
		self:UpdateStates()
	end
	return true
end

-- The title and the sentence of the page that is open (nil when it has none): the content of the help button.
function Shell:HelpLines()
	local view = self.selected and self.views[self.selected]
	if not view then return nil end
	local key = self:KeyOf(self.selected)
	local help = Shell.PAGE_HELP[key]
	if not help then return nil end
	local title = L["PAGEHELP_BUTTON"]
	for _, p in ipairs(self:PageList(Shell.DestOf(view))) do
		if p.key == key then title = p.text end
	end
	return { title, L[help] }
end

-- The search box shows while the selected view can search; what is typed goes to that view. The box is one for every
-- view, so it remembers the text of each (review UI-02): a page shows its own search again, never the last page's.
Shell.searchText = {}   -- view id -> the text of its search box
function Shell:UpdateSearch()
	local content = self.content
	if not content then return end
	local view = self.selected and self.views[self.selected]
	local field = content.bar.searchField
	field:SetShown(view ~= nil and view.search == true)
	if view and view.search == true then
		local want = self.searchText[self.selected] or ""
		if (field:GetText() or "") ~= want then
			self.restoringSearch = true
			field:SetText(want)
			self.restoringSearch = nil
		end
	end
	content.bar.help:SetShown(self:HelpLines() ~= nil)
	content.bar.refresh:SetShown(view ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- Refresh the page (#569)
---------------------------------------------------------------------------------------------------------------------
-- Draws the selected view again from what is stored. It never rebuilds a frame, so what is typed or open stays.
function Shell:RedrawPage()
	local view = self.selected and self.views[self.selected]
	if not (view and view.frame) or view.failed then return end
	local draw = view.redraw
	if not draw and view.frame.GetScript then
		local show = view.frame:GetScript("OnShow")
		if show then draw = function() show(view.frame) end end
	end
	if draw then
		local ok, err = pcall(draw)
		if not ok then
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
		end
	end
	self:UpdateBadges()
	self:UpdateStatus()
end

local function guildAsks(view)
	if not inGuild() or (ns.Demo and ns.Demo:IsActive()) then return false end
	return not Shell.LOCAL_DEST[Shell.DestOf(view)]
end

local function setRefreshing(self, on)
	self.refreshing = on or nil
	local button = self.content and self.content.bar.refresh
	if not button then return end
	button:SetIcon((on or self.loading) and "hourglass_top" or ns.Assets.ActionIcon("PAGE_REFRESH"))
	button:SetEnabled(not on)
end

-- The loading state of the page on screen (SYN-21): the refresh button shows the hourglass (still a button: a click asks
-- again at once) and its tooltip says the page is loading; the sync state says it too (Shell.StatusText).
function Shell:UpdateLoading()
	local loading = self.content ~= nil and self.content:IsVisible() and Shell.PageLoading() or false
	if (self.loading or false) == loading then return end
	self.loading = loading or nil
	local button = self.content and self.content.bar.refresh
	if button and not self.refreshing then
		button:SetIcon(loading and "hourglass_top" or ns.Assets.ActionIcon("PAGE_REFRESH"))
	end
	self:UpdateStatus()
end

-- A click on the refresh button: the page is read again now; with a guild page the guild is asked at once, whatever
-- wait runs, and the button shows it for REFRESH_EVERY seconds, when the page is drawn once more. Returns false while
-- it waits or without a page.
function Shell:RefreshPage()
	local view = self.selected and self.views[self.selected]
	if not view or self.refreshing then return false end
	local asking = guildAsks(view)
	if asking then
		if ns.Roster then ns.Roster:Request(true) end
		if ns.Sync then
			ns.Sync:ForgetWaits()
			ns.Sync:SendHello(true)
		end
	end
	if type(view.onRefresh) == "function" then
		local ok, err = pcall(view.onRefresh)
		if not ok then
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
		end
	end
	self:RedrawPage()
	if asking then
		setRefreshing(self, true)
		ns.Compat.After(Shell.REFRESH_EVERY, function()
			setRefreshing(self, false)
			if self.selected == view.id and self:IsShown() then self:RedrawPage() end
		end)
	end
	return true
end

-- Every change of the box (typed, or written by the view that shows) is that view's text.
function Shell:SearchEdited(text, user)
	if self.restoringSearch then return end
	if self.selected then self.searchText[self.selected] = text end
	if user then self:OnSearch(text) end
end

-- The search text of view `id` (a view that empties its search while another one shows: the Bank before it opens).
function Shell:SetSearchText(id, text)
	self.searchText[id] = text or ""
	if id == self.selected then self:UpdateSearch() end
end

function Shell:OnSearch(text)
	local view = self.selected and self.views[self.selected]
	if view and type(view.onSearch) == "function" then view.onSearch(text) end
end

-- What the new sync engine has to say of the records of the page (UI/RecordState.lua): a line under it, or nothing.
function Shell:UpdateStates()
	local content = self.content
	if not content or not ns.RecordState then return end
	local height = ns.RecordState.Strip(content, self.selected and self:KeyOf(self.selected))
	if (content.statesHeight or 0) == height then return end
	content.statesHeight = height
	layout(content, self.host and self.host.mode or "window")
end

-- The sync state: in the footer line of the guild window, and handed to the host (the window's title bar).
function Shell:UpdateStatus()
	local content = self.content
	if not content then return end
	local text = Shell.StatusText()
	content.status:SetText(text)
	if self.host and type(self.host.onStatus) == "function" then self.host.onStatus(text) end
end

function Shell:StartStatus()
	if self.statusTicker then return end
	self.statusTicker = ns.Compat and ns.Compat.NewTicker(Shell.STATUS_REFRESH, function() Shell:UpdateLoading() Shell:UpdateStatus() end)
end

function Shell:StopStatus()
	if self.statusTicker then self.statusTicker:Cancel() self.statusTicker = nil end
end

---------------------------------------------------------------------------------------------------------------------
-- Hosts: the guild tab panel and the standalone window
---------------------------------------------------------------------------------------------------------------------
-- Moves the content into `host` ({ frame, mode, name, onLeave, onStatus }) and shows it. The host it leaves is told
-- (onLeave): the guild panel unchecks its tab, the window closes.
function Shell:Attach(host)
	if ns.CopyWindow and ns.CopyWindow:Holds() then   -- a copied file (Data/OwnKey.lua): no tabs, only its window
		if host.onLeave then host.onLeave() end
		ns.CopyWindow:Open()
		return
	end
	local content = self:Content()
	if self.host and self.host ~= host and self.host.onLeave then self.host.onLeave() end
	self.host = host
	content:SetParent(host.frame)
	content:ClearAllPoints()
	content:SetAllPoints(host.frame)
	content:SetFrameLevel((host.frame:GetFrameLevel() or 1) + 1)
	content:Show()
	self:Refresh()
	-- a main never chosen is asked for here (a choice of the guild's members: not without a guild)
	if ns.MainPrompt and not Shell.Guildless() then ns.MainPrompt:MaybeShow(content) end
end

-- The host went away (its frame was hidden): the content hides with it.
function Shell:Detach(host)
	if self.host ~= host then return end
	self.host = nil
	if self.content then self.content:Hide() end
end

function Shell:IsShown()
	return self.content ~= nil and self.content:IsVisible() == true
end

-- /accord, the key binding and the AddOn Compartment: open or close the standalone window (SPEC-04 §3); without a guild
-- the guild-less home when the switch `discovery` is on (SPEC-25 §9.1).
function Shell:Toggle()
	if not (inGuild() or Shell.Guildless()) then
		if ns.addon then ns.addon:Print(L["NOT_IN_GUILD"]) end
		return false
	end
	if ns.Window then return ns.Window:Toggle() end
	return false
end

-- True when `/accord <key>` can answer for `key` (a view id or "id:page"): a page that shows now; without a guild and
-- its home, any registered view, so that OpenView says why nothing opens.
function Shell:IsPageKey(key)
	local id, page = Shell.SplitKey(self:Resolve(key))
	local view = id and self.views[id]
	if not view then return false end
	if not (inGuild() or Shell.Guildless()) then return true end
	return Shell.Visible(view) and (page == nil or hasPage(view, page))
end

-- /accord roster|professions|reputation|bank|settings: open that view where the panel is, or in the standalone window.
-- `key` is a view id or "id:page".
function Shell:OpenView(key)
	if not (inGuild() or Shell.Guildless()) then
		if ns.addon then ns.addon:Print(L["NOT_IN_GUILD"]) end
		return false
	end
	key = self:Resolve(key)
	local id, page = Shell.SplitKey(key)
	if not Shell.Visible(self.views[id]) then
		if ns.addon then ns.addon:Print(L["COMING_SOON"]) end
		return false
	end
	self.selected = id   -- before the window opens, so the first view built is this one
	if page then self.pageOf[id] = page end
	if not self:IsShown() and ns.Window then ns.Window:Open() end
	return self:Select(key)
end

-- Pop out: from the guild window to the larger standalone window, on the same view.
function Shell:PopOut()
	if ns.GuildTab then ns.GuildTab:HidePanel() end
	if ns.Window then ns.Window:Open() end
end

-- Guild window (it was "Pop in"; owner, 2026-11-30: always there): from the standalone window back to the game's guild
-- window, opened by this click if it is closed, out of combat only (ADR 0003). With the setting that keeps Accord inside
-- the guild window, the panel goes back there.
function Shell:CanPopIn()
	return ns.GuildTab ~= nil and inGuild() == true
end

function Shell:PopIn()
	if not self:CanPopIn() then return false end
	if not ns.GuildTab:OpenGameWindow() then
		if ns.addon then ns.addon:Print(L["OPS_OPEN_GUILD_NO"]) end
		return false
	end
	if ns.Window then ns.Window:Close() end
	if ns.GuildTab.UsesPanel() and ns.GuildTab:CanHost() then ns.GuildTab:ShowPanel() end
	return true
end

-- The AddOn Compartment tooltip (Core/Init.lua adds the title).
function Shell.FillTooltip(tooltip)
	local Theme = ns.Theme   -- the game's tooltip is Blizzard's dark frame: the game's own colours (Theme.GameColor)
	local r, g, b = Theme.GameColor("text")
	tooltip:AddLine(L["COMPARTMENT_HINT"], r, g, b, true)
	if inGuild() then
		r, g, b = Theme.GameColor("muted")
		tooltip:AddLine(Shell.StatusText(), r, g, b, true)
	end
	local waiting = ns.BankInbox and ns.BankInbox.PendingCount() or 0
	if waiting > 0 then
		r, g, b = Theme.GameColor("gold")
		tooltip:AddLine(L["BANKNOTE_WAITING"]:format(waiting), r, g, b, true)
	end
	-- the applications waiting for an officer, and the answers a guild-less player has not seen (issue #529)
	local apps = ns.AppDesk and ns.AppDesk.OpenCount() or 0
	if apps > 0 then
		r, g, b = Theme.GameColor("gold")
		tooltip:AddLine(L["FLOAT_TIP_PENDING"]:format(apps), r, g, b, true)
	end
	local answers = (not inGuild() and Shell.Guildless() and ns.ApplyModel) and ns.ApplyModel.Unseen() or 0
	if answers > 0 then
		r, g, b = Theme.GameColor("gold")
		tooltip:AddLine(L["FLOAT_TIP_ANSWERS"]:format(answers), r, g, b, true)
	end
	local todo = ns.Actions and ns.Actions:Count() or 0   -- 0 while the switch `actions` is off
	if todo > 0 then
		r, g, b = Theme.GameColor("gold")
		tooltip:AddLine(L["ACT_TOOLTIP"]:format(todo), r, g, b, true)
	end
end

if ns.addon then
	ns.addon.Shell = Shell
	if ns.Bus then
		local function update() Shell:UpdateStatus() end
		ns.Bus:On("SYNC_RECEIVED", update)
		ns.Bus:On("SYNC_HELLO", update)
		ns.Bus:On("SYNC_PAUSED", update)
		-- a page that waits for its sets says so, and stops when they came (sync levels, M25.7)
		ns.Bus:On("SYNC_LOADING", function() Shell:UpdateLoading() end)
		ns.Bus:On("SYNC_RECEIVED", function() Shell:UpdateLoading() end)
		ns.Bus:On("DEMO_CHANGED", function() Shell:Refresh() end)
		ns.Bus:On("RECORD_STATE_CHANGED", function() Shell:UpdateStates() end)
		ns.Bus:On("SETTINGS_CHANGED", function(key) if key == "railLabels" then Shell:Refresh() end end)
		ns.Bus:On("ROLE_CHANGED", function()   -- a view may be for officers only, the guild window's button for members
				Shell:Refresh()
				if ns.Window then ns.Window:UpdatePopIn() end
			end)
		ns.Bus:On("COMMUNITY_CHANGED", function() Shell:Refresh() end)   -- a community feature switched on or off (M15)
		ns.Bus:On("GUILD_CHANGED", function(key)
			if not key then
				if ns.GuildTab then ns.GuildTab:HidePanel() end
				-- out of the guild: the window closes, or shows the guild-less home with its reduced rail (SPEC-25 §9.1)
				if not Shell.Guildless() and ns.Window then ns.Window:Close() end
			end
			Shell:Refresh()   -- in a guild again: the usual rail
			if ns.Window and ns.Window.UpdatePopIn then ns.Window:UpdatePopIn() end
		end)
		ns.Bus:On("FEATURE_CHANGED", function(id) if id == "discovery" then Shell:Refresh() end end)
	end
end
