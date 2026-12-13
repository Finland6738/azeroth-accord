-- Ed25519: signatures (RFC 8032) in pure Lua 5.1 for the new sync engine (M26.5, SPEC-29 §10.5). Nothing uses it yet but
-- /accord measure. From the development tool tools/bench/AccordBench (original code, written from the published algorithm and
-- the twisted Edwards formulas of Hisil, Wong, Carter and Dawson, 2008), measured in the real client (SPEC-28 §10).
--
--   Ed.PublicKey(seed [, yield])          32 bytes -> the public key, 32 bytes
--   Ed.Sign(msg, seed [, pk [, yield]])   -> the signature, 64 bytes. No randomness is needed (RFC 8032)
--   Ed.Verify(sig, msg, pk [, yield])     -> true, or false and a short reason
--   Ed.CheckKey(pk [, yield])             -> true, or false and a reason: the key is a point of the group of prime order. Asked
--                                         once for each key, when it is first heard: as dear as a verification
-- Each gives nil and a reason when the client has no `bit` library.
--
-- The strict profile (owner, 2026-12-11): S below L, no cofactor, one signature at a time; a key or an R of small order, and
-- a coordinate that is not in its one canonical form, are refused. So every client gives the same answer for the same bytes.
--
-- `yield` is a job's of the executor (Core/Executor.lua). It is called between steps of well under a millisecond in the
-- client that was measured. Two operations may be in progress at the same time (a job waits while another runs): each works on
-- an engine of its own, taken from a small pool. Not constant-time: whoever can time this code is on the player's computer and
-- can read the key anyway (ENG-X7).
--
local ADDON_NAME, ns = ...
ns = ns or {}
local Ed = {}
ns.Ed25519, ns.modules = Ed, ns.modules or {}
ns.modules.Ed25519 = Ed

local floor = math.floor
local byte, char, sub = string.byte, string.char, string.sub
local concat, tremove = table.concat, table.remove

local F = ns.Field25519
local mul, sq, mulLoop, fadd, fsub = F.mul, F.sq, F.mulLoop, F.add, F.sub
local fe, fcopy, fset, ftobytes, ffrombytes, bytesEqualZero, hexbytes = F.new, F.copy, F.set, F.toBytes, F.fromBytes, F.isZero, F.hexbytes
local D, D2, SQRTM1, ZERO, ONE = F.D, F.D2, F.SQRTM1, F.ZERO, F.ONE
local NL = 15                 -- limbs of a field element
local BASE = hexbytes("5866666666666666666666666666666666666666666666666666666666666666")   -- the base point
Ed.generated = F.generated

-- ---- one engine --------------------------------------------------------------------------------------------------
-- Everything with working values of its own. Points are in extended coordinates {X, Y, Z, T}: x = X/Z, y = Y/Z, xy = T/Z; the
-- points of the tables in the cached form {Y+X, Y-X, 2Z, 2dT}, so that an addition costs 8 multiplications.
local function newPoint() return { fe(), fe(), fe(), fe() } end
local newCached = newPoint

local tableB          -- 1 .. 15 times the base point, cached form; built on first use, shared by every engine

