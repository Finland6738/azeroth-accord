-- To-do and reminders (M19.14; SPEC-23 §2.11; SPEC-10 Q186, Q190, Q191, Q201). Its done-when: a task ticked on one
-- character shows ticked on another; a character with full bags gives one reminder. Also: the notice on a task's day;
-- the caps; each reminder once per occurrence; the Settings switch; without a guild a chat line; hidden and deleted
-- characters; the page; nothing is sent; the demo; the switch.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Characters end
local function T() return AzerothAccord.Todo end
local function V() return AzerothAccord.TodoView end
local function saved() return AzerothAccord.Config.db.personal.todo end

local ME, ALT = "Player-1-0000A001", "Player-1-0000B002"
local HOUR, DAY = 3600, 86400

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
		{ name = "Grom", rank = 4, guid = ALT, level = 60, class = "WARRIOR" },
	} }
end

-- A backpack of 16 slots with `free` empty ones.
local function bags(free)
	local list = {}
	for i = 1, 16 - free do list[i] = { 2589, 1 } end
	Mock.containers.Set(0, list)
end

local function setup(features, noGuild)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		if not noGuild then guild() end
		bags(10)
	end
end

local function login() Mock.Advance(40) end

local function as(guid, name, away, free)
	Mock.Relog(away or 60, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = guid, name, 60
		Mock.player.classFile, Mock.player.classId = guid == ME and "PALADIN" or "WARRIOR", guid == ME and 2 or 1
		guild()
		bags(free or 10)
	end)
	login()
end

