-- The reputation data of who is gone (#886, Data/Departed.lua): erased at once when a complete roster lists no character of the
-- account; likes given stay; who comes back starts from zero, also when somebody sends the old record again.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function D() return AzerothAccord.Departed end

local ME, OFF, BOB, ALT, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000E0E"
local NAMES = { [OFF] = "Officer", [BOB] = "Bob", [ALT] = "Bobalt", [EVE] = "Eve" }
local DAY = 86400

local function guild(rank)
	return function(M)
		M.useEngine, M.features = true, { recruit = true }
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Bobalt", rank = 3, guid = ALT, level = 20, class = "ROGUE", online = false },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end

local function reread()
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
end
local removed = {}
local function leave(name)
	for i, m in ipairs(Mock.guild.members) do
		if m.name == name then removed[name] = table.remove(Mock.guild.members, i) return reread() end
	end
	error("not a member: " .. name)
end
local function comeBack(name) table.insert(Mock.guild.members, removed[name]) reread() end

local function accept(set, rec)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(set, rec, { sender = NAMES[rec.author], dist = "GUILD" })
end
local function account(guid, chars)
	local list = {}
	for i, g in ipairs(chars or { guid }) do list[i] = { guid = g } end
	return { id = guid, author = guid, token = "T" .. guid:sub(-3), chars = list }
end
local function like(letter, target)
	local pseudonym = letter:rep(32)
	return { id = A().Likes.EntryId(pseudonym, target), author = OFF, pseudonym = pseudonym, target = target,
		day = A().Compat.ServerDay() }
end
local function together(observer, pairsTable)
	local day = A().Compat.ServerDay()
	return { id = observer .. ":" .. day .. ":1", author = observer, observer = observer, day = day, pairs = pairsTable }
end
local function key(a, b) return A().CoPlay.PairKey(a, b) end
local function has(set, id) return S():Records(set)[id] ~= nil end
local function minutesWith(guid)
	A().Social:ComputeNow()
	local r = A().Social.state.result
	return r.graph[guid]
end

-- Bob received a like, gave one to Eve ("b"), was seen with Eve, offers to mentor.
local function seed()
	truthy(accept("likes", like("a", BOB)))
	truthy(accept("likes", like("b", EVE)))
	truthy(accept("coplay", together(EVE, { [key(BOB, EVE)] = 60, [key(EVE, OFF)] = 30 })))
	truthy(accept("mentor", { id = "M:" .. BOB, author = BOB, on = true }))
	reread()
end

describe("reputation data of who is gone (#886)", function()
	before_boot(guild(3))

	it("is not touched with an empty or a partial roster", function()
		seed()
		local count, members = GetNumGuildMembers, Mock.guild.members
		GetNumGuildMembers = function() return #Mock.guild.members + 5, 1, 1 end
		leave("Bob")
		truthy(has("likes", like("a", BOB).id), "partial")
		Mock.guild.members = {}
		GetNumGuildMembers = function() return 0, 0, 0 end
		reread()
		truthy(has("likes", like("a", BOB).id), "empty")
		falsy(D():Gone(BOB))
		GetNumGuildMembers, Mock.guild.members = count, members
	end)

	it("stays while one character of the account is in the guild", function()
		truthy(accept("accounts", account(ALT, { ALT, BOB })))
		seed()
		leave("Bob")
		truthy(has("likes", like("a", BOB).id))
		truthy(has("mentor", "M:" .. BOB))
		falsy(D():Gone(BOB))
		leave("Bobalt")
		truthy(D():Gone(BOB))
		falsy(has("likes", like("a", BOB).id))
	end)

	it("goes at once: likes received, time together, the offer; likes given stay", function()
		seed()
		eq(minutesWith(EVE)[BOB], 60)
		leave("Bob")
		falsy(has("likes", like("a", BOB).id))
		truthy(has("likes", like("b", EVE).id), "given by who left")
		eq(A().Likes:Total(EVE), 1)
		falsy(has("mentor", "M:" .. BOB))
		local row = minutesWith(EVE)
		isNil(row[BOB])
		eq(row[OFF], 30, "the others' time together stays")
		isNil(minutesWith(BOB))
	end)

	it("does not come back with the player, nor with a copy sent again", function()
		seed()
		local oldLike, oldTime = like("a", BOB), together(EVE, { [key(BOB, EVE)] = 60 })
		oldLike.time = GetServerTime()
		Mock.StepClock(60)
		leave("Bob")
		Mock.StepClock(2 * DAY)
		comeBack("Bob")
		falsy(D():Gone(BOB))
		eq(A().Likes:Total(BOB), 0)
		local ok, why = accept("likes", oldLike)
		falsy(ok) eq(why, "expired")
		falsy(has("likes", oldLike.id))
		local row = minutesWith(EVE)
		isNil(row and row[BOB], "the old minutes")
		falsy(has("mentor", "M:" .. BOB))
		-- what is new after the return counts
		Mock.StepClock(60)
		truthy(accept("likes", like("c", BOB)))
		eq(A().Likes:Total(BOB), 1)
		accept("coplay", together(OFF, { [key(BOB, OFF)] = 7 }))
		eq(minutesWith(OFF)[BOB], 7)
		truthy(oldTime)
	end)

	it("is forgotten in the own queues, so that who comes back can be liked again", function()
		seed()
		local data = A().GuildKey:Data()
		data.likes = { given = { [BOB] = GetServerTime(), [EVE] = GetServerTime() }, queue = {} }
		Mock.StepClock(60)
		leave("Bob")
		isNil(data.likes.given[BOB])
		notNil(data.likes.given[EVE])
	end)
end)

describe("reputation data of who is gone, on the computers that write it (#886)", function()
	before_boot(guild(1))

	it("takes its own like entries out of its list and writes its co-play pairs again", function()
		truthy(accept("accounts", account(BOB)))
		local mine = like("d", BOB)
		truthy(S():Put("likes", mine.id, { pseudonym = mine.pseudonym, target = BOB, day = mine.day }))
		local day = A().Compat.ServerDay()
		local id = ME .. ":" .. day .. ":1"
		truthy(S():Put("coplay", id, { day = day, observer = ME, pairs = { [key(ME, BOB)] = 40, [key(ME, EVE)] = 20 } }))
		reread()
		local node = A().Engine.Live.Facade().host.node
		local function listed(set)
			local n = 0
			for shelf = 1, 3 do
				for _, e in pairs(node.ledger:Entries(node.writer.key.writer, shelf)) do if e.s == set then n = n + 1 end end
			end
			return n
		end
		Mock.Advance(5)
		Mock.StepClock(60)
		leave("Bob")
		Mock.Advance(5)
		falsy(has("likes", mine.id))
		eq(listed("likes"), 0, "not named any more, so it leaves the disk")
		local rec = S():Get("coplay", id)
		isNil(rec.pairs[key(ME, BOB)])
		eq(rec.pairs[key(ME, EVE)], 20)
		-- an officer says from when, for those who did not see it; it is never taken back
		Mock.Advance(901)
		local said = D():Said(A().Engine.Live.Facade())
		eq(#said, 1)
		eq(said[1].guid, BOB)
		comeBack("Bob")
		Mock.Advance(901)
		eq(#D():Said(A().Engine.Live.Facade()), 1)
		-- a second leaving has its own time
		Mock.StepClock(2 * DAY)
		leave("Bob")
		Mock.Advance(901)
		eq(#D():Said(A().Engine.Live.Facade()), 2)
	end)

	it("learns from an officer's record what it did not see, also of who is back", function()
		truthy(accept("likes", like("e", EVE)))
		reread()
		truthy(has("likes", like("e", EVE).id))
		local node = A().Engine.Live.Facade().host.node
		Mock.StepClock(60)
		local t, day = GetServerTime(), A().Compat.ServerDay()
		truthy(node:Write("_left", EVE .. ":" .. day, { t = t, day = day }))
		reread()
		falsy(D():Gone(EVE))
		falsy(has("likes", like("e", EVE).id))
	end)
end)

describe("reputation data of who is gone, said by an officer's computer (#886)", function()
	before_boot(guild(3))

	it("is erased on a client that did not see the leaving, and this client says nothing", function()
		truthy(accept("accounts", account(OFF)))
		truthy(accept("likes", like("f", BOB)))
		reread()
		truthy(has("likes", like("f", BOB).id))
		local node, Eng = A().Engine.Live.Facade().host.node, A().Engine
		local author
		for writer, w in pairs(node.authority.writers) do if w.chars[OFF] then author = writer end end
		Mock.StepClock(60)
		local t, day = GetServerTime(), A().Compat.ServerDay()
		local rev, leaf = Eng.Revision.New({ set = "_left", id = BOB .. ":" .. day, author = OFF, writer = author,
			stamp = Eng.Revision.Stamp(t), session = 7, names = {}, body = { t = t, day = day } })
		node.ledger:Put(leaf, Eng.Seal.Entry(rev, leaf), author, 1)
		truthy(node.ledger:AddRevision(rev, leaf))
		reread()
		Mock.Advance(901)
		falsy(has("likes", like("f", BOB).id))
		local said = D():Said(A().Engine.Live.Facade())
		eq(#said, 1)
		eq(said[1].guid, BOB)
	end)
end)
