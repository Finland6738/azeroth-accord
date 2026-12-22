-- Templates and repeats of the guild events (M32.10; SPEC-30 §3.4, §6.1, §9.5, §13; EVT-21, EVT-22): the evenings worked out from one record, with
-- the same names on every client, also over a change of summer time and while no officer is online; one evening changed or cancelled; changing the
-- repeat; its end, the reminder two weeks before and going on; templates; the page Templates and repeats and the form. With the switch off none of it
-- is there. The asserts are rules (same names, same starts, one evening a week), never numbers of a random draw: math.random differs between systems.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		M.guild.Set{ name = "Accord", myRank = opts.rank or 1, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function today() return math.floor(A().Calendar.RealmNow() / DAY) end
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
-- A repeat that begins in `first` days, at 20:30, every week, shown 14 days ahead, for `weeks` weeks.
local function form(first, weeks, more)
	local b = today() + (first or 1)
	return with({ n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, h = 20 * 60 + 30, e = 1, a = 14, b = b, u = b + 7 * (weeks or 8) }, more)
end
local function save(f, id)
	local rec, why = GE():SaveRepeat(id, f)
	truthy(rec, why)
	return rec
end
local function evenings()
	local out = {}
	for _, x in ipairs(GE():Events()) do if x.rep then out[#out + 1] = x end end
	return out
end
local function keys(list)
	local out = {}
	for i, x in ipairs(list) do out[i] = x.key end
	return table.concat(out, " ")
end
local function jump(days) Mock.SetServerTime(GetServerTime() + days * DAY) Mock.Advance(1) end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no repeat, no template, no page", function()
		eq(select(2, GE():SaveRepeat(nil, { n = "x" })), "off") eq(select(2, GE():SaveTemplate(nil, { n = "x" })), "off")
		eq(#GE():Repeats(), 0) eq(#GE():Templates(), 0) eq(#GE():Ending(), 0)
		isNil(GE():Event("o20460:" .. OFF .. ":r1"))
		falsy(A().RepeatsView.Visible())
		falsy(A().Shell:OpenView("repeats"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the evenings of a repeat (EVT-21)", function()
	before_boot(setup{})

	it("one record, and the evenings worked out from it: one a week, on its weekday, at its minute, shown so many days ahead", function()
		local rec = save(form(1, 8))
		local x = GE().Key(rec.id)
		eq(x.creator, ME)
		local list = evenings()
		eq(#list, 2, "the first day and a week later are within 14 days")
		local b = rec.b
		for i, ev in ipairs(list) do
			eq(ev.day, b + 7 * (i - 1)) eq(ev.creator, ME) eq(ev.n, x.n) truthy(ev.rep)
			eq(ev.event.s, ev.day * DAY + 20 * HOUR + 1800) eq(ev.event.n, "Molten Core") eq(ev.event.m, 40)
			eq(GE().Weekday(ev.day), GE().Weekday(b))
			truthy(ev.event.worked, "no record of its own")
			isNil(S():Get(SET, "E:" .. ev.key))
		end
		eq(keys(list), ("o%d:%s:r%d o%d:%s:r%d"):format(b, ME, x.n, b + 7, ME, x.n))
		local n = 0
		for _ in pairs(S():Records(SET)) do n = n + 1 end
		eq(n, 1, "nothing but the repeat is written")
		truthy(GE():Event(list[1].key)) eq(GE():Event(list[1].key).s, list[1].event.s)
		isNil(GE():Event(("o%d:%s:r%d"):format(b + 1, ME, x.n)), "not a day of the repeat")
		isNil(GE():Event(("o%d:%s:r%d"):format(b + 21, ME, x.n)), "not shown yet")
	end)

	it("every two weeks; days pass: new evenings show, old ones stay their ten days, none twice, none after the last day", function()
		local rec = save(form(2, 6, { e = 2, a = 21 }))
		eq(#evenings(), 2, "the first day and two weeks later")
		local seen = {}
		for _ = 1, 60 do
			jump(1)
			local d = today()
			for _, ev in ipairs(evenings()) do
				eq((ev.day - rec.b) % 14, 0, "every other week")
				truthy(ev.day <= rec.u, "never after the last day") truthy(ev.day <= d + 21) truthy(ev.day >= d - GE().KEEP)
				seen[ev.key] = true
			end
			local count = {}
			for _, ev in ipairs(evenings()) do count[ev.key] = (count[ev.key] or 0) + 1 eq(count[ev.key], 1, "once") end
		end
		local n = 0
		for _ in pairs(seen) do n = n + 1 end
		eq(n, 4, "b, b+14, b+28, b+42: the last day b+42 is one")
	end)

	it("the limits of the record, asked of who writes", function()
		local d = today()
		eq(select(2, GE():SaveRepeat(nil, form(-1))), "first", "a first day in the past")
		eq(select(2, GE():SaveRepeat(nil, form(GE().AHEAD + 1))), "first")
		eq(select(2, GE():SaveRepeat(nil, form(1, 30))), "last", "more than 26 weeks")
		eq(select(2, GE():SaveRepeat(nil, form(1, 4, { u = d }))), "last", "before the first day")
		eq(select(2, GE():SaveRepeat(nil, form(1, 4, { e = 3 }))), "every")
		eq(select(2, GE():SaveRepeat(nil, form(1, 4, { a = 30 }))), "ahead")
		eq(select(2, GE():SaveRepeat(nil, form(1, 4, { h = 1440 }))), "start")
		eq(select(2, GE():SaveRepeat(nil, form(1, 4, { n = "" }))), "title")
		truthy(GE():SaveRepeat(nil, form(0, 26)), "from today, 26 weeks")
	end)
end)

describe("who may write a repeat (SPEC-30 §8)", function()
	before_boot(setup{ rank = 3 })

	it("a member does not; an officer's repeat comes and its evenings show; a member's own repeat is refused", function()
		eq(select(2, GE():SaveRepeat(nil, form(1))), "authority")
		eq(select(2, GE():SaveTemplate(nil, form(1))), "authority")
		local f = form(1, 4)
		f.id, f.author = "R:" .. OFF .. ":r7", OFF
		truthy(accept(f))
		eq(#evenings(), 2)
		eq(evenings()[1].creator, OFF)
		local mine = form(1, 4)
		mine.id, mine.author = "R:" .. EVE .. ":r8", EVE
		falsy(accept(mine), "the engine asks the roster: a member writes no repeat")
		eq(#GE():Repeats(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("one evening changed or cancelled (EVT-22)", function()
	before_boot(setup{})

	it("a change writes that evening only; the repeat changed later changes the others and not that one", function()
		local rec = save(form(1, 8))
		local list = evenings()
		local first, second = list[1].key, list[2].key
		local f = {}
		for k, v in pairs(GE():Event(first)) do f[k] = v end
		f.n, f.s = "Molten Core, late", f.s + HOUR
		truthy(GE():Change(first, f))
		truthy(S():Get(SET, "E:" .. first), "its record")
		isNil(S():Get(SET, "E:" .. second))
		eq(GE():Event(first).n, "Molten Core, late") falsy(GE():Event(first).worked)
		eq(#evenings(), 2, "still two, no double")
		local g = form(1, 8, { n = "Onyxia", h = 21 * 60 })
		g.b = rec.b
		save(g, rec.id)
		eq(GE():Event(first).n, "Molten Core, late", "its own stays") eq(GE():Event(second).n, "Onyxia")
		eq(GE():Event(second).s, GE().Key("E:" .. second).day * DAY + 21 * HOUR)
	end)

	it("a cancelled evening stays cancelled; it cannot be deleted, so that the repeat does not bring it back", function()
		save(form(1, 8))
		local k = evenings()[1].key
		eq(select(2, GE():Delete(k)), "repeat")
		truthy(GE():Cancel(k, "Server down"))
		eq(GE():Event(k).st, "x") eq(GE():Event(k).y, "Server down")
		eq(#evenings(), 2)
	end)

	it("a sign-up for an evening that has no record of its own counts; a new start of the repeat is told as moved (EVT-18)", function()
		local rec = save(form(1, 8))
		local k = evenings()[1].key
		truthy(GE():Sign(ME, k, { a = "c", s = 1, r = "t" }))
		local st = GE():Standing(k)
		eq(#st.places, 1)
		local g = form(1, 8, { h = 21 * 60 })
		g.b = rec.b
		save(g, rec.id)
		st = GE():Standing(k)
		truthy(st.rows[ME].moved, "given for the old start")
	end)

	it("once begun, its weekday and how often stay", function()
		local rec = save(form(1, 8))
		truthy(GE().Begun(rec))
		local g = form(2, 8)
		eq(select(2, GE():SaveRepeat(rec.id, g)), "begun")
		g = form(1, 8, { e = 2 })
		g.b = rec.b
		eq(select(2, GE():SaveRepeat(rec.id, g)), "begun")
		local far = save(form(30, 8))
		falsy(GE().Begun(far))
		truthy(GE():SaveRepeat(far.id, form(31, 8)), "not shown yet: another first day is still free")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the end of a repeat (SPEC-30 §3.4, §9.5)", function()
	before_boot(setup{})

	it("End: no evening after today; the ones with answers are cancelled, the others go; today's stays", function()
		local rec = save(form(0, 8))
		local list = evenings()
		eq(#list, 3, "today, in a week, in two")
		truthy(GE():Sign(ME, list[2].key, { a = "c", s = 1, r = "t" }))
		truthy(GE():EndRepeat(rec.id))
		eq(GE():Repeat(rec.id).u, today())
		truthy(GE():Event(list[1].key), "today is the last day") truthy(GE():Event(list[1].key).worked)
		eq(GE():Event(list[2].key).st, "x", "who signed up reads that it is cancelled")
		isNil(GE():Event(list[3].key), "nobody had answered")
		eq(select(2, GE():EndRepeat(rec.id)), "ended")
	end)

	it("End before the first evening: the repeat goes", function()
		local rec = save(form(20, 8))
		truthy(GE():EndRepeat(rec.id))
		isNil(GE():Repeat(rec.id))
	end)

	it("two weeks before the last day it is asked about, in the Action Center for who may make official events; going on stops the question", function()
		local rec = save(form(1, 3))
		eq(#GE():Ending(), 0)
		jump(rec.u - today() - GE().ENDING - 1)
		eq(#GE():Ending(), 0, "15 days before")
		jump(1)
		eq(#GE():Ending(), 1) eq(GE():Ending()[1].left, 14)
		local rows = A().GuildEventNotices:ActionRows(GetServerTime())
		local row
		for _, r in ipairs(rows) do if r.key == "r:" .. rec.id then row = r end end
		truthy(row, "a row") truthy(row.title:find("Molten Core", 1, true))
		local new = select(1, GE():GoOn(rec.id))
		truthy(new)
		eq(new.b, rec.u + 7, "the next evening") eq(new.u - new.b, rec.u - rec.b, "as long as the old one")
		eq(GE().Weekday(new.b), GE().Weekday(rec.b))
		eq(#GE():Ending(), 0)
		for _, r in ipairs(A().GuildEventNotices:ActionRows(GetServerTime())) do falsy(r.key:find("^r:")) end
	end)
end)

describe("the reminder is not a member's", function()
	before_boot(setup{ rank = 3 })
	it("no row", function()
		local f = form(1, 1)
		f.id, f.author = "R:" .. OFF .. ":r9", OFF
		truthy(accept(f))
		eq(#GE():Ending(), 1)
		for _, r in ipairs(A().GuildEventNotices:ActionRows(GetServerTime())) do falsy(r.key:find("^r:")) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("templates (SPEC-30 §3.4)", function()
	before_boot(setup{})

	it("everything but the day; the hour if it has one; at most twenty; deleted", function()
		local t = select(1, GE():SaveTemplate(nil, { n = "Onyxia", c = "raid", i = 249, l = 120, m = 40 }))
		truthy(t) isNil(t.h)
		local t2 = select(1, GE():SaveTemplate(nil, { n = "BWL", c = "raid", i = 469, l = 180, h = 20 * 60 }))
		eq(t2.h, 1200)
		eq(#GE():Templates(), 2) eq(GE():Templates()[1].n, "BWL", "by title")
		eq(select(2, GE():SaveTemplate(nil, { n = "x", c = "raid", i = 249, l = 120, h = 2000 })), "start")
		for i = 3, GE().TEMPLATES_MAX do truthy(GE():SaveTemplate(nil, { n = "T" .. i, c = "other", w = "Goldshire", l = 60 })) end
		eq(select(2, GE():SaveTemplate(nil, { n = "one more", c = "other", w = "x", l = 60 })), "templates")
		truthy(GE():SaveTemplate(t.id, { n = "Onyxia 2", c = "raid", i = 249, l = 120 }), "a change is not a new one")
		truthy(GE():DeleteTemplate(t.id))
		isNil(GE():Template(t.id))
		eq(#GE():Templates(), GE().TEMPLATES_MAX - 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Whole clients (Tests/sim): the realm's clock comes from the game's calendar of each client. In the mock the computer is UTC, so a realm that
-- moves from +1 h to +2 h at a moment is a realm that goes to summer time then.
local guid = Sim.guidOf
local function a(sim, i) return sim:client(i):addon() end
local function E(sim, i) return a(sim, i).GuildEvents end
local CHANGE = 1767225600 + 5 * DAY + 6 * HOUR   -- the realm's summer time from this server second on
local function realmClock(c)
	c.E.C_DateAndTime = { GetCurrentCalendarTime = function()
		local t = c.E.GetServerTime()
		local d = c.E.date("!*t", t + (t >= CHANGE and 2 or 1) * HOUR)
		return { year = d.year, month = d.month, monthDay = d.day, hour = d.hour, minute = d.min }
	end }
end
local function guild(opts)
	opts.setup = function(M) M.useEngine, M.features = true, { season = true, raid = true, schedule = true } end
	opts.latency, opts.accounts = { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	for i = 1, sim:count() do realmClock(sim:client(i)) end
	sim:setStep(0.5)
	sim:advance(120)
	return sim
end
-- Every client's clock jumps on together, as computers that slept; one that logs in later catches up from the same epoch.
local function sleep(sim, seconds)
	sim.epoch = sim.epoch + seconds
	for i = 1, sim:count() do local c = sim:client(i) c.Mock.SetServerTime(c.E.GetServerTime() + seconds) end
	sim:advance(60)
end
local function names(sim, i)
	local out = {}
	for _, x in ipairs(E(sim, i):Events()) do if x.rep then out[#out + 1] = x.key .. "@" .. x.event.s end end
	return table.concat(out, " ")
end

describe("the same evenings on every client (EVT-21)", function()
	it("same names and starts everywhere, also over the change of summer time; the realm's 20:30 stays, the server's moves an hour", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 101 }
		local d = math.floor(a(sim, 1).Calendar.RealmNow() / DAY)
		local rec, why = E(sim, 1):SaveRepeat(nil, { n = "Molten Core", c = "raid", i = 409, l = 180, h = 20 * 60 + 30, e = 1, a = 14, b = d + 1, u = d + 1 + 7 * 6 })
		truthy(rec, why)
		sim:advance(240)
		local want = names(sim, 1)
		truthy(want ~= "")
		for i = 2, 4 do eq(names(sim, i), want, "client " .. i) end
		local before = E(sim, 2):Events()[1]
		local beforeServer = before.event.s - a(sim, 2).Dates.Offset()
		eq(a(sim, 2).Dates.Offset(), HOUR)
		sleep(sim, 8 * DAY)
		eq(a(sim, 2).Dates.Offset(), 2 * HOUR, "summer time")
		want = names(sim, 1)
		for i = 2, 4 do eq(names(sim, i), want, "after the change, client " .. i) end
		local seen, last = {}, nil
		for _, x in ipairs(E(sim, 3):Events()) do
			if x.rep then
				eq(x.event.s % DAY, 20 * HOUR + 1800, "20:30 of the realm")
				falsy(seen[x.day]) seen[x.day] = true
				if last then eq(x.day - last, 7, "a week apart, none lost on the night of the change") end
				last = x.day
			end
		end
		local after = E(sim, 2):Event(before.key)
		truthy(after, "the first evening is still kept")
		eq(after.s, before.event.s, "the realm's start of a past evening does not change")
		local nextOne
		for _, x in ipairs(E(sim, 2):Events()) do if x.rep and x.day > before.day + 7 then nextOne = x break end end
		truthy(nextOne)
		eq((nextOne.event.s - 2 * HOUR) - beforeServer - (nextOne.day - before.day) * DAY, -HOUR, "an hour earlier in server time")
	end)

	it("the next evening shows also when no officer has logged in for a week; a client back from a week away says the same", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 102 }
		local d = math.floor(a(sim, 1).Calendar.RealmNow() / DAY)
		truthy(E(sim, 1):SaveRepeat(nil, { n = "Onyxia", c = "raid", i = 249, l = 120, h = 21 * 60, e = 1, a = 7, b = d + 1, u = d + 1 + 7 * 10 }))
		sim:advance(240)
		sim:client(1):logout()
		sim:client(4):logout()
		sleep(sim, 7 * DAY)
		local want = names(sim, 2)
		eq(names(sim, 3), want)
		local n = 0
		for _, x in ipairs(E(sim, 2):Events()) do if x.rep and x.day > math.floor(a(sim, 2).Calendar.RealmNow() / DAY) then n = n + 1 end end
		eq(n, 1, "the evening of the coming week, without an officer")
		sim:client(4):login()
		realmClock(sim:client(4))
		sim:client(4).Mock.FastCrypto()
		sim:advance(240)
		eq(names(sim, 4), want, "back from a week away")
	end)

	it("one evening changed on one client is changed on all; the others stay worked out", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 103 }
		local d = math.floor(a(sim, 1).Calendar.RealmNow() / DAY)
		truthy(E(sim, 1):SaveRepeat(nil, { n = "Onyxia", c = "raid", i = 249, l = 120, h = 21 * 60, e = 1, a = 14, b = d + 2, u = d + 2 + 7 * 10 }))
		sim:advance(240)
		local k = E(sim, 1):Events()[1].key
		truthy(E(sim, 1):Cancel(k, "Holiday"))
		sim:advance(240)
		for i = 1, 3 do
			eq(E(sim, i):Event(k).st, "x", "client " .. i)
			local w = 0
			for _, x in ipairs(E(sim, i):Events()) do if x.event.worked then w = w + 1 end end
			eq(w, 1, "the other evening, client " .. i)
		end
		eq(select(2, E(sim, 2):Sign(guid(2), k, { a = "c", s = 1, r = "m" })), "cancelled")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The page Templates and repeats and the form (SPEC-30 §9.1, §9.6; EVT-53)
local function RV() return AzerothAccord.RepeatsView end
local function F() return AzerothAccord.ScheduleForm end
local function FM() return AzerothAccord.ScheduleFormModel end
local function V() return AzerothAccord.ScheduleView end
local function C() return AzerothAccord.ScheduleCard end
local function D() return AzerothAccord.ScheduleDialogs end
local function settle() Mock.Advance(2) end
local function said(fs) return fs:GetText() or "" end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function type_(box, text) box.edit:SetFocus() Mock.TypeInto(box.edit, text) end
local function openPage(w)
	truthy(RV():Open())
	local f = RV().frame
	f:SetWidth(w or 1000) f:SetHeight(600)
	Mock.RunScript(f, "OnSizeChanged")
	settle()
	return f
end
local function rowOf(title)
	for _, r in ipairs(RV().frame.table.rows) do if r:IsShown() and r.data and r.data.title == title then return r end end
	return nil
end
local function tipText()
	local out = {}
	for _, l in ipairs(AzerothAccordTooltip and AzerothAccordTooltip:IsShown() and AzerothAccordTooltip.lines or {}) do if l:IsShown() then out[#out + 1] = l:GetText() end end
	return table.concat(out, " | ")
end

describe("the page Templates and repeats", function()
	before_boot(setup{})

	it("is in the menu of Events, last, with its icon, for who may make official events", function()
		truthy(RV().Visible())
		eq(A().Shell.VIEW_DEST.repeats, "groups") eq(A().Shell.PAGE_ICONS.repeats, "event_repeat")
		local f = openPage()
		truthy(f.main:IsShown()) truthy(f.newTemplate:IsShown()) truthy(f.newRepeat:IsShown())
		eq(f.newRepeat:GetLabel(), "New repeat") eq(f.newTemplate:GetLabel(), "New template")
		contains(f.table.emptyText or said(f.foot), "")
	end)

	it("New repeat: the form on this page, the first day gives the weekday; Save writes one record and the list shows it", function()
		local f = openPage()
		f.newRepeat:Click()
		settle()
		truthy(F().draft) eq(F().draft.mode, "repeat")
		local form = F().frame
		truthy(form:IsShown()) eq(form:GetParent(), f, "drawn on this page") falsy(f.main:IsShown())
		eq(said(form.title), "New repeat") eq(form.publish:GetLabel(), "Save")
		truthy(form.when.fields.every.ctl:IsShown()) truthy(form.when.fields.last.ctl:IsShown()) truthy(form.when.fields.ahead.ctl:IsShown())
		eq(said(form.when.fields.day.label), "First day")
		type_(form.what.fields.title.ctl, "Molten Core weekly")
		settle()
		contains(said(form.when.hint), "Every ")
		local before = #GE():Repeats()
		form.publish:Click()
		settle()
		eq(#GE():Repeats(), before + 1)
		isNil(F().draft)
		truthy(f.main:IsShown()) falsy(form:IsShown())
		contains(said(f.foot), "Saved.")
		local row = rowOf("Molten Core weekly")
		truthy(row, "the row")
		contains(row.data.when, "Every ")
		-- the icons of the row, each with its tooltip, never worded buttons (EVT-53)
		local ids = {}
		for i, b in ipairs(row.acts) do if b:IsShown() then ids[#ids + 1] = b.action.id truthy(b:GetWidth() <= 40) end end
		eq(table.concat(ids, " "), "edit goon end")
		falsy(row.acts[2]:IsEnabled(), "going on waits for the last two weeks")
		Mock.RunScript(row.acts[3], "OnEnter")
		contains(tipText(), "End the repeat")
		Mock.RunScript(row.acts[3], "OnLeave")
	end)

	it("editing a repeat that has begun: its first day and how often stay; a wrong last day is said next to its field", function()
		local rec = save(form(1, 4))
		local f = openPage()
		local row = rowOf("Molten Core")
		row.acts[1]:Click()
		settle()
		eq(F().draft.mode, "repeat") eq(F().draft.id, rec.id) truthy(F().draft.begun)
		local form = F().frame
		eq(said(form.title), "Edit repeat")
		contains(said(form.when.hint), "stay")
		form.when.fields.last.ctl:SetText("")
		type_(form.when.fields.last.ctl, "2020-01-01")
		form.publish:Click()
		settle()
		truthy(F().draft, "kept")
		eq(F().Problem().field, "last")
		contains(F().Problem().text, "26 weeks")
		F():Close()
		settle()
		truthy(f.main:IsShown())
	end)

	it("End the repeat asks first; Go on in the last two weeks", function()
		local rec = save(form(0, 1))
		local f = openPage()
		local row = rowOf("Molten Core")
		truthy(row.acts[2]:IsEnabled(), "it ends within two weeks")
		row.acts[2]:Click()
		settle()
		eq(#GE():Repeats(), 2)
		contains(said(f.foot), "New repeat until")
		row = nil
		for _, r in ipairs(f.table.rows) do if r:IsShown() and r.data and r.data.id == rec.id then row = r end end
		row.acts[3]:Click()
		truthy(D().ask, "asked first")
		truthy(GE():Repeat(rec.id).u > today(), "not yet")
		settle()
		D().askDialog.confirm:Click()
		settle()
		eq(GE():Repeat(rec.id).u, today())
		contains(said(f.foot), "ends today")
	end)

	it("templates: New template has no day and may have no start; Create event opens the event form filled in; Delete asks", function()
		local f = openPage()
		f.newTemplate:Click()
		settle()
		local form = F().frame
		eq(F().draft.mode, "template") eq(said(form.title), "New template")
		falsy(form.when.fields.day.ctl:IsShown(), "no day") falsy(form.when.fields.last.ctl:IsShown())
		eq(form.when.fields.time.ctl:GetText(), "")
		type_(form.what.fields.title.ctl, "Onyxia")
		form.publish:Click()
		settle()
		eq(#GE():Templates(), 1) isNil(GE():Templates()[1].h)
		local row = rowOf("Onyxia")
		local ids = {}
		for _, b in ipairs(row.acts) do if b:IsShown() then ids[#ids + 1] = b.action.id end end
		eq(table.concat(ids, " "), "use edit delete")
		row.acts[1]:Click()
		settle()
		truthy(F().draft) eq(F().draft.mode, "new") eq(F().draft.title, "Onyxia") eq(F().draft.template, GE():Templates()[1].id)
		truthy(V().frame:IsVisible(), "on the page Schedule") eq(F().frame:GetParent(), V().frame)
		F():Close()
		settle()
		truthy(RV():Open())
		settle()
		row = rowOf("Onyxia")
		row.acts[3]:Click()
		truthy(D().ask)
		settle()
		D().askDialog.confirm:Click()
		settle()
		eq(#GE():Templates(), 0)
	end)

	it("a new event offers the templates; the choice fills everything but the day", function()
		truthy(GE():SaveTemplate(nil, { n = "BWL", c = "raid", i = 469, l = 240, m = 40, h = 19 * 60 }))
		truthy(V():Open())
		settle()
		truthy(F():Open({ mode = "new", kind = "o" }))
		settle()
		local form = F().frame
		local pick = form.what.fields.template.ctl
		truthy(pick:IsShown())
		local day = F().draft.day
		pick:Select(GE():Templates()[1].id)
		settle()
		eq(F().draft.title, "BWL") eq(F().draft.length, 240) eq(F().draft.time, "19:00") eq(F().draft.day, day, "the day is still to choose")
		F():Close()
	end)

	it("the card of an evening: no Delete, Edit changes this evening only; Save as template from the card and back to it", function()
		save(form(1, 4))
		local k = evenings()[1].key
		truthy(V():Open(k))
		settle()
		local ids = {}
		for _, a in ipairs(FM().Actions(C().model)) do ids[#ids + 1] = a.id end
		eq(table.concat(ids, " "), "edit duplicate template close cancel")
		for _, a in ipairs(FM().Actions(C().model)) do if a.id == "edit" then contains(a.tip, "this evening only") end end
		C().frame.act.template:Click()
		settle()
		eq(F().draft.mode, "template") eq(F().draft.title, "Molten Core") eq(F().draft.time, "20:30")
		F().frame.publish:Click()
		settle()
		eq(#GE():Templates(), 1)
		eq(V().key, k, "back on the card")
	end)
end)

describe("a member has no page of templates and repeats", function()
	before_boot(setup{ rank = 3 })
	it("not in the menu, no template offered, no form", function()
		falsy(RV().Visible())
		falsy(A().Shell:OpenView("repeats"))
		eq(#FM().TemplateChoices(), 0)
		eq(select(2, F():Open({ mode = "repeat" })), "authority")
	end)
end)
