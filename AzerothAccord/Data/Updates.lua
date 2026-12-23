-- Updates: tells the player that a newer Accord can be downloaded (SPEC-13 §3.8). Lua 5.1.
-- An addon cannot reach the internet, so the newer version is learned from the guild: the `addonVersion` that every
-- character publishes in its `accounts` record. A version counts when NEEDED accounts of the guild, not the own one, run
-- it or a higher one, so a single odd build tells nobody anything. Only release numbers count (X.Y.Z, with or without a
-- "v"): a checkout of the repository, a build between two releases and any other text are ignored, and a client that runs
-- one is told nothing. A message with a newer protocol (Net/Transport.lua, PROTOCOL_NEWER) comes from a version this one
-- cannot even read, so it is told too, once per own version, without a number.
-- Once per newer version for the whole account (a toast; issue #878: at every login, while the running release is
-- still lower, the notice already read goes back to unread, without a toast): account.versionTold and account.protocolTold. The notice is of the
-- module `update` of Data/Notify.lua (switch "Notify me of new versions"), so it waits in combat, in instances and in the
-- quiet hours like every notice. It names the site and never carries an address.
--
--   Updates.Number(text)   the release number as one comparable number, or nil
--   Updates.Text(number)   "X.Y.Z"
--   Updates:Newer()        the newest release NEEDED accounts of the guild run, when higher than the own one, or nil
--   Updates:Latest()       the newest release this client knows, its own included, or nil
--   Updates:Check()        posts the notices not given yet. Returns how many.
--   Updates:WhatsNew()     asks for the window of the news once after the player updated (issue #451, #753). True when it did.
--   Updates:MarkSeen()     the news of the running release are known (account.seenVersion)
--   Updates.Running()      the release the news belong to, as a number, or nil
local ADDON_NAME, ns = ...
ns = ns or {}
local Updates = {}
ns.Updates, ns.modules = Updates, ns.modules or {}
ns.modules.Updates = Updates

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local floor = math.floor
local sort = table.sort

Updates.MODULE = "update"
Updates.NEEDED = 2      -- accounts of the guild that must run the newer version
local STEP = 10000      -- one part of a version number: 0 to 9999

local reopened = {}   -- keys of the notices already given or put back to unread in this session (once per login)
local newerProtocol = false   -- a message of a newer protocol arrived from the guild in this session

function Updates.Number(text)
	if type(text) ~= "string" or #text > 20 then return nil end
	local a, b, c = text:match("^v?(%d+)%.(%d+)%.(%d+)$")
	a, b, c = tonumber(a), tonumber(b), tonumber(c)
	if not (a and b and c) or a >= STEP or b >= STEP or c >= STEP then return nil end
	return (a * STEP + b) * STEP + c
end

function Updates.Text(number)
	return ("%d.%d.%d"):format(floor(number / STEP / STEP), floor(number / STEP) % STEP, number % STEP)
end

local function ownText()
	local get = C_AddOns and C_AddOns.GetAddOnMetadata
	return get and get(ADDON_NAME, "Version") or nil
end

-- The release this client runs, as a number, or nil (a checkout of the repository).
local function own()
	return Updates.Number(ownText())
end

-- The release the news belong to: also that of a build installed from a checkout ("v1.0.0+dev", tools/install_addon.py),
-- so that a tester sees them too.
local function newsRelease()
	local text = ownText()
	if type(text) ~= "string" then return nil end
	return Updates.Number((text:gsub("%+dev$", "")))
end
Updates.Running = newsRelease

-- Remembers that this account knows the news of the running release.
function Updates:MarkSeen()
	local mine = newsRelease()
	if not (mine and ns.Config) then return false end
	return ns.Config:Set("account.seenVersion", Updates.Text(mine))
end

-- "What is new" (issue #451, review U-02; the window of issue #753, SPEC-04 §11): once after the running release became
-- higher than the last one seen, the window of the news opens (UI/ReleaseNewsWindow.lua), when the player is quiet. A new
-- install has seen its own (Data/FirstRun.lua). The switch "Tell me what is new after an update" governs it: off, nothing
-- opens and the release is marked seen, the news stay in the Info page. A release with nothing to tell, or no news in the
-- data for this one, is marked seen too. Returns true when it asked for the window. Called by every check of the notices,
-- so what it does before the answer is a few comparisons.
function Updates:WhatsNew()
	local F, N, C, R = ns.FirstRun, ns.Notify, ns.Config, ns.ReleaseNews
	if not (F and F.AUTO and N and N.Enabled() and C and R and C:Get("account.welcome") ~= nil) then return false end
	if ns.Demo and ns.Demo:IsActive() then return false end
	local mine = newsRelease()
	local seen = Updates.Number(C:Get("account.seenVersion")) or 0
	if not mine or mine <= seen then return false end
	if not N:Wanted(Updates.MODULE, "whatsnew") then
		self:MarkSeen()
		return false
	end
	local due = R.Due(seen, mine)
	if #due == 0 then
		self:MarkSeen()
		return false
	end
	return ns.ReleaseNewsWindow ~= nil and ns.ReleaseNewsWindow:Request(due) or false
end

-- The newest release NEEDED accounts of the guild, not the own one, run, when higher than `mine`; else nil.
local function newerThan(mine)
	local S = ns.Store
	if not (S and ns.Config) then return nil end
	local token, best = ns.Config:Token(), {}
	for guid, rec in pairs(S:Records("accounts")) do
		local number = type(rec) == "table" and Updates.Number(rec.addonVersion) or nil
		if number and number > mine and type(rec.token) == "string" and rec.token ~= token and S:MemberByGUID(guid)
			and number > (best[rec.token] or 0) then
			best[rec.token] = number
		end
	end
	local list = {}
	for _, number in pairs(best) do list[#list + 1] = number end
	sort(list, function(a, b) return a > b end)
	return list[Updates.NEEDED]
end

function Updates:Newer()
	local mine = own()
	local number = mine and newerThan(mine)
	return number and Updates.Text(number) or nil
end

-- The newest release this client knows: the running one (also that of a build from a checkout, "+dev") or a higher one
-- the guild runs; nil when neither is known. The dots of the Roster's Addon column compare with it.
function Updates:Latest()
	local mine = newsRelease()
	local number = newerThan(mine or 0) or mine
	return number and Updates.Text(number) or nil
end

function Updates:Check()
	local N, C = ns.Notify, ns.Config
	local mine = own()
	if not (mine and N and N.Enabled() and C and ns.GuildKey and ns.GuildKey:Current()) then return 0 end
	if ns.Demo and ns.Demo:IsActive() then return 0 end   -- the invented guild runs invented versions
	local posted = 0
	local function post(key, text, args)
		local entry = N:Post(Updates.MODULE, "new", { key = key, text = text, args = args,
			still = function() return own() == mine end })
		if entry then posted = posted + 1 end
		return entry ~= nil
	end
	local newer = self:Newer()
	local number = newer and Updates.Number(newer)
	if number and number > (Updates.Number(C:Get("account.versionTold")) or 0) then
		if post("version:" .. newer, "UPDATE_NOTE", { newer }) then
			C:Set("account.versionTold", newer)
			reopened["version:" .. newer] = true
		end
	end
	local running = Updates.Text(mine)
	if newerProtocol and C:Get("account.protocolTold") ~= running then
		-- a numbered notice just given says it already
		if posted > 0 or post("protocol", "UPDATE_NOTE_PROTOCOL") then
			C:Set("account.protocolTold", running)
			reopened.protocol = true
		end
	end
	-- Issue #878: not updated yet, so at every login the notice already read goes back to unread (no toast, no second
	-- entry), as long as the guild still runs a newer release or a newer protocol was heard, and the switch is on.
	if N:Wanted(Updates.MODULE, "new") then
		local keys = {}
		if newer then keys[#keys + 1] = "version:" .. newer end
		if newerProtocol then keys[#keys + 1] = "protocol" end
		for _, key in ipairs(keys) do
			if not reopened[key] then
				reopened[key] = true
				N:Reopen(Updates.MODULE, key)
			end
		end
	end
	return posted
end

if ns.Notify then
	ns.Notify:Register(Updates.MODULE, { label = "NOTICE_MODULE_UPDATE", order = 60,
		check = function()
			Updates:WhatsNew()
			Updates:Check()
		end,
		-- the Info page, where the version and the download route are (UI-10: "settings:about" was no page)
		open = function() if ns.Shell then ns.Shell:OpenView("settings:" .. (ns.About and ns.About.PAGE_ID or "info")) end end,
		kinds = { { id = "new", level = "normal", off = "SET_NOTICE_UPDATE", group = "UPDATE_NOTICE_MANY" },
			-- no notice of this kind is posted any more: the switch governs the window of the news (SPEC-04 §11.5)
			{ id = "whatsnew", level = "normal", off = "SET_NOTICE_WHATSNEW" } } })
end

if ns.addon then
	ns.addon.Updates = Updates
	if ns.Bus then
		-- only what the guild sends counts: a whisper can come from anyone
		ns.Bus:On("PROTOCOL_NEWER", function(dist)
			if dist ~= "GUILD" and dist ~= "OFFICER" then return end
			newerProtocol = true
			Updates:Check()
		end)
	end
end
