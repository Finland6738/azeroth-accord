-- Time played (M19.12; SPEC-23 §2.9; SPEC-10 Q188, Q199). Its done-when: the time played of two characters adds up per
-- week, and the request prints nothing in the chat. Also: the chat windows get their event back even without an answer;
-- a /played of the player; never in combat; the estimate at logout; nothing is sent; the demo; the switch.
local function A() return AzerothAccord end
local function P() return AzerothAccord.Played end
local function V() return AzerothAccord.OverTimeView end
local function add(day, n) return AzerothAccord.Social.AddDays(day, n) end
local function today() return AzerothAccord.Compat.ServerDay() end
local function saved() return AzerothAccord.Config.db.personal.played end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local DAY, HOUR = 86400, 3600

local MEMBERS = {
	{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
	{ name = "Grom", rank = 4, guid = ALT, level = 58, class = "WARRIOR" },
}

-- The game: how often it was asked, whether it answers, and what each chat window printed.
local game
local function chatWindows()
	game.frames = {}
	for i = 1, 2 do
		local frame = _G["ChatFrame" .. i]
		frame:RegisterEvent("TIME_PLAYED_MSG")
		frame:SetScript("OnEvent", function(_, event) if event == "TIME_PLAYED_MSG" then game.printed = game.printed + 1 end end)
		game.frames[i] = frame
	end
end

local function listening()
	local n = 0
	for i = 1, 2 do if _G["ChatFrame" .. i]:IsEventRegistered("TIME_PLAYED_MSG") then n = n + 1 end end
	return n
end

-- A login rebuilds the globals: the game's function is installed again.
local function install()
	game = { asked = 0, printed = 0, total = 100 * HOUR, answer = true }
	RequestTimePlayed = function()
		game.asked = game.asked + 1
		game.muted = 2 - listening()
		if game.answer then C_Timer.After(1, function() Mock.Fire("TIME_PLAYED_MSG", game.total, 60) end) end
	end
end

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		M.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
		install()
	end
end

-- Logs in as a character with `total` seconds played, and waits for the request and its answer.
local function login(away, guid, name, class, classId, total)
	Mock.Relog(away, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = guid, name, 58
		Mock.player.classFile, Mock.player.classId = class, classId
	end)
	install()
	game.total = total
	chatWindows()
	Mock.Advance(30)
end
local function asAria(away, total) login(away, ME, "Aria", "PALADIN", 2, total) end
local function asGrom(away, total) login(away, ALT, "Grom", "WARRIOR", 1, total) end

local function first()
	chatWindows()
	Mock.Advance(30)
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.12", function()
	before_boot(setup())

	it("adds up two characters per week", function()
		first()
		eq(saved()[ME].t, 100 * HOUR)
		asGrom(60, 40 * HOUR)
		asAria(8 * DAY, 105 * HOUR)
		asGrom(60, 43 * HOUR)
		truthy(V():Open())
		truthy(V():SetMode("played"))
		Mock.Advance(1)
		local c = V().chart
		local last = #c.x
		truthy(last >= 2)
		-- the estimate of each logout is a few seconds of play
		near(c.total[last], 8 * HOUR, 120)
		near(c.total[1], 0, 120)
		eq(#c.lines, 2)
		eq(#V().rows, 2)
		near(P().Total(V().rows), 148 * HOUR, 120)
		for _, id in ipairs({ "total", ME, ALT }) do notNil(V().frame.chart.drawn[id], id) end
		truthy(V().frame.playedTable:IsShown()); falsy(V().frame.table:IsShown()); falsy(V().frame.periods:IsShown())
		contains(V().frame.account:GetText(), "6 d 4 h")
		local column = V().frame.chart.columns[last]
		column:GetScript("OnEnter")(column)
		column:GetScript("OnLeave")(column)
		contains(V().PlayedTip(c, last)[2].text, "Total: ")
		truthy(V():SetMode("gold"))
		truthy(V().frame.table:IsShown()); falsy(V().frame.playedTable:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("prints nothing in the chat and gives the windows their event back", function()
		first()
		eq(game.asked, 1)
		eq(game.muted, 2, "both windows muted while asking")
		eq(game.printed, 0)
		eq(listening(), 2)
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		Mock.Advance(60)
		eq(game.asked, 1, "once per login")
		-- a /played of the player prints, and is read
		Mock.Fire("TIME_PLAYED_MSG", 101 * HOUR, 60)
		eq(game.printed, 2)
		eq(saved()[ME].t, 101 * HOUR)
		eq(#Mock.errors, 0)
	end)

	it("gives the event back after 10 seconds without an answer", function()
		game.answer = false
		chatWindows()
		Mock.Advance(P().LOGIN_DELAY + 1)
		eq(game.asked, 1)
		eq(listening(), 0)
		Mock.Advance(P().MUTE_LIMIT)
		eq(listening(), 2)
		eq(saved() and saved()[ME], nil)
		eq(#Mock.errors, 0)
	end)

	it("gives the event back at once when the game cannot be asked", function()
		RequestTimePlayed = nil
		first()
		eq(listening(), 2)
		eq(#Mock.errors, 0)
	end)

	it("never asks in combat", function()
		chatWindows()
		Mock.world.inCombat = true
		Mock.Advance(60)
		eq(game.asked, 0)
		eq(listening(), 2)
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(5)
		eq(game.asked, 1)
		eq(listening(), 2)
		eq(game.printed, 0)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the history", function()
	before_boot(setup())

	it("estimates the total at logout and the next login corrects it", function()
		first()
		Mock.Advance(HOUR)
		Mock.Fire("PLAYER_LOGOUT")
		local e = saved()[ME]
		truthy(e.est)
		near(e.t, 101 * HOUR, 60)
		asAria(DAY, 100 * HOUR + 1800)
		e = saved()[ME]
		isNil(e.est)
		eq(e.t, 100 * HOUR + 1800)
		for _, v in pairs(e.d) do truthy(v <= e.t, "a total never goes down") end
		eq(#Mock.errors, 0)
	end)

	it("counts the weeks from the last total before them, and a week without a login is 0", function()
		local day = 20261201   -- a Tuesday
		local row = { guid = "a", t = 900, base = 100, days = { [20261110] = 300, [day] = 900 } }
		isNil(P().WeekValue(row, 20261103))
		eq(P().WeekValue(row, 20261110), 200, "the first week from the baseline")
		eq(P().WeekValue(row, 20261117), 0)
		eq(P().WeekValue(row, day), 600)
		local c = P().Chart({ row }, day)
		deepEq(c.start, { 20261109, 20261116, 20261123, 20261130 })
		deepEq(c.total, { 200, 0, 0, 600 })
	end)

	it("keeps 366 days, and goes with a deleted character", function()
		first()
		local day = today()
		saved()[ALT] = { t = 500, at = 1, b = 10, d = { [add(day, -500)] = 100, [add(day, -400)] = 200, [day] = 500 } }
		P():Tidy()
		local e = saved()[ALT]
		eq(e.b, 200); eq(e.d[add(day, -365)], 200); isNil(e.d[add(day, -400)])
		AzerothAccord.Characters:RecordSelf()
		asGrom(60, 600)
		asAria(60, 100 * HOUR + 600)
		truthy(AzerothAccord.Characters:Delete(ALT))
		isNil(saved()[ALT])
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("only on this computer", function()
	before_boot(setup())

	it("sends nothing and keeps it in the Personal file only (traffic)", function()
		chatWindows()
		Mock.Advance(700)
		Mock.chat.ClearSent()
		Mock.Fire("TIME_PLAYED_MSG", 123456789, 60)
		truthy(V():Open())
		V():SetMode("played")
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("12345", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("12345", 1, true))
		local text = table.concat(P():DebugLines(), "\n")
		contains(text, "Time played: 1 character(s)")
		falsy(text:find("Aria", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("in the demo", function()
	before_boot(setup())

	it("shows invented histories and writes nothing", function()
		first()
		truthy(A().Demo:Enter())
		truthy(V():Open())
		V():SetMode("played")
		Mock.Advance(1)
		eq(#V().rows, 4)
		truthy(V().frame.chart.drawn.total.segments >= 1)
		falsy(P():Record(ME, 1))
		truthy(A().Demo:Exit())
		eq(saved()[ME].t, 100 * HOUR)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off", function()
	before_boot(setup({ personal = false }))

	it("asks, reads and shows nothing", function()
		first()
		Mock.Fire("TIME_PLAYED_MSG", 5, 5)
		eq(game.asked, 0)
		isNil(A().Config.db.personal.played)
		deepEq(P():Rows(), {})
		eq(#Mock.errors, 0)
	end)
end)
