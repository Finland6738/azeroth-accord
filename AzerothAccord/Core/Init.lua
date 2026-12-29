-- Init: the addon object, the Forever check and the slash commands (SPEC-01 §3, SPEC-04 §4). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Core/Init.lua), same owner, GPL-3.0 (ADR 0018).
-- Later modules attach themselves to the private namespace `ns` and, when they need to be reachable from tests or
-- the key binding, to the addon object (AzerothAccord.Compat, .Config, ...).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.modules = ns.modules or {}

local ACC = LibStub("AceAddon-3.0"):NewAddon(ADDON_NAME, "AceConsole-3.0", "AceEvent-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON_NAME)
ns.addon, ns.L = ACC, L
ACC.Locales = ns.Locales   -- the nine languages (Core/Locales.lua, M23.2), reachable from the tests
_G.AzerothAccord = ACC

local FOREVER_MIN_INTERFACE, FOREVER_MAX_INTERFACE = 16001, 19999

-- True on WoW Forever: the project id constant when the client has it, else the Interface number.
function ACC:IsForever()
	if WOW_PROJECT_ID ~= nil and WOW_PROJECT_CAMELOT ~= nil then
		return WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
	end
	local build = select(4, GetBuildInfo())
	return type(build) == "number" and build >= FOREVER_MIN_INTERFACE and build <= FOREVER_MAX_INTERFACE
end

function ACC:Print(msg)
	self:Printf("|cffd4af37%s|r %s", L["ADDON_TITLE"], msg)
end

-- The views of the panel (SPEC-04 §2); `/accord <view>` opens one. UI/Shell.lua does the opening (M1.8).
ACC.VIEWS = { "roster", "professions", "reputation", "bank", "season", "availability", "raid", "handbook", "settings" }

local function viewCommand(view)
	return function(self) self:OpenView(view) end
end

-- The commands in help order. A command without a handler answers "coming soon".
ACC.commands = {
	{ name = "inbox", feature = "actions", help = L["HELP_INBOX"], handler = viewCommand("actions") },
	{ name = "news", feature = "bulletin", help = L["HELP_NEWS"], handler = viewCommand("news") },
	{ name = "motd", feature = "bulletin", help = L["HELP_MOTD"], handler = viewCommand("motd") },
	{ name = "polls", feature = "bulletin", help = L["HELP_POLLS"], handler = viewCommand("polls") },
	{ name = "kudos", feature = "bulletin", help = L["HELP_KUDOS"], handler = viewCommand("kudos") },
	{ name = "rares", feature = "community", help = L["HELP_RARES"],
		handler = function(self, input) if ns.Rares then ns.Rares.Command(input) end end },
	{ name = "legacy", feature = "community", help = L["HELP_LEGACY"],
		handler = function() if ns.Legacy then ns.Legacy.Command() end end },
	{ name = "bingo", feature = "community", help = L["HELP_BINGO"],
		handler = function() if ns.Bingo then ns.Bingo.Command() end end },
	{ name = "quiz", feature = "community", help = L["HELP_QUIZ"],
		handler = function() if ns.Quiz then ns.Quiz.Command() end end },
	{ name = "santa", feature = "community", help = L["HELP_SANTA"],
		handler = function() if ns.Santa then ns.Santa.Command() end end },
	{ name = "builds", feature = "community", help = L["HELP_BUILDS"],
		handler = function() if ns.Builds then ns.Builds.Command() end end },
	{ name = "roster", help = L["HELP_ROSTER"], handler = viewCommand("roster") },
	{ name = "professions", help = L["HELP_PROFESSIONS"], handler = viewCommand("professions") },
	{ name = "reputation", help = L["HELP_REPUTATION"], handler = viewCommand("reputation") },
	{ name = "bank", help = L["HELP_BANK"], handler = viewCommand("bank") },
	{ name = "market", feature = "econ", help = L["HELP_MARKET"], handler = viewCommand("market") },
	{ name = "goals", feature = "econ", help = L["HELP_GOALS"], handler = viewCommand("goals") },
	{ name = "shopping", feature = "econ", help = L["HELP_SHOPPING"],
		handler = function() if ns.ShoppingView then ns.ShoppingView:Open() end end },
	{ name = "level", feature = "professions", help = L["HELP_LEVEL"],
		handler = function(self, input) if ns.LevellingView then ns.LevellingView.Command(input) end end },
	{ name = "groups", feature = "groups", help = L["HELP_GROUPS"], handler = viewCommand("groups") },
	{ name = "quests", feature = "quests", help = L["HELP_QUESTS"],
		handler = function(self, input) if ns.QuestsView then ns.QuestsView.Command(input) end end },
	{ name = "schedule", feature = "schedule", help = L["HELP_SCHEDULE"], handler = viewCommand("schedule") },
	-- the pages Season and Raid are hidden for now (View.HIDDEN): no help line, the command answers "coming soon"
	{ name = "season", feature = "season", help = L["HELP_SEASON"], handler = viewCommand("season"),
		hide = function() return ns.SeasonView ~= nil and ns.SeasonView.HIDDEN end },
	-- no help line: the old command of the page Events, gone with M32.7b; it opens Schedule, like /accord schedule (SPEC-30 §12)
	{ name = "events", feature = "schedule", handler = viewCommand("schedule") },
	{ name = "availability", feature = "season", help = L["HELP_AVAILABILITY"], handler = viewCommand("availability") },
	{ name = "raid", feature = "raid", help = L["HELP_RAID"], handler = viewCommand("raid"),
		hide = function() return ns.RaidView ~= nil and ns.RaidView.HIDDEN end },
	{ name = "handbook", feature = "raid", help = L["HELP_HANDBOOK"],
		handler = function(self, input)
			if ns.HandbookView then return ns.HandbookView.Command(input) end
		end },
	{ name = "recruit", feature = "recruit", help = L["HELP_RECRUIT"],
		handler = function() if ns.RecruitView then ns.RecruitView.Command() end end },
	{ name = "welcome", feature = "recruit", help = L["HELP_WELCOME"],
		handler = function() if ns.OnboardingView then ns.OnboardingView.Command() end end },
	{ name = "addons", feature = "census", help = L["HELP_ADDONS"], handler = viewCommand("addons") },
	{ name = "blacklist", feature = "personal", help = L["HELP_BLACKLIST"],
		handler = function(self, input) if ns.Blacklist then ns.Blacklist.Command(input) end end },
	{ name = "guild", feature = "discovery", help = L["HELP_GUILD"],
		handler = function(self, input) if ns.Discovery then ns.Discovery.Command(input) end end },
	{ name = "settings", help = L["HELP_SETTINGS"], handler = viewCommand("settings") },
	{ name = "resetwindow", help = L["HELP_RESETWINDOW"], handler = function(self)
		if ns.Window then ns.Window:ResetPosition() end
		self:Print(L["WINDOW_RESET_DONE"])
	end },
	{ name = "away", help = L["HELP_AWAY"], handler = function(self, input) if ns.Absence then ns.Absence.Command(input) end end },
	{ name = "about", help = L["HELP_ABOUT"], handler = function(self, input) if ns.About then ns.About.Command(input) end end },
	{ name = "backup", help = L["HELP_BACKUP"], handler = function(self, input) if ns.Backup then ns.Backup.Command(input) end end },
	{ name = "demo", help = L["HELP_DEMO"], handler = function(self, input) if ns.Demo then ns.Demo.Command(input) end end },
	{ name = "debug", help = L["HELP_DEBUG"], handler = function(self, input) self:OnDebugCommand(input) end },
	-- no help line: the measures of the real client for the new sync engine (Core/Measure.lua, M26.3), started by hand
	{ name = "measure", handler = function(self, input) if ns.Measure then ns.Measure.Command(input) end end },
	{ name = "help", help = L["HELP_HELP"], handler = function(self, input) self:PrintHelp((input or ""):match("^%s*%S+%s+(.-)%s*$")) end },
}

-- /accord debug sections: modules add a function returning text lines (never player or guild names).
ACC.debugSections = {}
function ACC:AddDebugSection(title, linesFn)
	for _, s in ipairs(self.debugSections) do
		if s.title == title then s.linesFn = linesFn return end
	end
	self.debugSections[#self.debugSections + 1] = { title = title, linesFn = linesFn }
end

-- The report: in a copy box when the UI has one (Core/Diagnostics.lua + UI), else in the chat. `/accord debug talents`
-- shows instead the talent trees as the client gives them (numbers only, Data/TalentShape.lua, M15.6), with `community`.
function ACC:OnDebugCommand(input)
	local _, arg = self:GetArgs(input or "", 2)
	if arg and arg:lower() == "talents" and ns.TalentShape and ns.Features and ns.Features.On("community") then
		return ns.TalentShape.ShowSnapshot()
	end
	-- the diagnostics that stay on disk (Core/DiagLog.lua). Their lines are in English, as the report is.
	local word = arg and arg:lower() or nil
	if word == "save" and ns.DiagLog then
		local chars = ns.DiagLog.SaveReport()
		if chars > 0 then
			return self:Print(("full report kept (%d characters, no cut) with a sample of the counters. It is written to disk at /reload or logout."):format(chars))
		end
		return self:Print("the report could not be built.")
	end
	-- the executor's cap per frame (Core/Executor.lua, SPEC-28 SYN-51), for this session: tuned with the diagnostics
	if word == "cap" and ns.Executor then
		local _, _, value = self:GetArgs(input or "", 3)
		local set = ns.Executor:SetCap(value)
		if set then return self:Print(("executor cap out of combat: %.1f ms per frame, for this session."):format(set)) end
		return self:Print(("executor cap out of combat: %.1f ms per frame. Type /accord debug cap <ms> (%.1f to %.1f) to change it for this session. The addons that use the same shared library have %.1f ms per frame all together: Accord cannot take more."):format(
			ns.Executor.CAP, ns.Executor.CAP_MIN, ns.Executor.CAP_MAX, ns.Executor.CAP_MAX))
	end
	if word == "wire" and ns.WireCheck then return ns.WireCheck.Run() end
	if word == "gc" and ns.DiagLog then
		local r = ns.DiagLog.Collect()
		local function mb(kb) return kb and ("%.1f MB"):format(kb / 1024) or "?" end
		return self:Print(("garbage collected. Lua memory of the whole interface: %s -> %s. Accord, the game's figure: %s -> %s. What came back was garbage; what stays is kept data."):format(
			mb(r.luaBefore), mb(r.luaAfter), mb(r.addonBefore), mb(r.addonAfter)))
	end
	if ns.Diagnostics and ns.Diagnostics.Show then return ns.Diagnostics.Show() end
	self:PrintDebug()
end

function ACC:PrintDebug()
	local version = ns.Compat.AddonVersion()
	self:Print("Debug - version " .. tostring(version or "?"))
	for _, section in ipairs(self.debugSections) do
		local ok, lines = pcall(section.linesFn)
		if not ok then lines = { "error: " .. tostring(lines):sub(1, 120) } end
		self:Print(section.title .. ":")
		for _, line in ipairs(lines or {}) do self:Print(line) end
	end
end

-- Opens or closes the standalone window: /accord, the key binding and the AddOn Compartment (UI/Shell.lua, M1.8).
function ACC:Toggle()
	if ns.Shell then return ns.Shell:Toggle() end
	self:Print(L["COMING_SOON"])
end

function ACC:OpenView(view)
	if ns.Shell then return ns.Shell:OpenView(view) end
	self:Print(L["COMING_SOON"])
end

-- False for the command of a feature whose switch is off (Core/Features.lua): it is then like no command at all.
local function available(c)
	return c.feature == nil or (ns.Features ~= nil and ns.Features.On(c.feature))
end

-- The whole list, or with `word` only the lines that contain it (any letter case, plain text).
function ACC:PrintHelp(word)
	local lines = { "/accord - " .. L["HELP_TOGGLE"], "/accord <page> - " .. L["HELP_PAGE"] }
	for _, c in ipairs(self.commands) do
		if c.help and available(c) and not (c.hide and c.hide()) then lines[#lines + 1] = "/accord " .. c.name .. " - " .. c.help end
	end
	if not word or word == "" then
		self:Print(L["HELP_HEADER"])
		for _, line in ipairs(lines) do self:Print(line) end
		return
	end
	local needle, found = word:lower(), false
	for _, line in ipairs(lines) do
		if line:lower():find(needle, 1, true) then
			self:Print(line)
			found = true
		end
	end
	if not found then self:Print(L["HELP_NOTHING"]:format(word)) end
end

function ACC:OnSlashCommand(input)
	local cmd = (self:GetArgs(input or "", 1) or ""):lower()
	if cmd == "" then
		return self:Toggle()
	end
	for _, c in ipairs(self.commands) do
		if c.name == cmd and available(c) then
			if c.handler then
				return c.handler(self, input)
			end
			return self:Print(L["COMING_SOON"])
		end
	end
	-- not a command: the id of a page of the window ("characters", "officers:queue")
	if ns.Shell and ns.Shell:IsPageKey(cmd) then return self:OpenView(cmd) end
	self:Print(L["UNKNOWN_COMMAND"]:format(cmd))
end

function ACC:OnInitialize()
	if ns.Config then ns.Config:Load() end   -- ADDON_LOADED: SavedVariables are available now
	self:RegisterChatCommand("accord", "OnSlashCommand")
	self:RegisterChatCommand("acc", "OnSlashCommand")
	if not self:IsForever() then
		self:Print(L["WARN_NOT_FOREVER"])   -- OnInitialize runs once per session
	end
end

function ACC:OnEnable()
	if ns.Compat then ns.Compat:Probe() end               -- PLAYER_LOGIN: the capability table (SPEC-01 §5)
	for _, module in ipairs(ns.onEnable or {}) do        -- modules that start at login register here
		local ok, err = pcall(module)
		if not ok then
			if ns.Diagnostics then ns.Diagnostics.Capture(err) end
			if geterrorhandler then geterrorhandler()(err) end
		end
	end
end

-- Modules that need PLAYER_LOGIN call this at load time; the functions run in order from OnEnable.
function ns.OnEnable(fn)
	ns.onEnable = ns.onEnable or {}
	ns.onEnable[#ns.onEnable + 1] = fn
end

-- Key binding and AddOn Compartment entry points (globals named in the TOC and Bindings.xml).
BINDING_HEADER_AZACCORD = L["ADDON_TITLE"]
BINDING_NAME_AZACCORD_TOGGLE = L["BINDING_TOGGLE"]
BINDING_NAME_AZACCORD_ACTIONS = L["BINDING_ACTIONS"]       -- #511: four more, unbound until the player picks a key
BINDING_NAME_AZACCORD_GROUPS = L["BINDING_GROUPS"]
BINDING_NAME_AZACCORD_CHARACTERS = L["BINDING_CHARACTERS"]
BINDING_NAME_AZACCORD_SEARCH = L["BINDING_SEARCH"]

function AzerothAccord_ToggleBinding()
	ACC:Toggle()
end

-- The bindings of a page (Bindings.xml, #511): open Accord's own window on it, as `/accord <page>` does. Accord's frames
-- are not protected, so the key is allowed in combat too; nothing of the game's secure code is called.
function AzerothAccord_OpenViewBinding(key)
	if type(key) == "string" then ACC:OpenView(key) end
end

function AzerothAccord_OnAddonCompartmentClick()
	ACC:Toggle()
end

function AzerothAccord_OnAddonCompartmentEnter(_, menuButtonFrame)
	if not GameTooltip then return end
	GameTooltip:SetOwner(menuButtonFrame or UIParent, "ANCHOR_LEFT")
	GameTooltip:SetText(L["ADDON_TITLE"])
	if ns.Shell and ns.Shell.FillTooltip then ns.Shell.FillTooltip(GameTooltip) end
	GameTooltip:Show()
end

function AzerothAccord_OnAddonCompartmentLeave()
	if GameTooltip then GameTooltip:Hide() end
end
