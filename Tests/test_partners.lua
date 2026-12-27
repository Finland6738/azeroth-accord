-- Played with (M19.9; SPEC-23 §2.6; SPEC-10 Q172, Q182, Q183). Its done-when: two characters of the account with
-- different partners show one list and one graph that add them up; nothing new is sent (a traffic test). Also: a pair
-- inside the account is left out; what two observers confirm (SPEC-33); the sum beyond 30 days added once; the graph with the
-- player pinned at the centre and at most 40 partners; the statistics without who gave the likes; without a guild; the
-- demo; the switch.
local function A() return AzerothAccord end
local function P() return AzerothAccord.Partners end
local function V() return AzerothAccord.PartnersView end
local function S() return AzerothAccord.Store end
local function So() return AzerothAccord.Social end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local BOB, BOBALT, CAT, DAN = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000CA7", "Player-1-00000DA1"

local function pairKey(a, b) if a > b then a, b = b, a end return a .. ":" .. b end

-- A co-play record as an observer publishes it: { { a, b, minutes }, ... } on `day`.
local seq = 0
local function observe(observer, day, list)
	seq = seq + 1
	local p = {}
	for _, x in ipairs(list) do p[pairKey(x[1], x[2])] = x[3] end
	local id = observer .. ":" .. day .. ":" .. seq
	S():Records("coplay")[id] = { id = id, author = observer, rev = 1, time = GetServerTime(), day = day, observer = observer, pairs = p }
	A().Bus:Emit("STORE_CHANGED", "coplay", id, "remote")
	return id
end

local MEMBERS = {
	{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
	{ name = "Grom", rank = 4, guid = ALT, level = 58, class = "WARRIOR" },
	{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE" },
	{ name = "Bobalt", rank = 4, guid = BOBALT, level = 40, class = "ROGUE" },
	{ name = "Cat", rank = 3, guid = CAT, level = 60, class = "PRIEST" },
	{ name = "Dan", rank = 3, guid = DAN, level = 60, class = "DRUID" },
}

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		M.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS }
	end
end

-- Bob's two characters are one account (mutual listing).
local function bobAccount()
	for guid, other in pairs({ [BOB] = BOBALT, [BOBALT] = BOB }) do
		S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "BOBTOKEN",
			chars = { { guid = guid, name = "x" }, { guid = other, name = "y" } } }
	end
	A().Accounts:MarkDirty()
end

-- Grom, the account's other character in the same guild, logs in once (the registry learns it), then Aria again.
local function gromOnce()
	Mock.Relog(600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ALT, "Grom", 58
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
	end)
	Mock.Advance(10)
	Mock.Relog(600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 60
		Mock.player.classFile, Mock.player.classId = "PALADIN", 2
	end)
	Mock.Advance(10)
end

local function today() return A().Compat.ServerDay() end
local function day(n) return So().AddDays(today(), -n) end

-- Aria played with Bob (two observers saw it: 60 is what both saw, and Bob, who records too, does not confirm the other
-- 30 of Cat) and with Cat; Grom with Bob's alt and with Dan; Aria and Grom were once in one group (a pair inside the
-- account).
local function playedTogether()
	bobAccount()
	observe(BOB, day(2), { { ME, BOB, 60 } })
	observe(CAT, day(2), { { ME, BOB, 90 }, { ME, CAT, 30 }, { BOB, CAT, 90 } })
	observe(ALT, day(5), { { ALT, BOBALT, 120 }, { ALT, DAN, 45 }, { ME, ALT, 500 } })
end

local function rowOf(rows, key)
	for _, r in ipairs(rows) do if r.key == key then return r end end
	return nil
end

