-- AppDelivery: the message GAPPLY between an applicant without a guild and the guild's GM and officers, through the
-- member they discovered (M22.1; SPEC-25 §15.3, APP-09..APP-12; ADR 0038; SPEC-10 Q225, Q228). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Net/Delivery.lua), same owner, GPL-3.0 (ADR 0018): the jobs of the applicant's
-- outbox, one target at a time with a wait for the answer, the backoff of a silent target, the answer limits and the
-- checks of every field. Accord has no public channel, so the applicant does not know the officers: the application goes
-- to a member they discovered (Discovery, M20), whose client passes it to an online officer inside the guild, or keeps
-- it until the first officer logs in.
--
--   applicant (no guild)               member (any rank)                          GM / officer
--   a {id, g, fields} | p {id, g} | w {id, g}  ->  (an officer: handled at once)
--                                      r {id, who, x, a} -> officer (officerOnly)
--                                                                       <- rk {id, x}
--   <- s {id, s, y, u, o = 1}  ............................................. the officer answers the applicant directly
--   <- s {id, s = "sent", q = 1} | s {id, s = "received"}   the member: held for an officer / already passed on
--
-- Applicant (the jobs of Applications:Outbox()): "a" for a sent application, "p" (news) for a received one every
-- PING_GAP seconds, "w" for a withdrawal not yet confirmed. A job whispers one target at a time (the officers who
-- answered first, then the members asked, Q225) and waits ACK_TIMEOUT seconds for an `s`; a silent or unreachable target
-- waits BACKOFF[1] seconds, doubled after every silence up to BACKOFF[2] (two hours: "delivered again hours later"); an
-- application a member holds asks again after QUEUED_GAP. The messages leave without a guild key (Transport `guildless`)
-- and Transport's filter of the "not found" lines and its wait for an unreachable name apply (SPEC-02 §1.1).
-- *Send again* (APPLICATION_RESEND, review M-12): the job of that application forgets its wait (the target in flight, the
-- QUEUED_GAP of a held one, the backoff of the member named) and whispers that member first, at once. The message is the
-- same "a" (same id, same `at`): an officer who has it already answers its state (AppInbox:Receive), a member of any
-- version holds or passes it on as before, and the key of the held item is the id, so nothing is doubled.
-- An `s` is taken only for an id of this account, from a target whispered about it, or from an officer (`o`): the id is
-- known only to the guild.
-- Member: takes a/p/w from anyone (outside the roster too, like GPROF: ADR 0038) for its own guild's name, within the
-- limits (IN_EVERY per sender, IN_LIMIT an hour). An officer handles it (Data/AppInbox.lua) and answers; any other member
-- passes it to an online officer (`r`, by whisper, officerOnly) and waits RELAY_TIMEOUT seconds for `rk`; with no officer
-- online it keeps it (GuildKey:Data().appRelay, at most RELAY_MAX, for Applications.EXPIRY) and passes it to the first
-- officer it hears (any message of an officer) or finds online at the next RELAY_TICK. A member whose guild has no
-- published profile answers "refused", "closed".
-- Officer: takes `r` only from a member of its roster; the name of the applicant is the one the member's client was given
-- by the server. The answers to one applicant are limited (REPLY_GAP for the same id and state).
-- Switch: Features.On("applications") (needs `discovery`). Off: nothing is sent, answered, held or passed on.
-- Names stay in memory (jobs, limits) and in the held items of a member; never in /accord debug.
local ADDON_NAME, ns = ...
ns = ns or {}
local D = {}
ns.AppDelivery, ns.modules = D, ns.modules or {}
ns.modules.AppDelivery = D

local type, pairs, ipairs, tostring, next = type, pairs, ipairs, tostring, next
local floor, min, max = math.floor, math.min, math.max
local lower = string.lower

