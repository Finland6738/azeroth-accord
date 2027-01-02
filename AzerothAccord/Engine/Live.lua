-- Engine/Live: the new sync engine in the real client (M30.1, SPEC-29 §6). Lua 5.1. ON for everybody since M31.4 (Live.AUTO; the tests
-- switch it off where they do not ask for it). Only a vault file written by a newer Accord keeps it off.
--
-- It gives the engine's parts what they ask of the game (Core/Compat.lua) and of the modules (Store.SETS), and gives the modules
-- the facade in place of the records of Net/Store.lua:
--
--   guild session  (Engine/Guild.lua)   looks at the guild's events, and every second while it is not certain. The engine's guild is its
--                                       NUMBER (Data/GuildKey.lua), in the file and in every signature: a change of name is nothing here
--   key            (Engine/Keys.lua)    made when there are enough readings, officers' too; pasting one is optional. Without one: listens only
--   node           (Engine/Node.lua)    one for the known guild; another guild is another node with data of its own
--
-- Live.Build(opts) makes the same on tables and functions that a test gives.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Live = {}
ns.Engine.Live, ns.modules = Live, ns.modules or {}
ns.modules.EngineLive = Live

local pairs, ipairs, next, type, tonumber, pcall = pairs, ipairs, next, type, tonumber, pcall
local Eng = ns.Engine

Live.TICK = 0.25         -- seconds
Live.HERE = 1800         -- seconds: a client heard in this time counts as here
Live.ROSTER = 30         -- seconds between two pictures at most

local state = { open = {} }   -- node, facade, session, roster, keys, g, here; open: Live.Page

---------------------------------------------------------------------------------------------------------------------
-- What the modules say about their sets
---------------------------------------------------------------------------------------------------------------------
-- A set that officers and the ranks they chose write (the handbook, the announcements): nil = the roster does not say.
local function writers(rev)
	local def = ns.Store.SETS[rev.s]
	if not def or not def.writer then return false end
	local member = ns.Store:MemberByGUID(rev.a)
	if not member then return nil end
	return def.writer(Eng.Facade.Record(rev, Eng.Revision.Body(rev)) or {}, member) == true
end

---------------------------------------------------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------------------------------------------------
-- Are two characters one player's? Nil while a list of characters that could say so is not here.
function Live.SameAccount(a, b)
	local S = ns.Store
	if a == b or S:SameAccount(a, b) then return true end
	if S:Get("accounts", a) and S:Get("accounts", b) then return false end
	return nil
end

