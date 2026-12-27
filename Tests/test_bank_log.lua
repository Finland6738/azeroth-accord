-- Bank logs, donations and the money over time (M5.4; SPEC-08 BANK-10..BANK-12, ADR 0009 rule 3): the logs are captured at the
-- vault, merged over time and over guildmates without duplicates, the donations are counted per account, and the money keeps
-- a history. Includes the view modes and the network simulator.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function Log() return AzerothAccord.BankLog end
local function V() return AzerothAccord.BankView end

local ME, BOB, BOBALT, ANN, OFF = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000A44", "Player-1-00000C0C"
local LINEN, POTION = 2589, 118
local HOUR, DAY = 3600, 86400

local function guild(rank)
	Mock.guild.Set{ name = "Accord", myRank = rank or 3, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
		{ name = "Bobalt", level = 20, class = "WARRIOR", rank = 4, guid = BOBALT },
		{ name = "Ann", level = 55, class = "PRIEST", rank = 3, guid = ANN },
		{ name = "Boss", level = 60, class = "PRIEST", rank = 1, guid = OFF },
	} }
end

local function account(guid, chars, token)
	local list = {}
	for i, g in ipairs(chars) do list[i] = { guid = g, name = "C" .. i } end
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = token, chars = list, main = chars[1] }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

-- A game item-log row: { kind, name, itemID, count, tab1, tab2, years, months, days, hours }
local function row(kind, name, item, count, days, hours) return { kind, name, item, count, nil, nil, 0, 0, days or 0, hours or 0 } end

local function setVault(tabs, moneyLog)
	Mock.bank.tabs = tabs
	Mock.bank.money = 500000
	Mock.bank.moneyLog = moneyLog or {}
end

local function openVault(seconds)
	Mock.bank.Open()
	Mock.Advance(seconds or 40)
	Mock.bank.Close()
	Mock.Advance(1)
end

