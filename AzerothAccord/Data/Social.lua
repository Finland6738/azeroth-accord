-- Social: the social breadth index (SPEC-07 §3.2, SOC-04..SOC-06; ADR 0008). Lua 5.1.
--
-- From the co-play records (Data/CoPlay.lua: minutes per pair of characters and realm day, one record per observer), for
-- the last WINDOW_DAYS days:
--   1. per day and pair of characters, the minutes that count (CoPlay.Counted, SPEC-33: what a second account confirms,
--      never the sum of the observers);
--   2. characters become accounts (Accounts:AccountKey: the proved characters of an account, ADR 0006; a hint from a note
--      merges nothing); a pair inside one account (two of its characters in one group) is left out; minutes are summed over
--      the days and over the characters: m[a][b] = minutes account a played with account b;
--   3. for each account a: M = Σ_b m_ab (minutes with guildmates, counted per partner: an hour with four guildmates counts
--      four hours), p_b = m_ab / M, effective partners N = exp(-Σ p_b ln p_b), distinct partners, the top five shares;
--   4. A = the accounts with at least ACTIVE_MINUTES in the window; index = min(100, round(100 · N / (A − 1))), only for an
--      account with at least ENOUGH_MINUTES (5 hours, SOC-04: below that the index is "not enough data") and A ≥ 2.
-- SOC-06: computed locally, at most once every MIN_INTERVAL seconds unless asked again, as a job of the executor
-- (Core/Executor.lua, SPEC-28 §8): in slices under its time cap and never in a fight, so a big guild never freezes the
-- client. The result also keeps the account graph (m) for the group map and the suggestions.
-- Bus: SOCIAL_UPDATED() when a computation ended.
local ADDON_NAME, ns = ...
ns = ns or {}
local Social = {}
ns.Social, ns.modules = Social, ns.modules or {}
ns.modules.Social = Social

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, exp, log, min = math.floor, math.exp, math.log, math.min
local sort = table.sort

Social.AUTO = true                -- the offline tests switch the automatic start off (Tests/lib/harness.lua)
Social.WINDOW_DAYS = 30
Social.ACTIVE_MINUTES = 60        -- an account counts in A with at least this many minutes in the window
Social.ENOUGH_MINUTES = 300       -- SOC-04: 5 hours
Social.MIN_INTERVAL = 600         -- SOC-06: at most once every 10 minutes
Social.STEP = 40                  -- accounts between two looks at the time left (records and pairs: CoPlay.STEP_PAIRS)
Social.TOP = 5                    -- SOC-05
Social.START_DELAY = 90           -- seconds after login before the first computation

local function compat() return ns.Compat end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

