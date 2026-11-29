-- Role: what the character is in its guild (SPEC-00 §5) and which guild its data belongs to. Lua 5.1.
-- Adapted from Azeroth Guild Finder (Core/Role.lua), same owner, GPL-3.0 (ADR 0018); the panel matrix of the original
-- is left out (every Accord view is for every member; officer actions are checked where they happen).
-- The role comes only from the client, through Compat. It is recomputed on the guild events (and once the roster is
-- loaded at login); ROLE_CHANGED is emitted on the Bus only when the role or the guild key changed, and GUILD_CHANGED
-- when the guild key changed.
--
-- The guild's name may be unknown at login (fix of 2026-11-28): IsInGuild is true at once, but GetGuildInfo and the guild
-- club give the name only once the server has sent the guild, and without an Accord window open nobody asked for the
-- roster, so no GUILD_ROSTER_UPDATE came and the key stayed nil for the whole session: the sync, the own `accounts`
-- record and every per-guild table waited for a window. Now the club events refresh too, and while the character is in a
-- guild whose name is not known, the roster is asked for (Roster:Request, throttled) and the key read again after
-- RETRY[1], RETRY[2], ... seconds, then every RETRY[#RETRY] seconds until it is known.
local ADDON_NAME, ns = ...
ns = ns or {}
local Role = {}
ns.Role, ns.modules = Role, ns.modules or {}
ns.modules.Role = Role

Role.NONE, Role.MEMBER, Role.OFFICER, Role.GM = "none", "member", "officer", "gm"

Role.EVENTS = { "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "GUILD_RANKS_UPDATE", "PLAYER_ENTERING_WORLD",
	"INITIAL_CLUBS_LOADED", "CLUB_ADDED", "CLUB_UPDATED" }   -- the guild club may bring the name before the roster does
Role.RETRY = { 3, 10, 30, 60 }   -- seconds between two reads while the guild's name is unknown (the last one repeats)

local current = { role = "none", guildKey = nil }
local computed = false
local retry = { timer = false, n = 0 }
Role.retry = retry

-- Reads the client: role, guildKey (nil without a guild or while the guild name is not known yet).
function Role.Compute()
	local Compat = ns.Compat
	local role = "none"
	if Compat and Compat.Guild.InGuild() then
		if Compat.Guild.IsGuildLeader() then role = "gm"
		elseif Compat.Guild.IsOfficer() then role = "officer"
		else role = "member" end
	end
	local key = role ~= "none" and ns.GuildKey and ns.GuildKey.Compute() or nil
	return role, key
end

-- Recomputes; emits ROLE_CHANGED (and GUILD_CHANGED) only on a change. Returns true when something changed.
function Role:Refresh()
	local role, key = Role.Compute()
	local oldRole, oldKey = current.role, current.guildKey
	local changed = role ~= oldRole or key ~= oldKey
	current.role, current.guildKey, computed = role, key, true
	if role ~= "none" and key == nil then Role:WaitForName() else retry.n = 0 end
	if changed and ns.Bus then
		ns.Bus:Emit("ROLE_CHANGED", role, key, oldRole, oldKey)
		if key ~= oldKey then ns.Bus:Emit("GUILD_CHANGED", key, oldKey) end
	end
	return changed
end

-- In a guild whose name is not known yet: asks the server for the roster (its answer carries the name) and reads again
-- later. One timer at a time; Refresh stops it once the key is known or the character left the guild.
function Role:WaitForName()
	if retry.timer or not (ns.Compat and ns.Compat.After) then return end
	retry.n = retry.n + 1
	local wait = Role.RETRY[math.min(retry.n, #Role.RETRY)]
	retry.timer = true
	local ok = ns.Compat.After(wait, function()
		retry.timer = false
		if current.role == "none" or current.guildKey ~= nil then return end
		if ns.Roster and ns.Roster.Request then ns.Roster:Request() else ns.Compat.Guild.RequestRoster() end
		Role:Refresh()
	end)
	if not ok then retry.timer = false end
end

function Role:Get()
	if not computed then Role:Refresh() end
	return current.role
end

function Role:GuildKey()
	if not computed then Role:Refresh() end
	return current.guildKey
end

function Role:InGuild() return Role:Get() ~= "none" end

-- Officers and the Guild Master: the notary of the likes, bank approvals (SPEC-00 §5).
function Role:IsOfficer()
	local role = Role:Get()
	return role == "officer" or role == "gm"
end

function Role:DebugLines()
	local waiting = (Role:InGuild() and not Role:GuildKey()) and (", waiting for the guild's name (" .. retry.n .. " read(s))") or ""
	return { "Role: " .. Role:Get() .. ", guild key known: " .. (Role:GuildKey() and "yes" or "no") .. waiting }
end

if ns.addon then
	ns.addon.Role = Role
	LibStub("AceEvent-3.0"):Embed(Role)   -- its own registrations: other modules may listen to the same events
	for _, event in ipairs(Role.EVENTS) do
		Role:RegisterEvent(event, function() Role:Refresh() end)
	end
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Role", function() return Role:DebugLines() end) end
end
