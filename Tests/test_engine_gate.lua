-- The new sync engine: the only way in (Engine/Gate.lua; M28.6, SPEC-29 §6.1, §10.6). T13 (nonsense), T17 (the part of the gate),
-- T19 (a wrong clock), T26 (forgeries, and who is blamed), T32 (the source: one entrance, one direction), and the limits (T24).
local World = include("engine_world.lua")
local world, later, bodies = World.new, World.later, World.bodies
local function E() return AzerothAccord.Engine end
local function W() return World.state() end
local function copy(v) if type(v) ~= "table" then return v end local o = {} for k, x in pairs(v) do o[k] = copy(x) end return o end

-- A gate in front of a computer of the world.
local function gate(pc, over)
	local host = { ledger = pc.ledger, authority = pc.auth, guild = function() return W().guild end, may = function() return W().may ~= false end,
		now = function() return W().now end, clock = function() return W().now end,
		officer = function() return W().officers[pc.person] == true end }
	for k, v in pairs(over or {}) do host[k] = v end
	return E().Gate.New(host, {}, {})
end
local function listOf(pc, shelf) return pc.ledger:OpenSeals(pc.key.writer, shelf or 2)[1] end
local function contentOf(pc) local out = {} for leaf, rev in pairs(pc.ledger.revs) do out[#out + 1] = { leaf, rev } end table.sort(out, function(a, b) return a[2].t < b[2].t end) return out end
local function give(g, pc, name)
	for shelf = 1, 3 do if listOf(pc, shelf) then eq((g:List(copy(listOf(pc, shelf)), pc.key.pk, name or "Bob")), "taken") end end
	for _, c in ipairs(contentOf(pc)) do g:Revision(copy(c[2]), name or "Bob") end
end
local function pair(n)
	local P = world(n or 3, { real = true, master = "p0" })
	return P[1], P[2], P[3], gate(P[1])
end

describe("the way in", function()
	it("takes lists and revisions from whoever carries them, and shows them", function()
		local a, b, c, g = pair()
		b:write(2) b:write(6)
		a:hear(b)
		give(g, b, "Carrier")
		eq(bodies(a, 2), "1") eq(bodies(a, 6), "2")
		eq(select(2, g:List(copy(listOf(b)), b.key.pk, "Other")), "same")
		for _, x in ipairs(contentOf(b)) do eq(select(2, g:Revision(x[2], "Other")), "same") end
		truthy(c)
		contains(table.concat(g:DebugLines(), "\n"), "taken: list 1")
	end)

	it("a revision may come before its list: it waits, and enters with it", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		local rev = contentOf(b)[1][2]
		local word, why = g:Revision(copy(rev), "Bob")
		eq(word, "wait") eq(why, "unlisted") eq(g.nWaiting, 1)
		g:List(copy(listOf(b)), b.key.pk, "Bob")
		eq(bodies(a, 6), "1") eq(g.nWaiting, 0) eq(g.waitBytes, 0)
	end)

	it("nothing enters while the guild is in doubt, also when the doubt begins during the check", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		W().may = false
		eq(select(2, g:List(copy(listOf(b)), b.key.pk, "Bob")), "guild")
		eq(select(2, g:Revision(contentOf(b)[1][2], "Bob")), "guild")
		eq(select(2, g:Intro({}, "x", "Bob")), "guild")
		W().may = true
		eq(select(2, g:List(copy(listOf(b)), b.key.pk, "Bob", function() W().may = false end)), "guild")
		W().may = true
		eq(#a.ledger:OpenSeals(b.key.writer, 2), 0)
	end)

	it("one refused revision in any place of a group: the others enter, and it is not asked for again (T17)", function()
		for place = 1, 6 do
			local a, b, _, g = pair()
			for _ = 1, 6 do W().now = W().now + 1 b:write(5 + W().n % 4) b.writer.session = b.writer.session end
			a:hear(b)
			local list = contentOf(b)
			local bad = list[place] and list[place][1]
			g.host.rule = function(rev) if rev.b and E().Revision.Leaf(rev) == bad then return false end end
			give(g, b)
			local n = 0
			for _ in pairs(a.ledger.revs) do n = n + 1 end
			local listed = 0
			for _ in pairs(World.claims(a.ledger)) do listed = listed + 1 end
			eq(n, World.claims(a.ledger)[bad] and listed - 1 or listed, place)
			local refused = function(leaf) return g:IsRefused(leaf) end
			eq(#a.ledger:Missing(b.key.writer, 2, nil, refused), 0)
			if World.claims(a.ledger)[bad] then
				eq(#a.ledger:Missing(b.key.writer, 2), 1)
				eq(select(2, g:Revision(W().revs[bad], "Other")), "again")
			end
		end
	end)
end)

describe("forgeries (T26)", function()
	it("a changed list, another's name, another guild: refused, and the sender is blamed", function()
		local a, b, c, g = pair()
		b:write(6) a:hear(b)
		local function lie(fn)
			local seal = copy(listOf(b))
			fn(seal)
			seal.t = seal.t + 1
			local word, why = g:List(seal, b.key.pk, "Liar")
			eq(word, "refused") eq(why, "signature")
		end
		lie(function() end)
		lie(function(s) s.n = 5 end)
		lie(function(s) s.L = E().Seal.EmptyList() end)
		eq(g.senders.Liar.lies, 3)
		-- c signs a list in b's name
		local forged = E().Seal.Sign({ pk = c.key.pk, seed = c.key.seed, writer = b.key.writer }, { guild = W().guild, shelf = "page",
			stamp = listOf(b).t + 5, session = 9, list = E().Seal.EmptyList() })
		eq(select(2, g:List(forged, c.key.pk, "Liar")), "signature")
		for _ = 1, E().Gate.FALSE do lie(function() end) if g:Deaf("Liar") then break end end
		eq(g:Deaf("Liar"), true)
		eq(select(2, g:List(copy(listOf(b)), b.key.pk, "Liar")), "deaf", "also the good ones, for ten minutes")
		eq((g:List(copy(listOf(b)), b.key.pk, "Bob")), "taken")
		W().now = W().now + E().Gate.DEAF
		eq(g:Deaf("Liar"), false)
	end)

	it("changed content: another leaf, so no list names it, and nobody is blamed (#666)", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		g:List(copy(listOf(b)), b.key.pk, "Bob")
		for i = 1, 60 do
			local rev = copy(contentOf(b)[1][2])
			rev.b = "{s1:ni" .. 100 + i .. ";}"
			eq(select(2, g:Revision(rev, "Carrier")), "unlisted")
		end
		eq(g:Deaf("Carrier"), false)
		isNil(g.senders.Carrier)
		eq(bodies(a, 6), "")
	end)

	it("a list of a revoked key: only the named one, and the others cost no check of a signature", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		local real = listOf(b)
		W().now = W().now + 600
		eq(a.auth:HeardRevocation(b.key.writer, World.guidOf("p1"), E().Revision.Stamp(W().now), E().Seal.Name(real)), true)
		local lie = E().Seal.Sign(b.key, { guild = W().guild, shelf = "page", stamp = real.t + 5, session = real.n, list = E().Seal.EmptyList() })
		local n, check = 0, AzerothAccord.Ed25519.Verify
		AzerothAccord.Ed25519.Verify = function(...) n = n + 1 return check(...) end
		local word, why = g:List(lie, b.key.pk, "Thief")
		AzerothAccord.Ed25519.Verify = check
		eq(word, "refused") eq(why, "revoked") eq(n, 0)
		eq((g:List(copy(real), b.key.pk, "Bob")), "taken")
	end)

	it("a signature of one purpose is worth nothing for another", function()
		local a, b, _, g = pair()
		b:write(6)
		local intro = { k = E().Bytes.ToText(b.key.pk), c = World.guidOf("p1"), g = listOf(b).g }
		eq(select(2, g:Intro(intro, World.guidOf("p1"), "Bob")), "signature")
		eq(g.senders.Bob.lies, 1)
		truthy(a)
	end)

	it("an announcement: heard from the character itself only, and a known one costs nothing", function()
		local a, b, _, g = pair()
		local k = E().Keys.New({ seed = E().Bytes.ToText(b.key.seed), pk = E().Bytes.ToText(b.key.pk) })
		k.key = b.key
		local intro = k:Intro(W().guild, World.guidOf("p1"))
		eq(select(2, g:Intro(intro, World.guidOf("p2"), "Cat")), "sender")
		eq(select(2, g:Intro(intro, nil, "Bob")), "roster")
		eq((g:Intro(intro, World.guidOf("p1"), "Bob")), "taken")
		local n, real = 0, AzerothAccord.Ed25519.Verify
		AzerothAccord.Ed25519.Verify = function(...) n = n + 1 return real(...) end
		eq(select(2, g:Intro(intro, World.guidOf("p1"), "Bob")), "again") eq(n, 0)
		AzerothAccord.Ed25519.Verify = real
		eq(a.auth:Speaks(b.key.writer, World.guidOf("p1")), true)
	end)

	it("a page written by a member: refused for its right, remembered, and asked again when the rank changes", function()
		local a, b, m, g = pair()
		W().officers.p2 = nil
		local mg = gate(m)
		b:write(2) m:write(2)
		a:hear(m) m:hear(b)
		give(g, m)
		eq(bodies(a, 2), "", "an officer's client keeps it to look at it")
		eq(select(2, a.ledger:Heads("handbook", "r2")).refused, 1)
		W().officers.p1 = nil                                       -- b is a member now, and m a member too: m's client drops it
		give(mg, b)
		eq(mg.nRefused, 1)
		W().officers.p1 = true
		mg:Reconsider(b.key.writer)
		eq(mg.nRefused, 0)
		give(mg, b)
		truthy(bodies(m, 2) ~= "")
	end)
end)

describe("nonsense, clocks and limits", function()
	it("broken, huge or unknown things: a reason and no error (T13)", function()
		local _, b, _, g = pair()
		b:write(6)
		for _, v in ipairs({ false, 5, "x", {}, { w = "x" }, { w = b.key.writer, t = 1, n = 1 }, { w = b.key.writer, t = 1, n = 1, h = 9 } }) do
			eq((g:List(v, b.key.pk, "Bob")), "refused")
			eq((g:Revision(v, "Bob")), "refused")
		end
		local seal = copy(listOf(b))
		seal.L.l[1] = ("A"):rep(5000)
		eq(select(2, g:List(seal, b.key.pk, "Bob")), "page")
		seal = copy(listOf(b)) seal.L = nil
		eq(select(2, g:List(seal, b.key.pk, "Bob")), "list")
		eq(select(2, g:List(copy(listOf(b)), nil, "Bob")), "key", "without its key it waits")
		local rev = copy(contentOf(b)[1][2])
		rev.b = "{" .. ("s1:x"):rep(10)
		eq(select(2, g:Revision(rev, "Bob")), "text")
		rev.b = E().Revision.Canonical({ t = ("x"):rep(20000) })
		eq(select(2, g:Revision(rev, "Bob")), "size")
		eq(#Mock.errors, 0)
	end)

	it("numbers that are no numbers: refused, and no error", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		for _, v in ipairs({ 0 / 0, 1 / 0, -1 / 0, -5, 0.5, 2 ^ 60 }) do
			for _, field in ipairs({ "t", "n", "o" }) do
				local seal = copy(listOf(b))
				seal[field] = v
				truthy((g:List(seal, b.key.pk, "Bob")) ~= "taken", field .. " " .. tostring(v))
			end
			for _, field in ipairs({ "t", "n", "e" }) do
				local rev = copy(contentOf(b)[1][2])
				rev[field] = v
				eq((g:Revision(rev, "Bob")), "refused", field .. " " .. tostring(v))
			end
		end
		eq(#Mock.errors, 0) eq(#a.ledger:OpenSeals(b.key.writer, 2), 0) eq(g:Deaf("Bob"), false)
	end)

	it("a late page of a former officer is kept for the officers to see, also in a members' set that asks for a rank", function()
		local a, b, m, g = pair()
		W().officers.p2 = nil
		m:write(6) a:hear(m)
		a.auth.host.rule = function() return false end               -- the module says no: a decision that only an officer may take ...
		a.auth.host.standing = function() return true end            -- ... in a set that any member writes
		give(g, m)
		eq(bodies(a, 6), "") eq(g.nRefused, 0)
		eq(select(2, a.ledger:Heads("recipecat", "r6")).refused, 1)
		truthy(b)
	end)

	it("a clock that is a day ahead: its lists wait, and nothing of the others is lost (T19)", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		W().now = W().now - 86400
		eq(select(2, g:List(copy(listOf(b)), b.key.pk, "Bob")), "future")
		eq(#a.ledger:OpenSeals(b.key.writer, 2), 0)
		W().now = W().now + 86400 - E().Gate.FUTURE + 1
		eq((g:List(copy(listOf(b)), b.key.pk, "Bob")), "taken")
	end)

	it("each memory has its limit, and the oldest goes (T24)", function()
		local a, b, _, g = pair()
		E().Gate.WAITING, E().Gate.REFUSED, E().Gate.NEW_WRITERS = 5, 5, 3
		a:hear(b)
		for i = 1, 8 do
			W().now = W().now + 86400
			b:write(6)
			local newest
			for _, c in ipairs(contentOf(b)) do newest = c end
			g:Revision(copy(newest[2]), "Bob")
			truthy(i and g.nWaiting <= 5)
		end
		eq(g.nWaiting, 5)
		E().Gate.WAITING_BYTES = 500
		b:write(8) g:Revision(copy(contentOf(b)[#contentOf(b)][2]), "Bob")
		truthy(g.waitBytes <= 500 + 250)
		local day = W().now
		g.host.now = function() return day end
		for i = 1, 5 do
			local key = World.PC and { seed = "x" .. i, pk = AzerothAccord.Ed25519.PublicKey("x" .. i) }
			key.writer = E().Revision.Writer(key.pk)
			local seal = E().Seal.Sign(key, { guild = W().guild, shelf = "page", stamp = 1000 + i, session = 1, list = E().Seal.EmptyList() })
			local word, why = g:List(seal, key.pk, "Maker")
			eq(word, i <= 3 and "taken" or "wait") eq(why, i > 3 and "strangers" or nil)
		end
		E().Gate.STRANGERS = 4                 -- and so many of everybody, whoever sends them
		for i = 6, 8 do
			local key = { seed = "x" .. i, pk = AzerothAccord.Ed25519.PublicKey("x" .. i) }
			key.writer = E().Revision.Writer(key.pk)
			local seal = E().Seal.Sign(key, { guild = W().guild, shelf = "page", stamp = 1000 + i, session = 1, list = E().Seal.EmptyList() })
			local word, why = g:List(seal, key.pk, "Maker " .. i)
			eq(word, i == 6 and "taken" or "wait") eq(why, i > 6 and "strangers" or nil)
		end
		eq((g:List(copy(listOf(b)), b.key.pk, "Maker")), "taken", "the ones that are known go on")
	end)

	it("forgets after thirty days", function()
		local a, b, _, g = pair()
		b:write(6) a:hear(b)
		g:Revision(copy(contentOf(b)[1][2]), "Bob")
		g.host.rule = function() return false end
		b:write(8) g:List(copy(listOf(b)), b.key.pk, "Bob")
		give(g, b)
		truthy(g.nRefused >= 1)
		later(31) g:Sweep()
		eq(g.nRefused, 0) eq(g.nWaiting, 0) isNil(next(g.refused))
	end)
end)

describe("the source (T32)", function()
	local FILES = { "Bytes", "Sets", "Revision", "Seal", "Ledger", "Policy", "Writer", "Retention", "Vault", "Guild", "Roster", "Keys", "Authority", "Gate",
		"Wire", "Gossip", "Exchange", "Services", "Node", "Away" }
	local function source(name) return Mock.ReadRepoFile("AzerothAccord/Engine/" .. name .. ".lua") end

	it("has one entrance: only the ledger writes revisions and lists", function()
		for _, name in ipairs(FILES) do
			if name ~= "Ledger" and name ~= "Vault" then
				local text = source(name):gsub("%-%-[^\n]*", "")
				falsy(text:find("%.revs%[[^%]]+%]%s*=[^=]"), name .. " writes a revision")
				falsy(text:find("%.seals%[[^%]]+%]%s*=[^=]"), name .. " writes a list")
			end
		end
	end)

	it("refers one way: a file names only files that are loaded before it, and no part of the present sync", function()
		local at = {}
		for i, name in ipairs(FILES) do at[name] = i end
		local toc = Mock.ReadRepoFile("AzerothAccord/AzerothAccord.toc")
		local last = 0
		for _, name in ipairs(FILES) do
			local pos = toc:find("Engine\\" .. name .. ".lua", 1, true)
			truthy(pos and pos > last, name)
			last = pos
		end
		for i, name in ipairs(FILES) do
			local text = source(name):gsub("%-%-[^\n]*", "")
			for other in text:gmatch("ns%.Engine%.(%a+)") do truthy(at[other] and at[other] <= i, name .. " -> " .. other) end
			for _, old in ipairs({ "ns.Store", "ns.Sync", "ns.Vouch", "ns.Manifest", "ns.Transport", "ns.Codec" }) do
				falsy(text:find(old, 1, true), name .. " uses " .. old)
			end
		end
	end)
end)
