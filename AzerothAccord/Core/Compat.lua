-- Compat: the only door to the game API (SPEC-01 §3, §5). Every call is guarded: a missing, failing or restricted API
-- turns one feature off, never the addon. Lua 5.1.
-- Adapted from Azeroth Guild Finder (Core/Compat.lua), same owner, GPL-3.0 (ADR 0018): the guarded calls, secret
-- values, guild, player, restrictions, time and encoding come from there; the channel helpers are left out (Accord uses
-- only GUILD, OFFICER and WHISPER, ADR 0004) and the club, group, trade skill, guild bank and Battle.net helpers and
-- the feature capabilities of SPEC-01 §5 are new.
--
-- Names used here are checked against the Forever API dump (../WoW-Addons/docs/api.json). Many are only named there,
-- without a signature (GetGuildRosterLastOnline and the guild event log QueryGuildEventLog, GetNumGuildEvents,
-- GetGuildEventInfo among them), marked [verify]. Some older global fallbacks are not in it (CanEditOfficerNote,
-- GetInspectGuildInfo, InviteUnit, GetItemInfo, GetItemInfoInstant, GetContainerItemInfo, GetContainerNumSlots,
-- IsAddOnLoaded): harmless, since every call is guarded. The M0 probe results are not in yet, so the APIs the spec
-- marks [verify] (S2 club fields, S3 guild recipes, S4 own recipes, S5 OFFICER, S7 group GUIDs, S8 BattleTag, S9 bank
-- logs) all go through here and degrade to nil / false / "unknown" without an error.
local ADDON_NAME, ns = ...
ns = ns or {}
local Compat = {}
ns.Compat, ns.modules = Compat, ns.modules or {}
ns.modules.Compat = Compat

local AVAILABLE, MISSING, ERROR, RESTRICTED = "available", "missing", "error", "restricted"
Compat.AVAILABLE, Compat.MISSING, Compat.ERROR, Compat.RESTRICTED = AVAILABLE, MISSING, ERROR, RESTRICTED
-- States of a feature capability (SPEC-01 §5): it works, it does not, or the client has the API but the data has not
-- shown yet whether the server fills it.
local UNKNOWN = "unknown"
Compat.UNKNOWN = UNKNOWN

local type, pcall, select, pairs, ipairs, tostring, tonumber, unpack = type, pcall, select, pairs, ipairs, tostring, tonumber, unpack
local floor, min = math.floor, math.min

---------------------------------------------------------------------------------------------------------------------
-- Resolve, secret values, guarded calls
---------------------------------------------------------------------------------------------------------------------

local function index(value, part) return value[part] end   -- one function for every step: no closure per lookup
local PARTS = {}                                              -- path -> its names, split once (the paths are a fixed set)

-- "C_Club.GetGuildClubId" -> the value in the global table, or nil. Never raises.
function Compat.Resolve(path)
	if type(path) ~= "string" or path == "" then return nil end
	local parts = PARTS[path]
	if not parts then
		parts = {}
		for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
		PARTS[path] = parts
	end
	local value = _G
	for i = 1, #parts do
		if type(value) ~= "table" then return nil end
		local ok, nextValue = pcall(index, value, parts[i])
		if not ok then return nil end
		value = nextValue
	end
	return value
end
local Resolve = Compat.Resolve

-- A secret value can be passed around but not read, compared or used in arithmetic: never look inside one.
-- The client functions are looked up on every call (they may appear late, tests replace them).
function Compat.IsSecret(value)
	if value == nil then return false end
	if issecretvalue and issecretvalue(value) then return true end
	if canaccessvalue and not canaccessvalue(value) then return true end
	if type(value) == "table" and issecrettable and issecrettable(value) then return true end
	return false
end
local IsSecret = Compat.IsSecret

-- The value, or nil when the client hides it.
function Compat.Readable(value)
	if IsSecret(value) then return nil end
	return value
end
local Readable = Compat.Readable

local function restrictedMessage(message)
	message = tostring(message):lower()
	return message:find("restrict", 1, true) or message:find("secret", 1, true) or message:find("forbidden", 1, true)
		or message:find("blocked", 1, true) or message:find("lockdown", 1, true)
end

-- Runs fn(...) under pcall. Returns state, detail, count, values-table. A secret result is dropped (nil) and the
-- state becomes restricted; an error that talks about restrictions is restricted, any other error is error.
-- The values and their count: select("#") counts the nils too, `#` on a table with holes gives any border (API-03: an API
-- returning (a, nil, nil, d) could lose d).
local function pack(...) return select("#", ...), { ... } end

local function run(fn, ...)
	if type(fn) ~= "function" then return MISSING, "not a function", 0, {} end
	local n, packed = pack(pcall(fn, ...))
	if not packed[1] then
		local message = tostring(packed[2])
		return restrictedMessage(message) and RESTRICTED or ERROR, message:sub(1, 120), 0, {}
	end
	local state, values, count = AVAILABLE, {}, n - 1
	for i = 1, count do
		local v = packed[i + 1]
		if IsSecret(v) then state, v = RESTRICTED, nil end
		values[i] = v
	end
	return state, state == RESTRICTED and "secret value" or nil, count, values
end

-- Compat.Call("C_Club.GetGuildClubId", ...) -> state, value1, value2, ...
function Compat.Call(path, ...)
	local state, _, count, values = run(Resolve(path), ...)
	return state, unpack(values, 1, count)
end

-- First value only when the call is available, else nil (plus the state as second result).
local function first(path, ...)
	local state, _, _, values = run(Resolve(path), ...)
	if state == AVAILABLE then return values[1], state end
	return nil, state
end

-- Every value when the call is available (a table and the count), else nil, 0, state.
local function all(path, ...)
	local state, _, count, values = run(Resolve(path), ...)
	if state == AVAILABLE then return values, count, state end
	return nil, 0, state
end

-- Every value of a call that ran, secret ones as nil (a table and the count, plus the state, "restricted" when
-- something was hidden), or nil, 0, state when it did not run. For rows where one hidden field must not hide the rest.
local function readable(path, ...)
	local state, _, count, values = run(Resolve(path), ...)
	if state == AVAILABLE or (state == RESTRICTED and count > 0) then return values, count, state end
	return nil, 0, state
end

-- A copy of the readable plain fields of a table the client gave (secret fields and nested secret tables dropped).
-- Nested tables are copied one level deep; anything deeper is dropped (no client table Accord reads is deeper).
local function readableCopy(t, depth)
	if type(t) ~= "table" or IsSecret(t) then return nil end
	depth = depth or 0
	local out = {}
	for k, v in pairs(t) do
		if not IsSecret(k) and not IsSecret(v) then
			if type(v) == "table" then
				if depth < 1 then out[k] = readableCopy(v, depth + 1) end
			elseif type(v) ~= "function" and type(v) ~= "userdata" then
				out[k] = v
			end
		end
	end
	return out
end
Compat.ReadableCopy = readableCopy

