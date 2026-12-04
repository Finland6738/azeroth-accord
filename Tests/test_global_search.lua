-- The global search (issue #486, review U-03; SPEC-04 §9): every kind of result is found; the pages of the officers never
-- show to a member; a click opens the page on that row; the search waits for the last key; empty data raises nothing.
local function A() return AzerothAccord end
local function G() return AzerothAccord.GlobalSearch end
local function V() return AzerothAccord.GlobalSearchView end
local function Shell() return AzerothAccord.Shell end
local function S() return AzerothAccord.Store end
local function L() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true) end

local ME, BOB, ANN, ALT = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000A17"
local LINEN, SILK = 2589, 4306
local ALCHEMY, POTION = 171, 2330

local function setup(rank, features)
	return function(M)
		M.features = features or { econ = true }
		M.items.info[LINEN] = { name = "Linen Cloth", icon = 132889 }
		M.items.info[SILK] = { name = "Silk Cloth", icon = 132905 }
		M.items.cached[LINEN], M.items.cached[SILK] = true, true
		M.spells.known[POTION] = { name = "Minor Healing Potion", icon = 1330 }
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Aria", rank = rank or 3, guid = ME, level = 42, class = "PALADIN", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 50, class = "MAGE", online = true },
			{ name = "Annika", rank = 4, guid = ANN, level = 60, class = "PRIEST", online = false },
		} }
	end
end

-- Bob has an alt outside the guild, Zork.
local function altOfBob()
	S():Records("accounts")[BOB] = { id = BOB, author = BOB, rev = 1, time = GetServerTime(), token = "T", main = BOB,
		chars = { { guid = BOB, name = "Bob", level = 50 }, { guid = ALT, name = "Zork", level = 12 } } }
	A().Accounts:MarkDirty()
	G():Invalidate()
end

local function bobsRecipe()
	local id = BOB .. ":" .. ALCHEMY
	S():Records("recipes")[id] = { id = id, author = BOB, rev = 1, time = GetServerTime() - 60, char = BOB, skillLine = ALCHEMY,
		name = "Alchemy", rank = 200, maxRank = 300, ids = A().Recipes.Encode({ POTION }), n = 1 }
	A().Roster:MarkDirty()
	A().Crafters:MarkDirty()
end

local function guildBank(items)
	A().BankRequests.BankItems = function()
		local out = {}
		for item, n in pairs(items) do out[item] = { itemID = item, available = n, time = GetServerTime() } end
		return out
	end
	G():Invalidate()
end

-- Annika and Bob wish for silk (records as the sync keeps them).
local function wishes()
	local day = tonumber(date("!%Y%m%d", GetServerTime() + 14 * 86400))
	for _, guid in ipairs({ ANN, BOB }) do
		S():Records("wish")["W:" .. guid] = { id = "W:" .. guid, author = guid, rev = 1, time = GetServerTime(),
			e = { { i = SILK, n = 2, u = day } } }
	end
	G():Invalidate()
end

-- Aria orders two potions from Bob.
local function orders()
	local rec = A().Orders:Create({ crafter = BOB, recipe = POTION, count = 2 })
	truthy(rec)
	G():Invalidate()
	return rec
end

local function group(result, kind)
	for _, g in ipairs(result.groups) do
		if g.kind == kind then return g end
	end
	return nil
end

local function names(g)
	local out = {}
	for i, r in ipairs(g and g.rows or {}) do out[i] = r.name end
	return out
end

local function everything()
	altOfBob()
	bobsRecipe()
	guildBank({ [LINEN] = 40 })
	wishes()
	orders()
end

