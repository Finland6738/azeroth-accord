-- BankRequests: withdrawal, deposit and donation requests to the guild bank, approved by officers (SPEC-08 BANK-20..BANK-22,
-- SPEC-03 §7, ADR 0009 rule 4, ADR 0005). Lua 5.1.
--
-- A request is a record of the set `bankreq`: id "<requester GUID>:<n>" (n counts the requests of that character) and
--
--   kind      "withdraw" (an item from the bank or gold), "deposit" (an item the requester offers), "donation" (a promise of
--             items or gold)
--   itemID, count   the item and how many, or
--   amount          gold in copper (not for a deposit)
--   tip             optional, only on a withdrawal of an item: whole gold pieces in copper, 1 to 10,000 gold (BANK-26). A
--                   promise: the member deposits it in the bank; the addon never moves gold. Older clients ignore it and
--                   keep it (a decision copies every field)
--   reason    up to 120 characters
--   status    open -> approved | rejected | fulfilled, cancelled (by the requester); see STATUS_RANK
--   name      optional, the requester's character name, so the row keeps it after they leave the guild
--   left      true on a "rejected" record: closed because its author left the guild (issue #505)
--   note      the officer's reason for a rejection (up to 120 characters)
--   history   { { s = status, by = GUID, t = time }, ... } oldest first, at most 8
--   created   server time of the request
--
-- Who writes what (the Store checks it on every client, SPEC-02 §6): the requester or a character of the same account opens
-- or cancels (first hand); only officers move a request to approved, rejected or fulfilled (an authority record: the sender
-- and the author must be officers). An officer's decision is a new revision of the same id, written by the officer.
-- Everyone in the guild sees every request (BANK-21).
--
-- Four eyes (BANK-30, issue #513): no officer approves or fulfils a request of their own account; the Guild Master (rank
-- index 0 in this client's roster) may. Req.SelfDecision says it, for the local write and for a record received.
--
-- Order: two clients that hold different versions of one request keep the same one, the one with the highest status (open <
-- cancelled < approved < rejected < fulfilled), then the highest revision, time and author. So a decision of an officer
-- beats a cancel written at the same moment, and every client ends with the same status. The content of a request (kind,
-- item, count, amount, tip, requester) can never change after it was opened.
--
-- A withdrawal of an item can be picked from the bank as this character sees it (BANK-25): Req:BankItems sums the newest
-- snapshot of every visible tab, and what it shows caps the quantity of a new request (a received record is never checked
-- against the snapshots: every client holds different ones). Everyone sees the tips, as the record reaches the whole
-- guild (BANK-27, SPEC-10 Q16); who is shown them is the one display rule Req.TIP_VISIBLE_TO.
--
-- A request never expires: it lasts until it is withdrawn or answered. When its author is no longer in the guild they cannot
-- withdraw it any more, so an officer's client closes it (BANK-29, Req:Sweep): the status is "rejected" with `left`, not a
-- status of its own, so that an older client accepts the record (it shows Rejected) and every client converges.
--
-- Delivering the item stays manual (mail, trade or the vault): the addon only keeps the record (BANK-24).
local ADDON_NAME, ns = ...
ns = ns or {}
local Req = {}
ns.BankRequests, ns.modules = Req, ns.modules or {}
ns.modules.BankRequests = Req

local type, pairs, ipairs, tostring, tonumber, floor = type, pairs, ipairs, tostring, tonumber, math.floor
local sort = table.sort

Req.KINDS = { "withdraw", "deposit", "donation" }
Req.STATUS_RANK = { open = 1, cancelled = 2, approved = 3, rejected = 4, fulfilled = 5 }
Req.MOVES = {
	open = { approved = true, rejected = true, fulfilled = true, cancelled = true },
	approved = { fulfilled = true, rejected = true },
}
Req.MAX_REASON = 120
Req.MAX_NAME = 64             -- bytes of the requester's name in a record
Req.LEFT_AFTER = 120          -- seconds the author must be missing from complete roster reads before the request closes
Req.SWEEP_DELAY = 1           -- seconds the check waits after a roster rebuild
Req.MAX_OPEN = 5              -- open requests one character may have at once
Req.MAX_COUNT = 9999
Req.MAX_AMOUNT = 1000000000   -- copper: 100,000 gold
Req.MAX_HISTORY = 8
Req.COPPER_PER_GOLD = 10000
Req.MAX_TIP = 100000000       -- copper: 10,000 gold
Req.TIP_VISIBLE_TO = "everyone"   -- SPEC-10 Q16: "everyone", or "officers" (officers, the GM and the requester)

local KIND = { withdraw = true, deposit = true, donation = true }
local WAITING = { open = true, approved = true }

local missing = {}        -- [requester GUID] = server time of the first complete roster read without that player
local sweepQueued = false

local function compat() return ns.Compat end
local function now() return compat() and compat().ServerTime() or 0 end
local function ownGUID() return compat() and compat().Player.GUID() or nil end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end
local function isOfficer() return ns.Role ~= nil and ns.Role:IsOfficer() end

local function int(v, lo, hi) return type(v) == "number" and v == floor(v) and v >= lo and v <= hi end
-- a reason or a note as Req.CleanText writes it: no control characters and no `|` (review DAT-09)
local function text(v, max) return type(v) == "string" and #v <= max and not v:find("[%c|]") end

-- The text of a reason or a note: no control characters and no "|" (which starts a link or a colour), trimmed, shortened.
function Req.CleanText(value)
	if type(value) ~= "string" then return "" end
	value = value:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return ns.Normalize.Cut(value, Req.MAX_REASON)   -- never inside a character (UI-06)
end

-- A name as a record may carry it (no control characters, no `|`, at most MAX_NAME bytes), or nil.
function Req.CleanName(value)
	if type(value) ~= "string" then return nil end
	value = ns.Normalize.Cut((value:gsub("[%c|]", "")), Req.MAX_NAME)
	return value ~= "" and value or nil
end

-- A reason or a note read from a record, safe to show: cleaned like Req.CleanText, nil when empty or not a text. A record
-- held from before the check of DAT-09 may still carry `|` codes.
function Req.SafeText(value)
	if type(value) ~= "string" then return nil end
	value = Req.CleanText(value)
	return value ~= "" and value or nil
end

-- The numbers of the requests already opened by each character of this account in this guild (review DAT-08), kept in
-- the guild's saved data: { [GUID] = highest n }. The records themselves go after 60 days (retention), and a number
-- taken from them alone came back and reused an id that other clients still held (they refuse it: "transition").
local function usedNumbers(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.bankreqSeq) ~= "table" then
		if not create or (ns.Config and ns.Config.IsReadOnly and ns.Config:IsReadOnly("account")) then return nil end
		data.bankreqSeq = {}
	end
	return data.bankreqSeq
end

-- The number of the next request of `guid`: one more than the highest it holds and than the highest it ever used here.
function Req.NextNumber(guid, highest)
	local used = usedNumbers(false)
	local saved = used and tonumber(used[guid]) or 0
	return math.max(tonumber(highest) or 0, saved) + 1
end

local function rememberNumber(guid, n)
	local used = usedNumbers(true)
	if used and (tonumber(used[guid]) or 0) < n then used[guid] = n end
end

-- The item id of an item link, or of a plain number written in the box; nil for anything else.
function Req.ParseItem(value)
	if type(value) == "number" then return int(value, 1, 2147483647) and value or nil end
	if type(value) ~= "string" then return nil end
	local id = value:match("item:(%d+)") or value:match("^%s*(%d+)%s*$")
	id = tonumber(id)
	return id and int(id, 1, 2147483647) and id or nil
end

-- A tip: whole gold pieces, from 1 gold to MAX_TIP, in copper.
function Req.ValidTip(copper)
	return int(copper, Req.COPPER_PER_GOLD, Req.MAX_TIP) and copper % Req.COPPER_PER_GOLD == 0
end

---------------------------------------------------------------------------------------------------------------------
-- Texts: what the views and the Action Center say of a request
---------------------------------------------------------------------------------------------------------------------
function Req.KindText(kind) return ns.L["BANKREQ_KIND_" .. tostring(kind):upper()] end

-- What a request is about: "Linen Cloth x20" or "12g 50s".
function Req.WhatText(r)
	if r.itemID then
		local info = ns.Bank.ItemInfo(r.itemID)
		return (info.name or ns.L["BANK_ITEM_LOADING"]:format(r.itemID)) .. " x" .. (r.count or 1)
	end
	return ns.Bank.MoneyText(r.amount)
end

---------------------------------------------------------------------------------------------------------------------
-- The rules the Store applies (Net/Store.lua)
---------------------------------------------------------------------------------------------------------------------
local function decision(status) return status == "approved" or status == "rejected" or status == "fulfilled" end

local FOUR_EYES = { approved = true, fulfilled = true }

-- Whether two characters are PROVED to be one account (Data/Accounts.lua): the mutual listing or this client's own list.
-- An unknown link, a note's hint or the BattleTag alone prove nothing, so then only the same character counts.
local function provedSame(a, b)
	if a == b then return true end
	local Accounts = ns.Accounts
	if not Accounts then return false end
	for _, guid in ipairs(Accounts:ProofChars(a)) do
		if guid == b then return true end
	end
	local mine = {}
	for _, c in ipairs(Accounts:OwnChars()) do mine[c.guid] = true end
	return mine[a] == true and mine[b] == true
end

-- The Guild Master, as this client's own roster says (rank index 0), never what a sender claims.
local function isGuildMaster(guid)
	local e = ns.Roster and ns.Roster:Member(guid)
	if e then return e.rankIndex == 0 end
	return guid == ownGUID() and ns.Role ~= nil and ns.Role:Get() == "gm"
end

-- Whether the four-eyes rule forbids `officer` to approve or fulfil a request of `requester` (BANK-30).
function Req.SelfDecision(requester, officer)
	if type(requester) ~= "string" or type(officer) ~= "string" then return false end
	return not isGuildMaster(officer) and provedSame(requester, officer)
end

ns.Store.Define("bankreq", {   -- requests: the author opens or cancels its own, officers decide; id = "<requester>:<n>"
	maxBytes = 1536,
	authority = function(rec) return rec.status ~= nil and rec.status ~= "open" and rec.status ~= "cancelled" end,
	authorAny = true,   -- a decision stays valid after its officer was demoted or left (review DAT-03); the sender is an officer
	owner = function(rec, s) return Req.ValidRecord(rec, s) end,
	compare = function(a, b) return Req.Compare(a, b) end,   -- the highest status wins, not the highest rev
	transition = function(held, rec) return Req.Transition(held, rec) end,   -- the content of a request never changes
	expires = function(rec, t)
		return (rec.status == "fulfilled" or rec.status == "rejected" or rec.status == "cancelled") and (rec.time or 0) < t - 60 * 86400
	end,
})

-- The shape of a record, and its owner rule: a decision has to be well formed (its authority is checked by the Store:
-- sender and author are officers) and an approval or a fulfilment not the requester's own account's; an opening or a cancel must be written by the account of the requester.
function Req.ValidRecord(rec, store)
	if type(rec) ~= "table" or type(rec.requester) ~= "string" or type(rec.id) ~= "string" then return false end
	if not rec.requester:find("^Player%-%d+%-%x+$") then return false end
	local n = rec.id:match("^" .. rec.requester:gsub("%-", "%%-") .. ":(%d+)$")
	if not n or #n > 9 then return false end
	if not KIND[rec.kind] or not Req.STATUS_RANK[rec.status] then return false end
	if rec.reason ~= nil and not text(rec.reason, Req.MAX_REASON) then return false end
	if rec.note ~= nil and not text(rec.note, Req.MAX_REASON) then return false end
	if type(rec.created) ~= "number" then return false end
	if rec.name ~= nil and not (text(rec.name, Req.MAX_NAME) and rec.name ~= "") then return false end
	if rec.left ~= nil and not (rec.left == true and rec.status == "rejected") then return false end
	local item = rec.itemID ~= nil
	if item then
		if not (int(rec.itemID, 1, 2147483647) and int(rec.count, 1, Req.MAX_COUNT) and rec.amount == nil) then return false end
	else
		if not (int(rec.amount, 1, Req.MAX_AMOUNT) and rec.count == nil) or rec.kind == "deposit" then return false end
	end
	if rec.tip ~= nil and not (item and rec.kind == "withdraw" and Req.ValidTip(rec.tip)) then return false end
	if type(rec.history) ~= "table" or #rec.history > Req.MAX_HISTORY then return false end
	for _, h in ipairs(rec.history) do
		if type(h) ~= "table" or not Req.STATUS_RANK[h.s] or type(h.by) ~= "string" or #h.by > 40 or type(h.t) ~= "number" then return false end
	end
	if decision(rec.status) then
		if FOUR_EYES[rec.status] and Req.SelfDecision(rec.requester, rec.author) then return false end
		return true
	end
	return store ~= nil and type(rec.author) == "string" and store:SameAccount(rec.requester, rec.author)
end

-- The version to keep (SPEC-03 §7): 1 when `a` replaces `b`, -1 when `b` stays, 0 when they are the same.
function Req.Compare(a, b)
	if b == nil then return 1 end
	local ra, rb = Req.STATUS_RANK[a.status] or 0, Req.STATUS_RANK[b.status] or 0
	if ra ~= rb then return ra > rb and 1 or -1 end
	return ns.Store.Compare(a, b)
end

-- A new version must keep the content of the request it replaces.
function Req.Transition(held, rec)
	return held.requester == rec.requester and held.kind == rec.kind and held.itemID == rec.itemID and held.count == rec.count
		and held.amount == rec.amount and held.tip == rec.tip and held.created == rec.created
end

---------------------------------------------------------------------------------------------------------------------
-- The bank this character sees (BANK-25)
---------------------------------------------------------------------------------------------------------------------
-- What the newest snapshot of every tab this rank may see holds (Bank:Tabs): [itemID] = { itemID, available (the total over
-- the tabs), time and author of the OLDEST of the snapshots that hold it (the age to show) }.
function Req:BankItems()
	local out = {}
	for _, tab in ipairs(ns.Bank and ns.Bank:Tabs() or {}) do
		for _, it in ipairs(tab.items) do
			local e = out[it.itemID]
			if not e then
				e = { itemID = it.itemID, available = 0, time = tab.time, author = tab.author }
				out[it.itemID] = e
			elseif (tab.time or 0) < (e.time or 0) then
				e.time, e.author = tab.time, tab.author
			end
			e.available = e.available + it.count
		end
	end
	return out
end

-- The most a new request for this item may ask: what the visible snapshots hold, for a withdrawal of an item they show;
-- MAX_COUNT for anything else (a deposit, a donation, an item the snapshots do not show: the fallback of a pasted link).
function Req:MaxCount(kind, itemID, items)
	if kind ~= "withdraw" or not itemID then return Req.MAX_COUNT end
	local held = (items or self:BankItems())[itemID]
	if not held or held.available < 1 then return Req.MAX_COUNT end
	return math.min(held.available, Req.MAX_COUNT)
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
-- The names of the requesters this client has seen in the roster, kept in the guild's saved data ({ [GUID] = name }): for
-- a request written without one (an older version) once its author has left.
local function savedNames(create)
	local data = ns.GuildKey and ns.GuildKey:Data()
	if not data then return nil end
	if type(data.bankreqNames) ~= "table" then
		if not create or (ns.Config and ns.Config.IsReadOnly and ns.Config:IsReadOnly("account")) then return nil end
		data.bankreqNames = {}
	end
	return data.bankreqNames
end

local function safeName(v) return ns.Accounts and ns.Accounts.SafeName(v) or nil end

-- The name in the character's own accounts record, or nil.
local function accountName(guid)
	local rec = ns.Store and ns.Store:Get("accounts", guid)
	for _, c in ipairs(rec and type(rec.chars) == "table" and rec.chars or {}) do
		if type(c) == "table" and c.guid == guid then return safeName(c.name) end
	end
	return nil
end

-- The requester's name: the roster's while they are in the guild, else the one the request carries, else the one this
-- client saw, else their accounts record's. nil when nobody knows it.
function Req:NameOf(rec)
	local guid = rec and rec.requester
	if type(guid) ~= "string" then return nil end
	local e = ns.Roster and ns.Roster:ByGUID(guid)
	if e then return e.short or e.name end
	local saved = savedNames(false)
	return safeName(rec.name) or safeName(saved and ns.Compat.WithoutForever(saved[guid])) or accountName(guid)
end

local function sameAccount(guid)
	local me = ownGUID()
	return me ~= nil and ns.Store ~= nil and ns.Store:SameAccount(me, guid)
end

-- Whether this player is shown the tip of a request of `requester` (BANK-27, SPEC-10 Q16).
function Req:CanSeeTip(requester)
	return Req.TIP_VISIBLE_TO == "everyone" or isOfficer() or sameAccount(requester)
end

-- The requests as rows for a view: newest first. opts.status = a set { open = true, ... } (nil = all), opts.own = only the
-- requests of this player's account, opts.search filters by requester name, item name or reason.
--   { id, kind, status, left (closed because the author left the guild), requester, name, itemID, count, amount, tip (nil
--     when this player may not see it), reason, note, history, created, time, own, canCancel,
--     moves = { "approved", ... } (what this officer may do next), blocked = { approved = true, fulfilled = true } on a
--     request of the officer's own account (BANK-30), else nil }
-- opts.yield (a job of the executor): called between two requests; the records are taken in one go before.
function Req:List(opts)
	opts = opts or {}
	local S = ns.Store
	if not S then return {} end
	local officer = isOfficer()
	local out = {}
	local records = {}
	for _, rec in pairs(S:Records("bankreq")) do records[#records + 1] = rec end
	for _, rec in ipairs(records) do
		if type(rec) == "table" and rec.del ~= true and Req.STATUS_RANK[rec.status] and type(rec.requester) == "string"
			and (opts.status == nil or opts.status[rec.status]) then
			if opts.yield then opts.yield() end
			local own = sameAccount(rec.requester)
			if not opts.own or own then
				local moves, blocked = {}, nil
				if officer and Req.MOVES[rec.status] then
					for to in pairs(Req.MOVES[rec.status]) do if to ~= "cancelled" then moves[#moves + 1] = to end end
					sort(moves, function(a, b) return Req.STATUS_RANK[a] < Req.STATUS_RANK[b] end)
					if Req.SelfDecision(rec.requester, ownGUID()) then blocked = FOUR_EYES end
				end
				out[#out + 1] = {
					id = rec.id, kind = rec.kind, status = rec.status, left = rec.left == true or nil, requester = rec.requester,
					name = self:NameOf(rec),
					itemID = rec.itemID, count = rec.count, amount = rec.amount, reason = Req.SafeText(rec.reason), note = Req.SafeText(rec.note),
					tip = self:CanSeeTip(rec.requester) and rec.tip or nil,
					history = rec.history or {}, created = rec.created, time = rec.time, own = own,
					canCancel = own and rec.status == "open", moves = moves, blocked = blocked,
				}
			end
		end
	end
	sort(out, function(a, b)
		if (a.created or 0) ~= (b.created or 0) then return (a.created or 0) > (b.created or 0) end
		return a.id < b.id
	end)
	return out
end

function Req:Get(id)
	for _, r in ipairs(self:List()) do if r.id == id then return r end end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The requesters' ranks (BANK-28)
---------------------------------------------------------------------------------------------------------------------
Req.RANK_DAYS = 90
-- { from this many fulfilled withdrawals in the last RANK_DAYS days, id }, lowest first.
Req.RANKS = { { 0, "new" }, { 1, "occasional" }, { 3, "regular" }, { 6, "frequent" }, { 10, "greeder" } }

function Req.RankOf(received)
	local id = Req.RANKS[1][2]
	for _, r in ipairs(Req.RANKS) do if (received or 0) >= r[1] then id = r[2] end end
	return id
end

-- The key under which the requests of a player's characters are counted together (the donations use the same one).
function Req.AccountOf(guid)
	return ns.Accounts and ns.Accounts:AccountKey(guid) or guid
end

local function fulfilledAt(rec)
	for i = #(rec.history or {}), 1, -1 do
		if rec.history[i].s == "fulfilled" then return rec.history[i].t end
	end
	return rec.time
end

-- Account key -> { asked, rejected (withdrawals opened in the last RANK_DAYS days), received (fulfilled in those days),
-- last (when the newest of these was fulfilled) }. Deposits and donations give to the bank and are not counted. A player
-- without a row asked and received nothing.
function Req:Standings()
	local out = {}
	local cutoff = (ns.Compat and ns.Compat.ServerTime() or 0) - Req.RANK_DAYS * 86400
	for _, rec in pairs(ns.Store and ns.Store:Records("bankreq") or {}) do
		if type(rec) == "table" and rec.del ~= true and rec.kind == "withdraw" and type(rec.requester) == "string" then
			local done = rec.status == "fulfilled" and fulfilledAt(rec) or nil
			if done and done < cutoff then done = nil end
			local recent = (rec.created or 0) >= cutoff
			if recent or done then
				local key = Req.AccountOf(rec.requester)
				local s = out[key]
				if not s then
					s = { asked = 0, received = 0, rejected = 0 }
					out[key] = s
				end
				if recent then s.asked = s.asked + 1 end
				if recent and rec.status == "rejected" and not rec.left then s.rejected = s.rejected + 1 end
				if done then
					s.received = s.received + 1
					if not s.last or done > s.last then s.last = done end
				end
			end
		end
	end
	return out
end

-- How many requests are open (waiting for an officer).
function Req:OpenCount()
	local n = 0
	for _, rec in pairs(ns.Store and ns.Store:Records("bankreq") or {}) do
		if type(rec) == "table" and rec.status == "open" and rec.del ~= true then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------------------------------------------------
-- Opens a request: spec = { kind, itemID | amount, count, tip (copper; nil or 0 = none), reason }. Returns the record, or
-- false and a reason: "guild", "kind", "item" (a deposit needs one), "count", "stock" (more than the bank shows; a third
-- value gives the most it may ask), "amount", "tip" (not whole gold within MAX_TIP, or not on a withdrawal of an item),
-- "limit" (too many open requests), or the Store's reason.
function Req:Create(spec)
	local S, me = ns.Store, ownGUID()
	if not (S and me and ns.GuildKey and ns.GuildKey:Current()) then return false, "guild" end
	if type(spec) ~= "table" or not KIND[spec.kind] then return false, "kind" end
	local fields = { kind = spec.kind, requester = me, status = "open", created = now(), reason = Req.CleanText(spec.reason) }
	if spec.itemID ~= nil then
		local id = Req.ParseItem(spec.itemID)
		if not id then return false, "item" end
		if not int(spec.count, 1, Req.MAX_COUNT) then return false, "count" end
		local most = self:MaxCount(spec.kind, id)
		if spec.count > most then return false, "stock", most end
		fields.itemID, fields.count = id, spec.count
	else
		if spec.kind == "deposit" then return false, "item" end
		if not int(spec.amount, 1, Req.MAX_AMOUNT) then return false, "amount" end
		fields.amount = spec.amount
	end
	if spec.tip ~= nil and spec.tip ~= 0 then
		if not (spec.kind == "withdraw" and fields.itemID and Req.ValidTip(spec.tip)) then return false, "tip" end
		fields.tip = spec.tip
	end
	if fields.reason == "" then fields.reason = nil end
	local member = ns.Roster and ns.Roster:ByGUID(me)
	fields.name = Req.CleanName(member and (member.short or member.name))
	local open, highest = 0, 0
	for id, rec in pairs(S:Records("bankreq")) do
		if type(rec) == "table" and rec.requester == me then
			local n = tonumber(id:match(":(%d+)$"))
			if n and n > highest then highest = n end
			if rec.status == "open" and rec.del ~= true then open = open + 1 end
		end
	end
	if open >= Req.MAX_OPEN then return false, "limit" end
	fields.history = { { s = "open", by = me, t = fields.created } }
	local n = Req.NextNumber(me, highest)
	local rec, why = S:Put("bankreq", me .. ":" .. n, fields)
	if not rec then return false, why end
	rememberNumber(me, n)
	emit("BANKREQ_CHANGED", rec.id, "open")
	return rec
end

-- `left` = true: the close of a request whose author left the guild (with `name`, the author's, when the record has none)
local function advance(id, status, note, by, left, name)
	local S = ns.Store
	local held = S and S:Get("bankreq", id)
	if not held or held.del == true then return false, "missing" end
	if not (Req.MOVES[held.status] and Req.MOVES[held.status][status]) then return false, "status" end
	local fields = S.Copy(held)
	fields.id, fields.author, fields.rev, fields.time = nil, nil, nil, nil
	fields.status = status
	if status == "rejected" then
		local n = Req.CleanText(note)
		fields.note = n ~= "" and n or nil
	end
	local history = {}
	for _, h in ipairs(held.history or {}) do history[#history + 1] = h end
	history[#history + 1] = { s = status, by = by, t = now(), left = left or nil }
	if left then
		fields.left = true
		fields.name = fields.name or Req.CleanName(name)
	end
	while #history > Req.MAX_HISTORY do table.remove(history, 2) end   -- the opening stays
	fields.history = history
	local rec, why = S:Put("bankreq", id, fields)
	if not rec then return false, why end
	emit("BANKREQ_CHANGED", id, status)
	return rec
end

-- The requester (or a character of the same account) cancels an open request.
function Req:Cancel(id)
	local S, me = ns.Store, ownGUID()
	local held = S and S:Get("bankreq", id)
	if not (me and held) then return false, "missing" end
	if not sameAccount(held.requester) then return false, "owner" end
	if held.status ~= "open" then return false, "status" end
	return advance(id, "cancelled", nil, me)
end

-- An officer moves a request: status = "approved", "rejected" (with an optional note) or "fulfilled".
function Req:Decide(id, status, note)
	local me = ownGUID()
	if not me then return false, "player" end
	if not isOfficer() then return false, "officer" end
	if not (status == "approved" or status == "rejected" or status == "fulfilled") then return false, "status" end
	local held = ns.Store and ns.Store:Get("bankreq", id)
	if held and FOUR_EYES[status] and Req.SelfDecision(held.requester, me) then return false, "own" end
	return advance(id, status, note, me)
end

---------------------------------------------------------------------------------------------------------------------
-- Authors who left the guild (BANK-29)
---------------------------------------------------------------------------------------------------------------------
-- A roster read that may close requests: every member of the guild, each with a GUID, the player among them.
local function completeRoster()
	local R, me = ns.Roster, ownGUID()
	if not (R and me and R:IsComplete() and R:ByGUID(me)) then return false end
	for _, e in ipairs(R:Members()) do
		if not e.guid then return false end
	end
	return true
end

-- Whether the player who asked is still in the guild: the character itself, or another character proved to be the same
-- player (Accounts:ProofChars: mutual listing or this client's own list, never the BattleTag alone).
local function stillMember(requester)
	local R = ns.Roster
	if R:ByGUID(requester) then return true end
	for _, guid in ipairs(ns.Accounts and ns.Accounts:ProofChars(requester) or {}) do
		if R:ByGUID(guid) then return true end
	end
	return false
end

-- After a complete roster read: keeps the requesters' names and, on an officer's client, closes the open and approved
-- requests whose author has been missing for LEFT_AFTER seconds of such reads (so a read that is behind for a moment
-- closes nothing). The close is an officer's decision like any other: "fulfilled" still wins over it (STATUS_RANK).
-- Returns how many requests it closed.
function Req:Sweep()
	local S = ns.Store
	if not (S and ns.GuildKey and ns.GuildKey:Current()) or (ns.Demo and ns.Demo:IsActive()) then return 0 end
	if not completeRoster() then return 0 end
	local me, t, officer = ownGUID(), now(), isOfficer()
	local requesters, away, gone = {}, {}, {}
	for id, rec in pairs(S:Records("bankreq")) do
		if type(rec) == "table" and rec.del ~= true and type(rec.requester) == "string" then
			local guid = rec.requester
			requesters[guid] = true
			local e = ns.Roster:ByGUID(guid)
			if e then
				local name = Req.CleanName(e.short or e.name)
				local names = name and savedNames(true)
				if names and not ns.Compat.SameName(names[guid], name) then names[guid] = ns.Compat.SavedName(name, true) end
			end
			if officer and WAITING[rec.status] and not stillMember(guid) then
				away[guid] = true
				missing[guid] = missing[guid] or t
				if t - missing[guid] >= Req.LEFT_AFTER then gone[#gone + 1] = { id = id, name = self:NameOf(rec) } end
			end
		end
	end
	for guid in pairs(missing) do
		if not away[guid] then missing[guid] = nil end
	end
	local names = savedNames(false)
	for guid in pairs(names or {}) do
		if not requesters[guid] then names[guid] = nil end
	end
	sort(gone, function(a, b) return a.id < b.id end)
	local closed = 0
	for _, g in ipairs(gone) do
		if advance(g.id, "rejected", nil, me, true, g.name) then closed = closed + 1 end
	end
	return closed
end

-- The check after a roster rebuild, a moment later: a rebuild may happen while a list of requests is being read.
-- When the roster changed again meanwhile, nothing is read (a read would rebuild at once, past the delays of Roster):
-- the rebuild that follows queues the check again.
function Req:QueueSweep()
	if sweepQueued then return end
	sweepQueued = true
	local function run()
		sweepQueued = false
		if ns.Roster and ns.Roster:IsStale() then return end
		Req:Sweep()
	end
	if not (compat() and compat().After(Req.SWEEP_DELAY, run)) then run() end
end

function Req:ForgetMissing()
	missing, sweepQueued = {}, false
end

function Req:DebugLines()
	local counts = { open = 0, approved = 0, rejected = 0, fulfilled = 0, cancelled = 0 }
	for _, rec in pairs(ns.Store and ns.GuildKey and ns.GuildKey:Current() and ns.Store:Records("bankreq") or {}) do
		if type(rec) == "table" and counts[rec.status] then counts[rec.status] = counts[rec.status] + 1 end
	end
	return { ("BankRequests: %d open, %d approved, %d fulfilled, %d rejected, %d cancelled"):format(counts.open, counts.approved,
		counts.fulfilled, counts.rejected, counts.cancelled) }
end

if ns.addon then
	ns.addon.BankRequests = Req
	if ns.addon.AddDebugSection then ns.addon:AddDebugSection("BankRequests", function() return Req:DebugLines() end) end
	if ns.Bus then
		ns.Bus:On("ROSTER_UPDATED", function() Req:QueueSweep() end)
		ns.Bus:On("GUILD_CHANGED", function() Req:ForgetMissing() end)
	end
end
