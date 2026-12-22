-- The new sync engine: the signed list of a writer (Engine/Seal.lua; M27.2, SPEC-29 §8.2). The same bytes as a second
-- implementation (tools/engine_vectors.py), one change = one page, a list rebuilt from its differences, what is refused, and
-- the work in small steps. ENG-D3, T26 (the part of the list).
before_boot(function(M) M.plain = true end)   -- the real hashes and signatures: no engine store with its fast ones (Tests/lib/harness.lua)
local function S() return AzerothAccord.Engine.Seal end
local function R() return AzerothAccord.Engine.Revision end
local function B() return AzerothAccord.Engine.Bytes end
local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end
local vectors
local function V()
	vectors = vectors or loadstring(Mock.ReadFixture("engine_vectors.lua"))()
	return vectors.seals
end

local keys = {}
local function key(n)
	if not keys[n] then
		local seed = ("key %-28s"):format(n)
		local pk = AzerothAccord.Ed25519.PublicKey(seed)
		keys[n] = { seed = seed, pk = pk, writer = R().Writer(pk) }
	end
	return keys[n]
end
local GUILD
local function guild() GUILD = GUILD or S().Guild("Realm/Accord") return GUILD end

local function entry(i, set)
	local h = ""
	for k = 1, 4 do h = h .. B().Number(AzerothAccord.Hash.Fast(k .. "entry" .. i * 7919 .. k), 4) end   -- spread enough, and quick
	return { s = set or "handbook", g = i, l = B().ToText(h), t = 1000 + i, n = 5, e = i % 3 == 0 and 20000 or nil }