---------------------------------------------------------------------------------------------------------------------
describe("what a search finds (#486)", function()
	before_boot(setup())

	it("finds a page by its translated name and by the words of its help", function()
		local pages = group(G():Search(L()["VIEW_ROSTER"]), "pages")
		eq(pages.rows[1].key, "roster")
		eq(pages.rows[1].info, L()["NAV_GUILD"])
		-- a word only the help sentence of the page says
		local help = G():Search("licence")
		eq(group(help, "pages").rows[1].key, "settings:info")
		-- two letters search the names only
		isNil(group(G():Search("zz"), "pages"))
	end)

	it("finds members, and their alts by their own name or the main's", function()
		altOfBob()
		local g = group(G():Search("annik"), "members")
		deepEq(names(g), { "Annika" })
		eq(g.rows[1].guid, ANN)
		g = group(G():Search("zork"), "members")
		deepEq(names(g), { "Zork" })
		eq(g.rows[1].guid, BOB, "an alt outside the guild opens the card of one inside")
		contains(g.rows[1].info, L()["GSK_ALT_OUT"]:format("Bob"))
		deepEq(names(group(G():Search("bob"), "members")), { "Bob", "Zork" })
	end)

	it("finds a recipe and says how many can craft it", function()
		bobsRecipe()
		local g = group(G():Search("healing pot"), "recipes")
		deepEq(names(g), { "Minor Healing Potion" })
		eq(g.rows[1].id, POTION)
		eq(g.rows[1].info, L()["GSK_CRAFTERS"]:format(1))
	end)

	it("finds the items of the guild bank, the open orders and the wishlists", function()
		guildBank({ [LINEN] = 40 })
		wishes()
		orders()
		local r = G():Search("cloth")
		eq(group(r, "bank").rows[1].info, L()["GSK_IN_BANK"]:format(40))
		eq(group(r, "wishlist").rows[1].item, SILK)
		eq(group(r, "wishlist").rows[1].info, L()["GSK_WANTED"]:format(2))
		eq(group(G():Search("potion"), "orders").rows[1].info, L()["ORD_PARTIES"]:format("Aria", "Bob"))
	end)

	it("keeps a group to CAP rows and counts the rest", function()
		local items = {}
		for i = 1, 12 do
			Mock.items.info[9000 + i] = { name = ("Test Ore %02d"):format(i) }
			Mock.items.cached[9000 + i] = true
			items[9000 + i] = 1
		end
		guildBank(items)
		local g = group(G():Search("test ore"), "bank")
		eq(#g.rows, G().CAP); eq(g.total, 12); eq(g.more, 12 - G().CAP)
		eq(g.rows[1].name, "Test Ore 01")
	end)

	it("reads each kind once, not at every key, and again when its data changes", function()
		altOfBob()
		G():Search("an")
		local before = G().builds.members
		G():Search("ann")
		G():Search("annik")
		eq(G().builds.members, before)
		A().Bus:Emit("ROSTER_UPDATED")
		G():Search("annik")
		eq(G().builds.members, before + 1)
	end)

	it("says short under MIN characters and none when nothing matches", function()
		eq(G():Search("a").status, "short")
		eq(G():Search("   ").status, "short")
		eq(G():Search(nil).status, "short")
		local r = G():Search("qqqqzzzz")
		eq(r.status, "none"); eq(#r.groups, 0)
	end)

	it("searches only the pages in combat", function()
		everything()
		Mock.world.inCombat = true
		local r = G():Search("bob")
		truthy(r.combat)
		isNil(group(r, "members"))
		notNil(group(G():Search(L()["VIEW_ROSTER"]), "pages"))
		Mock.world.inCombat = false
		notNil(group(G():Search("bob"), "members"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the pages of the officers", function()
	-- every officers page the search gives for the destination's name and for the names a guild master's tabs have
	local function officerPages()
		local queries = { L()["NAV_OFFICERS"], L()["OFF_PAGE_QUEUE"], L()["VIEW_OFFICERS"] }
		local out = {}
		for _, text in ipairs(queries) do
			local g = group(G():Search(text), "pages")
			for _, row in ipairs(g and g.rows or {}) do
				if row.key:find("^officers") then out[#out + 1] = row.key end
			end
		end
		return out
	end

	describe("for a member", function()
		before_boot(setup(3))
		it("are never in the results", function()
			falsy(A().OfficersView.Allowed())
			eq(#officerPages(), 0)
		end)
	end)

	describe("for the guild master", function()
		before_boot(setup(0))
		it("are found, first by the destination's name", function()
			truthy(A().OfficersView.Allowed())
			truthy(#officerPages() > 0)
			truthy(group(G():Search(L()["NAV_OFFICERS"]), "pages").rows[1].key:find("^officers"))
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a kind whose page does not show", function()
	before_boot(setup(3, { econ = false }))
	it("has no rows", function()
		wishes()
		A().Orders.List = function()   -- even if the data gave rows, a hidden page has none
			return { { id = "O:x:1", recipeName = "Minor Healing Potion", buyerName = "Aria", crafterName = "Bob" } }
		end
		local r = G():Search("silk")
		isNil(group(r, "wishlist"))
		isNil(group(G():Search("potion"), "orders"))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the panel", function()
	before_boot(setup())

	local function openWith(text)
		truthy(V():Open(text))
		return V().frame
	end

	local function row(kind)
		for _, r in ipairs(V().rows) do
			if r.kind == kind and not r.head and not r.more then return r end
		end
		return nil
	end

	it("opens from the title bar of the window and closes on a second click", function()
		Shell():Toggle()
		local button = A().Window.frame.titleBar.find
		button:Click()
		truthy(V():IsShown())
		eq(V().frame:GetParent(), Shell().content)
		contains(V().frame.table.empty:GetText(), L()["GSK_HINT"])
		button:Click()
		falsy(V():IsShown())
	end)

	it("opens the window when it is closed", function()
		openWith("")
		truthy(Shell():IsShown())
		truthy(V():IsShown())
	end)

	it("waits for the last key before it searches", function()
		openWith("")
		local calls = {}
		local real = G().Search
		G().Search = function(self, text) calls[#calls + 1] = text return real(self, text) end
		local edit = V().frame.field.edit
		edit:SetText("an")
		Mock.Advance(V().DEBOUNCE / 2)
		edit:SetText("ann")
		Mock.Advance(V().DEBOUNCE / 2)
		edit:SetText("annik")
		eq(#calls, 0)
		Mock.Advance(V().DEBOUNCE + 0.1)
		G().Search = real
		deepEq(calls, { "annik" })
		eq(row("members").name, "Annika")
	end)

	it("drops a search still waiting when it closes", function()
		openWith("")
		V().frame.field.edit:SetText("annik")
		local calls = 0
		local real = G().Search
		G().Search = function(...) calls = calls + 1 return real(...) end
		V():Close()
		Mock.Advance(1)
		G().Search = real
		eq(calls, 0)
	end)

	it("a click on a page opens it and closes the panel", function()
		openWith(L()["VIEW_REPUTATION"])
		truthy(V():OpenRow(row("pages")))
		falsy(V():IsShown())
		eq(Shell().selected, "reputation")
	end)

	it("a click on a member opens the Roster on its row with the card", function()
		openWith("annik")
		truthy(V():OpenRow(row("members")))
		eq(Shell().selected, "roster")
		eq(A().RosterView.selected, ANN)
		truthy(A().MemberCard:IsShown())
	end)

	it("a member hidden by the Roster's search is still shown", function()
		Shell():OpenView("roster")
		A().RosterView:SetSearch("bob")
		openWith("annik")
		V():OpenRow(row("members"))
		eq(A().RosterView.selected, ANN)
		eq(A().RosterView:Model().search, "")
	end)

	it("a click on a recipe opens who can craft it", function()
		bobsRecipe()
		openWith("healing")
		truthy(V():OpenRow(row("recipes")))
		eq(Shell().selected, "professions")
		eq(A().RecipeView.mode, "craft")
		eq(A().RecipeView.craft.query, "Minor Healing Potion")
	end)

	it("a click on an item opens the bank or the wishlist on that name", function()
		guildBank({ [LINEN] = 40 })
		wishes()
		openWith("linen")
		truthy(V():OpenRow(row("bank")))
		eq(Shell().selected, "bank")
		eq(A().BankView.mode, "requests")
		eq(A().BankView.search, "Linen Cloth")
		eq(Shell().searchText.bank, "Linen Cloth")
		openWith("silk")
		truthy(V():OpenRow(row("wishlist")))
		eq(Shell().selected, "market")
		eq(A().MarketView.search, "Silk Cloth")
	end)

	it("a click on an order opens the orders page", function()
		local rec = orders()
		openWith("potion")
		truthy(V():OpenRow(row("orders")))
		eq(Shell().selected, "orders")
		eq(A().OrdersView.selected, rec.id)
	end)

	it("Enter opens the first result at once", function()
		openWith("")
		V().frame.field.edit:SetText(L()["VIEW_REPUTATION"])
		truthy(V():Enter())
		eq(Shell().selected, "reputation")
	end)

	it("a page of the rail closes it", function()
		openWith("annik")
		Shell():Select("reputation")
		falsy(V():IsShown())
	end)

	it("a title or a count row opens nothing", function()
		openWith("annik")
		falsy(V():OpenRow(V().rows[1]))
		truthy(V():IsShown())
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("empty data", function()
	before_boot(function(M)
		M.features = { econ = true }
		M.guild.Set{ name = "Accord", myRank = 3, members = {} }
	end)

	it("raises nothing", function()
		for _, text in ipairs({ "", "a", "ab", "linen cloth", "|cff|h[x]|h|r", "%[(.-", "   x   y   " }) do
			notNil(G():Search(text).status, text)
		end
		truthy(V():Open("linen"))
		eq(#V().rows, 0)
		contains(V().frame.table.empty:GetText(), L()["GSK_NONE"]:format("linen"))
		falsy(V():Enter())
	end)
end)
