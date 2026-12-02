-- Diary: a time line of each character of this account (M19.13; SPEC-23 §2.10; SPEC-10 Q189, Q200). Lua 5.1.
-- Accord's own code: nothing of other addons is copied or read.
--
-- The diary asks the game for nothing new: the modules that already read a thing hand it over when they write it.
--   levelup  the registry's level (Data/Characters.lua RecordSelf: login, PLAYER_LEVEL_UP)
--   boss     BOSS_KILL inside a raid, handed over by Data/Timers.lua (which already listens to it), and the part `saved`
--            of M19.4 as the fallback (a raid boss that shows killed): the FIRST kill of that boss by that character
--   epic     the bags, the bank and what the character wears (Data/Inventory.lua): an item of epic quality or better the
--            character never had before (moving it between bags and bank is no new entry)
--   profmax  the part `profs` (Data/MyCharacters.lua): a profession that reaches PROF_MAX
--   exalted  the part `reps` (Data/Progress.lua): a faction that reaches rank 8
--
-- AzerothAccordPersonalDB.diary = { [GUID] = { list = { { k, at, v, n, x, r } }, since, lv, bosses = { [id|name] = true },
--   nb, items = { [itemID] = true }, ni, pm = { [skill line] = true }, ex = { [faction] = true }, src = { [source] = true },
--   wait = { [itemID] = true } } }
--   list    the entries, oldest first, at most MAX (the oldest goes): k the kind, at the server time, v a number (the level,
--           the encounter, the item, the skill line, the faction), n a name (the boss, the profession, the faction), x the
--           raid's name, r the rank of a profession; names at most TEXT_MAX bytes
--   since   when the diary of the character began (its first read after M19.13)
--   lv      the last level seen; bosses / items the bosses and the epic items already seen (at most SET_MAX each, nb / ni
--           count them); pm / ex the professions at the top and the factions at Exalted already seen
--   src     the sources whose first read was taken as the baseline: bags, bank, worn, saved, profs, reps
--   wait    the items of a baseline the client had not loaded yet (at most SET_MAX): still the baseline when they load,
--           also after a /reload or beyond PENDING_MAX (PER-05: an epic already owned never becomes an entry)
-- No invented past (Q189): the first read of each source after M19.13 is only remembered, never an entry.
-- Never sent, never in a record, a summary, the backup or an export (SPEC-23 PER-01); the demo reads and writes nothing.
--
--   Diary:Level(guid, level), :Part(guid, part, data), :Items(guid, source, map, byValue), :BossKill(id, name)
--   Diary:OnItemLoaded(itemID)       an item the client has just loaded (ITEM_DATA_LOAD_RESULT, GET_ITEM_INFO_RECEIVED)
--   Diary:Entries(opts)              -> { { guid, char, classFile, isSelf, k, at, v, n, x, r } }, newest first;
--                                       opts = { guid, kind } (nil = every visible character, every kind)
--   Diary:Since(guid)                -> when the diary began (the earliest of the visible characters for nil)
--   Diary:Forget(guid)
-- Switch: Core/Features.lua "personal" (off: nothing is read, written or shown). Bus: DIARY_CHANGED(guid).
local ADDON_NAME, ns = ...
ns = ns or {}
local Diary = {}
ns.Diary, ns.modules = Diary, ns.modules or {}
ns.modules.Diary = Diary

local type, pairs, ipairs, floor, lower, sort = type, pairs, ipairs, math.floor, string.lower, table.sort

Diary.KINDS = { "levelup", "boss", "epic", "profmax", "exalted" }
Diary.MAX = 300             -- entries per character (Q189)
Diary.SET_MAX = 2000        -- bosses and items remembered per character
Diary.TEXT_MAX = 48         -- bytes of a name
Diary.PROF_MAX = 300        -- the top of a profession [verify on Forever] (as Data/Legacy.lua)
Diary.EXALTED = 8           -- the rank of Exalted
Diary.EPIC = 4              -- Enum.ItemQuality.Epic
Diary.PENDING_MAX = 200     -- items waiting for the client to load them
Diary.SOURCES = { bags = true, bank = true, worn = true }
Diary.EVENTS = { "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED" }

local KIND = {}
for _, k in ipairs(Diary.KINDS) do KIND[k] = true end
Diary.KIND = KIND

