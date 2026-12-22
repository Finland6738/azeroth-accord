-- The new sync engine: one version of a record (Engine/Revision.lua, Engine/Bytes.lua, Engine/Sets.lua; M27.1, SPEC-29 §8.1).
-- T20 (ENG-F10, ENG-D1): the same bytes in Lua, in Python (tools/engine_vectors.py) and in clients of different languages.
before_boot(function(M) M.plain = true end)   -- the real hashes and signatures: no engine store with its fast ones (Tests/lib/harness.lua)
local function Rev() return AzerothAccord.Engine.Revision end
local function B() return AzerothAccord.Engine.Bytes end
local GUID = "Player-12-0000A001"
local vectors
local function V()
	if not vectors then
		vectors = loadstring(Mock.ReadFixture("engine_vectors.lua"))()
		for _, v in ipairs(vectors.revisions) do v.body, v.rev.b = v.rev.b, v.rev.b and (Rev().Canonical(v.rev.b)) end   -- as it is kept
	end
	return vectors
end
local function fields(over)
	local f = { set = "handbook", id = "P:rules", author = GUID, writer = "AAAAAAAAAAAA", stamp = 1000, session = 7, body = { text = "x" } }
	for k, v in pairs(over or {}) do f[k] = v end
	return f
end

describe("the canonical form and the leaf (T20)", function()
	it("are the ones of the second implementation", function()
		for i, v in ipairs(V().values) do eq((Rev().Canonical(v[1])), v[2], "value " .. i) end
		for i, v in ipairs(V().revisions) do
			eq(Rev().Check(v.rev), true, "revision " .. i)
			eq(Rev().Leaf(v.rev), v.leaf, "revision " .. i)
		end
	end)

	it("do not depend on the order of the keys, the client's language or the way through CBOR", function()
		local a, b = {}, {}
		for i = 1, 50 do a["k" .. i] = i end
		for i = 50, 1, -1 do b["k" .. i] = i end
		eq((Rev().Canonical(a)), (Rev().Canonical(b)))
		eq((Rev().Canonical({ ["é"] = 1, ["z"] = 2, ["Z"] = 3, ["a"] = 4 })), "{s1:Zi3;s1:ai4;s1:zi2;s2:éi1;}")
		for _, v in ipairs(V().revisions) do
			local back = C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.SerializeCBOR(v.rev))
			eq(Rev().Leaf(back), v.leaf)
		end
	end)

	it("are the same when hashed in slices, and every field counts", function()
		local rev, leaf = Rev().New(fields())
		local n = 0
		eq(Rev().Leaf(rev, function() n = n + 1 end), leaf)
		truthy(n >= 2)
		local seen = { [leaf] = true }
		for _, over in ipairs({ { set = "onotes" }, { id = "P:rule" }, { author = "Player-12-0000A002" }, { writer = "AAAAAAAAAAAB" },
			{ stamp = 1001 }, { session = 8 }, { names = { "BBBBBBBBBBBB" } }, { ends = 5 }, { body = { text = "y" } }, { body = {} },
			{ mark = true, names = { "BBBBBBBBBBBB" } } }) do
			local _, other = Rev().New(fields(over))
			notNil(other)
			falsy(seen[other], "a field that does not count")
			seen[other] = true
		end
	end)
end)

describe("the content", function()
	it("is kept as its text, and comes back as it was", function()
		for i, v in ipairs(V().values) do
			local back = Rev().Decode(v[2])
			eq((Rev().Canonical(back)), v[2], "value " .. i)
			if type(v[1]) ~= "table" then eq(back, v[1], "value " .. i) end
		end
		for _, v in ipairs(V().revisions) do
			if v.body then
				eq((Rev().Canonical(Rev().Body(v.rev))), v.rev.b)
				eq(Rev().Body(v.rev), Rev().Body(v.rev), "one table for who asks twice")
				eq(Rev().CheckBody(v.rev), true)
			else isNil(Rev().Body(v.rev)) eq(Rev().CheckBody(v.rev), true) end
		end
	end)

	it("in any other spelling is refused", function()
		for _, text in ipairs({ "", "{", "}", "{}x", "i1", "i01;", "i1.0;", "i1e3;", "i-0;", "i;", "ix;", "s3:ab", "s03:abc", "s:", "s-1:", "T;", "{i1;}",
			"{i2;Ti1;T}", "{i1;Ti1;F}", "{s1:ai1;i1;T}", "{{}T}", "d1:1;", "d4503599627370496:1;", "dx:1;", "n1;", "i9007199254740993;", "s9999999999:a",
			("{i1;"):rep(50) .. "T" .. ("}"):rep(50) }) do
			local v, why = Rev().Decode(text)
			isNil(v, text) notNil(why, text)
		end
		isNil((Rev().Decode(nil))) isNil((Rev().Decode({})))
		eq((Rev().Decode("F")), false, "a lone false is a value too")
	end)
end)

