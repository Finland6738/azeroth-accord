-- The profession cooldowns shown to who places an order (#522, review I-27; SPEC-17 §3.9; ADR 0052): nothing is written or
-- sent until the crafter chooses it, a choice taken back withdraws what was sent, the text of a record is read with
-- suspicion, the order window and the lists of crafters show the cooldown of the recipe, and the set travels on today's
-- sync and on the new engine. Every name here is invented.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function CS() return AzerothAccord.CooldownShare end
local function Chars() return AzerothAccord.Characters end

local ME, ALT, BOB, GONE = "Player-1-0000A001", "Player-1-0000A002", "Player-1-0000B001", "Player-1-0000B00F"
local TRANSMUTE, TRANSMUTE2, SALVE = 11479, 11480, 10000
local HOUR, DAY = 3600, 86400

local function guild()
	Mock.features = { personal = true, econ = true }
	Mock.guild.Set{ name = "Accord", myRank = 3, members = {
		{ name = "Me", level = 60, class = "PRIEST", rank = 3, guid = ME },
		{ name = "Alt", level = 30, class = "MAGE", rank = 3, guid = ALT },
		{ name = "Bob", level = 60, class = "MAGE", rank = 3, guid = BOB },
	} }
end

local function account(guid, chars)
	local list = {}
	for i, g in ipairs(chars) do list[i] = { guid = g, name = "C" .. i } end
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = 1, time = GetServerTime(), token = "TOKEN", chars = list, main = chars[1] }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

-- The registry of the characters, as Data/Characters.lua keeps it: what it says of the cooldowns of each one.
local held = {}
local function unregistry()
	local C = Chars()
	if C and C.stubbed then C.List, C.Part, C.stubbed = C.stubbed.List, C.stubbed.Part, nil end
