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

local FILES = { ruRU = "NotoSans-Regular.ttf", koKR = "NotoSansKR-Regular.ttf", zhCN = "NotoSansSC-Regular.ttf" }

describe("the fonts of the non-Latin scripts (ADR 0045)", function()
	it("are the files UI/Assets.lua names for each script", function()
		local A = AzerothAccord.Assets
		for _, lang in ipairs(AzerothAccord.Locales.LANGS) do
			if lang.script ~= "latin" then
				local face = A.fonts[A.scriptFonts[lang.script]]
				truthy(face.path:find(FILES[lang.code], 1, true), lang.code)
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
		deepEq(Lc.ProbeScripts(), { latin = true, cyrillic = true, hangul = true, han = true })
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
