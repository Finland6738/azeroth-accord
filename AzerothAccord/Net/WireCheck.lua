-- WireCheck: /accord debug wire, a long message to yourself (M38.3, ADR 0061). Lua 5.1.
-- It whispers about 6 KB that compression cannot shorten to the player's own character, by the way of every other message
-- (Codec, Transport and its queue), and says whether it came back whole, damaged or not at all. Nothing of it is kept or
-- saved, and it never goes to the Bus: Transport hands the message of the type WIRE only to WireCheck.OnEcho, and only when
-- this character sent it. Its lines are in English, as those of /accord debug are.
local ADDON_NAME, ns = ...
ns = ns or {}
local WireCheck = {}
ns.WireCheck, ns.modules = WireCheck, ns.modules or {}
ns.modules.WireCheck = WireCheck

local floor, char, concat = math.floor, string.char, table.concat

WireCheck.TYPE = "WIRE"
WireCheck.BYTES = 4500      -- about 6 KB of text on the wire (Base64)
WireCheck.TIMEOUT = 60      -- seconds

if ns.Codec then ns.Codec:RegisterType(WireCheck.TYPE, { d = "string", n = "number" }) end

local running               -- { n, data, started, item, timer } while a check runs
local runs = 0

local function say(text)
	if ns.addon and ns.addon.Print then ns.addon:Print("wire check: " .. text) end
end

-- Bytes with no pattern (its own generator: math.random is not touched).
local function noise(len, seed)
	local out, x = {}, seed % 2147483646 + 1
	for i = 1, len do
		x = x * 16807 % 2147483647
		out[i] = char(floor(x / 1024) % 256)
	end
	return concat(out)
end

local function finish(text)
	local run = running
	running = nil
	if run.timer then run.timer:Cancel() end
	if run.item then ns.Transport:Cancel(run.item) end   -- still in the queue: it must not leave any more
	say(text)
end

local function elapsed() return ns.Compat.Now() - running.started end

-- Why the check cannot start, or nil.
local function refusal()
	if running then return "one is already running" end
	if ns.Demo and ns.Demo:IsActive() then return "not in demo mode, nothing is sent there" end
	if ns.Compat.InCombat() then return "not during a fight, try after it" end
	if ns.Transport.Blocked() then return "the chat is closed to addons now, try later" end
	return nil
end

function WireCheck.Run()
	local why = refusal()
	if why then return say(why) end
	local C = ns.Compat
	runs = runs + 1
	local run = { n = runs, started = C.Now(), data = noise(WireCheck.BYTES, floor(C.Now() * 1000) + runs) }
	running = run
	local item, reason = ns.Transport:Send("WHISPER", { t = WireCheck.TYPE, n = run.n, d = run.data }, {
		target = C.Player.FullName(),
		onFail = function(failed)
			if running == run then
				run.item = nil
				finish("not sent (" .. tostring(failed) .. ")")
			end
		end,
		onSent = function() if running == run then run.item = nil end end,
	})
	if running ~= run then return end   -- it failed at once
	if not item then return finish("not sent (" .. tostring(reason) .. ")") end
	run.item = item
	run.timer = C.NewTimer(WireCheck.TIMEOUT, function()
		if running ~= run then return end
		run.timer = nil
		finish(("not arrived in %d seconds"):format(WireCheck.TIMEOUT))
	end)
	say(("sent %.1f KB to yourself, waiting for it to come back"):format(item.size / 1024))
end

-- The text of a WIRE message this character sent to itself, as it arrived (Net/Transport.lua).
function WireCheck.OnEcho(text)
	if not running then return end
	local msg = ns.Codec:Decode(text)
	if msg and msg.n ~= running.n then return end   -- the late one of an earlier check
	local whole = msg ~= nil and msg.d == running.data
	running.item = nil
	finish((whole and "whole" or "damaged") .. (", after %.1f seconds"):format(elapsed()))
end

if ns.Transport then ns.Transport.SelfCheck = WireCheck.OnEcho end
if ns.addon then ns.addon.WireCheck = WireCheck end
