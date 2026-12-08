-- Hash: SHA-256 (FIPS 180-4) and HMAC-SHA-256 (RFC 2104) in pure Lua 5.1 with the client's `bit` library
-- (SPEC-01 §3). Used for the pseudonyms of the likes (ADR 0007) and the short digests of the sync (SPEC-02 §4).
-- Checked against the standard test vectors (FIPS 180-2 examples, RFC 4231) in Tests/test_hash.lua.
--
-- The client's `bit` is the old BitLib: band, bor, bxor, bnot, lshift, rshift, arshift and mod. It has NO ror, rol,
-- tobit or tohex (those are LuaJIT BitOp), as seen on WoW Forever. So the rotations and shifts are plain arithmetic,
-- exact in Lua's doubles for words below 2^32, and `bit` is used only for band and bxor of two words.
-- Numbers: a BitLib build may return a signed result (negative over 2^31), so every result from `bit` and every sum
-- is taken modulo 2^32 with plain arithmetic, and every word kept between steps is in 0 .. 2^32-1.
local ADDON_NAME, ns = ...
ns = ns or {}
local Hash = {}
ns.Hash, ns.modules = Hash, ns.modules or {}
ns.modules.Hash = Hash

local type, tostring, ipairs = type, tostring, ipairs
local floor = math.floor
local byte, char, rep, format, sub = string.byte, string.char, string.rep, string.format, string.sub
local concat = table.concat

local MOD = 4294967296
local POW = {}
for i = 0, 32 do POW[i] = 2 ^ i end

local K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}
local H0 = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }

-- The bit library is read when hashing (not at load time), so a client without it fails one call, not the addon. Only
-- the BitLib functions are required (Hash itself uses band and bxor); ror, rol and tobit are never needed.
local NEEDED = { "band", "bor", "bxor", "bnot", "lshift", "rshift" }
local function lib()
	local b = _G.bit
	if type(b) ~= "table" then return nil end
	for _, name in ipairs(NEEDED) do
		if type(b[name]) ~= "function" then return nil end
	end
	return b
end

-- 32-bit right rotation and right shift of a word in 0 .. 2^32-1, plain arithmetic (exact: every value is an integer
-- below 2^32, far inside the 53 bits of a double).
local function ror(x, n)
	local p = POW[n]
	local low = x % p
	return (x - low) / p + low * POW[32 - n]
end
local function shr(x, n)
	local p = POW[n]
	return (x - x % p) / p
end

-- The 64-byte blocks of `msg` after the standard padding: 0x80, zeros, the length in bits as 8 bytes big-endian.
local function pad(msg)
	local len = #msg
	local zeros = (55 - len) % 64
	local bits = len * 8
	local high, low = floor(bits / MOD), bits % MOD
	local lenBytes = char(floor(high / 16777216) % 256, floor(high / 65536) % 256, floor(high / 256) % 256, high % 256,
		floor(low / 16777216) % 256, floor(low / 65536) % 256, floor(low / 256) % 256, low % 256)
	return msg .. "\128" .. rep("\0", zeros) .. lenBytes
end

local function compress(b, H, block, w)
	local band0, bxor0 = b.band, b.bxor
	-- two words in, one word in 0 .. 2^32-1 out, whatever the sign convention of this BitLib build
	local function A(x, y) return band0(x, y) % MOD end
	local function X(x, y) return bxor0(x, y) % MOD end
	for i = 1, 16 do
		local p = (i - 1) * 4 + 1
		local b1, b2, b3, b4 = byte(block, p, p + 3)
		w[i] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
	end
	for i = 17, 64 do
		local v15, v2 = w[i - 15], w[i - 2]
		local s0 = X(X(ror(v15, 7), ror(v15, 18)), shr(v15, 3))
		local s1 = X(X(ror(v2, 17), ror(v2, 19)), shr(v2, 10))
		w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % MOD
	end
	local a, bb, c, d, e, f, g, h = H[1], H[2], H[3], H[4], H[5], H[6], H[7], H[8]
	for i = 1, 64 do
		local S1 = X(X(ror(e, 6), ror(e, 11)), ror(e, 25))
		local ch = X(A(e, f), A(MOD - 1 - e, g))   -- MOD - 1 - e is bnot(e) as a word
		local t1 = (h + S1 + ch + K[i] + w[i]) % MOD
		local S0 = X(X(ror(a, 2), ror(a, 13)), ror(a, 22))
		local maj = X(X(A(a, bb), A(a, c)), A(bb, c))
		local t2 = (S0 + maj) % MOD
		h, g, f, e, d, c, bb, a = g, f, e, (d + t1) % MOD, c, bb, a, (t1 + t2) % MOD
	end
	H[1], H[2], H[3], H[4] = (H[1] + a) % MOD, (H[2] + bb) % MOD, (H[3] + c) % MOD, (H[4] + d) % MOD
	H[5], H[6], H[7], H[8] = (H[5] + e) % MOD, (H[6] + f) % MOD, (H[7] + g) % MOD, (H[8] + h) % MOD
