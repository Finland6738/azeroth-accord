-- SideBySide: both sync engines at once, and where they differ (M31.3, SPEC-29 §11.5). Lua 5.1. Only in a development copy whose vault file
-- says AzerothAccordVaultDB.run = "side"; otherwise nothing here runs. It goes when M25 goes (M31.5).
--
-- Today's sync (M25) decides everything. The new engine (Engine/Live.lua) runs beside it, hears the other test clients on its own prefixes
-- and computes; the modules never see it. Its data of the guild are in a table of their own (Live.Named), never good for the real change-over.
--
--   Rules     the rules of the modules for that engine: the same as Store.SETS, without those that do something (a notice of a lost
--             text, the arrival of a bid, the hourly counters, what waits), and a store that answers with the engine's records. A module
--             that asks ns.Store by itself still gets today's record
--   mirror    what this character writes in M25 is written into the engine too. Once in a login also what the engine lacks of it: from the
--             second login on, that is counted ("written again"), because it may be a loss
--   compare   every half hour, a few records in each frame: what the two would show, record by record. Each is one of:
--               same      the same content by the same author; not there, deleted and ended are the same
--               way       the newer of the two is younger than WINDOW
--               noengine  no key speaks for its author: they do not run the new engine
--               away      since it was written their client was not here WINDOW seconds together with this one
--               page      M25 is behind, and has not asked for this set: its page was not opened (SPEC-28 SYN-22), or it keeps only some copies
--               diff      really different: only in the `old`, only in the `new`, other `content`, other `author`; with the reason, if known
--   days      one row a day in the saved file (AzerothAccordVaultDB.side.days): numbers and labels, never a name, a GUID, an id or a content
--
-- The texts are in English only, as those of Core/Measure.lua, which has the command: /accord measure side [on | off | forget].
local ADDON_NAME, ns = ...
ns = ns or {}
local Side = {}
ns.SideBySide, ns.modules = Side, ns.modules or {}
ns.modules.SideBySide = Side

local type, pairs, ipairs, next, pcall = type, pairs, ipairs, next, pcall
local floor, max, min, huge, sort, concat = math.floor, math.max, math.min, math.huge, table.sort, table.concat
local Eng = ns.Engine
local Live = Eng and Eng.Live
local live = Live and Live.state or {}

Side.WINDOW = 1200            -- seconds: what is younger is on its way
Side.FIRST, Side.EVERY = 600, 1800   -- seconds after the first data, and between two comparisons
Side.PRESENCE = 30            -- seconds between two looks at who is here
Side.DAYS, Side.KEEP = 7, 14  -- the days of the trial, the days kept
Side.SHOWN = 60               -- differences told in the chat
Side.STUCK = 900              -- seconds: a job not heard of for so long was lost
local HEAD = { id = true, author = true, rev = true, time = true }
local KINDS = { "old", "new", "content", "author" }
local WORDS = { old = "only in the old one", new = "only in the new one", content = "other content", author = "other author" }

local queue, refused, runs = {}, {}, {}   -- what waits for the mirror; why the engine refused; since when a character is here
local mine = {}                           -- of this session: swept, compareAt, presenceAt, readyAt, purged, busy
Side.list = {}                            -- the differences of the last comparison

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function say(text) if ns.addon then ns.addon:Print(text) end end
local function me() return compat().Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
function Side.On() return live.side == true and live.session ~= nil end

---------------------------------------------------------------------------------------------------------------------
-- What the engine gets in place of Store.SETS and ns.Store
---------------------------------------------------------------------------------------------------------------------
Side.ASIDE = { "replaced", "arrived", "rate", "wait", "admit" }   -- they tell, count or delete: M25 does it
function Side.Rules()
	local defs = {}
	for set, def in pairs(ns.Store.SETS) do
		local out = {}
		for k, v in pairs(def) do out[k] = v end
		for _, k in ipairs(Side.ASIDE) do out[k] = nil end
		defs[set] = out
	end
	local store = setmetatable({}, { __index = ns.Store })
	function store.Records(_, set)
		if ns.Store.SETS[set] and ns.Store.SETS[set].volatile then return ns.Store:Records(set) end
		return live.facade and live.facade:Records(set) or {}
	end
	function store.Get(_, set, id)
		if not ns.Store.SETS[set] or id == nil then return nil end
		return store:Records(set)[id]
	end
	return defs, store
