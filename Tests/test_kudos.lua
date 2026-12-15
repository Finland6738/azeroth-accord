-- The kudos (M14.5; SPEC-18 §6, KUD-01..KUD-04; SPEC-10 Q61): the note never travels on GUILD nor in a record (criterion:
-- every message of the simulator is looked at); it reaches the target from the notary without the sender's name, with it
-- only when signed (criterion); a "give" sent by a member is ignored; a note for another one's like is refused; one per
-- like; the target offline, the next try and the 14 days; with "dup" no note leaves; the notes received only on this
-- computer and in the backup; the confirmation dialog and the page; the switch "bulletin".
local function A() return AzerothAccord end
local function S() return AzerothAccord.Store end
local function K() return AzerothAccord.Kudos end
local function V() return AzerothAccord.KudosView end

local ME = "Player-1-0000A001"
local OFF, OFF2 = "Player-1-000000FF", "Player-1-000000F2"
local BOB, BOBALT, CAT, DAN = "Player-1-00000B0B", "Player-1-00000B0C", "Player-1-00000CA7", "Player-1-00000DA1"
local DAY = 86400

local function setup(myRank, features)
	return function(M)
		M.features = features or { bulletin = true }
		M.guild.Set{ name = "Accord", myRank = myRank or 1, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Second", rank = 1, guid = OFF2, level = 60, class = "PALADIN", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Bobalt", rank = 4, guid = BOBALT, level = 20, class = "ROGUE", online = true },
			{ name = "Cat", rank = 3, guid = CAT, level = 60, class = "DRUID", online = true },
			{ name = "Dan", rank = 3, guid = DAN, level = 55, class = "WARRIOR", online = true },
		} }
	end
end