D.TYPE = "GAPPLY"
D.ACK_TIMEOUT = 30           -- applicant: no `s` in 30 s -> the next target
D.BACKOFF = { 60, 7200 }     -- a silent target: 60 s, doubled after every silence, at most 2 hours
D.PING_GAP = 3600            -- a received application asks for news at most once an hour
D.QUEUED_GAP = 3 * 3600      -- an application a member holds asks again after 3 hours
D.TICK = 60                  -- applicant: the outbox is looked at every minute while it has work
D.SEND_MAX = { 6, 60 }       -- applicant: whispers per window
D.IN_EVERY = { 6, 600 }      -- member: messages per applicant per window, the others ignored in silence
D.IN_LIMIT = { 60, 3600 }    -- member: applicants' messages an hour in all
D.REPLY_GAP = 5              -- the same answer to the same applicant at most once in this time
D.RELAY_TIMEOUT = 10         -- member: no `rk` in 10 s -> the next officer, then held
D.RELAY_TICK = 300           -- member: the held items are tried again every 5 minutes
D.RELAY_HEARD_GAP = 10       -- member: an officer heard sends the held items at most once in this time
D.RELAY_MAX = 20             -- items a member holds
D.DONE_KEEP = 30 * 86400     -- member: the ids it passed on, to answer "received" while no officer is online
D.DONE_MAX = 100
D.KINDS = { a = true, p = true, w = true }

