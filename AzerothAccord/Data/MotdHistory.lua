-- MotdHistory: the history of the guild message (MOTD), the set `motd` (M14.3; SPEC-18 §4, MOTD-01..MOTD-04;
-- SPEC-10 Q58; ADR 0029). Lua 5.1.
--
-- Accord only reads the message from the game and never sets it (BUL-01). The game does not say who changed it, so the
-- history says when a client saw each message, never who wrote it. An ordinary set of the guild (GUILD, with the
-- summary kind `bt`, SPEC-18 §9.2) with two kinds of record:
--   M:<8 hex Hash.Fast(text)>:<day of at>   { text, at, after? }   a message, written once by any member that saw it
--                                           (rev 1, never changed). The id comes from the content: two clients that saw
--                                           the same change the same day keep one entry
--   X:<entry id>                            { del? }   an officer hid the entry for everyone (NET-12); del: shown again
-- A change seen while playing (GUILD_MOTD more than LOGIN_QUIET s after login) is recorded after a short wait: officers
-- first, members later, nobody if the entry arrived meanwhile. A change made while this account was away is looked for
-- LOGIN_DELAY s after the first summary exchange, so the others' history has arrived; it carries `after`, when this
-- account last saw the old text. An entry goes KEEP_DAYS after the day in its id, its hiding with it; SHOWN are shown.
--
--   MotdHistory.Clean(text), MotdHistory.Id(text, at), MotdHistory.Parse(id), MotdHistory.ValidRecord(rec)
--   MotdHistory:Current()      the message the game shows now (cleaned), or nil when the client does not say
--   MotdHistory:List(opts)     opts = { search, t }: the rows a viewer sees, newest first
--   MotdHistory:Since()        when the history this viewer sees starts, or nil
--   MotdHistory:Hide(ids), MotdHistory:Restore(ids)      officers; true, or nil and why
-- Local data, never sent (GuildKey:Data().bulletin): { motdSeen, motdAt, motdHere = { [id] = at } }.
-- Switch: Core/Features.lua "bulletin" (store def `feature = "bulletin"`). Bus: MOTD_CHANGED(text),
-- MOTD_HISTORY_CHANGED().
local ADDON_NAME, ns = ...
ns = ns or {}
local function Fold(s) return ns.Normalize.Fold(s) end   -- search without case, Cyrillic and accents too (L10N-04)
local Motd = {}
ns.MotdHistory, ns.modules = Motd, ns.modules or {}
ns.modules.MotdHistory = Motd

local type, pairs, ipairs, tostring, floor, random = type, pairs, ipairs, tostring, math.floor, math.random
local sort, concat = table.sort, table.concat
local format = string.format
local DAY, HOUR = 86400, 3600

Motd.SET = "motd"
Motd.TEXT_MAX = 255            -- bytes
Motd.KEEP_DAYS = 180           -- after `at` (the day in the id)
Motd.SHOWN = 100
Motd.LOGIN_QUIET = 60          -- seconds after login in which GUILD_MOTD is a reading, not a change
Motd.LOGIN_DELAY = 120         -- seconds after the first summary exchange before the login check
Motd.OFFICER_WAIT = { 2, 10 }  -- seconds an officer waits before writing
Motd.MEMBER_WAIT = { 20, 90 }  -- seconds a member waits
Motd.SAME_DAYS = 30            -- at login: no new entry for a text recorded in the last days
Motd.AT_SLACK = DAY            -- `at` at most this long before the record's time
Motd.PER_DAY = 3               -- entries of one author for one day of `at` (MOTD-03)
Motd.PER_HOUR = 10             -- new entries received from one author in an hour
Motd.ENTRY_BYTES = 512         -- estimated sizes (Config.EstimateSize)
Motd.HIDE_BYTES = 192

