-- Collections: the mounts, pets and toys of this account (issue #526, review I-31; SPEC-23 §2.13; SPEC-10 Q356-Q360).
-- Lua 5.1. Accord's own code: nothing of other addons is copied or read.
--
-- The game's journals are read through Compat.Collections (the only place that calls them) and the result is kept in
-- AzerothAccordPersonalDB.collections:
--   { by = GUID, at = server time of the last reading,
--     mounts = { src, at, n = total, list = { { id, n = name, i = icon } } },
--     pets = { src, at, list }, toys = { src, at, n = total, f = true (a filter on), list } }
-- src is "journal" or "companion" (which calls answered). A reading equal to the saved one renews only the times and sends no
-- event (PER-03). A reading that finds nothing and no total is no answer (the journal is not filled yet): it is not saved
-- over a list that was there. The list is what the page shows until a character reads again.
--
-- When it is read: once per login LOGIN_DELAY seconds after PLAYER_ENTERING_WORLD; EVENT_DELAY seconds after a new mount,
-- pet or toy (one timer for a burst); when the page opens if the last reading is older than MIN_GAP; never in combat (it
-- waits for PLAYER_REGEN_ENABLED). Read only: no filter is set, nothing is summoned.
-- Never sent, never in a record, a summary, the backup or an export (SPEC-23 PER-01); no line of Engine/ or Net/; the demo
-- reads and writes nothing.
--
--   Collections:Read(kind)       one kind read now and saved (true when the saved list changed); kind nil: all three
--   Collections:Get(kind)        -> { src, at, n, f, list = { { id, name, icon } } } or nil (the demo: invented ones)
--   Collections:Summary()        -> { { kind, collected, total, at, src, filtered, readable } } for the three kinds
--   Collections:Rows(kind, search) -> the list sorted by name, filtered by the search text
--   Collections:By()             -> the name of the character that read last, or nil
--   Collections.Available()      true when the page has something to show: a journal answers now, or a list is saved
--   Collections:Refresh()        the page opened: read again when the last reading is old
-- Switch: Core/Features.lua "personal" (off: nothing is read, written or shown). Bus: COLLECTIONS_CHANGED.
local ADDON_NAME, ns = ...
ns = ns or {}
local Collections = {}
ns.Collections, ns.modules = Collections, ns.modules or {}
ns.modules.Collections = Collections

local type, pairs, ipairs, floor, sort = type, pairs, ipairs, math.floor, table.sort

Collections.KINDS = { "mounts", "pets", "toys" }
Collections.MAX = 2000            -- entries per kind
Collections.NAME_MAX = 48         -- bytes of a name
Collections.LOGIN_DELAY = 25      -- seconds after the login (the journals fill slowly)
Collections.EVENT_DELAY = 5       -- seconds after a new mount, pet or toy
Collections.MIN_GAP = 60          -- seconds between two readings caused by opening the page
Collections.EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "NEW_TOY_ADDED",
	"COMPANION_LEARNED" }

local KIND = {}
for _, k in ipairs(Collections.KINDS) do KIND[k] = true end
Collections.KIND = KIND

local state
local function resetState()
	state = { epoch = ((state and state.epoch) or 0) + 1, reads = 0, saves = 0, skipped = 0, last = nil }
	Collections.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat().ServerTime() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function num(v) return type(v) == "number" and v == v and v or nil end
local function emit() if ns.Bus then ns.Bus:Emit("COLLECTIONS_CHANGED") end end

function Collections.Enabled() return Chars() ~= nil and Chars().Enabled() end

-- The saved table, or nil (switch off, demo, a read-only file, nothing loaded). `write` makes it.
local function root(write)
	if not Collections.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config:IsReadOnly("personal") then return nil end
	if type(personal.collections) ~= "table" then
		if not write then return nil end
		personal.collections = {}
	end
	return personal.collections
end

local function cut(s) return type(s) == "string" and s ~= "" and ns.Normalize.Cut(s, Collections.NAME_MAX) or nil end

