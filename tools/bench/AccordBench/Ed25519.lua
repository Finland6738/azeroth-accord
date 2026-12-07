-- AccordBench: Ed25519 signature verification (RFC 8032 §5.1.7) in pure Lua 5.1, written for the one-day test of
-- SPEC-28 §10: how long does one verification take in the real WoW Forever client?
-- Original code, written from the published algorithm (RFC 8032, and the "twisted Edwards curve" addition formulas of
-- Hisil, Wong, Carter and Dawson, 2008). Not part of the AzerothAccord addon: this folder is never packaged.
--
-- Design (everything is plain doubles, no 64-bit integers and no `bit` library in this file):
--   * A field element of GF(2^255 - 19) is a table of 15 limbs of 17 bits (15 * 17 = 255, so 2^255 = 19 wraps in one
--     step). A limb product is below 2^38, a sum of 15 of them (with the wrap factor 19) below 2^46: exact in a double.
--     Additions and subtractions are NOT carried: limbs may grow to 2^21 in magnitude between two multiplications.
--   * The multiplication and the squaring are written out without loops (generated once, at load, with loadstring;
--     the generic loop version is the fallback and the reference of the tests).
--   * The curve is handled in extended coordinates (X, Y, Z, T); the points of the tables are kept in the "cached"
--     form (Y+X, Y-X, 2Z, 2dT) so that an addition costs 8 multiplications.
--   * [S]B - [k]A is computed by the interleaved fixed-window method: 4-bit windows of both scalars, 252 doublings
--     in one pass. The table of B is built once (the first call) and kept.
--   * The scalar k = SHA-512(R || A || M) mod L is reduced by folding with 2^252 = -c (mod L).
-- A verification is not re-entrant (module-level scratch values), and not constant-time: it handles public data only.
--
-- verify(sig, msg, pk [, hook]) -> true, or false and a short reason. `hook(stage)`, when given, is called at the start
-- of each stage ("hash", "decode", "tableA", "tableB" once, "ladder" every 4 bits, "encode", then "done"): the
-- benchmark uses it to time the stages and to yield to the client between two slices of work.
local _, ns = ...
ns = ns or {}
local Sha = assert(ns.Sha, "Sha.lua must be loaded first")
local Ed = {}
ns.Ed25519 = Ed

local floor = math.floor
local byte, char, sub, format = string.byte, string.char, string.sub, string.format
local concat = table.concat

local B17 = 131072            -- 2^17, the limb radix of the field
local NL = 15                 -- limbs

