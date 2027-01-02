-- Hardening (M7.7; SPEC-11 §6): what a bad or broken guildmate's client can send, and Forever full names with a space.
-- Every case of §6.1-§6.3 must be refused without a Lua error (the harness fails a test on any error the client's
-- handler caught), without blocking the send queue and without changing the data already held. The guild has a member
-- and its alt (Bob, Bobalt), a cheater (Mallory), an officer and the Guild Master; the player is Testchar (ME).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Tr() return AzerothAccord.Transport end
local function Sy() return AzerothAccord.Sync end
local function Codec() return AzerothAccord.Codec end

local ME = "Player-1-0000A001"
local BOB, BOBALT, MAL, OFF, GM = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000BAD", "Player-1-000000FF", "Player-1-000000AA"

local function guild(myRank)
	Mock.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
		{ name = "Bob", rank = 3, guid = BOB }, { name = "Bobalt", rank = 4, guid = BOBALT },
		{ name = "Mallory", rank = 3, guid = MAL }, { name = "Officer", rank = 1, guid = OFF }, { name = "Boss", rank = 0, guid = GM },
	} }
end

local function R(fields)
	local r = { rev = 1, time = GetServerTime() }
	for k, v in pairs(fields) do r[k] = v end
	return r
end

local function acct(guid, chars, extra)
	local list = {}
	for i, g in ipairs(chars or { guid }) do list[i] = { guid = g } end
	local r = R{ id = guid, author = guid, token = "T" .. guid:sub(-3), chars = list }
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

-- The text of a message as a peer's client would send it, and its arrival from `sender` over `dist` (GUILD by default).
local function text(t, fields) return assert(Codec():Encode(t, fields)) end
local function arrive(t, fields, sender, dist) return Tr():OnReceive(text(t, fields), dist or "GUILD", sender) end
local function arriveRaw(raw, sender, dist) return Tr():OnReceive(raw, dist or "GUILD", sender) end
-- "2|<T>|" + Base64(flag .. payload): any bytes, as a broken or hostile client could send them.
local function wrap(t, flag, payload) return "2|" .. t .. "|" .. C_EncodingUtil.EncodeBase64(flag .. payload) end
local function cbor(v) return C_EncodingUtil.SerializeCBOR(v) end
local function deflate(s) return C_EncodingUtil.CompressString(s) end

