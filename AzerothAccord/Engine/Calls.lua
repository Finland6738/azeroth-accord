-- Engine/Calls: what the modules and the pages ask of today's sync (Net/Sync.lua), answered by the new engine (M30.1, SPEC-29 §6.1).
-- Lua 5.1. The engine is off.
--
-- Net/Store.lua asks Engine/Facade.lua for records; the rest is here: who else is in the guild with the addon, a page that opens,
-- the state line of the window, the refresh button. Calls.Take(sync, live) puts them in place of the functions of the same names,
-- once, when the engine starts: nothing of today's sync runs after that (`side`: side by side, it all goes on). What is not here is not asked by anybody outside Net/.
local ADDON_NAME, ns = ...
ns = ns or {}
ns.Engine = ns.Engine or {}
local Calls = {}
ns.Engine.Calls, ns.modules = Calls, ns.modules or {}
ns.modules.EngineCalls = Calls

local pairs, ipairs, next, type = pairs, ipairs, next, type
local Eng = ns.Engine

Calls.HERE = 1800        -- seconds: a client that was heard in this time is here
Calls.PEERS_KEEP = 5     -- seconds that an answer about who is here is good for
Calls.SETTLE = 60        -- seconds after a page opened: what the others have has arrived
Calls.LOADING = { 15, 60 } -- seconds: a page that just opened is loading, and the longest

local live, sync                -- Engine/Live.lua, Net/Sync.lua

local function node() return live.state.node end
local function clock() return ns.Compat.Now() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

-- The guildmates with the addon who are online: name -> { guid, officer, bulletin, ago }, `ago` the seconds since their last word. Whoever was heard lately, and whoever has a key
-- here: a client says nothing while there is nothing to say, so one that came in later would believe itself alone.
local made, madeAt, madeFor
function Calls:Peers()
	local n, t = node(), clock()
	if not n then return {} end
	if not made or madeFor ~= n or t - madeAt >= Calls.PEERS_KEEP then
		made, madeAt, madeFor = {}, t, n
		local S, seen, me = ns.Store, {}, n.host.me()
		local function add(name, guid, member, at)
			if guid == me or seen[guid] or (member and member.online == false) then return end
			seen[guid] = true
			name = live.state.spelled[guid] or live.Plain(name)
			made[name] = { guid = guid, officer = n.host.roster:Member(guid) == "officer", bulletin = true, at = at }
		end
		for name, at in pairs(live.state.here) do
			local member = t - at <= Calls.HERE and S:Member(name)
			if member and member.guid then add(name, member.guid, member, at) end
		end
		for writer, w in pairs(n.authority.writers) do
			if not n.authority:RevokedAt(writer) then
				for guid in pairs(w.chars) do
					local member = S:MemberByGUID(guid)
					if member and member.online and member.name then add(member.name, guid, member) end
				end
			end
		end
	end
	local out = {}
	for name, p in pairs(made) do out[name] = { guid = p.guid, officer = p.officer, bulletin = p.bulletin, ago = p.at and t - p.at or nil } end
	return out
end

