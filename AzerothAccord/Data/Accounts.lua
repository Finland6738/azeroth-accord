-- Accounts: which characters belong to the same player (SPEC-05 §3, SPEC-03 §1, ADR 0006). Lua 5.1.
--
-- Two sides:
--
--   Own account  Every character that logs in with the addon is added to AzerothAccordDB.chars[realm][guid] (ACC-01),
--                which is account-wide. At login and when something changes the character publishes ITS OWN `accounts`
--                record (id = its GUID): the account token, the list of the account's characters on this realm
--                (whether they are in the guild or not) and the main. The list is shared with the guild always (owner
--                decision D3, ADR 0006: no opt-out, so there is no setting to turn it off).
--
--   Other players  The characters of one account are grouped from the records the guild holds. Two characters are one
--                account only when EACH one's own record lists the other (mutual listing, ADR 0006 note): the token is
--                public and a client can list anybody, so neither proves anything. A character that is not in the guild
--                cannot publish a record, so it appears as "claimed" by the members who list it (ACC-03, shown as not
--                in the guild); a guild member somebody lists without being listed back is ignored. For members
--                without the addon a public note `main: <name>` ("my main is ...") or `alt: <name>` ("<name> is my
--                alt") is a hint (ACC-05), shown as "declared in the note". The grouping is transitive (union-find over
--                the mutual links), and every character is in ONE group: a character outside the guild that two groups
--                list joins one of them. This client's own characters (its account-wide list, which proves them) are
--                one group whatever their records say: a record published before an alt existed lists it one-sidedly
--                until that character logs in again (fix of 2026-11-29).
--                One player per BattleTag (fix of 2026-11-30): characters whose own `contacts` record carries the same
--                BattleTag are one account too, joined in the same union-find, so a character on an old client whose
--                record does not list a newer alt (or two game accounts of one Battle.net account) is not a second
--                player. Nothing new is sent: the BattleTag is already shared (Data/Contacts.lua). A character without
--                a BattleTag groups by the mutual listing only; after a change of BattleTag the characters that did not
--                log in since keep the old one, so they are apart until they publish again. The BattleTag is what the
--                player's own client says, like the list: a modified client could claim another player's BattleTag and
--                join that account (it gains nothing: one account gives one like and gets one row). So the BattleTag
--                counts the player once but proves nothing (review DAT-06): each member keeps `proof`, the part of the
--                group it is linked to by the mutual listing or the own list; contacts and the bank deliveries follow
--                Accounts:ProofChars, and the member card marks a character joined by the BattleTag alone.
--
-- Alts outside the guild (SPEC-11 §2, M7.3): the local `chars` entry keeps `guild` (a guild key, or "" for no guild) with
--   `guildAt` (when it was read), `guildSince` (since when it reads the same; local only) and `seen`; the record lists, for characters outside the guild only, `guild` (the NAME,
--   or "" = no guild) and `seen` (the day of the last login with the addon). Old clients ignore both fields.
--
-- Profession levels (fix of 2026-11-28, SPEC-03 §1): the record also carries `profs`, the character's own primary
--   professions with their skill level as the game's Skills panel gives it (C_SkillInfo, Compat.TradeSkill.OwnProfessions):
--   { { id = skill line, r = rank, m = max rank, n = name }, ... }, at most two. It is read at every publication, so the
--   levels reach the guild at login and after SKILL_LINES_CHANGED (at most one publication per PROFS_MIN for a skill-up)
--   without any window: the `recipes` records still need the profession window, and the guild data (the club) says 1 for
--   everybody on WoW Forever. Old clients ignore the field; Accounts.ProfsOf reads it, checked like any text of others.
--
-- Item level (M19.6, SPEC-23 §6.1): the record also carries `il`, the average item level the character WEARS
--   (Data/ItemLevel.lua reads it 10 s after login and after a change of equipment), a whole number 1-1000, while the
--   switch `personal` is on. A change goes out at most once per IL_MIN; a first value after a publication without one
--   goes out at once. Old clients ignore the field; Accounts.ItemLevelOf reads it and drops a value out of range.
--
-- Role icons (M40.1, ADR 0063): the record also carries `ri`, one letter for each role icon of the character (Data/RoleIcons.lua
--   works them out from its talents), "h" or "ht", never the talents. A change goes out like one of the item level. Old
--   clients ignore the field; RoleIcons.Parse reads it and drops a value that is not one.
--
-- Group: { id, members = { { guid, name, realm, classID, classFile, level, inGuild, claimed, hint, isMain, proof,
--                            altGuild = { guild = name | "" | nil, seen, author, time } }, ... },
--          main = guid, mainSource = "chosen"|"default"|"hint", token, conflict, own = true for this client's account }.
-- Main: the player's choice (Accounts:SetMain, saved per realm), else the highest level, then the character added first
-- (the time played would need /played, which writes in the chat).
-- Bus: CHARACTER_GUILD_CHANGED(guid, from, to) when a character's guild reads differently than before (M12.4);
--   ACCOUNTS_UPDATED() after the groups are rebuilt; the own record goes through Store:Put like any other.
local ADDON_NAME, ns = ...
ns = ns or {}
local Accounts = {}
ns.Accounts, ns.modules = Accounts, ns.modules or {}
ns.modules.Accounts = Accounts

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor = math.floor

local DAY = 86400
Accounts.STALE_DAYS = 30        -- ACC-04: a character the client no longer knows for this long is dropped
Accounts.MAX_CHARS = 40         -- the record has to fit the size limit of the set (Store.SETS.accounts.maxBytes)
Accounts.MAX_BYTES = 3600
Accounts.PUBLISH_DELAY = 8      -- seconds after login (the roster has loaded by then)
Accounts.REPUBLISH_MIN = 600    -- seconds between two publications caused by a change of the guild roster
Accounts.AUTO = true            -- the offline tests switch the automatic start off (Tests/lib/harness.lua)
Accounts.GUID_PATTERN = "^Player%-%d+%-%x+$"
Accounts.GUILD_NAME_MAX = 24    -- characters, as in the game (SPEC-11 §2.2); longer is cut
Accounts.PROFS_MIN = 300        -- seconds between two publications caused by a skill-up (SKILL_LINES_CHANGED)
Accounts.PROF_NAME_MAX = 32     -- characters of a profession's name in the record
Accounts.PROF_RANK_MAX = 1000   -- a skill level above this is not one
Accounts.IL_MIN = 600           -- seconds between two publications caused by a change of the item level (SPEC-23 §6.1)
Accounts.INPUT_MIN = 600        -- and caused by a change between controller and mouse (SPEC-05 §1.1)
Accounts.IL_MAX = 1000          -- an item level above this is not one

local function compat() return ns.Compat end
local function now() return compat() and compat().ServerTime() or time() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function lower(s) return type(s) == "string" and s:lower() or nil end
local function isGUID(v) return type(v) == "string" and #v <= 40 and v:find(Accounts.GUID_PATTERN) ~= nil end
local function accountDB() return ns.Config and ns.Config.db and ns.Config.db.account or nil end

-- At most `max` UTF-8 characters of `text` (never cuts inside a character: accents take two bytes).
local function cutChars(text, max)
	local count = 0
	for i = 1, #text do
		local b = text:byte(i)
		if b < 0x80 or b >= 0xC0 then
			count = count + 1
			if count > max then return text:sub(1, i - 1) end
		end
	end
	return text
end

-- A guild name read from a record, made safe to show (SPEC-11 §2.4): control characters out, cut to the game's length,
-- `|` doubled so that nothing in it is a link or a colour. nil when nothing is left of a non-empty name.
function Accounts.SafeGuildName(text)
	if type(text) ~= "string" then return nil end
	if text == "" then return "" end
	text = cutChars(text:gsub("[%c]", ""), Accounts.GUILD_NAME_MAX)
	if text == "" then return nil end
	return (text:gsub("|", "||"))
end

-- A whole number in [lo, hi], else nil: a level or a class read from somebody else's record (DAT-01).
local function intOrNil(v, lo, hi)
	if type(v) ~= "number" or v ~= floor(v) or v < lo or v > hi then return nil end
	return v
end

-- A character name read from somebody else's record, made safe to show (DAT-01): control characters out, at most 48
-- bytes, `|` doubled so that nothing in it is a link, a colour or a texture. nil when nothing is left.
function Accounts.SafeName(text)
	if type(text) ~= "string" then return nil end
	text = text:gsub("%c", ""):sub(1, 48)
	if text == "" then return nil end
	return (text:gsub("|", "||"))
end

Accounts.MAX_RECORD_CHARS = 64   -- entries a received record may list (the own record lists at most MAX_CHARS)
Accounts.LEVEL_MAX = 1000
Accounts.CLASS_MAX = 100

ns.Store.Define("accounts", {   -- one record per character: id = its GUID, { token, chars = { { guid, ... }, ... }, main, addonVersion }
	maxBytes = 4096,
	character = function(rec) return rec.id end,   -- whose data it is: it goes after that character left (#473)
	owner = function(rec) return Accounts.ValidRecord(rec) end,   -- the fields of `chars` are checked too (review DAT-01)
})

-- The owner rule of the set `accounts` (Net/Store.lua, review DAT-01): the record is the author's own (id = author), with
-- a token, and lists the author; each entry of `chars` is a GUID or a table with a valid GUID, a name of at most 48 bytes
-- without control characters or `|` (or none), `level` and `classID` whole numbers or nil. `realm`, `guild`, `seen` and `inGuild` are
-- cleaned where they are read (SafeGuildName, AltGuildOf, memberFrom), as since M7.3. Older
-- clients wrote the same fields, so their records pass; a record that a broken or modified client wrote is refused.
function Accounts.ValidRecord(rec)
	if type(rec) ~= "table" or rec.id ~= rec.author or type(rec.token) ~= "string" or #rec.token > 64 then return false end
	if type(rec.chars) ~= "table" or #rec.chars > Accounts.MAX_RECORD_CHARS then return false end
	if rec.main ~= nil and not isGUID(rec.main) then return false end
	for _, c in ipairs(rec.chars) do
		if type(c) == "table" then
			if not isGUID(c.guid) then return false end
			if c.name ~= nil and (type(c.name) ~= "string" or #c.name > 48 or c.name:find("[%c|]")) then return false end
			if c.level ~= nil and not intOrNil(c.level, 0, Accounts.LEVEL_MAX) then return false end
			if c.classID ~= nil and not intOrNil(c.classID, 0, Accounts.CLASS_MAX) then return false end
		elseif not isGUID(c) then
			return false
		end
	end
	return ns.Store ~= nil and ns.Store.Lists(rec, rec.author)
end

local state = { dirty = true, groups = {}, byGUID = {}, list = {}, lastPublish = nil, publishedOnce = false,
	proved = false, gen = 0,   -- gen: counts the changes (see Rebuild)
	 pruned = 0, stats = { published = 0, skipped = 0 } }
Accounts.state = state

---------------------------------------------------------------------------------------------------------------------
-- Own account: the characters of this player (ACC-01), the main, stale characters (ACC-04)
---------------------------------------------------------------------------------------------------------------------
local function validEntry(e)
	return type(e) == "table" and type(e.name) == "string" and e.name ~= "" and #e.name <= 48
end

-- Adds or updates a character of this account: info = { guid, name, realm, classID, level, guild }. Returns the stored
-- entry, or nil plus a reason ("db", "guid", "name", "read-only").
function Accounts:Register(info)
	local db = accountDB()
	if not db then return nil, "db" end
	if type(info) ~= "table" or not isGUID(info.guid) then return nil, "guid" end
	if type(info.name) ~= "string" or info.name == "" then return nil, "name" end
	if ns.Config:IsReadOnly("account") then return nil, "read-only" end
	local realm = info.realm or (compat() and compat().Player.RealmKey())
	if type(realm) ~= "string" or realm == "" then return nil, "realm" end
	if type(db.chars) ~= "table" then db.chars = {} end
	local list = db.chars[realm]
	if type(list) ~= "table" then list = {} db.chars[realm] = list end
	local entry = list[info.guid]
	if type(entry) ~= "table" then entry = { added = now() } list[info.guid] = entry end
	entry.name = compat().PairSaved(info.name, realm, entry.name)   -- OwnChars reads it back
	entry.classID = tonumber(info.classID) or entry.classID
	entry.level = tonumber(info.level) or entry.level
	local before = entry.guild
	if info.guild ~= nil then
		-- since when this guild is read for the character (ONB-03, SPEC-16 §5.1): kept while it stays the same
		if before ~= info.guild then entry.guildSince = now()
		elseif entry.guildSince == nil then entry.guildSince = entry.guildAt end
		entry.guild, entry.guildAt = info.guild, now()
	end
	entry.seen = now()
	entry.answered = entry.seen
	state.dirtyOwn = true
	if info.guild ~= nil and before ~= nil and before ~= info.guild then
		emit("CHARACTER_GUILD_CHANGED", info.guid, before, info.guild)
	end
	return entry
end

-- The character that is logged in now, added to the account's list. Its guild is read every time (SPEC-11 §2.1): the guild
-- key, "" when the game says it is in no guild, and unchanged while it is in a guild whose name has not arrived yet.
function Accounts:RegisterSelf()
	local entry, why = self:RegisterSelfNow()
	state.lastRegister = entry and "ok" or tostring(why)   -- /accord debug says why the own list stays empty
	return entry, why
end

-- WoW Forever has no realm: every character belongs under Player.NO_REALM. Builds of 2026-11-27 stored them under their
-- SURNAME as if it were a realm (and the guild key with it); this moves them back once, keeping the newest entry of a GUID,
-- and points their guild at the guild key without that surname.
function Accounts.MergeNoRealm(C)
	if C.Player.Realm() then return 0 end
	local db = accountDB()
	if not db or type(db.chars) ~= "table" or ns.Config:IsReadOnly("account") then return 0 end
	local home = C.Player.NO_REALM
	local into = type(db.chars[home]) == "table" and db.chars[home] or {}
	local moved = 0
	for r, list in pairs(db.chars) do
		if r ~= home and type(list) == "table" then
			for guid, e in pairs(list) do
				local old = into[guid]
				if type(e) == "table" and (type(old) ~= "table" or (e.seen or 0) > (old.seen or 0)) then
					if type(e.guild) == "string" and e.guild ~= "" then
						local _, gname = ns.GuildKey.Split(e.guild)
						if gname then e.guild = ns.GuildKey.Make(home, gname) end
					end
					into[guid] = e
				end
				moved = moved + 1
			end
			db.chars[r] = nil
		end
	end
	db.chars[home] = into
	return moved
end

function Accounts:RegisterSelfNow()
	local C = compat()
	if not C then return nil, "compat" end
	local guid, name = C.Player.GUID(), (C.Player.FullName and C.Player.FullName()) or C.Player.Name()
	if not guid then return nil, "no GUID from the game" end
	Accounts.MergeNoRealm(C)
	if not name then return nil, "no name from the game" end
	local guild = ns.GuildKey and ns.GuildKey:Current() or nil
	if guild == nil and not C.Guild.InGuild() then guild = "" end
	return self:Register{ guid = guid, name = name, realm = (C.Player.RealmKey and C.Player.RealmKey()) or C.Player.Realm(), classID = C.Player.ClassID(), level = C.Player.Level(),
		guild = guild }
end

-- The characters this account lists for the current guild: every character of this realm and the ones last seen in this
-- guild on another realm; the logged-in one always first in line. Sorted by level, then name, then GUID.
-- `fresh`: whether each is in the guild comes from the game now (Roster:Member), for a record or a decision.
function Accounts:OwnChars(fresh)
	local db, out = accountDB(), {}
	if not db or type(db.chars) ~= "table" then return out end
	local C = compat()
	local realm, me = C and C.Player.RealmKey(), C and C.Player.GUID()
	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	local R = ns.Roster
	local rosterLoaded = R and R:Count() > 1
	for r, list in pairs(db.chars) do
		if type(list) == "table" then
			for guid, e in pairs(list) do
				if isGUID(guid) and validEntry(e) and (r == realm or (key ~= nil and e.guild == key)) then
					local inGuild
					if guid == me then inGuild = key ~= nil
					elseif rosterLoaded then inGuild = (fresh and R:Member(guid) or not fresh and R:ByGUID(guid) or nil) ~= nil
					else inGuild = key ~= nil and e.guild == key end
					out[#out + 1] = { guid = guid, name = C.PairName(e.name, r), realm = r, classID = e.classID, level = e.level, inGuild = inGuild,
						added = e.added or 0, isSelf = guid == me, guildKey = e.guild, guildAt = e.guildAt, seen = e.seen }
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.isSelf ~= b.isSelf then return a.isSelf end
		if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
		if a.name ~= b.name then return a.name < b.name end
		return a.guid < b.guid
	end)
	return out
end

-- The main of this account on the current realm: the player's choice when it is still a character of the account, else
-- the highest level (ties: added first, then GUID). Returns guid, "chosen" | "default".
function Accounts:Main()
	local list = self:OwnChars()
	if #list == 0 then return nil end
	local db = accountDB()
	local C = compat()
	local realm = C and C.Player.RealmKey()
	local chosen = db and type(db.mains) == "table" and realm and db.mains[realm]
	if chosen then
		for _, e in ipairs(list) do if e.guid == chosen then return chosen, "chosen" end end
	end
	local best
	for _, e in ipairs(list) do
		if not best or (e.level or 0) > (best.level or 0)
			or ((e.level or 0) == (best.level or 0) and (e.added < best.added or (e.added == best.added and e.guid < best.guid))) then
			best = e
		end
	end
	return best.guid, "default"
end

-- The player's choice of main (one of this account's characters on this realm), published at once.
function Accounts:SetMain(guid)
	local db = accountDB()
	local C = compat()
	local realm = C and C.Player.RealmKey()
	if not db or not realm then return false, "db" end
	if ns.Config:IsReadOnly("account") then return false, "read-only" end
	local found = false
	for _, e in ipairs(self:OwnChars()) do if e.guid == guid then found = true end end
	if not found then return false, "unknown" end
	if type(db.mains) ~= "table" then db.mains = {} end
	db.mains[realm] = guid
	self:Publish()
	return true
end

-- Whether the name the client gives by GUID (GetPlayerInfoByGUID) is a rename of the saved one. On WoW Forever it gives
-- the first name only, without the surname (fix of M19.1, SPEC-23 §3.2): "Altone" is still "Altone Wintermane", and
-- only another first name is a rename. Then the saved name has no surname until the character logs in again.
function Accounts.Renamed(saved, given)
	if type(given) ~= "string" or given == "" or given == saved then return false end
	if type(saved) ~= "string" then return true end
	local first = saved:match("^([^ ]+) ") or saved
	return first:lower() ~= given:lower()
end

-- ACC-04: renamed characters follow their new name; a character the client no longer answers for, during STALE_DAYS,
-- is dropped. Without proof that the API answers for characters other than the logged-in one (state.proved) nothing is
-- ever dropped: an alt that is simply not played must stay. Returns the number dropped.
function Accounts:Prune()
	local db, C = accountDB(), compat()
	if not db or not C or type(db.chars) ~= "table" or ns.Config:IsReadOnly("account") then return 0 end
	local me, t, removed = C.Player.GUID(), now(), 0
	local answers = {}
	for _, list in pairs(db.chars) do
		for guid in pairs(list) do
			if guid ~= me then
				local info = C.Player.InfoByGUID(guid)
				answers[guid] = info or false
				if info then state.proved = true end
			end
		end
	end
	for realm, list in pairs(db.chars) do
		if type(list) == "table" then
			for guid, e in pairs(list) do
				if type(e) ~= "table" then
					list[guid] = nil
				elseif guid ~= me then
					local info = answers[guid]
					if info then
						e.answered = t
						if Accounts.Renamed(C.PairName(e.name, realm), info.name) then e.name = C.PairSaved(info.name, realm) state.dirtyOwn = true end
						if info.level then e.level = info.level end
					elseif state.proved and t - (e.answered or e.seen or t) > Accounts.STALE_DAYS * DAY then
						list[guid] = nil
						removed = removed + 1
						state.dirtyOwn = true
					end
				end
			end
		end
	end
	state.pruned = state.pruned + removed
	return removed
end

-- Every character this account has listed, on every realm: { [guid] = true }.
function Accounts:OwnGUIDs()
	local db, out = accountDB(), {}
	for _, list in pairs(db and type(db.chars) == "table" and db.chars or {}) do
		if type(list) == "table" then
			for guid in pairs(list) do if isGUID(guid) then out[guid] = true end end
		end
	end
	return out
end

-- Drops a character from the account's list (Personal: Characters:Delete, SPEC-23 §3.6, Q106), on every realm; never
-- the logged-in one. The own record goes out again without it at the next publication. Returns true when it was listed.
function Accounts:Forget(guid)
	local db, C = accountDB(), compat()
	if not db or type(db.chars) ~= "table" or ns.Config:IsReadOnly("account") then return false end
	if C and guid == C.Player.GUID() then return false end
	local found = false
	for _, list in pairs(db.chars) do
		if type(list) == "table" and list[guid] ~= nil then list[guid] = nil found = true end
	end
	if type(db.mains) == "table" then
		for realm, chosen in pairs(db.mains) do if chosen == guid then db.mains[realm] = nil end end
	end
	if found then
		state.dirtyOwn = true
		Accounts:MarkDirty()
	end
	return found
end

-- The guild of a character outside this guild, as the record says it (SPEC-11 §2.1-2.2): its name, "" for no guild, nil when
-- unknown (an entry written before M7.3 has no `guildAt`, and a stale key of this very guild says nothing about another one).
function Accounts.SharedGuild(e, key)
	if type(e.guildAt) ~= "number" or type(e.guildKey) ~= "string" then return nil end
	if e.guildKey == "" then return "" end
	if key ~= nil and e.guildKey == key then return nil end
	local _, name = ns.GuildKey.Split(e.guildKey)
	if type(name) ~= "string" or name == "" then return nil end
	return cutChars(name, Accounts.GUILD_NAME_MAX)
end

-- The own primary professions with their levels, as the record carries them: { { id, r, m, n }, ... } (at most two), or
-- nil when the game gives none (C_SkillInfo can be empty for a moment at login).
function Accounts.OwnProfs()
	local C = compat()
	local out = {}
	if not (C and C.TradeSkill and C.TradeSkill.OwnProfessions) then return nil end
	for _, p in ipairs(C.TradeSkill.OwnProfessions() or {}) do
		local id, rank = tonumber(p.skillLine), tonumber(p.rank)
		if id and rank and rank >= 1 and rank <= Accounts.PROF_RANK_MAX and (not ns.Recipes or ns.Recipes.IsPrimary(id)) then
			local max = tonumber(p.maxRank)
			out[#out + 1] = { id = id, r = floor(rank), m = max and max >= rank and max <= Accounts.PROF_RANK_MAX and floor(max) or nil,
				n = type(p.name) == "string" and p.name ~= "" and cutChars(p.name:gsub("[%c]", ""), Accounts.PROF_NAME_MAX) or nil }
			if #out == 2 then break end
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return #out > 0 and out or nil
end

-- The professions of another character's record, made safe to show: { { id, name, rank, maxRank, source = "shared",
-- time, author, from = "accounts" }, ... } sorted by skill line, at most two; an entry that is not a level is left out.
function Accounts.ProfsOf(rec)
	local out = {}
	if type(rec) ~= "table" or type(rec.profs) ~= "table" then return out end
	local seen = {}
	for i = 1, math.min(#rec.profs, 4) do
		local p = rec.profs[i]
		local id, rank, max = type(p) == "table" and p.id, type(p) == "table" and p.r, type(p) == "table" and p.m
		if type(id) == "number" and id == floor(id) and id > 0 and id < 100000 and not seen[id]
			and (not ns.Recipes or ns.Recipes.IsPrimary(id))
			and type(rank) == "number" and rank == floor(rank) and rank >= 1 and rank <= Accounts.PROF_RANK_MAX then
			seen[id] = true
			if not (type(max) == "number" and max == floor(max) and max >= rank and max <= Accounts.PROF_RANK_MAX) then max = nil end
			local name = type(p.n) == "string" and p.n or nil
			if name then
				name = cutChars(name:gsub("[%c]", ""), Accounts.PROF_NAME_MAX):gsub("|", "||")
				if name == "" then name = nil end
			end
			out[#out + 1] = { id = id, name = name, rank = rank, maxRank = max, source = "shared", time = rec.time,
				author = rec.author, from = "accounts" }
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	while #out > 2 do table.remove(out) end
	return out
end

-- The item level of a record (`il`, SPEC-23 §6.1), or nil when it has none or a value that is not one.
function Accounts.ItemLevelOf(rec)
	local v = type(rec) == "table" and rec.il or nil
	if type(v) ~= "number" or v ~= floor(v) or v < 1 or v > Accounts.IL_MAX then return nil end
	return v
end

-- The fields of this character's own `accounts` record.
function Accounts:BuildRecord()
	local C, db = compat(), accountDB()
	local me = C and C.Player.GUID()
	if not me or not db then return nil end
	local token = ns.Config:Token()
	if type(token) ~= "string" or token == "" then return nil end
	local list = self:OwnChars(true)
	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	local entries = {}
	for i, e in ipairs(list) do
		entries[i] = { guid = e.guid, name = e.name, realm = e.realm, classID = e.classID, level = e.level, inGuild = e.inGuild }
		if not e.inGuild then   -- SPEC-11 §2.2: only characters outside this guild carry their guild and last login
			entries[i].guild = Accounts.SharedGuild(e, key)
			if type(e.seen) == "number" then entries[i].seen = e.seen - e.seen % DAY end
		end
	end
	-- who stays when the list does not fit (SPEC-11 §2.3): the character itself, the guild's characters (the mutual
	-- listing needs them), then the ones outside by most recent login; whole entries go from the end of that order
	local order = {}
	for i, e in ipairs(list) do order[i] = i end
	table.sort(order, function(x, y)
		local a, b = list[x], list[y]
		if a.isSelf ~= b.isSelf then return a.isSelf end
		if a.inGuild ~= b.inGuild then return a.inGuild end
		if not a.inGuild and (entries[x].seen or 0) ~= (entries[y].seen or 0) then return (entries[x].seen or 0) > (entries[y].seen or 0) end
		if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
		if a.name ~= b.name then return a.name < b.name end
		return a.guid < b.guid
	end)
	local kept = {}
	for n = 1, math.min(#order, Accounts.MAX_CHARS) do kept[n] = order[n] end
	local function build()
		local keep, out = {}, {}
		for _, i in ipairs(kept) do keep[i] = true end
		for i, e in ipairs(entries) do if keep[i] then out[#out + 1] = e end end
		return out
	end
	local chars = build()
	local profs = Accounts.OwnProfs()
	local il = ns.ItemLevel and ns.ItemLevel:ForRecord() or nil
	local ri = ns.RoleIcons and ns.RoleIcons:ForRecord() or nil
	local room = Accounts.MAX_BYTES - (profs and ns.Config.EstimateSize(profs) or 0) - (il and 8 or 0) - (ri and 8 or 0)
	while #kept > 1 and ns.Config.EstimateSize(chars) > room do
		table.remove(kept)
		chars = build()
	end
	local mine = false
	for _, c in ipairs(chars) do if c.guid == me then mine = true end end
	if not mine then return nil end   -- the owner rule: a record lists its own character
	local main = self:Main()
	local listed = false
	for _, c in ipairs(chars) do if c.guid == main then listed = true end end
	local version = ns.Compat.AddonVersion()
	local engine = ns.Store:OnEngine()   -- there is no HELLO: what it would say goes in the record
	return { token = token, chars = chars, main = listed and main or me, addonVersion = version,
		profs = profs, il = il, ri = ri,
		rs = engine and ns.Rares and ns.Rares.Flag() or nil,   -- it takes rare sightings
		inp = engine and ns.InputDevice and ns.InputDevice.Read() or nil }
end

local function sameChars(a, b)
	if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
	for i, x in ipairs(a) do
		local y = b[i]
		if type(y) ~= "table" or x.guid ~= y.guid or x.name ~= y.name or x.realm ~= y.realm or x.classID ~= y.classID
			or x.level ~= y.level or x.inGuild ~= y.inGuild or x.guild ~= y.guild or x.seen ~= y.seen then return false end
	end
	return true
end

local function sameProfs(a, b)
	if a == nil or b == nil then return a == b end
	if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
	for i, x in ipairs(a) do
		local y = b[i]
		if type(y) ~= "table" or x.id ~= y.id or x.r ~= y.r or x.m ~= y.m or x.n ~= y.n then return false end
	end
	return true
end

-- Publishes this character's own record when it differs from the one held (no new `rev` for an identical record).
-- Returns true when a new revision was written, false plus a reason otherwise.
function Accounts:Publish()
	local S, C = ns.Store, compat()
	if not (S and C) or not (ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	local me = C.Player.GUID()
	if not me then return false, "player" end
	self:RegisterSelf()
	local fields = self:BuildRecord()
	if not fields then return false, "record" end
	local old = S:Get("accounts", me)
	if old and old.token == fields.token and old.main == fields.main and old.addonVersion == fields.addonVersion
		and sameChars(old.chars, fields.chars) and sameProfs(old.profs, fields.profs) and old.il == fields.il and old.rs == fields.rs
		and old.inp == fields.inp and old.ri == fields.ri then
		state.stats.skipped = state.stats.skipped + 1
		return false, "unchanged"
	end
	local rec, why = S:Put("accounts", me, fields)
	if not rec then return false, why end
	state.stats.published = state.stats.published + 1
	state.lastPublish, state.publishedOnce, state.dirtyOwn = now(), true, false
	state.publishedProfs = fields.profs ~= nil
	state.publishedIL, state.publishedRI = fields.il ~= nil, fields.ri ~= nil
	return true
end

-- The item level changed (Data/ItemLevel.lua, SPEC-23 §6.1): it goes out IL_MIN seconds after the last publication at
-- the latest, with whatever the game says then; a first value after a publication without one goes out at once (2 s).
-- One timer at a time.
local function changed(self, timer, before)
	if not (self.AUTO and ns.GuildKey and ns.GuildKey:Current()) or state[timer] then return false end
	local wait = 2
	if before and state.lastPublish then
		wait = math.max(wait, Accounts.IL_MIN - (now() - state.lastPublish))
	end
	state[timer] = true
	local C = compat()
	local ok = C and C.After(wait, function()
		state[timer] = false
		if ns.GuildKey and ns.GuildKey:Current() then Accounts:Publish() end
	end)
	if not ok then state[timer] = false end
	return ok and true or false
end
function Accounts:ItemLevelChanged() return changed(self, "ilTimer", state.publishedIL) end

-- The role icons changed (Data/RoleIcons.lua, M40.1): the same times as the item level.
function Accounts:RoleIconsChanged() return changed(self, "riTimer", state.publishedRI) end

-- GAME_PAD_ACTIVE_CHANGED on the new engine: the record says what the player plays with, INPUT_MIN seconds after the
-- last publication at the latest. One timer at a time.
function Accounts:InputChanged()
	if not (self.AUTO and state.publishedOnce and ns.Store:OnEngine()) or state.inputTimer then return false end
	local wait = math.max(2, Accounts.INPUT_MIN - (now() - (state.lastPublish or 0)))
	state.inputTimer = true
	local C = compat()
	local ok = C and C.After(wait, function()
		state.inputTimer = false
		if ns.GuildKey and ns.GuildKey:Current() then Accounts:Publish() end
	end)
	if not ok then state.inputTimer = false end
	return ok and true or false
end

-- SKILL_LINES_CHANGED: a skill-up (or a profession learned or dropped). The levels go out PROFS_MIN seconds after the last
-- publication at the latest, with whatever the game says then; a first reading after a publication without levels (the
-- skill lines were still empty at login) goes out at once. One timer at a time.
function Accounts:SkillsChanged()
	if not (self.AUTO and ns.GuildKey and ns.GuildKey:Current()) or state.skillTimer then return false end
	local wait = 2
	if state.publishedProfs and state.lastPublish then
		wait = math.max(wait, Accounts.PROFS_MIN - (now() - state.lastPublish))
	end
	state.skillTimer = true
	local C = compat()
	local ok = C and C.After(wait, function()
		state.skillTimer = false
		if ns.GuildKey and ns.GuildKey:Current() then Accounts:Publish() end
	end)
	if not ok then state.skillTimer = false end
	return ok and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- Other players: the groups (mutual listing) and the hints of the notes
---------------------------------------------------------------------------------------------------------------------
-- A public note's declaration: "main: Name" (this character's main is Name) or "alt: Name" (Name is this character's
-- alt), case-insensitive, at the start of the note. A Forever full name may have a space ("alt: Name Surname, tank"):
-- with `lookup(name) -> roster entry`, the prefix of 3, then 2, then 1 word before the first separator (, ; | / or the
-- end of the note) that names a roster member wins (SPEC-11 §6.6). Returns kind ("main"|"alt"), name, the entry; or
-- nil. Without `lookup` the name is the first word.
function Accounts.ParseNote(note, lookup)
	if type(note) ~= "string" then return nil end
	local word, rest = note:match("^%s*(%a+)%s*:%s*(.*)$")
	local kind = lower(word)
	if kind ~= "main" and kind ~= "alt" then return nil end
	local words = {}
	for w in rest:match("^[^,;|/]*"):gmatch("%S+") do
		words[#words + 1] = w
		if #words == 3 then break end
	end
	for n = lookup and #words or math.min(1, #words), 1, -1 do
		local name = table.concat(words, " ", 1, n):gsub("[%.!]+$", "")
		if name ~= "" then
			if not lookup then return kind, name end
			local target = lookup(name)
			if target then return kind, name, target end
		end
	end
	return nil
end

local function find(parent, x)
	while parent[x] ~= x do
		parent[x] = parent[parent[x]]
		x = parent[x]
	end
	return x
end

local function memberFrom(guid, entryOfRecord, rosterEntry, claimed)
	local m = { guid = guid, inGuild = rosterEntry ~= nil, claimed = claimed or nil }
	if entryOfRecord then
		-- what another client wrote is read with its types forced (DAT-01): a record held from before the owner rule may
		-- carry a level that is text, which would break the sorts, or a name with `|` codes
		m.name = Accounts.SafeName(entryOfRecord.name)
		m.realm = type(entryOfRecord.realm) == "string" and entryOfRecord.realm or nil
		m.classID = intOrNil(entryOfRecord.classID, 0, Accounts.CLASS_MAX)
		m.level = intOrNil(entryOfRecord.level, 0, Accounts.LEVEL_MAX)
	end
	if rosterEntry then
		m.name = rosterEntry.name or m.name
		m.classID = rosterEntry.classID or m.classID
		m.classFile = rosterEntry.classFile
		m.level = rosterEntry.level or m.level
	end
	return m
end

local function entryFor(rec, guid)
	for _, c in ipairs(rec.chars) do
		if type(c) == "table" and c.guid == guid then return c end
	end
	return nil
end

-- What the records say about a character outside the guild (SPEC-11 §2.4): from the entry with the highest `seen` among
-- the records of the account (a tie goes to the newest record, then the smaller author), cleaned like any text of others.
-- { guild = name | "" | nil, seen = number | nil, author, time }, or nil when no record knows anything.
function Accounts.AltGuildOf(guid, guids, recs)
	local best
	for _, id in ipairs(guids) do
		local rec = recs[id]
		for _, c in ipairs(rec and rec.chars or {}) do
			if type(c) == "table" and c.guid == guid and c.inGuild ~= true then
				local seen = type(c.seen) == "number" and c.seen >= 0 and c.seen < 2 ^ 40 and c.seen or nil
				local name = Accounts.SafeGuildName(c.guild)
				if name ~= nil or seen ~= nil then
					local better = not best or (seen or -1) > (best.seen or -1)
						or ((seen or -1) == (best.seen or -1) and (rec.time or 0) > (best.time or 0))
					if better then best = { guild = name, seen = seen, author = rec.author, time = rec.time } end
				end
			end
		end
	end
	return best
end

-- The BattleTag of each character that may join a group by it (fix of 2026-11-30): its own `contacts` record (the Store
-- accepts it only from the character or a mutually listed alt), with a BattleTag that validates, for a character holding
-- an account record or in the guild roster. Compared as published: the game gives one spelling per Battle.net account.
-- { [guid] = battleTag }.
function Accounts.BattleTags(recs, rosterOf)
	local S, C = ns.Store, ns.Contacts
	local out = {}
	if not (S and C) then return out end
	for id, rec in pairs(S:Records("contacts") or {}) do
		if type(rec) == "table" and rec.id == id and rec.del ~= true and isGUID(id) and (recs[id] or rosterOf(id)) then
			local tag = C.ValidateBattleTag(rec.battleTag)
			if tag then out[id] = tag end
		end
	end
	return out
end

-- Rebuilds the groups from the store and the roster. `yield` (a job of the executor, #686): called between two
-- characters; the groups read meanwhile are the ones before, and a change that comes meanwhile, or a reader that
-- rebuilt them first, drops this rebuild: nil.
function Accounts:Rebuild(yield)
	local S, R = ns.Store, ns.Roster
	local gen = state.gen
	local pause = yield or function() end
	local recs = {}
	for id, rec in pairs(S and S:Records("accounts") or {}) do
		if type(rec) == "table" and rec.id == id and rec.author == id and type(rec.chars) == "table" and rec.del ~= true then recs[id] = rec end
	end
	local rosterOf = function(guid) return R and R:ByGUID(guid) or nil end
	local parent = {}
	for guid in pairs(recs) do parent[guid] = guid end
	local function union(x, y)
		local a, b = find(parent, x), find(parent, y)
		if a ~= b then
			if a < b then parent[b] = a else parent[a] = b end
		end
	end
	-- union-find over the proven links, so the grouping is transitive (A-B and B-C make one account A-B-C)
	for guid, rec in pairs(recs) do
		pause()
		for _, c in ipairs(rec.chars) do
			local other = type(c) == "table" and c.guid or c
			if other ~= guid and recs[other] and S.Lists(recs[other], guid) then union(guid, other) end
		end
	end
	-- this client's own account (SPEC-05 §3, fix of 2026-11-29): the account-wide saved list proves that its characters
	-- are one player, whatever their records say. A record published before an alt existed (the main not logged in since)
	-- lists the alt one-sidedly only, which splits the account for everybody else until it is published again.
	local own = {}
	for _, e in ipairs(self:OwnChars()) do own[e.guid] = e end
	local ownAny
	for guid in pairs(own) do
		if recs[guid] then
			if ownAny then union(ownAny, guid) else ownAny = guid end
		end
	end
	-- one player per BattleTag (fix of 2026-11-30): characters whose own `contacts` record carries the same BattleTag are
	-- one account, whatever their `accounts` records say (an old record that does not list a newer alt, two game accounts
	-- of one Battle.net account). Only characters with an account record or in the guild roster count; a guild member
	-- whose account record is not held joins by its BattleTag alone.
	-- what is proved so far (mutual listing, this client's own list) is kept apart from what the BattleTag adds (review
	-- DAT-06): the BattleTag is only what a client says, so it counts the player once but never lends contacts or a bank
	-- delivery to another character (Accounts:ProofChars) and the member card says which link it is
	local proof = {}
	for guid in pairs(parent) do proof[guid] = find(parent, guid) end
	local ownProof = ownAny and proof[ownAny] or nil
	local firstOf = {}
	pause()
	for guid, tag in pairs(Accounts.BattleTags(recs, rosterOf)) do
		if not parent[guid] then parent[guid] = guid end
		if firstOf[tag] then union(firstOf[tag], guid) else firstOf[tag] = guid end
	end
	local comps = {}
	for guid in pairs(parent) do
		local root = find(parent, guid)
		local comp = comps[root]
		if not comp then comp = { id = root, guids = {} } comps[root] = comp end
		comp.guids[#comp.guids + 1] = guid
	end

	local groups, byGUID = {}, {}
	local ownGroup
	local ordered = {}
	for root, comp in pairs(comps) do
		pause()
		table.sort(comp.guids)
		local g = { id = root, members = {}, byGUID = {}, conflict = false, guids = comp.guids }
		for _, guid in ipairs(comp.guids) do
			local rec = recs[guid]
			local m = memberFrom(guid, rec and entryFor(rec, guid), rosterOf(guid), false)
			m.proof = proof[guid] or guid
			g.members[#g.members + 1], g.byGUID[guid] = m, m
			if rec then
				-- two tokens in one group: a new computer, or two game accounts joined by their BattleTag
				if not g.token then g.token = rec.token elseif g.token ~= rec.token then g.conflict = true end
				if not g.newest or (rec.time or 0) > (g.newest.time or 0) then g.newest = rec end
			end
			if own[guid] then ownGroup = g end
		end
		ordered[#ordered + 1] = g
	end
	table.sort(ordered, function(a, b) return a.id < b.id end)

	-- characters the members list that the guild cannot vouch for: out of the guild, not holders of a record. Each one
	-- joins ONE group (two records of one account that are not linked yet both claim it): this client's own account when
	-- it claims it, else the group with the most record holders, then the newest claim, then the smaller id.
	local claims, claimOrder = {}, {}
	for _, g in ipairs(ordered) do
		for _, guid in ipairs(g.guids) do
			pause()
			local rec = recs[guid]
			for _, c in ipairs(rec and rec.chars or {}) do
				local cg = type(c) == "table" and c.guid or nil
				if cg and isGUID(cg) and not recs[cg] and not rosterOf(cg) and validEntry(c) then
					local list = claims[cg]
					if not list then list = {} claims[cg] = list claimOrder[#claimOrder + 1] = cg end
					local mine = list[g]
					if not mine then list[g] = { entry = c, time = rec.time or 0, proof = proof[guid] or guid }
					elseif (rec.time or 0) > mine.time then mine.time = rec.time or 0 end
				end
			end
		end
	end
	local function better(g, t, best, bt)
		if not best or g == ownGroup then return true end
		if best == ownGroup then return false end
		if #g.guids ~= #best.guids then return #g.guids > #best.guids end
		if t ~= bt then return t > bt end
		return g.id < best.id
	end
	for _, cg in ipairs(claimOrder) do
		pause()
		local target, entry, bt, by
		if own[cg] and ownGroup then
			target, entry = ownGroup, claims[cg][ownGroup] and claims[cg][ownGroup].entry or own[cg]
			by = ownProof
		else
			for _, g in ipairs(ordered) do
				local x = claims[cg][g]
				if x and better(g, x.time, target, bt) then target, entry, bt, by = g, x.entry, x.time, x.proof end
			end
		end
		local m = memberFrom(cg, entry, nil, true)
		m.proof = by or cg
		target.members[#target.members + 1], target.byGUID[cg] = m, m
	end
	-- the own characters that no record lists yet (an alt that never published, in the guild or not)
	if ownGroup then
		for guid, e in pairs(own) do
			if not recs[guid] and not ownGroup.byGUID[guid] then
				local m = memberFrom(guid, e, rosterOf(guid), not rosterOf(guid))
				m.proof = ownProof or guid
				ownGroup.members[#ownGroup.members + 1], ownGroup.byGUID[guid] = m, m
			end
		end
		ownGroup.own = true
	end

	local key = ns.GuildKey and ns.GuildKey:Current() or nil
	for _, g in ipairs(ordered) do
		pause()
		local newest = g.newest
		-- the guild and last login of the members outside the guild (SPEC-11 §2.4); this client's own alts from its own list
		for _, m in ipairs(g.members) do
			if not m.inGuild then
				m.altGuild = Accounts.AltGuildOf(m.guid, g.guids, recs)
				local e = g == ownGroup and own[m.guid]
				if not m.altGuild and e then
					local seen = type(e.seen) == "number" and e.seen or nil
					local name = Accounts.SharedGuild(e, key)
					if name ~= nil or seen ~= nil then m.altGuild = { guild = name, seen = seen } end
				end
			end
		end
		-- the main: the player's choice (this client's own for its account; else the newest record's), else the highest level
		g.main, g.mainSource = nil, "default"
		if g == ownGroup then
			local main, source = self:Main()
			if main and g.byGUID[main] then g.main, g.mainSource = main, source end
		end
		if not g.main and newest and type(newest.main) == "string" and g.byGUID[newest.main] then g.main, g.mainSource = newest.main, "chosen" end
		table.sort(g.members, function(a, b)
			if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
			if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
			return a.guid < b.guid
		end)
		if newest then g.time, g.author = newest.time, newest.author end   -- the record the group is read from (M7.2 label)
		if not g.main then g.main = g.members[1].guid end
		g.guids, g.newest = nil, nil
		groups[#groups + 1] = g
	end

	-- hints from public notes, for roster members who are in no group (ACC-05)
	if R then
		local function groupFor(guid)
			for _, g in ipairs(groups) do if g.byGUID[guid] then return g end end
		end
		for _, e in ipairs(R:Members()) do   -- a rebuild of the roster makes a new list: this one does not change
			pause()
			if e.guid and not recs[e.guid] and not groupFor(e.guid) then
				local kind, _, target = Accounts.ParseNote(e.note, function(name) return R:ByName(name) end)
				if target and target.guid and target.guid ~= e.guid then
					local g = groupFor(target.guid)
					if not g then
						g = { id = target.guid, members = {}, byGUID = {}, conflict = false, hintOnly = true }
						local m = memberFrom(target.guid, nil, target, false)
						m.hint = true
						g.members[1], g.byGUID[target.guid] = m, m
						g.main, g.mainSource = target.guid, "hint"
						groups[#groups + 1] = g
					end
					local m = memberFrom(e.guid, nil, e, false)
					m.hint = true
					g.members[#g.members + 1], g.byGUID[e.guid] = m, m
					if kind == "alt" and g.mainSource == "hint" and g.hintOnly then
						g.main = e.guid   -- "alt: Name" means this character is the main and Name its alt
					end
				end
			end
		end
	end

	table.sort(groups, function(a, b) return a.id < b.id end)
	local list = {}
	for _, g in ipairs(groups) do
		for _, m in ipairs(g.members) do
			m.isMain = m.guid == g.main
			byGUID[m.guid] = g
		end
		list[#list + 1] = g
	end
	if yield and (state.gen ~= gen or not state.dirty) then return nil end
	state.groups, state.byGUID, state.list, state.dirty = groups, byGUID, list, false
	if yield and ns.Bus then ns.Bus:EmitPaced(yield, "ACCOUNTS_UPDATED", #list) else emit("ACCOUNTS_UPDATED", #list) end
	return #list
end

function Accounts:MarkDirty() state.dirty, state.gen = true, state.gen + 1 end

-- Brings the groups up to date in slices, for a job that is about to ask for them (#686): a reader of stale groups
-- rebuilds them whole, in its own frame. Nothing to do while nothing changed. After UPDATE_TRIES rebuilds dropped by a
-- change meanwhile they stay stale. Returns true when they are up to date.
Accounts.UPDATE_TRIES = 3
function Accounts:Update(yield)
	if not yield then self:Groups() return true end
	for _ = 1, Accounts.UPDATE_TRIES do
		if not state.dirty then break end
		self:Rebuild(yield)
	end
	return not state.dirty
end

-- Every group, sorted by id (a hash of nothing: the order is stable, not meaningful); a caller sorts for display.
function Accounts:Groups()
	if state.dirty then self:Rebuild() end
	return state.list
end

-- The group of a character, or nil when it is in none (a member without the addon and without a note).
function Accounts:GroupOf(guid)
	if state.dirty then self:Rebuild() end
	return guid and state.byGUID[guid] or nil
end

-- The other characters of the same account (members of the group except `guid`), main first; an empty list when none.
function Accounts:Alts(guid)
	local g = self:GroupOf(guid)
	local out = {}
	if not g then return out end
	for _, m in ipairs(g.members) do if m.guid ~= guid then out[#out + 1] = m end end
	table.sort(out, function(a, b)
		if a.isMain ~= b.isMain then return a.isMain end
		return false
	end)
	return out
end

-- The main of the group of `guid`: the member table, or nil.
function Accounts:MainOf(guid)
	local g = self:GroupOf(guid)
	return g and g.byGUID[g.main] or nil
end

-- The characters that count as one account for the likes and the social index (SPEC-07): the PROVED characters of the
-- group of `guid` (mutual listing, and the characters outside the guild they list), or the character alone when it is in
-- no group or joined to one only by a note (a hint is shown in the roster, it never merges likes or minutes).
function Accounts:ProvedChars(guid)
	local g = self:GroupOf(guid)
	local m = g and g.byGUID[guid]
	if not g or not m or m.hint then return { guid } end
	local out = {}
	for _, x in ipairs(g.members) do
		if not x.hint then out[#out + 1] = x.guid end
	end
	return out
end

-- The characters PROVED to be one player with `guid` (review DAT-06): the members of its group linked to it by the mutual
-- listing or this client's own list, not those joined by the BattleTag alone (a client may claim any BattleTag), and
-- never a hint. For what another character must not lend: contacts, the bank deliveries of a request.
function Accounts:ProofChars(guid)
	local g = self:GroupOf(guid)
	local m = g and g.byGUID[guid]
	if not g or not m or m.hint then return { guid } end
	local out = {}
	for _, x in ipairs(g.members) do
		if not x.hint and x.proof == m.proof then out[#out + 1] = x.guid end
	end
	return out
end

-- true when `a` and `b` are in one group only because their `contacts` records carry the same BattleTag (review DAT-06):
-- the member card says so, since the BattleTag is not proved.
function Accounts:ByBattleTagOnly(a, b)
	local g = self:GroupOf(a)
	local ma, mb = g and g.byGUID[a], g and g.byGUID[b]
	if not (ma and mb) or ma.hint or mb.hint then return false end
	return ma.proof ~= mb.proof
end

-- A stable key of the account of `guid` for the likes and the social index: the smallest GUID of its proved characters.
function Accounts:AccountKey(guid)
	if type(guid) ~= "string" then return nil end
	local key = guid
	for _, g in ipairs(self:ProvedChars(guid)) do if g < key then key = g end end
	return key
end

-- The account token of a character (its own record), for contacts; nil without an addon record.
function Accounts:TokenOf(guid)
	local g = self:GroupOf(guid)
	if g and g.token then return g.token end
	return ns.Store and ns.Store:TokenOf(guid) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Start and events
---------------------------------------------------------------------------------------------------------------------
local function schedule(seconds, fn)
	local C = compat()
	if C then C.After(seconds, fn) end
end

-- At login (once the guild is known): add the character, check the stale ones, publish.
function Accounts:Start()
	if not self.AUTO then return false end
	self:RegisterSelf()   -- also without a guild: the other characters of the account show "No guild" (SPEC-11 §2.1)
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false end
	schedule(Accounts.PUBLISH_DELAY, function()
		if not (ns.GuildKey and ns.GuildKey:Current()) then return end
		Accounts:Prune()
		Accounts:Publish()
	end)
	return true
end

function Accounts:DebugLines()
	local groups = self:Groups()
	local multi, claimed, hints = 0, 0, 0
	for _, g in ipairs(groups) do
		if #g.members > 1 then multi = multi + 1 end
		for _, m in ipairs(g.members) do
			if m.claimed then claimed = claimed + 1 end
			if m.hint then hints = hints + 1 end
		end
	end
	local db = accountDB() or {}
	local own = 0
	for _, list in pairs(type(db.chars) == "table" and db.chars or {}) do for _ in pairs(list) do own = own + 1 end end
	return {
		("Accounts: %d group(s), %d with several characters, %d claimed outside the guild, %d from notes"):format(#groups, multi, claimed, hints),
		("  own list: %d character(s); published %d, unchanged %d; dropped as stale %d%s"):format(own, state.stats.published,
			state.stats.skipped, state.pruned, state.proved and "" or " (never: no proof the client answers for other characters)"),
		("  own character: %s"):format(state.lastRegister and ("last registration " .. state.lastRegister) or "not registered yet"),
	}
end

if ns.addon then
	ns.addon.Accounts = Accounts
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Accounts", function() return Accounts:DebugLines() end) end
	ns.EmbedEvents(Accounts)
	Accounts:RegisterEvent("SKILL_LINES_CHANGED", function() Accounts:SkillsChanged() end)
	pcall(Accounts.RegisterEvent, Accounts, "GAME_PAD_ACTIVE_CHANGED", function() Accounts:InputChanged() end)
	Accounts:RegisterEvent("PLAYER_LEVEL_UP", function()
		if Accounts.AUTO and ns.GuildKey and ns.GuildKey:Current() then
			Accounts:RegisterSelf()
			schedule(2, function() Accounts:Publish() end)
		end
	end)
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set) if set == "accounts" or set == "contacts" then Accounts:MarkDirty() end end)
		ns.Bus:On("ROSTER_UPDATED", function()
			Accounts:MarkDirty()
			-- somebody joined or left the guild: the "in guild" flags of the own list may have changed
			if Accounts.AUTO and state.publishedOnce and state.lastPublish and now() - state.lastPublish >= Accounts.REPUBLISH_MIN then
				Accounts:Publish()
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Accounts:MarkDirty()
			state.publishedOnce, state.lastPublish = false, nil
			Accounts:Start()
		end)
	end
	-- the player chose to take rare sightings, or not any more (the new engine)
	if ns.Bus then
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if Accounts.AUTO and state.publishedOnce and ns.Store:OnEngine() and ns.GuildKey and ns.GuildKey:Current() then Accounts:Publish() end
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Accounts:Start() end) end
end
