-- AH.Lane (Data/AuctionHouse/Lane.lua): the boards of the auction houses, from who holds one to who asks for it (M35.5; SPEC-32 §7.5,
-- §10.2, §10.3, ENG-N12 of SPEC-29 §5.3, ADR 0055, requirements AH-06, AH-09, AH-10, AH-13). Lua 5.1.
--
-- The engine carries only the claim of a scan (AH.Share): who, when, and the fingerprint of the board. The board itself goes beside the
-- engine, on an addon prefix of its own that the game counts apart, and only when a member presses *Get it*. Nothing here is a line of
-- the engine or of Net/Transport.lua: of them it asks only whether something may be sent now and how a name is spelled for a whisper.
--
-- The messages (one packet each; `mark` = the first MARK characters of the claim's fingerprint, numbers in base 36):
--   W <house letter> <mark> [lacks]   GUILD     I want this board; `lacks`: only these parts of it (6 parts a character of base 64)
--   C <mark> <rank 2> <time 2>        GUILD     I send it to everybody who asked, and I am done in time x 2 seconds
--   P <mark> <number 2> <part>        both      a part of at most PART bytes: with the prefix 255 bytes in all, the most the client takes
--   Q <mark>                          WHISPER   I do not want it any more
--
-- Who asks (one board at a time): W; a C says how long it may take; the parts come in any order. When nothing came for IDLE seconds after
-- the time that was said, the parts that lack are asked for again, at most ASKS - 1 times and never within ASK_GAP seconds. All of it is
-- given up WINDOW seconds after the first W, so no part is kept longer. When all are here AH.Share.Check looks at the whole
-- (length, fingerprint of the signed claim, every field): it is kept whole or dropped whole. What nobody asked for is never kept.
--
-- Who holds the newest board of the house (whoever fetched it, or its scanner) answers a W after a random moment, unless another C was
-- heard before: later when somebody is known to be sending it, when this player sent it to the same member already (then it is
-- another holder's turn) or is sending another one. Two C at once: the higher rank sends, and who has begun is above everybody. With
-- MANY members waiting or more the parts go once on GUILD instead of to each by whisper.
--
-- ENG-N12: a holder sends one board at a time, a packet every GAP[dist] seconds, HOUR_BYTES an hour with everything counted (kept over a
-- /reload, AH.LaneLog); nothing leaves in an instance, a battleground or a fight. An instance ends what is being sent; a fight
-- holds it, for HOLD seconds at most.
--
--   Lane:Get(house) -> true | false, why [, seconds]     *Get it*. why: "off", "none" (no claim), "have", "busy" (one at a time),
--                                          "instance", "fight", "held" (the client sends nothing now), "wait" (asked less than ASK_GAP
--                                          seconds ago: how many are left)
--   Lane:Cancel() -> true | false          the player does not want it any more
--   Lane:StopServing() -> true | false     nothing more is sent, and the boards that were being sent or asked for are not answered
--                                          for WINDOW seconds (the Cancel of the popup)
--   Lane:Served() -> how many members got a whole board from this player in this session
--   Lane:State() -> { phase, why, house, by, name, from, got, total, bytes, since, left }      the last fetch of this session, for the popup
--       phase: nil (none), "asking", "receiving" (got of total parts, from whom, left = seconds as the holder said), "checking", "saved",
--              "damaged" (why = the check that failed), "nobody", "incomplete", "stopped" (an instance), "old" (a newer claim came),
--              "cancelled", "failed" (why). Also `at`: the time of the scan
--   Lane:Serving() -> { house, to, names, guild, sent, done, total, left, waiting } | nil     what this player is sending now:
--                                          `done` of `total` parts of what is asked
--   Lane.Parts(bytes) -> packets of a board; Lane.Holds(house) -> the board of the newest claim is on this computer
-- Bus: AH_LANE() when one of the two states changed.
-- Switch `auctionhouse` off: the prefix is not registered and no event is listened to: nothing is sent, accepted or kept.
local ADDON_NAME, ns = ...
ns = ns or {}
local AH = ns.AH
local Share = AH.Share
local Lane = {}
AH.Lane = Lane

local type, pairs, ipairs, tonumber, tostring, floor, ceil, max = type, pairs, ipairs, tonumber, tostring, math.floor, math.ceil, math.max
local sub, byte, match, concat, sort, tremove = string.sub, string.byte, string.match, table.concat, table.sort, table.remove

Lane.PREFIX = "AzAcAH"
Lane.MARK = 6
Lane.PART = 240               -- with the 9 bytes before it and the prefix: 255
Lane.GAP = { WHISPER = 0.5, GUILD = 1 }      -- seconds between two packets (ENG-N12; the game lets one a second out on GUILD, ENG-V2)
Lane.HOUR_BYTES = 150000      -- ENG-N12, prefix and headers counted
Lane.MANY = 3                 -- members waiting for a board: from here it is said once on GUILD
Lane.HOLD = 60                -- seconds a fight may hold what is being sent
Lane.AGAIN = 2                -- seconds after the client let nothing out
Lane.ANSWER = { 0.5, 4 }      -- a holder answers after a random moment between these
Lane.LATER = { sending = 8, sent = 4, busy = 4 }     -- and later than the others when ...
Lane.SETTLE = 1.5             -- between the C and the first part: another C may still come
Lane.SAY = 3                  -- seconds between two C of a board
Lane.TOP = 1295               -- the rank of who has begun
Lane.ASK_GAP = 60             -- one W of a house a minute
Lane.ASKS = 4                 -- the first W and three more
Lane.SILENT = 25              -- nobody answered so long after a W
Lane.IDLE = 15                -- nothing came for so long
Lane.SPREAD = 8               -- and a random moment more: many who lack a part of the same broadcast do not ask at once
Lane.WINDOW = 600             -- a fetch, and every part of it, ends so long after its first W
Lane.LOOK = 1                 -- seconds between two looks at a fetch

local LETTER, HOUSE = {}, {}
for _, house in ipairs(AH.HOUSES) do LETTER[house] = sub(house, 1, 1) HOUSE[sub(house, 1, 1)] = house end
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, 64 do VALUE[byte(ALPHABET, i)] = i - 1 end

local state
local function reset()
	for _, timer in pairs(state and state.timers or {}) do timer:Cancel() end
	state = {
		timers = {}, jobs = {},           -- the boards to send: { mark, house, text, total, askers, order, count, rank, startAt, ... }, the first one is being sent
		answers = {},                     -- mark -> { house, askers }: asked for, not answered yet
		heard = {},                       -- mark -> until when somebody else said that they send it
		served = {}, wanted = {},         -- "mark guid" -> true: sent to them already; -> when they asked
		checked = {},                     -- mark -> true: the text on this computer is the claim's (looked at once a session)
		asked = {},                       -- house -> when this player asked for it
		fetch = nil, last = nil, sentAt = {},
		stopped = {},                     -- mark -> until when the player does not want to send it
		stats = { asked = 0, saved = 0, served = 0, sent = 0, bytes = 0, dropped = {} },
	}
end
reset()

local function store() return ns.Store end
local function compat() return ns.Compat end
local function now() return compat().Now() end
local function me() return compat().Player.GUID() end
local function changed() if ns.Bus then ns.Bus:Emit("AH_LANE") end end
local function drop(why) state.stats.dropped[why] = (state.stats.dropped[why] or 0) + 1 end
local function between(range) return range[1] + (range[2] - range[1]) * math.random() end

local function schedule(key, seconds, fn)
	if state.timers[key] then state.timers[key]:Cancel() end
	local mine = state
	state.timers[key] = compat().NewTimer(seconds, function()
		if state ~= mine then return end
		state.timers[key] = nil
		fn()
	end)
end
local function unschedule(key)
	if state.timers[key] then state.timers[key]:Cancel() state.timers[key] = nil end
end

---------------------------------------------------------------------------------------------------------------------
-- The wire and its limits
---------------------------------------------------------------------------------------------------------------------
-- Why nothing may be sent now, or nil: ENG-N12 and the rules of silence of the other messages (SPEC-02 §4.8, §5). A battleground is an
-- instance; the pause after a fight counts as the fight.
local function silent()
	local C, T = compat(), ns.Transport
	if (C.InInstance()) then return "instance" end
	if C.InCombat() or (ns.Sync ~= nil and ns.Sync:Holding()) then return "fight" end
	if T.Blocked() or T.BossSilence() then return "held" end
	return nil
end

-- What was sent in the last hour, in whole minutes: never less than the truth. Without a table to write in, nothing may be sent.
local function minute() return floor(compat().ServerTime() / 60) end
local function used()
	local log, t, sum = AH.LaneLog(), minute(), 0
	if not log then return Lane.HOUR_BYTES end
	for m, bytes in pairs(log) do
		if type(m) ~= "number" or type(bytes) ~= "number" or m > t or t - m > 60 then log[m] = nil else sum = sum + max(0, bytes) end
	end
	return sum
end

-- true, or false and why: "offline" (this member cannot be reached), "budget", or "wait" (later). The simulator replaces Lane.wire.
function Lane.wire(text, dist, target)
	if dist == "WHISPER" then
		target = ns.Transport.Whispering(target)
		if not target then return false, "offline" end
	end
	local ok, code = pcall(C_ChatInfo.SendAddonMessage, Lane.PREFIX, text, dist, target)
	if ok and (code == nil or code == true or code == 0) then return true end
	return false, ok and code == ns.Engine.Wire.OFFLINE and "offline" or "wait"
end

local function send(text, dist, target)
	if silent() then return false, "wait" end
	local size = #Lane.PREFIX + #text
	if used() + size > Lane.HOUR_BYTES then return false, "budget" end
	local ok, why = Lane.wire(text, dist, target)
	if not ok then return false, why end
	local log, m = AH.LaneLog(), minute()
	log[m] = (log[m] or 0) + size
	state.stats.sent, state.stats.bytes = state.stats.sent + 1, state.stats.bytes + size
	return true
end

function Lane.Parts(bytes) return ceil(bytes / Lane.PART) end

local function two(n)
	local text = AH.B36(n)
	return #text == 1 and "0" .. text or text
end

-- The parts that a table does not have, six in a character.
local function pack(have, total)
	local out = {}
	for from = 1, total, 6 do
		local v = 0
		for i = from, from + 5 do v = v * 2 + ((i <= total and not have[i]) and 1 or 0) end
		out[#out + 1] = sub(ALPHABET, v + 1, v + 1)
	end
	return concat(out)
end
-- The set and how many, or nil when it is not one of `total` parts. An empty text: all of them.
local function unpack6(text, total)
	local need, n = {}, 0
	if text == "" then
		for i = 1, total do need[i] = true end
		return need, total
	end
	if #text ~= ceil(total / 6) then return nil end
	for at = 1, #text do
		local v = VALUE[byte(text, at)]
		for i = at * 6, at * 6 - 5, -1 do
			if v % 2 == 1 then
				if i > total then return nil end
				need[i], n = true, n + 1
			end
			v = floor(v / 2)
		end
	end
	return need, n
end

---------------------------------------------------------------------------------------------------------------------
-- Who sends
---------------------------------------------------------------------------------------------------------------------
-- The board of the newest claim of a house, when this computer has it: the saved scan and the claim. An older one is not sent: who
-- gets it would drop it.
local function holding(house, mark)
	local claim = Share:Newest(house)
	if not claim or mark and sub(claim.hash, 1, Lane.MARK) ~= mark then return nil end
	local scan = AH.Get(Share.Realm(), house, "guild")
	if not scan or scan.hash ~= claim.hash then return nil end
	return scan, claim
end
function Lane.Holds(house) return Share.Here() and holding(house) ~= nil end

local function markOf(hash) return sub(hash, 1, Lane.MARK) end
local function payload(scan) return Share.Payload(scan.blob, scan.cut or 0) end

local function jobOf(mark)
	for i, job in ipairs(state.jobs) do if job.mark == mark then return job, i end end
end

local function endJob(job, why)
	local _, i = jobOf(job.mark)
	if not i then return end
	tremove(state.jobs, i)
	unschedule("say " .. job.mark)
	if why then drop(why) end
	changed()
end

local function leave(job, guid)
	local asker = job.askers[guid]
	if not asker then return end
	for k in pairs(asker.need) do job.count[k] = job.count[k] - 1 end
	job.askers[guid] = nil
	for i, g in ipairs(job.order) do if g == guid then tremove(job.order, i) break end end
end

local function join(job, guid, name, need, left)
	leave(job, guid)
	job.askers[guid] = { name = name, need = need, left = left }
	job.order[#job.order + 1] = guid
	for k in pairs(need) do job.count[k] = (job.count[k] or 0) + 1 end
end

-- With MANY waiting on GUILD, with one by whisper (twice as fast); with two it stays as it is.
local function modeOf(job)
	local n = #job.order
	if n >= Lane.MANY then return "GUILD" elseif n <= 1 then return "WHISPER" end
	return job.mode
end

-- Seconds until a board and those before it have left.
local function lasts(job)
	local seconds = 0
	for _, j in ipairs(state.jobs) do
		if modeOf(j) == "GUILD" then
			for k = 1, j.total do if (j.count[k] or 0) > 0 then seconds = seconds + Lane.GAP.GUILD end end
		else
			for _, asker in pairs(j.askers) do seconds = seconds + asker.left * Lane.GAP.WHISPER end
		end
		if j == job then break end
	end
	return seconds + max(0, job.startAt - now())
end

local function rankOf(job)
	if job.heldAt then return -1 end          -- a fight holds it: anybody else is better
	return job.begun and Lane.TOP or job.rank
end

-- Seconds until the next C or part may go on GUILD: together one a second.
local function tillGuild(t) return Lane.GAP.GUILD - (t - (state.sentAt.guild or -1)) end

-- The C of a board: at once the first time, then every SAY seconds at most, whoever asks meanwhile.
local function say(job)
	if state.timers["say " .. job.mark] then return end
	local function go()
		if jobOf(job.mark) ~= job or rankOf(job) < 0 then return end
		local t = now()
		if tillGuild(t) > 0.05 then return schedule("say " .. job.mark, tillGuild(t), go) end
		job.saidAt = t
		if send("C" .. job.mark .. two(rankOf(job)) .. two(math.min(Lane.TOP, ceil(lasts(job) / 2))), "GUILD") then state.sentAt.guild = t end
	end
	local wait = job.saidAt and job.saidAt + Lane.SAY - now() or 0
	if wait <= 0 then go() else schedule("say " .. job.mark, wait, go) end
end

local step
local function again(seconds) schedule("serve", seconds or Lane.GAP.WHISPER, step) end

local function done(job)
	state.stats.served = state.stats.served + job.served
	endJob(job)
end

local function finished(job, guid)
	state.served[job.mark .. guid] = true
	job.served = job.served + 1
	leave(job, guid)
end

-- One packet at most, then again a little later while there is something to send.
step = function()
	local job = state.jobs[1]
	if not job then return end
	local t, why = now(), silent()
	if why == "instance" then
		while state.jobs[1] do endJob(state.jobs[1], "instance") end
		return
	elseif why then
		job.heldAt = job.heldAt or t
		if t - job.heldAt >= Lane.HOLD then endJob(job, why) end
		return again(1)
	end
	job.heldAt = nil
	if not holding(job.house, job.mark) then endJob(job, "newer") return again() end    -- deleted, or a newer claim is here
	if t < job.startAt then return again(job.startAt - t) end
	if not job.begun then
		job.begun = true
		say(job)
	end
	for i = #job.order, 1, -1 do
		local m = store():MemberByGUID(job.order[i])
		if not m or m.online == false then leave(job, job.order[i]) end
	end
	job.mode = modeOf(job)
	local guild, guid = job.mode == "GUILD", job.order[1]
	if not guid then done(job) return again() end
	local gap = Lane.GAP[job.mode] - (t - (state.sentAt.at or -1))
	if guild then gap = max(gap, tillGuild(t)) end
	if gap > 0.05 then return again(gap) end
	local need = guild and job.count or job.askers[guid].need
	local k
	for i = 1, job.total do
		k = (job.at + i - 1) % job.total + 1
		if guild and (need[k] or 0) > 0 or not guild and need[k] then break end
	end
	local ok, no = send("P" .. job.mark .. two(k) .. sub(job.text, (k - 1) * Lane.PART + 1, k * Lane.PART), job.mode,
		not guild and job.askers[guid].name or nil)
	if not ok then
		if no == "budget" then endJob(job, "budget")
		elseif no == "offline" then leave(job, guid)
		else return again(Lane.AGAIN) end
		return again()
	end
	state.sentAt.at = t
	if guild then state.sentAt.guild = t end
	job.at, job.sent = k, job.sent + 1
	for i = #job.order, 1, -1 do
		local g = job.order[i]
		local asker = job.askers[g]
		if (guild or g == guid) and asker.need[k] then
			asker.need[k], asker.left, job.count[k] = nil, asker.left - 1, job.count[k] - 1
			if asker.left == 0 then finished(job, g) end
		end
	end
	if #job.order == 0 then done(job) else changed() end
	again()
end

-- Is the text on this computer the claim's? A hand-edited or damaged file would make everybody drop what this player sends, so it is
-- looked at once a session, before the first C.
local function verify(house, mark, scan, claim)
	if state.checked[mark] ~= nil then return end
	state.checked[mark] = false
	local mine = state
	local function later() mine.checked[mark] = nil end
	local how = ns.Executor:Run("check", "auction house board", function(yield)
		local board, why = Share.Check(claim, payload(scan), yield)
		if state ~= mine then return end
		if board then mine.checked[mark] = true return end
		drop("held " .. why)
		if AH.Get(Share.Realm(), house, "guild") == scan then AH.Drop(Share.Realm(), house, "guild") end
	end, { onDrop = later })
	if how == "paused" then later() end
end

local answer
local function wait(mark, seconds) schedule("answer " .. mark, seconds, function() answer(mark) end) end

answer = function(mark)
	local a = state.answers[mark]
	local scan, claim = holding(a.house, mark)
	if not scan or silent() then state.answers[mark] = nil return end
	if not state.checked[mark] then
		a.tries = (a.tries or 0) + 1
		if a.tries > 20 then state.answers[mark] = nil return end
		verify(a.house, mark, scan, claim)
		return wait(mark, 1)
	end
	state.answers[mark] = nil
	local text, least = payload(scan), nil
	for _, asker in pairs(a.askers) do if not least or asker.left < least then least = asker.left end end
	if not least then return end
	local t = now()
	-- the hour's bytes are enough for at least one member, with what this player has promised already
	local promised = 0
	for _, j in ipairs(state.jobs) do for _, asker in pairs(j.askers) do promised = promised + asker.left end end
	if used() + (promised + least) * 255 > Lane.HOUR_BYTES then return drop("budget") end
	local job = { mark = mark, house = a.house, text = text, total = Lane.Parts(#text), askers = {}, order = {}, count = {}, rank = math.random(0, Lane.TOP - 1),
		startAt = t + Lane.SETTLE, at = 0, sent = 0, served = 0, mode = "WHISPER" }
	for _, guid in ipairs(a.order) do local w = a.askers[guid] join(job, guid, w.name, w.need, w.left) end
	state.jobs[#state.jobs + 1] = job
	say(job)
	if not state.timers.serve then again() end
	changed()
end

local function onWant(guid, name, letter, mark, lacks)
	local house, t = HOUSE[letter], now()
	if not house or silent() then return end
	if (state.stopped[mark] or 0) > t then return end
	local scan = holding(house, mark)
	if not scan then return end
	-- a member asks once a minute: who asks more often is not heard, and cannot use up the hour of the holders
	local key = mark .. guid
	if state.wanted[key] and t - state.wanted[key] < Lane.ASK_GAP - 10 then return end
	local need, left = unpack6(lacks, Lane.Parts(#scan.blob + Share.HEAD))
	if not need or left == 0 then return end
	state.wanted[key] = t
	local job = jobOf(mark)
	if job then
		join(job, guid, name, need, left)
		say(job)
		return changed()
	end
	local a = state.answers[mark]
	if not a then
		a = { house = house, askers = {}, order = {} }
		state.answers[mark] = a
		local seconds = between(Lane.ANSWER)
		if (state.heard[mark] or 0) > t then seconds = seconds + Lane.LATER.sending end
		if state.served[key] then seconds = seconds + Lane.LATER.sent end
		if #state.jobs > 0 then seconds = seconds + Lane.LATER.busy end
		wait(mark, seconds)
	end
	if not a.askers[guid] then a.order[#a.order + 1] = guid end
	a.askers[guid] = { name = name, need = need, left = left }
end

local function onQuit(guid, mark)
	local job, a = jobOf(mark), state.answers[mark]
	if job and job.askers[guid] then leave(job, guid) changed() end
	if a and a.askers[guid] then
		a.askers[guid] = nil
		for i, g in ipairs(a.order) do if g == guid then tremove(a.order, i) break end end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Who asks
---------------------------------------------------------------------------------------------------------------------
local function finish(phase, why)
	local f = state.fetch
	if not f then return end
	f.phase, f.why, f.parts = phase, why, nil
	state.last, state.fetch = f, nil
	unschedule("look")
	if phase ~= "saved" and phase ~= "cancelled" then drop(why and phase .. " " .. why or phase) end
	changed()
end

local function ask(f)
	local ok = send("W" .. LETTER[f.house] .. f.mark .. (f.got > 0 and pack(f.parts, f.total) or ""), "GUILD")
	local t = now()
	if not ok then f.lookAt = t + Lane.AGAIN return false end
	f.asks, f.answered, f.lookAt, f.untilAt = f.asks + 1, false, t + Lane.SILENT, nil
	state.asked[f.house] = t
	state.stats.asked = state.stats.asked + 1
	return true
end

-- Every part is here: whole, or nothing.
local function check(f)
	f.phase = "checking"
	changed()
	local mine = state
	local function later() if state == mine and mine.fetch == f then f.phase = "receiving" end end     -- the next look tries again
	local how = ns.Executor:Run("check", "auction house board", function(yield)
		if state ~= mine or mine.fetch ~= f then return end
		local board, n, cut = Share.Check(f, concat(f.parts), yield)
		if state ~= mine or mine.fetch ~= f then return end
		if not board then return finish("damaged", n) end
		local newest = Share:Newest(f.house)
		if not newest or newest.hash ~= f.hash then return finish("old") end
		local ok, why = AH.PutRead(Share.Realm(), f.house, "guild", { at = f.at, by = f.by, who = f.name, rows = f.rows,
			cut = cut > 0 and cut or nil, hash = f.hash }, board, n)
		if not ok then return finish("failed", why) end
		mine.checked[f.mark] = true
		mine.stats.saved = mine.stats.saved + 1
		finish("saved")
	end, { onDrop = later })
	if how == "paused" then later() end
end

local function look()
	local f = state.fetch
	if not f then return end
	schedule("look", Lane.LOOK, look)
	local t, why = now(), silent()
	if t - f.since >= Lane.WINDOW then return finish(f.got > 0 and "incomplete" or "nobody") end
	if f.phase == "checking" then return end
	if f.got == f.total then return check(f) end
	if why == "instance" then return finish("stopped", "instance") end
	local newest = Share:Newest(f.house)
	if not newest or newest.hash ~= f.hash then return finish("old") end
	if t < f.lookAt then return end
	-- it is time to ask again
	if not f.answered and not f.quiet then
		f.quiet = f.asks                         -- the first W without an answer: one more, then nobody has it
	elseif not f.answered and f.asks > f.quiet then
		return finish(f.got > 0 and "incomplete" or "nobody")
	end
	if f.asks >= Lane.ASKS then return finish(f.got > 0 and "incomplete" or "nobody") end
	if why or t - (state.asked[f.house] or -Lane.ASK_GAP) < Lane.ASK_GAP then return end
	if ask(f) then changed() end
end

function Lane:Get(house)
	if not Share.Here() or not LETTER[house] then return false, "off" end
	local claim = Share:Newest(house)
	if not claim then return false, "none" end
	if holding(house) then return false, "have" end
	if state.fetch then return false, "busy" end
	local why = silent()
	if why then return false, why end
	local left = Lane.ASK_GAP - (now() - (state.asked[house] or -Lane.ASK_GAP))
	if left > 0 then return false, "wait", ceil(left) end
	local f = { phase = "asking", house = house, mark = markOf(claim.hash), hash = claim.hash, by = claim.by, name = claim.name, at = claim.at,
		rows = claim.rows, n = claim.n, bytes = claim.bytes, total = Lane.Parts(claim.bytes), parts = {}, got = 0, asks = 0, since = now(), lookAt = 0 }
	if not ask(f) then return false, "held" end
	state.fetch = f
	schedule("look", Lane.LOOK, look)
	changed()
	return true
end

function Lane:Cancel()
	local f = state.fetch
	if not f then return false end
	if f.from and not silent() then send("Q" .. f.mark, "WHISPER", f.from) end
	finish("cancelled")
	return true
end

function Lane:StopServing()
	local till, any = now() + Lane.WINDOW, false
	for mark in pairs(state.answers) do
		state.stopped[mark], any = till, true
		unschedule("answer " .. mark)
	end
	state.answers = {}
	while state.jobs[1] do
		state.stopped[state.jobs[1].mark], any = till, true
		endJob(state.jobs[1])
	end
	unschedule("serve")
	return any
end

function Lane:Served()
	local n = state.stats.served
	for _, job in ipairs(state.jobs) do n = n + job.served end
	return n
end

-- Somebody says that they send a board.
local function onClaim(guid, name, mark, rank, seconds)
	local t = now()
	state.heard[mark] = t + seconds
	if state.answers[mark] then
		state.answers[mark] = nil
		unschedule("answer " .. mark)
	end
	local job = jobOf(mark)
	if job then
		local mine = rankOf(job)
		if rank > mine or rank == mine and ns.Engine.Bytes.Less(guid, me()) then endJob(job)
		elseif job.begun then say(job) end           -- they have not heard who has begun
	end
	local f = state.fetch
	if f and f.mark == mark and f.phase ~= "checking" then
		f.answered, f.from, f.untilAt = true, name, t + seconds
		f.lookAt = max(f.lookAt, t + seconds + Lane.IDLE + Lane.SPREAD * math.random())
		changed()
	end
end

local function onPart(name, mark, k, part)
	local f = state.fetch
	if not f or f.mark ~= mark or not f.parts or f.phase == "checking" then return end
	if k < 1 or k > f.total or #part ~= (k < f.total and Lane.PART or f.bytes - Lane.PART * (f.total - 1)) then return drop("part") end
	f.answered, f.from = true, name
	f.lookAt = now() + Lane.IDLE + Lane.SPREAD * math.random()
	if f.parts[k] then return end
	f.parts[k], f.got, f.phase = part, f.got + 1, "receiving"
	if f.got == f.total then check(f) else changed() end
end

---------------------------------------------------------------------------------------------------------------------
-- For the page and the popup
---------------------------------------------------------------------------------------------------------------------
function Lane:State()
	local f, out = state.fetch or state.last, {}
	if not f then return out end
	for _, k in ipairs({ "phase", "why", "house", "by", "name", "from", "got", "total", "bytes", "since", "at" }) do out[k] = f[k] end
	if state.fetch and f.untilAt then out.left = max(0, f.untilAt - now()) end
	return out
end

function Lane:Serving()
	local job = state.jobs[1]
	if not job then return nil end
	local names = {}
	for i, guid in ipairs(job.order) do names[i] = job.askers[guid].name end
	local guild, lack = modeOf(job) == "GUILD", 0
	if guild then
		for k = 1, job.total do if (job.count[k] or 0) > 0 then lack = lack + 1 end end
	elseif job.order[1] then
		lack = job.askers[job.order[1]].left
	end
	return { house = job.house, to = #job.order, names = names, guild = guild, sent = job.sent, left = lasts(job),
		done = job.total - lack, total = job.total, waiting = #state.jobs - 1 }
end

---------------------------------------------------------------------------------------------------------------------
-- What comes
---------------------------------------------------------------------------------------------------------------------
-- Only a member of the guild is heard. W and C are said to the guild, so that everybody knows who asks and who answers.
function Lane:Receive(text, dist, sender)
	if not Share.Here() or type(text) ~= "string" or type(sender) ~= "string" then return end
	local member = store():Member(sender)
	if not member or not member.guid or member.guid == me() then return end
	local kind = sub(text, 1, 1)
	if kind == "P" then
		local mark, k, part = match(text, "^P([%w+/][%w+/][%w+/][%w+/][%w+/][%w+/])([0-9a-z][0-9a-z])([0-9a-z,;]+)$")
		if mark then onPart(sender, mark, AH.From36(k), part) end
	elseif kind == "W" and dist == "GUILD" then
		local letter, mark, lacks = match(text, "^W(%l)([%w+/][%w+/][%w+/][%w+/][%w+/][%w+/])([%w+/]*)$")
		if mark then onWant(member.guid, sender, letter, mark, lacks) end
	elseif kind == "C" and dist == "GUILD" then
		local mark, rank, seconds = match(text, "^C([%w+/][%w+/][%w+/][%w+/][%w+/][%w+/])([0-9a-z][0-9a-z])([0-9a-z][0-9a-z])$")
		if mark then onClaim(member.guid, sender, mark, AH.From36(rank), AH.From36(seconds) * 2) end
	elseif kind == "Q" and dist == "WHISPER" then
		onQuit(member.guid, sub(text, 2))
	end
end

function Lane:OnEvent(prefix, text, dist, sender)
	local C = compat()
	if C.IsSecret(prefix) or prefix ~= Lane.PREFIX or C.IsSecret(text) or C.IsSecret(dist) or C.IsSecret(sender) then return end
	sender = ns.Engine.Live.Plain(sender)
	ns.Transport.Heard(sender)
	self:Receive(text, dist, sender)
end

function Lane:Reset() reset() end

-- Numbers only, never a name, a realm or a price.
function Lane:DebugLines()
	local s, why = state.stats, {}
	for k, n in pairs(s.dropped) do why[#why + 1] = k .. " " .. n end
	sort(why)
	local f = state.fetch or state.last
	return { ("Auction house lane: asked %d, saved %d; sent to %d member(s), %d packet(s), %d bytes; %d of %d bytes in the last hour%s"):format(
		s.asked, s.saved, s.served, s.sent, s.bytes, used(), Lane.HOUR_BYTES, #why > 0 and "; dropped: " .. concat(why, ", ") or ""),
		("Lane now: %d board(s) to send; the last fetch: %s"):format(#state.jobs, f and ("%s%s, %d of %d parts, asked %d time(s)"):format(f.phase,
			f.why and " (" .. tostring(f.why) .. ")" or "", f.got, f.total, f.asks) or "none") }
end

if ns.addon and ns.OnEnable then
	ns.OnEnable(function()
		if not AH.Enabled() or not ns.Bus then return end
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, Lane.PREFIX)
		ns.EmbedEvents(Lane)
		Lane:RegisterEvent("CHAT_MSG_ADDON", function(_, ...) Lane:OnEvent(...) end)
		ns.Bus:On("GUILD_CHANGED", function() reset() end)
		ns.Bus:On("DEMO_CHANGED", function() reset() end)
		if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Auction house lane", function() return Lane:DebugLines() end) end
	end)
end
