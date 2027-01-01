-- Backup: the player's own data as one text to copy to another computer (SPEC-11 §4, M7.5). Lua 5.1.
--
--   text = "AZACCORD<format>:<checksum>:<body>"
--   body = Base64( flag .. (flag == "\1" and Deflate(CBOR(content)) or CBOR(content)) )   -- the encoding of Net/Codec.lua
--   checksum = the first 8 lower-case hex digits of SHA-256(body): it finds a text cut or changed in the copy, it does not
--              protect against somebody who forges one (anybody can compute it again)
--   content  = { v, made, addon, account = { token, chars, mains, settings }, guilds = { [key] = { accounts, contacts,
--                recipes, kudos } } }  -- in `guilds` only the records whose character is one of the account's (and written
--                by one); `kudos` = the notes received with likes (M14.5, SPEC-18 §6.4: { e, r, s?, day, at }), which no
--                other computer has; `community` = { decks, santa } (M15.5, SPEC-19 §2.6): the quiz decks and the
--                Secret Santa keys of this account, which no other computer has either. A backup with community data is
--                format 3, one with notes and no community data format 2 (an older addon says "newer"); without, 1.
--              personal = { todo?, blacklist? } (#523, beside account and guilds): the to-do list and the blacklist of
--              Data/Todo.lua and Data/Blacklist.lua. It does NOT raise the format: an older addon never looks at an
--              unknown key of the content, so it takes the rest of the backup and leaves these out. The blacklist is
--              data about other people: it is never sent, and the card and the box warn before the text is copied.
--
-- Never in it: other players' records (the blacklist is not one: names and reasons the player wrote), co-play, bank
-- snapshots, logs and requests, the likes (ledger, queue, memory, salt; the notes received with likes are in it, M14.5),
-- the guild settings, the character's own settings (AzerothAccordCharDB) and the outbox.
--
--   Backup:Export()        -> text, stats | nil, reason ("demo", "token", "encode", "size", "hash", "wait": the engine is still reading)
--   Backup:Check(text)     -> result: { ok = true, content, preview } | { ok = false, reason, part }; changes nothing.
--                             reasons, in the order of SPEC-11 §4.4: "foreign", "newer", "damaged", "unusable" (with
--                             `part`), "account"; plus "demo" and "read-only" when no import is possible at all
--   Backup:Apply(content)  -> summary { chars, settings, records, kudos, todo, blacklist, over } | nil, reason: writes
--                             AzerothAccordDB and, for `personal`, AzerothAccordPersonalDB, never the outbox; then the
--                             accounts are rebuilt and the own records published again
--   Backup:PeopleWarning() -> the warning about other people's data, or nil when the blacklist is empty
--   Backup:Import(text)    -> Check then Apply (the tests; the UI shows the preview between the two)
--   Backup.Message(result) -> the text the box shows for a refusal
--
-- The new sync engine (M30.5, SPEC-29 §7.1, §10.3): while it answers for the modules the own records of the present guild are read from
-- it (Store:Records), and written back as new versions of this computer (Store:Put), only where the engine holds nothing as late as
-- the backup's: a version or the mark of a deletion that is as late or later stays, so that an old text brings back no deleted record
-- and no older version over a newer one. The engine's private key is not in the text and an import never touches it. Of an alt only the
-- records that this computer may write are put back; the alt's own `accounts` record is published when the alt logs in.
-- The token: the text holds it, so nothing here prints, logs or sends the text or the token, and /accord debug only counts.
-- Bus: BACKUP_IMPORTED(summary) after an import.
local ADDON_NAME, ns = ...
ns = ns or {}
local Backup = {}
ns.Backup, ns.modules = Backup, ns.modules or {}
ns.modules.Backup = Backup

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, huge = math.floor, math.huge
local sub, find, match, gsub = string.sub, string.find, string.match, string.gsub

Backup.HEADER = "AZACCORD"
Backup.FORMAT = 3                  -- grows when the content changes in a way an older addon would not understand
Backup.FORMAT_PLAIN = 1            -- the format of a backup without the notes received (M14.5): older addons still read it
Backup.MAX_TEXT = 262144           -- 256 KB, out and in
Backup.MAX_DECODED = 1048576       -- 1 MB of CBOR after decompression
Backup.COMPRESS_OVER = 120
Backup.FLAG_RAW, Backup.FLAG_DEFLATE = "\0", "\1"
Backup.SETS = { "accounts", "contacts", "recipes" }                   -- the own records it carries
Backup.CHAR_FIELDS = { name = "string", classID = "number", level = "number", guild = "string", guildAt = "number",
	seen = "number", added = "number", answered = "number" }        -- the local fields of a character
Backup.GUID_PATTERN = "^Player%-%d+%-%x+$"
Backup.NAME_MAX = 48
Backup.REALM_MAX = 64
Backup.KEY_MAX = 128
Backup.KUDOS_MAX = 100             -- notes received per guild (Data/Kudos.lua MAX_KEPT)
Backup.FORMAT_NOTES = 2            -- notes received, no community data: an addon of v0.14 still reads it
Backup.SANTA_KEYS_MAX = 20         -- Secret Santa keys per guild

local state = { exports = 0, checks = 0, refused = {}, imports = 0 }
Backup.state = state

local function compat() return ns.Compat end
local function now() return compat() and compat().ServerTime() or time() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function accountDB() return ns.Config and ns.Config.db and ns.Config.db.account or nil end
local function inDemo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function copy(v) return ns.Config.Copy(v) end

-- The new sync engine answers for the present guild: the own records of that guild are in it, not in the saved tables (M30.5).
local function engineGuild() return ns.Store ~= nil and ns.Store:OnEngine() and ns.GuildKey and ns.GuildKey:Current() or nil end
-- true while the engine is still reading its file: what it shows now is not "nothing", it is "not known yet"
local function engineOpening() local L = ns.Engine and ns.Engine.Live return L ~= nil and L.Opening ~= nil and L.Opening() == true end

local function isGUID(v) return type(v) == "string" and #v <= 40 and find(v, Backup.GUID_PATTERN) ~= nil end
local function isFinite(v) return type(v) == "number" and v == v and v ~= huge and v ~= -huge end
local function plainText(v, max)   -- a non-empty string without control characters
	return type(v) == "string" and v ~= "" and #v <= max and not find(v, "%c")
end

-- The GUIDs of the account's characters in `chars` ({ [realm] = { [guid] = entry } }), as a set.
local function guidsOf(chars)
	local out = {}
	for _, list in pairs(type(chars) == "table" and chars or {}) do
		if type(list) == "table" then
			for guid in pairs(list) do out[guid] = true end
		end
	end
	return out
end

-- The character a record of `set` belongs to.
local function charOf(set, rec)
	if set == "recipes" then return rec.char end
	return rec.id
end

---------------------------------------------------------------------------------------------------------------------
-- Export
---------------------------------------------------------------------------------------------------------------------
local function ownChars(db)
	local out = {}
	for realm, list in pairs(type(db.chars) == "table" and db.chars or {}) do
		if type(realm) == "string" and type(list) == "table" then
			for guid, e in pairs(list) do
				if isGUID(guid) and type(e) == "table" then
					local entry = {}
					for field, kind in pairs(Backup.CHAR_FIELDS) do
						if type(e[field]) == kind then entry[field] = e[field] end
					end
					entry.name = compat().PairName(entry.name, realm)   -- the text has the plain name, for every version
					out[realm] = out[realm] or {}
					out[realm][guid] = entry
				end
			end
		end
	end
	return out
end

-- The own records of every known guild: a record of a character of the account, written by a character of the account
-- (a copy an officer passed on keeps its author, so it is still the player's own).
local function ownRecords(db, own)
	local out, count = {}, 0
	for key, data in pairs(type(db.guilds) == "table" and db.guilds or {}) do
		local sets = type(data) == "table" and type(data.store) == "table" and data.store.sets
		local engine = key == engineGuild()
		if type(key) == "string" and (type(sets) == "table" or engine) then
			local entry
			for _, set in ipairs(Backup.SETS) do
				local list = {}
				for _, rec in pairs(engine and ns.Store:Records(set) or type(sets[set]) == "table" and sets[set] or {}) do
					if type(rec) == "table" and not (engine and rec.del) and own[charOf(set, rec)] and own[rec.author] then
						list[#list + 1] = copy(rec)
						if engine then list[#list].rev = 1 end   -- the engine's `rev` is a stamp of ten digits: today's rule would call it too high
					end
				end
				if #list > 0 then
					table.sort(list, function(a, b) return tostring(a.id) < tostring(b.id) end)
					entry = entry or {}
					entry[set] = list
					count = count + #list
				end
			end
			if entry then out[key] = entry end
		end
	end
	return out, count
end

-- The notes received with likes of every known guild (M14.5): { [key] = { { e, r, s, day, at }, ... } }, and how many.
local function ownKudos(db)
	local out, count = {}, 0
	for key, data in pairs(type(db.guilds) == "table" and db.guilds or {}) do
		local book = type(data) == "table" and type(data.bulletin) == "table" and data.bulletin.kudos
		if type(key) == "string" and type(book) == "table" then
			local list = {}
			for e, k in pairs(book) do
				if type(e) == "string" and type(k) == "table" then
					list[#list + 1] = { e = e, r = k.r, s = k.s, day = k.day, at = k.at }
				end
			end
			if #list > 0 then
				table.sort(list, function(a, b) return a.e < b.e end)
				out[key] = list
				count = count + #list
			end
		end
	end
	return out, count
end

-- The quiz decks and the Secret Santa keys of every known guild (M15.5): { [key] = { decks?, santa? } }, and how many.
local function ownCommunity(db)
	local out, count = {}, 0
	for key, data in pairs(type(db.guilds) == "table" and db.guilds or {}) do
		local c = type(data) == "table" and type(data.community) == "table" and data.community
		if type(key) == "string" and c then
			local entry, decks, keys = {}, {}, {}
			local quiz = type(c.quiz) == "table" and type(c.quiz.decks) == "table" and c.quiz.decks or {}
			for _, d in ipairs(quiz) do
				local clean = ns.Quiz and ns.Quiz.CleanDeck(d)
				if clean then decks[#decks + 1] = clean end
			end
			local n = 0
			local santa = type(c.santa) == "table" and type(c.santa.keys) == "table" and c.santa.keys or {}
			for id, x in pairs(santa) do
				if type(id) == "string" and type(x) == "string" and n < Backup.SANTA_KEYS_MAX then
					keys[id], n = x, n + 1
				end
			end
			if #decks > 0 then entry.decks = decks end
			if n > 0 then entry.santa = keys end
			if next(entry) then
				out[key] = entry
				count = count + #decks + n
			end
		end
	end
	return out, count
end

-- The hand-written data of the Personal file (#523): the to-do list and the blacklist, and how many of each.
local function ownPersonal()
	local todo = ns.Todo and ns.Todo:BackupList() or {}
	local blacklist = ns.Blacklist and ns.Blacklist:BackupList() or {}
	local out = {}
	if #todo > 0 then out.todo = todo end
	if #blacklist > 0 then out.blacklist = blacklist end
	return next(out) and out or nil, #todo, #blacklist
end

-- The text holds data about other people once the blacklist has an entry: said before the export.
function Backup:PeopleWarning()
	if inDemo() or not ns.Blacklist then return nil end
	local n = #ns.Blacklist:BackupList()
	if n == 0 then return nil end
	return ns.L["BACKUP_WARNING_PEOPLE"]:format(n)
end

-- The content of the backup of this account (a table; the tests look at it).
function Backup:Content()
	local db = accountDB()
	if type(db) ~= "table" then return nil, "db" end
	local chars = ownChars(db)
	local own = guidsOf(chars)
	local mains = {}
	for realm, guid in pairs(type(db.mains) == "table" and db.mains or {}) do
		if type(realm) == "string" and own[guid] then mains[realm] = guid end
	end
	local settings = {}
	for k, v in pairs(type(db.settings) == "table" and db.settings or {}) do
		if type(k) == "string" and ns.Config.rules["account.settings." .. k] and type(v) ~= "table" then settings[k] = v end
	end
	local guilds, records = ownRecords(db, own)
	local kudos, notes = ownKudos(db)
	for key, list in pairs(kudos) do
		guilds[key] = guilds[key] or {}
		guilds[key].kudos = list
	end
	local community, extra = ownCommunity(db)
	for key, entry in pairs(community) do
		guilds[key] = guilds[key] or {}
		guilds[key].community = entry
	end
	local v = extra > 0 and Backup.FORMAT or (notes > 0 and Backup.FORMAT_NOTES or Backup.FORMAT_PLAIN)
	local personal, todo, blacklist = ownPersonal()
	return { v = v, made = now(), addon = ns.Compat.AddonVersion(),
		account = { token = db.token, chars = chars, mains = mains, settings = settings }, guilds = guilds,
		personal = personal }, records, todo, blacklist
end

function Backup:Export()
	if inDemo() then return nil, "demo" end
	if engineOpening() then return nil, "wait" end   -- the engine has not read the guild's file yet: its records are not "none"
	local C = compat()
	local content, records, todo, blacklist = self:Content()
	if not content then return nil, records end
	if type(content.account.token) ~= "string" or content.account.token == "" then return nil, "token" end
	local cbor = C and C.CBOR.Encode(content)
	if not cbor then return nil, "encode" end
	if #cbor > Backup.MAX_DECODED then return nil, "size" end
	local flag, packed = Backup.FLAG_RAW, cbor
	if #cbor > Backup.COMPRESS_OVER then
		local deflated = C.Compress.Deflate(cbor)
		if deflated and #deflated < #cbor then flag, packed = Backup.FLAG_DEFLATE, deflated end
	end
	local body = C.Base64.Encode(flag .. packed)
	if not body then return nil, "encode" end
	local digest = ns.Hash and ns.Hash.SHA256Hex(body)
	if not digest then return nil, "hash" end
	local text = Backup.HEADER .. content.v .. ":" .. sub(digest, 1, 8) .. ":" .. body
	if #text > Backup.MAX_TEXT then return nil, "size" end
	state.exports = state.exports + 1
	local nChars = 0
	for _ in pairs(guidsOf(content.account.chars)) do nChars = nChars + 1 end
	return text, { length = #text, chars = nChars, records = records, todo = todo, blacklist = blacklist }
end

---------------------------------------------------------------------------------------------------------------------
-- Reading and validation (SPEC-11 §4.4): the first error refuses the whole text
---------------------------------------------------------------------------------------------------------------------
local function refuse(reason, part)
	state.refused[reason] = (state.refused[reason] or 0) + 1
	return { ok = false, reason = reason, part = part }
end

-- Steps 1-4: the text to the content table, or nil plus the reason.
function Backup.Decode(text)
	if type(text) ~= "string" then return nil, "foreign" end
	text = gsub(text, "%s", "")
	if text == "" or #text > Backup.MAX_TEXT then return nil, "foreign" end
	local version, checksum, body = match(text, "^" .. Backup.HEADER .. "(%d+):([0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]):(.*)$")
	if not version then return nil, "foreign" end
	version = tonumber(version)
	if not version or version < 1 then return nil, "foreign" end
	if version > Backup.FORMAT then return nil, "newer" end
	local digest = ns.Hash and ns.Hash.SHA256Hex(body)
	if not digest or sub(digest, 1, 8) ~= checksum then return nil, "damaged" end
	if body == "" or #body % 4 ~= 0 or find(body, "[^A-Za-z0-9+/=]") then return nil, "damaged" end
	local C = compat()
	local raw = C and C.Base64.Decode(body)
	if type(raw) ~= "string" or raw == "" then return nil, "damaged" end
	local flag, packed = sub(raw, 1, 1), sub(raw, 2)
	if flag == Backup.FLAG_DEFLATE then
		packed = C.Compress.Inflate(packed)
		if type(packed) ~= "string" then return nil, "damaged" end
	elseif flag ~= Backup.FLAG_RAW then
		return nil, "damaged"
	end
	if #packed == 0 or #packed > Backup.MAX_DECODED then return nil, "damaged" end
	local content = C.CBOR.Decode(packed)
	if type(content) ~= "table" or content.v ~= version then return nil, "damaged" end
	return content
end

local function badChars(chars)
	if type(chars) ~= "table" or next(chars) == nil then return true end
	for realm, list in pairs(chars) do
		if not plainText(realm, Backup.REALM_MAX) or type(list) ~= "table" then return true end
		for guid, e in pairs(list) do
			if not isGUID(guid) or type(e) ~= "table" then return true end
			if not plainText(e.name, Backup.NAME_MAX) then return true end
			for field, kind in pairs(Backup.CHAR_FIELDS) do
				local v = e[field]
				if v ~= nil then
					if type(v) ~= kind then return true end
					if kind == "number" and (not isFinite(v) or v < 0 or v ~= floor(v)) then return true end
					if kind == "string" and (#v > Backup.KEY_MAX or find(v, "%c")) then return true end
				end
			end
		end
	end
	return false
end

local function badSettings(settings)
	if type(settings) ~= "table" then return true end
	for k, v in pairs(settings) do
		local rule = type(k) == "string" and ns.Config.rules["account.settings." .. k]
		-- an unknown or wrong value is an error, never a reset to the default; a retired switch of an older backup is
		-- not: it is left out (Config.RETIRED)
		if not ns.Config.RETIRED[k] and (not rule or rule.type == "table" or ns.Config.Violation(rule, v)) then
			return true
		end
	end
	return false
end

-- A note received (M14.5): the shape of Data/Kudos.lua.
local function badKudos(list)
	if type(list) ~= "table" then return true end
	local K = ns.Kudos
	local seen, n = {}, 0
	for i, k in pairs(list) do
		n = n + 1
		if type(i) ~= "number" or type(k) ~= "table" or n > Backup.KUDOS_MAX then return true end
		if not (K and K.ValidEntryId(k.e) and K.ValidNote(k.r)) or seen[k.e] then return true end
		seen[k.e] = true
		if k.s ~= nil and not plainText(k.s, Backup.NAME_MAX) then return true end
		if not (isFinite(k.at) and k.at >= 0 and k.at == floor(k.at)) then return true end
		if k.day ~= nil and not (isFinite(k.day) and k.day >= 20000101 and k.day <= 29991231 and k.day == floor(k.day)) then
			return true
		end
		for field in pairs(k) do
			if field ~= "e" and field ~= "r" and field ~= "s" and field ~= "day" and field ~= "at" then return true end
		end
	end
	return false
end

-- The quiz decks and Secret Santa keys (M15.5): the shapes of Data/Quiz.lua and Data/Santa.lua.
local function badCommunity(c)
	if type(c) ~= "table" then return true end
	for field in pairs(c) do
		if field ~= "decks" and field ~= "santa" then return true end
	end
	if c.decks ~= nil then
		if type(c.decks) ~= "table" or not ns.Quiz or #c.decks > ns.Quiz.DECKS_MAX then return true end
		for i, d in pairs(c.decks) do
			if type(i) ~= "number" or not ns.Quiz.CleanDeck(d) then return true end
		end
	end
	if c.santa ~= nil then
		if type(c.santa) ~= "table" or not ns.Santa then return true end
		local n = 0
		for id, x in pairs(c.santa) do
			n = n + 1
			if n > Backup.SANTA_KEYS_MAX or ns.Santa.Parse(id) ~= "S" then return true end
			if not (type(x) == "string" and #x == 64 and find(x, "^[0-9a-f]+$")) then return true end
		end
	end
	return false
end

-- The owner rules of Store, with "same account" read from the backup's own list of characters.
local function badRecords(guilds, own, version)
	if type(guilds) ~= "table" then return true end
	local S = ns.Store
	local fake = { SameAccount = function(_, a, b) return own[a] == true and own[b] == true end }
	for key, sets in pairs(guilds) do
		if not plainText(key, Backup.KEY_MAX) or not find(key, "^[^/]+/.+$") or type(sets) ~= "table" then return true end
		for set, list in pairs(sets) do
			if set == "kudos" then
				-- the notes received (M14.5): only in format 2
				if (version or 1) < 2 or badKudos(list) then return true end
			elseif set == "community" then
				-- the quiz decks and the Secret Santa keys (M15.5): only in format 3
				if (version or 1) < 3 or badCommunity(list) then return true end
			else
				local allowed = false
				for _, name in ipairs(Backup.SETS) do if name == set then allowed = true end end
				if not allowed or type(list) ~= "table" then return true end
				local seen = {}
				for i, rec in pairs(list) do
					if type(i) ~= "number" or type(rec) ~= "table" then return true end
					if S.ValidShape(set, rec) then return true end
					if seen[rec.id] then return true end
					seen[rec.id] = true
					if not own[charOf(set, rec)] or not own[rec.author] then return true end
					local def = S.SETS[set]
					if def.owner and not def.owner(rec, fake) then return true end
				end
			end
		end
	end
	return false
end

-- The to-do list and the blacklist (#523): the part that cannot be used, or nil. An unknown key is left alone.
local function badPersonal(p)
	if p == nil then return nil end
	if type(p) ~= "table" then return "todo" end
	if p.todo ~= nil and not (ns.Todo and ns.Todo.ValidBackup(p.todo)) then return "todo" end
	if p.blacklist ~= nil and not (ns.Blacklist and ns.Blacklist.ValidBackup(p.blacklist)) then return "blacklist" end
	return nil
end

-- Step 5: nil when the content can be used, else the part that cannot.
function Backup.Invalid(content)
	local account = content.account
	if type(account) ~= "table" then return "account" end
	if content.made ~= nil and not isFinite(content.made) then return "account" end
	if content.addon ~= nil and not plainText(content.addon, 32) then return "account" end
	if ns.Config.Violation(ns.Config.rules["account.token"], account.token) then return "token" end
	if badChars(account.chars) then return "characters" end
	local own = guidsOf(account.chars)
	if type(account.mains) ~= "table" then return "main" end
	for realm, guid in pairs(account.mains) do
		if not plainText(realm, Backup.REALM_MAX) or not own[guid] then return "main" end
	end
	if badSettings(account.settings) then return "settings" end
	if badRecords(content.guilds, own, content.v) then return "records" end
	return badPersonal(content.personal)
end

-- Step 6: a backup of another account. A new computer (only the character logged in, a token just made) takes it.
local function otherAccount(content, db)
	if content.account.token == db.token then return false end
	local own = guidsOf(content.account.chars)
	local me = compat() and compat().Player.GUID()
	for guid in pairs(guidsOf(db.chars)) do
		if guid ~= me and not own[guid] then return true end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- The new sync engine (M30.5): what of a backup's record is written back
---------------------------------------------------------------------------------------------------------------------
-- true when the record of the backup is later than what the engine holds for it (nothing, a version, or the mark of a deletion). A mark
-- of the backup deletes only what is alive and earlier. `rev` says nothing here: it is a stamp on the engine and 1, 2, 3 in a text made
-- by today's addon.
function Backup.Wanted(set, rec)
	local held = ns.Store:Get(set, rec.id)
	if held and (held.time or 0) >= (rec.time or 0) then return false end
	if rec.del then return held ~= nil and not held.del end
	local me = compat() and compat().Player.GUID()
	if set == "accounts" and rec.id ~= me then return false end   -- an alt's own record: the alt publishes it
	-- written by this character: an alt's recipes need the alt's own `accounts` record, which the guild brings or the alt writes at its login
	local def, own = ns.Store.SETS[set], copy(rec)
	own.author = me
	return not (def and def.owner) or def.owner(own, ns.Store) == true
end

-- Writes the wanted records of one guild's part of a backup as new versions. Returns how many.
local function engineRestore(sets)
	local n = 0
	for _, set in ipairs(Backup.SETS) do
		for _, rec in ipairs(sets[set] or {}) do
			if Backup.Wanted(set, rec) then
				local fields = copy(rec)
				fields.id, fields.author, fields.rev, fields.time = nil, nil, nil, nil
				if ns.Store:Put(set, rec.id, fields) then n = n + 1 end
			end
		end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Preview (SPEC-11 §4.5)
---------------------------------------------------------------------------------------------------------------------
local function findChar(chars, guid)
	for realm, list in pairs(type(chars) == "table" and chars or {}) do
		if type(list) == "table" and type(list[guid]) == "table" then return list[guid], realm end
	end
	return nil
end

local function nameOf(db, content, guid)
	local e, realm = findChar(content.account.chars, guid)
	if not e then e, realm = findChar(db.chars, guid) end
	return e and compat().PairName(e.name, realm) or "?"
end

local function sortedKeys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	return keys
end

-- What an import would change: { token = "kept"|"replaced", added = { { name, realm } }, present = n, replaced = n,
-- selfMissing = name|nil, mains = { { realm, old, new } }, settings = { { key, old, new } }, guilds = { { key, restore,
-- keep } }, todo? = { add = n, keep = n, over = n, blocked? }, blacklist? = the same, changes = n }.
function Backup:Preview(content)
	local db = accountDB()
	local p = { token = content.account.token == db.token and "kept" or "replaced", added = {}, present = 0, replaced = 0,
		mains = {}, settings = {}, guilds = {} }
	for _, realm in ipairs(sortedKeys(content.account.chars)) do
		local list = content.account.chars[realm]
		for _, guid in ipairs(sortedKeys(list)) do
			local mine = findChar(db.chars, guid)
			if not mine then
				p.added[#p.added + 1] = { name = compat().PairName(list[guid].name, realm), realm = realm, classID = list[guid].classID }
			else
				p.present = p.present + 1
				if (list[guid].seen or 0) > (mine.seen or 0) then p.replaced = p.replaced + 1 end
			end
		end
	end
	local me = compat() and compat().Player.GUID()
	if me and not guidsOf(content.account.chars)[me] then
		local e, realm = findChar(db.chars, me)
		p.selfMissing = e and compat().PairName(e.name, realm) or (compat().Player.FullName() or "?")
	end
	local mains = type(db.mains) == "table" and db.mains or {}
	for _, realm in ipairs(sortedKeys(content.account.mains)) do
		local new = content.account.mains[realm]
		if mains[realm] ~= new then
			p.mains[#p.mains + 1] = { realm = realm, old = mains[realm] and nameOf(db, content, mains[realm]) or nil,
				new = nameOf(db, content, new), guid = new }
		end
	end
	local settings = type(db.settings) == "table" and db.settings or {}
	for _, key in ipairs(sortedKeys(content.account.settings)) do
		local new = content.account.settings[key]
		if settings[key] ~= new and not ns.Config.RETIRED[key] then
			p.settings[#p.settings + 1] = { key = key, old = settings[key], new = new }
		end
	end
	for _, key in ipairs(sortedKeys(content.guilds)) do
		local data = type(db.guilds) == "table" and db.guilds[key]
		local held = type(data) == "table" and type(data.store) == "table" and type(data.store.sets) == "table" and data.store.sets or {}
		local restore, keep = 0, 0
		for _, set in ipairs(Backup.SETS) do
			for _, rec in ipairs(content.guilds[key][set] or {}) do
				local mine = type(held[set]) == "table" and held[set][rec.id] or nil
				local better
				if key == engineGuild() then better = Backup.Wanted(set, rec) else better = ns.Store.Compare(rec, mine) > 0 end
				if better then restore = restore + 1 else keep = keep + 1 end
			end
		end
		local book = type(data) == "table" and type(data.bulletin) == "table" and type(data.bulletin.kudos) == "table"
			and data.bulletin.kudos or {}
		for _, k in ipairs(content.guilds[key].kudos or {}) do
			if book[k.e] then keep = keep + 1 else restore = restore + 1 end
		end
		local c = content.guilds[key].community
		if c then
			local have = type(data) == "table" and type(data.community) == "table" and data.community or {}
			local names = {}
			for _, d in ipairs(type(have.quiz) == "table" and type(have.quiz.decks) == "table" and have.quiz.decks or {}) do
				if type(d) == "table" then names[d.name] = true end
			end
			for _, d in ipairs(c.decks or {}) do
				if names[d.name] then keep = keep + 1 else restore = restore + 1 end
			end
			local keys = type(have.santa) == "table" and type(have.santa.keys) == "table" and have.santa.keys or {}
			for id in pairs(c.santa or {}) do
				if keys[id] then keep = keep + 1 else restore = restore + 1 end
			end
		end
		p.guilds[#p.guilds + 1] = { key = key, restore = restore, keep = keep }
	end
	local n = (p.token == "replaced" and 1 or 0) + #p.added + p.replaced + #p.mains + #p.settings
	for _, g in ipairs(p.guilds) do n = n + g.restore end
	local personal = content.personal or {}
	for name, module in pairs({ todo = ns.Todo, blacklist = ns.Blacklist }) do
		if personal[name] and #personal[name] > 0 then
			local plan = module:RestorePlan(personal[name])
			p[name] = { add = #plan.add, keep = plan.keep, over = plan.over, blocked = plan.blocked }
			n = n + #plan.add
		end
	end
	p.changes = n
	return p
end

---------------------------------------------------------------------------------------------------------------------
-- Check and apply
---------------------------------------------------------------------------------------------------------------------
-- Why no import is possible now (the card says it), or nil.
function Backup:ImportBlocked()
	if inDemo() then return "demo" end
	if ns.Config:IsReadOnly("account") then return "read-only" end
	if type(accountDB()) ~= "table" then return "db" end
	if engineOpening() then return "wait" end
	return nil
end

function Backup:Check(text)
	state.checks = state.checks + 1
	local blocked = self:ImportBlocked()
	if blocked then return refuse(blocked) end
	local content, why = Backup.Decode(text)
	if not content then return refuse(why) end
	local part = Backup.Invalid(content)
	if part then return refuse("unusable", part) end
	if otherAccount(content, accountDB()) then return refuse("account") end
	return { ok = true, content = content, preview = self:Preview(content) }
end

function Backup:Apply(content)
	local blocked = self:ImportBlocked()
	if blocked then return nil, blocked end
	if type(content) ~= "table" or Backup.Invalid(content) then return nil, "unusable" end
	local db = accountDB()
	if otherAccount(content, db) then return nil, "account" end
	local t = now()
	local summary = { chars = 0, settings = 0, records = 0, kudos = 0, community = 0, todo = 0, blacklist = 0, over = 0,
		token = content.account.token ~= db.token }

	db.token = content.account.token

	if type(db.chars) ~= "table" then db.chars = {} end
	for realm, list in pairs(content.account.chars) do
		for guid, entry in pairs(list) do
			local mine, at = findChar(db.chars, guid)
			if not mine or (entry.seen or 0) > (mine.seen or 0) then
				if mine then db.chars[at][guid] = nil end
				if type(db.chars[realm]) ~= "table" then db.chars[realm] = {} end
				local e = copy(entry)
				if e.added == nil then e.added = t end
				e.name = compat().PairSaved(e.name, realm)
				db.chars[realm][guid] = e
				summary.chars = summary.chars + 1
			end
		end
	end

	if type(db.mains) ~= "table" then db.mains = {} end
	for realm, guid in pairs(content.account.mains) do db.mains[realm] = guid end

	if type(db.settings) ~= "table" then db.settings = {} end
	local changed = {}
	for key, value in pairs(content.account.settings) do
		if db.settings[key] ~= value and not ns.Config.RETIRED[key] then
			db.settings[key] = value
			changed[#changed + 1] = key
		end
	end
	summary.settings = #changed

	-- the own records: never replaced by an older version (Store.Compare); written straight into the guild's table, so
	-- nothing goes to the outbox (origin "backup": the sync does not send them)
	local restored = {}
	local engine = engineGuild()
	if type(db.guilds) ~= "table" then db.guilds = {} end
	for key, sets in pairs(content.guilds) do
		local data = db.guilds[key]
		if type(data) ~= "table" then data = { firstSeen = t, lastSeen = t } db.guilds[key] = data end
		if type(data.store) ~= "table" then data.store = { sets = {} } end
		if type(data.store.sets) ~= "table" then data.store.sets = {} end
		for _, set in ipairs(key == engine and {} or Backup.SETS) do   -- the engine's records come below, once the accounts are made again
			for _, rec in ipairs(sets[set] or {}) do
				local records = data.store.sets[set]
				if type(records) ~= "table" then records = {} data.store.sets[set] = records end
				if ns.Store.Compare(rec, records[rec.id]) > 0 then
					records[rec.id] = copy(rec)
					summary.records = summary.records + 1
					restored[#restored + 1] = { key = key, set = set, id = rec.id }
				end
			end
		end
		-- the quiz decks and the Secret Santa keys (M15.5): what is here stays, what is missing is added
		local c = sets.community
		if type(c) == "table" then
			if type(data.community) ~= "table" then data.community = {} end
			local book = data.community
			if c.decks then
				if type(book.quiz) ~= "table" then book.quiz = {} end
				if type(book.quiz.decks) ~= "table" then book.quiz.decks = {} end
				local names = {}
				for _, d in ipairs(book.quiz.decks) do if type(d) == "table" then names[d.name] = true end end
				for _, d in ipairs(c.decks) do
					if not names[d.name] and #book.quiz.decks < ns.Quiz.DECKS_MAX then
						book.quiz.decks[#book.quiz.decks + 1] = ns.Quiz.CleanDeck(d)
						summary.community = summary.community + 1
					end
				end
			end
			if c.santa then
				if type(book.santa) ~= "table" then book.santa = {} end
				if type(book.santa.keys) ~= "table" then book.santa.keys = {} end
				for id, x in pairs(c.santa) do
					if not book.santa.keys[id] then
						book.santa.keys[id] = x
						summary.community = summary.community + 1
					end
				end
			end
		end
		-- the notes received (M14.5): a note already here stays as it is
		if type(sets.kudos) == "table" and #sets.kudos > 0 then
			if type(data.bulletin) ~= "table" then data.bulletin = {} end
			if type(data.bulletin.kudos) ~= "table" then data.bulletin.kudos = {} end
			local book = data.bulletin.kudos
			for _, k in ipairs(sets.kudos) do
				if not book[k.e] then
					book[k.e] = { r = k.r, s = k.s, day = k.day, at = k.at }
					summary.kudos = summary.kudos + 1
				end
			end
		end
	end

	-- the to-do list and the blacklist (#523), after the characters: a task names one of them. What is here stays, what
	-- is missing is added, what does not fit is counted
	local personal = content.personal or {}
	if personal.todo then
		summary.over = summary.over + ns.Todo:RestorePlan(personal.todo).over
		summary.todo = ns.Todo:Restore(personal.todo)
	end
	if personal.blacklist then
		summary.over = summary.over + ns.Blacklist:RestorePlan(personal.blacklist).over
		summary.blacklist = ns.Blacklist:Restore(personal.blacklist)
	end

	state.imports = state.imports + 1
	local current = ns.GuildKey and ns.GuildKey:Current()
	for _, r in ipairs(restored) do
		if r.key == current then emit("STORE_CHANGED", r.set, r.id, "backup") end
	end
	for _, key in ipairs(changed) do emit("CONFIG_CHANGED", "account.settings." .. key) end
	-- the accounts again, then this character's own records: `rev` goes on from the restored one
	if ns.Accounts then
		ns.Accounts:MarkDirty()
		if ns.Accounts.Rebuild then ns.Accounts:Rebuild() end
		if current then ns.Accounts:Publish() end
	end
	if ns.Contacts and current then ns.Contacts:Publish() end
	-- on the new engine the records come after them: a recipe of an alt is accepted only once this account knows the alt (M30.5)
	if engine and content.guilds[engine] then summary.records = summary.records + engineRestore(content.guilds[engine]) end
	if summary.kudos > 0 then emit("KUDOS_CHANGED") end
	emit("BACKUP_IMPORTED", summary)
	emit("SETTINGS_CHANGED", "backup")
	return summary
end

function Backup:Import(text)
	local result = self:Check(text)
	if not result.ok then return nil, result.reason, result.part end
	return self:Apply(result.content)
end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local MESSAGES = { foreign = "BACKUP_FOREIGN", newer = "BACKUP_NEWER", damaged = "BACKUP_DAMAGED", unusable = "BACKUP_UNUSABLE",
	account = "BACKUP_OTHER_ACCOUNT", demo = "BACKUP_NO_DEMO", ["read-only"] = "BACKUP_READONLY", wait = "BACKUP_WAIT" }
local PARTS = { account = "BACKUP_PART_ACCOUNT", token = "BACKUP_PART_TOKEN", characters = "BACKUP_PART_CHARACTERS",
	main = "BACKUP_PART_MAIN", settings = "BACKUP_PART_SETTINGS", records = "BACKUP_PART_RECORDS",
	todo = "BACKUP_PART_TODO", blacklist = "BACKUP_PART_BLACKLIST" }

-- The text of a refusal (a result of Check, or a reason).
function Backup.Message(result)
	local L = ns.L
	local reason = type(result) == "table" and result.reason or result
	local key = MESSAGES[reason]
	if not key then return L["BACKUP_FAILED"]:format(tostring(reason)) end
	if reason == "unusable" then
		local part = type(result) == "table" and result.part or nil
		return L[key]:format(L[PARTS[part] or "BACKUP_PART_ACCOUNT"])
	end
	return L[key]
end

local function show(v)
	local L = ns.L
	if v == nil then return L["BACKUP_NONE"] end
	if v == true then return L["BACKUP_ON"] end
	if v == false then return L["BACKUP_OFF"] end
	return tostring(v)
end

-- What stands beside a character's name: its realm, or its class on a client without realms.
local function beside(c)
	local realm = compat().ShownRealm(c.realm)
	if realm ~= "" then return realm end
	return ns.Roster.ClassName(ns.Roster.ClassFile(c.classID)) or "?"
end

-- The guild of a key as shown: without the realm on a client without realms.
local function guildText(key)
	local realm, name = ns.GuildKey.Split(key)
	return realm and compat().ShownRealm(realm) == "" and name or key
end

-- The lines of a preview, in the player's language.
function Backup.PreviewLines(p)
	local L = ns.L
	local lines = { L["BACKUP_PV_TITLE"] }
	lines[#lines + 1] = p.token == "kept" and L["BACKUP_PV_TOKEN_KEPT"] or L["BACKUP_PV_TOKEN_REPLACED"]
	for _, c in ipairs(p.added) do lines[#lines + 1] = L["BACKUP_PV_CHAR_ADDED"]:format(c.name, beside(c)) end
	if p.present > 0 then lines[#lines + 1] = L["BACKUP_PV_CHARS_PRESENT"]:format(p.present, p.replaced) end
	if p.selfMissing then lines[#lines + 1] = L["BACKUP_PV_SELF"]:format(p.selfMissing) end
	for _, m in ipairs(p.mains) do
		lines[#lines + 1] = compat().ShownRealm(m.realm) ~= "" and L["BACKUP_PV_MAIN"]:format(m.realm, show(m.old), m.new)
			or ("%s: %s -> %s"):format(L["COL_INA_MAIN"], show(m.old), m.new)
	end
	for _, s in ipairs(p.settings) do lines[#lines + 1] = L["BACKUP_PV_SETTING"]:format(s.key, show(s.old), show(s.new)) end
	for _, g in ipairs(p.guilds) do lines[#lines + 1] = L["BACKUP_PV_RECORDS"]:format(guildText(g.key), g.restore, g.keep) end
	local blocked = false
	for _, part in ipairs({ { p.todo, "TODO", ns.Todo }, { p.blacklist, "BLACKLIST", ns.Blacklist } }) do
		local x, key, module = part[1], part[2], part[3]
		if x and x.blocked then
			blocked = true
		elseif x then
			lines[#lines + 1] = L["BACKUP_PV_" .. key]:format(x.add, x.keep)
			if x.over > 0 then lines[#lines + 1] = L["BACKUP_PV_" .. key .. "_FULL"]:format(x.over, module.MAX) end
		end
	end
	if blocked then lines[#lines + 1] = L["BACKUP_PV_PERSONAL_BLOCKED"] end
	if p.changes == 0 then lines[#lines + 1] = L["BACKUP_PV_NOTHING"] end
	return lines
end

-- `/accord backup`: the card of the Settings page.
function Backup.Command()
	if ns.addon then ns.addon:OpenView("settings") end
	ns.Pages.Ask("backup")
end

-- /accord debug: counts only, never the text or the token.
function Backup:DebugLines()
	local reasons = {}
	for k, v in pairs(state.refused) do reasons[#reasons + 1] = k .. " " .. v end
	table.sort(reasons)
	return { ("Backup: exported %d, checked %d, imported %d, refused %s"):format(state.exports, state.checks, state.imports,
		#reasons > 0 and table.concat(reasons, ", ") or "0") }
end

if ns.addon then
	ns.addon.Backup = Backup
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Backup", function() return Backup:DebugLines() end) end
end
