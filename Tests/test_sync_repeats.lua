-- Repeated pushes (M25.1, SPEC-28 §1.1). The summary keeps one digest per author over all its sets, while the Store
-- accepts record by record with rules the summary does not know, and a refusal never goes back: a record a client will
-- not take keeps that author different for ever. Here every client refuses a few records of the others, as a rule of the
-- Store would, quietly, and the guild plays: writes, logouts and logins. Counted: the records that reach a client by
-- WHISPER (the pushes), of those the ones it had already been sent, and of these the ones sent again by the same sender
-- in the same session, which is what a client alone can avoid (another officer, or a client that logged in again, does
-- not know what was pushed before). Several seeds, never one.
-- Sync v2 (M25.5): nothing is pushed any more; the same run measures the Guild Master's traffic (SPEC-28 §11) and the
-- requests by provider.

local CLIENTS, DAYS, ROUNDS, ROUND = 10, 6, 24, 300   -- two hours in rounds of five minutes
local SEEDS = { 3, 11, 29, 47, 71 }

local function day(k) return 20251220 + k end
local function coplayId(guid, k) return guid .. ":" .. day(k) end

local function pairKey(a, b)
	if a > b then a, b = b, a end
	return a .. ":" .. b
end

local function run(seed)
	-- the manifest runs as in the game (sync v2 vouches with its rows, M25.5); client 1 is the Guild Master (SPEC-28 §11)
	local sim = Sim.new{ clients = CLIENTS, officers = { 1, 2, 3 }, latency = { 0.05, 0.3 }, seed = seed, manifest = true }
	sim:setStep(2)
	local rand = function() return Sim.draw(sim) end
	-- the records each client will not take: one record of about a third of the others
	local refused = {}
	for i = 1, CLIENTS do
		refused[i] = {}
		for j = 1, CLIENTS do
			if i ~= j and rand() < 0.35 then refused[i][coplayId(Sim.guidOf(j), 1 + math.floor(rand() * DAYS))] = true end
		end
	end
	local sent = {}   -- receiver -> "set|id|rev" -> who sent it by WHISPER (name and its session)
	local got = { records = 0, again = 0, same = 0, pushes = 0, left = 0, reqOwn = 0, reqMembers = 0, reqOfficers = 0,
		announced = 0, rowsTaken = 0, asks = 0, discarded = 0, gmHi = 0, gmWhole = 0, gmNewer = 0, gmRecAnswers = 0 }
	local session = {}   -- name -> how many times it has logged in
	local function watch(i)
		local name = sim:charName(i)
		session[name] = (session[name] or 0) + 1
		local S = sim:client(i):addon().Store
		local accept = S.Accept
		sent[i] = sent[i] or {}
		S.Accept = function(self, set, rec, ctx)
			if ctx.dist == "WHISPER" then
				local k = set .. "|" .. tostring(rec.id) .. "|" .. tostring(rec.rev)
				got.records = got.records + 1
				local from = ctx.sender:match("^[^-]+")
				local by = from .. "|" .. session[from]
				if sent[i][k] then
					got.again = got.again + 1
					if sent[i][k][by] then got.same = got.same + 1 end
				else
					sent[i][k] = {}
				end
				sent[i][k][by] = true
			end
			if set == "coplay" and refused[i][rec.id] then return false, "older" end
			return accept(self, set, rec, ctx)
		end
	end
	local function count(i)   -- the counters of a session, before it ends
		local s = sim:client(i):addon().Sync.state.stats
		got.pushes, got.left = got.pushes + s.pushes, got.left + s.pushRepeats
		got.reqOwn, got.reqMembers, got.reqOfficers = got.reqOwn + s.reqToOwn, got.reqMembers + s.reqToMembers,
			got.reqOfficers + s.reqToOfficers
		local v = sim:client(i):addon().Vouch:Stats()
		got.announced, got.rowsTaken, got.asks = got.announced + v.announced, got.rowsTaken + v.rows, got.asks + v.asks
		got.discarded = got.discarded + v.discarded.fingerprint + v.discarded.timeout
		if i == 1 then
			got.gmHi = got.gmHi + s.hiSent
			got.gmWhole, got.gmNewer, got.gmRecAnswers = got.gmWhole + s.answersWhole, got.gmNewer + s.answersNewer,
				got.gmRecAnswers + s.recAnswers
		end
	end
	local function contacts(c, n)
		truthy(c:addon().Store:Put("contacts", c:guid(), { battleTag = c.name .. "#" .. c.index, n = n }))
	end
	for i = 1, CLIENTS do
		watch(i)
		local c = sim:client(i)
		truthy(c:addon().Store:Put("accounts", c:guid(), { token = "T" .. i, chars = { { guid = c:guid() } } }))
		contacts(c, 0)
	end
	for k = 1, DAYS do
		for i = 1, CLIENTS do
			local c = sim:client(i)
			truthy(c:addon().Store:Put("coplay", coplayId(c:guid(), k),
				{ observer = c:guid(), day = day(k), pairs = { [pairKey(c:guid(), Sim.guidOf(i % CLIENTS + 1))] = 5 } }))
		end
		sim:advance(10)
	end
	sim:advance(60)
	sim:resetStats()
	got.records, got.again, got.same = 0, 0, 0
	local gmRecFrom = sim:client(1):addon().Sync.state.stats.recSent
	for round = 1, ROUNDS do
		for i = 1, CLIENTS do
			local c, r = sim:client(i), rand()
			if c.online then
				if r < 0.15 then contacts(c, round)
				elseif r < 0.22 and i > 1 then count(i) c:logout() end
			elseif r < 0.35 then
				c:login()
				watch(i)
			end
		end
		sim:advance(ROUND)
	end
	for i = 1, CLIENTS do
		if not sim:client(i).online then
			sim:client(i):login()
			watch(i)
		end
	end
	sim:advance(40 * 60)   -- everybody online: two HELLOs each at least
	for i = 1, CLIENTS do count(i) end
	-- what is not refused reached everybody
	local missing = 0
	for j = 1, CLIENTS do
		for id, rec in pairs(sim:client(j):addon().Store:Records("contacts")) do
			if rec.author == Sim.guidOf(j) then
				for i = 1, CLIENTS do
					local held = sim:client(i):addon().Store:Get("contacts", id)
					if not held or held.rev ~= rec.rev then missing = missing + 1 end
				end
			end
		end
		for k = 1, DAYS do
			local id = coplayId(Sim.guidOf(j), k)
			for i = 1, CLIENTS do
				if not refused[i][id] and not sim:client(i):addon().Store:Get("coplay", id) then missing = missing + 1 end
			end
		end
	end
	local st = sim:stats()
	got.missing = missing
	local gm = sim:client(1)
	got.gmWhisper, got.gmRec = gm.sent.WHISPER.msgs, gm:addon().Sync.state.stats.recSent - gmRecFrom
	got.gmBytes = gm.sent.WHISPER.bytes + gm.sent.GUILD.bytes + gm.sent.OFFICER.bytes
	-- what the Guild Master whispered, by type (since the start)
	got.gmTypes = {}
	for _, e in ipairs(gm.Mock.chat.sent) do
		if e.chatType == "WHISPER" then
			local m = e.message
			local first = m:byte(1)
			if first ~= 2 and first ~= 3 then
				local t = ((first == 1 or first == 4) and m:sub(2) or m):match("^%d+|(%u[%u%d]*)|") or "?"
				got.gmTypes[t] = (got.gmTypes[t] or 0) + 1
			end
		end
	end
	got.carried = 0
	for i = 1, CLIENTS do got.carried = got.carried + sim:client(i):addon().Vouch:Stats().carried end
	got.whisper, got.whisperBytes = st.byDist.WHISPER.msgs, st.byDist.WHISPER.bytes
	got.guildBytes = st.byDist.GUILD.bytes
	return got