end

---------------------------------------------------------------------------------------------------------------------
-- The two sides
---------------------------------------------------------------------------------------------------------------------
-- The records of M25 as they are in its file: Store:Records would make a table for a set that has none.
local function oldSets()
	local key = ns.GuildKey and ns.GuildKey:Current()
	if not key or not live.guild or key ~= live.session.name then return nil end
	local db = ns.Config and ns.Config.db and ns.Config.db.account
	local data = type(db) == "table" and type(db.guilds) == "table" and db.guilds[key]
	return type(data) == "table" and type(data.store) == "table" and type(data.store.sets) == "table" and data.store.sets or {}
end
local function compared(set)
	local def = ns.Store.SETS[set]
	return def ~= nil and not def.volatile and Eng.Sets.Get(set) ~= nil and ns.Store.IsActive(set)
end
-- Can the engine be asked and written now?
local function ready() return Side.On() and live.ready and live.facade ~= nil and not demo() and oldSets() ~= nil end

-- Deleted and ended are like not there.
local function shown(def, rec)
	if type(rec) ~= "table" or rec.del then return nil end
	if def.expires then
		local ok, over = pcall(def.expires, rec, now())
		if ok and over then return nil end
	end
	return rec
end

local function equal(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
-- The names of the fields that differ, in order; nil for the same content.
local function fields(a, b)
	local out = {}
	for k, v in pairs(a) do if not HEAD[k] and not equal(v, b[k]) then out[#out + 1] = tostring(k) end end
	for k in pairs(b) do if not HEAD[k] and a[k] == nil then out[#out + 1] = tostring(k) end end
	sort(out)
	return #out > 0 and out or nil
end

-- The saved table of the trial: { days = { row }, cut = { [GUID] = true } }: whose changes were not all written at their last logout.
function Side.DB(create)
	local db = Eng.Vault.DB(create)
	if not db then return nil end
	if type(db.side) ~= "table" then
		if not create then return nil end
		db.side = {}
	end
	db.side.days, db.side.cut = type(db.side.days) == "table" and db.side.days or {}, type(db.side.cut) == "table" and db.side.cut or {}
	return db.side
end
local function row()
	local days, day = Side.DB(true).days, Eng.Revision.Day(now())
	local last = days[#days]
	if not last or last.day ~= day then
		last = { day = day, n = 0, most = 0, again = 0, late = 0, refused = 0, worst = 0, tool = 0, kb = 0, wait = 0 }
		days[#days + 1] = last
		while days[1].day <= day - Side.KEEP do table.remove(days, 1) end
	end
	return last
end
-- The days with a comparison: a day without one shows nothing.
local function trialDay()
	local n, side = 0, Side.DB(false)
	for _, r in ipairs(side and side.days or {}) do if r.n > 0 then n = n + 1 end end
	return n
end

local function work(fn)
	if mine.busy and compat().Now() - mine.busy < Side.STUCK then return false end
	mine.busy = compat().Now()
	local facade = live.facade
	ns.Executor:Run("receive", "side by side", function(yield)
		fn(facade, function()   -- false: the guild changed, or the engine stopped
			mine.busy = compat().Now()
			yield()
			return live.facade == facade and ready()
		end)
		mine.busy = nil
	end, { onDrop = function() mine.busy = nil end })
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The mirror
---------------------------------------------------------------------------------------------------------------------
-- One record of this character as M25 holds it, written into the engine. True when nothing of it waits any more.
local function write(set, id)
	local sets, facade = oldSets(), live.facade
	local rec = sets and sets[set] and sets[set][id]
	if not sets or not facade then return false end
	if type(rec) ~= "table" or rec.author ~= me() or not compared(set) then return true end
	local held = facade:Get(set, id)
	if rec.del and (not held or held.del) or held and not rec.del and not held.del and held.author == rec.author and not fields(rec, held) then return true end
	local done, why = facade:Put(set, id, rec)
	if not done and (why == "player" or why == "guild" or why == "key") then return false end   -- no key or no guild yet: later
	if not done then row().refused = row().refused + 1 end
	refused[set .. "\0" .. id] = not done and tostring(why) or nil
	return true, done ~= nil
end

local function canWrite() return live.facade ~= nil and live.node ~= nil and live.node.writer ~= nil and not demo() and oldSets() ~= nil end

function Side.Mirror()
	if next(queue) == nil or not (ready() and canWrite()) then return false end
	return work(function(_, go)
		local todo = {}   -- each one leaves the queue when it is written: a logout in between finds the others there
		for key in pairs(queue) do todo[#todo + 1] = key end
		for _, key in ipairs(todo) do
			local x = queue[key]
			if x and write(x[1], x[2]) then queue[key] = nil end
			if not go() then return end
		end
	end)
end

-- Once in a login: what this character wrote and the engine does not have, or has older.
function Side.Sweep()
	if mine.swept == live.g or not (ready() and canWrite()) then return false end
	local guid, g, side = me(), live.g, Side.DB(true)
	return work(function(facade, go)
		local todo = {}
		for set, records in pairs(oldSets()) do
			if compared(set) and type(records) == "table" then
				for id, rec in pairs(records) do
					if type(rec) == "table" and rec.author == guid and not queue[set .. "\0" .. id] then todo[#todo + 1] = { set, id } end
				end
			end
		end
		g.mirrored = g.mirrored or {}
		local count = g.mirrored[guid] and (side.cut[guid] and "late" or "again") or nil
		for _, x in ipairs(todo) do
			local rec = (oldSets()[x[1]] or {})[x[2]]
			local held = facade:Get(x[1], x[2])
			if shown(ns.Store.SETS[x[1]], rec) and (not held or held.time < rec.time) then
				local ok, new = write(x[1], x[2])
				if not ok then return end
				if new and count then row()[count] = row()[count] + 1 end
			end
			if not go() then return end
		end
		g.mirrored[guid], side.cut[guid], mine.swept = true, nil, g
	end)
end

function Side.Changed(set, id, origin)
	if not Side.On() or origin == "remote" or demo() or not compared(set) then return end
	queue[set .. "\0" .. tostring(id)] = { set, id }
	if mine.leaving then Side.Leave() end
end
-- The logout: what waits is written now; what cannot be is marked, so that the next login does not call it a loss.
function Side.Leave()
	if not Side.On() then return end
	mine.leaving = true
	for key, x in pairs(queue) do if canWrite() and write(x[1], x[2]) then queue[key] = nil end end
	if next(queue) and me() then Side.DB(true).cut[me()] = true end
end

---------------------------------------------------------------------------------------------------------------------
-- Who was here
---------------------------------------------------------------------------------------------------------------------
-- g.met[GUID] = t: what this character wrote up to t had WINDOW seconds, with both clients here, to come. Inside an instance, on a flight and
-- in a vehicle the sync rests: the time begins again.
function Side.Presence()
	if not live.node or not live.g then return end
	if live.node:IsAway() then runs = {} return end
	local t, clock, here = now(), compat().Now(), {}
	live.g.met = live.g.met or {}
	for name, at in pairs(live.here or {}) do
		local member = ns.Store:Member(name)
		if member and member.guid and member.online ~= false then
			local guid, last = member.guid, t - (clock - at)
			here[guid] = runs[guid] or last
			if last - here[guid] >= Side.WINDOW then live.g.met[guid] = max(live.g.met[guid] or 0, last - Side.WINDOW) end
		end
	end
	runs = here
end

-- Up to when the records of a character should be here: any character of the same key counts, its client has them all. Huge for this
-- computer's own; nil: no key speaks for it.
local function reach(guid)
	local node, best = live.node, nil
	if guid == me() then return huge end
	for writer, w in pairs(node.authority.writers) do
		if w.chars[guid] or node.authority:Confirmed(writer, guid) then
			if node.writer and writer == node.writer.key.writer then return huge end
			best = best or 0
			for c in pairs(w.chars) do best = max(best, live.g.met[c] or 0) end
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- The comparison
---------------------------------------------------------------------------------------------------------------------
-- What one record is: "same", nil (nowhere), a label of the head of this file, or "diff", its kind, the reason and the fields.
function Side.Classify(set, id, was, is, who)
	local def, t = ns.Store.SETS[set], now()
	who = who or reach
	local a, b = shown(def, was), shown(def, is)
	if not a and not b then return nil end
	local kind, names = not b and "old" or not a and "new" or nil, nil
	if not kind then
		names = fields(a, b)
		kind = names and "content" or a.author ~= b.author and "author" or nil
		if not kind then return "same" end
	end
	local newest = (type(is) ~= "table" or type(was) == "table" and (was.time or 0) > (is.time or 0)) and was or is
	local time = newest.time or 0
	if t - time < Side.WINDOW then return "way" end
	local till = who(newest.author)
	if not till or type(was) == "table" and not who(was.author) then return "noengine" end
	-- the officers' data have an exchange of their own, which waits for no page
	local paged = not def.officerTool and type(is) == "table" and not is.restricted and ns.Sync and not ns.Sync.Wanted(set)
	if newest == is and (def.admit or paged) then return "page" end
	if till < time then return "away" end
	local why, state = refused[set .. "\0" .. id], live.facade:State(set, id)
	why = why and "the engine refused it: " .. why or state and state.waiting > 0 and "it waits for a right or a key"
		or state and state.missing > 0 and "a version is missing" or state and state.conflict and "two versions to choose from"
		or newest == is and "the old sync is behind" or "the new engine is behind"
	return "diff", kind, why, names
end

local function worst()
	local most, label = 0, nil
	for name, s in pairs(ns.Executor:Stats().byLabel) do
		if name:sub(1, 7) == "engine " and s.worst > most then most, label = s.worst, name end
	end
	local own = ns.Executor:Stats().byLabel["side by side"]
	return most, label, own and own.worst or 0
end

-- The size of the trial's table, a piece at a time: all of it in one frame would be the slowest step of the day.
local function size(g, go)
	local bytes = 0
	for _, part in pairs(g) do
		if type(part) == "table" then
			local keys = {}
			for k in pairs(part) do keys[#keys + 1] = k end
			for _, k in ipairs(keys) do
				bytes = bytes + ns.Config.EstimateSize(k) + ns.Config.EstimateSize(part[k]) + 4
				if not go() then return nil end
			end
		end
	end
	return bytes
end

-- Compares everything. `done(row)` at the end. Returns false when it cannot begin now.
function Side.Compare(done)
	if not ready() then return false end
	return work(function(facade, go)
		Side.Presence()
		local out = { same = 0, way = 0, noengine = 0, away = 0, page = 0, diff = 0, kinds = {}, whys = {}, sets = {} }
		local list, known = {}, {}
		local function who(guid)   -- one answer for each author
			if known[guid] == nil then known[guid] = reach(guid) or false end
			return known[guid]
		end
		for set in pairs(ns.Store.SETS) do
			if compared(set) then
				local todo, seen = {}, {}
				for id in pairs(oldSets()[set] or {}) do todo[#todo + 1], seen[id] = id, true end
				for id in pairs(facade:Records(set)) do if not seen[id] then todo[#todo + 1] = id end end
				for _, id in ipairs(todo) do
					local label, kind, why, names = Side.Classify(set, id, (oldSets()[set] or {})[id], facade:Get(set, id), who)
					if label then out[label] = out[label] + 1 end
					if label == "diff" then
						out.kinds[kind], out.whys[why], out.sets[set] = (out.kinds[kind] or 0) + 1, (out.whys[why] or 0) + 1, (out.sets[set] or 0) + 1
						list[#list + 1] = { set = set, id = id, kind = kind, why = why, fields = names }
					end
					if not go() then return end
				end
			end
		end
		local bytes = size(live.g, go)
		if not bytes then return end
		sort(list, function(a, b) if a.set ~= b.set then return a.set < b.set end return a.id < b.id end)
		Side.list = list
		local r = row()
		local first = r.n == 0
		r.n, r.last, r.most, r.kb = r.n + 1, out, max(r.most, out.diff), floor(bytes / 1024 + 0.5)
		local step, label, tool = worst()
		if step > r.worst then r.worst, r.label = floor(step * 10 + 0.5) / 10, label end
		r.tool = max(r.tool, floor(tool * 10 + 0.5) / 10)
		mine.compareAt = compat().Now() + Side.EVERY
		if first then say("side by side, " .. Side.DayText() .. ": " .. Side.Summary(out)) end
		if done then done(r) end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------------------------------------------------
function Side.DayText() return ("day %d of %d"):format(trialDay(), Side.DAYS) end

function Side.Summary(c)
	return ("%d the same, %d on the way, %d by an author without the new engine, %d by an author who was away, %d of a page not opened, %d really different"):format(
		c.same, c.way, c.noengine, c.away, c.page, c.diff)
end

-- { label = n } as "label n, label n", the most first. `allowed(label)`: nil for all.
local function counts(t, words, allowed)
	local list, hidden = {}, 0
	for k, n in pairs(t or {}) do if allowed and not allowed(k) then hidden = hidden + n else list[#list + 1] = { words and words[k] or k, n } end end
	sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
	for i, x in ipairs(list) do list[i] = x[1] .. " " .. x[2] end
	if hidden > 0 then list[#list + 1] = "other " .. hidden end
	return concat(list, ", ")
end

-- For /accord debug: numbers and labels only; a member is not told the names of the officers' sets. False while the mode is off.
function Side.DebugLines()
	if not Side.On() then return false end
	local node = live.node
	local officer = node ~= nil and node:IsOfficer()
	local function allowed(set) local def = Eng.Sets.Get(set) return officer or def ~= nil and def.shelf ~= "officer" end
	local state = live.foreign and "stopped: this file belongs to another player" or not live.node and "the guild's file is not open yet"
		or not live.node.writer and "no key yet" or not live.ready and "the first data are not ready yet" or "running"
	local out = { ("both engines run, today's sync decides; %s (days with a comparison); the new one: %s"):format(Side.DayText(), state) }
	local side = Side.DB(false)
	for _, r in ipairs(side and side.days or {}) do
		local name = type(date) == "function" and date("!%Y-%m-%d", r.day * 86400) or tostring(r.day)
		out[#out + 1] = ("%s: %d comparison(s)%s"):format(name, r.n, r.last and "; the last one: " .. Side.Summary(r.last) .. "; most of the day " .. r.most or "")
		if r.last and r.last.diff > 0 then
			out[#out + 1] = "  different: " .. counts(r.last.kinds, WORDS) .. "; why: " .. counts(r.last.whys) .. "; sets: " .. counts(r.last.sets, nil, allowed)
		end
		out[#out + 1] = ("  written again at login %d (after a cut logout %d), refused %d; slowest step of the engine %.1f ms%s, of the comparison %.1f ms; file %d KB; first data %.0f s after the login at most"):format(
			r.again, r.late, r.refused, r.worst, r.label and " (" .. r.label .. ")" or "", r.tool, r.kb, r.wait)
	end
	return out
end

-- On the own screen only: each difference, with its id.
function Side.Print(r)
	say("side by side, " .. Side.DayText() .. ": " .. Side.Summary(r.last))
	for i = 1, min(#Side.list, Side.SHOWN) do
		local x = Side.list[i]
		say(("  %s %s: %s%s; %s"):format(x.set, x.id, WORDS[x.kind], x.fields and " (" .. concat(x.fields, ", ") .. ")" or "", x.why))
	end
	if #Side.list > Side.SHOWN then say(("  and %d more"):format(#Side.list - Side.SHOWN)) end
end

-- /accord measure side [on | off | forget]
function Side.Command(word)
	if not (ns.Config and ns.Config.DEV and Live) then return say("side by side: only in a development copy.") end
	local db, why = Eng.Vault.DB(word == "on")
	if why == "newer" then return say("side by side: the file of the new engine was written by a newer Accord.") end
	if word == "on" then
		db.run = "side"
		return say("side by side: on from the next /reload. Today's sync goes on deciding; type /reload now.")
	elseif word == "off" then
		if db and db.run == "on" then return say("side by side: this copy runs the new engine alone (run = \"on\"), not side by side.") end
		if db then db.run = nil end
		return say("side by side: off from the next /reload; the new engine then runs alone, as in every copy since v0.31.0. The days and the trial data stay; /accord measure side forget deletes them.")
	elseif word == "forget" then
		if Side.On() then return say("side by side: switch it off first (/accord measure side off, then /reload).") end
		local n = 0
		for key in pairs(db and db.guilds or {}) do if key:sub(-#Live.SIDE) == Live.SIDE then db.guilds[key] = nil n = n + 1 end end
		if db then db.side = nil end
		return say(("side by side: the trial data of %d guild(s) and the days are deleted. The guild's data are not touched."):format(n))
	end
	if not Side.On() then
		return say(db and db.run == "side" and "side by side: it starts at the next /reload." or "side by side: off. /accord measure side on switches it on.")
	end
	if not ready() then return say("side by side: " .. Side.DebugLines()[1] .. ". Try again in some minutes.") end
	if not Side.Compare(Side.Print) then return say("side by side: it is at work already. Try again in a moment.") end
	if mine.busy then say("side by side: comparing, a little in each frame (it waits for the end of a fight or an instance).") end
end

---------------------------------------------------------------------------------------------------------------------
-- Time
---------------------------------------------------------------------------------------------------------------------
local function tick()
	if not Side.On() or demo() then return end
	local t = compat().Now()
	if t >= (mine.presenceAt or 0) then mine.presenceAt = t + Side.PRESENCE Side.Presence() end
	if not ready() then return end
	if mine.ready ~= live.facade then
		mine.ready, mine.compareAt = live.facade, t + Side.FIRST
		row().wait = max(row().wait, floor(live.readyAfter or 0))
	end
	if mine.purged then   -- M25 deleted the officers' data (OFF-10): the engine too, as soon as its own roster says the same
		local rank = live.facade:Rank()
		if rank then mine.purged = nil end
		if rank == "member" and live.facade:HasOfficers() then live.facade:Demoted() end
	end
	if mine.busy and t - mine.busy < Side.STUCK then return end
	if mine.swept ~= live.g and Side.Sweep() then return end
	if next(queue) and Side.Mirror() then return end
	if t >= (mine.compareAt or 0) then Side.Compare() end
end

if ns.addon then
	ns.addon.SideBySide = Side
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Side by side", function() return Side.DebugLines() end) end
end
if ns.OnEnable then
	ns.OnEnable(function()   -- after that of Engine/Live.lua
		if not Side.On() then return end
		ns.Bus:On("STORE_CHANGED", Side.Changed)
		ns.Bus:On("OFFICER_PURGED", function() mine.purged = true end)
		local frame = CreateFrame("Frame")
		frame:RegisterEvent("PLAYER_LOGOUT")
		frame:SetScript("OnEvent", Side.Leave)
		ns.Compat.NewTicker(1, tick)
	end)
end
