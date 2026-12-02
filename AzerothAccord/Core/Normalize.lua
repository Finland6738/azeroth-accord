-- Normalize: UTF-8 helpers (the lengths of the public profile's texts, SPEC-25 §3.3) and name keys for ordering and
-- search (the Discovered guilds list, SPEC-25 §9.3). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Core/Normalize.lua, its SPEC-03 §7), same owner, GPL-3.0 (ADR 0018). Its FNV-1a hash
-- is not ported: Accord has Core/Hash.lua.
local ADDON_NAME, ns = ...
ns = ns or {}
local N = {}
ns.Normalize, ns.modules = N, ns.modules or {}
ns.modules.Normalize = N

local type, floor = type, math.floor
local byte, char, sub, lower, find, concat = string.byte, string.char, string.sub, string.lower, string.find, table.concat
N.MIN_QUERY = 3

---------------------------------------------------------------------------------------------------------------------
-- UTF-8
---------------------------------------------------------------------------------------------------------------------

-- Number of characters (every byte that is not a continuation byte starts one).
function N.Utf8Len(s)
	if type(s) ~= "string" then return 0 end
	local n = 0
	for i = 1, #s do
		local b = byte(s, i)
		if b < 0x80 or b >= 0xC0 then n = n + 1 end
	end
	return n
end

