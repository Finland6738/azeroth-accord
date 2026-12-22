-- The modules' tests on the new sync engine (M30.1; the only one since M31.5): every single client of a test asks Engine/Facade.lua for its
-- records, and what a test gives to Store:Receive or Store:Accept as today's record of somebody else becomes a version written and
-- signed by a computer of that author. Loaded by the harness after the addon's files. The tests are the same; a test about a rule
-- of today's protocol (a number that has to grow by one, a relay) fails here and is in docs/specs/SPEC-29-tests-of-m25.md.
local Mock, E, ns = ...
local Eng, Store = ns.Engine, ns.Store
local Live, Revision, Sets = Eng.Live, Eng.Revision, Eng.Sets
Mock.FastCrypto()

local old = { Accept = Store.Accept }
local now = {}          -- the node of the present guild: { key, facade, node, people }
local building = false
local TODAY = { id = true, author = true, rev = true, time = true }

local function keyOf(name)
	local key = { seed = "seed " .. name, pk = ns.Ed25519.PublicKey("seed " .. name) }
	key.writer = Revision.Writer(key.pk)
	return key
end
local function member(guid) return Store:MemberByGUID(guid) end
local roster = {
	Member = function(_, guid)
		-- the player's own rank first: Data/Role says it at once, and in the client the next picture of the roster is made at a change of it
		if guid ~= nil and guid == ns.Compat.Player.GUID() and ns.Role:InGuild() then return ns.Role:IsOfficer() and "officer" or "member" end
		local m = guid and member(guid)
		if m then return m.officer and "officer" or "member" end
		return Store:RosterReady() and "gone" or "unknown"
	end,
	Rank = function(_, guid) local m = member(guid) return m and (m.rankIndex or m.rank) or 9 end,
}

local function build(key)
	building = true
	local g = { seals = {}, revs = {}, writer = {}, keep = {}, writers = {}, refused = {}, waiting = {} }
	E.AzerothAccordVaultDB = E.AzerothAccordVaultDB or { format = 1, guilds = {} }
	g = E.AzerothAccordVaultDB.guilds[key] or g
	E.AzerothAccordVaultDB.guilds[key] = g
	local facade, node = Live.Build({ g = g, guildKey = key, key = keyOf("me"), roster = roster, me = ns.Compat.Player.GUID,
		now = ns.Compat.ServerTime, clock = function() return ns.Compat.Now() end, random = math.random, send = function() return 0 end,
		hold = function() return false end, may = function() return true end, online = function() return 1 end,
		guidOf = function(name) local m = Store:Member(name) return m and m.guid end, officersHere = function() return {} end,
		paged = function() return true end, wants = function() return true end, job = function(_, fn) fn(function() end) end,
		emit = function(set, id, origin) ns.Bus:Emit("STORE_CHANGED", set, id, origin) end })
	now = { key = key, facade = facade, node = node, people = {}, given = {} }
	building = false
end

Live.Facade = function()
	if building then return nil end
	local key = ns.GuildKey and ns.GuildKey:Current()
	if not key then return nil end
	if now.key ~= key then build(key) end
	if not now.ready and Store:RosterReady() then   -- the first roster of this login: what depends on a rank is looked at again
		now.ready = true
		now.node:RightsChanged()
		now.facade:All()
	end
	return now.facade
end

-- The computer of another player: a key, lists of its own, and what this client holds, as if they had just met.
-- `other`: a second computer of the same player, which saw nothing of what the first one wrote.
local function person(guid, other)
	local name = guid .. (other and " " .. other or "")
	local p = now.people[name]
	if not p then
		p = { key = keyOf(name), guid = guid }
		local host = { now = function() return p.now end, guild = now.node.guild, random = function(n) return math.random(0, n - 1) end,
			author = function() return p.as or guid end, officer = function(w, g) return now.node.authority:Officer(w, g) end, rights = function(rev) return now.node.authority:Rights(rev) end,
			officersOnly = function(set, id) return Sets.Standing(set, id) end, standing = function() return false end,
			ends = function(...) return now.node.host.ends(...) end }
		p.ledger = Eng.Ledger.New(host, {})
		p.writer = Eng.Writer.New(p.ledger, p.key, {}, host)
		now.people[name] = p
		now.node.authority:Heard(p.key.writer, p.key.pk, guid)
	end
	return p