describe("what is refused", function()
	it("wrong, huge or too deep content, with a reason and no error (T13)", function()
		local deep = {}
		local at = deep
		for _ = 1, 40 do at.x = {} at = at.x end
		local loop = {}
		loop.me = loop
		local many = {}
		for i = 1, 9000 do many[i] = true end
		for _, c in ipairs({ { { body = deep }, "depth" }, { { body = loop }, "depth" }, { { body = many }, "nodes" },
			{ { body = { text = ("x"):rep(7000) } }, "size" }, { { body = { f = function() end } }, "type" }, { { body = { [{}] = 1 } }, "key" },
			{ { body = { n = 0 / 0 } }, "number" }, { { body = { n = math.huge } }, "number" }, { { body = "text" }, "content" },
			{ { set = "nothing" }, "set" }, { { set = "groups" }, "set" }, { { id = "" }, "id" }, { { id = ("x"):rep(97) }, "id" },
			{ { author = "Bob" }, "author" }, { { writer = "short" }, "writer" }, { { writer = "AAAAAAAAAAA|" }, "writer" },
			{ { stamp = 0 }, "stamp" }, { { stamp = 1.5 }, "stamp" }, { { stamp = 2 ^ 40 }, "stamp" }, { { session = -1 }, "session" },
			{ { ends = 0 }, "end" }, { { ends = 2 ^ 16 }, "end" }, { { names = { "x" } }, "names" }, { { mark = true }, "names" } }) do
			local rev, why = Rev().New(fields(c[1]))
			isNil(rev)
			eq(why, c[2])
		end
	end)

	it("a table that is not a revision: unknown fields, names out of order or with holes", function()
		local good = Rev().New(fields({ names = { "AAAAAAAAAAAB", "AAAAAAAAAAAA" } }))
		deepEq(good.r, { "AAAAAAAAAAAA", "AAAAAAAAAAAB" }, "sorted when it is made")
		eq(Rev().Check(good), true)
		for _, c in ipairs({ { "z", 1, "field" }, { "si", 1, "field" }, { 1, "x", "field" }, { "k", 2, "kind" }, { "r", {}, "names" },
			{ "r", { "AAAAAAAAAAAB", "AAAAAAAAAAAA" }, "names" }, { "r", { "AAAAAAAAAAAA", "AAAAAAAAAAAA" }, "names" },
			{ "r", { [2] = "AAAAAAAAAAAA" }, "names" }, { "r", { x = "AAAAAAAAAAAA" }, "names" }, { "s", 5, "set" }, { "b", {}, "content" }, { "b", "text", "content" } }) do
			local copy = {}
			for k, v in pairs(good) do copy[k] = v end
			copy[c[1]] = c[2]
			local ok, why = Rev().Check(copy)
			eq(ok, false)
			eq(why, c[3])
		end
		for _, v in ipairs({ 5, "text", true }) do eq((Rev().Check(v)), false) end
		eq((Rev().Check(nil)), false)
	end)

	it("more than 200 names: refused, never cut (ENG-D7)", function()
		local names = {}
		for i = 1, 200 do names[i] = ("AAAAAAAAA%03d"):format(i) end
		local rev = Rev().New(fields({ names = names }))
		eq(#rev.r, 200)
		names[201] = "AAAAAAAAA999"
		local none, why = Rev().New(fields({ names = names }))
		isNil(none)
		eq(why, "names")
		names[201] = names[7]
		notNil((Rev().New(fields({ names = names }))), "the same name twice is one name")
	end)
end)

describe("texts and numbers", function()
	it("one text for each value, both ways", function()
		for n = 0, 40 do
			local raw = {}
			for i = 1, n do raw[i] = string.char(math.random(0, 255)) end
			raw = table.concat(raw)
			local text = B().ToText(raw)
			eq(B().FromText(text), raw)
			eq(text, (AzerothAccord.Config.Base64(raw):gsub("=", "")))
		end
		for _, bad in ipairs({ "A", "AAAAA", "AB", "AAB", "AA=", "A*AA", "AA A" }) do isNil(B().FromText(bad), bad) end
		isNil(B().FromText(nil))
	end)

	it("whole numbers as bytes", function()
		for _, c in ipairs({ { 0, 1 }, { 255, 1 }, { 65535, 2 }, { 2 ^ 24 - 1, 3 }, { 2 ^ 40 - 1, 5 }, { 1234567890, 5 } }) do
			local s = B().Number(c[1], c[2])
			eq(#s, c[2])
			eq(B().Read("x" .. s, 2, c[2]), c[1])
		end
		isNil(B().Number(256, 1)) isNil(B().Number(-1, 2)) isNil(B().Number(1.5, 2)) isNil(B().Read("ab", 2, 2))
	end)

	it("a writer, a tag, a day", function()
		eq(#Rev().Writer(("k"):rep(32)), 12)
		truthy(Rev().Tag("onotes", "x") ~= Rev().Tag("handbook", "x"))
		truthy(Rev().Tag("onotes", GUID) < 2 ^ 32)
		eq(Rev().Time(Rev().Stamp(Rev().EPOCH + 100.5)), Rev().EPOCH + 100.5)
		eq(Rev().Day(86400 * 20000 + 5), 20000)
	end)
end)

describe("the registry of the sets", function()
	it("has every set of the Store, with its size, and each number once", function()
		local Sets, codes = AzerothAccord.Engine.Sets, {}
		for name, def in pairs(AzerothAccord.Store.SETS) do
			local set = Sets.Get(name)
			notNil(set, name)
			eq(set.max, def.maxBytes, name)
			eq(set.ephemeral == true, def.volatile == true, name)
			eq(set.shelf == "officer", def.officerTool == true, name)
		end
		for name, set in pairs(Sets.LIST) do
			falsy(codes[set.code], name)
			codes[set.code] = true
			truthy(set.code >= 1 and set.code <= 255)
			eq(Sets.ByCode(set.code).name, name)
			if not set.ephemeral then notNil(Sets.SHELVES[set.shelf]) notNil(set.policy) end
		end
	end)

	it("knows the policy of each kind of record", function()
		local P = AzerothAccord.Engine.Sets.Policy
		eq(P("handbook", "P:rules"), "review") eq(P("season", "E:1:" .. GUID), "own") eq(P("season", "S:1"), "review")
		eq(P("absence", GUID .. ":self"), "own") eq(P("absence", GUID .. ":off"), "review") eq(P("likes", "x"), "append")
		isNil(P("nothing", "x"))
	end)
end)