function Calls.Officers()
	local out = {}
	for name, p in pairs(Calls:Peers()) do if p.officer then out[#out + 1] = name end end
	table.sort(out)
	return out
end

-- The top bar: how many guildmates are here, and when something of theirs arrived.
function Calls:Status()
	local n = 0
	for _ in pairs(Calls:Peers()) do n = n + 1 end
	return { peers = n, lastReceived = live.state.received, paused = sync:Paused() or nil }
end

-- A page that shows `sets` opened: from now on, for the rest of the session, this client syncs the shelf `page` (SPEC-29 §9.6), and what
-- this page shows comes first.
function Calls:Want(sets)
	if type(sets) ~= "table" then return false end
	if live.state.page then live.Page(live.state.page, sets) return false end
	for _, set in ipairs(sets) do
		local def = Eng.Sets.Get(set)
		if def and def.shelf == "page" then
			live.Page("open", sets)
			live.state.pageAt = clock()
			emit("SYNC_LOADING")
			for _, wait in ipairs(Calls.LOADING) do ns.Compat.After(wait + 1, function() emit("SYNC_LOADING") end) end
			return true
		end
	end
	return false
end

-- true while a page waits: shortly after it opened, then as long as lists or contents are asked for, a minute at most.
function Calls:Loading(sets)
	local n, at = node(), live.state.pageAt
	if type(sets) ~= "table" or not n or not at or sync:Paused() then return false end
	local paged = false
	for _, set in ipairs(sets) do local def = Eng.Sets.Get(set) if def and def.shelf == "page" then paged = true end end
	local age = clock() - at
	if not paged or age >= Calls.LOADING[2] then return false end
	if age < Calls.LOADING[1] then return next(Calls:Peers()) ~= nil end
	local e = n.exchanges.GUILD
	for _, q in pairs(e.need) do if q.shelf == 2 then return true end end
	for _, q in pairs(e.gaps) do if q.shelf == 2 then return true end end
	return false
end

-- A view needs one set, or one member's records of it. The engine brings everything of a shelf: this only opens it.
local function ask(set, author)
	if not node() then return "guild" end
	if not Eng.Sets.Get(set) then return "invalid" end
	local me = ns.Compat.Player.GUID()
	if author and (author == me or ns.Store:SameAccount(me, author)) then return "own" end
	local name = next(Calls:Peers())
	if not name then return "nobody" end
	local n = node()
	if n:IsAway() then   -- in an instance only this is asked for (Engine/Away.lua); for the guides, what the officers wrote
		local asked, key, t = live.state.asked or {}, set .. "|" .. (author or ""), clock()
		live.state.asked = asked
		if t - (asked[key] or -1e9) < sync.ASK_COOLDOWN then return "recent" end
		local S, roster = ns.Store, n.host.roster
		if not n:ByHand(set, function(guid)
			if author then return guid == author or S:SameAccount(guid, author) end
			return roster:Member(guid) == "officer"
		end) then return "nobody" end
		asked[key] = t
		return "sent", name
	end
	if not Calls:Want({ set }) then return "recent" end
	return "sent", name
end
function Calls:RequestSet(set, author)
	if type(author) ~= "string" or author == "" then return "invalid" end
	return ask(set, author)
end
function Calls:RequestGuides(cls)
	if not (ns.BuildKit and ns.Store.IsActive("buildkit")) then return "off" end
	if not (ns.Specs and ns.Specs.Known(cls)) then return "invalid" end
	return ask("buildkit")
end

-- A member's own records for the officers are on the officers' shelf already, and Engine/Services.lua hands them to one officer, until one
-- has taken them. Returns how many will get them: none means that it happens later.
function Calls:SendToOfficers(_, records)
	if not node() or #records == 0 then return 0 end
	node().services.handAt = 0
	return #Calls.Officers() > 0 and 1 or 0
end

-- true when a record that is not here is not in the guild either, as far as this client can tell.
function Calls:Settled()
	local at = live.state.pageAt
	return node() ~= nil and at ~= nil and clock() - at >= Calls.SETTLE
end

-- true while a page that shows the set has just opened, or a list of its shelf or a record of the set itself is still to come from the
-- others: what is not here may be theirs.
function Calls:Lacks(set)
	if live.state.pageAt and not Calls:Settled() then return true end
	local n, shelf = node(), Eng.Sets.SHELVES[Eng.Sets.Get(set).shelf]
	local e = n and n.exchanges[shelf == 3 and "OFFICER" or "GUILD"]
	for _, q in pairs(e and e.need or {}) do if q.shelf == shelf then return true end end
	for _, q in pairs(e and e.gaps or {}) do
		for _, entry in ipairs(q.shelf == shelf and n.ledger:Missing(q.writer, shelf) or {}) do if entry.s == set then return true end end
	end
	return false
end

-- The refresh button.
function Calls:SendHello()
	if node() then node():Want() end
	return node() ~= nil
end
function Calls:ForgetWaits() for _, e in pairs(node() and node().exchanges or {}) do for _, q in pairs(e.need) do q.at, q.wait = 0, Eng.Exchange.AGAIN[1] end end end

-- What this client may see or keep changed (a switch, a rank, a restored file).
function Calls:Invalidate() if live.state.facade then live.state.facade:All() end end

-- Today's protocol: nothing starts, nothing is answered, nothing is prepared.
function Calls:Start() return false end
function Calls:OnMessage() end
function Calls:OnStoreChanged() end
function Calls:OnGuildChanged() end

function Calls.Take(today, engine, side)
	sync, live, made = today, engine, nil
	if side then return end
	for name, fn in pairs(Calls) do if type(fn) == "function" and name ~= "Take" and name ~= "Officers" then today[name] = fn end end
	if ns.Manifest then ns.Manifest.AUTO = false end
	if ns.Upgrade then ns.Upgrade.AUTO = false end
end
