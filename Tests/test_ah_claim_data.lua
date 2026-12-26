-- The claim of an auction scan, on one client (M35.4; SPEC-32 §7.2, §8, §9; AH-01, AH-05 to AH-07, AH-13, AH-14): the text and the rules of
-- the set `ahscan`, what the player's own scan writes and when it writes nothing, the newest claim of a house, the own older one taken
-- back, and the switch off. The modules are on the new engine (Tests/lib/engine_store.lua).
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function SH() return AzerothAccord.AH.Share end
local function S() return AzerothAccord.Store end
local SET, REALM, DAY = "ahscan", "TestRealm", 86400
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local HASH = "AbC+/0129xYz"
local FORBIDDEN = { "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase", "CancelAuction", "SetFavoriteItem" }

local traded
local function setup(more, features)
	return function(M)
		M.features = features or { econ = true, auctionhouse = true }
		traded = {}
		for _, name in ipairs(FORBIDDEN) do C_AuctionHouse[name] = function() traded[#traded + 1] = name error(name .. " was called", 2) end end
		local guild = { name = "Accord", myRank = 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
		for k, v in pairs(more or {}) do guild[k] = v end
		M.guild.Set(guild)
	end
end

local function now() return GetServerTime() end
local function me() return UnitGUID("player") end
local function text(more)
	local c = { at = now() - 5, n = 2500, rows = 31200, bytes = 29000, hash = HASH }
	for k, v in pairs(more or {}) do c[k] = v end
	return SH().Write(c)
end
local function claim(author, house, more)
	local rec = { id = author .. ":" .. (house or "neutral"), author = author, rev = 1, time = now() }
	rec.c = text(more and more.at and { at = more.at })
	for k, v in pairs(more or {}) do if k ~= "at" then rec[k] = v end end
	return rec
end
local function accept(rec, sender) return S():Accept(SET, rec, { sender = sender or NAME[rec.author], dist = "GUILD" }) end
local function mine(house) return S():Get(SET, me() .. ":" .. (house or "neutral")) end
local function versions()   -- everything of the set that this client ever wrote or took
	local n = 0
	for _, rev in pairs(A().Engine.Live.Facade().host.node.ledger.revs) do if rev.s == SET then n = n + 1 end end
	return n
end
local ROWS = { { 50, 2, 300, 12, 2 }, { 60, 1, 10, 5, 1 }, { 60, 4, 0, 5, 1 }, { 70, 3, 0, 1, 1 } }
local function scan(faction, rows)   -- the player's own scan of a house, as in the game
	Mock.auction.rows = rows or ROWS
	Mock.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001", faction = faction })
	Mock.auction.Open()
	truthy(A().Prices:Scan())
	Mock.Advance(5)
	eq(AH().Scan:State().phase, "done")
	Mock.auction.Close()
end

describe("the record (SPEC-32 §7.2)", function()
	before_boot(setup())

	it("the set is the next free number, on the shelf now, own, 160 bytes, and one the first version does not know", function()
		local set = A().Engine.Sets.Get(SET)
		eq(set.code, 54) eq(set.shelf, "now") eq(set.policy, "own") eq(set.max, 160) eq(S().SETS[SET].maxBytes, 160)
		truthy(A().Engine.Sets.Later(SET))
		eq(A().Engine.Sets.Name(54), SET)
	end)

	it("the text goes and comes back, and has one spelling only", function()
		local c = SH().Read(text())
		eq(c.n, 2500) eq(c.rows, 31200) eq(c.bytes, 29000) eq(c.hash, HASH) eq(c.at, now() - 5)
		local good = text()
		for what, bad in pairs({ ["no text"] = 5, empty = "", ["a number less"] = good:gsub("^[^,]+,", ""), ["one more"] = good .. ",1", upper = good:upper(),
			["a zero before"] = "0" .. good, ["no items"] = text{ n = 0, rows = 0 }, ["too many items"] = text{ n = 2501 }, ["fewer rows than items"] = text{ rows = 2499 },
			["too many rows"] = text{ rows = 10000000 }, ["no bytes"] = text{ bytes = 0 }, ["too long a board"] = text{ bytes = 60001 }, ["a short hash"] = text{ hash = HASH:sub(2) },
			["a long hash"] = text{ hash = HASH .. "A" }, ["a hash of other letters"] = text{ hash = "AbC+/0129x_z" }, ["no time"] = text{ at = 0 }, ["a time of seven letters"] = "1000000" .. good:match(",.*") }) do
			isNil(SH().Read(bad), what)
		end
	end)

	it("the largest one fits in the 160 bytes, with a GUID as long as a real one", function()
		local rec = { id = "Player-5813-0123ABCD:alliance", author = "Player-5813-0123ABCD", rev = 1, time = 1, c = SH().Write{ at = 2176782335, n = 2500, rows = 9999999, bytes = 60000, hash = HASH } }
		local size = A().Config.EstimateSize(rec)
		log(size .. " bytes, the content " .. #A().Engine.Revision.Canonical({ c = rec.c }))
		truthy(size <= 160, tostring(size))
	end)

	it("a claim of another member is taken; a wrong shape is refused", function()
		truthy(accept(claim(BOB)))
		eq(SH():Newest("neutral").by, BOB) eq(SH():Newest("neutral").name, "Bob") eq(SH():Newest("neutral").own, false)
		local n = 0
		local function no(rec, what) n = n + 1 eq(SH().ValidRecord(rec), false, what) eq((accept(rec)), false, what) end
		no(claim(BOB, "goblin"), "no such house") no(claim(BOB, "Horde"), "upper case")
		no(claim(BOB, "horde", { extra = 1 }), "an unknown field") no(claim(BOB, "horde", { c = "x" }), "no claim") no(claim(BOB, "horde", { c = 5 }), "a number")
		local rec = claim(BOB)
		rec.id = BOB
		no(rec, "no house") rec.id = "neutral" no(rec, "no GUID")
		no(claim(BOB, "horde", { at = now() + 1 }), "a scan after its claim") no(claim(BOB, "horde", { at = now() - 1801 }), "31 minutes late")
		truthy(accept(claim(BOB, "horde", { at = now() - 1800 })), "30 minutes")
		log(n .. " wrong records")
	end)

	it("in another's name: refused, whoever brings it", function()
		eq((accept(claim(BOB, nil, { author = EVE }))), false, "Eve claims a scan of Bob")
		eq((accept(claim(BOB, nil, { author = OFF }))), false, "an officer does")
		eq((accept(claim(BOB), "Eve")), false, "Eve signs with Bob's name")
		isNil(SH():Newest("neutral"))
		truthy(accept(claim(BOB)))
		eq((accept({ id = BOB .. ":neutral", author = EVE, rev = 2, time = now() + 1, del = true })), false, "Eve takes Bob's back")
		eq(SH():Newest("neutral").by, BOB)
	end)

	it("one of each house and author every ten minutes: the next waits, and is not lost", function()
		local first = claim(BOB)
		truthy(accept(first))
		Mock.Advance(300)
		local early = claim(BOB, nil, { rev = 2 })
		eq((accept(early)), false)
		eq(SH():Newest("neutral").time, first.time, "the first one stays")
		truthy(accept(claim(BOB, "horde")), "another house") truthy(accept(claim(EVE)), "another author")
		Mock.Advance(301)
		eq(SH().Within(early), true, "asked for again later, it is taken")
		truthy(accept(claim(BOB, nil, { rev = 3 })))
		eq(SH():Newest("neutral").by, BOB)
		-- a forged claim that nobody shows does not hold back the real author's
		eq((accept(claim(OFF, nil, { author = EVE }))), false)
		truthy(accept(claim(OFF)))
	end)
end)

describe("the newest claim of a house (AH-06)", function()
	before_boot(setup())

	it("is that of the latest stamp, whatever comes first, and not of an author hidden here", function()
		Mock.Advance(100)
		truthy(accept(claim(BOB, nil, { at = now() - 50 })))
		truthy(accept(claim(EVE, nil, { time = now() - 60, at = now() - 61 })), "an older one that comes later")
		eq(SH():Newest("neutral").by, BOB)
		-- the stamp counts and not the time of the scan
		truthy(accept(claim(OFF, nil, { time = now() - 1, at = now() - 1000 })))
		eq(SH():Newest("neutral").by, BOB)
		truthy(AH().Hide(BOB, true))
		eq(SH():Newest("neutral").by, OFF)
		truthy(AH().Hide(OFF, true)) truthy(AH().Hide(EVE, true))
		isNil(SH():Newest("neutral")) isNil(SH():Newest("horde"))
		truthy(AH().Hide(BOB, false))
		eq(SH():Newest("neutral").by, BOB)
	end)

	it("ends 14 days after the scan", function()
		truthy(accept(claim(BOB, nil, { at = now() - 1700 })))
		local days = A().Engine.Live.Facade():Ends(SET, BOB .. ":neutral", { c = text() }, math.floor(now() / DAY))
		eq(days, math.floor((now() - 5) / DAY) + 14, "the last day, for the lists")
		Mock.SetServerTime(now() + 14 * DAY - 1701)
		truthy(SH():Newest("neutral"))
		Mock.SetServerTime(now() + 2)
		isNil(SH():Newest("neutral"))
	end)
end)

describe("the own scan", function()
	before_boot(setup())

	it("is claimed once, with the fingerprint of its board, and nothing else of it is in the record", function()
		local told = 0
		A().Bus:On("AH_CLAIMS", function() told = told + 1 end)
		scan(nil)
		local saved = AH().Get(REALM, "neutral", "mine")
		local board, n, cut = SH().Board(saved.blob)
		eq(n, 2, "the item without a buyout is not on the board") eq(cut, 0, "nothing was left out")
		local payload = SH().Payload(board, cut)
		local rec, c = mine(), SH():Newest("neutral")
		truthy(rec) eq(rec.author, me())
		eq(c.own, true) eq(c.at, saved.at) eq(c.n, 2) eq(c.rows, 4) eq(c.bytes, #payload)
		eq(c.hash, A().Engine.Bytes.ToText(A().Hash.SHA256(payload):sub(1, 9)))
		eq(told, 1)
		for k in pairs(rec) do truthy(k == "c" or k == "id" or k == "author" or k == "rev" or k == "time", k) end
		-- the other houses have none, and the same scan is not claimed again
		isNil(mine("alliance")) isNil(mine("horde"))
		eq(select(2, SH():Announce("neutral")), "same") eq(select(2, SH():Announce("horde")), "none") eq(select(2, SH():Announce("goblin")), "none")
		Mock.Advance(400)
		eq(versions(), 1)
		contains(SH():DebugLines()[1], "1 held, 1 of this character; announced 1")
		eq(#traded, 0) eq(#Mock.errors, 0)
	end)

	it("the board is the 2,500 items of the highest price x quantity, the lower id first when equal, the same in slices", function()
		local items, order = {}, {}
		for i = 1, 4000 do
			items[i] = { id = 9000 - i * 2, p = i % 9 == 0 and 0 or 1 + (i * 37) % 90, q = 1 + i % 7, l = i % 60, ql = i % 6 }
			if items[i].p > 0 then order[#order + 1] = items[i] end
		end
		table.sort(order, function(a, b) if a.p * a.q ~= b.p * b.q then return a.p * a.q > b.p * b.q end return a.id < b.id end)
		local blob, yields = AH().Encode(items), 0
		local board, n = SH().Board(blob)
		eq(n, 2500)
		eq((SH().Board(blob, function() yields = yields + 1 end)), board) truthy(yields >= 80, tostring(yields))
		local ids, prices, qtys, lqs = AH().Decode(board)
		local at = {}
		for i, id in ipairs(ids) do at[id] = i end
		for i = 1, 2500 do
			local e = order[i]
			local k = at[e.id]
			if not k or prices[k] ~= e.p or qtys[k] ~= e.q or lqs[k] ~= e.l * 10 + e.ql then fail("item " .. e.id .. ", the " .. i .. "th") end
		end
		eq(select(2, SH().Board("x")), "damaged") eq(select(2, SH().Board("")), "empty") eq(select(2, SH().Board((AH().Encode{ { id = 5, p = 0, q = 1 } }))), "empty")
	end)

	it("a busy house is claimed in slices", function()
		local rows = {}
		for i = 1, 6000 do rows[i] = { 1000 + (i * 7919) % 6000 * 7, 1 + i % 20, 100 + (i * 31) % 90000, i % 60, i % 5 } end
		scan("Horde", rows)
		Mock.Advance(20)
		local c = SH():Newest("horde")
		eq(c.n, 2500) eq(c.rows, 6000)
		log(("6,000 items: a board of %d bytes"):format(c.bytes))
		eq(#Mock.errors, 0)
	end)

	it("a new scan of the house takes the place of the claim, not before ten minutes", function()
		scan(nil)
		local first = mine().time
		-- the server allows one scan in 15 minutes; a second one saved earlier (as if the clock had been wrong) waits for its moment
		Mock.Advance(300)
		truthy(AH().Put(REALM, "neutral", "mine", { at = now(), by = me(), who = "Me", rows = 9 }, { { id = 5, p = 7, q = 1 } }))
		eq(select(2, SH():Announce("neutral")), "recent")
		eq(mine().time, first)
		Mock.Advance(310)
		truthy(mine().time >= first + 600) eq(SH():Newest("neutral").rows, 9)
		eq(#Mock.errors, 0)
	end)
end)

describe("a scan that is not claimed", function()
	before_boot(setup())

	local function put(realm, more)
		local meta = { at = now(), by = me(), who = "Me", rows = 9 }
		for k, v in pairs(more or {}) do meta[k] = v end
		truthy(AH().Put(realm, "neutral", "mine", meta, { { id = 5, p = 7, q = 1 } }))
	end

	it("of another realm, of another character, too old, after somebody's newer one, or of an empty board", function()
		put("OtherRealm")
		eq(select(2, SH():Announce("neutral")), "none", "of another realm")
		put(REALM, { by = BOB })
		eq(select(2, SH():Announce("neutral")), "none", "another character's")
		put(REALM)
		Mock.Advance(1810)
		eq(select(2, SH():Announce("neutral")), "late")
		truthy(accept(claim(BOB, "neutral", { at = now() })))
		put(REALM)
		eq(select(2, SH():Announce("neutral")), "newer", "of the same second")
		Mock.Advance(10)
		truthy(AH().Put(REALM, "horde", "mine", { at = now(), by = me(), rows = 1 }, { { id = 5, p = 0, q = 1 } }))
		SH():Announce("horde")
		Mock.Advance(5)
		eq(versions(), 1, "Bob's only") isNil(mine()) isNil(mine("horde"))
		contains(SH():DebugLines()[1], "empty 1")
	end)

	it("because of the demo mode or of no guild", function()
		put(REALM)
		A().Demo:Enter()
		eq(select(2, SH():Announce("neutral")), "demo") isNil(SH():Newest("neutral")) eq(SH():Retire(), 0)
		A().Demo:Exit()
		Mock.guild.Leave()
		Mock.Advance(5)
		eq(select(2, SH():Announce("neutral")), "guild") isNil(SH():Newest("neutral"))
	end)

	it("a logout before the claim: written at the next login, once", function()
		put(REALM)
		Mock.Reload()
		eq(versions(), 0)
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(30)
		truthy(mine()) eq(versions(), 1)
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(600)
		eq(versions(), 1)
	end)
end)

describe("a guild of another realm (AH-07)", function()
	before_boot(setup({ realm = "Far Away" }))
	it("gets no claim, and the scan stays on this computer", function()
		eq((A().GuildKey.Split(A().GuildKey:Current())), "FarAway")
		scan(nil)
		Mock.Advance(900)
		truthy(AH().Get(REALM, "neutral", "mine"))
		contains(SH():DebugLines()[1], "realm 1")
		eq(versions(), 0) eq(select(2, SH():Announce("neutral")), "realm")
	end)
end)

describe("the own older claim (SPEC-32 §9)", function()
	before_boot(setup())

	it("is taken back when a newer one of the house is here, at a quiet moment, and only that one", function()
		scan(nil)
		Mock.Advance(901)
		scan("Horde")
		truthy(mine()) truthy(mine("horde"))
		Mock.Advance(20)
		truthy(accept(claim(BOB)))
		truthy(mine("neutral").c, "not at once")
		Mock.world.inCombat = true
		Mock.Advance(400)
		truthy(mine("neutral").c, "not in a fight")
		Mock.world.inCombat = false
		Mock.Advance(60)
		eq((mine("neutral") or { del = true }).del, true) truthy(mine("horde").c)
		eq(SH():Newest("neutral").by, BOB)
		contains(SH():DebugLines()[1], "taken back 1")
		-- it is not written again by the next login
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(600)
		eq((mine("neutral") or { del = true }).del, true)
	end)

	it("an older one of somebody else, or one of an author hidden here, changes nothing", function()
		Mock.Advance(100)
		scan(nil)
		truthy(accept(claim(BOB, nil, { time = now() - 50, at = now() - 51 })))
		truthy(AH().Hide(EVE, true))
		truthy(accept(claim(EVE)))
		Mock.Advance(600)
		truthy(mine().c) eq(SH():Newest("neutral").own, true)
	end)

	it("another character of the player may take it back, and not write it", function()
		local same = { SameAccount = function(_, a, b) return a == b or (a == BOB and b == EVE) end }
		eq(SH().ValidRecord({ id = BOB .. ":neutral", author = EVE, rev = 2, time = now(), del = true }, same), true)
		eq(SH().ValidRecord({ id = BOB .. ":neutral", author = OFF, rev = 2, time = now(), del = true }, same), false)
		eq(SH().ValidRecord(claim(BOB, nil, { author = EVE }), same), false)
		eq(SH().ValidRecord({ id = BOB .. ":neutral", author = BOB, rev = 2, time = now(), del = 1 }, same), false)
	end)
end)

describe("with the switch off (AH-13)", function()
	before_boot(setup(nil, { econ = true }))
	it("nothing is written, accepted or read", function()
		eq(A().Features.auctionhouse, false, "as it is released")
		Mock.auction.rows = ROWS
		Mock.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001" })
		Mock.auction.Open()
		truthy(A().Prices:Scan())
		A().Bus:Emit("SYNC_HELLO", true)
		Mock.Advance(600)
		falsy(S().IsActive(SET)) falsy(SH().Enabled())
		eq(select(2, SH():Announce("neutral")), "off") isNil(SH():Newest("neutral")) eq(SH():Retire(), 0)
		eq(select(2, S():Put(SET, me() .. ":neutral", { c = text() })), "set")
		eq((accept(claim(BOB))), false)
		eq(versions(), 0) isNil(A().Config.db.account.ahouse) eq(#Mock.errors, 0)
	end)
end)

describe("the code", function()
	it("names no function that trades or writes the game's favourites (AH-01), and asks the house for nothing", function()
		local source = Mock.ReadSource("AzerothAccord/Data/AuctionHouse/Share.lua")
		for _, name in ipairs(FORBIDDEN) do isNil(source:find(name, 1, true), name) end
		isNil(source:find("C_AuctionHouse", 1, true)) isNil(source:find("Compat.AuctionHouse", 1, true)) isNil(source:find("account.prices", 1, true))
	end)
end)
