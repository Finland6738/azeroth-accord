-- The Secret Santa (M15.5; SPEC-19 §7, SANTA-01..SANTA-07; SPEC-10 Q71): the circle is one cycle with nobody to itself;
-- the draw is pinned by the organizer's commitment and gives the same pairs every time; only the drawn giver opens its
-- pair, nobody else and not the recipient (the criterion of M15.5); D: and P: are written once, from the organizer too,
-- and there is no Draw again (the criterion); the keys go only to the organizer, by whisper, and are deleted after the
-- draw; one join per account; cancel and the 30 days; retention; the page, the notices, the backup, the demo, the
-- switches; between clients, on the wire.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function X() return AzerothAccord.Santa end
local function V() return AzerothAccord.SantaView end

local ME = "Player-1-0000A001"
local OFF, BOB, EVE, CAR, DAN = "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E", "Player-1-00000CA0",
	"Player-1-00000DA0"
local NAME = { [ME] = "Me", [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve", [CAR] = "Car", [DAN] = "Dan" }
local DAY = 86400

local function setup(myRank, features)
	return function(M)
		M.features = features or { community = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
			{ name = "Car", rank = 3, guid = CAR, level = 60, class = "DRUID", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 60, class = "HUNTER", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function must(v, note) truthy(v, note) return v end
local function dayOf(t) return A().Timeline.DayOf(t) end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end
local function key(i) return A().Hash.SHA256Hex("test key " .. tostring(i)) end

local sent
local function watch()
	sent = {}
	local T_ = A().Transport
	local original = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = { dist = dist, msg = msg, opts = opts or {} }
		return original(self, dist, msg, opts)
	end
end

local function accept(rec, sender)
	return S():Accept("santa", rec, { sender = NAME[sender or rec.author], dist = "GUILD" })
end
local function taken(rec, sender)
	local ok, why = accept(rec, sender)
	eq(why, nil)
	eq(ok, true)
end
local function refused(rec, sender, why)
	local ok, w = accept(rec, sender)
	eq(ok, false, "refused: " .. tostring(why))
	eq(w, why)
end

-- A member joins: its record arrives, and its key by whisper.
local function join(id, guid, x, wish)
	local _, n = X().Parse(id)
	taken({ id = ("J:%d:%s"):format(n, guid), author = guid, rev = 1, time = now(), wish = wish, at = now(), state = "in" })
	if x then eq(X():Receive({ t = "SANTA", k = "key", e = id, g = guid, x = x }, NAME[guid], "WHISPER"), true) end
end

-- This client (an officer) opens an event whose joining closes tomorrow.
local function open()
	return must(X():NewEvent({ title = "Winter gifts", note = "5 gold", join = dayOf(now() + DAY), gift = dayOf(now() + 10 * DAY) }))
end

-- true when a string inside `t` (any depth) holds `x`.
local function holds(t, x, seen)
	seen = seen or {}
	if type(t) == "string" then return t:find(x, 1, true) ~= nil end
	if type(t) ~= "table" or seen[t] then return false end
	seen[t] = true
	for k, v in pairs(t) do
		if holds(k, x, seen) or holds(v, x, seen) then return true end
	end
	return false
end

local function pastJoin(rec) Mock.Advance((A().Timeline.DayNumber(rec.join) + 1) * DAY - now() + 60, 60) end

local function pairsOf(n)
	local out = {}
	for id, rec in pairs(S():Records("santa")) do
		if id:sub(1, #("P:" .. n .. ":")) == "P:" .. n .. ":" then out[#out + 1] = rec end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the circle (SPEC-19 §7.4, SANTA-07)", function()
	before_boot(setup(1))

	local function entries(count)
		local out = {}
		for i = 1, count do out[i] = { guid = ("Player-1-%08X"):format(0x100 + i), x = key(i) } end
		return out
	end

	it("is one cycle: everybody gives once and receives once, nobody to itself", function()
		for _, count in ipairs({ 3, 7, 60 }) do
			local list = must(X().Pairs("S:" .. OFF .. ":1", key("secret"), entries(count)))
			eq(#list, count)
			local nextOf, recv = {}, {}
			for _, p in ipairs(list) do
				truthy(p.giver.guid ~= p.recipient.guid, "nobody to itself")
				isNil(nextOf[p.giver.guid])
				isNil(recv[p.recipient.guid])
				nextOf[p.giver.guid], recv[p.recipient.guid] = p.recipient.guid, true
			end
			local at, steps = list[1].giver.guid, 0
			repeat at, steps = nextOf[at], steps + 1 until at == list[1].giver.guid or steps > count
			eq(steps, count, "a single cycle of " .. count)
		end
		eq(select(2, X().Pairs("S:x:1", key("secret"), entries(2))), "few")
		eq(select(2, X().Pairs("S:x:1", key("secret"), entries(61))), "many")
	end)

	it("is pinned: the same secret and keys give the same pairs, in any order, and nothing can re-roll it", function()
		local id, list = "S:" .. OFF .. ":5", entries(8)
		local function text(pairs_)
			local out = {}
			for _, p in ipairs(pairs_) do out[#out + 1] = p.giver.guid .. ">" .. p.recipient.guid end
			table.sort(out)
			return table.concat(out, ",")
		end
		local first = text(X().Pairs(id, key("secret"), list))
		local reversed = {}
		for i = #list, 1, -1 do reversed[#reversed + 1] = list[i] end
		eq(text(X().Pairs(id, key("secret"), reversed)), first, "the order of the joins changes nothing")
		for _ = 1, 5 do eq(text(X().Pairs(id, key("secret"), list)), first, "drawing again gives the same pairs") end
		truthy(text(X().Pairs(id, key("another"), list)) ~= first, "another secret is another draw")
		truthy(text(X().Pairs("S:" .. OFF .. ":6", key("secret"), list)) ~= first, "another event is another draw")
		for _ = 1, 17 do math.random() end
		eq(text(X().Pairs(id, key("secret"), list)), first, "math.random plays no part")
		eq(select(2, X().Pairs(id, "not hex", list)), "secret")
	end)

	it("keeps two characters of one account apart when it is asked to", function()
		local list = entries(6)
		local same = function(a, b)
			local pair = { [list[1].guid] = list[2].guid, [list[2].guid] = list[1].guid }
			return pair[a] == b
		end
		for s = 1, 10 do
			for _, p in ipairs(must(X().Pairs("S:x:" .. s, key(s), list, same))) do falsy(same(p.giver.guid, p.recipient.guid)) end
		end
	end)

	it("seals each pair so that only the giver's key opens it", function()
		local id = "S:" .. OFF .. ":9"
		local list = entries(10)
		local sealed = {}
		for _, p in ipairs(must(X().Pairs(id, key("secret"), list))) do
			local g, c = X().Seal(p.giver.x, id, p.recipient.guid)
			eq(#g, 16)
			eq(#c, 48)
			sealed[#sealed + 1] = { g = g, c = c, giver = p.giver, recipient = p.recipient.guid }
		end
		for _, mine in ipairs(sealed) do
			eq(X().Tag(mine.giver.x, id), mine.g)
			eq(X().Open(mine.giver.x, id, mine.c), mine.recipient, "the giver opens its own pair")
			for _, other in ipairs(sealed) do
				if other ~= mine then
					truthy(X().Tag(mine.giver.x, id) ~= other.g, "a key finds no other pair")
					isNil(X().Open(mine.giver.x, id, other.c), "a key opens no other pair")
				end
			end
		end
		isNil(X().Open(key("outsider"), id, sealed[1].c), "a key that is not in the draw opens nothing")
		-- the GUID cannot be read from c without the key: no byte of it shows
		for _, s in ipairs(sealed) do falsy(s.c:find(A().Hash.ToHex(s.recipient:sub(1, 8)), 1, true)) end
	end)

	it("works with the bit library of WoW Forever (no ror), also a build with signed results", function()
		isNil(bit.ror); isNil(bit.tobit)
		local id = "S:" .. OFF .. ":9"
		local list = entries(10)
		local plain = must(X().Pairs(id, key("secret"), list))
		Mock.UseBit("signed")
		local signed = must(X().Pairs(id, key("secret"), list))
		eq(#signed, #plain)
		for i, p in ipairs(signed) do
			eq(p.giver.x, plain[i].giver.x); eq(p.recipient.guid, plain[i].recipient.guid, "the same circle")
		end
		local sealed = {}
		for _, p in ipairs(signed) do
			local g, c = X().Seal(p.giver.x, id, p.recipient.guid)
			sealed[#sealed + 1] = { g = g, c = c, giver = p.giver, recipient = p.recipient.guid }
		end
		Mock.UseBit("unsigned")
		for _, s in ipairs(sealed) do
			eq(X().Tag(s.giver.x, id), s.g)
			eq(X().Open(s.giver.x, id, s.c), s.recipient, "sealed with one convention, opened with the other")
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the draw (SANTA-02, the criterion of M15.5)", function()
	before_boot(setup(1))

	it("is done once by the organizer, and only the drawn giver learns its recipient", function()
		local event = open()
		local _, n = X().Parse(event.id)
		local book = X().Book()
		truthy(book.secret[event.id])
		eq(X().Commit(book.secret[event.id]), event.cs, "the event carries the commitment")
		local keys = { [BOB] = key("bob"), [EVE] = key("eve"), [CAR] = key("car"), [DAN] = key("dan") }
		for guid, x in pairs(keys) do join(event.id, guid, x, "a wish of " .. NAME[guid]) end
		eq(select(2, X():Draw(event.id)), "early", "not before the last day to join")
		pastJoin(event)
		local preview = must(X():DrawPreview(event.id))
		eq(preview.count, 4)
		local draw = must(X():Draw(event.id))
		eq(draw.k, 4)
		local list = pairsOf(n)
		eq(#list, 4)
		-- the organizer's computer forgot everything it could draw again with
		isNil(book.secret[event.id])
		isNil(book.got[event.id])
		eq(select(2, X():Draw(event.id)), "drawn")
		eq(select(2, X():DrawPreview(event.id)), "drawn")
		-- each giver opens exactly one pair, its own; the recipient is never the giver
		local recipients = {}
		for guid, x in pairs(keys) do
			local opened = {}
			for _, p in ipairs(list) do
				local r = X().Open(x, event.id, p.c)
				if r then opened[#opened + 1] = r end
			end
			eq(#opened, 1, NAME[guid] .. " opens one pair")
			truthy(opened[1] ~= guid)
			truthy(keys[opened[1]], "a participant")
			recipients[opened[1]] = true
		end
		local count = 0
		for _ in pairs(recipients) do count = count + 1 end
		eq(count, 4, "everybody receives")
		-- the organizer did not join: it holds no key, and the page shows it only the number of pairs
		local row = must(X():Event())
		isNil(row.recipient)
		truthy(row.drawn)
		eq(row.k, 4)
		falsy(row.canDraw)
		for _, p in ipairs(list) do
			for _, x in pairs(book.keys) do isNil(X().Open(x, event.id, p.c)) end
		end
	end)

	it("cannot be repeated to fish for a name: a second D: or another P: is refused, from the organizer too", function()
		local event = open()
		local _, n = X().Parse(event.id)
		for i, guid in ipairs({ BOB, EVE, CAR }) do join(event.id, guid, key(i)) end
		pastJoin(event)
		local draw = must(X():Draw(event.id))
		local list = pairsOf(n)
		-- the organizer's own client writes nothing new
		eq(select(2, S():Put("santa", "D:" .. n, { k = 3, at = now() })), "owner")
		eq(select(2, S():Put("santa", list[1].id, { c = list[2].c })), "owner")
		-- from the wire, even signed by the organizer and passed on by it: refused as locked
		local again = { id = "D:" .. n, author = ME, rev = 1, time = now() + 5, k = 3, at = now() }
		refused(again, OFF, "locked")
		refused({ id = "D:" .. n, author = ME, rev = 2, time = now() + 5, k = 3, at = now() }, OFF, "owner")
		refused({ id = list[1].id, author = ME, rev = 1, time = now() + 5, c = list[2].c }, OFF, "locked")
		-- a pair beyond k is refused, whatever its g
		refused({ id = ("P:%d:%s"):format(n, ("0"):rep(16)), author = ME, rev = 1, time = now(), c = ("a"):rep(48) }, OFF,
			"owner")
		eq(#pairsOf(n), 3)
		eq(S():Get("santa", "D:" .. n).time, draw.time, "the first draw stays")
		-- the page has no Draw again
		local row = X():Event()
		falsy(row.canDraw)
		eq(#Mock.errors, 0)
	end)

	it("draws only with the secret the event committed to", function()
		local event = open()
		for i, guid in ipairs({ BOB, EVE, CAR }) do join(event.id, guid, key(i)) end
		pastJoin(event)
		local book = X().Book()
		local real = book.secret[event.id]
		book.secret[event.id] = key("made again")
		eq(select(2, X():Draw(event.id)), "secret", "another secret cannot draw")
		book.secret[event.id] = nil
		eq(select(2, X():Draw(event.id)), "secret", "another computer cannot draw")
		book.secret[event.id] = real
		truthy(X():Draw(event.id))
	end)

	it("needs three keys, and says who is left out", function()
		local event = open()
		join(event.id, BOB, key(1))
		join(event.id, EVE, key(2))
		join(event.id, CAR, nil)   -- its key never arrived
		pastJoin(event)
		local preview = must(X():DrawPreview(event.id))
		eq(preview.count, 2)
		eq(preview.missing[1], "Car")
		eq(select(2, X():Draw(event.id)), "few")
	end)

	it("takes records only from who may write them, after what they need (SANTA-01, SANTA-02)", function()
		Mock.Advance(10)
		local n = now()
		local id = ("S:%s:%d"):format(OFF, n)
		local ev = { id = id, author = OFF, rev = 1, time = n, title = "Gifts", note = "", join = dayOf(n + DAY),
			gift = dayOf(n + 5 * DAY), created = n, state = "open", cs = ("a"):rep(32) }
		local function copy(t, extra)
			local o = {}
			for k, v in pairs(t) do o[k] = v end
			for k, v in pairs(extra or {}) do o[k] = v end
			return o
		end
		refused(copy(ev, { id = ("S:%s:%d"):format(BOB, n), author = BOB }), BOB, "authority")
		refused(copy(ev, { author = EVE }), OFF, "owner")   -- the id names its organizer
		-- a join before its event waits; the event brings it in
		local j = { id = ("J:%d:%s"):format(n, BOB), author = BOB, rev = 1, time = n, at = n, state = "in" }
		refused(j, BOB, "wait")
		taken(ev)
		truthy(S():Get("santa", j.id), "the join that waited")
		refused({ id = ("J:%d:%s"):format(n, EVE), author = EVE, rev = 1, time = n, at = n, state = "in" }, BOB, "relay")
		-- a draw: only the organizer, only after the last day, before its pairs
		local d = { id = "D:" .. n, author = OFF, rev = 1, time = n + 3600, k = 3, at = n + 3600 }
		refused(d, OFF, "owner")
		refused(copy(d, { author = BOB }), BOB, "authority")
		local p = { id = ("P:%d:%s"):format(n, ("1"):rep(16)), author = OFF, rev = 1, time = n + 2 * DAY, c = ("b"):rep(48) }
		Mock.Advance(2 * DAY, 60)
		refused(p, OFF, "wait")
		taken(copy(d, { time = n + 2 * DAY, at = n + 2 * DAY }))
		truthy(S():Get("santa", p.id), "the pair that waited")
		-- an event keeps its dates and its commitment; cancelled stays cancelled
		refused(copy(ev, { rev = 2, time = n + 10, cs = ("b"):rep(32) }), OFF, "locked")
		taken(copy(ev, { rev = 2, time = n + 10, state = "cancelled" }))
		refused(copy(ev, { rev = 3, time = n + 20, state = "open" }), OFF, "locked")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("joining and the keys (SANTA-03, SANTA-04)", function()
	before_boot(setup(3))

	local function event(n)
		local id = ("S:%s:%d"):format(OFF, n)
		taken({ id = id, author = OFF, rev = 1, time = n, title = "Gifts", note = "", join = dayOf(n + DAY),
			gift = dayOf(n + 5 * DAY), created = n, state = "open", cs = ("c"):rep(32) })
		return id
	end

	it("sends the key only to the organizer, by whisper, until it answers", function()
		watch()
		local n = now()
		local id = event(n)
		local rec = must(X():Join(id, "Books"))
		eq(rec.wish, "Books")
		local book = X().Book()
		eq(#book.keys[id], 64)
		local keys = {}
		for _, s in ipairs(sent) do if s.msg.t == "SANTA" then keys[#keys + 1] = s end end
		eq(#keys, 1)
		eq(keys[1].dist, "WHISPER")
		eq(keys[1].opts.target, "Officer")
		eq(keys[1].msg.x, book.keys[id])
		-- the key is in no record: the join carries only the wish
		for field in pairs(S():Get("santa", rec.id)) do falsy(field == "x" or field == "key") end
		eq(X():Event().keyState, "waiting")
		eq(X():Flush(), 0, "not again before RETRY")
		Mock.Advance(X().RETRY + 61, 60)
		truthy(#sent > #keys)
		eq(X():Receive({ t = "SANTA", k = "ok", e = id, g = ME }, "Bob", "WHISPER"), false, "only the organizer answers")
		eq(X():Receive({ t = "SANTA", k = "ok", e = id, g = ME }, "Officer", "GUILD"), false)
		truthy(X():Receive({ t = "SANTA", k = "ok", e = id, g = ME }, "Officer", "WHISPER"))
		eq(X():Event().keyState, "received")
		local before = #sent
		Mock.Advance(X().RETRY + 61, 60)
		eq(#sent, before, "answered: no more tries")
		-- a member's client takes no key: it is not the organizer
		eq(select(2, X():Receive({ t = "SANTA", k = "key", e = id, g = BOB, x = key(1) }, "Bob", "WHISPER")), "event")
	end)

	it("lets one character of an account join, leave before the last day, and never after", function()
		local n = now()
		local id = event(n)
		-- another character of this account joined first
		local real = A().Accounts.AccountKey
		A().Accounts.AccountKey = function(self, guid) if guid == BOB or guid == ME then return BOB end return guid end
		taken({ id = ("J:%d:%s"):format(n, BOB), author = BOB, rev = 1, time = n, at = n, state = "in" })
		local row = X():Event()
		truthy(row.alt)
		falsy(row.canJoin)
		eq(select(2, X():Join(id)), "alt")
		A().Accounts.AccountKey = real
		must(X():Join(id, ""))
		truthy(X():Event().canLeave)
		must(X():Leave(id))
		isNil(X().Book().keys[id], "the key goes with the leave")
		must(X():Join(id, "Again"))
		Mock.Advance(2 * DAY, 60)
		eq(select(2, X():Leave(id)), "closed")
		eq(select(2, X():Join(id)), "closed")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("events (SANTA-05, SANTA-06)", function()
	before_boot(setup(1))

	it("are one at a time, made by officers, and after a drawn one is cancelled its organizer waits 30 days", function()
		local event = open()
		eq(select(2, X():NewEvent({ title = "Two", join = dayOf(now() + DAY), gift = dayOf(now() + 3 * DAY) })), "busy")
		for i, guid in ipairs({ BOB, EVE, CAR }) do join(event.id, guid, key(i)) end
		pastJoin(event)
		must(X():Draw(event.id))
		must(X():Cancel(event.id))
		eq(X():Event().state, "cancelled")
		local spec = { title = "Again", join = dayOf(now() + DAY), gift = dayOf(now() + 3 * DAY) }
		eq(select(2, X():NewEvent(spec)), "cooldown")
		Mock.Advance(X().COOLDOWN + DAY, 600)
		spec.join, spec.gift = dayOf(now() + DAY), dayOf(now() + 3 * DAY)
		truthy(X():NewEvent(spec))
	end)

	it("check their dates and texts", function()
		eq(select(2, X():NewEvent({ title = "", join = dayOf(now() + DAY), gift = dayOf(now() + 3 * DAY) })), "title")
		eq(select(2, X():NewEvent({ title = "x", join = dayOf(now()), gift = dayOf(now() + 3 * DAY) })), "join")
		eq(select(2, X():NewEvent({ title = "x", join = dayOf(now() + 31 * DAY), gift = dayOf(now() + 40 * DAY) })), "join")
		eq(select(2, X():NewEvent({ title = "x", join = dayOf(now() + DAY), gift = dayOf(now() + DAY) })), "gift")
		eq(select(2, X():NewEvent({ title = "x", join = dayOf(now() + DAY), gift = dayOf(now() + 32 * DAY) })), "gift")
		local rec = must(X():NewEvent({ title = ("t"):rep(60), note = ("n"):rep(300), join = dayOf(now() + 30 * DAY),
			gift = dayOf(now() + 60 * DAY) }))
		truthy(A().Config.EstimateSize(rec) <= X().SIZES.S)
		local edited = must(X():Edit(rec.id, { title = "Edited", note = "" }))
		eq(edited.join, rec.join)
		eq(edited.cs, rec.cs)
	end)

	it("go 14 days after the day of presents; their records from the id alone", function()
		local event = open()
		local _, n = X().Parse(event.id)
		local function gone(id, t) return X().Expired({ id = id }, t) end
		falsy(X().Expired(event, now()))
		truthy(X().Expired(event, (A().Timeline.DayNumber(event.gift) + 1) * DAY + 14 * DAY))
		falsy(gone("J:" .. n .. ":" .. BOB, n + X().KEEP - 1))
		truthy(gone("J:" .. n .. ":" .. BOB, n + X().KEEP))
		truthy(gone("P:" .. n .. ":" .. ("0"):rep(16), n + X().KEEP))
		truthy(gone("D:" .. n, n + X().KEEP))
	end)

	it("never move gold, items or mail", function()
		local called = {}
		for _, name in ipairs({ "SendMail", "SetSendMailMoney", "InitiateTrade", "SetTradeMoney", "AcceptTrade",
			"PickupPlayerMoney", "DepositGuildBankMoney", "WithdrawGuildBankMoney", "PlaceAuctionBid" }) do
			_G[name] = function() called[#called + 1] = name error(name .. " was called", 0) end
		end
		local event = open()
		for i, guid in ipairs({ BOB, EVE, CAR }) do join(event.id, guid, key(i)) end
		pastJoin(event)
		must(X():Draw(event.id))
		eq(#called, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page, the notices and the rest", function()
	before_boot(setup(1))

	it("opens with /accord santa, makes an event and draws with Confirm", function()
		Mock.Slash("/accord santa")
		truthy(V().frame:IsVisible())
		truthy(V().frame.new:IsShown())
		truthy(V():OpenNew())
		V().dialog.titleBox:SetText("Gifts")
		V().dialog.join:SetText(A().Orders.DayText(dayOf(now() + DAY)))
		V().dialog.gift:SetText(A().Orders.DayText(dayOf(now() + 9 * DAY)))
		local rec = must(V():Save())
		for i, guid in ipairs({ BOB, EVE, CAR }) do join(rec.id, guid, key(i)) end
		truthy(V().frame.card.join:IsShown())
		eq(V().frame.card.join.kind, "filled")
		truthy(V():Join("A good book"))
		pastJoin(rec)
		V():Redraw()
		truthy(V().frame.card.draw:IsShown())
		eq(V():Press("draw"), "armed")
		contains(V().frame.card.main:GetText(), "cannot be repeated")
		truthy(V():Press("draw"))
		falsy(V().frame.card.draw:IsShown(), "no Draw again")
		-- the organizer joined too: it reads its own recipient and nothing else
		local row = X():Event()
		truthy(row.recipient)
		contains(V().frame.card.main:GetText(), "You give a present to " .. row.recipient.name)
		truthy(V():Mark(true))
		truthy(X():Event().marked)
		eq(#Mock.errors, 0)
	end)

	it("tells a member about a new event and about the draw, without the name", function()
		Mock.Advance(A().Notify.LOGIN_MAX + 5)
		local n = now()
		local id = ("S:%s:%d"):format(OFF, n)
		taken({ id = id, author = OFF, rev = 1, time = n, title = "Gifts", note = "", join = dayOf(n + DAY),
			gift = dayOf(n + 5 * DAY), created = n, state = "open", cs = ("c"):rep(32) })
		Mock.Advance(A().Notify.NOTICE_WAIT + 3)
		contains(printed(), "Secret Santa: Gifts. Join on the page.")
		eq(X():Notices(), 0, "once")
	end)

	it("says what it shares and counts in the debug lines without names, wishes or keys", function()
		local event = open()
		join(event.id, BOB, key(1), "Zzsecretwish")
		local found = {}
		for _, s in ipairs(A().ShareModel.Describe()) do found[s.id] = true end
		truthy(found.santa)
		local report = A().Diagnostics.Report()
		contains(report, "Secret Santa: on;")
		falsy(report:find("Zzsecretwish", 1, true))
		falsy(report:find(key(1), 1, true))
		falsy(report:find(X().Book().secret[event.id], 1, true))
	end)

	it("keeps the keys in the backup, in format 3, and adds back only what is missing", function()
		local event = open()
		must(X():Join(event.id, ""))
		local content = must(A().Backup:Content())
		eq(content.v, 3)
		local entry = content.guilds[A().GuildKey:Current()].community
		eq(entry.santa[event.id], X().Book().keys[event.id])
		isNil(entry.secret, "the organizer's secret is never in the backup")
		-- the content of a clean account, with the community data of this guild
		local back = { v = 3, made = now(), account = { token = A().Config:Token(),
			chars = { [GetNormalizedRealmName()] = { [ME] = { name = "Testchar", level = 60, seen = now() } } }, mains = {},
			settings = {} }, guilds = { [A().GuildKey:Current()] = { community = entry } } }
		isNil(A().Backup.Invalid(back))
		back.v = 2
		eq(A().Backup.Invalid(back), "records", "community data needs format 3")
		back.v = 3
		entry.santa[event.id] = "not a key"
		eq(A().Backup.Invalid(back), "records")
		local mine = X().Book().keys[event.id]
		entry.santa[event.id] = mine
		X().Book().keys[event.id] = nil
		local summary = must(A().Backup:Apply(back))
		eq(summary.community, 1)
		eq(X().Book().keys[event.id], mine)
	end)

	it("has a drawn event in the demo whose pair the player opens", function()
		truthy(A().Demo:Enter())
		local row = must(X():Event())
		truthy(row.drawn)
		truthy(row.recipient)
		eq(select(2, X():NewEvent({ title = "x" })), "demo")
		V():Open()
		eq(#Mock.errors, 0)
		A().Demo:Exit()
		eq(S():Count("santa"), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("switched off", function()
	before_boot(setup(1, { community = true }))

	it("by the guild or the player, it takes and shows nothing", function()
		eq(A().Community:SetMe("santa", false), false)
		A().Community.Book().me.santa = false
		truthy(X().Enabled(), "a switch saved off by an earlier version is ignored (ADR 0031)")
		truthy(A().Community:SetGuild("santa", false))
		falsy(X().Enabled())
		falsy(S().IsActive("santa"))
		local n = now()
		refused({ id = ("S:%s:%d"):format(OFF, n), author = OFF, rev = 1, time = n, title = "Gifts", note = "",
			join = dayOf(n + DAY), gift = dayOf(n + 5 * DAY), created = n, state = "open", cs = ("c"):rep(32) }, OFF, "set")
		eq(select(2, X():Receive({ t = "SANTA", k = "ok", e = "S:" .. OFF .. ":1" }, "Officer", "WHISPER")), "off")
		falsy(A().Shell.Visible(A().Shell.views.santa))
		eq(A().Sync:EncodeSummary(nil, "ss"), "")
		eq(#Mock.errors, 0)
	end)
end)

describe("with the switch community off", function()
	before_boot(setup(1, { community = false }))

	it("there is nothing of it", function()
		falsy(X().Enabled())
		falsy(S().IsActive("santa"))
		eq(select(2, X():NewEvent({ title = "x" })), "off")
		falsy(A().Shell.Visible(A().Shell.views.santa))
		Mock.Slash("/accord santa")
		falsy(A().Diagnostics.Report():find("Secret Santa:", 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator (SPEC-19 §10.3): an officer, five members who join, one who does not, one client without the switch.
describe("the Secret Santa between clients", function()
	it("gives each giver its own recipient and nobody anything more, with the keys only to the organizer", function()
		local N = 7
		local sim = Sim.new{ clients = N, officers = { 1 }, latency = { 0.05, 0.3 }, seed = 159, accounts = true,
			setup = function(M, i) M.features = { community = i ~= N } end }
		local wire = {}
		for i = 1, N do
			local c = sim:client(i)
			local tr = c:addon().Transport
			local original = tr.wire
			tr.wire = function(prio, text, dist, target, done)
				wire[#wire + 1] = { from = i, dist = dist, target = target, msg = c:addon().Codec:Decode(text), text = text }
				return original(prio, text, dist, target, done)
			end
		end
		sim:advance(60)
		local boss = sim:client(1):addon()
		local t = boss.Compat.ServerTime()
		local event = must(boss.Santa:NewEvent({ title = "Winter", join = boss.Timeline.DayOf(t + 86400),
			gift = boss.Timeline.DayOf(t + 9 * 86400) }))
		sim:advance(60)
		for i = 2, 5 do eq(sim:client(i):addon().Santa:Event().id, event.id, "client " .. i) end
		must(boss.Santa:Join(event.id, "Boss wish"))
		for i = 2, 5 do must(sim:client(i):addon().Santa:Join(event.id, "Wish " .. i), "join " .. i) end
		sim:advance(120)
		local got = 0
		for _ in pairs(boss.Santa.Book().got[event.id]) do got = got + 1 end
		eq(got, 5, "the organizer has five keys")
		for i = 2, 5 do eq(sim:client(i):addon().Santa:Event().keyState, "received", "client " .. i) end
		sim:setStep(60)
		local closes = (boss.Timeline.DayNumber(event.join) + 1) * 86400
		sim:advance(closes - boss.Compat.ServerTime() + 120)
		sim:setStep(0.1)
		sim:advance(5)
		local draw = must(boss.Santa:Draw(event.id))
		eq(draw.k, 5)
		sim:advance(300)
		-- every participant reads one recipient, its own; together they make the whole circle
		local seen, givers = {}, {}
		for i = 1, 5 do
			local ad = sim:client(i):addon()
			local row = must(ad.Santa:Event(), "client " .. i)
			local r = must(row.recipient, "client " .. i .. " reads its recipient")
			truthy(r.guid ~= ad.Compat.Player.GUID(), "nobody to itself")
			isNil(seen[r.guid], "two givers for one recipient")
			seen[r.guid] = true
			givers[i] = r.guid
			-- with all it holds, a client opens exactly one pair
			local _, n = ad.Santa.Parse(event.id)
			local opened = 0
			for id, rec in pairs(ad.Store:Records("santa")) do
				if id:find("^P:" .. n .. ":") then
					for _, x in pairs(ad.Santa.Book().keys) do
						if ad.Santa.Open(x, event.id, rec.c) then opened = opened + 1 end
					end
				end
			end
			eq(opened, 1, "client " .. i .. " opens only its own pair")
		end
		-- the one that did not join holds every record and opens none
		local outsider = sim:client(6):addon()
		truthy(outsider.Santa:Event().drawn)
		isNil(outsider.Santa:Event().recipient)
		eq(next(outsider.Santa.Book().keys), nil)
		-- the organizer kept no way to draw again
		eq(next(boss.Santa.Book().secret), nil)
		isNil(boss.Santa.Book().got[event.id])
		eq(select(2, boss.Santa:Draw(event.id)), "drawn")
		-- on the wire: the keys only by whisper to the organizer; no key in any record or GUILD message
		local keys = {}
		for i = 1, 5 do keys[sim:client(i):addon().Santa.Book().keys[event.id]] = i end
		local keyMessages = 0
		for _, w in ipairs(wire) do
			truthy(type(w.msg) == "table")
			if w.msg.t == "SANTA" and w.msg.k == "key" then
				keyMessages = keyMessages + 1
				eq(w.dist, "WHISPER")
				eq(w.target, sim:client(1).name, "a key goes to the organizer alone")
			else
				for x in pairs(keys) do falsy(holds(w.msg, x), "a key in a message of client " .. w.from) end
			end
		end
		eq(keyMessages, 4)
		eq(sim:client(N):addon().Store:Count("santa"), 0, "without the switch")
		for i = 1, N do eq(sim:client(i):addon().Sync.state.stats.refused, 0, "client " .. i) end
	end)
end)
