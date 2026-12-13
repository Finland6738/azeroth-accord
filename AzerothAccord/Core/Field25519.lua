-- Field25519: the numbers of the signatures (Core/Ed25519.lua, M26.5): GF(2^255 - 19) in pure Lua 5.1. From the development
-- tool tools/bench/AccordBench.
--
-- Numbers: a field element of GF(2^255 - 19) is 15 limbs of 17 bits. A product of two limbs is below 2^38 and a sum of 15 of
-- them, with the wrap factor 19, below 2^46: exact in a double. Sums are not carried between two multiplications.
local ADDON_NAME, ns = ...
ns = ns or {}
local F = {}
ns.Field25519, ns.modules = F, ns.modules or {}
ns.modules.Field25519 = F

local byte, char, format, concat = string.byte, string.char, string.format, table.concat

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
F.generated = sq ~= nil and mul ~= mulLoop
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
local function hexbytes(h)
	return (h:gsub("%x%x", function(x) return char(tonumber(x, 16)) end))
end
-- d = -121665/121666 and sqrt(-1) of GF(2^255 - 19), 2d (little-endian bytes)
local D, D2, SQRTM1, ZERO, ONE = fe(), fe(), fe(), fe(), fe()
ONE[1] = 1
ffrombytes(D, hexbytes("a3785913ca4deb75abd841414d0a700098e879777940c78c73fe6f2bee6c0352"))
ffrombytes(SQRTM1, hexbytes("b0a00e4a271beec478e42fad0618432fa7d7fb3d99004d2b0bdfc14f8024832b"))
fadd(D2, D, D)

F.mul, F.sq, F.mulLoop, F.add, F.sub = mul, sq, mulLoop, fadd, fsub
F.new, F.copy, F.set, F.toBytes, F.fromBytes, F.isZero, F.hexbytes = fe, fcopy, fset, ftobytes, ffrombytes, bytesEqualZero, hexbytes
F.D, F.D2, F.SQRTM1, F.ZERO, F.ONE = D, D2, SQRTM1, ZERO, ONE
