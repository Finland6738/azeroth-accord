-- The gaps between two reads (2026-12-06, after the owner's report: in 280 seconds 39 rebuilds of the roster, 87 reads
-- of the Action Center and 26 of the login summary, while the sync brought records). The harness sets the gaps to 0 for
-- every other test; here they have the values of the game.
local function A() return AzerothAccord end

local BOB = "Player-1-0000B002"
local function guild(Mk)
	Mk.features = { actions = true }
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Tester", guid = "Player-1-0000A001", rank = 1, online = true, class = "MAGE", level = 60 },
		{ name = "Bob", guid = BOB, rank = 3, online = true, class = "MAGE", level = 60 },
	} }
end

local function change(level)
	Mock.guild.members[2].level = level
	Mock.Fire("GUILD_ROSTER_UPDATE")
end

-- A rebuild now, then the gaps of the game.
local function builtNow(R)
	R.READ_MIN, R.WATCHED_MIN = 0, 0
	R:MarkDirty()
	R:Members()
	R.READ_MIN, R.WATCHED_MIN = 30, 5
end

describe("the roster is not rebuilt a moment after its last rebuild", function()
	before_boot(guild)

	it("gives a reader the list as it is, and rebuilds once after the gap", function()
		local R = A().Roster
		Mock.Advance(60)
		builtNow(R)
		local builds, held = R.state.builds, R.state.held
		change(59)
		for _ = 1, 10 do
			eq(R:ByGUID(BOB).level, 60, "the list from before")
			change(59)
			Mock.Advance(1)
		end
		eq(R.state.builds, builds, "no rebuild for ten readers and ten events in ten seconds")
		truthy(R.state.held >= held + 10)
		eq(R:IsComplete(), false, "nothing is removed on a list that is behind")
		Mock.Advance(R.READ_MIN + 1)
		eq(R.state.builds, builds + 1, "one rebuild after the gap")
		eq(R:ByGUID(BOB).level, 59)
	end)

	it("waits less while a view watches", function()
		local R = A().Roster
		Mock.Advance(60)
		R:Watch()
		builtNow(R)
		local builds = R.state.builds
		change(58)
		Mock.Advance(R.REBUILD_DELAY + 0.5)
		eq(R.state.builds, builds, "not yet: the last rebuild was a moment ago")
		Mock.Advance(R.WATCHED_MIN)
		eq(R.state.builds, builds + 1)
		eq(R:ByGUID(BOB).level, 58)
		R:Unwatch()
	end)

	it("builds the first list at once, and a stale one after a quiet spell at once", function()
		local R = A().Roster
		R.READ_MIN, R.WATCHED_MIN = 30, 5
		R:Reset()
		truthy(#R:Members() >= 2, "no list yet: built for the first reader")
		Mock.Advance(5)
		R.state.builtAt = A().Compat.Now() - R.READ_MIN - 1   -- the last rebuild is older than the gap
		local builds = R.state.builds
		change(57)
		eq(R:ByGUID(BOB).level, 57, "the last rebuild is old: the reader gets a fresh list")
		eq(R.state.builds, builds + 1)
	end)

	it("says so in /accord debug", function()
		A().Roster:Members()
		truthy(table.concat(A().Roster:DebugLines(), "\n"):find("a moment after a rebuild %d+ time"))
	end)
end)

describe("the Action Center is not read again at every event", function()
	before_boot(guild)

	it("reads once per gap in a burst, and soon after a change in a quiet spell", function()
		local Actions = A().Actions
		Mock.Advance(60)
		Actions.MIN_GAP = 10
		local reads = 0
		local compute = Actions.Compute
		Actions.Compute = function(...) reads = reads + 1 return compute(...) end
		Mock.Advance(Actions.MIN_GAP + 1)
		reads = 0
		Actions:Changed()
		Mock.Advance(Actions.DELAY + 0.1)
		eq(reads, 1, "a change after a quiet spell is read after DELAY")
		for _ = 1, 30 do
			Actions:Changed()
			Mock.Advance(1)
		end
		Actions.Compute = compute
		truthy(reads <= 5, "30 changes in 30 seconds: " .. reads .. " reads")
		truthy(reads >= 3, "and they are still read: " .. reads)
	end)
end)

describe("the login summary is not read again at every record", function()
	before_boot(guild)

	it("reads once per gap during the catch-up", function()
		local Digest = A().Digest
		Mock.Advance(400)   -- a first session: the picture is taken
		Mock.Relog(86400)
		Mock.Advance(Digest.RUN_DELAY + 3)
		Digest = A().Digest
		Digest.REFRESH_MIN = 20
		truthy(table.concat(Digest:DebugLines(), " "):find("Digest: run", 1, true), "the catch-up runs")
		local reads = 0
		local lines = Digest.Lines
		Digest.Lines = function(...) reads = reads + 1 return lines(...) end
		for _ = 1, 60 do
			Digest:Changed()
			Mock.Advance(1)
		end
		Digest.Lines = lines
		truthy(reads <= 4, "60 changes in 60 seconds: " .. reads .. " reads")
		truthy(reads >= 2, "and they are still read: " .. reads)
	end)
end)
