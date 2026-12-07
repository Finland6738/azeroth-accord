-- Repeated pushes (M25.1, SPEC-28 §1.1). The summary keeps one digest per author over all its sets, while the Store
-- accepts record by record with rules the summary does not know, and a refusal never goes back: a record a client will
-- not take keeps that author different for ever. Here every client refuses a few records of the others, as a rule of the
-- Store would, quietly, and the guild plays: writes, logouts and logins. Counted: the records that reach a client by
-- WHISPER (the pushes), of those the ones it had already been sent, and of these the ones sent again by the same sender
-- in the same session, which is what a client alone can avoid (another officer, or a client that logged in again, does
-- not know what was pushed before). Several seeds, never one.

local CLIENTS, DAYS, ROUNDS, ROUND = 10, 6, 24, 300   -- two hours in rounds of five minutes
local SEEDS = { 3, 11, 29, 47, 71 }

local function day(k) return 20251220 + k end
local function coplayId(guid, k) return guid .. ":" .. day(k) end

local function pairKey(a, b)
	if a > b then a, b = b, a end
	return a .. ":" .. b
end

local function run(seed)
	local sim = Sim.new{ clients = CLIENTS, officers = { 1, 2, 3 }, latency = { 0.05, 0.3 }, seed = seed }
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
	local got = { records = 0, again = 0, same = 0, pushes = 0, left = 0 }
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
	got.whisper, got.whisperBytes = st.byDist.WHISPER.msgs, st.byDist.WHISPER.bytes
	got.guildBytes = st.byDist.GUILD.bytes
	return got
end

describe("repeated pushes (SPEC-28 §1.1)", function()
	it("a record a client will not take does not make its author's group travel at every round", function()
		local total = { records = 0, again = 0, same = 0, pushes = 0, left = 0, missing = 0, whisper = 0, whisperBytes = 0, guildBytes = 0 }
		for _, seed in ipairs(SEEDS) do
			local g = run(seed)
			T.log(("seed %d: pushes %d (left out %d); records by WHISPER %d, sent again %d (by the same sender and session %d); WHISPER %d msgs %.1f KB; GUILD %.1f KB; missing %d")
				:format(seed, g.pushes, g.left, g.records, g.again, g.same, g.whisper, g.whisperBytes / 1024, g.guildBytes / 1024, g.missing))
			for k, v in pairs(g) do total[k] = total[k] + v end
		end
		T.log(("%d seeds: pushes %d (left out %d); records by WHISPER %d, sent again %d (by the same sender and session %d); WHISPER %d msgs %.1f KB; GUILD %.1f KB; missing %d")
			:format(#SEEDS, total.pushes, total.left, total.records, total.again, total.same, total.whisper, total.whisperBytes / 1024,
			total.guildBytes / 1024, total.missing))
		eq(total.missing, 0, "everything that is not refused arrived")
		-- before M25.1: about 6 in 10 records by WHISPER had already been sent by the same sender in the same session
		truthy(total.same <= total.records / 100, "a client does not push the same record twice to the same peer: " .. total.same)
	end)
end)
