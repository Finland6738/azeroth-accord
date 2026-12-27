-- Quiz: the guild quizzes, the message QUIZ and the set `quiz` (M15.5; SPEC-19 §6, QUIZ-01..QUIZ-05; SPEC-10 Q70;
-- ADR 0030). Lua 5.1.
--
-- An OFFICER runs a quiz live (Quiz.HOSTS = "officers"). Its decks of questions live only on its computer
-- (GuildKey:Data().community.quiz.decks, and in the personal backup): the accepted answers never leave that computer
-- before the question ends.
--   QUIZ k = "q"  GUILD    the officer: { z = run id "<host GUID>:<n>", i = question number, q = text, s = seconds, at }
--   QUIZ k = "a"  WHISPER  a member to the host: { z, i, a = the answer }; never on GUILD (QUIZ-02)
--   QUIZ k = "r"  WHISPER  the host's receipt: { z, i, r = ok | late | dup }; it never says whether the answer is right
--   QUIZ k = "e"  GUILD    the end of a question: { z, i, a = the right answer, w = how many were right, f = the first }
-- One answer per question and per ACCOUNT (QUIZ-03); a wrong one is seen only by the host, who may accept it by hand
-- while the question runs. End quiz writes the result R:<host GUID>:<n> { title, q, p, top = names, pts = points, at }
-- (rev 1, kept 90 days); no record carries a question or a player's answer.
-- Points: one per right answer; on equal points the one whose right answers came sooner in all (the sum of the delays
-- the host measured). A right answer equals an accepted one after Quiz.Normal: lower case, the outer spaces gone, inner
-- runs of spaces made one, and . , ; : ! ? ' " removed.
--
--   Quiz.Enabled(), Quiz.Normal(text), Quiz.Parse(id), Quiz.ValidRecord(rec)
--   Quiz:Decks(), Quiz:SaveDeck(index, spec), Quiz:DeleteDeck(index), Quiz.DeckText(deck), Quiz.ReadDeck(text)
--   Quiz:Start(index), Quiz:Next(), Quiz:AcceptAnswer(text), Quiz:EndQuestion(), Quiz:End()   the host; true or nil, why
--   Quiz:Hosting()                         the host's run: { z, title, i, total, question, answers, players }
--   Quiz:Current()                         the question a member sees: { z, i, q, ends, host, mine, result, ended }
--   Quiz:Answer(text)                      a member's answer, by WHISPER to the host
--   Quiz:Receive(msg, sender, dist)        true, or false and why
--   Quiz:Results(), Quiz:Result(id)        the results of the guild, newest first
--   Quiz.Command()                         /accord quiz
-- Bus: QUIZ_QUESTION(z, i), QUIZ_CHANGED(z).
local ADDON_NAME, ns = ...
ns = ns or {}
local Quiz = {}
ns.Quiz, ns.modules = Quiz, ns.modules or {}
ns.modules.Quiz = Quiz

local type, pairs, ipairs, tostring, tonumber, next = type, pairs, ipairs, tostring, tonumber, next
local floor, min, max = math.floor, math.min, math.max
local sort, concat = table.sort, table.concat
local format = string.format
local DAY, HOUR = 86400, 3600

Quiz.SET = "quiz"
Quiz.MODULE = "quiz"              -- of the notices
Quiz.HOSTS = "officers"           -- who runs a quiz (SPEC-10 Q70)
Quiz.DECKS_MAX = 10
Quiz.QUESTIONS_MAX = 30           -- of a deck, and of a run (QUIZ-05)
Quiz.Q_MAX = 150                  -- bytes of a question
Quiz.ANSWERS_MAX = 5              -- accepted answers of a question
Quiz.ANSWER_MAX = 60              -- bytes of an answer
Quiz.TITLE_MAX = 60
Quiz.TIME = { 20, 120 }           -- seconds of a question
Quiz.TIME_DEFAULT = 45
Quiz.GRACE = 3                    -- seconds after the time for the messages still on their way
Quiz.GAP = 20                     -- seconds between two questions of a host (QUIZ-05)
Quiz.PER_QUESTION = 3             -- "a" messages of one sender for one question (QUIZ-05)
Quiz.TOP = 10                     -- names of a result
Quiz.NAME_MAX = 48
Quiz.KEEP = 90 * DAY              -- a result
Quiz.PER_HOUR = 6                 -- results of one host an hour
Quiz.PLAYERS_MAX = 1000
Quiz.BYTES = 768                  -- a result with every field at its longest
Quiz.FUTURE = 60                  -- `at` of a question: this far ahead at most
Quiz.PAST = 600                   -- and this old at most
Quiz.SHOWN = 2 * HOUR             -- the last question of a run is shown this long after it ended
Quiz.DECK_HEADER = "QUIZ1"        -- the first word of a deck as text
Quiz.NUMBER_SLACK = 60

