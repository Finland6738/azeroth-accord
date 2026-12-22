-- GuildEventNotices: what the guild's events tell by themselves (M32.7; SPEC-30 §9.5, §9.7, §12; ADR 0049). Lua 5.1.
-- Only while the switch `schedule` is on (off until the release) and the guild is on the new sync engine (GuildEvents.Enabled). With it off
-- nothing here listens, reads, posts or shows a row, and the old page Events is as it was.
--
-- Four kinds of the notice module "events" (Data/Notify.lua), each with its switch in Settings, Notices. All of them are worked out on this
-- computer from the records: NO message is sent for a notice, and what the engine sends does not change.
--   new       an official event, for everybody; a member run only when one of the player's characters fits its level and rank
--   changed   to who signed up (coming, late, tentative or reserve): the time changed (EVT-18), or the event was cancelled, with its reason
--   place     you have a place now; your place in the line-up changed (a group, the reserve). With FDCP as the source of the raid it says only
--             what the card says: the place by the order of the sign-ups, never a group (a member's client has no night of FDCP, EVT-39)
--   soon      30 minutes before the start, to who has a place
-- A fifth kind, `warned` (M32.9), is registered here and posted by Data/GuildWarnings.lua when a warning of this player arrives by whisper or
-- is taken back (EVT-54): its words never, and its click opens the own member card.
--
-- Quiet hours, a fight and the silence during a boss are Data/Notify.lua's, as for every notice; this module also does nothing while the player
-- fights or a boss encounter runs, and works in slices through Core/Executor.lua, so a long list costs no slow frame. Standing (the places) is
-- asked only for an event that has an answer of this account, or a line-up that names one of its characters, and is not over.
--
-- What is not told, and what is told once:
--   * nothing about an event that is over, one cancelled before the player knew it or that they did not sign up for, one this account created
--     or changed, an answer this account gave itself (its sign-up is newer than what was remembered), or a line-up this account saved;
--   * the first time in a guild everything that is there is only remembered (NTF-04), so turning the switch on makes no burst;
--   * one line for several: when one look finds more than one thing of a kind, a single notice says how many. In the window after a login
--     (NTF-05) each thing is posted by itself and Notify counts them, so the line is not counted twice.
-- The memory, so that the same thing is said once, after /reload and with another character of the same account: `Notify:Seen("events")`,
-- of the account for each guild, in the saved file. For each live event at most { n, c, a, p, t, s, k } (told as new; the start or "x" of the last
-- change told or answered for, and the time of the own answer seen then; the place last seen and the time of the own answer; the start of the last
-- "soon"; the start; how many notices were told, which is in their key): about 120 bytes, so a guild with 100 live events keeps about 12 KB, and 360
-- (60 official and three runs for each of 100 players, never reached) about 43 KB. An event goes from
-- it 12 days after its start, when it is not there any more: the same day as its records (GuildEvents.KEEP) and two more.
--
-- The Action Center (SPEC-13 §2): the provider "schedule" has a row for each official event of the next 7 days that has no answer of this
-- account, that one of its characters may join and that is not cancelled; the click opens its card. Attendance came with M32.8; a repeat that ends
-- within two weeks, for who may make official events, with M32.10 (the click opens the page Templates and repeats).
--
--   N.Enabled(), N.OwnChars(), N.Fits(event, chars), N.Signature(row, event)
--   N:Ask(seconds) one look a moment later, however many changes there were      N:Work(yield) the look, over the frames
--   N:ActionRows(now, yield) -> the rows      N:Reset()      N.Remembered() -> how many events are remembered, for /accord debug
local ADDON_NAME, ns = ...
ns = ns or {}
local N = {}
ns.GuildEventNotices, ns.modules = N, ns.modules or {}
ns.modules.GuildEventNotices = N

local type, pairs, ipairs, tonumber, tostring = type, pairs, ipairs, tonumber, tostring
local DAY = 86400

N.MODULE = "events"
N.SOON = 1800          -- seconds before the start (SPEC-30 §9.5)
N.DELAY = 5            -- seconds of quiet after a change of the records: many changes are one look
N.MAX_WAIT = 60        -- and the longest a look waits for them
N.WEEK = 7 * DAY       -- how far ahead the Action Center asks for an answer
N.FORGET = 12          -- days after its start that an event that is not there any more is forgotten
N.COUNTS = { c = true, l = true, t = true, r = true }   -- the answers of who signed up (not coming and withdrawn are not)

local state = { first = nil, token = nil, last = nil }

local function GE() return ns.GuildEvents end
local function store() return ns.Store end
local function compat() return ns.Compat end
local function L(key) return ns.L[key] end
local function me() return compat().Player.GUID() end
local function realm() return ns.Calendar.RealmNow() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end

function N.Enabled()
	return GE() ~= nil and GE().Enabled() and ns.Notify ~= nil and ns.Notify.Enabled() and not demo()
		and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- What this player is, and what an event says of them
---------------------------------------------------------------------------------------------------------------------
-- The characters of this account that are in the guild, this one first: their GUIDs.
function N.OwnChars()
	local mine, out, seen = me(), {}, {}
	local function add(guid)
		if guid and not seen[guid] and store():MemberByGUID(guid) then seen[guid] = true out[#out + 1] = guid end
	end
	add(mine)
	if not mine then return out end
	for _, c in ipairs(ns.Accounts and ns.Accounts:OwnChars(true) or {}) do
		if c.guid ~= mine and c.inGuild and store():SameAccount(mine, c.guid) then add(c.guid) end
	end
	return out
end

-- Whether one of the characters meets the level and the rank of the event (EVT-31).
function N.Fits(e, chars)
	if not (e.v or e.k) then return true end
	for _, guid in ipairs(chars) do
		local m = store():MemberByGUID(guid)
		if m then
			local level = ((ns.Roster and ns.Roster:Member(guid)) or m).level
			if (not e.v or not level or level >= e.v) and (not e.k or not m.rankIndex or m.rankIndex <= e.k) then return true end
		end
	end
	return false
end

-- The newest sign-up of this account for the event, or nil; and whether any answer at all was given.
local function answer(key, chars)
	local best
	for _, guid in ipairs(chars) do
		local rec = GE():SignUp(key, guid)
		if rec and (not best or (rec.time or 0) > (best.time or 0) or (rec.time or 0) == (best.time or 0) and guid < best.char) then
			best = { rec = rec, char = guid }
		end
	end
	return best and best.rec or nil
end

-- Whether the saved line-up names a character of this account, and when this account saved it (0 when somebody else did).
local function lineup(key, chars)
	local rec = GE():Lineup(key)
	if not (rec and type(rec.p) == "string" and rec.p ~= "") then return false, 0 end
	local named
	for _, guid in ipairs(chars) do
		if rec.p:find(guid:gsub("^Player%-", ""), 1, true) then named = true break end
	end
	local own = rec.author and store():SameAccount(me(), rec.author) and (rec.time or 0) or 0
	return named == true, own
end

-- The row of a Standing that speaks for this account: the later answer, or the character that the line-up names.
local function mineRow(st, chars)
	local best
	for _, guid in ipairs(chars) do
		local row = st.rows[guid]
		if row and row.why ~= "gone" and row.why ~= "other" then
			local at, was = row.rec and row.rec.time or 0, best and best.rec and best.rec.time or 0
			if not best or at > was or at == was and guid < best.char then best = row end
		end
	end
	return best
end

-- What a row says of the place, as a word that is kept: "-" nothing, "p" a place (by the order of the sign-ups), "g3" a place in group 3,
-- "r" the reserve, "x" not taken by the organiser.
function N.Signature(row, e)
	if not row or row.left then return "-" end
	if row.why == "nottaken" then return "x" end
	if row.place then
		if GE().ByFDCP(e) or not row.group then return "p" end
		return "g" .. row.group
	end
	if row.wait then return "r" end
	return "-"
end

local function seated(sig) return sig ~= "-" and sig ~= "r" and sig ~= "x" end

-- What a change of the place is, for the notice: "place", "group", "reserve" or nil (nothing to tell).
function N.Change(old, new)
	if old == new then return nil end
	if seated(new) then
		if new:find("^g") then return "group" end
		return not seated(old) and "place" or nil
	end
	if new == "r" and seated(old) then return "reserve" end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The look
---------------------------------------------------------------------------------------------------------------------
local function whoName(guid)
	local m = ns.Roster and ns.Roster:ByGUID(guid)
	return m and m.short or ns.Provenance and ns.Provenance.AuthorName(guid) or "?"
end

local function over(e, realmNow) return realmNow >= e.s + e.l * 60 end

local function book()
	local seen = ns.Notify and ns.Notify:Seen(N.MODULE)
	if not seen then return nil end
	if type(seen.e) ~= "table" then seen.e = {} end
	return seen
end

function N.Remembered()
	local seen = ns.Notify and ns.Notify:Seen(N.MODULE)
	local n = 0
	for _ in pairs(seen and type(seen.e) == "table" and seen.e or {}) do n = n + 1 end
	return n
end

-- The number of the next notice of an event that says something: it is in the key, so that the same state told again (a move back, a group
-- and back, the reserve twice) is a new notice and not the old one moved up (NTF-07). It is kept in the memory of the event.
local function serial(m)
	m.k = (m.k or 0) + 1
	return m.k
end

-- One event: what is to be told goes into `batch`, what was seen is remembered. `quiet`: the first look in this guild, only remembered.
local function look(x, m, chars, quiet, batch, realmNow)
	local e, key = x.event, x.key
	local mine = store():SameAccount(me(), x.creator)
	local by = e.author and store():SameAccount(me(), e.author)   -- who wrote this version of the event
	local cancelled, ended = e.st == "x", over(e, realmNow)
	local sign = answer(key, chars)
	m.s = e.s

	-- new: once, for an official event, or a run that fits; not for what is over or cancelled, or this account's own
	if not m.n then
		m.n = true
		if not quiet and not ended and not cancelled and not mine and not sign and (x.kind == "o" or N.Fits(e, chars)) then
			batch.new[#batch.new + 1] = { x = x }
		end
	end

	-- changed: to who signed up, each time the start is not the one the player last read or answered for (a move back is a change too), and
	-- once for the cancellation. m.c is that start, m.a the time of the own answer that was seen: a newer one is the player's own doing.
	if sign and N.COUNTS[sign.a] and not ended then
		if cancelled then
			if m.c ~= "x" then
				m.c = "x"
				if not quiet and not by then batch.changed[#batch.changed + 1] = { x = x, why = "cancelled", n = serial(m) } end
			end
		else
			local known = type(m.c) == "number" and m.c or sign.t
			local mineNow = m.a ~= nil and m.a ~= sign.time and sign.t == e.s
			m.c, m.a = e.s, sign.time
			if not quiet and not by and not mineNow and known ~= e.s then
				batch.changed[#batch.changed + 1] = { x = x, why = "moved", n = serial(m) }
			end
		end
	end

	-- place and soon: only for what has an answer or a line-up of this account, and is still to come
	if ended or cancelled then return end
	local named, saved = lineup(key, chars)
	if not (sign or named) then return end
	local st = GE():Standing(key)
	if not st then return end   -- the roster is not here: nothing is said
	local row = mineRow(st, chars)
	local sig = N.Signature(row, e)
	local own = math.max(sign and sign.time or 0, saved)
	if not m.p then
		m.p = sig .. "|" .. own
		-- put in by the organiser without an answer of the player: that is something to tell, once
		if not quiet and not sign and named and saved == 0 and seated(sig) then
			batch.place[#batch.place + 1] = { x = x, sig = sig, was = "-", fdcp = GE().ByFDCP(e), n = serial(m) }
		end
	else
		local was, at = m.p:match("^([^|]*)|(%d+)$")
		was = was or "-"
		m.p = sig .. "|" .. own
		-- an answer or a line-up of this account since the last look: its own doing, not told
		if not quiet and tonumber(at) == own then
			local what = N.Change(was, sig)
			if what then batch.place[#batch.place + 1] = { x = x, sig = sig, was = was, what = what, fdcp = GE().ByFDCP(e), n = serial(m) } end
		end
	end
	if seated(sig) and e.s > realmNow and e.s - realmNow <= N.SOON and m.t ~= e.s then
		m.t = e.s
		batch.soon[#batch.soon + 1] = { x = x }
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Telling
---------------------------------------------------------------------------------------------------------------------
local function stamp(e) return ns.Dates.Stamp(e.s) end
local function alive(key)
	return function()
		local e = GE().Enabled() and GE():Event(key)
		return e ~= nil and e ~= false and e.st ~= "x" and realm() < e.s + e.l * 60
	end
end

local function post(kind, key, text, args, page, still)
	return ns.Notify:Post(N.MODULE, kind, { key = key, text = text, args = args, view = "schedule", page = page, still = still })
end

local TEXT = {
	new = function(i) return "EVT_NOTICE_NEW", { escape(i.x.event.n), stamp(i.x.event) } end,
	changed = function(i)
		local e = i.x.event
		if i.why == "moved" then return "EVT_NOTICE_MOVED", { escape(e.n), stamp(e) } end
		if type(e.y) == "string" and e.y ~= "" then return "EVT_NOTICE_CANCELLED_WHY", { escape(e.n), stamp(e), escape(e.y) } end
		return "EVT_NOTICE_CANCELLED", { escape(e.n), stamp(e) }
	end,
	place = function(i)
		local e = i.x.event
		if i.sig:find("^g") then return "EVT_NOTICE_GROUP", { escape(e.n), tonumber(i.sig:sub(2)) } end
		if i.sig == "r" then return "EVT_NOTICE_RESERVE", { escape(e.n) } end
		-- with FDCP as the source: the place by the order of the sign-ups, and the raid is FDCP's
		return i.fdcp and "EVT_NOTICE_PLACE_ORDER" or "EVT_NOTICE_PLACE", { escape(e.n), stamp(e) }
	end,
	soon = function(i)
		local left = math.max(1, math.ceil((i.x.event.s - realm()) / 60))
		return "EVT_NOTICE_SOON", { escape(i.x.event.n), left }
	end,
}
local MANY = { new = "EVT_NOTICE_NEW_MANY", changed = "EVT_NOTICE_CHANGED_MANY", place = "EVT_NOTICE_PLACE_MANY", soon = "EVT_NOTICE_SOON_MANY" }

local function tell(kind, list)
	if #list == 0 then return 0 end
	-- in the window after a login each thing is posted by itself: Notify counts them and says one line (NTF-05)
	if #list == 1 or ns.Notify:Gathering() then
		local n = 0
		for _, item in ipairs(list) do
			local text, args = TEXT[kind](item)
			-- the number of the notice is in the key: the same thing again is another notice, not the first one written over
			if post(kind, kind .. ":" .. item.x.key .. ":" .. tostring(item.n or item.x.event.s), text, args, item.x.key, kind ~= "changed" and alive(item.x.key) or nil) then n = n + 1 end
		end
		return n
	end
	local first = list[1].x.key
	return post(kind, kind .. ":" .. first .. ":" .. tostring(list[1].n or "") .. "+" .. #list, MANY[kind], { #list }, nil) and #list or 0
end

-- The work of one look, over the frames: the events in their order, then what they say.
function N:Work(yield)
	local C = compat()
	if not N.Enabled() or not store():RosterReady() then return end
	if C.InCombat() or C.EncounterInProgress() then return end   -- the next look (a change of the records, or the minute) does it
	local seen = book()
	if not seen then return end
	local quiet = seen.on ~= true
	local mem, chars, realmNow = seen.e, N.OwnChars(), realm()
	local batch = { new = {}, changed = {}, place = {}, soon = {} }
	local here = {}
	for _, x in ipairs(GE():Events()) do
		if not N.Enabled() then return end   -- the switch, the guild or the roster went away meanwhile
		here[x.key] = true
		local m = mem[x.key]
		if not m then m = {} mem[x.key] = m end
		look(x, m, chars, quiet, batch, realmNow)
		if yield then yield() end
	end
	-- an event that is not here any more, long after its start, is forgotten: this is how the memory does not grow
	for key, m in pairs(mem) do
		if not here[key] and (type(m.s) ~= "number" or realmNow > m.s + N.FORGET * DAY) then mem[key] = nil end
	end
	seen.on = true
	state.last = { new = #batch.new, changed = #batch.changed, place = #batch.place, soon = #batch.soon }
	for _, kind in ipairs({ "new", "changed", "place", "soon" }) do tell(kind, batch[kind]) end
end

-- One look, a moment later: it waits until the records have been quiet for `seconds`, and at most MAX_WAIT, so a first sync or the records of a
-- login after days away, which come over a minute, are one look and one line. In a fight, in an instance and during a boss the executor gives it
-- no room, or Work does nothing; the look comes with the next change of the records or the check of the minute.
function N:Ask(seconds)
	if not N.Enabled() then return end
	local C = compat()
	local t = C.Now()
	state.first = state.first or t
	state.token = (state.token or 0) + 1
	local token, wait = state.token, seconds or N.DELAY
	if wait > 0 then wait = math.max(0, math.min(wait, N.MAX_WAIT - (t - state.first))) end
	local function run()
		if token ~= state.token then return end   -- a later change asked again
		state.first, state.token = nil, nil
		if not N.Enabled() then return end
		ns.Executor:Run("check", "guild event notices", function(yield) N:Work(yield) end, { key = "events.notices" })
	end
	if not C.After(wait, run) then run() end
end

-- Every minute (Data/Notify.lua): the half hour before a start comes with no change of the records.
function N:Check()
	if N.Enabled() then self:Ask(1) end
end

function N:Reset() state = { first = nil, token = nil, last = nil } end

---------------------------------------------------------------------------------------------------------------------
-- The Action Center
---------------------------------------------------------------------------------------------------------------------
-- An official event of the next 7 days without an answer of this account, that a character may join (SPEC-30 §9.5). The nearer, the more urgent. For
-- officers also an official event that is over and whose attendance nobody confirmed (M32.8).
function N:ActionRows(now, yield)
	local out = {}
	if not (GE() and GE().Enabled() and store():RosterReady()) then return out end
	local chars = N.OwnChars()
	if #chars == 0 then return out end
	local realmNow, V = realm(), ns.ScheduleView
	for _, x in ipairs(GE():Events()) do
		local e = x.event
		local left = e.s - realmNow
		if x.kind == "o" and e.st ~= "x" and left > 0 and left <= N.WEEK and not answer(x.key, chars) and N.Fits(e, chars) then
			local key = x.key
			out[#out + 1] = { key = "s:" .. key, urgency = left <= DAY and 3 or left <= 3 * DAY and 2 or 1, time = e.time or now,
				title = L("EVT_ACTION_TITLE"):format(escape(e.n)), detail = V and (V.When(e) .. V.SEP .. V.Soon(e)) or stamp(e),
				who = whoName(x.creator), mark = e.s, open = function() if ns.ScheduleView then ns.ScheduleView:Notice(key) end end }
		end
		if x.kind == "o" and ns.GuildEventLog and ns.GuildEventLog:ToConfirm(x.key) then   -- EVT-16: officers only
			local key = x.key
			out[#out + 1] = { key = "a:" .. key, urgency = 2, time = e.time or now, title = L("EVA_ACTION"):format(escape(e.n)), detail = V and V.When(e) or stamp(e),
				who = whoName(x.creator), mark = e.s, open = function() if ns.AttendanceView then ns.AttendanceView:Open(key) end end }
		end
		if yield then yield() end
	end
	if GE().CanOfficial() then   -- a repeat that ends within two weeks: go on? (M32.10, SPEC-30 §3.4)
		for _, one in ipairs(GE():Ending()) do
			local rep = one.rep
			out[#out + 1] = { key = "r:" .. rep.id, urgency = one.left <= 3 and 2 or 1, time = rep.time or now, title = L("RPT_ACTION"):format(escape(rep.n)),
				detail = L("RPT_ACTION_DETAIL"):format(ns.Dates.UtcDay(rep.u * DAY)), who = whoName(GE().Key(rep.id).creator), mark = rep.u * DAY,
				open = function() if ns.RepeatsView then ns.RepeatsView:Open(rep.id) end end }
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------------------------------------------------
local function open(entry)
	local V = ns.ScheduleView
	if not V then return end
	if entry.kind == "warned" then   -- the own warnings are on the own member card (M32.9, EVT-54)
		return ns.MemberCard and ns.Compat.Player.GUID() and ns.MemberCard:Open(ns.Compat.Player.GUID())
	end
	if (entry.count or 1) > 1 or not entry.page then return V:Open() end   -- several: the list
	return V:Notice(entry.page)
end

function N:DebugLines()
	if not (GE() and GE().Enabled()) then return {} end
	local last = state.last or {}
	return { ("GuildEventNotices: %d event(s) remembered, last look found %d new, %d changed, %d place, %d soon"):format(
		N.Remembered(), last.new or 0, last.changed or 0, last.place or 0, last.soon or 0) }
end

if ns.Notify then
	ns.Notify:Register(N.MODULE, { label = "VIEW_SCHEDULE", order = 21, feature = "schedule", open = open,
		check = function() N:Check() end,
		kinds = {
			{ id = "new", level = "normal", off = "SET_NOTICE_EVT_NEW", group = "EVT_NOTICE_NEW_MANY" },
			{ id = "changed", level = "alert", off = "SET_NOTICE_EVT_CHANGED", group = "EVT_NOTICE_CHANGED_MANY" },
			{ id = "place", level = "normal", off = "SET_NOTICE_EVT_PLACE", group = "EVT_NOTICE_PLACE_MANY" },
			{ id = "soon", level = "alert", off = "SET_NOTICE_EVT_SOON", group = "EVT_NOTICE_SOON_MANY" },
			-- posted by Data/GuildWarnings.lua when a warning of this player arrives by whisper, or is taken back (M32.9, Q295): never its words
			{ id = "warned", level = "alert", off = "SET_NOTICE_EVT_WARNED", group = "EVT_NOTICE_WARNED_MANY" },
		} })
end

if ns.Actions then
	ns.Actions:Register("schedule", { label = "VIEW_SCHEDULE", order = 16, feature = "schedule",
		visible = function() return GE() ~= nil and GE().Enabled() end,
		events = { "GUILD_EVENTS_CHANGED", "GUILD_EVENTLOG_CHANGED", "ROSTER_UPDATED", "ACCOUNTS_UPDATED" },
		items = function(now, yield) return N:ActionRows(now, yield) end })
end

if ns.addon then
	ns.addon.GuildEventNotices = N
	if ns.Bus then
		for _, event in ipairs({ "GUILD_EVENTS_CHANGED", "ROSTER_UPDATED", "ACCOUNTS_UPDATED" }) do
			ns.Bus:On(event, function() N:Ask(N.DELAY) end)
		end
		ns.Bus:On("GUILD_CHANGED", function() N:Reset() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("GuildEventNotices", function() return N:DebugLines() end) end
		end)
	end
end
