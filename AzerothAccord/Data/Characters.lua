-- Characters: the registry of this account's characters for the Personal section (M19.1; SPEC-23 §3). Lua 5.1.
-- Accord's own code: DataStore, Altoholic and BagSync were inspiration only, nothing of them is copied or read.
--
-- AzerothAccordPersonalDB (Config scope "personal", its own SavedVariables file) =
--   { schemaVersion, seeded,
--     chars = { [GUID] = { name, realm, faction, classID, classFile, race, level, guild, guildAt, seen, added, hidden,
--                          parts = { [part] = { at = server time, ... } } } },
--     hidden = { guilds = { [guild key] = true }, realms = { [realm key] = true } } }
--   name     "Name-Surname-Forever" on Forever (Compat.PairSaved of Player.FullName; List and Get give "Name Surname"), as the
--            character itself read it at its last login
--   realm    Compat.Player.RealmKey ("Forever" on Forever, which has no realm)
--   faction  "Alliance" | "Horde" (nil when never read: an entry seeded from the guild list)
--   guild    the guild key ("<realm>/<guild>"), "" for no guild, nil while unknown
--   seen     the last time the character was logged in with Accord (login, level-up, change of guild, logout)
--   parts    the data a Personal module keeps here, each with its own `at`
-- Keyed by GUID, never by name: on Forever GetPlayerInfoByGUID gives no surname (SPEC-23 §3.2), and a name changes.
-- Only the logged-in character writes its own entry: an addon sees nobody else (SPEC-23 §1).
--
-- Never sent, never in a record, a summary, the backup or the export; "Delete guild data" leaves it (it belongs to no
-- guild). The demo reads and writes nothing here.
--
--   Characters:List(opts)    -> { { guid, name, realm, faction, classID, classFile, race, level, guild, guildAt, seen,
--                                   isSelf, hidden }, ... }; opts.hidden = true lists the hidden ones too. The logged-in
--                                   character first, then realm, name, GUID.
--   Characters:Get(guid)     -> the same row for one character, or nil
--   Characters:RegisterPart(name, def)   a Personal module says what it reads and shows: def = { reads = "events",
--                                   shows = "page", at = function(guid) -> time|nil (a module with its own table),
--                                   forget = function(guid) (deleting a character) }. A module without `at` keeps its
--                                   part in the registry with SetPart / Part.
--   Characters:SetPart(guid, name, data) / :Part(guid, name) -> data, at
--   Characters:Ages(guid)    -> { { part, at }, ... } sorted by part; at = nil for a part never read
--   Characters:Hide(guid, on), :HideGuild(key, on), :HideRealm(realm, on)
--   Characters:Delete(guid), :DeleteGuild(key), :DeleteRealm(realm) -> how many were deleted (never the logged-in one)
--   Characters:Clean()       -> how many broken entries or fields were dropped (at login, SPEC-23 §3.5)
--   Characters:RecordSelf()  the logged-in character's entry, from the game (the event handlers call it; the tests too)
-- Switch: Core/Features.lua "personal" (off: nothing is read or written). Bus: CHARACTERS_CHANGED(guid) after an entry
-- changed, with nil after a delete or a hide.
local ADDON_NAME, ns = ...
ns = ns or {}
local Chars = {}
ns.Characters, ns.modules = Chars, ns.modules or {}
ns.modules.Characters = Chars

local type, pairs, ipairs, tonumber, next = type, pairs, ipairs, tonumber, next

Chars.GUID_PATTERN = "^Player%-%d+%-%x+$"
Chars.NAME_MAX = 48             -- bytes of a name ("Name Surname", accents take two)
Chars.LEVEL_MAX = 1000
Chars.LOGIN_DELAY = 3           -- seconds after PLAYER_ENTERING_WORLD: the level, the race and the guild have loaded
Chars.GUILD_RETRY = { 10, 30, 90 }   -- the guild's name comes late on Forever (fix of 2026-11-28): read it again
Chars.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "PLAYER_GUILD_UPDATE", "PLAYER_LOGOUT" }
Chars.FACTIONS = { Alliance = true, Horde = true }

local parts = {}        -- [name] = def, in the order of registration
local partOrder = {}
local state
local function resetState()
	state = { records = 0, cleaned = 0, epoch = ((state and state.epoch) or 0) + 1 }
	Chars.state = state
