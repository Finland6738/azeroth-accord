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
--
-- A known key may read empty for a moment (#683): around a PLAYER_GUILD_UPDATE the client may say "no guild", or a guild
-- without its name, and give the same guild again a moment later. That is a doubt, not a leave: the role and the key
-- stay, nothing is emitted, and the client is read again on every guild event and after LOSS_READS[1], then LOSS_READS[2]
-- seconds; only when every read agrees is the loss real. Another guild's name is never a doubt: it counts at once. While
-- the doubt lasts (Role:Unsure) nothing of the guild may be sent, nor read from the client and written under the old key.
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
Role.LOSS_READS = { 3, 10 }   -- seconds between the reads that confirm the loss of a known guild key (#683)

local doubt = { since = nil, epoch = 0 }   -- since: Compat.Now() of the first read without the known key
local stats = { lost = 0, guild = 0, name = 0, realm = 0, ignored = 0, confirmed = 0, changes = 0, longest = 0, lastAt = nil }
Role.stats = stats

local function clock() return ns.Compat and ns.Compat.Now and ns.Compat.Now() or 0 end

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

-- Why `key`, read now, may be a passing answer of the client instead of a change: "guild" (it says no guild), "name" (a
-- guild without a name), "realm" (the same name, but the client does not tell the guild's own realm); nil when it counts.
local function doubtful(key)
	local old = current.guildKey
	if old == nil or key == old then return nil end
	local Guild = ns.Compat and ns.Compat.Guild
	if not Guild then return nil end
	if key == nil then return Guild.InGuild() and "name" or "guild" end
	local _, name = ns.GuildKey.Split(key)
	local _, oldName = ns.GuildKey.Split(old)
	if name == oldName and Guild.GuildRealm() == nil then return "realm" end
	return nil
end

-- Read number `n` after the start of a doubt; the last one decides. Returns false when the client gives no timer.
local function readAgain(n)
	local epoch = doubt.epoch
	local wait = Role.LOSS_READS[n]
	if not (wait and ns.Compat and ns.Compat.After) then return false end
	return ns.Compat.After(wait, function()
		if epoch ~= doubt.epoch then return end   -- the key came back, or another guild's
		if n >= #Role.LOSS_READS then Role:Refresh(true) return end
		if ns.Compat.Guild.InGuild() and ns.Roster and ns.Roster.Request then ns.Roster:Request() end   -- may bring the name
		Role:Refresh()
		if epoch == doubt.epoch and not readAgain(n + 1) then Role:Refresh(true) end
	end) and true or false
end

-- Starts a doubt. Returns false when it cannot be checked later: then the read counts now.
local function startDoubt(why)
	doubt.epoch = doubt.epoch + 1
	if not readAgain(1) then return false end
	doubt.since = clock()
	stats.lost, stats[why], stats.lastAt = stats.lost + 1, stats[why] + 1, doubt.since
	return true
end

local function endDoubt(key)
	if not doubt.since then return end
	ns.Compat.Guild.Forget()   -- a roster read in between may be empty
	if key == current.guildKey then
		stats.ignored = stats.ignored + 1
		stats.longest = math.max(stats.longest, clock() - doubt.since)
	else
		stats.confirmed = stats.confirmed + 1
	end
	doubt.since, doubt.epoch = nil, doubt.epoch + 1
end

-- The new sync engine answers for the modules and is not certain of the guild now (Engine/Guild.lua).
local function engineUnsure()
	local live = ns.Engine and ns.Engine.Live
	local session = live and not live.state.side and live.state.session
	return session and session:State() == "uncertain" and not (ns.Demo and ns.Demo:IsActive()) or false
end

-- true while the client does not give the known guild key and the loss is not confirmed yet (#683). It asks the client
-- too: a module may read the guild before the event that tells Role.
function Role:Unsure()
	if doubt.since == nil and current.guildKey ~= nil and ns.Compat and not ns.Compat.Guild.InGuild() then Role:Refresh() end
	return doubt.since ~= nil or engineUnsure()
end

-- A loading screen during a doubt: the guild may arrive after it, so the reads start again.
function Role:OnEnteringWorld()
	if doubt.since then
		doubt.epoch = doubt.epoch + 1
		if not readAgain(1) then return Role:Refresh(true) end
	end
	return Role:Refresh()
end

-- Recomputes; emits ROLE_CHANGED (and GUILD_CHANGED) only on a change. Returns true when something changed. `final`: what
-- the client says now counts, also when a known key is gone (the last read of a doubt; demo mode, which swaps the client).
function Role:Refresh(final)
	local role, key = Role.Compute()
	-- the new sync engine (Engine/Live.lua) opens its file some seconds after the login: for the modules the guild is known from then
	-- on, or they would find no record and write their own once more. It also says whether another name is another guild, or this one
	-- with a new name (M31.8): until it does, the guild is the one of before, in doubt
	local live = ns.Engine and ns.Engine.Live
	if key and live then key = live.Name(key) end
	local why = not final and doubtful(key)
	if why and (doubt.since or startDoubt(why)) then return false end
	endDoubt(key)
	local oldRole, oldKey = current.role, current.guildKey
	local changed = role ~= oldRole or key ~= oldKey
	current.role, current.guildKey, computed = role, key, true
	if role ~= "none" and key == nil then Role:WaitForName() else retry.n = 0 end
	if changed and ns.Bus then
		ns.Bus:Emit("ROLE_CHANGED", role, key, oldRole, oldKey)
		if key ~= oldKey then
			stats.changes = stats.changes + 1
			ns.Compat.Guild.Forget()   -- the rows kept are the other guild's
			ns.Bus:Emit("GUILD_CHANGED", key, oldKey)
		end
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
	if doubt.since then waiting = (", not given by the game for %.0f s: reading again"):format(clock() - doubt.since) end
	local last = stats.lastAt and ("%.0f s ago"):format(clock() - stats.lastAt) or "never"
	return {
		"Role: " .. Role:Get() .. ", guild key known: " .. (Role:GuildKey() and "yes" or "no") .. waiting,
		("  known guild key read empty: %d time(s) (no guild %d, no name %d, no realm %d), last %s; ignored %d (longest %.1f s), confirmed %d; real changes of the key %d (the login is one)"):format(
			stats.lost, stats.guild, stats.name, stats.realm, last, stats.ignored, stats.longest, stats.confirmed, stats.changes),
	}
end

if ns.addon then
	ns.addon.Role = Role
	ns.EmbedEvents(Role)   -- its own registrations: other modules may listen to the same events
	for _, event in ipairs(Role.EVENTS) do
		Role:RegisterEvent(event, function()
			if event == "PLAYER_ENTERING_WORLD" then Role:OnEnteringWorld() else Role:Refresh() end
		end)
	end
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Role", function() return Role:DebugLines() end) end
end
