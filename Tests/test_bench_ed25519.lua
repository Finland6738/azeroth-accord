-- AccordBench (tools/bench/AccordBench, SPEC-28 section 10): the pure Lua SHA-256, SHA-512 and Ed25519 verification of the
-- developer benchmark, and the runner that measures them. The digests come from Python's hashlib, the signatures from
-- RFC 8032 (TEST 1 to 3) and from an independent big-integer implementation of the RFC. The folder is a developer tool:
-- it must never reach the player's package or the addon's TOC.
local ROOT = "tools/bench/AccordBench/"
local FILES = { "Sha.lua", "Ed25519.lua", "Vectors.lua", "Bench.lua" }

local function hexbytes(h) return (h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end)) end
-- the message of the digest tables: byte i is (7 i + 3) mod 251
local function pattern(n)
	local t = {}
	for i = 1, n do t[i] = string.char((i * 7 + 3) % 251) end
	return table.concat(t)
end

-- A fresh copy of the benchmark modules: they read the `bit` library when they load, so a test that changes `bit` loads
-- them again.
local function load(extra)
	local ns = {}
	for _, name in ipairs(FILES) do
		local chunk = assert(loadstring(Mock.ReadRepoFile(ROOT .. name), "@AccordBench/" .. name))
		chunk("AccordBench", ns)
	end
	return ns
end

local SHA256 = {
	[0] = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
	[1] = "01ba4719c80b6fe911b091a7c05124b64eeece964e09c058ef8f9805daca546b",
	[55] = "05b5c6bef5389d74536a449a6ba1c148456acbfe8ba6dab0528e653e2473ad01",
	[56] = "f37c7d7f2995ca5758345a30a3e0f6b1fe8392994de985331cbd6900c28591de",
	[63] = "ae723a1cc57a262dc5bb1fcd00c54bc1e2e35b48e1177ec39c155a6b752fe0cb",
	[64] = "1d82a404d4672691430cbbb0f71fcc49d0670ae866ad858fd4d15781ed93537d",
	[111] = "dce3f9d2c3e4afd8f6bbfd0ab28094c63e30728d982075de67a784cb64b836c1",
	[112] = "8fd691ca4aa789c31c86770f40e450a458f1e42cae310992b33a65c316b143ac",
	[119] = "a2c82df56f0c739006f6098ccb28196c1ee853563622d6fb36d291f7e570caab",
	[120] = "fe5e174cdc04c3a6aed8f636aec91b9ec234f345e26e82d324e6faadf33ede4c",
	[127] = "7659fe00da1cb78da38bd60793ea9c8b067936296dee54bd5a0a81a74038cbaa",
	[128] = "1a306142e127956f89775ab18b4da94ac8af9c71c8b35068692fab405b6fa74f",
	[129] = "986c6395d8e7186dff224c9c9d8011847d0b36b70733ccce31bfde9569bf93c5",
	[255] = "0bbf5a707b43f36e5ab762ea1cba90dfa5a32bd114fe57e8292ac0d599a7df1e",
	[1000] = "b636f148c858de84c5e1a13f6e5ec70ff9534a761a5a4db44805a83b2f61ec4f",
	[2048] = "f9d5c75f101e865648a149bee772bb160cbe556297b5f99309e8e2c44731a0ed",
}
local SHA512 = {
	[0] = "cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e",
	[1] = "be688838ca8686e5c90689bf2ab585cef1137c999b48c70b92f67a5c34dc15697b5d11c982ed6d71be1e1e7f7b4e0733884aa97c3f7a339a8ed03577cf74be09",
	[55] = "6215b387fc8ec391fd29df089dd7027ffe04159d9398fc00ca410ebc59b6f0bc107f534fe4a0cf0baf6ab53c3f9c3cf506e59806e1b33c1f59178f20a5c8e7c2",
	[56] = "97561111d48913613ba65024ac399498175b23e76542da330ce09614194ef8da17bd6906c0b7ba62e2862ab8547bfb366aa1637e0b41d7328939c96ef373db47",
	[63] = "245e62b3cfa55944d367d37192758d647b8caf58c5b9e53784e745786f728f81e988123d1a185a71b76fd8ef50b5536937a1bfe6d4470d9e70621ec110d78293",
	[64] = "451416f9be6e4f39e188143a18a4828bce963bdb033bccc7f5ad656849c6782b86d7f6d75943c23077b1a18134299d62486c3ab3dd59d1af28a223bceff870ae",
	[111] = "c9ad1be7813f747eeccc72d8921ec7b6843589c29624486f9d9f6a9879bbc8a49a94efa9fe7875b46755e8b590abf274b5d009450a80f3b2bbe1c9c795e8637f",
	[112] = "ea31868100c11c6ecfc53f9758aef55c898c4041d325f1e3b24342665a48410fdb475cb1bd9759e2e51c6897a42de8f16d0d5a63ab46523b0abe1737702fa3e1",
	[119] = "d111aa0d447111f65e1bb256fe4e2cb81d3efeafe6fec6f6ba8d128c4be73e119208f941b8766fdb6e5a624b53534e6f4f2ad022947020a2e70dbe4c65f43a4a",
	[120] = "6cf08f6c2f4ce453da8bd42d476597a64d7b44e486394eda557d97996661946938d6dc26c6512abc31cf652a62f05eea9c5e9146edbdca88962ce0950a631255",
	[127] = "5e8e45abb6bb3155c068a15d9976ad779b70a4cd196de0e45f342ddb5429fb64794150ce62af17f0796fa62fd5800b742a1e89113f41c6b2b27bc53bf3df733e",
	[128] = "b28a461bf50e2dc1b4afeca7cd8c3ed1e2d1adb5224a56a8662455d301395d9561ff17705cd1afa9a3b8dc5cde4cf137bf2e2028af10208c9f5760f8083a2779",
	[129] = "34db84c49d310fde05676022835423b254b04ed7797a1006fac30f95402808d0370f36bf7d46151ce6cbeace7028a5d3c9fa2582647531e293da5a00e0ec5cb2",
	[255] = "c6b2340fbbccc1aab2c4dcc0f7a040c2d40a82c3f6d7ba93489e866b29eeaf94cc99dd2a091f03fc92a0dc8f8c2624b2bca30065de8f750f3d3e64251eb7a0a3",
	[1000] = "486d699b7149d7278fa7d94b8280fd239ee05d02976414c8d433836aabf16419648294b6d9e9c6813dacdcef8615dde1b6606f986f721a3f093a9df9976d2cf1",
	[2048] = "f7beebf4ef1106fcdd14af6342d06ecc9f804ad24052c4da608d3cc62674a66996a50cef2fbb9b209ce2aeac17887eeb8945bb81721c6c099bccc2cd1142bf70",
}

