-- The quest titles (M16.3; SPEC-20 §6.3; SPEC-10 Q79, Q80, R33): the client's own title (the own log, else
-- GetTitleForQuestID), then the sender's (`t` of the record), then "Quest #<id>" (the criterion of M16.3); the switch to
-- the client's title once the game loads it; the requests (only for the rows shown, 20 a minute, once per id per
-- session); an English and an Italian client; the switch `quests` off and the demo ask nothing.
local function A() return AzerothAccord end
local function T() return AzerothAccord.QuestTitle end

local ME, BOB, EVE, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-000000FF"

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.features = { quests = opts.off ~= true }
		if opts.locale then M.player.locale = opts.locale end
		M.guild.Set{ name = "Accord", myRank = 3, officerRanks = 1, members = {
			{ name = "Bob", level = 30, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Eve", level = 60, class = "ROGUE", rank = 3, guid = EVE, online = true },
			{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = false },
		} }
		M.questlog.Set{ { header = "Elwynn Forest" }, { 54, "Report to Goldshire", 5 } }
	end
end

local function records(list)
	local out = {}
	for i, r in ipairs(list) do out[i] = { lc = r[1], t = r[2] } end
	return out
end

local function share(guid, name, title, locale)
	local rec = { id = guid, author = guid, rev = 1, time = GetServerTime(), q = { { 900, 20, 0, 0, 0 } }, lc = locale or "enUS",
		t = title and { [900] = title } or nil }
	truthy(A().Store:Accept("quests", rec, { sender = name, dist = "GUILD" }), "the record of " .. name)
end

local function asked() return #Mock.questlog.requested end

local function range(first, last)
	local out = {}
	for id = first, last do out[#out + 1] = id end
	return out
end

local function title(id, rec) local s, from = T():Get(id, rec) return s .. " / " .. from end

describe("the title shown for a quest (SPEC-20 §6.3)", function()
	before_boot(setup())

	it("shows the client's own title: from the quest log, else the one the client holds", function()
		eq(title(54), "Report to Goldshire / client")
		Mock.questlog.client[900] = "Held by the client"
		share(BOB, "Bob", "From Bob")
		eq(title(900), "Held by the client / client")
		eq(asked(), 0, "reading a title asks nothing")
	end)

	it("shows the sender's title for a quest the client does not know, else Quest #id", function()
		eq(title(900), "Quest #900 / id")
		share(BOB, "Bob", "From Bob")
		eq(title(900), "From Bob / sender")
		eq(title(901), "Quest #901 / id")
	end)

	it("switches to the client's own title once the game loads it", function()
		share(BOB, "Bob", "From Bob")
		local changed = 0
		A().Bus:On("QUEST_TITLES_CHANGED", function() changed = changed + 1 end)
		T():Rows({ 900, 901 })
		eq(table.concat(Mock.questlog.requested, ","), "900,901")
		eq(title(900), "From Bob / sender")
		Mock.questlog.Load(900, "The real title")
		Mock.questlog.Load(901)                     -- the server has nothing: the row keeps its fallback
		Mock.Advance(T().EMIT_DELAY + 0.1)
		eq(changed, 1)
		eq(title(900), "The real title / client")
		eq(title(901), "Quest #901 / id")
		Mock.questlog.Load(12345, "Not shown")      -- somebody else's request
		Mock.Advance(T().EMIT_DELAY + 0.1)
		eq(changed, 1)
	end)

	it("prefers the senders' titles in the client's language, then the most frequent", function()
		eq(T():Sender(7, records{ { "itIT", { [7] = "Uno" } }, { "itIT", { [7] = "Uno" } }, { "enUS", { [7] = "One" } } }), "One")
		eq(T():Sender(7, records{ { "itIT", { [7] = "Uno" } }, { "deDE", { [7] = "Eins" } }, { "itIT", { [7] = "Uno" } } }), "Uno")
		eq(T():Sender(7, records{ { "frFR", { [7] = "B" } }, { "deDE", { [7] = "A" } } }), "A", "a tie: the first in order")
		isNil(T():Sender(8, records{ { "enUS", { [7] = "One" } } }))
		eq(T():Sender(7, records{ { "enUS", { [7] = "|cffff0000Red|r" } } }), "Red")
	end)

	it("knows only the guild's live records", function()
		share(BOB, "Bob", "From Bob")
		truthy(A().Store:Accept("quests", { id = BOB, author = BOB, rev = 2, time = GetServerTime(), del = true },
			{ sender = "Bob", dist = "GUILD" }))
		eq(title(900), "Quest #900 / id")
	end)
end)

describe("asking the client for titles", function()
	before_boot(setup())

	it("asks only for the rows shown that the client does not know, once per id", function()
		Mock.questlog.client[901] = "Known"
		Mock.Advance(300)
		eq(asked(), 0, "nothing shown, nothing asked")
		T():Rows({ 54, 900, 901, 900, 0, "x" })
		eq(table.concat(Mock.questlog.requested, ","), "900")
		T():Rows({ 900 })
		T():Rows(nil)
		Mock.Advance(3600)
		T():Rows({ 900 })
		eq(asked(), 1, "once per id per session, answered or not")
	end)

	it("asks at most 20 a minute, and the rows over the limit wait while they are shown", function()
		T():Rows(range(1001, 1050))
		eq(asked(), 20)
		Mock.Advance(59)
		eq(asked(), 20)
		T():Rows(range(1001, 1050))
		eq(asked(), 20, "showing the rows again does not get round the limit")
		Mock.Advance(2)
		eq(asked(), 40)
		Mock.Advance(61)
		eq(asked(), 50)
		Mock.Advance(600)
		eq(asked(), 50)
		eq(Mock.questlog.requested[21], 1021, "in the order of the rows")
		eq(#Mock.questlog.forbidden, 0)
	end)

	it("drops the rows no longer shown", function()
		T():Rows(range(1001, 1030))
		T():Rows({ 2001, 2002 })        -- scrolled: the ten waiting are gone
		eq(asked(), 20)
		Mock.Advance(61)
		eq(asked(), 22)
		eq(Mock.questlog.requested[21], 2001)
		T():Rows(range(3001, 3030))
		T():Rows(nil)                   -- the page closed
		Mock.Advance(600)
		eq(asked(), 40)
	end)
end)

describe("an Italian client", function()
	before_boot(setup{ locale = "itIT" })

	it("shows the game's Italian titles, and Missione #id", function()
		Mock.questlog.client[900] = "Il titolo del gioco"
		share(BOB, "Bob", "From Bob")
		share(EVE, "Eve", "Di Eve", "itIT")
		eq(title(900), "Il titolo del gioco / client")
		Mock.questlog.client[900] = nil
		eq(title(900), "Di Eve / sender")
		eq(title(901), "Missione #901 / id")
	end)
end)

describe("the switch quests off", function()
	before_boot(setup{ off = true })

	it("asks the client nothing", function()
		T():Rows({ 900 })
		Mock.questlog.Load(900, "x")
		Mock.Advance(120)
		eq(asked(), 0)
	end)
end)
