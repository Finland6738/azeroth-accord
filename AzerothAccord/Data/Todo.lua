-- Todo: the personal to-do list and the reminders about the characters of this account (M19.14; SPEC-23 §2.11;
-- SPEC-10 Q186, Q190, Q191, Q201). Lua 5.1. Accord's own code: no other addon is read or copied (SPEC-19 COM-09).
--
-- One list for the whole WoW account, in the Personal file only (ADR 0036), so a tick on one character is a tick on all:
--   AzerothAccordPersonalDB.todo = { n = last number,
--     list = { [number] = { t, c, due, done, at, w } },
--       t     the task, 1-120 bytes once trimmed
--       c     the GUID of one character; nil = the whole account
--       due   an optional day YYYYMMDD (the realm's day)
--       done  the server time of the tick (it stays DONE_DAYS days)
--       at    the server time it was written
--       w     the day whose notice went
--     told = { [GUID] = { bags = { full, day }, idle = seen, mail = { x, ... }, lock = { [raid] = reset } } } }
--       what each reminder already said, so it says it once per occurrence
-- The reminders are never written by hand: they are computed from what the registry already has (Q191):
--   bags      at most BAGS_FREE free slots (the part `slots`)
--   idle      not logged in for IDLE_DAYS days (`seen`; never the logged-in character)
--   mail      mail with items or gold that returns or is deleted within MAIL_SOON (the inventory's mail part)
--   lockout   a saved raid with a boss still alive that resets within LOCK_SOON (the part `saved`)
-- A hidden character gives none. Each is a notice of its own kind of the module "personal" (Data/Notify.lua), and so is
-- the notice of a task on its day (`todo`); without a guild, a chat line of Accord only (Q186). One per occurrence:
--   bags      again only after more than BAGS_FREE slots were free, and at most once a realm day
--   idle      once for the same `seen`
--   mail      once for the same end (SAME seconds of play between two reads)
--   lockout   once for the same reset of the same raid
-- Nothing here is ever sent, put in a record or an export (PER-01); the tasks (not the marks of what was told) go into the
-- personal backup (SPEC-11 §4, #523). The demo shows invented rows and writes nothing (PER-08).
--
--   Todo.Enabled()                          the switch `personal`
--   Todo.CleanText(text), .ParseDay(text|number)  -> day | nil
--   Todo:Add({ text, char?, due? })         -> entry | nil, reason ("off", "demo", "readonly", "empty", "long", "date",
--                                              "past", "char", "full")
--   Todo:Edit(id, { text, char?, due? }), :SetDone(id, on), :Remove(id) -> true | nil, reason
--   Todo:List({ done = true })              open tasks first (the soonest date, then the newest); done ones when asked
--   Todo:Reminders(t)                       every reminder now, the most urgent first
--   Todo.ReminderText(r, t)                 -> locale key, args
--   Todo:Notices(t)                         -> how many notices went
--   Todo:Forget(guid)                       a deleted character: its tasks and marks (not the account's tasks)
--   Todo:Tidy()                             broken entries and the old ticked ones
--   Todo:BackupList()                       the tasks as the personal backup carries them
--   Todo.ValidBackup(list)                  whether the tasks of a backup have that shape
--   Todo:RestorePlan(list)                  -> { add = { entry }, keep, over, blocked }; writes nothing
--   Todo:Restore(list)                      -> how many were added (what is here stays, what is missing is added)
--   Todo:Who(guid)                          -> the character of a task, also one not logged in on this computer yet
-- Switch: Core/Features.lua "personal". Bus: TODO_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local Todo = {}
ns.Todo, ns.modules = Todo, ns.modules or {}
ns.modules.Todo = Todo

local type, pairs, ipairs, tonumber = type, pairs, ipairs, tonumber
local floor, ceil, max, abs, gsub, sort = math.floor, math.ceil, math.max, math.abs, string.gsub, table.sort

Todo.MODULE = "personal"
Todo.MAX = 200                    -- tasks (Q190)
Todo.TEXT_MAX = 120               -- bytes (Q190)
Todo.DONE_DAYS = 30               -- a ticked task stays this long (Q190)
Todo.BAGS_FREE = 4                -- Q191
Todo.IDLE_DAYS = 30
Todo.MAIL_SOON = 3 * 86400
Todo.LOCK_SOON = 86400
Todo.SAME = 3600                  -- two reads of one end that differ less are the same occurrence
Todo.LOGIN_WAIT = 12              -- seconds after PLAYER_ENTERING_WORLD: the registry and the bags are read by then
Todo.TICK = 60
Todo.GATHER = 3                   -- seconds a burst of changes is gathered
Todo.KINDS = { "bags", "idle", "mail", "lockout" }
Todo.EVENTS = { "PLAYER_ENTERING_WORLD" }

local state
local function resetState()
	if state and state.ticker and state.ticker.Cancel then state.ticker:Cancel() end
	state = { epoch = ((state and state.epoch) or 0) + 1, ready = false, waiting = false, ticker = nil,
		notices = 0, chat = 0 }
	Todo.state = state
end
resetState()

local function compat() return ns.Compat end
local function Chars() return ns.Characters end
local function now() return compat() and compat().ServerTime() or time() end
local function today() return compat().ServerDay() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function emit() if ns.Bus then ns.Bus:Emit("TODO_CHANGED") end end
local function num(v) return type(v) == "number" and v == v and v or nil end
local function escape(text) return (gsub(tostring(text or ""), "|", "||")) end

function Todo.Enabled() return Chars() ~= nil and Chars().Enabled() end

-- The saved table, or nil (switch off, demo, a read-only file, nothing loaded).
local function root(write)
	if not Todo.Enabled() or demo() then return nil end
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" then return nil end
	if write and Config.IsReadOnly and Config:IsReadOnly("personal") then return nil end
	local r = personal.todo
	if type(r) ~= "table" then
		if not write then return nil end
		r = {}
		personal.todo = r
	end
	if type(r.list) ~= "table" then r.list = {} end
	if type(r.told) ~= "table" then r.told = {} end
	if type(r.n) ~= "number" then r.n = 0 end
	return r
end

---------------------------------------------------------------------------------------------------------------------
-- The tasks
---------------------------------------------------------------------------------------------------------------------
function Todo.CleanText(text)
	if type(text) ~= "string" then return "" end
	return (gsub(gsub(gsub(gsub(text, "%c", " "), "%s%s+", " "), "^%s+", ""), "%s+$", ""))
end

local function isDay(v)
	if type(v) ~= "number" or v ~= floor(v) or v < 19700101 or v > 99991231 then return false end
	return ns.Social.AddDays(v, 0) == v   -- a real date: 20260231 is not
end

-- "2026-12-31" or 20261231 -> the day; nil for anything else.
function Todo.ParseDay(value)
	if type(value) == "string" then
		local y, m, d = value:match("^%s*(%d%d%d%d)%-(%d%d?)%-(%d%d?)%s*$")
		if not y then return nil end
		value = tonumber(y) * 10000 + tonumber(m) * 100 + tonumber(d)
	end
	return isDay(value) and value or nil
end

-- The character of a task: the registry, else the account's list (a task restored from a backup may be of a character
-- that has not logged in on this computer yet).
function Todo:Who(guid)
	if type(guid) ~= "string" then return nil end
	local c = Chars():Get(guid)
	if c then return c end
	local account = ns.Config and ns.Config.db and ns.Config.db.account
	for _, list in pairs(account and type(account.chars) == "table" and account.chars or {}) do
		local a = type(list) == "table" and list[guid]
		if type(a) == "table" and type(a.name) == "string" then return { guid = guid, name = a.name } end
	end
	return nil
end

-- The fields of a task as stored, or nil and the reason. `keep` is the date the entry has: it may stay in the past; the
-- character `own` the entry has may stay too.
local function fields(f, keep, own)
	local text = Todo.CleanText(f.text)
	if text == "" then return nil, "empty" end
	if #text > Todo.TEXT_MAX then return nil, "long" end
	local due = f.due
	if type(due) == "string" and Todo.CleanText(due) == "" then due = nil end
	if due ~= nil then
		due = Todo.ParseDay(due)
		if not due then return nil, "date" end
		if due < today() and due ~= keep then return nil, "past" end
	end
	local char = f.char
	if char ~= nil and char ~= own and not (Chars():Get(char)) then return nil, "char" end
	return { t = text, c = char, due = due }
end

local function refuse()
	if not Todo.Enabled() then return "off" end
	if demo() then return "demo" end
	return "readonly"
end

local function count(list)
	local n = 0
	for _ in pairs(list) do n = n + 1 end
	return n
end

function Todo:Add(f)
	local r = root(true)
	if not r then return nil, refuse() end
	local e, why = fields(type(f) == "table" and f or {})
	if not e then return nil, why end
	self:Tidy()
	if count(r.list) >= Todo.MAX then return nil, "full" end
	r.n = r.n + 1
	e.at = now()
	r.list[r.n] = e
	emit()
	return { id = r.n, t = e.t, c = e.c, due = e.due, at = e.at }
end

local function entry(id, write)
	local r = root(write)
	local e = r and r.list[id]
	if type(e) ~= "table" then return nil, r end
	return e, r
end

function Todo:Edit(id, f)
	local e, r = entry(id, true)
	if not r then return nil, refuse() end
	if not e then return nil, "missing" end
	local new, why = fields(type(f) == "table" and f or {}, e.due, e.c)
	if not new then return nil, why end
	e.t, e.c, e.due = new.t, new.c, new.due
	emit()
	return true
end

function Todo:SetDone(id, on)
	local e, r = entry(id, true)
	if not r then return nil, refuse() end
	if not e then return nil, "missing" end
	e.done = on and now() or nil
	emit()
	return true
end

function Todo:Remove(id)
	local e, r = entry(id, true)
	if not r then return nil, refuse() end
	if not e then return nil, "missing" end
	r.list[id] = nil
	if ns.Notify and ns.Notify.Forget then ns.Notify:Forget(Todo.MODULE, "td:" .. id .. ":") end
	emit()
	return true
end

-- Broken entries and the tasks ticked more than DONE_DAYS days ago. Returns how many went.
function Todo:Tidy()
	local r = root(true)
	if not r then return 0 end
	local t, gone = now(), 0
	for id, e in pairs(r.list) do
		local text = type(e) == "table" and Todo.CleanText(e.t) or ""
		if type(id) ~= "number" or text == "" or #text > Todo.TEXT_MAX then
			r.list[id] = nil
			gone = gone + 1
		elseif e.done ~= nil and not num(e.done) then
			e.done = nil
		elseif e.done and e.done < t - Todo.DONE_DAYS * 86400 then
			r.list[id] = nil
			gone = gone + 1
		else
			if e.due ~= nil and not isDay(e.due) then e.due = nil end
			if type(id) == "number" and id > r.n then r.n = id end
		end
	end
	for guid, mark in pairs(r.told) do
		if type(mark) ~= "table" then r.told[guid] = nil end
	end
	return gone
end

-- Invented tasks for the demo (PER-08).
local function demoList()
	local d = today()
	local out = {
		{ id = 1, t = "Buy the epic riding skill", c = "Player-0-00DE0001", char = "Aria Dawnsong", classFile = "PALADIN",
			due = d, at = now() - 2 * 86400 },
		{ id = 2, t = "Send the herbs to the bank character", c = "Player-0-00DE0003", char = "Lys Moonwhisper",
			classFile = "PRIEST", at = now() - 86400 },
		{ id = 3, t = "Sign up for the next raid week", due = ns.Social.AddDays(d, 3), at = now() - 5 * 86400 },
		{ id = 4, t = "Repair before the raid", done = now() - 3600, at = now() - 3 * 86400 },
	}
	for _, e in ipairs(out) do e.demo = true end
	return out
end

local function sooner(a, b)
	if (a.done ~= nil) ~= (b.done ~= nil) then return a.done == nil end
	if a.done and a.done ~= b.done then return a.done > b.done end
	local x, y = a.due or 99999999, b.due or 99999999
	if x ~= y then return x < y end
	if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) > (b.at or 0) end
	return a.id > b.id
end

function Todo:List(opts)
	local all = {}
	if demo() then
		all = demoList()
	else
		local r = root(false)
		local cut = now() - Todo.DONE_DAYS * 86400
		for id, e in pairs(r and r.list or {}) do
			if type(e) == "table" and type(e.t) == "string" and not (num(e.done) and e.done < cut) then
				local c = e.c and self:Who(e.c)
				all[#all + 1] = { id = id, t = e.t, c = e.c, due = e.due, done = e.done, at = e.at, char = c and c.name,
					classFile = c and c.classFile, hidden = c and c.hidden or nil }
			end
		end
	end
	local out = {}
	for _, e in ipairs(all) do
		if not e.done or (opts and opts.done) then out[#out + 1] = e end
	end
	sort(out, sooner)
	return out
end

function Todo:Get(id)
	for _, e in ipairs(self:List({ done = true })) do
		if e.id == id then return e end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The personal backup (SPEC-11 §4, #523): the tasks only, never what the reminders said
---------------------------------------------------------------------------------------------------------------------
local function isTime(v) return type(v) == "number" and v >= 0 and v == floor(v) end
local function isCharId(v) return type(v) == "string" and #v <= 40 and v:find("^Player%-%d+%-%x+$") ~= nil end

local function validTask(e)
	return type(e) == "table" and type(e.t) == "string" and e.t ~= "" and #e.t <= Todo.TEXT_MAX and not e.t:find("%c")
		and (e.c == nil or isCharId(e.c)) and (e.due == nil or isDay(e.due))
		and (e.done == nil or isTime(e.done)) and (e.at == nil or isTime(e.at))
end

-- A task ticked more than DONE_DAYS days ago: Tidy drops it, so the backup neither carries nor restores it.
local function expired(e, t) return num(e.done) ~= nil and e.done < t - Todo.DONE_DAYS * 86400 end

-- The tasks of the file that are not expired, in the order they were numbered.
local function liveTasks()
	local r = root(false)
	local ids, out, t = {}, {}, now()
	for id, e in pairs(r and r.list or {}) do
		if type(id) == "number" and type(e) == "table" and type(e.t) == "string" and not expired(e, t) then
			ids[#ids + 1] = id
		end
	end
	sort(ids)
	for i, id in ipairs(ids) do out[i] = r.list[id] end
	return out
end

function Todo:BackupList()
	local out = {}
	for _, e in ipairs(liveTasks()) do
		if validTask(e) and #out < Todo.MAX then
			out[#out + 1] = { t = e.t, c = e.c, due = e.due, done = e.done, at = e.at }
		end
	end
	return out
end

-- Unknown fields are left alone (a newer Accord may add one); they are never copied.
function Todo.ValidBackup(list)
	if type(list) ~= "table" then return false end
	local n = 0
	for i, e in pairs(list) do
		n = n + 1
		if type(i) ~= "number" or n > Todo.MAX or not validTask(e) then return false end
	end
	return true
end

-- The same task on both sides, from the surest match to the weakest: the same text written at the same time; the same
-- text, character and date; the same time and character (the text was changed since).
local SAME_TASK = {
	function(a, b) return a.at ~= nil and a.at == b.at and a.c == b.c and a.t == b.t end,
	function(a, b) return a.c == b.c and a.t == b.t and a.due == b.due end,
	function(a, b) return a.at ~= nil and a.at == b.at and a.c == b.c end,
}

-- Whether the Personal file takes a restore.
local function restorable()
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	return Todo.Enabled() and not demo() and type(personal) == "table"
		and not (Config.IsReadOnly and Config:IsReadOnly("personal"))
end

-- What restoring `list` would do. A local task answers for one task of the backup only.
function Todo:RestorePlan(list)
	local plan = { add = {}, keep = 0, over = 0 }
	if not restorable() then
		plan.blocked = true
		return plan
	end
	local here, used, matched, t = liveTasks(), {}, {}, now()
	for _, same in ipairs(SAME_TASK) do
		for i, e in ipairs(list) do
			if not matched[i] then
				for j, mine in ipairs(here) do
					if not used[j] and same(e, mine) then
						used[j], matched[i] = true, true
						break
					end
				end
			end
		end
	end
	for i, e in ipairs(list) do
		if matched[i] then
			plan.keep = plan.keep + 1
		elseif not expired(e, t) then
			if #here + #plan.add >= Todo.MAX then
				plan.over = plan.over + 1
			else
				plan.add[#plan.add + 1] = { t = e.t, c = e.c, due = e.due, done = e.done, at = e.at or t }
			end
		end
	end
	return plan
end

function Todo:Restore(list)
	local plan = self:RestorePlan(list)
	if plan.blocked or #plan.add == 0 then return 0 end
	self:Tidy()   -- as Add does: the expired ones go first
	local r = root(true)
	if not r then return 0 end
	for _, e in ipairs(plan.add) do
		r.n = r.n + 1
		r.list[r.n] = e
	end
	emit()
	self:Soon()   -- a task due today is said now
	return #plan.add
end

---------------------------------------------------------------------------------------------------------------------
-- The reminders
---------------------------------------------------------------------------------------------------------------------
-- The soonest end of the mail with items or gold of a character within MAIL_SOON, and the read time.
local function mailOf(row, t)
	local Inv = ns.Inventory
	if not (Inv and Inv.READ_MAIL and Inv.Root) then return nil end
	local all = Inv.Root(false)
	local e = all and row.realm and type(all[row.realm]) == "table" and all[row.realm][row.guid]
	if type(e) ~= "table" or type(e.mail) ~= "table" then return nil end
	local soonest
	for _, list in ipairs({ e.mail, type(e.mailMoney) == "table" and e.mailMoney or {} }) do   -- items and gold (#453)
		for _, m in ipairs(list) do
			local x = type(m) == "table" and num(m.x)
			if x and x > t and x - t <= Todo.MAIL_SOON and (not soonest or x < soonest) then soonest = x end
		end
	end
	return soonest, e.mailAt
end

local function charReminders(row, t, out)
	local R = Chars()
	local function add(r)
		r.guid, r.char, r.classFile, r.isSelf = row.guid, row.name, row.classFile, row.isSelf
		out[#out + 1] = r
	end
	local slots, slotsAt = R:Part(row.guid, "slots")
	local free, total = slots and num(slots.free), slots and num(slots.total)
	if free and total and total > 0 and free <= Todo.BAGS_FREE then add({ kind = "bags", free = free, at = slotsAt }) end
	local seen = num(row.seen)
	if not row.isSelf and seen and t - seen >= Todo.IDLE_DAYS * 86400 then
		add({ kind = "idle", days = floor((t - seen) / 86400), seen = seen, at = seen })
	end
	local ends, mailAt = mailOf(row, t)
	if ends then add({ kind = "mail", ends = ends, at = mailAt }) end
	local saved, savedAt = R:Part(row.guid, "saved")
	for _, s in ipairs(saved and type(saved.list) == "table" and saved.list or {}) do
		if type(s) == "table" and s.raid and num(s.r) and s.r > t and s.r - t <= Todo.LOCK_SOON
			and num(s.k) and num(s.t) and s.k < s.t then
			add({ kind = "lockout", name = s.n or "?", detail = s.d, ends = s.r, killed = s.k, total = s.t, at = savedAt })
		end
	end
end

-- Invented reminders for the demo (PER-08).
local function demoReminders(t)
	local out = {
		{ kind = "mail", guid = "Player-0-00DE0004", char = "Bankie Coinsworth", classFile = "MAGE",
			ends = t + 2 * 86400 + 600, at = t - 26 * 86400 },
		{ kind = "lockout", guid = "Player-0-00DE0002", char = "Grom Ashfang", classFile = "WARRIOR", name = "Molten Core",
			ends = t + 20 * 3600, killed = 6, total = 10, at = t - 3 * 86400 },
		{ kind = "bags", guid = "Player-0-00DE0002", char = "Grom Ashfang", classFile = "WARRIOR", free = 3,
			at = t - 3 * 86400 },
		{ kind = "idle", guid = "Player-0-00DE0003", char = "Lys Moonwhisper", classFile = "PRIEST", days = 34,
			at = t - 34 * 86400 },
	}
	for _, r in ipairs(out) do r.demo = true end
	return out
end

local ORDER = { mail = 1, lockout = 2, bags = 3, idle = 4 }
local function urgent(a, b)
	if (a.ends ~= nil) ~= (b.ends ~= nil) then return a.ends ~= nil end
	if a.ends and a.ends ~= b.ends then return a.ends < b.ends end
	if a.kind ~= b.kind then return ORDER[a.kind] < ORDER[b.kind] end
	if (a.char or "") ~= (b.char or "") then return (a.char or "") < (b.char or "") end
	return a.guid < b.guid
end

function Todo:Reminders(t)
	t = t or now()
	if demo() then return demoReminders(t) end
	if not Todo.Enabled() then return {} end
	local out = {}
	for _, row in ipairs(Chars():List()) do charReminders(row, t, out) end
	sort(out, urgent)
	return out
end

-- The locale key and arguments of a reminder's text (the page and the notice say the same).
function Todo.ReminderText(r, t)
	local name = escape(r.char or "?")
	if r.kind == "bags" then return "TODO_REM_BAGS", { name, r.free } end
	if r.kind == "idle" then return "TODO_REM_IDLE", { name, r.days } end
	local left = max(0, r.ends - (t or now()))
	if r.kind == "mail" then
		if left >= 2 * 86400 then return "TODO_REM_MAIL_DAYS", { name, floor(left / 86400) } end
		return "TODO_REM_MAIL_HOURS", { name, max(1, ceil(left / 3600)) }
	end
	return "TODO_REM_LOCKOUT", { escape(r.name), name, max(1, ceil(left / 3600)), ("%d/%d"):format(r.killed, r.total) }
end

---------------------------------------------------------------------------------------------------------------------
-- The notices
---------------------------------------------------------------------------------------------------------------------
-- Where a notice goes now: "notice" (the history of the guild), "chat" (no guild, Q186), or nil (try again later: in
-- combat, or in a guild whose name has not arrived yet).
local function route()
	local C = compat()
	if C.InCombat() then return nil end
	local N = ns.Notify
	if N and N.Enabled() then
		if ns.GuildKey and ns.GuildKey:Current() then return "notice" end
		if C.Guild.InGuild() then return nil end
	end
	return "chat"
end

-- Says one thing, of one kind. False when the kind is switched off in the Settings: it is not marked as told.
local function tell(where, kind, notice)
	local N = ns.Notify
	if N and not N:Wanted(Todo.MODULE, kind) then return false end
	if where == "notice" then
		notice.view = "todo"
		return N:Post(Todo.MODULE, kind, notice) ~= nil
	end
	if not (ns.addon and ns.addon.Print) then return false end
	local ok, text = pcall(function() return ns.L[notice.text]:format(unpack(notice.args)) end)
	if not ok then return false end
	ns.addon:Print(text)
	state.chat = state.chat + 1
	return true
end

local function taskNotices(r, where)
	local sent, day = 0, today()
	local ids = {}
	for id, e in pairs(r.list) do
		if type(e) == "table" and e.due == day and not e.done and e.w ~= day then ids[#ids + 1] = id end
	end
	sort(ids)
	for _, id in ipairs(ids) do
		local e = r.list[id]
		local c = e.c and Todo:Who(e.c)
		if not (c and c.hidden) then
			local args = c and { escape(c.name), escape(e.t) } or { escape(e.t) }
			if tell(where, "todo", { key = ("td:%d:%d"):format(id, day), text = c and "TODO_NOTICE_TASK_CHAR" or "TODO_NOTICE_TASK",
				args = args, page = "tasks", still = function()
					local x = entry(id)
					return x ~= nil and not x.done and x.due == day
				end }) then
				e.w = day
				sent = sent + 1
			end
		end
	end
	return sent
end

-- Whether the end `x` was already told (within SAME); the past ones go.
local function toldEnd(list, x, t)
	local found = false
	for i = #list, 1, -1 do
		if not num(list[i]) or list[i] < t then table.remove(list, i)
		elseif abs(list[i] - x) < Todo.SAME then found = true end
	end
	return found
end

local function reminderNotices(r, where, t)
	local list = Todo:Reminders(t)
	local day, sent = today(), 0
	-- bags: more than BAGS_FREE slots free again arms the next one
	local full = {}
	for _, x in ipairs(list) do if x.kind == "bags" then full[x.guid] = true end end
	for guid, mark in pairs(r.told) do
		if mark.bags and not full[guid] then
			local row = Chars():Get(guid)
			if row and not row.hidden then mark.bags.full = nil end
		end
	end
	for _, x in ipairs(list) do
		local guid, kind = x.guid, x.kind
		local mark = r.told[guid] or {}
		local due, key, done
		if kind == "bags" then
			local m = mark.bags
			due = not m or (not m.full and m.day ~= day)
			key = ("rm:bags:%s:%d"):format(guid, day)
			done = function() mark.bags = { full = true, day = day } end
		elseif kind == "idle" then
			due = mark.idle ~= x.seen
			key = ("rm:idle:%s:%d"):format(guid, x.seen)
			done = function() mark.idle = x.seen end
		elseif kind == "mail" then
			if type(mark.mail) ~= "table" then mark.mail = {} end
			due = not toldEnd(mark.mail, x.ends, t)
			key = ("rm:mail:%s:%d"):format(guid, x.ends)
			done = function() mark.mail[#mark.mail + 1] = x.ends end
		else
			if type(mark.lock) ~= "table" then mark.lock = {} end
			local raid = x.name .. "|" .. (x.detail or "")
			local old = num(mark.lock[raid])
			due = not old or abs(old - x.ends) >= Todo.SAME
			key = ("rm:lock:%s:%s:%d"):format(guid, raid, x.ends)
			done = function() mark.lock[raid] = x.ends end
		end
		if due then
			local text, args = Todo.ReminderText(x, t)
			if tell(where, kind, { key = key, text = text, args = args, page = "reminders",
				still = function()
					for _, y in ipairs(Todo:Reminders()) do
						if y.guid == guid and y.kind == kind and y.name == x.name then return true end
					end
					return false
				end }) then
				done()
				r.told[guid] = mark
				sent = sent + 1
			end
		end
	end
	return sent
end

function Todo:Notices(t)
	local r = root(true)
	if not r then return 0 end
	local where = route()
	if not where then return 0 end
	t = t or now()
	self:Tidy()
	local sent = taskNotices(r, where) + reminderNotices(r, where, t)
	state.notices = state.notices + sent
	return sent
end

---------------------------------------------------------------------------------------------------------------------
-- A deleted character, events
---------------------------------------------------------------------------------------------------------------------
function Todo:Forget(guid)
	local r = root(true)
	if not r or type(guid) ~= "string" then return false end
	local found = r.told[guid] ~= nil
	r.told[guid] = nil
	for id, e in pairs(r.list) do
		if type(e) == "table" and e.c == guid then
			r.list[id] = nil
			found = true
		end
	end
	if found then emit() end
	return found
end

local function after(delay, fn)
	local C = compat()
	if not (C and C.After and C.After(delay, fn)) then fn() end
end

-- A part of a character changed: look again soon (full bags are said at once, not at the next tick).
function Todo:Soon()
	if not (state.ready and Todo.Enabled()) or state.waiting then return end
	state.waiting = true
	local epoch = state.epoch
	after(Todo.GATHER, function()
		if epoch ~= state.epoch then return end
		state.waiting = false
		Todo:Notices()
	end)
end

function Todo:OnEvent(event)
	if event ~= "PLAYER_ENTERING_WORLD" or not Todo.Enabled() or state.ready then return end
	local epoch = state.epoch
	after(Todo.LOGIN_WAIT, function()
		if epoch ~= state.epoch or state.ready then return end
		state.ready = true
		state.ticker = compat().NewTicker(Todo.TICK, function() if epoch == state.epoch then Todo:Notices() end end)
		Todo:Notices()
	end)
end

function Todo:Reset() resetState() end

-- Counts only (SPEC-09 §6, SPEC-23 §7): never a task, a name or a GUID.
function Todo:DebugLines()
	local r = root(false)
	local total, done = 0, 0
	for _, e in pairs(r and r.list or {}) do
		total = total + 1
		if type(e) == "table" and e.done then done = done + 1 end
	end
	return { ("To-do: %d task(s) (%d done), %d reminder(s) now; %d notice(s) (%d as a chat line)"):format(
		total, done, #self:Reminders(), state.notices, state.chat) }
end

if ns.Notify then
	local function open(e)
		local V = ns.TodoView
		if V then return V:Open(e.page) end
		return ns.Shell and ns.Shell:OpenView("todo")
	end
	for _, k in ipairs({
		{ "todo", "SET_NOTICE_PERS_TODO", "TODO_NOTICE_TASK_MANY" },
		{ "bags", "SET_NOTICE_PERS_BAGS", "TODO_NOTICE_BAGS_MANY" },
		{ "idle", "SET_NOTICE_PERS_IDLE", "TODO_NOTICE_IDLE_MANY" },
		{ "mail", "SET_NOTICE_PERS_MAIL", "TODO_NOTICE_MAIL_MANY" },
		{ "lockout", "SET_NOTICE_PERS_LOCKOUT", "TODO_NOTICE_LOCKOUT_MANY" },
	}) do
		ns.Notify:AddKind(Todo.MODULE, { id = k[1], level = "normal", off = k[2], group = k[3], open = open })
	end
end

if ns.addon then
	ns.addon.Todo = Todo
	LibStub("AceEvent-3.0"):Embed(Todo)
	for _, event in ipairs(Todo.EVENTS) do
		pcall(Todo.RegisterEvent, Todo, event, function(ev) Todo:OnEvent(ev) end)
	end
	if ns.Bus then
		ns.Bus:On("CHARACTERS_CHANGED", function() Todo:Soon() end)
		ns.Bus:On("INVENTORY_CHANGED", function() Todo:Soon() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Todo.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("To-do", function() return Todo:DebugLines() end)
			end
		end)
	end
end
