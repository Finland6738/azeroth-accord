-- Sync v2, protocol and trust (M25.5; SPEC-28 §4 SYN-11…SYN-19, §6 SYN-30…SYN-34, §9 SYN-60…SYN-64, §14): vouched
-- manifest rows, the holding area of carried records, the prefix of protocol 1 heard header-only, the signal to v1
-- clients, the copy at the first v2 start and /accord sync reset. One client in the harness; the last group runs the
-- simulator.
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function M() return AzerothAccord.Manifest end
local function V() return AzerothAccord.Vouch end
local function Tr() return AzerothAccord.Transport end
local function Sy() return AzerothAccord.Sync end
local function Ex() return AzerothAccord.Executor end
local function Codec() return AzerothAccord.Codec end
local function Up() return AzerothAccord.Upgrade end

local ME = "Player-1-0000A001"
local BOB, BOBALT, ANN, MAL = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000A2A", "Player-1-00000BAD"
local OFF, OFF2 = "Player-1-000000FF", "Player-1-000000FE"

-- the player is a member (rank 3) unless `myRank` says otherwise; `offRank` demotes the first officer
local function guild(myRank, offRank)
	Mock.guild.Set{ name = "Accord", myRank = myRank or 3, members = {
		{ name = "Bob", rank = 3, guid = BOB }, { name = "Bobalt", rank = 4, guid = BOBALT }, { name = "Ann", rank = 3, guid = ANN },
		{ name = "Mallory", rank = 3, guid = MAL }, { name = "Officer", rank = offRank or 1, guid = OFF },
		{ name = "Second", rank = 1, guid = OFF2 },
	} }
end

-- The text of a message as a peer's client sends it, and its arrival; the executor's work is done before returning.
local function text(t, fields) return assert(Codec():Encode(t, fields)) end
local function arrive(t, fields, sender, dist)
	local ok, why = Tr():OnReceive(text(t, fields), dist or "WHISPER", sender)
	Ex():Flush()
	return ok, why
end

local T0 = 1767225600
local function contact(author, tag, rev, t)
	return { id = author, author = author, rev = rev or 1, time = t or (GetServerTime() - 600), battleTag = tag or "Tag#1" }
end
local function recipe(author, skill, rev, t)
	return { id = author .. ":" .. skill, author = author, char = author, skillLine = skill, rev = rev or 1,
		time = t or (GetServerTime() - 3600), rank = 300, maxRank = 300, name = "Skill" .. skill, ids = { 2329, 2330 } }
end

