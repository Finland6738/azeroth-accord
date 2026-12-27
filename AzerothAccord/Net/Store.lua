-- Store: the records of each data set, per guild, as the modules read and write them, and the table of their rules (SPEC-02 §3,
-- SPEC-03; ADR 0005, 0006). Lua 5.1.
--
-- Since M31.5 the guild's records are the new engine's (SPEC-29): Records, Get and Put ask Engine/Facade.lua, the door of the
-- facade, and Store.SETS gives the engine each set's rules (who may write a record, its size, when it expires, the steps it may
-- take), which the module that owns the set wrote with Store.Define. Engine/Sets.lua has the rest of each set: its shelf, its
-- policy, its number on the wire.
-- What stays in the tables here, in GuildKey:Data().store.sets[<set>][<id>]:
--   * the short-lived sets (`volatile`: the group finder's listings, the gatherings), which nobody signs: the engine only carries
--     them (Engine/Services.lua) and Store:Accept checks them with the rules below;
--   * the invented guild of the demo mode.
-- A record is a plain table { id, author, rev, time, ...fields }: `author` is the GUID of the character that wrote it. Here `rev`
-- grows by one at every write of that id and the higher `rev` wins; on equal `rev` the later `time`, then the greater author GUID.
-- In the engine `rev` is a stamp.
--
-- The rules of a received record (Store:Check; the sender name is set by the server and cannot be faked):
--   NET-10 first hand  the sender is the author, or a character of the author's account. "Same account" needs MUTUAL listing:
--                      each character has its own record in the set `accounts`, and two characters are of one account only
--                      when each one's record lists the other. The account token is public and proves nothing by itself.
--   NET-11 relay       a record of another author is accepted only when the sender is an officer in this client's roster;
--                      never for a set that travels first hand only (`firstHandOnly`, the group finder).
--   NET-12 authority   records that need an authority are accepted only when the sender and the author are officers
--                      (`authorAny`: only the sender).
--   NET-13 observation co-play is accepted only from its observer, who is in at least one of the observed pairs.
-- Plus the shape (id, author GUID, rev, time not in the future, size per set) and the owner rule of each set.
-- Officers' sets (`officerTool`, SPEC-12 §1.2, ADR 0023) are restricted: a member's client refuses them.
--
-- Members who left (#473): the `accounts`, `contacts` and `recipes` records of a character go LEFT_DAYS after a complete
-- roster read listed neither it nor any character linked to it (Store:SweepLeft). This client's own account stays.
-- Their reputation data (likes received, co-play, mentor offer) goes at once, in the same reading (#886, Data/Departed.lua).
--
-- Bus: STORE_CHANGED(set, id, origin) with origin "local" (a write of this client) or "remote" (an accepted record).
local ADDON_NAME, ns = ...
ns = ns or {}
local Store = {}
ns.Store, ns.modules = Store, ns.modules or {}
ns.modules.Store = Store

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor = math.floor

local DAY = 86400
Store.MAX_REV = 2147483647
-- NET-07 (review 2026-12-02): a rev may not be larger than the seconds from REV_EPOCH to its record's time (at least
-- REV_FLOOR). An honest client adds one per write, far fewer than one a second; a record a broken or modified client
-- sent with rev MAX_REV would otherwise be frozen for ever, since every correction (rev + 1) is out of range. With the
-- cap a correction is valid again one second later.
Store.REV_EPOCH = 1735689600       -- 2025-01-01 00:00:00 UTC, before the first release
Store.REV_FLOOR = 1000000
Store.MAX_FUTURE = 3600            -- a record time more than an hour ahead of this client's clock is refused
Store.GUID_PATTERN = "^Player%-%d+%-%x+$"

local function now() return ns.Compat and ns.Compat.ServerTime() or time() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

-- The largest rev a record written at `t` may carry (NET-07).
function Store.RevCap(t)
	local cap = (type(t) == "number" and floor(t) or 0) - Store.REV_EPOCH
	if cap < Store.REV_FLOOR then cap = Store.REV_FLOOR end
	if cap > Store.MAX_REV then cap = Store.MAX_REV end
	return cap
end
local function str(v, max) return type(v) == "string" and v ~= "" and #v <= (max or 64) end

---------------------------------------------------------------------------------------------------------------------
-- Identity: who is who in this client's roster, and which characters share an account
---------------------------------------------------------------------------------------------------------------------
local roster = { dirty = true, ready = false, byName = {}, byShort = {}, byGUID = {}, byFirst = {} }

local function lower(s) return s and s:lower() or nil end
local function split(name)
	if ns.Compat and ns.Compat.SplitName then return ns.Compat.SplitName(name) end
	return name, nil
end
local function short(name) return name and (split(name)) or nil end

-- Rebuilds the name / GUID index of the guild roster (on demand after GUILD_ROSTER_UPDATE and GUILD_RANKS_UPDATE).
-- NET-06 (review 2026-12-02): a roster the client has not loaded yet (no row) is not kept: the index stays dirty and
-- `ready` false, so a record that arrives meanwhile is refused as "roster" (not counted against its sender) instead of
-- "sender"; and a rank whose permissions the client does not tell yet is asked again for each of its rows, never kept.
-- While the client gives no guild for a moment (#683) the index held stays, and is read again later.
function Store:IndexRoster()
	if roster.ready and ns.Role and ns.Role:Unsure() then return end
	local C = ns.Compat
	roster.byName, roster.byShort, roster.byGUID, roster.byFirst = {}, {}, {}, {}
	local officerRank, rows = {}, 0
	for _, row in ipairs(C and C.Guild.Roster() or {}) do
		if type(row.name) == "string" then
			rows = rows + 1
			local rank = row.rankIndex
			local officer = false
			if rank ~= nil then
				officer = officerRank[rank]
				if officer == nil then
					officer = C.Guild.RankIsOfficer(rank)
					if officer ~= nil then officerRank[rank] = officer == true end
				end
				officer = officer == true
			end
			local entry = { name = row.name, guid = row.guid, rankIndex = rank, officer = officer,
				online = row.online ~= false }
			roster.byName[lower(row.name)] = entry
			local s = lower(short(row.name))
			if roster.byShort[s] == nil then roster.byShort[s] = entry else roster.byShort[s] = false end   -- ambiguous
			local f = s:match("^[^%s%-]+")
			if f then if roster.byFirst[f] == nil then roster.byFirst[f] = entry else roster.byFirst[f] = false end end
			if type(row.guid) == "string" then roster.byGUID[row.guid] = entry end
		end
	end
	roster.ready = rows > 0
	roster.dirty = not roster.ready
end

-- true once the index holds a loaded roster (NET-06).
function Store:RosterReady()
	if roster.dirty then self:IndexRoster() end
	return roster.ready
end

function Store:RosterChanged() roster.dirty = true end

-- The roster entry of a sender name ("Name" or "Name-Realm"), or nil (not a member, ambiguous, roster not loaded).
function Store:Member(name)
	if type(name) ~= "string" or name == "" then return nil end
	if roster.dirty then self:IndexRoster() end
	local entry = roster.byName[lower(name)]
	if entry then return entry end
	-- WoW Forever: a sender "Name-Surname" is the roster's "Name Surname" (no realm on that client)
	if ns.Compat and not ns.Compat.Player.Realm() and name:find("-", 1, true) then
		entry = roster.byName[lower((name:gsub("%-", " ")))]
		if entry then return entry end
	end
	-- "Name" means the player's realm; a roster name without a realm also means the player's realm
	local player = ns.Compat and ns.Compat.Player.Realm()
	local _, senderRealm = split(name)
	if not senderRealm then
		entry = player and roster.byName[lower(name .. "-" .. player)]
		if entry then return entry end
	end
	entry = roster.byShort[lower(short(name))]
	if not entry then return nil end
	local _, entryRealm = split(entry.name)
	if senderRealm == nil and (entryRealm == nil or entryRealm == player) then return entry end
	if senderRealm ~= nil and entryRealm == nil and senderRealm == player then return entry end
	return nil
end

-- The roster entry whose first name (the word before the surname or the realm) is `first`, when exactly one member has
-- it; nil otherwise. Only to tell which roster member a sender string names (Net/Transport.lua, the whisper forms): a
-- first name alone is never a whisper target, other players of the realm may have it.
function Store:MemberByFirstName(first)
	if type(first) ~= "string" or first == "" then return nil end
	if roster.dirty then self:IndexRoster() end
	return roster.byFirst[lower(first)] or nil
end

function Store:MemberByGUID(guid)
	if roster.dirty then self:IndexRoster() end
	return roster.byGUID[guid]
end

-- The roster by GUID (guid -> entry), to read only (Data/GuildBlacklist.lua).
function Store:RosterGUIDs()
	if roster.dirty then self:IndexRoster() end
	return roster.byGUID
end

-- The account token a character published about itself (its own `accounts` record), or nil. For grouping and display
-- only: the token is public, so it proves nothing (see SameAccount).
function Store:TokenOf(guid)
	local rec = self:Get("accounts", guid)
	return rec and type(rec.token) == "string" and rec.token or nil
end

-- true when the `chars` list of an accounts record names `guid` (entries are { guid = ... } or plain GUID strings).
function Store.Lists(rec, guid)
	if type(rec) ~= "table" or type(rec.chars) ~= "table" then return false end
	for _, c in ipairs(rec.chars) do
		if c == guid or (type(c) == "table" and c.guid == guid) then return true end
	end
	return false
end

-- true when two characters are the same one, or each one's own account record lists the other (NET-10).
function Store:SameAccount(a, b)
	if type(a) ~= "string" or type(b) ~= "string" then return false end
	if a == b then return true end
	return Store.Lists(self:Get("accounts", a), b) and Store.Lists(self:Get("accounts", b), a)
end

local function ownGUID() return ns.Compat and ns.Compat.Player.GUID() or nil end

---------------------------------------------------------------------------------------------------------------------
-- Data sets (SPEC-02 §3, SPEC-03)
---------------------------------------------------------------------------------------------------------------------
-- The module that owns a set gives its rules with Store.Define, once, while its file is loaded (ADR 0058; which module: annex A of
-- SPEC-29). The rules may name anything of a file loaded later: they are asked only when the addon runs. Nothing may read Store.SETS
-- while files are loading: it is not complete yet. A new set has its name in Store.SET_ORDER and its line in Engine/Sets.lua too.
-- Each set: restricted(rec) -> true for a record that only officers may hold and that travels on OFFICER only (the bank
-- tabs that an officer read), maxBytes (estimated size of one record), owner(rec, store) -> true when the author may write this record
-- first hand (nil = any author), authority(rec) -> true when the record needs officers (NET-12), authorAny = true when
-- the author of an authority record need not be an officer any more, immutable = true for append-only sets, observation =
-- true for NET-13, expires(rec, now) -> true when retention removes it. The owner rule is checked for authority records too.
-- true when `rec` of `set` is for officers only: it travels on OFFICER and a member's client refuses it.
function Store.IsRestricted(set, rec)
	local def = Store.SETS[set]
	return def ~= nil and def.restricted ~= nil and type(rec) == "table" and def.restricted(rec) == true
end

-- true when `set` is short-lived (SPEC-13 GRP-03): nobody signs its records, and they are never backed up or exported.
function Store.IsVolatile(set)
	local def = Store.SETS[set]
	return def ~= nil and def.volatile == true
end

-- true when `set` is one of the officers' sets (SPEC-12 §1.2).
function Store.IsOfficerTool(set)
	local def = Store.SETS[set]
	return def ~= nil and def.officerTool == true
end

-- false for an unknown set, for the set of a feature whose switch is off (Core/Features.lua) and for one whose `active`
-- says no: such a set takes no record, local or received, and is not sent.
function Store.IsActive(set)
	local def = Store.SETS[set]
	if def == nil then return false end
	if def.feature ~= nil and not (ns.Features ~= nil and ns.Features.On(def.feature)) then return false end
	-- a set of one community feature leaves the sync while it is off: the guild switched it off, or, for the rare
	-- sightings, the player did not choose it (SPEC-19 §2.2)
	return def.active == nil or def.active() == true
end

Store.SETS = {}   -- set -> its rules: what everybody reads, complete once the addon's files are loaded
function Store.Define(set, rules) Store.SETS[set] = rules end
Store.SET_ORDER = { "accounts", "contacts", "recipes", "recipecat", "coplay", "likes", "bank", "bankreq", "guildcfg", "timeline", "absence", "onotes", "ocfg", "groups", "addons", "addonpins", "season", "avail", "rally", "handbook", "trials", "mentor", "orders", "wish", "board", "auction", "goals", "news", "motd", "polls", "ballots", "community", "legacy", "bingo", "quiz", "santa", "builds", "quests", "buildkit", "gprofile", "glogo", "gcat", "gstats", "cdown", "events", "eventlog", "bnotes", "ahscan", "secwatch", "seclabel", "gapp", "gblock" }

---------------------------------------------------------------------------------------------------------------------
-- Storage: the door of the facade (SPEC-29 §7.2 counts it), and the tables of the short-lived sets and the demo
---------------------------------------------------------------------------------------------------------------------
local stats = { accepted = 0, unchanged = 0, rejected = 0, reasons = {}, bySet = {}, written = 0, pruned = 0 }
Store.stats = stats

-- The store table of the current guild ({ sets = { [set] = { [id] = record } } }), or nil without a guild.
local function root(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.store) ~= "table" then
		if not create then return nil end
		data.store = { sets = {} }
	end
	if type(data.store.sets) ~= "table" then data.store.sets = {} end
	return data.store
end

-- The new sync engine, when it answers for the modules; never for the short-lived sets (Engine/Services.lua only carries them).
local function engineFacade(set)
	local live = ns.Engine and ns.Engine.Live
	local facade = live and live.Facade()
	if not facade or (Store.SETS[set] and Store.SETS[set].volatile) then return nil end
	if ns.Demo and ns.Demo:IsActive() then return nil end   -- the invented guild is in the tables here
	return facade
end

-- The records of `set` in the current guild: { [id] = record } (an empty table without a guild).
function Store:Records(set)
	local engine = engineFacade(set)
	if engine then return engine:Records(set) end
	local r = root(true)
	if not r then return {} end
	local t = r.sets[set]
	if type(t) ~= "table" then
		t = {}
		r.sets[set] = t
	end
	return t
end

function Store:Get(set, id)
	if not Store.SETS[set] or id == nil then return nil end
	local engine = engineFacade(set)
	if engine then return engine:Get(set, id) end
	local r = root(false)
	local t = r and r.sets[set]
	return t and t[id] or nil
end

-- true while the new engine answers for the modules.
function Store:OnEngine() return engineFacade() ~= nil end

-- true for a record of this client that the new engine has not written yet (Engine/Facade.lua, `later`): the guild does not know it.
function Store:IsWaiting(set, id)
	local engine = engineFacade(set)
	return engine ~= nil and engine:Later(set, id)
end

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end
Store.Copy = copy

-- 1 when `a` should replace `b`, -1 when `b` wins, 0 when they are the same version.
function Store.Compare(a, b)
	if b == nil then return 1 end
	if a.rev ~= b.rev then return a.rev > b.rev and 1 or -1 end
	local ta, tb = a.time or 0, b.time or 0
	if ta ~= tb then return ta > tb and 1 or -1 end
	if a.author ~= b.author then return tostring(a.author) > tostring(b.author) and 1 or -1 end
	return 0
end

-- A write of this client: author, rev and time are set here. Returns the record, or nil plus a reason ("set", "guild", "size"...).
function Store:Put(set, id, fields)
	local engine = engineFacade(set)
	if engine then return engine:Put(set, id, fields) end
	local def = Store.SETS[set]
	if not def or not Store.IsActive(set) then return nil, "set" end
	if not str(id) then return nil, "id" end
	local author = ownGUID()
	if not author then return nil, "player" end
	local records = root(true) and self:Records(set)
	if not records then return nil, "guild" end
	local old = records[id]
	if old and def.immutable then return nil, "immutable" end
	local rec = copy(fields or {})
	rec.id, rec.author, rec.time = id, author, now()
	rec.rev = (old and old.rev or 0) + 1
	-- `revision`, `stamp`: a rev or a time that says something else (SEC-20, SPEC-18 §5.3); past the cap of NET-07 the write waits
	if def.revision then
		local r = def.revision(rec, old)
		if type(r) == "number" and r >= 1 and r <= Store.MAX_REV and r == floor(r) then rec.rev = r end
	end
	if def.stamp then rec.time = def.stamp(rec, self) or rec.time end
	if rec.rev > Store.MAX_REV or rec.rev > Store.RevCap(rec.time) then return nil, "rev" end
	if ns.Config and ns.Config.EstimateSize(rec) > def.maxBytes then return nil, "size" end
	if def.owner and not def.owner(rec, self) then return nil, "owner" end
	if def.replaced and old then def.replaced(old, rec, "local") end
	records[id] = rec
	stats.written = stats.written + 1
	emit("STORE_CHANGED", set, id, "local")
	return rec
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving and the trust rules
---------------------------------------------------------------------------------------------------------------------
local function reject(reason, set)
	stats.rejected = stats.rejected + 1
	stats.reasons[reason] = (stats.reasons[reason] or 0) + 1
	if Store.SETS[set] then
		local by = stats.bySet[set]
		if not by then by = {} stats.bySet[set] = by end
		by[reason] = (by[reason] or 0) + 1
	end
	return false, reason
end

local function validShape(rec, def)
	if type(rec) ~= "table" then return "shape" end
	if not str(rec.id) then return "id" end
	if not (str(rec.author, 40) and rec.author:find(Store.GUID_PATTERN)) then return "author" end
	local rev = rec.rev
	if type(rev) ~= "number" or rev ~= floor(rev) or rev < 1 or rev > Store.MAX_REV then return "rev" end
	if type(rec.time) ~= "number" or rec.time ~= rec.time or rec.time < 0 then return "time" end
	if rec.time > now() + Store.MAX_FUTURE then return "future" end
	if rev > Store.RevCap(rec.time) then return "rev" end   -- NET-07
	if ns.Config and ns.Config.EstimateSize(rec) > def.maxBytes then return "size" end
	return nil
end

-- The shape reason of a record of `set` (nil when the shape is right): the checks every received record passes first.
-- Data/Backup.lua checks the records of a backup with it.
function Store.ValidShape(set, rec)
	local def = Store.SETS[set]
	if not def then return "set" end
	return validShape(rec, def)
end

-- The trust decision for one record of `set` that came from `sender` (ctx caches the sender's roster entry).
-- Returns true, or false plus a reason ("set", shape reasons, "sender" (not in the roster), "relay" (not first hand
-- and the sender is no officer), "authority", "observer", "owner").
function Store:Check(set, rec, ctx)
	local def = Store.SETS[set]
	if not def or not Store.IsActive(set) then return false, "set" end
	local bad = validShape(rec, def)
	if bad then return false, bad end
	if self:IsDropped(set, rec) then return false, "expired" end   -- a member who left long ago (#473)
	if def.restricted and def.restricted(rec) and not (ns.Role and ns.Role:IsOfficer()) then return false, "restricted" end
	local member = ctx.member
	if member == nil then
		member = self:Member(ctx.sender) or false
		ctx.member = member
	end
	if not member or type(member.guid) ~= "string" then
		-- NET-06: before the client loaded the roster nobody can be checked; that is not the sender's fault
		return false, roster.ready and "sender" or "roster"
	end
	local senderGUID, senderOfficer = member.guid, member.officer == true

	if def.authority and def.authority(rec) then
		if not senderOfficer then
			local char = ctx.dist == "WHISPER" and def.firstHand and def.firstHand(rec)
			if not (char and self:SameAccount(senderGUID, char)) then return false, "authority" end
		elseif not def.authorAny then
			local author = self:MemberByGUID(rec.author)
			if not (author and author.officer) then return false, "authority" end
		end
		if def.owner then
			local ok, why = def.owner(rec, self)
			if not ok then return false, why or "owner" end
		end
		return true
	end

	-- the alts of an account may pass on each other's records; "same account" is read from the records already held,
	-- never from the record being checked
	local firstHand = self:SameAccount(senderGUID, rec.author)
	if not firstHand and (not senderOfficer or def.firstHandOnly) then
		-- somebody else's record from a member who is not an officer: a relay (NET-11) or a forged author (NET-10); a set
		-- that only travels first hand (the group finder, GRP-02) takes no relay, not even from an officer
		return false, "relay"
	end
	-- a set with writers (the handbook, HBK-01): first hand, the author must be a writer in this client's roster now; an
	-- officer's relay of somebody else's record stays valid after its author lost the rank (authorAny)
	if def.writer and firstHand then
		local author = self:MemberByGUID(rec.author)
		if not (author and def.writer(rec, author)) then return false, "authority" end
	end

	if def.observation then
		if rec.observer ~= rec.author or type(rec.pairs) ~= "table" then return false, "observer" end
		local present = false
		for pair in pairs(rec.pairs) do
			if type(pair) == "string" and pair:find(rec.author, 1, true) then present = true break end
		end
		if not present then return false, "observer" end
	end
	if def.owner then
		local ok, why = def.owner(rec, self)
		if not ok then return false, why or "owner" end
	end
	return true
end

-- Counts `n` records of `set` refused for `reason` outside Store:Accept: what the new engine refused (Engine/Live.lua).
function Store:CountRefused(reason, set, n)
	for _ = 1, n or 1 do reject(reason, set) end
end

-- Stores one received record when the trust rules allow it and it is newer than the one held. Returns true when it
-- changed the store, or false plus a reason ("older" and "same" are not errors: nothing to do).
function Store:Accept(set, rec, ctx)
	if engineFacade(set) then return false, "engine" end   -- a record of today's protocol never enters the new engine's. Not counted: the
	                                                      -- receipt of a like brings its entry along (Data/Likes.lua)
	local ok, why = self:Check(set, rec, ctx)
	if not ok then
		-- a record that waits for another one (a season entry before its season, SPEC-14 SEA-03) is kept aside by its module
		local def = Store.SETS[set]
		if why == "wait" and def and def.wait then def.wait(rec, ctx) end
		return reject(why, set)
	end
	local records = root(true) and self:Records(set)
	if not records then return reject("guild", set) end
	local held = records[rec.id]
	if held and Store.SETS[set].immutable then
		-- append-only: the entry held stays; the same entry again is nothing to do, a different one is refused
		if Store.Compare(rec, held) == 0 then
			stats.unchanged = stats.unchanged + 1
			return false, "same"
		end
		return reject("immutable", set)
	end
	local def = Store.SETS[set]
	if held and def.transition then
		local okT, whyT = def.transition(held, rec)
		if not okT then return reject(whyT or "transition", set) end
	end
	local cmp = def.compare and held and def.compare(rec, held) or Store.Compare(rec, held)
	if cmp <= 0 then
		stats.unchanged = stats.unchanged + 1
		return false, cmp == 0 and "same" or "older"
	end
	if def.expires and def.expires(rec, now()) then return reject("expired", set) end
	if def.rate and not def.rate(rec) then return reject("rate", set) end
	-- a set that keeps only some copies (the weeks of M21: the 3 observers with the most coverage, SEC-24): a copy that
	-- does not make it is not newer for this client, never an error of its sender
	if def.admit and not def.admit(rec, records) then
		stats.unchanged = stats.unchanged + 1
		return false, "older"
	end
	if def.replaced and held then def.replaced(held, rec, "remote") end
	records[rec.id] = copy(rec)
	stats.accepted = stats.accepted + 1
	-- a set that keeps how a record came (the auctions' skew rule, SPEC-17 §9.3: a bid heard first hand on GUILD)
	if def.arrived then def.arrived(records[rec.id], ctx, held) end
	if ctx.pace and ns.Bus then ns.Bus:EmitPaced(ctx.pace, "STORE_CHANGED", set, rec.id, "remote")   -- SYN-52: in groups
	else emit("STORE_CHANGED", set, rec.id, "remote") end
	return true
end

-- The reasons of a refused record that are never counted against its sender: nothing to do ("same", "older"), a record
-- retention drops ("expired": the sender has not pruned yet, NET-02), a roster not loaded yet ("roster", NET-06).
local QUIET = { same = true, older = true, expired = true, roster = true }

-- A batch of records of one set from `sender` over `dist`. Returns accepted and rejected (records that were simply not newer
-- count as neither, nor does one that waits for another in a set with `quietWait`, nor the QUIET reasons).
-- `pace` (a job of the executor, Core/Executor.lua): called between two records and between two listeners of a record's
-- STORE_CHANGED, it may put the rest off to the next frame; when it returns false the records left are not written.
function Store:Receive(set, records, sender, dist, pace)
	if type(records) ~= "table" then return 0, 1 end
	local ctx = { sender = sender, dist = dist, pace = pace }
	local accepted, rejected = 0, 0
	for i, rec in ipairs(records) do
		if pace and i > 1 and pace() == false then break end
		local ok, why = self:Accept(set, rec, ctx)
		if ok then accepted = accepted + 1
		elseif not QUIET[why] and not (why == "wait" and Store.SETS[set] and Store.SETS[set].quietWait) then
			rejected = rejected + 1
		end
	end
	return accepted, rejected
end

---------------------------------------------------------------------------------------------------------------------
-- Derived helpers and retention
---------------------------------------------------------------------------------------------------------------------
-- NET-13: the co-play minutes per pair over every observer of `day`, taking the maximum, never the sum.
function Store:MergeMax(day)
	local out = {}
	for _, rec in pairs(self:Records("coplay")) do
		if rec.day == day and type(rec.pairs) == "table" then
			for pair, minutes in pairs(rec.pairs) do
				if type(minutes) == "number" and minutes > (out[pair] or 0) then out[pair] = minutes end
			end
		end
	end
	return out
end

-- Drops what the retention rules expire in the current guild. Returns the number removed.
function Store:Prune()
	local r = root(false)
	if not r then return 0 end
	local t, removed = now(), 0
	for set, def in pairs(Store.SETS) do   -- in any order: a ballot goes with its poll whether the poll went before it or not
		local records = r.sets[set]
		if type(records) == "table" then
			-- every record is judged before any goes: one may depend on another (an order and the crafter's part of it)
			local gone = {}
			for id, rec in pairs(records) do
				if type(rec) ~= "table"
					or (def.expires and def.expires(rec, t))
					or (rec.del == true and not def.keepDeleted and (rec.time or 0) < t - 60 * DAY) then
					gone[#gone + 1] = id
				end
			end
			for _, id in ipairs(gone) do records[id] = nil end
			removed = removed + #gone
		end
	end
	stats.pruned = stats.pruned + removed
	-- the records went without STORE_CHANGED: what the modules see is worked out again (Engine/Calls.lua)
	if removed > 0 and ns.Sync and ns.Sync.Invalidate then ns.Sync:Invalidate() end
	local engine = engineFacade()
	return removed + (engine and engine:Prune() or 0)
end

---------------------------------------------------------------------------------------------------------------------
-- Members who left (#473, review M-14, SPEC-02 §6)
---------------------------------------------------------------------------------------------------------------------
-- As the quest logs (Data/QuestLog.lua, §4.6), only a complete roster read says who left; unlike them the records wait
-- LEFT_DAYS: contacts and recipes stay true, and a member who is soon back is found with them even while offline.
-- The store's `left` table: [GUID] = { t = the first complete read without it, d = true once its records are gone }.
Store.LEFT_DAYS = 30            -- SPEC-10 Q267

-- That table, or nil. The new engine has one of its own, in its own file: then the engine is the second answer.
local function leftBook(create)
	local engine = engineFacade()
	if engine then return engine.left, engine end
	local r = root(false)
	if r and create and type(r.left) ~= "table" then r.left = {} end
	return r and type(r.left) == "table" and r.left or nil
end

-- true when `rec` of `set` is of a character whose records this client dropped and that is still not in the roster.
function Store:IsDropped(set, rec)
	if ns.Departed and ns.Departed:Hides(set, rec) then return true end   -- reputation data of who is gone (#886)
	local def = Store.SETS[set]
	if not (def and def.character) or type(rec) ~= "table" then return false end
	local book = leftBook()
	local guid = def.character(rec)
	local mark = book and guid and book[guid]
	return type(mark) == "table" and mark.d == true and self:MemberByGUID(guid) == nil
end

-- The book of what is erased of the reputation data (Data/Departed.lua), or nil. `create`: make it.
function Store:DepartedBook(create)
	local engine = engineFacade()
	if engine then return engine.host.departed end
	local r = root(false)
	if r and create and type(r.departed) ~= "table" then r.departed = {} end
	return r and type(r.departed) == "table" and r.departed or nil
end

-- What officers said about erased characters, on the new engine: an iterator of guid, server time, realm day.
function Store:SaidErased()
	local engine = engineFacade()
	local list, i = engine and ns.Departed:Said(engine) or {}, 0
	return function()
		i = i + 1
		local x = list[i]
		if x then return x.guid, x.t, x.day end
	end
end

function Store:SayErased(gone)
	local engine = engineFacade()
	if engine then ns.Departed:Say(engine, gone) end
end

-- Takes what Departed:Hides of the reputation sets out of what is shown, and out of this client's own lists.
function Store:EraseReputation()
	local engine = engineFacade()
	if engine then return ns.Departed:EraseFrom(engine) end
	local r, n = root(false), 0
	for _, set in ipairs(ns.Departed.SETS) do
		local records, gone = r and r.sets[set] or {}, {}
		for id, rec in pairs(records) do if ns.Departed:Hides(set, rec) then gone[#gone + 1] = id end end
		for _, id in ipairs(gone) do records[id] = nil end
		n = n + #gone
	end
	stats.pruned = stats.pruned + n
	if n > 0 and ns.Sync and ns.Sync.Invalidate then ns.Sync:Invalidate() end
end

function Store:ShowAgain()
	local engine = engineFacade()
	if engine then engine:Returned() end
end

-- The characters linked to a character in the guild or of this account: { [guid] = true }. Links are read generously,
-- since a link here only keeps data: an accounts record naming a character (one side is enough) and the same BattleTag.
local function keptCharacters(sets, inGuild)
	local parent = {}
	local function find(x)
		if not parent[x] then parent[x] = x end
		while parent[x] ~= x do
			parent[x] = parent[parent[x]]
			x = parent[x]
		end
		return x
	end
	local function link(a, b)
		local x, y = find(a), find(b)
		if x ~= y then parent[x] = y end
	end
	for id, rec in pairs(sets.accounts or {}) do
		find(id)
		for _, c in ipairs(type(rec) == "table" and type(rec.chars) == "table" and rec.chars or {}) do
			local guid = c
			if type(c) == "table" then guid = c.guid end
			if type(guid) == "string" then link(id, guid) end
		end
	end
	local tags = {}
	for id, rec in pairs(sets.contacts or {}) do
		local tag = ns.Contacts and type(rec) == "table" and ns.Contacts.ValidateBattleTag(rec.battleTag)
		if tag then
			if tags[tag] then link(tags[tag], id) else tags[tag] = id end
		end
	end
	local own = ns.Accounts and ns.Accounts:OwnGUIDs() or {}
	own[ownGUID()] = true
	for guid in pairs(own) do find(guid) end
	local all, roots = {}, {}
	for guid in pairs(parent) do all[#all + 1] = guid end
	for _, guid in ipairs(all) do
		if own[guid] or inGuild(guid) then roots[find(guid)] = true end
	end
	local linked = {}
	for _, guid in ipairs(all) do if own[guid] or roots[find(guid)] then linked[guid] = true end end
	return function(guid) return inGuild(guid) or own[guid] == true or (parent[guid] ~= nil and roots[find(guid)] == true) end, linked
end

-- After a complete roster read: marks the characters that left, forgets the mark of those that are back (or whose
-- account is), and drops the records of those marked LEFT_DAYS ago. Nothing without a complete roster that gives every
-- member's GUID and lists this character. Returns the number of records removed.
function Store:SweepLeft()
	local me = ownGUID()
	if not me or (ns.Demo and ns.Demo:IsActive()) then return 0 end
	local r, engine = root(false), select(2, leftBook())
	if not (r or engine) then return 0 end
	local R = ns.Roster
	if not (R and R:IsComplete()) then return 0 end
	for _, m in ipairs(R:Members()) do
		if not m.guid then return 0 end   -- a member nobody can tell apart: nobody is known to have left
	end
	local function inGuild(guid)
		local e = R:ByGUID(guid)
		if e and not e.notInGuild then return true end
		return self:MemberByGUID(guid) ~= nil
	end
	if not inGuild(me) then return 0 end

	local held, sets = {}, {}   -- character -> { { set, id }, ... }; set -> its records
	-- in a fixed order, not that of pairs: the order of these sets reaches the engine (Facade:DropLeft)
	for _, set in ipairs(Store.SET_ORDER) do
		local def, records = Store.SETS[set], nil
		if def and def.character then records = engine and self:Records(set) or r and r.sets[set] end
		sets[set] = type(records) == "table" and records or nil
		for id, rec in pairs(sets[set] or {}) do
			local guid = type(rec) == "table" and def.character(rec)
			if type(guid) == "string" then
				local list = held[guid]
				if not list then list = {} held[guid] = list end
				list[#list + 1] = { set, id }
			end
		end
	end
	local left = leftBook(true)
	if not left then return 0 end
	local kept, linked = keptCharacters(sets, inGuild)
	if ns.Departed then
		local members = {}
		for _, m in ipairs(R:Members()) do if not m.notInGuild then members[m.guid] = true end end
		ns.Departed:Sweep(members, linked)
	end

	-- a mark with nothing to drop goes; one of a dropped character stays, to refuse what arrives later
	local forget, returned = {}, false
	for guid, mark in pairs(left) do
		if type(mark) ~= "table" or kept(guid) or not (mark.d or held[guid]) then forget[#forget + 1] = guid end
	end
	for _, guid in ipairs(forget) do
		returned = returned or type(left[guid]) == "table" and left[guid].d == true
		left[guid] = nil
	end

	local t, removed = now(), 0
	for guid, list in pairs(held) do
		if not kept(guid) then
			local mark = left[guid]
			if not mark then
				mark = { t = t }
				left[guid] = mark
			end
			if engine and not mark.d then mark.t = engine:SaidLeft(guid) or mark.t end   -- the day an officer says counts for everybody
			if mark.d or t - (tonumber(mark.t) or t) >= Store.LEFT_DAYS * DAY then
				mark.d = true
				if engine then engine:DropLeft(list) else for _, x in ipairs(list) do sets[x[1]][x[2]] = nil end end
				removed = removed + #list
			end
		end
	end
	stats.pruned = stats.pruned + removed
	if engine then
		engine:SayLeft(kept)
		if returned then engine:Returned() end
	elseif removed > 0 and ns.Sync and ns.Sync.Invalidate then ns.Sync:Invalidate() end
	return removed
end

-- NET-02 (review 2026-12-02): retention runs at login, at every change of guild (at login the guild may be known only
-- later, Core/Role.lua) and then every PRUNE_EVERY seconds, so a long session prunes too.
Store.PRUNE_EVERY = 3600
function Store:StartPruning()
	if self.pruneTicker or not (ns.Compat and ns.Compat.NewTicker) then return end
	self.pruneTicker = ns.Compat.NewTicker(Store.PRUNE_EVERY, function() Store:Prune() end)
end

function Store:Count(set)
	local n = 0
	for _ in pairs(self:Records(set)) do n = n + 1 end
	return n
end

function Store:DebugLines()
	local parts = {}
	if root(false) then
		for _, set in ipairs(Store.SET_ORDER) do
			if Store.IsActive(set) then parts[#parts + 1] = set .. " " .. self:Count(set) end
		end
	end
	local reasons = {}
	for k, v in pairs(stats.reasons) do reasons[#reasons + 1] = k .. " " .. v end
	table.sort(reasons)
	-- set by set (M25.1): which records a client keeps refusing. A set whose switch is off is not named (its records are refused
	-- as "off", counted in the reasons above): with its switch off there is nothing of it.
	local refused = {}
	for _, set in ipairs(Store.SET_ORDER) do
		local active = Store.IsActive(set)
		local by = active and stats.bySet[set]
		if by then
			local list = {}
			for why, n in pairs(by) do list[#list + 1] = why .. " " .. n end
			table.sort(list)
			refused[#refused + 1] = set .. " (" .. table.concat(list, ", ") .. ")"
		end
	end
	local marked, dropped = 0, 0
	for _, mark in pairs((leftBook()) or {}) do
		if mark.d then dropped = dropped + 1 else marked = marked + 1 end
	end
	return {
		("Store: %s"):format(#parts > 0 and table.concat(parts, ", ") or "no guild data"),
		("  accepted %d, unchanged %d, written %d, pruned %d, refused %d%s"):format(stats.accepted, stats.unchanged,
			stats.written, stats.pruned, stats.rejected, #reasons > 0 and (" (" .. table.concat(reasons, ", ") .. ")") or ""),
		("  refused by set: %s"):format(#refused > 0 and table.concat(refused, ", ") or "nothing"),
		("  characters that left: %d waiting, %d with their records dropped"):format(marked, dropped),
		ns.Departed and ns.Departed:DebugLine() or nil,
	}
end

if ns.addon then
	ns.addon.Store = Store
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Store", function() return Store:DebugLines() end) end
	ns.EmbedEvents(Store)
	Store:RegisterEvent("GUILD_ROSTER_UPDATE", function() Store:RosterChanged() end)
	Store:RegisterEvent("PLAYER_GUILD_UPDATE", function() Store:RosterChanged() end)
	Store:RegisterEvent("GUILD_RANKS_UPDATE", function() Store:RosterChanged() end)   -- NET-06: a rank's permissions changed
	if ns.Bus then
		ns.Bus:On("ROSTER_UPDATED", function() Store:SweepLeft() end)   -- #473
		ns.Bus:On("GUILD_CHANGED", function(key)
			Store:RosterChanged()
			if ns.Departed then ns.Departed:Reset() end
			if key then Store:Prune() end   -- NET-02
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Store:Prune() Store:StartPruning() end) end
end
