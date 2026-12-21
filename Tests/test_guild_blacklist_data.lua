-- The notes of the shared blacklist (M33.1; SPEC-31 §2, §5, §6, §9.1, GBL-01 to GBL-20): the two forms of the record and what is
-- refused, sharing and stopping from the private list, and first of all that nothing written before is ever shared without the
-- author's click. One client whose modules are on the new engine (Tests/lib/engine_store.lua).
local function A() return AzerothAccord end
local function B() return AzerothAccord.Blacklist end
local function GB() return AzerothAccord.GuildBlacklist end
local function S() return AzerothAccord.Store end
local SET, DAY = "bnotes", 86400
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ZED, KEL = "Player-1-000002ED", "Player-1-00000CE1"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local WHY = "Ninja-looted the chest in Scholomance"

local function setup(rank, features, more)
	return function(M)
		M.useEngine, M.features = true, features or { personal = true, guildblacklist = true }
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
		if more then more(M) end
	end
end
local function records() local n = 0 for _ in pairs(S():Records(SET)) do n = n + 1 end return n end
local function versions()   -- everything of the set that this client ever wrote or took
	local n = 0
	for _, rev in pairs(A().Engine.Live.Facade().host.node.ledger.revs) do if rev.s == SET then n = n + 1 end end
	return n
end
local function accept(rec, sender)
	rec.rev, rec.time = rec.rev or 1, rec.time or GetServerTime()
	return S():Accept(SET, rec, { sender = sender or NAME[rec.author], dist = "GUILD" })
end
local function note(author, about, name, why, more)
	local rec = { id = author .. ":" .. about, author = author, n = name or "Zed Darkmoon", r = "TestRealm", w = why or WHY,
		g = about:find("^Player") and about or nil }
	for k, v in pairs(more or {}) do rec[k] = v end
	return rec
end
local function add(name, guid, why) local e, no = B():Add({ name = name, guid = guid, why = why or WHY }) truthy(e, no) return e.id end
local function reread()
	Mock.Fire("GUILD_ROSTER_UPDATE")
	S():RosterChanged()
	A().Roster:Build()
end

describe("nothing old is shared (GBL-03)", function()
	before_boot(setup(3, { personal = true, guildblacklist = false }))

	it("what was written before the update stays private until its author presses the button for it", function()
		-- the version of before: the switch is off, and the list is written as always
		local one, two = add("Zed Darkmoon", ZED), add("Kel Varn")
		falsy(GB().Enabled())
		local e, why = GB():Share(one)
		isNil(e) eq(why, "off")
		-- the update
		Mock.world.features.guildblacklist = true
		Mock.Reload()
		truthy(GB().Enabled())
		eq(B():Count(), 2)
		-- everything that touches the entries, but not a click on sharing
		reread()
		Mock.Advance(600)
		Mock.Fire("CHAT_MSG_WHISPER", "hi", "Kel Varn", "", "", "Kel Varn", "", 0, 0, "", 0, 1, KEL)
		eq(B():Get(two).guid, KEL, "the private list learned who that is")
		B():Seen("group", { guid = ZED, name = "Zed Darkmoon" })
		truthy(B():Edit(one, "Another reason"))
		local text = B():BackupList()
		truthy(B():Remove(two))
		eq(B():Restore(text), 1)
		add("Lir Ael", nil)
		GB():People() GB():Own() GB():Match({ guid = ZED, name = "Zed Darkmoon" })
		Mock.Advance(3 * DAY)
		Mock.Reload()
		Mock.Advance(600)
		eq(B():Count(), 3)
		eq(records(), 0) eq(versions(), 0, "not even a mark")
		for _, x in ipairs(B():List()) do isNil((GB():Note(x)), x.name) end
		-- the click, and only this entry
		truthy(GB():Share(one))
		eq(records(), 1)
		eq(GB():Note(B():Get(one)).w, "Another reason")
		for _, x in ipairs(B():List()) do if x.id ~= one then isNil((GB():Note(x)), x.name) end end
	end)
end)

