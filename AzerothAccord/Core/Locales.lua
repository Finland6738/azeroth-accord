-- Locales: the interface languages (SPEC-27, ADR 0039 and 0054; nine since M23.2, 25 from M34, see Locale/ for the tables
-- that exist). Lua 5.1.
-- AceLocale keeps only the client's table, and the language setting cannot be read before ADDON_LOADED, so every
-- language file but English registers its strings here, whatever the client's language (LANG-21):
--   ns.Locales.Register("frFR", { complete = false }, function(L) L[key] = text ... end)
-- At ADDON_LOADED Config calls Locales.Apply(): it probes which scripts the client can draw (LANG-43), picks one table
-- (Locales.Pick, LANG-22, §4.2), writes its strings over English in AceLocale's table and drops the others.
-- Accord never sets GAME_LOCALE (LANG-23).
--
-- Reads of L while the files load (a view's label in its registration, a command's help) get English: they are recorded,
-- and Apply writes the chosen text into the registries that hold them (Locales.Retranslate, SPEC-27 LANG-24 as amended
-- by SPEC-10 Q244). Any other read at load time is a bug that Tests/test_locales.lua reports.
--
--   Locales.LANGS            the 25 languages in the order of SPEC-27 §2: { code, name (in its own language), script }
--   Locales.CLIENT_MAP       client locale -> table (esMX -> esES, ptPT -> ptBR, enGB -> enUS; the 15 languages with no client
--                            locale are not in it, they are chosen in the setting only; LANG-10)
--   Locales.CLIENT_FALLBACK  table -> the table that serves a client until the first is complete (zhTW -> zhCN; LANG-11)
--   Locales.PLURAL_RULES     code -> the rule of the languages with three forms (ruRU, ukUA, plPL, csCZ, roRO; LANG-65)
--   Locales.PluralForm(n) / Plural(n, one, few, many) / PluralKey(n, oneKey, manyKey)  the plural form of a count (LANG-65)
--   Locales.FontGroup(script)  the scripts one game font draws together (han and hant: Chinese; LANG-42b)
--   Locales.Pick(choice, client)  the table to use: "auto" follows the client; an incomplete or undrawable one is English
--   Locales.Offered(code)    true when the setting may offer the language (complete and drawable, LANG-32)
--   Locales.Resolve(choice, client)  the table at load and the choice kept when it cannot be used now (LANG-32)
--   Locales.current          the table in use after Apply ("enUS" before)
--   Locales.scripts          { latin = true, cyrillic = bool, hangul = bool, han = bool } after the probe
--   Locales.ApplyScriptFont(target, script, size)  gives a font string or font object a font that draws `script`
--   Locales.NonSpaceWrap(code)  true for a table written without spaces between words (Chinese, LANG-62, M23.6)
--   Locales.Sentences(...)  whole translated sentences joined with the table's separator (LANG-67)
local ADDON_NAME, ns = ...
ns = ns or {}
local Locales = {}
ns.Locales = Locales
Locales.root = ns   -- the namespace Retranslate walks (and the test of LANG-24)

local pairs, ipairs, type, abs, rawget, rawset = pairs, ipairs, type, math.abs, rawget, rawset

