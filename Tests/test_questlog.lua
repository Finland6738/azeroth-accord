-- The quest log data (M16.2; SPEC-20 §3-§5, §11; SPEC-10 Q81-Q86, R32-R34): the reading of the own log (headers, hidden,
-- internal and task quests out; dailies, elite, group, ready and failed marked; collapsed headers and `part`), when the
-- record goes out (login, the 10 s and 60 s rhythm, nothing when it is the same, the empty log at login, 24 hours), the
-- trust rules (a forged record for another account's character is refused, an officer's relay is taken: the criterion
-- of M16.2), the shape and the limits, the ex-members, the share switch with its `del`, the switch `quests` off, the
-- summary `qs` of its own, the 1000-author BHELLO, and the records between clients, also with a client without the set.
-- Accord never changes the log: the mock fails the test on any such call (QST-06).
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Q() return AzerothAccord.QuestLog end
local function must(v, note) truthy(v, note) return v end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local BOB, EVE, OFF, GONE = "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-000000FF", "Player-1-00000D0D"
local NAME = { [BOB] = "Bob", [EVE] = "Eve", [OFF] = "Officer", [ALT] = "Altone", [GONE] = "Gone" }
local HOUR, DAY = 3600, 86400

-- A log with two zones, a class header, every kind of row Accord leaves out and every flag.
local LOG = {
	{ header = "Elwynn Forest" },
	{ 54, "Report to Goldshire", 5 },
	{ 62, "The Fargodeep Mine", 7, group = 0 },
	{ 7001, "Hidden tracking quest", 5, hidden = true },
	{ header = "Westfall" },
	{ 64, "The Forgotten Heirloom", 12, ready = true },
	{ 155, "The Defias Brotherhood", 14, group = 5, elite = true },
	{ 7002, "Internal quest", 12, internal = true },
	{ 7003, "Bonus objective", 12, task = true },
	{ header = "Class" },
	{ 1638, "A Warrior's Training", 10, freq = 1 },
	{ 1640, "Timed run", 10, failed = true, freq = 2 },
	{ 1700, "Scaling quest", 0, scaling = true, difficulty = 20 },
}

local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank or 3, officerRanks = 1, members = {
		{ name = "Bob", level = 30, class = "MAGE", rank = 3, guid = BOB, online = true },
		{ name = "Eve", level = 60, class = "ROGUE", rank = 3, guid = EVE, online = true },
		{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = true },
		{ name = "Altone", level = 20, class = "PRIEST", rank = 3, guid = ALT, online = false },
	} }
end

local function setup(opts)
	opts = opts or {}
	return function(M)
		M.features = { quests = opts.off ~= true }
		guild(opts.rank)
		M.questlog.Set(opts.log or LOG)
	end
end

