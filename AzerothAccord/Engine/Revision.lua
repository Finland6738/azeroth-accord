-- Engine/Revision: one version of a record (M27.1, SPEC-29 §8.1). Lua 5.1. The engine is off.
--
-- A revision never changes. It is a plain table with short names, as it is saved:
--   s  the set (Engine/Sets.lua)           i  the id of the record
--   a  the GUID of the character that acts w  the writer: the first 9 bytes of SHA-256 of its key, as text (12 characters)
--   t  the stamp: server time in 1/64 s since EPOCH, always higher than the writer's one before
--   n  the session: 24 random bits
--   r  the names of the revisions it replaces: the first 12 characters of their leaves, in byte order; nil = none
--   e  the last day it is valid, as a count of days since 1970; nil = no end
--   k  1 = a deletion mark, which has no content; nil = a value
--   b  the content: the canonical text of the module's fields. Revision.Body opens it, when somebody looks at it: five
--      thousand contents as tables take half as much memory again as today's records (measured in Tests/test_engine_vault.lua)
-- Its LEAF is SHA-256 of one canonical form of all of that, cut to 16 bytes, as text (22 characters). The leaf is not in the
-- table: whoever receives a revision works it out, so nobody can claim another's.
--
-- The canonical form is the same for the same values on every client: strings with their length, whole numbers without
-- exponent, the others as a whole mantissa and a power of two (never through the C library's decimal text, which differs
-- between systems), tables with their keys sorted by type, then by value, strings by bytes.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Revision = {}
ns.Engine.Revision, ns.modules = Revision, ns.modules or {}
ns.modules.EngineRevision = Revision

local type, pairs, ipairs, tonumber, tostring, setmetatable = type, pairs, ipairs, tonumber, tostring, setmetatable
local floor, frexp, huge = math.floor, math.frexp, math.huge
local format, sub, find = string.format, string.sub, string.find
local concat, sort = table.concat, table.sort
local Bytes, Sets = ns.Engine.Bytes, ns.Engine.Sets

Revision.EPOCH = 1735689600      -- 2025-01-01 00:00:00 UTC
Revision.TICKS = 64              -- stamps in a second
Revision.MAX_STAMP = 2 ^ 40 - 1  -- 5 bytes
Revision.MAX_SESSION = 2 ^ 24 - 1
Revision.MAX_DAY = 2 ^ 16 - 1
Revision.MAX_NAMES = 200         -- SPEC-29 §6.4: over it the change is refused, never cut
Revision.MAX_ID = 96
Revision.MAX_DEPTH = 12
Revision.MAX_NODES = 8000
Revision.TAG = "AzAccord/rev/3"
Revision.LEAF, Revision.NAME, Revision.WRITER = 22, 12, 12   -- characters
Revision.GUID = "^Player%-%d+%-%x+$"

local RANK = { number = 1, string = 2, boolean = 3 }
local less = Bytes.Less
local function keyLess(a, b)
	local ta, tb = type(a), type(b)
	if ta ~= tb then return RANK[ta] < RANK[tb] end
	if ta == "string" then return less(a, b) end
	if ta == "number" then return a < b end
	return a == false and b == true
end

local function number(v)
	if v ~= v or v == huge or v == -huge then return nil end
	if v == floor(v) and v > -9007199254740992 and v < 9007199254740992 then
		return v == 0 and "i0;" or format("i%.0f;", v)   -- -0 and 0 are one value
	end
	local m, e = frexp(v)
	return format("d%.0f:%.0f;", m * 9007199254740992, e)
end

