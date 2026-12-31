-- Applications: a guild application, its rules and the applicant's own copies (M22.1; SPEC-25 §15, APP-01..APP-12;
-- ADR 0038; SPEC-10 Q224-Q229). Lua 5.1.
-- Adapted from Azeroth Guild Finder (Data/Applications.lua), same owner, GPL-3.0 (ADR 0018): the states, the transitions,
-- the record checks and the outbox come from there. New here: the free-text message, one application per guild (not one
-- in all), the 7-day wait after a withdrawal, no new application after a decline or an expiry, the "not accepted" answer
-- of a blocked player, the per-guild account token and the copies kept for the whole account.
--
-- The application (SPEC-25 §15.2): the character (the sender of the whisper), class `c`, level `lv`, roles `ro` (mask of
-- the class's roles), the message `m` (required, at most MSG_MAX characters), and optionally the item level `il`, the
-- language `lg` (Data/ProfileEnums.lua) and the play times `dy` (days, 7 bits), `t0`, `t1` (minutes UTC, as a profile).
--
-- States (APP-04): sent -> received -> accepted | declined; sent | received -> withdrawn | expired; any open state ->
-- notaccepted (the officers blocked the player, APP-08) or refused (the guild refused it at once: `y` = dup | wait |
-- never | closed). The final states never move again. An open application expires EXPIRY seconds after it was sent: the
-- expiry is worked out from `at` on every client (Applications.Effective), never written or sent.
--
-- Rules (Applications.Check on the applicant's side, Applications.Admit on the officers' side; the same table):
--   APP-01  only a character without a guild applies
--   APP-02  one application per player per guild: an open one refuses another ("applied" / "dup"); the player is the
--           character on the officers' side, or the account (token `ac`, per guild) when it is known; the applicant's
--           copies are for the whole account (AzerothAccordPersonalDB.applications)
--   APP-03  after a withdrawal, a new application to that guild only WAIT days later ("wait", with the day)
--   APP-04  after a decline or an expiry, never again ("never"); a decline because the profile was switched off
--           (`y` = "closed"), an application that never reached an officer (`y` = "undelivered": still "sent" at the
--           expiry, also when a member held it, APP-01 of the review) and one withdrawn because the player joined another
--           guild (`y` = "joined", no 7-day wait either) do not count
--   APP-05  the message is required (MSG_MAX characters, MSG_LINES lines, as GuildProfile.CleanText makes it)
--   APP-06  at most OPEN_MAX open applications at once (Q226)
--   APP-08  a blocked player is answered "notaccepted"; it is no decline: after Unblock, APP-02..APP-04 apply again
--
-- Storage: AzerothAccordPersonalDB.applications = { secret = hex, list = { [id] = record } } (the whole account; never
-- in a backup or an export). Record (applicant): id, gid (Discovery.GuildId), g, f, r (the guild), who (the character that
-- applied), guid, the fields above, at, st, su (time of the last change of st), y (why), u (until: the day of "wait"),
-- ac (the token sent), via = { names } (the members asked, Q225), ct = { names } (officers who answered), q (a member of
-- the guild holds it for an officer), qs (when this client first heard so), wd (a withdrawal still to deliver), unseen (a change the player has not seen).
-- Closed records stay HISTORY seconds; a decline and an expiry stay for ever without their message (APP-04), at most
-- MAX_RECORDS in all.
-- Contacts (review M-12, #454): a member reached again with Discovery for the guild of an open application becomes its
-- first contact (`via`, at most VIA_MAX, newest first), so the next delivery tries them; *Send again* (A:SendAgain)
-- delivers a "sent" application now through such a member: the same id, the same `at` (the same expiry), no new record.
-- Bus: APPLICATION_CHANGED(id, state, oldState), APPLICATION_OUTBOX(id) (Net/AppDelivery.lua sends what is due),
-- APPLICATION_NOTICE(id, state) for a change the player should be told about (the notice of M22.2),
-- APPLICATION_RESEND(id, name) for *Send again* (AppDelivery tries `name` at once).
local ADDON_NAME, ns = ...
ns = ns or {}
local A = {}
ns.Applications, ns.modules = A, ns.modules or {}
ns.modules.Applications = A

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, max, min = math.floor, math.max, math.min
local lower, format = string.lower, string.format
local sort = table.sort

local DAY = 86400
A.EXPIRY = 30 * DAY        -- an open application expires (Q224)
A.WAIT = 7 * DAY           -- APP-03: after a withdrawal (owner's decision 5)
A.WARN = 7 * DAY           -- the applicant is warned when an open one is this close to EXPIRY (#507)
A.HISTORY = 30 * DAY       -- closed records kept; a decline and an expiry for ever, without the message
A.MAX_RECORDS = 100
A.OPEN_MAX = 5             -- APP-06 (Q226)
A.MSG_MAX = 300            -- characters of the message (Q224)
A.MSG_LINES = 6
A.SKEW = 300               -- a time this far in the future is still taken (clocks differ)
A.NAME_MAX = 64
A.VIA_MAX = 3              -- the members an application goes through (Q225)
A.RESEND_GAP = 60          -- *Send again* at most once a minute per application (review M-12)

A.STATES = { "sent", "received", "accepted", "declined", "withdrawn", "expired", "notaccepted", "refused" }
A.OPEN = { sent = true, received = true }
A.FINAL = { accepted = 6, declined = 5, notaccepted = 4, withdrawn = 3, expired = 2, refused = 1 }
A.WHY = { joined = true, closed = true, dup = true, wait = true, never = true, undelivered = true, open = true,
	blocked = true }
A.TRANSITIONS = {
	sent = { received = true, withdrawn = true, expired = true, notaccepted = true, refused = true, accepted = true,
		declined = true },
	received = { accepted = true, declined = true, withdrawn = true, expired = true, notaccepted = true },
}
local VALID = {}
for _, s in ipairs(A.STATES) do VALID[s] = true end

local function compat() return ns.Compat end
local function serverNow() return compat().ServerTime() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function L(key) return ns.L and ns.L[key] or key end
local function say(text) if ns.addon and text then ns.addon:Print(text) end end

function A.Enabled() return ns.Features ~= nil and ns.Features.On("applications") end

---------------------------------------------------------------------------------------------------------------------
-- Pure rules
---------------------------------------------------------------------------------------------------------------------
local function isInt(v, lo, hi)
	return type(v) == "number" and v == floor(v) and v >= lo and (hi == nil or v <= hi)
end
A.IsInt = isInt

function A.IsState(s) return type(s) == "string" and VALID[s] == true end
function A.IsOpen(s) return A.OPEN[s] == true end
function A.IsFinal(s) return A.FINAL[s] ~= nil end
function A.IsId(id) return type(id) == "string" and id:find("^%x%x%x%x%x%x%x%x$") ~= nil end
function A.IsToken(t) return type(t) == "string" and t:find("^%x%x%x%x%x%x%x%x$") ~= nil end

-- "Name Surname", "Name-Surname", both with "-Forever", and the case are one character (Compat.FormKey); so are "Name" and
-- "Name-<this player's realm>" (the server gives a sender of the own realm without it, Discovery.SameName).
function A.FormKey(name)
	if type(name) ~= "string" or name == "" then return nil end
	local key = compat().FormKey(name)
	local realm = compat().Player.Realm()
	if type(realm) == "string" and realm ~= "" then
		local tail = "-" .. (lower(realm):gsub(" ", ""))
		if #key > #tail and key:sub(-#tail) == tail then key = key:sub(1, #key - #tail) end
	end
	return key
end

-- A character name as it travels: no controls, no "|", at most NAME_MAX bytes.
function A.IsName(who)
	return type(who) == "string" and who ~= "" and #who <= A.NAME_MAX and not who:find("[%z\1-\31\127|]")
end

-- The message made safe (APP-05): plain text, at most MSG_LINES lines and MSG_MAX characters; nil when empty.
function A.CleanMessage(m)
	local GP = ns.GuildProfile
	if type(m) ~= "string" or not GP then return nil end
	local clean = GP.CleanText(m, A.MSG_MAX, true, A.MSG_LINES)
	if type(clean) ~= "string" or clean == "" then return nil end
	return clean
end

-- The roles kept only when the class can play them (nil when none is left).
function A.CleanRoles(c, mask)
	local E = ns.ProfileEnums
	if type(mask) ~= "number" or not E then return nil end
	local clean = E.FilterRoles(type(c) == "number" and c or 0, mask)
	return clean > 0 and clean or nil
end

-- The fields of an application made safe (both sides use it): nil plus the field when a required one is wrong.
-- The optional ones that are wrong are dropped.
function A.CleanFields(raw, now)
	if type(raw) ~= "table" then return nil, "shape" end
	local out = {}
	if not isInt(raw.c, 1, 255) then return nil, "class" end
	out.c = raw.c
	local maxLevel = compat().Player.MaxLevel and compat().Player.MaxLevel()
	if not isInt(raw.lv, 1, type(maxLevel) == "number" and maxLevel > 0 and max(maxLevel, 60) or 255) then
		return nil, "level"
	end
	out.lv = raw.lv
	local m = A.CleanMessage(raw.m)
	if not m then return nil, "message" end
	out.m = m
	-- a time in the future, or one so old the application has expired already (review APP-03: it would stay in the
	-- officers' table without counting as open)
	if not isInt(raw.at, 1) or (now and (raw.at > now + A.SKEW or raw.at + A.EXPIRY <= now)) then return nil, "time" end
	out.at = raw.at
	out.ro = A.CleanRoles(out.c, raw.ro)
	if isInt(raw.il, 1, 999) then out.il = raw.il end
	local E = ns.ProfileEnums
	if isInt(raw.lg, 1, E and E.LANGUAGE_COUNT or 9) then out.lg = raw.lg end
	if isInt(raw.dy, 1, 127) then out.dy = raw.dy end
	if isInt(raw.t0, 0, 1439) and isInt(raw.t1, 0, 1439) then out.t0, out.t1 = raw.t0, raw.t1 end
	if A.IsToken(raw.ac) then out.ac = raw.ac end
	return out
end

-- The fields of an application as they travel (k = "a" of GAPPLY).
A.WIRE = { "c", "lv", "ro", "il", "lg", "dy", "t0", "t1", "m", "at", "ac" }

-- A day as the form shows it, or "?".
function A.DayText(t) return ns.Dates.Day(t) end

-- The state of a record now, with the expiry worked out (APP-04): state, why. An open application past EXPIRY is
-- "expired"; one that never reached an officer (still "sent": nobody, or only a member holding it, `q`) expires as
-- "undelivered" (review APP-01: a member who held it and left the guild never passed it on).
function A.Effective(rec, now)
	if type(rec) ~= "table" then return nil end
	local st = rec.st
	if A.IsOpen(st) and type(now) == "number" and (rec.at or 0) + A.EXPIRY <= now then
		if st == "sent" then return "expired", "undelivered" end
		return "expired", rec.y
	end
	return st, rec.y
end

-- The time an open record has left before EXPIRY: seconds, whole days (a started day counts) and whether it is within
-- WARN. nil for a record that is not open now (#507). Shown only: no rule reads it.
function A.Left(rec, now)
	if not A.IsOpen((A.Effective(rec, now))) then return nil end
	local left = (rec.at or now) + A.EXPIRY - now
	return left, math.ceil(left / DAY), left <= A.WARN
end

-- Moves `rec` to `to` at `now`: st, su, and the why. Returns true, or false and the reason.
function A.Transition(rec, to, now, why)
	if not A.IsState(to) then return false, "state" end
	if rec.st == to then return false, "same" end
	if A.IsFinal(rec.st) then return false, "final" end
	local t = A.TRANSITIONS[rec.st]
	if not (t and t[to]) then return false, "invalid" end
	rec.st, rec.su, rec.y = to, now, why
	return true
end

-- What one earlier record of the same player and guild says about a new application (APP-02..APP-04, APP-08):
-- nil (no objection), or a refusal reason ("dup", "wait", "never") and, for "wait", the time it ends.
function A.Objection(rec, now)
	local st, why = A.Effective(rec, now)
	if A.IsOpen(st) then return "dup" end
	if st == "withdrawn" then
		if why == "joined" then return nil end   -- withdrawn because the player joined another guild (review APP-01)
		local untilAt = (rec.su or rec.at or 0) + A.WAIT
		if untilAt > now then return "wait", untilAt end
		return nil
	end
	if st == "declined" and why ~= "closed" then return "never" end
	if st == "expired" and why ~= "undelivered" then return "never" end
	return nil
end

-- The strongest objection of a list of records (dup > never > wait, the latest wait).
function A.Strongest(list, now)
	local best, untilAt
	local rank = { dup = 3, never = 2, wait = 1 }
	for _, rec in ipairs(list) do
		local why, u = A.Objection(rec, now)
		if why and (not best or rank[why] > rank[best] or (why == best and why == "wait" and u > untilAt)) then
			best, untilAt = why, u
		end
	end
	return best, untilAt
end

---------------------------------------------------------------------------------------------------------------------
-- The applicant's records (AzerothAccordPersonalDB.applications, the whole account)
---------------------------------------------------------------------------------------------------------------------
local state = { memory = nil, checked = nil, resentAt = {} }
A.state = state

local function personal()
	local Config = ns.Config
	local p = Config and Config.db and Config.db.personal
	if type(p) ~= "table" or (Config.IsReadOnly and Config:IsReadOnly("personal")) then return nil end
	return p
end

local function root()
	local p = personal()
	if p then
		if type(p.applications) ~= "table" then p.applications = {} end
		if type(p.applications.list) ~= "table" then p.applications.list = {} end
		state.memory = nil
		return p.applications
	end
	if not state.memory then state.memory = { list = {} } end
	return state.memory
end
A.Root = root

local function clean(rec, id)
	if type(rec) ~= "table" or not A.IsId(id) or rec.id ~= id or not A.IsState(rec.st) then return nil end
	if type(rec.gid) ~= "string" or type(rec.g) ~= "string" or not isInt(rec.at, 1) then return nil end
	local out = {}
	for k, v in pairs(rec) do
		if type(v) ~= "table" and type(v) ~= "function" then out[k] = v end
	end
	if out.qs ~= nil and not isInt(out.qs, 1) then out.qs = nil end
	if out.m ~= nil and A.CleanMessage(out.m) ~= out.m then out.m = nil end
	local function names(list)
		if type(list) ~= "table" then return nil end
		local keep = {}
		for _, n in ipairs(list) do
			if A.IsName(n) and #keep < A.VIA_MAX then keep[#keep + 1] = n end
		end
		return #keep > 0 and keep or nil
	end
	out.via, out.ct = names(rec.via), names(rec.ct)
	return out
end

local function list()
	local r = root()
	if state.checked ~= r.list then
		local ids = {}
		for id in pairs(r.list) do ids[#ids + 1] = id end
		for _, id in ipairs(ids) do r.list[id] = clean(r.list[id], id) end
		state.checked = r.list
	end
	return r.list
end

-- The account's secret for the tokens (never sent): 16 hex characters made once.
local function secret()
	local r = root()
	if type(r.secret) ~= "string" or not r.secret:find("^%x+$") or #r.secret < 16 then
		local H = ns.Hash
		local bytes = H and H.RandomBytes and H.RandomBytes(8)
		if type(bytes) == "string" and #bytes == 8 then
			r.secret = H.ToHex(bytes)
		else
			r.secret = format("%08x%08x", math.random(0, 0x7fffffff), math.random(0, 0x7fffffff))
		end
	end
	return r.secret
end

-- The account token for one guild (APP-02, Q227): a guild learns which applications come from one account, two guilds
-- cannot match their tokens.
function A.Token(gid)
	local H = ns.Hash
	local text = secret() .. "|" .. tostring(gid)
	local hex = H and H.Short and H.Short(text, 8)
	if type(hex) ~= "string" or #hex ~= 8 then hex = format("%08x", H and H.Fast(text) or 0) end
	return hex
end

function A:Get(id) return A.IsId(id) and list()[id] or nil end

-- Every record, oldest first.
function A:List()
	local out = {}
	for _, rec in pairs(list()) do out[#out + 1] = rec end
	sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
	return out
end

-- The records of one guild (its id), oldest first.
function A:OfGuild(gid)
	local out = {}
	for _, rec in ipairs(self:List()) do if rec.gid == gid then out[#out + 1] = rec end end
	return out
end

function A:OpenCount(now)
	local n = 0
	now = now or serverNow()
	for _, rec in pairs(list()) do if A.IsOpen((A.Effective(rec, now))) then n = n + 1 end end
	return n
end

-- Drops closed records past HISTORY (a decline and an expiry stay, without the message) and keeps MAX_RECORDS.
function A:Prune(now)
	now = now or serverNow()
	local l = list()
	local dropped = 0
	for id, rec in pairs(l) do
		local st, why = A.Effective(rec, now)
		if A.IsFinal(st) and (rec.su or rec.at) + A.HISTORY <= now then
			if A.Objection(rec, now) == "never" then
				rec.m, rec.via, rec.ct = nil, nil, nil
			elseif not rec.wd then
				l[id] = nil
				dropped = dropped + 1
			end
		end
	end
	local all = self:List()
	local i = 1
	while #all - dropped > A.MAX_RECORDS and i <= #all do
		local rec = all[i]
		if not A.IsOpen((A.Effective(rec, now))) and A.Objection(rec, now) ~= "never" then
			l[rec.id] = nil
			dropped = dropped + 1
		end
		i = i + 1
	end
	return dropped
end

local function changed(rec, old, notify)
	if old ~= rec.st then
		emit("APPLICATION_CHANGED", rec.id, rec.st, old)
		if notify then
			rec.unseen = true
			emit("APPLICATION_NOTICE", rec.id, rec.st)
		end
	end
end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

-- The guild this player would apply to: { gid, g, f, r } from a guild name (and faction) or a Discovered entry.
function A.Guild(spec)
	local D = ns.Discovery
	if type(spec) == "string" then spec = { g = spec } end
	if type(spec) ~= "table" or type(spec.g) ~= "string" or not D then return nil end
	local f = spec.f or compat().Player.Faction()
	local r = spec.r or lower(compat().Player.RealmKey())
	return { gid = spec.gid or D.GuildId(spec.g, f), g = spec.g, f = f, r = r }
end

-- Whether this player may apply to the guild `guild` (A.Guild) now: true, or false plus a reason and, for "wait", the
-- time it ends. Reasons, in the order they are checked: "off", "demo", "guild" (APP-01), "applied" (APP-02, the open
-- record as third value), "wait" (APP-03), "never" (APP-04), "busy" (APP-06), "readonly".
function A:CanApply(guild, now)
	if not A.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if inGuild() then return false, "guild" end
	now = now or serverNow()
	local recs = guild and self:OfGuild(guild.gid) or {}
	local why, untilAt = A.Strongest(recs, now)
	if why == "dup" then
		for i = #recs, 1, -1 do if A.IsOpen((A.Effective(recs[i], now))) then return false, "applied", recs[i] end end
	end
	if why then return false, why, untilAt end
	if self:OpenCount(now) >= A.OPEN_MAX then return false, "busy" end
	if ns.Config and ns.Config.IsReadOnly and ns.Config:IsReadOnly("personal") then return false, "readonly" end
	return true
end

local function newId()
	local l = list()
	for _ = 1, 20 do
		local id = format("%08x", math.random(0, 0x7fffffff) * 2 + math.random(0, 1))
		if ns.Hash and ns.Hash.RandomBytes then
			local b = ns.Hash.RandomBytes(4)
			if type(b) == "string" and #b == 4 then id = ns.Hash.ToHex(b) end
		end
		if not l[id] then return id end
	end
	return nil
end

-- The player's own character as an application carries it.
function A.ReadPlayer()
	local P = compat().Player
	local il = P.ItemLevel and P.ItemLevel()
	return { c = P.ClassID(), lv = P.Level(), il = type(il) == "number" and il > 0 and floor(il) or nil,
		who = P.FullName and P.FullName() or P.Name(), guid = P.GUID() }
end

-- Applies to `guild` (a guild name, or { g, f, gid }) with `spec` = { m = message (required), ro = roles mask, lg, dy,
-- t0, t1, via = name or { names } (the members to deliver it to; default: the players asked for that guild in this
-- session) }. Returns the record, or false plus a reason of CanApply, "message", "contact", "player", "full".
function A:Apply(guildSpec, spec)
	spec = type(spec) == "table" and spec or {}
	local guild = A.Guild(guildSpec)
	if not guild then return false, "guild" end
	local now = serverNow()
	local ok, why, info = self:CanApply(guild, now)
	if not ok then return false, why, info end
	local via = {}
	local function addVia(n)
		if A.IsName(n) and #via < A.VIA_MAX then
			for _, v in ipairs(via) do if A.FormKey(v) == A.FormKey(n) then return end end
			via[#via + 1] = n
		end
	end
	if type(spec.via) == "string" then addVia(spec.via) elseif type(spec.via) == "table" then
		for _, n in ipairs(spec.via) do addVia(n) end
	end
	if #via == 0 and ns.Discovery and ns.Discovery.AskedFor then
		for _, n in ipairs(ns.Discovery:AskedFor(guild.g)) do addVia(n) end
	end
	if #via == 0 then return false, "contact" end
	local me = A.ReadPlayer()
	if not (isInt(me.c, 1, 255) and isInt(me.lv, 1)) then return false, "player" end
	local fields, bad = A.CleanFields({ c = me.c, lv = me.lv, il = me.il, ro = spec.ro, lg = spec.lg, dy = spec.dy,
		t0 = spec.t0, t1 = spec.t1, m = spec.m, at = now }, now)
	if not fields then return false, bad end
	local id = newId()
	if not id then return false, "full" end
	local rec = fields
	rec.id, rec.gid, rec.g, rec.f, rec.r = id, guild.gid, guild.g, guild.f, guild.r
	rec.who, rec.guid, rec.ac = me.who, me.guid, A.Token(guild.gid)
	rec.st, rec.su, rec.via = "sent", now, via
	list()[id] = rec
	self:Prune(now)
	emit("APPLICATION_CHANGED", id, "sent", nil)
	emit("APPLICATION_OUTBOX", id)
	return rec
end

-- Withdraws an open application (APP-03): it becomes withdrawn now, and the withdrawal goes to the guild (`wd`).
-- Returns the record, or false plus "unknown" / "final".
function A:Withdraw(id)
	local rec = self:Get(id)
	if not rec then return false, "unknown" end
	local now = serverNow()
	if not A.IsOpen((A.Effective(rec, now))) then return false, "final" end
	local old = rec.st
	A.Transition(rec, "withdrawn", now)
	rec.wd = true
	changed(rec, old, false)
	emit("APPLICATION_OUTBOX", id)
	return rec
end

-- Puts `name` first among the contacts of `rec` (review M-12): a known name moves to the front, the oldest one goes
-- past VIA_MAX. Returns true when the list changed.
local function addContact(rec, name)
	if not A.IsName(name) then return false end
	local via, key = { name }, A.FormKey(name)
	for _, n in ipairs(rec.via or {}) do
		if A.FormKey(n) ~= key and #via < A.VIA_MAX then via[#via + 1] = n end
	end
	local old = rec.via or {}
	local same = #old == #via
	for i = 1, #via do if old[i] ~= via[i] then same = false end end
	if same then return false end
	rec.via = via
	return true
end

-- A member of guild `g` reached again with Discovery (review M-12, #454): they become the first contact of every open
-- application of this account to that guild, so the next delivery (or *Send again*) goes through them. Returns how many
-- applications changed. Nothing is sent from here.
function A:AddContact(g, name)
	if type(g) ~= "string" or not A.IsName(name) then return 0 end
	local now, n = serverNow(), 0
	for _, rec in ipairs(self:List()) do
		if type(rec.g) == "string" and lower(rec.g) == lower(g) and A.IsOpen((A.Effective(rec, now))) and not rec.wd
			and addContact(rec, name) then
			n = n + 1
			emit("APPLICATION_CHANGED", rec.id, rec.st, rec.st)
		end
	end
	return n
end

-- The member *Send again* would use for application `rec` now: the newest member of its guild asked in this session
-- (Discovery:AskedFor, so online a moment ago), or nil. Only for a "sent" application: a "received" one is with an
-- officer already.
function A:ResendVia(rec, now)
	if not (A.Enabled() and type(rec) == "table") or demo() or inGuild() then return nil end
	if A.Effective(rec, now or serverNow()) ~= "sent" or rec.wd then return nil end
	local D = ns.Discovery
	local asked = D and D.AskedFor and D:AskedFor(rec.g) or {}
	return asked[1]
end

-- *Send again through this member* (review M-12, #454): the same application (`id`, `at`, the fields) goes again, now,
-- through `name` (default: A:ResendVia). It is no new application (APP-02, APP-06 unchanged) and its expiry does not move.
-- Returns the record, or false plus "unknown", "state" (not "sent"), "contact" (nobody to send it through), "soon"
-- (RESEND_GAP), "off", "demo", "guild".
function A:SendAgain(id, name)
	if not A.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if inGuild() then return false, "guild" end
	local rec = self:Get(id)
	if not rec then return false, "unknown" end
	local now = serverNow()
	if A.Effective(rec, now) ~= "sent" or rec.wd then return false, "state" end
	if name == nil then name = self:ResendVia(rec, now) end
	if not A.IsName(name) then return false, "contact" end
	local last = state.resentAt[id]
	if last and now - last < A.RESEND_GAP then return false, "soon" end
	state.resentAt[id] = now
	addContact(rec, name)
	rec.q = nil   -- a member may have held it: this one is asked now, not after QUEUED_GAP (`qs` stays)
	emit("APPLICATION_CHANGED", id, rec.st, rec.st)
	emit("APPLICATION_RESEND", id, name)
	emit("APPLICATION_OUTBOX", id)
	say(L("APP_SENT_AGAIN"):format(rec.g, compat().ShownName(name)))
	return rec
end

-- An answer of the guild about application `id` (k = "s" of GAPPLY): state `st`, why `y`, until `u`, from an officer
-- (`officer`) or a member holding it (`q`). Returns true when the record changed.
function A:OnStatus(id, st, y, u, sender, officer)
	local rec = self:Get(id)
	if not rec or not A.IsState(st) then return false end
	local now = serverNow()
	local old = rec.st
	if officer and A.IsName(sender) then
		local ct = rec.ct or {}
		local known = false
		for _, n in ipairs(ct) do if A.FormKey(n) == A.FormKey(sender) then known = true end end
		if not known then
			table.insert(ct, 1, sender)
			while #ct > 3 do ct[#ct] = nil end
		end
		rec.ct = ct
	end
	-- review APP-01: a final answer comes only from an officer (`o`). A member who holds or passed on the application
	-- answers "sent", "received" or "refused" because the guild is closed; any other answer of theirs is not taken.
	if not officer and not (st == "sent" or st == "received" or (st == "refused" and y == "closed")) then return false end
	if rec.st == "withdrawn" and rec.wd then
		-- the guild has the withdrawal, or closed the application meanwhile: a decline or an acceptance it took first wins
		if A.IsFinal(st) then
			rec.wd = nil
			if st == "declined" or st == "accepted" or st == "notaccepted" then rec.st, rec.su, rec.y = st, now, A.WHY[y] and y or nil end
			if rec.st ~= "withdrawn" then changed(rec, old, true) end
			return true
		end
		return false
	end
	if st == "sent" then
		if rec.st == "sent" and not rec.q then
			-- `qs`: the member answers as soon as they hold it, so this is "held since" (#507); the wire carries no date
			rec.q, rec.qs = true, rec.qs or now
			emit("APPLICATION_CHANGED", id, rec.st, rec.st)
			return true
		end
		return false
	end
	if A.IsFinal(rec.st) then return false end
	local why = A.WHY[y] and y or nil
	if st == "refused" then
		rec.u = isInt(u, 1) and u or nil
	end
	local ok = A.Transition(rec, st, now, why)
	if not ok and rec.st == "sent" and A.IsFinal(st) then
		A.Transition(rec, "received", now)
		ok = A.Transition(rec, st, now, why)
	end
	if not ok then return false end
	local notify = st == "notaccepted" or st == "declined" or st == "accepted" or st == "refused"
	changed(rec, old, notify)
	if st == "notaccepted" then say(L("APP_NOT_ACCEPTED"):format(rec.g))
	elseif st == "received" then say(L("APP_RECEIVED"):format(rec.g))
	elseif st == "declined" then say(L("APP_DECLINED"):format(rec.g))
	elseif st == "refused" then
		local kind = (why == "wait" or why == "never" or why == "closed") and why or "dup"
		say(L("APP_REFUSED_" .. kind:upper()):format(rec.g, A.DayText(rec.u)))
	end
	return true
end

-- The closing cases of the applicant (SPEC-25 §15.5): the character joined the guild of an open application, which
-- becomes accepted; the open applications to the other guilds are withdrawn with the why "joined" (review APP-01): no
-- 7-day wait and no "never" after their expiry. The withdrawal reaches those guilds the next time the player is without
-- a guild (the outbox sends nothing from inside a guild), before any new application to them.
function A:CheckJoined()
	if not A.Enabled() then return 0 end
	local G = compat().Guild
	local name = G and G.GuildName and G.GuildName()
	if type(name) ~= "string" or name == "" then return 0 end
	local gid = ns.Discovery and ns.Discovery.GuildId(name, compat().Player.Faction())
	local now, n = serverNow(), 0
	for _, rec in pairs(list()) do
		if A.IsOpen((A.Effective(rec, now))) then
			local old = rec.st
			if rec.gid == gid then
				if rec.st == "sent" then A.Transition(rec, "received", now) end
				A.Transition(rec, "accepted", now, "joined")
			else
				A.Transition(rec, "withdrawn", now, "joined")
				rec.wd = true
			end
			changed(rec, old, false)
			n = n + 1
		end
	end
	return n
end

-- The messages the records need now (Net/AppDelivery.lua sends them): { kind = "a" | "p" | "w", rec } in time order.
function A:Outbox(now)
	now = now or serverNow()
	local out = {}
	if not A.Enabled() or inGuild() then return out end
	local withdrawing = {}   -- a guild with a withdrawal still to deliver gets it before a new application (APP-01)
	for _, rec in pairs(list()) do if rec.wd then withdrawing[rec.gid] = true end end
	for _, rec in ipairs(self:List()) do
		local st = A.Effective(rec, now)
		if rec.wd then out[#out + 1] = { kind = "w", rec = rec }
		elseif st == "sent" then
			if not withdrawing[rec.gid] then out[#out + 1] = { kind = "a", rec = rec } end
		elseif st == "received" then out[#out + 1] = { kind = "p", rec = rec } end
	end
	return out
end

-- The notices not seen yet (M22.2 shows them in the Accord menu), and marking them seen.
function A:Unseen()
	local out = {}
	for _, rec in ipairs(self:List()) do if rec.unseen then out[#out + 1] = rec end end
	return out
end
function A:MarkSeen(id)
	local rec = self:Get(id)
	if rec and rec.unseen then rec.unseen = nil emit("APPLICATION_CHANGED", id, rec.st, rec.st) end
end

function A:Reset() state.memory, state.checked, state.resentAt = nil, nil, {} end

function A:DebugLines()
	local counts, now = {}, serverNow()
	for _, rec in pairs(list()) do
		local st = A.Effective(rec, now)
		counts[st] = (counts[st] or 0) + 1
	end
	local parts = {}
	for _, s in ipairs(A.STATES) do if counts[s] then parts[#parts + 1] = s .. " " .. counts[s] end end
	return { ("Applications (mine): %s; open %d"):format(#parts > 0 and table.concat(parts, ", ") or "-", self:OpenCount(now)) }
end

if ns.addon then
	ns.addon.Applications = A
	if ns.Bus then
		ns.Bus:On("GUILD_CHANGED", function(key) if key then A:CheckJoined() end end)
		-- review M-12: a member of the guild reached again becomes a contact of the open application to it
		ns.Bus:On("DISCOVERY_UPDATED", function(request)
			if A.Enabled() and type(request) == "table" and (request.status == "data" or request.status == "none") then
				A:AddContact(request.guildName, request.name)
			end
		end)
	end
end
