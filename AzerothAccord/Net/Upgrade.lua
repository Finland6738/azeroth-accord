-- Upgrade: the move from sync protocol 1 to protocol 2 (SPEC-28 §9, SYN-34, SYN-61, SYN-62, SYN-64; M25.5). Lua 5.1.
--
--   * The signal to the clients of protocol 1 (SYN-34): they do not hear the new prefix, so they would never see their
--     notice of a newer protocol. A v2 client sends, on the prefix of protocol 1 and on GUILD, the header-only text
--     Codec.UPGRADE_TEXT ("2|UPGRADE|", no data): a v1 client refuses it as "newer" before decoding it and shows the
--     notice it already has (PROTOCOL_NEWER, UPDATE_NOTE_PROTOCOL). Once SIGNAL_DELAY after login, then again only
--     after a v1 client was heard, and at most once per SIGNAL_EVERY seconds. It is information, never a step security
--     depends on: a v1 client accepts nothing from a v2 one either way (SYN-60).
--   * The clients of protocol 1 (SYN-62) are heard by Net/Transport.lua (header only) and never get anything from this
--     one; their list is Transport:V1Peers. Officers see it (M25.8): a row of the Action Center "N members still use the
--     old version" with the names, while there are any, and one notice (module `officer`, kind `v1`) after the first ones
--     are heard, again only when more are heard. No new switch (ADR 0031); members see neither.
--   * The copy at the first start with protocol 2 (SYN-61): before anything changes, the personal backup of M7.5
--     (Backup:Export, the player's own data only) is kept in AzerothAccordDB.syncBackup, one place, replaced only by the
--     first start of a later protocol. It is never sent. When it cannot be made (too big for the saved variables, an
--     error) the player is told once to use the Backup card of the Settings; the start goes on.
--   * /accord sync reset (SYN-64): the sync state only (the manifest, computed again in slices; the vouched rows and the
--     holding area; the list of v1 clients; what the sync asked, pushed and answered) is forgotten and computed again.
--     Never the Store, the settings, the send queue or the personal data. It says what it did.
local ADDON_NAME, ns = ...
ns = ns or {}
local Upgrade = {}
ns.Upgrade, ns.modules = Upgrade, ns.modules or {}
ns.modules.Upgrade = Upgrade

local type, pairs, tonumber, random = type, pairs, tonumber, math.random

Upgrade.AUTO = true                 -- the offline tests switch the signal and the first-start copy off (Tests/lib/harness.lua)
Upgrade.SIGNAL_DELAY = { 20, 60 }   -- seconds after login before the first signal
Upgrade.SIGNAL_AFTER_V1 = { 5, 30 } -- seconds after a v1 client was heard (when the last signal is old enough)
Upgrade.SIGNAL_EVERY = 1800         -- at most one signal per 30 minutes (SYN-34)
Upgrade.OLD_NAMES = 6               -- names written in the officers' notice and row; the rest as "and N more"
Upgrade.OLD_NOTICE_WAIT = 60        -- seconds after a v1 client is heard before the officers' notice (one per burst)

-- A text of the locale tables, read at the moment it is shown (the language may change in the session).
local function phrase(key)
	local L = ns.L
	return L and L[key] or key
end

local function compat() return ns.Compat end
local function now() return compat().Now() end
local function between(r) return r[1] + (r[2] - r[1]) * random() end
local function inDemo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function say(text) if ns.addon and ns.addon.Print then ns.addon:Print(text) end end

local state = { lastSignal = nil, timer = nil, started = false, noticeTimer = nil, noticed = 0,
	stats = { signals = 0, v1Heard = 0, oldHeard = 0, resets = 0, notices = 0 } }
Upgrade.state = state

---------------------------------------------------------------------------------------------------------------------
-- The signal on the prefix of protocol 1 (SYN-34)
---------------------------------------------------------------------------------------------------------------------
-- The new sync engine runs here (M31.4): today's clients of protocol 2 get the signal too, Codec.ENGINE_TEXT on the prefix of
-- protocol 2, which they refuse as "newer" and so show the notice of a newer version that they already have (SPEC-29 §11.5, step 3).
function Upgrade.EngineOn() return ns.Engine ~= nil and ns.Engine.Live ~= nil and ns.Engine.Live.Mode() == "on" end

-- Queues the signal now. Returns true when it was queued.
function Upgrade:Signal()
	if inDemo() or not (ns.GuildKey and ns.GuildKey:Current()) then return false end
	local C, T = ns.Codec, ns.Transport
	if not (C and T and T.SendSignal) then return false end
	if Upgrade.EngineOn() then T:SendSignal("GUILD", C.ENGINE_TEXT, C.PREFIX, { key = "ENGINE" }) end   -- M31.4: to the clients of today's sync
	if not T:SendSignal("GUILD", C.UPGRADE_TEXT, C.V1_PREFIX, { key = "UPGRADE" }) then return false end
	state.lastSignal = now()
	state.stats.signals = state.stats.signals + 1
	return true
end

local function schedule(wait)
	if state.timer then return end
	state.timer = compat().NewTimer(wait, function()
		state.timer = nil
		local last = state.lastSignal
		if last and now() - last < Upgrade.SIGNAL_EVERY then   -- not yet: when the 30 minutes are over
			return schedule(Upgrade.SIGNAL_EVERY - (now() - last) + 1)
		end
		Upgrade:Signal()
	end)
end

-- A client of protocol 1 was heard (Transport's PROTOCOL_V1_HEARD), or, with the new engine on, a message of today's sync: it gets
-- the signal, at most once per SIGNAL_EVERY.
function Upgrade:OnV1Heard(old)
	if old then state.stats.oldHeard = state.stats.oldHeard + 1 else state.stats.v1Heard = state.stats.v1Heard + 1 Upgrade:ScheduleOldNotice() end
	if not Upgrade.AUTO then return end
	local last = state.lastSignal
	if last and now() - last < Upgrade.SIGNAL_EVERY then
		schedule(Upgrade.SIGNAL_EVERY - (now() - last) + between(Upgrade.SIGNAL_AFTER_V1))
	else
		schedule(between(Upgrade.SIGNAL_AFTER_V1))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The officers' notice of the members still on protocol 1 (SYN-62, M25.8)
---------------------------------------------------------------------------------------------------------------------
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end

-- For an officer: the guildmates heard on the prefix of protocol 1 in this session and not since on the new one, newest
-- first, as { name, at } with the roster's short name when the roster knows them. Empty for a member.
function Upgrade:OldClients()
	local T = ns.Transport
	if not (isOfficer() and T and T.V1Peers) then return {} end
	local out = {}
	for _, p in ipairs(T:V1Peers()) do
		local e = ns.Roster and ns.Roster.ByName and ns.Roster:ByName(p.name)
		out[#out + 1] = { name = e and (e.short or e.name) or p.name, at = p.at }
	end
	return out
end

-- "Ann, Bob" or, past OLD_NAMES, "Ann, Bob, … and 3 more".
function Upgrade.NamesText(list)
	local names, n = {}, #list
	for i = 1, math.min(n, Upgrade.OLD_NAMES) do names[i] = list[i].name end
	local text = table.concat(names, ", ")
	if n > Upgrade.OLD_NAMES then text = phrase("SYNC_OLD_MORE"):format(text, n - Upgrade.OLD_NAMES) end
	return text
end

local function openOld()
	if ns.Shell then ns.Shell:OpenView("actions") end
end

-- The Action Center row (provider `officer`, Data/OfficerOps.lua) while any member is still heard on protocol 1.
function Upgrade:ActionRows()
	local list = self:OldClients()
	if #list == 0 then return {} end
	local L = ns.L
	return { { key = "v1clients", urgency = 2, time = list[#list].at, mark = #list,
		title = L["SYNC_OLD_CLIENTS"]:format(#list), detail = L["SYNC_OLD_CLIENTS_DETAIL"]:format(Upgrade.NamesText(list)),
		open = openOld } }
end

-- Posts the officers' notice when more members are on protocol 1 than the last notice said. Returns true when it posted.
function Upgrade:OldNotice()
	local N = ns.Notify
	if inDemo() or not (N and N.Enabled and N.Enabled()) then return false end
	local list = self:OldClients()
	if #list == 0 then state.noticed = 0 return false end
	if #list <= state.noticed then return false end
	local entry = N:Post("officer", "v1", { key = "v1clients", text = "SYNC_OLD_CLIENTS_NOTE",
		args = { #list, Upgrade.NamesText(list) }, view = "actions",
		still = function() return #Upgrade:OldClients() > 0 end })
	state.noticed = #list
	if entry then state.stats.notices = state.stats.notices + 1 end
	return entry ~= nil
end

-- One notice per burst of logins: OLD_NOTICE_WAIT seconds after the first v1 client of the burst is heard.
function Upgrade:ScheduleOldNotice()
	if state.noticeTimer or not isOfficer() then return false end
	state.noticeTimer = compat().NewTimer(Upgrade.OLD_NOTICE_WAIT, function()
		state.noticeTimer = nil
		Upgrade:OldNotice()
	end)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The copy at the first start with protocol 2 (SYN-61)
---------------------------------------------------------------------------------------------------------------------
local function accountDB() return ns.Config and ns.Config.db and ns.Config.db.account or nil end

-- Makes the copy when this account has not started protocol 2 (or a later one) yet. Returns "done" (made now),
-- "failed" (could not be made: the reason is kept and the player told), "none" (nothing of the player's own to keep yet),
-- "already", "demo" or "nodb".
function Upgrade:FirstStart()
	if inDemo() then return "demo" end
	local db = accountDB()
	if type(db) ~= "table" or (ns.Config.readOnly and ns.Config.readOnly.account) then return "nodb" end
	local proto = ns.Codec and ns.Codec.PROTO or 2
	local mark = db.syncBackup
	if type(mark) == "table" and (tonumber(mark.proto) or 0) >= proto then return "already" end
	local text, why
	if ns.Backup and ns.Backup.Export then text, why = ns.Backup:Export() else why = "nobackup" end
	if type(text) ~= "string" then text = nil end
	local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
	db.syncBackup = { proto = proto, at = compat().ServerTime(), addon = type(version) == "string" and version:sub(1, 20) or nil,
		text = text, length = text and #text or nil, reason = not text and tostring(why or "?") or nil }
	if text then
		say(phrase("SYNC_UPGRADE_BACKUP"))
		return "done"
	end
	if why == "token" then return "none" end   -- a new account: nothing of its own to keep yet
	say(phrase("SYNC_UPGRADE_BACKUP_FAILED"))
	return "failed"
end

-- The copy kept, or nil: { proto, at, addon, text, length } (the text holds the account token: never printed or sent).
function Upgrade:Copy()
	local db = accountDB()
	return db and type(db.syncBackup) == "table" and db.syncBackup or nil
end

---------------------------------------------------------------------------------------------------------------------
-- /accord sync reset (SYN-64)
---------------------------------------------------------------------------------------------------------------------
-- Resets the sync state and computes it again. Returns a summary { sets, held, v1, manifest }.
function Upgrade:Reset()
	local out = { sets = 0, held = 0, v1 = 0, manifest = false }
	local S, M = ns.Store, ns.Manifest
	if S and M then
		for _, set in ipairs(S.SET_ORDER) do
			if M.Covers(set) then out.sets = out.sets + 1 end
		end
		out.manifest = M:Recompute() and true or false
	end
	if ns.Vouch then out.held = ns.Vouch:Reset() end
	if ns.Transport and ns.Transport.ResetV1Peers then out.v1 = ns.Transport:ResetV1Peers() end
	state.noticed = 0
	if ns.Sync and ns.Sync.ResetMemory then ns.Sync:ResetMemory() end
	state.stats.resets = state.stats.resets + 1
	return out
end

-- `/accord sync`: `reset` resets the sync state; anything else tells how.
function Upgrade.Command(input)
	local word = (input or ""):match("^%s*%S+%s+(%S+)")
	if word and word:lower() == "reset" then
		if not (ns.GuildKey and ns.GuildKey:Current()) then return say(phrase("SYNC_RESET_NO_GUILD")) end
		local r = Upgrade:Reset()
		return say(phrase("SYNC_RESET_DONE"):format(r.sets, r.held))
	end
	say(phrase("SYNC_RESET_USAGE"))
end

---------------------------------------------------------------------------------------------------------------------
-- Start, debug
---------------------------------------------------------------------------------------------------------------------
-- At login: the copy first (before the sync changes anything), then the first signal.
function Upgrade:Start()
	if not Upgrade.AUTO then return false end
	Upgrade:FirstStart()
	if not state.started and ns.GuildKey and ns.GuildKey:Current() then
		state.started = true
		schedule(between(Upgrade.SIGNAL_DELAY))
	end
	return true
end

function Upgrade:OnGuildChanged(key)
	if state.timer and state.timer.Cancel then state.timer:Cancel() end
	state.timer, state.started = nil, false
	if key and Upgrade.AUTO then
		state.started = true
		schedule(between(Upgrade.SIGNAL_DELAY))
	end
end

-- Counts only: never a name, never the copy's text.
function Upgrade:DebugLines()
	local copy = Upgrade:Copy()
	local copyText = "none"
	if copy then
		copyText = copy.text and ("kept (%d characters, protocol %s)"):format(copy.length or #copy.text, tostring(copy.proto))
			or ("not made (%s)"):format(tostring(copy.reason))
	end
	local v1 = ns.Transport and ns.Transport.V1Peers and #ns.Transport:V1Peers() or 0
	return {
		("Upgrade (SPEC-28 §9): protocol %s; v1 clients heard now %d (%d time(s) this session); messages of today's sync heard %d; signals sent %d%s; copy at the first v2 start: %s; resets %d; officers' notices %d"):format(
			tostring(ns.Codec and ns.Codec.PROTO), v1, state.stats.v1Heard, state.stats.oldHeard, state.stats.signals,
			state.lastSignal and (", the last %d s ago"):format(now() - state.lastSignal) or "", copyText, state.stats.resets,
			state.stats.notices),
	}
end

if ns.addon then
	ns.addon.Upgrade = Upgrade
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Upgrade", function() return Upgrade:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("PROTOCOL_V1_HEARD", function() Upgrade:OnV1Heard() end)
		ns.Bus:On("NET_MESSAGE", function(msg)   -- a client of today's sync, while the new engine runs here (M31.4)
			local T = ns.Transport
			if type(msg) == "table" and T and T.OLD_SYNC and T.OLD_SYNC[msg.t] and Upgrade.EngineOn() then Upgrade:OnV1Heard(true) end
		end)
		ns.Bus:On("GUILD_CHANGED", function(key) Upgrade:OnGuildChanged(key) end)
	end
	if ns.OnEnable then ns.OnEnable(function() Upgrade:Start() end) end
end
