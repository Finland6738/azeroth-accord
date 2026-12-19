-- Both engines side by side (M31.3, SPEC-29 §11.5; Data/SideBySide.lua, Engine/Live.lua): today's sync decides, the new one runs beside it
-- and nothing of M25 changes; what is written in M25 goes into the engine; every difference has its name; the report has no name and no id.
-- AZACCORD_ENGINE=1 gives the modules the new engine: there is no today's sync to stand beside.
local real = it
local function it(name, fn) real(name, function() if not Mock.engine then fn() end end) end

-- `who(i)`: "side", "on" or nil (no engine) for the client i.
local function guild(n, officers, who, opts)
	opts = opts or {}
	opts.clients, opts.officers, opts.seed, opts.latency, opts.accounts = n, officers, opts.seed or 5, { 0.05, 0.5 }, opts.accounts ~= false
	opts.setup = function(M, i, c)
		M.features, M.player.level = { groups = true, groupfinder = false }, 20
		local run = who(i)
		if run then c.E.AzerothAccordVaultDB = { format = 1, run = run } end
	end
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	for i = 1, n do sim:client(i).Mock.FastCrypto() end
	return sim
end
local function both() return "side" end
local function state(c) return c:addon().Engine.Live.state end
local function side(c) return c:addon().SideBySide end
local function sets(c) return c.E.AzerothAccordDB.guilds[c:addon().GuildKey:Current()].store.sets end
local function contacts(c, n) return c:addon().Store:Put("contacts", c:guid(), { account = "T" .. c.index, battleTag = "X#" .. n }) end
local function running(sim, ...)
	local list = { ... }
	truthy(sim:advanceUntil(function()
		for _, i in ipairs(list) do local s = state(sim:client(i)) if not (s.ready and s.node and s.node.writer) then return false end end
		return true
	end, 400), "the engines are ready")
	sim:advance(30)
end
local function compare(sim, c)
	local row
	sim:advanceUntil(function() return side(c).Compare(function(r) row = r end) end, 60)
	truthy(sim:advanceUntil(function() return row ~= nil end, 60), "compared")
	return row.last, row
end
local function dump(v)
	if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function debugText(c) return table.concat(side(c).DebugLines() or {}, "\n") end

