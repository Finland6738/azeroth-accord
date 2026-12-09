-- FirstRun: how a player finds Accord and what is new in it (issue #451, review U-01 and U-02; SPEC-04 §7). Lua 5.1.
--
-- * The welcome line: one chat line at the first login with Accord, saying where to find it. Once per ACCOUNT: a player
--   who has seen it on one character knows it on all of them. "First" means no saved data before this load, so a player
--   who already used Accord before this version gets the "what is new" notice instead (Data/Updates.lua), not the line.
--   account.welcome: false = still to say, true = said or not needed.
-- * The pages opened: account.seenPages[key] = true, `key` being the shell's tab key ("view" or "view:page"). A tab of a
--   page never opened carries a "new" dot (UI/Shell.lua); opening it once takes the dot away. Once per account too.
-- * The officers' row of the Action Center, "Set up Accord for your guild": it opens the next of the three pages that
--   set the guild up (the public profile, the source of the season roster, the community switches) that this account has
--   never opened and that the guild has not filled in. It goes when none is left, when the guild has both a public
--   profile and a chosen roster source, or with Done. Per guild (GuildKey:Data().setupDone).
-- * FirstRun.NEWS: the 3 to 5 lines of "what is new" of the Info page (UI/About.lua). Replace them before a release
--   (docs/RELEASING.md).
--
--   FirstRun:Prepare()   at login: decides whether the welcome line is due and, for a new install, that nothing is new
--   FirstRun:Greet()     says the welcome line if it is due. True when it said it.
--   FirstRun:Opened(key) / :IsNew(key) / :Seen(key)
--   FirstRun:SetupStep() the next setup page for this officer, or nil
-- Bus: PAGE_SEEN(key) the first time a page is opened.
-- AUTO is false in the offline tests that do not ask for it (Tests/lib/harness.lua): then no line, no row and no
-- "what is new" notice.
local ADDON_NAME, ns = ...
ns = ns or {}
local FirstRun = {}
ns.FirstRun, ns.modules = FirstRun, ns.modules or {}
ns.modules.FirstRun = FirstRun

local type, ipairs = type, ipairs

FirstRun.AUTO = true
FirstRun.WELCOME_WAIT = 5   -- seconds after the login, past the first chat lines of the game

-- locale-key: WHATSNEW_LINE_CATALOG WHATSNEW_LINE_LISTING WHATSNEW_LINE_SEARCH WHATSNEW_LINE_FONTS WHATSNEW_LINE_MINIMAP
FirstRun.NEWS = { "WHATSNEW_LINE_TOGETHER", "WHATSNEW_LINE_SYNC2", "WHATSNEW_LINE_LOADING", "WHATSNEW_LINE_PAUSE", "WHATSNEW_LINE_OLDCLIENTS" }

local function config() return ns.Config and ns.Config.db and ns.Config.db.account and ns.Config or nil end

---------------------------------------------------------------------------------------------------------------------
-- The welcome line
---------------------------------------------------------------------------------------------------------------------
function FirstRun:Prepare()
	local C = config()
	if not C or C:Get("account.welcome") ~= nil then return end
	local fresh = C.fresh.account == true
	if not C:Set("account.welcome", not fresh) then return end
	-- a new install has seen the version it installed: nothing changed for it
	if fresh and ns.Updates then ns.Updates:MarkSeen() end
end

function FirstRun:Greet()
	local C = config()
	if not C or C:Get("account.welcome") ~= false then return false end
	if not C:Set("account.welcome", true) then return false end
	ns.addon:Print(ns.L["FIRSTRUN_WELCOME"])
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The pages opened
---------------------------------------------------------------------------------------------------------------------
local function pages()
	local C = config()
	local t = C and C:Get("account.seenPages")
	return type(t) == "table" and t or nil
end

function FirstRun:Opened(key)
	local t = pages()
	return t ~= nil and t[key] == true
end

function FirstRun:IsNew(key)
	local t = pages()
	return t ~= nil and type(key) == "string" and t[key] ~= true
end

function FirstRun:Seen(key)
	if not self:IsNew(key) then return false end
	pages()[key] = true
	if ns.Bus then ns.Bus:Emit("PAGE_SEEN", key) end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The officers' setup row
---------------------------------------------------------------------------------------------------------------------
local function profileFilled() return ns.GuildProfile ~= nil and ns.GuildProfile:Get() ~= nil end
local function sourceChosen() return ns.Integrations ~= nil and ns.Integrations:SourcesRecord() ~= nil end

-- locale-key: OFF_PAGE_PROFILE VIEW_SEASON SET_PAGE_COMMUNITY
FirstRun.SETUP = {
	{ key = "officers:profile", feature = "discovery", label = "OFF_PAGE_PROFILE", done = profileFilled },
	{ key = "season", feature = "season", label = "VIEW_SEASON", done = sourceChosen },
	{ key = "settings:community", feature = "community", label = "SET_PAGE_COMMUNITY" },
}

local function guildData()
	local K = ns.GuildKey
	if not (K and K:Current()) then return nil end
	return K:Data()
end

local function officerHere()
	if not FirstRun.AUTO then return false end
	if ns.Demo and ns.Demo:IsActive() then return false end
	return ns.Role ~= nil and ns.Role:IsOfficer()
end

function FirstRun:SetupStep()
	if not officerHere() then return nil end
	local data = guildData()
	if not data or data.setupDone then return nil end
	if profileFilled() and sourceChosen() then return nil end   -- another officer did it
	for _, step in ipairs(FirstRun.SETUP) do
		if ns.Features.On(step.feature) and not (step.done and step.done()) and not self:Opened(step.key) then
			return step
		end
	end
	return nil
end

local since   -- the row has no saved date: it waits since the first read of this session

function FirstRun:ActionRows(t)
	local step = self:SetupStep()
	if not step then return {} end
	since = since or t
	return { { key = "setup", urgency = 2, time = since, title = ns.L["FIRSTRUN_SETUP_TITLE"],
		detail = ns.L["FIRSTRUN_SETUP_DETAIL"]:format(ns.L[step.label]), mark = step.key,
		open = function() if ns.Shell then ns.Shell:OpenView(step.key) end end,
		dismiss = function()
			local data = guildData()
			if data then data.setupDone = true end
		end } }
end

if ns.addon then
	ns.addon.FirstRun = FirstRun
	if ns.Actions then
		ns.Actions:Register("setup", { label = "ACT_PROVIDER_SETUP", order = 2, events = { "PAGE_SEEN", "STORE_CHANGED" },
			visible = officerHere,
			items = function(t) return FirstRun:ActionRows(t) end })
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not FirstRun.AUTO then return end
			FirstRun:Prepare()
			ns.Compat.After(FirstRun.WELCOME_WAIT, function() FirstRun:Greet() end)
		end)
	end
end