local function logRec(author, tab, entries, extra)
	local id = author .. ":log:" .. tab
	local rec = { id = id, author = author, rev = 1, time = GetServerTime(), kind = "log", tab = tab, rank = tab > 0 and 3 or nil,
		e = Log().Encode(entries), n = #entries }
	for k, v in pairs(extra or {}) do rec[k] = v end
	S():Records("bank")[id] = rec
	return rec
end

local function entry(kind, name, item, count, t) return { kind = kind, name = name, itemID = item, count = count, t = t } end

describe("entries: time, text and merge", function()
	before_boot(function() guild() end)

	it("rounds the time as coarsely as the age", function()
		local at = 1000 * DAY + 1234
		eq(Log().Bucket(at, 0, 0, 0, 2), math.floor((at - 2 * HOUR) / HOUR) * HOUR, "hours within two days")
		eq(Log().Bucket(at, 0, 0, 3, 5) % DAY, 0, "a day beyond two days")
		eq(Log().Bucket(at, 0, 3, 0, 0) % (7 * DAY), 0, "a week beyond two months")
		eq(Log().Bucket(at, nil, nil, nil, nil), math.floor(at / HOUR) * HOUR, "no age: now")
	end)

	it("round-trips entries as text, sorted newest first, and refuses what is not text of entries", function()
		local list = { entry("deposit", "Bob", LINEN, 20, 3600), entry("withdraw", "Ann", POTION, 3, 7200), entry("deposit", "Bob", 0, 10000, 3600) }
		local text = Log().Encode(list)
		local back = Log().Decode(text)
		eq(#back, 3); eq(back[1].t, 7200); eq(back[1].name, "Ann")
		deepEq(Log().Decode(""), {})
		eq(select(2, Log().Decode(7)), "shape")
		eq(select(2, Log().Decode(("x"):rep(10000))), "size")
		eq(select(2, Log().Decode("deposit,Bob,1,2")), "entry")
		eq(select(2, Log().Decode("deposit,,1,2,3")), "entry", "a name is needed")
		eq(select(2, Log().Decode("dep osit,Bob,1,2,3")), "entry")
		local many = {}
		for i = 1, 151 do many[i] = ("deposit,Bob,1,%d,%d"):format(i, i) end
		eq(select(2, Log().Decode(table.concat(many, ";"))), "count")
	end)

	it("merges the same events once, even when their times differ by one bucket", function()
		local a = { entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("withdraw", "Ann", POTION, 1, 8 * HOUR) }
		local b = { entry("deposit", "Bob", LINEN, 20, 11 * HOUR), entry("deposit", "Ann", LINEN, 5, 12 * HOUR) }
		local m = Log().Merge(a, b)
		eq(#m, 3)
		local count = 0
		for _, e in ipairs(m) do if e.name == "Bob" then count = count + 1 end end
		eq(count, 1, "the deposit of Bob seen in both captures is one entry")
		eq(#Log().Merge(a, a), 2, "merging a capture with itself changes nothing")
	end)

	it("two identical events in one capture are two; the other capture does not make them four", function()
		local twice = { entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("deposit", "Bob", LINEN, 20, 10 * HOUR) }
		local once = { entry("deposit", "Bob", LINEN, 20, 10 * HOUR) }
		eq(#Log().Merge(twice, once), 2)
		eq(#Log().Merge(once, twice), 2)
		eq(#Log().Merge(twice, twice), 2)
	end)

	it("different counts, names, items or hours are different events", function()
		local a = { entry("deposit", "Bob", LINEN, 20, 10 * HOUR) }
		eq(#Log().Merge(a, { entry("deposit", "Bob", LINEN, 21, 10 * HOUR) }), 2)
		eq(#Log().Merge(a, { entry("deposit", "Ann", LINEN, 20, 10 * HOUR) }), 2)
		eq(#Log().Merge(a, { entry("deposit", "Bob", POTION, 20, 10 * HOUR) }), 2)
		eq(#Log().Merge(a, { entry("withdraw", "Bob", LINEN, 20, 10 * HOUR) }), 2)
		eq(#Log().Merge(a, { entry("deposit", "Bob", LINEN, 20, 14 * HOUR) }), 2, "four hours apart")
	end)

	it("gives the same result whichever list comes first", function()
		local a = { entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("deposit", "Bob", LINEN, 20, 30 * HOUR) }
		local b = { entry("deposit", "Bob", LINEN, 20, 11 * HOUR), entry("deposit", "Bob", LINEN, 20, 50 * HOUR) }
		eq(Log().Encode(Log().Merge(a, b)), Log().Encode(Log().Merge(b, a)))
	end)

	it("many copies merged at once give what merging them one after another gives", function()
		local lists = {
			{ entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("withdraw", "Ann", POTION, 1, 2 * DAY) },
			{ entry("deposit", "Bob", LINEN, 20, 11 * HOUR), entry("deposit", "Ann", LINEN, 5, 12 * HOUR) },
			{ entry("deposit", "Bob", LINEN, 20, 30 * HOUR), entry("withdraw", "Ann", POTION, 1, 3 * DAY) },
		}
		local one = {}
		for _, list in ipairs(lists) do one = Log().Merge(one, list) end
		local all = Log().MergeAll(lists, 1)
		eq(Log().Encode(all), Log().Encode(one))
		eq(all[1].tab, 1)
	end)

	it("the merged log is made again only when a record of it changes", function()
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, 10 * HOUR) })
		logRec(ANN, 0, { entry("deposit", "Ann", 0, 500, 10 * HOUR) })
		local made, mergeAll = 0, Log().MergeAll
		Log().MergeAll = function(...) made = made + 1 return mergeAll(...) end
		eq(#Log():Entries(), 2)
		eq(made, 2, "one per log")
		local list = Log():Entries()
		eq(made, 2, "the same records: kept")
		table.remove(list)
		eq(#Log():Entries(), 2, "the list is the caller's")
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, 10 * HOUR), entry("withdraw", "Bob", POTION, 1, 11 * HOUR) })
		eq(#Log():Entries(), 3)
		eq(made, 4, "a record changed: made again")
		S():Records("bank")[BOB .. ":log:1"].del = true
		eq(#Log():Entries(), 1, "a record removed")
		Log().MergeAll = mergeAll
	end)

	it("a log record is valid with its own id, a tab 0..8 and entries that decode", function()
		local rec = logRec(ME, 1, { entry("deposit", "Bob", LINEN, 20, 3600) })
		truthy(A().Bank.ValidRecord(rec))
		falsy(A().Bank.ValidRecord(logRec(ME, 1, {}, { id = BOB .. ":log:1" })))
		falsy(A().Bank.ValidRecord(logRec(ME, 1, {}, { e = "junk" })))
		falsy(A().Bank.ValidRecord(logRec(ME, 1, {}, { tab = 9, id = ME .. ":log:9" })))
		truthy(A().Bank.ValidRecord(logRec(ME, 0, {})))
		local many = {}
		for i = 1, 150 do many[i] = entry("deposit", "Bobbybobbyname", LINEN, i, i * 3600) end
		local big = logRec(ME, 2, many)
		truthy(A().Bank.ValidRecord(big))
		truthy(AzerothAccord.Config.EstimateSize(big) < S().SETS.bank.maxBytes, "150 entries fit a record: " .. AzerothAccord.Config.EstimateSize(big))
	end)
end)

describe("the capture of the logs", function()
	before_boot(function()
		guild(3)
		Mock.bank.tabs = nil
	end)

	local function tabs(log)
		return { { name = "Consumables", items = { [1] = { itemID = LINEN, count = 20 } }, log = log }, { name = "Gear", items = {}, log = {} } }
	end

	it("reads the item logs and the money log at the open vault and publishes one record each", function()
		setVault(tabs({ row("deposit", "Bob", LINEN, 20, 0, 2), row("withdraw", "Ann", POTION, 3, 1, 4) }),
			{ { "deposit", "Bob", 25000, 0, 0, 0, 3 }, { "repair", "Ann", 500, 0, 0, 1, 0 } })
		openVault()
		local item = S():Get("bank", ME .. ":log:1")
		notNil(item); eq(item.kind, "log"); eq(item.tab, 1); eq(item.n, 2); eq(item.rank, 3)
		isNil(item.restricted)
		local money = S():Get("bank", ME .. ":log:0")
		notNil(money); eq(money.n, 2); isNil(money.rank)
		isNil(S():Get("bank", ME .. ":log:2"), "an empty log is not published")
		local entries = Log():Entries()
		eq(#entries, 4)
		eq(A().Compat:Feature("bankLogs"), "available")
	end)

	it("a second visit adds to the history, and entries seen twice stay one", function()
		setVault(tabs({ row("deposit", "Bob", LINEN, 20, 0, 2), row("withdraw", "Ann", POTION, 3, 0, 5) }))
		openVault()
		eq(#Log():Entries({ tab = 1 }), 2)
		Mock.Advance(2 * HOUR)
		-- the game forgot the oldest one and shows a new one; the other is now 2 hours older
		Mock.bank.tabs[1].log = { row("deposit", "Bob", LINEN, 20, 0, 4), row("deposit", "Cat", POTION, 1, 0, 0) }
		openVault()
		local entries = Log():Entries({ tab = 1 })
		eq(#entries, 3, "Ann's withdrawal is kept beyond the game's own history; Bob's deposit is not counted twice")
		local names = {}
		for _, e in ipairs(entries) do names[#names + 1] = e.name end
		table.sort(names)
		deepEq(names, { "Ann", "Bob", "Cat" })
	end)

	it("an unchanged log is not published again", function()
		setVault(tabs({ row("deposit", "Bob", LINEN, 20, 0, 2) }))
		openVault()
		local rev = S():Get("bank", ME .. ":log:1").rev
		openVault()
		eq(S():Get("bank", ME .. ":log:1").rev, rev)
	end)

	it("the log of a tab read by an officer is restricted, the money log is not", function()
		Mock.guild.Set{ name = "Accord", myRank = 1, members = {} }
		A().Role:Refresh()
		setVault(tabs({ row("deposit", "Bob", LINEN, 20, 0, 2) }), { { "deposit", "Bob", 100, 0, 0, 0, 1 } })
		openVault()
		eq(S():Get("bank", ME .. ":log:1").restricted, true)
		isNil(S():Get("bank", ME .. ":log:0").restricted)
	end)

	it("asks for the money log with the tab number after the last item tab, one query at a time", function()
		local asked = {}
		local original = QueryGuildBankLog
		QueryGuildBankLog = function(tab) asked[#asked + 1] = tab return original(tab) end
		setVault(tabs({ row("deposit", "Bob", LINEN, 20, 0, 2) }), { { "deposit", "Bob", 100, 0, 0, 0, 1 } })
		openVault()
		deepEq(asked, { 1, 2, 7 })
		QueryGuildBankLog = original
	end)

	it("keeps at most 150 entries per record, the newest", function()
		local log = {}
		for i = 1, 90 do log[i] = row("deposit", "Bob", LINEN, i, 0, 1 + i % 40) end
		setVault(tabs(log))
		openVault()
		Mock.bank.tabs[1].log = {}
		for i = 1, 90 do Mock.bank.tabs[1].log[i] = row("deposit", "Ann", POTION, i, 3, 1 + i % 20) end
		openVault()
		eq(S():Get("bank", ME .. ":log:1").n, 150)
	end)
end)

describe("the merged log of the guild", function()
	before_boot(function() guild(3) end)

	it("merges what two guildmates read, once", function()
		local t = GetServerTime() - 10 * HOUR
		t = math.floor(t / HOUR) * HOUR
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, t), entry("withdraw", "Ann", POTION, 3, t - 5 * HOUR) })
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 20, t + HOUR), entry("deposit", "Cat", POTION, 1, t + 2 * HOUR) })
		local entries = Log():Entries()
		eq(#entries, 3)
		eq(entries[1].name, "Cat"); eq(entries[1].tab, 1)
	end)

	it("says which guildmates' records have each entry (#521)", function()
		local t = math.floor((GetServerTime() - 10 * HOUR) / HOUR) * HOUR
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, t), entry("withdraw", "Ann", POTION, 3, t - 5 * HOUR) })
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 20, t + HOUR), entry("deposit", "Cat", POTION, 1, t + 2 * HOUR) })
		local byName = {}
		for _, e in ipairs(Log():Entries()) do byName[e.name .. e.kind] = e end
		eq(#byName["Bobdeposit"].by, 2)                 -- the same event in two records: two witnesses, one entry
		eq(#byName["Annwithdraw"].by, 1); eq(byName["Annwithdraw"].by[1], BOB)
		eq(#byName["Catdeposit"].by, 1); eq(byName["Catdeposit"].by[1], ANN)
		eq(Log().SeenBy(byName["Bobdeposit"]).n, 2)
		local one = Log().SeenBy(byName["Catdeposit"])
		eq(one.n, 1); eq(one.names[1], "Ann")
	end)

	it("two equal events: each one has the witnesses of the lists that have it", function()
		local t = math.floor((GetServerTime() - 10 * HOUR) / HOUR) * HOUR
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 5, t), entry("deposit", "Bob", LINEN, 5, t) })
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 5, t) })
		local entries = Log():Entries()
		eq(#entries, 2)
		table.sort(entries, function(a, b) return #a.by > #b.by end)
		eq(#entries[1].by, 2); eq(#entries[2].by, 1); eq(entries[2].by[1], BOB)
	end)

	it("the characters of one account are one witness", function()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		local t = math.floor((GetServerTime() - 10 * HOUR) / HOUR) * HOUR
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 5, t) })
		logRec(BOBALT, 1, { entry("deposit", "Bob", LINEN, 5, t) })
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 5, t) })
		local e = Log():Entries()[1]
		eq(#e.by, 3)
		eq(Log().SeenBy(e).n, 2)
	end)

	it("a witness the roster does not know is counted, not named", function()
		local t = math.floor((GetServerTime() - 10 * HOUR) / HOUR) * HOUR
		logRec("Player-1-0000FFFF", 1, { entry("deposit", "Bob", LINEN, 5, t) })
		local seen = Log().SeenBy(Log():Entries()[1])
		eq(seen.n, 1); eq(#seen.names, 0); eq(seen.more, 1)
	end)

	it("a log of a tab above this rank is not shown, the money log is", function()
		logRec(OFF, 2, { entry("deposit", "Bob", LINEN, 20, 3600) }, { rank = 1, restricted = true })
		logRec(OFF, 3, { entry("deposit", "Bob", LINEN, 20, 7200) }, { rank = 2 })
		logRec(OFF, 0, { entry("deposit", "Bob", 0, 100, 3600) })
		local entries = Log():Entries()
		eq(#entries, 1); eq(entries[1].tab, 0)
	end)

	it("an officer sees every log", function()
		Mock.guild.Set{ name = "Accord", myRank = 1, members = {} }
		A().Role:Refresh()
		logRec(OFF, 2, { entry("deposit", "Bob", LINEN, 20, 3600) }, { rank = 1, restricted = true })
		eq(#Log():Entries(), 1)
	end)
end)

describe("donations per account", function()
	before_boot(function() guild(3) end)

	local now
	local function world()
		now = GetServerTime()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		account(ANN, { ANN }, "ANNTOKEN")
		logRec(BOB, 1, {
			entry("deposit", "Bob", LINEN, 20, now - 2 * DAY), entry("deposit", "Bobalt", LINEN, 30, now - 3 * DAY),
			entry("deposit", "Ann", POTION, 5, now - 40 * DAY), entry("withdraw", "Ann", POTION, 50, now - 1 * DAY),
			entry("deposit", "Gone", LINEN, 100, now - 200 * DAY),
		})
		logRec(BOB, 0, {
			entry("deposit", "Bob", 0, 50000, now - 5 * DAY), entry("deposit", "Ann", 0, 80000, now - 100 * DAY),
			entry("repair", "Ann", 0, 999999, now - 1 * DAY), entry("deposit", "Bobalt", 0, 25000, now - 10 * DAY),
		})
	end

	it("counts the deposits of an account's characters together, 30 days first", function()
		world()
		local rows = Log():Donations({ window = "d30" })
		eq(#rows, 1)
		eq(rows[1].name, "Bob"); eq(rows[1].gold, 75000); eq(rows[1].items, 50); eq(rows[1].deposits, 4)
		eq(rows[1].place, 1)
	end)

	it("a year and all the time add the older deposits, and withdrawals and repairs never count", function()
		world()
		local year = Log():Donations({ window = "d365", sort = "gold" })
		eq(#year, 3)
		eq(year[1].name, "Ann"); eq(year[1].gold, 80000); eq(year[1].items, 5)
		eq(year[2].name, "Bob")
		eq(year[3].name, "Gone"); isNil(year[3].classFile, "somebody who left is listed by name")
		local ordered = Log():Donations({ window = "all", sort = "items" })
		eq(ordered[1].name, "Gone"); eq(ordered[1].items, 100)
	end)

	it("a tie shares the place", function()
		now = GetServerTime()
		account(BOB, { BOB }, "B"); account(ANN, { ANN }, "A")
		logRec(BOB, 0, { entry("deposit", "Bob", 0, 100, now - DAY), entry("deposit", "Ann", 0, 100, now - DAY) })
		local rows = Log():Donations({ window = "all" })
		eq(rows[1].place, 1); eq(rows[2].place, 1)
	end)

	it("is visible to every member, or to officers only with the one switch (SPEC-10 Q5)", function()
		world()
		truthy(Log().DonationsVisible())
		Log().DONATIONS_VISIBLE_TO = "officers"
		falsy(Log().DonationsVisible())
		falsy(V().modes.donations.available())
		Log().DONATIONS_VISIBLE_TO = "everyone"
	end)
end)

describe("M37.1: how many players saw each deposit", function()
	before_boot(function() guild(3) end)

	local function at(hoursAgo) return math.floor((GetServerTime() - hoursAgo * HOUR) / HOUR) * HOUR end

	it("counts the deposits seen by two players, by one officer and by one other player", function()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, at(10)), entry("deposit", "Cat", POTION, 1, at(20)),
			entry("withdraw", "Ann", POTION, 3, at(15)), entry("deposit", "Bob", LINEN, 3, at(31 * 24)) })
		logRec(BOBALT, 1, { entry("deposit", "Cat", POTION, 1, at(20)) })      -- the same player as Bob
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 20, at(10)) })          -- a second player for the linen
		logRec(OFF, 0, { entry("deposit", "Bob", 0, 10000, at(5)) })            -- money, seen by the officer only
		local n = Log():WitnessCounts()
		eq(n.total, 3); eq(n.two, 1); eq(n.officer, 1); eq(n.one, 1)
		local text = table.concat(Log():DebugLines(), "\n")
		matches(text, "deposits of the last 30 days: 3; seen by two or more players 1, by one officer only 1, by one other player only 1")
		falsy(text:find("Bob", 1, true)); falsy(text:find("Player-", 1, true))
	end)

	it("takes an account with an officer's character as an officer's", function()
		account(OFF, { OFF, BOBALT }, "OFFTOKEN"); account(BOBALT, { BOBALT, OFF }, "OFFTOKEN")
		logRec(BOBALT, 1, { entry("deposit", "Bob", LINEN, 20, at(10)) })
		local n = Log():WitnessCounts()
		eq(n.officer, 1); eq(n.one, 0)
	end)

	it("is pure over the entries: no witness, no count", function()
		local rows = {
			{ kind = "deposit", count = 1, t = 100, by = { "a", "a2" } }, { kind = "deposit", count = 1, t = 100, by = { "a", "b" } },
			{ kind = "deposit", count = 1, t = 100, by = { "o" } }, { kind = "deposit", count = 1, t = 99, by = { "b" } },
			{ kind = "deposit", count = 1, t = 100 }, { kind = "repair", count = 1, t = 100, by = { "a" } },
		}
		local n = Log().Witnessed(rows, 100, function(g) return g == "a2" and "a" or g end, function(k) return k == "o" end)
		deepEq(n, { total = 3, two = 1, officer = 1, one = 1 })
	end)

	it("does not count in combat", function()
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, at(10)) })
		Mock.world.inCombat = true
		local text = table.concat(Log():DebugLines(), "\n")
		Mock.world.inCombat = false
		matches(text, "who saw each deposit: not counted in combat")
		falsy(text:find("deposits of the last", 1, true))
	end)

	it("says nothing about deposits without a guild", function()
		Mock.guild.Leave()
		falsy(table.concat(Log():DebugLines(), "\n"):find("deposits", 1, true))
	end)
