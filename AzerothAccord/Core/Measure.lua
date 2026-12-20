-- Measure: facts of the real client that the new sync engine rests on (M26.3, SPEC-29 §12.4). Lua 5.1.
--
-- Started only by hand with /accord measure, which the help does not list. Nothing here changes the guild's data or the
-- sync: the packets have a prefix of their own, that a client without a measure running does not even register.
--
--   listen           the partner's side, and the consent of a partner: for LISTEN seconds this client counts what it hears, by
--                    channel, and answers the pings. A member who listens while an officer measures `officer` shows whether
--                    OFFICER reaches members too (B-O).
--   guild, officer   the pace of the channel (B-W): a burst, then one try every quarter of a second for PACE seconds; the
--                    result codes, and how many own packets came back.
--   whisper          the same to a client that listens (it answers the question on GUILD, so nobody types a name).
--   bytes            which bytes survive a message, and the longest message (B-W, B-C).
--   clock            how far the server clock of a client that listens is from this one (B-G).
--   watch on | off   once a second, for at most WATCH_DAYS days and across logins: how long the client does not give each
--                    source of the guild (B-G). It only reads.
--   crypto           the signatures of Core/Ed25519.lua in the executor (B-V, B-S): the whole time of a check, of a signature,
--                    of a new key and of the check of a key, and the longest step between two pauses.
--   noise on | off   raw readings for the members' keys (B-K): at each of the next NOISE_LOGINS logins, the time between
--                    frames and between movements of the mouse, NOISE_READINGS of each. How much they really vary is worked
--                    out outside the game.
--   side on | off    both sync engines side by side (Data/SideBySide.lua, M31.3), in a development copy only; `side` alone compares now.
--   stop             ends what runs.
--
-- It does not start in a fight, in an instance, during a lockdown, without a guild or in demo mode, and it stops by itself
-- when one of these begins and at the end of its time. The results stay in AzerothAccordDiagDB.measures (Core/DiagLog.lua):
-- numbers only, never a name, and /accord debug shows them. The texts are in English, as the report is.
local ADDON_NAME, ns = ...
ns = ns or {}
local M = {}
ns.Measure, ns.modules = M, ns.modules or {}
ns.modules.Measure = M

local type, pairs, ipairs, tostring, tonumber = type, pairs, ipairs, tostring, tonumber
local floor, min, max, random = math.floor, math.min, math.max, math.random
local char, rep = string.char, string.rep

M.PREFIX = "AzAccordM"
M.PACKET = 255
M.LISTEN = 900          -- seconds a partner listens
M.BURST = 14            -- packets tried at once: more than the reserve of 10 that the client is said to keep
M.PACE = 60             -- seconds of the steady part
M.STEP = 0.25           -- seconds between two tries: at most 4 packets a second, about 1 KB
M.TAIL = 5              -- seconds for the last echoes
M.PINGS = 20
M.FIND = 6              -- seconds to find a client that listens
M.WATCH_DAYS = 14
M.RESULTS = 60          -- results kept
M.ROUNDS = 10           -- times each operation of `crypto` is timed
M.NOISE_LOGINS = 50
M.NOISE_READINGS = 400
M.BUCKETS = { 1, 5, 15, 60, 600 }   -- seconds: the lengths of the losses

local state = { run = nil, listening = nil, registered = false, watch = nil }
M.state = state

local function compat() return ns.Compat end
local function now() return compat().Now() end
local function say(text) if ns.addon then ns.addon:Print(text) end end
local function rounded(n, places) local m = 10 ^ (places or 0) return floor(n * m + 0.5) / m end

-- The saved results: { runs = { ... }, watch = { ... } }.
function M.DB()
	local db = ns.DiagLog.DB()
	if type(db.measures) ~= "table" then db.measures = {} end
	if type(db.measures.runs) ~= "table" then db.measures.runs = {} end
	return db.measures
end

