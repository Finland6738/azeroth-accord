-- AccordBench: SHA-256 and SHA-512 in pure Lua 5.1 (FIPS 180-4), written for the Ed25519 benchmark of SPEC-28 §10.
-- Original code. The round constants are the ones of the standard (the first bits of the fractional parts of the
-- square and cube roots of the first primes); the algorithm is the published one.
--
-- Bit operations: the game client's `bit` library (the old BitLib: band, bor, bxor, bnot, lshift, rshift; no ror/rol)
-- is used for xor and and. A build may return values over 2^31 as negative numbers, so every result is brought back
-- to 0 .. 2^32-1 with `% 2^32`. Rotations and shifts are plain arithmetic, exact in doubles for words below 2^32.
-- Without a `bit` library (a plain Lua 5.1 shell) a table-driven xor/and over bytes takes its place.
-- Not part of the AzerothAccord addon: this folder is a developer tool and is never packaged.
local _, ns = ...
ns = ns or {}
local Sha = {}
ns.Sha = Sha

local floor = math.floor
local byte, char, rep, format, sub = string.byte, string.char, string.rep, string.format, string.sub
local concat = table.concat

local MOD = 4294967296
local P = {}
for i = 0, 32 do P[i] = 2 ^ i end

-- The two operations of the round functions: xor and and of two words in 0 .. 2^32-1.
local bxor, band
do
	local lib = _G.bit
	if type(lib) == "table" and type(lib.bxor) == "function" and type(lib.band) == "function" then
		local x, a = lib.bxor, lib.band
		bxor = function(p, q) return x(p, q) % MOD end
		band = function(p, q) return a(p, q) % MOD end
		Sha.bitSource = "bit"
	else
		local XT, AT = {}, {}
		for i = 0, 255 do
			for j = 0, 255 do
				local xr, ad, m, p, q = 0, 0, 1, i, j
				for _ = 1, 8 do
					local u, v = p % 2, q % 2
					if u ~= v then xr = xr + m end
					if u == 1 and v == 1 then ad = ad + m end
					p, q, m = (p - u) / 2, (q - v) / 2, m * 2
				end
				XT[i * 256 + j], AT[i * 256 + j] = xr, ad
			end
		end
		local function combine(T, p, q)
			local r, m = 0, 1
			for _ = 1, 4 do
				local u, v = p % 256, q % 256
				r = r + T[u * 256 + v] * m
				p, q, m = (p - u) / 256, (q - v) / 256, m * 256
			end
			return r
		end
		bxor = function(p, q) return combine(XT, p, q) end
		band = function(p, q) return combine(AT, p, q) end
		Sha.bitSource = "tables"
	end
end

-- ---- SHA-256 -----------------------------------------------------------------------------------------------------
local K256 = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}
local H256 = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }

local function ror32(x, n)
	local p = P[n]
	local low = x % p
	return (x - low) / p + low * P[32 - n]
end
local function shr32(x, n)
	local p = P[n]
	return (x - x % p) / p
end

-- Standard padding: 0x80, zeros up to `lenAt` bytes into the last block, the bit length as 8 big-endian bytes (SHA-512
-- has a 16-byte length field: its upper 8 bytes are zero here, messages are far below 2^61 bytes).
local function pad(msg, block, lenField)
	local len = #msg
	local zeros = (block - lenField - 1 - len) % block
	local bits = len * 8
	local high, low = floor(bits / MOD), bits % MOD
	local tail = char(floor(high / 16777216) % 256, floor(high / 65536) % 256, floor(high / 256) % 256, high % 256,
		floor(low / 16777216) % 256, floor(low / 65536) % 256, floor(low / 256) % 256, low % 256)
	return msg .. "\128" .. rep("\0", zeros + lenField - 8) .. tail
end

local function word32(v)
	return char(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256)
end

local function compress256(H, block, w)
	for i = 1, 16 do
		local p = (i - 1) * 4 + 1
		local b1, b2, b3, b4 = byte(block, p, p + 3)
		w[i] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
	end
	for i = 17, 64 do
		local v15, v2 = w[i - 15], w[i - 2]
		local s0 = bxor(bxor(ror32(v15, 7), ror32(v15, 18)), shr32(v15, 3))
		local s1 = bxor(bxor(ror32(v2, 17), ror32(v2, 19)), shr32(v2, 10))
		w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % MOD
	end
	local a, b, c, d, e, f, g, h = H[1], H[2], H[3], H[4], H[5], H[6], H[7], H[8]
	for i = 1, 64 do
		local S1 = bxor(bxor(ror32(e, 6), ror32(e, 11)), ror32(e, 25))
		local ch = bxor(g, band(e, bxor(f, g)))                      -- e ? f : g
		local t1 = (h + S1 + ch + K256[i] + w[i]) % MOD
		local S0 = bxor(bxor(ror32(a, 2), ror32(a, 13)), ror32(a, 22))
		local maj = bxor(band(a, b), band(c, bxor(a, b)))            -- the majority of a, b, c
		local t2 = (S0 + maj) % MOD
		h, g, f, e, d, c, b, a = g, f, e, (d + t1) % MOD, c, b, a, (t1 + t2) % MOD
	end
	H[1], H[2], H[3], H[4] = (H[1] + a) % MOD, (H[2] + b) % MOD, (H[3] + c) % MOD, (H[4] + d) % MOD
	H[5], H[6], H[7], H[8] = (H[5] + e) % MOD, (H[6] + f) % MOD, (H[7] + g) % MOD, (H[8] + h) % MOD
