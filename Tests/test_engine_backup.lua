-- The personal backup on the new sync engine (M30.5; Data/Backup.lua, SPEC-29 §7.1, §8.6, §10.3). The engine is asked for with
-- Mock.useEngine, so this file runs on it also when the rest of the suite does not (AZACCORD_ENGINE). The cases that are the same on
-- both engines (the text, the refusals, the card) are in test_backup.lua.
--
--   what is in it     the own records of the present guild come from the engine; never the private key, never the officers' data
--   what comes back   a record is written as a new version of this computer, only where the engine holds nothing as late as the
--                     backup's: no deleted record, no older version over a newer one
--   what still opens  a backup made by today's addon (versions 1, 2, 3)
local function A() return AzerothAccord end
local function B() return AzerothAccord.Backup end
local function S() return AzerothAccord.Store end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local BOB = "Player-1-00000B0B"
local SEED, PUBLIC = "SECRETSEEDOFTHISCOMPUTER0123456789", "PUBLICKEYOFTHISCOMPUTER0123456789"
local NOTE = "OFFICERNOTETHATNOMEMBERSEES"

local function canon(value)
	local t = type(value)
	if t == "string" then return ("%q"):format(value) end
	if t ~= "table" then return tostring(value) end
	local keys = {}
	for k in pairs(value) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) if type(a) ~= type(b) then return type(a) < type(b) end return a < b end)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = "[" .. canon(k) .. "]=" .. canon(value[k]) end
	return "{" .. table.concat(parts, ",") .. "}"
end

local function setup(rank)
	return function(M)
		M.useEngine = true
		M.guild.Set{ name = "Accord", myRank = rank or 1, members = {
			{ name = "Bob", level = 50, class = "MAGE", rank = 0, guid = BOB },
			{ name = "Altchar", level = 40, class = "PRIEST", rank = 4, guid = ALT },
		} }
	end
end

-- The recipes, as the engine shows them (an import publishes the accounts and the contacts of the account again, as it always did).
local function shown() return canon(S():Records("recipes")) end

-- A backup text of any content, made the way the addon does (the cases that today's addon writes, and the ones it does not).
local function make(content, version)
	local C = A().Compat
	local body = C.Base64.Encode("\0" .. C.CBOR.Encode(content))
	return "AZACCORD" .. (version or 1) .. ":" .. A().Hash.SHA256Hex(body):sub(1, 8) .. ":" .. body
end

local function content(guilds)
	local realm = GetNormalizedRealmName()
	return { v = 1, made = GetServerTime(), account = { token = A().Config:Token(), mains = {}, settings = {},
		chars = { [realm] = { [ME] = { name = "Testchar", level = 60, seen = GetServerTime() }, [ALT] = { name = "Altchar", level = 40, seen = GetServerTime() } } } },
		guilds = guilds or {} }
end

-- The server clock a day or a year on: the game's timers do not run through it (Mock.Advance would, tick by tick).
-- The character logged in is known to the account (at login; the automatic start is off in the tests)
local function login() A().Accounts:RegisterSelf() end
local function later(seconds) Mock.SetServerTime(GetServerTime() + seconds) end

local function recipe(char, ids, extra)
	local r = { char = char, skillLine = 171, ids = ids }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

describe("the engine's records in the backup", function()
	before_boot(setup(1))

	it("carries the own records, and never the private key nor the officers' data", function()
		login()
		AzerothAccordVaultDB = AzerothAccordVaultDB or { format = 1 }
		AzerothAccordVaultDB.key = { seed = SEED, pk = PUBLIC }
		A().Accounts:Register{ guid = ALT, name = "Altchar", classID = 5, level = 40, guild = A().GuildKey:Current() }
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 2329 })))
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 2329, 2330 })))   -- a second version: its `rev` is a stamp
		truthy(S():Get("recipes", ME .. ":171").rev > 1000000)
		truthy(A().Contacts:SetDiscord("me_on_discord"))
		truthy(S():Put("onotes", ME, { char = ME, text = NOTE }), "an officer's note is in the engine")
		A().Accounts:MarkDirty()
		A().Accounts:Publish()
		local text, info = B():Export()
		notNil(text)
		eq(info.records, 3, "the accounts record, the contacts record and the recipes")
		local c = B().Decode(text)
		local all = canon(c)
		falsy(all:find(SEED, 1, true), "no private key")
		falsy(all:find(PUBLIC, 1, true), "no key of this computer")
		falsy(all:find(NOTE, 1, true), "no officers' data")
		falsy(text:find(SEED, 1, true))
		local key = A().GuildKey:Current()
		for set in pairs(c.guilds[key]) do truthy(set == "accounts" or set == "contacts" or set == "recipes", "no other set: " .. set) end
		eq(#c.guilds[key].recipes, 1)
		eq(canon(c.guilds[key].recipes[1].ids), canon({ 2329, 2330 }))
		truthy(c.guilds[key].recipes[1].rev == 1, "a stamp of ten digits is not a version number of today's addon")
		falsy(c.guilds[key].recipes[1].del)
	end)

	it("holds no mark of a deletion", function()
		login()
		truthy(S():Put("contacts", ME, { account = A().Config:Token(), battleTag = "Me#1234" }))
		truthy(S():Put("contacts", ME, { del = true }))
		truthy(S():Get("contacts", ME).del)
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 1 })))
		truthy(S():Put("recipes", ME .. ":171", { char = ME, skillLine = 171, del = true }))
		local c = B().Decode((B():Export()))
		eq(c.guilds[A().GuildKey:Current()], nil, "nothing of the three sets is alive")
	end)

	it("an import never touches the private key", function()
		login()
		AzerothAccordVaultDB = AzerothAccordVaultDB or { format = 1 }
		AzerothAccordVaultDB.key = { seed = SEED, pk = PUBLIC }
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 1 })))
		local text = B():Export()
		later(86400)
		local summary, why, part = B():Import(text)
		truthy(summary, tostring(why) .. " " .. tostring(part))
		eq(AzerothAccordVaultDB.key.seed, SEED)
		eq(AzerothAccordVaultDB.key.pk, PUBLIC)
	end)

	it("says to wait while the engine has not read the guild's file, and changes nothing", function()
		login()
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 1 })))
		local text = B():Export()
		A().Engine.Live.Opening = function() return true end
		local out, why = B():Export()
		isNil(out) eq(why, "wait")
		eq(B().Message(why), L()["BACKUP_WAIT"])
		local before = shown()
		local result = B():Check(text)
		falsy(result.ok) eq(result.reason, "wait")
		isNil((B():Apply(B().Decode(text))))
		eq(shown(), before)
	end)
