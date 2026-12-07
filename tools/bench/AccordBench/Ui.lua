-- AccordBench: the slash command and the frame that drives the run (the only file that talks to the client's UI).
-- /accordbench [n]      n verifications (default 50), in slices so that the client never stops the script
-- /accordbench single   one verification in one piece: how long a handler would be busy if it verified inline
-- /accordbench budget n ms of work per slice (default 20)
-- /accordbench stop | last | help
-- The result is printed and also kept in the saved variable AccordBenchDB (WTF\Account\<name>\SavedVariables\AccordBench.lua).
local ADDON, ns = ...
local Bench, Ed, Sha, Vectors = ns.Bench, ns.Ed25519, ns.Sha, ns.Vectors

local function say(text) print("|cff66ccffAccordBench|r " .. tostring(text)) end

local function pickClock()
	if type(debugprofilestop) == "function" then return debugprofilestop, "debugprofilestop" end
	if type(GetTimePreciseSec) == "function" then return function() return GetTimePreciseSec() * 1000 end, "GetTimePreciseSec" end
	if type(os) == "table" and type(os.clock) == "function" then return function() return os.clock() * 1000 end, "os.clock" end
	return function() return GetTime() * 1000 end, "GetTime"
end

local state = { budget = 20, runner = nil, frame = nil }

local function save(runner, clockName)
	AccordBenchDB = AccordBenchDB or {}
	local r = runner.result
	local entry = { when = date and date("%Y-%m-%d %H:%M:%S") or "?", clock = clockName, error = runner.error and tostring(runner.error) or nil }
	if r and not runner.error then
		entry.count, entry.budget, entry.bad = r.count, r.budget, r.bad and table.concat(r.bad, "; ") or nil
		if r.ed then
			entry.verifyMedianMs, entry.verifyMeanMs, entry.verifyMinMs, entry.verifyMaxMs = r.ed.median, r.ed.mean, r.ed.min, r.ed.max
			entry.coldMs, entry.sha256Ms, entry.sha512Ms = r.cold, r.sha256.median, r.sha512.median
			entry.stages, entry.longestSliceMs, entry.loopsPerMs, entry.under5ms = r.stages, r.longestSlice, r.loopsPerMs, r.verdict
		end
	end
	entry.lines = Bench.report(runner, { clockName = clockName })
	AccordBenchDB.runs = AccordBenchDB.runs or {}
	table.insert(AccordBenchDB.runs, 1, entry)
	while #AccordBenchDB.runs > 10 do table.remove(AccordBenchDB.runs) end
	return entry
end

local function finish(runner, clockName)
	state.runner = nil
	if state.frame then state.frame:SetScript("OnUpdate", nil) end
	local entry = save(runner, clockName)
	for _, line in ipairs(entry.lines) do say(line) end
end

local function start(count)
	if state.runner then say("a run is already going: /accordbench stop") return end
	local clock, clockName = pickClock()
	local runner = Bench.new({ clock = clock, budget = state.budget, count = count })
	state.runner = runner
	if not state.frame then state.frame = CreateFrame("Frame") end
	local steps = 0
	say(format("starting %d verifications in slices of %s ms, one slice per frame. Do not log out until it says RESULT.", count, tostring(state.budget)))
	state.frame:SetScript("OnUpdate", function()
		steps = steps + 1
		if runner:step() then finish(runner, clockName) end
	end)
end

local function single()
	local clock, clockName = pickClock()
	local v
	for _, candidate in ipairs(Vectors) do
		if #candidate.msg == 400 then v = candidate end   -- the 200-byte manifest (two hex digits a byte)
	end
	local function unhex(h) return (h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end)) end
	local sig, msg, pk = unhex(v.sig), unhex(v.msg), unhex(v.pk)
	Ed.warm()
	say("one verification, no slicing. If the client stops the script, that is the answer.")
	local t0 = clock()
	local ok, why = Ed.verify(sig, msg, pk)
	local took = clock() - t0
	say(format("single verification in one piece: %.2f ms (%s, clock %s).", took, ok and "valid" or ("WRONG: " .. tostring(why)), clockName))
end

SLASH_ACCORDBENCH1 = "/accordbench"
SlashCmdList["ACCORDBENCH"] = function(text)
	local word, rest = (text or ""):match("^%s*(%S*)%s*(.-)%s*$")
	word = word:lower()
	if word == "" or word == "run" or tonumber(word) then
		start(math.max(5, math.min(2000, tonumber(word) or tonumber(rest) or 50)))
	elseif word == "single" then single()
	elseif word == "budget" then
		local n = tonumber(rest)
		if n and n >= 1 and n <= 200 then state.budget = n say("slices of up to " .. n .. " ms") else say("budget <ms>, 1 to 200") end
	elseif word == "stop" then
		if state.runner then state.runner = nil if state.frame then state.frame:SetScript("OnUpdate", nil) end say("stopped") else say("nothing is running") end
	elseif word == "last" then
		local last = AccordBenchDB and AccordBenchDB.runs and AccordBenchDB.runs[1]
		if not last then say("no result saved yet") else for _, line in ipairs(last.lines) do say(line) end end
	else
		say("/accordbench [n] | single | budget <ms> | stop | last   (n verifications, default 50)")
	end
end

say("loaded (" .. tostring(Sha.bitSource) .. " bit operations, generated field code: " .. tostring(Ed.generated) .. "). /accordbench to measure.")
