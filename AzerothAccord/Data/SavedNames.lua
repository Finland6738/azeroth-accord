-- SavedNames: the names in the files of this computer, brought to one form once (M41.2, ADR 0065, SPEC-11 §6.6). Lua 5.1.
--
-- On a client without realms the addon writes the name of a player in its files as "Anna-Bell-Forever" (Compat.SavedName). Files of
-- v1.0.4 and before have "Anna Bell". This module rewrites those, some seconds after the login, as a job of the Executor: not in a
-- fight, not in an instance, in slices. Nothing waits for it, because every reader takes both forms (Compat.WithoutForever).
--
-- What    Ten tables where the name is one text, and four that have the realm beside it. By holder:
--           ahouse         scans[realm][house][src].who (the scans of the auction house, in the account's file)
--           a guild        digest.roster[GUID], bankreqNames[GUID]
--           its officer    queue[].name, snap.m[GUID].n
--           personal       partners[guild key].p[GUID].n
--           char           groups.apps[listing][NAME], groups.roles[NAME], groups.declined[listing][NAME], groups.mine[listing].leader
--           by entry       chars[realm][GUID].name of the account; chars[GUID].name, inventory[realm][GUID].name and
--                          blacklist.list[id].name of the personal file. The realm stays where it is; only a saved realm "Forever"
--         Every guild of the file, not only the current one. Nothing that is sent, signed, hashed or part of an id.
-- Copy    What a name was stays for KEEP days in `namesBefore` of its holder: { at = server time of the first change, <table> =
--         { [the entry's key] = the old name } }, and for the three tables whose KEY is the name the whole old entries. It is inside the
--         holder so that it goes wherever the holder goes (a demotion, another name of the guild). In the four, each entry has its
--         own: `nameBefore` = { at, name }, gone with a character that the player deletes.
-- Stop    Each name is changed whole, with its copy, between two pauses. A logout, a /reload or an error leaves some names in the old
--         form, which are read as before; the next login goes on. A file that is done has nothing to change, so no mark says "done": a
--         mark would be wrong for the player who goes back to v1.0.4 for a while.
-- Doubt   A name that is not sure ("Anna Moss-Lind", "Anna") stays as it is.
local ADDON_NAME, ns = ...
ns = ns or {}
local SavedNames = {}
ns.SavedNames, ns.modules = SavedNames, ns.modules or {}
ns.modules.SavedNames = SavedNames

local type, pairs, ipairs, next, tostring, max = type, pairs, ipairs, next, tostring, math.max

SavedNames.KEEP = 30 * 86400   -- seconds the copy of the old names is kept
SavedNames.START = 10          -- seconds after the login
SavedNames.AGAIN, SavedNames.TRIES = 30, 10   -- while the client has not said who the player is
SavedNames.SLICE = 10          -- names between two pauses

local state = { changed = 0, joined = 0, left = 0, runs = 0 }
SavedNames.state = state

local function compat() return ns.Compat end
local function pause(yield) if yield then yield() end end

-- true for a name that is not in the form of the files yet.
local MARK = "-Forever"
local function old(name) return type(name) == "string" and name ~= "" and (name:sub(-#MARK) ~= MARK or name:find(" ", 1, true) ~= nil) end

---------------------------------------------------------------------------------------------------------------------
-- The copy
---------------------------------------------------------------------------------------------------------------------
local function copyOf(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = copyOf(v) end
	return out
end

-- Keeps what `id` of the table `label` was; the first copy counts.
local function remember(holder, label, id, value)
	local before = holder.namesBefore
	if type(before) ~= "table" then
		before = { at = compat().ServerTime() }
		holder.namesBefore = before
	end
	if type(before[label]) ~= "table" then before[label] = {} end
	if before[label][id] == nil then before[label][id] = copyOf(value) end
end

local function forget(holder, t)
	local before = holder.namesBefore
	if type(before) == "table" and type(before.at) == "number" and t - before.at > SavedNames.KEEP then holder.namesBefore = nil end
end

---------------------------------------------------------------------------------------------------------------------
-- The two kinds of table
---------------------------------------------------------------------------------------------------------------------
-- The name is a value: `map[key]` itself, or the field `field` of the entry. `idOf(key, entry)`: its key in the copy, for entries that
-- have no lasting key. `exact`: the name may be published later, so it must read back as the same text.
local function values(holder, label, map, field, exact, yield, idOf)
	if type(map) ~= "table" then return end
	local list
	for key, entry in pairs(map) do
		local name = entry
		if field then name = type(entry) == "table" and entry[field] or nil end
		if old(name) then
			list = list or {}
			list[#list + 1] = { key = key, entry = entry, id = idOf and idOf(key, entry) or key }
		end
	end
	for i, e in ipairs(list or {}) do
		local at, key = field and e.entry or map, field or e.key
		local name = at[key]   -- it may have changed during a pause
		if old(name) then
			local saved = compat().SavedName(name, exact)
			if saved ~= name then
				remember(holder, label, e.id, name)
				at[key] = saved
				state.changed = state.changed + 1
			else
				state.left = state.left + 1
			end
		end
		if i % SavedNames.SLICE == 0 then pause(yield) end
	end
	pause(yield)
end

-- The name is the key. Two forms of one player become one entry: join(a, b). No pause: these tables are small.
local function keys(holder, label, map, join, prefix)
	if type(map) ~= "table" then return end
	local list = {}
	for name in pairs(map) do if old(name) then list[#list + 1] = name end end
	for _, name in ipairs(list) do
		local saved = compat().SavedName(name)
		if saved ~= name then
			local entry, other = map[name], map[saved]
			remember(holder, label, prefix .. name, entry)
			if other ~= nil then
				remember(holder, label, prefix .. saved, other)
				entry = join(entry, other)
				state.joined = state.joined + 1
			end
			map[name], map[saved] = nil, entry
			state.changed = state.changed + 1
		else
			state.left = state.left + 1
		end
	end
end

-- The tables with the realm beside the name: `list` = { { entry, realm }, ... }. v1.0.4 takes the saved form of another character for a
-- new name and leaves the first name alone: then the copy gives the surname back.
local function beside(list, t, yield)
	for i, pair in ipairs(list) do
		local e, realm = pair[1], pair[2]
		local copy = type(e.nameBefore) == "table" and type(e.nameBefore.name) == "string" and e.nameBefore or nil
		if copy and type(copy.at) == "number" and t - copy.at > SavedNames.KEEP then e.nameBefore, copy = nil, nil end
		if realm == compat().Player.NO_REALM and old(e.name) then
			local whole = copy and copy.name:match("^(%S+) ") == e.name and copy.name or e.name
			local saved = compat().PairSaved(whole, realm)
			if saved ~= e.name then
				if not copy then e.nameBefore = { at = t, name = e.name } end
				e.name = saved
				state.changed = state.changed + 1
			else
				state.left = state.left + 1
			end
		end
		if i % SavedNames.SLICE == 0 then pause(yield) end
	end
	pause(yield)
end

-- { [realm] = { [GUID] = entry } } and { [id] = entry with its realm } as the list of `beside`.
local function byRealm(map, out)
	for realm, list in pairs(type(map) == "table" and map or {}) do
		for _, e in pairs(type(list) == "table" and list or {}) do if type(e) == "table" then out[#out + 1] = { e, realm } end end
	end
	return out
end
local function byEntry(map, out)
	for _, e in pairs(type(map) == "table" and map or {}) do if type(e) == "table" then out[#out + 1] = { e, e.realm } end end
	return out
end

-- The entry with the later `at` first. What is no table, or has no time, comes second.
local function byTime(a, b)
	local ta = type(a) == "table" and type(a.at) == "number" and a.at or -1
	local tb = type(b) == "table" and type(b.at) == "number" and b.at or -1
	if tb > ta then return b, a end
	return a, b
end

-- A request: the later one with its roles; what it does not say (comment, level, character, reads messages) comes from the other.
local function joinRequest(a, b)
	local new, before = byTime(a, b)
	if type(new) == "table" and type(before) == "table" then
		for _, k in ipairs({ "c", "l", "guid", "a" }) do if new[k] == nil then new[k] = before[k] end end
	end
	return new
end

-- Who was accepted: the later one, and "joined" when either says so.
local function joinAccepted(a, b)
	local new, before = byTime(a, b)
	if type(new) == "table" and type(before) == "table" and before.joined then new.joined = true end
	return new
end

-- When a request was declined: the later time, so that the wait is never shorter.
local function joinTime(a, b)
	if type(a) ~= "number" then return b end
	if type(b) ~= "number" then return a end
	return max(a, b)
end

---------------------------------------------------------------------------------------------------------------------
-- The pass
---------------------------------------------------------------------------------------------------------------------
local function account(db, t, yield)
	local house, scans = db.ahouse, {}
	if type(house) ~= "table" or type(house.v) == "number" and ns.AH and house.v > ns.AH.VERSION then house = {} end   -- of a newer version: not ours
	forget(house, t)
	for realm, houses in pairs(type(house.scans) == "table" and house.scans or {}) do
		for name, sources in pairs(type(houses) == "table" and houses or {}) do
			for src, scan in pairs(type(sources) == "table" and sources or {}) do
				scans[tostring(realm) .. "/" .. tostring(name) .. "/" .. tostring(src)] = scan
			end
		end
	end
	values(house, "scans", scans, "who", false, yield)
	beside(byRealm(db.chars, {}), t, yield)
	local guilds = {}   -- a pause may bring a new one
	for _, data in pairs(type(db.guilds) == "table" and db.guilds or {}) do guilds[#guilds + 1] = data end
	for _, data in ipairs(guilds) do
		if type(data) == "table" then
			forget(data, t)
			values(data, "roster", type(data.digest) == "table" and data.digest.roster, nil, false, yield)
			values(data, "bankreqNames", data.bankreqNames, nil, true, yield)
			local officer = data.officer
			if type(officer) == "table" then
				forget(officer, t)
				values(officer, "queue", officer.queue, "name", false, yield, function(i, e) return e.n or i end)
				values(officer, "snap", type(officer.snap) == "table" and officer.snap.m, "n", true, yield)
			end
		end
	end
end

local function personal(db, t, yield)
	beside(byEntry(type(db.blacklist) == "table" and db.blacklist.list, byRealm(db.inventory, byEntry(db.chars, {}))), t, yield)
	local guilds = {}
	for _, g in pairs(type(db.partners) == "table" and db.partners or {}) do guilds[#guilds + 1] = g end
	for _, g in ipairs(guilds) do
		if type(g) == "table" then
			forget(g, t)
			values(g, "partners", g.p, "n", false, yield)
		end
	end
end

local function char(db, t, yield)
	forget(db, t)
	local g = db.groups
	if type(g) ~= "table" then return end
	for id, map in pairs(type(g.apps) == "table" and g.apps or {}) do keys(db, "apps", map, joinRequest, tostring(id) .. "/") end
	for id, map in pairs(type(g.declined) == "table" and g.declined or {}) do keys(db, "declined", map, joinTime, tostring(id) .. "/") end
	keys(db, "roles", g.roles, joinAccepted, "")
	values(db, "mine", g.mine, "leader", false, yield)
end

-- Changes what is still in the old form, in every file that may be written. Returns how many names changed.
function SavedNames:Run(yield)
	local Config = ns.Config
	if not (Config and Config.db and compat().Player.NoRealms()) or (ns.Demo and ns.Demo:IsActive()) then return 0 end
	local before, t = state.changed, compat().ServerTime()
	state.runs, state.left = state.runs + 1, 0
	local db = { account = Config.db.account, personal = Config.db.personal, char = Config.db.char }   -- the demo may come in a pause
	for _, scope in ipairs({ "char", "account", "personal" }) do
		if type(db[scope]) == "table" and not Config:IsReadOnly(scope) then
			if scope == "char" then char(db.char, t, yield)
			elseif scope == "account" then account(db.account, t, yield)
			else personal(db.personal, t, yield) end
		end
	end
	return state.changed - before
end

-- After the login: as soon as the library can say who the player is, which it cannot before PLAYER_ENTERING_WORLD.
function SavedNames:Start(tries)
	compat().After(tries and SavedNames.AGAIN or SavedNames.START, function()
		if not compat().Player.NoRealms() then return end
		local Client = LibStub and LibStub("AzerothLib-Client-1.0", true)
		if not (Client and Client.SavedName) then return end
		local _, why = Client.SavedName()
		if why == "wait" then
			if (tries or 0) < SavedNames.TRIES then SavedNames:Start((tries or 0) + 1) end
			return
		end
		ns.Executor:Run("write", "saved names", function(yield) SavedNames:Run(yield) end, { key = "savednames" })
	end)
end

-- Counts only, never a name (SPEC-09 §6).
function SavedNames:DebugLines()
	return { ("Saved names: %d pass(es), %d changed, %d joined, %d left as they were"):format(state.runs, state.changed, state.joined, state.left) }
end

if ns.addon then
	ns.addon.SavedNames = SavedNames
	ns.EmbedEvents(SavedNames)
	if ns.OnEnable then
		ns.OnEnable(function()
			SavedNames:RegisterEvent("PLAYER_ENTERING_WORLD", function()
				SavedNames:UnregisterEvent("PLAYER_ENTERING_WORLD")
				if not compat().Player.Realm() then SavedNames:Start() end
			end)
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("SavedNames", function() return SavedNames:DebugLines() end) end
		end)
	end
end