local state
local function resetState()
	state = { epoch = ((state and state.epoch) or 0) + 1, pending = {}, npending = 0, low = {}, entries = 0, loads = 0 }
	Diary.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function num(v) return type(v) == "number" and v == v and v or nil end
local function cut(s) return type(s) == "string" and s ~= "" and ns.Normalize.Cut(s, Diary.TEXT_MAX) or nil end   -- whole characters (UI-06)
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function emit(guid) if ns.Bus then ns.Bus:Emit("DIARY_CHANGED", guid) end end

function Diary.Enabled() return Chars() ~= nil and Chars().Enabled() end

-- The table of every character, or nil (switch off, demo, a read-only file, nothing loaded).
local function root(write)
	if not Diary.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config:IsReadOnly("personal") then return nil end
	if type(personal.diary) ~= "table" then
		if not write then return nil end
		personal.diary = {}
	end
	return personal.diary
end

-- The diary of one character; made (and repaired) when `create`.
local function diaryOf(guid, create)
	if type(guid) ~= "string" or not guid:find("^Player%-%d+%-%x+$") then return nil end
	local r = root(create)
	if not r then return nil end
	local d = r[guid]
	if type(d) ~= "table" then
		if not create then return nil end
		d = { since = now() }
		r[guid] = d
	end
	if create then
		for _, key in ipairs({ "list", "bosses", "items", "pm", "ex", "src", "wait" }) do
			if type(d[key]) ~= "table" then d[key] = {} end
		end
		if not num(d.since) then d.since = now() end
		d.nb, d.ni = num(d.nb) or 0, num(d.ni) or 0
	end
	return d
end