local function tipText(lines)
	local out = {}
	for _, l in ipairs(lines) do out[#out + 1] = type(l) == "table" and l.text or l end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.9", function()
	before_boot(setup())

	it("two characters of the account with different partners show one list and one graph that add them up", function()
		Mock.Advance(10)
		gromOnce()
		playedTogether()
		notNil(P():ComputeNow())
		local rows = P():Rows()
		eq(#rows, 3, "Bob's account, Dan and Cat; never Aria or Grom")
		local bob = rowOf(rows, BOB)
		notNil(bob, "Bob and Bobalt are one row")
		eq(bob.minutes, 60 + 120, "what both observers saw (60), plus Grom with Bobalt")
		eq(bob.days, 2)
		eq(bob.last, day(2))
		eq(bob.chars[BOB], 60); eq(bob.chars[BOBALT], 120)
		eq(P().WithText(bob), "Grom · Aria", "both characters of this account, the most time first")
		eq(rowOf(rows, DAN).minutes, 45)
		eq(rowOf(rows, CAT).minutes, 30)
		eq(rows[1].key, BOB, "by minutes")
		isNil(rowOf(rows, ME)); isNil(rowOf(rows, ALT))
		-- the graph adds them up too: the player in the middle, one line to each
		local g = P().Graph(rows)
		eq(#g.nodes, 4); eq(#g.edges, 3); eq(g.pinned, 1)
		eq(g.nodes[1].minutes, 180 + 45 + 30)
		eq(g.edges[1].minutes, 180)
		local layout = A().GroupMap.ForceLayout(g)
		eq(layout.x[1], 0); eq(layout.y[1], 0, "the player stays at the centre")
		truthy(layout.done)
		local d1 = math.sqrt(layout.x[2] ^ 2 + layout.y[2] ^ 2)
		local d3 = math.sqrt(layout.x[4] ^ 2 + layout.y[4] ^ 2)
		truthy(d1 < d3, "more time together is nearer the centre")
	end)

	it("sends nothing new and keeps its sum in the Personal file only (traffic)", function()
		Mock.Advance(10)
		gromOnce()
		playedTogether()
		observe(CAT, day(85), { { ME, CAT, 100 } })
		Mock.chat.ClearSent()
		local before = {}
		for set in pairs(S().SETS) do
			local n = 0
			for _ in pairs(S():Records(set)) do n = n + 1 end
			before[set] = n
		end
		P():ComputeNow()
		truthy(V():Open("guildmates"))
		Mock.Advance(1)
		V():SetMode("graph")
		Mock.Advance(1)
		V():SetMode("stats")
		Mock.Advance(1)
		P():Refresh(true)
		Mock.Advance(P().START_DELAY + 700)
		eq(#Mock.chat.sent, 0, "no message at all while reading, adding up, drawing and showing")
		for set, n in pairs(before) do
			local m = 0
			for _ in pairs(S():Records(set)) do m = m + 1 end
			eq(m, n, "no record written in " .. set)
		end
		Mock.Reload()
		Mock.Advance(1)
		falsy(Mock.savedText.AzerothAccordDB:find("upto", 1, true), "nothing of it in AzerothAccordDB")
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("partners", 1, true))
		truthy(Mock.savedText.AzerothAccordPersonalDB:find("upto", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("beyond the records", function()
	before_boot(setup())

	it("loses no day after an absence of three weeks: a day is added long before its record expires (PER-03)", function()
		Mock.Advance(10)
		local rec = observe(CAT, day(75), { { ME, CAT, 40 } })
		P():ComputeNow()
		Mock.StepClock(20 * 86400)
		S():Records("coplay")[rec] = nil   -- 95 days old now: expired
		P():ComputeNow()
		local cat = rowOf(P():Rows(), CAT)
		notNil(cat, "the day is in the Personal file")
		eq(cat and cat.minutes, 40)
	end)

	it("adds the days older than 30 days once, and keeps them when the records expire", function()
		Mock.Advance(10)
		playedTogether()
		local old = observe(CAT, day(85), { { ME, CAT, 100 } })
		observe(DAN, day(85), { { ME, CAT, 70 } })   -- a second observer of the same day: the maximum
		P():ComputeNow()
		local cat = rowOf(P():Rows(), CAT)
		eq(cat.minutes, 130, "30 in the records, 100 added from day -85")
		eq(cat.days, 2)
		local g = A().Config.db.personal.partners[A().GuildKey:Current()]
		eq(g.upto, day(30))
		eq(g.p[CAT].m, 100); eq(g.p[CAT].n, "Cat")
		P():ComputeNow()
		P():ComputeNow()
		eq(rowOf(P():Rows(), CAT).minutes, 130, "never added twice")
		S():Records("coplay")[old] = nil
		P():ComputeNow()
		eq(rowOf(P():Rows(), CAT).minutes, 130, "the sum stays when the record is gone")
	end)

	it("keeps at most 500 partners per guild, dropping the oldest", function()
		local p = {}
		for i = 1, 503 do p["Player-1-" .. string.format("%08X", i)] = { m = 10, d = 1, last = 20260100 + (i % 28) + 1 } end
		eq(P().Prune(p), 3)
		local n = 0
		for _ in pairs(p) do n = n + 1 end
		eq(n, 500)
	end)

	it("without a guild shows the sums of the guild of before", function()
		Mock.Advance(10)
		playedTogether()
		observe(CAT, day(85), { { ME, CAT, 100 } })
		P():ComputeNow()
		Mock.Relog(600, function() Mock.guild.Leave() end)
		Mock.Advance(10)
		isNil(A().GuildKey:Current())
		local guilds = P():Guilds()
		eq(#guilds, 1)
		local rows = P():Rows(guilds[1])
		eq(#rows, 1, "only what was added to the Personal file")
		eq(rows[1].minutes, 100)
		eq(rows[1].name, "Cat", "the name kept with the sum")
		eq(V():Guild(), guilds[1], "the page's Guild menu starts on it")
		eq(#V():Rows(), 1)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the graph", function()
	before_boot(setup())

	it("holds at most 40 partners, the ones with most hours", function()
		local rows = {}
		for i = 1, 45 do rows[i] = { key = "k" .. i, minutes = 1000 - i, name = "N" .. i } end
		local g = P().Graph(rows)
		eq(#g.nodes, 41)
		eq(g.more, 5)
		eq(g.nodes[41].key, "k40")
		local layout = A().GroupMap.ForceLayout(g)
		eq(layout.x[1], 0); eq(layout.y[1], 0)
		for i = 2, #g.nodes do
			local dx, dy = layout.x[i], layout.y[i]
			truthy(math.sqrt(dx * dx + dy * dy) >= g.nodes[1].r + g.nodes[i].r, "no dot covers the player")
		end
	end)

	it("draws on the page, and a click opens the member card", function()
		Mock.Advance(10)
		gromOnce()
		playedTogether()
		P():ComputeNow()
		truthy(V():Open("graph"))
		Mock.Advance(1)
		local graph = V().frame.graph
		notNil(graph)
		eq(graph.dotsShown, 4); eq(graph.linesShown, 3)
		local canvas = graph.frame.canvas
		eq(canvas.lines[1]:GetThickness(), 4, "the thickest line for the most time")
		truthy(canvas.lines[3]:GetThickness() < 2)
		local bob
		for i = 1, graph.dotsShown do if canvas.nodes[i].key == BOB then bob = canvas.nodes[i] end end
		notNil(bob)
		bob:GetScript("OnEnter")(bob)
		eq(graph.hover, bob.index)
		bob:GetScript("OnLeave")(bob)
		isNil(graph.hover)
		bob:Click()
		eq(A().Shell.selected, "roster", "the member card opens over the roster")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the statistics", function()
	before_boot(setup())

	it("are this account's only, with the likes as numbers and never who gave them", function()
		Mock.Advance(10)
		gromOnce()
		playedTogether()
		local pseudonym = string.rep("ab", 8)
		S():Records("likes")["L1"] = { id = "L1", author = CAT, rev = 1, time = GetServerTime(), target = ME, pseudonym = pseudonym }
		A().Likes:Invalidate()
		P():ComputeNow()
		local s = P():Stats()
		eq(s.m30, 255); eq(s.m90, 255)
		eq(s.partners30, 3)
		eq(s.likesReceived, 1)
		eq(s.likesGiven, 0)
		local text = tipText(V().StatLines(s))
		contains(text, "Likes given: 0. Likes received: 1")
		contains(text, "4.3 h in the last 30 days")
		falsy(text:find(pseudonym, 1, true)); falsy(text:find("Cat", 1, true), "never who gave the likes")
		truthy(V():Open("stats"))
		Mock.Advance(1)
		truthy(V().frame.stats:IsShown())
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page", function()
	before_boot(setup())

	it("sorts every column, searches, and shows the tooltip", function()
		Mock.Advance(10)
		gromOnce()
		playedTogether()
		P():ComputeNow()
		truthy(V():Open("guildmates"))
		Mock.Advance(1)
		eq(#V().rows, 3)
		local tbl = V().frame.table
		for _, c in ipairs(tbl.columns) do
			tbl:SortBy(c.id)
			eq(#V().rows, 3)
		end
		local tip = tipText(V().TipLines(rowOf(V().rows, BOB)))
		contains(tip, "3.0 h together on 2 days")
		contains(tip, "Bobalt: 2.0 h")
		contains(tip, "Grom: 2.0 h")
		contains(tip, "Aria: 1.0 h")
		V():SetSearch("dan")
		eq(#V().rows, 1)
		V():SetSearch("grom")
		eq(#V().rows, 2, "a character of this account keeps the rows it played")
		V():SetSearch("nothing like it")
		eq(#V().rows, 0)
		truthy(V().frame.empty:IsShown())
		V():SetSearch("")
		eq(V().LastText(day(0)), "today"); eq(V().LastText(day(1)), "yesterday"); eq(V().LastText(day(3)), "3 days ago")
		eq(#Mock.errors, 0)
	end)

	it("comes after Progress in the Personal destination", function()
		Mock.Advance(10)
		local keys = {}
		for _, p in ipairs(A().Shell:PageList("personal")) do keys[#keys + 1] = p.key end
		local at = {}
		for i, k in ipairs(keys) do at[k] = i end
		truthy(at.progress < at.partners, "Over time (M19.11) is between them, the Blacklist (M19.10) after")
		eq(A().Shell.PAGE_ICONS.partners, "hub")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch", function()
	before_boot(setup({ personal = false }))

	it("off: nothing is read, no page", function()
		Mock.Advance(10)
		playedTogether()
		falsy(P().Enabled())
		isNil(P():ComputeNow())
		eq(#P():Rows(), 0)
		falsy(V():Open())
	end)
end)

describe("in the demo", function()
	before_boot(setup())

	it("shows invented partners and writes nothing", function()
		Mock.Advance(10)
		playedTogether()
		truthy(A().Demo:Enter())
		truthy(V():Open("guildmates"))
		Mock.Advance(1)
		eq(#V().rows, 5)
		V():SetMode("graph")
		Mock.Advance(1)
		eq(V().frame.graph.dotsShown, 6)
		V():SetMode("stats")
		Mock.Advance(1)
		truthy(A().Demo:Exit())
		isNil(A().Config.db.personal.partners, "nothing written in the demo")
		eq(#Mock.errors, 0)
	end)
end)
