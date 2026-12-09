-- The officers' notice of the guildmates still on sync protocol 1 (M25.8; SPEC-28 §9 SYN-62): a row of the Action
-- Center with the names while there are any, one notice per burst, nothing for a member, the list emptied by a v2
-- message of the same guildmate and by /accord sync reset; the texts of "what is new" of v0.25.0.
local function A() return AzerothAccord end
local function Tr() return AzerothAccord.Transport end
local function Ex() return AzerothAccord.Executor end
local function Codec() return AzerothAccord.Codec end
local function Up() return AzerothAccord.Upgrade end
local function N() return AzerothAccord.Notify end
local function Actions() return AzerothAccord.Actions end

local BOB, ANN, OFF = "Player-1-00000B0B", "Player-1-00000A2A", "Player-1-000000FF"

local function guild(myRank)
	Mock.guild.Set{ name = "Accord", myRank = myRank, members = {
		{ name = "Bob", rank = 3, guid = BOB, online = true }, { name = "Ann", rank = 3, guid = ANN, online = true },
		{ name = "Officer", rank = 1, guid = OFF, online = true },
	} }
end

-- A guildmate's client of protocol 1 speaks on the old prefix (only its header is read).
local function v1(sender)
	Mock.chat.Receive(Codec().V1_PREFIX, "1|HELLO|AAAA", "GUILD", sender)
	Ex():Flush()
end

local function oldRow()
	for _, r in ipairs(Actions():Rows()) do if r.key == "v1clients" then return r end end
	return nil
end

local function notices()
	local out = {}
	for _, e in ipairs(N():Entries()) do if e.module == "officer" and e.kind == "v1" then out[#out + 1] = e end end
	return out
end

describe("the officers' notice of members on the old version (SYN-62)", function()
	before_boot(function(M) M.features = { actions = true } guild(1) end)

	it("an officer sees a row with the count and the names while they are heard", function()
		isNil(oldRow(), "nobody on the old version yet")
		v1("Bob")
		v1("Ann")
		Mock.Advance(1)
		local list = Up():OldClients()
		eq(#list, 2)
		local row = oldRow()
		notNil(row, "the Action Center row")
		contains(row.title, "2 members still use the old version")
		contains(row.detail, "Ann")
		contains(row.detail, "Bob")
		contains(row.detail, "update together")
	end)

	it("one notice per burst, again only when more are heard", function()
		v1("Bob")
		v1("Ann")
		eq(#notices(), 0, "the notice waits for the rest of the burst")
		Mock.Advance(Up().OLD_NOTICE_WAIT + 5)
		local list = notices()
		eq(#list, 1)
		eq(list[1].args[1], 2)
		contains(list[1].args[2], "Bob")
		-- the same guildmates again: nothing new
		v1("Bob")
		Mock.Advance(Up().OLD_NOTICE_WAIT + 5)
		eq(#notices(), 1)
		-- one more: the unread notice is updated, not repeated
		v1("Officer")
		Mock.Advance(Up().OLD_NOTICE_WAIT + 5)
		eq(#notices(), 1)
		eq(notices()[1].args[1], 3)
	end)

	it("a guildmate heard on protocol 2 leaves the list; /accord sync reset empties it", function()
		v1("Bob")
		v1("Ann")
		Tr():OnReceive(assert(Codec():Encode("MANIFEST", { r = {} })), "GUILD", "Bob")   -- Bob updated
		Ex():Flush()
		eq(#Up():OldClients(), 1)
		eq(Up():OldClients()[1].name, "Ann")
		Mock.Slash("/accord sync reset")
		eq(#Up():OldClients(), 0)
		isNil(oldRow())
	end)

	it("past OLD_NAMES the names end with 'and N more'", function()
		local list = {}
		for i = 1, Up().OLD_NAMES + 3 do list[i] = { name = "M" .. i } end
		local text = Up().NamesText(list)
		contains(text, "M1")
		falsy(text:find("M" .. (Up().OLD_NAMES + 1), 1, true), "only the first names")
		contains(text, "and 3 more")
	end)
end)

describe("a member sees neither", function()
	before_boot(function(M) M.features = { actions = true } guild(3) end)

	it("no row, no notice", function()
		v1("Bob")
		Mock.Advance(Up().OLD_NOTICE_WAIT + 5)
		eq(#Tr():V1Peers(), 1, "the client still knows, and sends it nothing")
		eq(#Up():OldClients(), 0)
		isNil(oldRow())
		eq(#notices(), 0)
	end)
end)

describe("what is new in v0.25.0", function()
	before_boot(function(M) guild(3) end)

	it("the news say that the whole guild must update together", function()
		local news = A().FirstRun.NEWS
		truthy(#news >= 3 and #news <= 5)
		eq(news[1], "WHATSNEW_LINE_TOGETHER")
		contains(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord")["WHATSNEW_LINE_TOGETHER"], "update together")
	end)
end)
