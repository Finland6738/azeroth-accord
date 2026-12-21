-- The rights of the guild events between whole clients on the new engine (M32.2; SPEC-30 §6.1, §8, EVT-06, EVT-40, EVT-41, EVT-52): one client
-- writes and signs with its own key what its addon would refuse, and the others show none of it. Shapes, limits and ends:
-- Tests/test_events_data.lua.
local SET, DAY, HOUR = "events", 86400, 3600
local function with(t, more) for k, v in pairs(more or {}) do t[k] = v end return t end

describe("between clients, one of which cheats", function()
	local function a(sim, i) return sim:client(i):addon() end
	local function E(sim, i) return a(sim, i).GuildEvents end
	local function guild(opts)
		opts.setup = function(M) M.useEngine, M.features = true, { season = true, raid = true, schedule = true } end
		opts.latency, opts.accounts = { 0.05, 0.5 }, true
		local sim = Sim.new(opts)
		sim:setStep(0.5)
		sim:advance(120)
		return sim
	end
	-- What the client writes with its own key, past every rule of its addon.
	local function force(sim, i, id, body) local leaf, why = a(sim, i).Engine.Live.state.node:Write(SET, id, body) truthy(leaf, why) end

	it("events, sign-ups and a line-up reach everybody; nothing that is forged is shown by the others", function()
		local sim = guild{ clients = 4, officers = { 1 }, seed = 81 }
		local start = math.floor(a(sim, 1).Calendar.RealmNow() / DAY + 2) * DAY + 20 * HOUR
		local f = { n = "Molten Core", c = "raid", i = 409, l = 180, s = start }
		local guid = Sim.guidOf
		local rec, why = E(sim, 1):Create("o", f)
		truthy(rec, why)
		local o = E(sim, 1).Key(rec.id).key
		local run = E(sim, 2):Create("m", with(with({}, f), { n = "Onyxia" }))
		local m = E(sim, 2).Key(run.id).key
		sim:advance(120)
		truthy(E(sim, 3):Sign(guid(3), o, { a = "c", s = 1, r = "t" }))
		truthy(E(sim, 1):SaveLineup(o, "1t" .. guid(3):sub(8)))
		sim:advance(120)
		for i = 1, 4 do eq(#E(sim, i):Events(), 2, "client " .. i) eq(E(sim, i):SignUps(o)[guid(3)].a, "c", "client " .. i) notNil(E(sim, i):Lineup(o)) end
		-- client 4 is a member with a changed addon
		local day = math.floor(start / DAY)
		force(sim, 4, ("E:o%d:%s:5"):format(day, guid(4)), with({}, f))
		force(sim, 4, "E:" .. o, with(with({}, f), { st = "x" }))
		force(sim, 4, "E:" .. m, with(with({}, f), { st = "x", of = true }))
		force(sim, 4, "L:" .. o, { p = "" })
		force(sim, 4, "S:" .. guid(3) .. ":" .. o, { a = "n", s = 1, r = "t", t = start })
		force(sim, 4, "K:" .. guid(4) .. ":1", { c = guid(3) })
		force(sim, 4, ("E:m%d:%s:5"):format(day, guid(4)), with(with({}, f), { s = start + 6 * DAY }))
		force(sim, 4, "S:" .. guid(4) .. ":" .. o, { a = "c", s = 2, r = "h", p = start, t = start })
		sim:advance(300)
		for i = 1, 3 do
			local who = "client " .. i
			eq(#E(sim, i):Events(), 2, who) isNil(E(sim, i):Event(o).st, who) isNil(E(sim, i):Event(m).st, who) truthy(E(sim, i):Lineup(o).p ~= "", who)
			eq(E(sim, i):SignUps(o)[guid(3)].a, "c", who) isNil(E(sim, i):SignUps(o)[guid(4)], who)
			isNil(a(sim, i).Store:Get(SET, "K:" .. guid(4) .. ":1"), who)
		end
		-- and its honest sign-up is taken: a refusal is of one record, not of the player
		force(sim, 4, "S:" .. guid(4) .. ":" .. m, { a = "t", s = 2, r = "h", t = start })
		sim:advance(120)
		for i = 1, 3 do eq(E(sim, i):SignUps(m)[guid(4)].a, "t", "client " .. i) end
	end)

	it("EVT-40, EVT-41: an event of a chosen rank that came before the choice, and what stays when the rank is taken away", function()
		local sim = guild{ clients = 3, officers = { 1 }, seed = 82 }
		local start = math.floor(a(sim, 1).Calendar.RealmNow() / DAY + 2) * DAY + 20 * HOUR
		local mine = a(sim, 2).Compat.Player.GUID()
		local rank = sim:client(2).Mock.guild.myRank
		local id = ("E:o%d:%s:5"):format(math.floor(start / DAY), mine)
		force(sim, 2, id, { n = "Molten Core", c = "raid", i = 409, l = 180, s = start })
		sim:advance(120)
		eq(#E(sim, 3):Events(), 0, "no right yet")
		truthy(E(sim, 1):SetRanks({ rank }))
		sim:advance(400)
		for i = 1, 3 do eq(#E(sim, i):Events(), 1, "client " .. i) end
		-- and one made as it should be, with the choice there
		local rec, why = E(sim, 2):Create("o", { n = "Onyxia", c = "raid", i = 249, l = 180, s = start })
		truthy(rec, why)
		sim:advance(120)
		for i = 1, 3 do eq(#E(sim, i):Events(), 2, "client " .. i) end
		truthy(E(sim, 1):SetRanks({}))
		sim:advance(600)
		for i = 1, 3 do notNil(E(sim, i):Event(E(sim, i).Key(rec.id).key), "a present officer confirms it, client " .. i) end
		eq(select(2, E(sim, 2):Create("o", { n = "Again", c = "raid", i = 409, l = 180, s = start })), "authority")
		force(sim, 2, rec.id, { n = "Onyxia", c = "raid", i = 249, l = 180, s = start, st = "x" })
		sim:advance(600)
		for i = 1, 3, 2 do isNil(E(sim, i):Event(E(sim, i).Key(rec.id).key).st, "what comes after the choice went counts for nothing, client " .. i) end
	end)
end)
