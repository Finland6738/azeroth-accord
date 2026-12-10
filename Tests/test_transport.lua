-- Transport (M1.5): the send queue over GUILD, OFFICER and WHISPER (SPEC-02 §1, §5): validation, per-distribution gap,
-- type rates, lockdown and restriction hold, keys, expiry, retries, the guild stamp, the queue saved across /reload and
-- logout, and the receive path. Adapted from Azeroth Guild Finder (Tests/test_transport.lua), same owner, GPL-3.0
-- (ADR 0018). Most tests replace the wire with a recorder so every timing is exact; the last groups run through the
-- real ChatThrottleLib and the mock client.
local function Tr() return AzerothAccord.Transport end
local function Bus() return AzerothAccord.Bus end
local function Codec() return AzerothAccord.Codec end
-- the addon prefix of protocol 2 (SPEC-28 SYN-33); the prefix of protocol 1 is heard header-only (M25.5)
local PREFIX, V1_PREFIX = "AzAccord2", "AzAccord"
-- the game is not built yet when this file loads: look the codes up when a test runs
local R = setmetatable({}, { __index = function(_, name) return Enum.SendAddonMessageResult[name] end })

local function rec(n, pad) return { t = "REC", s = "accounts", r = { { id = "r" .. (n or 1), note = pad and ("abcdefgh"):rep(pad) or nil } } } end
local function req() return { t = "REQ", s = "accounts" } end
local function hello() return { t = "HELLO", s = "" } end

