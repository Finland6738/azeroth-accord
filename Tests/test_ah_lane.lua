-- The board of an auction scan and the lane that carries it (M35.5; SPEC-32 §7.3, §7.5, §10.2, §10.3, ENG-N12; AH-01, AH-06, AH-09, AH-10,
-- AH-13): which items are in the board, what a receiver checks, who asks and who answers, one packet for everybody when three ask, the
-- missing parts, the limits, and the silence in instances, battlegrounds and fights. The clients run the real files on a small network
-- (Tests/lib/ah_net.lua); the last groups are the whole addon. The traffic of a guild is in test_ah_lane_traffic.
local AhNet = include("ah_net.lua")
local function A() return AzerothAccord end
local function AH() return AzerothAccord.AH end
local function SH() return AzerothAccord.AH.Share end
local REALM = "TestRealm"
local ME, BOB = "Player-1-0000A001", "Player-1-00000B0B"
local ON = { econ = true, auctionhouse = true }
local FORBIDDEN = { "PlaceBid", "PostItem", "PostCommodity", "StartCommoditiesPurchase", "CancelAuction", "SetFavoriteItem" }

local function online(net, fresh) for _, c in ipairs(net.clients) do c:Login(fresh ~= false) end end
local function part(e) return e.kind == "P" end
local function whispered(e) return e.kind == "P" and e.dist == "WHISPER" end
local function said(e) return e.kind == "P" and e.dist == "GUILD" end
local function count(net, kind) local n = net:sum(function(e) return e.kind == kind end) return n end
local function phase(c) return c.Lane:State().phase end
local function guild(n, opts)
	opts = opts or {}
	opts.clients = n
	local net = AhNet.new(opts)
	online(net)
	return net
end
local function saved(c, claim) local board, scan = c:Board(claim.house) return board ~= nil and scan.hash == claim.hash end

