-- Battlegrounds in the group finder and the notice of a queue that is ready (#524, review I-29; SPEC-22 §7.6, §9): the
-- activity of a PvP listing is picked from what the client lists (only that), its size is the battleground's, a listing is
-- still the same record that an older client shows as text; the notice comes once for a match that becomes ready, plays no
-- sound of its own unless the player turned the module's sound on, and Accord never accepts, joins or leaves a queue.
local function A() return AzerothAccord end
local function G() return AzerothAccord.Groups end
local function M() return AzerothAccord.GroupsModel end
local function N() return AzerothAccord.Notify end

local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local WSG, AB, AV = "Warsong Gulch", "Arathi Basin", "Alterac Valley"
local LIST = {
	{ name = WSG, maxPlayers = 10, mapID = 489, gameType = "Battleground" },
	{ name = AB, maxPlayers = 15, mapID = 529, gameType = "Battleground" },
	{ name = AV, maxPlayers = 40, mapID = 30, gameType = "Battleground" },
}

local function setup(withList)
	return function(Mk)
		Mk.features = { groups = true, groupfinder = true, actions = true }
		Mk.player.level, Mk.player.classFile = 60, "PRIEST"
		Mk.guild.Set{ name = "Accord", myRank = 3, members = {
			{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB, online = true } } }
		if withList then Mk.pvp.Set{ battlegrounds = LIST } end
	end
end

local function queueNotices()
	local out = {}
	for _, e in ipairs(N():Entries()) do if e.module == "groups" and e.kind == "queue" then out[#out + 1] = e end end
	return out
end

describe("the battlegrounds the client lists", function()
	before_boot(setup(true))

	it("are the menu of a PvP listing, with their sizes, and nothing else", function()
		local list = A().GroupActivities:Pvp()
		eq(#list, 3); eq(list[1].name, WSG); eq(list[2].size, 15)
		eq(A().GroupActivities:PvpSize(AV), 40)
		isNil(A().GroupActivities:PvpSize("Somewhere"))
		isNil(A().GroupActivities:PvpSize(nil))
		local form = M().NewForm({ kind = "pvp", act = "" })
		eq(#M().FormInfo(form).pvp, 3)
		eq(M().FormInfo(form).pvp[1].id, WSG)
		isNil(M().FormInfo(M().NewForm({ kind = "dungeon" })).pvp, "only for PvP")
	end)

	it("a pick sets the activity and the size: 10 and 40 with their roles, 15 as Flex", function()
		local form = M().NewForm({ kind = "pvp", act = "" })
		M().PickBattleground(form, WSG)
		eq(form.act, WSG); eq(form.size, 10); falsy(form.fx)
		M().PickBattleground(form, AB)
		eq(form.size, 15); truthy(form.fx)
		M().PickBattleground(form, AV)
		eq(form.size, 40); falsy(form.fx)
		M().PickBattleground(form, "My own text")
		eq(form.act, "My own text"); isNil(form.size); falsy(form.fx)
		local dungeon = M().NewForm({ kind = "dungeon" })
		local before = dungeon.act
		M().PickBattleground(dungeon, WSG)
		eq(dungeon.act, before, "only a PvP form takes a battleground")
	end)

	it("the listing is the same record as before: kind pvp, the name as text, a size an older client allows", function()
		local form = M().NewForm({ kind = "pvp", act = "" })
		M().PickBattleground(form, WSG)
		local ok, text, how = M().SubmitForm(form)
		truthy(ok, text)
		local own
		for _, e in ipairs(G():List()) do if e.rec.author == ME then own = e.rec end end
		notNil(own)
		eq(own.kind, "pvp"); eq(own.act, WSG); eq(own.size, 10)
		isNil(own.map, "no new field for the battleground"); isNil(own.bg); isNil(own.pvp)
	end)

	it("whether a listing is valid does not depend on the list of this client", function()
		truthy(G().SizeAllowed("pvp", "Arathi Basin", 20, false), "an older client's 20 for Arathi Basin")
		truthy(G().SizeAllowed("pvp", "Arathi Basin", 15, true))
		truthy(G().SizeAllowed("pvp", "A battleground this client does not list", 10, false))
		truthy(G().SizeAllowed("pvp", WSG, 7, true))
		falsy(G().SizeAllowed("pvp", WSG, 7, false))
	end)
end)

describe("a client that lists no battleground", function()
	before_boot(setup(false))

	it("keeps the typed activity of PvP as it was", function()
		eq(#A().GroupActivities:Pvp(), 0)
		local form = M().NewForm({ kind = "pvp", act = "" })
		isNil(M().FormInfo(form).pvp)
		truthy(M().FormInfo(form).text)
	end)
end)

describe("the notice of a queue that is ready", function()
	before_boot(setup(true))

	it("comes once when a match is ready, again for the next one, and never for a queue that only waits", function()
		Mock.Advance(300)   -- after the window of the login, when the notices of a kind are gathered
		Mock.pvp.Queue(1, "queued", WSG)
		Mock.Advance(5)
		eq(#queueNotices(), 0)
		Mock.pvp.Queue(1, "confirm", WSG)
		Mock.Advance(5)
		eq(#queueNotices(), 1)
		contains(A().Notify.Text(queueNotices()[1]), "Warsong Gulch")
		Mock.pvp.Queue(1, "confirm", WSG)   -- the same state again: not told again
		Mock.Advance(5)
		eq(#queueNotices(), 1)
		Mock.pvp.Queue(1, "active", WSG)
		Mock.Advance(5)
		Mock.pvp.Queue(1, "confirm", AB)    -- the next match
		Mock.Advance(5)
		eq(#queueNotices(), 2)
	end)

	it("says it with the words of a queue the client does not name, and ignores a queue it cannot read", function()
		Mock.pvp.Queue(2, "confirm", nil)
		Mock.Advance(5)
		contains(A().Notify.Text(queueNotices()[1]), "a battleground")
		Mock.pvp.Off()
		A().QueueNotice:OnStatus(3)
		eq(#queueNotices(), 1)
	end)

	it("plays no sound by itself, and one only when the player turned the sound of the notices of groups on", function()
		Mock.Advance(300)
		Mock.sounds = {}
		Mock.pvp.Queue(1, "confirm", WSG)
		Mock.Advance(5)
		eq(#Mock.sounds, 0, "no second sound beside the game's own")
		falsy(A().Config:Get("account.settings.notify.groups.sound"))
		-- the player's choice, the same one as for every notice of groups: then the notice plays its sound
		truthy(A().Config:Set("account.settings.notify.groups.sound", true))
		Mock.Advance(300)
		Mock.pvp.Queue(1, "none")
		Mock.pvp.Queue(1, "confirm", AB)
		Mock.Advance(10)
		truthy(#Mock.sounds > 0, "with the sound of the notices of groups on")
	end)

	it("never accepts, joins or leaves a queue", function()
		Mock.pvp.Queue(1, "queued", WSG)
		Mock.pvp.Queue(1, "confirm", WSG)
		Mock.pvp.Queue(1, "active", WSG)
		Mock.pvp.Queue(1, "confirm", AV)
		Mock.Advance(10)
		M().SubmitForm(M().NewForm({ kind = "pvp", act = WSG }))
		eq(Mock.pvp.changed, 0)
	end)

	it("a notice held while the popup goes is not told afterwards", function()
		Mock.pvp.Queue(1, "confirm", WSG)
		Mock.pvp.Queue(1, "none")
		Mock.Advance(10)
		A().QueueNotice:OnStatus(1)
		eq(A().QueueNotice.state.confirm[1], nil)
	end)
end)
