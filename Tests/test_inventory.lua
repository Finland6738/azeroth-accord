-- The inventory of the account (M13.4; SPEC-17 §5.4, §5.5; ECO-05; SPEC-10 Q44): owned = bags + bank + mail of the
-- character and the alts of the same realm and faction, read from the mock client and kept on this computer; the guild
-- bank only in its own field; partial mail and cash on delivery; the read after BAG_UPDATE_DELAYED, never in combat; never
-- in a record or a message; the switch "econ".
local function A() return AzerothAccord end
local function I() return AzerothAccord.Inventory end

local ME, ALT, FAR, ENEMY = "Player-1-0000A001", "Player-1-0000A0A1", "Player-2-0000A0F1", "Player-1-0000A0E1"
local LINEN, SILK, WOOL = 2589, 4306, 2592
local DAY = 86400

local function setup(features)
	return function(M)
		M.features = features or { econ = true }
		M.containers.Set(0, { { LINEN, 10 }, { SILK, 3 } })
		M.containers.Set(1, { { LINEN, 5 } })
		M.containers.Set(6, { { LINEN, 20 } })              -- a bank tab
		M.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Testchar", rank = 3, guid = ME, level = 60, class = "WARRIOR", online = true },
		} }
	end
end

local function owned(item, opts) return I():Count(item, opts).owned end

-- Logs in with another character of the same account (`change` alters the world while out of the game).
local function as(guid, name, fields)
	Mock.Relog(60, function()
		Mock.player.guid, Mock.player.name = guid, name
		for k, v in pairs(fields or {}) do Mock.player[k] = v end
	end)
	Mock.Advance(2)
end

