-- The player's own line at a ready check in a guild raid (#516, review I-21; SPEC-13 §12). Done when: nothing is said outside
-- a guild raid (the rule of the guild security: 10 guild members, or half of the group) or when everything is fine; a low
-- or broken item, and a known flask or food that ends soon, are said; a secret aura is "not readable", never "missing";
-- an unlisted flask is never reported as missing; the line is not held by an instance but is by a fight, and does not come
-- out once the ready check is over; the other notices stay held in an instance; nothing is sent, and nothing is asked of
-- another unit.
local function A() return AzerothAccord end
local function P() return AzerothAccord.PrePull end
local function N() return AzerothAccord.Notify end

local ME = "Player-1-0000A001"
local FLASK = 17626

local function guildMembers(n)
	local list = { { name = "Aria", level = 60, class = "PALADIN", rank = 3, guid = ME, online = true } }
	for i = 1, n do
		list[#list + 1] = { name = "Mate" .. i, level = 60, class = "MAGE", rank = 3, guid = string.format("Player-1-%08X", 0x3000 + i), online = true }
	end
	return list
end

local function setup(Mk)
	Mk.features = { actions = true, personal = true }
	Mk.player.name, Mk.player.level = "Aria", 60
	Mk.guild.Set{ name = "Accord", myRank = 3, members = guildMembers(24) }
	Mk.prepull.Set{ durability = { [1] = { 100, 100 }, [5] = { 90, 100 } }, auras = {} }
end

-- A raid group of `size` people, `guild` of the others in the guild.
local function raid(guild, size)
	local members = {}
	for i = 1, size - 1 do
		members[i] = { name = "Mate" .. i, guid = string.format("Player-1-%08X", 0x3000 + i), inGuild = i <= guild }
	end
	Mock.group.Set{ raid = true, members = members }
end

local function late() Mock.Advance(N().LOGIN_MAX + 5) end
local function check()
	Mock.Fire("READY_CHECK", "Boss", 35)
	Mock.Advance(N().NOTICE_WAIT + 1)
end
local function told()
	local out = {}
	for _, e in ipairs(N():Entries()) do if e.module == "prepull" then out[#out + 1] = e end end
	return out
end
local function lines(pattern)
	local n = 0
	for _, line in ipairs(Mock.PlainOutput()) do if line:find(pattern, 1, true) then n = n + 1 end end
	return n
end

describe("where it speaks", function()
	before_boot(setup)

	it("is silent in no group, in a party and in a raid with few guild members", function()
		late()
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		check()
		eq(#told(), 0, "no group")
		Mock.group.Set{ raid = false, members = { { name = "Mate1", guid = "Player-1-00003001", inGuild = true } } }
		check()
		eq(#told(), 0, "a party")
		raid(4, 25)
		check()
		eq(#told(), 0, "5 guild members of 25")
		eq(P().state.raids, 0)
		eq(#Mock.chat.sent, 0)
	end)

	it("a guild raid is 10 guild members, or half of a smaller group", function()
		local X = A().SecurityCross
		truthy(X.IsGuildRaid(10, 25)); truthy(X.IsGuildRaid(5, 10)); truthy(X.IsGuildRaid(6, 11))
		falsy(X.IsGuildRaid(9, 25)); falsy(X.IsGuildRaid(4, 10)); falsy(X.IsGuildRaid(nil, 10)); falsy(X.IsGuildRaid(3, 0))
		late()
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		raid(9, 25)   -- the player and 9 others: 10
		check()
		eq(#told(), 1, "10 of 25")
	end)

	it("a group whose members the client hides is no guild raid: silence, not a wrong line", function()
		late()
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		raid(24, 25)
		Mock.group.secretGUIDs = true
		check()
		eq(#told(), 0)
		Mock.group.secretGUIDs = false
	end)

	it("a group of fewer than 10 is no raid even with all guild members", function()
		late()
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		raid(5, 6)
		check()
		eq(#told(), 0)
	end)

end)

describe("with the personal section off", function()
	before_boot(function(Mk)
		setup(Mk)
		Mk.features = { actions = true, personal = false }
	end)

	it("says nothing", function()
		late()
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		raid(24, 25)
		check()
		eq(#told(), 0)
	end)
end)

describe("what it says", function()
	before_boot(setup)

	it("nothing when everything is fine", function()
		late()
		raid(24, 25)
		check()
		eq(#told(), 0)
		eq(lines("Before the pull"), 0)
		eq(P().state.quiet, 1)
	end)

	it("a low item and a broken one", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [1] = { 100, 100 }, [5] = { 24, 100 }, [7] = { 80, 100 } }, auras = {} }
		check()
		local list = told()
		eq(#list, 1)
		eq(N().Text(list[1]), "Before the pull: lowest durability 24%")
		eq(lines("lowest durability 24%"), 1)
		Mock.Fire("READY_CHECK_FINISHED", false)
		Mock.Advance(70)
		Mock.prepull.Set{ durability = { [5] = { 0, 100 } }, auras = {} }
		check()
		eq(N().Text(told()[1]), "Before the pull: an item is broken")
	end)

	it("exactly 25 percent is not low", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 25, 100 } }, auras = {} }
		check()
		eq(#told(), 0)
	end)

	it("a known flask that ends soon says how long, one with time left says nothing", function()
		late()
		raid(24, 25)
		local now = GetTime()
		Mock.prepull.Set{ durability = {}, auras = { { spellId = FLASK, expirationTime = now + 360 } } }
		check()
		eq(N().Text(told()[1]), "Before the pull: flask ends in 6 min")
		Mock.Fire("READY_CHECK_FINISHED", false)
		Mock.Advance(70)
		Mock.prepull.Set{ durability = {}, auras = { { spellId = FLASK, expirationTime = GetTime() + 3000 } } }
		check()
		eq(#told(), 1, "a flask with 50 minutes left is not said")
	end)

	it("no flask or food is never said to be missing", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = { { spellId = 12345, expirationTime = 0 } } }
		check()
		local text = N().Text(told()[1])
		eq(text, "Before the pull: lowest durability 10%")
		falsy(text:lower():find("missing", 1, true))
		falsy(text:lower():find("no flask", 1, true))
	end)

	it("the food table is empty until the ids are known, and a listed one is said", function()
		late()
		raid(24, 25)
		eq(next(P().FOODS), nil)
		P().FOODS[99999] = true
		Mock.prepull.Set{ durability = {}, auras = { { spellId = 99999, expirationTime = GetTime() + 120 } } }
		check()
		eq(N().Text(told()[1]), "Before the pull: food ends in 2 min")
		P().FOODS[99999] = nil
	end)
end)

describe("auras that are secret", function()
	before_boot(setup)

	it("the line says they are not readable, and only when it is said anyway", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {}, secretAuras = true }
		check()
		local text = N().Text(told()[1])
		eq(text, "Before the pull: lowest durability 10%; flask and food: not readable now")
		falsy(text:find("missing", 1, true))
		Mock.Fire("READY_CHECK_FINISHED", false)
		Mock.Advance(70)
		Mock.prepull.Set{ durability = { [5] = { 90, 100 } }, auras = {}, secretAuras = true }
		check()
		eq(#told(), 1, "fine durability and secret auras: silence")
		eq(P().state.unreadable, 2)
	end)

	it("a refused call and a hidden spell id are the same", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = { { spellId = FLASK, expirationTime = GetTime() + 60 } } }
		Mock.prepull.refuse = true
		check()
		eq(N().Text(told()[1]), "Before the pull: lowest durability 10%; flask and food: not readable now")
		Mock.Fire("READY_CHECK_FINISHED", false)
		Mock.Advance(70)
		Mock.prepull.refuse = nil
		Mock.prepull.hideSpellId = true
		check()
		eq(N().Text(told()[1]), "Before the pull: lowest durability 10%; flask and food: not readable now")
		eq(#Mock.errors, 0)
	end)

	it("a client without the calls gives the same, with no error", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		C_UnitAuras.GetAuraDataByIndex = nil
		check()
		eq(N().Text(told()[1]), "Before the pull: lowest durability 10%; flask and food: not readable now")
		eq(#Mock.errors, 0)
	end)
end)

describe("combat, instances and the end of the check", function()
	before_boot(setup)

	it("an instance does not hold the line, and holds every other notice", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		truthy(N():Register("t", { label = "ACT_PROVIDER_BANK", order = 90, kinds = { { id = "x", level = "normal", group = "NOTICE_BANK_OFFICER_MANY" } } }))
		A().Config.db.account.settings.notify.t = { chat = true, toast = false, sound = false, off = {} }
		Mock.world.inInstance, Mock.world.instanceType = true, "raid"
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		eq(N():Holding(), "instance")
		N():Post("t", "x", { key = "n1", text = "BANKNOTE_NEW", args = { "N1", "thing" } })
		check()
		eq(lines("lowest durability 10%"), 1, "the pre-pull line came out inside the raid")
		eq(lines("New bank request from N1"), 0, "the other notice is still held")
		Mock.world.inInstance, Mock.world.instanceType = false, nil
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		Mock.Advance(N().RELEASE_INSTANCE + 2)
		eq(lines("New bank request from N1"), 1, "and comes out at the release")
		eq(lines("lowest durability 10%"), 1, "the line is not said twice")
	end)

	it("a fight holds it; once the check is over it does not come out", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
		check()
		eq(lines("lowest durability 10%"), 0, "held in the fight")
		eq(#told(), 1, "but in the history")
		Mock.Fire("READY_CHECK_FINISHED", false)
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(N().RELEASE_COMBAT + 2)
		eq(lines("lowest durability 10%"), 0, "the ready check is over: not said")
	end)

	it("a fight that ends during the check lets it out", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = {} }
		Mock.world.inCombat = true
		Mock.Fire("PLAYER_REGEN_DISABLED")
		check()
		Mock.world.inCombat = false
		Mock.Fire("PLAYER_REGEN_ENABLED")
		Mock.Advance(N().RELEASE_COMBAT + 2)
		eq(lines("lowest durability 10%"), 1)
	end)
end)

describe("local only", function()
	before_boot(setup)

	it("sends nothing, reads no other unit, keeps nothing in the saved variables", function()
		late()
		raid(24, 25)
		Mock.prepull.Set{ durability = { [5] = { 10, 100 } }, auras = { { spellId = FLASK, expirationTime = GetTime() + 90 } } }
		local sent, msgs = #Mock.chat.sent, #(Mock.chat.messages or {})
		check()
		eq(#told(), 1)
		eq(#Mock.chat.sent, sent)
		eq(#(Mock.chat.messages or {}), msgs)
		eq(Mock.prepull.others, 0)
		eq(N().SessionOf(told()[1]), P().SESSION)
		local line = P():DebugLines()[1]
		falsy(line:find("%d%d%%"))
		contains(line, "1 ready check")
		eq(#Mock.errors, 0)
	end)
end)
