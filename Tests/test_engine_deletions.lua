-- The new sync engine: deletions, last days, grace (Engine/Retention.lua, Engine/Writer.lua; M27.4, SPEC-29 §8.6, §8.7).
-- T5 (away for 30, 100 and 400 days, records that ended meanwhile), T8 (the deletion before the record), the closed lists,
-- the limits of size, and the work in small steps. The random histories (T34) sweep too.
local World = include("engine_world.lua")
local world, later, bodies, meet, PC = World.new, World.later, World.bodies, World.meet, World.PC
local function E() return AzerothAccord.Engine end
local function contents(pc) local n = 0 for leaf in pairs(pc.ledger.revs) do if World.state().revs[leaf] then n = n + 1 end end return n end
local function marks(pc)
	local n = 0
	for leaf in pairs(World.claims(pc.ledger)) do local rev = pc.ledger.revs[leaf] if rev and rev.k == 1 then n = n + 1 end end
	return n
end
local function leafOf(pc, i) return pc.ledger:Heads(World.setOf(i), "r" .. i)[1].leaf end

describe("who was away (T5)", function()
	for _, days in ipairs({ 30, 100, 400 }) do
		it("for " .. days .. " days ends with the same view, and brings back nothing that was deleted or ended", function()
			local P = world(4)
			local a, b, c, d = P[1], P[2], P[3], P[4]
			for i = 1, 8 do a:write(i) end   -- the odd ones end after 30 to 150 days
			for _, p in ipairs({ b, c, d }) do p:pull(a, 0) end
			d:write(6)
			a:pull(d, 0) b:pull(d, 0) c:pull(d, 0)
			a:logout() d:logout()
			-- d goes away with an own change and a's old records; meanwhile b deletes, c changes, and the years pass
			later() b:write(6, true) b:write(2, true) c:write(4) b:write(8)
			for _ = 1, days, 10 do
				later(10)
				meet(a, b) meet(b, c) meet(a, c)
				for _, p in ipairs({ a, b, c }) do p:sweep() p:logout() end
			end
			meet(d, b) meet(d, c) meet(a, d) meet(b, d)
			for i = 1, 8 do
				for _, p in ipairs(P) do eq(bodies(p, i), bodies(a, i), i) end
			end
			falsy(bodies(d, 6):find("%d"), "deleted by b") falsy(bodies(d, 2):find("%d"))
			if days == 400 then for i = 1, 7, 2 do eq(bodies(d, i), "", "ended") end end
			for _, p in ipairs(P) do
				for w, shelves in pairs(p.ledger.seals) do
					for _, open in pairs(shelves) do
						for _, seal in ipairs(open) do
							for _, q in ipairs(P) do
								if q.key.writer == w then eq(E().Seal.Verify(seal, q.key.pk, World.state().guild), true, "every list is still right") end
							end
						end
					end
				end
			end
		end)
	end
end)

