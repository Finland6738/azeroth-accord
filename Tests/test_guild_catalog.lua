-- The officers' choice of the realm guild catalogue (M24.2; SPEC-25 §16.2; ADR 0044; SPEC-10 Q270): the set `gcat`. Its
-- done-when: it is accepted only from an officer of the receiver's roster; a client that does not know the set ignores it
-- (simulator). Also: the closed form of the record, who may write it and when, `Listed`, the switch `catalog` off.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function GC() return AzerothAccord.GuildCatalog end
local function GP() return AzerothAccord.GuildProfile end

local ME, BOB, BOSS = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000C0C"
local MEMBERS = {
	{ name = "Bob", class = "MAGE", rank = 3, guid = BOB },
	{ name = "Boss", class = "PALADIN", rank = 1, guid = BOSS },
}

local function setup(rank, features)
	return function(Mk)
		Mk.features = features or { discovery = true, catalog = true }
		Mk.player.name, Mk.player.guid = "Aria", ME
		Mk.guild.Set{ name = "Accord", myRank = rank, members = MEMBERS }
	end
end

local function record(over)
	local rec = { id = "catalog", author = BOSS, rev = 1, time = GetServerTime(), on = true, since = 20261204 }
	for k, v in pairs(over or {}) do rec[k] = v end
	return rec
end

local function content()
	return { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 0, note = "Be kind", disc = "accord-guild" }
end

local function publish()
	truthy(GP():Save(content()))
	truthy(GP():Publish(true))
end