---------------------------------------------------------------------------------------------------------------------
-- What the saved table holds, and the demo
---------------------------------------------------------------------------------------------------------------------
-- The saved lists as the page reads them: broken entries are left out, the saved table is never changed here.
local function clean(e)
	if type(e) ~= "table" or type(e.list) ~= "table" then return nil end
	local list = {}
	for _, x in ipairs(e.list) do
		if type(x) == "table" and num(x.id) then
			list[#list + 1] = { id = x.id, name = type(x.n) == "string" and x.n or nil, icon = num(x.i) }
			if #list >= Collections.MAX then break end
		end
	end
	return { src = e.src == "companion" and "companion" or "journal", at = num(e.at), n = num(e.n), f = e.f == true, list = list }
end

local DEMO = {
	mounts = { src = "journal", n = 5, list = { { id = 1, name = "Demo Chestnut Mare" }, { id = 2, name = "Demo Grey Ram" },
		{ id = 3, name = "Demo Black Wolf" } } },
	pets = { src = "journal", list = { { id = 11, name = "Demo Cat" }, { id = 12, name = "Demo Parrot" } } },
	toys = { src = "journal", n = 4, list = { { id = 21, name = "Demo Whistle" }, { id = 22, name = "Demo Kite" } } },
}

function Collections:Get(kind)
	if not KIND[kind] then return nil end
	if demo() then
		local d = DEMO[kind]
		return { src = d.src, at = now() - 3600, n = d.n, f = false, list = d.list }
	end
	local r = root(false)
	return r and clean(r[kind]) or nil
end

function Collections:By()
	local r = root(false)
	local guid = r and r.by
	local c = type(guid) == "string" and Chars() and Chars():Get(guid) or nil
	return c and c.name or nil
end

function Collections.Available()
	if not Collections.Enabled() then return false end
	if demo() then return true end
	local C = compat() and compat().Collections
	for _, kind in ipairs(Collections.KINDS) do
		if (C and C.Has(kind)) or Collections:Get(kind) then return true end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function sameList(a, b)
	if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
	for i = 1, #a do
		local x, y = a[i], b[i]
		if type(x) ~= "table" or type(y) ~= "table" or x.id ~= y.id or x.n ~= y.n or x.i ~= y.i then return false end
	end
	return true
end

-- One kind read now and saved. True when the saved list changed.
function Collections:ReadKind(kind)
	local C = compat().Collections
	local r = root(true)
	if not r or not KIND[kind] then return false end
	local got = C.Read(kind)
	state.reads = state.reads + 1
	if not got or type(got.list) ~= "table" then
		state.skipped = state.skipped + 1
		return false
	end
	local list = {}
	for i, x in ipairs(got.list) do
		if i > Collections.MAX then break end
		list[i] = { id = x.id, n = cut(x.name), i = x.icon }
	end
	sort(list, function(a, b) return a.id < b.id end)
	local at = now()
	local old = r[kind]
	local total = num(got.total) and floor(got.total) or nil
	local filter = got.filtered == true or nil
	local changed = true
	if type(old) == "table" and old.src == got.src and old.n == total and old.f == filter and sameList(old.list, list) then
		old.at, changed = at, false   -- the same reading: only the time
	else
		r[kind] = { src = got.src, at = at, n = total, f = filter, list = list }
		state.saves = state.saves + 1
	end
	r.at = at
	local guid = compat().Player and compat().Player.GUID and compat().Player.GUID()
	if type(guid) == "string" then r.by = guid end
	return changed
end

function Collections:Read(kind)
	if not Collections.Enabled() or demo() then return false end
	if compat().InCombat() then
		state.waiting = true
		return false
	end
	state.waiting = nil
	state.last = now()
	local changed = false
	for _, k in ipairs(Collections.KINDS) do
		if (kind == nil or kind == k) and compat().Collections.Has(k) then
			if self:ReadKind(k) then changed = true end
		end
	end
	if changed then emit() end
	return changed
end

function Collections:Refresh()
	if not Collections.Enabled() or demo() then return false end
	if state.last and now() - state.last < Collections.MIN_GAP then return false end
	return self:Read()
end

-- The three kinds for the chips of the page: what was collected, of how many, when, and whether this client can read it.
function Collections:Summary()
	local out = {}
	local C = compat() and compat().Collections
	for _, kind in ipairs(Collections.KINDS) do
		local e = self:Get(kind)
		out[#out + 1] = { kind = kind, collected = e and #e.list or 0, total = e and e.n or nil, at = e and e.at or nil,
			src = e and e.src or nil, filtered = e and e.f or false, saved = e ~= nil,
			readable = demo() or (C and C.Has(kind)) or false }
	end
	return out
end

function Collections:Rows(kind, search)
	local e = self:Get(kind)
	if not e then return {} end
	local needle = search and search ~= "" and ns.Normalize.Fold(search) or nil
	local out = {}
	for _, x in ipairs(e.list) do
		if not needle or ns.Normalize.Fold(x.name or ""):find(needle, 1, true) then out[#out + 1] = x end
	end
	sort(out, function(a, b)
		local an, bn = ns.Normalize.Fold(a.name or ""), ns.Normalize.Fold(b.name or "")
		if an ~= bn then return an < bn end
		return a.id < b.id
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
local function later(delay)
	if state.timer then return end   -- a timer waiting takes the event
	local epoch = state.epoch
	state.timer = true
	if not compat().After(delay, function()
		if epoch ~= state.epoch then return end
		state.timer = nil
		Collections:Read()
	end) then
		state.timer = nil
	end
end

function Collections:OnEvent(event)
	if not Collections.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		if state.scheduled then return end   -- once per login: the event comes back with every loading screen
		state.scheduled = true
		later(Collections.LOGIN_DELAY)
	elseif event == "PLAYER_REGEN_ENABLED" then
		if state.waiting then self:Read() end
	else
		later(Collections.EVENT_DELAY)
	end
end

function Collections:Reset() resetState() end

-- Counts only (SPEC-09 §6): never names.
function Collections:DebugLines()
	local C = compat() and compat().Collections
	local readable, kept = {}, 0
	local r = root(false) or {}
	for _, kind in ipairs(Collections.KINDS) do
		readable[#readable + 1] = kind .. "=" .. ((C and C.Source(kind)) or "no")
		if type(r[kind]) == "table" and type(r[kind].list) == "table" then kept = kept + #r[kind].list end
	end
	return { ("Collections: %s; %d entr(ies) saved; %d reading(s), %d saved over, %d without an answer"):format(
		table.concat(readable, ", "), kept, state.reads, state.saves, state.skipped) }
end

if ns.addon then
	ns.addon.Collections = Collections
	ns.EmbedEvents(Collections)
	for _, event in ipairs(Collections.EVENTS) do
		pcall(Collections.RegisterEvent, Collections, event, function(ev) Collections:OnEvent(ev) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Collections.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Collections", function() return Collections:DebugLines() end)
			end
		end)
	end
end
