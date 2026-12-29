-- The three background readings as jobs of the executor (M38.4; SPEC-28 §8, SYN-51 and SYN-53): Played with, the social
-- index and the profession route. Cut under the time cap with the result of one go; in an instance too, never in a
-- fight; whatever Executor:Run answers, the module is free again; a change of guild drops a reading; an error is told
-- once; no timer of the client is needed.
local function A() return AzerothAccord end
local function E() return AzerothAccord.Executor end
local function P() return AzerothAccord.Partners end
local function So() return AzerothAccord.Social end
local function RT() return AzerothAccord.ProfRoute end

local TAILORING = 197
local R1, R2, R3, R4 = 990001, 990002, 990003, 990004
local CLOTH, BOLT, DYE, SILK = 991001, 991002, 991003, 991004
local ME = "Player-1-0000A001"
local MATES = 150

local function mate(i) return ("Player-1-%08X"):format(0x5000 + i) end

local function setup(M)
	M.features = { personal = true, econ = true, professions = true }
	M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
	local members = { { name = "Aria", rank = 3, guid = ME, class = "PALADIN", level = 60, online = true } }
	for i = 1, MATES do members[#members + 1] = { name = "Mate" .. i, rank = 3, guid = mate(i), class = "MAGE", level = 60 } end
	M.guild.Set{ name = "Accord", myRank = 3, members = members }
	M.tradeskill.skillLines = true
	M.tradeskill.AddAllRecipeIDs()
	M.tradeskill.own = { { name = "Tailoring", skillLine = TAILORING, rank = 1, maxRank = 300,
		recipes = { R1, R2, R3, R4 }, levels = { [R1] = 1, [R2] = 70, [R3] = 140, [R4] = 220 } } }
	M.tradeskill.thresholds = { [R1] = { 1, 40, 60, 80 }, [R2] = { 70, 110, 130, 150 }, [R3] = { 140, 180, 200, 230 },
		[R4] = { 220, 260, 290, 320 } }
	M.tradeskill.schematics = { [R1] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 2 }),
		[R2] = M.tradeskill.Schematic(BOLT, 1, { CLOTH, 3 }, { DYE, 1 }),
		[R3] = M.tradeskill.Schematic(BOLT, 1, { SILK, 2 }), [R4] = M.tradeskill.Schematic(BOLT, 1, { SILK, 4 }) }
	M.containers.Set(0, { { CLOTH, 20 } })
end

-- The recipes read from the window, and co-play records of this character with MATES guildmates; nothing computed yet.
local function ready()
	Mock.Advance(10)
	Mock.tradeskill.open = 1
	Mock.Fire("TRADE_SKILL_SHOW")
	Mock.Advance(3)
	Mock.tradeskill.open = nil
	Mock.Fire("TRADE_SKILL_CLOSE")
	for i = 1, MATES do
		local day = So().AddDays(A().Compat.ServerDay(), -(i % 20))
		local pair = ME < mate(i) and (ME .. ":" .. mate(i)) or (mate(i) .. ":" .. ME)
		local id = ME .. ":" .. day .. ":" .. i
		A().Store:Records("coplay")[id] = { id = id, author = ME, rev = 1, time = GetServerTime(), day = day, observer = ME,
			pairs = { [pair] = 61 } }
	end
	A().Bus:Emit("STORE_CHANGED", "coplay", "test", "remote")
	Mock.Advance(10)
	P():Reset()
	RT():Reset()
	E():Reset()
end

-- Every read of the clock costs a millisecond, so a job is cut after a couple of units. Returns the undo.
local function costly()
	local real, now = debugprofilestop, 1000
	A().Perf.GUARD = false
	debugprofilestop = function() now = now + 1 return now end
	return function()
		debugprofilestop = real
		A().Perf.GUARD = true
		A().Perf.Reset()
	end
end

local function guildChange() A().Bus:Emit("GUILD_CHANGED", A().GuildKey:Current()) end

-- `later`: handed to the executor on the next frame, never inside the caller.
local READINGS = {
	{ label = "social index", module = "Social", engine = "Build", later = true,
		ask = function() return So():Refresh(true) end,
		busy = function() return So():Computing() end,
		result = function() return So().state.result end,
		value = function(r) return { accounts = r.accounts, graph = r.graph, active = r.active, days = r.days } end,
		oneGo = function() return So():ComputeNow() end,
		drop = guildChange },
	{ label = "played with", module = "Partners", engine = "Collect", later = true,
		ask = function() return P():Refresh(true) end,
		busy = function() return P():Computing() end,
		result = function() return P().state.result end,
		value = function(r) return r.collected end,
		oneGo = function() return P():ComputeNow() end,
		drop = guildChange },
	{ label = "profession route", module = "ProfRoute", engine = "Plan",
		ask = function() return RT():Request(TAILORING) end,
		busy = function() return RT():Computing(TAILORING) end,
		result = function() return RT():Held(TAILORING) end,
		value = function(r) return { steps = r.steps, from = r.from, to = r.to, crafts = r.crafts, cost = r.cost, stop = r.stop } end,
		oneGo = function() return RT():ComputeNow(TAILORING) end,
		drop = function() RT():Reset() end },   -- a change of guild never touched a route: its drop is a reset
}