local function own() return S():Get("quests", ME) end
local function ids(rec)
	local out = {}
	for _, e in ipairs(rec and rec.q or {}) do out[#out + 1] = e[1] end
	return table.concat(out, ",")
end
local function entry(rec, id)
	for _, e in ipairs(rec and rec.q or {}) do if e[1] == id then return e end end
	return nil
end

-- The login is done: the first QUEST_LOG_UPDATE after PLAYER_ENTERING_WORLD, then the short wait.
local function loggedIn()
	Mock.questlog.Update()
	Mock.Advance(Q().LOGIN_DELAY + 1)
end

-- The account record of a character listing `chars`, as if it had arrived.
local function account(a, chars)
	local list = {}
	for i, g in ipairs(chars) do list[i] = { guid = g } end
	S():Records("accounts")[a] = { id = a, author = a, rev = 1, time = GetServerTime(), token = "T" .. ME, chars = list }
	A().Bus:Emit("STORE_CHANGED", "accounts", a, "remote")
end

local function record(id, author, fields)
	local r = { id = id, author = author or id, rev = 1, time = GetServerTime(), q = { { 54, 5, 0, 0, 1 } },
		zn = { "Elwynn Forest" }, lc = "enUS" }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end

local function accept(rec, sender)
	return S():Accept("quests", rec, { sender = sender or NAME[rec.author], dist = "GUILD" })
end

local function noLogChanges() eq(#Mock.questlog.forbidden, 0, "Accord changed the quest log: " .. table.concat(Mock.questlog.forbidden, ", ")) end

---------------------------------------------------------------------------------------------------------------------
describe("the reading of the own quest log (SPEC-20 §3)", function()
	before_boot(setup())

	it("leaves headers, hidden, internal and task quests out, and marks the rest", function()
		local r = must(Q().Read(nil))
		local list = {}
		for _, e in ipairs(r.list) do list[#list + 1] = e[1] end
		eq(table.concat(list, ","), "54,62,64,155,1638,1640,1700", "sorted by id, the hidden and internal ones left out")
		local byId = {}
		for _, e in ipairs(r.list) do byId[e[1]] = e end
		eq(byId[54].zone, "Elwynn Forest"); eq(byId[64].zone, "Westfall"); eq(byId[1638].zone, "Class")
		eq(byId[64][4], Q().READY, "ready to turn in")
		eq(byId[155][4], Q().ELITE); eq(byId[155][3], 5, "a group of five")
		eq(byId[1638][4], Q().DAILY, "a daily")
		eq(byId[1640][4], Q().DAILY + Q().FAILED, "a weekly is marked as a daily (Q86), and it failed")
		eq(byId[1700][2], 20, "a scaling quest takes its difficulty level")
		eq(byId[54][2], 5); eq(byId[54][3], 0)
		isNil(r.part, "nothing is hidden")
		noLogChanges()
	end)

	it("keeps the quests under a collapsed header that it already knew, and says when some are unknown", function()
		local rows = {}
		for _, r in ipairs(LOG) do if not (r.hidden or r.internal or r.task) then rows[#rows + 1] = r end end
		Mock.questlog.Set(rows)
		local before = must(Q().Read(nil))
		eq(#before.list, 7)
		Mock.questlog.rows[4].collapsed = true      -- Westfall: 64 and 155 are no longer listed by the game
		local fields = Q().Fields(before, ME)
		local old = { q = fields.q, zn = fields.zn }
		local r = must(Q().Read(old))
		local byId = {}
		for _, e in ipairs(r.list) do byId[e[1]] = e end
		notNil(byId[64], "known from the own record, still on the quest")
		eq(byId[64].zone, "Westfall", "the zone of the collapsed header")
		eq(byId[155][4], Q().ELITE); eq(byId[155][3], 5)
		isNil(r.part)
		-- without the record (a new computer) the two are unknown: part
		r = must(Q().Read(nil))
		eq(#r.list, 5)
		eq(r.part, true)
		-- one accepted under the collapsed header joins
		Mock.questlog.Accept({ 160, "Note to the Mayor", 15 }, "Westfall")
		r = must(Q().Read(nil))
		notNil(r.list[#r.list] and (function() for _, e in ipairs(r.list) do if e[1] == 160 then return e end end end)())
		eq(r.part, true, "64 and 155 still unknown")
		noLogChanges()
	end)

	it("puts the headers in `zn` once each and keeps the record within its limits", function()
		local fields = Q().Fields(must(Q().Read(nil)), ME)
		deepEq(fields.zn, { "Elwynn Forest", "Westfall", "Class" })
		eq(fields.lc, "enUS")
		eq(entry(fields, 64)[5], 2)
		-- forty quests, long headers: at most 35 entries (and the game's maximum), headers dropped for the size
		local rows = {}
		for i = 1, 40 do
			if i % 2 == 1 then rows[#rows + 1] = { header = string.rep("Z", 40) .. i } end
			rows[#rows + 1] = { 1000 + i, "Q" .. i, 30 }
		end
		Mock.questlog.Set(rows)
		Mock.questlog.max = 50
		local big = Q().Fields(must(Q().Read(nil)), ME)
		eq(#big.q, 35)
		eq(big.part, 1, "five left out")
		truthy(A().Config.EstimateSize(big) <= S().SETS.quests.maxBytes)
		T.log(("quests: a record of 35 quests with 20 headers of 42 bytes and their titles is %d B estimated, %d titles kept"):format(
			A().Config.EstimateSize(big), (function() local n = 0 for _ in pairs(big.t or {}) do n = n + 1 end return n end)()))
		truthy(Q().ValidRecord({ id = ME, author = ME, rev = 1, time = 1, q = big.q, zn = big.zn, lc = big.lc, part = big.part }))
		Mock.questlog.max = 20
		eq(#Q().Fields(must(Q().Read(nil)), ME).q, 20, "the game's own maximum")
	end)

	it("cleans the header texts", function()
		eq(Q().Clean("|cffff0000Red|r  Ridge\1", 48), "Red Ridge")
		eq(Q().Clean("||", 48), nil)
		eq(#Q().Clean(string.rep("è", 40), 48), 48, "cut at a whole character")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("when the record goes out (SPEC-20 §4.4, Q83)", function()
	before_boot(setup())

	it("publishes after the first QUEST_LOG_UPDATE of the login, never before", function()
		Mock.Advance(5)
		isNil(own(), "the log may be empty before its first update")
		loggedIn()
		local rec = must(own())
		eq(ids(rec), "54,62,64,155,1638,1640,1700")
		eq(rec.rev, 1)
		noLogChanges()
	end)

	it("without a QUEST_LOG_UPDATE, publishes LOGIN_FALLBACK seconds after entering the world", function()
		Mock.Advance(Q().LOGIN_FALLBACK + Q().LOGIN_DELAY + 1)
		notNil(own())
	end)

	it("a completed or abandoned quest leaves the record at the next publication", function()
		loggedIn()
		local rev = own().rev
		Mock.Advance(Q().MIN_EVERY)
		Mock.questlog.Remove(64, true)               -- turned in
		Mock.Advance(Q().CHANGE_DELAY - 1)
		eq(own().rev, rev, "collected for 10 s")
		Mock.questlog.Accept({ 65, "The Defias Brotherhood (2)", 15 })   -- the next quest of the chain goes with it
		Mock.Advance(Q().CHANGE_DELAY + 1)
		local rec = own()
		eq(rec.rev, rev + 1, "one publication for both")
		isNil(entry(rec, 64)); notNil(entry(rec, 65))
		-- abandoned
		Mock.questlog.Remove(155)
		Mock.Advance(Q().CHANGE_DELAY + 1)
		eq(own().rev, rev + 1, "at most one publication a minute")
		Mock.Advance(Q().MIN_EVERY)
		eq(own().rev, rev + 2)
		isNil(entry(own(), 155))
		noLogChanges()
	end)

	it("publishes nothing when the log is the same, and marks the switch to ready to turn in", function()
		loggedIn()
		local rev = own().rev
		for _ = 1, 10 do
			Mock.questlog.Update()                   -- an objective's progress: nothing in the record changes
			Mock.Advance(20)
		end
		eq(own().rev, rev, "the same log goes out once")
		truthy(Q().state.stats.unchanged >= 1)
		Mock.questlog.rows[3].ready = true           -- 62 is ready to turn in: only QUEST_LOG_UPDATE says so
		Mock.questlog.Update()
		Mock.Advance(Q().READ_EVERY + Q().CHANGE_DELAY + 1)
		eq(entry(own(), 62)[4], Q().READY, "read when its window ends")
		eq(own().rev, rev + 1)
	end)

	it("at login: only a different log, a missing record or one older than 24 hours goes out", function()
		loggedIn()
		local rev = own().rev
		Mock.Relog(HOUR)
		loggedIn()
		eq(own().rev, rev, "same log an hour later: nothing")
		Mock.Relog(DAY + 60)
		loggedIn()
		eq(own().rev, rev + 1, "older than 24 hours")
		Mock.questlog.Remove(54)
		Mock.Relog(60)
		loggedIn()
		eq(own().rev, rev + 2, "changed while away")
	end)

	it("reads an empty log again after 10 and 30 seconds before it replaces a record with quests", function()
		loggedIn()
		local rev = own().rev
		local saved = Mock.questlog.rows
		Mock.questlog.Set({})
		Mock.Relog(60)
		loggedIn()
		eq(own().rev, rev, "not at once")
		Mock.Advance(8)
		Mock.questlog.rows = saved                   -- the log arrived
		Mock.Advance(3)
		eq(own().rev, rev, "the log arrived and is the same: nothing")
		eq(Q().state.loginDone, true)
		-- a log really empty goes out after the second read, as a `del`: an empty log is no record
		Mock.questlog.Set({})
		Mock.Relog(60)
		loggedIn()
		Mock.Advance(11)
		eq(own().rev, rev)
		Mock.Advance(21)
		eq(own().rev, rev + 1)
		eq(own().del, true)
		isNil(own().q)
		-- and stays one: the next login with the empty log, even a day later, sends nothing
		Mock.Relog(DAY + 60)
		loggedIn()
		Mock.Advance(40)
		eq(own().rev, rev + 1)
		eq(Q().state.last, "nothing")
	end)

	it("an empty log publishes nothing at login: no record for a character without quests", function()
		Mock.questlog.Set({})
		loggedIn()
		Mock.Advance(Q().LOGIN_FALLBACK + 5)
		isNil(own(), "nothing to share")
		eq(Q().state.last, "nothing")
		Mock.questlog.Accept({ 65, "The Defias Brotherhood (2)", 15 })   -- the first quest goes out as usual
		Mock.Advance(Q().CHANGE_DELAY + 1)
		eq(ids(must(own())), "65")
		noLogChanges()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the trust rules (QREC-01..QREC-05)", function()
	before_boot(setup())

	it("refuses a forged record for another account's character, and takes an officer's relay", function()
		-- Eve, a member, sends a record that says Bob wrote it
		local ok, why = accept(record(BOB), "Eve")
		falsy(ok); eq(why, "relay")
		-- Eve writes a record for Bob's character with herself as the author
		ok, why = accept(record(BOB, EVE), "Eve")
		falsy(ok); eq(why, "owner")
		isNil(S():Get("quests", BOB))
		-- Bob himself, and an officer relaying Bob's record
		truthy(accept(record(BOB), "Bob"))
		truthy(accept(record(BOB, BOB, { rev = 2 }), "Officer"), "an officer's relay keeps the author")
		eq(S():Get("quests", BOB).rev, 2)
		-- an alt of the account writes for its own character
		account(ME, { ME, ALT }); account(ALT, { ME, ALT })
		truthy(accept(record(ALT, ALT), "Altone"))
	end)

	it("refuses a record out of shape, whole", function()
		local function shape(fields)
			local ok, why = accept(record(BOB, BOB, fields), "Bob")
			falsy(ok, "accepted")
			return why
		end
		eq(shape({ q = { { 54, 5, 0, 0, 2 } } }), "shape", "z beyond zn")
		eq(shape({ q = { { 54, 5, 0, 0, 1 }, { 54, 5, 0, 0, 1 } } }), "shape", "the same quest twice")
		eq(shape({ q = { { 54, 0, 0, 0, 1 } } }), "shape", "level 0")
		eq(shape({ q = { { 54, 5, 41, 0, 1 } } }), "shape", "a group of 41")
		eq(shape({ q = { { 54, 5, 0, 16, 1 } } }), "shape", "unknown flags")
		eq(shape({ q = { { 54, 5, 0, 0, 1, 9 } } }), "shape", "a sixth number")
		eq(shape({ q = { { 54.5, 5, 0, 0, 1 } } }), "shape")
		eq(shape({ zn = { "Elwynn|cffff0000" } }), "shape", "a | in a header")
		eq(shape({ zn = { string.rep("x", 49) } }), "shape", "a header of 49 bytes")
		eq(shape({ lc = "english" }), "shape")
		eq(shape({ part = 2 }), "shape")
		eq(shape({ t = { [54] = "a|ttitle" } }), "shape")
		eq(shape({ del = true }), "shape", "a withdrawal carries nothing else")
		local many = {}
		for i = 1, 36 do many[i] = { i, 5, 0, 0, 0 } end
		eq(shape({ q = many }), "shape", "36 entries")
		local big, titles = {}, {}
		for i = 1, 35 do big[i] = { 100000 + i, 60, 40, 15, 1 } titles[100000 + i] = string.rep("t", 95) .. i % 10 end
		local zones = {}
		for i = 1, 25 do zones[i] = string.rep("y", 47) .. string.char(64 + i) end
		eq(shape({ q = big, zn = zones, t = titles }), "size")
		truthy(accept({ id = BOB, author = BOB, rev = 2, time = GetServerTime(), del = true }, "Bob"), "a withdrawal")
	end)

	it("takes at most PER_HOUR revisions of a character in an hour", function()
		for i = 1, Q().PER_HOUR do truthy(accept(record(BOB, BOB, { rev = i }), "Bob"), "rev " .. i) end
		local ok, why = accept(record(BOB, BOB, { rev = Q().PER_HOUR + 1 }), "Bob")
		falsy(ok); eq(why, "rate")
		Mock.Advance(HOUR + 1)
		truthy(accept(record(BOB, BOB, { rev = Q().PER_HOUR + 2 }), "Bob"))
	end)

	it("refuses a character that is not in the guild, and removes one that left on a complete roster only", function()
		local ok, why = accept(record(GONE, GONE), "Officer")
		falsy(ok); eq(why, "left")
		truthy(accept(record(BOB), "Bob"))
		truthy(accept(record(EVE), "Eve"))
		-- a partial roster removes nobody
		local members = Mock.guild.members
		table.remove(members, 1)                     -- Bob left
		local count = GetNumGuildMembers
		GetNumGuildMembers = function() return #members + 5, 1, 1 end
		Mock.Fire("GUILD_ROSTER_UPDATE")
		Mock.Advance(A().Roster.BACKGROUND_DELAY + 1)
		A().Roster:Build()
		notNil(S():Get("quests", BOB), "partial: kept")
		ok, why = accept(record(BOB, BOB, { rev = 2 }), "Officer")
		falsy(ok); eq(why, "wait", "with a partial roster the record waits")
		GetNumGuildMembers = count
		A().Store:RosterChanged()
		A().Roster:Build()
		isNil(S():Get("quests", BOB), "a complete roster without Bob: gone")
		notNil(S():Get("quests", EVE))
		ok, why = accept(record(BOB, BOB, { rev = 3 }), "Officer")
		falsy(ok); eq(why, "left")
		isNil(Q():Of(BOB))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the share switch (SPEC-20 §5, Q85)", function()
	before_boot(setup())

	it("off: one del for every character of the account, then nothing is read or published; on: at once", function()
		account(ME, { ME, ALT }); account(ALT, { ME, ALT })
		loggedIn()
		truthy(accept(record(ALT, ALT), "Altone"))
		local reads = Q().state.stats.reads
		A().SettingsModel.Set("shareQuests", false)
		Mock.Advance(Q().SWITCH_DELAY + 1)
		eq(own().del, true); isNil(own().q)
		eq(S():Get("quests", ALT).del, true, "the alt's record too")
		eq(S():Get("quests", ALT).author, ME)
		local rev = own().rev
		Mock.questlog.Accept({ 66, "Elmore's Task", 10 })
		Mock.Advance(Q().MIN_EVERY + Q().CHANGE_DELAY + 1)
		eq(own().rev, rev, "nothing more")
		eq(Q().state.stats.reads, reads, "not even read")
		isNil(Q():Of(ME))
		-- the others are still seen
		truthy(accept(record(BOB), "Bob"))
		notNil(Q():Of(BOB))
		A().SettingsModel.Set("shareQuests", true)
		Mock.Advance(Q().SWITCH_DELAY + 1)
		eq(own().rev, rev + 1)
		notNil(entry(own(), 66))
	end)

	it("has its row in What I share and its switch in Settings", function()
		loggedIn()
		local row
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "quests" then row = r end end
		must(row)
		eq(row.switch, "shareQuests"); eq(row.on, true)
		contains(table.concat(row.lines, "\n"), "Quests in the log: 7")
		contains(table.concat(row.lines, "\n"), "Report to Goldshire (level 5)")
		contains(table.concat(row.lines, "\n"), "Never your objectives")
		truthy(A().SettingsModel.Visible("shareQuests"))
		truthy(A().ShareModel.SetSwitch("shareQuests", false))
		Mock.Advance(Q().SWITCH_DELAY + 1)
		for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "quests" then row = r end end
		eq(row.on, false); notNil(row.note)
		contains(table.concat(row.lines, "\n"), "Withdrawn")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch `quests` off", function()
	before_boot(setup({ off = true }))

	it("reads, writes, accepts and sends nothing, and shows nothing", function()
		loggedIn()
		Mock.Advance(Q().LOGIN_FALLBACK + 5)
		isNil(own())
		eq(Q().state.stats.reads, 0)
		local ok, why = accept(record(BOB), "Bob")
		falsy(ok); eq(why, "set")
		isNil(S():Put("quests", ME, { q = {} }))
		falsy(A().SettingsModel.Visible("shareQuests"))
		for _, r in ipairs(A().ShareModel.Describe()) do falsy(r.id == "quests") end
		local sent = {}
		local original = A().Transport.Send
		A().Transport.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		A().Sync:SendHello()
		A().Transport.Send = original
		for _, msg in ipairs(sent) do isNil(msg.qs, "no summary field"); isNil(msg.qsb) end
		contains(table.concat(Q():DebugLines(), "\n"), "Quest logs: off")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the summary `qs` (SPEC-20 §11.2, Q82)", function()
	before_boot(setup())

	it("is a kind of its own, sent even empty, with four blocks in a BHELLO", function()
		eq(S().SummaryKind("quests"), "quests")
		local kind
		for _, k in ipairs(A().Sync.OWN) do if k.kind == "quests" then kind = k end end
		must(kind)
		eq(kind.field, "qs"); eq(kind.bfield, "qsb"); eq(kind.blocks, 4); eq(kind.prefix, ">")
		local seen = {}
		for _, k in ipairs(A().Sync.OWN) do
			falsy(seen[k.prefix], "prefix used twice"); seen[k.prefix] = true
		end
		for _, used in ipairs({ "+", "#", "%", "$", "&", "~", "^" }) do falsy(seen[used], used) end
		local sent = {}
		local original = A().Transport.Send
		A().Transport.Send = function(self, dist, msg, opts)
			sent[#sent + 1] = msg
			return original(self, dist, msg, opts)
		end
		A().Sync:SendHello()
		A().Transport.Send = original
		local hello
		for _, msg in ipairs(sent) do if msg.t == "HELLO" then hello = msg end end
		must(hello)
		eq(hello.qs, "", "sent empty")
		loggedIn()
		eq(A().Sync.GroupName("quests", ME), ">" .. ME)
	end)

	it("keeps the BHELLO of a guild of 1000 authors, every one with a quest log, within the limit", function()
		local Sy, groups = A().Sync, {}
		for i = 1, 1000 do
			local guid = ("Player-1-%08X"):format(0x50000 + i)
			groups[guid] = { key = Sy.KeyOf(guid), d = i * 7919 % 16777216, t = 1767225600 + i, author = guid }
			local function add(name, extra)
				groups[name] = { key = Sy.KeyOf(name), d = i * 104729 % 16777216, t = 1767225600 + i, author = guid, extra = extra }
			end
			for _, k in ipairs({ { true, Sy.ExtraName, 1000 }, { "hb", Sy.HandbookName, 12 }, { "rc", Sy.CatalogueName, 12 },
				{ "ec", Sy.EconName, 300 }, { "mn", Sy.MentorName, 40 }, { "bt", Sy.BulletinName, 20 },
				{ "au", Sy.AuctionName, 30 } }) do
				if i <= k[3] then add(k[2](guid), k[1]) end
			end
			for _, k in ipairs(Sy.OWN) do
				if k.kind == "quests" or i <= 40 then add(Sy.OwnName(k.kind, guid), k.field) end
			end
		end
		local msg = { b = Sy:EncodeBlocks(groups), cb = Sy:EncodeBlocks(groups, true), hbb = Sy:EncodeBlocks(groups, "hb"),
			rcb = Sy:EncodeBlocks(groups, "rc"), ecb = Sy:EncodeBlocks(groups, "ec"), mnb = Sy:EncodeBlocks(groups, "mn"),
			btb = Sy:EncodeBlocks(groups, "bt"), aub = Sy:EncodeBlocks(groups, "au"), n = 1000, av = "0.16.0", j = 1, rs = 1 }
		for _, k in ipairs(Sy.OWN) do msg[k.bfield] = Sy:EncodeBlocks(groups, k.field) end
		eq(#msg.qsb, 12)
		local wire = A().Codec:Encode("BHELLO", msg)
		local without = {}
		for k, v in pairs(msg) do if k ~= "qsb" then without[k] = v end end
		local before = #A().Codec:Encode("BHELLO", without)
		T.log(("quests: a BHELLO of 1000 authors with every summary is %d B, %d B without qsb"):format(#wire, before))
		truthy(#wire <= 640, "BHELLO " .. #wire)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the debug lines", function()
	before_boot(setup())

	it("count without names, titles or headers", function()
		loggedIn()
		truthy(accept(record(BOB), "Bob"))
		accept(record(BOB), "Eve")
		local text = A().Diagnostics.Report()
		contains(text, "Quest logs: on; 2 record(s) held, 2 character(s)")
		contains(text, "refused: relay 1")
		falsy(text:find("Goldshire", 1, true)); falsy(text:find("Elwynn", 1, true)); falsy(text:find(BOB, 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Between clients (SPEC-20 §4.5, §11.3): a quest accepted by one member reaches the others; a client without the set
-- (a v0.15.0, or the switch off) keeps the summaries of before and refuses nothing; a new client gets the logs of
-- characters that are offline from the officer.
describe("the quest logs between clients", function()
	it("reach the guild, also for offline characters, and nothing reaches a client without the set", function()
		local N = 6
		local sim = Sim.new{ clients = N, officers = { 1 }, offline = { N - 1 }, latency = { 0.05, 0.5 }, seed = 161,
			accounts = true, setup = function(M, i)
				M.features = { quests = i ~= N }
				M.questlog.Set({ { header = "Durotar" }, { 800 + i, "Quest " .. i, 5 + i } })
			end }
		sim:setStep(0.5)
		for i = 1, N do sim:client(i).Mock.questlog.Update() end
		sim:advance(120)
		local first = sim:client(1):addon()
		for i = 2, N - 2 do
			eq(sim:client(i):addon().Store:Count("quests"), N - 2, "client " .. i)
		end
		-- client 3 accepts a quest: it reaches the others at the next publication
		local three = sim:client(3)
		sim:advance(60)
		three.Mock.questlog.Accept({ 900, "Shared quest", 8 })
		sim:advance(20)
		for i = 1, N - 2 do
			local rec = sim:client(i):addon().Store:Get("quests", Sim.guidOf(3))
			truthy(rec and entry(rec, 900), "client " .. i .. " sees the new quest")
		end
		-- client 3 logs out: it stays with its quests; the one that was away gets it from the officer
		three:logout()
		sim:advance(30)
		sim:client(N - 1):login()
		sim:client(N - 1).Mock.questlog.Update()
		truthy(sim:advanceUntil(function()
			local rec = sim:client(N - 1):addon().Store:Get("quests", Sim.guidOf(3))
			return rec ~= nil and entry(rec, 900) ~= nil
		end, 30 * 60), "the one that was away")
		eq(sim:client(N):addon().Store:Count("quests"), 0)
		eq(first.Sync:EncodeSummary(), sim:client(N):addon().Sync:EncodeSummary(), "the summary of a client without it")
		for i = 1, N do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
		for i = 1, N do eq(#sim:client(i).Mock.questlog.forbidden, 0) end
	end)
end)
