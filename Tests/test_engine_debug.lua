-- /accord debug on the new sync engine (M30.5; Core/Diagnostics.lua, Engine/Gate.lua): the state of the guild, the lists, what waits, what was
-- refused by set and by reason, what the exchange ignored, the slowest steps, and whether the first data were ready at the login and after
-- how long. The owner pastes it in an issue: no name, no key, no leaf, no content; a member is told nothing of the officers; nothing that
-- tells who voted or liked. With the engine off the report is as it was: no section of it.
local TITLE = "== New sync engine =="

local function guild(n, officers, off)
	local sim = Sim.new{ clients = n, officers = officers, seed = 13, latency = { 0.05, 0.5 }, loss = 0, accounts = true,
		setup = function(M, _, c) M.useEngine = true M.features = { groups = true, groupfinder = false } M.player.level = 20
			if not off then c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end end }
	sim:setStep(0.5)
	for i = 1, sim:count() do local c = sim:client(i) if c.online then c.Mock.FastCrypto() end end
	return sim
end
local function report(c) return c:addon().Diagnostics.Report() end
local function section(c)
	local text = report(c)
	local from = text:find(TITLE, 1, true)
	if not from then return nil end
	local to = text:find("\n== ", from + #TITLE, true)
	return text:sub(from, to and to - 1 or #text)
end
local function state(c) return c:addon().Engine.Live.state end

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 3, members = {} } end)

	it("the report has no section of it", function()
		falsy(AzerothAccord.Diagnostics.Report():find("New sync engine", 1, true))
		for _, s in ipairs(AzerothAccord.Diagnostics.Collect().sections) do falsy(s.title:find("engine", 1, true), s.title) end
	end)
end)

describe("the report of the engine", function()
	it("says the guild, the lists, the waits, the refusals and the first data, in a few lines", function()
		local sim = guild(3, { 1 })
		sim:advance(300)
		local a = sim:client(2)
		truthy(a:addon().Store:Put("recipes", a:guid() .. ":171", { char = a:guid(), skillLine = 171, ids = { 1, 2 } }))
		sim:advance(120)
		local text = section(a)
		notNil(text)
		local lines = {}
		for line in text:gmatch("[^\n]+") do lines[#lines + 1] = line end
		truthy(#lines <= 24, "short: " .. #lines)
		contains(text, "guild session: confirmed")
		contains(text, "roster picture: number")
		matches(text, "key: here; first data: ready %d+ s after the login")
		matches(text, "file: %d+ list%(s%), %d+ version%(s%), %d+ KB; %d+ key%(s%) known")
		matches(text, "waits: %d+ version%(s%) wait for a list, %d+ record%(s%) wait for a right or a key, %d+ with a version missing, %d+ with two to choose from")
		contains(text, "gate: ")
		contains(text, "refused by set: ")
		matches(text, "exchange GUILD: asked %d+, heard %d+, useless %d+; ignored: ")
		contains(text, "slowest steps: engine ")
		truthy(state(a).readyAfter ~= nil)
	end)

	it("counts a refusal by set and by reason, and the Store and the modules say it too", function()
		local sim = guild(2, { 1 })
		sim:advance(300)
		local a = sim:client(2)
		local gate = state(a).node.gate
		-- a revision of the accounts set with an author that is not a GUID: refused by its shape
		local word, why = gate:Revision({ s = "accounts", i = "x", a = "nobody", w = ("A"):rep(11), t = 1, n = 1, r = {}, b = "{}" }, "Bob")
		eq(word, "refused")
		matches(section(a), "refused by set: accounts %(" .. why .. " 1%)")
		eq(a:addon().Store.stats.bySet.accounts[why], 1)
		contains(report(a), "refused by set: accounts (" .. why .. " 1)")
	end)

	it("counts what others wrote with a later version, and tells a member nothing of the officers' shelf (M32.1)", function()
		local sim = guild(3, { 1 })
		sim:advance(300)
		for i, want in ipairs({ "3 entr(ies) in the lists, kept and not read; set(s) 200, 201", "2 entr(ies) in the lists, kept and not read; set(s) 200" }) do
			local c = sim:client(i)
			falsy(section(c):find("of a later version", 1, true))
			state(c).node.ledger.by.SOMEBODY = { [1] = { x = { s = 200, t = 1, n = 1, g = 1 }, y = { s = 200, t = 1, n = 1, g = 2 } }, [3] = { z = { s = 201, t = 1, n = 1, g = 3 } } }
			contains(section(c), "of a later version: " .. want)
		end
	end)

	it("holds no name, no key, no guild, no content", function()
		local sim = guild(3, { 1 })
		sim:advance(300)
		local a = sim:client(2)
		truthy(a:addon().Store:Put("recipes", a:guid() .. ":171", { char = a:guid(), skillLine = 171, ids = { 4242, 4343 } }))
		truthy(a:addon().Store:Put("contacts", a:guid(), { account = "T", battleTag = "Secret#1234", discord = "secret_disc" }))
		sim:advance(120)
		local text = section(a)
		local key = state(a).keys:Get()
		falsy(text:find("Player%-"), "no GUID")
		falsy(text:find("Secret", 1, true))
		falsy(text:find("secret_disc", 1, true))
		falsy(text:find("4242", 1, true))
		falsy(text:find(key.writer, 1, true), "no writer")
		falsy(text:find(a:addon().Engine.Bytes.ToText(key.pk), 1, true), "no key")
		for i = 1, 3 do
			local c = sim:client(i)
			falsy(text:find(c.name, 1, true), "no name of a player")
		end
		falsy(text:find("Accord", 1, true), "no guild name")
	end)

	it("tells a member nothing of the officers' shelf, and an officer all of it", function()
		local sim = guild(3, { 1 })
		sim:advance(300)
		local boss, member = sim:client(1), sim:client(2)
		for _, c in ipairs({ boss, member }) do
			local sets = state(c).node.gate.stats.sets
			sets.onotes, sets.accounts = { right = 2 }, { right = 1 }
			state(c).facade.states.onotes = { x = { waiting = 1 } }   -- a note of the officers that waits for a right
			local x = state(c).node.exchanges.OFFICER
			if x then x.stats.ignored.officerthing = 1 end
		end
		local mine, theirs = section(boss), section(member)
		contains(mine, "onotes (right 2)")
		contains(mine, "waits: 0 version(s) wait for a list, 1 record(s) wait for a right or a key")
		contains(theirs, "waits: 0 version(s) wait for a list, 0 record(s) wait for a right or a key")
		contains(mine, "exchange OFFICER")
		falsy(theirs:find("onotes", 1, true), "a member is not told which of the officers' sets were refused")
		falsy(theirs:find("exchange OFFICER", 1, true))
		falsy(theirs:find("officerthing", 1, true))
		contains(theirs, "accounts (right 1)")
	end)
end)
