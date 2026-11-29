-- Accord's own build code (M15.6; SPEC-19 §8.3, SPEC-10 Q72): a code Accord wrote and reads back gives the same talents
-- and the same text, byte for byte, for every class (the criterion of M15.6); a code with a wrong check, another prefix,
-- positions not growing or out of the trees, over 51 points; a code of other trees; the game's rules as warnings.
local function A() return AzerothAccord end
local function C() return AzerothAccord.TalentCode end
local function must(v, note) truthy(v, note) return v end

-- A small generator of its own: the mock has no math.randomseed.
local function lcg(seed)
	local s = seed
	return function(n)
		s = (s * 1103515245 + 12345) % 2147483648
		return s % n + 1
	end
end

-- A shape of invented trees for any class: 3 trees, `size` talents each, 4 columns, rank 1-5.
local function inventedShape(cls, size, rnd)
	local shape = { cls = cls, trees = {} }
	for t = 1, 3 do
		local tree = {}
		for i = 1, size do
			tree[i] = { row = math.floor((i - 1) / 4) + 1, col = (i - 1) % 4 + 1, max = rnd(5), req = 0 }
		end
		shape.trees[t] = tree
	end
	shape.print = A().TalentShape.Print(shape)
	return shape
end

local function randomBuild(shape, rnd, budget)
	local trees, left = { {}, {}, {} }, budget
	for t = 1, 3 do
		for pos, talent in ipairs(shape.trees[t]) do
			if left > 0 and rnd(3) == 1 then
				local r = math.min(rnd(talent.max), left)
				trees[t][pos], left = r, left - r
			end
		end
	end
	return trees
end

local function sameTrees(a, b)
	for t = 1, 3 do
		for pos, r in pairs(a[t]) do if b[t][pos] ~= r then return false end end
		for pos, r in pairs(b[t]) do if a[t][pos] ~= r then return false end end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
