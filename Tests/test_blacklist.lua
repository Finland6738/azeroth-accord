-- Blacklist (M19.10; SPEC-23 §2.7; SPEC-10 Q170, Q171, Q184–Q186, Q192, Q195–Q197). Its done-when: adding without a
-- reason is refused; a whisper from a listed name gives one notice; the list is in no message and no backup sent to the
-- guild. Also: a reason over 120 bytes; the group, the group finder's request and the roster; GUID, name and "maybe";
-- the GUID learned; Edit and Remove; one list for two characters; the ignore list untouched; the notice switched off in
-- the Settings; the menu, the member card, the command; without a guild a chat line; the demo.
local function A() return AzerothAccord end
local function B() return AzerothAccord.Blacklist end
local function V() return AzerothAccord.BlacklistView end
local function S() return AzerothAccord.Store end
local function G() return AzerothAccord.Groups end

local ME, ALT = "Player-1-0000A001", "Player-1-0000A002"
local BOB, CAT, ZED = "Player-1-00000B0B", "Player-1-00000CA7", "Player-1-00000ZED"
local WHY = "Ninja-looted the chest in Scholomance"

local MEMBERS = {
	{ name = "Aria", rank = 3, guid = ME, level = 60, class = "PALADIN", online = true },
	{ name = "Bob", rank = 3, guid = BOB, level = 30, class = "MAGE", online = true },
	{ name = "Cat", rank = 3, guid = CAT, level = 60, class = "PRIEST", online = true },
}

-- `forever`: a client without realms, as WoW Forever (the second part of a name is the surname).
local function setup(features, noGuild, forever)
	return function(M)
		M.features = features or { personal = true }
		M.player.name, M.player.level, M.player.classFile, M.player.classId = "Aria", 60, "PALADIN", 2
		if forever then M.player.realm = "" end
		if not noGuild then M.guild.Set{ name = "Accord", myRank = 3, members = MEMBERS } end
	end
end

-- CHAT_MSG_WHISPER as the client fires it: text, playerName, ..., guid (the 12th argument).
local function whisper(name, guid, text)
	Mock.Fire("CHAT_MSG_WHISPER", text or "hi", name, "", "", name, "", 0, 0, "", 0, 1, guid)
end

