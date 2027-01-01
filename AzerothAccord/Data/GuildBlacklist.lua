-- GuildBlacklist: the notes that members choose to share about players outside the guild (M33.1; SPEC-31, ADR 0051; SPEC-10 Q315 to
-- Q325). Lua 5.1. On since M33.4: Core/Features.lua `guildblacklist`, which needs `personal`; and only on the new sync engine.
--
-- It is data about people. The rules that come before everything else:
--   GBL-03  an entry of the private list (Data/Blacklist.lua) is shared by Share(), which a click calls for that one entry, and by nothing
--           else: no update, login, import or change of the list does it
--   GBL-17  nobody in the guild is written about; GBL-18 a listed player who joins is shown to officers only
--   GBL-11  who is who: the GUID, or the WHOLE name and realm. A first name alone never matches (on Forever a name has two words)
--
-- The record, in the set `bnotes` of the engine (Net/Store.lua, Engine/Sets.lua): id = "<GUID of the author>:<GUID of the listed player>",
-- or ":~<fingerprint of name and realm>" when the GUID was not known at the first writing (the id stays when it is learned: `g` says it).
--   a note      { n = name, r = realm, g = GUID or nil, w = the text }, written by the author's account
--   taken off   { off = true, n = name, w = the officer's reason }, in the place of the note, written by an officer (`authority`)
--   taken back  a deletion of the engine, by the author's account
-- Whether an entry is shared is asked of the record and never kept in the private list. The two lists may differ: an entry changed or removed
-- on a character of another guild leaves the note as it is, because nothing is sent without the player seeing it: Note() says so.
-- An end: 180 days after the last change (`days` of the engine and Expired). The notes of a character that left go at once (`leaves`).
-- The limits of a list (10 for each player, 300 in the guild) are asked by who shares, never of a record that comes: two clients would
-- disagree on which one is the eleventh.
--
--   GuildBlacklist.Enabled()
--   GuildBlacklist:Share(entry id)      -> record | nil, "off", "demo", "guild", "player", "missing", "roster" (not read yet), "guildmate", "name" (only a first name),
--                                          "why", "long", "mine" (10 already), "full" (300), "rate", or a reason of Store:Put
--   GuildBlacklist:Stop(entry id)       -> how many notes were taken back | nil, reason ("none")
--   GuildBlacklist:StopNote(note id)    -> true | nil, reason: one of the own notes, also without an entry (What I share)
--   GuildBlacklist:Note(entry)          -> the own live note about the entry's player, and true when its text is not the entry's; nil: private
--   GuildBlacklist:Own()                -> the own live notes (records), the newest first
--   GuildBlacklist:People()             -> rows, the newest first: { guid, joined, notes = { { rec, char, by, own }, ... the newest first } }:
--                                          rec = the record, char = whose note it is, by = that character's name. The player's name is
--                                          the newest note's. `joined` (in the guild now): only for officers
--   GuildBlacklist:Match({ guid, name }) -> the row of a player, or nil
--   GuildBlacklist:TakeOff(note id, reason) officers -> record | nil, reason; :TakenOff() officers -> { { id, char, name, reason, officer, at } }
--   GuildBlacklist:Changed(entry, why), :Removed(entry), :Learned(entry): what Data/Blacklist.lua tells
--   GuildBlacklist.CleanText(text)      the text as the guild reads it
--   GuildBlacklist.ValidRecord, .IsTakenOff, .Within, .Expired: the rules of the set
-- The box in a group and the notices of the officers' part: Data/GuildBlacklistNotices.lua (M33.3).
-- Bus: GUILD_BLACKLIST_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local GB = {}
ns.GuildBlacklist, ns.modules = GB, ns.modules or {}
ns.modules.GuildBlacklist = GB

local type, pairs, ipairs, next = type, pairs, ipairs, next
local sort = table.sort
local DAY, HOUR = 86400, 3600

GB.SET = "bnotes"
GB.TEXT_MAX = 120             -- bytes, of a note and of a reason
GB.MINE = 10                  -- live notes of one player
GB.MAX = 300                  -- live notes in the guild
GB.LIFE = 180 * DAY           -- from the last change
GB.WRITES_PER_HOUR = 10       -- changes of one author
GB.FRESH = 300                -- seconds the rows are kept without any event (an end has none)

local received, written = {}, {}   -- author -> times; the times this client wrote a note
local rows                         -- the rows made last: { at, list, guid, name }; nil: made at the next question
local stats = { shared = 0, stopped = 0, learned = 0, off = 0, refused = 0 }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat().Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

function GB.Enabled()
	return ns.Features ~= nil and ns.Features.On("guildblacklist") and store() ~= nil and store():OnEngine()
end
local function here() return GB.Enabled() and not demo() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end

---------------------------------------------------------------------------------------------------------------------
-- The record
---------------------------------------------------------------------------------------------------------------------
-- The two parts of an id: the author's GUID, and the listed player's GUID or "~<fingerprint>". Nil for anything else.
function GB.Parts(id)
	if type(id) ~= "string" or #id > 90 then return nil end
	local char, about = id:match("^(Player%-%d+%-%x+):(.+)$")
	if not char or not (about:find(store().GUID_PATTERN) or about:find("^~%x%x%x%x%x%x%x%x$")) then return nil end
	return char, about
end

local function line(v, max) return type(v) == "string" and v ~= "" and #v <= max and not v:find("[%c|]") end
local function name(v) return line(v, ns.Blacklist.NAME_MAX) and #v >= ns.Blacklist.NAME_MIN and compat().PlainName(v) end

local OWN = { id = true, author = true, rev = true, time = true }
local NOTE, OFF = { n = true, r = true, g = true, w = true }, { off = true, n = true, w = true }
local function only(rec, fields)
	for k in pairs(rec) do if not (OWN[k] or fields[k]) then return false end end
	return true
end

function GB.IsTakenOff(rec) return type(rec) == "table" and rec.off ~= nil end

ns.Store.Define("bnotes", {   -- the notes of the shared blacklist (M33.1, SPEC-31 §9.1): id = "<author GUID>:<listed GUID, or ~name>",
	-- { n, r, g, w }, or { off, n, w } once an officer took the note off, or { del }
	feature = "guildblacklist",                -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	active = function() return ns.Store:OnEngine() end,   -- a set of the new engine alone: with today's sync it does not exist
	maxBytes = 512,                            -- the longest there can be is 381, as Config.EstimateSize counts it
	owner = function(rec, s) return GB.ValidRecord(rec, s) end,
	authority = function(rec) return GB.IsTakenOff(rec) end,   -- taking off: officers
	rate = function(rec) return GB.Within(rec) end,   -- 10 an hour
	expires = function(rec, t) return GB.Expired(rec, t) end,   -- 180 days
})

-- The owner rule of the set. That the note is about somebody in the guild is no reason to refuse it here: the player may have joined later.
function GB.ValidRecord(rec, s)
	s = s or store()
	local char, about = GB.Parts(type(rec) == "table" and rec.id)
	if not char or char == about then return false end
	if rec.del ~= nil then return rec.del == true and s:SameAccount(char, rec.author) end   -- taken back: only by who wrote it
	if rec.off ~= nil then return rec.off == true and only(rec, OFF) and name(rec.n) and line(rec.w, GB.TEXT_MAX) end   -- by an officer: `authority`
	if not (only(rec, NOTE) and name(rec.n) and line(rec.r, 64) and line(rec.w, GB.TEXT_MAX)) then return false end
	if rec.g ~= nil and not (type(rec.g) == "string" and #rec.g <= 40 and rec.g:find(s.GUID_PATTERN) and rec.g ~= char) then return false end
	if about:sub(1, 1) ~= "~" and rec.g ~= about then return false end
	return s:SameAccount(char, rec.author)
end

function GB.Expired(rec, t) return type(rec) ~= "table" or (rec.time or 0) <= t - GB.LIFE end

local function recent(list, t)
	local keep = {}
	for _, at in ipairs(list or {}) do if at > t - HOUR then keep[#keep + 1] = at end end
	return keep
end

-- The rate of what comes, as the mentors' (Data/Mentors.lua, MEN-04): a revision over it is asked for again later. Taking off a note that is
-- here is never held back.
function GB.Within(rec)
	if type(rec) ~= "table" then return true end
	if rec.off ~= nil then
		local held = store():Get(GB.SET, rec.id)
		if held and held.w and not held.off then return true end
	end
	local t, at = now(), rec.time or 0
	if at <= t - HOUR then return true end
	local list = recent(received[rec.author], t)
	received[rec.author] = list
	if #list >= GB.WRITES_PER_HOUR then return false end
	list[#list + 1] = at
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Who is who
---------------------------------------------------------------------------------------------------------------------
-- The key of a WHOLE name, or nil: on a client without realms (Forever) a name of one word is a first name.
local function wholeKey(n, realm)
	if type(n) ~= "string" or (compat().Player.Realm() == nil and not n:find(" ", 1, true)) then return nil end
	return ns.Blacklist.NameKey(n, realm)
end

-- Whole name -> GUID of the members. The roster is read again and again with the same names: each one is worked out once.
local memberKeys = {}   -- name as in the roster -> key, or false
local function rosterNames()
	local out = {}
	for guid, entry in pairs(store():RosterGUIDs()) do
		local key = memberKeys[entry.name]
		if key == nil then
			local n, realm = ns.Blacklist.Parse(entry.name)
			key = n and wholeKey(n, realm) or false
			memberKeys[entry.name] = key
		end
		if key then out[key] = guid end
	end
	return out
end

-- Is this player in the guild? By GUID when it is known, else by the whole name.
local function guildmate(guid, n, realm)
	if guid then return store():MemberByGUID(guid) ~= nil end
	local key = wholeKey(n, realm)
	return key ~= nil and rosterNames()[key] ~= nil
end

local function live(rec, t) return type(rec) == "table" and rec.w ~= nil and rec.off == nil and rec.del == nil and not GB.Expired(rec, t) end
local function newer(a, b) if a.time ~= b.time then return (a.time or 0) > (b.time or 0) end return a.id < b.id end   -- of records
local function newerNote(a, b) return newer(a.rec, b.rec) end
local function newerRow(a, b) return newer(a.notes[1].rec, b.notes[1].rec) end

-- The rows: one for each player. A note without a GUID is about the member or the listed player with the same whole name, when that is one
-- player only; else it stands alone.
local function build()
	local t = now()
	local out = { at = t, list = {}, guid = {}, name = {} }
	if not here() or not store():RosterReady() then return out end   -- who is in the guild is not known: nobody is shown
	local members, byName, bare, mine = rosterNames(), {}, {}, {}
	local function row(guid)
		local r = { guid = guid, notes = {}, joined = guid ~= nil and store():MemberByGUID(guid) ~= nil or nil }
		out.list[#out.list + 1] = r
		if guid then out.guid[guid] = r end
		return r
	end
	for id, rec in pairs(store():Records(GB.SET)) do
		local char = live(rec, t) and GB.Parts(id)
		local member = char and store():MemberByGUID(char)
		if member or char and char == me() then   -- GBL-19: nobody is left to answer for the others
			if mine[char] == nil then mine[char] = store():SameAccount(me(), char) end
			local note = { rec = rec, char = char, by = member and member.name or nil, own = mine[char] }
			local key = wholeKey(rec.n, rec.r)
			local guid = rec.g or key and members[key]
			if guid then
				local r = out.guid[guid] or row(guid)
				r.notes[#r.notes + 1] = note
				if key then
					if members[key] and members[key] ~= guid then byName[key] = false   -- a member has the name now, or two players had it
					elseif byName[key] == nil then byName[key] = r elseif byName[key] ~= r then byName[key] = false end
				end
			else bare[#bare + 1] = { note, key } end
		end
	end
	for _, b in ipairs(bare) do
		local note, key = b[1], b[2]
		local r = key and (out.name[key] or byName[key]) or nil
		if not r then
			r = row(nil)
			if key then out.name[key] = r end
		end
		r.notes[#r.notes + 1] = note
	end
	for key, r in pairs(byName) do if r and not out.name[key] then out.name[key] = r end end
	for _, r in ipairs(out.list) do
		if #r.notes > 1 then
			sort(r.notes, newerNote)
			local seen, notes = {}, {}   -- GBL-10: one note of each player, the newest, whichever of their characters wrote it
			for _, note in ipairs(r.notes) do
				local account = ns.Accounts and ns.Accounts:AccountKey(note.char) or note.char
				if not seen[account] then seen[account] = true notes[#notes + 1] = note end
			end
			r.notes = notes
		end
	end
	sort(out.list, newerRow)
	return out
end

local function made()
	if not rows or now() - rows.at > GB.FRESH then rows = build() end
	return rows
end

local function changed()
	rows = nil
	if ns.Bus then ns.Bus:Emit("GUILD_BLACKLIST_CHANGED") end
end

-- GBL-18: a listed player who is in the guild now is shown to officers only.
function GB:People()
	local out, officer = {}, isOfficer()
	for _, r in ipairs(made().list) do if officer or not r.joined then out[#out + 1] = r end end
	return out
end

-- What the guild has about a player: a GUID that is known is enough, and says no to another player with the same name (GBL-12).
function GB:Match(who)
	if type(who) ~= "table" or not here() then return nil end
	local guid, n = compat().Readable(who.guid), compat().Readable(who.name)
	guid = type(guid) == "string" and guid ~= "" and guid or nil
	local x = made()
	local r = guid and x.guid[guid] or nil
	if not r then
		local plain, realm = ns.Blacklist.Parse(n)
		local key = plain and wholeKey(plain, realm)
		r = key and x.name[key] or nil
		if r and guid and r.guid then r = nil end
	end
	if r and r.joined and not isOfficer() then return nil end
	return r
end

---------------------------------------------------------------------------------------------------------------------
-- The own notes, and the private list
---------------------------------------------------------------------------------------------------------------------
function GB:Own()
	local out, t = {}, now()
	if not here() or not me() then return out end
	for id, rec in pairs(store():Records(GB.SET)) do
		local char = live(rec, t) and GB.Parts(id)
		if char and store():SameAccount(me(), char) then out[#out + 1] = rec end
	end
	sort(out, newer)
	return out
end

-- The own notes about the player of an entry: by GUID when both have one, else by name and realm. More than one only when two computers or
-- two characters of the player wrote without knowing of each other.
local function about(self, e)
	local out = {}
	if type(e) ~= "table" or type(e.name) ~= "string" then return out end
	local key = ns.Blacklist.NameKey(ns.Blacklist.NameOf(e), e.realm)
	for _, rec in ipairs(self:Own()) do
		if e.guid and rec.g then
			if rec.g == e.guid then out[#out + 1] = rec end
		elseif ns.Blacklist.NameKey(rec.n, rec.r) == key then out[#out + 1] = rec end
	end
	return out
end

-- The text as the guild reads it: no control character, no |.
local function clean(text) return (ns.Blacklist.CleanWhy(text):gsub("|", "/")) end
GB.CleanText = clean

function GB:Note(e)
	local rec = about(self, e)[1]
	if not rec then return nil end
	return rec, rec.w ~= clean(e.why)
end

local function refuse(why) stats.refused = stats.refused + 1 return nil, why end

local function write(id, fields)
	local t = now()
	written = recent(written, t)
	if #written >= GB.WRITES_PER_HOUR then return refuse("rate") end
	local rec, why = store():Put(GB.SET, id, fields)
	if not rec then return refuse(why) end
	written[#written + 1] = t
	return rec
end

-- Writes the text as the own note about the entry's player. `old`: the own notes that are there, the newest first.
local function say(e, text, old)
	if text == "" then return refuse("why") end
	if #text > GB.TEXT_MAX then return refuse("long") end
	if not store():RosterReady() then return refuse("roster") end
	local name = ns.Blacklist.NameOf(e)   -- as the guild reads it, never as the file has it
	if guildmate(e.guid, name, e.realm) then return refuse("guildmate") end
	local first = old[1]
	local guid = e.guid or first and first.g or nil
	if first and first.w == text and first.g == guid and first.n == name and first.r == e.realm then return first end   -- nothing to say
	local id = first and first.id or me() .. ":" .. (guid or "~" .. ns.Hash.Short(ns.Blacklist.NameKey(name, e.realm), 8))
	local rec, why = write(id, { n = name, r = e.realm, g = guid, w = text })
	if not rec then return nil, why end
	for i = 2, #old do store():Put(GB.SET, old[i].id, { del = true }) end
	return rec
end

-- The click of GBL-03: the only way for an entry into the guild's list.
function GB:Share(entryId)
	if not GB.Enabled() then return nil, "off" end
	if demo() then return nil, "demo" end
	if not here() then return nil, "guild" end
	if not me() then return nil, "player" end
	local e = ns.Blacklist:Get(entryId)
	if not e then return nil, "missing" end
	local old = about(self, e)
	if not old[1] then
		if not e.guid and not wholeKey(ns.Blacklist.NameOf(e), e.realm) then return refuse("name") end   -- nobody could tell who that is (Q335)
		if #self:Own() >= GB.MINE then return refuse("mine") end
		local n, t = 0, now()
		for id, rec in pairs(store():Records(GB.SET)) do
			local char = live(rec, t) and GB.Parts(id)
			if char and (store():MemberByGUID(char) or char == me()) then n = n + 1 end
		end
		if n >= GB.MAX then return refuse("full") end
	end
	local rec, why = say(e, clean(e.why), old)
	if rec then stats.shared = stats.shared + 1 end
	return rec, why
end

function GB:StopNote(id)
	if not here() then return nil, "guild" end
	for _, rec in ipairs(self:Own()) do
		if rec.id == id then
			local ok, why = store():Put(GB.SET, id, { del = true })
			if not ok then return refuse(why) end
			stats.stopped = stats.stopped + 1
			return true
		end
	end
	return nil, "none"
end

local function stop(self, e)
	local n = 0
	for _, rec in ipairs(about(self, e)) do
		local ok, why = self:StopNote(rec.id)
		if not ok then return nil, why end
		n = n + 1
	end
	return n
end

function GB:Stop(entryId)
	local e = ns.Blacklist:Get(entryId)
	if not e then return nil, "missing" end
	local n, why = stop(self, e)
	if n == 0 then return nil, "none" end
	return n, why
end

-- Data/Blacklist.lua tells, before it writes. True: go on. An entry that nobody shared has nothing to do with the guild.
function GB:Changed(e, why)
	local old = about(self, e)
	if not old[1] then return true end
	local rec, no = say(e, clean(why), old)
	return rec ~= nil, no
end

function GB:Removed(e)
	local n, why = stop(self, e)
	return n ~= nil, why
end

-- The author met the player and the private list knows the GUID: a shared note without it learns it, with the text that it has (GBL-12). Not by
-- a first name alone, and not for a guildmate, whose note is hidden: it would live 180 days more.
function GB:Learned(e)
	for _, rec in ipairs(about(self, e)) do
		if not rec.g and wholeKey(rec.n, rec.r) and store():RosterReady() and not guildmate(e.guid) and not guildmate(nil, rec.n, rec.r) then
			if write(rec.id, { n = rec.n, r = rec.r, g = e.guid, w = rec.w }) then stats.learned = stats.learned + 1 end
		end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Officers
---------------------------------------------------------------------------------------------------------------------
function GB:TakeOff(id, reason)
	if not here() then return nil, "guild" end
	if not isOfficer() then return nil, "authority" end
	local rec = store():Get(GB.SET, id)
	if not live(rec, now()) then return nil, "none" end
	if store():SameAccount(me(), (GB.Parts(id))) then return nil, "own" end   -- the own note is taken back
	reason = clean(reason)
	if reason == "" then return nil, "why" end
	if #reason > GB.TEXT_MAX then return nil, "long" end
	local out, why = store():Put(GB.SET, id, { off = true, n = rec.n, w = reason })
	if not out then return refuse(why) end
	stats.off = stats.off + 1
	return out
end

-- GBL-15: what was taken off, the newest first. For officers.
function GB:TakenOff()
	local out, t = {}, now()
	if not here() or not isOfficer() then return out end
	for id, rec in pairs(store():Records(GB.SET)) do
		if type(rec) == "table" and rec.off == true and not GB.Expired(rec, t) then
			out[#out + 1] = { id = id, char = (GB.Parts(id)), name = rec.n, reason = rec.w, officer = rec.author, at = rec.time or 0 }
		end
	end
	sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Events and /accord debug
---------------------------------------------------------------------------------------------------------------------
function GB:Reset()
	received, written, rows, memberKeys = {}, {}, nil, {}
end

-- Counts only: never a name, a GUID or a text.
function GB:DebugLines()
	if not GB.Enabled() then return {} end
	local x, notes = made(), 0
	for _, r in ipairs(x.list) do notes = notes + #r.notes end
	return { ("GuildBlacklist: %d note(s) about %d player(s), %d own; this session shared %d, taken back %d, taken off %d, %d GUID(s) learned, %d refused"):format(
		notes, #x.list, #self:Own(), stats.shared, stats.stopped, stats.off, stats.learned, stats.refused) }
end

if ns.addon then
	ns.addon.GuildBlacklist = GB
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set) if set == GB.SET then changed() end end)
		ns.Bus:On("ROSTER_UPDATED", function() if GB.Enabled() then changed() end end)
		ns.Bus:On("GUILD_CHANGED", function() GB:Reset() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("GuildBlacklist", function() return GB:DebugLines() end) end
		end)
	end
end
