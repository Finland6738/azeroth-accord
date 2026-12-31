-- Engine/Seal: the signed list of a writer's valid revisions on one shelf (M27.2, SPEC-29 §8.2). Lua 5.1. On since M31.4.
--
-- THE LIST. One entry of 31 bytes for each revision: set (1), tag of the record (4), leaf (16), stamp (5), session (3), last
-- day (2, 0 = none). The entries are in pages: an entry goes to the page that the first two bytes of its leaf say, and a page
-- is in the order of the leaves. There are 2^k pages, the fewest that give PAGE entries or less on average, so a change
-- touches one page, until the list doubles. A list is a plain table, as it is saved:
--   k  the exponent     c  the number of entries     l  { [page] = text of its entries }   q  { [page] = its fingerprint }
-- A page is kept packed (Base64 text) and opened when somebody asks: five thousand entries as tables would take a megabyte.
--
-- THE SEAL. A plain table too:
--   w writer, h shelf (a number), t stamp, n session, L the list, g the signature
--   f  the sessions of this writer that it knows whole, in order       p  { [session] = stamp }: those known up to a moment
--   o  the moment up to which every session counts as known (0 at first): a writer knows at most MAX_SESSIONS, and after years
--      the oldest are given up this way. A crash of before that nobody met since would count as seen
--   d  the fingerprint of f, p and o (worked out again only when they change)
-- The signature covers the purpose, the guild, the shelf, the writer, t, n, the number of entries, the fingerprint of the
-- pages' fingerprints, and d. So a list is checked page by page, and one wrong page can be asked for alone. A record that
-- ends does not change the list: a seal never becomes wrong with time.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Seal = {}
ns.Engine.Seal, ns.modules = Seal, ns.modules or {}
ns.modules.EngineSeal = Seal

local type, pairs, ipairs = type, pairs, ipairs
local floor = math.floor
local byte, sub = string.byte, string.sub
local concat, sort = table.concat, table.sort
local Bytes, Sets, Revision = ns.Engine.Bytes, ns.Engine.Sets, ns.Engine.Revision
local num, read, less = Bytes.Number, Bytes.Read, Bytes.Less

Seal.PAGE = 16               -- entries of a page, on average at most
Seal.MAX = 2000              -- entries of a list (SPEC-29 §6.4): over it the change is refused
Seal.MAX_SESSIONS = 500
Seal.ENTRY = 31
Seal.GOOD = 36               -- names of good lists in one revocation: normally three, one for each shelf
Seal.PURPOSE, Seal.PAGE_TAG, Seal.ROOT_TAG, Seal.KNOWN_TAG = "AzAccord/seal/3", "AzAccord/page/3", "AzAccord/root/3", "AzAccord/known/3"

local function hash(text, yield) return ns.Hash.SHA256(text, yield) end

---------------------------------------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------------------------------------
-- The entry of a revision: { s set name (its number, when this version does not know it), g tag, l leaf, t stamp, n session, e last day or nil }.
function Seal.Entry(rev, leaf)
	return { s = rev.s, g = Revision.Tag(rev.s, rev.i), l = leaf, t = rev.t, n = rev.n, e = rev.e }
end

local function pack(e)
	local set = Sets.Get(e.s)
	return num(set and set.code or e.s, 1) .. num(e.g, 4) .. Bytes.FromText(e.l) .. num(e.t, 5) .. num(e.n, 3) .. num(e.e or 0, 2)
end

local function unpackAt(raw, at)
	local last = read(raw, at + 29, 2)
	return { s = Sets.Name(byte(raw, at)), g = read(raw, at + 1, 4), l = Bytes.ToText(sub(raw, at + 5, at + 20)), t = read(raw, at + 21, 5),
		n = read(raw, at + 26, 3), e = last > 0 and last or nil }
end

-- One entry as bytes, and back.
Seal.Pack = pack
function Seal.ReadEntry(raw, at) return at + Seal.ENTRY - 1 <= #raw and unpackAt(raw, at) or nil end

