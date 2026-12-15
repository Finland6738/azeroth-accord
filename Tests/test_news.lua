-- The board of announcements (M14.2; SPEC-18 §3; SPEC-10 Q57, Q62): only the chosen writers post, also against a forged
-- client; an expired announcement disappears by itself; withdrawn and removed ones stay gone; three pinned; new, read
-- and updated; one notice; the page and its windows; What I share, /accord debug and the demo; the switch "bulletin";
-- the summary `bt`, between clients and with an older client, the BHELLO of a large guild and the traffic.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function N() return AzerothAccord.News end
local function V() return AzerothAccord.NewsView end

local ME = "Player-1-0000A001"
local OFF, BOB, ANN, ALT = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000A77", "Player-1-00000A17"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [ANN] = "Ann", [ALT] = "Alt" }
local DAY, HOUR = 86400, 3600
local RANKS = { [0] = "Guild Master", "Officer", "Veteran", "Member", "Initiate" }

-- Ranks: 1 officer, 2 Veteran (Ann), 3 Member (Bob).
local function setup(myRank, features, ranks)
	return function(M)
		M.features = features or { bulletin = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 1, ranks = ranks or RANKS, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Ann", rank = 2, guid = ANN, level = 50, class = "DRUID", online = true },
			{ name = "Alt", rank = 4, guid = ALT, level = 10, class = "ROGUE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function dayOf(t) return A().Timeline.DayOf(t) end
local function must(rec, why) truthy(rec, tostring(why)) return rec end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local function post(author, n, fields)
	local r = { id = "N:" .. author .. ":" .. (n or 1), author = author, rev = 1, time = now(), title = "Title " .. (n or 1),
		body = "Text", ["until"] = dayOf(now() + 14 * DAY), created = now(), state = "open" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function writers(author, ranks, rev)
	return { id = "W", author = author, rev = rev or 1, time = now(), r = ranks }
end

local function removal(author, postId, why)
	return { id = "X:" .. postId, author = author, rev = 1, time = now(), why = why }
end

local function accept(rec, sender) return S():Accept("news", rec, { sender = NAME[sender or rec.author], dist = "GUILD" }) end

local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end

local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

local function ids(list)
	local out = {}
	for i, r in ipairs(list or N():List()) do out[i] = r.id end
	return out
end

local function titles(list)
	local out = {}
	for i, r in ipairs(list or N():List()) do out[i] = r.title end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("who writes the board (NEWS-01, NEWS-04)", function()
	before_boot(setup(3))

	it("takes an announcement from an officer, and none from a member, also a forged one (criterion)", function()
		taken(post(OFF, 1))
		refused(post(BOB, 1), BOB, "authority")
		refused(post(ANN, 1), ANN, "authority")
		refused(post(OFF, 2), BOB, "relay")                          -- in an officer's name
		refused(post(OFF, 3, { author = BOB }), BOB, "authority")    -- an officer's id, his own record
		eq(S():Count("news"), 1)
		eq(select(2, N():Post({ title = "Mine" })), "authority")
		falsy(N().CanWrite())
	end)

	it("takes what an officer relays, also of an author that lost the rank", function()
		if Mock.engine then   -- who carries proves nothing: an officer's computer has to confirm it (SPEC-29 §10.4, Tests/test_engine_authority.lua)
			refused(post(BOB, 1), OFF, "authority")
			return
		end
		taken(post(BOB, 1), OFF)
		refused(post(BOB, 1, { rev = 2, title = "Again" }), BOB, "authority")
	end)

	it("lets a chosen rank post, only while the rank keeps its name (criterion)", function()
		refused(writers(BOB, { { i = 3, n = "Member" } }), BOB, "authority")
		refused(removal(BOB, "N:" .. OFF .. ":1"), BOB, "authority")
		taken(writers(OFF, { { i = 2, n = "Veteran" } }))
		truthy(N().IsWriter({ rankIndex = 2 }))
		falsy(N().IsWriter({ rankIndex = 3 }))
		taken(post(ANN, 1))
		refused(post(BOB, 1), BOB, "authority")
		taken(writers(OFF, { { i = 2, n = "Old name" } }, 2))
		falsy(N().IsWriter({ rankIndex = 2 }))
		refused(post(ANN, 2), ANN, "authority")
	end)

	it("lets this character post once its rank is chosen, and never choose the writers", function()
		taken(writers(OFF, { { i = 3, n = "Member" } }))
		truthy(N().CanWrite())
		local rec = must(N():Post({ title = "Hello" }))
		eq(rec.id, "N:" .. ME .. ":1")
		eq(select(2, N():SetWriters({ 3 })), "authority")
		eq(select(2, N():Remove(rec.id)), "authority")
	end)

	it("refuses a record of the wrong shape (NEWS-02)", function()
		local function bad(fields) refused(post(OFF, 5, fields), OFF, "owner") end
		bad({ id = "N:" .. BOB .. ":1" })
		bad({ id = "N:" .. OFF .. ":0" })
		bad({ title = "" })
		bad({ title = ("t"):rep(61) })
		bad({ title = "a|b" })
		bad({ body = ("b"):rep(601) })
		bad({ body = ("a\n"):rep(12) .. "b" })
		bad({ body = "a|r" })
		bad({ body = "a\tb" })
		bad({ pin = false })
		bad({ state = "done" })
		bad({ extra = 1 })
		bad({ created = now() + 100 })
		bad({ ["until"] = dayOf(now() + 61 * DAY) })
		bad({ ["until"] = dayOf(now() - DAY), created = now() - 3 * DAY })
		bad({ edited = now() + 10 })
		refused(writers(OFF, { { i = 12, n = "x" } }), OFF, "owner")
		refused(removal(OFF, "N:" .. OFF .. ":1", ("w"):rep(81)), OFF, "owner")
		refused(removal(OFF, "nothing"), OFF, "owner")
		taken(post(OFF, 5, { body = ("a\n"):rep(11) .. "b", pin = true, ["until"] = dayOf(now() + 60 * DAY) }))
	end)

	it("keeps an announcement at its size limit with every field full", function()
		local rec = post(OFF, 999999999, { title = ("t"):rep(60), body = ("b"):rep(600), pin = true, edited = now(), rev = 100000 })
		truthy(A().Config.EstimateSize(rec) <= 1024, A().Config.EstimateSize(rec))
		local ranks = {}
		for i = 1, 9 do ranks[i] = { i = i, n = ("r"):rep(32) } end
		truthy(A().Config.EstimateSize(writers(OFF, ranks)) <= N().WRITERS_BYTES, A().Config.EstimateSize(writers(OFF, ranks)))
		local x = removal(OFF, rec.id, ("w"):rep(80))
		truthy(A().Config.EstimateSize(x) <= N().REMOVAL_BYTES, A().Config.EstimateSize(x))
	end)

	it("never changes when it was written, nor opens a withdrawn one again (NEWS-03)", function()
		local first = post(OFF, 1)
		taken(first)
		refused(post(OFF, 1, { rev = 2, created = first.created - 60 }), OFF, "locked")
		taken(post(OFF, 1, { rev = 2, state = "withdrawn", created = first.created }))
		refused(post(OFF, 1, { rev = 3, created = first.created }), OFF, "locked")
		eq(#N():List(), 0)
		eq(select(2, accept(first)), "older")   -- an old copy does not bring it back
		eq(#N():List(), 0)
	end)

	it("takes at most 20 revisions an hour from an author (NEWS-05)", function()
		for i = 1, 20 do taken(post(OFF, i)) end
		refused(post(OFF, 21), OFF, "rate")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the end of an announcement (SPEC-18 §3.4)", function()
	before_boot(setup(1))

	it("disappears the day after its end, by itself, and its record later (criterion)", function()
		local rec = must(N():Post({ title = "Short", days = 1 }))
		taken(post(OFF, 1, { ["until"] = dayOf(now()) }))
		eq(#N():List(), 2)
		Mock.StepClock(DAY + 1)
		deepEq(titles(), { "Short" })
		eq(N():List()[1].daysLeft, 0)
		Mock.StepClock(DAY + 1)
		eq(#N():List(), 0)
		eq(N():NewCount(), 0)
		eq(S():Get("news", rec.id).state, "open", "nothing was written")
		Mock.StepClock(8 * DAY + 1)
		S():Prune()
		eq(S():Count("news"), 0)
		rec.rev = 2
		refused(rec, OFF, "expired")
		eq(S():Count("news"), 0)
	end)

	it("holds 14 days by default and at most 60, counted from when it was written", function()
		eq(select(2, N():Post({ title = "x", days = 0 })), "days")
		eq(select(2, N():Post({ title = "x", days = 61 })), "days")
		local rec = must(N():Post({ title = "x" }))
		eq(rec["until"], dayOf(now() + 14 * DAY))
		Mock.StepClock(10 * DAY + 1)
		eq(select(2, N():Edit(rec.id, { days = 51 })), "days")
		eq(must(N():Edit(rec.id, { days = 50 }))["until"], dayOf(rec.created + 60 * DAY))
	end)

	it("keeps a withdrawn one hidden until its end passed, so it cannot come back", function()
		local rec = S().Copy(must(N():Post({ title = "x", days = 20 })))
		must(N():Withdraw(rec.id))
		eq(#N():List(), 0)
		Mock.StepClock(10 * DAY + 1)
		S():Prune()
		eq(S():Count("news"), 1)
		eq(select(2, accept(rec, OFF)), Mock.engine and "locked" or "older")   -- the engine has no order of numbers: the state says it
		Mock.StepClock(18 * DAY + 1)
		S():Prune()
		eq(S():Count("news"), 0)
		eq(select(2, accept(rec, OFF)), "expired")
	end)

	it("keeps the choice of the writers, and a removal 70 days", function()
		must(N():SetWriters({ 2 }))
		taken(removal(OFF, "N:" .. BOB .. ":1"))
		Mock.StepClock(69 * DAY + 1)
		S():Prune()
		eq(S():Count("news"), 2)
		Mock.StepClock(2 * DAY + 1)
		S():Prune()
		eq(S():Count("news"), 1)
		truthy(S():Get("news", "W"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an officer's removal (NEWS-04)", function()
	before_boot(setup(3))

	it("hides the announcement from a member, also when it arrives first", function()
		taken(removal(OFF, "N:" .. OFF .. ":2", "Wrong day"))
		taken(post(OFF, 1))
		taken(post(OFF, 2))
		deepEq(titles(), { "Title 1" })
		taken(removal(OFF, "N:" .. OFF .. ":1"))
		eq(#N():List(), 0)
		eq(N():NewCount(), 0)
	end)

	it("shows its author that it was removed, and why", function()
		taken(writers(OFF, { { i = 3, n = "Member" } }))
		local rec = must(N():Post({ title = "Mine" }))
		taken(removal(OFF, rec.id, "Wrong day"))
		local row = N():List()[1]
		truthy(row.removed)
		eq(row.why, "Wrong day")
		falsy(row.canEdit)
		falsy(row.canWithdraw)
		eq(select(2, N():Edit(rec.id, { title = "Again" })), "authority")
		eq(N():OpenCount(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the list", function()
	before_boot(setup(1))

	it("keeps three pinned on top in every order, the newest of them", function()
		for i = 1, 6 do
			taken(post(OFF, i, { created = now() - (10 - i) * HOUR, pin = i <= 4 or nil, ["until"] = dayOf(now() + (20 - i) * DAY) }))
		end
		deepEq(titles(), { "Title 4", "Title 3", "Title 2", "Title 6", "Title 5", "Title 1" })
		deepEq(titles(N():List({ desc = true })), { "Title 2", "Title 3", "Title 4", "Title 1", "Title 5", "Title 6" })
		deepEq(titles(N():List({ sort = "expires" })), { "Title 4", "Title 3", "Title 2", "Title 6", "Title 5", "Title 1" })
	end)

	it("shows 30 at most, and searches title, text and author", function()
		for i = 1, 20 do taken(post(OFF, i, { created = now() - i * 60 })) end
		if Mock.engine then taken(writers(OFF, { { i = 2, n = "Veteran" } })) end   -- so that Ann may write: a relay alone proves nothing there
		for i = 1, 15 do taken(post(ANN, i, { created = now() - i * HOUR }), OFF) end
		eq(#N():List(), 30)
		eq(#N():List({ search = "ann" }), 10)
		eq(#N():List({ search = "title 20" }), 1)
		eq(#N():List({ search = "text", sort = "author" }), 30)
		eq(N():List({ sort = "author" })[1].name, "Ann")
	end)

	it("allows ten open announcements of an account", function()
		for i = 1, 10 do must(N():Post({ title = "n" .. i })) end
		eq(select(2, N():Post({ title = "one more" })), "limit")
		must(N():Withdraw("N:" .. ME .. ":1"))
		eq(must(N():Post({ title = "one more" })).id, "N:" .. ME .. ":11")
	end)

	it("limits the own revisions in an hour, and cleans what is written", function()
		local rec = must(N():Post({ title = "  a|b\n c ", body = "\r\n one |r\t\r\ntwo  \r\n\r\n" }))
		eq(rec.title, "a b c")
		eq(rec.body, "one  r\ntwo")
		eq(select(2, N():Post({ title = " " })), "title")
		eq(select(2, N():Post({ title = "x", body = ("a\n"):rep(13) .. "b" })), "lines")
		eq(select(2, N():Post({ title = "x", body = ("b"):rep(601) })), "body")
		for _ = 1, 19 do must(N():Edit(rec.id, { title = "again" })) end
		eq(select(2, N():Edit(rec.id, { title = "too much" })), "rate")
		Mock.Advance(HOUR + 1)
		local edited = must(N():Edit(rec.id, { body = "new", pin = true }))
		eq(edited.created, rec.created)
		eq(edited.edited, edited.time)
		eq(edited.pin, true)
		isNil(must(N():Edit(rec.id, { pin = false })).pin)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("new, read and the notice (SPEC-18 §3.5)", function()
	before_boot(setup(3))

	it("marks what was not read, also after an edit; the own and the old ones count as read", function()
		local created = now()
		taken(post(OFF, 1, { created = created }))
		taken(post(OFF, 2, { created = now() - 8 * DAY }))
		eq(N():NewCount(), 1)
		eq(N():Get("N:" .. OFF .. ":1").state, "new")
		truthy(N():MarkRead("N:" .. OFF .. ":1"))
		eq(N():NewCount(), 0)
		taken(post(OFF, 1, { rev = 2, created = created, title = "Changed" }))
		eq(N():Get("N:" .. OFF .. ":1").state, "updated")
		eq(N():MarkAllRead(), 1)
		eq(N():NewCount(), 0)
		taken(writers(OFF, { { i = 3, n = "Member" } }))
		must(N():Post({ title = "Mine" }))
		eq(N():NewCount(), 0)
	end)

	local function notices()
		local out = {}
		for _, e in ipairs(A().Notify:Entries()) do if e.module == "news" then out[#out + 1] = e end end
		return out
	end

	it("tells of a new announcement once", function()
		local created = now()
		taken(post(OFF, 1, { created = created }))
		Mock.Advance(5)
		eq(#notices(), 1)
		contains(A().Notify.Text(notices()[1]), "New announcement from Officer: Title 1")
		taken(post(OFF, 1, { rev = 2, created = created, title = "Changed" }))
		Mock.Advance(5)
		N():Notices()
		eq(#notices(), 1)
		eq(notices()[1].view, "news")
	end)
end)

describe("the notice without the Action Center", function()
	before_boot(setup(3, { bulletin = true, actions = false }))

	it("is one chat line", function()
		taken(post(OFF, 1))
		Mock.Advance(5)
		N():Notices()
		local _, times = printed():gsub("New announcement from Officer: Title 1", "")
		eq(times, 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Announcements page", function()
	before_boot(setup(1))

	local function page()
		truthy(V():Open())
		return V().frame
	end

	local function shown(f)
		local out = {}
		for _, c in ipairs(f.cards) do if c:IsShown() then out[#out + 1] = c end end
		return out
	end

	it("is a page of Home, with the command and the badge", function()
		taken(post(OFF, 1))
		Mock.Slash("/accord news")
		eq(A().Shell.content.dest, "home")
		local keys = {}
		for i, p in ipairs(A().Shell:PageList("home")) do keys[i] = p.key end
		deepEq(keys, { "actions:inbox", "actions:notices", "news", "motd" })
		eq(A().Shell.BadgeText(A().Shell.views.news), "1")
		Mock.Slash("/accord help")
		contains(printed(), "/accord news")
		eq(#Mock.errors, 0)
	end)

	it("says when there is nothing, with the one button for a writer", function()
		local f = page()
		truthy(f.empty:IsShown())
		contains(f.empty:GetText(), "No announcements yet.")
		truthy(f.new:IsShown())
		truthy(f.writers:IsShown())
		falsy(f.markAll:IsShown())
		eq(#shown(f), 0)
		eq(#Mock.errors, 0)
	end)

	it("posts from the window, edits, and withdraws on the second click", function()
		local f = page()
		f.new:Click()
		local d = V().dialog
		truthy(d:IsShown())
		eq(select(2, V():Place()), "title")
		contains(said(d.status), "title")
		d.titleBox:SetText("Raid night")
		d.edit:SetText("At 20:45")
		d.pin:SetOn(true)
		d.ends:Select("7")
		local rec = must(V():Place())
		falsy(d:IsShown())
		eq(rec.pin, true)
		eq(rec["until"], dayOf(now() + 7 * DAY))
		local card = shown(f)[1]
		contains(card.title:GetText(), "Raid night")
		contains(card.meta:GetText(), "Expires in 7 days")
		contains(card.body:GetText(), "At 20:45")
		truthy(card.pin:IsShown())
		falsy(card.badge:IsShown())
		card.edit:Click()
		eq(d.ends:Active(), "other")
		eq(d.days:GetText(), "7")
		d.titleBox:SetText("Raid night moved")
		local second = must(V():Place())
		eq(second["until"], rec["until"])
		card.withdraw:Click()
		eq(card.withdraw:GetLabel(), "Confirm")
		card.withdraw:Click()
		eq(S():Get("news", rec.id).state, "withdrawn")
		eq(#shown(f), 0)
		eq(#Mock.errors, 0)
	end)

	it("lets an officer remove another's announcement, with a reason", function()
		taken(post(OFF, 1))
		local f = page()
		local card = shown(f)[1]
		falsy(card.edit:IsShown())
		falsy(card.withdraw:IsShown())
		card.remove:Click()
		local d = V().removeDialog
		truthy(d:IsShown())
		d.why:SetText("Wrong day")
		must(V():ConfirmRemove())
		falsy(d:IsShown())
		eq(S():Get("news", "X:N:" .. OFF .. ":1").why, "Wrong day")
		card = shown(f)[1]
		contains(said(card.note), "Wrong day")
		falsy(card.remove:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("chooses the ranks that post, from Who can post", function()
		local f = page()
		local items = V():ShowWriters(f.writers)
		local by = {}
		for _, item in ipairs(items) do if item.rank then by[item.text] = item end end
		truthy(by.Veteran)
		isNil(by.Officer)
		by.Veteran.onClick()
		deepEq(N():ChosenRanks(), { { i = 2, n = "Veteran" } })
		by.Veteran.onClick()
		deepEq(N():ChosenRanks(), {})
		eq(#Mock.errors, 0)
	end)

	it("marks as read what stays in view for two seconds, and keeps its badge until the page is left", function()
		taken(post(OFF, 1))
		local f = page()
		eq(N():NewCount(), 1)
		truthy(shown(f)[1].badge:IsShown())
		truthy(f.markAll:IsShown())
		Mock.Advance(1)
		eq(N():NewCount(), 1)
		Mock.Advance(3)
		eq(N():NewCount(), 0)
		truthy(shown(f)[1].badge:IsShown(), "still marked while the page is open")
		A().Shell:OpenView("roster")
		V():Open()
		falsy(shown(f)[1].badge:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("reads nothing while another page shows, and everything with Mark all as read", function()
		local f = page()
		A().Shell:OpenView("roster")
		taken(post(OFF, 1))
		Mock.Advance(10)
		eq(N():NewCount(), 1)
		V():Open()
		f.markAll:Click()
		eq(N():NewCount(), 0)
		falsy(shown(f)[1].badge:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("filters with the search and draws Italian texts too", function()
		taken(post(OFF, 1))
		local f = page()
		V():SetSearch("nothing like this")
		eq(#shown(f), 0)
		contains(f.empty:GetText(), "No announcement matches")
		V():SetSearch("")
		eq(#shown(f), 1)
		eq(#Mock.errors, 0)
	end)

	it("shows the announcements in What I share and counts in /accord debug, without titles", function()
		must(N():Post({ title = "Secret title" }))
		local found
		for _, s in ipairs(A().ShareModel.Describe()) do if s.id == "news" then found = s end end
		truthy(found)
		contains(table.concat(found.lines, "\n"), "Secret title")
		local report = A().Diagnostics.Report()
		contains(report, "Announcements: 1 record(s), 1 shown (0 new), 0 removal(s), 0 writer rank(s); refused: none")
		-- the whole title: "Secret" alone is also in the line of the Secret Santa
		falsy(report:find("Secret title", 1, true))
	end)

	it("has four announcements in the demo, one pinned, one new, one that ends tomorrow", function()
		truthy(A().Demo:Enter())
		local list = N():List()
		eq(#list, 4)
		truthy(list[1].pinned)
		eq(N():NewCount(), 1)
		local tomorrow = 0
		for _, r in ipairs(list) do if r.daysLeft == 1 then tomorrow = tomorrow + 1 end end
		eq(tomorrow, 1)
		truthy(V():Open())
		eq(#Mock.errors, 0)
		A().Demo:Exit()
		eq(S():Count("news"), 0)
	end)
end)

describe("the page for a member", function()
	before_boot(setup(3))

	it("has no button to write, remove or choose", function()
		taken(post(OFF, 1))
		truthy(V():Open())
		local f = V().frame
		falsy(f.new:IsShown())
		falsy(f.writers:IsShown())
		falsy(f.cards[1].remove:IsShown())
		falsy(f.cards[1].edit:IsShown())
		isNil(V():OpenNew())
		isNil(V():OpenRemove("N:" .. OFF .. ":1"))
		falsy(V():ShowWriters(f.writers))
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "news") end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the board with the switch off", function()
	before_boot(setup(1, { bulletin = false }))

	it("shows, writes, takes and sends nothing of it", function()
		eq(A().Features.bulletin, false)
		falsy(S().IsActive("news"))
		eq(select(2, N():Post({ title = "x" })), "off")
		refused(post(OFF), OFF, "set")
		falsy(V():Open())
		isNil(V():OpenNew())
		falsy(A().Shell:OpenView("news"))
		deepEq(N():List(), {})
		eq(N():NewCount(), 0)
		eq(N():Notices(), 0)
		Mock.Slash("/accord help")
		falsy(printed():find("/accord news", 1, true))
		Mock.Slash("/accord news")
		contains(printed(), "Unknown command 'news'")
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "news") end
		for _, m in ipairs(A().SettingsModel.NoticeModules()) do truthy(m.id ~= "news") end
		falsy(A().Diagnostics.Report():find("Announcements:", 1, true))
		local sent, T_ = {}, A().Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		A().Sync:SendHello()
		A().Sync.BLOCK_OVER = -1
		Mock.Advance(400)
		A().Sync:SendHello()
		A().Sync.BLOCK_OVER = 200
		for _, m in ipairs(sent) do
			isNil(m.bt)
			isNil(m.btb)
		end
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The summary `bt` and the simulator
---------------------------------------------------------------------------------------------------------------------
describe("the summary of M14 (SPEC-18 §9.2)", function()
	before_boot(setup(1))

	it("goes in bt, even empty, and leaves the other summaries as they were", function()
		local sent, T_ = {}, A().Transport
		local original = T_.Send
		T_.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		local function last(t)
			for i = #sent, 1, -1 do if sent[i].t == t then return sent[i] end end
		end
		A().Sync:SendHello()
		local first = last("HELLO")
		eq(first.bt, "")
		local s0, ec0 = first.s, first.ec
		must(N():Post({ title = "x" }))
		Mock.Advance(400)
		A().Sync:SendHello()
		local second = last("HELLO")
		eq(#second.bt, 11, "one entry: this author")
		eq(second.s, s0, "an older client sees nothing new")
		eq(second.ec, ec0)
		A().Sync.BLOCK_OVER = -1
		Mock.Advance(400)
		A().Sync:SendHello()
		eq(#last("BHELLO").btb, 3)
		A().Sync.BLOCK_OVER = 200
	end)

	-- R25, SPEC-10 Q62: every summary of v0.14.0 in one BHELLO of a thousand authors.
	it("measures a BHELLO of a large guild with every summary", function()
		local Sy, groups = A().Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			for _, kind in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 } }) do
				if i <= kind[3] then
					local name = kind[2](guid)
					groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = kind[1] }
				end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), n = 1000, av = "0.14.0", j = 1 }
		local wire = A().Codec:Encode("BHELLO", msg)
		T.log(("news: a BHELLO with every summary is %d B"):format(#wire))
		truthy(#wire <= 660, "BHELLO " .. #wire)
	end)
end)

describe("the board between clients", function()
	local function simulated(M) M.features = { bulletin = true } end

	local function has(sim, i, id)
		local row = sim:client(i):addon().News:Get(id)
		return row and row.title
	end

	it("reaches the guild, also one that was away, and its removal too", function()
		local sim = Sim.new{ clients = 5, officers = { 1 }, offline = { 5 }, setup = simulated, accounts = true, seed = 142 }
		sim:advance(120)
		local officer = sim:client(1)
		local rec = must(officer:addon().News:Post({ title = "Welcome", body = "Hi" }))
		sim:advance(60)
		for _, j in ipairs({ 1, 2, 3, 4 }) do eq(has(sim, j, rec.id), "Welcome", "client " .. j) end
		sim:client(5):login()
		truthy(sim:advanceUntil(function() return has(sim, 5, rec.id) == "Welcome" end, 25 * 60), "the one away")
		truthy(officer:addon().News:Remove(rec.id, "Done"))
		sim:advance(60)
		for _, j in ipairs({ 2, 3, 4, 5 }) do isNil(has(sim, j, rec.id), "client " .. j) end
		for i = 1, 5 do
			eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i)
			eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i)
		end
	end)

	-- A client released before M14 knows none of its sets: here the set is switched off in it, after every login.
	local function makeOld(c)
		local Store = c:addon().Store
		local original = Store.IsActive
		Store.IsActive = function(set)
			if set == "news" or set == "motd" or set == "polls" or set == "ballots" then return false end
			return original(set)
		end
	end

	it("leaves a client that does not know the set as before: nothing pushed, asked or refused", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 3 }, setup = simulated, accounts = true, seed = 143 }
		makeOld(sim:client(4))
		sim:advance(120)
		must(sim:client(1):addon().News:Post({ title = "Welcome" }))
		sim:advance(120)
		local old = sim:client(4):addon()
		eq(old.Store:Count("news"), 0)
		sim:client(3):login()
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Store:Count("news") == 1 end, 25 * 60), "the newcomer")
		sim:advance(600)
		if Mock.engine then   -- the rest is about the summaries of today's protocol: a whole guild changes over on one day
			eq(old.Store:Count("news"), 0)
			return
		end
		local s, c, ec = old.Sync:EncodeSummary(), old.Sync:EncodeSummary(nil, true), old.Sync:EncodeSummary(nil, "ec")
		for i = 1, 3 do
			local Sy = sim:client(i):addon().Sync
			eq(Sy:EncodeSummary(), s, "the per-author summary, client " .. i)
			eq(Sy:EncodeSummary(nil, true), c, "the census's extra summary, client " .. i)
			eq(Sy:EncodeSummary(nil, "ec"), ec, "the summary of M13, client " .. i)
		end
		eq(#old.Sync:EncodeSummary(nil, "bt"), 0, "the old client has no summary of M14")
		local sent = 0
		for i = 1, 4 do
			local Tr = sim:client(i):addon().Transport
			local original = Tr.Send
			Tr.Send = function(self, dist, msg, opts)
				if msg.t == "REC" and msg.s == "news" then sent = sent + 1 end
				return original(self, dist, msg, opts)
			end
		end
		sim:client(4):logout()
		sim:client(4):login()
		makeOld(sim:client(4))
		sim:advance(45 * 60)
		eq(sent, 0, "no announcement sent to it or because of it")
		eq(sim:client(4):addon().Sync.state.stats.requests, 0, "and it asked for nothing")
		for i = 1, 4 do
			local Ci = sim:client(i):addon()
			eq(Ci.Store.stats.rejected, 0, "client " .. i)
			eq(Ci.Sync.state.stats.quarantined, 0)
		end
	end)

	-- The scenario of M10.8 (SPEC-18 §9.3): 50 clients, 45 minutes of churn; with `with`, every 5 minutes an announcement
	-- with the longest text is posted or edited. One client in ten has the switch off.
	local function churn(with)
		local N_ = 50
		local function off(i) return i % 10 == 0 end
		local officers = { 1, 11, 21, 31, 41 }
		local sim = Sim.new{ clients = N_, officers = officers, latency = { 0.05, 0.5 }, loss = 0.01, seed = 42,
			setup = function(M, i) M.features = { bulletin = not off(i) } end }
		local fromOff = 0
		for i = 1, N_ do
			if off(i) then
				local tr = sim:client(i):addon().Transport
				local original = tr.wire
				tr.wire = function(prio, txt, dist, target, done)
					local m = sim:client(i):addon().Codec:Decode(txt)
					if type(m) == "table" and (m.s == "news" or m.bt ~= nil or m.btb ~= nil) then fromOff = fromOff + 1 end
					return original(prio, txt, dist, target, done)
				end
			end
		end
		sim:setStep(0.5)
		local rand = function() return Sim.draw(sim) end
		local writes = {}
		local function writeNext(c)
			writes[c.index] = (writes[c.index] or 0) + 1
			local S_, guid = c:addon().Store, c:guid()
			truthy(S_:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = writes[c.index] }))
			truthy(S_:Put("contacts", guid, { battleTag = c.name .. "#" .. c.index, n = writes[c.index] }))
		end
		for i = 1, N_ do if sim:client(i).online then writeNext(sim:client(i)) end end
		sim:advance(30 * 60)
		for i = 2, N_, 2 do sim:client(i):logout() end
		sim:resetStats()
		local posted, last = 0, nil
		for step = 1, 90 do
			for i = 1, N_ do
				local c = sim:client(i)
				local r = rand()
				if c.online then
					if r < 0.04 then c:logout()
					elseif r < 0.08 then writeNext(c)
					end
				elseif r < 0.06 then
					c:login()
					if not writes[i] then writeNext(c) end
				end
			end
			if with and step % 10 == 1 then
				for _, i in ipairs(officers) do
					local c = sim:client(i)
					if c.online then
						local News = c:addon().News
						local spec = { title = ("t"):rep(60), body = (("b"):rep(49) .. "\n"):rep(11) .. ("b"):rep(50) }
						local rec
						if last and last.at == i and step % 20 == 11 then rec = News:Edit(last.id, { title = ("e"):rep(60) })
						else rec = News:Post(spec) end
						if rec then
							posted = posted + 1
							last = { at = i, id = rec.id }
							break
						end
					end
				end
			end
			sim:advance(30)
		end
		eq(fromOff, 0, "a client with the switch off sends nothing of M14")
		for i = 1, N_ do
			local c = sim:client(i)
			if c.online then
				if off(i) then eq(c:addon().Store:Count("news"), 0, "client " .. i .. " takes nothing") end
				for why, n in pairs(c:addon().Store.stats.reasons) do fail("client " .. i .. " refused " .. n .. " for " .. why) end
				eq(c:addon().Sync.state.stats.quarantined, 0)
			end
		end
		return sim:stats(), posted
	end

	it("50 clients of a guild in step stay inside the shared traffic budget (SPEC-09 §7)", function()
		local base = churn(false)
		local st, posted = churn(true)
		T.log(("news: churn %.0f B/min per client on average (%.0f without them), %.0f at most (%.0f); %d writes"):format(
			st.avg.bytesPerMinute, base.avg.bytesPerMinute, st.max.bytesPerMinute, base.max.bytesPerMinute, posted))
		truthy(posted >= 7, "writes " .. posted)
		truthy(st.avg.bytesPerMinute <= 450, "churn average " .. st.avg.bytesPerMinute)
		truthy(st.max.bytesPerMinute <= 2048, "churn busiest client " .. st.max.bytesPerMinute)
	end)
end)
