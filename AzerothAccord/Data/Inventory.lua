-- Inventory: what the characters of this account own, read from the game and kept on this computer only (M13.4;
-- SPEC-17 §5.4, §5.5; ECO-05; SPEC-10 Q44). THE MODULE M17 REUSES (the professions assistant). Lua 5.1.
--
-- AzerothAccordPersonalDB.inventory (Config.db.personal.inventory, the Personal file of M19.1; moved there from
-- Config.db.account.inventory once, at the first read, in M19.3: SPEC-23 §3.1, Q107. The demo keeps its invented one in
-- the copy of the account table, as before; a Personal file from a newer Accord, read-only, leaves it in the account file)
--   [realm key][GUID] = { name, faction, bags = { [item] = n }, bank = { [item] = n },
--     bankFree, bankSlots (free and all slots of the character's bank, read with it, #514),
--     mail = { { i = item, n, x = server time the message expires } }, mailMoney = { { c = copper, x } }, worn = { [slot] = item }, bagsAt, bankAt, mailAt,
--     wornAt, mailPartial }
-- inventory["*"] = { bank = { [item] = n }, bankAt }: the account bank (Accountbanktab), when the client
--     has one [verify], counted once for every character.
-- Never a record, never sent, never in the backup or a summary; "Delete guild data" (M6.1) leaves it (it belongs to no guild).
--
--   bags   the bags 0-5 (Enum.BagIndex Backpack..ReagentBag): at login, BAG_UPDATE_DELAYED (after DELAY seconds, the
--          burst gathered) and PLAYER_LOGOUT
--   bank   with the bank open (BANKFRAME_OPENED, or the interaction manager's Banker): the character bank tabs 6-14, else
--          the single container -2 [verify]; read again while it is open on PLAYERBANKSLOTS_CHANGED and BAG_UPDATE_DELAYED
--          (after DELAY seconds, the burst gathered: sorting fires one event per slot, #466), BANK_SETTLE seconds after it
--          opened, on BANK_TABS_CHANGED and PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED (a tab bought or changed without a
--          BAG_UPDATE; same DELAY) and when it closes (fix of M19.1, SPEC-23 §3.4). The game does not
--          always have the bank loaded when it opens: a read that finds no bank container with slots keeps the last read
--          (and its time) and tries again after BANK_SETTLE.
--   mail   with the mailbox open (MAIL_SHOW, MAIL_INBOX_UPDATE): the attachments and the money (`mailMoney`, #453; read at
--          `mailAt`, nil when there is none) of every message except cash on delivery; `mailPartial` when the game holds more messages than it shows. READ_MAIL = false switches the part off.
--   worn   what the character wears (M18.10, SPEC-24 §8.3, Q120): GetInventoryItemID of the slots 1-19 at login and
--          WORN_DELAY seconds after PLAYER_EQUIPMENT_CHANGED (a burst gathered); item IDs only. For the "you have it" of
--          the gear sets (Data/BuildKit.lua): never added to `owned` (an item worn is no material of a recipe).
--   No read in combat lockdown: it waits for PLAYER_REGEN_ENABLED.
--
--   Inventory:Count(item, opts) -> { owned, bags, bank, mail, account, alts = { [GUID] = n }, others = { [GUID] = n },
--       guildBank, guildBankAt, ages = { bags, bank, mail }, worn (worn by the connected character),
--       wornBy = { [GUID] = n } (worn by another character of the account) }
--       opts = { alts = true, mail = true, guildBank = false } (nil = those defaults). owned = bags + bank + mail of the
--       character + account bank + the alts that count (the same realm and faction: the ones mail can reach); the other
--       alts are in `others` and never in owned; the guild bank (Accord's snapshot, M5) only in its own field.
--   Inventory:CountMany(items, opts) -> { [item] = Count }
--   Inventory:Characters() -> { { guid, name, realm, faction, counts (same realm and faction), own, bagsAt, bankAt,
--       mailAt, mailPartial } }, the connected character first
--   Inventory:ReadBags(), :ReadBank(), :ReadMail(), :ReadWorn()   (the event handlers call them; the tests too)
--   Inventory:MailMoney(guid, t) -> copper waiting in messages not expired (0 when none), and when it was read
--   Inventory:PartAt(guid, part), :Forget(guid)   for the Personal registry (Data/Characters.lua parts bags, bank, mail)
--   Inventory.Root(create) the saved table (personal file, or the demo's copy), for the modules that walk it
-- Switches: Core/Features.lua "econ" (M13.4) or "personal" (M19.3: the search and the item tooltips); both off: nothing
-- is read. Bus: INVENTORY_CHANGED(guid) when a part of a character changed.
local ADDON_NAME, ns = ...
ns = ns or {}
local Inv = {}
ns.Inventory, ns.modules = Inv, ns.modules or {}
ns.modules.Inventory = Inv

local type, pairs, ipairs, next = type, pairs, ipairs, next

Inv.READ_MAIL = true       -- the one switch of the mail part (SPEC-17 §5.4: off when M13.11 finds it unreliable)
Inv.DELAY = 0.5            -- seconds BAG_UPDATE_DELAYED bursts are gathered
Inv.BANK_SETTLE = 2        -- seconds after the bank opened (or a read found it not loaded) for the read again
Inv.WORN_DELAY = 2         -- seconds PLAYER_EQUIPMENT_CHANGED bursts are gathered (SPEC-24 §8.3)
Inv.ACCOUNT_KEY = "*"
-- Enum.PlayerInteractionType when the client has no Enum [verify]: Banker 8, MailInfo 17, AccountBanker 68.
Inv.BANKER, Inv.MAILBOX, Inv.ACCOUNT_BANKER = 8, 17, 68
Inv.EVENTS = { "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED",
	"BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE",
	"PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
	"BANK_TABS_CHANGED", "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED", "PLAYER_EQUIPMENT_CHANGED" }

local state
local function resetState()
	state = { bankOpen = false, mailOpen = false, pending = {}, timer = false, wornTimer = false,
		reads = { bags = 0, bank = 0, mail = 0, worn = 0 },
		bankUnloaded = 0, settle = false, epoch = ((state and state.epoch) or 0) + 1 }
	Inv.state = state
end
resetState()

local function compat() return ns.Compat end
local function now() return compat().ServerTime() end
local function emit(event, ...) if ns.Bus then ns.Bus:Emit(event, ...) end end

function Inv.Enabled() return ns.Features ~= nil and (ns.Features.On("econ") or ns.Features.On("personal")) end

---------------------------------------------------------------------------------------------------------------------
-- The saved table
---------------------------------------------------------------------------------------------------------------------
local function demo() return ns.Demo ~= nil and ns.Demo:IsActive() end

-- Moves the M13.4 table of the account file into the personal file (Q107): every realm and character the personal one
-- does not have yet, then the account's is dropped. Returns how many entries moved.
local function migrate(account, personal)
	local old, moved = account.inventory, 0
	if type(old) ~= "table" then return 0 end
	if type(personal.inventory) ~= "table" then personal.inventory = {} end
	local new = personal.inventory
	for key, list in pairs(old) do
		if type(list) == "table" then
			if type(new[key]) ~= "table" then new[key] = {} end
			if key == Inv.ACCOUNT_KEY then
				for k, v in pairs(list) do if new[key][k] == nil then new[key][k] = v end end
				moved = moved + 1
			else
				for guid, e in pairs(list) do
					if new[key][guid] == nil and type(e) == "table" then new[key][guid] = e moved = moved + 1 end
				end
			end
		end
	end
	account.inventory = nil
	state.migrated = (state.migrated or 0) + moved
	return moved
end

-- The saved table: the personal file (M19.3), the account file's copy in the demo, or the account file when the personal
-- file is read-only (from a newer Accord).
local function root(create)
	local db = ns.Config and ns.Config.db
	local account = db and db.account
	if not account then return nil end
	local personal = db.personal
	local home = account
	if not demo() and type(personal) == "table" and not (ns.Config.IsReadOnly and ns.Config:IsReadOnly("personal")) then
		if account.inventory ~= nil then migrate(account, personal) end
		home = personal
	end
	if type(home.inventory) ~= "table" then
		if not create then return nil end
		home.inventory = {}
	end
	return home.inventory
end
Inv.Root = root

local function realmKey() return compat().Player.RealmKey() end

-- The entry of the connected character (made when `create`).
local function mine(create)
	local guid = compat().Player.GUID()
	local r = guid and root(create)
	if not r then return nil, guid end
	local key = realmKey()
	if type(r[key]) ~= "table" then
		if not create then return nil, guid end
		r[key] = {}
	end
	local e = r[key][guid]
	if type(e) ~= "table" then
		if not create then return nil, guid end
		e = {}
		r[key][guid] = e
	end
	if create then e.name, e.faction = compat().PairSaved(compat().Player.FullName(), key, e.name), compat().Player.Faction() end
	return e, guid
end

local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if b[k] ~= v then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local function sameMail(a, b)
	if type(a) ~= "table" or #a ~= #b then return false end
	for i, m in ipairs(a) do
		local o = b[i]
		if m.i ~= o.i or m.n ~= o.n or m.x ~= o.x then return false end
	end
	return true
end

local function sameMoney(a, b)
	a, b = a or {}, b or {}
	if #a ~= #b then return false end
	for i, m in ipairs(a) do
		if m.c ~= b[i].c or m.x ~= b[i].x then return false end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------------------------------------------------
local function ready()
	if not Inv.Enabled() then return false end
	if demo() then return false end   -- the demo shows invented counts (SPEC-17 §11)
	if compat().InCombat() then return false end
	return true
end

-- At logout (`leaving`) the client may answer with empty containers: they never replace a read with items (#563).
local function gone(leaving, counts, old)
	return leaving and next(counts) == nil and type(old) == "table" and next(old) ~= nil
end

function Inv:ReadBags(leaving)
	if not ready() then
		if Inv.Enabled() then state.pending.bags = true end
		return false
	end
	local e, guid = mine(true)
	if not e then return false end
	local counts, used = compat().Container.Count(compat().Container.BAGS)
	if used == 0 or gone(leaving, counts, e.bags) then return false end   -- no bag has slots: not loaded
	local changed = not same(e.bags, counts)
	e.bags, e.bagsAt = counts, now()
	if ns.Diary then ns.Diary:Items(guid, "bags", counts) end   -- the epic items of the diary (M19.13)
	state.reads.bags = state.reads.bags + 1
	if changed then emit("INVENTORY_CHANGED", guid) end
	return true
end

function Inv:ReadBank(leaving)
	if not (state.bankOpen and ready()) then
		if state.bankOpen and Inv.Enabled() then state.pending.bank = true end
		return false
	end
	local e, guid = mine(true)
	if not e then return false end
	local C = compat().Container
	local counts, used = C.Count(C.BANK_TABS)
	local space = C.BANK_TABS
	if used == 0 then counts, used = C.Count({ C.BANK }) space = { C.BANK } end
	if used == 0 then
		-- no bank container has slots: the game has not loaded the bank yet. Keep the last read; try again soon.
		state.bankUnloaded = state.bankUnloaded + 1
		Inv.SettleBank()
		return false
	end
	if gone(leaving, counts, e.bank) then return false end
	local changed = not same(e.bank, counts)
	local free, total = C.Space(space)   -- the free slots of the character's own bank (#514)
	if e.bankFree ~= free or e.bankSlots ~= total then changed = true end
	e.bank, e.bankAt, e.bankFree, e.bankSlots = counts, now(), free, total
	if ns.Diary then ns.Diary:Items(guid, "bank", counts) end
	local shared, sharedUsed = C.Count(C.ACCOUNT_TABS)
	if sharedUsed == 0 then shared, sharedUsed = C.Count({ C.ACCOUNT }) end
	if sharedUsed > 0 then
		local r = root(true)
		local acc = type(r[Inv.ACCOUNT_KEY]) == "table" and r[Inv.ACCOUNT_KEY] or {}
		r[Inv.ACCOUNT_KEY] = acc
		if not gone(leaving, shared, acc.bank) then
			if not same(acc.bank, shared) then changed = true end
			acc.bank, acc.bankAt = shared, now()
		end
	end
	state.reads.bank = state.reads.bank + 1
	if changed then emit("INVENTORY_CHANGED", guid) end
	return true
end

function Inv:ReadMail()
	if not (Inv.READ_MAIL and state.mailOpen and ready()) then
		if Inv.READ_MAIL and state.mailOpen and Inv.Enabled() then state.pending.mail = true end
		return false
	end
	local e, guid = mine(true)
	if not e then return false end
	local M, t = compat().Mail, now()
	local shown, total = M.Count()
	local list, money, max = {}, {}, M.MaxAttachments()
	for i = 1, shown do
		local h = M.Header(i)
		if h and h.cod <= 0 and (h.hasItem or h.money > 0) then
			local x = h.daysLeft and (t + math.floor(h.daysLeft * 86400)) or nil
			if h.money > 0 then money[#money + 1] = { c = h.money, x = x } end
			for a = 1, h.hasItem and max or 0 do
				local id, n = M.Item(i, a)
				if id then list[#list + 1] = { i = id, n = n, x = x } end
			end
		end
	end
	local partial = total > shown or nil
	local changed = not sameMail(e.mail, list) or not sameMoney(e.mailMoney, money) or e.mailPartial ~= partial
	e.mail, e.mailMoney, e.mailAt, e.mailPartial = list, money[1] and money or nil, t, partial
	if ns.GoldHistory then ns.GoldHistory:RecordMail(guid, (self:MailMoney(guid, t))) end   -- the day's value (#453)
	state.reads.mail = state.reads.mail + 1
	if changed then emit("INVENTORY_CHANGED", guid) end
	return true
end

-- What the character wears, item IDs only (SPEC-24 §8.3).
function Inv:ReadWorn()
	if not ready() then
		if Inv.Enabled() then state.pending.worn = true end
		return false
	end
	local e, guid = mine(true)
	if not e then return false end
	local worn = compat().Container.Worn()
	local changed = not same(e.worn, worn)
	e.worn, e.wornAt = worn, now()
	if ns.Diary then ns.Diary:Items(guid, "worn", worn, true) end
	state.reads.worn = state.reads.worn + 1
	if changed then emit("INVENTORY_CHANGED", guid) end
	return true
end

-- Gathers a burst of PLAYER_EQUIPMENT_CHANGED: one read WORN_DELAY seconds after the first.
local function wornLater()
	if state.wornTimer then return end
	state.wornTimer = true
	local epoch = state.epoch
	local function fire()
		if epoch ~= state.epoch then return end
		state.wornTimer = false
		Inv:ReadWorn()
	end
	if not compat().After(Inv.WORN_DELAY, fire) then fire() end
end
Inv.WornLater = wornLater

-- One read of the bank BANK_SETTLE seconds from now while it stays open (one at a time).
function Inv.SettleBank()
	if state.settle then return end
	state.settle = true
	local epoch = state.epoch
	local function fire()
		if epoch ~= state.epoch then return end
		state.settle = false
		if state.bankOpen then Inv:ReadBank() end
	end
	if not compat().After(Inv.BANK_SETTLE, fire) then state.settle = false end
end

-- Gathers a burst of bag or bank events: one read DELAY seconds after the first.
local function later()
	if state.timer then return end
	state.timer = true
	local epoch = state.epoch
	local function fire()
		if epoch ~= state.epoch then return end
		state.timer = false
		Inv:ReadBags()
		if state.bankOpen then Inv:ReadBank() end
	end
	if not compat().After(Inv.DELAY, fire) then fire() end
end

local function interaction(kind)
	local enum = type(Enum) == "table" and Enum.PlayerInteractionType or nil
	local banker = type(enum) == "table" and enum.Banker or Inv.BANKER
	local account = type(enum) == "table" and enum.AccountBanker or Inv.ACCOUNT_BANKER
	local mail = type(enum) == "table" and enum.MailInfo or Inv.MAILBOX
	if kind == banker or kind == account then return "bank" end
	if kind == mail then return "mail" end
	return nil
end

function Inv:OnEvent(event, arg)
	if not Inv.Enabled() then return end
	if event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" then
		later()
		if event == "PLAYER_ENTERING_WORLD" then wornLater() end
	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		wornLater()
	elseif event == "PLAYER_LOGOUT" then
		self:ReadBags(true)
		if state.bankOpen then self:ReadBank(true) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local p = state.pending
		state.pending = {}
		if p.bags then self:ReadBags() end
		if p.bank then self:ReadBank() end
		if p.mail then self:ReadMail() end
		if p.worn then self:ReadWorn() end
	elseif event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and interaction(arg) == "bank") then
		state.bankOpen = true
		if self:ReadBank() then Inv.SettleBank() end
	elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and interaction(arg) == "bank") then
		if state.bankOpen then self:ReadBank() end
		state.bankOpen = false
	elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "BANK_TABS_CHANGED"
		or event == "PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED" then
		if state.bankOpen then later() end
	elseif event == "MAIL_SHOW" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and interaction(arg) == "mail") then
		state.mailOpen = true
		self:ReadMail()
	elseif event == "MAIL_INBOX_UPDATE" then
		self:ReadMail()
	elseif event == "MAIL_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and interaction(arg) == "mail") then
		state.mailOpen = false
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------------------------------------------------
local function mailOf(e, item, t)
	local n = 0
	for _, m in ipairs(type(e.mail) == "table" and e.mail or {}) do
		if m.i == item and (not m.x or m.x > t) then n = n + m.n end
	end
	return n
end

local function partOf(e, key, item) return type(e[key]) == "table" and e[key][item] or 0 end

local function defaults(opts)
	opts = opts or {}
	return { alts = opts.alts ~= false, mail = opts.mail ~= false and Inv.READ_MAIL, guildBank = opts.guildBank == true }
end

-- The characters of the account the inventory knows: `counts` says whether their parts may be added (same realm and
-- faction as the connected character).
function Inv:Characters()
	local out = {}
	local r = root(false)
	if not r then return out end
	local myGuid, myRealm, myFaction = compat().Player.GUID(), realmKey(), compat().Player.Faction()
	for realm, chars in pairs(r) do
		if realm ~= Inv.ACCOUNT_KEY and type(chars) == "table" then
			for guid, e in pairs(chars) do
				if type(e) == "table" then
					local own = guid == myGuid
					out[#out + 1] = { guid = guid, name = compat().PairName(e.name, realm) or "?", realm = realm, faction = e.faction, own = own,
						counts = own or (realm == myRealm and (e.faction == nil or myFaction == nil or e.faction == myFaction)),
						bagsAt = e.bagsAt, bankAt = e.bankAt, mailAt = e.mailAt, mailPartial = e.mailPartial, entry = e }
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.own ~= b.own then return a.own end
		if a.counts ~= b.counts then return a.counts end
		if a.name ~= b.name then return a.name < b.name end
		return a.guid < b.guid
	end)
	return out
end

local function countWith(chars, acc, guildItems, item, o, t)
	local out = { owned = 0, bags = 0, bank = 0, mail = 0, account = 0, alts = {}, others = {}, ages = {}, worn = 0,
		wornBy = {} }
	for _, c in ipairs(chars) do
		local e = c.entry
		local worn = 0
		for _, id in pairs(type(e.worn) == "table" and e.worn or {}) do if id == item then worn = worn + 1 end end
		if c.own then out.worn = worn elseif worn > 0 then out.wornBy[c.guid] = worn end
		local mail = o.mail and mailOf(e, item, t) or 0
		local n = partOf(e, "bags", item) + partOf(e, "bank", item) + mail
		if c.own then
			out.bags, out.bank, out.mail = partOf(e, "bags", item), partOf(e, "bank", item), mail
			out.ages = { bags = e.bagsAt, bank = e.bankAt, mail = o.mail and e.mailAt or nil }
			out.owned = out.owned + n
		elseif n > 0 then
			if c.counts and o.alts then
				out.alts[c.guid] = n
				out.owned = out.owned + n
			else
				out.others[c.guid] = n
			end
		end
	end
	if acc then
		out.account = partOf(acc, "bank", item)
		out.owned = out.owned + out.account
	end
	if guildItems then
		local held = guildItems[item]
		out.guildBank = held and held.available or 0
		out.guildBankAt = held and held.time or nil
	end
	return out
end

local function guildItems(o)
	if not (o.guildBank and ns.BankRequests and ns.GuildKey and ns.GuildKey:Current()) then return nil end
	return ns.BankRequests:BankItems()
end

local function account()
	local r = root(false)
	local acc = r and r[Inv.ACCOUNT_KEY]
	return type(acc) == "table" and acc or nil
end

function Inv:Count(item, opts)
	local o = defaults(opts)
	return countWith(self:Characters(), account(), guildItems(o), item, o, now())
end

function Inv:CountMany(items, opts)
	local o, out = defaults(opts), {}
	local chars, acc, guild, t = self:Characters(), account(), guildItems(defaults(opts)), now()
	for _, item in ipairs(type(items) == "table" and items or {}) do
		if not out[item] then out[item] = countWith(chars, acc, guild, item, o, t) end
	end
	return out
end

function Inv:Reset() resetState() end

---------------------------------------------------------------------------------------------------------------------
-- The Personal registry (M19.1, SPEC-23 §3.3): the parts bags, bank and mail stay in this module's table; the registry
-- asks their time and deletes them with the character
---------------------------------------------------------------------------------------------------------------------
local PART_AT = { bags = "bagsAt", bank = "bankAt", mail = "mailAt" }

-- The entry of `guid` on any realm key, or nil.
local function entryOf(guid)
	for key, list in pairs(root(false) or {}) do
		if key ~= Inv.ACCOUNT_KEY and type(list) == "table" and type(list[guid]) == "table" then return list[guid] end
	end
	return nil
end

function Inv:MailMoney(guid, t)
	local e = Inv.READ_MAIL and entryOf(guid) or nil
	if not e then return 0 end
	t = t or now()
	local copper = 0
	for _, m in ipairs(type(e.mailMoney) == "table" and e.mailMoney or {}) do
		if type(m) == "table" and type(m.c) == "number" and (not m.x or m.x > t) then copper = copper + m.c end
	end
	return copper, e.mailAt
end

function Inv:PartAt(guid, part)
	local e, field = entryOf(guid), PART_AT[part]
	return e and field and type(e[field]) == "number" and e[field] or nil
end

-- free, total slots of the character's bank and when they were read; nil when the bank was never read (or read before
-- Accord kept the slots): "never read" is not 0 free (#514).
function Inv:BankSpace(guid)
	local e = entryOf(guid)
	if not e or type(e.bankAt) ~= "number" or type(e.bankFree) ~= "number" or type(e.bankSlots) ~= "number" then return nil end
	return e.bankFree, e.bankSlots, e.bankAt
end

function Inv:Forget(guid)
	local found = false
	for key, list in pairs(root(false) or {}) do
		if key ~= Inv.ACCOUNT_KEY and type(list) == "table" and list[guid] ~= nil then list[guid] = nil found = true end
	end
	return found
end

-- Counts only (SPEC-09 §6): never names, GUIDs or items.
function Inv:DebugLines()
	local chars, parts, partial = 0, 0, 0
	for _, c in ipairs(self:Characters()) do
		chars = chars + 1
		for _, at in ipairs({ c.bagsAt or false, c.bankAt or false, c.mailAt or false }) do if at then parts = parts + 1 end end
		if c.mailPartial then partial = partial + 1 end
	end
	return { ("Inventory: %d character(s), %d part(s) read, %d partial mailbox(es), account bank %s; reads %d/%d/%d; mail %s; moved to the personal file %d"):format(
		chars, parts, partial, account() and "read" or "not read", state.reads.bags, state.reads.bank, state.reads.mail,
		Inv.READ_MAIL and "on" or "off", state.migrated or 0) }
end

if ns.Characters then
	local SHOWS = { bags = "M19.2 My characters, M19.3 search and tooltips", bank = "M19.3 search and tooltips",
		mail = "M19.3 search and tooltips, M19.4 mail about to return" }
	local READS = { bags = "login, BAG_UPDATE_DELAYED, logout", bank = "bank open, its changes, close",
		mail = "mailbox open, MAIL_INBOX_UPDATE" }
	for _, part in ipairs({ "bags", "bank", "mail" }) do
		ns.Characters:RegisterPart(part, { reads = READS[part], shows = SHOWS[part],
			at = function(guid) return Inv:PartAt(guid, part) end, forget = function(guid) Inv:Forget(guid) end })
	end
end

if ns.addon then
	ns.addon.Inventory = Inv
	ns.EmbedEvents(Inv)
	for _, event in ipairs(Inv.EVENTS) do
		pcall(Inv.RegisterEvent, Inv, event, function(ev, arg) Inv:OnEvent(ev, arg) end)
	end
	if ns.OnEnable then
		ns.OnEnable(function()
			if Inv.Enabled() then
				if ns.addon.AddDebugSection then ns.addon:AddDebugSection("Inventory", function() return Inv:DebugLines() end) end
				later()
				wornLater()
			end
		end)
	end
end
