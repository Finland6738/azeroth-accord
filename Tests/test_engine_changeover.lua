-- The change-over from zero (M31.1, SPEC-29 §11.2, §11.4, the checks of §12.3, ENG-T29): one officer brings over, once, the handbook, the
-- public profile with its logo and the blocked players, as new versions signed by them; the memories of the old data are put back once.
-- Data/Changeover.lua, UI/Changeover.lua. Whole addons, each with the engine (the signatures are the harness's fast ones); the last part
-- runs with the engine off.
local OTHER, GM_FAKE = "Player-1-0000BEEF", "Player-1-0000CAFE"   -- authors that the old file claims: nobody of the guild wrote these

local function guild(opts)
	opts.setup = function(M, i, c)
		M.useEngine = true
		if opts.prepare then opts.prepare(M, i, c) end
	end
	opts.latency, opts.accounts = opts.latency or { 0.05, 0.5 }, true
	local sim = Sim.new(opts)
	sim:setStep(0.5)
	sim:advanceUntil(function()
		for i = 1, sim:count() do local s = sim:client(i):addon().Engine.Live.state if not (s.ready and s.node and s.node.writer) then return false end end
		return true
	end, opts.first or 300)
	return sim
end

-- The guild's table of the old file (AzerothAccordDB), as the old sync left it.
local function oldData(c)
	local a = c:addon()
	local key = a.Engine.Live.state.guild
	local db = c.E.AzerothAccordDB
	db.guilds[key] = db.guilds[key] or {}
	return db.guilds[key], key
end
local function put(c, set, rec)
	local data = oldData(c)
	data.store = data.store or {}
	data.store.sets = data.store.sets or {}
	data.store.sets[set] = data.store.sets[set] or {}
	data.store.sets[set][rec.id] = rec
end

local LONG = ("Raids start at 21:00. Be at the stone ten minutes before, with food and flasks.\n"):rep(12)   -- over 600 bytes: written in slices
local function logoCode()
	local fix = assert(loadstring(assert(Mock.ReadFixture("logo_codes.lua")), "@logo_codes.lua"))()
	return fix.star_black.code
end
local function profileFields()
	return { sub = "Friendly raiders", emb = { t = 2, e = 1006, b = 0, gc = 0x1F3A58, bc = 0xD7DDE4, ec = 0xE3B43D },
		desc = "We raid twice a week and help everyone level. New players welcome.", lang1 = 5, lang = 1 + 16,
		pace = 2, tags = { 1, 2, 11 }, days = 1 + 4, t0 = 1140, t1 = 1320, rec = 2, want = { [5] = 2, [11] = 1 + 2 },
		newb = true, minL = 20, minI = 0, note = "Be kind", disc = "accord-guild", on = true, pub = 31, first = 1767225600, upd = 1767312000, v = 1 }
end

-- What the old sync of this guild holds: four pages (one a template, one long), a default page deleted, the seeding, the profile, the logo,
-- two blocked players and one unblocked, a declined application, and some records of other sets. `edit(id, rec)` changes one.
local function fill(c, edit)
	local a, t = c:addon(), 1767000000
	local function rec(set, r)
		r.rev, r.time, r.author = r.rev or 3, r.time or t, r.author or OTHER
		if edit then edit(r.id, r) end
		put(c, set, r)
	end
	local info = a.HandbookDefaults.Template(a.HandbookDefaults.PAGES[1])
	info.id = "P:info"
	rec("handbook", info)
	rec("handbook", { id = "P:rules", del = true })
	rec("handbook", { id = "P:welcome", title = "Welcome", body = "Be kind. We are here to relax after work.", order = 5 })
	rec("handbook", { id = "P:raids", title = "Raids", body = LONG, order = 15, author = GM_FAKE })
	rec("handbook", { id = "seeded", at = 1766000000, by = "0.20.0" })
	local p = profileFields()
	p.id = "profile"
	rec("gprofile", p)
	rec("glogo", { id = "logo", v = 1, c = logoCode() })
	local Ap = a.Applications
	rec("gblock", { id = "b:" .. Ap.FormKey("Grumpy"), who = "Grumpy" })
	rec("gblock", { id = "b:" .. Ap.FormKey("Spammer"), who = "Spammer", ac = "0123abcd" })
	rec("gblock", { id = "b:" .. Ap.FormKey("Forgiven"), del = true })
	rec("gapp", { id = "A:1", who = "Declined", st = "declined", at = t, su = t })
	rec("news", { id = "N:1", title = "Old news", body = "x" })
	rec("polls", { id = "Q:1", q = "Old poll?" })
	c.E.AzerothAccordSyncDB = c.E.AzerothAccordSyncDB or { guilds = { [a.Engine.Live.state.guild] = { leaves = { L1 = "abc" }, vouched = { { "x", 1 } } } } }
end

-- A text of a table, its keys in order: equal texts are equal bytes.
local function dump(v, seen)
	if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
	seen = seen or {}
	if seen[v] then return "<cycle>" end
	seen[v] = true
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = "[" .. dump(k, seen) .. "]=" .. dump(v[k], seen) end
	seen[v] = nil
	return "{" .. table.concat(out, ",") .. "}"
end
local function oldFiles(c)
	local data = oldData(c)
	return dump(data.store) .. "\n" .. dump(c.E.AzerothAccordSyncDB)
end

-- The versions of one writer in the ledger: { ["set|id"] = n }.
local function versions(c, writer)
	local out = {}
	for _, rev in pairs(c:addon().Engine.Live.state.node.ledger.revs) do
		if rev.w == writer then out[rev.s .. "|" .. tostring(rev.i)] = (out[rev.s .. "|" .. tostring(rev.i)] or 0) + 1 end
	end
	return out
end
local function writerOf(c) return c:addon().Engine.Live.state.node.writer.key.writer end
local function settled(sim, c) sim:advanceUntil(function() return next(c:addon().Engine.Live.state.facade.long) == nil end, 60) end

local WRITTEN = { "handbook|P:info", "handbook|P:welcome", "handbook|P:raids", "handbook|seeded", "gprofile|profile", "glogo|logo" }

describe("the copy of the three things (ENG-T29)", function()
	it("the preview says what would be written; one click writes exactly that and nothing else, signed by the officer; the old files stay byte by byte", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 51 }
		local c = sim:client(1)
		local a = c:addon()
		eq(a.Config.db.account, c.E.AzerothAccordDB, "the old file is the table that the game saves")
		fill(c)
		local before = oldFiles(c)
		local whole = dump(c.E.AzerothAccordDB)
		local p = a.Changeover.Plan()
		eq(dump(c.E.AzerothAccordDB), whole, "the preview reads the old file without a write, not even the date of a visit")
		isNil(p.why) eq(p.new, 8) eq(p.here, 0) eq(p.off, 0) eq(p.over, 0)
		local kinds = {}
		for _, r in ipairs(p.rows) do kinds[#kinds + 1] = r.kind .. ":" .. r.id end
		deepEq(kinds, { "page:P:welcome", "page:P:info", "page:P:raids", "seeded:seeded", "profile:profile", "logo:logo",
			"block:b:" .. a.Applications.FormKey("Grumpy"), "block:b:" .. a.Applications.FormKey("Spammer") })
		local L = c.E.LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")
		matches(p.rows[4].label, L["HANDBOOK_TPL_RULES"])
		-- the page of Settings, for an officer
		truthy(a.ChangeoverView.Visible())
		truthy(a.Shell:OpenView("settings:changeover"))
		local info = a.SettingsView.frame.changeover
		local name = a.Provenance.AuthorName(c:guid()) or c.name
		matches(info.cards.top.text:GetText(), name)
		eq(info.button:GetLabel(), L["CHG_BUTTON"]:format(8))
		matches(info.cards.handbook.text:GetText(), "Welcome") matches(info.cards.handbook.text:GetText(), "Raids")
		matches(info.cards.blocks.text:GetText(), "Grumpy") matches(info.cards.blocks.text:GetText(), "Spammer")
		falsy(info.cards.blocks.text:GetText():find("Forgiven", 1, true), "an unblocked player is not blocked")
		falsy(info.cards.handbook.text:GetText():find("Declined", 1, true))
		local writer, mine = writerOf(c), nil
		mine = versions(c, writer)
		info.button:Click()
		settled(sim, c)
		local now = versions(c, writer)
		local new = {}
		for k, n in pairs(now) do if n > (mine[k] or 0) then new[#new + 1] = k end end
		table.sort(new)
		local want = {}
		for _, k in ipairs(WRITTEN) do want[#want + 1] = k end
		for _, r in ipairs(p.rows) do if r.kind == "block" then want[#want + 1] = "gblock|" .. r.id end end
		table.sort(want)
		deepEq(new, want, "what is written is what the preview said, and nothing else")
		for _, set in ipairs({ "gapp", "news", "polls" }) do eq(next(a.Store:Records(set)), nil, set .. " stays empty") end
		local S = a.Store
		eq(S:Get("handbook", "P:raids").body, LONG) eq(S:Get("handbook", "P:welcome").order, 5)
		eq(S:Get("handbook", "P:info").tpl, true, "a template stays a template")
		eq(S:Get("glogo", "logo").c, logoCode())
		eq(S:Get("gblock", "b:" .. a.Applications.FormKey("Spammer")).ac, "0123abcd")
		for _, k in ipairs(want) do
			local set, id = k:match("^([^|]+)|(.+)$")
			eq(S:Get(set, id).author, c:guid(), k .. ": the officer's name, never the one the file claims")
		end
		eq(oldFiles(c), before, "the old records and the old sync's file: the same bytes")
		eq(c.E.AzerothAccordVaultDB.guilds[a.Engine.Live.state.guild].copy.n, 8)
		-- a member sees the same, and the officers' set only an officer
		local b = sim:client(2):addon()
		sim:advanceUntil(function() return b.Store:Get("handbook", "P:raids") ~= nil and b.Store:Get("glogo", "logo") ~= nil end, 900)
		eq(b.Store:Get("handbook", "P:raids").author, c:guid())
		eq(b.Store:Get("gprofile", "profile").desc, profileFields().desc)
		for i = 1, 2 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)

	it("twice gives the same; a second officer's click writes nothing that is here; a default page that was deleted does not come back", function()
		local sim = guild{ clients = 3, officers = { 1, 2 }, seed = 52 }
		local c1, c2 = sim:client(1), sim:client(2)
		local a, b = c1:addon(), c2:addon()
		fill(c1) fill(c2)
		eq(next(a.Changeover.Run().failed), nil)
		settled(sim, c1)
		local writer = writerOf(c1)
		local first = versions(c1, writer)
		local out, why = a.Changeover.Run()
		isNil(out) eq(why, "nothing")
		eq(a.Changeover.Plan().new, 0)
		deepEq(versions(c1, writer), first, "the second run changes nothing")
		truthy(a.Changeover.Plan().copy.done, "the copy ended")
		-- the second officer, once the first one's versions are there
		sim:advanceUntil(function() return b.Changeover.Plan().new == 0 end, 1200)
		eq(b.Changeover.Plan().here, 8)
		isNil(b.Changeover.Run())
		eq(next(versions(c2, writerOf(c2))) and versions(c2, writerOf(c2))["handbook|P:welcome"], nil, "nothing written over")
		-- Create the default pages is never offered again: the deleted Rules does not come back
		for _, x in ipairs({ a, b }) do
			x.HandbookDefaults.waited = true
			falsy(x.HandbookDefaults:CanSeed())
			isNil(x.Store:Get("handbook", "P:rules"))
		end
		for i = 1, 3 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)

	it("two officers at once: the same page is one version, a page that differs is shown as two on both", function()
		local sim = guild{ clients = 2, officers = { 1, 2 }, seed = 53 }
		local c1, c2 = sim:client(1), sim:client(2)
		fill(c1)
		fill(c2, function(id, r) if id == "P:welcome" then r.body = "Be kind. Raids on Fridays." end end)
		truthy(c1:addon().Changeover.Run()) truthy(c2:addon().Changeover.Run())
		local a, b = c1:addon(), c2:addon()
		sim:advanceUntil(function()
			local s1, s2 = a.Engine.Live.state.facade:State("handbook", "P:welcome"), b.Engine.Live.state.facade:State("handbook", "P:welcome")
			return s1 and s2 and s1.others > 0 and s2.others > 0 and b.Store:Get("handbook", "P:raids") and a.Store:Get("handbook", "P:raids")
		end, 1800)
		for _, x in ipairs({ a, b }) do
			local st = x.Engine.Live.state.facade:State("handbook", "P:welcome")
			truthy(st and st.others > 0, "two versions of the page that differs")
			local same = x.Engine.Live.state.facade:State("handbook", "P:raids")
			falsy(same and same.conflict, "the same text twice is no conflict")
			eq(st.conflict, true)
		end
		eq(a.Store:Get("handbook", "P:welcome").body, b.Store:Get("handbook", "P:welcome").body, "the same view on both")
		eq(a.Store:Get("handbook", "P:raids").body, b.Store:Get("handbook", "P:raids").body)
		for i = 1, 2 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)

	it("a cut at any point goes on at the next start, with the same result", function()
		local sim = guild{ clients = 1, officers = { 1 }, seed = 54 }
		local c = sim:client(1)
		local a = c:addon()
		fill(c)
		local expect = {}
		for _, r in ipairs(a.Changeover.Plan().rows) do expect[r.set .. "|" .. r.id] = dump(r.fields) end
		local function engineView(x)
			local out = {}
			for _, r in ipairs(x.Changeover.Plan().rows) do
				local rec = x.Store:Get(r.set, r.id)
				if rec then
					local f = {}
					for k, v in pairs(rec) do if k ~= "id" and k ~= "author" and k ~= "rev" and k ~= "time" then f[k] = v end end
					out[r.set .. "|" .. r.id] = dump(f)
				end
			end
			return out
		end
		local function fresh()   -- a new engine file with the same key: the same old data are brought over again
			c:logout()
			c.saved.AzerothAccordVaultDB = nil
			c:login()
			sim:advanceUntil(function() local s = c:addon().Engine.Live.state return s.ready and s.node and s.node.writer end, 300)
			return c:addon()
		end
		local function done(x) local p = x.Changeover.Plan() return p and p.copy and p.copy.done end
		-- 1. the game stops in the middle of the click, before each of the rows in turn
		for k = 0, #a.Changeover.Plan().rows - 1 do
			if k > 0 then a = fresh() end
			local Store, n = a.Store, 0
			local Put = Store.Put
			Store.Put = function(self, ...) n = n + 1 if n > k then error("cut") end return Put(self, ...) end
			falsy(pcall(a.Changeover.Run))
			Store.Put = Put
			truthy(c.E.AzerothAccordVaultDB.guilds[a.Engine.Live.state.guild].copy.todo, k)
			c:logout() c:login()
			sim:advanceUntil(function() return done(c:addon()) end, 300)
			deepEq(engineView(c:addon()), expect, "cut before row " .. (k + 1) .. ": it went on by itself")
			a = c:addon()
		end
		-- 2. cut while a long page is being written: nothing of it reached the file
		a = fresh()
		local F = a.Engine.Live.state.facade
		local WriteLong = F.WriteLong
		F.WriteLong = function() end
		truthy(a.Changeover.Run())
		truthy(next(F.long.handbook or {}), "the long page waits for its slices")
		F.long, F.more, F.Close = {}, {}, function() end   -- the game stops before the slices and before the logout
		F.WriteLong = WriteLong
		c:logout() c:login()
		sim:advanceUntil(function() return done(c:addon()) end, 300)
		deepEq(engineView(c:addon()), expect, "the long page came after all, and the rest is the same")
		isNil(c.E.AzerothAccordVaultDB.guilds[a.Engine.Live.state.guild].copy.todo)
		eq(#c.Mock.errors, 0)
	end)

	it("false records added by hand: what is brought over carries the officer's name, never the author the file claims", function()
		local sim = guild{ clients = 3, master = 3, officers = { 1 }, seed = 55 }
		local c, m = sim:client(1), sim:client(2)
		local a = c:addon()
		-- the file claims that the Guild Master wrote the profile and a member a page; neither did
		fill(c, function(id, r)
			if id == "profile" then r.author = sim:client(3):guid() end
			if id == "P:welcome" then r.author = m:guid() r.title = "Forged" end
		end)
		local p = a.Changeover.Plan()
		local texts = a.ChangeoverView.Texts(p)
		local all = table.concat({ texts.status, texts.handbook[2], texts.guild[2], texts.blocks[2] }, "\n")
		for _, who in ipairs({ m.name, sim:client(3).name, OTHER, GM_FAKE }) do falsy(all:find(who, 1, true), who .. " is not named by the preview") end
		truthy(a.Changeover.Run())
		settled(sim, c)
		for i = 1, 3 do
			local x = sim:client(i):addon()
			sim:advanceUntil(function() return x.Store:Get("handbook", "P:welcome") and x.Store:Get("gprofile", "profile") end, 900)
			eq(x.Store:Get("handbook", "P:welcome").author, c:guid(), i)
			eq(x.Store:Get("gprofile", "profile").author, c:guid(), i)
			eq(x.Store:Get("handbook", "P:welcome").title, "Forged", "the text is what the officer looked at and brought over")
		end
		for i = 1, 3 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)

	it("who is no officer cannot do it, and nobody counts what they write", function()
		local sim = guild{ clients = 2, officers = { 1 }, seed = 56 }
		local m = sim:client(2)
		local b = m:addon()
		fill(m)
		falsy(b.ChangeoverView.Visible())
		for _, p in ipairs(b.Shell.views.settings.pages()) do ne(p.id, "changeover") end
		eq(b.Changeover.Plan().why, "officer")
		local out, why = b.Changeover.Run()
		isNil(out) eq(why, "officer")
		-- written by hand all the same: refused here, and never shown by an officer
		local rec, bad = b.Store:Put("gprofile", "profile", profileFields())
		isNil(rec) eq(bad, "authority")
		local node = b.Engine.Live.state.node
		node:Write("gblock", "b:x", { who = "x" }, false)
		node:SignNow()
		sim:advance(600)
		isNil(sim:client(1):addon().Store:Get("gblock", "b:x"))
		isNil(sim:client(1):addon().Store:Get("gprofile", "profile"))
		for i = 1, 2 do eq(#sim:client(i).Mock.errors, 0, i) end
	end)
end)

describe("what this computer remembers of the old data (§11.4)", function()
	it("put back once, when the new engine first opens the guild, and only those: a like can be given again, a draft is still there", function()
		local sim = guild{ clients = 1, officers = { 1 }, seed = 57 }
		local c = sim:client(1)
		local a = c:addon()
		local key = a.Engine.Live.state.guild
		truthy(c.E.AzerothAccordVaultDB.guilds[key].forgot, "the first opening put them back already")
		local function memories()
			local data = oldData(c)
			data.likes = { given = { acc1 = 100 }, queue = { { to = "x" } } }
			data.bulletin = { kudosOut = { k = 1 }, kudos = { got = { e = "thanks" } }, voted = { ["Q:1"] = { o = 1 } }, pending = { ["Q:2"] = {} },
				dropped = { ["Q:3"] = "x" }, pollsTold = { a = true }, read = { ["N:1"] = 1 }, notified = { ["N:1"] = true }, since = 5, motdHere = { m = 1 } }
			data.handbook = { read = { ["P:welcome"] = 4 }, draft = { id = "P:welcome", base = 4, title = "Welcome", body = "my text" },
				revs = { ["P:welcome"] = { { no = 1, rev = 3, author = OTHER, time = 1, title = "W", body = "old", order = 5, lost = true, open = true } } } }
			data.bank = { seen = { r1 = "done" }, history = { h = 1 } }
			data.econ = { auc = { told = { x = true } }, goalSeen = { g = 1 }, hidden = { [OTHER] = true }, next = 7, aucNext = 3 }
			data.salts = { s = "salt" }
			data.notify = { list = { { id = 1 } }, n = 1, seen = { polls = { init = true, ["Q:1"] = true }, buildkit = { b = 2 }, update = { ["key#X"] = true } } }
			data.store = data.store or {}
			data.store.left = { [OTHER] = 9 }
		end
		memories()
		local store = dump(oldData(c).store)
		c.E.AzerothAccordVaultDB.guilds[key].forgot = nil   -- as if this computer opened the guild on the new engine for the first time
		c:logout() c:login()
		sim:advance(5)
		local d = oldData(c)
		eq(next(d.likes.given), nil) eq(next(d.likes.queue), nil)
		eq(next(d.bulletin.kudosOut), nil) eq(d.bulletin.kudos.got.e, "thanks", "the kudos received stay")
		for _, k in ipairs({ "voted", "pending", "dropped", "pollsTold", "read", "notified" }) do eq(next(d.bulletin[k]), nil, k) end
		eq(d.bulletin.since, 5) eq(d.bulletin.motdHere.m, 1)
		eq(next(d.handbook.read), nil)
		eq(d.handbook.draft.body, "my text", "the text of the draft stays") eq(d.handbook.draft.base, 0)
		eq(d.handbook.revs["P:welcome"][1].body, "old", "the past versions stay") isNil(d.handbook.revs["P:welcome"][1].open, "an old conflict is not told")
		truthy(d.handbook.revs["P:welcome"][1].lost)
		eq(next(d.bank.seen or {}), nil) eq(d.bank.history.h, 1)
		eq(next(d.econ.auc or {}), nil) eq(next(d.econ.goalSeen or {}), nil) eq(d.econ.hidden[OTHER], true, "the players hidden on the board stay") eq(d.econ.next, 7)
		eq(d.salts.s, "salt", "the salts stay")
		isNil(d.notify.seen.polls["Q:1"]) eq(next(d.notify.seen.buildkit), nil) eq(d.notify.seen.update["key#X"], true) eq(#d.notify.list, 1)
		eq(dump(d.store), store, "never the old records, nor who left")
		local Draft = a.Handbook.Draft and c:addon().Handbook:Draft("P:welcome")
		eq(Draft and Draft.body, "my text")
		-- once: the next start leaves them alone
		memories()
		c:logout() c:login()
		sim:advance(5)
		eq(oldData(c).likes.given.acc1, 100, "only once for each guild")
		eq(#c.Mock.errors, 0)
	end)
end)

describe("with the engine off", function()
	before_boot(function(M) M.guild.Set{ name = "Accord", myRank = 1, officerRanks = 1, members = {} } end)
	it("nothing of this runs, shows or writes: no page, no preview, no copy, no memory put back", function()
		if Mock.engine then return end
		local a = AzerothAccord
		local key = a.GuildKey:Current()
		local data = a.GuildKey:Data()
		data.likes = { given = { acc1 = 100 }, queue = {} }
		isNil(a.Changeover.Plan()) eq(a.Changeover.Why(), "off")
		local out, why = a.Changeover.Run()
		isNil(out) eq(why, "off")
		falsy(a.Changeover.Forget()) falsy(a.Changeover.Resume()) falsy(a.Changeover.Settle())
		falsy(a.ChangeoverView.Visible())
		for _, p in ipairs(a.Shell.views.settings.pages()) do ne(p.id, "changeover") end
		Mock.Advance(60)
		isNil(AzerothAccordVaultDB)
		eq(AzerothAccordDB.guilds[key].likes.given.acc1, 100)
		eq(#Mock.errors, 0)
	end)
end)
