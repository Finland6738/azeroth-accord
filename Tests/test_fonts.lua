-- The fonts for Russian, Korean and Chinese (issue #605, ADR 0045, tools/make_script_fonts.py): the character map of
-- each file is read here, and it must hold every character of the locale table of its script and the ranges a player
-- types names and messages in.

local floor = math.floor

local function u16(s, at) local a, b = s:byte(at, at + 1) return a * 256 + b end
local function u32(s, at) return u16(s, at) * 65536 + u16(s, at + 2) end

-- { [code point] = true } from the cmap table (formats 4 and 12) of the TrueType file Media/Fonts/<name>.
local cmaps = {}
local function cmap(name)
	if cmaps[name] then return cmaps[name] end
	local data = Mock.ReadAddonFile("Media/Fonts/" .. name)
	local at
	for i = 0, u16(data, 5) - 1 do
		local record = 13 + i * 16
		if data:sub(record, record + 3) == "cmap" then at = u32(data, record + 8) + 1 end
	end
	local out = {}
	for i = 0, u16(data, at + 2) - 1 do
		local sub = at + u32(data, at + 8 + i * 8)
		local format = u16(data, sub)
		if format == 4 then
			local segments = u16(data, sub + 6) / 2
			local ends, starts = sub + 14, sub + 16 + segments * 2
			local deltas, offsets = starts + segments * 2, starts + segments * 4
			for k = 0, segments - 1 do
				local first, last = u16(data, starts + k * 2), u16(data, ends + k * 2)
				local delta, offset = u16(data, deltas + k * 2), u16(data, offsets + k * 2)
				for c = first, last do
					if c ~= 65535 then
						local glyph
						if offset == 0 then
							glyph = (c + delta) % 65536
						else
							glyph = u16(data, offsets + k * 2 + offset + (c - first) * 2)
						end
						if glyph ~= 0 then out[c] = true end
					end
				end
			end
		elseif format == 12 then
			for k = 0, u32(data, sub + 12) - 1 do
				local group = sub + 16 + k * 12
				for c = u32(data, group), u32(data, group + 4) do out[c] = true end
			end
		end
	end
	cmaps[name] = out
	return out
end

local function codePoints(text)
	local out = {}
	local i = 1
	while i <= #text do
		local b = text:byte(i)
		local n = b < 128 and 1 or b < 224 and 2 or b < 240 and 3 or 4
		local c = n == 1 and b or b % (n == 2 and 32 or n == 3 and 16 or 8)
		for k = 1, n - 1 do c = c * 64 + text:byte(i + k) % 64 end
		out[#out + 1] = c
		i = i + n
	end
	return out
end

local function strings(code)
	local tbl = {}
	local ns = { Locales = { Register = function(_, _, fn) fn(tbl) end } }
	local chunk = assert(loadstring(Mock.ReadSource("AzerothAccord/Locale/" .. code .. ".lua"), code))
	setfenv(chunk, {})
	chunk("AzerothAccord", ns)
	return tbl
end

local function missing(set, first, last)
	local n = 0
	for c = first, last do
		if not set[c] then n = n + 1 end
	end
	return n
end

local FILES = { ruRU = "NotoSans-Regular.ttf", koKR = "NotoSansKR-Regular.ttf", zhCN = "NotoSansSC-Regular.ttf",
	zhTW = "NotoSansTC-Regular.ttf", jaJP = "NotoSansJP-Regular.ttf" }   -- zhTW: M34.2, jaJP: M34.7
-- the file each script uses besides the three above (M34.1, SPEC-27 §5.4): Noto Sans draws all four of these
local FILE_OF_SCRIPT = { cyrillic = "NotoSans-Regular.ttf", greek = "NotoSans-Regular.ttf", vietnamese = "NotoSans-Regular.ttf",
	latinext = "NotoSans-Regular.ttf" }

describe("the fonts of the non-Latin scripts (ADR 0045)", function()
	it("are the files UI/Assets.lua names for each script", function()
		local A = AzerothAccord.Assets
		for _, lang in ipairs(AzerothAccord.Locales.LANGS) do
			if lang.script ~= "latin" then
				local key = A.scriptFonts[lang.script]
				truthy(key, lang.code .. ": a font plan for " .. lang.script)
				local face = A.fonts[key]
				-- every one of the non-Latin scripts has its file now (zhTW since M34.2, jaJP since M34.7)
				if face then truthy(face.path:find(FILES[lang.code] or FILE_OF_SCRIPT[lang.script] or "?", 1, true), lang.code) end
			end
		end
	end)

	it("have every character of their locale table and of their language's name", function()
		for code, file in pairs(FILES) do
			local set, bad, seen = cmap(file), {}, {}
			local texts = { AzerothAccord.Locales.Name(code) }
			for _, v in pairs(strings(code)) do
				if type(v) == "string" then texts[#texts + 1] = v end
			end
			truthy(#texts > 300, code .. ": the table was read")
			for _, text in ipairs(texts) do
				for _, c in ipairs(codePoints(text)) do
					if c >= 32 and not set[c] and not seen[c] then
						seen[c] = true
						bad[#bad + 1] = ("U+%04X"):format(c)
					end
				end
			end
			eq(table.concat(bad, " "), "", file)
		end
	end)

	it("cover what players type: Latin in all three, Cyrillic, every Hangul syllable, the GB 2312 hanzi", function()
		for _, file in pairs(FILES) do
			local set = cmap(file)
			eq(missing(set, 32, 126), 0, file .. " ASCII")
			eq(missing(set, 0xC0, 0xFF), 0, file .. " Latin-1")
			eq(missing(set, 0x410, 0x44F), 0, file .. " Cyrillic")
			truthy(set[0x401] and set[0x451], file .. " Ё")
		end
		eq(missing(cmap(FILES.koKR), 0xAC00, 0xD7A3), 0, "Hangul syllables")
		eq(missing(cmap(FILES.koKR), 0x3131, 0x318E), 0, "compatibility Jamo")
		local han, set = 0, cmap(FILES.zhCN)
		for c = 0x4E00, 0x9FFF do
			if set[c] then han = han + 1 end
		end
		eq(han, 6763)
		for _, c in ipairs(codePoints("的一是在不了有和人这龙剑风云骑士法师牧猎战圣魔灵梦雪夜月天地")) do
			truthy(set[c], ("U+%04X"):format(c))
		end
	end)

	it("give Traditional Chinese the 5,401 hanzi of Big5 level 1 and two more, the CJK corner quotes and Latin (M34.2)", function()
		local set = cmap(FILES.zhTW)
		local han = 0
		for c = 0x4E00, 0x9FFF do
			if set[c] then han = han + 1 end
		end
		eq(han, 5403, "Big5 level 1 (5,401) and the two level-2 hanzi of tools/make_script_fonts.py TC_EXTRA")
		for _, c in ipairs(codePoints("的一是在不了有和人這龍劍風雲騎士法師牧獵戰聖魔靈夢雪夜月天地說設權限個別廣檢查選單「」『』，。：；！？（）……")) do
			truthy(set[c], ("U+%04X"):format(c))
		end
		eq(missing(set, 0x410, 0x44F), 0, "Cyrillic")
		for _, c in ipairs(codePoints(AzerothAccord.Locales.SAMPLES.hant)) do
			truthy(set[c], "the probe sample of the script (LANG-42f)")
		end
	end)

	it("give Japanese every kana, the kanji of JIS X 0208 levels 1 and 2, three jōyō kanji outside it, the CJK marks and Latin (M34.7)", function()
		local set = cmap(FILES.jaJP)
		eq(missing(set, 0x3041, 0x3096), 0, "hiragana")
		eq(missing(set, 0x30A1, 0x30FA), 0, "katakana")
		truthy(set[0x30FC] and set[0x30FB] and set[0x309D] and set[0x30FD], "the long vowel mark, the middle dot and the iteration marks")
		local han = 0
		for c = 0x4E00, 0x9FFF do
			if set[c] then han = han + 1 end
		end
		eq(han, 6358, "the 6,355 kanji of JIS X 0208 levels 1 and 2 as Unicode maps them and the jōyō kanji of tools/make_script_fonts.py JA_EXTRA")
		for _, c in ipairs(codePoints("日本語亜唖娃阿哀愛挨姶逢葵茜穐悪握渥旭葦芦鯵梓圧斡扱宛姐虻飴絢綾鮎或粟袷安庵按暗案闇鞍杏以伊位依偉囲夷委威尉惟意慰易椅為畏異移維緯胃萎衣謂違遺医井亥域育郁磯一壱溢逸稲茨芋鰯允印咽員因姻引飲淫胤蔭頰剝龍劍")) do
			truthy(set[c], ("U+%04X"):format(c))
		end
		for _, c in ipairs(codePoints("、。，．・：；？！゛゜´｀¨＾￣＿ヽヾゝゞ〃仝々〆〇ー―‐／＼～∥｜…‥‘’“”（）〔〕［］｛｝〈〉《》「」『』【】＋－±×÷＝≠＜＞≦≧∞∴♂♀°′″℃￥＄￠￡％＃＆＊＠§☆★○●◎◇◆□■△▲▽▼※〒→←↑↓〓")) do
			truthy(set[c], ("the symbols of JIS X 0208 U+%04X"):format(c))
		end
		eq(missing(set, 0xFF10, 0xFF19), 0, "full-width digits")
		eq(missing(set, 0xFF21, 0xFF3A), 0, "full-width Latin capitals")
		eq(missing(set, 0xFF41, 0xFF5A), 0, "full-width Latin small letters")
		eq(missing(set, 0x410, 0x44F), 0, "Cyrillic")
		eq(missing(set, 32, 126), 0, "ASCII")
		for _, c in ipairs(codePoints(AzerothAccord.Locales.SAMPLES.japanese)) do
			truthy(set[c], "the probe sample of the script (LANG-42f)")
		end
	end)

	it("make a script drawable on a client of another language, whatever the widths say", function()
		local A = AzerothAccord
		local Lc = A.Locales
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		for script, key in pairs({ cyrillic = "notoCyrillic", hangul = "notoHangul", han = "notoHan" }) do
			local set, source = Lc.ApplyScriptFont(fs, script, 14)
			truthy(set, script)
			eq(source, "addon", script)
			local path, size = fs:GetFont()
			eq(path, A.Assets.fonts[key].path)
			eq(floor(size), 14)
		end
		deepEq(Lc.ProbeScripts(), { latin = true, cyrillic = true, hangul = true, han = true, greek = true, vietnamese = true,
			latinext = true, hant = true, japanese = true })
	end)
end)

describe("a Russian client choosing Korean (ADR 0045)", function()
	before_boot(function(M) M.player.locale = "ruRU" end)

	it("draws Korean with the addon's file and keeps the game's file for Cyrillic", function()
		AzerothAccordDB.settings.language = "koKR"
		Mock.Reload()
		local A = AzerothAccord
		eq(A.Locales.current, "koKR")
		for id, obj in pairs(A.Theme.fontObjects) do
			eq(A.Theme.fontStatus[id], "addon", id)
			eq(obj:GetFont(), A.Assets.fonts.notoHangul.path, id)
		end
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		local _, source = A.Locales.ApplyScriptFont(fs, "cyrillic", 13)
		eq(source, "game")
		eq(#Mock.errors, 0)
	end)
end)

-- M34.1 (issue #665, SPEC-27 §5.4): what the bundled files draw for the 16 new languages. The letters are written out so that a
-- reader sees what is checked; the language steps add their own table's characters to the "every character" test above.
local LATIN_EXT_A = "ĀāĂăĄąĆćČčĎďĐđĒēĖėĘęĚěĞğĢģĪīĮįİıĶķĹĺĻļĽľŁłŃńŅņŇňŐőŒœŔŕŘřŚśŞşŠšŢţŤťŪūŮůŰűŲųŹźŻżŽž"
local ROMANIAN = "ĂăÂâÎîȘșȚț"
local UKRAINIAN = "ЇїЄєҐґІі"
local GREEK = "ΆΈΉΊΌΎΏΐΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩάέήίόύώϊϋΰαβγδεζηθικλμνξοπρςστυφχψω"
local VIETNAMESE = "ẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹƠơƯư"
local NORDIC_DUTCH = "åäöæøÅÄÖÆØéèêëïüÿÉÈÊËÏÜß"
local QUOTES = "„“”«»‘’‹›—–…"

local function absent(set, text)
	local bad = {}
	for _, c in ipairs(codePoints(text)) do
		if not set[c] then bad[#bad + 1] = ("U+%04X"):format(c) end
	end
	return table.concat(bad, " ")
end

describe("the fonts of the new scripts (M34.1)", function()
	it("Noto Sans draws Latin Extended-A, the Romanian comma letters, Ukrainian, Greek, Vietnamese and the quotation marks", function()
		local set = cmap("NotoSans-Regular.ttf")
		eq(absent(set, LATIN_EXT_A), "", "Latin Extended-A")
		eq(absent(set, ROMANIAN), "", "Romanian")
		eq(absent(set, UKRAINIAN), "", "Ukrainian ї є ґ і")
		eq(absent(set, GREEK), "", "Greek, with its tonos and dialytika")
		eq(absent(set, VIETNAMESE), "", "Vietnamese stacked diacritics")
		eq(absent(set, NORDIC_DUTCH), "", "Nordic and Dutch letters")
		eq(absent(set, QUOTES), "", "quotation marks, German „ included")
	end)

	it("the text faces draw the Nordic, Dutch and Indonesian languages, which need only Latin-1 (the quotes aside)", function()
		for _, file in ipairs({ "Outfit-Regular.ttf", "Outfit-Medium.ttf", "Outfit-SemiBold.ttf", "JetBrainsMono-Regular.ttf",
			"JetBrainsMono-Medium.ttf" }) do
			eq(absent(cmap(file), NORDIC_DUTCH), "", file)
		end
		-- Orbitron (the title face) has no ø and Ø, which Danish and Norwegian write: it draws the name "Azeroth Accord" and
		-- nothing a language translates (LANG-54), so it stays; a text translated into the Display face would be a bug
		eq(absent(cmap("Orbitron-Bold.ttf"), NORDIC_DUTCH), "U+00F8 U+00D8")
	end)

	it("the language names of the new scripts are in the file their script uses", function()
		local set = cmap("NotoSans-Regular.ttf")
		for _, code in ipairs({ "ukUA", "elGR", "viVN", "plPL", "csCZ", "roRO", "huHU", "trTR" }) do
			eq(absent(set, AzerothAccord.Locales.Name(code)), "", code)
		end
	end)

	it("the Japanese (M34.7) and Traditional Chinese (M34.2) files are bundled: the Simplified Han file lacks their letters", function()
		local A = AzerothAccord
		local jp, tc = A.Assets.fonts.notoJapanese, A.Assets.fonts.notoHant
		truthy(jp and tc, "both keys have a file")
		local han = cmap("NotoSansSC-Regular.ttf")
		truthy(absent(han, "説駅辻検査設権広戦") ~= "", "Simplified Chinese lacks Japanese forms")
		truthy(absent(han, "說設權別廣戰檢選單") ~= "", "Simplified Chinese lacks Traditional forms")
		local set = cmap((jp.path:gsub("^.*\\", "")))
		eq(absent(set, "あいうえおかきくけこアイウエオカキクケコー、。「」説駅弁辻検査設定権限個人"), "", "Japanese")
		set = cmap((tc.path:gsub("^.*\\", "")))
		eq(absent(set, "說設權限個別廣戰檢查選單"), "", "Traditional Chinese")
	end)
end)
