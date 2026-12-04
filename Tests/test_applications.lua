-- The guild applications' data and delivery (M22.1; SPEC-25 §15; ADR 0038; SPEC-10 Q224-Q229). Its done-when:
--   * a second application of the same player to the same guild is refused; an application sent while no officer is
--     online reaches the first one who logs in;
--   * after a withdrawal a new application to that guild is refused for 7 days; after a decline or an expiry always;
--   * an application from a blocked player never reaches the table and the player gets a "not accepted" notice; after
--     Unblock they can apply again; a blocked player still gets the public profile.
-- Also: the rules on both sides (the account token), the message checks, the officers' copies in step over officer
-- chat (`ap`), the closing cases, the switch off, the traffic.
local function A() return AzerothAccord end
local function Ap() return AzerothAccord.Applications end
local function I() return AzerothAccord.AppInbox end

local DAY = 86400
local FEATURES = { discovery = true, applications = true }
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C" },
	{ name = "Cora", class = "PRIEST", rank = 3, guid = "Player-1-00000C0D" },
}

local function content()
	return { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 1, minI = 0, note = "Be kind" }
end

-- The guild's published profile, straight into the store.
local function putProfile(store, on)
	local rec = { id = "profile", author = "Player-1-00000C0C", rev = 3, time = GetServerTime(), on = on ~= false, pub = 31,
		first = 1767225600, upd = 1767312000, v = 1 }
	for k, v in pairs(content()) do rec[k] = v end
	store:Records("gprofile")["profile"] = rec
	return rec
end