end

-- The 32-byte SHA-256 digest of a string.
function Sha.sha256(msg)
	local H = { H256[1], H256[2], H256[3], H256[4], H256[5], H256[6], H256[7], H256[8] }
	local w = {}
	local data = pad(msg, 64, 8)
	for p = 1, #data, 64 do compress256(H, sub(data, p, p + 63), w) end
	local out = {}
	for i = 1, 8 do out[i] = word32(H[i]) end
	return concat(out)
end

-- ---- SHA-512 -----------------------------------------------------------------------------------------------------
-- A 64-bit word is a pair of 32-bit halves (high, low): a double holds only 53 bits.
local K512H = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
	0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
	0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
	0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
	0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
	0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
	0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
	0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
	0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2, 0xca273ece, 0xd186b8c7,
	0xeada7dd6, 0xf57d4f7f, 0x06f067aa, 0x0a637dc5, 0x113f9804, 0x1b710b35,
	0x28db77f5, 0x32caab7b, 0x3c9ebe0a, 0x431d67c4, 0x4cc5d4be, 0x597f299c,
	0x5fcb6fab, 0x6c44198c,
}
local K512L = {
	0xd728ae22, 0x23ef65cd, 0xec4d3b2f, 0x8189dbbc, 0xf348b538, 0xb605d019,
	0xaf194f9b, 0xda6d8118, 0xa3030242, 0x45706fbe, 0x4ee4b28c, 0xd5ffb4e2,
	0xf27b896f, 0x3b1696b1, 0x25c71235, 0xcf692694, 0x9ef14ad2, 0x384f25e3,
	0x8b8cd5b5, 0x77ac9c65, 0x592b0275, 0x6ea6e483, 0xbd41fbd4, 0x831153b5,
	0xee66dfab, 0x2db43210, 0x98fb213f, 0xbeef0ee4, 0x3da88fc2, 0x930aa725,
	0xe003826f, 0x0a0e6e70, 0x46d22ffc, 0x5c26c926, 0x5ac42aed, 0x9d95b3df,
	0x8baf63de, 0x3c77b2a8, 0x47edaee6, 0x1482353b, 0x4cf10364, 0xbc423001,
	0xd0f89791, 0x0654be30, 0xd6ef5218, 0x5565a910, 0x5771202a, 0x32bbd1b8,
	0xb8d2d0c8, 0x5141ab53, 0xdf8eeb99, 0xe19b48a8, 0xc5c95a63, 0xe3418acb,
	0x7763e373, 0xd6b2b8a3, 0x5defb2fc, 0x43172f60, 0xa1f0ab72, 0x1a6439ec,
	0x23631e28, 0xde82bde9, 0xb2c67915, 0xe372532b, 0xea26619c, 0x21c0c207,
	0xcde0eb1e, 0xee6ed178, 0x72176fba, 0xa2c898a6, 0xbef90dae, 0x131c471b,
	0x23047d84, 0x40c72493, 0x15c9bebc, 0x9c100d4c, 0xcb3e42b6, 0xfc657e2a,
	0x3ad6faec, 0x4a475817,
}
local H512H = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
local H512L = { 0xf3bcc908, 0x84caa73b, 0xfe94f82b, 0x5f1d36f1, 0xade682d1, 0x2b3e6c1f, 0xfb41bd6b, 0x137e2179 }

-- Right rotation of the 64-bit word (h, l) by n bits, 0 < n < 64, n ~= 32.
local function rotr(h, l, n)
	if n > 32 then h, l, n = l, h, n - 32 end
	local p, q = P[n], P[32 - n]
	local hl, ll = h % p, l % p
	return (h - hl) / p + ll * q, (l - ll) / p + hl * q
end
-- Right shift by n bits, 0 < n < 32.
local function shr(h, l, n)
	local p, q = P[n], P[32 - n]
	local hl = h % p
	return (h - hl) / p, (l - l % p) / p + hl * q
end

