-- Sync (M1.7) proven with the network simulator (Tests/sim/sim.lua): HELLO, pushes, REQ and REC between complete
-- clients of one guild (SPEC-02 §4), and the convergence of 50 clients with random logins, logouts and lockdown inside
-- the traffic budget documented in SPEC-02 §4.

-- Every client writes its own account record (and a contacts record) through its Store.
local function write(c, extra)
	local S = c:addon().Store
	local guid = c:guid()
	truthy(S:Put("accounts", guid, { token = "T" .. c.index, chars = { { guid = guid } }, n = extra }))
	truthy(S:Put("contacts", guid, { battleTag = c.name .. "#" .. c.index, n = extra }))
end

-- The records a client holds, as "set|id|rev" lines in order: two clients agree when the texts are equal.
local function fingerprint(c, levels)
	local S, lines = c:addon().Store, {}
	for _, set in ipairs(S.SET_ORDER) do
		-- the guild security sets are the officers' alone (SEC-02), and the officers observe now that the switch is on;
		-- with the levels (M25.7) only the level "always" is synced by itself
		if set ~= "secwatch" and set ~= "seclabel" and (not levels or c:addon().Sync.ALWAYS[set]) then
			for id, rec in pairs(S:Records(set)) do lines[#lines + 1] = set .. "|" .. id .. "|" .. rec.rev end
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

local function converged(sim, list, levels)
	local first
	for _, i in ipairs(list) do
		local f = fingerprint(sim:client(i), levels)
		if first == nil then first = f elseif f ~= first then return false end
	end
	return true
end

local function all(n) local t = {} for i = 1, n do t[i] = i end return t end

describe("the sync between a few clients", function()
	it("a local change reaches the online guildmates after the batch", function()
		local sim = Sim.new{ clients = 3, seed = 3 }
		-- on the new engine they have met first: each knows the others' keys and lists (a change in the first seconds after a
		-- login waits for that)
		if Mock.engine then sim:advance(120) end
		write(sim:client(1))
		sim:advance(3)
		isNil(sim:client(2):addon().Store:Get("accounts", sim:client(1):guid()), "not before the 5-second batch")
		sim:advance(5)
		for i = 2, 3 do notNil(sim:client(i):addon().Store:Get("accounts", sim:client(1):guid()), "client " .. i) end
		truthy(converged(sim, all(3)))
	end)

	it("a late joiner gets everyone's data from the online authors after its HELLO", function()
		local sim = Sim.new{ clients = 4, offline = { 4 }, seed = 5 }
		for i = 1, 3 do write(sim:client(i)) end
		sim:advance(40)
		truthy(converged(sim, { 1, 2, 3 }))
		sim:client(4):login()
		write(sim:client(4))
		local ok, took = sim:advanceUntil(function() return converged(sim, all(4)) end, 120)
		truthy(ok, "the late joiner converged")
		-- the new engine: two minutes for what a newcomer opens first (ENG-N6)
		truthy(took <= (Mock.engine and 120 or 60), "within a minute of logging in (two on the new engine), took " .. took)
		if Mock.engine then T.log(("a late joiner on the new engine: in step after %.0f s"):format(took)) end
		eq(#fingerprint(sim:client(4)) > 0, true)
	end)

	it("who has just logged in counts the guildmates with the addon within a minute, also when all are in step", function()
		local sim = Sim.new{ clients = 4, offline = { 4 }, seed = 11 }
		sim:advance(120)
		sim:client(4):login()
		sim:advance(60)
		eq(sim:client(4):addon().Sync:Status().peers, 3)
		for i = 1, 4 do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
		sim:client(4):logout()
		sim:client(4):login()   -- a /reload soon after: no second answer within five minutes, its own wait decides
		sim:advance(60)
		for i = 1, 4 do eq(sim:client(i):addon().Sync.state.stats.quarantined, 0, "client " .. i) end
	end)

	it("the data of an author who is offline reaches a newcomer from one provider, without pushes", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, offline = { 5 }, seed = 9 }
		for i = 1, 4 do write(sim:client(i)) end
		sim:advance(40)
		sim:client(4):logout()
		sim:advance(60)
		sim:resetStats()
		sim:client(5):login()
		local ok = sim:advanceUntil(function()
			return sim:client(5):addon().Store:Get("accounts", sim:client(4):guid()) ~= nil
		end, 120)
		truthy(ok, "the offline member's record reached the newcomer")
		sim:advance(20)
		-- sync v2 (SPEC-28 SYN-32, SYN-41): nobody pushes; the newcomer asks one provider per group (an officer, or a member
		-- whose copy it checks against a vouched row)
		local pushes, answers = 0, 0
		for i = 1, 4 do
			pushes = pushes + sim:client(i):addon().Sync.state.stats.pushes
			answers = answers + sim:client(i):addon().Sync.state.stats.answers
		end
		eq(pushes, 0, "nothing pushed")
		truthy(sim:client(5):addon().Sync.state.stats.requests >= 1, "the newcomer asked")
		truthy(answers >= 1)
		truthy(converged(sim, { 1, 2, 3, 5 }))
	end)

	-- sync v2 (SPEC-28 SYN-12, SYN-15): a member may carry, but without a vouched row (no manifest here, no officer) its copy
	-- only waits aside; the author's return fixes it
	it("a member's copy of another member's records waits for a voucher, so without an officer the newcomer waits for the author", function()
		local sim = Sim.new{ clients = 4, offline = { 4 }, seed = 11 }
		for i = 1, 3 do write(sim:client(i)) end
		sim:advance(40)
		sim:client(3):logout()
		sim:client(4):login()
		sim:advance(90)
		isNil(sim:client(4):addon().Store:Get("accounts", sim:client(3):guid()), "nothing written without a voucher")
		eq(sim:client(4):addon().Store.stats.rejected, 0, "and nobody tried")
		sim:client(3):login()
		local ok = sim:advanceUntil(function() return converged(sim, all(4)) end, 120)
		truthy(ok, "the author's HELLO fixed it")
	end)

	it("a client pulls from a HELLO sender who is ahead (REQ), and the answer on GUILD serves everyone", function()
		local sim = Sim.new{ clients = 4, seed = 13 }
		for i = 1, 4 do write(sim:client(i)) end
		sim:advance(40)
		truthy(converged(sim, all(4)))
		-- 2 and 3 log out; 1 changes its data; 1 logs out; 2 and 3 come back (nobody can deliver 1's change)
		sim:client(2):logout(); sim:client(3):logout()
		write(sim:client(1), 2)
		sim:advance(10)
		sim:client(1):logout()
		sim:client(2):login(); sim:client(3):login()
		sim:advance(60)
		local function hasNew(i) local r = sim:client(i):addon().Store:Get("accounts", sim:client(1):guid()) return r and r.n == 2 end
		falsy(hasNew(2)); falsy(hasNew(3)); truthy(hasNew(4))
		sim:client(1):login()
		local ok = sim:advanceUntil(function() return hasNew(2) and hasNew(3) end, 120)
		truthy(ok, "1's HELLO showed it ahead; 2 and 3 pulled")
		local reqs = sim:client(2):addon().Sync.state.stats.requests + sim:client(3):addon().Sync.state.stats.requests
		truthy(reqs >= 1)
		truthy(sim:client(1):addon().Sync.state.stats.answers <= 2)
	end)

	it("asks the author for a lost record written in the same second as one that arrived", function()
		local sim = Sim.new{ clients = 3, seed = 15 }
		sim:advance(400)   -- everybody has said hello
		local dropped = false
		sim:setLoss(function(from, to, entry)
			-- on the new engine there is no REC: the first packet of its data is the one that gets lost
			local data = Mock.engine and entry.prefix == "AzAccord3d" or not Mock.engine and entry.message:find("|REC|", 1, true)
			if dropped or from.index ~= 1 or to.index ~= 2 or not data then return false end
			dropped = true
			return true
		end)
		write(sim:client(1))   -- two records, one time, two RECs
		if Mock.engine then
			-- the lists say what client 2 lacks, and it asks for it (SPEC-29 §9.2, ENG-F7)
			truthy(sim:advanceUntil(function() return converged(sim, all(3)) end, 180), "client 2 asked for what it lacked")   -- ENG-N5
			truthy(dropped)
			return
		end
		sim:advance(10)
		truthy(dropped)
		local S, guid = sim:client(2):addon().Store, sim:client(1):guid()
		local held = (S:Get("accounts", guid) and 1 or 0) + (S:Get("contacts", guid) and 1 or 0)
		eq(held, 1, "one of the two is lost")
		truthy(sim:client(1):addon().Sync:SendHello())   -- the author's next HELLO, long before client 2's own
		sim:advance(30)
		truthy(converged(sim, all(3)), "client 2 saw that the digest differs and asked")
	end)

	it("messages held in lockdown go out afterwards and the guild converges", function()
		local sim = Sim.new{ clients = 3, seed = 17 }
		sim:client(1):restrict({ lockdown = true })
		write(sim:client(1))
		sim:advance(60)
		isNil(sim:client(2):addon().Store:Get("accounts", sim:client(1):guid()))
		sim:client(1):restrict({ lockdown = false })
		local ok = sim:advanceUntil(function() return converged(sim, all(3)) end, 30)
		truthy(ok)
	end)

	it("a HELLO summary is 11 bytes per author and survives the codec", function()
		local sim = Sim.new{ clients = 3, seed = 23 }
		for i = 1, 3 do write(sim:client(i)) end
		sim:advance(10)
		local Sync = sim:client(1):addon().Sync
		local s = Sync:EncodeSummary()
		eq(#s, 3 * 11)
		local decoded = Sync.DecodeSummary(s)
		local n = 0
		for _ in pairs(decoded) do n = n + 1 end
		eq(n, 3)
		isNil(Sync.DecodeSummary("short"))
		local Codec = sim:client(1):addon().Codec
		eq(Codec:Decode(Codec:Encode("HELLO", { s = s })).s, s)
	end)

	it("a client that lost its saved data gets its own records back, so its next write wins", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, seed = 19 }
		for i = 1, 3 do write(sim:client(i)) end
		write(sim:client(3), 2)
		sim:advance(40)
		eq(sim:client(1):addon().Store:Get("accounts", sim:client(3):guid()).rev, 2)
		local c = sim:client(3)
		c:logout()
		c.saved = {}   -- a new computer, or the WTF folder deleted
		sim:advance(10)
		c:login()
		sim:advance(60)
		eq(c:addon().Store:Get("accounts", c:guid()).rev, 2, "pulled back from the guild")
		write(c, 3)
		sim:advance(10)
		eq(sim:client(1):addon().Store:Get("accounts", c:guid()).n, 3, "the new write has rev 3 and wins")
	end)

	it("a client that lost its saved data and writes before the first exchange still reaches the guild (NET-01)", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, seed = 23 }
		for i = 1, 3 do write(sim:client(i)) end
		write(sim:client(3), 2)
		write(sim:client(3), 3)
		sim:advance(40)
		eq(sim:client(1):addon().Store:Get("accounts", sim:client(3):guid()).rev, 3)
		local c = sim:client(3)
		c:logout()
		c.saved = {}   -- a new computer, or the WTF folder deleted
		sim:advance(10)
		c:login()
		write(c, 9)    -- at once, before any HELLO: rev 1 here, while the guild holds rev 3
		local function has(i)
			local rec = sim:client(i):addon().Store:Get("accounts", c:guid())
			return rec ~= nil and rec.n == 9
		end
		local ok = sim:advanceUntil(function() return has(1) and has(2) and converged(sim, all(3)) end, 120)
		truthy(ok, "the guild took the new write and every client agrees")
		local mine = c:addon().Store:Get("accounts", c:guid())
		eq(mine.n, 9, "its own new content stayed")
		eq(c:addon().Store:Get("contacts", c:guid()).n, 9)
		if Mock.engine then return end   -- a version has no number to pass, and nothing is sent back: the two are settled by their moment
		truthy(mine.rev > 3, "past the guild's revisions: " .. mine.rev)
		for i = 1, 3 do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
		truthy(sim:client(1):addon().Sync.state.stats.sentBack >= 1, "the officer sent the records back")
	end)

	it("an expired record is in no summary, pruned or not (NET-02)", function()
		local sim = Sim.new{ clients = 2, seed = 29 }
		for i = 1, 2 do write(sim:client(i)) end
		sim:advance(40)
		local A = sim:client(1):addon()
		A.Sync:Invalidate()
		local before = A.Sync:EncodeSummary()
		local me = sim:client(1):guid()
		A.Store:Records("coplay")[me .. ":1"] = { id = me .. ":1", author = me, observer = me, rev = 1, day = 1,
			time = A.Compat.ServerTime() - 100 * 86400, pairs = {} }
		A.Sync:Invalidate()
		eq(A.Sync:EncodeSummary(), before, "the expired record changes nothing")
		A.Store:Records("coplay")[me .. ":2"] = { id = me .. ":2", author = me, observer = me, rev = 1, day = 2,
			time = A.Compat.ServerTime() - 86400, pairs = {} }
		A.Sync:Invalidate()
		truthy(A.Sync:EncodeSummary() ~= before, "a live one is in it")
	end)

	it("the summary per author of a v0.8 or v0.9 client is not compared (NET-05)", function()
		local Sync = Sim.new{ clients = 1, seed = 1 }:client(1):addon().Sync
		truthy(Sync.LegacyBase("0.9.0")); truthy(Sync.LegacyBase("0.8.1"))
		falsy(Sync.LegacyBase("0.10.0")); falsy(Sync.LegacyBase("0.23.0")); falsy(Sync.LegacyBase("1.0.0"))
		falsy(Sync.LegacyBase(nil)); falsy(Sync.LegacyBase("@project-version@")); falsy(Sync.LegacyBase("dev"))

		local sim = Sim.new{ clients = 3, officers = { 1 }, seed = 31 }
		for i = 1, 3 do write(sim:client(i)) end
		sim:advance(120)   -- past the minute in which one HELLO per sender is handled
		truthy(converged(sim, all(3)))
		local A = sim:client(1):addon()
		local function helloFrom(i, av)
			-- a HELLO with an empty summary per author: every author looks missing to the officer
			A.Sync:OnMessage({ t = "HELLO", s = "", av = av }, sim:client(i):fullName(), "GUILD")
			sim:advance(5)
		end
		-- sync v2 pushes nothing: the comparison only decides what the officer asks for. A summary that shows an author
		-- newer than the officer holds is not read from a v0.9 client, and is from a v0.10 one
		local key, t = A.Sync.KeyOf(sim:client(2):guid()), A.Compat.ServerTime() + 30
		local function be(n, bytes)
			local out = {}
			for k = bytes, 1, -1 do out[k] = string.char(n % 256) n = math.floor(n / 256) end
			return table.concat(out)
		end
		local newer = be(key, 4) .. be(1234, 3) .. be(t, 4)
		local function summaryFrom(i, av)
			A.Sync:OnMessage({ t = "HELLO", s = newer, av = av }, sim:client(i):fullName(), "GUILD")
			sim:advance(8)
		end
		-- read as a holder of that author (asked of it, and its NACK may have come back already)
		local function holds(i)
			local lk = sim:client(i):fullName():lower()
			local h, tr = A.Sync.state.holders[key], A.Sync.state.tries[key]
			return (h ~= nil and h[lk] ~= nil) or (tr ~= nil and tr.nacked[lk] == true)
		end
		summaryFrom(2, "0.9.0")
		falsy(holds(2), "nothing read from the summary per author of a v0.9 client")
		summaryFrom(3, "0.10.0")
		truthy(holds(3), "a v0.10 client is compared as before: it holds that author newer")
		eq(A.Sync.state.stats.pushes, 0, "nothing pushed")
	end)

	it("the summary per author holds exactly the sets released clients put in it (NET-05)", function()
		-- a new set must take a summary kind of its own (Store SETS `summary`), or the clients of two versions never agree
		local S = Sim.new{ clients = 1, seed = 1 }:client(1):addon().Store
		local base = {}
		for _, set in ipairs(S.SET_ORDER) do
			if S.SummaryKind(set) == nil and not S.IsOfficerTool(set) and not S.IsVolatile(set) then base[#base + 1] = set end
		end
		deepEq(base, { "accounts", "contacts", "recipes", "coplay", "likes", "bank", "bankreq", "guildcfg", "season", "raidev",
			"avail" })
	end)
end)

-- The 50 clients of SPEC-09 §2. `levels` (M25.7, SPEC-28 SYN-22): the clients sync only the level "always" (no page
-- opens here), so they converge on those sets; the contacts reach only who is online when they are written.
local function fiftyClients(levels, seed)
	-- With 1% loss a record lost on GUILD is repaired when the next HELLO of somebody who has it arrives, and that is
	-- usually within a minute or two (five officers, each one every 15-20 minutes), but in some random sequences
	-- it takes one more round: up to a HELLO period. The result also depends on the platform (the order of
	-- pairs()), so the test does not bet on one outcome: the bound is one HELLO period plus a margin (below).
	local N, OFFICERS = 50, { 1, 11, 21, 31, 41 }
	local offline = {}
	for i = 2, N, 2 do offline[#offline + 1] = i end   -- half the guild starts logged out
	local sim = Sim.new{ clients = N, officers = OFFICERS, offline = offline, latency = { 0.05, 0.5 }, loss = 0.01,
		seed = seed or 42, levels = levels }
	sim:setStep(0.5)
	sim:watchChannels()   -- M25.9: what the officers send on the officer channel (SPEC-28 §6, SYN-70)
	local rand = function() return Sim.draw(sim) end
	local writes, lockUntil = {}, {}
	local function writeNext(c)
		writes[c.index] = (writes[c.index] or 0) + 1
		write(c, writes[c.index])
	end
	for i = 1, N do if sim:client(i).online then writeNext(sim:client(i)) end end

	-- 45 minutes of churn: every 30 seconds somebody logs out or in, writes, or enters a lockdown
	for _ = 1, 90 do
		for i = 1, N do
			local c = sim:client(i)
			local r = rand()
			if c.online then
				if r < 0.04 then c:logout()
				elseif r < 0.08 then writeNext(c)
				elseif r < 0.10 and not lockUntil[i] then
					c:restrict({ lockdown = true })
					lockUntil[i] = sim.time + 60 + 240 * rand()
				end
			elseif r < 0.06 then
				c:login()
				if not writes[i] then writeNext(c) end
			end
			if lockUntil[i] and sim.time >= lockUntil[i] then
				c:restrict({ lockdown = false })
				lockUntil[i] = nil
			end
		end
		sim:advance(30)
	end
	local churn = sim:stats()
	do   -- who the busiest client of the churn was, and what it sent
		local best, bi = -1, 0
		for i, s in ipairs(churn.perClient) do if s.bytesPerMinute > best then best, bi = s.bytesPerMinute, i end end
		local s = churn.perClient[bi]
		local st = sim:client(bi):addon().Sync.state.stats
		T.log(("%s, seed %d: busiest in the churn: client %d (%s), %.0f B/min; GUILD %d B, WHISPER %d B, OFFICER %d B; pushes %d, answers %d, REC sent %d (answers %d), HELLO %d, requests served %d, NACK %d"):format(
			levels and "levels" or "no levels", seed or 42, bi, sim.officer[bi] and "officer" or "member", best, s.byDist.GUILD.bytes,
			s.byDist.WHISPER.bytes, s.byDist.OFFICER.bytes, st.pushes, st.answers, st.recSent, st.recAnswers, st.hellosSent,
			st.reqServed, st.nacksSent))
		local officers = {}
		for _, i in ipairs(OFFICERS) do officers[#officers + 1] = ("%d: %.0f"):format(i, churn.perClient[i].bytesPerMinute) end
		T.log("officers in the churn (B/min): " .. table.concat(officers, ", "))
		-- M25.9 (SPEC-28 §6, SYN-70): each officer's bytes by channel class; the officer channel is OFFICER plus the officers'
		-- records and exchange by whisper
		local parts, top = {}, { total = -1 }
		for _, i in ipairs(OFFICERS) do
			local p = churn.perClient[i]
			local ch = p.channels
			parts[#parts + 1] = ("%d: GUILD %.0f, OFFICER %.0f, officers' whispers %.0f, other whispers %.0f"):format(i, ch.guild,
				ch.officer, ch.owhisper, ch.whisper)
			if p.bytesPerMinute > top.total then top = { total = p.bytesPerMinute, i = i, ch = ch } end
		end
		T.log("officers in the churn by channel (B/min): " .. table.concat(parts, "; "))
		T.log(("the busiest officer (%d): %.0f B/min, of which the officer channel %.0f (%.1f%%)"):format(top.i, top.total,
			top.ch.officer + top.ch.owhisper, 100 * (top.ch.officer + top.ch.owhisper) / math.max(top.total, 1)))
		local types = {}
		for _, e in ipairs(sim:client(bi).Mock.chat.sent) do
			if e.chatType == "WHISPER" then
				local m = e.message
				local first = m:byte(1)
				if first ~= 2 and first ~= 3 then
					local t = ((first == 1 or first == 4) and m:sub(2) or m):match("^%d+|(%u[%u%d]*)|") or "?"
					types[t] = (types[t] or 0) + 1
					if t == "REC" then
						local msg = sim:client(bi):addon().Codec:Decode(m)
						local k = "REC:" .. tostring(msg and msg.s) .. (msg and msg.d and "+d" or "")
						types[k] = (types[k] or 0) + #m
					end
				end
			end
		end
		local parts = {}
		for k, v in pairs(types) do parts[#parts + 1] = k .. " " .. v end
		table.sort(parts)
		T.log("its whispers by type (from its login): " .. table.concat(parts, ", "))
	end

	-- then everyone comes online, without lockdowns, over two minutes
	sim:resetStats()
	for i = 1, N do
		local c = sim:client(i)
		c:restrict({ lockdown = false })
		if not c.online then
			c:login()
			if not writes[i] then writeNext(c) end
			sim:advance(2.5)
		end
	end
	local function complete()
		for i = 1, N do
			local S = sim:client(i):addon().Store
			for j = 1, N do
				local mine = sim:client(j):addon().Store:Get("accounts", Sim.guidOf(j))
				local seen = S:Get("accounts", Sim.guidOf(j))
				if not mine or not seen or seen.rev ~= mine.rev then return false end
			end
		end
		return converged(sim, all(N), levels)
	end
	local ok, took = sim:advanceUntil(complete, 40 * 60)
	local settle = sim:stats()
	truthy(ok, "all 50 clients hold the newest records of all 50 authors")
	for i = 1, N do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i .. " refused nothing") end

	-- steady state: everybody online and in sync for 25 minutes (at least one HELLO each)
	sim:resetStats()
	sim:advance(25 * 60)
	local steady = sim:stats()
	truthy(complete(), "still in sync")

	local perLogin = settle.sent.bytes / #offline
	T.log(("churn: %.0f B/min per client on average, %.0f at most; mass login: converged after %.0f s, %.1f KB per login; steady: %.0f B/min per client on average, %.0f at most")
		:format(churn.avg.bytesPerMinute, churn.max.bytesPerMinute, took, perLogin / 1024,
		steady.avg.bytesPerMinute, steady.max.bytesPerMinute))
	local limits = { flood = 0, quarantined = 0, oversized = 0, refused = 0 }   -- the limits of SPEC-11 §6.3 (M7.7)
	local floodQuarantine, maxDecoded = 0, 0
	for _, c in ipairs(sim.clients) do
		if c.online or c.E.AzerothAccord then
			local s = c:addon().Sync.state.stats
			for k in pairs(limits) do limits[k] = limits[k] + (s[k] or 0) end
			local T_ = c:addon().Transport
			floodQuarantine = floodQuarantine + (T_:Stats().quarantined or 0)
			for _, w in pairs(T_.state.flood) do if w.bytes > maxDecoded then maxDecoded = w.bytes end end
		end
	end
	T.log(("limits: %d HELLO held, %d quarantined by Sync, %d by Transport (most decoded from one sender in a minute now: %.0f KB), %d oversized REC, %d records refused"):format(
		limits.flood, limits.quarantined, floodQuarantine, maxDecoded / 1024, limits.oversized, limits.refused))
	eq(limits.quarantined + floodQuarantine, 0, "no honest client is put in quarantine")
	-- the traffic budget of SPEC-02 §4
	truthy(churn.avg.bytesPerMinute <= 500, "churn average " .. churn.avg.bytesPerMinute)   -- SPEC-10 Q122
	-- SPEC-10 R10: the busiest client of the churn stays within 2 KB/min with the levels, which is how the game syncs
	-- (997 B/min on seed 42). Without them every client holds every set, as if it had opened every page: since sync v2
	-- (M25.5) its officers answer more (seed 42 on the Linux CI: 1596 B/min before, 2555 after; SPEC-28 SYN-22 is the
	-- answer, M25.7), and five seeds give 1928 to 3077 B/min. That stress case has its own bound, to stop a worsening.
	local busiest = levels and 2048 or 3584
	truthy(churn.max.bytesPerMinute <= busiest, "churn busiest client " .. churn.max.bytesPerMinute)
	-- with the levels the window lasts until the last record of the level arrives, which may wait for an officer or its
	-- author (no vouched row, SYN-15: about 16 minutes on seed 42), and the guild's ordinary traffic of that window is
	-- counted against the logins: 8.8 KB on seed 42 (M25.7)
	truthy(perLogin <= (levels and 10 or 8) * 1024, "bytes per login " .. perLogin)
	truthy(took <= 25 * 60, "converged within a HELLO period of the last login: " .. took .. " s")
	truthy(steady.avg.bytesPerMinute <= 100, "steady average " .. steady.avg.bytesPerMinute)
	truthy(steady.max.bytesPerMinute <= 200, "steady busiest client " .. steady.max.bytesPerMinute)
	return churn
end

describe("50 clients (SPEC-09 §2)", function()
	it("converge after random logins, logouts and lockdown, inside the traffic budget", function()
		fiftyClients(false)
	end)

	-- M25.7: with the levels a newcomer no longer pulls every set, so the officers answer less (SPEC-28 §5, the open point
	-- of M25.6: the busiest officer of the churn)
	it("with the levels, converge on the level \"always\" inside the same budget", function()
		fiftyClients(true)
	end)
end)

describe("the officer tools in the traffic budget (SPEC-12 §1.5, M8.2)", function()
	it("five officers who observe the same 30 changes in six hours stay under 150 B/min each, on OFFICER only", function()
		-- 30 changes in six hours is four times the 30 a day of the spec, and every officer observes every one of them
		-- a few seconds apart: the first to write wins, the others only confirm. Nothing may leave on GUILD or reach the
		-- member (client 6), and nothing may be written twice by more than a few.
		local sim = Sim.new{ clients = 6, officers = { 1, 2, 3, 4, 5 }, latency = { 0.05, 0.5 }, seed = 21 }
		sim:setStep(1)
		local leaked = 0
		for i = 1, 6 do
			local c = sim:client(i)
			local tr = c:addon().Transport
			local original = tr.wire
			tr.wire = function(prio, txt, dist, target, done)
				local m = c:addon().Codec:Decode(txt)
				if m and m.t == "REC" and m.s == "timeline" then
					if dist == "GUILD" or (dist == "WHISPER" and tostring(target):find(Sim.nameOf(6), 1, true)) then leaked = leaked + 1 end
				end
				return original(prio, txt, dist, target, done)
			end
		end
		sim:advance(120)
		sim:resetStats()
		local now0 = sim:client(1).E.GetServerTime()
		for e = 1, 30 do
			sim:advance(720)
			local at = sim:client(1).E.GetServerTime()
			for i = 1, 5 do
				local c = sim:client(i):addon()
				c.Timeline:Queue({ { k = "rank", g = Sim.guidOf(100 + e), n = "Member" .. e, a = at - 3600, b = at + i * 3, f = e % 19, t = (e + 1) % 19 } }, at + i * 3)
			end
		end
		sim:advance(900)
		local st = sim:stats()
		local worst, total, stored = 0, 0, {}
		for i = 1, 5 do
			local s = st.perClient[i]
			worst = math.max(worst, s.bytesPerMinute)
			total = total + s.bytesPerMinute
			stored[i] = sim:client(i):addon().Store:Count("timeline")
		end
		T.log(("officer tools: %.0f B/min per officer on average, %.0f at most; records held %s"):format(total / 5, worst, table.concat(stored, "/")))
		eq(leaked, 0, "no REC of the timeline on GUILD or to a member")
		eq(sim:client(6):addon().Store:Count("timeline"), 0)
		truthy(total / 5 < 150, "the average per officer stays under 150 B/min")
		truthy(worst < 2048, "and the busiest client under the 2 KB/min of SPEC-02 §4")
		for i = 1, 5 do
			local events = 0
			for _, e in ipairs(sim:client(i):addon().Timeline:All()) do events = events + 1 end
			eq(events, 30, "officer " .. i .. " reads 30 changes, however many observers saw each")
		end
		local written = 0
		for i = 1, 5 do
			for _, rec in pairs(sim:client(i):addon().Store:Records("timeline")) do
				if rec.author == Sim.guidOf(i) then written = written + #rec.ev end
			end
		end
		T.log(("officer tools: %d events written by the five officers for 30 changes"):format(written))
		-- an officer who writes within the first writer's 5-second batch has not received its record yet: some duplicates are
		-- normal (31 on Windows, 39 on the Linux CI); without the check of confirmed events there would be 150
		truthy(written <= 60, "the first writer wins: " .. written .. " events written for 30 changes")
	end)
end)

describe("the guild security in the traffic budget (SPEC-26 §10, M21.4)", function()
	-- M21.7: the same with the weeks of format 2 (the header and the fields d, pm, rg), about 30% more per week
	local function traffic(v2)
		-- Every officer observes the same 150 active characters for six hours and writes its week as it grows; the week in
		-- progress goes out at most once an hour (every observer's copy of it is kept: SEC-24 trims a closed week, Q220), and
		-- officer 1 sets five labels. Nothing of M21 may leave on GUILD or reach the member (client 6), whose switch is on too.
		local sim = Sim.new{ clients = 6, officers = { 1, 2, 3, 4, 5 }, latency = { 0.05, 0.5 }, seed = 25 }
		sim:setStep(1)
		local leaked, m21 = 0, {}
		for i = 1, 6 do
			m21[i] = 0
			local c = sim:client(i)
			local tr = c:addon().Transport
			local original = tr.wire
			tr.wire = function(prio, txt, dist, target, done)
				local m = c:addon().Codec:Decode(txt)
				if m and m.t == "REC" and (m.s == "secwatch" or m.s == "seclabel") then
					m21[i] = m21[i] + #txt
					if dist == "GUILD" or (dist == "WHISPER" and tostring(target):find(Sim.nameOf(6), 1, true)) then leaked = leaked + 1 end
				elseif m and m.t == "OHELLO" and m.sc then
					m21[i] = m21[i] + #m.sc   -- the summary `sc` (before the codec's compression: an upper bound)
				end
				return original(prio, txt, dist, target, done)
			end
			c:addon().Features.security = true
			c:addon().Features.securityv2 = v2
			c:addon().Security.AUTO = false
		end
		sim:advance(120)
		for i = 1, 5 do truthy(sim:client(i):addon().Security:Start(), "officer " .. i .. " observes") end
		falsy(sim:client(6):addon().Security:Start(), "the member does not")
		sim:resetStats()
		for i = 1, 6 do m21[i] = 0 end
		local CHARS, code = 150, nil
		local function observe(i, hours)
			local a = sim:client(i):addon()
			local Sec = a.Security
			local data = Sec:Data()
			local t = sim:client(i).E.GetServerTime()
			code = Sec.WeekOf(t)
			local w = data.w[code]
			if not w then w = { cov = 0, r = {}, v = v2 and 2 or nil } data.w[code] = w end
			if v2 then w.cd, w.pc, w.pb, w.tz = 127, math.floor(60 * hours * 0.5), 2024, 4 end
			w.cov = math.floor(60 * hours) + i   -- every officer online the whole time; the later ones a minute more
			for k = 1, CHARS do
				local h = math.floor(hours * (1 + k % 3))
				w.r[Sim.guidOf(200 + k)] = Sec.Encode({ c = k % 2, h2 = k % 4 == 0 and h or 0, h3 = h, h4 = math.floor(h / 2),
					m = 20 * h + k % 11, zc = 5 * h, zw = 15 * h + k % 11, g = (k % 5) * h, l0 = 20 + k % 40, l1 = 20 + k % 40 + h % 2,
					zt = k % 13, zq = 5 * h, d = v2 and (k % 3 + 4 * (k % 2) + 16 * 3) or nil, pm = v2 and 7 * h or nil,
					rg = v2 and "2c3" .. ("2d1"):rep(k % 2) or nil }, Sec.FIELDS)
			end
			a.SecurityScore:AfterRead(t)
		end
		local minutes = 6 * 60
		for minute = 1, minutes do
			sim:advance(60)
			if minute % 10 == 0 then for i = 1, 5 do observe(i, minute / 60) end end
			if minute == 120 then
				local SS = sim:client(1):addon().SecurityScore
				for k = 1, 5 do truthy(SS:SetLabel(Sim.guidOf(200 + k), k == 5 and "malicious" or "suspected", k == 5 and "Mock reason" or nil)) end
			end
		end
		sim:advance(900)
		local st = sim:stats()
		local worst, total, own = 0, 0, 0
		for i = 1, 5 do
			worst = math.max(worst, st.perClient[i].bytesPerMinute)
			total = total + m21[i]
		end
		local elapsed = (minutes * 60 + 900) / 60
		local perOfficer = total / 5 / elapsed
		local held = {}
		for i = 1, 6 do
			local S = sim:client(i):addon().Store
			local observers = {}
			for _, rec in pairs(S:Records("secwatch")) do
				if rec.wk == code then observers[#observers + 1] = rec.author end
			end
			table.sort(observers)
			held[i] = ("%d/%d"):format(#observers, S:Count("seclabel"))
		end
		T.log(("guild security: %.0f B/min per officer on average for M21, busiest client %.0f B/min in all; held (weeks/labels) %s"):format(
			perOfficer, worst, table.concat(held, " ")))
		eq(leaked, 0, "no REC of M21 on GUILD or to the member")
		eq(sim:client(6):addon().Store:Count("secwatch"), 0, "the member holds no observation")
		eq(sim:client(6):addon().Store:Count("seclabel"), 0, "nor a label")
		truthy(perOfficer < 100, "the average per officer stays under 100 B/min: " .. perOfficer)
		truthy(worst < 2048, "the busiest client under the 2 KB/min of SPEC-02 §4: " .. worst)
		for i = 1, 5 do
			local S = sim:client(i):addon().Store
			local observers = {}
			for _, rec in pairs(S:Records("secwatch")) do if rec.wk == code then observers[rec.author] = true end end
			for j = 1, 5 do truthy(observers[Sim.guidOf(j)], "officer " .. i .. " holds the week of officer " .. j) end
			eq(held[i], held[1], "officer " .. i .. " holds what officer 1 holds")
			eq(S:Count("seclabel"), 5, "officer " .. i .. " has the five labels")
			eq(sim:client(i):addon().SecurityScore:Label(Sim.guidOf(205)).label, "malicious")
		end
	end

	it("five officers who share a week of 150 characters stay under 100 B/min each, on OFFICER only; a member gets nothing", function()
		traffic(false)
	end)

	it("the same with the weeks of format 2: the header and the fields d, pm and rg stay under 100 B/min each (M21.7)", function()
		traffic(true)
	end)
end)
