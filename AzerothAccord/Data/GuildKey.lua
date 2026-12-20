-- GuildKey: the key of the guild the data belongs to, "<realm>/<guild name>" (SPEC-01 §3, ADR 0011 §4). Lua 5.1.
-- Every per-guild table lives in AzerothAccordDB.guilds[<key>] and is handed out only through GuildKey:Data(), so data
-- of two guilds never mixes: after a change of guild the modules get the other guild's table (or a new empty one),
-- and the old one stays untouched for the day the character comes back.
--
-- The realm is the guild's own realm (the 4th result of GetGuildInfo on connected realms), else the player's realm,
-- without spaces, dashes or apostrophes (the form the client uses in "Name-Realm").
--
-- The new sync engine knows a guild by its NUMBER, the id that the game's server gives the guild's club: it stays when the guild changes
-- name, and another guild with the same name has another one (M31.8, SPEC-29 §10.2). While that engine runs each table here keeps the
-- number (`club`), and the table follows the name. With today's sync nothing of this runs.
local ADDON_NAME, ns = ...
ns = ns or {}
local GuildKey = {}
ns.GuildKey, ns.modules = GuildKey, ns.modules or {}
ns.modules.GuildKey = GuildKey

local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring

GuildKey.SEP = "/"

local function normalizeRealm(realm)
	if type(realm) ~= "string" then return nil end
	realm = realm:gsub("[%s%-']", "")
	return realm ~= "" and realm or nil
end
GuildKey.NormalizeRealm = normalizeRealm

-- "<realm>/<guild>" or nil when either part is unknown.
function GuildKey.Make(realm, guildName)
	realm = normalizeRealm(realm)
	if not realm or type(guildName) ~= "string" or guildName == "" then return nil end
	return realm .. GuildKey.SEP .. guildName
end

-- realm, guild name of a key (nil, nil for a malformed one).
function GuildKey.Split(key)
	if type(key) ~= "string" then return nil, nil end
	local realm, name = key:match("^([^/]+)/(.+)$")
	return realm, name
end

-- The key of the player's guild as the client tells it now (nil without a guild or before the guild name loads).
function GuildKey.Compute()
	local C = ns.Compat
	if not C or not C.Guild.InGuild() then return nil end
	local name = C.Guild.GuildName()
	local realm = C.Guild.GuildRealm and C.Guild.GuildRealm() or nil
	return GuildKey.Make(realm or (C.Player.RealmKey and C.Player.RealmKey()) or C.Player.Realm(), name)
end

-- The key the addon works with: the one Role computed (it changes only on the guild events).
function GuildKey:Current()
	if ns.Role then return ns.Role:GuildKey() end
	return GuildKey.Compute()
end

local function now()
	return ns.Compat and ns.Compat.ServerTime() or time()
end

-- The table of guild `key` (the current guild by default), created on first use; nil without a guild or before the
-- SavedVariables are loaded. In read-only mode (a newer schema) it is a table of the working copy: usable, not saved.
function GuildKey:Data(key)
	key = key or self:Current()
	local db = ns.Config and ns.Config.db.account
	if not key or type(db) ~= "table" or type(db.guilds) ~= "table" then return nil end
	local data = db.guilds[key]
	if type(data) ~= "table" then
		data = GuildKey.AdoptNoRealm(db, key)
	end
	if type(data) ~= "table" then
		data = { firstSeen = now() }
		db.guilds[key] = data
	end
	data.lastSeen = now()
	return data
end

-- The number of the player's guild as the client tells it now, "#123", or nil.
function GuildKey.Number()
	local id = ns.Compat and ns.Compat.Guild.ClubId()
	return id and "#" .. tostring(id) or nil
end

-- The number that the guild with this name had here last, or nil.
function GuildKey.NumberOf(key)
	local db = ns.Config and ns.Config.db.account
	local data = key and type(db) == "table" and type(db.guilds) == "table" and db.guilds[key]
	return type(data) == "table" and data.club or nil
end

-- What names a guild by its key, as a value or as the key of a table, names it by the new one.
local function rename(t, old, key)
	for k, v in pairs(t) do
		if v == old then t[k] = key elseif type(v) == "table" then rename(v, old, key) end
	end
	if t[old] ~= nil and t[key] == nil then t[key], t[old] = t[old], nil end
end

