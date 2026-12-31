-- EventsInvite: *Invite the line-up* and *Set the raid groups* of a guild event (M32.12a; SPEC-30 §5, §14). Lua 5.1. Only the click of an organiser on the
-- page of the line-up calls these (UI/ScheduleLineup.lua); nothing here runs by itself, from a timer or from an event of the game, and nothing here
-- is written to the guild: it only asks the game, once, for what the page shows.
--
-- The line-up is what the page shows (the groups 1 to 8; the reserve and who is not taken are never asked). A person is
-- { char = GUID, name, group, role } (EI.People). The game's calls are the ones of Compat.Group, behind Compat.Protected: a call that the client
-- refuses to an addon does nothing and is said as "blocked", never counted as done.
--   EI.People(model) -> list         EI.Can(kind) -> boolean: the client has the calls ("invite" | "arrange"); true only means that they exist
--   EI.Invite(people) -> { why?, invited, grouped, away = { name }, failed, more, converted }
--        why: "empty", "combat", "leader" (only the leader invites), "blocked", "client", "nobody" (nobody is left to invite)
--        who is online, not in the group and not the player is invited, group after group; a party takes five: with more people to come and at
--        least two in the group, the group is made a raid first; alone, the first four are invited and `more` says how many are left for the
--        next click, after they have joined (the invitations of the game cannot be taken back by the addon).
--   EI.Arrange(people) -> { why?, moved, right, missing = { name }, stuck, hidden }
--        why: "empty", "combat", "noraid", "rank" (not the leader, not an assistant), "blocked"
--        one read of the raid, then SetRaidSubgroup where the group has a free seat and SwapRaidSubgroup where it has not, with the one who is
--        in the way and is not wanted there. Who has the right group stays; nobody is taken out of the group that the line-up gave them. It does
--        not wait for the game: the calls go by the names that the game had at the click, and a second click sets what is still wrong.
local ADDON_NAME, ns = ...
ns = ns or {}
local EI = {}
ns.EventsInvite, ns.modules = EI, ns.modules or {}
ns.modules.EventsInvite = EI

local ipairs, type, max = ipairs, type, math.max

EI.PARTY, EI.RAID, EI.SEATS, EI.GROUPS = 5, 40, 5, 8

local function C() return ns.Compat end

function EI.Can(kind) return C() ~= nil and C().Group.Has(kind) end

-- Who the line-up puts in a raid group, group after group, in the order of the page.
function EI.People(model)
	local out = {}
	if not (model and model.groups) then return out end
	for g = 1, model.shown or 0 do
		for _, p in ipairs(model.groups[g] or {}) do
			if p.char and not p.left then out[#out + 1] = { char = p.char, name = p.name, group = g, role = p.role } end
		end
	end
	return out
end

local function isMe(entry) return entry ~= nil and entry.guid ~= nil and entry.guid == C().Player.GUID() end

-- "Dunstan-Realm" and "Dunstan" are the same name here, and so are the forms of a name with a surname; in lower case.
local function key(name)
	local short = C().ShortName(name)
	return type(short) == "string" and short:lower() or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Invite
---------------------------------------------------------------------------------------------------------------------
function EI.Invite(people)
	local G, out = C().Group, { invited = 0, grouped = 0, failed = 0, more = 0, away = {} }
	if #people == 0 then out.why = "empty" return out end
	if C().InCombat() then out.why = "combat" return out end
	if not G.CanInvite() then out.why = "leader" return out end
	local need = {}
	for _, p in ipairs(people) do
		local entry = ns.Roster and ns.Roster:ByGUID(p.char)
		if isMe(entry) or p.char == C().Player.GUID() then   -- the player is already in
		elseif entry and not entry.online then out.away[#out.away + 1] = p.name
		elseif ns.Reach.InGroup(p.char, entry and entry.name) then out.grouped = out.grouped + 1
		else need[#need + 1] = p end
	end
	if #need == 0 then out.why = "nobody" return out end
	local size, raid = max(G.Size(), 1), G.InRaid()
	local room = (raid and EI.RAID or EI.PARTY) - size
	if not raid and size >= 2 and size + #need > EI.PARTY then   -- more than a party: a raid first
		local ok, state = G.ConvertToRaid()
		if ok then
			out.converted, room = true, EI.RAID - size
		elseif state == C().RESTRICTED then out.why = "blocked" return out
		else out.why = "client" return out end
	end
	for i, p in ipairs(need) do
		if i > room then out.more = out.more + 1
		else
			local ok, why = ns.Reach.Invite(p.char)
			if ok then out.invited = out.invited + 1
			elseif why == "blocked" then out.why = "blocked" out.more = out.more + (#need - i + 1) break
			elseif why == "grouped" then out.grouped = out.grouped + 1
			elseif why == "offline" then out.away[#out.away + 1] = p.name
			else out.failed = out.failed + 1 end
		end
	end
	if out.invited == 0 and not out.why and out.failed > 0 then out.why = "client" end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Raid groups
---------------------------------------------------------------------------------------------------------------------
function EI.Arrange(people)
	local G, out = C().Group, { moved = 0, right = 0, stuck = 0, hidden = 0, missing = {} }
	if #people == 0 then out.why = "empty" return out end
	if C().InCombat() then out.why = "combat" return out end
	local raid = G.RaidRoster()
	if not raid then out.why = "noraid" return out end
	if not G.CanArrange() then out.why = "rank" return out end
	out.hidden = raid.hidden
	local row, count, want = {}, {}, {}
	for _, r in ipairs(raid.rows) do
		local k = key(r.name)
		if k then row[k] = r end
		if r.subgroup then count[r.subgroup] = (count[r.subgroup] or 0) + 1 end
	end
	local mine = {}   -- the people of the line-up that are in the raid
	for _, p in ipairs(people) do
		local r = row[key(p.name) or ""]
		if r then want[r.index], mine[#mine + 1] = p.group, { p = p, r = r } else out.missing[#out.missing + 1] = p.name end
	end
	local function blocked(ok, state)
		if ok then return false end
		out.why = state == C().RESTRICTED and "blocked" or "client"
		return true
	end
	for _, x in ipairs(mine) do
		local r, g = x.r, x.p.group
		if r.subgroup == g then out.right = out.right + 1
		elseif (count[g] or 0) < EI.SEATS then
			if blocked(G.SetSubgroup(r.index, g)) then return out end
			count[r.subgroup] = (count[r.subgroup] or 1) - 1
			count[g], r.subgroup = (count[g] or 0) + 1, g
			out.moved = out.moved + 1
		else
			local other   -- in the way: not wanted in this group, and the ones that nobody wants here first
			for _, o in ipairs(raid.rows) do
				if o.subgroup == g and want[o.index] ~= g and (not other or want[other.index] ~= nil and want[o.index] == nil) then other = o end
			end
			if not other then out.stuck = out.stuck + 1
			else
				if blocked(G.SwapSubgroup(r.index, other.index)) then return out end
				r.subgroup, other.subgroup = other.subgroup, r.subgroup
				out.moved = out.moved + 1
			end
		end
	end
	return out
end
if ns.addon then ns.addon.EventsInvite = EI end   -- also reachable from tests
