-- The search of the Raid page (#421): the box of the page bar filters the lines of the list (names, classes, roles,
-- specs, the addons and who has them); a heading or a group that matches keeps what is under it; nothing matches: one
-- muted line says so.
local function A() return AzerothAccord end
local function V() return AzerothAccord.RaidView end
local function W() return LibStub("AceLocale-3.0"):GetLocale("AzerothAccord") end

local LINES = {
	{ text = "Season roster", heading = true },
	{ text = "Ann · Paladin · Tank", member = "Ann", table = "raid.pool", cells = { name = "Ann", class = "Paladin", role = "Tank", ms1 = "Protection" } },
	{ text = "Bob · Mage · Damage", member = "Bob", table = "raid.pool", cells = { name = "Bob", class = "Mage", role = "Damage", ms1 = "Frost" } },
	{ text = "Raid and loot addons", heading = true },
	{ text = "RCLootCouncil (loot)", sub = true },
	{ text = "This client: loaded 3.1", indent = true },
	{ text = "Cara · 3.1", indent = true, table = "raid.holders", cells = { name = "Cara", version = "3.1", chars = "" } },
	{ text = "Raid Helper (raid)", sub = true },
	{ text = "This client: missing", indent = true },
}

local function words(lines)
	local out = {}
	for _, l in ipairs(lines) do out[#out + 1] = l.text end
	return table.concat(out, " / ")
end
local function list(...) return table.concat({ ... }, " / ") end

describe("the Raid search (#421)", function()
	before_boot(function() end)

	it("gives the lines as they are for an empty text", function()
		eq(V().Filter(LINES, ""), LINES)
		eq(V().Filter(LINES, "   "), LINES)
	end)

	it("keeps the lines that match under their heading, by name, class, role or spec", function()
		eq(words(V().Filter(LINES, "bob")), list("Season roster", "Bob · Mage · Damage"))
		eq(words(V().Filter(LINES, "PALADIN")), list("Season roster", "Ann · Paladin · Tank"))
		eq(words(V().Filter(LINES, "frost")), list("Season roster", "Bob · Mage · Damage"), "a cell of the row")
	end)

	it("keeps a whole section when its heading matches, and a whole addon when its name matches", function()
		eq(#V().Filter(LINES, "season"), 3)
		eq(words(V().Filter(LINES, "rclootcouncil")), list("Raid and loot addons", "RCLootCouncil (loot)", "This client: loaded 3.1", "Cara · 3.1"))
	end)

	it("keeps the addon's line above a holder that matches", function()
		eq(words(V().Filter(LINES, "cara")), list("Raid and loot addons", "RCLootCouncil (loot)", "Cara · 3.1"))
	end)

	it("says so when nothing matches, and draws the page without errors", function()
		local out = V().Filter(LINES, "zzz")
		eq(#out, 1)
		eq(out[1].text, W()["RAID_NO_MATCH"]:format("zzz"))
		truthy(out[1].muted)
		V():SetSearch("zzz")
		V():SetSearch("")
		eq(#Mock.errors, 0)
	end)

	it("is registered with the shell, so the page bar shows the box", function()
		local view = A().Shell.views.raid
		truthy(view.search)
		eq(type(view.onSearch), "function")
	end)
end)