end

-- The 32-byte SHA-256 digest of the string `msg`, or nil and a reason when the client has no `bit` library.
-- `yield` (optional, a job of the executor, Core/Executor.lua): called after every 64-byte block, so a long message is
-- hashed in slices under the cap per frame (SPEC-28 SYN-52; about 0.3 ms a block in the real client, M25.S).
function Hash.SHA256(msg, yield)
	if type(msg) ~= "string" then msg = tostring(msg) end
	local b = lib()
	if not b then return nil, "no bit library" end
	local H = { H0[1], H0[2], H0[3], H0[4], H0[5], H0[6], H0[7], H0[8] }
	local w = {}
	local data = pad(msg)
	for p = 1, #data, 64 do
		compress(b, H, sub(data, p, p + 63), w)
		if yield then yield() end
	end
	local out = {}
	for i = 1, 8 do
		local v = H[i]
		out[i] = char(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256)
	end
	return concat(out)
end

-- Lower-case hexadecimal of a byte string.
function Hash.ToHex(bytes)
	return (bytes:gsub(".", function(c) return format("%02x", byte(c)) end))
end

function Hash.SHA256Hex(msg)
	local digest, err = Hash.SHA256(msg)
	if not digest then return nil, err end
	return Hash.ToHex(digest)
end

local function xorPad(key, value)
	local out = {}
	for i = 1, 64 do out[i] = char(_G.bit.bxor(byte(key, i), value) % 256) end
	return concat(out)
end