local state, stats
local function resetState()
	state = {
		jobs = {},          -- applicant: [id] = { id, kind, inflight = { form, gen }, tried = { [form] = { fails, nextAt } },
		                    --              targets = { [form] = true }, lastAckAt }
		sendLog = {},
		gen = 0,
		armed = false,
		inLog = {}, inAll = {},   -- member: [form] = { times }, { times }
		replied = {},             -- [form#id#state] = time
		relayInflight = {},       -- [id#x] = { gen, tried = { [form] = true } }
		heardAt = nil,
		relayArmed = false,
	}
end
local function resetStats()
	stats = { sent = 0, acked = 0, timeouts = 0, refused = 0, ignored = 0, deferred = 0, heard = 0, dropped = {},
		handled = 0, answers = 0, limited = 0, relayed = 0, relayAcked = 0, held = 0, relayTimeouts = 0 }
end
resetState()
resetStats()
D.state = function() return state end
D.stats = function() return stats end

local function compat() return ns.Compat end
local function now() return compat().Now() end
local function serverNow() return compat().ServerTime() end
local function A() return ns.Applications end
local function Inbox() return ns.AppInbox end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function count(t, key) t[key] = (t[key] or 0) + 1 end
local function form(name) return A().FormKey(name) end

function D.Enabled() return ns.Features ~= nil and ns.Features.On("applications") end

local function prune(log, window, t)
	local keep = {}
	for _, at in ipairs(log) do if t - at < window then keep[#keep + 1] = at end end
	for i = #log, 1, -1 do log[i] = nil end
	for i, at in ipairs(keep) do log[i] = at end
	return #log
end

-- The per-sender tables are swept on insert (review M-25): the input limits keep them small, so a pass is cheap.
local function sweepIn(t)
	for f, log in pairs(state.inLog) do
		if prune(log, D.IN_EVERY[2], t) == 0 then state.inLog[f] = nil end
	end
end

local function sweepReplied(t)
	for key, at in pairs(state.replied) do
		if t - at >= D.REPLY_GAP then state.replied[key] = nil end
	end
end

function D.Backoff(fails)
	if fails <= 0 then return 0 end
	return min(D.BACKOFF[1] * 2 ^ (fails - 1), D.BACKOFF[2])
end

local function send(target, msg, opts)
	msg.t = D.TYPE
	opts = opts or {}
	opts.target = target
	return ns.Transport:Send("WHISPER", msg, opts)
end

---------------------------------------------------------------------------------------------------------------------
-- Applicant
---------------------------------------------------------------------------------------------------------------------
local pump

local function arm(seconds)
	if state.armed then return end
	state.armed = true
	compat().After(seconds or D.TICK, function()
		state.armed = false
		pump()
	end)
end

local function onSilence(job, f, t)
	local tr = job.tried[f] or { fails = 0, nextAt = 0 }
	tr.fails = tr.fails + 1
	tr.nextAt = t + D.Backoff(tr.fails)
	job.tried[f] = tr
end

-- The next target of a job: the officers who answered first, then the members asked; not waiting, not unreachable.
local function nextTarget(job, rec, t)
	local T = ns.Transport
	if job.prefer then
		-- *Send again*: the member chosen first, when they are still a contact (review M-12)
		for _, name in ipairs(rec.via or {}) do
			local f = form(name)
			if f == job.prefer then
				job.prefer = nil
				if not (T.IsUnreachable and T:IsUnreachable(name)) then return name, f end
			end
		end
		job.prefer = nil
	end
	for _, list in ipairs({ rec.ct or {}, rec.via or {} }) do
		for _, name in ipairs(list) do
			local f = form(name)
			local tr = f and job.tried[f]
			if f and (not tr or tr.nextAt <= t) and not (T.IsUnreachable and T:IsUnreachable(name)) then return name, f end
		end
	end
	return nil
end

local function message(kind, rec)
	if kind == "a" then
		local msg = { k = "a", id = rec.id, g = rec.g }
		for _, f in ipairs(A().WIRE) do msg[f] = rec[f] end
		return msg
	end
	-- a withdrawal because the player joined another guild says so (review APP-01): no 7-day wait on the guild's side
	return { k = kind, id = rec.id, g = rec.g, y = kind == "w" and rec.y == "joined" and "joined" or nil }
end

local function sendJob(job, rec, target, f)
	local t = now()
	if prune(state.sendLog, D.SEND_MAX[2], t) >= D.SEND_MAX[1] then
		stats.deferred = stats.deferred + 1
		arm(D.SEND_MAX[2] - (t - state.sendLog[1]) + 0.1)
		return false
	end
	state.gen = state.gen + 1
	local gen, id = state.gen, job.id
	local item = send(target, message(job.kind, rec), {
		guildless = true, prio = "ALERT", key = D.TYPE .. "|" .. id, ttl = D.ACK_TIMEOUT,
		onSent = function() stats.sent = stats.sent + 1 end,
		onFail = function(reason)
			if reason == "replaced" or reason == "cancelled" then return end
			stats.refused = stats.refused + 1
			local j = state.jobs[id]
			if j and j.inflight and j.inflight.gen == gen then
				j.inflight = nil
				onSilence(j, f, now())
				arm(1)
			end
		end,
	})
	if not item then return false end
	state.sendLog[#state.sendLog + 1] = t
	job.inflight = { form = f, gen = gen, at = t }
	job.targets[f] = true
	compat().After(D.ACK_TIMEOUT, function()
		local j = state.jobs[id]
		if not j or not j.inflight or j.inflight.gen ~= gen then return end
		stats.timeouts = stats.timeouts + 1
		j.inflight = nil
		onSilence(j, f, now())
		pump()
	end)
	return true
end

pump = function()
	local Ap = A()
	if not (Ap and ns.Transport and D.Enabled()) or demo() or inGuild() then return 0 end
	local t, sent, wanted = now(), 0, {}
	local due = Ap:Outbox()
	for _, need in ipairs(due) do
		local rec = need.rec
		wanted[rec.id] = true
		local job = state.jobs[rec.id]
		if not job then
			job = { id = rec.id, kind = need.kind, tried = {}, targets = {} }
			state.jobs[rec.id] = job
		elseif job.kind ~= need.kind then
			job.kind, job.tried, job.inflight, job.lastAckAt = need.kind, {}, nil, nil
		end
		local go = not job.inflight
		if go and job.kind == "p" and job.lastAckAt and t - job.lastAckAt < D.PING_GAP then go = false end
		if go and job.kind == "a" and rec.q and job.lastAckAt and t - job.lastAckAt < D.QUEUED_GAP then go = false end
		-- review APP-04: a withdrawal a member holds for an officer asks again after QUEUED_GAP too, not at once
		if go and job.kind == "w" and job.queued and job.lastAckAt and t - job.lastAckAt < D.QUEUED_GAP then go = false end
		if go then
			local target, f = nextTarget(job, rec, t)
			if target and sendJob(job, rec, target, f) then sent = sent + 1 end
		end
	end
	for id, job in pairs(state.jobs) do
		if not wanted[id] then
			job.inflight = nil
			job.doneAt = job.doneAt or t
			if t - job.doneAt > 600 then state.jobs[id] = nil end
		end
	end
	if #due > 0 then arm(D.TICK) end
	return sent
end

function D:Pump() return pump() end

-- *Send again* of application `id` through `name` (review M-12): the job starts again from that member, now.
function D:Resend(id, name)
	local f = A().IsId(id) and form(name)
	if not f then return false end
	local job = state.jobs[id]
	if not job or job.kind ~= "a" then
		job = { id = id, kind = "a", tried = {}, targets = {} }
		state.jobs[id] = job
	end
	job.inflight, job.lastAckAt, job.queued, job.doneAt = nil, nil, nil, nil
	job.tried[f] = nil
	job.prefer = f
	return true
end

local function onStatus(msg, sender)
	local Ap = A()
	local rec = Ap:Get(msg.id)
	local job = state.jobs[msg.id]
	local f = form(sender)
	local officer = msg.o == 1
	if not rec or not f or not Ap.IsState(msg.s) or not (officer or (job and job.targets[f])) then
		stats.ignored = stats.ignored + 1
		return false, "unasked"
	end
	stats.acked = stats.acked + 1
	if job then
		if job.inflight and job.inflight.form == f then job.inflight = nil end
		job.tried[f] = nil
		job.lastAckAt = now()
		job.queued = msg.s == "sent" and msg.q == 1 or nil
	end
	local u = Ap.IsInt(msg.u, 1) and msg.u or nil
	Ap:OnStatus(msg.id, msg.s, msg.y, u, sender, officer)
	pump()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Officer: handling an application, a ping or a withdrawal, and answering
---------------------------------------------------------------------------------------------------------------------
local function answer(who, id, st, y, u, fromOfficer, q)
	if st == "notaccepted" then y = nil end   -- the player is told only that they were not accepted (owner's decision 8)
	local key = tostring(form(who)) .. "#" .. id .. "#" .. tostring(st)
	local t = now()
	local last = state.replied[key]
	if last and t - last < D.REPLY_GAP then stats.limited = stats.limited + 1 return false end
	sweepReplied(t)
	state.replied[key] = t
	stats.answers = stats.answers + 1
	send(who, { k = "s", id = id, s = st, y = y, u = u, o = fromOfficer and 1 or nil, q = q and 1 or nil },
		{ prio = "NORMAL", ttl = 60, key = D.TYPE .. "|s|" .. id })
	return true
end

-- Handles kind x of application id for applicant `who` on an officer's client; returns the state answered, or nil.
local function handle(x, id, msg, who)
	local I, Ap = Inbox(), A()
	stats.handled = stats.handled + 1
	local st, y, u
	if x == "a" then
		local app, why = Ap.CleanFields(msg, serverNow())
		if not app then count(stats.dropped, "field:" .. tostring(why)) return nil end
		st, y, u = I:Receive(id, app, who)
	elseif x == "p" then
		local rec = I:Get(id)
		if not rec then count(stats.dropped, "unknown") return nil end
		if form(rec.who) ~= form(who) then count(stats.dropped, "sender") return nil end
		st, y = Ap.Effective(rec, serverNow())
	else
		st, y = I:Withdraw(id, who, msg.y == "joined" and "joined" or nil)
	end
	if not st then count(stats.dropped, tostring(y or "store")) return nil end
	answer(who, id, st, y, u, true)
	return st
end

---------------------------------------------------------------------------------------------------------------------
-- Member: holding and passing on
---------------------------------------------------------------------------------------------------------------------
local function relayData()
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.appRelay) ~= "table" then data.appRelay = {} end
	local r = data.appRelay
	if type(r.items) ~= "table" then r.items = {} end
	if type(r.done) ~= "table" then r.done = {} end
	return r
end
D.RelayData = relayData

local function itemKey(id, x) return id .. "#" .. x end

-- The officers online in this client's roster, not ourselves, not unreachable.
local function onlineOfficers(skip)
	local out, S, T = {}, ns.Store, ns.Transport
	for _, row in ipairs(compat().Guild.Roster()) do
		if row.online and type(row.name) == "string" then
			local m = S:Member(row.name)
			if m and m.officer and not T.IsSelf(row.name) and not (T.IsUnreachable and T:IsUnreachable(row.name))
				and not (skip and skip[form(row.name)]) then
				out[#out + 1] = row.name
			end
		end
	end
	return out
end

local forward, armRelay

local function finishItem(r, id, x)
	r.items[itemKey(id, x)] = nil
	state.relayInflight[itemKey(id, x)] = nil
	r.done[id] = serverNow()
	local n, oldest, oldestAt = 0, nil, nil
	for k, at in pairs(r.done) do
		n = n + 1
		if not oldestAt or at < oldestAt then oldest, oldestAt = k, at end
	end
	if n > D.DONE_MAX and oldest then r.done[oldest] = nil end
end

-- Passes one held item to an online officer (one at a time per item); returns true when a whisper went.
forward = function(item, target)
	local key = itemKey(item.id, item.x)
	local fl = state.relayInflight[key]
	if fl and fl.waiting then return false end
	fl = fl or { tried = {} }
	state.relayInflight[key] = fl
	local list = target and { target } or onlineOfficers(fl.tried)
	local officer = list[1]
	if not officer then return false end
	fl.tried[form(officer)] = true
	state.gen = state.gen + 1
	local gen = state.gen
	fl.waiting, fl.gen = true, gen
	local sent = send(officer, { k = "r", id = item.id, who = item.who, x = item.x, a = item.a, y = item.y },
		{ prio = "NORMAL", officerOnly = true, key = D.TYPE .. "|r|" .. key })
	if not sent then fl.waiting = false return false end
	stats.relayed = stats.relayed + 1
	compat().After(D.RELAY_TIMEOUT, function()
		local cur = state.relayInflight[key]
		if not cur or cur.gen ~= gen or not cur.waiting then return end
		cur.waiting = false
		stats.relayTimeouts = stats.relayTimeouts + 1
		local r = relayData()
		local held = r and r.items[key]
		if not held then state.relayInflight[key] = nil end
		if held and not forward(held) then
			if not held.told then
				held.told = true
				if held.x ~= "p" then answer(held.who, held.id, "sent", nil, nil, false, true) end
			end
			armRelay()   -- review APP-06: the periodic try, as when no officer was online at all
		end
	end)
	return true
end

-- Sends every held item to `target` (an officer just heard) or to the officers online.
local function flush(target)
	if not (D.Enabled() and inGuild()) or demo() or isOfficer() then return 0 end
	local r = relayData()
	if not r or not next(r.items) then return 0 end
	local t, n = serverNow(), 0
	for key, item in pairs(r.items) do
		if (item.at or 0) + A().EXPIRY <= t then
			r.items[key] = nil
			state.relayInflight[key] = nil
		else
			state.relayInflight[key] = state.relayInflight[key] and state.relayInflight[key].waiting and state.relayInflight[key] or nil
			if forward(item, target) then n = n + 1 end
		end
	end
	return n
end
D.Flush = function(_, target) return flush(target) end

armRelay = function()
	if state.relayArmed then return end
	state.relayArmed = true
	compat().After(D.RELAY_TICK, function()
		state.relayArmed = false
		local r = relayData()
		if r and next(r.items) then
			flush()
			armRelay()
		end
	end)
end

-- A member who is not an officer holds kind x of application id from `who` and passes it on.
local function relay(x, id, msg, who)
	local r = relayData()
	if not r then return false end
	if x == "a" and Inbox().Closed() then
		answer(who, id, "refused", "closed", nil, false)
		return true
	end
	local item = { id = id, who = who, x = x, at = serverNow() }
	if x == "a" then
		local app, why = A().CleanFields(msg, serverNow())
		if not app then count(stats.dropped, "field:" .. tostring(why)) return false end
		item.a = app
	elseif x == "w" and msg.y == "joined" then
		item.y = "joined"
	end
	local key = itemKey(id, x)
	if not r.items[key] then
		local n, oldestKey, oldestAt = 0, nil, nil
		for k, it in pairs(r.items) do
			n = n + 1
			if not oldestAt or (it.at or 0) < oldestAt then oldestKey, oldestAt = k, it.at or 0 end
		end
		-- review APP-05: full, the oldest held item makes room (an applicant's client asks again after QUEUED_GAP, so
		-- an honest application comes back; one sent once to fill the places does not)
		if n >= D.RELAY_MAX and oldestKey then
			count(stats.dropped, "full")
			r.items[oldestKey] = nil
			state.relayInflight[oldestKey] = nil
		end
	end
	r.items[key] = item
	stats.held = stats.held + 1
	if forward(item) then return true end
	-- no officer online: the guild keeps it; a news request is answered from what this member passed on before
	if x == "p" then
		r.items[key] = nil
		-- a whisper still waiting for `rk` keeps its entry; its timeout drops it
		local fl = state.relayInflight[key]
		if fl and not fl.waiting then state.relayInflight[key] = nil end
		answer(who, id, r.done[id] and "received" or "sent", nil, nil, false, r.done[id] == nil)
	else
		item.told = true
		answer(who, id, "sent", nil, nil, false, true)
	end
	armRelay()
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------------------------------------------------
local function drop(reason) count(stats.dropped, reason) return false, reason end

-- An applicant's a / p / w for this guild (from anyone: they have no guild).
local function onApplicant(msg, sender)
	stats.heard = stats.heard + 1
	if not inGuild() then return drop("guildless") end
	if not A().IsId(msg.id) then return drop("id") end
	local G = compat().Guild
	local mine = G.GuildName and G.GuildName()
	if type(msg.g) ~= "string" or type(mine) ~= "string" or lower(msg.g) ~= lower(mine) then return drop("notmine") end
	if not A().IsName(sender) then return drop("sender") end
	if ns.Store:Member(sender) then return drop("member") end   -- a member of the guild does not apply to it
	local t, f = now(), form(sender)
	local log = state.inLog[f] or {}
	if prune(log, D.IN_EVERY[2], t) >= D.IN_EVERY[1] then return drop("sender") end
	if prune(state.inAll, D.IN_LIMIT[2], t) >= D.IN_LIMIT[1] then return drop("hour") end
	sweepIn(t)
	log[#log + 1] = t
	state.inLog[f] = log
	state.inAll[#state.inAll + 1] = t
	if isOfficer() then return handle(msg.k, msg.id, msg, sender) ~= nil end
	return relay(msg.k, msg.id, msg, sender)
end

-- A member passing on an applicant's message (`r`): only from the roster, only to an officer.
local function onRelay(msg, sender)
	if not isOfficer() then return drop("notofficer") end
	if not ns.Store:Member(sender) then return drop("sender") end
	if not (A().IsId(msg.id) and A().IsName(msg.who) and D.KINDS[msg.x]) then return drop("shape") end
	if ns.Store:Member(msg.who) then return drop("member") end
	local st = handle(msg.x, msg.id, msg.x == "a" and msg.a or msg, msg.who)
	send(sender, { k = "rk", id = msg.id, x = msg.x }, { prio = "NORMAL", officerOnly = false, key = D.TYPE .. "|rk|" .. msg.id .. msg.x })
	return st ~= nil
end

local function onRelayAck(msg, sender)
	local m = ns.Store:Member(sender)
	if not (m and m.officer) or not A().IsId(msg.id) or not D.KINDS[msg.x] then return drop("rk") end
	local r = relayData()
	local key = itemKey(msg.id, msg.x)
	if not (r and r.items[key]) then return drop("rk") end
	stats.relayAcked = stats.relayAcked + 1
	finishItem(r, msg.id, msg.x)
	return true
end

function D:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" or msg.t ~= D.TYPE then return false end
	if dist ~= "WHISPER" then return drop("dist") end
	if not D.Enabled() then return drop("off") end
	if demo() then return drop("demo") end
	if ns.Transport.IsSelf(sender) then return drop("self") end
	local k = msg.k
	if k == "s" then
		if inGuild() then return drop("guild") end
		return onStatus(msg, sender)
	end
	if D.KINDS[k] then return onApplicant(msg, sender) end
	if k == "r" then return onRelay(msg, sender) end
	if k == "rk" then return onRelayAck(msg, sender) end
	return drop("kind")
end

-- Any message from a member: when it is an officer and this member holds applications, they go to them now.
function D:OnHeard(sender)
	if not D.Enabled() or isOfficer() or not inGuild() then return end
	local r = relayData()
	if not (r and next(r.items)) then return end
	local m = ns.Store:Member(sender)
	if not (m and m.officer) then return end
	local t = now()
	if state.heardAt and t - state.heardAt < D.RELAY_HEARD_GAP then return end
	state.heardAt = t
	flush(sender)
end

-- A change of guild: the jobs and limits start again (the records stay: the applicant's and the guild's).
function D:Reset() resetState() end
function D:ResetAll() resetState() resetStats() end

local function countsText(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. " " .. t[k] end
	return #parts > 0 and table.concat(parts, ", ") or "-"
end

-- Counts only: never a name, a guild or an id.
function D:DebugLines()
	local s = stats
	local jobs, held = 0, 0
	for _, job in pairs(state.jobs) do if not job.doneAt then jobs = jobs + 1 end end
	local r = inGuild() and relayData()
	if r then for _ in pairs(r.items) do held = held + 1 end end
	return {
		("Application delivery: %s; my jobs %d, sent %d, answered %d, silent %d, refused %d, deferred %d, ignored %d"):format(
			D.Enabled() and "on" or "off", jobs, s.sent, s.acked, s.timeouts, s.refused, s.deferred, s.ignored),
		("  as a member: heard %d, handled %d, answers %d (limited %d), passed on %d (taken %d, silent %d), held now %d; dropped: %s"):format(
			s.heard, s.handled, s.answers, s.limited, s.relayed, s.relayAcked, s.relayTimeouts, held, countsText(s.dropped)),
	}
end

if ns.Codec then ns.Codec:RegisterType(D.TYPE, { k = "string" }) end

if ns.addon then
	ns.addon.AppDelivery = D
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) ~= "table" then return end
			if msg.t == D.TYPE then D:OnMessage(msg, sender, dist) else D:OnHeard(sender) end
		end)
		ns.Bus:On("APPLICATION_RESEND", function(id, name) D:Resend(id, name) end)
		ns.Bus:On("APPLICATION_OUTBOX", function() pump() end)
		ns.Bus:On("GUILD_CHANGED", function() D:Reset() end)
		ns.Bus:On("APPINBOX_DECIDED", function(id, st, who, why)
			-- a decision taken here reaches the applicant at once when they are online; else at their next news request
			if D.Enabled() and A().IsName(who) and not demo() then answer(who, id, st, why, nil, true) end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not D.Enabled() then return end
			if ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Applications", function()
					local lines = D:DebugLines()
					if ns.Applications then for _, l in ipairs(ns.Applications:DebugLines()) do lines[#lines + 1] = l end end
					if ns.AppInbox and isOfficer() then for _, l in ipairs(ns.AppInbox:DebugLines()) do lines[#lines + 1] = l end end
					return lines
				end)
			end
			compat().After(20, function()
				pump()
				flush()
				local r = inGuild() and relayData()
				if r and next(r.items) then armRelay() end
			end)
		end)
	end
end
