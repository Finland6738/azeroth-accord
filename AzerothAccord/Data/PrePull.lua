-- PrePull: a line for the player alone when a ready check starts in a guild raid (#516, review I-21; SPEC-13 §12). Lua 5.1.
--
-- READY_CHECK in a guild raid: the lowest durability of what the character wears and, of a flask or food that Accord
-- knows, how long it still lasts. Said only when there is something to say (a worn item below LOW_DURABILITY percent or
-- broken, a known flask or food that ends within SOON seconds), and silent otherwise, outside a guild raid, and when
-- the notification centre is off.
--
-- LOCAL ONLY. Nothing is sent, nothing is said to the group or the guild, nothing about another player is read or shown
-- (only the player's own durability and own helpful auras), no chat message to others, and the notice is never kept in
-- the saved variables (`session`). The group is read only to know whether this is a guild raid.
--
-- GUILD RAID: the rule the guild security already has (SPEC-26 §3.8, Q214, Cross.IsGuildRaid): the player is in a raid
-- group of at least RAID_MIN people with at least 10 guild members in it, or at least half of the group. A member the
-- client hides (a secret GUID) counts as unknown, so the rule can only say no: silence, never a wrong line.
--
-- FLASK AND FOOD, WITHOUT THE LANGUAGE. The dump has no marker that tells a flask or food aura from another one (the
-- AuraData fields are the name, the spell id, the duration and flags that say nothing of the kind; the spell and item
-- calls do not either). The name depends on the language, so a SPELL ID is the only way, and a list of ids is only as
-- complete as its author knows the client. So a flask or food is shown only when it is POSITIVELY recognised (its id is in
-- FLASKS or FOODS) and ends soon; its absence is never stated, because an unlisted flask would be reported as missing
-- (SPEC-10 Q332). The ids in FLASKS are the four flasks of the original game [verify on Forever]; FOODS is empty until
-- the owner reads the ids in the game (docs/checklists/issue-516-prepull-check.md).
--
-- AURAS THAT ARE SECRET. In combat or an instance the client may hide aura data (C_Secrets.ShouldAurasBeSecret, a secret
-- field): the line then says "flask and food: not readable now", never "missing", and only when it is said anyway.
--
-- The notice goes through the notification centre (module "prepull", kind "check": a chat line, a toast and a sound by the
-- player's own choice of the module). Unlike the others it is NOT held by an instance (`inInstance`: a ready check is a
-- raid thing and the raid is mostly inside one), but it is held by a fight and the player's quiet hours, and it does not
-- come out once the ready check is over (`still`).
--
--   PrePull:Parts() -> { text, ... } what the line says now (a list of already translated pieces), unreadable (bool)
--   PrePull:IsGuildRaid() -> bool
--   PrePull:OnReadyCheck() -> the entry posted, or nil;  PrePull:OnFinished()
local ADDON_NAME, ns = ...
ns = ns or {}
local P = {}
ns.PrePull, ns.modules = P, ns.modules or {}
ns.modules.PrePull = P

local type, ipairs, pcall, tostring = type, ipairs, pcall, tostring
local ceil = math.ceil

P.MODULE = "prepull"
P.FEATURE = "personal"
P.LOW_DURABILITY = 25   -- percent: a worn item below this is said
P.SOON = 10 * 60        -- seconds: a known flask or food that ends within this is said
P.RAID_MIN = 10         -- people: a raid group smaller than this is no raid
P.SESSION = 3600        -- seconds the notice stays in the history (never saved)

-- Spell ids of the auras of a flask and of food; see the header. Positive recognition only.
P.FLASKS = { [17626] = true, [17627] = true, [17628] = true, [17629] = true }   -- Titans, Distilled Wisdom, Supreme Power, Chromatic Resistance
P.FOODS = {}

local state
local function resetState()
	state = { checking = false, checks = 0, raids = 0, told = 0, quiet = 0, unreadable = 0 }
	P.state = state
end
resetState()

local function compat() return ns.Compat end
local function L(key) return (ns.L and ns.L[key]) or key end

function P.Enabled()
	return ns.Features ~= nil and ns.Features.On(P.FEATURE)
end

-- The guild raid rule (see the header).
function P:IsGuildRaid()
	local C, X = compat(), ns.SecurityCross
	if not (C and X and X.IsGuildRaid and ns.CoPlay and ns.CoPlay.GuildMembersInGroup) then return false end
	if not (C.Group.InRaid() and ns.GuildKey and ns.GuildKey:Current()) then return false end
	local size = C.Group.Size()
	if size < P.RAID_MIN then return false end
	local list = ns.CoPlay:GuildMembersInGroup()
	return X.IsGuildRaid(#list, size)
end

-- The longest time left of an aura of `set` (seconds), or nil when none of them is on.
local function longest(auras, set)
	local best
	for _, a in ipairs(auras) do
		if set[a.id] and a.left and (best == nil or a.left > best) then best = a.left end
	end
	return best
end

local function minutes(seconds) return math.max(1, ceil(seconds / 60)) end

-- What the line says now: { piece, ... } (translated) and whether the auras could not be read. A piece is there only when
-- it is a thing to look at.
function P:Parts()
	local C = compat()
	local parts, unreadable = {}, false
	local low = C and C.Gear and C.Gear.Lowest()
	if low ~= nil then
		if low <= 0 then
			parts[#parts + 1] = L("PP_BROKEN")
		elseif low < P.LOW_DURABILITY then
			parts[#parts + 1] = L("PP_DURABILITY"):format(low)
		end
	end
	local auras, why, hidden = nil, nil, 0
	if C and C.Auras then auras, why, hidden = C.Auras.Player() end
	if auras then
		local flask, food = longest(auras, P.FLASKS), longest(auras, P.FOODS)
		if flask and flask < P.SOON then parts[#parts + 1] = L("PP_FLASK"):format(minutes(flask)) end
		if food and food < P.SOON then parts[#parts + 1] = L("PP_FOOD"):format(minutes(food)) end
		unreadable = (hidden or 0) > 0
	else
		unreadable = true
	end
	return parts, unreadable
end

-- A ready check began. Posts the line when it is a guild raid and there is something to say.
function P:OnReadyCheck()
	state.checking = true
	state.checks = state.checks + 1
	if not P.Enabled() then return nil end
	if not self:IsGuildRaid() then return nil end
	state.raids = state.raids + 1
	local parts, unreadable = self:Parts()
	if unreadable then state.unreadable = state.unreadable + 1 end
	if #parts == 0 then
		state.quiet = state.quiet + 1   -- everything is fine, or nothing can be said for certain: silence
		return nil
	end
	if unreadable then parts[#parts + 1] = L("PP_UNREADABLE") end
	local N, C = ns.Notify, compat()
	if not (N and N.Post) then return nil end
	local entry = N:Post(P.MODULE, "check", { key = "ready#" .. tostring(C.ServerTime()), text = "PP_NOTICE",
		args = { table.concat(parts, "; ") },
		-- a held line does not come out after the ready check is over
		still = function() return state.checking end })
	if entry then state.told = state.told + 1 end
	return entry
end

function P:OnFinished() state.checking = false end

function P.Reset() resetState() end

-- Counts only: never a value of the character (SPEC-09 §6).
function P:DebugLines()
	return { ("Pre-pull: %d ready check(s), %d in a guild raid, %d told, %d silent, %d with auras not readable"):format(
		state.checks, state.raids, state.told, state.quiet, state.unreadable) }
end

if ns.Notify then
	ns.Notify:Register(P.MODULE, { label = "PP_TITLE", order = 57, feature = P.FEATURE,
		-- a moment of the raid: never kept in the saved variables
		session = P.SESSION,
		open = function() end,
		kinds = { { id = "check", level = "normal", inInstance = true } } })
end

if ns.addon then
	ns.addon.PrePull = P
	ns.EmbedEvents(P)
	pcall(P.RegisterEvent, P, "READY_CHECK", function() pcall(P.OnReadyCheck, P) end)
	pcall(P.RegisterEvent, P, "READY_CHECK_FINISHED", function() P:OnFinished() end)
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() P.Reset() end) end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Pre-pull", function() return P:DebugLines() end) end
		end)
	end
end
