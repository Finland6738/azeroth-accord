-- The box of the shared blacklist and the notices of the officers' part (M33.3; SPEC-31 §5, §7; GBL-14, GBL-18, GBL-21 to GBL-26): once for
-- each player and group, also over a /reload; never in a fight, an instance, a battleground or an arena; several players in one box; own
-- and shared notes together, in place of the private list's *joined your group*; names the client hides. With the switch off, as before.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Blacklist end
local function GB() return AzerothAccord.GuildBlacklist end
local function N() return AzerothAccord.GuildBlacklistNotices end
local function S() return AzerothAccord.Store end
local function Toast() return AzerothAccord.Toast end
local function Notify() return AzerothAccord.Notify end

local SET = "bnotes"
local ME, OFF, BOB, EVE = "Player-1-0000A001", "Player-1-000000FF", "Player-1-00000B0B", "Player-1-00000E0E"
local ZED, KEL, LIR = "Player-1-000002ED", "Player-1-00000CE1", "Player-1-00000A11"
local NAME = { [OFF] = "Officer", [BOB] = "Bob", [EVE] = "Eve" }
local WHY = "Ninja-looted the chest"

local function setup(features, rank)
	return function(M)
		M.useEngine, M.features = true, features or { personal = true, guildblacklist = true, actions = true }
		M.guild.Set{ name = "Accord", myRank = rank or 3, members = {
			{ name = "Officer", rank = 1, guid = OFF, level = 60, class = "PRIEST", online = true },
			{ name = "Bob", rank = 3, guid = BOB, level = 60, class = "MAGE", online = true },
			{ name = "Eve", rank = 3, guid = EVE, level = 60, class = "ROGUE", online = true },
		} }
	end
end
local serial = 0
local function note(author, about, name, why, more)
	serial = serial + 1
	local rec = { id = author .. ":" .. about, author = author, rev = serial, time = GetServerTime(), n = name or "Zed Darkmoon", r = "TestRealm", w = why or WHY,
		g = about:find("^Player") and about or nil }
	for k, v in pairs(more or {}) do rec[k] = v end
	truthy(S():Accept(SET, rec, { sender = NAME[rec.author], dist = "GUILD" }))
	Mock.Advance(2)
	return rec
end
local function add(name, guid, why) local e, no = B():Add({ name = name, guid = guid, why = why or WHY }) truthy(e, no) return e.id end
local function late() Mock.Advance(Notify().LOGIN_MAX + 5) end
local function wait() Mock.Advance(6) end
local function group(...) Mock.group.Set{ members = { ... } } end
local zed, kel, lir = { name = "Zed Darkmoon", guid = ZED }, { name = "Kel Varn", guid = KEL }, { name = "Lir Ael", guid = LIR }
local ann = { name = "Ann", guid = "Player-1-0000AAAA" }

