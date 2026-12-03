-- Reach: the one door for Whisper and Invite (Data/Reach.lua) and Compat.Protected, the one handler of
-- ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN (review M-02 and M-03, issue #455).
local function A() return AzerothAccord end
local function R() return AzerothAccord.Reach end

local ME = "Player-1-0000A001"
local ANN, BOB, CAT = "Player-1-00000A01", "Player-1-00000B0B", "Player-1-00000CA7"

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 1, members = {
		{ name = "Ann", level = 60, class = "PRIEST", rank = 1, guid = ANN, online = true },
		{ name = "Bob", level = 50, class = "MAGE", rank = 3, guid = BOB, online = false },
		{ name = "Cat", level = 60, class = "ROGUE", rank = 3, guid = CAT, online = true },
	} }
end

local function chatBox()
	local typed = {}
	ChatFrame_OpenChat = function(text) typed[#typed + 1] = text end
	return typed
end

local function output() return table.concat(Mock.PlainOutput(), " | ") end

local BLOCKED_INVITE = "The game refused the group invitation to Accord: nothing was sent."
local BLOCKED_GUILD = "The game refused the guild invitation to Accord: nothing was sent."

-- C_PartyInfo.InviteUnit refused by the game: the event comes during the call and nothing is sent.
local function blockGroupInvites()
	C_PartyInfo.InviteUnit = function() Mock.Fire("ADDON_ACTION_BLOCKED", "AzerothAccord", "C_PartyInfo.InviteUnit()") end
end

---------------------------------------------------------------------------------------------------------------------
describe("Reach chooses the spelling and says why", function()
	before_boot(function() guild() end)

	it("whispers the spelling Transport.WhisperTarget gives, else the roster's name", function()
		local typed = chatBox()
		local real = A().Transport.WhisperTarget
		A().Transport.WhisperTarget = function(name) return name == "Ann" and "Ann-Heard" or nil, "unreachable" end
		truthy(R().Whisper(ANN))
		eq(typed[1], "/w Ann-Heard ")
		truthy(R().Whisper(CAT, "hello"))
		eq(typed[2], "/w Cat hello", "no working spelling: the roster's name (the game says what happens)")
		A().Transport.WhisperTarget = real
	end)

	it("never whispers a GUID it does not know, nor the player", function()
		local typed = chatBox()
		local ok, why, line = R().Whisper("Player-1-0000FFFF")
		falsy(ok); eq(why, "unknown"); notNil(line)
		ok, why = R().Whisper(ME)
		falsy(ok)
		eq(#typed, 0)
	end)

	it("a name outside the roster is used as given, never matched to a guildmate's first name", function()
		local typed = chatBox()
		truthy(R().Whisper("Ann-Far"))
		eq(typed[1], "/w Ann-Far ")
	end)

	it("refuses offline and combat with a reason, before any call", function()
		local ok, why, line = R().Invite(BOB)
		falsy(ok); eq(why, "offline"); contains(line, "Bob")
		Mock.world.inCombat = true
		ok, why = R().Invite(ANN)
		Mock.world.inCombat = false
		falsy(ok); eq(why, "combat")
		eq(#Mock.group.invites, 0)
		truthy(R().Invite(ANN))
		deepEq(Mock.group.invites, { "Ann" })
	end)

	it("an invite the game refuses is reported and never counted as sent", function()
		blockGroupInvites()
		local ok, why, line = R().Invite(ANN)
		falsy(ok); eq(why, "blocked")
		contains(line, BLOCKED_INVITE)
		falsy(R().InviteSay(ANN))
		contains(output(), BLOCKED_INVITE)
		falsy(output():find("Invited Ann", 1, true))
		local last, count = A().Compat.LastBlocked()
		eq(count, 2); eq(last.fn, "C_PartyInfo.InviteUnit()")
	end)

	it("a guild invite the game refuses is reported (Reach.GuildInvite)", function()
		Mock.guild.inviteReply = "blocked"
		local ok, why, line = R().GuildInvite("Seeker-Far")
		Mock.guild.inviteReply = nil
		falsy(ok); eq(why, "blocked"); contains(line, BLOCKED_GUILD)
		eq(#Mock.guild.invites, 0)
		truthy(R().GuildInvite("Seeker-Far"))
		eq(Mock.guild.invites[1], "Seeker-Far")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("Compat.Protected", function()
	before_boot(function() guild() end)

	it("answers restricted when the game refuses the call while it runs, and tells the listeners", function()
		local C = A().Compat
		local heard = {}
		C.OnBlocked(function(addon, fn, event) heard[#heard + 1] = event .. ":" .. tostring(fn) end)
		local state = C.Protected(function() Mock.Fire("ADDON_ACTION_FORBIDDEN", "AzerothAccord", "X()") end)
		eq(state, C.RESTRICTED)
		deepEq(heard, { "ADDON_ACTION_FORBIDDEN:X()" })
		local s2, v = C.Protected(function() return 7 end)
		eq(s2, C.AVAILABLE); eq(v, 7)
		-- another addon's refusal is not Accord's
		state = C.Protected(function() Mock.Fire("ADDON_ACTION_BLOCKED", "OtherAddon", "X()") end)
		eq(state, C.AVAILABLE)
		eq(#heard, 1)
		contains(table.concat(C:DebugLines(), "\n"), "Blocked actions: 1")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("every view with Whisper or Invite goes through Reach", function()
	before_boot(function() guild() end)

	it("the views call Reach (behaviour)", function()
		local calls = {}
		local realW, realI = R().Whisper, R().Invite
		R().Whisper = function(who) calls[#calls + 1] = "w:" .. tostring(who) return true end
		R().Invite = function(who) calls[#calls + 1] = "i:" .. tostring(who) return true end
		A().OrdersView:Whisper(ANN)
		A().BoardView:Whisper(ANN)
		A().MentorsView:Whisper(ANN)
		A().WishlistView:Offer({ guid = ANN, itemName = "Linen Cloth" })
		A().AuctionView:Whisper(ANN)
		A().Suggest:Whisper(ANN); A().Suggest:Invite(ANN)
		A().MemberCard:Whisper(ANN); A().MemberCard:Invite(ANN)
		R().Whisper, R().Invite = realW, realI
		deepEq(calls, { "w:" .. ANN, "w:" .. ANN, "w:" .. ANN, "w:" .. ANN, "w:" .. ANN, "w:" .. ANN, "i:" .. ANN, "w:" .. ANN, "i:" .. ANN })
	end)

	it("no view opens a whisper or invites by itself (source)", function()
		local files = { "UI/MemberCard.lua", "UI/QuestHolders.lua", "UI/Orders.lua", "UI/Suggest.lua", "UI/Board.lua",
			"UI/Mentors.lua", "UI/Wishlist.lua", "UI/Auctions.lua", "UI/AppDeskModel.lua" }
		for _, file in ipairs(files) do
			local source = Mock.ReadSource("AzerothAccord/" .. file)
			notNil(source, file)
			contains(source, "ns.Reach.", file)
			falsy(source:find("Group.Invite(", 1, true), file .. ": Group.Invite only through Reach")
			falsy(source:find("Guild.Invite(", 1, true) or source:find("C.Invite(", 1, true), file .. ": Guild.Invite only through Reach")
		end
		for _, file in ipairs({ "UI/MemberCard.lua", "UI/QuestHolders.lua", "UI/Suggest.lua", "UI/Board.lua", "UI/Mentors.lua",
			"UI/Wishlist.lua", "UI/Auctions.lua", "UI/AppDeskModel.lua" }) do
			falsy(Mock.ReadSource("AzerothAccord/" .. file):find("OpenWhisper(", 1, true), file .. ": whispers only through Reach")
		end
	end)
end)