---------------------------------------------------------------------------------------------------------------------
describe("the bags, the bank and an alt (the criterion of M13.4)", function()
	before_boot(setup())

	it("reads the bags at login, the bank only while it is open", function()
		Mock.Advance(2)
		local c = I():Count(LINEN)
		eq(c.bags, 15); eq(c.bank, 0); eq(c.owned, 15)
		isNil(c.ages.bank, "the bank was never read")
		Mock.containers.OpenBank()
		c = I():Count(LINEN)
		eq(c.bank, 20); eq(c.owned, 35)
		truthy(c.ages.bags and c.ages.bank)
		Mock.containers.CloseBank()
		Mock.containers.Set(6, {})
		Mock.containers.Changed()
		Mock.Advance(1)
		eq(owned(LINEN), 35, "the bank stays as last read while closed")
	end)

	it("a bank that is not loaded when it opens keeps the last read and is read again (fix of M19.1)", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		eq(I():Count(LINEN).bank, 20)
		local at = I():Count(LINEN).ages.bank
		Mock.containers.CloseBank()
		Mock.Advance(60)
		local tab = Mock.containers.bags[6]
		Mock.containers.bags[6] = nil                       -- the game has not loaded the bank yet
		Mock.containers.OpenBank()
		eq(I():Count(LINEN).bank, 20, "the empty read did not wipe the bank")
		eq(I():Count(LINEN).ages.bank, at, "nor did it change its time")
		eq(I().state.bankUnloaded, 1)
		tab[2] = { itemID = LINEN, count = 5 }
		Mock.containers.bags[6] = tab                       -- loaded a moment later, with no event
		Mock.Advance(I().BANK_SETTLE + 0.1)
		eq(I():Count(LINEN).bank, 25, "read again BANK_SETTLE seconds later")
		truthy(I():Count(LINEN).ages.bank > at)
	end)

	it("reads the bank again when a tab changes without BAG_UPDATE, and when it closes", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		Mock.Advance(I().BANK_SETTLE + 0.1)
		Mock.containers.Set(7, { { LINEN, 4 } })            -- a new tab, no BAG_UPDATE_DELAYED
		Mock.Fire("BANK_TABS_CHANGED", 0)
		Mock.Advance(1)
		eq(I():Count(LINEN).bank, 24)
		Mock.containers.Set(7, { { LINEN, 6 } })
		Mock.containers.CloseBank()
		eq(I():Count(LINEN).bank, 26, "the read at the close")
		Mock.containers.Set(7, {})
		Mock.Fire("BANK_TABS_CHANGED", 0)
		Mock.Advance(1)
		eq(I():Count(LINEN).bank, 26, "closed: not read")
	end)

	it("gathers a burst of PLAYERBANKSLOTS_CHANGED into one bank read (#466)", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		Mock.Advance(I().BANK_SETTLE + 0.1)
		local reads = I().state.reads.bank
		Mock.containers.Set(6, { { LINEN, 30 } })
		for slot = 1, 28 do Mock.Fire("PLAYERBANKSLOTS_CHANGED", slot) end
		eq(I().state.reads.bank, reads, "nothing read during the burst")
		Mock.Advance(I().DELAY + 0.1)
		eq(I().state.reads.bank, reads + 1, "one read after the delay")
		eq(I():Count(LINEN).bank, 30)
	end)

	it("keeps the free slots of the bank with its reading, and never 0 for a bank never read (#514)", function()
		Mock.Advance(2)
		isNil((I():BankSpace(ME)), "never read: no value, not 0 free")
		Mock.containers.OpenBank()
		local free, total, at = I():BankSpace(ME)
		eq(total, 16, "one tab with 16 slots"); eq(free, 15, "one item in it"); truthy(at)
		Mock.containers.CloseBank()
		Mock.containers.Set(6, {})
		Mock.containers.Changed(); Mock.Advance(1)
		eq((I():BankSpace(ME)), 15, "closed: stays as last read")
	end)

	it("the bank's single container when no tab has slots", function()
		Mock.containers.bags[6] = nil
		Mock.containers.Set(-2, { { WOOL, 7 } })
		Mock.Advance(2)
		Mock.containers.OpenBank()
		eq(I():Count(WOOL).bank, 7)
	end)

	it("an alt of the same realm and faction counts; another realm or faction does not", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		Mock.containers.CloseBank()
		as(ALT, "Altchar")                         -- same realm, same faction
		Mock.containers.Set(0, { { LINEN, 4 } }); Mock.containers.Set(1, {}); Mock.containers.Set(6, {})
		Mock.containers.Changed(); Mock.Advance(1)
		as(FAR, "Farchar", { realm = "Other Realm" })
		Mock.containers.Set(0, { { LINEN, 100 } }); Mock.containers.Changed(); Mock.Advance(1)
		as(ENEMY, "Enemychar", { realm = "Test Realm", faction = "Alliance" })
		Mock.containers.Set(0, { { LINEN, 200 } }); Mock.containers.Changed(); Mock.Advance(1)
		as(ME, "Testchar", { faction = "Horde" })
		Mock.containers.Set(0, { { LINEN, 10 } }); Mock.containers.Set(1, { { LINEN, 5 } })
		Mock.containers.Changed(); Mock.Advance(1)
		local c = I():Count(LINEN)
		eq(c.bags, 15); eq(c.bank, 20)
		eq(c.alts[ALT], 4)
		eq(c.owned, 39, "bags 15 + bank 20 + the alt's 4")
		eq(c.others[ENEMY], 200, "another faction: seen, not counted")
		isNil(c.alts[ENEMY]); isNil(c.alts[FAR]); eq(c.others[FAR], 100, "another realm: seen, not counted")
		eq(owned(LINEN, { alts = false }), 35, "Count alts off")
		eq(I():Characters()[1].guid, ME, "the connected character first")
	end)

	it("the guild bank is only in its own field", function()
		Mock.Advance(2)
		A().BankRequests.BankItems = function() return { [LINEN] = { itemID = LINEN, available = 50, time = GetServerTime() - DAY } } end
		local c = I():Count(LINEN, { guildBank = true })
		eq(c.guildBank, 50); eq(c.owned, 15)
		isNil(I():Count(LINEN).guildBank, "not asked: nil")
	end)

	it("CountMany answers each item once", function()
		Mock.Advance(2)
		local m = I():CountMany({ LINEN, SILK, LINEN, WOOL })
		eq(m[LINEN].owned, 15); eq(m[SILK].owned, 3); eq(m[WOOL].owned, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the mail", function()
	before_boot(setup())

	it("adds the attachments read when the mailbox opens, without cash on delivery", function()
		Mock.mail.messages = {
			{ daysLeft = 20, items = { { LINEN, 5 }, { SILK, 2 } } },
			{ cod = 5000, daysLeft = 3, items = { { LINEN, 100 } } },   -- cash on delivery: not counted
			{ daysLeft = 1, items = {} },
		}
		Mock.Advance(2)
		eq(owned(LINEN), 15, "not read before the mailbox opens")
		Mock.mail.Open()
		local c = I():Count(LINEN)
		eq(c.mail, 5); eq(c.owned, 20)
		eq(owned(LINEN, { mail = false }), 15, "Count mail off")
		Mock.mail.messages[1].items = { { SILK, 2 } }   -- taken out
		Mock.mail.Update()
		eq(owned(LINEN), 15)
		Mock.mail.Close()
	end)

	it("counts the money of a message with only gold, never of a cash on delivery one (#453)", function()
		Mock.mail.messages = {
			{ daysLeft = 20, money = 50000 },
			{ daysLeft = 10, money = 700, items = { { LINEN, 5 } } },
			{ cod = 9000, money = 123, daysLeft = 3, items = { { LINEN, 100 } } },
		}
		Mock.Advance(2)
		Mock.mail.Open()
		eq((I():MailMoney(ME)), 50700)
		eq(I():Count(LINEN).mail, 5)
		Mock.mail.messages = { { daysLeft = 1, money = 300 } }
		Mock.mail.Update()
		eq((I():MailMoney(ME)), 300)
		Mock.mail.Close()
		Mock.Advance(DAY + 3600)
		eq((I():MailMoney(ME)), 0, "expired")
	end)

	it("a message that expired between two visits no longer counts", function()
		Mock.mail.messages = { { daysLeft = 1, items = { { LINEN, 5 } } } }
		Mock.Advance(2)
		Mock.mail.Open(); Mock.mail.Close()
		eq(owned(LINEN), 20)
		Mock.Advance(DAY + 3600)
		eq(owned(LINEN), 15)
	end)

	it("says when the game holds more messages than it shows", function()
		Mock.mail.messages = { { items = { { LINEN, 1 } } } }
		Mock.mail.total = 60
		Mock.Advance(2)
		Mock.mail.Open()
		truthy(I():Characters()[1].mailPartial)
		Mock.mail.total = nil
		Mock.mail.Update()
		isNil(I():Characters()[1].mailPartial)
	end)

	it("READ_MAIL off: the part is not read", function()
		I().READ_MAIL = false
		Mock.mail.messages = { { items = { { LINEN, 9 } } } }
		Mock.Advance(2)
		Mock.mail.Open()
		eq(owned(LINEN), 15)
		I().READ_MAIL = true
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("while playing (SPEC-17 §5.5)", function()
	before_boot(setup())

	it("reads the bags once after a burst of BAG_UPDATE_DELAYED, with INVENTORY_CHANGED", function()
		Mock.Advance(2)
		local events = 0
		A().Bus:On("INVENTORY_CHANGED", function(guid) eq(guid, ME) events = events + 1 end)
		local reads = I().state.reads.bags
		Mock.containers.Set(0, { { LINEN, 12 }, { SILK, 3 } })
		for _ = 1, 5 do Mock.containers.Changed() end
		eq(owned(LINEN), 15, "not yet")
		Mock.Advance(1)
		eq(I().state.reads.bags, reads + 1, "one read")
		eq(owned(LINEN), 17)
		eq(events, 1)
		Mock.containers.Changed(); Mock.Advance(1)
		eq(events, 1, "nothing changed: no event")
	end)

	it("waits for the end of combat", function()
		Mock.Advance(2)
		Mock.combat = true
		local lockdown = InCombatLockdown
		InCombatLockdown = function() return true end
		Mock.containers.Set(0, { { LINEN, 1 } })
		Mock.containers.Changed(); Mock.Advance(1)
		eq(owned(LINEN), 15)
		InCombatLockdown = lockdown or function() return false end
		Mock.Fire("PLAYER_REGEN_ENABLED")
		eq(owned(LINEN), 6)
	end)

	it("keeps the bags when the containers answer nothing at the logout (#563)", function()
		Mock.Advance(2)
		local before = owned(LINEN)
		truthy(before > 0)
		Mock.containers.bags = {}
		Mock.Fire("PLAYER_LOGOUT")
		eq(owned(LINEN), before)
	end)

	it("reads at logout, and the counts survive a /reload", function()
		Mock.Advance(2)
		Mock.containers.Set(0, { { LINEN, 2 } })
		Mock.Reload()
		eq(A().Config.db.personal.inventory[A().Compat.Player.RealmKey()][ME].bags[LINEN], 7)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("only on this computer (ECO-05)", function()
	before_boot(setup())

	it("never a record, never a message, never in the backup", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		Mock.mail.messages = { { items = { { LINEN, 5 } } } }
		Mock.mail.Open()
		Mock.Advance(5)
		eq(#Mock.chat.sent, 0)
		for set in pairs(A().Store.SETS) do
			for _, rec in pairs(A().Store:Records(set)) do
				isNil(rec.bags); isNil(rec.inventory)
			end
		end
		local text = A().Backup and A().Backup.Export and A().Backup:Export() or ""
		falsy(tostring(text):find("inventory", 1, true), "not in the backup")
	end)

	it("/accord debug gives counts only", function()
		Mock.Advance(2)
		local lines = table.concat(I():DebugLines(), "\n")
		matches(lines, "1 character")
		falsy(lines:find("Testchar", 1, true)); falsy(lines:find(ME, 1, true))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The worn part (M18.10, SPEC-24 §8.3, Q120): for the "you have it" of the gear sets, item IDs only, never `owned`.
describe("the worn part", function()
	local HELM, SWORD = 90001, 90005
	before_boot(function(M)
		setup()(M)
		M.containers.worn = { [1] = HELM }
	end)

	it("is read at login and after a burst of equipment changes, never in combat, never owned", function()
		Mock.Advance(3)
		local e = A().Config.db.personal.inventory[A().Compat.Player.RealmKey()][ME]
		deepEq(e.worn, { [1] = HELM })
		truthy(e.wornAt)
		eq(I():Count(HELM).worn, 1)
		eq(I():Count(HELM).owned, 0, "an item worn is no material")
		local reads = I().state.reads.worn
		Mock.containers.Equip(16, SWORD)
		Mock.containers.Equip(1, nil)
		Mock.Advance(1)
		eq(I().state.reads.worn, reads, "gathered: not read yet")
		Mock.Advance(2)
		eq(I().state.reads.worn, reads + 1, "one read for the burst")
		deepEq(e.worn, { [16] = SWORD })
		-- in combat it waits
		local lockdown = InCombatLockdown
		InCombatLockdown = function() return true end
		Mock.containers.Equip(16, nil)
		Mock.Advance(3)
		deepEq(e.worn, { [16] = SWORD })
		InCombatLockdown = lockdown or function() return false end
		Mock.Fire("PLAYER_REGEN_ENABLED")
		deepEq(e.worn, {})
	end)

	it("counts another character's worn item apart, and sends nothing", function()
		Mock.Advance(3)
		local inv = A().Config.db.personal.inventory[A().Compat.Player.RealmKey()]
		inv[ALT] = { name = "Alt", faction = "Horde", worn = { [16] = SWORD } }
		local c = I():Count(SWORD)
		eq(c.worn, 0); eq(c.wornBy[ALT], 1); eq(c.owned, 0)
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the switch econ off", function()
	before_boot(setup({ econ = false, personal = false }))   -- personal reads the bags too (M19.3), shipped on since M19.7

	it("reads nothing", function()
		Mock.Advance(2)
		Mock.containers.OpenBank()
		Mock.mail.Open()
		isNil(A().Config.db.account.inventory); isNil(A().Config.db.personal.inventory)
		eq(I():Count(LINEN).owned, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- M19.3 (SPEC-23 §3.1, Q107): the table moves once from the account file to the personal file, and the switch
-- "personal" alone reads the parts in the background (the search and the item tooltips).
describe("the personal file (M19.3)", function()
	before_boot(setup({ econ = true }))

	it("moves the account file's inventory once, keeping what the personal file already has", function()
		Mock.Advance(2)
		local db = A().Config.db
		local realm = A().Compat.Player.RealmKey()
		db.account.inventory = { [realm] = { [ME] = { name = "Old", bags = { [LINEN] = 99 } },
			[ALT] = { name = "Alt", faction = A().Compat.Player.Faction(), bags = { [LINEN] = 4 }, bagsAt = 1 } },
			["*"] = { bank = { [WOOL] = 2 }, bankAt = 1 } }
		eq(owned(LINEN), 15 + 4, "the personal file's own read wins, the alt moved")
		isNil(db.account.inventory, "gone from the account file")
		eq(db.personal.inventory[realm][ALT].bags[LINEN], 4)
		eq(db.personal.inventory["*"].bank[WOOL], 2)
		matches(table.concat(I():DebugLines(), "\n"), "moved to the personal file 2")
	end)
end)

describe("the switch personal alone", function()
	before_boot(setup({ econ = false, personal = true }))

	it("reads the bags in the background, into the personal file", function()
		Mock.Advance(2)
		eq(A().Config.db.personal.inventory[A().Compat.Player.RealmKey()][ME].bags[LINEN], 15)
		isNil(A().Config.db.account.inventory)
	end)
end)
