-- Store: the versioned records of each data set, per guild, and the trust rules that decide what a client accepts
-- (SPEC-02 §3, §6; ADR 0005, 0006). Lua 5.1.
--
-- A record is a plain table { id, author, rev, time, ...fields }: `author` is the GUID of the character that wrote it,
-- `rev` grows by one at every write of that id, `time` is the server time of the write. For one id the higher `rev`
-- wins; on equal `rev` the later `time`, then the greater author GUID (so every client keeps the same one).
-- Records live in GuildKey:Data().store.sets[<set>][<id>]: the data of two guilds never mixes.
--
-- Trust (checked on every record that arrives; the sender name is set by the server and cannot be faked):
--   NET-10 first hand  the sender is the author, or a character of the author's account. "Same account" needs MUTUAL
--                      listing: each character has its own record in the set `accounts` (id = its GUID, accepted only
--                      first hand), and two characters are of one account only when each one's record lists the other.
--                      The account token is published and could be copied, so it never proves anything by itself; a
--                      client cannot claim somebody else's character as its alt, because that character's own record
--                      would have to list it back.
--   NET-11 relay       a record of another author is accepted only when the sender is an officer in this client's roster.
--   SYN-12 carry       (sync v2, SPEC-28 §4, M25.5) a record of another author from a member who is not an officer, when the
--                      caller gives `ctx.carry` and the record could be vouched (Store.Carriable: a set with manifest
--                      rows, not `firstHandOnly`, not the officers' restricted records), is not refused: it is handed to
--                      ctx.carry and waits in the holding area of Net/Vouch.lua ("carry", never counted against the
--                      sender). Once a vouched row matches, Net/Vouch.lua writes it with `ctx.voucher` = the voucher's
--                      { guid, officer }: every rule below is then checked as if the voucher had sent it (SYN-13).
--   NET-12 authority   records that need an authority (the likes ledger, bank request decisions, restricted bank tabs)
--                      are accepted only when both the sender and the author are officers. The likes ledger is the
--                      exception for the author: an entry stays valid after its notary left the guild or was demoted
--                      (SPEC-07 LIKE-07), so only the sender must be an officer (`authorAny`); so is a decision on a bank
--                      request (review DAT-03: a client that receives it later would keep the request open forever).
--   append-only        the likes ledger (`immutable`): an id is written once, with rev 1, and never replaced; a different
--                      record with an id already held is refused ("immutable").
--   NET-13 observation co-play is accepted only from its observer (author == observer) who appears in at least one of the
--                      observed pairs; observers are combined with a maximum (Store.MergeMax), never a sum.
-- Plus shape checks (id, author GUID, rev, time not in the future, size per set) and the owner rule of each set (an
-- author writes only its own character, its own account, its own observations).
--
-- Officer tools (SPEC-12 §1.2, ADR 0023): the sets with `officerTool = true` are restricted for every record (a member's
--                    client refuses them, an officer accepts them only from an officer sender, `authorAny`) and travel on
--                    OFFICER or by WHISPER to an officer only, once the channel is proven (OFF-01..OFF-09). The one
--                    exception (`firstHand`): a member's own declared absence reaches an officer by WHISPER from its account.
--
-- The addon census (`addons`, SPEC-13 §8.2) is an ordinary set (first hand, officer relay, saved) whose records are
-- summarised apart from the older sets (`summary = "extra"`, Net/Sync.lua), so that a client which does not know the set
-- compares the same summaries as before.
--
-- The pinned addons (`addonpins`, SPEC-13 §8.8, ADR 0033): one record, the list of the addons everyone should have,
-- written and passed on only by officers (NET-12, `authorAny`), summarised apart (`summary = "pins"`).
--
-- Short-lived sets (`volatile`, SPEC-13 GRP-03): the group finder's listings travel only first hand (`firstHandOnly`: no
--                    relay, not even by an officer) and are left out of every summary.
--
-- The season roster (`season`, SPEC-14 §4) mixes both: its seasons need officers (NET-12, `authorAny`), its declarations
-- are first hand (an officer may relay them); a declaration cannot change its specs after its lock (`transition` "locked")
-- and one that arrives before its season waits for it (`wait`, Data/Season.lua). Events and sign-ups (`raidev`, SPEC-14
-- §5.5) are the same: the events of the addon and the Raid-Helper imports need officers, a role or an answer is first hand.
-- The availability map (`avail`, SPEC-14 §8.2) is an ordinary set (first hand, officer relay, saved): one small record per
-- character, the 168 levels of when its account is online, or its withdrawal.
--
-- The recipe catalogue (`recipecat`, SPEC-06 §1.5) is an ordinary set (first hand, officer relay, saved) with a summary of
-- its own (`summary = "catalogue"`, Net/Sync.lua): not the census's extra summary, which a v0.9-v0.11 client computes for
-- the census alone, so adding a set to it would make the two never agree. One record per profession that any member who
-- has the profession may write; one that arrives before its author's recipe list waits for it (`wait`,
-- Data/RecipeCatalogue.lua).
--
-- The mentor offers (`mentor`, SPEC-16 §6) are an ordinary set (first hand, officer relay, saved): one record per account
-- that offers, only for its own characters (MEN-01), at most 10 revisions of an author an hour (`rate`, MEN-04), with a
-- summary of its own (`summary = "mentor"`, Net/Sync.lua): until v0.12.0 it shared the census's, which a v0.9-v0.11
-- client computes for the census alone.
--
-- The craft orders (`orders`, SPEC-17 §3) are an ordinary set (first hand, officer relay, saved) with two records per
-- order, one per side, so that nobody writes the other's: a crafter part that arrives before its order waits for it
-- (`wait`, not counted against the sender: `quietWait`), content never changes and states only move forward
-- (`transition` "locked"), and a receiver takes at most 30 revisions of an author an hour (`rate`). The sets of M13 are
-- summarised apart (`summary = "econ"`, Net/Sync.lua). Data/Orders.lua.
--
-- The wishlists (`wish`, SPEC-17 §4.2) are an ordinary set (first hand, officer relay, saved): one record per character,
-- written by its account only (WSH-01, WSH-02), at most 20 revisions of an author an hour (`rate`, WSH-03); every entry
-- expires by itself from its date, and a record without a live entry goes after 30 days. Data/Wishlist.lua.
--
-- The buy and sell board (`board`, SPEC-17 §6) is an ordinary set (first hand, officer relay, saved): a post and the
-- answers to it, each written only by its own account; an answer before its post waits for it (`wait`, `quietWait`), the
-- content of a post never changes and a closed deal is not reopened (`transition` "locked"). Data/Board.lua.
--
-- The guild handbook (`handbook`, SPEC-15 §3) is an ordinary set (first hand, officer relay, saved) with three rules of
-- its own: only a writer (Data/Handbook.lua: the Guild Master, the officers and the ranks the officers chose) passes a page
-- first hand (`writer`, HBK-01: refused as "authority"); a receiver takes at most Handbook.WRITES_PER_HOUR new revisions
-- of an author an hour (`rate`, HBK-05); and the record a revision replaces is handed to its module first (`replaced`), so
-- the client keeps its past revisions and sees a conflict (SPEC-15 §3.5). A deleted page stays for ever (`keepDeleted`).
-- Its records are summarised apart (`summary = "handbook"`) and never pushed (Net/Sync.lua).
--
-- The quest logs (`quests`, SPEC-20 §4) are an ordinary set (first hand, officer relay, saved): one record per character,
-- written by its account only (QREC-01), refused for a character that is not in the roster (`left`, or `wait` while the
-- roster is not complete, QREC-03), at most QuestLog.PER_HOUR revisions of a character an hour (`rate`, QREC-05), with a
-- summary of its own (`summary = "quests"`). No age limit while the character is in the guild; it goes when a complete
-- roster no longer lists it (Data/QuestLog.lua). Data/QuestLog.lua.
--
-- The builds kit (`buildkit`, SPEC-24 §7, ADR 0034): the gear sets (M18.10), stat priorities (M18.11) and guides (M18.12)
-- of the Builds destination, one set behind the switch `buildkit` and the guild's builds, written and passed on only by
-- officers (NET-12, `authorAny`), at most BuildKit.WRITES_PER_HOUR revisions of an author an hour (`rate`), with a summary
-- of its own (`summary = "buildkit"`) whose records are asked for and answered on GUILD, never pushed (Net/Sync.lua).
-- A removed gear set or stat priority stays a `del` record for ever (`keepDeleted`); a removed guide 30 days (`expires`).
-- Data/BuildKit.lua.
--
-- The public guild profile (`gprofile`, SPEC-25 §5, ADR 0035): one record, written and passed on only by officers (NET-12,
-- `authorAny`, as `guildcfg`), at most GuildProfile.PER_HOUR revisions of an author an hour (`rate`), with a summary of its
-- own (`summary = "gprofile"`). It is synced inside the guild like every set; what leaves the guild is only its public
-- copy (GuildProfile.Public), from M20.4. Data/GuildProfile.lua.
--
-- The realm catalogue (`gcat`, SPEC-25 §16.2, ADR 0044): one record, the officers' choice, written and passed on only by
-- officers (NET-12, `authorAny`, as `gprofile`), at most GuildCatalog.PER_HOUR revisions of an author an hour (`rate`),
-- with a summary of its own (`summary = "gcat"`): a client that does not know the set ignores it.
-- The custom guild logo (`glogo`, SPEC-25 §3.8 and §5.1, ADR 0041): one record, the converter's code, written and passed
-- on only by officers (NET-12, `authorAny`, as `gprofile`), at most GuildLogo.PER_HOUR revisions of an author an hour
-- (`rate`), with a summary of its own (`summary = "glogo"`): never inside `gprofile` (its size, Q158) nor "extra".
-- Data/GuildLogo.lua.
--
-- The guild security (`secwatch`, `seclabel`, SPEC-26 §6, ADR 0037): officer tools (OFF-01..OFF-09) with a summary of their
-- own (`summary = "sc"`, the field `sc` of OHELLO, never `m`: SEC-21). The weekly observations keep at most 3 observers per
-- week (`admit`, SEC-24); the lifetime totals take `rev` = the last week folded (`revision`, SEC-20). Data/SecurityScore.lua.
--
-- The guild applications (`gapp`, `gblock`, SPEC-25 §15.4, ADR 0038): officer tools (OFF-01..OFF-09) with a summary of their
-- own (`summary = "ap"`, the field `ap` of OHELLO): the officers' copies of the applications and the blocked players. A
-- closed application never opens again (`transition` "locked"); a decline and an expiry stay for ever (APP-04).
-- Data/AppInbox.lua.
--
-- Retention (SPEC-01 §4, SPEC-03): co-play 90 days, bank snapshots 90 days, bank logs 365 days, closed bank requests and deletions 60 days.
-- The observed roster timeline has no age limit (SPEC-12 TL-07, the owner's answer to SPEC-10 Q14): only its size limits.
-- A closed craft order and the crafter's part of it go 30 days after it closed (SPEC-17 §3.4).
-- An extended note is kept forever, also after its character left the guild (SPEC-12 §5.1, Q14); a deletion expires after 60 days.
-- A wishlist without a live entry goes 30 days after its last write (SPEC-17 §4.2).
-- A post of the board and its answers go 7 days after its end, or after the deal closed (SPEC-17 §6.1).
-- A trial is kept forever, closed or not (SPEC-16 §4.1, Q35); a deleted trial note expires after 60 days. A left mentor
-- offer expires after 60 days.
-- Members who left (#473): the `accounts`, `contacts` and `recipes` records of a character go LEFT_DAYS after a
-- complete roster read listed neither it nor any character linked to it (Store:SweepLeft); a record that arrives for it
-- later is refused ("expired") until it, or one of its account, is in the guild again. This client's own account stays.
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

-- The roster by GUID (guid -> entry), to read only: the map of the sync's group keys (Net/Sync.lua, sync levels, M25.7).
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

-- true when the records of `set` are summarised apart from the older sets (SPEC-13 §8.2: the addon census).
function Store.IsExtraSummary(set)
	local def = Store.SETS[set]
	return def ~= nil and def.summary == "extra"
end

-- The summary a set's records go to apart from the older sets: "extra" (the addon census), "handbook" (the guild
-- handbook, SPEC-15 §3.6), "catalogue" (the guild recipe catalogue, SPEC-06 §1.5), "econ" (the sets of M13, SPEC-17
-- §10.2), "mentor" (the mentor offers, SPEC-16 §7), "bulletin" (the sets of M14, SPEC-18 §9.2), "auction" (the guild
-- auctions, SPEC-17 §9.6), "community" (the guild's switches of M15, SPEC-19 §10.2) or nil (per author).
-- A set a released client does not know never joins an existing kind: it gets one of its own, or that client's summary
-- of the kind and a newer one's never agree.
function Store.SummaryKind(set)
	local def = Store.SETS[set]
	return def ~= nil and def.summary or nil
end

-- true when `set` is one of the officer tools' sets (SPEC-12 §1.2): its records are never sent on GUILD and are summarised
-- by group, not by author.
-- true when `set` is short-lived (SPEC-13 GRP-03): its records are written and sent like the others, but never counted in a
-- summary, pushed, asked for, backed up or exported (Net/Sync.lua leaves them out of its groups).
function Store.IsVolatile(set)
	local def = Store.SETS[set]
	return def ~= nil and def.volatile == true
end

function Store.IsOfficerTool(set)
	local def = Store.SETS[set]
	return def ~= nil and def.officerTool == true
end

-- false for an unknown set, for the set of a feature whose switch is off (Core/Features.lua) and for one whose `active`
-- says no: such a set takes no record, local or received, and is not summarised or sent (Net/Sync.lua).
function Store.IsActive(set)
	local def = Store.SETS[set]
	if def == nil then return false end
	if def.feature ~= nil and not (ns.Features ~= nil and ns.Features.On(def.feature)) then return false end
	-- a set of one community feature leaves the sync while it is off: the guild switched it off, or, for the rare
	-- sightings, the player did not choose it (SPEC-19 §2.2)
	return def.active == nil or def.active() == true
end

local function closedBankRequest(rec)
	return rec.status == "fulfilled" or rec.status == "rejected" or rec.status == "cancelled"
end

Store.SETS = {
	accounts = {   -- one record per character: id = its GUID, { token, chars = { { guid, ... }, ... }, main, addonVersion }
		maxBytes = 4096,
		character = function(rec) return rec.id end,   -- whose data it is: it goes after that character left (#473)
		owner = function(rec)   -- the fields of `chars` are checked too (review DAT-01): Data/Accounts.lua ValidRecord
			if ns.Accounts and ns.Accounts.ValidRecord then return ns.Accounts.ValidRecord(rec) end
			return rec.id == rec.author and type(rec.token) == "string" and Store.Lists(rec, rec.author)
		end,
	},
	contacts = {   -- one record per character: id = its GUID, { account = token, battleTag, discord }; the newest
		maxBytes = 512, -- record of an account's characters is the account's contacts
		character = function(rec) return rec.id end,
		owner = function(rec, s) return s:SameAccount(rec.id, rec.author) end,
	},
	recipes = {    -- one record per character and profession: id = "<GUID>:<skillLine>", { char, skillLine, ids, ... }
		maxBytes = 8192,
		character = function(rec) return rec.char end,
		owner = function(rec, s)
			return type(rec.char) == "string" and type(rec.skillLine) == "number" and rec.id == rec.char .. ":" .. rec.skillLine
				and (not ns.Recipes or ns.Recipes.ValidMeta(rec))   -- rank, maxRank and name (review DAT-01)
				and s:SameAccount(rec.char, rec.author)
		end,
	},
	recipecat = {  -- every recipe of a profession (Data/RecipeCatalogue.lua, SPEC-03 §3.1): id = "<skillLine>", { skillLine, ids, lv, n, h }
		maxBytes = 12288,
		summary = "catalogue",                     -- a summary of its own: a client without the set compares the same (SPEC-13 §8.2)
		owner = function(rec) if not ns.RecipeCatalogue then return false end return ns.RecipeCatalogue.ValidRecord(rec) end,
		wait = function(rec, ctx) if ns.RecipeCatalogue then ns.RecipeCatalogue.Wait(rec, ctx) end end,   -- before its author's list
	},
	coplay = {     -- one record per observer and day: id = "<observer GUID>:<YYYYMMDD>", { day, pairs, observer }
		maxBytes = 8192,
		observation = true,
		owner = function(rec) return ns.CoPlay == nil or ns.CoPlay.ValidRecord(rec) end,   -- id, day, pairs (review DAT-02)
		expires = function(rec, t) return (rec.time or 0) < t - 90 * DAY end,
	},
	likes = {      -- the ledger (Data/Likes.lua): id = "<16 hex of the pseudonym>:<target GUID>", { pseudonym, tag, target, day }
		maxBytes = 512, -- written by officers (the notaries) only, once, never changed
		authority = function() return true end,
		authorAny = true,
		immutable = true,
		owner = function(rec) return ns.Likes ~= nil and ns.Likes.ValidEntry(rec) end,
	},
	bank = {       -- snapshots of tabs, money and logs (Data/Bank.lua); id = "<author GUID>:t<tab>" | ":money" | ":log:<tab>"
		maxBytes = 12288,
		authority = function(rec) return rec.restricted == true end,   -- an officer's snapshot: officers only (NET-12)
		restricted = function(rec) return rec.restricted == true end,  -- never on GUILD, never held by a member (SPEC-08 BANK-02)
		owner = function(rec) return ns.Bank ~= nil and ns.Bank.ValidRecord(rec) end,
		expires = function(rec, t) return (rec.time or 0) < t - (rec.kind == "log" and 365 or 90) * DAY end,
	},
	bankreq = {    -- requests (Data/BankRequests.lua): the author opens or cancels its own, officers decide; id = "<requester>:<n>"
		maxBytes = 1536,
		authority = function(rec) return rec.status ~= nil and rec.status ~= "open" and rec.status ~= "cancelled" end,
		authorAny = true,   -- a decision stays valid after its officer was demoted or left (review DAT-03); the sender is an officer
		owner = function(rec, s) return ns.BankRequests ~= nil and ns.BankRequests.ValidRecord(rec, s) end,
		compare = function(a, b) return ns.BankRequests.Compare(a, b) end,          -- the highest status wins, not the highest rev
		transition = function(held, rec) return ns.BankRequests.Transition(held, rec) end,   -- the content of a request never changes
		expires = function(rec, t) return closedBankRequest(rec) and (rec.time or 0) < t - 60 * DAY end,
	},
	guildcfg = {   -- guild settings of officers: "sources" { raid, loot } (Data/Integrations.lua), "target" (Data/Composition.lua),
		feature = "season",                       -- "handbook" the writers' ranks (Data/Handbook.lua, only with "raid")
		maxBytes = 768,                           -- Core/Features.lua (M10; also on with "raid"): off, neither written, accepted nor sent
		authority = function() return true end,   -- written and passed on only by officers (NET-12)
		authorAny = true,                         -- the choice stays valid after its officer left or was demoted
		owner = function(rec) if not ns.Integrations then return false end return ns.Integrations.ValidRecord(rec) end,
	},
	handbook = {   -- the guild handbook (Data/Handbook.lua, M11.2, SPEC-15 §3): "P:<slug>" a page, "seeded" the default pages' seeding
		feature = "raid",                         -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 6144,
		summary = "handbook",                     -- its own entries in the summaries, never pushed by WHISPER (SPEC-15 §3.6)
		keepDeleted = true,                       -- a deleted page stays a `del` record for ever: it does not come back (§7.2)
		aloneOver = 1024,                         -- a page bigger than this travels alone in its REC (§3.6 point 3)
		bulk = true,                              -- its REC go as BULK
		writer = function(rec, member) return ns.Handbook ~= nil and ns.Handbook.IsWriter(member) end,   -- HBK-01
		rate = function(rec) return ns.Handbook ~= nil and ns.Handbook.Within(rec) end,                  -- HBK-05
		replaced = function(held, rec, origin, beside) if ns.Handbook then ns.Handbook.Replaced(held, rec, origin, beside) end end,
		blank = function(rec) return ns.Handbook ~= nil and ns.Handbook.IsBlank(rec) end,                -- the new sync engine: nobody's text
		-- never refuses: remembers another account's version of the same revision that lost here (RAID-04)
		transition = function(held, rec) if ns.Handbook then return ns.Handbook.Rival(held, rec) end return true end,
		owner = function(rec) if not ns.Handbook then return false end return ns.Handbook.ValidRecord(rec) end,   -- HBK-02
	},
	timeline = {   -- the roster changes an officer observed (Data/Timeline.lua, M8.2): id = "<observer GUID>:<day>:<part>", { observer, day, ev }
		maxBytes = 8192,
		officerTool = true,
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,                          -- the history stays valid after its observer was demoted
		owner = function(rec) return ns.Timeline ~= nil and ns.Timeline.ValidRecord(rec) end,
		group = function(rec) return "timeline:" .. floor(rec.day / 100) end,   -- the summary of OHELLO `m`: one group per month
		publishEvery = 600,                        -- a record that grows every event goes out at most every 10 minutes
	},
	absence = {    -- declared absences (Data/Absence.lua, M8.3): id = "<GUID>:self" | "<GUID>:off", { char, from, until }
		maxBytes = 256,
		officerTool = true,
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,
		-- the one exception to "officers only" (OFF-02): a member's own declaration, first hand from its account, by WHISPER
		firstHand = function(rec) return ns.Absence ~= nil and ns.Absence.KindOf(rec) == "self" and rec.char or nil end,
		owner = function(rec, s) return ns.Absence ~= nil and ns.Absence.ValidRecord(rec, s) end,
		group = function() return "absence" end,
		expires = function(rec, t) return ns.Absence ~= nil and ns.Absence.Expired(rec, t) end,
	},
	onotes = {     -- the officers' extended notes (Data/OfficerNotes.lua, M8.5): id = character GUID, { char, text }
		maxBytes = 1280,
		officerTool = true,
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,                          -- a note stays valid after its author was demoted
		owner = function(rec) return ns.OfficerNotes ~= nil and ns.OfficerNotes.ValidRecord(rec) end,
		group = function(rec) return ns.OfficerNotes.Group(rec) end,   -- 32 groups by a hash of the GUID (SPEC-12 §1.5)
		expires = function(rec, t) return ns.OfficerNotes ~= nil and ns.OfficerNotes.Expired(rec, t) end,   -- deletions only
	},
	groups = {     -- the guild group finder (Data/Groups.lua, M9.6): id = "<leader GUID>:<n>", one listing of a leader
		feature = "groups",                        -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 384,
		volatile = true,                           -- short-lived: never in a summary, never pushed or asked for (SPEC-13 GRP-03)
		firstHandOnly = true,                      -- only its leader's account sends it; an officer cannot relay it (GRP-02)
		owner = function(rec) return ns.Groups ~= nil and ns.Groups.ValidRecord(rec) end,
		expires = function(rec, t) return ns.Groups ~= nil and ns.Groups.Expired(rec, t) end,
	},
	addons = {     -- the addon census (Data/Census.lua, M9.9): id = character GUID, { l = { { folder, version, title } }, more } or { del }
		feature = "census",                        -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 6144,
		summary = "extra",                         -- its own entries in the summaries (SPEC-13 §8.2)
		owner = function(rec, s) return ns.Census ~= nil and ns.Census.ValidRecord(rec, s) end,
		expires = function(rec, t) return ns.Census ~= nil and ns.Census.Expired(rec, t) end,
	},
	addonpins = {  -- the addons the officers pin for the guild (Data/AddonPins.lua, SPEC-13 §8.8): "pins", { l = { { folder, title } } }
		feature = "census",
		maxBytes = 3072,
		summary = "pins",                          -- a summary kind of its own: released clients compare the same
		authority = function() return true end,    -- written and passed on only by officers (NET-12)
		authorAny = true,                          -- the list stays valid after its officer was demoted
		owner = function(rec) return ns.AddonPins ~= nil and ns.AddonPins.ValidRecord(rec) end,
	},
	season = {     -- the season roster (Data/Season.lua, M10.3, SPEC-14 §4): "S:<n>" a season (officers), "E:<n>:<GUID>" a declaration
		feature = "season",                       -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 512,
		authority = function(rec) return ns.Season ~= nil and ns.Season.KindOf(rec) == "S" end,   -- seasons: officers (Q21)
		authorAny = true,                         -- a season stays valid after its officer was demoted
		owner = function(rec, s) if not ns.Season then return false end return ns.Season.ValidRecord(rec, s) end,   -- SEA-01/03/04
		transition = function(held, rec) return ns.Season.Transition(held, rec) end,   -- SEA-02: "locked"
		expires = function(rec, t) return ns.Season ~= nil and ns.Season.Expired(rec, t) end,     -- current + 3 previous (Q20)
		wait = function(rec, ctx) if ns.Season then ns.Season.Wait(rec, ctx) end end,             -- an entry before its season
	},
	raidev = {     -- events and sign-ups (Data/Calendar.lua, M10.5, SPEC-14 §5.5): "R:<key>:<GUID>" a role, "F:<GUID>:<n>" an
		feature = "season",                       -- event only of the addon (officers), "A:<key>:<GUID>" an answer to one, "H:<id>" a
		active = function() return not (ns.GuildEvents ~= nil and ns.GuildEvents.Replaces()) end,   -- retired while the events of Accord are on (M32.7)
		maxBytes = 12288,                         -- Raid-Helper import, "C:<key>" a line-up (officers). Each kind has its own size
		authority = function(rec) return ns.Calendar ~= nil and ns.Calendar.Authority(rec) end,   -- F:, H:, C: officers (NET-12)
		authorAny = true,                         -- an event stays valid after its officer was demoted
		owner = function(rec, s) if not ns.Calendar then return false end return ns.Calendar.ValidRecord(rec, s) end,
		expires = function(rec, t) return ns.Calendar ~= nil and ns.Calendar.Expired(rec, t) end,   -- 2 days after the event
	},
	avail = {      -- when members usually play (Data/Availability.lua, M10.8, SPEC-14 §8): id = character GUID, { p, w } or { del }
		feature = "season",                       -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 256,
		owner = function(rec, s) return ns.Availability ~= nil and ns.Availability.ValidRecord(rec, s) end,
		expires = function(rec, t) return ns.Availability ~= nil and ns.Availability.Expired(rec, t) end,   -- 30 days
	},
	rally = {      -- PvP and world rallies (Data/Rallies.lua, M10.9, SPEC-14 §9): "<caller GUID>:<n>" a rally,
		feature = "season",                       -- "<rally id>:<GUID>" an answer to one
		maxBytes = 384,
		volatile = true,                          -- short-lived: never in a summary, never pushed or asked for
		firstHandOnly = true,                     -- only the author's account sends it; an officer cannot relay it
		owner = function(rec) return ns.Rallies ~= nil and ns.Rallies.ValidRecord(rec) end,
		expires = function(rec, t) return ns.Rallies ~= nil and ns.Rallies.Expired(rec, t) end,
	},
	trials = {     -- the trials of new members (Data/Trials.lua, M12.3, SPEC-16 §4): "T:<GUID>:<start>" a trial,
		feature = "recruit",                       -- "N:<GUID>:<start>:<officer GUID>" an officer's note about it
		maxBytes = 1280,                           -- a note; a trial is held to 256 bytes by Trials.ValidRecord
		officerTool = true,
		restricted = function() return true end,   -- TRI-01: officers only, the member on trial included
		authority = function() return true end,
		authorAny = true,                          -- a trial and a note stay valid after their author was demoted
		owner = function(rec) return ns.Trials ~= nil and ns.Trials.ValidRecord(rec) end,         -- TRI-03
		transition = function(held, rec) return ns.Trials.Transition(held, rec) end,             -- TRI-04: "locked"
		group = function() return "trials" end,    -- one group of the summary `m` of OHELLO (TRI-02)
		expires = function(rec, t) return ns.Trials ~= nil and ns.Trials.Expired(rec, t) end,     -- deleted notes only
	},
	mentor = {     -- the mentor offers (Data/Mentors.lua, M12.5, SPEC-16 §6): "M:<GUID>" { on, topics, note } or { off }
		feature = "recruit",                       -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 384,
		summary = "mentor",                        -- a summary of its own: a client without the set compares the same (SPEC-16 §7)
		owner = function(rec, s) return ns.Mentors ~= nil and ns.Mentors.ValidRecord(rec, s) end,    -- MEN-01, MEN-02
		authority = function(rec) return ns.Mentors ~= nil and ns.Mentors.IsRemoval(rec) end,       -- a removal: officers
		authorAny = true,                          -- a removal stays valid after its officer was demoted
		rate = function(rec) return ns.Mentors ~= nil and ns.Mentors.Within(rec) end,               -- MEN-04
		expires = function(rec, t) return ns.Mentors ~= nil and ns.Mentors.Expired(rec, t) end,     -- an `off` after 60 days
	},
	orders = {     -- the craft orders (Data/Orders.lua, M13.2, SPEC-17 §3): "O:<buyer>:<n>" the buyer's order,
		feature = "econ",                          -- "A:<buyer>:<n>" the crafter's side of it
		maxBytes = 512,                            -- an order; a part is held to 384 bytes by Orders.ValidRecord
		summary = "econ",                          -- its own entries in the summaries, with the other sets of M13 (§10.2)
		owner = function(rec, s) if not ns.Orders then return false end return ns.Orders.ValidRecord(rec, s) end,   -- ORD-01, 02
		transition = function(held, rec) return ns.Orders.Transition(held, rec) end,                     -- ORD-03, 04: "locked"
		wait = function(rec, ctx) if ns.Orders then ns.Orders.Wait(rec, ctx) end end,                    -- ORD-05
		quietWait = true,                          -- a part before its order is an honest client's (no quarantine count)
		rate = function(rec) return ns.Orders ~= nil and ns.Orders.Within(rec) end,                      -- ORD-06
		expires = function(rec, t) return ns.Orders ~= nil and ns.Orders.Expired(rec, t) end,            -- 30 days closed
	},
	wish = {       -- the wishlists (Data/Wishlist.lua, M13.3, SPEC-17 §4.2): "W:<GUID>", one per character
		feature = "econ",
		maxBytes = 2560,                           -- the estimated size of a record with 30 entries
		summary = "econ",
		owner = function(rec, s) if not ns.Wishlist then return false end return ns.Wishlist.ValidRecord(rec, s) end,   -- WSH-01, 02
		rate = function(rec) return ns.Wishlist ~= nil and ns.Wishlist.Within(rec) end,                  -- WSH-03
		expires = function(rec, t) return ns.Wishlist ~= nil and ns.Wishlist.Expired(rec, t) end,        -- empty after 30 days
	},
	board = {      -- the buy and sell board (Data/Board.lua, M13.5, SPEC-17 §6): "P:<GUID>:<n>" a post of its author,
		feature = "econ",                          -- "D:<author>:<n>:<GUID>" another character's answer to it
		maxBytes = 448,                            -- a post; an answer is held to 320 bytes by Board.ValidRecord
		summary = "econ",
		owner = function(rec, s) if not ns.Board then return false end return ns.Board.ValidRecord(rec, s) end,   -- BRD-01
		transition = function(held, rec) return ns.Board.Transition(held, rec) end,                     -- BRD-02: "locked"
		wait = function(rec, ctx) if ns.Board then ns.Board.Wait(rec, ctx) end end,                     -- BRD-03
		quietWait = true,                          -- an answer before its post is an honest client's
		rate = function(rec) return ns.Board ~= nil and ns.Board.Within(rec) end,
		expires = function(rec, t) return ns.Board ~= nil and ns.Board.Expired(rec, t) end,             -- 7 days after
	},
	auction = {    -- the guild auctions (Data/Auction.lua, M13.10, SPEC-17 §9): "A:<GUID>:<n>" an auction of its seller,
		feature = "auctions",                      -- "B:<seller>:<n>:<GUID>" a character's bid on it
		maxBytes = 416,                            -- an auction; a bid is held to 224 bytes by Auction.ValidRecord
		summary = "auction",                       -- a summary kind of its own: v0.14 clients compare the same (§9.6)
		owner = function(rec, s) if not ns.Auction then return false end return ns.Auction.ValidRecord(rec, s) end,   -- AUC-01
		transition = function(held, rec) return ns.Auction.Transition(held, rec) end,                -- AUC-02, 03: "locked"
		wait = function(rec, ctx) if ns.Auction then ns.Auction.Wait(rec, ctx) end end,                 -- AUC-04
		quietWait = true,                          -- a bid before its auction is an honest client's
		arrived = function(rec, ctx, held) if ns.Auction then ns.Auction.Arrived(rec, ctx, held) end end,         -- AUC-05
		rate = function(rec) return ns.Auction ~= nil and ns.Auction.Within(rec) end,
		expires = function(rec, t) return ns.Auction ~= nil and ns.Auction.Expired(rec, t) end,        -- 7 days after
	},
	goals = {      -- the guild goals (Data/Goals.lua, M13.9, SPEC-17 §7): "G:<n>", one per goal; the progress is never written
		feature = "econ",
		maxBytes = 448,
		summary = "econ",
		authority = function() return true end,    -- written and passed on only by officers (NET-12)
		authorAny = true,                          -- a goal stays valid after its officer was demoted
		owner = function(rec) if not ns.Goals then return false end return ns.Goals.ValidRecord(rec) end,
		transition = function(held, rec) return ns.Goals.Transition(held, rec) end,                     -- "locked"
		expires = function(rec, t) return ns.Goals ~= nil and ns.Goals.Expired(rec, t) end,             -- 90 days after
	},
	news = {       -- the board of announcements (Data/News.lua, M14.2, SPEC-18 §3): "N:<GUID>:<n>" an announcement of a
		feature = "bulletin",                      -- writer, "W" the chosen ranks, "X:<id>" an officer's removal of one
		maxBytes = 1024,                           -- an announcement; "W" and "X:" are held smaller by News.ValidRecord
		summary = "bulletin",                      -- its own entries in the summaries, with the other sets of M14 (§9.2)
		authority = function(rec) return ns.News ~= nil and ns.News.Authority(rec) end,                -- "W", "X:" (NET-12)
		authorAny = true,                          -- a choice and a removal stay valid after their officer was demoted
		writer = function(rec, member) return ns.News ~= nil and ns.News.IsWriter(member) end,          -- NEWS-01
		owner = function(rec) if not ns.News then return false end return ns.News.ValidRecord(rec) end,  -- NEWS-02, 04
		transition = function(held, rec) return ns.News.Transition(held, rec) end,                      -- NEWS-03: "locked"
		rate = function(rec) return ns.News ~= nil and ns.News.Within(rec) end,                          -- NEWS-05
		expires = function(rec, t) return ns.News ~= nil and ns.News.Expired(rec, t) end,                -- 7 days after
	},
	motd = {       -- the history of the guild message (Data/MotdHistory.lua, M14.3, SPEC-18 §4): "M:<hash>:<day>" a message
		feature = "bulletin",                      -- a member saw, "X:<id>" an officer hid it
		maxBytes = 512,                            -- an entry; "X:" is held smaller by MotdHistory.ValidRecord
		summary = "bulletin",
		authority = function(rec) return ns.MotdHistory ~= nil and ns.MotdHistory.Authority(rec) end,  -- "X:" (NET-12)
		authorAny = true,                          -- a hiding stays valid after its officer was demoted
		owner = function(rec) if not ns.MotdHistory then return false end return ns.MotdHistory.ValidRecord(rec) end,
		transition = function(held, rec) return ns.MotdHistory.Transition(held, rec) end,              -- "locked"
		rate = function(rec) return ns.MotdHistory ~= nil and ns.MotdHistory.Within(rec) end,          -- MOTD-03
		keepDeleted = true,                        -- "shown again" (del) lasts as long as its entry
		expires = function(rec, t) return ns.MotdHistory ~= nil and ns.MotdHistory.Expired(rec, t) end,  -- 180 days
	},
	polls = {      -- the officers' polls (Data/Polls.lua, M14.4, SPEC-18 §5.1): "Q:<n>", one per poll
		feature = "bulletin",
		maxBytes = 768,
		summary = "bulletin",
		authority = function() return true end,    -- written and passed on only by officers (NET-12, POLL-01)
		authorAny = true,                          -- a poll stays valid after its officer was demoted
		owner = function(rec) if not ns.Polls then return false end return ns.Polls.ValidPoll(rec) end,
		transition = function(held, rec) return ns.Polls.Transition(held, rec) end,                     -- "locked"
		expires = function(rec, t) return ns.Polls ~= nil and ns.Polls.Expired(rec, t) end,             -- 30 days after
	},
	ballots = {    -- the ballots of the polls (Data/Polls.lua, M14.4, SPEC-18 §5.3): "B:<n>:<a>", written by the notary
		feature = "bulletin",                      -- with a pseudonym per poll, never a name or a GUID
		maxBytes = 256,
		summary = "bulletin",
		authority = function() return true end,    -- written and passed on only by officers (NET-12, POLL-02)
		authorAny = true,                          -- a ballot stays valid after its notary was demoted
		owner = function(rec, s) if not ns.Polls then return false end return ns.Polls.ValidBallot(rec, s) end,
		transition = function(held, rec) return ns.Polls.BallotTransition(held, rec) end,              -- "immutable"
		wait = function(rec, ctx) if ns.Polls then ns.Polls.Wait(rec, ctx) end end,                     -- POLL-04
		quietWait = true,                          -- a ballot before its poll is an honest client's
		stamp = function(rec, s) return ns.Polls ~= nil and ns.Polls.Stamp(rec, s) or nil end,          -- the poll's time
		publishDelay = { 60, 300 },                -- the notary publishes them collected, after a random pause
		expires = function(rec, t) return ns.Polls ~= nil and ns.Polls.Expired(rec, t) end,             -- with the poll
	},
	community = {  -- the guild's switches of the community features (Data/Community.lua, M15.2, SPEC-19 §2.2): "G"
		feature = "community",
		maxBytes = 256,
		summary = "community",                     -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function() return true end,    -- written and passed on only by officers (NET-12)
		authorAny = true,                          -- the choice stays valid after its officer was demoted
		owner = function(rec) if not ns.Community then return false end return ns.Community.ValidRecord(rec) end,
	},
	legacy = {     -- the guild's firsts (Data/Legacy.lua, M15.3, SPEC-19 §4): "L:<type>:<key>" an automatic entry, written by
		feature = "community",                     -- any member who saw it, "O:<n>" an officer's entry, "X:<id>" a hidden one
		active = function() return ns.Community ~= nil and ns.Community.On("legacy") end,   -- the guild's switch
		maxBytes = 3072,                           -- 40 names; an officer's entry and "X:" are held smaller by Legacy.ValidRecord
		summary = "legacy",                        -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function(rec) return ns.Legacy ~= nil and ns.Legacy.Authority(rec) end,                -- NET-12
		authorAny = true,                          -- an officer's entry stays valid after its author was demoted
		owner = function(rec, s) if not ns.Legacy then return false end return ns.Legacy.Owner(rec, s) end,
		compare = function(a, b) return ns.Legacy.Compare(a, b) end,                            -- LEG-01: the first stays first
		transition = function(held, rec) return ns.Legacy.Transition(held, rec) end,                    -- "locked"
		rate = function(rec) return ns.Legacy ~= nil and ns.Legacy.Within(rec) end,                     -- LEG-04
		quietWait = true,                          -- a "max" entry whose account is not known yet comes again later
		ownOnly = true,                            -- an own entry replaced before it left is not sent on (Net/Sync.lua)
		-- the new engine only: many see the same first at the same moment, and one or two of them write it
		settle = function(rec, held) return ns.Legacy.Settle(rec, held) end,
	},
	bingo = {      -- the weekly card and the bounties (Data/Bingo.lua, M15.4, SPEC-19 §5): "K:" a chosen card, "P:" a
		feature = "community",                     -- result, "Y:" a bounty, "C:" a claim, "A:" an award, "X:" a hidden record
		active = function() return ns.Community ~= nil and ns.Community.On("bingo") end,   -- the guild's switch
		maxBytes = 768,                            -- a bounty; the others are held smaller by Bingo.ValidRecord
		summary = "bingo",                         -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function(rec) return ns.Bingo ~= nil and ns.Bingo.Authority(rec) end,                 -- NET-12
		authorAny = true,                          -- an officer's record stays valid after its author was demoted
		owner = function(rec, s) if not ns.Bingo then return false end return ns.Bingo.Owner(rec, s) end,
		transition = function(held, rec) return ns.Bingo.Transition(held, rec) end,                     -- "locked" (BNG-04)
		wait = function(rec, ctx) if ns.Bingo then ns.Bingo.Wait(rec, ctx) end end,                     -- an award before its claim
		quietWait = true,
		rate = function(rec) return ns.Bingo ~= nil and ns.Bingo.Within(rec) end,                       -- BNG-05
		expires = function(rec, t) return ns.Bingo ~= nil and ns.Bingo.Expired(rec, t) end,
	},
	quiz = {       -- the quiz results (Data/Quiz.lua, M15.5, SPEC-19 §6.2): "R:<host GUID>:<n>", written once by the officer
		feature = "community",                     -- who ran the quiz; the questions and the answers are in no record
		active = function() return ns.Community ~= nil and (ns.Community.On("quiz") or (ns.Quiz ~= nil and ns.Quiz.Hosts())) end,
		maxBytes = 768,
		summary = "quiz",                          -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function() return true end,    -- written and passed on only by officers (NET-12, QUIZ-01)
		authorAny = true,                          -- a result stays valid after its officer was demoted
		owner = function(rec) if not ns.Quiz then return false end return ns.Quiz.Owner(rec) end,
		transition = function(held, rec) return ns.Quiz.Transition(held, rec) end,                       -- "locked"
		rate = function(rec) return ns.Quiz ~= nil and ns.Quiz.Within(rec) end,
		expires = function(rec, t) return ns.Quiz ~= nil and ns.Quiz.Expired(rec, t) end,              -- 90 days
	},
	santa = {      -- the Secret Santa (Data/Santa.lua, M15.5, SPEC-19 §7): "S:" an event, "J:" a join, "D:" the draw, "P:" a
		feature = "community",                     -- sealed pair; D: and P: are written once (SANTA-02)
		active = function() return ns.Santa ~= nil and ns.Santa.Active() end,   -- the guild's switch
		maxBytes = 768,                            -- an event; the others are held smaller by Santa.ValidRecord
		summary = "santa",                         -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function(rec) return ns.Santa ~= nil and ns.Santa.Authority(rec) end,                -- NET-12
		authorAny = true,                          -- an event and its draw stay valid after the organizer was demoted
		owner = function(rec, s) if not ns.Santa then return false end return ns.Santa.Owner(rec, s) end,
		transition = function(held, rec) return ns.Santa.Transition(held, rec) end,                    -- "locked"
		wait = function(rec, ctx) if ns.Santa then ns.Santa.Wait(rec, ctx) end end,                     -- before its event
		quietWait = true,
		rate = function(rec) return ns.Santa ~= nil and ns.Santa.Within(rec) end,                      -- SANTA-06
		expires = function(rec, t) return ns.Santa ~= nil and ns.Santa.Expired(rec, t) end,
	},
	builds = {     -- the guild builds (Data/Builds.lua, M15.6, SPEC-19 §8.1): "T:<n>" a build, written by officers as the
		feature = "community",                     -- handbook pages; its code is Accord's own (Data/TalentCode.lua)
		active = function() return ns.Builds ~= nil and ns.Builds.Enabled() end,   -- the guild's switch
		maxBytes = 768,
		summary = "builds",                        -- a summary kind of its own: released clients compare the same (§10.2)
		authority = function() return true end,    -- written and passed on only by officers (NET-12, BLD-01)
		authorAny = true,                          -- any officer edits any build; it stays valid after its author was demoted
		owner = function(rec) if not ns.Builds then return false end return ns.Builds.Owner(rec) end,     -- BLD-02
		transition = function(held, rec) return ns.Builds.Transition(held, rec) end,                     -- BLD-03
		rate = function(rec) return ns.Builds ~= nil and ns.Builds.Within(rec) end,                      -- BLD-04
		expires = function(rec, t) return ns.Builds ~= nil and ns.Builds.Expired(rec, t) end,          -- 30 days removed
	},
	buildkit = {   -- the Builds destination (Data/BuildKit.lua, M18.10, SPEC-24 §7): "S:<CLS>:<SPEC>:<ctx>" a gear set,
	               -- "P:<CLS>:<SPEC>:<ctx>" a stat priority (M18.11), "G:<n>" a guide (M18.12)
		feature = "buildkit",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		active = function() return ns.Builds ~= nil and ns.Builds.Enabled() end,   -- the guild's switch of the builds
		maxBytes = 4096,                           -- the largest kind (a guide, M18.12); BuildKit.Owner checks each kind's
		summary = "buildkit",                      -- a summary kind of its own, asked for, never pushed (SPEC-24 §12.2)
		keepDeleted = true,                        -- a removed set or priority stays a `del` record: it does not come back (BKT-12)
		aloneOver = 1024,                          -- a record bigger than this travels alone in its REC (§7.6)
		bulk = true,                               -- its REC go as BULK
		authority = function() return true end,    -- written and passed on only by officers (NET-12, BKT-09)
		authorAny = true,                          -- any officer edits any record; it stays valid after its author was demoted
		owner = function(rec) if not ns.BuildKit then return false end return ns.BuildKit.Owner(rec) end,   -- BKT-10
		rate = function(rec) return ns.BuildKit ~= nil and ns.BuildKit.Within(rec) end,                    -- BKT-14
		transition = function(held, rec) return ns.BuildKit.Transition(held, rec) end,                     -- BKT-11
		expires = function(rec, t) return ns.BuildKit ~= nil and ns.BuildKit.Expired(rec, t) end,       -- a guide: 30 days removed
	},
	gprofile = {   -- the guild's public profile (Data/GuildProfile.lua, M20.2, SPEC-25 §3-§5): "profile", one record
		feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 2560,                           -- SPEC-25 §3.3 (GuildProfile.BYTES, Q158)
		summary = "gprofile",                      -- a summary kind of its own: released clients compare the same (§5)
		authority = function() return true end,    -- written and passed on only by officers (NET-12, DIS-05, Q141)
		authorAny = true,                          -- the profile stays valid after its officer was demoted
		owner = function(rec) return ns.GuildProfile ~= nil and ns.GuildProfile.ValidRecord(rec) end,
		rate = function(rec) return ns.GuildProfile ~= nil and ns.GuildProfile.Within(rec) end,         -- Q155
	},
	glogo = {      -- the guild's custom logo (Data/GuildLogo.lua, issue #401, SPEC-25 §3.8, §5.1): "logo", one record
	               -- { v, c = the converter's code } or { v } (no logo)
		feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 15360,                          -- GuildLogo.BYTES: a code of 15000 characters at most
		summary = "glogo",                         -- a summary kind of its own, never `gprofile` nor "extra" (§5.1)
		aloneOver = 1024,                          -- a record bigger than this travels alone in its REC
		bulk = true,                               -- its REC go as BULK
		authority = function() return true end,    -- written and passed on only by officers (NET-12, as gprofile)
		authorAny = true,                          -- the logo stays valid after its officer was demoted
		owner = function(rec) return ns.GuildLogo ~= nil and ns.GuildLogo.ValidRecord(rec) end,
		rate = function(rec) return ns.GuildLogo ~= nil and ns.GuildLogo.Within(rec) end,
	},
	gcat = {       -- the officers' choice of the realm guild catalogue (Data/GuildCatalog.lua, M24.2, SPEC-25 §16.2):
	               -- "catalog", one record { on, since }
		feature = "catalog",                       -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 128,                            -- GuildCatalog.BYTES
		summary = "gcat",                          -- a summary kind of its own: a client without the set ignores it (§5)
		authority = function() return true end,    -- written and passed on only by officers (NET-12, as gprofile)
		authorAny = true,                          -- the choice stays valid after its officer was demoted
		owner = function(rec) return ns.GuildCatalog ~= nil and ns.GuildCatalog.ValidRecord(rec) end,
		rate = function(rec) return ns.GuildCatalog ~= nil and ns.GuildCatalog.Within(rec) end,
	},
	cdown = {      -- the profession cooldowns of a crafter who chose to share them (Data/CooldownShare.lua, #522, SPEC-17 §3.9):
	               -- id = character GUID, { c = "<end>:<recipe>,...;..." } or { del }, written by a character of the same account
		feature = "personal",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 512,                            -- 20 recipes with 20 different ends, estimated by Config.EstimateSize
		summary = "cdown",                         -- a summary kind of its own: released clients compare the same
		owner = function(rec, s) return ns.CooldownShare ~= nil and ns.CooldownShare.ValidRecord(rec, s) end,
		expires = function(rec, t) return ns.CooldownShare ~= nil and ns.CooldownShare.Expired(rec, t) end,   -- 14 days
	},
	events = {     -- guild events, sign-ups, line-ups (Data/GuildEvents.lua, M32.2, SPEC-30 §6.1), and the kinds of the second release
		feature = "schedule",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		active = function() return Store:OnEngine() end,   -- a set of the new engine alone, as `bnotes`
		maxBytes = 2048,                           -- a line-up; the other kinds are held smaller by GuildEvents.ValidRecord
		summary = "events",                        -- never joins a summary of today's sync
		owner = function(rec, s) return ns.GuildEvents ~= nil and ns.GuildEvents.ValidRecord(rec, s) end,
		authority = function(rec) return ns.GuildEvents ~= nil and ns.GuildEvents.ByOfficer(rec) end,        -- an officer's hand on a member's run
		writer = function(_, member) return ns.GuildEvents ~= nil and ns.GuildEvents.IsWriter(member) end,   -- official ones: the chosen ranks too
		rate = function(rec) return ns.GuildEvents ~= nil and ns.GuildEvents.Within(rec) end,
		expires = function(rec, t) return ns.GuildEvents ~= nil and ns.GuildEvents.Expired(rec, t) end,      -- 10 days after the first day
	},
	eventlog = {   -- the officers' register of the guild events (Data/GuildEventLog.lua, M32.8, SPEC-30 §6.1): "A:<event key>" an attendance, "W:" a warning
		feature = "schedule", active = function() return Store:OnEngine() end, maxBytes = 2048, officerTool = true, summary = "eventlog",
		restricted = function() return true end, authority = function() return true end, authorAny = true,
		owner = function(rec) return ns.GuildEventLog ~= nil and ns.GuildEventLog.ValidRecord(rec) end,
		expires = function(rec, t) return ns.GuildEventLog ~= nil and ns.GuildEventLog.Expired(rec, t) end },
	bnotes = {     -- the notes of the shared blacklist (Data/GuildBlacklist.lua, M33.1, SPEC-31 §9.1): id = "<author GUID>:<listed GUID, or ~name>",
	               -- { n, r, g, w }, or { off, n, w } once an officer took the note off, or { del }
		feature = "guildblacklist",                -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		active = function() return Store:OnEngine() end,   -- a set of the new engine alone: with today's sync it does not exist
		maxBytes = 512,                            -- the longest there can be is 381, as Config.EstimateSize counts it
		summary = "bnotes",                        -- never joins a summary of today's sync
		owner = function(rec, s) return ns.GuildBlacklist ~= nil and ns.GuildBlacklist.ValidRecord(rec, s) end,
		authority = function(rec) return ns.GuildBlacklist ~= nil and ns.GuildBlacklist.IsTakenOff(rec) end,   -- taking off: officers
		rate = function(rec) return ns.GuildBlacklist ~= nil and ns.GuildBlacklist.Within(rec) end,            -- 10 an hour
		expires = function(rec, t) return ns.GuildBlacklist ~= nil and ns.GuildBlacklist.Expired(rec, t) end,  -- 180 days
	},
	gstats = {     -- the activity numbers of the public profile (Data/GuildActivity.lua, #400, SPEC-25 §3.7): id = character
	               -- GUID, { s, d, t = 5 totals, w = 7 days x 5 }, written only by that character
		feature = "discovery",                     -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 384,                            -- GuildActivity.BYTES (every counter at its cap, measured)
		summary = "gstats",                        -- a summary kind of its own: released clients compare the same
		owner = function(rec) return ns.GuildActivity ~= nil and ns.GuildActivity.ValidRecord(rec) end,
		expires = function(rec, t) return ns.GuildActivity ~= nil and ns.GuildActivity.Expired(rec, t) end,   -- 60 days unwritten
	},
	quests = {     -- the quest logs (Data/QuestLog.lua, M16.2, SPEC-20 §4): id = character GUID, { q, zn, lc, t, part } or { del }
		feature = "quests",                        -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 6144,                           -- Config.EstimateSize: a full log of 35 quests with headers (measured, §4.2)
		summary = "quests",                        -- a summary kind of its own: released clients compare the same (§11.2)
		owner = function(rec, s) if not ns.QuestLog then return false end return ns.QuestLog.ValidRecord(rec, s) end,
		quietWait = true,                          -- a record that arrives before the roster is read waits (QREC-03)
		rate = function(rec) return ns.QuestLog ~= nil and ns.QuestLog.Within(rec) end,                -- QREC-05
	},
	secwatch = {   -- the guild security (Data/SecurityScore.lua, M21.4, SPEC-26 §6): "w:<observer GUID>:<YYYYWW>:<p>" one part of
	               -- a week seen by one observer { o, wk, p, cov, r = { [GUID] = row }, a = { [GUID] = candidates } },
	               -- "life:<n>" the lifetime totals of the characters of group n { n, upto, r = { [GUID] = row } }
		feature = "security",                      -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 8192,
		officerTool = true,                        -- OFF-01..OFF-09: officers only, on OFFICER once the channel is proven
		summary = "sc",                            -- the summary `sc` of OHELLO, never `m` nor a summary of the members (SEC-21)
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,                          -- an observation stays valid after its observer was demoted
		owner = function(rec) return ns.SecurityScore ~= nil and ns.SecurityScore.ValidWatch(rec) end,
		group = function(rec) return ns.SecurityScore.WatchGroup(rec) end,   -- "secwatch:<YYYYWW>" | "seclife:<n>" (§6.2)
		revision = function(rec) return ns.SecurityScore and ns.SecurityScore.Revision(rec) end,   -- SEC-20: rev = upto
		admit = function(rec, records) return ns.SecurityScore == nil or ns.SecurityScore.Admit(rec, records) end,   -- SEC-24
		expires = function(rec, t) return ns.SecurityScore ~= nil and ns.SecurityScore.WatchExpired(rec, t) end,
	},
	seclabel = {   -- the labels of the guild security (Data/SecurityScore.lua, M21.4, SPEC-26 §7): id = character GUID, { l, r }
		feature = "security",
		maxBytes = 512,
		officerTool = true,
		summary = "sc",
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,                          -- a label stays valid after its officer was demoted
		owner = function(rec) return ns.SecurityScore ~= nil and ns.SecurityScore.ValidLabel(rec) end,
		group = function(rec) return ns.SecurityScore.LabelGroup(rec) end,   -- "seclabel:<n>", n = Hash.Fast(GUID) % 8
		expires = function(rec, t) return ns.SecurityScore ~= nil and ns.SecurityScore.LabelExpired(rec, t) end,
	},
	gapp = {       -- the officers' copies of the guild applications (Data/AppInbox.lua, M22.1, SPEC-25 §15.4): id = the
	               -- application's id, { who, ac, c, lv, ro, il, lg, dy, t0, t1, m, at, st, su, y }
		feature = "applications",                  -- Core/Features.lua: with the switch off, neither written, accepted nor sent
		maxBytes = 1536,                           -- a message of 300 accented characters and every field (measured, §15.6)
		officerTool = true,                        -- OFF-01..OFF-09: officers only, on OFFICER once the channel is proven
		summary = "ap",                            -- the summary `ap` of OHELLO, never `m` nor `sc`
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,                          -- a decision stays valid after its officer was demoted
		owner = function(rec) return ns.AppInbox ~= nil and ns.AppInbox.ValidRecord(rec) end,
		group = function(rec) return ns.AppInbox.Group(rec) end,   -- "gapp:<n>", n = Hash.Fast(id) % 8
		transition = function(held, rec) return ns.AppInbox.Transition(held, rec) end,   -- a closed one never opens: "locked"
		expires = function(rec, t) return ns.AppInbox ~= nil and ns.AppInbox.Expired(rec, t) end,
	},
	gblock = {     -- the players the officers blocked (Data/AppInbox.lua, M22.1, SPEC-25 §15.4): id = "b:<form key>",
	               -- { who, ac } or { del = true } after Unblock; no expiry until Unblock (owner's decision 10)
		feature = "applications",
		maxBytes = 256,
		officerTool = true,
		summary = "ap",
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,
		owner = function(rec) return ns.AppInbox ~= nil and ns.AppInbox.ValidBlock(rec) end,
		group = function() return "gblock" end,
	},
	ocfg = {       -- the officers' choices (Data/Inactivity.lua, M8.3): id = "tiers", { tiers = { n1, n2, n3, n4 } }
		maxBytes = 256,
		officerTool = true,
		restricted = function() return true end,
		authority = function() return true end,
		authorAny = true,
		owner = function(rec) return ns.Inactivity ~= nil and ns.Inactivity.ValidConfig(rec) end,
		group = function() return "ocfg" end,
	},
}
Store.SET_ORDER = { "accounts", "contacts", "recipes", "recipecat", "coplay", "likes", "bank", "bankreq", "guildcfg", "timeline", "absence", "onotes", "ocfg", "groups", "addons", "addonpins", "season", "raidev", "avail", "rally", "handbook", "trials", "mentor", "orders", "wish", "board", "auction", "goals", "news", "motd", "polls", "ballots", "community", "legacy", "bingo", "quiz", "santa", "builds", "quests", "buildkit", "gprofile", "glogo", "gcat", "gstats", "cdown", "events", "eventlog", "bnotes", "secwatch", "seclabel", "gapp", "gblock" }

---------------------------------------------------------------------------------------------------------------------
-- Storage
---------------------------------------------------------------------------------------------------------------------
local stats = { accepted = 0, unchanged = 0, rejected = 0, reasons = {}, bySet = {}, written = 0, pruned = 0, rebased = 0,
	behind = 0, held = {} }
Store.stats = stats

-- A received record of `set` that changed nothing, for /accord debug (M25.1): `how` is "same" (held as it is), "older"
-- (a version that wins over it is held) or "aside" (a copy the set does not keep).
local function unchanged(set, how)
	stats.unchanged = stats.unchanged + 1
	local by = stats.held[set]
	if not by then by = { same = 0, older = 0, aside = 0 } stats.held[set] = by end
	by[how] = by[how] + 1
end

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

-- The new sync engine, when it answers for the modules (Engine/Live.lua: only in a development copy, until M31.4).
-- Not for the short-lived sets: nobody signs or carries them, and they stay in the tables here (Engine/Services.lua sends them).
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

-- true while the new engine answers for the modules: there are no greetings (HELLO) to say something in.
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

-- A write of this client: the record `id` of `set` with `fields`; author, rev and time are set here. Returns the stored
-- record, or nil plus a reason ("set", "guild", "id", "player", "size", "owner").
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
	-- a set whose revision says what the record holds (the lifetime totals of M21: `rev` = the last week folded, SEC-20)
	if def.revision then
		local r = def.revision(rec, old)
		if type(r) == "number" and r >= 1 and r <= Store.MAX_REV and r == floor(r) then rec.rev = r end
	end
	-- a set whose records must not say when they were written (the ballots: the time of their poll, SPEC-18 §5.3)
	if def.stamp then rec.time = def.stamp(rec, self) or rec.time end
	-- NET-07: past the cap every receiver would refuse it; the write waits (a second, when the record held came from a
	-- client that wrote it at the cap)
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
	local member = ctx.voucher or ctx.member   -- SYN-12: a carried record is checked as if its voucher had sent it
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
			if not (char and self:SameAccount(senderGUID, char)) then
				if ctx.carry and not self:SameAccount(senderGUID, rec.author) and Store.Carriable(set, rec) then
					return false, "carry"   -- an officer's row may vouch for it (Net/Vouch.lua)
				end
				return false, "authority"
			end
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
		-- that only travels first hand (the group finder, GRP-02) takes no relay, not even from an officer. Sync v2
		-- (SYN-12): a member may carry it, and it waits for a vouched row (Net/Vouch.lua) instead
		if ctx.carry and not senderOfficer and Store.Carriable(set, rec) then return false, "carry" end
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

-- true when a record of `set` may be carried by any member and vouched by its row (SPEC-28 SYN-12, SYN-14): a set with
-- manifest rows (Net/Manifest.lua: not the officer tools, the short-lived sets nor `admit`), not one that travels first
-- hand only, and not one of the officers' restricted records.
function Store.Carriable(set, rec)
	local def = Store.SETS[set]
	if not def or def.firstHandOnly or def.officerTool or def.volatile or def.admit then return false end
	if def.restricted and def.restricted(rec) then return false end
	local M = ns.Manifest
	return M ~= nil and M.Covers(set) and M.RowSet(set, rec) ~= nil
end

-- Counts `n` records of `set` refused for `reason` outside Store:Accept (Net/Vouch.lua: `fingerprint`, `timeout`). A
-- `timeout` (no vouched row came in time, SPEC-28 SYN-19) is nobody's refusal: it is counted by reason and set, never in
-- `rejected`, which says what this client refused of what others sent.
function Store:CountRefused(reason, set, n)
	n = n or 1
	if reason ~= "timeout" then
		for _ = 1, n do reject(reason, set) end
		return
	end
	stats.reasons[reason] = (stats.reasons[reason] or 0) + n
	if Store.SETS[set] then
		local by = stats.bySet[set]
		if not by then by = {} stats.bySet[set] = by end
		by[reason] = (by[reason] or 0) + n
	end
end

-- Stores one received record when the trust rules allow it and it is newer than the one held. Returns true when it
-- changed the store, or false plus a reason ("older" and "same" are not errors: nothing to do; "carry": handed to
-- ctx.carry, SYN-12).
function Store:Accept(set, rec, ctx)
	if engineFacade(set) then return false, "engine" end   -- a record of today's protocol never enters the new engine's. Not counted: the
	                                                      -- receipt of a like brings its entry along (Data/Likes.lua)
	local ok, why = self:Check(set, rec, ctx)
	if why == "carry" then
		ctx.carry(set, rec)
		return false, "carry"
	end
	if not ok then
		-- a record that waits for another one (a season entry before its season, SPEC-14 SEA-03) is kept aside by its module
		local def = Store.SETS[set]
		-- a carried record written with its voucher (SYN-12) waits as if the voucher had sent it: the module tries it again
		-- later with that sender, never with its carrier (who would be refused as a relay)
		if why == "wait" and def and def.wait then
			local v = ctx.voucher
			def.wait(rec, (v and type(v.name) == "string") and { sender = v.name, dist = "WHISPER" } or ctx)
		end
		return reject(why, set)
	end
	local records = root(true) and self:Records(set)
	if not records then return reject("guild", set) end
	local held = records[rec.id]
	if held and Store.SETS[set].immutable then
		-- append-only: the entry held stays; the same entry again is nothing to do, a different one is refused
		if Store.Compare(rec, held) == 0 then
			unchanged(set, "same")
			return false, "same"
		end
		return reject("immutable", set)
	end
	local def = Store.SETS[set]
	-- NET-01: this client's own record came back with a higher rev but an earlier time than the one it holds (it wrote
	-- again after losing its saved data, or on another computer): its own newer content stays and takes the next rev
	if held and self:Rebase(set, def, held, rec) then
		unchanged(set, "older")
		return false, "older"
	end
	if held and def.transition then
		local okT, whyT = def.transition(held, rec)
		if not okT then return reject(whyT or "transition", set) end
	end
	local cmp = def.compare and held and def.compare(rec, held) or Store.Compare(rec, held)
	if cmp <= 0 then
		unchanged(set, cmp == 0 and "same" or "older")
		-- NET-01: the author's own account sent a version that loses by rev but was written later than the one held: its
		-- client counts revisions from lower than the guild. Net/Sync.lua sends that author's records back to it.
		if cmp < 0 and held and Store.Rebasable(def) and held.author == rec.author and rec.rev < held.rev
			and (rec.time or 0) > (held.time or 0) and ctx.member and self:SameAccount(ctx.member.guid, rec.author) then
			stats.behind = stats.behind + 1
			ctx.behind = ctx.behind or {}
			ctx.behind[rec.author] = true
		end
		return false, cmp == 0 and "same" or "older"
	end
	if def.expires and def.expires(rec, now()) then return reject("expired", set) end
	if def.rate and not def.rate(rec) then return reject("rate", set) end
	-- a set that keeps only some copies (the weeks of M21: the 3 observers with the most coverage, SEC-24): a copy that
	-- does not make it is not newer for this client, never an error of its sender
	if def.admit and not def.admit(rec, records) then
		unchanged(set, "aside")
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

-- true when the sets' records follow the plain order of Store.Compare with a rev of one per write: the ones whose rev
-- this client may move on (NET-01). Not an append-only set, a set whose rev says what the record holds, one with an
-- order of its own, nor one whose records must not tell when they were written.
function Store.Rebasable(def)
	return def ~= nil and not def.immutable and not def.revision and not def.compare and not def.stamp and not def.volatile
end

-- NET-01 (review 2026-12-02): `rec` is this client's own record of `set` and wins over the one held by rev only, while
-- the one held was written later: the client counted revisions from lower than the guild (saved data lost, another
-- computer). The content held stays, its rev becomes rec.rev + 1 and it goes out like a local write, so every client
-- takes it. Returns true when it did.
function Store:Rebase(set, def, held, rec)
	local me = ownGUID()
	if not me or rec.author ~= me or held.author ~= me or not Store.Rebasable(def) then return false end
	if type(held.rev) ~= "number" or not (rec.rev > held.rev and (rec.time or 0) < (held.time or 0)) then return false end
	local rev = rec.rev + 1
	if rev > Store.MAX_REV or rev > Store.RevCap(held.time) then return false end
	held.rev = rev
	stats.rebased = stats.rebased + 1
	emit("STORE_CHANGED", set, held.id, "local")
	return true
end

-- The reasons of a refused record that are never counted against its sender: nothing to do ("same", "older"), a record
-- retention drops ("expired": the sender has not pruned yet, NET-02), a roster not loaded yet ("roster", NET-06).
local QUIET = { same = true, older = true, expired = true, roster = true, carry = true }

-- A batch of records of one set from `sender` (as AceComm gives it) over `dist`. Returns accepted, rejected (records
-- that were simply not newer count as neither, nor does one that waits for another in a set with `quietWait`, nor the
-- QUIET reasons) and the authors whose own account sent a version the guild holds with a higher rev (NET-01: the set
-- { [author GUID] = true }, or nil).
-- `pace` (a job of the executor, Core/Executor.lua, SPEC-28 SYN-52): called between two records and between two
-- listeners of a record's STORE_CHANGED, it may put the rest off to the next frame; when it returns false (the guild
-- changed meanwhile) the records left are not written.
-- `carry` (SPEC-28 SYN-12): function(set, rec) for the records a member carries (see the head); `voucher`: the roster
-- entry { guid, officer } that vouched for the records (Net/Vouch.lua), checked in place of the sender.
function Store:Receive(set, records, sender, dist, pace, carry, voucher)
	if type(records) ~= "table" then return 0, 1 end
	local ctx = { sender = sender, dist = dist, pace = pace, carry = carry, voucher = voucher, carried = voucher ~= nil or nil }
	local accepted, rejected = 0, 0
	for i, rec in ipairs(records) do
		if pace and i > 1 and pace() == false then break end
		local ok, why = self:Accept(set, rec, ctx)
		if ok then accepted = accepted + 1
		elseif not QUIET[why] and not (why == "wait" and Store.SETS[set] and Store.SETS[set].quietWait) then
			rejected = rejected + 1
		end
	end
	return accepted, rejected, ctx.behind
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
	for set, def in pairs(Store.SETS) do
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
	-- the records went without STORE_CHANGED: the sync's summary is read from the store again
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
	local def = Store.SETS[set]
	if not (def and def.character) or type(rec) ~= "table" then return false end
	local book = leftBook()
	local guid = def.character(rec)
	local mark = book and guid and book[guid]
	return type(mark) == "table" and mark.d == true and self:MemberByGUID(guid) == nil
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
	return function(guid) return inGuild(guid) or own[guid] == true or (parent[guid] ~= nil and roots[find(guid)] == true) end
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
	for set, def in pairs(Store.SETS) do
		local records = nil
		if def.character then records = engine and self:Records(set) or r and r.sets[set] end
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
	local kept = keptCharacters(sets, inGuild)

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
	-- set by set (M25.1): which records a client keeps refusing, or receives again and again. A set whose switch is off is
	-- not named (its records are refused as "off", counted in the reasons above): with its switch off there is nothing of it.
	local refused, held = {}, {}
	for _, set in ipairs(Store.SET_ORDER) do
		local active = Store.IsActive(set)
		local by, kept = active and stats.bySet[set], active and stats.held[set]
		if by then
			local list = {}
			for why, n in pairs(by) do list[#list + 1] = why .. " " .. n end
			table.sort(list)
			refused[#refused + 1] = set .. " (" .. table.concat(list, ", ") .. ")"
		end
		if kept then held[#held + 1] = ("%s %d/%d/%d"):format(set, kept.same, kept.older, kept.aside) end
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
		("  received and unchanged by set (the same / an older version / a copy not kept): %s"):format(
			#held > 0 and table.concat(held, ", ") or "nothing"),
		("  own records given the next revision %d, records of an author whose revisions were behind %d"):format(
			stats.rebased, stats.behind),
		("  characters that left: %d waiting, %d with their records dropped"):format(marked, dropped),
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
			if key then Store:Prune() end   -- NET-02
		end)
	end
	if ns.OnEnable then ns.OnEnable(function() Store:Prune() Store:StartPruning() end) end
end