describe("the record (SPEC-31 §9.1)", function()
	before_boot(setup(3))

	it("a note and a note taken off, with their limits", function()
		truthy(accept(note(BOB, ZED)))
		eq(S():Get(SET, BOB .. ":" .. ZED).w, WHY)
		truthy(accept(note(EVE, "~0a1b2c3d", "Kel Varn", string.rep("x", 120))), "120 bytes, without a GUID")
		truthy(accept(note(EVE, "~00000001", "Lir Ael", WHY, { g = KEL })), "a GUID that was learned later")
		truthy(accept({ id = BOB .. ":" .. ZED, author = OFF, rev = 2, time = GetServerTime() + 1, off = true, n = "Zed Darkmoon", w = "Not true" }))
		eq(S():Get(SET, BOB .. ":" .. ZED).off, true) eq(S():Get(SET, BOB .. ":" .. ZED).w, "Not true", "the text of the note is gone")
	end)

	it("a wrong shape and unknown fields are refused", function()
		local n = 0
		local function no(rec, what) n = n + 1 eq(GB().ValidRecord(rec), false, what) eq((accept(rec)), false, what) end
		no(note(BOB, ZED, nil, string.rep("x", 121)), "121 bytes") no(note(BOB, ZED, nil, ""), "no text") no(note(BOB, ZED, nil, "a\nb"), "two lines")
		no(note(BOB, ZED, nil, "|cffff0000red|r"), "colours") no(note(BOB, ZED, "Z"), "a name of one letter") no(note(BOB, ZED, "|Hx|h"), "a link as the name")
		no(note(BOB, ZED, string.rep("n", 49)), "a long name") no(note(BOB, ZED, nil, nil, { r = "" }), "no realm") no(note(BOB, ZED, nil, nil, { r = 5 }))
		no(note(BOB, ZED, nil, nil, { g = KEL }), "the GUID is not the one of the id") no(note(BOB, ZED, nil, nil, { extra = 1 }), "an unknown field")
		no(note(BOB, "~0a1b2c3d", nil, nil, { g = "Player-x" }), "no GUID") no(note(BOB, "~0a1b2c3"), "a short fingerprint") no(note(BOB, "somebody"), "no such id")
		no(note(BOB, BOB), "about oneself")
		local rec = note(BOB, ZED)
		rec.g = nil
		no(rec, "the id knows it and the note does not")
		rec = note(BOB, ZED)
		rec.id = ZED
		no(rec, "one GUID only")
		local id = BOB .. ":" .. ZED
		for _, more in ipairs({ { w = "" }, { w = string.rep("x", 121) }, { r = "TestRealm" }, { g = ZED }, { off = 1 }, { off = false } }) do
			local off = { id = id, author = OFF, off = true, n = "Zed Darkmoon", w = "Not true" }
			for k, v in pairs(more) do off[k] = v end
			no(off, "taken off with " .. tostring((next(more))))
		end
		eq(records(), 0)
		log(n .. " wrong records")
	end)

	it("in another's name, or an officer's form by a member: refused", function()
		eq((accept(note(BOB, ZED, nil, nil, { author = EVE }))), false, "Eve writes a note of Bob")
		local rec = note(BOB, ZED)
		eq((accept(rec, "Eve")), false, "Eve brings a note signed by herself with Bob's name")
		truthy(accept(note(BOB, ZED)))
		local function off(author) return { id = BOB .. ":" .. ZED, author = author, rev = 2, time = GetServerTime() + 1, off = true, n = "Zed Darkmoon", w = "I am Zed's friend" } end
		local ok, why = accept(off(EVE))
		eq(ok, false) eq(why, "authority")
		eq((accept(off(BOB))), false, "nor by its author")
		eq((accept({ id = BOB .. ":" .. ZED, author = EVE, rev = 2, time = GetServerTime() + 1, del = true })), false, "a member does not delete another's")
		eq((accept({ id = BOB .. ":" .. ZED, author = OFF, rev = 2, time = GetServerTime() + 1, del = true })), false, "nor an officer: taken off, with a reason")
		eq(S():Get(SET, BOB .. ":" .. ZED).w, WHY)
	end)

	it("the longest note fits its set", function()
		local long = note(BOB, "~0a1b2c3d", string.rep("n", 48), string.rep("w", 120), { r = string.rep("r", 64), g = "Player-65535-FFFFFFFFFFFF", time = 1800000000 })
		truthy(GB().ValidRecord(long))
		local bytes = A().Config.EstimateSize(long)
		log("the longest: " .. bytes .. " bytes as counted")
		truthy(bytes <= S().SETS[SET].maxBytes, bytes)
	end)
end)