local RESULT_FIELDS = { id = true, author = true, rev = true, time = true, title = true, q = true, p = true, top = true,
	pts = true, at = true }

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function clock() return compat().Now() end
local function me() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function inGuild() return ns.GuildKey ~= nil and ns.GuildKey:Current() ~= nil end
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end
local function officer() return ns.Role ~= nil and ns.Role:IsOfficer() end
local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
local function L() return ns.L end
local function isGUID(s) return type(s) == "string" and #s <= 40 and s:find("^Player%-%d+%-%x+$") ~= nil end

function Quiz.Enabled() return ns.Community ~= nil and ns.Community.On("quiz") end

---------------------------------------------------------------------------------------------------------------------
-- Texts
---------------------------------------------------------------------------------------------------------------------
local function line(v, limit) return type(v) == "string" and v ~= "" and #v <= limit and not v:find("[%c|]") end

-- One line of at most `limit` bytes: no control characters, no "|" (SPEC-15 §4.4), cut at a character boundary.
local function cut(text, limit)
	return (ns.Timeline.Clean(ns.News.CleanLine(text or ""), limit):gsub(" $", ""))
end

-- The form two answers are compared in: lower case also beyond ASCII ("Москва" is "москва", ECO-03), without the
-- punctuation, the spaces made single.
function Quiz.Normal(text)
	if type(text) ~= "string" then return "" end
	text = ns.Normalize.Lower(text):gsub("[%.,;:!%?'\"]", ""):gsub("%s+", " ")
	return (text:gsub("^ ", ""):gsub(" $", ""))
end

---------------------------------------------------------------------------------------------------------------------
-- The set `quiz`: the results (QUIZ-01)
---------------------------------------------------------------------------------------------------------------------
-- "R", the host's GUID and the number of the run; nil for anything else.
function Quiz.Parse(id)
	if type(id) ~= "string" then return nil end
	local guid, n = id:match("^R:([^:]+):([1-9]%d*)$")
	if guid and isGUID(guid) and #n <= 10 then return "R", guid, tonumber(n) end
	return nil
end

function Quiz.ValidRecord(rec)
	if type(rec) ~= "table" then return false end
	local kind, host, n = Quiz.Parse(rec.id)
	if kind ~= "R" or rec.author ~= host or rec.rev ~= 1 then return false end
	for k in pairs(rec) do if not RESULT_FIELDS[k] then return false end end
	if not (line(rec.title, Quiz.TITLE_MAX) and int(rec.q, 1, Quiz.QUESTIONS_MAX) and int(rec.p, 0, Quiz.PLAYERS_MAX)) then
		return false
	end
	if not (type(rec.at) == "number" and rec.at == floor(rec.at) and rec.at >= n and type(rec.time) == "number"
		and rec.at <= rec.time) then
		return false
	end
	local top, pts = rec.top, rec.pts
	if type(top) ~= "table" or type(pts) ~= "table" or #top > Quiz.TOP or #top ~= #pts then return false end
	for k in pairs(top) do if type(k) ~= "number" then return false end end
	for k in pairs(pts) do if type(k) ~= "number" then return false end end
	for i = 1, #top do
		if not (line(top[i], Quiz.NAME_MAX) and int(pts[i], 0, rec.q)) then return false end
		if i > 1 and pts[i] > pts[i - 1] then return false end
	end
	return ns.Config.EstimateSize(rec) <= Quiz.BYTES