-- The new engine is sure that the guild with the number `club` is called `key` now. Its table comes from the name that it had, with what
-- this account and this character keep about it elsewhere. A table that is here under `key` and is another guild's goes aside with its own
-- number in its key, and comes back when that guild is met again. Returns the old name, or nil when it did not change.
function GuildKey.Follow(key, club)
	local db, old = ns.Config and ns.Config.db.account, nil
	if not (key and club) or type(db) ~= "table" or type(db.guilds) ~= "table" then return nil end
	local here = type(db.guilds[key]) == "table" and db.guilds[key] or nil
	if here and here.club == club then return nil end
	for k, t in pairs(db.guilds) do if type(t) == "table" and t.club == club then old = k end end
	if here and (old or here.club) then
		db.guilds[("%s %s"):format(key, here.club or "#" .. tostring(here.firstSeen))] = here
		db.guilds[key] = nil
	end
	if old then
		db.guilds[key], db.guilds[old] = db.guilds[old], nil
		for part, t in pairs(db) do if part ~= "guilds" and type(t) == "table" then rename(t, old, key) end end
		for _, scope in ipairs({ "personal", "char" }) do if type(ns.Config.db[scope]) == "table" then rename(ns.Config.db[scope], old, key) end end
	end
	GuildKey:Data(key).club = club
	return old
end

-- WoW Forever (no realm): builds of 2026-11-27 keyed a guild by "<surname>/<guild>". The first time the right key
-- "Forever/<guild>" is used, the one table of that guild under another prefix becomes it (when there is exactly one).
function GuildKey.AdoptNoRealm(db, key)
	local C = ns.Compat
	if not (C and C.Player.NO_REALM) or C.Player.Realm() then return nil end
	local realm, name = GuildKey.Split(key)
	if realm ~= C.Player.NO_REALM or not name then return nil end
	local found
	for k, t in pairs(db.guilds) do
		local r, n = GuildKey.Split(k)
		if n == name and r ~= realm and type(t) == "table" then
			if found then return nil end   -- more than one: leave them, nothing is guessed
			found = k
		end
	end
	if not found then return nil end
	local data = db.guilds[found]
	db.guilds[found] = nil
	db.guilds[key] = data
	return data
end

-- The keys of every guild the account has data of (sorted).
function GuildKey:Known()
	local db = ns.Config and ns.Config.db.account
	local keys = {}
	for key in pairs(type(db) == "table" and db.guilds or {}) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

-- The key of a guild in the file of the new sync engine: its number; side by side the trial's, never the guild's.
local function engineKey(key)
	local live = ns.Engine and ns.Engine.Live
	local session = live and live.state.session
	if not session then return key end
	return live.Named(session.name == key and session:Key() or GuildKey.NumberOf(key))
end

-- The file of the new sync engine for this guild while the engine answers for the modules (M30.5), else nil. Read only.
local function engineFile(key)
	if not (key and ns.Store and ns.Store:OnEngine() and ns.Engine and ns.Engine.Vault) then return nil end
	key = engineKey(key)
	return key and ns.Engine.Vault.Guild(key, false) or nil
end

-- Clear guild data on the new engine (M30.5): the guild's file loses every table and has its parts again, empty. Its key is not in a
-- guild's table: it stays (SPEC-29 §10.3).
local function wipeEngine(key)
	local V = ns.Engine and ns.Engine.Vault
	local g = V and key and V.Guild(key, false)
	if not g then return end
	for k in pairs(g) do g[k] = nil end
	V.Guild(key, true)
end

local ENGINE_PARTS = { "seals", "writers", "writer", "keep", "refused", "waiting", "half", "later", "left", "heard", "demoted" }

