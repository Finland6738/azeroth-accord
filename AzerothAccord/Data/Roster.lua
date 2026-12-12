-- Roster: the guild members as one list, merged from every source the client has (SPEC-05 §1, ADR 0010). Lua 5.1.
--
-- Sources, in the order they are merged for each member:
--   roster   GetGuildRosterInfo + GetGuildRosterLastOnline (Compat.Guild.Roster): name, rank, level, class, zone, notes,
--            online, last online, GUID.
--   club     C_Club.GetMemberInfo (Compat.Club.GuildMembers): profession1/2, discordInfo, bnetAccountId, memberId
--            [verify S2: the server may not fill them]. Joined to the roster row by GUID, else by character name.
--   shared   what the members' addons published: the `accounts` record says who has the addon and, since 2026-11-28,
--            the levels of the member's professions without any window (`profs`, Accounts.ProfsOf); the `recipes`
--            records (one per profession whose window the member opened) give them too, and the newer of the two wins
--            for a profession. They fill what the server does not (ADR 0010: native first, shared fills the gaps).
--   own      the player's own professions, always native (TradeSkill.OwnProfessions).
-- Every value says where it comes from (`source` on each profession, `discordSource`), so the interface can show it.
--
-- Cost: one pass over the roster and one over the club, whatever the guild size (at most 1000 members), then hash joins:
-- no call is made twice. The list is rebuilt lazily: GUILD_ROSTER_UPDATE and the stores only mark it dirty, and while a
-- view is watching (Roster:Watch) a rebuild follows after REBUILD_DELAY seconds, however many events came in.
-- `C_GuildInfo.GuildRoster()` is asked for at most every REQUEST_MIN seconds (ROS-03).
-- In the background (fix of 2026-11-28: no view open) the roster is asked for every BACKGROUND_EVERY seconds while the
-- character is in a guild and not in combat, and a change rebuilds the list after BACKGROUND_DELAY seconds (one rebuild
-- for a burst of events), so the modules that work without a window (the bank notices, inactivity, the accounts' "in
-- guild" flags, the alt guilds, the trust rules of what arrives) read a fresh roster and hear ROSTER_UPDATED.
--
-- Entry: { index, name, short, realm, guid, rankIndex, rankName, level, classFile, classID, zone, note, officerNote,
--          online, lastOnlineHours, isSelf, clubMemberId, bnetAccountId, discord, discordSource,
--          professions = { { id, name, rank, maxRank, source = "native"|"shared"|"own", time }, ... },
--          hasAddon, addonVersion }
-- In combat the list is never rebuilt (#580: one pass over a large guild takes more than a frame): readers get the list
-- built before it (IsComplete answers false meanwhile) and the rebuild follows the fight. Only a client that holds no
-- list yet builds one. In an instance the background rebuild waits INSTANCE_DELAY seconds instead.
-- The background rebuild (M25.2) is a job of the executor (Core/Executor.lua, SPEC-28 SYN-53): the reads, then the rows
-- one at a time, then the listeners of ROSTER_UPDATED one at a time, a little in each frame under its cap. The list read
-- meanwhile is the one before; a change that comes during the rebuild leaves the list stale (a generation counter), so
-- it is not lost; a reader's rebuild that finishes first wins over a slower one started before it.
-- A reader never rebuilds a list that exists (#685, 2026-12-12): it gets the list as it is, and a stale one past the gap
-- after the last rebuild starts the same job in the next frame. Only the first list is built in the reader's frame.
-- Whoever DECIDES on who is in the guild or on a rank (a write, a permission, data to delete) asks Roster:Member(guid)
-- instead: one member as the game gives it now, without a rebuild. Removals for who left ask IsComplete first, which is
-- false while the list is stale.
-- Bus: ROSTER_UPDATED(count) after every rebuild.
local ADDON_NAME, ns = ...
ns = ns or {}
local Roster = {}
ns.Roster, ns.modules = Roster, ns.modules or {}
ns.modules.Roster = Roster

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring

Roster.REQUEST_MIN = 15      -- seconds between two C_GuildInfo.GuildRoster() calls (ROS-03)
Roster.REBUILD_DELAY = 1     -- seconds a rebuild waits after the last change while a view is watching
Roster.BACKGROUND_EVERY = 300   -- seconds between two background requests of the roster (no view open)
Roster.BACKGROUND_DELAY = 120   -- seconds a background rebuild waits after a change (30 until 2026-12-06: 389
                                -- rebuilds in 4 h 21 min in the owner's report, with no page open most of the time)
Roster.INSTANCE_DELAY = 120     -- the same inside a dungeon, raid or battleground (#580)
-- A reader does not rebuild a stale list by itself sooner than this after the last rebuild (2026-12-06: the owner's
-- report showed 39 rebuilds in 280 seconds, most of them started by a reader a moment after a roster event or a
-- received record). It gets the list as it is and the rebuild already set follows. The offline tests set both to 0.
Roster.READ_MIN = 120           -- seconds, while no view watches (the background delay)
-- What a rebuild reads besides the roster itself is kept between rebuilds (2026-12-06): the guild club (professions
-- and Discord of every member, the most expensive read) for CLUB_EVERY seconds, and the professions the members
-- shared until a record of `recipes`, `accounts` or `contacts` changes. The offline tests set CLUB_EVERY to 0.
Roster.CLUB_EVERY = 300
Roster.SHARED_KEEP = true       -- false in the offline tests, which write records without the Store's event
Roster.WATCHED_MIN = 5          -- seconds, while a view watches
Roster.PACED_READS = true       -- false in the offline tests, which change something and look at once: a reader rebuilds
Roster.EVENTS = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "SKILL_LINES_CHANGED" }   -- a skill level up shows at once

local state = {
	list = {}, byGUID = {}, byName = {}, dirty = true, watchers = 0, timer = nil, lastRequest = nil,
	stale = 0, held = 0, paced = 0, lastMs = nil, maxMs = 0,
	fresh = nil, freshGen = nil, freshReads = 0,   -- GUID -> row of the game's roster read for Roster:Member
	gen = 0, listGen = -1, discarded = 0,   -- changes counted; the change the list was built after; slower builds dropped
	club = nil, clubAt = nil, clubReads = 0, sharedProfs = nil, sharedReads = 0,   -- kept between rebuilds
	clubGen = 0, sharedGen = 0,   -- counted when they are dropped: a read in slices begun before is not kept
	builds = 0, native = 0, shared = 0, online = 0, discord = 0, source = "none",
}
Roster.state = state

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function lower(s) return type(s) == "string" and s:lower() or nil end

-- "Name" and "Name-Realm" -> name, realm (nil when the name has no realm part).
-- A Forever full name may have a space ("Name Surname-Realm"): the realm is after the last hyphen (Compat.SplitName).
function Roster.SplitName(name)
	return compat().SplitName(name)
end

---------------------------------------------------------------------------------------------------------------------
-- Classes: the roster gives the class file ("MAGE"), the club the class id; each is derived from the other
---------------------------------------------------------------------------------------------------------------------
local classes
local function classTable()
	if classes then return classes end
	local found = { byID = {}, byFile = {}, names = {} }
	local list = compat().Classes()
	for _, c in ipairs(list or {}) do
		if c.file then found.byID[c.id] = c.file found.byFile[c.file] = c.id found.names[c.file] = c.name end
	end
	if list then classes = found end   -- an empty answer (too early at login) is not kept
	return found
end

-- The class file ("MAGE") of a class id, nil when the client does not say.
function Roster.ClassFile(classID)
	return classTable().byID[classID]
end

-- The player-facing class name of a class file ("Mage"), as the client spells it; the file name itself when unknown.
function Roster.ClassName(classFile)
	if type(classFile) ~= "string" then return nil end
	local name = classTable().names[classFile]
	if name then return name end
	return classFile:sub(1, 1) .. classFile:sub(2):lower()
end

---------------------------------------------------------------------------------------------------------------------
-- The role written in a public note (the roster's role icon, owner 2026-11-27)
---------------------------------------------------------------------------------------------------------------------
Roster.ROLE_WORDS = {
	tank = "tank",
	heal = "healer", healer = "healer", healing = "healer", cura = "healer", curatore = "healer", guaritore = "healer",
	dps = "damage", dd = "damage", melee = "damage", ranged = "damage", caster = "damage", damage = "damage",
}

-- "tank", "healer" or "damage": the first role word of `note`, read from the left, as a whole word in any case; nil
-- when there is none. Letters outside ASCII belong to their word; the punctuation of UTF-8 (dashes, quotes, dots)
-- separates words like any other.
function Roster.RoleFromNote(note)
	if type(note) ~= "string" then return nil end
	local text = note:gsub("\226[\128\129][\128-\191]", " "):gsub("\194[\128-\191]", " ")
	for word in text:gmatch("[%w\128-\255]+") do
		local role = Roster.ROLE_WORDS[word:lower()]
		if role then return role end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Shared data (ADR 0010: it fills the gaps the native source leaves)
---------------------------------------------------------------------------------------------------------------------
-- guid -> { { id = skillLine, name, rank, maxRank, source = "shared", time }, ... } from the `recipes` records
-- (M3 publishes them: one per character and profession) and the `profs` of the `accounts` records. A character whose
-- own record lists its professions has those two (a `recipes` record of another profession is an old one: dropped);
-- for each, the rank of the newer source wins. `yield`: called between the records; the list of them is made first, a
-- record written between two slices must not change the table that is walked.
local function recordsOf(S, set)
	local list = {}
	for id, rec in pairs(S:Records(set)) do if type(rec) == "table" then list[#list + 1] = { id, rec } end end
	return list
end
local function sharedProfessions(yield)
	local out, count = {}, 0
	local S = ns.Store
	if not S then return out, 0 end
	local fromAccounts = {}
	if ns.Accounts and ns.Accounts.ProfsOf then
		for _, held in ipairs(recordsOf(S, "accounts")) do
			local id, rec = held[1], held[2]
			if yield then yield() end
			if rec.id == id and rec.author == id and rec.del ~= true then
				local list = ns.Accounts.ProfsOf(rec)
				if #list > 0 then fromAccounts[id] = list end
			end
		end
	end
	for _, held in ipairs(recordsOf(S, "recipes")) do
		local rec = held[2]
		if yield then yield() end
		if type(rec.char) == "string" and type(rec.skillLine) == "number" and rec.del ~= true
			and (not ns.Recipes or ns.Recipes.IsPrimary(rec.skillLine)) then
			local list = out[rec.char]
			if not list then list = {} out[rec.char] = list end
			local name, rank, maxRank   -- checked like any text of others (review DAT-01)
			if ns.Recipes and ns.Recipes.SafeMeta then name, rank, maxRank = ns.Recipes.SafeMeta(rec) end
			list[#list + 1] = { id = rec.skillLine, name = name, rank = rank, maxRank = maxRank, source = "shared", time = rec.time,
				author = rec.author }
			count = count + 1
		end
	end
	for guid, levels in pairs(fromAccounts) do
		local byLine = {}
		for _, p in ipairs(out[guid] or {}) do byLine[p.id] = p end
		local list = {}
		for _, p in ipairs(levels) do
			local r = byLine[p.id]
			if r and type(r.rank) == "number" and (r.time or 0) > (p.time or 0) then
				r.name = r.name or p.name
				r.maxRank = r.maxRank or p.maxRank
				list[#list + 1] = r
			else
				p.name = p.name or (r and r.name) or nil
				list[#list + 1] = p
			end
		end
		if not out[guid] then count = count + #list end
		out[guid] = list
	end
	for _, list in pairs(out) do
		table.sort(list, function(a, b) return a.id < b.id end)
		while #list > 2 do table.remove(list) end   -- a character has two primary professions
	end
	return out, count
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
-- The real levels of `known` (the guild data's professions, whose rank may be missing) from `levels` (the member's own
-- client: shared records, or the player's own skill lines), matched by skill line id, else by name. Only a missing rank is
-- filled, unless `force` (the player's own skill lines are always the latest).
function Roster.MergeRanks(known, levels, force)
	for _, p in ipairs(known) do
		for _, q in ipairs(levels or {}) do
			local same = (p.id ~= nil and p.id == q.id)
				or (type(p.name) == "string" and type(q.name) == "string" and lower(p.name) == lower(q.name))
			if same and type(q.rank) == "number" and q.rank > 0 and (force or p.rank == nil) then
				p.rank, p.maxRank, p.rankSource = q.rank, q.maxRank, q.source
				break
			end
		end
	end
end

local scheduleRebuild   -- below
local function unsure() return ns.Role ~= nil and ns.Role.Unsure ~= nil and ns.Role:Unsure() end

-- Rebuilds the list from the client now. Returns the number of members. `yield` (a job of the executor): called
-- between the reads and the rows, it may put the rest off to the next frame.
function Roster:Build(yield)
	if #state.list > 0 and unsure() then return #state.list end   -- #683: the client has no roster now, the list stays stale
	local C = compat()
	local started = not yield and C and C.Millis() or nil   -- a rebuild in slices is timed by the executor
	local gen = state.gen
	local list, byGUID, byName = {}, {}, {}
	-- asked now, never the rows kept from before the event that made the list stale: it would pass for up to date
	local rows = C and C.Guild.InGuild() and C.Guild.Roster(true) or {}
	if yield then yield() end
	local club
	if C and #rows > 0 then
		local t = C.Now()
		-- read again after CLUB_EVERY, and at once when the number of members changed (somebody joined or left)
		if not state.club or not state.clubAt or t - state.clubAt >= Roster.CLUB_EVERY or state.clubRows ~= #rows then
			local clubGen = state.clubGen
			club = C.Club.GuildMembers(yield) or nil
			state.clubReads = state.clubReads + 1
			if state.clubGen == clubGen and not unsure() then state.club, state.clubAt, state.clubRows = club or false, t, #rows end
		else
			club = state.club or nil
		end
	end
	local clubByGUID, clubByName = {}, {}
	for _, info in ipairs(club or {}) do
		if type(info.guid) == "string" then clubByGUID[info.guid] = info end
		if type(info.name) == "string" then clubByName[lower(info.name)] = info end
	end
	if yield then yield() end
	local shared = Roster.SHARED_KEEP and state.sharedProfs or nil
	if not shared then
		local sharedGen = state.sharedGen
		shared = sharedProfessions(yield)
		state.sharedReads = state.sharedReads + 1
		if state.sharedGen == sharedGen then state.sharedProfs = shared end
	end
	if yield then
		yield()
		if #state.list > 0 and unsure() then return #state.list end   -- #683, meanwhile: what was read last may be empty
	end
	local S, classTbl = ns.Store, classTable()
	local nativeCount, sharedCount, onlineCount, discordCount = 0, 0, 0, 0
	local myGUID = C and C.Player.GUID()
	local sourceName = "none"

	for i, row in ipairs(rows) do
		if yield and i > 1 then yield() end
		local short, realm = Roster.SplitName(row.name)
		local info = (type(row.guid) == "string" and clubByGUID[row.guid]) or clubByName[lower(row.name)]
		if not info and short then info = clubByName[lower(short)] end
		local classFile = row.classFile or (info and info.classID and classTbl.byID[info.classID]) or classTbl.byID[row.classID]
		local e = {
			index = i, name = row.name, short = short, realm = realm, guid = row.guid or (info and info.guid),
			rankIndex = row.rankIndex, rankName = row.rankName, level = row.level, classFile = classFile,
			classID = row.classID or (info and info.classID) or (classFile and classTbl.byFile[classFile]) or nil,
			zone = row.zone, note = row.note, officerNote = row.officerNote, online = row.online == true,
			lastOnlineHours = row.lastOnlineHours, source = row.source, professions = {},
		}
		sourceName = row.source
		if e.online then onlineCount = onlineCount + 1 end
		e.isSelf = myGUID ~= nil and e.guid == myGUID
		if info then
			e.clubMemberId, e.bnetAccountId = info.memberId, info.bnetAccountId
			for _, p in ipairs(C.Club.Professions(info)) do
				-- WoW Forever's guild data gives rank 1 for everybody (found in game, 2026-11-26): a rank of 1 or less is
				-- not a level, the profession is known and its level comes from the member's own client, if shared
				local rank = (type(p.rank) == "number" and p.rank > 1) and p.rank or nil
				e.professions[#e.professions + 1] = { id = p.id, name = p.name, rank = rank, source = "native" }
			end
			local discord = C.Club.Discord(info)
			if discord then e.discord, e.discordSource = discord, "native" discordCount = discordCount + 1 end
		end
		if #e.professions > 0 then
			nativeCount = nativeCount + 1
			if e.guid and shared[e.guid] then Roster.MergeRanks(e.professions, shared[e.guid]) end
		elseif e.guid and shared[e.guid] then
			e.professions = {}
			for k, p in ipairs(shared[e.guid]) do e.professions[k] = p end   -- a copy: the kept list is not changed
			sharedCount = sharedCount + 1
		end
		if e.guid and S then
			local acc = S:Get("accounts", e.guid)
			if acc then
				e.hasAddon, e.addonVersion = true, type(acc.addonVersion) == "string" and acc.addonVersion or nil
				e.addonTime, e.addonAuthor = acc.time, acc.author   -- for the provenance label (M7.2)
				-- the average item level of the record (M19.6, SPEC-23 §6.1), while the switch `personal` is on
				if ns.ItemLevel and ns.ItemLevel.Enabled() then e.itemLevel = ns.Accounts and ns.Accounts.ItemLevelOf(acc) or nil end
			end
		end
		list[i] = e
		if e.guid then byGUID[e.guid] = e end
		if e.name then byName[lower(e.name)] = e end
	end

	-- the player's own professions are always known natively
	local me = myGUID and byGUID[myGUID]
	if me then
		local own = {}
		for _, p in ipairs(C.TradeSkill.OwnProfessions()) do
			own[#own + 1] = { id = p.skillLine, name = p.name, rank = p.rank, maxRank = p.maxRank, source = "own" }
		end
		if #me.professions == 0 then me.professions = own else Roster.MergeRanks(me.professions, own, true) end
	end
	if me and me.hasAddon == nil then me.hasAddon = true end
	if me and ns.ItemLevel then me.itemLevel = ns.ItemLevel:Of(myGUID) or me.itemLevel end   -- the own reading
	if me and me.addonVersion == nil then   -- the own version before the own record is published (fix of 2026-11-29)
		local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or nil
		me.addonVersion = type(v) == "string" and v or nil
	end

	if state.listGen > gen then   -- a reader rebuilt it after this one started: that list is newer
		state.discarded = state.discarded + 1
		return #state.list
	end
	state.list, state.byGUID, state.byName, state.dirty = list, byGUID, byName, state.gen ~= gen
	state.listGen = gen
	state.builds, state.native, state.shared, state.online, state.discord = state.builds + 1, nativeCount, sharedCount, onlineCount, discordCount
	state.source = club and #club > 0 and (sourceName .. "+club") or sourceName
	state.builtAt = C and C.Now() or nil

	-- what the first full pass taught about the [verify S2] club fields (a field nobody fills stays "unknown")
	if C and club and #club > 0 then
		if nativeCount > 0 then C:SetFeature("clubProfessions", "available", nativeCount .. " member(s) filled") end
		if discordCount > 0 then C:SetFeature("clubDiscord", "available", discordCount .. " member(s) filled") end
	end
	if yield and ns.Bus then ns.Bus:EmitPaced(yield, "ROSTER_UPDATED", #list) else emit("ROSTER_UPDATED", #list) end
	if state.dirty then scheduleRebuild() end   -- something changed while it was being built
	if started then   -- the rebuild with everything its listeners did at once
		state.lastMs = C.Millis() - started
		if ns.Perf then ns.Perf.Stop("roster", "rebuild", started) end
		if state.lastMs > state.maxMs then state.maxMs = state.lastMs end
	end
	return #list
end

---------------------------------------------------------------------------------------------------------------------
-- Access
---------------------------------------------------------------------------------------------------------------------

-- Seconds a rebuild must still wait after the last one (0 when it may run now).
local function rebuildWait()
	local C = compat()
	local gap = state.watchers > 0 and Roster.WATCHED_MIN or Roster.READ_MIN
	if gap <= 0 or #state.list == 0 or not (C and state.builtAt) then return 0 end
	local left = gap - (C.Now() - state.builtAt)
	return left > 0 and left or 0
end

-- A stale list for a reader: the reader gets it as it is, and the rebuild follows in slices: the one already set, in
-- combat (#580) and a moment after the last rebuild (READ_MIN, WATCHED_MIN), else one from the next frame on (#685).
-- Only a client that holds no list yet builds it here.
local function refresh(self)
	if not state.dirty then return end
	local C = compat()
	if #state.list > 0 and C and C.InCombat() then
		state.stale = state.stale + 1
		return
	end
	if rebuildWait() > 0 then
		state.held = state.held + 1
		scheduleRebuild()
		return
	end
	if Roster.PACED_READS and #state.list > 0 then
		state.paced = state.paced + 1
		scheduleRebuild(not unsure())   -- in doubt about the guild (#683) nothing can be built yet
		return
	end
	self:Build()
end

-- The members (rebuilt first when something changed). Do not modify the list: copies are the caller's business.
function Roster:Members()
	refresh(self)
	return state.list
end

function Roster:Count()
	return #self:Members()
end

-- true when something changed after the last rebuild (the next read, or the rebuild already set, brings it up to
-- date). For a listener that works a moment after ROSTER_UPDATED and must not start a rebuild of its own.
function Roster:IsStale()
	return state.dirty
end

-- true when the list holds every member of the guild. At login, while the client still loads, the roster is empty or
-- partial: nothing may be removed or closed then because a character is not in it.
function Roster:IsComplete()
	local C = compat()
	if not C then return false end
	local have = self:Count()
	local total = C.Guild.RosterCount()
	if unsure() then return false end   -- #683
	if state.dirty then return false end   -- a list from before the fight: nothing is removed because of it
	return have > 0 and type(total) == "number" and have >= total
end

function Roster:ByGUID(guid)
	refresh(self)
	return guid and state.byGUID[guid] or nil
end

-- One member as the game gives it now, or nil when it is not in the guild: for whoever decides on that or on a rank in
-- the same call. The entry of the list while the list is up to date or says the same; else a copy of it with what the
-- game says now (without the professions and the addon for somebody the list does not have yet). The roster of the game
-- is read once for all the questions asked after one change, also in combat. The list answers when the game does not:
-- no guild for a moment (#683), no rows, or fewer than it counts.
local NOW = { "name", "rankIndex", "rankName", "level", "zone", "note", "officerNote", "online", "lastOnlineHours" }
function Roster:Member(guid)
	refresh(self)
	if type(guid) ~= "string" then return nil end
	local e = state.byGUID[guid]
	local C = compat()
	if not state.dirty or not C or unsure() then return e end
	if state.freshGen ~= state.gen then
		local rows = C.Guild.InGuild() and C.Guild.Roster(true) or {}
		if #rows == 0 then return e end
		local map = {}
		for _, row in ipairs(rows) do if row.guid then map[row.guid] = row end end
		state.fresh, state.freshGen, state.freshReads = map, state.gen, state.freshReads + 1
		state.freshAll = #rows >= (tonumber((C.Guild.RosterCount())) or 0)
	end
	local row = state.fresh[guid]
	if not row then return not state.freshAll and e or nil end
	local same = e ~= nil
	for _, field in ipairs(NOW) do if same and e[field] ~= row[field] then same = false end end
	if same then return e end
	local out = { professions = {}, guid = guid, classFile = row.classFile, classID = row.classID, source = row.source,
		isSelf = guid == C.Player.GUID() }
	for k, v in pairs(e or {}) do out[k] = v end
	for _, field in ipairs(NOW) do out[field] = row[field] end
	out.online = row.online == true
	out.short, out.realm = Roster.SplitName(row.name)
	return out
end

-- By "Name" or "Name-Realm" (the roster's own spelling first, then the name without the realm when it is unambiguous).
function Roster:ByName(name)
	refresh(self)
	if type(name) ~= "string" then return nil end
	local e = state.byName[lower(name)]
	if e then return e end
	local short = Roster.SplitName(name)
	local found
	for _, m in ipairs(state.list) do
		if m.short and lower(m.short) == lower(short) then
			if found then return nil end   -- ambiguous
			found = m
		end
	end
	return found
end

---------------------------------------------------------------------------------------------------------------------
-- Refresh: asking the server (throttled) and rebuilding after changes
---------------------------------------------------------------------------------------------------------------------
-- Asks the server for a fresh roster, at most every REQUEST_MIN seconds unless `force`. Returns true when it asked.
function Roster:Request(force)
	local C = compat()
	if not C then return false end
	local t = C.Now()
	if not force and state.lastRequest and t - state.lastRequest < Roster.REQUEST_MIN then return false end
	if C.Guild.RequestRoster() ~= C.AVAILABLE then return false end
	state.lastRequest = t
	return true
end

-- While a view watches, a rebuild follows REBUILD_DELAY seconds after a change; with none, BACKGROUND_DELAY seconds
-- after it, INSTANCE_DELAY in an instance (a view that appears meanwhile reads Members, which rebuilds a stale list at
-- once). A rebuild is never started in combat.
-- `soon`: only the gap after the last rebuild is waited for (a reader asked, #685); it has a timer of its own, so it
-- does not wait for the one already set.
scheduleRebuild = function(soon)
	local C = compat()
	if not (C and C.After) then return end
	local watched = state.watchers > 0
	-- a watched change does not wait for a background rebuild that is already set (its timer then finds nothing to do)
	if soon then
		if state.soonTimer then return end
	elseif state.timer or (not watched and state.bgTimer) then return end
	local key = soon and "soonTimer" or watched and "timer" or "bgTimer"
	state[key] = true
	local delay = soon and 0 or (watched and Roster.REBUILD_DELAY
		or (C.InInstance and C.InInstance() and Roster.INSTANCE_DELAY or Roster.BACKGROUND_DELAY))
	local wait = rebuildWait()
	if wait > delay then delay = wait + 0.05 end   -- never sooner than the gap after the last rebuild
	local scheduled = C.After(delay, function()
		state[key] = nil
		if not state.dirty then return end
		if C.InCombat and C.InCombat() then return scheduleRebuild() end
		if #state.list > 0 and unsure() then return scheduleRebuild() end
		if rebuildWait() > 0 then return scheduleRebuild(true) end   -- a reader rebuilt it meanwhile: after the gap
		-- in slices, under the executor's cap (SPEC-28 SYN-53)
		if ns.Executor then
			ns.Executor:Run("write", "roster rebuild", function(yield)
				if not state.dirty then return end
				if rebuildWait() > 0 then return scheduleRebuild(true) end   -- another job rebuilt it while this one waited
				Roster:Build(yield)
			end, { key = "roster", instance = true })   -- also in an instance, where the readers rebuilt it until #685
		else
			Roster:Build()
		end
	end)
	if not scheduled then state[key] = nil end
end

-- The background request (every BACKGROUND_EVERY seconds): in a guild, out of combat, throttled by Request itself.
function Roster:BackgroundTick()
	local C = compat()
	if not C or (C.InCombat and C.InCombat()) then return false end
	if not (ns.Role and ns.Role:InGuild()) then return false end
	if ns.Demo and ns.Demo:IsActive() then return false end
	return self:Request()
end

function Roster:StartBackground()
	if state.ticker then return true end
	local C = compat()
	state.ticker = C and C.NewTicker and C.NewTicker(Roster.BACKGROUND_EVERY, function() Roster:BackgroundTick() end) or nil
	return state.ticker ~= nil
end

-- The roster, the club or the shared records changed: the list is stale. `rosterOnly`: a roster event of the game, the
-- shared records did not change (what is kept of them stays).
function Roster:MarkDirty(rosterOnly)
	state.dirty = true
	state.gen = state.gen + 1
	if rosterOnly ~= true then state.sharedProfs, state.sharedGen = nil, state.sharedGen + 1 end
	scheduleRebuild()
end

-- A view that shows the roster calls Watch when it appears and Unwatch when it goes: while watched, changes rebuild the
-- list by themselves and the first Watch asks the server for fresh data.
function Roster:Watch()
	state.watchers = state.watchers + 1
	self:Request()
	if state.dirty then scheduleRebuild() end
end

function Roster:Unwatch()
	if state.watchers > 0 then state.watchers = state.watchers - 1 end
end

function Roster:Reset()
	state.list, state.byGUID, state.byName, state.dirty = {}, {}, {}, true
	state.club, state.clubAt, state.sharedProfs = nil, nil, nil
	state.clubGen, state.sharedGen = state.clubGen + 1, state.sharedGen + 1
	state.fresh, state.freshGen = nil, nil
	state.gen = state.gen + 1
	state.listGen = state.gen   -- a rebuild started before is of the old guild: it is dropped
end

function Roster:DebugLines()
	local watched = state.watchers > 0 and ", watched" or (state.ticker and ", background" or "")
	if state.builds == 0 then return { "Roster: not built yet" .. watched } end
	return {
		("Roster: %d member(s), %d online, source %s, %d build(s)%s"):format(#state.list, state.online, state.source, state.builds, watched),
		("  rebuild cost: last %.1f ms, worst %.1f ms; stale list read in combat %d time(s), a moment after a rebuild %d time(s), before one in slices %d; fresh reads %d"):format(
			state.lastMs or 0, state.maxMs, state.stale, state.held, state.paced, state.freshReads),
		("  professions: %d member(s) native, %d shared; Discord native for %d"):format(state.native, state.shared, state.discord),
		("  read for the rebuilds: the guild club %d time(s), the shared professions %d time(s)"):format(state.clubReads, state.sharedReads),
	}
end

if ns.addon then
	ns.addon.Roster = Roster
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Roster", function() return Roster:DebugLines() end) end
	ns.EmbedEvents(Roster)
	for _, event in ipairs(Roster.EVENTS) do
		-- a skill of this character changed: the club is read again too
		Roster:RegisterEvent(event, function()
			if event == "SKILL_LINES_CHANGED" then state.club, state.clubGen = nil, state.clubGen + 1 end
			Roster:MarkDirty(event == "GUILD_ROSTER_UPDATE")
		end)
	end
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() Roster:Reset() end)
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == "recipes" or set == "accounts" or set == "contacts" then Roster:MarkDirty() end
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Roster:StartBackground() end) end
end
