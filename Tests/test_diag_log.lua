-- The diagnostics that stay on disk (Core/DiagLog.lua, 2026-12-07): a table of their own in the SavedVariables, a sample
-- of the counters every five minutes, the full report on request, and a garbage collection that is measured.
local function A() return AzerothAccord end
local function Log() return AzerothAccord.DiagLog end

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = "Player-1-0000A001", rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bobsecret", guid = "Player-1-0000B002", rank = 3, online = true, class = "MAGE", level = 60 },
	} }
end

-- Every string in a table, at any depth.
local function strings(t, out)
	out = out or {}
	for k, v in pairs(t) do
		if type(k) == "string" then out[#out + 1] = k end
		if type(v) == "string" then out[#out + 1] = v elseif type(v) == "table" then strings(v, out) end
	end
	return out
end

describe("the diagnostics on disk", function()
	before_boot(guild)

	it("keeps a sample of numbers in a table of its own", function()
		Mock.Advance(60)
		A().Roster:Members()
		local s = Log().Sample("tick")
		eq(type(AzerothAccordDiagDB), "table", "its own saved table")
		eq(AzerothAccordDiagDB.samples[#AzerothAccordDiagDB.samples], s)
		eq(s.note, "tick")
		for _, field in ipairs({ "t", "up", "luaKB", "slow", "verySlow", "unfinished", "queued", "sent", "sentGuild", "sentWhisper",
			"overflow", "regions", "rosterBuilds", "rosterMembers" }) do   -- the counters of M25's sync (pushes, pushRepeats) went with it (M31.5)
			eq(type(s[field]), "number", field)
		end
		eq(type(s.byTime), "table")
		eq(type(s.byMemory), "table")
		eq(AzerothAccordDB.samples, nil, "nothing of it in the guild's data")
	end)

	it("does not ask the game for Accord's memory on the periodic sample (M25.1)", function()
		local asked = 0
		local real = UpdateAddOnMemoryUsage
		UpdateAddOnMemoryUsage = function(...) asked = asked + 1 return real(...) end
		local s = Log().Sample("tick")
		eq(asked, 0, "reading it froze the game every five minutes")
		isNil(s.addonKB)
		Log().SaveReport()
		truthy(asked > 0, "asked for by hand")
		eq(type(AzerothAccordDiagDB.samples[#AzerothAccordDiagDB.samples].addonKB), "number")
		UpdateAddOnMemoryUsage = real
	end)

	it("holds no name: numbers and the labels of the meter only", function()
		Mock.Advance(60)
		A().Roster:Members()
		Log().Sample("tick")
		Log().SaveReport()
		for _, text in ipairs(strings(AzerothAccordDiagDB)) do
			truthy(not text:find("Bobsecret", 1, true), "a member's name in the saved diagnostics: " .. text:sub(1, 80))
			truthy(not text:find("Player-1-0000B002", 1, true), "a GUID in the saved diagnostics")
		end
	end)

	it("keeps the newest samples and reports only", function()
		local L = Log()
		L.SAMPLES, L.REPORTS = 5, 2
		for i = 1, 9 do L.Sample("n" .. i) end
		eq(#AzerothAccordDiagDB.samples, 5)
		eq(AzerothAccordDiagDB.samples[1].note, "n5")
		eq(AzerothAccordDiagDB.samples[5].note, "n9")
		for _ = 1, 4 do L.SaveReport() end
		eq(#AzerothAccordDiagDB.reports, 2)
	end)

	it("saves the whole report, where /accord debug cuts it", function()
		local Diag = A().Diagnostics
		Diag.MAX_CHARS = 200
		truthy(Diag.Report():find("report cut at 200", 1, true))
		Mock.ClearOutput()
		Mock.Slash("/accord debug save")
		local kept = AzerothAccordDiagDB.reports[#AzerothAccordDiagDB.reports]
		truthy(kept.chars > 2000, "the whole text: " .. kept.chars)
		eq(#kept.text, kept.chars)
		truthy(not kept.text:find("report cut", 1, true))
		truthy(kept.text:find("== Diagnostics on disk ==", 1, true), "with its own section")
		truthy(table.concat(Mock.PlainOutput(), " "):find("full report kept", 1, true))
		eq(AzerothAccordDiagDB.samples[#AzerothAccordDiagDB.samples].note, "report")
	end)

	it("collects the garbage on request and says what came back", function()
		Mock.ClearOutput()
		local junk = {}
		for i = 1, 20000 do junk[i] = { i } end
		junk = nil
		local r = Log().Collect()
		truthy(r.luaBefore > r.luaAfter, "memory came back")
		eq(AzerothAccordDiagDB.samples[#AzerothAccordDiagDB.samples].note, "gc")
		eq(type(AzerothAccordDiagDB.samples[#AzerothAccordDiagDB.samples].gcLuaBeforeKB), "number")
		Mock.Slash("/accord debug gc")
		truthy(table.concat(Mock.PlainOutput(), " "):find("garbage collected", 1, true))
	end)

	it("takes a sample every EVERY seconds once started, and one at logout", function()
		local L = Log()
		Mock.Advance(60)
		local before = #L.DB().samples
		L.AUTO = true
		eq(L.Start(), true)
		eq(L.Start(), false, "one ticker")
		Mock.Advance(L.EVERY * 3 + 1)
		eq(#L.DB().samples, before + 3)
		Mock.Fire("PLAYER_LOGOUT")
		eq(L.DB().samples[#L.DB().samples].note, "logout")
	end)

	it("is still there after a /reload", function()
		Log().Sample("before")
		Mock.Reload()
		local samples = AzerothAccordDiagDB.samples
		truthy(#samples >= 1)
		local found = false
		for _, s in ipairs(samples) do if s.note == "before" then found = true end end
		truthy(found, "the sample taken before the reload")
	end)

	it("repairs a saved table that is not what it should be", function()
		AzerothAccordDiagDB = "broken"
		eq(type(Log().DB().samples), "table")
		AzerothAccordDiagDB = { samples = 3, reports = "x" }
		Log().Sample("x")
		eq(#AzerothAccordDiagDB.samples, 1)
	end)
end)

describe("the memory each measured call allocates", function()
	before_boot(guild)

	it("counts what an outermost call allocated, and lists the hungriest", function()
		local Perf, Bus = A().Perf, AzerothAccord.Bus
		Mock.Advance(60)
		Perf.Reset()
		collectgarbage("stop")
		local keep = {}
		Bus:On("ALLOC_TEST", function() for i = 1, 5000 do keep[#keep + 1] = { i, i } end end)
		Bus:On("LEAN_TEST", function() end)
		Bus:Emit("ALLOC_TEST")
		Bus:Emit("LEAN_TEST")
		collectgarbage("restart")
		local top = Perf.Top(3, "alloc")
		eq(top[1].label, "bus ALLOC_TEST")
		truthy(top[1].alloc > 100, "KB allocated: " .. top[1].alloc)
		local text = table.concat(Perf.DebugLines(), "\n")
		truthy(text:find("memory allocated while each ran", 1, true), text)
		truthy(text:find("    bus ALLOC_TEST: %d+ KB in 1 call"), text)
		local totals = Perf.Totals()
		eq(totals.entries >= 2, true)
		eq(type(totals.seconds), "number")
	end)
end)
