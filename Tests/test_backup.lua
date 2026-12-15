-- Personal backup (M7.5; SPEC-11 §4): the player's own data to one text and back. A round trip restores the same data;
-- a damaged, truncated, foreign, other-version or other-account text is refused with its message and nothing changes;
-- other players' data never appears in the export; the token is never printed.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Backup end
local function S() return AzerothAccord.Store end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local DAY = 20260101   -- the day of the game's clock in the tests (Tests/mock/10_clock.lua)
local BOB, BOBALT, MAL = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000BAD"

-- A text that is the same for equal tables whatever the order of the keys.
local function canon(value, skip)
	local t = type(value)
	if t == "string" then return ("%q"):format(value) end
	if t ~= "table" then return tostring(value) end
	local keys = {}
	for k in pairs(value) do if not (skip and skip[k]) then keys[#keys + 1] = k end end
	table.sort(keys, function(a, b)
		if type(a) ~= type(b) then return type(a) < type(b) end
		return a < b
	end)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = "[" .. canon(k, skip) .. "]=" .. canon(value[k], skip) end
	return "{" .. table.concat(parts, ",") .. "}"
end
local LAST = { lastSeen = true }
-- everything a refused text must leave as it was: the saved tables and, on the new engine, the records that it shows (M30.5)
local function saved()
	local out = canon(AzerothAccordDB, LAST) .. canon(AzerothAccordCharDB, LAST)
	if Mock.engine then for _, set in ipairs(B().SETS) do out = out .. canon(S():Records(set)) end end
	return out
end

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Bob", level = 50, class = "MAGE", rank = 0, guid = BOB },
		{ name = "Bobalt", level = 30, class = "WARRIOR", rank = 4, guid = BOBALT },
		{ name = "Mallory", level = 20, class = "ROGUE", rank = 3, guid = MAL },
		{ name = "Altchar", level = 40, class = "PRIEST", rank = 4, guid = ALT },
	} }
end

-- A record of the guild. Today a table filled by hand; on the new engine (M30.5) a record of another player comes from that player's
-- computer, and one of the account's own is written here (annex B of SPEC-29: "a table filled by hand").
local SENDER = { [BOB] = "Bob", [BOBALT] = "Bobalt", [MAL] = "Mallory", [ALT] = "Altchar" }
local function rec(set, id, author, fields)
	local r = { id = id, author = author, rev = 1, time = GetServerTime() }
	for k, v in pairs(fields or {}) do r[k] = v end
	if Mock.engine then
		if author == ME then truthy(S():Put(set, id, fields), set .. " " .. id)
		else S():Accept(set, r, { sender = SENDER[author], dist = "GUILD" }) end
		return S():Get(set, id) or r
	end
	S():Records(set)[id] = r
	return r
end

-- A guild full of other players' data, and the player's own: an alt, a main, a Discord name, the theme, a recipe list.
local function fill()
	local Acc = A().Accounts
	Acc:Register{ guid = ALT, name = "Altchar", classID = 5, level = 40, guild = A().GuildKey:Current() }
	truthy(Acc:SetMain(ALT))
	truthy(A().Contacts:SetDiscord("me_on_discord"))
	truthy(A().Config:Set("account.settings.theme", "aurora"))
	truthy(A().Config:Set("account.settings.effects", false))
	truthy(S():Put("recipes", ME .. ":171", { char = ME, skillLine = 171, ids = { 2329, 2330 } }))
	-- the alt's own record, as the alt would have published it
	rec("accounts", ALT, ALT, { token = A().Config:Token(), chars = { { guid = ME, name = "Testchar" }, { guid = ALT, name = "Altchar" } } })
	-- other players
	rec("accounts", BOB, BOB, { token = "BOBTOKENBOBTOKENBOBTOKEN", chars = { { guid = BOB, name = "Bob" }, { guid = BOBALT, name = "Bobalt" } } })
	rec("accounts", BOBALT, BOBALT, { token = "BOBTOKENBOBTOKENBOBTOKEN", chars = { { guid = BOB, name = "Bob" }, { guid = BOBALT, name = "Bobalt" } } })
	rec("contacts", BOB, BOB, { account = "BOBTOKENBOBTOKENBOBTOKEN", battleTag = "Bob#1234", discord = "bob_disc" })
	rec("contacts", MAL, BOB, { account = "x", discord = "mallory_disc" })   -- relayed by an officer: still not mine
	rec("recipes", BOB .. ":164", BOB, { char = BOB, skillLine = 164, ids = { 1, 2 } })
	rec("coplay", ME .. ":" .. DAY, ME, { observer = ME, day = DAY, pairs = { [BOB .. ":" .. ME] = 30 } })
	rec("bankreq", ME .. ":1", ME, { requester = ME, kind = "withdraw", status = "open", itemID = 2589, count = 1, created = GetServerTime(),
		history = { { s = "open", by = ME, t = GetServerTime() } } })
	A().Accounts:MarkDirty()
	Acc:Publish()
	notNil(S():Get("accounts", ME))