local function now() return GetServerTime() end
local function printed() return table.concat(Mock.PlainOutput(), "\n") end
local function notices()
	local out = {}
	for _, e in ipairs(A().Notify:Entries()) do out[#out + 1] = A().Notify.Text(e) end
	return table.concat(out, " / ")
end

local function account(guid, chars, token)
	local list = {}
	for i, g in ipairs(chars or { guid }) do list[i] = { guid = g, name = "C" .. i } end
	local old = S():Get("accounts", guid)
	S():Records("accounts")[guid] = { id = guid, author = guid, rev = (old and old.rev or 0) + 1, time = now(),
		token = token or ("TOKEN" .. guid:sub(-4)), chars = list }
	A().Accounts:MarkDirty()
	A().Bus:Emit("STORE_CHANGED", "accounts", guid, "remote")
end

local function world()
	account(ME, { ME }, "MYTOKEN")
	account(BOB, { BOB, BOBALT }, "BOBTOKEN"); account(BOBALT, { BOBALT, BOB }, "BOBTOKEN")
	account(CAT, { CAT }, "CATTOKEN"); account(DAN, { DAN }, "DANTOKEN")
end

local function salt(byteValue) return A().Config.Base64(string.rep(string.char(byteValue), 32)) end
local function ready() world() truthy(A().Notary:AddSalt(salt(7), 1000)) end

local function capture()
	local sent = {}
	local T_ = A().Transport
	local orig = T_.Send
	T_.Send = function(self, dist, msg, opts)
		sent[#sent + 1] = { dist = dist, msg = msg, opts = opts or {} }
		return orig(self, dist, msg, opts)
	end
	return sent
end

local function kudos(sent, k)
	local out = {}
	for _, e in ipairs(sent) do if e.msg.t == "KUDOS" and (k == nil or e.msg.k == k) then out[#out + 1] = e end end
	return out
end

-- The peers this client heard: { name, guid, officer, speaks M14 }.
local function present(list)
	local p, b = {}, {}
	for _, e in ipairs(list) do
		p[e[1]] = { guid = e[2], at = GetTime(), officer = e[3] == true }
		b[e[1]] = e[4] ~= false or nil
	end
	A().Sync.state.present, A().Sync.state.bulletin = p, b
end

-- A ledger entry for `target` written by the officer `author`.
local function entry(target, pseudo, author)
	local p = pseudo or ("ab"):rep(16)
	return { id = A().Likes.EntryId(p, target), author = author or OFF, rev = 1, time = now(), pseudonym = p,
		tag = ("cd"):rep(8), target = target, day = A().Compat.ServerDay() }
end

-- Every string inside a message, nested tables too.
local function strings(v, out)
	out = out or {}
	if type(v) == "string" then out[#out + 1] = v
	elseif type(v) == "table" then for k, x in pairs(v) do strings(k, out) strings(x, out) end end
	return out
end

---------------------------------------------------------------------------------------------------------------------
describe("the notary of the kudos (KUD-02, KUD-04)", function()
	before_boot(setup(1))

	local function liked(voter, target)
		local r, rec = A().Likes:Notarize(voter, target)
		eq(r, "ok")
		return rec
	end

	it("passes the note on to the target's character with M14, without the voter's name, and keeps nothing", function()
		ready()
		local rec = liked(BOB, CAT)
		present({ { "Cat", CAT, false, true } })
		local sent = capture()
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Thanks for the Onyxia run!", n = "aaaa" }, "Bob", "WHISPER")
		local gives = kudos(sent, "give")
		eq(#gives, 1)
		eq(gives[1].dist, "WHISPER"); eq(gives[1].opts.target, "Cat")
		eq(gives[1].msg.r, "Thanks for the Onyxia run!"); eq(gives[1].msg.e, rec.id)
		isNil(gives[1].msg.s, "unsigned: no name")
		for _, text in ipairs(strings(gives[1].msg)) do
			falsy(text:find("Bob", 1, true), "no name of the voter in " .. text)
			falsy(text:find(BOB, 1, true), "no GUID of the voter in " .. text)
		end
		-- the target answers; the notary tells the voter and forgets the relay
		K():OnMessage({ t = "KUDOS", k = "ack", n = gives[1].msg.n, r = "ok" }, "Dan", "WHISPER")   -- not the target
		eq(#kudos(sent, "r"), 0)
		K():OnMessage({ t = "KUDOS", k = "ack", n = gives[1].msg.n, r = "ok" }, "Cat", "WHISPER")
		local replies = kudos(sent, "r")
		eq(#replies, 1)
		eq(replies[1].opts.target, "Bob"); eq(replies[1].msg.n, "aaaa"); eq(replies[1].msg.r, "ok")
		isNil(next(K().state.relays), "nothing kept")
		-- the note is nowhere in this client's data
		local function find(t, seen)
			seen = seen or {}
			if type(t) ~= "table" or seen[t] then return false end
			seen[t] = true
			for k, v in pairs(t) do
				if v == "Thanks for the Onyxia run!" or find(v, seen) then return true end
			end
			return false
		end
		falsy(find(AzerothAccordDB), "the notary keeps nothing")
	end)

	it("knows the target's answer also when the server spells the name with the realm", function()
		ready()
		local rec = liked(BOB, CAT)
		present({ { "Cat", CAT, false, true } })
		local sent = capture()
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Thanks", n = "aaaa" }, "Bob", "WHISPER")
		local give = kudos(sent, "give")[1].msg
		K():OnMessage({ t = "KUDOS", k = "ack", n = give.n, r = "ok" }, "Dan-TestRealm", "WHISPER")
		eq(#kudos(sent, "r"), 0, "another player")
		K():OnMessage({ t = "KUDOS", k = "ack", n = give.n, r = "ok" }, "Cat-TestRealm", "WHISPER")
		eq(#kudos(sent, "r"), 1)
	end)

	it("adds the name only when the voter signs it: the name of the roster, not one the voter wrote", function()
		ready()
		local rec = liked(DAN, CAT)
		present({ { "Cat", CAT, false, true } })
		local sent = capture()
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Good tank", s = true, n = "bbbb" }, "Dan", "WHISPER")
		eq(kudos(sent, "give")[1].msg.s, "Dan")
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Good tank", s = "Officer", n = "cccc" }, "Dan", "WHISPER")
		eq(kudos(sent, "r")[1].msg.r, "bad", "a name written by the voter")
	end)

	it("refuses a note for another one's like, a bad shape; says offline and unknown; never on GUILD", function()
		ready()
		local rec = liked(BOB, CAT)
		present({ { "Cat", CAT, false, true }, { "Dan", DAN, false, false } })
		local sent = capture()
		local function result(msg, from)
			local before = #kudos(sent, "r")
			msg.t = "KUDOS"; msg.k = "send"
			K():OnMessage(msg, from, "WHISPER")
			local list = kudos(sent, "r")
			return #list > before and list[#list].msg.r or nil
		end
		eq(result({ e = rec.id, r = "Mine now", n = "1" }, "Dan"), "bad", "KUD-02: not Dan's like")
		eq(result({ e = rec.id, r = "Mine too", n = "2" }, "Bobalt"), nil, "the alt of the voter is the voter")
		eq(result({ e = rec.id, r = ("x"):rep(121), n = "3" }, "Bob"), "bad", "too long")
		eq(result({ e = rec.id, r = "two\nlines", n = "4" }, "Bob"), "bad", "one line")
		eq(result({ e = rec.id, r = "a|cffff0000red", n = "5" }, "Bob"), "bad", "no codes")
		eq(result({ e = A().Likes.EntryId(("ef"):rep(16), CAT), r = "Hi", n = "6" }, "Bob"), "unknown", "an entry not here yet")
		local toDan = liked(BOB, DAN)
		eq(result({ e = toDan.id, r = "Hi", n = "7" }, "Bob"), "offline", "Dan's client does not speak M14")
		-- never on GUILD
		local before = #sent
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Hi", n = "8" }, "Bob", "GUILD")
		eq(#sent, before)
	end)

	it("says offline when the target does not answer in 30 s; ten notes an hour per sender", function()
		ready()
		local rec = liked(BOB, CAT)
		present({ { "Cat", CAT, false, true } })
		local sent = capture()
		K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Hi", n = "aaaa" }, "Bob", "WHISPER")
		Mock.Advance(31)
		eq(kudos(sent, "r")[1].msg.r, "offline")
		for i = 1, 10 do K():OnMessage({ t = "KUDOS", k = "send", e = rec.id, r = "Hi", n = "f" .. i }, "Bob", "WHISPER") end
		local list = kudos(sent, "r")
		eq(list[#list].msg.r, "rate")
	end)

	it("an officer's own note: the like and the note are passed on here, without a message to a notary", function()
		ready()
		present({ { "Cat", CAT, false, true } })
		local sent = capture()
		truthy(K():Give(CAT, "From the officer"))
		local gives = kudos(sent, "give")
		eq(#gives, 1)
		eq(gives[1].msg.r, "From the officer"); isNil(gives[1].msg.s)
		eq(#kudos(sent, "send"), 0)
		K():OnMessage({ t = "KUDOS", k = "ack", n = gives[1].msg.n, r = "ok" }, "Cat", "WHISPER")
		eq(#K():Outgoing(), 0, "delivered")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the target of a kudos (KUD-01, KUD-03, KUD-04)", function()
	before_boot(setup(3))

	local function give(from, rec, fields)
		local msg = { t = "KUDOS", k = "give", e = rec.id, r = "Thanks for the run", n = "nn", l = rec }
		for k, v in pairs(fields or {}) do msg[k] = v end
		K():OnMessage(msg, from, "WHISPER")
	end

	it("keeps a note from an officer, anonymous unless signed, once per like, and says so", function()
		world()
		local sent = capture()
		local rec = entry(ME)
		give("Officer", rec)
		local list = K():Received()
		eq(#list, 1)
		eq(list[1].r, "Thanks for the run"); isNil(list[1].s, "the sender's name is not there")
		eq(V().FromText(list[1]), "Anonymous")
		local acks = kudos(sent, "ack")
		eq(#acks, 1); eq(acks[1].opts.target, "Officer"); eq(acks[1].msg.r, "ok")
		contains(notices(), "Someone left you a note with a like: Thanks for the run")
		falsy(notices():find("Officer", 1, true), "the notary is not named either")
		-- one per like (KUD-03)
		give("Officer", rec, { r = "Another one" })
		eq(#K():Received(), 1); eq(K():Received()[1].r, "Thanks for the run")
		-- signed
		local two = entry(ME, ("12"):rep(16))
		give("Second", two, { r = "Signed note", s = "Dan" })
		local signed
		for _, k in ipairs(K():Received()) do if k.r == "Signed note" then signed = k end end
		eq(signed.s, "Dan"); eq(V().FromText(signed), "Dan")
		local key, args = K().NoticeText(signed)
		eq(LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)[key]:format(unpack(args)), "Dan left you a note with a like: Signed note")
	end)

	it("ignores a give from a member (KUD-01) and refuses another account's like or a bad shape", function()
		world()
		local sent = capture()
		give("Bob", entry(ME))
		eq(#K():Received(), 0)
		eq(#kudos(sent, "ack"), 0, "no answer to a member")
		eq(K().state.stats.ignoredGive, 1)
		give("Officer", entry(CAT))
		eq(kudos(sent, "ack")[1].msg.r, "bad", "a like for Cat")
		give("Officer", entry(ME, ("34"):rep(16)), { r = ("é"):rep(61) })
		eq(kudos(sent, "ack")[2].msg.r, "bad", "122 bytes")
		give("Officer", entry(ME, ("56"):rep(16)), { s = "Nobody" })
		eq(kudos(sent, "ack")[3].msg.r, "bad", "a name outside the roster")
		eq(#K():Received(), 0)
	end)

	it("a note whose like has not arrived waits for it, ten minutes at most", function()
		world()
		local rec = entry(ME)
		give("Officer", rec, { l = false })
		eq(#K():Received(), 0)
		S():Receive("likes", { rec }, "Officer", "GUILD")
		eq(#K():Received(), 1)
		local late = entry(ME, ("78"):rep(16))
		give("Officer", late, { l = false })
		Mock.Advance(601)
		S():Receive("likes", { late }, "Officer", "GUILD")
		eq(#K():Received(), 1, "too late: dropped")
	end)

	it("deletes one note or all; keeps a hundred at most; the notes go in the personal backup", function()
		for i = 1, 3 do
			Mock.StepClock(1)
			give("Officer", entry(ME, ("%016x%016x"):format(i, i)), { r = "Note " .. i })
		end
		eq(K():Count(), 3)
		local content = A().Backup:Content()
		eq(content.v, 2, "a backup with notes is format 2")
		local key = A().GuildKey:Current()
		eq(#content.guilds[key].kudos, 3)
		local text, why = A().Backup:Export()
		truthy(text, tostring(why))
		matches(text, "^AZACCORD2:")
		truthy(K():Delete(K():Received()[1].e))
		eq(K():Count(), 2)
		truthy(K():DeleteAll())
		eq(K():Count(), 0)
		-- the backup brings them back (the content of a clean account, with the notes of this guild)
		local realm = GetNormalizedRealmName()
		local back = { v = 2, made = now(), account = { token = A().Config:Token(),
			chars = { [realm] = { [ME] = { name = "Testchar", level = 60, seen = now() } } }, mains = {}, settings = {} },
			guilds = { [key] = { kudos = content.guilds[key].kudos } } }
		isNil(A().Backup.Invalid(back))
		local summary = A().Backup:Apply(back)
		truthy(summary)
		eq(summary.kudos, 3)
		eq(K():Count(), 3)
		-- a note of a bad shape, or notes in a format 1 backup, make the backup unusable
		back.guilds[key].kudos[1].r = "two|lines"
		eq(A().Backup.Invalid(back), "records")
		back.guilds[key].kudos[1].r = "fine"
		back.v = 1
		eq(A().Backup.Invalid(back), "records")
		-- a backup without notes stays format 1 (an older addon reads it)
		K():DeleteAll()
		eq(A().Backup:Content().v, 1)
		-- a hundred at most: the oldest go
		for i = 1, 105 do
			Mock.StepClock(1)
			give("Officer", entry(ME, ("%016x%016x"):format(100 + i, i)), { r = "N" .. i })
		end
		eq(K():Count(), 100)
		local rows = K():Received()
		eq(rows[#rows].r, "N6")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the voter of a kudos (SPEC-18 §6.2)", function()
	before_boot(setup(3))

	local function receipt(sent, target, result, rec)
		local vote
		for _, e in ipairs(sent) do if e.msg.t == "VOTE" and e.msg.g == target then vote = e.msg end end
		A().Likes:OnMessage({ t = "LEDGER", g = target, n = vote.n, r = result, e = rec }, "Officer", "WHISPER")
	end

	it("sends the note only after the like's receipt, to a notary with M14, by whisper", function()
		world()
		present({ { "Officer", OFF, true } })
		local sent = capture()
		truthy(K():Give(CAT, "  Thanks for the run!  ", false))
		eq(#kudos(sent), 0, "not before the like has its receipt")
		eq(K():Outgoing()[1].r, "Thanks for the run!")
		receipt(sent, CAT, "ok", entry(CAT))
		local sends = kudos(sent, "send")
		eq(#sends, 1)
		eq(sends[1].dist, "WHISPER"); eq(sends[1].opts.target, "Officer")
		eq(sends[1].msg.e, entry(CAT).id); eq(sends[1].msg.r, "Thanks for the run!"); isNil(sends[1].msg.s)
		K():OnMessage({ t = "KUDOS", k = "r", n = sends[1].msg.n, r = "ok" }, "Bob", "WHISPER")   -- a member: ignored
		eq(#K():Outgoing(), 1)
		K():OnMessage({ t = "KUDOS", k = "r", n = sends[1].msg.n, r = "ok" }, "Officer", "WHISPER")
		eq(#K():Outgoing(), 0)
		-- the note is in no record
		for _, e in ipairs(sent) do
			if e.msg.t ~= "KUDOS" then
				for _, text in ipairs(strings(e.msg)) do falsy(text:find("Thanks for the run", 1, true)) end
			end
		end
	end)

	it("with dup no note leaves; only with a new like; too long is refused; without a note it is a like", function()
		world()
		present({ { "Officer", OFF, true } })
		local sent = capture()
		truthy(K():Give(CAT, "Hi", true))
		receipt(sent, CAT, "dup")
		eq(#K():Outgoing(), 0)
		eq(#kudos(sent), 0)
		eq(select(2, K():Give(CAT, "Again")), "given")
		eq(select(2, K():Give(DAN, ("x"):rep(121))), "note")
		eq(A().Likes:StateOf(DAN), "can", "nothing given")
		truthy(K():Give(DAN, "   "))
		eq(#K():Outgoing(), 0)
		eq(A().Likes:StateOf(DAN), "pending")
	end)

	it("the target offline: tries again after 15 minutes, for 14 days, then says it could not be delivered", function()
		world()
		present({ { "Officer", OFF, true }, { "Second", OFF2, true, false } })
		local sent = capture()
		truthy(K():Give(CAT, "Hello"))
		receipt(sent, CAT, "ok", entry(CAT))
		local function sends() return #kudos(sent, "send") end
		eq(sends(), 1)
		for _, e in ipairs(kudos(sent, "send")) do eq(e.opts.target, "Officer", "never the officer without M14") end
		K():OnMessage({ t = "KUDOS", k = "r", n = kudos(sent, "send")[1].msg.n, r = "offline" }, "Officer", "WHISPER")
		K():Flush()
		eq(sends(), 1)
		Mock.StepClock(15 * 60)
		K():Flush()
		eq(sends(), 2)
		-- no answer: the notary is skipped a while, the note waits
		Mock.StepClock(46)
		K():Flush()
		eq(sends(), 2)
		Mock.StepClock(14 * DAY)
		K():Flush()
		eq(#K():Outgoing(), 0)
		contains(printed(), "Your note to Cat could not be delivered.")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the confirmation of a like and the Kudos page", function()
	before_boot(setup(3, { bulletin = true }))

	it("the Like button opens the dialog with the note and the signature", function()
		world()
		present({ { "Officer", OFF, true } })
		local R = A().ReputationView
		eq(R:LikeClicked(CAT), "dialog")
		local d = V().likeDialog
		truthy(d:IsShown())
		contains(d.label:GetText(), "only Cat will read it")
		falsy(d.sign:IsOn(), "anonymous by default")
		d.note:SetText(("é"):rep(61))   -- 61 letters, 122 bytes: the box stops at the 120 bytes the data checks (review UI-05)
		eq(d.note:GetText(), ("é"):rep(60))
		d.note:SetText("Great healer")
		d.sign:SetOn(true)
		eq(V():ConfirmLike(), "given")
		local out = K():Outgoing()
		eq(#out, 1); eq(out[1].r, "Great healer"); eq(out[1].s, true)
		eq(A().Likes:StateOf(CAT), "pending")
		eq(R:LikeClicked(CAT), "armed", "no dialog once the like is on its way")
		eq(#Mock.errors, 0)
	end)

	it("is a page of Community with its command, the demo shows three notes, one signed", function()
		Mock.Slash("/accord kudos")
		eq(A().Shell.content.dest, "community")
		local keys = {}
		for i, p in ipairs(A().Shell:PageList("community")) do keys[i] = p.key end
		contains(table.concat(keys, " "), "kudos")
		Mock.Slash("/accord help")
		contains(printed(), "/accord kudos")
		Mock.Slash("/accord demo")
		local rows = K():Received()
		eq(#rows, 3)
		local signed = 0
		for _, r in ipairs(rows) do if r.s then signed = signed + 1 end end
		eq(signed, 1)
		V():Open()
		V():Redraw()
		eq(#V().rows, 3)
		V():Select(rows[1].e)
		eq(V():PressDelete(), "armed")
		eq(V():PressDelete(), true)
		eq(K():Count(), 2)
		eq(#Mock.errors, 0)
	end)

	it("What I share says what kudos send; /accord debug counts only", function()
		world()
		local ids = {}
		for _, s in ipairs(A().ShareModel.Describe()) do ids[s.id] = s end
		truthy(ids.kudos); truthy(ids.kudosgot)
		contains(ids.kudos.to, "through one officer")
		contains(ids.kudosgot.to, "only on this computer")
		Mock.Slash("/accord debug")
		contains(printed(), "Kudos: 0 queued")
	end)
end)

describe("the kudos with the switch off", function()
	before_boot(setup(3, { bulletin = false }))

	it("are not there: the like keeps its two clicks, no note leaves, a give is ignored", function()
		world()
		falsy(A().Features.On("bulletin"))
		present({ { "Officer", OFF, true } })
		local sent = capture()
		eq(A().ReputationView:LikeClicked(CAT), "armed")
		truthy(K():Give(CAT, "A note"))
		eq(#K():Outgoing(), 0)
		eq(A().Likes:StateOf(CAT), "pending", "the like alone")
		K():OnMessage({ t = "KUDOS", k = "give", e = entry(ME).id, r = "Hi", n = "x", l = entry(ME) }, "Officer", "WHISPER")
		eq(#kudos(sent), 0)
		falsy(A().Shell:OpenView("kudos"))
		Mock.Slash("/accord kudos")
		contains(printed(), "Unknown command 'kudos'")
		for _, s in ipairs(A().ShareModel.Describe()) do truthy(s.id ~= "kudos" and s.id ~= "kudosgot") end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("kudos between clients", function()
	local function simulated(M) M.features = { bulletin = true } end

	local function watch(sim)
		local log = {}
		for i = 1, sim:count() do
			local Tr = sim:client(i):addon().Transport
			local original = Tr.Send
			Tr.Send = function(self, dist, msg, opts)
				log[#log + 1] = { from = i, dist = dist, t = msg.t, k = msg.k, target = opts and opts.target, msg = msg }
				return original(self, dist, msg, opts)
			end
		end
		return log
	end

	it("the note never travels on GUILD and reaches the target without the sender's name unless signed (criterion)", function()
		local sim = Sim.new{ clients = 4, officers = { 1 }, setup = simulated, accounts = true, notary = true, likes = true,
			seed = 161, latency = { 0.05, 0.3 } }
		local log = watch(sim)
		sim:advance(180)
		truthy(sim:client(1):addon().Notary:CanNotarize(), "the officer created the salt")
		local target = sim:client(3)
		local Kt = target:addon().Kudos
		-- client 2 likes client 3 with an anonymous note, client 4 with a signed one
		truthy(sim:client(2):addon().Kudos:Give(target:guid(), "Thanks for the Onyxia run!", false))
		truthy(sim:advanceUntil(function() return Kt:Count() == 1 end, 300), "the note arrived")
		truthy(sim:client(4):addon().Kudos:Give(target:guid(), "Best healer of the week", true))
		truthy(sim:advanceUntil(function() return Kt:Count() == 2 end, 300), "the signed note arrived")
		sim:advance(60)
		local byText = {}
		for _, k in ipairs(Kt:Received()) do byText[k.r] = k end
		isNil(byText["Thanks for the Onyxia run!"].s, "anonymous")
		eq(byText["Best healer of the week"].s, sim:client(4).name, "signed")
		eq(#sim:client(2):addon().Kudos:Outgoing(), 0); eq(#sim:client(4):addon().Kudos:Outgoing(), 0)
		-- every message of the simulator: KUDOS only by whisper; the notes in no other message; the target heard only
		-- the notary
		local gives = 0
		for _, e in ipairs(log) do
			if e.t == "KUDOS" then
				eq(e.dist, "WHISPER")
				if e.k == "give" then
					gives = gives + 1
					eq(e.from, 1, "a give comes from the notary")
					eq(e.target, target.name)
				end
				if e.k == "send" then eq(e.from == 2 or e.from == 4, true) end
			else
				for _, text in ipairs(strings(e.msg)) do
					falsy(text:find("Onyxia run", 1, true), e.t .. " on " .. e.dist .. " carries the note")
					falsy(text:find("healer of the week", 1, true), e.t .. " on " .. e.dist .. " carries the note")
				end
			end
		end
		eq(gives, 2)
		-- the anonymous give never named the voter
		for _, e in ipairs(log) do
			if e.t == "KUDOS" and e.k == "give" and e.msg.r == "Thanks for the Onyxia run!" then
				for _, text in ipairs(strings(e.msg)) do
					falsy(text:find(sim:client(2).name, 1, true)); falsy(text:find(sim:client(2):guid(), 1, true))
				end
			end
		end
		-- only the target keeps the notes
		for i = 1, 4 do
			if i ~= 3 then eq(sim:client(i):addon().Kudos:Count(), 0, "client " .. i) end
		end
		for i = 1, 4 do eq(sim:client(i):addon().Store.stats.rejected, 0, "client " .. i) end
	end)

	it("the target offline: the note waits and arrives when it logs in", function()
		local sim = Sim.new{ clients = 3, officers = { 1 }, offline = { 3 }, setup = simulated, accounts = true, notary = true,
			likes = true, seed = 162, latency = 0.1 }
		sim:advance(180)
		local target = sim:client(3)
		truthy(sim:client(2):addon().Kudos:Give(target:guid(), "See you on Sunday"))
		sim:advance(120)
		eq(#sim:client(2):addon().Kudos:Outgoing(), 1, "waiting")
		target:login()
		truthy(sim:advanceUntil(function() return target:addon().Kudos:Count() == 1 end, 40 * 60), "delivered after the login")
		sim:advance(60)
		eq(#sim:client(2):addon().Kudos:Outgoing(), 0)
	end)
end)
