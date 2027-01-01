-- BankLog: the item and money logs of the guild bank, merged over time and over the guildmates who read them, the
-- donations per account and the guild's money over time (SPEC-08 BANK-10, BANK-11, BANK-12; ADR 0009 rule 3). Lua 5.1.
--
-- The game keeps a short, recent history of the bank (the item log of each tab and the money log) and only shows it at the
-- open vault. Each capture (Data/Bank.lua) hands the entries it read to BankLog:Capture, which keeps them in the record of
-- the character that read them: id "<GUID>:log:<tab>" (tab 0 is the money log), { kind = "log", tab, rank, restricted, e, n,
-- h }. `e` is the entries as text, "kind,name,itemID,count,time" separated by ";" (for the money log itemID is 0 and
-- `count` is the amount in copper). A capture is MERGED into the record already held, never replaced, so the history grows
-- beyond the game's: at most MAX_ENTRIES newest entries are kept per record and nothing older than a year.
--
-- Time (BANK-10): the game gives "years, months, days, hours ago" [verify S9]; the entry's time is the capture time minus
-- that age, rounded down to a bucket as coarse as the age is (an hour for the last two days, a day for the last two
-- months, a week beyond): two captures of the same entry then give the same time, and so the same key.
--
-- No duplicates: kind, name, item, count or amount and a time within one bucket make one event. The same event read by two
-- guildmates, or by one guildmate in two visits, is one entry; two identical events that the game shows as two entries in
-- one capture are two (an entry counts as often as the capture that saw it most, never the sum; Log.Merge).
--
-- Who saw an entry (review I-26, #521): the merge keeps, for each entry, the guildmates whose record has it (`by`, the GUIDs
-- of the authors, from the merge itself: no new field, no new traffic). The union of the logs is trusted, and a modified
-- client could write an entry nobody else saw; the player sees how many guildmates' clients saw each one (Log:SeenBy). One
-- is normal for a fresh entry or for a tab that few ranks can read: the words accuse nobody.
--
-- Who may see what: the entries of a tab follow the rank rule of the snapshots of that tab (Bank:CanSee); the money log and
-- the donations list are visible to every member (SPEC-10 Q5 proposal, one switch: BankLog.DONATIONS_VISIBLE_TO).
--
-- Donations (BANK-11): the deposits of money and of items per ACCOUNT (the characters of a player together, Accounts:
-- AccountKey), over the last 30 days, the last 365 days and all the entries held.
--
-- Which deposits count (M37.3, SPEC-33 §6, ADR 0060): one player alone cannot raise what the others see. A deposit of a
-- time from CONFIRM_FROM on counts in the donations and in the guild goals when the records of two accounts have it, or
-- when the one account that has it is an officer's in the roster of now. Any other deposit stays in the log as it is, and
-- is given apart as the amount that waits; it counts by itself when a second log arrives. Older deposits count as before.
-- The answer is worked out from the records held, at every read: nothing is written or sent.
--
-- Money over time (BANK-12): the money records that arrive (from any author) are kept as a short local history,
-- { time, money } at most every HISTORY_MIN seconds or when the amount changes, 500 points; MoneySeries gives it as bars.
local ADDON_NAME, ns = ...
ns = ns or {}
local Log = {}
ns.BankLog, ns.modules = Log, ns.modules or {}
ns.modules.BankLog = Log

local type, pairs, ipairs, tostring, tonumber, floor, max, min = type, pairs, ipairs, tostring, tonumber, math.floor, math.max, math.min
local concat, sort = table.concat, table.sort

Log.MAX_ENTRIES = 150
Log.MAX_TEXT = 9000
Log.MONEY_TAB = 0
Log.RETENTION = 365 * 86400
Log.HISTORY_MAX = 500
Log.HISTORY_MIN = 6 * 3600
Log.DONATIONS_VISIBLE_TO = "everyone"      -- SPEC-10 Q5: "everyone" (proposal) or "officers"
-- A deposit needs a second witness from this server time on (M37.3): 2026-12-27 00:00 UTC, the day of v1.0.3, the
-- same on every client. It does not change any more (docs/roadmap/M37-observers.md). An entry's time is rounded DOWN
-- (BANK-10), so a deposit made before this day is never asked for a second witness.
Log.CONFIRM_FROM = 1798329600