local KINDS = { todo = true, bags = true, idle = true, mail = true, lockout = true }
local function notices(kind)
	local out = {}
	for _, e in ipairs(A().Notify:Entries()) do
		if e.module == "personal" and KINDS[e.kind] and (not kind or e.kind == kind) then out[#out + 1] = A().Notify.Text(e) end
	end
	return out
end

local function afterLogin() Mock.Advance(A().Notify.LOGIN_MAX + 10) end
local function today() return AzerothAccord.Compat.ServerDay() end
local function later(n) return AzerothAccord.Social.AddDays(today(), n) end
local function text(day) return ("%04d-%02d-%02d"):format(math.floor(day / 10000), math.floor(day / 100) % 100, day % 100) end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.14", function()
	before_boot(setup())

	it("shows a task ticked on one character as ticked on another", function()
		login()
		local mine = T():Add({ text = "Buy arrows", char = ME })
		local all = T():Add({ text = "Sign up for the raid" })
		truthy(mine and all)
		as(ALT, "Grom")
		eq(#T():List(), 2, "the other character sees the whole list")
		truthy(V():Open("tasks"))
		Mock.Advance(1)
		V():Tick(all.id)
		eq(#V().rows, 1, "a ticked task leaves the open ones")
		as(ME, "Aria")
		notNil(T():Get(all.id).done, "ticked here too")
		isNil(T():Get(mine.id).done)
		truthy(V():Open("tasks"))
		V():ShowDone(true)
		Mock.Advance(1)
		eq(#V().rows, 2)
		eq(V().rows[2].id, all.id, "the done one last")
		truthy(V().frame.table.rows[2].tick.mark:IsShown(), "its box is ticked")
		falsy(V().frame.table.rows[1].tick.mark:IsShown())
		local box, K = V().frame.table.rows[1].tick, A().Widgets.CHECK_CHIP
		eq(box:GetWidth(), K.box, "the box and the tick of every checkbox"); eq(box.mark:GetWidth(), K.tick)
		-- the box unticks
		V().frame.table.rows[2].tick:Click()
		isNil(T():Get(all.id).done)
	end)

	it("gives one reminder for full bags, not a second one, until they were emptied", function()
		login()
		afterLogin()
		eq(#notices("bags"), 0, "ten free slots")
		Mock.chat.ClearSent()
		bags(4)
		Mock.containers.Changed()
		Mock.Advance(10)
		deepEq(notices("bags"), { "Aria: bags almost full (4 free)" })
		local entry
		for _, e in ipairs(A().Notify:Entries()) do if e.kind == "bags" then entry = e end end
		A().Notify:MarkRead(entry)
		bags(0)
		Mock.containers.Changed()
		Mock.Advance(10 * 60)
		as(ME, "Aria", 60, 0)
		afterLogin()
		eq(#notices("bags"), 1, "the same full bags are said once, after a new login too")
		-- emptied and full again the same day: still once a day (Q201)
		bags(10); Mock.containers.Changed(); Mock.Advance(10)
		bags(1); Mock.containers.Changed(); Mock.Advance(10)
		eq(#notices("bags"), 1)
		-- a new occurrence another day
		bags(10); Mock.containers.Changed(); Mock.Advance(10)
		Mock.Advance(DAY)
		bags(2); Mock.containers.Changed(); Mock.Advance(10)
		eq(#notices("bags"), 2)
		eq(#Mock.chat.sent, 0, "nothing sent by the reminders")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the tasks", function()
	before_boot(setup())

	it("refuses an empty or long text, a bad or past date, an unknown character, and the 201st task", function()
		login()
		local function why(f) local e, w = T():Add(f) isNil(e) return w end
		eq(why({ text = "   " }), "empty")
		eq(why({ text = string.rep("x", 121) }), "long")
		eq(why({ text = "a", due = "tomorrow" }), "date")
		eq(why({ text = "a", due = "2026-02-31" }), "date")
		eq(why({ text = "a", due = text(later(-1)) }), "past")
		eq(why({ text = "a", char = "Player-1-0000FFFF" }), "char")
		truthy(T():Add({ text = string.rep("x", 120), due = text(today()) }))
		for i = 2, 200 do truthy(T():Add({ text = "task " .. i }), i) end
		eq(why({ text = "one too many" }), "full")
		eq(#T():List(), 200)
		-- the form says why
		truthy(V():OpenForm({}))
		V():SetField("text", "one too many")
		local ok, reason = V():Save()
		falsy(ok); eq(reason, "full")
		contains(V().frame.formError:GetText(), "200")
	end)

	it("keeps a ticked task 30 days, edits and removes, the soonest date first", function()
		login()
		local a = T():Add({ text = "later", due = text(later(5)) })
		local b = T():Add({ text = "sooner", due = text(later(1)) })
		local c = T():Add({ text = "undated" })
		local ids = {}
		for i, e in ipairs(T():List()) do ids[i] = e.id end
		deepEq(ids, { b.id, a.id, c.id })
		truthy(T():Edit(c.id, { text = "  now   dated ", due = text(today()), char = ME }))
		eq(T():Get(c.id).t, "now dated"); eq(T():Get(c.id).char, "Aria")
		T():SetDone(a.id, true)
		Mock.Advance(29 * DAY)
		eq(#T():List({ done = true }), 3)
		Mock.Advance(2 * DAY)
		eq(#T():List({ done = true }), 2)
		T():Tidy()
		isNil(saved().list[a.id])
		-- remove asks twice
		truthy(V():Open("tasks"))
		V():Select(b.id)
		eq(V():PressRemove(), "armed")
		truthy(V():PressRemove())
		eq(#T():List(), 1)
	end)

	it("gives one notice on the task's day, not before, not for a ticked one, and never twice", function()
		login()
		afterLogin()
		Mock.chat.ClearSent()
		T():Add({ text = "Repair |cffff0000now", due = text(later(1)) })
		local done = T():Add({ text = "done already", due = text(later(1)), char = ME })
		T():SetDone(done.id, true)
		T():Add({ text = "someday" })
		Mock.Advance(10 * 60)
		eq(#notices("todo"), 0)
		Mock.Advance(DAY)
		deepEq(notices("todo"), { "To do today: Repair ||cffff0000now" })
		A().Notify:MarkAllRead()
		Mock.Advance(2 * HOUR)
		eq(#notices("todo"), 1)
		eq(#Mock.chat.sent, 0)
	end)

	it("names the character of a dated task", function()
		login()
		afterLogin()
		T():Add({ text = "Learn the recipe", due = text(today()), char = ME })
		Mock.Advance(70)
		deepEq(notices("todo"), { "To do today on Aria: Learn the recipe" })
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the reminders", function()
	before_boot(setup())

	local function alt(parts)
		local chars = A().Config.db.personal.chars
		chars[ALT] = { name = "Grom", realm = AzerothAccord.Compat.Player.RealmKey(), classFile = "WARRIOR",
			seen = GetServerTime(), parts = parts }
		return chars[ALT]
	end

	it("reminds of mail with only gold about to go (#453)", function()
		login()
		afterLogin()
		local t = GetServerTime()
		local e = alt({})
		local inv = A().Inventory.Root(true)
		inv[e.realm] = inv[e.realm] or {}
		inv[e.realm][ALT] = { mail = {}, mailMoney = { { c = 10000, x = t + 2 * DAY + 100 } }, mailAt = t }
		local kinds = {}
		for i, r in ipairs(T():Reminders()) do kinds[i] = r.kind end
		deepEq(kinds, { "mail" })
		Mock.Advance(70)
		deepEq(notices("mail"), { "Mail of Grom returns or is deleted in 2 days" })
	end)

	it("says a character away for 30 days, mail within 3 days and a raid lockout within a day, once each", function()
		login()
		afterLogin()
		local t = GetServerTime()
		local e = alt({ saved = { at = t, list = {
			{ n = "Molten Core", d = "40 Player", raid = true, r = t + 20 * HOUR, k = 6, t = 10 },
			{ n = "Onyxia's Lair", raid = true, r = t + 20 * HOUR, k = 1, t = 1 },          -- no boss alive
			{ n = "Zul'Gurub", raid = true, r = t + 3 * DAY, k = 0, t = 10 },               -- not soon
			{ n = "Stratholme", r = t + 5 * HOUR, k = 0, t = 4 },                           -- no raid
		} } })
		e.seen = t - 31 * DAY
		local inv = A().Inventory.Root(true)
		local realm = e.realm
		inv[realm] = inv[realm] or {}
		inv[realm][ALT] = { mail = { { i = 2589, n = 1, x = t + 2 * DAY + 100 }, { i = 2592, n = 1, x = t + 20 * DAY } },
			mailAt = t }
		local kinds = {}
		for i, r in ipairs(T():Reminders()) do kinds[i] = r.kind end
		deepEq(kinds, { "lockout", "mail", "idle" })
		Mock.Advance(70)
		deepEq(notices("idle"), { "Grom has not logged in for 31 days" })
		deepEq(notices("mail"), { "Mail of Grom returns or is deleted in 2 days" })
		deepEq(notices("lockout"), { "Molten Core of Grom resets in 20 h (6/10 bosses)" })
		A().Notify:MarkAllRead()
		-- a later read of the same mail and lockout, a few seconds apart, is the same occurrence
		inv[realm][ALT].mail[1].x = t + 2 * DAY + 160
		e.parts.saved.list[1].r = t + 20 * HOUR + 40
		Mock.Advance(10 * 60)
		eq(#notices(), 3)
		-- a new mail that goes earlier is a new one
		table.insert(inv[realm][ALT].mail, { i = 2589, n = 1, x = GetServerTime() + 5 * HOUR })
		Mock.Advance(70)
		eq(#notices("mail"), 2)
	end)

	it("gives none for a hidden character, and forgets a deleted one with its tasks", function()
		login()
		afterLogin()
		local e = alt({ slots = { at = GetServerTime(), free = 0, total = 16 } })
		e.hidden = true
		T():Add({ text = "hidden's", char = ALT, due = text(today()) })
		T():Add({ text = "the account's" })
		Mock.Advance(70)
		eq(#T():Reminders(), 0)
		eq(#notices(), 0)
		eq(#T():List(), 2, "the tasks stay listed")
		R():Hide(ALT, false)
		Mock.Advance(70)
		eq(#notices("bags"), 1); eq(#notices("todo"), 1)
		truthy(saved().told[ALT])
		truthy(R():Delete(ALT))
		isNil(saved().told[ALT])
		eq(#T():List(), 1)
		eq(T():List()[1].t, "the account's")
	end)

	it("waits while its kind is off in the Settings, and the page lists it all the same", function()
		login()
		afterLogin()
		A().SettingsModel.SetKind("personal", "bags", false)
		bags(1); Mock.containers.Changed(); Mock.Advance(70)
		eq(#notices("bags"), 0)
		truthy(V():Open("reminders"))
		Mock.Advance(1)
		eq(#V().rows, 1)
		contains(V().ReminderLine(V().rows[1]), "bags almost full (1 free)")
		truthy(V().frame.reminders:IsShown()); falsy(V().frame.table:IsShown()); falsy(V().frame.add:IsShown())
		A().SettingsModel.SetKind("personal", "bags", true)
		Mock.Advance(70)
		eq(#notices("bags"), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("without a guild", function()
	before_boot(setup(nil, true))

	it("says a task and a reminder as chat lines only, once", function()
		login()
		T():Add({ text = "Fish", due = text(today()) })
		Mock.chat.ClearSent()
		bags(2); Mock.containers.Changed()
		Mock.Advance(5 * 60)
		local out = table.concat(Mock.PlainOutput(), "\n")
		local function times(s) local n, at = 0, 1 while true do local a, b = out:find(s, at, true) if not a then return n end n, at = n + 1, b + 1 end end
		eq(times("To do today: Fish"), 1)
		eq(times("Aria: bags almost full (2 free)"), 1)
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("nothing leaves this computer", function()
	before_boot(setup())

	it("sends nothing and writes no record; only the backup text has it", function()
		login()
		afterLogin()
		local S = A().Store
		local before = {}
		for set in pairs(S.SETS) do
			local n = 0
			for _ in pairs(S:Records(set)) do n = n + 1 end
			before[set] = n
		end
		Mock.chat.ClearSent()
		T():Add({ text = "a very private errand", due = text(today()) })
		bags(0); Mock.containers.Changed()
		truthy(V():Open())
		Mock.Advance(600)
		eq(#Mock.chat.sent, 0, "no message at all")
		for set, n in pairs(before) do
			local m = 0
			for _ in pairs(S:Records(set)) do m = m + 1 end
			eq(m, n, "no record written in " .. set)
		end
		local function holds(v, seen)
			if type(v) == "string" then return v:find("a very private errand", 1, true) ~= nil end
			if type(v) ~= "table" or seen[v] then return false end
			seen[v] = true
			for k, x in pairs(v) do if holds(k, seen) or holds(x, seen) then return true end end
			return false
		end
		-- the personal backup carries the task (#523), in its own part only
		local content = A().Backup:Content()
		truthy(holds(content.personal.todo, {}))
		content.personal = nil
		falsy(holds(content, {}), "nowhere else in the backup")
		eq(#Mock.chat.sent, 0)
		falsy(table.concat(T():DebugLines()):find("errand", 1, true), "counts only")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch off", function()
	before_boot(setup({ personal = false }))

	it("reads, writes and tells nothing", function()
		login()
		local e, why = T():Add({ text = "x" })
		isNil(e); eq(why, "off")
		eq(#T():Reminders(), 0); eq(T():Notices(), 0)
		isNil(saved())
		falsy(V():Open())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("in the demo", function()
	before_boot(setup())

	it("shows invented tasks and reminders and changes nothing", function()
		login()
		truthy(A().Demo:Enter())
		truthy(V():Open("tasks"))
		Mock.Advance(1)
		truthy(#V().rows >= 3)
		falsy(V().frame.add:IsShown())
		falsy(V():Tick(V().rows[1].id))
		local e, why = T():Add({ text = "x" })
		isNil(e); eq(why, "demo")
		V():SetMode("reminders")
		Mock.Advance(1)
		eq(#V().rows, 4)
		Mock.Advance(120)
		eq(#notices(), 0)
		truthy(A().Demo:Exit())
		isNil(saved() and next(saved().list))
		eq(#Mock.errors, 0)
	end)
end)
