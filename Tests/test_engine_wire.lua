-- The new sync engine: packets, pace and byte forms (Engine/Wire.lua; M29.1, SPEC-29 §9.1). Every byte form survives the round
-- trip, the gain over Base64 (B-C), the pace of one packet a second, nonsense (T13), the limits (T24).
local function Wire() return AzerothAccord.Engine.Wire end
local function E() return AzerothAccord.Engine end
local clock, sent, got, hold, code, w
local function new()
	clock, sent, got, hold, code = 1000, {}, {}, false, 0
	w = Wire().New({ clock = function() return clock end, hold = function() return hold end, blocked = function() return false end, random = math.random,
		send = function(prefix, text, dist, target)
			if type(code) == "function" then local c = code(prefix, text) if c ~= 0 then return c end elseif code ~= 0 then return code end
			sent[#sent + 1] = { prefix = prefix, text = text, dist = dist, target = target, at = clock }
			return 0
		end,
		got = function(kind, bytes, dist, sender) got[#got + 1] = { kind, bytes, dist, sender } end })
end
local function pass(seconds) for _ = 1, seconds * 5 do clock = clock + 0.2 w:Pump() end end
local function noise(n) local t = {} for i = 1, n do t[i] = string.char(math.random(0, 255)) end return table.concat(t) end

describe("the text", function()
	it("carries every byte and has none of the forbidden ones", function()
		local all = {}
		for b = 0, 255 do all[#all + 1] = string.char(b) end
		all = table.concat(all)
		for _, bytes in ipairs({ "", all, all:reverse(), ("\0"):rep(50), "\1\1\1", noise(500) }) do
			local text = Wire().ToText(bytes)
			falsy(text:find("[%z\r\n]"))
			eq(Wire().FromText(text), bytes)
		end
		isNil(Wire().FromText("ab\1")) isNil(Wire().FromText("\1z"))
	end)

	it("writes a zero as one character: numbers are full of them", function()
		eq(#Wire().ToText(("\0"):rep(100)), 100)
		eq(#Wire().ToText(E().Bytes.Number(5, 5) .. E().Bytes.Number(1, 3)), 8)
	end)

	it("is at least 15% shorter than Base64 (B-C)", function()
		local bytes = noise(3000)
		local gain = 1 - #Wire().ToText(bytes) / #AzerothAccord.Config.Base64(bytes)
		log(("escape against Base64: %.1f%% shorter"):format(gain * 100))
		truthy(gain >= 0.15, gain)
	end)

	it("may be Base64 if the client loses bytes", function()
		Wire().Use("base64")
		new()
		local bytes = noise(700)
		w:Send("U", bytes, "GUILD", nil, "data")
		pass(10)
		for _, p in ipairs(sent) do falsy(p.text:sub(7):find("[^%w+/]")) w:Receive(p.text, "GUILD", "Bob") end
		eq(got[1][2], bytes)
		Wire().Use("escape")
	end)
end)

describe("the byte forms", function()
	it("a confirmation of a key is short, and comes back as it was", function()
		local Rev, by = E().Revision, E().Revision.Writer(("k"):rep(32))
		local id = E().Revision.Writer(("z"):rep(32)) .. ":Player-12-0000A0FF:" .. by
		for _, i in ipairs({ id, (id:gsub("%-12%-", "-012-")), id .. "x", "AAAA:Player-1-0000A0FF:" .. by }) do   -- the last three keep the long form
			local rev = { s = "_bind", i = i, a = "Player-12-0000A001", w = by, t = 500, n = 7, b = "{s1:vi1;}" }
			local raw = E().Wire.PackRevision(rev)
			local back, at = E().Wire.ReadRevision(raw, 1)
			deepEq(back, rev) eq(at, #raw + 1) eq(Rev.Leaf(back), Rev.Leaf(rev))
			eq(#raw < 60, i == id)
			for cut = 1, #raw - 1 do isNil((E().Wire.ReadRevision(raw:sub(1, cut), 1))) end
		end
	end)

	it("what a player writes about themselves says the GUID once, and the writer may be the one of the message", function()
		local by = E().Revision.Writer(("k"):rep(32))
		local guid = "Player-12-0000A001"
		for _, id in ipairs({ guid, guid .. ":self", guid .. ("x"):rep(70), "E:" .. guid, "Player-12-0000A00" }) do
			local rev = { s = "accounts", i = id, a = guid, w = by, t = 500, n = 7, b = "{s1:vi1;}", r = { "AAAAAAAAAAAA" } }
			for _, writer in ipairs({ false, by }) do
				local raw = Wire().PackRevision(rev, writer or nil)
				local back, at = Wire().ReadRevision("zz" .. raw, 3, writer or nil)
				deepEq(back, rev) eq(at, #raw + 3)
				for cut = 1, #raw - 1 do isNil((Wire().ReadRevision(raw:sub(1, cut), 1, writer or nil))) end
				if writer then isNil((Wire().ReadRevision(raw, 1)), "the message says no writer") end
				if not writer and id == guid then truthy(#raw < 60, #raw) end
			end
			eq(#Wire().PackRevision(rev, by), #Wire().PackRevision(rev) - 9)
			eq(#Wire().PackRevision(rev, ("B"):rep(12)), #Wire().PackRevision(rev), "another writer is said")
		end
	end)

	it("a revision comes back as it was, with the same leaf", function()
		local vectors = loadstring(Mock.ReadFixture("engine_vectors.lua"))()
		local raw, want = {}, {}
		for i, v in ipairs(vectors.revisions) do
			v.rev.b = v.rev.b and (E().Revision.Canonical(v.rev.b)) or nil
			if i % 5 == 0 then v.rev.a = "Player-1-abcdef01" end   -- a GUID in another spelling stays as it is
			if i % 5 == 1 then v.rev.a = "Player-16711681-ABCDEF01" end   -- a server whose first byte is the mark of the text form
			raw[#raw + 1], want[#want + 1] = Wire().PackRevision(v.rev), v.rev
		end
		local s, at = table.concat(raw), 1
		for _, rev in ipairs(want) do
			local back
			back, at = Wire().ReadRevision(s, at)
			deepEq(back, rev)
			eq(E().Revision.Leaf(back), E().Revision.Leaf(rev))
		end
		eq(at, #s + 1)
		for cut = 0, #raw[1] - 1 do isNil((Wire().ReadRevision(raw[1]:sub(1, cut), 1))) end
		for _ = 1, 300 do pcall(Wire().ReadRevision, noise(60), 1) end
		eq(#Mock.errors, 0)
	end)

	it("the head of a list too", function()
		local seal = { h = 2, w = "AAAAAAAAAAAB", t = 2 ^ 39 + 5, n = 2 ^ 24 - 1, L = { c = 1999 }, g = ("B"):rep(85) .. "A" }
		local head, at = Wire().ReadHead("xx" .. Wire().PackHead(seal), 3)
		eq(at, 3 + Wire().HEAD) eq(head.w, seal.w) eq(head.t, seal.t) eq(head.n, seal.n) eq(head.count, 1999) eq(head.g, seal.g) eq(head.h, 2)
		isNil((Wire().ReadHead(Wire().PackHead(seal):sub(1, -2), 1)))
	end)
end)

describe("packets", function()
	it("one when it fits, at most six, each within 255 with its prefix; more is refused", function()
		new()
		for _, n in ipairs({ 0, 1, 200, 235, 236, 500, 1300 }) do
			new()
			local bytes = noise(n)
			eq(w:Send("U", bytes, "GUILD", nil, "data"), true)
			pass(10)
			truthy(#sent <= 6)
			for _, p in ipairs(sent) do truthy(#p.text + #p.prefix <= 255) w:Receive(p.text, "GUILD", "Bob") end
			eq(#got, 1) eq(got[1][1], "U") eq(got[1][2], bytes) eq(got[1][4], "Bob")
		end
		new()
		local ok, why = w:Send("U", noise(1600), "GUILD", nil, "data")
		eq(ok, false) eq(why, "long")
		truthy(w:Send("U", noise(Wire().Room()), "GUILD", nil, "data"), "what Room says fits")
		eq(w:Send("U", ("the same words again and again "):rep(100), "GUILD", nil, "data"), true, "compressed")
	end)

	it("come in any order, doubled, from several senders at once; a missing one loses only its message (ENG-P4)", function()
		new()
		local a, b = noise(900), noise(900)
		w:Send("U", a, "GUILD", nil, "data") w:Send("U", b, "GUILD", nil, "data")
		pass(20)
		local n = #sent / 2
		for i = n, 1, -1 do w:Receive(sent[i].text, "GUILD", "Bob") w:Receive(sent[i].text, "GUILD", "Bob") w:Receive(sent[n + i].text, "GUILD", "Ann") end
		eq(#got, 2)
		new()
		w:Send("U", a, "GUILD", nil, "data") w:Send("U", b, "GUILD", nil, "data") pass(20)
		for i = 2, #sent do w:Receive(sent[i].text, "GUILD", "Bob") end
		eq(#got, 1) eq(got[1][2], b)
		clock = clock + Wire().ASSEMBLE + 1 w:Expire()
		eq(w.nOpen, 0) eq(w.stats.dropped.parts, 1)
	end)

	it("a message cut by a /reload never mixes with one of after it", function()
		new()
		local a, b = noise(900), noise(900)
		local first = w:Packets("U", a, "data")
		w:Receive(first[1], "GUILD", "Bob")
		local same = 0
		for _ = 1, 20 do   -- the numbers of a login do not begin where those of the last one did
			new()
			if w:Packets("U", b, "data")[1]:sub(5, 6) == first[1]:sub(5, 6) then same = same + 1 end
		end
		truthy(same <= 2, same)
		-- and when they do meet, the newer one counts
		new()
		w:Receive(first[1], "GUILD", "Bob")
		w.id = w.id - 1
		local second = {}
		for i, p in ipairs(w:Packets("U", b, "data")) do second[i] = p:sub(1, 4) .. first[1]:sub(5, 6) .. p:sub(7) end
		for _, p in ipairs(second) do w:Receive(p, "GUILD", "Bob") end
		eq(#got, 1) eq(got[1][2], b) eq(w.nOpen, 0)
		w:Receive(first[2], "GUILD", "Bob")                    -- the rest of a message so old that its number came round again
		clock = clock + Wire().ASSEMBLE + 1
		for _, p in ipairs({ second[1], second[3], second[4], second[2] }) do w:Receive(p, "GUILD", "Bob") end
		eq(#got, 2) eq(got[2][2], b)
	end)

	it("counts what is half here also when the parts of one number do not agree", function()
		new()
		w:Receive("3U21##a", "GUILD", "Bob")
		w:Receive("3U31##a", "GUILD", "Bob")
		clock = clock + Wire().ASSEMBLE + 1
		w:Receive("3U21##b", "GUILD", "Bob")
		eq(w.nOpen, 1) eq(w.open.Bob.n, 1)
		clock = clock + Wire().ASSEMBLE + 1
		w:Expire()
		eq(w.nOpen, 0) isNil(next(w.open))
	end)

	it("nonsense and other versions are dropped, with a reason (T13)", function()
		new()
		for _, p in ipairs({ { "", "version" }, { "2|HELLO|x", "version" }, { "4B1x", "version" }, { "3x1", "type" }, { "3B", "shape" }, { "3B9", "shape" }, { "3B2", "shape" },
			{ "3B25ab", "shape" }, { "3B1", "text" }, { "3B1q", "text" }, { "3B1znonsense", "text" }, { "3B1-\1", "text" } }) do
			local ok, why = w:Receive(p[1], "GUILD", "Bob")
			isNil(ok) eq(why, p[2], p[1])
		end
		isNil((w:Receive(nil, "GUILD", "Bob")))
		for _ = 1, 500 do w:Receive("3B" .. noise(20), "GUILD", "Bob") end
		eq(#Mock.errors, 0)
	end)

	it("a sender that only starts messages fills its own part of the memory (T24)", function()
		new()
		for i = 1, 50 do w:Receive("3U21" .. string.char(40 + i) .. "a" .. "x", "GUILD", "Flood") end
		eq(w.open.Flood.n, Wire().OPEN_SENDER)
		w:Send("U", noise(900), "GUILD", nil, "data") pass(10)
		for _, p in ipairs(sent) do w:Receive(p.text, "GUILD", "Bob") end
		eq(#got, 1)
	end)
end)

describe("the pace", function()
	it("ten at once, then one a second for each prefix; whispers apart", function()
		new()
		for _ = 1, 30 do w:Send("U", noise(150), "GUILD", nil, "data") end
		for _ = 1, 15 do w:Send("B", noise(100), "GUILD", nil, "control") end
		w:Pump()
		eq(#sent, 20, "ten of each prefix")
		pass(5)
		truthy(#sent >= 29 and #sent <= 30, #sent)
		new()
		for _ = 1, 40 do w:Send("U", noise(150), "WHISPER", "Bob", "data") end
		pass(5)
		truthy(#sent >= 19 and #sent <= 25, #sent)
	end)

	it("waits while the client holds, and after a no; the same packet goes again", function()
		new()
		hold = true
		w:Send("B", "x", "GUILD") pass(5) eq(#sent, 0)
		hold = false
		local n = 0
		code = function() n = n + 1 return n <= 3 and 3 or 0 end
		pass(5)
		eq(#sent, 0) truthy(n <= 3, "one try for each rest")
		pass(5) eq(#sent, 1) eq(w.stats.refused["3"], 3)
		code = 5
		w:Send("B", "y", "GUILD") pass(10)
		eq(w:Waiting("control"), 0, "an error that does not go away loses the message") eq(w.stats.lost, 1)
	end)

	it("a data lane that the client refuses never stops the questions", function()
		new()
		code = function(prefix) return prefix == Wire().PREFIX.data and 3 or 0 end
		for _ = 1, 20 do w:Send("U", noise(150), "GUILD", nil, "data") end
		for _ = 1, 15 do w:Send("B", noise(100), "GUILD", nil, "control") end
		pass(6)
		eq(#sent, 15) eq(w:Waiting("data"), 20, "nothing of the data is lost")
	end)

	it("who went offline costs one try, and delays nobody", function()
		new()
		code = 0
		local tries = 0
		local send = w.host.send
		w.host.send = function(prefix, text, dist, target) if target == "Gone" then tries = tries + 1 return 12 end return send(prefix, text, dist, target) end
		for _ = 1, 5 do w:Send("U", noise(150), "WHISPER", "Gone", "data") w:Send("U", noise(150), "WHISPER", "Bob", "data") end
		w:Send("D", "x", "WHISPER", "Gone")
		w:Send("U", noise(150), "GUILD", nil, "data")
		pass(2)
		eq(#sent, 6) eq(tries <= 2, true) eq(w:Waiting("data"), 0) eq(w:Waiting("control"), 0)
	end)

	it("a full lane takes no more, and the other one goes on (T24); a newer beacon takes the place of the waiting one", function()
		new()
		hold = true
		local taken = 0
		for _ = 1, 100 do if w:Send("U", noise(150), "GUILD", nil, "data") then taken = taken + 1 end end
		eq(taken, Wire().QUEUE.data) eq(w.stats.full, 40)
		eq(w:Send("B", "x", "GUILD", nil, "control", "beacon"), true)
		eq(w:Send("B", "y", "GUILD", nil, "control", "beacon"), true)
		hold = false eq(w:Waiting("control"), 1)
		w:Clear() eq(w:Waiting("data"), 0)
	end)
end)
