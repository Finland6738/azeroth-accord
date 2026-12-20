-- QueueNotice: a notice when a battleground (or arena) queue is ready (#524, review I-29; SPEC-22 §9). Lua 5.1.
--
-- UPDATE_BATTLEFIELD_STATUS(index) says that the state of a queue changed; GetBattlefieldStatus(index) says "confirm" while
-- a match is ready and waits for the player [verify on Forever]. That moment is told once, with the notification centre
-- (module "groups", kind "queue"): a chat line and a toast, and the module's sound output when the player turned it on
-- (Settings, Notices; off by default, like every module's). Nothing else.
--
-- The sound: the game's own popup ("ready, enter") plays a sound of its own [verify in the game: the client's default UI
-- has the handler, PVPHelperFrame_OnEvent / PVPReadyDialog_Display, in the Forever dump]. Accord adds no second one: its sound
-- is the existing, optional output of the notice, never on by itself.
-- Accord never accepts, joins or leaves a queue and never enters a battleground: it calls neither JoinBattlefield nor
-- AcceptBattlefieldPort nor any function that changes a queue (Tests/test_queue_notice.lua puts failing versions of them in
-- the client and calls the whole flow).
--
--   QueueNotice:OnStatus(index)   the event; true when a notice was posted
--   QueueNotice.state.confirm     index -> the name of the battleground whose match is ready and was told
local ADDON_NAME, ns = ...
ns = ns or {}
local Q = {}
ns.QueueNotice, ns.modules = Q, ns.modules or {}
ns.modules.QueueNotice = Q

local type, tostring = type, tostring

Q.state = { confirm = {}, told = 0 }

local function compat() return ns.Compat end

function Q.Reset() Q.state = { confirm = {}, told = 0 } end

-- The state of the queue at `index` changed. Posts the notice once for a match that becomes ready, and forgets a queue that
-- is not ready any more, so that the next match is told again.
function Q:OnStatus(index)
	local C, N = compat(), ns.Notify
	if not (C and C.PvP and N and type(index) == "number") then return false end
	local status, name = C.PvP.QueueStatus(index)
	if status ~= "confirm" then
		self.state.confirm[index] = nil
		return false
	end
	if self.state.confirm[index] then return false end
	self.state.confirm[index] = name or true
	local L = ns.L
	local shown = name or L["GRP_QUEUE_THE_BG"]
	local entry = N:Post("groups", "queue", { key = "queue#" .. index .. "#" .. tostring(C.ServerTime()), text = "GRP_NOTICE_QUEUE",
		args = { shown },
		-- a notice held while the player fights or is inside an instance does not come out after the popup is gone
		still = function() return C.PvP.QueueStatus(index) == "confirm" end })
	if entry then self.state.told = self.state.told + 1 end
	return entry ~= nil
end

function Q:DebugLines()
	local n = 0
	for _ in pairs(self.state.confirm) do n = n + 1 end
	return { ("QueueNotice: %d match(es) ready now, %d told"):format(n, self.state.told) }
end

if ns.addon then
	ns.addon.QueueNotice = Q
	ns.EmbedEvents(Q)
	pcall(Q.RegisterEvent, Q, "UPDATE_BATTLEFIELD_STATUS", function(_, index) Q:OnStatus(index) end)
	if ns.Bus then ns.Bus:On("GUILD_CHANGED", function() Q.Reset() end) end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.addon.AddDebugSection then ns.addon:AddDebugSection("QueueNotice", function() return Q:DebugLines() end) end
		end)
	end
end