end


function Store:Accept(set, rec, ctx)
	-- counted as today's Accept counts a refusal (stats.reasons, stats.bySet). What the engine's gate refuses is counted by the gate (M30.5)
	local function refuse(why)
		if why ~= "same" and why ~= "older" then Store:CountRefused(why, set) end
		return false, why
	end
	local function gated(word, why) if word == "refused" then return false, why end return refuse(why) end
	if not Live.Facade() or (Store.SETS[set] and Store.SETS[set].volatile) then return old.Accept(self, set, rec, ctx) end
	local def = Store.SETS[set]
	if not def or not Store.IsActive(set) then return refuse("set") end
	-- the game carries on GUILD only what a member says, and a whisper of somebody else is dropped (Node:Got)
	if ctx.sender and not Store:Member(ctx.sender) then return refuse(Store:RosterReady() and "sender" or "roster") end
	-- nothing of the officers' shelf is taken from GUILD (Engine/Incoming.lua; Tests/test_engine_officers.lua)
	if ctx.dist == "GUILD" and Sets.Get(set) and Sets.Get(set).shelf == "officer" and not (def.restricted and not ns.Role:IsOfficer()) then return refuse("authority") end
	local shape = Store.ValidShape(set, rec)
	if shape then return refuse(shape) end
	if self:IsDropped(set, rec) then return refuse("expired") end
	if def.restricted and def.restricted(rec) and not ns.Role:IsOfficer() then return refuse("restricted") end
	local key = set .. "|" .. rec.id
	local held, was = now.facade:Get(set, rec.id), now.given[key]
	if held then
		local cmp = def.compare and def.compare(rec, held) or Store.Compare(rec, was or held)
		if cmp == 0 then return refuse("same")
		elseif cmp < 0 and (was or rec.time < held.time) then
			if not Mock.unseen then return refuse("older") end
		end
		if def.immutable then return refuse("immutable") end
	end
	if def.observation and (rec.observer ~= rec.author or not (function() for pair in pairs(rec.pairs or {}) do if tostring(pair):find(rec.author, 1, true) then return true end end end)()) then
		return refuse("observer")
	end
	if def.owner then
		local ok, why = def.owner(rec, self)
		if not ok then
			local by, of = ctx.sender and Store:Member(ctx.sender), member(rec.author)
			-- asked first today: may the sender bring it at all, and is the author one of the set's writers
			if why == "wait" and by and not by.officer and not Store:SameAccount(by.guid, rec.author) then return refuse("relay") end
			if why ~= "wait" and def.writer and by and of and Store:SameAccount(by.guid, rec.author) and not def.writer(rec, of) then return refuse("authority") end
			if why == "wait" and def.wait then def.wait(rec, ctx) end
			local author = member(rec.author)
			local by = ctx.sender and Store:Member(ctx.sender)
			if why ~= "wait" and def.authority and def.authority(rec) and (by and not by.officer or not def.authorAny and author and not author.officer) then why = "authority" end   -- asked first today
			return refuse(why or "owner")
		end
	end
	if held and def.transition then
		local as = Store.Copy(rec)                       -- today's numbers mean nothing to the engine: the later one is the higher
		as.rev = was and rec.rev <= was.rev and held.rev or (held.rev or 0) + 1
		local ok, why = def.transition(held, as)
		if not ok then return refuse(why or "transition") end
	end
	if def.expires and def.expires(rec, ns.Compat.ServerTime()) then return refuse("expired") end
	if rec.del and not held then return true end            -- a deletion of nothing: the engine has nothing to say
	now.node:SignNow()                                       -- who writes next has met this client: its lists too
	local into = set
	local body = {}
	for k, v in pairs(rec) do if not TODAY[k] then body[k] = Store.Copy(v) end end
	if set == "bank" and rec.restricted then into, body.restricted = "bank!", nil end
	-- the same number as the record held: two computers wrote without knowing of each other
	if not Mock.unseen then now.apart = (now.apart or 0) + 1 end   -- Mock.unseen: a test says that this computer goes on without having seen ours
	local number = was and was.rev or held and not held.del and (Mock.world.versions[key] or 1) or nil   -- also of one that this client wrote
	local apart = Mock.unseen or number ~= nil and rec.rev <= number and not rec.del
	-- a record in somebody else's name, from one who is not an officer: today a relay that is refused. Here it can only be a forgery,
	-- signed with the sender's own key: the engine must not show it
	local from = ctx.sender and Store:Member(ctx.sender)
	local forged = from and from.guid and not from.officer and not Store:SameAccount(from.guid, rec.author)
	local p = person(forged and from.guid or rec.author, apart and now.apart or nil)
	p.as = forged and rec.author or nil
	-- the tests give records of one author in any order of time: this computer writes each at its own, also an earlier one
	local clock, last = p.now or 0, p.writer.saved.last
	p.now = rec.time
	if rec.time < clock then p.writer.saved.last = Revision.Stamp(rec.time) - 1 end
	if not apart then for _, shelves in pairs(now.node.ledger.seals) do for _, open in pairs(shelves) do for _, seal in ipairs(open) do p.ledger:AddSeal(seal) end end end end
	for leaf, r in pairs(apart and {} or now.node.ledger.revs) do p.ledger:AddRevision(r, leaf) end
	local leaf, rev = p.writer:Write(into, rec.id, rec.del ~= true and body or nil, rec.del == true)
	p.now, p.writer.saved.last = math.max(rec.time, clock), math.max(last, p.writer.saved.last)
	if not leaf then return refuse(rev) end
	local seal = p.writer:Seal(Sets.SHELVES[Sets.Get(into).shelf], true)
	if not seal then return refuse("seal") end
	now.node.gate:List(seal, p.key.pk, ctx.sender or "?")
	local word, why = now.node.gate:Revision(rev, ctx.sender or "?")
	if forged then
		local shown = Eng.Policy.View(now.node.ledger, into, rec.id).leaf
		if word == "taken" and shown == leaf then error("the engine shows a forged record") end
		return refuse(def.authority and def.authority(rec) and "authority" or "relay")
	end
	local decides = def.authority and def.authority(rec)
	if word ~= "taken" then return gated(word, why == "right" and "authority" or why == "rule" and (decides and "authority" or "owner") or why) end
	-- an officer's client keeps what has no right now, for the officers to look at, and shows it to nobody
	if now.node.ledger:Authorised(leaf, rev) == false then return false, "authority" end   -- taken, and shown to nobody: not a refusal of the gate
	if def.compare and Eng.Policy.View(now.node.ledger, into, rec.id, function(a, b)
		return def.compare(Eng.Facade.Record(a, Revision.Body(a)), Eng.Facade.Record(b, Revision.Body(b))) > 0 end).leaf ~= leaf then return refuse("older") end
	if Mock.unseen and Eng.Policy.View(now.node.ledger, into, rec.id).leaf ~= leaf then return refuse("older") end
	now.given[key] = { rev = rec.rev, time = rec.time, author = rec.author }
	Mock.Version(key, now.facade:Get(set, rec.id), rec.rev)
	Store.stats.accepted = Store.stats.accepted + 1
	if def.arrived then def.arrived(now.facade:Get(set, rec.id), ctx, held) end
	return true
end

-- Clear guild data (M30.5): Engine/Live.lua empties the guild's file; the node of this client is made again from it at the next call
local clear = Live.Clear
function Live.Clear(key, wipe)
	clear(key, wipe)
	if now.key == key then now.key, now.ready = nil, nil end
end
