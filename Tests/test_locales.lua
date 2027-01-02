-- The interface languages (M6.2, ADR 0015; nine tables since M23.2, ADR 0039, SPEC-27 §11): every table has the English
-- keys (a missing one only while the file says `complete = false`), the same placeholders in the same order, the same
-- colour and link codes, nothing identical to English outside its language's short list, every key the code reads
-- exists; the client locales map to their table; the language setting offers only complete tables the client can draw
-- and takes effect after a reload; every view is drawn under each client locale, with a width report.

-- The 25 languages of SPEC-27 §2, in the menu's order (M34, issue #665); a table is read once its file exists, the nine of M23
-- first. The language steps of M34 add their file and nothing here: the list is Locales.LANGS and the files there are.
local ALL_CODES = { "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN",
	"idID", "jaJP", "plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" }
local NINE = { "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN" }
-- The tables that exist: the nine of M23, and each new one once its file is in the TOC (Mock.ReadSource sees what loaded).
local function tablesPresent()
	local out = {}
	for i, code in ipairs(ALL_CODES) do
		if i <= #NINE or Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua") then out[#out + 1] = code end
	end
	return out
end
-- The tables whose width check fails the test instead of only reporting (LANG-61): a language joins when it is translated
-- and its views are clean (M23.3-M23.6).
local WIDTH_STRICT = { itIT = true, frFR = true, deDE = true, esES = true, ptBR = true, ruRU = true, koKR = true, zhCN = true, zhTW = true, ukUA = true, elGR = true, viVN = true, idID = true, jaJP = true, plPL = true, csCZ = true, roRO = true, huHU = true, trTR = true, nlNL = true, svSE = true, daDK = true, nbNO = true, fiFI = true }

local W = T.include("widgets.lua")

local function readSource(name)
	local text = Mock.ReadSource("AzerothAccord/Locale/" .. name)
	if not text then fail("Locale/" .. name .. " was not loaded") end
	return text
end

-- Runs a locale file against stand-ins for AceLocale (English) and for ns.Locales.Register (the others) and returns its
-- plain table of strings and what it registered ({ complete }).
local cache = {}
local function loadLocale(code)
	if cache[code] then return cache[code].strings, cache[code].meta end
	local tbl, meta = {}, { complete = true }
	local ns = { Locales = { Register = function(c, m, fn)
		eq(c, code, "Locale/" .. code .. ".lua registers its own code")
		meta = m
		fn(tbl)
	end } }
	local env = { LibStub = function() return { NewLocale = function() return tbl end } end }
	local chunk = assert(loadstring(readSource(code .. ".lua"), "@Locale/" .. code .. ".lua"))
	setfenv(chunk, env)
	chunk("AzerothAccord", ns)
	cache[code] = { strings = tbl, meta = meta }
	return tbl, meta
end

local SAME
local function sameList(code)
	if not SAME then SAME = assert(loadstring(Mock.ReadFixture("locale_same.lua")))() end
	return SAME[code] or {}
end