end
local function entries(from, to)
	local out = {}
	for i = from, to do out[#out + 1] = entry(i) end
	return out
end
local function sign(list, over, last, yield)
	local f = { guild = guild(), shelf = "page", stamp = 10 ^ 9, session = 5, list = list }
	for k, v in pairs(over or {}) do f[k] = v end
	return S().Sign(key("a"), f, last, yield)
end
local function same(a, b)
	eq(a.c, b.c) eq(a.k, b.k)
	deepEq(a.l, b.l) deepEq(a.q, b.q)
end

describe("a list", function()
	it("is the one of the second implementation, with its signature", function()
		for i, v in ipairs(V()) do
			local pk = AzerothAccord.Ed25519.PublicKey(v.seed)
			local k = { seed = v.seed, pk = pk, writer = R().Writer(pk) }
			local add = {}
			for _, e in ipairs(v.entries) do
				eq(R().Tag(v.set, e.i), e.g)
				add[#add + 1] = { s = v.set, g = e.g, l = e.l, t = e.t, n = e.n, e = e.e > 0 and e.e or nil }
			end
			local list = S().Edit(S().EmptyList(), add)
			local seal = S().Sign(k, { guild = S().Guild(v.guild), shelf = AzerothAccord.Engine.Sets.SHELF[v.shelf], stamp = v.stamp,
				session = v.session, full = v.full, part = v.part, floor = v.floor, list = list })
			eq(S().Text(seal, S().Guild(v.guild)), v.signed, "signed text " .. i)
			eq(seal.g, v.sig, "signature " .. i)
			eq(S().Verify(seal, pk, S().Guild(v.guild)), true)
		end
	end)

	it("is the same whatever the order of the changes, and one change touches one page", function()
		local all = S().Edit(S().EmptyList(), entries(1, 200))
		local step = S().EmptyList()
		for i = 200, 1, -7 do step = S().Edit(step, entries(math.max(1, i - 6), i)) end
		same(step, all)
		eq(all.c, 200) eq(all.k, 4, "sixteen pages of 12.5 on average")
		local other = S().Edit(all, { entry(500) }, { [entry(3).l] = true })
		local changed = 0
		for i = 1, 16 do if other.q[i] ~= all.q[i] then changed = changed + 1 end end
		truthy(changed <= 2 and changed >= 1, changed)
		eq(other.c, 200)
		same(S().Edit(other, { entry(3) }, { [entry(500).l] = true }), all)
		same(S().Edit(all, entries(1, 10)), all)   -- what is there already changes nothing
		same(S().Edit(all, nil, { nothing = nil }), all)
		same(S().Edit(S().Edit(all, entries(201, 900)), nil, (function()
			local out = {}
			for i = 201, 900 do out[entry(i).l] = true end
			return out
		end)()), all)
	end)

	it("no page is larger than one message may carry, also with 2,000 entries; more are refused", function()
		local list = S().Edit(S().EmptyList(), entries(1, 2000))
		eq(list.c, 2000)
		local worst = 0
		for _, page in S().Pages(list) do worst = math.max(worst, #page) end
		truthy(worst * S().ENTRY <= 1100, "the largest page has " .. worst .. " entries")
		local none, why = S().Edit(list, { entry(2001) })
		isNil(none) eq(why, "entries")
		eq(S().Edit(list, { entry(2001) }, { [entry(1).l] = true }).c, 2000)
	end)

	it("is rebuilt from its differences", function()
		local old = S().Edit(S().EmptyList(), entries(1, 60))
		for _, c in ipairs({ { entries(61, 62), {} }, { {}, { [entry(4).l] = true } }, { entries(61, 90), { [entry(1).l] = true } }, { {}, {} } }) do
			local new = S().Edit(old, c[1], c[2])
			local add, remove = S().Differences(old, new)
			eq(#add, #c[1])
			same(S().Edit(old, add, remove), new)
		end
	end)
end)

describe("a seal", function()
	it("holds for its writer, its guild and nothing else (ENG-D3)", function()
		local list = S().Edit(S().EmptyList(), entries(1, 40))
		local seal = sign(list, { full = { 1, 2, 9 }, part = { [4] = 77 } })
		local pk = key("a").pk
		eq(S().Verify(seal, pk, guild()), true)
		eq(select(2, S().Verify(seal, pk, S().Guild("Realm/Other"))), "signature")
		eq(select(2, S().Verify(seal, key("b").pk, guild())), "writer")
		local function changed(fn, want)
			local c = copy(seal)
			fn(c)
			local ok, why = S().Verify(c, pk, guild())
			eq(ok, false)
			eq(why, want)
		end
		changed(function(c) c.t = c.t + 1 end, "signature")
		changed(function(c) c.n = 6 end, "signature")
		changed(function(c) c.f[2] = 3 end, "signature")
		changed(function(c) c.p[4] = 78 end, "signature")
		changed(function(c) c.p = {} end, "signature")
		changed(function(c) c.o = 4 end, "signature")
		changed(function(c) c.g = c.g:gsub("^.", c.g:sub(1, 1) == "A" and "B" or "A") end, "signature")
		changed(function(c) c.h = 1 end, "shelf")
		changed(function(c) c.L = S().Edit(c.L, { entry(41) }) end, "signature")
		changed(function(c) c.L = S().Edit(c.L, nil, { [entry(7).l] = true }) end, "signature")
		local wrong = copy(seal)
		wrong.L.q[1], wrong.d = "nonsense", "nonsense"
		eq(S().Verify(wrong, pk, guild()), true, "fingerprints that came with it are never believed")
		eq(wrong.L.q[1], list.q[1]) eq(wrong.d, seal.d)
	end)

	it("with a list that is not in its one form is refused, without an error (T13)", function()
		local list = S().Edit(S().EmptyList(), entries(1, 40))
		local seal = sign(list)
		local function refused(fn, want)
			local c = copy(seal)
			fn(c)
			local ok, why = S().CheckShape(c)
			isNil(ok)
			eq(why, want)
		end
		refused(function(c) c.L.l[1] = "****" end, "page")
		refused(function(c) c.L.l[1] = c.L.l[1]:sub(1, -5) end, "page")
		refused(function(c) c.L.l[1] = nil end, "page")
		refused(function(c) c.L.l[1], c.L.l[2] = c.L.l[2], c.L.l[1] end, "page")
		refused(function(c)
			local e = S().OpenPage(c.L.l[1])
			e[1], e[2] = e[2], e[1]
			c.L.l[1] = S().PageText(e)
		end, "page")
		refused(function(c) c.L.c = 39 end, "list")
		refused(function(c) c.L.k = 5 end, "list")
		refused(function(c) c.L.c = 2001 end, "list")
		refused(function(c) c.t = 1000 end, "page")            -- an entry younger than its seal
		refused(function(c) c.f = { 3, 2 } end, "sessions")
		refused(function(c) c.f = { 3, [5] = 9 } end, "sessions")
		refused(function(c) c.p = { x = 1 } end, "sessions")
		refused(function(c) c.g = "short" end, "shape")
		refused(function(c) c.w = 12 end, "shape")
		refused(function(c) c.L = "list" end, "list")
		for _, v in ipairs({ 5, "x", {}, true }) do isNil((S().CheckShape(v))) end
		-- an officers' record in a list of another shelf makes it all worthless
		local mixed = copy(seal)
		mixed.L = S().Edit(S().EmptyList(), { entry(1), entry(2, "onotes") })
		eq(select(2, S().CheckShape(mixed)), "shelf")
	end)

	it("knows its own session up to now, the whole ones, and the others up to a moment", function()
		local seal = { n = 5, t = 100, f = { 1, 3, 9, 12 }, p = { [7] = 50 }, o = 10 }
		for _, c in ipairs({ { 5, 100, true }, { 5, 101, false }, { 1, 999, true }, { 12, 1, true }, { 3, 5, true }, { 9, 5, true }, { 2, 11, false }, { 2, 10, true },
			{ 7, 50, true }, { 7, 51, false }, { 13, 11, false } }) do eq(S().Knows(seal, c[1], c[2]), c[3], c[1] .. " " .. c[2]) end
		deepEq(S().AddSession({ 1, 3 }, 2), { 1, 2, 3 })
		deepEq(S().AddSession({}, 2), { 2 })
		deepEq(S().AddSession({ 1 }, 2), { 1, 2 })
		local f = { 1, 2 }
		eq(S().AddSession(f, 2), f)
	end)

	it("a record that ends does not change it (the vouched rows of M25 did)", function()
		local list = S().Edit(S().EmptyList(), entries(1, 10))
		local seal = sign(list)
		truthy(20000 < R().Day(GetServerTime()), "a third of them ended long ago")
		eq(S().Verify(seal, key("a").pk, guild()), true)
	end)

	it("works in slices, and uses again what did not change", function()
		local hashed = 0
		local real = AzerothAccord.Hash.SHA256
		AzerothAccord.Hash.SHA256 = function(text, yield) hashed = hashed + #text return real(text, yield) end
		local list = S().Edit(S().EmptyList(), entries(1, 320))
		local n, full = 0, {}
		for i = 1, 400 do full[i] = i end
		local seal = sign(list, { full = full })
		hashed = 0
		local nextOne = S().Edit(list, { entry(900) }, { [entry(5).l] = true }, function() n = n + 1 end)
		truthy(hashed < 3000, "one or two pages: " .. hashed)
		local p = seal.p
		hashed = 0
		local second = sign(nextOne, { full = full, part = p, stamp = 10 ^ 9 + 1 }, seal, function() n = n + 1 end)
		truthy(hashed < 1000, "the sessions are not hashed again: " .. hashed)
		eq(S().Verify(second, key("a").pk, guild(), function() n = n + 1 end), true)
		truthy(n > 100)
		AzerothAccord.Hash.SHA256 = real
	end)
end)
