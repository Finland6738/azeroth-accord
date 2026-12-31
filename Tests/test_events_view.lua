-- The page Schedule and the card of a guild event (M32.4; SPEC-30 §3.2, §4, §9.1 to §9.3, §9.7; EVT-15, EVT-18, EVT-23 to EVT-31, EVT-38): the list
-- with its columns, filters and search, Your next event, All, Upcoming and Past, every state; the card with the sign-ups by role, the reserve and what does not
-- count, each with its reason; the own answer with every character, the proposal of the role, the five answers and Save. Nothing is sent by
-- looking, nothing runs while the page is closed, and with the switch off nothing of it is there. The rules of the places: test_events_places.
local function A() return AzerothAccord end
local function GE() return AzerothAccord.GuildEvents end
local function S() return AzerothAccord.Store end
local function V() return AzerothAccord.ScheduleView end
local function C() return AzerothAccord.ScheduleCard end
local function Shell() return A().Shell end
local SET, DAY, HOUR = "events", 86400, 3600
local ME, OFF, BOB, EVE, ALT = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-00000A17"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [ME] = "me", [ALT] = "Alty" }
local RANKS = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.useEngine, M.features = true, opts.features or { season = true, raid = true, schedule = true }
		M.pageMenu = opts.where or "side"
		if opts.narrow then AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } } end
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
-- An event of somebody else, so many days from now; returns its key.
local count = 0
local function come(kind, creator, days, more)
	count = count + 1
	local key = ("%s%d:%s:%d"):format(kind, math.floor(evening(days) / DAY), creator, count)
	accept(with({ id = "E:" .. key, author = creator, n = "Molten Core", c = "raid", i = 409, l = 180, m = 40, s = evening(days) }, more))
	return key
end
local function sign(char, key, ago, more)
	local a = more and more.a or "c"
	if char == ME then   -- this client's own: written here
		return (S():Put(SET, "S:" .. ME .. ":" .. key, with({ a = a, s = 1, r = "r", p = (a == "c" or a == "l" or a == "r") and GetServerTime() - ago or nil, t = GE():Event(key).s }, more)))
	end
	return accept(with({ id = "S:" .. char .. ":" .. key, author = char, a = a, s = 1, r = "r", p = (a == "c" or a == "l" or a == "r") and GetServerTime() - ago or nil,
		t = GE():Event(key).s, time = GetServerTime() - math.min(ago, 5) }, more))
end
-- The alt of this player: both say that they are one.
local function link()
	A().Accounts:Register{ guid = ALT, name = "Alty", realm = "TestRealm", classID = 2, level = 60, guild = A().GuildKey:Current() }
	A().Accounts:Publish()
	local mine = { { guid = ME, name = UnitName("player"), level = 60 }, { guid = ALT, name = "Alty", level = 60 } }
	S():Accept("accounts", { id = ALT, author = ALT, rev = 1, time = GetServerTime(), token = "TOKEN", chars = mine }, { sender = "Alty" })
	Mock.Advance(2)
	if not S():SameAccount(ME, ALT) then S():Accept("accounts", { id = ME, author = ME, rev = 9, time = GetServerTime(), token = "TOKEN", chars = mine }, { sender = UnitName("player") }) end
	truthy(S():SameAccount(ME, ALT), "one player")
end

local function size(w, h)
	local f = V().frame
	f:SetWidth(w) f:SetHeight(h or 560)
	Mock.RunScript(f, "OnSizeChanged")
end
local function settle() Mock.Advance(2) end
local function open(key, w)
	truthy(V():Open(key))
	size(w or 1000)
	settle()
	return V().frame
end
local function titles(rows) local out = {} for i, r in ipairs(rows) do out[i] = r.title end return table.concat(out, ", ") end
local function row(key) for _, r in ipairs(V().rows) do if r.key == key then return r end end end
local function said(fs) return fs:GetText() or "" end
local function names(list) local out = {} for i, p in ipairs(list) do out[i] = p.name end return table.concat(out, " ") end
local function more(m, id) for _, l in ipairs(C().People(m).more) do if l.id == id then return l end end end
local function tip(p) local out = {} for i, l in ipairs(p.tip) do out[i] = type(l) == "table" and l.text or l end return table.concat(out, "\n") end
local function contains(whole, part) truthy((whole or ""):find(part, 1, true), tostring(whole) .. " / " .. part) end
local function lacks(whole, part) falsy((whole or ""):find(part, 1, true), tostring(whole)) end
local function answer(id) for _, b in ipairs(C().frame.form.answers) do if b.answer == id then return b end end end
local function hint() return said(C().frame.form.hint) end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off nothing of it is there (SPEC-30 §12)", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("no page, no row of the menu, no command; the old page Events is gone (M32.7b)", function()
		for _, p in ipairs(Shell():PageList("groups")) do ne(p.key, "schedule") end
		falsy(Shell().views.schedule.visible()) falsy(V():Open()) isNil(V().frame)
		for _, p in ipairs(Shell():PageList("raid")) do ne(p.key, "events") end
		isNil(Shell().views.events)
		local before = #Mock.chat
		Mock.Slash("/accord help")
		for i = before + 1, #Mock.chat do lacks(tostring(Mock.chat[i]), "/accord schedule") end
		Mock.Slash("/accord schedule")
		isNil(V().frame)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
