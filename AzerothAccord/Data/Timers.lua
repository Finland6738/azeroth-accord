-- Timers: the profession cooldowns, the saved instances and the mail about to go of every character of this account,
-- and the time to the resets (M19.4; SPEC-23 §2, §4). Lua 5.1.
-- Accord's own code: Altoholic, DataStore and SavedInstances were inspiration only, nothing of them is copied or read.
--
-- Two parts of Data/Characters.lua, each kept per GUID in AzerothAccordPersonalDB with its own `at` (SPEC-23 PER-03),
-- read from the game's events while the character plays, never needing Accord's window (PER-02):
--   cooldowns { list = { { s = spell, n = name, e = server time it ends, w = true once its notice went } } }
--             the recipes with a cooldown: C_TradeSkillUI.GetRecipeCooldown for every learned recipe of a profession
--             window the game shows (Data/RecipeScan.lua calls :CooldownsRead), then C_Spell.GetSpellCooldown of the
--             ones already known at login, on SPELL_UPDATE_COOLDOWN (after DELAY.cooldowns) and at logout. A recipe
--             stays in the list once seen with a cooldown: ended, it shows "Ready". Only the window's read shortens a
--             cooldown or makes it ready; the spell's read confirms or lengthens it (PER-02).
--   saved     { list = { { n = instance, d = difficulty, r = server time of its reset, raid, x = extended, k = killed,
--             t = bosses, b = { { n = boss, k = true }, ... } }, rs = { { n = raid, d = difficulty } } }
--             `rs` (#517) remembers the raids this character was ever seen saved in, so the raid grid keeps their column
--             after the lockout ended; only what the client itself listed, never a table written by hand.
--             RequestRaidInfo at login and DELAY.saved after BOSS_KILL; the answer UPDATE_INSTANCE_INFO is read with
--             GetNumSavedInstances, GetSavedInstanceInfo, GetSavedInstanceEncounterInfo; again at logout. An empty read
--             replaces lockouts that still run only after that answer came in this session (PER-06).
-- The mail about to go comes from the inventory's own mail part (Data/Inventory.lua, `x` of every attachment), and the
-- resets (GetQuestResetTime, C_DateAndTime.GetSecondsUntilWeeklyReset) are read when shown, never saved.
-- No read in combat: it waits for PLAYER_REGEN_ENABLED. Nothing here is ever sent, put in a record, the backup or an
-- export (PER-01); the demo reads and writes nothing (its page shows invented rows, PER-08).
--
--   Timers:ReadSaved(), :ReadCooldowns()   the logged-in character (true when written)
--   Timers:CooldownsRead(read)             a profession window was read (RecipeScan): the cooldowns of its recipes
--   Timers:Rows(now)       -> { { kind = "cooldown" | "lockout" | "mail", guid, char, classFile, isSelf, name, detail,
--                              ends, ready, bosses = { { name, killed } }, killed, total, count, at }, ... }
--   Timers:RaidGrid(page, size) -> the weekly raid grid of one page of characters (#517), the shape of Progress:Grid
--   Timers.Resets()        -> seconds to the daily reset, to the weekly reset (each nil when the game does not say)
--   Timers:Notices(now)    -> how many cooldown notices went: one per cooldown that ended (Notify, module
--                              "personal", kind "cooldown"), never twice for the same end; without a guild, a chat line
--                              of Accord only (Q186, as Data/Todo.lua)
-- Switch: Core/Features.lua "personal" (off: nothing is read, written, shown or told).
local ADDON_NAME, ns = ...
ns = ns or {}
local Timers = {}
ns.Timers, ns.modules = Timers, ns.modules or {}
ns.modules.Timers = Timers

local type, pairs, ipairs, floor, min, max, sort = type, pairs, ipairs, math.floor, math.min, math.max, table.sort

Timers.PARTS = { "cooldowns", "saved" }
Timers.EVENTS = { "PLAYER_ENTERING_WORLD", "UPDATE_INSTANCE_INFO", "BOSS_KILL", "SPELL_UPDATE_COOLDOWN",
	"PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT" }
Timers.LOGIN_DELAY = 2      -- seconds after the registry's own login read (Characters.LOGIN_DELAY)
Timers.DELAY = { cooldowns = 1, saved = 2 }   -- seconds a burst of events is gathered
Timers.CD_MIN = 60          -- seconds: a shorter cooldown is no profession cooldown worth keeping
Timers.SAME_END = 120       -- seconds: two reads of one cooldown whose ends differ less are the same cooldown
Timers.COOLDOWNS_MAX = 20
Timers.SAVED_MAX = 40
Timers.BOSSES_MAX = 30
Timers.RAIDS_MAX = 40       -- the raids a character remembers having been saved in (#517)
Timers.WEEK = 7 * 86400
Timers.NAME_MAX = 60
Timers.MAIL_SOON = 7 * 86400   -- mail shows from this long before it returns or is deleted (Q131)
Timers.MODULE = "personal"
Timers.TICK = 60            -- seconds between the looks of a character without a guild

local state
local function resetState()
	if state and state.ticker and state.ticker.Cancel then state.ticker:Cancel() end
	state = { epoch = ((state and state.epoch) or 0) + 1, pending = {}, timers = {}, asked = false, answered = false,
		reads = { cooldowns = 0, saved = 0 }, notices = 0 }
	Timers.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function num(v) return type(v) == "number" and v == v and v or nil end
local function cut(s) return type(s) == "string" and s ~= "" and s:sub(1, Timers.NAME_MAX) or nil end

function Timers.Enabled() return Chars() ~= nil and Chars().Enabled() end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

-- The logged-in character's GUID once its registry entry exists (the registry writes it first when it does not).
local function mine()
	local C, R = compat(), Chars()
	if not (C and R and Timers.Enabled()) or demo() then return nil end
	local guid = C.Player.GUID()
	if not guid then return nil end
	if not R:Get(guid) and not R:RecordSelf() then return nil end
	return guid
end

local function ready(part)
	if not Timers.Enabled() or demo() then return false end
	if compat().InCombat() then
		state.pending[part] = true
		return false
	end
	return true
end

local function write(part, data)
	local guid = mine()
	if not guid then return false end
	if not Chars():SetPart(guid, part, data) then return false end
	state.reads[part] = state.reads[part] + 1
	return true
end

local function writable()
	local Config = ns.Config
	return not (Config and Config.IsReadOnly and Config:IsReadOnly("personal"))
end

---------------------------------------------------------------------------------------------------------------------
-- Cooldowns
---------------------------------------------------------------------------------------------------------------------
local function cooldownList(guid)
	local p = guid and Chars():Part(guid, "cooldowns")
	return p and type(p.list) == "table" and p.list or nil
end

-- A copy of the stored list, by spell.
local function copyList(guid)
	local out, by = {}, {}
	for _, c in ipairs(cooldownList(guid) or {}) do
		if type(c) == "table" and num(c.s) and num(c.e) then
			local e = { s = c.s, n = c.n, e = c.e, w = c.w }
			out[#out + 1] = e
			by[c.s] = e
		end
	end
	return out, by
end

-- One recipe read: `left` seconds of cooldown (0 = ready). A running cooldown with a new end loses its notice mark;
-- a recipe never seen with a cooldown is added only while one runs. `window`: the read comes from the profession
-- window (the true end); the spell's own cooldown read without it can only confirm or lengthen a running cooldown, never
-- shorten it or make it ready (PER-02: the client may not report a profession cooldown on the spell, or lose its start
-- after a restart).
local function merge(list, by, spell, name, left, t, window)
	local old = by[spell]
	if left >= Timers.CD_MIN then
		local ends = floor(t + left)
		if old and not window and old.e > t and ends < old.e - Timers.SAME_END then return end
		if old then
			if math.abs(old.e - ends) > Timers.SAME_END then old.w = nil end
			old.e, old.n = ends, name or old.n
		elseif #list < Timers.COOLDOWNS_MAX then
			local e = { s = spell, n = name, e = ends }
			list[#list + 1] = e
			by[spell] = e
		end
	elseif old and old.e > t and window then
		old.e = t   -- ended earlier than read: ready now
	end
end

local function spellName(id)
	local info = compat().TradeSkill.RecipeInfo(id)
	local name = info and cut(info.name)
	if name then return name end
	local s = compat().Spell.Info(id)
	return s and cut(s.name) or nil
end

-- A profession window was read (Data/RecipeScan.lua): the cooldown of each learned recipe. `read.pause` (a read in
-- slices): called before each one; when it says that the window is no longer the same, nothing is kept, because a closed
-- window would say that every recipe is ready. The list is changed only at the end, whole.
function Timers:CooldownsRead(read)
	if type(read) ~= "table" or type(read.ids) ~= "table" then return false end
	if not ready("cooldowns") then return false end
	local guid = mine()
	if not guid then return false end
	local C, lefts = compat(), {}
	for _, id in ipairs(read.ids) do
		if num(id) then
			if read.pause and not read.pause() then return false end
			local left = C.TradeSkill.RecipeCooldown(id)
			if left then lefts[#lefts + 1] = { id, left } end
		end
	end
	if read.pause and (not ready("cooldowns") or mine() ~= guid) then return false end
	local t, seen = now(), #lefts
	local list, by = copyList(guid)
	for _, e in ipairs(lefts) do
		local id, left = e[1], e[2]
		if left >= Timers.CD_MIN or by[id] then merge(list, by, id, left >= Timers.CD_MIN and spellName(id) or nil, left, t, true) end
	end
	if seen == 0 and #list == 0 and cooldownList(guid) == nil then return false end   -- the call is missing: nothing known
	return write("cooldowns", { list = list })
end

-- The recipes already known with a cooldown, read again from the spell's own cooldown (no window needed).
function Timers:ReadCooldowns()
	if not ready("cooldowns") then return false end
	local guid = mine()
	if not guid then return false end
	local list, by = copyList(guid)
	if #list == 0 then return false end
	local C, t = compat(), now()
	for _, c in ipairs(list) do
		local left = C.Spell.CooldownLeft(c.s)
		if left then merge(list, by, c.s, nil, left, t) end
	end
	return write("cooldowns", { list = list })
end

---------------------------------------------------------------------------------------------------------------------
-- Saved instances
---------------------------------------------------------------------------------------------------------------------
-- Asks the server for the saved instances: the answer is UPDATE_INSTANCE_INFO.
function Timers:AskSaved()
	if not Timers.Enabled() or demo() then return false end
	state.asked = compat().Instances.Request()
	return state.asked
end

function Timers:ReadSaved(leaving)
	if not ready("saved") then return false end
	if not mine() then return false end
	local I, t = compat().Instances, now()
	local list = {}
	for i = 1, min(I.Count(), Timers.SAVED_MAX * 2) do
		local info = I.Info(i)
		if info and (info.locked or info.extended) and info.reset and info.reset > 0 then
			local bosses, killed = {}, 0
			for j = 1, min(info.bosses or 0, Timers.BOSSES_MAX) do
				local name, k = I.Boss(i, j)
				if name then
					bosses[#bosses + 1] = { n = cut(name), k = k or nil }
					if k then killed = killed + 1 end
				end
			end
			list[#list + 1] = { n = cut(info.name), d = cut(info.difficulty), r = floor(t + info.reset), raid = info.raid or nil,
				x = info.extended or nil, k = #bosses > 0 and killed or info.killed, t = #bosses > 0 and #bosses or info.bosses,
				b = bosses }
			if #list == Timers.SAVED_MAX then break end
		end
	end
	-- an empty read replaces lockouts that still run only after the server answered RequestRaidInfo in this session
	-- (PER-06: a logout in the first seconds, or an update with the count still zero, would wipe them), and never at
	-- logout (#563)
	if #list == 0 and (leaving or not state.answered) then
		local held = Chars():Part(mine(), "saved")
		for _, l in ipairs(held and type(held.list) == "table" and held.list or {}) do
			if type(l) == "table" and num(l.r) and l.r > t then return false end
		end
	end
	-- the raids ever seen saved stay known after their lockout ends (#517)
	local held, rs, have = Chars():Part(mine(), "saved"), {}, {}
	local function remember(n, d)
		local k = (n or "") .. "\t" .. (d or "")
		if n and not have[k] and #rs < Timers.RAIDS_MAX then
			have[k] = true
			rs[#rs + 1] = { n = n, d = d }
		end
	end
	for _, r in ipairs(held and type(held.rs) == "table" and held.rs or {}) do
		if type(r) == "table" then remember(cut(r.n), cut(r.d)) end
	end
	for _, l in ipairs(list) do if l.raid then remember(l.n, l.d) end end
	return write("saved", { list = list, rs = rs })
end

---------------------------------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------------------------------
local function after(delay, fn)
	local C = compat()
	if not (C and C.After and C.After(delay, fn)) then fn() end
end

local READS = { cooldowns = "ReadCooldowns", saved = "ReadSaved" }

local function soon(part, fn)
	if state.timers[part] then return end
	state.timers[part] = true
	local epoch = state.epoch
	after(Timers.DELAY[part] or 0, function()
		if epoch ~= state.epoch then return end
		state.timers[part] = nil
		fn()
	end)
end

function Timers:OnEvent(event, ...)
	if not Timers.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" then
		local epoch = state.epoch
		local delay = (Chars().LOGIN_DELAY or 3) + Timers.LOGIN_DELAY
		after(delay, function()
			if epoch ~= state.epoch then return end
			Timers:ReadCooldowns()
			Timers:AskSaved()
			Timers:Notices()
			-- the notification center's check runs only in a guild: without one, look from here
			state.ticker = state.ticker or compat().NewTicker(Timers.TICK, function()
				if epoch == state.epoch and not compat().Guild.InGuild() then Timers:Notices() end
			end)
		end)
	elseif event == "UPDATE_INSTANCE_INFO" then
		if state.asked then state.answered = true end   -- the answer to RequestRaidInfo (PER-06)
		self:ReadSaved()
	elseif event == "BOSS_KILL" then
		if ns.Diary then ns.Diary:BossKill(...) end   -- a first kill for the diary (M19.13)
		soon("saved", function() Timers:AskSaved() end)
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		soon("cooldowns", function() Timers:ReadCooldowns() end)
	elseif event == "PLAYER_REGEN_ENABLED" then
		local pending = state.pending
		state.pending = {}
		for part in pairs(pending) do self[READS[part]](self) end
	elseif event == "PLAYER_LOGOUT" then
		self:ReadCooldowns()
		self:ReadSaved(true)
	end
end

function Timers:Reset() resetState() end

---------------------------------------------------------------------------------------------------------------------
-- The rows of the page
---------------------------------------------------------------------------------------------------------------------
function Timers.Resets()
	local C = compat()
	if not C then return nil, nil end
	return C.Resets()
end

local function mailOf(row, t)
	local inv = ns.Inventory and ns.Inventory.Root and ns.Inventory.Root(false)
	local e = inv and row.realm and type(inv[row.realm]) == "table" and inv[row.realm][row.guid]
	if type(e) ~= "table" or type(e.mail) ~= "table" then return nil end
	local soonest, count, money = nil, 0, 0
	local function soon(m)
		local x = type(m) == "table" and num(m.x)
		if not (x and x > t and x - t <= Timers.MAIL_SOON) then return false end
		if not soonest or x < soonest then soonest = x end
		return true
	end
	for _, m in ipairs(e.mail) do if soon(m) then count = count + 1 end end
	for _, m in ipairs(type(e.mailMoney) == "table" and e.mailMoney or {}) do   -- the gold sent too (#453)
		if soon(m) then money = money + (num(m.c) or 0) end
	end
	if not soonest then return nil end
	return { kind = "mail", count = count, money = money > 0 and money or nil, ends = soonest, at = e.mailAt }
end

local function charRows(row, R, t, out)
	local function add(r)
		r.guid, r.char, r.classFile, r.isSelf = row.guid, row.name, row.classFile, row.isSelf
		r.ready = r.ends <= t
		out[#out + 1] = r
	end
	local cds, cdAt = R:Part(row.guid, "cooldowns")
	for _, c in ipairs(cds and type(cds.list) == "table" and cds.list or {}) do
		if type(c) == "table" and num(c.e) then
			add({ kind = "cooldown", name = c.n, spell = c.s, ends = c.e, at = cdAt })
		end
	end
	local saved, savedAt = R:Part(row.guid, "saved")
	for _, s in ipairs(saved and type(saved.list) == "table" and saved.list or {}) do
		if type(s) == "table" and num(s.r) and s.r > t then   -- a lockout past its reset is gone
			local bosses = {}
			for _, b in ipairs(type(s.b) == "table" and s.b or {}) do
				if type(b) == "table" then bosses[#bosses + 1] = { name = b.n, killed = b.k == true } end
			end
			add({ kind = "lockout", name = s.n, detail = s.d, ends = s.r, raid = s.raid == true, extended = s.x == true,
				killed = num(s.k), total = num(s.t), bosses = bosses, at = savedAt })
		end
	end
	local mail = mailOf(row, t)
	if mail then add(mail) end
end

-- Invented rows for the demo (PER-08): a cooldown ready, one running, a raid lockout of another character, mail.
local function demoRows(t)
	local key = ns.GuildKey and ns.GuildKey:Current() or "Forever/Nebula"
	local function boss(name, killed) return { name = name, killed = killed } end
	local rows = {
		{ kind = "cooldown", guid = "Player-0-00DE0001", char = "Aria Dawnsong", classFile = "PALADIN", isSelf = true,
			name = "Transmute: Arcanite", ends = t - 3600, at = t },
		{ kind = "cooldown", guid = "Player-0-00DE0003", char = "Lys Moonwhisper", classFile = "PRIEST",
			name = "Mooncloth", ends = t + 2 * 86400 + 5 * 3600, at = t - 12 * 86400 },
		{ kind = "lockout", guid = "Player-0-00DE0002", char = "Grom Ashfang", classFile = "WARRIOR", name = "Molten Core",
			detail = "40 Player", raid = true, ends = t + 4 * 86400 + 7200, killed = 3, total = 10, at = t - 3 * 86400,
			bosses = { boss("Lucifron", true), boss("Magmadar", true), boss("Gehennas", true), boss("Garr", false) } },
		{ kind = "lockout", guid = "Player-0-00DE0001", char = "Aria Dawnsong", classFile = "PALADIN", isSelf = true,
			name = "Onyxia's Lair", detail = "40 Player", raid = true, ends = t + 2 * 86400, killed = 1, total = 1, at = t,
			bosses = { boss("Onyxia", true) } },
		{ kind = "mail", guid = "Player-0-00DE0004", char = "Bankie Coinsworth", classFile = "MAGE", count = 3,
			ends = t + 2 * 86400 - 600, at = t - 26 * 86400 },
	}
	for _, r in ipairs(rows) do
		r.demo, r.ready, r.guild = true, r.ends <= t, key
	end
	return rows
end

function Timers:Rows(t)
	t = t or now()
	if demo() then return demoRows(t) end
	local R = Chars()
	if not (R and Timers.Enabled()) then return {} end
	local out = {}
	for _, row in ipairs(R:List()) do charRows(row, R, t, out) end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The weekly raid grid (#517, SPEC-23 §2.5): raids by character, saved / free / not read since the reset
---------------------------------------------------------------------------------------------------------------------
local DEMO_RAIDS = { "Molten Core (40 Player)", "Blackwing Lair (40 Player)" }

local function raidKey(n, d) return (n or "") .. "\t" .. (d or "") end
local function raidName(n, d) return d and (n .. " (" .. d .. ")") or n end

local function demoRaidGrid(t)
	local chars = {
		{ guid = "Player-0-00DE0001", name = "Aria Dawnsong", classFile = "PALADIN", isSelf = true, at = t },
		{ guid = "Player-0-00DE0002", name = "Grom Ashfang", classFile = "WARRIOR", at = t - 3 * 86400 },
		{ guid = "Player-0-00DE0003", name = "Lys Moonwhisper", classFile = "PRIEST", at = t - 12 * 86400 },
	}
	local rows = {}
	for i, name in ipairs(DEMO_RAIDS) do
		local cells = {}
		cells[chars[1].guid] = i == 1 and { s = "saved", k = 6, t = 10, r = t + 2 * 86400, at = t } or { s = "free", at = t }
		cells[chars[2].guid] = { s = "stale", at = t - 3 * 86400 }
		cells[chars[3].guid] = i == 1 and { s = "never" } or { s = "stale", at = t - 12 * 86400 }
		rows[i] = { id = name, name = name, cells = cells, demo = true }
	end
	return { chars = chars, rows = rows, page = 1, pages = 1, first = 1, last = #chars, total = #chars }
end

-- One page of the grid of the characters not hidden: `size` characters side by side (the logged-in one first), one row
-- per raid that any character of the account has been seen saved in (the `rs` of its `saved` part, which holds only what
-- the client itself listed). A cell is `{ s = "saved", k, t, r, x, at }` (a lockout that runs), `{ s = "free", at }`
-- (read after the last weekly reset and not saved then), `{ s = "stale", at }` (read before it, or the reset time is
-- unknown: nothing can be said, never "free") or `{ s = "never" }` (no `saved` part). Same shape as Progress:Grid.
function Timers:RaidGrid(page, size, t)
	t = t or now()
	if demo() then return demoRaidGrid(t) end
	local grid = { chars = {}, rows = {}, page = 1, pages = 1, first = 0, last = 0, total = 0 }
	local R = Chars()
	if not (R and Timers.Enabled()) then return grid end
	local _, weekly = Timers.Resets()
	local lastReset = weekly and (t + weekly - Timers.WEEK) or nil
	local all, rows, byKey = {}, {}, {}
	local function know(n, d)
		local k = raidKey(n, d)
		if n and not byKey[k] then
			byKey[k] = { id = k, name = raidName(n, d), cells = {} }
			rows[#rows + 1] = byKey[k]
		end
	end
	for _, c in ipairs(R:List()) do
		local part, at = R:Part(c.guid, "saved")
		local live = {}
		if part then
			for _, r in ipairs(type(part.rs) == "table" and part.rs or {}) do
				if type(r) == "table" then know(cut(r.n), cut(r.d)) end
			end
			for _, l in ipairs(type(part.list) == "table" and part.list or {}) do
				if type(l) == "table" and l.raid and cut(l.n) then
					know(cut(l.n), cut(l.d))
					if num(l.r) and l.r > t then live[raidKey(cut(l.n), cut(l.d))] = l end
				end
			end
		end
		all[#all + 1] = { c = c, part = part, at = num(at), live = live }
	end
	if #rows == 0 or #all == 0 then return grid end
	table.sort(rows, function(a, b) return a.name < b.name end)
	size = max(1, floor(num(size) or 10))
	local pages = floor((#all - 1) / size) + 1
	page = max(1, min(pages, floor(num(page) or 1)))
	local first, last = (page - 1) * size + 1, min(page * size, #all)
	for i = first, last do
		local e = all[i]
		grid.chars[#grid.chars + 1] = { guid = e.c.guid, name = e.c.name, classFile = e.c.classFile, isSelf = e.c.isSelf, at = e.at }
		for _, row in ipairs(rows) do
			local l = e.live[row.id]
			local cell
			if l then
				cell = { s = "saved", k = num(l.k), t = num(l.t), r = l.r, x = l.x == true or nil, at = e.at }
			elseif not e.part or not e.at then
				cell = { s = "never" }
			elseif lastReset and e.at >= lastReset then
				cell = { s = "free", at = e.at }
			else
				cell = { s = "stale", at = e.at }
			end
			row.cells[e.c.guid] = cell
		end
	end
	grid.rows, grid.page, grid.pages, grid.first, grid.last, grid.total = rows, page, pages, first, last, #all
	return grid
end

---------------------------------------------------------------------------------------------------------------------
-- The notice of a cooldown that ended (SPEC-23 §2.4)
---------------------------------------------------------------------------------------------------------------------
-- Where a notice goes now, as in Data/Todo.lua: "notice" (the history of the guild), "chat" (no guild, Q186), or nil
-- (try again later: in combat without a guild, in a guild whose name has not arrived yet, or with `actions` off).
local function route()
	local C, N = compat(), ns.Notify
	if N.Enabled() and ns.GuildKey and ns.GuildKey:Current() then return "notice" end
	if C.Guild.InGuild() or C.InCombat() then return nil end
	return "chat"
end

-- Says one cooldown. False when it could not go: it is not marked as told.
local function tell(where, notice)
	local N = ns.Notify
	if where == "notice" then return N:Post(Timers.MODULE, "cooldown", notice) ~= nil end
	if not (N:Wanted(Timers.MODULE, "cooldown") and ns.addon and ns.addon.Print) then return false end
	local args = {}
	for i, v in ipairs(notice.args) do args[i] = (tostring(v):gsub("|", "||")) end
	local ok, text = pcall(function() return ns.L[notice.text]:format(unpack(args)) end)
	if not ok then return false end
	ns.addon:Print(text)
	return true
end

function Timers:Notices(t)
	local N, R = ns.Notify, Chars()
	if not (N and R and Timers.Enabled()) or demo() or not writable() then return 0 end
	local where = route()
	if not where then return 0 end
	t = t or now()
	local posted = 0
	for _, row in ipairs(R:List()) do
		for _, c in ipairs(cooldownList(row.guid) or {}) do
			if type(c) == "table" and num(c.e) and num(c.s) and c.e <= t and not c.w then
				local spell, guid, ends = c.s, row.guid, c.e
				local told = tell(where, { key = ("cd:%s:%d"):format(guid, spell),
					text = "TMR_NOTICE_COOLDOWN", args = { c.n or "?", row.name or "?" }, view = "timers",
					still = function()
						for _, x in ipairs(cooldownList(guid) or {}) do
							if x.s == spell then return x.e <= now() and x.e == ends end
						end
						return false
					end })
				if told then
					c.w = true   -- the stored entry itself: its read time does not change
					posted = posted + 1
				end
			end
		end
	end
	state.notices = state.notices + posted
	return posted
end

-- Counts only (SPEC-09 §6): never names, GUIDs or times.
function Timers:DebugLines()
	local r = state.reads
	local waiting = 0
	for _ in pairs(state.pending) do waiting = waiting + 1 end
	return { ("Timers: reads cooldowns %d, saved %d; notices %d; raid info asked %s; waiting for combat %d"):format(
		r.cooldowns, r.saved, state.notices, state.asked and "yes" or "no", waiting) }
end

if ns.Characters then
	ns.Characters:RegisterPart("cooldowns", { reads = "the game's profession window, SPELL_UPDATE_COOLDOWN, login, logout",
		shows = "M19.4 Timers" })
	ns.Characters:RegisterPart("saved", { reads = "login, BOSS_KILL, UPDATE_INSTANCE_INFO, logout", shows = "M19.4 Timers" })
end

if ns.Notify then
	ns.Notify:Register(Timers.MODULE, { label = "NOTICE_MODULE_PERSONAL", order = 64, feature = "personal",
		check = function() Timers:Notices() end,   -- a cooldown ends by the clock alone
		kinds = {
			{ id = "cooldown", level = "normal", off = "SET_NOTICE_PERS_COOLDOWN", group = "TMR_NOTICE_COOLDOWN_MANY" },
		} })
end

if ns.addon then
	ns.addon.Timers = Timers
	ns.EmbedEvents(Timers)
	for _, event in ipairs(Timers.EVENTS) do
		pcall(Timers.RegisterEvent, Timers, event, function(ev, ...) Timers:OnEvent(ev, ...) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Timers.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Timers", function() return Timers:DebugLines() end)
			end
		end)
	end
end