local function notices()
	local out = {}
	for _, e in ipairs(A().Notify:Entries()) do
		if e.module == "personal" and e.kind == "blacklist" then out[#out + 1] = A().Notify.Text(e) end
	end
	return out
end

-- A deep search of a table for a text.
local function holds(t, text, seen)
	seen = seen or {}
	if type(t) == "string" then return t:find(text, 1, true) ~= nil end
	if type(t) ~= "table" or seen[t] then return false end
	seen[t] = true
	for k, v in pairs(t) do
		if holds(k, text, seen) or holds(v, text, seen) then return true end
	end
	return false
end

-- The game's ignore list: a spy on every function that would change it.
local function spyIgnore()
	local calls = { n = 0 }
	C_FriendList = C_FriendList or {}
	for _, fn in ipairs({ "AddIgnore", "AddOrDelIgnore", "DelIgnore", "AddOrRemoveFriend" }) do
		C_FriendList[fn] = function() calls.n = calls.n + 1 end
	end
	AddIgnore = function() calls.n = calls.n + 1 end
	return calls
end

local function afterLogin() Mock.Advance(A().Notify.LOGIN_MAX + 10) end

---------------------------------------------------------------------------------------------------------------------
describe("the done-when of M19.10", function()
	before_boot(setup())

	it("refuses an entry without a reason, and one with more than 120 bytes", function()
		local e, why = B():Add({ name = "Zed Darkmoon", why = "   " })
		isNil(e); eq(why, "why")
		e, why = B():Add({ name = "Zed Darkmoon" })
		isNil(e); eq(why, "why")
		e, why = B():Add({ name = "Zed Darkmoon", why = string.rep("x", 121) })
		isNil(e); eq(why, "long")
		e, why = B():Add({ name = "Z", why = WHY })
		isNil(e); eq(why, "name", "a name of one letter")
		eq(B():Count(), 0)
		truthy(B():Add({ name = "Zed Darkmoon", why = string.rep("x", 120) }), "120 bytes is allowed")
		-- the form says why
		truthy(V():OpenForm({ name = "Kel Varn" }))
		Mock.Advance(1)
		local ok, reason = V():Save()
		falsy(ok); eq(reason, "why")
		contains(V().frame.formError:GetText(), "Write why you add this player.")
		eq(B():Count(), 1)
	end)

	it("ignores a whisper whose sender and GUID are secret (API-02)", function()
		afterLogin()
		truthy(B():Add({ name = "Zed Darkmoon", why = WHY }))
		local old = issecretvalue
		issecretvalue = function(v) return v == "Zed Darkmoon" or v == ZED or old(v) end
		whisper("Zed Darkmoon", ZED)
		issecretvalue = old
		eq(#notices(), 0, "a secret sender is never compared with the list")
		whisper("Zed Darkmoon", ZED)
		eq(#notices(), 1, "a readable one is")
	end)

	it("gives one notice for a whisper from a listed name, and not a second within 30 minutes", function()
		afterLogin()
		truthy(B():Add({ name = "Zed Darkmoon", why = WHY }))
		Mock.chat.ClearSent()
		whisper("Zed Darkmoon", ZED)
		local told = notices()
		eq(#told, 1)
		eq(told[1], "Zed Darkmoon (on your blacklist) whispered you: " .. WHY)
		whisper("Zed Darkmoon", ZED, "again")
		Mock.Advance(20 * 60)
		whisper("Zed Darkmoon", ZED, "and again")
		eq(#notices(), 1, "one per entry and kind every 30 minutes (Q185)")
		Mock.Advance(11 * 60)
		whisper("Zed Darkmoon", ZED)
		eq(#notices(), 1, "the same notice again (NTF-07), not a second one")
		whisper("Nobody Else", "Player-1-00000999")
		eq(#notices(), 1)
		eq(#Mock.chat.sent, 0, "nothing sent")
	end)

	it("keeps the list in no message, no record, no export and no saved notice; only the backup text has it (traffic)", function()
		afterLogin()
		local ignore = spyIgnore()
		Mock.chat.ClearSent()
		local before = {}
		for set in pairs(S().SETS) do
			local n = 0
			for _ in pairs(S():Records(set)) do n = n + 1 end
			before[set] = n
		end
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		truthy(e)
		whisper("Zed Darkmoon", ZED)
		Mock.group.Set{ members = { { name = "Zed Darkmoon", guid = ZED } } }
		truthy(V():Open())
		V():Select(e.id)
		Mock.Advance(600)
		eq(#Mock.chat.sent, 0, "no message at all")
		for set, n in pairs(before) do
			local m = 0
			for _ in pairs(S():Records(set)) do m = m + 1 end
			eq(m, n, "no record written in " .. set)
		end
		eq(ignore.n, 0, "the game's ignore list is never touched")
		-- the personal backup carries it for the player to copy (#523), in its own part only; never in an export
		local content = A().Backup:Content()
		truthy(holds(content.personal.blacklist, WHY))
		content.personal = nil
		falsy(holds(content, WHY), "nowhere else in the backup")
		falsy(holds(content, "Zed Darkmoon"), "not even the name")
		truthy(A().Backup:Export())
		eq(#Mock.chat.sent, 0, "an export sends nothing")
		local roster = A().Export.Build("roster", "csv", A().Roster:Members())
		falsy((roster or ""):find(WHY, 1, true), "not in an export")
		for _, line in ipairs(B():DebugLines()) do falsy(line:find("Zed", 1, true), "/accord debug counts only") end
		-- saved: in the Personal file, never in AzerothAccordDB (its notices live only in the session, Q195)
		Mock.Reload()
		Mock.Advance(1)
		truthy(Mock.savedText.AzerothAccordPersonalDB:find(WHY, 1, true))
		falsy(Mock.savedText.AzerothAccordDB:find(WHY, 1, true), "not in the main file")
		falsy(Mock.savedText.AzerothAccordDB:find("Zed Darkmoon", 1, true), "not even the notice")
		falsy(Mock.savedText.AzerothAccordCharDB and Mock.savedText.AzerothAccordCharDB:find(WHY, 1, true))
		eq(#Mock.errors, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("who is who (Q184, Q196)", function()
	before_boot(setup(nil, false, true))

	it("matches by GUID, by name without capitals, and only 'maybe' by the first name", function()
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		local m, maybe = B():Match({ name = "zed darkmoon" })
		eq(m, e); falsy(maybe)
		m, maybe = B():Match({ name = "Zed-Darkmoon" })
		eq(m, e, "a Forever link's Name-Surname"); falsy(maybe)
		m, maybe = B():Match({ name = "Zed" })
		eq(m, e); truthy(maybe, "the first name only")
		isNil(B():Match({ name = "Zedd Darkmoon" }))
	end)

	it("learns the GUID from the first sure match and then matches only by it", function()
		afterLogin()
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		isNil(e.guid)
		whisper("Zed", ZED)
		isNil(e.guid, "a maybe never writes a GUID")
		contains(notices()[1], "(maybe: same first name)")
		whisper("Zed Darkmoon", ZED)
		eq(e.guid, ZED, "learned")
		isNil(B():Match({ name = "Zed Darkmoon", guid = "Player-1-00000111" }), "another character with that name")
		eq(B():Match({ name = "Somebody", guid = ZED }), e, "the GUID wins over a new name")
	end)

	it("ignores Battle.net whispers and the player's own characters", function()
		afterLogin()
		B():Add({ name = "Zed Darkmoon", why = WHY })
		Mock.Fire("CHAT_MSG_BN_WHISPER", "hi", "Zed Darkmoon", "", "", "", "", 0, 0, "", 0, 1, nil, 7)
		eq(#notices(), 0)
		local e, why = B():Add({ name = "Aria", why = "me" })
		isNil(e); eq(why, "self")
		e, why = B():Add({ name = "Somebody", guid = ME, why = "me" })
		isNil(e); eq(why, "self")
		e, why = B():Add({ name = "zed darkmoon", why = "twice" })
		isNil(e); eq(why, "exists")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the other notices (Q185)", function()
	before_boot(setup({ personal = true, groups = true, groupfinder = false, guildblacklist = false }))

	it("tells when a listed player joins the group, once", function()
		afterLogin()
		B():Add({ name = "Zed Darkmoon", why = WHY })
		Mock.group.Set{ members = { { name = "Cat", guid = CAT } } }
		eq(#notices(), 0)
		Mock.group.Set{ members = { { name = "Cat", guid = CAT }, { name = "Zed Darkmoon", guid = ZED } } }
		local told = notices()
		eq(#told, 1)
		eq(told[1], "Zed Darkmoon (on your blacklist) joined your group: " .. WHY)
		Mock.group.Set{ members = { { name = "Cat", guid = CAT }, { name = "Zed Darkmoon", guid = ZED } } }
		eq(#notices(), 1, "still in the group: no new notice")
	end)

	it("tells when a listed guildmate asks to join one of the player's groups, and answers nothing by itself", function()
		afterLogin()
		B():Add({ name = "Bob", why = WHY })
		truthy(G():Post({ kind = "dungeon", act = 36, need = { t = 1, h = 1, d = 2 } }))
		A().Bus:Emit("NET_MESSAGE", { t = "GAPP", g = ME .. ":1", k = "apply", r = "d", l = 30 }, "Bob", "WHISPER")
		local found
		for _, t in ipairs(notices()) do if t:find("asked to join your group", 1, true) then found = t end end
		eq(found, "Bob (on your blacklist) asked to join your group: " .. WHY)
		eq(#G():Applicants(ME .. ":1"), 1, "the request still waits for the leader")
		local req = A().GroupsModel.Requests(A().Store:Get("groups", ME .. ":1"))[1]
		notNil(req.black, "the request carries the mark")
		eq(req.black.why, WHY)
	end)

	it("tells about the guild roster once a day, never in the first 60 seconds after the login", function()
		B():Add({ name = "Cat", why = WHY })
		B().state.loginAt = A().Compat.Now()
		A().Roster:MarkDirty()
		A().Bus:Emit("ROSTER_UPDATED", 3)
		eq(#notices(), 0, "too soon after the login")
		afterLogin()
		B():OnRoster()
		local found = 0
		for _, t in ipairs(notices()) do if t:find("is in your guild", 1, true) then found = found + 1 end end
		eq(found, 1)
		Mock.Advance(3600)
		B():OnRoster()
		local again = 0
		for _, e in ipairs(A().Notify:Entries()) do if e.kind == "blacklist" and e.key:find(":roster", 1, true) then again = again + 1 end end
		eq(again, 1, "once a day")
	end)

	it("posts nothing when the kind is switched off in Settings → Notices", function()
		afterLogin()
		B():Add({ name = "Zed Darkmoon", why = WHY })
		truthy(A().SettingsModel.SetKind("personal", "blacklist", false))
		whisper("Zed Darkmoon", ZED)
		eq(#notices(), 0)
		truthy(A().SettingsModel.SetKind("personal", "blacklist", true))
		whisper("Zed Darkmoon", ZED)
		eq(#notices(), 1)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the page, the menu, the card and the command", function()
	before_boot(setup(nil, false, true))

	it("edits the reason (never empty) and removes with a second click", function()
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		truthy(V():Open())
		V():Select(e.id)
		Mock.Advance(1)
		truthy(V().frame.edit:IsShown())
		truthy(V():PressEdit())
		V():SetField("why", "")
		falsy(V():Save())
		eq(B():Get(e.id).why, WHY)
		V():SetField("why", "Stole the chest")
		truthy(V():Save())
		eq(B():Get(e.id).why, "Stole the chest")
		eq(V():PressRemove(), "armed")
		contains(V().frame.note:GetText(), "Remove Zed Darkmoon from your blacklist?")
		truthy(V():PressRemove())
		eq(B():Count(), 0)
	end)

	it("sorts every column and searches by name and reason", function()
		B():Add({ name = "Zed Darkmoon", why = WHY })
		B():Add({ name = "Kel Varn", why = "Rude in chat" })
		V():SetSearch("chest")
		eq(#V():Rows(), 1)
		V():SetSearch("kel")
		eq(B().NameOf(V():Rows()[1]), "Kel Varn")
		V():SetSearch("")
		truthy(V():Open())
		Mock.Advance(1)
		for _, c in ipairs(V().frame.table.columns or {}) do truthy(c.value or c.text, "column " .. tostring(c.id)) end
	end)

	it("adds from the right-click menu of a player, with the name and the GUID, then shows it as listed", function()
		Mock.players.Set("target", { name = "Zed", second = "Darkmoon", guid = ZED, faction = "Alliance" })
		local root = Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })
		local entry
		for _, b in ipairs(root.buttons) do if b.text == "Add to blacklist" then entry = b end end
		notNil(entry)
		entry.fn()
		eq(V().form.guid, ZED)
		V():SetField("why", WHY)
		truthy(V():Save())
		local e = B():Match({ guid = ZED })
		notNil(e)
		eq(B().NameOf(e), "Zed Darkmoon", "a Forever surname is read with a space")
		eq(e.name, "Zed-Darkmoon-Forever", "and saved in the form of the files (ADR 0065)")
		root = Mock.menu.Open("MENU_UNIT_TARGET", { unit = "target" })
		local listed
		for _, b in ipairs(root.buttons) do if b.text == "On your blacklist" then listed = b end end
		notNil(listed)
		local none = Mock.menu.Open("MENU_UNIT_PLAYER", { unit = "player" })
		for _, b in ipairs(none.buttons) do falsy(b.text == "Add to blacklist", "never oneself") end
	end)

	it("adds from the member card, and the card then shows the mark with the reason", function()
		local d = A().MemberCard.Describe(A().MemberCard.EntryFor(BOB))
		local add
		for _, a in ipairs(d.actions) do if a.id == "blacklist" then add = a end end
		notNil(add, "Add to blacklist in the row of commands")
		for _, s in ipairs(d.sections) do falsy(s.id == "blacklist", "no empty card of its own") end
		add.onClick()
		eq(V().form.guid, BOB)
		V():SetField("why", WHY)
		truthy(V():Save())
		d = A().MemberCard.Describe(A().MemberCard.EntryFor(BOB))
		local section
		for _, s in ipairs(d.sections) do if s.id == "blacklist" then section = s end end
		notNil(section)
		eq(section.lines[1].text, "On your blacklist")
		eq(section.lines[2].text, WHY)
		local mine = A().MemberCard.Describe(A().MemberCard.EntryFor(ME))
		for _, s in ipairs(mine.sections) do falsy(s.id == "blacklist", "never on one's own card") end
	end)

	it("never marks the roster", function()
		B():Add({ name = "Bob", guid = BOB, why = WHY })
		local Model = A().RosterModel
		for _, col in ipairs(Model.COLUMNS or {}) do falsy(col.id == "blacklist", "no column") end
		for _, e in ipairs(A().Roster:Members()) do
			for _, b in ipairs(A().MemberCard.Badges(e)) do falsy(b.text:find("blacklist", 1, true), "no badge") end
		end
	end)

	it("/accord blacklist Name opens the form with the name; the reason is still to write", function()
		truthy(Mock.Slash("/accord blacklist Kel Varn"))
		notNil(V().form)
		eq(V().form.name, "Kel Varn")
		eq(V().form.why, "")
		eq(B():Count(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the ready reasons (owner, 2026-12-21)", function()
	before_boot(setup())

	it("a drop-down that scrolls writes one in the field; nothing is saved before the click on the button", function()
		truthy(V():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		Mock.Advance(1)
		local f, L = V().frame, LibStub("AceLocale-3.0"):GetLocale("AzerothAccord", true)
		eq(f.pick.label:GetText(), "Ready reasons")
		f.pick:Click()
		truthy(f.pick:IsOpen())
		eq(#f.pick.choices, 18)
		eq(f.pick.list:GetHeight(), A().Widgets.MENU_ROWS * f.pick.list.rowH + 8, "five rows, the rest scrolls")
		f.pick:Select("BL_READY_LEFT")
		falsy(f.pick:IsOpen())
		eq(f.why:GetText(), "Left the group before the end")
		eq(V().form.why, "Left the group before the end")
		eq(f.pick.label:GetText(), "Left the group before the end")
		eq(f.counter:GetText(), "29/120")
		eq(B():Count(), 0)
		-- another ready one takes its place
		f.pick:Select("BL_READY_PAY")
		eq(V().form.why, "Did not pay what was agreed")
		-- a text of the player is kept, and the menu has its name again
		V():SetField("why", "Took the key")
		eq(f.pick.label:GetText(), "Ready reasons")
		f.pick:Select("BL_READY_PAY")
		eq(f.why:GetText(), "Took the key. Did not pay what was agreed")
		isNil(f.pick:Selected())
		truthy(V():Save())
		eq(B():List()[1].why, "Took the key. Did not pay what was agreed")
		falsy(V():PickReason("BL_READY_PAY"), "no form, nothing to write in")
		-- the next form starts without one
		truthy(V():OpenForm({ name = "Kel Varn" }))
		eq(f.pick.label:GetText(), "Ready reasons")
		for _, key in ipairs(V().READY) do truthy(#L[key] <= B().WHY_MAX) end
		eq(#Mock.errors, 0)
	end)

	it("beside Use target when there is room, else on a row of its own", function()
		truthy(V():OpenForm({ name = "Zed Darkmoon", guid = ZED }))
		local f = V().frame
		f:SetWidth(900) V():Redraw()
		falsy(f.pickOwn)
		local tall = f.formFrame:GetHeight()
		f:SetWidth(420) V():Redraw()
		truthy(f.pickOwn)
		eq(f.formFrame:GetHeight(), tall + V().PICK_ROW)
	end)
end)

describe("one list for the account (Q171)", function()
	before_boot(setup())

	it("is the same list on another character", function()
		B():Add({ name = "Zed Darkmoon", why = WHY })
		Mock.Relog(600, function()
			Mock.player.guid, Mock.player.name, Mock.player.level = ALT, "Grom", 58
			Mock.player.classFile, Mock.player.classId = "WARRIOR", 1
		end)
		Mock.Advance(10)
		eq(B():Count(), 1)
		eq(B():List()[1].why, WHY)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("without a guild (Q186)", function()
	before_boot(setup(nil, true))

	it("tells with a chat line of Accord only", function()
		Mock.Advance(10)
		B():Add({ name = "Zed Darkmoon", why = WHY })
		Mock.ClearOutput()
		whisper("Zed Darkmoon", ZED)
		local out = table.concat(Mock.PlainOutput(), " ")
		contains(out, "Zed Darkmoon (on your blacklist) whispered you: " .. WHY)
		eq(#Mock.chat.sent, 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the demo", function()
	before_boot(setup())

	it("shows two invented entries and changes nothing", function()
		A().Demo:Enter()
		local list = B():List()
		eq(#list, 2)
		isNil(B():Add({ name = "Zed Darkmoon", why = WHY }))
		truthy(V():Open())
		Mock.Advance(1)
		falsy(V().frame.add:IsShown())
		A().Demo:Exit()
		eq(B():Count(), 0)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
describe("the matching index (#467)", function()
	before_boot(setup(nil, false, true))

	local function builds() return B().state.builds end

	it("stays right after an add, an edit, a removal, a restore and a replaced list", function()
		isNil(B():Match({ name = "Zed Darkmoon" }))
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		eq(B():Match({ name = "Zed Darkmoon" }), e, "after an add")
		truthy(B():Edit(e.id, "Stole the chest"))
		eq(B():Match({ name = "Zed Darkmoon" }).why, "Stole the chest", "after an edit")
		truthy(B():Remove(e.id))
		isNil(B():Match({ name = "Zed Darkmoon" }), "after a removal")
		isNil(B():Match({ name = "Zed" }), "not even a maybe")
		eq(B():Restore({ { name = "Kel Varn", realm = "Forever", why = "Rude", guid = ZED } }), 1)
		eq(B().NameOf(B():Match({ guid = ZED })), "Kel Varn", "after a restore")
		A().Config.db.personal.blacklist = { n = 0, list = {} }
		isNil(B():Match({ guid = ZED }), "after the list is cleared")
		isNil(B():Match({ name = "Kel Varn" }))
	end)

	it("keeps matching after a guild change: the list is the account's", function()
		local e = B():Add({ name = "Zed Darkmoon", why = WHY })
		eq(B():Match({ name = "Zed Darkmoon" }), e)
		Mock.guild.Set{ name = "Other", myRank = 3, members = MEMBERS }
		Mock.Advance(60)
		eq(B():Match({ name = "Zed Darkmoon" }), e)
	end)

	it("takes the entry of the GUID, else one of that name, and the older of two alike", function()
		local old = B():Add({ name = "Zed Darkmoon", why = "first", guid = ZED })
		local new = B():Add({ name = "Zed Darkmoon", why = "second", guid = BOB })
		eq(B():Match({ name = "Zed Darkmoon" }), old, "no GUID asked: the older")
		eq(B():Match({ name = "Zed Darkmoon", guid = BOB }), new)
		isNil(B():Match({ name = "Zed Darkmoon", guid = CAT }), "a third person with that name")
		local bare = B():Add({ name = "Kel", why = "third" })
		local m, maybe = B():Match({ name = "Kel Varn", guid = CAT })
		eq(m, bare); truthy(maybe, "an entry without a surname")
	end)

	it("is built once for a whole roster, and not again until the list changes", function()
		afterLogin()
		B():Add({ name = "Somebody Else", why = WHY })
		B():OnRoster()
		local n = builds()
		for _ = 1, 3 do B():OnRoster() end
		eq(builds(), n, "no rebuild per member or per roster update")
		B():Add({ name = "Cat", why = WHY })     -- learns Cat's GUID on the next round
		B():OnRoster()
		eq(B():Match({ guid = CAT }).name, "Cat", "the learned GUID is in the index")
		truthy(builds() - n <= 3, "once for the add, once for the learned GUID")
	end)
end)