-- The page of a leaf among 2^k: the first 12 bits of the leaf are its first two characters.
local DIGIT = {}
for i = 1, 64 do DIGIT[byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1 end
local function pageOf(leaf, k)
	local a, b = byte(leaf, 1, 2)
	return (DIGIT[a] * 64 + DIGIT[b]) % 2 ^ k + 1
end

local function exponent(count)
	local k = 0
	while count > Seal.PAGE * 2 ^ k do k = k + 1 end
	return k
end

Seal.Exponent = exponent

-- The entries of a page text, in order; nil when it is not one.
local function openPage(text)
	local raw = Bytes.FromText(text)
	if not raw or #raw % Seal.ENTRY ~= 0 then return nil end
	local out = {}
	for at = 1, #raw, Seal.ENTRY do out[#out + 1] = unpackAt(raw, at) end
	return out
end
Seal.OpenPage = openPage

function Seal.PageText(entries)
	local out = {}
	for i, e in ipairs(entries) do out[i] = pack(e) end
	return Bytes.ToText(concat(out))
end

local function pagePrint(text, yield)
	return Bytes.ToText(sub(hash(Seal.PAGE_TAG .. "\0" .. text, yield), 1, 16))
end
Seal.PagePrint = pagePrint

function Seal.EmptyList() return { k = 0, c = 0, l = { "" }, q = { pagePrint("") } } end

-- Every entry of a list, one page at a time: for page, entries in Seal.Pages(list).
function Seal.Pages(list)
	local i = 0
	return function()
		i = i + 1
		if i <= 2 ^ list.k then return i, openPage(list.l[i]) end
	end
end

-- The entries as { [leaf] = entry }: a new table. One that Vault.Check has just made is used once.
local made = setmetatable({}, { __mode = "k" })
function Seal.Index(list, yield)
	local out = made[list]
	if out then made[list] = nil return out end
	out = {}
	for _, entries in Seal.Pages(list) do
		for _, e in ipairs(entries) do out[e.l] = e end
		if yield then yield() end
	end
	return out
end

local function makePage(entries, yield)
	if #entries > 1 then
		-- sorted by the bytes of the leaf: each is decoded once
		local keys = {}
		for _, e in ipairs(entries) do keys[e] = Bytes.FromText(e.l) end
		sort(entries, function(a, b) return less(keys[a], keys[b]) end)
	end
	local text = Seal.PageText(entries)
	return text, pagePrint(text, yield)
end

-- A new list: `list` without the leaves of `remove` ({ [leaf] = true }) and with the entries of `add`. `list` does not change. Only the pages that
-- are touched are made and hashed again, unless the number of pages changes. nil and "entries" when it would be too long.
function Seal.Edit(list, add, remove, yield)
	add, remove = add or {}, remove or {}
	local touched, gone = {}, 0
	for leaf in pairs(remove) do touched[pageOf(leaf, list.k)] = true end
	for _, e in ipairs(add) do touched[pageOf(e.l, list.k)] = true end
	local pages = {}
	for i in pairs(touched) do
		local kept = {}
		local adding = {}
		for _, e in ipairs(add) do if pageOf(e.l, list.k) == i then adding[e.l] = e end end
		for _, e in ipairs(openPage(list.l[i])) do
			if remove[e.l] then gone = gone + 1 elseif not adding[e.l] then kept[#kept + 1] = e end
			if adding[e.l] and not remove[e.l] then gone = gone + 1 end   -- the same leaf again: counted once
		end
		for _, e in pairs(adding) do kept[#kept + 1] = e end
		pages[i] = kept
	end
	local count = list.c - gone
	do
		local seen = {}
		for _, e in ipairs(add) do if not seen[e.l] then seen[e.l] = true count = count + 1 end end
	end
	if count > Seal.MAX then return nil, "entries" end
	local k = exponent(count)
	local out = { k = k, c = count, l = {}, q = {} }
	if k == list.k then
		for i = 1, 2 ^ k do out.l[i], out.q[i] = list.l[i], list.q[i] end
		for i, entries in pairs(pages) do out.l[i], out.q[i] = makePage(entries, yield) end
		return out
	end
	local fresh = {}
	for i = 1, 2 ^ k do fresh[i] = {} end
	for i = 1, 2 ^ list.k do
		for _, e in ipairs(pages[i] or openPage(list.l[i])) do
			local page = fresh[pageOf(e.l, k)]
			page[#page + 1] = e
		end
		if yield then yield() end
	end
	for i = 1, 2 ^ k do out.l[i], out.q[i] = makePage(fresh[i], yield) end
	return out
end

-- What turns `old` into `new`: the entries to add (or to put in the place of one with the same leaf that said something else),
-- and the leaves to take out as { [leaf] = true }. Pages with the same fingerprint are not opened.
function Seal.Differences(old, new, yield)
	local add, remove = {}, {}
	local same = old.k == new.k
	local function collect(list, other, out)
		for i = 1, 2 ^ list.k do
			if not same or list.q[i] ~= other.q[i] then for _, e in ipairs(openPage(list.l[i])) do out[e.l] = e end end
			if yield then yield() end
		end
	end
	local a, b = {}, {}
	collect(old, new, a)
	collect(new, old, b)
	for leaf, e in pairs(b) do
		local o = a[leaf]
		if not o or o.s ~= e.s or o.g ~= e.g or o.t ~= e.t or o.n ~= e.n or o.e ~= e.e then add[#add + 1] = e end
	end
	for leaf in pairs(a) do if not b[leaf] then remove[leaf] = true end end
	return add, remove
end

---------------------------------------------------------------------------------------------------------------------
-- The seal
---------------------------------------------------------------------------------------------------------------------
-- The fingerprint of the sessions known: 32 bytes as text.
function Seal.Known(full, part, floorAt, yield)
	local out, parts = {}, {}
	for i, s in ipairs(full) do out[i] = num(s, 3) end
	for s in pairs(part) do parts[#parts + 1] = s end
	sort(parts)
	for i, s in ipairs(parts) do parts[i] = num(s, 3) .. num(part[s], 5) end
	return Bytes.ToText(hash(Seal.KNOWN_TAG .. "\0" .. num(floorAt or 0, 5) .. num(#full, 2) .. concat(out) .. concat(parts), yield))
end

-- The name of a signed list in a revocation (M28.4): of the WHOLE signature. Its first half can be the same for two lists, for who
-- has the key. 12 characters, worked out once: every look at the keys asks for it (0.6 ms).
local named = setmetatable({}, { __mode = "k" })
function Seal.Name(seal, yield)
	named[seal] = named[seal] or Bytes.ToText(sub(hash("AzAccord/list/1\0" .. seal.g, yield), 1, 9))
	return named[seal]
end

-- The 9 bytes of a guild in the signed text.
function Seal.Guild(key) return sub(hash("AzAccord/guild/3\0" .. key), 1, 9) end

local function root(list, yield)
	local out = {}
	for i = 1, 2 ^ list.k do out[i] = Bytes.FromText(list.q[i]) end
	return hash(Seal.ROOT_TAG .. "\0" .. concat(out), yield)
end

-- What is signed. `guild`: the 9 bytes of Seal.Guild.
function Seal.Text(seal, guild, yield)
	return Seal.PURPOSE .. "\0" .. guild .. num(seal.h, 1) .. Bytes.FromText(seal.w) .. num(seal.t, 5) .. num(seal.n, 3)
		.. num(seal.L.c, 3) .. num(seal.L.k, 1) .. root(seal.L, yield) .. Bytes.FromText(seal.d)
end

-- Makes and signs a seal. `key`: { pk, seed, writer } (bytes, bytes, text). fields: guild, shelf (name), stamp, session, full,
-- part, floor, list; `last`: the writer's seal before, whose d is used again when the sessions are the same tables.
function Seal.Sign(key, fields, last, yield)
	local full, part = fields.full or {}, fields.part or {}
	if #full > Seal.MAX_SESSIONS then return nil, "sessions" end
	local seal = { w = key.writer, h = Sets.SHELVES[fields.shelf], t = fields.stamp, n = fields.session, L = fields.list, f = full, p = part,
		o = fields.floor or 0 }
	seal.d = last and last.f == full and last.p == part and last.o == seal.o and last.d or Seal.Known(full, part, seal.o, yield)
	local sig, why = ns.Ed25519.Sign(Seal.Text(seal, fields.guild, yield), key.seed, key.pk, yield)
	if not sig then return nil, why end
	seal.g = Bytes.ToText(sig)
	return seal
end

local function whole(v, low, top) return type(v) == "number" and v == floor(v) and v >= low and v <= top end

-- The shape of a seal, and of every page of its list: nil and a reason when a part is wrong. Nothing is hashed here but the
-- pages (their fingerprints are worked out again, never believed). `quick`, for the own file at a login: only what would stop who reads the
-- list, and its index is kept for who loads it; Vault.Lists looks at the rest later.
function Seal.CheckShape(seal, yield, quick)
	if type(seal) ~= "table" or not Bytes.IsText(seal.w, Revision.WRITER) or not whole(seal.h, 1, #Sets.SHELF)
		or not whole(seal.t, 1, Revision.MAX_STAMP) or not whole(seal.n, 0, Revision.MAX_SESSION) or not Bytes.IsText(seal.g, 86) then
		return nil, "shape"
	end
	if type(seal.f) ~= "table" or type(seal.p) ~= "table" or #seal.f > Seal.MAX_SESSIONS or not whole(seal.o, 0, Revision.MAX_STAMP) or seal.o >= seal.t then return nil, "sessions" end
	local n = 0
	for k in pairs(seal.f) do
		n = n + 1
		if not whole(k, 1, Seal.MAX_SESSIONS) then return nil, "sessions" end
	end
	if n ~= #seal.f then return nil, "sessions" end
	for i, s in ipairs(seal.f) do
		if not whole(s, 0, Revision.MAX_SESSION) or (i > 1 and s <= seal.f[i - 1]) then return nil, "sessions" end
	end
	n = 0
	for s, t in pairs(seal.p) do
		n = n + 1
		if n > Seal.MAX_SESSIONS or not whole(s, 0, Revision.MAX_SESSION) or not whole(t, 0, Revision.MAX_STAMP) then return nil, "sessions" end
	end
	local list = seal.L
	if type(list) ~= "table" or type(list.l) ~= "table" or quick and type(list.q) ~= "table" or not whole(list.c, 0, Seal.MAX) or list.k ~= exponent(list.c) then return nil, "list" end
	local count, prints, shelf = 0, {}, Sets.SHELF[seal.h]
	for i = 1, 2 ^ list.k do
		local entries = type(list.l[i]) == "string" and openPage(list.l[i])
		if not entries then return nil, "page", i end
		local before
		for _, e in ipairs(entries) do
			local set = Sets.Get(e.s or "")
			-- a set on another shelf makes the whole seal worthless (SPEC-29 §10.6). Of a set that is not known here it cannot be said
			if not e.s or set and set.shelf ~= shelf then return nil, "shelf" end
			if quick then prints[e.l] = e
			else
				local raw = Bytes.FromText(e.l)
				if e.t > seal.t or e.t == 0 or pageOf(e.l, list.k) ~= i or (before and not less(before, raw)) then return nil, "page", i end
				before = raw
			end
			count = count + 1
		end
		if not quick then prints[i] = pagePrint(list.l[i], yield) elseif yield then yield() end
	end
	if count ~= list.c then return nil, "list" end
	if quick then made[list] = prints end
	return true, prints
end

-- true when the writer of `pk` made this seal for this guild: shape, list and signature, all worked out again. Else false and
-- a reason: "signature" is the only one that says somebody lied (SPEC-29 §10.6). On success q and d are the right ones.
function Seal.Verify(seal, pk, guild, yield)
	local ok, prints = Seal.CheckShape(seal, yield)
	if not ok then return false, prints end
	if Revision.Writer(pk) ~= seal.w then return false, "writer" end
	local copy = { w = seal.w, h = seal.h, t = seal.t, n = seal.n, L = { k = seal.L.k, c = seal.L.c, q = prints },
		d = Seal.Known(seal.f, seal.p, seal.o, yield) }
	local good, why = ns.Ed25519.Verify(Bytes.FromText(seal.g) or "", Seal.Text(copy, guild, yield), pk, yield)
	if not good then return false, why == "no bit library" and why or "signature" end
	seal.L.q, seal.d = prints, copy.d
	return true
end

-- true when the seal knows the moment `t` of the session `n` of its writer (SPEC-29 §8.2): its own session, or known whole or up to then.
function Seal.Knows(seal, n, t)
	if n == seal.n then return t <= seal.t end
	if t <= (seal.o or 0) then return true end
	local till = seal.p[n]
	if till and till >= t then return true end
	local low, high = 1, #seal.f
	while low <= high do
		local mid = floor((low + high) / 2)
		local v = seal.f[mid]
		if v == n then return true elseif v < n then low = mid + 1 else high = mid - 1 end
	end
	return false
end

-- `list` with the session `n` put in its place (a new table), or the same table when it is there.
function Seal.AddSession(full, n)
	local out, put = {}, false
	for _, s in ipairs(full) do
		if s == n then return full end
		if not put and s > n then out[#out + 1] = n put = true end
		out[#out + 1] = s
	end
	if not put then out[#out + 1] = n end
	return out
end