-- ---- code generation ---------------------------------------------------------------------------------------------
local function names(prefix, from, to)
	local t = {}
	for i = from, to do t[#t + 1] = prefix .. i end
	return concat(t, ", ")
end

local function carryCode()
	local s = { "local m" }
	for i = 0, 13 do
		s[#s + 1] = format("m = c%d %% %d; c%d = c%d + (c%d - m) / %d; c%d = m", i, B17, i + 1, i + 1, i, B17, i)
	end
	s[#s + 1] = format("m = c14 %% %d; c0 = c0 + 19 * ((c14 - m) / %d); c14 = m", B17, B17)
	s[#s + 1] = format("m = c0 %% %d; c1 = c1 + (c0 - m) / %d; c0 = m", B17, B17)
	for i = 0, 14 do s[#s + 1] = format("r[%d] = c%d", i + 1, i) end
	return concat(s, "\n")
end

-- The straightforward text builders (kept simple: one line per statement).
local function build(square)
	local s = {}
	local function add(line) s[#s + 1] = line end
	add("return function(r, a, b)")
	for i = 0, 14 do add(format("local a%d = a[%d]", i, i + 1)) end
	if square then
		-- pair (i <= j): coefficient 1 or 2, times 19 when the weight wraps; the scaled copies of the second factor
		local need = {}
		local terms = {}
		for k = 0, 14 do terms[k] = {} end
		for i = 0, 14 do
			for j = i, 14 do
				local m = i + j
				local coef = (i == j) and 1 or 2
				local k = m
				if m >= 15 then coef, k = coef * 19, m - 15 end
				need[coef .. "_" .. j] = { coef, j }
				local factor = (coef == 1) and ("a" .. j) or ("s" .. coef .. "_" .. j)
				local list = terms[k]
				list[#list + 1] = format("a%d * %s", i, factor)
			end
		end
		for _, n in pairs(need) do
			if n[1] ~= 1 then add(format("local s%d_%d = a%d * %d", n[1], n[2], n[2], n[1])) end
		end
		for k = 0, 14 do add(format("local c%d = %s", k, concat(terms[k], " + "))) end
	else
		for j = 0, 14 do add(format("local b%d = b[%d]", j, j + 1)) end
		for j = 1, 14 do add(format("local g%d = b%d * 19", j, j)) end
		for k = 0, 14 do
			local list = {}
			for i = 0, k do list[#list + 1] = format("a%d * b%d", i, k - i) end
			for i = k + 1, 14 do list[#list + 1] = format("a%d * g%d", i, k + 15 - i) end
			add(format("local c%d = %s", k, concat(list, " + ")))
		end
	end
	add(carryCode())
	add("end")
	return concat(s, "\n")
end

local function buildAddSub(op)
	local s = { "return function(r, a, b)" }
	for i = 1, NL do s[#s + 1] = format("r[%d] = a[%d] %s b[%d]", i, i, op, i) end
	s[#s + 1] = "end"
	return concat(s, "\n")
end

local function compile(src, name)
	if type(loadstring) ~= "function" then return nil end
	local chunk = loadstring(src, name)
	if not chunk then return nil end
	return chunk()
end

-- The generic versions: the fallback without loadstring, and the reference the generated code is tested against.
local function mulLoop(r, a, b)
	local c = {}
	for k = 1, 29 do c[k] = 0 end
	for i = 1, NL do
		local ai = a[i]
		for j = 1, NL do c[i + j - 1] = c[i + j - 1] + ai * b[j] end
	end
	for k = 1, 14 do c[k] = c[k] + 19 * c[k + 15] end
	local m
	for i = 1, 14 do
		m = c[i] % B17
		c[i + 1] = c[i + 1] + (c[i] - m) / B17
		c[i] = m
	end
	m = c[15] % B17
	c[1] = c[1] + 19 * ((c[15] - m) / B17)
	c[15] = m
	m = c[1] % B17
	c[2] = c[2] + (c[1] - m) / B17
	c[1] = m
	for i = 1, NL do r[i] = c[i] end
end
local function addLoop(r, a, b) for i = 1, NL do r[i] = a[i] + b[i] end end
local function subLoop(r, a, b) for i = 1, NL do r[i] = a[i] - b[i] end end

local mul = compile(build(false), "=ed25519.mul") or mulLoop
local sq = compile(build(true), "=ed25519.sq")
local fadd = compile(buildAddSub("+"), "=ed25519.add") or addLoop
local fsub = compile(buildAddSub("-"), "=ed25519.sub") or subLoop
Ed.generated = (sq ~= nil) and mul ~= mulLoop
if not sq then sq = function(r, a) return mul(r, a, a) end end

-- ---- field -------------------------------------------------------------------------------------------------------
local function fe()
	return { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
end
local function fcopy(r, a) for i = 1, NL do r[i] = a[i] end end
local function fset(r, v)
	for i = 1, NL do r[i] = 0 end
	r[1] = v
end

-- Squares `a` n times, in place.
local function sqn(r, a, n)
	sq(r, a)
	for _ = 2, n do sq(r, r) end
end

-- The two exponentiations of the field, by the usual addition chain: z^(2^252 - 3) (square roots) and z^(p - 2)
-- (inverse). Scratch values are module level.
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

-- Canonical little-endian bytes of the value of `a` in 0 .. p-1 (a table of 32 numbers).
local function ftobytes(a)
	local t = {}
	for i = 1, NL do t[i] = a[i] end
	for _ = 1, 3 do
		for i = 1, 14 do
			local m = t[i] % B17
			t[i + 1] = t[i + 1] + (t[i] - m) / B17
			t[i] = m
		end
		local m = t[15] % B17
		t[1] = t[1] + 19 * ((t[15] - m) / B17)
		t[15] = m
	end
	-- one more ripple of the low limb, then: is the value >= p? (value + 19 reaches 2^255)
	for i = 1, 14 do
		local m = t[i] % B17
		t[i + 1] = t[i + 1] + (t[i] - m) / B17
		t[i] = m
	end
	local s = {}
	for i = 1, NL do s[i] = t[i] end
	s[1] = s[1] + 19
	for i = 1, 14 do
		local m = s[i] % B17
		s[i + 1] = s[i + 1] + (s[i] - m) / B17
		s[i] = m
	end
	if s[15] >= B17 then
		s[15] = s[15] - B17
		t = s
	end
	local out, acc, nb = {}, 0, 0
	for i = 1, NL do
		acc = acc + t[i] * 2 ^ nb
		nb = nb + 17
		while nb >= 8 do
			local v = acc % 256
			out[#out + 1] = v
			acc = (acc - v) / 256
			nb = nb - 8
		end
	end
	out[#out + 1] = acc
	return out
end

-- The 15 limbs of the 32 bytes of a string, the top bit (bit 255) ignored.
local function ffrombytes(r, s)
	local acc, nb, idx = 0, 0, 1
	for i = 1, 32 do
		local v = byte(s, i)
		if i == 32 then v = v % 128 end
		acc = acc + v * 2 ^ nb
		nb = nb + 8
		if nb >= 17 and idx <= NL then
			local m = acc % B17
			r[idx] = m
			idx = idx + 1
			acc = (acc - m) / B17
			nb = nb - 17
		end
	end
	if idx <= NL then r[idx] = acc end
end

local function bytesEqualZero(t)
	for i = 1, #t do if t[i] ~= 0 then return false end end
	return true
end
local diff = fe()
local function fequal(a, b)
	fsub(diff, a, b)
	return bytesEqualZero(ftobytes(diff))
end

local function hexbytes(h)
	return (h:gsub("%x%x", function(x) return char(tonumber(x, 16)) end))
end
-- d = -121665/121666 and sqrt(-1) of GF(2^255 - 19), 2d (little-endian bytes)
local D, D2, SQRTM1, ZERO, ONE = fe(), fe(), fe(), fe(), fe()
ONE[1] = 1
ffrombytes(D, hexbytes("a3785913ca4deb75abd841414d0a700098e879777940c78c73fe6f2bee6c0352"))
ffrombytes(SQRTM1, hexbytes("b0a00e4a271beec478e42fad0618432fa7d7fb3d99004d2b0bdfc14f8024832b"))
fadd(D2, D, D)

-- ---- points ------------------------------------------------------------------------------------------------------
-- Extended coordinates {X, Y, Z, T}, x = X/Z, y = Y/Z, xy = T/Z. Cached form {Y+X, Y-X, 2Z, 2dT}.
local function newPoint() return { fe(), fe(), fe(), fe() } end
local function newCached() return { fe(), fe(), fe(), fe() } end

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
	mul(X, X, u)
	mul(X, X, v3)                      -- x = u v^3 (u v^7)^((p-5)/8)
	sq(chk, X)
	mul(chk, chk, v)                   -- v x^2
	if not fequal(chk, u) then
		fadd(sE, chk, u)               -- is v x^2 = -u ?
		if not bytesEqualZero(ftobytes(sE)) then return false, "not on the curve" end
		mul(X, X, SQRTM1)
	end
	local xb = ftobytes(X)
	local isZero = bytesEqualZero(xb)
	if isZero and sign == 1 then return false, "x = 0 with sign bit" end
	if (xb[1] % 2 == 1) ~= (sign == 1) then fsub(X, ZERO, X) end   -- the sign of x is the top bit
	if negate then fsub(X, ZERO, X) end
	fset(Z, 1)
	mul(T, X, Y)
	return true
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

-- The 64 hash bytes (little-endian) mod L as a table of 22 limbs of 12 bits, in 0 .. L-1.
local function reduceL(digest)
	local x = limbs12(digest)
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

-- ---- verification ------------------------------------------------------------------------------------------------
local BASE_BYTES = hexbytes("5866666666666666666666666666666666666666666666666666666666666666")
local tableB          -- 1 .. 15 times the base point, cached form; built on first use

local function baseTable(hook)
	if tableB then return tableB end
	if hook then hook("tableB") end
	local P = newPoint()
	assert(decode(P, BASE_BYTES, false))
	tableB = buildTable(P)
	return tableB
end

local Q, Pa = newPoint(), newPoint()
local zinv, xa, ya = fe(), fe(), fe()

function Ed.verify(sig, msg, pk, hook)
	if type(sig) ~= "string" or #sig ~= 64 then return false, "bad signature length" end
	if type(pk) ~= "string" or #pk ~= 32 then return false, "bad key length" end
	hook = hook or function() end
	local Rbytes, Sbytes = sub(sig, 1, 32), sub(sig, 33, 64)
	if not scalarBelowL(Sbytes) then return false, "S out of range" end
	hook("decode")
	local ok, why = decode(Pa, pk, true)
	if not ok then return false, "key: " .. why end
	hook("hash")
	local k = reduceL(Sha.sha512(Rbytes .. pk .. msg))
	local kn, sn = nibblesOfLimbs(k), nibblesOfBytes(Sbytes)
	hook("tableA")
	local tableA = buildTable(Pa)
	local tableBase = baseTable(hook)
	-- Q = [S]B + [k](-A), the windows of both scalars from the top
	for i = 1, 4 do fset(Q[i], 0) end
	fset(Q[2], 1)
	fset(Q[3], 1)
	local started = false
	for idx = 64, 1, -1 do
		hook("ladder")
		if started then
			dbl(Q, Q, false) dbl(Q, Q, false) dbl(Q, Q, false) dbl(Q, Q, true)
		end
		local s = sn[idx]
		if s ~= 0 then addCached(Q, Q, tableBase[s]) started = true end
		local c = kn[idx]
		if c ~= 0 then addCached(Q, Q, tableA[c]) started = true end
	end
	hook("encode")
	finvert(zinv, Q[3])
	mul(xa, Q[1], zinv)
	mul(ya, Q[2], zinv)
	local yb, xb = ftobytes(ya), ftobytes(xa)
	if xb[1] % 2 == 1 then yb[32] = yb[32] + 128 end
	local want = { byte(Rbytes, 1, 32) }
	for i = 1, 32 do
		if yb[i] ~= want[i] then hook("done") return false, "signature does not match" end
	end
	hook("done")
	return true
end

-- Builds the table of the base point now (the first verification does it otherwise).
function Ed.warm(hook) baseTable(hook) end

-- The pieces the tests look at.
Ed._ = { mul = mul, sq = sq, mulLoop = mulLoop, add = fadd, sub = fsub, fe = fe, tobytes = ftobytes,
	frombytes = ffrombytes, invert = finvert, pow22523 = pow22523, reduceL = reduceL, nibblesOfLimbs = nibblesOfLimbs,
	hexbytes = hexbytes }
