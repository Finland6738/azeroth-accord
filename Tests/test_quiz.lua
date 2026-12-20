-- The guild quizzes (M15.5; SPEC-19 §6, QUIZ-01..QUIZ-05; SPEC-10 Q70): only an officer runs one; an answer goes only
-- by whisper to the host, never on GUILD; one per account; right after the cleaning; Accept this answer; the result the
-- same on every client; the decks local only, as text and in the backup; the page, the notices, the demo, the switches;
-- the traffic and the BHELLO.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Q() return AzerothAccord.Quiz end
local function V() return AzerothAccord.QuizView end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE, BOB2 = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-00000B02"
local NAME = { [ME] = "Me", [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [BOB2] = "Bobalt" }
local DAY = 86400

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Bobalt", rank = 3, guid = BOB2, level = 20, class = "MAGE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function must(v, note) truthy(v, note) return v end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end

local DECK = { name = "Trivia", questions = {
	{ q = "Capital of the dwarves?", a = { "Ironforge" }, t = 30 },
	{ q = "The orc warchief?", a = { "Thrall", "Go'el" }, t = 20 },
} }

local sent
local function watch()
	sent = {}
	local T_ = A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = { dist = dist, msg = msg, opts = opts or {} }
		return original(self, dist, msg, opts)
	end
end
local function quiz(k)
	local out = {}
	for _, s in ipairs(sent) do if s.msg.t == "QUIZ" and (not k or s.msg.k == k) then out[#out + 1] = s end end
	return out
end

local function answer(z, i, text, sender, dist)
	return Q():Receive({ t = "QUIZ", k = "a", z = z, i = i, a = text }, sender, dist or "WHISPER")
end

---------------------------------------------------------------------------------------------------------------------
describe("hosting (SPEC-19 §6.1)", function()
	before_boot(setup(1))

	it("asks on GUILD, takes answers by whisper, one per account, and writes the result", function()
		watch()
		eq(must(Q():SaveDeck(nil, DECK)), 1)
		must(Q():Start(1))
		local q = quiz("q")
		eq(#q, 1)
		eq(q[1].dist, "GUILD")
		local z, ask = q[1].msg.z, q[1].msg
		eq(ask.i, 1)
		eq(ask.s, 30)
		isNil(ask.a, "the right answer does not travel with the question")
		eq(z:sub(1, #ME + 1), ME .. ":")
		-- a member answers by whisper; the host answers with a receipt that never says right or wrong
		local ok1, why1 = answer(z, 1, "  IRONFORGE! ", "Bob")
		eq(why1, nil)
		truthy(ok1)
		local r = quiz("r")
		eq(#r, 1)
		eq(r[1].dist, "WHISPER")
		eq(r[1].opts.target, "Bob")
		eq(r[1].msg.r, "ok")
		-- QUIZ-02: never on GUILD; QUIZ-03: once per account (an alt of the same account too)
		eq(select(2, answer(z, 1, "Ironforge", "Eve", "GUILD")), "dist")
		eq(select(2, answer(z, 1, "Stormwind", "Bob")), "dup")
		local real = A().Accounts.AccountKey
		A().Accounts.AccountKey = function(self, guid) if guid == BOB2 then return BOB end return guid end
		eq(select(2, answer(z, 1, "Ironforge", "Bobalt")), "dup")
		A().Accounts.AccountKey = real
		Mock.Advance(1)
		truthy(answer(z, 1, "Ironforge city", "Eve"))
		local h = Q():Hosting()
		eq(h.question.answers, 2)
		eq(h.question.right, 1)
		eq(h.question.wrong[1].text, "Ironforge city")
		-- Accept this answer: Eve's is right now
		truthy(Q():AcceptAnswer("ironforge city"))
		eq(Q():Hosting().question.right, 2)
		-- QUIZ-05: no new question before the end of this one, nor within 20 s
		eq(select(2, Q():Next()), "open")
		Mock.Advance(30 + Q().GRACE + 1)
		local e = quiz("e")
		eq(#e, 1)
		eq(e[1].dist, "GUILD")
		eq(e[1].msg.w, 2)
		eq(e[1].msg.a, "Ironforge")
		eq(e[1].msg.f, "Bob")
		eq(select(2, answer(z, 1, "Ironforge", "Bobalt")), "late")
		must(Q():Next())
		Mock.Advance(5)
		truthy(answer(z, 2, " GOEL! ", "Eve"))   -- the cleaning: no apostrophe, lower case, no outer spaces
		truthy(answer(z, 2, "Arthas", "Bob"))
		eq(select(2, answer(z, 2, "x", "Bob")), "dup")
		eq(select(2, answer(z, 2, "y", "Bob")), "dup")
		eq(select(2, answer(z, 2, "z", "Bob")), "rate", "three messages a question at most")
		local rec = must(Q():End())
		eq(rec.q, 2)
		eq(rec.p, 2, "Bob and Eve; the alt never counted")
		eq(rec.top[1], "Eve")
		eq(rec.pts[1], 2)
		eq(rec.top[2], "Bob")
		eq(rec.pts[2], 1)
		isNil(Q():Hosting(), "the answers are forgotten")
		-- no record carries a question or an answer
		for field in pairs(rec) do falsy(field == "q" and type(rec.q) ~= "number") end
		local results = Q():Results()
		eq(#results, 1)
		eq(results[1].winner, "Eve")
		eq(#Mock.errors, 0)
	end)

	it("breaks a tie by who answered sooner in all", function()
		must(Q():SaveDeck(nil, DECK))
		must(Q():Start(1))
		local z = Q():Hosting().z
		Mock.Advance(2)
		truthy(answer(z, 1, "Ironforge", "Eve"))
		Mock.Advance(2)
		truthy(answer(z, 1, "Ironforge", "Bob"))
		local rec = must(Q():End())
		eq(rec.top[1], "Eve")
		eq(rec.pts[1], rec.pts[2])
	end)

	it("is for officers only, and keeps the decks as text", function()
		eq(select(2, Q():SaveDeck(nil, { name = "", questions = DECK.questions })), "name")
		eq(select(2, Q():SaveDeck(nil, { name = "x", questions = {} })), "empty")
		eq(select(3, Q():SaveDeck(nil, { name = "x", questions = { { q = "a", a = {}, t = 30 } } })), 1)
		eq(select(2, Q():SaveDeck(nil, { name = "x", questions = { { q = "a", a = { "b" }, t = 10 } } })), "time")
		local text = Q().DeckText(Q().CleanDeck(DECK))
		eq(text:match("^[^\n]+"), "QUIZ1|Trivia")
		local back = must(Q().ReadDeck(text))
		eq(Q().DeckText(back), text, "a deck reads back the same")
		eq(select(2, Q().ReadDeck("Trivia\nq|30|a")), "header")
		for i = 1, Q().DECKS_MAX do must(Q():SaveDeck(nil, DECK)) end
		eq(select(2, Q():SaveDeck(nil, DECK)), "decks")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the answers' form (review ECO-03)", function()
	before_boot(setup(3))

	it("compares answers without case also beyond ASCII: accents, Cyrillic, Greek", function()
		local N = Q().Normal
		eq(N("Москва"), N("москва"))
		eq(N("МОСКВА!"), "москва")
		eq(N("Über"), N("über"))
		eq(N("ÉTOILE"), "étoile")
		eq(N("Ŀlŀ Ÿ"), N("ŀlŀ ÿ"))
		eq(N("ΑΘΗΝΑ"), "αθηνα")
		eq(N("  Stormwind,  City "), "stormwind city", "ASCII as before")
		truthy(N("uber") ~= N("über"), "a different letter stays different")
		eq(N("서울"), "서울", "letters without case stay as they are")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("playing (QUIZ-01, QUIZ-04)", function()
	before_boot(setup(3))

	local function ask(z, i, sender)
		return Q():Receive({ t = "QUIZ", k = "q", z = z, i = i, q = "Question " .. i, s = 30, at = now() }, sender or "Officer",
			"GUILD")
	end

	it("shows an officer's question and sends the answer by whisper to that officer only", function()
		watch()
		local z = OFF .. ":" .. now()
		truthy(ask(z, 1))
		local c = must(Q():Current())
		eq(c.q, "Question 1")
		truthy(c.open)
		must(Q():Answer("My answer"))
		local a = quiz("a")
		eq(#a, 1)
		eq(a[1].dist, "WHISPER")
		eq(a[1].opts.target, "Officer")
		for _, s in ipairs(sent) do
			if s.dist == "GUILD" then falsy(s.msg.t == "QUIZ" and s.msg.k == "a", "an answer on GUILD") end
		end
		truthy(Q():Receive({ t = "QUIZ", k = "r", z = z, i = 1, r = "ok" }, "Officer", "WHISPER"))
		eq(Q():Current().result, "ok")
		eq(select(2, Q():Answer("Again")), "answered")
		truthy(Q():Receive({ t = "QUIZ", k = "e", z = z, i = 1, a = "Right", w = 3, f = "Bob" }, "Officer", "GUILD"))
		eq(Q():Current().ended.a, "Right")
		eq(select(2, Q():Answer("late")), "closed")
	end)

	it("ignores a question from a member, an answer on GUILD and a result from a member", function()
		eq(select(2, ask(BOB .. ":1", 1, "Bob")), "authority")
		eq(select(2, ask(BOB .. ":1", 1, "Officer")), "shape", "the run id names its host")
		isNil(Q():Current())
		local n = now()
		local rec = { id = ("R:%s:%d"):format(BOB, n), author = BOB, rev = 1, time = n, title = "Fake", q = 1, p = 1,
			top = { "Bob" }, pts = { 1 }, at = n }
		eq(select(2, S():Accept("quiz", rec, { sender = "Bob", dist = "GUILD" })), "authority")
		rec.id, rec.author = ("R:%s:%d"):format(OFF, n), OFF
		eq(select(2, S():Accept("quiz", rec, { sender = "Officer", dist = "GUILD" })), nil)
		rec.rev, rec.time = 2, n + 1
		eq(select(2, S():Accept("quiz", rec, { sender = "Officer", dist = "GUILD" })), "owner", "written once")
		truthy(Q().Expired({ id = ("R:%s:%d"):format(OFF, n) }, n + Q().KEEP))
	end)

	it("closes the old run when a new one starts", function()
		truthy(ask(OFF .. ":1", 1))
		truthy(ask(OFF .. ":2", 1))
		eq(Q():Current().z, OFF .. ":2")
		eq(select(2, ask(OFF .. ":2", 1)), "old")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page, the notices and the rest", function()
	before_boot(setup(1))

	it("opens with /accord quiz, runs a deck from the Decks window and shows the ranking", function()
		Mock.Slash("/accord quiz")
		truthy(V().frame:IsVisible())
		truthy(V().frame.decks:IsShown())
		truthy(V():OpenDecks())
		V().decksDialog.edit:SetText(Q().DeckText(Q().CleanDeck(DECK)))
		truthy(V():SaveDeck())
		truthy(V():StartDeck())
		truthy(V().frame.card.next:IsShown() == false, "the question is open")
		truthy(V().frame.card.endQuiz:IsShown())
		eq(V().frame.card.answer:IsShown(), false, "the host does not answer")
		truthy(V():EndQuiz())
		eq(#V().rows, 0, "nobody answered: no result")
		eq(#Mock.errors, 0)
	end)

	it("says what it shares and counts in the debug lines without names, questions or answers", function()
		must(Q():SaveDeck(nil, { name = "Zzsecretdeck", questions = { { q = "Zzsecretq", a = { "Zzsecreta" }, t = 30 } } }))
		local found = {}
		for _, s in ipairs(A().ShareModel.Describe()) do found[s.id] = true end
		truthy(found.quiz)
		truthy(found.quizResults)
		local report = A().Diagnostics.Report()
		contains(report, "Quizzes: on; 0 result(s), 1 deck(s)")
		falsy(report:find("Zzsecret", 1, true))
	end)

	it("keeps the decks in the backup, in format 3", function()
		must(Q():SaveDeck(nil, DECK))
		local content = must(A().Backup:Content())
		eq(content.v, 3)
		local key = A().GuildKey:Current()
		eq(content.guilds[key].community.decks[1].name, "Trivia")
		local back = { v = 3, made = now(), account = { token = A().Config:Token(),
			chars = { [GetNormalizedRealmName()] = { [ME] = { name = "Testchar", level = 60, seen = now() } } }, mains = {},
			settings = {} }, guilds = { [key] = { community = content.guilds[key].community } } }
		isNil(A().Backup.Invalid(back))
		Q():DeleteDeck(1)
		eq(must(A().Backup:Apply(back)).community, 1)
		eq(Q():Decks()[1].name, "Trivia")
		eq(A().Backup:Apply(back).community, 0, "what is here stays")
	end)

	it("has two results in the demo", function()
		truthy(A().Demo:Enter())
		eq(#Q():Results(), 2)
		eq(select(2, Q():Start(1)), "demo")
		V():Open()
		eq(#Mock.errors, 0)
		A().Demo:Exit()
		eq(S():Count("quiz"), 0)
	end)
end)

describe("switched off", function()
	before_boot(setup(1, { community = true }))

	it("by the guild, it shows no question and takes no result", function()
		eq(A().Community:SetMe("quiz", false), false)
		A().Community.Book().me.quiz = false
		truthy(Q().Enabled(), "a switch saved off by an earlier version is ignored (ADR 0031)")
		truthy(A().Community:SetGuild("quiz", false))
		falsy(Q().Enabled())
		falsy(S().IsActive("quiz"))
		eq(select(2, Q():Receive({ t = "QUIZ", k = "q", z = OFF .. ":1", i = 1, q = "x", s = 30, at = now() }, "Officer",
			"GUILD")), "off")
		falsy(A().Shell.Visible(A().Shell.views.quiz))
		eq(A().Sync:EncodeSummary(nil, "qz"), "")
	end)
end)

describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("there is nothing of it", function()
		falsy(Q().Enabled())
		falsy(S().IsActive("quiz"))
		eq(select(2, Q():Start(1)), "off")
		Mock.Slash("/accord quiz")
		falsy(A().Diagnostics.Report():find("Quizzes:", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator (SPEC-19 §10.3): an officer runs 15 questions for the guild; the answers travel only to it.
describe("a quiz between clients", function()
	it("brings every answer to the host alone and the same result to everybody, within the traffic limit", function()
		local N, QUESTIONS = 12, 15
		local sim = Sim.new{ clients = N, officers = { 1 }, latency = { 0.05, 0.5 }, seed = 160, accounts = true,
			setup = function(M, i) M.features = { community = i ~= N } end }
		local wire = {}
		for i = 1, N do
			local c = sim:client(i)
			local tr = c:addon().Transport
			local original = tr.wire
			tr.wire = function(prio, text, dist, target, done)
				wire[#wire + 1] = { from = i, dist = dist, target = target, msg = c:addon().Codec:Decode(text), text = text }
				return original(prio, text, dist, target, done)
			end
		end
		sim:advance(60)
		local host = sim:client(1):addon()
		local deck = { name = "Long quiz", questions = {} }
		for k = 1, QUESTIONS do deck.questions[k] = { q = "Question " .. k, a = { "Answer " .. k }, t = 20 } end
		must(host.Quiz:SaveDeck(nil, deck))
		sim:resetStats()
		must(host.Quiz:Start(1))
		for k = 1, QUESTIONS do
			sim:advance(3)
			for i = 2, N - 1 do
				local c = sim:client(i):addon().Quiz:Current()
				eq(c and c.i, k, "client " .. i .. " sees question " .. k)
				truthy(sim:client(i):addon().Quiz:Answer(i % 3 == 0 and "wrong" or ("answer " .. k)))
			end
			sim:advance(25)
			if k < QUESTIONS then must(host.Quiz:Next()) end
		end
		local rec = must(host.Quiz:End())
		eq(rec.p, N - 2)
		sim:advance(600)
		local result = table.concat(rec.top, ",")
		for i = 2, N - 1 do
			local r = sim:client(i):addon().Quiz:Results()
			eq(#r, 1, "client " .. i)
			eq(table.concat(r[1].top and (function() local t = {} for j, e in ipairs(r[1].top) do t[j] = e.name end return t end)() or {}, ","), result)
		end
		local answers = 0
		for _, w in ipairs(wire) do
			if w.msg and w.msg.t == "QUIZ" and w.msg.k == "a" then
				answers = answers + 1
				eq(w.dist, "WHISPER", "an answer on " .. tostring(w.dist))
				eq(w.target, sim:client(1).name, "an answer to somebody else than the host")
			end
			if w.from == N then falsy(w.msg and w.msg.t == "QUIZ", "the client without the switch") end
		end
		eq(answers, QUESTIONS * (N - 2))
		local stats = sim:stats()
		T.log(("quiz: %d questions, %d answers; traffic %s B/min mean, %s max"):format(QUESTIONS, answers,
			tostring(stats.avg.bytesPerMinute), tostring(stats.max.bytesPerMinute)))
		truthy(stats.max.bytesPerMinute <= 2048, "busiest client " .. stats.max.bytesPerMinute)
		eq(sim:client(N):addon().Store:Count("quiz"), 0)
		for i = 1, N do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
	end)

	it("keeps the BHELLO of a large guild under the limit with qzb and ssb", function()
		local sim = Sim.new{ clients = 2, officers = { 1 }, latency = { 0.1, 0.1 }, seed = 161,
			setup = function(M) M.features = { community = true } end }
		sim:advance(5)
		local ad = sim:client(1):addon()
		local Sy, groups = ad.Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, k in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= k[3] then add(k[2](guid), k[1]) end
			end
			if i <= 40 then
				for _, k in ipairs(Sy.OWN) do add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.15.0", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		local wire = ad.Codec:Encode("BHELLO", msg)
		T.log(("quiz: a BHELLO with every summary, qzb, ssb and rs is %d B"):format(#wire))
		truthy(msg.qzb ~= nil and msg.ssb ~= nil)
		truthy(#wire <= 735, "BHELLO " .. #wire)   -- 735 B since the summary of the cooldowns (#522, SPEC-10 Q327); 720 B before (Q117)
	end)
end)