end

ns.Store.Define("quiz", {   -- the quiz results (M15.5, SPEC-19 §6.2): "R:<host GUID>:<n>", written once by the officer
	feature = "community",                     -- who ran the quiz; the questions and the answers are in no record
	active = function() return ns.Community ~= nil and (ns.Community.On("quiz") or Quiz.Hosts()) end,
	maxBytes = 768,
	authority = function() return true end,    -- written and passed on only by officers (NET-12, QUIZ-01)
	authorAny = true,                          -- a result stays valid after its officer was demoted
	owner = function(rec) return Quiz.Owner(rec) end,
	transition = function(held, rec) return Quiz.Transition(held, rec) end,   -- "locked"
	rate = function(rec) return Quiz.Within(rec) end,
	expires = function(rec, t) return Quiz.Expired(rec, t) end,   -- 90 days
})

function Quiz.Owner(rec) return Quiz.ValidRecord(rec) end

-- A result is written once and never changed.
function Quiz.Transition(held, rec)
	if type(held) ~= "table" then return true end
	if held.rev == rec.rev and held.time == rec.time and held.author == rec.author then return true end
	return false, "locked"
end

-- At most PER_HOUR results of a host an hour, by the records' own times.
function Quiz.Within(rec)
	if type(rec) ~= "table" then return true end
	local t, n = rec.time or 0, 0
	for id, other in pairs(store():Records(Quiz.SET)) do
		if id ~= rec.id and type(other) == "table" and other.author == rec.author then
			local o = other.time or 0
			if o <= t and o > t - HOUR then n = n + 1 end
		end
	end
	return n < Quiz.PER_HOUR
end

-- A result goes KEEP after its run started, from its id alone: every client drops it at the same moment.
function Quiz.Expired(rec, t)
	local _, _, n = Quiz.Parse(type(rec) == "table" and rec.id or nil)
	return n ~= nil and t >= n + Quiz.KEEP
end

local function held(id)
	local rec = store():Get(Quiz.SET, id)
	return rec ~= nil and Quiz.ValidRecord(rec) and rec or nil
end

local function nameOf(guid)
	local e = ns.Roster and guid and ns.Roster:ByGUID(guid)
	return e and (e.short or e.name) or nil, e and e.classFile or nil
end

local function resultRow(rec)
	local _, host = Quiz.Parse(rec.id)
	local top = {}
	for i, name in ipairs(rec.top) do top[i] = { name = name, pts = rec.pts[i] } end
	local hostName, hostClass = nameOf(host)
	return { id = rec.id, title = rec.title, at = rec.at, q = rec.q, p = rec.p, top = top,
		winner = top[1] and top[1].name or nil, host = hostName or "?", hostClass = hostClass }
end