end
resetState()

local function compat() return ns.Compat end
local function now() return compat() and compat().ServerTime() or time() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function isGUID(v) return type(v) == "string" and #v <= 40 and v:find(Chars.GUID_PATTERN) ~= nil end

function Chars.Enabled() return ns.Features ~= nil and ns.Features.On("personal") end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

-- The saved table, or nil when the switch is off, the demo runs or the file is from a newer Accord (read-only).
local function db(write)
	if not Chars.Enabled() or demo() then return nil end
	local Config = ns.Config
	local root = Config and Config.db and Config.db.personal
	if type(root) ~= "table" then return nil end
	if write and Config:IsReadOnly("personal") then return nil end
	if type(root.chars) ~= "table" then
		if not write then return nil end
		root.chars = {}
	end
	if type(root.hidden) ~= "table" then root.hidden = {} end
	if type(root.hidden.guilds) ~= "table" then root.hidden.guilds = {} end
	if type(root.hidden.realms) ~= "table" then root.hidden.realms = {} end
	return root
end

local function me() return compat() and compat().Player.GUID() end

local function isHidden(root, guid, e)
	if e.hidden == true then return true end
	if type(e.guild) == "string" and e.guild ~= "" and root.hidden.guilds[e.guild] then return true end
	return type(e.realm) == "string" and root.hidden.realms[e.realm] == true
end

local function row(root, guid, e, self)
	return { guid = guid, name = compat().PairName(e.name, e.realm), realm = e.realm, faction = e.faction, classID = e.classID, classFile = e.classFile,
		race = e.race, level = e.level, guild = e.guild, guildAt = e.guildAt, seen = e.seen, added = e.added,
		isSelf = guid == self, hidden = isHidden(root, guid, e) }
end

