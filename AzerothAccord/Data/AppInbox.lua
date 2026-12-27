-- AppInbox: the officers' copies of the applications and the blocked players (M22.1; SPEC-25 §15.4-§15.6, APP-02..APP-08;
-- ADR 0038; SPEC-10 Q224-Q229). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Data/Inbox.lua and Data/Decisions.lua), same owner, GPL-3.0 (ADR 0018): one record per
-- application, the final states that never move, the closing cases. Its InboxSync (Net/InboxSync.lua) becomes two officer
-- tools of Accord's sync: the sets `gapp` and `gblock` with their own summary kind `ap` (Net/Sync.lua, the field `ap` of
-- OHELLO), so the copies of every GM and officer stay in step over officer chat exactly like the other officer tools.
--
--   gapp    id = the application's id; { who, ac?, c, lv, ro?, il?, lg?, dy?, t0?, t1?, m, at, st, su, y? }. st is one of
--           received | accepted | declined | withdrawn | notaccepted; an open one past Applications.EXPIRY counts as
--           expired on every client without a write. A final record never opens again (`transition` "locked").
--   gblock  id = "b:" .. Applications.FormKey(who); { who, ac? } or { del = true } after Unblock. The record's author and
--           time say who blocked the player and when. No expiry: it lasts until Unblock (owner's decision 10).
--
--   AppInbox:Receive(app, who)   an application (Applications.CleanFields made it safe) from `who`: the answer to send
--                                ("received", the state held for a known id, "notaccepted" for a blocked player,
--                                "refused" with the reason "dup" | "wait" | "never" | "closed").
--   AppInbox:Withdraw(id, who), AppInbox:Decide(id, "declined" | "accepted", why)
--   AppInbox:Block(who, ac), AppInbox:Unblock(who), AppInbox:IsBlocked(who, ac), AppInbox:Blocks()
--   AppInbox:Get(id), AppInbox:List(), AppInbox:Sweep() (the closing cases: joined, profile switched off)
-- Only the GM and the officers write or hold them (Store `officerTool`, `restricted`, `authority`): a member's client
-- refuses them. Bus: APPINBOX_CHANGED(id, state) after a local change; Store's STORE_CHANGED for every record.
local ADDON_NAME, ns = ...
ns = ns or {}
local I = {}
ns.AppInbox, ns.modules = I, ns.modules or {}
ns.modules.AppInbox = I

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local floor = math.floor

I.SET, I.BLOCKS = "gapp", "gblock"
I.GROUPS = 8                 -- the groups of `gapp` in the summary `ap` (a hash of the id)
I.MAX_OPEN = 200             -- open applications a guild holds; more are refused as "closed" (busy)
I.FORGET = 60 * 86400        -- a withdrawn, accepted or not-accepted record, or a decline because the profile was
                             -- switched off, goes this long after its last change; a decline and an expiry stay (APP-04)
I.CLOSE_WAIT = { 20, 90 }    -- seconds: another officer's block closes the applications held here after this wait
I.STATES = { received = true, accepted = true, declined = true, withdrawn = true, notaccepted = true }
I.FINAL = { accepted = true, declined = true, withdrawn = true, notaccepted = true }

local function A() return ns.Applications end
local function store() return ns.Store end
local function compat() return ns.Compat end
local function serverNow() return compat().ServerTime() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function I.Enabled() return ns.Features ~= nil and ns.Features.On("applications") end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() end

---------------------------------------------------------------------------------------------------------------------
-- The records (Store hooks)
---------------------------------------------------------------------------------------------------------------------
local isInt = function(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and (hi == nil or v <= hi) end

ns.Store.Define("gapp", {   -- the officers' copies of the guild applications (M22.1, SPEC-25 §15.4): id = the
	-- application's id, { who, ac, c, lv, ro, il, lg, dy, t0, t1, m, at, st, su, y }
	feature = "applications",                  -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 1536,                           -- a message of 300 accented characters and every field (measured, §15.6)
	officerTool = true,                        -- OFF-01..OFF-09: officers only, on OFFICER once the channel is proven
	restricted = function() return true end,
	authority = function() return true end,
	authorAny = true,                          -- a decision stays valid after its officer was demoted
	owner = function(rec) return I.ValidRecord(rec) end,
	transition = function(held, rec) return I.Transition(held, rec) end,   -- a closed one never opens: "locked"
	expires = function(rec, t) return I.Expired(rec, t) end,
})

-- A `gapp` record of the store: the application's fields made safe again, a known state and times.
function I.ValidRecord(rec)
	local Ap = A()
	if type(rec) ~= "table" or not Ap or not Ap.IsId(rec.id) then return false end
	if not Ap.IsName(rec.who) or not I.STATES[rec.st] or not isInt(rec.su, 0) then return false end
	if rec.y ~= nil and not Ap.WHY[rec.y] then return false end
	if rec.ac ~= nil and not Ap.IsToken(rec.ac) then return false end
	local clean = Ap.CleanFields(rec)
	if not clean then return false end
	for _, f in ipairs(Ap.WIRE) do
		if f ~= "ac" and clean[f] ~= rec[f] then return false end
	end
	return true
end

ns.Store.Define("gblock", {   -- the players the officers blocked (M22.1, SPEC-25 §15.4): id = "b:<form key>",
	-- { who, ac } or { del = true } after Unblock; no expiry until Unblock (owner's decision 10)
	feature = "applications",
	maxBytes = 256,
	officerTool = true,
	restricted = function() return true end,
	authority = function() return true end,
	authorAny = true,
	owner = function(rec) return I.ValidBlock(rec) end,
})

-- A `gblock` record: "b:<form key>" with the name, or a deletion.
function I.ValidBlock(rec)
	local Ap = A()
	if type(rec) ~= "table" or not Ap or type(rec.id) ~= "string" then return false end
	if rec.del == true then return rec.id:find("^b:") ~= nil end
	if not Ap.IsName(rec.who) or rec.id ~= "b:" .. Ap.FormKey(rec.who) then return false end
	return rec.ac == nil or Ap.IsToken(rec.ac)
end

function I.Group(rec)
	local H = ns.Hash
	return "gapp:" .. ((H and H.Fast(tostring(rec.id)) or 0) % I.GROUPS)
end

-- A final record never opens again, and a final state never changes into another one (the first decision wins on
-- every client: Store keeps the higher rev, and a later write of another officer on a closed record is refused).
function I.Transition(held, rec)
	if type(held) ~= "table" or store().Compare(rec, held) <= 0 then return true end
	if I.FINAL[held.st] and rec.st ~= held.st then return false, "locked" end
	return true
end

-- Retention: a decline (not because of the profile) stays for ever (APP-04): only an officer writes one. An open record
-- goes FORGET seconds after its expiry (review APP-03: applications nobody answered would grow the table for ever; the
-- applicant's own copy still says "never", SPEC-10 Q260); the others FORGET seconds after their last change; an Unblock
-- 60 days after it (Store's rule for deletions).
function I.Expired(rec, t)
	if type(rec) ~= "table" or rec.del then return false end
	if rec.st == "declined" and rec.y ~= "closed" then return false end
	if not I.FINAL[rec.st] then
		local Ap = A()
		return type(rec.at) == "number" and Ap ~= nil and rec.at + Ap.EXPIRY + I.FORGET <= t
	end
	return (rec.su or rec.time or 0) + I.FORGET <= t
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
function I:Get(id)
	local rec = store():Get(I.SET, id)
	return rec and not rec.del and rec or nil
end

-- Every application held, newest first.
function I:List()
	local out = {}
	for _, rec in pairs(store():Records(I.SET)) do if not rec.del then out[#out + 1] = rec end end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
	return out
end

-- The records of the same player: the same character, or the same account token.
function I:OfPlayer(who, ac)
	local key, out = A().FormKey(who), {}
	for _, rec in pairs(store():Records(I.SET)) do
		if not rec.del and (A().FormKey(rec.who) == key or (ac and rec.ac == ac)) then out[#out + 1] = rec end
	end
	return out
end

-- The block of a player (by name, or by account token when known), or nil.
function I:IsBlocked(who, ac)
	local Ap = A()
	local rec = store():Get(I.BLOCKS, "b:" .. tostring(Ap.FormKey(who)))
	if rec and not rec.del then return rec end
	if ac then
		for _, b in pairs(store():Records(I.BLOCKS)) do
			if not b.del and b.ac == ac then return b end
		end
	end
	return nil
end

-- Every block: { who, ac, by (author GUID), at } newest first.
function I:Blocks()
	local out = {}
	for _, b in pairs(store():Records(I.BLOCKS)) do
		if not b.del then out[#out + 1] = { who = b.who, ac = b.ac, by = b.author, at = b.time, id = b.id } end
	end
	table.sort(out, function(a, b) return a.at > b.at end)
	return out
end

local function openCount(now)
	local n = 0
	for _, rec in pairs(store():Records(I.SET)) do
		if not rec.del and A().IsOpen((A().Effective(rec, now))) then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Writing (only the GM and the officers)
---------------------------------------------------------------------------------------------------------------------
local function put(id, fields)
	local rec, why = store():Put(I.SET, id, fields)
	if rec then emit("APPINBOX_CHANGED", id, rec.st) end
	return rec, why
end

local function copyOf(rec)
	local out = {}
	for k, v in pairs(rec) do
		if k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" then out[k] = v end
	end
	return out
end

-- Whether this client may take applications for its guild now: true, or false and why ("off", "officer", "demo",
-- "closed": the public profile is not published).
function I:Accepting()
	if not I.Enabled() then return false, "off" end
	if ns.Demo and ns.Demo:IsActive() then return false, "demo" end
	if not isOfficer() then return false, "officer" end
	if I.Closed() then return false, "closed" end
	return true
end

-- true when this client's copy of the public profile says the guild takes no applications: not published, or `apps`
-- false. A client without a copy yet (an officer who just logged in while nobody else could pass it on) does not refuse:
-- the member who passed the application on had a published one (Q228).
function I.Closed()
	local GP = ns.GuildProfile
	local prof = GP and GP:Get()
	return prof ~= nil and not (prof.on == true and prof.apps ~= false)
end

-- An application `app` (made safe) with id `id` from character `who`. Returns the answer: state, why, until.
-- The table never gets the application of a blocked player, a second open one, one inside the 7-day wait or one after
-- a decline or an expiry (APP-02..APP-04, APP-08).
function I:Receive(id, app, who)
	local Ap = A()
	local now = serverNow()
	local held = self:Get(id)
	if held then
		if Ap.FormKey(held.who) ~= Ap.FormKey(who) then return nil, "sender" end
		return (Ap.Effective(held, now)), held.y
	end
	local ok, why = self:Accepting()
	if not ok then return "refused", "closed" end
	if self:IsBlocked(who, app.ac) then return "notaccepted", "blocked" end
	local objection, untilAt = Ap.Strongest(self:OfPlayer(who, app.ac), now)
	if objection then return "refused", objection, untilAt end
	if openCount(now) >= I.MAX_OPEN then return "refused", "closed" end
	local fields = {}
	for _, f in ipairs(Ap.WIRE) do fields[f] = app[f] end
	fields.who, fields.st, fields.su = who, "received", now
	local rec = put(id, fields)
	if not rec then return "refused", "closed" end
	return "received"
end

-- A withdrawal of application `id` by `who`: the record becomes withdrawn (an unknown id: nothing to keep). `why` =
-- "joined": the player joined another guild (review APP-01): no 7-day wait, and it is taken also for an application that
-- expired meanwhile, which then does not count as "never". Returns the state to answer, or nil.
function I:Withdraw(id, who, why)
	local Ap = A()
	local rec = self:Get(id)
	if not rec then return "withdrawn" end
	if Ap.FormKey(rec.who) ~= Ap.FormKey(who) then return nil, "sender" end
	local now = serverNow()
	local st = Ap.Effective(rec, now)
	local late = why == "joined" and st == "expired" and Ap.IsOpen(rec.st)
	if not Ap.IsOpen(st) and not late then return st, rec.y end
	if not isOfficer() then return st, rec.y end
	local fields = copyOf(rec)
	fields.st, fields.su, fields.y = "withdrawn", now, why == "joined" and "joined" or nil
	put(id, fields)
	return "withdrawn"
end

-- An officer's decision on an open application: "declined" or "accepted" (with an optional why). Returns the record, or
-- nil and why ("officer", "unknown", "final", "state").
function I:Decide(id, st, why)
	if not isOfficer() then return nil, "officer" end
	if st ~= "declined" and st ~= "accepted" then return nil, "state" end
	local rec = self:Get(id)
	if not rec then return nil, "unknown" end
	if not A().IsOpen((A().Effective(rec, serverNow()))) then return nil, "final" end
	local fields = copyOf(rec)
	fields.st, fields.su, fields.y = st, serverNow(), A().WHY[why] and why or nil
	local out = put(id, fields)
	if out then emit("APPINBOX_DECIDED", id, st, out.who, out.y) end
	return out
end

-- Blocks a player (APP-08): their applications stop reaching the table, and their open ones close as "notaccepted".
-- Returns the block record and the ids closed, or nil and why ("officer", "name").
function I:Block(who, ac)
	local Ap = A()
	if not isOfficer() then return nil, "officer" end
	if not Ap.IsName(who) then return nil, "name" end
	if not ac then
		for _, rec in ipairs(self:OfPlayer(who)) do if rec.ac then ac = rec.ac end end
	end
	local rec, why = store():Put(I.BLOCKS, "b:" .. Ap.FormKey(who), { who = who, ac = Ap.IsToken(ac) and ac or nil })
	if not rec then return nil, why end
	local closed, now = {}, serverNow()
	for _, app in ipairs(self:OfPlayer(who, rec.ac)) do
		if Ap.IsOpen((Ap.Effective(app, now))) then
			local fields = copyOf(app)
			fields.st, fields.su, fields.y = "notaccepted", now, "blocked"
			if put(app.id, fields) then closed[#closed + 1] = app.id emit("APPINBOX_DECIDED", app.id, "notaccepted", app.who) end
		end
	end
	emit("APPINBOX_BLOCKS", who, true)
	return rec, closed
end

-- Unblock (owner's decision 10): the block goes; the player may apply again under APP-02..APP-04.
function I:Unblock(who)
	local Ap = A()
	if not isOfficer() then return nil, "officer" end
	local id = "b:" .. tostring(Ap.FormKey(who))
	local held = store():Get(I.BLOCKS, id)
	if not held or held.del then return nil, "unknown" end
	local rec, why = store():Put(I.BLOCKS, id, { del = true })
	if rec then emit("APPINBOX_BLOCKS", who, false) end
	return rec, why
end

-- The closing cases written by an officer's client (SPEC-25 §15.5): an applicant now in the roster -> accepted
-- ("joined"); the public profile switched off by this client -> every open application declined ("closed"). Returns
-- the ids changed.
function I:Sweep(profileOff)
	local out = {}
	if not (I.Enabled() and isOfficer()) then return out end
	local now, S = serverNow(), store()
	for _, rec in ipairs(self:List()) do
		if A().IsOpen((A().Effective(rec, now))) then
			if S:Member(rec.who) then
				if self:Decide(rec.id, "accepted", "joined") then out[#out + 1] = rec.id end
			elseif profileOff then
				if self:Decide(rec.id, "declined", "closed") then out[#out + 1] = rec.id end
			end
		end
	end
	return out
end

-- Closes as "notaccepted" every open application of a blocked player held here (a block written by another officer
-- whose client did not hold the application yet). Returns the ids closed.
function I:CloseBlocked()
	local out = {}
	if not (I.Enabled() and isOfficer()) then return out end
	local Ap, now = A(), serverNow()
	for _, rec in ipairs(self:List()) do
		if Ap.IsOpen((Ap.Effective(rec, now))) and self:IsBlocked(rec.who, rec.ac) then
			local fields = copyOf(rec)
			fields.st, fields.su, fields.y = "notaccepted", now, "blocked"
			if put(rec.id, fields) then out[#out + 1] = rec.id emit("APPINBOX_DECIDED", rec.id, "notaccepted", rec.who) end
		end
	end
	return out
end

function I:DebugLines()
	local counts, now = {}, serverNow()
	for _, rec in ipairs(self:List()) do
		local st = A().Effective(rec, now)
		counts[st] = (counts[st] or 0) + 1
	end
	local parts = {}
	for st, n in pairs(counts) do parts[#parts + 1] = st .. " " .. n end
	table.sort(parts)
	return { ("Applications (officers): %s; blocked %d"):format(#parts > 0 and table.concat(parts, ", ") or "-",
		#self:Blocks()) }
end

if ns.addon then
	ns.addon.AppInbox = I
	if ns.Bus then
		-- the profile switched off by this officer: the open applications are declined, "closed" (not a decline of the
		-- player: they may apply again once the guild publishes again)
		ns.Bus:On("STORE_CHANGED", function(set, id, origin)
			if not I.Enabled() then return end
			-- a block from another officer, or an application of a blocked player synced here: it closes "notaccepted"
			-- after a random wait (review APP-07): the officer who blocked closes the applications at once, and their
			-- closed records reach the others first, so the applicant is not whispered once by every officer online
			if (set == I.BLOCKS or (set == I.SET and origin == "remote")) and isOfficer() then
				if not I.closeArmed then
					I.closeArmed = true
					compat().After(I.CLOSE_WAIT[1] + math.random() * (I.CLOSE_WAIT[2] - I.CLOSE_WAIT[1]), function()
						I.closeArmed = false
						I:CloseBlocked()
					end)
				end
				return
			end
			if set ~= "gprofile" or origin ~= "local" then return end
			local prof = ns.GuildProfile and ns.GuildProfile:Get()
			if not (prof and prof.on == true) then I:Sweep(true) end
		end)
	end
end
