-- Sync: what the modules and the pages ask of the guild's sync, and its pause (SPEC-02 §4.8, SPEC-29 §6.5, §6.6). Lua 5.1.
--
-- Since M31.5 the guild's sync is the new engine (Engine/, SPEC-29); M25's (SPEC-28) is gone. When the engine starts,
-- Engine/Calls.lua puts its answers in place of the defaults below: who else is here with the addon, a page that opens, the
-- state line of the window, the refresh button. Without it (a vault file of a newer Accord, the demo mode) nobody is here and
-- nothing comes.
--
-- The pause stays here, because the engine asks it (Engine/Live.lua):
--   Paused   in an instance, on a flight and in a vehicle the engine rests: only the raid's sets go on (Engine/Away.lua). A
--            flight or a vehicle is looked at again every RIDE_CHECK seconds, so a lost event never leaves it paused.
--   Holding  in a fight and a random COMBAT_RESUME after it nothing goes out, so the clients of a raid do not all send in the
--            same second. The messages of these types already in Transport's queue wait there (HoldsMessage), unless the
--            player asked for them by hand.
local ADDON_NAME, ns = ...
ns = ns or {}
local Sync = {}
ns.Sync, ns.modules = Sync, ns.modules or {}
ns.modules.Sync = Sync

Sync.COMBAT_RESUME = { 3, 15 }      -- seconds after a fight before anything goes out again
Sync.RIDE_CHECK = 10                -- seconds between two looks while a flight or a vehicle pauses the sync
Sync.CONTROL_CHECK = 1              -- the client may say "on a flight" a moment after its event
Sync.ASK_COOLDOWN = 300             -- seconds before a view asks again for the same set inside an instance (Engine/Calls.lua)
-- the types Transport drops before decoding while paused: what M25's clients still say on their prefix
Sync.PAUSED_TYPES = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, REQ = true, MANIFEST = true, NACK = true }
-- the types that stay in the send queue in a fight
Sync.COMBAT_TYPES = { HELLO = true, BHELLO = true, OHELLO = true, DIGEST = true, REQ = true, REC = true, MANIFEST = true,
	UPGRADE = true, NACK = true }

local state = { paused = false, stats = { pauses = 0, resumes = 0, combatResumes = 0 } }
Sync.state = state   -- for the tests

-- Two types that M25's clients still send on their prefix, decoded so that Net/Upgrade.lua hears them (the others are in Net/Codec.lua).
if ns.Codec then
	ns.Codec:RegisterType("BHELLO", { b = "string" })
	ns.Codec:RegisterType("NACK", { a = "table" })   -- NACK2 (SPEC-28 §6)
end

local function compat() return ns.Compat end
local function now() return compat().Now() end

---------------------------------------------------------------------------------------------------------------------
-- What the engine answers (Engine/Calls.lua); these are the answers without it
---------------------------------------------------------------------------------------------------------------------
function Sync:Peers() return {} end
function Sync:Status() return { peers = 0, paused = state.paused or nil } end
function Sync:Want() return false end
function Sync:Loading() return false end
function Sync:RequestSet() return "nobody" end
function Sync:RequestGuides() return "nobody" end
function Sync:SendToOfficers() return 0 end
function Sync:WantOf() return false end
function Sync:Lacks() return true end   -- nobody can say that the guild has none
function Sync:SendHello() return false end
function Sync:ForgetWaits() end
function Sync:Invalidate() end

---------------------------------------------------------------------------------------------------------------------
-- The pause
---------------------------------------------------------------------------------------------------------------------
-- Why the sync should pause now: "instance", "flight" or "vehicle"; nil when it should not (or outside a guild).
function Sync.PauseReason()
	if not (ns.GuildKey and ns.GuildKey:Current()) then return nil end
	local C = compat()
	if (C.InInstance()) then return "instance" end
	if C.OnTaxi() then return "flight" end
	if C.InVehicle() then return "vehicle" end
	return nil
end

function Sync:Paused() return state.paused == true end
-- true in a fight and in the random pause after it
function Sync:Holding() return compat().InCombat() or (state.calmAt ~= nil and now() < state.calmAt) end

-- Transport.HoldFilter: whether a queued message waits because of a fight. What the player asked for by hand goes.
function Sync.HoldsMessage(item) return Sync.COMBAT_TYPES[item.t] == true and not item.byHand and Sync:Holding() end

-- PLAYER_REGEN_DISABLED / ENABLED. The end of a fight draws the random pause before the sync goes on.
function Sync:OnCombat(started)
	if started then
		state.calmAt = nil
	else
		local r = Sync.COMBAT_RESUME
		state.calmAt = now() + r[1] + (r[2] - r[1]) * math.random()
		state.stats.combatResumes = state.stats.combatResumes + 1
	end
end

local function watchRide()
	if state.rideWatch or not state.paused or state.pauseReason == "instance" then return end
	state.rideWatch = compat().After(Sync.RIDE_CHECK, function()
		state.rideWatch = false
		Sync:UpdatePause()
	end) and true or false
end

-- Reads the instance, the flight and the vehicle again (a loading screen, a new zone, control lost or gained, another guild).
-- Returns whether paused.
function Sync:UpdatePause()
	local reason = Sync.PauseReason()
	local want = reason ~= nil
	state.pauseReason = reason
	if want ~= state.paused then
		state.paused = want
		state.pausedAt = want and now() or nil
		local stat = want and "pauses" or "resumes"
		state.stats[stat] = state.stats[stat] + 1
		if ns.Transport and ns.Transport.PauseTypes then ns.Transport:PauseTypes(want and Sync.PAUSED_TYPES or nil) end
		if ns.Bus then ns.Bus:Emit("SYNC_PAUSED", want) end
	end
	watchRide()
	return want
end

function Sync:DebugLines()
	local s = state.stats
	return { ("Sync pause: %s; paused %d, resumed %d; combat: %s, pauses after a fight %d"):format(
		state.paused and ("PAUSED (%s) for %d s"):format(tostring(state.pauseReason), now() - (state.pausedAt or now())) or "not paused",
		s.pauses, s.resumes, Sync:Holding() and "holding" or "not holding", s.combatResumes) }
end

if ns.addon then
	ns.addon.Sync = Sync
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Sync", function() return Sync:DebugLines() end) end
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Sync:UpdatePause() end) end
	-- an instance is entered and left through a loading screen, a flight takes the control of the character away and gives it
	-- back, a vehicle says so; a fight starts and ends
	ns.EmbedEvents(Sync)
	local function update() Sync:UpdatePause() end
	local function updateTwice()
		Sync:UpdatePause()
		compat().After(Sync.CONTROL_CHECK, update)
	end
	local function vehicle(_, unit) if unit == "player" then updateTwice() end end
	Sync:RegisterEvent("PLAYER_ENTERING_WORLD", update)
	Sync:RegisterEvent("ZONE_CHANGED_NEW_AREA", update)
	Sync:RegisterEvent("PLAYER_CONTROL_LOST", updateTwice)
	Sync:RegisterEvent("PLAYER_CONTROL_GAINED", updateTwice)
	Sync:RegisterEvent("UNIT_ENTERED_VEHICLE", vehicle)
	Sync:RegisterEvent("UNIT_EXITED_VEHICLE", vehicle)
	Sync:RegisterEvent("PLAYER_REGEN_DISABLED", function() Sync:OnCombat(true) end)
	Sync:RegisterEvent("PLAYER_REGEN_ENABLED", function() Sync:OnCombat(false) end)
	if ns.Transport then ns.Transport.HoldFilter = Sync.HoldsMessage end
end
