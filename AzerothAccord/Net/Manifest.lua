-- Manifest: per author and set, the row `author, set, record count, latest time, fingerprint` of sync v2 (SPEC-28 §4,
-- SYN-10; M25.4). Lua 5.1. Protocol v2 (M25.5) exchanges and vouches for these rows: Net/Vouch.lua.
--
-- The fingerprint of a row is SHA-256 cut to 128 bits (16 bytes, 32 hex characters), made in two levels so that a change
-- costs only what changed (the cost note of M25.S: SHA-256 in Lua costs about 4.8 ms per KB in the real client):
--
--   leaf  = SHA-256(LEAF_TAG \0 set \0 Canonical(record)), first 16 bytes, one per record, kept with the record's rev and
--           time: it is computed again only when the record's row, rev or time changes
--   row   = SHA-256(ROW_TAG \0 rowSet \0 author \0 count \0 leaf hex .. leaf hex ..), first 16 bytes, the leaves in byte
--           order of their hex (one order on every client, whatever the client's language: never strcoll)
--
-- The canonical form (Manifest.Canonical) covers the whole record, so its id, author, rev and time too: strings with
-- their length, numbers in one spelling (integers without exponent, others with 17 digits), tables with their keys
-- sorted by type then byte order. Two clients that hold the same record (through the network's CBOR or not) give the
-- same leaf.
--
-- Which records (SPEC-28 §4, "Insiemi con regole proprie", decided in M25.4):
--   * the sets the sync shares with the members, active on this client (Store.IsActive);
--   * not the short-lived sets (`volatile`: never in a summary, only first hand, GRP-03) nor the officer tools
--     (`officerTool`, SYN-14: they stay on today's model, OHELLO summaries per group between officers who are all
--     vouchers themselves) nor a set that keeps only some copies (`admit`: what it holds depends on the receiver, SEC-24);
--   * the officers' records of a shared set (Store.IsRestricted: the officers' bank tabs) are a row of their own, set
--     name + "!", so a member's manifest and an officer's agree on everything both may hold;
--   * not a record that retention drops (`expires`, a deletion older than 60 days): the same rule as Store:Prune, so a
--     client that pruned and one that did not yet agree;
--   * `immutable`, `compare`, `stamp` sets are covered as they are: each keeps one record per id on every client (a
--     total order), and the row of an author lists the records whose kept version is that author's;
--   * records that wait for another one (`wait`) are not in the Store, so not in the manifest, until they are written.
--
-- Where (SPEC-28 §9, SYN-61, SYN-64): a table of its own, AzerothAccordSyncDB, per guild, never the Store; the leaves are
-- kept there so a login does not hash the whole store again. It can be recomputed at any moment from the records
-- (Manifest:Invalidate checks every record and hashes what changed; Manifest:Recompute forgets everything first).
--
-- How (SPEC-28 §8, SYN-51, SYN-52): all the work is a job of the executor (queue "check", key "manifest"): one record,
-- one 64-byte block of SHA-256 or one row is a unit; a job does at most JOB_MS ms of work, then queues the rest behind the
-- other checks so a first computation of a big store never holds the queue for long. Kept up to date from STORE_CHANGED;
-- Sync:Invalidate (pruning, the members who left, a backup, the demo, cleared data) checks every record again.
local ADDON_NAME, ns = ...
ns = ns or {}
local Manifest = {}
ns.Manifest, ns.modules = Manifest, ns.modules or {}
ns.modules.Manifest = Manifest

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local floor, huge, min = math.floor, math.huge, math.min
local byte, sub, format, gsub = string.byte, string.sub, string.format, string.gsub
local concat, sort = table.concat, table.sort

Manifest.VARIABLE = "AzerothAccordSyncDB"
Manifest.SCHEMA = 1
Manifest.LEAF_TAG = "AzAccord/leaf/1"
Manifest.ROW_TAG = "AzAccord/row/1"
Manifest.RESTRICTED = "!"      -- the suffix of the row set of the officers' records of a shared set
Manifest.JOB_MS = 10           -- ms of work of one job before the rest waits behind the other checks
Manifest.DEL_DAYS = 60         -- as Store:Prune: a deletion older than this is dropped
Manifest.AUTO = true           -- the offline tests switch it off (Tests/lib/harness.lua); the simulator's `manifest`

-- a leaf: { hex, rev, time, row key }
local L_HEX, L_REV, L_TIME, L_ROW = 1, 2, 3, 4

local state = {
	key = nil,        -- the guild key the manifest is bound to
	demo = false,     -- bound to the demo guild: kept in memory only
	db = nil,         -- { leaves = { [set] = { [id] = leaf } }, rows = { [row key] = row } }
	gen = 0,          -- grows at every new binding: a job of the old guild stops
	rowIds = {},      -- row key -> { n = count, ids = { [id] = true } }, rebuilt by a full check
	scan = nil,       -- the full check in progress
	-- records to check ("set\0id" -> { set, id }) and rows to combine again: each a map and a list in arrival order
	-- with its own count (never `#`: Lua 5.1's length of a table with holes is not defined)
	pending = {}, pendingList = {}, pendingN = 0, pendingAt = 1,
	dirty = {}, dirtyList = {}, dirtyN = 0, dirtyAt = 1,
	scheduled = false,
	busy = false,     -- a unit is under way (cut in slices: its result is not written yet)
	checking = nil,   -- { set, id } of the record under way: neither pending nor in rowIds while it is hashed
	index = nil,      -- { rows = the db.rows it indexes, map = author -> { row set -> row } } (authorIndex, #671)
}
local stats

local function newStats()
	return { leaves = 0, leafBytes = 0, reused = 0, rows = 0, rowBytes = 0, jobs = 0, scans = 0, work = 0, scanWork = 0,
		lastScan = nil }
end
stats = newStats()

local function store() return ns.Store end
local function clock()
	local f = debugprofilestop
	return type(f) == "function" and f() or 0
end
local function now()
	return ns.Compat and ns.Compat.ServerTime() or time()
end

---------------------------------------------------------------------------------------------------------------------
-- The canonical form
---------------------------------------------------------------------------------------------------------------------
-- Byte order of two strings (Lua 5.1 compares strings with strcoll, which depends on the client's language).
local function strLess(a, b)
	if a == b then return false end
	local la, lb = #a, #b
	local n = la < lb and la or lb
	local i = 1
	while i <= n do
		local x, y = byte(a, i), byte(b, i)
		if x ~= y then return x < y end
		i = i + 1
	end
	return la < lb
end
Manifest.StrLess = strLess

local RANK = { number = 1, string = 2, boolean = 3 }
local function keyLess(a, b)
	local ta, tb = type(a), type(b)
	if ta ~= tb then return (RANK[ta] or 9) < (RANK[tb] or 9) end
	if ta == "number" then return a < b end
	if ta == "string" then return strLess(a, b) end
	if ta == "boolean" then return a == false and b == true end
	return false
end

-- One spelling of a number on every client.
local function numText(n)
	if n ~= n then return "nan" end
	if n == huge then return "inf" end
	if n == -huge then return "-inf" end
	if n == floor(n) and n > -9007199254740992 and n < 9007199254740992 then
		if n == 0 then return "0" end
		return format("%.0f", n)
	end
	return format("%.17g", n)
end

local function put(out, v)
	local t = type(v)
	if t == "string" then
		out[#out + 1] = "s" .. #v .. ":" .. v
	elseif t == "number" then
		out[#out + 1] = "n" .. numText(v) .. ";"
	elseif t == "boolean" then
		out[#out + 1] = v and "T" or "F"
	elseif t == "table" then
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		if #keys > 1 then sort(keys, keyLess) end
		out[#out + 1] = "{"
		for _, k in ipairs(keys) do
			put(out, k)
			put(out, v[k])
		end
		out[#out + 1] = "}"
	else
		out[#out + 1] = "?" .. t   -- never in a record (CBOR and the SavedVariables carry none)
	end
end

-- The canonical text of a value (a record): the same on every client that holds the same value.
function Manifest.Canonical(v)
	local out = {}
	put(out, v)
	return concat(out)
end

local function hex16(digest)
	return (gsub(sub(digest, 1, 16), ".", function(c) return format("%02x", byte(c)) end))
end

-- The leaf of record `rec` of `set`: 32 hex characters, and the bytes hashed; nil without the `bit` library.
-- `yield` (a job of the executor) is called between the blocks of SHA-256.
function Manifest.Leaf(set, rec, yield)
	local text = Manifest.LEAF_TAG .. "\0" .. tostring(set) .. "\0" .. Manifest.Canonical(rec)
	local digest = ns.Hash and ns.Hash.SHA256(text, yield)
	if not digest then return nil, #text end
	return hex16(digest), #text
end

-- The fingerprint of a row: `leaves` the hex leaves of its records in any order (they are sorted here).
function Manifest.Combine(rowSet, author, leaves, yield)
	if #leaves > 1 then sort(leaves, strLess) end
	local text = Manifest.ROW_TAG .. "\0" .. tostring(rowSet) .. "\0" .. tostring(author) .. "\0" .. #leaves .. "\0"
		.. concat(leaves)
	local digest = ns.Hash and ns.Hash.SHA256(text, yield)
	if not digest then return nil, #text end
	return hex16(digest), #text
end

---------------------------------------------------------------------------------------------------------------------
-- Which records, and in which row
---------------------------------------------------------------------------------------------------------------------
-- true when the records of `set` have manifest rows (see the head of this file).
function Manifest.Covers(set)
	local S = store()
	local def = S and S.SETS[set]
	if not def or not S.IsActive(set) then return false end
	return not def.volatile and not def.officerTool and not def.admit
end

-- The row set of record `rec` of a covered `set`: the set, or the set + "!" for an officers' record; nil when retention
-- drops it.
function Manifest.RowSet(set, rec)
	local S = store()
	local def = S.SETS[set]
	if type(rec) ~= "table" or type(rec.author) ~= "string" or type(rec.rev) ~= "number" or type(rec.time) ~= "number" then
		return nil
	end
	local t = now()
	if def.expires then
		local ok, gone = pcall(def.expires, rec, t)
		if ok and gone then return nil end
	end
	if rec.del == true and not def.keepDeleted and rec.time < t - Manifest.DEL_DAYS * 86400 then return nil end
	if S.IsRestricted(set, rec) then return set .. Manifest.RESTRICTED end
	return set
end

local function rowKey(rowSet, author) return rowSet .. "|" .. author end
function Manifest.RowKey(author, rowSet) return rowKey(rowSet, author) end

local function realSet(rowSet)
	local n = #Manifest.RESTRICTED
	if sub(rowSet, -n) == Manifest.RESTRICTED then return sub(rowSet, 1, -n - 1) end
	return rowSet
end

---------------------------------------------------------------------------------------------------------------------
-- The saved table
---------------------------------------------------------------------------------------------------------------------
-- The saved table, made and repaired here: it is nobody else's. The guilds this account no longer knows go.
function Manifest.DB()
	local db = _G[Manifest.VARIABLE]
	if type(db) ~= "table" then
		db = {}
		_G[Manifest.VARIABLE] = db
	end
	db.schemaVersion = Manifest.SCHEMA
	if type(db.guilds) ~= "table" then db.guilds = {} end
	return db
end

local function guildTable(key)
	local db = Manifest.DB()
	if ns.GuildKey and ns.GuildKey.Known then
		local known = {}
		for _, k in ipairs(ns.GuildKey:Known()) do known[k] = true end
		known[key] = true
		for k in pairs(db.guilds) do
			if not known[k] then db.guilds[k] = nil end
		end
	end
	local g = db.guilds[key]
	if type(g) ~= "table" or g.schema ~= Manifest.SCHEMA then
		g = { schema = Manifest.SCHEMA }
		db.guilds[key] = g
	end
	if type(g.leaves) ~= "table" then g.leaves = {} end
	if type(g.rows) ~= "table" then g.rows = {} end
	return g
end

local function clearWork()
	state.rowIds = {}
	state.scan = nil
	state.pending, state.pendingList, state.pendingN, state.pendingAt = {}, {}, 0, 1
	state.dirty, state.dirtyList, state.dirtyN, state.dirtyAt = {}, {}, 0, 1
	state.busy = false
	state.checking = nil
end

-- Binds the manifest to the current guild (the demo guild in memory only). Returns the guild's table, or nil.
local function bind()
	local key = ns.GuildKey and ns.GuildKey:Current()
	local demo = ns.Demo ~= nil and ns.Demo:IsActive() == true
	if state.db and key == state.key and demo == state.demo then return state.db end
	-- before the saved variables are read, a table made here would be replaced by the game's
	if key and not demo and not (ns.Config and ns.Config.loaded) then return nil end
	state.gen = state.gen + 1
	clearWork()
	state.key, state.demo = key, demo
	if not key then
		state.db = nil
		return nil
	end
	state.db = demo and { leaves = {}, rows = {} } or guildTable(key)
	state.scan = { at = 0 }   -- the first check of every record (the leaves kept are used where still right)
	return state.db
end

-- The rows by author, so that nothing walks every row for one of them (#671): made from db.rows when first asked, kept
-- by setRow, made again when db.rows is another table (a new binding, Recompute).
local function indexRow(map, key, row)
	local rowSet, author = key:match("^(.-)|(.*)$")
	if not author then return end
	local rows = map[author]
	if not rows then
		if not row then return end
		rows = {}
		map[author] = rows
	end
	rows[rowSet] = row
end

local function authorIndex()
	local rows = state.db.rows
	local index = state.index
	if index and index.rows == rows then return index.map end
	index = { rows = rows, map = {} }
	state.index = index
	for key, row in pairs(rows) do
		if type(row) == "table" then indexRow(index.map, key, row) end
	end
	return index.map
end

local function setRow(key, row)
	local rows = state.db.rows
	rows[key] = row
	if state.index and state.index.rows == rows then indexRow(state.index.map, key, row) end
end

---------------------------------------------------------------------------------------------------------------------
-- The work
---------------------------------------------------------------------------------------------------------------------
local function markDirty(key)
	if key and not state.dirty[key] then
		state.dirty[key] = true
		state.dirtyN = state.dirtyN + 1
		state.dirtyList[state.dirtyN] = key
	end
end

local function addId(key, id)
	local r = state.rowIds[key]
	if not r then r = { n = 0, ids = {} } state.rowIds[key] = r end
	if not r.ids[id] then
		r.ids[id] = true
		r.n = r.n + 1
	end
end

local function removeId(key, id)
	local r = state.rowIds[key]
	if r and r.ids[id] then
		r.ids[id] = nil
		r.n = r.n - 1
	end
end

local function setLeaves(set)
	local leaves = state.db.leaves
	local t = leaves[set]
	if type(t) ~= "table" then
		t = {}
		leaves[set] = t
	end
	return t
end

local function queuePending(set, id)
	local k = set .. "\0" .. tostring(id)
	if not state.pending[k] then
		state.pending[k] = { set, id }
		state.pendingN = state.pendingN + 1
		state.pendingList[state.pendingN] = k
	end
end

-- One record checked: its leaf kept when its row, rev and time are the same, else made again (in slices).
local function checkRecord(set, id, pause)
	local db, gen = state.db, state.gen
	local leaves = setLeaves(set)
	local rec = Manifest.Covers(set) and store():Get(set, id) or nil
	local rowSet = rec and Manifest.RowSet(set, rec)
	local key = rowSet and rowKey(rowSet, rec.author)
	local leaf = leaves[id]
	if leaf and key and leaf[L_ROW] == key and leaf[L_REV] == rec.rev and leaf[L_TIME] == rec.time then
		stats.reused = stats.reused + 1
		addId(key, id)
		return
	end
	if leaf then
		removeId(leaf[L_ROW], id)
		markDirty(leaf[L_ROW])
		leaves[id] = nil
	end
	if not key then return end
	local rev, t = rec.rev, rec.time
	local hex, bytes = Manifest.Leaf(set, rec, pause)
	if state.gen ~= gen or state.db ~= db then return end   -- another guild meanwhile
	local again = store():Get(set, id)
	if again ~= rec or rec.rev ~= rev or rec.time ~= t then   -- written again while it was hashed: once more
		queuePending(set, id)
		return
	end
	stats.leaves, stats.leafBytes = stats.leaves + 1, stats.leafBytes + (bytes or 0)
	if not hex then return end   -- no bit library: no manifest on this client
	leaves[id] = { hex, rev, t, key }
	addId(key, id)
	markDirty(key)
end

-- One row combined again from its leaves (in slices), or removed when it has none.
local function combine(key, pause)
	local db, gen = state.db, state.gen
	local r = state.rowIds[key]
	if not r or r.n <= 0 then
		setRow(key, nil)
		return
	end
	local rowSet, author = key:match("^(.-)|(.*)$")
	local leaves = db.leaves[realSet(rowSet)] or {}
	local list, latest = {}, 0
	for id in pairs(r.ids) do
		local leaf = leaves[id]
		if leaf then
			list[#list + 1] = leaf[L_HEX]
			if leaf[L_TIME] > latest then latest = leaf[L_TIME] end
		end
	end
	local n = #list
	local f, bytes = Manifest.Combine(rowSet, author, list, pause)
	if state.gen ~= gen or state.db ~= db then return end
	stats.rows, stats.rowBytes = stats.rows + 1, stats.rowBytes + (bytes or 0)
	if not f then return end
	setRow(key, { a = author, s = rowSet, n = n, t = latest, f = f })
end

-- One unit of the full check: a set started, one record, or a set finished.
local function scanStep(pause)
	local sc = state.scan
	local S = store()
	if not sc.ids then
		sc.at = sc.at + 1
		local set = S.SET_ORDER[sc.at]
		if not set then
			-- the end: sets this version does not know, rows without records, counts that disagree
			local known = {}
			for _, name in ipairs(S.SET_ORDER) do known[name] = true end
			for name, leaves in pairs(state.db.leaves) do
				if not known[name] then
					for _, leaf in pairs(type(leaves) == "table" and leaves or {}) do
						if type(leaf) == "table" then markDirty(leaf[L_ROW]) end
					end
					state.db.leaves[name] = nil
				end
			end
			for key, row in pairs(state.db.rows) do
				local r = state.rowIds[key]
				if not r or r.n <= 0 then setRow(key, nil)
				elseif type(row) ~= "table" or row.n ~= r.n then markDirty(key) end
			end
			for key in pairs(state.rowIds) do
				if not state.db.rows[key] then markDirty(key) end
			end
			state.scan = nil
			stats.scans = stats.scans + 1
			stats.lastScan = now()
			return
		end
		sc.set = set
		local leaves = state.db.leaves[set]
		if not Manifest.Covers(set) then
			for _, leaf in pairs(type(leaves) == "table" and leaves or {}) do
				if type(leaf) == "table" then markDirty(leaf[L_ROW]) end
			end
			state.db.leaves[set] = nil
			return
		end
		if type(leaves) == "table" then   -- leaves of an older schema or broken by hand go
			for id, leaf in pairs(leaves) do
				if type(leaf) ~= "table" or type(leaf[L_HEX]) ~= "string" or type(leaf[L_ROW]) ~= "string" then
					leaves[id] = nil
				end
			end
		end
		local ids = {}
		for id in pairs(S:Records(set)) do ids[#ids + 1] = id end
		sc.ids, sc.pos, sc.seen = ids, 0, {}
		return
	end
	sc.pos = sc.pos + 1
	local id = sc.ids[sc.pos]
	if id == nil then   -- the set is done: leaves of records no longer held go
		local leaves = setLeaves(sc.set)
		for lid, leaf in pairs(leaves) do
			if not sc.seen[lid] then
				removeId(leaf[L_ROW], lid)
				markDirty(leaf[L_ROW])
				leaves[lid] = nil
			end
		end
		sc.ids, sc.seen = nil, nil
		return
	end
	sc.seen[id] = true
	state.checking = { sc.set, id }
	checkRecord(sc.set, id, pause)
	state.checking = nil
end

local function nextPending()
	while state.pendingAt <= state.pendingN do
		local k = state.pendingList[state.pendingAt]
		state.pendingAt = state.pendingAt + 1
		local e = state.pending[k]
		state.pending[k] = nil
		if e then return e end
	end
	state.pendingList, state.pendingN, state.pendingAt = {}, 0, 1
	return nil
end

local function nextDirty()
	while state.dirtyAt <= state.dirtyN do
		local key = state.dirtyList[state.dirtyAt]
		state.dirtyAt = state.dirtyAt + 1
		if state.dirty[key] then
			state.dirty[key] = nil
			return key
		end
	end
	state.dirtyList, state.dirtyN, state.dirtyAt = {}, 0, 1
	return nil
end

local schedule

-- The job: units until nothing is left, or JOB_MS of work (then the rest is queued behind the other checks).
local function work(yield)
	state.scheduled = false
	if not bind() then return end
	local gen = state.gen
	local mark, used = clock(), 0
	local function pause()
		used = used + (clock() - mark)
		yield()
		mark = clock()
	end
	stats.jobs = stats.jobs + 1
	while state.db and state.gen == gen do
		local scanning = state.scan ~= nil
		local unitAt = clock()
		state.busy = true
		if scanning then
			scanStep(pause)
		else
			local e = nextPending()
			if e then
				state.checking = e
				checkRecord(e[1], e[2], pause)
				state.checking = nil
			else
				local key = nextDirty()
				if not key then state.busy = false break end
				combine(key, pause)
			end
		end
		if state.gen == gen then state.busy = false end
		if scanning then stats.scanWork = stats.scanWork + (clock() - unitAt) end
		if used + (clock() - mark) >= Manifest.JOB_MS then
			stats.work = stats.work + used + (clock() - mark)
			schedule()
			return
		end
		pause()
	end
	stats.work = stats.work + used + (clock() - mark)
	-- nothing left: the rows can be read (Net/Vouch.lua: the announcements a past session saved, #672)
	if state.gen == gen and ns.Bus and Manifest:IsReady() then ns.Bus:Emit("MANIFEST_READY") end
end

schedule = function()
	if state.scheduled then return end
	local Ex = ns.Executor
	if not Ex then return end
	state.scheduled = true
	local result = Ex:Run("check", "manifest", work, { key = "manifest", onDrop = function() state.scheduled = false end })
	if result == "dropped" or result == "paused" then state.scheduled = false end
end

---------------------------------------------------------------------------------------------------------------------
-- The interface
---------------------------------------------------------------------------------------------------------------------
-- A record of the store changed (STORE_CHANGED; `id` nil: many at once).
function Manifest:Touch(set, id)
	if not Manifest.AUTO then return end
	if not bind() then return end
	if id == nil or not (store() and store().SETS[set]) then return self:Invalidate() end
	queuePending(set, id)
	schedule()
end

-- Every record is checked again (the leaves still right are kept): retention, a backup, the demo, cleared data.
function Manifest:Invalidate()
	if not Manifest.AUTO then return end
	if not bind() then return end
	state.scan = { at = 0 }
	state.rowIds = {}
	schedule()
end

-- Everything forgotten and computed again from the records (the base of SYN-64's recovery). Returns true when there is
-- a guild to compute.
function Manifest:Recompute()
	local db = bind()
	if not db then return false end
	db.leaves, db.rows = {}, {}
	clearWork()
	state.scan = { at = 0 }
	schedule()
	return true
end

-- The guild changed (or the demo started or stopped): a new binding and a full check.
function Manifest:OnGuildChanged()
	if not Manifest.AUTO then return end
	if bind() then schedule() end
end

-- Starts the manifest of the current guild (at login).
function Manifest:Start()
	if not Manifest.AUTO then return false end
	if not bind() then return false end
	schedule()
	return true
end

-- true when every row is computed from the records held now (no check, record or row waiting).
function Manifest:IsReady()
	return state.db ~= nil and not state.busy and state.scan == nil and next(state.pending) == nil and next(state.dirty) == nil
end

-- The rows of the current guild: row key -> { a = author, s = row set, n = count, t = latest time, f = fingerprint }.
-- Read only. Empty without a guild.
function Manifest:Rows()
	return state.db and state.db.rows or {}
end

-- The row of `author` in `rowSet`, or nil.
function Manifest:Row(author, rowSet)
	if not state.db or type(author) ~= "string" or type(rowSet) ~= "string" then return nil end
	return state.db.rows[rowKey(rowSet, author)]
end

-- The rows of `author` by row set. Read only. Empty without a guild.
function Manifest:AuthorRows(author)
	if not state.db or type(author) ~= "string" then return {} end
	return authorIndex()[author] or {}
end

-- The ids that may belong to the row of `author` in `rowSet`, a row set of `set`, as a new list: the ones of the row and
-- every record of the set not checked yet. The caller reads each record (some are another's, or gone). nil while the
-- manifest cannot say (off, no guild, a full check under way): then every record of the set must be read (#671).
function Manifest:Ids(set, rowSet, author)
	if not (Manifest.AUTO and state.db) or state.scan then return nil end
	local out, seen = {}, {}
	local function add(id)
		if not seen[id] then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	local r = state.rowIds[rowKey(rowSet, author)]
	if r then
		for id in pairs(r.ids) do add(id) end
	end
	for i = state.pendingAt, state.pendingN do
		local e = state.pending[state.pendingList[i]]
		if e and e[1] == set then add(e[2]) end
	end
	local c = state.checking
	if c and c[1] == set then add(c[2]) end
	return out
end

-- The saved table of the current guild (AzerothAccordSyncDB.guilds[key]; in memory in the demo), or nil before the saved
-- variables are read or without a guild. Net/Vouch.lua keeps its vouched rows there (`vouched`).
function Manifest:GuildTable()
	return bind()
end

-- The leaf kept for record `id` of `set` when it is for this very version of `rec` (its rev and time), else nil: the
-- holding area of Net/Vouch.lua hashes again only what the manifest does not hold already.
function Manifest:KnownLeaf(set, id, rec)
	local leaves = state.db and state.db.leaves[set]
	local leaf = type(leaves) == "table" and leaves[id]
	if type(leaf) == "table" and type(rec) == "table" and leaf[L_REV] == rec.rev and leaf[L_TIME] == rec.time then
		return leaf[L_HEX]
	end
	return nil
end

function Manifest:Stats() return stats end

function Manifest:ResetStats() stats = newStats() end

-- Counts only: never a name.
function Manifest:DebugLines()
	local rows, records = 0, 0
	for _, row in pairs(self:Rows()) do
		rows = rows + 1
		records = records + (type(row) == "table" and row.n or 0)
	end
	local pendingN = state.pendingN - state.pendingAt + 1
	return {
		("Manifest (SPEC-28 SYN-10): %d row(s), %d record(s); %s"):format(rows, records,
			self:IsReady() and "up to date" or (state.scan and "checking every record" or "updating")),
		("  leaves made %d (%.1f KB hashed), kept %d; rows combined %d (%.1f KB); jobs %d, full checks %d, %.1f ms of work; waiting %d record(s), %d row(s)"):format(
			stats.leaves, stats.leafBytes / 1024, stats.reused, stats.rows, stats.rowBytes / 1024, stats.jobs, stats.scans,
			stats.work, pendingN > 0 and pendingN or 0, state.dirtyN - state.dirtyAt + 1),
	}
end

if ns.addon then
	ns.addon.Manifest = Manifest
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Manifest", function() return Manifest:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id) Manifest:Touch(set, id) end)
		ns.Bus:On("GUILD_CHANGED", function() Manifest:OnGuildChanged() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function() if ns.GuildKey and ns.GuildKey:Current() then Manifest:Start() end end)
	end
end
