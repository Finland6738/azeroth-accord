-- Actions: the Action Center, one list of what waits on the player (SPEC-13 §2, M9.2). Lua 5.1.
--
-- Nothing is saved here: every row comes, each time, from a provider that reads the data of its own module, so a thing
-- resolved in its view leaves the list because its provider no longer returns it (ACT-04: this module resolves nothing).
-- A module registers its provider with Actions:Register(id, def); this file knows no module.
--
--   def = { label,    -- locale key of the provider's name (its filter chip, the tooltip of a row)
--           order,    -- order among providers at equal urgency and time
--           events,   -- Bus events after which the list is read again
--           sets,     -- optional: { <set> = true }: of STORE_CHANGED, only the records of these sets count
--           feature,  -- optional: a switch of Core/Features.lua; off, the provider is not there
--           visible,  -- optional: function() -> false = the provider is not there for this character
--           items }   -- function(now, yield) -> rows; it only reads (ACT-01). `yield` (nil when the list is read whole):
--                     -- called between two units of work (a record, a row), see "In slices" below
--
--   row = { key,      -- unique in the provider, at most KEY_MAX characters
--           urgency,  -- 3 now, 2 to do, 1 reminder (SPEC-13 §2.2)
--           time,     -- server time the thing has been waiting since
--           title,    -- already in the interface language, cut at TITLE_MAX characters
--           detail,   -- optional, cut at DETAIL_MAX
--           who,      -- optional: the name to show
--           mark,     -- optional: string or number that changes when the thing itself changes (the login digest)
--           open,     -- function(): opens the view that resolves the row
--           dismiss,  -- optional: function(), only for local reminders the player closes by hand
--           quick }   -- optional (issue #490): one action the row's page has, done from the row (UI/ActionsQuick.lua):
--                     -- { id, label, press, icon?, tip?, ask?, armed?, disarm? }. press() calls the page's own function
--                     -- and returns "armed" while it waits for its Confirm
--
-- A provider (or its `visible`, or a row's `open` / `dismiss` / `quick`) that raises is caught with pcall, skipped for that read and
-- recorded for /accord debug. While the switch `actions` is off the list is empty and no timer runs.
-- Bus: ACTIONS_CHANGED() when the list changed (the keys, urgencies and titles).
--
-- In slices (SPEC-28 SYN-53, #686). The reads of the timers are a job of the executor, and a provider may spread its own
-- read over frames. Its data can change between two slices, so a provider walks a list of the records made in one go,
-- never the live table of the Store across a yield, and every event of a provider counts as a change: what was read of
-- that provider before it is dropped and read again, and the new list replaces the old one only when, at one moment,
-- nothing had changed since each provider was read. After PASSES tries (a sync that writes without a pause) what is
-- still behind is read whole. A change of role or guild drops the read. The groups of the accounts, which the first
-- provider that asked for them used to rebuild whole, are brought up to date before, in slices too.
local ADDON_NAME, ns = ...
ns = ns or {}
local Actions = {}
ns.Actions, ns.modules = Actions, ns.modules or {}
ns.modules.Actions = Actions

local type, pairs, ipairs, tostring, pcall = type, pairs, ipairs, tostring, pcall
local sort, concat = table.sort, table.concat
local create, resume, status, suspend = coroutine.create, coroutine.resume, coroutine.status, coroutine.yield

Actions.FEATURE = "actions"
Actions.PER_PROVIDER = 50    -- ACT-02: more rows become one "and N more" row
Actions.TOTAL = 200
Actions.DELAY = 0.5          -- seconds the events are collected before the list is read again (ACT-03)
Actions.MIN_GAP = 30         -- seconds between two reads caused by events (2026-12-06: 87 reads in 280 s in the owner's
                             -- report, one every 3 s while the sync brought records). The offline tests set it to 0.
Actions.TICK = 60            -- and read again this often: the urgencies that depend on the hour
Actions.KEY_MAX = 64
Actions.TITLE_MAX = 80
Actions.DETAIL_MAX = 120
Actions.TODO = 2             -- the urgencies counted on the badge are this one and above
Actions.MAX_ERRORS = 10
Actions.PASSES = 3           -- tries of a read in slices before what changes all the time is read whole
Actions.SLOWEST = 3          -- providers named in /accord debug by their slowest read

Actions.providers = {}       -- id -> def
local state = { rows = nil, print = nil, timer = false, ticker = nil, epoch = 0,
	changes = 0,              -- counts every change of a provider's data
	everybody = 0,            -- of these, the ones that name no provider: they count for all
	readChanges = -1,         -- `changes` when the list was last read: equal, nothing happened since
	reread = 0, whole = 0 }   -- providers read again because of a change meanwhile; read whole after PASSES tries
Actions.errors = {}          -- the last MAX_ERRORS: { id = , message = }
Actions.errorCount = 0

local function compat() return ns.Compat end

function Actions.Enabled()
	return ns.Features ~= nil and ns.Features.On(Actions.FEATURE)
end

local function inGuild()
	return ns.Role ~= nil and ns.Role:InGuild() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
end

local function record(id, message)
	Actions.errorCount = Actions.errorCount + 1
	Actions.errors[#Actions.errors + 1] = { id = id, message = tostring(message):sub(1, 160) }
	if #Actions.errors > Actions.MAX_ERRORS then table.remove(Actions.errors, 1) end
end

---------------------------------------------------------------------------------------------------------------------
-- Providers
---------------------------------------------------------------------------------------------------------------------
local byEvent = {}   -- Bus event -> { [provider id] = true }

local function onEvent(event, set)
	local hit = false
	for id in pairs(byEvent[event]) do
		local def = Actions.providers[id]
		if def and not (event == "STORE_CHANGED" and def.sets and set ~= nil and not def.sets[set]) then
			def.changes, hit = (def.changes or 0) + 1, true
		end
	end
	if hit then Actions:Changed(true) end
end

function Actions:Register(id, def)
	if type(id) ~= "string" or id == "" or type(def) ~= "table" or type(def.items) ~= "function" then return false end
	def.id = id
	def.order = def.order or 100
	self.providers[id] = def
	if ns.Bus then
		for _, event in ipairs(def.events or {}) do
			if not byEvent[event] then
				byEvent[event] = {}
				ns.Bus:On(event, function(...) onEvent(event, ...) end)
			end
			byEvent[event][id] = true
		end
	end
	self:Changed()
	return true
end

-- Whether a provider is there for this character now.
local function present(def)
	if def.feature ~= nil and not (ns.Features and ns.Features.On(def.feature)) then return false end
	if def.visible == nil then return true end
	local ok, yes = pcall(def.visible)
	if not ok then record(def.id, yes) return false end
	return yes ~= false
end

-- The providers present, in their order.
function Actions:Providers()
	local out = {}
	if not Actions.Enabled() then return out end
	for _, def in pairs(self.providers) do
		if present(def) then out[#out + 1] = def end
	end
	sort(out, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.id < b.id
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------------------------------------
-- `text` cut at `max` characters (UTF-8), with dots.
function Actions.Cut(text, max)
	local n, i, keep = 0, 1, nil
	while i <= #text do
		local b = text:byte(i)
		local size = b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1
		n = n + 1
		if n == max - 2 then keep = i - 1 end   -- the last byte that leaves room for the three dots
		if n > max then return text:sub(1, keep) .. "..." end
		i = i + size
	end
	return text
end

-- SPEC-13 §2.2: the most urgent first, then who has been waiting longest, then the provider, then the key.
function Actions.Before(a, b)
	if a.urgency ~= b.urgency then return a.urgency > b.urgency end
	if a.time ~= b.time then return a.time < b.time end
	if a.order ~= b.order then return a.order < b.order end
	if a.key ~= b.key then return a.key < b.key end
	return a.provider < b.provider
end

local function cleanQuick(q)
	if type(q) ~= "table" or type(q.id) ~= "string" or type(q.label) ~= "string" or type(q.press) ~= "function" then return nil end
	return q
end

-- The row of a provider as the list keeps it, or nil for one that is not well formed.
local function clean(def, r)
	if type(r) ~= "table" then return nil end
	local u = r.urgency
	if type(r.key) ~= "string" or r.key == "" or #r.key > Actions.KEY_MAX then return nil end
	if not (u == 1 or u == 2 or u == 3) or type(r.time) ~= "number" or type(r.title) ~= "string" or r.title == "" then return nil end
	if type(r.open) ~= "function" then return nil end
	return {
		provider = def.id, order = def.order, label = def.label, key = r.key, urgency = u, time = r.time,
		title = Actions.Cut(r.title, Actions.TITLE_MAX),
		detail = type(r.detail) == "string" and r.detail ~= "" and Actions.Cut(r.detail, Actions.DETAIL_MAX) or nil,
		who = type(r.who) == "string" and r.who ~= "" and r.who or nil,
		mark = (type(r.mark) == "string" or type(r.mark) == "number") and r.mark or nil,
		open = r.open, dismiss = type(r.dismiss) == "function" and r.dismiss or nil, quick = cleanQuick(r.quick),
	}
end

local function clock()
	return ns.Perf and type(debugprofilestop) == "function" and debugprofilestop() or nil
end

-- A yield that tells the executor whose work it was: /accord debug names the part that took most of the longest step.
-- Returns the yield and the function to call at the end, which gives the ms of work in all (nil without a clock).
local function pacer(name, yield)
	local since, worked = clock(), 0
	local function count()
		local t = since and clock()
		if not t then return nil end
		local ms = t - since
		worked = worked + ms
		if yield and ns.Executor then ns.Executor:Part(name, ms) end
		return worked
	end
	if not yield then return nil, count end
	return function()
		count()
		yield()
		since = clock()
	end, count
end

-- Counts of changes that concern `def`: equal at two moments, its data are the same.
local function mark(def) return state.everybody + (def.changes or 0) end

-- items() without letting it raise. With `pause` it runs in a coroutine of its own (Lua 5.1 cannot yield across a pcall):
-- its yield comes back here, and from here to the executor. `behind()`: its data changed meanwhile, what it read is
-- dropped: nil.
local function itemsOf(def, t, pause, behind)
	if not pause then return pcall(def.items, t) end
	local co = create(def.items)
	local ok, list = resume(co, t, suspend)
	while ok and status(co) == "suspended" do
		pause()
		if behind() then return nil end
		ok, list = resume(co)
	end
	return ok, list
end

-- The rows of one provider, sorted, at most PER_PROVIDER plus the "and N more" row. `yield`: in slices; nil when
-- `behind()` says that its data changed meanwhile.
local function rowsOf(def, t, yield, behind)
	local pause, finish = pacer(def.id, yield)
	local function done()
		local ms = finish()
		if not ms then return end
		if ms > (def.slowest or 0) then def.slowest = ms end
		-- /accord debug: a provider that takes a millisecond or more is listed by its id (in slices: its work in all)
		if ms >= ns.Perf.LISTENER then ns.Perf.Note("actions", yield and def.id .. " (in slices)" or def.id, ms) end
	end
	local ok, list = itemsOf(def, t, pause, behind)
	if ok == nil then done() return nil end
	if not ok then record(def.id, list) done() return {} end
	if type(list) ~= "table" then record(def.id, "items() returned no list") done() return {} end
	local rows, seen = {}, {}
	for _, r in ipairs(list) do
		if pause then pause() end
		local row = clean(def, r)
		if row and not seen[row.key] then
			seen[row.key] = true
			rows[#rows + 1] = row
		end
	end
	sort(rows, Actions.Before)
	local extra = #rows - Actions.PER_PROVIDER
	if extra > 0 then
		local first = rows[Actions.PER_PROVIDER + 1]
		for i = #rows, Actions.PER_PROVIDER + 1, -1 do rows[i] = nil end
		-- it sorts right after the rows kept, and opens the view of the first row left out
		rows[#rows + 1] = { provider = def.id, order = def.order, label = def.label, key = "~more", urgency = first.urgency,
			time = first.time, title = ns.L["ACT_MORE"]:format(extra), open = first.open, more = extra }
	end
	done()
	return rows
end

-- The rows of every provider present, read in slices and all of one moment: { [provider id] = { rows =, mark = } } and
-- `changes` at that moment; nil when the role or the guild changed meanwhile.
local function readPaced(t, yield)
	local epoch, read = state.epoch, {}
	for pass = 1, Actions.PASSES + 1 do
		local whole = pass > Actions.PASSES
		if ns.Accounts then
			if whole then ns.Accounts:Groups()
			else
				local pause, finish = pacer("accounts", yield)
				ns.Accounts:Update(pause)
				finish()
			end
		end
		if epoch ~= state.epoch then return nil end
		local fresh = true
		for _, def in ipairs(Actions:Providers()) do
			local held = read[def.id]
			if not held or held.mark ~= mark(def) then
				fresh = false
				if not whole then yield() end
				if epoch ~= state.epoch then return nil end
				if held then state.reread = state.reread + 1 end
				if whole then state.whole = state.whole + 1 end
				local at = mark(def)
				local rows = rowsOf(def, t, not whole and yield or nil, function() return epoch ~= state.epoch or mark(def) ~= at end)
				if epoch ~= state.epoch then return nil end
				read[def.id] = { rows = rows, mark = rows and at or -1 }
			end
		end
		-- a pass that found nothing to read did not stop on its way: every provider is as it was read, at this moment
		if fresh or whole then return read, state.changes end
	end
end

-- Reads every provider now. `yield` (a job of the executor, SPEC-28 SYN-53): in slices, see the header. Returns the rows
-- and the count of changes they are of, or nil when the role or the guild changed meanwhile (only in slices).
function Actions:Compute(t, yield)
	local out, changes = {}, state.changes
	if not (Actions.Enabled() and inGuild()) then return out, changes end
	t = t or compat().ServerTime()
	local read
	if yield then
		read, changes = readPaced(t, yield)
		if not read then return nil end
	end
	for _, def in ipairs(self:Providers()) do
		local rows = read and read[def.id] and read[def.id].rows or not read and rowsOf(def, t) or {}
		for _, row in ipairs(rows) do out[#out + 1] = row end
	end
	sort(out, Actions.Before)
	for i = #out, Actions.TOTAL + 1, -1 do out[i] = nil end
	return out, changes
end

local function fingerprint(rows)
	local parts = {}
	for i, r in ipairs(rows) do
		parts[i] = concat({ r.provider, r.key, r.urgency, r.title, r.quick and r.quick.id or "" }, "\1")
	end
	return concat(parts, "\2")
end

-- Reads the list again and says so when it changed. Returns the rows. `yield`: in slices (see Compute); the listeners
-- of ACTIONS_CHANGED are called one at a time then too.
function Actions:Refresh(t, yield)
	local C = compat()
	state.readAt = C and C.Now() or nil
	local epoch = state.epoch
	local rows, changes = self:Compute(t, yield)
	if not rows or epoch ~= state.epoch then return state.rows or {} end   -- a change of role or guild while it read: read again then
	state.readChanges = changes
	local print_ = fingerprint(rows)
	local before = state.print or ""
	state.rows, state.print = rows, print_
	if print_ ~= before and ns.Bus then
		local pause, finish = pacer("listeners", yield)
		ns.Bus:EmitPaced(pause, "ACTIONS_CHANGED")
		finish()
	end
	return rows
end

-- The reads of the timers go through the executor (Core/Executor.lua, SPEC-28 SYN-53): one waiting at a time.
local function refreshPaced()
	if ns.Executor then
		ns.Executor:Run("write", "actions", function(yield) Actions:Refresh(nil, yield) end, { key = "actions" })
	else
		Actions:Refresh()
	end
end

-- The list as last read (read now when it never was).
function Actions:Rows()
	if not state.rows then return self:Refresh() end
	return state.rows
end

-- How many rows are to do or urgent: the number on the tab and in the tooltip of the Compartment.
function Actions:Count()
	if not Actions.Enabled() then return 0 end
	local n = 0
	for _, r in ipairs(self:Rows()) do
		if r.urgency >= Actions.TODO then n = n + 1 end
	end
	return n
end

-- Something changed: one read after the burst. `counted`: an event, whose providers are marked already; without it the
-- change counts for every provider.
function Actions:Changed(counted)
	state.changes = state.changes + 1
	if not counted then state.everybody = state.everybody + 1 end
	if state.timer or not Actions.Enabled() then return end
	state.timer = true
	local epoch = state.epoch
	-- the first change of a quiet spell is read after DELAY; in a burst, MIN_GAP after the read before
	local delay = Actions.DELAY
	local C = compat()
	if C and state.readAt and Actions.MIN_GAP > 0 then
		local left = Actions.MIN_GAP - (C.Now() - state.readAt)
		if left > delay then delay = left end
	end
	local scheduled = C and C.After(delay, function()
		if epoch ~= state.epoch then return end
		state.timer = false
		-- the list was read meanwhile for another reason (the ticker, a view opened): nothing changed since
		if state.readChanges ~= state.changes then refreshPaced() end
	end)
	if not scheduled then state.timer = false self:Refresh() end
end

-- A click on a row: opens the view that resolves it. Returns true when it did not raise.
function Actions:Open(row)
	if type(row) ~= "table" or type(row.open) ~= "function" then return false end
	local ok, err = pcall(row.open)
	if not ok then record(row.provider, err) end
	return ok
end

-- The Done button of a local reminder. Returns false for a row that cannot be closed by hand.
function Actions:Dismiss(row)
	if type(row) ~= "table" or type(row.dismiss) ~= "function" then return false end
	local ok, err = pcall(row.dismiss)
	if not ok then record(row.provider, err) end
	self:Refresh()
	return ok
end

-- The quick action of a row (issue #490). The action is the page's: it checks who may do it and asks what it asks.
-- Returns "armed" when it waits for a second press, true when it was done, false else; the list is read again after it.
function Actions:Quick(row)
	local q = type(row) == "table" and row.quick or nil
	if not q then return false end
	local ok, result = pcall(q.press)
	if not ok then
		record(row.provider, result)
		result = false
	end
	if result ~= "armed" then self:Refresh() end
	return result
end

-- Whether the quick action of a row waits for its second press.
function Actions:Armed(row)
	local q = type(row) == "table" and row.quick or nil
	if not (q and q.armed) then return false end
	local ok, yes = pcall(q.armed)
	if not ok then record(row.provider, yes) return false end
	return yes == true
end

-- The role or the guild changed: what is listed may not be for this character any more, so it goes at once and the list
-- is read again after the burst, when the other modules have dropped what they held of the old role or guild.
function Actions:Reset()
	state.epoch, state.timer = state.epoch + 1, false
	local had = state.print ~= nil and state.print ~= ""
	state.rows, state.print = {}, ""
	if had and ns.Bus then ns.Bus:Emit("ACTIONS_CHANGED") end
	self:Start()
	self:Changed()
end

function Actions:Start()
	if state.ticker or not Actions.Enabled() or not compat() then return end
	state.ticker = compat().NewTicker(Actions.TICK, refreshPaced)
end

-- Ids and counts only: never a name or a title.
function Actions:DebugLines()
	local ids = {}
	for _, def in ipairs(self:Providers()) do ids[#ids + 1] = def.id end
	local lines = { ("Actions: %d row(s), %d to do, providers: %s, %d error(s)"):format(#(state.rows or {}), self:Count(),
		#ids > 0 and concat(ids, ", ") or "none", self.errorCount) }
	local slow = {}
	for _, def in pairs(self.providers) do if (def.slowest or 0) > 0 then slow[#slow + 1] = def end end
	sort(slow, function(a, b)
		if a.slowest ~= b.slowest then return a.slowest > b.slowest end
		return a.id < b.id
	end)
	for i = 1, math.min(#slow, Actions.SLOWEST) do slow[i] = ("%s %.1f ms"):format(slow[i].id, slow[i].slowest) end
	lines[2] = ("  slowest read of a provider, in all its slices: %s; read again because of a change meanwhile %d, whole after %d tries %d"):format(
		#slow > 0 and concat(slow, ", ", 1, math.min(#slow, Actions.SLOWEST)) or "none measured", state.reread, Actions.PASSES, state.whole)
	for _, e in ipairs(self.errors) do lines[#lines + 1] = ("  error in %s: %s"):format(e.id, e.message) end
	return lines
end

if ns.addon then
	ns.addon.Actions = Actions
	if ns.addon.AddDebugSection then
		-- the section exists only while the switch is on (Core/Features.lua)
		if ns.OnEnable then
			ns.OnEnable(function()
				if Actions.Enabled() then ns.addon:AddDebugSection("Actions", function() return Actions:DebugLines() end) end
			end)
		end
	end
	if ns.Bus then
		local function reset() Actions:Reset() end
		ns.Bus:On("ROLE_CHANGED", reset)
		ns.Bus:On("GUILD_CHANGED", reset)
	end
	if ns.OnEnable then ns.OnEnable(function() Actions:Start() Actions:Changed() end) end
end