describe("the round trip (the criterion of M15.6)", function()
	it("reads back the same talents and the same text, byte for byte, for every class", function()
		local rnd, n = lcg(15), 0
		for cls in pairs(A().Specs.CLASSES) do
			for size = 1, 35, 6 do
				local shape = inventedShape(cls, size, rnd)
				for _ = 1, 20 do
					local trees = randomBuild(shape, rnd, 51)
					local code = must(C().Encode(cls, shape.print, trees))
					local back = must(C().Decode(code))
					eq(back.cls, cls)
					eq(back.print, shape.print)
					truthy(sameTrees(trees, back.trees), code)
					eq(C().Encode(back.cls, back.print, back.trees), code, "the same text")
					eq(back.code, code)
					truthy(C().Fits(back, shape), code)
					n = n + 1
				end
			end
		end
		T.log(("talent code: %d codes read back"):format(n))
	end)

	it("writes the format of SPEC-19 §8.3", function()
		local trees = { { [1] = 3, [4] = 2 }, { [2] = 5 }, {} }
		local code = must(C().Encode("WARRIOR", "3f9a", trees))
		local body = "ACB1.WARRIOR.3f9a.1342.25._"
		eq(code, body .. "." .. C().Check(body))
		matches(code, "^ACB1%.WARRIOR%.3f9a%.1342%.25%._%.%x%x$")
		local full = {}
		for pos = 1, 35 do full[pos] = 1 end
		local wide = must(C().Encode("MAGE", "0000", { full, { [10] = 9, [35] = 7 }, {} }))
		matches(wide, "%.a9z7%.")
		truthy(#wide <= C().MAX_BYTES)
	end)

	it("drops ranks of 0 and trims spaces around a pasted code", function()
		local code = must(C().Encode("ROGUE", "00ff", { { [2] = 0, [3] = 1 }, {}, {} }))
		eq(must(C().Decode("  " .. code .. "\n")).code, code)
		eq(must(C().Decode(code)).trees[1][2], nil)
	end)

	it("counts the points and the level they need", function()
		local b = must(C().Decode(must(C().Encode("PRIEST", "1234", { { [1] = 5, [2] = 5 }, { [3] = 3 }, {} }))))
		eq(C().Points(b), "10/3/0")
		eq(C().Level(b), 22)
		eq(C().Level(must(C().Decode(must(C().Encode("PRIEST", "1234", { {}, {}, {} }))))), 0)
	end)
end)

describe("what is refused (SPEC-19 §8.3)", function()
	local function code(trees) return must(C().Encode("WARRIOR", "abcd", trees or { { [1] = 2 }, {}, {} })) end

	it("refuses another prefix or a text that is not a code", function()
		for _, text in ipairs({ "", "hello", "ACB2.WARRIOR.abcd.12._._.00", "OFA1:WARRIOR:1/0/0:1-0-0", "acb1.warrior",
			"12345-0-0", 42 }) do
			local ok, why = C().Decode(text)
			eq(ok, nil, tostring(text))
			eq(why, "format", tostring(text))
		end
	end)

	it("sees a character mistyped in copying", function()
		local good = code()
		local damaged = good:gsub("%.12%.", ".13.")
		local ok, why = C().Decode(damaged)
		eq(ok, nil)
		eq(why, "damaged")
		local check = good:sub(-2)
		local other = check == "00" and "01" or "00"
		eq(select(2, C().Decode(good:sub(1, -3) .. other)), "damaged")
	end)

	it("refuses upper-case hex, positions not growing, rank 0, an unknown class, over 51 points", function()
		local function with(body) return body .. "." .. C().Check(body) end
		eq(select(2, C().Decode(with("ACB1.WARRIOR.ABCD.12._._"))), "format")
		eq(select(2, C().Decode(with("ACB1.WARRIOR.abcd.3112._._"))), "order")
		eq(select(2, C().Decode(with("ACB1.WARRIOR.abcd.1212._._"))), "order")
		eq(select(2, C().Decode(with("ACB1.WARRIOR.abcd.10._._"))), "format")
		eq(select(2, C().Decode(with("ACB1.WARRIOR.abcd.1._._"))), "format")
		eq(select(2, C().Decode(with("ACB1.DEATHKNIGHT.abcd.12._._"))), "class")
		eq(select(2, C().Decode(with("ACB1.WARRIOR.abcd.1929394959697989a9._._"))), "points")
		local big = {}
		for pos = 1, 11 do big[pos] = 5 end
		eq(select(2, C().Encode("WARRIOR", "abcd", { big, {}, {} })), "points")
		eq(select(2, C().Encode("WARRIOR", "ABCD", { {}, {}, {} })), "print")
		eq(select(2, C().Encode("WARRIOR", "abcd", { { [36] = 1 }, {}, {} })), "trees")
	end)

	it("keeps a code of other trees apart from one that does not fit its own", function()
		local shape = inventedShape("WARRIOR", 4, lcg(3))
		local other = must(C().Decode(must(C().Encode("WARRIOR", shape.print == "0000" and "0001" or "0000",
			{ { [1] = 1 }, {}, {} }))))
		eq(select(2, C().Fits(other, shape)), "other")
		local outside = must(C().Decode(must(C().Encode("WARRIOR", shape.print, { { [5] = 1 }, {}, {} }))))
		eq(select(2, C().Fits(outside, shape)), "position")
		local rank = must(C().Decode(must(C().Encode("WARRIOR", shape.print, { { [1] = shape.trees[1][1].max + 1 }, {}, {} }))))
		eq(select(2, C().Fits(rank, shape)), "rank")
	end)
end)

describe("the game's rules the code does not say (SPEC-19 §8.3)", function()
	it("warns of a row opened too early and of a prerequisite not at its highest rank", function()
		local shape = { cls = "WARRIOR", trees = {
			{ { row = 1, col = 1, max = 5, req = 0 }, { row = 1, col = 2, max = 3, req = 0 },
				{ row = 2, col = 2, max = 2, req = 2 } }, {}, {} } }
		shape.print = A().TalentShape.Print(shape)
		local function warnings(t1)
			return C().Warnings(must(C().Decode(must(C().Encode("WARRIOR", shape.print, { t1, {}, {} })))), shape)
		end
		eq(#warnings({ [1] = 2, [2] = 3, [3] = 1 }), 0, "5 points above, the prerequisite full")
		local w = warnings({ [1] = 1, [2] = 3, [3] = 1 })
		eq(#w, 1)
		eq(w[1].kind, "row")
		w = warnings({ [1] = 5, [2] = 1, [3] = 1 })
		eq(#w, 1)
		eq(w[1].kind, "req")
		eq(w[1].position, 3)
	end)
end)
