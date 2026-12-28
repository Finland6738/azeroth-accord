-- /accord debug wire (M38.3, ADR 0061): a long whisper to oneself, by the way of every other message. It says whole,
-- damaged or not arrived, refuses when nothing can be sent, is ignored by another client, keeps and saves nothing; the
-- counters of Comm are in the section Transport of /accord debug, with and without the library.
local PREFIX = "AzAccord2"
local function A() return AzerothAccord end
local function Tr() return A().Transport end
local ME = "Testchar"

local function printed(part)
	for _, line in ipairs(Mock.PlainOutput()) do
		if line:find(part, 1, true) then return line end
	end
	return nil
end

local function start()
	Mock.Advance(8)
	Mock.ClearOutput()
	Mock.chat.sent = {}
	A():OnSlashCommand("debug wire")
	Mock.Advance(5)
end

local function pieces() return Mock.chat.SentWithPrefix(PREFIX) end

-- what the client gives back of the pieces that left, one changed or left out by `fn`
local function echo(sender, fn, dist)
	for i, e in ipairs(pieces()) do
		local text = e.message
		if fn then text = fn(i, text) end
		if text then Mock.chat.Receive(PREFIX, text, dist or "WHISPER", sender or ME) end
	end
end

local function results()
	local n = 0
	for _, line in ipairs(Mock.PlainOutput()) do
		if line:find("whole", 1, true) or line:find("damaged", 1, true) or line:find("not arrived", 1, true) then n = n + 1 end
	end
	return n
end

