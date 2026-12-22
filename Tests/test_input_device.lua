-- What a member plays with (SPEC-05 §1.1): read from the game, said in the HELLO, the presence reply or, on the new
-- engine, the own `accounts` record; kept for the session for the others, and said in What I share.
local function A() return AzerothAccord end
local function I() return AzerothAccord.InputDevice end

local ME = "Player-1-0000A001"
local BOB = "Player-1-00000B0B"

local function setup(M)
	M.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "MAGE", online = true },
		{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
	} }
end

-- The game says what this client plays with, for the length of `fn`.
local function playing(pad, mouse, fn)
	local oldPad, oldMouse = _G.IsUsingGamepad, _G.IsUsingMouse
	_G.IsUsingGamepad = pad ~= nil and function() return pad end or nil
	_G.IsUsingMouse = mouse ~= nil and function() return mouse end or nil
	local ok, err = pcall(fn)
	_G.IsUsingGamepad, _G.IsUsingMouse = oldPad, oldMouse
	if not ok then error(err, 0) end
end

describe("what a member plays with (SPEC-05 §1.1)", function()
	before_boot(setup)

	it("reads the controller first, then the mouse, and nothing when the game does not say", function()
		playing(true, true, function() eq(I().Read(), I().PAD) end)
		playing(false, true, function() eq(I().Read(), I().MOUSE) end)
		playing(false, false, function() isNil(I().Read()) end)
		playing(nil, nil, function() isNil(I().Read()) end)
	end)

	it("answers for this client's own character with what it plays with now", function()
		playing(true, false, function() eq(I():Of(ME), 1) end)
		playing(false, true, function() eq(I():Of(ME), 2) end)
	end)

	it("says it in What I share", function()
		playing(true, false, function()
			local found
			for _, row in ipairs(A().ShareModel.Describe()) do
				for _, line in ipairs(row.lines or {}) do
					if line:find("controller", 1, true) then found = true end
				end
			end
			truthy(found)
		end)
	end)
end)