local function capture()
	local out, T_ = {}, A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		out[#out + 1] = { dist = dist, msg = msg, target = opts and opts.target, opts = opts }
		return original(self, dist, msg, opts)
	end
	return out
end

local function gapply(list, k)
	local out = {}
	for _, e in ipairs(list) do if e.msg.t == "GAPPLY" and (not k or e.msg.k == k) then out[#out + 1] = e end end
	return out
end

local function deliver(sender, fields)
	fields.t = "GAPPLY"
	local text = assert(A().Codec:Encode("GAPPLY", fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
end

local function output() return table.concat(Mock.PlainOutput(), "\n") end

-- A character without a guild.
local function outsider(features)
	return function(Mk)
		Mk.features = features or FEATURES
		Mk.player.name, Mk.player.guid = "Seeker", "Player-1-0000A001"
		Mk.guild.Leave()
	end
end

-- An officer (rank 1) of the guild "Accord".
local function officer(features)
	return function(Mk)
		Mk.features = features or FEATURES
		Mk.player.name, Mk.player.guid = "Olga", "Player-1-0000A002"
		Mk.guild.Set{ name = "Accord", myRank = 1, members = MEMBERS }
	end
end

local function app(over)
	local m = { k = "a", id = "0a0b0c0d", g = "Accord", c = 8, lv = 20, ro = 8, m = "Hello, I would like to join.",
		at = GetServerTime(), ac = "abcdef01" }
	for k, v in pairs(over or {}) do m[k] = v end
	return m
end

---------------------------------------------------------------------------------------------------------------------
describe("the rules (APP-02..APP-04, APP-08)", function()
	before_boot(outsider())

	it("an open record refuses another; a withdrawal waits 7 days; a decline or an expiry never ends", function()
		local t = GetServerTime()
		local R = Ap()
		eq(R.Objection({ st = "received", at = t }, t), "dup")
		local why, untilAt = R.Objection({ st = "withdrawn", at = t, su = t }, t + DAY)
		eq(why, "wait"); eq(untilAt, t + 7 * DAY)
		isNil(R.Objection({ st = "withdrawn", at = t, su = t }, t + 7 * DAY), "the week is over")
		eq(R.Objection({ st = "declined", at = t, su = t }, t + 400 * DAY), "never")
		eq(R.Objection({ st = "received", at = t }, t + R.EXPIRY), "never", "an expiry")
		isNil(R.Objection({ st = "declined", y = "closed", at = t, su = t }, t), "the profile was switched off")
		isNil(R.Objection({ st = "sent", at = t }, t + R.EXPIRY), "it never reached the guild")
		isNil(R.Objection({ st = "notaccepted", at = t, su = t }, t), "a block is no decline")
		eq(R.Effective({ st = "received", at = t }, t + R.EXPIRY), "expired")
		eq(R.Strongest({ { st = "withdrawn", at = t, su = t }, { st = "declined", at = t, su = t } }, t), "never")
	end)

	it("the message is required, plain and short; the fields are checked", function()
		local R = Ap()
		local t = GetServerTime()
		isNil(R.CleanFields({ c = 8, lv = 20, m = "   ", at = t }, t), "no message")
		local f = R.CleanFields({ c = 8, lv = 20, m = "|cffff0000red|r " .. string.rep("x", 400), at = t, ro = 1 + 8, ac = "nothex" }, t)
		notNil(f)
		truthy(#f.m <= R.MSG_MAX + 20, "cut to the limit")
		falsy((f.m:gsub("||", "")):find("|", 1, true), "no colour code: every | doubled")
		eq(f.ro, 8, "a mage is no tank")
		isNil(f.ac, "a bad token is dropped")
		local _, why = R.CleanFields({ c = 8, lv = 20, m = "hi", at = t + 3600 }, t)
		eq(why, "time")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the applicant (SPEC-25 §15.2, §15.3)", function()
	before_boot(outsider())

	it("needs a message and a member to deliver to; sends without a guild key to the member asked", function()
		local ok, why = Ap():Apply("Accord", { m = "" , via = "Bob-Stone" })
		falsy(ok); eq(why, "message")
		ok, why = Ap():Apply("Accord", { m = "Hello" })
		falsy(ok); eq(why, "contact", "nobody of that guild was asked in this session")
		local sent = capture()
		local rec = Ap():Apply("Accord", { m = "Hello, I raid as a mage.", ro = 8, via = "Bob-Stone" })
		notNil(rec)
		eq(rec.st, "sent")
		truthy(Ap().IsToken(rec.ac))
		local e = gapply(sent, "a")[1]
		notNil(e, "the application leaves at once")
		eq(e.target, "Bob-Stone")
		truthy(e.opts.guildless)
		eq(e.msg.m, "Hello, I raid as a mage.")
		isNil(e.msg.who, "the name is the sender the server gives")
		isNil(e.msg.via, "never the names asked")
	end)

	it("a second application to the same guild is refused (done-when 1)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		local ok, why, held = Ap():Apply("Accord", { m = "Hello again", via = "Bob-Stone" })
		falsy(ok); eq(why, "applied"); eq(held.id, rec.id)
		truthy(Ap():Apply("Other Guild", { m = "Hello", via = "Ann-Dale" }), "another guild is fine")
	end)

	it("after a withdrawal: refused for 7 days, with the day; then allowed (done-when 2)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		local sent = capture()
		truthy(Ap():Withdraw(rec.id))
		eq(rec.st, "withdrawn"); truthy(rec.wd)
		eq(#gapply(sent, "w"), 1, "the withdrawal goes to the guild")
		local ok, why, untilAt = Ap():CanApply(Ap().Guild("Accord"))
		falsy(ok); eq(why, "wait"); eq(untilAt, rec.su + 7 * DAY)
		Mock.StepClock(7 * DAY - 10)
		falsy(Ap():CanApply(Ap().Guild("Accord")))
		Mock.StepClock(11)
		truthy(Ap():CanApply(Ap().Guild("Accord")), "a week later")
	end)

	it("after a decline or an expiry: never again (done-when 2)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "declined", o = 1 })
		eq(rec.st, "declined")
		truthy(rec.unseen, "a notice")
		contains(output(), "Your application to Accord was declined.")
		local ok, why = Ap():CanApply(Ap().Guild("Accord"))
		falsy(ok); eq(why, "never")
		Mock.StepClock(400 * DAY)
		Ap():Prune()
		falsy(Ap():CanApply(Ap().Guild("Accord")), "a year later too")
		isNil(rec.m, "the message is not kept for ever")
		local other = Ap():Apply("Other Guild", { m = "Hello", via = "Ann-Dale" })
		deliver("Ann-Dale", { k = "s", id = other.id, s = "received", o = 1 })
		eq(other.st, "received")
		Mock.StepClock(Ap().EXPIRY)
		_, why = Ap():CanApply(Ap().Guild("Other Guild"))
		eq(why, "never", "an expired application")
	end)

	it("takes an answer only for its own id, from a target or an officer; joining closes it as accepted", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		deliver("Eve-Far", { k = "s", id = rec.id, s = "received" })
		eq(rec.st, "sent", "not whispered, not an officer")
		deliver("Eve-Far", { k = "s", id = "ffffffff", s = "declined", o = 1 })
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "sent", q = 1 })
		eq(rec.st, "sent"); truthy(rec.q, "a member holds it for an officer")
		deliver("Boss-Stone", { k = "s", id = rec.id, s = "received", o = 1 })
		eq(rec.st, "received")
		eq(rec.ct[1], "Boss-Stone", "the officer is the next contact")
		Mock.guild.Set{ name = "Accord", myRank = 4, members = MEMBERS }
		Mock.Advance(2)
		eq(rec.st, "accepted"); eq(rec.y, "joined")
	end)

	it("retries a silent member hours later, never more than one whisper in flight", function()
		local sent = capture()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		Mock.Advance(1)
		eq(#gapply(sent, "a"), 1)
		Mock.Advance(40, 1)
		local n = #gapply(sent, "a")
		Mock.Advance(7200, 10)
		truthy(#gapply(sent, "a") > n, "tried again")
		truthy(#gapply(sent, "a") < 12, "with a growing wait")
		eq(rec.st, "sent")
	end)

	-- review APP-01 (a): the member who held it left the guild and never passed it on
	it("an application only a member held expires as undelivered, not as never (review APP-01)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "sent", q = 1 })
		truthy(rec.q)
		Mock.StepClock(Ap().EXPIRY)
		local st, why = Ap().Effective(rec, GetServerTime())
		eq(st, "expired"); eq(why, "undelivered")
		truthy(Ap():CanApply(Ap().Guild("Accord")), "the guild never had it")
	end)

	-- review APP-01 (b): joining a guild withdraws the applications to the others, without a wait or a "never"
	it("joining a guild withdraws the other open applications as joined; they reach the guild before a new one", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		local other = Ap():Apply("Other Guild", { m = "Hello", via = "Ann-Dale" })
		Mock.guild.Set{ name = "Other Guild", myRank = 4, members = MEMBERS }
		Mock.Advance(2)
		eq(other.st, "accepted"); eq(other.y, "joined")
		eq(rec.st, "withdrawn"); eq(rec.y, "joined"); truthy(rec.wd)
		Mock.StepClock(Ap().EXPIRY + DAY)
		local sent = capture()
		Mock.guild.Leave()
		Mock.Advance(2)
		truthy(Ap():CanApply(Ap().Guild("Accord")), "no 7-day wait, no never")
		local again = Ap():Apply("Accord", { m = "Hello again", via = "Bob-Stone" })
		notNil(again)
		Mock.Advance(1)
		local w = gapply(sent, "w")
		local w = gapply(sent, "w")
		eq(#w, 1); eq(w[1].msg.id, rec.id); eq(w[1].msg.y, "joined")
		for _, e in ipairs(gapply(sent, "a")) do truthy(e.msg.id ~= again.id, "the new one waits for the withdrawal") end
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "withdrawn", o = 1 })
		isNil(rec.wd)
		Mock.Advance(61, 1)
		eq(gapply(sent, "a")[1].msg.id, again.id, "then the new application leaves")
	end)

	-- review APP-01 (c): only an officer's answer is final
	it("takes a final answer only from who answers as an officer (review APP-01)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "declined" })
		eq(rec.st, "sent", "a member cannot decline")
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "refused", y = "never" })
		eq(rec.st, "sent", "nor say never")
		truthy(Ap():CanApply(Ap().Guild("Other Guild")))
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "refused", y = "closed" })
		eq(rec.st, "refused", "a member answers that the guild is closed")
		isNil(Ap().Objection(rec, GetServerTime()))
	end)

	-- review APP-04: the member holds the withdrawal for an officer
	it("a withdrawal a member holds asks again hours later, not at every answer (review APP-04)", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "sent", q = 1 })
		local sent = capture()
		truthy(Ap():Withdraw(rec.id))
		Mock.Advance(1)
		eq(#gapply(sent, "w"), 1)
		deliver("Bob-Stone", { k = "s", id = rec.id, s = "sent", q = 1 })
		Mock.Advance(1800, 60)
		eq(#gapply(sent, "w"), 1, "held: no new whisper for QUEUED_GAP")
		Mock.Advance(A().AppDelivery.QUEUED_GAP, 60)
		truthy(#gapply(sent, "w") >= 2, "asked again after it")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the officer's table (SPEC-25 §15.4)", function()
	before_boot(officer())

	it("takes a valid application, answers received, refuses a duplicate of the player or the account (done-when 1)", function()
		putProfile(A().Store)
		local sent = capture()
		deliver("Seeker-Far", app())
		local rec = I():Get("0a0b0c0d")
		notNil(rec, "in the table")
		eq(rec.st, "received"); eq(rec.who, "Seeker-Far")
		local s = gapply(sent, "s")[1]
		eq(s.target, "Seeker-Far"); eq(s.msg.s, "received"); eq(s.msg.o, 1)
		deliver("Seeker-Far", app({ id = "11111111" }))
		isNil(I():Get("11111111"), "the same character")
		eq(gapply(sent, "s")[2].msg.s, "refused"); eq(gapply(sent, "s")[2].msg.y, "dup")
		deliver("Alt-Far", app({ id = "22222222" }))
		isNil(I():Get("22222222"), "the same account token")
		deliver("Seeker-Far", app())
		eq(#I():List(), 1, "the same id again changes nothing")
	end)

	it("after a withdrawal refuses for 7 days, after a decline or an expiry for ever (done-when 2)", function()
		putProfile(A().Store)
		deliver("Seeker-Far", app())
		local sent = capture()
		deliver("Seeker-Far", { k = "w", id = "0a0b0c0d", g = "Accord" })
		eq(I():Get("0a0b0c0d").st, "withdrawn")
		Mock.StepClock(10)
		deliver("Seeker-Far", app({ id = "11111111", at = GetServerTime() }))
		local last = gapply(sent, "s")
		eq(last[#last].msg.y, "wait"); eq(last[#last].msg.u, I():Get("0a0b0c0d").su + 7 * DAY)
		Mock.StepClock(7 * DAY)
		deliver("Seeker-Far", app({ id = "22222222", at = GetServerTime() }))
		eq(I():Get("22222222").st, "received", "a week later")
		truthy(I():Decide("22222222", "declined"))
		Mock.StepClock(300 * DAY)
		A().Store:Prune()
		notNil(I():Get("22222222"), "a decline is kept for ever")
		deliver("Seeker-Far", app({ id = "33333333", at = GetServerTime() }))
		isNil(I():Get("33333333"))
		last = gapply(sent, "s")
		eq(last[#last].msg.y, "never")
		deliver("Other-Far", app({ id = "44444444", ac = "abcdef02", at = GetServerTime() }))
		Mock.StepClock(Ap().EXPIRY)
		deliver("Other-Far", app({ id = "55555555", ac = "abcdef02", at = GetServerTime() }))
		isNil(I():Get("55555555"), "after an expiry")
	end)

	it("a blocked player never reaches the table, is told 'not accepted', and may apply again after Unblock (done-when 3)", function()
		putProfile(A().Store)
		deliver("Seeker-Far", app())
		local sent = capture()
		local block, closed = I():Block("Seeker-Far")
		notNil(block)
		eq(closed[1], "0a0b0c0d", "the open application closes")
		eq(I():Get("0a0b0c0d").st, "notaccepted")
		eq(block.ac, "abcdef01", "the account is blocked too")
		local s = gapply(sent, "s")[1]
		eq(s.msg.s, "notaccepted"); isNil(s.msg.y, "never told it was a block")
		deliver("Alt-Far", app({ id = "11111111" }))
		isNil(I():Get("11111111"), "never in the table")
		eq(gapply(sent, "s")[2].msg.s, "notaccepted")
		eq(#I():Blocks(), 1)
		truthy(I():Unblock("Seeker-Far"))
		eq(#I():Blocks(), 0)
		deliver("Seeker-Far", app({ id = "22222222" }))
		eq(I():Get("22222222").st, "received", "after Unblock, as if never blocked")
	end)

	it("the closing cases: the applicant joins -> accepted; the profile switched off -> declined, closed", function()
		putProfile(A().Store)
		deliver("Seeker-Far", app())
		deliver("Newbie-Far", app({ id = "11111111", ac = "abcdef02" }))
		Mock.guild.Set{ name = "Accord", myRank = 1, members = { MEMBERS[1], MEMBERS[2], { name = "Seeker-Far", rank = 4,
			guid = "Player-1-00000D0D", class = "MAGE" } } }
		A().Store:RosterChanged()
		I():Sweep()
		eq(I():Get("0a0b0c0d").st, "accepted"); eq(I():Get("0a0b0c0d").y, "joined")
		A().GuildProfile:Commit(content(), nil, { pub = 31, on = false })
		eq(I():Get("11111111").st, "declined"); eq(I():Get("11111111").y, "closed")
		isNil(Ap().Objection(I():Get("11111111"), GetServerTime()), "not a decline of the player")
		local sent = capture()
		deliver("Late-Far", app({ id = "22222222", ac = "abcdef03" }))
		isNil(I():Get("22222222"))
		eq(gapply(sent, "s")[1].msg.y, "closed", "no profile, no applications")
	end)

	it("only officers write the table; a member's client refuses the records", function()
		Mock.guild.SetMyRank(3)
		A().Role:Refresh()
		local ok, why = I():Block("Seeker-Far")
		isNil(ok); eq(why, "officer")
		local rec = { id = "0a0b0c0d", author = "Player-1-00000C0C", rev = 1, time = GetServerTime(), who = "Seeker-Far",
			c = 8, lv = 20, m = "Hello", at = GetServerTime(), st = "received", su = GetServerTime() }
		local accepted = A().Store:Receive("gapp", { rec }, "Boss", "WHISPER")
		eq(accepted, 0)
	end)

	-- review APP-03: a date in the past would be written and never counted as open
	it("refuses an application dated before its expiry, and forgets one nobody answered (review APP-03)", function()
		putProfile(A().Store)
		local sent = capture()
		deliver("Seeker-Far", app({ at = 1 }))
		isNil(I():Get("0a0b0c0d"), "at = 1")
		deliver("Other-Far", app({ id = "11111111", ac = "abcdef02", at = GetServerTime() - Ap().EXPIRY }))
		isNil(I():Get("11111111"), "already expired")
		eq(#gapply(sent, "s"), 0, "dropped, no answer")
		deliver("Third-Far", app({ id = "22222222", ac = "abcdef03", at = GetServerTime() }))
		eq(I():Get("22222222").st, "received")
		Mock.StepClock(Ap().EXPIRY + I().FORGET - DAY)
		A().Store:Prune()
		notNil(I():Get("22222222"), "kept while it may still say never")
		Mock.StepClock(2 * DAY)
		A().Store:Prune()
		isNil(I():Get("22222222"), "forgotten 60 days after its expiry")
	end)

	it("forgets a sender's limits once their window is over, and keeps them inside (review M-25)", function()
		putProfile(A().Store)
		local D = A().AppDelivery
		local function size(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
		local sent = capture()
		for _ = 1, D.IN_EVERY[1] + 2 do deliver("Seeker-Far", app({ at = GetServerTime() })) end
		eq(size(D.state().inLog), 1)
		eq(#D.state().inLog["seeker-far"], D.IN_EVERY[1], "the limit holds inside the window")
		eq(#gapply(sent, "s"), 1, "the same answer once within REPLY_GAP")
		eq(size(D.state().replied), 1)
		Mock.StepClock(D.IN_EVERY[2] + 1)
		deliver("Other-Far", app({ id = "11111111", ac = "abcdef02", at = GetServerTime() }))
		eq(size(D.state().inLog), 1, "the old sender is gone")
		notNil(D.state().inLog["other-far"])
		eq(size(D.state().replied), 1, "the old answer is gone")
	end)

	-- review APP-07: the officer who blocked closes it; the others wait, and their copy is closed by then
	it("another officer's block closes the applications here only after a random wait (review APP-07)", function()
		putProfile(A().Store)
		deliver("Seeker-Far", app())
		local sent = capture()
		local t = GetServerTime()
		local S = A().Store
		truthy(S:Accept("gblock", { id = "b:seeker-far", author = "Player-1-00000C0C", rev = 1, time = t, who = "Seeker-Far" },
			{ sender = "Boss", dist = "OFFICER" }))
		Mock.Advance(2)
		eq(I():Get("0a0b0c0d").st, "received", "not at once")
		local held = I():Get("0a0b0c0d")
		local closed = {}
		for k, v in pairs(held) do closed[k] = v end
		closed.author, closed.rev, closed.time, closed.st, closed.su, closed.y = "Player-1-00000C0C", held.rev + 1, t, "notaccepted", t, "blocked"
		truthy(S:Accept("gapp", closed, { sender = "Boss", dist = "OFFICER" }))
		Mock.Advance(I().CLOSE_WAIT[2] + 1, 1)
		eq(I():Get("0a0b0c0d").author, "Player-1-00000C0C", "the blocker's copy, not a second close")
		for _, e in ipairs(gapply(sent, "s")) do truthy(e.msg.s ~= "notaccepted", "no second whisper") end
		-- without the blocker's copy, this officer closes it after the wait
		deliver("Alt-Far", app({ id = "11111111", ac = "abcdef09" }))
		truthy(S:Accept("gblock", { id = "b:alt-far", author = "Player-1-00000C0C", rev = 1, time = t, who = "Alt-Far" },
			{ sender = "Boss", dist = "OFFICER" }))
		Mock.Advance(I().CLOSE_WAIT[2] + 1, 1)
		eq(I():Get("11111111").st, "notaccepted")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch `applications` off", function()
	before_boot(officer({ discovery = true, applications = false }))

	it("nothing is answered, held or written", function()
		putProfile(A().Store)
		local sent = capture()
		deliver("Seeker-Far", app())
		eq(#gapply(sent), 0)
		isNil(A().Store:Get("gapp", "0a0b0c0d"))
		falsy(A().Features.On("applications"))
	end)

	it("needs `discovery` (the released value, on since M22.4, is in test_features)", function()
		deepEq(A().Features.REQUIRES.applications, { "discovery" })
		A().Features.applications = true
		truthy(A().Features.On("applications"))
		A().Features.discovery = false
		falsy(A().Features.On("applications"), "without discovery")
		falsy(A().Store.IsActive("gapp"))
		A().Features.discovery, A().Features.applications = true, false
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a member holding applications (SPEC-25 §15.3)", function()
	local function member(bossOnline)
		return function(Mk)
			Mk.features = FEATURES
			Mk.player.name, Mk.player.guid = "Mira", "Player-1-0000A003"
			Mk.guild.Set{ name = "Accord", myRank = 3, members = {
				MEMBERS[1], { name = "Boss", class = "PALADIN", rank = 1, guid = "Player-1-00000C0C", online = bossOnline },
				MEMBERS[3] } }
		end
	end

	describe("no officer online", function()
		before_boot(member(false))

		-- review APP-05: the places full, the oldest makes room instead of the new one being dropped in silence
		it("full, the oldest held item makes room for a new application (review APP-05)", function()
			putProfile(A().Store)
			local D = A().AppDelivery
			for i = 1, D.RELAY_MAX do
				deliver("Spam" .. i .. "-Far", app({ id = string.format("%08x", i), ac = string.format("%08x", 1000 + i),
					at = GetServerTime() }))
				Mock.StepClock(1)
			end
			local sent = capture()
			deliver("Real-Far", app({ id = "0fedcba9", ac = "abcdef07", at = GetServerTime() }))
			local items = D.RelayData().items
			local n = 0
			for _ in pairs(items) do n = n + 1 end
			eq(n, D.RELAY_MAX)
			notNil(items["0fedcba9#a"], "the new one is held")
			isNil(items["00000001#a"], "the oldest made room")
			eq(gapply(sent, "s")[1].msg.s, "sent", "and the applicant is told it is held")
		end)

		it("keeps no relay state for a news request it does not hold (review M-25)", function()
			putProfile(A().Store)
			deliver("Seeker-Far", { k = "p", id = "0a0b0c0d", g = "Accord" })
			isNil(next(A().AppDelivery.state().relayInflight))
		end)
	end)

	describe("an officer online without Accord", function()
		before_boot(member(true))

		-- review APP-06: no `rk` from the officer online: held, and tried again every RELAY_TICK
		it("after the officer's silence the held item is tried again periodically (review APP-06)", function()
			putProfile(A().Store)
			local sent = capture()
			deliver("Seeker-Far", app())
			eq(#gapply(sent, "r"), 1, "passed to the officer online")
			Mock.Advance(A().AppDelivery.RELAY_TIMEOUT + 1, 1)
			eq(gapply(sent, "s")[1].msg.s, "sent", "held, and the applicant told")
			Mock.Advance(A().AppDelivery.RELAY_TICK + 1, 10)
			truthy(#gapply(sent, "r") >= 2, "tried again without a message from an officer")
		end)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("an outsider, a member and two officers", function()
	-- Clients 1 and 2 are officers, 3 a member, 4 the applicant without a guild.
	local function roster(i)
		local list = {}
		for j = 1, 3 do
			if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j <= 2 and 1 or 3 } end
		end
		return list
	end
	local function newSim(offline)
		return Sim.new{ clients = 4, officers = { 1, 2 }, latency = { 0.05, 0.2 }, seed = 22, offline = offline,
			setup = function(Mk, i)
				Mk.features = { discovery = true, applications = true }
				if i == 4 then Mk.guild.Leave()
				else Mk.guild.Set{ name = "Sim Guild", myRank = i <= 2 and 1 or 3, officerRanks = 1, members = roster(i) } end
			end }
	end
	local function publish(sim)
		local rec = sim:client(1):addon().GuildProfile:Commit(content(), nil, { pub = 31, on = true })
		notNil(rec, "the officer publishes")
	end

	it("no officer online: the member holds it, and the first officer who logs in gets it (done-when 1)", function()
		local sim = newSim({ 2 })
		sim:advance(120)
		publish(sim)
		sim:advance(60)
		sim:client(1):logout()
		sim:advance(30)
		local a3, a4 = sim:client(3):addon(), sim:client(4):addon()
		local rec = a4.Applications:Apply("Sim Guild", { m = "Hello, I heal.", ro = 2, via = Sim.nameOf(3) })
		notNil(rec)
		sim:advance(60)
		eq(rec.st, "sent")
		truthy(rec.q, "a member holds it for an officer")
		local held = 0
		for _ in pairs(a3.AppDelivery.RelayData().items) do held = held + 1 end
		eq(held, 1)
		sim:client(2):login()   -- an officer who never logged in before
		sim:advance(120)
		local a2 = sim:client(2):addon()
		notNil(a2.AppInbox:Get(rec.id), "in the table of the first officer who logs in")
		eq(rec.st, "received", "the officer answered the applicant")
		held = 0
		for _ in pairs(a3.AppDelivery.RelayData().items) do held = held + 1 end
		eq(held, 0, "the member no longer holds it")
		sim:client(1):login()
		sim:advance(240)
		notNil(sim:client(1):addon().AppInbox:Get(rec.id), "the other officer's copy, over officer chat (`ap`)")
		isNil(a3.Store:Get("gapp", rec.id), "never on a member's client")
		eq(#Mock.errors, 0)
	end)

	it("blocked: never in the table, the notice, still the public profile; Unblock opens it again (done-when 3)", function()
		local sim = newSim()
		sim:advance(120)
		publish(sim)
		sim:advance(60)
		local a1, a4 = sim:client(1):addon(), sim:client(4):addon()
		local rec = a4.Applications:Apply("Sim Guild", { m = "Hello", via = Sim.nameOf(3) })
		sim:advance(60)
		eq(rec.st, "received")
		local block, closed = a1.AppInbox:Block(sim:client(4):fullName())
		notNil(block)
		eq(#closed, 1, "the name with the realm and the sender without it are one player")
		sim:advance(60)
		eq(rec.st, "notaccepted", "the open application closes")
		truthy(rec.unseen, "the notice in the player's Accord")
		eq(#a4.Applications:Unseen(), 1)
		notNil(sim:client(2):addon().AppInbox:IsBlocked(sim:client(4):fullName()), "the block reached the other officer")
		local again = a4.Applications:Apply("Sim Guild", { m = "Please", via = Sim.nameOf(3) })
		notNil(again, "the applicant's side does not know about the block")
		sim:advance(60)
		eq(again.st, "notaccepted")
		isNil(a1.AppInbox:Get(again.id), "never reaches the table")
		isNil(sim:client(2):addon().AppInbox:Get(again.id))
		local req = a4.Discovery:Ask({ name = Sim.nameOf(3) })
		sim:advance(10)
		eq(req.status, "data", "a blocked player still gets the public profile (GPROF)")
		truthy(a1.AppInbox:Unblock(sim:client(4):fullName()))
		sim:advance(60)
		local third = a4.Applications:Apply("Sim Guild", { m = "Third time", via = Sim.nameOf(3) })
		notNil(third)
		sim:advance(60)
		eq(third.st, "received", "after Unblock")
		eq(#Mock.errors, 0)
	end)

	it("traffic stays within the simulator's limits", function()
		local sim = newSim()
		sim:advance(120)
		publish(sim)
		sim:advance(60)
		sim:resetStats()
		local a4 = sim:client(4):addon()
		local rec = a4.Applications:Apply("Sim Guild", { m = string.rep("é", 300), via = Sim.nameOf(3) })
		sim:advance(3600)
		eq(rec.st, "received")
		a4.Applications:Withdraw(rec.id)
		sim:advance(600)
		for i = 1, 4 do
			local st = sim:client(i):stats()
			truthy(st.bytesPerMinute < 2048, "client " .. i .. " under 2 KB/min: " .. st.bytesPerMinute)
		end
		truthy(sim:client(4):stats().sent.bytes < 8000, "the applicant: " .. sim:client(4):stats().sent.bytes .. " B")
		eq(#Mock.errors, 0)
	end)
end)
