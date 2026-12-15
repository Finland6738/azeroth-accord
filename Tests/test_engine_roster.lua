-- The new sync engine: one picture of the roster (Engine/Roster.lua; M28.2, SPEC-29 §10.2). T9: a roster that is empty, partial
-- or without the ranks' permissions never becomes a "no"; who left is gone only after two whole pictures.
local clock, rows, total, may, told, r
local function guid(i) return ("Player-1-%08X"):format(i) end
local function guild(n)
	rows, total = {}, nil
	for i = 1, n do rows[i] = { guid(i), "M" .. i, i == 1 and 0 or i <= 4 and 1 or 3 } end
end
local function new(n)
	clock, may, told = 1000, true, { [0] = true, [1] = true, [3] = false }
	guild(n or 40)
	r = AzerothAccord.Engine.Roster.New({ count = function() return total or #rows end, row = function(i) if rows[i] then return unpack(rows[i]) end end,
		officer = function(rank) return told[rank] end, me = function() return guid(1) end, clock = function() return clock end, may = function() return may end })
end
local function pass(seconds) clock = clock + seconds return r:Build() end
local function answers(want)
	for i, w in pairs(want) do eq(r:Member(guid(i)), w, "member " .. i) end
end

describe("the picture", function()
	it("gives the four answers, and nobody who reads it builds it", function()
		new()
		answers({ [1] = "unknown", [5] = "unknown" })
		pass(0)
		answers({ [1] = "officer", [4] = "officer", [5] = "member", [99] = "unknown" })
		eq(r:Rank(guid(1)), 0) eq(r:ByName("m7").guid, guid(7)) isNil(r:ByName("nobody"))
		local built = r.stats.built
		for _ = 1, 50 do r:Member(guid(5)) r:ByName("M5") r:Current() end
		eq(r.stats.built, built)
		contains(r:DebugLine(), "40 member(s), whole")
	end)

	it("is built in slices, has a number, never changes, and shares what is the same", function()
		new()
		local n = 0
		local first = r:Build(function() n = n + 1 isNil(r:Current(), "not there before it is ready") end)
		eq(n, 4)
		rows[5][3] = 1
		local second = pass(1)
		eq(second.number, first.number + 1)
		eq(first.members[guid(5)].officer, false) eq(second.members[guid(5)].officer, true)
		eq(first.members[guid(6)], second.members[guid(6)])
	end)

	it("says whether a picture differs from the one before, so that nothing is worked out again for nothing", function()
		new()
		local function changed(seconds) return (select(2, pass(seconds))) == true end
		eq(changed(0), true, "the first one")
		eq(changed(30), false) eq(changed(30), true, "who was never seen is gone for certain from now on") eq(changed(30), false)
		rows[5][3] = 1 eq(changed(1), true, "a rank") eq(changed(1), false)
		table.remove(rows, 30) eq(changed(1), true, "one less") eq(changed(30), false)
		local before = r:Member(guid(30))
		eq(changed(40), true, "gone") eq(before, "unknown") eq(r:Member(guid(30)), "gone") eq(changed(40), false)
		told = {} eq(changed(1), true, "the ranks are not told")
	end)

	it("a roster that the client does not give: what is known stays, for 5 to 600 seconds (T9)", function()
		for _, seconds in ipairs({ 5, 60, 600 }) do
			for name, lose in pairs({
				empty = function() rows = {} end,
				["counted and not given"] = function() total = #rows rows = { rows[1], rows[2] } end,
				["a few of them"] = function() local f = {} for i = 1, 10 do f[i] = rows[i] end rows = f end,
				["without me"] = function() table.remove(rows, 1) end,
				["ranks not told"] = function() told = {} end,
			}) do
				new()
				pass(0) pass(61)
				answers({ [2] = "officer", [30] = "member" })
				lose()
				for _ = 1, seconds / 5 do pass(5) end
				for _, i in ipairs({ 2, 30 }) do
					local a = r:Member(guid(i))
					truthy(a == "unknown" or a == (i == 2 and "officer" or "member") or (name == "a few of them" and seconds == 600), name .. " " .. a)
				end
				if name ~= "ranks not told" and seconds < 60 then answers({ [2] = "officer", [30] = "member" }) end
			end
		end
	end)

	it("who left is gone after two whole pictures at least a minute apart", function()
		new()
		pass(0)
		table.remove(rows, 30)
		pass(5) answers({ [30] = "unknown" })
		for _ = 1, 10 do pass(5) end
		answers({ [30] = "unknown" })
		for _ = 1, 14 do pass(5) end
		answers({ [30] = "gone", [31] = "member" })
		rows[#rows + 1] = { guid(30), "M30", 3 }
		pass(5) answers({ [30] = "member" })
	end)

	it("who came and left between two pictures is not gone at once", function()
		new()
		pass(0)
		rows[41] = { guid(41), "M41", 3 }
		pass(50) answers({ [41] = "member" })
		rows[41] = nil
		pass(11) answers({ [41] = "unknown" })
		pass(59) answers({ [41] = "unknown" })
		pass(1) answers({ [41] = "gone" })
	end)

	it("a list that changes its order while it is read is not whole: somebody was told twice and somebody not at all", function()
		new()
		local n = 0
		local p = r:Build(function()
			n = n + 1
			if n == 1 then rows[10], rows[11] = rows[11], rows[10] end
		end)
		falsy(p.whole) eq(p.count, 39)
		answers({ [11] = "unknown", [10] = "member" })
	end)

	it("a guild that loses many at once is believed at the second look", function()
		new()
		pass(0) pass(61)
		local few = {}
		for i = 1, 20 do few[i] = rows[i] end
		rows = few
		falsy(pass(5).whole) answers({ [30] = "member" })
		falsy(pass(30).whole)
		truthy(pass(31).whole)
		pass(61) answers({ [30] = "gone", [10] = "member" })
	end)

	it("nothing is built while the guild is not certain, also when it begins in the middle", function()
		new()
		pass(0)
		may = false
		isNil(pass(5)) answers({ [5] = "member" })
		may = true
		local n, kept = 0, r:Current()
		isNil(r:Build(function() n = n + 1 if n == 2 then may = false end end))
		eq(r:Current(), kept)
		r:Reset() answers({ [5] = "unknown" })
	end)
end)