-- The boxes of the blacklist on screen.
local function boxes()
	local out = {}
	for _, f in ipairs(Toast().shown) do if f.item.module == "gblacklist" and f.item.kind == "group" then out[#out + 1] = f end end
	return out
end
local function lines(f)
	local out = {}
	for _, n in ipairs(f.notes) do if n.head:IsShown() then out[#out + 1] = n.head:GetText() .. "=" .. n.text:GetText() end end
	return table.concat(out, ";")
end
local function closeAll() while Toast().shown[1] do Toast():Close() end end
local function entries(kind)
	local out = {}
	for _, e in ipairs(Notify():Entries()) do if e.module == "gblacklist" and (not kind or e.kind == kind) then out[#out + 1] = Notify().Text(e) end end
	return out
end
local function private()
	local n = 0
	for _, e in ipairs(Notify():Entries()) do if e.module == "personal" and e.kind == "blacklist" then n = n + 1 end end
	return n
end
local function world(inside, kind)
	Mock.world.inInstance, Mock.world.instanceType = inside, kind
	Mock.Fire("PLAYER_ENTERING_WORLD", false, false)
end
local function fight(on)
	Mock.world.inCombat = on
	Mock.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

---------------------------------------------------------------------------------------------------------------------
describe("with the switch off the private list's notice is as before (M33.3)", function()
	before_boot(setup({ personal = true, guildblacklist = false, actions = true }))

	it("joined your group, no box, nothing in the personal file, no row in the Settings", function()
		late()
		add("Zed Darkmoon", ZED)
		group(zed)
		wait()
		eq(private(), 1)
		eq(#boxes(), 0) eq(#entries(), 0)
		eq(#Toast().shown, 1)
		eq(Toast().shown[1]:GetWidth(), Toast().WIDTH)
		isNil(AzerothAccordPersonalDB.groupTold)
		falsy(N().Active()) falsy(N().Covers())
		eq(N():Scan(), 0)
		local n = 0
		for _, def in ipairs(A().SettingsModel.NoticeModules()) do n = n + 1 ne(def.id, "gblacklist") end
		truthy(n > 5)
	end)
end)

describe("the box in a group (GBL-21 to GBL-26)", function()
	before_boot(setup())

	it("a listed player joins: one box, 420 wide, the notes with author and day, the newest first; it stays until it is closed", function()
		late()
		note(BOB, ZED, nil, "first")
		note(EVE, ZED, nil, "second")
		group(ann)
		wait()
		eq(#boxes(), 0)
		group(ann, zed)
		wait()
		eq(#boxes(), 1)
		local f = boxes()[1]
		eq(f:GetWidth(), 420)
		eq(f.title:GetText(), "Guild blacklist")
		eq(f.iconName, "block")
		eq(f.text:GetText(), "Zed Darkmoon is in your group")
		eq(lines(f), "Eve=second;Bob=first")
		eq(f.notes[1].day:GetText(), A().Dates.Day(GB():People()[1].notes[1].rec.time))
		eq(f.foot:GetText(), "Nobody checked these notes.")
		truthy(f.view:IsShown())
		Mock.Advance(3600)
		eq(#boxes(), 1, "until it is closed")
		eq(entries("group")[1], "Zed Darkmoon is in your group. Eve: second")
		-- View opens the guild's page on the player
		f.view:Click()
		eq(#boxes(), 0)
		eq(Pages.Open(), "gblacklist")
		eq(A().GuildBlacklistView.selected, ZED)
		-- the same frame is a usual box again
		Toast():Push({ module = "bank", kind = "officer", level = "normal", text = "BANKNOTE_NEW", args = { "N", "x" } })
		local g = Toast().shown[1]
		eq(g:GetWidth(), 360)
		falsy(g.notes and g.notes[1].head:IsShown()) falsy(g.foot and g.foot:IsShown())
		eq(#Mock.errors, 0)
	end)

	it("is there also when the player joins a group with somebody listed, and in a raid", function()
		late()
		note(BOB, ZED)
		Mock.group.Set{ raid = true, members = { ann, zed } }
		wait()
		eq(#boxes(), 1)
	end)

	it("up to three notes, then how many more", function()
		late()
		note(BOB, ZED, nil, "one") note(EVE, ZED, nil, "two") note(OFF, ZED, nil, "three")
		add("Zed Darkmoon", ZED, "mine")
		group(zed)
		wait()
		local f = boxes()[1]
		eq(lines(f), "Only you see this=mine;Officer=three;Eve=two")
		eq(f.foot:GetText(), "and 1 more · Nobody checked these notes.")
	end)

	it("several at once are one box: their names, and the newest note of each", function()
		late()
		note(BOB, ZED, nil, "old") note(EVE, ZED, nil, "new") note(BOB, KEL, "Kel Varn", "kel")
		group(zed, kel, ann)
		wait()
		eq(#boxes(), 1)
		eq(boxes()[1].text:GetText(), "In your group: Zed Darkmoon, Kel Varn")
		eq(lines(boxes()[1]), "Kel Varn · Bob=kel;Zed Darkmoon · Eve=new")
		-- a third one later: a box of its own, for that player alone
		note(BOB, LIR, "Lir Ael", "lir")
		group(zed, kel, ann, lir)
		wait()
		eq(#boxes(), 2)
		eq(lines(boxes()[2]), "Bob=lir")
	end)

	it("once for each player and group: not again after leaving and coming back, over a /reload; again in the next group (GBL-23)", function()
		late()
		note(BOB, ZED)
		group(ann, zed) wait()
		eq(#boxes(), 1)
		closeAll()
		group(ann) wait()
		group(ann, zed) wait()
		eq(#boxes(), 0, "the same group")
		Mock.Reload()
		wait() late()
		eq(#boxes(), 0, "after a /reload")
		Mock.group.Leave() wait()
		isNil(AzerothAccordPersonalDB.groupTold, "the group ended: nothing is kept")
		group(ann, zed) wait()
		eq(#boxes(), 1, "another group")
	end)

	it("a private note and a shared one of the same player are in one box, and nobody is told twice (GBL-25)", function()
		late()
		note(BOB, ZED, nil, "shared")
		add("Zed Darkmoon", ZED, "private text")
		group(zed) wait()
		eq(#Toast().shown, 1)
		eq(lines(boxes()[1]), "Only you see this=private text;Bob=shared")
		eq(private(), 0, "the box is in the place of joined your group")
		eq(B():List()[1].seen.group ~= nil, true, "the column Last notice says it")
		closeAll()
		-- the other notices of the private list do not change
		Mock.Fire("CHAT_MSG_WHISPER", "hi", "Zed Darkmoon", "", "", "Zed Darkmoon", "", 0, 0, "", 0, 1, ZED)
		wait()
		eq(private(), 1)
	end)

	it("only the private list has the player: the box too, without Nobody checked; View opens the private list; the own shared note once", function()
		late()
		local id = add("Zed Darkmoon", ZED, "private text")
		group(zed) wait()
		eq(lines(boxes()[1]), "Only you see this=private text")
		falsy(boxes()[1].foot:IsShown())
		boxes()[1].view:Click()
		eq(Pages.Open(), "blacklist")
		eq(A().BlacklistView.selected, id)
		Mock.group.Leave() wait()
		truthy(GB():Share(id))
		group(zed) wait()
		eq(lines(boxes()[1]), "You=private text")
	end)

	it("a first name alone is only a maybe of the private list, and never a match of the guild's", function()
		late()
		note(BOB, "~0a1b2c3d", "Lir Other", "not this one")
		add("Lir", nil, "a Lir")
		group(lir) wait()
		eq(#boxes(), 1)
		eq(lines(boxes()[1]), "Only you see this (maybe: same first name)=a Lir")
	end)

	it("switched off in the Settings: no box, and the private list tells as before (GBL-26)", function()
		late()
		note(BOB, KEL, "Kel Varn")
		add("Zed Darkmoon", ZED)
		truthy(A().SettingsModel.SetKind("gblacklist", "group", false))
		group(zed, kel) wait()
		eq(#boxes(), 0) eq(#entries(), 0)
		eq(private(), 1)
	end)

	it("the private notices switched off: a player that only the private list has is not told of, one with shared notes is", function()
		late()
		truthy(A().SettingsModel.SetKind("personal", "blacklist", false))
		add("Zed Darkmoon", ZED)
		group(zed) wait()
		eq(#boxes(), 0)
		note(BOB, KEL, "Kel Varn", "kel")
		group(zed, kel) wait()
		eq(lines(boxes()[1]), "Bob=kel")
	end)

	it("names and GUIDs that the client hides are compared with nothing, and are asked again when they can be read", function()
		late()
		note(BOB, ZED)
		add("Kel Varn", nil)
		Mock.group.secretGUIDs = true
		group(zed, kel) wait()
		eq(#boxes(), 0) eq(#entries(), 0)
		Mock.group.secretGUIDs = false
		Mock.Fire("GROUP_ROSTER_UPDATE") wait()
		eq(#boxes(), 1)
		eq(#Mock.errors, 0)
	end)

	it("a note that comes while the player is in the group makes the box too, once", function()
		late()
		group(zed) wait()
		eq(#boxes(), 0)
		note(BOB, ZED) wait()
		eq(#boxes(), 1)
		note(EVE, ZED) wait()
		eq(#boxes(), 1)
	end)

	it("a guildmate has no box for the notes of the guild (GBL-18), also for an officer", function()
		late()
		note(BOB, ZED)
		group({ name = "Zed Darkmoon", guid = ZED, inGuild = true }) wait()
		eq(#boxes(), 0)
	end)

	it("no private word in the guild's file after a logout (Q195)", function()
		late()
		add("Zed Darkmoon", ZED, "very private words")
		group(zed) wait()
		eq(#entries("group"), 1)
		local function holds(t) for _, v in pairs(t) do if type(v) == "table" and holds(v) or type(v) == "string" and v:find("very private words", 1, true) then return true end end return false end
		truthy(holds(AzerothAccordPersonalDB))
		Mock.Reload()
		falsy(holds(AzerothAccordDB)) falsy(holds(AzerothAccordCharDB or {}))
		eq(#entries("group"), 0)
	end)
end)

describe("when the box waits (GBL-24)", function()
	before_boot(setup())

	it("in a fight: three seconds after it, and only if the player is still in the group", function()
		late()
		note(BOB, ZED)
		fight(true)
		group(ann, zed)
		Mock.Advance(30)
		eq(#boxes(), 0)
		eq(#entries("group"), 1, "it is in the list of the notices already")
		fight(false)
		Mock.Advance(2)
		eq(#boxes(), 0)
		Mock.Advance(2)
		eq(#boxes(), 1)
	end)

	it("the whole three seconds, also when the notice was just posted", function()
		late()
		note(BOB, ZED)
		fight(true)
		group(ann, zed)
		Mock.Advance(2.5)
		fight(false)
		Mock.Advance(2.4)
		eq(#boxes(), 0)
		Mock.Advance(1)
		eq(#boxes(), 1)
	end)

	it("who left before the end of the fight is not told of, and is in the next time", function()
		late()
		note(BOB, ZED)
		fight(true)
		group(ann, zed) Mock.Advance(5)
		group(ann) Mock.Advance(5)
		fight(false) Mock.Advance(10)
		eq(#boxes(), 0)
		group(ann, zed) wait()
		eq(#boxes(), 1)
	end)

	for _, quiet in ipairs({ true, false }) do
		it("never inside an instance, five seconds after it" .. (quiet and "" or ", also when the player wants the other notices there"), function()
			late()
			truthy(A().Config:Set("account.settings.quiet.instances", quiet))
			note(BOB, ZED)
			world(true, "party")
			Mock.Advance(10)
			group(ann, zed)
			Mock.Advance(200)
			eq(#boxes(), 0)
			eq(#entries("group"), 1)
			-- a /reload inside: it still comes at the way out
			Mock.Reload()
			Mock.Advance(400)
			eq(#boxes(), 0)
			world(false)
			Mock.Advance(4)
			eq(#boxes(), 0)
			Mock.Advance(3)
			eq(#boxes(), 1)
		end)
	end

	for _, kind in ipairs({ "pvp", "arena" }) do
		it("never in " .. kind .. ", where the game makes the group: not even in the list; who is with the player outside is told of", function()
			late()
			note(BOB, ZED) note(BOB, KEL, "Kel Varn", "kel")
			world(true, kind)
			Mock.Advance(10)
			Mock.group.Set{ raid = true, members = { zed, kel, ann } }
			Mock.Advance(100)
			eq(#boxes(), 0) eq(#entries(), 0)
			group(ann, kel)
			world(false)
			Mock.Advance(10)
			eq(#boxes(), 1)
			eq(lines(boxes()[1]), "Bob=kel")
		end)
	end

	it("does not wait for the end of the login window, and comes after a fight together with another alert", function()
		note(BOB, ZED)
		group(zed)
		Mock.Advance(10)
		eq(#boxes(), 1, "in the first minutes")
		closeAll()
		late()
		note(BOB, KEL, "Kel Varn", "kel")
		add("Lir Ael", LIR)
		fight(true)
		group(zed, kel) Mock.Advance(3)
		Mock.Fire("CHAT_MSG_WHISPER", "hi", "Lir Ael", "", "", "Lir Ael", "", 0, 0, "", 0, 1, LIR)
		Mock.Advance(10)
		fight(false) Mock.Advance(6)
		eq(#boxes(), 1)
		eq(#Toast().shown, 2, "the one toast of the release does not take its place")
	end)

	it("with three boxes on screen it waits before the others, and says who is there when there is room", function()
		late()
		note(BOB, ZED)
		for i = 1, 8 do Toast():Push({ module = "bank", kind = "officer", level = "normal", text = "BANKNOTE_NEW", args = { "N" .. i, "x" } }) end
		group(zed) Mock.Advance(4.5)
		eq(#boxes(), 0)
		Toast():Close()
		eq(#boxes(), 1)
	end)

	it("without the toast, the line in the chat tells, once", function()
		late()
		truthy(A().Config:Set("account.settings.notify.gblacklist.toast", false))
		note(BOB, ZED)
		Mock.ClearOutput()
		group(zed) wait()
		eq(#boxes(), 0)
		contains(table.concat(Mock.PlainOutput(), "\n"), "Zed Darkmoon is in your group. Bob: " .. WHY)
		group(ann) wait() group(ann, zed) wait()
		eq(#entries("group"), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the notice to the author (GBL-14)", function()
	before_boot(setup())

	it("says which player, which officer and why, once; nothing for the note of somebody else", function()
		late()
		local id = add("Zed Darkmoon", ZED)
		local rec = GB():Share(id)
		Mock.Advance(5)
		note(BOB, KEL, "Kel Varn")
		truthy(S():Accept(SET, { id = BOB .. ":" .. KEL, author = OFF, rev = 99, time = GetServerTime(), off = true, n = "Kel Varn", w = "x" }, { sender = "Officer", dist = "GUILD" }))
		Mock.Advance(5)
		eq(#entries("taken"), 0)
		local off = { id = rec.id, author = OFF, rev = (rec.rev or 1) + 1, time = GetServerTime(), off = true, n = "Zed Darkmoon", w = "Not a fact" }
		truthy(S():Accept(SET, off, { sender = "Officer", dist = "GUILD" }))
		Mock.Advance(5)
		eq(#entries("taken"), 1)
		eq(entries("taken")[1], "Officer took your note about Zed Darkmoon off the guild blacklist: Not a fact")
		eq(B():Count(), 1, "the private entry stays")
		falsy(N():Taken(rec.id), "told once")
		eq(#GB():TakenOff(), 0, "a member sees nothing of Taken off")
	end)
end)

describe("the notice to the officers (GBL-18)", function()
	before_boot(setup(nil, 1))

	local function reread() Mock.Fire("GUILD_ROSTER_UPDATE") S():RosterChanged() A().Roster:Build() Mock.Advance(65) end

	it("a listed player joins the guild: one notice, and another only after the player left", function()
		late()
		note(BOB, ZED)
		eq(#entries("joined"), 0)
		table.insert(Mock.guild.members, { name = "Zed Darkmoon", rank = 3, guid = ZED, level = 60, class = "ROGUE", online = true })
		reread()
		eq(#entries("joined"), 1)
		eq(entries("joined")[1], "Zed Darkmoon, who is on the guild blacklist, is in the guild now")
		Mock.Advance(600)
		Notify():MarkAllRead()
		eq(N():CheckJoined(), 0)
		Mock.Reload() late()
		eq(N():CheckJoined(), 0)
		for i, m in ipairs(Mock.guild.members) do if m.guid == ZED then table.remove(Mock.guild.members, i) break end end
		reread()
		eq(N():CheckJoined(), 0)
		table.insert(Mock.guild.members, { name = "Zed Darkmoon", rank = 3, guid = ZED, level = 60, class = "ROGUE", online = true })
		reread()
		eq(#entries("joined"), 2)
	end)
end)

describe("a member hears nothing of a listed player who joined (GBL-18)", function()
	before_boot(setup())

	it("no notice", function()
		late()
		note(BOB, ZED)
		table.insert(Mock.guild.members, { name = "Zed Darkmoon", rank = 3, guid = ZED, level = 60, class = "ROGUE", online = true })
		Mock.Fire("GUILD_ROSTER_UPDATE") S():RosterChanged() A().Roster:Build() Mock.Advance(65)
		eq(N():CheckJoined(), 0)
		eq(#entries(), 0)
	end)
end)
