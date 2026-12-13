-- Engine/Bytes: the small text and number forms of the new sync engine (M27.1, SPEC-29 §8). Lua 5.1. The engine is off: no
-- other part of Accord calls it until M30.
--
-- Fingerprints are kept as text in memory and on disk, never as raw bytes: 16 bytes are 22 characters of Base64 without the
-- padding, and the first 12 characters are the first 9 bytes. The wire and the hashes use the bytes.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Bytes = {}
ns.Engine.Bytes, ns.modules = Bytes, ns.modules or {}
ns.modules.EngineBytes = Bytes

local floor = math.floor
local byte, char, sub, find = string.byte, string.char, string.sub, string.find
local concat = table.concat

-- The text of `bytes`: standard Base64 without padding.
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local CHAR, VALUE = {}, {}
for i = 0, 63 do
	CHAR[i] = sub(ALPHABET, i + 1, i + 1)
	VALUE[byte(ALPHABET, i + 1)] = i
end

function Bytes.ToText(bytes)
	local out, n = {}, 0
	for i = 1, #bytes, 3 do
		local a, b, c = byte(bytes, i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		out[n + 1], out[n + 2] = CHAR[floor(v / 262144)], CHAR[floor(v / 4096) % 64]
		n = n + 2
		if b then n = n + 1 out[n] = CHAR[floor(v / 64) % 64] end
		if c then n = n + 1 out[n] = CHAR[v % 64] end
	end
	return concat(out)
end

-- The bytes of a text of Bytes.ToText, or nil when it is not exactly one (a wrong character, a length no bytes give, spare
-- bits that are not zero): one text for each value.
function Bytes.FromText(text)
	if type(text) ~= "string" or #text % 4 == 1 then return nil end
	local out = {}
	for i = 1, #text, 4 do
		local a, b, c, d = byte(text, i, i + 3)
		local va, vb, vc, vd = VALUE[a], VALUE[b], c and VALUE[c], d and VALUE[d]
		if not va or not vb or (c and not vc) or (d and not vd) then return nil end
		local v = va * 262144 + vb * 4096 + (vc or 0) * 64 + (vd or 0)
		if c and d then out[#out + 1] = char(floor(v / 65536), floor(v / 256) % 256, v % 256)
		elseif c then
			if v % 256 ~= 0 then return nil end
			out[#out + 1] = char(floor(v / 65536), floor(v / 256) % 256)
		else
			if v % 65536 ~= 0 then return nil end
			out[#out + 1] = char(floor(v / 65536))
		end
	end
	return concat(out)
end

-- `n` as `size` bytes, the highest first; nil when it is not a whole number that fits. Exact up to 2^53 (6 bytes).
function Bytes.Number(n, size)
	if type(n) ~= "number" or n ~= floor(n) or n < 0 or n >= 256 ^ size then return nil end
	local out = {}
	for i = size, 1, -1 do
		local low = n % 256
		out[i] = char(low)
		n = (n - low) / 256
	end
	return concat(out)
end

-- The number in `size` bytes of `s` from `at`, or nil when they are not all there.
function Bytes.Read(s, at, size)
	if at + size - 1 > #s then return nil end
	local n = 0
	for i = at, at + size - 1 do n = n * 256 + byte(s, i) end
	return n
end

-- Byte order of two strings: Lua 5.1 compares them by the client's language.
function Bytes.Less(a, b)
	if a == b then return false end
	local n = #a < #b and #a or #b
	for i = 1, n do
		local x, y = byte(a, i), byte(b, i)
		if x ~= y then return x < y end
	end
	return #a < #b
end

-- true for a text of `length` characters of the alphabet (a fingerprint, a name, a writer).
function Bytes.IsText(v, length)
	return type(v) == "string" and #v == length and not find(v, "[^%w+/]")
end

if ns.addon then
	ns.addon.Engine = ns.Engine
end
