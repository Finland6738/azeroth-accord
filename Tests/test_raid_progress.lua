-- The raid progress of the public profile (#399; SPEC-25 §3.6; SPEC-10 Q248): read from the guild's Legacy (the first
-- kill of a raid boss), only the bosses of the table, only kills with at least two guild members, never a name; the
-- answer's closed shape; the rows of the page, the latest raid first.
local function A() return AzerothAccord end
local function RP() return AzerothAccord.RaidProgress end

local OFF = "Player-1-000000FF"
local DAY = 86400

local function entry(at, who, extra)
	local r = { t = "Boss", who = who, at = at, author = OFF, rev = 1, time = at }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

describe("the raid progress from the Legacy", function()
	before_boot(function(M)
		M.features = { discovery = true, community = true }
		M.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true } } }
	end)

	it("keeps the raid bosses of the table with two guild members, not hidden, sorted, without names", function()
		local t0 = RP().DAY0 + 1030 * DAY + 3600
		local records = {
			["L:boss:663"] = entry(t0, { "Ann", "Bob", "Cid" }),             -- Lucifron, three members
			["L:boss:672"] = entry(t0 + 15 * DAY, { "Ann", "Bob" }),          -- Ragnaros
			["L:boss:664"] = entry(t0, { "Ann" }),                            -- one member: not shown
			["L:boss:999999"] = entry(t0, { "Ann", "Bob" }),                  -- not a raid boss of the table
			["L:boss:1084"] = entry(t0, { "Ann", "Bob" }),                    -- Onyxia, hidden by an officer
			["X:L:boss:1084"] = { why = "test" },
			["L:max:abc"] = entry(t0, { "Ann" }, { lvl = 60 }),               -- another kind of entry
		}
		local rp = RP().FromLegacy(records)
		deepEq(rp, { 663, 1030, 3, 672, 1045, 2 })
		for _, v in ipairs(rp) do eq(type(v), "number", "numbers only") end
		isNil(RP().FromLegacy({}))
		eq(RP().MIN_WHO, 2)
	end)

	it("lets out only the closed shape: triples of integers, once each, never a day after tomorrow", function()
		eq(RP().ForAnswer({ 663, 1030, 3, 663, 1031, 4, 664, "x", 2, 665, 1040, 0, 666, 99999, 2 }, 1050), "663.1030.3")
		isNil(RP().ForAnswer({ 663 }, 1050))
		isNil(RP().ForAnswer("663", 1050))
		eq(RP().ForAnswer("663.1030.3,x.1.1,672.1045.12", 1050), "663.1030.3,672.1045.12", "a text is read back to the closed shape")
		deepEq(RP().Decode("663.1030.3,672.1045.12"), { 663, 1030, 3, 672, 1045, 12 })
		local many = {}
		for i = 1, 150 do many[#many + 1] = i many[#many + 1] = 10 many[#many + 1] = 2 end
		eq(#RP().Decode(RP().ForAnswer(many, 1050)), 3 * RP().MAX_BOSSES)
	end)

	it("gives a row per raid, the latest content first, with the first and the latest kill", function()
		local rows, newest = RP().Rows({ 663, 1030, 3, 672, 1045, 2, 1084, 1040, 9 }, { name = function(map) return "R" .. map end })
		eq(#rows, #RP().RAIDS)
		eq(rows[1].map, 533, "Naxxramas first")
		local mc, ony
		for _, r in ipairs(rows) do if r.map == 409 then mc = r elseif r.map == 249 then ony = r end end
		eq(mc.name, "R409"); eq(mc.killed, 2); eq(mc.total, 10); eq(mc.first, 1030); eq(mc.last, 1045); falsy(mc.done)
		eq(mc.bosses[1].name, "Lucifron"); eq(mc.bosses[1].day, 1030); eq(mc.bosses[1].w, 3); isNil(mc.bosses[2].day)
		truthy(ony.done)
		eq(newest, 1045)
		eq(RP().MostMembers({ 663, 1030, 3, 672, 1045, 12 }), 12)
		-- every encounter id once in the table
		local seen = {}
		for _, raid in ipairs(RP().RAIDS) do
			for _, b in ipairs(raid.bosses) do falsy(seen[b[1]], b[1]) seen[b[1]] = true end
		end
	end)

	it("reads this client's copy of the Legacy when asked, and caches it", function()
		local S = A().Store
		local rp = RP():Current()
		isNil(rp, "no kill yet")
		RP():Invalidate()
		local records = S:Records("legacy")
		records["L:boss:663"] = entry(GetServerTime() - DAY, { "Ann", "Bob" })
		rp = RP():Current()
		eq(rp[1], 663)
		eq(#Mock.errors, 0)
	end)
end)
