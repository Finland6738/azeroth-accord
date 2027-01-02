-- The main, the alts and the professions of a guildmate in the player tooltip, and the main's name next to an alt in guild
-- chat (#497, review I-02; SPEC-05 §5). Done when: a tooltip adds at most three alts then "+N", the main of an alt and the
-- professions; alts outside the guild are never named; the chat gets the main's name AFTER the message and nothing else
-- changes (sender, player link, text, every other argument); a secret or odd value skips the line; the hook works through
-- TooltipDataProcessor and, without it, through the script; neither hook, nothing happens and nothing errors; nothing is sent.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function T() return AzerothAccord.MemberTip end

local ME = "Player-1-0000A001"
local BOB, BOB2, BOB3, BOB4, BOB5, OUT, ANN = "Player-1-00000B01", "Player-1-00000B02", "Player-1-00000B03",
	"Player-1-00000B04", "Player-1-00000B05", "Player-1-00000B99", "Player-1-00000A44"
local NAMES = { [BOB] = "Bob", [BOB2] = "Bobtwo", [BOB3] = "Bobthree", [BOB4] = "Bobfour", [BOB5] = "Bobfive", [OUT] = "Bobout", [ANN] = "Ann" }

local function guild()
	return function(M)
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", level = 60, class = "PALADIN", rank = 3, guid = ME, online = true },
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Bobtwo", level = 50, class = "WARRIOR", rank = 4, guid = BOB2, online = true },
			{ name = "Bobthree", level = 40, class = "ROGUE", rank = 4, guid = BOB3, online = false },
			{ name = "Bobfour", level = 30, class = "PRIEST", rank = 4, guid = BOB4, online = true },
			{ name = "Bobfive", level = 20, class = "HUNTER", rank = 4, guid = BOB5, online = true },
			{ name = "Ann", level = 55, class = "DRUID", rank = 3, guid = ANN, online = true },
		} }
	end
end

-- Bob's account: every listed character lists the others (mutual listing), plus one outside the guild.
local function account(list)
	for _, guid in ipairs(list) do
		local chars = {}
		for _, other in ipairs(list) do chars[#chars + 1] = { guid = other, name = NAMES[other] or "x" } end
		S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "TOK", chars = chars }
	end
	A().Accounts:MarkDirty()
	A().Roster:MarkDirty()
	A().Bus:Emit("ACCOUNTS_UPDATED")
end

local function tip(guid)
	GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	for _, fn in ipairs(Mock.unitPostCalls or {}) do fn(GameTooltip, { guid = guid }) end
	return table.concat(Mock.TipLines(), "\n")
end

local function withProcessor(M)
	M.unitPostCalls = {}
	Enum.TooltipDataType = Enum.TooltipDataType or {}
	Enum.TooltipDataType.Unit = 2
	TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn)
		if kind == 2 then M.unitPostCalls[#M.unitPostCalls + 1] = fn end
	end }
end

local function chatLine(guid, text, author, extra)
	local out = { text, author or "Bob", "Common", "", "", "", 0, 0, "", 0, 0, guid }
	for _, f in ipairs(Mock.chat.filters.CHAT_MSG_GUILD or {}) do
		local r = { f(DEFAULT_CHAT_FRAME, "CHAT_MSG_GUILD", unpack(out, 1, 12)) }
		if r[1] then return nil end
		if r[2] ~= nil then return r end
	end
	return { false, unpack(out, 1, 12) }
end