-- opts: g the guild's tables, guildKey, key or nil, roster, me(), now(), clock(), random(), send(...), hold(), blocked(), may(what),
-- guidOf(sender), online(), officersHere(), intro(yield), paged(), wants(set, writer), job(label, fn, always), emit(set, id, origin, what,
-- yield). Returns the facade and the node.
function Live.Build(opts)
	local facade
	local node
	local function resting(set) return node ~= nil and node:IsAway() and not Eng.Sets.Get(set).away and not (node.byHand and node.byHand.set == set) end
	node = Eng.Node.New({ g = opts.g, key = opts.key, closed = opts.closed, guildKey = opts.guildKey, now = opts.now, clock = opts.clock, random = opts.random, me = opts.me,
		send = opts.send, hold = opts.hold, blocked = opts.blocked, away = opts.away, may = opts.may, roster = opts.roster, guidOf = opts.guidOf, online = opts.online,
		wants = opts.wants, paged = opts.paged, plain = Live.Plain, job = opts.job, event = opts.event, intro = opts.intro, officersHere = opts.officersHere,
		sameAccount = Live.SameAccount,
		rule = function(rev) if facade then return facade:Rule(rev) end end, never = function(rev) if facade then return facade:Rule(rev, true) end end,
		standing = function(rev) return facade ~= nil and facade:Standing(rev) end,
		gone = function(rev) return facade ~= nil and facade:GoneWith(rev) end, allGone = function(writer, set) return facade ~= nil and facade:AllGone(writer, set) end,
		yield = opts.yield, short = opts.short, writers = writers, within = function(rev) return facade == nil or facade:Within(rev) end,
		refused = function(set, why) ns.Store:CountRefused(why == "right" and "authority" or why == "rule" and "owner" or why, set) end,   -- today's words
		-- the sets with a fixed number of days have it in Engine/Sets.lua; the others say it themselves
		ends = function(set, id, body, day)
			local days = Eng.Sets.Get(set).days
			if days then return day + days end
			return facade and facade:Ends(set, id, body, day) or nil
		end,
		known = function() if facade then facade:Waited() end end,
		came = function(rev, name) if facade then facade:Came(rev, name) end end,
		changed = function(set, tag) if facade then facade:Changed(set, tag) end end })
	opts.g.later, opts.g.left, opts.g.departed = opts.g.later or {}, opts.g.left or {}, opts.g.departed or {}
	facade = Eng.Facade.New({ node = node, later = opts.g.later, after = ns.Compat.After, gone = opts.gone, defs = ns.Store.SETS, store = ns.Store, active = function(set) return ns.Store.IsActive(set) end,
		size = function(rec) return ns.Config.EstimateSize(rec) end, emit = opts.emit, sameAccount = Live.SameAccount, failed = Live.Failed,
		resting = resting, told = opts.told, left = opts.g.left, departed = opts.g.departed, dropped = function(set, rec) return ns.Store:IsDropped(set, rec) or facade:Hidden(set, rec) end,
		keeps = function(set, rec) local keep = ns.Officer and ns.Officer.KEEP[set] return keep ~= nil and keep(rec, rec.id) == true end,
		own = function()
			local out = { opts.me() }
			for _, c in ipairs(ns.Accounts and ns.Accounts:OwnChars() or {}) do out[#out + 1] = c.guid end
			return out
		end })
	return facade, node
end

---------------------------------------------------------------------------------------------------------------------
-- The real client
---------------------------------------------------------------------------------------------------------------------
-- "on"; nil when the file is a newer Accord's, or in a test that did not ask for it.
Live.AUTO = true
function Live.Mode()
	local _, why = Eng.Vault.DB(false)
	return why ~= "newer" and Live.AUTO and "on" or nil
end
local function bus() return ns.Bus end

-- The facade while the engine answers for the modules, else nil: Net/Store.lua asks it before its own tables.
-- While the engine runs and has no guild open, nothing is here and nothing can be written: never today's tables.
local CLOSED = { Records = function() return {} end, Get = function() return nil end, Later = function() return false end,
	Put = function() return nil, "guild" end, Prune = function() return 0 end }
function Live.Facade()
	if state.facade or not state.session then return state.facade end
	return not (ns.Demo and ns.Demo:IsActive()) and CLOSED or nil
end

-- true while the engine should answer and cannot yet: the guild is not certain, its file is being read, or nobody knows yet who is an
-- officer, and what officers wrote would look as if it were not there.
function Live.Opening() return Live.Mode() == "on" and not state.ready and not (ns.Demo and ns.Demo:IsActive()) end

-- The guild's name for the modules: the one that the guild session is sure of, and nil until its file is read.
function Live.Name(key)
	if Live.Mode() ~= "on" or ns.Demo and ns.Demo:IsActive() then return key end
	return state.ready and state.session.name or nil
end

-- An error in the rule of a module: told like one in a listener of the Bus, and the engine goes on.
function Live.Failed(err)
	if ns.Diagnostics and ns.Diagnostics.Capture then pcall(ns.Diagnostics.Capture, err) end
	if type(geterrorhandler) == "function" then pcall(function() geterrorhandler()(err) end) end
end

local function compat() return ns.Compat end
-- In demo mode the game's answers are those of an invented guild: the engine stops, and starts again at the exit.
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function clock() return compat().Now() end
-- The server's time, asked of the game once a frame: every record that is read asks for the day.
local timeAt, timeIs
local function now()
	local t = GetTime()
	if t ~= timeAt then timeAt, timeIs = t, compat().ServerTime() end
	return timeIs
end

local function send(prefix, text, dist, target)
	if dist == "WHISPER" then   -- the spelling that works, and no "not found" of the game in the chat
		target = ns.Transport.Whispering(target)
		if not target then return Eng.Wire.OFFLINE end
	end
	local ok, code = pcall(C_ChatInfo.SendAddonMessage, prefix, text, dist, target)
	if not ok then return -1 end
	if code == true or code == nil then return 0 end
	return tonumber(code) or -2
end

local function read()
	local G, P, name = compat().Guild, compat().Player, ns.GuildKey.Compute()
	local me, picture = nil, state.roster and state.roster:Current()
	if picture and P.GUID() then me = picture.members[P.GUID()] ~= nil end
	return { inGuild = G.InGuild(), name = name, key = ns.GuildKey.Number(), kept = ns.GuildKey.NumberOf(name), torn = G.TwoNames(), me = me }
end

-- A player's name in one way, as AceComm gives a sender to the rest of the addon: without the player's own realm, and a realm without
-- its spaces ("Bob-Burning Blade" is "Bob-BurningBlade"). Who is not in the guild has no GUID here, so the name has to be enough.
function Live.Plain(name)
	if type(name) ~= "string" then return name end
	local first, realm = name:match("^([^%-]+)%-(.+)$")
	if first then name = first .. "-" .. realm:gsub("[%s%-]", "") end
	return Ambiguate and Ambiguate(name, "none") or name
end

-- The GUID of a sender: the names come in more than one spelling, and the Store knows them all. The rank is the picture's.
local function guidOf(sender)
	local m = ns.Store:Member(sender)
	return m and m.guid or nil
end

-- Is a rank an officers' one? Nil while the client has not told its permissions: never a "no" by itself (ENG-S3).
local function officerRank(rank)
	local G = compat().Guild
	if rank ~= 0 and not G.RankTold(rank) then return nil end
	return G.RankIsOfficer(rank) == true
end

local function buildRoster()
	local t = clock()
	-- a build that never ended (an error in it) does not stop the next ones
	if (state.building and t - state.building < 2 * Live.ROSTER) or t < (state.rosterAt or 0) then state.late = true return end   -- made by the tick
	state.building, state.rosterAt, state.late = t, t + Live.ROSTER, nil
	ns.Executor:Run("check", "engine roster", function(yield)
		local _, changed = state.roster:Build(yield)
		state.building = nil
		if not changed then return end   -- the same as before, as nearly always: nothing is worked out again
		if state.node then state.node:RightsChanged() end
		if state.facade then state.facade:All() end
		if state.ready and ns.Officer then ns.Officer:CheckDemotion() end
	end, { key = "engine roster", instance = true, onDrop = function() state.building = nil end })
end

local function here(t)
	local n = 1
	for name, at in pairs(state.here) do if t - at <= Live.HERE then n = n + 1 else state.here[name] = nil end end
	return n
end

-- What is still being written goes into the file. After it the facade answers on: other modules write at the logout too, and who of them
-- is told of it first is not known.
local function close()
	if state.facade then state.facade:Close() end
	if state.node then state.node:Logout() end
end
local function stop()
	close()
	state.node, state.facade, state.g, state.guild, state.ready, state.openAt, state.readyAfter = nil, nil, nil, nil, nil, nil, nil
end

-- The short-lived sets (group listings, rallies) stay in the tables of Net/Store.lua with their rules: the engine only carries them.
local function heardShort(set, id, body, author, sender)
	body.id, body.author = id, author
	ns.Store:Accept(set, body, { sender = sender, dist = "GUILD" })
end

-- What a player was told by whisper goes first (Groups:Accept): who was accepted must not read that the group closed. A record
-- waits for it, and for room in the lane, SOON seconds at most; those in which nothing may go out do not count.
Live.SOON = 10
local function say(set, rec, target, left)
	local node = state.node
	rec = ns.Store:Get(set, rec.id)   -- as it is now, not as it was when the wait began; one that is gone is not said
	if not node or demo() or not rec then return end
	local body, waits = ns.Store.Copy(rec), left > 0 and ns.Transport:Waits("GAPP")
	body.id, body.author = nil, nil
	if waits or not node.services:Say(set, rec.id, body, target) and left > 0 then
		compat().After(0.5, function() say(set, rec, target, node.host.hold() and left or left - 0.5) end)
	end
end

local function sayShort(set, id, origin)
	local def = ns.Store.SETS[set]
	local rec = origin == "local" and def and def.volatile and ns.Store:Get(set, id)
	if rec then say(set, rec, nil, Live.SOON) end
end

-- The answer of a module to who asks for these records (Groups:OnAsk, Rallies:OnAsk): Transport:Send gives it here.
function Live.Answer(msg, target)
	local def = msg.t == "REC" and ns.Store.SETS[msg.s]
	if not def or not def.volatile or not target or not state.node then return false end
	for _, rec in ipairs(msg.r) do say(msg.s, rec, target, Live.SOON) end
	return true
end

-- The guild was told what is here. The modules wait for it once in a login, to begin what needs the others' answers, when they know the guild.
local function said()
	state.said = not state.ready
	if state.ready and bus() then ns.Bus:Emit("SYNC_HELLO", true) end
end

-- The modules learn the guild when every record is ready to be read, the roster says who is an officer and this computer has a key to
-- write with. Without one of the last two for WAIT seconds they learn it all the same: what depends on it comes later.
Live.WAIT = 60
local function ready()
	if state.ready or state.preparing or not state.facade then return end
	if not (state.roster:Current() and state.node.writer) and clock() < state.openAt + Live.WAIT then return end
	local facade = state.facade
	state.preparing = true
	ns.Executor:Run("check", "engine records", function(yield)
		facade:Prepare(yield)
		state.preparing = nil
		if state.facade ~= facade then return end
		state.ready = true
		state.readyAfter, state.readied = clock() - (state.readied and state.openAt or state.startedAt or state.openAt), true   -- for /accord debug
		ns.Role:Refresh(true)
		facade:PublishAll()                   -- what waited for its time at the last logout
		facade:TellBeside()
		if state.said then said() end
		local node = state.node
		Live.Job("engine leaves", function(pause)
			Eng.Vault.Lists(node.g, pause, function(writer, shelf) node.ledger:Relist(writer, shelf, nil, pause) end)
			Eng.Vault.Leaves(node.g, pause, function(leaf)
				local rev = node.ledger.revs[leaf]
				node.ledger:DropRevision(leaf)
				if rev and Eng.Sets.Get(rev.s) and type(rev.i) == "string" then facade:Changed(rev.s, Eng.Revision.Tag(rev.s, rev.i), rev.i) end
			end)
		end)
	end, { instance = true, onDrop = function() state.preparing = nil end })   -- in an instance too: a /reload in a raid must not leave
	                                                                          -- the player without the guild's data
end

-- A job of the engine. When the executor has too many: what came from others is left out, because it comes again; what this client
-- itself has to do is tried again a second later.
Live.LATER = { ["engine sign"] = true, ["engine meet"] = true, ["engine sweep"] = true, ["engine show"] = true,
	["engine paste"] = true, ["engine revoke"] = true, ["engine write"] = true, ["engine publish"] = true, ["engine leaves"] = true, ["engine delete"] = true }
-- What runs inside an instance too: nothing else is begun there (Engine/Away.lua).
Live.THERE = { ["engine raid"] = true, ["engine sign"] = true, ["engine write"] = true, ["engine show"] = true, ["engine publish"] = true,
	["engine answer"] = true, ["engine announcement"] = true, ["engine key"] = true, ["engine direct"] = true, ["engine hand"] = true,
	["engine receive"] = true }
function Live.Job(label, fn, always)
	local onDrop = Live.LATER[label] and function() compat().After(1, function() Live.Job(label, fn, always) end) end or nil
	return ns.Executor:Run("receive", label, fn, { onDrop = onDrop, instance = Live.THERE[label], always = always })
end

-- The node of the known guild. Called when the guild is certain, and again when the key is made.
local function open()
	local key = state.session:Key()
	if not key or demo() or state.foreign then return end   -- foreign: a copied file (Data/OwnKey.lua)
	if state.node and state.guild == key and state.node.writer then return end
	local again = state.ready   -- the key came late: the modules learn the guild once more, and write what they could not
	stop()
	if again then ns.Role:Refresh(true) end
	local g = Eng.Vault.Guild(key, true)
	if not g then return end
	ns.GuildKey.Follow(state.session.name, key)
	local C, me = compat(), compat().Player.GUID()
	state.g, state.guild, state.here, state.spelled, state.got, state.said = g, key, {}, {}, {}, nil
	ns.Executor:Run("check", "engine file", function(yield)   -- the file first: what is damaged must not be read
		local own = state.keys:Get()
		local checked = Eng.Vault.Check(g, yield, own and own.writer or "")
		if state.g ~= g or state.node then return end
		own = state.keys:Get()
		local again = own and Eng.Vault.Rekey(g, own.writer) or {}
		local facade, node = Live.Build({ g = g, guildKey = key, key = own, roster = state.roster, yield = yield,
			gone = function() return state.g ~= g end, me = function() return me end, now = now, clock = clock, random = math.random, send = send,
			-- today's rules of silence (SPEC-02 §4.8): in a fight, the pause after it and a boss encounter everything waits; in an instance,
			-- on a flight and in a vehicle the raid's sets go on (Engine/Away.lua). Security (M39.2) waits only for the client itself
			blocked = function() return ns.Transport.Blocked() end, hold = function()
				return ns.Transport.Blocked() or ns.Transport.BossSilence() or C.InCombat() or (ns.Sync ~= nil and ns.Sync:Holding())
			end,
			away = function() return C.InInstance() == true or ns.Sync ~= nil and ns.Sync:Paused() end,
			may = function(what) return state.session:May(what) end,
			closed = function() return not ns.Officer.ChannelProven() end,   -- OFF-07
			guidOf = guidOf,
			online = function() return here(clock()) end,
			officersHere = Eng.Calls.Officers,
			intro = function(yield) return state.keys:Intro(Eng.Seal.Guild(key), me, yield) end,
			paged = function() return next(state.open) ~= nil end,
			wants = function(set, writer)
				local shelf, of = Eng.Sets.Get(set).shelf, state.open[set]
				if shelf == "officer" then return state.roster:Member(me) == "officer" end
				return shelf == "now" or of ~= nil and (of.at ~= nil or of[writer] == true)
			end,
			job = Live.Job,
			told = function(set, yield) if bus() then ns.Bus:EmitPaced(yield, "RECORD_STATE_CHANGED", set) end end,
			event = function(name, audience) if name == "beacon" and audience == "GUILD" then said() end end,
			short = heardShort, emit = function(set, id, origin, what, yield)
				if origin ~= "local" then
					state.received = C.ServerTime()
					state.got[set] = (state.got[set] or 0) + 1
				end
				if bus() then ns.Bus:EmitPaced(yield, "STORE_CHANGED", set, id, origin, what) end
			end })
		if state.g ~= g then return end
		state.facade, state.node, state.openAt = facade, node, clock()
		if not own and state.keys:Get() then return open() end   -- made while the file was read
		for shelf in pairs(node.writer and checked.hurt[own.writer] or {}) do node.writer:Forget(shelf) end
		for _, rev in ipairs(again) do node:Write(rev.s, rev.i, Eng.Revision.Body(rev), rev.k == 1, yield) end
		node:Start(yield)
		if bus() then ns.Bus:Emit("KEY_CHANGED") end   -- whose keys are whose can be read now (UI/KeyPage.lua)
	end, { instance = true, onDrop = function() if state.g == g and not state.node then state.g, state.guild = nil, nil end end })   -- tried again by the tick
end

-- Clear guild data (M30.5, Data/GuildKey.lua): what runs for the guild stops after what waits was written, `wipe()` empties its file, and it
-- begins again from nothing. The key stays (SPEC-29 §10.3).
function Live.Clear(key, wipe)
	local running = state.g ~= nil and state.guild == key
	if running then stop() end
	wipe()
	if running then open() end
end

-- The player opened a page that shows `sets`: until the logout this client asks for those of the shelf `page`, and for no other (M39, SPEC-29
-- §9.3.1). `lines`: only what these writers have of them (a member's card). Returns true when that is something new.
-- state.open: set -> { at = when all of it was asked for, [writer] = true }
function Live.Page(sets, lines)
	local new = false
	for _, set in ipairs(sets) do
		local def, of = Eng.Sets.Get(set), state.open[set] or {}
		if def and def.shelf == "page" and not of.at then
			state.open[set] = of
			if not lines then of.at, new = clock(), true end
			for writer in pairs(lines or {}) do if not of[writer] then of[writer], new = true, true end end
		end
	end
	if new and state.node then state.node:Want(2, lines) end
	return new
end

local function tick()
	if not state.session or demo() then return end
	local t = clock()
	if state.session:State() ~= "confirmed" and t >= (state.lookAt or 0) then
		state.lookAt = t + 1
		state.session:Look()
	end
	local making = not state.foreign and (state.fresh or not state.keys:Get() and state.keys)
	if making then
		making:Stir(("%.6f %s"):format(compat().Millis(), tostring(GetCursorPosition and GetCursorPosition() or "")))
		if making:Ready() and not state.making and (not Live.tag or Live.tag() ~= false) then   -- tag, taken: Data/OwnKey.lua
			state.making = true
			ns.Executor:Run("check", "engine key", function(yield)
				local made = making:Make(yield, Live.tag and Live.tag(), Live.taken)
				state.making = nil
				if made and making == state.fresh then Live.Part.swap(making) elseif made and making == state.keys then open() end
				if bus() then ns.Bus:Emit("KEY_CHANGED") end
			end, { onDrop = function() state.making = nil end })
		end
	end
	if not state.g and state.session:State() == "confirmed" and t >= (state.tryAt or 0) then   -- the executor was full
		state.tryAt = t + 5
		open()
	end
	ready()
	if state.late then buildRoster() end
	if state.node then
		local away = state.node:IsAway()
		if state.away and not away then state.facade:Soon() end   -- what was not looked at inside an instance
		state.away = away
		state.node:Tick()
		if t >= (state.rankAt or 0) then state.rankAt = t + 5 state.facade:Look() end
		if state.ready and not away then state.facade:Look4States() end
	end
	if state.got and next(state.got) and bus() and t >= (state.toldAt or 0) then   -- what came, for the window's state line: once a second
		local got = state.got
		state.got, state.toldAt = {}, t + 1
		for set, n in pairs(got) do ns.Bus:Emit("SYNC_RECEIVED", set, n) end
	end
end

function Live.Start()
	if not Live.Mode() or state.session then return false end
	Eng.Calls.Take(ns.Sync, Live)
	local db = Eng.Vault.DB(true)
	db.key = type(db.key) == "table" and db.key or {}
	local C = compat()
	state.here, state.spelled, state.keys, state.startedAt = {}, {}, Eng.Keys.New(db.key), clock()
	state.session = Eng.Guild.New({ read = read, clock = clock, told = function(event, key, old)
		if event == "changed" then
			stop()
			if old then ns.Role:Refresh(true) end   -- the modules have no guild until the other one's file is read
			state.roster:Reset()
			state.rosterAt = 0
		elseif event == "renamed" then   -- the same guild: only the modules' own tables follow its name
			ns.GuildKey.Follow(state.session.name, key)
			ns.Role:Refresh(true)
		end
		if key and state.session:State() == "confirmed" then open() buildRoster() end
	end })
	state.roster = Eng.Roster.New({ count = C.Guild.RosterCount, officer = officerRank, me = C.Player.GUID, clock = clock,
		row = function(i) local r = C.Guild.RosterRow(i) if r then return r.guid, r.name, r.rankIndex end end,
		may = function() return not demo() and state.session:May("take") end })
	for _, prefix in pairs(Eng.Wire.PREFIX) do C_ChatInfo.RegisterAddonMessagePrefix(prefix) end
	local frame = CreateFrame("Frame")
	for _, event in ipairs({ "CHAT_MSG_ADDON", "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }) do
		pcall(frame.RegisterEvent, frame, event)
	end
	frame:SetScript("OnEvent", function(_, event, prefix, text, dist, sender)
		if demo() and event ~= "PLAYER_LOGOUT" then return end
		if event == "CHAT_MSG_ADDON" then
			if C.IsSecret(prefix) or C.IsSecret(text) or C.IsSecret(dist) or C.IsSecret(sender) then return end   -- a hidden value is never compared
			if prefix ~= Eng.Wire.PREFIX.control and prefix ~= Eng.Wire.PREFIX.data then return end
			if dist == "OFFICER" and not ns.Officer.ChannelProven() then C:SetFeature("officerAddonChannel", "available", "an OFFICER message arrived") end   -- the own one too
			sender = Live.Plain(sender)
			local guid = guidOf(sender)
			if not state.node or guid == C.Player.GUID() then return end   -- one's own words come back on GUILD
			state.here[sender] = clock()
			ns.Transport.Heard(sender)
			if guid then state.spelled[guid] = sender end                   -- the name as a whisper to this player needs it
			state.node:Receive(prefix, text, dist, sender)
		elseif event == "PLAYER_LOGOUT" then close()
		else
			if event == "PLAYER_ENTERING_WORLD" then state.session:Loading() end
			state.session:Look()
			if state.session:State() == "confirmed" then buildRoster() end
		end
	end)
	if ns.Bus and not state.listens then   -- once in a session: the Bus has no way to take it back
		state.listens = true
		ns.Bus:On("STORE_CHANGED", sayShort)
		ns.Bus:On("DEMO_CHANGED", function(active)
			if not state.session then return end
			stop()
			state.roster:Reset()
			state.rosterAt, state.building = 0, nil
			if active then return end
			state.session:Look()
			if state.session:State() == "confirmed" then open() buildRoster() end
		end)
	end
	state.frame, state.ticker = frame, C.NewTicker(Live.TICK, tick)
	state.session:Look()
	return true
end

function Live.DebugLines()
	if not state.session then return { "new engine: off" } end
	local out = { state.session:DebugLine(), state.roster:DebugLine(), "key: " .. (state.keys:Get() and "here" or "not made yet") }
	if state.node then for _, line in ipairs(state.node.gate:DebugLines()) do out[#out + 1] = line end end
	return out
end
Live.state = state   -- for Data/OwnKey.lua and the tests
Live.Part = { open = open, stop = stop }

if ns.OnEnable then ns.OnEnable(function() Live.Start() end) end