-- The whole store of the guild as one text: a refused case must leave it exactly as it was.
local function canon(value)
	local t = type(value)
	if t == "string" then return ("%q"):format(value) end
	if t ~= "table" then return tostring(value) end
	local keys = {}
	for k in pairs(value) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) if type(a) ~= type(b) then return type(a) < type(b) end return a < b end)
	local parts = {}
	for _, k in ipairs(keys) do parts[#parts + 1] = "[" .. canon(k) .. "]=" .. canon(value[k]) end
	return "{" .. table.concat(parts, ",") .. "}"
end
local function snapshot()
	local out = {}
	for _, set in ipairs(S().SET_ORDER) do out[set] = S():Records(set) end
	return canon(out)
end

-- The send queue still moves: a message queued now goes out on the wire within a few seconds.
local function queueMoves()
	local calls = {}
	Tr().wire = function(prio, txt, dist, target, done) calls[#calls + 1] = dist done(0) end
	truthy(Tr():Send("GUILD", { t = "REQ", s = "accounts" }), "queued")
	Mock.Advance(3)
	eq(#calls >= 1, true, "the queue sent nothing")
	eq(Tr():Pending(), 0)
end

-- Bob and Bobalt are one account: each publishes its own record listing both.
local function bobAccount()
	truthy(S():Accept("accounts", acct(BOB, { BOB, BOBALT }), { sender = "Bob" }))
	truthy(S():Accept("accounts", acct(BOBALT, { BOBALT, BOB }), { sender = "Bobalt" }))
end

---------------------------------------------------------------------------------------------------------------------
-- §6.1 sizes
---------------------------------------------------------------------------------------------------------------------
describe("sizes (SPEC-11 §6.1)", function()
	before_boot(function() guild() end)

	it("a text over Codec.MAX_TEXT is dropped before any decoding", function()
		local before = snapshot()
		local ok, why = arriveRaw("2|REC|" .. ("A"):rep(Codec().MAX_TEXT), "Bob")
		falsy(ok); eq(why, "size")
		eq(snapshot(), before)
		queueMoves()
	end)

	it("CBOR over 16 KB after decompression is dropped (a small deflate 'bomb')", function()
		local payload = cbor({ s = "accounts", r = { { id = BOB, pad = ("z"):rep(20000) } } })
		local raw = wrap("REC", "\1", deflate(payload))
		truthy(#raw < 1000, "the text is small")
		local ok, why = arriveRaw(raw, "Bob")
		falsy(ok); eq(why, "size")
		queueMoves()
	end)

	it("a table deeper than 8 levels is dropped; 8 levels pass", function()
		local function nest(levels)
			local t = { leaf = true }
			for _ = 2, levels do t = { t } end
			return t
		end
		-- the message is level 1, r level 2, the record level 3: x adds the rest
		local ok8 = Codec():Decode(text("REC", { s = "accounts", r = { { id = "a", x = nest(5) } } }))
		notNil(ok8, "8 levels")
		local msg, why = Codec():Decode(text("REC", { s = "accounts", r = { { id = "a", x = nest(6) } } }))
		isNil(msg); eq(why, "depth")
		falsy(arrive("REC", { s = "accounts", r = { { id = "a", x = nest(40) } } }, "Bob"))
		queueMoves()
	end)

end)

---------------------------------------------------------------------------------------------------------------------
-- §6.2 malformed messages, forged authors, replayed revisions
---------------------------------------------------------------------------------------------------------------------
describe("malformed messages (SPEC-11 §6.2)", function()
	before_boot(function() guild() end)

	it("each broken form is dropped by the codec with its reason", function()
		local good = text("REC", { s = "accounts", r = { acct(BOB) } })
		local body = good:match("^2|REC|(.*)$")
		local cases = {
			{ "2|REC|@@@@", "base64" },                                           -- not Base64
			{ good:sub(1, #good - 5), nil },                                       -- truncated (base64, cbor or inflate)
			{ "2|REC|" .. body:sub(1, 8), nil },                                   -- truncated hard
			{ wrap("REC", "\2", cbor({ s = "accounts", r = {} })), "flag" },      -- unknown format byte
			{ wrap("REC", "\0", "\255\255\255"), "cbor" },                        -- broken CBOR
			{ wrap("REC", "\1", "not deflate at all"), "inflate" },              -- broken compression
			{ wrap("REC", "\0", cbor({ s = "accounts" })), "invalid" },          -- required field missing
			{ wrap("REC", "\0", cbor({ s = "accounts", r = "x" })), "invalid" }, -- required field of the wrong type
			{ wrap("REC", "\0", cbor({ s = 5, r = {} })), "invalid" },
			{ wrap("REC", "\0", cbor("just a string")), "shape" },               -- not a table
			{ "REC|1|abc", "shape" }, { "1|rec|AAAA", "shape" }, { "", "size" },
		}
		local before = snapshot()
		for i, c in ipairs(cases) do
			local ok, why = arriveRaw(c[1], "Bob")
			falsy(ok, "case " .. i)
			if c[2] then eq(why, c[2], "case " .. i) end
		end
		eq(snapshot(), before)
		queueMoves()
	end)

	it("survives garbage and random mutations of a good message", function()
		local good = text("REC", { s = "accounts", r = { acct(BOB, { BOB, BOBALT }) } })
		local seed = 12345
		local function rnd(n)
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed % n
		end
		for _ = 1, 300 do
			local bytes = {}
			for j = 1, rnd(300) + 1 do bytes[j] = string.char(rnd(256)) end
			arriveRaw(table.concat(bytes), "Mallory")
			arriveRaw("2|REC|" .. table.concat(bytes), "Mallory")
			local pos = rnd(#good) + 1
			arriveRaw(good:sub(1, pos - 1) .. string.char(rnd(256)) .. good:sub(pos + 1), "Bob")
			arriveRaw(good:sub(1, rnd(#good)), "Bob")
		end
		eq(#Mock.errors, 0)
		queueMoves()
	end)

	it("wrong types inside a well-formed message are refused, never an error", function()
		local before = snapshot()
		arrive("REC", { s = "accounts", r = { "string", 5, true, { 1, 2 }, { id = {} }, { id = "x", author = 7 } } }, "Bob")
		arrive("REC", { s = "nope", r = { acct(BOB) } }, "Bob")
		arrive("REC", { s = "accounts", r = { [5] = acct(BOB) } }, "Bob")
		arrive("HELLO", { s = "short" }, "Bob")
		arrive("BHELLO", { b = "short" }, "Bobalt")
		arrive("REQ", { s = "*", a = { "x", {}, 1.5, -1 } }, "Bob", "WHISPER")
		arrive("REQ", { s = "accounts", a = "x" }, "Bob", "WHISPER")
		arrive("DIGEST", { d = { [999] = "x", y = 5 } }, "Officer", "WHISPER")
		arrive("OHELLO", { s = "abc" }, "Officer", "OFFICER")
		eq(snapshot(), before)
		queueMoves()
	end)

	it("a truncated multipart text through the real library delivers nothing and blocks nothing", function()
		local seen = {}
		A().Bus:On("NET_MESSAGE", function(msg) seen[#seen + 1] = msg end)
		local pad = {}
		local x = 7
		for i = 1, 900 do   -- letters that do not compress away
			x = (x * 1103515245 + 12345) % 2147483648
			pad[i] = string.char(97 + math.floor(x / 65536) % 26)
		end
		local long = text("REC", { s = "accounts", r = { acct(BOB, nil, { pad = table.concat(pad) }) } })
		local chunks = Tr().Frame(long)
		truthy(#chunks >= 3)
		Mock.chat.Receive("AzAccord2", chunks[1], "GUILD", "Bob")
		Mock.chat.Receive("AzAccord2", chunks[2], "GUILD", "Bob")   -- the last part never comes
		eq(#seen, 0)
		Mock.chat.Receive("AzAccord2", "\003garbage-last", "GUILD", "Mallory")
		Mock.chat.Receive("AzAccord2", "\002orphan-middle", "GUILD", "Mallory")
		eq(#seen, 0)
		Mock.chat.Receive("AzAccord2", text("REQ", { s = "accounts" }), "GUILD", "Bobalt")
		eq(#seen, 1, "the next whole message goes through")
		queueMoves()
	end)

	it("a Lua error in a handler is caught by the Bus and the next message is handled", function()
		local errorsBefore = A().Bus.errorCount
		local handler = geterrorhandler()
		seterrorhandler(function() end)   -- the Bus reports to the game's handler: the test only counts here
		local heard = 0
		A().Bus:On("NET_MESSAGE", function() error("a broken listener") end)
		A().Bus:On("NET_MESSAGE", function() heard = heard + 1 end)
		arrive("REC", { s = "accounts", r = { acct(BOB) } }, "Bob")
		arrive("REC", { s = "accounts", r = { acct(BOBALT) } }, "Bobalt")
		seterrorhandler(handler)
		eq(heard, 2, "the next listener and the next message were handled")
		eq(A().Bus.errorCount - errorsBefore, 2)
		for i = #Mock.errors, 1, -1 do Mock.errors[i] = nil end
		queueMoves()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- §6.3 floods
---------------------------------------------------------------------------------------------------------------------
describe("floods (SPEC-11 §6.3)", function()
	before_boot(function() guild(1) end)   -- the player is an officer: it answers every request

	it("more than 256 KB decoded in a minute puts the sender in quarantine for 10 minutes", function()
		local bomb = wrap("REC", "\1", deflate(cbor({ s = "accounts", r = { { id = "x", pad = ("q"):rep(15000) } } })))
		local decodedBefore = Codec().stats.decoded
		for _ = 1, 17 do arriveRaw(bomb, "Mallory") end
		falsy(Tr():IsQuarantined("Mallory"), "17 x 15 KB is under 256 KB")
		arriveRaw(bomb, "Mallory")
		truthy(Tr():IsQuarantined("Mallory"))
		local decoded = Codec().stats.decoded
		eq(decoded - decodedBefore, 18, "the one over the budget was decoded, then dropped")
		-- every message of Mallory is dropped before decoding, even a good one; the others go through
		local ok, why = arrive("REC", { s = "accounts", r = { acct(MAL) } }, "Mallory")
		falsy(ok); eq(why, "quarantine")
		eq(Codec().stats.decoded, decoded)
		truthy(arrive("REC", { s = "accounts", r = { acct(BOB) } }, "Bob"))
		queueMoves()
		Mock.Advance(601)
		falsy(Tr():IsQuarantined("Mallory"))
		truthy(arrive("REC", { s = "accounts", r = { acct(MAL) } }, "Mallory"))
	end)

	it("/accord debug counts the senders in quarantine, never names them", function()
		Tr():Quarantine("Mallory")
		Mock.ClearOutput()
		Mock.Slash("/accord debug")
		local out = table.concat(Mock.PlainOutput(), "\n")
		contains(out, "senders in quarantine: 1 now")
		falsy(out:find("Mallory", 1, true))
	end)

	it("a change of guild starts the counters again", function()
		Tr():Quarantine("Mallory")
		for _ = 1, 3 do arrive("HELLO", { s = "" }, "Bob") end
		A().Bus:Emit("GUILD_CHANGED", nil, A().GuildKey:Current())
		falsy(Tr():IsQuarantined("Mallory"))
		eq(Tr():QuarantineCount(), 0)
	end)

	it("a flood never stops the client's own sending", function()
		local calls = {}
		Tr().wire = function(prio, txt, dist, target, done) calls[#calls + 1] = dist done(0) end
		Tr():Send("GUILD", { t = "REQ", s = "accounts" })
		for _ = 1, 200 do arriveRaw("2|REC|@@@@", "Mallory") end
		for _ = 1, 30 do arrive("HELLO", { s = "" }, "Bob") end
		Tr():Send("OFFICER", { t = "SALT", k = "q" })
		Mock.Advance(3)
		eq(#calls, 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- §6.6 Forever full names with a space
---------------------------------------------------------------------------------------------------------------------
local ANNA, LUCA, MARIA = "Player-1-0000A001", "Player-1-00000C01", "Player-1-00000C02"

local function spacedGuild()
	Mock.player.name = "Anna Rossi"
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Luca Bianchi", rank = 3, guid = LUCA, level = 60, note = "main: Maria De Santis" },
		{ name = "Maria De Santis-OtherRealm", rank = 4, guid = MARIA, level = 58 },
		{ name = "Bob", rank = 3, guid = BOB, level = 60, note = "alt: luca bianchi, tank" },
		{ name = "Mallory", rank = 3, guid = MAL, level = 60 },
	} }
end

describe("names with a space (SPEC-11 §6.6)", function()
	before_boot(function() spacedGuild() end)

	it("splits the realm at the last hyphen, in one place", function()
		local C = A().Compat
		deepEq({ C.SplitName("Name Surname-Realm") }, { "Name Surname", "Realm" })
		deepEq({ C.SplitName("Name Surname") }, { "Name Surname" })
		deepEq({ C.SplitName("Bob-Realm") }, { "Bob", "Realm" })
		deepEq({ C.SplitName("Bob") }, { "Bob" })
		deepEq({ A().Roster.SplitName("Maria De Santis-OtherRealm") }, { "Maria De Santis", "OtherRealm" })
		truthy(C.PlainName("Name Surname")); truthy(C.PlainName("Bob-Realm"))
		falsy(C.PlainName(" Name")); falsy(C.PlainName("Name  Surname")); falsy(C.PlainName("Name|cff")); falsy(C.PlainName(""))
	end)

	it("the sender: the player itself, a roster member, with and without the realm", function()
		local T_ = Tr()
		truthy(T_.IsSelf("Anna Rossi")); truthy(T_.IsSelf("Anna Rossi-TestRealm"))
		falsy(T_.IsSelf("Anna Rossi-OtherRealm")); falsy(T_.IsSelf("Anna")); falsy(T_.IsSelf("Rossi"))
		eq(S():Member("Luca Bianchi").guid, LUCA)
		eq(S():Member("Luca Bianchi-TestRealm").guid, LUCA)
		eq(S():Member("Maria De Santis-OtherRealm").guid, MARIA)
		isNil(S():Member("Maria De Santis"), "another realm's member needs its realm")
		isNil(S():Member("Luca"))
		eq(A().Roster:ByName("luca bianchi").guid, LUCA)
		eq(A().Roster:ByGUID(MARIA).short, "Maria De Santis")
		-- the player's own echo is no message from someone else
		eq(select(2, Tr():OnReceive(text("REQ", { s = "x" }), "GUILD", "Anna Rossi")), "self")
	end)

	it("public notes: the 3-, then 2-, then 1-word name of a roster member", function()
		local P = A().Accounts.ParseNote
		local roster = { ["luca bianchi"] = 1, ["maria de santis"] = 2, ["bob"] = 3, ["ann"] = 4, ["ann lee"] = 5 }
		local function look(n) return roster[n:lower()] end
		deepEq({ P("alt: Luca Bianchi, tank", look) }, { "alt", "Luca Bianchi", 1 })
		deepEq({ P("main: Maria De Santis | healer", look) }, { "main", "Maria De Santis", 2 })
		deepEq({ P("Main: bob the tank", look) }, { "main", "bob", 3 })
		deepEq({ P("alt: Ann Lee/Ann", look) }, { "alt", "Ann Lee", 5 }, "the longer name wins")
		deepEq({ P("alt: Ann; Lee", look) }, { "alt", "Ann", 4 })
		deepEq({ P("main: Luca Bianchi.", look) }, { "main", "Luca Bianchi", 1 })
		isNil(P("alt: Nobody Here", look))
		isNil(P("main: Luca", look))
		-- the groups read them: Luca's note names Maria (main), Bob's note names Luca (alt)
		local groups = A().Accounts:Groups()
		local found
		for _, g in ipairs(groups) do if g.byGUID[LUCA] and g.byGUID[MARIA] and g.byGUID[BOB] then found = g end end
		notNil(found, "one hinted group of Maria De Santis, Luca Bianchi and Bob")
	end)

	it("/accord debug hides the whole name and each of its words", function()
		local Diag = A().Diagnostics
		local out = Diag.Redact("Anna Rossi-TestRealm whispered Luca Bianchi; Rossi and Bianchi and De Santis left, Maria too")
		falsy(out:find("Anna", 1, true)); falsy(out:find("Rossi", 1, true))
		falsy(out:find("Luca", 1, true)); falsy(out:find("Bianchi", 1, true))
		falsy(out:find("Santis", 1, true)); falsy(out:find("Maria", 1, true))
		contains(out, "De", "a word under 3 characters stays")
		contains(out, "whispered")
	end)

	it("a whisper and an invitation take the whole name", function()
		local told, invited
		ChatFrame_SendTellWithMessage = function(name, msg) told = { name, msg } end
		C_PartyInfo = C_PartyInfo or {}
		local oldInvite = C_PartyInfo.InviteUnit
		C_PartyInfo.InviteUnit = function(name) invited = name end
		truthy(A().Compat.Chat.OpenWhisper("Luca Bianchi", "hello"))
		deepEq(told, { "Luca Bianchi", "hello" })
		truthy(A().Compat.Group.Invite("Luca Bianchi-TestRealm"))
		eq(invited, "Luca Bianchi-TestRealm")
		ChatFrame_SendTellWithMessage = nil
		falsy(A().Compat.Chat.OpenWhisper("Luca Bianchi", "hello"), "no '/w Luca Bianchi hello': it would whisper Luca")
		C_PartyInfo.InviteUnit = oldInvite
	end)

	it("the co-play suggestions show and whisper the whole name", function()
		local told
		ChatFrame_SendTell = function(name) told = name end
		local list = A().Suggest.List({ limit = 10 })
		local names = {}
		for _, s in ipairs(list) do names[#names + 1] = s.name end
		contains(names, "Luca Bianchi")
		truthy(A().Suggest:Whisper(LUCA))
		eq(told, "Luca Bianchi")
		ChatFrame_SendTell = nil
	end)

	it("table cells cut a long name on one line", function()
		local Widgets = A().Widgets
		local t = Widgets.DataTable(UIParent, { { id = "name", title = "Name", width = 60, text = function(d) return d.name end } }, {})
		t:SetData({ { name = "Maria De Santis-OtherRealm" } })
		t:Refresh()
		local cell = t.rows[1].cells[1]
		eq(Mock.Look(cell).wordWrap, false)
		cell.IsTruncated = function() return true end
		deepEq(t.CutTexts(t.rows[1]), { "Maria De Santis-OtherRealm" })
	end)
end)

describe("names with a space round-trip through every data set (SPEC-11 §6.6)", function()
	before_boot(function() spacedGuild() end)

	-- a record through the codec, encoded and decoded, then written as its author's (Tests/lib/engine_store.lua)
	local function through(set, rec, sender)
		local msg = assert(Codec():Decode(text("REC", { s = set, r = { rec } })))
		truthy(S():Accept(set, msg.r[1], { sender = sender, dist = "GUILD" }))
		return S():Get(set, rec.id)
	end

	it("accounts: the character names of a record", function()
		local rec = R{ id = LUCA, author = LUCA, token = "TLUCA", main = LUCA,
			chars = { { guid = LUCA, name = "Luca Bianchi", realm = "TestRealm" }, { guid = MAL, name = "Luca Secondo", inGuild = false, guild = "Other Guild" } } }
		local back = through("accounts", rec, "Luca Bianchi")
		deepEq(back.chars, rec.chars)
		-- and the player's own record, as Accounts writes it
		truthy(A().Accounts:RegisterSelf())
		A().Accounts:Publish()
		local own = S():Get("accounts", ANNA)
		notNil(own)
		eq(own.chars[1].name, "Anna Rossi")
	end)

	it("bank logs: 'kind,name,...' with a full name", function()
		local Log = A().BankLog
		local entries = { { kind = "withdraw", name = "Luca Bianchi-TestRealm", itemID = 2589, count = 5, t = 1767225600 },
			{ kind = "deposit", name = "Maria De Santis", itemID = 0, count = 1000, t = 1767222000 } }
		local list = Log.Decode(Log.Encode(entries))
		eq(#list, 2)
		local names = { list[1].name, list[2].name }
		contains(names, "Luca Bianchi-TestRealm"); contains(names, "Maria De Santis")
	end)

	it("bank requests: the requester's name", function()
		local id = LUCA .. ":1"
		through("bankreq", R{ id = id, author = LUCA, requester = LUCA, kind = "withdraw", status = "open", itemID = 2589, count = 2,
			created = GetServerTime(), history = { { s = "open", by = LUCA, t = GetServerTime() } } }, "Luca Bianchi")
		local list = A().BankRequests:List({})
		local found
		for _, r in ipairs(list) do if r.id == id then found = r end end
		notNil(found)
		eq(found.name, "Luca Bianchi")
	end)

	it("the personal backup", function()
		local Acc = A().Accounts
		Acc:RegisterSelf()
		Acc:Register{ guid = "Player-1-0000A002", name = "Anna Seconda", classID = 5, level = 40, guild = A().GuildKey:Current() }
		local exported = A().Backup:Export()
		local content = A().Backup.Decode(exported)
		notNil(content)
		local chars = content.account.chars[GetNormalizedRealmName()]
		eq(chars[ANNA].name, "Anna Rossi")
		eq(chars["Player-1-0000A002"].name, "Anna Seconda")
	end)

	it("the demo guild has two full names and they read back", function()
		local D = A().DemoData.Build(GetServerTime())
		local spaced = {}
		for _, m in ipairs(D.roster or D.members or {}) do if m.name and m.name:find(" ") then spaced[#spaced + 1] = m.name end end
		eq(#spaced >= 2, true)
		for _, n in ipairs(spaced) do eq((A().Compat.SplitName(n)), n:match("^(.-)%-") or n) end
	end)
end)

describe("names with a space between real clients (simulator)", function()
	it("records and pushes by whisper reach a full name", function()
		local sim = Sim.new{ clients = 3, names = { "Anna Rossi", "Luca Bianchi", "Maria De Santis" }, officers = { 3 }, seed = 21 }
		for i = 1, 3 do
			local c = sim:client(i)
			local guid = c:guid()
			truthy(c:addon().Store:Put("accounts", guid, { token = "T" .. i, chars = { { guid = guid, name = c.name } } }))
		end
		sim:advance(400)
		for i = 1, 3 do
			local S_ = sim:client(i):addon().Store
			for j = 1, 3 do
				local r = S_:Get("accounts", sim:client(j):guid())
				notNil(r, i .. " has " .. j)
				eq(r.chars[1].name, sim:client(j).name)
			end
		end
		-- a client that lost its data gets it back by whisper from the officer
		local b = sim:client(2)
		b:logout()
		b.saved = {}
		b:login()
		sim:advance(400)
		notNil(b:addon().Store:Get("accounts", sim:client(1):guid()), "pushed by WHISPER to 'Luca Bianchi'")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- §6.5 the 1000 logins
---------------------------------------------------------------------------------------------------------------------
-- A guild of BURST members, all with the addon (the worst case), 10 officers, all aligned before a restart of the
-- server; they all log in within 60 seconds; in the first 10 minutes 50 of them write something; 1% of the messages are
-- lost, latency 0.05-0.5 s. The clients are lean (Sim option `lean`: libraries, Core and the network layer, which is all
-- that sends anything here) and hold the same record tables (each store indexes its own copy of the references), so a
-- thousand of them fit in memory (with one shared set of roster rows, and the mock's pure decoding shared between
-- them: Sim option `lean`); the roster does not change during the burst, so the server's answer to a roster request
-- (GUILD_ROSTER_UPDATE) is left out. It runs with --long (the Long tests workflow): 3-5 GB of memory and a few minutes.
local BURST = 1000

describe("the 1000 logins (SPEC-11 §6.5)", function()
end)
