-- The new sync engine: the birth of a key, its announcement, who confirms it and how it is revoked (Engine/Keys.lua,
-- Engine/Authority.lua; M28.3, M28.4, SPEC-29 §10.3). T16, T22, T25, ENG-X5, ENG-S8.
local World = include("engine_world.lua")
local world, later, bodies, meet = World.new, World.later, World.bodies, World.meet
local function E() return AzerothAccord.Engine end
local function K() return AzerothAccord.Engine.Keys end
local function W() return World.state() end
local ME, OTHER = "Player-1-0000A001", "Player-1-0000A002"

describe("the birth of a key", function()
	it("a member's waits for enough readings, and two are never the same", function()
		local k = K().New({})
		isNil(k:Get())
		for i = 1, K().NEED - 1 do k:Stir(i * 1.37) end
		local none, why = k:Make()
		isNil(none) eq(why, "noise")
		k:Stir("one more")
		local key = k:Make()
		eq(#key.pk, 32) eq(#key.seed, 32) eq(#key.writer, 12)
		eq(k.db.made, "game")
		falsy(k:Ready(), "the readings are used once")
		local other = K().New({})
		for i = 1, K().NEED do other:Stir(i * 1.37) end
		truthy(other:Make().pk ~= key.pk)
		local again = K().New(k.db)
		eq(again:Get().writer, key.writer, "from the saved file")
	end)

	it("an officer's is made outside the game: the text of tools/officer-key.html, with its checksum", function()
		local seed = {}
		for i = 0, 31 do seed[i + 1] = string.char(i) end
		seed = table.concat(seed)
		local text = "AZK1-AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8-Wuxz"   -- what the page gives for these bytes
		eq(K().Text(seed), text)
		local k = K().New({})
		local key = k:Paste("  " .. text:sub(1, 20) .. "\n" .. text:sub(21) .. " ")
		eq(key.seed, seed) eq(k.db.made, "outside", "optional since 2026-12-16: the same rights")
		for _, c in ipairs({ { text:sub(1, -2) .. "y", "checksum" }, { text:gsub("CAw", "CBw"), "checksum" }, { text:sub(1, 30), "shape" }, { "", "shape" }, { nil, "shape" },
			{ "AZK1-short-Wuxz", "shape" } }) do
			local fresh = K().New({})
			local none, why = fresh:Paste(c[1])
			isNil(none) eq(why, c[2]) isNil(fresh:Get())
		end
	end)
end)

describe("the key made in the game, for officers too (owner, 2026-12-16)", function()
	local function filled(tag, taken)
		local k = K().New({})
		for i = 1, K().NEED do k:Stir(i * 1.37) end
		return k, k:Make(nil, tag, taken)
	end
	it("the BattleTag is mixed into the seed: the same readings give two players two keys", function()
		local H = AzerothAccord.Hash
		local random = H.RandomBytes
		H.RandomBytes = function(n) return ("\0"):rep(n) end   -- the worst case: nothing from the game's random numbers
		local _, a = filled("Alpha#1111")
		local _, b = filled("Beta#2222")
		local _, again = filled("Alpha#1111")
		local _, none = filled(nil)
		H.RandomBytes = random
		truthy(a.pk ~= b.pk, "two players")
		eq(again.pk, a.pk, "it is the readings that have to differ for one player")
		truthy(none.pk ~= a.pk, "no BattleTag is a seed of its own")
	end)

	it("a key that the guild knows already is dropped, the next one waits for NEW readings, and the tries end", function()
		local asked = {}
		local k, key = filled("Alpha#1111", function(writer) asked[#asked + 1] = writer return true end)
		isNil(key) isNil(k:Get()) eq(#asked, 1) eq(#asked[1], 12)
		eq(k.readings, 0, "the readings were used") falsy(k:Ready())
		local _, why = k:Make(nil, "Alpha#1111", function() return true end)
		eq(why, "noise", "no second try from the same readings")
		for try = 2, K().TRIES do
			for i = 1, K().NEED do k:Stir(try * 1000 + i) end
			truthy(k:Ready())
			local none, no = k:Make(nil, "Alpha#1111", function() return true end)
			isNil(none) eq(no, "taken")
		end
		for i = 1, K().NEED do k:Stir(i) end
		falsy(k:Ready(), "after TRIES the page says it: never an endless loop")
		local free, made = filled("Alpha#1111", function() return false end)
		eq(made.writer, free:Get().writer) eq(free.db.made, "game")
	end)
end)

describe("the announcement", function()
	it("holds for the character that sends it, in its guild; nobody can claim another's key", function()
		local guild = E().Seal.Guild("Realm/Accord")
		local k = K().New({})
		k:Paste(K().Text(("s"):rep(32)))
		local intro = k:Intro(guild, ME)
		local writer, pk = K().CheckIntro(intro, guild, ME)
		eq(writer, k:Get().writer) eq(pk, k:Get().pk)
		eq(select(2, K().CheckIntro(intro, guild, OTHER)), "sender", "carried by somebody else")
		local stolen = { k = intro.k, c = OTHER, g = intro.g }
		eq(select(2, K().CheckIntro(stolen, guild, OTHER)), "signature", "another's key for one's own")
		eq(select(2, K().CheckIntro(intro, E().Seal.Guild("Realm/Other"), ME)), "signature")
		for _, bad in ipairs({ {}, { k = "x", c = ME, g = intro.g }, { k = intro.k, c = ME, g = "x" }, 5 }) do
			eq(select(2, K().CheckIntro(bad, guild, ME)), "shape")
		end
		isNil(K().New({}):Intro(guild, ME))
	end)
end)

describe("who speaks for whom", function()
	local days, ranks, masters, A
	local function guid(i) return ("Player-1-%08X"):format(i) end
	local function authority()
		days, ranks, masters = 100, { [guid(1)] = "officer", [guid(2)] = "officer", [guid(3)] = "officer" }, { [guid(1)] = true }
		A = E().Authority.New({ today = function() return days end, sameAccount = function(a, b) return a == b end, roster = {
			Member = function(_, g) return ranks[g] or "member" end, Rank = function(_, g) return masters[g] and 0 or 3 end } })
		A:Attach({ revs = {}, seals = {}, Entry = function() return true end, Heads = function() return {} end })
	end
	local function w(i) return ("WRITER%06d"):format(i) end
	local n = 0
	-- the officer `by` says in `_bind` (or `_revoke`) that the key of `i` speaks for the character `i`
	local function says(by, i, set, body)
		n = n + 1
		local rev = { s = set or "_bind", i = w(i) .. ":" .. guid(i) .. ":" .. w(by), a = guid(by), w = w(by), b = (E().Revision.Canonical(body or { k = 1 })) }
		A.ledger.revs[n] = rev
		A:Said(n, rev, true)
		return n
	end
	local function heard(...) for _, i in ipairs({ ... }) do eq(A:Heard(w(i), ("k"):rep(32), guid(i)), true) end end

	it("a member's key needs one officer whom this client heard; an officer's the Guild Master or two", function()
		authority()
		eq(A:Speaks(w(9), guid(9)), nil)
		says(2, 9)
		eq(A:Speaks(w(9), guid(9)), nil, "the officer's own key is not known")
		heard(2)
		eq(A:Speaks(w(9), guid(9)), true)
		ranks[guid(8)] = "officer"
		says(2, 8) eq(A:Speaks(w(8), guid(8)), nil, "one officer for an officer")
		heard(3) says(3, 8) eq(A:Speaks(w(8), guid(8)), true, "two")
		ranks[guid(7)] = "officer"
		heard(1) says(1, 7) eq(A:Speaks(w(7), guid(7)), true, "the Guild Master")
		ranks[guid(2)] = "member"
		eq(A:Speaks(w(9), guid(9)), nil, "who confirmed is no officer any more")
		eq(A:Speaks(w(8), guid(8)), nil)
		ranks[guid(6)] = "unknown"
		says(3, 6) eq(A:Speaks(w(6), guid(6)), nil, "perhaps an officer: the stricter rule")
	end)

	it("never a chain, never twice the same person, never in another's name", function()
		authority()
		heard(3)
		says(3, 2) says(2, 9)
		ranks[guid(2)] = "officer"
		eq(A:Speaks(w(9), guid(9)), nil, "2 is known only through 3")
		ranks[guid(8)] = "officer"
		A:Heard(w(33), ("k"):rep(32), guid(3))                    -- the second computer of 3
		says(3, 8)
		n = n + 1
		local rev = { s = "_bind", i = w(8) .. ":" .. guid(8) .. ":" .. w(33), a = guid(3), w = w(33), b = "{}" }
		A.ledger.revs[n] = rev
		A:Said(n, rev, true)
		eq(A:Speaks(w(8), guid(8)), nil, "one person with two keys is one")
		n = n + 1
		rev = { s = "_bind", i = w(7) .. ":" .. guid(7) .. ":" .. w(1), a = guid(3), w = w(3), b = "{}" }
		A.ledger.revs[n] = rev
		A:Said(n, rev, true)
		isNil(A.said._bind[w(7)])
	end)

	it("four keys for a character; a fifth needs an officer (T24)", function()
		authority()
		heard(2)
		for i = 1, 4 do eq(A:Heard(w(50 + i), ("k"):rep(32), guid(9)), true) end
		local none, why = A:Heard(w(55), ("k"):rep(32), guid(9))
		isNil(none) eq(why, "keys")
		n = n + 1
		local rev = { s = "_bind", i = w(55) .. ":" .. guid(9) .. ":" .. w(2), a = guid(2), w = w(2), b = "{}" }
		A.ledger.revs[n] = rev
		A:Said(n, rev, true)
		eq(A:Heard(w(55), ("k"):rep(32), guid(9)), true)
		eq(A:Heard(w(51), ("k"):rep(32), guid(9)), false, "known already")
	end)

	it("revoked by the character or by who may confirm; never by another key alone (T25)", function()
		authority()
		heard(2, 9)
		A:Heard(w(99), ("k"):rep(32), guid(9))                    -- 9 has a second key: the good one; w(9) was stolen
		-- the thief has w(9): it signs a revocation of the good key, and others carry it
		n = n + 1
		local rev = { s = "_revoke", i = w(99) .. ":" .. guid(9) .. ":" .. w(9), a = guid(9), w = w(9), b = "{s1:ti0;}" }
		A.ledger.revs[n] = rev
		A:Said(n, rev, true)
		isNil(A:RevokedAt(w(99)))
		eq(A:HeardRevocation(w(99), guid(8), 0), false, "another character")
		isNil(A:RevokedAt(w(99)))
		eq(A:HeardRevocation(w(9), guid(9), 500), true, "the character itself")
		eq(A:RevokedAt(w(9)), 500)
		A:HeardRevocation(w(9), guid(9), 300) A:HeardRevocation(w(9), guid(9), 900)
		eq(A:RevokedAt(w(9)), 300, "the earliest counts")
		heard(5)
		says(2, 5, "_revoke", { t = 70, g = ("N"):rep(12) .. ("M"):rep(12) })
		eq(A:RevokedAt(w(5)), 70, "an officer, for who never heard it")
		deepEq(select(2, A:RevokedAt(w(5))), { [("N"):rep(12)] = true, [("M"):rep(12)] = true }, "with the lists that stay good")
		ranks[guid(2)] = "member"
		isNil(A:RevokedAt(w(5)))
	end)

	it("a key on one's own character that the player does not know is shown (T16)", function()
		authority()
		heard(2)
		A:Heard(w(9), ("k"):rep(32), guid(9))
		says(2, 9)
		A:Heard(w(90), ("k"):rep(32), guid(9))
		local strangers = A:Strangers({ guid(9), guid(4) }, w(9))
		eq(#strangers, 1) eq(strangers[1].writer, w(90))
		eq(#A:Strangers({ guid(9) }, w(9), { [w(90)] = true }), 0, "the player said it is the other computer")
	end)

	it("forgets the keys that speak for nobody", function()
		authority()
		heard(9)
		A:Know(w(70), ("k"):rep(32)) A:Know(w(71), ("k"):rep(32))
		A.ledger.seals[w(71)] = {}
		days = 129 eq(A:Sweep(), 0)
		days = 130 eq(A:Sweep(), 1)
		isNil(A.writers[w(70)]) notNil(A.writers[w(71)])
	end)
end)

describe("a stolen key (T22)", function()
	for _, days in ipairs({ 1, 13 }) do
		it("signs an empty list; revoked after " .. days .. " days, everything is back", function()
			local P = world(4, { real = true, master = "p0" })
			local a, b, m, thief = P[1], P[2], P[4], nil
			local function all(list) for _ = 1, 2 do for _, x in ipairs(list) do for _, y in ipairs(list) do if x ~= y then x:pull(y, 0) end end x:confirm() x:endorse() end end end
			for i = 5, 8 do m:write(i) end
			W().officers.p3 = nil
			later() all(P) later()
			local before = {}
			for i = 5, 8 do before[i] = bodies(a, i) end
			local moment = E().Revision.Stamp(W().now)
			-- somebody with m's file empties the list
			m:logout()
			thief = setmetatable({ person = "p3" }, World.PC)
			thief:boot(m.file)
			later()
			local mine = {}
			for leaf in pairs(thief.ledger:Entries(m.key.writer, 2)) do mine[#mine + 1] = leaf end
			for _, leaf in ipairs(mine) do thief.writer:LeaveOut(leaf, 2) end
			thief.writer:SealAll()
			a:pull(thief, 0) b:pull(thief, 0)
			for i = 5, 8 do eq(bodies(a, i), "", i) end
			for _ = 1, days do later() for _, p in ipairs({ a, b }) do p:sweep() end end
			-- m makes a new key, and its character says which one is good until when
			local key = { seed = "new", pk = AzerothAccord.Ed25519.PublicKey("new") }
			key.writer = E().Revision.Writer(key.pk)
			local good, left = a.keep:GoodNames(m.key.writer, moment, m.key.pk, W().guild)
			eq(left, 0) truthy(#good >= 12)
			for _, p in ipairs({ a, b }) do
				eq(p.auth:Heard(key.writer, key.pk, World.guidOf("p3")), true)
				eq(p.auth:HeardRevocation(m.key.writer, World.guidOf("p3"), moment, good), true)
				eq(p:revoke(m.key), 1)
				for i = 5, 8 do eq(bodies(p, i), before[i], i) end
				eq(p.ledger:AddSeal(thief.ledger:OpenSeals(m.key.writer, 2)[1]), "revoked", "the empty list does not come back")
			end
		end)
	end

	-- m's two lists (two shelves, signed at different moments), and a revocation of m's key some minutes later
	local function revoked()
		local P = world(3, { real = true, master = "p0" })
		local a, m = P[1], P[3]
		m:write(6) later() m:write(11)                            -- the shelf `page`, and a day later the shelf `now`
		a:pull(m, 0)
		W().now = W().now + 600
		local moment = E().Revision.Stamp(W().now)
		local good = m.keep:GoodNames(m.key.writer, moment, m.key.pk, W().guild)
		eq(#good, 24)
		eq(a.auth:HeardRevocation(m.key.writer, World.guidOf("p2"), moment, good), true)
		W().now = W().now + 600
		return a, m, moment, good
	end

	it("a thief who dates a list back, before the revocation, neither takes out nor adds anything", function()
		local a, m = revoked()
		eq(a:revoke(m.key), 0) eq(bodies(a, 6), "1") eq(bodies(a, 11), "2")
		local real = m.ledger:OpenSeals(m.key.writer, 2)[1]
		local rev, leaf = E().Revision.New({ set = "recipecat", id = "r8", author = World.guidOf("p2"), writer = m.key.writer, stamp = real.t, session = 9, body = { n = 666 } })
		for _, lie in ipairs({ { real.t + 5, real.n }, { real.t - 5, 9 }, { real.t, 9, true } }) do
			local list = lie[3] and E().Seal.Edit(E().Seal.EmptyList(), { E().Seal.Entry(rev, leaf) }, {}) or E().Seal.EmptyList()
			local seal = E().Seal.Sign(m.key, { guild = W().guild, shelf = "page", stamp = lie[1], session = lie[2], list = list })
			eq(E().Seal.Verify(seal, m.key.pk, W().guild), true, "its signature is right")
			eq(a.ledger:AddSeal(seal), "revoked")
		end
		eq(bodies(a, 6), "1") eq(bodies(a, 8), "")
	end)

	it("a list that the thief had dated back before the revocation goes, and the good one comes back", function()
		local P = world(3, { real = true, master = "p0" })
		local a, m = P[1], P[3]
		m:write(6) a:pull(m, 0)
		local real = m.ledger:OpenSeals(m.key.writer, 2)[1]
		W().now = W().now + 600
		local moment = E().Revision.Stamp(W().now)
		local good = m.keep:GoodNames(m.key.writer, moment, m.key.pk, W().guild)
		eq(a.ledger:AddSeal(E().Seal.Sign(m.key, { guild = W().guild, shelf = "page", stamp = real.t + 5, session = real.n, list = E().Seal.EmptyList() })), "new")
		eq(bodies(a, 6), "")
		a.auth:HeardRevocation(m.key.writer, World.guidOf("p2"), moment, good)
		eq(a:revoke(m.key), 1)
		eq(bodies(a, 6), "1")
	end)

	it("a revocation that names nothing, or nonsense, leaves nothing of the key; the named lists are saved with it", function()
		local a, m, moment, good = revoked()
		deepEq(a.auth.writers[m.key.writer].good, { [good:sub(1, 12)] = true, [good:sub(13)] = true })
		for _, bad in ipairs({ false, 7, "short", ("?"):rep(12), ("A"):rep(12 * 37) }) do
			local P = world(2, { real = true, master = "p0" })
			local x, y = P[1], P[2]
			y:write(6) x:pull(y, 0)
			x.auth:HeardRevocation(y.key.writer, World.guidOf("p1"), E().Revision.Stamp(W().now) + 1, bad)
			eq(x:revoke(y.key), 1) eq(bodies(x, 6), "", tostring(bad))
		end
		truthy(moment)
	end)

	it("with no good list here, nothing of the key counts until somebody brings it", function()
		local P = world(3, { real = true, master = "p0" })
		local a, m = P[1], P[3]
		m:write(6)
		local good = m.ledger:OpenSeals(m.key.writer, 2)[1]
		later()
		local moment = E().Revision.Stamp(W().now)
		later() m:write(6)
		a:pull(m, 0)                       -- a never saw the good one
		a.auth:HeardRevocation(m.key.writer, World.guidOf("p2"), moment, E().Seal.Name(good))
		a:revoke(m.key)
		eq(bodies(a, 6), "")
		eq(a.ledger:AddSeal(good), "new")
		eq(#a.ledger:Missing(m.key.writer, 2), 1)
	end)
end)
