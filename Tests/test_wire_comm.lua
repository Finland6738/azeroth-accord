-- The long messages through AzerothLib-Comm-1.0 (M38.2, ADR 0061): the bytes on the wire are those of AceComm-3.0, which
-- the older versions of Accord run, and of the code that Net/Transport.lua had until v1.0.4; two long messages of one client
-- arrive whole when the client limits them; what never ends is forgotten; without the library nothing raises.
-- AceComm is not in the addon any more: these tests load it by themselves, from the same Ace3 folder.
local PREFIX = "AzAccord2"
local V1_PREFIX = "AzAccord"
local function Tr() return AzerothAccord.Transport end
local function Codec() return AzerothAccord.Codec end
local function Comm() return LibStub("AzerothLib-Comm-1.0") end

local function loadAceComm()
	assert(loadstring(Mock.ReadAddonFile("Libs/Ace3/AceComm-3.0/AceComm-3.0.lua"), "@AceComm-3.0.lua"))()
	return LibStub("AceComm-3.0")
end

-- `len` characters without order: printable ones, or with `every` all the bytes, which no compression makes shorter
local function noise(len, seed, every)
	local out, x = {}, seed * 7919 + 17
	for i = 1, len do
		x = x * 16807 % 2147483647
		out[i] = string.char(every and math.floor(x / 1024) % 256 or 33 + math.floor(x / 1024) % 89)
	end
	return table.concat(out)
end

