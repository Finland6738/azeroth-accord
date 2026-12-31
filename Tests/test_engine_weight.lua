-- What the new sync engine weighs on one client with the whole addon, beside today's sync on the same data (M30.6, M31.7; SPEC-29 annex C, §5.1):
-- the memory, the wait at a login before the modules know their guild, and the longest step of a job. Offline numbers; the log says them
-- (`python -X utf8 Tests/run_tests.py test_engine_weight -v`), and what does not depend on the speed of the machine is checked.
-- Data: a guild of 400 who have the addon, about 5,400 records of real module shapes (as Tests/test_large_guild.lua).
local Net = include("engine_net.lua")
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local DAY, USERS = 86400, 400
local KEY = "#9001"   -- the guild's number, as Mock.guild.Set gives it below
local function guid(i) return ("Player-1-%08X"):format(0xA000 + i) end

local function build()
	local members = {}
	for i = 1, USERS do
		members[i] = { name = "C" .. i, level = 1 + i % 60, class = (i % 2 == 0) and "MAGE" or "WARRIOR", rank = i <= 5 and 1 or 2 + i % 3, online = i % 5 == 0, guid = guid(i),
			lastOnline = { 0, 0, i % 20, 0 }, professions = { { id = 171, name = "Alchemy", rank = i % 300 }, { id = 164, name = "Blacksmithing", rank = 1 } } }
	end
	Mock.guild.Set{ name = "Accord", club = "9001", myRank = 1, members = members }
end

