-- A sent application reaches a new member (review M-12, GitHub #454; SPEC-25 §15.3, §15.8). Its done-when:
--   * rediscovering the guild of an open application from another member adds that member to the application's contacts;
--   * *Send again through this member* sends the same application (same id, same `at`, so the same expiry) through the
--     new member at once, without a new record and without counting as a new application;
--   * the officers keep one copy when the application reaches them twice (through the old member and the new one);
--   * the withdrawal and block rules do not change.
local function A() return AzerothAccord end
local function Ap() return AzerothAccord.Applications end
local function D() return AzerothAccord.Discovery end
local function M() return AzerothAccord.ApplyModel end
local function MV() return AzerothAccord.MyApplicationsView end

local DAY = 86400
local FEATURES = { discovery = true, applications = true }

-- A level-10 mage without a guild, with Bob (guild "Accord") targeted.
local function outsider()
	return function(Mk)
		Mk.features = FEATURES
		Mk.player.name, Mk.player.guid, Mk.player.level = "Seeker", "Player-1-0000A001", 10
		Mk.player.classFile, Mk.player.classId = "MAGE", 8
		Mk.guild.Leave()
		Mk.players.Set("target", { name = "Bob", second = "Stone", guid = "Player-1-00000B0B", faction = "Horde",
			guild = "Accord", members = 42, points = 0 })
	end
end

local function send(sender, kind, fields)
	fields.t = kind
	local text = assert(A().Codec:Encode(kind, fields))
	return A().Transport:OnReceive(text, "WHISPER", sender)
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

local function profile()
	return { sub = "Friendly raiders", desc = "We raid twice a week.", lang1 = 5, lang = 1 + 16, pace = 2, tags = { 1, 11 },
		days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [8] = 8 }, newb = true, minL = 1, first = 1767225600,
		upd = 1767312000, v = 1 }
end

-- Asks the targeted member for the guild's profile; the answer comes from `sender`.
local function discover(sender)
	truthy(D():Ask({ unit = "target" }, true))
	send(sender, "GPROF", { k = "data", g = "Accord", f = "Horde", p = profile(), at = 1767312000 })
end

-- Targets Cora, another member of Accord.
local function targetCora()
	Mock.players.Set("target", { name = "Cora", second = "Stone", guid = "Player-1-00000C0D", faction = "Horde",
		guild = "Accord", members = 42, points = 0 })
end

local function rowOf(id)
	for _, r in ipairs(M().Rows()) do if r.id == id then return r end end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