local function newEngine()
	local E = {}
	local pause                  -- the yield of the operation in progress
	local function rest() if pause then pause() end end
	function E.Begin(yield) pause = yield end

	local function sqn(r, a, n)        -- r = a^(2^n)
		sq(r, a)
		for i = 2, n do
			sq(r, r)
			if i % 25 == 0 then rest() end
		end
	end

	-- The two exponentiations of the field, by the usual addition chain: z^(2^252 - 3) (square roots) and z^(p - 2)
	-- (inverse). 
	local z2, z9, z11, z5, z10, z20, z40, z50, z100, z200, z250, zt = fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe()
	local function chain(z)
		sq(z2, z)                       -- 2
		sqn(zt, z2, 2)                  -- 8
		mul(z9, zt, z)                  -- 9
		mul(z11, z9, z2)                -- 11
		sq(zt, z11)                     -- 22
		mul(z5, zt, z9)                 -- 2^5 - 1
		sqn(zt, z5, 5)
		mul(z10, zt, z5)                -- 2^10 - 1
		sqn(zt, z10, 10)
		mul(z20, zt, z10)               -- 2^20 - 1
		sqn(zt, z20, 20)
		mul(z40, zt, z20)               -- 2^40 - 1
		sqn(zt, z40, 10)
		mul(z50, zt, z10)               -- 2^50 - 1
		sqn(zt, z50, 50)
		mul(z100, zt, z50)              -- 2^100 - 1
		rest()
		sqn(zt, z100, 100)
		mul(z200, zt, z100)             -- 2^200 - 1
		sqn(zt, z200, 50)
		mul(z250, zt, z50)              -- 2^250 - 1
	end
	local function pow22523(r, z)       -- z^(2^252 - 3)
		chain(z)
		sqn(zt, z250, 2)
		mul(r, zt, z)
	end
	local function finvert(r, z)        -- z^(p - 2)
		chain(z)
		sqn(zt, z250, 5)
		mul(r, zt, z11)
	end

	local diff = fe()
	local function fequal(a, b)
		fsub(diff, a, b)
		return bytesEqualZero(ftobytes(diff))
	end

	-- ---- points ------------------------------------------------------------------------------------------------------

	local sA, sB, sC, sE, sF, sG, sH, sI = fe(), fe(), fe(), fe(), fe(), fe(), fe(), fe()
	-- R = 2P (R may be P). The last coordinate T is only computed when `needT`.
	local function dbl(R, P, needT)
		local X, Y, Z = P[1], P[2], P[3]
		sq(sA, X)
		sq(sB, Y)
		sq(sC, Z)
		fadd(sC, sC, sC)                  -- 2 Z^2
		fadd(sH, sA, sB)                  -- A + B
		fadd(sE, X, Y)
		sq(sE, sE)
		fsub(sE, sH, sE)                  -- E' = A + B - (X+Y)^2
		fsub(sG, sA, sB)                  -- G' = A - B
		fadd(sF, sC, sG)                  -- F' = C + G'
		mul(R[1], sE, sF)                 -- X3 = E' F'
		mul(R[2], sG, sH)                 -- Y3 = G' H'
		if needT then mul(R[4], sE, sH) end   -- T3 = E' H'
		mul(R[3], sF, sG)                 -- Z3 = F' G'
	end

	-- C <- cached form of P
	local function toCached(C, P)
		fadd(C[1], P[2], P[1])
		fsub(C[2], P[2], P[1])
		fadd(C[3], P[3], P[3])
		mul(C[4], P[4], D2)
	end

	-- R = P + Q, Q in cached form (R may be P).
	local function addCached(R, P, Q)
		fsub(sA, P[2], P[1])
		mul(sA, sA, Q[2])                 -- A = (Y1 - X1)(Y2 - X2)
		fadd(sB, P[2], P[1])
		mul(sB, sB, Q[1])                 -- B = (Y1 + X1)(Y2 + X2)
		mul(sC, P[4], Q[4])               -- C = T1 2d T2
		mul(sI, P[3], Q[3])               -- D = 2 Z1 Z2
		fsub(sE, sB, sA)
		fsub(sF, sI, sC)
		fadd(sG, sI, sC)
		fadd(sH, sB, sA)
		mul(R[1], sE, sF)
		mul(R[2], sG, sH)
		mul(R[4], sE, sH)
		mul(R[3], sF, sG)
	end

	-- 1, 2, ..., 15 times the point P as cached entries 1 .. 15 of a new table.
	local function buildTable(P)
		local tbl = {}
		tbl[1] = newCached()
		toCached(tbl[1], P)
		local cur = newPoint()
		for i = 1, 4 do fcopy(cur[i], P[i]) end
		for i = 2, 15 do
			if i == 2 then dbl(cur, cur, true) else addCached(cur, cur, tbl[1]) end
			tbl[i] = newCached()
			toCached(tbl[i], cur)
			if i % 4 == 0 then rest() end
		end
		return tbl
	end

	-- Decodes 32 bytes into the point `P` (or its negative). Returns false and a reason when the bytes are not a point.
	local u, v, v3, v7, xx, chk = fe(), fe(), fe(), fe(), fe(), fe()
	local function decode(P, s, negate)
		local top = byte(s, 32)
		local sign = (top >= 128) and 1 or 0
		-- the y coordinate must be canonical (< p)
		if top % 128 == 127 and byte(s, 1) >= 237 then
			local all = true
			for i = 2, 31 do if byte(s, i) ~= 255 then all = false break end end
			if all then return false, "y not canonical" end
		end
		local X, Y, Z, T = P[1], P[2], P[3], P[4]
		ffrombytes(Y, s)
		sq(xx, Y)                          -- y^2
		fsub(u, xx, ONE)                   -- u = y^2 - 1
		mul(v, xx, D)
		fadd(v, v, ONE)                    -- v = d y^2 + 1
		sq(v3, v)
		mul(v3, v3, v)                     -- v^3
		sq(v7, v3)
		mul(v7, v7, v)                     -- v^7
		mul(v7, v7, u)                     -- u v^7
		pow22523(X, v7)
		rest()
		mul(X, X, u)
		mul(X, X, v3)                      -- x = u v^3 (u v^7)^((p-5)/8)
		sq(chk, X)
		mul(chk, chk, v)                   -- v x^2
		if not fequal(chk, u) then
			fadd(sE, chk, u)               -- is v x^2 = -u ?
			if not bytesEqualZero(ftobytes(sE)) then return false, "not on the curve" end
			mul(X, X, SQRTM1)
		end
		rest()
		local xb = ftobytes(X)
		local isZero = bytesEqualZero(xb)
		if isZero and sign == 1 then return false, "x = 0 with sign bit" end
		if (xb[1] % 2 == 1) ~= (sign == 1) then fsub(X, ZERO, X) end   -- the sign of x is the top bit
		if negate then fsub(X, ZERO, X) end
		fset(Z, 1)
		mul(T, X, Y)
		return true
	end


	local Q, Pa = newPoint(), newPoint()
	local zinv, xa, ya = fe(), fe(), fe()

	local function identity(P)
		for i = 1, 4 do fset(P[i], 0) end
		fset(P[2], 1)
		fset(P[3], 1)
	end

	function E.Base()
		if tableB then return tableB end
		local P = newPoint()
		decode(P, BASE, false)
		rest()
		tableB = buildTable(P)
		return tableB
	end

	-- Q = [a]P1 + [b]P2 from the windows of 4 bits of both scalars (64 nibbles, the lowest first) and the tables of the two
	-- points; the second pair may be missing.
	function E.Ladder(an, t1, bn, t2)
		identity(Q)
		local started = false
		for idx = 64, 1, -1 do
			if started then
				dbl(Q, Q, false) dbl(Q, Q, false) dbl(Q, Q, false) dbl(Q, Q, true)
			end
			local a, b = an[idx], bn and bn[idx] or 0
			if a ~= 0 then addCached(Q, Q, t1[a]) started = true end
			if b ~= 0 then addCached(Q, Q, t2[b]) started = true end
			if idx % 2 == 1 then rest() end
		end
	end

	-- The 32 bytes of Q.
	function E.Encode()
		finvert(zinv, Q[3])
		rest()
		mul(xa, Q[1], zinv)
		mul(ya, Q[2], zinv)
		local yb, xb = ftobytes(ya), ftobytes(xa)
		if xb[1] % 2 == 1 then yb[32] = yb[32] + 128 end
		return char(unpack(yb))
	end

	-- The table of the point of 32 bytes (of its negative with `negate`), or nil and why it is not one.
	function E.Table(bytes, negate)
		local ok, why = decode(Pa, bytes, negate)
		if not ok then return nil, why end
		rest()
		return buildTable(Pa)
	end
	return E
