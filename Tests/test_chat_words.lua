-- A notice when a chosen word or the character's name appears in guild chat (#510, review I-15; SPEC-13 §11). Done when:
-- nothing happens until a word is added or the name is turned on; whole words, any case, accents and Cyrillic included; the
-- player's own messages (the character, an alt of the account) never; a pause between two notices of the same word; at most
-- 10 words of 2..24 characters; the notice carries the word and the sender, never the message, and is never saved; a secret
-- or odd value is not read; the Settings card adds and removes words; nothing is sent.
local function A() return AzerothAccord end
local function W() return AzerothAccord.ChatWords end
local function N() return AzerothAccord.Notify end

local ME, BOB, ALT = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A02"

local function setup(Mk)
	Mk.player.name, Mk.player.level = "Aria", 60
	Mk.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Aria", level = 60, class = "PALADIN", rank = 3, guid = ME, online = true },
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
	} }
end

local function say(text, author, guid)
	Mock.Fire("CHAT_MSG_GUILD", text, author or "Bob", "", "", author or "Bob", "", 0, 0, "", 0, 1, guid or BOB)
	Mock.Advance(5)
end

local function told()
	local out = {}
	for _, e in ipairs(N():Entries()) do if e.module == "words" then out[#out + 1] = e end end
	return out
end

describe("nothing until the player chooses", function()
	before_boot(setup)

	it("looks at nothing with no word and the name off", function()
		say("Aria, are you there? need an enchanter")
		eq(#told(), 0)
		eq(W().state.read, 0)
		eq(#W():Words(), 0)
		falsy(W():NameOn())
	end)

	it("a word gives a notice with the word and the sender, never the message", function()
		truthy(W():Add("Enchanter"))
		say("Anyone an ENCHANTER? I have a secret plan 12345")
		local list = told()
		eq(#list, 1)
		eq(list[1].text, "CW_NOTICE")
		eq(list[1].args[1], "Enchanter")
		eq(list[1].args[2], "Bob")
		local dump = ""
		for _, a in ipairs(list[1].args) do dump = dump .. tostring(a) end
		falsy(dump:find("secret", 1, true))
		falsy(dump:find("12345", 1, true))
		eq(#Mock.chat.sent, 0)
		eq(#Mock.errors, 0)
	end)

	it("the character's name, once turned on, and never for the player's own messages", function()
		say("hello Aria")
		eq(#told(), 0)
		W():SetName(true)
		truthy(W():NameOn())
		say("hello aria!")
		eq(#told(), 1)
		say("hello Aria again", "Aria", ME)
		eq(#told(), 1, "own message")
		-- an alt of the account
		A().Accounts.OwnGUIDs = function() return { [ALT] = true } end
		Mock.Advance(300)
		say("Aria? it is me", "Altmate", ALT)
		eq(#told(), 1, "own alt")
	end)
end)

describe("whole words, any case", function()
	it("matches whole words only", function()
		local m = W().Match
		truthy(m("need a healer now", "healer"))
		truthy(m("healer", "healer"))
		truthy(m("(healer)!", "healer"))
		falsy(m("healers wanted", "healer"))
		falsy(m("unhealer", "healer"))
		falsy(m("pre-healers", "healer"))
		truthy(m("pre-healer", "healer"))
	end)

	it("knows accented and Cyrillic letters as letters, and Han as no letters", function()
		local F = function(s) return AzerothAccord.Normalize.Fold(s) end
		truthy(W().Match(F("Serve un ENCANTATORE più forte"), F("più")))
		falsy(W().Match(F("piùttosto"), F("più")))
		truthy(W().Match(F("Нужен ХИЛ в рейд"), F("хил")))
		falsy(W().Match(F("Нужен хилер"), F("хил")))
		truthy(W().Match(F("ÉCOLE de magie"), F("école")))
		falsy(W().Match(F("lécole"), F("école")))
		truthy(W().Match(F("需要治疗来打团"), F("治疗")), "Han words have no spaces")
	end)
end)

describe("the pause, the limits and what is odd", function()
	before_boot(setup)

	it("keeps a pause between two notices of the same word, and one notice per message", function()
		W():Add("summon") W():Add("repair")
		say("summon please")
		eq(#told(), 1)
		say("summon again", "Bob")
		eq(W().state.told, 1, "inside the pause")
		Mock.Advance(W().PAUSE + 5)
		say("summon, and repair too")
		eq(W().state.told, 2, "one notice for a message with two words")
	end)

	it("refuses a bad word and keeps at most ten", function()
		eq(select(2, W():Add("")), "empty")
		eq(select(2, W():Add("a")), "short")
		eq(select(2, W():Add(("x"):rep(25))), "long")
		eq(select(2, W():Add("a[b]")), "bad")
		truthy(W():Add("one1")) eq(select(2, W():Add("ONE1")), "dup")
		for i = 2, 10 do truthy(W():Add("word" .. i)) end
		eq(select(2, W():Add("eleven")), "full")
		eq(#W():Words(), 10)
		truthy(W():Remove("WORD2"))
		falsy(W():Remove("nothere"))
		eq(#W():Words(), 9)
	end)

	it("does not read a secret or odd message and never errors", function()
		W():Add("healer")
		local secret = {}
		issecretvalue = function(v) return v == secret end
		pcall(Mock.Fire, "CHAT_MSG_GUILD", secret, "Bob", "", "", "", "", 0, 0, "", 0, 1, BOB)
		pcall(Mock.Fire, "CHAT_MSG_GUILD", "healer", secret, "", "", "", "", 0, 0, "", 0, 1, BOB)
		issecretvalue = nil
		pcall(Mock.Fire, "CHAT_MSG_GUILD", 42, "Bob")
		pcall(Mock.Fire, "CHAT_MSG_GUILD")
		eq(#told(), 0)
		eq(#Mock.errors, 0)
	end)

	it("a notice is never kept in the saved variables", function()
		W():Add("healer")
		say("healer?")
		eq(#told(), 1)
		local def = N():Module("words")
		truthy(def.session and def.session > 0)
		local dump = ""
		local function walk(t, depth)
			if depth > 6 then return end
			for k, v in pairs(t) do
				if type(v) == "table" then walk(v, depth + 1) elseif type(v) == "string" then dump = dump .. v end
			end
		end
		walk(AzerothAccordDB, 0)
		falsy(dump:find("healer?", 1, true), "the message text is nowhere in the saved variables")
	end)
end)

describe("the settings card", function()
	before_boot(setup)

	it("adds and removes words from the Settings page", function()
		Mock.Advance(10)
		truthy(A().Shell:OpenView("settings"))
		local f = A().SettingsView.frame
		notNil(f.wordsCard)
		f.wordsEdit:SetText("Healer")
		truthy(A().SettingsView:AddWord(f))
		eq(W():Words()[1], "Healer")
		eq(f.wordRows[1]:IsShown(), true)
		f.wordsEdit:SetText("healer")
		falsy(A().SettingsView:AddWord(f))
		f.wordRows[1].remove:GetScript("OnClick")(f.wordRows[1].remove)
		eq(#W():Words(), 0)
		eq(f.wordRows[1]:IsShown(), false)
		f.wordsName:Click()
		truthy(W():NameOn())
		eq(#Mock.errors, 0)
	end)
end)