describe("the board (SPEC-32 §7.3)", function()
	before_boot(function(M) M.features = ON end)

	-- 3,000 trade goods, 3,000 others; the recipes of the catalogue know 600 items, half of them worth nothing.
	local function house()
		local items, known = {}, {}
		for i = 1, 6000 do
			items[i] = { id = i, p = 1 + (i * 7919) % 5000, q = 1 + i % 9, l = i % 60, ql = i % 6 }
			Mock.items.info[i] = { name = "Item " .. i, classID = i % 2 == 0 and 7 or 4 }
		end
		for k = 1, 600 do
			local id = 10 * k - 1            -- odd: none of the classes
			known[k] = id
			items[id].p = k % 2 == 0 and 1 or 9999
			items[id].q = 1
		end
		return items, known
	end
	local function recipes(known)
		local reagents, ids = {}, {}
		for r = 1, #known / 3 do
			ids[r] = 50000 + r
			reagents[50000 + r] = { out = known[r * 3 - 2], made = 1, r = { { known[r * 3 - 1], 2, known[r * 3] } }, at = 1, build = "x" }
		end
		A().Config.db.account.reagents = reagents
		local RC = A().RecipeCatalogue
		RC.Lines = function() return { 171 } end
		RC.Get = function() return { ids = ids } end
	end
	local function ids(board)
		local at, n = {}, 0
		truthy(AH().Each(board, function(id) at[id], n = true, n + 1 end))
		return at, n
	end

	it("first the guild's recipes, then the favourites and the crafting classes, then the rest; the rule that was cut is said", function()
		local items, known = house()
		recipes(known)
		truthy(AH().SetFav(5001, true)) truthy(AH().SetFav(5003, true))
		items[5001].p, items[5001].q = 9000, 900
		items[5003].p, items[5003].q = 1, 1             -- a favourite worth nothing does not win against a better trade good
		local blob = AH().Encode(items)
		local board, n, cut, gave = SH().Board(blob)
		eq(n, 2500) eq(cut, 2) eq(gave[1], 600) eq(gave[2], 1900) eq(gave[3], 0)
		local at, m = ids(board)
		eq(m, 2500)
		for _, id in ipairs(known) do truthy(at[id], "a recipe's item " .. id) end
		truthy(at[5001], "the favourite") falsy(at[5003], "the worthless one")
		-- the 1,899 best trade goods, and none that is worth less than one that was left out
		local lowest, highest = math.huge, 0
		for i = 2, 6000, 2 do local v = items[i].p * items[i].q if at[i] then lowest = math.min(lowest, v) else highest = math.max(highest, v) end end
		truthy(lowest >= highest, lowest .. " " .. highest)
		-- in slices the same, and nothing of the scan changes
		local yields = 0
		eq((SH().Board(blob, function() yields = yields + 1 end)), board) truthy(yields >= 120)
	end)

	it("the third rule fills what the others leave, and a small house is whole", function()
		local items, known = house()
		recipes(known)
		for i = 2, 6000, 2 do if i > 1000 then Mock.items.info[i].classID = 2 end end
		local board, n, cut, gave = SH().Board((AH().Encode(items)))
		eq(n, 2500) eq(cut, 3) eq(gave[1], 600) eq(gave[2], 500) eq(gave[3], 1400)
		eq(select(2, ids(board)), 2500)
		local few = {}
		for i = 1, 300 do few[i] = items[i] end
		board, n, cut = SH().Board((AH().Encode(few)))
		eq(n, 300) eq(cut, 0) eq(board, (AH().Encode(few)), "the same text")
	end)

	it("more items of recipes than fit: the best of them, and nothing else", function()
		local items, known = house()
		for i = 1, 2700 do known[i] = i end
		recipes(known)
		local board, n, cut = SH().Board((AH().Encode(items)))
		eq(n, 2500) eq(cut, 1)
		for id in pairs((ids(board))) do truthy(id <= 2700, tostring(id)) end
	end)

	it("without a catalogue the first rule gives nothing", function()
		local items = house()
		local _, n, cut, gave = SH().Board((AH().Encode(items)))
		eq(n, 2500) eq(cut, 2) eq(gave[1], 0)
	end)

	it("is made with less memory than an open page", function()
		local items = {}
		for i = 1, 20000 do items[i] = { id = i * 3, p = 1 + (i * 7919) % 50000, q = 1 + i % 90, l = i % 60, ql = 1 } end
		local blob = AH().Encode(items)
		items = nil
		collectgarbage("collect") collectgarbage("collect")
		local before, most, k = collectgarbage("count"), 0, 0
		local _, n = SH().Board(blob, function()
			k = k + 1
			if k % 20 == 0 then collectgarbage("collect") most = math.max(most, collectgarbage("count") - before) end
		end)
		eq(n, 2500)
		log(("a scan of 20,000 items: %.2f MB at the most while its board is made"):format(most / 1024))
		truthy(most < 2048)
	end)

	it("a board that comes, is checked and is kept takes little", function()
		local net = guild(2, { seed = 41 })
		net.clients[1]:Scan("neutral", 9000)
		collectgarbage("collect") collectgarbage("collect")
		local before, most, k, check = collectgarbage("count"), 0, 0, net.clients[2].AH.Share.Check
		net.clients[2].AH.Share.Check = function(claim, payload)
			return check(claim, payload, function()
				k = k + 1
				if k % 10 == 0 then collectgarbage("collect") most = math.max(most, collectgarbage("count") - before) end
			end)
		end
		truthy(net.clients[2].Lane:Get("neutral"))
		net:untilTrue(function() return phase(net.clients[2]) == "checking" end, 200)
		collectgarbage("collect")
		local parts = collectgarbage("count") - before
		net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 20)
		net:clear() net.queue = {}
		collectgarbage("collect") collectgarbage("collect")
		log(("a board of 2,500 items that comes: %.2f MB with its parts (the log of the test too), %.2f MB while it is checked, %.2f MB after"):format(
			parts / 1024, most / 1024, (collectgarbage("count") - before) / 1024))
		truthy(k > 0) truthy(math.max(parts, most) < 1024)
	end)
end)

