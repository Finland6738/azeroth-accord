-- The client's timer handles (fix of 2026-12-05). On WoW Forever C_Timer.NewTimer and NewTicker return an object that
-- is not a Lua table. Compat took that for "no timer" and returned nil, so a running ticker could not be cancelled and
-- the send queue made a new one at every pass: 113493 passes in 53 seconds in the owner's report, the game at 2 fps.
local function A() return AzerothAccord end

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = "Player-1-0000A001", rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = "Player-1-0000B002", rank = 3, online = true, class = "MAGE", level = 60 },
	} }
end

-- The client's functions as Forever's: they run the timer and give back something that is not a table and that
-- nobody can cancel. Returns the counters and the function that puts the mock's own back.
local function opaqueTimers()
	local realTicker, realTimer = C_Timer.NewTicker, C_Timer.NewTimer
	local made = { tickers = 0, timers = 0 }
	C_Timer.NewTicker = function(seconds, callback, iterations)
		made.tickers = made.tickers + 1
		realTicker(seconds, callback, iterations)
		return 12345
	end
	C_Timer.NewTimer = function(seconds, callback)
		made.timers = made.timers + 1
		realTimer(seconds, callback)
		return 12345
	end
	return made, function() C_Timer.NewTicker, C_Timer.NewTimer = realTicker, realTimer end
end

describe("timer handles of the client", function()
	before_boot(guild)

	it("gives a handle that cancels even when the client's own is not a table", function()
		local made, restore = opaqueTimers()
		local ticks, fired = 0, 0
		local ticker = A().Compat.NewTicker(1, function() ticks = ticks + 1 end)
		local timer = A().Compat.NewTimer(2, function() fired = fired + 1 end)
		truthy(ticker ~= nil and timer ~= nil, "a running timer always has a handle")
		Mock.Advance(3.5)
		eq(ticks, 3)
		eq(fired, 1)
		ticker:Cancel()
		eq(ticker:IsCancelled(), true)
		Mock.Advance(5)
		eq(ticks, 3, "a cancelled ticker does nothing more, whatever the client does with it")
		local late = A().Compat.NewTimer(2, function() fired = fired + 1 end)
		late:Cancel()
		late:Cancel()
		Mock.Advance(5)
		eq(fired, 1, "a cancelled timer never fires")
		restore()
	end)

	it("cancels the client's own timer when it can", function()
		local before = Mock.PendingTimers()
		local timer = A().Compat.NewTimer(30, function() end)
		eq(Mock.PendingTimers(), before + 1)
		timer:Cancel()
		eq(Mock.PendingTimers(), before)
	end)

	it("gives nil only when the client has no timers", function()
		local real = C_Timer.NewTicker
		C_Timer.NewTicker = nil
		eq(A().Compat.NewTicker(1, function() end), nil)
		C_Timer.NewTicker = real
		eq(A().Compat.NewTimer(1, "not a function"), nil)
	end)

	it("runs one ticker for the send queue, not one more at every pass", function()
		local Tr = A().Transport
		Mock.Advance(60)
		local made, restore = opaqueTimers()
		for i = 1, 30 do
			Tr:Send("GUILD", { t = "REC", s = "contacts", r = { { id = "x" .. i } } })
		end
		for _ = 1, 90 do Mock.Advance(1) end
		restore()
		eq(Tr:Pending(), 0, "everything left")
		-- before the fix every pass (five a second) made a ticker, and each new ticker made more
		truthy(made.tickers <= 70, "tickers made for 30 messages: " .. made.tickers)
		eq(#Mock.errors, 0)
	end)

	it("lets only the current ticker run the queue", function()
		local Tr = A().Transport
		Mock.Advance(60)
		local made, restore = opaqueTimers()
		local sent = Tr:Stats().sent
		Tr:Send("GUILD", { t = "REC", s = "contacts", r = { { id = "a" } } })
		Mock.Advance(5)
		eq(Tr:Stats().sent, sent + 1)
		local tickers = made.tickers
		Mock.Advance(120)   -- the tickers the client would not cancel keep firing: they must do nothing
		eq(made.tickers, tickers, "an empty queue makes no ticker")
		restore()
	end)
end)
