-- Our side of the kit's mock client (M43.3, ADR 0067). The harness built that client just before this file, in `Mock` and in the
-- game's globals: the Lua of the client, clock, timers, frames, fonts, controls, animations (AzerothAccord/Libs/AzerothKit/Mock,
-- facts in its docs/client-facts.md). This file adds what our tests ask of it and it does not have; the files after it give the
-- guild, the bank, the roster and the other data of this addon, and take the place of its small answers on units.
--
-- The addon runs in the plain globals, where a missing name is nil as in the game, and not in the kit's strict environment: Accord
-- asks for many functions that a client may lack. The tables of the client (C_Timer, Enum, string, bit, ...) and the widgets stay
-- strict: what is not there is an error. OPTIONAL below names the members that our code asks for first and does without.
--
-- State that lives through Mock.Reload (the clock, the lines of the chat, the errors) is in Mock.world, as for the other files.
local Mock, H = ...
local W = Mock.world
local ui = Mock.ui
local records = ui.records

Mock.Use("encoding")
Mock.addonName = H.addonName
Mock.MayAsk(unpack(H.optionalNames))

-- The events: those of the dump when Python found it, else any name (the kit knows only those of the interfaces it serves).
Mock.validEvents = H.validEvents
if H.validEvents then
	for name in pairs(H.validEvents) do Mock.KnowEvent(name) end
else
	local frame, fire = ui.Frame.methods, Mock.Fire
	for _, method in ipairs({ "RegisterEvent", "RegisterUnitEvent" }) do
		local register = frame[method]
		frame[method] = function(self, event, ...)
			if type(event) == "string" then Mock.KnowEvent(event) end
			return register(self, event, ...)
		end
	end
	function Mock.Fire(event, ...)
		Mock.KnowEvent(event)
		return fire(event, ...)
	end
end

-- The clock ---------------------------------------------------------------------------------------------------------------------
-- A new client of the kit starts at GetTime() == 1000 on 2026-01-01. Ours goes on from the clock of the world: a /reload does not move
-- it. W.clock = { now = GetTime(), offset = the date less `now` }.
--   Mock.SetTime(now)   only while the character is out of the game: the next login starts there
W.clock = W.clock or { now = 1000, offset = 1767225600 - 1000 }
local clock = W.clock
local setServerTime = Mock.SetServerTime
local building = true    -- until the files of the addon are loaded: no timer and no frame can hear the time jump
local function now() return Mock.Now() / 1e6 end
local function catchUp()
	local behind = clock.now - now()
	if behind > 0 then Mock.Advance(behind, behind) end
	setServerTime(clock.offset + clock.now)
end
catchUp()

function Mock.SetServerTime(epoch)
	if building or not clock.staged then clock.now = now() end
	clock.offset = epoch - clock.now
	setServerTime(epoch)
end
function Mock.SetTime(to)
	clock.now = to
	if building then return catchUp() end
	assert(Mock.player.loggedIn == false, "Mock.SetTime: only while the character is out of the game")
	clock.staged = true
end
-- For the harness: the files of the addon come now; the client is about to be built again.
function Mock.Built() building = false end
function Mock.KeepClock()
	if not clock.staged then clock.now = now() end
	clock.staged = nil
end

-- It goes on a little at every look (a ten-thousandth of a ms), as a computer's does: Jobs of azeroth-lib does not trust a clock that
-- stands still, and gives way at every yield. The kit's stands still inside a frame.
local profile, looks = debugprofilestop, 0
function debugprofilestop() looks = looks + 1 return profile() + looks * 1e-4 end

-- Real (CPU) seconds, for the performance budgets of the tests; FineClock is the clock on the wall, for parts of a millisecond (on
-- Windows RealClock moves by a whole one), and counts the time another program took: measure more than once and take the best.
function Mock.RealClock() return H.os.clock() end
function Mock.FineClock() return H.fineclock and H.fineclock() or H.os.clock() end
-- The same in ms: for a test that gives it to debugprofilestop, so that the slices of the Executor are real ones.
function Mock.CpuMs() return H.os.clock() * 1000 end