local function add(guid, d, e)
	e.at = now()
	local list = d.list
	list[#list + 1] = e
	while #list > Diary.MAX do table.remove(list, 1) end
	state.entries = state.entries + 1
	emit(guid)
	return true
end

local function remember(d, set, count, key)
	if d[set][key] then return true end
	if d[count] >= Diary.SET_MAX then return false end   -- full: nothing more is remembered, nor written
	d[set][key] = true
	d[count] = d[count] + 1
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- What the modules hand over
---------------------------------------------------------------------------------------------------------------------
-- The registry wrote the character's level (Data/Characters.lua).
function Diary:Level(guid, level)
	level = num(level)
	if not level then return false end
	local d = diaryOf(guid, true)
	if not d then return false end
	local last = num(d.lv)
	d.lv = level
	if not last or level <= last then return false end   -- the first read is the baseline
	return add(guid, d, { k = "levelup", v = floor(level) })
end

local function readProfs(guid, d, list)
	if #list == 0 then return 0 end   -- an empty read is no baseline: the panel may not have loaded
	local base, n = not d.src.profs, 0
	for _, p in ipairs(list) do
		local id, r = type(p) == "table" and num(p.id), type(p) == "table" and num(p.r)
		if id and r and r >= Diary.PROF_MAX and not d.pm[id] then
			d.pm[id] = true
			if not base and add(guid, d, { k = "profmax", v = id, n = cut(p.n), r = floor(r) }) then n = n + 1 end
		end
	end
	d.src.profs = true
	return n
end

local function readReps(guid, d, list)
	if #list == 0 then return 0 end   -- as Q134: the list may not have loaded yet
	local base, n = not d.src.reps, 0
	for _, f in ipairs(list) do
		local id, r = type(f) == "table" and num(f.f), type(f) == "table" and num(f.r)
		if id and r and r >= Diary.EXALTED and not d.ex[id] then
			d.ex[id] = true
			if not base and add(guid, d, { k = "exalted", v = id, n = cut(f.n) }) then n = n + 1 end
		end
	end
	d.src.reps = true
	return n
end

-- The lockouts (M19.4): a raid boss that shows killed and was never seen is a first kill (the fallback of BOSS_KILL).
local function readSaved(guid, d, list)
	local base, n = not d.src.saved, 0
	for _, inst in ipairs(list) do
		if type(inst) == "table" and inst.raid and type(inst.b) == "table" then
			for _, b in ipairs(inst.b) do
				local name = type(b) == "table" and b.k and cut(b.n)
				if name then
					local key = lower(name)
					if not d.bosses[key] and remember(d, "bosses", "nb", key) and not base
						and add(guid, d, { k = "boss", n = name, x = cut(inst.n) }) then
						n = n + 1
					end
				end
			end
		end
	end
	d.src.saved = true
	return n
end

-- A part of the registry was written (Data/Characters.lua SetPart): the ones the diary follows.
function Diary:Part(guid, part, data)
	if type(data) ~= "table" or type(data.list) ~= "table" then return 0 end
	if part ~= "profs" and part ~= "reps" and part ~= "saved" then return 0 end
	local d = diaryOf(guid, true)
	if not d then return 0 end
	if part == "profs" then return readProfs(guid, d, data.list) end
	if part == "reps" then return readReps(guid, d, data.list) end
	return readSaved(guid, d, data.list)
end

-- The item `id` of the baseline waits for the client: kept in d.wait (PER-05).
local function waitFor(d, id)
	if d.wait[id] then return end
	local n = 0
	for _ in pairs(d.wait) do n = n + 1 end
	if n < Diary.SET_MAX then d.wait[id] = true end
end

local function epicSeen(guid, d, id, base)
	d.wait[id] = nil
	if not remember(d, "items", "ni", id) then return 0 end
	if base then return 0 end
	return add(guid, d, { k = "epic", v = id }) and 1 or 0
end

local function consider(guid, d, id, base)
	if d.items[id] or state.low[id] then return 0 end
	base = base or d.wait[id] == true
	local q = compat().Item.Quality(id)
	if q == nil then   -- not loaded yet: ask the client and look again when it has it
		if base then waitFor(d, id) end
		local p = state.pending[id]
		if p then
			p.base = p.base or base
		elseif state.npending < Diary.PENDING_MAX then
			state.pending[id] = { guid = guid, base = base }
			state.npending = state.npending + 1
			compat().Item.Request(id)
		end
		return 0
	end
	if q < Diary.EPIC then
		state.low[id] = true
		d.wait[id] = nil
		return 0
	end
	return epicSeen(guid, d, id, base)
end

-- The inventory read a source of the logged-in character (Data/Inventory.lua): `map` is { [item] = count } (bags, bank)
-- or { [slot] = item } with `byValue` (worn). The first read of each source is the baseline.
function Diary:Items(guid, source, map, byValue)
	if not Diary.SOURCES[source] or type(map) ~= "table" then return 0 end
	local d = diaryOf(guid, true)
	if not d then return 0 end
	local base, n = not d.src[source], 0
	for k, v in pairs(map) do
		local id = num(byValue and v or k)
		if id and id > 0 then n = n + consider(guid, d, floor(id), base) end
	end
	d.src[source] = true
	return n
end

function Diary:OnItemLoaded(id)
	id = num(id)
	local p = id and state.pending[id]
	if not p then return 0 end
	local q = compat().Item.Quality(id)
	if q == nil then return 0 end   -- not this one yet (the event may come for another request)
	state.pending[id] = nil
	state.npending = state.npending - 1
	state.loads = state.loads + 1
	local d = diaryOf(p.guid, true)
	if q < Diary.EPIC then
		state.low[id] = true
		if d then d.wait[id] = nil end
		return 0
	end
	if not d or d.items[id] then return 0 end
	return epicSeen(p.guid, d, id, p.base or d.wait[id] == true)
end

-- BOSS_KILL (handed over by Data/Timers.lua): a raid boss killed by the logged-in character.
function Diary:BossKill(id, name)
	local C = compat()
	if not (C and Diary.Enabled()) or demo() then return false end
	id, name = num(C.Readable(id)), cut(C.Readable(name))
	if not (id or name) then return false end
	local inside, kind = C.InInstance()
	if not inside or kind ~= "raid" then return false end
	local guid = C.Player.GUID()
	local d = diaryOf(guid, true)
	if not d then return false end
	local key = name and lower(name)
	local known = (id and d.bosses[id]) or (key and d.bosses[key])
	if id and not remember(d, "bosses", "nb", id) then return false end
	if key and not remember(d, "bosses", "nb", key) then return false end
	if known then return false end
	local info = C.InstanceInfo and C.InstanceInfo()
	return add(guid, d, { k = "boss", v = id, n = name, x = info and cut(info.name) or nil })
end

function Diary:Forget(guid)
	local r = root(true)
	if not r or r[guid] == nil then return false end
	r[guid] = nil
	emit(nil)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function valid(e)
	return type(e) == "table" and KIND[e.k] and num(e.at) ~= nil
end

-- Invented entries for the demo (PER-08), on the demo characters of "My characters".
local function demoEntries(opts)
	local out, t = {}, now()
	local DAY = 86400
	local spec = {
		{ k = "levelup", v = 60, ago = 2 * 3600 },
		{ k = "epic", v = 19019, ago = DAY + 3000 },
		{ k = "boss", v = 672, n = "Ragnaros", x = "Molten Core", ago = 3 * DAY },
		{ k = "exalted", v = 529, n = "Argent Dawn", ago = 9 * DAY },
		{ k = "profmax", v = 171, n = "Alchemy", r = 300, ago = 20 * DAY },
		{ k = "levelup", v = 59, ago = 26 * DAY },
	}
	for i, c in ipairs(ns.MyCharacters and ns.MyCharacters:Rows() or {}) do
		if not opts.guid or opts.guid == c.guid then
			for j, s in ipairs(spec) do
				if (j + i) % (i == 1 and 1 or 2) == 0 and (not opts.kind or opts.kind == s.k) then
					out[#out + 1] = { guid = c.guid, char = c.name, classFile = c.classFile, isSelf = c.isSelf, demo = true,
						k = s.k, at = t - s.ago * i, v = s.v, n = s.n, x = s.x, r = s.r }
				end
			end
		end
	end
	sort(out, function(a, b) return a.at > b.at end)
	return out
end

function Diary:Entries(opts)
	opts = type(opts) == "table" and opts or {}
	if demo() then return demoEntries(opts) end
	if not Diary.Enabled() then return {} end
	local out, seq = {}, {}
	for _, c in ipairs(Chars():List()) do
		if not opts.guid or opts.guid == c.guid then
			local d = diaryOf(c.guid, false)
			for i, e in ipairs(d and type(d.list) == "table" and d.list or {}) do
				if valid(e) and (not opts.kind or e.k == opts.kind) then
					local row = { guid = c.guid, char = c.name, classFile = c.classFile, isSelf = c.isSelf, k = e.k, at = e.at,
						v = num(e.v), n = cut(e.n), x = cut(e.x), r = num(e.r) }
					out[#out + 1] = row
					seq[row] = i
				end
			end
		end
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		if a.guid ~= b.guid then return a.guid < b.guid end
		return seq[a] > seq[b]
	end)
	return out
end

function Diary:Since(guid)
	if demo() then return now() - 60 * 86400 end
	if not Diary.Enabled() then return nil end
	local first
	for _, c in ipairs(Chars():List()) do
		if not guid or guid == c.guid then
			local d = diaryOf(c.guid, false)
			local s = d and num(d.since)
			if s and (not first or s < first) then first = s end
		end
	end
	return first
end

---------------------------------------------------------------------------------------------------------------------
-- Events: only the items the client was asked to load (the rest is handed over by the modules that read it)
---------------------------------------------------------------------------------------------------------------------
function Diary:OnEvent(event, id)
	if not Diary.Enabled() then return end
	if event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then self:OnItemLoaded(id) end
end

function Diary:Reset() resetState() end

-- Counts only (SPEC-09 §6): never names, GUIDs, items or times.
function Diary:DebugLines()
	local chars, entries = 0, 0
	for _, d in pairs(root(false) or {}) do
		if type(d) == "table" then
			chars = chars + 1
			entries = entries + (type(d.list) == "table" and #d.list or 0)
		end
	end
	return { ("Diary: %d character(s), %d entr(ies) kept; %d written this session, %d item(s) waiting, %d loaded"):format(
		chars, entries, state.entries, state.npending, state.loads) }
end

if ns.addon then
	ns.addon.Diary = Diary
	LibStub("AceEvent-3.0"):Embed(Diary)
	for _, event in ipairs(Diary.EVENTS) do
		pcall(Diary.RegisterEvent, Diary, event, function(ev, id) Diary:OnEvent(ev, id) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Diary.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Diary", function() return Diary:DebugLines() end)
			end
		end)
	end
end