-- The results of the guild, newest first (the demo's too).
function Quiz:Results()
	local out = {}
	if not Quiz.Enabled() then return out end
	for id in pairs(store():Records(Quiz.SET)) do
		local rec = held(id)
		if rec then out[#out + 1] = resultRow(rec) end
	end
	sort(out, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.id < b.id
	end)
	return out
end

function Quiz:Result(id)
	if not Quiz.Enabled() then return nil end
	local rec = held(id)
	return rec and resultRow(rec) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- The decks (local only)
---------------------------------------------------------------------------------------------------------------------
local function book()
	local b = ns.Community and ns.Community.Book()
	if not b then return nil end
	if type(b.quiz) ~= "table" then b.quiz = {} end
	if type(b.quiz.decks) ~= "table" then b.quiz.decks = {} end
	return b.quiz
end

local function copyDeck(d)
	local out = { name = d.name, questions = {} }
	for i, q in ipairs(d.questions) do
		local answers = {}
		for j, a in ipairs(q.a) do answers[j] = a end
		out.questions[i] = { q = q.q, a = answers, t = q.t }
	end
	return out
end

-- A deck as it is kept: { name, questions = { { q, a = { answers }, t } } }. Returns it cleaned, or nil and why.
function Quiz.CleanDeck(spec)
	if type(spec) ~= "table" then return nil, "deck" end
	local name = cut(spec.name, Quiz.TITLE_MAX)
	if name == "" then return nil, "name" end
	local list = type(spec.questions) == "table" and spec.questions or {}
	if #list < 1 then return nil, "empty" end
	if #list > Quiz.QUESTIONS_MAX then return nil, "many" end
	local out = { name = name, questions = {} }
	for i, q in ipairs(list) do
		if type(q) ~= "table" then return nil, "question", i end
		local text = cut(q.q, Quiz.Q_MAX)
		if text == "" or (type(q.q) == "string" and #ns.News.CleanLine(q.q) > Quiz.Q_MAX) then return nil, "question", i end
		local answers, seen = {}, {}
		for _, a in ipairs(type(q.a) == "table" and q.a or {}) do
			local clean = cut(a, Quiz.ANSWER_MAX)
			local key = Quiz.Normal(clean)
			if key ~= "" and not seen[key] then
				seen[key] = true
				answers[#answers + 1] = clean
			end
		end
		if #answers < 1 or #answers > Quiz.ANSWERS_MAX then return nil, "answers", i end
		local t = tonumber(q.t) or Quiz.TIME_DEFAULT
		if not int(t, Quiz.TIME[1], Quiz.TIME[2]) then return nil, "time", i end
		out.questions[i] = { q = text, a = answers, t = t }
	end
	return out
end

function Quiz:Decks()
	local b = book()
	local out = {}
	for i, d in ipairs(b and b.decks or {}) do out[i] = copyDeck(d) end
	return out
end

-- Saves a deck at `index` (nil: a new one). Returns its index, or nil and why.
function Quiz:SaveDeck(index, spec)
	if not Quiz.Enabled() then return nil, "off" end
	if not officer() then return nil, "authority" end
	local b = book()
	if not b then return nil, "guild" end
	local deck, why, at = Quiz.CleanDeck(spec)
	if not deck then return nil, why, at end
	if index == nil then
		if #b.decks >= Quiz.DECKS_MAX then return nil, "decks" end
		index = #b.decks + 1
	elseif not b.decks[index] then
		return nil, "missing"
	end
	b.decks[index] = deck
	emit("QUIZ_CHANGED")
	return index
end

function Quiz:DeleteDeck(index)
	local b = book()
	if not (b and b.decks[index]) then return nil, "missing" end
	table.remove(b.decks, index)
	emit("QUIZ_CHANGED")
	return true
end

-- A deck as text, to pass to another officer: "QUIZ1|<name>", then a line per question "<question>|<seconds>|<answer>
-- [|<answer>...]". Texts never hold "|", so it splits back without doubt.
function Quiz.DeckText(deck)
	local out = { Quiz.DECK_HEADER .. "|" .. deck.name }
	for _, q in ipairs(deck.questions) do out[#out + 1] = q.q .. "|" .. q.t .. "|" .. concat(q.a, "|") end
	return concat(out, "\n")
end

-- The deck of a text made by DeckText (or typed in its form). Returns the deck, or nil and why (and the line).
function Quiz.ReadDeck(text)
	if type(text) ~= "string" then return nil, "text" end
	local lines = {}
	for l in (text:gsub("\r", "") .. "\n"):gmatch("([^\n]*)\n") do
		if l:find("%S") then lines[#lines + 1] = l end
	end
	local name = lines[1] and lines[1]:match("^%s*" .. Quiz.DECK_HEADER .. "|(.*)$")
	if not name then return nil, "header" end
	local spec = { name = name, questions = {} }
	for i = 2, #lines do
		local parts = {}
		for p in (lines[i] .. "|"):gmatch("([^|]*)|") do parts[#parts + 1] = p end
		local answers = {}
		for j = 3, #parts do answers[#answers + 1] = parts[j] end
		spec.questions[#spec.questions + 1] = { q = parts[1], t = tonumber(parts[2]), a = answers }
	end
	return Quiz.CleanDeck(spec)
end

---------------------------------------------------------------------------------------------------------------------
-- Hosting (memory only: the answers are not kept past the end of the run, QUIZ-02)
---------------------------------------------------------------------------------------------------------------------
local run          -- the host's run
local current      -- the question a member sees
local stats
local epoch = 0

local function newSession()
	epoch = epoch + 1
	run, current = nil, nil
	stats = { asked = 0, answers = 0, dropped = {}, results = 0 }
end
newSession()

local function drop(why)
	stats.dropped[why] = (stats.dropped[why] or 0) + 1
	return false, why
end

local function send(dist, msg, target)
	if not ns.Transport then return nil end
	msg.t = "QUIZ"
	return ns.Transport:Send(dist, msg, { target = target, ttl = msg.k == "q" and (msg.s or 60) or 120 })
end

local function accountOf(guid)
	return ns.Accounts and ns.Accounts:AccountKey(guid) or guid
end

-- true while this client runs a quiz: it stays in the set until the run ends (§2.2).
function Quiz.Hosts() return run ~= nil end

function Quiz:Hosting()
	if not run then return nil end
	local qs = run.question
	local out = { z = run.z, title = run.title, i = run.i, total = #run.deck.questions, players = 0, scores = {} }
	for _ in pairs(run.players) do out.players = out.players + 1 end
	if qs then
		local right, wrong = 0, {}
		for _, a in pairs(qs.got) do
			if a.ok then right = right + 1 else wrong[a.norm] = (wrong[a.norm] or 0) + 1 end
		end
		local list = {}
		for norm, n in pairs(wrong) do list[#list + 1] = { text = qs.texts[norm] or norm, n = n } end
		sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
		local count = 0
		for _ in pairs(qs.got) do count = count + 1 end
		out.question = { i = qs.i, q = qs.q, ends = qs.ends, open = qs.open, answers = count, right = right, wrong = list,
			accepted = qs.accepted }
	end
	out.next = run.i < #run.deck.questions and (not qs or not qs.open)
	return out
end

local function mayHost()
	if not Quiz.Enabled() then return false, "off" end
	if not (me() and inGuild()) then return false, "guild" end
	if demo() then return false, "demo" end
	if not officer() then return false, "authority" end
	return true
end

function Quiz:Start(index)
	local ok, why = mayHost()
	if not ok then return nil, why end
	if run then return nil, "running" end
	local b = book()
	local deck = b and b.decks[index]
	if not deck then return nil, "missing" end
	local n = floor(now())
	while held(format("R:%s:%d", me(), n)) do n = n + 1 end
	run = { z = format("%s:%d", me(), n), n = n, title = deck.name, deck = copyDeck(deck), i = 0, players = {},
		scores = {}, asked = 0, last = nil }
	emit("QUIZ_CHANGED", run.z)
	return self:Next()
end

local function finishQuestion(mine)
	local qs = run and run.question
	if not qs or not qs.open or (mine and mine ~= qs.serial) then return false end
	qs.open = false
	local right, first, firstAt = 0, nil, nil
	for account, a in pairs(qs.got) do
		if a.ok then
			right = right + 1
			local s = run.scores[account]
			if not s then s = { name = a.name, pts = 0, delay = 0 } run.scores[account] = s end
			s.pts, s.delay = s.pts + 1, s.delay + a.delay
			if not firstAt or a.delay < firstAt or (a.delay == firstAt and a.name < first) then
				first, firstAt = a.name, a.delay
			end
		end
	end
	send("GUILD", { k = "e", z = run.z, i = qs.i, a = qs.accepted[1], w = right, f = first })
	emit("QUIZ_CHANGED", run.z)
	return true
end

-- The next question of the run, on GUILD.
function Quiz:Next()
	if not run then return nil, "idle" end
	local ok, why = mayHost()
	if not ok then return nil, why end
	if run.question and run.question.open then return nil, "open" end
	if run.i >= #run.deck.questions then return nil, "done" end
	local t = clock()
	if run.last and t - run.last < Quiz.GAP then return nil, "gap" end
	run.i = run.i + 1
	run.last = t
	local q = run.deck.questions[run.i]
	local at = floor(now())
	local accepted, texts = {}, {}
	for i, a in ipairs(q.a) do accepted[i] = a texts[Quiz.Normal(a)] = a end
	local serial = (run.serial or 0) + 1
	run.serial = serial
	run.question = { i = run.i, q = q.q, t = q.t, at = at, opened = t, ends = t + q.t, open = true, accepted = accepted,
		norms = {}, texts = texts, got = {}, perSender = {}, serial = serial }
	for _, a in ipairs(accepted) do run.question.norms[Quiz.Normal(a)] = true end
	run.asked = run.asked + 1
	stats.asked = stats.asked + 1
	send("GUILD", { k = "q", z = run.z, i = run.i, q = q.q, s = q.t, at = at })
	local mine = epoch
	compat().After(q.t + Quiz.GRACE, function()
		if mine == epoch then finishQuestion(serial) end
	end)
	emit("QUIZ_CHANGED", run.z)
	return true
end

-- The host accepts an answer by hand while the question runs: the answers already given that match are right now.
function Quiz:AcceptAnswer(text)
	local qs = run and run.question
	if not (qs and qs.open) then return nil, "closed" end
	local clean = cut(text, Quiz.ANSWER_MAX)
	local norm = Quiz.Normal(clean)
	if norm == "" then return nil, "answer" end
	if not qs.norms[norm] then
		qs.norms[norm] = true
		qs.accepted[#qs.accepted + 1] = clean
	end
	for _, a in pairs(qs.got) do
		if a.norm == norm then a.ok = true end
	end
	emit("QUIZ_CHANGED", run.z)
	return true
end

-- Ends the question that runs now, before its time.
function Quiz:EndQuestion()
	if not finishQuestion() then return nil, "closed" end
	return true
end

-- The ranking of the run: points, then the sooner in all, then the name.
local function ranking()
	local list = {}
	for _, s in pairs(run.scores) do list[#list + 1] = s end
	sort(list, function(a, b)
		if a.pts ~= b.pts then return a.pts > b.pts end
		if a.delay ~= b.delay then return a.delay < b.delay end
		return a.name < b.name
	end)
	return list
end

-- Ends the run: the question still open ends, the result is written (when somebody answered) and every answer is
-- forgotten.
function Quiz:End()
	if not run then return nil, "idle" end
	finishQuestion()
	local rec, why
	local players = 0
	for _ in pairs(run.players) do players = players + 1 end
	-- a quiz nobody answered leaves no result
	if run.asked > 0 and players > 0 and Quiz.Enabled() and not demo() then
		local top, pts = {}, {}
		for i, s in ipairs(ranking()) do
			if i > Quiz.TOP then break end
			top[i], pts[i] = cut(s.name, Quiz.NAME_MAX), s.pts
		end
		rec, why = store():Put(Quiz.SET, format("R:%s:%d", me(), run.n), { title = run.title, q = run.asked,
			p = min(players, Quiz.PLAYERS_MAX), top = top, pts = pts, at = floor(now()) })
		if rec then stats.results = stats.results + 1 end
	end
	local z = run.z
	run = nil
	emit("QUIZ_CHANGED", z)
	if why then return nil, why end
	return rec or true
end

---------------------------------------------------------------------------------------------------------------------
-- Playing
---------------------------------------------------------------------------------------------------------------------
function Quiz:Current()
	if not (current and Quiz.Enabled()) then return nil end
	local out = {}
	for k, v in pairs(current) do out[k] = v end
	out.left = max(0, current.ends - clock())
	out.open = out.left > 0 and not current.ended
	return out
end

-- A member's answer to the question shown now: by WHISPER to the host, never on GUILD.
function Quiz:Answer(text)
	if not Quiz.Enabled() then return nil, "off" end
	if demo() then return nil, "demo" end
	local c = current
	if not c or c.ended or clock() > c.ends then return nil, "closed" end
	if c.sent and c.sent >= Quiz.PER_QUESTION then return nil, "many" end
	if c.mine and c.result == "ok" then return nil, "answered" end
	local a = cut(text, Quiz.ANSWER_MAX)
	if a == "" then return nil, "answer" end
	if not send("WHISPER", { k = "a", z = c.z, i = c.i, a = a }, c.host) then return nil, "send" end
	c.sent, c.mine, c.result = (c.sent or 0) + 1, a, "sent"
	emit("QUIZ_CHANGED", c.z)
	return true
end

-- The host: an answer by WHISPER (QUIZ-02, QUIZ-03, QUIZ-05).
local function onAnswer(msg, sender, member)
	local qs = run and run.question
	if not (run and msg.z == run.z) then return drop("run") end
	if not (qs and int(msg.i, 1, Quiz.QUESTIONS_MAX) and msg.i == qs.i) then return drop("question") end
	if not line(msg.a, Quiz.ANSWER_MAX) then return drop("shape") end
	local per = (qs.perSender[member.guid] or 0) + 1
	qs.perSender[member.guid] = per
	if per > Quiz.PER_QUESTION then return drop("rate") end
	local function reply(r) send("WHISPER", { k = "r", z = run.z, i = qs.i, r = r }, sender) end
	if not qs.open or clock() > qs.ends + Quiz.GRACE then
		reply("late")
		return drop("late")
	end
	local account = accountOf(member.guid)
	if qs.got[account] then
		reply("dup")
		return drop("dup")
	end
	local norm = Quiz.Normal(msg.a)
	local name = nameOf(member.guid) or compat().SplitName(sender)
	qs.got[account] = { name = name, norm = norm, ok = qs.norms[norm] == true, delay = clock() - qs.opened }
	if not qs.texts[norm] then qs.texts[norm] = msg.a end
	run.players[account] = true
	stats.answers = stats.answers + 1
	reply("ok")
	emit("QUIZ_CHANGED", run.z)
	return true
end

local function onQuestion(msg, sender, member)
	if not member.officer then return drop("authority") end             -- QUIZ-01
	local host = type(msg.z) == "string" and msg.z:match("^([^:]+):[1-9]%d*$")
	if host ~= member.guid then return drop("shape") end
	local t = now()
	if not (int(msg.i, 1, Quiz.QUESTIONS_MAX) and line(msg.q, Quiz.Q_MAX) and int(msg.s, Quiz.TIME[1], Quiz.TIME[2])
		and int(msg.at, t - Quiz.PAST, t + Quiz.FUTURE)) then
		return drop("shape")
	end
	local first = not current or current.z ~= msg.z                     -- QUIZ-04: a new run closes the old one
	if not first and msg.i <= current.i then return drop("old") end
	local left = msg.s - max(0, t - msg.at)
	if left <= 0 then return drop("late") end
	current = { z = msg.z, i = msg.i, q = msg.q, s = msg.s, ends = clock() + left, host = sender, hostGUID = member.guid,
		hostName = nameOf(member.guid) or compat().SplitName(sender) }
	if first and ns.Notify then
		ns.Notify:Post(Quiz.MODULE, "start", { key = msg.z, text = "QUIZ_NOTICE_START", args = { current.hostName },
			view = "quiz" })
	end
	emit("QUIZ_QUESTION", msg.z, msg.i)
	return true
end

local function onEnd(msg, member)
	if not member.officer then return drop("authority") end
	if not (current and current.z == msg.z and current.i == msg.i and current.hostGUID == member.guid) then
		return drop("question")
	end
	if not (int(msg.w, 0, Quiz.PLAYERS_MAX) and (msg.a == nil or line(msg.a, Quiz.ANSWER_MAX))
		and (msg.f == nil or line(msg.f, Quiz.NAME_MAX))) then
		return drop("shape")
	end
	current.ended = { a = msg.a, w = msg.w, f = msg.f }
	emit("QUIZ_CHANGED", msg.z)
	return true
end

local function onReceipt(msg, member)
	if not (current and current.z == msg.z and current.i == msg.i and current.hostGUID == member.guid) then
		return drop("question")
	end
	if msg.r ~= "ok" and msg.r ~= "late" and msg.r ~= "dup" then return drop("shape") end
	current.result = msg.r
	emit("QUIZ_CHANGED", msg.z)
	return true
end

function Quiz:Receive(msg, sender, dist)
	if not (ns.Community and ns.Community.Enabled()) then return false, "off" end
	if type(msg) ~= "table" or type(msg.z) ~= "string" or #msg.z > 64 then return drop("shape") end
	if demo() then return drop("off") end
	local member = ns.Store:Member(sender)
	if not member or type(member.guid) ~= "string" or member.guid == me() then return drop("member") end
	if msg.k == "a" then
		if dist ~= "WHISPER" then return drop("dist") end              -- QUIZ-02
		if not run then return drop("run") end
		return onAnswer(msg, sender, member)
	end
	if not Quiz.Enabled() then return drop("off") end
	if msg.k == "q" or msg.k == "e" then
		if dist ~= "GUILD" then return drop("dist") end
		if msg.k == "q" then return onQuestion(msg, sender, member) end
		return onEnd(msg, member)
	end
	if msg.k == "r" then
		if dist ~= "WHISPER" then return drop("dist") end
		return onReceipt(msg, member)
	end
	return drop("shape")
end

---------------------------------------------------------------------------------------------------------------------
-- The command, debug and wiring
---------------------------------------------------------------------------------------------------------------------
function Quiz.Command()
	if not ns.addon then return end
	if Quiz.Enabled() then ns.addon:OpenView("quiz") return end
	ns.addon:Print(L()["QUIZ_ERR_OFF"])
	ns.addon:OpenView("settings:community")
end

-- Counts only: never a name, a question or an answer (SPEC-09 §6).
function Quiz:DebugLines()
	local dropped = {}
	for why, n in pairs(stats.dropped) do dropped[#dropped + 1] = why .. " " .. n end
	sort(dropped)
	local b = book()
	return { ("Quizzes: %s; %d result(s), %d deck(s); asked %d, answers received %d, results written %d; dropped: %s"):format(
		Quiz.Enabled() and "on" or "off", store():Count(Quiz.SET), b and #b.decks or 0, stats.asked, stats.answers,
		stats.results, #dropped > 0 and concat(dropped, ", ") or "none") }
end

Quiz.stats = function() return stats end

function Quiz:Reset() newSession() end

if ns.Codec then
	ns.Codec:RegisterType("QUIZ", { k = "string", z = "string", i = "number" })
end

if ns.Notify then
	ns.Notify:Register(Quiz.MODULE, { label = "NOTICE_MODULE_QUIZ", order = 60, feature = "community",
		open = function() Quiz.Command() end,
		kinds = { { id = "start", level = "normal", off = "SET_NOTICE_QUIZ_START", group = "QUIZ_NOTICE_START_MANY" } } })
end

if ns.addon then
	ns.addon.Quiz = Quiz
	if ns.Bus then
		ns.Bus:On("NET_MESSAGE", function(msg, sender, dist)
			if type(msg) == "table" and msg.t == "QUIZ" then Quiz:Receive(msg, sender, dist) end
		end)
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == Quiz.SET and Quiz.Enabled() then emit("QUIZ_CHANGED") end
		end)
		ns.Bus:On("COMMUNITY_CHANGED", function()
			if not Quiz.Enabled() then
				current = nil
				if ns.Notify then ns.Notify:Drop(Quiz.MODULE) end
			end
			emit("QUIZ_CHANGED")
		end)
		ns.Bus:On("GUILD_CHANGED", function() Quiz:Reset() emit("QUIZ_CHANGED") end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if ns.Community and ns.Community.Enabled() and ns.addon.AddDebugSection then
				ns.addon:AddDebugSection("Quizzes", function() return Quiz:DebugLines() end)
			end
		end)
	end
end