-- Runs the OnUpdate scripts once, as a frame does, and moves no time and no timer.
local updaters, listed = {}, {}
ui.watchers[#ui.watchers + 1] = function(record, name)
	if name == "OnUpdate" and not listed[record] then
		listed[record] = true
		updaters[#updaters + 1] = record.object
	end
end
function Mock.RunOnUpdate(elapsed)
	for _, widget in ipairs({ unpack(updaters) }) do
		if ui.has(widget, "OnUpdate") and ui.visible(widget) then ui.run(widget, "OnUpdate", elapsed) end
	end
end

-- Errors and hooks --------------------------------------------------------------------------------------------------------------
W.errors = W.errors or {}
Mock.errors = W.errors
-- Runs fn(...) as the client runs the function of an addon: an error is written down, not raised. Returns ok, results.
Mock.safecall, Mock.pcall = Mock.Run, Mock.Run

-- Every wrapper that hooksecurefunc installs is in Mock.secureHooks (M1.8): a test can tell a field it changed (allowed, ADR 0003)
-- from a Blizzard function that the addon replaced (never allowed).
Mock.secureHooks = setmetatable({}, { __mode = "k" })
local hook = hooksecurefunc
function hooksecurefunc(holder, name, ...)
	hook(holder, name, ...)
	if type(holder) == "table" then Mock.secureHooks[holder[name]] = true else Mock.secureHooks[_G[holder]] = true end
end

function issecure() return true end
function issecurevariable() return true end
-- A test says W.inCombat = true; what the kit does with protected frames in a fight needs its own Mock.EnterCombat().
local lockdown = InCombatLockdown
function InCombatLockdown() return W.inCombat == true or lockdown() end
function GetFramerate() return 60 end

-- A value that the client hides, for the files that hand one out where a test asks for it (Mock.group.secretGUIDs, ...).
Mock.SECRET = Mock.Secret("something hidden")

-- Lua ---------------------------------------------------------------------------------------------------------------------------
-- The client has no math.randomseed; tests and the simulator that want a fixed sequence use this one.
Mock.randomseed = H.randomseed

-- What a file of the addon reads with loadstring runs where the addon does.
local plainLoadstring = H.loadstring
function loadstring(source, name)
	local chunk, err = plainLoadstring(source, name)
	if chunk then setfenv(chunk, _G) end
	return chunk, err
end

-- The client's `bit` of today gives numbers from 0 to 2^32 - 1, as the kit's. Mock.UseBit("signed") puts a build that gives those over
-- 2^31 as negative ones, so that code is tested under both; Mock.UseBit("unsigned") goes back. Python does the bits of both when the
-- runner offers it: the simulator makes millions of hashes.
do
	local kit = bit
	local MOD, TOP = 4294967296, 2147483648
	local function same(x) return x end
	local function signed(x) return x >= TOP and x - MOD or x end
	local function word(x) return x % MOD end
	local function build(norm)
		local out = {}
		for name, code in pairs({ band = 1, bor = 2, bxor = 3 }) do
			local native, two = H.bitop, kit[name]
			out[name] = function(first, ...)
				local acc = math.floor(first) % MOD
				for i = 1, select("#", ...) do
					local other = math.floor((select(i, ...))) % MOD
					if native then acc = native(code, acc, other) else acc = two(acc, other) end
				end
				return norm(acc)
			end
		end
		for _, name in ipairs({ "bnot", "lshift", "rshift", "arshift" }) do
			local one = kit[name]
			out[name] = function(x, n) return norm(one(word(x), n)) end
		end
		out.mod = function(x, y) return norm(word(kit.mod(signed(word(x)), y))) end
		return Mock.Namespace("bit", out)
	end
	function Mock.UseBit(variant)
		assert(variant == "unsigned" or variant == "signed", "Mock.UseBit: unsigned or signed")
		bit = build(variant == "signed" and signed or same)
		Mock.bitVariant = variant
		return bit
	end
	Mock.UseBit("unsigned")
end

-- Enumerations. Not in the dump: the values are the retail ones (the spec records 3, 7 and 8 as observed on Forever).
Enum.SendAddonMessageResult = {
	Success = 0, InvalidPrefix = 1, InvalidMessage = 2, AddonMessageThrottle = 3, InvalidChatType = 4,
	NotInGroup = 5, TargetRequiresGuild = 6, InvalidChannel = 7, ChannelThrottle = 8, GeneralError = 9,
	AddOnMessageLockdown = 11, TargetOffline = 12,
}
Enum.RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1, InvalidPrefix = 2, MaxPrefixes = 3 }

-- What the kit leaves out of its encoding because no addon uses it (its docs/mock-on-accord.md). Tests/test_mock.lua and test_compat.lua do.
Enum.Base64Variant = { Standard = 0, StandardUrlSafe = 1 }
function C_EncodingUtil.EncodeHex(source)
	return (source:gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end
function C_EncodingUtil.DecodeHex(source)
	if #source % 2 ~= 0 or source:find("[^%x]") then error("C_EncodingUtil.DecodeHex: invalid hex string", 2) end
	return (source:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end))
end

-- The lines of the chat ---------------------------------------------------------------------------------------------------------
-- print() and the chat frames (20_kit_widgets.lua) write to Mock.output (colour codes kept), never to the console.
W.output = W.output or {}
Mock.output = W.output

function Mock.Strip(text)
	return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("||", "|"))
end

-- The lines printed so far without colour codes.
function Mock.PlainOutput()
	local lines = {}
	for i, line in ipairs(W.output) do lines[i] = Mock.Strip(line) end
	-- `/accord debug` shows its report in the copy box (M5.4), not in the chat: the open box counts as output
	local addon = _G.AzerothAccord
	local box = addon and addon.DiagnosticsBox
	if box and box.IsShown and box:IsShown() and box:GetText() then
		for line in (box:GetText() .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
	end
	return lines
end

-- The words of a status line, without the picture of its tone that Widgets.Say puts before them (ui-style §9.10).
function said(fs)
	local text = fs:GetText()
	return text and (text:gsub("^|T.-|t ", ""))
end