describe("the applicant's contacts (review M-12)", function()
	before_boot(outsider())

	it("rediscovering the guild from another member adds that member first, nothing else changes", function()
		discover("Bob-Stone")
		local rec = Ap():Apply("Accord", { m = "Hello, I am a mage." })
		notNil(rec)
		eq(rec.via[1], "Bob-Stone")
		local id, at = rec.id, rec.at
		Mock.StepClock(DAY)
		targetCora()
		discover("Cora-Stone")
		eq(rec.via[1], "Cora-Stone", "the member reached now comes first")
		eq(rec.via[2], "Bob-Stone", "the old contact stays")
		eq(rec.id, id); eq(rec.at, at, "the same application, the same expiry")
		eq(rec.st, "sent")
		eq(#Ap():List(), 1, "no new record")
		eq(Ap():AddContact("Accord", "Cora-Stone"), 0, "a known first contact changes nothing")
		eq(Ap():AddContact("Other Guild", "Eve-Far"), 0, "another guild's member is no contact")
		for i = 1, 4 do Ap():AddContact("Accord", "M" .. i .. "-Far") end
		eq(#rec.via, Ap().VIA_MAX, "at most three contacts")
		eq(rec.via[1], "M4-Far")
	end)

	it("a closed application gets no contact", function()
		discover("Bob-Stone")
		local rec = Ap():Apply("Accord", { m = "Hello" })
		truthy(Ap():Withdraw(rec.id))
		eq(Ap():AddContact("Accord", "Cora-Stone"), 0)
		eq(rec.via[1], "Bob-Stone")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Send again through this member (review M-12)", function()
	before_boot(outsider())

	it("sends the same application through the new member at once; not a new one, the same expiry", function()
		discover("Bob-Stone")
		local rec = Ap():Apply("Accord", { m = "Hello, I am a mage." })
		send("Bob-Stone", "GAPPLY", { k = "s", id = rec.id, s = "sent", q = 1 })
		truthy(rec.q, "Bob holds it: no officer online")
		local row = rowOf(rec.id)
		eq(row.resendVia, "Bob-Stone"); truthy(row.canResend)
		Mock.StepClock(2 * DAY)
		targetCora()
		discover("Cora-Stone")
		row = rowOf(rec.id)
		eq(row.resendVia, "Cora-Stone", "the member reached last")
		contains(M().ResendTip(row), "Cora-Stone")
		contains(M().ResendTip(row), M().Day(rec.at + Ap().EXPIRY), "the tooltip says the expiry does not move")
		local sent = capture()
		local id, at, ac, open = rec.id, rec.at, rec.ac, Ap():OpenCount()
		truthy(MV():SendAgain(rec.id))
		Mock.Advance(1)
		local a = gapply(sent, "a")
		eq(#a, 1, "one whisper, at once (not after the 3 hours of a held one)")
		eq(a[1].target, "Cora-Stone")
		eq(a[1].msg.id, id); eq(a[1].msg.at, at, "the same id and time: the same expiry")
		eq(a[1].msg.ac, ac)
		eq(#Ap():List(), 1, "no new record")
		eq(Ap():OpenCount(), open, "it does not count as a new application")
		isNil(rec.q)
		contains(table.concat(Mock.PlainOutput(), "\n"), "Your application to Accord goes again through Cora-Stone.")
		local ok, why = Ap():SendAgain(rec.id)
		falsy(ok); eq(why, "soon", "at most once a minute")
		local _, applied = Ap():CanApply(Ap().Guild("Accord"))
		eq(applied, "applied", "one application per guild, as before")
		send("Cora-Stone", "GAPPLY", { k = "s", id = rec.id, s = "received" })
		eq(rec.st, "received", "the answer of the new member is taken")
		falsy(rowOf(rec.id).canResend, "a received application is with an officer already")
		ok, why = Ap():SendAgain(rec.id, "Cora-Stone")
		falsy(ok); eq(why, "state")
	end)

	it("withdrawing after a resend keeps the 7-day wait; nothing to resend after it", function()
		discover("Bob-Stone")
		local rec = Ap():Apply("Accord", { m = "Hello" })
		truthy(Ap():SendAgain(rec.id, "Cora-Stone"))
		truthy(Ap():Withdraw(rec.id))
		local ok, why, untilAt = Ap():CanApply(Ap().Guild("Accord"))
		falsy(ok); eq(why, "wait"); eq(untilAt, rec.su + 7 * DAY)
		Mock.StepClock(120)
		ok, why = Ap():SendAgain(rec.id, "Cora-Stone")
		falsy(ok); eq(why, "state")
		falsy(rowOf(rec.id).canResend)
	end)

	it("without a member reached in this session there is no button", function()
		local rec = Ap():Apply("Accord", { m = "Hello", via = "Bob-Stone" })
		falsy(rowOf(rec.id).canResend)
		local ok, why = Ap():SendAgain(rec.id)
		falsy(ok); eq(why, "contact")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the officers keep one copy (review M-12)", function()
	-- Clients 1 and 2 are officers, 3 a member, 4 the applicant without a guild.
	local function roster(i)
		local list = {}
		for j = 1, 3 do
			if j ~= i then list[#list + 1] = { name = Sim.nameOf(j), guid = Sim.guidOf(j), rank = j <= 2 and 1 or 3 } end
		end
		return list
	end
	local function newSim(offline)
		return Sim.new{ clients = 4, officers = { 1, 2 }, latency = { 0.05, 0.2 }, seed = 454, offline = offline,
			setup = function(Mk, i)
				Mk.features = FEATURES
				if i == 4 then Mk.guild.Leave()
				else Mk.guild.Set{ name = "Sim Guild", myRank = i <= 2 and 1 or 3, officerRanks = 1, members = roster(i) } end
			end }
	end
	local function content()
		return { sub = "Friendly raiders", desc = "We raid twice a week and help everyone level.", lang1 = 5, lang = 1 + 16,
			pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2 }, newb = true,
			minL = 1, minI = 0 }
	end

	it("held by a member and sent again to an officer: one record, the same time, the member lets it go", function()
		local sim = newSim({ 2 })
		sim:advance(120)
		notNil(sim:client(1):addon().GuildProfile:Commit(content(), nil, { pub = 31, on = true }))
		sim:advance(60)
		sim:client(1):logout()
		sim:advance(30)
		local a3, a4 = sim:client(3):addon(), sim:client(4):addon()
		local rec = a4.Applications:Apply("Sim Guild", { m = "Hello, I heal.", ro = 2, via = Sim.nameOf(3) })
		notNil(rec)
		sim:advance(60)
		eq(rec.st, "sent"); truthy(rec.q, "the member holds it")
		sim:client(1):login()
		truthy(a4.Applications:SendAgain(rec.id, Sim.nameOf(1)), "through the officer, reached again")
		sim:advance(300)
		local a1 = sim:client(1):addon()
		local copy = a1.AppInbox:Get(rec.id)
		notNil(copy)
		eq(copy.at, rec.at, "the same application: the same expiry on the officers' side")
		local n = 0
		for _, r in ipairs(a1.AppInbox:List()) do if r.who and r.at == rec.at then n = n + 1 end end
		eq(n, 1, "no duplicate in the officers' table")
		eq(rec.st, "received")
		local held = 0
		for _ in pairs(a3.AppDelivery.RelayData().items) do held = held + 1 end
		eq(held, 0, "the member's held copy reached the officer and was let go")
		eq(#a4.Applications:List(), 1)
		eq(#Mock.errors, 0)
	end)

	it("a blocked player sent again is still not accepted", function()
		local sim = newSim()
		sim:advance(120)
		notNil(sim:client(1):addon().GuildProfile:Commit(content(), nil, { pub = 31, on = true }))
		sim:advance(60)
		local a1, a4 = sim:client(1):addon(), sim:client(4):addon()
		notNil(a1.AppInbox:Block(sim:client(4):fullName()))
		sim:advance(60)
		local rec = a4.Applications:Apply("Sim Guild", { m = "Hello", via = Sim.nameOf(3) })
		sim:advance(60)
		eq(rec.st, "notaccepted")
		local ok, why = a4.Applications:SendAgain(rec.id, Sim.nameOf(1))
		falsy(ok); eq(why, "state")
		isNil(a1.AppInbox:Get(rec.id), "never in the table")
		eq(#Mock.errors, 0)
	end)
end)