describe("what a receiver checks (SPEC-32 §7.5)", function()
	before_boot(function(M) M.features = ON end)

	it("the length, the fingerprint, the version, every field and the count: any failure is the whole payload", function()
		local board = AH().Encode{ { id = 5, p = 10, q = 1, l = 3, ql = 2 }, { id = 9, p = 20, q = 4 }, { id = 70, p = 9999999999, q = 999999, l = 120, ql = 9 } }
		local function claimOf(payload, n)
			return { n = n or 3, bytes = #payload, hash = A().Engine.Bytes.ToText(A().Hash.SHA256(payload):sub(1, 9)) }
		end
		local good = SH().Payload(board, 2)
		local text, n, cut = SH().Check(claimOf(good), good)
		eq(text, board) eq(n, 3) eq(cut, 2)
		local function no(why, payload, claim) local ok, got = SH().Check(claim or claimOf(payload), payload) isNil(ok, why) eq(got, why) end
		no("length", good .. "x", claimOf(good)) no("length", good:sub(1, -2), claimOf(good)) no("length", 5, claimOf(good))
		no("hash", good:gsub("5,", "6,", 1), claimOf(good))
		no("version", "2" .. good:sub(2)) no("version", "14" .. good:sub(3)) no("version", board) no("version", "10;")
		no("price", SH().Payload("5,0,1,0;4,k,1,0;1,1,1,1", 0))
		no("count", good, claimOf(good, 2)) no("count", good, claimOf(good, 4))
		no("format", "10;5,a,1") no("format", "10;5,a,1,0;") no("order", "10;5,a,1,0;0,a,1,0")
		no("range", "10;5,a,0,0") no("range", "10;5,a,lfls,0") no("range", "10;5,4ldqpds,1,0") no("range", "10;5,a,1,xm") no("range", "10;16v7m,a,1,0")
	end)

	it("a board takes the place of one that was scanned later, because the claims say which is newer; a list without a claim does not", function()
		truthy(AH().PutRead(REALM, "horde", "guild", { at = 100, hash = "AAAAAAAAAAAA" }, "5,a,1,0", 1))
		truthy(AH().PutRead(REALM, "horde", "guild", { at = 90, hash = "BBBBBBBBBBBB", cut = 1 }, "6,a,1,0", 1))
		eq(AH().Get(REALM, "horde", "guild").hash, "BBBBBBBBBBBB")
		eq(select(2, AH().PutBlob(REALM, "horde", "guild", { at = 80 }, "7,a,1,0")), "older")
		eq(select(2, AH().PutRead(REALM, "horde", "guild", { at = 200, hash = "short" }, "7,a,1,0", 1)), "meta")
	end)
end)

describe("one member asks", function()
	it("gets the board by whisper, two packets a second, and holds it from then on: the scanner may be offline", function()
		local net = guild(4, { seed = 1 })
		local claim = net.clients[1]:Scan("neutral", 9000)
		eq(claim.n, 2500)
		eq(select(2, net.clients[1].Lane:Get("neutral")), "have") eq(select(2, net.clients[2].Lane:Get("horde")), "none") eq(select(2, net.clients[2].Lane:Get("goblin")), "off")
		net:advance(60)
		eq(#net.log, 0, "nothing is sent before somebody presses the button")
		truthy(net.clients[2].Lane:Get("neutral"))
		eq(select(2, net.clients[2].Lane:Get("neutral")), "busy")
		local took = net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 200)
		truthy(took)
		local parts, bytes = net:sum(whispered)
		eq(parts, net.clients[1].Lane.Parts(claim.bytes)) eq(net:sum(said), 0)
		eq(count(net, "W"), 1) truthy(count(net, "C") <= 2)
		log(("a board of %d items: %d bytes, %d packets of %d bytes in all, %.0f s from the click to the saved board"):format(claim.n, claim.bytes, parts, bytes, took))
		eq((net.clients[2]:Board("neutral")), (net.clients[1]:Board("neutral")))
		local _, scan = net.clients[2]:Board("neutral")
		eq(scan.by, claim.by) eq(scan.at, claim.at) eq(scan.rows, 27000) eq(scan.n, 2500) eq(scan.cut, 2) eq(scan.who, "C1")
		eq(net:worst().whisper, 2)
		-- the scanner goes; the third one gets it from the second
		net.clients[1]:Logout()
		net:clear()
		truthy(net.clients[3].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[3]) == "saved" end, 200))
		for _, e in ipairs(net.log) do if e.kind == "P" then eq(e.from, 2) end end
		eq(select(2, net.clients[3].Lane:Get("neutral")), "have")
		truthy(net.clients[2].events.AH_LANE > 146, "the popup hears of every part")
		isNil(net.clients[4]:Board("neutral"), "who did not ask has nothing")
	end)

	it("a second one waits for its turn: one board at a time", function()
		local net = guild(3, { seed = 2 })
		net.clients[1]:Scan("neutral", 4000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(35)
		truthy(net.clients[3].Lane:Get("neutral"))
		net:advance(10)
		local s = net.clients[1].Lane:Serving()
		eq(s.to, 2) eq(s.names[1], "C2") eq(s.guild, false) truthy(s.left > 60)
		truthy(net.clients[3].Lane:State().left > 60, "and knows how long it takes")
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" and phase(net.clients[3]) == "saved" end, 300))
		local last
		for _, e in ipairs(net.log) do
			if e.kind == "P" then if last == "C3" then eq(e.target, "C3", "not in turns") end last = e.target end
		end
		eq(net:sum(said), 0) eq(count(net, "W"), 2, "nobody asks twice") isNil(net.clients[1].Lane:Serving())
	end)

	it("two houses are two boards, one after the other", function()
		local net = guild(3, { seed = 3 })
		net.clients[1]:Scan("neutral", 3000) net.clients[1]:Scan("horde", 500)
		truthy(net.clients[2].Lane:Get("neutral")) truthy(net.clients[3].Lane:Get("horde"))
		net:advance(14)
		eq(net.clients[1].Lane:Serving().waiting, 1)
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" and phase(net.clients[3]) == "saved" end, 300))
		eq(net:worst().whisper, 2)
	end)
end)