for _, where in ipairs({ "side", "top" }) do
describe("the list (SPEC-30 §9.1, §9.2), pages in the " .. where, function()
	before_boot(setup{ where = where })

	it("Schedule is the first page of Events, with the icon of the calendar; the command opens it", function()
		local keys = {}
		for i, p in ipairs(Shell():PageList("groups")) do keys[i] = p.key end
		eq(keys[1], "schedule") eq(#keys, 5)
		eq(Shell().PAGE_ICONS.schedule, "calendar_month") eq(Shell().views.schedule.label, "Schedule")
		isNil(Shell().PAGE_SETS.schedule, "its own sets are always here") deepEq(Shell().PAGE_READS.schedule, { "season", "handbook" })
		Mock.Slash("/accord schedule")
		eq(Shell().selected, "schedule") truthy(V().frame:IsVisible())
	end)

	it("every column says it in words and sorts; official and member runs differ in their word and their icon (EVT-09)", function()
		local o = come("o", OFF, 2, { n = "Molten Core, first half" })
		local r = come("m", BOB, 1, { n = "Two quick runs", c = "dungeon", i = "nil", w = "Scholomance", m = 5 })
		local f = open()
		eq(titles(V().rows), "Two quick runs, Molten Core, first half", "by their start")
		local ids = {}
		for i, c in ipairs(f.table.columns) do ids[i] = c.id truthy(f.table:Click(c.id) ~= false, c.id) end
		eq(table.concat(ids, " "), "type title where when by signed you state")
		size(860)
		ids = {}
		for i, c in ipairs(f.table.columns) do ids[i] = c.id end
		eq(table.concat(ids, " "), "type title when signed you state", "in a smaller window the two that the tooltip says are left out")
		size(1000)
		eq(V().KindText(true), "Official") eq(V().KindText(false), "Member run")
		eq(row(o).where, "Molten Core") eq(row(r).where, "Scholomance") eq(row(r).by, "Bob") eq(row(r).byClass, "MAGE")
		eq(V().SignedText(row(o)), "0/40") eq(V().YouText(row(o)), "No answer yet") eq(row(o).state, "open")
		f.table:SortBy("title")
		local first = f.table:VisibleRows()[1]
		contains(said(first.cells.type), "Official") contains(said(first.cells.type), "|T") eq(first.state.label:GetText(), "Open")
		truthy(first.bar:IsShown())
		local t = {}
		for i, l in ipairs(V().Tip(row(r))) do t[i] = type(l) == "table" and l.text or l end
		t = table.concat(t, "\n")
		contains(t, "Two quick runs") contains(t, "Organiser: Bob") contains(t, "Signed up: 0/5") contains(t, "State: Open")
	end)

	it("the filters: official, member runs, only mine, upcoming, past; the search finds a title, a place or an organiser", function()
		local a = come("o", OFF, 2, { n = "First raid" })
		come("m", BOB, 3, { n = "Bob's run", i = "nil", w = "Stratholme" })
		come("m", EVE, 4, { n = "Fishing", i = "nil", w = "Bay" })
		come("o", OFF, -2, { n = "Last week", time = GetServerTime() - 4 * DAY })
		sign(ME, a, 60)
		open()
		eq(V().time, "all", "everything when the page opens") eq(titles(V().rows), "First raid, Bob's run, Fishing, Last week")
		V():SetTime("next") eq(titles(V().rows), "First raid, Bob's run, Fishing")
		V():SetKind("o") eq(titles(V().rows), "First raid")
		V():SetKind("m") eq(titles(V().rows), "Bob's run, Fishing")
		V():SetKind("all") V():SetOnlyMine(true) eq(titles(V().rows), "First raid") V():SetOnlyMine(false)
		V():SetTime("past") eq(titles(V().rows), "Last week") eq(V().rows[1].state, "over") eq(V().YouText(V().rows[1]), "-", "nothing to answer any more") V():SetTime("all")
		for text, found in pairs({ fish = "Fishing", STRATH = "Bob's run", officer = "First raid, Last week" }) do V():SetSearch(text) eq(titles(V().rows), found, text) end
		V():SetSearch("nothing like this")
		eq(#V().rows, 0) eq(V().EmptyText(), "No event with these filters.")
		V():SetSearch("")
		eq(said(V().frame.foot), "Events: 4. Times are realm time.")
	end)

	it("All lists what is in progress, then what is coming, then what is over, the newest first; a header still sorts", function()
		local function at(name, offset, minutes)
			come("o", OFF, 2, { n = name, s = realm() + offset, l = minutes, time = GetServerTime() - 4 * DAY })
		end
		at("Older", -2 * DAY, 60)
		at("Later", 2 * DAY, 180)
		at("Just over", -HOUR, 59)
		at("Running", -HOUR, 180)
		at("Soon", HOUR, 180)
		local f = open()
		eq(titles(V().rows), "Running, Soon, Later, Just over, Older")
		eq(titles(f.table:GetData()), titles(V().rows), "the table shows that order") isNil((f.table:GetSort()), "no column is the order")
		eq(V().rows[1].state, "started") eq(V().rows[4].state, "over")
		V():SetTime("next") eq(titles(V().rows), "Running, Soon, Later")
		V():SetTime("past") eq(titles(V().rows), "Just over, Older")
		V():SetTime("all")
		f.table:Click("when") eq(titles(f.table:GetData()), "Older, Running, Just over, Soon, Later", "by the start")
		V():Draw() eq(titles(f.table:GetData()), "Older, Running, Just over, Soon, Later", "and it stays")
		isNil((A().Config:Get("char.ui.tableSort") or {})["guild.schedule"], "not kept for the next login")
	end)

	it("nothing planned, nothing past; while the guild's data are coming the page says that it is loading (§9.7)", function()
		local f = open()
		V().since = nil
		V():Refresh()
		eq(said(f.table.empty), "Nothing planned.") eq(said(f.foot), "")
		V():SetTime("past") eq(said(f.table.empty), "Nothing in the last ten days.") V():SetTime("all")
		local ready = S().RosterReady
		S().RosterReady = function() return false end
		V():Draw()
		eq(said(f.table.empty), "Loading the guild's events...")
		S().RosterReady = ready
		-- others are online and nothing of theirs has come yet: for a minute it is not said that nothing is planned
		local status = A().Sync.Status
		A().Sync.Status = function() return { peers = 3 } end
		V().since = A().Compat.Now()
		eq(V().Loading(), true)
		Mock.Advance(V().WAIT + 1)
		eq(V().Loading(), false)
		A().Sync.Status = status
	end)

	it("until an event is counted its row shows dots, and it is counted over the frames, not all at once", function()
		for i = 1, 12 do come("o", OFF, 1 + i % 9, { n = "Raid " .. i }) end
		local standing, steps = GE().Standing, {}
		-- every count takes 1.5 ms of the frame's 2
		GE().Standing = function(self, key)
			Mock.world.clockMs = (Mock.world.clockMs or 0) + 1.5
			steps[GetTime()] = (steps[GetTime()] or 0) + 1
			return standing(self, key)
		end
		-- a look moves the clock by almost nothing: Jobs of azeroth-lib does not trust one that stands still
		local clock, looks = debugprofilestop, 0
		debugprofilestop = function() looks = looks + 1 return (Mock.world.clockMs or 0) + looks * 1e-4 end
		truthy(V():Open())
		size(1000)
		local dots = 0
		for _, r in ipairs(V().rows) do if V().SignedText(r) == "..." then dots = dots + 1 end end
		truthy(dots > 0, "the first frame shows the events before they are counted")
		Mock.Advance(3)
		debugprofilestop = clock
		GE().Standing = standing
		for _, r in ipairs(V().rows) do eq(V().SignedText(r), "0/40") end
		local most, frames = 0, 0
		for _, n in pairs(steps) do most, frames = math.max(most, n), frames + 1 end
		truthy(most <= 4, "in one frame: " .. most) truthy(frames >= 4, "frames: " .. frames)
	end)

	it("a page that is only looked at writes nothing, and nothing runs while it is closed", function()
		local o = come("o", OFF, 2)
		sign(BOB, o, 60)
		local put, puts, want = S().Put, 0, A().Sync.Want
		S().Put = function(...) puts = puts + 1 return put(...) end
		-- the page asks the guild for its two sets, which counts as reading. The shell draws the page more than once while the window opens (the window
		-- comes on screen, takes the content, and then the page is chosen: four times here) and says each time what is on it; only the first time is that new
		local asks, new, opened = {}, 0, A().Engine.Live.state.open
		opened.season, opened.handbook = nil, nil
		A().Sync.Want = function(_, sets)
			for _, set in ipairs(sets) do asks[set] = true end
			if A().Engine.Live.Page(sets) then new = new + 1 end
			return want(A().Sync, sets)
		end
		local function which() local out = {} for set in pairs(asks) do out[#out + 1] = set end table.sort(out) return table.concat(out, " ") end
		open() V():ShowEvent(o) settle() V():ShowList() settle()
		eq(puts, 0, "nothing is written") eq(which(), "handbook season", "these two, and no other set") eq(new, 1, "asked for once")
		open() V():ShowEvent(o) settle() V():ShowList() settle()
		A().Window:Close() open()
		eq(puts, 0, "nor at a second look") eq(which(), "handbook season") eq(new, 1, "a second look sends no new question")
		A().Window:Close()
		falsy(V().frame:IsVisible()) isNil(V().frame.ticker)
		local standing, asked = GE().Standing, 0
		GE().Standing = function(...) asked = asked + 1 return standing(...) end
		sign(EVE, o, 30)
		Mock.Advance(120)
		eq(asked, 0)
		GE().Standing = standing
		S().Put, A().Sync.Want = put, want
	end)
end)
end

---------------------------------------------------------------------------------------------------------------------
describe("your next event, and what the column You says (SPEC-30 §9.2)", function()
	before_boot(setup())

	it("the first one you come to or wait for, not a cancelled one; without one the card is not there", function()
		local a, b = come("o", OFF, 1, { n = "Cancelled raid" }), come("o", OFF, 2, { n = "Blackwing Lair" })
		local f = open()
		falsy(f.next:IsShown())
		sign(ME, a, 60) sign(ME, b, 50, { r = "t" })
		accept(with({}, with({ rev = 2, time = GetServerTime() + 1, st = "x", y = "Too few" }, { id = "E:" .. a, author = OFF, n = "Cancelled raid", c = "raid", i = 409, l = 180, m = 40, s = evening(1) })))
		settle()
		truthy(f.next:IsShown())
		eq(said(f.next.title), "Your next event: Blackwing Lair")
		local sub = said(f.next.sub)
		contains(sub, "Starts in ") contains(sub, "(tank)") contains(sub, "Coming")
		eq(row(a).state, "cancelled") eq(row(b).answer.text, "Coming")
		f.next.open:Click()
		eq(V().key, b)
	end)

	it("every answer has its word and its icon; the number on the reserve; who does not count", function()
		local function you(more, event)
			local key = come("o", OFF, 2, event)
			if event and event.m then sign(OFF, key, 300) sign(EVE, key, 200) end
			sign(ME, key, 60, more)
			V().standings[key] = GE():Standing(key)
			local a = V().Answer(V().Mine(V().standings[key]))
			return a.text .. " " .. a.icon
		end
		eq(you(), "Coming event_available") eq(you{ a = "l" }, "Late schedule") eq(you{ a = "t" }, "Tentative help") eq(you{ a = "n" }, "Not coming event_busy")
		eq(you{ a = "w" }, "Withdrawn event_busy") eq(you({}, { m = 2 }), "Reserve 1 hourglass_top") eq(you{ a = "r" }, "Reserve 1 hourglass_top")
		eq(you({}, { k = 1 }), "Does not count warning")
	end)

	it("the states: open, full, closed, started, over, cancelled, as the time goes on without a new count", function()
		local key = come("o", OFF, 1, { m = 2, x = 2 })
		sign(OFF, key, 60)
		open()
		eq(row(key).state, "open")
		sign(EVE, key, 50) settle()
		eq(row(key).state, "full") eq(V().SignedText(row(key)), "2/2")
		local counts, start = V().counts, row(key).start
		local real = A().Calendar.RealmNow
		local function at(t) A().Calendar.RealmNow = function() return t end V():Draw() for _, r in ipairs(V().All()) do if r.key == key then return r.state end end end
		eq(at(start + 60), "started") eq(at(start + 180 * 60), "over")
		A().Calendar.RealmNow = real
		eq(V().counts, counts)
		for id in pairs(V().STATES) do truthy(rawget(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord"), V().STATES[id][1]), id) end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the card (SPEC-30 §9.3)", function()
	before_boot(setup())

	it("what the event is: title, kind, state, time, place, closing, organiser, level, rank, description, handbook", function()
		truthy(S():Accept("handbook", { id = "P:raids", author = OFF, rev = 1, time = GetServerTime(), title = "Raid management", body = "Text", o = 1 }, { sender = "Officer" }) or true)
		local key = come("o", OFF, 2, { n = "Molten Core, first half", x = 2, v = 58, k = 2, d = "Bring flasks.\nBe early.", o = { "raids", "loot" } })
		local f = open(key)
		truthy(C().frame:IsShown()) falsy(f.list:IsShown())
		local info = C().frame.info
		eq(said(info.title), "Molten Core, first half") contains(said(info.kind), "Official") eq(info.state.label:GetText(), "Open")
		local facts = {}
		for i = 1, info.facts.n do facts[i] = said(info.facts[i].text) end
		local all = table.concat(facts, "\n")
		contains(all, "20:30-23:30") contains(all, "Molten Core · 40 places") contains(all, "Sign-ups close in ") contains(all, "Organiser: Officer") contains(all, "From level 58")
		contains(all, "From rank Raid lead") contains(all, "Starts in ")
		eq(said(info.text), "Bring flasks.\nBe early.")
		eq(info.links.n, 2) eq(info.links[2]:GetLabel(), "loot") falsy(info.links[2]:IsEnabled(), "a page that is not here cannot be opened")
		C().frame.back:Click()
		isNil(V().key) truthy(f.list:IsShown()) falsy(C().frame:IsShown())
	end)

	it("the sign-ups by role with their specialisation, then late, tentative, reserve, not coming, each with note and reason", function()
		local key = come("o", OFF, 2, { m = 2, r = { t = 1 } })
		sign(OFF, key, 300, { r = "h", s = 2, n = "Brings flasks" }) sign(EVE, key, 200, { a = "l", r = "m", s = 2, n = "21:00, after work" })
		sign(BOB, key, 100, { r = "r", s = 3 }) sign(ME, key, 50, { a = "t", r = "t", s = 3 })
		open(key)
		local m = C().Model(key)
		local p = C().People(m)
		eq(p.roles[1].title, "Tank") eq(#p.roles[1].people, 0) eq(p.roles[1].max, 1)
		eq(names(p.roles[2].people), "Officer") eq(p.roles[2].people[1].text, "Holy") contains(tip(p.roles[2].people[1]), "Brings flasks")
		eq(names(p.roles[3].people), "Eve") eq(p.roles[3].people[1].icon, "schedule") contains(tip(p.roles[3].people[1]), "Late")
		eq(more(m, "late").people[1].text, "21:00, after work") eq(names(more(m, "reserve").people), "1. Bob") eq(#more(m, "tentative").people, 1)
		isNil(more(m, "absent")) isNil(more(m, "apart"))
		local people = C().frame.people
		eq(said(people.count), "2/2") truthy(people.places:IsShown()) falsy(people.none:IsShown())
		local heads = {}
		for i = 1, people.heads.n do heads[i] = said(people.heads[i].text) end
		eq(table.concat(heads, ", "), "Tank, Healers, Melee, Ranged, Late (1), Tentative (1), Reserve (1)")
		eq(said(people.heads[1].n), "0/1") eq(said(people.heads[2].n), "1")
		sign(OFF, key, 0, { a = "w", r = "h", rev = 2, time = GetServerTime() + 1 }) settle()
		m = C().Model(key)
		eq(names(C().People(m).roles[4].people), "Bob", "the first of the reserve moved up") eq(more(m, "absent").people[1].text, "Withdrawn")
	end)

	it("every reason of the reserve and of what does not count is said in words (EVT-31, EVT-38)", function()
		local key = come("o", OFF, 2, { m = 3, r = { m = 1 }, v = 50 })
		sign(OFF, key, 300, { r = "m" }) sign(EVE, key, 200, { r = "m" }) sign(ME, key, 100, { a = "r" }) sign(BOB, key, 50)
		local m = C().Model(key)
		eq(more(m, "reserve").people[1].text, "No place for this role") eq(more(m, "reserve").people[2].text, "Only if needed")
		eq(more(m, "apart").title, "Does not count") eq(more(m, "apart").people[1].text, "From level 50")
		accept{ id = "L:" .. key, author = OFF, p = "1h" .. EVE:sub(8) .. " 1m+" .. ALT:sub(8) .. " 0r" .. ME:sub(8) }
		sign(EVE, key, 0, { a = "n", rev = 2, time = GetServerTime() + 1 })
		m = C().Model(key)
		local p = C().People(m)
		eq(p.roles[2].people[1].text, "No longer signed up") eq(p.roles[2].people[1].icon, "warning") eq(p.roles[3].people[1].text, "Added by hand")
		eq(more(m, "reserve").people[1].text, "Not in the line-up") eq(C().Status(m).text:match(": (.+)$"), "Number 1 on the reserve")
		accept{ id = "L:" .. key, author = OFF, rev = 2, time = GetServerTime() + 2, p = "2r" .. ME:sub(8) }
		eq(C().Status(C().Model(key)).text:match(": (.+)$"), "Your place: group 2")
	end)

	it("a cancelled event says so with the reason, who had signed up, and no form; one that goes away leaves the list", function()
		local key = come("o", OFF, 2)
		sign(EVE, key, 60)
		local e = GE():Event(key)
		accept{ id = e.id, author = OFF, rev = 2, time = GetServerTime() + 1, n = e.n, c = "raid", i = 409, l = 180, m = 40, s = e.s, st = "x", y = "Too few" }
		local f = open(key)
		local card = C().frame
		eq(card.info.state.label:GetText(), "Cancelled") contains(said(card.form.status), "This event is cancelled.") falsy(card.form.save:IsShown())
		eq(more(C().Model(key), "apart").title, "Had signed up")
		local facts = {}
		for i = 1, card.info.facts.n do facts[i] = said(card.info.facts[i].text) end
		contains(table.concat(facts, "\n"), "Reason: Too few")
		accept{ id = e.id, author = OFF, rev = 3, time = GetServerTime() + 2, del = true } settle()
		isNil(V().key) truthy(f.list:IsShown()) contains(said(f.foot), "This event is no longer here.")
	end)

	it("while the roster is not here the card says that it is loading, and shows nobody without a place", function()
		local key = come("o", OFF, 2)
		sign(EVE, key, 60)
		local standing = GE().Standing
		GE().Standing = function() return nil, "roster" end
		open(key)
		local card = C().frame
		contains(said(card.form.status), "Loading the guild's events...") eq(said(card.people.none), "Loading the guild's events...") falsy(card.form.save:IsShown()) eq(said(card.people.count), "")
		GE().Standing = standing
		V():Draw()
		eq(said(card.people.count), "1/40") truthy(card.form.save:IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the own answer (SPEC-30 §4, §9.3)", function()
	before_boot(setup())

	it("character and role are chosen already; an answer and Save write one record, and the card says You have a place", function()
		local key = come("o", OFF, 2)
		open(key)
		local form, d = C().frame.form, C().draft
		eq(d.char, ME) notNil(d.spec) isNil(d.a)
		contains(said(form.status), "No answer yet") falsy(form.save:IsEnabled()) eq(C().Blocked(C().model, d), "Choose an answer first.")
		answer("c"):Click()
		truthy(answer("c").selected) truthy(form.save:IsEnabled())
		local put, puts = S().Put, 0
		S().Put = function(...) puts = puts + 1 return put(...) end
		form.save:Click()
		S().Put = put
		eq(puts, 1)
		local rec = S():Get(SET, "S:" .. ME .. ":" .. key)
		eq(rec.a, "c") eq(rec.s .. rec.r, d.spec) isNil(rec.n)
		contains(said(form.status), "You have a place") contains(hint(), "Saved.") falsy(form.save:IsEnabled(), "nothing changed") eq(C().Blocked(C().model, C().draft), "This is already your answer.")
	end)

	it("coming, late with a note, not coming, coming again: one line in the card, at the end of the order (EVT-23, EVT-28)", function()
		local key = come("o", OFF, 2)
		open(key)
		C():Pick("c") truthy(C():Save())
		local at = S():Get(SET, "S:" .. ME .. ":" .. key).p
		Mock.Advance(60)
		C():Pick("l") C():SetNote("  after nine  ") truthy(C():Save())
		local rec = S():Get(SET, "S:" .. ME .. ":" .. key)
		eq(rec.a, "l") eq(rec.p, at, "the place is kept") eq(rec.n, "after nine")
		C():Pick("n") truthy(C():Save())
		eq(S():Get(SET, "S:" .. ME .. ":" .. key).a, "w") contains(said(C().frame.form.status), "Withdrawn") truthy(answer("n").selected)
		eq(C().Blocked(C().model, C().draft), "This is already your answer.")
		Mock.Advance(60)
		C():Pick("c") truthy(C():Save())
		truthy(S():Get(SET, "S:" .. ME .. ":" .. key).p > at)
		eq(#GE():Standing(key).places, 1)
	end)

	it("what is being written stays when the data change; the note says that the guild reads it", function()
		local key = come("o", OFF, 2)
		open(key)
		C():Pick("t") C():SetNote("maybe")
		sign(EVE, key, 10) settle()
		eq(C().draft.a, "t") eq(C().draft.n, "maybe") eq(C().frame.form.note:GetText(), "maybe") eq(said(C().frame.people.count), "1/40")
		eq(said(C().frame.form.labels[3]), "Note (the guild reads it)")
		C():SetNote("a | sign") falsy(C():Save()) contains(hint(), "The note is too long or has a sign that is not allowed.")
	end)

	it("EVT-24, EVT-25: a character that is not logged in can be chosen; with another one the page asks, and Change does it", function()
		link()
		local key = come("o", OFF, 2)
		open(key)
		eq(#C().model.chars, 2)
		C():Pick("c") truthy(C():Save())
		C():SetChar(ALT)
		eq(C().draft.a, "c", "the answer goes with the player") eq(C().draft.spec:sub(1, 1), "1", "the tree is one of the paladin's")
		contains(hint(), "Change to Alty?") eq(C().frame.form.save:GetLabel(), "Change")
		Mock.Advance(1)
		C().frame.form.save:Click()
		eq(S():Get(SET, "S:" .. ALT .. ":" .. key).a, "c")
		local gone = S():Get(SET, "S:" .. ME .. ":" .. key)
		truthy(gone == nil or gone.del) eq(#GE():Standing(key).places, 1) contains(said(C().frame.form.status), "Alty: You have a place") eq(C().frame.form.save:GetLabel(), "Save")
	end)

	it("the hints before Save: level, no place, closed, moved, closed when full", function()
		local function look(event, prepare, a)
			local key = come("o", OFF, 2, event)
			if prepare then prepare(key) end
			V():ShowEvent(key)
			local m = C().model
			C():Pick(a or "c")
			return (C().Hint(m, C().draft)), key
		end
		open()
		eq(look(), "")
		A().Roster:Member(ME).level = 30
		eq(look{ v = 58 }, "From level 58: this character will not count.") eq(look({ v = 58 }, nil, "n"), "", "not coming is always good (EVT-15)")
		-- it may be saved all the same, and the card says why it does not count
		truthy(C().Blocked(C().model, C().draft) == nil)
		eq(look{ k = 1 }, "From rank Officer: this character will not count.")
		local function two(key) sign(OFF, key, 60) sign(EVE, key, 50) end
		eq(look({ m = 2 }, two), "No place is free: you go on the reserve.") eq(look({ m = 2 }, two, "r"), "") eq(look({ m = 2, f = true }, two), "No place is free, and this event has no reserve.")
		falsy(C():Save()) contains(hint(), "No place is free, and this event has no reserve.")
		eq(look{ st = "c", z = GetServerTime() - 10 }, "Sign-ups are closed: you go to the end of the reserve.")
		eq(look({}, function(key) accept{ id = "L:" .. key, author = OFF, p = "1h" .. EVE:sub(8) } end), "The line-up is made: the organiser gives the places.")
	end)

	it("EVT-18: after a move the player is asked whether the new time is good, and Save says yes; the organiser sees who has not", function()
		local key = come("o", OFF, 2)
		sign(ME, key, 60) sign(EVE, key, 50)
		local e = GE():Event(key)
		accept{ id = e.id, author = OFF, rev = 2, time = GetServerTime() + 1, n = e.n, c = "raid", i = 409, l = 180, m = 40, s = e.s + HOUR }
		open(key)
		contains(hint(), "The time changed: is it still good?") truthy(C().frame.form.save:IsEnabled())
		local eve
		for _, p in ipairs(C().People(C().model).roles[4].people) do if p.char == EVE then eve = p end end
		lacks(tip(eve), "Has not confirmed the new time")
		C().model.canEdit = true
		for _, p in ipairs(C().People(C().model).roles[4].people) do if p.char == EVE then eve = p end end
		contains(tip(eve), "Has not confirmed the new time")
		truthy(C():Save())
		eq(S():Get(SET, "S:" .. ME .. ":" .. key).t, e.s + HOUR) lacks(hint(), "The time changed")
	end)

	it("EVT-26: MS1 of the season; MS2 when MS1's places are taken; without a declaration the class", function()
		local char = { guid = ME, classFile = "WARRIOR" }
		eq(C().Propose(char), C().Specs("WARRIOR")[1].id) isNil(C().Propose({ guid = ME, classFile = "NOBODY" }))
		local Season = A().Season
		local current, own = Season.Current, Season.Own
		Season.Current = function() return { n = 1 } end
		Season.Own = function() return { id = Season.EntryId(1, ME), n = 1, ms1 = { spec = "PROTECTION", role = "tank" }, ms2 = { spec = "FURY", role = "melee" } } end
		eq(C().Propose(char), "3t")
		eq(C().Propose(char, { roles = { t = { n = 4, max = 4 }, m = { n = 1 } } }), "2m")
		eq(C().Propose(char, { roles = { t = { n = 4, max = 4 }, m = { n = 1, max = 1 } } }), "3t", "both are full: the first choice waits")
		eq(C().Propose({ guid = ALT, classFile = "PALADIN" }), "1h", "the declaration is of another character")
		Season.Current, Season.Own = current, own
	end)

	it("the keyboard: Enter in the note saves, never before an answer is chosen", function()
		local key = come("o", OFF, 2)
		open(key)
		local edit = C().frame.form.note.edit
		eq(edit.formDefault, C().frame.form.save)
		Mock.RunScript(edit, "OnEnterPressed")
		isNil(S():Get(SET, "S:" .. ME .. ":" .. key))
		C():Pick("c") Mock.Advance(1)
		Mock.RunScript(edit, "OnEnterPressed")
		eq(S():Get(SET, "S:" .. ME .. ":" .. key).a, "c")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the three commands of docs/checklists/M32-guild-events.md", function()
	before_boot(setup{ features = { season = true, raid = true, schedule = false } })

	it("switch the page on for the session, make an event and cancel it", function()
		local text = assert(Mock.ReadDoc("checklists/M32-guild-events.md"))
		local n = 0
		for command in text:gmatch("\n/run ([^\n]+)") do
			n = n + 1
			truthy(#command < 250, "the chat takes 255 characters")
			assert(loadstring((command:gsub("\r", ""))))()
			Mock.Advance(2)
			if n == 2 then
				open()
				eq(titles(V().rows), "Test run") eq(V().SignedText(V().rows[1]), "0/5") eq(V().rows[1].own, true)
			end
		end
		eq(n, 3) eq(V().rows[1].state, "cancelled")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the narrow panel of the guild window", function()
	before_boot(setup{ narrow = true, where = "top" })

	it("the table keeps type, event, when, signed up, you and state; the card shows Event or Sign-ups, and the answer always", function()
		local key = come("o", OFF, 2, { d = "Bring flasks." })
		sign(EVE, key, 60)
		Mock.communities.Open()
		A().GuildTab:ShowPanel()
		truthy(Shell():Select("schedule"))
		eq(Shell().content.mode, "tab")
		size(420, 420) settle()
		local f = V().frame
		eq(f.form, "few")
		local ids = {}
		for i, c in ipairs(f.table.columns) do ids[i] = c.id end
		eq(table.concat(ids, " "), "type title when signed you state")
		f.table:VisibleRows()[1]:Click()
		eq(V().key, key)
		local card = C().frame
		truthy(card.parts:IsShown()) truthy(card.info:IsShown()) falsy(card.people:IsShown()) truthy(card.form:IsShown())
		card.parts.buttons.people:Click()
		falsy(card.info:IsShown()) truthy(card.people:IsShown()) truthy(card.form.save:IsShown())
		-- nothing of the form runs out of its card, in the narrowest panel too
		for _, w in ipairs({ 420, 340 }) do
			size(w, 420)
			local form = card.form
			local high = form:GetHeight()
			truthy(high < 300, "the form leaves room for the card: " .. high)
			for _, b in ipairs(form.answers) do
				local _, _, _, x, y = b:GetPoint(1)
				truthy(x + b:GetWidth() <= w - 16, b.answer .. " at " .. x) truthy(-y + 32 <= high)
			end
		end
		size(1000)
		eq(#Mock.errors, 0)
	end)
end)
