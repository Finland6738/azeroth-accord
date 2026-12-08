-- The manifest of sync v2 (M25.4; SPEC-28 §4 SYN-10, §8 SYN-51/52, §9 SYN-61/64): per author and set a row with the
-- record count, the latest time and a 128-bit fingerprint. The canonical form, the leaves and rows, which sets are
-- covered, the incremental update, the saved table, the work in slices under the executor's cap, and, in the simulator,
-- the same manifest on clients that hold the same records.
local function A() return AzerothAccord end
local function M() return AzerothAccord.Manifest end
local function S() return AzerothAccord.Store end
local function Ex() return AzerothAccord.Executor end

local ME, BOB, ANN = "Player-1-0000A001", "Player-1-0000B002", "Player-1-0000B003"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = ME, rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = BOB, rank = 3, online = true, class = "MAGE", level = 60 },
		{ name = "Ann", guid = ANN, rank = 3, online = true, class = "PRIEST", level = 60 },
	} }
end

-- A record put straight into the store table (the manifest only reads the store; the trust rules are not under test).
local function hold(set, rec)
	S():Records(set)[rec.id] = rec
	return rec
end

local function recipes(author, skill, count, rev, t)
	local ids = {}
	for i = 1, count do ids[i] = 10000 + i * 7 end
	return { id = author .. ":" .. skill, author = author, char = author, skillLine = skill, rev = rev or 1,
		time = t or (GetServerTime() - 3600), rank = 300, maxRank = 300, name = "Skill" .. skill, ids = ids }
end

local function contacts(author, tag, rev)
	return { id = author, author = author, rev = rev or 1, time = GetServerTime() - 600, battleTag = tag }
end

-- Starts the manifest by hand (the harness keeps it off) and runs its jobs whole.
local function compute()
	M().AUTO = true
	truthy(M():Start(), "a guild to compute")
	Ex():Flush()
	truthy(M():IsReady(), "every row computed")
end

local function rowCount()
	local n = 0
	for _ in pairs(M():Rows()) do n = n + 1 end
	return n
end

