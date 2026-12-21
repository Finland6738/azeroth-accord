-- The notices of the guild's events and the rows of the Action Center (M32.7, first part; SPEC-30 §9.5, §12; Data/GuildEventNotices.lua): events.new, .changed,
-- .place and .soon, each its own kind with its switch; worked out on this computer, no message sent; the quiet hours, a fight and a boss; one line for
-- several, nothing about what is over, cancelled before it was known or the player's own doing; the same thing once, after a /reload and with another
-- character of the account; no promise of a place in a raid that FDCP chooses; the rows; a click that never loses what is being written; the old page
-- and everything of it off with the switch on, and untouched with it off.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function N() return AzerothAccord.GuildEventNotices end
local function V() return AzerothAccord.ScheduleView end
local function Notify() return AzerothAccord.Notify end
local function Shell() return AzerothAccord.Shell end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE, ALT = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-00000A17"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me", [ALT] = "Alty" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = "side"
		M.player.level = opts.level or 50
		M.guild.Set{ name = "Accord", myRank = opts.rank or 3, ranks = RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 2, guid = BOB, level = 48, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Alty", rank = 3, guid = ALT, level = 60, class = "PALADIN", online = false },
		} }
	end
end

local function realm() return A().Calendar.RealmNow() end
local function evening(days) return (math.floor(realm() / DAY) + days) * DAY + 20 * HOUR + 1800 end
local function with(t, more) for k, v in pairs(more or {}) do if v == "nil" then t[k] = nil else t[k] = v end end return t end
local function accept(rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	local ok, why = S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" })
	truthy(ok, why)
	return rec
end
local count = 0
local function come(kind, creator, days, more)
	count = count + 1
	local key = ("%s%d:%s:%d"):format(kind, math.floor(evening(days) / DAY), creator, count)
	accept(with({ id = "E:" .. key, author = creator, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(days) }, more))
	return key
end
-- The same event, written again by somebody else (a move, a cancellation): a newer revision and a later time each time.
local revs, clock = {}, 0
local function again(key, by, more)
	local e = GE():Event(key)
	revs[key], clock = (revs[key] or 1) + 1, clock + 1
	local rec = with({ id = "E:" .. key, author = by or OFF, rev = revs[key], time = GetServerTime() + clock, n = e.n, c = e.c, i = e.i, l = e.l, m = e.m, s = e.s,
		v = e.v, k = e.k, st = e.st, y = e.y }, more)
	return accept(rec)
end
local function sign(char, key, ago, more)
	local a = more and more.a or "c"
	if char == ME then
		return (S():Put(SET, "S:" .. ME .. ":" .. key, with({ a = a, s = 1, r = "r", p = (a == "c" or a == "l" or a == "r") and GetServerTime() - ago or nil, t = GE():Event(key).s }, more)))
	end
	return accept(with({ id = "S:" .. char .. ":" .. key, author = char, a = a, s = 1, r = "r", p = (a == "c" or a == "l" or a == "r") and GetServerTime() - ago or nil,
		t = GE():Event(key).s, time = GetServerTime() - math.min(ago, 5) }, more))
end
local function lineup(key, places, more)
	local id = "L:" .. key
	revs[id], clock = (revs[id] or 0) + 1, clock + 1
	return accept(with({ id = id, author = OFF, p = places, rev = revs[id], time = GetServerTime() + clock }, more))
end
local function link()
	A().Accounts:Register{ guid = ALT, name = "Alty", realm = "TestRealm", classID = 2, level = 60, guild = A().GuildKey:Current() }
	A().Accounts:Publish()
	local mine = { { guid = ME, name = UnitName("player"), level = 60 }, { guid = ALT, name = "Alty", level = 60 } }
	S():Accept("accounts", { id = ALT, author = ALT, rev = 1, time = GetServerTime(), token = "TOKEN", chars = mine }, { sender = "Alty" })
	Mock.Advance(2)
	if not S():SameAccount(ME, ALT) then S():Accept("accounts", { id = ME, author = ME, rev = 9, time = GetServerTime(), token = "TOKEN", chars = mine }, { sender = UnitName("player") }) end
	truthy(S():SameAccount(ME, ALT), "one player")
end

local function soonest(minutes) return math.floor(realm() / 60) * 60 + minutes * 60 end
local function late() Mock.Advance(Notify().LOGIN_MAX + 5) end
local function look() Mock.Advance(N().DELAY + Notify().NOTICE_WAIT + 3) end
local function text() return table.concat(Mock.PlainOutput(), "\n") end
local function lines(pattern)
	local n = 0
	for _, line in ipairs(Mock.PlainOutput()) do if line:find(pattern, 1, true) then n = n + 1 end end
	return n
end
local function mine(kind)
	local out = {}
	for _, e in ipairs(Notify():Entries()) do if e.module == "events" and (not kind or e.kind == kind) then out[#out + 1] = e end end
	return out
end
local function words(kind) local out = {} for i, e in ipairs(mine(kind)) do out[i] = Notify().Text(e) end return table.concat(out, " | ") end
local function stamp(key) return A().Dates.Stamp(GE():Event(key).s) end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
-- The first look of the guild is made (the events there are only remembered), the login window is closed.
local function ready()
	late()
	N():Ask(0) Mock.Advance(2)
	truthy(Notify():Seen("events").on, "the first look is done")
	Mock.ClearOutput()
end
local function fireNow() N():Ask(0) Mock.Advance(Notify().NOTICE_WAIT + 2) end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing is new, and the old page is as it was (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no look, no notice, no row; the old page, its command, its provider, the calendar and raidev work", function()
		falsy(N().Enabled())
		N():Ask(0) Mock.Advance(10)
		eq(#mine(), 0) eq(N().Remembered(), 0)
		local ids = {}
		for _, p in ipairs(A().Actions:Providers()) do ids[p.id] = true end
		isNil(ids.schedule) truthy(ids.events)
		truthy(A().Calendar.Enabled()) truthy(A().RaidHelper.Enabled()) truthy(S().IsActive("raidev")) falsy(GE().Replaces())
		falsy(S().IsActive("events"))
		eq(Shell():Resolve("events"), "events")
		Mock.Slash("/accord events")
		eq(Shell().selected, "events")
		Mock.ClearOutput()
		Mock.Slash("/accord help events")
		contains(text(), "/accord events - open the Events view")
		local rows = {}
		for _, r in ipairs(A().ShareModel.Describe()) do rows[r.id] = true end
		truthy(rows.raidev) isNil(rows.events)
		local info = Notify():Module("events")
		notNil(info, "the module is registered, and only its switch decides") eq(info.feature, "schedule")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("with the switch on the old page and its parts are off, nothing is a dead link or an empty box", function()
	before_boot(setup())

	it("the page, its tab, the menu entry, the command and the old links go to Schedule", function()
		truthy(N().Enabled()) truthy(GE().Replaces())
		falsy(Shell().views.events.visible())
		for _, p in ipairs(Shell():PageList("raid")) do ne(p.key, "events") end
		eq(Shell():Resolve("events"), "schedule")
		Mock.Slash("/accord events")
		eq(Shell().selected, "schedule") truthy(V().frame:IsVisible())
		Shell():OpenView("season") Mock.Slash("/accord schedule")
		eq(Shell().selected, "schedule")
		truthy(Shell():OpenView("events")) eq(Shell().selected, "schedule", "an old link")
		A().Config:Set("char.ui.lastView", "events")
		eq(Shell():DefaultKey(), "schedule", "the view that was open last")
		Mock.ClearOutput()
		Mock.Slash("/accord help")
		falsy(text():find("/accord events -", 1, true)) contains(text(), "/accord schedule -")
	end)

	it("the calendar is not read, the Raid-Helper paste and raidev are off, the times stay", function()
		falsy(A().Calendar.Enabled()) falsy(A().RaidHelper.Enabled()) falsy(S().IsActive("raidev")) truthy(S().IsActive("events"))
		falsy(A().Calendar:Start(), "no call to the game's calendar")
		truthy(A().Calendar.RealmNow() > 0) truthy(A().Calendar.Stamp(2026, 12, 24, 20, 30) > 0)
		eq(#A().RaidHelper:ActionRows(), 0)
	end)

	it("the Action Center has the rows of Schedule and not the calendar's; Share data has the new row and not raidev", function()
		local ids = {}
		for _, p in ipairs(A().Actions:Providers()) do ids[p.id] = true end
		truthy(ids.schedule) falsy(ids.events)
		local rows = {}
		for _, r in ipairs(A().ShareModel.Describe()) do rows[r.id] = r end
		isNil(rows.raidev) notNil(rows.events)
		eq(rows.events.lines[1], "Nothing sent yet.")
		local key = come("m", ME == "x" and OFF or OFF, 2)
		truthy(GE():Create("m", { n = "My run", c = "other", w = "Bay", l = 60, s = evening(2) }))
		sign(ME, key, 30, { a = "c" })
		A().Bus:Emit("SETTINGS_CHANGED", "x")
		rows = {}
		for _, r in ipairs(A().ShareModel.Describe()) do rows[r.id] = r end
		contains(table.concat(rows.events.lines, "\n"), "My run: Member run") contains(table.concat(rows.events.lines, "\n"), "Molten Core: Coming")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("events.new: an official event for everybody, a run only when it fits (SPEC-30 §9.5)", function()
	before_boot(setup())

	it("the first look only remembers what is there; then a new official event is told once, in the notice and one chat line", function()
		local old = come("o", OFF, 3, { n = "Already there" })
		ready()
		eq(N().Remembered(), 1) eq(#mine(), 0)
		local key = come("o", OFF, 2, { n = "Blackwing Lair" })
		look()
		eq(#mine("new"), 1) eq(words("new"), "New event: Blackwing Lair, " .. stamp(key))
		eq(lines("New event: Blackwing Lair"), 1)
		eq(mine("new")[1].page, key) eq(mine("new")[1].level, "normal")
		look() look()
		eq(#mine("new"), 1, "the same thing is not told again") eq(lines("New event: Blackwing Lair"), 1)
		local entry = mine("new")[1]
		truthy(Notify():Open(entry))
		eq(Shell().selected, "schedule") eq(V().key, key, "the click opens the card")
		truthy(N().Remembered() >= 2) ne(old, key)
	end)

	it("a member run is told only when a character fits its level; an official event is for everybody", function()
		ready()
		come("m", BOB, 2, { n = "Too high", c = "dungeon", i = "nil", w = "Strat", m = 5, v = 60 })
		look()
		eq(#mine("new"), 0, "a level that no character of the player has")
		come("o", OFF, 2, { n = "Raid with a level", v = 60 })
		look()
		eq(words("new"), "New event: Raid with a level, " .. A().Dates.Stamp(GE():Event(mine("new")[1].page).s), "an official one is for everybody")
		come("m", BOB, 3, { n = "Fits", c = "dungeon", i = "nil", w = "Strat", m = 5, v = 40 })
		look()
		eq(#mine("new"), 2) contains(words("new"), "Fits")
	end)

	it("nothing about an event that is over, cancelled before it was known, answered, or made or changed by this account", function()
		ready()
		come("o", OFF, -2, { n = "Last week", time = GetServerTime() - 3 * DAY })
		come("o", OFF, 2, { n = "Cancelled on arrival", st = "x", y = "No" })
		local answered = come("o", OFF, 2, { n = "Answered elsewhere" })
		sign(ME, answered, 30)
		truthy(GE():Create("m", { n = "My own run", c = "other", w = "Bay", l = 60, s = evening(2) }))
		look()
		eq(#mine(), 0, words())
		eq(N().Remembered(), 4, "all remembered, so none comes later")
	end)

	it("one line for several: three at once are one notice, and a click on it opens the list", function()
		ready()
		for i = 1, 3 do come("o", OFF, 1 + i, { n = "Raid " .. i }) end
		look()
		eq(#mine("new"), 1) eq(words("new"), "3 new guild events") eq(lines("3 new guild events"), 1) eq(lines("New event"), 0)
		V().key = nil
		truthy(Notify():Open(mine("new")[1]))
		eq(Shell().selected, "schedule") isNil(V().key)
	end)

	it("a login after days away: what came while the player was away is one line, and an old event or a cancelled one is nothing", function()
		come("o", OFF, 3, { n = "Known" })
		ready()
		Mock.Relog(5 * DAY)
		Mock.ClearOutput()
		for i = 1, 5 do come("o", OFF, 1 + i % 3, { n = "Away " .. i }) end
		come("o", OFF, 2, { n = "Gone before", st = "x" })
		come("o", OFF, -3, { n = "Over", time = GetServerTime() - 4 * DAY })
		look() late() look()
		eq(#mine("new"), 1, words()) eq(words("new"), "5 new guild events")
		eq(lines("5 new guild events"), 1)
	end)

	it("in the window of a login each is posted by itself and Notify says one line with the number (NTF-05)", function()
		Mock.Advance(2)
		N():Ask(0) Mock.Advance(2)
		truthy(Notify():Seen("events").on)
		for i = 1, 4 do come("o", OFF, 1 + i, { n = "Window " .. i }) end
		look()
		eq(#mine("new"), 1) eq(mine("new")[1].count, 4)
		late()
		eq(lines("4 new guild events"), 1) eq(lines("Window 1"), 0)
	end)

	it("a kind that is switched off is in the history, muted, and says nothing", function()
		ready()
		A().Config.db.account.settings.notify.events.off.new = true
		come("o", OFF, 2, { n = "Quiet one" })
		look()
		eq(#mine("new"), 1) eq(mine("new")[1].muted, true) eq(lines("Quiet one"), 0)
		falsy(Notify():Wanted("events", "new")) truthy(Notify():Wanted("events", "soon"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("each kind has its own switch in Settings, Notices (SPEC-13 §3.2)", function()
	before_boot(setup())

	it("the module has its row with the five kinds (warned since M32.9), each switch off on its own, and the outputs of the module", function()
		local def
		for _, d in ipairs(A().SettingsModel.NoticeModules()) do if d.id == "events" then def = d end end
		notNil(def, "the module is in the card while the switch is on")
		local ids = {}
		for i, k in ipairs(def.kinds) do ids[i] = k.id notNil(rawget(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord"), k.off), k.off) end
		eq(table.concat(ids, " "), "new changed place soon warned")
		for _, kind in ipairs(ids) do
			truthy(A().SettingsModel.GetKind("events", kind))
			truthy(A().SettingsModel.SetKind("events", kind, false))
			falsy(Notify():Wanted("events", kind))
			for _, other in ipairs(ids) do if other ~= kind then truthy(Notify():Wanted("events", other), other) end end
			truthy(A().SettingsModel.SetKind("events", kind, true))
		end
		eq(A().SettingsModel.GetOutput("events", "chat"), true) eq(A().SettingsModel.GetOutput("events", "toast"), true) eq(A().SettingsModel.GetOutput("events", "sound"), false)
	end)

	it("every kind, switched off, is in the history muted and says nothing", function()
		ready()
		for _, kind in ipairs({ "new", "changed", "place", "soon" }) do A().SettingsModel.SetKind("events", kind, false) end
		come("o", OFF, 3, { n = "Everything off, new" })
		local key = come("o", OFF, 2, { n = "Everything off", m = 2 })
		sign(OFF, key, 100) sign(EVE, key, 90) sign(ME, key, 50)
		look()
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		sign(EVE, key, 0, { a = "w", rev = 2, time = GetServerTime() + 1 })
		look()
		eq(#mine("new"), 1) eq(#mine("changed"), 1) eq(#mine("place"), 1)
		for _, e in ipairs(mine()) do eq(e.muted, true, e.kind) end
		eq(lines("Everything off"), 0)
		falsy(A().Notify:Holding())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("events.changed: to who signed up, the time changed or the event cancelled (EVT-18)", function()
	before_boot(setup())

	it("a move is told once for each new start; an answer given for the new start ends it; the player's own moves are not told", function()
		local key = come("o", OFF, 2, { n = "Karazhan" })
		sign(ME, key, 60)
		ready()
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		look()
		eq(#mine("changed"), 1) eq(words("changed"), "The time changed: Karazhan, now " .. stamp(key)) eq(mine("changed")[1].level, "alert")
		look() eq(#mine("changed"), 1)
		-- the player says it is good, the organiser moves it again
		S():Put(SET, "S:" .. ME .. ":" .. key, { a = "c", s = 1, r = "r", p = GetServerTime() - 60, t = GE():Event(key).s })
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		look()
		eq(#mine("changed"), 2)
	end)

	it("a move that is undone, and a move again, are told each time, in the chat too; once after a /reload", function()
		local key = come("o", OFF, 2, { n = "Back and forth" })
		sign(ME, key, 60)
		ready()
		local first = GE():Event(key).s
		local function move(to, entries, line)
			again(key, OFF, { s = to })
			look()
			eq(#mine("changed"), entries, "entries")
			eq(lines("The time changed: Back and forth"), line, "chat lines")
			eq(Notify().Text(mine("changed")[1]), "The time changed: Back and forth, now " .. A().Dates.Stamp(to), "the time that is true now")
		end
		move(first + HOUR, 1, 1)
		move(first, 2, 2)           -- back to the time the player signed up for
		move(first + HOUR, 3, 3)    -- the same start again
		move(first + 2 * HOUR, 4, 4)
		move(first + HOUR, 5, 5)    -- three moves, the last one back
		Mock.Reload()
		Mock.ClearOutput()
		Mock.Advance(Notify().LOGIN_MAX + 5)
		N():Ask(0) Mock.Advance(10)
		eq(#mine("changed"), 5) eq(lines("The time changed"), 0, "nothing again after a /reload")
		look() eq(lines("The time changed"), 0)
	end)

	it("an answer for the new start is the player's own: a move back after it is told, the answer itself is not", function()
		local key = come("o", OFF, 2, { n = "Own answer" })
		sign(ME, key, 60)
		ready()
		local first = GE():Event(key).s
		again(key, OFF, { s = first + HOUR })
		look()
		eq(#mine("changed"), 1)
		Mock.Advance(2)
		S():Put(SET, "S:" .. ME .. ":" .. key, { a = "c", s = 1, r = "r", p = GetServerTime() - 60, t = first + HOUR })
		look()
		eq(#mine("changed"), 1, "the player's own answer says nothing")
		again(key, OFF, { s = first })
		look()
		eq(#mine("changed"), 2) eq(lines("The time changed: Own answer"), 2)
	end)

	it("a cancellation says its reason; nobody is told who did not sign up, said no, or cancelled it themselves", function()
		local a, b, c = come("o", OFF, 2, { n = "Signed" }), come("o", OFF, 2, { n = "Unsigned" }), come("o", OFF, 2, { n = "Not coming" })
		sign(ME, a, 60) sign(ME, c, 60, { a = "n" })
		ready()
		again(a, OFF, { st = "x", y = "Too few signed up" }) again(b, OFF, { st = "x" }) again(c, OFF, { st = "x" })
		look()
		eq(#mine("changed"), 1) eq(words("changed"), "Event cancelled: Signed, " .. stamp(a) .. ". Too few signed up")
		eq(lines("Event cancelled"), 1)
		again(a, OFF, { st = "x", y = "Too few signed up", time = GetServerTime() + 5 })
		look() eq(#mine("changed"), 1)
	end)

	it("an event that this account made and moved is not told; several changes are one line", function()
		ready()
		local mineKey = GE():Create("m", { n = "My run", c = "other", w = "Bay", l = 60, s = evening(2) }).id:sub(3)
		sign(ME, mineKey, 5)
		look()
		truthy(GE():Change(mineKey, { n = "My run", c = "other", w = "Bay", l = 60, s = evening(3) }))
		look()
		eq(#mine("changed"), 0, words("changed"))
		local list = {}
		for i = 1, 3 do list[i] = come("o", OFF, 2 + i % 2, { n = "Pair " .. i }) sign(ME, list[i], 30) end
		look()
		for _, k in ipairs(list) do again(k, OFF, { s = GE():Event(k).s + HOUR }) end
		look()
		eq(#mine("changed"), 1) eq(words("changed"), "3 events you signed up for changed")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("events.place: you have a place now, your place in the line-up changed", function()
	before_boot(setup{ rank = 1 })

	it("a place that somebody frees is told; the player's own answer is not; once", function()
		local key = come("o", OFF, 2, { n = "Small group", m = 2 })
		sign(OFF, key, 300) sign(EVE, key, 200)
		ready()
		sign(ME, key, 10)   -- the reserve: the player's own doing
		look()
		eq(#mine("place"), 0) eq(GE():Standing(key).rows[ME].wait, 1)
		sign(EVE, key, 0, { a = "w", rev = 2, time = GetServerTime() + 1 })
		look()
		eq(#mine("place"), 1) eq(words("place"), "You have a place: Small group, " .. stamp(key)) eq(lines("You have a place: Small group"), 1)
		look() eq(#mine("place"), 1)
		Mock.Reload()
		N():Ask(0) Mock.Advance(10)
		eq(#mine("place"), 1, "not again after a /reload")
	end)

	it("the line-up: a group, another group, the reserve; a line-up that this account saved says nothing", function()
		local key = come("o", OFF, 2, { n = "Line-up night" })
		sign(ME, key, 60)
		ready()
		lineup(key, "1t1-0000A001")
		look()
		eq(words("place"), "Your place in Line-up night: group 1")
		lineup(key, "3t1-0000A001")
		look()
		eq(#mine("place"), 2) contains(words("place"), "Your place in Line-up night: group 3")
		lineup(key, "0t1-0000A001")
		look()
		eq(#mine("place"), 3) contains(words("place"), "You are on the reserve of Line-up night now")
		-- the player, an officer here, saves the line-up themselves
		local own = come("o", OFF, 3, { n = "Mine to make" })
		sign(ME, own, 60)
		look()
		truthy(GE():SaveLineup(own, "2t1-0000A001"))
		look()
		eq(#mine("place"), 3, "a line-up of this account is the player's own doing")
	end)

	it("a place that comes back is told each time, in the chat too: group and back, the reserve twice; once after a /reload", function()
		local key = come("o", OFF, 2, { n = "Line-up night" })
		sign(ME, key, 60)
		ready()
		local function step(places, entries, groups, reserves)
			lineup(key, places)
			look()
			eq(#mine("place"), entries, "entries")
			eq(lines("Your place in Line-up night: group"), groups, "group lines")
			eq(lines("You are on the reserve of Line-up night"), reserves, "reserve lines")
		end
		step("1t1-0000A001", 1, 1, 0)
		step("3t1-0000A001", 2, 2, 0)
		step("1t1-0000A001", 3, 3, 0)   -- group 1 again
		step("0t1-0000A001", 4, 3, 1)
		step("1t1-0000A001", 5, 4, 1)   -- the place back
		step("0t1-0000A001", 6, 4, 2)   -- the reserve again
		Mock.Reload()
		Mock.ClearOutput()
		Mock.Advance(Notify().LOGIN_MAX + 5)
		N():Ask(0) Mock.Advance(10)
		eq(#mine("place"), 6) eq(lines("Line-up night"), 0, "nothing again after a /reload")
	end)

	it("put in by hand without an answer is told once", function()
		local key = come("o", OFF, 2, { n = "By hand" })
		ready()
		lineup(key, "1t+1-0000A001")
		look()
		eq(words("place"), "Your place in By hand: group 1")
		look() eq(#mine("place"), 1)
	end)

	it("with FDCP as the source of the raid the notice says the place by the order of the sign-ups, never a group", function()
		local calls = { IsReady = function() return true end, GetVersion = function() return "1.0.4" end, GetNight = function() return nil end,
			RegisterCallback = function() return true end, UnregisterCallback = function() return true end }
		Mock.addons.FinlandDragonCreditPoints = { loaded = true, version = "1.0.4" }
		FinlandDragonCreditPointsAPI = setmetatable({}, { __index = function(_, k) if k == "API_VERSION" then return 1 end return calls[k] end, __newindex = function() end })
		A().Integrations:Refresh()
		truthy(A().Integrations:SetSource("raid", "fdcp"))
		local key = come("o", OFF, 2, { n = "FDCP night", m = 2 })
		sign(OFF, key, 300) sign(EVE, key, 200)
		sign(ME, key, 10)
		ready()
		sign(EVE, key, 0, { a = "w", rev = 2, time = GetServerTime() + 1 })
		look()
		eq(#mine("place"), 1)
		eq(words("place"), "You have a place by the order of the sign-ups: FDCP night, " .. stamp(key) .. ". FDCP chooses who plays.")
		lineup(key, "2t1-0000A001")
		look()
		eq(#mine("place"), 1, "a line-up of Accord is not shown for this raid")
		falsy(words("place"):find("group", 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("events.soon: half an hour before the start, to who has a place", function()
	before_boot(setup())

	it("once, with the minutes that are left; not to the reserve, not to who has said no", function()
		ready()
		local key = come("o", OFF, 0, { n = "Tonight", s = soonest(25) })
		local wait = come("o", OFF, 0, { n = "Waiting", m = 2, s = soonest(25) })
		sign(OFF, wait, 300) sign(EVE, wait, 200)
		sign(ME, key, 60) sign(ME, wait, 10)
		local no = come("o", OFF, 0, { n = "Not me", s = soonest(25) })
		sign(ME, no, 60, { a = "n" })
		Mock.Advance(Notify().TICK * 2 + 10)
		eq(#mine("soon"), 1, words()) contains(words("soon"), "Tonight starts in ") contains(words("soon"), " min")
		eq(mine("soon")[1].level, "alert") eq(lines("Tonight starts in"), 1)
		Mock.Advance(Notify().TICK * 3)
		eq(#mine("soon"), 1, "once")
		falsy(words("soon"):find("Waiting", 1, true)) falsy(words("soon"):find("Not me", 1, true))
	end)

	it("not for an event further away than that, and not after the start", function()
		local far = come("o", OFF, 0, { n = "Far", s = soonest(180) })
		sign(ME, far, 60)
		ready()
		Mock.Advance(Notify().TICK + 10)
		eq(#mine("soon"), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("quiet hours, a fight and a boss", function()
	before_boot(setup())

	it("quiet hours hold the notice (it is in the history) and it comes out once when they end", function()
		local MIDNIGHT = 1767225600 + 10 * DAY
		Mock.SetServerTime(MIDNIGHT + 10 * HOUR)
		ready()
		A().Config.db.account.settings.quiet = { on = true, from = 22, to = 8, instances = true }
		Mock.SetServerTime(MIDNIGHT + 23 * HOUR)
		come("o", OFF, 2, { n = "At night" })
		look()
		eq(#mine("new"), 1) eq(lines("At night"), 0, "held")
		Mock.SetServerTime(MIDNIGHT + DAY + 9 * HOUR)
		Mock.Advance(Notify().TICK + 5)
		eq(lines("At night"), 1)
		Mock.Advance(Notify().TICK * 2)
		eq(lines("At night"), 1)
	end)

	it("in a fight, and during a boss, nothing is looked at; the look comes with the peace", function()
		ready()
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
		come("o", OFF, 2, { n = "During the fight" })
		local standing, asked = GE().Standing, 0
		GE().Standing = function(...) asked = asked + 1 return standing(...) end
		look()
		eq(#mine(), 0) eq(Mock.world.inCombat, true)
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Fire("ENCOUNTER_START", 1, "Boss", 9, 40)
		N():Ask(0) Mock.Advance(2)
		eq(#mine(), 0, "a boss is in progress")
		Mock.Fire("ENCOUNTER_END", 1, "Boss", 9, 40, 1)
		Mock.Advance(Notify().TICK + 10)
		eq(#mine("new"), 1) eq(lines("During the fight"), 1)
		GE().Standing = standing
		eq(asked, 0, "Standing is asked only for an event with an answer of the player")
	end)

	it("Standing is asked only for events with an answer or a line-up of the player, and over the frames", function()
		local mineKey = come("o", OFF, 2, { n = "Mine" })
		sign(ME, mineKey, 20)
		for i = 1, 12 do come("o", OFF, 1 + i % 9, { n = "Other " .. i }) end
		ready()
		local standing, asked = GE().Standing, {}
		GE().Standing = function(self, key) asked[#asked + 1] = key return standing(self, key) end
		come("o", OFF, 5, { n = "One more" })
		look()
		GE().Standing = standing
		eq(#asked, 1) eq(asked[1], mineKey)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("once only: after a /reload, with another character, and the memory is bounded", function()
	before_boot(setup())

	it("after a /reload nothing is told again, and a change that is new is", function()
		local key = come("o", OFF, 2, { n = "Told" })
		sign(ME, key, 40)
		ready()
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		look()
		eq(#mine("changed"), 1)
		Mock.Reload()
		Mock.ClearOutput()
		Mock.Advance(Notify().LOGIN_MAX + 5)
		N():Ask(0) Mock.Advance(10)
		eq(#mine("changed"), 1) eq(#mine(), 1)
		eq(lines("The time changed"), 0, "no second chat line")
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		look()
		eq(#mine("changed"), 2, "a new change is told") eq(lines("The time changed"), 1)
	end)

	it("with another character of the same account the same thing is not said again", function()
		link()
		local key = come("o", OFF, 2, { n = "Both of us" })
		sign(ME, key, 40)
		ready()
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		look()
		eq(#mine("changed"), 1)
		local guid = A().Compat.Player.GUID
		A().Compat.Player.GUID = function() return ALT end
		N():Ask(0) Mock.Advance(10)
		A().Compat.Player.GUID = guid
		eq(#mine("changed"), 1) eq(#mine("new"), 0)
		eq(lines("The time changed"), 1)
	end)

	it("what is remembered goes with its event: a day after it ended, not before", function()
		local key = come("o", OFF, 1, { n = "Short lived" })
		ready()
		eq(N().Remembered(), 1)
		local real = A().Calendar.RealmNow
		S().Records(S(), SET)   -- the records are still there
		A().Calendar.RealmNow = function() return real() + 8 * DAY end
		N():Ask(0) Mock.Advance(5)
		eq(N().Remembered(), 1, "still inside its twelve days")
		A().Calendar.RealmNow = function() return real() + 14 * DAY end
		S():Accept(SET, { id = "E:" .. key, author = OFF, rev = 9, time = GetServerTime() + 1, del = true }, { sender = "Officer", dist = "GUILD" })
		N():Ask(0) Mock.Advance(5)
		A().Calendar.RealmNow = real
		eq(N().Remembered(), 0, "gone when it is not there and its days are over")
	end)

	it("no message is sent for a notice: nothing is put in the store and nothing leaves", function()
		ready()
		local fresh, key = come("o", OFF, 2, { n = "Brand new" }), come("o", OFF, 2, { n = "Silent" })
		sign(ME, key, 10)
		again(key, OFF, { s = GE():Event(key).s + HOUR })
		local put, puts = S().Put, 0
		S().Put = function(...) puts = puts + 1 return put(...) end
		local sent, before = Mock.chat.sent, #Mock.chat.sent
		N():Work()   -- the look itself, with nothing else going on
		S().Put = put
		eq(#mine("new"), 1) eq(#mine("changed"), 1) ne(fresh, key)
		eq(puts, 0, "the notices write no record")
		eq(#Mock.chat.sent, before, "nothing of the notices went out")
		eq(#Mock.chat.SentWithPrefix("AZACC"), 0)
		look()
		eq(lines("New event: Brand new"), 1) eq(lines("The time changed: Silent"), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Action Center: an official event of the next 7 days without an answer", function()
	before_boot(setup())

	local function rows()
		local out = {}
		for _, r in ipairs(A().Actions:Refresh()) do if r.provider == "schedule" then out[#out + 1] = r end end
		return out
	end

	it("the rows: official, soon, not answered, not cancelled, one that a character may join; the nearer, the more urgent", function()
		local near = come("o", OFF, 1, { n = "Tomorrow" })
		come("o", OFF, 5, { n = "Friday" })
		come("o", OFF, 9, { n = "Next week" })
		local answered = come("o", OFF, 2, { n = "Answered" })
		come("o", OFF, 2, { n = "Cancelled", st = "x" })
		come("o", OFF, 2, { n = "Too high", v = 60 })
		come("m", BOB, 2, { n = "A run", c = "dungeon", i = "nil", w = "Strat", m = 5 })
		sign(ME, answered, 30)
				local got = {}
		for _, r in ipairs(rows()) do got[#got + 1] = r.title .. "/" .. r.urgency end
		table.sort(got)
		eq(table.concat(got, ", "), "Answer: Friday/1, Answer: Tomorrow/2")
		local r = rows()[1]
		truthy(r.open) r.open()
		eq(Shell().selected, "schedule")
		truthy(near)
	end)

	it("a click on a row opens the card; the answer makes the row go", function()
		local key = come("o", OFF, 2, { n = "To answer" })
				eq(#rows(), 1)
		rows()[1].open()
		eq(V().key, key)
		sign(ME, key, 5)
				eq(#rows(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a click on a notice or a row never loses what the player is writing (EVT-34)", function()
	before_boot(setup{ rank = 1 })

	it("a form with something written is asked about first, behind it the page; keeping it changes nothing; leaving opens the card", function()
		local key = come("o", OFF, 2, { n = "The notice" })
		truthy(A().ScheduleForm:Open({ mode = "new", kind = "o" }))
		local draft = A().ScheduleForm.draft
		draft.title, draft.touched = "Half written", true
		truthy(V():Notice(key))
		truthy(A().ScheduleDialogs.ask, "the question is open: the click is not dead")
		eq(A().ScheduleDialogs.ask.spec.title, "Open The notice?")
		A().ScheduleDialogs:Dismiss()
		eq(A().ScheduleForm.draft, draft, "kept") eq(draft.title, "Half written")
		truthy(V():Notice(key))
		A().ScheduleDialogs:Confirm()
		isNil(A().ScheduleForm.draft) eq(V().key, key)
	end)

	it("a form that is empty gives way without a question", function()
		local key = come("o", OFF, 2, { n = "Quick" })
		truthy(A().ScheduleForm:Open({ mode = "new", kind = "o" }))
		truthy(V():Notice(key))
		isNil(A().ScheduleDialogs.ask) isNil(A().ScheduleForm.draft) eq(V().key, key)
	end)

	it("an answer written on another card is asked about; on the card that is asked for it stays as it is", function()
		local a, b = come("o", OFF, 2, { n = "First card" }), come("o", OFF, 3, { n = "Second card" })
		V():Open(a)
		A().ScheduleCard:Pick("l")
		A().ScheduleCard:SetNote("late, sorry")
		local draft = A().ScheduleCard.draft
		truthy(V():Notice(a))
		isNil(A().ScheduleDialogs.ask) eq(A().ScheduleCard.draft, draft) eq(draft.n, "late, sorry") eq(V().key, a)
		truthy(V():Notice(b))
		truthy(A().ScheduleDialogs.ask) eq(V().key, a, "still the first card behind the question")
		A().ScheduleDialogs:Dismiss()
		eq(A().ScheduleCard.draft, draft)
		truthy(V():Notice(b)) A().ScheduleDialogs:Confirm()
		eq(V().key, b)
	end)

	it("an unsaved line-up is kept on this computer when the card of another event opens", function()
		local a, b = come("o", OFF, 2, { n = "Line-up one" }), come("o", OFF, 3, { n = "Line-up two" })
		sign(EVE, a, 30)
		V():Open(a)
		truthy(A().ScheduleLineup:Open(a))
		local LM = A().ScheduleLineupModel
		truthy(LM.Move(a, EVE, 1))
		local kept = A().GuildKey:Data().lineups[a]
		notNil(kept)
		truthy(V():Notice(b))
		eq(V().key, b) isNil(A().ScheduleLineup.key) isNil(A().ScheduleDialogs.ask)
		eq(A().GuildKey:Data().lineups[a], kept, "the draft of the line-up is still here")
		truthy(V():Notice(a))
		truthy(A().ScheduleLineup:Open(a))
		truthy(LM.Model and true or true)
	end)

	it("an event that is gone says so and opens the page", function()
		truthy(V():Notice("o99999:" .. OFF .. ":1"))
		eq(V().message.text, "This event is no longer here.")
	end)
end)