describe("sharing and stopping (GBL-04, GBL-05)", function()
	before_boot(setup(3))

	it("the note says what the entry says; a change of the entry changes it; the same again writes nothing", function()
		local id = add("Zed Darkmoon", ZED, "Took |cffff0000gold|r")
		isNil((GB():Note(B():Get(id))))
		local rec = GB():Share(id)
		deepEq({ rec.id, rec.author, rec.n, rec.r, rec.g, rec.w }, { ME .. ":" .. ZED, ME, "Zed Darkmoon", B():Get(id).realm, ZED, "Took /cffff0000gold/r" })
		local held, differs = GB():Note(B():Get(id))
		eq(held, rec) eq(differs, false)
		Mock.Advance(5)
		local n = versions()
		eq(GB():Share(id), rec) eq(versions(), n)
		truthy(B():Edit(id, "Left with the key"))
		eq(GB():Note(B():Get(id)).w, "Left with the key") eq(versions(), n + 1)
		eq(#GB():Own(), 1)
	end)

	it("stops with the click, and with the entry; the entry stays private and can be shared again", function()
		local id = add("Zed Darkmoon", ZED)
		local n, why = GB():Stop(id)
		isNil(n) eq(why, "none")
		truthy(GB():Share(id))
		Mock.Advance(5)
		eq(GB():Stop(id), 1)
		isNil((GB():Note(B():Get(id)))) eq(#GB():People(), 0) eq(B():Get(id).why, WHY)
		truthy(S():Get(SET, ME .. ":" .. ZED).del)
		Mock.Advance(5)
		truthy(GB():Share(id)) eq(#GB():People(), 1)
		Mock.Advance(5)
		truthy(B():Remove(id))
		eq(#GB():People(), 0) eq(B():Count(), 0)
		local e, no = GB():Share(id)
		isNil(e) eq(no, "missing")
	end)

	it("an entry that the guild cannot follow is not changed: one text only", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		for i = 1, 9 do Mock.Advance(1) truthy(B():Edit(id, "Text " .. i)) end
		local ok, why = B():Edit(id, "Text 10")
		isNil(ok) eq(why, "rate")
		eq(B():Get(id).why, "Text 9") eq(GB():Note(B():Get(id)).w, "Text 9")
		eq(GB():Stop(id), 1, "taking back is never held back")
		Mock.Advance(3601)
		truthy(GB():Share(id))
	end)

	it("without a GUID the id has the fingerprint of the name, and keeps it when the GUID is learned", function()
		local id = add("Kel Varn")
		local rec = GB():Share(id)
		matches(rec.id, "^" .. ME:gsub("%-", "%%-") .. ":~%x%x%x%x%x%x%x%x$") isNil(rec.g)
		Mock.Advance(DAY)
		B():Seen("whisper", { guid = KEL, name = "Kel Varn" })
		eq(GB():Note(B():Get(id)).g, KEL) eq(#GB():Own(), 1)
		eq(GB():Note(B():Get(id)).w, WHY)
	end)

	it("the note of an entry changed on a character of another guild is not touched, and says that the texts differ", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		AzerothAccordPersonalDB.blacklist.list[id].why = "Written elsewhere"
		reread() Mock.Advance(3600) Mock.Reload() Mock.Advance(600)
		local rec, differs = GB():Note(B():Get(id))
		eq(rec.w, WHY) eq(differs, true)
	end)

	it("one of the own notes is taken back also without its entry", function()
		local id = add("Zed Darkmoon", ZED)
		local rec = GB():Share(id)
		AzerothAccordPersonalDB.blacklist.list[id] = nil
		Mock.Advance(5)
		truthy(GB():StopNote(rec.id)) eq(#GB():Own(), 0)
		truthy(accept(note(BOB, KEL, "Kel Varn")))
		local ok, why = GB():StopNote(BOB .. ":" .. KEL)
		isNil(ok) eq(why, "none", "another's")
	end)

	it("the personal backup does not say what is shared, and an import shares nothing (GBL-06)", function()
		local one, two = add("Zed Darkmoon", ZED), add("Kel Varn", KEL)
		truthy(GB():Share(one))
		local list = B():BackupList()
		for _, e in ipairs(list) do for k in pairs(e) do truthy(({ name = 1, realm = 1, why = 1, guid = 1, by = 1, at = 1, upd = 1 })[k], k) end end
		Mock.Advance(5)
		truthy(B():Remove(one)) truthy(B():Remove(two))
		local n = versions()
		eq(B():Restore(list), 2)
		eq(versions(), n) eq(#GB():Own(), 0)
		-- the guild's backup and the own records it carries do not have the set at all
		for _, set in ipairs(A().Backup.SETS) do ne(set, SET) end
	end)

	it("nothing without the switch, without a guild's sync, or in the demo", function()
		local id = add("Zed Darkmoon", ZED)
		A().Features.guildblacklist = false
		local e, why = GB():Share(id)
		isNil(e) eq(why, "off") eq(S().IsActive(SET), false)
		A().Features.guildblacklist, A().Features.personal = true, false
		falsy(GB().Enabled(), "it needs personal")
		A().Features.personal = true
		local real = A().Engine.Live.Facade
		A().Engine.Live.Facade = function() return nil end
		falsy(GB().Enabled(), "today's sync does not have it") eq(S().IsActive(SET), false)
		isNil((S():Put(SET, ME .. ":" .. ZED, { n = "Zed Darkmoon", r = "TestRealm", g = ZED, w = WHY })))
		truthy(B():Edit(id, "Still mine")) truthy(B():Remove(id))
		A().Engine.Live.Facade = real
		eq(versions(), 0)
	end)
end)

describe("the limits (SPEC-31 §6)", function()
	before_boot(setup(3))

	it("ten of each player, and one more is refused", function()
		local ids = {}
		for i = 1, 11 do ids[i] = add("Name Of" .. string.char(96 + i), ("Player-1-0000C%03d"):format(i)) end
		for i = 1, 10 do truthy(GB():Share(ids[i])) end
		Mock.Advance(3601)
		local e, why = GB():Share(ids[11])
		isNil(e) eq(why, "mine")
		truthy(B():Edit(ids[1], "A change is not one more"))
		eq(GB():Stop(ids[2]), 1)
		truthy(GB():Share(ids[11]))
	end)

	it("three hundred in the guild, asked by who shares and never of a record that comes", function()
		local id = add("Zed Darkmoon", ZED)
		local all = S():Records(SET)
		for i = 1, 299 do
			local rec = note(BOB, ("Player-1-0000D%03d"):format(i), "Name Of" .. i)
			rec.time = GetServerTime()
			all[rec.id] = rec
		end
		truthy(GB():Share(id), "the 300th")
		Mock.Advance(5)
		eq(GB():Stop(id), 1)
		local rec = note(EVE, KEL, "Kel Varn")
		truthy(accept(rec), "one that comes is taken")
		local e, why = GB():Share(id)
		isNil(e) eq(why, "full")
	end)

	it("a note dies 180 days after its last change, and the entry stays and can be shared again", function()
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		truthy(accept(note(BOB, KEL, "Kel Varn")))
		Mock.StepClock(179 * DAY)
		eq(#GB():People(), 2)
		Mock.StepClock(DAY + 1)
		eq(#GB():People(), 0) isNil((GB():Note(B():Get(id))))
		eq((accept(note(BOB, KEL, "Kel Varn", nil, { rev = 2, time = GetServerTime() - 181 * DAY }))), false, "one from an old file")
		S():Prune()
		eq(records(), 0)
		eq(B():Get(id).why, WHY)
		truthy(GB():Share(id)) eq(#GB():People(), 1)
		-- its end is written in the version itself, so it goes from every disk
		local R = A().Engine.Revision
		for _, rev in pairs(A().Engine.Live.Facade().host.node.ledger.revs) do if rev.s == SET then eq(rev.e, R.Day(R.Time(rev.t)) + 180) end end
	end)

	it("ten changes of one author in an hour are taken, the others later; taking off a note that is here always", function()
		local t = GetServerTime()
		for i = 1, 10 do truthy(GB().Within({ id = BOB .. ":" .. ZED, author = BOB, time = t, w = "x" })) end
		falsy(GB().Within({ id = BOB .. ":" .. ZED, author = BOB, time = t, w = "x" }))
		truthy(GB().Within({ id = EVE .. ":" .. ZED, author = EVE, time = t, w = "x" }), "another author")
		truthy(GB().Within({ id = BOB .. ":" .. ZED, author = BOB, time = t - 3600, w = "x" }), "an older one")
		truthy(accept(note(EVE, ZED)))
		for _ = 1, 30 do truthy(GB().Within({ id = EVE .. ":" .. ZED, author = OFF, time = t, off = true, w = "x" })) end
	end)
end)

describe("guildmates (GBL-17)", function()
	before_boot(setup(3))

	it("the private list may have one, the guild's never; also by the name alone", function()
		local one, two = add("Bob", BOB), add("Eve")
		for _, id in ipairs({ one, two }) do
			local e, why = GB():Share(id)
			isNil(e) eq(why, "guildmate")
		end
		eq(versions(), 0)
		-- shared before the player joined: the text does not change any more, and can be taken back
		local id = add("Zed Darkmoon", ZED)
		truthy(GB():Share(id))
		table.insert(Mock.guild.members, { name = "Zed Darkmoon", rank = 3, guid = ZED, level = 60, class = "ROGUE", online = true })
		reread()
		Mock.Advance(5)
		local ok, why = B():Edit(id, "Another")
		isNil(ok) eq(why, "guildmate") eq(B():Get(id).why, WHY)
		eq(GB():Stop(id), 1)
		truthy(B():Edit(id, "Another"))
	end)
end)

describe("officers (GBL-14, GBL-15)", function()
	before_boot(setup(1))

	it("take off another's note with a reason that is required", function()
		truthy(accept(note(BOB, ZED)))
		local id = BOB .. ":" .. ZED
		for _, case in ipairs({ { " ", "why" }, { string.rep("x", 121), "long" } }) do
			local rec, why = GB():TakeOff(id, case[1])
			isNil(rec) eq(why, case[2])
		end
		Mock.Advance(5)
		truthy(GB():TakeOff(id, "Not true"))
		eq(#GB():People(), 0)
		local off = GB():TakenOff()
		eq(#off, 1)
		deepEq({ off[1].id, off[1].char, off[1].name, off[1].reason, off[1].officer }, { id, BOB, "Zed Darkmoon", "Not true", ME })
		local rec, why = GB():TakeOff(id, "Again")
		isNil(rec) eq(why, "none")
		-- the author may write a better one (GBL-16)
		Mock.Advance(5)
		truthy(accept(note(BOB, ZED, nil, "He left after the first boss", { rev = 3 })))
		eq(GB():People()[1].notes[1].rec.w, "He left after the first boss")
		-- the own one is taken back, not taken off
		local own = add("Kel Varn", KEL)
		truthy(GB():Share(own))
		rec, why = GB():TakeOff(ME .. ":" .. KEL, "x")
		isNil(rec) eq(why, "own")
		Mock.StepClock(181 * DAY)
		eq(#GB():TakenOff(), 0)
	end)

	it("/accord debug has counts only", function()
		truthy(accept(note(BOB, ZED)))
		truthy(GB():Share(add("Kel Varn", KEL)))
		local text = table.concat(GB():DebugLines(), "\n")
		contains(text, "2 note(s) about 2 player(s), 1 own")
		for _, word in ipairs({ "Zed", "Kel", "Ninja", "Player%-", "Bob" }) do isNil(text:find(word), word) end
	end)
end)

describe("a member", function()
	before_boot(setup(3))
	it("takes nothing off and does not see what was", function()
		truthy(accept(note(BOB, ZED)))
		local rec, why = GB():TakeOff(BOB .. ":" .. ZED, "Not true")
		isNil(rec) eq(why, "authority")
		isNil((S():Put(SET, BOB .. ":" .. ZED, { off = true, n = "Zed Darkmoon", w = "Not true" })))
		Mock.Advance(5)
		truthy(accept({ id = BOB .. ":" .. ZED, author = OFF, rev = 2, off = true, n = "Zed Darkmoon", w = "Not true" }))
		eq(#GB():People(), 0) eq(#GB():TakenOff(), 0)
	end)
end)

describe("with today's sync", function()
	before_boot(function(M) setup(3)(M) M.useEngine = nil end)
	it("the set does not exist: no summary, no message, and the private list as it was", function()
		if Mock.engine then return end
		falsy(GB().Enabled()) eq(S().IsActive(SET), false)
		local id = add("Zed Darkmoon", ZED)
		local e, why = GB():Share(id)
		isNil(e) eq(why, "off")
		eq((accept(note(BOB, KEL, "Kel Varn"))), false)
		truthy(B():Edit(id, "Another")) truthy(B():Remove(id))
		eq(records(), 0) deepEq(GB():DebugLines(), {})
	end)
end)