end)

describe("a backup that is put back on the engine", function()
	before_boot(setup(3))

	it("made by today's addon (versions 1, 2, 3) opens, and its records come back as new versions", function()
		login()
		local key = A().GuildKey:Current()
		local old = GetServerTime() - 30 * 86400
		local c = content({ [key] = {
			recipes = { { id = ME .. ":171", author = ME, rev = 3, time = old, char = ME, skillLine = 171, ids = { 7, 8 } } },
			contacts = { { id = ME, author = ME, rev = 2, time = old, account = A().Config:Token(), discord = "old_name" } } } })
		local result = B():Check(make(c))
		truthy(result.ok, tostring(result.reason))
		eq(result.preview.guilds[1].restore, 2)
		local summary = B():Apply(result.content)
		notNil(summary)
		eq(canon(S():Get("recipes", ME .. ":171").ids), canon({ 7, 8 }))
		eq(S():Get("recipes", ME .. ":171").author, ME)
		isNil(S():Get("recipes", ME .. ":171").del)
	end)

	it("an alt's recipes come back once the account knows the alt; its own accounts record waits for the alt", function()
		login()
		local key = A().GuildKey:Current()
		A().Accounts:Register{ guid = ALT, name = "Altchar", classID = 5, level = 40, guild = key }
		A().Accounts:MarkDirty()
		A().Accounts:Publish()
		local old = GetServerTime() - 86400
		local c = content({ [key] = {
			accounts = { { id = ALT, author = ALT, rev = 4, time = old, token = A().Config:Token(), chars = { { guid = ME }, { guid = ALT } } } },
			recipes = { { id = ALT .. ":171", author = ALT, rev = 1, time = old, char = ALT, skillLine = 171, ids = { 5 } } } } })
		local text = make(c)
		-- nobody has said yet that the alt is of this account: its recipes are not ours to write
		local result = B():Check(text)
		truthy(result.ok, tostring(result.reason))
		eq(result.preview.guilds[1].restore, 0)
		B():Apply(result.content)
		isNil(S():Get("recipes", ALT .. ":171"))
		isNil(S():Get("accounts", ALT), "nobody writes an alt's own record but the alt")
		-- the alt's own record comes (the guild had it, or the alt logged in)
		truthy(S():Accept("accounts", { id = ALT, author = ALT, rev = 1, time = GetServerTime(), token = A().Config:Token(),
			chars = { { guid = ME }, { guid = ALT } } }, { sender = "Altchar", dist = "GUILD" }))
		result = B():Check(text)
		eq(result.preview.guilds[1].restore, 1)
		B():Apply(result.content)
		eq(canon(S():Get("recipes", ALT .. ":171").ids), canon({ 5 }))
		eq(S():Get("recipes", ALT .. ":171").author, ME, "written here, for the alt")
	end)

	it("a year old text brings back no deleted record", function()
		login()
		local id = ME .. ":171"
		truthy(S():Put("recipes", id, recipe(ME, { 1, 2 })))
		local text = B():Export()
		later(86400)
		truthy(S():Put("recipes", id, { char = ME, skillLine = 171, del = true }))
		truthy(S():Get("recipes", id).del)
		later(365 * 86400)
		local result = B():Check(text)
		truthy(result.ok)
		eq(result.preview.guilds[1].restore, 0)
		local before = shown()
		B():Apply(result.content)
		truthy(S():Get("recipes", id).del, "still deleted")
		eq(shown(), before)
		-- nor after the mark was swept: the version that is shown is the one that was last written
		truthy(B():Import(text))
		truthy(S():Get("recipes", id).del)
	end)

	it("a deletion in a backup removes only what is alive and earlier", function()
		login()
		local key = A().GuildKey:Current()
		local id = ME .. ":171"
		local c = content({ [key] = { recipes = { { id = id, author = ME, rev = 5, time = GetServerTime() + 100, char = ME, skillLine = 171, del = true } } } })
		B():Apply(B().Decode(make(c)))      -- nothing is here: nothing to delete, and no record is made of it
		isNil(S():Get("recipes", id))
		truthy(S():Put("recipes", id, recipe(ME, { 1 })))
		c = content({ [key] = { recipes = { { id = id, author = ME, rev = 5, time = GetServerTime() - 100, char = ME, skillLine = 171, del = true } } } })
		B():Apply(B().Decode(make(c)))      -- a deletion earlier than the version that is here
		eq(canon(S():Get("recipes", id).ids), canon({ 1 }))
		c = content({ [key] = { recipes = { { id = id, author = ME, rev = 5, time = GetServerTime() + 100, char = ME, skillLine = 171, del = true } } } })
		B():Apply(B().Decode(make(c)))
		truthy(S():Get("recipes", id).del, "a later deletion counts")
	end)

	it("an older text puts no older version over a newer one", function()
		login()
		local id = ME .. ":171"
		truthy(S():Put("recipes", id, recipe(ME, { 1, 2 })))
		local text = B():Export()
		later(86400)
		truthy(S():Put("recipes", id, recipe(ME, { 1, 2, 3 })))
		local result = B():Check(text)
		truthy(result.ok)
		eq(result.preview.guilds[1].restore, 0)
		eq(result.preview.guilds[1].keep, 1, "the recipes")
		local before = shown()
		B():Apply(result.content)
		eq(canon(S():Get("recipes", id).ids), canon({ 1, 2, 3 }))
		eq(shown(), before, "nothing was written")
	end)

	it("a record that the engine lost with the guild's file comes back from the text", function()
		login()
		local id = ME .. ":171"
		truthy(S():Put("recipes", id, recipe(ME, { 9 })))
		local text = B():Export()
		later(86400)
		AzerothAccordVaultDB.key = { seed = SEED, pk = PUBLIC }
		A().GuildKey:Clear()          -- Clear guild data: nothing is known of the recipe now
		isNil(S():Get("recipes", id))
		local summary = B():Import(text)
		notNil(summary)
		eq(canon(S():Get("recipes", id).ids), canon({ 9 }))
		eq(AzerothAccordVaultDB.key.seed, SEED, "the key stayed through both")
	end)

	it("a damaged or cut text changes nothing: not the records, not the key", function()
		login()
		AzerothAccordVaultDB = AzerothAccordVaultDB or { format = 1 }
		AzerothAccordVaultDB.key = { seed = SEED, pk = PUBLIC }
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 1 })))
		local text = B():Export()
		later(86400)
		truthy(S():Put("recipes", ME .. ":171", recipe(ME, { 1, 2 })))
		local before, key = shown(), canon(AzerothAccordVaultDB.key)
		local c = text:sub(60, 60)
		for _, bad in ipairs({ text:sub(1, 59) .. (c == "A" and "B" or "A") .. text:sub(61), text:sub(1, #text - 12), text:sub(1, 30) }) do
			local ok, why = B():Import(bad)
			isNil(ok) eq(why, "damaged")
			eq(shown(), before)
			eq(canon(AzerothAccordVaultDB.key), key)
		end
	end)
end)
