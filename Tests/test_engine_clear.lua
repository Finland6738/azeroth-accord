-- Clear guild data, the sizes and "What I share" on the new sync engine (M30.5; Engine/Live.lua, Data/GuildKey.lua). Whole clients of the
-- simulator, each with the real engine (Mock.useEngine): the file of one guild is emptied, in memory and saved, and the data come back from
-- the guild; the key of this computer stays (SPEC-29 §10.3); no other guild is touched; the pages say the engine's real numbers.
local function guild(n, officers)
	local sim = Sim.new{ clients = n, officers = officers, seed = 11, latency = { 0.05, 0.5 }, loss = 0, accounts = true,
		setup = function(M, _, c) M.useEngine = true M.features = { groups = true, groupfinder = false } M.player.level = 20
			c.E.AzerothAccordVaultDB = { format = 1, run = "on" } end }
	sim:setStep(0.5)
	for i = 1, sim:count() do local c = sim:client(i) if c.online then c.Mock.FastCrypto() end end
	return sim
end
local function live(c) return c:addon().Engine.Live end
local function file(c, key) return c.E.AzerothAccordVaultDB.guilds[key or c:addon().GuildKey:Current()] end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
-- the values in a table, at any depth: the new node leaves empty tables of its own where the old file had content
local function leaves(t) local n = 0 for _, v in pairs(t) do n = n + (type(v) == "table" and leaves(v) or 1) end return n end
local function recipe(c, ids) return c:addon().Store:Put("recipes", c:guid() .. ":171", { char = c:guid(), skillLine = 171, ids = ids }) end
local function account(c) return c:addon().Store:Put("accounts", c:guid(), { token = "Tok" .. c.index, chars = { { guid = c:guid() } } }) end

describe("Clear guild data on the engine", function()
	it("empties this guild's file and what runs on it, keeps the key, and the data come back from the guild", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local a, b = sim:client(2), sim:client(3)
		live(a).Page("roster")
		truthy(account(a)) truthy(recipe(a, { 1, 2 }))
		sim:advance(240)
		local key = a:addon().GuildKey:Current()
		local g = file(a)
		truthy(count(g.revs) > 0 and count(g.seals) > 0, "the file holds the guild's data")
		local secret = a.E.AzerothAccordVaultDB.key.seed
		truthy(secret and #secret > 0)
		local writer = live(a).state.keys:Get().writer
		local freed = a:addon().SettingsModel.ClearGuildData()
		truthy(freed > 0, "bytes freed")
		for _, part in ipairs({ "revs", "seals", "refused", "waiting", "half", "later" }) do eq(leaves(g[part]), 0, part) end
		-- the new node made its own state at once: nothing of the old one (sessions it knew, names of versions, the day of the last logout)
		eq(count(g.writer.good), 0) eq(count(g.writer.past), 0) isNil(g.writer.at) eq(g.writer.last, 0)
		truthy(count(g.writers) <= 1, "who speaks for whom: nobody, or this computer's own key that the new node says again at once")
		eq(a.E.AzerothAccordVaultDB.key.seed, secret, "the key stays")
		-- the guild is told again of the key and of the data
		sim:advance(360)
		eq(live(a).state.keys:Get().writer, writer, "the same key")
		eq(a:addon().Store:Get("recipes", a:guid() .. ":171").ids[2], 2, "the data came back from the guild")
		truthy(a:addon().Store:Get("accounts", a:guid()))
		truthy(count(file(a).revs) > 0)
		-- and it writes again: the guild sees the new version
		truthy(recipe(a, { 1, 2, 3 }))
		sim:advance(240)
		eq(#b:addon().Store:Get("recipes", a:guid() .. ":171").ids, 3)
	end)

	it("touches no other guild's file, and nothing of the account", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		truthy(account(a))
		sim:advance(60)
		local db = a.E.AzerothAccordVaultDB
		db.guilds["Other/Guild"] = { revs = { x = { s = "accounts" } }, seals = {}, writer = {}, keep = {}, writers = {}, refused = {}, waiting = {}, half = {}, later = {} }
		local token = a:addon().Config:Token()
		truthy(a:addon().SettingsModel.ClearGuildData())
		notNil(db.guilds["Other/Guild"].revs.x)
		eq(a:addon().Config:Token(), token)
		sim:advance(120)
		notNil(db.guilds["Other/Guild"].revs.x)
	end)

	it("an officer's clear empties the officers' shelf too: nothing of it stays in the file", function()
		local sim = guild(3, { 1 })
		sim:advance(240)
		local boss = sim:client(1)
		local g = file(boss)
		truthy(boss:addon().Store:Put("onotes", boss:guid(), { char = boss:guid(), text = "NOTE" }))
		sim:advance(120)
		truthy(count(g.revs) > 0)
		boss:addon().SettingsModel.ClearGuildData()
		eq(count(g.revs), 0)
		eq(count(g.seals), 0)
	end)
end)

describe("the sizes and What I share on the engine", function()
	it("say the real numbers of the file, one line for each set that holds something", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		live(a).Page("roster")
		truthy(account(a)) truthy(recipe(a, { 1, 2 }))
		sim:advance(180)
		local s = a:addon().SettingsModel.Sizes()
		truthy(s.guild and s.guild > 0)
		local by = {}
		for _, p in ipairs(s.parts) do by[p.name] = p end
		notNil(by.accounts) notNil(by.recipes)
		eq(by.recipes.records, 1)
		truthy(by.recipes.bytes > 0)
		notNil(by.seals, "the lists of the file")
		for i = 2, #s.parts do truthy(s.parts[i - 1].bytes >= s.parts[i].bytes, "biggest first") end
		local lines = table.concat(a:addon().SettingsView.SizeLines(), "\n")
		matches(lines, "recipes: [%d%.]+ [KMB]+ %(1 records%)")
		falsy(lines:find("Accord", 1, true), "no guild name")
	end)

	it("show how many records the signed lists name, and what is shown today stays", function()
		local sim = guild(2, { 1 })
		sim:advance(240)
		local a = sim:client(2)
		truthy(account(a)) truthy(recipe(a, { 1, 2 }))
		sim:advance(120)
		local text
		for _, row in ipairs(a:addon().ShareModel.Describe()) do if row.id == "hello" then text = table.concat(row.lines, "\n") end end
		notNil(text)
		contains(text, "Addon version")
		matches(text, "The lists this computer signs name %d+ record%(s%) in all, with no content%.")
		truthy(tonumber(text:match("name (%d+) record")) >= 2, "the accounts record and the recipes at least")
	end)
end)