-- Byte offset where each character starts; the last entry is #s + 1.
local function starts(s)
	local list = {}
	for i = 1, #s do
		local b = byte(s, i)
		if b < 0x80 or b >= 0xC0 then list[#list + 1] = i end
	end
	list[#list + 1] = #s + 1
	return list
end

-- Characters i..j (1-based, inclusive, negative counts from the end, like string.sub).
function N.Utf8Sub(s, i, j)
	if type(s) ~= "string" then return "" end
	local list = starts(s)
	local len = #list - 1
	i, j = i or 1, j or -1
	if i < 0 then i = len + i + 1 end
	if j < 0 then j = len + j + 1 end
	if i < 1 then i = 1 end
	if j > len then j = len end
	if i > j then return "" end
	return sub(s, list[i], list[j + 1] - 1)
end

---------------------------------------------------------------------------------------------------------------------
-- Case (review L10N-03, L10N-04)
---------------------------------------------------------------------------------------------------------------------
-- string.lower and string.upper change only A-Z: "É", "Ж" stay as they are. Fold and Upper also change the letters of
-- Latin-1, Latin Extended-A and Cyrillic, the alphabets of the nine interface languages that have case. Accents are kept
-- ("É" folds to "é", not "e"). Hangul and Han have no case.
local function utf8char(cp)
	if cp < 0x80 then return char(cp) end
	return char(0xC0 + floor(cp / 64), 0x80 + cp % 64)   -- every letter of the table is under U+0800
end
local LOWER_OF, UPPER_OF = {}, {}
local function pair(up, low)
	local u, l = utf8char(up), utf8char(low)
	LOWER_OF[u], UPPER_OF[l] = l, u
end
for cp = 0x41, 0x5A do pair(cp, cp + 0x20) end
for cp = 0xC0, 0xDE do if cp ~= 0xD7 then pair(cp, cp + 0x20) end end   -- À..Þ (not ×)
pair(0x178, 0xFF)                                                         -- Ÿ ÿ
for cp = 0x100, 0x136, 2 do if cp ~= 0x130 then pair(cp, cp + 1) end end  -- Ā..Ķ (İ ı are not a pair)
for cp = 0x139, 0x147, 2 do pair(cp, cp + 1) end                          -- Ĺ..Ň
for cp = 0x14A, 0x176, 2 do pair(cp, cp + 1) end                          -- Ŋ..Ŷ
for cp = 0x179, 0x17D, 2 do pair(cp, cp + 1) end                          -- Ź..Ž
for cp = 0x410, 0x42F do pair(cp, cp + 0x20) end                          -- А..Я
for cp = 0x400, 0x40F do pair(cp, cp + 0x50) end                          -- Ѐ..Џ (Ё)
local ONE_CHAR = "[%z\1-\127\192-\247][\128-\191]*"

-- `s` in lower case, for a search or a comparison without case: Fold(name):find(Fold(query), 1, true).
function N.Fold(s)
	if type(s) ~= "string" then s = tostring(s == nil and "" or s) end
	if not find(s, "[\128-\255]") then return lower(s) end
	return (s:gsub(ONE_CHAR, LOWER_OF))
end

-- `s` in upper case (the column headers, the eyebrows): "Attività" -> "ATTIVITÀ", "Имя" -> "ИМЯ".
function N.Upper(s)
	if type(s) ~= "string" then s = tostring(s == nil and "" or s) end
	if not find(s, "[\128-\255]") then return string.upper(s) end
	return (s:gsub(ONE_CHAR, UPPER_OF))
end

-- Decodes the code point at byte i: codepoint, next index. An invalid byte comes back as a negative number, which maps to no letter.
local function decode(s, i)
	local b = byte(s, i)
	if b < 0x80 then return b, i + 1 end
	local n = b >= 0xF0 and 3 or b >= 0xE0 and 2 or b >= 0xC0 and 1 or 0
	if n == 0 or i + n > #s then return -b, i + 1 end
	local cp = b - (n == 3 and 0xF0 or n == 2 and 0xE0 or 0xC0)
	for k = 1, n do
		local c = byte(s, i + k)
		if c < 0x80 or c >= 0xC0 then return -b, i + 1 end
		cp = cp * 64 + (c - 0x80)
	end
	return cp, i + n + 1
end

-- The UTF-8 bytes of a code point.
local function encode(cp)
	if cp < 0x80 then return char(cp) end
	if cp < 0x800 then return char(0xC0 + floor(cp / 64), 0x80 + cp % 64) end
	if cp < 0x10000 then return char(0xE0 + floor(cp / 4096), 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64) end
	return char(0xF0 + floor(cp / 262144), 0x80 + floor(cp / 4096) % 64, 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64)
end

-- The lower-case code point of an upper-case letter of Latin-1, Latin Extended-A, Greek or Cyrillic; nil for any other.
local function lowerOf(cp)
	if cp >= 0x41 and cp <= 0x5A then return cp + 32 end
	if cp < 0xC0 then return nil end
	if cp <= 0xDE then return cp ~= 0xD7 and cp + 32 or nil end
	if cp >= 0x100 and cp <= 0x17F then
		if cp == 0x130 then return 0x69 end                                   -- İ
		if cp == 0x178 then return 0xFF end                                   -- Ÿ
		if (cp >= 0x139 and cp <= 0x148) or (cp >= 0x179 and cp <= 0x17E) then return cp % 2 == 1 and cp + 1 or nil end
		if cp == 0x138 or cp == 0x149 or cp == 0x17F then return nil end
		return cp % 2 == 0 and cp + 1 or nil
	end
	if cp >= 0x391 and cp <= 0x3AB then return cp ~= 0x3A2 and cp + 32 or nil end   -- Greek
	if cp >= 0x400 and cp <= 0x40F then return cp + 80 end                       -- Cyrillic Ѐ..Џ
	if cp >= 0x410 and cp <= 0x42F then return cp + 32 end                       -- Cyrillic А..Я
	return nil
end

-- string.lower for UTF-8 text (ECO-03): string.lower of Lua 5.1 works byte by byte and leaves É, Ü and every Cyrillic or
-- Greek capital as it is. Letters outside Latin, Greek and Cyrillic, invalid bytes and the rest stay as they are.
function N.Lower(s)
	if type(s) ~= "string" then return "" end
	if not find(s, "[\128-\255]") then return lower(s) end
	local out, n, i, len = {}, 0, 1, #s
	while i <= len do
		local cp, nextI = decode(s, i)
		local low = cp >= 0 and lowerOf(cp) or nil
		n = n + 1
		out[n] = low and encode(low) or sub(s, i, nextI - 1)
		i = nextI
	end
	return concat(out)
end

---------------------------------------------------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------------------------------------------------

-- Latin letters with marks (Latin-1, Latin Extended-A/B and common Vietnamese forms) folded to a-z.
local FOLD = {}
local function add(base, letters)
	local i = 1
	while i <= #letters do
		local cp, nextI = decode(letters, i)
		FOLD[cp] = base
		i = nextI
	end
end
add("a", "àáâãäåāăąǎǟǡǻȁȃȧạảấầẩẫậắằẳẵặÀÁÂÃÄÅĀĂĄǍǞǠǺȀȂȦẠẢẤẦẨẪẬẮẰẲẴẶ")
add("ae", "æǣǽÆǢǼ")
add("b", "ƀɓḃḅḇƁḂḄḆ")
add("c", "çćĉċčƈḉÇĆĈĊČƇḈ")
add("d", "ďđðḋḍḏḑḓĎĐÐḊḌḎḐḒ")
add("e", "èéêëēĕėęěȅȇȩẹẻẽếềểễệḕḗḙḛḝÈÉÊËĒĔĖĘĚȄȆȨẸẺẼẾỀỂỄỆḔḖḘḚḜ")
add("f", "ƒḟḞ")
add("g", "ĝğġģǥǧǵḡĜĞĠĢǤǦǴḠ")
add("h", "ĥħȟḣḥḧḩḫĤĦȞḢḤḦḨḪ")
add("i", "ìíîïĩīĭįıǐȉȋḭḯỉịÌÍÎÏĨĪĬĮİǏȈȊḬḮỈỊ")
add("j", "ĵǰĴ")
add("k", "ķƙǩḱḳḵĶƘǨḰḲḴ")
add("l", "ĺļľŀłḷḹḻḽĹĻĽĿŁḶḸḺḼ")
add("m", "ḿṁṃḾṀṂ")
add("n", "ñńņňŉǹṅṇṉṋÑŃŅŇǸṄṆṈṊ")
add("o", "òóôõöøōŏőơǒǫǭǿȍȏȫȭȯȱọỏốồổỗộớờởỡợṍṏṑṓÒÓÔÕÖØŌŎŐƠǑǪǬǾȌȎȪȬȮȰỌỎỐỒỔỖỘỚỜỞỠỢṌṎṐṒ")
add("oe", "œŒ")
add("p", "ƥṕṗṔṖ")
add("r", "ŕŗřȑȓṙṛṝṟŔŖŘȐȒṘṚṜṞ")
add("s", "śŝşšșṡṣṥṧṩŚŜŞŠȘṠṢṤṦṨ")
add("ss", "ß")
add("t", "ţťŧțṫṭṯṱŢŤŦȚṪṬṮṰ")
add("u", "ùúûüũūŭůűųưǔǖǘǚǜȕȗụủứừửữựṳṵṷṹṻÙÚÛÜŨŪŬŮŰŲƯǓǕǗǙǛȔȖỤỦỨỪỬỮỰṲṴṶṸṺ")
add("v", "ṽṿṼṾ")
add("w", "ŵẁẃẅẇẉẘŴẀẂẄẆẈ")
add("x", "ẋẍẊẌ")
add("y", "ýÿŷȳẏỳỵỷỹẙÝŶŸȲẎỲỴỶỸ")
add("z", "źżžƶẑẓẕŹŻŽƵẐẒẔ")

-- Folds the accents, lowercases and drops everything that is not a-z.
function N.SortKey(name)
	if type(name) ~= "string" or name == "" then return "" end
	local out, n, i, len = {}, 0, 1, #name
	while i <= len do
		local cp, nextI = decode(name, i)
		local piece
		if cp < 0 then
			piece = nil
		elseif cp < 0x80 then
			piece = lower(char(cp))
			if not find(piece, "^[a-z]$") then piece = nil end
		else
			piece = FOLD[cp]
		end
		if piece then n = n + 1 out[n] = piece end
		i = nextI
	end
	return concat(out)
end
N.SearchKey = N.SortKey   -- the query is normalized the same way

-- Substring search on the normalized name; the query needs at least 3 letters after normalization.
function N.Matches(name, query)
	local q = N.SearchKey(query)
	if #q < N.MIN_QUERY then return false end
	return find(N.SortKey(name), q, 1, true) ~= nil
end

-- Comparator for table.sort: true when `a` comes before `b`. Ascending sortKey, ties by the original name,
-- names whose key is empty (symbols or digits only) last (ordered by the original name).
function N.Compare(a, b)
	local ka, kb = N.SortKey(a), N.SortKey(b)
	local ea, eb = ka == "", kb == ""
	if ea ~= eb then return eb end
	if ka ~= kb then return ka < kb end
	return (a or "") < (b or "")
end

---------------------------------------------------------------------------------------------------------------------
-- The order of the game (SPEC-27 LANG-70, M23.6)
---------------------------------------------------------------------------------------------------------------------

-- Compares two texts as the game orders them: <0, 0 or >0. The game's strcmputf8i (a global of the API dump) knows the
-- order of the client's language, so É, Ж, Hangul and Han sort as in the game's own lists [verify on Forever: the order
-- it gives on each client]; a client without it compares the lower-case bytes, as every list of Accord did before.
function N.Collate(a, b)
	a, b = tostring(a or ""), tostring(b or "")
	local cmp = _G.strcmputf8i
	if type(cmp) == "function" then
		local ok, r = pcall(cmp, a, b)
		if ok and type(r) == "number" then return r end
	end
	local la, lb = lower(a), lower(b)
	if la == lb then return 0 end
	return la < lb and -1 or 1
end

-- Comparator for table.sort in the game's order, ties broken by the bytes so the order is total and repeatable.
function N.Less(a, b)
	local r = N.Collate(a, b)
	if r ~= 0 then return r < 0 end
	return tostring(a or "") < tostring(b or "")
end

---------------------------------------------------------------------------------------------------------------------
-- Whole pieces of a text: characters and the game's codes (SPEC-27 LANG-62, LANG-63, M23.6)
---------------------------------------------------------------------------------------------------------------------

-- The piece of `s` that starts at byte i: a code of the game (|cAARRGGBB, |r, |n, |T...|t, |A...|a, a link |H...|h...|h,
-- or a shown pipe ||) or one whole UTF-8 character. Returns its length in bytes and its kind: "color", "reset", "newline",
-- "glyph" (an icon or a link: drawn, never cut), "char".
local function pieceAt(s, i)
	local b = byte(s, i)
	if b == 124 then   -- "|"
		local c = sub(s, i + 1, i + 1)
		if c == "c" and find(s, "^%x%x%x%x%x%x%x%x", i + 2) then return 10, "color" end
		if c == "r" then return 2, "reset" end
		if c == "n" then return 2, "newline" end
		if c == "|" then return 2, "char" end
		if c == "T" or c == "A" then
			local e = find(s, "|" .. lower(c), i + 2, true)
			if e then return e + 2 - i, "glyph" end
		elseif c == "H" then
			local e = find(s, "|h", i + 2, true)
			local e2 = e and find(s, "|h", e + 2, true)
			if e2 then return e2 + 2 - i, "glyph" end
		end
		return 1, "char"
	end
	local n = b >= 0xF0 and 4 or b >= 0xE0 and 3 or b >= 0xC0 and 2 or 1
	if i + n - 1 > #s then n = #s - i + 1 end
	return n, "char"
end

-- The pieces of `s` in order: { text, kind, cp } (cp: the code point of a character).
function N.Pieces(s)
	local out, i = {}, 1
	s = tostring(s or "")
	while i <= #s do
		local n, kind = pieceAt(s, i)
		local text = sub(s, i, i + n - 1)
		out[#out + 1] = { text = text, kind = kind, cp = kind == "char" and decode(text, 1) or nil }
		i = i + n
	end
	return out
end

-- Han, kana and the full-width punctuation: text with no spaces between its words, broken between any two characters.
-- Hangul is wide too, but Korean puts spaces between words and is broken at them, like English (LANG-62).
local function isHan(cp)
	return cp ~= nil and ((cp >= 0x2E80 and cp <= 0x303F) or (cp >= 0x3040 and cp <= 0x30FF) or (cp >= 0x3400 and cp <= 0x4DBF)
		or (cp >= 0x4E00 and cp <= 0x9FFF) or (cp >= 0xF900 and cp <= 0xFAFF) or (cp >= 0xFF00 and cp <= 0xFF60))
end
local function isHangul(cp)
	return cp ~= nil and ((cp >= 0x1100 and cp <= 0x11FF) or (cp >= 0x3130 and cp <= 0x318F) or (cp >= 0xAC00 and cp <= 0xD7A3))
end
N.IsHan = isHan

-- The width of a character in columns: Han, kana, Hangul and the full-width forms take two, the rest one.
function N.Columns(cp)
	if cp == nil then return 0 end
	return (isHan(cp) or isHangul(cp) or (cp >= 0xFFE0 and cp <= 0xFFE6)) and 2 or 1
end

-- Punctuation that never starts a line (closing marks) or never ends one (opening marks): the basic rule of Chinese and
-- Japanese type, which a break between two Han characters must respect.
local NO_START, NO_END = {}, {}
for _, cp in ipairs({ 0x3001, 0x3002, 0xFF0C, 0xFF0E, 0xFF1A, 0xFF1B, 0xFF01, 0xFF1F, 0xFF09, 0x300D, 0x300F, 0x3011,
	0x201D, 0x2019, 0x2026, 0x00B7, 0x30FB, 0x3009, 0x300B, 0x29 }) do NO_START[cp] = true end
for _, cp in ipairs({ 0xFF08, 0x300C, 0x300E, 0x3010, 0x201C, 0x2018, 0x3008, 0x300A, 0x28 }) do NO_END[cp] = true end

-- The longest start of `s` that is at most `maxBytes` bytes and ends on a whole piece: never inside a UTF-8 character,
-- a colour code, an icon or a link (LANG-63). With `tail` (such as "…"), a text that is cut ends with it, inside the
-- limit. A colour left open by the cut is closed with |r (two bytes more, so the cut leaves room for them).
function N.Cut(s, maxBytes, tail)
	s = tostring(s or "")
	if #s <= maxBytes then return s end
	tail = tail or ""
	local room = maxBytes - #tail
	local out, used, open, i = {}, 0, false, 1
	while i <= #s do
		local n, kind = pieceAt(s, i)
		local extra = (kind == "color" or open) and 2 or 0   -- the |r that would close the colour
		if used + n + extra > room then break end
		out[#out + 1] = sub(s, i, i + n - 1)
		used = used + n
		if kind == "color" then open = true elseif kind == "reset" then open = false end
		i = i + n
	end
	return concat(out) .. (open and "|r" or "") .. tail
end

-- Breaks `text` into lines of at most `width` columns (N.Columns, or `measure(piece)`): at the spaces when there are any,
-- between two characters where one is Han (Chinese has no spaces, LANG-62), and between any two characters when a word
-- alone is wider than the line. Never inside a UTF-8 character or a code; a colour open at the end of a line is closed
-- there and opened again on the next one. The spaces at a break are dropped. Returns a list of lines (at least one).
function N.WrapLines(text, width, measure)
	measure = measure or function(p) return p.kind == "char" and N.Columns(p.cp) or 0 end
	width = math.max(1, tonumber(width) or 1)
	local pieces = N.Pieces(text)
	local lines, line, lineW, color = {}, {}, 0, nil
	local lastBreak   -- the index in `line` after which the line may break, and the colour open there
	local function flush(upto)
		local head = {}
		for k = 1, upto do head[k] = line[k] end
		local rest = {}
		for k = upto + 1, #line do rest[#rest + 1] = line[k] end
		while #head > 0 and head[#head].kind == "char" and head[#head].text == " " do head[#head] = nil end
		while #rest > 0 and rest[1].kind == "char" and rest[1].text == " " do table.remove(rest, 1) end
		local open
		local parts = {}
		for _, p in ipairs(head) do
			parts[#parts + 1] = p.text
			if p.kind == "color" then open = p.text elseif p.kind == "reset" then open = nil end
		end
		lines[#lines + 1] = concat(parts) .. (open and "|r" or "")
		line, lineW, lastBreak = {}, 0, nil
		if open then line[1] = { text = open, kind = "color" } end
		for _, p in ipairs(rest) do
			line[#line + 1] = p
			lineW = lineW + measure(p)
			if p.kind == "color" then open = p.text elseif p.kind == "reset" then open = nil end
		end
		color = open
	end
	local prevCp
	for _, p in ipairs(pieces) do
		if p.kind == "newline" or (p.kind == "char" and p.text == "\n") then
			flush(#line)
			prevCp = nil
		else
			local w = measure(p)
			local cp = p.kind == "char" and p.cp or nil
			-- a break may come before this piece: after a space, or between two characters where one is Han and the
			-- punctuation rules allow it
			if #line > 0 and cp then
				if p.text == " " then
					lastBreak = #line
				elseif prevCp == 32 then
					lastBreak = #line
				elseif (isHan(cp) or isHan(prevCp)) and not NO_START[cp] and not NO_END[prevCp or -1] then
					lastBreak = #line
				end
			end
			if cp and p.text ~= " " and lineW + w > width and lineW > 0 then
				if lastBreak and lastBreak > 0 then
					flush(lastBreak)
				else
					flush(#line)   -- a word wider than the line: break between two characters
				end
			end
			line[#line + 1] = p
			lineW = lineW + w
			if p.kind == "color" then color = p.text elseif p.kind == "reset" then color = nil end
			if cp then prevCp = cp end
		end
	end
	flush(#line)
	return lines
end

if ns.addon then ns.addon.Normalize = N end
