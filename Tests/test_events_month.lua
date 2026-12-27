-- The month of the guild events (M32.12a; SPEC-30 §9.2): the days of a month, weeks of Monday to Sunday in the realm's calendar; the second view of the
-- page Schedule, with the same filters but for Upcoming and Past; an event is one line in its day, in the order of the start; what does not fit is a menu;
-- a narrow page shows counts; the arrows and Today; a click opens the card; nothing is sent by looking at it; nothing with the switch off. Invented names.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function M() return AzerothAccord.ScheduleMonth end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, ANN = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000A0A"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [ME] = "me", [ANN] = "Ann" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(Mk)
		Mk.useEngine, Mk.features = true, opts.features or { season = true, raid = true, schedule = true }
		Mk.pageMenu = "side"
		if opts.narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
		Mk.guild.Set{ name = "Accord", myRank = 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
			{ name = "Ann", rank = 3, guid = ANN, level = 60, class = "WARRIOR", online = true },
		} }
	end
end

local function evening(days, extra) return (math.floor(A().Calendar.RealmNow() / DAY) + days) * DAY + 20 * HOUR + 1800 + (extra or 0) end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
local function come(kind, creator, days, title, extra)
	count = count + 1
	local s = evening(days, extra)
	local key = ("%s%d:%s:%d"):format(kind, math.floor(s / DAY), creator, count)
	local rec = { id = "E:" .. key, author = creator, n = title, c = "raid", i = 409, l = 180, m = 40, s = s }
	if creator == ME then rec.id, rec.author = nil, nil truthy(S():Put(SET, "E:" .. key, rec)) else accept(rec) end
	return key
end
local function size(w, h) local f = V().frame f:SetWidth(w) f:SetHeight(h or 600) Mock.RunScript(f, "OnSizeChanged") end
local function settle() Mock.Advance(2) end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function month(w, h)
	truthy(V():Open())
	size(w or 1100, h)
	settle()
	V():SetView("month")
	settle()
	return M().frame
end
local function cellOf(n)
	for _, c in ipairs(M().frame.cells) do if c:IsShown() and c.cellDay and c.cellDay.n == n then return c end end