end

local exported, before = nil, nil

describe("export (SPEC-11 §4.1-4.2)", function()
	before_boot(function() guild() end)

	it("is one line with the versioned header and the checksum, and holds only the player's own data", function()
		fill()
		local text, info = B():Export()
		notNil(text)
		matches(text, "^AZACCORD1:[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]:[A-Za-z0-9+/=]+$")
		eq(info.chars, 2)
		eq(info.records, 4, "the two accounts records, the contacts and the recipes of the player")
		local content = B().Decode(text)
		notNil(content)
		eq(content.v, 1)
		eq(content.account.token, A().Config:Token())
		eq(content.account.mains[GetNormalizedRealmName()], ALT)
		eq(content.account.settings.theme, "aurora")
		eq(content.account.settings.effects, false)
		eq(content.account.settings.discord, "me_on_discord")
		local all = canon(content)
		for _, other in ipairs({ BOB, BOBALT, MAL, "Bob", "Mallory", "bob_disc", "mallory_disc", "BOBTOKEN", tostring(DAY), "bankreq", "coplay" }) do
			falsy(all:find(other, 1, true), other .. " is not in the export")
		end
		-- every GUID and every name in it is a character of the account
		for guid in all:gmatch("Player%-%d+%-%x+") do truthy(guid == ME or guid == ALT, guid) end
		exported = text
		before = { token = content.account.token, chars = canon(content.account.chars), mains = canon(content.account.mains),
			settings = canon(content.account.settings), guilds = canon(content.guilds) }
	end)

	it("never prints the text or the token", function()
		fill()
		Mock.ClearOutput()
		local text = B():Export()
		B():Import(text)
		local out = table.concat(Mock.PlainOutput(), " ")
		falsy(out:find(A().Config:Token(), 1, true))
		falsy(out:find(text:sub(20, 60), 1, true))
		for _, line in ipairs(B():DebugLines()) do falsy(line:find(A().Config:Token(), 1, true)) end
	end)

	it("is refused in demo mode", function()
		Mock.Slash("/accord demo")
		local text, why = B():Export()
		isNil(text)
		eq(why, "demo")
		eq(B():Check(exported or "x").reason, "demo")
		Mock.Slash("/accord demo")
	end)
end)

