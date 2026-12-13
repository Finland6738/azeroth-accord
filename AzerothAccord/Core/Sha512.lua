-- Sha512: SHA-512 (FIPS 180-4) in pure Lua 5.1, for the signatures of the new sync engine (Core/Ed25519.lua, M26.5,
-- SPEC-29 §10.5). From the development tool tools/bench/AccordBench, which was measured in the real client (SPEC-28 §10:
-- about 0.7 ms for a block of 128 bytes). Checked against Python's hashlib in Tests/test_ed25519.lua.
--
-- The client's `bit` is the old BitLib, whose results may be signed: only band and bxor are used, and every result is
-- brought back to 0 .. 2^32-1 (as Core/Hash.lua). A word of 64 bits is a pair of halves: a double holds only 53 bits.
local ADDON_NAME, ns = ...
ns = ns or {}
local Sha512 = {}
ns.Sha512, ns.modules = Sha512, ns.modules or {}
ns.modules.Sha512 = Sha512

local floor = math.floor
local byte, char, rep, sub = string.byte, string.char, string.rep, string.sub

local MOD = 4294967296
local P = {}
for i = 0, 32 do P[i] = 2 ^ i end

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

local function schedule(X, block, wh, wl)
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
		local s0h, s0l = X(X(ah, bh), ch), X(X(al, bl), cl)
		xh, xl = wh[i - 2], wl[i - 2]
		ah, al = rotr(xh, xl, 19)
		bh, bl = rotr(xh, xl, 61)
		ch, cl = shr(xh, xl, 6)
		local s1h, s1l = X(X(ah, bh), ch), X(X(al, bl), cl)
		local lo = wl[i - 16] + s0l + wl[i - 7] + s1l
		local carry = floor(lo / MOD)
		wl[i] = lo - carry * MOD
		wh[i] = (wh[i - 16] + s0h + wh[i - 7] + s1h + carry) % MOD
	end
end

local function rounds(X, A, Hh, Hl, wh, wl)
	local ah, bh, ch, dh, eh, fh, gh, hh = Hh[1], Hh[2], Hh[3], Hh[4], Hh[5], Hh[6], Hh[7], Hh[8]
	local al, bl, cl, dl, el, fl, gl, hl = Hl[1], Hl[2], Hl[3], Hl[4], Hl[5], Hl[6], Hl[7], Hl[8]
	for i = 1, 80 do
		-- Sigma1(e) = ror14 ^ ror18 ^ ror41, Ch(e, f, g)
		local xh, xl = rotr(eh, el, 14)
		local yh, yl = rotr(eh, el, 18)
		local zh, zl = rotr(eh, el, 41)
		local s1h, s1l = X(X(xh, yh), zh), X(X(xl, yl), zl)
		local chh, chl = X(gh, A(eh, X(fh, gh))), X(gl, A(el, X(fl, gl)))
		local lo = hl + s1l + chl + K512L[i] + wl[i]
		local carry = floor(lo / MOD)
		local t1l = lo - carry * MOD
		local t1h = (hh + s1h + chh + K512H[i] + wh[i] + carry) % MOD
		-- Sigma0(a) = ror28 ^ ror34 ^ ror39, Maj(a, b, c)
		xh, xl = rotr(ah, al, 28)
		yh, yl = rotr(ah, al, 34)
		zh, zl = rotr(ah, al, 39)
		local s0h, s0l = X(X(xh, yh), zh), X(X(xl, yl), zl)
		local mjh = X(A(ah, bh), A(ch, X(ah, bh)))
		local mjl = X(A(al, bl), A(cl, X(al, bl)))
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

-- The message with the standard padding: 0x80, zeros, the length in bits as 16 bytes big-endian (the first 8 are zero:
-- messages here are far below 2^61 bytes).
local function pad(msg)
	local len = #msg
	local bits = len * 8
	local high, low = floor(bits / MOD), bits % MOD
	return msg .. "\128" .. rep("\0", (111 - len) % 128 + 8) .. char(floor(high / 16777216) % 256, floor(high / 65536) % 256,
		floor(high / 256) % 256, high % 256, floor(low / 16777216) % 256, floor(low / 65536) % 256, floor(low / 256) % 256, low % 256)
end

local function word32(v)
	return char(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256)
end

-- The 64-byte digest of `msg`, or nil and a reason when the client has no `bit` library. `yield` (optional, a job of the
-- executor) is called twice for each block of 128 bytes.
function Sha512.Digest(msg, yield)
	local lib = _G.bit
	if type(lib) ~= "table" or type(lib.bxor) ~= "function" or type(lib.band) ~= "function" then return nil, "no bit library" end
	local bxor, band = lib.bxor, lib.band
	local function X(p, q) return bxor(p, q) % MOD end
	local function A(p, q) return band(p, q) % MOD end
	local Hh = { H512H[1], H512H[2], H512H[3], H512H[4], H512H[5], H512H[6], H512H[7], H512H[8] }
	local Hl = { H512L[1], H512L[2], H512L[3], H512L[4], H512L[5], H512L[6], H512L[7], H512L[8] }
	local wh, wl = {}, {}
	local data = pad(msg)
	for p = 1, #data, 128 do
		schedule(X, sub(data, p, p + 127), wh, wl)
		if yield then yield() end
		rounds(X, A, Hh, Hl, wh, wl)
		if yield then yield() end
	end
	local out = {}
	for i = 1, 8 do out[#out + 1] = word32(Hh[i]) out[#out + 1] = word32(Hl[i]) end
	return table.concat(out)
end

if ns.addon then ns.addon.Sha512 = Sha512 end
