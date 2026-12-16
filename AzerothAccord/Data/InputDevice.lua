-- InputDevice: whether a member plays with a controller or with mouse and keyboard, for the icon of the Roster's Addon
-- column (SPEC-05 §1.1). Lua 5.1.
-- A client only knows its own input, so it says it: `inp` in the HELLO, the BHELLO and the presence reply of today's sync
-- (a client that does not know the field ignores it), and in the character's own `accounts` record on the new engine,
-- where nobody says HELLO. Nothing is saved for the others: what was heard lasts for the session.
--
--   InputDevice.Read()      this client now: InputDevice.PAD, InputDevice.MOUSE, or nil when the game does not say
--   InputDevice:Of(guid)    what that character said last, or nil
local ADDON_NAME, ns = ...
ns = ns or {}
local InputDevice = {}
ns.InputDevice, ns.modules = InputDevice, ns.modules or {}
ns.modules.InputDevice = InputDevice

local type = type

InputDevice.PAD, InputDevice.MOUSE = 1, 2

local heard = {}   -- guid -> PAD or MOUSE

local function known(v) return (v == InputDevice.PAD or v == InputDevice.MOUSE) and v or nil end

function InputDevice.Read()
	local P = ns.Compat and ns.Compat.Player
	local v = P and P.Input()
	if v == "pad" then return InputDevice.PAD end
	if v == "mouse" then return InputDevice.MOUSE end
	return nil
end

-- A HELLO or BHELLO on GUILD, or the presence reply (Net/Sync.lua). One without the field (an older release) forgets.
function InputDevice:Heard(msg, sender, dist)
	local hello = dist == "GUILD" and (msg.t == "HELLO" or msg.t == "BHELLO")
	local reply = dist == "WHISPER" and msg.t == "REC" and ns.Sync and msg.s == ns.Sync.HI_SET
	if not (hello or reply) or type(sender) ~= "string" then return end
	local member = ns.Store and ns.Store:Member(sender)
	if member and member.guid then heard[member.guid] = known(msg.inp) end
end

function InputDevice:Of(guid)
	if type(guid) ~= "string" then return nil end
	local P = ns.Compat and ns.Compat.Player
	if P and guid == P.GUID() then return InputDevice.Read() end
	if ns.Store and ns.Store:OnEngine() then
		local rec = ns.Store:Get("accounts", guid)
		return rec and known(rec.inp) or nil
	end
	return heard[guid]
end

function InputDevice:Reset() heard = {} end

if ns.addon then
	ns.addon.InputDevice = InputDevice
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" then InputDevice:Heard(msg, sender, dist) end
		end)
		ns.Bus:On("GUILD_CHANGED", function() InputDevice:Reset() end)
	end
end