-- Replaces the wire with a recorder. `results` (optional) are the codes of the next sends, "hold" keeps a send
-- unanswered (call W.answer(n, code) later); anything left over answers Success.
local function fakeWire(results)
	local W = { calls = {}, results = results or {}, open = {} }
	Tr().wire = function(prio, text, dist, target, done, prefix)
		W.calls[#W.calls + 1] = { prio = prio, text = text, dist = dist, target = target, time = GetTime(), bytes = #text,
			prefix = prefix }
		local r = table.remove(W.results, 1)
		if r == "hold" then W.open[#W.calls] = done return end
		done(r == nil and R.Success or r)
	end
	function W.answer(n, code) W.open[n](code) W.open[n] = nil end
	function W.msg(n) return (Codec():Decode(W.calls[n].text)) end
	function W.types()
		local out = {}
		for i = 1, #W.calls do out[i] = W.msg(i).t end
		return out
	end
	return W
end

local function listen(event)
	local seen = {}
	Bus():On(event, function(...) seen[#seen + 1] = { ... } end)
	return seen
end

describe("Send", function()
	it("rejects a bad distribution, shape, priority and whisper target", function()
		eq(select(2, Tr():Send("CHANNEL", req())), "dist", "no public channel (ADR 0004)")
		eq(select(2, Tr():Send("PARTY", req())), "dist")
		eq(select(2, Tr():Send("GUILD", "x")), "shape")
		eq(select(2, Tr():Send("GUILD", req(), { prio = "URGENT" })), "prio")
		eq(select(2, Tr():Send("WHISPER", req())), "target")
		eq(select(2, Tr():Send("WHISPER", req(), { target = "" })), "target")
		eq(Tr():Pending(), 0)
	end)

	it("rejects what the codec rejects and counts it", function()
		local item, why = Tr():Send("GUILD", { t = "WHAT" })
		isNil(item)
		contains(why, "encode: type")
		eq(Tr():Stats().encodeFailed, 1)
	end)

	it("hands the message to the wire with its priority, distribution and target", function()
		local W = fakeWire()
		Tr():Send("WHISPER", req(), { target = "Friend-Realm" })
		Tr():Send("OFFICER", { t = "SALT", k = "q" })
		Tr():Send("GUILD", rec())
		Mock.Advance(1)
		eq(#W.calls, 3)
		eq(W.calls[1].dist, "WHISPER"); eq(W.calls[1].target, "Friend-Realm"); eq(W.calls[1].prio, "ALERT")
		eq(W.calls[2].dist, "OFFICER"); eq(W.calls[2].prio, "ALERT")
		eq(W.calls[3].dist, "GUILD"); eq(W.calls[3].prio, "NORMAL"); isNil(W.calls[3].target)
		eq(W.msg(3).r[1].id, "r1")
	end)

	it("calls onSent once the wire says it went out; a failing callback goes to the error handler", function()
		fakeWire()
		local sent = 0
		Tr():Send("GUILD", rec(), { onSent = function() sent = sent + 1 end })
		Tr():Send("GUILD", rec(2), { onSent = function() error("callback broke") end })
		Mock.Advance(3)
		eq(sent, 1)
		eq(Tr():Stats().callbackErrors, 1)
		eq(#Mock.errors, 1)
		Mock.ClearErrors()
	end)

	it("Cancel withdraws a waiting message and the timer stops with an empty queue", function()
		fakeWire()
		Mock.chat.lockdown = true
		local why
		local item = Tr():Send("GUILD", rec(), { onFail = function(r) why = r end })
		truthy(Tr():Cancel(item))
		falsy(Tr():Cancel(item))
		eq(why, "cancelled")
		Mock.Advance(1)
		isNil(Tr().state.ticker)
	end)
end)

describe("pacing", function()
	it("sends one message per gap on each distribution, the distributions side by side", function()
		local W = fakeWire()
		for i = 1, 3 do Tr():Send("GUILD", rec(i)) end
		for _ = 1, 3 do Tr():Send("WHISPER", req(), { target = "F" }) end
		Mock.Advance(1.05)
		local guild, whisper = 0, 0
		for _, c in ipairs(W.calls) do if c.dist == "GUILD" then guild = guild + 1 else whisper = whisper + 1 end end
		eq(guild, 1, "one GUILD message in the first second")
		eq(whisper, 3, "the whispers do not wait for the guild gap")
		Mock.Advance(2.1)
		eq(#W.calls, 6)
		for i = 2, #W.calls do
			local a, b = W.calls[i - 1], W.calls[i]
			if a.dist == "GUILD" and b.dist == "GUILD" then truthy(b.time - a.time >= 1 - 1e-6) end
		end
	end)

	it("hands a message in pieces over only after the one before it on its lane has left (NET-03)", function()
		-- text that does not compress, so the message needs several pieces on the wire
		local function long(n)
			local chars, x = {}, n * 7919 + 17
			for i = 1, 700 do
				x = (x * 1103515245 + 12345) % 2147483648
				chars[i] = string.char(33 + math.floor(x / 65536) % 89)
			end
			return { t = "REC", s = "accounts", r = { { id = "r" .. n, note = table.concat(chars) } } }
		end
		local W = fakeWire({ "hold" })
		Tr():Send("GUILD", long(1), { prio = "BULK" })
		Mock.Advance(1.1)
		eq(#W.calls, 1)
		truthy(Tr().Multipart(W.calls[1].text), "the test message is in pieces")
		Tr():Send("GUILD", long(2), { prio = "ALERT" })   -- another priority: ChatThrottleLib would cross the pieces
		Tr():Send("GUILD", hello())                       -- one piece: it may go meanwhile
		Tr():Send("WHISPER", long(3), { target = "F" })   -- another lane
		Mock.Advance(3)
		eq(#W.calls, 3)
		eq(W.msg(2).t, "HELLO")
		eq(W.calls[3].dist, "WHISPER")
		W.answer(1, R.Success)
		Mock.Advance(1.1)
		eq(#W.calls, 4, "the lane is free: the next message in pieces goes")
		eq(W.msg(4).r[1].id, "r2")

		-- an answer that never comes holds the lane LANE_HOLD seconds at most
		W.results = { "hold" }
		Tr():Send("GUILD", long(4))
		Mock.Advance(1.1)
		Tr():Send("GUILD", long(5))
		Mock.Advance(Tr().LANE_HOLD - 5)
		eq(#W.calls, 5)
		Mock.Advance(6)
		eq(#W.calls, 6)
		eq(W.msg(6).r[1].id, "r5")
	end)

	it("reads the gap as a setting", function()
		local W = fakeWire()
		Tr().GAP.GUILD = 5
		Tr():Send("GUILD", rec(1))
		Tr():Send("GUILD", rec(2))
		Mock.Advance(4)
		eq(#W.calls, 1)
		Mock.Advance(1.2)
		eq(#W.calls, 2)
	end)

	it("sends at most one HELLO every five minutes (NET-04)", function()
		local W = fakeWire()
		Tr():Send("GUILD", hello())
		Tr():Send("GUILD", hello())
		Mock.Advance(60)
		eq(#W.calls, 1)
		Mock.Advance(241)
		eq(#W.calls, 2)
	end)

	it("gives the HELLO allowance back when the send fails", function()
		local W = fakeWire({ R.GeneralError })
		Tr():Send("GUILD", hello())
		Mock.Advance(2)
		Tr():Send("GUILD", hello())
		Mock.Advance(2)
		eq(#W.calls, 2)
	end)
end)

describe("lockdown, restrictions, keys and expiry (NET-05)", function()
	it("holds every message during a chat lockdown and releases them afterwards by priority", function()
		local W = fakeWire()
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec())
		Tr():Send("GUILD", hello(), { prio = "BULK" })
		Tr():Send("WHISPER", req(), { target = "P" })
		Mock.Advance(30)
		eq(#W.calls, 0)
		eq(Tr():Pending(), 3)
		eq(Tr():Stats().held, "lockdown")
		Mock.chat.lockdown = false
		Mock.Advance(3)
		eq(#W.calls, 3)
		isNil(Tr():Stats().held)
		deepEq(W.types(), { "REQ", "REC", "HELLO" })
	end)

	it("holds during an active addon restriction (combat, encounter...)", function()
		local W = fakeWire()
		Enum.AddOnRestrictionType = { Combat = 0, Encounter = 1 }
		local active = true
		C_RestrictedActions = { GetAddOnRestrictionState = function(kind) return (kind == 1 and active) and 1 or 0 end }
		Tr():Send("GUILD", rec())
		Mock.Advance(5)
		eq(#W.calls, 0)
		eq(Tr():Stats().held, "Encounter")
		active = false
		Mock.Advance(1)
		eq(#W.calls, 1)
	end)

	it("the client's restricted flag alone does not hold: the send goes (WoW Forever, 2026-11-27)", function()
		local W = fakeWire()
		Mock.chat.restricted = true
		Tr():Send("GUILD", rec())
		Mock.Advance(3)
		Mock.chat.restricted = false
		eq(#W.calls, 1, "sent although the flag was up")
		falsy(Tr():IsReadOnly())
	end)

	it("a send the client refuses as restricted holds the queue (read-only) until the hold ends or the flag drops", function()
		local W = fakeWire({ R.AddOnMessageLockdown })
		local events = listen("TRANSPORT_READ_ONLY")
		Mock.chat.restricted = true
		Tr():Send("GUILD", rec())
		Mock.Advance(3)
		eq(#W.calls, 1, "tried once, refused")
		truthy(Tr():IsReadOnly())
		eq(#events, 1); eq(events[1][1], true)
		Mock.Advance(10)
		eq(#W.calls, 1, "held while the client refuses")
		Mock.chat.restricted = false
		Mock.Advance(20)
		falsy(Tr():IsReadOnly())
		eq(#W.calls, 2)
		eq(events[2][1], false)
	end)

	it("keeps only the latest message per key", function()
		local W = fakeWire()
		Mock.chat.lockdown = true
		local replaced = {}
		local function opts() return { key = "REC|accounts", onFail = function(r) replaced[#replaced + 1] = r end } end
		Tr():Send("GUILD", rec(1), opts())
		Tr():Send("GUILD", rec(2), opts())
		Tr():Send("GUILD", rec(3), opts())
		eq(Tr():Pending(), 1)
		deepEq(replaced, { "replaced", "replaced" })
		eq(Tr():Stats().coalesced, 2)
		Mock.chat.lockdown = false
		Mock.Advance(1)
		eq(W.msg(1).r[1].id, "r3")
	end)

	it("drops BULK messages older than ten minutes and honours a caller's lifetime", function()
		fakeWire()
		Mock.chat.lockdown = true
		local why = {}
		Tr():Send("GUILD", rec(1), { prio = "BULK", onFail = function(r) why[#why + 1] = r end })
		Tr():Send("GUILD", rec(2))
		Tr():Send("GUILD", rec(3), { ttl = 30 })
		Mock.Advance(31)
		eq(Tr():Pending(), 2)
		Mock.Advance(570)
		eq(Tr():Pending(), 1)
		deepEq(why, { "expired" })
		eq(Tr():Stats().droppedBy.expired, 2)
	end)

	it("treats a lockdown refusal of the client as a wait, not a failure or a try", function()
		local W = fakeWire({ R.AddOnMessageLockdown, R.AddOnMessageLockdown })
		local sent = 0
		Tr():Send("GUILD", rec(), { onSent = function() sent = sent + 1 end })
		Mock.Advance(5)
		eq(#W.calls, 3)
		eq(sent, 1)
		eq(Tr():Stats().failed, 0)
		eq(Tr():Stats().retried, 0)
	end)

	it("is bounded: a full queue drops the oldest message of the lowest priority", function()
		fakeWire()
		Mock.chat.lockdown = true
		Tr().QUEUE_MAX = 2
		local why = {}
		Tr():Send("GUILD", rec(1), { prio = "BULK", onFail = function(r) why[#why + 1] = "1:" .. r end })
		Tr():Send("GUILD", rec(2))
		Tr():Send("GUILD", req())
		deepEq(why, { "1:overflow" })
		Tr():Send("GUILD", req())
		local refused, reason = Tr():Send("GUILD", rec(5), { prio = "BULK" })
		isNil(refused); eq(reason, "full")
	end)
end)

describe("throttle results", function()
	it("retries after the delay and reports success", function()
		local W = fakeWire({ R.AddonMessageThrottle })
		local sent = 0
		Tr():Send("GUILD", rec(), { onSent = function() sent = sent + 1 end })
		Mock.Advance(10)
		eq(#W.calls, 2)
		truthy(W.calls[2].time - W.calls[1].time >= Tr().RETRY_DELAY - 1e-6)
		eq(sent, 1)
		local st = Tr():Stats()
		eq(st.throttled, 1); eq(st.retried, 1); eq(st.failed, 0); eq(st.sent, 1)
	end)

	it("gives up after three retries, and does not retry other errors", function()
		local W = fakeWire({ R.AddonMessageThrottle, R.AddonMessageThrottle, R.AddonMessageThrottle, R.AddonMessageThrottle, R.TargetOffline })
		local reasons = {}
		Tr():Send("GUILD", rec(), { onFail = function(r) reasons[#reasons + 1] = r end })
		Mock.Advance(60)
		eq(#W.calls, 4)
		Tr():Send("WHISPER", req(), { target = "Gone", onFail = function(r) reasons[#reasons + 1] = r end })
		Mock.Advance(10)
		deepEq(reasons, { "AddonMessageThrottle", "TargetOffline" })
		eq(Tr():Stats().failed, 2)
	end)

	it("reports a wire that never reached the client", function()
		local reason
		Tr().wire = function(_, _, _, _, done) done("nolib") end
		Tr():Send("GUILD", rec(), { onFail = function(r) reason = r end })
		Mock.Advance(1)
		eq(reason, "nolib")
	end)
end)

describe("the guild stamp", function()
	it("drops a message written for a guild the character has left for another", function()
		local W = fakeWire()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		local why
		Tr():Send("GUILD", rec(), { onFail = function(r) why = r end })
		Mock.guild.Set{ name = "Beta", myRank = 3 }
		Mock.chat.lockdown = false
		Mock.Advance(2)
		eq(#W.calls, 0)
		eq(why, "guild")
	end)

	it("a message waits while the guild is not known yet", function()
		local W = fakeWire()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec())
		local saved = AzerothAccord.Role.GuildKey
		AzerothAccord.Role.GuildKey = function() return nil end
		Mock.chat.lockdown = false
		Mock.Advance(3)
		eq(#W.calls, 0)
		eq(Tr():Pending(), 1)
		AzerothAccord.Role.GuildKey = saved
		Mock.Advance(1)
		eq(#W.calls, 1)
	end)
end)

describe("the sleeping queue (#474)", function()
	it("stops the ticker while a lockdown holds the queue, then starts again and sends", function()
		local W = fakeWire()
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec())
		Mock.Advance(10)
		isNil(Tr().state.ticker, "no 5 Hz pass while held")
		truthy(Tr().state.sleep)
		Mock.chat.lockdown = false
		Mock.Advance(Tr().GATE_RECHECK + 0.5)
		eq(#W.calls, 1)
		isNil(Tr().state.ticker)
		isNil(Tr().state.sleep)
	end)

	it("sleeps until a retry and until an expiry", function()
		local W = fakeWire({ R.AddonMessageThrottle })
		Tr():Send("GUILD", rec())
		Mock.Advance(1)
		isNil(Tr().state.ticker)
		Mock.Advance(Tr().RETRY_DELAY)
		eq(#W.calls, 2)
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec(2), { ttl = 3 })
		Mock.Advance(4)
		eq(Tr():Pending(), 0)
		isNil(Tr().state.sleep)
	end)

	it("wakes at the end of an addon restriction by its event", function()
		local W = fakeWire()
		Tr().GATE_RECHECK = 60
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec())
		Mock.Advance(1)
		Mock.chat.lockdown = false
		Mock.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
		Mock.Advance(0.5)
		eq(#W.calls, 1)
	end)

	it("drops the guild messages of a character without a guild, after a grace", function()
		local W = fakeWire()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		local why
		Tr():Send("GUILD", rec(), { onFail = function(r) why = r end })
		Tr():Send("WHISPER", req(), { target = "Friend-Realm", guildless = true })
		Mock.guild.Leave()
		Mock.Advance(Tr().GUILDLESS_GRACE - 5)
		eq(Tr():Pending(), 2, "IsInGuild may lag at a login: not at once")
		Mock.Advance(10)
		eq(why, "guild")
		eq(Tr():Pending(), 1, "a message without a guild stays")
		Mock.chat.lockdown = false
		Mock.Advance(3)
		eq(#W.calls, 1)
	end)
end)

describe("the saved queue (SPEC-02 §5)", function()
	it("a message survives lockdown and /reload and goes out afterwards", function()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec(7), { key = "REC|7" })
		Tr():Send("WHISPER", req(), { target = "Friend-Realm" })
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		Mock.Reload()
		eq(#AzerothAccordCharDB.outbox, 0, "the outbox is emptied once restored")
		eq(Tr():Pending(), 2)
		eq(Tr():Stats().restored, 2)
		Mock.chat.lockdown = false
		Mock.Advance(10)
		local out = Mock.chat.SentWithPrefix(PREFIX)
		eq(#out, 2)
		local types = {}
		for _, e in ipairs(out) do
			local msg = Codec():Decode(e.message)
			types[msg.t] = e.chatType
		end
		eq(types.REC, "GUILD")
		eq(types.REQ, "WHISPER")
	end)

	it("keeps the key, so a newer message replaces the restored one", function()
		local W = fakeWire()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec(1), { key = "K" })
		Mock.Reload()
		W = fakeWire()
		Tr():Send("GUILD", rec(2), { key = "K" })
		Mock.chat.lockdown = false
		Mock.Advance(3)
		eq(#W.calls, 1)
		eq(W.msg(1).r[1].id, "r2")
	end)

	it("drops what was written for another guild, what expired and what is too old", function()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec(1))
		Tr():Send("GUILD", rec(2), { ttl = 60 })
		Mock.Fire("PLAYER_LOGOUT")
		eq(#AzerothAccordCharDB.outbox, 2)
		-- the game stays closed two minutes: the 60-second message is gone; the other goes to the guild it was for
		local box = {}
		for i, e in ipairs(AzerothAccordCharDB.outbox) do
			box[i] = {}
			for k, v in pairs(e) do box[i][k] = v end
			box[i].saved, box[i].born = e.saved - 120, e.born - 120
		end
		T.boot(function(M)
			M.guild.Set{ name = "Alpha", myRank = 3 }
			M.chat.lockdown = true
			AzerothAccordCharDB = { schemaVersion = 1, outbox = box }
		end)
		eq(Tr():Pending(), 1)
		Mock.guild.Set{ name = "Beta", myRank = 3 }
		Mock.chat.lockdown = false
		Mock.Advance(3)
		eq(#Mock.chat.SentWithPrefix(PREFIX), 0)
		eq(Tr():Stats().droppedBy.guild, 1)
	end)

	it("a saved message older than a day is not sent again", function()
		Mock.guild.Set{ name = "Alpha", myRank = 3 }
		Mock.chat.lockdown = true
		Tr():Send("GUILD", rec(1))
		Mock.Fire("PLAYER_LOGOUT")
		Mock.SetServerTime(GetServerTime() + 2 * 86400)
		Mock.Reload()
		eq(Tr():Pending(), 0)
	end)

	-- #673: the first login after the update found the v0.24 outbox, sent it as it was and every v2 client dropped it
	it("sends a protocol 1 outbox under protocol 2: the player's own changes, not what is made again", function()
		local function entry(version, dist, t, fields, key)
			local payload = Codec():Encode(t, fields):gsub("^%d+|", version .. "|")
			return { dist = dist, t = t, payload = payload, prio = "NORMAL", key = key, saved = GetServerTime(),
				born = GetServerTime(), target = dist == "WHISPER" and "Friend-Realm" or nil }
		end
		local box = {
			entry(1, "GUILD", "REC", { s = "accounts", r = { { id = "mine" } } }),            -- the player's own change
			entry(1, "WHISPER", "VOTE", { g = "Player-1-00000B0B", n = "n1" }),
			entry(1, "GUILD", "REC", { s = "accounts", r = { { id = "answer" } } }, "REC|g|accounts|1"),
			entry(1, "WHISPER", "REC", { s = "accounts", r = { { id = "push" } } }),
			entry(1, "GUILD", "HELLO", { s = "" }),
			entry(1, "WHISPER", "REQ", { s = "accounts" }),
			entry(3, "GUILD", "REC", { s = "accounts", r = { { id = "newer" } } }),
		}
		T.boot(function(M)
			M.guild.Set{ name = "Alpha", myRank = 3 }
			M.chat.lockdown = true
			AzerothAccordCharDB = { schemaVersion = 1, outbox = box }
		end)
		eq(Tr():Pending(), 2)
		eq(Tr():Stats().restored, 2)
		eq(Tr():Stats().converted, 2)
		eq(Tr():Stats().droppedBy.version, 5)
		Mock.chat.lockdown = false
		Mock.Advance(10)
		local got = {}
		for _, e in ipairs(Mock.chat.SentWithPrefix(PREFIX)) do
			local msg, why = Codec():Decode(e.message)
			notNil(msg, tostring(why))
			got[msg.t] = msg
		end
		eq(got.REC.r[1].id, "mine")
		eq(got.VOTE.n, "n1")
		isNil(got.HELLO or got.REQ)
	end)

	it("ignores a damaged outbox", function()
		T.boot(function() AzerothAccordCharDB = { schemaVersion = 1, outbox = { "x", { dist = "CHANNEL", payload = "y" }, { dist = "GUILD" } } } end)
		eq(Tr():Pending(), 0)
		eq(#Mock.errors, 0)
	end)
end)

describe("receive path", function()
	local function text(t, fields) return Codec():Encode(t, fields) end

	it("decodes a message from AceComm and puts it on the Bus with the sender and the distribution", function()
		local seen = listen("NET_MESSAGE")
		truthy(Mock.chat.Receive(PREFIX, text("REQ", { s = "accounts" }), "GUILD", "Sender-Realm"))
		eq(#seen, 1)
		eq(seen[1][1].t, "REQ"); eq(seen[1][1].s, "accounts")
		eq(seen[1][2], "Sender-Realm")
		eq(seen[1][3], "GUILD")
		eq(Tr():Stats().received, 1)
	end)

	it("ignores its own echo and learns from an OFFICER echo that the officer channel works", function()
		local seen = listen("NET_MESSAGE")
		local C = AzerothAccord.Compat
		eq(C:Feature("officerAddonChannel"), "unknown")
		Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "GUILD", "Testchar-TestRealm")
		eq(C:Feature("officerAddonChannel"), "unknown")
		Mock.chat.Receive(PREFIX, text("SALT", { k = "q" }), "OFFICER", "Testchar")
		eq(#seen, 0)
		eq(Tr():Stats().echoes, 2)
		eq(C:Feature("officerAddonChannel"), "available")
	end)

	it("an OFFICER message from someone else also proves the channel", function()
		Mock.chat.Receive(PREFIX, text("SALT", { k = "q" }), "OFFICER", "Officer-TestRealm")
		eq(AzerothAccord.Compat:Feature("officerAddonChannel"), "available")
	end)

	it("a namesake on another realm is not the player", function()
		local seen = listen("NET_MESSAGE")
		Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "GUILD", "Testchar-OtherRealm")
		eq(#seen, 1)
	end)

	it("drops invalid, unknown and foreign-distribution messages silently", function()
		local seen = listen("NET_MESSAGE")
		Mock.ClearOutput()
		Mock.chat.Receive(PREFIX, "###", "GUILD", "S-R")
		Mock.chat.Receive(PREFIX, "2|LATER|AAAA", "GUILD", "S-R")
		Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "PARTY", "S-R")
		Mock.chat.Receive(PREFIX, "", "GUILD", "S-R")
		eq(#seen, 0)
		local st = Tr():Stats()
		eq(st.rxDropped, 4)
		eq(st.rxReasons.type, 1); eq(st.rxReasons.dist, 1)
		eq(#Mock.PlainOutput(), 0)
		eq(#Mock.errors, 0)
	end)

	it("announces a newer protocol once per session and does not deliver it", function()
		local seen, newer = listen("NET_MESSAGE"), listen("PROTOCOL_NEWER")
		local future = "3|REQ|" .. C_EncodingUtil.EncodeBase64("\0" .. C_EncodingUtil.SerializeCBOR({ s = "x" }))
		Mock.chat.Receive(PREFIX, future, "GUILD", "S-R")
		Mock.chat.Receive(PREFIX, future, "GUILD", "S-R")
		eq(#seen, 0)
		eq(#newer, 1)
		eq(Tr():Stats().rxNewer, 2)
	end)

	it("reads only the header on the prefix of protocol 1 and never delivers it (SPEC-28 SYN-60, SYN-62)", function()
		local seen, heard = listen("NET_MESSAGE"), listen("PROTOCOL_V1_HEARD")
		local old = "1|REQ|" .. C_EncodingUtil.EncodeBase64("\0" .. C_EncodingUtil.SerializeCBOR({ s = "x" }))
		Mock.chat.Receive(V1_PREFIX, old, "GUILD", "Oldie-R")
		Mock.chat.Receive(V1_PREFIX, "1|HELLO|not even base64 ###", "GUILD", "Oldie-R")   -- the body is never read
		Mock.chat.Receive(V1_PREFIX, old, "GUILD", "Other-R")
		eq(#seen, 0, "nothing of protocol 1 reaches the Bus as a message")
		eq(#heard, 2, "each v1 client once")
		truthy(Tr():IsV1Peer("Oldie-R")); truthy(Tr():IsV1Peer("Other-R"))
		eq(#Tr():V1Peers(), 2)
		eq(Tr():Stats().v1Received, 3)
		eq(Codec().stats.decoded, 0, "never decoded")
		-- the same message on the new prefix is refused before decoding, and is not a v1 client either
		Mock.chat.Receive(PREFIX, old, "GUILD", "Third-R")
		eq(Tr():Stats().rxReasons.version, 1)
		falsy(Tr():IsV1Peer("Third-R"))
		-- another v2 client's signal on the old prefix: not a v1 client
		Mock.chat.Receive(V1_PREFIX, "2|UPGRADE|", "GUILD", "Fourth-R")
		falsy(Tr():IsV1Peer("Fourth-R"))
		eq(Tr():Stats().v1Other, 1)
		eq(#Mock.errors, 0)
	end)

	it("sends nothing to a v1 client and forgets it once it speaks protocol 2", function()
		Mock.guild.Set({ name = "G", myRank = 1 })
		local W = fakeWire()
		Mock.chat.Receive(V1_PREFIX, "1|HELLO|AAAA", "GUILD", "Oldie-R")
		Tr():Send("WHISPER", req(), { target = "Oldie-R" })
		Mock.Advance(2)
		eq(#W.calls, 0, "a whisper to a v1 client never leaves")
		eq(Tr():Stats().droppedBy.v1, 1)
		Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "GUILD", "Oldie-R")   -- it updated
		falsy(Tr():IsV1Peer("Oldie-R"))
		Tr():Send("WHISPER", req(), { target = "Oldie-R" })
		Mock.Advance(2)
		eq(#W.calls, 1)
	end)

	it("puts the header-only signal on the prefix of protocol 1, never saved (SYN-34)", function()
		Mock.guild.Set({ name = "G", myRank = 3 })
		local W = fakeWire()
		truthy(Tr():SendSignal("GUILD", Codec().UPGRADE_TEXT, V1_PREFIX))
		isNil(Tr():SendSignal("WHISPER", Codec().UPGRADE_TEXT, V1_PREFIX), "only GUILD or OFFICER")
		Mock.Advance(2)
		eq(#W.calls, 1)
		eq(W.calls[1].text, "2|UPGRADE|")
		eq(W.calls[1].prefix, V1_PREFIX)
		eq(Tr():Stats().signals, 1)
		truthy(Tr():SendSignal("GUILD", Codec().UPGRADE_TEXT, V1_PREFIX))
		Tr():SaveQueue()
		eq(#AzerothAccordCharDB.outbox, 0, "the signal is not kept for the next session")
	end)

	it("a v1 client takes the signal as its newer-protocol notice (SYN-34)", function()
		-- what a client of protocol 1 does with the text: its codec reads the header and stops at "newer"
		local version, t, rest = Codec().Header("2|UPGRADE|")
		eq(version, 2); eq(t, "UPGRADE"); eq(rest, "")
		truthy(version > Codec().V1_PROTO, "newer than protocol 1: refused before decoding, with the notice")
	end)

	it("never writes the sender anywhere it can be read", function()
		Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "GUILD", "Hidden-Realm")
		Mock.chat.Receive(PREFIX, "###", "GUILD", "Hidden-Realm")
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		local out = table.concat(Mock.PlainOutput(), "\n")
		contains(out, "Transport:")
		falsy(out:find("Hidden", 1, true))
	end)
end)

describe("through ChatThrottleLib and the mock client", function()
	local function warm() Mock.Advance(6) end   -- ChatThrottleLib clamps hard for five seconds after start-up

	it("sends GUILD, OFFICER and WHISPER messages with the AzAccord prefix", function()
		Mock.guild.Set({ name = "G", myRank = 1 })
		warm()
		local sent = {}
		Tr():Send("GUILD", rec(), { onSent = function() sent[#sent + 1] = "guild" end })
		Tr():Send("OFFICER", { t = "SALT", k = "q" }, { onSent = function() sent[#sent + 1] = "officer" end })
		Tr():Send("WHISPER", req(), { target = "Friend-Realm", onSent = function() sent[#sent + 1] = "whisper" end })
		Mock.Advance(3)
		local out = Mock.chat.SentWithPrefix(PREFIX)
		eq(#out, 3)
		local byType = {}
		for _, e in ipairs(out) do byType[e.chatType] = e end
		eq(byType.WHISPER.target, "Friend-Realm")
		eq(Codec():Decode(byType.OFFICER.message).t, "SALT")
		eq(#sent, 3)
		truthy(C_ChatInfo.IsAddonMessagePrefixRegistered(PREFIX))
	end)

	it("splits a long message like AceComm and AceComm puts it back together", function()
		Mock.guild.Set({ name = "G" })
		warm()
		local recs, seed = {}, 11
		for i = 1, 60 do
			seed = (seed * 1103515245 + 12345) % 2147483648
			recs[i] = { id = "r" .. i, author = "Player-1-" .. seed, rev = seed % 1000 }
		end
		Tr():Send("GUILD", { t = "REC", s = "accounts", r = recs })
		Mock.Advance(5)
		local out = Mock.chat.SentWithPrefix(PREFIX)
		truthy(#out >= 3, "chunks " .. #out)
		eq(out[1].message:sub(1, 1), "\1")
		eq(out[#out].message:sub(1, 1), "\3")
		for _, e in ipairs(out) do truthy(#e.prefix + #e.message <= 255) end
		eq(Tr():Stats().sent, 1)

		local seen = listen("NET_MESSAGE")
		for _, e in ipairs(out) do Mock.chat.Receive(PREFIX, e.message, "GUILD", "Other-Realm") end
		eq(#seen, 1)
		deepEq(seen[1][1].r, recs)
	end)

	it("Frame leaves room for the prefix", function()
		local L = 255 - #Tr().PREFIX
		eq(#Tr().Frame(("x"):rep(L)), 1)
		local chunks = Tr().Frame(("x"):rep(L + 1))
		eq(#chunks, 2)
		eq(#chunks[1], L)
		eq(chunks[1]:sub(1, 1), "\1")
		eq(chunks[2], "\3xx")
	end)

	it("reports a missing library as a failure", function()
		Mock.guild.Set({ name = "G" })
		local reason
		ChatThrottleLib = nil
		Tr():Send("GUILD", rec(), { onFail = function(r) reason = r end })
		Mock.Advance(2)
		eq(reason, "nolib")
		eq(#Mock.errors, 0)
	end)
end)

-- The fix of 2026-11-28 (SPEC-02 §1.1): on WoW Forever the game printed "No player named '...' is currently playing."
-- five or six times per guildmate with Accord, after an instance. Whispers go to the spelling the game gave last, a
-- refused spelling is skipped, a character with none left waits, and the game's lines about Accord's own whispers are
-- hidden (only those).
describe("whisper targets and the game's not-found lines (SPEC-02 §1.1)", function()
	local ALDA, BRAM = "Player-1-0000A001", "Player-1-0000A002"
	before_boot(function()
		Mock.guild.Set{ name = "G", myRank = 3, members = {
			{ name = "Alda Wintermane", rank = 3, guid = ALDA, online = true },
			{ name = "Bram Oakheart", rank = 1, guid = BRAM, online = true },
			{ name = "Cora Stillwater", rank = 3, guid = "Player-1-0000A003", online = false },
		} }
	end)
	-- the client of WoW Forever: no realm name (UnitFullName gives the surname where a realm would be)
	local function forever()
		local a, b, c = GetNormalizedRealmName, GetRealmName, UnitFullName
		GetNormalizedRealmName, GetRealmName = function() return nil end, function() return "" end
		UnitFullName = function(unit) if unit == "player" then return "Testchar", "Brightwood" end end
		AzerothAccord.Store:RosterChanged()
		return function() GetNormalizedRealmName, GetRealmName, UnitFullName = a, b, c end
	end
	local function text(t, fields) return Codec():Encode(t, fields) end
	local function hear(sender) Mock.chat.Receive(PREFIX, text("REQ", { s = "x" }), "GUILD", sender) end
	local function warm() Mock.Advance(6) end
	local function whisperTargets()
		local out = {}
		for _, e in ipairs(Mock.chat.attempts) do if e.chatType == "WHISPER" then out[#out + 1] = e.target end end
		return out
	end
	local function W() return Tr():WhisperStats() end

	it("sends to the spelling the game gave last, never the roster's rebuilt one", function()
		local undo = forever()
		warm()
		hear("Alda-Wintermane")
		Tr():Send("WHISPER", req(), { target = "Alda Wintermane" })   -- the roster's name, as the group finder has it
		Mock.Advance(2)
		undo()
		deepEq(whisperTargets(), { "Alda-Wintermane" })
		eq(W().retargeted, 1)
		eq(Tr().NameFormat("Alda Wintermane"), "surname (space)")
	end)

	it("hides the game's line about a refused spelling, counts it by format and tries the roster's spelling next", function()
		local undo = forever()
		warm()
		hear("Alda-Instancerealm")   -- inside an instance a sender may carry a realm
		Mock.chat.unknownTargets["alda-instancerealm"] = true
		Tr():Send("WHISPER", req(), { target = "Alda-Instancerealm" })
		Mock.Advance(2)
		eq(#Mock.chat.SystemShown(), 0, "hidden in both chat windows")
		eq(W().misses, 1)
		eq(W().hidden, 1, "counted once, not once per window")
		eq(W().missBy.realm, 1)
		Tr():Send("WHISPER", req(), { target = "Alda-Instancerealm", key = "again" })
		Mock.Advance(2)
		undo()
		deepEq(whisperTargets(), { "Alda-Instancerealm", "Alda Wintermane" })
	end)

	it("leaves every other not-found line visible: a name Accord did not whisper, the player's own whisper, a late line", function()
		local undo = forever()
		warm()
		Mock.chat.DeliverSystem(ERR_CHAT_PLAYER_NOT_FOUND_S:format("Somebody-Else"))
		eq(#Mock.chat.SystemShown(), 2)
		eq(W().notOurs, 1)

		Mock.chat.ClearDisplayed()
		C_ChatInfo.SendChatMessage("hi", "WHISPER", nil, "Bram-Oakheart")   -- the player types a whisper too
		Mock.chat.unknownTargets["bram-oakheart"] = true
		Tr():Send("WHISPER", req(), { target = "Bram-Oakheart" })
		Mock.Advance(2)
		eq(#Mock.chat.SystemShown(), 2, "the player's own whisper keeps its error")

		Mock.chat.ClearDisplayed()
		Mock.Advance(Tr().MISS_WINDOW + 1)
		Mock.chat.DeliverSystem(ERR_CHAT_PLAYER_NOT_FOUND_S:format("Bram-Oakheart"))
		eq(#Mock.chat.SystemShown(), 2, "older than the window: not Accord's")
		undo()
	end)

	it("holds a character back when no spelling works, until it is heard again", function()
		local undo = forever()
		warm()
		for _, form in ipairs({ "alda-wintermane", "alda wintermane" }) do Mock.chat.unknownTargets[form] = true end
		hear("Alda-Wintermane")
		for i = 1, 4 do
			Tr():Send("WHISPER", req(), { target = "Alda-Wintermane", key = "k" .. i })
			Mock.Advance(2)
		end
		deepEq(whisperTargets(), { "Alda-Wintermane", "Alda Wintermane" }, "each spelling once, then nothing")
		truthy(Tr():IsUnreachable("Alda Wintermane"))
		eq(Tr():Stats().droppedBy.unreachable, 2)
		eq(#Mock.chat.SystemShown(), 0)
		Mock.Advance(Tr().UNREACHABLE - 10)
		truthy(Tr():IsUnreachable("Alda-Wintermane"))
		hear("Alda-Wintermane")   -- a message from it: reachable again, its spelling works
		falsy(Tr():IsUnreachable("Alda-Wintermane"))
		Mock.chat.unknownTargets["alda-wintermane"] = nil
		Tr():Send("WHISPER", req(), { target = "Alda-Wintermane", key = "k5" })
		Mock.Advance(2)
		undo()
		eq(whisperTargets()[3], "Alda-Wintermane")
	end)

	it("keeps a refused spelling refused for its own time after the wait, and doubles each wait (NET-08)", function()
		local undo = forever()
		warm()
		for _, form in ipairs({ "alda-wintermane", "alda wintermane" }) do Mock.chat.unknownTargets[form] = true end
		hear("Alda-Wintermane")
		local n = 0
		local function try()
			n = n + 1
			Tr():Send("WHISPER", req(), { target = "Alda-Wintermane", key = "w" .. n })
			Mock.Advance(2)
		end
		for _ = 1, 3 do try() end
		eq(#whisperTargets(), 2, "each spelling once")
		truthy(Tr():IsUnreachable("Alda-Wintermane"))
		Mock.Advance(Tr().UNREACHABLE)   -- the first wait is over: both spellings are still refused, nothing is tried
		try()
		eq(#whisperTargets(), 2, "no spelling is tried again after two minutes")
		truthy(Tr():IsUnreachable("Alda-Wintermane"))
		Mock.Advance(Tr().UNREACHABLE + 5)   -- the second wait is twice as long
		truthy(Tr():IsUnreachable("Alda-Wintermane"), "the second wait is longer")
		Mock.Advance(Tr().UNREACHABLE * 2)
		try()
		eq(#whisperTargets(), 2)
		Mock.Advance(Tr().BAD_FORM_TTL)   -- the refusals ran out: one try each again
		for k in pairs(Mock.chat.unknownTargets) do Mock.chat.unknownTargets[k] = nil end
		try()
		undo()
		eq(#whisperTargets(), 3, "a spelling is tried again once its own refusal ran out")
		eq(#Mock.chat.SystemShown(), 0)
	end)

	it("does not trust the roster's online flag, and waits after the client's TargetOffline", function()
		warm()
		Tr():Send("WHISPER", req(), { target = "Cora Stillwater" })   -- the roster lags behind a login
		Mock.Advance(2)
		eq(#whisperTargets(), 1)
		isNil(Tr():Stats().droppedBy.offline)

		Mock.chat.QueueResults(R.TargetOffline)
		Tr():Send("WHISPER", req(), { target = "Bram Oakheart" })
		Mock.Advance(2)
		truthy(Tr():IsUnreachable("Bram Oakheart"))
		eq(W().targetOffline, 1)
	end)

	it("holds whispers a moment after a loading screen, not after the login or a /reload", function()
		warm()
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)   -- out of an instance
		Tr():Send("WHISPER", req(), { target = "Bram Oakheart" })
		Tr():Send("GUILD", rec())
		Mock.Advance(2)
		eq(#whisperTargets(), 0, "the whisper waits")
		eq(#Mock.chat.SentWithPrefix(PREFIX), 1, "the guild message does not")
		Mock.Advance(Tr().LOADING_HOLD)
		eq(#whisperTargets(), 1)
		eq(W().holds, 1)
		Mock.Fire("PLAYER_ENTERING_WORLD", false, true)
		Tr():Send("WHISPER", req(), { target = "Bram Oakheart", key = "r" })
		Mock.Advance(1)
		eq(#whisperTargets(), 2)
	end)

	it("never hides or reads a secret line", function()
		eq(Tr().SystemFilter(nil, "CHAT_MSG_SYSTEM", Mock.SECRET), false)
		isNil(Tr().MissedName(Mock.SECRET))
		Tr():OnSystemMessage(Mock.SECRET)
		eq(W().misses, 0)
		eq(Tr().MissedName(ERR_CHAT_PLAYER_NOT_FOUND_S:format("Name Surname")), "Name Surname")
		eq(Tr().MissedName(ERR_CHAT_PLAYER_AMBIGUOUS_S:format("Name")), "Name")
		isNil(Tr().MissedName("Name has come online."))
	end)

	it("shows the formats in /accord debug, never the names", function()
		local undo = forever()
		warm()
		hear("Alda-Instancerealm")
		Mock.chat.unknownTargets["alda-instancerealm"] = true
		Tr():Send("WHISPER", req(), { target = "Alda-Instancerealm" })
		Mock.Advance(2)
		-- a wording Accord does not know, about the same target: counted, kept with the name redacted
		Tr():Send("WHISPER", req(), { target = "Bram-Oakheart" })
		Mock.Advance(1)
		Mock.chat.DeliverSystem("Bram-Oakheart could not be contacted.")
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		undo()
		local out = table.concat(Mock.PlainOutput(), "\n")
		contains(out, "whispers the game could not deliver 1 (realm 1)")
		contains(out, "unknown lines about an Accord target: 1 (<name> could not be contacted.)")
		for _, word in ipairs({ "Alda", "Wintermane", "Instancerealm", "Bram", "Oakheart" }) do falsy(out:find(word, 1, true), word) end
	end)
end)