local function keysOf(t)
	local out = {}
	for k in pairs(t) do out[#out + 1] = k end
	table.sort(out)
	return out
end

-- "%d of %d %s" -> { "%d", "%d", "%s" } in order (a literal %% is not a placeholder).
local function placeholders(s)
	local out = {}
	s = s:gsub("%%%%", "")
	for p in s:gmatch("%%[%-%+ #0]*%d*%.?%d*[sdfxXq]") do out[#out + 1] = p end
	return table.concat(out, " ")
end

local function codes(s)
	local out = {}
	s = s:gsub("||", "")   -- a shown pipe, not a code
	for c in s:gmatch("|c%x%x%x%x%x%x%x%x") do out[#out + 1] = "|c" end
	for _ in s:gmatch("|r") do out[#out + 1] = "|r" end
	for _ in s:gmatch("|[THn]") do out[#out + 1] = "|x" end
	return table.concat(out, " ")
end

-- The problems of one table against English (SPEC-27 §11): a key English does not have, a key missing from a table that
-- says it is complete, a table that has every key but says it is not, a placeholder or a code that differs, a string
-- identical to English that is not in the language's list. Returns a sorted list of lines.
local function tableProblems(code, en, tbl, meta, same, fewKeys)
	local out = {}
	local missing = 0
	-- a language with three plural forms carries every `_FEW` key the Russian table has (LANG-65, M34)
	for _, k in ipairs(fewKeys or {}) do
		if tbl[k] == nil then
			missing = missing + 1
			if meta.complete then out[#out + 1] = code .. ": " .. k .. " is missing (a plural form of three)" end
		end
	end
	for k in pairs(tbl) do
		-- `_FEW`: the second plural form of a language with three (Russian), next to English `_ONE` (LANG-65)
		local few = k:sub(-4) == "_FEW" and en[k:sub(1, -5) .. "_ONE"] ~= nil
		if en[k] == nil and not few then out[#out + 1] = code .. ": " .. k .. " is not an English key" end
	end
	for k, v in pairs(en) do
		local t = tbl[k]
		if t == nil then
			missing = missing + 1
			if meta.complete then out[#out + 1] = code .. ": " .. k .. " is missing" end
		else
			if placeholders(t) ~= placeholders(v) then out[#out + 1] = code .. ": placeholders of " .. k end
			if codes(t) ~= codes(v) then out[#out + 1] = code .. ": codes of " .. k end
			if t == v and code ~= "enUS" and not same[k] then
				out[#out + 1] = code .. ": " .. k .. " is identical to English: translate it or list it in Tests/fixtures/locale_same.lua"
			end
		end
	end
	if missing == 0 and not meta.complete then
		out[#out + 1] = code .. ": every key is there but the file says complete = false (python -X utf8 tools/locale_status.py --write)"
	end
	for k in pairs(same) do
		if en[k] == nil then out[#out + 1] = code .. ": the list of identical strings names a key that no longer exists: " .. k end
	end
	table.sort(out)
	return out
end

describe("the locale tables", function()
	it("are the 25 of SPEC-27 §2 in the menu's order; each table that exists is registered under its own code", function()
		local A = AzerothAccord
		local listed = {}
		for i, lang in ipairs(A.Locales.LANGS) do listed[i] = lang.code end
		deepEq(listed, ALL_CODES)
		for _, code in ipairs(tablesPresent()) do loadLocale(code) end
		truthy(#keysOf(loadLocale("enUS")) > 300, "the English table was really read")
		eq(loadLocale("enUS")["SET_LANG"], "Language")
	end)

	it("have exactly the English keys, placeholders and codes, and nothing identical to English by accident", function()
		local en = loadLocale("enUS")
		local problems = {}
		for _, code in ipairs(tablesPresent()) do
			if code ~= "enUS" then
				local tbl, meta = loadLocale(code)
				local few
				if AzerothAccord.Locales.PLURAL_RULES[code] then
					few = {}
					for k in pairs(loadLocale("ruRU")) do
						if k:sub(-4) == "_FEW" and en[k:sub(1, -5) .. "_ONE"] ~= nil then few[#few + 1] = k end
					end
				end
				for _, line in ipairs(tableProblems(code, en, tbl, meta, sameList(code), few)) do problems[#problems + 1] = line end
			end
		end
		deepEq(problems, {})
	end)

	it("every table is complete since M23.6: Italian, French, German, Spanish, Portuguese, Russian, Korean and Chinese", function()
		for _, code in ipairs({ "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN" }) do
			local tbl, m = loadLocale(code)
			eq(m.complete, true, code)
			eq(#keysOf(tbl) > 4000, true, code)
		end
	end)

	it("the check fails on a key missing from a complete table, an extra key, a changed placeholder or code", function()
		local en = { A = "One %s", B = "|cffff0000Red|r", C = "Same", D = "Two" }
		local good = { A = "Uno %s", B = "|cffff0000Rosso|r", C = "Same", D = "Due" }
		deepEq(tableProblems("xxXX", en, good, { complete = true }, { C = true }), {})
		local broken = { A = "Uno %d", B = "Rosso", C = "Same", E = "Extra" }
		deepEq(tableProblems("xxXX", en, broken, { complete = true }, {}), {
			"xxXX: C is identical to English: translate it or list it in Tests/fixtures/locale_same.lua",
			"xxXX: D is missing", "xxXX: E is not an English key", "xxXX: codes of B", "xxXX: placeholders of A" })
		-- an incomplete table may miss keys, but a full one must say so
		deepEq(tableProblems("xxXX", en, { A = "Uno %s" }, { complete = false }, {}), {})
		eq(#tableProblems("xxXX", en, good, { complete = false }, { C = true }), 1)
	end)

	it("hold only non-empty strings under upper-case keys, with no stray space at the end", function()
		for _, code in ipairs(tablesPresent()) do
			for k, v in pairs(loadLocale(code)) do
				matches(k, "^[A-Z][A-Z0-9_]*$", code .. " key")
				eq(type(v), "string", code .. " " .. k)
				-- SENTENCE_SEP is the separator itself: a space, or nothing in Chinese (LANG-67)
				local sep = k == "SENTENCE_SEP"
				truthy(sep or v ~= "", code .. " " .. k .. " is empty")
				-- ASCII spaces only: %s follows the C locale, which may take the last byte of "à" for a space
				local last = v:byte(-1)
				falsy(not sep and (last == 32 or (last >= 9 and last <= 13)), code .. " " .. k .. " ends with a space")
			end
		end
	end)

	it("format with sample arguments in every language", function()
		for _, code in ipairs(tablesPresent()) do
			for k, v in pairs(loadLocale(code)) do
				local args = {}
				for p in v:gsub("%%%%", ""):gmatch("%%[%-%+ #0]*%d*%.?%d*([sdfxXq])") do args[#args + 1] = (p == "s" or p == "q") and "x" or 7 end
				local ok, err = pcall(string.format, v, unpack(args))
				truthy(ok, code .. " " .. k .. " does not format: " .. tostring(err))
			end
		end
	end)
end)

describe("the client locales (SPEC-27 §2, §4.2)", function()
	it("map to one table each: zhTW to its own, esMX to esES, ptPT to ptBR, enGB and any other (nlNL, plPL, jaJP...) to English", function()
		local Lc = AzerothAccord.Locales
		local want = { enUS = "enUS", enGB = "enUS", itIT = "itIT", frFR = "frFR", deDE = "deDE", esES = "esES", esMX = "esES",
			ptBR = "ptBR", ptPT = "ptBR", ruRU = "ruRU", koKR = "koKR", zhCN = "zhCN", zhTW = "zhTW", nlNL = "enUS", plPL = "enUS",
			jaJP = "enUS", ukUA = "enUS", xxXX = "enUS" }
		for client, code in pairs(want) do eq(Lc.ClientTable(client), code, client) end
	end)

	it("Automatic picks the client's table only when it is complete and drawable; a choice wins over the client", function()
		local Lc = AzerothAccord.Locales
		eq(Lc.Pick("auto", "itIT"), "itIT")
		eq(Lc.Pick("auto", "enGB"), "enUS")
		eq(Lc.Pick("auto", "esMX"), "esES", "Spanish is complete since M23.4")
		eq(Lc.Pick("auto", "ptPT"), "ptBR")
		eq(Lc.Pick("itIT", "enUS"), "itIT")
		eq(Lc.Pick("enUS", "itIT"), "enUS")
		eq(Lc.Pick("xxYY", "itIT"), "itIT", "an unknown choice is Automatic")
		eq(Lc.Pick("auto", "zhTW"), "zhTW", "zhTW has a table of its own since M34.2 (LANG-11)")
		eq(Lc.Pick("auto", "koKR"), "koKR")
		Lc.scripts.hant = false
		eq(Lc.Pick("auto", "zhTW"), "zhCN", "a Traditional script the client cannot draw is served Simplified")
		Lc.scripts.han = false
		eq(Lc.Pick("auto", "zhTW"), "enUS", "a script the client cannot draw is English")
		Lc.scripts.han, Lc.scripts.hant = true, true
	end)
end)

describe("the language setting on an English client", function()
	before_boot(function(M)
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
		} }
	end)

	it("offers Automatic and the complete languages only: an incomplete one is not selectable", function()
		local A = AzerothAccord
		eq(GetLocale(), "enUS")
		local ids = {}
		for i, c in ipairs(A.SettingsModel.LanguageChoices()) do ids[i] = c.id end
		deepEq(ids, { "auto", "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN", "idID", "jaJP", "plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" })
		A.Locales.meta.koKR.complete = false   -- an incomplete table is not offered
		local ok, why = A.SettingsModel.SetLanguage("koKR")
		falsy(ok)
		eq(why, "not offered")
		eq(A.SettingsModel.GetLanguage(), "auto")
		A.Shell:OpenView("settings")
		local f = A.SettingsView.frame
		falsy(f.language.select:Select("koKR"), "Korean is not in the menu")
		eq(#Mock.errors, 0)
	end)

	it("switches to Italian after a reload, and back to the game's language", function()
		local A = AzerothAccord
		A.Shell:OpenView("settings")
		local f = A.SettingsView.frame
		eq(f.languageLine:GetText(), "Game: English. Accord: English.")
		falsy(f.languageReload:IsShown())
		f.language.select:Select("itIT")
		eq(A.SettingsModel.GetLanguage(), "itIT")
		eq(AzerothAccordDB.settings.language, "itIT")
		-- nothing changes before the reload (LANG-33); the row says so and offers the reload
		eq(A.Locales.current, "enUS")
		eq(f.languageAfter:GetText(), "Accord switches to Italiano after a reload.")
		truthy(f.languageReload:IsShown())
		eq(f.title:GetText(), "Contacts shared with your guild")
		Mock.Reload()
		A = AzerothAccord
		eq(A.Locales.current, "itIT")
		A.Shell:OpenView("settings")
		f = A.SettingsView.frame
		eq(f.title:GetText(), "Contatti condivisi con la gilda")
		eq(f.languageLine:GetText(), "Gioco: English. Accord: Italiano.")
		falsy(f.languageReload:IsShown())
		-- the labels read while the files loaded are Italian too (LANG-24, Q244): views, rail, pages, commands, binding
		local labels = {}
		for _, v in ipairs(A.Shell:ViewList()) do labels[v.label] = true end
		truthy(labels["Centro azioni"] and labels["Impostazioni"] and labels["Professioni"], "the views' names")
		local names = {}
		for i, id in ipairs(A.Shell.content.rail.order) do names[i] = A.Shell.content.rail.items[id].name end
		contains(table.concat(names, ","), "Personale,Gilda,Eventi,Professioni,Economia")
		eq(A.SettingsView.pages[1].label, "Generali")
		eq(BINDING_NAME_AZACCORD_TOGGLE, "Apri o chiudi Azeroth Accord")
		Mock.Slash("/accord help")
		contains(table.concat(Mock.PlainOutput(), "\n"), "apri la vista Roster")
		Mock.Slash("/accord bogus")
		contains(table.concat(Mock.PlainOutput(), "\n"), "Comando sconosciuto 'bogus'.")
		-- back to Automatic: English after the next reload
		f.language.select:Select("auto")
		eq(f.languageAfter:GetText(), "Accord passa a English dopo un ricaricamento.")
		Mock.Reload()
		eq(AzerothAccord.Locales.current, "enUS")
		eq(#Mock.errors, 0)
	end)

	it("leaves no English text read at load time in the addon's tables after the choice (LANG-24)", function()
		AzerothAccordDB.settings.language = "itIT"
		Mock.Reload()
		local A = AzerothAccord
		local Lc = A.Locales
		eq(Lc.current, "itIT")
		local en, it = loadLocale("enUS"), loadLocale("itIT")
		local stale = {}
		for k in pairs(Lc.loadReads) do
			if en[k] ~= it[k] then stale[en[k]] = k end
		end
		truthy(next(stale) ~= nil, "some keys are read while the files load")
		truthy((Lc.retranslated or 0) > 50, "the registries were rewritten")
		local found, seen = {}, {}
		local function walk(t, path, depth)
			if seen[t] or depth > 6 or t == Lc or t == A.Config or t == A.debugSections then return end   -- debug: English (LANG-50)
			seen[t] = true
			if type(rawget(t, 0)) == "userdata" then return end   -- a widget: its texts are drawn later, from the tables
			for k, v in pairs(t) do
				if type(v) == "string" and stale[v] then
					found[#found + 1] = path .. "." .. tostring(k) .. " = " .. stale[v]
				elseif type(v) == "table" then
					walk(v, path .. "." .. tostring(k), depth + 1)
				end
			end
		end
		walk(Lc.root, "ns", 0)
		-- and nothing drawn in English: a text kept in a closure at load time would show here
		local ids = {}
		for _, v in ipairs(A.Shell:ViewList()) do ids[#ids + 1] = v.id end
		for _, id in ipairs(ids) do
			A.Shell:OpenView(id)
			Mock.Advance(2)
		end
		if A.BankView and A.BankView.SetMode then
			for _, mode in ipairs({ "log", "donations" }) do pcall(A.BankView.SetMode, A.BankView, mode) end
		end
		local staleLower = {}   -- headers may be drawn in capitals
		for text, k in pairs(stale) do staleLower[text:lower()] = k end
		local read = 0
		W.regions(UIParent, function(r)
			local text = r:GetObjectType() == "FontString" and r:GetText()
			if text then read = read + 1 end
			local k = text and staleLower[text:lower()]
			if k then found[#found + 1] = "drawn: " .. text .. " = " .. k end
		end)
		truthy(read > 100, "the texts of the views were really read")
		table.sort(found)
		deepEq(found, {})
		eq(#Mock.errors, 0)
	end)
end)

describe("a client that cannot draw Cyrillic, Hangul or Han", function()
	before_boot(function(M)
		M.missingScripts.cyrillic, M.missingScripts.hangul, M.missingScripts.han = true, true, true
		-- and the addon's Noto files do not load (new files before a restart of the game): the game fonts are probed
		for _, name in ipairs({ "NotoSans", "NotoSansKR", "NotoSansSC", "NotoSansTC", "NotoSansJP" }) do
			M.missingFonts["Interface\\AddOns\\AzerothAccord\\Media\\Fonts\\" .. name .. "-Regular.ttf"] = true
		end
	end)

	it("hides Russian, Korean and Chinese even when their tables are complete (LANG-32, LANG-43)", function()
		local Lc = AzerothAccord.Locales
		-- the mock only knows the boxes of Cyrillic, Hangul and Han: Traditional Chinese and Japanese (both sampled in Han)
		-- go with Han; Greek, Vietnamese and Latin Extended are not modelled and read as drawn
		deepEq(Lc.scripts, { latin = true, cyrillic = false, hangul = false, han = false, hant = false, japanese = false,
			greek = true, vietnamese = true, latinext = true })
		for _, code in ipairs({ "ruRU", "koKR", "zhCN", "zhTW" }) do
			Lc.meta[code].complete = true
			falsy(Lc.Offered(code), code)
		end
		Lc.meta.frFR.complete = true
		truthy(Lc.Offered("frFR"), "a Latin language is always drawable")
		local ids = {}
		for _, c in ipairs(AzerothAccord.SettingsModel.LanguageChoices()) do ids[#ids + 1] = c.id end
		deepEq(ids, { "auto", "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "elGR", "viVN", "idID", "plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" })
		contains(AzerothAccord.Locales.DebugLine(), "scripts=cyrillic:false,hangul:false,han:false")
	end)
end)

describe("a client that draws every script", function()
	it("offers Russian, Korean and Chinese once their tables are complete; their fonts are the game's", function()
		local A = AzerothAccord
		local Lc = A.Locales
		deepEq(Lc.scripts, { latin = true, cyrillic = true, hangul = true, han = true, hant = true, japanese = true,
			greek = true, vietnamese = true, latinext = true })
		for _, code in ipairs({ "ruRU", "koKR", "zhCN" }) do
			if not Lc.meta[code].complete then
				falsy(Lc.Offered(code), code .. " is empty")
				Lc.meta[code].complete = true
			end
			truthy(Lc.Offered(code), code)
		end
		-- the fonts of a non-Latin language (SPEC-27 §5, ADR 0045): every face the Noto file on an English client
		Lc.current = "ruRU"
		A.Theme.SetupFonts()
		eq(A.Theme.fontScript, "cyrillic")
		for id, obj in pairs(A.Theme.fontObjects) do
			eq(A.Theme.fontStatus[id], "addon", id)
			eq(obj:GetFont(), A.Assets.fonts.notoCyrillic.path, id)
		end
		-- a Noto file the client has not read yet (a new file needs a restart): a game font object, and the width probe
		Mock.missingFonts[A.Assets.fonts.notoCyrillic.path] = true
		A.Theme.SetupFonts()
		for id, obj in pairs(A.Theme.fontObjects) do
			eq(A.Theme.fontStatus[id], "game", id)
			truthy(obj:GetFontObject() ~= nil, id .. " inherits a game font object")
		end
		Mock.missingFonts[A.Assets.fonts.notoCyrillic.path] = nil
		Lc.current = "enUS"
		A.Theme.SetupFonts()
		eq(A.Theme.fontStatus.Body, "addon")
	end)
end)

describe("a Russian client", function()
	before_boot(function(M) M.player.locale = "ruRU" end)

	it("uses the client's own font file for Cyrillic (the exact sizes) and Russian text with Automatic", function()
		local A = AzerothAccord
		local Lc = A.Locales
		eq(Lc.current, "ruRU", "Automatic follows the client once Russian is complete")
		eq(Lc.client, "ruRU")
		eq(Lc.root.L["NAV_GUILD"], "Гильдия")
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		truthy(Lc.ApplyScriptFont(fs, "cyrillic", 14))
		local path, size = fs:GetFont()
		eq(path, STANDARD_TEXT_FONT)
		eq(size, 14)
		contains(Lc.DebugLine(), "client=ruRU")
		-- every face of Accord is the client's Cyrillic file, at the size of its role (LANG-41)
		eq(A.Theme.fontScript, "cyrillic")
		for id, obj in pairs(A.Theme.fontObjects) do
			eq(A.Theme.fontStatus[id], "game", id)
			local p, sz = obj:GetFont()
			eq(p, STANDARD_TEXT_FONT, id)
			truthy(sz and sz > 0, id .. " keeps a size")
		end
	end)
end)

describe("a Russian client with Accord in English (review L10N-01)", function()
	before_boot(function(M) M.player.locale = "ruRU" end)

	it("draws every face with the game's fonts: the client's names are in Cyrillic", function()
		AzerothAccordDB.settings.language = "enUS"
		Mock.Reload()
		local A = AzerothAccord
		eq(A.Locales.current, "enUS")
		eq(A.Locales.client, "ruRU")
		eq(A.Theme.fontScript, "cyrillic", "the script of the client, not of the interface")
		for id in pairs(A.Theme.fontObjects) do eq(A.Theme.fontStatus[id], "game", id) end
		eq(#Mock.errors, 0)
	end)
end)

describe("a language that cannot be used now (review L10N-05)", function()
	it("follows Automatic for this load and keeps the saved choice", function()
		local Lc = AzerothAccord.Locales
		Lc.meta.frFR.complete = false   -- a version where one key of the French table is missing
		local code, kept = Lc.Resolve("frFR", "deDE")
		eq(code, "deDE", "Automatic on a German client")
		eq(kept, "frFR")
		code, kept = Lc.Resolve("frFR", "enUS")
		eq(code, "enUS"); eq(kept, "frFR")
		Lc.meta.frFR.complete = true
		code, kept = Lc.Resolve("frFR", "enUS")
		eq(code, "frFR"); isNil(kept, "complete again: the choice comes back by itself")
		code, kept = Lc.Resolve("auto", "itIT")
		eq(code, "itIT"); isNil(kept)
	end)

	it("never rewrites the saved value at load, and has a line to say why", function()
		AzerothAccordDB.settings.language = "frFR"
		local source = Mock.ReadSource("AzerothAccord/Core/Locales.lua")
		falsy(source:find('Config:Set("account.settings.language"', 1, true), "Apply does not write the setting")
		Mock.Reload()
		eq(AzerothAccordDB.settings.language, "frFR")
		eq(AzerothAccord.Locales.current, "frFR")
		truthy(loadLocale("enUS").LANG_KEPT:find("%s", 1, true))
	end)
end)

describe("the glyphs the shipped fonts do not have (review L10N-02)", function()
	it("no table writes the signs for about, at most or at least", function()
		local bad = {}
		for _, code in ipairs(tablesPresent()) do
			for k, v in pairs(loadLocale(code)) do
				if type(v) == "string" and (v:find("\226\137\136", 1, true) or v:find("\226\137\164", 1, true)
					or v:find("\226\137\165", 1, true)) then
					bad[#bad + 1] = code .. ":" .. k
				end
			end
		end
		table.sort(bad)
		deepEq(bad, {})
		eq(AzerothAccord.StatsView.GLYPH[">="], ">=")
	end)
end)

describe("case beyond A-Z (review L10N-03, L10N-04)", function()
	it("folds and raises accented Latin and Cyrillic letters, and keeps the rest", function()
		local N = AzerothAccord.Normalize
		eq(N.Upper("Attività"), "ATTIVITÀ")
		eq(N.Upper("Имя игрока"), "ИМЯ ИГРОКА")
		eq(N.Upper("Ölçü straße łódź"), "ÖLÇÜ STRAßE ŁÓDŹ")
		eq(N.Fold("ÉCOLE Жора Ёлка"), "école жора ёлка")
		eq(N.Fold("공대 公会 Bob"), "공대 公会 bob")
		eq(N.Fold(nil), "")
		truthy(N.Fold("Жора-Гордунни"):find(N.Fold("жора"), 1, true))
	end)

	it("a column title is written in capitals with its accents (Italian To-do: ATTIVITÀ)", function()
		local t = AzerothAccord.Widgets.DataTable(CreateFrame("Frame"), { { id = "a", title = "Attività", flex = 1 } }, {})
		eq(t.heads[1].label:GetText(), "ATTIVITÀ")
	end)
end)

describe("the Russian plural forms (SPEC-27 LANG-65)", function()
	before_boot(function(M) M.player.locale = "ruRU" end)

	it("pick one, few or many by the rule of the table in use", function()
		local Lc = AzerothAccord.Locales
		local function forms(list)
			local out = {}
			for i, n in ipairs(list) do out[i] = Lc.PluralForm(n) end
			return table.concat(out, " ")
		end
		eq(forms({ 1, 21, 101, 2, 3, 4, 22, 24, 102 }), "one one one few few few few few few")
		eq(forms({ 0, 5, 11, 12, 14, 15, 20, 25, 111, 112, 114 }), "many many many many many many many many many many many")
		eq(Lc.Plural(21, "a", "b", "c"), "a")
		eq(Lc.Plural(23, "a", "b", "c"), "b")
		eq(Lc.Plural(13, "a", "b", "c"), "c")
		Lc.current = "itIT"   -- any other table keeps the English rule: 1 is one, everything else many
		eq(forms({ 1, 21, 2, 4 }), "one many many many")
		Lc.current = "ruRU"
	end)

	it("choose the _FEW key where the table has it, and the many key where it does not", function()
		local A = AzerothAccord
		local Lc = A.Locales
		local L = Lc.root.L
		eq(Lc.PluralKey(1, "DIGEST_JOINED_ONE", "DIGEST_JOINED"), "DIGEST_JOINED_ONE")
		eq(Lc.PluralKey(31, "DIGEST_JOINED_ONE", "DIGEST_JOINED"), "DIGEST_JOINED_ONE")
		eq(Lc.PluralKey(3, "DIGEST_JOINED_ONE", "DIGEST_JOINED"), "DIGEST_JOINED_FEW")
		eq(Lc.PluralKey(12, "DIGEST_JOINED_ONE", "DIGEST_JOINED"), "DIGEST_JOINED")
		eq(L["DIGEST_JOINED_FEW"]:format(3), "3 новых участника")
		eq(Lc.PluralKey(3, "ABSENT_ONE", "ABSENT"), "ABSENT", "no _FEW key: the many form")
	end)
end)

describe("the language names in the Language menu (SPEC-27 LANG-34)", function()
	it("are drawn with the font of their script, whatever the language of Accord", function()
		local A = AzerothAccord
		local Lc = A.Locales
		eq(Lc.current, "enUS")
		local byId = {}
		for _, c in ipairs(A.SettingsModel.LanguageChoices()) do byId[c.id] = c end
		eq(byId.ruRU.script, "cyrillic")
		eq(byId.ruRU.text, "Русский")
		eq(byId.itIT.script, "latin")
		eq(byId.auto.script, nil)
		-- the menu paints a row with the font of its choice; a Latin row (reused) has Accord's face
		A.Shell:OpenView("settings")
		local select = A.SettingsView.frame.language.select
		select:Open()
		select.list:Reveal("ruRU")   -- the menu shows five rows: scroll to the Russian one
		local row
		for _, b in ipairs(select.list.rows) do
			if b.choice and b.choice.id == "ruRU" then row = b end
		end
		truthy(row, "the Russian row is in the menu")
		eq(row.label:GetFont(), A.Assets.fonts.notoCyrillic.path, "Cyrillic: the addon's Noto file on an English client")
		-- Korean and Chinese (M23.6): their rows come from Locales.LANGS like the Russian one
		eq(byId.koKR.script, "hangul")
		eq(byId.koKR.text, "한국어")
		eq(byId.zhCN.script, "han")
		eq(byId.zhCN.text, "简体中文")
		for _, code in ipairs({ "koKR", "zhCN" }) do
			select.list:Reveal(code)
			local r
			for _, b in ipairs(select.list.rows) do
				if b.choice and b.choice.id == code then r = b end
			end
			truthy(r, code .. ": its row is in the menu")
			eq(r.label:GetFont(), A.Assets.fonts[A.Assets.scriptFonts[byId[code].script]].path, code .. ": the addon's Noto file")
		end
		for _, b in ipairs(select.list.rows) do
			if b.choice and b.choice.script == "latin" then
				eq(b.label:GetFontObject(), A.Theme.Font("Body"), "Latin names keep Accord's face")
			end
		end
		eq(#Mock.errors, 0)
	end)

	it("takes one row per language from Locales.LANGS: each script is a name in a table, not a branch", function()
		local Lc = AzerothAccord.Locales
		local scripts = {}
		for _, lang in ipairs(Lc.LANGS) do scripts[lang.script] = true end
		deepEq(scripts, { latin = true, latinext = true, cyrillic = true, greek = true, vietnamese = true, hangul = true,
			han = true, hant = true, japanese = true })
		eq(type(AzerothAccord.Theme.SetScriptFont), "function")
	end)
end)

-- Korean and Chinese clients (M23.6): Automatic picks their table, every face of Accord is the client's own font file
-- (LANG-41), and under Chinese the texts that wrap break between two characters (LANG-62).
for _, case in ipairs({
	{ client = "koKR", table = "koKR", script = "hangul", guild = "길드", nonSpace = false },
	{ client = "zhCN", table = "zhCN", script = "han", guild = "公会", nonSpace = true },
	{ client = "zhTW", table = "zhTW", clientTable = "zhTW", script = "hant", guild = "公會", nonSpace = true },
}) do
	describe("a " .. case.client .. " client (M23.6)", function()
		before_boot(function(M) M.player.locale = case.client end)

		it("speaks " .. case.table .. " with Automatic and draws every face with the client's own font file", function()
			local A = AzerothAccord
			local Lc = A.Locales
			eq(Lc.client, case.clientTable or case.table)
			eq(Lc.current, case.table, "Automatic follows the client once the table is complete")
			eq(Lc.root.L["NAV_GUILD"], case.guild)
			eq(A.Theme.fontScript, case.script)
			for id, obj in pairs(A.Theme.fontObjects) do
				eq(A.Theme.fontStatus[id], "game", id)
				local p, sz = obj:GetFont()
				eq(p, STANDARD_TEXT_FONT, id)
				truthy(sz and sz > 0, id .. " keeps a size")
			end
			local fs = UIParent:CreateFontString(nil, "OVERLAY")
			truthy(Lc.ApplyScriptFont(fs, case.script, 12))
			eq(select(1, fs:GetFont()), STANDARD_TEXT_FONT)
			contains(Lc.DebugLine(), "client=" .. (case.clientTable or case.table))
		end)

		it("breaks the lines of a wrapping text between characters only under Chinese (LANG-62)", function()
			local A = AzerothAccord
			eq(A.Locales.NonSpaceWrap(), case.nonSpace)
			local fs = A.Theme.NewText(UIParent, "Body")
			eq(Mock.Look(fs).nonSpaceWrap == true, case.nonSpace)
			-- the texts of the Settings page are drawn in the language, with no Lua error
			A.Shell:OpenView("settings")
			eq(A.SettingsView.frame.language.select:Selected(), "auto")
			eq(#Mock.errors, 0)
		end)
	end)
end

describe("text without spaces and the game's order (SPEC-27 LANG-62, LANG-63, LANG-70; M23.6)", function()
	local function N() return AzerothAccord.Normalize end
	local function joined(lines)
		local s = table.concat(lines, "")
		return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	local function widthOf(line)
		local w = 0
		for _, p in ipairs(N().Pieces(line)) do if p.kind == "char" then w = w + N().Columns(p.cp) end end
		return w
	end

	it("cuts at whole characters and codes, never inside a UTF-8 sequence or a colour", function()
		eq(N().Cut("中文中文", 7), "中文")
		eq(N().Cut("中文中文", 6), "中文")
		eq(N().Cut("中文中文", 100), "中文中文")
		eq(N().Cut("한국어", 5), "한")
		eq(N().Cut("中文中文", 9, "…"), "中文…")
		eq(N().Cut("ab|cffff0000中文|r", 15), "ab|cffff0000|r", "an open colour is closed, the half code is not kept")
		eq(N().Cut("ab|cffff0000中文|r", 17), "ab|cffff0000中|r")
		eq(N().Cut("|TInterface\\Icons\\X:14|t abc", 5), "", "an icon is never cut in two")
		local whole = "é中한x"
		for n = 0, 12 do
			local s = N().Cut(whole, n)
			truthy(#s <= n, "within the limit " .. n)
			eq(whole:sub(1, #s), s, "a start of the text")
			local nextByte = whole:byte(#s + 1)
			truthy(not nextByte or nextByte < 0x80 or nextByte >= 0xC0, "the cut is between two characters at " .. n)
		end
	end)

	it("wraps Chinese between characters, Korean and English at the spaces, and keeps the colour on each line", function()
		local zh = "我们公会每周打两次团队副本，欢迎新手加入！"
		local lines = N().WrapLines(zh, 10)
		truthy(#lines >= 4, "the Chinese text is broken without spaces")
		eq(joined(lines), zh)
		for _, line in ipairs(lines) do
			truthy(widthOf(line) <= 10, line)
			falsy(line:find("^，") or line:find("^！"), "no line starts with closing punctuation: " .. line)
		end
		deepEq(N().WrapLines("the quick brown fox", 10), { "the quick", "brown fox" })
		deepEq(N().WrapLines("길드 은행에 입금", 6), { "길드", "은행에", "입금" })
		deepEq(N().WrapLines("supercalifragilistic", 8), { "supercal", "ifragili", "stic" }, "a word wider than the line")
		local colored = N().WrapLines("|cffff0000中文中文中文|r", 4)
		deepEq(colored, { "|cffff0000中文|r", "|cffff0000中文|r", "|cffff0000中文|r" })
		deepEq(N().WrapLines("一|n二", 10), { "一", "二" })
		deepEq(N().WrapLines("", 10), { "" })
	end)

	it("the recruitment text keeps a Chinese description when it shortens it (LANG-62)", function()
		local cut = AzerothAccord.Recruit.CutWords("我们公会每周打两次团队副本欢迎新手加入", 20)
		truthy(cut ~= "", "a Chinese text is cut between characters, not dropped")
		truthy(#cut <= 20)
		matches(cut, "…$")
		eq(AzerothAccord.Recruit.CutWords("Friendly raiders and levellers", 20), "Friendly raiders…", "English keeps whole words")
	end)

	it("orders texts with the game's strcmputf8i when the client has it, and by lower-case bytes when not", function()
		local N_ = N()
		local saved = rawget(_G, "strcmputf8i")
		_G.strcmputf8i = nil
		eq(N_.Collate("abc", "ABD") < 0, true)
		eq(N_.Collate("Bob", "bob"), 0)
		truthy(N_.Less("Bob", "bob"), "a tie is broken by the bytes, so the order is total")
		-- a client order that puts Hangul before Latin (a stand-in: the real order is the client's [verify on Forever])
		local calls = 0
		_G.strcmputf8i = function(a, b)
			calls = calls + 1
			local ha, hb = a:byte(1) >= 0xEA, b:byte(1) >= 0xEA
			if ha ~= hb then return ha and -1 or 1 end
			if a:lower() == b:lower() then return 0 end
			return a:lower() < b:lower() and -1 or 1
		end
		local list = { "Zed", "길드", "abe" }
		table.sort(list, N_.Less)
		deepEq(list, { "길드", "abe", "Zed" })
		truthy(calls > 0, "the game's function was used")
		local sorted = AzerothAccord.Widgets.Sorted({ { n = "Zed" }, { n = "길드" }, { n = "abe" } }, function(d) return d.n end)
		eq(sorted[1].n, "길드", "the tables of Accord sort their texts the same way")
		_G.strcmputf8i = saved
	end)
end)

-- Every view and the Settings page under each client locale of SPEC-27 §2 (each one draws its table, or English while the
-- table is not complete), with the width report of LANG-61: a one-line FontString whose text is wider than its box.
local VIEWS = { "actions", "roster", "professions", "reputation", "bank", "groups", "season", "availability", "raid",
	"handbook", "addons", "settings", "orders", "shopping", "levelling", "market", "goals", "news", "motd", "polls", "kudos",
	"builds", "legacy", "bingo", "quiz", "santa", "quests", "characters", "search", "timers", "progress", "overtime", "diary",
	"partners", "todo", "blacklist" }

-- The width the client would give a text (LANG-61): an estimate per character, the wide letters of Hangul and Han double.
local function estimate(text)
	local w = 0
	for ch in text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		w = w + ((#ch >= 3 and ch:byte(1) >= 0xE3 and ch:byte(1) <= 0xED) and 12 or 6)
	end
	return w
end

-- The width of a region's box: what was set on it, or what its anchors give. A text that nothing holds is as wide as it is long
-- (the client then answers its own width), and is not measured.
local function boxWidth(r, depth)
	-- Held at its two sides by two things (a row and its switch), a text that was told nothing about wrapping takes a second
	-- line in the client, which is what it does by default: it is not cut.
	if Mock.Look(r).wordWrap == nil then
		local left, right
		for i = 1, r:GetNumPoints() do
			local point, relative = r:GetPoint(i)
			if point:find("LEFT") then left = relative or r:GetParent() elseif point:find("RIGHT") then right = relative or r:GetParent() end
		end
		if left and right and left ~= right then return nil end
	end
	local width = r:GetWidth()
	if width == 0 then   -- our old mock lays nothing out: from a left and a right anchor on the same frame
		if (depth or 0) > 4 then return nil end
		local left, right
		for i = 1, r:GetNumPoints() do
			local p = { r:GetPoint(i) }
			if p[1]:find("LEFT") then left = p elseif p[1]:find("RIGHT") then right = p end
		end
		if not (left and right and left[2] and left[2] == right[2] and left[3]:find("LEFT") and right[3]:find("RIGHT")) then return nil end
		local held = boxWidth(left[2], (depth or 0) + 1)
		return held and held - left[4] + right[4]
	end
	if r.GetUnboundedStringWidth and math.abs(width - r:GetUnboundedStringWidth()) < 0.001 then return nil end
	return width
end

-- The texts that are wider than their box in English too (a mock artefact such as the class name of a sample member, or a
-- multi-line empty state the mock does not wrap): the place of the region (view, frame, region), not the text, so a
-- translation is judged only on what it makes worse. The English client runs first and fills it (M23.4).
local ENGLISH_WIDE = {}

local function overflows(view, base)
	local out = {}
	W.regions(UIParent, function(r, _, at)
		local text = r:GetObjectType() == "FontString" and r:GetText()
		if text and text ~= "" and Mock.Look(r).wordWrap ~= true and not r.tipsWhenCut and r:IsVisible() then
			local box = boxWidth(r)
			local w = box and estimate(text)
			if box and box > 0 and w > box + 1 then
				local place = view .. ":" .. at
				if base then ENGLISH_WIDE[place] = true end
				if base or not ENGLISH_WIDE[place] then
					out[#out + 1] = ("%s: '%s' is %d wide in a box of %d"):format(view, text, w, box)
				end
			end
		end
	end)
	return out
end

for _, client in ipairs({ "enUS", "enGB", "itIT", "frFR", "deDE", "esES", "esMX", "ptBR", "ptPT", "ruRU", "koKR", "zhCN", "zhTW" }) do
	describe("a " .. client .. " client", function()
		before_boot(function(M)
			M.player.locale = client
			M.guild.Set{ name = "Accord", myRank = 1, members = {
				{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B", professions = { { name = "Alchemy", rank = 285, max = 300 } } },
			} }
		end)

		it("draws every view and the Settings page without a Lua error, and reports the texts wider than their box", function()
			local A = AzerothAccord
			local Lc = A.Locales
			eq(Lc.client, Lc.ClientTable(client))
			eq(Lc.current, Lc.Pick("auto", client))
			local wide, seen = {}, {}
			for _, view in ipairs(VIEWS) do
				truthy(A.Shell:OpenView(view), view)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
			end
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (table %s): %d texts wider than their box"):format(client, Lc.current, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The 25 languages for the pages that only a switch or a state shows (the shared blacklist, the guild events, the attendance, the warnings, the line-up):
-- the ten with a game client (M23, zhTW) are chosen by the client's locale, the 15 without one by the setting on an English client (M34.18, LANG-61).
local PAGE_LANGS = { "enUS", "itIT", "frFR", "deDE", "esES", "ptBR", "ruRU", "koKR", "zhCN", "zhTW", "ukUA", "elGR", "viVN", "idID", "jaJP",
	"plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK", "nbNO", "fiFI" }
local CLIENT_OF = {}
for i = 11, #PAGE_LANGS do CLIENT_OF[PAGE_LANGS[i]] = "enUS" end
-- Chooses the language of a test that has no client of its own: the setting, then the reload that reads it.
local function chooseLanguage(code)
	if CLIENT_OF[code] then
		AzerothAccordDB.settings.language = code
		Mock.Reload()
		eq(AzerothAccord.Locales.current, code, code .. ": offered once complete and drawable")
	end
end

-- The pages of the shared blacklist (M33.2) are there only while their switch is on: the same check with it on, with the form open, the
-- guild's page with a player open, and What I share (the notes of the guild are put in the store as a member's client would take them).
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the shared blacklist on (M33.2)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { personal = true, guildblacklist = true, actions = true }
			M.guild.Set{ name = "Accord", myRank = 3, members = {
				{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
			} }
		end)

		it("draws the form, the guild's page, the open player and What I share, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc = A.Locales
			local ZED = "Player-1-000002ED"
			local id = A.Blacklist:Add({ name = "Zed Darkmoon", guid = ZED, why = "Left after the second boss and took the key with him." }).id
			truthy(A.GuildBlacklist:Share(id))
			Mock.Advance(3)
			truthy(A.Store:Accept("bnotes", { id = "Player-1-00000B0B:" .. ZED, author = "Player-1-00000B0B", rev = 1, time = GetServerTime(), n = "Zed Darkmoon",
				r = "TestRealm", g = ZED, w = "Rolled need on every item." }, { sender = "Bob", dist = "GUILD" }))
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			truthy(A.BlacklistView:OpenForm({ name = "Kel Varn", guid = "Player-1-00000CE1" }))
			A.BlacklistView:SetField("why", "Asked for a tip, then left")
			A.BlacklistView:Save("share")
			Mock.Advance(2)
			A.BlacklistView:OpenForm({ id = id })
			look("blacklist+form")
			A.BlacklistView:CancelForm()
			look("blacklist+shared")
			truthy(A.Shell:OpenView("gblacklist"))
			look("gblacklist")
			A.GuildBlacklistView:Select("Player-1-000002ED")
			look("gblacklist+open")
			A.GuildBlacklistView:SetMode("mine")
			look("gblacklist+mine")
			-- the officers' part (M33.3): the form that takes a note off, the two chips and Taken off; the box in a group
			A.Role.IsOfficer = function() return true end
			A.GuildBlacklistView:SetMode("all")
			A.GuildBlacklistView:Select(ZED)
			local other
			for _, n in ipairs(A.GuildBlacklistView.NoteLines(A.GuildBlacklist:Match({ guid = ZED }))) do if not n.own then other = n end end
			truthy(A.GuildBlacklistView:AskTakeOff(other))
			A.GuildBlacklistView:ConfirmTakeOff()
			look("gblacklist+take off")
			A.GuildBlacklistView:CancelTakeOff()
			A.GuildBlacklistView:SetMode("joined")
			look("gblacklist+joined")
			A.GuildBlacklistView:SetMode("off")
			look("gblacklist+taken off")
			Mock.group.Set{ members = { { name = "Zed Darkmoon", guid = ZED } } }
			Mock.Advance(6)
			local box
			for _, f in ipairs(A.Toast.shown) do if f.item.module == "gblacklist" and f.item.kind == "group" then box = f end end
			notNil(box, "the box")
			truthy(box.text:GetText():find("Zed Darkmoon", 1, true))
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (table %s): %d texts wider than their box"):format(client, Lc.current, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The page Schedule (M32.4) is there only while its switch is on: the list, the card of an event with every list of people, the form with its
-- hints, and the narrow page.
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the guild events on (M32.4)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
			M.guild.Set{ name = "Accord", myRank = 3, members = {
				{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = "Player-1-000000FF" },
				{ name = "Bob", level = 40, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
				{ name = "Eve", level = 60, class = "ROGUE", rank = 3, guid = "Player-1-00000E0E" },
			} }
		end)

		it("draws the list, the card and the form, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc, View, Card = A.Locales, A.ScheduleView, A.ScheduleCard
			local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
			local day = math.floor(A.Calendar.RealmNow() / 86400) + 2
			local start, key = day * 86400 + 73800, ("o%d:%s:1"):format(day, OFF)
			local function put(rec, name) rec.rev, rec.time = 1, GetServerTime() truthy(A.Store:Accept("events", rec, { sender = name, dist = "GUILD" })) end
			put({ id = "E:" .. key, author = OFF, n = "Molten Core", c = "raid", i = 409, l = 180, x = 2, m = 2, r = { h = 1 }, v = 50, k = 3, d = "Bring flasks.", o = { "raids" }, s = start }, "Officer")
			put({ id = ("E:m%d:%s:2"):format(day, BOB), author = BOB, n = "Two quick runs", c = "dungeon", w = "Scholomance", l = 90, s = start }, "Bob")
			local function sign(guid, name, more)
				local rec = { id = "S:" .. guid .. ":" .. key, author = guid, a = "c", s = 1, r = "h", t = start, p = GetServerTime() - 60 }
				for k, v in pairs(more or {}) do rec[k] = v end
				if rec.a == "w" then rec.p = nil end
				put(rec, name)
			end
			sign(OFF, "Officer", { a = "l", n = "21:00" }) sign(BOB, "Bob") sign(EVE, "Eve", { r = "m", a = "w" })
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			local function size(w) View.frame:SetWidth(w) View.frame:SetHeight(520) Mock.RunScript(View.frame, "OnSizeChanged") end
			truthy(View:Open())
			size(1000)
			look("schedule", function() View:SetTime("past") end)
			look("schedule+past", function() View:SetTime("next") View:ShowEvent(key) end)
			look("schedule+card")
			for _, a in ipairs({ "l", "t", "r", "n", "c" }) do Card:Pick(a) look("schedule+card+" .. a) end
			truthy(Card:Save())
			look("schedule+saved", function() size(400) Card.part = "people" View:Draw() end)
			look("schedule+narrow", function() View:ShowList() end)
			look("schedule+narrow list")
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (table %s): %d texts wider than their box"):format(client, Lc.current, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The form of a guild event, its reasons, the icons of the card and the questions (M32.5), in every language, wide and narrow.
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the form of a guild event (M32.5)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true, groups = true, groupfinder = false }
			M.guild.Set{ name = "Accord", myRank = 1, ranks = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }, members = {
				{ name = "Bob", level = 40, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
			} }
		end)

		it("draws the form, its reasons, the icons of the card, the questions and the ranks, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc, View, Card, Form, D = A.Locales, A.ScheduleView, A.ScheduleCard, A.ScheduleForm, A.ScheduleDialogs
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			local function size(w) View.frame:SetWidth(w) View.frame:SetHeight(560) Mock.RunScript(View.frame, "OnSizeChanged") end
			truthy(View:Open())
			size(1000)
			look("form+list", function() Form:Open({ mode = "new", kind = "o" }) end)
			look("form", function() Form:Submit() end)
			look("form+reasons", function() Form.draft.title = "Molten Core" Form.draft.day = "x" Form:Submit() end)
			look("form+start", function() Form.draft.day = A.Dates.IsoStamp(A.Calendar.RealmNow() + 600):sub(1, 10) Form.draft.time = A.Dates.IsoStamp(A.Calendar.RealmNow() + 600):sub(12, 16) Form:Submit() end)
			look("form+soon", function() Form.draft.day = A.Dates.IsoStamp(A.Calendar.RealmNow() + 86400):sub(1, 10) Form.draft.time = "20:30" Form.draft.level = "99" Form:Submit() end)
			look("form+level", function() Form.draft.level = "60" Form:Touch() size(400) end)
			look("form+narrow", function() size(1000) Form.draft.touched = true Form:Leave() end)
			look("form+leave", function() D:Dismiss() Form:Close() end)
			look("list", function() Form:Open({ mode = "new", kind = "o" }) Form.draft.title = "Molten Core" Form:Submit() end)
			look("card+icons", function() size(400) end)
			look("card+narrow", function() size(1000) Card:Do("cancel") end)
			look("ask+cancel", function() D:Dismiss() Card:Do("delete") end)
			look("ask+delete", function() D:Dismiss() Card:Do("edit") end)
			look("form+edit", function() Form.draft.time = "21:30" Form.draft.day = A.Dates.IsoStamp(A.Calendar.RealmNow() + 30 * 86400):sub(1, 10) Form:Submit() end)
			look("form+moved", function() Form:Close() D:Ranks() end)
			look("ranks", function() D:ToggleRank(2) D:CloseRanks() end)
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (form): %d texts wider than their box"):format(client, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The officers' attendance of a guild event (M32.8), in every language, wide and narrow: the evening, what it says at each step, the table for each player.
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the attendance of a guild event (M32.8)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
			M.guild.Set{ name = "Accord", myRank = 1, members = {
				{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = "Player-1-000000FF" },
				{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
				{ name = "Eve", level = 60, class = "WARRIOR", rank = 3, guid = "Player-1-00000E0E" },
			} }
		end)

		it("draws the page with what it says at each step, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc, View, SV, D = A.Locales, A.AttendanceView, A.ScheduleView, A.ScheduleDialogs
			local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
			local start = math.floor((A.Calendar.RealmNow() - 5 * 3600) / 60) * 60
			local key = ("o%d:%s:1"):format(math.floor(start / 86400), OFF)
			local function put(rec, name) rec.rev, rec.time = 1, GetServerTime() - 2 * 86400 truthy(A.Store:Accept("events", rec, { sender = name, dist = "GUILD" })) end
			put({ id = "E:" .. key, author = OFF, n = "Molten Core", c = "raid", i = 409, l = 180, m = 10, s = start }, "Officer")
			put({ id = "S:" .. BOB .. ":" .. key, author = BOB, a = "c", s = 1, r = "r", t = start, p = GetServerTime() - 3 * 86400 }, "Bob")
			put({ id = "S:" .. EVE .. ":" .. key, author = EVE, a = "t", s = 1, r = "m", t = start }, "Eve")
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			local function size(w) View.holder:SetWidth(w) View.holder:SetHeight(560) Mock.RunScript(View.holder, "OnSizeChanged") end
			truthy(SV:Open()) SV.frame:SetWidth(1000) Mock.RunScript(SV.frame, "OnSizeChanged")
			look("schedule", function() SV:SetTime("past") end)
			look("schedule+to confirm", function() SV:ShowEvent(key) end)
			look("card+attendance", function() truthy(View:Open(key)) size(1000) end)
			look("attendance", function() View:Set(EVE, "n") end)
			look("attendance+not saved", function() View.holder.field:SetText("bo 5") end)
			look("attendance+field", function() View.holder.field:SetText("zz") end)
			look("attendance+nobody", function() View.holder.field:SetText("") View:Read() end)
			look("attendance+no raid", function()
				Mock.group.Set{ raid = true, members = { { name = "Eve", guid = EVE, inGuild = true }, { name = "Stranger" } } }
				truthy(View:Read())
			end)
			look("attendance+question", function() D:Confirm() end)
			look("attendance+read", function() truthy(View:Confirm()) end)
			look("attendance+confirmed", function() View:Set(EVE, "p") View:Restore() end)
			look("attendance+by", function() View:SetMode("players") end)
			look("players", function() size(400) end)
			look("players+narrow", function() View:SetMode("evening") end)
			look("attendance+narrow", function() View:Set(EVE, "p") end)
			look("attendance+narrow, not saved")
			Mock.group.Leave()
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (attendance): %d texts wider than their box"):format(client, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The officers' warnings of the guild events (M32.9), in every language, wide and narrow: the register, a warning opened and taken back, the form,
-- the foot when the number and the register do not agree, and the line of the member card.
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the warnings of the guild events (M32.9)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
			M.guild.Set{ name = "Accord", myRank = 1, members = {
				{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = "Player-1-000000FF" },
				{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
				{ name = "Eve", level = 60, class = "WARRIOR", rank = 3, guid = "Player-1-00000E0E" },
			} }
		end)

		it("draws the page with what it says at each step, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc, View, W = A.Locales, A.WarningsView, A.GuildWarnings
			local BOB, EVE = "Player-1-00000B0B", "Player-1-00000E0E"
			local start = math.floor((A.Calendar.RealmNow() - 5 * 3600) / 60) * 60
			local key = ("o%d:%s:1"):format(math.floor(start / 86400), "Player-1-000000FF")
			truthy(A.Store:Accept("events", { id = "E:" .. key, author = "Player-1-000000FF", rev = 1, time = GetServerTime() - 2 * 86400, n = "Molten Core", c = "raid", i = 409, l = 180, s = start }, { sender = "Officer", dist = "GUILD" }))
			local one = W:Give(BOB, "n", "Signed up and placed in group 1, did not come. No whisper, not online all evening.", key)
			W:Give(EVE, "l", "Came an hour late without a word.")
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			local function size(w) View.holder:SetWidth(w) View.holder:SetHeight(560) Mock.RunScript(View.holder, "OnSizeChanged") end
			truthy(View:Open()) size(1000)
			look("warnings", function() View:Select(one.id) end)
			look("warnings+opened", function() View:TakeBack() end)
			look("warnings+why", function() View.holder.why:SetText("A mistake: he had told us.") View:TakeBack() end)
			look("warnings+armed", function() Mock.Advance(1) View:TakeBack() end)
			look("warnings+taken back", function() View:SetFilter("back") end)
			look("warnings+filter", function()
				local put = A.Store.Put
				A.Store.Put = function(self, set, id, body) if set == "events" then return nil, "size" end return put(self, set, id, body) end
				W:Give(EVE, "b", "Rude in the raid chat.")
				A.Store.Put = put
				Mock.Advance(W.GRACE + 1, 5)
				View:SetFilter("all")
			end)
			look("warnings+disagree", function() View:Give(BOB) end)
			look("form", function() View.holder.kinds:Select("o") View.holder.text:SetText("x") View:Send() end)
			look("form+armed", function() View.draft.text = "|cff" Mock.Advance(1) View:Send() end)
			look("form+reason", function() size(500) end)
			look("form+narrow", function() View:Cancel() end)
			look("warnings+narrow", function() size(1000) A.MemberCard:ShowGUID(BOB) end)
			look("card")
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (warnings): %d texts wider than their box"):format(client, #wide))
				for i = 1, math.min(#wide, 3) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

-- The line-up of a guild event (M32.6), in every language, wide and narrow: who makes it, who reads it, and FDCP as the source.
for _, client in ipairs(PAGE_LANGS) do
	describe("a " .. client .. " client with the line-up of a guild event (M32.6)", function()
		before_boot(function(M)
			M.player.locale = CLIENT_OF[client] or client
			M.useEngine, M.features = true, { season = true, raid = true, schedule = true }
			M.guild.Set{ name = "Accord", myRank = 1, members = {
				{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = "Player-1-000000FF" },
				{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
				{ name = "Eve", level = 60, class = "WARRIOR", rank = 3, guid = "Player-1-00000E0E" },
			} }
		end)

		it("draws the page with what it says at each step, and reports the texts wider than their box", function()
			chooseLanguage(client)
			local A = AzerothAccord
			local Lc, View, Page, LM = A.Locales, A.ScheduleView, A.ScheduleLineup, A.ScheduleLineupModel
			local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
			local day = math.floor(A.Calendar.RealmNow() / 86400) + 2
			local start = day * 86400 + 73800
			local function put(rec, name) rec.rev, rec.time = 1, GetServerTime() truthy(A.Store:Accept("events", rec, { sender = name, dist = "GUILD" })) end
			local keys = {}
			for i, kind in ipairs({ "o", "m" }) do
				local key = ("%s%d:%s:%d"):format(kind, day, OFF, i)
				keys[i] = key
				put({ id = "E:" .. key, author = OFF, n = "Molten Core", c = "raid", i = 409, l = 180, m = 10, r = { t = 2, h = 2 }, s = start }, "Officer")
				put({ id = "S:" .. BOB .. ":" .. key, author = BOB, a = "c", s = 1, r = "r", t = start, p = GetServerTime() - 60 }, "Bob")
				put({ id = "S:" .. EVE .. ":" .. key, author = EVE, a = "r", s = 1, r = "m", t = start, p = GetServerTime() - 50 }, "Eve")
			end
			-- what the officers' lists beside would find
			local look_ = LM.Look
			LM.Look = function(key, done)
				LM.side[key] = { second = { [BOB] = { ms1 = "ranged", ms2 = "tank" } }, silent = { { guid = OFF, name = "Officer" } }, away = { { char = EVE, day = 20270101 } } }
				if done then done() end
			end
			local wide, seen = {}, {}
			local function look(view, step)
				Mock.Advance(2)
				for _, line in ipairs(overflows(view, client == "enUS")) do
					if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
				end
				if step then step() end
			end
			local function size(w) View.frame:SetWidth(w) View.frame:SetHeight(560) Mock.RunScript(View.frame, "OnSizeChanged") end
			for _, key in ipairs(keys) do
				truthy(View:Open(key))
				size(1060)
				look("card", function() truthy(Page:Open(key)) end)
				look("lineup", function() Page:Choose(BOB) end)
				look("lineup+chosen", function() Page:Place(BOB, 1) end)
				look("lineup+unsaved", function() Page:Do("fill") end)
				look("lineup+nothing to fill", function() Page.frame.field:SetText("bo 0") end)
				look("lineup+field", function() Page:Menu(Page.frame.save, LM.Model(key).groups[1][1]) end)
				look("lineup+menu", function() A.Widgets.Menu.Hide() Page.frame.field:SetText("") size(720) end)
				look("lineup+small", function() size(400) end)
				for _, part in ipairs({ "free", "groups", "roles" }) do look("lineup+narrow", function() Page.part = part View:Draw() end) end
				look("lineup+narrow roles", function() Page:Do("clear") end)
				look("lineup+empty", function() Page:Do("undo") Page:Leave() end)
				look("card+narrow", function() Page:Open(key) Page:Do("save") size(1060) end)
				look("lineup+saved", function() Page:Leave() end)
			end
			LM.Look = look_
			truthy(A.Integrations:SetSource("raid", "fdcp"))
			truthy(View:Open(keys[1]))
			look("card+fdcp", function() truthy(Page:Open(keys[1])) end)
			look("lineup+fdcp", function() size(400) end)
			look("lineup+fdcp narrow")
			eq(#Mock.errors, 0)
			if #wide > 0 then
				log(("width report %s (line-up): %d texts wider than their box"):format(client, #wide))
				for i = 1, math.min(#wide, 8) do log("  " .. wide[i]) end
			end
			if WIDTH_STRICT[Lc.current] then deepEq(wide, {}) end
		end)
	end)
end

describe("the keys the code reads", function()
	it("all exist in the English table (a missing one would show the key itself)", function()
		local en = loadLocale("enUS")
		local seen, missing = 0, {}
		for _, name in ipairs(Mock.loadedFiles) do
			if name:find("^AzerothAccord/") and not name:find("/Libs/") and not name:find("/Locale/") then
				local source = Mock.ReadSource(name)
				if source then
					for key in source:gmatch('L%["([A-Z][A-Z0-9_]*)"%]') do
						seen = seen + 1
						if not en[key] then missing[#missing + 1] = name .. ": " .. key end
					end
				end
			end
		end
		truthy(seen > 200, "the sources were really scanned")
		deepEq(missing, {})
	end)

	it("every key of a family built from a value exists for each value", function()
		local en = loadLocale("enUS")
		for _, kind in ipairs({ "WITHDRAW", "DEPOSIT", "DONATION" }) do
			truthy(en["BANKREQ_KIND_" .. kind], kind)
			truthy(en["BANKREQ_TIP_" .. kind], kind)
		end
		for _, action in ipairs({ "ACCEPT", "DECLINE", "WORKING", "READY", "HANDED", "RECEIVED", "CANCEL" }) do   -- M13.2
			truthy(en["ORD_DO_" .. action], action)
			truthy(en["ORD_ASK_" .. action], action)
		end
		for _, state in ipairs({ "REQUESTED", "ACCEPTED", "PROGRESS", "READY", "HANDED", "DELIVERED", "CANCELLED", "DECLINED",
			"EXPIRED", "LEFT" }) do truthy(en["ORD_ST_" .. state], state) end
		for _, step in ipairs({ "ACCEPTED", "DECLINED", "WORKING", "READY", "HANDED" }) do
			truthy(en["ORD_STEP_" .. step], step)
			truthy(en["ORD_NOTE_" .. step], step)
		end
		for _, status in ipairs({ "OPEN", "APPROVED", "REJECTED", "FULFILLED", "CANCELLED" }) do
			truthy(en["BANKREQ_STATUS_" .. status], status)
		end
		for _, status in ipairs({ "APPROVED", "REJECTED", "FULFILLED" }) do truthy(en["BANKNOTE_" .. status], status) end
		for _, mixing in ipairs({ "LOW", "MEDIUM", "HIGH" }) do truthy(en["MAP_MIXING_" .. mixing], mixing) end
		for _, k in ipairs({ "KIND", "ITEM", "COUNT", "AMOUNT", "LIMIT", "OTHER", "ACT", "GUILD" }) do truthy(en["BANKREQ_ERR_" .. k], k) end
		for _, k in ipairs({ "DEPOSIT", "WITHDRAW", "MOVE", "REPAIR", "WITHDRAWFORTAB", "BUYTAB" }) do truthy(en["BANKLOG_KIND_" .. k], k) end
		for _, id in ipairs(AzerothAccord.RosterModel.COLUMNS) do truthy(en[id.label], id.label) end
	end)
end)

describe("an Italian client", function()
	local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"

	before_boot(function(M)
		M.player.locale = "itIT"
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, professions = { { name = "Alchemy", rank = 285, max = 300 } } },
		} }
	end)

	it("shows the panel, every view and the member card in Italian without a Lua error", function()
		local A = AzerothAccord
		local text = function() return table.concat(Mock.PlainOutput(), "\n") end
		eq(GetLocale(), "itIT")
		for _, view in ipairs({ "actions", "roster", "professions", "reputation", "bank", "groups", "season",
			"availability", "raid", "handbook", "addons", "settings", "orders", "shopping", "levelling", "market", "goals", "news", "motd", "polls", "kudos",
			"builds", "legacy", "bingo", "quiz", "santa", "quests", "characters", "search", "timers", "progress", "overtime", "diary", "partners", "todo", "blacklist" }) do
			truthy(A.Shell:OpenView(view), view)
			Mock.Advance(2)
		end
		eq(#Mock.errors, 0)
		local labels = {}
		for _, v in ipairs(A.Shell:ViewList()) do labels[#labels + 1] = v.label end
		deepEq(labels, { "Centro azioni", "Annunci", "Storico MOTD", "Roster", "Professioni", "Ordini", "Lista della spesa", "Livellamento", "Reputazione", "Mentori", "Programma", "Banca",
			"Gruppi", "Missioni", "Mercato", "Obiettivi", "Season", "Raduni", "Raid", "Disponibilità", "Modelli e ripetizioni", "Manuale", "Sondaggi", "Kudos",
			"Build", "Alberi dei talenti", "Equipaggiamento", "Statistiche", "Guide", "Primati", "Bingo", "Quiz", "Secret Santa", "Addon della gilda", "Lista nera della gilda",
			"I miei personaggi", "Cerca", "Tempi", "Progressi", "Nel tempo", "Diario", "Giocato con", "Da fare", "Lista nera", "Ufficiali", "Profilo pubblico", "Impostazioni" })   -- the Personal pages (M19.7, M19.9-M19.14)
		-- the rail (M13.7): the destinations' names in Italian
		local names = {}
		for i, id in ipairs(A.Shell.content.rail.order) do names[i] = A.Shell.content.rail.items[id].name end
		deepEq(names, { "Home", "Personale", "Gilda", "Eventi", "Professioni", "Economia", "Build", "Raid", "Community",
			"Ufficiali", "Impostazioni" })
		A.Shell:OpenView("settings")
		eq(A.SettingsView.frame.title:GetText(), "Contatti condivisi con la gilda")
		eq(A.SettingsView.frame.mainTitle:GetText(), "Personaggio principale")
		Mock.Slash("/accord bogus")
		contains(text(), "Comando sconosciuto 'bogus'.")
	end)

	it("the Settings view saves and refuses a Discord name with Italian messages", function()
		local A = AzerothAccord
		A.Shell:OpenView("settings")
		local f = A.SettingsView.frame
		f.discordEdit:SetText("http://bad")
		f.save:Click()
		matches(said(f.status), "^Nome utente Discord non valido")
		eq(#Mock.errors, 0)
	end)

	it("ages and counts use the Italian words", function()
		local A = AzerothAccord
		eq(A.Shell.Ago(30), "adesso")
		eq(A.Shell.Ago(120), "2 min fa")
		eq(A.Shell.Ago(7200), "2 h fa")
		eq(A.Shell.Ago(172800), "2 g fa")
	end)
end)

-- SPEC-27 §9, LANG-80 (moved from M23.2 to M23.3): nothing that one client sends to another carries a translated text.
-- A notice one client raises on another carries a locale key and its values (the receiver writes it in its own
-- language), and a message put on the wire never takes a text out of `L`. The texts a player sends or copies by hand
-- (a whisper typed for them, the recruitment text, the reply to an applicant) are LANG-81: they are written into the
-- chat box or a copy box and change nothing before the player sends them.
describe("texts sent between clients (SPEC-27 LANG-80)", function()
	-- every call whose name matches `head` in the addon's sources, with its arguments up to the closing parenthesis
	local function callsOf(head)
		local out = {}
		for _, name in ipairs(Mock.loadedFiles) do
			if name:find("^AzerothAccord/") and not name:find("/Libs/") and not name:find("/Locale/") then
				local source = Mock.ReadSource(name)
				if source then
					local from = 1
					while true do
						local s, e = source:find(head, from)
						if not s then break end
						local depth, i, quote = 1, e + 1, nil
						while i <= #source and depth > 0 do
							local c = source:sub(i, i)
							if quote then
								if c == "\\" then i = i + 1 elseif c == quote then quote = nil end
							elseif c == '"' or c == "'" then quote = c
							elseif c == "(" then depth = depth + 1
							elseif c == ")" then depth = depth - 1 end
							i = i + 1
						end
						out[#out + 1] = { file = name, line = select(2, source:sub(1, s):gsub("\n", "")) + 1, text = source:sub(e + 1, i - 2) }
						from = e + 1
					end
				end
			end
		end
		return out
	end

	it("no call that sends a message takes a text out of L", function()
		local found, seen = {}, 0
		for _, head in ipairs({ "[%w_.:]*[Ss]end%(", "Transport:Send[%w_]*%(", "SendAddonMessage%(" }) do
			for _, c in ipairs(callsOf(head)) do
				seen = seen + 1
				if c.text:find("%f[%w_]L%[") or c.text:find("ns%.L%[") then
					found[#found + 1] = ("%s:%d: %s"):format(c.file, c.line, c.text:sub(1, 70):gsub("%s+", " "))
				end
			end
		end
		truthy(seen > 50, "the senders were really scanned (" .. seen .. ")")
		table.sort(found)
		deepEq(found, {})
	end)

	it("a notice is posted with a locale key and its values, never a finished sentence", function()
		local en = loadLocale("enUS")
		local found, seen = {}, 0
		for _, c in ipairs(callsOf("Notify:Post%(")) do
			seen = seen + 1
			if c.text:find("%f[%w_]L%[") or c.text:find("ns%.L%[") or c.text:find("text%s*=%s*[%w_.]*[Ff]ormat") then
				found[#found + 1] = ("%s:%d: a text is built before the notice"):format(c.file, c.line)
			end
			for key in c.text:gmatch('text%s*=%s*"([^"]*)"') do
				if not en[key] then found[#found + 1] = ("%s:%d: '%s' is not a locale key"):format(c.file, c.line, key) end
			end
		end
		truthy(seen > 5, "the notices were really scanned (" .. seen .. ")")
		table.sort(found)
		deepEq(found, {})
	end)
end)

describe("sentences joined (LANG-67, #485)", function()
	it("take a space in English and nothing in Chinese, skipping empty parts", function()
		local A = AzerothAccord
		eq(A.Locales.Sentences("One.", nil, "", "Two."), "One. Two.")
		local zh = loadLocale("zhCN")
		eq(zh.SENTENCE_SEP, "")
		eq(loadLocale("koKR").SENTENCE_SEP, " ")
		eq(zh.SENTENCE_STOP:format("甲"), "甲。")
		local L = A.Locales.root.L
		local old = L.SENTENCE_SEP
		L.SENTENCE_SEP = zh.SENTENCE_SEP
		eq(A.Locales.Sentences("一。", "二。"), "一。二。")
		L.SENTENCE_SEP = old
	end)

	it("the language setting lists Automatic and then Locales.LANGS, in order (#484)", function()
		local A = AzerothAccord
		local want = { "auto" }
		for _, lang in ipairs(A.Locales.LANGS) do want[#want + 1] = lang.code end
		deepEq(A.Config.LANGUAGES, want)
		deepEq(want, { "auto", unpack(ALL_CODES) })
		-- the menu offers the ones whose table is complete: the nine of M23, and each new one once translated
		local offered = {}
		for _, c in ipairs(A.SettingsModel.LanguageChoices()) do offered[#offered + 1] = c.id end
		local complete = { "auto" }
		for _, code in ipairs(ALL_CODES) do
			if A.Locales.Offered(code) then complete[#complete + 1] = code end
		end
		deepEq(offered, complete)
	end)
end)

-- ---------------------------------------------------------------------------------------------------------------------
-- 25 languages (M34.1, issue #665, SPEC-27 §2, §5.4, §7): the list, the map, the menu, the plural rules, the fonts per script
-- ---------------------------------------------------------------------------------------------------------------------
local NEW = { "zhTW", "ukUA", "elGR", "viVN", "idID", "jaJP", "plPL", "csCZ", "roRO", "huHU", "trTR", "nlNL", "svSE", "daDK",
	"nbNO", "fiFI" }
local NATIVE = { zhTW = "繁體中文", ukUA = "Українська", elGR = "Ελληνικά", viVN = "Tiếng Việt", idID = "Bahasa Indonesia",
	jaJP = "日本語", plPL = "Polski", csCZ = "Čeština", roRO = "Română", huHU = "Magyar", trTR = "Türkçe", nlNL = "Nederlands",
	svSE = "Svenska", daDK = "Dansk", nbNO = "Norsk bokmål", fiFI = "Suomi" }

describe("the 25 languages (M34.1)", function()
	it("list the 16 new ones after the nine, each under its native name, and nothing else", function()
		local Lc = AzerothAccord.Locales
		eq(#Lc.LANGS, 25)
		for i, code in ipairs(NEW) do
			local lang = Lc.LANGS[9 + i]
			eq(lang.code, code)
			eq(lang.name, NATIVE[code], code)
			eq(Lc.byCode[code], lang)
			truthy(lang.script, code .. " has a script")
		end
		local names = {}
		for _, lang in ipairs(Lc.LANGS) do
			falsy(names[lang.name], "the name " .. lang.name .. " is used twice")
			names[lang.name] = true
		end
	end)

	it("have a client locale only for zhTW: the other 15 are chosen in the setting, and Automatic never picks them", function()
		local Lc = AzerothAccord.Locales
		eq(Lc.CLIENT_MAP.zhTW, "zhTW")
		local reachable = {}
		for client, code in pairs(Lc.CLIENT_MAP) do
			truthy(Lc.byCode[code], client .. " maps to a table that is a language")
			reachable[code] = true
		end
		for _, code in ipairs(NEW) do
			if code ~= "zhTW" then
				falsy(reachable[code], code .. " is not the table of any client locale")
				eq(Lc.ClientTable(code), "enUS", "a client that says " .. code .. " is English")
			end
		end
		-- the two chains: only zhTW has a fallback, and it ends in a table that exists
		deepEq(Lc.CLIENT_FALLBACK, { zhTW = "zhCN" })
	end)

	it("serve a zhTW client with Simplified Chinese until zhTW is complete, then with its own table", function()
		local Lc = AzerothAccord.Locales
		local real = Lc.meta.zhTW   -- complete since M34.2: an incomplete one is simulated
		Lc.meta.zhTW = { complete = false }
		eq(Lc.ClientPick("zhTW"), "zhCN")
		Lc.meta.zhTW = { complete = true }
		eq(Lc.ClientPick("zhTW"), "zhTW")
		eq(Lc.Pick("auto", "zhTW"), "zhTW")
		eq(Lc.Pick("zhTW", "enUS"), "zhTW")
		eq(Lc.Pick("zhCN", "zhTW"), "zhCN", "a choice wins over the client")
		Lc.scripts.hant = false
		eq(Lc.Pick("auto", "zhTW"), "zhCN", "a Traditional script the client cannot draw falls back to Simplified")
		Lc.scripts.han = false
		eq(Lc.Pick("auto", "zhTW"), "enUS")
		Lc.meta.zhTW = real
	end)

	it("offer a new language in the menu only when its table is complete and its script drawable, under its native name", function()
		local A = AzerothAccord
		local Lc = A.Locales
		local function ids()
			local out = {}
			for i, c in ipairs(A.SettingsModel.LanguageChoices()) do out[i] = c.id end
			return table.concat(out, " ")
		end
		local before = ids()
		-- M34.17: all 25 tables are registered now, so no real code is left as the example of an unregistered table. The
		-- check is that every language of Locales.LANGS is registered, complete and in the menu.
		for _, lang in ipairs(Lc.LANGS) do
			if lang.code ~= "enUS" then
				truthy(Lc.meta[lang.code], lang.code .. " is registered")
				eq(Lc.meta[lang.code].complete, true, lang.code .. " is complete")
			end
			truthy(before:find(lang.code, 1, true), lang.code .. " is offered")
		end
		local jaMeta = Lc.meta.jaJP   -- M34.7: the Japanese table is registered and complete
		Lc.meta.jaJP = { complete = true }
		Lc.scripts.japanese = false
		truthy(ids():find("fiFI", 1, true))
		falsy(ids():find("jaJP", 1, true), "a script the client cannot draw is not offered")
		Lc.scripts.japanese = true
		truthy(ids():find("jaJP", 1, true))
		local row
		for _, c in ipairs(A.SettingsModel.LanguageChoices()) do
			if c.id == "fiFI" then row = c end
		end
		eq(row.text, "Suomi")
		eq(row.script, "latin")
		Lc.meta.jaJP = jaMeta
		eq(ids(), before)
	end)

	it("let a file register under any of the 24 codes and refuse a code that is not a language", function()
		local Lc = AzerothAccord.Locales
		for _, code in ipairs(NEW) do
			eq(Lc.Register(code, { complete = false }, function() end), true, code)
			eq(Lc.meta[code].complete, false, code)
		end
		eq(Lc.Register("xxXX", { complete = true }, function() end), false)
		eq(Lc.Register("enUS", { complete = true }, function() end), false)
		for _, code in ipairs(NEW) do Lc.meta[code] = nil end
	end)

	it("keep every language in the setting's list of saved values", function()
		local list = {}
		for _, code in ipairs(AzerothAccord.Config.LANGUAGES) do list[code] = true end
		for _, code in ipairs(ALL_CODES) do truthy(list[code], code) end
	end)
end)

describe("the plural rules of the languages with more than two forms (SPEC-27 LANG-65, M34.1)", function()
	local function forms(code, list)
		local Lc = AzerothAccord.Locales
		local out = {}
		for i, n in ipairs(list) do out[i] = Lc.PluralForm(n, code) end
		return table.concat(out, " ")
	end
	local ONE, FEW, MANY = "one", "few", "many"

	it("are Russian and Ukrainian: 1 and 21 one, 2-4 and 22-24 few, 11-14 and the rest many", function()
		for _, code in ipairs({ "ruRU", "ukUA" }) do
			eq(forms(code, { 1, 21, 101, 2, 4, 22, 104, 0, 5, 11, 12, 14, 20, 111, 112 }),
				table.concat({ ONE, ONE, ONE, FEW, FEW, FEW, FEW, MANY, MANY, MANY, MANY, MANY, MANY, MANY, MANY }, " "), code)
		end
	end)

	it("are Polish: only 1 is one, 2-4 and 22-24 few (never 12-14), the rest many", function()
		eq(forms("plPL", { 1, 21, 2, 3, 4, 22, 24, 32, 102, 0, 5, 11, 12, 13, 14, 15, 25, 111, 112 }),
			table.concat({ ONE, MANY, FEW, FEW, FEW, FEW, FEW, FEW, FEW, MANY, MANY, MANY, MANY, MANY, MANY, MANY, MANY, MANY, MANY }, " "))
	end)

	it("are Czech: 1 is one, 2-4 few, everything else many", function()
		eq(forms("csCZ", { 1, 2, 3, 4, 0, 5, 12, 21, 22, 100 }),
			table.concat({ ONE, FEW, FEW, FEW, MANY, MANY, MANY, MANY, MANY, MANY }, " "))
	end)

	it("are Romanian: 1 is one, 0 and 2-19 (also 102-119) few, 20 and the rest many", function()
		eq(forms("roRO", { 1, 0, 2, 19, 102, 119, 20, 21, 100, 101, 120 }),
			table.concat({ ONE, FEW, FEW, FEW, FEW, FEW, MANY, MANY, MANY, MANY, MANY }, " "))
	end)

	it("keep the English rule for every other table, including the languages with a single form", function()
		for _, code in ipairs({ "enUS", "itIT", "deDE", "nlNL", "svSE", "daDK", "nbNO", "fiFI", "huHU", "trTR", "elGR",
			"idID", "viVN", "jaJP", "koKR", "zhCN", "zhTW", "frFR", "esES", "ptBR" }) do
			eq(forms(code, { 1, 0, 2, 5, 21 }), table.concat({ ONE, MANY, MANY, MANY, MANY }, " "), code)
		end
	end)

	it("name exactly the five tables with three forms, which THREE_FORMS lists too", function()
		local Lc = AzerothAccord.Locales
		local rules = {}
		for code in pairs(Lc.PLURAL_RULES) do rules[#rules + 1] = code end
		table.sort(rules)
		deepEq(rules, { "csCZ", "plPL", "roRO", "ruRU", "ukUA" })
		for _, code in ipairs(rules) do eq(Lc.THREE_FORMS[code], true, code) end
	end)

	it("pick the _FEW key of a table that has it, in the table in use, and the many key otherwise", function()
		local A = AzerothAccord
		local Lc = A.Locales
		local L = Lc.root.L
		Lc.current = "plPL"
		local one, many = "DIGEST_JOINED_ONE", "DIGEST_JOINED"
		eq(Lc.PluralKey(1, one, many), one)
		eq(Lc.PluralKey(5, one, many), many)
		eq(Lc.PluralKey(3, one, many), many, "without a _FEW key the many form applies")
		rawset(L, "DIGEST_JOINED_FEW", "few")
		eq(Lc.PluralKey(3, one, many), "DIGEST_JOINED_FEW")
		eq(Lc.PluralKey(12, one, many), many)
		rawset(L, "DIGEST_JOINED_FEW", nil)
		Lc.current = "enUS"
	end)
end)

describe("the fonts per script (SPEC-27 §5.4, M34.1)", function()
	it("give every script of the 25 languages a sample, a font plan and a font group", function()
		local A = AzerothAccord
		local Lc = A.Locales
		for _, lang in ipairs(Lc.LANGS) do
			if lang.script ~= "latin" then
				truthy(Lc.SAMPLES[lang.script], lang.code .. ": a sample of " .. lang.script .. " for the probe (LANG-43)")
				truthy(A.Assets.scriptFonts[lang.script], lang.code .. ": a font plan for " .. lang.script)
			end
		end
		eq(Lc.FontGroup("han"), "chinese")
		eq(Lc.FontGroup("hant"), "chinese")
		eq(Lc.FontGroup("greek"), "greek")
		eq(Lc.FontGroup("cyrillic"), "cyrillic")
	end)

	it("draw Cyrillic, Greek, Vietnamese and Latin Extended with the bundled Noto Sans file, whatever the client", function()
		local A = AzerothAccord
		local Lc = A.Locales
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		for _, script in ipairs({ "cyrillic", "greek", "vietnamese", "latinext" }) do
			local set, source = Lc.ApplyScriptFont(fs, script, 13)
			truthy(set, script)
			eq(source, "addon", script)
			truthy((fs:GetFont()):find("NotoSans-Regular.ttf", 1, true), script)
		end
		local scripts = Lc.ProbeScripts()
		for _, script in ipairs({ "cyrillic", "greek", "vietnamese", "latinext" }) do eq(scripts[script], true, script) end
	end)

	it("name the files M34.2 adds for Japanese and Traditional Chinese, and use the game's font until they exist", function()
		local A = AzerothAccord
		eq(A.Assets.scriptFonts.japanese, "notoJapanese")
		eq(A.Assets.scriptFonts.hant, "notoHant")
		if not A.Assets.fonts.notoJapanese and not A.Assets.fonts.notoHant then
			local fs = UIParent:CreateFontString(nil, "OVERLAY")
			local set, source = A.Locales.ApplyScriptFont(fs, "japanese", 13)
			truthy(set == false or source == "game", "no bundled file: the game's font object, or nothing")
		end
		eq(A.Locales.Script("jaJP"), "japanese")
		eq(A.Locales.Script("zhTW"), "hant")
	end)

	it("break lines between characters for every script written without spaces: Chinese in both forms and Japanese", function()
		local Lc = AzerothAccord.Locales
		for _, code in ipairs({ "zhCN", "zhTW", "jaJP" }) do eq(Lc.NonSpaceWrap(code), true, code) end
		for _, code in ipairs({ "koKR", "viVN", "elGR", "plPL", "enUS" }) do eq(Lc.NonSpaceWrap(code), false, code) end
	end)

	it("list the new scripts in the /accord debug line", function()
		local line = AzerothAccord.Locales.DebugLine()
		for _, script in ipairs({ "greek", "vietnamese", "latinext", "hant", "japanese" }) do
			contains(line, script .. ":")
		end
	end)
end)

describe("a zhTW client with the table of its own (M34.1, M34.2)", function()
	before_boot(function(M) M.player.locale = "zhTW" end)

	it("reads Traditional Chinese with the game's own font, which draws both forms", function()
		local A = AzerothAccord
		local Lc = A.Locales
		eq(Lc.client, "zhTW")
		eq(Lc.current, "zhTW")
		eq(Lc.Script(Lc.client), "hant")
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		local set, source = Lc.ApplyScriptFont(fs, "han", 12)
		truthy(set)
		eq(source, "game", "a client of the Chinese group uses its own file for Simplified too")
		local set2, source2 = Lc.ApplyScriptFont(fs, "hant", 12)
		truthy(set2)
		eq(source2, "game")
	end)
end)

describe("each language added by M34 that has a table (M34.1: the same check for every language step)", function()
	before_boot(function(M)
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B", professions = { { name = "Alchemy", rank = 285, max = 300 } } },
		} }
	end)

	it("is chosen in the setting on an English client and draws every view without a Lua error", function()
		local A = AzerothAccord
		local added = {}
		for i, code in ipairs(ALL_CODES) do
			if i > #NINE and Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua") then added[#added + 1] = code end
		end
		-- the nine of M23 have their own tests above; a language step adds its file to the TOC and this test takes it, with no
		-- line of its own to write (a step adds its own width check: WIDTH_STRICT, once its views are clean)
		for _, code in ipairs(added) do
			local tbl, meta = loadLocale(code)
			if meta.complete then
				AzerothAccordDB.settings.language = code
				Mock.Reload()
				A = AzerothAccord
				eq(A.Locales.current, code, code .. ": offered once complete and drawable")
				eq(A.Locales.Script(code), A.Locales.byCode[code].script)
				A.Shell:OpenView("settings")
				eq(#Mock.errors, 0, code .. ": the Settings page")
				local wide, seen = {}, {}
				for _, view in ipairs(VIEWS) do
					truthy(A.Shell:OpenView(view), code .. ": " .. view)
					Mock.Advance(2)
					for _, line in ipairs(overflows(view, false)) do
						if not seen[line] then seen[line] = true; wide[#wide + 1] = line end
					end
				end
				eq(#Mock.errors, 0, code .. ": every view")
				if #wide > 0 then
					log(("width report %s: %d texts wider than their box"):format(code, #wide))
					for i = 1, math.min(#wide, 40) do log("  " .. wide[i]) end
				end
				if WIDTH_STRICT[code] then deepEq(wide, {}, code .. ": no text wider than its box (LANG-61)") end
			end
		end
	end)
end)