local ENTRY_FIELDS = { id = true, author = true, rev = true, time = true, text = true, at = true, after = true }
local HIDE_FIELDS = { id = true, author = true, rev = true, time = true, del = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function unsure() return ns.Role ~= nil and ns.Role.Unsure ~= nil and ns.Role:Unsure() end   -- #683
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function dayOf(t) return ns.Timeline.DayOf(t) end

function Motd.Enabled() return ns.Features ~= nil and ns.Features.On("bulletin") end

---------------------------------------------------------------------------------------------------------------------
-- Texts and ids
---------------------------------------------------------------------------------------------------------------------
-- The text as an entry keeps it, the same on every client: without colour codes and links (their label stays), without
-- control characters and "|" (SPEC-15 §4.4), one line, trimmed, at most TEXT_MAX bytes at a character boundary.
function Motd.Clean(value)
	if type(value) ~= "string" then return "" end
	value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|r", "")
	value = value:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if #value > Motd.TEXT_MAX then
		value = ns.Timeline.Clean(value, Motd.TEXT_MAX):gsub(" $", "")
	end
	return value
end

function Motd.Id(text, at)
	local h = ns.Hash.Fast(text)
	return format("M:%04x%04x:%d", floor(h / 65536), h % 65536, dayOf(at))
end

function Motd.HideId(id) return "X:" .. tostring(id) end

-- "M" or "X" and the day in the id; nil for anything else.
function Motd.Parse(id)
	if type(id) ~= "string" then return nil end
	local kind, hash, day = "M", id:match("^M:(%x+):(%d+)$")
	if not hash then
		kind, hash, day = "X", id:match("^X:M:(%x+):(%d+)$")
	end
	if not hash or #hash ~= 8 or #day ~= 8 or hash:find("%u") then return nil end
	day = tonumber(day)
	if not ns.Timeline.DayNumber(day) then return nil end
	return kind, day
end

---------------------------------------------------------------------------------------------------------------------
-- Trust: the rules Net/Store.lua applies (MOTD-01..MOTD-04)
---------------------------------------------------------------------------------------------------------------------
local function onlyFields(rec, fields)
	for k in pairs(rec) do if not fields[k] then return false end end
	return true
end

ns.Store.Define("motd", {   -- the history of the guild message (M14.3, SPEC-18 §4): "M:<hash>:<day>" a message
	feature = "bulletin",                      -- a member saw, "X:<id>" an officer hid it
	maxBytes = 512,                            -- an entry; "X:" is held smaller by MotdHistory.ValidRecord
	authority = function(rec) return Motd.Authority(rec) end,   -- "X:" (NET-12)
	authorAny = true,                          -- a hiding stays valid after its officer was demoted
	owner = function(rec) return Motd.ValidRecord(rec) end,
	transition = function(held, rec) return Motd.Transition(held, rec) end,   -- "locked"
	rate = function(rec) return Motd.Within(rec) end,   -- MOTD-03
	keepDeleted = true,                        -- "shown again" (del) lasts as long as its entry
	expires = function(rec, t) return Motd.Expired(rec, t) end,   -- 180 days
})

function Motd.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind = Motd.Parse(rec.id)
	if kind == "X" then
		return onlyFields(rec, HIDE_FIELDS) and (rec.del == nil or rec.del == true)
			and ns.Config.EstimateSize(rec) <= Motd.HIDE_BYTES
	end
	if kind ~= "M" or not onlyFields(rec, ENTRY_FIELDS) or rec.rev ~= 1 then return false end
	local text, at, after, t = rec.text, rec.at, rec.after, rec.time
	if not (type(text) == "string" and #text <= Motd.TEXT_MAX and text == Motd.Clean(text)) then return false end
	if not (type(t) == "number" and type(at) == "number" and at == floor(at) and at > 0 and at <= t
		and at >= t - Motd.AT_SLACK) then
		return false
	end
	if after ~= nil and not (type(after) == "number" and after == floor(after) and after > 0 and after < at) then
		return false
	end
	return rec.id == Motd.Id(text, at) and ns.Config.EstimateSize(rec) <= Motd.ENTRY_BYTES
end

-- true for the records only officers write (NET-12).
function Motd.Authority(rec)
	return type(rec) == "table" and Motd.Parse(rec.id) == "X"
end

function Motd.Transition(held, rec)
	if Motd.Parse(rec.id) == "M" and type(held) == "table" and held.text ~= rec.text then return false, "locked" end
	return true
end

function Motd.Expired(rec, t)
	local kind, day = Motd.Parse(type(rec) == "table" and rec.id or nil)
	if not kind then return true end
	return (ns.Timeline.DayNumber(day) + 1) * DAY <= t - Motd.KEEP_DAYS * DAY
end

-- The entries of `author` held for the day of `at`, the record `skip` not counted.
local function ofDay(author, day, skip)
	local n = 0
	for id, rec in pairs(store():Records(Motd.SET)) do
		local kind, d = Motd.Parse(id)
		if kind == "M" and d == day and id ~= skip and rec.author == author then n = n + 1 end
	end
	return n
end

local received = {}   -- author -> times of the recent entries accepted from it

function Motd.Within(rec)
	if type(rec) ~= "table" then return true end
	local kind, day = Motd.Parse(rec.id)
	if kind ~= "M" then return true end
	if ofDay(rec.author, day, rec.id) >= Motd.PER_DAY then return false end
	local t, at = now(), rec.time or 0
	if at <= t - HOUR then return true end
	local keep = {}
	for _, x in ipairs(received[rec.author] or {}) do if x > t - HOUR then keep[#keep + 1] = x end end
	received[rec.author] = keep
	if #keep >= Motd.PER_HOUR then return false end
	keep[#keep + 1] = at
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Local data (never sent) and the session
---------------------------------------------------------------------------------------------------------------------
local function bookOf()
	local data = Motd.Enabled() and inGuild() and ns.GuildKey:Data() or nil
	if not data then return nil end
	if type(data.bulletin) ~= "table" then data.bulletin = {} end
	local b = data.bulletin
	if type(b.motdHere) ~= "table" then b.motdHere = {} end
	return b
end
Motd.Book = bookOf

local epoch = 0
local session, stats
local loginAt   -- when this character logged in; used once, by the first guild of the login

local function newSession()
	epoch = epoch + 1
	session = { start = nil, current = nil, checked = false, hello = false, pending = {} }
	stats = { written = 0, avoided = 0, readAt = nil }
	received = {}
end
newSession()

-- The message the game gives, cleaned, or nil when the client does not say (or does not give the guild for a moment).
local function read()
	if unsure() then return nil end
	local text = compat().Guild.Motd()
	if text == nil then return nil end
	stats.readAt = now()
	return Motd.Clean(text)
end

-- This session saw `text`: the views learn about a new one.
local function setCurrent(text)
	if session.current == text then return end
	session.current = text
	emit("MOTD_CHANGED", text)
end

-- After the login check every reading moves what this account saw last.
local function remember(text, t)
	local b = bookOf()
	if b and not demo() then b.motdSeen, b.motdAt = text, floor(t) end
end

---------------------------------------------------------------------------------------------------------------------
-- Writing (§4.3)
---------------------------------------------------------------------------------------------------------------------
local function entries()
	local out = {}
	for id, rec in pairs(store():Records(Motd.SET)) do
		if Motd.Parse(id) == "M" and type(rec) == "table" and Motd.ValidRecord(rec) then out[#out + 1] = rec end
	end
	return out
end

local function hiding(id)
	local x = store():Get(Motd.SET, Motd.HideId(id))
	return x ~= nil and x.del == nil and Motd.ValidRecord(x)
end

local function recorded(text, since)
	for _, rec in ipairs(entries()) do
		if rec.text == text and rec.at >= since then return true end
	end
	return false
end

-- A change this client saw: written after a wait, unless the entry arrives (or is hidden) meanwhile. `mode`: "live",
-- "login" (also skipped when the same text was recorded in the last SAME_DAYS) or "first" (the history is empty).
local function observe(text, at, after, mode)
	at = floor(at)
	if after and after >= at then after = nil end
	local id = Motd.Id(text, at)
	local b = bookOf()
	if not b then return end
	b.motdHere[id] = b.motdHere[id] or at
	emit("MOTD_HISTORY_CHANGED")
	if session.pending[id] then return end
	if store():Get(Motd.SET, id) or hiding(id) then
		stats.avoided = stats.avoided + 1
		return
	end
	session.pending[id] = text
	local wait = officer() and Motd.OFFICER_WAIT or Motd.MEMBER_WAIT
	local mine = epoch
	local function fire()
		if mine ~= epoch then return end
		session.pending[id] = nil
		if not (Motd.Enabled() and inGuild() and me()) or demo() then return end
		local t = now()
		if store():Get(Motd.SET, id) or hiding(id) or (mode == "login" and recorded(text, t - Motd.SAME_DAYS * DAY))
			or (mode == "first" and #entries() > 0 and recorded(text, t - Motd.SAME_DAYS * DAY)) then
			stats.avoided = stats.avoided + 1
			return
		end
		-- the others would refuse more than PER_DAY of one author: another client writes this one
		if ofDay(me(), dayOf(at)) >= Motd.PER_DAY then return end
		if store():Put(Motd.SET, id, { text = text, at = at, after = after }) then stats.written = stats.written + 1 end
	end
	if not compat().After(wait[1] + random() * (wait[2] - wait[1]), fire) then fire() end
end

-- GUILD_MOTD (`arg`: the text the event carries).
function Motd:OnMotd(arg)
	if not (Motd.Enabled() and inGuild() and me()) or demo() or unsure() then return end
	local text
	if type(arg) == "string" then
		stats.readAt = now()
		text = Motd.Clean(arg)
	else
		text = read()
	end
	if text == nil then return end
	local t = now()
	if not session.start then session.start = t end
	local b = bookOf()
	if not b then return end
	local previous = session.current
	if previous == nil then previous = b.motdSeen end
	setCurrent(text)
	if t - session.start > Motd.LOGIN_QUIET and previous ~= nil and text ~= previous then
		observe(text, t, nil, "live")
	end
	if session.checked then remember(text, t) end
end

-- LOGIN_DELAY after the first summary exchange: was the message changed while this account was away?
function Motd:LoginCheck()
	if not (Motd.Enabled() and inGuild() and me()) or demo() or session.checked then return false end
	local text = read()
	local b = bookOf()
	if text == nil or not b then return false end
	local t = floor(now())
	local seen, seenAt = b.motdSeen, b.motdAt
	local held = entries()
	local newest
	for _, rec in ipairs(held) do
		if not hiding(rec.id) and (not newest or rec.at > newest.at) then newest = rec end
	end
	local pending = false
	for _, waiting in pairs(session.pending) do if waiting == text then pending = true end end
	-- an empty text with nothing seen before is a client that has no message, not a message taken away
	if not pending and not (text == "" and (seen == nil or seen == "")) then
		local after = seen ~= nil and seen ~= text and seenAt or nil
		if #held == 0 then
			observe(text, t, after, "first")
		elseif seen ~= text then
			if recorded(text, t - Motd.SAME_DAYS * DAY) or (seen == nil and newest and newest.text == text) then
				stats.avoided = stats.avoided + 1
			else
				observe(text, t, after, "login")
			end
		end
	end
	session.checked = true
	setCurrent(text)
	remember(text, t)
	return true
end

-- The first HELLO of the session went out.
function Motd:OnHello()
	if session.hello or not Motd.Enabled() then return end
	session.hello = true
	local mine = epoch
	compat().After(Motd.LOGIN_DELAY, function()
		if mine == epoch then Motd:LoginCheck() end
	end)
end

-- A session starts: with the guild of the login (counted from the login, though the guild is known a little later) and
-- when the guild changes.
function Motd:Start()
	if not (Motd.Enabled() and inGuild()) or session.start then return end
	session.start = loginAt or now()
	loginAt = nil
	local mine = epoch
	-- the message at the end of the quiet minute, for a client that got no event: a later one is compared with it
	compat().After(math.max(0, session.start + Motd.LOGIN_QUIET - now()), function()
		if mine ~= epoch or session.current ~= nil or not (Motd.Enabled() and inGuild()) then return end
		local text = read()
		if text and text ~= "" then setCurrent(text) end
	end)
end

function Motd:OnLogout()
	if not session.checked then return end
	local b = bookOf()
	if b and read() == b.motdSeen then remember(b.motdSeen, now()) end
end

function Motd:Reset() newSession() end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
function Motd:Current()
	if not (Motd.Enabled() and inGuild()) then return nil end
	local text = compat().Guild.Motd()
	if text == nil or unsure() then return session.current end
	return Motd.Clean(text)
end

local function nameOf(guid)
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e.short or e.name, e.classFile end
	local rec = store():Get("accounts", guid)
	for _, c in ipairs(rec and rec.chars or {}) do
		if type(c) == "table" and c.guid == guid and type(c.name) == "string" then return c.name, nil end
	end
	return "?", nil
end

-- Every row the viewer sees, newest first. Entries one after the other with the same text make one row, with the first
-- time; a hidden entry is a row of its own, for officers only.
local function rows(self, t)
	local out = {}
	if not (Motd.Enabled() and inGuild()) then return out end
	t = t or now()
	local b = bookOf()
	local list = {}
	for _, rec in ipairs(entries()) do
		if not Motd.Expired(rec, t) then list[#list + 1] = rec end
	end
	sort(list, function(x, y)
		if x.at ~= y.at then return x.at < y.at end
		return x.id < y.id
	end)
	local isOfficer, last = officer(), nil
	for _, rec in ipairs(list) do
		local hidden = hiding(rec.id)
		if not hidden or isOfficer then
			local row = last
			if hidden or not row or row.text ~= rec.text then
				row = { id = rec.id, ids = {}, recorders = {}, text = rec.text, at = rec.at, after = rec.after,
					hidden = hidden, here = false, current = false }
				out[#out + 1] = row
				if not hidden then last = row end
			end
			row.ids[#row.ids + 1] = rec.id
			local name, classFile = nameOf(rec.author)
			row.recorders[#row.recorders + 1] = { at = rec.at, name = name, classFile = classFile }
			if b and b.motdHere[rec.id] then row.here = true end
		end
	end
	sort(out, function(x, y)
		if x.at ~= y.at then return x.at > y.at end
		return x.id < y.id
	end)
	while #out > Motd.SHOWN do out[#out] = nil end
	local current = self:Current()
	for _, row in ipairs(out) do
		if not row.hidden and row.text == current then
			row.current = true
			break
		end
	end
	return out
end

function Motd:List(opts)
	opts = opts or {}
	local needle = type(opts.search) == "string" and opts.search ~= "" and Fold(opts.search) or nil
	local out = {}
	for _, row in ipairs(rows(self, opts.t)) do
		if not needle or Fold(row.text):find(needle, 1, true) then out[#out + 1] = row end
	end
	return out
end

-- When the history this viewer sees starts.
function Motd:Since()
	local first
	for _, row in ipairs(rows(self)) do
		if not row.hidden and (not first or row.at < first) then first = row.at end
	end
	return first
end

---------------------------------------------------------------------------------------------------------------------
-- Officers
---------------------------------------------------------------------------------------------------------------------
local function mark(ids, del)
	if not Motd.Enabled() then return nil, "off" end
	if not (me() and inGuild()) then return nil, "guild" end
	if not officer() then return nil, "authority" end
	local done = 0
	for _, id in ipairs(type(ids) == "table" and ids or { ids }) do
		if Motd.Parse(id) == "M" and store():Get(Motd.SET, id) and hiding(id) == (del == true) then
			local rec, why = store():Put(Motd.SET, Motd.HideId(id), { del = del })
			if not rec then return nil, why end
			done = done + 1
		end
	end
	if done == 0 then return nil, "missing" end
	return true
end

function Motd:Hide(ids) return mark(ids, nil) end
function Motd:Restore(ids) return mark(ids, true) end

---------------------------------------------------------------------------------------------------------------------
-- Retention, debug and wiring
---------------------------------------------------------------------------------------------------------------------
-- Forgets the local "seen here" marks of entries that expired.
function Motd:PruneLocal()
	local b = bookOf()
	if not b then return end
	local t = now()
	for id in pairs(b.motdHere) do
		if Motd.Expired({ id = id }, t) then b.motdHere[id] = nil end
	end
end

-- Counts and the time of the last reading only, never the text (SPEC-09 §6).
function Motd:DebugLines()
	local held, hidden = 0, 0
	for _, rec in ipairs(entries()) do
		held = held + 1
		if hiding(rec.id) then hidden = hidden + 1 end
	end
	local reasons = {}
	for why, n in pairs(store().stats.bySet[Motd.SET] or {}) do reasons[#reasons + 1] = why .. " " .. n end
	sort(reasons)
	return { ("MOTD: %d entr(ies), %d hidden; read %s; written %d, not needed %d; refused: %s"):format(held, hidden,
		stats.readAt and ns.Provenance.AgeText(now() - stats.readAt) or "never", stats.written, stats.avoided,
		#reasons > 0 and concat(reasons, ", ") or "none") }
end

if ns.addon then
	ns.addon.MotdHistory = Motd
	ns.EmbedEvents(Motd)
	pcall(Motd.RegisterEvent, Motd, "GUILD_MOTD", function(_, text) Motd:OnMotd(text) end)
	pcall(Motd.RegisterEvent, Motd, "PLAYER_LOGOUT", function() Motd:OnLogout() end)
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set)
			if set == Motd.SET and Motd.Enabled() then emit("MOTD_HISTORY_CHANGED") end
		end)
		ns.Bus:On("SYNC_HELLO", function(sent) if sent then Motd:OnHello() end end)
		ns.Bus:On("GUILD_CHANGED", function(key)
			Motd:Reset()
			if key then Motd:Start() end
		end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if not Motd.Enabled() then return end
			if not session.start then loginAt = now() end
			Motd:PruneLocal()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("MOTD history", function() return Motd:DebugLines() end) end
			Motd:Start()
		end)
	end
end