local function compat() return ns.Compat end
local function ownGUID() return compat() and compat().Player.GUID() or nil end
local function serverTime() return compat() and compat().ServerTime() or 0 end

---------------------------------------------------------------------------------------------------------------------
-- Entries
---------------------------------------------------------------------------------------------------------------------
-- The time of an entry from its age, rounded as coarsely as the age (see the header). `at` is the capture time.
function Log.Bucket(at, years, months, days, hours)
	local ago = ((((tonumber(years) or 0) * 365) + ((tonumber(months) or 0) * 30) + (tonumber(days) or 0)) * 24 + (tonumber(hours) or 0)) * 3600
	if ago < 0 then ago = 0 end
	local unit = ago < 2 * 86400 and 3600 or (ago < 60 * 86400 and 86400 or 7 * 86400)
	return floor((at - ago) / unit) * unit
end

local function cleanName(name)
	return (tostring(name or ""):gsub("[,;|%c]", ""))
end

local function itemIDOf(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- The entries of a capture: from Compat.Bank.ItemLog(tab) (tab 1..8) or Compat.Bank.MoneyLog() (tab 0), at server time
-- `at`. Returns a list of { kind, name, itemID, count, t }; an entry without a name or a time is skipped.
function Log.FromGame(tab, rows, at)
	local out = {}
	for _, r in ipairs(rows or {}) do
		local kind = type(r.kind) == "string" and r.kind:match("^%a+$") and #r.kind <= 20 and r.kind or nil
		local name = cleanName(r.name)
		local hasTime = r.years or r.months or r.days or r.hours
		if kind and name ~= "" and hasTime then
			local entry = { kind = kind, name = name, t = Log.Bucket(at, r.years, r.months, r.days, r.hours) }
			if tab == Log.MONEY_TAB then
				entry.itemID, entry.count = 0, max(0, floor(tonumber(r.amount) or 0))
			else
				entry.itemID, entry.count = itemIDOf(r.itemLink), max(1, floor(tonumber(r.count) or 1))
			end
			if entry.itemID then out[#out + 1] = entry end
		end
	end
	return out
end

local function keyOf(e) return concat({ e.kind, e.name, e.itemID, e.count, e.t }, "|") end
Log.KeyOf = keyOf

-- Newest first, then by tab (the merged log of all tabs), then by the whole key. The times are coarse, so many entries share
-- one: the key of each entry is built once per sort, never at every comparison.
local function sortNewest(list)
	local keys = {}
	for i = 1, #list do keys[list[i]] = keyOf(list[i]) end
	sort(list, function(a, b)
		if a.t ~= b.t then return a.t > b.t end
		local x, y = a.tab or -1, b.tab or -1   -- the entries of one record carry none
		if x ~= y then return x < y end
		return keys[a] < keys[b]
	end)
end

function Log.Encode(entries)
	local list = {}
	for _, e in ipairs(entries) do list[#list + 1] = e end
	sortNewest(list)
	local parts = {}
	for i, e in ipairs(list) do parts[i] = ("%s,%s,%d,%d,%d"):format(e.kind, e.name, e.itemID, e.count, e.t) end
	return concat(parts, ";")
end

-- The reader does not trust the text. Returns the list, or nil and a reason ("shape", "size", "entry", "count").
function Log.Decode(text)
	if type(text) ~= "string" then return nil, "shape" end
	if #text > Log.MAX_TEXT then return nil, "size" end
	local out = {}
	if text == "" then return out end
	for part in (text .. ";"):gmatch("([^;]*);") do
		local kind, name, item, count, t = part:match("^(%a+),([^,;]+),(%d+),(%d+),(%d+)$")
		if not kind or #kind > 20 then return nil, "entry" end
		if #out >= Log.MAX_ENTRIES then return nil, "count" end
		out[#out + 1] = { kind = kind, name = name, itemID = tonumber(item), count = tonumber(count), t = tonumber(t) }
	end
	return out
end

-- How coarse the time of an entry is: its bucket unit (a week, a day or an hour), read from the time itself.
local function unitOf(t)
	if t % 604800 == 0 then return 604800 elseif t % 86400 == 0 then return 86400 end
	return 3600
end

-- The times of one event in two lists, both in time order: the times within one bucket are one, with the earlier time.
-- `aw` and `bw`, when given, are the witnesses of each time (a list of author GUIDs per time, parallel to the times); the
-- second list is that of one author, `who`. Returns the times and, when asked, the witnesses of each. A list of witnesses
-- is shared as long as it is not changed: the one of a single author is made once per list, a union makes a new one.
local function withWitness(w, who)
	for i = 1, #w do if w[i] == who then return w end end
	local out = {}
	for i = 1, #w do out[i] = w[i] end
	out[#out + 1] = who
	return out
end

local function mergeTimes(a, b, aw, who)
	local times, wit, i, j = {}, aw and {} or nil, 1, 1
	local single = who and { who } or nil
	while i <= #a and j <= #b do
		local ta, tb = a[i], b[j]
		if math.abs(ta - tb) <= max(unitOf(ta), unitOf(tb)) then
			times[#times + 1] = min(ta, tb)
			if wit then wit[#times] = withWitness(aw[i], who) end
			i = i + 1; j = j + 1
		elseif ta < tb then
			times[#times + 1] = ta
			if wit then wit[#times] = aw[i] end
			i = i + 1
		else
			times[#times + 1] = tb
			if wit then wit[#times] = single end
			j = j + 1
		end
	end
	while i <= #a do
		times[#times + 1] = a[i]
		if wit then wit[#times] = aw[i] end
		i = i + 1
	end
	while j <= #b do
		times[#times + 1] = b[j]
		if wit then wit[#times] = single end
		j = j + 1
	end
	return times, wit
end

-- The merge of lists of entries (the same events seen in several captures, or by several guildmates): an entry counts as
-- often as the list that has it most often, never the sum. Two entries are the same event when kind, name, item and count
-- agree and their times are within one bucket (the game's own times are coarse and shift by an hour or a day from one
-- capture to the next); the merged entry keeps the earlier time. The lists are taken in the order given, each event on its
-- own, in one pass: the result is that of merging them two at a time, without building a whole log at each step.
-- `tab`, when given, is written in every entry returned. `authors`, when given, is the author of each list (the GUID of the
-- guildmate whose record it is): every entry returned then carries `by`, the authors of the lists that have it (each once,
-- in the order of the lists; shared with other entries, only read), the witnesses of that event.
function Log.MergeAll(lists, tab, authors)
	local groups, all = {}, {}
	for l = 1, #lists do
		local touched = {}
		for _, e in ipairs(lists[l]) do
			local base = e.kind .. "|" .. e.name .. "|" .. e.itemID .. "|" .. e.count
			local g = groups[base]
			if not g then
				g = { kind = e.kind, name = e.name, itemID = e.itemID, count = e.count }
				groups[base] = g
				all[#all + 1] = g
			end
			if not g.add then
				g.add = {}
				touched[#touched + 1] = g
			end
			g.add[#g.add + 1] = e.t
		end
		local who = authors and authors[l]
		local single = who and { who } or nil
		for _, g in ipairs(touched) do
			sort(g.add)
			if g.times then
				g.times, g.wit = mergeTimes(g.times, g.add, g.wit, who)
			else
				g.times = g.add
				if who then
					g.wit = {}
					for k = 1, #g.add do g.wit[k] = single end
				end
			end
			g.add = nil
		end
	end
	local out = {}
	for _, g in ipairs(all) do
		for k, t in ipairs(g.times) do
			out[#out + 1] = { tab = tab, kind = g.kind, name = g.name, itemID = g.itemID, count = g.count, t = t,
				by = g.wit and g.wit[k] or nil }
		end
	end
	sortNewest(out)
	return out
end

-- The merge of two lists (either may be nil).
function Log.Merge(a, b) return Log.MergeAll({ a or {}, b or {} }) end

-- The shape rule of a log record (Bank.ValidRecord).
function Log.ValidRecord(rec)
	if type(rec.tab) ~= "number" or rec.tab ~= floor(rec.tab) or rec.tab < 0 or rec.tab > 8 then return false end
	if rec.id ~= rec.author .. ":log:" .. rec.tab then return false end
	if rec.rank ~= nil and not (type(rec.rank) == "number" and rec.rank == floor(rec.rank) and rec.rank >= 0 and rec.rank <= 40) then return false end
	if type(rec.n) ~= "number" or rec.n ~= floor(rec.n) or rec.n < 0 or rec.n > Log.MAX_ENTRIES then return false end
	return Log.Decode(rec.e) ~= nil
end

---------------------------------------------------------------------------------------------------------------------
-- Publishing a capture
---------------------------------------------------------------------------------------------------------------------
-- Merges `entries` (tab 0 = the money log) into this character's record of that log and writes it when it changed.
-- Returns true, or false and "unchanged" or the reason it was not written.
function Log:Capture(tab, entries)
	local S, me, Bank = ns.Store, ownGUID(), ns.Bank
	if not (S and me and Bank) then return false, "player" end
	if not (ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	local id = me .. ":log:" .. tab
	local old = S:Get("bank", id)
	local held = old and Log.Decode(old.e) or {}
	local merged = Log.Merge(held, entries)
	local cutoff = serverTime() - Log.RETENTION
	local kept = {}
	for _, e in ipairs(merged) do
		if e.t >= cutoff and #kept < Log.MAX_ENTRIES then kept[#kept + 1] = e end
	end
	local text = Log.Encode(kept)
	local rank, restricted
	if tab > 0 then rank, restricted = Bank:Audience(tab) end
	if old and old.e == text and old.rank == rank and old.restricted == restricted then return false, "unchanged" end
	if #kept == 0 then return false, "empty" end
	local rec, why = S:Put("bank", id, {
		kind = "log", tab = tab, rank = rank, restricted = restricted,
		e = text, n = #kept, h = ns.Hash and ns.Hash.Fast(text) or 0,
	})
	if not rec then return false, why end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- The merged log
---------------------------------------------------------------------------------------------------------------------
local decoded = {}   -- record id -> { rev, e, list }
local function entriesOf(rec)
	local d = decoded[rec.id]
	if d and d.rev == rec.rev and d.e == rec.e then return d.list end
	local list = Log.Decode(rec.e) or {}
	decoded[rec.id] = { rev = rec.rev, e = rec.e, list = list }
	return list
end

-- The merged log of each question, kept while the records it was made from are the same: reading the guild's logs took
-- 56 to 81 ms in a guild with 39 of them, and the bank page, the login summary, the goals and the requests all ask.
local merged = {}   -- opts.tab or "all" -> { ids, texts, list }

local function sameRecords(held, records)
	if not held or #held.ids ~= #records then return false end
	for i, rec in ipairs(records) do
		if held.ids[i] ~= rec.id or held.texts[i] ~= rec.e then return false end
	end
	return true
end

local function mergeRecords(records)
	local ids, texts, list = {}, {}, {}
	local i = 1
	while i <= #records do
		local tab, lists, authors = records[i].tab, {}, {}
		while records[i] and records[i].tab == tab do
			lists[#lists + 1] = entriesOf(records[i])
			authors[#lists] = records[i].author
			ids[i], texts[i] = records[i].id, records[i].e
			i = i + 1
		end
		for _, e in ipairs(Log.MergeAll(lists, tab, authors)) do list[#list + 1] = e end
	end
	sortNewest(list)
	return { ids = ids, texts = texts, list = list }
end

-- Every entry this client may see, newest first, each event once: { tab, kind, name, itemID, count, t }. For tab 0 (the
-- money log) `count` is the amount in copper. The records of each log (one per guildmate who read it) are merged with
-- Log.MergeAll in the order of their ids. opts.tab keeps one log. The list is the caller's; the entries in it are shared
-- with the next call, so they are only read.
function Log:Entries(opts)
	opts = opts or {}
	local S, Bank = ns.Store, ns.Bank
	if not (S and Bank) then return {} end
	local records = {}
	for _, rec in pairs(S:Records("bank")) do
		if type(rec) == "table" and rec.kind == "log" and type(rec.tab) == "number" and rec.del ~= true
			and (opts.tab == nil or opts.tab == rec.tab) and (rec.tab == Log.MONEY_TAB or Bank:CanSee(rec)) then
			records[#records + 1] = rec
		end
	end
	sort(records, function(x, y)
		if x.tab ~= y.tab then return x.tab < y.tab end
		return x.id < y.id
	end)
	local key = opts.tab or "all"
	local held = merged[key]
	if not sameRecords(held, records) then
		held = mergeRecords(records)
		merged[key] = held
	end
	local out = {}
	for i = 1, #held.list do out[i] = held.list[i] end
	return out
end

-- Who saw an entry (#521): { n, names, more } for an entry of Log:Entries. `n` counts the PLAYERS, not the characters (the
-- records of the characters of one account, Accounts:AccountKey, are one client's view); `names` are the ones the roster
-- knows (the main of the account when it is in the guild), `more` the others (they left the guild, or the roster has not
-- read them yet). Nothing is said of whether the entry is true: one witness is normal for a fresh entry.
function Log.SeenBy(e)
	local by = type(e) == "table" and e.by or nil
	if type(by) ~= "table" then return { n = 0, names = {}, more = 0 } end
	local R, A = ns.Roster, ns.Accounts
	local seen, names, n, more = {}, {}, 0, 0
	for _, guid in ipairs(by) do
		local key = A and A:AccountKey(guid) or guid
		if not seen[key] then
			seen[key] = true
			n = n + 1
			local c = R and R:ByGUID(guid)
			local main = c and A and A:MainOf(guid)
			if main and not main.hint and main.guid ~= guid then c = R:ByGUID(main.guid) or c end
			local name = c and not c.notInGuild and (c.short or c.name) or nil
			if name then names[#names + 1] = name else more = more + 1 end
		end
	end
	sort(names, function(x, y) return ns.Normalize.Collate(x, y) < 0 end)
	return { n = n, names = names, more = more }
end

-- How an entry of Log:Entries was seen: "two" (the records of two or more accounts have it), "officer" (one account, an
-- officer's), "one" (one other account) or nil (no record is named). The one definition of a witness (M37.1, M37.3).
-- Pure. `accountOf(guid)` -> account key, `isOfficer(account)` -> true or false.
function Log.WitnessOf(e, accountOf, isOfficer)
	local by = e.by
	if not (by and by[1]) then return nil end
	local account = accountOf(by[1])
	for i = 2, #by do
		if accountOf(by[i]) ~= account then return "two" end
	end
	return isOfficer(account) and "officer" or "one"
end

-- How many players saw each deposit (M37.1), for /accord debug only. Of the deposits in `entries` (Log:Entries) from
-- server time `from` on: `two` seen by two or more accounts, `officer` by one account, an officer's, `one` by one other
-- account; `total` the three together. Pure.
function Log.Witnessed(entries, from, accountOf, isOfficer)
	local counts = { total = 0, two = 0, officer = 0, one = 0 }
	for _, e in ipairs(entries) do
		if e.kind == "deposit" and e.count > 0 and e.t >= from then
			local how = Log.WitnessOf(e, accountOf, isOfficer)
			if how then
				counts.total = counts.total + 1
				counts[how] = counts[how] + 1
			end
		end
	end
	return counts
end

-- The `accountOf` and `isOfficer` of now, for one pass over the entries. An account is an officer's when one of its
-- characters has an officer's rank in the roster of now; the roster is read only when an entry asks.
function Log:Witnesses()
	local keys, officers = {}, nil
	local function accountKey(guid)
		local k = keys[guid]
		if k == nil then
			local A = ns.Accounts
			k = A and A:AccountKey(guid) or guid
			keys[guid] = k
		end
		return k
	end
	local function isOfficer(account)
		if not officers then
			officers = {}
			local R, C, ranks = ns.Roster, compat(), {}
			for _, m in ipairs(R and R:Members() or {}) do
				local rank = m.rankIndex
				if m.guid and not m.notInGuild and rank and C then
					if ranks[rank] == nil then ranks[rank] = C.Guild.RankIsOfficer(rank) == true end
					if ranks[rank] then officers[accountKey(m.guid)] = true end
				end
			end
		end
		return officers[account] == true
	end
	return accountKey, isOfficer
end

-- For one pass over the entries: a function that is true for a deposit that counts in the donations and in the goals.
function Log:DepositCounter()
	local accountKey, isOfficer
	return function(e)
		if e.t < Log.CONFIRM_FROM then return true end
		if not accountKey then accountKey, isOfficer = self:Witnesses() end
		local how = Log.WitnessOf(e, accountKey, isOfficer)
		return how == "two" or how == "officer"
	end
end

-- The counts of the last 30 days, from the logs this client may see.
function Log:WitnessCounts()
	local accountKey, isOfficer = self:Witnesses()
	return Log.Witnessed(self:Entries(), serverTime() - Log.WINDOWS.d30, accountKey, isOfficer)
end

---------------------------------------------------------------------------------------------------------------------
-- Donations per account (BANK-11)
---------------------------------------------------------------------------------------------------------------------
Log.WINDOWS = { d30 = 30 * 86400, d90 = 90 * 86400, d365 = 365 * 86400, all = false }

-- Who may see the list: everybody, or officers only (SPEC-10 Q5).
function Log.DonationsVisible()
	if Log.DONATIONS_VISIBLE_TO == "officers" then return ns.Role ~= nil and ns.Role:IsOfficer() end
	return true
end

-- The account a name in a log belongs to: the key, the name to show and the class: from the roster and the account groups
-- (the main when it is in the guild), or the name itself for somebody who left.
local function accountOf(name)
	local R, A = ns.Roster, ns.Accounts
	local e = R and R:ByName(name)
	if e and type(e.guid) == "string" and not e.notInGuild then
		local key = A and A:AccountKey(e.guid) or e.guid
		local shown = e
		local main = A and A:MainOf(e.guid)
		if main and not main.hint and main.guid ~= e.guid then
			local m = R:ByGUID(main.guid)
			if m then shown = m end
		end
		return key, shown.short or shown.name or name, shown.classFile
	end
	return "name:" .. name:lower(), name, nil
end

Log.AccountOf = accountOf   -- also the contributors of the guild goals (Data/Goals.lua)

-- The donors of one window ("d30", "d365", "all") as two lists of rows { key, name, classFile, gold (copper), items
-- (units), deposits, waitingGold, waitingItems, waitingDeposits }. `gold`, `items` and `deposits` are what counts
-- (Log:DepositCounter), the `waiting` ones what waits for a second witness. Only deposits count.
--   rows     the players with a deposit that counts, sorted by opts.sort ("gold" or "items"), each with `place`, ties
--            sharing one
--   waiting  the players whose deposits all wait: no place, sorted the same way by what waits
function Log:Donations(opts)
	opts = opts or {}
	local window = Log.WINDOWS[opts.window or "d30"]
	if window == nil then window = Log.WINDOWS.d30 end
	local cutoff = window and (serverTime() - window) or nil
	local counts = self:DepositCounter()
	local byKey, all = {}, {}
	for _, e in ipairs(self:Entries()) do
		if e.kind == "deposit" and (cutoff == nil or e.t >= cutoff) and e.count > 0 then
			local key, name, classFile = accountOf(e.name)
			local row = byKey[key]
			if not row then
				row = { key = key, name = name, classFile = classFile, gold = 0, items = 0, deposits = 0,
					waitingGold = 0, waitingItems = 0, waitingDeposits = 0 }
				byKey[key] = row
				all[#all + 1] = row
			end
			local money = e.tab == Log.MONEY_TAB
			if counts(e) then
				if money then row.gold = row.gold + e.count else row.items = row.items + e.count end
				row.deposits = row.deposits + 1
			else
				if money then row.waitingGold = row.waitingGold + e.count else row.waitingItems = row.waitingItems + e.count end
				row.waitingDeposits = row.waitingDeposits + 1
			end
		end
	end
	local list, waiting = {}, {}
	for _, row in ipairs(all) do
		if row.deposits > 0 then list[#list + 1] = row else waiting[#waiting + 1] = row end
	end
	local byItems = opts.sort == "items"
	local function order(gold, items)
		return function(a, b)
			local first, second = byItems and items or gold, byItems and gold or items
			if a[first] ~= b[first] then return a[first] > b[first] end
			if a[second] ~= b[second] then return a[second] > b[second] end
			local c = ns.Normalize.Collate(a.name, b.name) if c ~= 0 then return c < 0 end
			return a.key < b.key
		end
	end
	sort(list, order("gold", "items"))
	sort(waiting, order("waitingGold", "waitingItems"))
	for i, row in ipairs(list) do
		local v, p = byItems and row.items or row.gold, list[i - 1]
		if p and v == (byItems and p.items or p.gold) then row.place = p.place else row.place = i end
	end
	return list, waiting
end

---------------------------------------------------------------------------------------------------------------------
-- The money over time (BANK-12)
---------------------------------------------------------------------------------------------------------------------
local function history(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.bank) ~= "table" then
		if not create then return nil end
		data.bank = {}
	end
	if type(data.bank.history) ~= "table" then
		if not create then return nil end
		data.bank.history = {}
	end
	return data.bank.history
end

-- Notes the money of a record (any author): a point { t, m } when the amount changed or HISTORY_MIN passed.
function Log:RecordMoney(rec)
	if type(rec) ~= "table" or rec.kind ~= "money" or type(rec.money) ~= "number" or type(rec.time) ~= "number" then return false end
	local h = history(true)
	if not h then return false end
	local at = #h + 1
	for i = #h, 1, -1 do
		if h[i].t == rec.time then return false end   -- this record is in already
		if h[i].t < rec.time then at = i + 1 break end
		at = i
	end
	local before, after = h[at - 1], h[at]
	if before and before.m == rec.money and rec.time - before.t < Log.HISTORY_MIN then return false end
	table.insert(h, at, { t = rec.time, m = floor(rec.money) })
	while #h > Log.HISTORY_MAX do table.remove(h, 1) end
	return true
end

function Log:History()
	return history(false) or {}
end

-- The money as `bars` values over the last `days` days, the last known amount at the end of each slice: { values = {
-- number | nil, ... } (n slices; read it with a numeric loop, the first ones can be nil), n, min, max, from, to }.
function Log:MoneySeries(days, bars)
	days, bars = days or 30, bars or 30
	local h = self:History()
	local to = serverTime()
	local from = to - days * 86400
	local step = (to - from) / bars
	local values, lo, hi = {}, nil, nil
	local i = 1
	local last
	for b = 1, bars do
		local endAt = from + b * step
		while h[i] and h[i].t <= endAt do last = h[i].m; i = i + 1 end
		values[b] = last
		if last then
			lo = lo and min(lo, last) or last
			hi = hi and max(hi, last) or last
		end
	end
	return { values = values, n = bars, min = lo, max = hi, from = from, to = to }
end

---------------------------------------------------------------------------------------------------------------------
-- Events and /accord debug
---------------------------------------------------------------------------------------------------------------------
function Log:Ingest()
	if not ns.Store then return end
	for _, rec in pairs(ns.Store:Records("bank")) do
		if type(rec) == "table" and rec.kind == "money" then self:RecordMoney(rec) end
	end
end

function Log:DebugLines()
	local S, logs, entries = ns.Store, 0, 0
	if S and ns.GuildKey and ns.GuildKey:Current() then
		for _, rec in pairs(S:Records("bank")) do
			if type(rec) == "table" and rec.kind == "log" then logs = logs + 1 entries = entries + (rec.n or 0) end
		end
	end
	local lines = { ("BankLog: %d log record(s) with %d entries, %d money point(s)"):format(logs, entries, #self:History()) }
	if compat() and compat().InCombat() then
		lines[#lines + 1] = "  who saw each deposit: not counted in combat"
	elseif ns.GuildKey and ns.GuildKey:Current() then
		local n = self:WitnessCounts()
		lines[#lines + 1] = ("  deposits of the last 30 days: %d; seen by two or more players %d, by one officer only %d, by one other player only %d"):format(
			n.total, n.two, n.officer, n.one)
	end
	return lines
end

if ns.addon then
	ns.addon.BankLog = Log
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("BankLog", function() return Log:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("STORE_CHANGED", function(set, id)
			if set == "bank" then
				local rec = ns.Store and ns.Store:Get("bank", id)
				if rec and rec.kind == "money" then Log:RecordMoney(rec) end
			end
		end)
		ns.Bus:On("GUILD_CHANGED", function() decoded, merged = {}, {} end)
	end
	if ns.OnEnable then ns.OnEnable(function() if ns.GuildKey and ns.GuildKey:Current() then Log:Ingest() end end) end
end
