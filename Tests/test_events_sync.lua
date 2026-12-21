-- The places of the guild events between whole clients on the new engine (M32.3; SPEC-30 §4.2, §6.6, §13: EVT-10, EVT-19, EVT-20, EVT-24,
-- EVT-27 to EVT-30, EVT-41, EVT-42): the same line of places on every computer, two people at the same time, old files. The rules
-- themselves: Tests/test_events_places.lua.
local SET, DAY, HOUR = "events", 86400, 3600
local guid = Sim.guidOf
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
local function login(sim, i, seconds)
	sim:client(i):login()
	sim:client(i).Mock.FastCrypto()
	sim:advance(seconds or 180)
end
local function form(sim, more)
	local f = { n = "Molten Core", c = "raid", i = 409, l = 180, s = math.floor(a(sim, 1).Calendar.RealmNow() / DAY + 2) * DAY + 20 * HOUR }
	for k, v in pairs(more or {}) do f[k] = v end
	return f
end
local function create(sim, i, kind, f)
	local rec, why = E(sim, i):Create(kind, f)
	truthy(rec, why)
	return E(sim, i).Key(rec.id).key
end
local function sign(sim, i, k, a_, r, n)
	local rec, why = E(sim, i):Sign(guid(i), k, { a = a_, s = 1, r = r or "m", n = n })
	truthy(rec, why)
end
-- What one client says of an event, as a text: places, reserve and the others, by the number of the client.
local function view(sim, i, k)
	local st, why = E(sim, i):Standing(k)
	if not st then return why end
	local out = { st.state }
	for _, name in ipairs({ "places", "reserve", "tentative", "absent", "apart" }) do
		local list = {}
		for n, row in ipairs(st[name]) do list[n] = tostring(tonumber(row.char:sub(-8), 16) - 0xA000) .. (row.after and "!" or "") .. (row.left and "?" or "") end
		if #list > 0 then out[#out + 1] = name .. " " .. table.concat(list, ",") end
	end
	return table.concat(out, "; ")
end
local function all(sim, k, want, why)
	want = want or view(sim, 1, k)
	for i = 1, sim:count() do if sim:client(i).online then eq(view(sim, i, k), want, ("%s, client %d"):format(why or "", i)) end end
	return want
end
local function signUps(sim, i, k)
	local n = 0
	for _, rev in pairs(a(sim, i).Engine.Live.state.node.ledger.revs) do if rev.s == SET and rev.i:find("^S:") and rev.i:find(k, 1, true) then n = n + 1 end end
	return n
end

describe("the places between clients", function()
	it("two take the last place in the same second: the same one waits everywhere, and moves up everywhere", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 91, loss = 0.01 }
		local k = create(sim, 1, "o", form(sim, { m = 2, r = { t = 1 } }))
		sim:advance(120)
		sign(sim, 5, k, "c", "t")
		sim:advance(60)
		sign(sim, 4, k, "c") sign(sim, 3, k, "c") sign(sim, 2, k, "c", "t")
		eq(view(sim, 4, k), "full; places 5,4", "for some seconds each of them has it") eq(view(sim, 3, k), "full; places 5,3")
		sim:advance(180)
		all(sim, k, "full; places 5,3; reserve 2,4", "the lower character")
		for i = 1, 5 do eq(signUps(sim, i, k), 4, "one record for each, no double") end
		sign(sim, 3, k, "n")
		sim:advance(120)
		all(sim, k, "full; places 5,4; reserve 2; absent 3", "a place got free: the tank waits for a tank's")
		sign(sim, 3, k, "c")
		sim:advance(120)
		all(sim, k, "full; places 5,4; reserve 2,3", "who gave a place up starts again")
	end)

	it("EVT-24: one player with two characters on two computers at once: the later one counts on every client", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 92 }
		for _, i in ipairs({ 3, 4 }) do   -- both say of the other that they are one player
			truthy(a(sim, i).Store:Put("accounts", guid(i), { token = "TOKENOFONEPLAYER", chars = { { guid = guid(3), name = sim:charName(3), level = 60 }, { guid = guid(4), name = sim:charName(4), level = 60 } } }))
		end
		local k = create(sim, 1, "o", form(sim, { m = 2 }))
		sim:advance(180)
		for i = 1, 5 do truthy(a(sim, i).Store:SameAccount(guid(3), guid(4)), "client " .. i) end
		sign(sim, 5, k, "c")
		sim:advance(60)
		sign(sim, 3, k, "c")
		sim:advance(1)
		sign(sim, 4, k, "c")                                        -- it has not heard of the other yet
		sim:advance(180)
		all(sim, k, "full; places 5,4; apart 3", "the later one")
		-- and who sees both chooses: the other one goes
		eq(select(2, E(sim, 3):Sign(guid(3), k, { a = "l", s = 1, r = "m" })), "other")
		truthy(E(sim, 3):Sign(guid(3), k, { a = "l", s = 1, r = "m" }, true))
		sim:advance(180)
		all(sim, k, "full; places 5,3", "one answer")
	end)

	it("two officers change the same event, and the same line-up: both versions stay, one is shown everywhere", function()
		local sim = guild{ clients = 5, officers = { 1, 2 }, seed = 93 }
		local k = create(sim, 1, "o", form(sim, { m = 2, r = { m = 1 } }))
		sim:advance(120)
		sign(sim, 4, k, "c") sim:advance(5) sign(sim, 5, k, "c")
		sim:advance(120)
		all(sim, k, "open; places 4; reserve 5")
		truthy(E(sim, 1):Change(k, form(sim, { m = 2 })))
		truthy(E(sim, 2):Change(k, form(sim, { m = 5, n = "Onyxia" })))
		truthy(E(sim, 1):SaveLineup(k, "1m" .. guid(4):sub(8)))
		truthy(E(sim, 2):SaveLineup(k, "1m" .. guid(5):sub(8)))
		sim:advance(300)
		all(sim, k, nil, "the same version is shown")
		for i = 1, 5 do
			for _, id in ipairs({ "E:" .. k, "L:" .. k }) do
				eq(#a(sim, i).Engine.Live.Facade():Others(SET, id), 1, id:sub(1, 1) .. " client " .. i)
				eq((a(sim, i).Engine.Live.Facade():State(SET, id) or {}).conflict and true, true, "to review, client " .. i)
			end
			eq(E(sim, i):Lineup(k).p, E(sim, 1):Lineup(k).p) eq(E(sim, i):Event(k).n, E(sim, 1):Event(k).n)
		end
	end)

	it("closed by hand while members sign up, then a line-up: nobody moves up by themselves", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 94, loss = 0.01 }
		local k = create(sim, 2, "m", form(sim, { m = 2 }))
		sim:advance(120)
		sign(sim, 3, k, "c")
		sim:advance(120)
		truthy(E(sim, 2):Close(k, true))
		sim:advance(2)
		sign(sim, 4, k, "c")
		sim:advance(120)
		all(sim, k, "closed; places 3; reserve 4!", "after the closing")
		truthy(E(sim, 2):SaveLineup(k, "1m" .. guid(3):sub(8) .. " 1t+" .. guid(1):sub(8)))
		sim:advance(60)
		sign(sim, 3, k, "n")
		sim:advance(120)
		all(sim, k, "closed; places 3?,1; reserve 4!", "the organiser's choice, with the mark")
	end)
