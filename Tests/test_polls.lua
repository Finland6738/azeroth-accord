-- The polls (M14.4; SPEC-18 §5, POLL-01..POLL-06; SPEC-10 Q59, Q60): an officer opens a poll, a member cannot; a second
-- vote from an alt is refused (criterion), also with a new token and from a character joined later; main and alt through
-- two notaries keep one ballot; the totals are the same on every client, also for one that comes days later (criterion);
-- no view and no record names a voter (criterion); results at the end or live from 5 votes; a vote after the closing; a
-- v0.13 notary never receives a BALLOT; the queue without officers and the closing with a vote queued; a ballot before
-- its poll; the locked content; the Action Center and the notices; the page; the switch "bulletin"; the traffic.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function P() return AzerothAccord.Polls end
local function V() return AzerothAccord.PollsView end

local ME = "Player-1-0000A001"
local OFF, OFF2 = "Player-1-000000FF", "Player-1-000000F2"
local BOB, BOBALT, CAT, DAN = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000CA7", "Player-1-00000DA1"
local NAME = { [OFF] = "Officer", [OFF2] = "Second", [BOB] = "Bob", [BOBALT] = "Bobalt", [CAT] = "Cat", [DAN] = "Dan" }
local DAY, HOUR = 86400, 3600

local function setup(myRank, features)
	return function(M)
		M.features = features or { bulletin = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Second", rank = 1, guid = OFF2, level = 60, class = "PALADIN", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Bobalt", rank = 4, guid = BOBALT, level = 20, class = "ROGUE", online = true },
			{ name = "Cat", rank = 3, guid = CAT, level = 60, class = "DRUID", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 55, class = "WARRIOR", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function must(rec, why) truthy(rec, tostring(why)) return rec end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

-- An `accounts` record as the character itself publishes it, written straight into the store.
local function account(guid, chars, token)
	local list = {}
	for i, g in ipairs(chars or { guid }) do list[i] = { guid = g, name = "C" .. i } end
	local old = S():Get("accounts", guid)
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = (old and old.rev or 0) + 1, time = now(),
		token = token or ("TOKEN" .. guid:sub(-4)), chars = list }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

local function world()
	account(ME, { ME }, "MYTOKEN")
	account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
	account(CAT, { CAT }, "CATTOKEN"); account(DAN, { DAN }, "DANTOKEN")
end

local function salt(byteValue) return A().Config.Base64(string.rep(string.char(byteValue), 32)) end
local function ready() world() truthy(A().Notary:AddSalt(salt(7), 1000)) end

local function capture()
	local sent = {}
	local T_ = A().Transport
	local orig = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = { dist = dist, msg = msg, opts = opts or {} }
		return orig(self, dist, msg, opts)
	end
	return sent
end

-- The peers this client heard: { name, guid, officer, speaks M14 }.
local function present(list)
	local p, b = {}, {}
	for _, e in ipairs(list) do
		p[e[1]] = { guid = e[2], at = GetTime(), officer = e[3] == true }
		b[e[1]] = e[4] ~= false or nil
	end
	A().Sync.state.present, A().Sync.state.bulletin = p, b
end