---------------------------------------------------------------------------------------------------------------------
-- Reading the registry
---------------------------------------------------------------------------------------------------------------------
function Chars:List(opts)
	local root, out = db(false), {}
	if not root then return out end
	local self = me()
	for guid, e in pairs(root.chars) do
		if type(e) == "table" then
			local r = row(root, guid, e, self)
			if not r.hidden or (opts and opts.hidden) then out[#out + 1] = r end
		end
	end
	table.sort(out, function(a, b)
		if a.isSelf ~= b.isSelf then return a.isSelf end
		if (a.realm or "") ~= (b.realm or "") then return (a.realm or "") < (b.realm or "") end
		if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
		return a.guid < b.guid
	end)
	return out
end

function Chars:Get(guid)
	local root = db(false)
	local e = root and root.chars[guid]
	if type(e) ~= "table" then return nil end
	return row(root, guid, e, me())
end

---------------------------------------------------------------------------------------------------------------------
-- Parts: what each Personal module reads and shows, per GUID with its own time
---------------------------------------------------------------------------------------------------------------------
function Chars:RegisterPart(name, def)
	if type(name) ~= "string" or name == "" or type(def) ~= "table" then return false end
	if not parts[name] then partOrder[#partOrder + 1] = name end
	parts[name] = def
	return true
end

function Chars:Parts()
	local out = {}
	for i, name in ipairs(partOrder) do out[i] = { name = name, reads = parts[name].reads, shows = parts[name].shows } end
	return out
end

-- true when two values hold the same content (tables compared field by field); `skip` a key left out at the top.
local function same(a, b, skip)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for k, v in pairs(a) do
		if k ~= skip and not same(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if k ~= skip and a[k] == nil then return false end
	end
	return true
end

-- Writes a part read now. The same content again only renews its time: no CHARACTERS_CHANGED, nothing for the diary
-- (PER-01: a part read every second, as the cooldowns on SPELL_UPDATE_COOLDOWN, would redraw every Personal page and
-- empty the item tooltips' cache each time). CHARACTERS_CHANGED(guid, name) names the part.
function Chars:SetPart(guid, name, data)
	local root = db(true)
	local e = root and root.chars[guid]
	if type(e) ~= "table" or type(name) ~= "string" or type(data) ~= "table" then return false end
	if type(e.parts) ~= "table" then e.parts = {} end
	local old = e.parts[name]
	data.at = now()
	e.parts[name] = data
	if type(old) == "table" and same(old, data, "at") then return true end
	if ns.Diary then ns.Diary:Part(guid, name, data) end   -- the diary follows profs, reps and saved (M19.13)
	emit("CHARACTERS_CHANGED", guid, name)
	return true
end

function Chars:Part(guid, name)
	local root = db(false)
	local e = root and root.chars[guid]
	local p = type(e) == "table" and type(e.parts) == "table" and e.parts[name]
	if type(p) ~= "table" then return nil end
	return p, p.at
end

-- The age of every registered part of a character (and of a stored part no module claims), never read = nil.
function Chars:Ages(guid)
	local out, seen = {}, {}
	local root = db(false)
	local e = root and root.chars[guid]
	if type(e) ~= "table" then return out end
	for _, name in ipairs(partOrder) do
		local def, at = parts[name], nil
		if def.at then
			local ok, value = pcall(def.at, guid)
			at = ok and type(value) == "number" and value or nil
		elseif type(e.parts) == "table" and type(e.parts[name]) == "table" then
			at = e.parts[name].at
		end
		out[#out + 1] = { part = name, at = at }
		seen[name] = true
	end
	for name, p in pairs(type(e.parts) == "table" and e.parts or {}) do
		if not seen[name] then out[#out + 1] = { part = name, at = type(p) == "table" and p.at or nil } end
	end
	table.sort(out, function(a, b) return a.part < b.part end)
	return out
end

-- Seconds since `at`, nil for never (the views write "seen 3 days ago" or "never read", SPEC-23 §4).
function Chars.Age(at)
	if type(at) ~= "number" then return nil end
	local d = now() - at
	return d > 0 and d or 0
end

---------------------------------------------------------------------------------------------------------------------
-- The logged-in character
---------------------------------------------------------------------------------------------------------------------
local function guildOf(C)
	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	if key then return key end
	if not C.Guild.InGuild() then return "" end
	return nil   -- in a guild whose name has not arrived yet: unchanged
end

function Chars:RecordSelf(levelNow)
	local root = db(true)
	local C = compat()
	if not root or not C then return nil, "off" end
	local guid = C.Player.GUID()
	if not isGUID(guid) then return nil, "guid" end
	local name = (C.Player.FullName and C.Player.FullName()) or C.Player.Name()
	if type(name) ~= "string" or name == "" or #name > Chars.NAME_MAX then return nil, "name" end
	local e = root.chars[guid]
	if type(e) ~= "table" then e = { added = now() } root.chars[guid] = e end
	local t = now()
	e.realm = C.Player.RealmKey()
	e.name = C.PairSaved(name, e.realm, e.name)
	local faction = C.Player.Faction()
	if Chars.FACTIONS[faction or ""] then e.faction = faction end
	e.classID = C.Player.ClassID() or e.classID
	e.classFile = C.Player.ClassFile() or e.classFile
	local race = C.Player.Race and C.Player.Race()
	if type(race) == "string" then e.race = race end
	local level = tonumber(levelNow) or C.Player.Level()
	if level and level >= 1 and level <= Chars.LEVEL_MAX then e.level = level end
	if ns.Diary and e.level then ns.Diary:Level(guid, e.level) end   -- a level reached (M19.13)
	local guild = guildOf(C)
	if guild ~= nil then e.guild, e.guildAt = guild, t end
	e.seen = t
	state.records = state.records + 1
	emit("CHARACTERS_CHANGED", guid)
	return e
end

---------------------------------------------------------------------------------------------------------------------
-- Seeding: the characters Accord already knew before M19 (the account's list, the inventory of M13.4), once
---------------------------------------------------------------------------------------------------------------------
function Chars:Seed()
	local root = db(true)
	if not root or root.seeded then return 0 end
	local account = ns.Config.db.account or {}
	local added = 0
	local function entry(guid, realm)
		if not isGUID(guid) then return nil end
		local e = root.chars[guid]
		if type(e) ~= "table" then
			e = { realm = realm }
			root.chars[guid] = e
			added = added + 1
		end
		return e
	end
	for realm, list in pairs(type(account.chars) == "table" and account.chars or {}) do
		for guid, a in pairs(type(list) == "table" and list or {}) do
			if type(a) == "table" and type(a.name) == "string" and a.name ~= "" and #a.name <= Chars.NAME_MAX then
				local e = entry(guid, realm)
				if e then
					e.name = e.name or a.name
					e.classID = e.classID or tonumber(a.classID)
					e.level = e.level or tonumber(a.level)
					if e.guild == nil and type(a.guild) == "string" then e.guild, e.guildAt = a.guild, tonumber(a.guildAt) end
					e.seen = e.seen or tonumber(a.seen)
					e.added = e.added or tonumber(a.added)
				end
			end
		end
	end
	local inventory = ns.Inventory and ns.Inventory.Root and ns.Inventory.Root(false) or account.inventory
	for realm, list in pairs(type(inventory) == "table" and inventory or {}) do
		if realm ~= "*" and type(list) == "table" then
			for guid, inv in pairs(list) do
				local e = type(inv) == "table" and type(inv.name) == "string" and inv.name ~= "" and entry(guid, realm)
				if e then
					e.name = e.name or inv.name
					if e.faction == nil and Chars.FACTIONS[inv.faction or ""] then e.faction = inv.faction end
				end
			end
		end
	end
	root.seeded = true
	return added
end

---------------------------------------------------------------------------------------------------------------------
-- Clean-up of broken entries (SPEC-23 §3.5): a value that is not what the registry writes goes, the entry stays when its
-- GUID and name are good; a future time is clamped to now
---------------------------------------------------------------------------------------------------------------------
local TIMES = { "seen", "added", "guildAt" }
function Chars:Clean()
	local root = db(true)
	if not root then return 0 end
	local t, dropped = now(), 0
	for guid, e in pairs(root.chars) do
		if not isGUID(guid) or type(e) ~= "table" or type(e.name) ~= "string" or e.name == "" or #e.name > Chars.NAME_MAX then
			root.chars[guid] = nil
			dropped = dropped + 1
		else
			local function bad(key) e[key] = nil dropped = dropped + 1 end
			if e.realm ~= nil and (type(e.realm) ~= "string" or e.realm == "") then bad("realm") end
			if e.faction ~= nil and not Chars.FACTIONS[e.faction] then bad("faction") end
			if e.level ~= nil and (type(e.level) ~= "number" or e.level < 1 or e.level > Chars.LEVEL_MAX) then bad("level") end
			if e.classID ~= nil and type(e.classID) ~= "number" then bad("classID") end
			for _, key in ipairs({ "classFile", "race", "guild" }) do
				if e[key] ~= nil and type(e[key]) ~= "string" then bad(key) end
			end
			if e.hidden ~= nil and e.hidden ~= true then bad("hidden") end
			for _, key in ipairs(TIMES) do
				if e[key] ~= nil and type(e[key]) ~= "number" then bad(key)
				elseif e[key] and e[key] > t then e[key] = t end
			end
			if e.parts ~= nil and type(e.parts) ~= "table" then bad("parts") end
			for name, p in pairs(type(e.parts) == "table" and e.parts or {}) do
				if type(name) ~= "string" or type(p) ~= "table" or (p.at ~= nil and type(p.at) ~= "number") then
					e.parts[name] = nil
					dropped = dropped + 1
				elseif p.at and p.at > t then p.at = t end
			end
			if type(e.parts) == "table" and next(e.parts) == nil then e.parts = nil end
		end
	end
	state.cleaned = state.cleaned + dropped
	return dropped
end

---------------------------------------------------------------------------------------------------------------------
-- Hiding and deleting (SPEC-23 §3.6): hidden characters stay in the file and come back with one click; a deleted one
-- loses everything Accord kept of it on this computer, and leaves the account's list the guild sees (Q106)
---------------------------------------------------------------------------------------------------------------------
local function changed(guid) emit("CHARACTERS_CHANGED", guid) return true end

function Chars:Hide(guid, on)
	local root = db(true)
	local e = root and root.chars[guid]
	if type(e) ~= "table" then return false end
	e.hidden = on and true or nil
	return changed(guid)
end

local function hideIn(map, key, on)
	if type(key) ~= "string" or key == "" then return false end
	map[key] = on and true or nil
	return changed(nil)
end

function Chars:HideGuild(key, on)
	local root = db(true)
	return root ~= nil and hideIn(root.hidden.guilds, key, on)
end

function Chars:HideRealm(realm, on)
	local root = db(true)
	return root ~= nil and hideIn(root.hidden.realms, realm, on)
end

-- Deletes one character (never the logged-in one: it would come back at once). Returns true, or false and a reason.
function Chars:Delete(guid)
	local root = db(true)
	if not root then return false, "off" end
	if type(root.chars[guid]) ~= "table" then return false, "unknown" end
	if guid == me() then return false, "self" end
	root.chars[guid] = nil
	for _, name in ipairs(partOrder) do
		local forget = parts[name].forget
		if forget then pcall(forget, guid) end
	end
	if ns.Accounts and ns.Accounts.Forget then ns.Accounts:Forget(guid) end
	changed(nil)
	return true
end

local function deleteWhere(test)
	local root = db(true)
	if not root then return 0 end
	local list, self = {}, me()
	for guid, e in pairs(root.chars) do
		if guid ~= self and type(e) == "table" and test(e) then list[#list + 1] = guid end
	end
	local n = 0
	for _, guid in ipairs(list) do if Chars:Delete(guid) then n = n + 1 end end
	return n
end

function Chars:DeleteGuild(key)
	if type(key) ~= "string" or key == "" then return 0 end
	return deleteWhere(function(e) return e.guild == key end)
end

function Chars:DeleteRealm(realm)
	if type(realm) ~= "string" or realm == "" then return 0 end
	return deleteWhere(function(e) return e.realm == realm end)
end

---------------------------------------------------------------------------------------------------------------------
-- Events: login, level-up, change of guild, logout. Nothing here needs a window (SPEC-23 §3.3).
---------------------------------------------------------------------------------------------------------------------
local function after(delay, fn)
	local C = compat()
	if not (C and C.After and C.After(delay, fn)) then fn() end
end

local function loginRead()
	local epoch = state.epoch
	after(Chars.LOGIN_DELAY, function()
		if epoch ~= state.epoch then return end
		Chars:Seed()
		Chars:Clean()
		local e = Chars:RecordSelf()
		-- the guild's name may still be missing: read again a few times while it is
		for _, delay in ipairs(Chars.GUILD_RETRY) do
			after(delay, function()
				if epoch ~= state.epoch then return end
				local current = Chars:Get(me() or "")
				if current and current.guild == nil then Chars:RecordSelf() end
			end)
		end
		return e
	end)
end

function Chars:OnEvent(event, arg)
	if not Chars.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		loginRead()
	elseif event == "PLAYER_LEVEL_UP" then
		self:RecordSelf(arg)
	else   -- PLAYER_GUILD_UPDATE, PLAYER_LOGOUT
		self:RecordSelf()
	end
end

function Chars:Reset() resetState() end

-- Counts only (SPEC-09 §6): never names, GUIDs or guilds.
function Chars:DebugLines()
	local root = db(false)
	local total, hidden, factions = 0, 0, {}
	for guid, e in pairs(root and root.chars or {}) do
		if type(e) == "table" then
			total = total + 1
			if isHidden(root, guid, e) then hidden = hidden + 1 end
			local f = e.faction or "?"
			factions[f] = (factions[f] or 0) + 1
		end
	end
	return { ("Characters: %d (%d hidden; Alliance %d, Horde %d, unknown %d), %d part(s) registered, %d read(s), %d cleaned%s"):format(
		total, hidden, factions.Alliance or 0, factions.Horde or 0, factions["?"] or 0, #partOrder, state.records,
		state.cleaned, ns.Config and ns.Config:IsReadOnly("personal") and " - READ-ONLY" or "") }
end

if ns.addon then
	ns.addon.Characters = Chars
	ns.EmbedEvents(Chars)
	for _, event in ipairs(Chars.EVENTS) do
		pcall(Chars.RegisterEvent, Chars, event, function(ev, arg) Chars:OnEvent(ev, arg) end)
	end
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function() if Chars.Enabled() and me() then Chars:RecordSelf() end end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Chars.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Characters", function() return Chars:DebugLines() end)
			end
		end)
	end
end
