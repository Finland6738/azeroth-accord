-- Gathering, Fishing, Lockpicking and the Forever skills (M17.6; SPEC-21 §4.5-§4.7, §8, §12): each skill shows the band
-- of the character's level and the next one; a node level learned in game persists; "not seen yet" until then; the boxes
-- the account has seen; what raised a Forever skill; zone names only; no address anywhere; the switch off.
local function A() return AzerothAccord end
local function V() return AzerothAccord.LevellingView end
local function G() return AzerothAccord.GatheringView end
local function S() return AzerothAccord.ProfSeen end
local function PD() return AzerothAccord.ProfData end
local function must(v, note) truthy(v, note) return v end

local ME = "Player-1-0000A001"
local MINING, HERB, SKINNING, FISHING, LOCK, CAMPING, FAVOR = 186, 182, 393, 356, 633, 2901, 2902
local COPPER_ORE, TIN_ORE, IRON_ORE = 2770, 2771, 2772
local BOX_LOW, BOX_HIGH, CLOTH = 992001, 992002, 992003
local MINE_SPELL = 2575

local function setup(features, ranks)
	return function(M)
		M.features = features or { econ = true, professions = true }
		M.tradeskill.skillLines = true
		ranks = ranks or {}
		M.tradeskill.own = {
			{ name = "Mining", skillLine = MINING, rank = ranks[MINING] or 87, maxRank = 150 },
			{ name = "Herbalism", skillLine = HERB, rank = ranks[HERB] or 60, maxRank = 75 },
			{ name = "Skinning", skillLine = SKINNING, rank = ranks[SKINNING] or 87, maxRank = 150 },
			{ name = "Fishing", skillLine = FISHING, rank = ranks[FISHING] or 87, maxRank = 150 },
			{ name = "Lockpicking", skillLine = LOCK, rank = ranks[LOCK] or 90, maxRank = 150 },
			{ name = "Camping", skillLine = CAMPING, rank = ranks[CAMPING] or 12, maxRank = 75 },
			{ name = "Merchant's Favor", skillLine = FAVOR, rank = ranks[FAVOR] or 3, maxRank = 75 },
		}
		M.gather.zone = function(continent, x) return ("Zone %d-%d"):format(continent, math.floor(x / 1000)) end
		for id, name in pairs({ [COPPER_ORE] = "Copper Ore", [TIN_ORE] = "Tin Ore", [IRON_ORE] = "Iron Ore",
			[BOX_LOW] = "Small Box", [BOX_HIGH] = "Large Box", [CLOTH] = "Test Cloth" }) do
			M.items.info[id] = { name = name }
			M.items.cached[id] = true
		end
		M.gather.items = { [BOX_LOW] = { "Small Box", "Locked", "Requires Lockpicking (70)" },
			[BOX_HIGH] = { "Large Box", "Requires Lockpicking (125)" },
			[CLOTH] = { "Test Cloth", "Requires Tailoring (50)" } }
		M.spells.known[MINE_SPELL] = { name = "Mining", icon = 1 }
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "WARRIOR", online = true } } }
	end
end

local function ready() Mock.Advance(3) end

local function openPage(line)
	truthy(V():Open(line))
	Mock.Advance(3)
	return V().frame
end

local function rowBy(model, key, value)
	for _, r in ipairs(model.rows) do if r[key] == value then return r end end
	return nil
end

local function hover(name, line)
	Mock.gather.Hover({ name, line })
	Mock.gather.Hover(nil)
end

local function mine(name, items)
	Mock.Fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-1", MINE_SPELL)
	Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", MINE_SPELL)
	local loot = {}
	for i, item in ipairs(items) do loot[i] = { item, "GameObject" } end
	Mock.gather.Loot(loot)
end