end
local function shown(c)
	local out = {}
	for _, b in ipairs(c.chips) do if b:IsShown() then out[#out + 1] = b end end
	return out
end
local function today() return GE().Today() end

---------------------------------------------------------------------------------------------------------------------
describe("the days of a month (plain functions)", function()
	before_boot(setup())

	it("a day number and its date go both ways, also over the leap days", function()
		for n = 10957, 40000, 37 do
			local y, m, d = M().Civil(n)
			eq(M().Days(y, m, d), n)
		end
		eq(select(3, M().Civil(M().Days(2028, 2, 29))), 29)
		deepEq({ M().Civil(0) }, { 1970, 1, 1 })
		deepEq({ M().After(2026, 12, 1) }, { 2027, 1 }) deepEq({ M().After(2026, 1, -1) }, { 2025, 12 })
	end)

	it("the weeks begin on Monday and the grid has as many as the month needs", function()
		local g = M().Grid(2026, 12)   -- 1 December 2026 is a Tuesday
		eq(g.weeks, 5) eq(#g.cells, 35)
		eq(g.cells[1].month, 11) eq(g.cells[1].day, 30) falsy(g.cells[1].inMonth)
		eq(g.cells[2].day, 1) truthy(g.cells[2].inMonth) eq(g.cells[2].weekday, 2)
		eq(g.cells[35].month, 1) eq(g.cells[35].day, 3)
		local f = M().Grid(2027, 2)   -- Monday 1 February, 28 days: four weeks
		eq(f.weeks, 4) eq(f.cells[1].day, 1) truthy(f.cells[1].inMonth) eq(f.cells[28].day, 28)
		eq(M().Grid(2026, 8).weeks, 6)   -- 1 August 2026 is a Saturday
		eq(M().Title(2026, 12), "Dec 2026")
	end)

	it("the events of a day are in the order of their start", function()
		local g = M().Grid(2026, 12)
		local day = M().Days(2026, 12, 10)
		local rows = { { key = "b", start = day * DAY + 21 * HOUR }, { key = "a", start = day * DAY + 19 * HOUR }, { key = "c", start = (day + 40) * DAY } }
		local by = M().ByDay(rows, g)
		eq(#by[day], 2) eq(by[day][1].key, "a") eq(by[day][2].key, "b")
		eq(M().Clock(day * DAY + 20 * HOUR + 1800), "20:30")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the month on the page Schedule", function()
	before_boot(setup())

	it("the list is still the first view; Month takes the place of the table", function()
		come("o", OFF, 2, "Molten Core")
		truthy(V():Open()) size(1100) settle()
		eq(V().view, "list") truthy(V().frame.table:IsShown()) truthy(V().frame.times:IsShown())
		isNil(M().frame)
		V().frame.views.buttons.month:Click() settle()
		eq(V().view, "month")
		falsy(V().frame.table:IsShown()) falsy(V().frame.times:IsShown()) truthy(M().frame:IsShown())
		eq(M().frame.title:GetText(), M().Title(M().Shown()))
		V().frame.views.buttons.list:Click() settle()
		truthy(V().frame.table:IsShown()) falsy(M().frame:IsShown())
	end)

	it("shows the events in their days, by the start; a click on one opens its card", function()
		local o = come("o", OFF, 2, "Molten Core")
		local r = come("m", ME, 2, "Onyxia run", 1800)
		month()
		local c = cellOf(today() + 2)
		truthy(c, "the day is in the grid or in its neighbours")
		local chips = shown(c)
		eq(#chips, 2)
		eq(chips[1].text:GetText(), "20:30 Molten Core") eq(chips[2].text:GetText(), "21:00 Onyxia run")
		eq(chips[1].row.key, o) eq(chips[2].row.key, r)
		chips[1]:Click() settle()
		eq(V().key, o) truthy(A().ScheduleCard.frame:IsShown())
		V():ShowList() settle()
		eq(V().view, "month", "back to the month it came from")
	end)

	it("the filters count, the time filter does not: a month has what is over too", function()
		come("o", OFF, 2, "Molten Core")
		come("m", ME, 2, "Onyxia run", 1800)
		local past = come("o", OFF, -1, "Last night")
		month()
		V():SetTime("next") eq(V().time, "next")
		local c = cellOf(today() - 1)
		truthy(c) eq(#shown(c), 1, "yesterday's event is in the month with Upcoming chosen")
		V():SetKind("o")
		eq(#shown(cellOf(today() + 2)), 1) eq(shown(cellOf(today() + 2))[1].row.official, true)
		V():SetKind("all")
		V():SetSearch("onyx")
		eq(#shown(cellOf(today() + 2)), 1) eq(#shown(cellOf(today() - 1)), 0)
		V():SetSearch("")
		truthy(GE():Event(past))
	end)

	it("the arrows go from month to month and Today comes back; the foot counts the month", function()
		come("o", OFF, 2, "Molten Core")
		local f = month()
		local y, m = M().Shown()
		local title = f.title:GetText()
		f.next:Click() settle()
		deepEq({ M().Shown() }, { M().After(y, m, 1) })
		falsy(f.title:GetText() == title)
		contains(V().frame.foot:GetText(), "Nothing is planned") 
		f.prev:Click() f.prev:Click() settle()
		deepEq({ M().Shown() }, { M().After(y, m, -1) })
		f.today:Click() settle()
		deepEq({ M().Shown() }, { y, m }) eq(f.title:GetText(), title)
		isNil(M().year)
		contains(V().frame.foot:GetText(), "Events this month:")
	end)

	it("a day with many events keeps every one of them, in a menu, and a click on it opens one", function()
		local keys = {}
		for i = 1, 4 do keys[i] = come("o", OFF, 3, "Night " .. i, i * 600) end
		month(1100, 420)
		local c = cellOf(today() + 3)
		truthy(c) eq(#c.list, 4)
		local last = shown(c)[#shown(c)]
		truthy(last)
		last:Click()
		local items = A().Widgets.Menu.frame.items
		eq(#items, 4) contains(items[1].text, "Night 1")
		items[2].onClick()
		eq(V().key, keys[2])
	end)

	it("nothing is sent by looking, by turning the months or by clicking a day", function()
		come("o", OFF, 2, "Molten Core")
		come("m", ME, 2, "Onyxia run", 1800)
		local sent, put = 0, S().Put
		S().Put = function(...) sent = sent + 1 return put(...) end
		local f = month()
		f.next:Click() f.prev:Click() f.today:Click()
		cellOf(today() + 2):Click()
		S().Put = put
		eq(sent, 0) eq(#Mock.errors, 0)
	end)

	it("the answer of the player is the mark of the line; what is over is dim", function()
		local key = come("o", OFF, 2, "Molten Core")
		truthy(S():Put(SET, "S:" .. ME .. ":" .. key, { a = "l", s = 1, r = "r", p = GetServerTime() - 100, t = GE():Event(key).s }))
		local f = month()
		V():Changed() settle() V():Draw()
		local chip = shown(cellOf(today() + 2))[1]
		truthy(chip.row.answer, "the player answered")
		come("o", OFF, -1, "Last night")
		V():Changed() settle() V():Draw()
		local old = shown(cellOf(today() - 1))[1]
		truthy(old.row.over)
		local _, token = M().Look(old.row)
		eq(token, "text-3")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the narrow panel of the guild window", function()
	before_boot(setup{ narrow = true })

	it("a day shows how many events it has, and a click opens it", function()
		local o = come("o", OFF, 2, "Molten Core")
		truthy(V():Open()) size(400, 520) settle()
		V():SetView("month") settle()
		local c = cellOf(today() + 2)
		truthy(c) eq(#shown(c), 0, "no room for names") truthy(c.count:IsShown()) eq(c.count:GetText(), "1")
		c:Click() settle()
		eq(V().key, o)
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no month, no frame", function()
		falsy(V():Open())
		isNil(M().frame)
		V():SetView("month")
		isNil(M().frame)
	end)
end)