local function compress512(Hh, Hl, block, wh, wl)
	for i = 1, 16 do
		local p = (i - 1) * 8 + 1
		local b1, b2, b3, b4, b5, b6, b7, b8 = byte(block, p, p + 7)
		wh[i] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
		wl[i] = ((b5 * 256 + b6) * 256 + b7) * 256 + b8
	end
	for i = 17, 80 do
		local xh, xl = wh[i - 15], wl[i - 15]
		local ah, al = rotr(xh, xl, 1)
		local bh, bl = rotr(xh, xl, 8)
		local ch, cl = shr(xh, xl, 7)
		local s0h, s0l = bxor(bxor(ah, bh), ch), bxor(bxor(al, bl), cl)
		xh, xl = wh[i - 2], wl[i - 2]
		ah, al = rotr(xh, xl, 19)
		bh, bl = rotr(xh, xl, 61)
		ch, cl = shr(xh, xl, 6)
		local s1h, s1l = bxor(bxor(ah, bh), ch), bxor(bxor(al, bl), cl)
		local lo = wl[i - 16] + s0l + wl[i - 7] + s1l
		local carry = floor(lo / MOD)
		wl[i] = lo - carry * MOD
		wh[i] = (wh[i - 16] + s0h + wh[i - 7] + s1h + carry) % MOD
	end
	local ah, bh, ch, dh, eh, fh, gh, hh = Hh[1], Hh[2], Hh[3], Hh[4], Hh[5], Hh[6], Hh[7], Hh[8]
	local al, bl, cl, dl, el, fl, gl, hl = Hl[1], Hl[2], Hl[3], Hl[4], Hl[5], Hl[6], Hl[7], Hl[8]
	for i = 1, 80 do
		-- Sigma1(e) = ror14 ^ ror18 ^ ror41, Ch(e, f, g)
		local xh, xl = rotr(eh, el, 14)
		local yh, yl = rotr(eh, el, 18)
		local zh, zl = rotr(eh, el, 41)
		local s1h, s1l = bxor(bxor(xh, yh), zh), bxor(bxor(xl, yl), zl)
		local chh, chl = bxor(gh, band(eh, bxor(fh, gh))), bxor(gl, band(el, bxor(fl, gl)))
		local lo = hl + s1l + chl + K512L[i] + wl[i]
		local carry = floor(lo / MOD)
		local t1l = lo - carry * MOD
		local t1h = (hh + s1h + chh + K512H[i] + wh[i] + carry) % MOD
		-- Sigma0(a) = ror28 ^ ror34 ^ ror39, Maj(a, b, c)
		xh, xl = rotr(ah, al, 28)
		yh, yl = rotr(ah, al, 34)
		zh, zl = rotr(ah, al, 39)
		local s0h, s0l = bxor(bxor(xh, yh), zh), bxor(bxor(xl, yl), zl)
		local mjh = bxor(band(ah, bh), band(ch, bxor(ah, bh)))
		local mjl = bxor(band(al, bl), band(cl, bxor(al, bl)))
		local t2l = s0l + mjl
		local t2h = s0h + mjh
		-- h = g, g = f, f = e, e = d + t1, d = c, c = b, b = a, a = t1 + t2
		hh, hl, gh, gl, fh, fl = gh, gl, fh, fl, eh, el
		lo = dl + t1l
		carry = floor(lo / MOD)
		eh, el = (dh + t1h + carry) % MOD, lo - carry * MOD
		dh, dl, ch, cl, bh, bl = ch, cl, bh, bl, ah, al
		lo = t1l + t2l
		carry = floor(lo / MOD)
		ah, al = (t1h + t2h + carry) % MOD, lo - carry * MOD
	end
	local function addTo(k, vh, vl)
		local lo = Hl[k] + vl
		local carry = floor(lo / MOD)
		Hl[k] = lo - carry * MOD
		Hh[k] = (Hh[k] + vh + carry) % MOD
	end
	addTo(1, ah, al) addTo(2, bh, bl) addTo(3, ch, cl) addTo(4, dh, dl)
	addTo(5, eh, el) addTo(6, fh, fl) addTo(7, gh, gl) addTo(8, hh, hl)
end

-- The 64-byte SHA-512 digest of a string.
function Sha.sha512(msg)
	local Hh = { H512H[1], H512H[2], H512H[3], H512H[4], H512H[5], H512H[6], H512H[7], H512H[8] }
	local Hl = { H512L[1], H512L[2], H512L[3], H512L[4], H512L[5], H512L[6], H512L[7], H512L[8] }
	local wh, wl = {}, {}
	local data = pad(msg, 128, 16)
	for p = 1, #data, 128 do compress512(Hh, Hl, sub(data, p, p + 127), wh, wl) end
	local out = {}
	for i = 1, 8 do out[#out + 1] = word32(Hh[i]) out[#out + 1] = word32(Hl[i]) end
	return concat(out)
end

function Sha.hex(bytes)
	return (bytes:gsub(".", function(c) return format("%02x", byte(c)) end))
end
