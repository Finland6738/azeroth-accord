-- Keys made in the game for officers too, no key twice in the guild, whose file this is, and the Guild Master's list (owner, 2026-12-16;
-- Data/OwnKey.lua, UI/KeyPage.lua, UI/OfficerKeys.lua, UI/CopyWindow.lua; SPEC-29 §10.3). Whole addons, each with the engine; the last
-- part runs with the engine off. The signatures are the harness's fast ones: Tests/test_engine_keys.lua has the real ones.
local function guild(opts)
	local tags = opts.tags or {}
	opts.setup = function(M, i, c)
		M.useEngine = true
		M.player.battleTag = tags[i] == nil and ("Player%d#%d"):format(i, 1000 + i) or tags[i] or nil
		c.E.AzerothAccordVaultDB = opts.vault and opts.vault(i) or { format = 1, run = "on" }
	end
	opts.latency, opts.accounts = { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advance(opts.first or 240)
	return sim
end
local function rows(a) local out = {} for _, r in ipairs(a.Actions:Refresh()) do if r.provider == "key" then out[#out + 1] = r end end return out end
-- anywhere in a table, as text
local function holds(v, needle, seen)
	if type(v) == "string" then return v:find(needle, 1, true) ~= nil end
	if type(v) ~= "table" then return false end
	seen = seen or {}
	if seen[v] then return false end
	seen[v] = true
	for k, x in pairs(v) do if holds(k, needle, seen) or holds(x, needle, seen) then return true end end
	return false
end

describe("an officer's key made in the game", function()
	it("counts for an officer's change, and the other officers' clients confirm it by themselves (the Guild Master's or two)", function()
		local sim = guild{ clients = 4, master = 1, officers = { 2, 3 }, seed = 41 }
		local b = sim:client(2):addon()
		local s = b.OwnKey.State()
		truthy(s.here) eq(s.made, "game") eq(s.officer, true)
		truthy(b.Store:Put("guildcfg", "handbook", { ranks = {} }), "an officer's record with the key that the game made")
		for i = 1, 4 do sim:client(i):addon().Engine.Live.Page({ "contacts", "coplay", "likes" }) end
		local writer, guid = s.writer, sim:client(2):guid()
		sim:advanceUntil(function() return sim:client(4):addon().Engine.Live.state.node.authority:Confirmed(writer, guid) == true end, 1800)
		local A = sim:client(4):addon().Engine.Live.state.node.authority
		eq(A:Confirmed(writer, guid), true, "a member who never heard the officer knows that the key is theirs")
		local _, master = A:Voices("_bind", writer, guid)
		eq(master, true, "the Guild Master's client confirmed it")
		local S4 = sim:client(4):addon().Store
		sim:advanceUntil(function() return S4:Get("guildcfg", "handbook") ~= nil end, 900)   -- the record may come after the confirmation
		truthy(S4:Get("guildcfg", "handbook"), "and their change counts there")
		for i = 1, 4 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)

	it("Make it now: a few seconds of mouse movement fill the bar, and nothing of the secret is on the screen, in the chat or in the report", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 42, first = 20 }
		local c = sim:client(1)
		local a = c:addon()
		falsy(a.OwnKey.State().here)
		truthy(a.Shell:OpenView("settings:key"))
		local info = a.SettingsView.frame.key
		truthy(info.own.bar:IsShown()) truthy(info.own.now:IsShown()) falsy(info.own.move:IsShown())
		info.own.now:Click()
		truthy(info.moving) truthy(info.own.move:IsShown()) falsy(info.own.now:IsShown())
		local before, moves = a.OwnKey.State().making, 0
		while a.OwnKey.State().making < 1 and moves < 2000 do
			moves = moves + 1
			c.Mock.MoveCursor(100 + moves % 37, 200 + moves % 53)
		end
		truthy(before < 0.5) truthy(moves <= a.Engine.Keys.NEED, "one reading for each new position of the pointer")
		eq(a.OwnKey.State().making, 1)
		c.Mock.MoveCursor(5, 5)
		falsy(info.moving, "the bar is full: the pointer is not watched any more")
		sim:advance(130)   -- the BattleTag is there, so it waits for nothing but the work
		local s = a.OwnKey.State()
		truthy(s.here) isNil(s.making) eq(s.made, "game")
		matches(info.own.state:GetText(), a.KeyPage.Name(s.writer))
		local seed = c.E.AzerothAccordVaultDB.key.seed
		truthy(#seed > 20)
		for name, t in pairs(c.E) do if type(name) == "string" and name:find("^AzerothAccord.*DB$") then eq(holds(t, seed), name == "AzerothAccordVaultDB", name) end end
		local report = table.concat(a.Diagnostics.EngineLines(), "\n")
		falsy(report:find(seed, 1, true)) falsy(report:find(s.writer, 1, true), "not even its public name")
		for _, e in ipairs(c.Mock.chat.sent) do falsy(e.message:find(seed, 1, true)) end
		-- an officer makes a new key the same way
		info.own.new:Click()
		truthy(a.OwnKey.State().making) truthy(info.moving)
		eq(#c.Mock.errors, 0)
	end)
end)

describe("no key twice in the guild", function()
	it("a new key that the guild knows is made again from new readings; after the tries a plain message", function()
		local sim = guild{ clients = 2, seed = 43, first = 2 }
		local a = sim:client(1):addon()
		local Live, n = a.Engine.Live, 0
		local taken = Live.taken
		Live.taken = function(writer) n = n + 1 if n == 1 then return true end return taken(writer) end
		sim:advanceUntil(function() return n >= 1 end, 400)
		falsy(a.OwnKey.State().here) truthy(a.OwnKey.State().making < 0.1, "the readings begin again")
		sim:advanceUntil(function() return a.OwnKey.State().here end, 400)
		eq(n, 2)
		-- always taken: the tries end, the page says it, and nothing more is tried
		Live.taken = function() n = n + 1 return true end
		a.OwnKey.New()
		n = 0
		sim:advance(900)
		eq(n, a.Engine.Keys.TRIES)
		local s = a.OwnKey.State()
		truthy(s.full)
		truthy(a.Shell:OpenView("settings:key"))
		matches(a.SettingsView.frame.key.own.state:GetText(), tostring(a.Engine.Keys.TRIES))
		falsy(a.SettingsView.frame.key.own.now:IsShown())
		sim:advance(300)
		eq(n, a.Engine.Keys.TRIES, "never an endless loop")
		eq(#sim:client(1).Mock.errors, 0)
	end)

	it("Taken: another player's character, nobody, or a key that this computer had; never the player's own characters", function()
		local sim = guild{ clients = 3, seed = 44 }
		local a = sim:client(1):addon()
		local O, A = a.OwnKey, a.Engine.Live.state.node.authority
		local me, alt, other = sim:client(1):guid(), "Player-1-0000ABCD", sim:client(2):guid()
		local db = sim:client(1).E.AzerothAccordVaultDB.key
		db.chars[alt] = true
		A.writers.ALTSKEYxxxxx = { pk = "x", chars = { [alt] = 100 }, seen = 100 }
		A.writers.OTHERSKEYxxx = { pk = "x", chars = { [other] = 100 }, seen = 100 }
		A.writers.NOBODYKEYxxx = { pk = "x", chars = {}, seen = 100 }
		falsy(O.Taken("ALTSKEYxxxxx"), "an alt of this file shares a key on purpose")
		falsy(O.Taken("FREEKEYxxxxx"))
		truthy(O.Taken("OTHERSKEYxxx"))
		truthy(O.Taken("NOBODYKEYxxx"))
		truthy(O.Taken(O.State().writer), "the key of this computer: the readings were poor")
		eq(O.Equal().made, 3) eq(O.Equal().heard, 0)
		truthy(O.Mine(me)) truthy(O.Mine(alt)) falsy(O.Mine(other), "both have their accounts record, and neither lists the other")
		eq(#sim:client(1).Mock.errors, 0)
	end)

	it("looked at again later: another player's character announces the own key; a new key, a row, the count, no key in the report", function()
		local sim = guild{ clients = 3, officers = { 3 }, seed = 45 }
		local a, b = sim:client(1):addon(), sim:client(2):addon()
		for i = 1, 3 do sim:client(i):addon().Engine.Live.Page({ "contacts", "coplay", "likes" }) end
		sim:advance(120)
		falsy(a.OwnKey.Clash())
		-- client 2 gets a copy of client 1's key (a file copied between two people, not the window's case: client 2's own BattleTag is
		-- the one its file knows)
		local key = sim:client(1).E.AzerothAccordVaultDB.key
		local own = key.pk
		b.Engine.Live.Part.swap(b.Engine.Keys.New({ seed = key.seed, pk = key.pk, made = "game" }))
		sim:advanceUntil(function() return a.OwnKey.State().clash end, 900)
		local s = a.OwnKey.State()
		truthy(s.clash) truthy(s.making, "a new key is being made")
		eq(a.OwnKey.Equal().heard, 1)
		local r = rows(a)
		eq(#r, 1) eq(r[1].urgency, 3) eq(r[1].key, "clash")
		falsy(a.OwnKey.Clash(), "counted once for each key")
		local report = table.concat(a.Diagnostics.EngineLines(), "\n")
		matches(report, "1 announced later")
		falsy(report:find(own, 1, true)) falsy(report:find(key.seed, 1, true))
		for i = 1, 3 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)
end)

describe("whose file this is", function()
	local function engine(a) return a.Engine.Live.state end

	it("no BattleTag yet: it waits and never calls it a copy; the first one is kept; a new one on a known character is taken", function()
		local sim = guild{ clients = 1, seed = 46, tags = { false } }
		local c = sim:client(1)
		local a = c:addon()
		eq(a.OwnKey.Verify(), "wait")
		c.E.AzerothAccordVaultDB.key.tag = "SOMEBODYELSE"   -- even with a fingerprint that is not this player's
		sim:advance(60)
		eq(a.OwnKey.Verify(), "wait") falsy(a.OwnKey.Foreign()) falsy(a.CopyWindow:Holds())
		c.E.AzerothAccordVaultDB.key.tag = nil
		c.Mock.player.battleTag = "Alpha#1111"
		sim:advance(6)
		eq(a.OwnKey.verdict, "ok")
		local db = c.E.AzerothAccordVaultDB.key
		local first = db.tag
		eq(#first, 12) truthy(db.chars[c:guid()]) falsy(holds(db, "Alpha"), "only a fingerprint")
		c.Mock.player.battleTag = "Renamed#2222"
		eq(a.OwnKey.Verify(), "ok", "the player changed it: this character is in the file")
		truthy(db.tag ~= first) falsy(a.OwnKey.Foreign())
		truthy(engine(a).node, "the engine goes on")
		eq(#c.Mock.errors, 0)
	end)

	it("a copied file: no tabs, only the window; nothing is deleted before the confirmation, then exactly the listed tables", function()
		local sim = guild{ clients = 2, seed = 47 }
		local c = sim:client(1)
		local a = c:addon()
		eq(a.OwnKey.verdict, "ok")
		truthy(c.E.AzerothAccordDB) truthy(c.E.AzerothAccordVaultDB.key.seed)
		-- the file now comes from another player: their BattleTag's fingerprint and their characters
		c.E.AzerothAccordVaultDB.key.chars = { ["Player-9-0000FFFF"] = true }
		c.E.AzerothAccordVaultDB.key.tag = "ANOTHERTAGxx"
		c:logout()
		c:login()
		local reloads = 0
		c.E.ReloadUI = function() reloads = reloads + 1 end
		a = c:addon()
		sim:advance(10)
		eq(a.OwnKey.verdict, "foreign") truthy(a.CopyWindow:Holds())
		local d = a.CopyWindow.dialog
		truthy(d and d:IsShown(), "the window comes by itself")
		isNil(engine(a).node, "the engine stops: the other player's key is not announced")
		isNil(a.OwnKey.State().making, "no key is made either")
		-- no tabs: opening Accord shows the window only
		d:Close()
		a.Shell:Toggle()
		falsy(a.Shell:IsShown()) truthy(d:IsShown())
		d:Close()
		a.Shell:OpenView("settings:key")
		falsy(a.Shell:IsShown()) truthy(d:IsShown())
		-- the first click asks; nothing is gone
		d.again:Click()
		eq(d.again:GetLabel(), "Confirm") matches(d.status:GetText(), "Confirm")
		truthy(c.E.AzerothAccordDB) truthy(c.E.AzerothAccordVaultDB.key) eq(reloads, 0)
		sim:advance(1)
		d.again:Click()
		eq(reloads, 1)
		for _, name in ipairs(a.OwnKey.WIPE) do isNil(c.E[name], name) end
		local vault = c.E.AzerothAccordVaultDB
		eq(vault.run, "on") eq(vault.format, 1) isNil(vault.key) isNil(vault.guilds)
		truthy(c.E.AzerothAccordCharDB, "the file of the character that plays now is this player's")
		eq(#c.Mock.errors, 0)
	end)

	it("a late BattleTag, or a wrong one on a known character, never brings the window and never deletes", function()
		local sim = guild{ clients = 1, seed = 48, tags = { false } }
		local c = sim:client(1)
		local a = c:addon()
		c.E.ReloadUI = function() error("never") end
		local db = c.E.AzerothAccordVaultDB.key
		db.tag, db.chars = "ANOTHERTAGxx", { ["Player-9-0000FFFF"] = true }
		for _ = 1, 30 do sim:advance(5) eq(a.OwnKey.verdict, "wait") end
		falsy(a.CopyWindow:Holds()) falsy(a.OwnKey.StartAgain()) truthy(c.E.AzerothAccordDB)
		db.chars[c:guid()] = true
		c.Mock.player.battleTag = "Late#3333"
		sim:advance(6)
		eq(a.OwnKey.verdict, "ok") falsy(a.CopyWindow:Holds())
		eq(a.CopyWindow:StartAgain(), false) truthy(c.E.AzerothAccordVaultDB.key.seed)
		eq(#c.Mock.errors, 0)
	end)
end)

describe("the Guild Master's list", function()
	it("officers with a key, confirmed or waiting, one not heard yet, and taking an officer's key back with a confirmation", function()
		local sim = guild{ clients = 5, master = 1, officers = { 2, 3 }, offline = { 3 }, seed = 49 }
		for i = 1, 5 do if sim:client(i).online then sim:client(i):addon().Engine.Live.Page({ "contacts", "coplay", "likes" }) end end
		sim:advance(1200)
		local a = sim:client(1):addon()
		truthy(a.OfficerKeys.Visible())
		falsy(sim:client(2):addon().OfficerKeys.Visible(), "for the Guild Master only")
		falsy(sim:client(4):addon().OfficerKeys.Visible())
		local list = a.OwnKey.Officers()
		eq(#list, 3)
		eq(list[1].master, true) eq(list[1].me, true)
		local two, three
		for _, o in ipairs(list) do if o.guid == sim:client(2):guid() then two = o elseif o.guid == sim:client(3):guid() then three = o end end
		eq(#two.keys, 1) eq(two.keys[1].confirmed, true) eq(two.keys[1].master, true)
		eq(#three.keys, 0, "never online with the Guild Master: not heard, which is not 'no key'")
		local c = a.OfficerKeys.Counts(list)
		eq(c.officers, 3) eq(c.unheard, 1)
		truthy(a.Shell:OpenView("settings:officerkeys"))
		local info = a.SettingsView.frame.officerKeys
		matches(info.intro:GetText(), "only what this computer has heard")
		local card2, card3
		for _, o in ipairs(info.cards) do
			if o.title:GetText():find(sim:charName(2), 1, true) then card2 = o elseif o.title:GetText():find(sim:charName(3), 1, true) then card3 = o end
		end
		matches(card2.text:GetText(), "Guild Master") matches(card3.text:GetText(), "No key heard")
		falsy(info.cards[1].backs[1] and info.cards[1].backs[1]:IsShown(), "the own key: the page Key")
		local writer = two.keys[1].writer
		card2.backs[1]:Click()
		local d = a.KeyPage.dialog
		truthy(d:IsShown()) matches(d.text:GetText(), "officer")
		d.rows[#d.rows]:Click() sim:advance(1)
		d.go:Click() eq(d.go:GetLabel(), "Confirm")
		isNil(a.Engine.Live.state.node.authority:RevokedAt(writer), "nothing before the confirmation")
		sim:advance(1) d.go:Click() sim:advance(5)
		falsy(d:IsShown())
		truthy(a.Engine.Live.state.node.authority:RevokedAt(writer))
		sim:advanceUntil(function() return sim:client(4):addon().Engine.Live.state.node.authority:RevokedAt(writer) ~= nil end, 900)
		truthy(sim:client(4):addon().Engine.Live.state.node.authority:RevokedAt(writer), "it counts at once for everybody")
		sim:advanceUntil(function() return sim:client(2):addon().OwnKey.State().revoked end, 900)
		truthy(sim:client(2):addon().OwnKey.State().revoked, "the officer sees it, and makes a new key")
		for i = 1, 5 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)
end)

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 0, members = {} } M.player.battleTag = "Alpha#1111" end)
	it("nothing of this runs, shows or blocks: no window, no list, no check, no new key", function()
		if Mock.engine then return end
		local a = AzerothAccord
		falsy(a.OfficerKeys.Visible()) falsy(a.CopyWindow:Holds()) isNil(a.CopyWindow:Open())
		isNil(a.OwnKey.Verify()) falsy(a.OwnKey.Foreign()) falsy(a.OwnKey.StartAgain()) falsy(a.OwnKey.Stir(1, 2)) falsy(a.OwnKey.Clash())
		isNil(a.OwnKey.Officers()) eq(a.OwnKey.Equal().made, 0)
		for _, p in ipairs(a.Shell.views.settings.pages()) do ne(p.id, "officerkeys") ne(p.id, "key") end
		Mock.Advance(60)
		isNil(AzerothAccordVaultDB)
		a.Shell:Toggle()
		truthy(a.Shell:IsShown(), "the window opens as always")
		eq(#Mock.errors, 0)
	end)
end)
