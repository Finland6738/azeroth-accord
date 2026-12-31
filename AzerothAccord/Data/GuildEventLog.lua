-- GuildEventLog: the officers' register of the guild events: who came (M32.8; SPEC-30 §6.1, §7.1, §8; EVT-07, EVT-08, EVT-44 to EVT-47). Lua 5.1.
-- OFF until the second release of M32: Core/Features.lua `schedule`; and only on the new sync engine. The page: UI/Attendance.lua.
--
-- The records of the set `eventlog` (Net/Store.lua, Engine/Sets.lua) are on the officers' shelf: written by officers, sent on OFFICER, never on a member's
-- computer (EVT-45), and gone from the computer of who is no officer any more (OFF-10). Fields are short because each one travels:
--   A:<event key>      the attendance of an official event, once confirmed: n title, s start (as in the event: its own records go after ten days),
--                      p = "<state><GUID without Player->" with spaces between; the state: p present | l late | s stood in | e excused | n did not come.
--                      It ends 180 days after the first day of the event, which is in its name, so all its versions end on one day
--   W:<officer>:<n>    a warning (M32.9; known here so that nobody refuses it later, and written by nobody): c the character, k the kind (n did not come |
--                      l late without a word | b behaviour | o other), n what happened, d = the server time when it was given, h and s the title and the start
--                      of its event with e = the key of it (all or none); taken back: b who, z when, y why (all or none). It ends 180 days after `d`.
--                      Its number is that of the mark K:<officer>:<n> of the set `events`
-- Neither is ever deleted: an attendance is changed, a warning is taken back. Two officers at once: both versions stay, for To review (EVT-42).
--
-- Nothing here writes by itself (EVT-07): ReadRaid looks once, when the button is pressed, and saves nothing; only Confirm saves, one record.
--   GuildEventLog.CanSee() (an officer for the game: never a rank that was chosen for the events), .Places(text) -> { { state, char } } | nil, .TextOf(list)
--   GuildEventLog:Get(key) -> the attendance | nil     :Confirm(key, { [character] = state }) -> record | nil, reason
--   GuildEventLog:ToConfirm(key), :Evenings() -> { { key, title, start, over, event, rec } }: the ones to confirm first, then what is on now, then the others
--   GuildEventLog:Players() -> { { char, evenings, p, l, s, e, n } } by account, over what is kept (EVT-46): numbers, no score and no order of merit
--   GuildEventLog.ReadRaid() -> { chars = { [GUID] = true }, size, others, unread } | nil, "noraid"
-- Reasons: "off", "demo", "guild", "authority", "roster", "missing", "cancelled", "early", "nobody", "places", or a reason of Store:Put ("size", ...).
-- Bus: GUILD_EVENTLOG_CHANGED(). /accord debug says how many there are, with the other officers' sets (Data/Officer.lua): a count, never a name.
local ADDON_NAME, ns = ...
ns = ns or {}
local EL = {}
ns.GuildEventLog, ns.modules = EL, ns.modules or {}
ns.modules.GuildEventLog = EL

local type, pairs, ipairs, tonumber, floor = type, pairs, ipairs, tonumber, math.floor
local DAY = 86400

EL.SET = "eventlog"
EL.DAYS = 180
EL.STATES = { "p", "l", "s", "e", "n" }   -- in the order of the page; also the first that counts when one player is there twice
EL.WARNING_KINDS = { n = true, l = true, b = true, o = true }
EL.WARNING_TEXT, EL.WARNING_WHY, EL.WARNING_BYTES = 200, 100, 768

local GUID = "^Player%-%d+%-%x+$"
local ORDER = {}
for i, s in ipairs(EL.STATES) do ORDER[s] = i end

local function GE() return ns.GuildEvents end
local function store() return ns.Store end
local function now() return ns.Compat.ServerTime() end
local function realm() return ns.Calendar.RealmNow() end
local function whole(v, low, high) return type(v) == "number" and v == floor(v) and v >= low and v <= high end

