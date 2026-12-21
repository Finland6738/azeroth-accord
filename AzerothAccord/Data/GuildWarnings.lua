-- GuildWarnings: the warnings of the guild events and the number of them (M32.9; SPEC-30 §6.1, §7.2, §8, §11; EVT-03, EVT-04, EVT-08,
-- EVT-48 to EVT-51, EVT-54; Q295, Q296). Lua 5.1. OFF until the second release of M32: Core/Features.lua `schedule`, and only on the new
-- sync engine. The page: UI/Warnings.lua; the line of the member card and the column of the Roster: UI/Warnings.lua too.
--
-- A warning is two records written together, on two shelves:
--   W:<officer>:<n> in `eventlog` (Data/GuildEventLog.lua has its fields): the character, the kind, what happened, the event; for officers only.
--   K:<officer>:<n> in `events` (Data/GuildEvents.lua): the mark of the number, c = the character and nothing else; for everybody.
-- The number of a player (EVT-50) is how many marks of all their characters (Accounts:ProvedChars) have not ended. A mark ends by itself 90 days
-- after it was written (GuildEvents.MARK_DAYS, Q296), on every client on the same day, with no message. Taking a warning back (EVT-49) writes
-- the warning again with who, when and why, and deletes its mark: it stops counting at once and stays in the register until its end (180 days).
-- Nobody deletes a warning by hand. When warning and mark do not agree (EVT-51, one of the two writes failed) the officers' page says so and
-- Repair puts it right: a mark for a warning that counts and has none (it counts 90 days from the repair), no mark for one taken back or missing.
-- Nothing is decided by itself about a person (EVT-08): no severity, no threshold, no measure; a page shows, an officer's click decides.
--
-- What the warned player reads (EVT-54, Q295): the kind, the event, the date and the text of their own warnings, never the officer's name, the
-- reason of a taking back or the attendance. An officer's computer whispers them (message WARN) to a character of that player's account that is
-- online with the addon, until that computer answers that it has it (a silence doubles the wait, up to an hour); taken back, the same with b = true, and the text of why stays with the
-- officers. Each officer's computer remembers what was answered to it (Officer:Data().warnSent, gone with OFF-10): a player hears a warning at
-- most once from each officer's computer, and keeps it once.
--   officer -> player   k = "w"  { r = reference (a hash of the warning's name: the officer is not in it), c = the character, w = kind,
--                                  n = text, d = the date, h and s = the title and the start of the event (both or none), b = true: taken back }
--   player -> officer   k = "a"  { r, b }
-- The player's computer takes it only by whisper, only from an officer of its roster, only for a character of its own account, and keeps it in
-- GuildKey:Data().warned[r] = { k, n, d, h, s, b, at } (BOOK_MAX at most; gone 180 days after `d`); never in the backup, never sent again.
-- The notice `events.warned` (Data/GuildEventNotices.lua registers the kind) says that one came or was taken back, without its words.
--
--   GuildWarnings.Enabled(), .CanSee() (an officer for the game; never a rank chosen for the events), .Ref(id), .Count(guid, t)
--   GuildWarnings:List() -> rows (officers)       :Of(guid) -> the rows of that player (EVT-48)
--   GuildWarnings:Give(char, kind, text, eventKey) -> warning | nil, reason [, the warning: "mark" when only the mark failed]
--   GuildWarnings:TakeBack(id, why) -> warning | nil, reason       :Disagree() -> { { id, fix = "mark" | "unmark" } }     :Repair() -> count
--   GuildWarnings:Mine() -> the own warnings received, newest first      :Deliver() (the ticker), :OnMessage(msg, sender, dist)
-- Reasons: "off", "demo", "guild", "authority", "roster", "player", "kind", "text", "why", "event", "missing", "back", or of Store:Put.
-- Bus: GUILD_WARNINGS_CHANGED(). /accord debug: counts only, never a name or a text.
local ADDON_NAME, ns = ...
ns = ns or {}
local GW = {}
ns.GuildWarnings, ns.modules = GW, ns.modules or {}
ns.modules.GuildWarnings = GW

local type, pairs, ipairs, next, tostring, floor = type, pairs, ipairs, next, tostring, math.floor
local DAY = 86400

GW.KINDS = { "n", "l", "b", "o" }   -- did not come, late without a word, behaviour, other: the order of the form
GW.WORDS = { n = "WRN_KIND_N", l = "WRN_KIND_L", b = "WRN_KIND_B", o = "WRN_KIND_O" }
GW.GRACE = 600                      -- seconds: a record younger than this may still have its other half on the way
GW.SETTLE = 600                     -- seconds after the login: before it the register may still be coming
GW.TICK = 30                        -- seconds between two looks for a warning to whisper
GW.WAIT = 90                        -- seconds a whisper waits for its answer; each silence doubles it, up to WAIT_MAX
GW.WAIT_MAX = 3600                  -- a computer that never answers (a version before M32.9) hears it once an hour at most
GW.BOOK_MAX = 50
GW.AUTO = true                      -- the ticker whispers; a test may switch it off and call Deliver

local stats = { given = 0, back = 0, repaired = 0, sent = 0, acked = 0, received = 0, ignored = 0 }
local waiting = {}                  -- ref .. state -> the time a whisper left (in memory)
local startedAt                     -- Compat.Now() of the login or of the last change of guild
local marks                         -- the cache of the marks: { { id, c, rec } } or nil when it must be read again

local function GE() return ns.GuildEvents end
local function EL() return ns.GuildEventLog end
local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat().Player.GUID() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function isGUID(v) return type(v) == "string" and #v <= 40 and v:find("^Player%-%d+%-%x+$") ~= nil end

function GW.Enabled() return GE() ~= nil and GE().Enabled() end
function GW.CanSee() return GW.Enabled() and ns.Officer ~= nil and ns.Officer.CanSee("warnings") end

-- The reference of a warning on the wire and in the player's book: its name says the officer, the reference does not.
function GW.Ref(id) return ("%08x"):format((ns.Hash and ns.Hash.Fast(tostring(id)) or 0) % 4294967296) end
function GW.MarkId(id) return (tostring(id):gsub("^W:", "K:")) end
function GW.WarningId(id) return (tostring(id):gsub("^K:", "W:")) end
function GW.CountDays() return GE().MARK_DAYS end

---------------------------------------------------------------------------------------------------------------------
-- The number (EVT-50): for everybody
---------------------------------------------------------------------------------------------------------------------
local function readMarks()
	if marks then return marks end
	marks = {}
	for id, rec in pairs(GW.Enabled() and store():Records(GE().SET) or {}) do
		if id:sub(1, 2) == "K:" and type(rec) == "table" and rec.del == nil and isGUID(rec.c) then marks[#marks + 1] = { id = id, c = rec.c, rec = rec } end
	end
	return marks
end

local function alive(rec, t) return type(rec) == "table" and rec.del == nil and not GE().Expired(rec, t) end

-- The live mark of a warning, or nil.
function GW.Mark(id, t)
	local rec = GW.Enabled() and store():Get(GE().SET, GW.MarkId(id)) or nil
	return alive(rec, t or now()) and rec or nil
end

-- How many marks of the player of `guid` have not ended at `t` (default now): one number over all their characters.
function GW.Count(guid, t)
	if not GW.Enabled() or not isGUID(guid) then return 0 end
	t = t or now()
	local chars = {}
	for _, g in ipairs(ns.Accounts and ns.Accounts:ProvedChars(guid) or { guid }) do chars[g] = true end
	chars[guid] = true
	local n = 0
	for _, m in ipairs(readMarks()) do if chars[m.c] and not GE().Expired(m.rec, t) then n = n + 1 end end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- The register: officers only
---------------------------------------------------------------------------------------------------------------------
local function liveWarning(rec, t) return type(rec) == "table" and rec.del == nil and not EL().Expired(rec, t) end

function GW:Get(id)
	local rec = GW.CanSee() and type(id) == "string" and id:sub(1, 2) == "W:" and store():Get(EL().SET, id) or nil
	return liveWarning(rec, now()) and rec or nil
end

local function row(id, rec, t)
	local mark = GW.Mark(id, t)
	local x = {
		id = id, rec = rec, char = rec.c, kind = rec.k, text = rec.n, at = rec.d, officer = id:match("^W:(Player%-%d+%-%x+):"),
		event = rec.e and { key = rec.e, title = rec.h, start = rec.s } or nil, back = rec.b ~= nil, backBy = rec.b, backAt = rec.z, why = rec.y,
		mark = mark, counting = mark ~= nil, ends = (rec.d or 0) + EL().DAYS * DAY,
	}
	x.till = mark and (mark.time or rec.d) + GW.CountDays() * DAY or not x.back and rec.d + GW.CountDays() * DAY or nil
	return x
end

-- Every warning of the register, the newest first.
function GW:List()
	local out, t = {}, now()
	if not GW.CanSee() then return out end
	for id, rec in pairs(store():Records(EL().SET)) do
		if id:sub(1, 2) == "W:" and liveWarning(rec, t) then out[#out + 1] = row(id, rec, t) end
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
	return out
end

-- The warnings of the player of `guid`, over all their characters (EVT-48: the form shows them first).
function GW:Of(guid)
	local chars, out = {}, {}
	if not isGUID(guid) then return out end
	for _, g in ipairs(ns.Accounts and ns.Accounts:ProvedChars(guid) or { guid }) do chars[g] = true end
	chars[guid] = true
	for _, x in ipairs(self:List()) do if chars[x.char] then out[#out + 1] = x end end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
local function refuse(why, more) return nil, why, more end

local function here()
	if not GW.Enabled() then return false, "off" end
	if ns.Demo ~= nil and ns.Demo:IsActive() then return false, "demo" end
	if ns.GuildKey == nil or ns.GuildKey:Current() == nil then return false, "guild" end
	if not GW.CanSee() then return false, "authority" end
	if not me() then return false, "player" end
	if not store():RosterReady() then return false, "roster" end
	return true
end

local function clean(text, max)
	if type(text) ~= "string" then return nil end
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" or not ns.Handbook.IsClean(text) or select(2, text:gsub("[^\128-\191]", "")) > max then return nil end
	return text
end

-- EVT-48: an officer gives a warning to one character of a player. The page asks for the second click; this writes both records, the warning first.
function GW:Give(char, kind, text, eventKey)
	local ok, why = here()
	if not ok then return refuse(why) end
	if not (isGUID(char) and ns.Roster:ByGUID(char)) then return refuse("player") end
	if not EL().WARNING_KINDS[kind] then return refuse("kind") end
	text = clean(text, EL().WARNING_TEXT)
	if not text then return refuse("text") end
	local body = { c = char, k = kind, n = text, d = now() }
	if eventKey ~= nil and eventKey ~= "" then
		local e = GE():Event(eventKey)
		local kept = not e and EL():Get(eventKey)
		if not (e or kept) then return refuse("event") end
		body.e, body.h, body.s = eventKey, e and e.n or kept.n, e and e.s or kept.s
	end
	-- the second of the day it is written in, as the events: two computers of one officer do not take the same number
	local num, mine = floor(now()) % DAY + 1, me()
	local function used() return store():Get(EL().SET, ("W:%s:%d"):format(mine, num)) or store():Get(GE().SET, ("K:%s:%d"):format(mine, num)) end
	while used() do num = num % 99999 + 1 end
	local id = ("W:%s:%d"):format(mine, num)
	local rec, err = store():Put(EL().SET, id, body)
	if not rec then return refuse(err) end
	stats.given = stats.given + 1
	local mark, merr = store():Put(GE().SET, GW.MarkId(id), { c = char })
	marks = nil
	emit("GUILD_WARNINGS_CHANGED")
	if not mark then return rec, "mark", merr end   -- EVT-51: the page says that the number and the register do not agree
	return rec
end

-- EVT-49: taken back with why; it stops counting at once (its mark goes) and stays in the register.
function GW:TakeBack(id, why)
	local ok, reason = here()
	if not ok then return refuse(reason) end
	local rec = self:Get(id)
	if not rec then return refuse("missing") end
	if rec.b ~= nil then return refuse("back") end
	why = clean(why, EL().WARNING_WHY)
	if not why then return refuse("why") end
	local body = {}
	for _, k in ipairs({ "c", "k", "n", "d", "e", "h", "s" }) do body[k] = rec[k] end
	body.b, body.z, body.y = me(), now(), why
	local out, err = store():Put(EL().SET, id, body)
	if not out then return refuse(err) end
	stats.back = stats.back + 1
	if GW.Mark(id) then store():Put(GE().SET, GW.MarkId(id), { del = true }) end
	marks = nil
	emit("GUILD_WARNINGS_CHANGED")
	return out
end

-- EVT-51: what does not agree, once both halves had the time to arrive. A mark whose warning is not here at all is said only when this computer
-- has been in the guild long enough to have the register: deleting it is what the repair would do.
function GW:Disagree(t)
	local out = {}
	if not GW.CanSee() then return out end
	t = t or now()
	local settled = startedAt ~= nil and compat().Now() - startedAt >= GW.SETTLE
	local seen = {}
	for _, x in ipairs(self:List()) do
		seen[GW.MarkId(x.id)] = true
		local young = t - (x.rec.time or 0) < GW.GRACE
		if not young and not x.back and not x.mark and t < x.at + GW.CountDays() * DAY then out[#out + 1] = { id = x.id, fix = "mark", char = x.char }
		elseif not young and x.back and x.mark then out[#out + 1] = { id = x.id, fix = "unmark", char = x.char } end
	end
	if settled then
		for _, m in ipairs(readMarks()) do
			if not seen[m.id] and alive(m.rec, t) and t - (m.rec.time or 0) >= GW.GRACE then out[#out + 1] = { id = GW.WarningId(m.id), fix = "unmark", char = m.c } end
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- One click puts right everything that Disagree says. Returns how many records it wrote.
function GW:Repair()
	local ok = here()
	if not ok then return 0 end
	local n = 0
	for _, d in ipairs(self:Disagree()) do
		local body = d.fix == "mark" and { c = d.char } or { del = true }
		if store():Put(GE().SET, GW.MarkId(d.id), body) then n = n + 1 end
	end
	stats.repaired = stats.repaired + n
	marks = nil
	if n > 0 then emit("GUILD_WARNINGS_CHANGED") end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- What the warned player reads (EVT-54, Q295)
---------------------------------------------------------------------------------------------------------------------
function GW.Book(create)
	local data = ns.GuildKey and ns.GuildKey:Current() and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.warned) ~= "table" then
		if not create then return nil end
		data.warned = {}
	end
	return data.warned
end

local function prune(book, t)
	local list = {}
	for ref, w in pairs(book) do
		if type(w) ~= "table" or type(w.d) ~= "number" or t >= w.d + EL().DAYS * DAY then book[ref] = nil else list[#list + 1] = { ref = ref, d = w.d } end
	end
	table.sort(list, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.ref < b.ref end)
	for i = 1, #list - GW.BOOK_MAX do book[list[i].ref] = nil end
end

-- The own warnings received, the newest first: { ref, kind, text, at, event = { title, start } | nil, back, till }.
function GW:Mine()
	local out, book, t = {}, GW.Enabled() and GW.Book(), now()
	for ref, w in pairs(book or {}) do
		if type(w) == "table" and type(w.d) == "number" and t < w.d + EL().DAYS * DAY then
			out[#out + 1] = { ref = ref, kind = w.k, text = w.n, at = w.d, event = w.h and { title = w.h, start = w.s } or nil, back = w.b == true,
				till = not w.b and w.d + GW.CountDays() * DAY or nil }
		end
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.ref < b.ref end)
	return out
end

-- What an officer's computer whispers: only the fields EVT-54 allows.
function GW.Message(id, rec)
	return { t = "WARN", k = "w", r = GW.Ref(id), c = rec.c, w = rec.k, n = rec.n, d = rec.d, h = rec.h, s = rec.h and rec.s or nil, b = rec.b ~= nil or nil }
end

local function valid(msg)
	if type(msg.r) ~= "string" or not msg.r:find("^%x%x%x%x%x%x%x%x$") or not isGUID(msg.c) or not EL().WARNING_KINDS[msg.w] then return false end
	if type(msg.d) ~= "number" or msg.d ~= floor(msg.d) or msg.d < 1 or msg.d > now() + 300 then return false end
	if clean(msg.n, EL().WARNING_TEXT) ~= msg.n or (msg.b ~= nil and msg.b ~= true) then return false end
	if (msg.h == nil) ~= (msg.s == nil) then return false end
	return msg.h == nil or clean(msg.h, GE().TITLE_MAX) == msg.h and type(msg.s) == "number" and msg.s == floor(msg.s) and msg.s >= 1
end

local function own(char)
	if char == me() then return true end
	return ns.Accounts ~= nil and ns.Accounts:OwnGUIDs()[char] == true
end

-- Files what came: true when it is kept (now or before). A new warning, or one taken back, is said by the notice.
local function file(msg)
	local book = GW.Book(true)
	if not book then return false end
	local had = book[msg.r]
	if had and (had.b == true or not msg.b) then return true end   -- already here; a taken back one never counts again
	book[msg.r] = { k = msg.w, n = msg.n, d = msg.d, h = msg.h, s = msg.s, b = msg.b, at = now() }
	prune(book, now())
	stats.received = stats.received + 1
	emit("GUILD_WARNINGS_CHANGED")
	if ns.Notify and ns.Notify.Post then
		ns.Notify:Post("events", "warned", { key = "warned:" .. msg.r .. (msg.b and ":b" or ""), text = msg.b and "EVT_NOTICE_WARNED_BACK" or "EVT_NOTICE_WARNED", view = "roster" })
	end
	return true
end
GW.File = file

-- The player's side of a WARN, and the officer's side of its answer.
function GW:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" or msg.t ~= "WARN" then return end
	if dist ~= "WHISPER" or not GW.Enabled() or not (ns.GuildKey and ns.GuildKey:Current()) then stats.ignored = stats.ignored + 1 return end
	local member = store():Member(sender)
	if msg.k == "w" then
		if not (member and member.officer) or not valid(msg) or not own(msg.c) then stats.ignored = stats.ignored + 1 return end
		if file(msg) and ns.Transport then ns.Transport:Send("WHISPER", { t = "WARN", k = "a", r = msg.r, b = msg.b }, { target = sender, ttl = 60 }) end
	elseif msg.k == "a" then
		local o = GW.CanSee() and type(msg.r) == "string" and ns.Officer:Data()
		if not o then stats.ignored = stats.ignored + 1 return end
		local state = msg.b and "b" or "w"
		local sent = waiting[msg.r .. state]
		if not (sent and sent.to and member and member.guid == sent.to) then stats.ignored = stats.ignored + 1 return end
		waiting[msg.r .. state] = nil
		o.warnSent = type(o.warnSent) == "table" and o.warnSent or {}
		o.warnSent[msg.r] = { s = state, e = sent.ends }
		stats.acked = stats.acked + 1
	else
		stats.ignored = stats.ignored + 1
	end
end

-- The character of the warned player's account that is online with the addon: "self" when it is this account.
local function reach(char)
	local chars = {}
	for _, g in ipairs(ns.Accounts and ns.Accounts:ProofChars(char) or { char }) do chars[g] = true end
	chars[char] = true
	if chars[me()] or own(char) then return "self" end
	local best, guid
	for name, p in pairs(ns.Sync and ns.Sync:Peers() or {}) do
		if chars[p.guid] and (not best or name < best) then best, guid = name, p.guid end
	end
	return best, guid
end

-- An officer's computer: each warning of the register that this computer has not had answered yet, to an online character of its player.
-- Not in a fight or an instance. Returns how many whispers left.
function GW:Deliver()
	if not GW.CanSee() or not store():RosterReady() then return 0 end
	if compat().InCombat() or compat().InInstance() then return 0 end
	local o = ns.Officer:Data()
	if not o then return 0 end
	o.warnSent = type(o.warnSent) == "table" and o.warnSent or {}
	local t, clock, n, keep = now(), compat().Now(), 0, {}
	for _, x in ipairs(self:List()) do
		local ref, state = GW.Ref(x.id), x.back and "b" or "w"
		keep[ref] = true
		local done = o.warnSent[ref]
		local sent = waiting[ref .. state]
		local gap = sent and math.min(GW.WAIT * 2 ^ (sent.tries - 1), GW.WAIT_MAX) or 0
		if not (type(done) == "table" and (done.s == state or done.s == "b")) and not (sent and clock - sent.at < gap) then
			local to, guid = reach(x.char)
			if to == "self" then
				local msg = GW.Message(x.id, x.rec)
				if file(msg) then o.warnSent[ref] = { s = state, e = x.ends } end
			elseif to and ns.Transport then
				waiting[ref .. state] = { at = clock, to = guid, ends = x.ends, tries = (sent and sent.tries or 0) + 1 }
				ns.Transport:Send("WHISPER", GW.Message(x.id, x.rec), { target = to, ttl = 60 })
				stats.sent, n = stats.sent + 1, n + 1
			end
		end
	end
	for ref, done in pairs(o.warnSent) do   -- what has left the register is forgotten
		if not keep[ref] and not (type(done) == "table" and type(done.e) == "number" and t < done.e) then o.warnSent[ref] = nil end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Debug, wiring
---------------------------------------------------------------------------------------------------------------------
function GW:DebugLines()
	if not GW.Enabled() then return {} end
	local lines = { ("GuildWarnings: %d mark(s) live, %d received kept here; %d whispered, %d answered, %d ignored"):format(
		#readMarks(), #self:Mine(), stats.sent, stats.acked, stats.ignored) }
	if GW.CanSee() then
		lines[#lines + 1] = ("GuildWarnings: %d in the register, %d not agreeing; %d given, %d taken back, %d repaired this session"):format(
			#self:List(), #self:Disagree(), stats.given, stats.back, stats.repaired)
	end
	return lines
end

function GW.Stats() return stats end
function GW.Reset() marks, waiting, startedAt = nil, {}, compat() and compat().Now() or nil end

if ns.Codec then ns.Codec:RegisterType("WARN", { k = "string", r = "string" }) end   -- a version before M32.9 drops it unread ("type")

if ns.addon then
	ns.addon.GuildWarnings = GW
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == "events" and (type(id) ~= "string" or id:sub(1, 2) == "K:") then marks = nil emit("GUILD_WARNINGS_CHANGED")
			elseif set == "eventlog" and (type(id) ~= "string" or id:sub(1, 2) == "W:") then emit("GUILD_WARNINGS_CHANGED") end
		end)
		ns.Bus:On("ACCOUNTS_UPDATED", function() emit("GUILD_WARNINGS_CHANGED") end)
		ns.Bus:On("OFFICER_PURGED", function() waiting = {} emit("GUILD_WARNINGS_CHANGED") end)
		ns.Bus:On("GUILD_CHANGED", function() GW.Reset() end)
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist) if type(msg) == "table" and msg.t == "WARN" then GW:OnMessage(msg, sender, dist) end end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("GuildWarnings", function() return GW:DebugLines() end) end
			startedAt = startedAt or compat().Now()
			compat().NewTicker(GW.TICK, function() if GW.AUTO and GW.Enabled() then GW:Deliver() end end)
		end)
	end
end