local function keep(result)
	result.t = compat().ServerTime()
	local role = ns.Role and ns.Role:Get()
	result.role = role
	local runs = M.DB().runs
	runs[#runs + 1] = result
	while #runs > M.RESULTS do table.remove(runs, 1) end
	return result
end

---------------------------------------------------------------------------------------------------------------------
-- What is allowed, and the channel
---------------------------------------------------------------------------------------------------------------------
-- nil when a measure may run now, else why not.
function M.Blocked()
	local C = compat()
	if ns.Demo and ns.Demo:IsActive() then return "demo mode is on" end
	if C.InCombat() then return "you are in combat" end
	if C.InInstance() then return "you are in an instance" end
	if not (ns.Role and ns.Role:GuildKey()) or ns.Role:Unsure() then return "the guild is not known" end
	if C.Chat.InChatLockdown() then return "the client holds messages back" end
	return nil
end

local function register()
	if not state.registered then state.registered = C_ChatInfo.RegisterAddonMessagePrefix(M.PREFIX) ~= nil end
	return state.registered
end

-- One packet, past every queue: the code of the client is the thing to measure. Returns it as a number (0 = accepted).
local function send(text, dist, target)
	local ok, code = pcall(C_ChatInfo.SendAddonMessage, M.PREFIX, text, dist, target)
	if not ok then return -1 end
	if code == true or code == nil then return 0 end
	return tonumber(code) or -2
end

-- A packet of the whole length: "P|run|n|xxxx".
local function packet(run, n)
	local head = ("P|%s|%d|"):format(run, n)
	return head .. rep("x", M.PACKET - #M.PREFIX - #head)
end

local function newRun(kind)
	return { kind = kind, id = ("%06x"):format(random(0, 0xFFFFFF)), timers = {}, started = now() }
end

local function cancel(run)
	for _, t in ipairs(run.timers) do if t.Cancel then t:Cancel() end end
	run.timers = {}
end

local function every(run, seconds, fn)
	local t
	t = compat().NewTicker(seconds, function()
		if state.run ~= run then t:Cancel() return end
		local why = M.Blocked()
		if why then M.Stop(why) return end
		fn()
	end)
	run.timers[#run.timers + 1] = t
	return t
end

local function later(run, seconds, fn)
	run.timers[#run.timers + 1] = compat().NewTimer(seconds, function() if state.run == run then fn() end end)
end

-- Ends the run. `why`: it was cut; what it has is kept with the reason.
function M.Stop(why)
	local run = state.run
	if not run then return false end
	cancel(run)
	state.run = nil
	if why then
		say("measure " .. run.kind .. " stopped: " .. why .. ".")
		if run.result then run.result.cut = why keep(run.result) end
	end
	return true
end

local function finish(run, text)
	cancel(run)
	state.run = nil
	keep(run.result)
	say("measure " .. run.kind .. ": " .. text)
end

---------------------------------------------------------------------------------------------------------------------
-- The pace of a channel
---------------------------------------------------------------------------------------------------------------------
local function pace(run, dist, target)
	local r = { kind = "pace", dist = dist, burst = 0, steady = 0, tries = 0, codes = {}, echoes = 0, size = M.PACKET - #M.PREFIX }
	run.result, run.n = r, 0
	local function try()
		run.n = run.n + 1
		local code = send(packet(run.id, run.n), dist, target)
		r.tries = r.tries + 1
		r.codes[tostring(code)] = (r.codes[tostring(code)] or 0) + 1
		return code == 0
	end
	for _ = 1, M.BURST do if try() then r.burst = r.burst + 1 end end
	local start = now()
	local ticker
	ticker = every(run, M.STEP, function()
		if try() then r.steady = r.steady + 1 end
		if now() - start < M.PACE then return end
		ticker:Cancel()
		r.seconds = rounded(now() - start, 1)
		r.perSecond = rounded(r.steady / max(r.seconds, 1), 2)
		if dist == "WHISPER" then send("E|" .. run.id, dist, target) end   -- the partner says how many it heard
		later(run, M.TAIL, function()
			finish(run, ("%s: burst %d of %d, then %.2f packets a second for %.0f s, %d came back."):format(dist, r.burst, M.BURST,
				r.perSecond, r.seconds, r.echoes))
		end)
	end)
	say(("measuring %s for %d s. Stay out of fights."):format(dist, M.PACE + M.TAIL))
end

-- Asks on GUILD who listens and calls `fn(sender)` with the first that answers: its name in the game's own spelling.
local function partner(run, fn)
	run.found = function(sender)
		run.found = nil
		fn(sender)
	end
	send("?|" .. run.id, "GUILD")
	later(run, M.FIND, function()
		if run.found then M.Stop("nobody in the guild listens (the other player types /accord measure listen first)") end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Bytes and length
---------------------------------------------------------------------------------------------------------------------
-- The own packet comes back on GUILD: each carries eight bytes to try between two marks.
local function bytes(run)
	local r = { kind = "bytes", sent = 0, refused = {}, changed = {}, lost = {}, longest = 0 }
	run.result, run.wait = r, {}
	local next8, queue = 1, {}
	for len = M.PACKET + 1, M.PACKET - #M.PREFIX, -1 do queue[#queue + 1] = { len = len } end
	while next8 <= 255 do
		local list = {}
		for b = next8, min(next8 + 7, 255) do list[#list + 1] = b end
		queue[#queue + 1] = { list = list }
		next8 = next8 + 8
	end
	local n = 0
	every(run, 1.2, function()   -- slower than one a second: the reserve stays full
		local item = table.remove(queue, 1)
		if not item then
			if run.ending then return end
			run.ending = true
			later(run, M.TAIL, function()
				for _, e in pairs(run.wait) do
					if e.list and #e.list > 1 then
						for _, b in ipairs(e.list) do queue[#queue + 1] = { list = { b } } end   -- lost together: one by one
					elseif e.list then r.lost[#r.lost + 1] = e.list[1] end
				end
				run.wait = {}
				if #queue > 0 then run.ending = nil return end
				table.sort(r.lost) table.sort(r.changed) table.sort(r.refused)
				finish(run, ("longest message %d (with the prefix %d); bytes refused %d, lost %d, changed %d of 255."):format(r.longest,
					r.longest + #M.PREFIX, #r.refused, #r.lost, #r.changed))
			end)
			return
		end
		n = n + 1
		local text
		if item.len then
			local head = ("B|%s|%d|"):format(run.id, n)
			text = head .. rep("x", item.len - #head)
		else
			local raw = {}
			for i, b in ipairs(item.list) do raw[i] = char(b) end
			item.raw = table.concat(raw)
			text = ("B|%s|%d|<%s>"):format(run.id, n, item.raw)
		end
		item.text = text
		local code = send(text, "GUILD")
		r.sent = r.sent + 1
		if code == 0 then run.wait[n] = item
		elseif item.list then
			if #item.list > 1 then for _, b in ipairs(item.list) do queue[#queue + 1] = { list = { b } } end
			else r.refused[#r.refused + 1] = item.list[1] end
		end
	end)
	say("measuring the bytes a message may carry: about a minute, longer if some are lost.")
end

local function bytesBack(run, n, text)
	local item = run.wait and run.wait[n]
	if not item then return end
	run.wait[n] = nil
	local r = run.result
	if item.len then
		if text == item.text then r.longest = max(r.longest, #text) end
	elseif text ~= item.text then
		if #item.list == 1 then r.changed[#r.changed + 1] = item.list[1]
		else run.wait[-n] = item end   -- one of them: tried one by one at the end, as the lost ones
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The clock of another client
---------------------------------------------------------------------------------------------------------------------
-- The server time is in whole seconds on both sides. With S0 read when the ping leaves and S1 when the answer T comes,
-- the other clock is ahead by more than T - S1 - 1 and less than T - S0 + 1: twenty pings narrow the two ends.
local function clock(run, target)
	local r = { kind = "clock", pings = 0, answers = 0, low = -1e9, high = 1e9, rtts = {} }
	run.result, run.sentAt = r, {}
	local ticker
	ticker = every(run, 1.07, function()   -- not a whole second: the pings fall at every point of it
		if r.pings < M.PINGS then
			r.pings = r.pings + 1
			run.sentAt[r.pings] = { now(), compat().ServerTime() }
			send(("C|%s|%d"):format(run.id, r.pings), "WHISPER", target)
			return
		end
		ticker:Cancel()
		later(run, M.TAIL, function()
			local rtts = r.rtts
			table.sort(rtts)
			r.rtts = nil
			if r.answers > 0 then r.rttMedian, r.rttMax = rtts[floor((#rtts + 1) / 2)], rtts[#rtts] else r.low, r.high = nil, nil end
			finish(run, r.answers > 0 and ("the other clock is ahead by %d to %d s; %d of %d answers, %.2f s there and back."):format(
				r.low, r.high, r.answers, r.pings, r.rttMedian) or "no answer.")
		end)
	end)
	say("measuring the clock of the other client: half a minute.")
end

local function clockBack(run, n, theirs)
	local at = run.sentAt and run.sentAt[n]
	if not at or not theirs then return end
	run.sentAt[n] = nil
	local r = run.result
	r.answers = r.answers + 1
	r.rtts[#r.rtts + 1] = rounded(now() - at[1], 3)
	r.low = max(r.low, theirs - compat().ServerTime() - 1)
	r.high = min(r.high, theirs - at[2] + 1)
end

---------------------------------------------------------------------------------------------------------------------
-- The signatures (Core/Ed25519.lua)
---------------------------------------------------------------------------------------------------------------------
local function crypto(run)
	local Ed, clock = ns.Ed25519, function() return compat().Millis() end
	local r = { kind = "crypto", ops = {}, first = nil, wrong = 0, generated = Ed.generated == true }
	run.result = r
	local seed, text = rep("accord measure! ", 2), rep("list ", 40)   -- a key of everybody's: it signs nothing but this
	local pk, sig
	local OPS = {
		{ "key", function(pause) pk = Ed.PublicKey(seed, pause) return pk ~= nil end },
		{ "sign", function(pause) sig = Ed.Sign(text, seed, pk, pause) return sig ~= nil end },
		{ "check", function(pause) return Ed.Verify(sig, text, pk, pause) end },
		{ "check of a key", function(pause) return Ed.CheckKey(pk, pause) end },
	}
	every(run, 1, function() end)   -- a fight or an instance ends it
	ns.Executor:Run("check", "measure crypto", function(yield)
		for round = 1, M.ROUNDS do
			for _, op in ipairs(OPS) do
				if state.run ~= run then return end
				local total, worst, at = 0, 0, clock()
				local function lap()
					local ms = clock() - at
					total, worst = total + ms, max(worst, ms)
				end
				local ok = op[2](function()
					lap()
					yield()
					at = clock()
				end)
				lap()
				if not ok then r.wrong = r.wrong + 1 end
				if round == 1 and op[1] == "key" then r.first = rounded(total, 2)   -- it also makes the table of the base point
				else
					local o = r.ops[op[1]]
					if not o then o = { n = 0, ms = 0, worst = 0, step = 0 } r.ops[op[1]] = o end
					o.n, o.ms, o.worst, o.step = o.n + 1, o.ms + total, max(o.worst, total), max(o.step, worst)
				end
				yield()
			end
		end
		for _, o in pairs(r.ops) do o.ms, o.worst, o.step = rounded(o.ms / o.n, 2), rounded(o.worst, 2), rounded(o.step, 2) end
		finish(run, ("one check %.2f ms, longest step %.2f ms; one signature %.2f ms; %d wrong."):format(r.ops.check.ms, r.ops.check.step,
			r.ops.sign.ms, r.wrong))
	end)
	say("measuring the signatures, a little in each frame: some seconds.")
end

---------------------------------------------------------------------------------------------------------------------
-- The noise for the members' keys
---------------------------------------------------------------------------------------------------------------------
-- The readings of this login: whole microseconds between two frames, and between two movements of the mouse.
local function startNoise()
	local saved = M.DB().noise
	if type(saved) ~= "table" or saved.on ~= true or state.noise then return false end
	if type(saved.logins) ~= "table" then saved.logins = {} end
	if #saved.logins >= M.NOISE_LOGINS then saved.on = false return false end
	local C = compat()
	local frames, moves = {}, {}
	local n = { frames = frames, moves = moves }
	state.noise = n
	local last, moved, x0, y0 = C.Millis(), nil, nil, nil
	n.ticker = C.NewTicker(0, function()
		if state.noise ~= n then return end
		local t = C.Millis()
		if #frames < M.NOISE_READINGS then frames[#frames + 1] = floor((t - last) * 1000) end
		last = t
		if type(GetCursorPosition) == "function" and #moves < M.NOISE_READINGS then
			local x, y = GetCursorPosition()
			if x ~= x0 or y ~= y0 then
				if moved then moves[#moves + 1] = floor((t - moved) * 1000) end
				moved, x0, y0 = t, x, y
			end
		end
		if #frames >= M.NOISE_READINGS and #moves >= M.NOISE_READINGS then M.StopNoise() end
	end)
	return true
end
M.StartNoise = startNoise

-- Keeps what this login gave (at the end of the readings, or at logout).
function M.StopNoise()
	local n = state.noise
	if not n then return false end
	if n.ticker then n.ticker:Cancel() end
	state.noise = nil
	local logins = M.DB().noise.logins
	logins[#logins + 1] = { f = table.concat(n.frames, ","), m = table.concat(n.moves, ",") }
	return true
end

function M.Noise(on)
	if on then
		M.DB().noise = { on = true, logins = {} }
		state.noise = nil
		startNoise()
		return say(("reading the noise of the clock at the next %d logins. /accord measure noise off ends it."):format(M.NOISE_LOGINS))
	end
	M.StopNoise()
	if type(M.DB().noise) == "table" then M.DB().noise.on = false end
	say("the noise is not read any more; the readings stay on disk.")
end

---------------------------------------------------------------------------------------------------------------------
-- The partner's side
---------------------------------------------------------------------------------------------------------------------
function M.Listen()
	local why = M.Blocked()
	if why then return say("cannot listen now: " .. why .. ".") end
	if not register() then return say("the client gives no addon prefix.") end
	M.StopListening()
	local l = { heard = {}, runs = {} }
	state.listening = l
	l.timer = compat().NewTimer(M.LISTEN, function() if state.listening == l then M.StopListening() end end)
	say(("listening for %d minutes: the other player can start now. /accord measure stop ends it."):format(M.LISTEN / 60))
end

function M.StopListening()
	local l = state.listening
	if not l then return false end
	if l.timer and l.timer.Cancel then l.timer:Cancel() end
	state.listening = nil
	local r = keep({ kind = "listen", GUILD = l.heard.GUILD or 0, OFFICER = l.heard.OFFICER or 0, WHISPER = l.heard.WHISPER or 0 })
	say(("listened as %s: packets heard on GUILD %d, OFFICER %d, by whisper %d."):format(tostring(r.role), r.GUILD, r.OFFICER, r.WHISPER))
	return true
end

function M.OnMessage(prefix, text, dist, sender)
	local secret = compat().IsSecret
	if secret and (secret(prefix) or secret(text) or secret(dist) or secret(sender)) then return end   -- never compared (secret values)
	if prefix ~= M.PREFIX or type(text) ~= "string" then return end
	local kind, id, rest = text:match("^(.)|(%x+)|?(.*)$")
	if not kind then return end
	local run, l = state.run, state.listening
	local mine = run ~= nil and run.id == id
	if mine then
		if kind == "P" then run.result.echoes = run.result.echoes + 1
		elseif kind == "B" then bytesBack(run, tonumber(rest:match("^(%d+)|")), text)
		elseif kind == "L" and run.found then run.found(sender)
		elseif kind == "D" then
			local n, theirs = rest:match("^(%d+)|(%d+)$")
			clockBack(run, tonumber(n), tonumber(theirs))
		elseif kind == "H" then run.result.echoes = tonumber(rest) or 0 end
		return
	end
	if not l or M.Blocked() then return end
	if kind == "?" then send("L|" .. id, "WHISPER", sender)
	elseif kind == "P" then
		l.heard[dist] = (l.heard[dist] or 0) + 1
		l.runs[id] = (l.runs[id] or 0) + 1
	elseif kind == "E" then send(("H|%s|%d"):format(id, l.runs[id] or 0), "WHISPER", sender)
	elseif kind == "C" then send(("D|%s|%s|%d"):format(id, rest, compat().ServerTime()), "WHISPER", sender) end
end

---------------------------------------------------------------------------------------------------------------------
-- The sources of the guild, once a second
---------------------------------------------------------------------------------------------------------------------
-- What the client gives now: source -> true, or false when it does not.
function M.Sources()
	local G = compat().Guild
	local _, _, rank = G.PlayerRank()
	local count = tonumber((G.RosterCount())) or 0
	local seen = state.watch and state.watch.most or 0
	local rankIsOfficer = rank and G.RankIsOfficer(rank)
	return {
		guild = G.InGuild() == true, name = G.GuildName() ~= nil, club = G.ClubId() ~= nil, roster = count > 0,
		partial = not (count > 0 and count < seen * 0.9),   -- the roster lost more than a tenth of its members
		rank = rank ~= nil, flags = rank ~= nil and G.RankTold(rank),
		officer = not (rankIsOfficer and not G.IsOfficer()),   -- the rank is an officer's and the client says no
	}, count
end

local function bucket(seconds)
	for i, limit in ipairs(M.BUCKETS) do if seconds < limit then return i end end
	return #M.BUCKETS + 1
end

-- One look. A source counts as lost from the first look without it, after it was there once; a fight or an instance
-- closes what is open without counting it.
function M.Look()
	local w = state.watch
	if not w then return end
	local saved, C, t = w.saved, compat(), now()
	if C.ServerTime() >= saved.till then return M.Watch(false) end
	if C.InCombat() or C.InInstance() or (ns.Demo and ns.Demo:IsActive()) then w.lost = {} return end
	local sources, count = M.Sources()
	w.most = max(w.most or 0, count)
	saved.looks = (saved.looks or 0) + 1
	for name, there in pairs(sources) do
		local s = saved.sources[name]
		if type(s) ~= "table" then s = { n = 0, total = 0, longest = 0, by = {} } saved.sources[name] = s end
		if there then
			if not w.had[name] then
				w.had[name] = true
				s.first = max(s.first or 0, rounded(t - w.started, 1))   -- the slowest first answer after a login
			end
			local since = w.lost[name]
			if since then
				local lasted = t - since
				w.lost[name] = nil
				s.n, s.total, s.longest = s.n + 1, rounded(s.total + lasted, 1), max(s.longest, rounded(lasted, 1))
				local b = bucket(lasted)
				s.by[b] = (s.by[b] or 0) + 1
				if w.world and since - w.world < 15 then s.afterLoading = (s.afterLoading or 0) + 1 end
			end
		elseif w.had[name] and not w.lost[name] then
			w.lost[name] = t
		end
	end
end

local function startWatch()
	local saved = M.DB().watch
	if type(saved) ~= "table" or type(saved.till) ~= "number" or compat().ServerTime() >= saved.till then return false end
	if type(saved.sources) ~= "table" then saved.sources = {} end
	if state.watch then return true end
	saved.logins = (saved.logins or 0) + 1
	local w = { saved = saved, started = now(), had = {}, lost = {} }
	state.watch = w
	w.ticker = compat().NewTicker(1, function() if state.watch == w then M.Look() end end)
	return true
end
M.StartWatch = startWatch

function M.Watch(on)
	if on then
		M.DB().watch = { from = compat().ServerTime(), till = compat().ServerTime() + M.WATCH_DAYS * 86400, sources = {}, looks = 0 }
		if state.watch and state.watch.ticker then state.watch.ticker:Cancel() end
		state.watch = nil
		startWatch()
		return say(("watching the guild's sources for %d days, across logins. /accord measure watch off ends it."):format(M.WATCH_DAYS))
	end
	local w = state.watch
	if w then
		if w.ticker then w.ticker:Cancel() end
		state.watch = nil
	end
	local saved = M.DB().watch
	if type(saved) == "table" then saved.till = 0 end
	say("the guild's sources are not watched any more; the figures stay in the report.")
end

---------------------------------------------------------------------------------------------------------------------
-- The command and the report
---------------------------------------------------------------------------------------------------------------------
M.KINDS = {
	guild = function(run) pace(run, "GUILD") end,
	officer = function(run) pace(run, "OFFICER") end,
	whisper = function(run) partner(run, function(sender) pace(run, "WHISPER", sender) end) end,
	clock = function(run) partner(run, function(sender) clock(run, sender) end) end,
	bytes = bytes,
	crypto = crypto,
}

M.HELP = "/accord measure listen | guild | officer | whisper | bytes | clock | crypto | watch on | watch off | noise on | noise off | side on | side off | side | stop. The steps are in docs/checklists/M26.md and M31-side-by-side.md of the repository."

function M.Command(input)
	local word, arg = (input or ""):lower():match("^%s*%S+%s+(%S+)%s*(%S*)")
	if word == "stop" then
		local a, b = M.Stop("you asked"), M.StopListening()
		if not a and not b then say("no measure is running.") end
		return
	end
	if word == "listen" then return M.Listen() end
	if word == "noise" and (arg == "on" or arg == "off") then return M.Noise(arg == "on") end
	if word == "watch" and (arg == "on" or arg == "off") then return M.Watch(arg == "on") end
	if word == "side" and ns.SideBySide then return ns.SideBySide.Command(arg) end
	local start = word and M.KINDS[word]
	if not start then return say(M.HELP) end
	if state.run then return say("measure " .. state.run.kind .. " is still running: /accord measure stop ends it.") end
	local why = M.Blocked()
	if why then return say("cannot measure now: " .. why .. ".") end
	if word == "officer" and not ns.Role:IsOfficer() then return say("only an officer writes on that channel.") end
	if not register() then return say("the client gives no addon prefix.") end
	local run = newRun(word)
	state.run = run
	start(run)
end

local function list(t) return #t > 0 and table.concat(t, " ") or "none" end

local function line(r)
	local head = ("  %s%s as %s%s: "):format(r.kind, r.dist and " " .. r.dist or "", tostring(r.role), r.cut and " (cut: " .. r.cut .. ")" or "")
	if r.kind == "pace" then
		local codes = {}
		for code, n in pairs(r.codes or {}) do codes[#codes + 1] = code .. "=" .. n end
		table.sort(codes)
		return head .. ("burst %d, %s packets a second over %s s, %d tries, codes %s, %d of %d came back or were heard"):format(r.burst,
			tostring(r.perSecond), tostring(r.seconds), r.tries, table.concat(codes, " "), r.echoes, r.burst + r.steady)
	elseif r.kind == "bytes" then
		return head .. ("longest %d, refused %s, lost %s, changed %s"):format(r.longest, list(r.refused), list(r.lost), list(r.changed))
	elseif r.kind == "clock" then
		return head .. ("ahead by %s to %s s, %d of %d answers, there and back %s s (worst %s)"):format(tostring(r.low), tostring(r.high),
			r.answers, r.pings, tostring(r.rttMedian), tostring(r.rttMax))
	elseif r.kind == "crypto" then
		local ops = {}
		for name, o in pairs(r.ops or {}) do
			ops[#ops + 1] = ("%s %s ms (worst %s, longest step %s)"):format(name, tostring(o.ms), tostring(o.worst), tostring(o.step))
		end
		table.sort(ops)
		return head .. table.concat(ops, "; ") .. ("; the first %s ms, %d wrong, generated arithmetic %s"):format(tostring(r.first), r.wrong,
			r.generated and "yes" or "no")
	elseif r.kind == "listen" then
		return head .. ("heard on GUILD %d, OFFICER %d, by whisper %d"):format(r.GUILD, r.OFFICER, r.WHISPER)
	end
	return head .. "?"
end

function M.DebugLines()
	local db = M.DB()
	local out = { ("Measures (M26.3): %d result(s)%s%s"):format(#db.runs, state.run and ", running " .. state.run.kind or "",
		state.listening and ", listening" or "") }
	for i = max(1, #db.runs - 19), #db.runs do out[#out + 1] = line(db.runs[i]) end
	if type(db.noise) == "table" and type(db.noise.logins) == "table" then
		out[#out + 1] = ("  noise for the keys: %d login(s) of %d read%s"):format(#db.noise.logins, M.NOISE_LOGINS,
			db.noise.on and ", reading" or "")
	end
	local w = db.watch
	if type(w) == "table" and type(w.sources) == "table" then
		out[#out + 1] = ("  the guild's sources: %s, %d look(s) in %d login(s); losses under 1, 5, 15, 60, 600 s and longer"):format(
			state.watch and "watching" or "off", w.looks or 0, w.logins or 0)
		local names = {}
		for name in pairs(w.sources) do names[#names + 1] = name end
		table.sort(names)
		for _, name in ipairs(names) do
			local s, by = w.sources[name], {}
			for i = 1, #M.BUCKETS + 1 do by[i] = s.by[i] or 0 end
			out[#out + 1] = ("    %s: lost %d time(s), %s s in all, longest %s s (%s), %d after a loading screen; first seen after %s s at most"):format(
				name, s.n, tostring(s.total), tostring(s.longest), table.concat(by, " "), s.afterLoading or 0, tostring(s.first or "?"))
		end
	end
	return out
end

if ns.addon then
	ns.addon.Measure = M
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Measures", function() return M.DebugLines() end) end
	if ns.OnEnable then   -- the diagnostics file is not there in the simulator's lean clients (Tests/sim/sim.lua)
		ns.OnEnable(function() if ns.DiagLog then startWatch() startNoise() end end)
	end
	if ns.EmbedEvents then
		ns.EmbedEvents(M)
		M:RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, text, dist, sender)
			local secret = compat().IsSecret
			if not (secret and secret(prefix)) and prefix == M.PREFIX then M.OnMessage(prefix, text, dist, sender) end
		end)
		M:RegisterEvent("PLAYER_LOGOUT", function() M.StopNoise() end)
		M:RegisterEvent("PLAYER_ENTERING_WORLD", function() if state.watch then state.watch.world = now() end end)
	end
end
