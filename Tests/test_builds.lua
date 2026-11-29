-- The guild builds' data (M15.6; SPEC-19 §8.1-§8.2, BLD-01..BLD-05; SPEC-10 Q72, R28): a member cannot write a build,
-- also against a forged client (the criterion of M15.6); the officers write, edit and remove as the handbook pages; the
-- shape of a record; a code that does not fit its trees, a code of other trees; the limits; two officers editing the same
-- build; the rate; the sizes; the summary `bd` of its own; the switches; 100 builds received by a new client.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function B() return AzerothAccord.Builds end
local function C() return AzerothAccord.TalentCode end
local function must(v, note) truthy(v, note) return v end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local DAY, HOUR = 86400, 3600

-- Invented trees for the mock client (not the game's): { row, col, max, req }.
local TREES = {
	{ { 1, 1, 5, 0 }, { 1, 2, 5, 0 }, { 2, 1, 3, 0 }, { 2, 3, 2, 0 }, { 3, 2, 1, 2 }, { 4, 2, 5, 5 } },
	{ { 1, 2, 5, 0 }, { 1, 3, 5, 0 }, { 2, 2, 5, 0 }, { 3, 1, 2, 0 }, { 3, 3, 1, 2 }, { 5, 2, 1, 0 } },
	{ { 1, 1, 2, 0 }, { 1, 2, 5, 0 }, { 2, 2, 3, 2 }, { 3, 4, 5, 0 } },
}

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.traits.Set("WARRIOR", TREES)
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function print_() return A().TalentShape.Of("WARRIOR").print end

-- A code of the mock's warrior trees: 5/5 in the first two talents of Arms, 3 in the first of Fury.
local function code(trees, print, cls)
	return must(C().Encode(cls or "WARRIOR", print or print_(), trees or { { [1] = 5, [2] = 5 }, { [1] = 3 }, {} }))
end

local function spec(fields)
	local s = { cls = "WARRIOR", spec = "ARMS", ctx = "raid", title = "Deep Arms, Molten Core", note = "Swap to Fury\nfor AoE.",
		code = code() }
	for k, v in pairs(fields or {}) do s[k] = v end
	return s
end

local function record(author, n, fields)
	local t = now()
	local r = { id = "T:" .. n, author = author, rev = 1, time = t, cls = "WARRIOR", spec = "ARMS", ctx = "raid",
		title = "Arms", note = "", code = code(), created = t, edited = t, state = "open" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(rec, sender)
	return S():Accept("builds", rec, { sender = NAME[sender or rec.author], dist = "GUILD" })
end

local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end

local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

---------------------------------------------------------------------------------------------------------------------
describe("a member (the criterion of M15.6, BLD-01)", function()
	before_boot(setup(3))

	it("cannot write a build", function()
		falsy(B():CanWrite())
		local rec, why = B():Save(nil, spec())
		eq(rec, nil)
		eq(why, "authority")
		eq(S():Count("builds"), 0)
	end)

	it("cannot pass one off from a forged client, its own or relayed", function()
		refused(record(BOB, now()), BOB, "authority")
		refused(record(EVE, now() + 1), BOB, "authority")
		taken(record(OFF, now() + 2), OFF)
		eq(S():Count("builds"), 1)
		eq(#B():List(), 1)
	end)

	it("reads the officers' builds", function()
		taken(record(OFF, now(), { title = "Raid Arms" }), OFF)
		taken(record(OFF, now() + 1, { ctx = "pvp", spec = "FURY" }), OFF)
		eq(#B():List({ cls = "WARRIOR", ctx = "raid" }), 1)
		eq(B():List({ cls = "WARRIOR", ctx = "raid" })[1].title, "Raid Arms")
		eq(#B():List({ cls = "MAGE" }), 0)
		local read = must(B().Read(B():List({ ctx = "raid" })[1].code))
		eq(read.fits, "ok")
		eq(read.points, "10/3/0")
		eq(read.level, 22)
	end)
end)

describe("the officers (BLD-01, BLD-03)", function()
	before_boot(setup(1))

	it("write, edit and remove a build", function()
		truthy(B():CanWrite())
		local rec = must(B():Save(nil, spec()))
		matches(rec.id, "^T:%d+$")
		eq(rec.state, "open")
		eq(rec.created, rec.edited)
		eq(rec.note, "Swap to Fury\nfor AoE.")
		eq(B():Get(rec.id).title, "Deep Arms, Molten Core")
		Mock.Advance(60)
		local edited = must(B():Save(rec.id, spec({ title = "Arms, Blackwing Lair", spec = "FURY" }), 1))
		eq(edited.rev, 2)
		eq(edited.created, rec.created)
		truthy(edited.edited > rec.created)
		eq(edited.spec, "FURY")
		eq(select(2, B():Save(rec.id, spec({ ctx = "dungeon" }), 2)), "locked")
		eq(select(2, B():Save(rec.id, spec({ cls = "MAGE", spec = "FIRE", code = code(nil, "0000", "MAGE") }), 2)), "locked")
		local removed = must(B():Remove(rec.id))
		eq(removed.state, "removed")
		eq(B():Get(rec.id), nil)
		eq(#B():List(), 0)
		eq(select(2, B():Save(rec.id, spec(), 3)), "missing")
		eq(select(2, B():Remove(rec.id)), "missing")
	end)

	it("check what they type", function()
		eq(select(2, B():Save(nil, spec({ title = "" }))), "title")
		eq(select(2, B():Save(nil, spec({ title = string.rep("x", 41) }))), "title")
		eq(select(2, B():Save(nil, spec({ note = string.rep("x", 301) }))), "note")
		eq(select(2, B():Save(nil, spec({ note = "1\n2\n3\n4\n5\n6\n7" }))), "lines")
		eq(select(2, B():Save(nil, spec({ cls = "DEATHKNIGHT" }))), "class")
		eq(select(2, B():Save(nil, spec({ spec = "FIRE" }))), "spec")
		eq(select(2, B():Save(nil, spec({ ctx = "arena" }))), "context")
		eq(select(2, B():Save(nil, spec({ code = "hello" }))), "format")
		local good = code()
		local damaged = good:sub(1, -3) .. (good:sub(-2) == "00" and "01" or "00")
		eq(select(2, B():Save(nil, spec({ code = damaged }))), "damaged")
		eq(select(2, B():Save(nil, spec({ code = code(nil, "0000", "MAGE") }))), "mismatch")
		eq(select(2, B():Save(nil, spec({ code = code({ { [7] = 1 }, {}, {} }) }))), "trees", "outside its own trees")
		eq(select(2, B():Save(nil, spec({ code = code({ { [6] = 9 }, {}, {} }) }))), "trees", "over the highest rank")
		local rec = must(B():Save(nil, spec({ title = "  Arms|cffff0000  ", note = "a|r b" })))
		falsy(rec.title:find("|", 1, true))
		matches(rec.title, "^Arms")
		falsy(rec.note:find("|", 1, true))
		eq(S():Count("builds"), 1)
	end)

	it("keep a code of other trees and show it without the tree (R28)", function()
		local other = print_() == "0000" and "0001" or "0000"
		local rec = must(B():Save(nil, spec({ code = code({ { [30] = 3 }, {}, {} }, other) })))
		eq(must(B().Read(rec.code)).fits, "other")
		taken(record(OFF, now() + 5, { code = code({ { [30] = 3 }, {}, {} }, other) }), OFF)
		refused(record(OFF, now() + 6, { code = code({ { [7] = 1 }, {}, {} }) }), OFF, "owner")
	end)

	it("stop at 5 per class, spec and context and 100 for the guild (SPEC-10 Q72)", function()
		B().PER_HOUR = 1000
		for i = 1, 5 do must(B():Save(nil, spec({ title = "Arms " .. i }))) end
		eq(select(2, B():Save(nil, spec({ title = "Arms 6" }))), "limit")
		must(B():Save(nil, spec({ ctx = "dungeon" })))
		local n = 6
		for cls, trees in pairs(A().Specs.CLASSES) do
			for _, tree in ipairs(trees) do
				for _, ctx in ipairs(B().CONTEXTS) do
					if n < 100 and not (cls == "WARRIOR" and tree[1] == "ARMS" and (ctx == "raid" or ctx == "dungeon")) then
						must(B():Save(nil, { cls = cls, spec = tree[1], ctx = ctx, title = "B", note = "",
							code = code({ {}, {}, {} }, "0000", cls) }))
						n = n + 1
					end
				end
			end
		end
		eq(B():Count(), 100)
		eq(select(2, B():Save(nil, spec({ ctx = "pvp" }))), "limit")
		must(B():Remove(B():List()[1].id))
		must(B():Save(nil, spec({ ctx = "pvp", spec = "PROTECTION" })))
		B().PER_HOUR = 20
	end)

	it("write at most 20 revisions an hour, as their peers take (BLD-04)", function()
		B():ResetRates()
		local rec = must(B():Save(nil, spec()))
		for i = 2, 20 do must(B():Save(rec.id, spec({ title = "Arms " .. i }))) end
		eq(select(2, B():Save(rec.id, spec({ title = "Arms 21" }))), "rate")
		Mock.Advance(HOUR + 1)
		must(B():Save(rec.id, spec({ title = "Arms 21" })))
	end)

	it("know when another officer saved while they were editing", function()
		local rec = must(B():Save(nil, spec()))
		local other = record(OFF, 0, { id = rec.id, rev = 2, created = rec.created, edited = now(), title = "Carol's" })
		taken(other, OFF)
		local ok, why, by = B():Save(rec.id, spec({ title = "Mine" }), 1)
		eq(ok, nil)
		eq(why, "changed")
		eq(by, OFF)
		eq(B():Get(rec.id).title, "Carol's")
		must(B():Save(rec.id, spec({ title = "Mine" }), 2))
	end)
end)

describe("the trust rules (BLD-02..BLD-04)", function()
	before_boot(setup(3))

	it("check the shape of a record", function()
		local t = now()
		for _, bad in ipairs({
			{ id = "T:0" }, { id = "B:1" }, { cls = "MONK" }, { spec = "FROST" }, { ctx = "arena" }, { title = "" },
			{ title = string.rep("x", 41) }, { note = string.rep("y", 301) }, { note = "a\nb\nc\nd\ne\nf\ng" },
			{ note = "a|cff" }, { code = "ACB1.WARRIOR" }, { code = code(nil, "0000", "MAGE") },
			{ created = t + 1 }, { edited = t + 10 }, { edited = t - 2 * DAY, created = t - 3 * DAY }, { state = "gone" },
			{ extra = 1 },
		}) do
			local rec = record(OFF, t, bad)
			refused(rec, OFF, "owner")
		end
		eq(S():Count("builds"), 0)
	end)

	it("lock the class, the context and the creation, and never open a removed build", function()
		local t = now()
		taken(record(OFF, t), OFF)
		refused(record(OFF, t, { rev = 2, ctx = "pvp" }), OFF, "locked")
		refused(record(OFF, t, { rev = 2, cls = "MAGE", spec = "FIRE", code = code(nil, "0000", "MAGE") }), OFF, "locked")
		refused(record(OFF, t, { rev = 2, created = t - 10 }), OFF, "locked")
		taken(record(OFF, t, { rev = 2, state = "removed" }), OFF)
		refused(record(OFF, t, { rev = 3 }), OFF, "locked")
		truthy(B().Expired(S():Get("builds", "T:" .. t), t + 30 * DAY))
		falsy(B().Expired(S():Get("builds", "T:" .. t), t + 29 * DAY))
	end)

	it("take at most 20 revisions of an author an hour", function()
		B():ResetRates()
		local t = now()
		for i = 1, 20 do taken(record(OFF, t + i), OFF) end
		refused(record(OFF, t + 21), OFF, "rate")
		taken(record(OFF, t - 2 * HOUR, { time = t - 2 * HOUR, created = t - 2 * HOUR, edited = t - 2 * HOUR }), OFF)
	end)

	it("fit 768 bytes with every field at its longest", function()
		local full = {}
		for pos = 1, 35 do full[pos] = 1 end
		local longest = must(C().Encode("WARRIOR", "abcd", { full, { [1] = 9, [2] = 7 }, { [1] = 0 } }))
		truthy(#longest <= C().MAX_BYTES)
		local t = now()
		local rec = record(OFF, 1234567890, { id = "T:1234567890", title = string.rep("W", 40),
			note = string.rep("n", 49) .. "\n" .. string.rep("n", 49) .. "\n" .. string.rep("n", 49) .. "\n"
				.. string.rep("n", 49) .. "\n" .. string.rep("n", 49) .. "\n" .. string.rep("n", 50),
			code = longest, spec = "PROTECTION", ctx = "dungeon", state = "removed", rev = 99, created = t, edited = t })
		eq(#rec.note, 300)
		local size = A().Config.EstimateSize(rec)
		T.log(("builds: a record with every field at its longest is %d B (limit %d)"):format(size, B().BYTES))
		truthy(size <= B().BYTES, size)
		truthy(B().ValidRecord(rec))
	end)
end)

describe("switched off", function()
	before_boot(setup(1))

	it("by the guild or the player, it writes, takes and lists nothing, and leaves its summary", function()
		must(B():Save(nil, spec()))
		local function off()
			falsy(B().Enabled())
			falsy(S().IsActive("builds"))
			eq(select(2, B():Save(nil, spec({ title = "Off" }))), "off")
			refused(record(OFF, now() + 50), OFF, "set")
			eq(#B():List(), 0)
			eq(A().Sync:EncodeSummary(nil, "bd"), "")
		end
		truthy(A().Community:SetMe("builds", false))
		off()
		truthy(A().Community:SetMe("builds", true))
		truthy(B().Enabled())
		eq(#B():List(), 1, "the builds held come back")
		truthy(A().Community:SetGuild("builds", false))
		off()
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("there is nothing of it", function()
		falsy(B().Enabled())
		falsy(S().IsActive("builds"))
		eq(select(2, B():Save(nil, spec())), "off")
		falsy(A().Diagnostics.Report():find("Guild builds", 1, true))
		A():OnDebugCommand("debug talents")
		eq(#Mock.errors, 0)
	end)
end)

describe("the debug lines", function()
	before_boot(setup(1))

	it("count without names, titles or codes", function()
		local rec = must(B():Save(nil, spec({ title = "Secret title" })))
		local text = A().Diagnostics.Report()
		contains(text, "Guild builds: on; 1 open, 0 removed")
		contains(text, "Talent trees: own class client")
		falsy(text:find("Secret title", 1, true))
		falsy(text:find(rec.code, 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator (SPEC-19 §10.3): 100 builds received by a new client, a client without the switch.
describe("the guild builds between clients", function()
	it("reach new clients, and nothing reaches one without the switch", function()
		local N = 10
		local offline = {}
		for i = 2, N - 1 do offline[#offline + 1] = i end
		local sim = Sim.new{ clients = N, officers = { 1 }, offline = offline, latency = { 0.05, 0.5 }, seed = 159,
			setup = function(M, i) M.features = { community = i ~= N } end }
		sim:setStep(0.5)
		sim:advance(60)
		local first = sim:client(1):addon()
		first.Builds.PER_HOUR = 1000     -- the guild's library written over the days, here at once
		local k = 0
		for cls, list in pairs(first.Specs.CLASSES) do
			for _, tree in ipairs(list) do
				for _, ctx in ipairs(first.Builds.CONTEXTS) do
					k = k + 1
					if k <= 100 then
						local built = first.TalentCode.Encode(cls, "0000", { { [1] = 5, [2] = 5, [5] = 3 }, { [3] = 5 }, {} })
						truthy(first.Builds:Save(nil, { cls = cls, spec = tree[1], ctx = ctx, title = "Build " .. k,
							note = string.rep("Rotation and gear notes. ", 8):sub(1, 200), code = built }), "build " .. k)
					end
				end
			end
		end
		eq(first.Store:Count("builds"), 100)
		sim:advance(HOUR + 60)
		sim:resetStats()
		for i = 2, N - 1 do sim:client(i):login() end
		truthy(sim:advanceUntil(function()
			for i = 2, N - 1 do
				if sim:client(i):addon().Store:Count("builds") ~= 100 then return false end
			end
			return true
		end, 40 * 60), "the new clients")
		local stats = sim:stats()
		T.log(("builds: 100 builds reached 8 new clients in %d s; %d B in all (GUILD %d, WHISPER %d); over the 45 minutes of"
			.. " SPEC-19 §10.3 %d B/min mean, %d B/min the busiest"):format(stats.elapsed, stats.sent.bytes,
			stats.byDist.GUILD.bytes, stats.byDist.WHISPER.bytes, stats.sent.bytes / N / 45,
			stats.max.bytesPerMinute * stats.elapsed / 60 / 45))
		truthy(stats.sent.bytes / N / 45 <= 600, "the mean of the first exchange (SPEC-10 Q39)")
		truthy(stats.max.bytesPerMinute * stats.elapsed / 60 / 45 <= 2816, "the busiest client (SPEC-10 Q39)")
		eq(sim:client(N):addon().Store:Count("builds"), 0)
		eq(first.Sync:EncodeSummary(), sim:client(N):addon().Sync:EncodeSummary(), "the summary of a client without it")
		for i = 1, N do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
	end)
end)