describe("side by side", function()
	it("today's sync decides and goes on; the engine tells nobody anything and shows no page", function()
		local sim = guild(3, { 1 }, both)
		local told = {}
		for i = 1, 3 do
			local a = sim:client(i):addon()
			for _, event in ipairs({ "KEY_CHANGED", "RECORD_STATE_CHANGED" }) do a.Bus:On(event, function() told[#told + 1] = event end) end
			a.Bus:On("STORE_CHANGED", function(_, _, _, what) if what ~= nil then told[#told + 1] = "STORE_CHANGED of the engine" end end)
			eq(a.Engine.Live.Mode(), "side") falsy(a.Store:OnEngine()) truthy(a.GuildKey:Current(), "the modules know their guild at once")
		end
		running(sim, 1, 2, 3)
		local a, b = sim:client(1), sim:client(2)
		local held = contacts(b, 7)
		eq(held.rev, 1, "today's record, with today's number")
		sim:advance(120)
		eq(a:addon().Store:Get("contacts", b:guid()).battleTag, "X#7")
		eq(sets(a).contacts[b:guid()].rev, 1, "in today's table")
		deepEq(told, {})
		for i = 1, 3 do
			local c = sim:client(i)
			local old, new = 0, 0
			for _, e in ipairs(c.Mock.chat.sent) do
				if e.prefix == "AzAccord3" or e.prefix == "AzAccord3d" then new = new + 1 elseif e.prefix:find("^AzAccord") then old = old + 1 end
			end
			truthy(old > 0, "today's messages go out") truthy(new > 0, "the engine's too")
			falsy(c:addon().KeyPage and c:addon().KeyPage.Visible and c:addon().KeyPage.Visible())
			falsy(c:addon().ChangeoverView.Visible())
			eq(c:addon().Changeover.Why(), "off")
			eq(#c.Mock.errors, 0)
		end
	end)

	it("the memories of M31.1 are not put back, and the trial has a table of its own", function()
		local sim = guild(2, { 1 }, both)
		local a = sim:client(1)
		local data = a:addon().GuildKey:Data()
		data.likes = data.likes or {}
		data.likes.given = { acc1 = 100 }
		running(sim, 1, 2)
		contacts(a, 1)
		sim:advance(60)
		eq(data.likes.given.acc1, 100)
		local real, n = a:addon().GuildKey:Current(), 0
		for key, g in pairs(a.E.AzerothAccordVaultDB.guilds) do
			n = n + 1
			ne(key, real) isNil(g.forgot) truthy(next(g.revs))
		end
		eq(n, 1)
		eq(a:addon().Changeover.Forget(), false)
	end)

	it("a client with the engine on takes nothing of the trial", function()
		local sim = guild(3, { 1 }, function(i) return i == 3 and "on" or "side" end)
		running(sim, 1, 2, 3)
		contacts(sim:client(2), 3)
		sim:client(3):addon().Engine.Live.Page("roster")
		sim:advance(400)
		isNil(sim:client(3):addon().Store:Get("contacts", sim:client(2):guid()))
		truthy(state(sim:client(1)).facade:Get("contacts", sim:client(2):guid()), "the other trial client has it")
		for leaf, rev in pairs(state(sim:client(3)).g.revs) do eq(rev.a, sim:client(3):guid(), leaf) end
	end)

	it("a write arrives in the other client's engine: the same on both; nothing of M25's file changes with a comparison", function()
		local sim = guild(2, { 1 }, both)
		running(sim, 1, 2)
		local a, b = sim:client(1), sim:client(2)
		contacts(a, 1) contacts(b, 2)
		local id = "b:" .. a:addon().Applications.FormKey("Grumpy")
		truthy(a:addon().Store:Put("gblock", id, { who = "Grumpy" }))
		sim:advance(200)
		local before = dump(sets(a))
		local c = compare(sim, a)
		eq(c.diff, 0, debugText(a)) eq(c.noengine, 0)
		truthy(c.same >= 4, "contacts and accounts of both")
		eq(dump(sets(a)), before)
		local d = compare(sim, b)
		eq(d.diff, 0, debugText(b))
		contains(debugText(a), "day 1 of 7")
	end)

	it("what was written while the engine was not there is found at the next login, and counted", function()
		local sim = guild(2, { 1 }, both)
		running(sim, 1, 2)
		local a, b = sim:client(1), sim:client(2)
		contacts(a, 1)
		sim:advance(30)
		a:logout()
		local text, n = a.saved.AzerothAccordVaultDB:gsub('%["run"%]="side"', '["run"]="none"')
		eq(n, 1)
		a.saved.AzerothAccordVaultDB = text
		a:login() a.Mock.FastCrypto()
		falsy(side(a).On()) isNil(state(a).session)
		contacts(a, 5)
		sim:advance(60)
		a:logout()
		a.saved.AzerothAccordVaultDB = a.saved.AzerothAccordVaultDB:gsub('%["run"%]="none"', '["run"]="side"')
		a:login() a.Mock.FastCrypto()
		running(sim, 1)
		eq(state(a).facade:Get("contacts", a:guid()).battleTag, "X#5")
		local _, row = compare(sim, a)
		truthy(row.again >= 1, "counted")
		sim:advance(60)
		eq(state(b).facade:Get("contacts", a:guid()).battleTag, "X#5")
	end)

	it("a write in the second of the logout is in the engine, and no loss at the next login", function()
		local sim = guild(2, { 1 }, both)
		running(sim, 1, 2)
		local a = sim:client(2)
		local _, row = compare(sim, a)
		eq(row.again, 0)
		contacts(a, 9)
		side(a).Mirror()                                          -- at work, or not yet: the logout finds what is left
		a:addon().Store:Put("accounts", a:guid(), { token = "Last", chars = { { guid = a:guid() } } })
		a:logout() a:login() a.Mock.FastCrypto()
		running(sim, 2)
		eq(state(a).facade:Get("contacts", a:guid()).battleTag, "X#9")
		eq(sets(a).contacts[a:guid()].battleTag, "X#9")
		_, row = compare(sim, a)
		eq(row.again, 0) eq(row.late, 0)
	end)

	it("a demotion: today's sync deletes the officers' data, and the engine beside it does too", function()
		local sim = guild(2, { 1, 2 }, both)
		running(sim, 1, 2)
		local a = sim:client(2)
		local id = "b:" .. a:addon().Applications.FormKey("Grumpy")
		truthy(a:addon().Store:Put("gblock", id, { who = "Grumpy" }))
		sim:advance(30)
		truthy(state(a).facade:Get("gblock", id), "in the engine")
		a.Mock.guild.SetMyRank(3)
		for i = 1, 2 do
			for _, m in ipairs(sim:client(i).Mock.guild.members) do if m.name == a.name then m.rank = 3 end end
			sim:client(i).Mock.Fire("GUILD_ROSTER_UPDATE")
		end
		a.Mock.Fire("PLAYER_GUILD_UPDATE")
		sim:advance(240)
		isNil((sets(a).gblock or {})[id], "deleted by today's sync")
		isNil(state(a).facade:Get("gblock", id))
		for leaf, rev in pairs(state(a).g.revs) do ne(rev.s, "gblock", leaf) end
		eq(#a.Mock.errors, 0)
	end)

	it("the engine's jobs leave half of the queue to today's sync", function()
		local sim = guild(2, { 1 }, both)
		local E, L, ran = sim:client(1):addon().Executor, sim:client(1):addon().Engine.Live, 0
		local Count = E.Count
		E.Count = function() return L.HALF end
		eq(L.Job("engine receive", function() ran = ran + 1 end), "dropped")
		E.Count = Count
		eq(ran, 0)
	end)

	it("another player's file: the engine stops, and no window and no notice come", function()
		local sim = guild(2, { 1 }, both)
		for i = 1, 2 do sim:client(i).Mock.player.battleTag = "P" .. i .. "#1" end
		running(sim, 1, 2)
		local a = sim:client(2)
		local s = state(a)
		s.foreign = true
		falsy(a:addon().OwnKey.Foreign()) falsy(a:addon().OwnKey.StartAgain())
		contains(debugText(a), "another player")
	end)

	it("Clear guild data empties the trial too, and it begins again", function()
		local sim = guild(2, { 1 }, both)
		running(sim, 1, 2)
		local a = sim:client(1)
		contacts(a, 1)
		sim:advance(30)
		local g, writer = state(a).g, state(a).keys:Get().writer
		truthy(next(g.revs))
		a:addon().GuildKey:Clear()
		eq(state(a).keys:Get().writer, writer, "the key stays")
		sim:advance(60)
		truthy(state(a).node)
		local n = 0
		for _ in pairs(a.E.AzerothAccordVaultDB.guilds) do n = n + 1 end
		eq(n, 1, "no table of the guild itself")
	end)
end)

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 1, officerRanks = 1, members = {} } end)
	local function output() return table.concat(Mock.PlainOutput(), "\n") end

	it("nothing runs, no table is made, no section; the switch is by hand and only in a development copy", function()
		local a = AzerothAccord
		AzerothAccord.Store:Put("contacts", UnitGUID("player"), { account = "T" })
		Mock.Advance(60)
		isNil(AzerothAccordVaultDB)
		eq(a.SideBySide.DebugLines(), false)
		falsy(a.Diagnostics.Report():find("Side by side", 1, true))
		Mock.Slash("/accord measure side")
		contains(output(), "side by side: off")
		isNil(AzerothAccordVaultDB, "looking makes nothing")
		a.Config.DEV = false
		Mock.Slash("/accord measure side on")
		contains(output(), "only in a development copy") isNil(AzerothAccordVaultDB)
		a.Config.DEV = true
		Mock.Slash("/accord measure side on")
		eq(AzerothAccordVaultDB.run, "side") isNil(a.Engine.Live.state.session, "not before the /reload")
		AzerothAccordVaultDB.guilds["R/G"] = { keepme = true }
		AzerothAccordVaultDB.guilds["R/G" .. a.Engine.Live.SIDE] = {}
		AzerothAccordVaultDB.side = { days = {} }
		Mock.Slash("/accord measure side off")
		isNil(AzerothAccordVaultDB.run)
		Mock.Slash("/accord measure side forget")
		truthy(AzerothAccordVaultDB.guilds["R/G"].keepme) isNil(AzerothAccordVaultDB.guilds["R/G" .. a.Engine.Live.SIDE]) isNil(AzerothAccordVaultDB.side)
		AzerothAccordVaultDB.run = "on"
		Mock.Slash("/accord measure side off")
		eq(AzerothAccordVaultDB.run, "on", "the engine alone is not this switch's")
		eq(#Mock.errors, 0)
	end)
end)