-- The table of SPEC-27 §2, in its order: the menu of the setting lists them so (LANG-30).
Locales.LANGS = {
	{ code = "enUS", name = "English", script = "latin" },
	{ code = "itIT", name = "Italiano", script = "latin" },
	{ code = "frFR", name = "Français", script = "latin" },
	{ code = "deDE", name = "Deutsch", script = "latin" },
	{ code = "esES", name = "Español", script = "latin" },
	{ code = "ptBR", name = "Português (Brasil)", script = "latin" },
	{ code = "ruRU", name = "Русский", script = "cyrillic" },
	{ code = "koKR", name = "한국어", script = "hangul" },
	{ code = "zhCN", name = "简体中文", script = "han" },
	-- M34 (issue #665): the 16 languages added, each a table of its own once translated. Only zhTW has a client locale.
	{ code = "zhTW", name = "繁體中文", script = "hant" },
	{ code = "ukUA", name = "Українська", script = "cyrillic" },
	{ code = "elGR", name = "Ελληνικά", script = "greek" },
	{ code = "viVN", name = "Tiếng Việt", script = "vietnamese" },
	{ code = "idID", name = "Bahasa Indonesia", script = "latin" },
	{ code = "jaJP", name = "日本語", script = "japanese" },
	{ code = "plPL", name = "Polski", script = "latinext" },
	{ code = "csCZ", name = "Čeština", script = "latinext" },
	{ code = "roRO", name = "Română", script = "latinext" },
	{ code = "huHU", name = "Magyar", script = "latinext" },
	{ code = "trTR", name = "Türkçe", script = "latinext" },
	{ code = "nlNL", name = "Nederlands", script = "latin" },
	{ code = "svSE", name = "Svenska", script = "latin" },
	{ code = "daDK", name = "Dansk", script = "latin" },
	{ code = "nbNO", name = "Norsk bokmål", script = "latin" },
	{ code = "fiFI", name = "Suomi", script = "latin" },
}
Locales.byCode = {}
for _, lang in ipairs(Locales.LANGS) do Locales.byCode[lang.code] = lang end

Locales.CLIENT_MAP = {
	enUS = "enUS", enGB = "enUS", itIT = "itIT", frFR = "frFR", deDE = "deDE", esES = "esES", esMX = "esES",
	ptBR = "ptBR", ptPT = "ptBR", ruRU = "ruRU", koKR = "koKR", zhCN = "zhCN", zhTW = "zhTW",
}
-- A client whose own table is not complete yet is served by this one (LANG-11): a zhTW client reads Simplified Chinese
-- until zhTW is translated, as it did before M34. The chain ends at English.
Locales.CLIENT_FALLBACK = { zhTW = "zhCN" }

-- Two letters of each non-Latin script, and as many characters of the private use area that no font has (LANG-43).
-- latinext: Latin Extended-A and the Romanian comma letters; vietnamese: stacked diacritics; hant: traditional-only
-- characters; japanese: two kanji (the kana are checked in Tests/test_fonts.lua against the file M34.7 bundles, SPEC-27 §5.4).
Locales.SAMPLES = { cyrillic = "Жж", hangul = "한글", han = "中文", greek = "Ωλ", vietnamese = "ệở", latinext = "Łő",
	hant = "體繁", japanese = "日本" }
Locales.BOXES = "\238\128\128\238\128\129"   -- U+E000 U+E001

Locales.meta = { enUS = { complete = true } }   -- code -> { complete } as the file says it (tools/locale_status.py --write)
Locales.pending = {}                              -- code -> the function that writes its strings, until Apply
Locales.scripts = { latin = true }
Locales.current = "enUS"
Locales.loadReads = {}                            -- key -> true: read from L before Apply

---------------------------------------------------------------------------------------------------------------------
-- Registration and the choice
---------------------------------------------------------------------------------------------------------------------
-- A language file registers itself. `meta.complete` is true only when the table has every English key (LANG-03).
function Locales.Register(code, meta, fn)
	if not Locales.byCode[code] or code == "enUS" or type(fn) ~= "function" then return false end
	Locales.meta[code] = { complete = type(meta) == "table" and meta.complete == true }
	if Locales.pending then Locales.pending[code] = fn end
	return true
end

function Locales.Script(code)
	local lang = Locales.byCode[code or Locales.current]
	return lang and lang.script or "latin"
end

-- LANG-62: a table whose script writes words without spaces (Chinese) breaks its lines between any two characters, so
-- the multi-line texts of Accord call FontString:SetNonSpaceWrap(true) under it. Korean puts spaces between words.
Locales.NO_SPACES = { han = true, hant = true, japanese = true }   -- M34: Traditional Chinese and Japanese too
function Locales.NonSpaceWrap(code)
	return Locales.NO_SPACES[Locales.Script(code)] == true
end

-- LANG-67: joins whole translated sentences with L.SENTENCE_SEP (" ", nothing in Chinese); nil and "" are skipped.
-- Only for sentences: a name and a title, a number and its unit keep their own space.
function Locales.Sentences(...)
	local parts = {}
	for i = 1, select("#", ...) do
		local s = select(i, ...)
		if s ~= nil and s ~= "" then parts[#parts + 1] = s end
	end
	return table.concat(parts, ns.L["SENTENCE_SEP"])
end

function Locales.Name(code)
	local lang = Locales.byCode[code]
	return lang and lang.name or tostring(code)
end

function Locales.Complete(code)
	return code == "enUS" or (Locales.meta[code] ~= nil and Locales.meta[code].complete == true)
end

function Locales.Drawable(code)
	local script = Locales.Script(code)
	return script == "latin" or Locales.scripts[script] == true
end

-- LANG-32: a language is offered when its table is complete and the client can draw it.
function Locales.Offered(code)
	return Locales.byCode[code] ~= nil and Locales.Complete(code) and Locales.Drawable(code)
end

-- The client's table (LANG-10): any locale the map does not know is English.
function Locales.ClientTable(client)
	if client == nil then client = type(GetLocale) == "function" and GetLocale() or "enUS" end
	return Locales.CLIENT_MAP[client] or "enUS"
end

-- The table for a client: its own when that is offered, else the next of CLIENT_FALLBACK, else English (LANG-11).
function Locales.ClientPick(client)
	local code, hops = Locales.ClientTable(client), 0
	while code and not Locales.Offered(code) and hops < 4 do
		code, hops = Locales.CLIENT_FALLBACK[code], hops + 1
	end
	return code and Locales.Offered(code) and code or "enUS"
end

-- SPEC-27 §4.2, written once: Apply, the line of the setting and the tests use it.
function Locales.Pick(choice, client)
	if choice == nil or choice == "auto" or not Locales.byCode[choice] then
		return Locales.ClientPick(client)
	end
	return Locales.Offered(choice) and choice or "enUS"
end

-- LANG-32 at load: the table for the saved `choice`, and that choice again when it cannot be used now (incomplete in this
-- version, or not drawable on this client). It then follows Automatic for this load and the saved value is not touched
-- (review L10N-05): returns code, kept.
function Locales.Resolve(choice, client)
	if choice ~= nil and choice ~= "auto" and Locales.byCode[choice] and not Locales.Offered(choice) then
		return Locales.Pick("auto", client), choice
	end
	return Locales.Pick(choice, client), nil
end

---------------------------------------------------------------------------------------------------------------------
-- Plural forms (SPEC-27 LANG-65, M23.5, M34)
---------------------------------------------------------------------------------------------------------------------
-- The languages with three forms (one, few, many) and the rule of each (CLDR, integers). East Slavic (Russian, Ukrainian):
-- 1, 21, 31, ... take the first, 2-4, 22-24, ... the second, the rest the third (11-14 included). Polish: only 1 is the
-- first, 2-4 and 22-24, ... the second (not 12-14), the rest the third. Czech: 1; 2-4; the rest. Romanian: 1; 0 and 2-19
-- and 102-119, ...; the rest. Every other table keeps the English rule: one for 1, the plain key for any other number (the
-- languages with a single form, Chinese, Japanese, Korean, Vietnamese and Indonesian, write the same sentence in both).
Locales.PLURAL_RULES = { ruRU = "slavic", ukUA = "slavic", plPL = "polish", csCZ = "czech", roRO = "romanian" }
Locales.THREE_FORMS = {}
for code in pairs(Locales.PLURAL_RULES) do Locales.THREE_FORMS[code] = true end

function Locales.PluralForm(n, code)
	n = abs(tonumber(n) or 0)
	n = n - n % 1
	local rule = Locales.PLURAL_RULES[code or Locales.current]
	if rule then
		local m10, m100 = n % 10, n % 100
		if rule == "slavic" then
			if m10 == 1 and m100 ~= 11 then return "one" end
			if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then return "few" end
		elseif rule == "polish" then
			if n == 1 then return "one" end
			if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then return "few" end
		elseif rule == "czech" then
			if n == 1 then return "one" end
			if n >= 2 and n <= 4 then return "few" end
		elseif rule == "romanian" then
			if n == 1 then return "one" end
			if n == 0 or (m100 >= 2 and m100 <= 19) then return "few" end
		end
		return "many"
	end
	return n == 1 and "one" or "many"
end

-- The text for a count: Plural(n, "1 tank", "2 tanks", "5 tanks") picks by the rule of the table in use.
function Locales.Plural(n, one, few, many)
	local form = Locales.PluralForm(n)
	if form == "one" then return one end
	if form == "few" then return few end
	return many
end

-- The L key for a count. `oneKey` ends in _ONE (the first form), `manyKey` is the plain key; a table with three forms adds
-- the _FEW key next to _ONE (the key checks allow it only there). Without that key the many form is used.
function Locales.PluralKey(n, oneKey, manyKey)
	local form = Locales.PluralForm(n)
	if form == "one" then return oneKey end
	if form == "few" then
		local fewKey = oneKey:gsub("_ONE$", "_FEW")
		local L = ns.L
		if fewKey ~= oneKey and L and rawget(L, fewKey) ~= nil then return fewKey end
	end
	return manyKey
end

---------------------------------------------------------------------------------------------------------------------
-- Fonts per script (SPEC-27 §5, Q240)
---------------------------------------------------------------------------------------------------------------------
-- LANG-42b: scripts that one game font draws together. A zhTW or zhCN client's own file has both Chinese forms, so the
-- test "is the client of this script" compares groups. Any other script is its own group.
Locales.FONT_GROUPS = { han = "chinese", hant = "chinese" }
function Locales.FontGroup(script)
	return Locales.FONT_GROUPS[script] or script
end

-- The game's font object closest to `size` points; it is a family with a file per alphabet [verify on Forever].
function Locales.GameFontObject(size)
	local names
	if (size or 13) >= 16 then
		names = { "GameFontHighlightLarge", "GameFontNormalLarge", "GameFontHighlight" }
	elseif (size or 13) <= 11 then
		names = { "GameFontHighlightSmall", "GameFontNormalSmall", "GameFontHighlight" }
	else
		names = { "GameFontHighlight", "GameFontNormal" }
	end
	for _, name in ipairs(names) do
		if type(_G[name]) == "table" then return _G[name] end
	end
	return nil
end

-- Gives `target` (a FontString or a font object) a font that draws `script` at about `size` points (LANG-41/42,
-- ADR 0045). On a client of that script the game's own file draws it (STANDARD_TEXT_FONT): it also has the letters of
-- the names the game gives. On any other client, the addon's Noto file of the script; if that does not load (a new file
-- needs a restart of the game, not a /reload), a game font object. Returns true and "game" or "addon" when a font was set,
-- and as a third value the file it set (nil when it was a game font object: Theme builds the font families from it).
function Locales.ApplyScriptFont(target, script, size)
	if Locales.FontGroup(Locales.Script(Locales.ClientTable())) == Locales.FontGroup(script) then
		local path = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
		return target:SetFont(path, size or 13, "") and true or false, "game", path
	end
	local Assets = ns.Assets
	local key = Assets and Assets.scriptFonts and Assets.scriptFonts[script]
	local face = key and Assets.fonts[key]
	if face and target:SetFont(face.path, size or 13, "") then return true, "addon", face.path end
	local obj = Locales.GameFontObject(size)
	if not obj then return false end
	target:SetFontObject(obj)
	return true, "game"
end

-- LANG-43: a hidden FontString with the font of each non-Latin script. The addon's own file, once loaded, has the letters
-- (Tests/test_fonts.lua), so the script is drawable. With a game font it draws two sample letters and two characters no
-- font has; a width of zero, or the width of the missing characters, means the client cannot draw that script. (The
-- widths are not compared for the addon's files: the missing glyph of a CJK font is as wide as a hanzi.)
function Locales.ProbeScripts()
	local scripts = { latin = true }
	local holder = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
	local fs = holder and holder.CreateFontString and holder:CreateFontString(nil, "OVERLAY") or nil
	for script, sample in pairs(Locales.SAMPLES) do
		local ok = false
		local set, source
		if fs then set, source = Locales.ApplyScriptFont(fs, script, 13) end
		if set and source == "addon" then
			ok = true
		elseif set then
			fs:SetText(Locales.BOXES)
			local none = fs:GetStringWidth() or 0
			fs:SetText(sample)
			local width = fs:GetStringWidth() or 0
			ok = width > 0 and abs(width - none) > 0.5
		end
		scripts[script] = ok
	end
	if fs then fs:SetText("") end
	if holder then holder:Hide() end
	Locales.scripts = scripts
	return scripts
end

---------------------------------------------------------------------------------------------------------------------
-- The table of strings
---------------------------------------------------------------------------------------------------------------------
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local app = AceLocale and AceLocale:GetLocale(ADDON_NAME, true)
local english, appMeta

-- From here to Apply, L answers from a copy of the English table and records every key read (LANG-24).
if app then
	english, appMeta = {}, getmetatable(app)
	for k, v in pairs(app) do english[k] = v end
	for k in pairs(english) do rawset(app, k, nil) end
	setmetatable(app, { __index = function(t, k)
		local v = english[k]
		if v == nil then
			if appMeta and type(appMeta.__index) == "function" then return appMeta.__index(t, k) end
			return k
		end
		Locales.loadReads[k] = true
		return v
	end })
end

-- The fields of a registry that may hold a text read at load time (a label, a page label, a command's help, a title, a column's tip).
Locales.RETRANSLATE_FIELDS = { label = true, pageLabel = true, help = true, title = true, tip = true }
Locales.RETRANSLATE_DEPTH = 5
Locales.RETRANSLATE_GLOBALS = { "BINDING_HEADER_AZACCORD", "BINDING_NAME_AZACCORD_TOGGLE", "BINDING_NAME_AZACCORD_ACTIONS",
	"BINDING_NAME_AZACCORD_GROUPS", "BINDING_NAME_AZACCORD_CHARACTERS", "BINDING_NAME_AZACCORD_SEARCH" }

-- Writes the chosen text into every field of RETRANSLATE_FIELDS, under `root` (ns) down to RETRANSLATE_DEPTH, whose
-- value is the English text of a key read at load time. Frames, the SavedVariables and the strings themselves are not
-- walked. `swap` maps an English text to the chosen one. Returns the number of fields changed.
function Locales.Retranslate(root, swap)
	local changed, seen = 0, {}
	local skip = {}
	-- not walked: the strings themselves, the saved data, and the sections of /accord debug (English, LANG-50)
	for _, t in ipairs({ app or false, english or false, Locales, ns.Config or false, ns.addon and ns.addon.debugSections or false,
		_G.AzerothAccordDB or false,
		_G.AzerothAccordCharDB or false, _G.AzerothAccordPersonalDB or false }) do
		if t then skip[t] = true end
	end
	-- breadth first, so that a table is reached by its shortest path and its fields are within the depth
	local queue, head, tail = { { root, 0 } }, 1, 1
	while queue[head] do
		local t, depth = queue[head][1], queue[head][2]
		queue[head] = nil
		head = head + 1
		local mt = getmetatable(t)
		local frame = type(rawget(t, 0)) == "userdata"
			or (type(mt) == "table" and type(mt.__index) == "table" and rawget(mt.__index, "GetObjectType") ~= nil)
		if not (seen[t] or skip[t] or frame) then
			seen[t] = true
			for k, v in pairs(t) do
				if type(v) == "string" then
					if Locales.RETRANSLATE_FIELDS[k] and swap[v] then
						t[k] = swap[v]
						changed = changed + 1
					end
				elseif type(v) == "table" and depth < Locales.RETRANSLATE_DEPTH and not seen[v] then
					tail = tail + 1
					queue[tail] = { v, depth + 1 }
				end
			end
		end
	end
	for _, name in ipairs(Locales.RETRANSLATE_GLOBALS) do
		local v = _G[name]
		if type(v) == "string" and swap[v] then
			_G[name] = swap[v]
			changed = changed + 1
		end
	end
	return changed
end

-- ADDON_LOADED, after the SavedVariables (Config:Load): probe, pick, write the chosen table over English, drop the
-- others. Runs once per load of the interface: a new choice waits for a reload (LANG-33).
function Locales.Apply()
	if Locales.applied then return Locales.current end
	Locales.applied = true
	Locales.ProbeScripts()
	local Config = ns.Config
	local choice = Config and Config.db and Config:Get("account.settings.language") or "auto"
	local client = Locales.ClientTable()
	-- LANG-32: a chosen language the client cannot draw (or a table no longer complete) follows Automatic for this load
	-- only. The saved choice stays (review L10N-05): the next version that completes the table, or a probe that works
	-- again, brings it back without the player choosing it again.
	local code, kept = Locales.Resolve(choice, client)
	local reset = kept
	Locales.client, Locales.choice, Locales.kept = client, choice, kept
	if app then
		for k, v in pairs(english) do rawset(app, k, v) end
		setmetatable(app, appMeta)
		local fn = Locales.pending and Locales.pending[code]
		if fn then
			local ok, err = pcall(fn, app)
			if not ok then
				for k, v in pairs(english) do rawset(app, k, v) end   -- a broken file: English, never half a table
				code = "enUS"
				if ns.Diagnostics then ns.Diagnostics.Capture(err) end
				if geterrorhandler then geterrorhandler()(err) end
			end
		end
		if code ~= "enUS" then
			local swap = {}
			for k in pairs(Locales.loadReads) do
				local old, new = english[k], rawget(app, k)
				if type(new) == "string" and old ~= new then swap[old] = new end
			end
			Locales.retranslated = Locales.Retranslate(ns, swap)
		end
	end
	Locales.current = code
	Locales.pending, english = nil, nil
	-- LANG-45: Automatic on a client whose own script did not draw (it should) falls back to English, said once
	if not reset and choice == "auto" and code == "enUS" and client ~= "enUS" then
		local own, hops = client, 0
		while own and not Locales.Complete(own) and hops < 4 do own, hops = Locales.CLIENT_FALLBACK[own], hops + 1 end
		if own and Locales.Complete(own) and not Locales.Drawable(own) then reset = own end
	end
	if reset and ns.addon and ns.addon.Print and app then
		ns.addon:Print(app[kept and "LANG_KEPT" or "LANG_RESET"]:format(Locales.Name(reset)))
	end
	return code
end

-- The line of /accord debug (LANG-50): in English, always.
function Locales.DebugLine()
	local s = Locales.scripts
	local available = ""
	if type(GetAvailableLocales) == "function" then
		local ok, list = pcall(function() return { GetAvailableLocales() } end)
		if ok and type(list) == "table" then
			local parts = {}
			for _, v in ipairs(list) do parts[#parts + 1] = tostring(v) end
			available = " available=" .. table.concat(parts, ",")
		end
	end
	local extra = {}
	for _, script in ipairs({ "greek", "vietnamese", "latinext", "hant", "japanese" }) do   -- M34: after the first three
		extra[#extra + 1] = ("%s:%s"):format(script, tostring(s[script] == true))
	end
	return ("language: client=%s choice=%s table=%s scripts=cyrillic:%s,hangul:%s,han:%s,%s%s"):format(
		tostring(Locales.client or Locales.ClientTable()), tostring(Locales.choice or "auto"), tostring(Locales.current),
		tostring(s.cyrillic == true), tostring(s.hangul == true), tostring(s.han == true), table.concat(extra, ","), available)
end
