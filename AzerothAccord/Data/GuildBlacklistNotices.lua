-- GuildBlacklistNotices: what the shared blacklist tells by itself (M33.3; SPEC-31 §5, §7; GBL-14, GBL-18, GBL-21 to GBL-26; ADR 0051).
-- Lua 5.1. Only while the switch `guildblacklist` is on (off until M33.4); with it off nothing here listens, writes or tells, and the
-- notices of the private list (Data/Blacklist.lua) are as they were.
--
-- Three kinds of the notice module "gblacklist" (Data/Notify.lua), each with its switch in Settings, Notices:
--   group    THE BOX: a listed player is in the player's group. One box for all who are there, with the notes of the guild and the
--            private one together (UI/Toast.lua draws it). It takes the place of the private list's *joined your group*
--            (Data/Blacklist.lua asks Covers()), and only of that one
--   taken    to the author: an officer took the note off, with the reason
--   joined   to the officers: a listed player is in the guild now. Once, until the player leaves
--
-- The box (GBL-21 to GBL-24):
--   when     Scan(), a moment after the group changed, after a loading screen, and when the notes change
--   where    never in a fight and never inside an instance, whatever the player chose for the other notices: `box` of the kind tells
--            Data/Notify.lua to hold it (3 seconds after the fight, 5 after the instance). In a battleground or an arena, where the game
--            makes the group, nothing is even posted
--   who      asked again when the box is drawn: only who is still in the group. A name or GUID that the client hides is nil here
--            (Compat.Group) and is compared with nothing
--   once     for each player and group: `personal.groupTold` = { [own GUID] = { [GUID or name key] = true } }, in the personal file, on this
--            computer only, until the group ends. Written when the box is shown, so that one that still waits at a /reload comes later
-- A guildmate is never in it for a shared note (GBL-18); a private note about one is, as today.
--
--   GuildBlacklistNotices.Active()     whether the box is what tells (else the private list's own notice)
--   GuildBlacklistNotices.Covers()     whether the private list leaves its *joined your group* to the box
--   GuildBlacklistNotices:Scan()       -> how many players were new
--   GuildBlacklistNotices.Content()    -> { title, notes = { { head, day, text }, at most NOTES }, more, nobody, people }, or nil: nobody to tell
--   GuildBlacklistNotices.Told(content)   the box is on screen
--   GuildBlacklistNotices:Taken(id), :CheckJoined()
local ADDON_NAME, ns = ...
ns = ns or {}
local N = {}
ns.GuildBlacklistNotices, ns.modules = N, ns.modules or {}
ns.modules.GuildBlacklistNotices = N

local type, pairs, ipairs, next = type, pairs, ipairs, next
local sort, concat = table.sort, table.concat

N.MODULE, N.KIND = "gblacklist", "group"
N.NOTES = 3            -- notes in the box
N.SCAN_WAIT = 1        -- seconds after a change of the group: the game fires several events
N.ZONE_WAIT = 2        -- after a loading screen
N.SESSION = 86400      -- the entries of the box hold private notes: never written in the guild's file (Q195)

local state = { waiting = {}, told = {} }   -- waiting: posted and not shown yet; told: used when the personal file cannot be written

local function GB() return ns.GuildBlacklist end
local function B() return ns.Blacklist end
local function L(key) return ns.L and ns.L[key] or key end
local function me() return ns.Compat.Player.GUID() end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function escape(text) return (tostring(text or ""):gsub("|", "||")) end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() == true end
local function on() return GB() ~= nil and GB().Enabled() and not demo() and ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end

function N.Active() return on() and ns.Notify ~= nil and ns.Notify:CanComeOut(N.MODULE, N.KIND) end

-- Whether the private list leaves *joined your group* to the box: also in the first moments of a login, while the guild is not known yet.
function N.Covers()
	if N.Active() then return true end
	return GB() ~= nil and GB().Enabled() and not demo() and ns.Compat.Guild.InGuild() and ns.GuildKey ~= nil and ns.GuildKey:Current() == nil
		and ns.Notify ~= nil and ns.Notify:CanComeOut(N.MODULE, N.KIND)
end

---------------------------------------------------------------------------------------------------------------------
-- Who was told in this group (GBL-23)
---------------------------------------------------------------------------------------------------------------------
local function file()
	local Config = ns.Config
	local personal = Config and Config.db and Config.db.personal
	if type(personal) ~= "table" or (Config.IsReadOnly and Config:IsReadOnly("personal")) then return nil end
	return personal
end

local function book(create)
	local guid, personal = me(), file()
	if not (guid and personal) then return state.told end
	if type(personal.groupTold) ~= "table" then
		if not create then return state.told end
		personal.groupTold = {}
	end
	if type(personal.groupTold[guid]) ~= "table" then
		if not create then return state.told end
		personal.groupTold[guid] = {}
	end
	return personal.groupTold[guid]
end

-- The group ended: the next one is told again.
local function forget()
	state.waiting, state.told = {}, {}
	local personal, guid = file(), me()
	local all = personal and personal.groupTold
	if type(all) ~= "table" or not guid then return end
	all[guid] = nil
	if next(all) == nil then personal.groupTold = nil end
end

-- A player has two marks, the GUID and the name: one of them may be hidden the next time.
local function marked(map, p) return (p.guid ~= nil and map[p.guid] == true) or (p.key ~= nil and map[p.key] == true) end
local function mark(map, p, value)
	if p.guid then map[p.guid] = value end
	if p.key then map[p.key] = value end
end

---------------------------------------------------------------------------------------------------------------------
-- Who is listed
---------------------------------------------------------------------------------------------------------------------
-- A member of the group (Compat.Group.Member) as a listed player: { guid, key, name, notes = { { head, by, at, text }, newest first },
-- row, entry }, or nil.
local function listed(m)
	if not (m.guid or m.name) then return nil end
	local who = { guid = m.guid, name = m.name }
	local row = GB():Match(who)
	if row and (row.joined or m.inGuild) then row = nil end
	local e, maybe = B():Match(who)
	-- who switched the private list's notices off is not told of a player that only the private list has
	if e and not row and not ns.Notify:CanComeOut(B().MODULE, B().KIND) then e = nil end
	if not (row or e) then return nil end
	local plain, realm = B().Parse(m.name)
	local p = { guid = m.guid, key = plain and B().NameKey(plain, realm) or nil, row = row, entry = e, notes = {} }
	p.name = plain or (row and row.notes[1].rec.n) or e.name
	local own
	for _, n in ipairs(row and row.notes or {}) do
		own = own or (n.own and n.rec.w)
		p.notes[#p.notes + 1] = { by = n.own and L("GBL_YOU") or n.by or "?", at = n.rec.time or 0, text = n.rec.w, shared = true }
	end
	if e and own ~= GB().CleanText(e.why) then   -- the own note that the guild reads is not said twice
		p.notes[#p.notes + 1] = { by = L("GBL_ONLY_YOU") .. (maybe and (" " .. L("BL_MAYBE")) or ""), at = e.upd or e.at or 0, text = e.why }
	end
	sort(p.notes, function(a, b) return a.at > b.at end)
	return p
end

-- The listed players of the group, and whether every member could be read.
local function present()
	local out, all = {}, true
	for _, m in ipairs(ns.Compat.Group.Members()) do
		if not (m.guid or m.name) then all = false end
		local p = listed(m)
		if p then out[#out + 1] = p end
	end
	return out, all
end

---------------------------------------------------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------------------------------------------------
local function names(people)
	local out = {}
	for i, p in ipairs(people) do out[i] = escape(p.name) end
	return concat(out, ", ")
end

-- What the box says now: all who wait for it and are still in the group. Several players: the newest note of each.
function N.Content()
	if not N.Active() then return nil end
	local people = {}
	for _, p in ipairs((present())) do
		if marked(state.waiting, p) then people[#people + 1] = p end
	end
	if #people == 0 then return nil end
	local many, all = #people > 1, {}
	local out = { people = people, notes = {}, more = 0 }
	out.title = many and L("GBL_NOTICE_GROUP_MANY"):format(names(people)) or L("GBL_IN_GROUP"):format(escape(people[1].name))
	for _, p in ipairs(people) do
		for i, note in ipairs(p.notes) do
			if i == 1 or not many then
				all[#all + 1] = { at = note.at, text = escape(note.text), day = note.at > 0 and ns.Dates.Day(note.at) or "",
					head = many and (escape(p.name) .. " · " .. escape(note.by)) or escape(note.by) }
				out.nobody = out.nobody or note.shared
			end
		end
	end
	sort(all, function(a, b) return a.at > b.at end)
	for i = 1, #all do if i <= N.NOTES then out.notes[i] = all[i] end end
	out.more = #all - #out.notes
	return out
end

function N.Told(content)
	local told, t = book(true), ns.Compat.ServerTime()
	for _, p in ipairs(content and content.people or {}) do
		mark(told, p, true)
		mark(state.waiting, p, nil)
		-- the column "Last notice" of the private list says it too
		if p.entry and file() then
			if type(p.entry.seen) ~= "table" then p.entry.seen = {} end
			p.entry.seen.group = t
		end
	end
end

function N:Scan()
	local C = ns.Compat
	if not (ns.Features and ns.Features.On("guildblacklist")) then return 0 end
	if C.Group.Size() <= 1 then forget() return 0 end
	if not N.Active() then state.again = true return 0 end   -- the guild is not known yet, or the box is switched off
	local inside, kind = C.InInstance()
	if inside and (kind == "pvp" or kind == "arena") then return 0 end   -- the way out asks again
	state.again = not ns.Store:RosterReady()
	if state.again then return 0 end   -- the guild's notes are not known before the roster is
	local people, all = present()
	local told, new, waiting = book(false), {}, {}
	for _, p in ipairs(people) do
		if not marked(told, p) then
			if marked(state.waiting, p) then mark(waiting, p, true) else new[#new + 1] = p end
		end
	end
	if all then state.waiting = waiting end   -- who left before the box came is asked anew at the next time
	if #new == 0 then return 0 end
	for _, p in ipairs(new) do mark(state.waiting, p, true) end
	local first = new[1]
	local note = first.notes[1]
	local entry = ns.Notify:Post(N.MODULE, N.KIND, { char = me(), text = #new > 1 and "GBL_NOTICE_GROUP_MANY" or "GBL_NOTICE_GROUP",
		args = #new > 1 and { names(new) } or { escape(first.name), escape(note.by), escape(note.text) },
		view = first.row and "gblacklist" or "blacklist",
		page = first.row and (first.row.guid or "~" .. first.row.notes[1].rec.id) or tostring(first.entry.id),
		still = function() return N.Content() ~= nil end })
	if not entry then for _, p in ipairs(new) do mark(state.waiting, p, nil) end return 0 end
	return #new
end

-- One Scan for the events that come together.
function N:Ask(seconds)
	if state.asked then return end
	state.asked = true
	local function run() state.asked = nil N:Scan() end
	if not ns.Compat.After(seconds, run) then run() end
end

---------------------------------------------------------------------------------------------------------------------
-- The two notices of the officers' part
---------------------------------------------------------------------------------------------------------------------
-- GBL-14: the note of this account was taken off. Which player, which officer, why.
function N:Taken(id)
	if not (on() and ns.Notify) then return false end
	local rec = ns.Store:Get(GB().SET, id)
	local char = GB().Parts(id)
	if not (rec and rec.off == true and char and me() and ns.Store:SameAccount(me(), char)) then return false end
	local seen = ns.Notify:Seen(N.MODULE)
	if not seen or seen["taken:" .. id] == rec.time then return false end
	seen["taken:" .. id] = rec.time
	local officer = ns.Provenance and ns.Provenance.AuthorName(rec.author) or "?"
	return ns.Notify:Post(N.MODULE, "taken", { key = "taken:" .. id .. ":" .. tostring(rec.time), text = "GBL_NOTICE_TAKEN",
		args = { escape(officer), escape(rec.n), escape(rec.w) }, view = "gblacklist" }) ~= nil
end

-- GBL-18: a listed player is in the guild now. Asked every minute by Data/Notify.lua; the answer is kept until the player leaves.
function N:CheckJoined()
	if not (on() and isOfficer() and ns.Store:RosterReady()) then return 0 end
	local seen, now, n = ns.Notify:Seen(N.MODULE), {}, 0
	if not seen then return 0 end
	for _, r in ipairs(GB():People()) do
		if r.joined then
			local key = "joined:" .. r.guid
			now[key] = true
			if not seen[key] and ns.Notify:Post(N.MODULE, "joined", { key = key, text = "GBL_NOTICE_JOINED",
				args = { escape(r.notes[1].rec.n) }, view = "gblacklist", page = r.guid }) then
				seen[key] = true
				n = n + 1
			end
		end
	end
	for key in pairs(seen) do
		if key:find("^joined:") and not now[key] then seen[key] = nil
		elseif key:find("^taken:") and not ns.Store:Get(GB().SET, key:sub(7)) then seen[key] = nil end
	end
	return n
end

function N:Reset() state.waiting, state.again = {}, nil end

local function open(entry)
	if entry.view == "blacklist" then return ns.BlacklistView and ns.BlacklistView:Open(tonumber(entry.page)) end
	return ns.GuildBlacklistView and ns.GuildBlacklistView:Open(entry.page)
end

if ns.Notify then
	ns.Notify:Register(N.MODULE, { label = "VIEW_GBL", order = 65, feature = "guildblacklist", open = open,
		check = function() N:CheckJoined() end,
		kinds = {
			{ id = N.KIND, level = "alert", off = "SET_NOTICE_GBL_GROUP", group = "GBL_NOTICE_MANY", session = N.SESSION,
				box = { content = N.Content, told = N.Told } },
			{ id = "taken", level = "alert", off = "SET_NOTICE_GBL_TAKEN", group = "GBL_NOTICE_TAKEN_MANY" },
			{ id = "joined", level = "alert", off = "SET_NOTICE_GBL_JOINED", group = "GBL_NOTICE_JOINED_MANY" },
		} })
end

if ns.addon then
	ns.addon.GuildBlacklistNotices = N
	ns.EmbedEvents(N)
	if ns.OnEnable then
		ns.OnEnable(function()
			if not (ns.Features and ns.Features.On("guildblacklist")) then return end
			N:RegisterEvent("GROUP_ROSTER_UPDATE", function() N:Ask(N.SCAN_WAIT) end)
			N:RegisterEvent("PLAYER_ENTERING_WORLD", function() N:Ask(N.ZONE_WAIT) end)
			if ns.Bus then
				ns.Bus:On("STORE_CHANGED", function(set, id, origin)
					if set ~= GB().SET then return end
					if origin == "remote" then N:Taken(id) end
					if ns.Compat.Group.InGroup() then N:Ask(N.SCAN_WAIT) end
				end)
				ns.Bus:On("ROSTER_UPDATED", function() if state.again then N:Ask(N.SCAN_WAIT) end end)
				ns.Bus:On("GUILD_CHANGED", function() N:Reset() end)
			end
		end)
	end
end
