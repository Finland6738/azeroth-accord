-- Sync levels and loading state (M25.7; SPEC-28 §5, SYN-21, SYN-22): a newcomer receives only the level "always" in the
-- background; every other set comes when a page that shows it opens (Sync:Want), and that page says it is loading while
-- it waits, showing what it already has.
local function A() return AzerothAccord end
local function Shell() return A().Shell end

-- Every client writes its own account record (level "always") and a contacts record (a page's set: the roster).
local function write(c, extra)
	local S = c:addon().Store
	local guid = c:guid()
	truthy(S:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = extra }))
	truthy(S:Put("contacts", guid, { battleTag = c.name .. "#" .. c.index, n = extra }))
end

local function has(sim, i, set, j) return sim:client(i):addon().Store:Get(set, sim:client(j):guid()) ~= nil end

---------------------------------------------------------------------------------------------------------------------
describe("the levels in the simulator (SYN-22)", function()
	it("a newcomer receives only the level \"always\", then a page's set when the page opens", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, offline = { 4 }, seed = 7, levels = true }
		for i = 1, 3 do write(sim:client(i)) end
		sim:advance(40)
		for i = 2, 3 do truthy(has(sim, i, "contacts", 1), "a live change still reaches who is online") end
		sim:client(4):login()
		local ok, took = sim:advanceUntil(function()
			return has(sim, 4, "accounts", 1) and has(sim, 4, "accounts", 2) and has(sim, 4, "accounts", 3)
		end, 30 * 60)
		truthy(ok, "the level \"always\" arrived")
		truthy(took <= 30 * 60, "within 15-30 minutes of the login: " .. took .. " s")
		sim:advance(120)
		local Sync = sim:client(4):addon().Sync
		for j = 1, 3 do falsy(has(sim, 4, "contacts", j), "no contacts of client " .. j .. " before the page opens") end
		if not Mock.engine then truthy(Sync.state.stats.levelPartial >= 1, "it asked for the sets of the level only") end
		eq(sim:client(4):addon().Store.stats.rejected, 0)

		-- the roster opens: its sets are asked for at once, and the page says it waits until they came
		truthy(Sync:Want({ "contacts", "coplay", "likes" }))
		falsy(Sync:Want({ "contacts" }), "once per session")
		truthy(Sync:Loading({ "contacts" }), "the page waits")
		ok = sim:advanceUntil(function() return has(sim, 4, "contacts", 1) and has(sim, 4, "contacts", 2) and has(sim, 4, "contacts", 3) end, 60)
		truthy(ok, "the page's set came within a minute")
		sim:advance(20)
		falsy(Sync:Loading({ "contacts" }), "and the page stopped waiting")
		eq(sim:client(4):addon().Store.stats.rejected, 0)
	end)

	-- #668: the notices of the orders, the auctions, the board and the goals (Data/Notify.lua) must arrive for what happened
	-- while the player was offline, or nothing tells them to open the page
	it("a craft order placed while its crafter was offline arrives at login, with no page opened", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 }, seed = 9, levels = true, accounts = true,
			setup = function(M) M.features = { econ = true } end }
		sim:advance(120)
		local rec = sim:client(2):addon().Orders:Create({ crafter = sim:client(3):guid(), recipe = 2330, count = 1, item = 858 })
		truthy(rec, "the order is placed")
		sim:advance(60)
		sim:client(3):login()
		local crafter = sim:client(3):addon()
		local ok = sim:advanceUntil(function() return crafter.Store:Get("orders", rec.id) ~= nil end, 25 * 60)
		truthy(ok, "the order came with the level \"always\"")
		isNil(crafter.Sync.state.open.orders, "no page asked for it")
		local row = crafter.Orders:Get(rec.id)
		eq(row and row.state, "requested")
		truthy(row and row.forMe, "an order for this crafter")
	end)

	it("a provider with nothing newer in the sets asked for says so, and the asker does not ask again", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 }, seed = 21, levels = true }
		for i = 1, 2 do write(sim:client(i)) end
		sim:advance(40)
		sim:client(3):login()
		sim:advance(120)
		truthy(has(sim, 3, "accounts", 1) and has(sim, 3, "accounts", 2))
		-- an author changes a page's set only: the newcomer is behind on the group, but not on the level "always"
		local S = sim:client(2):addon().Store
		truthy(S:Put("contacts", sim:client(2):guid(), { battleTag = "New#2", n = 9 }))
		sim:client(3):logout()
		sim:advance(30)
		sim:client(3):login()
		sim:advance(25 * 60)
		local st = sim:client(3):addon().Sync.state.stats
		truthy(st.nothingNewHeard >= 1, "the provider answered \"nothing newer\"")
		eq(st.silences, 0, "no provider counted as silent")
		eq(st.tooManyTries, 0, "no group given up")
		falsy(has(sim, 3, "contacts", 1), "the page's set is still not asked for")
	end)

	it("without the levels every set comes, as before", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 }, seed = 7 }
		for i = 1, 2 do write(sim:client(i)) end
		sim:advance(40)
		sim:client(3):login()
		local ok = sim:advanceUntil(function() return has(sim, 3, "contacts", 1) and has(sim, 3, "contacts", 2) end, 120)
		truthy(ok)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the level \"always\" (SPEC-28 §12 point 3)", function()
	it("holds the presence's records, bank requests, raid events and announcements, the guild's switches and what raises notices", function()
		local Sync = A().Sync
		for _, set in ipairs({ "accounts", "bankreq", "raidev", "news", "motd", "guildcfg", "community",
			"orders", "auction", "board", "goals" }) do
			truthy(Sync.ALWAYS[set], set)
			notNil(A().Store.SETS[set], set .. " is a set")
		end
		for _, set in ipairs({ "recipes", "bank", "quests", "handbook", "buildkit", "polls", "contacts" }) do
			falsy(Sync.ALWAYS[set], set .. " waits for its page")
		end
	end)

	it("every page's sets are real sets, and every set outside the level is on a page", function()
		local S, shown = A().Store, {}
		for key, sets in pairs(Shell().PAGE_SETS) do
			for _, set in ipairs(sets) do
				notNil(S.SETS[set], key .. ": " .. set)
				shown[set] = true
			end
		end
		for _, set in ipairs(S.SET_ORDER) do
			if not (S.IsVolatile(set) or S.IsOfficerTool(set) or A().Sync.ALWAYS[set]) then
				truthy(shown[set], set .. " has a page that asks for it")
			end
		end
	end)

	it("Sync.Wanted: always, or once a page opened; everything without the levels", function()
		local Sync = A().Sync
		Sync.LEVELS = true
		truthy(Sync.Wanted("accounts"))
		falsy(Sync.Wanted("recipes"))
		Sync:Want({ "recipes" })
		truthy(Sync.Wanted("recipes"))
		Sync.LEVELS = false
		truthy(Sync.Wanted("quests"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a page that waits says so (SYN-21)", function()
	before_boot(function()
		Mock.guild.Set{ name = "Accord", myRank = 3 }
		AzerothAccordDB = { schemaVersion = 4, settings = { guildPanel = true } }
	end)

	local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

	it("opening the roster asks for its sets; while they come the sync state and the refresh button say so", function()
		local Sync = A().Sync
		Sync.LEVELS = true
		local asked, loading = {}, true
		local want = Sync.Want
		Sync.Want = function(self, sets) for _, s in ipairs(sets) do asked[s] = true end return want(self, sets) end
		Sync.Loading = function() return loading end
		Mock.communities.Open()
		A().GuildTab:ShowPanel()
		truthy(Shell():Select("roster"))
		deepEq(asked, { contacts = true, coplay = true, likes = true })
		deepEq(Sync:OpenSets(), { "contacts", "coplay", "likes" })
		truthy(Shell().loading, "the page is loading")
		truthy(Shell().StatusText():find(L()["STATUS_LOADING_PAGE"], 1, true), Shell().StatusText())
		truthy(Shell().content.bar.refresh:IsEnabled(), "a click still asks again")
		loading = false
		A().Bus:Emit("SYNC_LOADING")
		falsy(Shell().loading, "it stopped")
		falsy(Shell().StatusText():find(L()["STATUS_LOADING_PAGE"], 1, true))
	end)

	it("a page of local data asks for nothing and never loads", function()
		local Sync = A().Sync
		Sync.LEVELS = true
		Mock.communities.Open()
		A().GuildTab:ShowPanel()
		local calls = 0
		Sync.Want = function() calls = calls + 1 return false end
		truthy(Shell():Select("settings:settings"))
		eq(calls, 0)
		falsy(Shell().PageLoading())
	end)
end)
