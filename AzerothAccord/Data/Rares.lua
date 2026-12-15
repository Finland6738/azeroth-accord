-- Rares: the rare sightings (M15.2; SPEC-19 §3, RARE-01..RARE-04; SPEC-10 Q67; ADR 0030). Lua 5.1.
--
-- A rare or elite creature seen as the target or with its name plate, outside instances and battlegrounds. A sighting is
-- ONLY { u, n, c, z, s, at }: the creature's id (0 when the client hides it) and name, its classification, the name of
-- the ZONE, alive or dead, and the server time. Nothing else says where: no coordinates, no subzone, no map id, no
-- direction (COM-02).
--
-- It is opt-in (Community.On("rares")) and never travels on GUILD: a member who chose it says so in the HELLO (`rs = 1`,
-- Net/Sync.lua), and the message RARE goes by WHISPER to at most FANOUT of those heard in the last PEER_TTL seconds and
-- online. Nobody who receives one sends it on. By default Accord asks first (a notice with Share, valid ASK_TTL
-- seconds); with "raresAuto" it sends at once. Elites go only by hand (/accord rares share, "Share my target").
--
-- What arrives is kept IN MEMORY for KEEP seconds, never in the saved variables, the backup or the outbox, and its
-- notices leave the history at logout (the module's `session`, Data/Notify.lua). Only the times this account sent one are
-- saved, for the rate.
--
--   Rares.Enabled()                        Community.On("rares")
--   Rares.Flag()                           1 for the HELLO of a client that chose it (the new engine: for its own record), else nil
--   Rares:Look(unit)                       what the game shows: asks or sends
--   Rares:ShareTarget()                    the target, by hand; the number of members it was sent to, or nil and why
--                                          ("off", "demo", "target", "instance", "recent", "rate", "nobody")
--   Rares:Confirm(id), Rares:Pending(id), Rares:PendingList()      the sightings waiting for Share
--   Rares:Receive(msg, sender, dist)       true, or false and why
--   Rares:Recipients()                     the names a sighting would go to now
--   Rares:List()                           the rows of the page, newest first
--   Rares.Command(input)                   /accord rares [share]
-- Bus: RARE_SEEN(id) a row is new or changed (nil: the list changed).
local ADDON_NAME, ns = ...
ns = ns or {}
local Rares = {}
ns.Rares, ns.modules = Rares, ns.modules or {}
ns.modules.Rares = Rares

local type, pairs, ipairs, tostring, floor, abs = type, pairs, ipairs, tostring, math.floor, math.abs
local sort, concat, remove = table.sort, table.concat, table.remove

Rares.MODULE = "rares"            -- of the notices
Rares.FANOUT = 25                 -- members a sighting goes to at most (SPEC-10 Q67)
Rares.PEER_TTL = 2 * 3600         -- a member heard with `rs` counts this long
Rares.KEEP = 2 * 3600             -- a row stays this long after it was seen
Rares.MERGE = 15 * 60             -- the same creature in the same zone: one row, asked and sent once (RARE-04)
Rares.ASK_TTL = 120               -- Share is offered this long
Rares.GAP = 120                   -- seconds between two sightings of a sender (RARE-03)
Rares.PER_HOUR = 6
Rares.IN_SLACK = 60               -- a receiver counts the gap this much shorter: a message may wait up to its ttl
Rares.PAST = 600                  -- `at` of a message: this old at most (RARE-02)
Rares.FUTURE = 60
Rares.TTL = 60                    -- a RARE that could not leave in time is dropped
Rares.TEXT_MAX = 40               -- bytes of a name and of a zone
Rares.CLASSES = { rare = true, rareelite = true, worldboss = true, elite = true }
Rares.AUTO = { rare = true, rareelite = true, worldboss = true }   -- an elite goes only by hand
Rares.MESSAGE_FIELDS = { t = true, v = true, u = true, n = true, c = true, z = true, s = true, at = true }

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function me() return compat() and compat().Player.GUID() or nil end
local function L() return ns.L end
local function say(text) if ns.addon then ns.addon:Print(text) end end

function Rares.Enabled() return ns.Community ~= nil and ns.Community.On("rares") end

-- Nothing of a demo ever leaves, so a demo client says nothing either.
function Rares.Flag()
	return (Rares.Enabled() and not demo()) and 1 or nil
end

local state
local function reset(peers)
	state = {
		peers = peers or {},   -- sender name -> when its HELLO last said `rs`
		rows = {},             -- sightings seen or received, in memory only
		asked = {},            -- merge key -> when it was asked or sent
		pending = {},          -- id -> { sighting, key, ends }
		heard = {},            -- sender name -> times of its sightings (RARE-03)
		stats = { sent = 0, whispers = 0, received = 0, dropped = {} },
	}
	Rares.state = state
end
reset()
function Rares:Reset() reset() end

---------------------------------------------------------------------------------------------------------------------
-- A sighting
---------------------------------------------------------------------------------------------------------------------
-- A text as a sighting carries it: no control characters, no "|", at most TEXT_MAX bytes at a character boundary.
local function clean(text)
	if type(text) ~= "string" then return "" end
	text = text:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", "")
	return (ns.Timeline.Clean(text, Rares.TEXT_MAX):gsub(" $", ""))
end

local function mergeKey(s) return (s.u > 0 and tostring(s.u) or ("n:" .. s.n)) .. "|" .. s.z end

-- The sighting of what `unit` shows now, or nil: not a rare or elite creature, or a name or zone the client hides.
local function sightingOf(unit)
	local c = compat().Creature(unit)
	if not (c and Rares.CLASSES[c.class]) then return nil end
	local n, z = clean(c.name), clean(compat().ZoneName())
	if n == "" or z == "" then return nil end
	return { u = c.id or 0, n = n, c = c.class, z = z, s = c.dead and "dead" or "alive", at = floor(now()) }
end

-- RARE-02: only the fields of a sighting, within their limits.
function Rares.ValidMessage(msg, t)
	if type(msg) ~= "table" then return false, "shape" end
	for k in pairs(msg) do if not Rares.MESSAGE_FIELDS[k] then return false, "shape" end end
	local u, n, z, at = msg.u, msg.n, msg.z, msg.at
	if not (type(u) == "number" and u == floor(u) and u >= 0 and u < 2147483647 and Rares.CLASSES[msg.c]
		and (msg.s == "alive" or msg.s == "dead")) then
		return false, "shape"
	end
	if not (type(n) == "string" and n ~= "" and n == clean(n) and type(z) == "string" and z ~= "" and z == clean(z)) then
		return false, "shape"
	end
	if not (type(at) == "number" and at == floor(at)) then return false, "shape" end
	if at < t - Rares.PAST or at > t + Rares.FUTURE then return false, "time" end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The rows (memory only)
---------------------------------------------------------------------------------------------------------------------
local function prune(t)
	for i = #state.rows, 1, -1 do
		if state.rows[i].at <= t - Rares.KEEP then remove(state.rows, i) end
	end
	for key, at in pairs(state.asked) do
		if at <= t - Rares.MERGE then state.asked[key] = nil end
	end
	for id, p in pairs(state.pending) do
		if p.ends <= t then state.pending[id] = nil end
	end
end

local function rowFor(key, at)
	for _, row in ipairs(state.rows) do
		if row.key == key and abs(at - row.at) < Rares.MERGE then return row end
	end
	return nil
end

local rowSerial = 0

-- Adds a sighting of `by` (nil: this player) to its row. Returns the row and whether it is new.
local function add(s, by, byClass)
	local key = mergeKey(s)
	local row = rowFor(key, s.at)
	if not row then
		rowSerial = rowSerial + 1
		row = { id = rowSerial, key = key, u = s.u, n = s.n, c = s.c, z = s.z, s = s.s, at = s.at, by = by, byClass = byClass,
			mine = by == nil, also = {} }
		state.rows[#state.rows + 1] = row
		emit("RARE_SEEN", row.id)
		return row, true
	end
	local changed = false
	if s.s == "dead" and row.s ~= "dead" then row.s, changed = "dead", true end
	if s.at < row.at then   -- the one who saw it first
		if row.by ~= by and row.by then row.also[#row.also + 1] = row.by end
		row.at, row.by, row.byClass, row.mine, changed = s.at, by, byClass, by == nil, true
		for i = #row.also, 1, -1 do if row.also[i] == by then remove(row.also, i) end end
	elseif by and by ~= row.by then
		local there = false
		for _, name in ipairs(row.also) do if name == by then there = true end end
		if not there then row.also[#row.also + 1], changed = by, true end
	end
	if changed then emit("RARE_SEEN", row.id) end
	return row, false
end

local function copyRow(row)
	local out = {}
	for k, v in pairs(row) do out[k] = v end
	return out
end

-- Newest first. In the demo: its invented sightings (Core/Demo.lua).
function Rares:List()
	local out = {}
	if not Rares.Enabled() then return out end
	local t = now()
	if demo() then
		local book = ns.Community.Book()
		for i, row in ipairs(book and book.demoRares or {}) do
			out[i] = copyRow(row)
			out[i].id, out[i].also = -i, row.also or {}
		end
	else
		prune(t)
		for _, row in ipairs(state.rows) do out[#out + 1] = copyRow(row) end
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.id < b.id
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Who chose to receive them
---------------------------------------------------------------------------------------------------------------------
-- A HELLO or BHELLO on GUILD, or the presence reply (Net/Sync.lua): does its sender take rare sightings?
function Rares:Heard(msg, sender, dist)
	if not (ns.Community and ns.Community.Enabled()) or type(sender) ~= "string" then return end
	local hello = dist == "GUILD" and (msg.t == "HELLO" or msg.t == "BHELLO")
	local reply = dist == "WHISPER" and msg.t == "REC" and ns.Sync and msg.s == ns.Sync.HI_SET
	if not (hello or reply) then return end
	if msg.rs == 1 and ns.Store:Member(sender) then state.peers[sender] = now()
	else state.peers[sender] = nil end
end

-- The most recently heard first, FANOUT at most, online in the roster, never this character. On the new sync engine nobody says HELLO:
-- the choice is in each character's own `accounts` record (`rs`), and who is here with the addon is known from Sync:Peers.
function Rares:Recipients()
	local out, t, own = {}, now(), me()
	if ns.Store:OnEngine() then
		state.peers = {}
		for name, peer in pairs(ns.Sync:Peers()) do
			local rec = ns.Store:Get("accounts", peer.guid)
			if rec and rec.rs == 1 then state.peers[name] = t - (peer.ago or 0) end
		end
	end
	for name, at in pairs(state.peers) do
		local member = ns.Store:Member(name)
		if at <= t - Rares.PEER_TTL then
			state.peers[name] = nil
		elseif member and member.online and member.guid ~= own then
			out[#out + 1] = { name = name, at = at }
		end
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	local names = {}
	for i = 1, #out do
		if i > Rares.FANOUT then break end
		names[i] = out[i].name
	end
	return names
end

---------------------------------------------------------------------------------------------------------------------
-- Sending (RARE-03, §3.2, §3.3)
---------------------------------------------------------------------------------------------------------------------
-- The times this account sent one in the last hour (saved: a /reload does not reset the rate).
local function sentTimes(t)
	local book = ns.Community.Book()
	if not book then return {} end
	if type(book.rares) ~= "table" then book.rares = {} end
	local keep = {}
	for _, at in ipairs(type(book.rares.sent) == "table" and book.rares.sent or {}) do
		if type(at) == "number" and at > t - 3600 then keep[#keep + 1] = at end
	end
	book.rares.sent = keep
	return keep
end

local function rateAllows(t)
	local times = sentTimes(t)
	if #times >= Rares.PER_HOUR then return false end
	local last = times[#times]
	return not last or t - last >= Rares.GAP
end

-- Sends a sighting. Returns the number of members it was queued for, or nil and why.
local function share(s)
	if not Rares.Enabled() then return nil, "off" end
	if demo() then return nil, "demo" end
	if compat().InInstance() then return nil, "instance" end
	local t = floor(now())
	prune(t)
	local key = mergeKey(s)
	if rowFor(key, t) then return nil, "recent" end
	if not rateAllows(t) then return nil, "rate" end
	local count = 0
	for _, name in ipairs(Rares:Recipients()) do
		local msg = { t = "RARE", u = s.u, n = s.n, c = s.c, z = s.z, s = s.s, at = s.at }
		if ns.Transport and ns.Transport:Send("WHISPER", msg,
			{ target = name, prio = "BULK", ttl = Rares.TTL, key = "RARE|" .. name .. "|" .. key }) then
			count = count + 1
		end
	end
	if count == 0 then return nil, "nobody" end
	local times = sentTimes(t)
	times[#times + 1] = t
	state.asked[key] = t
	state.stats.sent = state.stats.sent + 1
	state.stats.whispers = state.stats.whispers + count
	add(s, nil)
	return count
end

function Rares:Pending(id)
	local p = state.pending[id]
	if not (p and p.ends > now() and Rares.Enabled()) then return nil end
	return p.sighting
end

-- The sightings waiting for Share, newest first: { id, sighting fields, ends }.
function Rares:PendingList()
	local out, t = {}, now()
	if not Rares.Enabled() then return out end
	for id, p in pairs(state.pending) do
		if p.ends > t then
			local row = copyRow(p.sighting)
			row.id, row.ends = id, p.ends
			out[#out + 1] = row
		end
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.id < b.id
	end)
	return out
end

function Rares:Confirm(id)
	local s = self:Pending(id)
	if not s then return nil, "gone" end
	local count, why = share(s)
	if count or why == "recent" then
		state.pending[id] = nil
		emit("RARE_SEEN")
	end
	return count, why
end

local function ask(s, key)
	local id = key .. "@" .. s.at
	state.pending[id] = { sighting = s, key = key, ends = s.at + Rares.ASK_TTL }
	state.asked[key] = s.at
	local notice = ns.Notify and ns.Notify:Post(Rares.MODULE, "ask", { key = id, text = "RARES_NOTICE_ASK",
		args = { s.n, s.z }, view = "rares", still = function() return Rares:Pending(id) ~= nil end })
	if not notice then say(ns.Locales.Sentences(L()["RARES_NOTICE_ASK"]:format(s.n, s.z), L()["RARES_ASK_HOW"])) end
	emit("RARE_SEEN")
end

-- What the game shows (the target or a name plate): only rare creatures, only outside instances and battlegrounds.
function Rares:Look(unit)
	if not Rares.Enabled() or demo() or compat().InInstance() then return end
	local s = sightingOf(unit)
	if not (s and Rares.AUTO[s.c]) then return end
	local t = s.at
	prune(t)
	local key = mergeKey(s)
	if s.s == "dead" then   -- still waiting for Share: it goes out as what it is now
		for _, p in pairs(state.pending) do
			if p.key == key then p.sighting.s = "dead" end
		end
	end
	if state.asked[key] or rowFor(key, t) then return end
	if ns.Community.Me("raresAuto") then
		share(s)   -- refused (the rate, nobody listening): nothing is remembered, the next look tries again
	else
		ask(s, key)
	end
end

function Rares:ShareTarget()
	if not Rares.Enabled() then return nil, "off" end
	local s = sightingOf("target")
	if not s then return nil, "target" end
	local count, why = share(s)
	if count or why == "recent" then
		for id, p in pairs(state.pending) do
			if p.key == mergeKey(s) then state.pending[id] = nil end
		end
		emit("RARE_SEEN")
	end
	return count, why
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving (RARE-01..RARE-04)
---------------------------------------------------------------------------------------------------------------------
local function drop(why)
	state.stats.dropped[why] = (state.stats.dropped[why] or 0) + 1
	return false, why
end

function Rares:Receive(msg, sender, dist)
	if not (ns.Community and ns.Community.Enabled()) then return false, "off" end
	if not Rares.Enabled() or demo() then return drop("off") end
	if dist ~= "WHISPER" then return drop("dist") end
	local member = ns.Store:Member(sender)
	if not member or member.guid == me() then return drop("member") end
	local t = floor(now())
	local ok, why = Rares.ValidMessage(msg, t)
	if not ok then return drop(why) end
	local times = {}
	for _, at in ipairs(state.heard[member.name] or {}) do
		if at > t - 3600 + Rares.IN_SLACK then times[#times + 1] = at end
	end
	state.heard[member.name] = times
	if #times >= Rares.PER_HOUR or (times[#times] and t - times[#times] < Rares.GAP - Rares.IN_SLACK) then
		return drop("rate")
	end
	times[#times + 1] = t
	prune(t)
	state.stats.received = state.stats.received + 1
	local s = { u = msg.u, n = msg.n, c = msg.c, z = msg.z, s = msg.s, at = msg.at }
	local roster = ns.Roster and member.guid and ns.Roster:ByGUID(member.guid)
	local name = roster and (roster.short or roster.name) or compat().SplitName(sender)
	local row, new = add(s, name, roster and roster.classFile)
	-- somebody else told the guild already: not asked, and not offered any more
	for id, p in pairs(state.pending) do
		if p.key == row.key then state.pending[id] = nil end
	end
	if new and ns.Notify then
		ns.Notify:Post(Rares.MODULE, "seen", { key = row.key .. "@" .. row.at, text = "RARES_NOTICE_SEEN",
			args = { s.n, s.z }, view = "rares" })
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The command, debug and wiring
---------------------------------------------------------------------------------------------------------------------
local WHY = { off = "RARES_ERR_OFF", demo = "RARES_ERR_DEMO", target = "RARES_ERR_TARGET", instance = "RARES_ERR_INSTANCE",
	recent = "RARES_ERR_RECENT", rate = "RARES_ERR_RATE", nobody = "RARES_ERR_NOBODY", gone = "RARES_ERR_GONE" }

-- What to tell the player after Share.
function Rares.ResultText(count, why)
	if count then return L()["RARES_SHARED"]:format(count) end
	return L()[WHY[why] or "RARES_ERR_OFF"]
end

-- `input` is what was typed after /accord: "rares" opens the page, "rares share" shares the target, or the newest
-- sighting that waits.
function Rares.Command(input)
	local word = tostring(input or ""):lower():match("^%s*%S+%s+(%S+)")
	if word ~= "share" then
		if Rares.Enabled() then
			if ns.addon then ns.addon:OpenView("rares") end
		else
			say(L()["RARES_ERR_OFF"])
			if ns.addon then ns.addon:OpenView("settings:community") end
		end
		return
	end
	local count, why = Rares:ShareTarget()
	if why == "target" then
		local pending = Rares:PendingList()[1]
		if pending then count, why = Rares:Confirm(pending.id) end
	end
	say(Rares.ResultText(count, why))
end

-- Counts only: never a name, a creature or a zone (SPEC-09 §6).
function Rares:DebugLines()
	local s = state.stats
	local dropped = {}
	for why, n in pairs(s.dropped) do dropped[#dropped + 1] = why .. " " .. n end
	sort(dropped)
	return { ("Rare sightings: %s; sent %d (%d whisper(s)), received %d, dropped: %s; %d member(s) could receive one"):format(
		Rares.Enabled() and "on" or "off", s.sent, s.whispers, s.received, #dropped > 0 and concat(dropped, ", ") or "none",
		#self:Recipients()) }
end

if ns.Codec then
	ns.Codec:RegisterType("RARE", { u = "number", n = "string", c = "string", z = "string", s = "string", at = "number" })
end

if ns.Notify then
	ns.Notify:Register(Rares.MODULE, { label = "NOTICE_MODULE_RARES", order = 58, feature = "community",
		-- a sighting is never saved: its notices leave the history at logout, and after KEEP
		session = Rares.KEEP,
		open = function() if ns.addon then ns.addon:OpenView(Rares.Enabled() and "rares" or "settings:community") end end,
		kinds = {
			{ id = "ask", level = "normal", off = "SET_NOTICE_RARES_ASK", group = "RARES_NOTICE_ASK_MANY",
				action = { label = "RARES_SHARE", seconds = 20,
					valid = function(entry) return entry.key ~= nil and Rares:Pending(entry.key) ~= nil end,
					run = function(entry) say(Rares.ResultText(Rares:Confirm(entry.key))) end } },
			{ id = "seen", level = "normal", off = "SET_NOTICE_RARES_SEEN", group = "RARES_NOTICE_SEEN_MANY" },
		} })
end

if ns.addon then
	ns.addon.Rares = Rares
	ns.EmbedEvents(Rares)
	pcall(Rares.RegisterEvent, Rares, "PLAYER_TARGET_CHANGED", function() Rares:Look("target") end)
	pcall(Rares.RegisterEvent, Rares, "NAME_PLATE_UNIT_ADDED", function(_, unit) Rares:Look(unit) end)
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) ~= "table" then return end
			if msg.t == "RARE" then Rares:Receive(msg, sender, dist) else Rares:Heard(msg, sender, dist) end
		end)
		-- a player who leaves the feature keeps nothing of it
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if not Rares.Enabled() then
				state.rows, state.pending, state.asked, state.heard = {}, {}, {}, {}
				if ns.Notify then ns.Notify:Drop(Rares.MODULE) end
				emit("RARE_SEEN")
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function() Rares:Reset() end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.Community and ns.Community.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Community", function() return Rares:DebugLines() end)
			end
		end)
	end
end