end)
describe("M37.3: which deposits count", function()
	before_boot(function() guild(3) end)

	local function later() Mock.SetServerTime(Log().CONFIRM_FROM + 30 * DAY) end
	local function at(hoursAgo) return math.floor((GetServerTime() - hoursAgo * HOUR) / HOUR) * HOUR end
	local function donations(sort) return Log():Donations({ window = "all", sort = sort }) end
	local function named(rows)
		local out = {}
		for _, r in ipairs(rows) do out[r.name] = r end
		return out
	end
	local function dep(name, copper, t) return entry("deposit", name, 0, copper, t) end

	it("the fixed day is the start of 2026-12-27, UTC, the day of v1.0.3", function()
		eq(Log().CONFIRM_FROM, 1798329600)
		eq(Log().CONFIRM_FROM % DAY, 0)
	end)

	it("a deposit seen by one player who is no officer waits: money and items, and the log keeps it", function()
		later()
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, at(10)) })
		logRec(BOB, 0, { dep("Bob", 5000, at(10)) })
		local rows, waiting = donations()
		eq(#rows, 0, "no place in the ranking")
		eq(#waiting, 1)
		local w = waiting[1]
		eq(w.name, "Bob"); eq(w.waitingGold, 5000); eq(w.waitingItems, 20); eq(w.waitingDeposits, 2)
		eq(w.gold, 0); eq(w.items, 0); eq(w.deposits, 0); isNil(w.place)
		eq(#Log():Entries(), 2)
		eq(Log().SeenBy(Log():Entries()[1]).n, 1)
	end)

	it("a second player's log makes it count, money and items", function()
		later()
		local linen, money = entry("deposit", "Bob", LINEN, 20, at(10)), dep("Bob", 5000, at(10))
		logRec(BOB, 1, { linen }); logRec(BOB, 0, { money })
		logRec(ANN, 1, { linen }); logRec(ANN, 0, { money })
		local rows, waiting = donations()
		eq(#waiting, 0); eq(#rows, 1)
		eq(rows[1].gold, 5000); eq(rows[1].items, 20); eq(rows[1].deposits, 2); eq(rows[1].place, 1)
		eq(rows[1].waitingGold, 0); eq(rows[1].waitingItems, 0); eq(rows[1].waitingDeposits, 0)
	end)

	it("two characters of one account are one witness", function()
		later()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		logRec(BOB, 0, { dep("Ann", 700, at(10)) })
		logRec(BOBALT, 0, { dep("Ann", 700, at(10)) })
		local rows, waiting = donations()
		eq(#rows, 0); eq(waiting[1].waitingGold, 700)
	end)

	it("an officer alone is enough, and no longer once the rank is gone", function()
		later()
		logRec(OFF, 0, { dep("Bob", 900, at(10)) })
		eq(donations()[1].gold, 900)
		Mock.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
			{ name = "Boss", level = 60, class = "PRIEST", rank = 3, guid = OFF },
		} }
		Mock.Advance(30)
		local rows, waiting = donations()
		eq(#rows, 0); eq(waiting[1].waitingGold, 900)
	end)

	it("a character of an account with an officer's character is an officer's witness", function()
		later()
		account(OFF, { OFF, BOBALT }, "OFFTOKEN"); account(BOBALT, { BOBALT, OFF }, "OFFTOKEN")
		logRec(BOBALT, 0, { dep("Bob", 900, at(10)) })
		eq(donations()[1].gold, 900)
	end)

	it("a deposit of before the fixed day counts as before; from that day on it needs a second witness", function()
		later()
		logRec(BOB, 0, { dep("Bob", 100, Log().CONFIRM_FROM - HOUR), dep("Ann", 200, Log().CONFIRM_FROM) })
		local rows, waiting = donations()
		eq(#rows, 1); eq(rows[1].name, "Bob"); eq(rows[1].gold, 100)
		eq(#waiting, 1); eq(waiting[1].name, "Ann"); eq(waiting[1].waitingGold, 200)
	end)

	it("the ranking is of what counts: what waits gives no place and breaks no tie", function()
		later()
		local counted = { dep("Bob", 100, at(10)), dep("Ann", 100, at(11)), dep("Cat", 50, at(12)) }
		logRec(ANN, 0, counted)
		logRec(BOB, 0, { counted[1], counted[2], counted[3], dep("Cat", 900, at(20)), dep("Dan", 1000, at(21)), dep("Eve", 2000, at(22)) })
		local rows, waiting = donations("gold")
		eq(#rows, 3)
		eq(rows[1].place, 1); eq(rows[2].place, 1); eq(rows[3].place, 3)
		eq(rows[1].name, "Ann"); eq(rows[2].name, "Bob")
		eq(rows[3].name, "Cat"); eq(rows[3].gold, 50); eq(rows[3].waitingGold, 900); eq(rows[3].deposits, 1); eq(rows[3].waitingDeposits, 1)
		eq(#waiting, 2); eq(waiting[1].name, "Eve"); eq(waiting[2].name, "Dan")
	end)

	it("gives the same answer in every order of the witnesses and of the records", function()
		local function perms(list)
			if #list <= 1 then return { list } end
			local out = {}
			for i = 1, #list do
				local rest = {}
				for j = 1, #list do if j ~= i then rest[#rest + 1] = list[j] end end
				for _, p in ipairs(perms(rest)) do table.insert(p, 1, list[i]); out[#out + 1] = p end
			end
			return out
		end
		local function key(g) return g == "a2" and "a" or g end
		local function officer(k) return k == "o" end
		for _, case in ipairs({ { { "a" }, "one" }, { { "a", "a2" }, "one" }, { { "a", "a2", "b" }, "two" }, { { "o" }, "officer" },
			{ { "a2", "o", "a" }, "two" } }) do
			for _, p in ipairs(perms(case[1])) do
				eq(Log().WitnessOf({ by = p }, key, officer), case[2], table.concat(p, ","))
			end
		end
		isNil(Log().WitnessOf({}, key, officer))

		later()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		local t = at(10)
		local records = { { BOB, { dep("Ann", 100, t), dep("Cat", 50, t) } }, { BOBALT, { dep("Ann", 100, t) } },
			{ ANN, { dep("Cat", 50, t), dep("Bob", 70, t) } }, { OFF, { dep("Dan", 30, t) } } }
		local reference
		for _, p in ipairs(perms({ 1, 2, 3, 4 })) do
			local bank = S():Records("bank")
			for id in pairs(bank) do bank[id] = nil end
			for _, i in ipairs(p) do logRec(records[i][1], 0, records[i][2]) end
			local rows, waiting = donations()
			local text = {}
			for _, r in ipairs(rows) do text[#text + 1] = r.name .. r.gold .. "#" .. r.place end
			for _, r in ipairs(waiting) do text[#text + 1] = r.name .. "?" .. r.waitingGold end
			text = table.concat(text, " ")
			reference = reference or text
			eq(text, reference)
		end
		eq(reference, "Cat50#1 Dan30#2 Ann?100 Bob?70")
	end)

	-- M37.4: what the pages say
	local function page()
		Mock.Slash("/accord bank")
		V():SetMode("donations")
		Mock.Advance(2)
		eq(#Mock.errors, 0)
		return V().modes.donations.frame
	end
	local function lines(f)
		local out = {}
		for _, r in ipairs(f.table.rows) do if r:IsShown() then out[#out + 1] = r end end
		return out
	end
	local function officerNow()
		guild(1)
		Mock.Advance(30)
		truthy(A().Role:IsOfficer())
	end

	it("the donations page writes what waits under what counts, and nothing at zero", function()
		later()
		local both = dep("Ann", 9000, at(10))
		logRec(ANN, 0, { both, dep("Ann", 700, at(20)) })
		logRec(BOB, 0, { both, dep("Bob", 5000, at(12)) })
		local f = page()
		local rows = lines(f)
		eq(#rows, 2)
		eq(rows[1].cells.name:GetText(), "Ann"); eq(rows[1].cells.place:GetText(), "1"); eq(rows[1].cells.gold:GetText(), "90s")
		truthy(rows[1].waiting.gold:IsShown()); eq(rows[1].waiting.gold:GetText(), "+7s waiting")
		falsy(rows[1].waiting.items:IsShown(), "no item waits")
		eq(rows[2].cells.name:GetText(), "Bob"); eq(rows[2].cells.place:GetText(), "", "all of it waits: no place")
		eq(rows[2].cells.gold:GetText(), "-"); eq(rows[2].cells.deposits:GetText(), "-")
		eq(rows[2].waiting.gold:GetText(), "+50s waiting")
		falsy(f.note:IsShown(), "something counts")
	end)

	it("a player whose deposits all wait stays last in every order", function()
		later()
		local ann, cat = dep("Ann", 100, at(10)), dep("Cat", 900, at(11))
		logRec(ANN, 0, { ann, cat })
		logRec(BOB, 0, { ann, cat, dep("Bob", 5000, at(12)) })
		local f = page()
		local function names()
			local out = {}
			for _, r in ipairs(lines(f)) do out[#out + 1] = r.cells.name:GetText() end
			return table.concat(out, " ")
		end
		eq(names(), "Cat Ann Bob")
		for _, head in ipairs(f.table.heads) do
			if head.col.id ~= "place" then
				head:Click(); eq(names():match("%S+$"), "Bob", head.col.id)
				head:Click(); eq(names():match("%S+$"), "Bob", head.col.id .. " reversed")
			end
		end
	end)

	it("with nothing counted the page lists who waits and says so; with nothing waiting it says nothing", function()
		later()
		logRec(BOB, 0, { dep("Bob", 5000, at(10)) })
		local f = page()
		eq(#lines(f), 1)
		truthy(f.note:IsShown())
		eq(f.note:GetText(), "No deposit counts yet in this period: some wait for a second player to see them.")
		logRec(ANN, 0, { dep("Bob", 5000, at(10)) })
		A().Bus:Emit("STORE_CHANGED", "bank", ANN .. ":log:0", "remote")
		V():Redraw()
		Mock.Advance(2)
		falsy(f.note:IsShown())
		local row = lines(f)[1]
		eq(row.cells.place:GetText(), "1")
		falsy(row.waiting.gold:IsShown()); falsy(row.waiting.items:IsShown())
		isNil(A().BankLogView.WaitingTip(row.data))
	end)

	local OFFICER_TIP = "Only one player saw these deposits. They count when a second player, or an officer, opens the bank while the game still lists them."
	local MEMBER_TIP = "Only one player's bank log among those you receive has these deposits. They count when a second player's log has them. Item logs read by officers go to officers only."

	it("the tooltip of a row speaks of an officer only where an officer's sight is enough on this screen", function()
		later()
		logRec(BOB, 0, { dep("Bob", 5000, at(10)) })
		local function tip() return A().BankLogView.WaitingTip(A().BankLogView.DonationRows()[1]) end
		eq(tip()[1], "Bob"); eq(tip()[2].text, OFFICER_TIP, "gold: a member too")
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, at(10)) })
		eq(tip()[2].text, MEMBER_TIP, "items: not to a member")
		officerNow()
		eq(tip()[2].text, OFFICER_TIP)
	end)

	it("the tooltip of a log entry says that a deposit waits, and only then", function()
		later()
		local WAITS = "This deposit waits: it counts when a second player or an officer sees it."
		local MEMBER = "This deposit waits: it counts here when a second player's log that you receive has it."
		local function last(e)
			local row = { kind = e.kind, count = e.count, t = e.t, tab = e.tab, by = e.by, name = e.name, seen = Log().SeenBy(e) }
			local tip = A().BankLogView.SeenTip(row)
			return tip[#tip].text
		end
		local function only(kind, tab)
			for _, e in ipairs(Log():Entries()) do if e.kind == kind and e.tab == tab then return e end end
		end
		logRec(BOB, 0, { dep("Bob", 5000, at(10)), entry("withdraw", "Bob", 0, 10, at(11)) })
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, at(10)), dep("Bob", 1, Log().CONFIRM_FROM - HOUR) })
		eq(last(only("deposit", 0)), WAITS, "money: a member too")
		eq(last(only("withdraw", 0)), "One is normal for a recent entry or a tab that few ranks can read.")
		local items
		for _, e in ipairs(Log():Entries()) do if e.tab == 1 and e.itemID == LINEN then items = e end end
		eq(last(items), MEMBER)
		officerNow()
		eq(last(items), WAITS)
	end)
end)

describe("the money over time", function()
	before_boot(function() guild(3) end)

	local function money(author, copper, age)
		local id = author .. ":money"
		local rec = { id = id, author = author, rev = 1, time = GetServerTime() - age, kind = "money", money = copper }
		S():Records("bank")[id] = rec
		return rec
	end

	it("keeps a history of the money records that arrive, in time order, without repeating the same amount", function()
		Log():RecordMoney(money(BOB, 1000, 10 * DAY))
		Log():RecordMoney(money(ANN, 5000, 2 * DAY))
		Log():RecordMoney(money(OFF, 3000, 6 * DAY))   -- older than the last: inserted in order
		Log():RecordMoney(money(OFF, 3000, 6 * DAY))   -- the same record again
		Log():RecordMoney(money(OFF, 3000, 6 * DAY - 3 * HOUR))   -- the same amount three hours later: not a new point
		local h = Log():History()
		eq(#h, 3)
		eq(h[1].m, 1000); eq(h[2].m, 3000); eq(h[3].m, 5000)
	end)

	it("a money record that reaches the store is noted by the Bus", function()
		local rec = money(BOB, 7777, DAY)
		A().Bus:Emit("STORE_CHANGED", "bank", rec.id, "remote")
		eq(#Log():History(), 1); eq(Log():History()[1].m, 7777)
	end)

	it("draws the series as the last known amount at the end of each slice", function()
		Log():RecordMoney(money(BOB, 1000, 20 * DAY))
		Log():RecordMoney(money(ANN, 4000, 5 * DAY))
		local s = Log():MoneySeries(30, 30)
		eq(s.n, 30)
		isNil(s.values[1], "before the first point")
		eq(s.values[12], 1000); eq(s.values[30], 4000)
		eq(s.min, 1000); eq(s.max, 4000)
		local heights = A().BankLogView.Chart(s)
		eq(heights[1], 0); near(heights[30], 1.0, 1e-9); near(heights[12], 0.1, 1e-9)
		isNil(A().BankLogView.Chart({ values = {}, n = 30 }), "no point at all: nothing to draw")
	end)

	it("keeps at most 500 points", function()
		for i = 1, 520 do Log():RecordMoney({ kind = "money", money = i * 100, time = GetServerTime() - (600 - i) * DAY }) end
		eq(#Log():History(), 500)
	end)
end)

describe("the log, donations and money modes", function()
	before_boot(function()
		guild(3)
		Mock.items.info[LINEN] = { name = "Linen Cloth", quality = 1, icon = 132889 }
		Mock.items.info[POTION] = { name = "Minor Healing Potion", quality = 1, icon = 134830 }
		Mock.items.cached[LINEN] = true; Mock.items.cached[POTION] = true
	end)

	local function shown(frames)
		local out = {}
		for _, f in ipairs(frames) do if f:IsShown() then out[#out + 1] = f end end
		return out
	end

	local function world()
		local now = GetServerTime()
		account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
		S():Records("bank")[BOB .. ":t1"] = { id = BOB .. ":t1", author = BOB, rev = 1, time = now, kind = "tab", tab = 1, name = "Consumables",
			rank = 3, it = "1.2589.20", n = 1 }
		logRec(BOB, 1, { entry("deposit", "Bob", LINEN, 20, now - 3 * HOUR), entry("withdraw", "Ann", POTION, 3, now - 30 * HOUR) })
		logRec(BOB, 0, { entry("deposit", "Bob", 0, 25000, now - 4 * DAY) })
		Log():RecordMoney({ kind = "money", money = 1000, time = now - 20 * DAY })
		Log():RecordMoney({ kind = "money", money = 4000, time = now - 2 * DAY })
		A().Bus:Emit("STORE_CHANGED", "bank", BOB .. ":log:1", "remote")
	end

	it("the log lists when, tab, who, what and how much, newest first; the search filters it", function()
		world()
		Mock.Slash("/accord bank")
		V():SetMode("log")
		local f = V().modes.log.frame
		local rows = shown(f.table.rows)
		eq(#rows, 3)
		eq(rows[1].cells.name:GetText(), "Bob"); eq(rows[1].cells.kind:GetText(), "Deposit")
		eq(said(rows[1].cells.detail), "Linen Cloth x20"); eq(rows[1].cells.tab:GetText(), "Consumables")
		eq(rows[1].cells.when:GetText(), "3 h ago")
		eq(rows[2].cells.kind:GetText(), "Withdrawal"); eq(said(rows[2].cells.detail), "Minor Healing Potion x3")
		eq(rows[3].cells.tab:GetText(), "Money"); eq(said(rows[3].cells.detail), "2g 50s")
		A().Shell:OnSearch("potion")
		eq(#shown(f.table.rows), 1)
	end)

	it("the log says how many guildmates saw an entry, and which ones, without accusing anybody (#521)", function()
		world()
		logRec(ANN, 1, { entry("deposit", "Bob", LINEN, 20, math.floor((GetServerTime() - 3 * HOUR) / HOUR) * HOUR) })
		A().Bus:Emit("STORE_CHANGED", "bank", ANN .. ":log:1", "remote")
		Mock.Slash("/accord bank")
		V():SetMode("log")
		local f = V().modes.log.frame
		local rows = shown(f.table.rows)
		eq(rows[1].cells.seen:GetText(), "2")          -- Bob's deposit: in the records of Bob and of Ann
		eq(rows[2].cells.seen:GetText(), "1")
		local tip = A().BankLogView.SeenTip(rows[1].data)
		eq(tip[1], "Seen by 2 guildmate(s)")
		eq(tip[2].text, "Ann"); eq(tip[3].text, "Bob")
		local one = A().BankLogView.SeenTip(rows[2].data)
		eq(one[1], "Seen by 1 guildmate(s)")
		eq(one[#one].text, "One is normal for a recent entry or a tab that few ranks can read.")
		eq(#one, 3, "the only witness, and the note that one is normal")
	end)

	it("the donations list ranks accounts and the buttons change the window and the order", function()
		world()
		Mock.Slash("/accord bank")
		V():SetMode("donations")
		local f = V().modes.donations.frame
		local rows = shown(f.table.rows)
		eq(#rows, 1); eq(rows[1].cells.name:GetText(), "Bob"); eq(rows[1].cells.gold:GetText(), "2g 50s"); eq(rows[1].cells.items:GetText(), "20 items")
		f.picks.window.buttons[3]:Click()
		eq(f.picks.window.buttons[3].label:GetText(), "All time"); truthy(f.picks.window.buttons[3]:IsSelected())
		isNil(f.picks.sort, "the order is the headers', not buttons (2026-11-27)")
		local items
		for _, b in ipairs(f.table.heads) do if b.col.id == "items" then items = b end end
		items:Click()
		eq(A().BankLogView.sort, "items")
		truthy(items.arrow:IsShown(), "the sorted header has its arrow")
	end)

	it("the log has a header and a click on a title sorts by it, a second click reverses", function()
		world()
		Mock.Slash("/accord bank")
		V():SetMode("log")
		local f = V().modes.log.frame
		local titles = {}
		for i, b in ipairs(f.table.heads) do titles[i] = b.label:GetText() end
		deepEq(titles, { "WHEN", "TAB", "WHO", "WHAT", "ITEM OR AMOUNT", "" })   -- the last header is an icon: who saw it (#521)
		local who
		for _, b in ipairs(f.table.heads) do if b.col.id == "name" then who = b end end
		who:Click()
		local first = shown(f.table.rows)[1].cells.name:GetText()
		who:Click()
		local again = shown(f.table.rows)[1].cells.name:GetText()
		truthy(first <= again, "ascending, then descending")
	end)

	it("the donations mode has no button when the list is for officers and this is a member", function()
		world()
		Log().DONATIONS_VISIBLE_TO = "officers"
		Mock.Slash("/accord bank")
		for _, m in ipairs(V():ModeList()) do ne(m.id, "donations") end
		Log().DONATIONS_VISIBLE_TO = "everyone"
	end)

	it("the money mode draws bars, or says there is no money yet", function()
		world()
		Mock.Slash("/accord bank")
		V():SetMode("money")
		local f = V().modes.money.frame
		truthy(f.chart:IsShown())
		contains(f.high:GetText(), "40s")
		eq(#shown(f.chart.bars) > 0, true)
		notNil(f.table, "the money log as a table under the chart")
		A().GuildKey:Data().bank.history = {}
		V():Redraw()
		truthy(f.chartMessage:IsShown())
	end)
end)

describe("logs in the network simulator", function()
	it("two guildmates read overlapping logs and every client shows the same merged list once", function()
		local sim = Sim.new{ clients = 5, officers = { 1, 2 }, seed = 71 }
		sim:advance(40)
		local function vault(c, log)
			local m = c.Mock
			m.bank.tabs = { { name = "Consumables", items = { [1] = { itemID = LINEN, count = 20 } }, log = log } }
			m.bank.money = 1000
			m.bank.moneyLog = { { "deposit", "Sima", 50000, 0, 0, 0, 2 } }
			m.bank.Open()
			sim:advance(30)
			m.bank.Close()
			sim:advance(5)
		end
		vault(sim:client(3), { row("deposit", "Sima", LINEN, 20, 0, 2), row("withdraw", "Simb", POTION, 3, 0, 5) })
		vault(sim:client(4), { row("deposit", "Sima", LINEN, 20, 0, 2), row("deposit", "Simc", POTION, 1, 0, 0) })
		sim:advance(120)
		local reference
		for i = 1, 5 do
			local entries = sim:client(i):addon().BankLog:Entries()
			eq(#entries, 4, "client " .. i .. ": three item events and one money deposit")
			local text = {}
			for _, e in ipairs(entries) do text[#text + 1] = e.tab .. e.kind .. e.name .. e.count .. ":" .. e.t end
			text = table.concat(text, "|")
			reference = reference or text
			eq(text, reference, "client " .. i .. " has the same list")
		end
	end)
end)