end

local pool = {}
-- Runs fn(engine, ...) on a free engine. An operation whose job was dropped half way leaves its engine to the collector.
local function with(yield, fn, ...)
	local E = tremove(pool) or newEngine()
	E.Begin(yield)
	local a, b = fn(E, ...)
	E.Begin(nil)
	if #pool < 2 then pool[#pool + 1] = E end
	return a, b
end

-- ---- scalars -----------------------------------------------------------------------------------------------------
-- Scalars are reduced mod L = 2^252 + c with limbs of 12 bits (252 = 21 limbs): 2^252 = -c.
local LC = { 1005, 3933, 2652, 1585, 2066, 3429, 1948, 2607, 2526, 3567, 20 }   -- c, 11 limbs
local LL = { 1005, 3933, 2652, 1585, 2066, 3429, 1948, 2607, 2526, 3567, 20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1 }   -- L

local function limbs12(s)
	local out, acc, nb = {}, 0, 0
	for i = 1, #s do
		acc = acc + byte(s, i) * 2 ^ nb
		nb = nb + 8
		if nb >= 12 then
			local m = acc % 4096
			out[#out + 1] = m
			acc = (acc - m) / 4096
			nb = nb - 12
		end
	end
	if nb > 0 then out[#out + 1] = acc end
	return out
end

-- Carries so that every limb but the last is in 0 .. 4095 (the last one keeps the sign).
local function settle(x, n)
	for k = 1, n - 1 do
		local m = x[k] % 4096
		x[k + 1] = x[k + 1] + (x[k] - m) / 4096
		x[k] = m
	end
end

-- A number of 12-bit limbs mod L, as 22 limbs in 0 .. L-1.
local function reduceLimbs(x)
	for _ = 1, 4 do
		local n = #x
		if n < 22 then for k = n + 1, 22 do x[k] = 0 end n = 22 end
		local hi = n - 21
		-- the product reaches limb hi + 10; at least 22 limbs are kept so that a negative value shows in the last one
		local len = hi + 10
		if len < n then len = n end
		if len < 22 then len = 22 end
		local r = {}
		for k = 1, len do r[k] = (k <= 21) and x[k] or 0 end
		for i = 1, hi do
			local h = x[21 + i]
			if h ~= 0 then
				for j = 1, 11 do r[i + j - 1] = r[i + j - 1] - h * LC[j] end
			end
		end
		settle(r, len)
		while len > 22 and r[len] == 0 do r[len] = nil len = len - 1 end
		x = r
	end
	-- here the value is in (-L, 2L): bring it into 0 .. L-1
	for k = #x + 1, 22 do x[k] = 0 end
	local function geL()
		for k = 22, 1, -1 do
			if x[k] ~= LL[k] then return x[k] > LL[k] end
		end
		return true
	end
	while x[22] < 0 do
		for k = 1, 22 do x[k] = x[k] + LL[k] end
		settle(x, 22)
	end
	while geL() do
		for k = 1, 22 do x[k] = x[k] - LL[k] end
		settle(x, 22)
	end
	return x
end

-- The 64 bytes of a hash (little-endian) mod L.
local function reduceL(digest) return reduceLimbs(limbs12(digest)) end

-- 64 nibbles (little-endian, index 1 = lowest) of a table of 12-bit limbs
local function nibblesOfLimbs(x)
	local out = {}
	for q = 0, 63 do
		local limb = x[floor(q / 3) + 1] or 0
		local shift = 16 ^ (q % 3)
		out[q + 1] = floor(limb / shift) % 16
	end
	return out
end
local function nibblesOfBytes(s)
	local out = {}
	for i = 1, 32 do
		local v = byte(s, i)
		out[2 * i - 1] = v % 16
		out[2 * i] = (v - v % 16) / 16
	end
	return out
end
-- S (32 bytes) < L ?
local function scalarBelowL(s)
	local x = limbs12(s)
	for k = #x + 1, 22 do x[k] = 0 end
	for k = 22, 1, -1 do
		if x[k] ~= LL[k] then return x[k] < LL[k] end
	end
	return false
end

-- ---- the operations ----------------------------------------------------------------------------------------------
-- The eight points of small order in their canonical bytes, without the sign bit of x: y = 1, -1, 0, and the two values of
-- the points of order 8. With them a signature would hold for many messages.
local SMALL = {}
for _, h in ipairs({ "0100000000000000000000000000000000000000000000000000000000000000",
	"ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
	"0000000000000000000000000000000000000000000000000000000000000000",
	"26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc05",
	"c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a" }) do SMALL[hexbytes(h)] = true end
local function smallOrder(bytes)
	return SMALL[sub(bytes, 1, 31) .. char(byte(bytes, 32) % 128)] == true
end

-- (a * b + c) mod L, each of 22 limbs of 12 bits: the limbs of a product stay below 22 * 2^24 < 2^29.
local function mulAddL(a, b, c)
	local x = {}
	for i = 1, 45 do x[i] = c[i] or 0 end
	for i = 1, 22 do
		local ai = a[i] or 0
		if ai ~= 0 then for j = 1, 22 do x[i + j - 1] = x[i + j - 1] + ai * (b[j] or 0) end end
	end
	settle(x, 45)
	while #x > 22 and x[#x] == 0 do x[#x] = nil end
	return reduceLimbs(x)
end

local function bytesOfLimbs(x)
	local out, acc, nb = {}, 0, 0
	for k = 1, 22 do
		acc = acc + x[k] * 2 ^ nb
		nb = nb + 12
		while nb >= 8 and #out < 32 do
			local v = acc % 256
			out[#out + 1] = char(v)
			acc = (acc - v) / 256
			nb = nb - 8
		end
	end
	return concat(out)
end

local sha512 = function(...) return ns.Sha512.Digest(...) end

-- The secret scalar (clamped, as 32 bytes) and the prefix of a seed (RFC 8032 §5.1.5).
local function expand(seed, yield)
	local h, why = sha512(seed, yield)
	if not h then return nil, why end
	local first, last = byte(h, 1), byte(h, 32)
	return char(first - first % 8) .. sub(h, 2, 31) .. char(last % 64 + 64), sub(h, 33, 64)
end

local function publicKey(E, a)
	E.Ladder(nibblesOfBytes(a), E.Base())
	return E.Encode()
end

function Ed.PublicKey(seed, yield)
	if type(seed) ~= "string" or #seed ~= 32 then return nil, "bad seed length" end
	local a, why = expand(seed, yield)
	if not a then return nil, why end
	return (with(yield, publicKey, a))
end

local function sign(E, msg, a, prefix, pk, yield)
	pk = pk or publicKey(E, a)
	local r = reduceL(sha512(prefix .. msg, yield))
	E.Ladder(nibblesOfLimbs(r), E.Base())
	local R = E.Encode()
	local k = reduceL(sha512(R .. pk .. msg, yield))
	return R .. bytesOfLimbs(mulAddL(k, limbs12(a), r))
end

function Ed.Sign(msg, seed, pk, yield)
	if type(msg) ~= "string" then return nil, "no message" end
	if type(seed) ~= "string" or #seed ~= 32 then return nil, "bad seed length" end
	if pk ~= nil and (type(pk) ~= "string" or #pk ~= 32) then return nil, "bad key length" end
	local a, prefix = expand(seed, yield)
	if not a then return nil, prefix end
	return (with(yield, sign, msg, a, prefix, pk, yield))
end

local function verify(E, sig, msg, pk, yield)
	local R, S = sub(sig, 1, 32), sub(sig, 33, 64)
	local tableA, why = E.Table(pk, true)
	if not tableA then return false, "key: " .. why end
	local h, none = sha512(R .. pk .. msg, yield)
	if not h then return nil, none end
	-- R' = [S]B - [k]A in its one canonical form: an R written in another way never equals it
	E.Ladder(nibblesOfBytes(S), E.Base(), nibblesOfLimbs(reduceL(h)), tableA)
	if E.Encode() ~= R then return false, "signature does not match" end
	return true
end

function Ed.Verify(sig, msg, pk, yield)
	if type(msg) ~= "string" then return false, "no message" end
	if type(sig) ~= "string" or #sig ~= 64 then return false, "bad signature length" end
	if type(pk) ~= "string" or #pk ~= 32 then return false, "bad key length" end
	if not scalarBelowL(sub(sig, 33, 64)) then return false, "S out of range" end
	if smallOrder(pk) then return false, "key of small order" end
	if smallOrder(sub(sig, 1, 32)) then return false, "R of small order" end
	return with(yield, verify, sig, msg, pk, yield)
end

local IDENTITY = char(1) .. string.rep("\0", 31)
local function checkKey(E, pk)
	local tableA, why = E.Table(pk, false)
	if not tableA then return false, "key: " .. why end
	E.Ladder(nibblesOfLimbs(LL), tableA)          -- [L]A is the identity only in the group of prime order
	if E.Encode() ~= IDENTITY then return false, "key outside the group of prime order" end
	return true
end

function Ed.CheckKey(pk, yield)
	if type(pk) ~= "string" or #pk ~= 32 then return false, "bad key length" end
	if smallOrder(pk) then return false, "key of small order" end
	return with(yield, checkKey, pk)
end

-- The pieces the tests look at.
Ed._ = { mul = mul, sq = sq, mulLoop = mulLoop, fe = fe, tobytes = ftobytes, frombytes = ffrombytes, reduceL = reduceL,
	hexbytes = hexbytes, pool = pool }

if ns.addon then ns.addon.Ed25519 = Ed end