-- Texts of 0 to 3000 bytes, starting with a letter and with each of the bytes 1 to 10: 1 to 9 mean something on the wire.
local function eachText(step, fn)
	for len = 0, 3000, step do
		local body = noise(len, len)
		for lead = 0, 10 do fn((lead > 0 and string.char(lead) or "") .. body) end
	end
	-- and around every length where a piece more begins, for the two sizes of a piece
	for _, limit in ipairs({ 255, 255 - #PREFIX }) do
		for len = limit - 1, 3000, limit - 1 do
			for near = len - 2, len + 3 do
				local body = noise(near - 1, near)
				for _, lead in ipairs({ "A", "\001", "\004", "\009" }) do fn(lead .. body) end
			end
		end
	end
end

local function receive(pieces, sender, dist)
	for _, piece in ipairs(pieces) do Mock.chat.Receive(PREFIX, piece, dist or "GUILD", sender) end
end

describe("the same bytes as before", function()
	it("AceComm and the library cut every text in the same pieces", function()
		local AceComm = loadAceComm()
		local cut
		ChatThrottleLib.SendAddonMessage = function(_, _, _, piece) cut[#cut + 1] = piece end
		local texts, different = 0, 0
		eachText(7, function(text)
			cut = {}
			AceComm:SendCommMessage(PREFIX, text, "GUILD")
			local ours = Comm().Frame(text, 255)   -- AceComm leaves no room for the prefix
			texts = texts + 1
			if #ours ~= #cut or table.concat(ours, "\0|") ~= table.concat(cut, "\0|") then different = different + 1 end
		end)
		truthy(texts > 4700, texts .. " texts")
		eq(different, 0)
	end)

	it("Transport.Frame gives the pieces that v1.0.4 gave", function()
		local pieces, sum = 0, 5381
		for len = 0, 3000, 7 do
			local body = noise(len, len)
			for lead = 0, 10 do
				for _, piece in ipairs(Tr().Frame((lead > 0 and string.char(lead) or "") .. body)) do
					pieces = pieces + 1
					for i = 1, #piece do sum = (sum * 33 + piece:byte(i)) % 4294967296 end
					sum = (sum * 33 + 256) % 4294967296
				end
			end
		end
		eq(pieces, 31304)   -- both numbers come from the code of v1.0.4
		eq(sum, 2696285344)
	end)

	it("what leaves is what Frame says, on both prefixes", function()
		Mock.guild.Set({ name = "G" })
		Mock.Advance(6)
		local long, results = noise(1000, 5), {}
		local function done(result) results[#results + 1] = result end
		Tr().wire("NORMAL", long, "GUILD", nil, done)
		Tr().wire("BULK", Codec().UPGRADE_TEXT, "GUILD", nil, done, V1_PREFIX)
		Mock.Advance(5)
		deepEq(results, { 0, 0 })
		local out = {}
		for i, e in ipairs(Mock.chat.SentWithPrefix(PREFIX)) do out[i] = e.message end
		deepEq(out, Tr().Frame(long))
		eq(#out, 5)
		local signal = Mock.chat.SentWithPrefix(V1_PREFIX)
		eq(#signal, 1)
		eq(signal[1].message, Codec().UPGRADE_TEXT)
	end)

	it("what one cuts the other puts together, both ways", function()
		local AceComm = loadAceComm()
		local old, new = {}, {}   -- a client with AceComm and one with the library hear the same pieces
		AceComm.RegisterComm({}, PREFIX, function(_, text, dist, sender) old[#old + 1] = text .. "|" .. dist .. "|" .. sender end)
		Tr().OnReceive = function(_, text, dist, sender) new[#new + 1] = text .. "|" .. dist .. "|" .. sender end
		local cut
		ChatThrottleLib.SendAddonMessage = function(_, _, _, piece) cut[#cut + 1] = piece end
		local texts, wrong = 0, 0
		eachText(41, function(text)
			cut = {}
			AceComm:SendCommMessage(PREFIX, text, "GUILD")
			for _, pieces in ipairs({ cut, Tr().Frame(text) }) do
				local before = #new
				receive(pieces, "Other")
				local want = text .. "|GUILD|Other"
				if #new ~= before + 1 or #old ~= #new or new[#new] ~= want or old[#old] ~= want then wrong = wrong + 1 end
			end
			texts = texts + 1
		end)
		truthy(texts > 800, texts .. " texts")
		eq(wrong, 0)
	end)
end)

describe("a client that limits the messages (ADR 0061)", function()
	-- It accepts about 10 messages at once, then one a second: the pace seen in the game on 2026-12-27 (26 pieces in 16.7 s).
	-- That the messages in excess get the answer AddonMessageThrottle (3) is an assumption: it was not seen there.
	local function limitClient()
		local send, room, last = C_ChatInfo.SendAddonMessage, 10, GetTime()
		C_ChatInfo.SendAddonMessage = function(...)
			room, last = math.min(10, room + GetTime() - last), GetTime()
			if room < 1 then return Enum.SendAddonMessageResult.AddonMessageThrottle end
			room = room - 1
			return send(...)
		end
	end

	it("a long BULK message and an ALERT one 10 seconds later both arrive whole", function()
		Mock.guild.Set({ name = "G", myRank = 1 })
		Mock.Advance(8)
		limitClient()
		local sent, failed = {}, {}
		local function send(id, prio, len)
			truthy(Tr():Send("GUILD", { t = "REC", s = "accounts", r = { { id = id, note = noise(len, #id, true) } } }, { prio = prio,
				onSent = function() sent[#sent + 1] = id end, onFail = function(why) failed[#failed + 1] = id .. ": " .. why end }))
		end
		send("bulk", "BULK", 14000)   -- 19 KB on the wire: more than LANE_HOLD seconds, at one message a second
		Mock.Advance(10)
		send("alert", "ALERT", 6000)   -- 8 KB
		Mock.Advance(300, 0.1)
		deepEq(failed, {})
		eq(#sent, 2, "both were told as sent")

		-- another client hears the pieces in the order they left: one of this version, and one that still runs AceComm
		local pieces, bytes = {}, 0
		for i, e in ipairs(Mock.chat.SentWithPrefix(PREFIX)) do pieces[i] = e.message bytes = bytes + #e.message end
		truthy(bytes > 26000, bytes .. " bytes")
		local got, old = {}, {}
		AzerothAccord.Bus:On("NET_MESSAGE", function(msg) got[msg.r[1].id] = #msg.r[1].note end)
		loadAceComm().RegisterComm({}, PREFIX, function(_, text)
			local msg = Codec():Decode(text)
			if msg then old[msg.r[1].id] = #msg.r[1].note end
		end)
		receive(pieces, "Other")
		deepEq(got, { bulk = 14000, alert = 6000 })
		deepEq(old, { bulk = 14000, alert = 6000 })
	end)
end)

describe("what does not end", function()
	local function heard()
		local out = {}
		AzerothAccord.Bus:On("NET_MESSAGE", function(msg) out[#out + 1] = msg end)
		return out
	end
	local function long(id) return Codec():Encode("REC", { s = "accounts", r = { { id = id, note = noise(2000, 3) } } }) end

	it("a half message is forgotten after two minutes without a piece", function()
		local got = heard()
		local pieces = Tr().Frame(long("half"))
		receive({ pieces[1], pieces[2] }, "Other")
		eq(Comm():Stats(PREFIX).streams, 1)
		Mock.Advance(100)
		eq(Comm():Stats(PREFIX).streams, 1, "a slow sender has the time to go on")
		Mock.Advance(40)
		eq(Comm():Stats(PREFIX).streams, 0)
		eq(Comm():Stats(PREFIX).expired, 1)
		for i = 3, #pieces do receive({ pieces[i] }, "Other") end
		eq(#got, 0)
		receive(Tr().Frame(long("whole")), "Other")
		eq(#got, 1, "the next one arrives")
		eq(got[1].r[1].id, "whole")
		eq(#Mock.errors, 0)
	end)

	it("a message over the largest text of the codec is dropped while it arrives", function()
		local reached = 0
		local onReceive = Tr().OnReceive
		Tr().OnReceive = function(self, text, ...) reached = math.max(reached, #text) return onReceive(self, text, ...) end
		local max = Codec().MAX_TEXT
		receive(Tr().Frame(("x"):rep(max)), "Other")
		eq(reached, max, "the largest one is put together")
		reached = 0
		local pieces = Tr().Frame(("x"):rep(max + 1))
		local last = table.remove(pieces)
		receive(pieces, "Other")
		eq(Comm():Stats(PREFIX).streams, 1)
		receive({ last }, "Other")
		eq(reached, 0)
		eq(Comm():Stats(PREFIX).oversize, 1)
		eq(Comm():Stats(PREFIX).streams, 0)
		local got = heard()
		receive(Tr().Frame(long("whole")), "Other")
		eq(#got, 1, "the next one arrives")
	end)
end)

describe("without the library, and errors", function()
	it("without the library a message fails with nolib and nothing raises", function()
		Mock.guild.Set({ name = "G" })
		LibStub.libs["AzerothLib-Comm-1.0"] = nil
		local why
		Tr():Send("GUILD", { t = "REQ", s = "accounts" }, { onFail = function(reason) why = reason end })
		Mock.Advance(2)
		eq(why, "nolib")
		isNil(Tr().Frame("text"))
		Tr().registered = nil
		eq(Tr():Register(), false)
		eq(#Mock.errors, 0)
		eq(#AzerothAccord.Diagnostics.Errors(), 0)
	end)

	it("a prefix that is not registered is a failure, not an error", function()
		local result
		Tr().wire("NORMAL", "text", "GUILD", nil, function(r) result = r end, "NotAccord")
		contains(result, "error: ")
		eq(#Mock.errors, 0)
	end)

	-- Comm of azeroth-lib v0.7.1 refuses a prefix that the client did not take (`maxPrefixes` of them at most). The main one is asked first.
	local function prefixes(most)
		T.boot(function(M) M.chat.maxPrefixes = most end)
		Mock.guild.Set({ name = "G" })
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
		Mock.Advance(1)
	end
	local function onPrefix(prefix)
		local n = 0
		for _, m in ipairs(Mock.chat.sent) do if m.prefix == prefix then n = n + 1 end end
		return n
	end
	local function quiet(lines)
		eq(#Mock.errors, 0)
		eq(#AzerothAccord.Diagnostics.Errors(), 0)
		eq(#Mock.PlainOutput(), lines, "nothing is said to the player")
	end

	it("only the prefix of protocol 1 refused: its signal fails once and quietly, and the messages leave", function()
		prefixes(1)
		truthy(C_ChatInfo.IsAddonMessagePrefixRegistered(PREFIX))
		falsy(C_ChatInfo.IsAddonMessagePrefixRegistered(V1_PREFIX))
		local lines, before, sent = #Mock.PlainOutput(), Tr():Stats(), onPrefix(PREFIX)
		contains(table.concat(Tr():DebugLines(), "\n"), "registered yes")
		contains(table.concat(Tr():DebugLines(), "\n"), "comm AzAccord: not registered")
		local why, fails = nil, 0
		truthy(Tr():SendSignal("GUILD", Codec().UPGRADE_TEXT, V1_PREFIX, { key = "UPGRADE", onFail = function(reason) why, fails = reason, fails + 1 end }))
		local left
		truthy(Tr():Send("GUILD", { t = "REQ", s = "accounts" }, { onSent = function() left = true end }))
		Mock.Advance(120)
		eq(fails, 1) contains(why, "error: ")
		eq(onPrefix(V1_PREFIX), 0)
		truthy(left)
		truthy(onPrefix(PREFIX) > sent)
		local after = Tr():Stats()
		eq(after.failed - before.failed, 1) eq(after.retried, before.retried) eq(after.signals, before.signals) eq(after.queued, 0)
		-- as Net/Upgrade.lua sends it after the login
		truthy(AzerothAccord.Upgrade:Signal())
		Mock.Advance(120)
		eq(Tr():Stats().failed - after.failed, 1)
		quiet(lines)
	end)

	it("the main prefix refused: no error, registered no, and a later try is taken when the client has room", function()
		prefixes(0)
		local lines = #Mock.PlainOutput()
		falsy(Tr().registered)
		contains(table.concat(Tr():DebugLines(), "\n"), "registered no")
		local why
		Tr():Send("GUILD", { t = "REQ", s = "accounts" }, { onFail = function(reason) why = reason end })
		truthy(AzerothAccord.Upgrade:Signal())
		Mock.Advance(120)
		eq(why, "nolib")
		eq(#Mock.chat.sent, 0)
		quiet(lines)
		Mock.chat.maxPrefixes = 64
		truthy(Tr():Register())
		contains(table.concat(Tr():DebugLines(), "\n"), "registered yes")
	end)

	-- every error goes once to the game's handler and once to the errors of /accord debug
	local function told(fn)
		local handler, game = geterrorhandler(), 0
		seterrorhandler(function() game = game + 1 end)
		AzerothAccord.Diagnostics.ClearErrors()
		fn()
		seterrorhandler(handler)
		local kept = 0
		for _, e in ipairs(AzerothAccord.Diagnostics.Errors()) do kept = kept + e.count end
		return game, kept
	end

	it("an error while a message is handled is told once to the game and once to Diagnostics", function()
		local text = Codec():Encode("REQ", { s = "accounts" })
		AzerothAccord.Bus:On("NET_MESSAGE", function() error("a broken listener") end)
		local game, kept = told(function() receive({ text }, "Other") end)
		eq(game, 1, "a listener: the Bus tells it") eq(kept, 1)
		Tr().OnReceive = function() error("a broken Transport") end
		game, kept = told(function() receive({ text }, "Other") end)
		eq(game, 1, "Transport itself: the library tells it") eq(kept, 1)
		Tr().OnV1Receive = function() error("a broken Transport") end
		game, kept = told(function() Mock.chat.Receive(V1_PREFIX, "1|HELLO|", "GUILD", "Other") end)
		eq(game, 1, "the prefix of protocol 1") eq(kept, 1)
	end)

	it("an error in the answer of a message is told once to the game and once to Diagnostics", function()
		Mock.guild.Set({ name = "G" })
		Mock.Advance(6)
		local game, kept = told(function()
			Tr():Send("GUILD", { t = "REQ", s = "accounts" }, { onSent = function() error("a broken onSent") end })
			Mock.Advance(3)
		end)
		eq(game, 1, "onSent: Transport tells it") eq(kept, 1)
		game, kept = told(function()
			Tr().wire("NORMAL", "text", "GUILD", nil, function() error("a broken done") end)
			Mock.Advance(3)
		end)
		eq(game, 1, "the wire: the library tells it") eq(kept, 1)
	end)
end)