-- The same, SCHEMATIC_DEPTH tables deep (a recipe's schematic: its slots, their reagents, each reagent).
local SCHEMATIC_DEPTH = 4
local function deepCopy(t, depth)
	if type(t) ~= "table" or IsSecret(t) then return nil end
	local out = {}
	for k, v in pairs(t) do
		if not IsSecret(k) and not IsSecret(v) then
			if type(v) == "table" then
				if depth < SCHEMATIC_DEPTH then out[k] = deepCopy(v, depth + 1) end
			elseif type(v) ~= "function" and type(v) ~= "userdata" then
				out[k] = v
			end
		end
	end
	return out
end

-- A non-empty string, or nil. A secret value (a field of a table the client handed over) is nil: it must never be
-- compared (issue #799: "attempt to compare ... a secret string value").
local function str(v)
	if IsSecret(v) then return nil end
	return type(v) == "string" and v ~= "" and v or nil
end

-- "Name", "Name-Realm", "Name Surname" or "Name Surname-Realm" (a Forever full name may have a space) -> name, realm
-- (nil without a realm part). The realm starts after the LAST hyphen (SPEC-11 §6.6); a name without one is of the
-- player's realm. Every module splits names with this one function.
function Compat.SplitName(name)
	if type(name) ~= "string" or IsSecret(name) then return nil, nil end
	local short, realm = name:match("^(.-)%-([^%-]+)$")
	if short and short ~= "" then return short, realm end
	return name, nil
end

-- The names of players on a client without realms (WoW Forever; ADR 0064). A character is "Name Surname" there. Its name comes in
-- as "Anna Bell" (the roster, the sender of a message), "Anna-Bell" (a player link, a unit), "Anna Bell-Forever" and
-- "Anna-Bell-Forever" (the files of the addons, FDCP). These functions are the one place that knows the forms. With realms, and while
-- it is not known yet whether there are any (Player.NoRealms), every name comes back as it was given.

-- The two whole forms with "Forever" as "Anna Bell"; any other name unchanged. For the keys that are in signed ids (FormKey below,
-- Blacklist.NameKey): what they gave for a form before M41 they give now.
local function cutForever(name)
	local whole, last = name:match("^([^%s%-]+[%s%-]+[^%s%-].*)%-([^%-]+)$")
	if last and last:lower() == Compat.Player.NO_REALM:lower() then return (whole:gsub("%-", " ")) end
	return name
end
function Compat.WithoutForever(name)
	if type(name) ~= "string" or IsSecret(name) or not Compat.Player.NoRealms() then return name end
	return cutForever(name)
end

-- The one reader: every form above -> "Anna Bell", the form of the roster and of the screen. What follows a surname and a hyphen is a
-- realm, also one the client adds. "Anna-Forever" is "Anna": a first name alone is never completed. "Anna-Bell" is read as a surname;
-- it may also be a realm that the client added inside an instance, so whoever looks for a member asks the roster (Roster:ByName).
function Compat.ShownName(name)
	if type(name) ~= "string" or IsSecret(name) or not Compat.Player.NoRealms() or name:find("^Player%-%d") then return name end
	local first, gap, surname = name:match("^([^%s%-]+)([%s%-]+)([^%-]+)")
	surname = surname and surname:match("^(.-)%s*$")
	if not surname or surname == "" then return name end
	if gap == "-" and #name == #first + 1 + #surname and surname:lower() == Compat.Player.NO_REALM:lower() then return first end
	return first .. " " .. surname
end

-- The name for the places that leave the realm out: ShownName, and with realms the name before the realm. nil for no name.
function Compat.ShortName(name) return (Compat.SplitName(Compat.ShownName(name))) end

-- The name as the files of this computer keep it on a client without realms: "Anna-Bell-Forever" (ADR 0065). The rule is the one of the
-- shared library (AzerothLib-Client-1.0), the same for every addon. A name that the library is not sure of stays as it is ("Anna Moss-Lind",
-- "Anna"), and so does one that WithoutForever would not read back as the same player; with `exact` (the names that are published
-- later), as the very same text. Then a second result says why. With realms every name stays as it is. Never for what is sent.
function Compat.SavedName(name, exact)
	if type(name) ~= "string" or IsSecret(name) or not Compat.Player.NoRealms() then return name end
	local Client = LibStub and LibStub("AzerothLib-Client-1.0", true)
	if not (Client and Client.SavedName) then return name, "library" end
	local saved, why = Client.SavedName(name)
	if not saved or why then return name, why or "unclear" end
	local back = Compat.WithoutForever(saved)
	if back ~= name and (exact or back ~= Compat.ShownName(name)) then return name, "unclear" end
	return saved
end

-- true when `saved`, a name from a file, is `name` of the roster, in either form. Only texts are compared, the client is not asked: for
-- the modules that look at every member of the guild.
function Compat.SameName(saved, name)
	return saved == name or type(saved) == "string" and type(name) == "string" and #saved > #name
		and saved == name:gsub(" ", "-") .. "-" .. Compat.Player.NO_REALM
end

-- The same two for the tables that keep the realm beside the name (the account's characters, My characters, the bags, the private
-- blacklist). `realm` is the saved one: where it is a real realm the name stays as it is. PairName reads, and does not ask the client, so the
-- answer is the same before the login is over: two of these tables are copied into signed records. PairSaved writes; `before` is the
-- name that is there, kept when it is the same player. Longer than PAIR_MAX bytes it stays as it is: v1.0.4 drops such an entry.
Compat.PAIR_MAX = 48
function Compat.PairName(name, realm)
	if type(name) ~= "string" or IsSecret(name) or realm ~= nil and realm ~= Compat.Player.NO_REALM then return name end
	return cutForever(name)
end
function Compat.PairSaved(name, realm, before)
	if type(name) ~= "string" or IsSecret(name) or realm ~= Compat.Player.NO_REALM then return name end
	if before ~= name and Compat.SameName(before, name) then return before end
	local saved = Compat.SavedName(name, true)
	return #saved <= Compat.PAIR_MAX and saved or name
end

-- One key for the spellings of a name: lower case, a hyphen for the space. It is in ids that are signed (Applications.FormKey).
function Compat.FormKey(name)
	if type(name) ~= "string" then return nil end
	return (Compat.WithoutForever(name):lower():gsub(" ", "-"))
end

-- The realm for the screen and the exports: "" for the "Forever" that stands for none, else the realm as it is.
function Compat.ShownRealm(realm)
	if realm == Compat.Player.NO_REALM and Compat.Player.NoRealms() then return "" end
	return realm
end

-- true for a character name the addon may hand to the client (a whisper, an invitation): no escape sequence, no control
-- character, no space at either end or twice in a row. One space inside is a Forever full name ("Name Surname").
function Compat.PlainName(name)
	return type(name) == "string" and not IsSecret(name) and name ~= "" and #name <= 64 and not name:find("[|%c]") and not name:find("^%s")
		and not name:find("%s$") and not name:find("%s%s") and true or false
end

-- The link form of a Forever full name: "Name Surname" -> "Name-Surname", the form the game uses in player links and
-- in the sender of addon messages. C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator when the client has it (in the
-- Forever dump); else, on a client without realms, the one space becomes a hyphen. nil when there is nothing to change
-- or the client hides the result.
function Compat.LinkName(fullName)
	if type(fullName) ~= "string" or IsSecret(fullName) or not fullName:find(" ", 1, true) then return nil end
	local fn = Resolve("C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator")
	if type(fn) == "function" then
		local ok, out = pcall(fn, fullName)
		if ok and type(out) == "string" and not IsSecret(out) and out ~= "" and out ~= fullName then return out end
	end
	if fullName:find("-", 1, true) then return nil end   -- "Name Surname-Realm": not a plain full name
	if Compat.Player.Realm() then return nil end
	local out = fullName:gsub(" ", "-")
	return out
end

local function num(v)
	if IsSecret(v) then return nil end
	return type(v) == "number" and v == v and v or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Guild
---------------------------------------------------------------------------------------------------------------------
local Guild = {}
Compat.Guild = Guild
Guild.MAX_ROSTER = 1000   -- a guild has at most 1000 members

-- Guild club id (the C_Club side of the guild); nil without a guild or when the API is missing.
function Guild.ClubId()
	local id = first("C_Club.GetGuildClubId")
	if type(id) == "number" or type(id) == "string" then return id end
	return nil
end
local guildClubId = Guild.ClubId

-- The member ids of the guild club, in the order the client gives them.
local function clubMemberIds()
	local clubId = guildClubId()
	if not clubId then return nil, nil end
	local ids = first("C_Club.GetClubMembers", clubId)
	if type(ids) ~= "table" then return nil, clubId end
	return ids, clubId
end

function Guild.InGuild()
	local v, state = first("IsInGuild")
	if state == AVAILABLE then return v and true or false end
	return guildClubId() ~= nil   -- the fallback: a guild club exists
end

-- The guild's name: GetGuildInfo("player"), else the guild club's name. On WoW Forever GetGuildInfo answered without a
-- name while the guild club was there (found in game, 2026-11-27: "guild key known: no" with 63 members read from the
-- club), so the club is asked whenever GetGuildInfo gives no name, not only when the function is missing.
function Guild.GuildName()
	local name = first("GetGuildInfo", "player")
	if str(name) then return name end
	local clubId = guildClubId()
	if clubId then
		local info = first("C_Club.GetClubInfo", clubId)
		if type(info) == "table" and not IsSecret(info) and str(info.name) then return info.name end
	end
	return nil
end

-- true while GetGuildInfo and the guild club give two different names: one of them is late (a change of guild, or of the guild's name).
function Guild.TwoNames()
	local name, clubId = first("GetGuildInfo", "player"), guildClubId()
	local info = clubId and str(name) and first("C_Club.GetClubInfo", clubId) or nil
	-- A secret name on either side is "unknown", not "different" (issue #799).
	return type(info) == "table" and not IsSecret(info) and str(info.name) ~= nil and str(name) ~= nil
		and info.name ~= name
end

-- guildName, rankName, rankIndex (0 = Guild Master), or nil.
function Guild.PlayerRank()
	local values = all("GetGuildInfo", "player")
	if values and str(values[1]) then return values[1], str(values[2]), num(values[3]) end
	return nil
end

-- The guild's own realm on connected realms (the 4th result of GetGuildInfo), nil when it is the player's realm or
-- the client does not say.
function Guild.GuildRealm()
	local values = all("GetGuildInfo", "player")
	return values and str(values[4]) or nil
end

function Guild.IsGuildLeader()
	local v, state = first("IsGuildLeader")
	if state == AVAILABLE then return v and true or false end
	local _, _, rankIndex = Guild.PlayerRank()
	return rankIndex == 0
end

-- true when the player may invite to the guild (CanGuildInvite); false when not or when the API is missing (M22.3).
function Guild.CanInvite()
	local v, state = first("CanGuildInvite")
	return state == AVAILABLE and v == true
end

-- Invites `name` to the guild with the game's own invite (C_GuildInfo.Invite, else the global GuildInvite; protected: it works only from the hardware click of
-- the player, so every caller is a button handler, ADR 0023; M22.3 [verify in game]). false for a name that is not a plain
-- character name, when the player may not invite, or when the client has no such function; the second result is the
-- state of the call (RESTRICTED: the client refused it, Compat.Protected, issue #455).
function Guild.Invite(name)
	if not Compat.PlainName(name) then return false, "name" end
	if not Guild.CanInvite() then return false, "rank" end
	local state = Compat.Protected("C_GuildInfo.Invite", name)
	if state == MISSING or state == ERROR then state = Compat.Protected("GuildInvite", name) end
	return state == AVAILABLE, state
end

-- Officer: the client says so, or the player leads the guild.
function Guild.IsOfficer()
	if Guild.IsGuildLeader() then return true end
	local v, state = first("C_GuildInfo.IsGuildOfficer")
	return state == AVAILABLE and v and true or false
end

-- true when the player may read the officers' notes, false when not or when the API is missing. The Forever dump has
-- C_GuildInfo.CanViewOfficerNote only, not the old global (API-01: asking only the global, the note was never shown).
function Guild.CanViewOfficerNote()
	for _, path in ipairs({ "C_GuildInfo.CanViewOfficerNote", "CanViewOfficerNote" }) do
		local v, state = first(path)
		if state == AVAILABLE then return v == true end
	end
	return false
end

-- The guild message of the day as the game gives it ("" when there is none), nil when the client does not say. Accord
-- never sets it (SPEC-18 BUL-01).
function Guild.Motd()
	for _, path in ipairs({ "C_GuildInfo.GetMOTD", "GetGuildRosterMOTD" }) do
		local v, state = first(path)
		if state == AVAILABLE and type(v) == "string" then return v end
	end
	return nil
end

-- The guild tabard of `unit` ("player" by default) as the game gives it: C_GuildInfo.GetGuildTabardInfo (in the dump with
-- an optional unit; GuildTabardInfo's fields are not, Data/Emblems.lua reads them [verify in M20.6, SPEC-25 §14]), nil
-- when the client gives none (no guild, no tabard, or not loaded yet: GUILDTABARD_UPDATE). Read only (M20.3).
function Guild.TabardInfo(unit)
	local v, state = first("C_GuildInfo.GetGuildTabardInfo", unit or "player")
	if state == AVAILABLE and type(v) == "table" then return readableCopy(v) end   -- a secret field is left out, never compared
	return nil
end

-- true / false as the client says whether this player may do `op` ("promote" | "demote" | "remove" | "note", with
-- noteKind "public" | "officer"), nil when it does not tell. Only reads permissions [verify]: nothing is changed.
local PERMISSIONS = {
	promote = { "CanGuildPromote" }, demote = { "CanGuildDemote" }, remove = { "CanGuildRemove" },
	public = { "CanEditPublicNote" }, officer = { "C_GuildInfo.CanEditOfficerNote", "CanEditOfficerNote" },
}
function Guild.MayDo(op, noteKind)
	for _, path in ipairs(PERMISSIONS[op == "note" and noteKind or op] or {}) do
		local v, state = first(path)
		if state == AVAILABLE then return v and true or false end
	end
	return nil
end

-- The guild's ranks, { { index (0 = Guild Master), name }, ... }; from the roster when the client does not list them.
function Guild.Ranks()
	local out = {}
	local n = tonumber((first("GuildControlGetNumRanks"))) or 0
	for i = 1, min(n, 20) do
		local name = str((first("GuildControlGetRankName", i)))
		if name then out[#out + 1] = { index = i - 1, name = name } end
	end
	if #out > 0 then return out end
	local seen = {}
	for _, row in ipairs(Guild.Roster()) do
		local i = row.rankIndex
		if i and not seen[i] then
			seen[i] = true
			out[#out + 1] = { index = i, name = row.rankName or tostring(i) }
		end
	end
	table.sort(out, function(a, b) return a.index < b.index end)
	return out
end

-- Opens (or closes) the game's guild window, out of combat only. Returns true when the client accepted the call [verify].
function Guild.ToggleWindow()
	if (first("InCombatLockdown")) then return false end
	local _, state = first("ToggleGuildFrame")
	return state == AVAILABLE
end

-- Asks the server for a fresh roster (GUILD_ROSTER_UPDATE follows). Returns the call state.
function Guild.RequestRoster()
	local _, state = first("C_GuildInfo.GuildRoster")
	return state
end

-- total, online. Falls back to the guild club members; online is nil when only the club is known.
function Guild.RosterCount()
	local values = all("GetNumGuildMembers")
	if values and type(values[1]) == "number" then return values[1], values[2] end
	local ids = clubMemberIds()
	if ids then return #ids, nil end
	return 0, nil
end

-- Hours since the member was last online, from years, months, days, hours. Months count 30 days, years 365.
function Compat.LastOnlineHours(years, months, days, hours)
	years, months, days, hours = tonumber(years) or 0, tonumber(months) or 0, tonumber(days) or 0, tonumber(hours) or 0
	return years * 8760 + months * 720 + days * 24 + hours
end

-- Hours since member i was last online (nil while online or unknown). GetGuildRosterLastOnline is [verify].
function Guild.LastOnline(index)
	local values = all("GetGuildRosterLastOnline", index)
	if values then
		if values[1] == nil and values[2] == nil and values[3] == nil and values[4] == nil then return nil end
		return Compat.LastOnlineHours(values[1], values[2], values[3], values[4])
	end
	return nil
end

-- One roster row: { name, rankName, rankIndex, level, classFile, classID, zone, note, officerNote, online, guid,
-- lastOnlineHours, source } or nil. GetGuildRosterInfo first; the C_Club members when it is missing.
-- `source` is "roster" or "club" (ADR 0010: the interface says where a value comes from).
-- `held` (#684): { [GUID] = row } of the read before; the row of it that still says the same is given back, and then
-- nothing is allocated: the answers of the client go through arguments, not tables (a roster of 73 members cost about
-- 150 KB at every read, changed or not).
local function lastOnlineOf(ok, ...)
	if not ok then return nil end
	for i = 1, select("#", ...) do if IsSecret((select(i, ...))) then return nil end end
	local years, months, days, hours = ...
	if years == nil and months == nil and days == nil and hours == nil then return nil end
	return Compat.LastOnlineHours(years, months, days, hours)
end

-- true plus the row when the client answered (nil: no such row, or no readable name), false when the call did not run.
local function rowOf(index, held, ok, name, rankName, rankIndex, level, _, zone, note, officerNote, online, _, classFile,
	_, _, _, _, _, guid)
	if not ok then return false end
	name = Readable(name)
	if type(name) ~= "string" then return true, nil end
	rankName, rankIndex, level = str(Readable(rankName)), num(Readable(rankIndex)), num(Readable(level))
	zone, note, officerNote = str(Readable(zone)), str(Readable(note)), str(Readable(officerNote))
	classFile, guid, online = str(Readable(classFile)), str(Readable(guid)), Readable(online) and true or false
	local hours
	if not online then
		local fn = Resolve("GetGuildRosterLastOnline")
		if type(fn) == "function" then hours = lastOnlineOf(pcall(fn, index)) end
	end
	local r = held and guid and held[guid]
	if r and r.name == name and r.online == online and r.zone == zone and r.level == level and r.rankIndex == rankIndex
		and r.rankName == rankName and r.note == note and r.officerNote == officerNote and r.classFile == classFile
		and r.lastOnlineHours == hours and r.source == "roster" then
		return true, r
	end
	return true, {
		name = name, rankName = rankName, rankIndex = rankIndex, level = level, classFile = classFile, zone = zone, note = note,
		officerNote = officerNote, online = online, guid = guid, lastOnlineHours = hours, source = "roster",
	}
end

function Guild.RosterRow(index, held)
	local fn = Resolve("GetGuildRosterInfo")
	if type(fn) == "function" then
		local answered, row = rowOf(index, held, pcall(fn, index))
		if answered then return row end
	end
	local ids, clubId = clubMemberIds()
	local memberId = ids and ids[index]
	if memberId == nil then return nil end
	local info = Compat.Club.MemberInfo(clubId, memberId)
	if not info then return nil end
	return {
		name = info.name, rankName = info.guildRank, rankIndex = info.guildRankOrder and (info.guildRankOrder - 1) or nil,
		level = info.level, classID = info.classID, zone = info.zone, note = info.memberNote, officerNote = info.officerNote,
		online = info.online, guid = info.guid, lastOnlineHours = info.lastOnlineHours, source = "club",
	}
end

-- The guild's event log (SPEC-16 §5.1, ONB-01) [verify]: the Forever dump names the global functions without a signature (and has the
-- event GUILD_EVENT_LOG_UPDATE). HasEventLog is false without them.
Guild.MAX_EVENTS = 200
function Guild.HasEventLog()
	return type(Resolve("QueryGuildEventLog")) == "function" and type(Resolve("GetNumGuildEvents")) == "function"
		and type(Resolve("GetGuildEventInfo")) == "function"
end

-- Asks the server for the log. true when the game accepted the call.
function Guild.QueryEventLog()
	if not Guild.HasEventLog() then return false end
	local _, state = first("QueryGuildEventLog")
	return state == AVAILABLE
end

-- The log as the client holds it: { { type = "join" | ..., name = the first of its two names, hours = its age } }.
function Guild.EventLog()
	local out = {}
	if not Guild.HasEventLog() then return out end
	local n = tonumber((first("GetNumGuildEvents"))) or 0
	for i = 1, min(n, Guild.MAX_EVENTS) do
		local v = readable("GetGuildEventInfo", i)   -- type, player1, player2, rank, years, months, days, hours
		if v and str(v[1]) then
			out[#out + 1] = { type = v[1], name = str(v[2]), hours = Compat.LastOnlineHours(v[5], v[6], v[7], v[8]) }
		end
	end
	return out
end

-- Every roster row (at most MAX_ROSTER). The rows are kept for KEEP seconds (2026-12-06): after one roster event of the
-- game the store's index, the roster list, the login summary and the officers' observers each read the whole roster
-- within a few seconds (811 and 618 reads by the observers alone in the owner's 5 h 39 min). They now share one read.
-- Callers must not change the rows. Guild.Forget() drops what is kept; the offline tests set KEEP to 0.
-- A later read asks the game again for every row, but gives back the row tables that still say the same, and the same
-- list when none changed (#684): a reader may compare them (`==`) with the ones it had.
Guild.KEEP = 5
local kept, keptAt = nil, nil
local last, lastByGUID = nil, nil   -- the rows of the last read, however old: only to be used again when unchanged
function Guild.Forget() kept, keptAt, last, lastByGUID = nil, nil, nil, nil end
-- `fresh`: the game is asked now, whatever is kept (Roster:Member, a decision on who is a member or on a rank).
function Guild.Roster(fresh)
	if not Guild.InGuild() then return {} end
	local t = Guild.KEEP > 0 and Compat.Now() or nil
	if t and kept and not fresh and t - keptAt < Guild.KEEP then return kept end
	local total = Guild.RosterCount()
	total = min(tonumber(total) or 0, Guild.MAX_ROSTER)
	local rows, n = nil, 0   -- `rows` is made at the first row that is not the one of the last read
	for i = 1, total do
		local row = Guild.RosterRow(i, lastByGUID)
		if row then
			if not rows and not (last and last[n + 1] == row) then
				rows = {}
				for k = 1, n do rows[k] = last[k] end
			end
			n = n + 1
			if rows then rows[n] = row end
		end
	end
	if not rows and not (last and #last == n) then   -- fewer rows than before, the first ones unchanged
		rows = {}
		for k = 1, n do rows[k] = last[k] end
	end
	if rows then
		last, lastByGUID = rows, {}
		for k = 1, n do
			local guid = rows[k].guid
			if guid then lastByGUID[guid] = rows[k] end
		end
	end
	if t then kept, keptAt = last, t end
	return last
end

local function shortName(name)
	return ((Compat.SplitName(name)):lower())
end

-- The rank index (0 = Guild Master) of the roster member called `name` ("Name" or "Name-Realm", compared without the
-- realm and the case), or nil while the roster is not loaded or has no such member. The trust rules of SPEC-02 §6
-- read ranks from here, never from a message.
function Guild.MemberRankIndex(name)
	if type(name) ~= "string" or IsSecret(name) or name == "" or not Guild.InGuild() then return nil end
	local want = shortName(name)
	local total = Guild.RosterCount()   -- (two results: tonumber would read the second as a base)
	total = min(tonumber(total) or 0, Guild.MAX_ROSTER)
	for i = 1, total do
		local row = Guild.RosterRow(i)
		if row and type(row.name) == "string" and shortName(row.name) == want then return row.rankIndex end
	end
	return nil
end

-- true when members of rank `rankIndex` read officer chat: the rank of the Guild Master, or a rank whose permissions
-- (C_GuildInfo.GuildControlGetRankFlags, 1-based rank order) have "officer chat listen", the third flag [verify in
-- game]. nil when the client does not say.
Guild.OFFICER_LISTEN_FLAG = 3
function Guild.RankIsOfficer(rankIndex)
	if type(rankIndex) ~= "number" then return nil end
	if rankIndex == 0 then return true end
	local flags, state = first("C_GuildInfo.GuildControlGetRankFlags", rankIndex + 1)
	if state ~= AVAILABLE or type(flags) ~= "table" then return nil end
	return Readable(flags[Guild.OFFICER_LISTEN_FLAG]) == true
end

-- true when the client has told the permissions of rank `rankIndex`: at least one is on. A table with everything off is
-- what a client gives that has not received them yet [verify in game], or a rank that may not even read the guild chat:
-- for a decision that cannot be undone both are "not known" (M26.4).
function Guild.RankTold(rankIndex)
	if type(rankIndex) ~= "number" then return false end
	local flags, state = first("C_GuildInfo.GuildControlGetRankFlags", rankIndex + 1)
	if state ~= AVAILABLE or type(flags) ~= "table" then return false end
	for _, on in pairs(flags) do if Readable(on) == true then return true end end
	return false
end

-- true when the roster member called `name` is an officer according to this client's roster (SPEC-02 §6, NET-11).
function Guild.MemberIsOfficer(name)
	return Guild.RankIsOfficer(Guild.MemberRankIndex(name)) == true
end

---------------------------------------------------------------------------------------------------------------------
-- Club (the guild seen through C_Club): profession and Discord fields of ClubMemberInfo are [verify] S2
---------------------------------------------------------------------------------------------------------------------
local Club = {}
Compat.Club = Club

-- The member as a plain table: the readable fields of ClubMemberInfo, plus `online` and `lastOnlineHours`.
-- nil when the API is missing, fails or gives nothing.
function Club.MemberInfo(clubId, memberId)
	if clubId == nil or memberId == nil then return nil end
	local info = first("C_Club.GetMemberInfo", clubId, memberId)
	info = readableCopy(info)
	if not info then return nil end
	local offline = info.lastOnlineYear ~= nil or info.lastOnlineMonth ~= nil or info.lastOnlineDay ~= nil or info.lastOnlineHour ~= nil
	info.online = not offline
	info.lastOnlineHours = offline and Compat.LastOnlineHours(info.lastOnlineYear, info.lastOnlineMonth, info.lastOnlineDay, info.lastOnlineHour) or nil
	return info
end

-- Every member of the guild club as plain tables; nil when the club API is missing. `yield` (a job of the executor):
-- called between two members; each is read by its own id, so a pause between them mixes nothing up.
function Club.GuildMembers(yield)
	local ids, clubId = clubMemberIds()
	if not ids then return nil end
	local out = {}
	for i = 1, min(#ids, Guild.MAX_ROSTER) do
		local info = Club.MemberInfo(clubId, ids[i])
		if info then out[#out + 1] = info end
		if yield then yield() end
	end
	return out
end

-- The professions of a member info: { { id, name, rank }, ... } (0 to 2 entries) from the profession1/2 fields.
function Club.Professions(info)
	local out = {}
	if type(info) ~= "table" then return out end
	for i = 1, 2 do
		local name, rank, id = str(info["profession" .. i .. "Name"]), num(info["profession" .. i .. "Rank"]), num(info["profession" .. i .. "ID"])
		if name or id then out[#out + 1] = { id = id, name = name, rank = rank } end
	end
	return out
end

-- The Discord handle in a member info, or nil. The shape of DiscordChatInfo is not in the dump [verify S2]: a string
-- is taken as it is, a table gives its first plain string field among the likely names.
Club.DISCORD_FIELDS = { "username", "userName", "name", "handle", "discordName", "displayName" }
function Club.Discord(info)
	local d = type(info) == "table" and info.discordInfo or nil
	if type(d) == "string" then return str(d) end
	if type(d) ~= "table" then return nil end
	for _, field in ipairs(Club.DISCORD_FIELDS) do
		if str(d[field]) then return d[field] end
	end
	return nil
end

-- Sends the client's own BattleTag friend request to a club member (SPEC-05 §4) [verify S8]. Returns the call state.
function Club.SendBattleTagFriendRequest(clubId, memberId)
	local _, state = first("C_Club.SendBattleTagFriendRequest", clubId, memberId)
	return state
end

---------------------------------------------------------------------------------------------------------------------
-- Friends (SPEC-05 §4): true, false, or nil when the client does not say (missing, failing or secret). The game gives
-- no date of a friendship.
---------------------------------------------------------------------------------------------------------------------
local Friends = {}
Compat.Friends = Friends

-- Is the account of this character a Battle.net friend (BattleTag or Real ID)? [verify: offline characters]
function Friends.BattleNet(guid)
	if type(guid) ~= "string" then return nil end
	local info = first("C_BattleNet.GetAccountInfoByGUID", guid)
	if type(info) ~= "table" or IsSecret(info) then return nil end
	local friend, tag = Readable(info.isFriend), Readable(info.isBattleTagFriend)
	if friend == true or tag == true then return true end
	if friend == false and tag == false then return false end
	return nil
end

-- Is this character on the player's friend list?
function Friends.Character(guid)
	if type(guid) ~= "string" then return nil end
	local v = first("C_FriendList.IsFriend", guid)
	if type(v) == "boolean" then return v end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Player
---------------------------------------------------------------------------------------------------------------------
local Player = {}
Compat.Player = Player

-- "Horde" or "Alliance" (English name), nil when unknown.
function Player.Faction()
	local v = first("UnitFactionGroup", "player")
	if v == "Horde" or v == "Alliance" then return v end
	return nil
end

-- The character name without the realm, nil when unknown.
function Player.Name()
	return str((first("UnitName", "player")))
end

-- Normalized realm name (no spaces), falling back to GetRealmName without spaces; nil when the client has none. On WoW
-- Forever there is none, and the second result of UnitFullName is the character's SURNAME ("Finland", "Wintermane" for
-- "Finland Wintermane"), never a realm: it was taken for one on 2026-11-27 and split one account's characters and the
-- guild's key by surname.
local realmSeen, inWorld = false, false   -- the client gave a realm in this session; the player entered the world
function Player.Realm()
	local v = first("GetNormalizedRealmName")
	if not str(v) then
		v = first("GetRealmName")
		if type(v) == "string" then v = v:gsub("[%s%-']", "") end
	end
	v = str(v)
	realmSeen = realmSeen or v ~= nil
	return v
end

-- true on a client that surely has no realms. Before the player is in the world a realm may still come, and a client that gave one and
-- does not give it for a moment has realms.
function Player.NoRealms() return Player.Realm() == nil and not realmSeen and inWorld end

-- The surname of a Forever character (the second result of UnitFullName when the client has no realm), else nil.
function Player.Surname()
	if Player.Realm() then return nil end
	local full = all("UnitFullName", "player")
	return full and str(full[2]) or nil
end

-- The name as the roster shows it: "Name Surname" on Forever, else the plain name.
function Player.FullName()
	local name, surname = Player.Name(), Player.Surname()
	if name and surname then return name .. " " .. surname end
	return name
end

-- The realm for keys (the guild key, the own list of characters): Player.Realm, else Player.NO_REALM, so that a client
-- that gives no realm name at all still keeps the guild's data apart from other guilds by the guild's name.
Player.NO_REALM = "Forever"
function Player.RealmKey() return Player.Realm() or Player.NO_REALM end

-- The realm as the game shows it (with spaces), nil when unknown.
function Player.RealmDisplay()
	return str((first("GetRealmName")))
end

function Player.GUID()
	return str((first("UnitGUID", "player")))
end

function Player.Level()
	return num((first("UnitLevel", "player")))
end

-- The highest level of the game (GetMaxPlayerLevel [verify on Forever]); 60 when the client does not say.
function Player.MaxLevel()
	local v = num((first("GetMaxPlayerLevel")))
	if v and v >= 1 and v <= 1000 and v == math.floor(v) then return v end
	return 60
end

-- How many levels under the character's own a creature still gives experience (UnitQuestTrivialLevelRange, Unit in the
-- dump: the game's own "green range", past which a creature is grey [verify on Forever]); nil when the client does not
-- say. Issue #549.
function Player.TrivialRange()
	local v = num((first("UnitQuestTrivialLevelRange", "player")))
	if v and v >= 1 and v <= 1000 and v == math.floor(v) then return v end
	return nil
end

function Player.ClassID()
	local values = all("UnitClass", "player")
	return values and num(values[3]) or nil
end

function Player.ClassFile()
	local values = all("UnitClass", "player")
	return values and str(values[2]) or nil
end

-- The race of the character: its English file name ("Orc", "NightElf") and the race id, nil when unknown (UnitRace,
-- Player-Character in the dump). The Personal registry keeps it (SPEC-23 §3).
function Player.Race()
	local values = all("UnitRace", "player")
	if not values then return nil end
	return str(values[2]), num(values[3])
end

-- The character's money in copper (GetMoney, Unit in the dump), nil when the client does not say. Read for the Personal
-- section (SPEC-23 §4) and the line of an auction bid (SPEC-17 §9.5): never sent.
function Player.Money()
	local v = num((first("GetMoney")))
	if v and v >= 0 then return math.floor(v) end
	return nil
end

-- The average item level of what the character WEARS (the second value of GetAverageItemLevel, in the dump), rounded
-- down; nil when the client does not say or gives a value outside 1-1000 (0 at login, before the equipment links are
-- ready). The one Personal datum that is shared (SPEC-23 §6.1).
Player.ITEM_LEVEL_MAX = 1000
function Player.ItemLevel()
	local values = all("GetAverageItemLevel")
	local v = values and num(values[2])
	if not v or v < 1 or v > Player.ITEM_LEVEL_MAX then return nil end
	return math.floor(v)
end

-- The rested state: rested experience (GetXPExhaustion, nil = none), the experience the level needs (UnitXPMax) and
-- whether the character rests now (IsResting: an inn or a city). { xp, max, resting }; max is nil when unknown.
function Player.Rest()
	local xp = num((first("GetXPExhaustion"))) or 0
	local max = num((first("UnitXPMax", "player")))
	local resting = first("IsResting")
	return { xp = xp >= 0 and math.floor(xp) or 0, max = max and max > 0 and math.floor(max) or nil, resting = resting == true or resting == 1 }
end

-- The roles the player saved in the game's Group Finder, as a set of "t", "h", "d" (C_LFGListRoles.GetSavedRoles, in
-- the Forever dump; the fields of its LFGRoles answer are not documented there: tank, healer, dps [verify]). nil when
-- the client does not say or nothing is saved. SPEC-13 §6.10.
function Player.SavedRoles()
	local v = readableCopy((first("C_LFGListRoles.GetSavedRoles")))
	if not v then return nil end
	local out = {}
	if v.tank == true then out.t = true end
	if v.healer == true then out.h = true end
	if v.dps == true or v.damage == true then out.d = true end
	return next(out) and out or nil
end

local ASSIGNED = { TANK = "t", HEALER = "h", DAMAGER = "d" }
-- The role the player has in the game's group (UnitGroupRolesAssigned): "t", "h", "d" or nil.
function Player.GroupRole()
	local v = first("UnitGroupRolesAssigned", "player")
	return ASSIGNED[str(v) or ""]
end

-- What the player plays with now: "pad" (IsUsingGamepad) or "mouse" (IsUsingMouse), nil when the client says neither
-- (both in the dump, neither tried on Forever [verify]). The Roster's Addon column shows it (SPEC-05 §1.1).
function Player.Input()
	local pad = first("IsUsingGamepad")
	if pad == true or pad == 1 then return "pad" end
	local mouse = first("IsUsingMouse")
	if mouse == true or mouse == 1 then return "mouse" end
	return nil
end

-- The player's own BattleTag ("Name#1234") [verify S8]: BNet_GetBattleTagSelf, else the second result of BNGetInfo.
function Player.BattleTag()
	local tag = first("BNet_GetBattleTagSelf")
	if str(tag) and tag:find("#", 1, true) then return tag end
	local values = all("BNGetInfo")
	if values and str(values[2]) and values[2]:find("#", 1, true) then return values[2] end
	return nil
end

-- What the client knows of a player by GUID (GetPlayerInfoByGUID): { name, realm, classFile, level }, or nil when it does
-- not answer (an unknown GUID, a character the client has never seen, a missing API) [verify: ACC-04 relies on it].
function Player.InfoByGUID(guid)
	if type(guid) ~= "string" then return nil end
	local values = readable("GetPlayerInfoByGUID", guid)
	if not values or not str(values[6]) then return nil end
	return { name = values[6], realm = str(values[7]), classFile = str(values[2]), level = num(values[8]) }
end

-- Playable classes the client knows: { { id, name, file }, ... } sorted by id, or nil when the API gives nothing.
-- Class ids are not contiguous (Druid is 11 with no 10, #394), so the loop scans a fixed id range and keeps every id
-- that answers; GetNumClasses only widens the range, it never ends it early.
Compat.CLASS_ID_SCAN = 20
function Compat.Classes()
	local count = first("GetNumClasses")
	local limit = Compat.CLASS_ID_SCAN
	if type(count) == "number" and count > limit and count <= 40 then limit = count end
	local list, seen = {}, {}
	for id = 1, limit do
		local info = readableCopy((first("C_CreatureInfo.GetClassInfo", id)))
		local classID = info and num(info.classID)
		if classID and not seen[classID] then
			seen[classID] = true
			list[#list + 1] = { id = classID, name = str(info.className), file = str(info.classFile) }
		end
	end
	if #list == 0 then return nil end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- Group and raid (SPEC-07 §3.1): GUIDs may be secret in an instance [verify S7]
---------------------------------------------------------------------------------------------------------------------
local Group = {}
Compat.Group = Group

function Group.InRaid()
	return (first("IsInRaid")) and true or false
end

function Group.InGroup()
	return (first("IsInGroup")) and true or false
end

-- Members of the group including the player (0 when alone or unknown).
function Group.Size()
	return num((first("GetNumGroupMembers"))) or 0
end

-- The unit tokens of the other members: raid1..raidN (without the player) or party1..party4.
function Group.Units()
	local units, n = {}, Group.Size()
	if n <= 1 then return units end
	if Group.InRaid() then
		local me = Player.GUID()
		for i = 1, min(n, 40) do
			local unit = "raid" .. i
			local guid = str((first("UnitGUID", unit)))
			if guid == nil or guid ~= me then units[#units + 1] = unit end
		end
	else
		for i = 1, min(n - 1, 4) do units[#units + 1] = "party" .. i end
	end
	return units
end

-- What the addon may know of one unit: { unit, guid, name, inGuild } with nil for anything secret or missing.
function Group.Member(unit)
	local guid = str((first("UnitGUID", unit)))
	local values = readable("UnitName", unit)
	local name = values and str(values[1]) or nil
	if name and values and str(values[2]) then name = name .. "-" .. values[2] end
	local isIn, state = first("UnitIsInMyGuild", unit)
	local inGuild = nil
	if state == AVAILABLE then inGuild = isIn and true or false end
	return { unit = unit, guid = guid, name = name, inGuild = inGuild }
end

-- The other members of the group: a list of Group.Member tables (secret ones kept with nil fields, so a count is
-- honest about what could not be read).
function Group.Members()
	local out = {}
	for _, unit in ipairs(Group.Units()) do out[#out + 1] = Group.Member(unit) end
	return out
end

-- GetRaidRosterInfo(i) as a table: { name, rank, subgroup, level, classFile, zone, online, isDead }; nil when missing.
function Group.RaidRosterRow(i)
	local values = readable("GetRaidRosterInfo", i)
	if not values or not str(values[1]) then return nil end
	return { name = values[1], rank = num(values[2]), subgroup = num(values[3]), level = num(values[4]), classFile = str(values[6]),
		zone = str(values[7]), online = values[8] and true or false, isDead = values[9] and true or false }
end

-- Invites a player to the party (SOC-20, a click of the player): C_PartyInfo.InviteUnit (in the Forever dump), else the
-- legacy InviteUnit global [verify]. false for a name that is not a plain character name (Compat.PlainName: a full
-- name with a space is one, SPEC-11 §6.6 [verify in game]) or when neither exists; the second result is the state of the
-- call (RESTRICTED: the client refused it, Compat.Protected, issue #455: a refused invite is never one that went out).
function Group.Invite(name)
	if not Compat.PlainName(name) then return false, "name" end
	local state = Compat.Protected("C_PartyInfo.InviteUnit", name)
	if state == MISSING or state == ERROR then state = Compat.Protected("InviteUnit", name) end
	return state == AVAILABLE, state
end

-- true when this client has the calls: "invite" (an invitation: C_PartyInfo.InviteUnit or InviteUnit) or "arrange" (SetRaidSubgroup and
-- SwapRaidSubgroup). Feature detection only (M32.12a): whether the game lets an addon call them is [verify in game]; the buttons say it when
-- the client refuses (Compat.Protected).
function Group.Has(kind)
	local function there(path) return type(Resolve(path)) == "function" end
	if kind == "invite" then return there("C_PartyInfo.InviteUnit") or there("InviteUnit") end
	if kind == "arrange" then return there("SetRaidSubgroup") and there("SwapRaidSubgroup") end
	return false
end

-- Converts the player's party to a raid (a click of the player; M32.12a): C_PartyInfo.ConvertToRaid (in the Forever dump; "usually converts
-- at once", in a party sync the game asks), else the legacy ConvertToRaid [verify]. true when the call went; the second result is its state
-- (RESTRICTED: the client refused it).
function Group.ConvertToRaid()
	local state = Compat.Protected("C_PartyInfo.ConvertToRaid")
	if state == MISSING or state == ERROR then state = Compat.Protected("ConvertToRaid") end
	return state == AVAILABLE, state
end

-- Moves the raid member at `index` of GetRaidRosterInfo to `subgroup` (1 to 8; a click of the officer, M32.12a). The game says no when the
-- group is full or when the player is neither the leader nor an assistant. SetRaidSubgroup is a global of the dump without a signature.
function Group.SetSubgroup(index, subgroup)
	local state = Compat.Protected("SetRaidSubgroup", index, subgroup)
	return state == AVAILABLE, state
end

-- Swaps the places of two raid members, by their indexes of GetRaidRosterInfo (SwapRaidSubgroup, same terms as SetSubgroup).
function Group.SwapSubgroup(a, b)
	local state = Compat.Protected("SwapRaidSubgroup", a, b)
	return state == AVAILABLE, state
end

-- The raid as the game lists it now: { rows = { { index, name, rank, subgroup, online }, ... }, hidden = rows whose name the client hides,
-- rank = the player's own (2 leader, 1 assistant, 0), me = the player's index }. nil when not in a raid. One read of every row.
function Group.RaidRoster()
	if not Group.InRaid() then return nil end
	local out, me = { rows = {}, hidden = 0, rank = 0 }, Player.Name()
	local own = Player.NoRealms() and Player.FullName() or me   -- another player of the raid may have the same first name
	for i = 1, min(Group.Size(), 40) do
		local row = Group.RaidRosterRow(i)
		if row then
			row.index = i
			out.rows[#out.rows + 1] = row
			if row.name == me or Compat.ShortName(row.name) == own then out.rank, out.me = row.rank or 0, i end
		else
			out.hidden = out.hidden + 1
		end
	end
	return out
end

-- true when the player may move people between the groups of a raid: the leader or an assistant (the rank in GetRaidRosterInfo; else
-- UnitIsGroupLeader / UnitIsGroupAssistant, both in the dump).
function Group.CanArrange()
	if not Group.InRaid() then return false end
	local leader, state = first("UnitIsGroupLeader", "player")
	if state == AVAILABLE and leader then return true end
	local assistant
	assistant, state = first("UnitIsGroupAssistant", "player")
	return state == AVAILABLE and assistant and true or false
end

-- true when the player may invite: alone, or the leader of the party or raid (UnitIsGroupLeader, else
-- C_PartyInfo.CanInvite [verify on Forever]). SPEC-13 GRP-07.
function Group.CanInvite()
	if Group.Size() <= 1 then return true end
	local leader, state = first("UnitIsGroupLeader", "player")
	if state == AVAILABLE then return leader and true or false end
	local can
	can, state = first("C_PartyInfo.CanInvite")
	return state == AVAILABLE and can and true or false
end

-- true when the player leads: alone, or UnitIsGroupLeader("player") (in the Forever dump); Group.CanInvite when the
-- client cannot say. SPEC-22 §3.8, §5.
function Group.Leads()
	if Group.Size() <= 1 then return true end
	local leader, state = first("UnitIsGroupLeader", "player")
	if state == AVAILABLE then return leader and true or false end
	return Group.CanInvite()
end

local GAME_ROLE = { TANK = "t", HEALER = "h", DAMAGER = "d" }

-- The other members of the game's group with what the finder of M18 needs (SPEC-22 §2.2, §3.3): a list of Group.Member
-- tables with `role` ("t", "h", "d", or nil for NONE or unknown: UnitGroupRolesAssigned, in the dump), `classFile`
-- (UnitClass) and `leader` (UnitIsGroupLeader). Whether a group made by hand on Forever has roles assigned [verify, R42].
function Group.Roles()
	local out = {}
	for _, unit in ipairs(Group.Units()) do
		local m = Group.Member(unit)
		m.role = GAME_ROLE[str((first("UnitGroupRolesAssigned", unit))) or ""]
		local class = readable("UnitClass", unit)
		m.classFile = class and str(class[2]) or nil
		m.leader = (first("UnitIsGroupLeader", unit)) == true
		out[#out + 1] = m
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The game's Group Finder (SPEC-13 §7, M9.8): C_LFGList, in the Forever dump; the writes are treated as protected
---------------------------------------------------------------------------------------------------------------------
-- Every write here must run inside the OnClick of a button the player pressed (LFG-02): Compat never calls them by
-- itself. CreateListing always carries isPrivateGroup = true and no text (LFG-01); UpdateListing is never called.
local LFG = {}
Compat.LFG = LFG

-- true when the client has the calls Accord needs (feature detection: C_LFGList may be missing at runtime).
function LFG.Has()
	for _, path in ipairs({ "C_LFGList.CreateListing", "C_LFGList.RemoveListing", "C_LFGList.GetActiveEntryInfo",
		"C_LFGList.HasActiveEntryInfo", "C_LFGList.GetActivityInfoTable" }) do
		if type(Resolve(path)) ~= "function" then return false end
	end
	return true
end

-- true when the client says its premade groups finder is on (IsPremadeGroupFinderEnabled is true).
function LFG.Enabled()
	return LFG.Has() and first("C_LFGList.IsPremadeGroupFinderEnabled") == true
end

-- The game's activity for an instance: the first activity of the client's categories whose mapID is `mapID`, or nil.
local activityCache = {}
function LFG.ActivityFor(mapID)
	if type(mapID) ~= "number" or not LFG.Has() then return nil end
	if activityCache[mapID] ~= nil then return activityCache[mapID] or nil end
	local found = false
	local categories = first("C_LFGList.GetAvailableCategories")
	for _, category in ipairs(type(categories) == "table" and categories or {}) do
		local activities = first("C_LFGList.GetAvailableActivities", category)
		for _, activityID in ipairs(type(activities) == "table" and activities or {}) do
			local a = readableCopy((first("C_LFGList.GetActivityInfoTable", activityID)))
			if a and a.mapID == mapID and type(activityID) == "number" then found = activityID break end
		end
		if found then break end
	end
	activityCache[mapID] = found
	return found or nil
end
function LFG.ForgetActivities() activityCache = {} end

-- Lists the player's group in the game's finder, always private, without any text. Returns state, success.
function LFG.CreatePrivate(activityID)
	if type(activityID) ~= "number" then return MISSING, false end
	local state, ok = Compat.Protected("C_LFGList.CreateListing", { activityIDs = { activityID }, isPrivateGroup = true,
		isAutoAccept = false, isCrossFactionListing = false, newPlayerFriendly = false })
	return state, state == AVAILABLE and ok ~= false
end

-- Removes the player's listing from the game's finder. Returns the state of the call.
function LFG.Remove()
	return (Compat.Protected("C_LFGList.RemoveListing"))
end

-- true when the player has a listing in the game's finder.
function LFG.HasEntry()
	return first("C_LFGList.HasActiveEntryInfo") == true
end

-- Whether the player's listing is private: true, false, or nil (no listing, or no readable privateGroup field).
function LFG.EntryPrivate()
	if not LFG.HasEntry() then return nil end
	local info = first("C_LFGList.GetActiveEntryInfo")
	if type(info) ~= "table" or IsSecret(info) then return nil end
	local private = Readable(info.privateGroup)
	if type(private) ~= "boolean" then return nil end
	return private
end

-- The creature a unit token shows (M15.2, the rare sightings): { id, name, class, dead }, or nil for no unit, a player
-- or a pet, or a name or classification the client hides [verify R30]. `id` is the creature's id from its GUID, nil when
-- the client hides the GUID. Nothing about where it is.
function Compat.Creature(unit)
	if type(unit) ~= "string" or not first("UnitExists", unit) then return nil end
	local class = str((first("UnitClassification", unit)))
	local name = str((first("UnitName", unit)))
	if not (class and name) then return nil end
	local id
	local guid = str((first("UnitGUID", unit)))
	if guid then
		if not (guid:find("^Creature%-") or guid:find("^Vehicle%-")) then return nil end
		id = tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$"))
	end
	return { id = id, name = name, class = class, dead = first("UnitIsDead", unit) == true }
end

-- The name of the zone the player is in (GetRealZoneText), or nil. Never the subzone, a map or coordinates (SPEC-19
-- COM-02).
function Compat.ZoneName()
	return str((first("GetRealZoneText")))
end

-- The battlegrounds the client lists (#524, SPEC-22 §7.6): { { name, size (maxPlayers), mapID?, kind = gameType } ... } in the
-- client's own order, or {} when it lists none (GetNumBattlegroundTypes and C_PvP.GetBattlegroundInfo(index), both in the
-- Forever dump [verify on Forever: which ones it lists, and whether arenas are among them]). Names are the client's, in the
-- player's language; a list is never kept.
Compat.PvP = {}
function Compat.PvP.Battlegrounds()
	local n = first("GetNumBattlegroundTypes")
	local out = {}
	if type(n) ~= "number" then return out end
	for i = 1, math.min(n, 40) do
		local info = readableCopy((first("C_PvP.GetBattlegroundInfo", i)))
		if info and str(info.name) then
			out[#out + 1] = { name = info.name, size = num(info.maxPlayers), mapID = num(info.mapID), kind = str(info.gameType),
				random = info.isRandom == true }
		end
	end
	return out
end

-- The state of the battlefield queue at `index` (GetBattlefieldStatus: "queued", "confirm" = the match is ready, "active",
-- "none", "error") and the name of the battleground, or nil.
function Compat.PvP.QueueStatus(index)
	local values = all("GetBattlefieldStatus", index)
	if type(values) ~= "table" then return nil end
	return str(values[1]), str(values[2])
end

-- The winner of the battleground the player is in, or nil while it runs or the client does not say (GetBattlefieldWinner
-- [verify on Forever]).
function Compat.BattlefieldWinner()
	return num((first("GetBattlefieldWinner")))
end

-- The character's lifetime honorable kills (GetPVPLifetimeStats, in the Forever dump; the first value [verify on Forever]),
-- or nil. GuildActivity counts its growth outside a battleground as the kills of the open world (#400).
function Compat.PvPLifetimeKills()
	return num((first("GetPVPLifetimeStats")))
end

-- The client's own sentences of a reputation that went up (global strings [verify on Forever]).
Compat.REPUTATION_GAINS = { "FACTION_STANDING_INCREASED", "FACTION_STANDING_INCREASED_BONUS",
	"FACTION_STANDING_INCREASED_ACH_BONUS", "FACTION_STANDING_INCREASED_DOUBLE_BONUS", "FACTION_STANDING_INCREASED_GENERIC" }

-- true when a line of the reputation chat says a reputation went up, as the client words it in its language.
function Compat.ReputationGain(text)
	text = Readable(text)
	if type(text) ~= "string" then return false end
	for _, key in ipairs(Compat.REPUTATION_GAINS) do
		local format = _G[key]
		if type(format) == "string" and format ~= "" then
			local pattern = format:gsub("%%%d?%$?[%.%d%+%-]*[sdf]", "\1")
			pattern = pattern:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", ".-")
			if text:find("^" .. pattern) then return true end
		end
	end
	return false
end

function Compat.InInstance()
	local values = all("IsInInstance")
	if not values then return false, nil end
	return values[1] and true or false, str(values[2])
end

-- UnitOnTaxi and UnitInVehicle (system Unit): on a flight path, in a vehicle; false when the function is missing. The
-- client has none for boats and zeppelins (SPEC-28 §5).
function Compat.OnTaxi()
	return (first("UnitOnTaxi", "player")) and true or false
end

function Compat.InVehicle()
	return (first("UnitInVehicle", "player")) and true or false
end

-- GetInstanceInfo (system Instance): { name, kind, difficulty } of the instance the player is in, nil outside (M19.13).
function Compat.InstanceInfo()
	local v = all("GetInstanceInfo")
	if not v or not str(v[1]) then return nil end
	return { name = v[1], kind = str(v[2]), difficulty = str(v[4]) }
end

---------------------------------------------------------------------------------------------------------------------
-- Trade skills (SPEC-06): the guild recipe directory [verify S3] and the own recipes [verify S4]
---------------------------------------------------------------------------------------------------------------------
local TradeSkill = {}
Compat.TradeSkill = TradeSkill

-- true / false when the client says whether the guild recipe directory works, nil when it cannot tell.
function TradeSkill.GuildRecipesEnabled()
	local v, state = first("C_TradeSkillUI.IsGuildTradeSkillsEnabled")
	if state ~= AVAILABLE then return nil end
	return v and true or false
end

-- Asks the server for the recipes of a guild member in one profession (GUILD_RECIPE_KNOWN_BY_MEMBERS answers later).
function TradeSkill.QueryGuildMemberRecipes(guid, skillLineID)
	if type(guid) ~= "string" or type(skillLineID) ~= "number" then return MISSING end
	local _, state = first("C_GuildInfo.QueryGuildMemberRecipes", guid, skillLineID)
	return state
end

-- What GetGuildMemberRecipes answers, every value as the client gives it (the first is the skill line; then a list of
-- spell ids, or a count and a bitfield string: Data/Recipes reads whichever shape it is), or nil. The member and the
-- skill line are passed along in case the client wants them; the shape is [verify S3] and not documented in the dump.
function TradeSkill.GuildMemberRecipes(guid, skillLineID)
	local values, count = all("GetGuildMemberRecipes", guid, skillLineID)
	if not values then return nil end
	-- A list with a secret entry is not a list the addon can read: the whole answer is unknown (never half of it).
	for i = 1, count do
		local v = values[i]
		if type(v) == "table" then
			for key, item in pairs(v) do
				if IsSecret(key) or IsSecret(item) then return nil end
			end
		end
	end
	return unpack(values, 1, count)
end

-- Number of guild trade skill entries (GetNumGuildTradeSkill), 0 when unknown.
function TradeSkill.NumGuildTradeSkill()
	return num((first("GetNumGuildTradeSkill"))) or 0
end

-- The player's own professions: { { index, name, skillLine, rank, maxRank }, ... } from GetProfessions and
-- GetProfessionInfo; an empty list when the client gives nothing.
-- The primary professions' skill line ids (the skill lines also hold weapons, languages, armour...).
TradeSkill.PRIMARY_LINES = { [164] = true, [165] = true, [171] = true, [182] = true, [186] = true, [197] = true,
	[202] = true, [333] = true, [393] = true, [755] = true, [773] = true }

-- The own primary professions with their SKILL LEVEL, as the game's Skills panel shows it ("Skinning 150/225"): read from
-- the skill lines (C_SkillInfo, in the Forever dump), which is how a Classic client knows them (owner, 2026-11-26: the
-- level, never a count). Falls back to GetProfessions / GetProfessionInfo when the skill lines give nothing.
function TradeSkill.OwnProfessions()
	local out = {}
	local count = first("C_SkillInfo.GetNumSkillLines")
	if type(count) == "number" and count > 0 then
		for i = 1, math.min(count, 200) do
			local line = readableCopy((first("C_SkillInfo.GetSkillLineInfo", i)))
			if line and not line.isHeader and TradeSkill.PRIMARY_LINES[num(line.skillID) or -1] and str(line.name) then
				out[#out + 1] = { name = line.name, rank = num(line.rank), maxRank = num(line.maxRank), skillLine = line.skillID,
					source = "skills" }
				if #out == 2 then break end
			end
		end
		if #out > 0 then return out end
	end
	local indexes = all("GetProfessions")
	if not indexes then return out end
	for i = 1, 2 do
		local index = indexes[i]
		if type(index) == "number" then
			local info = all("GetProfessionInfo", index)
			if info and str(info[1]) then
				out[#out + 1] = { index = index, name = info[1], rank = num(info[3]), maxRank = num(info[4]), skillLine = num(info[7]) }
			end
		end
	end
	return out
end

-- true when the game has given the character's skill lines (C_SkillInfo lists headers, weapons and languages for every
-- character): an empty OwnProfessions is then really "no primary profession", not "not loaded yet" (review DAT-05).
function TradeSkill.SkillLinesLoaded()
	local count = first("C_SkillInfo.GetNumSkillLines")
	return type(count) == "number" and count > 0
end

-- The secondary professions' skill lines: first aid, cooking, fishing.
TradeSkill.SECONDARY_LINES = { [129] = true, [185] = true, [356] = true }

-- Every own profession with its skill level, primary and secondary, in the order of the game's Skills panel (SPEC-23 §4):
-- { { skillLine, name, rank, maxRank, primary = bool }, ... }, at most five. From C_SkillInfo, else GetProfessions.
function TradeSkill.OwnSkills()
	local out = {}
	local count = first("C_SkillInfo.GetNumSkillLines")
	if type(count) == "number" and count > 0 then
		for i = 1, math.min(count, 200) do
			local line = readableCopy((first("C_SkillInfo.GetSkillLineInfo", i)))
			local id = line and not line.isHeader and num(line.skillID) or nil
			if id and (TradeSkill.PRIMARY_LINES[id] or TradeSkill.SECONDARY_LINES[id]) and str(line.name) then
				out[#out + 1] = { skillLine = id, name = line.name, rank = num(line.rank), maxRank = num(line.maxRank),
					primary = TradeSkill.PRIMARY_LINES[id] == true }
				if #out == 5 then break end
			end
		end
		if #out > 0 then return out end
	end
	local indexes = all("GetProfessions")
	if not indexes then return out end
	for i = 1, 6 do
		local index = indexes[i]
		if type(index) == "number" then
			local info = all("GetProfessionInfo", index)
			local id = info and num(info[7])
			if id and str(info[1]) then
				out[#out + 1] = { skillLine = id, name = info[1], rank = num(info[3]), maxRank = num(info[4]),
					primary = TradeSkill.PRIMARY_LINES[id] == true }
			end
		end
	end
	return out
end

-- The recipe ids of the open profession window [verify S4: whether the window must be open]: GetAllRecipeIDs, else
-- GetFilteredRecipeIDs (no signature in the dump). A list of numbers, or nil; the second result is "all" or "filtered"
-- (the filtered list follows the window's search and filters, so it may be partial).
function TradeSkill.RecipeIDs()
	for _, def in ipairs({ { "C_TradeSkillUI.GetAllRecipeIDs", "all" }, { "C_TradeSkillUI.GetFilteredRecipeIDs", "filtered" } }) do
		local ids = first(def[1])
		if type(ids) == "table" then
			local out = {}
			for _, id in ipairs(ids) do if num(id) then out[#out + 1] = id end end
			return out, def[2]
		end
	end
	return nil
end

-- The seconds left on a recipe's cooldown (C_TradeSkillUI.GetRecipeCooldown, in the dump without a signature:
-- cooldown, isDayCooldown, charges, maxCharges [verify]); 0 when it has none or it is ready, nil when the call is missing.
-- Only with the profession window open (M19.4, SPEC-23 §4).
function TradeSkill.RecipeCooldown(spellID)
	if not num(spellID) then return nil end
	local v = readable("C_TradeSkillUI.GetRecipeCooldown", spellID)
	if not v then return nil end
	local left = num(v[1])
	return left and left > 0 and left or 0
end

-- Readable copy of GetRecipeInfo(spellID) or nil (fields: learned, name, ...).
function TradeSkill.RecipeInfo(spellID)
	return readableCopy((first("C_TradeSkillUI.GetRecipeInfo", spellID)))
end

-- Readable copy of GetBaseProfessionInfo() (the profession of the open window) or nil.
function TradeSkill.BaseProfessionInfo()
	return readableCopy((first("C_TradeSkillUI.GetBaseProfessionInfo")))
end

-- A readable copy of the CraftingRecipeSchematic C_TradeSkillUI.GetRecipeSchematic gives, or nil. The dump has the
-- function but not the structure's fields [verify].
function TradeSkill.Schematic(spellID)
	return deepCopy((first("C_TradeSkillUI.GetRecipeSchematic", spellID, false)), 0)
end

-- Opens the game's window of the own profession `skillLine` (C_TradeSkillUI.OpenTradeSkill, in the dump; [verify] that
-- WoW Forever opens it this way), out of combat only. Returns true when the client took the call.
function TradeSkill.Open(skillLine)
	if not num(skillLine) or (first("InCombatLockdown")) then return false end
	local v, state = first("C_TradeSkillUI.OpenTradeSkill", skillLine)
	return state == AVAILABLE and v ~= false
end

-- true when the open window shows somebody else's recipes: a profession link from the chat (IsTradeSkillLinked), the
-- guild's view of a member (IsTradeSkillGuild) [verify S4: no signature in the dump] or an NPC's crafting (IsNPCCrafting,
-- in the dump). Its "learned" flags are not the player's, so nothing of it is published.
function TradeSkill.IsOthersWindow()
	for _, path in ipairs({ "C_TradeSkillUI.IsTradeSkillLinked", "C_TradeSkillUI.IsTradeSkillGuild", "C_TradeSkillUI.IsNPCCrafting" }) do
		if first(path) == true then return true end
	end
	return false
end

-- The profession's name in the client's language for a skill line (GetTradeSkillDisplayName, else
-- GetProfessionInfoBySkillLineID; both in the dump, [verify S4] whether they answer without an open window), or nil.
function TradeSkill.ProfessionName(skillLine)
	if not num(skillLine) then return nil end
	local name = str((first("C_TradeSkillUI.GetTradeSkillDisplayName", skillLine)))
	if name then return name end
	local info = readableCopy((first("C_TradeSkillUI.GetProfessionInfoBySkillLineID", skillLine)))
	return info and str(info.professionName) or nil
end

-- The game's own picture of a profession (ui-style section 9.10): what C_TradeSkillUI.GetTradeSkillTexture answers
-- (in the dump; [verify] that it answers without an open window), else the icon file the game has had for the skill
-- line since its first release, else the question mark.
local PROFESSION_ICONS = {
	[129] = "Spell_Holy_SealOfSacrifice", [164] = "Trade_BlackSmithing", [165] = "INV_Misc_ArmorKit_17", [171] = "Trade_Alchemy",
	[182] = "Spell_Nature_NatureTouchGrow", [185] = "INV_Misc_Food_15", [186] = "Trade_Mining", [197] = "Trade_Tailoring",
	[202] = "Trade_Engineering", [333] = "Trade_Engraving", [356] = "Trade_Fishing", [393] = "INV_Misc_Pelt_Wolf_01",
	[633] = "Spell_Nature_MoonKey", [755] = "INV_Misc_Gem_01", [773] = "INV_Inscription_Tradeskill01",
}
function TradeSkill.ProfessionIcon(skillLine)
	if num(skillLine) then
		local v = first("C_TradeSkillUI.GetTradeSkillTexture", skillLine)
		if num(v) and v > 0 then return v end
	end
	return "Interface\\Icons\\" .. (PROFESSION_ICONS[skillLine] or "INV_Misc_QuestionMark")
end

-- The skill level a recipe needs, from the GetRecipeInfo table `info`, or nil. TradeSkillRecipeInfo has no fields in the
-- dump [verify S4], so the names a client may use are tried in order; RecipeScan reports the fields it saw
-- (/accord debug) so the right one can be confirmed in game.
TradeSkill.LEVEL_FIELDS = { "requiredSkillLevel", "requiredSkillRank", "minSkillLevel", "minimumSkillLevel", "skillRequired",
	"learnedAtSkillLevel", "minSkillRank" }
function TradeSkill.RequiredLevel(info)
	if type(info) ~= "table" then return nil end
	for _, field in ipairs(TradeSkill.LEVEL_FIELDS) do
		local v = num(info[field])
		if v and v >= 0 and v <= 1000 and v == math.floor(v) then return v end
	end
	return nil
end

-- What the client says about a recipe beyond its name, for the recipe list [verify S4: GetRecipeInfo is documented
-- but may answer only for the open profession]: { learned, difficulty (relativeDifficulty: 0 optimal, 1 medium,
-- 2 easy, 3 trivial), category (the name of categoryID through GetCategoryInfo, undocumented) } or nil.
function TradeSkill.RecipeMeta(spellID)
	local info = TradeSkill.RecipeInfo(spellID)
	if not info then return nil end
	local out = { learned = info.learned, difficulty = num(info.relativeDifficulty) }
	local category = num(info.categoryID)
	if category then
		local c = readableCopy((first("C_TradeSkillUI.GetCategoryInfo", category)))
		if c and str(c.name) then out.category = c.name end
	end
	return out
end

-- How many times the recipe can be crafted now, from the bags (C_TradeSkillUI.GetCraftableCount, in the dump), or nil.
function TradeSkill.CraftableCount(spellID)
	if not num(spellID) then return nil end
	local v = num((first("C_TradeSkillUI.GetCraftableCount", spellID)))
	if v and v >= 0 then return math.floor(v) end
	return nil
end

-- Crafts the recipe `n` times (C_TradeSkillUI.CraftRecipe(recipeSpellID, numCasts), in the dump), out of combat only.
-- Called only from the click on the tracker's Create (a hardware event, SPEC-21 PRF-08). Whether Forever lets an addon
-- call it at all is [verify R37]: a refusal is a state (missing, error, restricted), never a Lua error, and the game's
-- own ADDON_ACTION_BLOCKED is watched by Compat.Protected (RESTRICTED) and, when it comes late, by the caller through
-- Compat.OnBlocked. Returns the state of the call.
function TradeSkill.Craft(spellID, n)
	if not num(spellID) or not num(n) or n < 1 then return MISSING end
	if (first("InCombatLockdown")) then return RESTRICTED end
	return (Compat.Protected("C_TradeSkillUI.CraftRecipe", spellID, math.floor(n)))
end

-- Selects the recipe in the open profession window (C_TradeSkillUI.OpenRecipe, in the dump: the game's own window answers
-- its OPEN_RECIPE_RESPONSE; no frame of the game is touched). The fallback of Create. Returns the state of the call.
function TradeSkill.SelectRecipe(spellID)
	if not num(spellID) then return MISSING end
	return (Compat.Call("C_TradeSkillUI.OpenRecipe", spellID))
end

-- true while the player is casting (UnitCastingInfo("player"), in the dump), so Create waits for the craft in progress.
function TradeSkill.Casting()
	return (first("UnitCastingInfo", "player")) ~= nil
end

-- The top-right corner of the game's profession window in UIParent's coordinates, or nil: read only (GetRight, GetTop,
-- GetEffectiveScale), never anchored to and never changed, so the game's frame is not tainted. ProfessionsFrame (the
-- dump has ProfessionsFrame_LoadUI) else TradeSkillFrame [verify] which one Forever shows.
function TradeSkill.WindowCorner()
	for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame" }) do
		local f = Resolve(name)
		if type(f) == "table" and type(f.IsShown) == "function" then
			local ok, shown, right, top, scale = pcall(function()
				return f:IsShown(), f:GetRight(), f:GetTop(), f:GetEffectiveScale()
			end)
			local parent = Resolve("UIParent")
			local pok, pscale = pcall(function() return parent:GetEffectiveScale() end)
			if ok and shown and num(right) and num(top) then
				local k = (num(scale) and pok and num(pscale) and pscale > 0) and scale / pscale or 1
				return right * k, top * k
			end
		end
	end
	return nil
end

-- true while the Shift key is down (IsShiftKeyDown, in the dump).
function Compat.ShiftDown()
	return (first("IsShiftKeyDown")) and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- Skills (M17.3, SPEC-21 §3.1): every skill line of the character, from C_SkillInfo (in the Forever dump)
---------------------------------------------------------------------------------------------------------------------
local Skill = {}
Compat.Skill = Skill

-- The skill lines that are not headers: { { skillID, name, rank, maxRank, bonus, description }, ... } (at most 200),
-- or an empty list. `bonus` is what gear, buffs and talents add (modifier + tempPoints); `description` is the client's
-- own text of the skill, nil when it fills none (both are fields of SkillLineAttributes in the dump).
function Skill.Lines()
	local out = {}
	local count = num((first("C_SkillInfo.GetNumSkillLines")))
	for i = 1, math.min(count or 0, 200) do
		local line = readableCopy((first("C_SkillInfo.GetSkillLineInfo", i)))
		if line and not line.isHeader and num(line.skillID) and line.skillID > 0 then
			out[#out + 1] = { skillID = line.skillID, name = str(line.name), rank = num(line.rank) or 0,
				maxRank = num(line.maxRank) or 0, bonus = (num(line.modifier) or 0) + (num(line.tempPoints) or 0),
				description = str(line.description) }
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Map (M17.4, SPEC-21 §4.6): the names of the places the profession tables know by id
---------------------------------------------------------------------------------------------------------------------
local Map = {}
Compat.Map = Map
Map.ZONE = 3          -- Enum.UIMapType.Zone: lower values are the cosmos, the world and the continents

-- The name of an area in the client's language (C_Map.GetAreaInfo, in the Forever dump; [verify] that the ids are those
-- of the tables, R38), or nil.
function Map.AreaName(areaID)
	if not num(areaID) then return nil end
	local name = str((first("C_Map.GetAreaInfo", areaID)))
	if name == "" then return nil end
	return name
end

-- The name of the zone at a point of the world: continent (the map id of the tables) and x, y in world yards
-- (C_Map.GetMapPosFromWorldPos, then GetMapInfoAtPosition; both in the dump, CreateVector2D a global). Only the name:
-- coordinates are never shown (SPEC-21 §8). A continent or a world map is not a zone. nil when the client does not say
-- [verify that Classic-DB's coordinates are the client's, R38].
function Map.ZoneAt(continent, x, y)
	if not (num(continent) and num(x) and num(y)) then return nil end
	local point = first("CreateVector2D", x, y)
	if type(point) ~= "table" then return nil end
	local v = all("C_Map.GetMapPosFromWorldPos", continent, point)
	local uiMap, pos = v and num(v[1]), v and v[2]
	if not uiMap or type(pos) ~= "table" then return nil end
	local ok, px, py = pcall(function()
		if type(pos.GetXY) == "function" then return pos:GetXY() end
		return pos.x, pos.y
	end)
	local info
	if ok and num(px) and num(py) then
		info = readableCopy((first("C_Map.GetMapInfoAtPosition", uiMap, px, py)))
	end
	if not info then info = readableCopy((first("C_Map.GetMapInfo", uiMap))) end
	if not info or not str(info.name) then return nil end
	if num(info.mapType) and info.mapType < Map.ZONE then return nil end
	return info.name
end

---------------------------------------------------------------------------------------------------------------------
-- What gathering and the Forever skills are learned from (M17.6, SPEC-21 §4.5-§4.7): tooltips, the loot window, the
-- client's own requirement sentences. All read only. The one hook on the game's tooltips is Tooltip.OnItem (M19.3): it
-- adds Accord's lines after the game's, and changes nothing the game wrote.
---------------------------------------------------------------------------------------------------------------------
local Tooltip = {}
Compat.Tooltip = Tooltip

local function plain(text)
	text = str(Readable(text))
	if not text then return nil end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
	text = text:match("^%s*(.-)%s*$")
	return text ~= "" and text or nil
end
Tooltip.Plain = plain

-- The left texts of a TooltipData (data.lines[i].leftText [verify on Forever]), without colour codes, in order.
local function linesOf(data)
	local out = {}
	if type(data) ~= "table" or IsSecret(data) then return out end
	local lines = Readable(data.lines)
	if type(lines) ~= "table" then return out end
	for i = 1, math.min(#lines, 40) do
		local line = Readable(lines[i])
		local text = type(line) == "table" and plain(line.leftText)
		if text then out[#out + 1] = text end
	end
	return out
end

-- The lines of what is under the mouse in the world (C_TooltipInfo.GetWorldCursor, in the dump, asked after
-- WORLD_CURSOR_TOOLTIP_UPDATE), or an empty list. A unit under the mouse gives nothing: only objects are nodes.
function Tooltip.WorldObject()
	if first("UnitExists", "mouseover") then return {} end
	return linesOf((first("C_TooltipInfo.GetWorldCursor")))
end

-- The lines of an item's tooltip (C_TooltipInfo.GetItemByID, in the dump), or an empty list.
function Tooltip.Item(itemID)
	if not num(itemID) then return {} end
	return linesOf((first("C_TooltipInfo.GetItemByID", itemID)))
end

-- The item id of a link ("|Hitem:2589:...|h") or of a tooltip showing an item (GameTooltip:GetItem), else nil.
function Tooltip.ItemID(link)
	local text = str(Readable(link))
	local id = text and tonumber(text:match("item:(%d+)"))
	return id
end

local function itemOfTip(tip, data)
	local d = type(data) == "table" and not IsSecret(data) and Readable(data) or nil
	local id = type(d) == "table" and num(Readable(d.id)) or nil
	if id then return id end
	if type(tip) == "table" and type(tip.GetItem) == "function" then
		local ok, _, link = pcall(tip.GetItem, tip)
		if ok then return Tooltip.ItemID(link) end
	end
	return nil
end

-- Calls fn(tooltip, itemID) after the game filled a tooltip showing an item (M19.3, SPEC-23 §2.2): through
-- TooltipDataProcessor.AddTooltipPostCall for the item type when the client has it, else the OnTooltipSetItem script of
-- GameTooltip, ItemRefTooltip and the shopping tooltips [verify which one Forever has]. Returns "processor", "script" or
-- nil (no tooltip to hook). A failing fn never breaks the game's tooltip.
function Tooltip.OnItem(fn)
	if type(fn) ~= "function" then return nil end
	local function call(tip, data)
		-- a forbidden tooltip (the client's protected ones) is never read (API-02)
		if type(tip) == "table" and type(tip.IsForbidden) == "function" then
			local ok, forbidden = pcall(tip.IsForbidden, tip)
			if not ok or forbidden then return end
		end
		local id = itemOfTip(tip, data)
		if id then pcall(fn, tip, id) end
	end
	local proc = rawget(_G, "TooltipDataProcessor")
	local enum = type(Enum) == "table" and type(Enum.TooltipDataType) == "table" and Enum.TooltipDataType.Item
	if type(proc) == "table" and type(proc.AddTooltipPostCall) == "function" and enum ~= nil then
		if pcall(proc.AddTooltipPostCall, enum, call) then return "processor" end
	end
	local hooked = 0
	for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
		local tip = rawget(_G, name)
		if type(tip) == "table" and type(tip.HookScript) == "function"
			and (type(tip.HasScript) ~= "function" or tip:HasScript("OnTooltipSetItem")) then
			if pcall(tip.HookScript, tip, "OnTooltipSetItem", function(self) call(self) end) then hooked = hooked + 1 end
		end
	end
	return hooked > 0 and "script" or nil
end

-- The guid of the unit a tooltip shows: the TooltipData's own (data.guid [verify on Forever]), else GameTooltip:GetUnit()
-- and UnitGUID of that token. nil when the client hides it (secret values in combat and instances) or gives none.
local function unitOfTip(tip, data)
	local d = type(data) == "table" and not IsSecret(data) and Readable(data) or nil
	local guid = type(d) == "table" and str(Readable(d.guid)) or nil
	if guid then return guid end
	if type(tip) == "table" and type(tip.GetUnit) == "function" then
		local ok, _, unit = pcall(tip.GetUnit, tip)
		unit = ok and str(Readable(unit)) or nil
		if unit then return str((first("UnitGUID", unit))) end
	end
	return nil
end

-- Calls fn(tooltip, guid) after the game filled a tooltip showing a unit (#497, SPEC-05 §5): through
-- TooltipDataProcessor.AddTooltipPostCall for the unit type when the client has it (it is not in the dump), else the
-- OnTooltipSetUnit script of GameTooltip [verify which one Forever has]. Returns "processor", "script" or nil (nothing to
-- hook: the lines are then simply not shown). Like OnItem it only follows the game: nothing is replaced, a failing fn
-- never breaks the tooltip, a forbidden tooltip and a unit the client hides are skipped.
function Tooltip.OnUnit(fn)
	if type(fn) ~= "function" then return nil end
	local function call(tip, data)
		if type(tip) == "table" and type(tip.IsForbidden) == "function" then
			local ok, forbidden = pcall(tip.IsForbidden, tip)
			if not ok or forbidden then return end
		end
		local guid = unitOfTip(tip, data)
		if guid then pcall(fn, tip, guid) end
	end
	local proc = rawget(_G, "TooltipDataProcessor")
	local enum = type(Enum) == "table" and type(Enum.TooltipDataType) == "table" and Enum.TooltipDataType.Unit
	if type(proc) == "table" and type(proc.AddTooltipPostCall) == "function" and enum ~= nil then
		if pcall(proc.AddTooltipPostCall, enum, call) then return "processor" end
	end
	local tip = rawget(_G, "GameTooltip")
	if type(tip) == "table" and type(tip.HookScript) == "function"
		and (type(tip.HasScript) ~= "function" or tip:HasScript("OnTooltipSetUnit")) then
		if pcall(tip.HookScript, tip, "OnTooltipSetUnit", function(self) call(self) end) then return "script" end
	end
	return nil
end

-- The client's sentences "this needs <skill> at <level>", by global string name [verify which of them Forever uses];
-- the second list names the skill only.
Tooltip.REQUIRES_LEVEL = { "ITEM_MIN_SKILL", "ERR_USE_LOCKED_WITH_SPELL_KNOWN_SI", "SPELL_FAILED_MIN_SKILL" }
Tooltip.REQUIRES = { "LOCKED_WITH_SPELL", "LOCKED_WITH_SPELL_KNOWN", "ERR_USE_LOCKED_WITH_SPELL_S" }

local patterns = {}     -- format string -> { pattern, kinds } or false

local function patternOf(format)
	local held = patterns[format]
	if held ~= nil then return held end
	local kinds = {}
	local marked = format:gsub("%%%d?%$?([sd])", function(kind)
		kinds[#kinds + 1] = kind
		return "\1" .. kind .. "\1"
	end)
	local pattern = marked:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1s\1", "(.-)"):gsub("\1d\1", "(%%d+)")
	held = #kinds > 0 and { pattern = "^" .. pattern .. "$", kinds = kinds } or false
	patterns[format] = held
	return held
end

-- text matched against one global format: the %s and the %d captured, or nil.
local function matchFormat(text, key)
	local format = str(_G[key])
	local p = format and patternOf(format)
	if not p then return nil end
	local a, b = text:match(p.pattern)
	if not a then return nil end
	local s, d
	for i, value in ipairs({ a, b }) do
		if p.kinds[i] == "d" then d = tonumber(value) elseif p.kinds[i] == "s" then s = value end
	end
	return s, d
end

-- The %s and %d of `text` read with the client's global format `key` (for example ERR_FRIEND_OFFLINE_S), in order, as a
-- list; nil when the client has no such string or the text is not that sentence. Never an English text written here.
function Compat.FormatCaptures(text, key)
	text = Readable(text)
	if type(text) ~= "string" or text == "" then return nil end
	local format = str(_G[key])
	local p = format and patternOf(format)
	if not p then return nil end
	local found = { text:match(p.pattern) }
	if #found == 0 then return nil end
	return found
end

-- true when the client has the global format string `key`.
function Compat.HasFormat(key)
	local format = str(_G[key])
	return format ~= nil and patternOf(format) ~= false
end

-- The client's own name of a map (C_Map.GetMapInfo(uiMapID).name), or nil when the client does not answer.
function Compat.MapName(uiMapID)
	local info = readableCopy((first("C_Map.GetMapInfo", uiMapID)))
	return info and str(info.name) or nil
end

-- The client's own name of an instance or zone map (GetRealZoneText(mapID)), or nil.
function Compat.MapZoneText(mapID)
	return str((first("GetRealZoneText", mapID)))
end

-- skill name, level of a line or an error message that says a skill level is needed, in the client's language; the
-- level is nil when the sentence names only the skill. nil when the text is no such sentence.
function Tooltip.Requirement(text)
	text = plain(text)
	if not text then return nil end
	for _, key in ipairs(Tooltip.REQUIRES_LEVEL) do
		local name, level = matchFormat(text, key)
		if name and level then return name, level end
	end
	for _, key in ipairs(Tooltip.REQUIRES) do
		local name = matchFormat(text, key)
		if name and name ~= "" then return name, nil end
	end
	return nil
end

local Loot = {}
Compat.Loot = Loot

-- The slots of the open loot window: { { item, object = true when it comes from a world object (the source GUID starts
-- with "GameObject-") }, ... } (GetNumLootItems, GetLootSlotLink, GetLootSourceInfo: globals of the dump).
function Loot.Slots()
	local out = {}
	local n = num((first("GetNumLootItems"))) or 0
	for slot = 1, math.min(n, 100) do
		local link = str((first("GetLootSlotLink", slot)))
		local item = link and tonumber(link:match("item:(%d+)"))
		if item then
			local source = str((first("GetLootSourceInfo", slot)))
			out[#out + 1] = { item = item, object = source ~= nil and source:find("^GameObject%-") ~= nil }
		end
	end
	return out
end

-- The name of a window kind of the interaction manager (Enum.PlayerInteractionType; the numbers of a client without the
-- enum are [verify]): "Merchant", "Gossip", ... or nil for one Accord does not name.
Compat.WINDOWS = { Gossip = 3, QuestGiver = 4, Merchant = 5, TaxiNode = 6, Trainer = 7, Banker = 8, Binder = 18,
	MailInfo = 17, Auctioneer = 21, GuildBanker = 10 }
function Compat.WindowKind(kind)
	if not num(kind) then return nil end
	local enum = type(Enum) == "table" and Enum.PlayerInteractionType or nil
	if type(enum) == "table" then
		for name, value in pairs(enum) do
			if value == kind then return name end
		end
		return nil
	end
	for name, value in pairs(Compat.WINDOWS) do
		if value == kind then return name end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Spells: the name, icon and link of a recipe (the recipe ids are spell ids)
---------------------------------------------------------------------------------------------------------------------
local Spell = {}
Compat.Spell = Spell

-- { name, icon } of a spell id, or nil when the client has no data for it (yet): ask with Spell.RequestData and wait
-- for SPELL_DATA_LOAD_RESULT.
function Spell.Info(id)
	if not num(id) then return nil end
	local info = readableCopy((first("C_Spell.GetSpellInfo", id)))
	if not info or not str(info.name) then return nil end
	return { name = info.name, icon = num(info.iconID) or num(info.originalIconID) }
end

-- The icon of a spell id (a file id), or nil: the talent trees of the guild builds (M15.7).
function Spell.Icon(id)
	if not num(id) then return nil end
	local icon = num((first("C_Spell.GetSpellTexture", id)))
	if icon then return icon end
	local info = Spell.Info(id)
	return info and info.icon or nil
end

-- The chat link of a spell ("|cff71d5ff|Hspell:2330|h[Name]|h|r"), or nil.
function Spell.Link(id)
	if not num(id) then return nil end
	return str((first("C_Spell.GetSpellLink", id)))
end

-- Asks the client to load the data of a spell. Returns the call state.
function Spell.RequestData(id)
	if not num(id) then return MISSING end
	local _, state = first("C_Spell.RequestLoadSpellData", id)
	return state
end

-- The seconds left on a spell's cooldown (M19.4, SPEC-23 §4): C_Spell.GetSpellCooldown gives startTime and duration
-- in GetTime's clock (SpellCooldownInfo has no fields in the dump [verify]). 0 when it is ready or only the global
-- cooldown (GCD_MAX seconds or less) runs; nil when the client does not know the spell.
Spell.GCD_MAX = 1.5
function Spell.CooldownLeft(id)
	if not num(id) then return nil end
	local info = readableCopy((first("C_Spell.GetSpellCooldown", id)))
	if not info then return nil end
	local start, duration = num(info.startTime), num(info.duration)
	if not (start and duration) then return nil end
	if start <= 0 or duration <= Spell.GCD_MAX then return 0 end
	local left = start + duration - Compat.Now()
	return left > 0 and left or 0
end

---------------------------------------------------------------------------------------------------------------------
-- Saved instances and the resets (M19.4, SPEC-23 §4): read only. RequestRaidInfo asks the server; UPDATE_INSTANCE_INFO
-- says the answer came. The functions are globals of the dump without a signature: the order of the values is the one
-- of the game's own raid panel [verify].
---------------------------------------------------------------------------------------------------------------------
local Instances = {}
Compat.Instances = Instances

function Instances.Request()
	local _, state = first("RequestRaidInfo")
	return state == AVAILABLE
end

function Instances.Count() return num((first("GetNumSavedInstances"))) or 0 end

-- { name, reset (seconds left), difficulty (name), locked, extended, raid, players, bosses, killed, id } of the
-- saved instance at index i, or nil.
function Instances.Info(i)
	-- name, lockoutId, reset, difficultyId, locked, extended, instanceIDMostSig, isRaid, maxPlayers, difficultyName,
	-- numEncounters, encounterProgress, extendDisabled, instanceId
	local v = readable("GetSavedInstanceInfo", i)
	if not v or not str(v[1]) then return nil end
	return { name = v[1], reset = num(v[3]), difficulty = str(v[10]), locked = v[5] == true or v[5] == 1,
		extended = v[6] == true or v[6] == 1, raid = v[8] == true or v[8] == 1, players = num(v[9]),
		bosses = num(v[11]), killed = num(v[12]), id = num(v[14]) }
end

-- name, killed of the encounter j of the saved instance i, or nil.
function Instances.Boss(i, j)
	local v = readable("GetSavedInstanceEncounterInfo", i, j)   -- bossName, fileDataID, isKilled, ...
	if not v or not str(v[1]) then return nil end
	return v[1], v[3] == true or v[3] == 1
end

-- The seconds to the daily and to the weekly reset, each nil when the client does not say.
function Compat.Resets()
	local daily = num((first("C_DateAndTime.GetSecondsUntilDailyReset"))) or num((first("GetQuestResetTime")))
	local weekly = num((first("C_DateAndTime.GetSecondsUntilWeeklyReset")))
	return daily and daily > 0 and daily or nil, weekly and weekly > 0 and weekly or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Reputations and currencies of the logged-in character (M19.5, SPEC-23 §4): read only. C_Reputation.GetNumFactions /
-- GetFactionDataByIndex (FactionData) and C_CurrencyInfo.GetCurrencyListSize / GetCurrencyListInfo (CurrencyInfo) are in
-- the dump; how Forever fills them (collapsed headers, the legacy reputations) is [verify]. Accord never expands or
-- collapses a header, never watches a faction and never changes a currency's flags.
---------------------------------------------------------------------------------------------------------------------
-- A copy of the named fields of a table the client gave (a field that cannot be read is left out), or nil.
local function fieldsOf(info, names)
	if type(info) ~= "table" or IsSecret(info) then return nil end
	local out = {}
	for _, k in ipairs(names) do
		local ok, v = pcall(function() return info[k] end)
		if ok and not IsSecret(v) then out[k] = v end
	end
	return out
end

local Reputation = {}
Compat.Reputation = Reputation

function Reputation.Available()
	return type(Resolve("C_Reputation.GetNumFactions")) == "function"
		and type(Resolve("C_Reputation.GetFactionDataByIndex")) == "function"
end

function Reputation.Count() return num((first("C_Reputation.GetNumFactions"))) or 0 end

local FACTION_FIELDS = { "factionID", "name", "reaction", "currentReactionThreshold", "nextReactionThreshold",
	"currentStanding", "isHeader", "isHeaderWithRep", "isChild", "isCollapsed", "atWarWith", "isAccountWide" }

-- The fields Accord reads of the faction row at index i (FactionData), or nil.
function Reputation.Info(i)
	return fieldsOf(first("C_Reputation.GetFactionDataByIndex", i), FACTION_FIELDS)
end

local Currency = {}
Compat.Currency = Currency

function Currency.Available()
	return type(Resolve("C_CurrencyInfo.GetCurrencyListSize")) == "function"
		and type(Resolve("C_CurrencyInfo.GetCurrencyListInfo")) == "function"
end

function Currency.Count() return num((first("C_CurrencyInfo.GetCurrencyListSize"))) or 0 end

local CURRENCY_FIELDS = { "name", "currencyID", "isHeader", "isHeaderExpanded", "quantity", "maxQuantity", "iconFileID",
	"isAccountWide", "isTypeUnused" }

-- The fields Accord reads of the currency row at index i (CurrencyInfo), or nil.
function Currency.Info(i)
	return fieldsOf(first("C_CurrencyInfo.GetCurrencyListInfo", i), CURRENCY_FIELDS)
end

---------------------------------------------------------------------------------------------------------------------
-- Guild bank (SPEC-08): readable only while the vault is open [verify S9]
---------------------------------------------------------------------------------------------------------------------
local Bank = {}
Compat.Bank = Bank
Bank.SLOTS_PER_TAB = 98

-- false when the client says the guild bank is off, true otherwise (also when the API is missing: older clients).
function Bank.Enabled()
	local v, state = first("C_GuildBank.IsGuildBankEnabled")
	if state == AVAILABLE then return v and true or false end
	return true
end

function Bank.NumTabs()
	return num((first("GetNumGuildBankTabs"))) or 0
end

-- { name, icon, isViewable, canDeposit, numWithdrawals, remainingWithdrawals } or nil.
function Bank.TabInfo(tab)
	local v = all("GetGuildBankTabInfo", tab)
	if not v or not str(v[1]) then return nil end
	return { name = v[1], icon = v[2], isViewable = v[3] and true or false, canDeposit = v[4] and true or false,
		numWithdrawals = num(v[5]), remainingWithdrawals = num(v[6]) }
end

-- { itemID, link, count, locked } for one slot, nil for an empty or unreadable slot.
function Bank.Item(tab, slot)
	local v = all("GetGuildBankItemInfo", tab, slot)
	if not v or v[1] == nil then return nil end
	local link = str((first("GetGuildBankItemLink", tab, slot)))
	local itemID = link and tonumber(link:match("item:(%d+)")) or nil   -- GetGuildBankItemInfo gives no item id
	if not itemID then return nil end
	return { itemID = itemID, link = link, count = num(v[2]) or 1, locked = v[3] and true or false }
end

function Bank.Money()
	return num((first("GetGuildBankMoney")))
end

function Bank.CurrentTab()
	return num((first("GetCurrentGuildBankTab")))
end

function Bank.QueryTab(tab)
	local _, state = first("QueryGuildBankTab", tab)
	return state
end

-- The "tab" number that asks for the money log: one past the last item tab (MAX_GUILDBANK_TABS + 1) [verify S9].
function Bank.MoneyLogTab()
	local max = _G.MAX_GUILDBANK_TABS
	return (type(max) == "number" and max or 6) + 1
end

function Bank.QueryLog(tab)
	local _, state = first("QueryGuildBankLog", tab)
	return state
end

-- The item log of a tab: { { kind, name, itemLink, count, tab1, tab2, years, months, days, hours }, ... }; the
-- shape of the time fields is [verify S9]. An empty list when the client gives nothing.
function Bank.ItemLog(tab)
	local out = {}
	local n = num((first("GetNumGuildBankTransactions", tab))) or 0
	for i = 1, min(n, 100) do
		local v = all("GetGuildBankTransaction", tab, i)
		if v and str(v[1]) then
			out[#out + 1] = { kind = v[1], name = str(v[2]), itemLink = str(v[3]), count = num(v[4]), tab1 = num(v[5]),
				tab2 = num(v[6]), years = num(v[7]), months = num(v[8]), days = num(v[9]), hours = num(v[10]) }
		end
	end
	return out
end

-- The money log: { { kind, name, amount, years, months, days, hours }, ... }.
function Bank.MoneyLog()
	local out = {}
	local n = num((first("GetNumGuildBankMoneyTransactions"))) or 0
	for i = 1, min(n, 100) do
		local v = all("GetGuildBankMoneyTransaction", i)
		if v and str(v[1]) then
			out[#out + 1] = { kind = v[1], name = str(v[2]), amount = num(v[3]), years = num(v[4]), months = num(v[5]),
				days = num(v[6]), hours = num(v[7]) }
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Items (names, icons and quality for the bank view): C_Item, with the old global as the fallback
---------------------------------------------------------------------------------------------------------------------
local Item = {}
Compat.Item = Item

-- { name, link, quality, icon } of an item the client has loaded, else nil (ask with Item.Request).
function Item.Info(itemID)
	if not num(itemID) then return nil end
	local v = all("C_Item.GetItemInfo", itemID)
	if not v or not str(v[1]) then v = all("GetItemInfo", itemID) end
	if not v or not str(v[1]) then return nil end
	return { name = v[1], link = str(v[2]), quality = num(v[3]), icon = v[10] }
end

-- The item id of an item name the client knows (C_Item.GetItemInfo takes a name too), else nil.
function Item.IDByName(name)
	if type(name) ~= "string" or name == "" then return nil end
	local v = all("C_Item.GetItemInfo", name)
	if not v or not str(v[2]) then v = all("GetItemInfo", name) end
	local link = v and str(v[2])
	return link and tonumber(link:match("item:(%d+)")) or nil
end

-- The icon of an item (a file id or a path), which the client usually knows before the name; nil when it does not.
function Item.Icon(itemID)
	if not num(itemID) then return nil end
	local v = first("C_Item.GetItemIconByID", itemID)
	if v == nil then v = select(5, GetItemInfoInstant and GetItemInfoInstant(itemID)) end
	return v
end

-- Where the client says an item is worn (C_Item.GetItemInfoInstant's itemEquipLoc, "INVTYPE_HEAD"...), or nil: the editor
-- of the gear sets warns when an item does not go in its slot (SPEC-24 §7.2).
function Item.EquipLoc(itemID)
	if not num(itemID) then return nil end
	local v = all("C_Item.GetItemInfoInstant", itemID)
	if not v then v = all("GetItemInfoInstant", itemID) end
	local loc = v and str(v[4])
	return loc
end

-- The class and the sub-class of an item (Enum.ItemClass; the client knows them of every item, loaded or not), or nil (M35.5).
function Item.Class(itemID)
	if not num(itemID) then return nil end
	local v = all("C_Item.GetItemInfoInstant", itemID)
	if not v then v = all("GetItemInfoInstant", itemID) end
	if not v then return nil end
	return num(v[6]), num(v[7])
end

-- The client's own names of a class and of a sub-class of items, or nil: the categories of the Auction house page (M35.7).
function Item.ClassName(classID)
	if not num(classID) then return nil end
	local name = str((first("C_Item.GetItemClassInfo", classID)))
	return name ~= "" and name or nil
end

function Item.SubClassName(classID, subClassID)
	if not (num(classID) and num(subClassID)) then return nil end
	local name = str((first("C_Item.GetItemSubClassInfo", classID, subClassID)))
	return name ~= "" and name or nil
end

-- The client's own words for a quality (0 Poor to 5 Legendary) and for "Other", or nil (M35.7).
function Item.QualityName(quality)
	if not num(quality) then return nil end
	return str(_G["ITEM_QUALITY" .. quality .. "_DESC"])
end

function Item.OtherName() return str(_G.OTHER) end

-- The quality of an item (Enum.ItemQuality: 4 epic), nil while the client has not loaded it (M19.13, the diary).
function Item.Quality(itemID)
	if not num(itemID) then return nil end
	local q = num((first("C_Item.GetItemQualityByID", itemID)))
	if q then return q end
	local info = Item.Info(itemID)
	return info and info.quality or nil
end

-- Asks the client to load an item; GET_ITEM_INFO_RECEIVED comes when it has.
function Item.Request(itemID)
	if not num(itemID) then return MISSING end
	local _, state = first("C_Item.RequestLoadItemDataByID", itemID)
	return state
end

-- The name of an item that the client holds, read without asking the server for it; nil while it does not (ask with
-- Item.Request). For a list of thousands of items, where a GetItemInfo of each would ask the server for each (M35.6).
function Item.Name(itemID)
	if not num(itemID) then return nil end
	local cached, state = first("C_Item.IsItemDataCachedByID", itemID)
	if state == AVAILABLE then
		if cached ~= true then return nil end
		local name = str((first("C_Item.GetItemNameByID", itemID)))
		if name then return name end
	end
	local info = Item.Info(itemID)
	return info and info.name or nil
end

-- A sum of money as the game draws it, with the pictures of the coins; nil when the client has no call for it (M35.6).
function Compat.CoinText(copper, height)
	if not num(copper) then return nil end
	local text = str((first("C_CurrencyInfo.GetCoinTextureString", copper, height)))
	return text or str((first("GetCoinTextureString", copper, height)))
end

---------------------------------------------------------------------------------------------------------------------
-- Bags and bank (the inventory counts of M13.4, SPEC-17 §5.4): C_Container, with the old globals as the fallback
---------------------------------------------------------------------------------------------------------------------
local Container = {}
Compat.Container = Container

-- Enum.BagIndex of the Forever dump: Backpack 0, Bag_1..Bag_4 1-4, ReagentBag 5, Characterbanktab -2,
-- CharacterBankTab_1..9 6-14, Accountbanktab -3, AccountBankTab_1..9 15-23. Which of them hold the bank on Forever is
-- [verify] (SPEC-17 §13): the tabs first, the single container when no tab has slots.
Container.BAGS = { 0, 1, 2, 3, 4, 5 }
Container.BANK_TABS = { 6, 7, 8, 9, 10, 11, 12, 13, 14 }
Container.BANK = -2
Container.ACCOUNT_TABS = { 15, 16, 17, 18, 19, 20, 21, 22, 23 }
Container.ACCOUNT = -3

-- The items the character wears: { [slot] = itemID } over the game's equipment slots 1-19 (GetInventoryItemID, read
-- only; SPEC-24 §8.3). Accord never equips or moves an item (BKT-01).
Container.WORN_SLOTS = 19
function Container.Worn()
	local out = {}
	for slot = 1, Container.WORN_SLOTS do
		local id = num((first("GetInventoryItemID", "player", slot)))
		if id then out[slot] = id end
	end
	return out
end

-- The worn items with their enchantment, for a guildmate who asked and was accepted (SPEC-23 §6.2):
-- { { s = slot, i = itemID, e = enchantID or nil }, ... } in slot order, from GetInventoryItemLink ("item:<id>:<enchant>")
-- with GetInventoryItemID as the fallback. Read only.
function Container.WornItems()
	local out = {}
	for slot = 1, Container.WORN_SLOTS do
		local link = first("GetInventoryItemLink", "player", slot)
		local id, enchant
		if type(link) == "string" and not IsSecret(link) then
			local a, b = link:match("item:(%d+):?(%-?%d*)")
			id, enchant = tonumber(a), tonumber(b)
		end
		id = id or num((first("GetInventoryItemID", "player", slot)))
		if id and id > 0 then
			out[#out + 1] = { s = slot, i = math.floor(id), e = enchant and enchant > 0 and math.floor(enchant) or nil }
		end
	end
	return out
end

-- How many slots a bag has (0 when the client has no such bag).
function Container.Slots(bag)
	local v = first("C_Container.GetContainerNumSlots", bag)
	if v == nil then v = first("GetContainerNumSlots", bag) end
	return num(v) or 0
end

-- itemID, count of a slot and whether it is bound (true, false, or nil when the client does not say), or nil when it is
-- empty or unreadable. The binding is ContainerItemInfo.isBound of the dump (the auctions, SPEC-17 §9.1).
function Container.Item(bag, slot)
	local v = first("C_Container.GetContainerItemInfo", bag, slot)
	if type(v) == "table" and not IsSecret(v) then
		local id, n = num(v.itemID), num(v.stackCount)
		local bound = nil
		local isBound = Readable(v.isBound)
		if type(isBound) == "boolean" then bound = isBound end
		if id and n then return id, n, bound end
		return nil
	end
	local old = all("GetContainerItemInfo", bag, slot)   -- texture, count, locked, quality, readable, lootable, link, filtered, noValue, itemID
	if old then
		local id, n = num(old[10]), num(old[2])
		if not id and str(old[7]) then id = tonumber(old[7]:match("item:(%d+)")) end
		if id and n then return id, n end
	end
	return nil
end

-- How many slots of a bag are free (C_Container.GetContainerNumFreeSlots, else counted from its items); 0 for no bag.
function Container.FreeSlots(bag)
	local v = first("C_Container.GetContainerNumFreeSlots", bag)
	if v == nil then v = first("GetContainerNumFreeSlots", bag) end
	if num(v) then return math.max(0, math.floor(v)) end
	local slots, free = Container.Slots(bag), 0
	for slot = 1, slots do if not Container.Item(bag, slot) then free = free + 1 end end
	return free
end

-- free, total slots of the bags 0-5 (SPEC-23 §4: the "bags" column of My characters).
function Container.BagSpace()
	local free, total = 0, 0
	for _, bag in ipairs(Container.BAGS) do
		local slots = Container.Slots(bag)
		if slots > 0 then
			total = total + slots
			free = free + math.min(slots, Container.FreeSlots(bag))
		end
	end
	return free, total
end

-- free, total slots of some bags and how many of them had slots (#514: the free slots of the bank).
function Container.Space(bags)
	local free, total, used = 0, 0, 0
	for _, bag in ipairs(bags) do
		local slots = Container.Slots(bag)
		if slots > 0 then
			used = used + 1
			total = total + slots
			free = free + math.min(slots, Container.FreeSlots(bag))
		end
	end
	return free, total, used
end

-- { [itemID] = n } of some bags, and how many of them had slots.
function Container.Count(bags, into)
	local out, used = into or {}, 0
	for _, bag in ipairs(bags) do
		local slots = Container.Slots(bag)
		if slots > 0 then
			used = used + 1
			for slot = 1, slots do
				local id, n = Container.Item(bag, slot)
				if id then out[id] = (out[id] or 0) + n end
			end
		end
	end
	return out, used
end

---------------------------------------------------------------------------------------------------------------------
-- The mailbox (SPEC-17 §5.4; the globals are not described in the dump [verify], SPEC-10 R22)
---------------------------------------------------------------------------------------------------------------------
local Mail = {}
Compat.Mail = Mail
Mail.ATTACHMENTS = 16   -- ATTACHMENTS_MAX_RECEIVE when the client has none

-- shown, total: the messages the inbox shows and the ones the server holds (total = shown when the client says one).
function Mail.Count()
	local v = all("GetInboxNumItems")
	if not v then return 0, 0 end
	local shown = num(v[1]) or 0
	return shown, num(v[2]) or shown
end

-- { cod, daysLeft, hasItem, money } of a message, or nil (money: copper attached to it).
function Mail.Header(i)
	local v = readable("GetInboxHeaderInfo", i)   -- packageIcon, stationeryIcon, sender, subject, money, CODAmount, daysLeft, hasItem...
	if not v then return nil end
	return { money = num(v[5]) or 0, cod = num(v[6]) or 0, daysLeft = num(v[7]), hasItem = v[8] ~= nil and v[8] ~= false and v[8] ~= 0 }
end

-- itemID, count of an attachment, or nil.
function Mail.Item(i, a)
	local v = readable("GetInboxItem", i, a)   -- name, itemID, texture, count, quality, canUse
	if not v then return nil end
	local id, n = num(v[2]), num(v[4])
	if not id then
		local link = first("GetInboxItemLink", i, a)
		id = str(link) and tonumber(link:match("item:(%d+)")) or nil
	end
	if id and n then return id, n end
	return nil
end

function Mail.MaxAttachments()
	return num(Resolve("ATTACHMENTS_MAX_RECEIVE")) or Mail.ATTACHMENTS
end

---------------------------------------------------------------------------------------------------------------------
-- The game's auction house, read only (Accord's own prices, SPEC-17 §5.7; ECO-01, ECO-06)
---------------------------------------------------------------------------------------------------------------------
-- C_AuctionHouse of the Forever dump (system AuctionHouse): the full scan (ReplicateItems, GetNumReplicateItems,
-- GetReplicateItemInfo) and the results the player already looks at (GetBrowseResults, GetNumCommoditySearchResults,
-- GetCommoditySearchResultInfo). Nothing here buys, bids, posts or cancels: those functions are never named.
local AuctionHouse = {}
Compat.AuctionHouse = AuctionHouse

-- Asks the server for the whole auction house (one per 15 minutes for every addon, while it is open): the state of the
-- call; REPLICATE_ITEM_LIST_UPDATE comes when the list is there. The refusal is silent [verify on Forever].
function AuctionHouse.Replicate()
	local _, state = first("C_AuctionHouse.ReplicateItems")
	return state
end

function AuctionHouse.NumReplicate()
	return num((first("C_AuctionHouse.GetNumReplicateItems"))) or 0
end

-- itemID, count, buyout (copper of the whole auction, 0 for a bid-only one), level and quality (nil when the client hides
-- them) of the replicate row `index` (0-based, as the game counts them [verify]), or nil. The row also carries the names
-- of the seller and of the highest bidder: they never leave this function (AH-08).
function AuctionHouse.ReplicateRow(index)
	local v = readable("C_AuctionHouse.GetReplicateItemInfo", index)
	if not v then return nil end
	local id, count, buyout = num(v[17]), num(v[3]), num(v[10])
	if not id or not count or not buyout then return nil end
	return id, count, buyout, num(v[6]), num(v[4])
end

-- Which house is open, asked at AUCTION_HOUSE_SHOW: "alliance", "horde", "neutral", or nil when it cannot be told, plus
-- what was read (for /accord debug). No call of the dump says it: the auctioneer is the unit "npc" of the interaction and
-- its faction is the house's; one that is there and has no faction is a goblin [verify, SPEC-32 §4, SPEC-10 R64].
function AuctionHouse.House()
	local there, state = first("UnitExists", "npc")
	if state ~= AVAILABLE then return nil, "UnitExists " .. tostring(state) end
	if not there then return nil, "no npc" end
	local tag, how = first("UnitFactionGroup", "npc")
	if how ~= AVAILABLE then return nil, "UnitFactionGroup " .. tostring(how) end
	if tag == "Alliance" then return "alliance", tag end
	if tag == "Horde" then return "horde", tag end
	if tag == nil or tag == "" or tag == "Neutral" then return "neutral", tag == "Neutral" and tag or "no faction" end
	return nil, "faction " .. tostring(tag)
end

-- The browse results: { { itemID, minPrice } } (minPrice in copper per unit [verify for items that are not
-- commodities]), an empty list when the client gives none.
function AuctionHouse.BrowseRows()
	local out = {}
	local list = first("C_AuctionHouse.GetBrowseResults")
	if type(list) ~= "table" then return out end
	for _, r in ipairs(list) do
		r = readableCopy(r)
		local key = r and r.itemKey or nil
		local id, price = type(key) == "table" and num(key.itemID) or nil, num(r and r.minPrice)
		if id and price then out[#out + 1] = { itemID = id, minPrice = price } end
	end
	return out
end

-- The lowest unit price among the commodity results of `itemID`, nil when there is none.
function AuctionHouse.CommodityLowest(itemID)
	if not num(itemID) then return nil end
	local n = num((first("C_AuctionHouse.GetNumCommoditySearchResults", itemID))) or 0
	local low
	for i = 1, min(n, 200) do
		local r = first("C_AuctionHouse.GetCommoditySearchResultInfo", itemID, i)
		local unit = type(r) == "table" and not IsSecret(r) and num(r.unitPrice) or nil
		if unit and unit > 0 and (low == nil or unit < low) then low = unit end
	end
	return low
end

---------------------------------------------------------------------------------------------------------------------
-- Chat restrictions (SPEC-02 §5)
---------------------------------------------------------------------------------------------------------------------
local Chat = {}
Compat.Chat = Chat

-- The addon restriction kinds of Enum.AddOnRestrictionType that matter (names as in the retail enum; one the client
-- does not have is skipped, not an error).
Compat.RESTRICTION_KINDS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map" }

-- true while the client blocks outgoing chat messages (the messages must wait in the queue).
function Chat.InChatLockdown()
	local v, state = first("C_ChatInfo.InChatMessagingLockdown")
	if state == AVAILABLE then return v and true or false end
	return state == RESTRICTED or state == ERROR   -- cannot tell: stay on the safe side
end

-- true when the addon is read only: outgoing addon chat messages are restricted.
function Chat.OutgoingAddonRestricted()
	local v, state = first("C_ChatInfo.AreOutgoingAddonChatMessagesRestricted")
	if state == AVAILABLE then return v and true or false end
	return state == RESTRICTED or state == ERROR
end

-- active, state for one kind ("Combat", ...). Missing enum or function: false, nil (nothing can be known and nothing
-- is restricted). An error or a secret state counts as active (safe side). Falls back to IsAddOnRestrictionActive.
function Chat.RestrictionActive(kind)
	local types = Resolve("Enum.AddOnRestrictionType")
	local value = type(types) == "table" and types[kind] or nil
	if value == nil then return false, nil end
	local state, callState = first("C_RestrictedActions.GetAddOnRestrictionState", value)
	if callState == AVAILABLE and type(state) == "number" then return state > 0, state end
	if callState == RESTRICTED or callState == ERROR then return true, nil end
	local active, activeState = first("C_RestrictedActions.IsAddOnRestrictionActive", value)
	if activeState == AVAILABLE then return active and true or false, nil end
	return activeState ~= MISSING, nil
end

-- The first active restriction kind, or nil.
function Chat.RestrictionAny()
	for _, kind in ipairs(Compat.RESTRICTION_KINDS) do
		if (Chat.RestrictionActive(kind)) then return kind end
	end
	return nil
end

-- Opens the chat box with a whisper to `name` and `text` typed in (the player reads it, changes it if they like and sends
-- it: the addon never sends a whisper). A name with a space (a Forever full name, SPEC-11 §6.6) cannot go through
-- "/w Name text" (the chat would read the second word as the text): it goes through ChatFrame_SendTellWithMessage /
-- ChatFrame_SendTell, which take the name whole [verify in game]; a plain name uses "/w" as before. false when the
-- name is not a plain character name, the text has a control character or is longer than a chat line (255), or the
-- client has none of these functions.
function Chat.OpenWhisper(name, text)
	if not Compat.PlainName(name) then return false end
	if text ~= nil and (type(text) ~= "string" or text:find("%c")) then return false end
	local line = "/w " .. name .. " " .. (text or "")
	if #line > 255 then return false end
	if name:find("%s") then
		local _, state = first("ChatFrame_SendTellWithMessage", name, text or "")
		if state == AVAILABLE then return true end
		if text == nil or text == "" then
			_, state = first("ChatFrame_SendTell", name)
			return state == AVAILABLE
		end
		return false
	end
	local _, state = first("ChatFrame_OpenChat", line)
	return state == AVAILABLE
end

-- Adds text AFTER the message of a chat event (#497, SPEC-05 §5; ChatFrame_AddMessageEventFilter, in the dump). `suffix`
-- is called as suffix(text, author, guid) with the message, the sender and the sender's GUID (argument 12), each only
-- when the client lets an addon read it (a secret value is never looked at: the line is left as it is), and answers the
-- text to add or nil. The filter never drops a message, never changes the sender, the player link or one letter of the
-- message: it returns the same arguments with the added text at the end. A failing `suffix` leaves the line untouched.
-- true when the client took the filter, false when it has none.
function Chat.AddSuffixFilter(event, suffix)
	local add = Resolve("ChatFrame_AddMessageEventFilter")
	if type(add) ~= "function" or type(event) ~= "string" or type(suffix) ~= "function" then return false end
	local function filter(_, _, ...)
		local text = ...
		if type(text) ~= "string" or IsSecret(text) then return false end
		local author, guid = select(2, ...), select(12, ...)
		if IsSecret(author) then author = nil end
		if IsSecret(guid) then guid = nil end
		local ok, extra = pcall(suffix, text, author, guid)
		if not ok or type(extra) ~= "string" or extra == "" or IsSecret(extra) then return false end
		return false, text .. extra, select(2, ...)
	end
	return (pcall(add, event, filter)) and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- The player's own wear and buffs (the pre-pull check, #516, SPEC-13 §12): read only, and only the unit "player"
---------------------------------------------------------------------------------------------------------------------
local Gear = {}
Compat.Gear = Gear
Gear.SLOTS = 19

-- The lowest durability of what the character wears, as a whole percent (0-100, rounded down), and how many slots could
-- be read; nil, 0 when none could. GetInventoryItemDurability is a global of the dump with no signature: the game's own
-- character window gives (current, maximum) and nil for a slot that does not wear out [verify on Forever]. A secret
-- value is not read.
function Gear.Lowest()
	local lowest, read = nil, 0
	for slot = 1, Gear.SLOTS do
		local values = readable("GetInventoryItemDurability", slot)
		local current, maximum = values and num(values[1]), values and num(values[2])
		if current and maximum and maximum > 0 then
			read = read + 1
			local pct = floor(min(current, maximum) * 100 / maximum)
			if lowest == nil or pct < lowest then lowest = pct end
		end
	end
	return lowest, read
end

local Auras = {}
Compat.Auras = Auras
Auras.MAX = 64

-- The helpful auras of the player: a list of { id = spellId, left = seconds that remain, or nil when it has no end } and
-- how many could not be read; or nil and why: "secret" (the client hides aura data now: C_Secrets.ShouldAurasBeSecret,
-- or a call refused), "missing" (no C_UnitAuras.GetAuraDataByIndex) or "error". Never a name: the spell id is the
-- same in every language. The dump documents C_UnitAuras.GetAuraDataByIndex(unit, index, filter) -> AuraData.
function Auras.Player()
	local hidden, state = first("C_Secrets.ShouldAurasBeSecret")
	if state == AVAILABLE and hidden == true then return nil, "secret" end
	local fn = Resolve("C_UnitAuras.GetAuraDataByIndex")
	if type(fn) ~= "function" then return nil, "missing" end
	local out, unread, now = {}, 0, Compat.Now()
	for i = 1, Auras.MAX do
		local st, _, _, values = run(fn, "player", i, "HELPFUL")
		if st == RESTRICTED then return nil, "secret" end
		if st ~= AVAILABLE then return nil, "error" end
		local aura = values[1]
		if aura == nil then break end
		local copy = readableCopy(aura)
		local id = copy and num(copy.spellId)
		if id then
			local ends = num(copy.expirationTime)
			out[#out + 1] = { id = floor(id), left = ends and ends > 0 and math.max(0, ends - now) or nil }
		else
			unread = unread + 1
		end
	end
	return out, nil, unread
end

---------------------------------------------------------------------------------------------------------------------
-- Other players' units and the inspect (the discovery of M20.4, SPEC-25 §6.4, §7, §8)
---------------------------------------------------------------------------------------------------------------------
local Unit = {}
Compat.Unit = Unit

-- What the game says of a unit token that is another PLAYER, or nil (no unit, not a player, the player themself, or a
-- name the client hides): { unit, guid, name, faction, guild }. `name` is the whole spelling a whisper needs: the two
-- results of UnitFullName joined with a hyphen (on WoW Forever the second is the SURNAME, elsewhere the realm, which a
-- unit of the player's realm leaves out), never a first name cut from a full name. `guild` is GetGuildInfo(unit) (in the
-- dump), nil when the game gives none.
function Unit.Player(unit)
	if type(unit) ~= "string" or unit == "" or not (first("UnitExists", unit)) or not (first("UnitIsPlayer", unit)) then
		return nil
	end
	if (first("UnitIsUnit", unit, "player")) then return nil end
	local full = readable("UnitFullName", unit)
	local name = full and str(full[1]) or nil
	if name and full and str(full[2]) then name = name .. "-" .. full[2] end
	if not name then
		local values = readable("UnitName", unit)
		name = values and str(values[1]) or nil
		if name and values and str(values[2]) then name = name .. "-" .. values[2] end
	end
	if not name or not Compat.PlainName(name) then return nil end
	local faction = first("UnitFactionGroup", unit)
	if faction ~= "Horde" and faction ~= "Alliance" then faction = nil end
	return { unit = unit, guid = str((first("UnitGUID", unit))), name = name, faction = faction,
		guild = str((first("GetGuildInfo", unit))) }
end

-- The guild of an inspected unit: C_PaperDollInfo.GetInspectGuildInfo (in the dump, PaperDollInfo; the global of older
-- clients as a fallback) -> { points, members, name, realm }, nil when the game gives nothing [verify on Forever for a
-- player of another guild, SPEC-25 §14].
function Unit.InspectGuild(unit)
	for _, path in ipairs({ "C_PaperDollInfo.GetInspectGuildInfo", "GetInspectGuildInfo" }) do
		local values, _, state = all(path, unit)
		if state == AVAILABLE and values then
			local members = num(values[2])
			if members or str(values[3]) then
				return { points = num(values[1]), members = members, name = str(values[3]), realm = str(values[4]) }
			end
			return nil
		end
	end
	return nil
end

function Unit.IsSelf(unit) return type(unit) == "string" and (first("UnitIsUnit", unit, "player")) and true or false end
function Unit.CanInspect(unit) return (first("CanInspect", unit)) and true or false end
function Unit.NotifyInspect(unit) local _, state = first("NotifyInspect", unit) return state == AVAILABLE end
function Unit.ClearInspect() local _, state = first("ClearInspectPlayer") return state == AVAILABLE end
-- true while the game's own inspect window is open (Blizzard_InspectUI): Accord then starts no inspect of its own.
function Unit.InspectOpen()
	local frame = Resolve("InspectFrame")
	if type(frame) ~= "table" or type(frame.IsShown) ~= "function" then return false end
	local ok, shown = pcall(frame.IsShown, frame)
	return ok and shown and true or false
end

-- The modern menu system (Blizzard_Menu): Menu.ModifyMenu(tag, fn(owner, rootDescription, contextData)). The dump has no
-- `Menu` table (SPEC-25 §8, R47): an addon of Blizzard loads it, so it is looked up on every call [verify on Forever].
local Menus = {}
Compat.Menu = Menus
function Menus.Available()
	local fn = Resolve("Menu.ModifyMenu")
	return type(fn) == "function"
end
-- Adds `fn` to the menu `tag`; true when the game took it.
function Menus.Modify(tag, fn)
	local modify = Resolve("Menu.ModifyMenu")
	if type(modify) ~= "function" or type(tag) ~= "string" or type(fn) ~= "function" then return false end
	return (pcall(modify, tag, fn)) and true or false
end

-- A millisecond clock for the costs /accord debug shows; nil when the function is missing.
function Compat.Millis()
	return type(debugprofilestop) == "function" and debugprofilestop() or nil
end

-- true while the player is in combat lockdown (UI changes are blocked); false when the function is missing.
function Compat.InCombat()
	return (first("InCombatLockdown")) and true or false
end

---------------------------------------------------------------------------------------------------------------------
-- Protected actions (review M-03, issue #455)
---------------------------------------------------------------------------------------------------------------------
-- A protected function the client refuses to an addon raises no error: the call does nothing and the client fires
-- ADDON_ACTION_BLOCKED (or ADDON_ACTION_FORBIDDEN) with the addon's name and the function (both in the Forever dump,
-- C_RestrictedActions, payload isTainted and function). Compat has the one handler of both events:
--   Compat.Protected(path or function, ...) runs the call like Compat.Call and answers RESTRICTED when the client refused
--     it while it ran, so a caller never counts a refused invite, craft, listing or calendar call as done;
--   Compat.OnBlocked(listener) lets a module hear a refusal that comes after the call (the crafting tracker, the game
--     finder, the calendar): listener(addon, fn, event), only for Accord's own refusals.
-- Which calls Forever protects is [verify in game]: C_GuildInfo.Invite, C_PartyInfo.InviteUnit, C_LFGList.CreateListing
-- and RemoveListing, C_TradeSkillUI.CraftRecipe, C_Calendar.AddEvent, EventInvite, EventSetInviteStatus and the answers.
Compat.BLOCKED_EVENTS = { "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local blocked = { listeners = {}, calling = nil, count = 0, last = nil }

-- The handler of both events. true when the refusal was Accord's.
function Compat.ActionBlocked(event, addon, fn)
	if IsSecret(addon) or addon ~= ADDON_NAME then return false end
	fn = fn ~= nil and not IsSecret(fn) and tostring(fn) or nil
	blocked.count = blocked.count + 1
	blocked.last = { event = event, fn = fn, at = Compat.Now() }
	if blocked.calling then blocked.calling.refused = fn or true end
	for _, listener in ipairs(blocked.listeners) do pcall(listener, addon, fn, event) end
	return true
end

function Compat.OnBlocked(listener)
	if type(listener) == "function" then blocked.listeners[#blocked.listeners + 1] = listener end
end

-- The latest refusal { event, fn, at } and how many there were since the login (for /accord debug).
function Compat.LastBlocked() return blocked.last, blocked.count end

-- Runs a protected call (a path in the global table or a function). Returns state, values... as Compat.Call; RESTRICTED
-- (and nothing else) when the client refused it during the call.
function Compat.Protected(fn, ...)
	local outer, call = blocked.calling, {}
	blocked.calling = call
	local state, _, count, values = run(type(fn) == "string" and Resolve(fn) or fn, ...)
	blocked.calling = outer
	if call.refused then
		if outer then outer.refused = call.refused end
		return RESTRICTED
	end
	return state, unpack(values, 1, count)
end

do
	local make = Resolve("CreateFrame")
	local ok, frame = false, nil
	if type(make) == "function" then ok, frame = pcall(make, "Frame") end
	if ok and type(frame) == "table" then
		for _, event in ipairs(Compat.BLOCKED_EVENTS) do pcall(frame.RegisterEvent, frame, event) end
		pcall(frame.RegisterEvent, frame, "PLAYER_ENTERING_WORLD")   -- Player.NoRealms
		pcall(frame.SetScript, frame, "OnEvent", function(_, event, addon, fn)
			if event == "PLAYER_ENTERING_WORLD" then inWorld = true return end
			Compat.ActionBlocked(event, addon, fn)
		end)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The outputs of the notices (SPEC-13 §3.4)
---------------------------------------------------------------------------------------------------------------------
-- A line in the default chat frame; print() when the client has none.
function Compat.ChatLine(text)
	local frame = Resolve("DEFAULT_CHAT_FRAME")
	if type(frame) == "table" and type(frame.AddMessage) == "function" and pcall(frame.AddMessage, frame, text) then return true end
	print(text)
	return false
end

-- One sound of the game per level of notice, by the name of its SOUNDKIT constant [verify which exist on Forever]; no
-- number is written here, so a client without the constant is silent.
Compat.Sound = { KITS = { alert = { "RAID_WARNING", "TELL_MESSAGE" }, normal = { "TELL_MESSAGE" } } }
function Compat.Sound.Play(level)
	local kit = Resolve("SOUNDKIT")
	if type(kit) ~= "table" then return false end
	for _, name in ipairs(Compat.Sound.KITS[level] or {}) do
		if type(kit[name]) == "number" then
			local _, state = first("PlaySound", kit[name])
			return state == AVAILABLE
		end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Time and encoding
---------------------------------------------------------------------------------------------------------------------
function Compat.ServerTime()
	local v = first("GetServerTime")
	if type(v) == "number" then return v end
	return time()
end

-- The realm's calendar day as a number YYYYMMDD (C_DateAndTime.GetCurrentCalendarTime is the server's own calendar
-- [verify]); the UTC date of the server time when the client does not say. SPEC-03 §4: co-play is kept per day.
function Compat.ServerDay()
	local t = first("C_DateAndTime.GetCurrentCalendarTime")
	if type(t) == "table" and num(t.year) and num(t.month) and num(t.monthDay) then
		return t.year * 10000 + t.month * 100 + t.monthDay
	end
	return tonumber(date("!%Y%m%d", Compat.ServerTime()))
end

---------------------------------------------------------------------------------------------------------------------
-- Time played (M19.12; SPEC-23 §2.9, SPEC-10 Q188)
---------------------------------------------------------------------------------------------------------------------
Compat.Played = { EVENT = "TIME_PLAYED_MSG", WINDOWS = 10 }

-- Asks the game for the time played; the answer comes as TIME_PLAYED_MSG. false when the function is missing.
function Compat.Played.Request()
	local _, state = first("RequestTimePlayed")
	return state == AVAILABLE
end

-- Takes TIME_PLAYED_MSG away from the chat windows that listen to it, so the answer prints nothing, and returns the
-- function that gives it back (safe to call twice). The game's own print function is never replaced (taint).
-- [verify in game: that ChatFrame1..NUM_CHAT_WINDOWS are registered for the event]
function Compat.Played.Mute()
	local muted = {}
	local n = Resolve("NUM_CHAT_WINDOWS")
	if type(n) ~= "number" then n = Compat.Played.WINDOWS end
	for i = 1, n do
		local frame = Resolve("ChatFrame" .. i)
		if type(frame) == "table" then
			local ok, listens = pcall(function() return frame:IsEventRegistered(Compat.Played.EVENT) end)
			if ok and listens and pcall(function() frame:UnregisterEvent(Compat.Played.EVENT) end) then
				muted[#muted + 1] = frame
			end
		end
	end
	return function()
		for _, frame in ipairs(muted) do
			pcall(function() frame:RegisterEvent(Compat.Played.EVENT) end)
		end
		muted = {}
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Collections: mounts, pets and toys (issue #526; SPEC-23 §2.13, SPEC-10 Q356-Q360)
---------------------------------------------------------------------------------------------------------------------
-- The only place that asks the game for the journals. Read only: no filter is set, nothing is summoned or marked a
-- favourite. A call that is missing, restricted or in error reads nothing (nil), never an error. The order of the values
-- of C_PetJournal.GetPetInfoByPetID, C_ToyBox.GetToyInfo and GetCompanionInfo is the retail one: [verify] on Forever,
-- the dump names them without a signature.
Compat.Collections = { KINDS = { "mounts", "pets", "toys" }, MAX = 2000, SCAN_MAX = 6000 }
local Coll = Compat.Collections

local function isId(v) return type(v) == "number" and v == v and v > 0 and v == floor(v) end
local function callable(path) return type(Resolve(path)) == "function" end
local function text(v) return type(v) == "string" and v ~= "" and v or nil end
local function fileId(v) return type(v) == "number" and v == v and v > 0 and v or nil end

-- "journal", "companion" or nil: which calls can answer for the kind in this client right now.
function Coll.Source(kind)
	if kind == "mounts" then
		if callable("C_MountJournal.GetMountIDs") and callable("C_MountJournal.GetMountInfoByID") then return "journal" end
	elseif kind == "pets" then
		if callable("C_PetJournal.GetOwnedPetIDs") and callable("C_PetJournal.GetPetInfoByPetID") then return "journal" end
	elseif kind == "toys" then
		if callable("C_ToyBox.GetNumToys") and callable("C_ToyBox.GetToyFromIndex") and callable("C_ToyBox.GetToyInfo")
			and callable("PlayerHasToy") then
			return "journal"
		end
		return nil
	else
		return nil
	end
	if callable("GetNumCompanions") and callable("GetCompanionInfo") then return "companion" end   -- Q360
	return nil
end

function Coll.Has(kind) return Coll.Source(kind) ~= nil end

-- The old calls: GetNumCompanions("MOUNT" or "CRITTER") and GetCompanionInfo(type, index) -> creatureID, name, spellID, icon.
local function readCompanions(kind)
	local type_ = kind == "mounts" and "MOUNT" or "CRITTER"
	local n = first("GetNumCompanions", type_)
	if type(n) ~= "number" or n < 1 then return nil end
	local list, seen = {}, {}
	for i = 1, min(floor(n), Coll.SCAN_MAX) do
		local v = readable("GetCompanionInfo", type_, i)
		local id = v and (isId(v[3]) and v[3] or isId(v[1]) and v[1]) or nil
		if id and not seen[id] and #list < Coll.MAX then
			seen[id] = true
			list[#list + 1] = { id = id, name = text(v[2]), icon = fileId(v[4]) }
		end
	end
	if #list == 0 then return nil end
	return { src = "companion", list = list }
end

-- GetMountInfoByID -> name, spellID, icon, isActive, isUsable, sourceType, isFavorite, isFactionSpecific, faction,
-- shouldHideOnChar, isCollected, mountID. The total is the mounts this character can see, plus any it has.
local function readMounts()
	local ids = Readable(first("C_MountJournal.GetMountIDs"))
	if type(ids) ~= "table" then return nil end
	local list, total, scanned = {}, 0, 0
	for _, id in ipairs(ids) do
		scanned = scanned + 1
		if scanned > Coll.SCAN_MAX then break end
		if isId(id) then
			local v = readable("C_MountJournal.GetMountInfoByID", id)
			if v then
				local collected = v[11] == true
				if v[10] ~= true or collected then total = total + 1 end
				if collected and #list < Coll.MAX then list[#list + 1] = { id = id, name = text(v[1]), icon = fileId(v[3]) } end
			end
		end
	end
	if total == 0 then return nil end   -- the journal is not filled yet: no answer, not "none" (Q356)
	return { src = "journal", list = list, total = total }
end

-- GetOwnedPetIDs -> the pets' ids; GetPetInfoByPetID(id) -> speciesID, customName, level, xp, maxXp, displayID,
-- isFavorite, name, icon, ... Each species once, no total (Q359).
local function readPets()
	local ids = Readable(first("C_PetJournal.GetOwnedPetIDs"))
	if type(ids) ~= "table" then return nil end
	local list, seen, scanned = {}, {}, 0
	for _, guid in ipairs(ids) do
		scanned = scanned + 1
		if scanned > Coll.SCAN_MAX then break end
		local v = readable("C_PetJournal.GetPetInfoByPetID", guid)
		local species = v and v[1]
		if isId(species) and not seen[species] and #list < Coll.MAX then
			seen[species] = true
			list[#list + 1] = { id = species, name = text(v[8]), icon = fileId(v[9]) }
		end
	end
	if #list == 0 then return nil end
	return { src = "journal", list = list }
end

-- GetToyFromIndex(i) follows the toy box's filters (Q358); GetToyInfo(item) -> itemID, name, icon, ...
local function readToys()
	local n = first("C_ToyBox.GetNumToys")
	if type(n) ~= "number" or n < 1 then return nil end
	local list = {}
	for i = 1, min(floor(n), Coll.SCAN_MAX) do
		local id = first("C_ToyBox.GetToyFromIndex", i)
		if isId(id) and first("PlayerHasToy", id) == true and #list < Coll.MAX then
			local v = readable("C_ToyBox.GetToyInfo", id)
			list[#list + 1] = { id = id, name = v and text(v[2]) or nil, icon = v and fileId(v[3]) or nil }
		end
	end
	return { src = "journal", list = list, total = floor(n), filtered = first("C_ToyBoxInfo.IsUsingDefaultFilters") == false or nil }
end

-- One reading of a kind: { src = "journal" | "companion", list = { { id, name, icon } }, total = n or nil, filtered = true or nil },
-- or nil when the client cannot answer (a call missing, restricted, in error, or a journal not filled yet).
function Coll.Read(kind)
	local source = Coll.Source(kind)
	if not source then return nil end
	local result
	if source == "journal" then
		if kind == "mounts" then result = readMounts() elseif kind == "pets" then result = readPets() else result = readToys() end
	end
	if not result and kind ~= "toys" and callable("GetNumCompanions") and callable("GetCompanionInfo") then
		result = readCompanions(kind)
	end
	return result
end

-- The hour (0-23) of the player's computer, for the quiet hours (SPEC-13 §4); nil when date() gives no table.
function Compat.LocalHour()
	local t = date("*t")
	return type(t) == "table" and num(t.hour) or nil
end

-- Monotonic seconds with sub-second precision (GetTime); the wall clock when the client function is missing.
function Compat.Now()
	local v = first("GetTime")
	if type(v) == "number" then return v end
	return time()
end

-- C_Timer wrappers. After(seconds, fn) -> true when scheduled. NewTicker(seconds, fn) -> handle with :Cancel(), or nil
-- when timers are not available (the caller must cope: no timer, no sending).
-- Every timer of Accord is timed in /accord debug under the line that set it, and does nothing while the overload
-- guard has paused Accord (Core/Perf.lua), but for light work. Level 4: Perf.Caller, this function, the wrapper below, its caller.
local function timed(fn, level, light) return ns.Perf and ns.Perf.Wrap("timer", ns.Perf.Caller(level or 4), fn, light and ns.Perf.LIGHT) or fn end

function Compat.After(seconds, fn)
	local state = Compat.Call("C_Timer.After", seconds, timed(fn))
	return state == AVAILABLE
end

-- A timer or ticker of the client behind a handle of Accord's own (fix of 2026-12-05). The client's handle is NOT a
-- Lua table on WoW Forever (the dump calls it a `cbObject`): the check `type(handle) == "table"` gave nil for a timer
-- that was running, so nobody could cancel it and every caller that kept "the ticker" made a new one each time. The
-- send queue did that at every pass: 113493 passes in 53 seconds in the owner's report, the game at 2 fps.
-- So the handle returned is always this table: Cancel marks it and the callback then does nothing, whatever the
-- client's own handle is and whether or not it can be cancelled; the client's Cancel is called too when it has one.
local function clientTimer(path, seconds, fn, light)
	local handle = { cancelled = false }
	local function guarded(...)
		if handle.cancelled then return end
		return fn(...)
	end
	local state, native = Compat.Call(path, seconds, timed(guarded, 5, light))   -- level 5: the caller of NewTimer / NewTicker
	if state ~= AVAILABLE then return nil end
	function handle:Cancel()
		if self.cancelled then return end
		self.cancelled = true
		if native ~= nil then pcall(function() native:Cancel() end) end
	end
	function handle:IsCancelled() return self.cancelled end
	return handle
end

-- C_Timer.NewTimer(seconds, fn) -> a handle with :Cancel(), or nil when the client has no timers. `light`: Perf.LIGHT.
function Compat.NewTimer(seconds, fn, light)
	if type(fn) ~= "function" then return nil end
	local handle = clientTimer("C_Timer.NewTimer", seconds, fn, light)   -- not a tail call: the label counts the levels
	return handle
end

function Compat.NewTicker(seconds, fn, light)
	if type(fn) ~= "function" then return nil end
	local handle = clientTimer("C_Timer.NewTicker", seconds, fn, light)   -- not a tail call: the label counts the levels
	return handle
end

local function enum(name, key)
	local t = Resolve("Enum." .. name)
	return type(t) == "table" and t[key] or nil
end

-- Encoding wrappers: value, or nil plus an error text (never raise).
local function encoding(path, ...)
	local state, detail, _, values = run(Resolve("C_EncodingUtil." .. path), ...)
	if state == AVAILABLE and values[1] ~= nil then return values[1] end
	return nil, state == AVAILABLE and "no result" or (state .. (detail and (": " .. detail) or ""))
end

Compat.CBOR = {
	Encode = function(value) return encoding("SerializeCBOR", value) end,
	Decode = function(text) return encoding("DeserializeCBOR", text) end,
}
Compat.Compress = {
	Deflate = function(text) return encoding("CompressString", text, enum("CompressionMethod", "Deflate"), enum("CompressionLevel", "Default")) end,
	Inflate = function(text) return encoding("DecompressString", text, enum("CompressionMethod", "Deflate")) end,
	-- zlib (RFC 1950, with its header): the custom guild logo's code, written by the web converter (Data/GuildLogo.lua)
	DeflateZlib = function(text) return encoding("CompressString", text, enum("CompressionMethod", "Zlib"), enum("CompressionLevel", "OptimizeForSize")) end,
	InflateZlib = function(text) return encoding("DecompressString", text, enum("CompressionMethod", "Zlib")) end,
}
Compat.Base64 = {
	Encode = function(text) return encoding("EncodeBase64", text) end,
	Decode = function(text) return encoding("DecodeBase64", text) end,
}

---------------------------------------------------------------------------------------------------------------------
-- The addon's own memory (M6.3)
---------------------------------------------------------------------------------------------------------------------
-- The Lua memory the game attributes to this addon, in KB, or nil when the client has no such call. UpdateAddOnMemoryUsage
-- walks every installed addon, so this is called only on request (/accord debug), never in a loop. The figure includes
-- the embedded libraries and the SavedVariables tables. Both functions are in the Forever dump.
Compat.Addon = {}
function Compat.Addon.MemoryKB(name)
	run(Resolve("UpdateAddOnMemoryUsage"))
	local kb = first("GetAddOnMemoryUsage", name or ADDON_NAME)
	if type(kb) == "number" and kb >= 0 then return kb end
	return nil
end

-- Another addon, by its folder name (M10.2, ADR 0022): { exists, loaded, enabled, version } read with C_AddOns, which is
-- in the Forever dump. Only reads: nothing of the other addon is ever changed, loaded or called. `exists` is nil when the
-- client cannot tell (DoesAddOnExist missing), `enabled` nil when GetAddOnEnableState is missing; a loaded addon exists
-- and is enabled. The version is the TOC's `## Version`, nil when the addon does not exist or has none.
function Compat.Addon.State(name)
	local out = { name = name, loaded = false }
	if type(name) ~= "string" or name == "" then return out end
	local loaded = first("C_AddOns.IsAddOnLoaded", name)
	if loaded == nil then loaded = first("IsAddOnLoaded", name) end
	out.loaded = loaded == true or loaded == 1
	local exists = first("C_AddOns.DoesAddOnExist", name)
	if type(exists) == "boolean" then out.exists = exists end
	if out.loaded then out.exists = true end
	local character = (first("UnitName", "player"))
	local enable = first("C_AddOns.GetAddOnEnableState", name, character)
	if type(enable) == "number" then out.enabled = enable > 0 end
	if out.loaded then out.enabled = true end
	if out.exists ~= false then
		local version = first("C_AddOns.GetAddOnMetadata", name, "Version")
		if type(version) == "string" and version ~= "" and #version <= 40 then out.version = version end
	end
	return out
end

-- The loaded addons of this character (M9.9, SPEC-13 CEN-02): { { name = folder, title, version, security }, ... } sorted
-- by folder, with the same calls and rules as Compat.Addon.State; nil when the client cannot list them (feature
-- detection: C_AddOns.GetNumAddOns, GetAddOnInfo and IsAddOnLoaded). Loaded is the second value of IsAddOnLoaded
-- (`loaded`, not only "loading"). Only reads; a secret value is left out.
Compat.Addon.MAX_LISTED = 1000
function Compat.Addon.Loaded()
	if type(Resolve("C_AddOns.GetAddOnInfo")) ~= "function" or type(Resolve("C_AddOns.IsAddOnLoaded")) ~= "function" then
		return nil
	end
	local count = first("C_AddOns.GetNumAddOns")
	if type(count) ~= "number" then return nil end
	local out = {}
	for i = 1, min(count, Compat.Addon.MAX_LISTED) do
		local state = all("C_AddOns.IsAddOnLoaded", i)
		local loaded = state and state[2]
		if state and loaded == nil then loaded = state[1] end   -- a client that gives one value only
		if loaded == true or loaded == 1 then
			local info = readable("C_AddOns.GetAddOnInfo", i)
			local name = info and info[1]
			if type(name) == "string" and name ~= "" then
				local version = first("C_AddOns.GetAddOnMetadata", name, "Version")
				if type(version) ~= "string" or version == "" or #version > 40 then version = nil end
				out[#out + 1] = { name = name, title = type(info[2]) == "string" and info[2] or nil,
					security = type(info[6]) == "string" and info[6] or nil, version = version }
			end
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- Accord's own version as the TOC says it (`## Version`), nil when the client does not give it: each caller chooses
-- what to show without one.
function Compat.AddonVersion()
	local version = first("C_AddOns.GetAddOnMetadata", ADDON_NAME, "Version")
	if type(version) == "string" then return version end
	return nil
end

-- Whether the client has a texture atlas of this name (C_Texture.GetAtlasInfo) [verify].
function Compat.HasAtlas(name)
	return type(name) == "string" and type(first("C_Texture.GetAtlasInfo", name)) == "table"
end

-- The name of a game specialization id ("Holy"), or nil when the client does not know it (GetSpecializationInfoByID, a
-- global of the Forever dump; its second result is the name).
function Compat.SpecName(specID)
	if type(specID) ~= "number" then return nil end
	local values = all("GetSpecializationInfoByID", specID)
	local name = values and values[2]
	if type(name) == "string" and name ~= "" then return name end
	return nil
end

-- The function of a slash command another addon registered ("/fdcp"), or nil: SlashCmdList and the SLASH_<KEY><n>
-- globals, as the chat frame resolves a typed command (AceConsole's key "ACECONSOLE_<NAME>" is looked at first). M11.7
-- runs it only on a click of the player, as typing the command would.
function Compat.SlashHandler(command)
	if type(command) ~= "string" or command == "" then return nil end
	local list = Resolve("SlashCmdList")
	if type(list) ~= "table" then return nil end
	command = command:lower()
	local function matches(key)
		for i = 1, 9 do
			local v = Resolve("SLASH_" .. key .. i)
			if type(v) ~= "string" then return false end
			if v:lower() == command then return true end
		end
		return false
	end
	local ace = "ACECONSOLE_" .. command:sub(2):upper()
	if type(list[ace]) == "function" and matches(ace) then return list[ace] end
	for key, fn in pairs(list) do
		if type(key) == "string" and type(fn) == "function" and matches(key) then return fn end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The character's own quest log (M16.2, SPEC-20 §3.1). Read only: Accord never accepts, abandons, shares, watches or
-- un-watches a quest and never expands or collapses a header (QST-06), so none of those calls is here.
-- Every C_QuestLog name below is in the Forever dump (checked 2026-11-29, Forever 1.60.1 build 70170): GetNumQuestLogEntries,
-- GetInfo (the QuestInfo structure), GetMaxNumQuests, IsEliteQuest, GetQuestTagInfo (isElite), GetSuggestedGroupSize,
-- ReadyForTurnIn, IsComplete, IsFailed, GetHeaderIndexForQuest, IsOnQuest, GetTitleForQuestID, GetQuestDifficultyLevel, GetLogIndexForQuestID,
-- RequestLoadQuestByID (M16.3, with the event QUEST_DATA_LOAD_RESULT);
-- so are GetLocale and the events QUEST_ACCEPTED, QUEST_REMOVED, QUEST_TURNED_IN, QUEST_LOG_UPDATE and
-- UNIT_QUEST_LOG_CHANGED. How Forever fills them (level, suggestedGroup, frequency, isHidden, isInternalOnly, the
-- collapsed headers, GetMaxNumQuests) is [verify] in M16.6 (SPEC-20 §14, R32).
---------------------------------------------------------------------------------------------------------------------
local Quest = {}
Compat.Quest = Quest

-- true when the client can list its quest log (C_QuestLog.GetNumQuestLogEntries and GetInfo).
function Quest.Available()
	return type(Resolve("C_QuestLog.GetNumQuestLogEntries")) == "function" and type(Resolve("C_QuestLog.GetInfo")) == "function"
end

-- numShownEntries, numQuests (0, 0 when the client cannot tell).
function Quest.Counts()
	local values = all("C_QuestLog.GetNumQuestLogEntries")
	if not values then return 0, 0 end
	return num(values[1]) or 0, num(values[2]) or 0
end

local INFO_FIELDS = { "title", "questID", "level", "difficultyLevel", "suggestedGroup", "frequency", "isHeader", "isHidden",
	"isInternalOnly", "isTask", "isBounty", "isCollapsed" }

-- One row of the log: a copy of the fields Accord reads from the QuestInfo structure, or nil.
function Quest.Info(index)
	local info = first("C_QuestLog.GetInfo", index)
	if type(info) ~= "table" or IsSecret(info) then return nil end
	local out = {}
	for _, k in ipairs(INFO_FIELDS) do
		local ok, v = pcall(function() return info[k] end)
		if ok and not IsSecret(v) then out[k] = v end   -- a secret field is left out: "not known", never compared
	end
	return out
end

function Quest.MaxQuests() return num((first("C_QuestLog.GetMaxNumQuests"))) end

-- true when the quest is elite: IsEliteQuest, else the `isElite` of GetQuestTagInfo.
function Quest.IsElite(id)
	local elite = first("C_QuestLog.IsEliteQuest", id)
	if elite == true then return true end
	local tag = first("C_QuestLog.GetQuestTagInfo", id)
	return type(tag) == "table" and not IsSecret(tag) and Readable(tag.isElite) == true
end

function Quest.GroupSize(id) return num((first("C_QuestLog.GetSuggestedGroupSize", id))) end

-- Ready to turn in: ReadyForTurnIn, else IsComplete.
function Quest.Ready(id)
	if first("C_QuestLog.ReadyForTurnIn", id) == true then return true end
	return first("C_QuestLog.IsComplete", id) == true
end

function Quest.Failed(id) return first("C_QuestLog.IsFailed", id) == true end
function Quest.HeaderIndex(id) return num((first("C_QuestLog.GetHeaderIndexForQuest", id))) end
function Quest.IsOnQuest(id) return first("C_QuestLog.IsOnQuest", id) == true end
function Quest.Title(id) return str((first("C_QuestLog.GetTitleForQuestID", id))) end
function Quest.DifficultyLevel(id) return num((first("C_QuestLog.GetQuestDifficultyLevel", id))) end

-- The title in the own quest log (GetLogIndexForQuestID, then GetInfo), or nil (not in the log, or its row not listed).
function Quest.LogTitle(id)
	local index = num((first("C_QuestLog.GetLogIndexForQuestID", id)))
	if not index then return nil end
	local info = Quest.Info(index)
	if not info or info.isHeader or info.questID ~= id then return nil end
	return str(info.title)
end

-- Asks the server for a quest's data (the answer is QUEST_DATA_LOAD_RESULT). false when the client cannot (M16.3).
function Quest.RequestLoad(id)
	local _, state = first("C_QuestLog.RequestLoadQuestByID", id)
	return state == AVAILABLE
end

-- The client's language ("enUS", "itIT", ...), or nil.
function Quest.Locale()
	local l = first("GetLocale")
	return type(l) == "string" and l:find("^%a%a%a%a$") and l or nil
end

---------------------------------------------------------------------------------------------------------------------
-- The game calendar (M10.5, SPEC-14 §5)
---------------------------------------------------------------------------------------------------------------------
-- Every C_Calendar name below is in the Forever dump (checked 2026-11-25, Forever 1.60.1 build 70170), as are the
-- globals ToggleCalendar, Calendar_LoadUI and IsEncounterInProgress and C_InstanceEncounter.IsEncounterInProgress.
-- Whether the answer calls work from an addon (from a click) or are protected is [verify] (SPEC-14 §13).
local Cal = {}
Compat.Calendar = Cal

-- The values of Enum.CalendarStatus. The dump names the type but has NOT its values: these are the modern client's,
-- the same FDCP reads [verify in game, SPEC-14 §5.1]. This is the one place they are written; when the client has
-- Enum.CalendarStatus its values win (Cal.Status).
Compat.CALENDAR_STATUS = { Invited = 0, Available = 1, Declined = 2, Confirmed = 3, Out = 4, Standby = 5, Signedup = 6,
	NotSignedup = 7, Tentative = 8 }
-- The three answers Accord shows, as FDCP reduces them: yes, maybe, no; Invited and NotSignedup are no answer.
Compat.CALENDAR_ANSWER = { Available = "yes", Confirmed = "yes", Signedup = "yes", Standby = "maybe", Tentative = "maybe",
	Declined = "no", Out = "no" }
-- Enum.CalendarEventType.Raid of the modern client, also missing from the dump [verify].
Compat.CALENDAR_EVENT_RAID = 0

-- name -> value of the calendar statuses: the client's enum when it has one, else Compat.CALENDAR_STATUS.
function Cal.Status()
	local enum = Resolve("Enum.CalendarStatus")
	if type(enum) == "table" and type(enum.Available) == "number" then return enum end
	return Compat.CALENDAR_STATUS
end

-- "yes" | "maybe" | "no" for a status number, or nil (no answer, unknown or hidden).
function Cal.Answer(status)
	if type(status) ~= "number" then return nil end
	for name, value in pairs(Cal.Status()) do
		if value == status then return Compat.CALENDAR_ANSWER[name] end
	end
	return nil
end

-- True when the client has the calls Accord needs to read guild events and answer them.
function Cal.Has()
	for _, path in ipairs({ "C_Calendar.OpenCalendar", "C_Calendar.GetNumGuildEvents", "C_Calendar.GetGuildEventInfo",
		"C_Calendar.GetEventIndexInfo", "C_Calendar.OpenEvent", "C_Calendar.CloseEvent", "C_Calendar.GetEventInfo" }) do
		if type(Resolve(path)) ~= "function" then return false end
	end
	return true
end

-- Asks the server for the calendar (the answer is CALENDAR_UPDATE_EVENT_LIST). True when the call ran.
function Cal.Open()
	local state = Compat.Call("C_Calendar.OpenCalendar")
	return state == AVAILABLE
end

-- The guild events the client holds now: { { eventID, year, month, monthDay, hour, minute, eventType, title,
-- calendarType, inviteStatus } }. Hidden fields are nil; a row without an eventID is left out.
function Cal.GuildEvents()
	local out = {}
	local n = first("C_Calendar.GetNumGuildEvents")
	if type(n) ~= "number" then return out end
	for i = 1, min(n, 200) do
		local info = first("C_Calendar.GetGuildEventInfo", i)
		info = type(info) == "table" and readableCopy(info) or nil
		if info and type(info.eventID) == "number" then
			out[#out + 1] = { eventID = info.eventID, year = num(info.year), month = num(info.month), monthDay = num(info.monthDay),
				hour = num(info.hour), minute = num(info.minute), eventType = num(info.eventType), title = str(info.title),
				calendarType = str(info.calendarType), inviteStatus = num(info.inviteStatus) }
		end
	end
	return out
end

-- True while the game's calendar window is shown (Accord then never opens an event: there is one open event per client).
function Cal.FrameShown()
	local frame = Resolve("CalendarFrame")
	if type(frame) ~= "table" or type(frame.IsShown) ~= "function" then return false end
	local ok, shown = pcall(frame.IsShown, frame)
	return ok and shown and true or false
end

-- True while the client waits for the server on a calendar action; true also when it cannot tell (safe side).
function Cal.Pending()
	local v, state = first("C_Calendar.IsActionPending")
	if state == AVAILABLE then return v and true or false end
	return state ~= MISSING
end

-- Opens the event `eventID` as the client's open event. True when the client said so.
function Cal.OpenEvent(eventID)
	if type(eventID) ~= "number" then return false end
	local idx = first("C_Calendar.GetEventIndexInfo", eventID)
	idx = type(idx) == "table" and readableCopy(idx) or nil
	if not (idx and type(idx.offsetMonths) == "number" and type(idx.monthDay) == "number" and type(idx.eventIndex) == "number") then
		return false
	end
	local ok = first("C_Calendar.OpenEvent", idx.offsetMonths, idx.monthDay, idx.eventIndex)
	return ok == true
end

-- The open event: { title, calendarType, inviteStatus, inviteType, isLocked }, or nil.
function Cal.EventInfo()
	local info = first("C_Calendar.GetEventInfo")
	info = type(info) == "table" and readableCopy(info) or nil
	if not info then return nil end
	return { title = str(info.title), calendarType = str(info.calendarType), inviteStatus = num(info.inviteStatus),
		inviteType = num(info.inviteType), isLocked = info.isLocked == true }
end

-- The answers of the open event: { { name, guid, classFile, status, mine } }.
function Cal.Invites()
	local out = {}
	local n = first("C_Calendar.GetNumInvites")
	if type(n) ~= "number" then return out end
	for i = 1, min(n, 500) do
		local info = first("C_Calendar.EventGetInvite", i)
		info = type(info) == "table" and readableCopy(info) or nil
		if info then
			out[#out + 1] = { name = str(info.name), guid = str(info.guid), classFile = str(info.classFilename),
				status = num(info.inviteStatus), mine = info.inviteIsMine == true }
		end
	end
	return out
end

function Cal.CloseEvent()
	return (Compat.Call("C_Calendar.CloseEvent")) == AVAILABLE
end

-- The answer calls: "signup" EventSignUp (a guild sign-up event), "available" EventAvailable (an invite), "tentative",
-- "decline". Returns the state of the call ("available" when it ran).
local RESPOND = { signup = "C_Calendar.EventSignUp", available = "C_Calendar.EventAvailable",
	tentative = "C_Calendar.EventTentative", decline = "C_Calendar.EventDecline" }
function Cal.Respond(kind)
	local path = RESPOND[kind]
	if not path then return MISSING end
	return (Compat.Protected(path))
end

-- Opens the game's calendar window (the fallback when the client refuses an answer from an addon). True when it opened.
function Cal.ShowGame()
	if type(Resolve("ToggleCalendar")) ~= "function" then
		Compat.Call("Calendar_LoadUI")
	end
	if Cal.FrameShown() then return true end
	return (Compat.Call("ToggleCalendar")) == AVAILABLE
end

-- Writing into the game calendar (M10.6, SPEC-14 §6.5): only an officer's confirmed import of a Raid-Helper event.
-- Every name is in the Forever dump; whether the client lets an addon create an event, invite and write another member's
-- state (and from outside a click) is [verify] (SPEC-14 §13).
local CREATE = { "C_Calendar.CreateGuildSignUpEvent", "C_Calendar.EventSetTitle", "C_Calendar.EventSetDescription",
	"C_Calendar.EventSetDate", "C_Calendar.EventSetTime", "C_Calendar.EventSetType", "C_Calendar.AddEvent" }

-- True when the client has the calls to create a guild event and says this character may add one.
function Cal.CanCreate()
	for _, path in ipairs(CREATE) do
		if type(Resolve(path)) ~= "function" then return false end
	end
	local v, state = first("C_Calendar.CanAddEvent")
	if state == MISSING then return true end
	return v == true
end

-- Creates a guild sign-up event. e = { title, description, year, month, day, hour, minute }. True when every call ran.
function Cal.Create(e)
	local steps = { { CREATE[1] }, { CREATE[2], e.title }, { CREATE[3], e.description }, { CREATE[4], e.month, e.day, e.year },
		{ CREATE[5], e.hour, e.minute }, { CREATE[6], Compat.CALENDAR_EVENT_RAID }, { CREATE[7] } }
	for _, step in ipairs(steps) do
		if Compat.Protected(unpack(step)) ~= AVAILABLE then return false end
	end
	return true
end

-- True when the open event may be edited by this character (EventCanEdit).
function Cal.CanEdit() return first("C_Calendar.EventCanEdit") == true end

-- True when the client lets this character send invites to the open event.
function Cal.CanSendInvite()
	return type(Resolve("C_Calendar.EventInvite")) == "function" and first("C_Calendar.CanSendInvite") == true
end

-- Invites a character to the open event. True when the call ran.
function Cal.Invite(name) return (Compat.Protected("C_Calendar.EventInvite", name)) == AVAILABLE end

-- True when this officer may write the state `status` for the invite `index` of the open event: CanEditGuildEvent(),
-- EventCanEdit() and the state among EventGetStatusOptions(index); false when the client cannot tell.
function Cal.CanSetStatus(index, status)
	if type(Resolve("C_Calendar.EventSetInviteStatus")) ~= "function" then return false end
	if first("CanEditGuildEvent") ~= true or not Cal.CanEdit() then return false end
	local options = first("C_Calendar.EventGetStatusOptions", index)
	options = type(options) == "table" and readableCopy(options) or nil
	for _, option in ipairs(options or {}) do
		if type(option) == "table" and option.status == status then return true end
	end
	return false
end

function Cal.SetStatus(index, status) return (Compat.Protected("C_Calendar.EventSetInviteStatus", index, status)) == AVAILABLE end

-- The date and time of the realm's calendar now ({ year, month, day, hour, minute }), or nil
-- (C_DateAndTime.GetCurrentCalendarTime [verify]).
function Compat.RealmTime()
	local t = first("C_DateAndTime.GetCurrentCalendarTime")
	if type(t) == "table" and num(t.year) and num(t.month) and num(t.monthDay) and num(t.hour) and num(t.minute) then
		return { year = t.year, month = t.month, day = t.monthDay, hour = t.hour, minute = t.minute }
	end
	return nil
end

-- True while a boss encounter is in progress (SPEC-14 §10): C_InstanceEncounter.IsEncounterInProgress or the global;
-- Compat.encounter is the time (Compat.Now) of ENCOUNTER_START, cleared at ENCOUNTER_END and at a loading screen
-- (Net/Transport.lua). NET-04 (review 2026-12-02): the flag alone no longer outvotes the client: once the start is
-- ENCOUNTER_GRACE seconds old the client's answer decides (a "no" clears the flag), and without that API the flag ends
-- by itself after ENCOUNTER_MAX seconds, so a lost ENCOUNTER_END (who left the instance during the fight) cannot hold
-- the messages for the rest of the session.
Compat.ENCOUNTER_GRACE = 5
Compat.ENCOUNTER_MAX = 1800
function Compat.EncounterInProgress()
	local v, state = first("C_InstanceEncounter.IsEncounterInProgress")
	if state ~= AVAILABLE then v, state = first("IsEncounterInProgress") end
	local flag = Compat.encounter
	if flag then
		local age = type(flag) == "number" and Compat.Now() - flag or 0
		if age >= Compat.ENCOUNTER_MAX or (state == AVAILABLE and not v and age >= Compat.ENCOUNTER_GRACE) then
			Compat.encounter, flag = nil, nil
		end
	end
	if flag then return true end
	if state == AVAILABLE then return v and true or false end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Build, API probe and feature capabilities
---------------------------------------------------------------------------------------------------------------------
function Compat.BuildInfo()
	local values = all("GetBuildInfo") or {}
	return {
		version = tostring(values[1] or "?"), build = tostring(values[2] or "?"), interface = tonumber(values[4]) or 0,
		projectID = WOW_PROJECT_ID, isForever = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT,
	}
end

-- API definitions: { id, group, path, call = true to call it, args = {...}, restrictedWhenTrue, note, table }.
-- Functions with side effects (queries, friend requests) are only checked for existence.
local CAPS = {
	{ "guild.IsInGuild", "guild", "IsInGuild", call = true },
	{ "guild.GetGuildInfo", "guild", "GetGuildInfo", call = true, args = { "player" } },
	{ "guild.IsGuildLeader", "guild", "IsGuildLeader", call = true },
	{ "guild.IsGuildOfficer", "guild", "C_GuildInfo.IsGuildOfficer", call = true },
	{ "guild.CanGuildInvite", "guild", "CanGuildInvite", call = true },
	{ "guild.Invite", "guild", "C_GuildInfo.Invite", note = "[verify] protected: only from a click of the officer (M22.3, ADR 0023)" },
	{ "guild.GetNumGuildMembers", "guild", "GetNumGuildMembers", call = true },
	{ "guild.GetGuildRosterInfo", "guild", "GetGuildRosterInfo" },
	{ "guild.CanViewOfficerNote", "guild", "C_GuildInfo.CanViewOfficerNote", call = true },
	{ "guild.GetGuildRosterLastOnline", "guild", "GetGuildRosterLastOnline", note = "[verify] no signature in the dump" },
	{ "guild.GuildRoster", "guild", "C_GuildInfo.GuildRoster" },
	{ "guild.GuildControlGetRankFlags", "guild", "C_GuildInfo.GuildControlGetRankFlags" },
	{ "guild.GuildControlGetNumRanks", "guild", "GuildControlGetNumRanks", call = true },
	{ "guild.GuildControlGetRankName", "guild", "GuildControlGetRankName" },
	{ "guild.QueryGuildEventLog", "guild", "QueryGuildEventLog", note = "[verify] no signature in the dump" },
	{ "guild.GetNumGuildEvents", "guild", "GetNumGuildEvents", note = "[verify] no signature in the dump" },
	{ "guild.GetGuildEventInfo", "guild", "GetGuildEventInfo", note = "[verify] no signature in the dump" },
	{ "guild.CanGuildPromote", "guild", "CanGuildPromote", call = true, note = "[verify]" },
	{ "guild.CanGuildDemote", "guild", "CanGuildDemote", call = true, note = "[verify]" },
	{ "guild.CanGuildRemove", "guild", "CanGuildRemove", call = true, note = "[verify]" },
	{ "guild.CanEditPublicNote", "guild", "CanEditPublicNote", call = true, note = "[verify]" },
	{ "guild.CanEditOfficerNote", "guild", "C_GuildInfo.CanEditOfficerNote", call = true, note = "[verify]" },
	{ "guild.ToggleGuildFrame", "guild", "ToggleGuildFrame", note = "[verify]" },
	{ "guild.GetMOTD", "guild", "C_GuildInfo.GetMOTD", call = true, note = "[verify]" },
	{ "guild.GetGuildRosterMOTD", "guild", "GetGuildRosterMOTD", call = true, note = "[verify] the fallback" },
	{ "guild.GetInspectGuildInfo", "guild", "C_PaperDollInfo.GetInspectGuildInfo",
		note = "[verify] another guild's player, SPEC-25 §7 (M20.4)" },
	{ "player.MenuModifyMenu", "player", "Menu.ModifyMenu", note = "[verify] not in the dump; Blizzard_Menu (SPEC-25 §8, M20.4)" },
	{ "guild.GetGuildTabardInfo", "guild", "C_GuildInfo.GetGuildTabardInfo", call = true, args = { "player" },
		note = "[verify] the fields of GuildTabardInfo (M20.3 emblem)" },
	{ "club.GetGuildClubId", "club", "C_Club.GetGuildClubId", call = true },
	{ "club.GetClubMembers", "club", "C_Club.GetClubMembers" },
	{ "club.GetMemberInfo", "club", "C_Club.GetMemberInfo", note = "[verify S2] profession and Discord fields" },
	{ "club.GetClubInfo", "club", "C_Club.GetClubInfo" },
	{ "club.SendBattleTagFriendRequest", "club", "C_Club.SendBattleTagFriendRequest", note = "[verify S8]" },
	{ "friends.GetAccountInfoByGUID", "friends", "C_BattleNet.GetAccountInfoByGUID", note = "[verify] offline characters" },
	{ "friends.IsFriend", "friends", "C_FriendList.IsFriend" },
	{ "player.UnitGUID", "player", "UnitGUID", call = true, args = { "player" } },
	{ "player.UnitFactionGroup", "player", "UnitFactionGroup", call = true, args = { "player" } },
	{ "player.UnitClass", "player", "UnitClass", call = true, args = { "player" } },
	{ "player.GetPlayerInfoByGUID", "player", "GetPlayerInfoByGUID", note = "[verify] ACC-04: does it answer for characters not seen lately?" },
	{ "player.GetNormalizedRealmName", "player", "GetNormalizedRealmName", call = true },
	{ "player.BNet_GetBattleTagSelf", "player", "BNet_GetBattleTagSelf", note = "[verify S8]" },
	{ "player.BNGetInfo", "player", "BNGetInfo" },
	{ "group.IsInGroup", "group", "IsInGroup", call = true },
	{ "group.IsInRaid", "group", "IsInRaid", call = true },
	{ "group.GetNumGroupMembers", "group", "GetNumGroupMembers", call = true },
	{ "group.UnitIsInMyGuild", "group", "UnitIsInMyGuild" },
	{ "group.GetRaidRosterInfo", "group", "GetRaidRosterInfo", note = "[verify S7] secret values in instances" },
	{ "group.InviteUnit", "group", "C_PartyInfo.InviteUnit", note = "Play with someone new (SOC-20); invite the line-up (M32.12a)" },
	{ "group.ConvertToRaid", "group", "C_PartyInfo.ConvertToRaid", note = "[verify] protected? only from a click: invite the line-up (M32.12a)" },
	{ "group.SetRaidSubgroup", "group", "SetRaidSubgroup", note = "[verify] no signature in the dump; protected? only from a click: set the raid groups (M32.12a)" },
	{ "group.SwapRaidSubgroup", "group", "SwapRaidSubgroup", note = "[verify] no signature in the dump; protected? only from a click: set the raid groups (M32.12a)" },
	{ "group.UnitIsGroupAssistant", "group", "UnitIsGroupAssistant" },
	{ "lfg.IsPremadeGroupFinderEnabled", "lfg", "C_LFGList.IsPremadeGroupFinderEnabled", call = true },
	{ "lfg.CreateListing", "lfg", "C_LFGList.CreateListing", note = "[verify] protected? only from a click (SPEC-13 §7)" },
	{ "lfg.RemoveListing", "lfg", "C_LFGList.RemoveListing", note = "[verify] protected? only from a click" },
	{ "lfg.GetActiveEntryInfo", "lfg", "C_LFGList.GetActiveEntryInfo" },
	{ "lfg.HasActiveEntryInfo", "lfg", "C_LFGList.HasActiveEntryInfo", call = true },
	{ "tradeskill.IsGuildTradeSkillsEnabled", "tradeskill", "C_TradeSkillUI.IsGuildTradeSkillsEnabled", call = true, note = "[verify S3]" },
	{ "tradeskill.QueryGuildMemberRecipes", "tradeskill", "C_GuildInfo.QueryGuildMemberRecipes", note = "[verify S3]" },
	{ "tradeskill.GetGuildMemberRecipes", "tradeskill", "GetGuildMemberRecipes", note = "[verify S3]" },
	{ "tradeskill.GetProfessions", "tradeskill", "GetProfessions" },
	{ "tradeskill.GetProfessionInfo", "tradeskill", "GetProfessionInfo" },
	{ "tradeskill.GetAllRecipeIDs", "tradeskill", "C_TradeSkillUI.GetAllRecipeIDs", note = "[verify S4] no signature in the dump" },
	{ "tradeskill.GetFilteredRecipeIDs", "tradeskill", "C_TradeSkillUI.GetFilteredRecipeIDs", note = "[verify S4] no signature in the dump" },
	{ "tradeskill.GetRecipeInfo", "tradeskill", "C_TradeSkillUI.GetRecipeInfo" },
	{ "tradeskill.GetCategoryInfo", "tradeskill", "C_TradeSkillUI.GetCategoryInfo", note = "[verify S4] no signature in the dump" },
	{ "tradeskill.GetRecipeSchematic", "tradeskill", "C_TradeSkillUI.GetRecipeSchematic", note = "[verify] fields (SPEC-10 R21)" },
	{ "inventory.GetContainerItemInfo", "inventory", "C_Container.GetContainerItemInfo", note = "bags and bank (SPEC-17 §5.4)" },
	{ "inventory.GetInboxNumItems", "inventory", "GetInboxNumItems", note = "[verify] mail (SPEC-10 R22)" },
	{ "inventory.GetInboxItem", "inventory", "GetInboxItem", note = "[verify] not described in the dump" },
	{ "spell.GetSpellInfo", "spell", "C_Spell.GetSpellInfo" },
	{ "spell.GetSpellLink", "spell", "C_Spell.GetSpellLink" },
	{ "spell.GetSpellTexture", "spell", "C_Spell.GetSpellTexture" },
	{ "spell.RequestLoadSpellData", "spell", "C_Spell.RequestLoadSpellData" },
	{ "bank.IsGuildBankEnabled", "bank", "C_GuildBank.IsGuildBankEnabled", call = true },
	{ "bank.GetNumGuildBankTabs", "bank", "GetNumGuildBankTabs" },
	{ "bank.GetGuildBankItemInfo", "bank", "GetGuildBankItemInfo" },
	{ "bank.GetGuildBankTransaction", "bank", "GetGuildBankTransaction", note = "[verify S9] time format" },
	{ "bank.GetGuildBankMoneyTransaction", "bank", "GetGuildBankMoneyTransaction", note = "[verify S9]" },
	{ "played.RequestTimePlayed", "played", "RequestTimePlayed", note = "[verify] its chat line is muted (SPEC-10 R51)" },
	{ "collections.GetMountIDs", "collections", "C_MountJournal.GetMountIDs", note = "[verify] filled on Forever? (#526)" },
	{ "collections.GetMountInfoByID", "collections", "C_MountJournal.GetMountInfoByID" },
	{ "collections.GetOwnedPetIDs", "collections", "C_PetJournal.GetOwnedPetIDs" },
	{ "collections.GetPetInfoByPetID", "collections", "C_PetJournal.GetPetInfoByPetID", note = "[verify] no signature in the dump" },
	{ "collections.GetNumToys", "collections", "C_ToyBox.GetNumToys", note = "[verify] no signature in the dump" },
	{ "collections.GetToyFromIndex", "collections", "C_ToyBox.GetToyFromIndex", note = "[verify] no signature in the dump" },
	{ "collections.GetToyInfo", "collections", "C_ToyBox.GetToyInfo", note = "[verify] no signature in the dump" },
	{ "collections.PlayerHasToy", "collections", "PlayerHasToy", note = "[verify] no signature in the dump" },
	{ "collections.IsUsingDefaultFilters", "collections", "C_ToyBoxInfo.IsUsingDefaultFilters", call = true },
	{ "collections.GetNumCompanions", "collections", "GetNumCompanions", note = "[verify] no signature in the dump; the fallback of mounts and pets (Q360)" },
	{ "collections.GetCompanionInfo", "collections", "GetCompanionInfo", note = "[verify] no signature in the dump" },
	{ "chat.InChatMessagingLockdown", "chat", "C_ChatInfo.InChatMessagingLockdown", call = true, restrictedWhenTrue = true },
	{ "chat.AreOutgoingAddonChatMessagesRestricted", "chat", "C_ChatInfo.AreOutgoingAddonChatMessagesRestricted", call = true, restrictedWhenTrue = true },
	{ "chat.SendAddonMessage", "chat", "C_ChatInfo.SendAddonMessage" },
	{ "chat.RegisterAddonMessagePrefix", "chat", "C_ChatInfo.RegisterAddonMessagePrefix" },
	{ "chat.ChatFrame_OpenChat", "chat", "ChatFrame_OpenChat", note = "FrameXML global" },
	{ "addons.IsAddOnLoaded", "addons", "C_AddOns.IsAddOnLoaded" },
	{ "addons.DoesAddOnExist", "addons", "C_AddOns.DoesAddOnExist" },
	{ "addons.GetAddOnEnableState", "addons", "C_AddOns.GetAddOnEnableState" },
	{ "addons.GetAddOnMetadata", "addons", "C_AddOns.GetAddOnMetadata" },
	{ "addons.GetNumAddOns", "addons", "C_AddOns.GetNumAddOns", call = true },
	{ "addons.GetAddOnInfo", "addons", "C_AddOns.GetAddOnInfo", note = "[verify] by index; security of Blizzard's addons" },
	{ "spec.GetSpecializationInfoByID", "spec", "GetSpecializationInfoByID" },
	{ "calendar.OpenCalendar", "calendar", "C_Calendar.OpenCalendar" },
	{ "calendar.GetGuildEventInfo", "calendar", "C_Calendar.GetGuildEventInfo" },
	{ "calendar.OpenEvent", "calendar", "C_Calendar.OpenEvent" },
	{ "calendar.EventSignUp", "calendar", "C_Calendar.EventSignUp", note = "[verify] protected? only from a click (SPEC-14 §5.3)" },
	{ "calendar.EventAvailable", "calendar", "C_Calendar.EventAvailable", note = "[verify] protected?" },
	{ "calendar.EventTentative", "calendar", "C_Calendar.EventTentative", note = "[verify] protected?" },
	{ "calendar.EventDecline", "calendar", "C_Calendar.EventDecline", note = "[verify] protected?" },
	{ "calendar.CalendarStatus", "calendar", "Enum.CalendarStatus", table = true, note = "values not in the dump" },
	{ "calendar.CreateGuildSignUpEvent", "calendar", "C_Calendar.CreateGuildSignUpEvent", note = "[verify] (SPEC-14 §6.5)" },
	{ "calendar.AddEvent", "calendar", "C_Calendar.AddEvent", note = "[verify] only from a click?" },
	{ "calendar.EventInvite", "calendar", "C_Calendar.EventInvite", note = "[verify] on a guild sign-up event" },
	{ "calendar.EventSetInviteStatus", "calendar", "C_Calendar.EventSetInviteStatus", note = "[verify] an officer, another member" },
	{ "calendar.CanEditGuildEvent", "calendar", "CanEditGuildEvent" },
	{ "calendar.GetCurrentCalendarTime", "calendar", "C_DateAndTime.GetCurrentCalendarTime" },
	{ "time.GetServerTime", "time", "GetServerTime", call = true },
	{ "time.GetTime", "time", "GetTime", call = true },
	{ "time.NewTicker", "time", "C_Timer.NewTicker" },
	{ "time.After", "time", "C_Timer.After" },
	{ "secret.issecretvalue", "secret", "issecretvalue" },
	{ "secret.canaccessvalue", "secret", "canaccessvalue" },
	{ "restriction.GetAddOnRestrictionState", "restriction", "C_RestrictedActions.GetAddOnRestrictionState" },
	{ "restriction.AddOnRestrictionType", "restriction", "Enum.AddOnRestrictionType", table = true },
	{ "encoding.SerializeCBOR", "encoding", "C_EncodingUtil.SerializeCBOR" },
	{ "encoding.DeserializeCBOR", "encoding", "C_EncodingUtil.DeserializeCBOR" },
	{ "encoding.CompressString", "encoding", "C_EncodingUtil.CompressString" },
	{ "encoding.DecompressString", "encoding", "C_EncodingUtil.DecompressString" },
	{ "encoding.EncodeBase64", "encoding", "C_EncodingUtil.EncodeBase64" },
	{ "encoding.DecodeBase64", "encoding", "C_EncodingUtil.DecodeBase64" },
}
Compat.CAPABILITY_DEFS = CAPS

local function probeOne(def)
	local path = def[3]
	local value = Resolve(path)
	if def.table then
		if type(value) == "table" then return AVAILABLE, nil end
		return MISSING, nil
	end
	if type(value) ~= "function" then return MISSING, nil end
	if not def.call then return AVAILABLE, def.note end
	local state, detail, _, values = run(value, unpack(def.args or {}))
	local result = values[1]
	if state == AVAILABLE then
		if def.restrictedWhenTrue and result == true then return RESTRICTED, "active now" end
		if type(result) == "boolean" then detail = "returns " .. tostring(result) elseif def.note then detail = def.note end
	end
	return state, detail
end

-- The feature capabilities of SPEC-01 §5, in report order. Each is { state, detail }: "available", "missing" or
-- "unknown" (the client has the API but no data has confirmed yet that the server fills it). Probe sets what the client
-- can tell at login; modules refine them later with Compat:SetFeature (the Accord tab when it attaches, the roster when
-- members come in, the transport when an OFFICER message comes back, the bank when the vault opens).
Compat.FEATURES = { "guildTab", "clubProfessions", "clubDiscord", "guildRecipesNative", "ownRecipes", "officerAddonChannel",
	"groupGUIDs", "battleTag", "bankLogs", "bankTabs", "gameFinderPrivate", "calendar" }

local function hasAll(...)
	for i = 1, select("#", ...) do
		if type(Resolve((select(i, ...)))) ~= "function" then return false end
	end
	return true
end

-- What the player's own club entry says about the [verify S2] fields: "available" when filled, else "unknown".
local function ownClubField(check)
	local clubId = guildClubId()
	local ids = clubId and first("C_Club.GetClubMembers", clubId)
	if type(ids) ~= "table" then return UNKNOWN, "no guild club" end
	for i = 1, min(#ids, Guild.MAX_ROSTER) do
		local info = Club.MemberInfo(clubId, ids[i])
		if info and info.isSelf then
			if check(info) then return AVAILABLE, "own entry filled" end
			return UNKNOWN, "own entry empty"
		end
	end
	return UNKNOWN, "own entry not found"
end

local function probeFeatures()
	local f = {}
	local function set(id, state, detail) f[id] = { state = state, detail = detail } end
	local communities = Resolve("CommunitiesFrame")
	if type(communities) == "table" then
		set("guildTab", UNKNOWN, "guild window loaded, tab not attached yet")
	else
		set("guildTab", UNKNOWN, "guild window not loaded yet")
	end
	if hasAll("C_Club.GetGuildClubId", "C_Club.GetClubMembers", "C_Club.GetMemberInfo") then
		set("clubProfessions", ownClubField(function(info) return #Club.Professions(info) > 0 end))
		set("clubDiscord", ownClubField(function(info) return Club.Discord(info) ~= nil end))
	else
		set("clubProfessions", MISSING, "C_Club member API missing")
		set("clubDiscord", MISSING, "C_Club member API missing")
	end
	local enabled = TradeSkill.GuildRecipesEnabled()
	if enabled == true and hasAll("C_GuildInfo.QueryGuildMemberRecipes", "GetGuildMemberRecipes") then
		set("guildRecipesNative", UNKNOWN, "enabled, no answer seen yet")
	elseif enabled == false then
		set("guildRecipesNative", MISSING, "IsGuildTradeSkillsEnabled returns false")
	else
		set("guildRecipesNative", MISSING, "API missing")
	end
	if hasAll("C_TradeSkillUI.GetAllRecipeIDs") or hasAll("C_TradeSkillUI.GetFilteredRecipeIDs") then
		set("ownRecipes", UNKNOWN, "profession window not read yet")
	else
		set("ownRecipes", MISSING, "no recipe list API")
	end
	set("officerAddonChannel", hasAll("C_ChatInfo.SendAddonMessage") and UNKNOWN or MISSING, "no OFFICER message seen yet")
	set("groupGUIDs", hasAll("UnitGUID", "GetNumGroupMembers") and UNKNOWN or MISSING, "not in a group yet")
	set("battleTag", Player.BattleTag() and AVAILABLE or (hasAll("BNet_GetBattleTagSelf") and UNKNOWN or MISSING))
	if hasAll("GetNumGuildBankTabs", "GetGuildBankItemInfo", "QueryGuildBankTab") then
		set("bankTabs", UNKNOWN, "vault not opened yet")
	else
		set("bankTabs", MISSING, "bank tab API missing")
	end
	-- SPEC-13 LFG-04: the calls are there and the client's finder is on; whether the server keeps the listing private
	-- is learned after the first one (Data/GameFinder.lua refines it to missing or restricted).
	if not LFG.Has() then
		set("gameFinderPrivate", MISSING, "C_LFGList calls missing")
	elseif not LFG.Enabled() then
		set("gameFinderPrivate", MISSING, "premade group finder off")
	else
		set("gameFinderPrivate", AVAILABLE, "isPrivateGroup not confirmed yet")
	end
	-- SPEC-14 §5.4: usable once the server sent the event list after OpenCalendar (Data/Calendar.lua refines it to
	-- available, or to missing when no list came within Calendar.FALLBACK_WAIT seconds)
	set("calendar", Cal.Has() and UNKNOWN or MISSING, Cal.Has() and "no event list yet" or "C_Calendar calls missing")
	if hasAll("GetNumGuildBankTransactions", "GetGuildBankTransaction") then
		set("bankLogs", UNKNOWN, "vault not opened yet")
	else
		set("bankLogs", MISSING, "log API missing")
	end
	return f
end

-- Fills Compat.caps ({ [id] = { id, group, state, detail } } and Compat.capOrder) and Compat.features from the client
-- as it is now. Features already refined by a module (Compat:SetFeature) keep their state.
function Compat:Probe()
	self.caps, self.capOrder = {}, {}
	local function set(id, group, state, detail)
		self.caps[id] = { id = id, group = group, state = state, detail = detail }
		self.capOrder[#self.capOrder + 1] = id
	end
	for _, def in ipairs(CAPS) do
		local state, detail = probeOne(def)
		set(def[1], def[2], state, detail)
	end
	-- One entry per restriction kind: restricted while the client says the restriction is active.
	for _, kind in ipairs(self.RESTRICTION_KINDS) do
		local types = Resolve("Enum.AddOnRestrictionType")
		local state, detail = MISSING, nil
		if type(types) == "table" and types[kind] ~= nil then
			local active, value = Chat.RestrictionActive(kind)
			state, detail = active and RESTRICTED or AVAILABLE, value and ("state " .. tostring(value)) or nil
		end
		set("restriction." .. kind, "restriction", state, detail)
	end
	-- A CBOR + Base64 round trip proves the encoding chain works as a whole.
	local encoded = Compat.CBOR.Encode({ a = 1 })
	local text = encoded and Compat.Base64.Encode(encoded)
	local decoded = text and Compat.CBOR.Decode(Compat.Base64.Decode(text) or "")
	set("encoding.roundTrip", "encoding", (type(decoded) == "table" and decoded.a == 1) and AVAILABLE or
		((self.caps["encoding.SerializeCBOR"].state == MISSING or self.caps["encoding.EncodeBase64"].state == MISSING) and MISSING or ERROR))
	local features = probeFeatures()
	self.features = self.features or {}
	for id, value in pairs(features) do
		local old = self.features[id]
		if not (old and old.refined) then self.features[id] = value end
	end
	self.probed = true
	return self.caps
end

function Compat:State(id)
	local c = self.caps and self.caps[id]
	return c and c.state or nil
end

function Compat:IsAvailable(id)
	return self:State(id) == AVAILABLE
end

-- The state of a feature capability ("available", "missing", "unknown") or nil before the first probe.
function Compat:Feature(id)
	local f = self.features and self.features[id]
	return f and f.state or nil
end

-- A module that learned whether a feature works records it here (the probe at the next login keeps it until then).
-- Returns true when the state changed; FEATURE_CHANGED(id, state) goes on the Bus.
function Compat:SetFeature(id, state, detail)
	self.features = self.features or {}
	local old = self.features[id]
	self.features[id] = { state = state, detail = detail, refined = true }
	local changed = not old or old.state ~= state
	if changed and ns.Bus then ns.Bus:Emit("FEATURE_CHANGED", id, state) end
	return changed
end

-- Text lines for /accord debug. No player names, no guild names: the build, the project, each feature and each API.
function Compat:DebugLines()
	if not self.probed then self:Probe() end
	local build = Compat.BuildInfo()
	local lines = {
		("Client: %s (build %s), interface %d, project id %s%s"):format(build.version, build.build, build.interface,
			tostring(build.projectID), build.isForever and " (Forever)" or ""),
		"Features:",
	}
	for _, id in ipairs(Compat.FEATURES) do
		local f = self.features[id] or { state = "?" }
		lines[#lines + 1] = ("  [%s] %s%s"):format(f.state, id, f.detail and (" - " .. f.detail) or "")
	end
	local counts = { [AVAILABLE] = 0, [MISSING] = 0, [RESTRICTED] = 0, [ERROR] = 0 }
	local rows = {}
	for _, id in ipairs(self.capOrder) do
		local c = self.caps[id]
		counts[c.state] = (counts[c.state] or 0) + 1
		rows[#rows + 1] = ("  [%s] %s%s"):format(c.state, id, c.detail and (" - " .. c.detail) or "")
	end
	lines[#lines + 1] = ("APIs: %d available, %d missing, %d restricted, %d error"):format(
		counts[AVAILABLE], counts[MISSING], counts[RESTRICTED], counts[ERROR])
	lines[#lines + 1] = ("Blocked actions: %d%s"):format(blocked.count,
		blocked.last and (" (last: " .. tostring(blocked.last.fn or "?") .. ")") or "")
	for _, row in ipairs(rows) do lines[#lines + 1] = row end
	return lines
end

---------------------------------------------------------------------------------------------------------------------
-- The overlay of demo mode (SPEC-11 §3.2, M7.4)
---------------------------------------------------------------------------------------------------------------------
-- While an overlay is on, the functions it names answer from it and never call the game: `overlay` is
-- { Guild = { InGuild = fn, ... }, Player = { ... }, Club = { ... }, TradeSkill = { ... }, Bank = { ... }, Group = { ... },
-- Chat = { ... } }. Only the functions that already exist in those tables can be replaced (a typo is refused, nothing is
-- half applied); the capabilities (Compat:Feature) do not change. Only Core/Demo.lua uses this.
local OVERLAY_GROUPS = { Guild = Guild, Player = Player, Club = Club, TradeSkill = TradeSkill, Bank = Bank, Group = Group, Chat = Chat,
	Skill = Skill }

function Compat:SetOverlay(overlay)
	if type(overlay) ~= "table" then return false, "overlay" end
	if self.overlaySaved then self:ClearOverlay() end
	for group, fns in pairs(overlay) do
		local target = OVERLAY_GROUPS[group]
		if not target or type(fns) ~= "table" then return false, "group " .. tostring(group) end
		for name, fn in pairs(fns) do
			if type(target[name]) ~= "function" or type(fn) ~= "function" then return false, tostring(group) .. "." .. tostring(name) end
		end
	end
	local saved = {}
	for group, fns in pairs(overlay) do
		local target = OVERLAY_GROUPS[group]
		saved[group] = {}
		for name, fn in pairs(fns) do
			saved[group][name] = target[name]
			target[name] = fn
		end
	end
	self.overlaySaved = saved
	return true
end

function Compat:ClearOverlay()
	for group, fns in pairs(self.overlaySaved or {}) do
		for name, fn in pairs(fns) do OVERLAY_GROUPS[group][name] = fn end
	end
	self.overlaySaved = nil
end

function Compat:HasOverlay() return self.overlaySaved ~= nil end

if ns.addon then ns.addon.Compat = Compat end   -- also reachable from tests
if ns.addon and ns.addon.AddDebugSection then
	ns.addon:AddDebugSection("Compat", function() return Compat:DebugLines() end)
end