describe("/accord debug wire", function()
	it("whispers about 6 KB to the player's own character, through the queue", function()
		start()
		local out = pieces()
		truthy(#out > 20, #out .. " pieces")
		local bytes = 0
		for _, e in ipairs(out) do
			eq(e.chatType, "WHISPER")
			eq(e.target, ME)
			bytes = bytes + #e.message
		end
		truthy(bytes > 5900 and bytes < 6500, bytes .. " bytes: compression did not shorten it")
		eq(Tr():Stats().sentBy.WHISPER, 1)
		truthy(printed("to yourself"))
		eq(results(), 0)
	end)

	it("says whole, with the seconds, when it comes back", function()
		local got = 0
		A().Bus:On("NET_MESSAGE", function() got = got + 1 end)
		start()
		Mock.Advance(2)
		echo()
		truthy(printed("whole, after "))
		eq(results(), 1)
		eq(got, 0, "it never goes to the Bus")
		eq(Tr():Stats().echoes, 1)
		Mock.Advance(70)
		eq(results(), 1, "no timeout afterwards")
		eq(#Mock.errors, 0)
	end)

	it("says damaged when the text that comes back is another one", function()
		start()
		echo(ME, function(i, text)
			if i ~= 3 then return text end
			return text:sub(1, 10) .. (text:sub(11, 11) == "A" and "B" or "A") .. text:sub(12)
		end)
		truthy(printed("damaged, after "))
		eq(results(), 1)
		eq(#Mock.errors, 0)
	end)

	it("says damaged when a piece in the middle is lost", function()
		start()
		echo(ME, function(i, text) return i ~= 4 and text or nil end)
		truthy(printed("damaged, after "))
		eq(#Mock.errors, 0)
	end)

	it("says not arrived after 60 seconds", function()
		start()
		Mock.Advance(50)
		eq(results(), 0)
		Mock.Advance(10)
		truthy(printed("not arrived in 60 seconds"))
		echo()
		eq(results(), 1, "a late one says nothing")
		eq(#Mock.errors, 0)
	end)

	it("a second call while one is running says so and sends nothing", function()
		start()
		local sent = #pieces()
		A():OnSlashCommand("debug wire")
		Mock.Advance(5)
		truthy(printed("one is already running"))
		eq(#pieces(), sent)
		echo()
		truthy(printed("whole, after "))
		Mock.ClearOutput()
		A():OnSlashCommand("debug wire")
		truthy(printed("to yourself"), "after the answer it runs again")
	end)

	it("the late answer of an earlier run does not end the next one", function()
		start()
		local old = {}
		for i, e in ipairs(pieces()) do old[i] = e.message end
		Mock.Advance(60)
		Mock.ClearOutput()
		Mock.chat.sent = {}
		A():OnSlashCommand("debug wire")
		Mock.Advance(5)
		for _, text in ipairs(old) do Mock.chat.Receive(PREFIX, text, "WHISPER", ME) end
		eq(results(), 0)
		echo()
		truthy(printed("whole, after "))
	end)

	it("is not sent again after a /reload", function()
		Mock.Advance(8)
		Tr().HoldFilter = function() return true end   -- it waits in the queue
		A():OnSlashCommand("debug wire")
		eq(Tr():Pending("WHISPER"), 1)
		eq(Tr():SaveQueue(), 0)
	end)
end)

describe("/accord debug wire refuses", function()
	local function refused(part)
		Mock.ClearOutput()
		Mock.chat.sent = {}
		A():OnSlashCommand("debug wire")
		truthy(printed(part), part)
		eq(#Mock.PlainOutput(), 1, "one line")
		eq(Tr():Pending(), 0)
		Mock.Advance(70)
		eq(#pieces(), 0)
		eq(results(), 0)
	end

	it("in demo mode", function()
		Mock.Advance(8)
		A():OnSlashCommand("demo")
		truthy(A().Demo:IsActive())
		refused("demo mode")
	end)

	it("in a fight", function()
		Mock.Advance(8)
		Mock.world.inCombat = true
		refused("during a fight")
		Mock.world.inCombat = false
	end)

	it("while the chat is closed", function()
		Mock.Advance(8)
		Mock.chat.lockdown = true
		refused("chat is closed")
		Mock.chat.lockdown = false
	end)

	it("and says why when the message cannot leave", function()
		Mock.Advance(8)
		Mock.ClearOutput()
		LibStub.libs["AzerothLib-Comm-1.0"] = nil
		A():OnSlashCommand("debug wire")
		Mock.Advance(5)
		truthy(printed("not sent (nolib)"))
		Mock.Advance(70)
		eq(results(), 0)
		eq(#Mock.errors, 0)
	end)
end)

describe("the message of another character", function()
	it("is ignored: no answer, nothing to the Bus, no error", function()
		start()
		local got = 0
		A().Bus:On("NET_MESSAGE", function() got = got + 1 end)
		Mock.ClearOutput()
		echo("Other")
		echo("Other", nil, "GUILD")
		eq(got, 0)
		eq(results(), 0)
		eq(Tr():Stats().rxReasons.wire, 2)
		eq(#Mock.errors, 0)
		echo()
		truthy(printed("whole, after "), "one's own still counts")
	end)

	it("is refused as an unknown type, not an error, by a version that does not know it", function()
		start()
		local whole = {}
		for i, e in ipairs(pieces()) do whole[i] = e.message end
		local text = table.concat(whole):gsub("[\001\002\003]", "")
		A().Codec.SCHEMA.WIRE = nil
		local msg, reason = A().Codec:Decode(text)
		isNil(msg)
		eq(reason, "type")
		eq(#Mock.errors, 0)
	end)
end)

describe("the counters of Comm in /accord debug", function()
	local function lines() return table.concat(Tr():DebugLines(), "\n") end

	it("are there for both prefixes, numbers only", function()
		start()
		echo()
		local text = lines()
		contains(text, "comm " .. PREFIX .. ": sent 1,")
		contains(text, "comm " .. PREFIX .. ": received 1,")
		contains(text, "comm AzAccord: sent 0,")
		falsy(text:find(ME, 1, true))
	end)

	it("count a message over the largest one, which rejected (size) does not see", function()
		for _, piece in ipairs(Tr().Frame(("x"):rep(A().Codec.MAX_TEXT + 1))) do
			Mock.chat.Receive(PREFIX, piece, "GUILD", "Other")
		end
		contains(lines(), "oversize 1,")
	end)

	it("say that the library is missing, without raising", function()
		LibStub.libs["AzerothLib-Comm-1.0"] = nil
		contains(lines(), "comm: the library is not there")
		A():OnSlashCommand("debug")
		eq(#Mock.errors, 0)
	end)
end)
