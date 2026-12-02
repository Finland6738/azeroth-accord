-- Search and item tooltips (M19.3; SPEC-23 §2.2, §2.3). Its done-when: an item held by two characters shows both in its
-- tooltip with their places; the search finds it on the guild bank too. Also: the parts are collected in the background
-- per GUID, never needing Accord's window; a hidden character is left out; the shopping list's "N more needed"; the
-- Search page; the switch; nothing is sent.
local function A() return AzerothAccord end
local function S() return AzerothAccord.ItemSearch end
local function V() return AzerothAccord.ItemSearchView end

local ME, HORDE = "Player-1-0000A001", "Player-1-0000B002"
local LINEN, SILK, WOOL = 2589, 4306, 2592
local DAY = 86400

local function setup(features)
	return function(M)
		M.features = features or { personal = true }
		M.player.faction, M.player.race, M.player.raceFile, M.player.raceId = "Alliance", "Human", "Human", 1
		M.player.classFile, M.player.classId = "PALADIN", 2
		M.player.name, M.player.level = "Aria", 42
		M.containers.Set(0, { { LINEN, 20 }, { WOOL, 5 } })
		M.containers.Set(6, { { LINEN, 7 } })              -- a bank tab
		M.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		M.items.info[SILK] = { name = "Silk Cloth", quality = 1, icon = 132905 }
		M.items.info[WOOL] = { name = "Wool Cloth", quality = 1, icon = 132911 }
		for id in pairs(M.items.info) do M.items.cached[id] = true end
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 42, class = "PALADIN", online = true },
		} }
	end
end

-- The Horde character of the same account, outside the guild: linen in its bags and in its mail.
local function asHorde()
	Mock.Relog(3600, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = HORDE, "Grom", 17
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Horde", "Orc", "Orc", 2
		Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		Mock.containers.bags = {}
		Mock.containers.Set(0, { { LINEN, 3 } })
		Mock.guild.Leave()
	end)
	Mock.Advance(5)
	Mock.mail.messages = { { daysLeft = 20, items = { { LINEN, 2 } } } }
	Mock.mail.Open()
	Mock.mail.Close()
end

local function asAria()
	Mock.Relog(60, function()
		Mock.player.guid, Mock.player.name, Mock.player.level = ME, "Aria", 42
		Mock.player.faction, Mock.player.race, Mock.player.raceFile, Mock.player.raceId = "Alliance", "Human", "Human", 1
		Mock.player.classFile, Mock.player.classId = "PALADIN", 2
		Mock.containers.bags = {}
		Mock.containers.Set(0, { { LINEN, 20 }, { WOOL, 5 } })
		Mock.containers.Set(6, { { LINEN, 7 } })
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", rank = 3, guid = ME, level = 42, class = "PALADIN", online = true },
		} }
	end)
	Mock.Advance(5)
end

-- The guild bank snapshot of M5, as BankRequests reads it.
local function guildBank(items)
	A().BankRequests.BankItems = function()
		local out = {}
		for id, n in pairs(items) do out[id] = { itemID = id, available = n, time = GetServerTime() - 2 * DAY } end
		return out
	end
	A().ItemSearch:Forget()
end

