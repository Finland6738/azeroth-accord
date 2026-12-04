-- Restore defaults (#491): each card of the Settings restores only its own settings, after a confirmation; off while
-- everything is at its default; the officers' switches stay protected. And the duration of the on-screen notices.
local function A() return AzerothAccord end
local function M() return AzerothAccord.SettingsModel end
local function C() return AzerothAccord.Community end
local function Toast() return AzerothAccord.Toast end

local function guild(rank)
	return function(m)
		m.features = { community = true, actions = true }
		m.guild.Set{ name = "Accord", myRank = rank, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = "Player-1-00000B0B" },
		} }
	end
end

local function open()
	A().Shell:OpenView("settings")
	return A().SettingsView.frame
end

-- the first press, then the confirming one after the double-click guard
local function confirm(button)
	button:Click()
	Mock.Advance(1)
	button:Click()
end

local function changeAll()
	M().SetLook("effects", false)
	M().SetLook("windowScale", 120)
	M().Set("notifyDecision", false)
	M().SetToastSeconds(10)
	M().SetQuiet("on", true)
	M().Set("syncPause", true)
	M().ToggleColumn("zone")
end

local GROUPS = { "look", "notices", "columns", "data" }

describe("restore defaults, card by card", function()
	before_boot(guild(3))

	it("is off while everything is at its default", function()
		local f = open()
		for _, group in ipairs(GROUPS) do
			truthy(M().IsGroupDefault(group), group)
			falsy(f.restore[group]:IsEnabled(), group)
		end
	end)

	it("restores the settings of one card and no other", function()
		open()
		for _, group in ipairs(GROUPS) do
			changeAll()
			for _, other in ipairs(GROUPS) do falsy(M().IsGroupDefault(other), other) end
			truthy(M().RestoreGroup(group))
			for _, other in ipairs(GROUPS) do eq(M().IsGroupDefault(other), other == group, group .. "/" .. other) end
			for _, other in ipairs(GROUPS) do M().RestoreGroup(other) end
		end
	end)

	it("restores the quiet hours whatever the two ends were", function()
		M().SetQuiet("from", 10)
		M().SetQuiet("to", 23)
		truthy(M().RestoreGroup("notices"))
		eq(M().GetQuiet("from"), 23)
		eq(M().GetQuiet("to"), 8)
	end)

	it("asks for a confirmation first", function()
		local f = open()
		M().SetLook("effects", false)
		local button = f.restore.look
		truthy(button:IsEnabled())
		local label = button:GetLabel()
		button:Click()
		eq(M().GetLook("effects"), false)
		ne(button:GetLabel(), label, "the button now asks to confirm")
		button:Click()   -- a double click does not confirm
		eq(M().GetLook("effects"), false)
		Mock.Advance(1)
		button:Click()
		eq(M().GetLook("effects"), true)
		falsy(button:IsEnabled())
		eq(button:GetLabel(), label)
	end)

	it("leaves the data alone", function()
		local f = open()
		A().Contacts:SetDiscord("bob_the_mage")
		M().Set("syncPause", true)
		confirm(f.restore.data)
		eq(M().Get("syncPause"), false)
		eq(A().Contacts:OwnDiscord(), "bob_the_mage")
	end)

	it("a member does not reset the officers' notice they cannot see", function()
		M().Set("notifyOfficer", false)
		truthy(M().IsGroupDefault("notices"))
		M().RestoreGroup("notices")
		eq(M().Get("notifyOfficer"), false)
	end)
end)

describe("restore defaults on the Community page", function()
	before_boot(guild(3))

	it("restores the player's switches, and a member cannot reset the guild's", function()
		local f = open()
		A().SettingsView:ShowPage(f, "community")
		local w = f.communityWidgets
		falsy(w.restore.rares:IsEnabled())
		C():SetMe("rares", true)
		C():SetMe("bingoShare", true)
		A().CommunitySettings.Refresh(f)
		confirm(w.restore.rares)
		eq(C().Me("rares"), false)
		eq(C().Me("bingoShare"), true, "another card is not touched")
		falsy(w.guildCard:IsShown())
		local ok, why = C():ResetGuild()
		falsy(ok)
		eq(why, "authority")
	end)
end)

describe("restore defaults of the guild switches", function()
	before_boot(guild(1))

	it("an officer turns every feature back on", function()
		A().Role:Refresh()
		local f = open()
		A().SettingsView:ShowPage(f, "community")
		local w = f.communityWidgets
		falsy(w.restoreGuild:IsEnabled())
		truthy(C():SetGuild("quiz", false))
		A().CommunitySettings.Refresh(f)
		confirm(w.restoreGuild)
		truthy(C().GuildOn("quiz"))
		falsy(w.restoreGuild:IsEnabled())
	end)
end)

describe("how long an on-screen notice stays", function()
	before_boot(guild(3))

	it("is 6 s by default and takes only the choices offered", function()
		eq(M().GetToastSeconds(), 6)
		falsy(M().SetToastSeconds(5))
		truthy(M().SetToastSeconds(4))
		eq(M().GetToastSeconds(), 4)
	end)

	it("closes a box after the chosen time, or never", function()
		M().SetToastSeconds(10)
		Toast():Push({ hint = "SET_NOTIFY_TITLE" })
		Mock.Advance(9)
		eq(#Toast().shown, 1)
		Mock.Advance(2)
		eq(#Toast().shown, 0)
		M().SetToastSeconds(0)
		Toast():Push({ hint = "SET_NOTIFY_TITLE" })
		Mock.Advance(600)
		eq(#Toast().shown, 1)
		Toast():Close()
		eq(#Toast().shown, 0)
	end)
end)