---------------------------------------------------------------------------------------------------------------------
describe("the band of the level and the next one (the criterion of M17.6)", function()
	before_boot(setup(nil))

	it("every skill's page shows both", function()
		ready()
		hover("Copper Vein", "Requires Mining (1)")
		hover("Tin Vein", "Requires Mining (65)")
		hover("Iron Deposit", "Requires Mining (125)")
		hover("Peacebloom", "Requires Herbalism (1)")
		hover("Kingsblood", "Requires Herbalism (125)")
		Mock.containers.Set(0, { { BOX_LOW, 1 }, { BOX_HIGH, 1 } })
		Mock.containers.Changed()
		Mock.gather.areas = {}
		local bases = {}
		for _, def in ipairs(PD().Rows("fishing")) do
			Mock.gather.areas[def[1]] = "Area " .. def[1]
			bases[def[2]] = true
		end
		Mock.Advance(6)
		local f = openPage(MINING)
		for _, line in ipairs({ MINING, HERB, SKINNING, FISHING, LOCK, CAMPING, FAVOR }) do
			truthy(V():SetLine(line), tostring(line))
			Mock.Advance(1)
			truthy(f.gather:IsShown(), tostring(line))
			falsy(f.steps:IsShown())
			falsy(f.message:IsShown())
			falsy(f.criterion:IsShown())
			local g = f.gather
			truthy((g.band:GetText() or "") ~= "", "band " .. line)
			truthy((g.now:GetText() or "") ~= "", "now " .. line)
			matches(g.next:GetText(), "^Next: ", "next " .. line)
		end
		V():SetLine(MINING)
		Mock.Advance(1)
		matches(f.gather.band:GetText(), "At skill 87.*orange 63–87.*yellow 38–62.*green 1–37")
		matches(f.gather.now:GetText(), "orange: Tin Vein %(65%)")
		matches(f.gather.next:GetText(), "Iron Deposit %(125%)")
		matches(f.level:GetText(), "^87 / 150")
		V():SetLine(HERB)
		matches(f.gather.now:GetText(), "Peacebloom %(1%)")
		matches(f.gather.next:GetText(), "Kingsblood %(125%)")
		eq(#Mock.errors, 0)
	end)

	it("Skinning: up to which level, where, and the next creatures", function()
		ready()
		local m = must(G().Model(SKINNING))
		eq(PD().SkinMaxLevel(87), 18, "level 18 needs 80, level 19 needs 90")
		matches(m.band, "At skill 87 you can skin creatures up to level 18")
		matches(m.now, "Orange: creature level 17–18")
		matches(m.now, "Level 16–20, in Zone")
		matches(m.next, "Next: creature level 21–25, from skill 105, in Zone")
		local here = must(rowBy(m, "from", 16))
		eq(here.needText, "60–100")
		truthy(#here.zones > 0)
		eq(must(rowBy(m, "from", 21)).colour, "red")
		eq(must(rowBy(m, "from", 1)).colour, "green", "levels 1-5 need 1: green until 101")
	end)

	it("Fishing: the zones the character can fish in on top, the next ones named", function()
		ready()
		local want = {}
		for _, def in ipairs(PD().Rows("fishing")) do
			Mock.gather.areas[def[1]] = "Area " .. def[1]
			if def[2] > 87 and (not want.next or def[2] < want.next) then want.next = def[2] end
			if def[2] <= 87 and (not want.best or def[2] > want.best) then want.best = def[2] end
		end
		local m = must(G().Model(FISHING))
		truthy(m.rows[1].ok)
		eq(m.rows[1].base, want.best, "the hardest zone the character can fish in is first")
		local seenOther = false
		for _, r in ipairs(m.rows) do
			if not r.ok then seenOther = true else falsy(seenOther, "no fishable zone after one too high") end
		end
		matches(m.band, "At skill 87 you can fish in zones that start at 87 or lower")
		matches(m.now, ("from skill %d %%(%d%%%% catch%%): Area"):format(want.best, PD().FishingChance(want.best, 87)))
		matches(m.next, ("^Next: from skill %d: Area"):format(want.next))
		local withFish = 0
		for _, r in ipairs(m.rows) do if r.fishText ~= "" then withFish = withFish + 1 end end
		truthy(withFish > 0, "the fish of the cooking recipes")
	end)

	it("a skill not learned is shown from 1, without colours", function()
		ready()
		Mock.tradeskill.own = { { name = "Mining", skillLine = MINING, rank = 87, maxRank = 150 } }
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(1)
		local m = must(G().Model(SKINNING))
		matches(m.extra, "Not learned")
		eq(m.rows[1].colourText, "")
		isNil(G().Model(CAMPING), "a Forever skill the character has not is not listed")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("node levels learned in game", function()
	before_boot(setup())

	it("not seen yet, then the tooltip's level, kept across a reload", function()
		ready()
		local m = must(G().Model(MINING))
		eq(must(rowBy(m, "item", TIN_ORE)).levelText, "not seen yet")
		matches(m.next, "not seen yet")
		truthy(#rowBy(m, "item", TIN_ORE).zones > 0, "places from the tables, as zone names")
		hover("Tin Vein", "Requires Mining (65)")
		local e = must(A().Config.db.account.prof.nodes["Tin Vein"])
		eq(e.req, 65)
		eq(e.l, MINING)
		Mock.Reload()
		ready()
		eq(S():Nodes(MINING)["Tin Vein"].req, 65, "it persists")
		m = G().Model(MINING)
		local row = must(rowBy(m, "node", "Tin Vein"))
		eq(row.levelText, "65")
		eq(row.colour, "orange")
		eq(#Mock.errors, 0)
	end)

	it("a gathered node joins the row of what it gives; only an upper bound until its level is seen", function()
		ready()
		hover("Tin Vein", "Mining")
		isNil(A().Config.db.account.prof.nodes["Tin Vein"].req)
		eq(must(rowBy(G().Model(MINING), "node", "Tin Vein")).levelText, "not seen yet")
		mine("Tin Vein", { TIN_ORE })
		local row = must(rowBy(G().Model(MINING), "item", TIN_ORE))
		eq(row.node, "Tin Vein")
		eq(row.levelText, "<= 87")
		eq(row.colourText, "you can gather it")
		hover("Tin Vein", "Requires Mining (65)")
		row = rowBy(G().Model(MINING), "item", TIN_ORE)
		eq(row.levelText, "65")
		eq(row.gathers, "Tin Ore")
		local names = 0
		for _, r in ipairs(G().Model(MINING).rows) do if r.node == "Tin Vein" then names = names + 1 end end
		eq(names, 1, "one row, not a second one for the node")
	end)

	it("the gathering spell alone makes a node known; a chest with ore does not", function()
		ready()
		mine("Copper Vein", { COPPER_ORE })
		eq(S():Nodes(MINING)["Copper Vein"].max, 87)
		Mock.Fire("UNIT_SPELLCAST_SENT", "player", "Battered Chest", "Cast-2", 3365)
		Mock.gather.Loot({ { COPPER_ORE, "GameObject" } })
		isNil(S():Nodes(MINING)["Battered Chest"])
		Mock.Fire("UNIT_SPELLCAST_SENT", "player", "Kobold", "Cast-3", MINE_SPELL)
		Mock.gather.Loot({ { COPPER_ORE, "Creature" } })
		isNil(S():Nodes(MINING)["Kobold"], "a creature is no node")
	end)

	it("a cast without a target name: only the gathering spell after the node's tooltip counts", function()
		ready()
		hover("Tin Vein", "Mining")
		Mock.gather.Loot({ { CLOTH, "GameObject" } })
		isNil(S():Nodes(MINING)["Tin Vein"].max, "a chest opened right after is not the vein")
		Mock.Fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-4", MINE_SPELL)
		Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", MINE_SPELL)
		Mock.gather.Loot({ { TIN_ORE, "GameObject" } })
		eq(S():Nodes(MINING)["Tin Vein"].max, 87)
		truthy(S():Nodes(MINING)["Tin Vein"].items[TIN_ORE])
	end)

	it("a refused attempt gives the level of the node under the mouse", function()
		ready()
		Mock.gather.Hover({ "Iron Deposit", "Mining" })
		Mock.Fire("UI_ERROR_MESSAGE", 1, "Requires Mining 125")
		eq(S():Nodes(MINING)["Iron Deposit"].req, 125)
		matches(G().Model(MINING).next, "Iron Deposit %(125%)")
		Mock.Fire("UI_ERROR_MESSAGE", 1, "Requires Engineering 200")
		eq(S():Nodes(MINING)["Iron Deposit"].req, 125)
	end)

	it("a unit, an object without the skill and a late error teach nothing", function()
		ready()
		Mock.creatures.Set("mouseover", { id = 5, name = "Mining Trainer", class = "normal" })
		Mock.gather.Hover({ "Trainer Bob", "Mining" })
		Mock.creatures.Set("mouseover", nil)
		Mock.gather.Hover({ "Mailbox", "Right click" })
		isNil(next(S():Nodes(MINING)))
		Mock.gather.Hover({ "Tin Vein", "Mining" })
		Mock.Advance(40)
		Mock.Fire("UI_ERROR_MESSAGE", 1, "Requires Mining 65")
		isNil(S():Nodes(MINING)["Tin Vein"].req)
	end)

	it("nothing is learned in demo mode", function()
		ready()
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		hover("Tin Vein", "Requires Mining (65)")
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		isNil(S():Nodes(MINING)["Tin Vein"])
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("locked boxes", function()
	before_boot(setup())

	it("the boxes of the bags, the bank, the mail and the loot, with the level of their tooltip", function()
		Mock.containers.Set(0, { { BOX_LOW, 1 }, { CLOTH, 3 } })
		ready()
		Mock.containers.Changed()
		Mock.Advance(6)
		local boxes = S():Boxes()
		eq(#boxes, 1, "another skill's requirement is no box")
		eq(boxes[1].item, BOX_LOW)
		eq(boxes[1].req, 70)
		Mock.gather.Loot({ { BOX_HIGH, "Creature" } })
		Mock.Advance(2)
		eq(#S():Boxes(), 2)
		local m = must(G().Model(LOCK))
		matches(m.now, "orange: Small Box %(70%)")
		matches(m.next, "Next: Large Box %(125%)")
		eq(m.rows[2].colour, "red")
		local reads = #Mock.gather.itemReads
		S():ScanInventory()
		Mock.Advance(2)
		eq(#Mock.gather.itemReads, reads, "each item's tooltip is read once a session")
		Mock.Reload()
		ready()
		eq(#S():Boxes(), 2, "kept")
	end)

	it("an item the client has not loaded yet is read when it arrives", function()
		ready()
		Mock.items.cached[BOX_HIGH] = nil
		S():Queue(BOX_HIGH)
		Mock.Advance(3)
		eq(S():Boxes()[1].item, BOX_HIGH)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Camping and Merchant's Favor", function()
	before_boot(setup())

	local function rise(line, to)
		for _, p in ipairs(Mock.tradeskill.own) do if p.skillLine == line then p.rank = to end end
		Mock.Fire("SKILL_LINES_CHANGED")
		Mock.Advance(1)
	end

	it("found by name, listed with the client's names, the level and the description", function()
		ready()
		Mock.tradeskill.descriptions = { [CAMPING] = "Test words of the client." }
		Mock.Fire("SKILL_LINES_CHANGED")
		eq(A().ProfSkills.Kind(CAMPING), "forever")
		eq(A().ProfSkills.Named(CAMPING), "camping")
		eq(A().ProfSkills.Named(FAVOR), "favor")
		local seen = {}
		for _, c in ipairs(V():Choices()) do seen[c.id] = c.tip end
		matches(seen[CAMPING], "Camping 12/75")
		matches(seen[FAVOR], "Merchant's Favor 3/75")
		local f = openPage(CAMPING)
		eq(f.level:GetText(), "12 / 75")
		eq(f.gather.description:GetText(), "Test words of the client.")
		matches(f.gather.next:GetText(), "Next: level 13, 63 to the maximum of 75")
		matches(table.concat(A().ProfSkills:DebugLines(), "\n"), "camping " .. CAMPING)
		eq(V().LineOf("camp"), CAMPING)
	end)

	it("what raised it: the spell, the window and the zone before each rise, kept on this computer", function()
		ready()
		Mock.spells.known[818] = { name = "Test Campfire", icon = 1 }
		Mock.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 818)
		Mock.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
		rise(CAMPING, 13)
		local log = S():Log(CAMPING)
		eq(#log, 1)
		eq(log[1].from, 12)
		eq(log[1].to, 13)
		eq(log[1].spell, 818)
		eq(log[1].window, 5)
		eq(log[1].zone, "Elwynn Forest")
		local m = G().Model(CAMPING)
		eq(m.rows[1].spell, "Test Campfire")
		eq(m.rows[1].window, "Merchant")
		matches(m.now, "12 %-> 13")
		Mock.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 5)
		Mock.Advance(60)
		rise(CAMPING, 14)
		log = S():Log(CAMPING)
		isNil(log[1].spell, "a cast long ago is not what raised it")
		isNil(log[1].window)
		rise(MINING, 88)
		isNil(A().Config.db.account.prof.skillLog[MINING], "only the Forever skills")
		Mock.Reload()
		ready()
		eq(#S():Log(CAMPING), 2)
		eq(#Mock.errors, 0)
	end)

	it("keeps the last 200 rises, and the demo adds none", function()
		ready()
		for i = 1, 205 do S():OnSkill(FAVOR, i, i + 1) end
		eq(#S():Log(FAVOR), 200)
		eq(S():Log(FAVOR)[1].to, 206)
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		Mock.Slash("/accord demo")
		Mock.Advance(3)
		eq(#S():Log(CAMPING), 0, "the demo's character is not a rise")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("zone names only, no link and no address (PRF-01)", function()
	before_boot(setup())

	it("no text of the pages points to a website or shows coordinates", function()
		local L = LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")
		local seen = 0
		for key, text in pairs(L) do
			if type(key) == "string" and key:find("^GATH_") then
				seen = seen + 1
				falsy(tostring(text):lower():find("http", 1, true), key)
				falsy(tostring(text):lower():find("www.", 1, true), key)
			end
		end
		truthy(seen > 60)
		ready()
		for _, line in ipairs({ MINING, SKINNING, FISHING }) do
			local m = G().Model(line)
			for _, r in ipairs(m.rows) do
				for _, z in ipairs(r.zones or {}) do matches(z, "^Zone %d+%-%-?%d+$") end
			end
		end
	end)

	it("without zone names from the client the places are left empty", function()
		ready()
		Mock.gather.zone = function() return nil end
		local m = G().Model(SKINNING)
		eq(#m.rows[1].zones, 0, "a continent is no zone")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch professions off", function()
	before_boot(setup({ econ = true, professions = false }))

	it("nothing is learned, shown or queued", function()
		ready()
		hover("Tin Vein", "Requires Mining (65)")
		Mock.containers.Set(0, { { BOX_LOW, 1 } })
		Mock.containers.Changed()
		Mock.Advance(6)
		isNil(A().Config.db.account.prof)
		eq(#Mock.gather.itemReads, 0)
		isNil(G().Model(MINING))
		eq(#Mock.errors, 0)
	end)
end)
