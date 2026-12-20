-- Who in the guild crafts an item and who wants it, in the game's item tooltip (#498, review I-03; SPEC-23 §2.3.1).
-- Done when: a tooltip shows at most three names of each list then "+N"; the lookup is cached per item (1,000 tooltips,
-- one lookup) and dropped when the data change; the player's own characters and wishes are not listed; in combat and in an
-- instance nothing is searched; a failing source never breaks the tooltip; nothing is sent.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function G() return AzerothAccord.ItemGuild end

local ME = "Player-1-0000A001"
local BOB, ANN, CID, DAN, EVE, GONE = "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000C1D", "Player-1-00000D0D",
	"Player-1-00000E0E", "Player-1-0000DEAD"
local ALCHEMY = 171
local POTION, PITEM, LINEN = 2330, 118, 2589
local DAY = 86400

local function setup(features)
	return function(M)
		M.features = features or { econ = true }
		M.spells.known[POTION] = { name = "Minor Healing Potion", icon = 1 }
		M.items.info[PITEM] = { name = "Minor Healing Potion", icon = 2 }
		M.items.info[LINEN] = { name = "Linen Cloth", icon = 3 }
		M.items.cached[PITEM], M.items.cached[LINEN] = true, true
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", level = 60, class = "PALADIN", rank = 3, guid = ME, online = true },
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
			{ name = "Ann", level = 50, class = "PRIEST", rank = 3, guid = ANN, online = false },
			{ name = "Cid", level = 40, class = "ROGUE", rank = 3, guid = CID, online = true },
			{ name = "Dan", level = 40, class = "DRUID", rank = 3, guid = DAN, online = true },
			{ name = "Eve", level = 40, class = "HUNTER", rank = 3, guid = EVE, online = false },
		} }
	end
end

local function now() return GetServerTime() end
local function day(days) return tonumber(date("!%Y%m%d", now() + days * DAY)) end

local function craft(guid)
	local id = guid .. ":" .. ALCHEMY
	local R = A().Recipes
	S():Records("recipes")[id] = { id = id, author = guid, rev = 1, time = now() - 3600, char = guid, skillLine = ALCHEMY,
		name = "Alchemy", rank = 200, maxRank = 300, ids = R.Encode({ POTION }), n = 1 }
	A().Roster:MarkDirty()
	A().Crafters:MarkDirty()
	A().Bus:Emit("RECIPES_UPDATED", guid, ALCHEMY, "shared")
end

-- The materials cache says the recipe makes the item.
local function makes()
	A().Config.db.account.reagents = { [POTION] = { out = PITEM, made = 1, r = { { LINEN, 1 } }, at = now(), build = 1 } }
	A().Bus:Emit("REAGENTS_CHANGED", POTION)
end

local function wish(guid, item, days)
	S():Records("wish")["W:" .. guid] = { id = "W:" .. guid, author = guid, rev = 1, time = now(),
		e = { { i = item, n = 2, u = day(days or 10) } } }
	A().Bus:Emit("WISHLIST_CHANGED", guid)
end

local function tip(item) return table.concat(Mock.ShowItemTooltip(item) or {}, "\n") end

---------------------------------------------------------------------------------------------------------------------
describe("the crafters in the tooltip", function()
	before_boot(setup())

	it("lists up to three names, online first, then +N", function()
		makes()
		craft(ANN) craft(BOB) craft(CID) craft(DAN)
		local text = tip(PITEM)
		truthy(text:find("Guild crafters Bob, Cid, Dan +1", 1, true), text)
		eq(select(2, text:gsub("Guild crafters", "")), 1)
	end)

	it("does not list the player's own characters, and says nothing when nobody crafts it", function()
		makes()
		craft(ME)
		eq(tip(PITEM), "")
		craft(ANN)
		truthy(tip(PITEM):find("Guild crafters Ann", 1, true))
	end)

	it("says nothing for an item no known recipe makes", function()
		craft(ANN)
		eq(tip(PITEM), "")
		eq(tip(LINEN), "")
	end)

	it("sends nothing and raises no error", function()
		makes() craft(ANN)
		tip(PITEM)
		eq(#Mock.chat.sent, 0)
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who wants it", function()
	before_boot(setup())

	it("lists the other members' live wishes, at most three", function()
		wish(BOB, LINEN) wish(ANN, LINEN) wish(CID, LINEN) wish(DAN, LINEN) wish(EVE, PITEM)
		local text = tip(LINEN)
		truthy(text:find("Guild wants it Bob, Cid, Dan +1", 1, true), text)
		truthy(tip(PITEM):find("Guild wants it Eve", 1, true))
	end)

	it("never lists the player's own wish, an expired one or a character that left", function()
		wish(ME, LINEN)
		eq(tip(LINEN), "")
		S():Records("wish")["W:" .. BOB] = { id = "W:" .. BOB, author = BOB, rev = 1, time = now(), e = { { i = LINEN, n = 1, u = day(-1) } } }
		A().Bus:Emit("WISHLIST_CHANGED", BOB)
		eq(tip(LINEN), "")
		wish(GONE, LINEN)
		eq(tip(LINEN), "")
	end)

	it("shows what the guild still needs, as the Demand page sums it", function()
		local D = A().Demand
		local real = D.Compute
		D.Compute = function() return { rows = { { item = LINEN, need = 40 } }, orders = 1, unknown = 0 } end
		A().Bus:Emit("DEMAND_CHANGED")
		truthy(tip(LINEN):find("Guild needs 40", 1, true))
		D.Compute = real
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the cost", function()
	before_boot(setup())

	it("does one lookup for an item shown a thousand times, and starts again when the data change", function()
		makes() craft(ANN) wish(BOB, PITEM)
		local g = G().state
		local before = g.builds
		for _ = 1, 1000 do Mock.ShowItemTooltip(PITEM) end
		eq(g.builds - before, 1)
		eq(g.lookups >= 1000, true)
		wish(CID, PITEM)
		Mock.ShowItemTooltip(PITEM)
		eq(g.builds - before, 2)
		craft(DAN)
		Mock.ShowItemTooltip(PITEM)
		eq(g.builds - before, 3)
	end)

	it("keeps a bounded cache", function()
		for item = 1, G().CACHE_MAX + 20 do G():Lines(item) end
		truthy(G().state.count <= G().CACHE_MAX)
	end)

	it("in combat and in an instance searches nothing but answers from a ready cache", function()
		makes() craft(ANN)
		local g = G().state
		Mock.world.inCombat = true
		local b = g.builds
		eq(tip(PITEM), "", "no cache: no line, no search")
		eq(g.builds, b)
		Mock.world.inCombat = false
		truthy(tip(PITEM):find("Ann", 1, true))
		Mock.world.inCombat = true
		truthy(tip(PITEM):find("Ann", 1, true), "a ready cache still answers")
		Mock.world.inCombat = false
		Mock.world.inInstance = true
		G():Forget()
		b = g.builds
		eq(tip(PITEM), "")
		eq(g.builds, b)
		Mock.world.inInstance = false
	end)

	it("a source that fails leaves the tooltip as the game made it", function()
		makes() craft(ANN)
		local W = A().Wishlist
		local real = W.Wanting
		W.Wanting = function() error("broken") end
		G():Forget()
		eq(tip(PITEM), "")
		W.Wanting = real
		eq(#Mock.errors, 0)
	end)

	it("outside a guild adds nothing", function()
		makes() craft(ANN)
		Mock.guild.Leave()
		G():Forget()
		eq(tip(PITEM), "")
	end)
end)
