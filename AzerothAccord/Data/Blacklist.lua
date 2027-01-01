-- Blacklist: the player's private blacklist (M19.10; SPEC-23 §2.7; SPEC-10 Q170, Q171, Q184–Q186, Q192, Q195–Q197).
-- Lua 5.1. Accord's own code: no other addon is read or copied (SPEC-19 COM-09).
--
-- One list for the whole WoW account (Q171), in the Personal file only (ADR 0036):
--   AzerothAccordPersonalDB.blacklist = { n = last number, list = { [number] = {
--     name,   "Name" or "Name Surname" (Forever), 2-48 bytes
--     realm,  Compat.Player.RealmKey ("Forever" on Forever)
--     guid,   when known: from the menu, the member card, the group, or learned from the first sure match (Q184)
--     why,    the reason, REQUIRED: 1-120 bytes once trimmed (an entry without one is refused)
--     at, upd the server time it was added and last changed
--     by,     the GUID of this account's character that added it
--     seen    { [kind] = server time of the last notice of that kind } (the rhythm of Q185) } } }
-- At most MAX entries (Q192). Never sent, never in a record, a summary, an export, What I share or /accord debug (only
-- the count). A copy of an entry's name and reason goes to the guild only when the player presses a button for that entry
-- (Data/GuildBlacklist.lua, M33, switch `guildblacklist`: on since M33.4). The one copy that leaves the file is the text of the personal backup, which the player copies by hand and
-- which warns that it holds data about other people (SPEC-11 §4, #523; ADR 0036). Accord never touches the game's ignore list, never hides a whisper, never declines an
-- invitation or a request: it observes and tells, the player decides (ADR 0036 point 2).
--
-- Who is who (Q184, Q196): by GUID when the entry and the event both have one, and then only by GUID; else by name and
-- realm without capitals ("Name-Surname" of a Forever link is "Name Surname"); a name the event gives without the
-- surname (or an entry written without one) matches the first name only, as "maybe". The first SURE match by name with a
-- GUID writes that GUID into the entry; a "maybe" never does. Battle.net whispers are not looked at.
-- Notices (Q170, Q185, Q195): kind `blacklist` of the module "personal" (Data/Notify.lua, level alert, switchable in
-- Settings → Notices), at most one per entry and kind every EVERY seconds; the roster at most once a day per entry and
-- not in the first ROSTER_WAIT seconds after the login. The notices of this kind live only in the session (Q195): they
-- are never written into AzerothAccordDB. Without a guild (no notice history) a chat line of Accord only (Q186).
--
--   Blacklist.Enabled()                  the switch `personal`
--   Blacklist.Parse(text)                -> name, realm (or nil): the spelling kept for a typed or given name
--   Blacklist.CleanWhy(text)             -> the reason trimmed, without control characters
--   Blacklist:Add({ name, guid?, why })  -> entry | nil, reason ("off", "demo", "readonly", "name", "why", "long",
--                                           "full", "exists", "self")
--   Blacklist:Edit(id, why), :Remove(id) -> true | nil, reason
--   Blacklist:List()                     -> { entry with `id` }, the newest first (the demo: two invented entries)
--   Blacklist:Get(id), :Count()
--   Blacklist:Match({ guid, name })      -> entry, maybe (nil when nobody of the list)
--   Blacklist:Seen(kind, { guid, name }) -> entry, posted: the notice of `kind` (group | whisper | request | roster)
--   Blacklist.Command(input)             /accord blacklist [name]: opens the page with the form (the name filled in)
--   Blacklist:BackupList()               the entries as the personal backup carries them (not `seen`)
--   Blacklist.ValidBackup(list)          whether the entries of a backup have that shape
--   Blacklist:RestorePlan(list)          -> { add = { entry }, keep, over, blocked }; writes nothing
--   Blacklist:Restore(list)              -> how many were added (what is here stays, what is missing is added)
-- Bus: BLACKLIST_CHANGED() the list changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local B = {}
ns.Blacklist, ns.modules = B, ns.modules or {}
ns.modules.Blacklist = B

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local lower, gsub, sort = string.lower, string.gsub, table.sort

B.MODULE, B.KIND = "personal", "blacklist"
B.NAME_MIN, B.NAME_MAX = 2, 48       -- bytes (Q192)
B.WHY_MAX = 120                      -- bytes (Q192)
B.MAX = 500                          -- entries (Q192)
B.EVERY = 30 * 60                    -- seconds between two notices of one entry and kind (Q185)
B.ROSTER_EVERY = 86400               -- the roster: once a day per entry (Q185)
B.ROSTER_WAIT = 60                   -- seconds after the login before the roster gives a notice (Q185, NTF-05)
B.SESSION = 86400                    -- the notices of this kind stay in the history only for the session (Q195)
B.KINDS = { "group", "whisper", "request", "roster" }
B.EVENTS = { "CHAT_MSG_WHISPER", "GROUP_ROSTER_UPDATE" }

local state
local index       -- the matching index of the list (see "Who is who" below); nil: built at the next match
local function resetState()
	state = { loginAt = nil, group = {}, notices = 0, matches = 0, learned = 0, refused = 0, chat = 0, builds = 0 }
	B.state = state
	index = nil
end
resetState()

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function now() return compat().ServerTime() end
local function clock() return compat().Now() end
local function L(key) return ns.L and ns.L[key] or key end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end
local function trim(s) return (gsub(gsub(s, "^%s+", ""), "%s+$", "")) end

function B.Enabled() return ns.Characters ~= nil and ns.Characters.Enabled() end

---------------------------------------------------------------------------------------------------------------------
-- The file
---------------------------------------------------------------------------------------------------------------------
local function root(write)
	if not B.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config.IsReadOnly and Config:IsReadOnly("personal") then return nil end
	local r = personal.blacklist
	if type(r) ~= "table" or type(r.list) ~= "table" then
		if not write then return nil end
		r = { n = 0, list = {} }
		personal.blacklist = r
	end
	if type(r.n) ~= "number" then r.n = 0 end
	return r
end

---------------------------------------------------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------------------------------------------------
-- The spelling kept for a name: "Name" or "Name Surname" (a Forever link's "Name-Surname" becomes "Name Surname", and so do the
-- two forms with "Forever" at the end); on a client with realms "Name-Realm" splits into the name and the realm. nil for a name the addon would not keep.
function B.Parse(text)
	if type(text) ~= "string" then return nil end
	text = trim(text)
	if text == "" or not compat().PlainName(text) then return nil end
	local C = compat()
	local realm = C.Player.Realm()
	local name
	if realm then
		local short, r = C.SplitName(text)
		name, realm = short, r or realm
	else
		name, realm = (gsub(C.WithoutForever(text), "%-", " ")), C.Player.RealmKey()
	end
	name = trim(gsub(name, "%s+", " "))
	if #name < B.NAME_MIN or #name > B.NAME_MAX or not C.PlainName(name) then return nil end
	return name, realm
end

-- The key of a name for comparing: lower case, the realm when the client has realms.
local function keyOf(name, realm)
	if not name then return nil end
	return lower(compat().WithoutForever(name)) .. "|" .. lower(realm or compat().Player.RealmKey())
end

B.NameKey = keyOf

-- The name of an entry as the player reads it and as the guild's list and the backup write it. In the file it has the form of the files
-- (Compat.PairSaved), so nobody else reads `name` of an entry.
function B.NameOf(e) return compat().PairName(e.name, e.realm) end

local function firstName(name) return name and (name:match("^(%S+)") or name) end

function B.CleanWhy(text)
	if type(text) ~= "string" then return "" end
	return trim((gsub(gsub(text, "%c", " "), "%s%s+", " ")))
end

local function isOwn(guid, name)
	local C = compat()
	if guid then
		if guid == C.Player.GUID() then return true end
		if ns.Partners and ns.Partners.Own()[guid] then return true end
	end
	if name then
		local n = B.Parse(name)
		local me = C.Player.FullName()
		if n and me and lower(n) == lower(me) then return true end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------------------------------------
local DEMO = {
	{ id = 1, name = "Grimtusk Bloodaxe", realm = "Forever", why = "Ninja-looted the chest in Scholomance and left.", at = 0 },
	{ id = 2, name = "Lirael", realm = "Forever", why = "Asked for gold to 'hold' and never gave it back.", at = 0 },
}

function B:Count()
	local r = root(false)
	local n = 0
	for _ in pairs(r and r.list or {}) do n = n + 1 end
	return n
end

function B:Get(id)
	if demo() then
		for _, e in ipairs(DEMO) do if e.id == id then return e end end
		return nil
	end
	local r = root(false)
	local e = r and r.list[id]
	if type(e) ~= "table" then return nil end
	e.id = id
	return e
end

-- Every entry with its `id`, the newest first.
function B:List()
	if demo() then
		local t, out = now(), {}
		for i, e in ipairs(DEMO) do
			out[i] = { id = e.id, name = e.name, realm = e.realm, why = e.why, at = t - i * 3 * 86400, upd = t - i * 3 * 86400,
				demo = true, seen = i == 1 and { whisper = t - 3600 } or {} }
		end
		return out
	end
	local out = {}
	local r = root(false)
	for id, e in pairs(r and r.list or {}) do
		if type(e) == "table" then
			e.id = id
			out[#out + 1] = e
		end
	end
	sort(out, function(a, b)
		if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
		return a.id > b.id
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Who is who
---------------------------------------------------------------------------------------------------------------------
-- The roster asks about every member, so the list is indexed once and not walked for each of them (#467). The index
-- holds the entries themselves, so a new reason needs no rebuild; what changes who matches (an entry added, removed,
-- restored, a GUID learned) drops it, and a list table replaced under our feet is noticed by its identity.
local function changed() index = nil end

-- Of two entries under one key, the older one (the lower number) stays.
local function put(map, key, id, e)
	local old = map[key]
	if not old or id < old.id then map[key] = e end
end

local function buildIndex(list)
	state.builds = state.builds + 1
	local x = { list = list,
		guid = {},       -- GUID -> entry
		keyFree = {},    -- name|realm -> entry without a GUID
		keyGuid = {},    -- name|realm -> entry with a GUID (only for who is asked without one)
		first = {},      -- realm|first name -> entry without a GUID, for a "maybe"
		only = {} }      -- realm|name -> entry without a GUID and without a surname, for a "maybe"
	for id, e in pairs(list) do
		if type(e) == "table" and type(e.name) == "string" then
			e.id = id
			local name = B.NameOf(e)
			local key = keyOf(name, e.realm)
			if e.guid then
				put(x.guid, e.guid, id, e)
				put(x.keyGuid, key, id, e)
			else
				local realm = lower(e.realm or "") .. "|"
				put(x.keyFree, key, id, e)
				put(x.first, realm .. lower(firstName(name)), id, e)
				if not name:find(" ", 1, true) then put(x.only, realm .. lower(name), id, e) end
			end
		end
	end
	return x
end

-- The entry of a person, and whether it is only a "maybe" (Q184, Q196): nil when nobody of the list.
function B:Match(who)
	if type(who) ~= "table" or demo() then return nil end
	local r = root(false)
	if not r then return nil end
	if not index or index.list ~= r.list then index = buildIndex(r.list) end
	local guid = type(who.guid) == "string" and who.guid ~= "" and who.guid or nil
	if guid and index.guid[guid] then return index.guid[guid], false end
	local name, realm = B.Parse(who.name)
	if not name then return nil end
	local key = keyOf(name, realm)
	-- an entry with another GUID is another person
	local sure = index.keyFree[key] or (not guid and index.keyGuid[key]) or nil
	if sure then return sure, false end
	-- one side has the first name only: "Bob" and "Bob Smith"
	local prefix = lower(realm or "") .. "|"
	local maybe = not name:find(" ", 1, true) and index.first[prefix .. lower(name)]
		or index.only[prefix .. lower(firstName(name))]
	if maybe then return maybe, true end
	return nil
end

-- What the shared blacklist (Data/GuildBlacklist.lua, M33) has to do with an entry that its player shared; nothing for the others.
local function shared(what, e, ...)
	local GB = ns.GuildBlacklist
	if not (GB and GB.Enabled()) then return true end
	return GB[what](GB, e, ...)
end

function B:Add(spec)
	if not B.Enabled() then return nil, "off" end
	if demo() then return nil, "demo" end
	spec = type(spec) == "table" and spec or {}
	local name, realm = B.Parse(spec.name)
	if not name then state.refused = state.refused + 1 return nil, "name" end
	local why = B.CleanWhy(spec.why)
	if why == "" then state.refused = state.refused + 1 return nil, "why" end
	if #why > B.WHY_MAX then state.refused = state.refused + 1 return nil, "long" end
	local guid = type(spec.guid) == "string" and spec.guid ~= "" and spec.guid or nil
	if isOwn(guid, spec.name) then return nil, "self" end
	local r = root(true)
	if not r then return nil, "readonly" end
	local old, maybe = self:Match({ guid = guid, name = spec.name })
	if old and not maybe then return nil, "exists", old end
	if self:Count() >= B.MAX then state.refused = state.refused + 1 return nil, "full" end
	r.n = r.n + 1
	local t = now()
	local e = { name = compat().PairSaved(name, realm), realm = realm, guid = guid, why = why, at = t, upd = t, by = compat().Player.GUID(), seen = {} }
	r.list[r.n] = e
	e.id = r.n
	changed()
	emit("BLACKLIST_CHANGED")
	return e
end

function B:Edit(id, why)
	if demo() then return nil, "demo" end
	local r = root(true)
	local e = r and r.list[id]
	if type(e) ~= "table" then return nil, "missing" end
	why = B.CleanWhy(why)
	if why == "" then return nil, "why" end
	if #why > B.WHY_MAX then return nil, "long" end
	-- one text only (GBL-05): what the guild reads changes first, and when it cannot, nothing changes
	local ok, reason = shared("Changed", e, why)
	if not ok then return nil, reason end
	e.why, e.upd = why, now()
	emit("BLACKLIST_CHANGED")
	return true
end

function B:Remove(id)
	if demo() then return nil, "demo" end
	local r = root(true)
	if not (r and type(r.list[id]) == "table") then return nil, "missing" end
	local ok, reason = shared("Removed", r.list[id])   -- the guild's note goes with the entry (GBL-04)
	if not ok then return nil, reason end
	r.list[id] = nil
	changed()
	-- its notices still in the history of the session go with it
	if ns.Notify and ns.Notify.Forget then ns.Notify:Forget(B.MODULE, "bl:" .. id .. ":") end
	emit("BLACKLIST_CHANGED")
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The personal backup (SPEC-11 §4, #523): never sent; only the text the player copies
---------------------------------------------------------------------------------------------------------------------
local function isCharId(v) return type(v) == "string" and #v <= 40 and v:find("^Player%-%d+%-%x+$") ~= nil end
local function isTime(v) return type(v) == "number" and v >= 0 and v < math.huge and v == math.floor(v) end
local function oneLine(v, min, max) return type(v) == "string" and #v >= min and #v <= max and not v:find("%c") end

local function validEntry(e)
	return type(e) == "table" and oneLine(e.name, B.NAME_MIN, B.NAME_MAX) and compat().PlainName(e.name)
		and oneLine(e.realm, 1, 64) and oneLine(e.why, 1, B.WHY_MAX)
end

function B:BackupList()
	local r = root(false)
	local out, ids = {}, {}
	for id, e in pairs(r and r.list or {}) do
		if type(id) == "number" and validEntry(e) then ids[#ids + 1] = id end
	end
	sort(ids)
	for i = 1, math.min(#ids, B.MAX) do
		local e = r.list[ids[i]]
		out[i] = { name = B.NameOf(e), realm = e.realm, why = e.why, guid = isCharId(e.guid) and e.guid or nil,
			by = isCharId(e.by) and e.by or nil, at = isTime(e.at) and e.at or nil, upd = isTime(e.upd) and e.upd or nil }
	end
	return out
end

-- Unknown fields are left alone (a newer Accord may add one); they are never copied.
function B.ValidBackup(list)
	if type(list) ~= "table" then return false end
	local n = 0
	for i, e in pairs(list) do
		n = n + 1
		if type(i) ~= "number" or n > B.MAX or not validEntry(e) then return false end
		if (e.guid ~= nil and not isCharId(e.guid)) or (e.by ~= nil and not isCharId(e.by)) then return false end
		if (e.at ~= nil and not isTime(e.at)) or (e.upd ~= nil and not isTime(e.upd)) then return false end
	end
	return true
end

-- The same person (Q184): by GUID when both have one, and then only by GUID; else by name and realm. Never a "maybe".
local function samePerson(a, b)
	if a.guid and b.guid then return a.guid == b.guid end
	return keyOf(B.NameOf(a), a.realm) == keyOf(B.NameOf(b), b.realm)
end

function B:RestorePlan(list)
	local plan = { add = {}, keep = 0, over = 0 }
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if not B.Enabled() or demo() or type(personal) ~= "table"
		or (Config.IsReadOnly and Config:IsReadOnly("personal")) then
		plan.blocked = true
		return plan
	end
	local r = root(false)
	local here, total = {}, 0
	for _, e in pairs(r and r.list or {}) do
		total = total + 1
		if type(e) == "table" and type(e.name) == "string" then here[#here + 1] = e end
	end
	local t = now()
	for _, e in ipairs(list) do
		local known = false
		for _, mine in ipairs(here) do
			if samePerson(e, mine) then known = true break end
		end
		if known then
			plan.keep = plan.keep + 1
		elseif total >= B.MAX then
			plan.over = plan.over + 1
		else
			local new = { name = compat().PairSaved(B.NameOf(e), e.realm), realm = e.realm, why = e.why, guid = e.guid, by = e.by, at = e.at or t,
				upd = e.upd or e.at or t, seen = {} }
			plan.add[#plan.add + 1] = new
			here[#here + 1] = new
			total = total + 1
		end
	end
	return plan
end

function B:Restore(list)
	local plan = self:RestorePlan(list)
	if plan.blocked or #plan.add == 0 then return 0 end
	local r = root(true)
	if not r then return 0 end
	for _, e in ipairs(plan.add) do
		r.n = r.n + 1
		r.list[r.n] = e
	end
	changed()
	emit("BLACKLIST_CHANGED")
	return #plan.add
end

---------------------------------------------------------------------------------------------------------------------
-- Notices
---------------------------------------------------------------------------------------------------------------------
local TEXT = { group = "BL_NOTICE_GROUP", whisper = "BL_NOTICE_WHISPER", request = "BL_NOTICE_REQUEST", roster = "BL_NOTICE_ROSTER" }

-- What a person of the list did, for `kind`: the notice, at the rhythm of Q185. Returns the entry and whether a notice
-- went out (posted in the history, or a chat line without a guild).
function B:Seen(kind, who)
	if not (B.Enabled() and TEXT[kind]) or demo() then return nil end
	local e, maybe = self:Match(who)
	if not e then return nil end
	state.matches = state.matches + 1
	-- the first sure match with a GUID writes it into the entry (Q184)
	if not maybe and not e.guid and type(who.guid) == "string" and who.guid ~= "" and root(true) then
		e.guid = who.guid
		changed()
		state.learned = state.learned + 1
	end
	if not maybe and e.guid then shared("Learned", e) end
	-- the box of the shared blacklist says it, with the guild's notes (GBL-25, Data/GuildBlacklistNotices.lua); only this kind
	if kind == "group" and ns.GuildBlacklistNotices and ns.GuildBlacklistNotices.Covers() then return e, false end
	local t = now()
	if kind == "roster" and state.loginAt and clock() - state.loginAt < B.ROSTER_WAIT then return e, false end
	local every = kind == "roster" and B.ROSTER_EVERY or B.EVERY
	if type(e.seen) ~= "table" then e.seen = {} end
	local last = e.seen[kind]
	if type(last) == "number" and t - last < every then return e, false end
	if not root(true) then return e, false end
	local N = ns.Notify
	if N and not N:Wanted(B.MODULE, B.KIND) then return e, false end   -- switched off in the Settings
	e.seen[kind] = t
	local shown = escape(B.NameOf(e)) .. (maybe and (" " .. L("BL_MAYBE")) or "")
	local why = escape(e.why)
	local inGuild = ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
	if N and N.Enabled() and inGuild then
		local posted = N:Post(B.MODULE, B.KIND, { key = ("bl:%d:%s"):format(e.id, kind), text = TEXT[kind],
			args = { shown, why }, view = "blacklist", page = tostring(e.id) })
		if posted then
			state.notices = state.notices + 1
			return e, true
		end
		return e, false
	end
	-- without a guild there is no notice history: a chat line of Accord only (Q186)
	if ns.addon and ns.addon.Print then
		ns.addon:Print(L(TEXT[kind]):format(shown, why))
		state.chat = state.chat + 1
		state.notices = state.notices + 1
		return e, true
	end
	return e, false
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
-- CHAT_MSG_WHISPER(text, playerName, languageName, channelName, playerName2, specialFlags, zoneChannelID, channelIndex,
-- channelBaseName, languageID, lineID, guid, ...) [verify on Forever what playerName carries].
-- A secret sender or GUID (an instance in a restricted moment) is never compared or used as a key: asked first (API-02).
function B:OnWhisper(_, sender, ...)
	sender = compat().Readable(sender)
	if type(sender) ~= "string" or sender == "" then return nil end
	local guid = compat().Readable((select(10, ...)))
	return self:Seen("whisper", { name = sender, guid = type(guid) == "string" and guid or nil })
end

-- GROUP_ROSTER_UPDATE: who is in the group now and was not in the round before.
function B:OnGroup()
	if not B.Enabled() or demo() then return 0 end
	local G = compat().Group
	local now_, count = {}, 0
	for _, m in ipairs(G.Members()) do
		local id = m.guid or m.name
		if type(id) == "string" then
			now_[id] = true
			if not state.group[id] then
				local _, posted = self:Seen("group", { guid = m.guid, name = m.name })
				if posted then count = count + 1 end
			end
		end
	end
	state.group = now_
	return count
end

-- The guild roster was read again (Data/Roster.lua, ROSTER_UPDATED).
function B:OnRoster()
	if not B.Enabled() or demo() or not ns.Roster then return 0 end
	if self:Count() == 0 then return 0 end
	local count = 0
	for _, m in ipairs(ns.Roster:Members()) do
		if not m.isSelf then
			local _, posted = self:Seen("roster", { guid = m.guid, name = m.name })
			if posted then count = count + 1 end
		end
	end
	return count
end

-- A request to one of the player's groups in the group finder (Data/Groups.lua, GROUP_REQUEST_HEARD).
function B:OnRequest(name, guid)
	return self:Seen("request", { name = name, guid = guid })
end

---------------------------------------------------------------------------------------------------------------------
-- /accord blacklist [name]
---------------------------------------------------------------------------------------------------------------------
function B.Command(input)
	local rest = type(input) == "string" and input:match("^%s*%S+%s+(.-)%s*$") or nil
	if not B.Enabled() then return false end
	return ns.Pages.Ask("blacklist.command", rest)
end

-- Counts only (SPEC-09 §6, SPEC-23 §7): never a name, a GUID or a reason.
function B:DebugLines()
	return { ("Blacklist: %d entr(ies); %d match(es), %d notice(s) (%d as a chat line), %d GUID(s) learned, %d refused"):format(
		self:Count(), state.matches, state.notices, state.chat, state.learned, state.refused) }
end

function B:Reset() resetState() end

if ns.Notify then
	ns.Notify:AddKind(B.MODULE, { id = B.KIND, level = "alert", off = "SET_NOTICE_PERS_BLACKLIST", group = "BL_NOTICE_MANY",
		session = B.SESSION,
		open = function(entry) return ns.Pages.Ask("blacklist", tonumber(entry.page)) end })
end

if ns.addon then
	ns.addon.Blacklist = B
	ns.EmbedEvents(B)
	if ns.Bus then
		ns.Bus:On("ROSTER_UPDATED", function() B:OnRoster() end)
		ns.Bus:On("GROUP_REQUEST_HEARD", function(_, name, guid) B:OnRequest(name, guid) end)   -- (listing id, name, GUID)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			state.loginAt = clock()
			if not B.Enabled() then return end
			B:RegisterEvent("CHAT_MSG_WHISPER", function(_, ...) B:OnWhisper(...) end)
			B:RegisterEvent("GROUP_ROSTER_UPDATE", function() B:OnGroup() end)
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Blacklist", function() return B:DebugLines() end) end
		end)
	end
end
