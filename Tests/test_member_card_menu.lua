-- The entry "Accord card" in the right-click menu of a guildmate (#512, review I-17; SPEC-05 §6). Done when: a member of
-- the guild gets it from a unit menu, a name of the chat and the communities roster, and the click opens the member card;
-- a stranger, an alt outside the guild, the player and a hidden field get nothing; without `Menu` nothing happens and
-- nothing errors, and it hooks at the ADDON_LOADED of Blizzard_Menu; the Blacklist's entry and this one share one divider;
-- nothing is sent.
local function A() return AzerothAccord end
local function M() return AzerothAccord.MemberCardMenu end

local ME, BOB, ZED = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-0000FF01"

local function guild()
	return function(Mk)
		Mk.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Aria", level = 60, class = "PALADIN", rank = 3, guid = ME, online = true },
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		} }
	end
end

local function entry(root)
	for _, b in ipairs(root.buttons) do if b.text == "Accord card" then return b end end
end

describe("the Accord card entry", function()
	before_boot(guild())

	it("shows for a guildmate on a unit menu and opens the card", function()
		Mock.players.Set("target", { name = "Bob", guid = BOB, faction = "Alliance" })
		local root = Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })
		local b = entry(root)
		notNil(b)
		b.fn()
		truthy(A().MemberCard:IsShown())
		eq(A().MemberCard.entry.guid, BOB)
		eq(#Mock.chat.sent, 0)
	end)

	it("shows for a name of the chat and for the communities roster", function()
		notNil(entry(Mock.menu.Open("MENU_UNIT_FRIEND", { chatTarget = "Bob" })))
		notNil(entry(Mock.menu.Open("MENU_UNIT_COMMUNITIES_GUILD_MEMBER", { clubMemberInfo = { guid = BOB, name = "Bob" } })))
		notNil(entry(Mock.menu.Open("MENU_UNIT_COMMUNITIES_MEMBER", { clubMemberInfo = { name = "Bob" } })))
	end)

	it("is for players of the guild only", function()
		Mock.players.Set("target", { name = "Zed", guid = ZED, faction = "Alliance" })
		isNil(entry(Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })), "a stranger")
		isNil(entry(Mock.menu.Open("MENU_UNIT_PLAYER", { unit = "player" })), "the player")
		isNil(entry(Mock.menu.Open("MENU_UNIT_FRIEND", { chatTarget = "Zed" })))
		isNil(entry(Mock.menu.Open("MENU_UNIT_FRIEND", {})))
		isNil(entry(Mock.menu.Open("MENU_UNIT_FRIEND", { chatTarget = 42 })))
		isNil(entry(Mock.menu.Open("MENU_UNIT_FRIEND", "odd")))
	end)

	it("an alt outside the guild gets nothing", function()
		A().Store:Records("accounts")[BOB] = { id = BOB, author = BOB, rev = 1, time = GetServerTime(), token = "T",
			chars = { { guid = BOB, name = "Bob" }, { guid = ZED, name = "Zed" } } }
		A().Accounts:MarkDirty()
		isNil(entry(Mock.menu.Open("MENU_UNIT_COMMUNITIES_GUILD_MEMBER", { clubMemberInfo = { guid = ZED, name = "Zed" } })))
	end)

	it("a secret field counts as missing", function()
		local secret = {}
		issecretvalue = function(v) return v == secret end
		local ok = pcall(Mock.menu.Open, "MENU_UNIT_FRIEND", { chatTarget = secret, name = secret })
		issecretvalue = nil
		truthy(ok)
		eq(#Mock.errors, 0)
	end)

	it("shares one divider with the blacklist's entry", function()
		Mock.players.Set("target", { name = "Bob", guid = BOB, faction = "Alliance" })
		local root = Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })
		eq(root.dividers, 1)
	end)

	it("a failing card never breaks the menu", function()
		Mock.players.Set("target", { name = "Bob", guid = BOB, faction = "Alliance" })
		local b = entry(Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" }))
		local real = A().MemberCard.Open
		A().MemberCard.Open = function() error("broken") end
		b.fn()
		A().MemberCard.Open = real
		eq(#Mock.errors, 0)
	end)
end)

describe("a client without the menu system", function()
	before_boot(function(Mk) guild()(Mk) Mock.menu.Remove() end)

	it("does nothing and raises nothing, then hooks when Blizzard_Menu loads", function()
		eq(M().state.hooked, 0)
		eq(#Mock.errors, 0)
		Mock.menu.Load()
		truthy(M().state.hooked > 0)
		Mock.players.Set("target", { name = "Bob", guid = BOB, faction = "Alliance" })
		notNil(entry(Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })))
	end)
end)

describe("the demo guild", function()
	before_boot(guild())

	it("has no entry", function()
		Mock.Slash("/accord demo")
		Mock.Advance(2)
		Mock.players.Set("target", { name = "Bob", guid = BOB, faction = "Alliance" })
		isNil(entry(Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })))
		Mock.Slash("/accord demo")
	end)
end)