-- Real numbers of the engine's file (M30.5): for each data set the bytes of its versions in the file and the records shown (`records`:
-- what today's line says too); the engine's own sets together as `_engine`; then each other table of the file that holds something.
local function engineParts(g)
	local C, parts, bySet = ns.Config, {}, {}
	for _, rev in pairs(g.revs) do
		local name = type(rev) == "table" and rev.s
		if type(name) == "string" then
			name = name == "bank!" and "bank" or name:sub(1, 1) == "_" and "_engine" or name
			bySet[name] = (bySet[name] or 0) + C.EstimateSize(rev)
		end
	end
	for name, bytes in pairs(bySet) do
		local known = ns.Store.SETS[name] ~= nil and ns.Store.IsActive(name)
		parts[#parts + 1] = { name = name, bytes = bytes, records = known and ns.Store:Count(name) or nil }
	end
	for _, name in ipairs(ENGINE_PARTS) do
		if type(g[name]) == "table" and next(g[name]) ~= nil then parts[#parts + 1] = { name = name, bytes = C.EstimateSize(g[name]) } end
	end
	return parts
end

-- The size of the current guild's data per top-level table, biggest first: { { name, bytes }, ... }, total (SPEC-09 §5);
-- nil when there is no data. No names: the key itself is not part of it. With the new engine the records are in its file, not in
-- `store`: the lines are those of the file (M30.5), and nothing that was shown is left out.
function GuildKey:SizeParts()
	local key = self:Current()
	local db = ns.Config and ns.Config.db.account
	local data = key and type(db) == "table" and db.guilds and db.guilds[key]
	if type(data) ~= "table" then return nil, 0 end
	local parts, total = {}, 0
	local g = engineFile(key)
	for name, value in pairs(data) do
		if type(value) == "table" and not (g and name == "store") then
			local size = ns.Config.EstimateSize(value)
			total = total + size
			parts[#parts + 1] = { name = tostring(name), bytes = size }
		end
	end
	if g then
		for _, part in ipairs(engineParts(g)) do
			total = total + part.bytes
			parts[#parts + 1] = part
		end
	end
	table.sort(parts, function(a, b)
		if a.bytes ~= b.bytes then return a.bytes > b.bytes end
		return a.name < b.name
	end)
	return parts, total
end

-- /accord debug: the same, as one line.
function GuildKey:SizeLines()
	local parts, total = self:SizeParts()
	if not parts then return { "Current guild: no data" } end
	local text = {}
	table.sort(parts, function(a, b) return a.name < b.name end)
	for _, p in ipairs(parts) do text[#text + 1] = ("%s %.1f KB"):format(p.name, p.bytes / 1024) end
	return { ("Current guild: about %.1f KB%s"):format(total / 1024, #text > 0 and (" (" .. table.concat(text, ", ") .. ")") or "") }
end

-- Tables of a guild that Clear keeps unless told otherwise: what only this computer knows and the guild cannot send
-- back. The notary's salts (the likes key of the guild: losing the only copy would let an old like be given twice,
-- ADR 0007), this account's own likes memory (SPEC-07 LIKE-04), the bank table (the money history observed at the
-- vault and which request notices were already shown, so a resend is not announced again) and, of the notices
-- (SPEC-13 §3), only what was already announced, and the welcome checklist (SPEC-16 §5: dismissed stays dismissed).
GuildKey.KEEP_ON_CLEAR = { "salts", "likes", "bank", "notify", "onboarding" }

-- A kept table of which only a part stays.
GuildKey.TRIM_ON_CLEAR = { notify = function(t) return { seen = t.seen } end }

-- "Clear guild data" (M6.1): forgets everything the addon holds about the current guild except `keep` (default
-- KEEP_ON_CLEAR) and starts again from the guild: the modules reset (GUILD_CHANGED with the same key twice in a row is
-- the signal they already handle for a guild change) and the guild sends what it knows again. Never touches the
-- account (token, characters, main, settings) or the character's own settings. Returns the bytes freed, or false and
-- the reason ("guild", "read-only").
function GuildKey:Clear(key, keep)
	key = key or self:Current()
	local db = ns.Config and ns.Config.db.account
	if not key or type(db) ~= "table" or type(db.guilds) ~= "table" then return false, "guild" end
	if ns.Config:IsReadOnly("account") then return false, "read-only" end
	local data = db.guilds[key]
	if type(data) ~= "table" then return 0 end
	local live, own = ns.Engine and ns.Engine.Live, engineKey(key)
	local file = own and ns.Engine and ns.Engine.Vault and ns.Engine.Vault.Guild(own, false)
	local before = ns.Config.EstimateSize(data) + (file and ns.Config.EstimateSize(file) or 0)
	local kept = {}
	for _, name in ipairs(keep or GuildKey.KEEP_ON_CLEAR) do kept[name] = true end
	for name in pairs(data) do
		if not kept[name] and name ~= "firstSeen" and name ~= "club" then
			data[name] = nil
		elseif GuildKey.TRIM_ON_CLEAR[name] and type(data[name]) == "table" then
			data[name] = GuildKey.TRIM_ON_CLEAR[name](data[name])
		end
	end
	data.lastSeen = now()
	-- the new sync engine's file of this guild too, and what runs on it (M30.5): the key stays, the data come back from the guild
	if live and live.Clear then live.Clear(own, function() wipeEngine(own) end) else wipeEngine(own) end
	if ns.Bus then ns.Bus:Emit("GUILD_CHANGED", key, key) end
	file = own and ns.Engine and ns.Engine.Vault and ns.Engine.Vault.Guild(own, false)
	return before - ns.Config.EstimateSize(data) - (file and ns.Config.EstimateSize(file) or 0)
end

if ns.addon then ns.addon.GuildKey = GuildKey end
