-- The officers' data on the new sync engine (M30.3): what a member never gets, and what a former officer keeps (OFF-01, OFF-04, OFF-10,
-- SPEC-29 §10.4, ENG-S6). The modules are the real ones; this file runs on the engine also when the rest of the suite does not.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function E() return AzerothAccord.Engine end
local guildOfNodes = include("engine_net.lua").new
local DAY = 86400
local ME, OFF, BOB = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B"
local MARK = "OFFICERS-ONLY-MARK"

-- true when `needle` is anywhere in `v`: keys and values, nested tables.
local function holds(v, needle, seen)
	if type(v) == "string" then return v:find(needle, 1, true) ~= nil end
	if type(v) ~= "table" then return false end
	seen = seen or {}
	if seen[v] then return false end
	seen[v] = true
	for k, x in pairs(v) do if holds(k, needle, seen) or holds(x, needle, seen) then return true end end
	return false
end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- One client on the engine, an officer unless said otherwise.
local function single(rank, features)
	return function(M)
		M.useEngine, M.features = true, features or { recruit = true }
		M.guild.Set{ name = "Accord", myRank = rank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end
end
local function facade() return E().Live.Facade() end
local function node() return facade().host.node end
local function saved() return AzerothAccordVaultDB.guilds[A().GuildKey:Current()] end
local function rank(index)
	Mock.guild.SetMyRank(index)
	S():RosterChanged()
	A().Role:Refresh()
end
local function note(char, text, author) return { id = char, author = author, rev = 1, time = GetServerTime(), char = char, text = text } end
local function accept(set, rec, dist) return S():Accept(set, rec, { sender = rec.author == OFF and "Officer" or "Bob", dist = dist or "OFFICER" }) end

-- A guild of whole clients on the engine.
local function guild(opts)
	local setup = opts.setup
	opts.setup = function(M, i, c) M.useEngine = true if setup then setup(M, i, c) end end
	opts.latency, opts.accounts = opts.latency or { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(120)
	return sim
end
local function setRank(sim, k, index)
	sim.officer[k] = index <= 1 or nil
	for i = 1, sim:count() do
		local c = sim:client(i)
		if i == k then c.Mock.guild.SetMyRank(index)
		else
			for _, m in ipairs(c.Mock.guild.members) do if m.name == sim:charName(k) then m.rank = index end end
			if c.online then c.Mock.Fire("GUILD_ROSTER_UPDATE") c:addon().Store:RosterChanged() end
		end
	end
end
local function fileOf(sim, i) local _, g = next(sim:client(i).E.AzerothAccordVaultDB.guilds) return g end

---------------------------------------------------------------------------------------------------------------------
-- A member never gets anything of them
---------------------------------------------------------------------------------------------------------------------
-- set -> the id that an officer writes in it
local SETS = { timeline = "2026-12-15:1", absence = BOB .. ":off", onotes = BOB, ocfg = "tiers", trials = "T:1", secwatch = "w:1", seclabel = BOB,
	gapp = "0a0b0c0d", gblock = "b:bob", ["bank!"] = OFF .. ":t1", ["_endorse!"] = ("a"):rep(22) }

describe("every officers' set, one by one (ENG-S6)", function()
	it("none is missing here", function()
		local names = {}
		for name, def in pairs(E().Sets.LIST) do if def.shelf == "officer" then names[name] = true end end
		for name in pairs(names) do notNil(SETS[name], name) end
		eq(count(SETS), count(names))
	end)

	for set, id in pairs(SETS) do
		it(set .. ": the officers have it; no member, not in a message and not in the saved file", function()
			local net = guildOfNodes{ clients = 5, officers = { 1, 2 }, seed = 31 }   -- every message is looked at: Tests/lib/engine_leak.lua
			for i = 1, 4 do net.clients[i]:Login() net.clients[i].opened.all = true end
			net:advance(60)
			local writer, heard = net.clients[1].node, {}
			local Send = writer.wire.Send
			writer.wire.Send = function(w, kind, bytes, dist, ...)
				if dist == "OFFICER" and kind == "U" then heard[#heard + 1] = bytes end
				return Send(w, kind, bytes, dist, ...)
			end
			local leaf = writer:Write(set, id, set == "_endorse!" and { s = "onotes", g = 1, w = MARK } or { text = MARK })
			truthy(leaf)
			net:advance(180)
			net.clients[5]:Login()   -- a member who comes in later
			net:advance(180)
			truthy(net.clients[2].node.ledger.revs[leaf], "the other officer")
			truthy(#heard > 0)
			local key = net.clients[1].keys.writer
			local function clean(i, when)
				local g = net.clients[i].g
				falsy(holds(g, MARK), "client " .. i .. " holds the text, " .. when)
				falsy(holds(g, leaf), "client " .. i .. " holds its fingerprint, " .. when)
				isNil(g.seals[key] and g.seals[key][3], "client " .. i .. " holds the list, " .. when)
			end
			for i = 3, 5 do clean(i, "as it is") end
			-- an officer with a modified addon says the same messages to everybody: an honest member's client takes nothing
			for i = 3, 5 do
				for _, bytes in ipairs(heard) do
					for _, dist in ipairs({ "GUILD", "WHISPER" }) do net.clients[i].node:Got("U", bytes, dist, "C1") end
					net.clients[i].node:Got("D", "\2\0\0\1\4hand" .. bytes, "WHISPER", "C1")
				end
				local seal = writer.ledger:OpenSeals(key, 3)[1]
				net.clients[i].node.exchanges.GUILD:OnUnit("\2" .. E().Bytes.FromText(key) .. "\3" .. E().Bytes.Number(seal.t, 5) .. E().Bytes.Number(seal.n, 3)
					.. "\0\1\1" .. ("x"):rep(200), "C1", nil, false)
				eq(count(net.clients[i].g.half.GUILD), 0, "nor a piece of the list")
				clean(i, "after a modified one")
			end
		end)
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- OFF-10: who is an officer no more
---------------------------------------------------------------------------------------------------------------------
describe("a demoted officer (OFF-10)", function()
	before_boot(single(1))

	-- Something in every place where the officers' data can be.
	local function fill()
		A().Accounts:RegisterSelf()
		truthy(S():Put("onotes", BOB, { char = BOB, text = MARK .. " mine" }))
		truthy(accept("onotes", note(OFF, MARK .. " of another", OFF)))
		truthy(S():Put("bank", ME .. ":t2", { kind = "tab", tab = 2, name = MARK, rank = 1, restricted = true, it = "", n = 0, h = "0" }))
		truthy(A().Absence:Declare(A().Timeline.DayOf(GetServerTime() + 3 * DAY)))
		Mock.Advance(6)
		node():SignNow()
		truthy(S():Put("onotes", ME, { char = ME, text = MARK .. " not signed yet" }))
		local g, later = saved(), facade().host.later
		later.timeline = { x = { id = "x", author = ME, rev = 1, time = 1, t = MARK } }
		g.waiting.LEAF = { { s = "onotes", i = "w", a = OFF, w = "W", t = 1, n = 1, b = MARK }, 1 }
		g.half.OFFICER.x = { pages = { MARK }, head = {}, by = "Officer", size = 1, at = GetServerTime() }
		g.refused.OLD = { "rule", 1, "W" }
		truthy(holds(AzerothAccordVaultDB, MARK))
		eq(S():Count("onotes"), 3) eq(S():Count("bank"), 1)
		return g
	end
	local function look(seconds) Mock.Advance(seconds) facade():Look() end

	it("sees nothing of them at once, and a minute later nothing of them is on the disk", function()
		local g = fill()
		local theirs
		for w, shelves in pairs(g.seals) do if w ~= node().writer.key.writer and shelves[3] then theirs = w end end
		truthy(theirs)
		Mock.ClearOutput()
		rank(3)
		eq(S():Count("onotes"), 0) eq(S():Count("bank"), 0) eq(S():Count("trials"), 0)
		eq(S():Count("absence"), 1, "what the player declared about themselves is theirs")
		matches(table.concat(Mock.PlainOutput(), " "), "no longer an officer")
		falsy(A().Officer:HasData())
		facade():Look()
		truthy(holds(g, MARK), "nothing is deleted on one look")
		look(E().Facade.GONE + 1)
		falsy(holds(AzerothAccordVaultDB, MARK), "the saved file")
		for _, t in ipairs({ facade().views, facade().unsure, facade().long, facade().aside, facade().parts, facade().host.later }) do falsy(holds(t, MARK)) end
		isNil(g.demoted) isNil(g.seals[theirs] and g.seals[theirs][3]) isNil(g.waiting.LEAF) eq(count(g.half.OFFICER), 0) eq(count(g.refused), 0)
		eq(S():Count("absence"), 1) eq(S():Count("onotes"), 0)
		-- the own list still says what was written: the others would take its silence for a deletion
		local left = 0
		for _, e in pairs(node().ledger:Entries(node().writer.key.writer, 3)) do if e.s == "onotes" then left = left + 1 end end
		eq(left, 1, "the one that the others have seen; not the one that no list had")
		Mock.ClearOutput()
		eq(A().Officer:CheckDemotion(), false)
		eq(#Mock.PlainOutput(), 0, "said once")
	end)

	it("loses nothing while that is not known: a rank, the roster, the guild", function()
		local g = fill()
		local host = node().host
		local roster, may = host.roster.Member, host.may
		local function same(why) eq(S():Count("onotes"), 3, why) truthy(holds(g, MARK), why) isNil(g.demoted, why) end
		-- the role of the modules says "member", and the engine does not know
		host.roster.Member = function() return "unknown" end
		rank(3)
		eq(A().Officer:CheckDemotion(), false) same("a rank that is not told, or a roster half loaded")
		host.roster.Member = roster
		host.may = function(what) return what == "own" end
		eq(A().Officer:CheckDemotion(), false) same("a guild that is not certain")
		host.may = may
		-- known once, and not any more at the second look
		eq(A().Officer:CheckDemotion(), true)
		eq(S():Count("onotes"), 0)
		host.roster.Member = function() return "unknown" end
		look(3600) truthy(holds(g, MARK), "an hour later") truthy(g.demoted)
		host.roster.Member = roster
		host.may = function(what) return what == "own" end
		look(3600) truthy(holds(g, MARK), "another hour")
		host.may = may
		-- it was a mistake: everything is shown again
		rank(1)
		look(5)
		isNil(g.demoted)
		eq(S():Count("onotes"), 3) eq(S():Get("onotes", OFF).text, MARK .. " of another") eq(S():Count("bank"), 1)
	end)

	it("keeps them while another character of the account is an officer, or may be one", function()
		local g = fill()
		A().Config.db.account.chars.TestRealm[OFF] = { name = "Officer", guild = A().GuildKey:Current(), seen = GetServerTime(), classID = 5, level = 60 }
		rank(3)
		eq(A().Officer:CheckDemotion(), false)
		eq(facade():Rank(), "officer")
		local roster = node().host.roster
		local Member = roster.Member
		roster.Member = function(self, guid) if guid == OFF then return "unknown" end return Member(self, guid) end
		isNil(facade():Rank(), "the other one is not in a roster that is half here")
		eq(A().Officer:CheckDemotion(), false)
		look(3600)
		truthy(holds(g, MARK)) eq(S():Count("onotes"), 3)
		roster.Member = function(self, guid) if guid == OFF then return "gone" end return Member(self, guid) end
		eq(facade():Rank(), "member", "that one left the guild")
	end)

	it("what they wrote stays in their list for as long as they are none", function()
		fill()
		rank(3)
		look(E().Facade.GONE + 1)
		local keep, own = node().keep, node().writer.key.writer
		local GAP = E().Retention.GAP
		E().Retention.GAP = 1
		local n = count(node().ledger:Entries(own, 3))
		for _ = 1, 4 do Mock.StepClock(DAY) keep:Sweep() end
		eq(count(node().ledger:Entries(own, 3)), n)
		E().Retention.GAP = GAP
	end)
end)

describe("a demoted officer, between clients", function()
	it("has nothing left in the file, gets nothing more, and all of it again after a promotion, also what they wrote", function()
		local sim = guild{ clients = 4, officers = { 1, 2, 3 }, seed = 51 }
		local boss, former = sim:client(1):addon(), sim:client(3):addon()
		truthy(boss.OfficerNotes:Set(Sim.guidOf(4), MARK .. " one"))
		truthy(former.OfficerNotes:Set(Sim.guidOf(2), MARK .. " two"))
		sim:advance(90)
		eq(former.Store:Count("onotes"), 2) truthy(holds(fileOf(sim, 3), MARK))
		sim:client(3).Mock.Fire("GUILD_ROSTER_UPDATE")   -- a picture was just made: the next one is not forgotten
		sim:advance(2)
		setRank(sim, 3, 3)
		sim:advance(35)
		eq(former.Store:Count("onotes"), 0)
		sim:advance(150)
		falsy(holds(fileOf(sim, 3), MARK))
		-- their note is confirmed by the officers who are left, and a list of theirs without it would change nothing
		sim:advance(1200)
		for i = 1, 2 do eq(sim:client(i):addon().Store:Count("onotes"), 2, "officer " .. i) end
		truthy(boss.OfficerNotes:Set(Sim.guidOf(4), MARK .. " one, edited"))
		truthy(former.Absence:Declare(former.Timeline.DayOf(sim:client(3).E.GetServerTime() + 2 * DAY)))   -- their list is signed again
		sim:advance(600)
		falsy(holds(fileOf(sim, 3), MARK))
		setRank(sim, 3, 1)
		sim:advance(900)
		eq(former.Store:Count("onotes"), 2)
		eq(former.Store:Get("onotes", Sim.guidOf(4)).text, MARK .. " one, edited")
		eq(former.Store:Get("onotes", Sim.guidOf(2)).text, MARK .. " two", "the own one")
		for i = 1, 2 do eq(sim:client(i):addon().Store:Get("onotes", Sim.guidOf(2)).text, MARK .. " two", "officer " .. i) end
	end)

	it("an officer who loses sight of the guild or of the roster for some minutes keeps everything", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, seed = 52 }
		local c = sim:client(2)
		truthy(sim:client(1):addon().OfficerNotes:Set(Sim.guidOf(3), MARK))
		sim:advance(60)
		eq(c:addon().Store:Count("onotes"), 1)
		local env = c.E
		local real = { env.IsInGuild, env.GetGuildInfo, env.GetNumGuildMembers }
		local function away(inGuild)
			env.IsInGuild = function() return inGuild end
			env.GetGuildInfo = function() return nil end
			env.GetNumGuildMembers = function() return 0, 0, 0 end
			c.Mock.Fire("PLAYER_GUILD_UPDATE", "player") c.Mock.Fire("GUILD_ROSTER_UPDATE")
			sim:advance(20)
			env.IsInGuild, env.GetGuildInfo, env.GetNumGuildMembers = real[1], real[2], real[3]
			c.Mock.Fire("PLAYER_GUILD_UPDATE", "player") c.Mock.Fire("GUILD_ROSTER_UPDATE")
			sim:advance(180)
		end
		for _, inGuild in ipairs({ true, false }) do
			away(inGuild)
			truthy(holds(fileOf(sim, 2), MARK), tostring(inGuild)) isNil(fileOf(sim, 2).demoted)
			eq(c:addon().Store:Count("onotes"), 1, tostring(inGuild))
		end
	end)
end)

describe("what a former officer chose stays good because a present one confirms it (§10.4)", function()
	it("the tiers of inactivity: for who was here and for an officer who comes later", function()
		local sim = guild{ clients = 4, officers = { 1, 2, 4 }, offline = { 4 }, seed = 53 }
		truthy(sim:client(2):addon().Inactivity:SetTiers{ 5, 10, 20, 40 })
		sim:advance(120)
		setRank(sim, 2, 3)
		sim:advance(300)
		sim:client(2):logout()
		sim:client(4):login()
		sim:advance(1500)   -- the key of who is away is confirmed within 15 minutes
		for _, i in ipairs({ 1, 4 }) do deepEq(sim:client(i):addon().Inactivity:Tiers(), { 5, 10, 20, 40 }, "officer " .. i) end
	end)
end)

describe("nothing of the officers leaves before their channel was seen to work (OFF-07)", function()
	it("then the others get what was written before", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, officerChannel = false, seed = 54 }
		local said = 0
		sim:client(1):tap(function(_, dist, _, kind) if dist == "OFFICER" and kind == "U" then said = said + 1 end end)
		falsy(sim:client(1):addon().Officer.ChannelProven())
		truthy(sim:client(1):addon().OfficerNotes:Set(Sim.guidOf(3), MARK))
		sim:advance(600)
		eq(said, 0) eq(sim:client(2):addon().Store:Count("onotes"), 0)
		sim.officerChannel = true
		sim:advance(1500)
		truthy(sim:client(1):addon().Officer.ChannelProven())
		truthy(said > 0)
		eq(sim:client(2):addon().Store:Get("onotes", Sim.guidOf(3)).text, MARK)
	end)
end)
