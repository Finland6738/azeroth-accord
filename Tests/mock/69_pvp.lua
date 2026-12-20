-- Mock client, part 6f: the battleground queue and the list of battlegrounds (Accord, #524; SPEC-22 §7.6, §9).
--
-- Imitates what Accord reads: GetNumBattlegroundTypes, C_PvP.GetBattlegroundInfo, GetBattlefieldStatus and the event
-- UPDATE_BATTLEFIELD_STATUS; all of them are in the Forever dump. It also has the calls that CHANGE a queue (JoinBattlefield,
-- AcceptBattlefieldPort, C_PvP.JoinBattlefield, LeaveBattlefield): Accord never calls them, and Mock.pvp.changed counts any
-- call, so a test can say that none was made.
--
-- Missing by default (the other tests see a client without it). Configure (kept across Mock.Reload):
--   Mock.pvp.Set{ battlegrounds = { { name = "Warsong Gulch", maxPlayers = 10, mapID = 489, gameType = "Battleground" } } }
--   Mock.pvp.Off()
--   Mock.pvp.Queue(index, status, name)   the state of the queue at `index` ("queued", "confirm", "active", "none") and the
--                                         event
--   Mock.pvp.changed                      calls of a function that changes a queue
local Mock, H = ...
local W = Mock.world

W.pvp = W.pvp or { on = false }
local pvp = W.pvp
Mock.pvp = pvp
pvp.changed = pvp.changed or 0
pvp.queue = pvp.queue or {}

local function copy(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do out[k] = copy(v) end
	return out
end

local function install()
	GetNumBattlegroundTypes = function() return #(pvp.battlegrounds or {}) end
	GetBattlefieldStatus = function(index)
		local q = pvp.queue[index]
		if not q then return "none" end
		return q.status, q.name, 0, 0, 0, 0
	end
	local function change() pvp.changed = pvp.changed + 1 end
	JoinBattlefield = change
	AcceptBattlefieldPort = change
	LeaveBattlefield = change
	C_PvP = {
		GetBattlegroundInfo = function(i) return copy((pvp.battlegrounds or {})[i]) end,
		JoinBattlefield = change,
	}
end

function pvp.Set(config)
	config = config or {}
	pvp.on = true
	pvp.battlegrounds = copy(config.battlegrounds or {})
	install()
end

function pvp.Off()
	pvp.on, pvp.queue = false, {}
	GetNumBattlegroundTypes, GetBattlefieldStatus, C_PvP = nil, nil, nil
	JoinBattlefield, AcceptBattlefieldPort, LeaveBattlefield = nil, nil, nil
end

function pvp.Queue(index, status, name)
	pvp.queue[index] = status and { status = status, name = name } or nil
	Mock.Fire("UPDATE_BATTLEFIELD_STATUS", index)
end

if pvp.on then install() end