-- Frames until the reading holds a result and nothing waits.
local function settle(r)
	for _ = 1, 600 do
		if r.result() and E():Count() == 0 then break end
		Mock.Advance(0.1)
	end
end

local function works(r)
	falsy(r.busy(), "free")
	r.ask()
	settle(r)
	notNil(r.result(), "the next request works")
	falsy(r.busy())
end

for _, r in ipairs(READINGS) do
	describe("the " .. r.label .. " as a job of the executor", function()
		before_boot(setup)

		it("is cut under the time cap and ends with the result of one go", function()
			ready()
			local restore = costly()
			r.ask()
			isNil(r.result(), "not done in the call")
			truthy(r.busy())
			settle(r)
			restore()
			notNil(r.result())
			falsy(r.busy())
			truthy(E():Stats().byLabel[r.label].steps > 1, "more than one slice")
			local sliced = r.value(r.result())
			r.oneGo()
			deepEq(r.value(r.result()), sliced)
		end)

		if r.later then
			it("never ends inside the call that asked", function()
				ready()
				eq(r.ask(), "started")
				isNil(r.result())
				eq(E():Count(), 0, "not with the executor yet")
				Mock.Advance(0.2)
				notNil(r.result())
			end)

			it("never reaches the executor when a change of guild drops it first", function()
				ready()
				r.ask()
				r.drop()
				Mock.Advance(1)
				isNil(r.result())
				isNil(E():Stats().byLabel[r.label])
				works(r)
			end)
		end

		it("waits for the end of a fight", function()
			ready()
			Mock.world.inCombat = true
			r.ask()
			Mock.Advance(5)
			isNil(r.result())
			truthy(r.busy())
			Mock.world.inCombat = false
			Mock.Advance(1)
			notNil(r.result())
		end)

		it("runs in an instance", function()
			ready()
			Mock.world.inInstance, Mock.world.instanceType = true, "raid"
			local restore = costly()
			r.ask()
			settle(r)
			restore()
			Mock.world.inInstance = false
			notNil(r.result())
		end)

		it("is free again when the executor answers paused", function()
			ready()
			local paused = A().Perf.Paused
			A().Perf.Paused = function() return true end
			local first, why = r.ask()
			truthy(first == "paused" or why == "paused")
			falsy(r.busy())
			A().Perf.Paused = paused
			works(r)
		end)

		it("is free again when the queue is full", function()
			ready()
			Mock.world.inCombat = true
			local most = E().MAX
			E().MAX = 0
			local dropped = E():Stats().dropped
			r.ask()
			Mock.Advance(0.2)
			E().MAX = most
			truthy(E():Stats().dropped > dropped, "the executor did not take it")
			falsy(r.busy())
			Mock.world.inCombat = false
			works(r)
		end)

		it("is free again when a waiting job is dropped later", function()
			ready()
			Mock.world.inCombat = true
			r.ask()
			Mock.Advance(0.2)
			truthy(r.busy())
			E():Clear()
			falsy(r.busy())
			Mock.world.inCombat = false
			works(r)
		end)

		it("takes the place of a dropped one that still waits", function()
			ready()
			Mock.world.inCombat = true
			r.ask()
			Mock.Advance(0.2)
			r.drop()
			falsy(r.busy())
			local before = E():Stats().replaced
			r.ask()
			Mock.Advance(0.2)
			truthy(E():Stats().replaced > before, "the executor replaced the waiting job")
			truthy(r.busy())
			Mock.world.inCombat = false
			settle(r)
			notNil(r.result())
			falsy(r.busy())
			eq(E():Stats().byLabel[r.label].jobs, 1, "read once")
		end)

		it("is dropped by a change while it runs", function()
			ready()
			local restore = costly()
			r.ask()
			Mock.Advance(0.1)
			truthy(r.busy())
			isNil(r.result(), "still running")
			r.drop()
			for _ = 1, 600 do
				if E():Count() == 0 then break end
				Mock.Advance(0.1)
			end
			restore()
			isNil(r.result(), "nothing of it is kept")
			works(r)
		end)

		it("tells an error once and is free again", function()
			ready()
			local module = A()[r.module]
			local engine, capture, told = module[r.engine], A().Diagnostics.Capture, 0
			module[r.engine] = function() error("boom") end
			A().Diagnostics.Capture = function(err, ...)
				if tostring(err):find("boom", 1, true) then told = told + 1 end
				return capture(err, ...)
			end
			r.ask()
			Mock.Advance(1)
			eq(told, 1)
			falsy(r.busy())
			Mock.ClearErrors()
			module[r.engine] = engine
			A().Diagnostics.Capture = capture
			works(r)
		end)

		it("needs no timer of the client", function()
			ready()
			local after = A().Compat.After
			A().Compat.After = function() return false end
			Mock.world.inCombat = true
			r.ask()
			Mock.Advance(2)
			isNil(r.result(), "not in a fight")
			Mock.world.inCombat = false
			local restore = costly()
			settle(r)
			restore()
			A().Compat.After = after
			notNil(r.result())
			falsy(r.busy())
		end)
	end)
end

describe("a route small enough to end in the call", function()
	before_boot(setup)

	it("is answered by the call that asked for it", function()
		ready()
		notNil(RT():Get(TAILORING))
		falsy(RT():Computing(TAILORING))
	end)
end)