---------------------------------------------------------------------------------------------------------------------
describe("the switch of M24 (on since M24.7)", function()
	before_boot(setup(1, { discovery = true, catalog = false }))

	it("needs `discovery`; off, the set is neither written nor accepted", function()
		eq(A().Features.catalog, false)
		falsy(A().Features.On("catalog"))
		deepEq(A().Features.REQUIRES.catalog, { "discovery" })
		falsy(S().IsActive("gcat"))
		falsy(GC():CanWrite())
		eq(select(2, GC():Set(true)), "off")
		eq(S():Receive("gcat", { record() }, "Boss", "GUILD"), 0)
		S():Records("gcat")["catalog"] = record()
		isNil(GC():Get()); falsy(GC():On()); falsy(GC():Listed())
		A().Features.catalog = true
		truthy(S().IsActive("gcat"))
		A().Features.discovery = false
		falsy(A().Features.On("catalog"), "without discovery")
		A().Features.discovery, A().Features.catalog = true, false
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the record `gcat` (SPEC-25 §16.2)", function()
	before_boot(setup(1))

	it("has a closed form within 128 B", function()
		truthy(GC().ValidRecord(record()))
		truthy(GC().ValidRecord(record({ on = false })))
		falsy(GC().ValidRecord(record({ id = "other" })))
		falsy(GC().ValidRecord(record({ zz = 1 })), "an unknown field")
		falsy(GC().ValidRecord(record({ on = 1 })))
		falsy(GC().ValidRecord(record({ since = "today" })))
		falsy(GC().ValidRecord(record({ since = 20261399 })), "not a day")
		local noDay = record()
		noDay.since = nil
		falsy(GC().ValidRecord(noDay), "on says since when")
		noDay.on = false
		truthy(GC().ValidRecord(noDay))
		local long = record({ author = "Player-4398-0ABCDEF1" })
		local size = A().Config.EstimateSize(long)
		T.log(("gcat: the record with a long GUID is %d B (estimated)"):format(size))
		truthy(size <= 128 and S().SETS.gcat.maxBytes == GC().BYTES and GC().BYTES == 128, "size " .. size)
		truthy(GC().ValidRecord(long))
		eq(#Mock.errors, 0)
	end)

	it("is accepted only from an officer of the roster", function()
		eq(S():Receive("gcat", { record({ author = BOB }) }, "Bob", "GUILD"), 0, "a member's own record")
		eq(S():Receive("gcat", { record() }, "Bob", "GUILD"), 0, "no relay by a member")
		eq(S():Receive("gcat", { record() }, "Stranger", "GUILD"), 0, "not in the roster")
		eq(S():Receive("gcat", { record({ extra = 1 }) }, "Boss", "GUILD"), 0, "an unknown field")
		isNil(GC():Get())
		eq(S():Receive("gcat", { record() }, "Boss", "GUILD"), 1)
		truthy(GC():On())
		eq(#Mock.errors, 0)
	end)

	it("is written by an officer, switched on only with the profile published, and keeps the first day", function()
		eq(select(2, GC():Set(false)), "none", "nothing was ever on")
		eq(select(2, GC():Set("yes")), "invalid")
		eq(select(2, GC():Set(true)), "unpublished")
		publish()
		local events = 0
		A().Bus:On("GCATALOG_CHANGED", function() events = events + 1 end)
		local rec = GC():Set(true)
		truthy(rec)
		eq(rec.on, true); eq(rec.since, A().Compat.ServerDay()); eq(rec.author, ME)
		eq(events, 1)
		eq(GC():Set(true).rev, rec.rev, "nothing changed, nothing written")
		Mock.Advance(2 * 86400)
		local off = GC():Set(false)
		eq(off.on, false); eq(off.since, rec.since)
		eq(GC():Set(true).since, rec.since, "the first time stays")
		eq(#Mock.errors, 0)
	end)

	it("lists the guild only with the switch on and the profile published", function()
		falsy(GC():Listed())
		publish()
		falsy(GC():Listed(), "published, not chosen")
		truthy(GC():Set(true))
		truthy(GC():Listed())
		truthy(GP():Publish(false))
		truthy(GC():On(), "the choice stays")
		falsy(GC():Listed(), "taking the profile back is enough")
		truthy(GP():Publish(true))
		truthy(GC():Set(false))
		falsy(GC():Listed())
		eq(#Mock.errors, 0)
	end)

	it("takes at most 10 revisions of an author an hour", function()
		publish()
		for i = 1, 10 do truthy(GC():Set(i % 2 == 1), "revision " .. i) end
		eq(select(2, GC():Set(true)), "rate")
		Mock.Advance(3601)
		truthy(GC():Set(true))
		GC().Reset()
		local accepted = 0
		for i = 1, 12 do
			accepted = accepted + S():Receive("gcat", { record({ rev = 100 + i, on = i % 2 == 0 }) }, "Boss", "GUILD")
		end
		eq(accepted, 10, "the receiver counts them too")
		eq(#Mock.errors, 0)
	end)
end)

describe("a member and the record `gcat`", function()
	before_boot(setup(3))

	it("never writes it, and answers by what the officers chose", function()
		falsy(GC():CanWrite())
		eq(select(2, GC():Set(true)), "authority")
		eq(S():Receive("gcat", { record() }, "Boss", "GUILD"), 1)
		truthy(GC():On())
		falsy(GC():Listed(), "no profile published")
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("`gcat` between clients (simulator)", function()
	local function newSim(opts)
		opts.setup = opts.setup or function(Mk) Mk.features = { discovery = true, catalog = true } end
		opts.latency = { 0.05, 0.3 }
		return Sim.new(opts)
	end

	local function held(sim, i)
		local rec = sim:client(i):addon().Store:Get("gcat", "catalog")
		return rec and rec.on
	end

	it("reaches every member, also who logs in later", function()
		local sim = newSim{ clients = 3, officers = { 1 }, offline = { 3 }, seed = 242 }
		sim:advance(200)
		local a1 = sim:client(1):addon()
		truthy(a1.GuildProfile:Save(content()))
		truthy(a1.GuildProfile:Publish(true))
		truthy(a1.GuildCatalog:Set(true))
		sim:advance(60)
		eq(held(sim, 2), true, "pushed to who is online")
		truthy(sim:client(2):addon().GuildCatalog:Listed())
		sim:client(3):login()
		sim:advance(1500)
		eq(held(sim, 3), true, "asked for by who comes later")
		truthy(a1.GuildCatalog:Set(false))
		sim:advance(60)
		eq(held(sim, 2), false); eq(held(sim, 3), false)
		falsy(sim:client(2):addon().GuildCatalog:Listed())
	end)

	it("follows the officers' switch of the editor and Take back on every member (M24.6)", function()
		local sim = newSim{ clients = 2, officers = { 1 }, seed = 246 }
		sim:advance(200)
		local a1, a2 = sim:client(1):addon(), sim:client(2):addon()
		truthy(a1.GuildProfile:Save(content()))
		truthy(a1.GuildProfile:Publish(true))
		truthy(a1.ProfileEditor:SetCatalog(true))
		sim:advance(60)
		truthy(a2.GuildCatalog:Listed(), "the member answers once it has the record")
		truthy(a1.GuildProfile:Publish(false))
		sim:advance(120)
		falsy(a2.GuildCatalog:Listed(), "taken back")
		truthy(a1.GuildProfile:Publish(true))
		sim:advance(120)
		truthy(a2.GuildCatalog:Listed(), "published again: the choice was kept")
		truthy(a1.ProfileEditor:SetCatalog(false))
		sim:advance(60)
		falsy(a2.GuildCatalog:Listed(), "switched off")
	end)

	it("is refused from a member who is not an officer, whoever it reaches", function()
		local sim = newSim{ clients = 3, officers = { 1 }, seed = 243 }
		sim:advance(200)
		-- a modified client: the member writes the record past GuildCatalog
		if Mock.engine then   -- its own engine refuses to write it; a modified one is refused by the others' (T26, Tests/test_engine_gate.lua)
			eq(select(2, sim:client(2):addon().Store:Put("gcat", "catalog", { on = true, since = 20261204 })), "authority")
			return
		end
		truthy(sim:client(2):addon().Store:Put("gcat", "catalog", { on = true, since = 20261204 }))
		sim:advance(1500)
		isNil(held(sim, 1), "the officer refuses it")
		isNil(held(sim, 3), "another member refuses it")
	end)

	it("is ignored by a client that does not know the set, which keeps syncing the rest", function()
		local function forget(a)
			a.Store.SETS.gcat = nil
			for i = #a.Store.SET_ORDER, 1, -1 do
				if a.Store.SET_ORDER[i] == "gcat" then table.remove(a.Store.SET_ORDER, i) end
			end
			for i = #a.Sync.OWN, 1, -1 do
				if a.Sync.OWN[i].kind == "gcat" then table.remove(a.Sync.OWN, i) end
			end
		end
		local sim = newSim{ clients = 3, officers = { 1 }, seed = 244 }
		forget(sim:client(3):addon())
		sim:advance(200)
		local a1, a3 = sim:client(1):addon(), sim:client(3):addon()
		truthy(a1.GuildProfile:Save(content()))
		truthy(a1.GuildProfile:Publish(true))
		truthy(a1.GuildCatalog:Set(true))
		sim:advance(1800)
		eq(held(sim, 2), true)
		isNil(next(a3.Store:Records("gcat")), "nothing stored")
		eq(a3.Store:Get("gprofile", "profile").sub, "Friendly raiders", "the profile still arrives")
		eq(a3.Sync.state.stats.refused, 0, "nothing counted against the sender")
		falsy(a3.Transport:IsQuarantined(sim:client(1):fullName()))
	end)

	it("costs nothing in the HELLO of a guild that never switched it on, nor with `catalog` off", function()
		if Mock.engine then return end   -- there is no HELLO: what is not written costs nothing
		local fields = {}
		local sim = newSim{ clients = 2, officers = { 1 }, seed = 245 }
		for i = 1, 2 do
			local T_ = sim:client(i):addon().Transport
			local original = T_.Send
			T_.Send = function(self, dist, msg, opts)
				if msg.t == "HELLO" and msg.gc ~= nil then fields[i] = true end
				return original(self, dist, msg, opts)
			end
		end
		sim:advance(900)
		isNil(fields[1]); isNil(fields[2])
		local a1 = sim:client(1):addon()
		truthy(a1.GuildProfile:Save(content()))
		truthy(a1.GuildProfile:Publish(true))
		truthy(a1.GuildCatalog:Set(true))
		sim:advance(1800)
		truthy(fields[1], "a client that holds the record says so")
	end)
end)
