-- Discovery: the request GPROF for a guild's public profile and its answer, between a player without a guild and the
-- player they asked (M20.4; SPEC-25 §6-§7, DIS-01-DIS-03, DIS-07, DIS-09; ADR 0035; SPEC-10 Q143-Q146, Q150, Q152, Q153,
-- Q165-Q169). Lua 5.1.
--
-- The one exception to "nothing leaves the guild" (ADR 0035): only the parts of the profile the officers switched on,
-- only as the answer to a request, only by whisper, only to the player who asked.
--
--   asker (no guild)                              the player asked (in a guild with Accord)
--   ask   { h = held fingerprint, n = guild[, a = 1 automatic] }  ->
--                       <- data { g, f, p, st, rp, gs, h, at, lg[, c] } | same { h, st, rp, gs, lg[, c] } | none { g }
--   lask  { h = the logo's fingerprint `lg` }  ->   (only after a data or same, only when the logo is not held yet)
--                                              <- logo { h, c = the logo's code } (#401, SPEC-25 §6.7)
--
-- Asking (Discovery:Ask): only a character without a guild (Q143), never the player themself, never a player of the other
-- faction (Q152); the same player at most once every ASK_EVERY seconds (the copy held is shown instead), at most
-- ASK_LIMIT requests in all, where a request with no answer from the name asked stops counting after FREE_AFTER seconds
-- (#472; the same player still waits ASK_EVERY); the request leaves without a guild key (Transport opts.guildless) and is dropped if the
-- character joins a guild meanwhile. It waits WAIT seconds; then the game's information is shown (§7): the guild's name
-- of the unit at once, its members with an inspect (Q153). An answer counts only from the name asked and within ACCEPT
-- seconds; with a unit its guild name must be the one the game gives for that unit, else it is dropped (Q150). Anything
-- else that arrives is dropped. The answer is made safe again here: the closed list of the public fields
-- (Discovery.CleanProfile), the closed list of the statistics (GuildStats.ForAnswer), of the raid progress
-- (RaidProgress.ForAnswer, #399) and of the activity numbers (GuildActivity.ForAnswer, #400), the fingerprint computed again.
-- Answering (Discovery:OnMessage, k = "ask"): only the player asked, from their own copy of the record (no relay, Q144),
-- in a guild, not in demo mode, and only once the first sync exchange is over or the record is here (Sync:Lacks); one
-- answer per sender every ANSWER_EVERY seconds, at most DATA_LIMIT `data` and ALL_LIMIT answers an hour, then silence
-- (Q145). An answer that has not left within ANSWER_TTL seconds is dropped. It carries GuildProfile.Answer only: the
-- guild's name and faction from the game, the parts switched on, the statistics when Members is on and enough are active;
-- never a name of a member, a note or another set (SPEC-25 §6.5).
-- The custom logo (#401, SPEC-25 §6.7) travels apart, on demand: a data or same answer carries only its fingerprint `lg`
-- (when the profile is published and the guild has a logo); the asker that does not hold that logo, and shows logos
-- (GuildLogo.Shown), asks for it with `lask`; the member answers `logo` only to a sender it answered within LOGO_AFTER
-- seconds, once per sender every LOGO_EVERY seconds, at most LOGO_LIMIT an hour, then silence. The code is checked again
-- (GuildLogo.Clean, the same fingerprint) before it is kept. A client up to 0.23 ignores `lg` and drops `lask`.
-- Nothing of a request is saved: the limits are in memory (with the names asked, never written, never in /accord debug).
-- The copies received are kept on this computer in AzerothAccordPersonalDB.discovered (Data/Discovered.lua, M20.5, Q147),
-- without the name of the player asked; Discovery:Held reads them.
-- Automatic requests of the realm guild catalogue (M24.3; SPEC-25 §16.4; ADR 0044; switch "catalog"): Discovery:Auto,
-- on a character without a guild, at PLAYER_TARGET_CHANGED, UPDATE_MOUSEOVER_UNIT and GROUP_ROSTER_UPDATE (never a
-- nameplate). The unit is another player of the same faction with a guild the game gives; the guild is not in the list,
-- or its copy is older than a day, and it was not asked for a day (the sleep is Discovered's `asked`, written when the
-- request leaves). The same `ask` with `a = 1`, silent in the chat, apart from the manual requests and their limits: one
-- at a time (WAIT seconds or the answer), at least AUTO_EVERY seconds apart, never in combat, during the boss silence,
-- inside an instance while the pause is on, while the client blocks messages, in a guild, or in the first
-- Transport.GUILDLESS_GRACE seconds after login (IsInGuild may lag). A guild skipped is asked at the next meeting; when
-- a request ends, the units still there (target, mouseover, group) are looked at again, so no name is queued.
-- Who answers an automatic request (M24.4; SPEC-25 §16.5, CAT-01): only a member whose guild chose the catalogue
-- (GuildCatalog:Listed(): the officers' switch and a published profile), with the same data or same answer and `c = 1`,
-- inside the limits above; any other stays silent and keeps no trace of it. What is kept (§16.3, §16.7, Q278): only an
-- answer with `c = 1` (a member up to 0.23 ignores `a` and answers as to a right-click) from the guild the game gave
-- for the unit, marked `cat`; silent, and the logo is not asked. UPDATE_MOUSEOVER_UNIT with GetGuildInfo("mouseover")
-- for a player of another guild, and many short whispers in a capital, are not proven in the real client [verify].
-- A right-click right after such an answer (M24.5, SPEC-25 §16.16): the member does not answer again for ANSWER_EVERY, so
-- nothing leaves and what just arrived is shown (the copy kept, or the answer of an older client, now asked by hand).
-- Load full profile (M24.5, owner 2026-12-04): the logo of a guild of the catalogue is asked only by the button on its
-- page, never by a right-click or by an answer on its own. The button asks only for the logo a member who answered less
-- than LOGO_AFTER ago (`lask`); else it sends a request by hand, with its limits, to the player targeted when they are of
-- that guild, or to a member who answered in this session (their name only in memory), and the logo follows.
-- D:LogoWaiting(entry), D:LoadTarget(entry), D:LoadFull(entry).
-- Switch: Features.On("discovery"). Off: no request leaves, none is answered, whatever arrives is dropped.
-- Bus: DISCOVERY_UPDATED(request) a request changed (asked, answered, no answer, the game's information read).
local ADDON_NAME, ns = ...
ns = ns or {}
local D = {}
ns.Discovery, ns.modules = D, ns.modules or {}
ns.modules.Discovery = D

local type, pairs, ipairs, tostring, next, pcall = type, pairs, ipairs, tostring, next, pcall
local floor, ceil, max = math.floor, math.ceil, math.max
local lower, gsub, format = string.lower, string.gsub, string.format

D.TYPE = "GPROF"
D.ASK_EVERY = 600            -- asker: the same player at most once in 10 minutes (SPEC-25 §6.3)
D.ASK_LIMIT = { 6, 600 }     -- asker: at most 6 requests in 10 minutes
D.FREE_AFTER = 120           -- asker: a request still without any answer after 2 minutes leaves ASK_LIMIT (#472)
D.WAIT = 15                  -- asker: seconds before "no answer" (Q144)
D.ACCEPT = 30                -- asker: an answer counts only within 30 s of the request
D.ANSWER_EVERY = 600         -- answerer: one answer per sender in 10 minutes, the others ignored in silence
D.DATA_LIMIT = { 20, 3600 }  -- answerer: at most 20 `data` an hour
D.ALL_LIMIT = { 40, 3600 }   -- answerer: at most 40 answers an hour
D.ANSWER_TTL = 20            -- answerer: an answer that has not left within 20 s is dropped
D.INSPECT_EVERY = 10         -- at most one inspect of Accord every 10 s (Q153)
D.INSPECT_WAIT = 5           -- seconds INSPECT_READY may take
D.NAME_MAX = 48              -- characters of a guild name in an answer (the game allows 24)
D.FACTIONS = { Horde = true, Alliance = true }
D.LOGO_AFTER = 60            -- answerer: a logo only to a sender answered (data or same) within the last minute
D.LOGO_EVERY = 600           -- answerer: one logo per sender in 10 minutes
D.LOGO_LIMIT = { 20, 3600 }  -- answerer: at most 20 logos an hour
D.LOGO_TTL = 30              -- answerer: a logo that has not left within 30 s is dropped
D.AUTO_EVERY = 5             -- asker: at least 5 s between two automatic requests (SPEC-25 §16.4, Q278)

local state, stats
local function resetState()
	state = {
		requests = {},   -- form key of the name asked -> the request (the latest one per player)
		current = nil,   -- the latest request (the Discover panel of M20.5)
		asks = {},       -- this player's requests that count for ASK_LIMIT
		answered = {},   -- form key of a sender -> when it was answered (ANSWER_EVERY)
		dataLog = {}, allLog = {},   -- times of the answers sent (DATA_LIMIT, ALL_LIMIT)
		logoAnswered = {}, logoLog = {},   -- the logos sent: per sender (LOGO_EVERY), their times (LOGO_LIMIT)
		inspect = nil,   -- { at, guid, unit, request, done }
		inspectAt = nil, -- when Accord last started an inspect
		auto = nil,      -- the latest automatic request (the pace of M24.3)
		autos = {},      -- form key of the name asked automatically -> its request, while an answer may count
		members = {},    -- form key of a member whose automatic answer was kept -> that request (for AskedFor)
		recent = {},     -- form key of a member who answered on their own -> what arrived, for ANSWER_EVERY (M24.5)
		logoFrom = {},   -- guild name in lower case -> the latest answer naming a logo: { sender, at, lg, asked }
		seq = 0,
	}
end
local function resetStats()
	stats = { asks = 0, refused = {}, answersIn = {}, dropped = {}, heard = 0, ignored = {}, sent = {}, inspects = 0,
		noAnswer = 0, logosAsked = 0, logosIn = 0,
		autoSent = 0, autoSilent = 0, autoIn = {}, autoSkipped = {},
		autoHeard = 0, autoOut = 0,    -- as the member asked: automatic requests heard and answered
		autoShown = 0 }                -- right-clicks answered with what had just arrived (M24.5)
end
resetState()
resetStats()
D.state = function() return state end

local function compat() return ns.Compat end
local function now() return compat().Now() end
local function serverNow() return compat().ServerTime() end
local function L(key) return ns.L and ns.L[key] or key end
local function say(text) if ns.addon and text then ns.addon:Print(text) end end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local loginAt   -- when the addon was enabled (the automatic requests wait for the game to know the guild)
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function count(t, key) t[key] = (t[key] or 0) + 1 end

function D.Enabled() return ns.Features ~= nil and ns.Features.On("discovery") end

-- "Name Surname", "Name-Surname", both with "-Forever", and the case are one spelling.
local function formKey(name) return compat().FormKey(name) end
local function shown(name) return compat().ShownName(name) end
D.FormKey = formKey

-- true when a sender the game gave is the name asked: the same spelling, or the same name with the player's realm on
-- one side only.
function D.SameName(asked, sender)
	local a, b = formKey(asked), formKey(sender)
	if not a or not b then return false end
	if a == b then return true end
	local realm = compat().Player.Realm()
	if not realm then return false end
	realm = lower(realm)
	return a .. "-" .. realm == b or b .. "-" .. realm == a
end

-- Keeps the times of `log` that are inside the window; returns how many are left.
local function prune(log, window, t)
	local keep = {}
	for _, at in ipairs(log) do if t - at < window then keep[#keep + 1] = at end end
	for i = #log, 1, -1 do log[i] = nil end
	for i, at in ipairs(keep) do log[i] = at end
	return #log
end

-- Drops the senders of `map` whose time (the value, or its `field`) is out of the window: called on insert (review
-- M-25), so the answer limits keep the table small.
local function sweep(map, window, t, field)
	for key, v in pairs(map) do
		if t - (field and v[field] or v) >= window then map[key] = nil end
	end
end

-- Keeps the requests that still count for ASK_LIMIT: an answered one for the whole window, one with no answer for
-- FREE_AFTER seconds only (far beyond WAIT and ACCEPT, so a freed one is never still in flight). Returns how many are
-- left and the seconds until the first of them leaves.
local function pruneAsks(t)
	local keep, soonest = {}, nil
	for _, r in ipairs(state.asks) do
		local left = (r.heard and D.ASK_LIMIT[2] or D.FREE_AFTER) - (t - r.at)
		if left > 0 then
			keep[#keep + 1] = r
			if not soonest or left < soonest then soonest = left end
		end
	end
	state.asks = keep
	return #keep, soonest or 0
end

---------------------------------------------------------------------------------------------------------------------
-- What a received answer may hold
---------------------------------------------------------------------------------------------------------------------
local PUBLIC
local function publicFields()
	if not PUBLIC then
		PUBLIC = {}
		for _, part in ipairs(ns.GuildProfile.PARTS) do
			for _, f in ipairs(part.fields) do PUBLIC[f] = true end
		end
		for _, f in ipairs(ns.GuildProfile.PUBLIC_SERVICE) do PUBLIC[f] = true end
	end
	return PUBLIC
end

-- The public profile of an answer made safe: GuildProfile.Sanitize (Guild Finder's rules), then only the fields of the
-- closed list of the parts and the public service fields; nil when it is not a table.
function D.CleanProfile(p)
	if type(p) ~= "table" then return nil end
	local clean = ns.GuildProfile.Sanitize(p)
	local out = {}
	for f in pairs(publicFields()) do
		if clean[f] ~= nil then out[f] = clean[f] end
	end
	return out
end

-- A guild's name from an answer: plain text, at most NAME_MAX characters; nil otherwise.
function D.CleanName(g)
	if type(g) ~= "string" then return nil end
	local clean = ns.GuildProfile.CleanText(g, D.NAME_MAX)
	if type(clean) ~= "string" or clean == "" or clean ~= g then return nil end
	return clean
end

local function isPrint(h) return type(h) == "string" and h:match("^%x%x%x%x%x%x%x%x$") ~= nil end

-- The identity of a guild seen from outside (Q150): realm, faction and name.
function D.GuildId(name, faction)
	if type(name) ~= "string" then return nil end
	return lower(compat().Player.RealmKey()) .. "|" .. tostring(faction or "?") .. "|" .. lower(name)
end

-- The copy held for a guild (Data/Discovered.lua: the list of Discovered guilds), or nil.
function D:Held(name, faction)
	return ns.Discovered and ns.Discovered:Find(name, faction) or nil
end

local function hold(entry, byHand)
	return ns.Discovered and ns.Discovered:Put(entry, byHand) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Asking
---------------------------------------------------------------------------------------------------------------------
-- The target of a request: { name, unit?, guid?, faction?, guild? } from a unit token or a name; nil plus a reason.
function D.Target(spec)
	local C = compat()
	if type(spec) == "string" then spec = { name = spec } end
	if type(spec) ~= "table" then return nil, "target" end
	if spec.unit then
		local u = C.Unit.Player(spec.unit)
		if not u then return nil, C.Unit.IsSelf(spec.unit) and "self" or "target" end
		return u
	end
	local name = spec.name
	if type(name) == "string" and type(spec.server) == "string" and spec.server ~= "" and not name:find("-", 1, true) then
		name = name .. "-" .. spec.server
	end
	if type(name) ~= "string" then return nil, "target" end
	name = (gsub(gsub(name, "^%s+", ""), "%s+$", ""))
	if name == "" or not C.PlainName(name) then return nil, "target" end
	if ns.Transport and ns.Transport.IsSelf(name) then return nil, "self" end
	return { name = name, guild = type(spec.guild) == "string" and spec.guild or nil }   -- a member known to be of it
end

-- Whether this player may ask `target` (a table of D.Target) now: true, or false plus a reason ("off", "demo", "guild",
-- "faction", "wait", "busy") and, for "wait" and "busy", the seconds left.
function D:CanAsk(target)
	if not D.Enabled() then return false, "off" end
	if demo() then return false, "demo" end
	if inGuild() then return false, "guild" end
	local mine = compat().Player.Faction()
	if target and target.faction and mine and target.faction ~= mine then return false, "faction" end
	local t = now()
	local r = target and state.requests[formKey(target.name)]
	if r and t - r.at < D.ASK_EVERY then return false, "wait", D.ASK_EVERY - (t - r.at) end
	local counting, free = pruneAsks(t)
	if counting >= D.ASK_LIMIT[1] then return false, "busy", free end
	return true
end

local function finishInspect(request)
	local i = state.inspect
	if not i or i.done or (request and i.request ~= request) then return end
	i.done = true
	compat().Unit.ClearInspect()   -- only an inspect Accord started gets here
end

-- The game's information about the unit asked (§7): the guild's name now, the members after an inspect.
local function readGame(request, u)
	request.game = { guild = u.guild }
	local C = compat()
	local t = now()
	if state.inspectAt and t - state.inspectAt < D.INSPECT_EVERY then count(stats.refused, "inspectWait") return end
	if C.InCombat() then count(stats.refused, "inspectCombat") return end
	if C.Unit.InspectOpen() then count(stats.refused, "inspectWindow") return end
	if not (u.guid and C.Unit.CanInspect(u.unit)) then count(stats.refused, "inspectNo") return end
	if not C.Unit.NotifyInspect(u.unit) then return end
	state.inspectAt = t
	state.inspect = { at = t, guid = u.guid, unit = u.unit, request = request }
	stats.inspects = stats.inspects + 1
	local i = state.inspect
	C.After(D.INSPECT_WAIT, function()
		if state.inspect == i and not i.done then finishInspect(request) end
	end)
end

function D:OnInspectReady(guid)
	local i = state.inspect
	local C = compat()
	guid = C.Readable(guid)   -- a secret GUID is "not the one asked for", never compared
	if not i or i.done or guid == nil or guid ~= i.guid then return end
	local u = C.Unit.Player(i.unit)
	if u and u.guid == guid then
		local info = C.Unit.InspectGuild(i.unit)
		local game = i.request.game or {}
		i.request.game = game
		if info then
			game.members = info.members
			game.points = info.points and info.points > 0 and info.points or nil
			game.guild = game.guild or info.name
		end
		emit("DISCOVERY_UPDATED", i.request)
	end
	finishInspect(i.request)
end

local function gameLine(request)
	local g = request.game
	if not (g and g.guild) then
		return request.unit and L("DISC_GAME_NO_GUILD") or L("DISC_TARGET_TO_SEE")
	end
	if g.members then return L("DISC_GAME_MEMBERS"):format(g.guild, g.members) end
	return L("DISC_GAME_GUILD"):format(g.guild)
end
D.GameLine = gameLine

local function sendAsk(request, heldPrint)
	return ns.Transport:Send("WHISPER", { t = D.TYPE, k = "ask", h = heldPrint, n = request.gameGuild },
		{ target = request.name, guildless = true, ttl = D.WAIT, key = D.TYPE .. "|ask|" .. request.key })
end

-- What the player `target` sent on their own less than ANSWER_EVERY ago, when it is still of the guild the unit shows.
local function recentFrom(target)
	local t = now()
	for _, r in pairs(state.recent) do
		if t - r.at < D.ANSWER_EVERY and D.SameName(target.name, r.sender)
			and (not target.guild or lower(target.guild) == lower(r.guild)) then
			return r
		end
	end
	return nil
end

-- Defined with the answers below: asks for the logo of a copy received.
local wantLogo

-- The member who named the logo `lg` of guild `g` (their name in memory only): they send it for LOGO_AFTER after that.
local function noteLogo(g, sender, lg)
	if not (g and sender and type(lg) == "string") then return end
	sweep(state.logoFrom, D.LOGO_AFTER, now(), "at")
	state.logoFrom[lower(g)] = { sender = sender, at = now(), lg = lg }
end

-- A request answered without asking: `request.show` opens the Discover page once, as a new request does (Q167).
local function showAnswer(request, quiet)
	state.current = request
	stats.autoShown = stats.autoShown + 1
	request.show = true
	if not quiet and request.guildName then
		say(L(request.status == "none" and "DISC_NONE" or "DISC_GOT"):format(request.guildName))
	end
	emit("DISCOVERY_UPDATED", request)
	return request
end

-- The member does not answer again for ANSWER_EVERY (§6.3): a right-click shows what they sent a moment ago, as an answer
-- to it. The copy is the one held, or the one that arrived (an answer without `c`, or a guild taken out since). Returns
-- the request, or nil when there is nothing to show (the request then leaves as usual).
local function showRecent(target, r, quiet)
	local entry
	if not r.none then
		entry = D:Held(r.guild)
		if not (entry and (entry.got or 0) >= r.got) then entry = hold(r.copy, true) end
		if not entry then return nil end
	end
	local key = formKey(target.name)
	state.seq = state.seq + 1
	local request = { id = state.seq, name = target.name, key = key, at = r.at, asked = r.got, unit = target.unit,
		guid = target.guid, gameGuild = target.guild or r.guild, status = r.none and "none" or "data",
		guildName = entry and entry.g or r.guild, held = entry, answeredAt = r.got, heard = true }
	state.requests[key] = request
	-- the member sends the logo only just after their answer (§6.7): the right-click asks while they still do
	if entry and now() - r.at < D.LOGO_AFTER then wantLogo(request, entry, r.lg, r.sender) end
	return showAnswer(request, quiet)
end

-- A right-click on a player asked a moment ago, whose guild was taken out since: the copy they sent comes back.
local function bringBack(target, quiet)
	local request = state.requests[formKey(target.name)]
	if not (request and request.status == "data" and request.held) then return nil end
	local note = ns.Discovered and ns.Discovered:Note(request.held.g, request.held.f)
	if not (note and note.hidden) then return nil end
	local entry = hold(request.held, true)
	if not entry then return nil end
	request.held = entry
	return showAnswer(request, quiet)
end

-- Asks the player `spec` ({ unit = token } or { name = "Name-Surname" [, server] } or a name) for their guild's public
-- profile. `loadLogo`: the click of *Load full profile*, which also brings the logo of a guild of the catalogue. Returns the request, or false plus a reason of D.Target / CanAsk / the transport and the seconds left. Tells
-- the player in the chat what happened.
function D:Ask(spec, quiet, loadLogo)
	local target, why = D.Target(spec)
	if not target then
		if not quiet then say(L(why == "self" and "DISC_SELF" or "DISC_NO_TARGET")) end
		return false, why
	end
	local ok, reason, left = self:CanAsk(target)
	if ok or reason == "busy" then   -- nothing leaves, so the limit of requests does not apply
		local recent = recentFrom(target)
		local shown = recent and showRecent(target, recent, quiet)
		if shown then return shown end
	elseif reason == "wait" then
		local shown = bringBack(target, quiet)
		if shown then return shown end
	end
	if not ok then
		count(stats.refused, reason)
		if not quiet then
			if reason == "wait" then say(L("DISC_WAIT"):format(shown(target.name), max(1, ceil(left / 60))))
			elseif reason == "busy" then say(L("DISC_BUSY"):format(max(1, ceil(left / 60))))
			elseif reason == "guild" then say(L("DISC_IN_GUILD"))
			elseif reason == "faction" then say(L("DISC_FACTION"))
			elseif reason == "demo" then say(L("DISC_DEMO")) end
		end
		return false, reason, left
	end
	local key = formKey(target.name)
	state.seq = state.seq + 1
	local request = { id = state.seq, name = target.name, key = key, at = now(), asked = serverNow(), unit = target.unit,
		guid = target.guid, gameGuild = target.guild, status = "asking", loadLogo = loadLogo or nil }
	local held = target.guild and self:Held(target.guild)
	request.heldPrint = held and held.h or nil
	local item, err = sendAsk(request, request.heldPrint)
	if not item then
		count(stats.refused, "send")
		return false, err
	end
	state.requests[key], state.current = request, request
	state.asks[#state.asks + 1] = request
	stats.asks = stats.asks + 1
	if target.unit then readGame(request, target) end
	if not quiet then say(L("DISC_ASKING"):format(shown(target.name))) end
	emit("DISCOVERY_UPDATED", request)
	compat().After(D.WAIT, function()
		if request.status == "asking" and state.requests[key] == request then
			request.status = "noanswer"
			stats.noAnswer = stats.noAnswer + 1
			if not quiet then
				say(L("DISC_NO_ANSWER"))
				say(gameLine(request))
			end
			emit("DISCOVERY_UPDATED", request)
		end
	end)
	return request
end

-- The names of the players asked in this session whose answer named guild `g` (data, same or none), newest first: the
-- members an application to that guild goes to (M22.1, Q228). By hand, or on their own when the answer was kept
-- (M24.4: a catalogue guild too can be applied to). In memory only, like the requests.
function D:AskedFor(g)
	local out = {}
	if type(g) ~= "string" then return out end
	local newest = {}   -- form key of the name -> its latest request naming the guild
	local function take(requests)
		for key, r in pairs(requests) do
			if r.guildName and lower(r.guildName) == lower(g) and (r.status == "data" or r.status == "none")
				and not (newest[key] and newest[key].at >= r.at) then
				newest[key] = r
			end
		end
	end
	take(state.requests)
	take(state.members)
	local list = {}
	for _, r in pairs(newest) do list[#list + 1] = r end
	table.sort(list, function(a, b) return a.at > b.at end)
	for _, r in ipairs(list) do out[#out + 1] = r.name end
	return out
end

-- The latest request (for the Discover panel of M20.5), or nil.
function D:Current() return state.current end
function D:Request(name) return state.requests[formKey(name)] end

---------------------------------------------------------------------------------------------------------------------
-- Load full profile (M24.5)
---------------------------------------------------------------------------------------------------------------------
-- true when the page of `entry` has something to load: a guild of the catalogue whose last answer named a logo that is
-- not held, while this player shows custom logos.
function D.LogoWaiting(entry)
	return D.Enabled() and D.CatalogEnabled() and type(entry) == "table" and entry.cat == true and entry.lg ~= nil
		and entry.lh ~= entry.lg and ns.GuildLogo ~= nil and ns.GuildLogo.Shown() == true
end

-- Whom *Load full profile* would ask for `entry`, or nil and why ("asking", "busy", "demo", "none": no member can be
-- asked now): { logoFrom } for a member who answered less than LOGO_AFTER ago (only the logo is asked: no request, so no
-- limit of requests), else a target for D:Ask: the player targeted first, then the members who answered in this session,
-- newest first. A member who answered on their own less than ANSWER_EVERY ago does not answer again.
function D:LoadTarget(entry)
	if type(entry) ~= "table" or type(entry.g) ~= "string" then return nil, "none" end
	if demo() then return nil, "demo" end
	local guild = lower(entry.g)
	local from = state.logoFrom[guild]
	if from and from.lg == entry.lg then
		if from.asked then
			if now() - from.asked < D.WAIT then return nil, "asking" end
		elseif now() - from.at < D.LOGO_AFTER then
			return { logoFrom = from }
		end
	end
	for _, r in pairs(state.requests) do
		if r.status == "asking" and r.gameGuild and lower(r.gameGuild) == guild and now() - r.at < D.WAIT then
			return nil, "asking"
		end
	end
	local candidates = {}
	local u = compat().Unit.Player("target")
	if u and u.guild and lower(u.guild) == guild and (not u.faction or u.faction == entry.f) then
		candidates[1] = { unit = "target", name = u.name, guild = u.guild }
	end
	for _, name in ipairs(self:AskedFor(entry.g)) do candidates[#candidates + 1] = { name = name, guild = entry.g } end
	local why = "none"
	for _, c in ipairs(candidates) do
		if not recentFrom(c) then
			local ok, reason = self:CanAsk(c)
			if ok then return c end
			if reason == "busy" then why = reason end
		end
	end
	return nil, why
end

-- The logo alone, from a member who answered a moment ago: it is received as the logo of a request of theirs.
local function loadLogo(entry, from)
	local key = formKey(from.sender)
	local request = state.requests[key]
	if not (request and request.status == "data") then
		state.seq = state.seq + 1
		request = { id = state.seq, name = from.sender, key = key, at = from.at, status = "data", gameGuild = entry.g,
			guildName = entry.g, heard = true }
	end
	request.held, request.loadLogo, request.logoWant = entry, true, nil
	wantLogo(request, entry, from.lg, from.sender)
	if not request.logoWant then return false, "send" end
	state.requests[key], from.asked = request, now()
	return request
end

-- The click of *Load full profile*: the logo from a member who answered a moment ago, else a request by hand to
-- D:LoadTarget; silent in the chat (the player did not pick the member, whose name is never shown; the page says how it
-- goes). Returns the request, or false and why.
function D:LoadFull(entry)
	local c, why = self:LoadTarget(entry)
	if not c then return false, why end
	if c.logoFrom then return loadLogo(entry, c.logoFrom) end
	return self:Ask(c.unit and { unit = c.unit } or { name = c.name, guild = c.guild }, true, true)
end

---------------------------------------------------------------------------------------------------------------------
-- Automatic requests from units (M24.3, SPEC-25 §16.4)
---------------------------------------------------------------------------------------------------------------------
function D.CatalogEnabled() return ns.Features ~= nil and ns.Features.On("catalog") end

-- The unit tokens that are a meeting; never a nameplate.
local function meetingUnit(unit)
	if type(unit) ~= "string" then return false end
	return unit == "target" or unit == "mouseover" or unit:match("^party%d$") ~= nil or unit:match("^raid%d%d?$") ~= nil
end

-- Why no automatic request may leave now, whatever the unit: nil when one may.
local function autoBlocked()
	local C = compat()
	if C.InCombat() then return "combat" end
	if ns.Transport.BossSilence() then return "boss" end
	if (C.InInstance()) then return "instance" end
	if ns.Transport.Blocked() then return "held" end   -- the ask would expire in the queue and the guild would sleep
	if loginAt and now() - loginAt < ns.Transport.GUILDLESS_GRACE then return "login" end
	return nil
end

-- Seconds until the next automatic request may leave: AUTO_EVERY after the latest, and WAIT while it has no answer.
local function autoPace()
	local a = state.auto
	if not a then return 0 end
	return max(0, a.at + (a.heard and D.AUTO_EVERY or max(D.AUTO_EVERY, D.WAIT)) - now())
end

-- true when this player asked `name`, or somebody of `guild`, by hand a moment ago: that request is enough.
local function askedByHand(name, guild)
	local t = now()
	local r = state.requests[formKey(name)]
	if r and t - r.at < D.ASK_EVERY then return true end
	for _, other in pairs(state.requests) do
		if other.status == "asking" and other.gameGuild and lower(other.gameGuild) == lower(guild) then return true end
	end
	return false
end

-- An automatic request ended (answered, or silent after WAIT): once the pace allows, the units still there are looked
-- at again. A guild met while it waited is asked then, if the game still shows one of its members.
local function lookLater()
	local s = state
	compat().After(autoPace() + 0.1, function()
		if state == s then D:AutoLook() end
	end)
end

-- The unit `unit` was met (target, mouseover, a party or raid member): asks for its guild's public profile on its own
-- when SPEC-25 §16.4 allows it. Returns the request, or false plus a reason. Nothing is written in the chat. `quiet`:
-- a look again, its skips are not counted.
function D:Auto(unit, quiet)
	if not (D.Enabled() and D.CatalogEnabled()) then return false, "off" end
	if demo() then return false, "demo" end
	local C = compat()
	if inGuild() or C.Guild.InGuild() then return false, "guild" end
	if not meetingUnit(unit) then return false, "unit" end
	local function skip(reason)
		if not quiet then count(stats.autoSkipped, reason) end
		return false, reason
	end
	local blocked = autoBlocked()
	if blocked then return skip(blocked) end
	local u = C.Unit.Player(unit)   -- another player, never oneself
	if not u then return false, "unit" end
	local mine = C.Player.Faction()
	if not mine or u.faction ~= mine then return false, "faction" end
	local guild = D.CleanName(u.guild)
	if not guild then return false, "noguild" end
	local note = ns.Discovered:Note(guild, mine)
	local t = serverNow()
	if note then
		if note.hidden then return skip("hidden") end
		if note.asked and t - note.asked < ns.Discovered.SLEEP then return skip("sleep") end
		if note.p and t - (note.got or 0) < ns.Discovered.SLEEP then return skip("sleep") end
	end
	if askedByHand(u.name, guild) then return skip("recent") end
	if autoPace() > 0 then return skip("wait") end
	local request = { name = u.name, at = now(), gameGuild = guild, heldPrint = note and note.p and note.h or nil }
	local item = ns.Transport:Send("WHISPER",
		{ t = D.TYPE, k = "ask", a = 1, h = request.heldPrint, n = guild },
		{ target = u.name, guildless = true, ttl = D.WAIT, key = D.TYPE .. "|auto" })
	if not item then return skip("send") end
	ns.Discovered:Asked(guild, mine, t)
	local key = formKey(u.name)
	request.key = key
	sweep(state.autos, D.ACCEPT + 1, request.at, "at")
	state.autos[key], state.auto = request, request
	stats.autoSent = stats.autoSent + 1
	local s = state
	C.After(D.WAIT, function()
		if state ~= s or request.heard then return end
		stats.autoSilent = stats.autoSilent + 1
		if state.auto == request then lookLater() end
	end)
	return request
end

-- The party or raid members, one request at most.
function D:AutoGroup(quiet)
	if not (D.Enabled() and D.CatalogEnabled()) or autoPace() > 0 or compat().InCombat() then return false end
	for _, unit in ipairs(compat().Group.Units()) do
		local request = self:Auto(unit, quiet)
		if request then return request end
	end
	return false
end

-- The units still there, after an automatic request.
function D:AutoLook()
	return self:Auto("target", true) or self:Auto("mouseover", true) or self:AutoGroup(true)
end

local function dropIn(reason) count(stats.dropped, reason) return false, reason end

local function GL() return ns.GuildLogo end

-- The logo of the copy held for g/f when it is still the one of fingerprint `lg`: lc, lh to carry into the new copy.
local function keptLogo(g, f, lg)
	if not (isPrint(lg) and GL()) then return nil end
	local old = D:Held(g, f)
	if old and old.lc and old.lh == lg then return old.lc, old.lh end
	return nil
end

-- The wait of an automatic request is over: any answer from the name asked, kept or not.
local function endAutoWait(msg, request)
	request.heard = true
	count(stats.autoIn, msg.k)
	if state.auto == request then lookLater() end
end

-- What an answer to an automatic request holds, checked against the unit it was asked from: the entry to keep (not yet
-- kept), { none = true } for a `none`, or nil and why it does not count.
local function autoCopy(msg, request)
	local mine = compat().Player.Faction()
	if msg.k == "data" then
		local g = D.CleanName(msg.g)
		if not g then return nil, "shape" end
		if not mine or msg.f ~= mine then return nil, "faction" end
		if lower(g) ~= lower(request.gameGuild) then return nil, "guild" end
		local p = D.CleanProfile(msg.p)
		if not p then return nil, "shape" end
		local lc, lh = keptLogo(g, mine, msg.lg)
		local at = type(msg.at) == "number" and msg.at == floor(msg.at) and msg.at >= 0 and msg.at or p.upd
		return { g = g, f = mine, p = p, h = ns.GuildProfile.Print(p), at = at,
			st = ns.GuildStats and ns.GuildStats.ForAnswer(msg.st) or nil, rp = msg.rp, gs = msg.gs,
			got = serverNow(), confirmed = true, lg = isPrint(msg.lg) and msg.lg or nil, lc = lc, lh = lh }
	elseif msg.k == "same" then
		local held = D:Held(request.gameGuild)
		if not (held and isPrint(msg.h) and msg.h == held.h and held.h == request.heldPrint) then return nil, "same" end
		local lc, lh = keptLogo(held.g, held.f, msg.lg)
		return { g = held.g, f = held.f, p = held.p, at = held.at, st = msg.st, rp = msg.rp, gs = msg.gs,
			got = serverNow(), confirmed = true, lg = isPrint(msg.lg) and msg.lg or nil, lc = lc, lh = lh }
	elseif msg.k == "none" then
		local g = D.CleanName(msg.g)
		if g and lower(g) ~= lower(request.gameGuild) then return nil, "guild" end
		return { none = true }
	end
	return nil, "kind"
end

-- Keeps in memory what a member sent on their own, for a right-click in the time they do not answer again (M24.5).
local function remember(request, sender, msg, copy)
	sweep(state.recent, D.ANSWER_EVERY, now(), "at")
	state.recent[request.key] = { sender = sender, at = now(), got = serverNow(), guild = request.gameGuild,
		none = copy.none, copy = not copy.none and copy or nil, lg = isPrint(msg.lg) and msg.lg or nil }
	if not copy.none then noteLogo(copy.g, sender, copy.lg) end
end

-- The answer to an automatic request (SPEC-25 §16.3, §16.7). The wait ends whatever it is; it is kept only with `c = 1`
-- (the member's guild chose the catalogue: one up to 0.23 ignores `a` and answers as to a right-click, Q278) and only
-- for the guild the game gave for the unit. Kept: marked `cat`, confirmed by the game. Nothing in the chat, no logo
-- asked. A refused answer leaves the guild asleep (`asked`).
local function onAutoAnswer(msg, request, sender)
	if request.heard then return dropIn("again") end
	endAutoWait(msg, request)
	local copy, why = autoCopy(msg, request)
	if msg.c ~= 1 then
		if copy then remember(request, sender, msg, copy) end   -- shown only if the player asks by right-click
		return dropIn("unlisted")
	end
	if copy and copy.none then copy, why = nil, "kind" end   -- a guild of the catalogue never answers `none`
	if not copy then return dropIn(why) end
	copy.cat = true
	remember(request, sender, msg, copy)
	local entry = hold(copy)
	if not entry then return dropIn("shape") end   -- also a guild the player took out meanwhile (Discovered:Put)
	request.status, request.guildName, request.held, request.answeredAt = "data", entry.g, entry, entry.got
	state.members[request.key] = request
	emit("DISCOVERY_UPDATED", request)
	return true
end

-- After a data or same answer: asks the same player for the logo `lg` when this player shows logos and does not hold it.
-- The logo of a guild of the catalogue is asked only by *Load full profile* (`request.loadLogo`, owner 2026-12-04).
function wantLogo(request, entry, lg, sender)
	if not (isPrint(lg) and entry and GL() and GL().Shown()) then return end
	if entry.cat and D.CatalogEnabled() and not request.loadLogo then return end
	if entry.lh == lg then return end
	local item = ns.Transport:Send("WHISPER", { t = D.TYPE, k = "lask", h = lg },
		{ target = sender or request.name, guildless = true, ttl = D.WAIT, key = D.TYPE .. "|lask|" .. request.key })
	if not item then count(stats.refused, "logoSend") return end
	request.logoWant, request.logoAt = lg, now()
	stats.logosAsked = stats.logosAsked + 1
end

-- The logo of a request asked with `lask`: only from the name asked, the fingerprint asked, within ACCEPT seconds.
local function onLogo(msg, sender)
	local request
	for _, r in pairs(state.requests) do
		if D.SameName(r.name, sender) then request = r break end
	end
	if not (request and request.logoWant and request.held) then return dropIn("logoUnasked") end
	if msg.h ~= request.logoWant then return dropIn("logoPrint") end
	if now() - (request.logoAt or 0) > D.ACCEPT then return dropIn("logoLate") end
	local code = GL() and GL().Clean(msg.c)
	if not code or GL().Print(code) ~= request.logoWant then return dropIn("logoShape") end
	if not D:Held(request.held.g, request.held.f) then return dropIn("logoGone") end   -- taken out meanwhile
	local copy = {}
	for k, v in pairs(request.held) do copy[k] = v end
	copy.lc, copy.lh = code, request.logoWant
	local entry = hold(copy)
	if not entry then return dropIn("logoShape") end
	request.held, request.logoWant, request.logoAt = entry, nil, nil
	stats.logosIn = stats.logosIn + 1
	emit("DISCOVERY_UPDATED", request)
	return true
end

-- An answer from `sender`: only to a request of this player, from the name asked, within ACCEPT seconds.
local function onAnswer(msg, sender)
	local request
	for _, r in pairs(state.requests) do
		if D.SameName(r.name, sender) then request = r break end
	end
	local auto
	for _, r in pairs(state.autos) do
		if D.SameName(r.name, sender) and now() - r.at <= D.ACCEPT then auto = r break end
	end
	-- a request by hand still waiting for this player takes the answer; else it is the automatic one's
	local byHand = request and (request.status == "asking" or request.status == "noanswer") and now() - request.at <= D.ACCEPT
	if auto and not byHand then return onAutoAnswer(msg, auto, sender) end
	-- `c = 1` answers an automatic request: a right-click that overtook it takes the answer (the member sends only one
	-- in ANSWER_EVERY), the automatic wait ends too and the guild is marked as one of the catalogue (§16.6)
	local fromCatalog
	if auto and msg.c == 1 then
		fromCatalog = true
		if not auto.heard then endAutoWait(msg, auto) end
		-- what the automatic request knew from its unit holds for this answer too (a right-click from the chat)
		request.gameGuild = request.gameGuild or auto.gameGuild
		request.heldPrint = request.heldPrint or auto.heldPrint
	end
	if not request then return dropIn("unasked") end
	request.heard = true   -- any answer from the name asked, kept or dropped, keeps its place in ASK_LIMIT
	if not (request.status == "asking" or request.status == "noanswer") then return dropIn("again") end
	if now() - request.at > D.ACCEPT then return dropIn("late") end
	local mine = compat().Player.Faction()
	if msg.k == "none" then
		local g = D.CleanName(msg.g)
		if request.gameGuild and g and lower(g) ~= lower(request.gameGuild) then return dropIn("guild") end
		request.status, request.guildName, request.answeredAt = "none", g or request.gameGuild, serverNow()
		count(stats.answersIn, "none")
		if request.guildName then say(L("DISC_NONE"):format(request.guildName)) else say(L("DISC_NONE_UNNAMED")) end
	elseif msg.k == "data" then
		local g, f = D.CleanName(msg.g), msg.f
		if not g then return dropIn("shape") end
		if not D.FACTIONS[f] or (mine and f ~= mine) then return dropIn("faction") end
		if request.gameGuild and lower(g) ~= lower(request.gameGuild) then return dropIn("guild") end
		local p = D.CleanProfile(msg.p)
		if not p then return dropIn("shape") end
		local st = ns.GuildStats and ns.GuildStats.ForAnswer(msg.st) or nil
		local at = type(msg.at) == "number" and msg.at == floor(msg.at) and msg.at >= 0 and msg.at or p.upd
		local lc, lh = keptLogo(g, f, msg.lg)
		local entry = hold({ g = g, f = f, p = p, h = ns.GuildProfile.Print(p), at = at, st = st, rp = msg.rp, gs = msg.gs,
			got = serverNow(), confirmed = request.gameGuild ~= nil, cat = fromCatalog, lg = isPrint(msg.lg) and msg.lg or nil,
			lc = lc, lh = lh }, true)
		if not entry then return dropIn("shape") end
		noteLogo(entry.g, sender, entry.lg)
		wantLogo(request, entry, msg.lg, sender)
		request.status, request.guildName, request.held, request.answeredAt = "data", g, entry, entry.got
		count(stats.answersIn, "data")
		say(L("DISC_GOT"):format(g))
		if not entry.confirmed then say(L("DISC_UNCONFIRMED")) end
	elseif msg.k == "same" then
		local held = request.gameGuild and D:Held(request.gameGuild)
		if not (held and isPrint(msg.h) and msg.h == held.h and held.h == request.heldPrint) then return dropIn("same") end
		local lc, lh = keptLogo(held.g, held.f, msg.lg)
		held = hold({ g = held.g, f = held.f, p = held.p, at = held.at, st = msg.st, rp = msg.rp, gs = msg.gs,
			got = serverNow(), confirmed = held.confirmed, cat = fromCatalog, lg = isPrint(msg.lg) and msg.lg or nil,
			lc = lc, lh = lh }, true) or held
		noteLogo(held.g, sender, held.lg)
		wantLogo(request, held, msg.lg, sender)
		request.status, request.guildName, request.held, request.answeredAt = "data", held.g, held, held.got
		count(stats.answersIn, "same")
		say(L("DISC_GOT"):format(held.g))
	else
		return dropIn("kind")
	end
	finishInspect(request)
	emit("DISCOVERY_UPDATED", request)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Answering
---------------------------------------------------------------------------------------------------------------------
local function ignore(reason) count(stats.ignored, reason) return false, reason end

-- An ask from `sender` (anyone, inside or outside the roster): the answer from this player's own copy of the record.
-- An automatic one (`a`, SPEC-25 §16.5) is answered only by a guild that chose the catalogue (CAT-01), with `c = 1`;
-- otherwise silence, and nothing is remembered of it, so a request by hand right after is still answered.
local function onAsk(msg, sender)
	stats.heard = stats.heard + 1
	local auto = msg.a ~= nil
	if auto then stats.autoHeard = stats.autoHeard + 1 end
	if demo() then return ignore("demo") end
	if not inGuild() then return ignore("guildless") end
	if auto and not (ns.GuildCatalog and ns.GuildCatalog:Listed()) then return ignore("unlisted") end
	local GP = ns.GuildProfile
	local rec = GP:Get()
	if not rec and not (ns.Sync and ns.Sync.Lacks and not ns.Sync:Lacks("gprofile")) then return ignore("sync") end   -- the guild may have one
	local t, key = now(), formKey(sender)
	local last = state.answered[key]
	if last and t - last < D.ANSWER_EVERY then return ignore("sender") end
	if prune(state.allLog, D.ALL_LIMIT[2], t) >= D.ALL_LIMIT[1] then return ignore("hour") end
	local stats7, extra = nil, {}
	if rec and GP.PartOn(rec, "members") and ns.GuildStats then stats7 = ns.GuildStats:Current() end
	if rec and GP.PartOn(rec, "raids") and ns.RaidProgress then extra.rp = ns.RaidProgress:Current() end
	if rec and GP.PartOn(rec, "numbers") and ns.GuildActivity then extra.gs = ns.GuildActivity:Current() end
	local answer = rec and GP.Answer(rec, stats7, extra) or nil
	local code = answer and GL() and GL():Get()
	local lg = code and GL().Print(code) or nil
	local C = compat()
	local g = C.Guild.GuildName()
	local out
	if not answer then
		if auto then return ignore("unlisted") end   -- never a `none` on its own
		out = { k = "none", g = g }
	elseif isPrint(msg.h) and msg.h == answer.h then
		out = { k = "same", h = answer.h, st = answer.st, rp = answer.rp, gs = answer.gs, lg = lg }
	else
		if prune(state.dataLog, D.DATA_LIMIT[2], t) >= D.DATA_LIMIT[1] then return ignore("hour") end
		out = { k = "data", g = g, f = C.Player.Faction(), p = answer.p, st = answer.st, rp = answer.rp, gs = answer.gs,
			h = answer.h, at = answer.at, lg = lg }
	end
	out.t = D.TYPE
	if auto then out.c = 1 end
	local item = ns.Transport:Send("WHISPER", out, { target = sender, prio = "NORMAL", ttl = D.ANSWER_TTL,
		key = D.TYPE .. "|answer|" .. key })
	if not item then return ignore("send") end
	sweep(state.answered, max(D.ANSWER_EVERY, D.LOGO_AFTER + 1), t)   -- `lask` reads it for LOGO_AFTER
	state.answered[key] = t
	state.allLog[#state.allLog + 1] = t
	if out.k == "data" then state.dataLog[#state.dataLog + 1] = t end
	count(stats.sent, out.k)
	if auto then stats.autoOut = stats.autoOut + 1 end
	return true, out.k
end

-- A `lask` from `sender`: the logo, only to a sender answered within LOGO_AFTER seconds, only the logo asked for.
local function onLogoAsk(msg, sender)
	if demo() then return ignore("demo") end
	if not inGuild() then return ignore("guildless") end
	local t, key = now(), formKey(sender)
	local answered = state.answered[key]
	if not (answered and t - answered <= D.LOGO_AFTER) then return ignore("logoUnasked") end
	local last = state.logoAnswered[key]
	if last and t - last < D.LOGO_EVERY then return ignore("logoSender") end
	if prune(state.logoLog, D.LOGO_LIMIT[2], t) >= D.LOGO_LIMIT[1] then return ignore("logoHour") end
	local GP = ns.GuildProfile
	local rec = GP:Get()
	if not (rec and GP.Public(rec) and GL()) then return ignore("logoNone") end
	local code = GL():Get()
	if not (code and isPrint(msg.h) and GL().Print(code) == msg.h) then return ignore("logoNone") end
	local item = ns.Transport:Send("WHISPER", { t = D.TYPE, k = "logo", h = msg.h, c = code },
		{ target = sender, prio = "NORMAL", ttl = D.LOGO_TTL, key = D.TYPE .. "|logo|" .. key })
	if not item then return ignore("send") end
	sweep(state.logoAnswered, D.LOGO_EVERY, t)
	state.logoAnswered[key] = t
	state.logoLog[#state.logoLog + 1] = t
	count(stats.sent, "logo")
	return true, "logo"
end

function D:OnMessage(msg, sender, dist)
	if type(msg) ~= "table" or msg.t ~= D.TYPE then return false end
	if dist ~= "WHISPER" then return dropIn("dist") end
	if not D.Enabled() then return dropIn("off") end
	if ns.Transport and ns.Transport.IsSelf(sender) then return dropIn("self") end
	if msg.k == "ask" then return onAsk(msg, sender) end
	if msg.k == "data" or msg.k == "same" or msg.k == "none" then return onAnswer(msg, sender) end
	if msg.k == "lask" then return onLogoAsk(msg, sender) end
	if msg.k == "logo" then return onLogo(msg, sender) end
	return dropIn("kind")
end

---------------------------------------------------------------------------------------------------------------------
-- /accord guild [name]
---------------------------------------------------------------------------------------------------------------------
-- `/accord guild <name>` asks that player; `/accord guild` alone asks the player targeted.
function D.Command(input)
	local rest = type(input) == "string" and input:match("^%s*%S+%s+(.-)%s*$") or nil
	if rest and rest ~= "" then return D:Ask({ name = rest }) end
	if not compat().Unit.Player("target") then
		say(L("DISC_NO_TARGET"))
		return false, "target"
	end
	return D:Ask({ unit = "target" })
end

-- A change of guild: the requests and the answerer's counters start again (the copies held stay: they are the player's,
-- in Data/Discovered.lua).
function D:Reset()
	resetState()
end

function D:ResetAll()
	resetState()
	resetStats()
end

local function countsText(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = k .. " " .. t[k] end
	return #parts > 0 and table.concat(parts, ", ") or "-"
end

-- Counts only: never a name, a guild or a GUID (SPEC-25 §6.3, SPEC-09 §6).
function D:DebugLines()
	local s = stats
	return {
		("Discovery: %s; menu %s"):format(D.Enabled() and "on" or "off", ns.Pages.Ask("discovery.menu") or "-"),
		("  asked %d (refused: %s), no answer %d, answers in: %s, dropped: %s"):format(s.asks, countsText(s.refused),
			s.noAnswer, countsText(s.answersIn), countsText(s.dropped)),
		("  requests heard %d, answered: %s, ignored: %s; inspects %d; copies held %d"):format(s.heard, countsText(s.sent),
			countsText(s.ignored), s.inspects, ns.Discovered and ns.Discovered:Count() or 0),
		("  logos asked %d, received %d"):format(s.logosAsked, s.logosIn),
		D.CatalogEnabled() and ("  automatic: asked %d, no answer %d, answers in: %s, skipped: %s; heard %d, answered %d, "
			.. "shown again %d"):format(s.autoSent, s.autoSilent, countsText(s.autoIn), countsText(s.autoSkipped), s.autoHeard,
			s.autoOut, s.autoShown) or nil,
	}
end

if ns.Codec then ns.Codec:RegisterType(D.TYPE, { k = "string" }) end

if ns.addon then
	ns.addon.Discovery = D
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == D.TYPE then D:OnMessage(msg, sender, dist) end
		end)
		ns.Bus:On("GUILD_CHANGED", function() D:Reset() end)
	end
	ns.EmbedEvents(D)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not D.Enabled() then return end
			D:RegisterEvent("INSPECT_READY", function(_, guid) D:OnInspectReady(guid) end)
			if D.CatalogEnabled() then   -- M24.3: the meetings; never a nameplate (SPEC-25 §16.4)
				loginAt = now()
				pcall(D.RegisterEvent, D, "PLAYER_TARGET_CHANGED", function() D:Auto("target") end)
				pcall(D.RegisterEvent, D, "UPDATE_MOUSEOVER_UNIT", function() D:Auto("mouseover") end)
				pcall(D.RegisterEvent, D, "GROUP_ROSTER_UPDATE", function() D:AutoGroup() end)
			end
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Discovery", function() return D:DebugLines() end) end
		end)
	end
end