-- Appends the canonical form of `v` to `out`. Returns nil and a reason for what a record cannot hold. `count` adds up the
-- nodes and the size, as Config.EstimateSize counts it.
local function put(out, v, depth, count)
	local t = type(v)
	count.nodes = count.nodes + 1
	if count.nodes > Revision.MAX_NODES then return nil, "nodes" end
	if t == "string" then
		out[#out + 1] = "s" .. #v .. ":" .. v
		count.size = count.size + #v + 2
	elseif t == "number" then
		local text = number(v)
		if not text then return nil, "number" end
		out[#out + 1] = text
		count.size = count.size + 8
	elseif t == "boolean" then
		out[#out + 1] = v and "T" or "F"
		count.size = count.size + 5
	elseif t == "table" then
		if depth >= Revision.MAX_DEPTH then return nil, "depth" end
		local keys = {}
		for k in pairs(v) do
			if not RANK[type(k)] then return nil, "key" end
			keys[#keys + 1] = k
		end
		if #keys > Revision.MAX_NODES then return nil, "nodes" end
		sort(keys, keyLess)
		out[#out + 1] = "{"
		count.size = count.size + 2 + 4 * #keys
		for _, k in ipairs(keys) do
			local ok, why = put(out, k, depth + 1, count)
			if ok then ok, why = put(out, v[k], depth + 1, count) end
			if not ok then return nil, why end
		end
		out[#out + 1] = "}"
	else
		return nil, "type"
	end
	return true
end

-- Reads a canonical text back, and refuses any other spelling of the same value: doubles, keys out of order, a number
-- written in another way. So a value has one text, and a text one value. `count.known`: the text was looked at before, and the spelling is not
-- looked at again (it is half of the work).
local function take(text, at, depth, count)
	count.nodes = count.nodes + 1
	if count.nodes > Revision.MAX_NODES then return nil, "nodes" end
	local kind = sub(text, at, at)
	if kind == "s" then
		local from, to, digits = find(text, "^(%d+):", at + 1)
		local size = digits and #digits <= 7 and tonumber(digits)
		if not from or not count.known and digits ~= tostring(size) or to + size > #text then return nil, "text" end
		count.size = count.size + size + 2
		return sub(text, to + 1, to + size), to + size + 1
	elseif kind == "i" or kind == "d" then
		local stop = find(text, ";", at, true)
		if not stop or stop - at > 40 then return nil, "text" end
		local word, v = sub(text, at, stop), nil
		if kind == "i" then v = tonumber(sub(word, 2, -2))
		else
			local m, e = word:match("^d(%-?%d+):(%-?%d+);$")
			v = m and tonumber(m) / 9007199254740992 * 2 ^ tonumber(e)
			if v and (v == 0 or v == huge) and tonumber(e) < 0 then v = tonumber(m) * 2 ^ (tonumber(e) / 2) / 9007199254740992 * 2 ^ (tonumber(e) / 2) end
		end
		if not v or not count.known and number(v) ~= word then return nil, "text" end
		count.size = count.size + 8
		return v, stop + 1
	elseif kind == "T" or kind == "F" then
		count.size = count.size + 5
		return kind == "T", at + 1
	elseif kind == "{" then
		if depth >= Revision.MAX_DEPTH then return nil, "depth" end
		count.size = count.size + 2
		local out, before = {}, nil
		at = at + 1
		while sub(text, at, at) ~= "}" do
			if sub(text, at, at) == "{" then return nil, "key" end
			local k, v
			k, at = take(text, at, depth + 1, count)
			if k == nil then return nil, at end
			if before ~= nil and not count.known and not keyLess(before, k) then return nil, "text" end
			before = k
			v, at = take(text, at, depth + 1, count)
			if v == nil then return nil, at end
			out[k] = v
			count.size = count.size + 4
		end
		return out, at + 1
	end
	return nil, "text"
end

-- The value of a canonical text and its size, or nil and a reason. `known`: a text that CheckBody said yes to, or an own one.
function Revision.Decode(text, known)
	if type(text) ~= "string" then return nil, "text" end
	local count = { nodes = 0, size = 0, known = known }
	local v, at = take(text, 1, 0, count)
	if v == nil then return nil, at end
	if at ~= #text + 1 then return nil, "text" end
	return v, count.size
end

-- The canonical text of a value and its size, or nil and a reason.
function Revision.Canonical(v)
	local out, count = {}, { nodes = 0, size = 0 }
	local ok, why = put(out, v, 0, count)
	if not ok then return nil, why end
	return concat(out), count.size
end

local function whole(v, top) return type(v) == "number" and v == floor(v) and v >= 0 and v <= top end

-- true when `rev` has the shape of a revision, else false and which part is wrong. It says nothing about who wrote it.
function Revision.Check(rev)
	if type(rev) ~= "table" then return false, "shape" end
	local set = type(rev.s) == "string" and Sets.Get(rev.s)
	if not set or set.ephemeral then return false, "set" end
	if type(rev.i) ~= "string" or rev.i == "" or #rev.i > Revision.MAX_ID then return false, "id" end
	if type(rev.a) ~= "string" or #rev.a > 40 or not find(rev.a, Revision.GUID) then return false, "author" end
	if not Bytes.IsText(rev.w, Revision.WRITER) then return false, "writer" end
	if not whole(rev.t, Revision.MAX_STAMP) or rev.t == 0 then return false, "stamp" end
	if not whole(rev.n, Revision.MAX_SESSION) then return false, "session" end
	if rev.e ~= nil and (not whole(rev.e, Revision.MAX_DAY) or rev.e == 0) then return false, "end" end
	if rev.k ~= nil and rev.k ~= 1 then return false, "kind" end
	if rev.r ~= nil then
		if type(rev.r) ~= "table" then return false, "names" end
		local n = 0
		for k in pairs(rev.r) do
			n = n + 1
			if not whole(k, Revision.MAX_NAMES) or k == 0 then return false, "names" end
		end
		if n == 0 or n ~= #rev.r then return false, "names" end
		for i = 1, n do
			if not Bytes.IsText(rev.r[i], Revision.NAME) or (i > 1 and not less(rev.r[i - 1], rev.r[i])) then return false, "names" end
		end
	end
	if rev.k == 1 then
		if rev.b ~= nil then return false, "content" end
		if rev.r == nil then return false, "names" end   -- a mark that names nothing deletes nothing
	elseif type(rev.b) ~= "string" or sub(rev.b, 1, 1) ~= "{" then return false, "content" end
	for k in pairs(rev) do
		if type(k) ~= "string" or not find("siawtnrekb", k, 1, true) or #k ~= 1 then return false, "field" end
	end
	return true
end

-- The content as a table, or nil (a deletion mark) and a reason. The table is kept while somebody holds it, and is the same
-- for everybody who asks: to read only.
local opened = setmetatable({}, { __mode = "v" })
function Revision.Body(rev)
	local text = rev.b
	if not text then return nil, "none" end
	local body, why = opened[text], nil
	if not body then
		body, why = Revision.Decode(text, true)
		if not body then return nil, why end
		opened[text] = body
	end
	return body
end

-- true when the content is one that its set may hold: a right text, not too large. Asked once, when a revision comes in.
function Revision.CheckBody(rev)
	if rev.k == 1 then return true end
	local body, size = Revision.Decode(rev.b)
	if not body then return false, size end
	if size > Sets.Get(rev.s).max then return false, "size" end
	return true
end

-- The text that is hashed, or nil and a reason.
function Revision.Text(rev)
	local ok, why = Revision.Check(rev)
	if not ok then return nil, why end
	local names = rev.r or {}
	return concat({ Revision.TAG, "\0", #rev.s, ":", rev.s, #rev.i, ":", rev.i, #rev.a, ":", rev.a, rev.w, format("%.0f;%.0f;", rev.t, rev.n),
		#names, ";", concat(names), rev.e or 0, ";", rev.k or 0, ";", rev.b or "-" })
end

-- The leaf of `rev`, or nil and a reason. `yield`: a job of the executor, called between the blocks of the hash.
function Revision.Leaf(rev, yield)
	local text, why = Revision.Text(rev)
	if not text then return nil, why end
	local digest, none = ns.Hash.SHA256(text, yield)
	if not digest then return nil, none end
	return Bytes.ToText(sub(digest, 1, 16))
end

-- The name of a leaf, as other revisions write it.
function Revision.Name(leaf) return sub(leaf, 1, Revision.NAME) end

-- The writer of a public key of 32 bytes.
function Revision.Writer(pk)
	local digest, why = ns.Hash.SHA256(pk)
	if not digest then return nil, why end
	return Bytes.ToText(sub(digest, 1, 9))
end

-- The 4 bytes that tell which record a list entry is about, as a number: the same id in two sets differs.
function Revision.Tag(set, id)
	return ns.Hash.Fast(set .. "\0" .. id)
end

-- The day (since 1970) and the stamp of a server time in seconds; the time of a stamp.
function Revision.Day(seconds) return floor(seconds / 86400) end
function Revision.Stamp(seconds) return floor((seconds - Revision.EPOCH) * Revision.TICKS) end
function Revision.Time(stamp) return stamp / Revision.TICKS + Revision.EPOCH end

-- A list of leaves as the names of a revision: shortened, without doubles, in byte order; nil when there is none. Returns
-- nil and "names" when they are too many: a list that decides what is valid is never cut.
function Revision.Names(leaves)
	local seen, out = {}, {}
	for _, leaf in ipairs(leaves) do
		local name = sub(leaf, 1, Revision.NAME)
		if not seen[name] then
			seen[name] = true
			out[#out + 1] = name
		end
	end
	if #out > Revision.MAX_NAMES then return nil, "names" end
	sort(out, less)
	return #out > 0 and out or nil
end

-- Makes a revision and its leaf: nil and a reason when a part is wrong. `fields`: set, id, author, writer, stamp, session,
-- names (leaves or names), ends, mark (true: a deletion mark), body (a table).
function Revision.New(fields, yield)
	local names, why = Revision.Names(fields.names or {})
	if not names and why then return nil, why end
	local text
	if not fields.mark then
		if type(fields.body) ~= "table" then return nil, "content" end
		local set, size = Sets.Get(fields.set), nil
		text, size = Revision.Canonical(fields.body)
		if not text then return nil, size end
		if set and size > set.max then return nil, "size" end
	end
	local rev = { s = fields.set, i = fields.id, a = fields.author, w = fields.writer, t = fields.stamp, n = fields.session,
		r = names, e = fields.ends, k = fields.mark and 1 or nil, b = text }
	local leaf, bad = Revision.Leaf(rev, yield)
	if not leaf then return nil, bad end
	return rev, leaf
end
