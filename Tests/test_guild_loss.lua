-- A guild key lost for a moment (#683, SPEC-01 §3): the client answers "no guild", or a guild without a name, and gives
-- the same guild again a moment later. That is no leave: no GUILD_CHANGED, the sync, the roster and the records waiting
-- for a vouched row stay, and nothing is sent or read as the guild's meanwhile. A real leave, another guild and a login
-- whose guild arrives late work as before. The harness counts a loss at once; here the waits of the game are set back.
local function A() return AzerothAccord end
local function R() return AzerothAccord.Role end
local function Tr() return AzerothAccord.Transport end

local ME, BOB, ANN = "Player-1-0000A001", "Player-1-00000B0B", "Player-1-00000A2A"
local KEY = "TestRealm/Accord"
local READS = { 3, 10 }
local CONFIRM = 13   -- their sum

local function guild(name)
	Mock.guild.Set{ name = name or "Accord", myRank = 0, members = {
		{ name = "Bob", rank = 3, guid = BOB }, { name = "Ann", rank = 3, guid = ANN } } }
end

-- The client's passing answers. Each returns the function that brings the guild back, with the game's event.
local function noGuild()
	local real = IsInGuild
	local info, leader, count = GetGuildInfo, IsGuildLeader, GetNumGuildMembers
	IsInGuild = function() return false end
	GetGuildInfo, IsGuildLeader = function() return nil end, function() return false end
	GetNumGuildMembers = function() return 0, 0, 0 end
	Mock.Fire("PLAYER_GUILD_UPDATE", "player")
	return function()
		IsInGuild, GetGuildInfo, IsGuildLeader, GetNumGuildMembers = real, info, leader, count
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
	end
end
local function noName()
	local info, club = GetGuildInfo, C_Club.GetClubInfo
	GetGuildInfo, C_Club.GetClubInfo = function() return nil end, function() return nil end
	Mock.Fire("PLAYER_GUILD_UPDATE", "player")
	return function()
		GetGuildInfo, C_Club.GetClubInfo = info, club
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
	end
end

local function track()
	local changes = {}
	A().Bus:On("GUILD_CHANGED", function(key, old) changes[#changes + 1] = tostring(key) .. "<" .. tostring(old) end)
	A().Bus:On("ROLE_CHANGED", function(role, _, old) changes[#changes + 1] = role .. "<" .. old end)
	return changes
end

-- Ann's recipe carried by Bob: it waits for a vouched row (SPEC-28 SYN-19).
local function carried()
	A().Vouch:Hold("recipes", { id = ANN .. ":171", author = ANN, char = ANN, skillLine = 171, rev = 1,
		time = GetServerTime() - 3600, rank = 300, maxRank = 300, name = "Alchemy", ids = { 2329 } }, "Bob")
	eq(A().Vouch:Waiting(), 1)
end

local function debugText() return table.concat(R():DebugLines(), "\n") end

-- A test of a character in "Accord" with the game's waits.
local function case(name, fn)
	it(name, function()
		guild()
		R().LOSS_READS = READS
		A().Roster:Build()
		fn()
	end)
end

describe("a known guild that the client does not give for a moment (#683)", function()
	for name, lose in pairs({ ["no guild"] = noGuild, ["a guild without a name"] = noName }) do
		case(name .. ", then the same guild: nothing changes, the sync and the waiting records stay", function()
			local changes = track()
			local S = A().Sync.state
			S.present.Bob = { guid = BOB, at = GetTime(), officer = false }
			S.stats.recSent = 7
			carried()
			local back = lose()
			eq(R():GuildKey(), KEY); eq(R():Get(), "gm"); truthy(R():Unsure())
			Mock.Advance(2)
			back()
			falsy(R():Unsure())
			Mock.Advance(30)
			deepEq(changes, {}, "neither GUILD_CHANGED nor ROLE_CHANGED")
			eq(A().Sync.state, S, "the sync was not reset")
			notNil(S.present.Bob); eq(S.stats.recSent, 7)
			eq(A().Vouch:Waiting(), 1, "the record still waits for its row")
			contains(debugText(), "read empty: 1 time(s)")
			contains(debugText(), "ignored 1 (longest 2.0 s), confirmed 0")
		end)
	end

	case("a loss that only the second read ends is ignored too, without an event of the game", function()
		local changes = track()
		local back = noGuild()
		Mock.Advance(CONFIRM - 1)
		local fire = Mock.Fire
		Mock.Fire = function() end
		back()
		Mock.Fire = fire
		Mock.Advance(5)
		falsy(R():Unsure())
		deepEq(changes, {})
	end)

	case("a loading screen in between starts the reads again", function()
		local changes = track()
		local back = noGuild()
		Mock.Advance(CONFIRM - 1)
		Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
		Mock.Advance(CONFIRM - 1)
		deepEq(changes, {})
		back()
		deepEq(changes, {})
		eq(R():GuildKey(), KEY)
	end)

	case("five losses in a row: not one GUILD_CHANGED", function()
		local changes = track()
		for _ = 1, 5 do
			local back = noGuild()
			Mock.Advance(1)
			back()
			Mock.Advance(300)
		end
		deepEq(changes, {})
		contains(debugText(), "read empty: 5 time(s) (no guild 5, no name 0, no realm 0)")
		contains(debugText(), "ignored 5")
	end)

	case("the guild's messages wait meanwhile, and go out once the guild is back", function()
		local sent = {}
		Tr().wire = function(_, _, dist, _, done) sent[#sent + 1] = dist done(0) end
		local back = noGuild()
		Tr():Send("GUILD", { t = "REC", s = "contacts", r = {} })
		Mock.Advance(8)
		eq(#sent, 0, "nothing leaves while the guild is in doubt")
		eq(Tr():Pending(), 1)
		back()
		Mock.Advance(3)
		eq(#sent, 1)
	end)

	case("the roster, the members' index and the observers keep what they had", function()
		eq(A().Roster:Count(), 3)
		notNil(A().Store:Member("Bob"))
		local back = noGuild()
		Mock.Fire("GUILD_ROSTER_UPDATE")
		Mock.Advance(6)
		eq(A().Roster:Count(), 3, "an empty answer empties nothing")
		falsy(A().Roster:IsComplete(), "nothing may be removed because of it")
		notNil(A().Store:Member("Bob"))
		local _, complete = A().Timeline.ReadRoster()
		falsy(complete)
		back()
		Mock.Advance(40)
		eq(A().Roster:Count(), 3)
		truthy(A().Roster:IsComplete())
	end)

	case("a module that looks before any event of the game starts the doubt by itself", function()
		local changes = track()
		local fire = Mock.Fire
		Mock.Fire = function() end
		local back = noGuild()
		truthy(R():Unsure())
		back()
		Mock.Fire = fire
		Mock.Advance(4)
		falsy(R():Unsure())
		deepEq(changes, {})
	end)
end)

describe("a real change of guild (#683)", function()
	case("a leave, a kick or a disband counts once every read agrees, and resets what it did", function()
		carried()
		local S = A().Sync.state
		local changes = track()
		Mock.guild.Leave()
		Mock.Advance(CONFIRM - 1)
		deepEq(changes, {})
		Mock.Advance(2)
		deepEq(changes, { "none<gm", "nil<" .. KEY })
		isNil(R():GuildKey()); eq(R():Get(), "none"); falsy(R():Unsure())
		ne(A().Sync.state, S, "the sync starts from nothing")
		eq(A().Vouch:Waiting(), 0)
		contains(debugText(), "ignored 0 (longest 0.0 s), confirmed 1")
	end)

	case("a message written for the guild that was left is never sent", function()
		local sent = {}
		Tr().wire = function(_, _, dist, _, done) sent[#sent + 1] = dist done(0) end
		Mock.guild.Leave()
		Tr():Send("GUILD", { t = "REC", s = "contacts", r = {} })
		Mock.Advance(5)
		guild("Other")
		Mock.Advance(30)
		eq(#sent, 0)
		eq(Tr():Pending(), 0)
	end)

	case("another guild counts at once, also during the doubt, and gets its own table", function()
		local first = A().GuildKey:Data()
		local changes = track()
		guild("Beta")
		deepEq(changes, { "gm<gm", "TestRealm/Beta<" .. KEY })
		Mock.guild.Leave()
		Mock.Advance(1)
		guild("Gamma")
		eq(changes[#changes], "TestRealm/Gamma<TestRealm/Beta", "no nil in between")
		eq(R():GuildKey(), "TestRealm/Gamma"); falsy(R():Unsure())
		ne(A().GuildKey:Data(), first)
		local n = #changes
		Mock.Advance(60)
		eq(#changes, n, "the old doubt is over")
	end)

	case("the next guild without a name yet: the old key goes, nothing is read as the old guild's", function()
		local changes = track()
		Mock.Advance(5)   -- the answers on their way arrive
		C_GuildInfo.GuildRoster = function() end   -- the server is slow
		Mock.guild.Leave()
		Mock.guild.Set{ name = "Beta", myRank = 3, late = true }
		Mock.Advance(5)
		truthy(R():Unsure())
		Mock.Advance(10)
		isNil(R():GuildKey())
		Mock.guild.Reveal("INITIAL_CLUBS_LOADED")
		eq(R():GuildKey(), "TestRealm/Beta")
		deepEq({ changes[2], changes[4] }, { "nil<" .. KEY, "TestRealm/Beta<nil" })
	end)

	case("the same name without the guild's own realm is a partial answer, not another guild", function()
		Mock.guild.Set{ name = "Accord", realm = "Other Realm", myRank = 3 }
		eq(R():GuildKey(), "OtherRealm/Accord", "a realm the client tells counts at once")
		local changes = track()
		Mock.guild.noInfoName = true
		Mock.guild.realm = nil
		Mock.Fire("PLAYER_GUILD_UPDATE", "player")
		eq(R():GuildKey(), "OtherRealm/Accord")
		Mock.guild.noInfoName, Mock.guild.realm = nil, "Other Realm"
		Mock.Advance(4)
		deepEq(changes, {})
		falsy(R():Unsure())
	end)

	case("another character of the account starts from its own guild", function()
		Mock.Relog(60, function() Mock.guild.Leave() end)
		R().LOSS_READS = READS
		isNil(R():GuildKey()); eq(R():Get(), "none"); falsy(R():Unsure())
	end)
end)

describe("a login whose guild arrives late (#683)", function()
	before_boot(function(M)
		M.guild.Set{ name = "Accord", myRank = 3, late = true, members = { { name = "Bob", guid = BOB } } }
	end)

	it("is no loss: one GUILD_CHANGED when the name comes", function()
		R().LOSS_READS = READS
		local changes = track()
		isNil(R():GuildKey()); falsy(R():Unsure())
		Mock.Advance(30)
		eq(R():GuildKey(), KEY)
		deepEq(changes, { "member<member", KEY .. "<nil" })
		contains(debugText(), "read empty: 0 time(s)")
	end)
end)

describe("the guild vault while the guild is in doubt (#683)", function()
	it("is not read, then read when the guild is back", function()
		guild()
		R().LOSS_READS = READS
		local B = A().Bank
		local back = noGuild()
		local asked = 0
		A().Compat.Bank.Enabled = function() return true end
		A().Compat.Bank.NumTabs = function() asked = asked + 1 return 0 end
		B:OnOpened()
		Mock.Advance(5)
		eq(asked, 0)
		back()
		Mock.Advance(2)
		truthy(asked > 0)
	end)
end)