end
local function registry(map)
	unregistry()
	held = map
	local C = Chars()
	C.stubbed = { List = C.List, Part = C.Part }
	C.List = function() local out = {} for guid in pairs(held) do out[#out + 1] = { guid = guid } end return out end
	C.Part = function(_, guid, name) return name == "cooldowns" and held[guid] or nil end
end

local function list(...) local out = {} for _, c in ipairs({ ... }) do out[#out + 1] = { s = c[1], e = c[2] } end return out end

describe("the text of a record", function()
	before_boot(guild)

	it("groups the recipes that share an end, rounds it up and says 0 for a recipe that is ready", function()
		local t = 1000000
		local text = CS().Encode(list({ TRANSMUTE2, t + 7200 + 1 }, { TRANSMUTE, t + 7200 + 2 }, { SALVE, t - 50 }, { 12, t + 90000 }), t)
		eq(text, "0:10000;" .. (math.ceil((t + 7200 + 2) / 300) * 300) .. ":11479,11480;" .. (math.ceil((t + 90000) / 300) * 300) .. ":12")
		eq(CS().Encode(list({ 5, t + 1 }), t), CS().Encode(list({ 5, t + 2 }), t), "a few seconds are not a new record")
		eq(CS().Encode({}, t), "")
	end)

	it("reads what it wrote, and refuses what it does not understand", function()
		local d = CS().Decode("0:10000;1000200:11479,11480")
		eq(#d, 2); eq(d[1].e, 0); eq(d[2].ids[2], 11480)
		for _, bad in ipairs({ "", "x", "0:", "0:1,,2", "5:1;6:1", "0:0", "0:99999999999", ("0:1;"):rep(3) .. "x", "0:" .. ("1,"):rep(25) .. "1" }) do
			isNil(CS().Decode(bad), bad)
		end
		local ids = {}
		for i = 1, 20 do ids[i] = i end
		notNil(CS().Decode("0:" .. table.concat(ids, ",")))
		ids[21] = 21
		isNil(CS().Decode("0:" .. table.concat(ids, ",")), "21 recipes")
	end)

	it("the record has no other field, and belongs to a character of the author's account", function()
		account(ME, { ME, ALT }); account(ALT, { ALT, ME })
		local rec = { id = ALT, author = ME, rev = 1, time = GetServerTime(), c = "0:1" }
		truthy(CS().ValidRecord(rec, S()))
		rec.x = 1
		falsy(CS().ValidRecord(rec, S()))
		rec.x = nil
		falsy(CS().ValidRecord({ id = BOB, author = ME, rev = 1, time = 1, c = "0:1" }, S()), "somebody else's character")
		truthy(CS().ValidRecord({ id = ALT, author = ME, rev = 1, time = 1, del = true }, S()))
		falsy(CS().ValidRecord({ id = ALT, author = ME, rev = 1, time = 1, del = true, c = "0:1" }, S()))
		truthy(CS().Expired({ time = GetServerTime() - 15 * DAY }, GetServerTime()))
		falsy(CS().Expired({ time = GetServerTime() - 13 * DAY }, GetServerTime()))
	end)

	it("the largest record, 20 recipes with 20 different ends, is within the set's limit", function()
		local t, l = GetServerTime(), {}
		for i = 1, 20 do l[i] = { s = 1000000 + i, e = t + i * 3600 } end
		local text = CS().Encode(l, t)
		local size = A().Config.EstimateSize({ id = ME, author = ME, rev = 99999, time = t, c = text })
		T.log(("cdown: the largest record is %d B of %d"):format(size, S().SETS.cdown.maxBytes))
		truthy(size <= S().SETS.cdown.maxBytes)
		truthy(#text <= CS().MAX_TEXT)
	end)
end)

describe("the crafter's choice", function()
	before_boot(guild)

	local function prepare()
		account(ME, { ME, ALT }); account(ALT, { ALT, ME })
		registry({ [ME] = { list = list({ TRANSMUTE, GetServerTime() + 5 * HOUR }, { SALVE, GetServerTime() - 3 * HOUR }) },
			[ALT] = { list = list({ 99, GetServerTime() + 2 * DAY }) }, [GONE] = { list = list({ 5, GetServerTime() + HOUR }) } })
		Mock.Advance(300)
	end

	it("is off until it is made: nothing is written, however the cooldowns change", function()
		prepare()
		falsy(CS().On())
		A().Bus:Emit("CHARACTERS_CHANGED", ME, "cooldowns")
		Mock.Advance(120)
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(600)
		eq(S():Count("cdown"), 0)
		local ok, why = CS():Publish()
		falsy(ok); eq(why, "off")
		eq(CS():Withdraw(), 0)
	end)

	it("turned on writes one record for each character of the account that is in the guild, with cooldowns", function()
		prepare()
		truthy(CS():SetOn(true))
		Mock.Advance(5)
		truthy(CS().On())
		eq(S():Count("cdown"), 2, "Me and Alt; the one that left the guild is not there")
		eq(S():Get("cdown", ME).c, CS().Encode(held[ME].list, GetServerTime()))
		notNil(S():Get("cdown", ALT)); isNil(S():Get("cdown", GONE))
		local ok, why = CS():Publish()
		falsy(ok); eq(why, "unchanged")
	end)

	it("a change is written after a minute, and at most every half hour", function()
		prepare()
		CS():SetOn(true)
		Mock.Advance(5)
		local first = S():Get("cdown", ME).rev
		held[ME] = { list = list({ TRANSMUTE, GetServerTime() + 5 * HOUR }, { SALVE, GetServerTime() - 3 * HOUR }, { TRANSMUTE2, GetServerTime() + 8 * HOUR }) }
		A().Bus:Emit("CHARACTERS_CHANGED", ME, "cooldowns")
		Mock.Advance(70)
		eq(S():Get("cdown", ME).rev, first, "too soon after the last write")
		Mock.Advance(CS().MIN_GAP)
		truthy(S():Get("cdown", ME).rev > first, "written when the gap is over")
		contains(S():Get("cdown", ME).c, tostring(TRANSMUTE2))
	end)

	it("turned off takes back what was sent, at once", function()
		prepare()
		CS():SetOn(true)
		Mock.Advance(5)
		truthy(CS():SetOn(false))
		falsy(CS().On())
		eq(S():Get("cdown", ME).del, true); eq(S():Get("cdown", ALT).del, true)
		A().Bus:Emit("CHARACTERS_CHANGED", ME, "cooldowns")
		Mock.Advance(CS().MIN_GAP + 100)
		eq(S():Get("cdown", ME).del, true, "nothing is written again")
	end)

	it("the choice is a yes or a no, and no until it is made", function()
		eq(A().Config:Get("account.settings.shareCooldowns"), false)
		falsy(select(1, A().Config:Set("account.settings.shareCooldowns", "yes")))
	end)
end)

describe("with the switch personal off", function()
	before_boot(function() guild() Mock.features = { personal = false } end)

	it("nothing is shared and the choice cannot be made", function()
		falsy(CS().On())
		local ok, why = CS():SetOn(true)
		falsy(ok); eq(why, "off")
		eq(S():Count("cdown"), 0)
	end)
end)

describe("what a guildmate sees", function()
	before_boot(guild)

	local function theirs(c, extra)
		local rec = { id = BOB, author = BOB, rev = 1, time = GetServerTime(), c = c }
		for k, v in pairs(extra or {}) do rec[k] = v end
		S():Records("cdown")[BOB] = rec
		return rec
	end

	it("says ready, or ready in so long, for the recipe of the cooldown and nothing for another", function()
		local t = GetServerTime()
		theirs("0:" .. SALVE .. ";" .. (t + 14 * HOUR) .. ":" .. TRANSMUTE)
		eq(CS().For(BOB, SALVE).ready, true)
		eq(CS().For(BOB, TRANSMUTE).ends, t + 14 * HOUR)
		isNil(CS().For(BOB, 5), "a recipe with no cooldown")
		eq(CS().Text(CS().For(BOB, SALVE)), "ready")
		eq(CS().Text(CS().For(BOB, TRANSMUTE)), "ready in 14 h 0 min")
		eq(CS().Text(nil), "")
		Mock.Advance(15 * HOUR)
		theirs("0:" .. SALVE .. ";" .. (t + 14 * HOUR) .. ":" .. TRANSMUTE, { time = GetServerTime() })
		eq(CS().For(BOB, TRANSMUTE).ready, true, "the end has passed")
	end)

	it("nothing from a withdrawn, an expired or a damaged record, or from somebody who is not in the guild", function()
		theirs(nil, { del = true })
		isNil(CS().For(BOB, SALVE))
		theirs("0:" .. SALVE, { time = GetServerTime() - 15 * DAY })
		isNil(CS().For(BOB, SALVE))
		theirs("garbage")
		isNil(CS().For(BOB, SALVE))
		S():Records("cdown")[GONE] = { id = GONE, author = GONE, rev = 1, time = GetServerTime(), c = "0:" .. SALVE }
		isNil(CS().For(GONE, SALVE))
	end)

	it("a record of a crafter who did not choose it does not exist: the lists and the order window show nothing", function()
		isNil(A().Orders and CS().For(BOB, SALVE))
		for _, c in ipairs(A().Orders:CraftersOf(SALVE, BOB)) do isNil(c.cd) end
	end)

	it("the list of the crafters of a recipe carries it, and the member's detail says it", function()
		local t = GetServerTime()
		theirs((t + 3 * HOUR) .. ":" .. SALVE)
		local out = A().Orders:CraftersOf(SALVE, BOB)
		eq(#out, 1); eq(out[1].guid, BOB)
		eq(out[1].cd.ends, t + 3 * HOUR)
		local detail = A().RecipeView.MemberDetail({ profession = "Alchemy", rank = 300, maxRank = 300, source = "shared", time = t, cd = CS().For(BOB, SALVE) })
		contains(detail, "Cooldown: ready in 3 h 0 min")
		local plain = A().RecipeView.MemberDetail({ profession = "Alchemy", rank = 300, maxRank = 300, source = "shared", time = t })
		falsy(plain:find("Cooldown", 1, true))
	end)

	it("the order window says it under the crafter, and in the choices", function()
		local t = GetServerTime()
		theirs((t + 3 * HOUR) .. ":" .. SALVE)
		local V = A().OrdersView
		local d = V:OpenNew(BOB, SALVE)
		notNil(d, "the window opens")
		local line = d.offline:GetText() or ""
		contains(line, "Cooldown: ready in 3 h 0 min")
		local chosen
		for _, c in ipairs(d.crafters) do if c.guid == BOB then chosen = c end end
		notNil(chosen.cd)
	end)

	it("the Timers page has the switch only with a guild, and it is the crafter's choice", function()
		local V = A().TimersView
		truthy(V:Open())
		Mock.Advance(1)
		local f = V.frame
		truthy(f.shareSwitch:IsShown())
		falsy(CS().On())
		f.shareSwitch:SetOn(true)
		truthy(CS().On(), "turned on by the switch")
		f.shareSwitch:SetOn(false)
		falsy(CS().On())
	end)

	it("What I share says it is not shared, and that it is when chosen", function()
		local function row()
			for _, r in ipairs(A().ShareModel.Describe()) do if r.id == "cdown" then return r end end
		end
		notNil(row())
		contains(row().lines[1], "Not shared")
		CS():SetOn(true)
		contains(row().lines[1], "Which recipes")
	end)
end)

-- The set on today's sync: a client of the version before knows nothing of it, and the others are not troubled.
describe("the set between clients", function()
	local function simulated(Mk) Mk.features = { personal = true } end

	it("reaches the guild, a withdrawal too, and nobody refuses it", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, setup = simulated, accounts = true, seed = 5 }
		sim:advance(300)
		local mine = Sim.guidOf(2)
		truthy(sim:client(2):addon().Store:Put("cdown", mine, { c = "0:" .. SALVE .. ";4000000000:" .. TRANSMUTE }))
		isNil((sim:client(2):addon().Store:Put("cdown", mine, { c = "bad" })), "a text that makes no sense is not written")
		isNil((sim:client(2):addon().Store:Put("cdown", Sim.guidOf(3), { c = "0:1" })), "nor a record for somebody else")
		sim:advance(120)
		for _, j in ipairs({ 1, 3 }) do
			local rec = sim:client(j):addon().Store:Get("cdown", mine)
			notNil(rec, "client " .. j)
			eq(rec.c, "0:" .. SALVE .. ";4000000000:" .. TRANSMUTE)
		end
		truthy(sim:client(2):addon().Store:Put("cdown", mine, { del = true }))
		sim:advance(120)
		for _, j in ipairs({ 1, 3 }) do eq(sim:client(j):addon().Store:Get("cdown", mine).del, true) end
		for i = 1, 3 do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i) end
	end)
end)

-- The same on the new engine (SPEC-29): the set is a later one (code 53), on the page shelf, one version for each writer.
local Net = include("engine_net.lua")

local function write(c, ...)
	local leaf, why = c.node:Write(...)
	truthy(leaf, why)
	return leaf
end

describe("the set on the new engine", function()
	it("is the number 53, which a first version of the engine does not have", function()
		local row = A().Engine.Sets.Get("cdown")
		eq(row.code, 53); eq(row.shelf, "page"); eq(row.who, "account"); eq(row.leaves, 0)
		truthy(A().Engine.Sets.Later("cdown"))
		eq(row.max, S().SETS.cdown.maxBytes)
	end)

	it("reaches every client as signed, a withdrawal too, and no client refuses or ignores anything", function()
		local net = Net.new{ clients = 4, officers = { 1 }, seed = 7 }
		for _, c in ipairs(net.clients) do c.opened.all = true c:Login() end   -- a page that shows the set is open everywhere
		net:advance(60)
		local author = net.clients[2]
		write(author, "accounts", author.guid, { n = 0 })
		write(author, "cdown", author.guid, { c = "0:" .. SALVE .. ";4000000000:" .. TRANSMUTE })
		truthy(net:settle(1800))
		net.clients[4]:Logout()
		write(author, "cdown", author.guid, { c = "0:" .. SALVE .. "," .. TRANSMUTE })
		net:advance(30)
		net.clients[4]:Login()
		truthy(net:settle(1800))
		for i, c in ipairs(net.clients) do eq(c:Body("cdown", author.guid).c, "0:" .. SALVE .. "," .. TRANSMUTE, "client " .. i) end
		write(author, "cdown", author.guid, { del = true })
		truthy(net:settle(1800))
		for i, c in ipairs(net.clients) do eq(c:Body("cdown", author.guid).del, true, "client " .. i) end
		for i, c in ipairs(net.clients) do deepEq(c.node.gate.stats.refused, {}, "client " .. i) end
	end)
end)

describe("the choice on the new engine", function()
	before_boot(function() guild() Mock.useEngine = true end)

	it("writes and withdraws through the engine like on today's sync", function()
		account(ME, { ME, ALT }); account(ALT, { ALT, ME })
		registry({ [ME] = { list = list({ TRANSMUTE, GetServerTime() + 5 * HOUR }) } })
		truthy(CS():SetOn(true))
		Mock.Advance(10)
		notNil(S():Get("cdown", ME), "written")
		contains(S():Get("cdown", ME).c, tostring(TRANSMUTE))
		truthy(CS():SetOn(false))
		Mock.Advance(10)
		eq(S():Get("cdown", ME).del, true)
		unregistry()
	end)
end)