---------------------------------------------------------------------------------------------------------------------
-- The records
---------------------------------------------------------------------------------------------------------------------
-- "p5813-01000000 n5813-01000001" -> { { state, char }, ... }, or nil. Nobody is there twice, and an attendance has somebody.
function EL.Places(list)
	if type(list) ~= "string" or list == "" then return nil end
	local out, seen = {}, {}
	for one in (list .. " "):gmatch("(.-) ") do
		local state, char = one:match("^([plsen])(%d+%-%x+)$")
		if not state or seen[char] then return nil end
		seen[char] = true
		out[#out + 1] = { state = state, char = "Player-" .. char }
	end
	return out
end

-- The text of { [character] = state }, always in the same order: the same attendance is the same text on every computer.
function EL.TextOf(states)
	local out = {}
	for char, state in pairs(states) do if ORDER[state] then out[#out + 1] = { char:gsub("^Player%-", ""), state } end end
	table.sort(out, function(a, b) return a[1] < b[1] end)
	for i, one in ipairs(out) do out[i] = one[2] .. one[1] end
	return table.concat(out, " ")
end

-- The event of an attendance: what its name says (GuildEvents.Key), or nil.
local function eventOf(id)
	local k = type(id) == "string" and id:match("^A:(.+)$")
	local x = k and GE().Key(GE().EventId(k))
	return x and x.kind == "o" and x or nil
end
EL.EventOf = eventOf
local function warning(id)
	local officer, n = id:match("^W:(Player%-%d+%-%x+):([1-9]%d?%d?%d?%d?)$")
	return officer ~= nil and #id <= 64 and tonumber(n) or nil
end

local function text(v, max) return type(v) == "string" and not v:find("^%s*$") and ns.Handbook.IsClean(v) and #v <= 4 * max and select(2, v:gsub("[^\128-\191]", "")) <= max end

local OWN = { id = true, author = true, rev = true, time = true }
local A = { n = true, s = true, p = true }
local W = { c = true, k = true, n = true, d = true, e = true, h = true, s = true, b = true, z = true, y = true }
local function only(rec, more) for k in pairs(rec) do if not (OWN[k] or more[k]) then return false end end return true end

ns.Store.Define("eventlog", {   -- the officers' register of the guild events (M32.8, SPEC-30 §6.1): "A:<event key>" an attendance, "W:" a warning
	feature = "schedule", active = function() return ns.Store:OnEngine() end, maxBytes = 2048, officerTool = true,
	restricted = function() return true end, authority = function() return true end, authorAny = true,
	owner = function(rec) return EL.ValidRecord(rec) end,
	expires = function(rec, t) return EL.Expired(rec, t) end })

-- The owner rule of the set: the shape. Who may write is asked by the engine before: officers of the roster of now.
function EL.ValidRecord(rec)
	if type(rec) ~= "table" or type(rec.id) ~= "string" or rec.del ~= nil then return false end
	local t, x = rec.time or 0, eventOf(rec.id)
	if x then
		-- not before the event is on (the realm's clock may be hours from the server's), nor for a day so far away that it would stay for years
		return only(rec, A) and text(rec.n, GE().TITLE_MAX) and whole(rec.s, (x.day - GE().AHEAD - 1) * DAY, (x.day + GE().MOVE + 1) * DAY)
			and rec.s <= t + DAY and x.day <= floor(t / DAY) + GE().AHEAD + 1 and EL.Places(rec.p) ~= nil
	end
	if not warning(rec.id) or not only(rec, W) then return false end
	if type(rec.c) ~= "string" or #rec.c > 40 or not rec.c:find(GUID) or not EL.WARNING_KINDS[rec.k] or not text(rec.n, EL.WARNING_TEXT) or not whole(rec.d, 1, t + 300) then return false end
	if rec.e ~= nil or rec.h ~= nil or rec.s ~= nil then
		if type(rec.e) ~= "string" or not GE().Key(GE().EventId(rec.e)) or not text(rec.h, GE().TITLE_MAX) or not whole(rec.s, 1, 2 ^ 32) then return false end
	end
	if rec.b ~= nil or rec.z ~= nil or rec.y ~= nil then
		if type(rec.b) ~= "string" or #rec.b > 40 or not rec.b:find(GUID) or not whole(rec.z, rec.d, t + 300) or not text(rec.y, EL.WARNING_WHY) then return false end
	end
	return ns.Config.EstimateSize(rec) <= EL.WARNING_BYTES
end

function EL.Expired(rec, t)
	local x = type(rec) == "table" and eventOf(rec.id)
	if x then return t >= (x.day + EL.DAYS + 1) * DAY end
	return type(rec) ~= "table" or t >= (rec.d or rec.time or 0) + EL.DAYS * DAY
end

---------------------------------------------------------------------------------------------------------------------
-- What is here
---------------------------------------------------------------------------------------------------------------------
function EL.CanSee() return GE() ~= nil and GE().Enabled() and ns.Officer ~= nil and ns.Officer.CanSee("attendance") end

local function live(rec, t) return type(rec) == "table" and rec.del == nil and not EL.Expired(rec, t) end

function EL:Get(key)
	local rec = EL.CanSee() and store():Get(EL.SET, "A:" .. tostring(key)) or nil
	return live(rec, now()) and rec or nil
end

local function each(fn)
	local t = now()
	for id, rec in pairs(EL.CanSee() and store():Records(EL.SET) or {}) do
		local x = eventOf(id)
		if x and live(rec, t) then fn(rec, x) end
	end
end

local function over(e) return realm() >= e.s + e.l * 60 end

-- EVT-16: an official event that is over and whose attendance nobody confirmed yet. Officers only.
function EL:ToConfirm(key)
	if not EL.CanSee() then return false end
	local e = GE():Event(key)
	return e ~= nil and GE().Key(e.id).kind == "o" and e.st ~= "x" and over(e) and self:Get(key) == nil
end

-- An official event may be read and confirmed from its start: when the last boss is down before the time that was planned, the raid is still there.
function EL:Evenings()
	local out, seen = {}, {}
	if not EL.CanSee() then return out end
	for _, x in ipairs(GE():Events()) do
		local e = x.event
		if x.kind == "o" and e.st ~= "x" and realm() >= e.s then
			local rec = self:Get(x.key)
			seen[x.key] = true
			out[#out + 1] = { key = x.key, title = e.n, start = e.s, over = over(e), event = e, rec = rec, sort = rec and 3 or over(e) and 1 or 2 }
		end
	end
	each(function(rec, x)
		if not seen[x.key] then out[#out + 1] = { key = x.key, title = rec.n, start = rec.s, over = true, rec = rec, sort = 3 } end
	end)
	table.sort(out, function(a, b)
		if a.sort ~= b.sort then return a.sort < b.sort end
		if a.start ~= b.start then return a.start > b.start end
		return a.key < b.key
	end)
	return out
end

function EL:Players()
	local by, out = {}, {}
	each(function(rec)
		local evening = {}
		for _, one in ipairs(EL.Places(rec.p) or {}) do
			local account = ns.RaidHelper.AccountKey(one.char)
			local had = evening[account]
			if not had or ORDER[one.state] < ORDER[had.state] then evening[account] = one end
		end
		for account, one in pairs(evening) do
			local p = by[account]
			if not p then
				local main = ns.Accounts and ns.Accounts:MainOf(one.char)
				p = { char = main and ns.Roster:ByGUID(main.guid) and main.guid or one.char, evenings = 0, p = 0, l = 0, s = 0, e = 0, n = 0 }
				by[account], out[#out + 1] = p, p
			end
			p.evenings, p[one.state] = p.evenings + 1, p[one.state] + 1
			if one.char < p.char and not ns.Roster:ByGUID(p.char) then p.char = one.char end
		end
	end)
	table.sort(out, function(a, b) return a.char < b.char end)   -- the page puts them by name
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The raid group, once (EVT-07, EVT-47)
---------------------------------------------------------------------------------------------------------------------
-- The member of the guild that a name of the raid is. "Bob-Other" is not the guild's Bob: the roster would find him by the first name alone.
local function memberOf(name)
	name = ns.Compat.ShownName(name)   -- without realms "Bob-Bell" is "Bob Bell", who has no realm
	local _, realm = ns.Compat.SplitName(name)
	local member = ns.Roster:ByName(name)
	local function plain(text) return (tostring(text):gsub("[%s%-']", "")):lower() end
	if member and realm and plain(realm) ~= plain(member.realm or ns.Compat.Player.Realm() or "") then return nil end
	return member
end

function EL.ReadRaid()
	local G = ns.Compat.Group
	if not EL.CanSee() then return nil, "authority" end
	if not G.InRaid() then return nil, "noraid" end
	local out = { chars = {}, size = math.min(G.Size(), 40), others = 0, unread = 0 }
	for i = 1, out.size do
		local row = G.RaidRosterRow(i)
		local member = row and memberOf(row.name)
		if member and member.guid then out.chars[member.guid] = true
		elseif row then out.others = out.others + 1    -- somebody of another guild: not in the guild's attendance
		else out.unread = out.unread + 1 end           -- the game hides the name
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
function EL:Confirm(key, states)
	if not GE().Enabled() then return nil, "off" end
	if ns.Demo ~= nil and ns.Demo:IsActive() then return nil, "demo" end
	if ns.GuildKey:Current() == nil then return nil, "guild" end
	if not EL.CanSee() then return nil, "authority" end
	if not store():RosterReady() then return nil, "roster" end
	local e, rec = GE():Event(key), self:Get(key)
	if not (e or rec) then return nil, "missing" end
	if not eventOf("A:" .. tostring(key)) then return nil, "missing" end
	if e and e.st == "x" then return nil, "cancelled" end
	if e and realm() < e.s then return nil, "early" end
	local list = EL.TextOf(states or {})
	if list == "" then return nil, "nobody" end
	if not EL.Places(list) then return nil, "places" end
	return store():Put(EL.SET, "A:" .. key, { n = e and e.n or rec.n, s = e and e.s or rec.s, p = list })
end

if ns.addon then
	ns.addon.GuildEventLog = EL
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set) if set == EL.SET then ns.Bus:Emit("GUILD_EVENTLOG_CHANGED") end end)
		ns.Bus:On("OFFICER_PURGED", function() ns.Bus:Emit("GUILD_EVENTLOG_CHANGED") end)
	end
end