describe("the canonical form and the hashes", function()
	before_boot(guild)

	it("does not depend on the order of the keys and spells numbers one way", function()
		local a = { id = "x", rev = 2, time = 1767225600, list = { 3, 2, 1 }, map = { b = 1, a = true, [5] = "five" } }
		local b = { map = { [5] = "five", a = true, b = 1 }, list = { 3, 2, 1 }, time = 1767225600, rev = 2, id = "x" }
		eq(M().Canonical(a), M().Canonical(b))
		eq(M().Canonical(5), "n5;")
		eq(M().Canonical(-0), "n0;")
		eq(M().Canonical(1767225600), "n1767225600;", "a big integer without an exponent")
		eq(M().Canonical(0.1), "n0.10000000000000001;", "17 digits for a fraction")
		eq(M().Canonical("ab"), "s2:ab")
		ne(M().Canonical({ a = "1" }), M().Canonical({ a = 1 }), "a string and a number differ")
		ne(M().Canonical({ 1, 2 }), M().Canonical({ 2, 1 }))
	end)

	it("sorts strings by bytes, never by the client's language", function()
		truthy(M().StrLess("B", "a"), "upper case before lower case, as bytes")
		truthy(M().StrLess("Z", "\195\169"), "a byte over 127 after ASCII")
		truthy(M().StrLess("ab", "abc"))
		falsy(M().StrLess("abc", "abc"))
		eq(M().Canonical({ a = 1, B = 2, ["\195\169"] = 3 }), "{s1:Bn2;s1:an1;s2:\195\169n3;}")
	end)

	it("gives the same leaf after the network's CBOR", function()
		local rec = { id = "Player-1-0000B002:197", author = BOB, rev = 3, time = 1767225600, ratio = 0.375,
			ids = { 11, 12, 13 }, flags = { open = true, by = "Bob" }, empty = {} }
		local C = A().Compat
		local back = C.CBOR.Decode(C.CBOR.Encode(rec))
		eq(M().Leaf("recipes", back), M().Leaf("recipes", rec))
		local leaf = M().Leaf("recipes", rec)
		matches(leaf, "^%x+$")
		eq(#leaf, 32, "128 bits")
		ne(M().Leaf("contacts", rec), leaf, "the set is part of the leaf")
		local other = C.CBOR.Decode(C.CBOR.Encode(rec))
		other.ratio = 0.5
		ne(M().Leaf("recipes", other), leaf)
	end)

	it("hashes in slices the same as whole", function()
		local text = string.rep("0123456789abcdef", 300)   -- 4800 bytes: 76 blocks
		local calls = 0
		local sliced = A().Hash.SHA256(text, function() calls = calls + 1 end)
		eq(sliced, A().Hash.SHA256(text))
		eq(calls, 76, "one call after every 64-byte block")
	end)

	it("combines the leaves in one order whatever order they come in", function()
		local x = M().Combine("recipes", BOB, { "bb", "aa", "cc" })
		eq(M().Combine("recipes", BOB, { "cc", "bb", "aa" }), x)
		ne(M().Combine("recipes", BOB, { "aa", "bb" }), x, "the records are part of it")
		ne(M().Combine("recipes", ANN, { "bb", "aa", "cc" }), x, "and the author")
		eq(#x, 32)
	end)
end)

describe("the rows of a client", function()
	before_boot(guild)

	it("keeps one row per author and set with the count, the latest time and the fingerprint", function()
		local t0 = GetServerTime()
		hold("recipes", recipes(BOB, 171, 20, 1, t0 - 500))
		hold("recipes", recipes(BOB, 197, 10, 2, t0 - 100))
		hold("recipes", recipes(ANN, 171, 5, 1, t0 - 300))
		hold("contacts", contacts(BOB, "Bob#1"))
		compute()
		eq(rowCount(), 3)
		local row = M():Row(BOB, "recipes")
		truthy(row)
		eq(row.n, 2)
		eq(row.t, t0 - 100)
		eq(row.a, BOB)
		eq(row.s, "recipes")
		matches(row.f, "^%x+$")
		eq(#row.f, 32)
		eq(M():Row(ANN, "recipes").n, 1)
		eq(M():Row(BOB, "contacts").n, 1)
		local leaves = {}
		for _, id in ipairs({ BOB .. ":171", BOB .. ":197" }) do leaves[#leaves + 1] = M().Leaf("recipes", S():Get("recipes", id)) end
		eq(row.f, M().Combine("recipes", BOB, leaves), "the row is the hash of its leaves")
	end)

	it("follows the store's writes: only the leaf and the row that changed", function()
		hold("recipes", recipes(BOB, 171, 20))
		hold("recipes", recipes(ANN, 171, 20))
		compute()
		local bob, ann = M():Row(BOB, "recipes").f, M():Row(ANN, "recipes").f
		local made = M():Stats().leaves
		-- this client's own write, through the store
		truthy(S():Put("contacts", ME, { battleTag = "Tester#1" }))
		Ex():Flush()
		truthy(M():IsReady())
		eq(M():Row(ME, "contacts").n, 1)
		eq(M():Stats().leaves, made + 1, "one leaf made")
		-- a newer revision of Bob's record arrives
		local rec = recipes(BOB, 171, 21, 2)
		hold("recipes", rec)
		A().Bus:Emit("STORE_CHANGED", "recipes", rec.id, "remote")
		Ex():Flush()
		ne(M():Row(BOB, "recipes").f, bob, "Bob's row changed")
		eq(M():Row(ANN, "recipes").f, ann, "Ann's did not")
		eq(M():Stats().leaves, made + 2)
	end)

	it("checks every record again when the store changed under it, and makes again only what changed", function()
		hold("recipes", recipes(BOB, 171, 20))
		hold("recipes", recipes(BOB, 197, 20))
		hold("recipes", recipes(ANN, 171, 20))
		compute()
		local made = M():Stats().leaves
		-- retention or a member who left: records go without STORE_CHANGED, then the sync is told
		S():Records("recipes")[BOB .. ":197"] = nil
		S():Records("recipes")[ANN .. ":171"] = nil
		A().Sync:Invalidate()
		Ex():Flush()
		truthy(M():IsReady())
		eq(M():Stats().leaves, made, "no leaf made again")
		eq(M():Row(BOB, "recipes").n, 1)
		isNil(M():Row(ANN, "recipes"), "a row without records goes")
		-- recomputed from nothing: the same rows
		local before = {}
		for k, row in pairs(M():Rows()) do before[k] = row.f end
		truthy(M():Recompute())
		Ex():Flush()
		for k, row in pairs(M():Rows()) do eq(row.f, before[k], k) end
		eq(rowCount(), 1)
	end)

	it("covers the shared sets only: no officer tool, no short-lived set, officers' records in a row of their own", function()
		hold("ocfg", { id = "tiers", author = ME, rev = 1, time = GetServerTime() - 60, tiers = { 7, 14, 30, 60 } })
		hold("bank", { id = ME .. ":t1", author = ME, rev = 1, time = GetServerTime() - 60, kind = "tab", tab = 1,
			restricted = true, items = {} })
		hold("bank", { id = ME .. ":money", author = ME, rev = 1, time = GetServerTime() - 60, kind = "money", money = 5 })
		hold("contacts", contacts(BOB, "Bob#1"))
		compute()
		falsy(M().Covers("ocfg"), "an officer tool stays on today's model (SYN-14)")
		falsy(M().Covers("groups"), "a short-lived set is never carried")
		falsy(M().Covers("secwatch"), "a set with admit keeps only some copies")
		truthy(M().Covers("likes"), "an append-only set is covered")
		truthy(M().Covers("bankreq"), "a set with its own order is covered")
		isNil(M():Row(ME, "ocfg"))
		eq(M():Row(ME, "bank!").n, 1, "the officers' tab")
		eq(M():Row(ME, "bank").n, 1, "the money every member may hold")
		eq(rowCount(), 3)
	end)

	it("leaves out what retention drops", function()
		local t = GetServerTime()
		hold("coplay", { id = BOB .. ":20250101", author = BOB, observer = BOB, rev = 1, time = t - 100 * 86400, day = 20250101,
			pairs = {} })
		hold("contacts", { id = ANN, author = ANN, rev = 2, time = t - 61 * 86400, del = true })
		hold("contacts", contacts(BOB, "Bob#1"))
		compute()
		isNil(M():Row(BOB, "coplay"), "co-play older than 90 days")
		isNil(M():Row(ANN, "contacts"), "a deletion older than 60 days")
		eq(rowCount(), 1)
	end)

	it("keeps its leaves in a table of its own across a /reload, never in the store", function()
		hold("recipes", recipes(BOB, 171, 40))
		hold("contacts", contacts(BOB, "Bob#1"))
		compute()
		local before = {}
		for k, row in pairs(M():Rows()) do before[k] = row.f end
		local storeText = A().Compat.CBOR.Encode(S():Records("recipes"))
		truthy(AzerothAccordSyncDB and AzerothAccordSyncDB.guilds, "the saved table")
		Mock.Reload()
		M().AUTO = true
		M():Start()
		Ex():Flush()
		truthy(M():IsReady())
		eq(M():Stats().leaves, 0, "nothing hashed again after the reload")
		for k, row in pairs(M():Rows()) do eq(row.f, before[k], k) end
		eq(A().Compat.CBOR.Encode(S():Records("recipes")), storeText, "the store unchanged")
		for _, rec in pairs(S():Records("recipes")) do isNil(rec.leaf) isNil(rec.f) end
	end)

	it("does nothing while switched off (the offline tests)", function()
		M().AUTO = false
		hold("contacts", contacts(BOB, "Bob#1"))
		A().Bus:Emit("STORE_CHANGED", "contacts", BOB, "remote")
		eq(Ex():Count("check"), 0)
		eq(rowCount(), 0)
	end)
end)

-- The cost of SHA-256 is the real client's (M25.S: about 4.8 ms per KB, 0.3 ms per 64-byte block): a clock the test moves
-- by 0.3 ms at every block hashed. The offline `bit` library is plain arithmetic, about ten times slower than the client's,
-- so the machine's own clock would measure the mock, not the game.
describe("the work in slices under the executor's cap", function()
	before_boot(guild)

	it("computes a store of big records over many frames, no step over the cap by more than one block", function()
		local BLOCK = 0.3
		local now, real, hash = 1000, debugprofilestop, A().Hash.SHA256
		debugprofilestop = function() return now end
		A().Perf.GUARD = false
		local blocks = 0
		A().Hash.SHA256 = function(msg, y)
			return hash(msg, function()
				blocks = blocks + 1
				now = now + BLOCK
				if y then y() end
			end)
		end
		local authors = { BOB, ANN }
		for i = 1, 14 do authors[#authors + 1] = ("Player-1-%08X"):format(0xC000 + i) end
		for _, guid in ipairs(authors) do
			hold("recipes", recipes(guid, 171, 400))   -- about 3 KB of canonical text
			hold("recipes", recipes(guid, 197, 150))
		end
		hold("recipes", recipes(BOB, 333, 1500))      -- one record of about 11 KB
		Ex():Reset()
		M().AUTO = true
		M():ResetStats()
		truthy(M():Recompute())
		local frames, other = 0, nil
		while not M():IsReady() and frames < 20000 do
			Mock.Advance(0.1)
			frames = frames + 1
			if frames == 5 then   -- another check while the manifest is under way: it does not wait for the whole manifest
				Ex():Run("check", "other", function() other = frames end)
			end
		end
		debugprofilestop, A().Hash.SHA256 = real, hash
		A().Perf.GUARD = true
		truthy(M():IsReady(), "done")
		eq(rowCount(), #authors)
		local st, s = Ex():Stats(), Ex():Stats().byLabel.manifest
		local ms = M():Stats()
		local kb = (ms.leafBytes + ms.rowBytes) / 1024
		T.log(("manifest of %d records, %.1f KB hashed (%d blocks): in the real client about %.0f ms of SHA-256, %d frame(s) at the cap of %.1f ms (%.1f s at 60 fps); %d step(s), worst %.2f ms; %d job(s)"):format(
			ms.leaves, kb, blocks, blocks * BLOCK, frames, Ex().CAP, frames / 60, s.steps, s.worst, ms.jobs))
		truthy(s.worst <= Ex().CAP + BLOCK + 1e-6, ("worst step %.2f ms: the cap plus at most one block"):format(s.worst))
		truthy(frames * (Ex().CAP + BLOCK) >= blocks * BLOCK, "the work is spread: never more than the cap and one block a frame")
		truthy(ms.jobs > 1, "the work is handed over in jobs of JOB_MS")
		truthy(other and other < frames, "another check ran before the manifest was done")
		eq(st.errors, 0)
	end)
end)

-- The simulator: clients that write their own records and sync them (today's protocol, unchanged) end with the same
-- manifest, also after a logout and login and after a new revision.
describe("the manifest in the simulator", function()
	local CLIENTS, DAYS = 4, 6

	local function rowsOf(c)
		local out = {}
		for key, row in pairs(c:addon().Manifest:Rows()) do out[key] = row.n .. "|" .. row.t .. "|" .. row.f end
		return out
	end

	local function allEqual(sim)
		local first
		for i = 1, sim:count() do
			local c = sim:client(i)
			if c.online then
				if not c:addon().Manifest:IsReady() then return false end
				local rows = rowsOf(c)
				if not first then first = rows
				else
					for k, v in pairs(first) do if rows[k] ~= v then return false end end
					for k in pairs(rows) do if first[k] == nil then return false end end
				end
			end
		end
		return true
	end

	it("is the same on clients that hold the same records", function()
		local sim = Sim.new{ clients = CLIENTS, officers = { 1 }, latency = { 0.05, 0.3 }, seed = 29, manifest = true }
		for i = 1, CLIENTS do
			local c = sim:client(i)
			local St = c:addon().Store
			truthy(St:Put("accounts", c:guid(), { token = "T" .. i, chars = { { guid = c:guid() } } }))
			truthy(St:Put("contacts", c:guid(), { battleTag = c.name .. "#" .. i }))
			local a, b = c:guid(), Sim.guidOf(i % CLIENTS + 1)
			if a > b then a, b = b, a end
			for k = 1, DAYS do
				local d = 20251200 + k
				truthy(St:Put("coplay", c:guid() .. ":" .. d, { observer = c:guid(), day = d, pairs = { [a .. ":" .. b] = 5 + k } }))
			end
		end
		truthy(sim:advanceUntil(function() return allEqual(sim) and next(rowsOf(sim:client(1))) ~= nil
			and (function() local n = 0 for _ in pairs(rowsOf(sim:client(1))) do n = n + 1 end return n == CLIENTS * 3 end)()
		end, 20 * 60), "every client holds the same rows (3 sets of each author)")
		local row = sim:client(2):addon().Manifest:Row(Sim.guidOf(3), "coplay")
		eq(row.n, DAYS)

		-- a logout and a login: the saved leaves are used, the rows stay equal
		local c3 = sim:client(3)
		c3:logout()
		sim:advance(60)
		c3:login()
		truthy(sim:advanceUntil(function() return allEqual(sim) end, 10 * 60), "the same again after the login")
		eq(c3:addon().Manifest:Stats().leaves, 0, "nothing hashed again at the login")

		-- a new revision of one record: every client's row of that author changes the same way
		local before = sim:client(1):addon().Manifest:Row(Sim.guidOf(4), "contacts").f
		truthy(sim:client(4):addon().Store:Put("contacts", Sim.guidOf(4), { battleTag = "New#4" }))
		truthy(sim:advanceUntil(function()
			local r = sim:client(1):addon().Manifest:Row(Sim.guidOf(4), "contacts")
			return r and r.f ~= before and allEqual(sim)
		end, 10 * 60), "the change reached every manifest")
	end)
end)
