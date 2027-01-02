-- The measures of the real client for the new sync engine (Core/Measure.lua, M26.3, SPEC-29 §12.4): started by hand, on a
-- prefix of their own, never in a fight or an instance, numbers only in the saved table.
local function M() return AzerothAccord.Measure end

local BOB, ANN = "Player-1-00000B0B", "Player-1-00000A2A"
local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank or 1, members = {
		{ name = "Bob", rank = 3, guid = BOB }, { name = "Ann", rank = 1, guid = ANN } } }
end
local function output() return table.concat(Mock.PlainOutput(), "\n") end
local function sent(dist)
	local out = {}
	for _, e in ipairs(Mock.chat.SentWithPrefix(M().PREFIX)) do if not dist or e.chatType == dist then out[#out + 1] = e end end
	return out
end
local function runs() return M().DB().runs end

-- The game gives a GUILD or OFFICER packet back to its sender; `keep(n)` says which of them arrive.
local function echoes(change)
	local real = C_ChatInfo.SendAddonMessage
	C_ChatInfo.SendAddonMessage = function(prefix, text, dist, target)
		local code = real(prefix, text, dist, target)
		if code == 0 and prefix == M().PREFIX and (dist == "GUILD" or dist == "OFFICER") then
			local back = text:sub(1, 255)   -- what the client sends of it (H1 of the facts of the kit)
			if change then back = change(back) end
			if back then C_Timer.After(0.1, function() Mock.chat.Receive(prefix, back, dist, "Tester") end) end
		end
		return code
	end
end
-- A bucket of 10 messages refilled by one a second, for each channel but the whisper (the rule of SPEC-29 ENG-V2).
local function throttle()
	local real, left, at = C_ChatInfo.SendAddonMessage, {}, {}
	C_ChatInfo.SendAddonMessage = function(prefix, text, dist, target)
		if prefix == M().PREFIX and dist ~= "WHISPER" then
			local t = GetTime()
			left[dist] = math.min(10, (left[dist] or 10) + (t - (at[dist] or t)))
			at[dist] = t
			if left[dist] < 1 then return Enum.SendAddonMessageResult.AddonMessageThrottle end
			left[dist] = left[dist] - 1
		end
		return real(prefix, text, dist, target)
	end
end

describe("/accord measure", function()
	before_boot(function() guild() end)

	it("is not in the help, says its words, and does nothing by itself", function()
		Mock.ClearOutput()
		Mock.Slash("/accord help")
		falsy(output():find("measure", 1, true))
		Mock.Slash("/accord measure")
		contains(output(), "listen | guild | officer")
		Mock.Advance(600)
		eq(#sent(), 0)
		falsy(C_ChatInfo.IsAddonMessagePrefixRegistered(M().PREFIX), "no prefix until a measure starts")
	end)

	it("guild: the burst, the pace, the codes and the echoes, with a channel of one a second", function()
		throttle()
		echoes()
		Mock.Slash("/accord measure guild")
		Mock.Advance(M().PACE + M().TAIL + 2)
		local r = runs()[1]
		eq(r.kind, "pace"); eq(r.dist, "GUILD"); eq(r.burst, 10, "the reserve")
		truthy(r.perSecond > 0.9 and r.perSecond < 1.1, "one a second: " .. r.perSecond)
		eq(r.echoes, r.burst + r.steady)
		eq(r.codes["0"], r.burst + r.steady)
		truthy(r.codes["3"] > 100, "the tries the client refused")
		for _, e in ipairs(sent()) do eq(#e.message + #M().PREFIX, 255) end
		contains(table.concat(M().DebugLines(), "\n"), "pace GUILD as officer: burst 10")
	end)

	it("at most four packets a second, and only an officer on OFFICER", function()
		Mock.Slash("/accord measure officer")
		Mock.Advance(M().PACE + M().TAIL + 2)
		truthy(#sent("OFFICER") <= M().BURST + M().PACE * 4 + 1)
		eq(runs()[1].dist, "OFFICER")
		Mock.guild.SetMyRank(3)
		Mock.chat.ClearSent()
		Mock.ClearOutput()
		Mock.Slash("/accord measure officer")
		eq(#sent(), 0)
		contains(output(), "only an officer")
	end)

	it("does not start in a fight, in an instance, in a lockdown or without a guild", function()
		local function refused(text)
			Mock.ClearOutput()
			Mock.chat.ClearSent()
			Mock.Slash("/accord measure guild")
			contains(output(), text)
			eq(#sent(), 0)
		end
		Mock.world.inCombat = true refused("in combat") Mock.world.inCombat = false
		Mock.chat.lockdown = true refused("holds messages back") Mock.chat.lockdown = false
		local real = IsInInstance
		IsInInstance = function() return true, "party" end refused("in an instance") IsInInstance = real
		Mock.guild.Leave() refused("guild is not known")
	end)

	it("stops by itself when a fight begins, and keeps what it has with the reason", function()
		Mock.Slash("/accord measure guild")
		Mock.Advance(10)
		Mock.world.inCombat = true
		Mock.Advance(1)
		local n = #sent()
		Mock.Advance(60)
		eq(#sent(), n)
		isNil(M().state.run)
		eq(runs()[1].cut, "you are in combat")
		Mock.world.inCombat = false
	end)

	it("one at a time, and stop ends it", function()
		Mock.Slash("/accord measure guild")
		Mock.ClearOutput()
		Mock.Slash("/accord measure bytes")
		contains(output(), "still running")
		Mock.Slash("/accord measure stop")
		isNil(M().state.run)
		Mock.Slash("/accord measure stop")
		contains(output(), "no measure is running")
	end)

	it("bytes: finds the ones that do not survive, one by one, and the longest message", function()
		echoes(function(text)
			if text:find("\10", 1, true) then return nil end           -- a line break: lost
			return (text:gsub("\200", "?"))                            -- one byte changed on the way
		end)
		Mock.Slash("/accord measure bytes")
		Mock.Advance(200)
		local r = runs()[1]
		eq(r.kind, "bytes"); deepEq(r.lost, { 10 }); deepEq(r.changed, { 200 }); deepEq(r.refused, {})
		eq(r.longest, 255, "the prefix does not count; a longer one is cut by the client, which answers success (H1 of the facts of the kit)")
	end)
end)

describe("the signatures and the noise", function()
	before_boot(function() guild() end)

	it("crypto: times every operation in the executor, with the right answers", function()
		Mock.Slash("/accord measure crypto")
		Mock.Advance(60)
		local r = runs()[1]
		eq(r.kind, "crypto"); eq(r.wrong, 0); eq(r.ops.check.n, M().ROUNDS); eq(r.ops.sign.n, M().ROUNDS)
		notNil(r.ops["check of a key"].step)
		contains(table.concat(M().DebugLines(), "\n"), "0 wrong")
		eq(#sent(), 0, "nothing goes out")
	end)

	it("crypto stops with the command", function()
		Mock.Slash("/accord measure crypto")
		Mock.Slash("/accord measure stop")
		Mock.Advance(30)
		isNil(M().state.run)
	end)

	it("noise: numbers only, one entry for each login, never more than its logins, and off by itself", function()
		M().NOISE_LOGINS = 2
		Mock.Slash("/accord measure noise on")
		Mock.Advance(M().NOISE_READINGS * 0.1 + 5)
		Mock.Reload()
		M().NOISE_LOGINS = 2
		local saved = M().DB().noise
		eq(#saved.logins, 1)
		truthy(saved.logins[1].f:match("^[%d,]+$"))
		truthy(saved.logins[1].m:match("^[%d,]*$"))
		Mock.Advance(10)
		Mock.Reload()
		M().NOISE_LOGINS = 2
		eq(#M().DB().noise.logins, 2)
		M().state.noise = nil
		falsy(M().StartNoise(), "the logins are over")
		eq(M().DB().noise.on, false)
	end)
end)

describe("a measure of two", function()
	before_boot(function() guild() end)

	it("whisper: asks on GUILD who listens, sends to that spelling, and the partner says how many it heard", function()
		Mock.Slash("/accord measure whisper")
		local ask = sent("GUILD")[1]
		local id = ask.message:match("^%?|(%x+)$")
		notNil(id)
		Mock.chat.Receive(M().PREFIX, "L|" .. id, "WHISPER", "Bob-Surname")
		Mock.Advance(M().PACE + 1)
		local got = sent("WHISPER")
		eq(got[1].target, "Bob-Surname")
		eq(got[#got].message, "E|" .. id)
		Mock.chat.Receive(M().PREFIX, "H|" .. id .. "|41", "WHISPER", "Bob-Surname")
		Mock.Advance(M().TAIL + 1)
		eq(runs()[1].echoes, 41)
		eq(runs()[1].dist, "WHISPER")
	end)

	it("nobody listens: says what the other player has to type", function()
		Mock.ClearOutput()
		Mock.Slash("/accord measure clock")
		Mock.Advance(M().FIND + 1)
		contains(output(), "/accord measure listen first")
		eq(#sent("WHISPER"), 0)
	end)

	it("clock: narrows how far the other server clock is", function()
		Mock.Slash("/accord measure clock")
		local id = sent("GUILD")[1].message:match("^%?|(%x+)$")
		Mock.chat.Receive(M().PREFIX, "L|" .. id, "WHISPER", "Bob")
		for _ = 1, 40 do
			Mock.Advance(0.7)
			for _, e in ipairs(sent("WHISPER")) do
				local n = e.message:match("^C|%x+|(%d+)$")
				if n and not e.done then
					e.done = true
					Mock.chat.Receive(M().PREFIX, ("D|%s|%s|%d"):format(id, n, GetServerTime() + 7), "WHISPER", "Bob")
				end
			end
		end
		Mock.Advance(10)
		local r = runs()[1]
		eq(r.kind, "clock"); eq(r.answers, 20)
		truthy(r.low <= 7 and r.high >= 7 and r.high - r.low <= 2, r.low .. " to " .. r.high)
	end)

	it("the partner answers only while it listens, and counts by channel", function()
		Mock.chat.Receive(M().PREFIX, "?|abc123", "GUILD", "Ann")
		eq(#sent(), 0)
		Mock.Slash("/accord measure listen")
		Mock.chat.Receive(M().PREFIX, "?|abc123", "GUILD", "Ann")
		eq(sent("WHISPER")[1].message, "L|abc123")
		for i = 1, 3 do Mock.chat.Receive(M().PREFIX, "P|abc123|" .. i .. "|xx", "OFFICER", "Ann") end
		Mock.chat.Receive(M().PREFIX, "E|abc123", "WHISPER", "Ann")
		eq(sent("WHISPER")[2].message, "H|abc123|3")
		Mock.chat.Receive(M().PREFIX, "C|abc123|4", "WHISPER", "Ann")
		eq(sent("WHISPER")[3].message, ("D|abc123|4|%d"):format(GetServerTime()))
		Mock.Advance(M().LISTEN + 1)
		local r = runs()[1]
		eq(r.kind, "listen"); eq(r.OFFICER, 3); eq(r.GUILD, 0)
		Mock.chat.Receive(M().PREFIX, "?|abc124", "GUILD", "Ann")
		eq(#sent(), 3, "the time is over")
	end)

	it("nonsense on the prefix does no harm", function()
		Mock.Slash("/accord measure listen")
		for _, text in ipairs({ "", "|", "P", "P|", "P|zz|1", "C|12", "D|12|x|y", "E|1|", string.rep("|", 250), "\1\2\3" }) do
			Mock.chat.Receive(M().PREFIX, text, "GUILD", "Ann")
		end
		eq(#Mock.errors, 0)
	end)
end)

describe("watching the guild's sources", function()
	before_boot(function() guild() end)

	it("counts the losses of each source and their length, across a reload, until it is switched off", function()
		Mock.Slash("/accord measure watch on")
		Mock.Advance(30)
		local real = GetGuildInfo
		GetGuildInfo = function() return nil end
		Mock.Advance(8)
		GetGuildInfo = real
		Mock.Advance(5)
		local s = M().DB().watch.sources
		eq(s.rank.n, 1); truthy(s.rank.longest >= 7 and s.rank.longest <= 9, s.rank.longest)
		eq(s.name.n, 0, "the guild club still gives the name"); eq(s.guild.n, 0)
		Mock.Reload()
		Mock.Advance(20)
		eq(M().DB().watch.logins, 2)
		truthy(M().DB().watch.looks > 40)
		contains(table.concat(M().DebugLines(), "\n"), "rank: lost 1 time(s)")
		Mock.Slash("/accord measure watch off")
		local looks = M().DB().watch.looks
		Mock.Advance(30)
		eq(M().DB().watch.looks, looks)
		Mock.Reload()
		Mock.Advance(30)
		eq(M().DB().watch.looks, looks, "off after a login too")
	end)

	it("looks away in a fight and never longer than its days", function()
		Mock.Slash("/accord measure watch on")
		Mock.Advance(5)
		Mock.world.inCombat = true
		local looks = M().DB().watch.looks
		Mock.Advance(20)
		eq(M().DB().watch.looks, looks)
		Mock.world.inCombat = false
		M().DB().watch.till = GetServerTime() + 3
		Mock.Advance(10)
		isNil(M().state.watch)
	end)
end)

describe("without the diagnostics file", function()
	before_boot(function() guild() end)

	it("a login raises nothing (the lean clients of the simulator)", function()
		local sim = Sim.new{ clients = 2, only = function(name) return Sim.lean(name) and not name:find("DiagLog") end }
		sim:advance(30)
		for i = 1, 2 do eq(#sim:client(i).Mock.errors, 0) end
	end)
end)

describe("what stays on disk", function()
	before_boot(function() guild() end)

	it("has no name", function()
		Mock.Slash("/accord measure listen")
		Mock.chat.Receive(M().PREFIX, "?|abc123", "GUILD", "Ann")
		Mock.Slash("/accord measure guild")
		Mock.Advance(1000)
		local function look(v)
			if type(v) == "table" then for k, x in pairs(v) do look(k) look(x) end
			else falsy(tostring(v):find("Ann") or tostring(v):find("Bob") or tostring(v):find("Accord")) end
		end
		look(M().DB())
		eq(#runs(), 2)
	end)
end)