describe("three ask (SPEC-32 §10.2)", function()
	it("within 30 seconds: the parts go once on GUILD, one a second, and not to each", function()
		local net = guild(12, { seed = 4 })
		local claim = net.clients[1]:Scan("neutral", 9000)
		local total = net.clients[1].Lane.Parts(claim.bytes)
		for i = 2, 11 do truthy(net.clients[i].Lane:Get("neutral")) net:advance(3) end
		local took = net:untilTrue(function() for i = 2, 11 do if phase(net.clients[i]) ~= "saved" then return false end end return true end, 400)
		truthy(took)
		local onGuild, toOne = net:sum(said), net:sum(whispered)
		log(("ten askers in 30 s: %d packets on GUILD and %d by whisper for a board of %d, all have it %.0f s after the last click"):format(onGuild, toOne, total, took))
		truthy(onGuild + toOne <= 1.3 * total) eq(net:worst().guild, 1)
		for i = 2, 11 do eq((net.clients[i]:Board("neutral")), (net.clients[1]:Board("neutral"))) end
		isNil(net.clients[12]:Board("neutral"), "who did not ask keeps nothing of it") eq(net.clients[12].Lane:State().phase, nil)
	end)
end)

describe("parts that are lost", function()
	it("are asked for again, only those, and another holder sends them", function()
		local net = guild(3, { seed = 5 })
		local claim = net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 200))
		net:clear()
		local lost, first = { [7] = true, [60] = true }, nil
		net.lose = function(e, to)
			local k = e.kind == "P" and AH().From36(e.text:sub(8, 9))
			if k and lost[k] and to.index == 3 then lost[k] = nil first = e.from return true end
		end
		truthy(net.clients[3].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[3]) == "saved" end, 300))
		eq(count(net, "W"), 2)
		local wants, again = {}, {}
		for _, e in ipairs(net.log) do
			if e.kind == "W" then wants[#wants + 1] = e elseif e.kind == "P" and #wants == 2 then again[#again + 1] = e end
		end
		eq(#again, 2, "the two that lack") ne(again[1].from, first, "from the other one")
		truthy(wants[2].t - wants[1].t >= 60, "a minute between two requests")
		eq((net.clients[3]:Board("neutral")), (net.clients[1]:Board("neutral")))
	end)

	it("three times at most: then it is given up, and nothing of it is kept", function()
		local net = guild(2, { seed = 6 })
		net.clients[1]:Scan("neutral", 1500)
		net.lose = function(e) return e.kind == "P" and AH().From36(e.text:sub(8, 9)) == 9 end
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "incomplete" end, 600))
		eq(count(net, "W"), 4)
		isNil(net.clients[2]:Board("neutral"))
		eq(net.clients[2].Lane:State().parts, nil)
		net.lose = nil
		net:advance(60)
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 200), "a new click begins again")
	end)

	it("a sender who goes away: the others go on with what lacks", function()
		local net = guild(3, { seed = 7 })
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 200))
		net:clear()
		truthy(net.clients[3].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return (net.clients[3].Lane:State().got or 0) > 50 end, 100))
		local from = net.log[#net.log].from
		net.clients[from]:Logout()
		truthy(net:untilTrue(function() return phase(net.clients[3]) == "saved" end, 200))
		truthy(net:sum(part) <= net.clients[3].Lane.Parts(net.clients[3].Lane:State().bytes) + 3, "nothing twice but what was on its way")
	end)

	it("nobody who has it is online", function()
		local net = guild(3, { seed = 8 })
		net.clients[1]:Scan("neutral", 500)
		net.clients[1]:Logout()
		truthy(net.clients[2].Lane:Get("neutral"))
		local took = net:untilTrue(function() return phase(net.clients[2]) == "nobody" end, 300)
		truthy(took and took < 100, tostring(took))
		eq(count(net, "W"), 2) eq(#net.log, 2)
		local ok, why, left = net.clients[2].Lane:Get("neutral")
		eq(ok, false) eq(why, "wait") truthy(left > 0 and left <= 60)
	end)
end)