local function texts(lines)
	local out = {}
	for _, l in ipairs(lines) do out[#out + 1] = l.right and (l.left .. " " .. l.right) or l.left end
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.3", function()
	before_boot(setup())

	it("an item held by two characters shows both in its tooltip with their places", function()
		Mock.Advance(5)
		Mock.containers.OpenBank()
		Mock.containers.CloseBank()
		asHorde()
		asAria()
		local lines = Mock.ShowItemTooltip(LINEN)
		local text = table.concat(lines, "\n")
		contains(text, "Aria 27 (Bags 20, Bank 7)")
		contains(text, "Grom 5 (Bags 3, Mail 2)")
		contains(text, "Total 32")
		-- the character logged in comes first
		truthy(text:find("Aria", 1, true) < text:find("Grom", 1, true))
		-- an item nobody holds adds nothing to the game's tooltip
		eq(#Mock.ShowItemTooltip(SILK), 0)
	end)

	it("the search finds it in the bags, banks and mail and on the guild bank too", function()
		Mock.Advance(5)
		Mock.containers.OpenBank()
		Mock.containers.CloseBank()
		asHorde()
		asAria()
		guildBank({ [LINEN] = 40, [SILK] = 12 })
		local r = S():Search("linen")
		eq(#r.rows, 1)
		local row = r.rows[1]
		eq(row.item, LINEN); eq(row.name, "Linen Cloth")
		eq(row.n, 32); eq(row.guild, 40)
		eq(#row.chars, 2)
		eq(row.chars[1].guid, ME); eq(row.chars[1].bags, 20); eq(row.chars[1].bank, 7)
		eq(row.chars[2].guid, HORDE); eq(row.chars[2].mail, 2)
		-- an item only the guild bank holds
		r = S():Search("SILK")
		eq(#r.rows, 1); eq(r.rows[1].n, 0); eq(r.rows[1].guild, 12)
		-- by id and by link
		eq(S():Search(tostring(WOOL)).rows[1].item, WOOL)
		eq(S():Search("|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r").rows[1].item, LINEN)
		-- "cloth" finds the three
		eq(#S():Search("cloth").rows, 3)
		-- the tooltip names the guild bank with the age of its snapshot
		contains(texts(S():TipLines(LINEN)), "Guild bank 40 · ")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("collected in the background", function()
	before_boot(setup())

	it("never needs Accord's window, and keeps each part's time per GUID", function()
		Mock.Advance(5)
		asHorde()
		asAria()
		falsy(A().Shell and A().Shell.frame and A().Shell.frame:IsShown(), "the window never opened")
		local h = S():Holders(LINEN)
		eq(#h.chars, 2)
		local grom = h.chars[2]
		eq(grom.guid, HORDE)
		local inv = A().Config.db.personal.inventory
		local e
		for _, list in pairs(inv) do if list[HORDE] then e = list[HORDE] end end
		truthy(e.bagsAt and e.mailAt, "bags and mail, each with its time")
		isNil(e.bankAt, "the bank never opened with Grom")
		-- an old read shows its age in the tooltip
		e.bagsAt = GetServerTime() - 3 * DAY
		S():Forget()
		contains(texts(S():TipLines(LINEN)), "Grom 5 (Bags 3, Mail 2) · ")
	end)

	it("leaves out a hidden character", function()
		Mock.Advance(5)
		asHorde()
		asAria()
		truthy(A().Characters:Hide(HORDE, true))
		S():Forget()
		local text = texts(S():TipLines(LINEN))
		falsy(text:find("Grom", 1, true))
		eq(#S():Search("linen").rows[1].chars, 1)
	end)

	it("sends nothing", function()
		Mock.Advance(5)
		Mock.chat.ClearSent()
		asHorde()
		asAria()
		S():Search("linen")
		Mock.ShowItemTooltip(LINEN)
		Mock.Advance(5)
		for _, m in ipairs(Mock.chat.sent) do
			falsy(tostring(m.text or m.message or m[2] or ""):find("2589", 1, true), "no item of the inventory travels")
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the shopping list (M13.4)", function()
	before_boot(setup({ personal = true, econ = true }))

	it("says how many more a missing material needs", function()
		Mock.Advance(5)
		local Shop = A().Shopping
		Shop.List = function() return { { recipe = 1, n = 1 } } end
		Shop.Compute = function()
			return { rows = { { item = SILK, need = 10, owned = 4, missing = 6 }, { item = LINEN, need = 2, owned = 20, missing = 0 } } }
		end
		S():Forget()
		contains(texts(S():TipLines(SILK)), "Shopping list: 6 more needed")
		falsy(texts(S():TipLines(LINEN)):find("Shopping", 1, true))
		local lines = table.concat(Mock.ShowItemTooltip(SILK), "\n")
		contains(lines, "Shopping list: 6 more needed")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Search page", function()
	before_boot(setup())

	it("shows one row per item with its places, from the search box", function()
		Mock.Advance(5)
		asHorde()
		asAria()
		guildBank({ [SILK] = 12 })
		truthy(V():Open())
		Mock.Advance(1)
		contains(V().frame.summary:GetText(), "Type an item name")
		V():SetSearch("cloth")
		eq(#V().result.rows, 3)
		contains(V().frame.summary:GetText(), "3 items found")
		local linen
		for _, r in ipairs(V().result.rows) do if r.item == LINEN then linen = r end end
		contains(V().WhereText(linen), "Aria 20")
		contains(V().WhereText(linen), "Grom 5")
		V():SetSearch("nothing like this")
		eq(#V().result.rows, 0)
		truthy(V().frame.empty:IsShown())
	end)

	it("stops searching again for an item the client never loads (PER-04)", function()
		Mock.containers.Set(1, { { 99999, 1 } })   -- gone from the game: no name ever comes
		Mock.Advance(5)
		truthy(V():Open())
		Mock.Advance(1)
		V():SetSearch("cloth")
		eq(V().result.loading, 1)
		local drawn = V().drawn
		Mock.Advance(30)
		truthy(V().drawn - drawn <= V().RETRY_MAX, "at most RETRY_MAX searches again, not one a second")
		eq(#V().result.rows, 2, "the items that load are found")
		-- another text tries again
		drawn = V().drawn
		V():SetSearch("linen")
		Mock.Advance(30)
		truthy(V().drawn - drawn <= V().RETRY_MAX + 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch personal off", function()
	before_boot(setup({ personal = false }))

	it("no rows, no tooltip lines, no page", function()
		Mock.Advance(5)
		eq(#S():Search("linen").rows, 0)
		eq(#S():TipLines(LINEN), 0)
		eq(#Mock.ShowItemTooltip(LINEN), 0)
		falsy(V():Open())
	end)
end)
