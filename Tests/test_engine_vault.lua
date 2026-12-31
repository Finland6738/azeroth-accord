-- The new sync engine: the saved file (Engine/Vault.lua; M27.6, SPEC-29 §8.8). It opens at every moment (T11), a damaged part
-- is set aside, a newer file is not touched; and the measures that chose its form (B-D, ENG-N7, ENG-N8, T12): 5,000 records
-- as the present sync saves them, as plain revisions, and with the contents packed.
local World = include("engine_world.lua")
local world, later, bodies = World.new, World.later, World.bodies
local function E() return AzerothAccord.Engine end
local function V() return AzerothAccord.Engine.Vault end
local function deep(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = deep(x) end
	return out
end

describe("the saved file", function()
	it("is not there until somebody opens it, and the present files never change", function()
		Mock.Advance(60)
		isNil(AzerothAccordVaultDB)
		local db, why = V().DB()
		isNil(db) eq(why, "none")
		isNil(V().Guild("Realm/Guild"))
		isNil(AzerothAccordVaultDB)
		local g = V().Guild("Realm/Guild", true)
		for _, part in ipairs({ "seals", "revs", "writer", "keep", "writers", "refused", "waiting", "half" }) do eq(type(g[part]), "table") end
		eq(AzerothAccordVaultDB.format, V().FORMAT)
		Mock.Reload()
		notNil(AzerothAccordVaultDB.guilds["Realm/Guild"])
	end)

	it("of a newer Accord is opened read only", function()
		AzerothAccordVaultDB = { format = 99, guilds = { x = { something = 1 } }, other = true }
		local before = deep(AzerothAccordVaultDB)
		local db, why = V().DB(true)
		isNil(db) eq(why, "newer")
		isNil((V().Guild("x", true)))
		deepEq(AzerothAccordVaultDB, before)
	end)

	it("of an older format is brought up step by step; nonsense is repaired", function()
		V().FORMAT = 3
		V().STEPS = { function(d) d.one = true end, function(d) d.two = d.one end }
		AzerothAccordVaultDB = { format = 1, guilds = {} }
		eq(V().DB().two, true) eq(AzerothAccordVaultDB.format, 3)
		AzerothAccordVaultDB = { guilds = 5 }
		eq(type(V().DB().guilds), "table")
		AzerothAccordVaultDB = { format = 3, guilds = { x = { revs = "broken", seals = 7 } } }
		eq(type(V().Guild("x").revs), "table")
	end)
end)

describe("the check at login", function()
	local function filled()
		local P = world(2)
		for i = 1, 8 do P[1]:write(i) end
		P[2]:pull(P[1], 0)
		P[2]:write(6)
		local g = deep(P[2].ledger.saved)
		return g, P
	end

	it("finds nothing in a good file, in slices", function()
		local g = filled()
		local n = 0
		local out = V().Check(g, function() n = n + 1 end)
		eq(out.lists, 0) eq(out.revisions, 0)
		truthy(n > 20)
	end)

	it("sets aside a damaged list and a damaged revision, and the rest works; the others bring them again", function()
		local g, P = filled()
		local a, b = P[1], P[2]
		local shelf = g.seals[a.key.writer][2]
		local text = shelf[1].L.l[1]
		shelf[1].L.l[1] = text:sub(1, 9) .. (text:sub(10, 10) == "A" and "B" or "A") .. text:sub(11)
		local hurt
		for leaf, rev in pairs(g.revs) do if rev.i == "r6" and rev.w == b.key.writer then rev.b = "{s1:ni999;}" hurt = leaf end end
		g.revs[5] = "x" g.seals.zz = {}
		local out = V().Check(g)
		eq(out.lists, 2) eq(out.revisions, 2)
		isNil(g.revs[hurt]) isNil(g.seals[a.key.writer])
		b.file = World.snapshot(b)
		b.file.ledger = g
		b:boot(b.file)
		eq(bodies(b, 6), "")
		a:pull(b, 0)
		b:pull(a, 0)
		for i = 1, 8 do if i ~= 6 then eq(bodies(b, i), bodies(a, i)) end end
	end)

	it("before the guild is open only the own lists are compared with their fingerprints; the others' after it, and what is damaged goes (M31.7)", function()
		local g, P = filled()
		local a, b = P[1], P[2]
		local list = g.seals[a.key.writer][2][1]
		local text = list.L.l[1]
		list.L.l[1] = text:sub(1, 9) .. (text:sub(10, 10) == "A" and "B" or "A") .. text:sub(11)
		local out = V().Check(g, nil, b.key.writer)
		eq(out.lists, 0) isNil(next(out.hurt), "nothing that stops who reads the file")
		local file = World.snapshot(b)
		file.ledger = g
		b:boot(file)
		g = b.ledger.saved
		local told = {}
		V().Lists(g, nil, function(writer, shelf) told[#told + 1] = writer .. shelf b.ledger:Relist(writer, shelf) end)
		eq(#told, 1) eq(told[1], a.key.writer .. 2)
		isNil(g.seals[a.key.writer][2])
		for _, e in pairs(b.ledger:Entries(a.key.writer, 2)) do error("still listed: " .. e.s) end
		b:pull(a, 0)
		for i = 1, 8 do if i ~= 6 then eq(bodies(b, i), bodies(a, i)) end end
		-- the own one is compared at once, and a list that nobody can read never gets that far
		local own = g.seals[b.key.writer][2][1]
		own.d = ("A"):rep(43)
		g.seals[a.key.writer][1] = { { w = a.key.writer, h = 1 } }
		out = V().Check(g, nil, b.key.writer)
		eq(out.lists, 2) truthy(out.hurt[b.key.writer][2]) truthy(out.hurt[a.key.writer][1])
	end)

	it("looks at every revision in some logins", function()
		V().LEAVES_A_LOGIN = 3
		local g = filled()
		local count = 0
		for _ in pairs(g.revs) do count = count + 1 end
		local seen, real = {}, E().Revision.Leaf
		E().Revision.Leaf = function(rev, ...) seen[rev] = true return real(rev, ...) end
		for _ = 1, math.ceil(count / 3) + 1 do V().Check(g) end
		local n = 0
		for _ in pairs(seen) do n = n + 1 end
		eq(n, count)
	end)

	it("a logout in the middle of any job leaves a file that opens, with everything that was there (T11)", function()
		local P = world(2)
		local a, b = P[1], P[2]
		for i = 1, 8 do a:write(i) end
		b:pull(a, 0) later() b:write(3) b:write(6) b:logout()
		later() a:write(5) a:write(2) a:logout()
		local jobs = 0
		-- every place where a job may pause: the file as the game would write it there
		local function tried(pc, what)
			return function()
				jobs = jobs + 1
				local file = World.copyFile(World.snapshot(pc))
				local out = V().Check(file.ledger)
				eq(out.lists + out.revisions, 0, what)
				local ledger = E().Ledger.New(pc.ledger.host, file.ledger)
				ledger:Load()
				for i = 1, 8 do truthy(#ledger:Heads(World.setOf(i), "r" .. i) > 0, what .. " " .. i) end
			end
		end
		for _, open in pairs(b.ledger.seals[b.key.writer]) do for _, seal in ipairs(open) do a.ledger:AddSeal(seal, tried(a, "a list")) end end
		for leaf, rev in pairs(b.ledger.revs) do if a.ledger:IsListed(leaf, rev) then a.ledger:AddRevision(rev, leaf) end end
		World.state().ends = nil
		later()
		a.writer:Write("recipecat", "r6", { n = 77 }, nil, tried(a, "a write"))
		World.sealAll(a.writer, tried(a, "a signature"))
		a.keep:Sweep(tried(a, "a sweep"))
		truthy(jobs >= 10, jobs)
	end)
end)

-- 5,379 records of the kinds and sizes of the owner's file (SPEC-29, annex A), in the three forms.
describe("the form of the file (B-D)", function()
	local KINDS = { { "accounts", 63, 600 }, { "addons", 63, 1200 }, { "avail", 57, 90 }, { "bank", 96, 900 }, { "contacts", 63, 100 }, { "coplay", 162, 300 },
		{ "gstats", 46, 160 }, { "quests", 60, 1700 }, { "recipes", 178, 200 }, { "timeline", 36, 2900 }, { "likes", 84, 170 } }

	-- What the game writes: one line for each value (the form of a SavedVariables file).
	local function file(v, depth)
		if type(v) ~= "table" then return type(v) == "string" and #v + 2 or #tostring(v) end
		local n = 2
		for k, x in pairs(v) do n = n + (type(k) == "string" and #k + 4 or #tostring(k) + 2) + 4 + file(x, depth + 1) end
		return n
	end
	local function memory(make)
		collectgarbage("collect") collectgarbage("collect")
		local before = collectgarbage("count")
		local v = make()
		collectgarbage("collect") collectgarbage("collect")
		return v, collectgarbage("count") - before
	end

	it("the contents as text: the file under 1.5 times today's, and the memory not over today's", function()
		Mock.FastCrypto()
		local R, S = E().Revision, E().Seal
		local rnd = World.random
		local function body(size)
			local b = {}
			local n = 0
			while n < size do
				local k = rnd(3)
				if k == 1 then b["k" .. n] = rnd(1, 100000) n = n + 16
				elseif k == 2 then b["t" .. n] = ("text %d "):format(rnd(1000000)):rep(3) n = n + 40
				else b["l" .. n] = { rnd(1000), rnd(1000), x = "y" .. rnd(99) } n = n + 40 end
			end
			return b
		end
		local list = {}
		for _, kind in ipairs(KINDS) do
			for i = 1, math.floor(kind[2] * 5379 / 908) do
				list[#list + 1] = { set = kind[1], id = ("Player-1-%08X:%d"):format(i % 360, i), author = ("Player-1-%08X"):format(i % 360), n = i, body = body(kind[3]) }
			end
		end
		local today, todayKB = memory(function()
			local store, leaves = {}, {}
			for _, r in ipairs(list) do
				local rec = deep(r.body)
				rec.id, rec.author, rec.rev, rec.time = r.id, r.author, 12, 1765600000 + r.n
				store[r.set] = store[r.set] or {} store[r.set][r.id] = rec
				leaves[r.set] = leaves[r.set] or {}
				leaves[r.set][r.id] = { ("%032x"):format(r.n), 12, 1765600000 + r.n, r.set .. "\0" .. r.author }   -- AzerothAccordSyncDB
			end
			return { store = store, leaves = leaves }
		end)
		local function engine(packed)
			return function()
				local g, entries = { seals = {}, revs = {} }, {}
				for k, r in ipairs(list) do
					local w = ("%012d"):format(tonumber(r.author:sub(-8), 16))
					local rev = { s = r.set, i = r.id, a = r.author, w = w, t = 1000000 + k, n = 5, b = (R.Canonical(r.body)) }
					local leaf = R.Leaf(rev)
					if not packed then rev.b = deep(r.body) end
					g.revs[leaf] = rev
					local shelf = E().Sets.SHELVES[E().Sets.Get(r.set).shelf]
					local key = w .. shelf
					entries[key] = entries[key] or { w = w, h = shelf }
					table.insert(entries[key], S.Entry(rev, leaf))
				end
				for _, e in pairs(entries) do
					local L = S.Edit(S.EmptyList(), e)
					g.seals[e.w] = g.seals[e.w] or {}
					g.seals[e.w][e.h] = { { w = e.w, h = e.h, t = 2 ^ 39, n = 5, L = L, f = {}, p = {}, d = ("x"):rep(43), g = ("x"):rep(86) } }
				end
				local ledger = E().Ledger.New({ now = function() return 1765600000 end, officer = function() return true end, rights = function() return true end }, g)
				ledger:Load()
				return ledger
			end
		end
		local plain, plainKB = memory(engine(false))
		local packed, packedKB = memory(engine(true))
		local size, plainSize, packedSize = file(today, 0), file(plain.saved, 0), file(packed.saved, 0)
		log(("%d records. Today: file %.2f MB, memory %.1f MB. Plain: %.2f MB (%.2f times), %.1f MB (%.2f times). Contents as text: %.2f MB (%.2f times), %.1f MB (%.2f times)."):format(
			#list, size / 1048576, todayKB / 1024, plainSize / 1048576, plainSize / size, plainKB / 1024, plainKB / todayKB,
			packedSize / 1048576, packedSize / size, packedKB / 1024, packedKB / todayKB))
		truthy(packedSize <= size * 1.5, "ENG-N8")
		truthy(packedKB <= todayKB, "ENG-N7")
	end)
end)