-- HMAC-SHA-256 of `msg` under `key` (both strings): the 32-byte tag, or nil and a reason.
function Hash.HMAC(key, msg)
	if type(key) ~= "string" then key = tostring(key) end
	if type(msg) ~= "string" then msg = tostring(msg) end
	if not lib() then return nil, "no bit library" end
	if #key > 64 then key = Hash.SHA256(key) end
	key = key .. rep("\0", 64 - #key)
	local inner = Hash.SHA256(xorPad(key, 0x36) .. msg)
	return Hash.SHA256(xorPad(key, 0x5c) .. inner)
end

function Hash.HMACHex(key, msg)
	local tag, err = Hash.HMAC(key, msg)
	if not tag then return nil, err end
	return Hash.ToHex(tag)
end

-- A short digest for the sync (SPEC-02 §4): the first `n` hex characters (default 8) of SHA-256(msg).
function Hash.Short(msg, n)
	local hex = Hash.SHA256Hex(msg)
	if not hex then return nil end
	return sub(hex, 1, n or 8)
end

-- A fast 32-bit hash for the sync digests, NOT cryptographic: h = (h * 33 + byte) mod 4294967291 (the largest prime
-- below 2^32), plain arithmetic only, exact in Lua's doubles. Digests only steer which records to exchange, and a
-- collision can at worst delay the sync of a member's own data, so speed matters more than strength here.
local FAST_MOD = 4294967291
function Hash.Fast(s)
	if type(s) ~= "string" then s = tostring(s) end
	local h = 5381
	local n = #s
	local i = 1
	while i <= n do
		local a, b, c, d, e, f, g, k = byte(s, i, i + 7)
		h = (h * 33 + a) % FAST_MOD
		if b then h = (h * 33 + b) % FAST_MOD end
		if c then h = (h * 33 + c) % FAST_MOD end
		if d then h = (h * 33 + d) % FAST_MOD end
		if e then h = (h * 33 + e) % FAST_MOD end
		if f then h = (h * 33 + f) % FAST_MOD end
		if g then h = (h * 33 + g) % FAST_MOD end
		if k then h = (h * 33 + k) % FAST_MOD end
		i = i + 8
	end
	return h
end

---------------------------------------------------------------------------------------------------------------------
-- Random bytes for secrets (the guild salt of the likes, SPEC-07 LIKE-07)
---------------------------------------------------------------------------------------------------------------------
-- The client's Lua has no secure random source (no such API in the Forever dump), and math.random is seeded from the
-- clock, so a secret drawn from it alone could be guessed by somebody who knows roughly when it was made. Here every
-- draw hashes an entropy pool together with many fresh readings: the sub-millisecond profiler clock taken in a loop
-- whose timing jitters, the frame and server clocks, Lua memory in use, the addresses of new tables, and whatever the
-- addon stirred in during the session (Hash.Stir: the arrival times of addon messages). The pool is replaced after
-- every draw, so an output never reveals the next one. This is the best a client-only addon can do, not a CSPRNG.
local pool = "AzerothAccord entropy pool"
local stirred, stirCount = {}, 0

local function clockSample()
	local fine = type(debugprofilestop) == "function" and debugprofilestop() or 0
	local frame = type(GetTime) == "function" and GetTime() or 0
	return format("%.6f|%.6f|%s", fine, frame, tostring(collectgarbage and collectgarbage("count") or 0))
end

-- Mixes `value` (any value, turned into text) into the pool. Cheap: no hashing here, the last STIR_KEEP readings wait
-- in a ring and the next draw hashes them all.
local STIR_KEEP = 256
function Hash.Stir(value)
	stirCount = stirCount + 1
	stirred[(stirCount - 1) % STIR_KEEP + 1] = tostring(value) .. "|" .. clockSample()
end

-- `n` random bytes (a string), or nil and a reason when the client has no `bit` library.
function Hash.RandomBytes(n)
	if not lib() then return nil, "no bit library" end
	n = tonumber(n) or 32
	local samples = { concat(stirred, "\n"), tostring(stirCount) }
	samples[#samples + 1] = format("%s|%s|%s", tostring(type(GetServerTime) == "function" and GetServerTime() or 0),
		tostring(time and time() or 0), tostring(type(GetFramerate) == "function" and GetFramerate() or 0))
	for i = 1, 48 do
		-- a new table per reading: its address and the time it took to make it both vary
		samples[#samples + 1] = clockSample() .. tostring({}) .. tostring(math.random())
		if i % 8 == 0 then samples[#samples + 1] = Hash.ToHex(Hash.SHA256(samples[#samples])) end
	end
	local seed = concat(samples, "\n")
	local out, counter = {}, 0
	local have = 0
	while have < n do
		counter = counter + 1
		local block = Hash.SHA256(pool .. "\1" .. seed .. "\1" .. counter)
		out[#out + 1] = block
		have = have + #block
	end
	pool = Hash.SHA256("\2" .. pool .. seed)   -- forward: the next draw cannot be derived from this output
	return sub(concat(out), 1, n)
end

---------------------------------------------------------------------------------------------------------------------
-- Self-test for /accord debug: whether the hash works on this client
---------------------------------------------------------------------------------------------------------------------
Hash.ABC = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"   -- SHA-256("abc"), FIPS 180-2

-- true when SHA-256("abc") gives the known digest; else false and what went wrong.
function Hash.SelfTest()
	local ok, hex, err = pcall(Hash.SHA256Hex, "abc")
	if not ok then return false, "error: " .. tostring(hex) end
	if not hex then return false, tostring(err) end
	if hex ~= Hash.ABC then return false, "wrong digest " .. sub(hex, 1, 16) end
	return true
end

function Hash.DebugLines()
	local works, why = Hash.SelfTest()
	local lines = { works and "hash: works (SHA-256 of \"abc\" matches the known digest)"
		or ("hash: FAILS (%s): likes, kudos, polls and the Secret Santa cannot work"):format(why) }
	local b = _G.bit
	if type(b) ~= "table" then
		lines[#lines + 1] = "bit library: missing"
	else
		local have, missing = {}, {}
		for _, name in ipairs({ "band", "bor", "bxor", "bnot", "lshift", "rshift", "arshift", "mod", "ror", "rol", "tobit" }) do
			local list = type(b[name]) == "function" and have or missing
			list[#list + 1] = name
		end
		lines[#lines + 1] = "bit library: " .. concat(have, " ") .. (#missing > 0 and ("; missing " .. concat(missing, " ")) or "")
		if type(b.bnot) == "function" then
			local okNot, v = pcall(b.bnot, 0)
			if okNot then lines[#lines + 1] = "bit results: " .. ((tonumber(v) or 0) < 0 and "signed" or "unsigned") end
		end
	end
	return lines
end

if ns.addon then
	ns.addon.Hash = Hash
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Hash", function() return Hash.DebugLines() end) end
end