---------------------------------------------------------------------------------------------------------------------
-- Pure helpers
---------------------------------------------------------------------------------------------------------------------
-- Days since 1970-01-01 of a civil date, and back (proleptic Gregorian; Howard Hinnant's algorithm).
local function daysFromCivil(y, m, d)
	if m <= 2 then y = y - 1 end
	local era = floor(y / 400)
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

local function civilFromDays(z)
	z = z + 719468
	local era = floor(z / 146097)
	local doe = z - era * 146097
	local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
	local mp = floor((5 * doy + 2) / 153)
	local d = doy - floor((153 * mp + 2) / 5) + 1
	local m = mp < 10 and mp + 3 or mp - 9
	if m <= 2 then y = y + 1 end
	return y, m, d
end

-- The day number YYYYMMDD that is `offset` days from `day` (YYYYMMDD).
function Social.AddDays(day, offset)
	local y, m, d = floor(day / 10000), floor(day / 100) % 100, day % 100
	local y2, m2, d2 = civilFromDays(daysFromCivil(y, m, d) + offset)
	return y2 * 10000 + m2 * 100 + d2
end

-- How many days from `a` to `b` (both YYYYMMDD): 0 for the same day, 1 for the next one (Played with, M19.9).
function Social.DaysBetween(a, b)
	local function n(day) return daysFromCivil(floor(day / 10000), floor(day / 100) % 100, day % 100) end
	return n(b) - n(a)
end

-- The first day of the window that ends with `today` (both included).
function Social.CutoffDay(today)
	return Social.AddDays(today, -(Social.WINDOW_DAYS - 1))
end

-- Effective partners of a { [partner] = minutes } table: N = exp(entropy of the shares), the total minutes M and the
-- number of distinct partners (minutes > 0).
function Social.Effective(minutesByPartner)
	local total, count = 0, 0
	for _, x in pairs(minutesByPartner) do
		if x > 0 then total, count = total + x, count + 1 end
	end
	if total <= 0 then return 0, 0, 0 end
	local h = 0
	for _, x in pairs(minutesByPartner) do
		if x > 0 then
			local p = x / total
			h = h - p * log(p)
		end
	end
	return exp(h), total, count
end

-- index = min(100, round(100 · N / (A − 1))), nil when fewer than two accounts are active.
function Social.IndexOf(n, active)
	if type(n) ~= "number" or type(active) ~= "number" or active < 2 then return nil end
	return min(100, floor(100 * n / (active - 1) + 0.5))
end

-- The whole computation. `records`: the co-play records held; `accountOf(guid)` -> account key; `cutoff`: the first day
-- (YYYYMMDD) of the window; `yield`: called between two parts of the computation (the executor's; nil: in one go);
-- `usesAccord(account)`: from the addon census (CoPlay.CensusUsers), nil for none.
-- Returns { accounts = { [key] = { key, minutes, byOne (those of them seen by one player, nil for none), partners,
--           effective, enough, index, top = { { key, minutes, share } } } },
--           graph = { [a] = { [b] = minutes } }, active, cutoff, days }.
-- `skip(guid, day)`: true for minutes that are erased (#886, Data/Departed.lua); nil when there are none.
function Social.Build(records, accountOf, cutoff, yield, skip, usesAccord)
	local step = 0
	local function tick()
		step = step + 1
		if yield and step % Social.STEP == 0 then yield() end
	end
	-- 1. the minutes that count, per day and pair
	local days, single = ns.CoPlay.Counted(records, accountOf, usesAccord, cutoff, nil, yield, skip)
	-- 2. accounts, summed over days and characters
	local keyOf = {}
	local function acc(guid)
		local k = keyOf[guid]
		if k == nil then
			k = accountOf(guid) or guid
			keyOf[guid] = k
		end
		return k
	end
	local graph = {}
	local function add(a, b, minutes)
		local row = graph[a]
		if not row then row = {} graph[a] = row end
		row[b] = (row[b] or 0) + minutes
	end
	local dayCount, summed, alone = 0, 0, {}   -- alone[account]: its minutes seen by one player
	for day, d in pairs(days) do
		dayCount = dayCount + 1
		local one = single[day]
		for pair, minutes in pairs(d) do
			local ga, gb = pair:match("^([^:]+):([^:]+)$")
			local a, b = acc(ga), acc(gb)
			if a ~= b then
				add(a, b, minutes) add(b, a, minutes)
				local n = one[pair]
				if n then alone[a], alone[b] = (alone[a] or 0) + n, (alone[b] or 0) + n end
			end
			summed = summed + 1
			if yield and summed >= ns.CoPlay.STEP_PAIRS then summed = 0 yield() end
		end
	end
	-- 3. per account
	local accounts, active = {}, 0
	for a, partners in pairs(graph) do
		local n, total, count = Social.Effective(partners)
		local list = {}
		for b, minutes in pairs(partners) do list[#list + 1] = { key = b, minutes = minutes } end
		sort(list, function(x, y) if x.minutes ~= y.minutes then return x.minutes > y.minutes end return x.key < y.key end)
		local top = {}
		for i = 1, min(Social.TOP, #list) do
			top[i] = { key = list[i].key, minutes = list[i].minutes, share = list[i].minutes / total }
		end
		accounts[a] = { key = a, minutes = total, byOne = alone[a], partners = count, effective = n, top = top, enough = total >= Social.ENOUGH_MINUTES }
		if total >= Social.ACTIVE_MINUTES then active = active + 1 end
		tick()
	end
	-- 4. the index (A is known only now)
	for _, e in pairs(accounts) do
		if e.enough then e.index = Social.IndexOf(e.effective, active) end
	end
	return { accounts = accounts, graph = graph, active = active, cutoff = cutoff, days = dayCount }
end

---------------------------------------------------------------------------------------------------------------------
-- The module: computation by the executor, results by character
---------------------------------------------------------------------------------------------------------------------
local state
local function resetState()
	state = { result = nil, computedAt = nil, stale = true, job = nil, runs = 0, lastMs = nil }
	Social.state = state
end
resetState()

local function now() return compat().ServerTime() end

local function accountOf(guid)
	return ns.Accounts and ns.Accounts:AccountKey(guid) or guid
end

local function inputs()
	local list = {}
	for _, rec in pairs(ns.Store and ns.Store:Records("coplay") or {}) do list[#list + 1] = rec end
	return list, Social.CutoffDay(compat().ServerDay()), ns.CoPlay.AccordUsers(accountOf)
end

-- Computes now, in one go (tests, /accord debug). Returns the result.
function Social:ComputeNow()
	local records, cutoff, users = inputs()
	local started = debugprofilestop and debugprofilestop() or nil
	local result = Social.Build(records, accountOf, cutoff, nil, ns.Departed and ns.Departed:Skip(), users)
	state.lastMs = started and (debugprofilestop() - started) or nil
	state.result, state.computedAt, state.stale = result, now(), false
	state.runs = state.runs + 1
	emit("SOCIAL_UPDATED")
	return result
end

local function finish(result)
	state.job = nil
	state.result, state.computedAt, state.stale = result, now(), false
	state.runs = state.runs + 1
	emit("SOCIAL_UPDATED")
end

-- True while a computation waits or runs. A job that an error ended (the executor told it) leaves its coroutine dead.
function Social:Computing()
	local co = state.job and state.job.co
	if co and coroutine.status(co) == "dead" then state.job = nil end
	return state.job ~= nil
end

-- Starts a computation, a job of the executor, when the data changed and the last one is older than MIN_INTERVAL (or
-- `force`). Returns "started", "running", "recent" (nothing new or computed less than MIN_INTERVAL ago) or "paused"; with
-- no timer of the client also "done" (computed in this call) or "dropped" (the executor's queue is full).
function Social:Refresh(force)
	if self:Computing() then return "running" end
	if not force and state.result and (not state.stale or now() - (state.computedAt or 0) < Social.MIN_INTERVAL) then
		return "recent"
	end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return "recent" end
	if ns.Perf and ns.Perf.Paused() then return "paused" end   -- no timer of Accord runs: nothing would reach the executor
	local job = {}
	state.job = job
	local function submit()
		if state.job ~= job then return end   -- a change of guild dropped it
		local how = ns.Executor:Run("check", "social index", function(yield)
			job.co = coroutine.running()
			if state.job ~= job then return end
			local records, cutoff, users = inputs()
			local result = Social.Build(records, accountOf, cutoff, yield, ns.Departed and ns.Departed:Skip(), users)
			if state.job == job then finish(result) end
		end, { key = "social.index", instance = true, onDrop = function() state.job = nil end })
		if how == "paused" or how == "dropped" then state.job = nil end
		return how
	end
	-- On the next frame, as the reading always started: never inside the caller (a page being drawn, a change of guild or
	-- an erasure still being told to the modules). With no timer the executor takes it at once, and its frames drive it.
	if compat().After(0, submit) then return "started" end
	local how = submit()
	return (how == "done" or how == "paused" or how == "dropped") and how or "started"
end

-- The last result (nil before the first computation); asks for a new one in the background when it is out of date.
function Social:Result()
	self:Refresh(false)
	return state.result
end

-- The social data of the account of `guid`: { key, minutes, partners, effective, enough, index, top }, or nil when it has
-- no group play in the window (or nothing is computed yet).
function Social:ForGUID(guid)
	local r = state.result
	if not (r and type(guid) == "string") then return nil end
	return r.accounts[accountOf(guid)]
end

-- The index of the account of `guid`, or nil ("not enough data", no data, nothing computed yet, or not visible to this
-- player, SPEC-10 Q3).
function Social:Index(guid)
	if not self:CanSee(guid) then return nil end
	local e = self:ForGUID(guid)
	return e and e.index or nil
end

-- Minutes the account of `a` played with the account of `b` in the window (0 when none).
function Social:MinutesBetween(a, b)
	local r = state.result
	if not r then return 0 end
	local row = r.graph[accountOf(a)]
	return row and row[accountOf(b)] or 0
end

function Social:Active() return state.result and state.result.active or 0 end

---------------------------------------------------------------------------------------------------------------------
-- Who sees what (SPEC-07 SOC-12, SPEC-10 Q3, still OPEN)
---------------------------------------------------------------------------------------------------------------------
-- The proposal of SPEC-10 Q3 until the owner decides: every member sees their OWN index and every like total; the index
-- of the others (card, Social column, the list) and the full group map are for officers and the Guild Master. This is
-- the one place to change when Q3 is answered: "officers" or "everyone".
Social.OTHERS_VISIBLE_TO = "officers"

function Social:CanSeeOthers()
	if Social.OTHERS_VISIBLE_TO == "everyone" then return true end
	return ns.Role ~= nil and ns.Role:IsOfficer()
end

-- true when this player may see the social data of `guid`: their own account always, the others per CanSeeOthers.
function Social:CanSee(guid)
	if type(guid) ~= "string" then return false end
	local me = compat().Player.GUID()
	if me and accountOf(me) == accountOf(guid) then return true end
	return self:CanSeeOthers()
end

-- The roster's Social column shows everybody's index, so it exists only for those who may see the others.
function Social:ColumnVisible() return self:CanSeeOthers() end

function Social:MarkStale() state.stale = true end

function Social:Start()
	if not self.AUTO then return false end
	compat().After(Social.START_DELAY, function() Social:Refresh(false) end)
	return true
end

function Social:DebugLines()
	local r = state.result
	if not r then return { "Social: not computed yet" .. (self:Computing() and " (running)" or "") } end
	local n, enough = 0, 0
	for _, e in pairs(r.accounts) do
		n = n + 1
		if e.enough then enough = enough + 1 end
	end
	return {
		("Social: %d account(s) with group play in %d day(s), %d active, %d with enough data; computed %s ago%s%s"):format(
			n, r.days, r.active, enough, tostring(now() - (state.computedAt or now())) .. " s",
			state.lastMs and (", " .. floor(state.lastMs) .. " ms") or "", state.stale and ", data changed since" or ""),
	}
end

if ns.addon then
	ns.addon.Social = Social
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Social", function() return Social:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set)   -- "addons": who uses Accord decides what counts (SPEC-33)
			if set == "coplay" or set == "accounts" or set == "contacts" or set == "addons" then state.stale = true end
		end)
		ns.Bus:On("REPUTATION_ERASED", function()   -- #886: what is shown is worked out again at once
			if state.result or state.job then
				state.job, state.stale = nil, true
				Social:Refresh(true)
			end
		end)
		ns.Bus:On("ROLE_CHANGED", function() emit("SOCIAL_UPDATED") end)   -- what this player may see changed
		ns.Bus:On("GUILD_CHANGED", function(key)
			resetState()
			if key then Social:Start() end
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Social:Start() end) end
end
