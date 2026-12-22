-- The signatures of the new sync engine (Core/Ed25519.lua, Core/Sha512.lua; M26.5, SPEC-29 §10.5): the examples of RFC 8032
-- and the answers of a second implementation (tools/ed25519_vectors.py writes Tests/fixtures/ed25519_vectors.lua), on
-- valid, changed and malformed signatures; the work in small steps; two operations in progress at the same time.
before_boot(function(M) M.plain = true end)   -- the real hashes and signatures: no engine store with its fast ones (Tests/lib/harness.lua)
local function Ed() return AzerothAccord.Ed25519 end
local function hex(h) return (h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end)) end
local function tohex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
local vectors
local function V()
	vectors = vectors or loadstring(Mock.ReadFixture("ed25519_vectors.lua"))()
	return vectors
end

describe("SHA-512", function()
	it("gives the digests of the standard, with either sign convention of the bit library", function()
		for _, variant in ipairs({ "unsigned", "signed" }) do
			Mock.UseBit(variant)
			for _, v in ipairs(V().sha512) do eq(tohex(AzerothAccord.Sha512.Digest(hex(v.msg))), v.digest, variant .. " " .. #v.msg / 2) end
		end
		Mock.UseBit("unsigned")
	end)

	it("says so without the bit library, and so does every signature", function()
		local real = bit
		bit = nil
		local d, why = AzerothAccord.Sha512.Digest("x")
		local s, why2 = Ed().Sign("x", ("k"):rep(32))
		local v = V().signatures[1]
		local ok, why3 = Ed().Verify(hex(v.sig), hex(v.msg), hex(v.pk))
		bit = real
		isNil(d) eq(why, "no bit library") isNil(s) eq(why2, "no bit library") isNil(ok) eq(why3, "no bit library")
	end)
end)

describe("Ed25519 against a second implementation", function()
	it("checks valid, changed and malformed signatures the same way", function()
		local yes, no = 0, 0
		for _, v in ipairs(V().signatures) do
			local ok, why = Ed().Verify(hex(v.sig), hex(v.msg), hex(v.pk))
			eq(ok, v.ok, v.name .. ": " .. tostring(why))
			if ok then yes = yes + 1 else no = no + 1 notNil(why) end
		end
		truthy(yes >= 19 and no >= 80, yes .. " good, " .. no .. " bad")
	end)

	it("makes the same key and the same signature from the same seed", function()
		for _, v in ipairs(V().signatures) do
			if v.seed then
				eq(tohex(Ed().PublicKey(hex(v.seed))), v.pk, v.name)
				eq(tohex(Ed().Sign(hex(v.msg), hex(v.seed), hex(v.pk))), v.sig, v.name)
			end
		end
		local v = V().signatures[2]
		eq(tohex(Ed().Sign(hex(v.msg), hex(v.seed))), v.sig, "without the public key too")
	end)

	it("accepts only the keys of the group of prime order", function()
		local bad = 0
		for _, k in ipairs(V().keys) do
			local ok, why = Ed().CheckKey(hex(k.pk))
			eq(ok, k.ok, k.name .. ": " .. tostring(why))
			if not ok then bad = bad + 1 end
		end
		truthy(bad >= 20)
	end)

	it("refuses wrong shapes without an error", function()
		local v = V().signatures[2]
		local sig, msg, pk = hex(v.sig), hex(v.msg), hex(v.pk)
		for _, args in ipairs({ { nil, msg, pk }, { sig:sub(2), msg, pk }, { sig .. "x", msg, pk }, { sig, nil, pk }, { sig, msg, "" },
			{ sig, msg, nil }, { 12, 13, 14 }, { {}, {}, {} } }) do
			eq((Ed().Verify(args[1], args[2], args[3])), false)
		end
		isNil(Ed().Sign("m", "short")) isNil(Ed().Sign(nil, pk)) isNil(Ed().PublicKey(nil)) isNil(Ed().Sign("m", pk, "short"))
		eq((Ed().CheckKey(7)), false)
	end)

	it("the generated arithmetic agrees with the plain one, at the limits of the limbs too", function()
		local _ = Ed()._
		truthy(Ed().generated)
		for round = 1, 60 do
			local a, b, r1, r2, r3 = _.fe(), _.fe(), _.fe(), _.fe(), _.fe()
			for i = 1, 15 do
				-- between two multiplications a limb may grow to 2^21, with either sign
				local top = round % 3 == 0 and 2 ^ 21 - 1 or 2 ^ 17 - 1
				a[i] = round <= 2 and top or math.random(-top, top)
				b[i] = round <= 2 and (round == 1 and top or -top) or math.random(-top, top)
			end
			_.mul(r1, a, b) _.mulLoop(r2, a, b)
			deepEq(_.tobytes(r1), _.tobytes(r2))
			_.sq(r1, a) _.mulLoop(r3, a, a)
			deepEq(_.tobytes(r1), _.tobytes(r3))
		end
	end)
end)

describe("the work in steps", function()
	local function yields(fn)
		local n = 0
		fn(function() n = n + 1 end)
		return n
	end

	it("gives the same answers through the executor, with no step over the cap of the test's clock", function()
		local v = V().signatures[10]
		local Ex = AzerothAccord.Executor
		local out = {}
		Ex:Run("check", "sign", function(yield) out.sig = Ed().Sign(hex(v.msg), hex(v.seed), hex(v.pk), yield) end)
		Ex:Run("check", "verify", function(yield) out.ok = Ed().Verify(hex(v.sig), hex(v.msg), hex(v.pk), yield) end)
		Ex:Run("check", "key", function(yield) out.key = Ed().CheckKey(hex(v.pk), yield) end)
		Mock.Advance(30)
		eq(tohex(out.sig), v.sig) eq(out.ok, true) eq(out.key, true)
	end)

	it("stops often: at least forty times in each operation", function()
		local v = V().signatures[10]
		local n = yields(function(y) return Ed().Verify(hex(v.sig), hex(v.msg), hex(v.pk), y) end)
		truthy(n >= 45, "verify " .. n)
		n = yields(function(y) return Ed().Sign(hex(v.msg), hex(v.seed), hex(v.pk), y) end)
		truthy(n >= 40, "sign " .. n)
		n = yields(function(y) return Ed().CheckKey(hex(v.pk), y) end)
		truthy(n >= 40, "key " .. n)
	end)

	it("several operations interleaved at every step do not disturb each other", function()
		local jobs = {}
		for i = 1, 12 do
			local v = V().signatures[i]
			local changed = hex(v.msg) .. "x"
			jobs[#jobs + 1] = { coroutine.create(function()
				return Ed().Verify(hex(v.sig), hex(v.msg), hex(v.pk), coroutine.yield) end), true }
			jobs[#jobs + 1] = { coroutine.create(function()
				return Ed().Verify(hex(v.sig), changed, hex(v.pk), coroutine.yield) end), false }
			jobs[#jobs + 1] = { coroutine.create(function()
				return tohex(Ed().Sign(hex(v.msg), hex(v.seed), hex(v.pk), coroutine.yield)) end), v.sig }
		end
		local left = #jobs
		while left > 0 do
			for _, j in ipairs(jobs) do
				if not j.done then
					local ok, answer = coroutine.resume(j[1])
					truthy(ok, answer)
					if coroutine.status(j[1]) == "dead" then j.done, left = true, left - 1 eq(answer, j[2]) end
				end
			end
		end
		truthy(#Ed()._.pool <= 2, "the pool stays small")
	end)
end)