describe("what is not taken (AH-10)", function()
	it("a damaged part: the whole board is dropped, and nothing is kept", function()
		local net = guild(2, { seed = 9 })
		net.clients[1]:Scan("neutral", 2000)
		net.tap = function(e) if e.kind == "P" and AH().From36(e.text:sub(8, 9)) == 4 then return e.text:sub(1, -2) .. (e.text:sub(-1) == "1" and "2" or "1") end end
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "damaged" end, 200))
		eq(net.clients[2].Lane:State().why, "hash") isNil(net.clients[2]:Board("neutral"))
		contains(net.clients[2].Lane:DebugLines()[1], "damaged hash 1")
	end)

	it("what nobody asked for, a part of another length, a stranger, one's own words, another shape", function()
		local net = guild(4, { seed = 10 })
		local claim = net.clients[1]:Scan("neutral", 2000)
		local c, mark = net.clients[2], claim.hash:sub(1, 6)
		local data = ("1"):rep(240)
		c.Lane:Receive("P" .. mark .. "01" .. data, "WHISPER", "C3")
		eq(phase(c), nil, "not asked for")
		truthy(c.Lane:Get("neutral"))
		for _, m in ipairs({ { "P" .. mark .. "01" .. data:sub(2) }, { "P" .. mark .. "00" .. data }, { "P" .. mark .. "zz" .. data }, { "PAAAAAA01" .. data },
			{ "P" .. mark .. "01" .. data:sub(2) .. "|" }, { "P" .. mark .. "01" .. data, "Stranger" }, { "P" .. mark .. "01" .. data, "C2" }, { "" }, { "P" }, { 5 } }) do
			c.Lane:Receive(m[1], "WHISPER", m[2] or "C3")
		end
		eq(c.Lane:State().got, 0)
		net.clients[4].member = false
		c.Lane:Receive("P" .. mark .. "01" .. data, "WHISPER", "C4")
		eq(c.Lane:State().got, 0, "who is not in the guild any more")
		c.Lane:Receive("P" .. mark .. "01" .. data, "WHISPER", "C3")
		eq(c.Lane:State().got, 1)
		-- a request in a whisper, or for a board of another fingerprint, a wrong list of parts, or a list of none
		c:Logout()
		net.queue = {}                  -- its own request, still on its way
		net:clear()
		local s, bits = net.clients[1].Lane, math.ceil(net.clients[1].Lane.Parts(claim.bytes) / 6)
		s:Receive("Wn" .. mark, "WHISPER", "C3") s:Receive("WnAAAAAA", "GUILD", "C3") s:Receive("Wh" .. mark, "GUILD", "C3") s:Receive("Wx" .. mark, "GUILD", "C3")
		s:Receive("Wn" .. mark .. "A", "GUILD", "C3") s:Receive("Wn" .. mark .. ("A"):rep(bits), "GUILD", "C3") s:Receive("Wn" .. mark .. ("/"):rep(bits), "GUILD", "C3")
		net:advance(30)
		eq(#net.log, 0)
	end)

	it("who asks again and again is heard once a minute", function()
		local net = guild(3, { seed = 11 })
		local claim = net.clients[1]:Scan("neutral", 600)
		local total = net.clients[1].Lane.Parts(claim.bytes)
		for _ = 1, 40 do net.clients[1].Lane:Receive("Wn" .. claim.hash:sub(1, 6), "GUILD", "C3") net:advance(1) end
		net:advance(30)
		eq(net:sum(part), total, "one board for forty requests")
	end)

	it("a board whose claim is not the newest any more, while it comes and when it is asked for", function()
		local net = guild(4, { seed = 12 })
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		local newer = net.clients[3]:Scan("neutral", 800)
		net:advance(3)
		eq(phase(net.clients[2]), "old") isNil(net.clients[2]:Board("neutral"))
		net:clear()
		net:advance(30)
		eq(#net.log, 0, "and the first one is not sent any more")
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return saved(net.clients[2], newer) end, 100))
	end)

	it("a hidden author's board is not fetched", function()
		local net = guild(2, { seed = 13 })
		net.clients[1]:Scan("neutral", 500)
		truthy(net.clients[2].AH.Hide(net.clients[1].guid, true))
		eq(select(2, net.clients[2].Lane:Get("neutral")), "none")
	end)

	it("a file that was changed by hand is not sent: it is looked at before the first answer, and goes", function()
		local net = guild(3, { seed = 14 })
		local claim = net.clients[1]:Scan("neutral", 600)
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "saved" end, 100))
		for _, i in ipairs({ 1, 2 }) do net.clients[i]:Logout() end
		local held = net.clients[1].account.ahouse.scans.Realm.neutral.guild
		held.blob = held.blob:sub(1, -2) .. (held.blob:sub(-1) == "1" and "2" or "1")
		net.clients[1]:Login()
		net:clear()
		truthy(net.clients[3].Lane:Get("neutral"))
		net:advance(15)
		eq(net:sum(function(e) return e.from == 1 end), 0) isNil(net.clients[1]:Board("neutral"))
		net.clients[2]:Login()
		truthy(net:untilTrue(function() return saved(net.clients[3], claim) end, 200), "the other one still has the real one")
	end)
