-- Groups: the guild group finder, its listings and applications (SPEC-13 §6, ADR 0024, M9.6). Lua 5.1.
--
-- Like the game's premade groups panel, but for the guild only. Any member with the addon may post (SPEC-10 Q18); a
-- character has one open listing at a time; only its leader changes or closes it.
--
-- Listing  a record of the data set `groups` (Net/Store.lua): id "<leader GUID>:<n>", author = the leader, and
--            kind     dungeon | raid | quest | elite | pvp | farm | prof | help | other
--            act      dungeon and raid: the mapID of the instance (Data/GroupActivities.lua); the others: a text of 1-40
--                     characters (a quest, a zone, a battleground...); help: the name of the zone only
--            min, max levels, 1 .. the game's highest level, min <= max
--            size     2-40 (dungeon and raid: at most the table's size for that instance when the leader posts)
--            need     { t, h, d } tanks, healers and damage still wanted; their sum <= size - have
--            have     players already in the group, the leader included: 1 .. size
--            note     0-80 characters; meet: 0-40 characters, the meeting point in words, never a position
--            created  server time of the post; ends: the end of the listing, created + 30 minutes .. created + 4 hours
--            status   open | full | closed; why (closed): leader | logout | replaced
--          Texts carry no "|" (the game's escape sequences), no control characters and no spaces at either end.
--          The set is short-lived (GRP-03): never in a summary, never pushed or asked for, never in a backup or an export;
--          a local change goes out on GUILD after the 5-second batch, and only first hand (GRP-02: an officer cannot
--          relay it). Who comes later asks with GASK (below).
-- Open     every client decides by itself, with the same data (GRP-04, Groups:Status): status open, not past `ends`, the
--          leader online in the last read of the roster, someone still needed and room left, and the leader's newest open
--          listing. Otherwise it shows closed for GRACE seconds (full, expired, offline, closed, replaced), then goes.
--          The leader's client also writes the status: full (nobody needed any more, or the game's group reached `size`),
--          closed/logout at the next login (never after a /reload), closed/replaced when it posts another, closed/leader.
-- GAPP     (WHISPER only, ALERT) g = listing id, k = apply | cancel (candidate -> leader; apply with r = role t|h|d,
--          c = comment, l = level) or accept | decline | full (leader -> candidate). GRP-05: an application goes only to the
--          leader's character, never on GUILD. GRP-06: the leader takes one only from a roster member of another account,
--          for its own open listing, at most APPLY_RATE per sender and MAX_APPLICANTS waiting per listing (beyond: `full`).
--          The waiting ones are saved per character (char.groups.apps), never in the Store, never synced. A candidate
--          takes an answer only from the listing's author character and only for a listing it applied to.
-- Invite   GRP-07: Groups:Accept runs in the leader's click: Compat.Group.CanInvite, room in the game's group, never
--          ConvertToRaid, then Compat.Group.Invite (C_PartyInfo.InviteUnit) [verify on Forever, also in an instance during
--          the chat lockdown]; need and have are rewritten (at most once per REWRITE_GAP seconds, merged).
-- GASK     (GUILD, NORMAL) h = 4-byte fingerprints (Hash.Fast(id .. ":" .. rev)) of the open listings the asker holds,
--          at most ASK_MAX. Each client with its own open listing that is not in `h` sends it to the asker as a WHISPER REC
--          after ANSWER_DELAY seconds. One GASK sent per ASK_EVERY; one handled per sender per ASK_HANDLE; one answer per
--          asker per ASK_ANSWER. The refresh button (#569) sends it with u = true, whatever ASK_EVERY says; it is handled
--          and answered once per CLICK_HANDLE per sender (an older client ignores `u` and keeps its limits). Asked when the Groups view opens (M9.7), or ASK_AFTER_HELLO seconds after the first HELLO
--          of a login when the notice `groups.match` is on. Nothing is sent at login.
--
-- The view (M9.7, UI/Groups.lua) reads here: the roles of the player and the one preselected, the saved filters
--          (account.settings.groupFilter = { kinds = {}, fits = true, roles = {} }) and the match of a listing. This file
--          also registers the Action Center provider `groups` (one row per waiting applicant of the own listing, urgency
--          3) and the notices `groups.applicant`, `groups.answer` and `groups.match` (off by default; at most one per
--          MATCH_EVERY seconds), both shown only while the switch `actions` is on too. The notice `groups.game` belongs to
--          Data/GameFinder.lua (M9.8, the private listing in the game's own Group Finder).
-- Switch: Features.On("groups") (Core/Features.lua), on since M9.10. Off: the set takes and sends nothing (Store), GAPP and
-- GASK are ignored, nothing is sent, no event is registered. Demo mode sends nothing.
-- Bus: GROUPS_CHANGED(id) a listing changed (nil: several); APPLICANTS_CHANGED(id) the applications of a listing changed on
-- the leader's or the candidate's client; GROUP_REQUEST_HEARD(id, name, guid) a request reached the leader (M19.10).
--
-- M18 (SPEC-22), behind the switch `groupfinder` (Groups.FinderOn). Off, everything above is M9's as it was. Always, also
-- off, a client READS the new fields: `lr`, `fx`, `ps` of a listing (the owner rule checks them), `fx` when applying,
-- and `m`, `w` of an answer. On:
-- Listing  three optional fields: lr = the leader's role (t|h|d), fx = true for Flex, ps = the playstyle (r|l|c). The
--          size comes from the activity (Groups.AutoSize: an instance's own, any other 5) or the leader picks 5, 10, 20,
--          40 or Flex (2 .. the instance's size, else 40). `need` follows on its own (Groups.NeedFor, §3.3): the roles
--          template of the size minus who is there (the leader's lr, the game's roles of the party, the role an accepted
--          player came with, the class's only role, else damage), then cut from d, h, t down to the free slots. Flex has
--          no role rules: `need` is only the split M9 clients read (Groups.FlexNeed). Keys at zero are not written, there
--          is no `meet`, the listing lasts 4 hours, the note gets the room the 384 bytes leave (Groups.NoteRoom) and a
--          close or a full writes `need` empty, so the record never outgrows the limit an M9 client applies.
-- Leader   only the game group's leader lists (SPEC-22 §5). The leader's client checks a request again (§4.3: the band from the roster, a role the class can
--          take, a free slot, the wait after its own decline) and answers by itself with GAPP decline/full and w = level |
--          role | wait. Accept and Decline carry an optional message m (MAX_ANSWER bytes) for a candidate that sent a = 1.
--          The listing closes (leader) when the game gives the lead to someone else; it is counted again at every change of
--          the game's group.
-- char.groups also holds roles[name] = { r, at, joined } (who joined from an accepted request, for the templates),
--          declined[id][name] = when the leader declined, shifts[id] = { t, h, d } the slots the leader moved.
--          The names of these tables, and `leader` of `mine`, are in the form of the files (Compat.SavedName); held, keep and plain
--          below are the only code that knows it, and every other function takes and gives the name of the roster.
-- Roles    (issue #382, SPEC-22 §4.1) a request may carry several roles: `r` stays the first (what an older leader reads),
--          the optional `rs` = every role of the request in its order ("th"); the leader's Accept answers with `r` = the
--          role it took the player as. A listing may carry `la` = the leader's other roles ("hd"): the leader counts in
--          `lr`, and moves to one of `la` when the group already holds the slots of `lr` (Groups.PlaceLeader). Older
--          clients ignore `rs`, `la` and the `r` of an answer.
local ADDON_NAME, ns = ...
ns = ns or {}
local Groups = {}
ns.Groups, ns.modules = Groups, ns.modules or {}
ns.modules.Groups = Groups

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, random, max, min = math.floor, math.random, math.max, math.min
local byte, char, concat, sort = string.byte, string.char, table.concat, table.sort

Groups.KINDS = { "dungeon", "raid", "quest", "elite", "pvp", "farm", "prof", "help", "other" }
Groups.ROLES = { "t", "h", "d" }
-- The kinds with a filter chip (owner, 2026-11-29). Listings of the other kinds show with All only.
Groups.FILTER_KINDS = { "dungeon", "raid", "quest", "pvp" }
Groups.MAX_ACT, Groups.MAX_NOTE, Groups.MAX_MEET, Groups.MAX_COMMENT = 40, 80, 40, 60
Groups.MIN_SIZE, Groups.MAX_SIZE = 2, 40
Groups.MIN_DURATION, Groups.MAX_DURATION, Groups.DURATION = 1800, 14400, 7200   -- 30 minutes, 4 hours, 2 hours (Q18)
Groups.GRACE = 600            -- seconds a closed listing still shows, and is kept after `ends` or after it closed
Groups.MAX_REV = 100
Groups.REWRITE_GAP = 10       -- seconds between two writes of have/need by the leader's client (merged)
Groups.APPLY_RATE = { 10, 60 }   -- GAPP handled per sender per window of seconds
Groups.MAX_APPLICANTS = 40    -- waiting applications per listing
Groups.MAX_MINE = 3           -- waiting applications of one candidate
Groups.DECLINE_WAIT = 600     -- seconds before applying again to a listing that declined
Groups.ASK_EVERY = 600        -- one GASK sent per this many seconds
Groups.ASK_HANDLE = 300       -- one GASK handled per sender per this many seconds
Groups.ASK_ANSWER = 60        -- one answer per asker per this many seconds
Groups.CLICK_HANDLE = 8       -- a GASK of the refresh button (u, #569): handled and answered this often per sender
Groups.ASK_MAX = 60           -- fingerprints in a GASK
Groups.ANSWER_DELAY = { 0.5, 3 }
Groups.ASK_AFTER_HELLO = { 60, 90 }
Groups.TICK = 60              -- seconds between two passes of the clean-up
Groups.KEPT = 3600            -- an answered application of the candidate is forgotten this long after its listing went
Groups.MATCH_EVERY = 300      -- seconds between two notices of a new listing that matches (SPEC-13 §6.10)
-- The roles each class can take, for the preselection and the filters (SPEC-13 §6.10).
Groups.CLASS_ROLES = {
	WARRIOR = { "t", "d" }, PALADIN = { "t", "h", "d" }, HUNTER = { "d" }, ROGUE = { "d" }, PRIEST = { "h", "d" },
	SHAMAN = { "h", "d" }, MAGE = { "d" }, WARLOCK = { "d" }, DRUID = { "t", "h", "d" }, DEATHKNIGHT = { "t", "d" },
	MONK = { "t", "h", "d" }, DEMONHUNTER = { "t", "d" }, EVOKER = { "h", "d" },
}
-- M18 (SPEC-22 §3.2-§3.6, §4, §5; the templates are SPEC-10 Q101's proposal)
Groups.SIZES = { 5, 10, 20, 40 }
Groups.TEMPLATES = {
	[5] = { t = 1, h = 1, d = 3 }, [10] = { t = 2, h = 2, d = 6 }, [20] = { t = 2, h = 4, d = 14 }, [40] = { t = 4, h = 8, d = 28 },
}
-- Issue #524 (SPEC-10 Q328): a battleground group has no tank. Only the leader's client reads this (it writes `need`);
-- the wire is the same, and a client that does not know it shows the roles of the template above.
Groups.PVP_TEMPLATES = {
	[5] = { t = 0, h = 1, d = 4 }, [10] = { t = 0, h = 2, d = 8 }, [20] = { t = 0, h = 4, d = 16 }, [40] = { t = 0, h = 8, d = 32 },
}
-- The template of a listing of `kind` and `size`, nil for a size without one (Flex).
function Groups.TemplateFor(kind, size)
	if kind == "pvp" and Groups.PVP_TEMPLATES[size] then return Groups.PVP_TEMPLATES[size] end
	return Groups.TEMPLATES[size]
end
Groups.STYLES = { "r", "l", "c" }   -- Relaxed, Learning, Competitive (SPEC-10 Q99)
Groups.FINDER_DURATION = 14400   -- an M18 listing lasts the most M9 accepts: 4 hours
Groups.MAX_ANSWER = 60           -- bytes of the message of an answer
Groups.MAX_BYTES = 384           -- the limit of a record of `groups` (Net/Store.lua), the same on every client
Groups.NOTE_KEY = 12             -- what the field `note` costs besides its text (Config.EstimateSize)
Groups.INVITE_WAIT = 300         -- seconds an accepted player who has not joined yet still holds its slot

local KIND, ROLE = {}, { t = true, h = true, d = true }
for _, k in ipairs(Groups.KINDS) do KIND[k] = true end
local INSTANCE = { dungeon = true, raid = true }
local STATUS = { open = true, full = true, closed = true }
local WHY = { leader = true, logout = true, replaced = true }
local STYLE = { r = true, l = true, c = true }
local ANSWER_WHY = { level = true, wait = true, role = true }

-- A list of roles from a string ("th") or a list ({ "t", "h" }): the valid ones, each once, in their order.
function Groups.RoleList(value)
	local out, seen = {}, {}
	local function add(r)
		if ROLE[r] and not seen[r] then
			seen[r] = true
			out[#out + 1] = r
		end
	end
	if type(value) == "string" then
		if #value <= 3 then
			for i = 1, #value do add(value:sub(i, i)) end
		end
	elseif type(value) == "table" then
		for _, r in ipairs(value) do add(r) end
	end
	return out
end

-- The roles of a list as the string that travels ("th"); nil for none.
function Groups.RoleString(list)
	local s = concat(Groups.RoleList(list))
	return s ~= "" and s or nil
end

if ns.Codec then
	ns.Codec:RegisterType("GAPP", { g = "string", k = "string" })
	ns.Codec:RegisterType("GASK", {})
end

local function compat() return ns.Compat end
local function store() return ns.Store end
local function serverTime() return compat().ServerTime() end
local function ownGUID() return compat().Player.GUID() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function between(r) return r[1] + (r[2] - r[1]) * random() end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function lower(s) return type(s) == "string" and s:lower() or "?" end

function Groups.Enabled() return ns.Features ~= nil and ns.Features.On("groups") end

-- The M18 finder (SPEC-22): the switch `groupfinder`, which needs `groups`.
function Groups.FinderOn() return ns.Features ~= nil and ns.Features.On("groupfinder") end

local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
-- Drops an incomplete UTF-8 sequence at the end of a cut text.
local function utf8Tail(s)
	local i = #s
	while i > 0 and byte(s, i) >= 128 and byte(s, i) < 192 do i = i - 1 end
	if i == 0 then return s end
	local lead = byte(s, i)
	if lead < 192 then return s end
	local need = lead >= 240 and 4 or lead >= 224 and 3 or 2
	if #s - i + 1 < need then return s:sub(1, i - 1) end
	return s
end

-- A text of a form or a comment: no control characters and no "|", one space between words, trimmed, at most `limit`
-- bytes (never cut inside a character).
function Groups.CleanText(value, limit)
	if type(value) ~= "string" then return "" end
	-- ASCII classes only: %s and %c follow the C locale, which may take a byte of a UTF-8 letter ("à" ends in 0xA0)
	value = value:gsub("[%z\1-\31\127|]", " "):gsub(" +", " "):gsub("^ ", ""):gsub(" $", "")
	if #value > limit then value = utf8Tail(value:sub(1, limit)):gsub(" $", "") end
	return value
end

-- true for a text the owner rule accepts: a string of at most `limit` bytes (at least `least`) that CleanText leaves as is.
function Groups.ValidText(value, limit, least)
	if type(value) ~= "string" or #value > limit or #value < (least or 0) then return false end
	return not value:find("[%z\1-\31\127|]") and not value:find("^ ") and not value:find(" $")
end

---------------------------------------------------------------------------------------------------------------------
-- Names, roles and filters (the view, the notices and the Action Center)
---------------------------------------------------------------------------------------------------------------------
-- What a listing is about, in the language of the client: the instance's name, or the leader's text.
function Groups.ActivityName(rec)
	if INSTANCE[rec.kind] and ns.GroupActivities then return ns.GroupActivities:Name(rec.act) end
	return tostring(rec.act)
end

-- The roles the player's class can take, in the order t, h, d; every role for a class not in the table.
function Groups.ClassRoles()
	local file = compat().Player.ClassFile()
	return Groups.CLASS_ROLES[file or ""] or Groups.ROLES
end

-- The role the player declared for the raid season. Seasons come with M10: until then there is none, and M10 replaces
-- this function (it comes first in the preselection, SPEC-13 §6.10).
function Groups.SeasonRole()
	return nil
end

-- The role preselected on a listing: the season's declaration, else the first needed role among those saved in the
-- game's Group Finder, else the role in the game's group, else the first needed one the class can take; nil when none.
function Groups.PreferredRole(rec)
	local need = rec and rec.need
	if type(need) ~= "table" then return nil end
	local function wanted(r) return r ~= nil and (need[r] or 0) > 0 end
	local season = Groups.SeasonRole()
	if wanted(season) then return season end
	local saved = compat().Player.SavedRoles()
	if saved then
		for _, r in ipairs(Groups.ROLES) do
			if saved[r] and wanted(r) then return r end
		end
	end
	local assigned = compat().Player.GroupRole()
	if wanted(assigned) then return assigned end
	for _, r in ipairs(Groups.ClassRoles()) do
		if wanted(r) then return r end
	end
	return nil
end

local function set(t)
	local out = {}
	for k, on in pairs(type(t) == "table" and t or {}) do
		if on == true then out[k] = true end
	end
	return out
end

local CHIP = {}
for _, k in ipairs(Groups.FILTER_KINDS) do CHIP[k] = true end

-- The kinds of a filter: a choice that holds a kind without a chip is All (empty), so nothing stays hidden by a chip
-- the view does not show.
local function chipKinds(t)
	local out = set(t)
	for k in pairs(out) do
		if not CHIP[k] then return {} end
	end
	return out
end

-- The roles toggled on before the player chose any (M18, SPEC-22 §7.2): the ones saved in the game's Group Finder,
-- else the class's.
function Groups.DefaultRoles()
	local saved = compat().Player.SavedRoles()
	if saved then return set(saved) end
	local out = {}
	for _, r in ipairs(Groups.ClassRoles()) do out[r] = true end
	return out
end

-- The saved filters, a copy: { kinds = { [kind] = true }, fits = bool, roles = { [role] = true } }; empty = all.
-- With the M18 finder on, until the player chose the roles (`chosen`) they are Groups.DefaultRoles().
function Groups:Filter()
	local saved = ns.Config and ns.Config:Get("account.settings.groupFilter")
	saved = type(saved) == "table" and saved or {}
	local f = { kinds = chipKinds(saved.kinds), fits = saved.fits ~= false, roles = set(saved.roles) }
	if Groups.FinderOn() then
		f.chosen = saved.chosen == true or next(f.roles) ~= nil
		if not f.chosen then f.roles = Groups.DefaultRoles() end
	end
	return f
end

function Groups:SetFilter(filter)
	if not ns.Config then return false end
	local out = { kinds = chipKinds(filter.kinds), fits = filter.fits ~= false, roles = set(filter.roles) }
	if Groups.FinderOn() then
		-- the default roles are not saved: they follow the character until the player chooses
		if filter.chosen then out.chosen = true else out.roles = {} end
	end
	return ns.Config:Set("account.settings.groupFilter", out)
end

-- Once, when the saved data is loaded: a filter saved with a kind that lost its chip is rewritten as All. Returns true
-- when it wrote. No schema step: the shape is the same, and the next load finds nothing to do.
function Groups:MigrateFilter()
	local saved = ns.Config and ns.Config:Get("account.settings.groupFilter")
	for k, on in pairs(type(saved) == "table" and type(saved.kinds) == "table" and saved.kinds or {}) do
		if on == true and not CHIP[k] then return (self:SetFilter(self:Filter())) end
	end
	return false
end

-- Whether `level` is inside the levels of a listing.
function Groups.LevelFits(rec, level)
	return level ~= nil and level >= rec.min and level <= rec.max
end

-- A listing the notice `groups.match` is about: open, of another account, of a kind of the saved filters, for the
-- player's level, and needing a role the player can take (the saved roles of the filters, among the class's). M18: a
-- free slot (any role in Flex); with every toggle off, or none chosen yet that the class has, the class's roles count; a
-- player who chose only roles the class cannot take hears of nothing (SPEC-22 §8).
function Groups:IsMatch(rec)
	if not rec or self:Status(rec) ~= "open" or store():SameAccount(ownGUID(), rec.author) then return false end
	local f = self:Filter()
	if next(f.kinds) and not f.kinds[rec.kind] then return false end
	if not Groups.LevelFits(rec, compat().Player.Level()) then return false end
	local chosen = false
	for _, r in ipairs(Groups.ClassRoles()) do
		if f.roles[r] then chosen = true end
	end
	local finder = Groups.FinderOn()
	if finder and f.chosen and next(f.roles) ~= nil then chosen = true end
	for _, r in ipairs(Groups.ClassRoles()) do
		if (not chosen or f.roles[r]) then
			if finder then
				if Groups.HasSlot(rec, r) then return true end
			elseif (rec.need[r] or 0) > 0 then return true end
		end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- The rules the Store applies (Net/Store.lua)
---------------------------------------------------------------------------------------------------------------------
local function maxLevel() return compat() and compat().Player.MaxLevel() or 60 end

local function needSum(need) return (need.t or 0) + (need.h or 0) + (need.d or 0) end

ns.Store.Define("groups", {   -- the guild group finder (M9.6): id = "<leader GUID>:<n>", one listing of a leader
	feature = "groups",                        -- Core/Features.lua: with the switch off, neither written, accepted nor sent
	maxBytes = 384,
	volatile = true,                           -- short-lived: nobody signs it, the engine only carries it (SPEC-13 GRP-03)
	firstHandOnly = true,                      -- only its leader's account sends it; an officer cannot relay it (GRP-02)
	owner = function(rec) return Groups.ValidRecord(rec) end,
	expires = function(rec, t) return Groups.Expired(rec, t) end,
})

-- The owner rule of the set `groups` (SPEC-13 §6.2): the id starts with the author's GUID, every field as above.
function Groups.ValidRecord(rec)
	if type(rec) ~= "table" or type(rec.id) ~= "string" or type(rec.author) ~= "string" then return false end
	local n = rec.id:sub(#rec.author + 1):match("^:(%d+)$")
	if rec.id:sub(1, #rec.author) ~= rec.author or not n or #n > 9 then return false end
	if type(rec.rev) ~= "number" or rec.rev > Groups.MAX_REV then return false end
	if not KIND[rec.kind] then return false end
	if INSTANCE[rec.kind] then
		if not int(rec.act, 1, ns.GroupActivities and ns.GroupActivities.MAX_MAP or 1000000) then return false end
	elseif not Groups.ValidText(rec.act, Groups.MAX_ACT, 1) then
		return false
	end
	local top = maxLevel()
	if not (int(rec.min, 1, top) and int(rec.max, 1, top) and rec.min <= rec.max) then return false end
	if not int(rec.size, Groups.MIN_SIZE, Groups.MAX_SIZE) or not int(rec.have, 1, rec.size) then return false end
	local need = rec.need
	if type(need) ~= "table" then return false end
	for k, v in pairs(need) do
		if not ROLE[k] or not int(v, 0, Groups.MAX_SIZE) then return false end
	end
	if needSum(need) > rec.size - rec.have then return false end
	if rec.note ~= nil and not Groups.ValidText(rec.note, Groups.MAX_NOTE) then return false end
	if rec.meet ~= nil and not Groups.ValidText(rec.meet, Groups.MAX_MEET) then return false end
	if not (int(rec.created, 0, 4294967295) and int(rec.ends, 0, 4294967295)) then return false end
	local length = rec.ends - rec.created
	if length < Groups.MIN_DURATION or length > Groups.MAX_DURATION then return false end
	if type(rec.time) == "number" and rec.time < rec.created then return false end
	if not STATUS[rec.status] then return false end
	if rec.status == "closed" then
		if not WHY[rec.why] then return false end
	elseif rec.why ~= nil then
		return false
	end
	-- the optional fields of M18 (SPEC-22 §3.1): read on every client, whatever the switch says
	if rec.lr ~= nil and not ROLE[rec.lr] then return false end
	if rec.fx ~= nil and rec.fx ~= true then return false end
	if rec.ps ~= nil and not STYLE[rec.ps] then return false end
	-- issue #382: the leader's other roles, 1-2 of them, none twice, not `lr`
	if rec.la ~= nil then
		if type(rec.la) ~= "string" or not ROLE[rec.lr] then return false end
		local list = Groups.RoleList(rec.la)
		if #list == 0 or #list ~= #rec.la or #list > 2 then return false end
		for _, r in ipairs(list) do if r == rec.lr then return false end end
	end
	return true
end

-- Retention: GRACE seconds after `ends`, or GRACE seconds after the write that closed it.
function Groups.Expired(rec, t)
	if type(rec) ~= "table" then return true end
	if rec.status ~= "open" then return (rec.time or 0) + Groups.GRACE < t end
	return (tonumber(rec.ends) or 0) + Groups.GRACE < t
end

---------------------------------------------------------------------------------------------------------------------
-- State of this character (char.groups): the counter of ids, the applications it holds as a leader and as a candidate
---------------------------------------------------------------------------------------------------------------------
local state
local function fresh()
	return {
		writes = {},        -- id -> server time of the last write of have/need
		pending = {},       -- id -> fields waiting for REWRITE_GAP
		timers = {},        -- id -> timer of a pending write
		applyRate = {},     -- lower-case sender -> { start, count }
		askHeard = {},      -- lower-case sender -> when its last GASK was handled
		answered = {},      -- lower-case asker -> when this client last answered it
		askedAt = nil,      -- when this client last sent a GASK
		shown = {},         -- id -> the status last announced with GROUPS_CHANGED
		loginClose = false, -- a login happened: own listings still open are closed (logout) once the guild is known
		loginAsk = false,   -- a login happened: one GASK after the first HELLO when `groups.match` is on
		matchedAt = nil,    -- when the last notice `groups.match` was posted
		stats = { posted = 0, closed = 0, applied = 0, appsHeard = 0, appsRefused = 0, answersHeard = 0, invited = 0,
			asks = 0, asksHeard = 0, asksAnswered = 0, ignored = 0, pruned = 0 },
	}
end
state = fresh()
Groups.state = state

-- char.groups = { guild, next, apps = { [id] = { [name] = { r, c, l, at, guid } } }, mine = { [id] = { r, at, state,
-- author, leader, done } } }, for the current guild (another guild empties apps and mine; `next` stays).
local function db()
	local C = ns.Config and ns.Config.db and ns.Config.db.char
	if type(C) ~= "table" then return nil end
	local g = C.groups
	if type(g) ~= "table" then g = {} C.groups = g end
	if type(g.next) ~= "number" then g.next = 0 end
	if type(g.apps) ~= "table" then g.apps = {} end
	if type(g.mine) ~= "table" then g.mine = {} end
	for _, k in ipairs({ "roles", "declined", "shifts" }) do
		if type(g[k]) ~= "table" then g[k] = {} end
	end
	local key = ns.GuildKey and ns.GuildKey:Current()
	if key and g.guild ~= key then
		g.guild, g.apps, g.mine = key, {}, {}
		g.roles, g.declined, g.shifts = {}, {}, {}
	end
	return g
end
Groups.DB = db

local function plain(key) return compat().WithoutForever(key) end

-- The entry of `name` in a table whose keys are names, in the form of the files or as it was given, and its key.
local function held(map, name)
	if type(map) ~= "table" or name == nil then return nil end
	local key = compat().SavedName(name)
	if map[key] ~= nil then return map[key], key end
	if map[name] ~= nil then return map[name], name end
	return nil
end

-- Writes the entry of `name` (nil: takes it away) and leaves one form of the name.
local function keep(map, name, entry)
	map[name] = nil
	map[compat().SavedName(name)] = entry   -- after it: the two are one key with realms, and for a name that is not sure
end

-- Who was accepted, for the summary of the page: { [name as the roster writes it] = entry }.
function Groups:Accepted()
	local out, g = {}, db()
	for key, entry in pairs(g and g.roles or {}) do out[plain(key)] = entry end
	return out
end

local function ready()
	return Groups.Enabled() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil and ownGUID() ~= nil
end

local function send(dist, msg, opts)
	if not Groups.Enabled() or demo() or not ns.Transport then return nil, "off" end
	return ns.Transport:Send(dist, msg, opts)
end

local function gapp(target, id, k, extra)
	local msg = { t = "GAPP", g = id, k = k }
	for key, v in pairs(extra or {}) do msg[key] = v end
	return send("WHISPER", msg, { target = target, key = "GAPP|" .. k .. "|" .. id .. "|" .. lower(target) })
end

---------------------------------------------------------------------------------------------------------------------
-- Open or closed (GRP-04)
---------------------------------------------------------------------------------------------------------------------
local function leaderOnline(author)
	if author == ownGUID() then return true end
	local member = store():MemberByGUID(author)
	return member ~= nil and member.online == true
end

-- true when `rec` is the newest open listing of its leader (by `created`, then by id).
local function newestOpen(rec, t)
	for id, other in pairs(store():Records("groups")) do
		if id ~= rec.id and type(other) == "table" and other.author == rec.author and other.status == "open"
			and (tonumber(other.ends) or 0) > t then
			local oc, rc = tonumber(other.created) or 0, tonumber(rec.created) or 0
			if oc > rc or (oc == rc and tostring(id) > tostring(rec.id)) then return false end
		end
	end
	return true
end

-- "open", or why it shows closed: "full", "expired", "offline" (the leader left the game or the guild), "replaced",
-- "closed". The same answer on every client that holds the same record and the same roster.
function Groups:Status(rec, t)
	if type(rec) ~= "table" then return "closed" end
	t = t or serverTime()
	if rec.status == "full" then return "full" end
	if rec.status == "closed" then
		if rec.why == "replaced" then return "replaced" end
		if rec.why == "logout" then return "offline" end
		return "closed"
	end
	if t >= (tonumber(rec.ends) or 0) then return "expired" end
	if type(rec.need) ~= "table" or needSum(rec.need) <= 0 or rec.have >= rec.size then return "full" end
	if not leaderOnline(rec.author) then return "offline" end
	if not newestOpen(rec, t) then return "replaced" end
	return "open"
end

function Groups:IsOpen(rec, t) return self:Status(rec, t) == "open" end

-- Taken off by the leader (Delist, or the lead given away): it leaves every list at once (issue #548). The record
-- stays for GRACE, so the close reaches who has not heard it yet.
function Groups.Delisted(rec)
	return type(rec) == "table" and rec.status == "closed" and rec.why == "leader"
end

-- The listings held, newest first: { rec, status } (status as Groups:Status). Empty while the switch is off.
-- Delisted ones only with `all`.
function Groups:List(all)
	local out = {}
	if not Groups.Enabled() then return out end
	local t = serverTime()
	for _, rec in pairs(store():Records("groups")) do
		if type(rec) == "table" and not Groups.Expired(rec, t) and (all or not Groups.Delisted(rec)) then
			out[#out + 1] = { rec = rec, status = self:Status(rec, t) }
		end
	end
	sort(out, function(a, b)
		local ca, cb = tonumber(a.rec.created) or 0, tonumber(b.rec.created) or 0
		if ca ~= cb then return ca > cb end
		return tostring(a.rec.id) < tostring(b.rec.id)
	end)
	return out
end

function Groups:Get(id)
	if not Groups.Enabled() then return nil end
	return store():Get("groups", id)
end

-- The fingerprint of a listing version: 4 bytes of Hash.Fast(id .. ":" .. rev).
function Groups.Fingerprint(rec)
	local h = ns.Hash.Fast(tostring(rec.id) .. ":" .. tostring(rec.rev)) % 4294967296
	local out = {}
	for i = 4, 1, -1 do
		out[i] = char(h % 256)
		h = floor(h / 256)
	end
	return concat(out)
end

---------------------------------------------------------------------------------------------------------------------
-- M18: the size, the roles templates, who is there (SPEC-22 §3.2-§3.6)
---------------------------------------------------------------------------------------------------------------------
-- The levels of an activity: an instance's own (its top never past the game's highest level), else 1 .. the highest.
function Groups.Band(kind, act)
	local top = maxLevel()
	if INSTANCE[kind] then
		local row = ns.GroupActivities and ns.GroupActivities:Get(act)
		if not row then return nil end
		return row.min, min(row.max, top)
	end
	return 1, top
end

-- The levels a leader may ask for: the band, a dungeon's top raised to DUNGEON_TOP (issue #549; a new listing still
-- starts with the band). Raids keep their band. nil like Band.
Groups.DUNGEON_TOP = 60
function Groups.Limits(kind, act)
	local lo, hi = Groups.Band(kind, act)
	if lo and kind == "dungeon" then hi = max(hi, min(Groups.DUNGEON_TOP, maxLevel())) end
	return lo, hi
end

-- The highest creature level that gives a character of `level` no experience (0: none). For the player's own level the
-- game says it (Compat.Player.TrivialRange); for any other level, which the game cannot be asked about, the rule of the
-- 1-60 game [verify on Forever, SPEC-10 Q266].
function Groups.GrayLevel(level)
	local P = compat().Player
	local range = level == P.Level() and P.TrivialRange() or nil
	if range then return max(0, level - range - 1) end
	if level <= 5 then return 0 end
	if level <= 39 then return level - 5 - floor(level / 10) end
	if level <= 59 then return level - 1 - floor(level / 5) end
	return level - 9
end

-- Whether a character of `level` gets no experience in the dungeon `act`: even its highest creatures, taken as the top
-- of its band, are grey. Dungeons only: a raid is run at the top level.
function Groups.NoXP(kind, act, level)
	if kind ~= "dungeon" or not level then return false end
	local row = ns.GroupActivities and ns.GroupActivities:Get(act)
	return row ~= nil and Groups.GrayLevel(level) >= row.max
end

-- The lowest level that gets no experience in the dungeon `act`, or nil when no level of the game is that high.
function Groups.NoXPFrom(kind, act)
	for level = 1, maxLevel() do
		if Groups.NoXP(kind, act, level) then return level end
	end
	return nil
end

-- The size a listing gets on its own, the largest the leader may pick, and true when that size has no roles template
-- (then the listing is Flex): an instance's own size (the table's, corrected by the game, SPEC-13 §6.4), any other 5.
-- nil for an instance the table does not know.
function Groups.AutoSize(kind, act)
	if INSTANCE[kind] then
		local row = ns.GroupActivities and ns.GroupActivities:Get(act)
		if not row or row.kind ~= kind then return nil end
		return row.size, row.size, Groups.TEMPLATES[row.size] == nil
	end
	return 5, Groups.MAX_SIZE, false
end

-- Whether the leader may list `kind`/`act` with this size: an instance its own size, or Flex up to it; any other
-- activity 5, 10, 20, 40, or Flex from 2 to 40.
function Groups.SizeAllowed(kind, act, size, fx)
	local auto, top, onlyFlex = Groups.AutoSize(kind, act)
	if not auto then return false end
	if fx then return int(size, Groups.MIN_SIZE, top) end
	if onlyFlex then return false end
	if INSTANCE[kind] then return size == auto end
	return Groups.TEMPLATES[size] ~= nil
end

-- A size an M18 client shows as Flex: a listing with fx, or one of M9 with a size that has no template (3, 15...).
function Groups.IsFlex(rec)
	return type(rec) == "table" and (rec.fx == true or Groups.TEMPLATES[rec.size] == nil)
end

-- `need` without its keys at zero (an M9 client reads need[r] or 0), so a listing costs fewer bytes.
local function compact(need)
	local out = {}
	for _, r in ipairs(Groups.ROLES) do
		if (need[r] or 0) > 0 then out[r] = need[r] end
	end
	return out
end
Groups.Compact = compact

-- The split of the free slots of a Flex listing among the roles, for the M9 clients that read only `need` (§3.4).
function Groups.FlexNeed(free)
	free = max(0, free or 0)
	local t, h = floor(free / 3), floor((free + 1) / 3)
	return { t = t, h = h, d = free - t - h }
end

-- §3.3: the template of a fixed size, plus the slots the leader moved (`shift`, summing to 0), less who is there
-- (`present` = { t, h, d }), never below 0; then lowered from d, h and t until the sum is the free slots. Returns need
-- (every key) and have.
function Groups.NeedFor(size, present, shift, kind)
	local tpl = Groups.TemplateFor(kind, size)
	local have = (present.t or 0) + (present.h or 0) + (present.d or 0)
	local free = max(0, size - have)
	local need = {}
	for _, r in ipairs(Groups.ROLES) do
		need[r] = max(0, (tpl and tpl[r] or 0) + (shift and shift[r] or 0) - (present[r] or 0))
	end
	local sum = needSum(need)
	for _, r in ipairs({ "d", "h", "t" }) do
		local cut = min(need[r], sum - free)
		if cut > 0 then need[r], sum = need[r] - cut, sum - cut end
	end
	return need, have
end

-- The name a member of the game's group has in the roster (the key of char.groups.roles and of the applications).
local function rosterName(m)
	local entry = m.guid and store():MemberByGUID(m.guid)
	return entry and entry.name or m.name
end

-- Who is in the leader's group, by role: the leader (`lr`), every other member with the role the game assigned, else the
-- role it came with from an accepted request, else its class's only role, else damage; plus the players accepted who
-- have not joined yet, for INVITE_WAIT seconds. Forgets who left. Returns { t, h, d }.
function Groups:Present(lr)
	local present = { t = 0, h = 0, d = 0 }
	present[ROLE[lr] and lr or "d"] = 1
	local g = db()
	local roles = g and g.roles or {}
	local seen = {}
	local G = compat().Group
	for _, m in ipairs(G.Roles and G.Roles() or {}) do
		local name = rosterName(m)
		local kept, key = held(roles, name)
		if kept then kept.joined, seen[key] = true, true end
		local class = m.classFile and Groups.CLASS_ROLES[m.classFile]
		local r = m.role or (kept and kept.r) or (class and #class == 1 and class[1]) or "d"
		present[r] = present[r] + 1
	end
	local t = serverTime()
	for name, kept in pairs(roles) do
		if not seen[name] then
			if type(kept) ~= "table" or kept.joined or not ROLE[kept.r] or t - (tonumber(kept.at) or 0) > Groups.INVITE_WAIT then
				roles[name] = nil
			else
				present[kept.r] = present[kept.r] + 1
			end
		end
	end
	return present
end

-- Issue #382: a leader who takes several roles (`lr`, then `la`) counts in `lr`, unless the others already hold every
-- slot of `lr` (the template of `size` plus `shift`) and one of `la` still has a free one: then the leader moves there.
-- Changes and returns `present`.
function Groups.PlaceLeader(present, lr, la, size, shift, kind)
	local tpl = Groups.TemplateFor(kind, size)
	if not (tpl and ROLE[lr]) then return present end
	local function slots(r) return (tpl[r] or 0) + (shift and shift[r] or 0) end
	if (present[lr] or 0) <= slots(lr) then return present end
	for _, r in ipairs(Groups.RoleList(la)) do
		if r ~= lr and (present[r] or 0) < slots(r) then
			present[lr], present[r] = present[lr] - 1, (present[r] or 0) + 1
			return present
		end
	end
	return present
end

-- Counts an own M18 listing again (a listing with `lr`): have and need from who is there; Flex the split of §3.4.
local function recount(id, fields)
	if not ROLE[fields.lr] then return fields end
	local present = Groups:Present(fields.lr)
	local g = db()
	if fields.la and not fields.fx then Groups.PlaceLeader(present, fields.lr, fields.la, fields.size, g and g.shifts[id], fields.kind) end
	local need, have = Groups.NeedFor(fields.size, present, not fields.fx and g and g.shifts[id] or nil, fields.kind)
	fields.have = max(1, min(have, fields.size))
	if fields.fx then need = Groups.FlexNeed(fields.size - fields.have) end
	fields.need = compact(need)
	return fields
end

-- The characters the note of `fields` may have (§3.6): what the limit leaves once the record is measured with every key of
-- `need`, so the rewrites of an open listing never outgrow it (a close or a full writes `need` empty). 0 .. MAX_NOTE.
local function noteRoom(fields, id, author)
	local probe = store().Copy(fields)
	probe.note, probe.why, probe.status = nil, nil, "open"
	probe.need = { t = 1, h = 1, d = 1 }
	probe.id, probe.author, probe.rev, probe.time = id, author, 1, 0
	local room = Groups.MAX_BYTES - ns.Config.EstimateSize(probe) - Groups.NOTE_KEY
	return max(0, min(Groups.MAX_NOTE, room))
end

---------------------------------------------------------------------------------------------------------------------
-- The leader
---------------------------------------------------------------------------------------------------------------------
local function own(id)
	local rec = store():Get("groups", id)
	if not rec or rec.author ~= ownGUID() then return nil end
	return rec
end

local function fieldsOf(rec)
	local f = store().Copy(rec)
	f.id, f.author, f.rev, f.time = nil, nil, nil, nil
	return f
end

local function cancelPending(id)
	local timer = state.timers[id]
	if timer and timer.Cancel then timer:Cancel() end
	state.timers[id], state.pending[id] = nil, nil
end

-- Writes the fields of listing `id` now. Returns the record, or nil and a reason.
local function write(id, fields)
	cancelPending(id)
	local rec, why = store():Put("groups", id, fields)
	if not rec then return nil, why end
	state.writes[id] = serverTime()
	emit("GROUPS_CHANGED", id)
	return rec
end

-- The fields as they will be written: the pending ones, else the record's.
local function current(id)
	if state.pending[id] then return state.pending[id] end
	local rec = own(id)
	return rec and fieldsOf(rec) or nil
end

-- Own listing `id` as the leader sees it: the record with what still waits for REWRITE_GAP (an accepted player holds its
-- slot at once, SPEC-22 §7.7), or the record itself. nil for a listing of someone else.
function Groups:Pending(id)
	local rec = Groups.Enabled() and own(id) or nil
	if not (rec and state.pending[id]) then return rec end
	local out = store().Copy(state.pending[id])
	out.id, out.author, out.rev, out.time = id, rec.author, rec.rev, rec.time
	return out
end

-- A write of have/need/texts: at most one per REWRITE_GAP seconds; a change inside the gap waits and merges.
local function rewrite(id, fields)
	local last = state.writes[id]
	local t = serverTime()
	if last and t - last < Groups.REWRITE_GAP then
		state.pending[id] = fields
		if not state.timers[id] then
			state.timers[id] = compat().NewTimer(Groups.REWRITE_GAP - (t - last) + 0.05, function()
				state.timers[id] = nil
				local waiting = state.pending[id]
				state.pending[id] = nil
				if waiting and own(id) then write(id, waiting) end
			end)
		end
		return true
	end
	return write(id, fields)
end

-- The applications of one own listing: { [name] = { r, c, l, at, guid } }.
local function appsOf(id, create)
	local g = db()
	if not g then return nil end
	local apps = g.apps[id]
	if not apps and create then apps = {} g.apps[id] = apps end
	return apps
end

-- Tells every waiting candidate of `id` that the listing closed, and forgets them.
local function closeApps(id, tell)
	local g = db()
	local apps = g and g.apps[id]
	if not apps then return end
	if tell then for key in pairs(apps) do gapp(plain(key), id, "full") end end
	g.apps[id] = nil
	emit("APPLICANTS_CHANGED", id)
end

-- Closes own listing `id`: why = "leader" (the button), "replaced" or "logout". The waiting candidates hear `full`, except
-- at a logout (they see the leader offline by themselves).
function Groups:Close(id, why)
	if not ready() then return false, "off" end
	why = WHY[why] and why or "leader"
	local fields = current(id)
	if not fields then return false, "missing" end
	if fields.status ~= "open" then return false, "status" end
	fields.status, fields.why = "closed", why
	if Groups.FinderOn() then fields.need = {} end   -- SPEC-22 §3.6: the close never outgrows the limit
	local rec, err = write(id, fields)
	if not rec then return false, err end
	state.stats.closed = state.stats.closed + 1
	closeApps(id, why ~= "logout")
	return rec
end

-- The listing is full (nobody needed any more, or the game's group reached its size): status full, the others hear it.
local function markFull(id, fields)
	fields.status, fields.why = "full", nil
	if Groups.FinderOn() then fields.need = {} end
	local rec = write(id, fields)
	closeApps(id, true)
	return rec
end

local function highestOwn(me)
	local highest = 0
	for id in pairs(store():Records("groups")) do
		if type(id) == "string" and id:sub(1, #me + 1) == me .. ":" then
			local n = tonumber(id:sub(#me + 2))
			if n and n > highest then highest = n end
		end
	end
	return highest
end

local postFinder   -- below: the M18 post

-- Posts a listing. spec = { kind, act, min, max, size, need = { t, h, d }, have, note, meet, duration }. The leader's
-- older open listing closes (replaced). Returns the record, or false and a reason ("off", "kind", "act", "level", "size",
-- "need", "have", "duration", or a Store reason). With the switch `groupfinder` on, the M18 post of SPEC-22 instead
-- (postFinder: spec = { kind, act, role, leads, size, fx, min, max, note, ps }, plus "leader", "role", "style").
function Groups:Post(spec)
	if not ready() then return false, "off" end
	if Groups.FinderOn() then return postFinder(self, spec) end
	if type(spec) ~= "table" or not KIND[spec.kind] then return false, "kind" end
	local t = serverTime()
	local f = { kind = spec.kind, status = "open" }
	local row
	if INSTANCE[spec.kind] then
		row = ns.GroupActivities and ns.GroupActivities:Get(spec.act)
		if not row or row.kind ~= spec.kind then return false, "act" end
		f.act = spec.act
	else
		local act = Groups.CleanText(spec.act, Groups.MAX_ACT)
		if act == "" and spec.kind == "help" then
			local _, zone = compat().Call("GetRealZoneText")
			act = Groups.CleanText(zone, Groups.MAX_ACT)
		end
		if act == "" then return false, "act" end
		f.act = act
	end
	local top = maxLevel()
	f.min = spec.min or (row and row.min) or 1
	f.max = spec.max or (row and min(row.max, top)) or top
	if not (int(f.min, 1, top) and int(f.max, 1, top) and f.min <= f.max) then return false, "level" end
	f.size = spec.size or (row and row.size) or 5
	if not int(f.size, Groups.MIN_SIZE, row and row.size or Groups.MAX_SIZE) then return false, "size" end
	f.have = spec.have or max(1, compat().Group.Size())
	if not int(f.have, 1, f.size - 1) then return false, "have" end
	local need = type(spec.need) == "table" and spec.need or {}
	f.need = {}
	for _, r in ipairs(Groups.ROLES) do
		local v = need[r] or 0
		if not int(v, 0, Groups.MAX_SIZE) then return false, "need" end
		f.need[r] = v
	end
	local sum = needSum(f.need)
	if sum < 1 or sum > f.size - f.have then return false, "need" end
	local note, meet = Groups.CleanText(spec.note, Groups.MAX_NOTE), Groups.CleanText(spec.meet, Groups.MAX_MEET)
	f.note = note ~= "" and note or nil
	f.meet = meet ~= "" and meet or nil
	local duration = spec.duration or Groups.DURATION
	if not int(duration, Groups.MIN_DURATION, Groups.MAX_DURATION) then return false, "duration" end
	f.created, f.ends = t, t + duration
	return self:Publish(f)
end

-- The id the next own listing gets.
local function nextId(me)
	local g = db()
	local n = max(g and g.next or 0, highestOwn(me)) + 1
	return me .. ":" .. n, n
end

-- Writes a new own listing: the older open one closes first (one open listing per character, replaced).
function Groups:Publish(f)
	local me, t = ownGUID(), serverTime()
	for id, rec in pairs(store():Records("groups")) do
		if type(rec) == "table" and rec.author == me and rec.status == "open" and not Groups.Expired(rec, t) then
			self:Close(id, "replaced")
		end
	end
	local g = db()
	local id, n = nextId(me)
	local rec, why = write(id, f)
	if not rec then return false, why end
	if g then g.next = n end
	state.stats.posted = state.stats.posted + 1
	return rec
end

-- The fields of an M18 listing from the form (SPEC-22 §3, §7.6): spec = { kind, act, role, size, fx, min, max, note,
-- ps }. size nil = the automatic one; min and max default to the activity's band and stay inside Groups.Limits; need and
-- have follow from who is there.
-- Returns the fields, or nil and a reason ("kind", "act", "level", "role", "size", "style", "have").
local function finderFields(spec, id)
	if type(spec) ~= "table" or not KIND[spec.kind] then return nil, "kind" end
	local f = { kind = spec.kind, status = "open" }
	if INSTANCE[spec.kind] then
		local row = ns.GroupActivities and ns.GroupActivities:Get(spec.act)
		if not row or row.kind ~= spec.kind then return nil, "act" end
		f.act = spec.act
	else
		local act = Groups.CleanText(spec.act, Groups.MAX_ACT)
		if act == "" and spec.kind == "help" then
			local _, zone = compat().Call("GetRealZoneText")
			act = Groups.CleanText(zone, Groups.MAX_ACT)
		end
		if act == "" then return nil, "act" end
		f.act = act
	end
	local lo, hi = Groups.Band(f.kind, f.act)
	local _, most = Groups.Limits(f.kind, f.act)
	f.min, f.max = spec.min or lo, spec.max or hi
	if not (int(f.min, lo, most) and int(f.max, lo, most) and f.min <= f.max) then return nil, "level" end
	local can = false
	for _, r in ipairs(Groups.ClassRoles()) do if r == spec.role then can = true end end
	if not (ROLE[spec.role] and can) then return nil, "role" end
	f.lr = spec.role
	-- issue #382: the leader's other roles, those the class takes
	local others = {}
	for _, r in ipairs(Groups.RoleList(spec.roles)) do
		if r ~= spec.role and Groups.CanTake(compat().Player.ClassFile(), r) then others[#others + 1] = r end
	end
	f.la = Groups.RoleString(others)
	local auto, _, onlyFlex = Groups.AutoSize(f.kind, f.act)
	local fx = spec.fx == true or onlyFlex
	f.size = spec.size or auto
	if not Groups.SizeAllowed(f.kind, f.act, f.size, fx) then return nil, "size" end
	f.fx = fx or nil
	if spec.ps ~= nil and spec.ps ~= "" and not STYLE[spec.ps] then return nil, "style" end
	f.ps = STYLE[spec.ps] and spec.ps or nil
	recount(id, f)
	if f.have >= f.size then return nil, "have" end
	local t = serverTime()
	f.created, f.ends = t, t + Groups.FINDER_DURATION
	local note = Groups.CleanText(spec.note, noteRoom(f, id, ownGUID()))
	f.note = note ~= "" and note or nil
	return f
end

-- §3.6: how many characters the note of this form may have (0 when the form is not valid yet).
function Groups.NoteRoom(spec)
	local me = ownGUID()
	if not me then return 0 end
	local s = {}
	for k, v in pairs(type(spec) == "table" and spec or {}) do s[k] = v end
	s.note = nil
	local id = nextId(me)
	local f = finderFields(s, id)
	return f and noteRoom(f, id, me) or 0
end

-- SPEC-22: the M18 post. A player in a game group who does not lead cannot list ("leader").
postFinder = function(self, spec)
	if not compat().Group.Leads() then return false, "leader" end
	local id = nextId(ownGUID())
	local f, why = finderFields(spec, id)
	if not f then return false, why end
	local rec, err = self:Publish(f)
	if not rec then return false, err end
	local g = db()
	if g then
		g.shifts[rec.id] = nil
	end
	return rec
end

-- The leader changes its open listing: need, have, min, max, note, meet. Returns true (written, or merged into the write
-- that waits for REWRITE_GAP), or false and a reason.
function Groups:Update(id, changes)
	if not ready() then return false, "off" end
	local fields = current(id)
	if not fields then return false, "missing" end
	if fields.status ~= "open" then return false, "status" end
	local rec = own(id)
	if rec.rev >= Groups.MAX_REV - 1 then return false, "rev" end   -- the last revision is kept for closing
	changes = type(changes) == "table" and changes or {}
	if Groups.FinderOn() and ROLE[fields.lr] then return self:UpdateFinder(id, rec, fields, changes) end
	if changes.need ~= nil then
		if type(changes.need) ~= "table" then return false, "need" end
		local need = {}
		for _, r in ipairs(Groups.ROLES) do need[r] = changes.need[r] or 0 end
		fields.need = need
	end
	for _, key in ipairs({ "have", "min", "max" }) do
		if changes[key] ~= nil then fields[key] = changes[key] end
	end
	if changes.note ~= nil then
		local v = Groups.CleanText(changes.note, Groups.MAX_NOTE)
		fields.note = v ~= "" and v or nil
	end
	if changes.meet ~= nil then
		local v = Groups.CleanText(changes.meet, Groups.MAX_MEET)
		fields.meet = v ~= "" and v or nil
	end
	local check = store().Copy(fields)
	check.id, check.author, check.rev, check.time = id, rec.author, rec.rev + 1, serverTime()
	if not Groups.ValidRecord(check) then return false, "invalid" end
	if needSum(fields.need) == 0 or fields.have >= fields.size then
		markFull(id, fields)
		return true
	end
	return rewrite(id, fields) and true or false
end

-- SPEC-22 §3.8, *Edit* of an own M18 listing: changes = { size, fx, lr, ps, min, max, note, need }. A new size or Flex
-- drops the slots the leader moved; `need` (fixed sizes only) moves slots between roles, its sum the free slots; the
-- levels stay inside Groups.Limits; have and need are counted again. Returns true, or false and a reason ("size",
-- "role", "style", "level", "need", "invalid").
function Groups:UpdateFinder(id, rec, fields, changes)
	local g = db()
	if changes.size ~= nil or changes.fx ~= nil then
		local size = changes.size or fields.size
		local fx = changes.fx
		if fx == nil then fx = fields.fx == true end
		if not Groups.SizeAllowed(fields.kind, fields.act, size, fx) then return false, "size" end
		if size ~= fields.size or (fx == true) ~= (fields.fx == true) then
			fields.size, fields.fx = size, fx or nil
			if g then g.shifts[id] = nil end
		end
	end
	if changes.lr ~= nil then
		if not ROLE[changes.lr] then return false, "role" end
		fields.lr = changes.lr
	end
	if changes.la ~= nil or changes.lr ~= nil then
		-- issue #382: the leader's other roles (false: none); never `lr` itself
		local others = {}
		local la = changes.la
		if la == nil then la = fields.la end
		for _, r in ipairs(Groups.RoleList(la or nil)) do
			if r ~= fields.lr then others[#others + 1] = r end
		end
		fields.la = Groups.RoleString(others)
	end
	if changes.ps ~= nil then
		if changes.ps ~= false and changes.ps ~= "" and not STYLE[changes.ps] then return false, "style" end
		fields.ps = STYLE[changes.ps] and changes.ps or nil
	end
	if changes.min ~= nil or changes.max ~= nil then
		local lo, hi = Groups.Limits(fields.kind, fields.act)
		local a, b = changes.min or fields.min, changes.max or fields.max
		if not (lo and int(a, lo, hi) and int(b, lo, hi) and a <= b) then return false, "level" end
		fields.min, fields.max = a, b
	end
	recount(id, fields)
	if changes.need ~= nil then
		-- moving slots: the wish becomes the shift from the template, so a change of the game's group keeps it
		local want = changes.need
		if fields.fx or type(want) ~= "table" then return false, "need" end
		local present = self:Present(fields.lr)
		local tpl, shift, sum = Groups.TemplateFor(fields.kind, fields.size), {}, 0
		for _, r in ipairs(Groups.ROLES) do
			local v = want[r] or 0
			if not int(v, 0, Groups.MAX_SIZE) then return false, "need" end
			shift[r], sum = v + present[r] - tpl[r], sum + v
		end
		if sum ~= fields.size - fields.have then return false, "need" end
		if g then g.shifts[id] = shift end
		recount(id, fields)
	end
	if changes.note ~= nil then
		local v = Groups.CleanText(changes.note, noteRoom(fields, id, rec.author))
		fields.note = v ~= "" and v or nil
	elseif fields.note and #fields.note > noteRoom(fields, id, rec.author) then
		fields.note = Groups.CleanText(fields.note, noteRoom(fields, id, rec.author))
		if fields.note == "" then fields.note = nil end
	end
	local check = store().Copy(fields)
	check.id, check.author, check.rev, check.time = id, rec.author, rec.rev + 1, serverTime()
	if not Groups.ValidRecord(check) then return false, "invalid" end
	if needSum(fields.need) == 0 or fields.have >= fields.size then
		markFull(id, fields)
		return true
	end
	return rewrite(id, fields) and true or false
end

-- The applications waiting for own listing `id`: a list of { name, r, rs (every role asked, a list), c, l, at, guid },
-- oldest first.
function Groups:Applicants(id)
	local out = {}
	if not Groups.Enabled() then return out end
	for key, a in pairs(appsOf(id) or {}) do
		local rs = Groups.RoleList(a.rs)
		if #rs == 0 then rs = { a.r } end
		out[#out + 1] = { name = plain(key), r = a.r, rs = rs, c = a.c, l = a.l, at = a.at, guid = a.guid }
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.name < b.name
	end)
	return out
end

-- The message of an answer to `app` (SPEC-22 §4.1, §4.2): only with the switch on and for a candidate that reads it (a = 1).
-- `role`: the role an accept took a request of several roles as (issue #382).
local function answerExtra(app, message, role)
	if not (Groups.FinderOn() and app and app.a) then return nil end
	local m = Groups.CleanText(message, Groups.MAX_ANSWER)
	local out = {}
	if m ~= "" then out.m = m end
	if role and app.rs then out.r = role end
	return next(out) and out or nil
end

-- The role to take request `app` as (issue #382): `wanted` when the request asked it and it has a free slot, else the
-- first role of the request with one, else its first role.
function Groups.AcceptRole(rec, app, wanted)
	local roles = Groups.RoleList(app.rs)
	if #roles == 0 then roles = { app.r } end
	local fits = {}
	for _, r in ipairs(roles) do
		if not rec or Groups.HasSlot(rec, r) then fits[#fits + 1] = r end
	end
	for _, r in ipairs(fits) do if r == wanted then return r end end
	return fits[1] or roles[1]
end

-- Whether the leader may write a message to this applicant (its Accord reads it, SPEC-22 §4.2).
function Groups:CanMessage(id, name)
	local app = held(appsOf(id), name)
	return Groups.FinderOn() and app ~= nil and app.a == true
end

-- GRP-07: the leader's click on Accept. Checks that the player may invite and that the group has room (never converts a
-- party to a raid: "raid"), invites through Compat, then rewrites need and have and answers the candidate. Returns true,
-- or false and a reason ("off", "missing", "status", "applicant", "leader", "full", "raid", "invite", "blocked"). M18: `message`
-- goes with the answer (answerExtra), the role the player came with is kept for the templates and the listing is
-- counted again (SPEC-22 §4.5). `role` (issue #382): the role chosen among those of a request of several roles.
function Groups:Accept(id, name, message, role)
	if not ready() then return false, "off" end
	local fields = current(id)
	if not fields then return false, "missing" end
	if fields.status ~= "open" or self:Status(own(id)) ~= "open" then return false, "status" end
	local apps = appsOf(id)
	local app = held(apps, name)
	if not app then return false, "applicant" end
	local G = compat().Group
	if not G.CanInvite() then return false, "leader" end
	local size = G.Size()
	if size >= fields.size then return false, "full" end
	if size >= 5 and fields.size > 5 and not G.InRaid() then return false, "raid" end
	-- issue #455: a call the game refused (Compat.Protected, ADDON_ACTION_BLOCKED / _FORBIDDEN) sent no invitation, so
	-- the candidate never hears "accept" for it
	local invited, call = G.Invite(name)
	if not invited then return false, call == compat().RESTRICTED and "blocked" or "invite" end
	state.stats.invited = state.stats.invited + 1
	keep(apps, name, nil)
	local taken = Groups.AcceptRole(fields, app, role)
	gapp(name, id, "accept", answerExtra(app, message, taken))
	local g = db()
	if Groups.FinderOn() and ROLE[fields.lr] and g then
		keep(g.roles, name, { r = taken, at = serverTime() })
		recount(id, fields)
	else
		if (fields.need[taken] or 0) > 0 then fields.need[taken] = fields.need[taken] - 1 end
		fields.have = min(fields.have + 1, fields.size)
	end
	if needSum(fields.need) == 0 or fields.have >= fields.size then
		markFull(id, fields)
	else
		rewrite(id, fields)
		emit("APPLICANTS_CHANGED", id)
	end
	return true
end

-- The leader declines an application: the candidate hears it, the application goes. M18: with `message`, and the leader
-- counts the wait of DECLINE_WAIT too (char.groups.declined, SPEC-22 §4.4).
function Groups:Decline(id, name, message)
	if not ready() then return false, "off" end
	local apps = appsOf(id)
	local app = held(apps, name)
	if not app then return false, "applicant" end
	keep(apps, name, nil)
	gapp(name, id, "decline", answerExtra(app, message))
	local g = db()
	if Groups.FinderOn() and g then
		g.declined[id] = g.declined[id] or {}
		keep(g.declined[id], name, serverTime())
	end
	emit("APPLICANTS_CHANGED", id)
	return true
end

-- Counts own M18 listing `id` again (SPEC-22 §3.3) and writes it when have or need changed (at most once per
-- REWRITE_GAP). Returns true when it wrote or merged.
function Groups:Recount(id)
	local fields = current(id)
	if not (fields and fields.status == "open" and ROLE[fields.lr]) then return false end
	local function key(f)
		local n = f.need or {}
		return ("%d:%d:%d:%d"):format(f.have or 0, n.t or 0, n.h or 0, n.d or 0)
	end
	local before = key(fields)
	recount(id, fields)
	if key(fields) == before then return false end
	if needSum(fields.need) == 0 or fields.have >= fields.size then
		markFull(id, fields)
		return true
	end
	return rewrite(id, fields) and true or false
end

-- The game's group changed: an own open listing whose group reached its size is full. M18: a listing whose leader no
-- longer leads the game's group closes (leader, SPEC-22 §3.8); the others are counted again.
function Groups:OnGroupRoster()
	if not ready() then return end
	local size = compat().Group.Size()
	local me = ownGUID()
	local finder = Groups.FinderOn()
	local leads = not finder or compat().Group.Leads()
	for id, rec in pairs(store():Records("groups")) do
		if type(rec) == "table" and rec.author == me and rec.status == "open" then
			if not leads then
				if self:Close(id, "leader") then self:NoticeLeader(id) end
			elseif size >= rec.size then
				markFull(id, current(id) or fieldsOf(rec))
			elseif finder and ROLE[rec.lr] then
				self:Recount(id)
			end
		end
	end
end

-- At a login (not a /reload), once the guild is known: own listings still open are closed (logout), so who comes later
-- reads them closed (§6.3). Never in demo mode: the demo's own listing is invented and stays open, and the close waits
-- for the real guild (a player without a guild who enters the demo).
function Groups:CloseOnLogin()
	if not state.loginClose or not ready() or demo() then return 0 end
	state.loginClose = false
	local me, t, n = ownGUID(), serverTime(), 0
	for id, rec in pairs(store():Records("groups")) do
		if type(rec) == "table" and rec.author == me and rec.status == "open" and (tonumber(rec.ends) or 0) > t then
			if self:Close(id, "logout") then n = n + 1 end
		end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- The candidate
---------------------------------------------------------------------------------------------------------------------
local function waitingMine(g, except)
	local n = 0
	for id, m in pairs(g.mine) do
		if id ~= except and m.state == "waiting" then n = n + 1 end
	end
	return n
end

-- How many applications of this character wait for an answer (at most MAX_MINE).
function Groups:Waiting()
	if not Groups.Enabled() then return 0 end
	local g = db()
	return g and waitingMine(g) or 0
end

-- A free slot for `role` in a listing: Flex any role while there is room (SPEC-22 §3.4), else need[role] > 0.
function Groups.HasSlot(rec, role)
	if not ROLE[role] or type(rec) ~= "table" or type(rec.need) ~= "table" then return false end
	if rec.fx == true then return (tonumber(rec.have) or 0) < (tonumber(rec.size) or 0) end
	return (rec.need[role] or 0) > 0
end

-- Whether a class (its file name) can take a role; true for a class the table does not know.
function Groups.CanTake(classFile, role)
	local roles = Groups.CLASS_ROLES[classFile or ""]
	if not roles then return ROLE[role] == true end
	for _, r in ipairs(roles) do if r == role then return true end end
	return false
end

-- GRP-05: applies to listing `id` with role r ("t", "h" or "d") and an optional comment. The application goes to the
-- leader's character only. Returns true, or false and a reason ("off", "missing", "status", "own", "offline", "level",
-- "role", "wait", "limit", or a Transport reason). Issue #382: `role` may be a list of roles ({ "t", "h" } or "th"):
-- with the switch on the request asks for every one that has a free slot and that the class takes (r = the first,
-- rs = all of them); off, only the first one goes.
function Groups:Apply(id, role, comment)
	if not ready() then return false, "off" end
	local rec = store():Get("groups", id)
	if not rec then return false, "missing" end
	if self:Status(rec) ~= "open" then return false, "status" end
	local me = ownGUID()
	if store():SameAccount(me, rec.author) then return false, "own" end
	local leader = store():MemberByGUID(rec.author)
	if not (leader and leader.online and type(leader.name) == "string") then return false, "offline" end
	local level = compat().Player.Level()
	if not (level and level >= rec.min and level <= rec.max) then return false, "level" end
	local finder = Groups.FinderOn()
	local asked = Groups.RoleList(type(role) == "table" and role or (type(role) == "string" and role or nil))
	if not finder then asked = { asked[1] } end
	local roles = {}
	for _, r in ipairs(asked) do
		if Groups.HasSlot(rec, r) and not (finder and not Groups.CanTake(compat().Player.ClassFile(), r)) then
			roles[#roles + 1] = r
		end
	end
	if #roles == 0 then return false, "role" end
	role = roles[1]
	local rs = #roles > 1 and Groups.RoleString(roles) or nil
	local g = db()
	if not g then return false, "off" end
	local before = g.mine[id]
	if before and before.state == "declined" and serverTime() - (before.at or 0) < Groups.DECLINE_WAIT then return false, "wait" end
	if waitingMine(g, id) >= Groups.MAX_MINE then return false, "limit" end
	local c = Groups.CleanText(comment, Groups.MAX_COMMENT)
	-- a = 1: this client reads the message of the answer (SPEC-22 §4.1)
	local ok, why = gapp(leader.name, id, "apply", { r = role, rs = rs, c = c ~= "" and c or nil, l = level,
		a = finder and 1 or nil })
	if not ok then return false, why end
	g.mine[id] = { r = role, rs = rs, at = serverTime(), state = "waiting", author = rec.author, leader = compat().SavedName(leader.name) }
	state.stats.applied = state.stats.applied + 1
	emit("APPLICANTS_CHANGED", id)
	return true
end

-- The candidate withdraws its waiting application.
function Groups:Withdraw(id)
	if not ready() then return false, "off" end
	local g = db()
	local m = g and g.mine[id]
	if not (m and m.state == "waiting") then return false, "missing" end
	g.mine[id] = nil
	gapp(plain(m.leader), id, "cancel")
	emit("APPLICANTS_CHANGED", id)
	return true
end

-- This character's application to listing `id`: { r, rs, at, state = waiting | accepted | declined | closed, msg, why,
-- as }, or nil. msg: the leader's message (M18); why: level | wait | role when the leader's client answered by itself; rs:
-- every role asked (issue #382, nil for one), as: the role an accept took it as.
function Groups:Mine(id)
	if not Groups.Enabled() then return nil end
	local g = db()
	return g and g.mine[id] or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Receiving GAPP
---------------------------------------------------------------------------------------------------------------------
local function withinApplyRate(sender)
	local key, t = lower(sender), compat().Now()
	local w = state.applyRate[key]
	if not w or t - w.start >= Groups.APPLY_RATE[2] then
		w = { start = t, count = 0 }
		state.applyRate[key] = w
	end
	w.count = w.count + 1
	return w.count <= Groups.APPLY_RATE[1]
end

-- SPEC-22 §4.3 (GFD-05), the leader's client checks a request again: the listing is open, the sender's level (the
-- roster's, else the message's `l`) is in the band, its class can take the role, there is a free slot for it, and the
-- leader did not decline it for this listing in the last DECLINE_WAIT seconds. Returns nil when it may wait, else the
-- answer ("decline" or "full") and its `w` (nil for a full or closed listing).
function Groups:CheckRequest(rec, msg, member)
	if self:Status(rec) ~= "open" then return "full", nil end
	local entry = ns.Roster and ns.Roster:Member(member.guid)   -- the level as it is now (#685)
	local level = entry and tonumber(entry.level) or (int(msg.l, 1, maxLevel()) and msg.l or nil)
	if level and not Groups.LevelFits(rec, level) then return "decline", "level" end
	-- issue #382: a request of several roles passes when one of them does
	local roles, able, slot = Groups.RequestRoles(msg), false, false
	for _, r in ipairs(roles) do
		if not (entry and entry.classFile) or Groups.CanTake(entry.classFile, r) then
			able = true
			if Groups.HasSlot(rec, r) then slot = true end
		end
	end
	if not able then return "decline", "role" end
	if not slot then return "full", not rec.fx and "role" or nil end
	local g = db()
	local at = g and held(g.declined[rec.id], member.name)
	if at and serverTime() - at < Groups.DECLINE_WAIT then return "decline", "wait" end
	return nil
end

-- The roles of a request as it came: `r` first, then the others of `rs` (issue #382).
function Groups.RequestRoles(msg)
	local list = { msg.r }
	for _, r in ipairs(Groups.RoleList(type(msg.rs) == "string" and msg.rs or nil)) do
		if r ~= msg.r then list[#list + 1] = r end
	end
	return Groups.RoleList(list)
end

-- GRP-06: an application or its withdrawal reaches the leader.
local function onApply(msg, sender, member)
	local me = ownGUID()
	if not withinApplyRate(sender) then
		state.stats.appsRefused = state.stats.appsRefused + 1
		return
	end
	if store():SameAccount(me, member.guid) then return end
	local rec = own(msg.g)
	if not rec then return end   -- not this character's listing: nothing to say
	local name = member.name
	if msg.k == "cancel" then
		local apps = appsOf(msg.g)
		if held(apps, name) then
			keep(apps, name, nil)
			emit("APPLICANTS_CHANGED", msg.g)
		end
		return
	end
	if not ROLE[msg.r] then return end
	-- the player's private blacklist looks at who asked (M19.10, Data/Blacklist.lua): it tells, it never answers
	emit("GROUP_REQUEST_HEARD", msg.g, name, member.guid)
	if Groups.FinderOn() then
		local k, w = Groups:CheckRequest(rec, msg, member)
		if k then
			state.stats.appsRefused = state.stats.appsRefused + 1
			local apps = appsOf(msg.g)
			if held(apps, name) then   -- a waiting request whose new role does not fit any more
				keep(apps, name, nil)
				emit("APPLICANTS_CHANGED", msg.g)
			end
			gapp(name, msg.g, k, w and { w = w } or nil)
			return
		end
	elseif Groups:Status(rec) ~= "open" or (rec.need[msg.r] or 0) <= 0 then
		gapp(name, msg.g, "full")
		return
	end
	local apps = appsOf(msg.g, true)
	if not apps then return end
	local before = held(apps, name)
	if not before then
		local n = 0
		for _ in pairs(apps) do n = n + 1 end
		if n >= Groups.MAX_APPLICANTS then
			state.stats.appsRefused = state.stats.appsRefused + 1
			gapp(name, msg.g, "full")
			return
		end
	end
	local c = type(msg.c) == "string" and Groups.CleanText(msg.c, Groups.MAX_COMMENT) or nil
	-- issue #382: the roles of the request that the sender's class takes (all of them when the roster does not say)
	local roles, r, rs = { msg.r }, msg.r, nil
	if Groups.FinderOn() then
		local entry = ns.Roster and ns.Roster:ByGUID(member.guid)
		local takes = {}
		for _, role in ipairs(Groups.RequestRoles(msg)) do
			if not (entry and entry.classFile) or Groups.CanTake(entry.classFile, role) then takes[#takes + 1] = role end
		end
		if #takes > 0 then roles = takes end
		r = roles[1]
		rs = #roles > 1 and Groups.RoleString(roles) or nil
	end
	keep(apps, name, { r = r, rs = rs, c = c ~= "" and c or nil, l = int(msg.l, 1, maxLevel()) and msg.l or nil,
		at = serverTime(), guid = member.guid, a = msg.a == 1 or nil })
	state.stats.appsHeard = state.stats.appsHeard + 1
	emit("APPLICANTS_CHANGED", msg.g)
	if not before or before.r ~= r or before.rs ~= rs then Groups:NoticeApplicant(msg.g, name) end
end

local ANSWER = { accept = "accepted", decline = "declined", full = "closed" }

-- An answer of the leader reaches the candidate: only from the listing's author character, only for an application.
local function onAnswer(msg, member)
	local g = db()
	local m = g and g.mine[msg.g]
	if not m or m.state ~= "waiting" then return end
	local rec = store():Get("groups", msg.g)
	local author = rec and rec.author or m.author
	if member.guid ~= author or author ~= m.author then return end
	m.state, m.at = ANSWER[msg.k], serverTime()
	-- SPEC-22 §4.1: the leader's message and the reason of an automatic answer (an unknown one is no reason)
	local text = type(msg.m) == "string" and Groups.CleanText(msg.m, Groups.MAX_ANSWER) or ""
	m.msg = text ~= "" and text or nil
	m.why = ANSWER_WHY[msg.w] and msg.w or nil
	-- issue #382: the role an accept took a request of several roles as (one the request asked)
	m.as = nil
	if msg.k == "accept" and ROLE[msg.r] then
		for _, r in ipairs(Groups.RoleList(m.rs or m.r)) do if r == msg.r then m.as = msg.r end end
	end
	state.stats.answersHeard = state.stats.answersHeard + 1
	emit("APPLICANTS_CHANGED", msg.g)
	Groups:NoticeAnswer(msg.g, m)
	Groups:NoticeDelisted(msg.g, m)
end

function Groups:OnApp(msg, sender, dist)
	if dist ~= "WHISPER" or not ready() then return end
	if type(msg.g) ~= "string" or #msg.g > 64 then return end
	local member = store():Member(sender)
	if not (member and type(member.guid) == "string") then
		state.stats.ignored = state.stats.ignored + 1
		return
	end
	if msg.k == "apply" or msg.k == "cancel" then onApply(msg, sender, member)
	elseif ANSWER[msg.k] then onAnswer(msg, member)
	else state.stats.ignored = state.stats.ignored + 1 end
end

---------------------------------------------------------------------------------------------------------------------
-- Notices and the Action Center (SPEC-13 §3.2, §6.10)
---------------------------------------------------------------------------------------------------------------------
-- The notification centre while both switches are on, else nil.
local function centre()
	local N = ns.Notify
	return Groups.Enabled() and N and N.Enabled() and N or nil
end

-- The name to show for a character: the roster's short one, else `name` in the form of the screen.
function Groups.ShortName(guid, name)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or compat().ShownName(name) or "?"
end

-- "<name> wants to join as <role>", one text key per role so the history reads in today's language.
function Groups.ApplicantKey(role) return "GRP_APPLICANT_" .. tostring(role):upper() end

function Groups:NoticeApplicant(id, name)
	local N = centre()
	local a = held(appsOf(id), name)
	if not (N and a) then return end
	-- M18 (SPEC-22 §8): the message of the request goes with the notice (cleaned when it was received)
	local text, args = Groups.ApplicantKey(a.r), { Groups.ShortName(a.guid, name) }
	if Groups.FinderOn() and a.c then text, args[2] = text .. "_MSG", a.c end
	N:Post("groups", "applicant", { key = "applicant#" .. id .. "#" .. name .. "#" .. a.at, text = text,
		args = args, view = "groups", page = "mine", char = ownGUID(), still = function()
			return held(appsOf(id), name) ~= nil
		end })
end

-- The text of an automatic answer of the leader's client, by its `w` (SPEC-22 §4.3): state and w.
local WHY_TEXT = { declined = { level = "GRP_NOTICE_WHY_LEVEL", role = "GRP_NOTICE_WHY_ROLE", wait = "GRP_NOTICE_WHY_WAIT" },
	closed = { role = "GRP_NOTICE_WHY_SLOT" } }

-- The candidate's notice of an answer: accepted or declined. M18 (SPEC-22 §8): with the leader's message, or the reason
-- of an automatic answer, also a `full` that says there is no slot for the role any more.
function Groups:NoticeAnswer(id, m)
	local N = centre()
	if not N then return end
	local finder = Groups.FinderOn()
	local why = finder and m.why and WHY_TEXT[m.state] and WHY_TEXT[m.state][m.why] or nil
	if m.state ~= "accepted" and m.state ~= "declined" and not why then return end
	local key, args = "answer#" .. id .. "#" .. m.state, { Groups.ShortName(m.author, m.leader) }
	local text = m.state == "accepted" and "GRP_NOTICE_ACCEPTED" or "GRP_NOTICE_DECLINED"
	if why then
		text = why
	elseif finder and m.msg then
		text, args[2] = text .. "_MSG", m.msg
	end
	if finder then key = key .. "#" .. m.at end   -- a later answer to the same listing is a notice of its own
	N:Post("groups", "answer", { key = key, view = "groups", page = "list", char = ownGUID(), text = text, args = args })
end

-- The listing a request was on was delisted, so its row is gone (issue #548): said once per request. An answer that
-- gave its own reason (`why`) was already told.
function Groups:NoticeDelisted(id, m)
	if m.state ~= "closed" or m.why or m.told or not Groups.Delisted(store():Get("groups", id)) then return end
	local N = centre()
	if not N then return end
	m.told = true
	N:Post("groups", "answer", { key = "answer#" .. id .. "#delisted#" .. m.at, view = "groups", page = "list",
		char = ownGUID(), text = "GRP_NOTICE_DELISTED", args = { Groups.ShortName(m.author, m.leader) } })
end

-- SPEC-22 §3.8 and §8, M18: the game gave the lead to another, so the own listing `id` closed.
function Groups:NoticeLeader(id)
	local N = centre()
	if not (N and Groups.FinderOn()) then return end
	N:Post("groups", "leader", { key = "leader#" .. id, text = "GRP_NOTICE_LEADER", view = "groups", page = "mine",
		char = ownGUID() })
end

-- The listings already looked at for `groups.match`, per guild. The first look only remembers (NTF-04).
local function seenBook()
	local N = centre()
	local book = N and N:Seen("groups")
	if not book then return nil end
	local first = not book.__baseline
	if first then
		book.__baseline = true
		for id in pairs(store():Records("groups")) do book[id] = true end
	end
	return book, first
end

-- Forgets the listings that are gone, so the book does not grow.
function Groups:NoticeCheck()
	local book = seenBook()
	if not book then return end
	local records = store():Records("groups")
	for id in pairs(book) do
		if id ~= "__baseline" and not records[id] then book[id] = nil end
	end
end

-- A listing arrived or changed: one notice for a new one that matches, at most one per MATCH_EVERY seconds. A listing
-- seen not open yet (its leader still offline in the roster) is looked at again when it changes.
function Groups:NoticeMatch(id)
	if not (id and ready()) then return end
	local book, first = seenBook()
	if not book or first or book[id] then return end
	local rec = store():Get("groups", id)
	if not rec or self:Status(rec) ~= "open" then return end
	book[id] = true
	if not self:IsMatch(rec) then return end
	local t = compat().Now()
	if state.matchedAt and t - state.matchedAt < Groups.MATCH_EVERY then return end
	state.matchedAt = t
	ns.Notify:Post("groups", "match", { key = "match#" .. id, view = "groups", page = "list",
		text = Groups.FinderOn() and "GRP_NOTICE_NEW_FOR_YOU" or "GRP_NOTICE_MATCH",
		args = { Groups.ActivityName(rec), Groups.ShortName(rec.author) }, char = ownGUID(), still = function()
			local held = Groups:Get(id)
			return held ~= nil and Groups:IsOpen(held)
		end })
end

local function openNotice(entry)
	if entry.kind == "queue" then return end   -- a queue notice has nothing to open (#524)
	if entry.page == "mine" then return ns.Pages.Ask("groups.mine") end
	local id = type(entry.key) == "string" and entry.key:match("^%a+#([^#]+)") or nil
	return ns.Pages.Ask("groups.listing", id)
end

-- The Action Center rows: one per waiting applicant of an own open listing (SPEC-13 §6.10), urgency 3.
function Groups:ActionRows()
	local rows = {}
	local g = ready() and db()
	if not g then return rows end
	for id in pairs(g.apps) do
		local rec = own(id)
		if rec and self:Status(rec) == "open" then
			for _, a in ipairs(self:Applicants(id)) do
				local who = Groups.ShortName(a.guid, a.name)
				rows[#rows + 1] = { key = (id:match(":(%d+)$") or "0") .. ":" .. tostring(a.guid or a.name):sub(1, 48), urgency = 3,
					time = a.at, mark = a.r .. a.at, who = who, title = ns.L[Groups.ApplicantKey(a.r)]:format(who),
					detail = Groups.ActivityName(rec) .. (a.c and (" - " .. a.c) or ""),
					quick = ns.Pages.Ask("quick.group", id, a.name),
					open = function() ns.Pages.Ask("groups.mine") end }
			end
		end
	end
	return rows
end

if ns.Notify then
	ns.Notify:Register("groups", { label = "ACT_PROVIDER_GROUPS", order = 20, feature = "groups", open = openNotice,
		check = function() Groups:NoticeCheck() end,
		-- M18: every notice carries the button that switches its kind off (SPEC-22 §8)
		mute = { on = function() return Groups.FinderOn() end, done = "GRP_NOTICE_MUTED_NOW" }, kinds = {
			{ id = "applicant", level = "alert", off = "SET_NOTICE_GROUPS_APPLICANT", group = "GRP_NOTICE_APPLICANT_MANY",
				-- the toast's button that opens the requests is *Open* with the finder on
				viewLabel = function() return Groups.FinderOn() and "GRP_NOTICE_OPEN" or nil end },
			{ id = "answer", level = "alert", off = "SET_NOTICE_GROUPS_ANSWER", group = "GRP_NOTICE_ANSWER_MANY" },
			-- optIn: switched off by the player, its muted entries do not count in the login digest
			{ id = "match", level = "normal", off = "SET_NOTICE_GROUPS_MATCH", group = "GRP_NOTICE_MATCH_MANY", optIn = true },
			-- M9.8 (Data/GameFinder.lua): the game's listing is public, or outlived the guild listing; Remove is one click away
			{ id = "game", level = "alert", off = "SET_NOTICE_GROUPS_GAME", group = "GRP_NOTICE_GAME_MANY" },
			{ id = "leader", level = "normal", off = "SET_NOTICE_GROUPS_LEADER", group = "GRP_NOTICE_LEADER_MANY",
				feature = "groupfinder" },
			-- #524 (Data/QueueNotice.lua): a battleground or arena queue is ready; Accord never accepts it
			{ id = "queue", level = "alert", off = "SET_NOTICE_GROUPS_QUEUE", group = "GRP_NOTICE_QUEUE_MANY" },
		} })
end

if ns.Actions then
	ns.Actions:Register("groups", { label = "ACT_PROVIDER_GROUPS", order = 5, feature = "groups",
		events = { "APPLICANTS_CHANGED", "GROUPS_CHANGED", "ROSTER_UPDATED" },
		items = function() return Groups:ActionRows() end })
end

---------------------------------------------------------------------------------------------------------------------
-- GASK: who comes later
---------------------------------------------------------------------------------------------------------------------
-- Sends a GASK with the fingerprints of the open listings held. Returns true, or false and a reason ("off", "recent").
-- `click`: the refresh button, sent at once.
function Groups:Ask(click)
	if not ready() or demo() then return false, "off" end
	local t = compat().Now()
	if not click and state.askedAt and t - state.askedAt < Groups.ASK_EVERY then return false, "recent" end
	local prints = {}
	for _, e in ipairs(self:List()) do
		if e.status == "open" then
			prints[#prints + 1] = Groups.Fingerprint(e.rec)
			if #prints >= Groups.ASK_MAX then break end
		end
	end
	local ok, why = send("GUILD", { t = "GASK", h = concat(prints), u = click and true or nil },
		click and { rate = "GASK_CLICK" } or nil)
	if not ok then return false, why end
	state.askedAt = t
	state.stats.asks = state.stats.asks + 1
	return true
end

function Groups:OnAsk(msg, sender, dist)
	if dist ~= "GUILD" or not ready() then return end
	if ns.Transport and ns.Transport.IsSelf(sender) then return end
	local member = store():Member(sender)
	if not member then return end
	local key, t = lower(sender), compat().Now()
	local click = msg.u == true
	local slot = click and key .. "|u" or key
	local heard = state.askHeard[slot]
	if heard and t - heard < (click and Groups.CLICK_HANDLE or Groups.ASK_HANDLE) then
		state.stats.ignored = state.stats.ignored + 1
		return
	end
	state.askHeard[slot] = t
	state.stats.asksHeard = state.stats.asksHeard + 1
	local have = {}
	local h = type(msg.h) == "string" and msg.h or ""
	if #h % 4 == 0 and #h <= 4 * Groups.ASK_MAX then
		for at = 1, #h, 4 do have[h:sub(at, at + 3)] = true end
	end
	local me, wanted = ownGUID(), {}
	for id, rec in pairs(store():Records("groups")) do
		if type(rec) == "table" and rec.author == me and self:Status(rec) == "open" and not have[Groups.Fingerprint(rec)] then
			wanted[#wanted + 1] = id
		end
	end
	if #wanted == 0 then return end
	local last = state.answered[key]
	if last and t - last < (click and Groups.CLICK_HANDLE or Groups.ASK_ANSWER) then return end
	state.answered[key] = t
	compat().NewTimer(between(Groups.ANSWER_DELAY), function()
		if not ready() then return end
		local records = {}
		for _, id in ipairs(wanted) do
			local rec = own(id)
			if rec and Groups:Status(rec) == "open" then records[#records + 1] = rec end
		end
		if #records == 0 then return end
		if send("WHISPER", { t = "REC", s = "groups", r = records }, { target = sender, key = "GROUPS|" .. key }) then
			state.stats.asksAnswered = state.stats.asksAnswered + 1
		end
	end)
end

-- The first HELLO of a login: one GASK ASK_AFTER_HELLO seconds later, only when the notice `groups.match` is on.
function Groups:OnHello()
	if not state.loginAsk or not ready() then return end
	state.loginAsk = false
	local acc = ns.Config and ns.Config.db and ns.Config.db.account
	local off = acc and acc.settings and acc.settings.notify and acc.settings.notify.groups and acc.settings.notify.groups.off
	if type(off) == "table" and off.match == true then return end
	compat().NewTimer(between(Groups.ASK_AFTER_HELLO), function() Groups:Ask() end)
end

---------------------------------------------------------------------------------------------------------------------
-- Clean-up and changes
---------------------------------------------------------------------------------------------------------------------
-- Drops what retention expires, forgets the applications of listings that are no longer open, and announces the
-- listings whose status changed (an expiry or a leader who went offline changes it without any message). Returns the
-- number of records removed.
function Groups:Tick()
	if not ready() then return 0 end
	local S, t = store(), serverTime()
	local records = S:Records("groups")
	local removed = 0
	for id, rec in pairs(records) do
		if Groups.Expired(rec, t) then
			records[id] = nil
			removed = removed + 1
			if state.shown[id] ~= nil then
				state.shown[id] = nil
				emit("GROUPS_CHANGED", id)
			end
		end
	end
	state.stats.pruned = state.stats.pruned + removed
	for id, rec in pairs(records) do
		local status = self:Status(rec, t)
		if state.shown[id] ~= status then
			local before = state.shown[id]
			state.shown[id] = status
			if before ~= nil then emit("GROUPS_CHANGED", id) end
		end
	end
	local g = db()
	if g then
		for id in pairs(g.apps) do
			local rec = records[id]
			if not rec or rec.author ~= ownGUID() or self:Status(rec, t) ~= "open" then
				g.apps[id] = nil
				emit("APPLICANTS_CHANGED", id)
			end
		end
		-- M18: what the leader keeps per listing goes with it; the open ones are counted again (an accepted player who
		-- never joined frees its slot after INVITE_WAIT)
		for _, k in ipairs({ "declined", "shifts" }) do
			for id in pairs(g[k]) do
				local rec = records[id]
				if not rec or rec.author ~= ownGUID() or self:Status(rec, t) ~= "open" then g[k][id] = nil end
			end
		end
		if Groups.FinderOn() then
			for id, rec in pairs(records) do
				if rec.author == ownGUID() and rec.status == "open" and ROLE[rec.lr] then self:Recount(id) end
			end
		end
		for id, m in pairs(g.mine) do
			local rec = records[id]
			if m.state == "waiting" and (not rec or self:Status(rec, t) ~= "open") then
				m.state, m.at = "closed", t
				emit("APPLICANTS_CHANGED", id)
				self:NoticeDelisted(id, m)
			elseif m.state ~= "waiting" and not rec and t - (m.at or 0) > Groups.KEPT then
				g.mine[id] = nil
			end
		end
	end
	return removed
end

function Groups:OnStoreChanged(set, id, origin)
	if set ~= "groups" or not Groups.Enabled() then return end
	local rec = id and store():Get("groups", id)
	if rec then state.shown[id] = self:Status(rec) end
	if origin == "remote" then emit("GROUPS_CHANGED", id) end
	-- a candidate whose listing closed (or was replaced by a newer one of its leader) stops waiting at once
	local g = db()
	if not g then return end
	for mid, m in pairs(g.mine) do
		if m.state == "waiting" then
			local held = store():Get("groups", mid)
			if held and self:Status(held) ~= "open" then
				m.state, m.at = "closed", serverTime()
				emit("APPLICANTS_CHANGED", mid)
			end
		end
		-- the whisper `full` may have come before the closed record
		if mid == id then self:NoticeDelisted(mid, m) end
	end
end

function Groups:OnGuildChanged(key)
	for id in pairs(state.timers) do cancelPending(id) end
	local loginClose, loginAsk, stats = state.loginClose, state.loginAsk, state.stats
	state = fresh()
	state.loginClose, state.loginAsk, state.stats = loginClose, loginAsk, stats
	Groups.state = state
	if key and Groups.Enabled() then
		self:CloseOnLogin()
		emit("GROUPS_CHANGED", nil)
	end
end

function Groups:OnEnteringWorld(isLogin)
	if not isLogin then return end
	state.loginClose, state.loginAsk = true, true
	self:CloseOnLogin()
end

function Groups:Start()
	if self.ticker or not compat().NewTicker then return end
	self.ticker = compat().NewTicker(Groups.TICK, function() Groups:Tick() end)
	self:Tick()
end

function Groups:DebugLines()
	local s = state.stats
	local n, open = 0, 0
	for _, e in ipairs(self:List()) do
		n = n + 1
		if e.status == "open" then open = open + 1 end
	end
	return { ("Groups: %d listing(s), %d open; posted %d, closed %d, applied %d, applications heard %d (refused %d), answers %d, invited %d"):format(
			n, open, s.posted, s.closed, s.applied, s.appsHeard, s.appsRefused, s.answersHeard, s.invited),
		("  GASK sent %d, heard %d, answered %d; ignored %d, pruned %d"):format(s.asks, s.asksHeard, s.asksAnswered, s.ignored, s.pruned) }
end

if ns.addon then
	ns.addon.Groups = Groups
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) ~= "table" or not Groups.Enabled() then return end
			if msg.t == "GAPP" then Groups:OnApp(msg, sender, dist)
			elseif msg.t == "GASK" then Groups:OnAsk(msg, sender, dist) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set, id, origin) Groups:OnStoreChanged(set, id, origin) end)
		ns.Bus:On("GUILD_CHANGED", function(key) Groups:OnGuildChanged(key) end)
		ns.Bus:On("SYNC_HELLO", function(sent) if sent then Groups:OnHello() end end)
		ns.Bus:On("GROUPS_CHANGED", function(id) Groups:NoticeMatch(id) end)
		ns.Bus:On("CONFIG_LOADED", function() Groups:MigrateFilter() end)
	end
	ns.EmbedEvents(Groups)
	if ns.OnEnable then
		-- OnEnable runs at PLAYER_LOGIN, before the first PLAYER_ENTERING_WORLD
		ns.OnEnable(function()
			if not Groups.Enabled() then return end
			Groups:RegisterEvent("PLAYER_ENTERING_WORLD", function(_, isLogin) Groups:OnEnteringWorld(isLogin) end)
			Groups:RegisterEvent("GROUP_ROSTER_UPDATE", function() Groups:OnGroupRoster() end)
			-- in the dump; the handler asks the switch `groupfinder` itself (SPEC-22 §3.8)
			Groups:RegisterEvent("PARTY_LEADER_CHANGED", function() Groups:OnGroupRoster() end)
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Groups", function() return Groups:DebugLines() end) end
			Groups:Start()
		end)
	end
end
