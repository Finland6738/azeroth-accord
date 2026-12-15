-- Members who left (issue #473, review M-14; SPEC-02 §6, SPEC-10 Q267): their `accounts`, `contacts` and `recipes`
-- records go Store.LEFT_DAYS after a complete roster listed neither them nor a character of their account; never with an
-- incomplete roster, never this client's own account, and no other set.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end

local ME, MINE = "Player-1-0000A001", "Player-1-0000A002"
local BOB, BOBALT, EVE, OFF = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000E0E", "Player-1-000000FF"
local DAY = 86400
local SETS = { "accounts", "contacts", "recipes" }

local function guild()
	Mock.guild.Set{ name = "Accord", myRank = 3, officerRanks = 1, members = {
		{ name = "Bob", level = 30, class = "MAGE", rank = 3, guid = BOB, online = false },
		{ name = "Bobalt", level = 12, class = "ROGUE", rank = 3, guid = BOBALT, online = false },
		{ name = "Eve", level = 60, class = "ROGUE", rank = 3, guid = EVE, online = true },
		{ name = "Officer", level = 60, class = "PRIEST", rank = 1, guid = OFF, online = true },
	} }
end

local function rec(id, fields)
	local r = { id = id, author = fields.author or id, rev = 1, time = GetServerTime() }
	for k, v in pairs(fields) do r[k] = v end
	return r
end

-- A record is here. Into today's table by hand; on the new engine as its author's computer wrote it (Tests/lib/engine_store.lua).
local NAMES = { [BOB] = "Bob", [BOBALT] = "Bobalt", [EVE] = "Eve", [OFF] = "Officer" }
local function put(set, r)
	if not Mock.engine then S():Records(set)[r.id] = r return end
	local author = r.author
	if author == ME then
		local fields = S().Copy(r)
		fields.id, fields.author, fields.rev, fields.time = nil, nil, nil, nil
		return truthy(S():Put(set, r.id, fields))
	end
	truthy(S():Accept(set, r, { sender = NAMES[author] or "Officer", dist = "GUILD" }))
end

-- The three records of `guid`; its account record lists `chars` (itself when not said).
local function share(guid, chars, tag)
	local list = {}
	for i, g in ipairs(chars or { guid }) do list[i] = { guid = g } end
	put("accounts", rec(guid, { token = "T" .. guid:sub(-3), chars = list }))
	put("contacts", rec(guid, { account = "T" .. guid:sub(-3), battleTag = tag }))
	put("recipes", rec(guid .. ":164", { author = guid, char = guid, skillLine = 164, ids = "" }))
end

-- How many of the three records of `guid` are held.
local function held(guid)
	local n = 0
	for _, set in ipairs(SETS) do
		if S():Records(set)[set == "recipes" and guid .. ":164" or guid] then n = n + 1 end
	end
	return n
end

local function reread()
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()   -- ROSTER_UPDATED: the sweep
end

local removed = {}
local function leave(name)
	for i, m in ipairs(Mock.guild.members) do
		if m.name == name then
			removed[name] = table.remove(Mock.guild.members, i)
			return reread()
		end
	end
	error("not a member: " .. name)
end
local function comeBack(name)
	table.insert(Mock.guild.members, removed[name])
	reread()
end

local function days(n)
	Mock.StepClock(n * DAY)
	reread()
end

-- `fn` with a roster that has not every member yet.
local function partial(fn)
	local count = GetNumGuildMembers
	GetNumGuildMembers = function() return #Mock.guild.members + 5, 1, 1 end
	local ok, err = pcall(fn)
	GetNumGuildMembers = count
	if not ok then error(err, 0) end
end

local function mark(guid)
	if Mock.engine then return A().Engine.Live.Facade().left[guid] end
	local data = A().GuildKey:Data()
	return data.store.left and data.store.left[guid]
end

describe("members who left (#473)", function()
	before_boot(function() guild() end)

	it("drops their accounts, contacts and recipes after LEFT_DAYS, and refuses them afterwards", function()
		eq(S().LEFT_DAYS, 30)
		share(BOB)
		share(EVE)
		reread()
		isNil(mark(BOB))
		local old = S().Copy(S():Records("contacts")[BOB])
		leave("Bob")
		notNil(mark(BOB), "marked at the first complete roster without him")
		eq(held(BOB), 3)
		days(29)
		eq(held(BOB), 3, "not yet")
		days(1)
		eq(held(BOB), 0)
		eq(held(EVE), 3)
		truthy(mark(BOB).d)
		local ok, why = S():Accept("contacts", old, { sender = "Officer", dist = "GUILD" })
		falsy(ok); eq(why, "expired")
		local accepted, rejected = S():Receive("contacts", { old }, "Officer", "GUILD")
		eq(accepted, 0); eq(rejected, 0, "not held against the officer who has not dropped it yet")
		eq(held(BOB), 0)
		contains(table.concat(S():DebugLines(), "\n"), "1 with their records dropped")
	end)

	it("drops nothing while the roster is incomplete or without every GUID", function()
		share(BOB)
		partial(function()
			leave("Bob")
			days(60)
		end)
		eq(held(BOB), 3)
		isNil(mark(BOB), "not even marked")
		reread()
		notNil(mark(BOB))
		partial(function() days(31) end)
		eq(held(BOB), 3, "marked long ago, but the roster is partial: kept")
		Mock.guild.members[1].guid = nil
		reread()
		eq(held(BOB), 3, "a member without a GUID: nobody is known to have left")
		A().Store:RosterChanged()
		eq(held(BOB), 3, "the login's pruning does not drop them either")
		eq(S():Prune(), 0)
		eq(held(BOB), 3)
	end)

	it("keeps an account while an alt of it is in the guild", function()
		share(BOB, { BOB })                     -- his own record does not know the alt yet: one side is enough
		share(BOBALT, { BOBALT, BOB })
		leave("Bob")
		days(60)
		eq(held(BOB), 3)
		eq(held(BOBALT), 3)
		isNil(mark(BOB))
		leave("Bobalt")
		days(29)
		eq(held(BOB), 3, "counted from the day the last one left")
		days(1)
		eq(held(BOB), 0)
		eq(held(BOBALT), 0)
	end)

	it("keeps a character joined to a member only by the BattleTag", function()
		share(BOB, nil, "Bobby#1234")
		share(BOBALT, nil, "Bobby#1234")
		leave("Bob")
		days(60)
		eq(held(BOB), 3)
	end)

	it("keeps the data of a member who comes back in time, and counts again from the next departure", function()
		share(BOB)
		leave("Bob")
		days(20)
		comeBack("Bob")
		isNil(mark(BOB))
		days(40)
		eq(held(BOB), 3)
		leave("Bob")
		days(20)
		eq(held(BOB), 3)
		days(10)
		eq(held(BOB), 0)
	end)

	it("takes the records again from a member who comes back later", function()
		share(BOB)
		local old = S().Copy(S():Records("accounts")[BOB])
		leave("Bob")
		days(30)
		eq(held(BOB), 0)
		comeBack("Bob")
		isNil(mark(BOB))
		if Mock.engine then eq(held(BOB), 3, "still on the disk for some days: shown again at once")
		else truthy(S():Accept("accounts", old, { sender = "Bob", dist = "GUILD" })) end
	end)

	it("never drops this client's own records nor those of its account's characters", function()
		truthy(A().Accounts:Register{ guid = MINE, name = "Alter Ego", realm = A().Compat.Player.RealmKey() })
		share(ME)
		share(MINE)                             -- not in the guild, and no record links it
		reread()
		days(90)
		eq(held(ME), 3)
		eq(held(MINE), 3)
		isNil(mark(ME))
		isNil(mark(MINE))
	end)

	it("touches no other set", function()
		share(BOB)
		local others = { "recipecat", "likes", "onotes", "gstats", "handbook", "coplay" }
		for _, set in ipairs(others) do S():Records(set)[BOB] = rec(BOB, { char = BOB }) end
		leave("Bob")
		days(31)
		eq(held(BOB), 0)
		for _, set in ipairs(others) do notNil(S():Records(set)[BOB], set) end
	end)
end)
