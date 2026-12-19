-- Both engines side by side, the comparison and its daily report (M31.3, SPEC-29 §11.5; Data/SideBySide.lua): every difference has its name, and
-- the report has no name and no id. The mode itself is in Tests/test_engine_side.lua.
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

describe("side by side, the report", function()
	it("each difference has its name", function()
		local sim = guild(3, { 1 }, function(i) return i < 3 and "side" or nil end, { accounts = false })
		running(sim, 1, 2)
		local a, b, plain = sim:client(1), sim:client(2), sim:client(3)
		contacts(a, 1) contacts(b, 2) contacts(plain, 3)
		sim:advance(60)
		local c = compare(sim, a)
		truthy(c.way >= 1, "the third one's is young") eq(c.diff, 0)
		a:addon().SideBySide.WINDOW = 300                         -- shorter than in the game: the test waits less
		sim:advance(1500)                                        -- a comparison by itself too, and everybody's beacons
		local last = compare(sim, a)
		local theirs = {}                                         -- whatever else that client wrote by itself counts too
		for set, records in pairs(sets(a)) do for _, rec in pairs(records) do if rec.author == plain:guid() then theirs[#theirs + 1] = set end end end
		table.sort(theirs)
		eq(last.noengine, #theirs, "the third player has no new engine: " .. table.concat(theirs, " ")) eq(last.diff, 0, debugText(a)) truthy(last.same >= 2)
		local S, Store, t = side(a), a:addon().Store, a.E.GetServerTime()
		local old = sets(a).contacts
		-- other content, by hand in today's table
		old[b:guid()].battleTag = "X#changed"
		last = compare(sim, a)
		eq(last.diff, 1) eq(last.kinds.content, 1) eq(S.list[1].fields[1], "battleTag")
		-- only in the new one
		local held = old[b:guid()]
		old[b:guid()] = nil
		last = compare(sim, a)
		eq(last.kinds.new, 1) eq(last.whys["the old sync is behind"], 1)
		a:addon().Sync.LEVELS = true                              -- in the game its page has to be opened first
		eq(compare(sim, a).page, 1)
		local note = { id = "b:x", author = b:guid(), rev = 1, time = t - 1400, who = "X" }
		eq((S.Classify("gblock", "b:x", nil, note, function() return math.huge end)), "diff", "the officers' data wait for no page")
		a:addon().Sync.LEVELS = false
		held.battleTag = "X#2"
		old[b:guid()] = held
		-- only in the old one
		old[a:guid() .. "x"] = { id = a:guid() .. "x", author = b:guid(), rev = 1, time = t - 1400, account = "T" }
		last = compare(sim, a)
		eq(last.diff, 1) eq(last.kinds.old, 1) eq(last.whys["the new engine is behind"], 1)
		-- the author was away since
		old[a:guid() .. "x"].time = t - 310
		eq(compare(sim, a).away, 1)
		old[a:guid() .. "x"] = nil
		-- the same content by another author
		old[b:guid()].author = a:guid()
		last = compare(sim, a)
		eq(last.kinds.author, 1)
		old[b:guid()].author = b:guid()
		-- deleted on one side and not there on the other is the same
		old["gone"] = { id = "gone", author = a:guid(), rev = 2, time = t - 5000, del = true }
		eq(compare(sim, a).diff, 0)
		eq(Store:Get("contacts", a:guid()).battleTag, "X#1")
	end)

	it("the report and the saved days have no name, no GUID, no id, no key and no content; the own screen has the id", function()
		local sim = guild(2, { 1 }, both, { accounts = false })
		running(sim, 1, 2)
		local a, b = sim:client(1), sim:client(2)
		contacts(a, 1) contacts(b, 2)
		a:addon().SideBySide.WINDOW = 300
		sim:advance(1500)
		sets(a).contacts[b:guid()].battleTag = "X#secret"
		a.Mock.ClearOutput()
		a:slash("/accord measure side")
		sim:advance(20)
		local shown = table.concat(a:output(), "\n")
		contains(shown, "contacts " .. b:guid()) contains(shown, "battleTag") falsy(shown:find("secret", 1, true), "not even there the content")
		local db = a.E.AzerothAccordVaultDB
		for _, text in ipairs({ debugText(a), dump(db.side.days), a:addon().Diagnostics.Report() }) do
			for _, word in ipairs({ a:guid(), b:guid(), "X#", state(a).keys:Get().writer, state(b).keys:Get().writer }) do falsy(text:find(word, 1, true), word) end
		end
		falsy(debugText(a):find(b.name, 1, true))
		contains(debugText(a), "contacts 1") contains(debugText(a), "day 1 of 7")
		contains(a:addon().Diagnostics.Report(), "== Side by side ==")
		contains(a:addon().Diagnostics.Report(), "== New sync engine ==")
		local r = db.side.days[#db.side.days]
		truthy(r.kb > 0) truthy(r.wait > 0)
	end)

	it("one row a day, the days with a comparison count, old ones go", function()
		local sim = guild(2, { 1 }, both, { accounts = false })
		running(sim, 1, 2)
		local a = sim:client(1)
		compare(sim, a)
		local days = side(a).DB(true).days
		eq(#days, 1)
		days[1].day = days[1].day - 1
		table.insert(days, 1, { day = days[1].day - 30, n = 3, most = 0, again = 0, late = 0, refused = 0, worst = 0, tool = 0, kb = 0, wait = 0 })
		a.Mock.ClearOutput()
		compare(sim, a) compare(sim, a)
		eq(#days, 2) eq(days[2].n, 2)
		eq(side(a).DayText(), "day 2 of 7")
		local _, lines = table.concat(a:output(), "\n"):gsub("side by side, day", "")
		eq(lines, 1, "one line in the chat for a day")
	end)
end)
