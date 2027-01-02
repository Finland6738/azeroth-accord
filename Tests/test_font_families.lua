-- One font object for every alphabet (issue #605, ADR 0050): every Accord font object inherits from a family made with
-- CreateFontFamily, whose Latin member is the face it has always had and whose other members are the Noto files (or the game's
-- own file on a client of that script). The offline client cannot say what the real one draws: these tests check what Accord asks
-- for, that it asks nothing when the client has no such function, and the report of /accord debug (Mock.coverage models which
-- file has which script).

local function A() return AzerothAccord end
local function Th() return AzerothAccord.Theme end
local function output() return table.concat(Mock.PlainOutput(), "\n") end

-- the families the client was asked to make, in order, and the members each was given
local families, membersOf
before_boot(function()
	families, membersOf = {}, {}
	local make = CreateFontFamily
	CreateFontFamily = function(name, members)
		local family = make(name, members)
		families[#families + 1], membersOf[family] = family, members
		return family
	end
end)
-- the member of `family` for an alphabet name
local function member(family, name)
	for _, m in ipairs(membersOf[family]) do
		if m.alphabet == name then return m end
	end
end
local function familyOf(id) return Th().fontObjects[id]:GetFontObject() end

describe("font families on an English client", function()
	it("every font object inherits a family: the Latin face it had, the Noto files for the other alphabets", function()
		local n = 0
		for id, spec in pairs(Th().fontSpecs) do
			n = n + 1
			local obj, family = Th().fontObjects[id], familyOf(id)
			truthy(family and membersOf[family], id .. " inherits a family")
			eq(#membersOf[family], 5, id)
			local size = Th().FontSize(spec[2])
			local latin = A().Assets.fonts[spec[1]].path
			eq(member(family, "roman").file, latin, id)
			eq(member(family, "russian").file, A().Assets.fonts.notoCyrillic.path, id)
			eq(member(family, "korean").file, A().Assets.fonts.notoHangul.path, id)
			eq(member(family, "simplifiedchinese").file, A().Assets.fonts.notoHan.path, id)
			eq(member(family, "traditionalchinese").file, A().Assets.fonts.notoHant.path, id)   -- M34.2: its own file
			for _, m in ipairs(membersOf[family]) do
				eq(m.height, size, id)
				eq(m.flags, "", id)
			end
			-- what the views see has not changed: the file, the status, the size
			eq(obj:GetFont(), latin, id)
			eq(Th().fontStatus[id], "addon", id)
		end
		eq(n, 16)
		eq(Th().family.form, "string")
		eq(#Mock.errors, 0)
	end)

	it("a text, an edit box and a title use the same objects as before, so no view changes", function()
		local fs = Th().NewText(UIParent, "Body", "text-1")
		eq(fs:GetFontObject(), Th().fontObjects.Body)
		eq(Th().Font("title-large"), Th().fontObjects.TitleLarge)
		truthy(familyOf("Body") ~= Th().fontObjects.Body)
	end)

	it("makes each family once: a second setup, or the same size again, reuses it", function()
		local made = #families
		Th().SetupFonts()
		Th().SetupFonts("addon")
		eq(#families, made)
		-- another size makes new families, and the old size finds its own again
		local was = Th().MIN_FONT
		Th().MIN_FONT = 20
		Th().SetupFonts()
		local bigger = #families
		truthy(bigger > made, "new sizes, new families")
		Th().MIN_FONT = was
		Th().SetupFonts()
		eq(#families, bigger)
		Th().SetupFonts()
		eq(#families, bigger)
	end)

	it("the game's fonts, when the player chose them, are the Latin member", function()
		eq(Th().SetupFonts("game"), 16)
		for id in pairs(Th().fontSpecs) do
			local family = familyOf(id)
			eq(member(family, "roman").file, _G.STANDARD_TEXT_FONT, id)
			eq(member(family, "korean").file, A().Assets.fonts.notoHangul.path, id)
		end
		Th().SetupFonts("addon")
		eq(member(familyOf("Body"), "roman").file, A().Assets.fonts.text.path)
	end)

	it("a face that does not load falls back to the game's file, which is then the Latin member", function()
		Mock.missingFonts[A().Assets.fonts.display.path] = true
		Th().SetupFonts("addon")
		eq(Th().fontStatus.Display, "game")
		eq(member(familyOf("Display"), "roman").file, _G.UNIT_NAME_FONT or "Fonts\\FRIZQT__.TTF")
		eq(member(familyOf("Body"), "roman").file, A().Assets.fonts.text.path)
		Mock.missingFonts[A().Assets.fonts.display.path] = nil
		Th().SetupFonts("addon")
	end)
end)

describe("what each alphabet is drawn with", function()
	it("a Latin sentence with a Cyrillic, Hangul or Han name in it is drawn in full", function()
		Mock.coverage = true
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		fs:SetFontObject(Th().Font("Body"))
		local function width(text) fs:SetText(text) return fs:GetStringWidth() end
		eq(width("Ab"), 12)
		eq(width("Ab \208\150\208\182"), 12 + 6 + 24)          -- Latin, a space, two Cyrillic letters (2 bytes each)
		eq(width("\237\149\156\234\184\128"), 36)              -- Hangul: two syllables of 3 bytes, no boxes
		eq(width("\228\184\173\230\150\135"), 36)              -- Han
		eq(width("Hi \208\150 \237\149\156 \228\184\173"), 18 + 12 + 6 + 18 + 6 + 18)
		-- the same text in a plain Latin file is boxes: 10 points each
		fs:SetFont(A().Assets.fonts.text.path, 13, "")
		eq(width("\208\150\208\182"), 20)
		eq(width("\237\149\156\234\184\128"), 20)
		Mock.coverage = false
	end)
end)

describe("a client without families", function()
	before_boot(function() _G.CreateFontFamily = nil end)

	it("keeps the single file of every font object, with no error", function()
		for id, spec in pairs(Th().fontSpecs) do
			eq(Th().fontObjects[id]:GetFont(), A().Assets.fonts[spec[1]].path, id)
			falsy(Th().fontObjects[id]:GetFontObject(), id)
			eq(Th().fontStatus[id], "addon", id)
		end
		falsy(next(Th().family.byId))
		eq(#Mock.errors, 0)
	end)

	it("says so in /accord debug", function()
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		contains(output(), "Alphabets: family no (- form, 0 made, 0 of 16 faces use it, the client has no CreateFontFamily)")
	end)
end)

describe("a client whose CreateFontFamily raises an error", function()
	before_boot(function()
		CreateFontFamily = function() error("CreateFontFamily: bad argument") end
	end)

	it("keeps the single files, tries once, and no Lua error is raised", function()
		eq(Th().family.disabled ~= nil, true)
		for id, spec in pairs(Th().fontSpecs) do
			eq(Th().fontObjects[id]:GetFont(), A().Assets.fonts[spec[1]].path, id)
			falsy(Th().fontObjects[id]:GetFontObject(), id)
		end
		local made = Th().family.made
		Th().SetupFonts()
		eq(Th().family.made, made, "it is not tried again")
		eq(#Mock.errors, 0)
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		contains(output(), "not used: ")
		contains(output(), "CreateFontFamily: bad argument")
	end)
end)

describe("a client whose alphabets are values of Enum.FontAlphabet", function()
	before_boot(function(M)
		_G.Enum = _G.Enum or {}
		_G.Enum.FontAlphabet = { Roman = 0, Korean = 1, SimplifiedChinese = 2, TraditionalChinese = 3, Cyrillic = 4 }
		local make = CreateFontFamily   -- a client that takes the values only
		CreateFontFamily = function(name, members)
			for _, m in ipairs(members) do if type(m.alphabet) ~= "number" then error("bad alphabet") end end
			return make(name, members)
		end
	end)

	it("makes the families with the enum values", function()
		eq(Th().family.form, "enum")
		local family = familyOf("Body")
		local seen = {}
		for _, m in ipairs(membersOf[family]) do seen[m.alphabet] = m.file end
		eq(seen[0], A().Assets.fonts.text.path)
		eq(seen[4], A().Assets.fonts.notoCyrillic.path)
		eq(seen[1], A().Assets.fonts.notoHangul.path)
		eq(seen[2], A().Assets.fonts.notoHan.path)
		eq(seen[3], A().Assets.fonts.notoHant.path)
		-- and the mixed line is drawn in full
		Mock.coverage = true
		local fs = UIParent:CreateFontString(nil, "OVERLAY")
		fs:SetFontObject(Th().Font("Body"))
		fs:SetText("Ab \208\150\208\182")
		eq(fs:GetStringWidth(), 42)
		Mock.coverage = false
		eq(#Mock.errors, 0)
	end)
end)

describe("a client that has the enum but takes the names", function()
	before_boot(function(M)
		_G.Enum = _G.Enum or {}
		_G.Enum.FontAlphabet = { Roman = 0, Korean = 1, SimplifiedChinese = 2, TraditionalChinese = 3, Cyrillic = 4 }
		local make = CreateFontFamily   -- a client that has the enum and takes the names only
		CreateFontFamily = function(name, members)
			for _, m in ipairs(members) do if type(m.alphabet) ~= "string" then error("bad alphabet") end end
			return make(name, members)
		end
	end)

	it("falls back to the names after the enum is refused", function()
		eq(Th().family.form, "string")
		truthy(member(familyOf("Body"), "roman"))
		eq(#Mock.errors, 0)
	end)
end)

describe("a family that does not measure Latin like its file", function()
	before_boot(function(M)
		local make = _G.CreateFontFamily
		_G.CreateFontFamily = function(name, members)
			local family = make(name, members)
			Mock.widthFactor[family] = 1.5
			return family
		end
	end)

	it("is dropped: the look of the Latin text is the rule", function()
		contains(Th().family.disabled, "differently")
		for id, spec in pairs(Th().fontSpecs) do
			eq(Th().fontObjects[id]:GetFont(), A().Assets.fonts[spec[1]].path, id)
			falsy(Th().fontObjects[id]:GetFontObject(), id)
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("a Russian client", function()
	before_boot(function(M) M.player.locale = "ruRU" end)

	it("uses the game's file for Cyrillic and keeps the Noto files for Hangul and Han", function()
		local family = familyOf("Body")
		eq(member(family, "roman").file, _G.STANDARD_TEXT_FONT)
		eq(member(family, "russian").file, _G.STANDARD_TEXT_FONT)
		eq(member(family, "korean").file, A().Assets.fonts.notoHangul.path)
		eq(member(family, "simplifiedchinese").file, A().Assets.fonts.notoHan.path)
		eq(Th().fontStatus.Body, "game")
	end)
end)

describe("a Korean client", function()
	before_boot(function(M) M.player.locale = "koKR" end)

	it("uses the game's file for Hangul and the Noto files for Cyrillic and Han", function()
		local family = familyOf("Body")
		eq(member(family, "korean").file, _G.STANDARD_TEXT_FONT)
		eq(member(family, "russian").file, A().Assets.fonts.notoCyrillic.path)
		eq(member(family, "simplifiedchinese").file, A().Assets.fonts.notoHan.path)
	end)
end)

describe("a Chinese client", function()
	before_boot(function(M) M.player.locale = "zhCN" end)

	it("uses the game's file for Han, simplified and traditional", function()
		local family = familyOf("Body")
		eq(member(family, "simplifiedchinese").file, _G.STANDARD_TEXT_FONT)
		eq(member(family, "traditionalchinese").file, _G.STANDARD_TEXT_FONT)
		eq(member(family, "korean").file, A().Assets.fonts.notoHangul.path)
	end)
end)

describe("a Russian interface on an English client", function()
	it("keeps the Noto file as the Latin member and adds the other alphabets", function()
		A().Locales.current = "ruRU"
		Th().SetupFonts()
		for id in pairs(Th().fontSpecs) do
			local family = familyOf(id)
			eq(member(family, "roman").file, A().Assets.fonts.notoCyrillic.path, id)
			eq(member(family, "korean").file, A().Assets.fonts.notoHangul.path, id)
			eq(Th().fontStatus[id], "addon", id)
		end
		-- a Noto file that did not load: the game's font object, no family (nothing to put the other members around)
		Mock.missingFonts[A().Assets.fonts.notoCyrillic.path] = true
		Th().SetupFonts()
		falsy(Th().family.byId.Body)
		truthy(Th().fontObjects.Body:GetFontObject() ~= nil)
		Mock.missingFonts[A().Assets.fonts.notoCyrillic.path] = nil
		A().Locales.current = "enUS"
		Th().SetupFonts()
		eq(member(familyOf("Body"), "roman").file, A().Assets.fonts.text.path)
	end)
end)

describe("the report of /accord debug", function()
	it("says what the client drew for each alphabet and for a mixed line", function()
		Mock.coverage = true
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		local text = output()
		contains(text, "Alphabets: family yes (string form, 16 made, 16 of 16 faces use it)")
		contains(text, "cyrillic member (family 48.0, file 48.0, Latin face 40.0)")
		contains(text, "hangul member (family 36.0, file 36.0, Latin face 20.0)")
		contains(text, "han member (family 36.0, file 36.0, Latin face 20.0)")
		contains(text, "mixed line per letter (whole 66.0, parts 66.0)")
		Mock.coverage = false
	end)

	it("says latin-face when the client draws every alphabet with the Latin file (the family is not used)", function()
		Mock.coverage = true
		-- a client that ignores the members: the family object is asked, but draws with its Latin file only
		for _, family in ipairs(families) do family._members = nil end
		local line = Th().AlphabetLine()
		contains(line, "cyrillic latin-face")
		contains(line, "mixed line not per letter")
		Mock.coverage = false
	end)
end)