describe("round trip on a new computer (SPEC-11 §4.4-4.5)", function()
	before_boot(function() guild() end)

	it("restores the same data", function()
		notNil(exported, "the export test ran first")
		A().Accounts:RegisterSelf()   -- at login (the automatic start is off in the tests)
		-- a new computer has its own token
		A().Config.db.account.token = "TkVXQ09NUFVURVJUT0tFTg=="
		local result = B():Check(exported)
		truthy(result.ok, result.reason)
		eq(result.preview.token, "replaced")
		eq(#result.preview.added, 1, "the alt is added; the character logged in is already there")
		local summary = B():Apply(result.content)
		notNil(summary)
		local db = A().Config.db.account
		eq(db.token, before.token)
		eq(canon(db.mains), before.mains)
		local back = B():Content()
		eq(canon(back.account.settings), before.settings)
		eq(back.account.chars[GetNormalizedRealmName()][ALT].name, "Altchar")
		eq(back.account.chars[GetNormalizedRealmName()][ALT].classID, 5)
		eq(A().Config:Get("account.settings.theme"), "aurora")
		eq(A().Contacts:OwnDiscord(), "me_on_discord")
		-- the own records are back, and republished from the restored rev on
		local key = A().GuildKey:Current()
		local recipe = S():Get("recipes", ME .. ":171")
		notNil(recipe)
		eq(canon(recipe.ids), canon({ 2329, 2330 }))
		if Mock.engine then   -- M30.5: nobody writes an alt's own record but the alt, which does at its login (annex B of SPEC-29)
			isNil(S():Get("accounts", ALT))
		else
			truthy(S():Get("accounts", ALT))
		end
		eq(S():Get("accounts", ME).token, before.token)
		eq(S():Get("contacts", ME).discord, "me_on_discord")
		-- the restored record is the one this account published: nothing new to publish, and a later write goes on from its version
		local next = Mock.NextRev("accounts", ME)
		truthy(A().Accounts:SetMain(ME))
		eq(S():Get("accounts", ME).rev, next)
		eq(summary.settings >= 3, true)
		-- the outbox was not touched by the import itself
		eq(#(AzerothAccordCharDB.outbox or {}), 0)
		notNil(key)
	end)

	it("a second import of the same text changes nothing more", function()
		truthy(B():Import(exported))
		local first = saved()
		local result = B():Check(exported)
		truthy(result.ok)
		eq(result.preview.token, "kept")
		local s = B():Apply(result.content)
		eq(s.records, 0)
		eq(s.settings, 0)
	end)

	it("accepts the text with spaces and line breaks in it", function()
		local broken = exported:sub(1, 30) .. "\n  " .. exported:sub(31, 80) .. "\r\n" .. exported:sub(81)
		truthy(B():Check(broken).ok)
	end)
end)

-- A backup text of any content, made the same way as the addon does (to forge the cases the addon never writes).
local function make(content, version)
	local C = A().Compat
	local cbor = C.CBOR.Encode(content)
	local body = C.Base64.Encode("\0" .. cbor)
	return "AZACCORD" .. (version or 1) .. ":" .. A().Hash.SHA256Hex(body):sub(1, 8) .. ":" .. body
end

local function goodContent()
	local realm = GetNormalizedRealmName()
	return { v = 1, made = GetServerTime(), account = { token = A().Config:Token(),
		chars = { [realm] = { [ME] = { name = "Testchar", level = 60, seen = GetServerTime() } } }, mains = {}, settings = {} }, guilds = {} }
end

describe("refusals (SPEC-11 §4.4): nothing changes", function()
	before_boot(function() guild() end)

	local function refused(text, reason, message, part)
		local snapshot = saved()
		local result = B():Check(text)
		falsy(result.ok)
		eq(result.reason, reason)
		if part then eq(result.part, part) end
		eq(B().Message(result), message)
		local ok, why = B():Import(text)
		isNil(ok)
		eq(why, reason)
		eq(saved(), snapshot, "nothing changed")
	end

	it("refuses what is not a backup", function()
		local M = L()
		refused("", "foreign", M["BACKUP_FOREIGN"])
		refused("hello", "foreign", M["BACKUP_FOREIGN"])
		refused("AZACCORD1:XYZ:abcd", "foreign", M["BACKUP_FOREIGN"])
		refused("AZACCORD1:ABCDEF12:abcd", "foreign", M["BACKUP_FOREIGN"], nil)   -- the checksum is lower case
		refused("AZACCORD0:abcdef12:abcd", "foreign", M["BACKUP_FOREIGN"])
		refused("AZACCORD1:abcdef12:" .. ("A"):rep(262144), "foreign", M["BACKUP_FOREIGN"])
	end)

	it("refuses a newer format", function()
		-- 2 is the format with the notes received (M14.5), 3 the one with the quiz decks and Santa keys (M15.5)
		refused(make(goodContent(), 4), "newer", L()["BACKUP_NEWER"])
		refused(make(goodContent(), 17), "newer", L()["BACKUP_NEWER"])
	end)

	it("refuses a text with one character changed, a truncated text and an undecodable body", function()
		fill()
		local text = B():Export()
		local at = 60
		local c = text:sub(at, at)
		local changed = text:sub(1, at - 1) .. (c == "A" and "B" or "A") .. text:sub(at + 1)
		refused(changed, "damaged", L()["BACKUP_DAMAGED"])
		refused(text:sub(1, #text - 12), "damaged", L()["BACKUP_DAMAGED"])
		refused(text:sub(1, 30), "damaged", L()["BACKUP_DAMAGED"])
		local body = A().Compat.Base64.Encode("\1not deflate at all")
		refused("AZACCORD1:" .. A().Hash.SHA256Hex(body):sub(1, 8) .. ":" .. body, "damaged", L()["BACKUP_DAMAGED"])
		local bad = goodContent()
		bad.v = 2
		refused(make(bad, 1), "damaged", L()["BACKUP_DAMAGED"], nil)
	end)

	it("refuses content Accord cannot use, naming the part", function()
		local M = L()
		local function unusable(mutate, part)
			local c = goodContent()
			mutate(c)
			refused(make(c), "unusable", M["BACKUP_UNUSABLE"]:format(M["BACKUP_PART_" .. part:upper()]), part)
		end
		unusable(function(c) c.account.token = "short" end, "token")
		unusable(function(c) c.account.chars = {} end, "characters")
		unusable(function(c) c.account.chars[GetNormalizedRealmName()]["not-a-guid"] = { name = "X" } end, "characters")
		unusable(function(c) c.account.chars[GetNormalizedRealmName()][ME].name = ("x"):rep(49) end, "characters")
		unusable(function(c) c.account.mains = { [GetNormalizedRealmName()] = BOB } end, "main")
		unusable(function(c) c.account.settings = { theme = "pink" } end, "settings")
		unusable(function(c) c.account.settings = { unknownKey = true } end, "settings")
		unusable(function(c) c.account.settings = { effects = "yes" } end, "settings")
		-- a record of another player, a record with a forged author, a record of a set that is never in a backup
		unusable(function(c) c.guilds["TestRealm/Accord"] = { contacts = { { id = BOB, author = BOB, rev = 1, time = 1, account = "x" } } } end, "records")
		unusable(function(c) c.guilds["TestRealm/Accord"] = { contacts = { { id = ME, author = BOB, rev = 1, time = 1, account = "x" } } } end, "records")
		unusable(function(c) c.guilds["TestRealm/Accord"] = { coplay = { { id = ME .. ":1", author = ME, rev = 1, time = 1 } } } end, "records")
		unusable(function(c) c.guilds["TestRealm/Accord"] = { recipes = { { id = ME .. ":171", author = ME, rev = 0, time = 1, char = ME, skillLine = 171 } } } end, "records")
		unusable(function(c) c.guilds["no slash"] = {} end, "records")
	end)

	it("takes a backup made while the sharing switches existed, and leaves them out (ADR 0031)", function()
		local c = goodContent()
		c.account.settings = { theme = "aurora", shareCoplay = false, shareAddons = false, shareAvailability = false,
			shareQuests = false }
		local result = B():Check(make(c))
		truthy(result.ok, result.reason)
		for _, s in ipairs(result.preview.settings) do falsy(s.key:find("share", 1, true), s.key) end
		notNil(B():Apply(result.content))
		eq(A().Config:Get("account.settings.theme"), "aurora")
		for key in pairs(A().Config.RETIRED) do isNil(AzerothAccordDB.settings[key], key) end
		-- and a value this computer still holds does not go into a new backup
		AzerothAccordDB.settings.shareCoplay = false
		isNil(B():Content().account.settings.shareCoplay)
	end)

	it("refuses a backup of another account", function()
		-- this computer knows another character than the one logged in, which the backup does not list
		A().Accounts:Register{ guid = "Player-1-0000C001", name = "Mine", classID = 1, level = 10 }
		local c = goodContent()
		c.account.token = "QUJDREVGR0hJSktMTU5PUA=="
		refused(make(c), "account", L()["BACKUP_OTHER_ACCOUNT"])
		-- the same token is this account: accepted
		truthy(B():Check(make(goodContent())).ok)
	end)

	it("refuses an import with read-only data", function()
		A().Config.readOnly.account = true
		local snapshot = saved()
		eq(B():Check(make(goodContent())).reason, "read-only")
		eq(B().Message("read-only"), L()["BACKUP_READONLY"])
		eq(saved(), snapshot)
		A().Config.readOnly.account = nil
	end)
end)

describe("preview (SPEC-11 §4.5)", function()
	before_boot(function() guild() end)

	it("never restores a record with an older rev, and lists what changes", function()
		fill()
		local text = B():Export()
		-- this computer moves on: the own contacts and recipes get newer revisions, the theme changes
		truthy(A().Contacts:SetDiscord("newer_name"))
		truthy(S():Put("recipes", ME .. ":171", { char = ME, skillLine = 171, ids = { 1 } }))
		truthy(A().Config:Set("account.settings.theme", "accord"))
		local contactsRev = S():Get("contacts", ME).rev
		local result = B():Check(text)
		truthy(result.ok)
		local p = result.preview
		eq(p.token, "kept")
		eq(#p.added, 0)
		eq(p.present, 2)
		eq(#p.guilds, 1)
		eq(p.guilds[1].restore, 0)
		eq(p.guilds[1].keep, 4)
		local themeLine
		for _, s in ipairs(p.settings) do if s.key == "theme" then themeLine = s end end
		eq(themeLine.old, "accord")
		eq(themeLine.new, "aurora")
		local lines = table.concat(B().PreviewLines(p), "\n")
		contains(lines, "theme: accord -> aurora")
		contains(lines, "0 restored, 4 kept")
		B():Apply(result.content)
		-- the newer record was not replaced; the Discord name of the backup is a setting, so it is published again
		eq(S():Get("contacts", ME).rev, contactsRev + 1)
		eq(S():Get("contacts", ME).discord, "me_on_discord")
		eq(canon(S():Get("recipes", ME .. ":171").ids), canon({ 1 }))
		eq(A().Config:Get("account.settings.theme"), "aurora")
	end)

	it("says when the character logged in is not in the backup", function()
		local c = goodContent()
		local realm = GetNormalizedRealmName()
		c.account.chars = { [realm] = { [ALT] = { name = "Altchar", level = 40 } } }
		local result = B():Check(make(c))
		truthy(result.ok)
		eq(result.preview.selfMissing, "Testchar")
		B():Apply(result.content)
		notNil(A().Config.db.account.chars[realm][ME], "the character logged in stays")
		notNil(A().Config.db.account.chars[realm][ALT])
	end)
end)

describe("the Backup card and the box (SPEC-11 §4.3)", function()
	before_boot(function() guild() end)

	it("/accord backup opens the Settings page with the card; Export fills the box, selected", function()
		fill()
		Mock.Slash("/accord backup")
		local f = A().SettingsView.frame
		notNil(f)
		truthy(f.backupCard:IsShown())
		truthy(f.backupExport:IsEnabled())
		truthy(f.backupImport:IsEnabled())
		local text = A().BackupBox:OpenExport()
		notNil(text)
		eq(A().BackupBox.frame.edit:GetText(), text)
		eq(A().BackupBox:Step(), "export")
		eq(said(A().BackupBox.frame.warning), L()["BACKUP_WARNING"])
		A().BackupBox:Hide()
		eq(A().BackupBox.frame.edit:GetText(), "", "nothing of the text stays after closing")
	end)

	it("Import: paste, Check, preview, Import", function()
		fill()
		local text = B():Export()
		local box = A().BackupBox
		box:OpenImport()
		eq(box:Step(), "paste")
		box.frame.edit:SetText("not a backup")
		box:Right()
		eq(box:Step(), "paste")
		eq(said(box.frame.status), L()["BACKUP_FOREIGN"])
		box.frame.edit:SetText(text)
		box:Right()
		eq(box:Step(), "preview")
		contains(box.frame.edit:GetText(), L()["BACKUP_PV_TITLE"])
		box:Left()
		eq(box:Step(), "paste")
		eq(box.frame.edit:GetText(), text, "Cancel goes back with the text pasted")
		box:Right()
		box:Right()
		eq(box:Step(), "done")
		matches(said(box.frame.status), "^Backup imported: %d+ characters, %d+ settings, %d+ records%.$")
		box:Hide()
	end)

	it("in demo mode the card says why there is no backup", function()
		Mock.Slash("/accord settings")
		Mock.Slash("/accord demo")
		local f = A().SettingsView.frame
		A().SettingsView:Refresh()
		falsy(f.backupExport:IsEnabled())
		falsy(f.backupImport:IsEnabled())
		eq(said(f.backupNote), L()["BACKUP_NO_DEMO"])
		Mock.Slash("/accord demo")
	end)
end)

describe("Italian", function()
	before_boot(function(M) guild() M.player.locale = "itIT" end)

	it("speaks Italian in the refusals and the preview", function()
		eq(B().Message("damaged"), "Il backup è danneggiato o incompleto: copia di nuovo tutto il testo.")
		eq(B().Message("foreign"), "Questo non è un backup di Azeroth Accord.")
		eq(B().Message({ reason = "unusable", part = "settings" }),
			"Questo backup contiene dati che Accord non può usare (le impostazioni). Non è cambiato nulla.")
		local result = B():Check(make(goodContent()))
		truthy(result.ok)
		local lines = B().PreviewLines(result.preview)
		eq(lines[1], "Questo backup cambia:")
		eq(lines[2], "Token dell'account: resta")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The to-do list and the blacklist (#523)
---------------------------------------------------------------------------------------------------------------------
local ZED, KEL, STRANGER = "Player-1-00000EED", "Player-1-00000CE1", "Player-1-00005555"

local function T() return AzerothAccord.Todo end
local function BL() return AzerothAccord.Blacklist end
local function personal() return AzerothAccord.Config.db.personal end

local function personalSetup()
	return function(M)
		M.features = { personal = true }
		guild()
	end
end

-- What a new computer has in the Personal file: nothing.
local function wipe() personal().todo, personal().blacklist = nil, nil end

local function write()
	A().Accounts:Register{ guid = ALT, name = "Altchar", classID = 5, level = 40 }
	truthy(T():Add({ text = "Buy arrows", due = "2099-12-31" }))
	Mock.Advance(5)   -- two tasks are never typed in the same second
	local done = T():Add({ text = "Repair" })
	truthy(T():SetDone(done.id, true))
	truthy(BL():Add({ name = "Zed Darkmoon", guid = ZED, why = "Ninja-looted the chest" }))
	truthy(BL():Add({ name = "Kel Varn", why = "Never paid" }))
end

local function names()
	local out = {}
	for _, e in ipairs(BL():List()) do out[#out + 1] = e.name .. ": " .. e.why end
	table.sort(out)
	return table.concat(out, " | ")
end

local function tasks()
	local out = {}
	for _, e in ipairs(T():List({ done = true })) do
		out[#out + 1] = ("%s/%s/%s/%s/%s"):format(e.t, tostring(e.c), tostring(e.due), tostring(e.done), tostring(e.at))
	end
	table.sort(out)
	return table.concat(out, " | ")
end

describe("to-dos and blacklist (#523): round trip", function()
	before_boot(personalSetup())

	it("carries both in a part of their own, keeps the format, and restores them on a new computer", function()
		write()
		personal().blacklist.list[1].seen = { whisper = GetServerTime() }
		local tasksBefore, namesBefore = tasks(), names()
		Mock.chat.ClearSent()
		local text, info = B():Export()
		notNil(text)
		eq(info.todo, 2)
		eq(info.blacklist, 2)
		matches(text, "^AZACCORD1:", "an older addon still reads the format; it never looks at the new part")
		local content = B().Decode(text)
		eq(#content.personal.todo, 2)
		eq(#content.personal.blacklist, 2)
		isNil(content.personal.blacklist[1].seen, "what was noticed stays here")
		isNil(content.personal.told)

		wipe()
		local result = B():Check(text)
		truthy(result.ok, result.reason)
		eq(result.preview.todo.add, 2)
		eq(result.preview.blacklist.add, 2)
		isNil(personal().blacklist, "Check writes nothing")
		isNil(personal().todo)
		local lines = table.concat(B().PreviewLines(result.preview), "\n")
		contains(lines, L()["BACKUP_PV_TODO"]:format(2, 0))
		contains(lines, L()["BACKUP_PV_BLACKLIST"]:format(2, 0))
		local summary = B():Apply(result.content)
		eq(summary.todo, 2)
		eq(summary.blacklist, 2)
		eq(summary.over, 0)
		eq(tasks(), tasksBefore)
		eq(names(), namesBefore)
		eq(BL():Match({ guid = ZED }).name, "Zed Darkmoon")
		eq(#Mock.chat.sent, 0, "nothing is sent")

		local again = B():Apply(B():Check(text).content)
		eq(again.todo, 0, "a second import adds nothing")
		eq(again.blacklist, 0)
		eq(tasks(), tasksBefore)
		eq(names(), namesBefore)
	end)

	it("imports an older backup without these parts and leaves the local lists alone", function()
		write()
		local tasksBefore, namesBefore = tasks(), names()
		local result = B():Check(make(goodContent()))
		truthy(result.ok, result.reason)
		isNil(result.preview.todo)
		isNil(result.preview.blacklist)
		local summary = B():Apply(result.content)
		eq(summary.todo, 0)
		eq(summary.blacklist, 0)
		eq(tasks(), tasksBefore)
		eq(names(), namesBefore)
	end)

	it("ignores a part and a field it does not know", function()
		wipe()
		local c = goodContent()
		c.future = { 1 }
		c.personal = { diary = { "x" }, todo = { { t = "Fish", colour = "red" } } }
		local result = B():Check(make(c))
		truthy(result.ok, result.reason)
		eq(B():Apply(result.content).todo, 1)
		isNil(personal().todo.list[1].colour, "never copied")
	end)

	it("merges: what is here stays, what is missing is added", function()
		wipe()
		write()
		local text = B():Export()
		-- this computer moves on: a reason rewritten, a task rewritten, entries removed, new entries of its own
		for _, e in ipairs(BL():List()) do
			if e.name == "Zed Darkmoon" then truthy(BL():Edit(e.id, "newer reason")) end
			if e.name == "Kel Varn" then truthy(BL():Remove(e.id)) end
		end
		truthy(BL():Add({ name = "Local Only", why = "mine" }))
		for _, e in ipairs(T():List({ done = true })) do
			if e.t == "Buy arrows" then truthy(T():Edit(e.id, { text = "Buy bullets", due = "2099-12-31" })) end
			if e.t == "Repair" then truthy(T():Remove(e.id)) end
		end
		Mock.Advance(5)
		truthy(T():Add({ text = "Local task" }))

		local result = B():Check(text)
		eq(result.preview.blacklist.add, 1)
		eq(result.preview.blacklist.keep, 1)
		eq(result.preview.todo.add, 1)
		eq(result.preview.todo.keep, 1, "a rewritten task is the same task")
		B():Apply(result.content)
		eq(names(), "Kel Varn: Never paid | Local Only: mine | Zed Darkmoon: newer reason")
		local open = {}
		for _, e in ipairs(T():List({ done = true })) do open[#open + 1] = e.t end
		table.sort(open)
		eq(table.concat(open, " | "), "Buy bullets | Local task | Repair")
	end)

	it("takes the same person by GUID, else by name; a different GUID is somebody else", function()
		wipe()
		truthy(BL():Add({ name = "Zed Darkmoon", why = "by name only" }))
		truthy(BL():Add({ name = "Renamed Now", guid = KEL, why = "by guid" }))
		local realm = personal().blacklist.list[1].realm
		local c = goodContent()
		c.personal = { blacklist = {
			{ name = "zed darkmoon", realm = realm, guid = ZED, why = "other" },
			{ name = "Old Name", realm = "Elsewhere", guid = KEL, why = "other" },
			{ name = "Renamed Now", realm = realm, guid = STRANGER, why = "a namesake" },
		} }
		local p = B():Check(make(c)).preview.blacklist
		eq(p.keep, 2)
		eq(p.add, 1)
	end)

	it("never drops a local entry from a full list, and says what did not fit", function()
		wipe()
		for i = 1, T().MAX - 1 do truthy(T():Add({ text = "task " .. i })) end
		local c = goodContent()
		c.personal = { todo = { { t = "one" }, { t = "two" }, { t = "three" } } }
		local result = B():Check(make(c))
		eq(result.preview.todo.add, 1)
		eq(result.preview.todo.over, 2)
		contains(table.concat(B().PreviewLines(result.preview), "\n"), L()["BACKUP_PV_TODO_FULL"]:format(2, T().MAX))
		local summary = B():Apply(result.content)
		eq(summary.todo, 1)
		eq(summary.over, 2)
		eq(#T():List(), T().MAX)
		truthy(T():Get(1))
	end)

	it("refuses an unusable to-do list or blacklist, and changes nothing", function()
		wipe()
		local function bad(part, value)
			local c = goodContent()
			c.personal = { [part] = value }
			local snapshot = saved()
			local result = B():Check(make(c))
			falsy(result.ok)
			eq(result.reason, "unusable")
			eq(result.part, part)
			eq(B().Message(result), L()["BACKUP_UNUSABLE"]:format(L()["BACKUP_PART_" .. part:upper()]))
			eq(saved(), snapshot)
			isNil(personal()[part])
		end
		bad("todo", "x")
		bad("todo", { { t = "" } })
		bad("todo", { { t = ("x"):rep(121) } })
		bad("todo", { { t = "a", c = "nobody" } })
		bad("todo", { { t = "a", due = 20260231 } })
		bad("blacklist", { { name = "Zed", realm = "R" } })                      -- no reason
		bad("blacklist", { { name = "Zed|H", realm = "R", why = "x" } })
		bad("blacklist", { { name = "Zed", realm = "R", why = ("x"):rep(121) } })
		bad("blacklist", { { name = "Zed", realm = "R", why = "x", guid = "nobody" } })
		local many = {}
		for i = 1, BL().MAX + 1 do many[i] = { name = "Zed", realm = "R", why = "x" } end
		bad("blacklist", many)
	end)

	it("leaves them out, and says so, when the Personal file is read-only", function()
		wipe()
		write()
		local text = B():Export()
		wipe()
		A().Config.readOnly.personal = true
		local result = B():Check(text)
		truthy(result.ok, "the rest still imports")
		truthy(result.preview.todo.blocked)
		contains(table.concat(B().PreviewLines(result.preview), "\n"), L()["BACKUP_PV_PERSONAL_BLOCKED"])
		local summary = B():Apply(result.content)
		eq(summary.todo, 0)
		eq(summary.blacklist, 0)
		isNil(personal().todo)
		isNil(personal().blacklist)
		A().Config.readOnly.personal = nil
	end)

	it("shows a restored task of a character not logged in here yet, and lets it be edited", function()
		wipe()
		isNil(A().Characters:Get(ALT))
		local c = goodContent()
		c.account.chars[GetNormalizedRealmName()][ALT] = { name = "Altchar" }
		c.personal = { todo = { { t = "Send herbs", c = ALT } } }
		B():Apply(B():Check(make(c)).content)
		local e = T():List()[1]
		eq(e.char, "Altchar")
		truthy(T():Edit(e.id, { text = "Send all the herbs", char = ALT }))
		local choices = A().TodoView.Choices(ALT)
		eq(choices[#choices].id, ALT)
	end)

	it("stays inside the size limits with both lists full", function()
		wipe()
		A().Accounts:RegisterSelf()
		for i = 1, T().MAX do truthy(T():Add({ text = (("task %d "):format(i) .. ("abcdefgh "):rep(20)):sub(1, 120) })) end
		for i = 1, BL().MAX do
			local why = {}
			for k = 1, 24 do why[k] = ("%04x"):format((i * 7919 + k * 104729) % 65536) end
			truthy(BL():Add({ name = ("Player %04d"):format(i), guid = ("Player-1-%08X"):format(1000 + i),
				why = table.concat(why, " "):sub(1, 120) }))
		end
		local text, info = B():Export()
		notNil(text, tostring(info))
		truthy(#text <= B().MAX_TEXT)
		wipe()
		local result = B():Check(text)
		truthy(result.ok, result.reason)
		local summary = B():Apply(result.content)
		eq(summary.todo, T().MAX)
		eq(summary.blacklist, BL().MAX)
	end)
end)

describe("to-dos and blacklist (#523): the warning", function()
	before_boot(personalSetup())

	it("warns on the card and in the box before the copy, only while the blacklist has somebody", function()
		wipe()
		truthy(T():Add({ text = "Fish" }))
		Mock.Slash("/accord backup")
		local f = A().SettingsView.frame
		eq(said(f.backupWarning), L()["BACKUP_WARNING"])
		isNil(B():PeopleWarning())
		notNil(A().BackupBox:OpenExport())
		eq(said(A().BackupBox.frame.warning), L()["BACKUP_WARNING"])
		A().BackupBox:Hide()

		truthy(BL():Add({ name = "Zed Darkmoon", why = "Ninja-looted the chest" }))
		local warning = L()["BACKUP_WARNING"] .. "\n" .. L()["BACKUP_WARNING_PEOPLE"]:format(1)
		Mock.Slash("/accord backup")
		eq(said(f.backupWarning), warning)
		notNil(A().BackupBox:OpenExport())
		eq(said(A().BackupBox.frame.warning), warning)
		contains(said(A().BackupBox.frame.status), L()["BACKUP_EXPORT_PERSONAL"]:format(1, 1))
		A().BackupBox:Hide()
		eq(#Mock.errors, 0)
	end)

	it("says what came in with the import", function()
		wipe()
		write()
		local text = B():Export()
		wipe()
		local box = A().BackupBox
		box:OpenImport()
		box.frame.edit:SetText(text)
		box:Right()
		box:Right()
		eq(box:Step(), "done")
		contains(said(box.frame.status), L()["BACKUP_DONE_PERSONAL"]:format(2, 2))
		box:Hide()
		eq(#Mock.errors, 0)
	end)
end)
