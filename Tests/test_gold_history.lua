-- Gold over time (M19.11; SPEC-23 §2.8; SPEC-10 Q187, Q198). Its done-when: three days of gold for two characters
-- draw one line each and the total; a day with no login keeps the last value. Also: one value per realm day, the weeks
-- from Monday and the months; the 366 days; the seed from the registry; hidden and deleted characters; ten lines and
-- "Others"; the table's changes; nothing is sent; the demo; the switch.
local function A() return AzerothAccord end
local function G() return AzerothAccord.GoldHistory end
local function R() return AzerothAccord.Characters end
local function V() return AzerothAccord.OverTimeView end
local function add(day, n) return AzerothAccord.Social.AddDays(day, n) end
local function today() return AzerothAccord.Compat.ServerDay() end
local function saved() return AzerothAccord.Config.db.personal.gold end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local DAY = 86400
local G1 = 10000   -- one gold in copper

local MEMBERS = {
	{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
	{ name = "Grom", rank = 4, guid = ALT, level = 58, class = "WARRIOR" },
}

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		M.player.money = 100 * G1
		M.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
	end
end

local function relog(away, guid, name, class, classId, copper)
	Mock.Relog(away, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = guid, name, 58
		Mock.player.classFile, Mock.player.classId = class, classId
		Mock.player.money = copper
	end)
	Mock.Advance(10)
end
local function asAria(away, copper) relog(away, ME, "Aria", "PALADIN", 2, copper) end
local function asGrom(away, copper) relog(away, ALT, "Grom", "WARRIOR", 1, copper) end

-- Day 1: Aria 100 g, Grom 40 g. Day 2: only Aria plays (150 g). Day 3: both (Aria 120 g, Grom 90 g).
local function threeDays()
	Mock.Advance(10)
	local d1 = today()
	asGrom(60, 40 * G1)
	asAria(DAY, 150 * G1)
	local d2 = today()
	asGrom(DAY, 90 * G1)
	asAria(60, 120 * G1)
	return d1, d2, today()
end

local function row(guid, days, extra)
	local r = { guid = guid, name = guid, days = days }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

local function byGUID(rows)
	local out = {}
	for _, r in ipairs(rows) do out[r.guid] = r end
	return out
end

local function tipText(lines)
	local out = {}
	for _, l in ipairs(lines) do out[#out + 1] = type(l) == "table" and l.text or l end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.11", function()
	before_boot(setup())

	it("three days of gold for two characters draw one line each and the total; a day with no login keeps the last value", function()
		local d1, d2, d3 = threeDays()
		eq(d2, add(d1, 1)); eq(d3, add(d1, 2))
		deepEq(saved()[ME], { [d1] = 100 * G1, [d2] = 150 * G1, [d3] = 120 * G1 })
		deepEq(saved()[ALT], { [d1] = 40 * G1, [d3] = 90 * G1 }, "no value on the day without a login")
		eq(G().ValueAt(G():Days(ALT), d2), 40 * G1, "the day with no login keeps the last value")
		isNil(G().ValueAt(G():Days(ALT), add(d1, -1)), "nothing before the first read")
		truthy(V():Open())
		Mock.Advance(1)
		local f = V().frame
		local drawn = f.chart.drawn
		for _, id in ipairs({ "total", ME, ALT }) do
			notNil(drawn[id], id)
			truthy(drawn[id].segments >= 1, "a line for " .. id)
		end
		local n = 0
		for _ in pairs(drawn) do n = n + 1 end
		eq(n, 3, "one line each and the total")
		local c = V().chart
		eq(c.x[#c.x], d3)
		eq(c.total[#c.x], 210 * G1); eq(c.total[1], 140 * G1)
		eq(#c.lines, 2); eq(c.lines[1].guid, ME, "the richest first"); isNil(c.others)
		local rows = byGUID(V().rows)
		eq(rows[ME].now, 120 * G1); eq(rows[ALT].now, 90 * G1)
		isNil(rows[ME].week, "nothing known 7 days ago")
		local tip = tipText(V().TipLines(c, #c.x, "week"))
		contains(tip, "Total: 210g"); contains(tip, "Aria (you): 120g"); contains(tip, "Grom: 90g")
		eq(#Mock.errors, 0)
	end)

	it("keeps the last value of the day, written whenever the gold is read", function()
		Mock.Advance(10)
		Mock.player.money = 7 * G1
		Mock.Fire("PLAYER_MONEY")
		eq(saved()[ME][today()], 7 * G1)
		Mock.player.money = 8 * G1
		Mock.Fire("PLAYER_MONEY")
		eq(saved()[ME][today()], 8 * G1)
		local n = 0
		for _ in pairs(saved()[ME]) do n = n + 1 end
		eq(n, 1)
	end)

	it("carries the value over the weeks and months with no login", function()
		local day = 20261201   -- a Tuesday
		local rows = { row("a", { [20261102] = 100, [day] = 500 }) }
		local week = G().Chart(rows, "week", day)
		deepEq(week.x, { 20261102, 20261108, 20261115, 20261122, 20261129, day })
		deepEq(week.total, { 100, 100, 100, 100, 100, 500 })
		deepEq(week.start, { 20261102, 20261102, 20261109, 20261116, 20261123, 20261130 })
		local month = G().Chart(rows, "month", day)
		deepEq(month.x, { 20261102, 20261130, day })
		deepEq(month.total, { 100, 100, 500 })
	end)

	it("cuts the weeks at Monday and the months at their end", function()
		eq(G().PeriodStart(20261130, "week"), 20261130); eq(G().PeriodStart(20261206, "week"), 20261130)
		eq(G().PeriodEnd(20261201, "week"), 20261206); eq(G().PeriodStart(20261129, "week"), 20261123)
		eq(G().PeriodStart(20261215, "month"), 20261201); eq(G().PeriodEnd(20261215, "month"), 20261231)
		eq(G().PeriodEnd(20270205, "month"), 20270228); eq(G().PeriodEnd(20280205, "month"), 20280229)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a year of history", function()
	before_boot(setup())

	it("removes the days older than 366 days at login and keeps the last value on the first day", function()
		Mock.Advance(10)
		local day = today()
		saved()[ME] = { [add(day, -400)] = 1, [add(day, -366)] = 2, [add(day, -365)] = 3, [day] = 4 }
		saved()[ALT] = { [add(day, -500)] = 5, [add(day, -380)] = 6 }
		Mock.Reload()
		Mock.Advance(10)
		deepEq(saved()[ME], { [add(day, -365)] = 3, [day] = 100 * G1 })
		deepEq(saved()[ALT], { [add(day, -365)] = 6 }, "a character away for more than a year keeps its last value")
		eq(G().KEEP_DAYS, 366)
		eq(#Mock.errors, 0)
	end)

	it("drops what is not a day or a value", function()
		Mock.Advance(10)
		local day = today()
		saved()[ME] = { [day] = 4, x = 3, [20261399] = 2, [add(day, 40)] = 9, [add(day, -1)] = "lots" }
		saved()[ALT] = "broken"
		truthy(G():Tidy())
		deepEq(saved()[ME], { [day] = 4 })
		isNil(saved()[ALT])
	end)

	it("seeds a character read before the history existed with the day of that read", function()
		Mock.Advance(10)
		asGrom(60, 40 * G1)
		local day = today()
		asAria(3 * DAY, 100 * G1)
		saved()[ALT] = nil
		truthy(G():Tidy())
		deepEq(saved()[ALT], { [day] = 40 * G1 })
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("hidden, deleted and many characters", function()
	before_boot(setup())

	it("leaves a hidden character out until Show hidden, and a deleted one loses its history", function()
		threeDays()
		truthy(V():Open())
		truthy(R():Hide(ALT, true))
		Mock.Advance(1)
		eq(#V().rows, 1)
		eq(V().chart.total[#V().chart.x], 120 * G1)
		isNil(V().frame.chart.drawn[ALT])
		V():ShowHidden(true)
		eq(#V().rows, 2)
		eq(V().chart.total[#V().chart.x], 210 * G1)
		truthy(R():Delete(ALT))
		isNil(saved()[ALT])
		eq(#V().rows, 1)
	end)

	it("draws ten characters on their own and the rest as Others, all in the total", function()
		local rows = {}
		for i = 1, 12 do rows[i] = row(("c%02d"):format(i), { [20261130] = i * 100, [20261201] = i * 100 }) end
		local c = G().Chart(rows, "week", 20261201)
		eq(#c.lines, 10); eq(c.lines[1].guid, "c12"); eq(c.lines[10].guid, "c03")
		eq(c.others.n, 2); eq(c.others.values[#c.x], 300)
		eq(c.total[#c.x], 7800)
		local data = V().ChartData(c, "week")
		eq(#data.series, 12, "the total, ten characters and Others")
		eq(data.series[1].id, "total"); eq(data.series[12].id, "others")
	end)

	it("gives the changes in 7 and 30 days", function()
		Mock.Advance(10)
		local day = today()
		saved()[ME] = { [add(day, -40)] = 10 * G1, [add(day, -10)] = 80 * G1, [day] = 100 * G1 }
		local r = byGUID(G():Rows())[ME]
		eq(r.now, 100 * G1); eq(r.week, 20 * G1); eq(r.month, 90 * G1)
		eq(V().DeltaText(r.week), "+20g"); eq(V().DeltaText(-150), "-1s 50c"); eq(V().DeltaText(0), "0")
		eq(V().DeltaText(nil), "-")
	end)

	it("writes the axis in gold", function()
		eq(V().AxisText(0), "0 g"); eq(V().AxisText(250 * G1), "250 g"); eq(V().AxisText(12000 * G1), "12k g")
		eq(V().AxisText(2000), "0.2 g"); eq(V().AxisText(1500000 * G1), "1.5M g")
		local top, step = AzerothAccord.Widgets.LineChart.Scale(2100000)
		eq(step, 1000000); eq(top, 3000000)
	end)

	it("changes between weeks and months, and shows a point's tooltip", function()
		Mock.Advance(10)
		local day = today()
		saved()[ME] = { [add(day, -70)] = 10 * G1, [day] = 100 * G1 }
		truthy(V():Open())
		Mock.Advance(1)
		local weeks = #V().chart.x
		truthy(V():SetPeriod("month"))
		truthy(#V().chart.x < weeks)
		local column = V().frame.chart.columns[1]
		column:GetScript("OnEnter")(column)
		column:GetScript("OnLeave")(column)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("only on this computer", function()
	before_boot(setup())

	it("sends nothing and keeps the history in the Personal file only (traffic)", function()
		Mock.Advance(700)
		Mock.chat.ClearSent()
		saved()[ALT] = { [add(today(), -3)] = 123456789 }
		G():Tidy()
		Mock.player.money = 55 * G1
		Mock.Fire("PLAYER_MONEY")
		truthy(V():Open())
		Mock.Advance(1)
		V():SetPeriod("month")
		V():ShowHidden(true)
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("123456789", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("123456789", 1, true))
		eq(#Mock.errors, 0)
	end)

	it("counts only in the diagnostics", function()
		Mock.Advance(10)
		local text = table.concat(G():DebugLines(), "\n")
		contains(text, "Gold history: 1 character(s), 1 day(s) kept")
		falsy(text:find("Aria", 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("in the demo", function()
	before_boot(setup())

	it("shows invented histories and writes nothing", function()
		Mock.Advance(10)
		truthy(A().Demo:Enter())
		truthy(V():Open())
		Mock.Advance(1)
		eq(#V().rows, 4)
		truthy(V().frame.chart.drawn.total.segments >= 1)
		falsy(G():Record(ME, 1))
		truthy(A().Demo:Exit())
		local n = 0
		for _ in pairs(saved()) do n = n + 1 end
		eq(n, 1, "only the real character")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off", function()
	before_boot(setup({ personal = false }))

	it("reads, writes and shows nothing", function()
		Mock.Advance(10)
		Mock.Fire("PLAYER_MONEY")
		isNil(A().Config.db.personal.gold)
		falsy(V():Open())
		deepEq(G():Rows(), {})
		eq(#Mock.errors, 0)
	end)
end)
