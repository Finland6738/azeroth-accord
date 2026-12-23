-- The new sync engine: what the pages say of a record, and what an officer chooses (Engine/States.lua, UI/RecordState.lua, UI/Review.lua;
-- M30.4, SPEC-29 §8.5, §10.4). T28, ENG-F13, ENG-D5. Runs on the engine also when the rest of the suite does not.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local OFF, BOB = "Player-1-000000FF", "Player-1-00000B0B"

local function single(rank, engine)
	return function(M)
		M.useEngine, M.features = engine ~= false, { raid = true, bulletin = true, discovery = true }
		M.guild.Set{ name = "Accord", myRank = rank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end
end
local function facade() return A().Engine.Live.Facade() end
local function node() return facade().host.node end
local function accept(set, rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(set, rec, { sender = rec.author == OFF and "Officer" or "Bob", dist = "GUILD" })
end
local function page(body, author) return { id = "P:rules", author = author or OFF, title = "Rules", body = body, order = 10 } end
-- two officers who did not know of each other
local function conflict()
	truthy(A().Handbook:Save("P:rules", { title = "Rules", body = "Same line.\nMine.", order = 10 }))
	Mock.Advance(2)
	Mock.unseen = true
	truthy(accept("handbook", page("Same line.\nTheirs.")))
	Mock.unseen = nil
end
local function survey()
	local news = facade():Survey()
	for set in pairs(news) do A().Bus:Emit("RECORD_STATE_CHANGED", set) end
	return news
end
local function demote(guid, index)
	for _, m in ipairs(Mock.guild.members) do if m.guid == guid then m.rank = index end end
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
	node():RightsChanged()
	facade():All()
end

describe("the states of the records", function()
	before_boot(single(1))

	it("two versions: said once, with the number of the others; after the choice nothing is said", function()
		conflict()
		deepEq(survey(), { handbook = true })
		deepEq(facade():Says("handbook", "P:rules"), { kind = "conflict", others = 1 })
		deepEq(survey(), {}, "nothing new")
		deepEq(facade():Counts({ "handbook", "news" }), { conflict = 1 })
		local item = facade():Review()[1]
		eq(item.kind, "conflict") eq(#item.versions, 2)
		eq(item.versions[1].body, "Same line.\nTheirs.", "the newest is the one shown")
		truthy(facade():Settle(item.set, item.id, item.versions[2]))
		eq(S():Get("handbook", "P:rules").body, "Same line.\nMine.")
		eq(#facade():Review(), 0)
		deepEq(survey(), { handbook = true })
		isNil(facade():Says("handbook", "P:rules"))
	end)

	it("a deletion beside a change can be chosen too", function()
		truthy(A().Handbook:Save("P:rules", { title = "Rules", body = "One.", order = 10 }))
		Mock.Advance(2)
		Mock.unseen = true
		local first = S():Get("handbook", "P:rules")
		truthy(accept("handbook", page("Two.")))
		Mock.unseen = nil
		local versions = facade():Review()[1].versions
		truthy(first)
		truthy(facade():Settle("handbook", "P:rules", { del = true }))
		eq(S():Get("handbook", "P:rules").del, true) eq(#versions, 2) eq(#facade():Review(), 0)
	end)

	it("what is missing or waits is said only when it lasts, and not while contents come in", function()
		truthy(accept("handbook", page("Here.")))
		S():Records("handbook")
		facade().states.handbook = { ["P:rules"] = { others = 0, conflict = false, missing = 1, waiting = 0 } }
		deepEq(survey(), {})
		Mock.Advance(facade().LASTS - 5)
		deepEq(survey(), {}, "a moment more")
		Mock.Advance(10)
		node().exchanges.GUILD.flowAt = node().clock()
		deepEq(survey(), {}, "something is coming in")
		Mock.Advance(facade().FLOWS + 1)
		deepEq(survey(), { handbook = true })
		eq(facade():Says("handbook", "P:rules").kind, "missing")
		facade().states.handbook = {}
		survey()
		isNil(facade():Says("handbook", "P:rules"))
	end)

	it("a late change of a former officer is for the others to look at: accepted, with its author's name, or left out", function()
		truthy(accept("handbook", page("Before.")))
		node():Care()
		demote(OFF, 3)
		node():Care()
		eq(S():Get("handbook", "P:rules").body, "Before.", "what was good stays")
		eq(#facade():Review(), 0)
		-- the writer knew what is shown (a later number), or had not seen it
		for i, case in ipairs({ { "Refuse", 5 }, { "Confirm", 1 }, { "Refuse", 1 }, { "Confirm", 9 } }) do
			local choice, shown = case[1], S():Get("handbook", "P:rules").body
			Mock.Advance(10)
			local rec = page("Late " .. i)
			rec.rev = case[2]
			accept("handbook", rec)
			facade():All()
			eq(S():Get("handbook", "P:rules").body, shown)
			local items = facade():Review()
			eq(#items, 1, i) eq(items[1].kind, "late") eq(items[1].late.body, "Late " .. i)
			truthy(facade()[choice](facade(), items[1]))
			facade():All()
			local now = S():Get("handbook", "P:rules")
			eq(now.body, choice == "Refuse" and shown or "Late " .. i, i)
			if choice == "Confirm" then eq(now.author, case[2] == 1 and A().Compat.Player.GUID() or OFF, i) end
			eq(#facade():Review(), 0, i .. ": not asked again")
		end
		node():Care()
		eq(S():Get("handbook", "P:rules").body, "Late 4", "the confirmation stays")
	end)
end)

describe("a late page that nobody has seen yet", function()
	before_boot(single(1))
	it("is shown to the officers beside nothing, and can be left out", function()
		truthy(accept("handbook", page("Before.")))
		demote(OFF, 3)
		local rec = page("New and late.")
		rec.id = "P:new"
		accept("handbook", rec)
		facade():All()
		isNil(S():Get("handbook", "P:new"))
		truthy(A().Shell:OpenView("officers:toreview"))
		local f, item = A().ReviewView.frame, nil
		for _, x in ipairs(A().ReviewView.Items()) do if x.id == "P:new" then item = x end end
		truthy(item) isNil(item.versions[1])
		A().ReviewView:Pick(item)
		matches(f.panes[1].who:GetText(), "Nothing") eq(f.panes[1].keep:GetLabel(), "Leave it out")
		f.panes[1].keep:Click()
		eq(f.status:GetText(), "")
		for _, x in ipairs(A().ReviewView.Items()) do ne(x.id, "P:new") end
		local now = S():Get("handbook", "P:new")
		truthy(now == nil or now.del)
		eq(#Mock.errors, 0)
	end)
end)

describe("the states for a member", function()
	before_boot(single(3))
	it("are the same words, and there is nothing to choose", function()
		truthy(accept("handbook", page("One.")))
		Mock.Advance(2)
		Mock.unseen = true
		local other = page("Two.") other.time = GetServerTime()
		truthy(accept("handbook", other))
		Mock.unseen = nil
		truthy(A().Shell:OpenView("handbook"))
		isNil(A().Shell.content.states)
		local height = A().Shell.content.statesHeight or 0
		survey()                                                     -- with the page open
		eq(A().Shell.content.states:IsShown(), true) eq(height, 0) eq(A().Shell.content.statesHeight, A().RecordState.STRIP)
		eq(A().RecordState.Of("handbook", "P:rules").text, "Two versions")
		eq(#A().RecordState.Of("handbook", "P:rules").tip, 2)
		eq(#facade():Review(), 0) falsy(A().ReviewView.Visible())
		isNil(facade():Settle("handbook", "P:rules", other))
		truthy(A().Shell:OpenView("handbook"))
		eq(A().Shell.content.states:IsShown(), true)
		matches(A().Shell.content.states.text:GetText(), "Two versions")
		eq(#Mock.errors, 0)
	end)
end)

describe("To review, the officers' page", function()
	before_boot(single(1))
	it("shows both texts, what differs is bright, and settles with a click on the row and one on the button", function()
		conflict()
		survey()
		truthy(A().Shell:OpenView("officers:toreview"))
		local f = A().ReviewView.frame
		eq(#A().ReviewView.Items(), 1)
		f.rows[1]:Click()
		local one, two = f.panes[1], f.panes[2]
		eq(one.keep.kind, "tonal") eq(two.keep.kind, "tonal")          -- two equal choices: none is drawn as the recommended one
		local function text(p) local out = {} for _, l in ipairs(p.lines) do if l:IsShown() then out[#out + 1] = l:GetText() end end return table.concat(out, "|") end
		matches(text(one), "Theirs") matches(text(two), "Mine")
		matches(one.who:GetText(), "Officer")
		matches(f.rows[1].label:GetText(), "Rules")
		local L = A().RecordState.Lines("handbook", S():Get("handbook", "P:rules"))
		local bright = A().RecordState.Differ(L, A().RecordState.Lines("handbook", A().ReviewView.Items()[1].versions[2]))
		local n = 0 for i, l in ipairs(L) do if bright[i] then n = n + 1 eq(l.text, "Theirs.") end end
		eq(n, 1)
		local rows = A().Actions:Refresh()
		local found for _, r in ipairs(rows) do if r.provider == "review" then found = r end end
		truthy(found)
		eq(A().Shell.views.officers.badge(), 1) eq(A().Shell.views.officers.pageBadge("toreview"), 1)
		two.keep:Click()
		eq(A().Shell.views.officers.badge(), 0)
		eq(S():Get("handbook", "P:rules").body, "Same line.\nMine.")
		truthy(f.empty:IsShown()) falsy(one:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("every set that officers settle has a page, a title and words for what it holds", function()
		local Sets, R = A().Engine.Sets, A().RecordState
		for set, def in pairs(Sets.LIST) do
			local review = def.policy == "review"
			for _, kind in ipairs(def.kinds or {}) do review = review or kind[2] == "review" end
			-- raidev has left the store (M32.7b: only its code stays in Engine/Sets.lua, so the wire numbers never move): no page, no records
			if review and S().SETS[set] ~= nil then
				local key, name = R.PageOf(set)
				truthy(key, set) ne(name, set, set)
				truthy(#R.Title(set, { id = "x", title = "T|x" }, "x") > 0)
			end
		end
		local lines = R.Lines("goals", { id = "G:1", author = OFF, rev = 1, time = 1, title = "Ore", note = "a|b", ends = 20270101, state = "open", target = 20, kind = "items" })
		local all = {} for _, l in ipairs(lines) do all[#all + 1] = (l.label or "") .. "=" .. l.text end
		matches(table.concat(all, ";"), "a||b") matches(table.concat(all, ";"), "2027")
		eq(R.Lines("x", { del = true })[1].gone, true)
		for _, odd in ipairs({ { n = { 1, 2 }, m = { a = 1 }, f = true }, { c = ("A"):rep(500) }, { l = { { folder = "X" } } } }) do truthy(#R.Lines("x", odd) > 0) end
	end)
end)

describe("the guild events in the states (M32.2)", function()
	local ME = "Player-1-0000A001"
	before_boot(function(M)
		single(1)(M)
		M.features = { raid = true, season = true, schedule = true, bulletin = true }
		M.guild.ranks = { [0] = "Guild Master", "Officer", "Raid lead", "Member" }
	end)
	local function texts(p) local out = {} for _, l in ipairs(p.lines) do if l:IsShown() then out[#out + 1] = l:GetText() end end return out end
	local function theirs(rec, more)   -- the other officer changed the same record and had not seen this one
		local out = {}
		for k, v in pairs(rec) do out[k] = v end
		for k, v in pairs(more) do out[k] = v end
		out.author, out.rev, out.time = OFF, 1, GetServerTime()
		Mock.unseen = true
		truthy(accept("events", out))
		Mock.unseen = nil
	end
	local function made()
		local GE = A().GuildEvents
		local start = (math.floor(A().Calendar.RealmNow() / 86400) + 2) * 86400 + 73800
		local event = GE:Create("o", { n = "Molten Core", c = "raid", w = "At the gate", l = 180, m = 40, r = { t = 4, h = 10 }, x = 6, k = 3, s = start, d = "Bring flasks.\nBe early." })
		truthy(event)
		local key = GE.Key(event.id).key
		truthy(S():Put("events", "L:" .. key, { p = "1t1-0000A001 1h1-00000B0B 0m1-000000FF" }))
		Mock.Advance(2)
		return event, key
	end

	it("two versions of an event and of its line-up are in To review and in the line of the page, in words", function()
		local event, key = made()
		theirs(event, { n = "Blackwing Lair", st = "x", y = "Too few" })
		theirs(S():Get("events", "L:" .. key), { p = "1t1-0000A001 0h1-00000B0B 0m1-000000FF" })
		survey()
		truthy(A().Shell:OpenView("schedule"))
		eq(A().Shell.content.states:IsShown(), true) matches(A().Shell.content.states.text:GetText(), "Two versions") matches(A().Shell.content.states.text:GetText(), "2")
		truthy(A().Shell:OpenView("officers:toreview"))
		local View = A().ReviewView
		local f, by = View.frame, {}
		eq(#View.Items(), 2)
		for _, item in ipairs(View.Items()) do by[item.id:sub(1, 1)] = item end
		View:Pick(by.E)
		local name = A().RecordState.Title("events", by.E.versions[1], by.E.id)
		matches(name, "Blackwing Lair")
		local left, right = table.concat(texts(f.panes[1]), "|"), table.concat(texts(f.panes[2]), "|")
		for _, want in ipairs({ "Title: Blackwing Lair", "State: Cancelled", "Reason: Too few", "Length: 180 min", "Category: Raid", "Where: At the gate", "Places: 40", "Roles: Tank 4, Healer 10",
			"Sign-ups close: 6 h before the start", "Ranks: Member", "|Bring flasks.|Be early." }) do truthy(left:find(want, 1, true), want .. " in " .. left) end
		matches(right, "Title: Molten Core") falsy(right:find("Cancelled", 1, true))
		falsy(left:find("Other", 1, true), left)
		View:Pick(by.L)
		matches(A().RecordState.Title("events", by.L.versions[1], by.L.id), "Line%-up · Blackwing Lair")
		left, right = texts(f.panes[1]), texts(f.panes[2])
		eq(#left, 2) matches(left[1], "^Group 1: ") matches(left[1], "%(Tank%)") matches(left[2], "^Reserve: .*Bob %(Healer%)") matches(right[1], "Bob %(Healer%)")
		falsy((table.concat(left) .. table.concat(right)):find("00000B0B", 1, true))
		f.panes[2].keep:Click()
		eq(f.status:GetText(), "") eq(S():Get("events", "L:" .. key).p, "1t1-0000A001 1h1-00000B0B 0m1-000000FF") eq(#View.Items(), 1)
		eq(#Mock.errors, 0)
	end)

	it("a sign-up is its player's alone: nothing to choose, only that nobody else has heard of it; and with the switch off nothing of all this shows", function()
		local event, key = made()
		truthy(A().GuildEvents:Sign(ME, key, { a = "c", s = 1, r = "t" }))
		theirs(event, { n = "Blackwing Lair" })
		Mock.Advance(facade().HEARD[2] + 10)
		survey()
		local mark = A().RecordState.Of("events", "S:" .. ME .. ":" .. key)
		eq(mark.kind, "here") matches(A().RecordState.Title("events", nil, "S:" .. ME .. ":" .. key), "Blackwing Lair") matches(A().RecordState.Page({ "events" }).text, "Two versions")
		eq(#A().ReviewView.Items(), 1) eq(A().ReviewView.Items()[1].id, event.id)
		A().Features.schedule = false
		A().ReviewView:Changed()
		eq(#A().ReviewView.Items(), 0) eq(#A().ReviewView.ActionRows(), 0) eq(A().Shell.views.officers.badge(), 0)
		isNil(A().RecordState.Page({ "events" })) isNil(A().RecordState.Of("events", event.id)) eq(A().RecordState.Mark("events", event.id), "")
		falsy(A().Shell:OpenView("events"), "the page Schedule is not offered with the switch off, and the old Events page is gone (M32.7b)")
		local strip = A().Shell.content and A().Shell.content.states
		falsy(strip and strip:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("the ranks that the officers chose are said by their names", function()
		truthy(A().GuildEvents:SetRanks({ 2 }, 3))
		local out = {}
		for _, l in ipairs(A().RecordState.Lines("guildcfg", S():Get("guildcfg", "events"))) do out[#out + 1] = l.label .. ": " .. l.text end
		deepEq(out, { "From: Member", "Ranks: Raid lead" })
	end)
end)

describe("with the engine off", function()
	before_boot(single(1, false))
	it("nothing of this is there: no page, no line, no row, no notice, no setting", function()
		if Mock.engine then return end
		truthy(A().Handbook:Save("P:rules", { title = "Rules", body = "One.", order = 10 }))
		isNil(A().RecordState.Of("handbook", "P:rules")) eq(A().RecordState.Mark("handbook", "P:rules"), "") isNil(A().RecordState.Page({ "handbook" }))
		falsy(A().ReviewView.Visible())
		for _, view in ipairs({ "officers", "settings" }) do
			for _, p in ipairs(A().Shell.views[view].pages()) do truthy(p.id ~= "toreview", view .. ":" .. p.id) end
		end
		for _, key in ipairs({ "handbook", "officers:inactive", "settings:settings" }) do
			truthy(A().Shell:OpenView(key))
			isNil(A().Shell.content.states, key)
		end
		for _, r in ipairs(A().Actions:Refresh()) do truthy(r.provider ~= "review") end
		isNil(AzerothAccordVaultDB)
		eq(#Mock.errors, 0)
	end)
end)

describe("the states in whole addons", function()
	local function guild(opts)
		local setup = opts.setup
		opts.setup = function(M, i, c) M.useEngine = true if setup then setup(M, i, c) end end
		opts.latency, opts.accounts = { 0.05, 0.5 }, true
		local sim = Sim.new(opts)
		sim:setStep(0.5)
		return sim
	end
	local function state(sim, i) return sim:client(i):addon().Engine.Live.state end
	local function says(sim, i, id) local s = state(sim, i).facade:Says("contacts", id) return s and s.kind end
	local function write(sim, i, n) return sim:client(i):addon().Store:Put("contacts", sim:client(i):guid(), { account = "T" .. i, battleTag = "X#" .. n }) end

	it("only on this computer: while nobody is there to hear it, and no more once somebody has it", function()
		local sim = guild{ clients = 3, officers = { 1 }, offline = { 1, 3 }, seed = 31 }
		sim:advance(200)
		local a = sim:client(2)
		local heard = 0
		a:addon().Bus:On("RECORD_STATE_CHANGED", function(set) if set == "contacts" then heard = heard + 1 end end)
		truthy(write(sim, 2, 1))
		sim:advance(20)
		isNil(says(sim, 2, a:guid()), "a moment")
		sim:advance(120)
		eq(says(sim, 2, a:guid()), "here") eq(heard, 1)
		sim:client(3):login()
		sim:advance(1500)
		isNil(says(sim, 2, a:guid())) eq(heard, 2)
		-- after a login with nobody there it is known that others have it
		sim:client(3):logout()
		a:logout() sim:advance(5) a:login()
		sim:advance(400)
		isNil(says(sim, 2, a:guid()))
	end)

	it("waiting for an officer: whose it is is not known, and its writer is away", function()
		local sim = guild{ clients = 4, officers = { 1 }, offline = { 1, 4 }, seed = 33 }
		sim:advance(200)
		truthy(write(sim, 2, 1))
		sim:advance(60)
		sim:client(2):logout()
		sim:client(4):login()          -- gets the contents from the third one, and never heard whose key it is
		sim:advance(200)
		isNil(says(sim, 4, sim:client(2):guid()), "the first minutes")
		sim:advance(500)
		eq(says(sim, 4, sim:client(2):guid()), "officer")
		isNil(sim:client(4):addon().Store:Get("contacts", sim:client(2):guid()))
		sim:client(2):login()
		sim:advance(400)
		isNil(says(sim, 4, sim:client(2):guid()))
		eq(sim:client(4):addon().Store:Get("contacts", sim:client(2):guid()).battleTag, "X#1")
	end)
end)
