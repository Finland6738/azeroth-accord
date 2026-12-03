-- Dates (review U-10, #489; docs/specs/ui-style.md §9.18): the one formatter, the realm's clock against the computer's,
-- absolute against relative, the "Realm time" tooltip and a few of the views that use them. In the mock the computer's
-- clock is UTC, so a realm clock moved from the server time is a realm in another time zone.
local function A() return AzerothAccord end
local function D() return AzerothAccord.Dates end
local DAY, HOUR = 86400, 3600
local EPOCH = 1767225600   -- 2026-01-01 00:00 UTC

-- The game's calendar says the realm is `offset` seconds from the server time; nil: a client without a realm clock.
local function realm(offset)
	Mock.SetServerTime(EPOCH)
	C_DateAndTime = C_DateAndTime or {}
	C_DateAndTime.GetCurrentCalendarTime = offset and function()
		local d = date("!*t", GetServerTime() + offset)
		return { year = d.year, month = d.month, monthDay = d.day, hour = d.hour, minute = d.min }
	end or nil
end

describe("the realm's offset", function()
	it("is the difference to the quarter hour, nil without a realm clock or with an absurd one", function()
		realm(nil); isNil(D().Offset())
		realm(0); eq(D().Offset(), 0)
		realm(2 * HOUR); eq(D().Offset(), 2 * HOUR)
		realm(-5 * HOUR - 30 * 60); eq(D().Offset(), -5 * HOUR - 30 * 60)
		realm(2 * HOUR); Mock.SetServerTime(EPOCH + 59); eq(D().Offset(), 2 * HOUR, "the calendar has no seconds")
		realm(40 * HOUR); isNil(D().Offset())
	end)
end)

describe("absolute dates and times", function()
	it("are the realm's", function()
		realm(2 * HOUR)
		eq(D().Time(EPOCH), "2026-01-01 02:00")
		eq(D().Clock(EPOCH), "02:00")
		realm(-2 * HOUR)
		eq(D().Time(EPOCH), "2025-12-31 22:00")
		eq(D().Day(EPOCH), "2025-12-31")
	end)
	it("are the computer's when the client has no realm clock", function()
		realm(nil)
		eq(D().Time(EPOCH + HOUR), "2026-01-01 01:00")
		eq(D().Day(EPOCH), "2026-01-01")
	end)
	it("leave a calendar start, a stored day and a whole UTC day where they are", function()
		realm(-2 * HOUR)
		eq(D().Stamp(EPOCH + 20 * HOUR), "2026-01-01 20:00")
		eq(D().Ymd(20261231), "2026-12-31")
		eq(D().UtcDay(EPOCH), "2026-01-01")
		eq(A().Timeline.DayOf(EPOCH), 20260101, "what is stored does not move")
	end)
	it("say ? for no time", function()
		eq(D().Time(nil), "?"); eq(D().Day(nil), "?"); eq(D().Clock(nil), "?")
		eq(D().Stamp(nil), "?"); eq(D().Ymd(nil), "?"); eq(D().IsoDay(nil), "?")
	end)
	it("follow the order of the language; input fields and exports do not", function()
		realm(0)
		local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")
		rawset(L, "DATE_FORMAT", "{d}.{m}.{y}")
		eq(D().Day(EPOCH), "01.01.2026")
		eq(D().Time(EPOCH), "01.01.2026 00:00")
		eq(D().Ymd(20261203), "03.12.2026")
		eq(D().IsoDay(20261203), "2026-12-03")
		eq(D().IsoStamp(EPOCH + 20 * HOUR), "2026-01-01 20:00")
		eq(A().Orders.DayText(20261203), "03.12.2026")
		eq(A().Timeline.WhenText({ a = EPOCH, b = EPOCH }), "01.01.2026 00:00")
		eq(A().Timeline.ExportWhenText({ a = EPOCH, b = EPOCH }), "2026-01-01 00:00")
		-- what the field takes is what it is filled with
		eq(A().Orders.ParseDay(D().IsoDay(20261203)), 20261203)
		rawset(L, "DATE_FORMAT", "{y}-{m}-{d}")
	end)
end)

describe("ages", function()
	it("are one scale for every view", function()
		for _, s in ipairs({ 0, 90, 2 * HOUR, 3 * DAY, 90 * DAY, 800 * DAY }) do
			eq(A().Provenance.AgeText(s), D().Age(s))
			eq(A().ProfileEditorModel.AgeText(s), D().Age(s))
		end
		eq(D().Age(2 * HOUR), "2 h ago")
		eq(D().Age(nil), "just now")
	end)
end)

describe("the \"Realm time\" tooltip", function()
	it("names the computer's time only when it reads differently", function()
		realm(0)
		eq(D().RealmTip(EPOCH), "Realm time")
		eq(D().ColumnTip(), "Realm time")
		eq(D().Noted("00:00", EPOCH), "00:00")
		realm(2 * HOUR)
		eq(D().RealmTip(EPOCH + HOUR), "Realm time — your time: 01:00")
		eq(D().Noted("03:00", EPOCH + HOUR), "03:00 (realm time)")
		-- a calendar start is already the realm's: 20:00 there is 18:00 here
		eq(D().StampTip(EPOCH + 20 * HOUR), "Realm time — your time: 18:00")
		eq(D().StampNoted("20:00", EPOCH + 20 * HOUR), "20:00 (realm time)")
	end)
	it("gives the computer's day too when it is another one", function()
		realm(-2 * HOUR)
		eq(D().RealmTip(EPOCH), "Realm time — your time: 2026-01-01 00:00")
	end)
	it("claims nothing about a server time without a realm clock; a calendar start is still the realm's", function()
		realm(nil)
		isNil(D().RealmTip(EPOCH))
		isNil(D().ColumnTip())
		eq(D().Noted("00:00", EPOCH), "00:00")
		eq(D().StampTip(EPOCH), "Realm time")
	end)
end)

describe("the views", function()
	local function has(lines, text)
		for _, l in ipairs(lines) do
			if (type(l) == "table" and l.text or l) == text then return true end
		end
		return false
	end

	it("show a rally, a MOTD change, a poll's closing and a diary entry on the realm's clock", function()
		realm(2 * HOUR)
		eq(A().Rallies.Clock(EPOCH + HOUR), "03:00")
		local zone = "Realm time — your time: 01:00"
		local row = { at = EPOCH + HOUR, text = "hi", recorders = {} }
		eq(A().MotdView.DateText(row), "2026-01-01 03:00")
		truthy(has(A().MotdView.TipLines(row), zone))
		local poll = { q = "?", status = "closed", closes = EPOCH + HOUR, voters = 0, name = "Bob", you = "none" }
		eq(A().PollsView.ClosesText(poll), "Closed 2026-01-01 03:00")
		truthy(has(A().PollsView.TipLines(poll), zone))
		local entry = { k = "levelup", v = 60, at = EPOCH + HOUR }
		truthy(has(A().DiaryView.TipLines(entry, EPOCH + 2 * HOUR), zone))
		truthy(has(A().TimelineCard.TipOf({ a = EPOCH, b = EPOCH + HOUR, by = {} }), zone))
		local bank = A().BankRequestsView.TooltipLines({ what = "x", created = EPOCH + HOUR })
		truthy(has(bank, zone))
	end)
end)