end)

describe("instances, battlegrounds and fights (ENG-N12)", function()
	-- Tests/lib/ah_net.lua fails the test if a client in one of them sends anything.
	it("nothing is asked for, answered or sent there; an instance ends it at once and the others take over", function()
		for _, kind in ipairs({ "party", "pvp" }) do
			local net = guild(3, { seed = 15 })
			local claim = net.clients[1]:Scan("neutral", 5000)
			net.clients[2].inside = kind
			eq(select(2, net.clients[2].Lane:Get("neutral")), "instance")
			net.clients[2].inside = nil
			truthy(net.clients[2].Lane:Get("neutral"))
			truthy(net:untilTrue(function() return saved(net.clients[2], claim) end, 200))
			truthy(net.clients[3].Lane:Get("neutral"))
			truthy(net:untilTrue(function() return (net.clients[3].Lane:State().got or 0) > 20 end, 100))
			local from = net.log[#net.log].from
			net:clear()
			net.clients[from].inside = kind
			net:advance(2)
			eq(net:sum(), 0) isNil(net.clients[from].Lane:Serving())
			truthy(net:untilTrue(function() return saved(net.clients[3], claim) end, 200), kind)
			for _, e in ipairs(net.log) do ne(e.from, from) end
		end
	end)

	it("nobody but one in an instance has it: nobody answers", function()
		local net = guild(2, { seed = 16 })
		net.clients[1]:Scan("neutral", 500)
		net.clients[1].inside = "raid"
		truthy(net.clients[2].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return phase(net.clients[2]) == "nobody" end, 200))
	end)

	it("who asked and goes into one stops, and keeps nothing", function()
		local net = guild(2, { seed = 17 })
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		net.clients[2].inside = "party"
		net:advance(2)
		eq(phase(net.clients[2]), "stopped") eq(net.clients[2].Lane:State().why, "instance")
		net:advance(100)
		isNil(net.clients[2]:Board("neutral"))
	end)

	it("a fight holds what is being sent, and it goes on after it; a long one ends it", function()
		local net = guild(2, { seed = 18 })
		local claim = net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(30)
		net.clients[1].fight = true
		net:advance(1) net:clear()
		net:advance(10)
		eq(net:sum(), 0) eq(net.clients[1].Lane:Serving().to, 1)
		net.clients[1].fight = false
		net:advance(10)
		truthy(net:sum(part) > 10)
		net.clients[1].fight = true
		net:advance(62)
		isNil(net.clients[1].Lane:Serving())
		net.clients[1].fight = false
		truthy(net:untilTrue(function() return saved(net.clients[2], claim) end, 300), "asked for again after it")
	end)

	it("who asked and fights still gets the parts; the client's silence holds the lane too", function()
		local net = guild(2, { seed = 19 })
		local claim = net.clients[1]:Scan("neutral", 2000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(10)
		net.clients[2].fight = true
		net:advance(70)
		eq(phase(net.clients[2]), "checking", "the check waits for the end of the fight")
		net.clients[2].fight = false
		truthy(net:untilTrue(function() return saved(net.clients[2], claim) end, 20))
		net.clients[2].blocked = true
		net.clients[1]:Scan("horde", 200)
		eq(select(2, net.clients[2].Lane:Get("horde")), "held")
		net.clients[2].blocked, net.clients[2].boss = nil, true
		eq(select(2, net.clients[2].Lane:Get("horde")), "held")
	end)
end)

describe("the limits (ENG-N12)", function()
	it("150 KB an hour for each holder, over a /reload too; then the others, or nobody", function()
		local net = guild(9, { seed = 20 })
		local claim = net.clients[1]:Scan("neutral", 9000)
		local got = 0
		for i = 2, 9 do                    -- one after the other, and nobody keeps it: only the scanner can send
			truthy(net.clients[i].Lane:Get("neutral"))
			net:untilTrue(function() local p = phase(net.clients[i]) return p == "saved" or p == "nobody" or p == "incomplete" end, 600)
			if saved(net.clients[i], claim) then got = got + 1 end
			net.clients[i]:Logout()
			if i == 4 then net.clients[1]:Logout() net.clients[1]:Login() end
		end
		local hour = net:worst().hour
		log(("one holder, eight askers in a row: %d boards, %d bytes in its busiest hour"):format(got, hour))
		truthy(hour <= 150000) truthy(hour > 100000) truthy(got >= 3 and got < 8)
		-- an hour later it can again
		net:advance(3700, 20)
		net.clients[9]:Login(true)
		truthy(net.clients[9].Lane:Get("neutral"))
		truthy(net:untilTrue(function() return saved(net.clients[9], claim) end, 200))
		truthy(net:worst().hour <= 150000)
	end)

	it("the client that lets nothing out for a while: later, not lost", function()
		local net = guild(2, { seed = 21 })
		local claim = net.clients[1]:Scan("neutral", 1000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(8)
		local wire, n = net.clients[1].Lane.wire, 0
		net.clients[1].Lane.wire = function(...) n = n + 1 if n % 3 == 0 then return false, "wait" end return wire(...) end
		truthy(net:untilTrue(function() return saved(net.clients[2], claim) end, 200))
		eq(count(net, "W"), 1)
	end)

	it("an asker who left, or cannot be reached, is not sent to", function()
		local net = guild(3, { seed = 22 })
		net.clients[1]:Scan("neutral", 5000)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(20)
		net.clients[2]:Logout()
		net:clear()
		net:advance(30)
		truthy(net:sum() <= 1) isNil(net.clients[1].Lane:Serving())
		truthy(net.clients[3].Lane:Get("neutral"))
		net.clients[1].unreachable = true
		net:advance(20)
		isNil(net.clients[1].Lane:Serving())
	end)

	it("Cancel: the sender hears it and stops", function()
		local net = guild(2, { seed = 23 })
		net.clients[1]:Scan("neutral", 5000)
		eq(net.clients[2].Lane:Cancel(), false)
		truthy(net.clients[2].Lane:Get("neutral"))
		net:advance(25)
		truthy(net.clients[2].Lane:Cancel()) eq(phase(net.clients[2]), "cancelled")
		net:advance(2)
		net:clear()
		net:advance(20)
		eq(#net.log, 0) isNil(net.clients[1].Lane:Serving()) isNil(net.clients[2]:Board("neutral"))
	end)

	it("two who answer at the same moment: one of them sends", function()
		for seed = 1, 6 do
			local net = guild(8, { seed = 30 + seed })
			local claim = net.clients[1]:Scan("neutral", 900)
			for i = 2, 7 do net.clients[i].AH.PutRead("Realm", "neutral", "guild", net.clients[1].account.ahouse.scans.Realm.neutral.guild, (net.clients[1]:Board("neutral")), claim.n) end
			for i = 1, 7 do net.clients[i].Lane.ANSWER = { 1, 1.4 } end
			truthy(net.clients[8].Lane:Get("neutral"))
			truthy(net:untilTrue(function() return saved(net.clients[8], claim) end, 100))
			net:advance(20)
			eq(net:sum(part), net.clients[8].Lane.Parts(claim.bytes), "seed " .. seed) truthy(count(net, "C") <= 12)
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The whole addon
---------------------------------------------------------------------------------------------------------------------
describe("whole clients", function()
	it("a scan, Get it, and the board on the other computer, over the game's own messages", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, seed = 91, latency = { 0.05, 0.5 }, accounts = true, loss = 0,
			setup = function(M) M.useEngine, M.features = true, { econ = true, auctionhouse = true } end }
		sim:setStep(0.5)
		sim:advance(120)
		local function lane(i) return sim:client(i):addon().AH.Lane end
		local M, rows = sim:client(2).Mock, {}
		for k = 1, 700 do rows[k] = { 1000 + k * 3, 1 + k % 5, 100 + (k * 37) % 900, k % 60, 1 } end
		M.auction.rows = rows
		M.players.Set("npc", { name = "Auctioneer", guid = "Creature-0-1-1-1-8661-0000000001" })
		M.auction.Open()
		truthy(sim:client(2):addon().Prices:Scan())
		sim:advance(15)
		M.auction.Close()
		truthy(lane(2).Holds("neutral"), "the scanner keeps its board")
		sim:advance(170)
		truthy(lane(3):Get("neutral"))
		sim:client(4).Mock.world.inCombat = true
		sim:advance(60)
		eq(lane(3):State().phase, "saved")
		local a, b = sim:client(2):addon().AH.Get("TestRealm", "neutral", "guild"), sim:client(3):addon().AH.Get("TestRealm", "neutral", "guild")
		eq(b.blob, a.blob) eq(b.who, sim:charName(2)) eq(b.n, 700)
		isNil(sim:client(4):addon().AH.Get("TestRealm", "neutral", "guild"))
		local sent, most = 0, 0
		for _, e in ipairs(sim:client(2).Mock.chat.sent) do if e.prefix == "AzAcAH" then sent, most = sent + 1, math.max(most, #e.prefix + #e.message) end end
		truthy(sent >= lane(2).Parts(#a.blob)) eq(most, 255)
		contains(lane(2):DebugLines()[1], "sent to 1 member(s)")
		for i = 1, 4 do eq(#sim:client(i).Mock.errors, 0) end
	end)
end)

describe("with the switch off (AH-13)", function()
	before_boot(function(M)
		M.features = { econ = true }
		M.guild.Set{ name = "Accord", myRank = 3, members = { { name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end)
	it("no prefix is registered, nothing is sent, answered or kept", function()
		eq(A().Features.auctionhouse, false, "as it is released")
		local Lane = AH().Lane
		falsy(C_ChatInfo.IsAddonMessagePrefixRegistered(Lane.PREFIX))
		eq(select(2, Lane:Get("neutral")), "off") falsy(Lane.Holds("neutral")) isNil(Lane:Serving()) isNil(Lane:State().phase)
		Mock.chat.Receive(Lane.PREFIX, "WnAAAAAA", "GUILD", "Bob", "") Mock.chat.Receive(Lane.PREFIX, "CAAAAAA0101", "GUILD", "Bob", "")
		Lane:Receive("WnAAAAAA", "GUILD", "Bob") Lane:Receive("PAAAAAA01" .. ("1"):rep(240), "WHISPER", "Bob")
		Mock.Advance(700)
		eq(#Mock.chat.SentWithPrefix(Lane.PREFIX), 0) isNil(A().Config.db.account.ahouse) eq(#Mock.errors, 0)
	end)
end)

describe("with the switch on, on one client", function()
	before_boot(function(M)
		M.features = ON
		M.guild.Set{ name = "Accord", myRank = 3, members = { { name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true } } }
	end)
	it("the prefix is registered; no guild, the demo or no claim: nothing is asked for", function()
		local Lane = AH().Lane
		truthy(C_ChatInfo.IsAddonMessagePrefixRegistered(Lane.PREFIX))
		eq(select(2, Lane:Get("neutral")), "none")
		A().Demo:Enter()
		eq(select(2, Lane:Get("neutral")), "off")
		A().Demo:Exit()
		Mock.guild.Leave()
		Mock.Advance(5)
		eq(select(2, Lane:Get("neutral")), "off")
		eq(#Mock.chat.SentWithPrefix(Lane.PREFIX), 0) eq(#Mock.errors, 0)
	end)

	it("the code names no function that trades (AH-01), and has no line in the engine", function()
		local source = Mock.ReadSource("AzerothAccord/Data/AuctionHouse/Lane.lua")
		for _, name in ipairs(FORBIDDEN) do isNil(source:find(name, 1, true), name) end
		isNil(source:find("C_AuctionHouse", 1, true)) isNil(source:find("account.prices", 1, true))
		for _, file in ipairs({ "Net/Transport.lua", "Engine/Live.lua", "Engine/Wire.lua", "Net/Store.lua" }) do
			isNil(Mock.ReadSource("AzerothAccord/" .. file):find("AzAcAH", 1, true), file)
		end
	end)
end)
