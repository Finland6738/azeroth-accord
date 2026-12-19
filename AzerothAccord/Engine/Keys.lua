-- Engine/Keys: this computer's key, and the announcement "this key speaks for this character" (M28.3, SPEC-29 §10.3). Lua 5.1.
-- The engine is off.
--
-- One key for each saved file, so one for each computer and account. It is in plain text in the file (ENG-X7): it is never sent,
-- never in the personal backup, never in a report. A lost key is replaced by a new one, because the rights belong to the
-- character.
--
--   made       in the game, for members and officers (owner, 2026-12-16). The client documents no secure random source, so the key
--              waits for NEED readings of times that the player's hands and the computer make (frames, mouse movement on the page
--              Key, messages), each counted as half a bit at most, mixed with everything Hash.RandomBytes gives and the BattleTag.
--              Whether that is enough is the measure B-K (M26.6), not measured yet
--   pasted     optional: made outside the game by tools/officer-key.html. The text has a checksum, so that a missing piece is seen.
--              The same rights: nobody else could check where a key was made (ENG-X13)
--
-- The announcement is signed, so nobody can claim another's key and pass for their alt. Who hears it also knows from the
-- game's server which character is speaking: that is the first hand (Engine/Authority.lua).
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Keys = {}
Keys.__index = Keys
ns.Engine.Keys, ns.modules = Keys, ns.modules or {}
ns.modules.EngineKeys = Keys

local type, tostring, setmetatable = type, tostring, setmetatable
local sub, concat = string.sub, table.concat
local Bytes, Revision, Seal = ns.Engine.Bytes, ns.Engine.Revision, ns.Engine.Seal

Keys.NEED = 512                  -- readings before a member's key is made: 256 bits at half a bit each
Keys.BATCH = 64                  -- readings hashed together
Keys.TRIES = 5                   -- keys of one session that the guild knew already: then a plain message, never an endless loop
Keys.PREFIX = "AZK1"             -- the text of a key made outside the game: AZK1-<43 characters>-<4 characters>
Keys.PURPOSE = "AzAccord/intro/3"

-- `db`: the part `key` of the vault: { seed, pk, made = "game" | "outside" } or an empty table.
function Keys.New(db)
	return setmetatable({ db = db, pool = "AzAccord key pool", batch = {}, readings = 0 }, Keys)
end

-- The key as the engine uses it ({ pk, seed, writer }), or nil when there is none yet.
function Keys:Get()
	if self.key then return self.key end
	local seed, pk = Bytes.FromText(self.db.seed or ""), Bytes.FromText(self.db.pk or "")
	if not seed or #seed ~= 32 or not pk or #pk ~= 32 then return nil end
	self.key = { seed = seed, pk = pk, writer = Revision.Writer(pk) }
	return self.key
end

local function keep(self, seed, made, yield, pk)
	local why
	if not pk then pk, why = ns.Ed25519.PublicKey(seed, yield) end
	if not pk then return nil, why end
	self.db.seed, self.db.pk, self.db.made = Bytes.ToText(seed), Bytes.ToText(pk), made
	self.key = nil
	return self:Get()
end

-- One reading: a fine time, a position, anything that is not known to others. Cheap: hashed BATCH at a time.
function Keys:Stir(value)
	local batch = self.batch
	batch[#batch + 1] = tostring(value)
	self.readings = self.readings + 1
	if #batch >= Keys.BATCH then
		self.pool = ns.Hash.SHA256(self.pool .. concat(batch, "|")) or self.pool
		self.batch = {}
	end
end

function Keys:Ready() return self.readings >= Keys.NEED and (self.tries or 0) < Keys.TRIES end

-- Makes the key. `tag`: the BattleTag, so that two players never get one seed from poor readings; it is public in the guild, so no
-- protection against anybody. `taken(writer)`: true when the guild knows that key: it is dropped, and the next waits for NEW readings.
-- Returns the key, or nil and why: "noise" (too few readings), "taken".
function Keys:Make(yield, tag, taken)
	if not self:Ready() then return nil, "noise" end
	local more = ns.Hash.RandomBytes(32)
	if not more then return nil, "no bit library" end
	local seed = ns.Hash.SHA256("AzAccord/seed/4\0" .. tostring(tag or "") .. "\0" .. self.pool .. concat(self.batch, "|") .. more)
	self.pool, self.batch, self.readings = "AzAccord key pool", {}, 0
	local pk, why = ns.Ed25519.PublicKey(seed, yield)
	if not pk then return nil, why end
	if taken and taken(Revision.Writer(pk)) then self.tries = (self.tries or 0) + 1 return nil, "taken" end
	return keep(self, seed, "game", yield, pk)
end

-- The text of a seed, as the tool writes it.
function Keys.Text(seed)
	return concat({ Keys.PREFIX, Bytes.ToText(seed), sub(Bytes.ToText(ns.Hash.SHA256("AzAccord/paste/1\0" .. seed)), 1, 4) }, "-")
end

-- Takes a key made outside the game. Returns it, or nil and what is wrong with the text ("shape", "checksum").
function Keys:Paste(text, yield)
	local body = type(text) == "string" and text:gsub("%s+", ""):match("^" .. Keys.PREFIX .. "%-([%w+/]+)%-[%w+/]+$")
	local seed = body and Bytes.FromText(body)
	if not seed or #seed ~= 32 then return nil, "shape" end
	if Keys.Text(seed) ~= text:gsub("%s+", "") then return nil, "checksum" end
	return keep(self, seed, "outside", yield)
end

-- The announcement of character `guid` in the guild (the 9 bytes of Seal.Guild).
local function words(guild, guid, pk) return Keys.PURPOSE .. "\0" .. guild .. pk .. guid end
function Keys:Intro(guild, guid, yield)
	local key = self:Get()
	if not key then return nil, "key" end
	local sig, why = ns.Ed25519.Sign(words(guild, guid, key.pk), key.seed, key.pk, yield)
	if not sig then return nil, why end
	return { k = Bytes.ToText(key.pk), c = guid, g = Bytes.ToText(sig) }
end

-- The writer of an announcement that the character `sender` (from the game's server) made for this guild, or nil and why:
-- "sender" (it names somebody else), "key" (not a key of the group of prime order), "signature" (false).
function Keys.CheckIntro(intro, guild, sender, yield)
	if type(intro) ~= "table" or not Bytes.IsText(intro.k, 43) or not Bytes.IsText(intro.g, 86) or type(intro.c) ~= "string" then return nil, "shape" end
	if intro.c ~= sender then return nil, "sender" end
	local pk, sig = Bytes.FromText(intro.k), Bytes.FromText(intro.g)
	if not pk or not sig then return nil, "shape" end
	if not ns.Ed25519.Verify(sig, words(guild, intro.c, pk), pk, yield) then return nil, "signature" end
	if not ns.Ed25519.CheckKey(pk, yield) then return nil, "key" end
	return Revision.Writer(pk), pk
end
Keys.Guild = Seal.Guild