local function poll(author, fields)
	local t = (fields and fields.created) or now()
	local r = { id = "Q:" .. t, author = author, rev = 1, time = t, q = "Which evening?", o = { "Friday", "Saturday" },
		closes = t + 3 * DAY, results = "end", created = t, state = "open" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function ballot(author, p, o, a, fields)
	a = a or ("a1"):rep(8)
	local r = { id = "B:" .. p.created .. ":" .. a, author = author, rev = 1, time = p.created, poll = p.id, o = o or 1,
		p = ("b2"):rep(16), t = ("c3"):rep(8) }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(set, rec, sender) return S():Accept(set, rec, { sender = NAME[sender or rec.author], dist = "GUILD" }) end
local function taken(set, rec, sender) local ok, why = accept(set, rec, sender) eq(why, nil) eq(ok, true) end
local function refused(set, rec, sender, why)
	local ok, w = accept(set, rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

local function open(spec)
	spec = spec or {}
	spec.q = spec.q or "Which evening?"
	spec.options = spec.options or { "Friday", "Saturday", "Sunday" }
	return must(P():Create(spec))
end

---------------------------------------------------------------------------------------------------------------------
describe("who opens a poll (POLL-01)", function()
	before_boot(setup(1))

	it("an officer opens a poll with 2 to 6 choices, closing in 3 days by default", function()
		local rec = open()
		eq(rec.id, "Q:" .. rec.created)
		eq(rec.closes, rec.created + 3 * DAY)
		eq(rec.results, "end"); eq(rec.state, "open")
		deepEq(rec.o, { "Friday", "Saturday", "Sunday" })
		eq(P():Get(rec.id).status, "open")
		eq(P():Get(rec.id).voters, 0)
		eq(select(2, P():Create({ q = "Q", options = { "One" } })), "options")
		eq(select(2, P():Create({ q = "Q", options = { "1", "2", "3", "4", "5", "6", "7" } })), "options")
		eq(select(2, P():Create({ q = "Q", options = { "Yes", "yes" } })), "same")
		eq(select(2, P():Create({ q = "", options = { "A", "B" } })), "question")
		eq(select(2, P():Create({ q = ("q"):rep(121), options = { "A", "B" } })), "question")
		eq(select(2, P():Create({ q = "Q", options = { ("o"):rep(41), "B" } })), "option")
		eq(select(2, P():Create({ q = "Q", options = { "A", "B" }, hours = 0 })), "hours")
		eq(select(2, P():Create({ q = "Q", options = { "A", "B" }, hours = 14 * 24 + 1 })), "hours")
		eq(select(2, P():Create({ q = "Q", options = { "A", "B" }, results = "never" })), "results")
		local live = open({ q = "Q|x", options = { "A|", "B" }, hours = 1, results = "live" })
		eq(live.q, "Q x"); eq(live.o[1], "A")
		eq(live.closes, live.created + HOUR)
	end)

	it("keeps at most five open polls", function()
		for i = 1, 5 do Mock.StepClock(1) open({ q = "Poll " .. i }) end
		Mock.StepClock(1)
		eq(select(2, P():Create({ q = "Sixth", options = { "A", "B" } })), "limit")
		eq(P():OpenCount(), 5)
	end)

	it("takes a poll from an officer, none from a member, also a forged one", function()
		taken("polls", poll(OFF))
		Mock.StepClock(5)
		refused("polls", poll(BOB), BOB, "authority")
		refused("polls", poll(OFF), BOB, "authority")   -- an officer's poll relayed by a member
		Mock.StepClock(5)
		refused("polls", poll(OFF, { o = { "Only one" } }), nil, "owner")
		refused("polls", poll(OFF, { closes = now() + 15 * DAY }), nil, "owner")
		refused("polls", poll(OFF, { id = "Q:12" }), nil, "owner")
		refused("polls", poll(OFF, { o = { "Same", "Same" } }), nil, "owner")
		refused("polls", poll(OFF, { voter = BOB }), nil, "owner")
	end)

	it("locks the question, the choices and how results show; the closing only moves later and while open", function()
		local p = poll(OFF)
		taken("polls", p)
		local function next_(fields) local r = poll(OFF, fields) r.rev = (fields.rev or 2) r.time = fields.time or now() return r end
		Mock.StepClock(60)
		refused("polls", next_({ created = p.created, q = "Another question" }), nil, "locked")
		refused("polls", next_({ created = p.created, o = { "Friday", "Sunday" } }), nil, "locked")
		refused("polls", next_({ created = p.created, results = "live" }), nil, "locked")
		refused("polls", next_({ created = p.created, closes = p.closes - HOUR }), nil, "locked")
		taken("polls", next_({ created = p.created, closes = p.closes + DAY }))
		taken("polls", next_({ created = p.created, closes = p.closes + DAY, state = "cancelled", rev = 3 }))
		refused("polls", next_({ created = p.created, closes = p.closes + DAY, state = "open", rev = 4 }), nil, "locked")
	end)

	it("an extension written after the closing is refused", function()
		local p = poll(OFF, { closes = now() + HOUR })
		taken("polls", p)
		Mock.StepClock(2 * HOUR)
		local r = poll(OFF, { created = p.created, closes = p.closes + DAY })
		r.rev, r.time = 2, now()
		refused("polls", r, nil, "locked")
	end)

	it("an officer extends and cancels its open poll", function()
		local rec = open()
		local ext = must(P():Extend(rec.id, 24))
		eq(ext.closes, rec.closes + DAY)
		eq(select(2, P():Extend(rec.id, 11 * 24)), "hours", "at most 14 days after the opening")
		must(P():Cancel(rec.id))
		eq(P():Get(rec.id).status, "cancelled")
		eq(select(2, P():Cancel(rec.id)), "state")
		eq(select(2, P():Extend(rec.id, 1)), "state")
	end)
end)

describe("a member and polls", function()
	before_boot(setup(3))

	it("cannot open, extend or cancel one", function()
		eq(select(2, P():Create({ q = "Q", options = { "A", "B" } })), "authority")
		taken("polls", poll(OFF))
		local id = next(S():Records("polls"))
		eq(select(2, P():Extend(id, 1)), "authority")
		eq(select(2, P():Cancel(id)), "authority")
		falsy(P():Get(id).canCancel)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the notary of the polls (POLL-03)", function()
	before_boot(setup(1))

	it("records a vote as a ballot with pseudonyms of the poll, the time of the poll and no name", function()
		ready()
		local p = open()
		Mock.StepClock(HOUR)
		local r, rec = P():Notarize(BOB, p.id, 2)
		eq(r, "ok")
		local raw = A().Notary:Current()
		local key = A().Accounts:AccountKey(BOB)
		eq(key, BOB)   -- the smaller GUID of the account
		eq(rec.id, "B:" .. p.created .. ":" .. P().AccountPseudonym(raw, p.id, key))
		eq(rec.p, P().TokenPseudonym(raw, p.id, "BOBTOKEN"))
		eq(rec.t, P().CharPseudonym(raw, p.id, BOB))
		eq(rec.time, p.created, "the record does not say when the vote was given")
		eq(rec.o, 2); eq(rec.poll, p.id); eq(rec.author, ME)
		for k, v in pairs(rec) do
			if k ~= "author" then
				falsy(tostring(v):find("Player-", 1, true), "no GUID in " .. k)
				falsy(tostring(v):find("Bob", 1, true), "no name in " .. k)
			end
		end
		-- another poll gives other pseudonyms: two ballots of one account are not linked
		Mock.StepClock(1)
		local q = open({ q = "Other" })
		local _, rec2 = P():Notarize(BOB, q.id, 1)
		ne(select(2, P().ParseBallot(rec2.id)), select(2, P().ParseBallot(rec.id)))
		ne(rec2.p, rec.p); ne(rec2.t, rec.t)
	end)

	it("works with the bit library of WoW Forever (no ror), also a build with signed results", function()
		isNil(bit.ror); isNil(bit.tobit)
		Mock.UseBit("signed")
		ready()
		local p = open()
		local r, rec = P():Notarize(BOB, p.id, 2)
		eq(r, "ok")
		local raw = A().Notary:Current()
		Mock.UseBit("unsigned")
		eq(rec.id, "B:" .. p.created .. ":" .. P().AccountPseudonym(raw, p.id, A().Accounts:AccountKey(BOB)))
		eq(rec.p, P().TokenPseudonym(raw, p.id, "BOBTOKEN"), "the same pseudonyms under either convention")
		eq(rec.t, P().CharPseudonym(raw, p.id, BOB))
	end)

	it("refuses a second vote from an alt (criterion), again, after a new token and from a character joined later", function()
		ready()
		local p = open()
		eq(P():Notarize(BOB, p.id, 1), "ok")
		eq(P():Notarize(BOB, p.id, 2), "dup")
		eq(P():Notarize(BOBALT, p.id, 2), "dup", "the alt")
		-- a new computer: a new account token
		account(BOB, { BOB, BOBALT }, "NEWTOKEN"); account(BOBALT, { BOBALT, BOB }, "NEWTOKEN")
		eq(P():Notarize(BOBALT, p.id, 2), "dup")
		-- a character with a smaller GUID joins the account later: the account key changes
		local EARLY = "Player-1-00000001"
		A().Store:Records("accounts")[EARLY] = nil
		Mock.guild.Set{ name = "Accord", myRank = 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, online = true },
			{ name = "Bobalt", rank = 4, guid = BOBALT, level = 20, online = true },
			{ name = "Early", rank = 4, guid = EARLY, level = 10, online = true },
		} }
		Mock.Fire("GUILD_ROSTER_UPDATE")
		account(EARLY, { EARLY, BOB, BOBALT }, "NEWTOKEN")
		account(BOB, { BOB, BOBALT, EARLY }, "NEWTOKEN"); account(BOBALT, { BOBALT, BOB, EARLY }, "NEWTOKEN")
		eq(A().Accounts:AccountKey(BOB), EARLY)
		eq(P():Notarize(EARLY, p.id, 2), "dup", "the character joined later")
		eq(P():Totals(p.id), 1)
	end)

	it("refuses a second vote given under another salt of the ring", function()
		ready()
		local p = open()
		eq(P():Notarize(BOB, p.id, 1), "ok")
		truthy(A().Notary:AddSalt(salt(3), 500))   -- an older salt shows up: it becomes the current one
		eq(P():Notarize(BOBALT, p.id, 1), "dup")
		eq(P():Notarize(CAT, p.id, 1), "ok")
		eq(P():Totals(p.id), 2)
	end)

	it("main and alt through two notaries write the same id: every client keeps the higher notary's (§5.3)", function()
		ready()
		local p = open()
		local _, one = P():Notarize(BOB, p.id, 1)
		S():Records("ballots")[one.id] = nil   -- the other notary never saw it
		local _, two = P():Notarize(BOBALT, p.id, 2)
		eq(two.id, one.id, "the account key is the same")
		S():Records("ballots")[two.id] = nil
		local low = ballot(OFF2, p, 1, select(2, P().ParseBallot(one.id)))
		local high = ballot(OFF, p, 2, select(2, P().ParseBallot(one.id)))
		truthy(OFF > OFF2)
		taken("ballots", low)
		taken("ballots", high)
		eq(S():Get("ballots", one.id).author, OFF)
		S():Records("ballots")[one.id] = nil
		taken("ballots", high)
		local okLow, why = accept("ballots", low)
		falsy(okLow); eq(why, "older")
		eq(S():Get("ballots", one.id).author, OFF)
		eq(P():Totals(p.id), 1)
	end)

	it("refuses a vote after the closing, for a choice that is not there, for an unknown poll; needs a salt", function()
		world()
		local p = open({ hours = 1 })
		eq(P():Notarize(BOB, p.id, 1), "nosalt")
		truthy(A().Notary:AddSalt(salt(7), 1000))
		eq(P():Notarize(BOB, p.id, 4), "option")
		eq(P():Notarize(BOB, "Q:123", 1), "unknown")
		eq(P():Notarize("Player-1-00099999", p.id, 1), "unknown")
		Mock.StepClock(HOUR)
		eq(P():Notarize(BOB, p.id, 1), "closed")
		local q = open({ q = "Cancelled" })
		must(P():Cancel(q.id))
		eq(P():Notarize(BOB, q.id, 1), "closed")
	end)

	it("refuses a voter whose token another character publishes (conflict)", function()
		ready()
		account(DAN, { DAN }, "BOBTOKEN")
		local p = open()
		eq(P():Notarize(BOB, p.id, 1), "conflict")
	end)

	it("answers BALLOT whispers: a second vote from an alt is a dup; members and a flood are refused", function()
		ready()
		local p = open()
		local sent = capture()
		P():OnMessage({ t = "BALLOT", k = "v", p = p.id, o = 1, n = "aaaa" }, "Bob", "WHISPER")
		P():OnMessage({ t = "BALLOT", k = "v", p = p.id, o = 2, n = "bbbb" }, "Bobalt", "WHISPER")
		P():OnMessage({ t = "BALLOT", k = "v", p = p.id, o = 2, n = "cccc" }, "Bob", "GUILD")   -- never on GUILD
		local receipts = {}
		for _, e in ipairs(sent) do
			if e.msg.t == "BALLOT" then
				eq(e.dist, "WHISPER")
				receipts[#receipts + 1] = e.opts.target .. ":" .. e.msg.r .. ":" .. e.msg.n
			end
		end
		deepEq(receipts, { "Bob:ok:aaaa", "Bobalt:dup:bbbb" })
		eq(P():Totals(p.id), 1)
		for i = 1, 25 do P():OnMessage({ t = "BALLOT", k = "v", p = p.id, o = 1, n = "f" .. i }, "Cat", "WHISPER") end
		eq(sent[#sent].msg.r, "rate")
		eq(P():Totals(p.id), 2)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("ballots in the store (POLL-02, POLL-04)", function()
	before_boot(setup(3))

	it("takes a ballot from an officer only, rev 1, with the right shape", function()
		local p = poll(OFF)
		taken("polls", p)
		taken("ballots", ballot(OFF, p, 2))
		refused("ballots", ballot(BOB, p, 1, ("d4"):rep(8)), BOB, "authority")
		refused("ballots", ballot(OFF, p, 1, ("e5"):rep(8)), BOB, "authority")   -- relayed by a member
		refused("ballots", ballot(OFF, p, 1, ("e5"):rep(8), { rev = 2 }), nil, "owner")
		refused("ballots", ballot(OFF, p, 3, ("e5"):rep(8)), nil, "owner")       -- a choice the poll lacks
		refused("ballots", ballot(OFF, p, 1, ("e5"):rep(8), { p = "short" }), nil, "owner")
		refused("ballots", ballot(OFF, p, 1, ("e5"):rep(8), { time = now() + 5 }), nil, "owner")   -- not the poll's time
		refused("ballots", ballot(OFF, p, 1, ("e5"):rep(8), { voter = BOB }), nil, "owner")
		refused("ballots", ballot(OFF, p, 1, ("E5"):rep(8)), nil, "owner")
		-- the same id written again by the same notary with another choice: never replaced
		refused("ballots", ballot(OFF, p, 1), nil, Mock.engine and "same" or "immutable")   -- two notaries: Tests/test_engine_officers.lua
		eq(S():Get("ballots", ballot(OFF, p).id).o, 2)
		eq(P():Totals(p.id), 1)
	end)

	it("a ballot before its poll waits, quietly, and counts once the poll arrives", function()
		local p = poll(OFF)
		local ok_, why = accept("ballots", ballot(OFF, p, 1))
		falsy(ok_); eq(why, "wait")
		eq(S():Count("ballots"), 0)
		eq(#P().waiting, 1)
		local accepted, rejected = S():Receive("ballots", { ballot(OFF, p, 2, ("d4"):rep(8)) }, "Officer", "GUILD")
		eq(accepted, 0); eq(rejected, 0, "not counted against the sender")
		taken("polls", p)
		eq(S():Count("ballots"), 2)
		eq(#P().waiting, 0)
		local n, counts = P():Totals(p.id)
		eq(n, 2); deepEq(counts, { 1, 1 })
	end)

	it("a poll and its ballots go 30 days after the closing; a cancelled poll's ballots are kept but not counted", function()
		local p = poll(OFF, { closes = now() + HOUR })
		taken("polls", p)
		taken("ballots", ballot(OFF, p, 1))
		Mock.StepClock(2 * HOUR)
		eq(#P():List({ closed = true }), 1)
		Mock.StepClock(29 * DAY)
		S():Prune()
		eq(S():Count("polls"), 1)
		Mock.StepClock(DAY)
		S():Prune()
		eq(S():Count("polls"), 0)
		eq(S():Count("ballots"), 0)
		eq(#P():List({ closed = true }), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("what is shown (POLL-05, POLL-06)", function()
	before_boot(setup(3))

	local made = 0
	local function fill(p, list)
		for _, o in ipairs(list) do
			made = made + 1
			taken("ballots", ballot(OFF, p, o, ("%016x"):format(made)))
		end
	end

	it("with results at the end: the number of voters only, the totals for everyone after the closing", function()
		local p = poll(OFF, { closes = now() + HOUR, o = { "Friday", "Saturday", "Sunday" } })
		taken("polls", p)
		fill(p, { 2, 2, 1, 2, 3, 2 })
		local r = P():Get(p.id)
		eq(r.voters, 6)
		isNil(r.counts); falsy(r.shown); eq(r.why, "end")
		contains(V().HiddenText(r), "Results when the poll closes")
		Mock.StepClock(HOUR)
		r = P():Get(p.id)
		eq(r.status, "closed")
		deepEq(r.counts, { 1, 4, 1 })
		eq(r.leading, 2)
		eq(V().TotalLine(r, 2), "4 · 67 %")
	end)

	it("live: the totals only from five ballots", function()
		local p = poll(OFF, { results = "live" })
		taken("polls", p)
		fill(p, { 1, 2, 1, 1 })
		local r = P():Get(p.id)
		eq(r.voters, 4); isNil(r.counts); eq(r.why, "few")
		eq(V().HiddenText(r), "Results from 5 votes")
		fill(p, { 1 })
		r = P():Get(p.id)
		eq(r.voters, 5)
		deepEq(r.counts, { 4, 1 })
	end)

	it("a cancelled poll counts nothing", function()
		local p = poll(OFF)
		taken("polls", p)
		fill(p, { 1, 2 })
		local c = poll(OFF, { state = "cancelled" })
		c.rev, c.time = 2, now() + 1
		Mock.StepClock(2)
		taken("polls", c)
		local r = P():Get(p.id)
		eq(r.status, "cancelled"); isNil(r.counts)
		eq(#P():List(), 0); eq(#P():List({ closed = true }), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the voter (SPEC-18 §5.2)", function()
	before_boot(setup(3))

	local function received()
		local p = poll(OFF, { o = { "Friday", "Saturday", "Sunday" } })
		taken("polls", p)
		return p
	end

	local function ballots(sent)
		local out = {}
		for _, e in ipairs(sent) do if e.msg.t == "BALLOT" then out[#out + 1] = e end end
		return out
	end

	it("queues the vote while no officer with M14 is online; an officer without M14 is never asked", function()
		world()
		local p = received()
		present({ { "Officer", OFF, true, false } })   -- an officer of v0.13: no summary of M14
		local sent = capture()
		truthy(P():Vote(p.id, 2))
		eq(P():Get(p.id).you, "pending")
		eq(#ballots(sent), 0)
		eq(select(2, P():Vote(p.id, 1)), "pending")
		P():Flush(); P():Flush()
		eq(#ballots(sent), 0, "never to an officer that does not speak M14")
		present({ { "Officer", OFF, true, false }, { "Second", OFF2, true } })
		P():Flush()
		local list = ballots(sent)
		eq(#list, 1)
		eq(list[1].dist, "WHISPER"); eq(list[1].opts.target, "Second")
		eq(list[1].msg.k, "v"); eq(list[1].msg.p, p.id); eq(list[1].msg.o, 2)
	end)

	it("settles on the receipt: voted with its choice, kept on this computer only", function()
		world()
		local p = received()
		present({ { "Officer", OFF, true } })
		local sent = capture()
		truthy(P():Vote(p.id, 3))
		local msg = ballots(sent)[1].msg
		P():OnMessage({ t = "BALLOT", k = "r", p = p.id, n = msg.n, r = "ok" }, "Bob", "WHISPER")       -- a member: ignored
		P():OnMessage({ t = "BALLOT", k = "r", p = p.id, n = "other", r = "ok" }, "Officer", "WHISPER")  -- another nonce
		eq(P():Get(p.id).you, "pending")
		P():OnMessage({ t = "BALLOT", k = "r", p = p.id, n = msg.n, r = "ok" }, "Officer", "WHISPER")
		local r = P():Get(p.id)
		eq(r.you, "voted"); eq(r.mine, 3)
		falsy(r.canVote)
		eq(V().MineText(r), "You voted: Sunday. Only this computer knows it.")
		eq(select(2, P():Vote(p.id, 1)), "voted")
		eq(A().GuildKey:Data().bulletin.voted[p.id].o, 3)
		-- the choice is in no record and in no message but the whisper to the notary
		for _, e in ipairs(sent) do if e.msg.t ~= "BALLOT" then falsy(e.msg.o) end end
	end)

	it("a dup hides Vote without a choice; a closed poll and a wrong choice drop the vote; unknown tries again", function()
		world()
		local p1, p2 = received(), nil
		Mock.StepClock(1)
		p2 = received()
		Mock.StepClock(1)
		local p3 = received()
		present({ { "Officer", OFF, true } })
		local sent = capture()
		P():Vote(p1.id, 1); P():Vote(p2.id, 1); P():Vote(p3.id, 1)
		local n = {}
		for _, e in ipairs(ballots(sent)) do n[e.msg.p] = e.msg.n end
		P():OnMessage({ t = "BALLOT", k = "r", p = p1.id, n = n[p1.id], r = "dup" }, "Officer", "WHISPER")
		P():OnMessage({ t = "BALLOT", k = "r", p = p2.id, n = n[p2.id], r = "closed" }, "Officer", "WHISPER")
		P():OnMessage({ t = "BALLOT", k = "r", p = p3.id, n = n[p3.id], r = "unknown" }, "Officer", "WHISPER")
		local r1, r2, r3 = P():Get(p1.id), P():Get(p2.id), P():Get(p3.id)
		eq(r1.you, "voted"); isNil(r1.mine)
		eq(V().MineText(r1), "Your account already voted, from another computer.")
		eq(r2.you, "none"); eq(r2.dropped, "closed")
		eq(r3.you, "pending")
	end)

	it("a vote still queued at the closing is dropped, and the page says so", function()
		world()
		local p = poll(OFF, { closes = now() + HOUR })
		taken("polls", p)
		truthy(P():Vote(p.id, 1))
		Mock.StepClock(HOUR)
		P():Flush()
		local r = P():Get(p.id)
		isNil(r.you); eq(r.dropped, "closed")
		eq(V().MineText(r), "The poll closed before an officer could count your vote.")
		eq(select(2, P():Vote(p.id, 1)), "closed")
	end)
end)

describe("an officer's own vote", function()
	before_boot(setup(1))

	it("is notarized here, without a message, and published only after a pause", function()
		ready()
		local p = open()
		local sent = capture()
		A().Sync.AUTO = true
		truthy(P():Vote(p.id, 1))
		local r = P():Get(p.id)
		eq(r.you, "voted"); eq(r.voters, 1)
		for _, e in ipairs(sent) do ne(e.msg.t, "BALLOT") end
		Mock.Advance(50)
		for _, e in ipairs(sent) do falsy(e.msg.t == "REC" and e.msg.s == "ballots", "not yet on GUILD") end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Action Center and the notices (SPEC-18 §5.5)", function()
	before_boot(setup(3, { bulletin = true, actions = true }))

	it("an open poll not voted is a row until the vote; new polls and the results are told once", function()
		world()
		taken("polls", poll(OFF, { created = now() - 10, closes = now() + 2 * DAY }))
		P():Notices()   -- the first look was at login, with no poll: this one is new
		eq(#A().Notify:Entries(), 1)
		local rows = P():ActionRows()
		eq(#rows, 1)
		eq(rows[1].title, "Vote: Which evening?")
		eq(rows[1].urgency, 1)
		eq(rows[1].detail, "Closes in 2 days")
		Mock.StepClock(60)
		local p = poll(OFF, { closes = now() + HOUR, q = "Pizza or pasta?" })
		taken("polls", p)
		eq(P():Notices(), 1)
		eq(P():Notices(), 0, "once")
		eq(P():ToVote(), 2)
		eq(A().Shell.BadgeText(A().Shell.views.polls), "2")
		present({ { "Officer", OFF, true } })
		local sent = capture()
		P():Vote(p.id, 1)
		P():OnMessage({ t = "BALLOT", k = "r", p = p.id, n = sent[#sent].msg.n, r = "ok" }, "Officer", "WHISPER")
		eq(#P():ActionRows(), 1)
		eq(P():ToVote(), 1)
		Mock.StepClock(HOUR)
		eq(P():Notices(), 1, "the results of a poll this account voted")
		eq(P():Notices(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the Polls page", function()
	before_boot(setup(1))

	it("is a page of Community with its command; an officer opens a poll in the window", function()
		Mock.Slash("/accord polls")
		eq(A().Shell.content.dest, "community")
		local keys = {}
		for i, p in ipairs(A().Shell:PageList("community")) do keys[i] = p.key end
		contains(table.concat(keys, " "), "polls")
		Mock.Slash("/accord help")
		contains(printed(), "/accord polls")
		local d = V():OpenNew()
		truthy(d)
		d.q:SetText("Next raid night?")
		d.options[1]:SetText("Wednesday")
		d.options[2]:SetText("Thursday")
		truthy(V():AddOption())
		d.options[3]:SetText("Wednesday")
		eq(select(2, V():Place()), "same")
		d.options[3]:SetText("Sunday")
		d.closes:Select(7)
		d.results:Select("live")
		local rec = must(V():Place())
		eq(rec.closes, rec.created + 7 * DAY)
		eq(rec.results, "live")
		deepEq(rec.o, { "Wednesday", "Thursday", "Sunday" })
		eq(V().selected, rec.id)
		contains(V().ClosesText(P():Get(rec.id)), "Closes in 7 days")
		eq(#Mock.errors, 0)
	end)

	it("votes with a confirm, and shows only the number of voters until the closing", function()
		ready()
		local p = open({ hours = 2 })
		V():Open(p.id)
		eq(V():PressVote(), false, "pick a choice first")
		V():Choose(2)
		eq(V():PressVote(), "armed")
		eq(V().frame.detail.vote:GetLabel(), "Confirm")
		eq(V():PressVote(), true)
		local r = P():Get(p.id)
		eq(r.you, "voted"); eq(r.mine, 2)
		local f = V().frame
		V():Redraw()
		falsy(f.detail.vote:IsShown())
		truthy(f.detail.totals[2].mark:IsShown(), "Your vote, from this computer")
		falsy(f.detail.totals[1].bar:IsShown(), "no totals before the closing")
		-- cancel with a confirm
		local q = open({ q = "To cancel" })
		V():Select(q.id)
		eq(V():PressCancel(), "armed")
		eq(V():PressCancel(), true)
		eq(P():Get(q.id).status, "cancelled")
		eq(#Mock.errors, 0)
	end)

	it("never shows who voted: no row, tooltip or detail names a voter", function()
		ready()
		local p = open({ hours = 1 })
		eq(P():Notarize(BOB, p.id, 1), "ok")
		eq(P():Notarize(CAT, p.id, 2), "ok")
		Mock.StepClock(HOUR)
		V():Open(p.id)
		V():Redraw()
		local r = P():Get(p.id)
		local texts = { V().ClosesText(r), V().YouText(r), V().MineText(r) or "" }
		for _, line in ipairs(V().TipLines(r)) do texts[#texts + 1] = type(line) == "table" and line.text or line end
		local d = V().frame.detail
		texts[#texts + 1] = d.q:GetText(); texts[#texts + 1] = d.info:GetText(); texts[#texts + 1] = said(d.status)
		for _, t in ipairs(d.totals) do texts[#texts + 1] = t.label:GetText() or "" texts[#texts + 1] = t.figure:GetText() or "" end
		local all = table.concat(texts, " | ")
		falsy(all:find("Bob", 1, true)); falsy(all:find("Cat", 1, true)); falsy(all:find("Player-", 1, true))
		for k in pairs(r) do falsy(k == "voters_list" or k == "who") end
		contains(all, "2 voters")
	end)

	it("What I share, /accord debug and the demo", function()
		ready()
		local p = open()
		P():Notarize(BOB, p.id, 1)
		local ids = {}
		for _, s in ipairs(A().ShareModel.Describe()) do ids[s.id] = s end
		truthy(ids.ballots); truthy(ids.polls)
		Mock.Slash("/accord debug")
		local out = printed()
		contains(out, "Polls: 1 poll(s), 1 ballot(s)")
		falsy(out:find("BOBTOKEN", 1, true)); falsy(out:find(BOB, 1, true))
		Mock.Slash("/accord demo")
		local list = P():List()
		eq(#list, 2)
		eq(#P():List({ closed = true }), 1)
		local voted = 0
		for _, r in ipairs(list) do if r.you == "voted" then voted = voted + 1 end end
		eq(voted, 1)
		local closed = P():List({ closed = true })[1]
		truthy(closed.counts)
		eq(select(2, P():Vote(list[1].you == "none" and list[1].id or list[2].id, 1)), "demo")
		eq(#Mock.errors, 0)
	end)
end)

describe("the polls with the switch off", function()
	before_boot(setup(1, { bulletin = false }))

	it("are not there", function()
		falsy(A().Features.On("bulletin"))
		falsy(S().IsActive("polls")); falsy(S().IsActive("ballots"))
		eq(select(2, P():Create({ q = "Q", options = { "A", "B" } })), "off")
		eq(select(2, P():Vote("Q:1", 1)), "off")
		falsy(A().Shell:OpenView("polls"))
		Mock.Slash("/accord polls")
		contains(printed(), "Unknown command 'polls'")
		eq(#P():ActionRows(), 0)
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "polls" and s.id ~= "ballots") end
		local sent = capture()
		P():OnMessage({ t = "BALLOT", k = "v", p = "Q:1", o = 1, n = "x" }, "Bob", "WHISPER")
		eq(#sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("polls between clients", function()
	local function simulated(M) M.features = { bulletin = true } end

	-- A client released before M14 knows none of its sets: here they are switched off in it, after every login.
	local function makeOld(c)
		local Store = c:addon().Store
		local original = Store.IsActive
		Store.IsActive = function(set)
			if set == "news" or set == "motd" or set == "polls" or set == "ballots" then return false end
			return original(set)
		end
	end

	local function watch(sim)
		local log = {}
		for i = 1, sim:count() do
			local c = sim:client(i)
			local Tr = c:addon().Transport
			local original = Tr.Send
			Tr.Send = function(self, dist, msg, opts)
				log[#log + 1] = { from = i, dist = dist, t = msg.t, s = msg.s, target = opts and opts.target, at = sim.time, msg = msg }
				return original(self, dist, msg, opts)
			end
		end
		return log
	end

	local function totals(sim, id)
		local out = {}
		for i = 1, sim:count() do
			local c = sim:client(i)
			if c.online then
				local n, counts = c:addon().Polls:Totals(id)
				out[#out + 1] = n .. ":" .. table.concat(counts, ",")
			end
		end
		return out
	end

	local function same(list, want)
		for _, v in ipairs(list) do if v ~= want then return false end end
		return #list > 0
	end

	it("one vote per account through the notary; the same totals on every client, also one that comes later (criterion)", function()
		local sim = Sim.new{ clients = 6, officers = { 1 }, offline = { 6 }, setup = simulated, accounts = true, notary = true,
			likes = true, seed = 151, latency = { 0.05, 0.3 } }
		local log = watch(sim)
		sim:advance(180)
		local officer = sim:client(1):addon()
		truthy(officer.Notary:CanNotarize(), "the officer created the salt")
		local p = must(officer.Polls:Create({ q = "Raid night?", options = { "Wednesday", "Sunday" }, hours = 2 }))
		truthy(sim:advanceUntil(function()
			for i = 2, 5 do if not sim:client(i):addon().Polls:Get(p.id) then return false end end
			return true
		end, 120), "the poll reached the members")
		local votedAt = sim.time
		for i, o in ipairs({ 1, 2, 2, 1 }) do truthy(sim:client(i + 1):addon().Polls:Vote(p.id, o)) end
		truthy(sim:advanceUntil(function()
			for i = 2, 5 do if sim:client(i):addon().Polls:Get(p.id).you ~= "voted" then return false end end
			return true
		end, 120), "every voter got its receipt")
		eq(officer.Polls:Totals(p.id), 4)
		truthy(sim:advanceUntil(function() return same(totals(sim, p.id), "4:2,2") end, 600), table.concat(totals(sim, p.id), " "))
		-- the votes never went on GUILD, and the ballots went on GUILD only after the pause
		for _, e in ipairs(log) do
			if e.t == "BALLOT" then eq(e.dist, "WHISPER") end
			if e.t == "REC" and e.s == "ballots" and e.dist == "GUILD" then
				truthy(e.at - votedAt >= 60, "published after a pause: " .. (e.at - votedAt))
			end
		end
		-- the member's view shows only the number of voters until the closing
		local member = sim:client(3):addon().Polls:Get(p.id)
		eq(member.voters, 4); isNil(member.counts)
		sim:advance(2 * HOUR)
		for i = 1, 5 do deepEq(sim:client(i):addon().Polls:Get(p.id).counts, { 2, 2 }, "client " .. i) end
		-- a client away all along logs in later and counts the same
		sim:client(6):login()
		truthy(sim:advanceUntil(function() return same(totals(sim, p.id), "4:2,2") end, 25 * 60), table.concat(totals(sim, p.id), " "))
		-- nobody sees who voted for what: no record names a voter
		for i = 1, 6 do
			local Ci = sim:client(i):addon()
			for _, rec in pairs(Ci.Store:Records("ballots")) do
				eq(rec.author, sim:client(1):guid())
				for k, v in pairs(rec) do
					if k ~= "author" then
						for j = 2, 6 do falsy(tostring(v):find(sim:client(j):guid(), 1, true), "client " .. j .. " in " .. k) end
					end
				end
			end
			eq(Ci.Store.stats.rejected, 0, "client " .. i)
		end
		-- the choice is kept only by the voter
		eq(sim:client(2):addon().Polls:Get(p.id).mine, 1)
		eq(sim:client(6):addon().Polls:Get(p.id).mine, nil)
	end)

	it("a notary of v0.13 never receives a BALLOT; the vote waits for one with M14", function()
		-- on the new engine the guild has one version: there the other officer is away
		local sim = Sim.new{ clients = 4, officers = { 1, 2 }, offline = Mock.engine and { 1, 2 } or { 2 }, setup = simulated, accounts = true,
			notary = true, likes = true, seed = 152, latency = 0.1 }
		if not Mock.engine then makeOld(sim:client(1)) end
		local log = watch(sim)
		sim:advance(120)
		-- client 2 (an officer with M14) opens the poll before going away: the others have it
		sim:client(2):login()
		sim:advance(120)
		local p = must(sim:client(2):addon().Polls:Create({ q = "Pizza?", options = { "Yes", "No" } }))
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Polls:Get(p.id) ~= nil end, 120))
		sim:client(2):logout()
		sim:advance(60)
		truthy(sim:client(3):addon().Polls:Vote(p.id, 1))
		sim:advance(600)
		eq(sim:client(3):addon().Polls:Get(p.id).you, "pending")
		for _, e in ipairs(log) do
			if e.t == "BALLOT" then fail("a BALLOT went to " .. tostring(e.target)) end
		end
		sim:client(2):login()
		truthy(sim:advanceUntil(function() return sim:client(3):addon().Polls:Get(p.id).you == "voted" end, 25 * 60))
		local name = sim:client(2).name
		for _, e in ipairs(log) do
			if e.t == "BALLOT" and e.msg.k == "v" then truthy(e.target:find(name, 1, true), "to " .. tostring(e.target)) end
		end
		if not Mock.engine then eq(sim:client(1):addon().Store:Count("ballots"), 0, "the old client holds nothing of M14") end
	end)

	it("two polls and 40 votes through the notaries stay inside the shared traffic budget (SPEC-09 §7)", function()
		local N_ = 44
		local sim = Sim.new{ clients = N_, officers = { 1, 2 }, latency = { 0.05, 0.5 }, loss = 0.01, seed = 42,
			setup = simulated, accounts = true, notary = true, likes = true }
		sim:setStep(0.5)
		sim:advance(15 * 60)
		local a = must(sim:client(1):addon().Polls:Create({ q = "First?", options = { "A", "B", "C" }, hours = 2 }))
		sim:advance(2)   -- two polls opened in the same second share their id (SPEC-18 §5.1): one of them stays
		local b = must(sim:client(2):addon().Polls:Create({ q = "Second?", options = { "Yes", "No" }, hours = 2, results = "live" }))
		truthy(sim:advanceUntil(function()
			for i = 3, N_ do
				local Pi = sim:client(i):addon().Polls
				if not (Pi:Get(a.id) and Pi:Get(b.id)) then return false end
			end
			return true
		end, 20 * 60), "every client has both polls")
		sim:resetStats()
		local votes, why = 0, {}
		for i = 3, 42 do
			local Pi = sim:client(i):addon().Polls
			local ok_, no
			if i <= 22 then ok_, no = Pi:Vote(a.id, (i % 3) + 1) else ok_, no = Pi:Vote(b.id, (i % 2) + 1) end
			if ok_ then votes = votes + 1 else why[#why + 1] = i .. ":" .. tostring(no) end
			sim:advance(15)
		end
		eq(votes, 40, table.concat(why, " "))
		sim:advance(15 * 60)
		local st = sim:stats()
		local ta, tb = totals(sim, a.id), totals(sim, b.id)
		T.log(("polls: %d votes, %.0f B/min per client on average, %.0f at most; totals %s / %s"):format(votes,
			st.avg.bytesPerMinute, st.max.bytesPerMinute, ta[1], tb[1]))
		truthy(same(ta, ta[1]) and ta[1]:find("^20:"), table.concat(ta, " "))
		truthy(same(tb, tb[1]) and tb[1]:find("^20:"), table.concat(tb, " "))
		truthy(st.avg.bytesPerMinute <= 450, "average " .. st.avg.bytesPerMinute)
		truthy(st.max.bytesPerMinute <= 2048, "busiest client " .. st.max.bytesPerMinute)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- CI 2026-12-10 (the 44 clients above, some runs): the ballots carry their poll's time (`stamp`), so the notary's group
-- keeps one newest time while new ballots are published. A client that lost some on GUILD and had asked the notary once
-- for that time never asked again, and its totals stayed short.
describe("a notary's group at one newest time", function()
	before_boot(setup(3))

	local function entry(key, d, t)
		local function be(n, bytes)
			local out = {}
			for i = bytes, 1, -1 do out[i] = string.char(n % 256) n = math.floor(n / 256) end
			return table.concat(out)
		end
		return be(key, 4) .. be(d, 3) .. be(t, 4)
	end

	it("is asked for again when the notary's digest changed at the same time, once per digest", function()
		local Sync = A().Sync
		Mock.Advance(120)
		local t = now() - 600
		local poll = { id = P().PollId(t), author = OFF, rev = 1, time = t, q = "Pizza?", o = { "Yes", "No" }, closes = t + 2 * HOUR,
			results = "end" }
		S():Records("polls")[poll.id] = poll
		Sync:Invalidate()
		local key = Sync.KeyOf(Sync.BulletinName(OFF))
		local held
		for _, g in pairs(Sync:Groups()) do if g.key == key then held = g end end
		notNil(held, "the poll is in the notary's group")
		eq(held.t, t)
		local function hello(d)
			Mock.Advance(Sync.HELLO_EVERY + 1)
			Sync:OnMessage({ t = "HELLO", d = {}, s = "", bt = entry(key, d, t), av = "1.0.0" }, "Officer", "GUILD")
			Mock.Advance(Sync.REQ_DELAY[2] + 0.1)
			-- the notary answers (a record of its group): it is not a silent provider
			Sync:OnMessage({ t = "REC", s = "polls", r = { poll } }, "Officer", "WHISPER")
			Mock.Advance(1)
		end
		local s = Sync.state.stats
		hello(1)
		eq(s.requests, 1)
		hello(1)
		eq(s.requests, 1, "the same pair: not again")
		hello(2)
		eq(s.requests, 2, "the notary wrote ballots at the same time: asked again")
		hello(2)
		eq(s.requests, 2, "and only once for that digest")
	end)
end)