end

-- The officer channel (M25.9, SPEC-28 §6, SYN-70). Four officers of ten clients write notes and absences, observe the guild (the
-- guild security: a week keeps at most three observers, SEC-24, so four officers never hold the same copies of it), log
-- out and in, and the members write as above. Counted for every officer, in bytes per minute: what it sends on GUILD, on
-- OFFICER and by whisper with the officers' records or their exchange (Sim:watchChannels). Several seeds, never one.
local OFFICERS = { 1, 2, 3, 4 }
local OFFICER_SETS = { "onotes", "absence" }

local function runOfficers(seed)
	local sim = Sim.new{ clients = CLIENTS, officers = OFFICERS, latency = { 0.05, 0.3 }, seed = seed, security = true }
	sim:setStep(2)
	local rand = function() return Sim.draw(sim) end
	local isOfficer = {}
	for _, i in ipairs(OFFICERS) do isOfficer[i] = true end
	local function contacts(c, n)
		truthy(c:addon().Store:Put("contacts", c:guid(), { battleTag = c.name .. "#" .. c.index, n = n }))
	end
	for i = 1, CLIENTS do
		local c = sim:client(i)
		truthy(c:addon().Store:Put("accounts", c:guid(), { token = "T" .. i, chars = { { guid = c:guid() } } }))
		contacts(c, 0)
	end
	-- the officers' records that reach an officer by WHISPER, and of those the ones it already held at that version or
	-- newer: what a push sends for nothing (SPEC-28 §1, cause 3)
	local pushed = { records = 0, useless = 0 }
	local function watch(i)
		if not isOfficer[i] then return end
		local S = sim:client(i):addon().Store
		local accept = S.Accept
		S.Accept = function(self, set, rec, ctx)
			if ctx.dist == "WHISPER" and (S.IsOfficerTool(set) or S.IsRestricted(set, rec)) then
				pushed.records = pushed.records + 1
				local held = S:Get(set, rec.id)
				if held and (held.rev or 0) >= (rec.rev or 0) then pushed.useless = pushed.useless + 1 end
			end
			return accept(self, set, rec, ctx)
		end
	end
	sim:advance(120)
	sim:resetStats()
	sim:watchChannels()
	for i = 1, CLIENTS do watch(i) end
	local notes, absences = 0, 0
	for round = 1, ROUNDS do
		for i = 1, CLIENTS do
			local c, r = sim:client(i), rand()
			if c.online then
				local target = Sim.guidOf(1 + math.floor(rand() * CLIENTS))
				if isOfficer[i] and r < 0.25 then
					truthy(c:addon().OfficerNotes:Set(target, ("note %d of %d"):format(round, i)))
					notes = notes + 1
				elseif isOfficer[i] and r < 0.3 then
					local day = c:addon().Timeline.DayOf(c.E.GetServerTime() + (1 + round % 5) * 86400)   -- YYYYMMDD
					truthy(c:addon().Absence:SetFor(target, day))
					absences = absences + 1
				elseif r < 0.4 then contacts(c, round)
				elseif r < 0.47 and i > 1 then c:logout() end
			elseif r < 0.35 then
				c:login()
				watch(i)
			end
		end
		sim:advance(ROUND)
	end
	for i = 1, CLIENTS do
		if not sim:client(i).online then
			sim:client(i):login()
			watch(i)
		end
	end
	sim:advance(40 * 60)   -- everybody online: two OHELLOs each at least
	local st = sim:stats()
	-- every officer holds the newest version of every note and absence an officer holds
	local missing, newest = 0, {}
	for _, set in ipairs(OFFICER_SETS) do
		newest[set] = {}
		for _, i in ipairs(OFFICERS) do
			for id, rec in pairs(sim:client(i):addon().Store:Records(set)) do
				local n = newest[set][id]
				if not n or rec.rev > n then newest[set][id] = rec.rev end
			end
		end
		for id, rev in pairs(newest[set]) do
			for _, i in ipairs(OFFICERS) do
				local held = sim:client(i):addon().Store:Get(set, id)
				if not held or held.rev ~= rev then missing = missing + 1 end
			end
		end
	end
	local out = { missing = missing, notes = notes, absences = absences, officers = {}, watch = 0, pushed = pushed.records,
		useless = pushed.useless }
	for _, i in ipairs(OFFICERS) do
		local s = st.perClient[i]
		out.officers[i] = { total = s.bytesPerMinute, guild = s.channels.guild, officer = s.channels.officer,
			owhisper = s.channels.owhisper, whisper = s.channels.whisper }
		out.watch = out.watch + sim:client(i):addon().Store:Count("secwatch")
	end
	return out