describe("deletions", function()
	it("one's own needs no mark: the next list leaves it out", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6)
		b:pull(a, 0)
		later() a:write(6, true)
		b:pull(a, 0)
		eq(bodies(b, 6), "deleted")
		later() a:write(8)                    -- the next list: the mark names only an own revision
		b:pull(a, 0)
		eq(bodies(b, 6), "") eq(marks(a), 0) eq(marks(b), 0)
	end)

	-- Found by the random histories: a change written and replaced before the list was signed was in no list, so nothing took it
	-- out of the entries of this computer; once its mark was gone, the next list signed it.
	for _, how in ipairs({ "deleted", "replaced" }) do
		for _, between in ipairs({ "at once", "after a logout" }) do
			it("a change " .. how .. " " .. between .. ", before it was signed, is in no list and never comes back", function()
				local P = world(2)
				local a, b = P[1], P[2]
				a:write(8)                            -- a signed list to start from: the next one is compared with it
				a:write(6, nil, true)
				local first = leafOf(a, 6)
				if between == "after a logout" then a:logout() eq(bodies(a, 6), "2", "what was not signed is kept") end
				later() a:write(6, how == "deleted")
				isNil(World.claims(a.ledger)[first], "the signed list does not have it, and neither has this computer")
				local now = bodies(a, 6)
				for _ = 1, 3 do
					later() a:write(8)
					b:pull(a, 0)
					for _, p in ipairs(P) do eq(bodies(p, 6), how == "deleted" and "" or now) isNil(World.claims(p.ledger)[first]) end
				end
				a:logout()
				eq(bodies(a, 6), how == "deleted" and "" or now) isNil(World.claims(a.ledger)[first])
			end)
		end
	end

	it("a change that ended before it was signed leaves nothing to sign", function()
		local a = world(1)[1]
		a:write(5, nil, true)
		truthy(a.writer:Pending(2))
		later(200)
		isNil((a.writer:Seal(2)))
		falsy(a.writer:Pending(2)) isNil(next(a.ledger:Entries(a.key.writer, 2)))
	end)

	it("the mark may arrive before the record (T8)", function()
		local P = world(3)
		local a, b, c = P[1], P[2], P[3]
		a:write(6) b:pull(a, 0)
		later() b:write(6, true)
		for _, open in pairs(b.ledger.seals[b.key.writer]) do for _, seal in ipairs(open) do c.ledger:AddSeal(seal) end end
		for leaf, rev in pairs(b.ledger.revs) do if rev.w == b.key.writer then c.ledger:AddRevision(rev, leaf) end end
		eq(bodies(c, 6), "deleted")
		c:pull(a, 0)
		eq(bodies(c, 6), "deleted", "the record comes after, from who does not know")
	end)

	it("a mark goes when the writer of the record takes it out, and stays as long as it could come back", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) a:write(8) b:pull(a, 0)
		later() b:write(6, true) b:write(8, true)
		for _ = 1, 40 do later(30) b:write(5) b:sweep() end
		eq(marks(b), 2, "a is away: more than three years")
		a:pull(b, 0)
		later() a:write(6, true)              -- nothing to do for a: r6 is deleted already, and its list still holds the old one
		a:write(7)
		b:pull(a, 0)
		later() b:write(7)
		truthy(marks(b) <= 2)
		-- a gives its old records up (a new value that names them)
		later() a:write(6) a:write(8) a:write(5)
		b:pull(a, 0)
		later() b:write(5)
		eq(marks(b), 0)
		truthy(bodies(b, 6):find("%d") and bodies(b, 8):find("%d"), "written again on purpose")
	end)

	it("the mark of an officer stays four hundred days more, and what it deletes ends with its last day", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(1) a:write(2) b:pull(a, 0)
		later() b:write(1, true) b:write(2, true)
		a:pull(b, 0)
		local one, two = b.ledger.revs[leafOf(b, 1)], b.ledger.revs[leafOf(b, 2)]
		local leafOf2 = leafOf(b, 2)
		eq(one.e, a.ledger.revs[one.r[1] and leafOf(a, 1)].e, "the day of the record") isNil(two.e)
		later() a:write(2) later() a:write(4)
		b:pull(a, 0)
		later(390) b:write(4)
		truthy(marks(b) >= 1, "nobody lists it, but an old confirmation could")
		later(20) b:write(4)
		isNil(World.claims(b.ledger)[leafOf2], "the mark of the page without an end is gone")
		later(60) b:write(4)
		eq(marks(b), 0, "and the other one after the last day of what it names: a's list still has it")
	end)

	it("what replaces a record never ends before it", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6)                            -- no end
		b:pull(a, 0)
		later()
		local real = b.writer.host.ends
		b.writer.host.ends = function() return E().Revision.Day(World.state().now) + 5 end
		b:write(6)
		b.writer.host.ends = real
		isNil(b.ledger.revs[leafOf(b, 6)].e)
	end)
end)

