-- The notice of a newer version (SPEC-13 §3.8): learned from the versions two accounts of the guild publish, or from a
-- newer protocol; once per version for the whole account; never for an older, equal or odd version; switched off, muted.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function U() return AzerothAccord.Updates end
local function Notify() return AzerothAccord.Notify end

local ME = "Player-1-0000A001"
local BOB, ANN, CAT, GONE = "Player-1-00000B0B", "Player-1-00000A44", "Player-1-00000CA7", "Player-1-0000DEAD"
local NOTE = "Azeroth Accord v0.15.0 is available: update it from CurseForge"

local function guild(M)
	M.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true },
		{ name = "Ann", level = 60, class = "PRIEST", rank = 3, guid = ANN, online = true },
		{ name = "Cat", level = 60, class = "DRUID", rank = 3, guid = CAT },
	} }
end

-- The version this client says it runs.
local function runs(version)
	local get = C_AddOns.GetAddOnMetadata
	C_AddOns.GetAddOnMetadata = function(name, field)
		if name == "AzerothAccord" and field == "Version" then return version end
		return get(name, field)
	end
end

local function publishes(guid, version, token)
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = token or guid,
		chars = { { guid = guid } }, main = guid, addonVersion = version }
end

local function notes()
	local out = {}
	for _, e in ipairs(Notify():Entries()) do if e.module == "update" then out[#out + 1] = Notify().Text(e) end end
	return out
end

local function printed(text)
	local n = 0
	for _, line in ipairs(Mock.PlainOutput()) do if line:find(text, 1, true) then n = n + 1 end end
	return n
end

local function late(version)
	Mock.Advance(Notify().LOGIN_MAX + 5)
	runs(version or "v0.14.0")
	Mock.ClearOutput()
end

describe("release numbers", function()
	it("reads X.Y.Z with or without a v, and nothing else", function()
		eq(U().Number("v0.14.0"), U().Number("0.14.0"))
		truthy(U().Number("0.15.0") > U().Number("v0.14.9"))
		truthy(U().Number("1.0.0") > U().Number("0.999.999"))
		eq(U().Text(U().Number("v12.3.45")), "12.3.45")
		for _, odd in ipairs({ "@project-version@", "v0.15.0-3-gabc123", "0.15", "0.15.0-beta", "latest", "", "1.2.3.4",
			"10000.0.0", "v 1.2.3", 3 }) do
			isNil(U().Number(odd), tostring(odd))
		end
		isNil(U().Number(nil))
	end)
end)

describe("the notice of a new version", function()
	before_boot(guild)

	it("comes once, with a box on screen, when two accounts of the guild run it", function()
		late()
		publishes(BOB, "v0.15.0")
		eq(U():Check(), 0, "one account is not enough")
		publishes(ANN, "v0.15.0")
		Mock.Advance(Notify().TICK + 5)
		deepEq(notes(), { NOTE })
		eq(printed(NOTE), 1)
		eq(A().Toast.frame.text:GetText(), NOTE)
		eq(A().Config:Get("account.versionTold"), "0.15.0")
		falsy(NOTE:find("http", 1, true))
		Notify():MarkAllRead()
		Mock.Advance(600)
		eq(#notes(), 1)
		eq(#Mock.errors, 0)
	end)

	it("a click on the notice opens the Info page of Settings, where the version is (review UI-10)", function()
		late()
		Notify().modules_[U().MODULE].open()
		local Shell = A().Shell
		eq(Shell.selected, "settings")
		eq(Shell:CurrentPage(Shell.views.settings), "info")
		eq(Shell.pageOf.settings, A().About.PAGE_ID)
		eq(#Mock.errors, 0)
	end)

	it("names the version two of them reach", function()
		late()
		publishes(BOB, "v9.0.0")
		publishes(ANN, "v0.15.0")
		U():Check()
		deepEq(notes(), { NOTE })
		publishes(CAT, "v0.16.0")
		U():Check()
		eq(#notes(), 2, "another version, another notice")
		contains(notes()[1], "v0.16.0")
	end)

	it("says nothing for an older, equal or odd version, one account's characters, strangers or itself", function()
		late("v0.15.0")
		publishes(BOB, "v0.14.0")
		publishes(ANN, "v0.15.0")
		publishes(CAT, "v0.15.0")
		eq(U():Check(), 0)
		publishes(BOB, "@project-version@")
		publishes(ANN, "v0.16.0-4-gabc")
		publishes(CAT, "v0.16.0")
		eq(U():Check(), 0)
		publishes(BOB, "v0.16.0", "one")
		publishes(CAT, "v0.16.0", "one")
		eq(U():Check(), 0, "two characters of one account")
		publishes(GONE, "v0.16.0")
		eq(U():Check(), 0, "not in the guild")
		publishes(ANN, "v0.16.0", A().Config:Token())
		eq(U():Check(), 0, "the own account")
		eq(#notes(), 0)
	end)

	it("knows the newest release: its own, or a higher one two accounts run (the Addon dots of the Roster)", function()
		late("v0.15.0")
		eq(U():Latest(), "0.15.0")
		publishes(BOB, "v0.16.0")
		eq(U():Latest(), "0.15.0", "one account is not enough")
		publishes(ANN, "v0.17.0")
		eq(U():Latest(), "0.16.0")
	end)

	it("says nothing on a checkout of the repository", function()
		late("@project-version@")
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		eq(U():Check(), 0)
		eq(#notes(), 0)
	end)

	it("is not repeated after a /reload, and a still newer one is told", function()
		late()
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		eq(U():Check(), 1)
		Notify():MarkAllRead()
		Mock.Reload()
		guild(Mock)
		late()
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		eq(U():Check(), 0)
		eq(#notes(), 1)
		publishes(BOB, "v0.15.1")
		publishes(ANN, "v0.15.1")
		eq(U():Check(), 1)
		eq(#notes(), 2)
	end)

	it("has the switch Notify me of new versions, on by default", function()
		late()
		eq(A().SettingsModel.GetKind("update", "new"), true)
		truthy(A().SettingsModel.SetKind("update", "new", false))
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		U():Check()
		Mock.Advance(10)
		eq(printed(NOTE), 0)
		isNil(A().Toast.frame)
		Mock.Slash("/accord settings")
		local row = A().SettingsView.frame.noticeKinds["update.new"]
		notNil(row)
		eq(#Mock.errors, 0)
	end)

	it("is told once for a newer protocol heard in the guild, never for a whisper", function()
		late()
		local future = "3|REQ|" .. C_EncodingUtil.EncodeBase64("\0" .. C_EncodingUtil.SerializeCBOR({ s = "x" }))
		Mock.chat.Receive("AzAccord2", future, "WHISPER", "Bob")
		Mock.Advance(10)
		eq(#notes(), 0)
		Mock.chat.Receive("AzAccord2", future, "GUILD", "Bob")
		Mock.Advance(10)
		deepEq(notes(), { "A newer version of Azeroth Accord is used in your guild: update it from CurseForge" })
		Notify():MarkAllRead()
		Mock.Advance(300)
		eq(#notes(), 1)
	end)
end)


describe("a notice not acted on comes back at every login (issue #878)", function()
	before_boot(guild)

	local function login(version)
		Mock.Reload()
		guild(Mock)
		late(version)
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
	end

	local function unread()
		local n = 0
		for _, e in ipairs(Notify():Entries(true)) do if e.module == "update" then n = n + 1 end end
		return n
	end

	it("puts a read notice back to unread at the next login, without a second entry or a toast", function()
		late()
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		eq(U():Check(), 1)
		Notify():MarkAllRead()
		eq(unread(), 0)
		U():Check()
		eq(unread(), 0, "not again inside the same session")
		login()
		eq(unread(), 0, "before the check")
		eq(U():Check(), 0, "no new notice")
		eq(unread(), 1)
		eq(#notes(), 1, "no duplicate")
		eq(printed(NOTE), 0, "no toast")
		isNil(A().Toast.frame)
		Notify():MarkAllRead()
		login()
		U():Check()
		eq(unread(), 1, "every login")
		eq(#notes(), 1)
		eq(#Mock.errors, 0)
	end)

	it("stops once the player runs the newest release", function()
		late()
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		U():Check()
		Notify():MarkAllRead()
		login("v0.15.0")
		U():Check()
		eq(unread(), 0)
	end)

	it("does the same for the newer protocol", function()
		late()
		local future = "3|REQ|" .. C_EncodingUtil.EncodeBase64("\0" .. C_EncodingUtil.SerializeCBOR({ s = "x" }))
		Mock.chat.Receive("AzAccord2", future, "GUILD", "Bob")
		Mock.Advance(10)
		eq(unread(), 1)
		Notify():MarkAllRead()
		Mock.Reload()
		guild(Mock)
		late()
		Mock.chat.Receive("AzAccord2", future, "GUILD", "Bob")
		Mock.Advance(10)
		eq(unread(), 1)
		eq(#notes(), 1)
	end)

	it("respects the switch Notify me of new versions", function()
		late()
		publishes(BOB, "v0.15.0")
		publishes(ANN, "v0.15.0")
		U():Check()
		Notify():MarkAllRead()
		truthy(A().SettingsModel.SetKind("update", "new", false))
		login()
		U():Check()
		eq(unread(), 0)
	end)
end)
