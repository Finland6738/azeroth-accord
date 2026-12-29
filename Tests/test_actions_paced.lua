-- The Action Center read in slices (#686): in the owner's report of 2026-12-10 the job `actions` took up to 21.7 ms in
-- one step, because each provider ran whole. Here a guild like the owner's (73 members, 60 of them with the addon, a
-- bank with requests, orders, auctions, polls) is read with a clock that moves at every read of it.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end

local ME = "Player-1-0000A001"
local MEMBERS = 73
local LINEN, POTION = 2589, 2330
local HOUR, DAY = 3600, 86400
local CLASSES = { "MAGE", "PRIEST", "WARRIOR", "ROGUE", "DRUID" }
local function guidOf(i) return ("Player-1-%08X"):format(0xB000 + i) end

local function guild()
	local members = {}
	for i = 1, MEMBERS - 1 do
		members[i] = { name = "Member" .. i, guid = guidOf(i), rank = i < 4 and 1 or 3, level = 60, online = i < 17,
			class = CLASSES[i % #CLASSES + 1], note = i > 60 and ("alt: Member" .. (i - 40)) or nil }
	end
	Mock.guild.Set{ name = "Accord", myRank = 0, members = members }
end

local function put(set, rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	S():Records(set)[rec.id] = rec
end

-- Records as the sync would have written them: accounts of two to six characters, half of them outside the guild.
local function fill()
	local t = GetServerTime()
	for i = 1, 60 do
		local first = i - (i - 1) % 2
		local chars = {}
		for k = 0, 1 do chars[k + 1] = { guid = guidOf(first + k), name = "Member" .. (first + k), realm = "Realm", level = 60, classID = 1, inGuild = true } end
		for k = 1, 4 do chars[#chars + 1] = { guid = ("Player-1-%08X"):format(0xD000 + first * 8 + k), name = ("Alt%dx%d"):format(first, k),
			realm = "Realm", level = 20 + k, classID = 2, guild = "Other", seen = t - k * DAY } end
		put("accounts", { id = guidOf(i), author = guidOf(i), token = "TOKEN" .. first, chars = chars, main = guidOf(first) })
		put("contacts", { id = guidOf(i), author = guidOf(i), account = "TOKEN" .. first, battleTag = "Hero" .. first .. "#1234" })
	end
	for i = 1, 60 do
		local by = guidOf(i)
		local status = i % 2 == 0 and "open" or i % 3 == 0 and "approved" or "fulfilled"
		put("bankreq", { id = by .. ":1", author = status == "open" and by or ME, requester = by, kind = "withdraw", status = status,
			itemID = LINEN, count = 20, created = t - i * HOUR, reason = "for the raid", history = { { s = "open", by = by, t = t - i * HOUR } } })
		put("orders", { id = "O:" .. by .. ":1", author = by, crafter = i % 4 == 0 and ME or guidOf(i % 60 + 1), recipe = POTION, count = 2,
			mats = "buyer", created = t - HOUR, state = "open" })
		local auction = i % 10 == 0 and ME or by
		put("auction", { id = "A:" .. auction .. ":" .. i, author = auction, item = LINEN, count = 5, start = 10, step = 2,
			ends = t + (i % 10 == 0 and -2 or 24) * HOUR, state = "open" })
		for k = 1, 4 do
			local bidder = guidOf((i + k) % 60 + 1)
			put("auction", { id = "B:" .. auction .. ":" .. i .. ":" .. bidder, author = bidder, amount = 10 + k * 2, at = t - 3 * HOUR, state = "bid" })
		end
		put("absence", { id = by .. ":self", author = by, char = by, from = A().Timeline.DayOf(t - 9 * DAY),
			["until"] = A().Timeline.DayOf(t + (i % 5 - 2) * DAY) })
	end
	A().Roster:MarkDirty() A().Roster:Members()
	A().Accounts:MarkDirty()
end

local function boot(M)
	M.features = { actions = true, econ = true, auctions = true }
	M.spells.known[POTION] = { name = "Minor Healing Potion", icon = 1 }
	M.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
	M.items.cached[LINEN] = true
end

-- The clock of the game with the work in it: the calls that cost move it by `cost` ms each, and a look at it by almost nothing (Jobs
-- of azeroth-lib does not trust a clock that stands still).
local function workClock(cost)
	local real, t = debugprofilestop, 0
	debugprofilestop = function() t = t + 1e-4 return t end
	local undo = {}
	local function costs(object, name)
		local f = object[name]
		object[name] = function(...) t = t + cost return f(...) end
		undo[#undo + 1] = function() object[name] = f end
	end
	costs(S(), "SameAccount") costs(S(), "Get") costs(A().Roster, "ByGUID")
	return { add = function(ms) t = t + ms end, restore = function()
		debugprofilestop = real
		for _, f in ipairs(undo) do f() end
	end }
end

-- The timer's read, to its end. `between(frame)`: called before every frame after the first slice. Returns the frames.
local function timerRead(between)
	local E, Ac = A().Executor, A().Actions
	E:Reset()
	Ac:Changed()
	Mock.Advance(Ac.DELAY + 0.01)
	local frames = 1
	while E:Count() > 0 and frames < 2000 do
		if between then between(frames) end
		Mock.Advance(0.02)
		frames = frames + 1
	end
	return frames
end

local function keys(rows)
	local out = {}
	for i, r in ipairs(rows) do out[i] = r.provider .. " " .. r.key .. " " .. r.title end
	return table.concat(out, "\n")
end

local function only(...)   -- no provider but these
	local Ac, keep = A().Actions, {}
	for _, id in ipairs({ ... }) do keep[id] = Ac.providers[id] end
	for id in pairs(Ac.providers) do if not keep[id] then Ac.providers[id] = nil end end
end

describe("the Action Center in slices (#686)", function()
	before_boot(function() boot(Mock) guild() end)

	it("no step takes much more than the cap, and the list is the one of a read in one go", function()
		Mock.Advance(60)
		fill()
		local clock = workClock(0.05)
		A().Accounts:MarkDirty()
		local frames = timerRead()
		clock.restore()
		local s = A().Executor:Stats().byLabel["actions"]
		local paced = keys(A().Actions:Rows())
		T.log(("  %d frames, %d steps, %.1f ms in all, worst step %.2f ms (%s %.2f ms)"):format(frames, s.steps, s.total, s.worst,
			tostring(s.part), s.partMs or 0))
		truthy(s.total > 20, "the read is long: " .. s.total)
		truthy(s.worst <= A().Executor.CAP + 2, ("worst step %.2f ms"):format(s.worst))
		truthy(#A().Actions:Rows() > 70, #A().Actions:Rows() .. " rows")
		eq(paced, keys(A().Actions:Refresh()))
	end)

	it("on the real clock: the slow providers and the steps", function()
		Mock.Advance(60)
		fill()
		local Ac, real, t = A().Actions, debugprofilestop, GetServerTime()
		for _, id in ipairs({ "bank", "orders", "auctions", "officer" }) do
			local t0 = Mock.RealClock()
			for _ = 1, 20 do A().Accounts:MarkDirty() Ac.providers[id].items(t) end
			T.log(("  %s whole: %.1f ms"):format(id, (Mock.RealClock() - t0) * 50))
		end
		debugprofilestop = function() return Mock.RealClock() * 1000 end
		local worst = 0
		for _ = 1, 5 do
			A().Accounts:MarkDirty()
			timerRead()
			worst = math.max(worst, A().Executor:Stats().byLabel["actions"].worst)
		end
		debugprofilestop = real
		T.log(("  worst step of 5 reads: %.1f ms"):format(worst))   -- a busy machine shows here: no limit
	end)

	it("never shows one provider before a change and another after it", function()
		local Ac, Bus = A().Actions, A().Bus
		only()
		local version = 1
		local function provider(id, order)
			Ac:Register(id, { label = "ACT_PROVIDER_BANK", order = order, events = { "VERSION_TEST" }, items = function(_, yield)
				local rows = {}
				for i = 1, 5 do
					rows[i] = { key = "k" .. i, urgency = 2, time = i, title = "version " .. version, open = function() end }
					if yield then yield() end
				end
				return rows
			end })
		end
		provider("one", 1) provider("two", 2)
		local seen = {}
		Bus:On("ACTIONS_CHANGED", function()
			local titles = {}
			for _, r in ipairs(Ac:Rows()) do titles[r.title] = true end
			local n = 0
			for title in pairs(titles) do n = n + 1 seen[title] = true end
			truthy(n <= 1, "a mix of old and new")
		end)
		for at = 1, 9 do   -- the change comes after the 1st, the 2nd, ... slice
			local t, real = 0, debugprofilestop
			debugprofilestop = function() t = t + 1 return t end
			timerRead(function(frame)
				if frame == at then version = version + 1 Bus:Emit("VERSION_TEST") end
			end)
			debugprofilestop = real
			eq(#Ac:Rows(), 10)
			eq(Ac:Rows()[1].title, "version " .. version, "the change is in the list, slice " .. at)
		end
		truthy(seen["version 2"])
	end)

	it("takes the bank requests written, decided and deleted between two slices", function()
		Mock.Advance(60)
		fill()
		only("bank")
		local by, clock = guidOf(2), workClock(0.2)
		timerRead(function(frame)
			if frame > 6 then return end
			local id = by .. ":" .. (10 + frame)
			put("bankreq", { id = id, author = by, requester = by, kind = "withdraw", status = "open", itemID = LINEN, count = frame,
				created = GetServerTime(), history = {} })
			A().Bus:Emit("STORE_CHANGED", "bankreq", id, "remote")
			local gone = guidOf(2 + frame * 2) .. ":1"
			S():Records("bankreq")[gone] = nil
			A().Bus:Emit("STORE_CHANGED", "bankreq", gone, "remote")
		end)
		clock.restore()
		eq(A().Actions.errorCount, 0)
		eq(keys(A().Actions:Rows()), keys(A().Actions:Refresh()))
		contains(keys(A().Actions:Rows()), by .. ":16")
	end)

	it("ends also while the data never stop changing: what is behind is read whole", function()
		Mock.Advance(300)   -- the login summary, which reads the list too, is over
		fill()
		only("bank", "orders")
		A().Actions.MIN_GAP = 30   -- as in the game: one read, not one after the other
		local clock = workClock(0.2)
		local n = 0
		local frames = timerRead(function()
			n = n + 1
			if n < 1000 then A().Bus:Emit("STORE_CHANGED", "bankreq", "x", "remote") end
		end)
		clock.restore()
		truthy(frames < 200, frames .. " frames")
		contains(table.concat(A().Actions:DebugLines(), "\n"), "whole after 3 tries 1")
		eq(keys(A().Actions:Rows()), keys(A().Actions:Refresh()))
	end)

	it("a record of a set the provider does not read is no change for it", function()
		local def = A().Actions.providers.bank
		local before = def.changes or 0
		A().Bus:Emit("STORE_CHANGED", "recipes", "x", "remote")
		eq(def.changes or 0, before)
		A().Bus:Emit("STORE_CHANGED", "bankreq", "x", "remote")
		eq(def.changes, before + 1)
	end)

	it("a change of guild drops the read, and the provider is not resumed", function()
		only()
		local Ac, resumed = A().Actions, 0
		Ac:Register("slow", { label = "ACT_PROVIDER_BANK", items = function(_, yield)
			for _ = 1, 3 do if yield then yield() end resumed = resumed + 1 end
			return { { key = "old", urgency = 2, time = 1, title = "of the old guild", open = function() end } }
		end })
		local t, real = 0, debugprofilestop
		debugprofilestop = function() t = t + 1 return t end
		local at
		timerRead(function(frame)
			if frame == 2 then
				at = resumed
				Ac.providers.slow = nil
				Ac:Reset()
			end
		end)
		debugprofilestop = real
		truthy(at < 3, "it was in the middle")
		eq(resumed, at); eq(#Ac:Rows(), 0)
	end)

	it("a provider that raises after a slice is skipped and recorded, the others stay", function()
		only()
		local Ac = A().Actions
		Ac:Register("bad", { label = "ACT_PROVIDER_BANK", items = function(_, yield) if yield then yield() end error("boom") end })
		Ac:Register("good", { label = "ACT_PROVIDER_BANK", items = function()
			return { { key = "k", urgency = 2, time = 1, title = "good", open = function() end } }
		end })
		timerRead()
		eq(#Ac:Rows(), 1)
		eq(Ac.errors[#Ac.errors].id, "bad"); contains(Ac.errors[#Ac.errors].message, "boom")
	end)

	it("does not read again after the pause when nothing changed since the last read", function()
		local Ac, reads = A().Actions, 0
		Ac:Register("count", { label = "ACT_PROVIDER_BANK", events = { "COUNT_TEST" }, items = function() reads = reads + 1 return {} end })
		Mock.Advance(2)
		reads = 0
		A().Bus:Emit("COUNT_TEST")
		Ac:Refresh()   -- a view opened before the timer
		Mock.Advance(2)
		eq(reads, 1)
		A().Bus:Emit("COUNT_TEST")
		Mock.Advance(2)
		eq(reads, 2)
	end)

	it("the report names the provider of the worst step, whatever else took more time", function()
		only()
		local t, real = 0, debugprofilestop
		debugprofilestop = function() return t end
		local Perf, E = A().Perf, A().Executor
		A().Actions:Register("slowpoke", { label = "ACT_PROVIDER_BANK", items = function() t = t + 12 return {} end })
		A().Actions:Register("quick", { label = "ACT_PROVIDER_BANK", items = function() t = t + 1 return {} end })
		timerRead()
		for i = 1, 30 do
			Perf.Note("timer", "Other.lua:" .. i, 500)
			E:Run("write", "other job " .. i, function() t = t + 100 end, { urgent = true })
		end
		local text = A().Diagnostics.Report()
		debugprofilestop = real
		falsy(text:find("  actions slowpoke", 1, true), "Performance has no room for it")
		matches(text, "  actions: 1 job%(s%), %d+ step%(s%), 13%.0 ms in all, worst step 13%.0 ms %(slowpoke 12%.0 ms%)")
		contains(text, "slowest read of a provider, in all its slices: slowpoke 12.0 ms, quick 1.0 ms;")
	end)
end)

describe("the groups of the accounts in slices (#686)", function()
	before_boot(function() boot(Mock) guild() end)

	local function picture()
		local out = {}
		for _, g in ipairs(A().Accounts:Groups()) do
			local m = {}
			for i, x in ipairs(g.members) do m[i] = table.concat({ x.guid, tostring(x.name), tostring(x.proof), tostring(x.hint), tostring(x.isMain) }, ",") end
			out[#out + 1] = g.id .. "=" .. table.concat(m, ";")
		end
		return table.concat(out, "\n")
	end

	-- Update as a job would run it: `between(n)` is called at every stop.
	local function update(between)
		local n = 0
		local co = coroutine.create(function() return A().Accounts:Update(function() coroutine.yield() end) end)
		local ok, result = coroutine.resume(co)
		while ok and coroutine.status(co) == "suspended" do
			n = n + 1
			if between then between(n) end
			ok, result = coroutine.resume(co)
		end
		truthy(ok, tostring(result))
		return result, n
	end

	it("gives the groups of a rebuild in one go, with many stops and one ACCOUNTS_UPDATED", function()
		Mock.Advance(60)
		fill()
		local whole = picture()
		local told = 0
		A().Bus:On("ACCOUNTS_UPDATED", function() told = told + 1 end)
		A().Accounts:MarkDirty()
		local done, stops = update()
		eq(done, true); truthy(stops > 200, stops .. " stops"); eq(told, 1)
		eq(picture(), whole); eq(told, 1, "nothing left to rebuild")
		eq(select(2, update()), 0, "up to date: nothing to do")
	end)

	it("a change meanwhile drops the rebuild and starts it again; a reader that was first wins", function()
		Mock.Advance(60)
		fill()
		picture()
		A().Accounts:MarkDirty()
		eq(update(function(n)
			if n ~= 100 then return end
			local rec = S():Records("accounts")[guidOf(1)]
			local new = {}
			for k, v in pairs(rec) do new[k] = v end
			new.main = guidOf(2)
			S():Records("accounts")[guidOf(1)] = new
			new.time = new.time + 10
			A().Bus:Emit("STORE_CHANGED", "accounts", guidOf(1), "remote")
		end), true)
		eq(A().Accounts:MainOf(guidOf(1)).guid, guidOf(2))
		A().Accounts:MarkDirty()
		local list
		update(function(n) if n == 50 then list = A().Accounts:Groups() end end)
		eq(A().Accounts:Groups(), list, "the list of the reader stays")
	end)
end)