-- GAP was 30 days first: the histories of test_engine_validity found changes lost that way (a writer that crashed, and the
-- only other holder away for longer).
describe("the content", function()
	it("of what left a list stays fourteen days, then goes; of what somebody else replaced it stays", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) a:write(8)
		b:pull(a, 0)
		later() a:write(6)                    -- an own new version: the old one leaves the list
		later() b:write(8)                    -- somebody else's: a's stays in a's list
		b:pull(a, 0) a:pull(b, 0)
		eq(contents(b), 4)
		b:sweep()
		later(13) b:sweep() eq(contents(b), 4)
		later(1) b:sweep() eq(contents(b), 3)
		later(60) b:sweep() eq(contents(b), 3)
	end)

	it("over its size the oldest goes first", function()
		local P = world(1)
		local a = P[1]
		a:write(6) a:write(8)
		a:sweep()
		for _ = 1, 4 do later(2) a:write(6) a:sweep() end
		eq(contents(a), 6)
		E().Retention.GRACE_BYTES = 2 * (#a.ledger.revs[leafOf(a, 6)].b + 250) + 40
		a:sweep()
		eq(contents(a), 4)
		truthy(bodies(a, 8) ~= "" and bodies(a, 6) ~= "", "never what is listed")
	end)

	it("a gap that nobody could fill for 400 days is given up by its writer, and by nobody else", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) a:write(8)
		b:pull(a, 0)
		local leaf = leafOf(a, 6)
		a.ledger:DropRevision(leaf) b.ledger:DropRevision(leaf)   -- a crash in both, for the test
		eq(#b.ledger:Missing(a.key.writer, 2), 1)
		a:sweep() b:sweep()
		for _ = 1, 399 do later() a:sweep() end
		b:sweep()
		eq(#b.ledger:Missing(a.key.writer, 2), 1)
		later(1) b:sweep() eq(b.keep:Sweep().gaps, 0)
		eq(a:sweep().gaps, 1)
		b:pull(a, 0)
		eq(#b.ledger:Missing(a.key.writer, 2), 0) eq(bodies(b, 8), "2")
	end)
end)

describe("a replaced version whose newer list is lost everywhere", function()
	-- Found by the random histories (seed 501314). `a` deletes its record and signs a list without it; `c` writes it again and
	-- gives only its own list and version to `d`, that writes over it. Then `a` is back at its old file, and `c` is gone.
	local function lost()
		local P = world(4)
		local a, c, d = P[4], P[2], P[1]                      -- a plain member, and two others
		a:write(6) c:pull(a, 0)
		local old = World.copyFile(World.snapshot(a))
		later() a:write(6, true)
		c:pull(a, 0)
		later() c:write(6)
		for _, open in pairs(c.ledger.seals[c.key.writer]) do for _, seal in ipairs(open) do d.ledger:AddSeal(seal) end end
		for leaf, rev in pairs(c.ledger.revs) do if rev.w == c.key.writer then d.ledger:AddRevision(rev, leaf) end end
		eq(bodies(d, 6), "3")
		later() d:write(6)
		a:boot(old)
		eq(bodies(a, 6), "1", "the old file")
		return a, d
	end

	it("does not come back beside the version that replaced it", function()
		local a, d = lost()
		meet(a, d)
		eq(bodies(a, 6), "4") eq(bodies(d, 6), "4")
	end)

	local function names(pc, set, id, days)
		local rev
		for n = 1, 60 do
			later(days) _, rev = pc.writer:Write(set, id, { n = n })
			World.sealAll(pc.writer)
		end
		return #(rev.r or {})
	end
	it("costs at most fifty names, for 400 days", function()
		local P = world(1)
		eq(names(P[1], "recipecat", "1", 1), 1 + E().Writer.NAMES_OLD)
		truthy(names(P[1], "recipecat", "2", 40) <= 12, "those of the last 400 days")
	end)
	it("costs nothing in what one account writes for itself: there the newest counts, whatever comes back", function()
		local P = world(1)
		eq(names(P[1], "quests", "Player-1-00000000", 1), 1)
		eq(names(P[1], "raidev", "x", 1), 1, "by the policy of the record, not of the set")
		eq(names(P[1], "season", "S:1", 1), 1 + E().Writer.NAMES_OLD)
	end)
end)

describe("the closed lists", function()
	it("the last one of each day can be rebuilt for fourteen days, with its own signature", function()
		local P = world(2)
		local a, b = P[1], P[2]
		local kept = {}
		for day = 1, 10 do
			for _ = 1, 3 do a:write(World.random(5, 8)) a:write(World.random(1, 4)) end
			b:pull(a, 0)
			kept[day] = a.ledger:OpenSeals(a.key.writer, 2)[1]
			if day % 4 == 0 then a:logout() end
			World.state().now = (E().Revision.Day(World.state().now) + 1) * 86400 + 100
		end
		a:write(8) b:pull(a, 0)
		for day = 10, 1, -1 do
			local back, why = b.keep:Back(a.key.writer, 2, kept[day].t)
			notNil(back, tostring(why) .. " day " .. day)
			deepEq(back.L.l, kept[day].L.l)
			eq(E().Seal.Verify(back, a.key.pk, World.state().guild), true, "day " .. day)
		end
		isNil((b.keep:Back(a.key.writer, 2, 5)))
		later(20) b:sweep()
		isNil((b.keep:Back(a.key.writer, 2, kept[10].t)))
		isNil(next(b.keep.saved.closed), "nothing left of them")
	end)
end)

describe("a sweep of 25,000 records", function()
	it("stops after every few, and throws away only what has to go", function()
		Mock.FastCrypto()
		local day = E().Revision.Day(1800000000)
		local listed, revs = {}, {}
		for i = 1, 25000 do
			local leaf = ("%022d"):format(i)
			revs[leaf] = { s = "recipecat", i = "x" .. i, a = "Player-1-0001", w = "AAAAAAAAAAAA", t = 1, n = 1, b = { n = i } }
			if i % 10 ~= 0 then listed[leaf] = { s = "recipecat", g = i, l = leaf, t = 1, n = 1, w = "AAAAAAAAAAAA", h = 2 } end
		end
		local steps, worst, looked = 0, 0, 0
		local now = 1800000000
		local ledger = E().Ledger.New({ now = function() return now end, officer = function() return false end, rights = function() return true end },
			{ revs = revs })
		ledger.by = { AAAAAAAAAAAA = { [2] = listed } }
		ledger.Entry = function(_, leaf) looked = looked + 1 return listed[leaf] end
		local keep = E().Retention.New(ledger, {})
		local function yield() steps = steps + 1 worst = math.max(worst, looked) looked = 0 end
		eq(keep:Sweep(yield).contents, 0)
		truthy(steps > 2000) truthy(worst <= E().Retention.STEP, worst)
		now = now + 15 * 86400
		eq(keep:Sweep(yield).contents, 2500)
		truthy(day > 0)
	end)

	it("the size of the marks that stay for ever", function()
		local P = world(2)
		local a, b = P[1], P[2]
		a:write(6) b:pull(a, 0) later() b:write(6, true)
		local rev = b.ledger.revs[leafOf(b, 6)]
		local size = AzerothAccord.Config.EstimateSize(rev) + E().Seal.ENTRY * 4 / 3
		truthy(size < 260, "one mark on disk: " .. size)
	end)
end)