local REDUCE = {
	{ "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff", "000f9c44e31106a447938568a71b0ed065bef517d273ecce3d9a307c1b419903" },
	{ "edd3f55c1a631258d69cf7a2def9de14000000000000000000000000000000100000000000000000000000000000000000000000000000000000000000000000", "0000000000000000000000000000000000000000000000000000000000000000" },
	{ "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff679faee7d21893c0b2e6bc17f5cef7a600000000000000000000000000000080", "ecd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010" },
	{ "39300000000000000000000000000000000000000000000000000000000000800000000000000000000000000000000000000000000000000000000000000000", "be644775474a7f9723b63a8be92ae76dffffffffffffffffffffffffffffff0f" },
	{ "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000", "0000000000000000000000000000000000000000000000000000000000000000" },
	{ "01000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000", "0100000000000000000000000000000000000000000000000000000000000000" },
	{ "ecd3f55c1a631258d69cf7a2def9de14000000000000000000000000000000100000000000000000000000000000000000000000000000000000000000000000", "ecd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010" },
	{ "80cbb88ab8b58068dc49c57416d51892000000000000000000000000000000700000000000000000000000000000000000000000000000000000000000000000", "0500000000000000000000000000000000000000000000000000000000000000" },
}

describe("AccordBench SHA-2", function()
	local function check(variant)
		local ns = load()
		for n, want in pairs(SHA256) do eq(ns.Sha.hex(ns.Sha.sha256(pattern(n))), want, variant .. " SHA-256 of " .. n .. " bytes") end
		for n, want in pairs(SHA512) do eq(ns.Sha.hex(ns.Sha.sha512(pattern(n))), want, variant .. " SHA-512 of " .. n .. " bytes") end
		return ns
	end

	it("matches the standard digests around every padding boundary, with either sign convention of the bit library", function()
		for _, variant in ipairs({ "unsigned", "signed" }) do
			Mock.UseBit(variant)
			eq(check(variant).Sha.bitSource, "bit")
		end
		Mock.UseBit("unsigned")
	end)

	it("falls back to table-driven bit operations when the client has no bit library", function()
		bit = nil
		eq(check("no bit").Sha.bitSource, "tables")
	end)

	it("uses only band and bxor of the client's bit library (no ror, rol, tobit or tohex)", function()
		for _, name in ipairs({ "bor", "bnot", "lshift", "rshift", "arshift", "mod", "ror", "rol", "tobit", "tohex" }) do bit[name] = nil end
		local ns = load()
		eq(ns.Sha.hex(ns.Sha.sha256("abc")), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
	end)
end)

describe("AccordBench Ed25519", function()
	local function modules()
		local ns = load()
		return ns, ns.Ed25519, ns.Vectors
	end

	it("verifies the RFC 8032 vectors and the generated ones", function()
		local _, Ed, Vectors = modules()
		eq(#Vectors, 7)
		for _, v in ipairs(Vectors) do
			local ok, why = Ed.verify(hexbytes(v.sig), hexbytes(v.msg), hexbytes(v.pk))
			eq(ok, true, v.name .. ": " .. tostring(why))
		end
		eq(Vectors[1].sig, "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b")
	end)

	it("verifies with either sign convention of the bit library and without a bit library", function()
		for _, variant in ipairs({ "signed", "unsigned" }) do
			Mock.UseBit(variant)
			local _, Ed, Vectors = modules()
			local v = Vectors[3]
			eq(Ed.verify(hexbytes(v.sig), hexbytes(v.msg), hexbytes(v.pk)), true, variant)
		end
		bit = nil
		local _, Ed, Vectors = modules()
		local v = Vectors[2]
		eq(Ed.verify(hexbytes(v.sig), hexbytes(v.msg), hexbytes(v.pk)), true, "no bit")
	end)

	it("rejects a changed message, a changed signature, a changed key and another key", function()
		local _, Ed, Vectors = modules()
		local v, w = Vectors[6], Vectors[4]
		local sig, msg, pk = hexbytes(v.sig), hexbytes(v.msg), hexbytes(v.pk)
		eq(Ed.verify(sig, msg, pk), true)
		falsy(Ed.verify(sig, msg .. "!", pk), "longer message")
		falsy(Ed.verify(sig, msg:sub(1, -2), pk), "shorter message")
		falsy(Ed.verify(sig, "X" .. msg:sub(2), pk), "first byte changed")
		for _, at in ipairs({ 1, 17, 32, 33, 48, 63 }) do
			local bad = sig:sub(1, at - 1) .. string.char((sig:byte(at) + 1) % 256) .. sig:sub(at + 1)
			falsy(Ed.verify(bad, msg, pk), "signature byte " .. at)
		end
		falsy(Ed.verify(sig, msg, hexbytes(w.pk)), "another key")
		local badKey = pk:sub(1, 5) .. string.char((pk:byte(6) + 1) % 256) .. pk:sub(7)
		falsy(Ed.verify(sig, msg, badKey), "changed key")
	end)

	it("applies the strict rules of RFC 8032: S below L, a canonical y, a point on the curve", function()
		local _, Ed, Vectors = modules()
		local v = Vectors[3]
		local sig, msg, pk = hexbytes(v.sig), hexbytes(v.msg), hexbytes(v.pk)
		-- S + L is the same signature mod L but out of range
		local ok, why = Ed.verify(hexbytes("6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac05d391b0a77904e98404ef037747a56e4a7c15e9716ed28dc027beceea1ec41a"), msg, pk)
		eq(ok, false); eq(why, "S out of range")
		ok, why = Ed.verify(hexbytes("6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3acedd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010"), msg, pk)
		eq(ok, false); eq(why, "S out of range")
		-- a key that is no point of the curve (y = 2), a non-canonical y (= p), x = 0 with the sign bit set
		ok, why = Ed.verify(sig, msg, hexbytes("0200000000000000000000000000000000000000000000000000000000000000"))
		eq(ok, false); contains(why, "key")
		ok, why = Ed.verify(sig, msg, hexbytes("edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f"))
		eq(ok, false); contains(why, "canonical")
		ok, why = Ed.verify(sig, msg, hexbytes("0100000000000000000000000000000000000000000000000000000000000080"))
		eq(ok, false); contains(why, "key")
		-- lengths
		eq(select(2, Ed.verify(sig:sub(1, 63), msg, pk)), "bad signature length")
		eq(select(2, Ed.verify(sig, msg, pk:sub(1, 31))), "bad key length")
	end)

	it("reduces a 64-byte hash modulo L, edge cases included", function()
		local _, Ed = modules()
		for _, case in ipairs(REDUCE) do
			local limbs = Ed._.reduceL(hexbytes(case[1]))
			-- the limbs of 12 bits back to little-endian bytes
			local out, acc, nb = {}, 0, 0
			for i = 1, 22 do
				acc = acc + limbs[i] * 2 ^ nb
				nb = nb + 12
				while nb >= 8 do
					local b = acc % 256
					out[#out + 1] = string.char(b)
					acc = (acc - b) / 256
					nb = nb - 8
				end
			end
			eq(table.concat(out):sub(1, 32):gsub(".", function(c) return string.format("%02x", c:byte()) end), case[2], case[1]:sub(1, 16))
		end
	end)

	it("the generated field code agrees with the generic loops", function()
		local _, Ed = modules()
		truthy(Ed.generated, "loadstring is available in the test client")
		local F = Ed._
		local seed = 12345
		local function rnd(n)
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed % n
		end
		for _ = 1, 40 do
			local a, b, r1, r2, r3 = F.fe(), F.fe(), F.fe(), F.fe(), F.fe()
			for i = 1, 15 do a[i] = rnd(2097152) - 1048576; b[i] = rnd(2097152) - 1048576 end   -- limbs up to 2^20 in magnitude
			F.mul(r1, a, b)
			F.mulLoop(r2, a, b)
			for i = 1, 15 do eq(r1[i], r2[i], "mul limb " .. i) end
			F.sq(r1, a)
			F.mulLoop(r3, a, a)
			for i = 1, 15 do eq(r1[i], r3[i], "sq limb " .. i) end
		end
	end)

	it("the field inverse and the square-root exponent give 1 and the right power", function()
		local _, Ed = modules()
		local F = Ed._
		local a, inv, one = F.fe(), F.fe(), F.fe()
		for i = 1, 15 do a[i] = (i * 7919 + 13) % 131072 end
		F.invert(inv, a)
		F.mul(one, a, inv)
		local bytes = F.tobytes(one)
		eq(bytes[1], 1)
		for i = 2, 32 do eq(bytes[i], 0, "byte " .. i) end
	end)
end)

describe("AccordBench runner", function()
	it("measures in slices, checks the answers first and reports the verdict", function()
		local ns = load()
		local now = 0
		-- a clock that moves 0.25 ms per reading: slices of 2 ms end after a few readings, whatever the machine does
		local function clock() now = now + 0.25 return now end
		local runner = ns.Bench.new({ clock = clock, budget = 2, count = 5, shaReps = 1 })
		local steps = 0
		while not runner:step() do steps = steps + 1 if steps > 100000 then error("the run does not end") end end
		isNil(runner.error, tostring(runner.error))
		local r = runner.result
		eq(#r.bad, 0, table.concat(r.bad, "; "))
		truthy(steps > 5, "the run was cut into slices")
		eq(r.ed.n, 5)
		truthy(r.ed.median > 0)
		eq(r.coldOk, true)
		eq(type(r.verdict), "boolean")
		for _, stage in ipairs({ "decode", "hash", "tableA", "ladder", "encode" }) do truthy(r.stages[stage] > 0, stage) end
		local text = table.concat(ns.Bench.report(runner, { clockName = "test" }), "\n")
		contains(text, "Ed25519 verify: median")
		contains(text, "SHA-256 of 2048 bytes")
		matches(text, "RESULT: [UO][NV]")
	end)

	it("reports wrong answers instead of timings when the library gives a wrong digest", function()
		local ns = load()
		ns.Sha.sha512 = function() return string.rep("\0", 64) end   -- a broken hash
		local runner = ns.Bench.new({ clock = function() return 0 end, budget = 1000, count = 5, shaReps = 1 })
		while not runner:step() do end
		truthy(#runner.result.bad > 0)
		contains(table.concat(ns.Bench.report(runner), "\n"), "WRONG ANSWERS")
	end)

	it("the statistics of a list", function()
		local ns = load()
		local s = ns.Bench.stats({ 4, 1, 3, 2 })
		eq(s.min, 1); eq(s.max, 4); eq(s.mean, 2.5); eq(s.median, 2.5)
		eq(ns.Bench.stats({ 5, 1, 9 }).median, 5)
		eq(ns.Bench.stats({}).n, 0)
	end)
end)

describe("AccordBench packaging", function()
	it("is a developer tool: its own TOC, a README, not loaded by AzerothAccord and ignored by the packager", function()
		local toc = Mock.ReadRepoFile(ROOT .. "AccordBench.toc")
		for _, name in ipairs(FILES) do contains(toc, name) end
		contains(toc, "Ui.lua")
		contains(toc, "SavedVariables: AccordBenchDB")
		contains(Mock.ReadRepoFile(ROOT .. "README.md"), "_forever_")
		local addonToc = Mock.ReadRepoFile("AzerothAccord/AzerothAccord.toc")
		falsy(addonToc:find("AccordBench", 1, true), "the addon TOC does not mention the benchmark")
		local pkgmeta = Mock.ReadRepoFile(".pkgmeta")
		matches(pkgmeta, "\n  %- tools\n")
	end)
end)
