-- AccordBench: the measurement itself (no frames, no slash commands: Ui.lua wires those). Everything that touches the
-- client is passed in (the clock, the printer), so the same code runs in the offline tests and in the game.
--
-- The run is one coroutine. Work is cut into slices: the coroutine yields whenever the slice has used `budget`
-- milliseconds, and the driver (a frame's OnUpdate, or a loop in a test) resumes it on the next frame. The time of a
-- verification is the sum of the time spent working: the pauses between two slices are never counted.
local _, ns = ...
ns = ns or {}
local Bench = {}
ns.Bench = Bench

local Sha, Ed, Vectors = ns.Sha, ns.Ed25519, ns.Vectors
local format, rep, char, sub = string.format, string.rep, string.char, string.sub
local sort, concat = table.sort, table.concat

local THRESHOLD_MS = 5          -- SPEC-28 §10: under 5 ms per verification, or the signatures are dropped

local function unhex(h) return (h:gsub("%x%x", function(x) return char(tonumber(x, 16)) end)) end

local function stats(list)
	local n = #list
	if n == 0 then return { n = 0, min = 0, max = 0, mean = 0, median = 0 } end
	local copy, sum = {}, 0
	for i = 1, n do copy[i] = list[i] sum = sum + list[i] end
	sort(copy)
	local median = (n % 2 == 1) and copy[(n + 1) / 2] or (copy[n / 2] + copy[n / 2 + 1]) / 2
	return { n = n, min = copy[1], max = copy[n], mean = sum / n, median = median }
end
Bench.stats = stats

local STAGES = { "decode", "hash", "tableA", "tableB", "ladder", "encode" }
local KNOWN = {
	sha256_abc = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
	sha512_abc = "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f",
	sha256_a2048 = "b2a3a502fdfc34f4e3edfa94b7f3109cd972d87a4fec63ab21a6673379ccf7ad",
}

-- opts: clock (a function: milliseconds), budget (ms of work per slice), count (verifications), shaReps, yield (a
-- function, default coroutine.yield). Returns a runner: runner:step() resumes one slice and returns true when the run
-- is over; runner.result holds the numbers, runner.error a message when the run failed.
function Bench.new(opts)
	local clock = assert(opts.clock, "a clock is needed")
	local budget = opts.budget or 20
	local count = opts.count or 50
	local shaReps = opts.shaReps or 10
	local runner = { longest = 0, slices = 0, done = false, sliceStart = 0 }
	local yield = opts.yield or coroutine.yield

	local function checkpoint()
		if clock() - runner.sliceStart >= budget then yield() end
	end

	-- the timed pieces
	local curStage, mark, opStage = "pre", 0, {}
	local function hook(stage)
		local now = clock()
		opStage[curStage] = (opStage[curStage] or 0) + (now - mark)
		if stage ~= "done" and now - runner.sliceStart >= budget then
			yield()
			now = clock()
		end
		mark, curStage = now, stage
	end
	local function timedVerify(v)
		opStage = {}
		curStage, mark = "pre", clock()
		local ok, why = Ed.verify(v.sigBytes, v.msgBytes, v.pkBytes, hook)
		local total = 0
		for _, ms in pairs(opStage) do total = total + ms end
		return ok, why, total, opStage
	end

	local function body()
		local result = { threshold = THRESHOLD_MS, budget = budget, count = count, generated = Ed.generated, bit = Sha.bitSource }
		runner.result = result
		local vectors = {}
		for i, v in ipairs(Vectors) do
			vectors[i] = { name = v.name, pkBytes = unhex(v.pk), msgBytes = unhex(v.msg), sigBytes = unhex(v.sig) }
		end
		local manifest
		for _, v in ipairs(vectors) do if #v.msgBytes == 200 then manifest = v end end
		assert(manifest, "the 200-byte vector is missing")

		-- 0. the clock: its resolution, and a loop of plain arithmetic to compare machines
		local step, last = nil, clock()
		for _ = 1, 3000 do
			local now = clock()
			if now > last and (not step or now - last < step) then step = now - last end
			last = now
		end
		result.resolution = step
		local loops, spent = 0, 0
		local x = 1
		for _ = 1, 20 do
			local t0 = clock()
			for i = 1, 100000 do x = x * 1.0000001 + i % 7 end
			spent = spent + (clock() - t0)
			loops = loops + 100000
			checkpoint()
		end
		result.loopsPerMs = loops / spent

		-- 1. the first verification ever builds the table of the base point
		local ok, why, total, stages = timedVerify(manifest)
		result.coldOk, result.cold, result.coldStages = ok, total, stages
		checkpoint()

		-- 2. correctness first: a wrong answer makes every number below meaningless
		local bad = {}
		for _, v in ipairs(vectors) do
			local good = Ed.verify(v.sigBytes, v.msgBytes, v.pkBytes)
			if good ~= true then bad[#bad + 1] = v.name .. " (valid signature rejected)" end
			checkpoint()
			local tampered = Ed.verify(v.sigBytes, v.msgBytes .. "x", v.pkBytes)
			if tampered then bad[#bad + 1] = v.name .. " (changed message accepted)" end
			checkpoint()
			local s = v.sigBytes
			local flipped = sub(s, 1, 40) .. char((s:byte(41) + 1) % 256) .. sub(s, 42)
			if Ed.verify(flipped, v.msgBytes, v.pkBytes) then bad[#bad + 1] = v.name .. " (changed signature accepted)" end
			checkpoint()
		end
		local s256a = Sha.hex(Sha.sha256("abc")) == KNOWN.sha256_abc
		local s512a = Sha.hex(Sha.sha512("abc")) == KNOWN.sha512_abc
		if not s256a then bad[#bad + 1] = "SHA-256 of abc" end
		if not s512a then bad[#bad + 1] = "SHA-512 of abc" end
		local data = rep("a", 2048)
		local s256 = Sha.hex(Sha.sha256(data))
		if s256 ~= KNOWN.sha256_a2048 then bad[#bad + 1] = "SHA-256 of 2048 bytes" end
		result.bad = bad
		if #bad > 0 then return end

		-- 3. SHA-256 of 2 KB (the fingerprint of SPEC-28 SYN-10 covers records of one author in one set) and SHA-512 of
		-- the 264 bytes a signature check hashes (R, the key and a 200-byte message)
		local t256, t512 = {}, {}
		local hashed = rep("b", 264)
		for _ = 1, shaReps do
			local t0 = clock()
			Sha.sha256(data)
			t256[#t256 + 1] = clock() - t0
			checkpoint()
			t0 = clock()
			Sha.sha512(hashed)
			t512[#t512 + 1] = clock() - t0
			checkpoint()
		end
		result.sha256, result.sha512 = stats(t256), stats(t512)

		-- 4. the verifications, one signed manifest of 200 bytes each time
		local totals, sum = {}, {}
		for _, name in ipairs(STAGES) do sum[name] = 0 end
		for _ = 1, count do
			local good, reason, total, st = timedVerify(manifest)
			if good ~= true then bad[#bad + 1] = "verification failed in the timed loop: " .. tostring(reason) return end
			totals[#totals + 1] = total
			for _, name in ipairs(STAGES) do sum[name] = sum[name] + (st[name] or 0) end
			checkpoint()
		end
		result.ed = stats(totals)
		result.stages = {}
		for _, name in ipairs(STAGES) do result.stages[name] = sum[name] / count end
		result.verdict = result.ed.median < THRESHOLD_MS
	end

	runner.co = coroutine.create(body)
	function runner:step()
		if self.done then return true end
		self.sliceStart = clock()
		local ok, err = coroutine.resume(self.co)
		local took = clock() - self.sliceStart
		if took > self.longest then self.longest = took end
		self.slices = self.slices + 1
		if not ok then
			self.error, self.done = err, true
		elseif coroutine.status(self.co) == "dead" then
			self.done = true
			if self.result then
				self.result.longestSlice, self.result.slices = self.longest, self.slices
			end
		end
		return self.done
	end
	return runner
end

local function ms(v) return format("%.3f", v) end
local function ms1(v) return format("%.2f", v) end

-- The lines to print for a finished (or failed) run.
function Bench.report(runner, info)
	local lines = {}
	local function add(s) lines[#lines + 1] = s end
	info = info or {}
	if runner.error then
		add("the run stopped with an error: " .. tostring(runner.error))
		return lines
	end
	local r = runner.result
	if r.bad and #r.bad > 0 then
		add("WRONG ANSWERS, no timing is worth reading: " .. concat(r.bad, "; "))
		return lines
	end
	add(format("%d verifications of a signed manifest of 200 bytes, one key, slices of up to %s ms:", r.count, tostring(r.budget)))
	add(format("  Ed25519 verify: median %s ms, mean %s, min %s, max %s", ms1(r.ed.median), ms1(r.ed.mean), ms1(r.ed.min), ms1(r.ed.max)))
	local parts = {}
	for _, name in ipairs({ "decode", "hash", "tableA", "ladder", "encode" }) do parts[#parts + 1] = name .. " " .. ms1(r.stages[name]) end
	add("  where the time goes (mean ms): " .. concat(parts, ", "))
	add(format("  first verification, which also builds the table of the base point: %s ms", ms1(r.cold)))
	add(format("  SHA-256 of 2048 bytes: median %s ms (min %s, max %s); SHA-512 of 264 bytes: median %s ms",
		ms1(r.sha256.median), ms1(r.sha256.min), ms1(r.sha256.max), ms1(r.sha512.median)))
	add(format("  longest uninterrupted slice: %s ms (%d slices)", ms1(r.longestSlice or 0), r.slices or 0))
	add(format("  clock: %s, smallest step %s ms; arithmetic loop: %s iterations per ms; hash bit operations: %s; generated field code: %s",
		tostring(info.clockName or "?"), r.resolution and format("%.4f", r.resolution) or "?", format("%.0f", r.loopsPerMs), tostring(r.bit), tostring(r.generated)))
	if r.verdict then
		add(format("RESULT: UNDER the limit of %d ms (median %s ms).", r.threshold, ms1(r.ed.median)))
	else
		add(format("RESULT: OVER the limit of %d ms (median %s ms, %.1f times the limit).", r.threshold, ms1(r.ed.median), r.ed.median / r.threshold))
	end
	return lines
end