end)

describe("old files (EVT-20)", function()
	-- So many days with nobody online.
	local function pass(sim, days)
		for i = 1, sim:count() do sim:client(i):logout() end
		sim.epoch = sim.epoch + days * DAY
		sim:advance(5)
	end

	it("a client away for a week ends like the others, and nothing of its own is lost", function()
		local sim = guild{ clients = 6, officers = { 1 }, seed = 95, loss = 0.01 }
		local soon, far = create(sim, 1, "o", form(sim, { m = 2 })), create(sim, 1, "o", form(sim, { m = 3, s = form(sim).s + 20 * DAY }))
		sim:advance(120)
		sign(sim, 6, far, "c")
		sim:advance(120)
		sim:client(6):logout()
		sign(sim, 3, far, "c") sign(sim, 4, far, "c", "t") sign(sim, 3, soon, "c")
		sim:advance(60)
		truthy(E(sim, 1):Change(far, form(sim, { m = 2, n = "Onyxia", s = form(sim).s + 21 * DAY })))
		sign(sim, 4, far, "n")
		sign(sim, 5, far, "l", "h", "ten minutes")
		local run = create(sim, 2, "m", form(sim, { s = form(sim).s + 12 * DAY }))
		truthy(E(sim, 1):Cancel(soon, "No healer"))
		sim:advance(180)
		pass(sim, 7)
		for i = 1, 6 do login(sim, i, 5) end
		sim:advance(600)
		all(sim, far, "full; places 6,3; reserve 5; absent 4", "the event that it knew")
		all(sim, run, "open", "the one that it did not")
		all(sim, soon, "cancelled; apart 3", "cancelled while it was away")
		for i = 1, 6 do eq(E(sim, i):Event(far).n, "Onyxia") eq(E(sim, i):Standing(far).rows[guid(6)].moved, true, "it answered for another start") end
	end)

	it("a deleted event does not come back from a file of a month ago", function()
		local sim = guild{ clients = 5, officers = { 1 }, seed = 96 }
		local far = form(sim).s + 50 * DAY
		local k, stays = create(sim, 1, "o", form(sim, { s = far })), create(sim, 1, "o", form(sim, { s = far, n = "Onyxia" }))
		local run = create(sim, 2, "m", form(sim, { s = far }))
		sim:advance(120)
		for i = 1, 5 do eq(#E(sim, i):Events(), 3, "client " .. i) end
		sim:client(4):logout() sim:client(5):logout()              -- with all three in their files
		sim:advance(10)
		truthy(E(sim, 1):Delete(k)) truthy(E(sim, 2):Delete(run))
		sim:advance(120)
		pass(sim, 30)
		login(sim, 4, 5) login(sim, 5)                              -- the old files alone, then with the others
		eq(#E(sim, 4):Events(), 3, "nobody has told them yet")
		for i = 1, 3 do login(sim, i, 5) end
		sim:advance(900)
		for i = 1, 5 do
			local list = E(sim, i):Events()
			eq(#list, 1, "client " .. i) eq(list[1].key, stays)
			eq(select(2, E(sim, i):Standing(k)), "missing")
		end
		sign(sim, 5, stays, "c")
		sim:advance(120)
		all(sim, stays, "open; places 5", "and the one that stays goes on")
	end)
end)