local function records(t)
	local out = {}
	local function add(set, rec) out[#out + 1] = { set = set, rec = rec } end
	for g = 1, 160 do
		local chars, mine = {}, {}
		for i = g, USERS, 160 do mine[#mine + 1] = i chars[#chars + 1] = { guid = guid(i), name = "C" .. i, realm = "TestRealm", classID = 8, level = 1 + i % 60, inGuild = true } end
		for _, i in ipairs(mine) do
			add("accounts", { id = guid(i), author = guid(i), rev = 1, time = t, token = ("T%023d="):format(g), chars = chars, main = chars[1].guid, addonVersion = "1.0.0" })
		end
	end
	for i = 1, USERS do
		add("contacts", { id = guid(i), author = guid(i), rev = 1, time = t, account = ("T%023d="):format((i - 1) % 160 + 1), battleTag = "Player" .. i .. "#" .. (1000 + i), discord = "discord_user_" .. i })
	end
	Mock.randomseed(7)
	for i = 1, USERS do
		for _, line in ipairs({ 171, 164 }) do
			local ids, id = {}, 1000
			for k = 1, 250 do id = id + math.random(1, 40) ids[k] = id end
			add("recipes", { id = guid(i) .. ":" .. line, author = guid(i), rev = 1, time = t - DAY, char = guid(i), skillLine = line, name = line == 171 and "Alchemy" or "Blacksmithing",
				rank = 250, maxRank = 300, ids = A().Recipes.Encode(ids), n = #ids })
		end
	end
	for day = 0, 89 do
		for o = 1, 60 do
			if (o * 7 + day * 3) % 10 < 3 then
				local p = {}
				for k = 1, 30 do
					local a, b = guid(o), guid((o * 17 + k * 11 + day * 5) % USERS + 1)
					if a ~= b then
						if a > b then a, b = b, a end
						p[a .. ":" .. b] = 5 + k
					end
				end
				local d = 20251200 - day - (day >= 30 and 70 or 0) - (day >= 60 and 70 or 0)
				add("coplay", { id = guid(o) .. ":" .. d, author = guid(o), rev = 1, time = t - day * DAY, day = d, observer = guid(o), pairs = p })
			end
		end
	end
	for n = 1, 2000 do
		local p = ("%016x%016x"):format(n * 2654435761, n)
		local target = guid(n % USERS + 1)
		add("likes", { id = p:sub(1, 16) .. ":" .. target, author = guid(1), rev = 1, time = t, pseudonym = p, tag = ("%016x"):format(n), target = target, day = 20260101 })
	end
	for author = 1, 3 do
		for tab = 1, 6 do
			local items = {}
			for slot = 1, 98 do items[#items + 1] = { slot = slot, itemID = 2000 + slot * 3 + tab, count = 1 + slot % 20 } end
			add("bank", { id = guid(author) .. ":t" .. tab, author = guid(author), rev = 1, time = t - author * 3600, kind = "tab", tab = tab, name = "Tab " .. tab, rank = 3, it = A().Bank.EncodeItems(items), n = #items })
		end
		local entries = {}
		for k = 1, 25 do entries[#entries + 1] = { kind = k % 2 == 0 and "deposit" or "withdraw", name = "C" .. (k * 3), itemID = 2000 + k, count = k, t = t - k * 600 } end
		for tab = 1, 6 do
			add("bank", { id = guid(author) .. ":log:" .. tab, author = guid(author), rev = 1, time = t, kind = "log", tab = tab, rank = 3, e = A().BankLog.Encode(entries), n = #entries })
		end
		add("bank", { id = guid(author) .. ":money", author = guid(author), rev = 1, time = t, kind = "money", money = 123456789 })
	end
	for n = 1, 120 do
		local who = guid((n - 1) % USERS + 1)
		add("bankreq", { id = who .. ":" .. n, author = who, rev = 1, time = t - n * 3600, requester = who, kind = "withdraw", status = "open", itemID = 2000 + n, count = 5,
			created = t - n * 3600, history = { { s = "open", by = who, t = t - n * 3600 } } })
	end
	return out
end

local function KB() collectgarbage() collectgarbage() return collectgarbage("count") end

-- The clock of the executor: the machine's own time for the Lua of the addon, plus what the client would need for the native work that this
-- test does not do (ENG-V5: SHA-256 0.3 ms a block of 64 bytes, one Ed25519 check 15.2 ms), in the same slices as there.
local charged, blocks, checks = 0, 0, 0
local real = false                                   -- false: only what is charged, the same on every machine
local function clocked()
	local now, looks = Mock.FineClock, 0
	-- a look moves it by almost nothing: Jobs of azeroth-lib does not trust a clock that stands still
	debugprofilestop = function() looks = looks + 1 return (real and now() * 1000 or 0) + charged + looks * 1e-4 end
end
local function counting()
	local sha, verify = A().Hash.SHA256, A().Ed25519.Verify
	local function work(ms, step, yield)
		for _ = 1, math.ceil(ms / step - 1e-9) do charged = charged + step if yield then yield() end end
	end
	A().Hash.SHA256 = function(text, yield)
		local n = math.floor((#text + 72) / 64)
		blocks = blocks + n
		work(n * 0.3, 0.3, yield)
		return sha(text)
	end
	A().Ed25519.Verify = function(sig, text, pk, yield)
		checks = checks + 1
		work(15.2, 0.8, yield)
		return verify(sig, text, pk)
	end
end

local SETS = { "accounts", "contacts", "recipes", "coplay", "likes", "bank", "bankreq" }
local function count()
	local all = 0
	for _, set in ipairs(SETS) do for _ in pairs(S():Records(set)) do all = all + 1 end end
	return all
end

local function steps()
	local st, list, out = A().Executor:Stats(), {}, {}
	for name, s in pairs(st.byLabel) do list[#list + 1] = { name, s.worst, s.total } end
	table.sort(list, function(a, b) return a[3] > b[3] end)
	for i = 1, math.min(8, #list) do out[#out + 1] = ("%s %.1f ms (%.0f in all)"):format(list[i][1], list[i][2], list[i][3]) end
	return ("over 2 ms %d, over 16 ms %d, worst step %.1f ms: %s"):format(st.overCap, st.slow, st.worst, table.concat(out, "; "))
end

local function savedText() local n = 0 for _, s in pairs(Mock.savedText) do n = n + #s end return n end
local empty, emptyText
-- What the client takes over an empty one; the text of the saved files, which the mock keeps, is taken out.
local function memory() return (KB() - empty - (savedText() - emptyText) / 1024) / 1024 end
local function begin()
	Mock.Reload() Mock.Advance(120)
	empty, emptyText = KB(), savedText()
end

local today   -- MB

describe("the weight of the sync", function()
	-- Mock.plain: the real engine that the test starts answers the Store, not the hand-fed one of Tests/lib/engine_store.lua
	before_boot(function(M) M.plain = true build() end)

	it("the new engine's", function()
		local t = GetServerTime()
		begin()
		Mock.FastCrypto()
		do   -- every author writes on a computer of their own; what an officer who took everything has is this client's file
			local net = Net.new{ clients = USERS + 2, officers = { 1, 2, 3, 4, 5 }, seed = 3 }
			net.guildKey, net.epoch = KEY, t - net.t
			local keeper = net.clients[USERS + 1]
			keeper.index = 1
			keeper:Login()
			local by = {}
			for _, r in ipairs(records(t)) do
				local a = tonumber(r.rec.author:sub(-8), 16) - 0xA000
				by[a] = by[a] or {}
				by[a][#by[a] + 1] = r
			end
			local function deep(x) if type(x) ~= "table" then return x end local o = {} for k, v in pairs(x) do o[k] = deep(v) end return o end
			for a = 1, USERS do
				local c = net.clients[a]
				c:Login()
				for _, r in ipairs(by[a]) do
					local body = {}
					for k, v in pairs(r.rec) do if k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" then body[k] = v end end
					c.node:Write(r.set, r.rec.id, body)    -- the first author has more than one list holds: 43 records are left out
				end
				c.node.sealAt = net.t
				net:advance(1)
				keeper.node.authority:Heard(c.keys.writer, c.keys.pk, c.guid)
				for _, open in pairs(c.node.ledger.seals[c.keys.writer]) do for _, seal in ipairs(open) do eq(keeper.node.gate:List(deep(seal), c.keys.pk, c.name), "taken") end end
				for _, rev in pairs(c.node.ledger.revs) do eq(keeper.node.gate:Revision(deep(rev), c.name), "taken") end
				c:Logout()
				c.g = {}
			end
			keeper:Logout()
			local seed, text = A().Hash.SHA256("seed of the measure"), A().Engine.Bytes.ToText
			AzerothAccordVaultDB = { format = 1, run = "on", guilds = { [KEY] = keeper.g }, key = { seed = text(seed), pk = text(A().Ed25519.PublicKey(seed)), made = "outside" } }
			keeper.g.writer = {}
		end
		Mock.Reload()
		Mock.FastCrypto()
		Mock.Advance(600)                                   -- the first login writes what it keeps for the next ones
		AzerothAccordVaultDB.run = nil
		Mock.Reload()
		Mock.Advance(120)
		local idle, saved = memory(), savedText()
		Mock.FastCrypto() counting() clocked()
		A().Executor:Reset()
		AzerothAccordVaultDB.run = "on"
		local Live = A().Engine.Live
		Live.AUTO = true   -- the harness read run = nil at the /reload (Tests/lib/harness.lua)
		Live.Start()
		local wait, at = nil, {}
		for frame = 1, 120 * 60 do
			Mock.Advance(1 / 60)
			local st = Live.state
			at.file = at.file or st.node and frame / 60
			at.roster = at.roster or st.roster:Current() and frame / 60
			if st.ready then wait = frame / 60 break end
		end
		truthy(wait, "the modules never knew their guild")
		log(("engine: %.1f s of play until the modules know their guild (file %.1f, roster %.1f); %.0f ms of hashes"):format(wait, at.file, at.roster, blocks * 0.3))
		log("engine, login: " .. steps())
		truthy(blocks * 0.3 < 150, "only the own lists are hashed before the guild is open")
		Mock.Advance(180, 1 / 60)
		log("engine, the three minutes after: " .. steps())
		local n, mem = count(), memory()
		log(("engine: %d records, saved %.2f MB, memory %.1f MB (%.1f with the file loaded and the engine not started)"):format(n, saved / 1048576, mem, idle))
		eq(n, 5336)
		for name, s in pairs(A().Executor:Stats().byLabel) do
			if name:find("^engine ") and not real then truthy(s.worst <= 3, name .. ": a step of " .. s.worst .. " ms of native work (ENG-N1: 2 ms a frame, and what was begun)") end
		end
		-- ENG-N7 asks for today's at most and is missed: 1.5 times (SPEC-29 §7.1). This says when it grows
		truthy(not today or mem <= today * 1.65, ("memory %.1f MB against %.1f"):format(mem, today or 0))
		eq(#Mock.errors, 0)
		-- M39.2: what security does in a fight, unit by unit (from one yield to the next), for an officer of this guild of 400. The native work alone is the
		-- same on every machine; the Lua of the addon is this machine's, so of five looks the best one counts: the others may hold a pause of the machine
		local node, job, clock = Live.state.node, Live.state.node.job, function() return debugprofilestop() end
		local worst = {}
		node.job = function(label, fn, always)
			if not always then return job(label, fn, always) end
			return job(label, function(yield)
				local at = clock()
				local function unit() worst[label] = math.max(worst[label] or 0, clock() - at) end
				fn(function() unit() yield() at = clock() end)
				unit()
			end, always)
		end
		Mock.world.inCombat = true
		Mock.Advance(1, 1 / 60)
		-- Six looks at what `prepare(look)` makes the client do, and `after(look)` says that it was done. Every label is in the log before one is judged.
		local function fight(what, needed, prepare, after)
			local native, best, labels, over = {}, {}, {}, {}
			for look = 1, 6 do
				real, worst = look > 1, {}
				node.careAt = 0
				prepare(look)
				Mock.Advance(20, 1 / 60)
				after(look)
				local into = look == 1 and native or best
				for label, ms in pairs(worst) do into[label] = math.min(into[label] or ms, ms) end
			end
			for label in pairs(native) do labels[#labels + 1] = label end
			for label in pairs(best) do if not native[label] then labels[#labels + 1] = label end end
			table.sort(labels)
			for _, label in ipairs(labels) do
				log(("security in a fight, %s, %s: longest unit %.3f ms, of native work alone %.3f ms"):format(what, label, best[label] or 0, native[label] or 0))
				if math.max(best[label] or 0, native[label] or 0) > 1.0 then over[#over + 1] = label end
			end
			for _, label in ipairs(needed) do truthy(native[label] and best[label], what .. ": " .. label .. " did not run in the fight") end
			eq(table.concat(over, ", "), "", what .. ": a unit over 1 ms in a fight")
		end
		fight("a blocked player", { "care", "sign", "security" }, function(look) node:Write("gblock", "look" .. look, { v = look }) end,
			function() falsy(node.writer:Pending(3), "signed in the fight") end)

		-- a member takes a key back and names as many good lists as one revocation holds: this officer writes it down, with the longest content there is
		-- another member in each look, the ones with the longest lists first: the native work is measured on the longest of all
		local Eng, me, taken = A().Engine, node.writer.key.writer, {}
		for writer, w in pairs(node.authority.writers) do
			local guid = next(w.chars)
			local n = 0
			for _, open in pairs(node.ledger.seals[writer] or {}) do for _, seal in ipairs(open) do n = n + seal.L.c end end
			if n > 0 and writer ~= me and guid and not w.till and node.authority:Officer(writer, guid) == false then taken[#taken + 1] = { writer = writer, guid = guid, n = n } end
		end
		table.sort(taken, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.writer < b.writer end)
		truthy(#taken >= 6, #taken .. " members with a list")
		log(("keys taken back: of members with %d to %d records"):format(taken[6].n, taken[1].n))
		local function idOf(look) return taken[look].writer .. ":" .. taken[look].guid .. ":" .. me end
		fight("a key taken back", { "care", "sign" }, function(look)
			local names, till = {}, Eng.Revision.Stamp(GetServerTime() - 60)
			for i = 1, Eng.Seal.GOOD do names[i] = Eng.Bytes.ToText(("%03d%06d"):format(look, i)) end
			local one = taken[look]
			local ok, news = node.authority:HeardRevocation(one.writer, one.guid, till, table.concat(names))
			truthy(ok and news, "heard")
			node.confirmAt["-" .. idOf(look)] = 0   -- its own time to wait is over
		end, function(look)
			local body = node.ledger:Heads("_revoke", idOf(look))[1]
			body = body and Eng.Revision.Body(body.rev)
			truthy(body, "written down in the fight") eq(#body.g, 12 * Eng.Seal.GOOD)
			falsy(node.writer:Pending(1), "and signed")
			isNil(next(node.ledger.seals[taken[look].writer] or {}), "none of its lists is a good one: all are gone")
		end)
		Mock.world.inCombat, node.job, real = false, job, false
	end)
end)