-- The manifest row of `author` in `set` holding exactly `recs`, as its voucher's client computes it.
local function rowOf(set, author, recs)
	local leaves, t = {}, 0
	for i, r in ipairs(recs) do
		leaves[i] = M().Leaf(set, r)
		if r.time > t then t = r.time end
	end
	return { a = author, s = set, n = #recs, t = t, f = M().Combine(set, author, leaves) }
end

-- `name` (a roster member) sends rows; `name` carries records of `set`.
local function vouch(name, rows) return arrive("MANIFEST", { r = rows }, name, "WHISPER") end
local function carry(name, set, recs) return arrive("REC", { s = set, r = recs }, name, "WHISPER") end

local function bobAccount()
	local function acct(guid, chars)
		local list = {}
		for i, g in ipairs(chars) do list[i] = { guid = g } end
		return { id = guid, author = guid, rev = 1, time = GetServerTime() - 900, token = "T" .. guid:sub(-3), chars = list }
	end
	truthy(S():Accept("accounts", acct(BOB, { BOB, BOBALT }), { sender = "Bob" }))
	truthy(S():Accept("accounts", acct(BOBALT, { BOBALT, BOB }), { sender = "Bobalt" }))
end

-- What the player's client sent, decoded: a list of { t, dist, target, msg }.
local function sent()
	local out = {}
	for _, e in ipairs(Mock.chat.SentWithPrefix(Codec().PREFIX)) do
		local msg = Codec():Decode(e.message)
		if msg then out[#out + 1] = { t = msg.t, dist = e.chatType, target = e.target, msg = msg } end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("who vouches (SYN-11, SYN-16)", function()
	before_boot(function() guild() end)

	it("the author's own records are accepted first hand", function()
		local rec = contact(BOB, "Bob#1")
		carry("Bob", "contacts", { rec })
		eq(S():Get("contacts", BOB).battleTag, "Bob#1")
		eq(V():Waiting(), 0, "nothing waits: the author vouches by sending")
	end)

	it("a member's carried records that give the author's vouched row are accepted", function()
		local rec = contact(BOB, "Bob#1")
		vouch("Bob", { rowOf("contacts", BOB, { rec }) })
		carry("Ann", "contacts", { rec })
		eq(S():Get("contacts", BOB).battleTag, "Bob#1")
		eq(V():Stats().carried, 1)
		eq(V():Waiting(), 0)
	end)

	it("the records may come first and the row after, within the time limit", function()
		local rec = contact(BOB, "Bob#2")
		carry("Ann", "contacts", { rec })
		isNil(S():Get("contacts", BOB), "no voucher yet: nothing written")
		eq(V():Waiting(), 1)
		Mock.Advance(300)
		vouch("Officer", { rowOf("contacts", BOB, { rec }) })
		eq(S():Get("contacts", BOB).battleTag, "Bob#2", "an officer vouches, a member carries: accepted")
	end)

	it("an alt of the author vouches like the author", function()
		bobAccount()
		local rec = contact(BOB, "Bob#3")
		vouch("Bobalt", { rowOf("contacts", BOB, { rec }) })
		carry("Ann", "contacts", { rec })
		eq(S():Get("contacts", BOB).battleTag, "Bob#3")
	end)

	it("a row forwarded by a member who is not its voucher is only a hint", function()
		local rec = contact(BOB, "Bob#4")
		vouch("Ann", { rowOf("contacts", BOB, { rec }) })
		isNil(V():Valid(BOB, "contacts"), "not vouched")
		eq(#V():Hints(BOB, "contacts"), 1, "where to ask, nothing more")
		eq(V():Hints(BOB, "contacts")[1].name, "Ann")
		carry("Ann", "contacts", { rec })
		isNil(S():Get("contacts", BOB))
	end)

	it("a member who invents a content and its fingerprint gets nothing accepted", function()
		local fake = contact(BOB, "Evil#666")
		vouch("Mallory", { rowOf("contacts", BOB, { fake }) })
		carry("Mallory", "contacts", { fake })
		isNil(S():Get("contacts", BOB))
		Mock.Advance(V().HOLD_TTL + 1)
		eq(V():Waiting(), 0)
		-- the new engine holds nothing back to wait for a row: what a carrier signs in another's name is never shown
		if not Mock.engine then eq(S().stats.reasons.timeout, 1, "no vouched row: dropped and counted as timeout") end
		isNil(S():Get("contacts", BOB))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the holding area (SYN-12, SYN-19)", function()
	before_boot(function() guild() end)

	it("changed records are dropped after the time limit, nothing written, never counted against the carrier", function()
		local real = contact(BOB, "Bob#1")
		vouch("Bob", { rowOf("contacts", BOB, { real }) })
		local changed = contact(BOB, "Evil#666")
		carry("Mallory", "contacts", { changed })
		isNil(S():Get("contacts", BOB))
		eq(V():Waiting(), 1)
		eq(V():Stats().mismatches, 1)
		local refusedBefore = Sy().state.stats.refused
		Mock.Advance(V().HOLD_TTL + 1)
		eq(V():Waiting(), 0)
		isNil(S():Get("contacts", BOB), "a forged record is refused: never written")
		eq(S().stats.reasons.fingerprint, 1)
		eq(Sy().state.stats.refused, refusedBefore, "a mismatch proves no forgery: not against the carrier (#666)")
	end)

	-- #666: the row as after the write comes from this client's own copy too; an honest carrier of part of a row, or a
	-- listener whose copy is behind, gives a mismatch that is not the carrier's fault
	it("an honest partial carry is dropped as fingerprint, never against the carrier", function()
		local a, b = recipe(BOB, 171), recipe(BOB, 197)
		vouch("Bob", { rowOf("recipes", BOB, { a, b }) })
		local refusedBefore = Sy().state.stats.refused
		carry("Ann", "recipes", { a })   -- Ann holds only `a`: honest, and this client lacks `b`
		eq(V():Stats().mismatches, 1)
		Mock.Advance(V().HOLD_TTL + 1)
		eq(V():Waiting(), 0)
		isNil(S():Get("recipes", BOB .. ":171"), "not vouched as a whole: not written")
		eq(S().stats.reasons.fingerprint, 1)
		eq(Sy().state.stats.refused, refusedBefore, "not counted against Ann")
		falsy(Tr():IsQuarantined("Ann"))
	end)

	it("a carrier of 60 records of a row of 61 is never quarantined, by WHISPER or overheard on GUILD", function()
		local full, part = {}, {}
		for i = 1, 61 do full[i] = recipe(BOB, 2000 + i) end
		for i = 1, 60 do part[i] = full[i] end
		vouch("Bob", { rowOf("recipes", BOB, full) })
		local refusedBefore = Sy().state.stats.refused
		carry("Ann", "recipes", part)
		Mock.Advance(V().HOLD_TTL + 1)
		eq(S().stats.reasons.fingerprint, 60)
		arrive("REC", { s = "recipes", r = part }, "Ann", "GUILD")   -- a REQ answer on GUILD, heard by a stale listener
		Mock.Advance(V().HOLD_TTL + 1)
		eq(S().stats.reasons.fingerprint, 120)
		eq(Sy().state.stats.refused, refusedBefore, "never against Ann")
		falsy(Tr():IsQuarantined("Ann"), "Ann's messages still arrive")
		carry("Ann", "contacts", { contact(ANN, "Ann#1") })
		eq(S():Get("contacts", ANN).battleTag, "Ann#1", "her own records are still accepted")
		-- the whole row from the same honest carrier is accepted when it comes
		carry("Ann", "recipes", full)
		notNil(S():Get("recipes", BOB .. ":2061"))
		notNil(S():Get("recipes", BOB .. ":2001"))
	end)

	it("a record older than the one held changes nothing and is not counted", function()
		local new = contact(BOB, "Bob#2", 2)
		carry("Bob", "contacts", { new })
		vouch("Bob", { rowOf("contacts", BOB, { new }) })
		carry("Ann", "contacts", { contact(BOB, "Bob#1", 1) })
		Ex():Flush()
		eq(S():Get("contacts", BOB).battleTag, "Bob#2")
		eq(V():Waiting(), 0, "nothing it holds is newer: it goes quietly")
		eq(V():Stats().unchanged, 1)
		eq(S().stats.rejected, 0)
	end)

	it("checks the row as it would be after the write: the records held count", function()
		local a, b = recipe(BOB, 171), recipe(BOB, 197)
		carry("Bob", "recipes", { a })   -- the author's own: first hand
		local b2 = recipe(BOB, 197, 2)
		vouch("Bob", { rowOf("recipes", BOB, { a, b2 }) })
		carry("Ann", "recipes", { b2 })   -- only the missing one is carried
		notNil(S():Get("recipes", BOB .. ":197"))
		eq(S():Get("recipes", BOB .. ":197").rev, 2)
		eq(S():Get("recipes", BOB .. ":171").rev, a.rev, "the one held was not sent again")
		isNil(b.id == nil and b or nil)
	end)

	it("a record split from its row in two messages waits for the second", function()
		local a, b = recipe(BOB, 171), recipe(BOB, 197)
		vouch("Bob", { rowOf("recipes", BOB, { a, b }) })
		carry("Ann", "recipes", { a })
		isNil(S():Get("recipes", BOB .. ":171"), "one of two: not yet")
		carry("Ann", "recipes", { b })
		notNil(S():Get("recipes", BOB .. ":171"))
		notNil(S():Get("recipes", BOB .. ":197"))
	end)

	it("the same carried record twice waits once", function()
		local rec = contact(BOB, "Bob#1")
		carry("Ann", "contacts", { rec })
		carry("Ann", "contacts", { rec })
		carry("Mallory", "contacts", { rec })
		eq(V():Waiting(), 1)
	end)

	it("an officers-only set and a first-hand-only set are never carried (SYN-14)", function()
		local listing = { id = BOB .. ":1", author = BOB, rev = 1, time = GetServerTime() - 60 }
		falsy(S().Carriable("groups", listing), "the group finder travels first hand only")
		eq(select(2, S():Check("groups", listing, { sender = "Ann", carry = function() end })), "relay")
		local day = { id = "20260101", author = OFF, rev = 1, time = GetServerTime() - 60 }
		falsy(S().Carriable("timeline", day), "an officer tool has no rows")
		carry("Ann", "groups", { listing })
		eq(V():Waiting(), 0)
	end)

	it("a record of somebody outside the roster is refused, never held", function()
		carry("Stranger", "contacts", { contact(BOB, "Bob#1") })
		eq(V():Waiting(), 0)
		isNil(S():Get("contacts", BOB))
	end)

	it("has a size limit per carrier", function()
		V().HOLD_PER_SENDER = 2
		local list = {}
		for i = 1, 4 do list[i] = recipe(BOB, 100 + i) end
		carry("Ann", "recipes", list)
		eq(V():Waiting(), 2)
		eq(V():Stats().full, 2)
		V().HOLD_PER_SENDER = 500
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("rows: no step back, conflicts, lapses (SYN-16…SYN-18)", function()
	before_boot(function() guild() end)

	it("an older vouched row never replaces a newer one", function()
		local old, new = contact(BOB, "Bob#1", 1, GetServerTime() - 900), contact(BOB, "Bob#2", 2, GetServerTime() - 60)
		vouch("Bob", { rowOf("contacts", BOB, { new }) })
		vouch("Bob", { rowOf("contacts", BOB, { old }) })
		eq(V():Valid(BOB, "contacts").t, new.time)
		eq(V():Stats().older, 1)
		carry("Ann", "contacts", { old })
		isNil(S():Get("contacts", BOB), "the older content is not what the valid row says")
	end)

	it("the author's row wins over an officer's for the same time", function()
		local t = GetServerTime() - 60
		local mine, theirs = contact(BOB, "Bob#1", 2, t), contact(BOB, "Other#1", 2, t)
		vouch("Officer", { rowOf("contacts", BOB, { theirs }) })
		vouch("Bob", { rowOf("contacts", BOB, { mine }) })
		eq(V():Valid(BOB, "contacts").role, "author")
		carry("Ann", "contacts", { theirs })
		isNil(S():Get("contacts", BOB))
		carry("Ann", "contacts", { mine })
		eq(S():Get("contacts", BOB).battleTag, "Bob#1")
	end)

	it("two officers who differ for the same time: nothing accepted, the author's account is asked", function()
		local t = GetServerTime() - 60
		local one, two = contact(BOB, "One#1", 2, t), contact(BOB, "Two#1", 2, t)
		vouch("Officer", { rowOf("contacts", BOB, { one }) })
		vouch("Second", { rowOf("contacts", BOB, { two }) })
		local row, why = V():Valid(BOB, "contacts")
		isNil(row); eq(why, "conflict")
		carry("Ann", "contacts", { one })
		carry("Ann", "contacts", { two })
		isNil(S():Get("contacts", BOB))
		-- the author comes online: it is asked (a question by WHISPER), and its row decides
		Mock.chat.sent = {}
		arrive("MANIFEST", { r = {} }, "Bob", "GUILD")   -- heard: it is present
		V().state.asked = {}
		truthy(V():Ask(BOB, "contacts", true))
		Mock.Advance(6)   -- ChatThrottleLib holds the first seconds after start-up
		local q
		for _, e in ipairs(sent()) do if e.t == "MANIFEST" and e.msg.q then q = e end end
		notNil(q); eq(q.target, "Bob")
		vouch("Bob", { rowOf("contacts", BOB, { two }) })
		eq(S():Get("contacts", BOB).battleTag, "Two#1")
	end)

	it("an officer's row lapses when the officer is demoted; what it wrote stays", function()
		local a, b = contact(BOB, "Bob#1", 1, GetServerTime() - 900), contact(ANN, "Ann#1", 1, GetServerTime() - 800)
		vouch("Officer", { rowOf("contacts", BOB, { a }), rowOf("contacts", ANN, { b }) })
		carry("Mallory", "contacts", { a })
		eq(S():Get("contacts", BOB).battleTag, "Bob#1", "written while the row was valid")
		guild(3, 3)   -- the officer is a member now
		S():IndexRoster()
		carry("Mallory", "contacts", { b })
		isNil(S():Get("contacts", ANN), "its row lapsed: the waiting record is not accepted")
		eq(V():Stats().lapsed, 1)
		eq(S():Get("contacts", BOB).battleTag, "Bob#1", "the record written before stays")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("questions and announcements (SYN-30, SYN-40)", function()
	before_boot(function() guild() end)

	it("asks a voucher for the row of carried records, at most once a minute", function()
		arrive("MANIFEST", { r = {} }, "Officer", "GUILD")   -- an officer is heard
		Mock.chat.sent = {}
		carry("Ann", "contacts", { contact(BOB, "Bob#1") })
		carry("Ann", "contacts", { contact(BOB, "Bob#1", 2) })
		Mock.Advance(6)
		local qs = {}
		for _, e in ipairs(sent()) do if e.t == "MANIFEST" then qs[#qs + 1] = e end end
		eq(#qs, 1)
		eq(qs[1].target, "Officer")
		deepEq(qs[1].msg.q, { { a = BOB, s = "contacts" } })
	end)

	it("an officer answers a question with the rows of its manifest; a member does not", function()
		local rec = contact(BOB, "Bob#1")
		S():Records("contacts")[BOB] = rec
		M().AUTO = true
		M():Start()
		Ex():Flush()
		Mock.chat.sent = {}
		arrive("MANIFEST", { q = { { a = BOB, s = "contacts" } } }, "Ann", "WHISPER")
		Mock.Advance(6)
		eq(#sent(), 0, "a member vouches only for its own account")
	end)

	it("announces its own rows on GUILD after a local write", function()
		M().AUTO = true
		M():Start()
		Ex():Flush()
		Mock.chat.sent = {}
		V().startedAt = -10000   -- long after the login (ANNOUNCE_AFTER_LOGIN)
		truthy(S():Put("contacts", ME, { battleTag = "Me#1" }))
		for _ = 1, 20 do Mock.Advance(1) Ex():Flush() end
		local rows
		for _, e in ipairs(sent()) do if e.t == "MANIFEST" and e.dist == "GUILD" then rows = e.msg.r end end
		notNil(rows, "the row announced (SYN-30)")
		eq(rows[1].a, ME); eq(rows[1].s, "contacts"); eq(rows[1].n, 1)
		eq(rows[1].f, M():Row(ME, "contacts").f)
	end)

	-- #672: after 30 looks 2 s apart the marks were cleared; in an instance the manifest does not run at all
	it("keeps the rows it cannot announce yet and announces them later", function()
		M().AUTO = true
		M():Start()
		Ex():Flush()
		V().startedAt = -10000
		Mock.world.inInstance, Mock.world.instanceType = true, "raid"
		Sy():UpdatePause()
		Mock.chat.sent = {}
		local function announced()
			local rows
			for _, e in ipairs(sent()) do if e.t == "MANIFEST" and e.dist == "GUILD" then rows = e.msg.r end end
			return rows
		end
		truthy(S():Put("contacts", ME, { battleTag = "Me#1" }))
		for _ = 1, 150 do Mock.Advance(1) end   -- the manifest waits for the end of the instance
		isNil(M():Row(ME, "contacts"))
		Ex():Flush()   -- even with the row ready, nothing goes while the sync pauses
		for _ = 1, 40 do Mock.Advance(1) end
		isNil(announced())
		-- a /reload or a logout inside the instance does not lose them
		Mock.Reload()
		M().AUTO = true
		V().startedAt = -10000
		M():Start()
		Mock.chat.sent = {}
		Mock.world.inInstance = false
		Sy():UpdatePause()
		for _ = 1, 40 do Mock.Advance(1) Ex():Flush() end
		local rows = announced()
		notNil(rows, "announced once it can be")
		eq(rows[1].s, "contacts")
		-- forgotten once it went out
		Mock.Reload()
		isNil(M():GuildTable().announce)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("work in proportion to what changed (SYN-52, #671)", function()
	before_boot(function() guild() end)

	it("checks carried records against the author's records, not every record of the set", function()
		for i = 1, 40 do
			local r = recipe(ANN, 100 + i)
			S():Records("recipes")[r.id] = r
		end
		M().AUTO = true
		M():Start()
		Ex():Flush()
		local a = recipe(BOB, 171)
		vouch("Bob", { rowOf("recipes", BOB, { a }) })
		local get, others = S().Get, 0
		S().Get = function(self, set, id)
			if type(id) == "string" and id:find(ANN, 1, true) then others = others + 1 end
			return get(self, set, id)
		end
		carry("Mallory", "recipes", { a })
		S().Get = get
		notNil(S():Get("recipes", BOB .. ":171"))
		eq(others, 0, "Ann's records are not read for Bob's row")
	end)

	it("keeps the time of the vouched rows row by row, through a newer one and a lapse", function()
		local key = Sy().KeyOf(Sy().GroupName("contacts", BOB))
		local old, new = contact(BOB, "Bob#1", 1, GetServerTime() - 900), contact(BOB, "Bob#2", 2, GetServerTime() - 60)
		vouch("Bob", { rowOf("contacts", BOB, { old }) })
		vouch("Ann", { rowOf("contacts", ANN, { contact(ANN, "Ann#1") }) })
		eq(V():KeyTime(key), old.time)
		local name, named = Sy().GroupName, 0
		Sy().GroupName = function(...) named = named + 1 return name(...) end
		vouch("Bob", { rowOf("contacts", BOB, { old }) })   -- heard again: nothing to read
		eq(V():KeyTime(key), old.time)
		eq(named, 0)
		vouch("Officer", { rowOf("contacts", BOB, { new }) })
		eq(V():KeyTime(key), new.time)
		eq(named, 1, "only the row that changed")
		Sy().GroupName = name
		guild(3, 3)   -- the officer is a member now: its row lapses when used
		S():IndexRoster()
		V():Valid(BOB, "contacts")
		eq(V():KeyTime(key), old.time)
	end)

	it("lists the rows of one author from an index that follows the rows", function()
		M().AUTO = true
		M():Start()
		Ex():Flush()
		local function sets(author)
			local out = {}
			for s in pairs(M():AuthorRows(author)) do out[#out + 1] = s end
			table.sort(out)
			return table.concat(out, ",")
		end
		eq(sets(BOB), "")
		carry("Bob", "contacts", { contact(BOB, "Bob#1") })
		carry("Bob", "recipes", { recipe(BOB, 171) })
		Ex():Flush()
		eq(sets(BOB), "contacts,recipes")
		eq(sets(ANN), "")
		S():Records("recipes")[BOB .. ":171"] = nil
		M():Touch("recipes", BOB .. ":171")
		Ex():Flush()
		eq(sets(BOB), "contacts")
		truthy(M():Recompute())
		Ex():Flush()
		eq(sets(BOB), "contacts")
	end)
end)

describe("an officer answers questions", function()
	before_boot(function() guild(1) end)

	it("with the rows of its manifest", function()
		local rec = contact(BOB, "Bob#1")
		S():Records("contacts")[BOB] = rec
		M().AUTO = true
		M():Start()
		Ex():Flush()
		Mock.chat.sent = {}
		arrive("MANIFEST", { q = { { a = BOB, s = "contacts" } } }, "Ann", "WHISPER")
		Mock.Advance(6)
		local answer
		for _, e in ipairs(sent()) do if e.t == "MANIFEST" then answer = e end end
		notNil(answer)
		eq(answer.target, "Ann")
		eq(answer.msg.r[1].f, rowOf("contacts", BOB, { rec }).f)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("a hundred carried records (SYN-52)", function()
	before_boot(function() guild() end)

	it("are checked and written in slices under the executor's cap", function()
		local list = {}
		for i = 1, 100 do list[i] = recipe(BOB, 1000 + i) end
		vouch("Bob", { rowOf("recipes", BOB, list) })
		-- a clock where every read costs 0.05 ms (a unit of work: a record, a block of SHA-256): the jobs must yield
		local real, now = debugprofilestop, 1000
		debugprofilestop = function() now = now + 0.05 return now end
		A().Perf.GUARD = false
		Tr():OnReceive(text("REC", { s = "recipes", r = list }), "WHISPER", "Ann")
		local frames = 0
		for _ = 1, 5000 do
			if Ex():Count() == 0 then break end
			Mock.Advance(0.1)
			frames = frames + 1
		end
		debugprofilestop = real
		A().Perf.GUARD = true
		A().Perf.Reset()
		eq(Ex():Count(), 0)
		eq(V():Stats().carried, 100)
		local st = Ex():Stats().byLabel.vouch
		notNil(st)
		truthy(st.steps > 5, "the check is spread over frames: " .. st.steps .. " steps, " .. frames .. " frames")
		truthy(st.worst <= Ex().CAP + 1, ("no step of the check far over the cap: worst %.2f ms"):format(st.worst))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("protocol 1 and the upgrade (SYN-33, SYN-34, SYN-60…SYN-64)", function()
	before_boot(function() guild(1) end)

	it("a message on the prefix of protocol 1 is never decoded nor written; its sender is listed", function()
		local before = Codec().stats.decoded
		local body = C_EncodingUtil.EncodeBase64("\0" .. C_EncodingUtil.SerializeCBOR({ s = "contacts", r = { contact(BOB) } }))
		Mock.chat.Receive(Codec().V1_PREFIX, "1|REC|" .. body, "GUILD", "Bob")
		Ex():Flush()
		isNil(S():Get("contacts", BOB))
		eq(Codec().stats.decoded, before)
		eq(Tr():V1Peers()[1].name, "Bob", "the officer sees who still speaks protocol 1 (the notice is M25.8)")
		-- nothing goes to it
		Sy():RequestSet("recipes", ANN)
		Tr():Send("WHISPER", { t = "REQ", s = "x" }, { target = "Bob" })
		Mock.Advance(2)
		for _, e in ipairs(sent()) do falsy(e.target == "Bob", "a whisper to a v1 client") end
	end)

	it("a v2 message of another version, an unknown type or a wrong shape is dropped on its header and counted", function()
		Mock.chat.Receive(Codec().PREFIX, "3|REC|AAAA", "GUILD", "Bob")
		Mock.chat.Receive(Codec().PREFIX, "2|NOPE|AAAA", "GUILD", "Bob")
		Mock.chat.Receive(Codec().PREFIX, "two|REC|AAAA", "GUILD", "Bob")
		local st = Tr():Stats()
		eq(st.rxNewer, 1); eq(st.rxReasons.type, 1); eq(st.rxReasons.shape, 1)
		eq(#Mock.errors, 0)
	end)

	it("the signal reaches a v1 client as its newer-protocol notice, once per session", function()
		-- this client plays a v1 client: its codec speaks protocol 1 on the old prefix
		local seen = {}
		A().Bus:On("PROTOCOL_NEWER", function(dist) seen[#seen + 1] = dist end)
		Codec().PROTO = 1
		Tr():Receive(Codec().UPGRADE_TEXT, "GUILD", "Bob")
		Tr():Receive(Codec().UPGRADE_TEXT, "GUILD", "Ann")
		Codec().PROTO = 2
		eq(#seen, 1)
		eq(Tr():Stats().rxNewer, 2)
	end)

	it("a v2 client sends the signal after login, then only after a v1 client is heard, at most every 30 minutes", function()
		Up().AUTO = true
		Up():Start()
		Mock.Advance(Up().SIGNAL_DELAY[2] + 2)
		local signals = Mock.chat.SentWithPrefix(Codec().V1_PREFIX)
		eq(#signals, 1)
		eq(signals[1].message, "2|UPGRADE|")
		eq(signals[1].chatType, "GUILD")
		Mock.chat.Receive(Codec().V1_PREFIX, "1|HELLO|AAAA", "GUILD", "Bob")
		Mock.Advance(120)
		eq(#Mock.chat.SentWithPrefix(Codec().V1_PREFIX), 1, "not within 30 minutes")
		Mock.Advance(Up().SIGNAL_EVERY)
		eq(#Mock.chat.SentWithPrefix(Codec().V1_PREFIX), 2, "then once more for the v1 client heard")
		Mock.Advance(Up().SIGNAL_EVERY * 2)
		eq(#Mock.chat.SentWithPrefix(Codec().V1_PREFIX), 2, "nobody new heard: no more")
	end)

	-- M31.4 (SPEC-29 §11.5, step 3): the clients of today's sync never hear the new engine's prefixes, so the new version tells them
	-- on theirs, with a header that they refuse as "newer"; a client of the new version refuses it as "engine" and is told nothing.
	it("the new engine's signal tells a client of today's sync of a newer version, and a client of the new engine nothing", function()
		local seen = {}
		A().Bus:On("PROTOCOL_NEWER", function(dist) seen[#seen + 1] = dist end)
		Mock.chat.Receive(Codec().PREFIX, Codec().ENGINE_TEXT, "GUILD", "Bob")
		eq(#seen, 0, "the new version is told nothing")
		eq(Tr():Stats().rxReasons.engine, 1)
		eq(Tr():Stats().rxNewer, 0)
		local text = Codec().ENGINE_TEXT
		Codec().ENGINE_TEXT = nil   -- a client of v0.30.0 does not know it
		Mock.chat.Receive(Codec().PREFIX, text, "GUILD", "Ann")
		Codec().ENGINE_TEXT = text
		deepEq(seen, { "GUILD" }, "today's client gets the notice of a newer version that it already has")
		eq(#Mock.errors, 0)
	end)

	it("with the new engine on, the signal goes on the prefix of protocol 2 too, and again after a client of today's sync is heard", function()
		local on = true   -- Live.Mode() == "on" (the engine itself is not started: this is today's transport)
		Up().EngineOn = function() return on end
		Up().AUTO = true
		Up():Start()
		Mock.Advance(Up().SIGNAL_DELAY[2] + 2)
		local function engine()
			local n = 0
			for _, e in ipairs(Mock.chat.SentWithPrefix(Codec().PREFIX)) do if e.message == "3|UPGRADE|" then n = n + 1 eq(e.chatType, "GUILD") end end
			return n
		end
		eq(engine(), 1)
		eq(#Mock.chat.SentWithPrefix(Codec().V1_PREFIX), 1, "the clients of protocol 1 still get theirs")
		arrive("HELLO", { s = "" }, "Ann", "GUILD")   -- Ann runs today's sync
		Mock.Advance(120)
		eq(engine(), 1, "not within 30 minutes")
		Mock.Advance(Up().SIGNAL_EVERY)
		eq(engine(), 2, "then once more for the client of today's sync")
		on = false
		Mock.Advance(Up().SIGNAL_EVERY * 2)
		arrive("HELLO", { s = "" }, "Ann", "GUILD")
		Mock.Advance(Up().SIGNAL_EVERY * 2)
		eq(engine(), 2, "with the engine off, no signal of the engine")
	end)

	it("makes a copy at the first v2 start before anything changes; never again for the same protocol", function()
		carry("Bob", "contacts", { contact(BOB) })
		local db = A().Config.db.account
		db.token = "AAAAAAAAAAAAAAAAAAAAAA=="
		db.syncBackup = nil
		local storeBefore = S():Records("contacts")[BOB]
		Up().AUTO = true
		eq(Up():FirstStart(), "done")
		local copy = Up():Copy()
		notNil(copy.text); eq(copy.proto, 2)
		truthy(copy.text:find("^AZACCORD"), "the personal backup of M7.5")
		eq(S():Records("contacts")[BOB], storeBefore, "the store is not touched")
		eq(Up():FirstStart(), "already")
		db.syncBackup = { proto = 1 }
		eq(Up():FirstStart(), "done", "a later protocol makes its own copy")
		local out = table.concat(Mock.PlainOutput(), "\n")
		falsy(out:find(db.token, 1, true), "the token is never printed")
	end)

	it("says so when the copy cannot be made, and goes on", function()
		local db = A().Config.db.account
		db.syncBackup = nil
		local export = A().Backup.Export
		A().Backup.Export = function() return nil, "size" end
		Mock.ClearOutput()
		eq(Up():FirstStart(), "failed")
		A().Backup.Export = export
		eq(Up():Copy().reason, "size")
		contains(table.concat(Mock.PlainOutput(), "\n"), "/accord backup")
	end)

	it("/accord sync reset resets the sync state only, and computes it again", function()
		carry("Bob", "contacts", { contact(BOB, "Bob#1") })
		M().AUTO = true
		M():Start()
		Ex():Flush()
		local rowsBefore = M():Row(BOB, "contacts")
		notNil(rowsBefore)
		vouch("Officer", { rowOf("contacts", ANN, { contact(ANN, "Ann#1") }) })
		carry("Mallory", "contacts", { contact(ANN, "Other#1") })
		Mock.chat.Receive(Codec().V1_PREFIX, "1|HELLO|AAAA", "GUILD", "Ann")
		local settings = A().Config.db.account.settings
		local stored = S():Records("contacts")[BOB]
		Tr():Send("GUILD", { t = "REQ", s = "x" })
		local queued = Tr():Pending()
		Mock.ClearOutput()
		Mock.Slash("/accord sync reset")
		local out = table.concat(Mock.PlainOutput(), "\n")
		contains(out, "Sync state reset")
		eq(V():Waiting(), 0, "the holding area")
		isNil(V():Valid(ANN, "contacts"), "the vouched rows")
		eq(#Tr():V1Peers(), 0, "the list of v1 clients")
		eq(S():Records("contacts")[BOB], stored, "the store is not touched")
		eq(A().Config.db.account.settings, settings, "nor the settings")
		eq(Tr():Pending(), queued, "nor the send queue")
		Ex():Flush()
		truthy(M():IsReady())
		eq(M():Row(BOB, "contacts").f, rowsBefore.f, "the manifest computed again, the same")
	end)

	it("/accord sync alone tells how, and the help lists it", function()
		Mock.ClearOutput()
		Mock.Slash("/accord sync")
		contains(table.concat(Mock.PlainOutput(), "\n"), "/accord sync reset")
		Mock.ClearOutput()
		Mock.Slash("/accord help sync")
		contains(table.concat(Mock.PlainOutput(), "\n"), "sync reset")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The exchange of the second part (SYN-30…SYN-32, SYN-40…SYN-42): no push, one provider, NACK.
-- A summary entry as a HELLO carries it: key (4 bytes), digest (3), newest time (4).
local function entry(key, d, t)
	local function be(n, bytes)
		local out = {}
		for i = bytes, 1, -1 do out[i] = string.char(n % 256) n = math.floor(n / 256) end
		return table.concat(out)
	end
	return be(key, 4) .. be(d, 3) .. be(t, 4)
end

local function sentTo(name, t)
	local out = {}
	for _, e in ipairs(sent()) do if e.target == name and (not t or e.t == t) then out[#out + 1] = e end end
	return out
end

describe("the exchange (SYN-32, SYN-40…SYN-42)", function()
	before_boot(function() guild() end)

	it("pushes nothing to a HELLO it is ahead of; a first HELLO gets only the groups ahead in the presence reply", function()
		carry("Bob", "contacts", { contact(BOB, "Bob#1") })
		Sy().HI_REPLIERS = 10   -- this client is among those who answer a newcomer for others' groups (chosen by hash)
		Sy():SendHello()
		Mock.Advance(6)
		Mock.chat.sent = {}
		arrive("HELLO", { s = "" }, "Ann", "GUILD")   -- a HELLO of the session, not the first
		Mock.Advance(40)
		eq(#sentTo("Ann"), 0, "nothing goes to a sender this client is ahead of (SYN-32)")
		Mock.Advance(61)
		arrive("HELLO", { s = "", j = 1 }, "Mallory", "GUILD")   -- Mallory's first HELLO of the session
		Mock.Advance(40)
		local out = sentTo("Mallory")
		eq(#out, 1, "one presence reply")
		eq(out[1].t, "REC"); eq(out[1].msg.s, Sy().HI_SET); eq(#out[1].msg.r, 0, "no record")
		local theirs = Sy().DecodeSummary(out[1].msg.d)
		notNil(theirs[Sy().KeyOf(BOB)], "the group it is ahead in, as a summary entry")
	end)

	it("asks one provider: nobody a voucher could check without a row, an officer, a member with a row, the author first; NACK moves on", function()
		local key, t = Sy().KeyOf(BOB), GetServerTime() - 100
		local function reqs()
			local out = {}
			for _, e in ipairs(sent()) do if e.t == "REQ" then out[#out + 1] = e end end
			return out
		end
		Mock.Advance(6)
		-- members only and no vouched row: a member's copy could not be checked (SYN-15), so nobody is asked yet
		for _, name in ipairs({ "Ann", "Mallory" }) do arrive("HELLO", { s = entry(key, 77, t) }, name, "GUILD") end
		Mock.chat.sent = {}
		Mock.Advance(6)
		eq(#reqs(), 0, "it waits for the author or an officer")
		truthy(Sy().state.stats.noVoucher >= 1)
		-- an officer holds that version: it is asked, and only it
		Mock.Advance(61)
		arrive("HELLO", { s = entry(key, 77, t) }, "Officer", "GUILD")
		Mock.Advance(6)
		local r = reqs()
		eq(#r, 1, "one provider, not every holder")
		eq(r[1].target, "Officer")
		deepEq(r[1].msg.a, { key }); deepEq(r[1].msg.w, { t })
		-- a row of the author's comes, so a member's copy can be checked; the officer cannot serve
		vouch("Bob", { rowOf("contacts", BOB, { contact(BOB, "Bob#1", 1, t) }) })
		Mock.chat.sent = {}
		arrive("NACK", { a = { key } }, "Officer", "WHISPER")
		Mock.Advance(6)
		r = reqs()
		eq(#r, 1)
		truthy(r[1].target == "Ann" or r[1].target == "Mallory", "a member now: " .. tostring(r[1].target))
		local member = r[1].target
		-- the author comes online with the same version: it goes first
		Mock.Advance(61)
		arrive("HELLO", { s = entry(key, 77, t) }, "Bob", "GUILD")
		Mock.chat.sent = {}
		arrive("NACK", { a = { key } }, member, "WHISPER")
		Mock.Advance(6)
		r = reqs()
		eq(#r, 1); eq(r[1].target, "Bob")
		eq(Sy().state.stats.nacksHeard, 2)
	end)

	it("of three holders, one officer among them, only one is asked", function()
		local key, t = Sy().KeyOf(BOB), GetServerTime() - 100
		Mock.Advance(6)
		for _, name in ipairs({ "Ann", "Mallory", "Officer" }) do arrive("HELLO", { s = entry(key, 77, t) }, name, "GUILD") end
		Mock.chat.sent = {}
		Mock.Advance(6)
		local n = 0
		for _, e in ipairs(sent()) do if e.t == "REQ" then n = n + 1 end end
		eq(n, 1, "one provider among the three")
	end)

	it("gives up a group after three providers said NACK", function()
		local key, t = Sy().KeyOf(BOB), GetServerTime() - 100
		Mock.Advance(6)
		for _, name in ipairs({ "Ann", "Mallory", "Officer", "Second" }) do arrive("HELLO", { s = entry(key, 77, t) }, name, "GUILD") end
		Mock.Advance(6)
		for _ = 1, 3 do
			local last
			for _, e in ipairs(sent()) do if e.t == "REQ" then last = e end end
			arrive("NACK", { a = { key } }, last.target, "WHISPER")
			Mock.Advance(6)
		end
		eq(Sy().state.stats.tooManyTries, 1)
	end)

	it("a member answers a request for a group it holds, on GUILD, and says NACK for the rest", function()
		local rec = contact(BOB, "Bob#1")
		carry("Bob", "contacts", { rec })
		Mock.Advance(6)
		Mock.chat.sent = {}
		arrive("REQ", { s = "*", a = { Sy().KeyOf(BOB), Sy().KeyOf(ANN), Sy().KeyOf(BOB .. "x") }, w = { rec.time, 1, 1 } }, "Mallory", "WHISPER")
		Mock.Advance(10)
		local recs, nack = {}, nil
		for _, e in ipairs(sent()) do
			if e.t == "REC" and e.dist == "GUILD" then recs[#recs + 1] = e end
			if e.t == "NACK" then nack = e end
		end
		eq(#recs, 1, "the group it holds, on GUILD: one sending for everybody who waits")
		eq(recs[1].msg.r[1].battleTag, "Bob#1")
		notNil(nack); eq(nack.target, "Mallory"); eq(#nack.msg.a, 2, "the groups it does not hold")
		-- asked for a newer version than the one held: NACK
		Mock.chat.sent = {}
		arrive("REQ", { s = "*", a = { Sy().KeyOf(BOB) }, w = { rec.time + 50 } }, "Ann", "WHISPER")
		Mock.Advance(6)
		local n2
		for _, e in ipairs(sent()) do if e.t == "NACK" then n2 = e end end
		notNil(n2, "it holds an older version than the one asked")
	end)
end)

describe("kept rows and waiting records (the open points of the first part)", function()
	before_boot(function() guild() end)

	it("vouched rows are kept across a reload; an officer's still lapses when it is used after a demotion", function()
		local a, b = contact(BOB, "Bob#1"), contact(ANN, "Ann#1")
		vouch("Bob", { rowOf("contacts", BOB, { a }) })
		vouch("Officer", { rowOf("contacts", ANN, { b }) })
		Mock.Reload()
		eq(V():Valid(BOB, "contacts").role, "author", "the author's row came back")
		eq(V():Valid(ANN, "contacts").role, "officer")
		truthy((V():KeyTime(Sy().KeyOf(BOB)) or 0) >= a.time)
		carry("Mallory", "contacts", { a })
		eq(S():Get("contacts", BOB).battleTag, "Bob#1", "checked against a row of before the reload (SYN-15)")
		guild(3, 3)
		S():IndexRoster()
		isNil(V():Valid(ANN, "contacts"), "the officer's row lapses when used: it was demoted")
		Mock.Slash("/accord sync reset")
		isNil(V():Valid(BOB, "contacts"), "the reset forgets the kept rows (SYN-64)")
	end)

	it("a vouched record that waits for another one is tried again as from its voucher, never its carrier", function()
		local def = S().SETS.contacts
		local owner, wait = def.owner, def.wait
		local seen
		def.owner = function() return false, "wait" end
		def.wait = function(rec, ctx) seen = ctx end
		local rec = contact(BOB, "Bob#1")
		vouch("Bob", { rowOf("contacts", BOB, { rec }) })
		carry("Mallory", "contacts", { rec })
		def.owner, def.wait = owner, wait
		notNil(seen, "it waited")
		eq(seen.sender, "Bob", "the voucher, not the carrier")
		eq(seen.dist, "WHISPER")
		-- tried again with that sender, it is accepted
		truthy(S():Accept("contacts", rec, seen))
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- The simulator: an author, an officer, a member who carries and a newcomer that missed the author's records.
local blocking = true
describe("in the simulator", function()
	it("a member carries what the author vouched while both are gone", function()
		local seeds = { 3, 11, 29 }
		for _, seed in ipairs(seeds) do
			blocking = true
			local sim = Sim.new{ clients = 4, officers = { 2 }, seed = seed, manifest = true, latency = { 0.05, 0.3 },
				-- the newcomer (4) misses every record while the others are online, never the rows
				-- on the new engine there is no REC and no row: it misses everything of the data lane, lists and contents
				loss = function(from, to, entry)
					return blocking and to.index == 4 and (Mock.engine and entry.prefix == "AzAccord3d" or entry.message:find("^%d|REC|") ~= nil)
				end }
			sim:advance(5)
			local author, member, newcomer = sim:client(1), sim:client(3), sim:client(4)
			local guid1 = Sim.guidOf(1)
			truthy(author:addon().Store:Put("contacts", guid1, { battleTag = "Author#1" }))
			sim:advance(360)   -- the rows are announced no sooner than ANNOUNCE_AFTER_LOGIN after the login
			notNil(member:addon().Store:Get("contacts", guid1), "seed " .. seed .. ": the member got it first hand")
			isNil(newcomer:addon().Store:Get("contacts", guid1), "seed " .. seed .. ": the newcomer missed it")
			if not Mock.engine then notNil(newcomer:addon().Vouch:Valid(guid1, "contacts"), "seed " .. seed .. ": the row announced by its author") end
			author:logout()
			sim:client(2):logout()
			sim:advance(30)
			blocking = false
			if Mock.engine then sim:advance(600)                    -- the beacons say what it lacks, and it asks whoever is here
			else
				local result = newcomer:addon().Sync:RequestSet("contacts", guid1)
				eq(result, "sent", "seed " .. seed .. ": asked of a member (SYN-15: a row vouched earlier)")
				sim:advance(60)
			end
			local got = newcomer:addon().Store:Get("contacts", guid1)
			notNil(got, "seed " .. seed .. ": carried by the member and accepted")
			eq(got.battleTag, "Author#1")
			if not Mock.engine then eq(newcomer:addon().Vouch:Stats().carried, 1) end
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the summary read in slices (#669)", function()
	before_boot(function() guild() end)

	-- 20 authors' contacts and Bob's, written straight into the store; returns how many records the store holds
	local function fill()
		for i = 1, 20 do
			local g = ("Player-1-%08X"):format(0x20000 + i)
			S():Records("contacts")[g] = contact(g, "Tag#" .. i)
		end
		S():Records("contacts")[BOB] = contact(BOB, "Bob#1", 1, GetServerTime() - 900)
		local n = 0
		for _, set in ipairs(S().SET_ORDER) do for _ in pairs(S():Records(set)) do n = n + 1 end end
		return n
	end

	it("a record changed after it was read does not undo the read: it is moved to its group at the end", function()
		local n = fill()
		local calls, t = 0, GetServerTime() - 10
		local function yield()
			calls = calls + 1
			if calls == n + 1 then   -- every record placed, the groups being finished: Bob's was read already
				S():Records("contacts")[BOB] = contact(BOB, "Bob#2", 2, t)
				Sy():OnStoreChanged("contacts", BOB)
			end
		end
		truthy(Sy():RebuildGroups(yield), "the read is kept")
		truthy(calls > n + 1, "the change came during the read")
		local g = Sy():Groups()[BOB]
		eq(g.t, t, "the newer record is in its group")
		local d = g.d
		Sy():Invalidate()
		eq(Sy():Groups()[BOB].d, d, "the same as a whole read in one go")
	end)

	it("an invalidation meanwhile drops the read", function()
		fill()
		local calls = 0
		falsy(Sy():RebuildGroups(function()
			calls = calls + 1
			if calls == 3 then Sy():Invalidate() end
		end))
	end)

	it("the HELLO after it takes only the changes: no whole read in one frame, no new check of the manifest", function()
		fill()
		truthy(Sy():RebuildGroups(function() end))
		local t = GetServerTime() - 5
		S():Records("contacts")[BOB] = contact(BOB, "Bob#3", 3, t)
		Sy():OnStoreChanged("contacts", BOB)
		local inv, epoch, original = 0, Sy().state.epoch, M().Invalidate
		M().Invalidate = function(...) inv = inv + 1 return original(...) end
		Sy():SendHello()
		M().Invalidate = original
		eq(inv, 0, "the manifest is not checked again")
		eq(Sy().state.epoch, epoch, "the summary was not read whole again")
		eq(Sy():Groups()[BOB].t, t, "the change is in the summary sent")
	end)

	it("more changes at once than PENDING_MAX: read again by a job of the executor, not by the next reader", function()
		fill()
		Sy():Groups()
		for i = 1, Sy().PENDING_MAX + 1 do
			local g = ("Player-1-%08X"):format(0x40000 + i)
			S():Records("contacts")[g] = contact(g, "New#" .. i)
			Sy():OnStoreChanged("contacts", g)
		end
		Ex():Flush()
		falsy(Sy().state.rebuild, "read whole again in slices")
		notNil(Sy():Groups()[("Player-1-%08X"):format(0x40000 + 1)])
	end)
end)