---------------------------------------------------------------------------------------------------------------------
describe("the player tooltip, through TooltipDataProcessor", function()
	before_boot(function(M) withProcessor(M) guild()(M) end)

	it("shows the main, at most three alts then +N, and the professions", function()
		account({ BOB, BOB2, BOB3, BOB4, BOB5 })
		Mock.Advance(1)
		local text = tip(BOB5)
		truthy(text:find("Main Bob", 1, true), text)
		truthy(text:find("Alts Bobtwo, Bobthree, Bobfour", 1, true), text)
		falsy(text:find("+1", 1, true) and not text:find("Alts Bobtwo, Bobthree, Bobfour", 1, true))
		-- the main sees four alts: three and +1
		local main = tip(BOB)
		truthy(main:find("Alts Bobtwo, Bobthree, Bobfour +1", 1, true), main)
		falsy(main:find("Main ", 1, true))
	end)

	it("says nothing for a character without alts, a stranger or the player", function()
		account({ BOB, BOB2 })
		eq(tip(ANN), "")
		eq(tip("Player-1-0000FFFF"), "")
		eq(tip(ME), "")
	end)

	it("never names an alt that is outside the guild", function()
		account({ BOB, BOB2, OUT })
		local text = tip(BOB)
		truthy(text:find("Bobtwo", 1, true))
		falsy(text:find("Bobout", 1, true), text)
	end)

	it("lists the professions of the member", function()
		account({ BOB, BOB2 })
		local e = A().Roster:ByGUID(BOB)
		e.professions = { { id = 171, name = "Alchemy", rank = 300 }, { id = 164, name = "Blacksmithing" } }
		T():Forget()
		truthy(tip(BOB):find("Professions Alchemy 300, Blacksmithing", 1, true))
	end)

	it("one lookup for a character shown a thousand times, and a new one when the data change", function()
		account({ BOB, BOB2 })
		local g = T().state
		tip(BOB)
		local b = g.builds
		for _ = 1, 1000 do tip(BOB) end
		eq(g.builds, b)
		account({ BOB, BOB2, BOB3 })
		tip(BOB)
		eq(g.builds, b + 1)
	end)

	it("in combat and in an instance answers only from what it holds", function()
		account({ BOB, BOB2 })
		Mock.world.inCombat = true
		eq(tip(BOB), "", "nothing built in combat")
		Mock.world.inCombat = false
		truthy(tip(BOB):find("Bobtwo", 1, true))
		Mock.world.inCombat = true
		account({ BOB, BOB2, BOB3 })
		truthy(tip(BOB):find("Bobtwo", 1, true), "the last answer still shows")
		Mock.world.inCombat = false
		Mock.world.inInstance = true
		local b = T().state.builds
		tip(BOB)
		eq(T().state.builds, b)
		Mock.world.inInstance = false
	end)

	it("skips a tooltip whose unit is not readable and survives a failing source", function()
		account({ BOB, BOB2 })
		GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
		for _, fn in ipairs(Mock.unitPostCalls) do
			fn(GameTooltip, {})                       -- no guid, no GetUnit
			fn(GameTooltip, { guid = 42 })            -- not a string
		end
		eq(#Mock.TipLines(), 0)
		local R = A().Roster
		local real = R.ByGUID
		R.ByGUID = function() error("broken") end
		T():Forget()
		eq(tip(BOB), "")
		R.ByGUID = real
		eq(#Mock.errors, 0)
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the player tooltip, through the script (no TooltipDataProcessor)", function()
	-- The client of today has neither script (W19 of the facts of the kit): this is one that has the script and not the processor.
	local scripts
	before_boot(function()
		TooltipDataProcessor, scripts = nil, {}
		local has = GameTooltip.HasScript
		GameTooltip.HasScript = function(self, name) return name == "OnTooltipSetUnit" or has(self, name) end
		GameTooltip.HookScript = function(_, name, fn) if name == "OnTooltipSetUnit" then scripts[#scripts + 1] = fn end end
	end)
	before_boot(guild())

	it("follows OnTooltipSetUnit with GetUnit and UnitGUID", function()
		account({ BOB, BOB2 })
		local realGUID = UnitGUID
		UnitGUID = function(unit) if unit == "mouseover" then return BOB end return realGUID(unit) end
		GameTooltip.GetUnit = function() return "Bob", "mouseover" end
		GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
		for _, fn in ipairs(scripts) do fn(GameTooltip) end
		truthy(table.concat(Mock.TipLines(), "\n"):find("Bobtwo", 1, true))
		UnitGUID = realGUID
	end)
end)

describe("a client with neither hook", function()
	before_boot(function(M)
		guild()(M)
		ChatFrame_AddMessageEventFilter, TooltipDataProcessor = nil, nil
	end)

	it("shows nothing and raises nothing", function()
		account({ BOB, BOB2 })
		local tip, chat = T():Hook()
		eq(#Mock.errors, 0)
		eq(chat, false)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the main's name in guild chat", function()
	before_boot(function(M) withProcessor(M) guild()(M) end)

	it("adds the name after the message and changes nothing else", function()
		account({ BOB, BOB2, BOB3 })
		T():Info(BOB2)                                  -- built when the player's own tooltip or the roster asked
		local text = "|Hplayer:Bobtwo|h[Bobtwo]|h hello |cff71d5ff|Hitem:2589|h[Linen]|h|r"
		local r = chatLine(BOB2, text, "Bobtwo")
		eq(r[1], false)
		eq(r[2], text .. " |cff9d9d9d(main: Bob)|r")
		eq(r[3], "Bobtwo")
		eq(r[5], "")
		eq(r[13], BOB2, "the GUID stays where it was")
		eq(r[4], "Common")
		eq(#Mock.chat.sent, 0)
	end)

	it("does not label the main, a character without alts, a stranger, or the player's own account", function()
		account({ BOB, BOB2 })
		T():Info(BOB) T():Info(ANN)
		eq(chatLine(BOB, "hi", "Bob")[2], "hi")
		eq(chatLine(ANN, "hi", "Ann")[2], "hi")
		eq(chatLine("Player-1-0000FFFF", "hi", "Zed")[2], "hi")
		account({ ME, BOB4 })
		T():Info(BOB4)
		eq(chatLine(BOB4, "hi", "Bobfour")[2], "hi", "own account")
	end)

	it("an author never seen is built a moment later, outside the filter", function()
		account({ BOB, BOB2 })
		local b = T().state.builds
		eq(chatLine(BOB2, "first", "Bobtwo")[2], "first")
		eq(T().state.builds, b, "the filter built nothing")
		Mock.Advance(1)
		eq(T().state.builds, b + 1)
		eq(chatLine(BOB2, "second", "Bobtwo")[2], "second |cff9d9d9d(main: Bob)|r")
	end)

	it("never drops a message and leaves odd values alone", function()
		account({ BOB, BOB2 })
		T():Info(BOB2)
		eq(chatLine(BOB2, 42, "Bobtwo")[2], 42)
		eq(chatLine(nil, "hi", "Bobtwo")[2], "hi")
		eq(chatLine(12345, "hi", "Bobtwo")[2], "hi")
		local real = T().ChatSuffix
		T().ChatSuffix = function() error("broken") end
		eq(chatLine(BOB2, "hi", "Bobtwo")[2], "hi")
		T().ChatSuffix = real
		eq(#Mock.errors, 0)
	end)

	it("a secret message is not touched", function()
		account({ BOB, BOB2 })
		T():Info(BOB2)
		local secret = {}
		issecretvalue = function(v) return v == secret end
		local ok, r = pcall(chatLine, BOB2, secret, "Bobtwo")
		issecretvalue = nil
		truthy(ok)
		eq(r[2], secret)
	end)
end)