end

describe("the officer channel (SPEC-28 §6, SYN-70, M25.9)", function()
	it("officers who write notes and absences and observe the guild: what the officer channel costs them", function()
		local sum = { total = 0, guild = 0, officer = 0, owhisper = 0, whisper = 0 }
		local busiest, missing, n, pushed, useless, worst = { total = -1 }, 0, 0, 0, 0, 0
		for _, seed in ipairs(SEEDS) do
			local g = runOfficers(seed)
			missing = missing + g.missing
			pushed, useless = pushed + g.pushed, useless + g.useless
			local top = { total = -1 }
			for _, i in ipairs(OFFICERS) do
				local o = g.officers[i]
				for k in pairs(sum) do sum[k] = sum[k] + o[k] end
				n = n + 1
				worst = math.max(worst, o.officer + o.owhisper)
				if o.total > top.total then top = o top.i = i end
			end
			if top.total > busiest.total then busiest = top busiest.seed = seed end
			T.log(("seed %d: %d notes, %d absences, %d weeks held by the officers; busiest officer %d: %.0f B/min (GUILD %.0f, OFFICER %.0f, officers' whispers %.0f, other whispers %.0f); officers' records by whisper %d, already held %d; missing %d")
				:format(seed, g.notes, g.absences, g.watch, top.i, top.total, top.guild, top.officer, top.owhisper, top.whisper,
				g.pushed, g.useless, g.missing))
		end
		T.log(("%d seeds, an officer on average: %.0f B/min (GUILD %.0f, OFFICER %.0f, officers' whispers %.0f, other whispers %.0f): the officer channel %.0f%%")
			:format(#SEEDS, sum.total / n, sum.guild / n, sum.officer / n, sum.owhisper / n, sum.whisper / n,
			100 * (sum.officer + sum.owhisper) / math.max(sum.total, 1)))
		T.log(("the busiest officer (seed %d): %.0f B/min, the officer channel %.0f (OFFICER %.0f, whispers %.0f)")
			:format(busiest.seed, busiest.total, busiest.officer + busiest.owhisper, busiest.officer, busiest.owhisper))
		T.log(("%d seeds: officers' records received by whisper %d, of which already held at that version or newer %d")
			:format(#SEEDS, pushed, useless))
		eq(missing, 0, "every officer holds the newest note and absence")
		-- SYN-70 (M25.9): the officer channel stays on the model of SYN-14 because it is small next to the rest; measured
		-- on these 5 seeds: about 50 B/min at most for one officer (seed 47: OFFICER 22, whispers 30), 48 of 139 records by whisper
		-- already held. Above 100 B/min the question of SYN-70 opens again.
		truthy(worst <= 100, "the officer channel of the busiest officer: " .. worst)
	end)
end)

describe("repeated pushes (SPEC-28 §1.1)", function()
	it("a record a client will not take does not make its author's group travel at every round", function()
		local total = { records = 0, again = 0, same = 0, pushes = 0, left = 0, missing = 0, whisper = 0, whisperBytes = 0, guildBytes = 0,
			gmWhisper = 0, gmRec = 0, gmBytes = 0, carried = 0, reqOwn = 0, reqMembers = 0, reqOfficers = 0, announced = 0,
			rowsTaken = 0, asks = 0, discarded = 0, gmHi = 0, types = {} }
		for _, seed in ipairs(SEEDS) do
			local g = run(seed)
			T.log(("seed %d: pushes %d (left out %d); records by WHISPER %d, sent again %d (by the same sender and session %d); WHISPER %d msgs %.1f KB; GUILD %.1f KB; missing %d; Guild Master: WHISPER %d, REC %d, %.1f KB; carried and vouched %d")
				:format(seed, g.pushes, g.left, g.records, g.again, g.same, g.whisper, g.whisperBytes / 1024, g.guildBytes / 1024, g.missing,
				g.gmWhisper, g.gmRec, g.gmBytes / 1024, g.carried))
			for k, v in pairs(g) do
				if type(v) == "number" then total[k] = (total[k] or 0) + v end
			end
			for k, v in pairs(g.gmTypes) do total.types[k] = (total.types[k] or 0) + v end
		end
		T.log(("%d seeds, the Guild Master (SPEC-28 §11): WHISPER %d, REC %d, %.1f KB sent; records carried and vouched %d")
			:format(#SEEDS, total.gmWhisper, total.gmRec, total.gmBytes / 1024, total.carried))
		T.log(("%d seeds, the Guild Master's presence replies: %d; its answers on GUILD: whole groups %d, newer records only %d, %d REC in them")
			:format(#SEEDS, total.gmHi, total.gmWhole or 0, total.gmNewer or 0, total.gmRecAnswers or 0))
		local parts = {}
		for k, v in pairs(total.types) do parts[#parts + 1] = k .. " " .. v end
		table.sort(parts)
		T.log("the Guild Master's whispers by type (from its login): " .. table.concat(parts, ", "))
		T.log(("%d seeds, sync v2: requests to the author's account %d, to members %d, to officers %d; own rows announced %d, rows vouched %d, rows asked %d, carried records dropped %d")
			:format(#SEEDS, total.reqOwn, total.reqMembers, total.reqOfficers, total.announced, total.rowsTaken, total.asks, total.discarded))
		T.log(("%d seeds: pushes %d (left out %d); records by WHISPER %d, sent again %d (by the same sender and session %d); WHISPER %d msgs %.1f KB; GUILD %.1f KB; missing %d")
			:format(#SEEDS, total.pushes, total.left, total.records, total.again, total.same, total.whisper, total.whisperBytes / 1024,
			total.guildBytes / 1024, total.missing))
		eq(total.missing, 0, "everything that is not refused arrived")
		-- SPEC-28 §11 in the simulator (M25.5): the Guild Master's whispers and REC at least 70% under the exchange of the
		-- first part of M25.5 (pushes, the designated officer), measured on these 5 seeds with the manifest on: 556 whispers,
		-- 637 REC
		truthy(total.gmWhisper <= 556 * 0.3, "the Guild Master's whispers: " .. total.gmWhisper)
		truthy(total.gmRec <= 637 * 0.3, "the Guild Master's REC: " .. total.gmRec)
		-- before M25.1: about 6 in 10 records by WHISPER had already been sent by the same sender in the same session
		truthy(total.same <= total.records / 100, "a client does not push the same record twice to the same peer: " .. total.same)
	end)
end)
